# Setlist

[![Claude Code plugin](https://img.shields.io/badge/Claude%20Code-plugin-d97757)](https://code.claude.com/docs/en/discover-plugins) [![Plugin version](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2FAlexCiortan%2Fsetlist%2Fmain%2Fplugin%2F.claude-plugin%2Fplugin.json&query=%24.version&label=plugin&color=blue)](https://github.com/AlexCiortan/setlist/blob/main/plugin/.claude-plugin/plugin.json) [![License: Apache-2.0 and CC BY 4.0](https://img.shields.io/badge/license-Apache--2.0%20%2B%20CC%20BY%204.0-lightgrey)](LICENSE) [![tests](https://github.com/AlexCiortan/setlist/actions/workflows/test.yml/badge.svg)](https://github.com/AlexCiortan/setlist/actions/workflows/test.yml)

Setlist is spec-driven development for Claude Code. You write the setlist, Claude Code plays it, and git hooks stamped into your repository refuse work that skipped the process. It is for one developer or a small team who would rather review than type. Every feature arrives through a spec you approved, and the spec outlives the chat, a compacted context and a swapped model.

![A real /setlist:new session zero, recorded live at 2.5x: the interview's decision forks, the two-phase stamp, the framework's own health check, and /scaffold making the first commit with gates green](https://raw.githubusercontent.com/AlexCiortan/setlist/assets/demo.gif)

## What it refuses, and where

Setlist acts in three places, and each refuses something different. Every refusal ends with a Next line: the one command or edit that clears it.

| Where | What runs there | What it refuses |
|-------|-----------------|-----------------|
| **Your Claude Code session** | Four session hooks | Its one deny stops the obvious spelling of a command that switches the git hooks off for its own run, and the Stop hook refuses once to end a turn with a spec change unstaged. The rest is advice to the agent: a warning when a write lands where the active spec does not cover it, and a pointer to the current state at each session start. It refuses nothing the git hooks do not also refuse. |
| **Your clone** | Three git hooks, and the trunk audit at push | A merge whose history skipped a spec, and at push any commit that did: feature code committed straight onto the trunk passes at commit time and is refused at push. A merge that brings feature code to the trunk without closing a spec or recording a chore is refused, and the audit reads the trunk's history by commit identity and ancestry. They hold under Claude Code, another agent or none. |
| **The pull request, on GitHub** | The forge check, a required status check | The same questions, asked in no clone the committer controls. Where the trunk requires the check beside a review, it governs the merge button, and a pull request that skipped a spec fails it. Added to a repository alone, it asks no spec question. Other forges are not supported. |

Anyone at the keyboard can still skip the clone's hooks: `--no-verify` does, and a fresh clone runs none until it is armed. Where the trunk requires it, the forge check is what holds then. So Setlist is a discipline control for cooperating use and no security boundary. A committer who crafts history to pass the checks can, and the routes are listed under [Known limitations](#known-limitations). [How Setlist thinks](HOW-SETLIST-THINKS.md) is the ten-minute account a lead can forward to a team, with how each layer holds. The documentation site is at [getsetlist.pages.dev](https://getsetlist.pages.dev).

## Quickstart

Your first day takes five steps, and the first two change nothing in any repository.

1. **Install it.** One shell command adds the marketplace and installs the plugin:

   ```
   claude plugin install setlist --marketplace AlexCiortan/setlist
   ```

   Inside Claude Code the same is `/plugin marketplace add AlexCiortan/setlist`, then `/plugin install setlist@setlist`.

2. **Watch it before you adopt it.** At the root of a repository you already have, run observe mode:

   ```
   /setlist:retrofit --observe
   ```

   It reads the repository's last 50 merges and prints every one the trunk audit would have refused, by commit and code. It installs and writes nothing.

3. **Start a project.** In an empty directory, on `opus` (`/model opus`, or `/model fable` for a complex project), run `/setlist:new` and drive session zero to its first commit. After every round it prints the round, the rounds its mode has left at most, and what is decided and open. For a repository you have, it is `/setlist:retrofit`; for an older instance, `/setlist:upgrade`, and `/setlist:upgrade grow` takes a solo instance to the full set. In ordinary mode, for one deployable, it asks one round of at most 15 numbered items, and shows every default before it takes one; its first reply opens with the Setlist version and the directory it loaded from, so you can see which install answered. A system of several deployables runs deep mode, which [How Setlist thinks](HOW-SETLIST-THINKS.md#what-it-costs) measures too.

4. **Close your first spec.** The checkpoint then names the form "A refusal I did not expect" for anything that fought you.

5. **Take it out, if you want to.** `/setlist:remove` shows what it would remove and asks first.

### What lands in your repository

Measured by a stamp into an empty git repository in ordinary mode, with no UI: 37 files, about 1.4 MB, of which the edition's three files are about 0.6 MB. A one-person repository stamped solo gets 36 files, about 1.4 MB: the same less the reviewed-paths file. The forge check added alone (`/setlist:retrofit --forge-only`) writes 5 files, about 0.4 MB. Each count includes the stamp record, `.claude/stamp-record.json`; the full and solo stamps print a count one lower, 36 and 35, because their closing line counts before the record is written.

**The solo set.** When session zero hears that no one else builds here, the stamp leaves out `.github/CODEOWNERS` and records `"profile": "solo"` in `.claude/sdd.json`. Every hook and check decides as in the full set on the same tree, and with no ownership file the parts that read one have nothing to apply: the close's refusal of files another owner claims, and the forge's review by code owners. What goes is the owner slot `/setlist:validate` would report until someone fills it, and the ownership advice the stamp and the refresh would print. `/setlist:upgrade grow` takes the instance to the full set later, and a refresh never adds the file back by itself.

| Where | What | Why it is there |
|-------|------|-----------------|
| `.githooks/` | `pre-commit`, `pre-merge-commit`, `pre-push`, `setlist-hook-lib.sh` | The git hooks that refuse, and the predicates they share |
| `.claude/hooks/` | `scope-hook.sh`, `regrounding-hook.sh`, `stop-hook.sh`, `bypass-deny.sh`; `trunk-audit.sh`, `forge-check.sh` | The four session hooks; the trunk audit and the forge check |
| `.claude/` | `settings.json`, `sdd.json`, `status.json`, `stamp-record.json` | The hook wiring and the deny and ask rules; the trunk, the role paths and the gates; the status record; what the stamp wrote, for `/setlist:remove` |
| `.claude/agents/`, `.claude/skills/` | `qa-verifier`, `close-reviewer`, `spec-reader`; `verify`, `scaffold` | The agents QA and the close review run as; the gate-command skill and `/scaffold` |
| `.github/` | `workflows/setlist-forge-check.yml`, `CODEOWNERS` (the full set only) | The forge check's workflow, and the reviewed paths |
| The root | `CLAUDE.md`, `AGENTS.md`, `README.md`, `ROADMAP.md`, `DECISIONS.md`, `.gitignore`, `.env.example` | The golden rules and the project's own documents |
| The root | `setlist.md`, `setlist-operations.md`, `setlist-changelog.md` | The project's copy of the edition |
| `specs/` | `STATUS.md`, `TEMPLATE.md` | The status board and the spec template |
| `steering/`, `journal/`, `src/`, `tests/` | an empty `.gitkeep` each | The directories session zero and the build fill |
| The clone's git config | `core.hooksPath`, `merge.ff`, and the two values they replaced | What arms the hooks, and what `/setlist:remove` restores |

A UI project also gets `.claude/skills/browser-qa/SKILL.md`, and one with the design surface `docs/design/INDEX.md`. Session zero then writes the steering documents, the first specs and `RUNBOOK.md` from your answers, and `/scaffold` makes the first commit.

### Requirements in detail

Setlist requires macOS, Linux, or Windows 11 with Git for Windows, and bash, git and `jq` on PATH. On Windows `jq` must be 1.7 or later. Without `jq` every governed commit is refused.

It requires a recent Claude Code: the floor and each later build it relies on are rows of the [compatibility table](plugin/setlist.md#compatibility-the-dated-table). Six behaviours rest on a Claude Code floor, each a FLOOR row of that table that `/setlist:validate` reads: the marketplace name and the fallback model chain the stamp writes, the design canvas, the re-grounding pointer reaching a resumed or continued session whole, the stamped deny and ask rules holding under sandbox auto-allow, the bypass deny blocking a command when it times out or cannot start, and the bypass deny reading a command the Monitor tool starts.

Run session zero on `opus`. For a complex project use the escalation tier of the model ladder: `fable` in the edition's Part 2 table, or `opus` without Fable access. Day-to-day building runs under `/model opusplan`. No plugin? Copy the edition's three files ([`setlist.md`](plugin/setlist.md), [`setlist-operations.md`](plugin/setlist-operations.md), [`setlist-changelog.md`](plugin/setlist-changelog.md)) into your project and ask a session on the same tier to run its bootstrap, retrofit or upgrade protocol. Claude Code leaves auto-update off for a marketplace that is not Anthropic's, so a new release reaches you when you run `claude plugin update setlist@setlist` and restart the session (`/plugin marketplace update setlist` refreshes the listing and leaves the installed version as it is), or once you turn auto-update on for the marketplace under `/plugin`, in the Marketplaces tab.

## What you get: the operating loop

`/setlist:new` is an architecture session you drive, and its first message says so. It decides the stack, the core data model, the scope and every default it writes down only with your approval. It never decides for you the boundaries, data ownership, the repository split or anything with a cost. You can ask it anything at the level you work at.

- Its second question asks how many deployables there are, who else builds here and what already exists. The answers pick a depth mode: ordinary for one deployable, deep for several with one round per topic, estate for a system already running as several repositories.
- The deep rounds take one topic each: boundaries and ownership, contracts between components, data, pipelines and deployment, failure modes and the riskiest integration, and observability last. Every crossing gets a named contract or an open question. A round ends when its decisions are written or you say enough.
- Every decision your idea leaves open is a numbered question or a default line in the assumption register: the default taken, why, and where it is recorded with how to change it later. A default stands unless you name it, and none is taken before it is shown. For one deployable, session zero asks in one round of at most 15 numbered questions, and a default it finds it needs while writing is shown and asked before it is written; in the deeper modes it asks the open decisions in order of consequence, three at a time. It reads the Claude Code build it runs under first, with `scripts/model-probe.sh --which`, which starts no session, and writes each difference from the edition's table as a default line. The licence holder is asked the same way as the Driver handle, with no value filled in.
- Its unit is the repository: a system of several repositories runs one instance in each, every one under its own hooks, and a change that spans them is a spec in each, citing the one system spec they share. For several repositories it records the repository split with its reason and writes the system spec first, `system.md` in a system repository with the contracts beside it. Each repository's first spec cites it in a `Cites:` line that `/setlist:validate` reads. The stamp runs repository by repository and stops at the first failure.
- `/setlist:retrofit` starts with the estate inventory. It reads each sibling you name without writing to it, shows each role path with its file count for you to confirm, and writes the system as it found it, every missing piece an open question.
- It stamps the hooks and an `AGENTS.md` pointer beside `CLAUDE.md` for other harnesses, and writes your first specs; `/scaffold` makes the first commit.

The golden rules in your `CLAUDE.md` tell the model that types to finish the spec and nothing more, and to claim a change done only after a real check ran. They also tell it to give options when asked, and to hand mechanical runs to the delegated tier while planning and the close review stay on the stronger ones. Under Claude Code's `opusplan` setting the Planner decides in plan mode and the Builder types in execution mode. The model rule: the edition binds each tier by its alias, never by a version, and records what each alias served as a dated reading. Your part is approvals, answers to parked questions and QA Pass 2; you never type code or Git. Each feature runs one loop, with your stack's commands in the generated `RUNBOOK.md`:

1. **Plan.** Shift+Tab into plan mode. The Planner re-grounds from `STATUS.md`, asks the real forks and proposes the next spec. You approve, and the Builder writes it. A read-only spec reader on the delegated tier lists the questions a Builder would still ask and every assumption you have not approved, and the Planner answers them in the spec.
2. **Branch.** `/setlist:checkpoint` makes the trunk claim first. The ACTIVE flip lands on the trunk and is pushed, after you approve the push, with the empty `spec/NNNN-<slug>` branch in the same atomic push. After every flip it prints what landed, what was pushed, who can see it and what is still only local.
3. **Build.** Small commits with the gates run. Ambiguities are parked in `STATUS.md` and never improvised. When the Builder loops on a bug, the `model-ladder` skill says when to escalate.
4. **QA Pass 1.** With gates green, the automated criterion check runs on the delegated tier and its report goes into the spec's Closing report. Delegated work runs through the Agent tool on `haiku` and never as a fork, which would run on your session's model. The journal line names the model that ran it.
5. **QA Pass 2.** You use the feature and spot-check at least one passed criterion.
6. **Close.** `/setlist:checkpoint` runs the close review: a second model on the Opus tier, in a fresh context, reads the diff against the spec's criteria and reports findings by file and line. You fix them, two rounds at most, and the call past them is yours. It merges `--no-ff`, and git refuses a close whose review did not pass.
7. **Next.** `STATUS.md` names the next action. Shift+Tab, repeat.

The checkpoint refuses to open a branch whose spec the trunk does not carry at ACTIVE, and a spec branch pushed before its ACTIVE flip is on the trunk is refused at push by `pre-push` (`SLH-CLAIM-NOT-ON-TRUNK`). In the close review, a criterion that rests on an assumption you left for later is a MAJOR finding, and the review's block records each round's effort line. Where your settings use `opusplan`, `/setlist:validate` re-runs its probe in both phases. It names a phase served by a model outside its tier, which a managed model allowlist changed after the stamp can cause, or by a model other than the one the stamp recorded. The edition's model table reads each alias per provider. On Claude Platform on AWS and the cloud-provider platforms `haiku` is a generation behind, and `/setlist:validate` names the Haiku generation that served it when it is not Haiku 5. Off the Anthropic API an alias can change what it serves between two runs of one Claude Code version. There `/setlist:validate` names the provider and prints the model every tier it probed was served, with the CLI version and the date.

## Commands and skills

| Command | What it does | Invoked by |
|---------|--------------|------------|
| `/setlist:new` | Bootstraps an empty directory: interview, decisions for your approval, the two-phase stamp. | You only |
| `/setlist:retrofit` | Inventories an existing codebase read-only, then fits the framework around what exists. With `--forge-only`, adds the forge check alone and nothing else; run without it and answered for one person over a forge add, grows it to the solo set in one step. | You only |
| `/setlist:upgrade` | Migrates an instance to the bundled edition on one docs-only chore branch, gates unchanged. A file an earlier release delivered and you never changed is brought up to date with no backup left behind; a hook, skill or agent you changed is kept beside the new one. | You only |
| `/setlist:gate` | Runs a roadmap stage-gate transition against the stage's exit criteria. | You only |
| `/setlist:checkpoint` | Spec-scoped Git: the branch, commits with a secret scan and an optional style check, the close checklist, the `--no-ff` merge. | You, or the model when about to commit |
| `/setlist:validate` | Health-checks the instance and reports findings, fixing nothing without approval. | You, or the model at a transition gate |
| `/setlist:board` | Reads the trunk and the remote: every spec by state with its driver, branch and age, and the collisions it can see. Refuses nothing. | You, or the model before a flip |
| `/setlist:journal` | Writes the numbered journal entry for a substantive session. | You, or the model after a substantive session |
| `/setlist:remove` | Shows what the unstamp script would take out of this repository and keep, asks first, then gives you the one command that removes it, run in a terminal outside the session. Keeps `specs/`, the status record and every file you changed; a file a refresh or a grow wrote and you did not change goes with the rest. On an instance with no record (stamped before 2.16.0), a file goes only where its bytes are those a released stamp delivered at that path, read from a list the plugin ships; every other file it reads stays, named, and the plan says which git settings it leaves. A directory goes only when this emptied it; never `specs/`. | You only |

`/scaffold` is no plugin command: `/setlist:new` generates it as a project-local skill. It wires the test harness, makes the first commit and arms the git hooks by setting `core.hooksPath` and `merge.ff`. Five reference skills load by themselves when they apply:

| Skill | Loads when | Carries |
|-------|------------|---------|
| `model-ladder` | A session weighs escalating | The escalation rules between model tiers |
| `planner-discipline` | Planning starts | The operating loop, the read budget, park-do-not-improvise |
| `spec-authoring` | A spec is being written | The spec template and the Closing report contract |
| `design-surface` | UI work routes through a design intake | The intake on `/design`, locked redlines committed as spec contracts, design QA on the branch |
| `diagrams` | A diagram is drawn or synced | The routing test, the drawing rules, five type references |

For UI work the design surface is Claude Code's `/design`. A design intake drafts the screens as artboards on a **design canvas** on claude.ai, and you pick one per screen. The locked redline, the picked artboards' exports and every decision the canvas's comments record are committed under `docs/design/` before the spec that builds to it goes ACTIVE, and design QA reads that committed redline. `/design` needs an interactive session signed in with a claude.ai account and the Design template on; without it, a mock made another way is committed by the same rule.

## Teams and diagrams

[Teams and diagrams](TEAMS-AND-DIAGRAMS.md) covers the team round and the driver key, the forge check and custody, the CODEOWNERS bridge, parallel specs, the gate tiers, the lite spec tier and the diagram checks.

## Why one spec at a time

One spec is active at a time, and no two agents write coupled code at once. For a person who directs and does not type, the bottleneck is how much code can be reviewed before the next thing is built on it. Ten features in parallel are not ten times the progress if you can review two. Read-only work (sweeps, probes, verification runs) fans out freely. Across a team, two people can each run a spec on their own branch: the audit refuses overlapping closes as above, and the forge check judges every merge. What Setlist does not have, by design, is a coordination plane inside one checkout. What it has instead is the spec board. `/setlist:board` reads the trunk and the remote from any clone, with no server, and shows every claim, its driver and branch, and every collision it can see. One spec number claimed twice is such a collision: the next number is taken from the trunk and the remote's spec branches, and when two cuts still collide the first trunk landing keeps it. The second is refused at push, `SLH-CLAIM-NUMBER-TAKEN`. Two ACTIVE specs declaring one file is another. The board refuses nothing, and it cannot see a claim nobody pushed. At every session start the re-grounding hook names the remote's other spec branches, from the last fetch and with its age (or that the age is unknown), making no network call. The push race is the lock: when two people flip one spec, git refuses the second push, and the checkpoint fetches and reports who holds the spec. The board shows stale claims, ACTIVE specs whose branch has had no commit for `stale_days` (seven by default), with their drivers, and counts ACTIVE specs per driver without limiting them.

## Known limitations

The guarantee lives in the git hooks, and the session hooks carry no part of it; the push-time trunk audit stands between unreviewed work and a shared trunk. Read the list as a threat model. Each bullet is a fact about git, the forge or the harness that a hook cannot refuse, and each release's adversarial review tests those routes on the shipped bytes. Design boundaries are decisions with a date and a reason, open limitations are defects with a status, and upstream conditions are outside this project's control. [LIMITATIONS.md](LIMITATIONS.md) has each bullet's full text, what to do, and the history.

### Design boundaries (18)

<details><summary>Show the design boundaries</summary>

- **Git hooks are per-clone, and the tracked directory narrows that without closing it.** A fresh clone has the hooks but not the config that points at them, so it is unprotected until `refresh-instance.sh --apply` runs, and the forge check is the layer that does not live in a clone.
- **`--no-verify` and `SETLIST_SKIP_HOOKS=1` skip the git hooks, the push-time audit included.** Every git hook reads the variable first, `SETLIST_SKIP_TRUNK_AUDIT=1` is the narrow escape, no refusal names either, a `/ship` or `/steward` watch runs its own git commands with the hooks off, and the forge check, which still reads those commits on the pull request, has no such flag.
- **git allows one `core.hooksPath`, so Setlist runs another hook manager's hooks through its own rather than beside them.** Each Setlist git hook runs the other manager's hook of the same name beside its own verdict, and a manager that re-points `core.hooksPath` on install switches Setlist off until the next session start reports it.
- **`git merge --ff-only`, `--ff` and `--squash`: a fast-forward fires no merge hook, and squash needs one flag under the stamped setting.** A fast-forward runs no merge hook and a plain `--squash` fails under the stamped `merge.ff=false`, while the push-time audit reads a one-commit close and refuses a multi-commit fast-forward.
- **The trunk audit's frame is declared in `.claude/sdd.json`, the trunk by name and the baseline by commit, and a declaration is a claim under the same custody as the rest of `.claude/`.** A merge onto a branch with another name than the recorded trunk leaves the layer silent, and a key moved forward walks less, so review it as you review the hooks. At push the audit skips the commits this clone recorded as clean in `.git/setlist/audit-record`, a file the session hooks do not guard; the first push in a fresh clone walks the whole frame, and so does the first after anything in the record's key changes: an upgrade, a new git, bash, jq or core tool, or a change to the trunk, the roles, the rule baseline or the diff and merge settings.
- **The push-time hooks read only the branch and tag namespaces, so a push to a review-ref namespace is ungoverned by them.** A push to Gerrit's `refs/for/<branch>` or any other namespace skips the content scan and the trunk audit, the hook reports the skip by name, and the ways through are to push the trunk directly or to require the forge check.
- **Secret and style scanning is best-effort early warning, not a guarantee.** The scan reads a rendering the repository controls, with a first-cut pattern set, so it catches accidents on the ordinary path and nothing more, and it reads every staged line, vendored code and fixtures included, unless `scan_exclusions` in `.claude/sdd.json` names the paths, each skip printed with the glob that matched it.
- **A checkout decides which hooks exist: a branch that does not carry `.githooks/` runs no git hook, and commit and merge time read the checked-out `.claude/sdd.json`.** A branch that never carried Setlist leaves git no hook to run, `pre-push` reads a pushed commit's own `.claude/sdd.json` when the checkout has none, and the forge check refuses a pull request whose head carries none.
- **The set of tested platforms is a list, not a proof.** The suite runs on Linux under two awks, on macOS under bash 3.2 with the BWK awk, and on Windows 11 under Git Bash (a smoke at every push, the full suite from time to time), and the list is extended, never restated as a proof. On an ARM Windows machine, x64 Git for Windows runs under emulation, where a hook can die after deciding to refuse and git reads it as passed.
- **The close review is a second model on your own account: it shares the builder's blind spots on taste, not on bytes, so its block is a verdict per criterion and never a grade.** It reads bytes against criteria in a fresh context, and QA Pass 2 and the decision at its two-round cap, recorded as `ACCEPTED-BY-HUMAN`, stay yours.
- **A diagram check compares a claim to a diff and a lockfile to a command's output; it does not judge whether a drawing is true of the code.** The checks establish that the files the closer named are the files the commit touched, that every path-shaped node inside the repository exists, and that a generated view equals its command's output.
- **The session layer persuades; its one deny is a nudge a crafted command passes.** The scope hook's warning reaches the agent, which may judge the write harmless and proceed. Variable expansion, misread spellings, a persistent `core.hooksPath` change (`[SR-HOOKS-NOT-ARMED]`), another interpreter, a skill's injected shell command and a command the Monitor tool starts, below the build the compatibility table names, pass the deny, a hook whose matcher is not a valid pattern never runs, and in a project's cloud thread no session hook runs at all.
- **The forge check reads what the forge exposes: it governs the merge button only where the trunk requires it, reads the trunk's protection as it stands now, and runs the pull request's own copy of itself.** The stamped check is a report until the trunk requires it beside a review and review from Code Owners, it cannot require itself, and a pull request that edits the workflow or the hooks is judged by its own edit. Added to a repository alone (`"profile": "forge"`, 2.20.0), the check asks no spec question and nothing runs at a commit or a push; a change to the scan keys or the push gate is judged under the base's as well, and the enforcement-path report names it; it is not added where `.githooks` is the hooks path, `.githooks` holds a `pre-push` hook or `.claude/hooks` holds a trunk audit, and it honours `forge` only where the tree that records it carries none of those and no stamp record of another mode. A commit made straight on the trunk can set the key, and a push straight to the trunk is outside every pull request, so the forge check judges neither.
- **The CODEOWNERS bridge reads a subset of the file's grammar, and a pattern is a claim about paths.** Sections, negations and character classes are refused by name, and only email owners resolve locally.
- **A declaration is a claim, not a verified fact: the single-parent close arm is as strong as your `Owns:` lines, and the integrity chain as strong as where your signing key lives.** The hooks verify that a close's files are covered by its `Owns:` lines and never that the lines are true, and a signature proves a key was used, never that a person decided.
- **A session killed from outside fires no Stop, and the Stop hook is a nudge, never a lock.** The Stop hook refuses once to end a turn with an unstaged spec or `specs/STATUS.md` change, a turn a person interrupts fires no Stop, and the git hooks are what refuse the work.
- **One repository is one instance: no gate reads across repositories, and a change that spans them is governed by each repository's own hooks and by a citation no hook verifies.** A change across two repositories is a spec in each, and whether the pair agrees is a reviewer's question.
- **Deliberate evasion: a committer who crafts history to pass the trunk audit can, and the list of known routes is maintained rather than complete.** A chained merge hides unspecced work behind a compliant close, five sideways commands pass when composed with a close that declares no ownership, and an edit inside a merge's conflicts reads as resolution.

</details>

### Open limitations (0)

None stands at 2.21.0: the two that stood at 2.9.0 were fixed in 2.11.0. [Full text.](LIMITATIONS.md#open-limitations-0)

### Upstream conditions (0)

None stands at 2.21.0: the one that stood, a timed-out hook read as a skipped gate, left when the bypass deny began to block on failure; what still skips is in the session layer's bullet above. [Full text.](LIMITATIONS.md#upstream-conditions-0)

## Repository contents

| File | What it is |
|------|------------|
| [`setlist.md`](plugin/setlist.md), [`setlist-operations.md`](plugin/setlist-operations.md), [`setlist-changelog.md`](plugin/setlist-changelog.md) | The framework edition, the single source of truth, in three files: the core (Parts 1 to 6), the operating protocols and appendices (Parts 7 to 10 and Appendices A to D, the spec template and the refusal index among them), and the Changelog with the per-edition upgrade deltas. The version is stated inside each file. |
| `plugin/` (its `.claude-plugin/`, `skills/`, `templates/` and `scripts/`, beside the edition), `.claude-plugin/marketplace.json`, `test/`, `.github/` | The plugin, a binding of the edition, in its own folder with its licence and a short README; the marketplace entry that names the folder; the hook suite and the workflow that runs it on every push. |
| [`HOW-SETLIST-THINKS.md`](HOW-SETLIST-THINKS.md), [`LIMITATIONS.md`](LIMITATIONS.md) | The ten-minute account a lead forwards to a team, and every boundary in full. |
| [`TEAMS-AND-DIAGRAMS.md`](TEAMS-AND-DIAGRAMS.md) | What Setlist adds for a team and for diagrams, most items linking their boundary. |

## Versions

The current edition of the framework document is **[setlist.md](plugin/setlist.md)** with its two companion files, [setlist-operations.md](plugin/setlist-operations.md) and [setlist-changelog.md](plugin/setlist-changelog.md) (edition v1.29, the fail-closed edition; the version lives inside each file). You do not need to read it to start; Part 1 in `setlist.md` and Part 10 in `setlist-operations.md` are the short way in. The edition version counts the protocol and moves when the document changes what a gate asks or what a close writes. The plugin version counts the binding (`plugin/.claude-plugin/plugin.json`, 2.21.0) and moves on every release of the tooling, edition turn or not. The plugin counter restarted at 1.0.0 when the plugin was renamed to `setlist`. So the releases 1.6.0 through 1.8.0 that the edition's changelog names belong to the pre-rename plugin, and a Setlist version below them is not a downgrade.

Without the plugin, the edition is three Markdown files in `plugin/`, read in order: `setlist.md` (the core, Parts 1 to 6), `setlist-operations.md` (Parts 7 to 10 and the appendices, the spec template among them, and Appendix D, a table of refusal codes generated from the shipped shell to look a code up in rather than to read through) and `setlist-changelog.md` (what each edition changed, and what an upgrade into each delivers).

## Contributing

[Open an issue](https://github.com/AlexCiortan/setlist/issues) with what held and what fought you; the form "A refusal I did not expect" is for a refusal. [CONTRIBUTING.md](CONTRIBUTING.md) says how changes land, and [SECURITY.md](SECURITY.md) how to report a security problem. **What the package carries:** at hook time the plugin fetches nothing and runs only the commands your `.claude/sdd.json` declares. The stamped workflow installs `jq` and a pinned Mermaid parser. The forge check reads no credential and makes no network call: the stamped workflow asks the forge through the forge's own action, with the workflow's own token, and hands the check the answers as a file. The tokens and secrets the test suite uses are fixtures, joined from parts when the suite runs: strings the scans must refuse, so the suite can show they do, and no shipped file carries one whole. The recording at the top of this page is a real session captured on screen, kept outside the package; the package's one image is its icon.

## About the author

Built by [Mihai Alexandru (Alex) Ciortan](https://www.linkedin.com/in/alexciortan), Principal Architect with 15+ years of enterprise platform engineering at one of the world's largest game publishers and part-time CTO at DEIO. The framework is distilled from running real projects with Claude Code end to end, and this repository is maintained under the discipline it describes.

## License

© 2026 Alex Ciortan. The code (`plugin/scripts/`, `plugin/templates/`, `plugin/skills/`, `test/` and `.github/`) is released under the [Apache License, Version 2.0](LICENSE), and each stamped hook and script says so in an SPDX line at its top. The framework document, [setlist.md](plugin/setlist.md) with [setlist-operations.md](plugin/setlist-operations.md) and [setlist-changelog.md](plugin/setlist-changelog.md), and the prose beside it are released under the [Creative Commons Attribution 4.0 International License](LICENSE) (CC BY 4.0): use, adapt, and share it, including commercially, as long as you give appropriate credit. Suggested attribution: "Setlist, a spec-driven development framework by Alex Ciortan, licensed under CC BY 4.0." Both texts are in [LICENSE](LICENSE).
