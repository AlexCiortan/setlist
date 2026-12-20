# templates/: the phase-1 stamp tree

This directory is the input to `scripts/stamp.sh`, the mechanical half of the
two-phase bootstrap: files whose content is fixed by the framework are stamped
with zero model tokens; files that encode project decisions are written by the
model in phase 2. This file is the contract `stamp.sh` implements; it is
documentation, never copied into instances.

## Conventions

- **`.tmpl` suffix = placeholder substitution.** Only files named `*.tmpl` are
  templated; the suffix is stripped at stamp time. Every other file is copied
  byte-verbatim. In particular `hooks/` and `git-hooks/` contain no `.tmpl` files
  and are never templated (the git-hook library builds its em-dash pattern from an
  escape sequence that must survive untouched).
- **Placeholders**, filled from the answers file the command writes:
  `{{PROJECT_NAME}}`, `{{STACK}}`, `{{WORKING_MODE}}`, `{{SRC_ROLE}}`,
  `{{TESTS_ROLE}}`, `{{STAMP_DATE}}`, `{{EDITION_FILE}}`. Two exceptions
  need no answer: `{{TRUNK}}`, the trunk branch name (the `trunk=` answer, else
  origin/HEAD, else the branch checked out, refused where it may be a feature
  branch, else main), which the scope and close hooks read from `.claude/sdd.json`;
  and `{{PLUGIN_VERSION}}`, the stamping plugin's version read live from this
  tree's own manifest by `scripts/plugin-version.sh`. An undeterminable plugin
  version aborts the stamp rather than producing an instance that records
  none, because `scripts/refresh-instance.sh` trusts the recorded value when
  it decides whether a refresh moves forward or backward. Every placeholder is
  filled in one pass and a value is never read for placeholders of its own, so
  an answer that carries `{{STACK}}` is stamped with those bytes.
- **Recorded, not substituted** (since 2.14.0): an answer `system_spec=<path or
  URL>` is written into `.claude/sdd.json` as `"system_spec"` by jq and read
  back; absent or empty, no key is written. No template carries a placeholder
  for it.
- **Conditional lines**: a line starting with `{{IF:OPUSPLAN}}` is kept (marker
  stripped) when the interview verified `opusplan` resolves, dropped otherwise.
- **Phase-2 slots** are marked `[PHASE 2 SLOT: ...]` in stamped files; tailored
  generation replaces every one of them, and `/setlist:validate`
  reports any that remain.
- **`sdd.json` shape.** Facts about the repo itself stay flat (`trunk`,
  `gate_command`, `scaffolded`, and the `roles` map the scope hook reads);
  facts the framework records about its own machinery are nested blocks that
  sit after them, `plugin` being the first. New framework blocks append rather
  than reorder, so an instance's file grows by addition and every reader can
  keep treating an absent block as "stamped before that block existed". The
  `release` block (edition v1.7) is the second such block and follows the rule:
  it appends after `plugin`, it carries only the model plus its marker fact, and
  every reader treats an absent block as `{"model": "none"}` and says so rather
  than inferring a model for an instance that never declared one. The `gates`
  block (edition v1.14, plugin 2.6.0; design section 8 of the forge-check
  design) is the third and follows the rule: it appends after `release`, it
  carries the three gate tiers `commit`, `close` and `push` as strings (stamped
  empty; `/scaffold` records them beside `gate_command`), and ONE reader in the
  hook library (`slh_gate_command_for`) treats an absent block as today's single
  `gate_command` at the `close` and `push` tiers and nothing at `commit`, so an
  instance stamped before the block behaves byte for byte as it did. A block
  that is not an object of three strings refuses `SLH-GATES-SHAPE` rather than
  being guessed at. `refresh-instance.sh` writes the block on an instance that
  lacks it (the owner's ruling of 2026-09-07: `close` and `push` from the single
  command, `commit` empty, so no verdict changes), its report mode naming what
  it would write, and leaves a present block alone.

## The mapping

| Template | Stamps to | Condition |
|---|---|---|
| `root/CLAUDE.md.tmpl` | `CLAUDE.md` | always |
| `root/AGENTS.md` | `AGENTS.md` | always (a pointer to `CLAUDE.md` and `setlist.md` for agents that read `AGENTS.md`; spec 0176) |
| `root/README.md.tmpl` | `README.md` | always |
| `root/ROADMAP.md.tmpl` | `ROADMAP.md` | always |
| `root/DECISIONS.md.tmpl` | `DECISIONS.md` | always |
| `root/gitignore` | `.gitignore` | always |
| `root/env.example` | `.env.example` | always |
| `specs/STATUS.md.tmpl` | `specs/STATUS.md` | always |
| `claude/settings.json.tmpl` | `.claude/settings.json` | always (model line only when opusplan verified) |
| `claude/sdd.json.tmpl` | `.claude/sdd.json` | always |
| `claude/status.json` | `.claude/status.json` | always, byte-verbatim (the structured status record, RP1: stamped instances are structured from birth in both modes; upgrades never receive it, and opt in through checkpoint's human-confirmed transcription) |
| `claude/agents/qa-verifier.md` | `.claude/agents/qa-verifier.md` | always (since 2.13.0, spec 0194, on the delegated tier, `model: haiku`, and `/setlist:upgrade`'s refresh delivers it, replacing a differing copy and keeping it as `.setlist-backup`) |
| `claude/agents/spec-reader.md` | `.claude/agents/spec-reader.md` | always (2.13.0, spec 0194: the pre-build reading, a read-only agent on the delegated tier with no Bash, run at spec approval; advisory, read by no gate; `/setlist:upgrade`'s refresh delivers it) |
| `claude/agents/close-reviewer.md` | `.claude/agents/close-reviewer.md` | always (2.11.0, spec 0175: the close review's read-only agent on the `opus` alias, run by `/setlist:checkpoint` at every close; since 2.12.0, spec 0185, a `tools:` allow-list with no Write or Edit, and `/setlist:upgrade`'s refresh delivers it, replacing a differing copy and keeping it as `.setlist-backup`) |
| `claude/skills/verify/SKILL.md` | `.claude/skills/verify/SKILL.md` | always, byte-verbatim (2.12.0, spec 0185: the skill Claude Code asks for before a commit; it runs `gate_command` and reports, and refuses nothing; `/setlist:upgrade`'s refresh delivers it) |
| `claude/skills/scaffold/SKILL.md.tmpl` | `.claude/skills/scaffold/SKILL.md` | new projects (retrofits get no generated skill; the health check ships as `/setlist:validate`) |
| `claude/skills/browser-qa/SKILL.md` | `.claude/skills/browser-qa/SKILL.md` | ui = yes |
| `hooks/scope-hook.sh` | `.claude/hooks/scope-hook.sh` | always, byte-verbatim |
| `hooks/regrounding-hook.sh` | `.claude/hooks/regrounding-hook.sh` | always, byte-verbatim |
| `hooks/bypass-deny.sh` | `.claude/hooks/bypass-deny.sh` | always, byte-verbatim (2.8.0, spec 0143: the one hard deny in a hook of its own, a new path wired as the one PreToolUse entry on Bash since 2.8.0; it denies a command that disarms the git hooks and prints nothing for any other, and its lexer is pinned by digest in the suite; one of the four session hooks the wiring check enumerates) |
| `hooks/stop-hook.sh` | `.claude/hooks/stop-hook.sh` | always, byte-verbatim (2.6.0, spec 0132 cluster H, the owner's ruling 5: the Stop hook refuses to end a turn that leaves a spec or `specs/STATUS.md` changed and unstaged, once per end of turn; wired on the Stop event, which takes no matcher; one of the four session hooks the wiring check enumerates) |
| `git-hooks/pre-commit` | `.githooks/pre-commit` | always, byte-verbatim |
| `git-hooks/pre-merge-commit` | `.githooks/pre-merge-commit` | always, byte-verbatim |
| `git-hooks/pre-push` | `.githooks/pre-push` | always, byte-verbatim |
| `git-hooks/setlist-hook-lib.sh` | `.githooks/setlist-hook-lib.sh` | always, byte-verbatim |
| `git-hooks/setlist-chain-passthrough` | `.githooks/<name>`, once per git hook name a chained layer carries that Setlist does not stamp (`commit-msg`, most often) | only when a hook layer that is not Setlist's already runs and the stamp chains it (2.11.0, spec 0173: recorded as `hooks_chain` in `.claude/sdd.json`; byte-verbatim; it has no verdict of its own and runs the chained layer's hook of the same name) |
| `root/.github/workflows/setlist-forge-check.yml` | `.github/workflows/setlist-forge-check.yml` | always, byte-verbatim (2.6.0: the forge check's wiring, a required status check named `setlist forge check`; carries no mechanism byte, it runs the stamped check below; ratification decision 6) |
| `root/github/CODEOWNERS.tmpl` | `.github/CODEOWNERS` | the full set: always unless the answers say `profile=solo`, which leaves it out and records `"profile": "solo"` in `.claude/sdd.json` (2.20.0; `/setlist:upgrade grow` delivers it later) (2.6.0, T1: the four protected paths `/.githooks/`, `/.claude/`, `/specs/attest/` and, by ratification amendment 5 of 2026-09-07, `/.github/` under a phase-2 `@OWNER` slot, so the check's bytes, the config, the approvals, the check's own workflow, this file and the issue form are reviewed changes wherever the forge enforces the file; the audit and the forge check read the same file to refuse a close that declares another owner's files; ratification decision 6) |
| `docs-design/INDEX.md` | `docs/design/INDEX.md` | design_surface = yes |

## Git config stamp.sh sets (edition v1.7, the enforcement boundary)

Two settings, written to the target's `.git/config`, both required for the git
hooks to be a boundary rather than a suggestion:

- `core.hooksPath = .githooks`, so git runs the TRACKED hooks above rather than
  `.git/hooks`, which is not cloned.
- `merge.ff = false`, because a fast-forward merge fires **no git hook at all**.
  Measured 2026-08-01: without it, 11 of 60 oracle cases walked unreviewed work
  onto the trunk on the fast-forward path alone, past an otherwise airtight
  boundary. The framework already merges spec branches with `--no-ff`, so this
  makes the config agree with the protocol. The cost, named because git's own
  error does not name it: the setting implies `--no-ff`, which git refuses in
  combination with `--squash`, so `git merge --squash` is fatal in every stamped
  instance. Use `git merge --ff --squash`, which `pre-commit` still gates.

Before writing them, where it arms, the stamp records what the two settings were in
this clone's own config, once (a re-run keeps the first reading): for each, a key
`setlist-stamp.hooksPathSet` or `setlist-stamp.mergeFfSet` holding `true` or `false`,
and beside it, where there was a value, `setlist-stamp.hooksPath` or `setlist-stamp.mergeFf`.
`scripts/unstamp.sh` restores the two from these keys and removes them. They are the
values as they stood at the stamp: in the `/setlist:new` path the stamp runs before
there is a repository and `/scaffold` arms the hooks later, so that clone has no keys
and `scripts/unstamp.sh` says it cannot know the earlier values and leaves them, as it
does in any other clone.

Both are per-clone, because `.git/config` is not cloned. `core.hooksPath` into a
tracked directory NARROWS the per-clone gap (the hooks themselves are versioned
and reviewable) rather than closing it, and the edition's Known limitations says
exactly that rather than implying the hole is gone.

`stamp.sh` also verifies the three git hooks are executable and DIES if any is
not, because git skips a non-executable hook silently, which is a boundary that
stops nothing and reports nothing.

## Created by stamp.sh without a template

- `.claude/hooks/trunk-audit.sh` and `.claude/hooks/forge-check.sh`: copied from
  `scripts/`, unconditionally ("delivered regardless of the arming decision"),
  through the one write rule. The audit is what `pre-push` runs; the check is
  what the stamped workflow runs against a pull request's merge (2.6.0, spec
  0132) and what the git hooks name when they defer custody C's approval
  question. Neither is a session hook, so the wiring check does not enumerate
  them.
- `specs/TEMPLATE.md`: Appendix C extracted from the bundled edition at stamp
  time via `scripts/part.sh appendix-c` (the fenced template body, unfenced),
  read from `setlist-operations.md`.
  Never a maintained second copy.
- The edition itself, its three files copied from the plugin root into the
  instance root: `setlist.md`, `setlist-operations.md` and `setlist-changelog.md`
  (the audit-trail rule, Part 8 Step 3; three files since spec 0191).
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

## Not stamped (phase 2, the model with the human)

Steering doc content, the founding ADRs, the first specs, `RUNBOOK.md`, and the
tailored slots above. Phase 1 never writes a file that encodes a Step 2
decision.

- `root/DIAGRAM-HEADER.md`: the four-line header every file under
  `docs/diagrams/` opens with, and the shape `/setlist:new` and
  `/setlist:retrofit` seed L1 and L2 from in phase 2. It is a template with no
  `.tmpl` suffix on purpose: the suffix means placeholder substitution at STAMP
  time, and nothing here is substituted by `stamp.sh`. Its angle-bracket fields
  are filled by the model with the human, because `Shows:` and `Encodes:` are
  Step 2 decisions about what the picture claims, and phase 1 never writes one
  of those. The directory `docs/diagrams/` is likewise created in phase 2 and
  not by the stamp: its presence is the switch that arms the close's diagram
  checks, and arming a check is not a mechanical copy.
