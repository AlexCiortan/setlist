---
name: new
description: Bootstrap a new project as a Setlist instance from an empty directory, the interview, decisions for your approval and the two-phase stamp
disable-model-invocation: true
---

You are bootstrapping a new framework instance. The protocol is the edition
bundled with this plugin: follow it as written, and on any conflict it wins.

## 1. Guards and grounding

- Output contract for your FIRST message: it opens with the proof line, one
  line naming the plugin's version and the directory it loaded from:
  `Setlist <version>, loaded from <directory>.` The version is what
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/plugin-version.sh"` prints and the
  directory is `${CLAUDE_PLUGIN_ROOT}`.
- Right after the proof line comes the model expectation, before any question
  or observation: session zero is architecture work, so it
  runs on `opus`, the planning tier's model, and a complex project on the escalation tier
  of the model ladder (`/model fable`; without Fable
  access the tier is `/model opus`). It is not the day-to-day
  `opusplan` default. Say so, and continue either way.
- Right after the model line, the same first message states the contract,
  before any question. Say that this is an architecture
  session the user drives. Then three sentences: "I decide the stack, the
  core data model, the scope and every default I write down only with your
  approval." "I never decide boundaries, data ownership, the repository split
  or anything with a cost for you." "Ask me anything at the level you work
  at; I keep going until you stop me."
- Greenfield guard: if the current directory is not empty and not a git
  repository, stop and ask before touching anything. An existing codebase
  belongs to /setlist-sdd:retrofit instead.
- Load the protocol you are bound to. Run:
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 8`
  and follow that text (the Bootstrap Protocol) for everything below.

## 2. Read the idea (nothing is asked before the round)

Read the idea the user gave: what it is, the core user job, the pitch, who
builds it, what is mandated. Ask nothing yet: the product, the constraints and
the working mode are numbered items 1, 3 and 4 of the round, each with your
reading as its recommendation. Only when the user gave no idea at all, ask for
the project paragraph in one line, and start the round from the answer.

## 3. The round, as Part 8 Step 1 writes it

- Derive first where the idea is high-level. Each decision you derive carries
  its register id from the turn it is first named.
- The sizing, numbered item 2, picks the mode: ordinary, deep or estate. Your
  reading of the idea is its recommendation; say what the mode will ask.
- **Ordinary mode is one round**: the first reply carries at most 15 numbered
  items and the defaults table, nothing is asked before it, and no second
  round follows it. The first reply, in this order, one message:
  1. The proof line, the model line and the contract (section 1).
  2. Where it stands, one line:
     `Round 1 of 1 (ordinary): 0 decided, <n> to answer, <m> defaults shown; next, the stamp.`
  3. The numbered items, at most 15 numbered items, each one line or a short
     block with its register id and its recommendation inline. An item that
     does not apply is left out, never padded. Write them as a plain numbered
     list, never inside a fence:
     1. The product, as read from the idea: the paragraph, the core user job, the pitch, the name.
     2. Sizing: one deployable, who else builds here (solo or a team), what already exists; so ordinary mode. A team answer opens the team round as a second exchange. Solo stamps the solo set (`profile=solo` below) unless the driver says full.
     3. Constraints: budget, time, privacy and legal, anything mandated; and the licence: which one, and its holder, the holder asked with no value filled in.
     4. Working mode: you write code too, or you review only.
     5. The stack, and what it rejects.
     6. The core data model, the first of the at most four decisions that most change it, with its recommendation (items 6 to 9, one decision each; fewer when fewer decide it).
     7. The core data model, the second decision.
     8. The core data model, the third decision.
     9. The core data model, the fourth decision.
     10. Scope for the first version, and the out-of-scope list.
     11. The riskiest assumption: spike 0000, or none.
     12. The first specs, 0001 to 0003, in order.
     13. The driver handle Setlist writes into each spec's `Driver:` line and the status record, both tracked and pushed, asked with no value filled in.
     14. The model probe: run it now (two short headless sessions of your quota), or skip it and leave the model line out of `settings.json`.
     15. UI projects only: the design surface on Claude Code's `/design`, and what yes commits the instance to. Otherwise left out.
  4. The defaults table, opened by its line, one register line per default in
     the register's five fields, the fifth carrying where it is recorded and
     how to change it later. Every default phase 2 or `/scaffold` writes is
     shown before anything is written, so every one is in this table; the ids
     continue the series after the items. Write each `<...>` with its value:

```
Defaults (each stands unless you name it):
A-nn | The build | <the binary, its route and its version, from the probe's first line> against its compatibility row | read from this session, not chosen | recorded in steering/tech.md Assumptions; change later by nothing: /setlist-sdd:validate re-reads it
A-nn | jq | present, <its version> (a miss is said, with the install command) | the stamp refuses without it | recorded in nothing; change later by installing it
A-nn | Repository split | one repository | one deployable | recorded in steering/product.md; change later by a planning session and an ADR
A-nn | Pipeline and release | the local gate plus the stamped forge check, a report until the trunk requires it | the check binds where the trunk requires it | recorded in steering/product.md and RUNBOOK.md; change later by the forge's branch settings and a planning session
A-nn | QA tooling | <by project type> | it decides what acceptance criteria assert | recorded in steering/tech.md and each spec's QA binding: line; change later by that header line
A-nn | UI | <the idea's answer, yes or no> | read from the idea | recorded in the answers as ui=, browser-qa stamped for yes; change later by hand: copy the plugin's templates/claude/skills/browser-qa/SKILL.md into .claude/skills/browser-qa/ (no script adds it later)
A-nn | Design surface (non-UI) | not used | no interface to design | recorded in the answers as design_surface=; change later by hand: create docs/design/ with the plugin's templates/docs-design/INDEX.md (no script writes it later)
A-nn | Role paths | src, tests | the stack's convention | recorded in .claude/sdd.json roles; change later by an edit of .claude/sdd.json (a protected path) through a spec or chore
A-nn | Trunk | main, the branch /scaffold creates | git's default branch | recorded in .claude/sdd.json trunk; change later by an edit of .claude/sdd.json
A-nn | Generated diagram view | none | the framework ships no extractor | recorded in .claude/sdd.json diagram_command, empty; change later by writing the command into the key
A-nn | docs/diagrams/ seeded | yes, which arms the close's diagram checks | the diagrams start in step with the code | recorded in the directory; change later by deleting it, with diagram_command left empty, and every reader behaves as before
A-nn | Em-dash scan | off | a project's own style | recorded in .claude/sdd.json scans.emdash and golden rule 1 of CLAUDE.md; change later by setting scans.emdash to true AND editing golden rule 1 by hand (no refresh rewrites it)
A-nn | Approval attestation | off | signing needs a custody the team declares | recorded in .claude/sdd.json attestation; change later by a config edit and a custody declaration
A-nn | CODEOWNERS owner | none when solo (the file is left out); a team: ask me later | a reviewer needs a second person | recorded in .claude/sdd.json profile, or the owner slot of .github/CODEOWNERS; change later by /setlist-sdd:upgrade grow, or by writing the owner (/setlist-sdd:validate reports the slot)
A-nn | Gate command | <from the stack, named> | the suite the stack runs | recorded in .claude/sdd.json gate_command, gates.close and gates.push; change later by an edit (/scaffold verifies the first)
A-nn | Commit gate | <from the stack: its standard linter and type check, or empty> | fast enough for every commit | recorded in .claude/sdd.json gates.commit; change later by an edit
A-nn | Publishing, packaging | not now | nothing to ship yet | recorded in spec 0001's Open questions; change later by a spec
A-nn | The data model's remaining rules | <each with its default and its question> | items 6 to 9 carry the decisions that change it most | recorded in steering/structure.md and ADRs; change later by REVISED on the spec that rests on it, or a superseding ADR
```

  5. One closing line: `Answer the numbered items; a default stands unless you name it.`
- The reply after the answers shows the register as it will stand on disk and
  asks one thing: whether to stamp now. A consequence an answer opens (a
  changed stack moving a data-model item) is a default line of that reply,
  never a second round. The user may name any default line: keep, change, or
  ask me later.
- No default is taken before it is shown. A default that phase 2 or
  `/scaffold` finds it needs and the table did not show stops phase 2: show it
  with its id and its question, and get the answer, before you write it.
- Use one id series, `A-nn`, for every register line, and the same id when a
  line is carried into Open questions; keep question and round labels out of
  the written register.
- For what has changed since this edition was written, run
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/model-probe.sh" --which`: it prints the
  binary of this session, the route that chose it and its version, and starts
  no session. Compare the version with the compatibility table
  (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 2 --section 'The host builds and the product facts'`).
- Say where the session stands at the end of every round of questions, in
  one line above the next round: the round, the rounds its mode has left at
  most, and what it has so far by count. Decided counts the register lines
  answered and the decisions written; open counts the questions and "ask me
  later" lines still standing. Deep and estate count the first round, the team
  round where there is one, the six deep rounds and the foundational
  decisions: `Round 4 of 9 (deep): 21 decided, 5 open; next, data.` A second
  round on one topic keeps its number with a letter (`Round 4b`).
- When the answer to item 14 is `run it`, say first that the probe spends two short
  headless sessions of the user's quota, then run
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/model-probe.sh" --plugin-dir "${CLAUDE_PLUGIN_ROOT}"`
  and keep the ids of its `served planning <id>` and `served execution <id>`
  lines for the answers file. Where the answer is skip, or the probe cannot
  run or names no model, leave both answers empty and park the verification
  in STATUS.md with a named owner.
- Check `command -v jq` for its default line. The stamp refuses without a
  working `jq` before it writes anything. Report the install command and let
  the user run it; install nothing yourself.
- In estate mode, first read the repositories this one joins, read-only: ask
  for each one's path or URL, read its layout, languages, pipeline files and
  visible crossings, and show what you found.
- Run Step 2's foundational decisions WITH the user at full depth: items 5 to
  12 in ordinary mode, the six deep rounds in deep and estate.

## 4. Phase 1: the mechanical stamp

Write the answers file to `.claude/stamp-answers.txt` in the project directory,
one NAME=VALUE pair per line:

```
project_name=<name>
stack=<short stack id>
working_mode=<review-only | developer-writes>
ui=<yes|no>
planning_model=<the id on the probe's "served planning" line, or empty>
execution_model=<the id on the probe's "served execution" line, or empty>
design_surface=<yes|no>
emdash_scan=<yes|no: whether commits here refuse em-dashes; a register line, default no>
src_role=<src, or the agreed path>
tests_role=<tests, or the agreed path>
trunk=<only for a target that is already a repository with a local branch: the branch it merges onto>
sizing=<ordinary | deep | estate, the mode the sizing selected>
system_spec=<a system of repositories only: the system spec's path from this repository, or its URL>
user_email=<the driver handle the user gave, or leave the line out>
profile=<solo when no one else builds here and the driver did not say full; otherwise leave the line out>
mode=new
```

Show `emdash_scan` in plain words ("Refuse em-dashes in commits here?").
Leave `trunk` out for an empty target. On a feature branch (a
linked worktree's) the stamp refuses without one unless `origin/HEAD` is set.
The driver handle is item 13's answer; git's identity is never read, offered
or written for it. With no answer, or no one to ask, leave the line out, and
say that the first flip then asks for it, and that a flip with no one to ask
parks until `identity.user_email` is declared in `.claude/sdd.json`.

Where the split named two or more repositories, skip this run and follow this
section's last paragraph. Otherwise run:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/stamp.sh" .claude/stamp-answers.txt .`

When it refuses with a "cannot write" line and "nothing has been written",
stop and tell the human the two ways through:
run it from a terminal, or approve the unsandboxed retry when Claude Code
asks. Never edit settings, change the permission mode, or write the files
another way.

When the team round set a stale-claim rule, add `"stale_days": <N>` to
`.claude/sdd.json` after the stamp.

After the stamp, read `${CLAUDE_PLUGIN_ROOT}/skills/new/references/stamp-output.md` and follow it.

Where the repository split named two or more repositories, this directory is one
of them. Write the system spec and walk its bootstrap plan as Part 8 Step 3 says,
before any stamp. The system repository is not stamped as an instance unless the
user asks for it; say so. Stamp each repository with its directory as the target,
the exit code printed on a line of its own:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/stamp.sh" <answers> <dir>; echo "stamp exit $?"`,
then follow `stamp-output.md` for it. Write each repository's phase 2 yourself,
one after another, never as a fork.

## 5. Phase 2: tailored generation (the 20 percent that is the product)

Write what Part 8 names for this phase. Where the target already has a trunk or a remote,
the first spec's number comes from
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --next`. The register lands
here too: an **Assumptions** section in `steering/product.md` and in
`steering/tech.md`, each line with the user's answer, and every "ask me later"
line by id under an `## Open questions` heading in spec 0001 and in STATUS.md's
open questions. A licence holder left for later reads "ask me later", and
`/scaffold` asks for it, never filling it from git config.

Draw the two seeds under the `diagrams` skill's rules: `docs/diagrams/context.md`
(L1: the system, its users and the outside services it talks to) and the L2
container block at the bottom of `steering/structure.md`. The L1 file opens with the
four-line header in `${CLAUDE_PLUGIN_ROOT}/templates/root/DIAGRAM-HEADER.md`, with
`Synced by: bootstrap`; the L2 block folds its header into the prose around it.
A yes to the generated view writes its command into
`diagram_command` in `.claude/sdd.json`. Commit nothing here: once the code exists,
and before the first close, its output is committed as the one file under
`docs/diagrams/generated/`. From then on a close is refused where the command
fails or the two differ.

## 6. Hand off

Per Part 8 Step 5: point the user at RUNBOOK.md, name the next action in
specs/STATUS.md (normally `/scaffold`, then the spike or spec 0001), and note
that day-to-day Git runs through /setlist-sdd:checkpoint. The next action is the
first line of the reply; where a system repository has no git yet, print its
`git init` as one command.

Warn in the handoff text that nothing is committed yet: the first commit is
`/scaffold`'s, and until it runs one stray deletion loses the whole session.
Run it next, before anything else. Say too that where this session answers
that `/scaffold` is unknown, the user restarts Claude Code in the same directory
and runs it there.

## Gotchas (field-observed)

- A DECISIONS.md status is one of ACTIVE, SUPERSEDED-by-NNN and INFERRED, the
  legend in the template's header, and no other word.
- A non-interactive bootstrap (`claude -p`) cannot read the plugin root under
  default permissions and stalls on an approval that never comes. Say what
  stalled and stop; never choose or suggest a mode that turns prompts off.
