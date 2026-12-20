# Dated additions and edition deltas, v1.7 to v1.29

Read on demand from `/setlist:upgrade` (its SKILL.md names when).

- **The history the skill body no longer narrates** (moved here in plugin 2.17.0, where
  history is the content). The first plugin patch that changed stamped files was
  1.0.1's fail-closed hooks. As of plugin 1.0.2 the instance records which plugin
  stamped it (`.plugin.version`), so an instance stamped earlier records nothing.
  Before 2.13.0 the qa-verifier was stamped by hand where missing and a hand-edited
  copy was kept. The trunk question once led with the remote's default branch, the
  wrong question on a git-flow repository, and a recorded full ref path once disabled
  both hooks in silence.

- **Add the `release` block to `.claude/sdd.json`** (edition v1.7). Write
  `"release": {"model": "none"}` unless the project already has a release
  practice to declare, appended AFTER the `plugin` block rather than reordering
  the file. `none` is the WRITTEN DEFAULT and not a placeholder: it means users
  run the trunk, which is the true answer for most instances. Do not infer
  `tags` from the presence of tags, or `version-file` from the presence of a
  VERSION file; a model is declared by a person, and `/setlist:validate`
  check 13 will hold whatever is declared to its marker.
- **The GIT HOOKS and their config** (edition v1.7, the enforcement boundary).
  **The refresh script above delivers this; do not install it by hand.**
  `refresh-instance.sh --apply` copies `pre-commit`, `pre-merge-commit`,
  `pre-push` and `setlist-hook-lib.sh` from
  `${CLAUDE_PLUGIN_ROOT}/templates/git-hooks/` into a TRACKED `.githooks/`,
  makes the three hooks executable and DIES if any is not, and sets both
  `git config core.hooksPath .githooks` and `git config merge.ff false`. A
  hand copy is what this bullet used to ask for and it is the worse path. Git
  skips a non-executable hook SILENTLY, so a manual install that loses the mode
  bit leaves a boundary that stops nothing and says nothing.
  **Both settings, and the second is not optional**: a fast-forward merge fires
  no git hook at all, so without it `git merge spec/0001-x` walks unreviewed
  work onto the trunk past the boundary.
  What is left for a person here is the VERIFICATION and the warning, not the
  install: confirm `git config core.hooksPath` reads `.githooks` and
  `git config merge.ff` reads `false` after the refresh (`/setlist:validate`
  check 18 asserts exactly this), and warn the human that this is a BEHAVIOURAL
  change they will feel immediately, since merges that used to fast-forward now
  create merge commits. **Tell them about the squash too**: `merge.ff = false`
  implies `--no-ff`, and git refuses that with `--squash`, so
  `git merge --squash <branch>` stops working with
  `fatal: options '--squash' and '--no-ff.' cannot be used together`. The error
  names neither Setlist nor the setting, so an operator who is not told has
  nothing to search for. The workaround is `git merge --ff --squash <branch>`,
  which `pre-commit` still gates because the commit completing a squash reaches
  it. If the instance is not a git work tree the script warns
  and sets neither, which is the one case where a person has to act.
- **Tell an instance with pre-boundary history that the per-push escape ends here**
  (edition v1.18). When `.claude/sdd.json` was committed before `.githooks/`
  arrived, the trunk audit used to judge every merge in between and refuse every
  push; the refresh now records `audit.baseline` in the migration commit, so the
  audit judges this history from the commit the instance was first governed at,
  and `SETLIST_SKIP_TRUNK_AUDIT=1` stops being the price of pushing. The
  migration commit is the one that carries the key: say which commit was
  recorded, and that it is a declaration in a reviewed file rather than a
  setting.
- **Tell the human what the boundary move means.** The PreToolUse gates are now
  ADVISORY, and within the git hooks the GUARANTEE is the push-time trunk audit:
  the two per-merge hooks keep refusing at commit and merge time as early
  warning, and the audit at `pre-push` is what stands between unreviewed work
  and a shared trunk. Nothing is removed and no workflow breaks, but a bypass
  spelling of a session gate, and a route past a per-merge hook, are MAJORs
  rather than release blockers now, and the real holes (`--no-verify`, the
  forge merge button, the per-clone config) are listed in the edition's Known
  limitations. An upgrade that silently changes what a guarantee means is worse
  than one that says so.
- **Optionally declare a git identity** (BL-007, plugin 1.1.0). If this machine
  holds more than one git identity, add `"identity": {"user_email": "..."}` to
  `.claude/sdd.json` and `/setlist:validate` reports a mismatch with the machine's
  `git config user.email` at each health check (nothing warns at
  commit time, and nothing refuses). Do NOT add it silently: no key means no check, which is the correct
  default, and writing whatever `git config user.email` currently returns would
  ratify a possibly-wrong value rather than declare an intended one. Ask.
  The same key is the Driver handle, and the checkpoint never reads git's identity for it.
  When `identity.user_email` is absent, ask for the Driver handle, offering no value, and
  write only what you are told, as `"identity": {"user_email": "<handle>"}` in
  `.claude/sdd.json` in this chore's commit, saying so to the human. With no answer,
  write nothing and tell the human the next flip asks again, and an unattended flip
  parks, its line naming the edit that ends it.
- **Mention the new `Spec-hash:` field, and migrate NOTHING** (BL-005, edition
  v1.7). Existing specs simply lack it and acquire one at their next transition
  to ACTIVE. Do not back-fill hashes across historical specs: a hash computed
  today over a spec approved months ago attests to nothing, and writing one
  would turn a truthful "not yet covered" into a false "verified". Tell the human
  the field exists and that the drift warning starts working from the next spec
  that goes ACTIVE.
- **Mention the new `attestation` block, and migrate NOTHING** (KL3, edition
  v1.11). It is `"attestation": {"required": false}` and OFF is the shipped
  default, so an upgraded instance behaves exactly as it did. **Do NOT turn it
  on during an upgrade.** Turning it on requires deciding where the signing key
  lives, and that is a decision about the project's threat model rather than a
  migration step: a key the build process can reach lets a headless run sign its
  own approval, so switching this on without that conversation would hand
  somebody an integrity chain whose strength nobody established. Tell the human
  the block exists, that `"custody": "signer"` with a key they hold is the model
  that works without a forge, and that `"custody": "forge"` (built in edition
  v1.14) means no key at all: the approval is the flip landing on the protected
  trunk through a required review, verified by the stamped forge check, which
  the team must REQUIRE on the trunk for it to be a boundary.
- **Mention the diagram half, and migrate NOTHING** (BL-005's precedent applied
  a fourth time). DETECT the old shape: a `steering/structure.md` carrying a
  Mermaid section and no `docs/diagrams/` directory. REPORT it in one line:
  this instance carries one diagram at one altitude; the diagram half's checks
  are off until `docs/diagrams/` exists; opting in is a chore of its own. Then
  stop. Do NOT create the directory, do not split the diagram across altitudes,
  and do not redraw anything. An upgrade is a planning-and-documentation act,
  and a redrawn architecture is neither: it is a scan of the code producing
  claims nobody reviewed, landed on a docs-only chore branch where nobody would
  look for them. Creating the directory is also not a neutral act, which is the
  second reason: its presence ARMS the close's diagram checks, so an upgrade
  that created it would turn on refusals for a project whose diagrams nobody has
  read yet. Tell the human the half exists, that opting in is a chore with its
  own branch and close where the old section is retired to
  `docs/diagrams/retired/` and the altitudes are seeded under their review, and
  that until then the instance loses nothing and behaves exactly as it did.
- **Mention the status record, and migrate NOTHING** (RP1, edition v1.12;
  BL-005's precedent applied a third time). An upgrade NEVER creates
  `.claude/status.json`: stamp parity explicitly excludes it, because the only
  path that may create the record unattended is a birth, where there is
  nothing to transcribe and therefore nothing to launder. Until the file
  exists the instance is a legacy instance and loses nothing: the page readers
  keep deciding, byte-identically. Tell the human the record exists, that new
  instances are structured from birth, and that opting in is
  `/setlist:checkpoint`'s one-time transcription. It reads STATUS.md, prints
  exactly what it would record, and writes the file only after the human
  confirms the list. Never run that transcription yourself during the upgrade,
  and never unattended: an unconfirmed transcription launders the frozen
  readers' possible misreadings into the authoritative record.
  **Check for a name collision first**: presence is the switch, so a project
  that already tracks its OWN `.claude/status.json` (some deploy tools write
  one) reads as present-and-malformed the moment the 2.4.0 hooks arm, and
  role-path trunk writes and closes refuse with `SLH-RECORD-MALFORMED` whose
  message assumes a corrupted record rather than a foreign owner (measured,
  2.4.0 review). If the file exists and is not Setlist's, surface it to the
  human BEFORE arming: the legitimate exits are relocating the foreign file or
  declining the record path, never overwriting their file.
- **The v1.14 delta (plugin 2.6.0): the forge side, the Stop hook and the
  `gates` block.** The refresh delivers all of it (above); what is left for a
  person is three things. Wire the Stop hook: the refresh exits 3 until
  `.claude/settings.json` carries the `Stop` entry the template shows (no
  matcher, timeout 60), because that file is never machine-rewritten. Fill the
  `@OWNER` slot in `.github/CODEOWNERS` with the team that owns the enforcement
  layer (a standing slot is `/setlist:validate`'s finding; where the project keeps
  its own `CODEOWNERS` at the root or in `docs/`, nothing is delivered beside it,
  and the person adds to that file the protected paths the refresh names), and require the
  check named `setlist forge check` on the trunk at the forge, in a ruleset,
  with one approving review and review from Code Owners (edition v1.18: the
  check reads that setting, and under `forge` custody refuses without it,
  `FC-NO-CODE-OWNER-REVIEW`): until then the check reports rather than
  governs, and it says so on every pull request. The `gates` migration is the ONE migration
  this edition makes, because it changes no verdict: `close` and `push` from
  the single `gate_command`, `commit` empty; tell the human the tiers exist
  and let them declare a cheaper `commit` tier if they want one. Under
  `forge` custody an instance that refused every commit since v1.11 stops
  refusing the day the check is in the tree (the hooks defer to it by name).
- **The v1.18 delta (plugin 2.10.0): two things the refresh leaves to a
  person**. Under `forge` custody, turn on "Require review from Code
  Owners" in the trunk's ruleset BEFORE the upgrade lands, or the refreshed
  check refuses the next closing pull request (`FC-NO-CODE-OWNER-REVIEW`). And
  the stamped `.env` deny narrowed to the conventional secret-bearing names, which the refresh does not carry into an existing
  `.claude/settings.json`: offer the one edit that replaces `Read(.env.*)`
  with those names (and, from v1.22, the earlier Bash entry for reading
  environment files with the template's Bash entries), so the session can read
  the `.env.example` it keeps current; the instance loses nothing by declining.
- **The v1.19 delta (plugin 2.11.0): new rules dated, nothing judged
  backwards**. The refresh records `plugin.version` 2.11.0 in the
  migration commit, and that record is what puts the close review, the
  overlap refusal and the merge-edit report in force: each reads the plugin
  version a close's own `.claude/sdd.json` records, so a close made before the
  upgrade is never asked for them. Quote the verdict delta (above) before
  `--apply`. Where another hook manager holds `core.hooksPath`, the refresh
  chains it: commit `hooks_chain` in `.claude/sdd.json` and the pass-throughs
  under `.githooks/` with the migration.
  And offer the three golden rules v1.19 adds (carry a spec through
  and build nothing beyond it, a real check or no claim, ideas first when
  ideas are asked for) as one edit to the instance's `CLAUDE.md`, in the words
  of `${CLAUDE_PLUGIN_ROOT}/templates/root/CLAUDE.md.tmpl`, numbered after the
  instance's own rules; the file is the project's, so the human takes the edit
  or declines it, and a decline is recorded in the umbrella ADR.
- **The v1.20 delta (plugin 2.12.0): the audit's codes, a `verify` skill,
  nothing by hand**. The refresh delivers the `verify` skill and the
  changed `close-reviewer` agent through its report of changed bytes, keeping a
  differing copy as `.setlist-backup` (never over an earlier backup: the next
  takes `.2.setlist-backup`, and so on), and records `plugin.version` 2.12.0,
  which dates no new rule. Quote the verdict delta before `--apply`: refusals
  the old audit printed as a sentence alone now carry their codes, and the
  delta keys each old sentence by its new code. Tell the human that `models`
  is recorded only by a bootstrap probe and is never migrated, and that the
  stamped deny and ask rules need the Claude Code build in row H15 of the
  compatibility table, Part 2 of setlist.md.
- **The v1.21 delta (plugin 2.13.0): the delegated tier, the spec reader, the
  bypass deny blocking on failure, one offered edit**. The refresh
  delivers `qa-verifier` (now on `model: haiku`), the changed `close-reviewer`
  (an `effort:` default and the effort line) and the new `spec-reader` through
  its report of changed bytes, each differing copy kept as `.setlist-backup`;
  a qa-verifier the instance had adapted is in that backup, so fold its
  adaptations back in where they matter and record the deviation. When the
  report prints the `jq` edit that adds `"onFailure": "block"` to the bypass
  deny's entry in `.claude/settings.json`, offer it as one edit the human takes
  or declines (it needs the build in row H17 of the compatibility table; an older
  one ignores it). When the
  report calls `.github/workflows/setlist-forge-check.yml` STALE (a workflow from
  before v1.21 hands the refreshed check no answers file, so the check asks the
  forge nothing), offer the printed `cp` from the template the same way, and say
  that any local edit to the workflow (a runner label) is re-applied after it. Offer
  golden rule 13 ("delegate the mechanical, never the deciding") in the
  words of `${CLAUDE_PLUGIN_ROOT}/templates/root/CLAUDE.md.tmpl`, numbered after
  the instance's own rules. The refresh records `plugin.version` 2.13.0, which
  dates no new rule; quote the verdict delta before `--apply`.
- **The v1.22 delta (plugin 2.14.0): hooks and two agents through the refresh,
  two additive keys, one offered settings edit, the design surface on `/design`**.
  The refresh delivers the hook library and the three git hooks, the
  trunk audit, the re-grounding hook and the `close-reviewer` and `spec-reader`
  agents through its report of changed bytes, each differing agent copy kept as
  `.setlist-backup`; quote the verdict delta before `--apply` (an empty remote
  now audits its declared trunk alone). Migrate nothing: the `Driver:` line is
  written at the next ACTIVE flip, `Cites:` and `Contracts touched:` are
  optional, `system_spec` and `stale_days` are additive keys absent-as-before
  (the refresh keeps and names a recorded `system_spec`), and the Assumptions
  sections arrive with the next default written down. Refresh
  `specs/TEMPLATE.md` from Appendix C as above, which brings the new header
  lines. Offer one edit to `.claude/settings.json`: the earlier Bash entry for
  reading environment files replaced by the `Bash(cat <name>)` entries for the seven names in
  `${CLAUDE_PLUGIN_ROOT}/templates/claude/settings.json.tmpl`, so the session
  reads `.env.example` from the shell; the human takes it or declines. In a UI instance, offer
  `${CLAUDE_PLUGIN_ROOT}/templates/docs-design/INDEX.md` as
  `docs/design/INDEX.md` where absent, and say that a design locked on the
  standalone design site is committed under `docs/design/` before the site closes
  (row P1 of the compatibility table).
  The plugin's own skills load from the plugin and reach no instance file. The
  refresh records `plugin.version` 2.14.0, which dates no new rule.
- **The v1.23 delta (plugin 2.15.0): the hooks through the refresh, two push
  refusals dated by the stamp, one optional record key**. The refresh
  delivers the hook library, `pre-commit`, `pre-push`, the trunk audit and the
  re-grounding hook through its report of changed bytes; quote the verdict delta
  before `--apply`. Migrate nothing: a record without `driver` reads as before,
  and the checkpoint writes the key at the next ACTIVE flip. Say that the
  refresh's record of `plugin.version` 2.15.0 is what puts the two refusals in
  force (`SLH-CLAIM-NOT-ON-TRUNK`, `SLH-CLAIM-NUMBER-TAKEN`): each is asked of a
  pushed commit stamping 2.15 or later, so an unmerged branch cut before the
  upgrade is not asked, and refuses a record carrying `driver` as
  `SLH-RECORD-MALFORMED` until it merges the trunk.
- **The v1.24 delta (plugin 2.16.0): the audit and the hooks through the
  refresh, the audit beside its library, the agents, one rule offered**. The
  refresh delivers the hook library, `pre-merge-commit`, `pre-push`, the trunk
  audit, the forge check, the three agents and the verify skill through its
  report of changed bytes; deliver the audit and the library together, since an
  audit beside a library of another interface refuses as `SLH-AUDIT-LIBRARY`.
  Quote the verdict delta before `--apply`: it may read the new frame refusal
  (`SLH-BASELINE-AT-TIP`) on a history merged in the adoption shape, as
  information. Offer the stamped `CLAUDE.md`'s delegation rule its new sentence
  (no subagent: run the phase yourself, once, and name the model in its journal
  line). Migrate nothing. Say that an instance stamped before 2.16.0 has no
  `.claude/stamp-record.json`, so `scripts/unstamp.sh` there removes a file only
  where its bytes are those a Setlist release delivered at that path. The refresh
  records `plugin.version` 2.16.0, which dates no new rule.
- **The v1.25 delta (plugin 2.17.0): the hook set as one, the em-dash switch, the
  PowerShell matcher, two rules offered**. The refresh delivers the three hooks,
  the library, the audit and the forge check to every worktree as one set, a
  linked worktree and an instance below the top included, and sets
  `core.hooksPath` and `merge.ff` only from the main worktree; it records the
  version only where all six are this plugin's bytes, and otherwise keeps the
  recorded version and names the files (`SLH-VERSION-UNRECORDED`). The template's
  bypass deny matches `Bash|PowerShell`, the host's PowerShell tool included; the
  refresh never edits `.claude/settings.json`, so an instance stamped before reads
  that entry `NOT WIRED IN A WAY THAT RUNS THEM` at exit 3 until its matcher is
  edited to the template's: offer that edit, with the `_comment` pointer. The
  em-dash scan runs only where `.claude/sdd.json` sets `scans.emdash` to true; the
  refresh writes `"scans": {"emdash": true}` into an instance upgraded from below
  2.17.0 that has no `scans` key, so it keeps the scan it had, and a branch cut
  before the upgrade commit reads the scan off until it carries the key (each
  hook reads the checkout's or the pushed tip's own copy). Offer the stamped
  `CLAUDE.md`'s golden rules 10 and 1 for the human to take or decline. Rule 1
  has two variants in the template: where `scans.emdash` in `.claude/sdd.json`
  is true after the refresh, offer the lines marked `{{IF:EMDASH}}`, otherwise
  those marked `{{IF:NOEMDASH}}`, with the marker taken off, as the stamp does.
  The refresh records `plugin.version` 2.17.0.
- **The v1.26 delta (plugin 2.18.0): the refusal line, the audit record, the
  index**. The refresh delivers the hook set as one, as in v1.25; the library
  prints the refusal index's line last on a refused commit, merge or push, and
  the audit keeps `.git/setlist/audit-record` in each clone, so tell the human
  the first push after the upgrade walks the whole frame once. The edition's
  three files are replaced, so the project's copy carries Appendix D. Nothing
  is migrated and no stamped settings entry is offered. Offer the stamped
  `CLAUDE.md`'s golden rule 13 its new sentence from the template ("Planning is
  never forked, ...") for the human to take or decline. The refresh records
  `plugin.version` 2.18.0.
- **The v1.27 delta (plugin 2.19.0): the Next line, the stamp's refusals**. The
  refresh delivers the hook set as one, as in v1.25; every git hook and session
  hook differs from 2.18.0 in comments and in printed refusals, each refusal
  ending with its Next line, and is replaced with a backup. The edition's three
  files are replaced, so the project's copy carries the Next lines in Appendix
  D. Nothing is migrated and no stamped rule or settings entry is offered. The
  refresh records `plugin.version` 2.19.0.
- **The v1.28 delta (plugin 2.20.0): the hashed range outside a fence, the role
  that names nothing, the handle asked, the solo set and the forge check
  alone**. The refresh delivers the hook set as one, as in v1.25. The hashed
  range ends at the first `## Closing report` line outside a fenced block; a
  role that names no directory is refused `SLH-ROLES-SHAPE`; a crashed or
  unfinished audit is refused `SLH-AUDIT-CRASHED`; the forge check reads
  `"profile"` from the base; every script refuses by code with one Next line.
  Before its first write the refresh checks every directory and both git
  settings. An instance with no `"profile"` key reads as the full set. Tell the
  human the three things that can meet the instance: a role of `""`, `.`, `./`
  or `/` is refused at the first commit until it names real code paths; a spec
  approved before the upgrade that quotes the Closing report heading in a fence
  above its real one reads SPEC DRIFT and, with attestation on, needs
  re-approval; and where `identity.user_email` is absent, ask for the Driver
  handle with no value filled in. Nothing is migrated and no stamped rule or
  settings entry is offered. The edition's three files are replaced as in every
  upgrade. The refresh records `plugin.version` 2.20.0.
- **The v1.29 delta (plugin 2.21.0): a read that fails does not pass, no backup
  of an unchanged file, the released list, the rules from the base (new in
  v1.29).** The refresh delivers the hook set as one, as in v1.25: the git
  hooks, the library, the trunk audit and the forge check refuse by name where a
  read they depend on fails or prints nothing; a push deleting a symbolic ref
  onto the trunk is refused `SLH-TRUNK-ALIAS-DELETE`; with attestation required,
  work under the role paths is refused while a spec is REVISED
  (`SLH-ATTEST-REVISED`); the forge check judges a change to the scan
  exclusions, the push gate or the signers file under the base's as well; and
  the secret scan reads more shapes. The session hooks differ in what they print
  and are replaced. A hook, skill, agent or workflow that holds the bytes a
  Setlist release delivered at that path, committed and unchanged, is replaced
  with no backup, read from `scripts/setlist-released-blobs.txt`, which this
  plugin ships; a hook, skill or agent that differs is replaced with the
  previous file kept beside it, a second backup under a numbered name, and a
  workflow that differs is left as it is. The refresh names in
  `.claude/stamp-record.json` the bytes it writes over a file unchanged since
  the stamp, so a later `/setlist:remove` takes them; an instance stamped by
  2.16.0 to 2.20.0 and refreshed by one of them keeps record entries those
  refreshes did not move, and the remove leaves those files, named. Three things
  can meet an upgrading instance. A spec left REVISED with attestation on
  refuses work under the role paths until it is ACTIVE again. A pull request
  that changes the scan exclusions, the push gate or the signers file is judged
  under the trunk's, so such a change lands alone, and a renamed gate is two
  pull requests. An answers file line the stamp passed over (`Trunk=`, `trunk:`,
  `export trunk=`) is now refused at the next stamp. No stamped settings entry
  changes and no file of the instance's own is migrated. The edition's three
  files are replaced as in every upgrade. The refresh records `plugin.version`
  2.21.0.
- Record all of this inside the umbrella ADR.
