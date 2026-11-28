"""Server-authoritative exam timing. Mirrors pte_core ExamSession semantics:

- items are answered strictly in order (no going back);
- a section's clock starts when its first item is reached;
- an expired section's remaining items are skipped, and the next section starts
  at the expired deadline (so offline time still counts);
- after the last section the attempt is submitted.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timedelta


class ExamRuleViolation(Exception):
    pass


@dataclass
class EngineState:
    sections: list[str]  # section of each seq, index == seq
    section_seconds: dict[str, int]
    current_seq: int = 0
    deadlines: dict[str, datetime] = field(default_factory=dict)
    submitted: bool = False

    def start(self, now: datetime) -> None:
        self._start_section(0, now)

    def _start_section(self, seq: int, at: datetime) -> None:
        sec = self.sections[seq]
        self.deadlines.setdefault(sec, at + timedelta(seconds=self.section_seconds[sec]))

    def _move_to(self, seq: int, at: datetime) -> None:
        if seq >= len(self.sections):
            self.submitted = True
            return
        self.current_seq = seq
        self._start_section(seq, at)

    def enforce_deadlines(self, now: datetime) -> bool:
        changed = False
        while not self.submitted:
            sec = self.sections[self.current_seq]
            deadline = self.deadlines[sec]
            if now < deadline:
                break
            i = self.current_seq
            while i < len(self.sections) and self.sections[i] == sec:
                i += 1
            changed = True
            self._move_to(i, deadline)
        return changed

    def accept(self, seq: int, now: datetime) -> None:
        self.enforce_deadlines(now)
        if self.submitted:
            raise ExamRuleViolation("attempt already submitted")
        if seq != self.current_seq:
            raise ExamRuleViolation(f"expected seq {self.current_seq}, got {seq}")
        self._move_to(seq + 1, now)

    def remaining(self, now: datetime) -> timedelta:
        if self.submitted:
            return timedelta(0)
        left = self.deadlines[self.sections[self.current_seq]] - now
        return max(left, timedelta(0))
