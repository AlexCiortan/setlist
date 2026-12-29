---
name: planner-discipline
description: Use when a planning session starts in a Setlist project, or when a build meets a question that its spec does not answer.
---

The tier rules are
/setlist-sdd:model-ladder's. The suffix convention of a split agreed at plan time is
in the `spec-authoring` skill; for another rare branch this file does not name, read
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 7`. On any conflict the edition
wins.

## The role boundary

The Planner thinks, decides, writes and refines specs, and records rationale.
It touches planning artifacts only: specs/, steering/, journal/, specs/STATUS.md,
DECISIONS.md, ROADMAP.md, CLAUDE.md. Never the src or tests role paths. The
Builder is governed by the one active spec.

## The read budget (load this much and no more)

- Every session: CLAUDE.md (auto-loaded), specs/STATUS.md, the active spec.
- Planner, additionally: the DECISIONS.md index table; full ADR entries only on
  demand; steering docs only when the planning question touches them.
- Builder, additionally: only the steering docs the spec's `Owner docs:` header
  names.
- After a compaction event, and in any multi-hour build, re-read STATUS.md and
  the active spec before continuing.

## The per-feature loop

Plan (re-ground from STATUS.md, ground-truth the premise against the running
code, one structured round for real forks, propose the spec; a design-heavy
entry routes through the design intake first and is specced against the locked
redline under `docs/design/`; at approval the Builder writes the spec from
`specs/TEMPLATE.md`, updates the inventory and commits on the trunk, and the
pre-build reading by the stamped `spec-reader` follows, advisory, its
questions answered in the spec or dismissed), branch via /setlist-sdd:checkpoint,
build in small spec-scoped commits, QA Pass 1 automated against the criteria
with its report pasted into the Closing report, QA Pass 2 human acceptance
that spot-checks at least one criterion the verifier passed, close through the
gate with the Closing report complete, repeat. Chores run between specs, never
during a build.

Every planning precondition reads the STATUS STATE, never the spec number:
specs close out of order. Before asserting that a dependency exists,
read its inventory row: only CLOSED means the work is on the trunk. BUILT and
PARKED both mean it is not.

## Park, do not improvise

A real ambiguity found mid-build goes to specs/STATUS.md under "Open
questions for the Planner" and is surfaced to the human. Never resolved by
guessing, never widened into scope. A gate failure that cannot be resolved
within the spec's scope is parked the same way.

## Interview discipline

When 2 to 4 decisions need locking, ask them as ONE structured round of several
questions, with recommendations inline. Only real forks become questions. The
stopping rule: one round is right, two is fine, three is procrastination.

## Gotchas (field-observed)

- A spec queued at session zero goes stale the moment the spike ships.
  Re-ground a QUEUED spec against post-spike
  reality before its branch opens; never build from the session-zero text.
- Offer a judgment call as a veto point with a recommendation, not as a new
  interview round; reserve questions for real forks.
