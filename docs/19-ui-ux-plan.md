# 19: UI/UX Improvement Plan

Principle: **function before decoration.** Design-system work is scheduled alongside features, not ahead of them.

## 1. Design system (Material 3 base, our tokens)

| Token | Plan |
|-------|------|
| Typography | Material 3 type scale; one sans family (system default or Inter, which is OFL-licensed); body 16 sp minimum; reading passages 17–18 sp with line height 1.5; tabular figures for timers |
| Colour | Seed-based light and dark schemes; **semantic colours**: correct (green), incorrect (red), partial (amber), unassessed (grey), all with icons so colour is never the only signal; contrast ≥ 4.5:1 (WCAG AA) |
| Spacing | 4-pt grid; page padding 16 (phone) / 24 (tablet) |
| Cards | Question-type card: icon, name, short rule ("40 s · speaking"), status chip (Available / Coming soon / Needs AI scoring) |
| Buttons | Primary (filled) for the single main action; secondary (outlined); destructive actions confirm |
| Navigation | Bottom navigation: **Home · Practice · Mock exams · Progress · Settings**. The exam itself is full screen with no navigation (as now). |
| Loading | Skeletons for lists; inline progress for scoring ("Scoring your answer…") |
| Empty states | Friendly text + next action (e.g. "No mock exams yet. Start your first one.") |
| Error states | Typed messages (offline / server / permission / audio) with retry; never raw exception text (TD-16) |
| Accessibility | Semantics labels on all controls, including drag targets and the timer; dynamic type to 200 %; VoiceOver/TalkBack pass; reduced-motion respect; tap targets ≥ 48 dp. Drag-and-drop always has a tap alternative. |
| Dark mode | Supported from the token system |
| Responsive | Phone (single column), tablet/web (passage left, question right for reading and listening) |

## 2. Practice screen restructure (first UI task after Phase 1.5)
- Four sections in exam order: **Speaking · Writing · Reading · Listening**, each listing **all** its types (9/5/8 split respected; SWT and WE under Writing for the student view, while keeping Pearson's Part 1 grouping in exam mode).
- Each type shows its status honestly:
  - **Available:** has items + UI + scoring.
  - **Partial scoring:** e.g. SWT/WE/SST "Form only".
  - **Needs AI scoring:** speaking types until provider integration.
  - **Coming soon:** no UI yet; disabled, not tappable.
- Item count per type, and "practised X / Y".

## 3. Future dashboard (Home), after history exists
Daily practice goal and streak · target score and exam date countdown · practice history · skill progress (raw accuracy per skill, **not** 10–90 until calibration) · weak types (lowest accuracy, min-sample rule) · recommended exercises · mock exam history · pronunciation notebook entry point.

## 4. Order of work
1. Practice grouping + honest status chips (0.5 d) — with Phase 1.5.
2. Semantic colours + typed error states + loading/empty states (1.5 d).
3. Bottom navigation shell (1 d) — when Mock and Progress screens exist.
4. Dark mode + accessibility pass (1.5 d) — before sharing the app with anyone.
5. Dashboard (3 d) — after practice history (Phase 7).
