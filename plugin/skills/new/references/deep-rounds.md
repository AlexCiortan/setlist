# Deep and estate mode

Read on demand from `/setlist:new` (its SKILL.md names when).

- Where the sizing names several deployables, ask the pipelines question:
  which deployables, and for each its pipeline, its release cadence and its
  team. Then propose the repository split as a Step 2 decision: one
  repository per deployable that needs its own pipeline, cadence or team, one
  repository where they share all three. Name the trade (each repository is
  its own instance, and a change across them is a spec in each) and record
  the choice with its reason in `steering/product.md`. This instance is one of
  those repositories.
- In estate mode, first read the repositories this one joins, read-only:
  ask for each one's path or URL, read its layout,
  languages, pipeline files and visible crossings, and show what you found.
- In deep and estate mode, run the six deep rounds after the round above, in
  Part 8 Step 1's order and words. Each takes one topic and ends with what was
  decided and what stays open. Boundaries and ownership asks, where the system
  has end users, how they sign in and which component owns their identity, and writes
  `structure.md`. Contracts between components gives every crossing a
  contract or an open question and proposes a `contracts/` location, never
  creating it (`structure.md`). A crossing between two other repositories is
  an open question by id, owned by the session of the repository that
  publishes its contract. Data asks consistency per user flow
  (`state.md`). Pipelines and deployment writes `RUNBOOK.md` and `tech.md` and
  names each repository's full-suite command for `/scaffold`. Failure modes
  per crossing and the riskiest integration scope spike 0000
  (`structure.md`). Observability and operations comes last (`tech.md`'s
  Operations section). In deep and estate the stopping rule is per round: a
  round ends when its decisions are written or the user says enough, never
  when you run out of defaults. One round per topic is right, two on a hard
  one are fine, and a third on the same topic is procrastination.
