---
name: validate
description: Use when asked for a health check of a Setlist instance, or whether its hooks, wiring, settings, files or records are still intact, for example after a hand edit under .claude/ or after an upgrade.
argument-hint: "[--board [--offline]]"
---

You are the framework health check. Project facts
come from `.claude/sdd.json` (role paths, trunk, gates). When the user asks
why a check exists, read the section of the edition's Part 6 that covers it:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" --list` names them, and
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 6 --section '<title>'` prints one.
Never print Part 6 whole: it is longer than a command can show you. On any
conflict the edition wins.

Report findings as a list ordered by severity, and
fix nothing without approval. Classify each finding as committed drift or a
local edit first (diff the file against git history before reporting): the
recommended fix differs.

Hand checks 1 to 23, 25 and 26 to a subagent on the delegated tier (the Agent
tool with `model: haiku`, never a fork, which runs on this session's model), with
this file's path and that of
`${CLAUDE_PLUGIN_ROOT}/skills/validate/references/checks.md`, which holds the
full text of checks 13, 18 to 22 and 24 and one part of check 2: each of them is
run from there. Report what it returns. Check 24 is the session's: its probe
measures the session's own models and spends quota the user is told about first.
What a finding means, and anything to fix, stays with you. A journal line names
the delegated run, the model it resolved to, its tokens, and its cost where the
harness reports one; where the session owes no journal entry, it goes in this
check's report. Where no subagent can be started, run the list yourself, once,
and say so in that line.

Open the report by stating the plugin version you are operating from: run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/plugin-skew.sh"` and quote its verdict.
SKEW is a finding above all the others; its fix is
to restart the session rather than to change anything in the repo.

A plan that contradicts its spec is
Planner work at spec time. A domain check the instance wants lives in an
instance-owned skill under the instance's own name.

With `--board`, after the checks below, run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh"` (`--offline` passes through) and
print its report under its own heading. Its lines are information, never
findings; it exits 2 only when it
could not read, which is reported as the one line it prints.

On a forge add (`.claude/sdd.json` records `"profile": "forge"`, the forge
check alone, Part 8b), the checks below are not this instance's: run the
refresh in its report mode, which writes nothing, from the repository's top,
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh-instance.sh" .`, print what it
says of the check, its library and the workflow, add the plugin version the
config records, say the forge check alone carries nothing else, and stop.

Checks:

1. `.claude/settings.json` parses as JSON and still carries the permission
   rules of `${CLAUDE_PLUGIN_ROOT}/templates/claude/settings.json.tmpl`: deny on
   reading environment files, through Read and through Bash's `cat`; ask on
   push, hard reset, force push, rm -rf. An earlier spelling that covers the same
   files (`Read(.env.*)`, one Bash entry) is no finding: name the edit, which
   replaces it with the template's entries.
   The `_comment` key in the permissions block
   is not a finding; a `//` comment
   anywhere in the file is one, because the harness then drops every rule.
2. The four stamped session hooks are present in `.claude/hooks/` and wired in
   settings.json: scope-hook on Write|Edit|MultiEdit|NotebookEdit
   (PreToolUse), bypass-deny on Bash|PowerShell (PreToolUse),
   regrounding-hook on SessionStart, stop-hook on Stop (no matcher).
   A disabled or missing hook is a finding: report it with the settings line
   that would re-enable it, or `/setlist-sdd:upgrade` where the file is missing.
   The pre-1.0.3 matcher `Write|Edit` is a finding (NotebookEdit writes files
   past the trunk rule), as is a bypass-deny matcher of `Bash` alone (it misses
   the PowerShell tool) and any hook entry with no explicit `timeout` (a
   timed-out hook is a skipped gate); each is fixed by re-wiring from the
   current template. On Claude Code 2.1.327 or later the host's own `/status`
   lists hook matchers that never match: point the user at it beside this
   check's verdict, as the host's reading of the same entries.
   Then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session-hooks.sh" .` and
   quote its line: `ST-SESSION-HOOKS-OFF` is a finding whatever the entries
   say.
3. `.claude/sdd.json` parses, names the src and tests role paths (`roles.src`,
   `roles.tests`, each a string or a list of strings) and the `trunk`, and
   carries a non-empty `gate_command` once `scaffolded` is true. When it
   carries a `gates` block, that block is an object
   of three strings `commit`, `close`, `push`; a block of any
   other shape is refused `SLH-GATES-SHAPE`. Once `scaffolded` is true, an empty
   `close` (every close is refused) and an empty `push` (the forge check refuses)
   are findings, and an empty `commit` is the default. An absent block is
   not a finding. A role path
   that names no directory (`"."`, `""`, `./`, `/`) is a finding: the git hooks
   and the trunk audit refuse it as
   `SLH-ROLES-SHAPE`; recommend enumerating the real code paths as a list.
   A role path that does not exist, or that holds no tracked file (`git ls-files
   -- <path>` prints nothing), is a finding too. Recommend the real paths from the tracked source files
   by top-level directory, which `refresh-instance.sh` prints in its report.
4. Required files exist: CLAUDE.md, README.md, ROADMAP.md, RUNBOOK.md,
   DECISIONS.md, .gitignore, .env.example, specs/STATUS.md, specs/TEMPLATE.md,
   the steering docs, and the committed edition at the repo root:
   `setlist.md`, `setlist-operations.md` and `setlist-changelog.md`. A
   `setlist.md` alone, or an edition file under an older name, is an earlier
   edition: a finding recommending /setlist-sdd:upgrade.
5. specs/STATUS.md has its five bounded sections (Current state, Spec
   inventory, Open chores, Open questions for the Planner, Pointers) and
   passes row discipline: inventory notes and chore archive lines are single
   lines, and no resolved item lingers under Open questions.
6. The L2 container view exists as a Mermaid block in the document that holds it:
   `steering/structure.md`, or the instance's own README where the instance
   records that its L2 lives there.
7. .gitignore does not exclude `.claude/`.
8. No [PHASE 2 SLOT: ...] markers remain anywhere in the instance. A solo instance
   (`"profile": "solo"`) has no `.github/CODEOWNERS`, so no owner slot to fill.
9. DECISIONS.md has its index table, and no INFERRED row lingers past the flip
   ceremony (retrofits only).
10. The `verify` skill is stamped: `.claude/skills/verify/SKILL.md`
    exists. Compare it with `cmp -s` against
    `${CLAUDE_PLUGIN_ROOT}/templates/claude/skills/verify/SKILL.md`. Absent is a
    finding recommending `/setlist-sdd:upgrade`, whose refresh delivers it; a copy
    that differs is information naming the file (a hand edit, or an older copy
    the refresh replaces with a backup). Say that the skill persuades and the git
    hooks refuse.
    A surviving `.claude/skills/checkpoint/` or
    `.claude/skills/validate/` is a finding: report it with the removal step of
    `${CLAUDE_PLUGIN_ROOT}/skills/upgrade/SKILL.md`, section 3, which first
    relocates what the instance added.
11. Binding dependencies are installed: `jq` resolves on PATH, and, when
    `.claude/skills/browser-qa/` exists,
    Playwright resolves (`npx --no-install playwright --version`, never a download) with its Chromium
    installed. Without jq the git hooks fail closed, so commits, merges and
    pushes are refused until it is installed. In a session the scope hook says it
    judged nothing, the bypass deny is silent and the re-grounding pointer
    warns; the Stop hook does not need jq and still refuses as before. Report the exact install command for
    anything missing; install nothing yourself. Read `claude --version` too,
    and the FLOOR rows of the compatibility table in the edition's Part 2
    (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 2 --section 'The host builds and the product facts'`),
    never from memory; nothing printed is a read that
    failed, never a pass.
    For each FLOOR row the version is below, report the row's id, its build, what
    the row says happens below it, and name the update; a READING row
    is not reported. Where `.claude/settings.json`'s bypass-deny entry
    carries no `onFailure` key, report the one edit the refresh prints for it.
    Each of these is a report, not a finding.
12. The instance records which plugin stamped it: `.claude/sdd.json` carries
    `plugin.version`. None recorded, or one older than the plugin this
    session runs, is a finding recommending `/setlist-sdd:upgrade`. When it is
    NEWER, this session is the stale party: say so, and recommend no refresh
    from it.
13. **The `release` block is coherent**: an absent block
    is no finding, and a declared model has the marker it claims.
14. Every PARKED row in the STATUS inventory states both a reason and a revisit
    trigger in its note. Report a row missing either, and what it is missing,
    as a finding; do not invent the trigger.
15. If `.claude/sdd.json` declares `identity.user_email`, report it beside the
    machine's current `git config user.email` as INFORMATION, and where they
    DIFFER say that nothing refuses a commit made under the wrong one: this
    item is the only place the two are compared. An absent key is not a
    finding. Where the ACTIVE spec's `Driver:` line names a handle other than
    the declared one, report both as
    INFORMATION: a teammate may hold the spec.
16. The ACTIVE spec carries a `Spec-hash:` field and a `Driver:` line. The
    absence of either is INFORMATION: an older spec acquires them at its next
    flip to ACTIVE. Report the `Driver:` line as INFORMATION. Never write either
    here: a recomputed hash
    would erase the drift it exists to surface. Where the status record's
    `driver` key for the spec names another handle than the
    header's line, report both as INFORMATION; nothing refuses either.
17. If `.claude/sdd.json` declares `"attestation": {"required": true}`, the
    ACTIVE spec has an approval attestation at `specs/attest/NNNN.json` with its
    `.sig` beside it. Presence is INFORMATION and absence is not a
    finding: a spec approved before the project turned it on acquires one on
    its next lifecycle transition. **Never write or re-sign one here**: that is
    checkpoint's job, in a session where a human is present.

18. **The git-hook boundary is LIVE**: `.githooks/` carries the three
    hooks, `core.hooksPath` and `merge.ff` are set, and the audit's declared
    baseline is reported.
19. **The status record versus the page**: where `.claude/status.json`
    exists, its tokens and specs/STATUS.md are compared; a divergence is
    information, a malformed record a finding.
20. **Double declaration**: one file in two specs' `Owns:` sets, or in a
    spec's and a chore's, is information.
21. **The two wiring files the refresh leaves when the team changed them**: the forge
    check's workflow and `.github/CODEOWNERS`, compared with the plugin's
    templates and reported.
22. **The diagram reports** (where the diagram checks are armed): reports only,
    never blocking findings.
23. **What loads from outside the instance**. Name the skills and
    plugins this machine loads into every session beside the instance's own:
    the directories under `~/.claude/skills/` (the user's) and
    `~/.claude/skills/synced/<bucket>/` (synced from the account), the plugin
    keys in `~/.claude/plugins/installed_plugins.json`, and the directories
    under `~/.claude/plugins/synced/<bucket>/` (`$CLAUDE_CONFIG_DIR` in place of
    `~/.claude` where it is configured). `refresh-instance.sh .` prints the same
    list, under "outside this instance". Names only: read
    no content, and say that no Setlist check compares these files. This is a
    report, not a finding.
24. **The model binding answers now**: where the
    settings set `"model": "opusplan"`, say first that it spends two short
    headless sessions, then probe both phases and name any phase off its tier.
    The steps, and the lines read at no quota, are in the references file.
25. **The system spec**. Where `.claude/sdd.json` records
    `system_spec`, read it. A path is resolved against the instance root: one
    that does not exist or cannot be read is a finding, naming the path and the
    fix (record the path `system.md` has from here, or restore the file). A URL
    is reported as recorded and not fetched; tell the user to open it. Then read
    spec 0001's `Cites:` header lines: none naming the recorded system spec is a
    finding. Where the key is absent, report nothing.
26. **The test audit**. `git grep -n -E '^Test audit: plugin [0-9]' HEAD -- ':(glob)specs/*.md'`
    names each committed spec that records one: report it with its Status. Where
    it names none, report that no test audit is recorded and that
    `/setlist-sdd:test-audit` writes one when the user wants it. A report, never a
    finding.

## Gotchas (field-observed)

None observed yet.
