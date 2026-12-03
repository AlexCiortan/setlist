---
name: gate
description: Run a stage-gate transition session (verify the gate leg by leg, reconcile the next stage's backlog, spec its first entry)
disable-model-invocation: true
argument-hint: "[which transition, e.g. gate 1 to 2]"
---

You are running a stage-gate transition session. This is a planning-only
session: no src or tests edits. Gates are evidence-gated, never time-gated.
The five steps below are the whole session. For what they do not carry, a
gated-off stage's reference designs and runway file, a stage playbook, the
release-readiness sweep on a launch row, or recording outside feedback, read
the edition's Part: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 7b`. On
any conflict the edition wins.

## The five steps, in order

1. **Re-ground and scan.** Read STATUS.md, ROADMAP.md (the gate and the next
   stage's table), and the DECISIONS.md index. Run /setlist:validate and
   report findings. Compare `specs/` against the inventory. Confirm the tree
   is clean and the trunk is green and integrable (invariant (a)). A gate asks
   whether the trunk is HEALTHY, never whether it has been released. What
   users run is invariant (b), it is allowed to lag the trunk by design, and
   failing a gate on it would block planning on a release that was never owed.
   Skim the Closing reports of specs closed since the last transition
   (deviations and follow-ups only). Where a design surface exists, read its
   committed record, `docs/design/INDEX.md` and the redlines locked since the
   last transition, for drift. The repo as it exists is the ground truth, and
   the roadmap's assumptions are not.
2. **Verify the gate, leg by leg.** Quote each leg and state PASS or FAIL with
   evidence, verified live this session (gates re-run in this session). Usage
   and desire legs are answered by the human and taken as the evidence; never
   self-certify them. The runs that verify a leg (a gate command, a test run,
   a health check) go to a subagent on the delegated tier (the Agent tool with
   `model: haiku`) that reports each command's output and exit status; whether
   a leg PASSES is yours, and a journal line names each delegated run, the
   model it resolved to, its tokens, and its cost where the harness reports
   one. Where no subagent can be started, run it yourself, once, and say so in
   that line. A delegated run is never a fork, which runs on this session's
   model; the journal line's model field is the check. If ANY leg fails: stop.
   A failed gate is a finding to act on, and arguing with it is no move. Name
   the smallest work that addresses the failing leg as the next action and end
   the session.
3. **Reconcile the next stage's backlog.** For each row: keep, amend the
   one-line scope (citing what closed specs taught), reorder, demote to the
   parking lot, or add a row (only if it traces to a Closing-report follow-up
   or an open question; nothing speculative). Constitution-touching changes
   need an ADR; reordering and scope-line edits do not. ADR consolidation
   happens here. One structured round for real forks only.
4. **Spec the first entry** of the new stage from specs/TEMPLATE.md, next
   sequential number. Design-heavy first entries route through the design
   intake BEFORE this step.
5. **Close on one commit:** the reconciled ROADMAP, the new spec, STATUS.md
   (phase line, inventory row, named next action), and a journal entry
   carrying the gate evidence and reconciliation decisions. Then
   /setlist:checkpoint opens the spec branch.

A gate that reverses a standing constraint (for example "no backend") gets a
dedicated heavyweight planning session on the escalation tier of the model
ladder, not this standard flow.

## Gotchas (field-observed)

None recorded yet for this surface. Entries come from dogfood runs and
instance journals; nothing lands here without a real observed occurrence.
