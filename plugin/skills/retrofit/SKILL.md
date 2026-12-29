---
name: retrofit
description: Fit Setlist around an existing codebase, a read-only inventory first and then the stamp
argument-hint: "[--observe | --forge-only]"
disable-model-invocation: true
---

You are retrofitting the framework onto an existing codebase. The protocol is
the edition bundled with this plugin: follow it as written, and on any
conflict it wins.

Load the protocol first. Run:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 8b`
and follow that text (the Retrofit Protocol) for everything below.

Your FIRST message opens with the contract (Part 8 Step 1, which Part 8b Step 2
follows), before any question, the observe question included (not under
`--forge-only`). Say that this is
an architecture session the user drives. Then three sentences: "I decide the
stack's future, the core data model, the scope and every default I write down
only with your approval." "I never decide boundaries, data ownership, the
repository split or anything with a cost for you." "Ask me anything at the
level you work at; I keep going until you stop me."

## The forge check alone (`--forge-only`)

With `--forge-only`, follow Part 8b's section "The forge check alone" and
nothing else here. Ask one question, the trunk (found in section 4's order,
confirmed by the user). Write an answers file outside the repository with
`profile=forge` and `trunk=<the answer>`, run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/stamp.sh" <that file> .`, show what it
prints, and stop at a refusal with its Next line. On success: commit the five
files on a branch and open the pull request.

## 0. Observe, on request, before anything is written

Invoked with `--observe`, run the read first and ask nothing before it: steps
1 to 3, with no question. Only when the flag was not given, your FIRST
question: "Before anything is written: do you want to see what Setlist would
have refused over this repository's last 50 merges? It installs nothing and
writes nothing." A yes runs steps 1 to 3; a no, or no answer, goes straight to
section 1. The read covers every commit the trunk took over those merges, direct
commits included, and goes back to the first commit where there are fewer.

1. Find what the read needs, read-only: the trunk (the branch this project
   merges onto, in section 4's order) and the de-facto role
   paths (where the feature code lives; the tests role too). This is the part
   of section 2's inventory the audit needs, nothing more yet.
2. Run, from the repository root:
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh-instance.sh" --observe --trunk <trunk> --role <path> [--role <path> ...] .`
   (`--merges N` reads another count). It reads a private clone and changes
   nothing in the repository. On a long history it takes minutes: say so.
3. Quote its output to the user verbatim: the range it read, then every commit
   the audit WOULD have refused, by its code, what the code means and the
   subject of the commit. Say what it is: a reading of
   their history as if they had adopted Setlist at the range's start, not a
   verdict on them, and exit 0 means the read completed.
4. If the user asks what adopting changes inside a session: the stamped ask
   rules still prompt in auto mode, and the git hooks refuse whatever the
   session allows.
5. Invoked with `--observe`: stop here, and say that `/setlist-sdd:retrofit` without
   it adopts. Otherwise continue at section 1.

## 1. Gather conversationally

- What the software does and its history, in a paragraph.
- The working mode (the user writes code too, or reviews only) and known
  constraints.

## 2. Inventory first (Part 8b Step 1, read-only)

Run Step 1 as the Part writes it, its question first, and show the inventory
report to the user BEFORE any interview question. Never write to a sibling
repository unless the user asks for that write in this session. Read the
contributors from `git shortlog -sn HEAD`. The interview confirms the sizing, which
selects the mode: ordinary for one deployable, deep for several, estate for a
system already in several repositories. For deep or estate, load
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 8` before the interview.

The role paths come from one mechanical scan, never from the defaults. Run
the inventory scan from the repository root and show its output in the report:

```sh
git ls-files | awk -F/ '{ top = (NF > 1) ? $(1) : "."; k = split($NF, part, "."); ext = (k > 1) ? tolower(part[k]) : "" } ext ~ /^(c|cc|cpp|cs|go|java|js|jsx|kt|m|mjs|php|py|rb|rs|scala|sh|swift|ts|tsx|vue|dart|ex|exs|clj|lua|r|sql|hs|ml|fs|elm|erl|zig)$/ { n[top]++ } END { for (d in n) printf "%d %s%s\n", n[d], d, (tolower(d) ~ /^(test|tests|spec|__tests__|e2e|testing)$/ ? " (tests)" : "") }' | sort -rn
```

No dollar sign may stand directly before a digit in that block, because the host
substitutes a skill's arguments there. Show each candidate with its count and ask for a
yes per path before writing it: propose `src_role` from the first candidate not
marked `(tests)` and `tests_role` from the first one marked; never write `src`
or `tests` unless the scan lists them. Where the scan finds several code
directories, or none, ask which paths hold the code and the tests. When the user names several,
stamp with one and list the rest in `.claude/sdd.json`'s `roles` after the stamp
(a role is a string or a list of strings).
Where the stamp refuses `Specs`, `Steering`, `Journal` or `.Github` because the
filesystem folds case, show its rename line to the user and
re-run after their rename.

## 3. Interview (Part 8b Step 2)

Part 8b Step 2 carries the rules. Every decision the inventory leaves open is a question or a
register line (`A-07 | decision | default taken | why | recorded in <where>;
change later by <how>`), answered inline: keep, change, or ask me later. Each
question carries your recommendation. What
the inventory found is written as lines the same way. Where the inventory
cannot name the deployables, the users and the core data, derive first: the
open decisions in order of consequence, three at a time, before proposing
anything. Open with what has changed since this edition was written, read
where a reading can show it and asked only for the rest. Phase 2 writes the
lines into the Assumptions sections of
`steering/product.md` and `steering/tech.md`, and the "ask me later" ones into
spec 0001's `## Open questions`. A default taken while writing is shown and
answered first.

Ask the team round too: who builds here and how many at once, how the trunk is
protected, who approves a spec, who may flip it ACTIVE, and what happens to a
claim nobody touches for N days. The answers write a Team section in
`steering/product.md`, and the stale-claim answer becomes `"stale_days": <N>`
in `.claude/sdd.json` after the stamp. The approval attestation is a register
line, default OFF.
An answer of one person writes `profile=solo` into the answers file. Where the
stamp refuses it over an existing `.claude/sdd.json` (`ST-PROFILE-KEPT`), add
`"profile": "solo"` to that file by hand first, or leave the profile line out.

Show `diagram_command` as a register line too, default none, its question: is
there a command that prints this project's structure as one Mermaid block (an
import graph, a schema dump)? A yes is recorded in `.claude/sdd.json`, and its
committed output under `docs/diagrams/generated/` must then equal what it
prints at every close.

For a codebase with a UI, ask whether design-heavy entries route through
Claude Code's `/design`. Yes commits the instance to an interactive session
per intake, and to each locked redline and its artboard exports committed
under `docs/design/` before the spec that builds to it goes ACTIVE. Mocks the
codebase keeps elsewhere are committed there too. The answer is the answers
file's `design_surface`.

Verify the environment in this round too: the `opusplan` live probe
(`bash "${CLAUDE_PLUGIN_ROOT}/scripts/model-probe.sh" --plugin-dir "${CLAUDE_PLUGIN_ROOT}"`, two short headless
sessions of the user's quota, said before it runs; keep its `served planning`
and `served execution` ids for the answers file), and
`command -v jq`. The stamp refuses without a working `jq` before it writes
anything. Report the install command and let the user run it; install nothing
yourself.

## 4. Phase 1: the mechanical stamp

Write `.claude/stamp-answers.txt` (KEY=VALUE) with `mode=retrofit`, the
src_role and tests_role paths section 2 found, and the
trunk: the branch merged onto, found in the upgrade skill's order
(the branch you are on if it is the one merged onto, then the local branch
whose upstream is the remote's default, then the remote's default, then main),
never the remote's default by itself:

```
project_name=<name>
stack=<short stack id>
working_mode=<review-only | developer-writes>
ui=<yes|no>
planning_model=<the id on the probe's "served planning" line, or empty>
execution_model=<the id on the probe's "served execution" line, or empty>
design_surface=<yes|no>
emdash_scan=<yes|no: whether commits here refuse em-dashes; a register line, default no>
src_role=<the scan's first candidate>
tests_role=<the scan's first (tests) candidate>
trunk=<the branch this project merges onto, a plain local branch name>
sizing=<ordinary | deep | estate, the mode the sizing selected>
system_spec=<an estate of repositories only: the system spec's path from this repository, or its URL>
user_email=<the driver handle the user gave, or leave the line out>
profile=<solo when the team round answered one person; otherwise leave the line out>
mode=retrofit
```

Ask once, with no value filled in, which handle Setlist writes into each
spec's `Driver:` line and the status record, both tracked and pushed. Git's
identity is never read, offered or written for it. Write the answer as
`user_email`; with none, or with no one to ask, leave the line out, and say
that the first flip then asks for it, and that a flip with no one to ask parks
until `identity.user_email` is declared in `.claude/sdd.json`.

For an estate of several repositories, write `system.md` and its bootstrap
plan first (Part 8 Step 3), one step per repository the user
adopts, its role paths from that repository's own tree. The system repository
is not stamped as an instance unless the user asks for it. Walk the plan step
by step: the repository's answers file with `system_spec=`, the
stamp in retrofit mode with its exit code printed on a line of its own, its
phase 2, one progress line, and a stop at the first exit other than 0.

Then run:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/stamp.sh" .claude/stamp-answers.txt .`

When it refuses with a "cannot write" line and "nothing has been written",
stop and tell the human the two ways through:
run it from a terminal, or approve the unsandboxed retry when Claude Code
asks. Never edit settings, change the permission mode, or write the files
another way.

In retrofit mode the stamp skips files the repo already has (it reports them);
merge the framework content into those by hand in phase 2.

- **`AGENTS.md` and no `CLAUDE.md`:** tell the user BEFORE running
  the stamp that the new `CLAUDE.md` will shadow their `AGENTS.md`, because
  Claude Code reads `CLAUDE.md` where both exist.
- **An ownership file** at `.github/CODEOWNERS`, at the root or in `docs/`: the
  stamp leaves it and adds none beside it. Phase 2 adds the
  four protected paths (`/.githooks/`, `/.claude/`, `/specs/attest/`,
  `/.github/`) to that file under the team's own owner, and none under
  `profile=solo`.

Fill `gate_command`, `gates.close` and `gates.push` in `.claude/sdd.json` with
the repo's real full-suite command, and set `scaffolded` to true once it runs:
from then on an empty `close` is refused at every close and an empty `push` at
the forge check, even with `gate_command` set. Verify that it runs the way the
hooks will run it:

    command -v jq >/dev/null 2>&1 || { echo "jq is not installed, so the gate command was not read: install jq first"; false; } && { bash -c "$(jq -r .gate_command .claude/sdd.json)" >/dev/null 2>&1; echo $?; }

After the stamp, record every code location of a spread layout, and for a
flat-root repo its real code files
(for example `["index.js", "lib"]`). Never record `"."`: the git hooks refuse
it (`SLH-ROLES-SHAPE`).

## 5. Phase 2: generation with the retrofit differences (Part 8b Steps 3 to 5)

Follow the loaded Part. The whole retrofit lands as ONE commit on the default
branch with message prefix
`framework:` (a grow of a forge add: on its branch, by pull request).

For an estate of several repositories, each repository's `structure.md` points at
`system.md`, and each spec 0001 cites it in a `Cites:` line.

Draw two diagrams under the `diagrams` skill's rules: `docs/diagrams/context.md`
(L1), which opens with the four-line header from
`${CLAUDE_PLUGIN_ROOT}/templates/root/DIAGRAM-HEADER.md`, with
`Synced by: retrofit`, and the L2 block at the bottom of
`steering/structure.md`, its header folded into the prose around it. In
the L2 block, a box you cannot point at a path for does not go in. Show
the user both before the retrofit commit, and redraw now what they cannot read as
true of their code. Tell them that a file under `docs/diagrams/` with that header
arms the close's diagram checks from the first spec onward, and that a project
that would rather not opt in yet deletes the directory and leaves
`diagram_command` empty.

## Gotchas (field-observed)

- The stamp can collide with an existing file by case, a stamped `README.md`
  beside the repo's `readme.md`. Keep the repo's file, remove the stamped
  duplicate, and record the call in the retrofit commit.
