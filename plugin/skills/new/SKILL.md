---
name: new
description: Bootstrap a new project as a Setlist instance from an empty directory, the interview, decisions for your approval and the two-phase stamp
disable-model-invocation: true
---

You are bootstrapping a new framework instance. This command is a thin binding:
the protocol lives in the edition document bundled with this plugin, you follow
it as written, and on any conflict between this file and the edition, the
edition wins. Never fork the protocol. This skill loads its Part first because
the Part is the procedure, and it does not fit beside this file.

## 1. Guards and grounding

- Output contract for your FIRST message: it opens with the proof line, one
  line naming the plugin's version and the directory it loaded from:
  `Setlist <version>, loaded from <directory>.` The version is what
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/plugin-version.sh"` prints and the
  directory is `${CLAUDE_PLUGIN_ROOT}`; nothing else finds either.
- Right after the proof line comes the model expectation, before any question
  or observation. Session zero is architecture work: it
  runs on `opus`, the planning tier's model, and a complex project on the escalation tier
  of the model ladder (`/model fable` under the current bindings; without Fable
  access the tier is `/model opus`). It is not the day-to-day
  `opusplan` default. Say so; do not assume the user read the README, and do
  not let environment friction displace the line (a cold run has skipped it
  exactly that way). Continue either way.
- Right after the model line, the same first message states the contract
  (Part 8 Step 1), before any question. Say that this is an architecture
  session the user drives. Then three sentences: "I decide the stack, the
  core data model, the scope and every default I write down only with your
  approval." "I never decide boundaries, data ownership, the repository split
  or anything with a cost for you." "Ask me anything at the level you work
  at; I keep going until you stop me."
- Greenfield guard: if the current directory is not empty and not a git
  repository, stop and ask before touching anything. An existing codebase
  belongs to /setlist:retrofit instead.
- Observe mode (`/setlist:retrofit --observe`, the verdict delta of
  `/setlist:upgrade`) does not apply here: a new project has no history to
  read, and this interview's proposal of every decision before a file is
  written is its equivalent.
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

- Derive first (Part 8 Step 1). If you cannot name the deployables, the users
  and the core data from what the user told you, derive the decisions the idea
  leaves open before proposing anything. In ordinary mode they are the round's
  numbered items and default lines. In deep and estate ask them in order of
  consequence, three at a time, and the stopping rule does not apply until the
  derivation is done. Each decision you derive carries its register id from
  the turn it is first named.
- The sizing picks the mode (Part 8 Step 1, the depth modes): ordinary for one
  deployable, deep for several, estate for a system that already runs as
  several repositories. It is numbered item 2, with your reading of the idea
  as its recommendation; say which mode, and what it will ask. Never force
  deep on one deployable.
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
A-nn | The build | <the binary, its route and its version, from the probe's first line> against its compatibility row | read from this session, not chosen | recorded in steering/tech.md Assumptions; change later by nothing: /setlist:validate re-reads it
A-nn | jq | present, <its version> (a miss is said, with the install command) | the stamp refuses without it | recorded in nothing; change later by installing it
A-nn | Repository split | one repository | one deployable | recorded in steering/product.md; change later by a planning session and an ADR
A-nn | Pipeline and release | the local gate plus the stamped forge check, a report until the trunk requires it | the check binds where the trunk requires it | recorded in steering/product.md and RUNBOOK.md; change later by the forge's branch settings and a planning session
A-nn | QA tooling | <by project type> | it decides what acceptance criteria assert | recorded in steering/tech.md and each spec's QA binding: line; change later by that header line
A-nn | UI | <the idea's answer, yes or no> | read from the idea | recorded in the answers as ui=, browser-qa stamped for yes; change later by hand: copy the plugin's templates/claude/skills/browser-qa/SKILL.md into .claude/skills/browser-qa/ (no script adds it later)
A-nn | Design surface (non-UI) | not used | no interface to design | recorded in the answers as design_surface=; change later by hand: create docs/design/ with the plugin's templates/docs-design/INDEX.md (no script writes it later)
A-nn | Role paths | src, tests | the stack's convention | recorded in .claude/sdd.json roles; change later by an edit of .claude/sdd.json (a protected path) through a spec or chore
A-nn | Trunk | main, the branch /scaffold creates | git's default branch | recorded in .claude/sdd.json trunk; change later by an edit of .claude/sdd.json
A-nn | Generated diagram view | none | the framework ships no extractor | recorded in .claude/sdd.json diagram_command, empty; change later by writing the command into the key
A-nn | docs/diagrams/ seeded | yes, which arms the close's diagram checks | the diagrams start in step with the code | recorded in the directory; change later by deleting it, and every reader behaves as before
A-nn | Em-dash scan | off | a project's own style | recorded in .claude/sdd.json scans.emdash and golden rule 1 of CLAUDE.md; change later by setting scans.emdash to true AND editing golden rule 1 by hand (no refresh rewrites it)
A-nn | Approval attestation | off | signing needs a custody the team declares | recorded in .claude/sdd.json attestation; change later by a config edit and a custody declaration
A-nn | CODEOWNERS owner | none when solo (the file is left out); a team: ask me later | a reviewer needs a second person | recorded in .claude/sdd.json profile, or the owner slot of .github/CODEOWNERS; change later by /setlist:upgrade grow, or by writing the owner (/setlist:validate reports the slot)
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
  ask me later. A line left for later reads "ask me later" as its default and
  "not set" as its why, in the chat as on disk. Never assume a default without
  its line.
- No default is taken before it is shown. A default that phase 2 or
  `/scaffold` finds it needs and the table did not show stops phase 2: show it
  with its id and its question, and get the answer, before you write it.
- Use one id series: `A-nn` for every register line, and the same id when a
  line is carried into Open questions; keep question and round labels out of
  the written register.
- What has changed since this framework edition was written (tooling, models,
  workflow), Part 8's first item, is read, not asked. Read the build with
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/model-probe.sh" --which`: it prints the
  probe's first line (the binary of this session, the route that chose it and
  its version) and starts no session. Compare the version with Part 2's
  compatibility table; the models come from the probe below when item 14 says
  run it. Write each difference as a default line, and ask only what a reading
  cannot show, as a numbered item. The sizing line goes into
  `steering/product.md`. For a UI project, read
  `${CLAUDE_PLUGIN_ROOT}/skills/new/references/ui-design-surface.md` before item 15.
- Say where the session stands at the end of every round of questions, in
  one line above the next round: the round, the rounds its mode has left at
  most, and what it has so far by count. Decided counts the register lines
  answered and the decisions written; open counts the questions and "ask me
  later" lines still standing. Ordinary mode has one round:
  `Round 1 of 1 (ordinary): 0 decided, 12 to answer, 18 defaults shown; next,
  the stamp.` Deep and estate count the first round, the team round where
  there is one, the six deep rounds and the foundational decisions: `Round 4 of 9
  (deep): 21 decided, 5 open; next, data.` A second round on one topic keeps its
  number with a letter (`Round 4b`).
- When item 14 is answered, read `${CLAUDE_PLUGIN_ROOT}/skills/new/references/model-probe.md`
  and follow it.
- Verify `jq` in the same environment check (`command -v jq`), for its
  default line. The stamp
  refuses before it writes anything when `jq` is missing or not working (it
  builds `.claude/sdd.json` with `jq`, and the three stamped GIT hooks fail
  closed without it; the session hooks report, or stay silent, and do not block), so
  check first rather than meet the refusal; a clean container is the common
  case, since jq is not in most default installs. Report the install command
  and let the user run it; install nothing yourself.
- When the user names the generated diagram view line, read
  `${CLAUDE_PLUGIN_ROOT}/skills/new/references/diagram-view.md` and follow it.
- For a team, the team answer at the sizing opens the team round as a second
  exchange (Part 8 Step 1): who else builds here and how many at once; whether
  the trunk is protected and by what; who approves a spec; who may flip it
  ACTIVE; what happens to a claim nobody touches for N days. The answers write
  a Team section in `steering/product.md`. Who may flip ACTIVE feeds the
  attestation, a register line that stays OFF by default and is never turned
  on by this round alone. The CODEOWNERS owner is a default line, not a question;
  the headless-build question stays where it is.
- In deep and estate mode, read `${CLAUDE_PLUGIN_ROOT}/skills/new/references/deep-rounds.md`
  and follow it: the pipelines question, estate mode's read and the six deep rounds.
- Run Step 2 foundational decisions WITH the user at full depth: items 5 to
  12 in ordinary mode, the deep rounds in deep and estate. This is the
  product of the whole session; do not compress it. The core data model gets
  the most effort.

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

Show `emdash_scan` as a register line in plain words ("Refuse em-dashes in
commits here?", default no); the stamp writes the answer to `.claude/sdd.json` as `scans.emdash`
either way, and stamps the golden rule that matches it. The stamp does not read `sizing`; it records the depth beside the
other answers. Leave `trunk` out for an empty target: the stamp records the
branch HEAD names, `main` once `/scaffold`'s `git init` runs. On a feature branch (a linked
worktree's) it refuses without one unless `origin/HEAD` is set. Leave `system_spec`
out for one repository.
The driver handle is item 13, asked with no value filled in: the handle
Setlist writes into each spec's `Driver:` line and the status record, both
tracked and pushed. Git's identity is never read, offered or written for it.
Write the answer as `user_email`; with none, or with no one to ask, leave the
line out, and say that the first flip then asks for it, and that a flip with
no one to ask parks until `identity.user_email` is declared in
`.claude/sdd.json`.

Then run:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/stamp.sh" .claude/stamp-answers.txt .`

When it stops with "cannot write ... here; nothing has been written" (or
"nothing has been changed"), stop and tell the human the two ways through:
run it from a terminal, or approve the unsandboxed retry when Claude Code
asks. Never edit settings, change the permission mode, or write the files
another way.

When the team round set a stale-claim rule, add `"stale_days": <N>` to
`.claude/sdd.json` after the stamp. Absent, the instance behaves as before.

After the stamp, read `${CLAUDE_PLUGIN_ROOT}/skills/new/references/stamp-output.md` and follow it.

Where the repository split named two or more repositories, read
`${CLAUDE_PLUGIN_ROOT}/skills/new/references/system-of-repositories.md` and follow it before phase 2.

## 5. Phase 2: tailored generation (the 20 percent that is the product)

Write only what encodes the decisions just made with the user: the steering
docs' content, the founding ADRs (entry plus index row, typically five), the
first specs per Part 8 Step 4 (spike 0000 if warranted, 0001 to 0003, later
ones as DRAFT or parking-lot rows; where the target already has a trunk or a
remote, number from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --next`),
`RUNBOOK.md` as the runbook instantiated with
this stack's exact commands, and every `[PHASE 2 SLOT: ...]` marker the stamp
left behind. No slot marker survives this phase. The register lands here too:
an **Assumptions** section in `steering/product.md` and in `steering/tech.md`,
each line with the user's answer, and every "ask me later" line by id under an
`## Open questions` heading in spec 0001 and in STATUS.md's open questions.
In deep and estate mode the deep rounds' answers land in the documents each
round names, and every crossing left open is one of those open questions.
The licence holder is the one item 3 named; where it was left for later it
reads "ask me later", and `/scaffold` asks for it, never filling it from git
config.
Seed `docs/diagrams/` in phase 2: read
`${CLAUDE_PLUGIN_ROOT}/skills/new/references/diagrams-seed.md` and follow it.

## 6. Hand off

Per Part 8 Step 5: point the user at RUNBOOK.md, name the next action in
specs/STATUS.md (normally `/scaffold`, then the spike or spec 0001), and note
that day-to-day Git runs through /setlist:checkpoint. The next action is the
first line of the reply; where a system repository has no git yet, print its
`git init` as one command.

Warn explicitly in the handoff text: nothing is committed yet. Session zero
leaves the instance as uncommitted files by design (the first commit belongs
to /scaffold, which also runs git init when no repo exists), so until
/scaffold runs, one stray deletion loses the whole session. Run /scaffold
next, before anything else.

## Gotchas (field-observed)

- Do not improvise vocabularies the templates already fix. A generated
  DECISIONS.md index once carried the status "Accepted" where the legend
  is ACTIVE / SUPERSEDED-by-NNN / INFERRED; the template header states the
  legend, use exactly those words.
- Non-interactive bootstraps (`claude -p`) under default permissions cannot
  read the plugin root (`part.sh` lives outside the project directory), and
  the run stalls on an approval that never comes. The permission stance is
  the operator's, set outside the plugin: say what stalled and
  stop, never choose or suggest a mode that turns prompts off.
