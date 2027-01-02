# Setlist

[![Claude Code plugin](https://img.shields.io/badge/Claude%20Code-plugin-d97757)](https://code.claude.com/docs/en/discover-plugins) [![Plugin version](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2FAlexCiortan%2Fsetlist%2Fmain%2Fplugin%2F.claude-plugin%2Fplugin.json&query=%24.version&label=plugin&color=blue)](https://github.com/AlexCiortan/setlist/blob/main/plugin/.claude-plugin/plugin.json) [![License: Apache-2.0 and CC BY 4.0](https://img.shields.io/badge/license-Apache--2.0%20%2B%20CC%20BY%204.0-lightgrey)](LICENSE) [![tests](https://github.com/AlexCiortan/setlist/actions/workflows/test.yml/badge.svg)](https://github.com/AlexCiortan/setlist/actions/workflows/test.yml)

Setlist is spec-driven development for Claude Code. You approve a short spec, Claude Code builds it, and git hooks that Setlist writes into your repository (it calls that stamping) refuse work that skipped the process. It is for one developer or a small team who would rather review than type. Every feature arrives through a spec you approved, and the spec outlives the chat, a compacted context and a swapped model.

![A real first session, recorded live at 2.5x under the plugin's earlier name: the interview, the files it writes, the health check, and /scaffold making the first commit with its tests passing](https://raw.githubusercontent.com/AlexCiortan/setlist/assets/demo.gif)

## Is it for you

A **spec** is a short file that says what one piece of work will do, what it will not do, and how anyone will know it is done. You approve it before code is written. A **close** is the merge that brings the finished, reviewed spec to the trunk, the branch you merge onto. A **chore** is a change to no product behavior, such as a dependency bump: it takes one recorded line in `specs/STATUS.md` instead of a spec.

- **It fits** when the bottleneck is how much code you can review before the next thing is built on it. One spec is active at a time in a checkout. Ten features in parallel are not ten times the progress if you can review two.
- **It costs** hooks and documents in your repository, a merge commit for every close, and your time: approvals, answers to open questions, and trying each feature yourself. If you want the agent to run ahead of you, it is the wrong tool. The plugin is free, and the model usage is on your Claude account. [What it costs](HOW-SETLIST-THINKS.md#what-it-costs) has the measured time of the setup interview.
- **It is a discipline control for cooperating use and no security boundary.** Anyone at the keyboard can skip the clone's hooks with `--no-verify`, and a fresh clone runs none until it is armed, its git settings pointed at them. A committer who crafts history to pass the checks can. [Known limitations](#known-limitations) lists the routes.

[How Setlist thinks](HOW-SETLIST-THINKS.md) is the ten-minute account a lead can forward to a team. The documentation site is at [setlist.strongdefaults.com](https://setlist.strongdefaults.com).

## What you need

- macOS, Linux, or Windows 11 with Git for Windows.
- bash, git and `jq` on PATH, `jq` 1.7 or later on Windows. Without `jq` every commit in a repository that runs Setlist is refused.
- A recent Claude Code. Some behaviours need a minimum build, such as the stamped deny and ask rules holding under sandbox auto-allow (permission rules in your project's settings). The [compatibility table](plugin/setlist.md#compatibility-the-dated-table) lists them, and `/setlist-sdd:validate` checks yours.
- In an organization with zero data retention, read what Part 2 of the framework document says of the [planning tier](plugin/setlist.md#part-2---two-roles-one-tool) before you plan on `opus`: for the newest model behind that alias, Anthropic must first confirm that your organization is eligible, and Part 2 names the setting that keeps the model before it.

## Install

The product is Setlist. Its plugin and its commands are named `setlist-sdd`, and the install id is `setlist-sdd@setlist`.

```
claude plugin install setlist-sdd --marketplace AlexCiortan/setlist
```

That line needs Claude Code 2.1.292 or later. Inside Claude Code the same is `/plugin marketplace add AlexCiortan/setlist`, then `/plugin install setlist-sdd@setlist`. Installing this way changes no repository. Install the plugin whole. A website that lists skills may offer one Setlist command on its own, and most commands copied that way do not work, because the plugin scripts they run are not copied with them.

A new release reaches you when you run `claude plugin update setlist-sdd@setlist` and restart the session, or once you turn auto-update on for the marketplace under `/plugin`.

Before 2.22.0 the plugin was named `setlist` and its commands began `/setlist:`. If you installed it then, or those commands are gone, run `claude plugin marketplace update setlist`, then `claude plugin install setlist-sdd@setlist`. If you installed it with `--scope project`, run both in that project, end the second with `--scope project`, and commit the change to `.claude/settings.json`. Then restart the session. Each command keeps its name after the new prefix: `/setlist:upgrade` is now `/setlist-sdd:upgrade`.

## Quickstart: to your first closed spec

**Try it on history first.** At the root of a repository you already have, `/setlist-sdd:retrofit --observe` reads your trunk back over its last 50 merges, or to its first commit where there are fewer. It prints every commit the trunk audit, the check that reads the trunk's history at each push, would have refused, and says in one line what each refusal code means. It installs and writes nothing.

1. **Start.** In an empty directory, open Claude Code on `opus` (`/model opus`, or `/model fable` for a complex project if you have Fable access). Run `/setlist-sdd:new` with a paragraph about your idea. This first session is called session zero. It needs no git repository and no remote yet.
2. **Answer.** For one deployable, an app or service that ships by itself, it asks one round of at most 15 numbered items, and a second about the team if others build here. It shows every default beside them. A default stands unless you name it. It asks once more before it writes, then stamps the hooks and writes the project's documents and first specs.
3. **Run `/scaffold` next, before anything else.** If Claude Code answers that the command is unknown, restart it in the same directory and run it. A headless session on Claude Code 2.1.358 needed that restart. Nothing is committed until `/scaffold` has run. It sets up the stack and its tests, arms the git hooks and makes the first commit.
4. **Plan.** Start a new session, so the session hooks load. Day-to-day work runs under `/model opusplan`: Opus plans, Sonnet builds. Shift+Tab into plan mode and say "spec 0001 is next". Read the spec's goal, its out-of-scope list and its acceptance criteria, answer the questions, and approve. Claude then writes the spec file, and building waits for step 6. A read-only agent lists what a builder would still have to ask, and Claude answers it in the spec.
5. **Open it.** `/setlist-sdd:checkpoint` marks the spec ACTIVE, in work, on the trunk and opens the branch `spec/0001-<slug>`. It asks before it pushes, and with no remote it pushes nothing.
6. **Build.** Say "build 0001". Claude makes small commits and runs your tests as it goes. A question it cannot settle is written to `specs/STATUS.md` and put to you. When it is done, an automated check runs the work and reports PASS, PARTIAL or FAIL for each criterion.
7. **Try the feature yourself,** and check at least one criterion by hand. If something is wrong, say so and have it fixed before you close.
8. **Close it.** `/setlist-sdd:checkpoint` again. It drafts the spec's Closing report and asks you for the verdict on each criterion, for what you checked by hand, and whether the architecture diagrams changed. The report's test map lists each test added, changed or removed, and the break it catches. A second model reviews the diff, and Claude fixes what it finds. After two rounds you decide. Then it merges with `--no-ff`, and git refuses a close of feature code whose review neither passed nor carries your written acceptance of its findings.

`specs/STATUS.md` names the next action, and every later spec repeats steps 4 to 8. Your `RUNBOOK.md` has them with your stack's commands. Day to day you type neither code nor Git. Where your trunk takes only pull requests, the close lands by the merge button as a merge commit, and the forge check, below, asks what the merge hook would.

**For a codebase you already have,** run `/setlist-sdd:retrofit` in place of steps 1 to 3: it reads the code first, may ask a second round, commits its own work to your default branch and has no `/scaffold` step. Before spec 0001, confirm the decisions it inferred from your code.

When something is refused, the message ends with a Next line, the one command or edit that clears it, such as `Next: run git fetch origin main, then push again.` To take Setlist out, `/setlist-sdd:remove` shows what it would remove and asks first.

## What it refuses, and where

| Where | What runs there | What it refuses |
|-------|-----------------|-----------------|
| **Your clone** | Three git hooks, and the trunk audit at push | A merge that brings feature code to the trunk without closing a spec or recording a chore, and at push any feature code on the trunk that came through neither a closed spec nor a recorded chore. Feature code committed straight onto the trunk passes at commit time and is refused at push. The hooks hold under Claude Code, another agent or none. |
| **The pull request, on GitHub** | The forge check, a CI status check | The same questions, run in CI, where no committer's clone can switch them off. It blocks the merge button only where the trunk's protection requires it; require a review beside it. Added to a repository alone, it asks no spec question. Other forges are not supported. |
| **Your Claude Code session** | Four session hooks | One hook, the bypass deny, blocks obvious attempts to switch the git hooks off, such as `--no-verify`. The Stop hook stops Claude once if it tries to finish with a spec change unstaged. The rest is advice to the agent. |

Teammates can each run a spec on their own branch, and the board shows who holds what. [Teams and diagrams](TEAMS-AND-DIAGRAMS.md) covers parallel work, approval, the forge check and the diagram checks.

## Commands and skills

| Command | What it does | Invoked by |
|---------|--------------|------------|
| `/setlist-sdd:new` | Bootstraps an empty directory: interview, decisions for your approval, then the hooks and the documents. A system of several repositories gets one instance in each. | You only |
| `/setlist-sdd:retrofit` | Inventories an existing codebase read-only, then fits the framework around what exists. With `--forge-only`, adds the forge check alone and nothing else. | You only |
| `/setlist-sdd:upgrade` | Brings a repository that runs Setlist (an instance) to this plugin's edition of the framework document, on one docs-only chore branch, your test commands unchanged. A hook, skill or agent you changed is kept beside the new one. `/setlist-sdd:upgrade grow` takes a solo instance to the full set. | You only |
| `/setlist-sdd:gate` | Checks a roadmap stage against its exit criteria, then plans the next stage. | You only |
| `/setlist-sdd:checkpoint` | Spec-scoped Git: the branch, commits with a secret scan and an optional style check, the close checklist, the `--no-ff` merge. | You, or the model when about to commit |
| `/setlist-sdd:validate` | Health-checks the instance and reports findings, fixing nothing without approval. Validate names the settings file that turns the session hooks off, a planning or build phase served by the wrong class of model, and the model the last session was served. | You, or the model between roadmap stages |
| `/setlist-sdd:board` | Reads the trunk and the remote: every spec by state with its driver, branch and age, and the collisions it can see. Refuses nothing. | You, or the model before it opens a spec |
| `/setlist-sdd:journal` | Writes the numbered journal entry for a substantive session. | You, or the model after a substantive session |
| `/setlist-sdd:test-audit` | The test audit: reads the tests a project already has, puts each in one of six classes, names the break it catches, and writes one numbered spec proposing what stays, merges, is replaced or goes. Changes no test itself, and nothing waits on it. It skips tests written inside source files, and it does not work where you added only the forge check. | You only |
| `/setlist-sdd:remove` | Shows what it would take out of this repository and keep, asks first, then gives you the one command that removes it, run in a terminal outside the session. The remove asks only after it lists every file it would take. Keeps `specs/`, the status record and every file you changed. | You only |

`/scaffold` is no plugin command: `/setlist-sdd:new` generates it as a project-local skill. Five reference skills load by themselves when they apply:

| Skill | Loads when | Carries |
|-------|------------|---------|
| `model-ladder` | A session weighs escalating | The escalation rules between model tiers |
| `planner-discipline` | Planning starts | The operating loop, the read budget, park-do-not-improvise |
| `spec-authoring` | A spec is being written | The spec template and the Closing report contract |
| `design-surface` | UI work routes through a design intake | The intake on `/design`, the chosen design committed as the spec's reference, design QA on the branch |
| `diagrams` | A diagram is drawn or synced | The routing test, the drawing rules, five type references |

For UI work, screens are drafted on a design canvas with Claude Code's `/design`, and the design you pick is committed under `docs/design/` before the spec that builds it opens. `/design` needs an interactive session signed in with a claude.ai account and the Design template on; without it, a mock made another way is committed by the same rule.

## What lands in your repository

Measured by a stamp into an empty git repository in ordinary mode, with no UI: 37 files, about 1.3 MB, of which the edition's three files are about 0.5 MB. A one-person repository stamped solo gets 36 files, about 1.3 MB: the same less the reviewed-paths file. The forge check added alone (`/setlist-sdd:retrofit --forge-only`) writes 5 files, about 0.4 MB.

**The solo set.** When session zero hears that no one else builds here, the stamp leaves out `.github/CODEOWNERS` and records `"profile": "solo"` in `.claude/sdd.json`. Every hook and check runs as in the full set, except those that read CODEOWNERS: the close's refusal of files another owner claims, and the forge's review by code owners. A refresh never adds that file back by itself; `/setlist-sdd:upgrade grow` does.

<details><summary>Show the files</summary>

| Where | What | Why it is there |
|-------|------|-----------------|
| `.githooks/` | `pre-commit`, `pre-merge-commit`, `pre-push`, `setlist-hook-lib.sh` | The git hooks that refuse, and the predicates they share |
| `.claude/hooks/` | `scope-hook.sh`, `regrounding-hook.sh`, `stop-hook.sh`, `bypass-deny.sh`; `trunk-audit.sh`, `forge-check.sh` | The four session hooks; the trunk audit and the forge check |
| `.claude/` | `settings.json`, `sdd.json`, `status.json`, `stamp-record.json`; `setlist-run.json` while a run is under way or after one stopped | The hook wiring and the deny and ask rules; the trunk, the role paths (where feature code and tests live) and the gates (the test commands the hooks run); the status record; what the stamp wrote, for `/setlist-sdd:remove`; the note that keeps a second run out while one is alive (`ST-RUN-ALIVE`), and lets the same command finish a stopped stamp, grow, forge add or upgrade |
| `.claude/agents/`, `.claude/skills/` | `qa-verifier`, `close-reviewer`, `spec-reader`; `verify`, `scaffold` | The agents QA and the close review run as; the gate-command skill and `/scaffold` |
| `.github/` | `workflows/setlist-forge-check.yml`, `CODEOWNERS` (the full set only) | The forge check's workflow, and the reviewed paths |
| The root | `CLAUDE.md`, `AGENTS.md`, `README.md`, `ROADMAP.md`, `DECISIONS.md`, `.gitignore`, `.env.example` | The golden rules and the project's own documents |
| The root | `setlist.md`, `setlist-operations.md`, `setlist-changelog.md` | The project's copy of the edition |
| `specs/` | `STATUS.md`, `TEMPLATE.md` | The status board and the spec template |
| `steering/`, `journal/`, `src/`, `tests/` | an empty `.gitkeep` each | The directories session zero and the build fill |
| The clone's git config | `core.hooksPath`, `merge.ff`, and the two values they replaced | What arms the hooks. `/setlist-sdd:remove` restores the old values where this clone recorded them and the settings still hold Setlist's |

A UI project also gets `.claude/skills/browser-qa/SKILL.md`, and one with the design surface `docs/design/INDEX.md`. Session zero also leaves its answers in `.claude/stamp-answers.txt`, then writes the steering documents, the first decisions and specs, `docs/diagrams/` and `RUNBOOK.md`, and `/scaffold` makes the first commit.

</details>

## Known limitations

Setlist's guarantee lives in the git hooks, and the push-time trunk audit is what stands between unreviewed work and a shared trunk. [LIMITATIONS.md](LIMITATIONS.md) says for each whether it affects you and what to do.

### Design boundaries (18)

<details><summary>Show the design boundaries</summary>

- **Git hooks are per-clone, and the tracked directory narrows that without closing it.** [Details](LIMITATIONS.md#per-clone-hooks).
- **`--no-verify` and `SETLIST_SKIP_HOOKS=1` skip the git hooks, the push-time audit included.** [Details](LIMITATIONS.md#no-verify).
- **git allows one `core.hooksPath`, so Setlist runs another hook manager's hooks through its own rather than beside them.** [Details](LIMITATIONS.md#hookspath-conflict).
- **`git merge --ff-only`, `--ff` and `--squash`: a fast-forward fires no merge hook, and squash needs one flag under the stamped setting.** [Details](LIMITATIONS.md#fast-forward).
- **The trunk audit's frame is declared in `.claude/sdd.json`, the trunk by name and the baseline by commit, and a declaration is a claim under the same custody as the rest of `.claude/`.** [Details](LIMITATIONS.md#trunk-name).
- **The push-time hooks read only the branch and tag namespaces, so a push to a review-ref namespace is ungoverned by them.** [Details](LIMITATIONS.md#review-ref-namespace).
- **Secret and style scanning is best-effort early warning, not a guarantee.** [Details](LIMITATIONS.md#scan-best-effort).
- **A checkout decides which hooks exist: a branch that does not carry `.githooks/` runs no git hook, and commit and merge time read the checked-out `.claude/sdd.json`.** [Details](LIMITATIONS.md#checkout-switch).
- **The set of tested platforms is a list, not a proof.** [Details](LIMITATIONS.md#platform-list).
- **The close review is a second model on your own account: it shares the builder's blind spots on taste, not on bytes, so its block is a verdict per criterion and never a grade.** [Details](LIMITATIONS.md#close-review).
- **A diagram check compares a claim to a diff and a lockfile to a command's output; it does not judge whether a drawing is true of the code.** [Details](LIMITATIONS.md#diagram-checks).
- **The session layer persuades; its one deny is a nudge a crafted command passes.** Among the ways past it, a hook whose matcher is not a valid pattern never runs. [Details](LIMITATIONS.md#advisory-persuades).
- **The forge check reads what the forge exposes: it governs the merge button only where the trunk requires it, reads the trunk's protection as it stands now, and runs the pull request's own copy of itself.** [Details](LIMITATIONS.md#forge-check-required).
- **The CODEOWNERS bridge reads a subset of the file's grammar, and a pattern is a claim about paths.** [Details](LIMITATIONS.md#codeowners-bridge).
- **A declaration is a claim, not a verified fact: the single-parent close arm is as strong as your `Owns:` lines, and the integrity chain as strong as where your signing key lives.** [Details](LIMITATIONS.md#declarations-claim).
- **A session killed from outside fires no Stop, and the Stop hook is a nudge, never a lock.** [Details](LIMITATIONS.md#stop-hook).
- **One repository is one instance: no gate reads across repositories, and a change that spans them is governed by each repository's own hooks and by a citation no hook verifies.** [Details](LIMITATIONS.md#one-repository).
- **Deliberate evasion: a committer who crafts history to pass the trunk audit can, and the list of known routes is maintained rather than complete.** [Details](LIMITATIONS.md#crafted-merges).

</details>

### Open limitations (0)

None stands at 2.23.0.

### Upstream conditions (0)

None stands at 2.23.0.

## Repository contents

| File | What it is |
|------|------------|
| `plugin/` | The plugin: its commands, templates and scripts, beside the framework document they follow. |
| [`HOW-SETLIST-THINKS.md`](HOW-SETLIST-THINKS.md), [`TEAMS-AND-DIAGRAMS.md`](TEAMS-AND-DIAGRAMS.md), [`LIMITATIONS.md`](LIMITATIONS.md) | Why it works this way, what it adds for a team, and where it stops. |
| [`CHANGELOG.md`](CHANGELOG.md) | What each release changed, and what to do when you upgrade. |
| `test/`, `.github/` | The hook suite, and the workflow that runs it, without its slow tier, on every push. |

The current edition of the framework document is **[setlist.md](plugin/setlist.md)** with its two companion files, [setlist-operations.md](plugin/setlist-operations.md) and [setlist-changelog.md](plugin/setlist-changelog.md) (edition v1.31, the one-run edition). You do not need to read it to start. The edition version counts the protocol, and the plugin version (2.23.0) counts the tooling and moves on every release.

**Without the plugin,** copy those three files into your project and ask a session on `opus` to run its bootstrap, retrofit or upgrade protocol.

## Contributing

[Open an issue](https://github.com/AlexCiortan/setlist/issues) with what held and what fought you; the form "A refusal I did not expect" is for a refusal. [CONTRIBUTING.md](CONTRIBUTING.md) says how changes land, and [SECURITY.md](SECURITY.md) how to report a security problem. At hook time the plugin downloads nothing. Its one network call is `pre-push` asking your remote for its branches, and it runs only the commands and the chained hooks your `.claude/sdd.json` declares. The forge check reads no credential and makes no network call; the workflow that runs it installs `jq` where it is missing and a pinned Mermaid parser, and asks the forge with its own token.

## About the author

Built by [Mihai Alexandru (Alex) Ciortan](https://www.linkedin.com/in/alexciortan), Principal Architect with 15+ years of enterprise platform engineering at one of the world's largest game publishers and part-time CTO at DEIO.

## License

© 2026 Alex Ciortan. The code (`plugin/scripts/`, `plugin/templates/`, `plugin/skills/`, `test/` and `.github/`) is released under the [Apache License, Version 2.0](LICENSE), and each stamped hook and script says so in an SPDX line at its top. The framework document, [setlist.md](plugin/setlist.md) with [setlist-operations.md](plugin/setlist-operations.md) and [setlist-changelog.md](plugin/setlist-changelog.md), and the prose beside it are released under the [Creative Commons Attribution 4.0 International License](LICENSE) (CC BY 4.0): use, adapt, and share it, including commercially, as long as you give appropriate credit. Suggested attribution: "Setlist, a spec-driven development framework by Alex Ciortan, licensed under CC BY 4.0." Both texts are in [LICENSE](LICENSE).
