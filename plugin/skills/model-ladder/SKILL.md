---
name: model-ladder
description: Use when a Setlist session weighs a stronger or a cheaper model, or a build has failed twice on the same problem.
---

For the dated reading of what each alias served and how it was
verified, read the edition's dated table:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 2 --section 'Compatibility: the dated table'`.
On any conflict the edition wins.

- **Planning tier** does the deciding: architecture, spec design, steering
  changes. **Execution tier** does the typing: code, edits, tests, Git.
  **Escalation tier** is the strongest model the harness offers, reserved for
  the moments that earn it. **Delegated tier** runs bounded
  mechanical work a subagent can finish and a check can judge.
- Default binding: `opusplan`. The planning tier runs in plan mode (deep
  reasoning, read-only), the execution tier in execution mode. The client may
  not suggest plan mode, so a Planner session enters it with Shift+Tab. The
  execution model reads none of the planning model's thinking: a decision that
  is not on the page, in the spec or the plan, has not been handed over, and a
  session escalated from execution starts its reasoning over.
- Escalate the Builder when it loops: a bug that survives two fix attempts, or
  a fix that spawns new failures, moves the build session one tier up. Do not
  keep feeding the loop.
- Heavyweight planning (a complex project's session zero, a major spec
  revision, a steering change) runs a dedicated session on the escalation tier;
  an ordinary session zero runs
  on the planning tier's model (`opus`).
- De-escalate after the escalated session closes its spec or fix: the next
  ordinary session returns to `opusplan`.
- Keep the boundary between planning artifacts and implementation: roles bind to
  artifacts, never to model names. Record which model did what in the journal.
- Delegate the mechanical, never the deciding. To a subagent on the delegated
  tier (`haiku`): the mechanical half of `/setlist-sdd:checkpoint` (the survey, the
  sanity check, the gates' runs), `/setlist-sdd:gate`'s leg verification runs,
  `/setlist-sdd:validate`'s read-only check, QA Pass 1 (`qa-verifier`, `model:
  haiku`) with its browser-QA runs, and the `verify` skill's gate run. The close
  review runs in the stamped `close-reviewer` agent, on its own model (`model:
  opus`), never on the delegated tier. Planning and every decision that closes a
  spec stay with the session. A delegated phase runs through
  the Agent tool with `model: haiku`, never as a fork, which runs on the parent
  session's model. Each delegated phase gets a journal line:
  the phase, the model it resolved to, its tokens, and its cost where the
  harness reports one. Where the session owes no journal entry, the line rides
  the body of the commit the phase served, and a phase that serves no commit
  prints it in its report. Where no subagent can be started, the session runs the
  phase itself, once, and its journal line names the model that ran it.
- An organization with zero data retention may be refused the model that `opus`
  serves. Read the last fact under the bindings table: it names what that
  reaches and the variable that keeps `opus` on a model it may use.
- Degradation is not escalation. A turn can be served by a model other than
  the one the session chose: the settings' `fallbackModel` chain routes it to
  the next model the chain names when the provider is overloaded or the model
  is unavailable, and the harness may retry on the previous model of the same
  tier. An interactive session shows a notice when the chain switches. Do not
  count on one in a headless run: read the served id. Do not read such a turn as
  evidence about the tier. Give each one a journal line, a single-turn change
  inside a tier included, so the record names the model that decided.

Current bindings, from the edition's model table: planning tier
Opus via `opusplan` plan mode, which plans on `opus`; execution tier Sonnet via
`opusplan` execution mode, which builds on `sonnet`; escalation tier Claude
Fable, alias `fable`, reached with `/model` (`best` is the same model as `opus`,
so a user without Fable access has no rung above `opus`, and escalating to
`best` changes nothing);
delegated tier Haiku, alias `haiku`, for the subagents named above. The
binding is the ALIAS and the tier, never a version, and a family named in the
protocol means the latest version of it the provider serves. Off the
Anthropic API an alias may serve an older generation, and what it serves may
change between two runs, so the served
id is the fact and the alias the name. `opusplan[1m]` forces the 1M window in
both phases where a phase's model does not run it natively. Effort is per
model: re-read a setting carried over from an earlier version of a tier before
you keep it. A managed allowlist makes the harness substitute a model, and it
does not refuse; `/setlist-sdd:validate` re-runs the probe in each phase and names
a phase served off its tier.

## Gotchas (field-observed)

None observed yet.
