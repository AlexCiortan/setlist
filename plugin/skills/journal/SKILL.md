---
name: journal
description: Use when a substantive session in a Setlist project ends, such as a long build, a planning decision or a QA pass with real issues. Use it too when asked what to write down about a session, or whether an entry is owed.
argument-hint: "[session subject, e.g. spec 0042 build]"
---

Write the journal entry for this session. On any conflict the edition wins.

## When an entry is owed

One numbered file per substantive session: a multi-hour build, a non-trivial
planning decision, a QA pass that found real issues, a migration or gate
transition. Not a five-minute chore. Substantive work done on another surface
(the design project) lands as a companion entry, numbered in the same
sequence, written from that surface's own record. Any deliberate deviation
from the declared working mode (a model experiment, a process trial) gets one
line stating the intent.

## The entry

- Next sequential number in `journal/` (`NNNN-<slug>.md`), same namespace as
  the existing entries; a bare number is never a valid reference, so cite as
  `journal/NNNN` elsewhere.
- Role split, kept strict: STATUS.md is canonical current state; the journal
  is the diary. What happened, what surprised you, what dead ends you tried,
  what you would change about the spec with hindsight. Nothing in the entry
  substitutes for the STATUS.md, Closing-report, or ADR updates the session
  already owes.
- Style: raw notes, no narrative smoothing, under the instance's own style rule.
  Sections like "the actual session," "what surprised me," "what the spec got
  right / was silent on," "what I'd change in the spec now." Candid about
  what did not work.
- Historical text relocated into an entry moves verbatim under a dated
  provenance banner stating where it came from and anything now known to be
  stale; never edit the moved text.
- Update the STATUS.md pointer to the latest journal entry in the same
  commit.

## Gotchas (field-observed)

- Session narratives are not evidence. When an entry records an enforcement
  event, write what the repo
  shows (branch, status, checksums) and leave out the session's own account.
- Name a check for what it ran: a scan that matches
  token-shaped strings is not a secret scan, and "the suite passed" is not
  what a subset showed.
- Quoted history (pasted verifier output, upstream text, relocated documents)
  keeps its punctuation: never correct it; the em-dash rule is forward-only.
  Where the scan would refuse it, list the path in `scan_exclusions` in
  `.claude/sdd.json`, which takes that path out of the em-dash and secret scans.
