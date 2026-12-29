---
name: spec-authoring
description: Use when writing, splitting or revising a spec or its acceptance criteria in a Setlist project, or when asked what its Closing report must hold.
---

The template is specs/TEMPLATE.md, stamped at bootstrap. Where that file is
missing, print the same text: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" appendix-c`.
On any conflict the edition wins.

## Authoring

- Every spec starts as a copy of specs/TEMPLATE.md, numbered sequentially
  (spikes are 0000); the number comes from
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --next`, the
  highest on the trunk and the remote's spec branches plus one. Statuses: DRAFT, QUEUED, ACTIVE, REVISED, BUILT, PARKED,
  CLOSED (BUILT and PARKED both mean the work is NOT on the trunk).
- A spike's output is a decision, and it lands as a citable artifact, never as
  prose: an ADR (the usual case), or a Decision section in the spike file's
  Closing report. Dependent specs cite it by path.
- The tier is one header line. `Tier: full` is what the
  template ships; `Tier: lite`, exactly so, at column 0 above the Closing
  report heading, declares the trimmed shape: one acceptance
  criterion (plus the human-acceptance item where the work is
  experience-critical), the clauses under "Clauses to answer or delete" deleted
  (headed "Five clauses added in v1.7" in an older template), the Gates block unchanged,
  and the Closing report whole, its QA verdict block one line and its test map a
  row or two. Its reader is a person who did not watch the session, so it says what
  was built, what changed and what is owed in whole sentences, with no length
  cap. A lite spec owns at
  most five files (checkpoint writes the `Owns:` lines and refuses a sixth;
  the close refuses `SLH-LITE-OVERSIZED`). A change that will touch more is a
  full spec from the start; a lite spec that outgrows its cap drops the line
  or splits, and never argues with the hook.
- The header fields are contracts, not decoration: `Depends on:` names specs
  that must be CLOSED first; `Owner docs:` is the Builder's read budget for
  this spec; `QA binding:` declares how Pass 1 verifies it, decided at
  authoring time, never improvised at close; `Design contract:` cites the
  locked redline for design-heavy work, or "none (functional)"; the optional
  `Contracts touched:` names the contract lines in
  `steering/structure.md` the spec changes, and no hook reads it; the optional
  `Cites:` lines name the system spec of a system of
  repositories by path or URL, with its id (`system/0003`) for a change that
  crosses repositories, read by `/setlist-sdd:validate` and refused by nothing. Three are
  MACHINE-written and never authored by hand: `Spec-hash:` (checkpoint, at the
  ACTIVE flip), `Driver:` (checkpoint, at the same flip) and
  `Owns:` lines (checkpoint, as the build acquires role-path
  files; one verbatim file per line, no placeholder in the
  template on purpose). Do not add, edit or imitate any of them while authoring.
- A spec MAY carry an optional `## Design sketch` section, after the parking
  lot and before the Closing report, holding the intended change as a picture
  in the type the `diagrams` skill's routing test picks. Delete it if a
  sentence says it faster. The owner approves it and the Builder builds to it,
  so a build that departs from it is a scope deviation. It
  stays in the closed spec, and checkpoint absorbs it into
  the living diagrams at the close. Draw it under the `diagrams` skill's rules.
- Acceptance criteria are dual-purpose: a human checklist AND the verbatim
  prompt that drives automated QA Pass 1. Write each as a concrete, checkable
  statement naming observable behavior, never implementation; if two readers
  could disagree on whether it passed, rewrite it before the spec goes ACTIVE.
  Experience-critical work carries the mandatory human acceptance criterion.
  Each opens with an id and its test level, `c1 (unit):`, one of unit,
  integration, end-to-end or manual: the cheapest that would see the break.
- One advisory step at approval: after the human
  approves and before the spec goes ACTIVE, run the stamped `spec-reader`
  agent with the spec's path. It reads the spec and its owner docs as the
  Builder will and lists the questions it would still need to ask, each with
  its line. It also lists every assumption the spec
  rests on that the register does not show approved. Answer each in the spec (a sharper criterion, a named decision,
  an open question) or dismiss it with a reason; "No questions." is a fine
  answer. It touches no hook and no gate, and it decides nothing: the spec
  is still what the human approved.
- The out-of-scope list is enforced, not advisory. If you are tempted to write
  scope-bounding rules for a maintenance item, it is a spec; if "done" fits in
  one observable sentence with no behavior shift, it is a chore.
- Ground-truth the premise before writing criteria: probe the running code; do
  not trust the framing. Capabilities that already work become regression-lock
  criteria and need no build work.

## The Closing report contract

A spec closes only with the Closing report complete; the hooks check the parts
named below as read by the gates:

- What was built; deviations and whether each was ratified; test counts
  (before -> after).
- The test map, the last field: a fenced `test-map` block, one row per test
  added, changed or removed, with the break it catches and the red line or the
  backing, and a `kept` row, its last part empty, for an older test that proves
  a criterion (the edition's "The test discipline"). No gate reads it.
- The QA Pass 1 verdict block (a fenced `qa-pass-1` block, one
  `<criterion>: PASS|PARTIAL|FAIL` line each; checkpoint drafts the lines from
  the criteria at the close with the verdicts blank, and the
  verdicts are the human's), which the gates read only where there is no status
  record (with one they read its `qa_pass_1`), and
  below it the full report pasted verbatim inside a four-backtick fence, which is what people
  read (unfenced, a report's own headings end the Closing report section). A QA pass that is
  not in the repo did not happen. Truthful PARTIALs, never claimed PASSes.
- QA Pass 2: confirmed by the developer, with the spot-checked criterion named.
- The close-review block: the `close-reviewer`
  agent's fenced `close-review` block, pasted verbatim by checkpoint with the
  agent's report below it inside a four-backtick fence, whose last round reads PASS; or
  `round 1: SKIP-DOCS-ONLY` alone, for a close that touches no role path; or,
  after two rounds, the human's `verdict: ACCEPTED-BY-HUMAN` line naming the
  findings accepted. A verdict per criterion and findings with a file and a
  line, never a grade; the gates read it.
- Design QA: punch list state, or "n/a (functional)".
- The mandatory diagram field, answered `updated` or `no impact`, with any
  diagram edit riding the closing commit. **Where the diagram checks are armed (the
  `diagrams` skill says by what), the `updated` answer names its files**, as
  `Architecture diagram: updated (docs/diagrams/components/auth.md, steering/structure.md)`,
  and the hooks refuse a named file the closing commit does not touch,
  `updated` naming nothing, and `no impact` while the
  commit touched a diagram. Elsewhere, the close that adds the first diagram
  included, `updated in this commit` is the
  answer. Write one `Architecture diagram:` line and put it in the Closing
  report: the readers take the first one.
- Follow-ups filed as chores or parking-lot rows.
- The spec's one-line inventory row in specs/STATUS.md flips to CLOSED in the
  same commit.

## Gotchas (field-observed)

- A failing QA probe can be a wrong probe. Ground-truth the surface a
  criterion drives (the real
  signature, the real flag, the real endpoint) before filing the failure.
- Pre-agree the SPLIT at approval. If a spec might
  run big, name
  the boundary and the sibling number now ("the WSL2 half parks as 0002b if the
  session overruns"). The sibling's STATUS row uses
  the suffixed number; the close verification matches the number literally, so a `0002b`
  spec with a `0002` row does not close.
- A concern you raised that is not in the spec, in an ADR, or in an open
  question was lost.
  Say so once, with a recommendation; the human decides and the
  decision gets recorded.
- Name the confirmation affordance for any DESTRUCTIVE action at authoring time,
  even if the answer is "none, and here is why".
- A fact about mounting, ordering, or lifecycle established for one surface says
  something about every OTHER surface in the spec. Ask what, in the spec, before
  the build.
