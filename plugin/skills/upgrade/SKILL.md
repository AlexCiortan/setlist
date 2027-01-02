---
name: upgrade
description: Upgrade a Setlist instance to this plugin's edition, or grow a solo instance to the full set
disable-model-invocation: true
---

You are upgrading a repo that already runs an earlier edition of the framework.
The protocol is the edition bundled with this plugin: follow it as written,
and on any conflict it wins.

Load the protocol first. Run:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 8c`
and follow that text (the Upgrade Protocol) for everything below.

## 0. State the plugin you are operating from, before anything else

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/plugin-skew.sh"` and report its output
verbatim to the user before touching a file. If it reports SKEW, stop:
restart the session and run the upgrade there. The plugin moves only by
`claude plugin update setlist-sdd@setlist` and a restart, unless the user turned
auto-update on; `/plugin marketplace update setlist` alone leaves the
installed version as it is. A note about a former name is a tree the rename
left in the cache: quote it and go on. If the check reports that the state is
unverified, say that too, in those words; unverified is not clean.

## 1. Establish old and new

A forge add (`"profile": "forge"`, Part 8b) runs section 3's refresh alone:
skip sections 1, 2 and 4 and the `AGENTS.md` step, and say so.

- The OLD edition is the framework markdown committed at this repo's root:
  `setlist.md`, or one file under the edition's
  original filename on a pre-cutover instance. Read its version from its
  Edition header line (the
  Version line in older editions); do not ask the user for it.
- The NEW edition is the one bundled at the plugin root. Read the delta from
  `"${CLAUDE_PLUGIN_ROOT}"/setlist-changelog.md`: its
  Changelog section is the authoritative delta list. Print it one edition a
  command, oldest first, from the edition after the old one to the new one, with
  the second number of the edition in the place of `NN`:
  `awk '/^(- \*\*|## )/{p=/^- \*\*(The )?v1\.NN[ .]/} p' "${CLAUDE_PLUGIN_ROOT}/setlist-changelog.md"`.
  It prints the edition's entry and, from v1.14, its upgrade delta. Nothing
  printed is a read that failed, never an edition with no delta.
- Ask conversationally: how was the old edition adopted (a chore number, or
  the original bootstrap/retrofit), and which ADR records it, if any.
- **When the editions match but the plugin has moved**, this is
  not a full migration. Run section 3's verdict delta and its enforcement-file
  refresh, nothing else, and close it as an ordinary docs-only chore
  with a one-line ADR naming the plugin version, not an umbrella migration
  ADR.

## 2. Run Part 8c as written

All mechanics come from the loaded Part. The committed edition is three files:
the plugin root's `setlist.md` replaces the instance's (an edition file
carrying an older name is git-renamed to `setlist.md` first), and
`setlist-operations.md` and `setlist-changelog.md` are copied beside it, all
in one commit.

## 3. Plugin-era migration (part of the same chore)

The plugin was named otherwise before 2.22.0. Under `old command names` the
refresh report below lists each command that begins `/sdd:`, `/sdd-framework:` or
`/setlist:` in RUNBOOK.md, CLAUDE.md, AGENTS.md, .gitignore, CODEOWNERS, the
instance-owned skills and the settings files, with its new spelling. Show the
human the list, and with their yes write the new spelling the report prints in
each place, and record it in the umbrella ADR. A line it lists in
`specs/TEMPLATE.md` waits for that file's own step below, and is written there
only if the template is an adapted one that stays. The v1.30 delta says what an
edit here costs later.

When the instance predates this plugin, also:

- Remove the generated per-project checkpoint skill
  (`.claude/skills/checkpoint/`) and rewrite every RUNBOOK.md and CLAUDE.md
  reference from `/checkpoint` to `/setlist-sdd:checkpoint`.
- Remove the generated per-project validate skill (`.claude/skills/validate/`),
  whose checks ship as `/setlist-sdd:validate`. Relocate the checks and
  notes the instance added to its copy first, into an
  instance-owned skill under the instance's own name; then rewrite `/validate`
  references to `/setlist-sdd:validate` (RUNBOOK.md, CLAUDE.md, .gitignore comments).

Every upgrade does the rest, in this order:

- **`.claude/sdd.json` first.** Where it is missing, create it from its template
  (the script refuses without it), with this repo's real src and tests role
  paths, the full-suite command as `gate_command`, `gates.close` and
  `gates.push`, and scaffolded=true.
- **The `trunk` field** in it must carry the plain NAME of the
  branch the project merges onto, never a ref path and not the remote's
  default by itself. Prefer, in order:

  1. the branch you are on now, if it is the one this project merges onto:
     `git symbolic-ref HEAD | sed 's#^refs/heads/##'`
  2. the local branch whose upstream is the remote's default:
     `git for-each-ref --format='%(refname:lstrip=2) %(upstream:lstrip=2)' refs/heads`
     and take the one whose upstream matches `origin/HEAD`
  3. the remote's default:
     `git symbolic-ref refs/remotes/origin/HEAD | sed 's#^refs/remotes/[^/]*/##'`
  4. main
- **Read the verdict delta before anything is applied.** Run
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh-instance.sh" --delta .`
  (`--delta --merges N .` for another count than 50) and quote its output
  verbatim. It writes nothing. Below the top of a repository it says that
  nothing was compared: report that, never a clean delta. Walk the human through each listed commit:
  a line in the first list is a push the upgrade will refuse, so it is settled
  (a close record completed, a chore recorded) or accepted as a known refusal in
  the umbrella ADR before the upgrade lands; a line in the second list is history
  the new frame stops judging.
- **Refresh the enforcement files with the script, never by hand:**
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh-instance.sh" .` reports what
  would change, each hook copied byte for byte, and `--apply` before the path performs it. Read
  the report before applying: a file listed as differing may be a deliberate
  instance edit, a fork to surface in the umbrella ADR and never to overwrite
  without the human's go. Where it refuses with a "cannot write" line and "nothing
  has been changed", stop and tell the human to run it from a terminal or approve the
  unsandboxed retry; never edit settings or the mode to get past it.
- **The team's two files.** The forge check's workflow and
  `.github/CODEOWNERS` are delivered when ABSENT (the ownership file not on a
  solo instance, nor where the project keeps its own at the root or in `docs/`),
  the workflow also where it holds an older release's bytes, unchanged. One the
  team changed is reported by file and left as is.
- **Exit code 3 means the refresh applied INCOMPLETELY:** the git settings are
  not armed here (the note says why), the version was not recorded, or
  `.claude/settings.json` needs an edit the script named and never makes
  itself. Make the named edits by hand and re-run until it exits 0. In a linked
  worktree whose settings are not armed, run it from the main worktree. Below the
  top of a repository it stays 3: report the boundary as not in force until the
  instance is its own repository. Do not report the upgrade as done on a 3.
- **A linked worktree on a branch cut before the main worktree's migration**
  records its own `audit.baseline`, so merging that branch conflicts on
  `.claude/sdd.json`, and either value is sound.
- **The retired hooks** (`.claude/hooks/commit-gate.sh`,
  `.claude/hooks/close-gate.sh`): the refresh reports them and the
  `settings.json` entries that still run them, and prints the exact edit that
  removes both; the report changes no exit status. Show the human the report, let them run the printed edit,
  then re-run the refresh; a fork of a retired hook is reported and left alone.
- **The wiring** in `.claude/settings.json` is what
  `${CLAUDE_PLUGIN_ROOT}/templates/claude/settings.json.tmpl` shows: scope
  hook on Write|Edit|MultiEdit|NotebookEdit and bypass deny on Bash|PowerShell,
  both PreToolUse; regrounding hook on SessionStart and stop hook on Stop, no
  matcher; an explicit `timeout` on every entry, since a timed-out hook is a
  skipped gate. Add `"fallbackModel": ["default"]` where the file lacks it; the
  refresh does not report it. Hooks load at
  session start, so a new wiring binds from the NEXT session onward.
- **`grow`** (`/setlist-sdd:upgrade grow`): run the refresh with
  `--grow` to report, then `--apply --grow`, which takes a solo instance to the
  full set, one step per run. Commit the config change and the delivered files
  with the upgrade. The other way has
  no script: Part 8c gives the hand route. **A forge add**
  (`"profile": "forge"`): the refresh updates the check, its library, the workflow
  and the recorded version, and nothing else: wire no hook, setting or git config.
  `--grow` refuses it and names Part 8b's one step.
- **Read the refresh's edition and binding drift report, and quote it
  verbatim.** Under the heading `edition and binding drift` it prints each line
  of the instance's own prose that names another edition (`SLH-EDITION-DRIFT`)
  or binds a model-ladder tier to another alias (`SLH-BINDING-DRIFT`), with the
  value the new edition holds; a run that finds none prints no heading.
  Then take the lines one at a time: a CURRENT-STATE sentence is rewritten to the
  value named beside it, in this chore's own commits; a PROVENANCE citation (the
  edition a field arrived in) is left as written and recorded as reconciled under
  the umbrella ADR. **The migration
  chore does not close while a listed line stands.** Re-run the report after the
  rewrites and quote the clean run. What it lists under
  `outside this instance` no Setlist check compares: say so. The drift report's last line
  names Claude Code's `/doctor prompt-audit`; running it is the human's choice,
  not this chore's.
- Refresh `specs/TEMPLATE.md` from the new edition:
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" appendix-c` (the template body
  inside the fences). Existing specs are historical text and are not
  retrofitted. **A template you adapted is left** (Part 8c).
- The close-reviewer agent and the `verify` skill are delivered by the
  refresh, not by hand, and so are the qa-verifier and spec-reader agents.
  A copy that differs is REPLACED, the previous one kept as
  `.setlist-backup` beside it (numbered where an earlier one stands), or with
  no backup where it is a release's own bytes, committed. Quote the refresh's
  lines for them, and surface a backup it wrote as a hand edit to fold back in
  and record as a deviation, or to drop.
- Stamp `AGENTS.md` if missing, by hand, since the refresh does not deliver
  it: copy
  `${CLAUDE_PLUGIN_ROOT}/templates/root/AGENTS.md` to `AGENTS.md` at the root.
  If a different
  `AGENTS.md` exists, it is the project's: surface the diff instead of
  overwriting, and tell the human that Claude Code reads `CLAUDE.md` where both
  exist.
- **Every dated addition and every edition's delta, v1.7 to v1.31**: read
  `${CLAUDE_PLUGIN_ROOT}/skills/upgrade/references/deltas.md` and walk each entry whose edition or plugin
  version lies after the instance's recorded one, in order. An entry you skip
  is an edit the instance never receives.

## 4. Instance skill flags (any instance stamped before plugin 1.6)

The generated skills (`.claude/skills/scaffold`, and `browser-qa` where
present) are the instance's own; the upgrade never rewrites their bodies,
but for an old command name, with a yes (section 3).
Ensure each SKILL.md has `disable-model-invocation: true`, adding the line when
missing, and record it in the umbrella ADR.

## Gotchas (field-observed)

- "Already byte-identical" and "already current" are claims: verify
  them with a checksum or a diff against the plugin's template before leaving
  a file alone.
