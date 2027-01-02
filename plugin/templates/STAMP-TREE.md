# templates/: the phase-1 stamp tree

This directory is the input to `scripts/stamp.sh`, and this file is the
contract `stamp.sh` implements. It is documentation, never copied into
instances.

## Conventions

- **`.tmpl` suffix = placeholder substitution.** Only files named `*.tmpl` are
  templated; the suffix is stripped at stamp time. Every other file is copied
  byte-verbatim, `hooks/` and `git-hooks/` whole.
- **Placeholders**, filled from the answers file the command writes:
  `{{PROJECT_NAME}}`, `{{STACK}}`, `{{WORKING_MODE}}`, `{{SRC_ROLE}}`,
  `{{TESTS_ROLE}}`, `{{STAMP_DATE}}`, `{{EDITION_FILE}}`. Two exceptions
  need no answer: `{{TRUNK}}`, the trunk branch name (the `trunk=` answer, else
  origin/HEAD, else the branch checked out, refused where it may be a feature
  branch, else main), which the scope and re-grounding hooks, the git hooks and
  the trunk audit read from `.claude/sdd.json`;
  and `{{PLUGIN_VERSION}}`, read live from this
  tree's own manifest by `scripts/plugin-version.sh`. An undeterminable plugin
  version aborts the stamp. Every placeholder is
  filled in one pass, and a value is never read for placeholders of its own.
- **Recorded, not substituted**: an answer `system_spec=<path or
  URL>` is written into `.claude/sdd.json` as `"system_spec"` by jq and read
  back; absent or empty, no key is written. No template carries a placeholder
  for it.
- **Conditional lines**: a line starting with a marker is kept (marker
  stripped) or dropped: `{{IF:OPUSPLAN}}` when the probe verified `opusplan`,
  `{{IF:EMDASH}}` when `emdash_scan` is yes, `{{IF:NOEMDASH}}` when it is not.
- **Phase-2 slots** are marked `[PHASE 2 SLOT: ...]` in stamped files; tailored
  generation replaces every one of them, and `/setlist-sdd:validate`
  reports any that remain.
- **`sdd.json` shape.** Facts about the repo itself stay flat (`trunk`,
  `gate_command`, `scaffolded`, and the `roles` map);
  facts the framework records about its own machinery are nested blocks that
  sit after them: `plugin`, then `release`, then `gates`. New blocks append rather
  than reorder, and every reader treats an absent block as "stamped before
  that block existed": no `release` reads as `{"model": "none"}`, and without
  `gates` the instance behaves byte for byte as it did, its single
  `gate_command` at the `close` and `push` tiers and nothing at `commit`. A
  `gates` block that is not an object of three strings refuses
  `SLH-GATES-SHAPE`. The stamp writes the three empty and `/scaffold` records
  them; `refresh-instance.sh` writes `gates` on an instance that lacks it
  (`close` and `push` from `gate_command`, `commit` empty) and leaves a present
  block alone.

## The mapping

| Template | Stamps to | Condition |
|---|---|---|
| `root/CLAUDE.md.tmpl` | `CLAUDE.md` | always |
| `root/AGENTS.md` | `AGENTS.md` | always (a pointer for agents that read `AGENTS.md`) |
| `root/README.md.tmpl` | `README.md` | always |
| `root/ROADMAP.md.tmpl` | `ROADMAP.md` | always |
| `root/DECISIONS.md.tmpl` | `DECISIONS.md` | always |
| `root/gitignore` | `.gitignore` | always |
| `root/env.example` | `.env.example` | always |
| `specs/STATUS.md.tmpl` | `specs/STATUS.md` | always |
| `claude/settings.json.tmpl` | `.claude/settings.json` | always (model line only when opusplan verified) |
| `claude/sdd.json.tmpl` | `.claude/sdd.json` | always |
| `claude/status.json` | `.claude/status.json` | always, byte-verbatim (an upgrade never delivers it: checkpoint's human-confirmed transcription does) |
| `claude/agents/qa-verifier.md` | `.claude/agents/qa-verifier.md` | always; the refresh delivers it |
| `claude/agents/spec-reader.md` | `.claude/agents/spec-reader.md` | always; the refresh delivers it |
| `claude/agents/close-reviewer.md` | `.claude/agents/close-reviewer.md` | always; the refresh delivers it |
| `claude/skills/verify/SKILL.md` | `.claude/skills/verify/SKILL.md` | always, byte-verbatim; the refresh delivers it |
| `claude/skills/scaffold/SKILL.md.tmpl` | `.claude/skills/scaffold/SKILL.md` | new projects (retrofits get no generated skill; the health check ships as `/setlist-sdd:validate`) |
| `claude/skills/browser-qa/SKILL.md` | `.claude/skills/browser-qa/SKILL.md` | ui = yes |
| `hooks/scope-hook.sh` | `.claude/hooks/scope-hook.sh` | always, byte-verbatim |
| `hooks/regrounding-hook.sh` | `.claude/hooks/regrounding-hook.sh` | always, byte-verbatim |
| `hooks/bypass-deny.sh` | `.claude/hooks/bypass-deny.sh` | always, byte-verbatim (PreToolUse, on Bash and PowerShell) |
| `hooks/stop-hook.sh` | `.claude/hooks/stop-hook.sh` | always, byte-verbatim (the Stop event, which takes no matcher) |
| `git-hooks/pre-commit` | `.githooks/pre-commit` | always, byte-verbatim |
| `git-hooks/pre-merge-commit` | `.githooks/pre-merge-commit` | always, byte-verbatim |
| `git-hooks/pre-push` | `.githooks/pre-push` | always, byte-verbatim |
| `git-hooks/setlist-hook-lib.sh` | `.githooks/setlist-hook-lib.sh` | always, byte-verbatim |
| `git-hooks/setlist-chain-passthrough` | `.githooks/<name>`, once per git hook name a chained layer carries that Setlist does not stamp (`commit-msg`, most often) | only when a hook layer that is not Setlist's already runs and the stamp chains it (recorded as `hooks_chain` in `.claude/sdd.json`; byte-verbatim) |
| `root/.github/workflows/setlist-forge-check.yml` | `.github/workflows/setlist-forge-check.yml` | always, byte-verbatim (it runs the stamped check below) |
| `root/github/CODEOWNERS.tmpl` | `.github/CODEOWNERS` | the full set, unless the project keeps `CODEOWNERS` at its root or in `docs/`; `profile=solo` leaves it out and records `"profile": "solo"` in `.claude/sdd.json`, and `/setlist-sdd:upgrade grow` delivers it later. It covers `/.githooks/`, `/.claude/`, `/specs/attest/` and `/.github/` under a phase-2 `@OWNER` slot |
| `docs-design/INDEX.md` | `docs/design/INDEX.md` | design_surface = yes |

The refresh replaces a differing copy of the three agents and the `verify` skill
and keeps it as `.setlist-backup`, except where it is a release's own bytes,
committed.

## Git config stamp.sh sets

Two settings, written to the target's `.git/config`, both required for the git
hooks to be a boundary:

- `core.hooksPath = .githooks`, so git runs the TRACKED hooks above rather than
  `.git/hooks`, which is not cloned.
- `merge.ff = false`, because a fast-forward merge fires **no git hook at all**.
  The setting implies `--no-ff`, which git refuses in
  combination with `--squash`, so a plain `git merge --squash` is fatal wherever
  it is set. Use `git -c merge.ff=true merge --squash`, which `pre-commit` still gates.

Before writing them, where it arms, the stamp records what the two settings were in
this clone's own config, once (a re-run keeps the first reading while the setting
stands as stamped): for each, a key
`setlist-stamp.hooksPathSet` or `setlist-stamp.mergeFfSet` holding `true` or `false`,
and beside it, where there was a value, `setlist-stamp.hooksPath` or `setlist-stamp.mergeFf`.
A stamp that chains another hook layer also keeps that layer's name in `setlist-stamp.hooksChain`,
from just before it arms until it has finished, for the run that finishes a stopped one.
`scripts/unstamp.sh` restores the two from these keys and removes them. In the
`/setlist-sdd:new` path the stamp runs before there is a repository, and `/scaffold`
records the same keys before it arms the hooks. In a clone without the keys,
`scripts/unstamp.sh` says it cannot know the earlier values and leaves the settings,
except `core.hooksPath` where `hooks_chain` is recorded, which goes back to the
chained layer.

`stamp.sh` also verifies the three git hooks are executable and DIES if any is
not, because git skips a non-executable hook silently.

## Created by stamp.sh without a template

- `.claude/hooks/trunk-audit.sh` and `.claude/hooks/forge-check.sh`: copied from
  `scripts/`, unconditionally. The audit is what `pre-push` runs; the check is
  what the stamped workflow runs against a pull request's merge.
- `specs/TEMPLATE.md`: Appendix C extracted from the bundled edition at stamp
  time via `scripts/part.sh appendix-c`.
  Never a maintained second copy.
- The edition itself, its three files copied from the plugin root into the
  instance root: `setlist.md`, `setlist-operations.md` and `setlist-changelog.md`.
- The empty role directories: `steering/`, `journal/`, plus the src and tests
  role paths from the answers file, each holding a `.gitkeep`.
- `.claude/stamp-record.json`, the stamp's last write: every path it wrote with its
  git blob id, the directories it created, and the `.setlist-backup` files it kept, numbered ones included
  (`plugin_version`, `mode` and `arm` beside them), built by jq and read back.
  `scripts/unstamp.sh` reads it to remove what is unchanged since the stamp and to name
  what is not. It is generated, so no template carries it; `scripts/refresh-instance.sh`
  names in it the bytes it writes over a file the record names unchanged, and the files
  and directories a grow delivers where none stood; a retrofit onto an instance that already carries
  one keeps it, and a mode=new stamp refuses on it like any other existing file. An
  instance stamped before 2.16.0 has none, and unstamp then removes a file only
  where its bytes are those a released stamp delivered at that path
  (`scripts/setlist-released-blobs.txt`).
- `.claude/setlist-run.json`, while a stamp, a grow, a forge add, an upgrade or a remove runs: made
  before the run reads what it acts on (a remove: once it is confirmed), so a second one is refused
  while the first is alive, and taken up at the end, so a stamp that completes leaves none. The
  exclude file of the clone names it once a stamp or an upgrade writes. A stamp or an
  upgrade that was stopped after its first write leaves it, and the same command run again finishes
  from it (Part 8c of `setlist-operations.md`).

## Not stamped (phase 2, the model with the human)

Steering doc content, the founding ADRs, the first specs, `RUNBOOK.md`, and the
tailored slots above. Phase 1 never writes a file that encodes a Step 2
decision.

- `root/DIAGRAM-HEADER.md`: the four-line header every file under
  `docs/diagrams/` opens with. It has no
  `.tmpl` suffix on purpose: nothing here is substituted by `stamp.sh`. Its
  angle-bracket fields
  are filled by the model with the human in phase 2, and so are the files of
  `docs/diagrams/`: a file that carries the header's `Synced by:` line arms the
  close's diagram checks, as a declared `diagram_command` does.
