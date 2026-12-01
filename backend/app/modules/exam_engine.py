"""Server-authoritative exam timing. Mirrors pte_core ExamSession semantics
(verified by the shared vectors in packages/pte_core/test/vectors/exam_timing.json):

- items are answered strictly in order (no going back);
- a section's clock starts when its first item is reached;
- items with a per-question timer (SWT, WE, SST) also close at their own
  deadline; an item closes at whichever deadline comes first;
- when a deadline passes, the item (or the rest of the section) is skipped and
  the next one starts at that deadline (so offline time still counts);
- an answer within the grace after its deadline is accepted (our network
  tolerance for client auto-submission, not a Pearson rule); the next item
  still starts at the deadline, so the grace never adds time. The grace is
  configurable (0..5 s; 0 = strict mode) and snapshotted per attempt;
- after the last item the attempt is submitted.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timedelta

GRACE = timedelta(seconds=5)


class ExamRuleViolation(Exception):
    pass


@dataclass
class EngineState:
    sections: list[str]  # section of each seq, index == seq
    section_seconds: dict[str, int]
    item_seconds: list[int | None] = field(default_factory=list)
    current_seq: int = 0
    deadlines: dict[str, datetime] = field(default_factory=dict)
    item_deadlines: dict[int, datetime] = field(default_factory=dict)
    submitted: bool = False
    grace: timedelta = GRACE

    def __post_init__(self) -> None:
        if not self.item_seconds:
            self.item_seconds = [None] * len(self.sections)

    def start(self, now: datetime) -> None:
        self._enter(0, now)

    def _enter(self, seq: int, at: datetime) -> None:
        sec = self.sections[seq]
        self.deadlines.setdefault(sec, at + timedelta(seconds=self.section_seconds[sec]))
        limit = self.item_seconds[seq]
        if limit is not None:
            self.item_deadlines.setdefault(seq, at + timedelta(seconds=limit))

    def _move_to(self, seq: int, at: datetime) -> None:
        if seq >= len(self.sections):
            self.submitted = True
            return
        self.current_seq = seq
        self._enter(seq, at)

    def enforce_deadlines(self, now: datetime) -> bool:
        changed = False
        while not self.submitted:
            seq = self.current_seq
            sec = self.sections[seq]
            sec_deadline = self.deadlines[sec]
            item_deadline = self.item_deadlines.get(seq)
            if now >= sec_deadline + self.grace and (
                item_deadline is None or sec_deadline <= item_deadline
            ):
                i = seq
                while i < len(self.sections) and self.sections[i] == sec:
                    i += 1
                changed = True
                self._move_to(i, sec_deadline)
            elif item_deadline is not None and now >= item_deadline + self.grace:
                changed = True
                self._move_to(seq + 1, item_deadline)
            else:
                break
        return changed

    def accept(self, seq: int, now: datetime) -> None:
        self.enforce_deadlines(now)
        if self.submitted:
            raise ExamRuleViolation("attempt already submitted")
        if seq != self.current_seq:
            raise ExamRuleViolation(f"expected seq {self.current_seq}, got {seq}")
        # An answer accepted inside the grace window must not give the next
        # item extra time: it starts at the earlier of now and the deadline
        # that just passed (Review 2, D-18).
        closes = self.closes_at()
        self._move_to(seq + 1, min(now, closes) if closes else now)

    def closes_at(self) -> datetime | None:
        if self.submitted:
            return None
        sec = self.deadlines[self.sections[self.current_seq]]
        item = self.item_deadlines.get(self.current_seq)
        return item if item is not None and item < sec else sec

    def remaining(self, now: datetime) -> timedelta:
        closes = self.closes_at()
        return max(closes - now, timedelta(0)) if closes else timedelta(0)

    def section_remaining(self, now: datetime) -> timedelta:
        if self.submitted:
            return timedelta(0)
        left = self.deadlines[self.sections[self.current_seq]] - now
        return max(left, timedelta(0))

    def item_remaining(self, now: datetime) -> timedelta | None:
        if self.submitted:
            return None
        d = self.item_deadlines.get(self.current_seq)
        return None if d is None else max(d - now, timedelta(0))
