# Dated additions and edition deltas, v1.7 to v1.31

What a person must do, be offered or be warned of, per edition. What each one
delivers is described in `${CLAUDE_PLUGIN_ROOT}/setlist-changelog.md`: from
v1.14 under "Upgrade deltas, v1.14 onward", before it in the Changelog. The refresh records `plugin.version`, replaces
the hook set as one and migrates nothing, except where an entry says otherwise. An
edition not listed asks nothing beyond the skill's own steps.

Every golden rule offered below is in the words of
`${CLAUDE_PLUGIN_ROOT}/templates/root/CLAUDE.md.tmpl`, a new rule numbered after the
instance's own. The human takes or declines each offer; record a decline in the
umbrella ADR.

- **Add the `release` block to `.claude/sdd.json`** (edition v1.7). Write
  `"release": {"model": "none"}` unless the project already has a release
  practice to declare, appended AFTER the `plugin` block. `none` means users
  run the trunk. Do not infer
  `tags` from the presence of tags, or `version-file` from the presence of a
  VERSION file: a person declares a model.
- **The GIT HOOKS and their config** (edition v1.7). The refresh delivers
  them; do not install them by hand. After it, confirm that
  `git config core.hooksPath` reads `.githooks` and
  `git config merge.ff` reads `false`. Where the instance is not a git work
  tree the script warns and sets neither: a person has to. Warn the human that
  merges that used to fast-forward now
  create merge commits, and that `git merge --squash <branch>` stops with
  `fatal: options '--squash' and '--no-ff.' cannot be used together`: use
  `git -c merge.ff=true merge --squash <branch>`, which `pre-commit` still gates.
- **Tell an instance with pre-boundary history that the per-push escape ends here**
  (edition v1.18). Where `.claude/sdd.json` was committed before `.githooks/`
  arrived, the refresh records `audit.baseline`, so the audit judges the
  history from that commit on and `SETLIST_SKIP_TRUNK_AUDIT=1` stops being the
  price of pushing. Say which commit was recorded.
- **Tell the human what the boundary move means.** The scope hook only
  advises. The bypass deny and the Stop hook still refuse inside a session, and
  neither is the guarantee. The two per-merge git hooks refuse at commit and
  merge time as early warning, and the GUARANTEE is the trunk audit at `pre-push`. The
  known ways past it (`--no-verify`, the forge merge button, the per-clone
  config) are in the edition's Known limitations.
- **Declare the git identity, or the Driver handle** (plugin 1.1.0).
  `"identity": {"user_email": "..."}` in `.claude/sdd.json` lets
  `/setlist-sdd:validate` report a mismatch with the machine's
  `git config user.email`; nothing refuses on it. It is also the Driver handle.
  When `identity.user_email` is absent, ask for the Driver handle, offering no value, and
  write only what you are told, in this chore's commit, saying so to the
  human; git's identity is never read for it. With no answer,
  write nothing and tell the human the next flip asks again, and an unattended flip
  parks, its line naming the edit that ends it.
- **Mention the `Spec-hash:` field, and migrate NOTHING** (edition v1.7).
  Existing specs acquire one at their next transition to ACTIVE, and the drift
  warning works from then on. Do not back-fill: a hash computed
  today over a spec approved months ago attests to nothing.
- **Mention the `attestation` block, and migrate NOTHING** (edition v1.11).
  Do NOT turn it on during an upgrade, as Part 8c says. Tell the human
  the block exists, that `"custody": "signer"` with a key they hold
  works without a forge, and that `"custody": "forge"` means no key at all:
  the approval is the flip landing on the protected
  trunk through a required review, verified by the stamped forge check, which
  the team must REQUIRE on the trunk.
- **Mention the diagram half, and migrate NOTHING** (edition v1.15). Where
  `steering/structure.md` carries a Mermaid section and there is no
  `docs/diagrams/`, report in one line that the half's checks are off (a file
  under `docs/diagrams/` with the four-line header, or a `diagram_command` in
  `.claude/sdd.json`, arms them), that until then the instance loses nothing, and
  that opting in is a chore with its own branch and close, which retires the
  old section to `docs/diagrams/retired/` and seeds the altitudes under the
  human's review. Then stop: do NOT create the directory, split the diagram
  or redraw anything.
- **Mention the status record, and migrate NOTHING** (edition v1.12). An
  upgrade NEVER creates `.claude/status.json`; until it exists the page readers
  keep deciding, byte-identically. Tell the human that opting in is
  `/setlist-sdd:checkpoint`'s one-time transcription, and never run it during the
  upgrade.
  **Check for a name collision first**: a project
  that already tracks its OWN `.claude/status.json` (some deploy tools write
  one) is refused with `SLH-RECORD-MALFORMED` once the hooks arm. Surface it
  to the human BEFORE arming: they relocate the file or decline the record
  path. Never overwrite it.
- **The v1.14 delta (plugin 2.6.0).** Three things are left for a
  person. Wire the Stop hook: the refresh exits 3 until
  `.claude/settings.json` carries the `Stop` entry the template shows (no
  matcher, timeout 60). Fill the
  `@OWNER` slot in `.github/CODEOWNERS` with the team that owns the enforcement
  layer; where the project keeps
  its own `CODEOWNERS` at the root or in `docs/`,
  the person adds to that file the protected paths the refresh names. Require the
  check named `setlist forge check` on the trunk at the forge, in a ruleset,
  with one approving review and review from Code Owners: until then the check
  reports and does not govern. The `gates` block IS migrated, with no verdict
  changed; tell the human the tiers exist
  and let them declare a cheaper `commit` tier if they want one. Under `forge`
  custody an instance that refused every commit since v1.11 stops refusing once
  the check is in the tree.
- **The v1.18 delta (plugin 2.10.0).** Under `forge` custody, turn on "Require
  review from Code Owners" in the trunk's ruleset BEFORE the upgrade lands, or
  the refreshed
  check refuses the next closing pull request (`FC-NO-CODE-OWNER-REVIEW`).
  Offer one edit to `.claude/settings.json`: `Read(.env.*)` replaced by the
  template's named files, so the session can read the `.env.example` it keeps
  current; the instance loses nothing by declining.
- **The v1.19 delta (plugin 2.11.0).** The version the refresh records puts
  the close review, the overlap refusal and the merge-edit report in force for
  closes made from then on; no earlier close is asked for them. Where another
  hook manager holds `core.hooksPath`, the refresh
  chains it: commit `hooks_chain` in `.claude/sdd.json` and the pass-throughs
  under `.githooks/` with the migration.
  Offer the three golden rules v1.19 adds (carry a spec through
  and build nothing beyond it, a real check or no claim, ideas first when
  ideas are asked for) as one edit to the instance's `CLAUDE.md`.
- **The v1.20 delta (plugin 2.12.0).** Tell the human that `models`
  is recorded only by a bootstrap probe and is never migrated, and that the
  stamped deny and ask rules need the Claude Code build in row H15 of the
  compatibility table, Part 2 of setlist.md.
- **The v1.21 delta (plugin 2.13.0).** When the
  report prints the `jq` edit that adds `"onFailure": "block"` to the bypass
  deny's entry in `.claude/settings.json`, offer it (it needs the build in row
  H17 of the compatibility table; an older one ignores it). When the
  report calls `.github/workflows/setlist-forge-check.yml` STALE, offer the
  printed `cp` from the template, and say
  that any local edit to the workflow (a runner label) is re-applied after it. Offer
  golden rule 13 ("delegate the mechanical, never the deciding").
- **The v1.22 delta (plugin 2.14.0).** Offer one edit to
  `.claude/settings.json`: the earlier Bash entry for
  reading environment files replaced by the `Bash(cat <name>)` entries in
  `${CLAUDE_PLUGIN_ROOT}/templates/claude/settings.json.tmpl`. In a UI instance, offer
  `${CLAUDE_PLUGIN_ROOT}/templates/docs-design/INDEX.md` as
  `docs/design/INDEX.md` where absent, and say that a design locked on the
  standalone site, read-only since the date in row P1 of the compatibility
  table, is committed under `docs/design/`.
- **The v1.23 delta (plugin 2.15.0).** Say that the version the refresh records
  puts two push refusals in force (`SLH-CLAIM-NOT-ON-TRUNK`,
  `SLH-CLAIM-NUMBER-TAKEN`), and that an unmerged branch cut before the
  upgrade is not asked for them, and refuses a record carrying `driver` as
  `SLH-RECORD-MALFORMED` until it merges the trunk.
- **The v1.24 delta (plugin 2.16.0).** Deliver the audit and the library
  together: an audit beside a library of another interface refuses as
  `SLH-AUDIT-LIBRARY`. The verdict delta may read `SLH-BASELINE-AT-TIP` on a
  history merged in the adoption shape: that is information. Offer golden rule
  13's sentence for a session that can start no subagent. Say that an instance
  stamped before 2.16.0 has no
  `.claude/stamp-record.json`, so `scripts/unstamp.sh` there removes a file only
  where its bytes are those a Setlist release delivered at that path.
- **The v1.25 delta (plugin 2.17.0).** An instance stamped before reads its
  bypass deny `NOT WIRED IN A WAY THAT RUNS THEM` at exit 3 until the matcher
  is the template's `Bash|PowerShell`: offer that edit, with the `_comment`
  pointer. In an instance recorded below 2.17.0 that has no `scans` key the
  refresh writes `"scans": {"emdash": true}`, so the instance keeps the em-dash scan it had; a branch cut
  before the upgrade commit reads the scan off until it carries the key. Offer
  golden rules 10 and 1. Rule 1
  has two variants in the template: where `scans.emdash` in `.claude/sdd.json`
  is true after the refresh, offer the lines marked `{{IF:EMDASH}}`, otherwise
  those marked `{{IF:NOEMDASH}}`, with the marker taken off.
- **The v1.26 delta (plugin 2.18.0).** Tell the human
  the first push of the trunk after the upgrade walks the whole frame once. Offer
  golden rule 13's sentence "Planning is never forked, ..." from the template.
- **The v1.28 delta (plugin 2.20.0).** Tell the
  human the three things that can meet the instance: a role of `""`, `.`, `./`
  or `/` is refused at the first commit until it names real code paths; a spec
  approved before the upgrade that quotes the Closing report heading in a fence
  above its real one reads SPEC DRIFT and, with attestation on, needs
  re-approval; and where `identity.user_email` is absent, the Driver
  handle is asked for, as above.
- **The v1.29 delta (plugin 2.21.0).** Three things
  can meet an upgrading instance. A spec left REVISED with attestation on
  refuses work under the role paths until it is ACTIVE again
  (`SLH-ATTEST-REVISED`). A pull request
  that changes the scan exclusions, the push gate or the signers file is judged
  under the trunk's, so such a change lands alone, and a renamed gate is two
  pull requests. An answers file line the stamp passed over (`Trunk=`, `trunk:`,
  `export trunk=`) is now refused at the next stamp. An instance stamped by
  2.16.0 to 2.20.0 and refreshed by one of them keeps record entries those
  refreshes did not move, and a later remove leaves those files, named.
- **The plugin's new name** (edition v1.30, plugin 2.22.0). Every command has the
  same name after a new prefix: `/setlist:upgrade` is now `/setlist-sdd:upgrade`.
  Section 3 of the skill rewrites what the refresh lists, with the human's yes.
  Before the yes, say that `/setlist-sdd:remove` later leaves a stamped file
  that was edited, `.gitignore` and the scaffold skill among them. Leave
  journals, decision records and existing specs as they are, and read an older
  delta's command under the new prefix. Tell a team that a clone upgraded first
  prints the new prefix to people whose plugin is still the old one. Each of them
  runs `claude plugin marketplace update setlist`, then
  `claude plugin install setlist-sdd@setlist`, and restarts the session. Where
  the plugin was installed with `--scope project`, both run in that project, the
  second ends with `--scope project`, and the change to `.claude/settings.json`
  is committed before the restart.
- **The v1.30 delta (plugin 2.22.0).** Four things can meet an upgrading
  instance. An approved spec that carries a second line beginning `Spec-hash:`
  above its Closing report reads SPEC DRIFT once and, with attestation on, is refused `SLH-ATTEST-STALE`
  until `/setlist-sdd:checkpoint` approves it again. A `scaffolded` that is neither
  true nor false is refused at a close, and by the forge check, where no gate is
  recorded (`SLH-SCAFFOLDED-SHAPE`): set it to true or
  false, without quotes, on a forge in a pull request of that file alone. A
  secret behind a list or a tuple of names is refused where it passed. An
  answers file line that is not `key=value` with a key the stamp reads is
  refused by its number at the next stamp. Where the report names a settings
  file that turns the session hooks off (`ST-SESSION-HOOKS-OFF`), show the
  human its line. A refresh that stopped is finished by the same command.
  Offer golden rules 14 ("tests earn
  their place") and 15 ("red first"). Declining the two
  does not decline the close review's reading of the tests. Offer golden rule
  13's sentence that the close review runs in the `close-reviewer` agent. With
  the refreshed `specs/TEMPLATE.md` a criterion gains a test level and a spec a
  `test-map` block: an open spec without them closes as before, and the close
  names the block as missing. `test_files` in `.claude/sdd.json` is optional and
  is not written. The refresh offers `/setlist-sdd:test-audit`, and
  `/setlist-sdd:validate` reports it until a committed spec records one; the
  migration chore closes without it.
- **The v1.31 delta (plugin 2.23.0).** Nothing is offered and no file of the
  instance's own changes. Two things can meet the upgrade. It is refused
  (`ST-RUN-ALIVE`) while another stamp, upgrade or remove is alive in the same
  directory. Tell the human which run it names, wait for it to end, and run the
  same command again. A plugin before 2.23.0 takes no such note before it
  reads, so ask that no session with an older plugin stamps or upgrades this
  directory meanwhile. And where an upgrade was stopped and a file was then
  put in `.githooks/` at the name of a pass-through, the run that finishes it
  leaves that file, and names it where it chains the layer: the hook it stands for in the chained layer
  runs only if that file runs it, so ask the human which of the two they want.
  An executable one put there before Setlist was armed is refused instead
  (`ST-HOOKSPATH-FOREIGN`): move it out of `.githooks/` and leave
  `core.hooksPath` as it is, then run the upgrade again.
  After the upgrade, the secret scan refuses a key in more forms of
  lists and calls than before, so a commit that used to pass can be refused.
- Record all of this inside the umbrella ADR.
