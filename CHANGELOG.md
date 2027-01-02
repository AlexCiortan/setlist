# Changelog

Plugin releases. The framework edition (`setlist.md`) carries its own version
and its own changelog inside the file; where a plugin release does not move the
edition, it says so.

The plugin version counter restarted at 1.0.0 when the plugin was renamed to
`setlist`. Releases numbered 1.6.0 through 1.8.0 named in the edition's
changelog belong to the pre-rename plugin, so a Setlist version below those
numbers is not a downgrade. The rename to `setlist-sdd` in 2.22.0 restarts
nothing.

## 2.23.0

Edition v1.31, the one-run edition. A stamp, an upgrade or a remove is refused while another is alive in the same directory, finishing a stopped run keeps what you made or changed since, and the secret scan reads more forms of lists and calls.

Upgrading: take it if you run any Setlist release. Run `claude plugin update setlist-sdd@setlist`, restart the session, then run `/setlist-sdd:upgrade` in each repository and in each clone. From a release before 2.22.0 the plugin has its earlier name: the 2.22.0 entry below has the two commands to run first.

- **One run at a time.** A stamp, a grow, a forge add, an upgrade or a remove started while another is alive in the same directory is refused before it writes (`ST-RUN-ALIVE`). The refusal names the command, its process and host, and the age of its note, and says to wait. Before, two at once could stop the first part way or leave a record that did not name every file. A run whose process ended before its first write holds nobody. A stamp or an upgrade that had begun to write is finished by the same command with the same answers and plugin, and until then other commands are refused, as before. A grow of the forge check to the solo profile killed in its last writes can still be refused by that command when its answers name no trunk, so put `trunk=`, with the trunk that `.claude/sdd.json` records, in the answers before you start that grow. Added after the stop, it makes them other answers, and the run is refused (`ST-RUN-STOPPED`). A remove that was stopped is finished by running it again, except where it is refused, as told below. Something can stay behind. A directory it had emptied can stay where no record names it. One killed as it starts can leave a copy of its note, named `.claude/setlist-run.json.new.` and a number, and running it again keeps that file: delete it by hand once no run is at work there. One killed after the last file it was to take and before the record can leave `.claude/stamp-record.json`, and running it again can keep that file: delete it by hand. One stopped after it took out the configuration and the record is refused, and where it was ended by `kill -9` and its note still stands the refusal says what is left to delete. Beside a first stamp that has not written the configuration yet, an upgrade or a remove is refused as no instance. A run on another host or in another container, or from before this Linux machine was restarted, cannot be read, so it counts as alive until its note is ten minutes old; so does a live run whose start time cannot be read, as on a Mac where `ps` cannot run. Where the note is dated ahead of the clock, the refusal says what to do once you know that run was stopped. 2.22.0 and older do not claim the directory before they start, so an old and a new plugin at once can still collide.
- `/setlist-sdd:remove` now says when its record leaves out a file whose bytes show that Setlist delivered it. Each such file is listed as delivered and left, the last line counts them and gives the next step, and the script, `scripts/unstamp.sh`, ends at 5. A file the stamp fills in, such as `CLAUDE.md`, cannot be told from your own by its bytes, and beside them it is listed so. Before, they were listed as not written by the stamp and the script ended at 0.
- While the remove's question waits, a changed `hooks_chain` and a file that came into a directory it was to take are now noticed: the setting stays, and the same command run again finishes.
- Finishing a stopped run no longer replaces, with no backup and no word, a file you made or changed since. Where a stamp, a forge add or an upgrade was stopped and you then made or edited a file it was to write, running the command again could replace that file with no backup and no word. In 2.22.0 this met the forge check's files and `.claude/sdd.json` in a forge add, and a hook of another name in `.githooks/` where Setlist runs another hook layer through its own. A full stamp and a forge add now refuse before they write, name each changed file and say to move it aside; a forge add keeps your other keys and values in `.claude/sdd.json` and sets its own there. Such a hook is kept: it is left and named, or refused by name where it is executable and Setlist is not armed yet. Text you put into the `.gitkeep` of `steering/` or `journal/` is no longer recorded as the stamp's, so a later remove leaves it. A hook of Setlist's own, its library, the trunk audit or the forge check that you changed is refused by name, or replaced with a backup beside it. Two limits stay: a file saved while a run is writing can still be replaced, and a full stamp that finishes sets back the layout and the plugin version of its `.claude/sdd.json`, and `hooks_chain` to the layer it chains. A run that 2.22.0 stopped is not finished by 2.23.0: it is refused (`ST-RUN-STOPPED`). Before you take out what that run wrote and stamp again, see what `git config core.hooksPath` prints. Where it is `.githooks`, set it back to what `git config --local setlist-stamp.hooksPath` prints, or unset it if that prints nothing. Otherwise your project's own hooks stop running with nothing said.
- A full stamp that was stopped after it had pointed git at `.githooks/`, in a project whose own hooks were in git's default hooks directory, no longer loses those hooks when it is run again. In 2.22.0 the run again ended well and dropped `hooks_chain`, so they stopped running with nothing said. Where the hooks a stopped stamp had chained are gone when it is run again, it is refused and names their place.
- **The secret scan reads more forms of lists and calls.** A secret-named key is now refused in these, where it passed: a call with its name in backticks and its value in plain quotes, or with one or two letters before a quote (`r"..."`, `b"..."`); a list with no space before its `=`, with a bracket round the names or square brackets round the values, after `let` or `local`, or on a line with a semicolon. Where such a line could be JavaScript or a list of parameters, it is read only when its last value is a quoted string. By that rule a shape that 2.22.0 refused now passes: a `var` list with no space before its `=` whose last value is a number, `nil`, `true`, a call or a name (`var apiKey,client="...",nil`). Any other form still passes with nothing said, and the limitation now names the common ones. On a line written in a merge commit itself, a list with no keyword before it is read in pairs at the commit only; the push and the forge check read just its last name, with the first value, and nothing of it where a round bracket stands round the names or any bracket round the values.
- `pre-push` reads what git sends it with no other tool. Before, where `cat` was missing or printed nothing, a push that carried a key passed.
- A push whose local side holds a space is now read. After `git push origin 'HEAD^{/a fix}:main'`, or any local side with a space in it, `pre-push` took the wrong word for the pushed branch, so the push was neither scanned nor audited. 2.22.0 and older have this gap. A line break there (`':/a fix<line break>:main'`) had the same effect, because git writes such a push over two lines. The second is now read, and the push is refused by name (`SLH-PUSH-LINE-UNREAD`) when the first does not say what is pushed.
- A push that deletes the trunk still passes. Where `pre-push` said that no pushed ref was the trunk, it now names the trunk the push deletes. With the audit skipped by `SETLIST_SKIP_TRUNK_AUDIT=1`, or beside a ref that is audited, that line is not printed, and only `B1` on the line of rows shows the deletion.
- The test map prints a `?` for a line break in a file name.
- When a section title is ambiguous, or the Part has no sections, `part.sh` now repeats the edition file you named in its next step.
- Part 2 now says what zero data retention means for the planning tier. By the vendor's page, an organization with it may use Opus 5.6 without data retention only once Anthropic confirms that it is eligible and it accepts any required terms. Setting `ANTHROPIC_DEFAULT_OPUS_MODEL` to `claude-opus-5-5` keeps the plan phase and the close reviewer's alias on Opus 5.5.
- The README's Install section names the Claude Code build its first line needs, says how a plugin installed with `--scope project` takes the new name of 2.22.0, and says to install the plugin whole, because most commands do not work when copied on their own.
- The model aliases in Part 2 were read again on 2026-12-31, except `fable`, whose reading is of 2026-12-24. No tier changed its alias.

## 2.22.0

Edition v1.30, the stopped-run edition. The plugin is renamed `setlist-sdd`; the entries below this one keep the old command prefix. A stamp or an upgrade that was stopped is finished by the same command run again, tests get a map at every close, and four things that used to pass are now refused or reported.

Upgrading: take it if you run any Setlist release. Your install carries the old name, and once the marketplace is updated `claude plugin update` no longer finds it. Run `claude plugin marketplace update setlist`, then `claude plugin install setlist-sdd@setlist`, and restart the session. Then run `/setlist-sdd:upgrade` in each repository and in each clone. It edits none of your own files without asking.

Every `/setlist:` command has the same name after the new prefix, `/setlist-sdd:`. Until a repository is upgraded, its hooks still name the old commands in their next steps. In a team, a clone that is upgraded first prints the new prefix to people whose plugin is still the old one: they install the renamed plugin first.

Four things can meet you after the upgrade:

- An approved spec with a second line that begins `Spec-hash:` above its Closing report reads as drifted once and, with attestation on, is refused (`SLH-ATTEST-STALE`). Approve it again with `/setlist-sdd:checkpoint`.
- A `scaffolded` in `.claude/sdd.json` that is neither true nor false is refused at a close, and by the forge check, where no gate is recorded (`SLH-SCAFFOLDED-SHAPE`). The upgrade's report names it. Set it to true or false, without quotes; under the forge check, in a pull request that changes that file alone.
- A secret inside a Python tuple of names, or in a form of Go list that 2.21.0 did not read, is refused where it passed.
- A line of `.claude/stamp-answers.txt` that is not `key=value` with a key the stamp reads is refused by its number, where its answer used to fall to the default.

What changed:

- **The install id is now `setlist-sdd@setlist`,** and every command begins `/setlist-sdd:`. The upgrade reads your `CLAUDE.md`, `AGENTS.md`, `RUNBOOK.md`, `specs/TEMPLATE.md`, `.gitignore`, `CODEOWNERS`, settings and skills, lists each old command name there by file and line, and rewrites them only with your yes. The marketplace, the repository, the file names and the `setlist forge check` keep their names.
- **A stopped stamp, grow, forge add or upgrade is finished by the same command run again.** Use the same answers, plugin and directory. While the note of a stopped run, `.claude/setlist-run.json`, stands, another stamp, another upgrade and `/setlist-sdd:remove` are refused by name.
- **A test map at the close, and two golden rules about tests.** The spec template gives each criterion but Human acceptance a test level, and the Closing report ends in a row for each test that moved and the break it catches. The checkpoint runs `scripts/test-map.sh`, which names what the map misses before the merge and refuses nothing. The upgrade offers the two rules for your `CLAUDE.md`; decline them if you like. Name your tests under `test_files` in `.claude/sdd.json` if the built-in rule does not recognise them.
- **A test audit for a project that already has tests.** `/setlist-sdd:test-audit` reads them, about 100 to a run, and each run writes one spec proposing what stays, merges, is replaced or goes. It changes no test itself. The upgrade offers it, and `/setlist-sdd:validate` reports it until a spec records it, a declined audit included.
- **Validate names the settings file that turns the session hooks off.** Where `"disableAllHooks": true` is in force from a settings file none of the four hooks runs and none can say so. Validate and the upgrade's report now name the file (`ST-SESSION-HOOKS-OFF`).
- **The Stop hook records the model that served the session,** in one line in the git directory, on Claude Code 2.1.345 or later. Validate quotes it.
- **The remove asks only over a plan that lists what it takes.** `/setlist-sdd:remove` checks its plan by count and by name before it asks, and refuses one that differs (`ST-PLAN-MISMATCH`). A file it could not read stays, named, and so does a file or a setting that changes while it waits for your answer, with what that file runs. It takes the Stop hook's record too, except in a linked worktree.
- **The stamp reads an answers file strictly, and a tag never stands for the trunk.** A tag named like the trunk no longer passes the forge check or stands down the merge gate.
- The forge check runs the trunk's own audit where a pull request took it out of a trunk that is recorded as the forge check alone and carries more than that. Where a scaffolded trunk has no push gate, a pull request of `.claude/sdd.json` alone can add one.
- The commit hooks refuse when git gives them nothing back for the top of the repository, the staged list, the staged content or, where a merge or a squash lands, the current branch, where they used to pass.
- **The secret scan reads more ways of writing a secret:** a list or a tuple of names, and a call's value in backticks or after a tab.
- **A refusal names the cause it met,** a missing tool apart from a broken one, and a report that refuses nothing ends in a next step where there is one. Where `awk`, `sed`, `tr` or `grep` cannot be used, the git hooks say that nothing was checked, where they spoke of a spec's close on any commit. Where the scope hook cannot use its settings it says that it cannot check the write, or what it cannot tell, where it said that the check would pass or that it refused a write it lets through.
- **Each refusal code has a one-line meaning.** Appendix D of `setlist-operations.md` says in one line what each code means, where it used to repeat a message once for each Next line the code prints; it is about a seventh of its former size, and so is that part of the copy in your repository. `/setlist-sdd:retrofit --observe` and the comparison `/setlist-sdd:upgrade` prints before it replaces anything now show that line beside each code, where they showed the bare code.
- **A command that reads Part 2 or Part 6 of the protocol now gives the session all of the section it asked for.** On Claude Code 2.1.358 a session is shown 2 KB of any command output over about 30,000 characters, and a path to the rest. Part 6 of the framework document (`setlist.md`) was already longer than that in 2.15.0, and Part 2 has grown past it since then. So a session told to read either received its first 2 KB: `/setlist-sdd:validate`, checking your Claude Code version against the table in Part 2, was shown none of the rows. `part.sh`, the script that prints the document for a session, now prints one section by its title (`--section`), and the skills that read Part 2 or Part 6 ask for the section they use. The upgrade reads the changelog one edition at a time.
- The edition's model table was read again on 2026-12-24 with Claude Code 2.1.358. There `opus` and `sonnet` still served the 5.5 models; the vendor's pages give 5.6 from 2.1.354. On 2026-12-27 both served 5.6 on the same build. Name the full model to be sure of the one you get. Where an instance recorded a 5.5 model at its stamp, Validate may show two names for a phase, the recorded one and the one served now. That is a report, and there is nothing to fix.
- The documentation site moved to setlist.strongdefaults.com, and the contact address moved with it.

The Known-limitations list as it stands in this release: 18 design boundaries, 0 open limitations, 0 upstream conditions, as at 2.21.0. None was added. None could go: each of the 18 still bounds a capability that ships. The page now says first, for each, whether it affects you and what to do.

## 2.21.0

Edition v1.29, the fail-closed edition. A read that fails no longer passes: where git or a text tool fails, prints
nothing where a finished read always prints something, or stops half-way, the hooks, the trunk audit, the forge check
and the scripts that stamp, upgrade and remove refuse by name. An upgrade replaces a file you never changed without a
backup, the remove reads what older releases wrote, and the forge check judges a change to its own rules under the
rules the pull request found.

- **A read that fails does not pass.** Where git, jq, awk or grep fails, prints nothing at status 0 or stops half-way,
  the hooks, the trunk audit and the forge check refuse by name instead of reading nothing to judge. Four git reads
  are not yet held to it: at a commit, the repository top, the staged list and the staged content, and where a merge
  or a squash merge lands, the current branch; an empty answer at status 0 is read there as before, and a repository
  top git does not give, at any status, is taken as the current directory.
- **A stamp or an upgrade that stops says what stopped it,** and leaves a record of what it wrote, so the run again
  and the remove both work. A file is in place whole or not at all. A refusal stands when the read behind it fails: a
  refresh or a grow does not go back to an older plugin, and a stamp does not write over a set it could not read.
- **An upgrade leaves no backup of a file you never changed.** A hook, skill, agent or the forge check's workflow that
  holds exactly the bytes an earlier release delivered, committed and unchanged, is replaced with no `.setlist-backup`
  beside it. A file you changed is always kept, and a second edit is kept beside the first under a numbered name
  (`<file>.2.setlist-backup`) instead of being lost.
- **A second upgrade writes nothing and says so.** Files that already hold this plugin's bytes are not rewritten, and
  the closing line counts what was written. A replaced file keeps its executable bit, and a config with CRLF line ends
  keeps them. An upgrade stopped half-way is safe to run again: the hook library goes first, a file that refuses to be
  replaced is named before the first write, and the copies a killed run left are removed by the next. A read git
  cannot finish stops the upgrade before any write, and the report opens with your uncommitted work, by name, and says
  when the stamp record was deleted.
- **The remove reads what older releases wrote.** On a repository stamped before 2.16.0, which has no stamp record,
  `/setlist:remove` removes a file only where its bytes are exactly those a Setlist release delivered at that path,
  read from a list of released bytes the plugin ships. A file you wrote or changed stays, named, and so does every file
  templated by your answers. A checkout whose line endings git converts is read through that conversion. An upgrade
  and a grow name in the stamp record the bytes they write, so a later remove
  takes them. The remove takes the directories it empties, never the repository top, `specs/` or the git directory,
  and a file that stays under `.githooks/` or `.claude/hooks/` keeps the hook library, the trunk audit and the
  configuration it runs, and a link or a file the remove cannot read keeps all three.
- **A change to the forge check's rules lands alone.** The forge check reads the scan exclusions, the push gate and
  the signers file of the trunk beside the pull request's own. A pull request that adds an exclusion, changes the gate
  or enrols a key is judged by the rules it found, and the change counts from the next one; a commit can pass your
  local hooks and be refused there. A renamed gate is two pull requests: first a command that takes either name, in a
  pull request that changes `.claude/sdd.json` alone, then the rename. The forge check says which gate ran, or that no
  push gate is named.
- **The secret scan reads more shapes:** Slack's refresh token and webhook address, a secret word with an environment
  suffix, a value set by a call whose first argument is a quoted key, a Go list of names, a type with a comma inside
  angle brackets, an array size, an accessor block, a triple quote and a keyed line continued by a backslash.
- **What a push refuses.** A push that deletes a branch the remote holds as a symbolic ref onto its trunk is refused
  (`SLH-TRUNK-ALIAS-DELETE`). With attestation required, work under the role paths is refused while a spec is REVISED
  (`SLH-ATTEST-REVISED`), and at push the Next line names the order that passes, the work first and the revision after
  it. The session start reports a hooks path set by an included file or a worktree config, and names the file.
- **Printed lines a person can read.** The lines of the hooks and the delivery scripts this release reworded fit 160
  columns with ordinary values in them, name no path of this machine, and give a Next step that runs as printed.
  Lines it did not reword, the audit's report lines among them, can be longer.
- **The refusal index has one line for each Next line a code prints,** with the files that print it, the first
  sentence of a message that prints it and that Next line.

Also in this release: a forge add that fails takes out what it wrote, and a grow or a forge refresh that stops leaves
the config and the record as they were, so each can be run again; a grow keeps the gates, the scan exclusions and the
roles of the forge config. The hooks path is read as a directory: `./.githooks`, a link or the absolute path read as
armed in the upgrade, the session start and the remove, and are left as you wrote them. The stamp refuses an answer
line it would have passed over (`Trunk=`, `trunk:`, `export trunk=`, a second trunk line, the same for `profile`), and
asks for the trunk on a feature branch instead of recording that branch. A commit the remote trunk already holds has a
second route out of `SLH-VERSION-DOWN`: an `audit.baseline`. An upgrade no longer records the trunk's tip as where the
audit starts when the history could not be read. The remove keeps what it could not read, ends at 4 and keeps its
record for the next run; its plan names the commands to run in the main worktree from a linked one, names a second
remove and an older stamp refreshed since among the reasons there is no record, names the answers
file and leaves it, and lists only the forge check's own files for a forge add; it refuses a directory whose name
begins with a dash. `--refresh-owns` refuses an `Owns:` line the ownership grammar refuses, and `ST-SPEC-FENCE-OPEN`
reads a fence of any length. `part.sh` answers an id with a line break as no Part. The per-edition upgrade deltas moved
from the operations file to the end of `setlist-changelog.md`. The compatibility table's row H19 now says that `best`
serves the same model as `opus` from Claude Code 2.1.321, and row H31 records that from 2.1.345,
after `/cd`, a project's hooks receive the right `CLAUDE_PROJECT_DIR`, the variable the stamped session hooks are
launched through, and that plan mode is suggested only when the right approach is unclear. `model-probe.sh --best`
reads which model the alias `best` serves, in one session.

Behaviour 2.20.0 shipped and its notes did not name: a path-shaped or dotted value on a secret-named key whose parts
each read as names is refused when the whole reads as a random string; the stamp and the refresh read a key with no
value among the places a git setting comes from, write `.claude/settings.json` after the session hooks, and say NOT
ARMED with the remedy when the config write fails; a foreign hook name carrying a newline is read as one name; a
crashed trunk audit stops the forge check at exit 2; a base whose `attestation` block is absent, off or not whole
leaves the block a pull request adds, switches on or repairs in force for it, as before; the retired-hooks edit keeps a
fork, and the record and the private copy compare ids as strings; a fold of case or of slashes and the read of the
remote's branches are done in the shell, and a text tool that dies while reading the inventory refuses by name; the
delivery library refuses under `ST-`, and the audit and the git hooks under `SLH-`; every script, the git hooks and the
session hooks bound what they print, so a value cannot print a second Next line; the offer to switch the jq requirement
off, which did not clear its refusal, was withdrawn; the close review stays in its block, below the signed range; until
an instance upgrades, its hooks read a spec that quotes the Closing report heading in a fence above its real one as
SPEC DRIFT and, with attestation on, refuse it `SLH-ATTEST-STALE`, the hash script's warning naming
`/setlist:upgrade`; and `"profile"` decides what a stamp writes and a refresh delivers, never what a hook decides.

Upgrading: `/setlist:upgrade` delivers the hook set as one and replaces the edition's three files. A file of an
earlier release you never changed is replaced with no backup; a hook, a skill or an agent you changed is replaced, with your
copy kept beside it, and a workflow you changed is left as it is. With attestation
required, a spec left REVISED now refuses work under the role paths until it returns to ACTIVE. A pull request that
changes the scan exclusions, the push gate or the signers file is judged under the trunk's, so such a change lands in a
pull request of its own. It migrates nothing in your own files.

The Known-limitations list as it stands in this release: 18 design boundaries, 0 open limitations, 0 upstream
conditions, one fewer than at 2.20.0. Retired: the boundary "The staged-content scans read every staged line unless
you scope them.", merged into "Secret and style scanning is best-effort early warning, not a guarantee.", which keeps
its scoping and em-dash sentences and now names the passphrase the scan passes. No bullet was added.

## 2.20.0

Edition v1.28, the tiers edition. A repository can now take less than the whole framework: the solo set for one
person, or the forge check alone with nothing else. Session zero asks in one round, and shows every default before it
takes one. A spec that quotes its own template no longer ends its signed range early. Every script now refuses by
code, with one Next line.

- **A one-person repository gets the solo set.** When session zero hears that no one else builds here, the stamp
  leaves out `.github/CODEOWNERS`, the owner slot nobody can fill and the advice about it, and records
  `"profile": "solo"`; every check decides as before. `/setlist:upgrade grow` takes it to the full set when a team
  arrives. A solo set is stamped by 2.20.0 or newer, and the stamp records its version, so an older plugin refuses
  to refresh it as a move backwards.
- **The forge check alone.** `/setlist:retrofit --forge-only` adds the forge check to a repository that wants nothing
  else: five files, no session layer, no git hook, nothing armed and no spec question. Each pull request gets the
  content scan, `gates.push`, the Mermaid parse and the forge reports, and a pull request cannot set it over a base
  whose `.claude/sdd.json` does not. `/setlist:retrofit` with the solo answer, on a branch of the trunk, grows it to the solo set in one
  step; merge that pull request before any other. `/setlist:upgrade` refreshes the check and its library and delivers the workflow where it is missing, and
  `/setlist:remove` takes the five files out, leaving any you changed, and the check and the library it loads while
  a workflow it leaves still runs them.
- **Session zero in one round.** For one deployable, the first reply carries at most 15 numbered items and a table of
  defaults, each saying where it is recorded and how to change it later; no default is taken before it is shown. The
  reply opens with the plugin's version and the directory it loaded from, so you can see which Setlist answered.
- **The model probe reads the host without a session.** `scripts/model-probe.sh --which` names the Claude Code binary, the route that
  found it and its version, and starts no session. The probe itself runs the binary, the setting sources and the
  plugin tree of the session that calls it, and its first line names the binary and the route.
- **The Driver handle and the licence holder are asked, never guessed.** Both are asked with no value filled in, and
  Setlist never reads or offers git's identity for them. An unattended flip with no handle declared parks, its line
  naming the one edit that ends it.
- **The signed range ends where the spec ends.** The hashed range ends at the first `## Closing report` line outside
  a fenced block, in the hash, the attestation and the ownership reader alike, so a quoted template above your
  `Owns:` lines no longer moves it. A fence never closed hides nothing, and the hash script warns of it
  (`ST-SPEC-FENCE-OPEN`). `spec-hash.sh --append-owns` declares a file and re-signs the spec in one call, printing
  each file it declared and the hash before and after; it refuses a path that names a directory, and a second append
  before the first is committed is told to commit it.
- **The stamp and the refresh check before they write.** Before the first write they ask every directory they write
  into and read `core.hooksPath` and `merge.ff` as git will read them, from the worktree file, an include, a second
  value, the command line and the environment. A link on the way, a file where a directory goes, a directory that
  refuses writes or a value that would override theirs refuses them with nothing written, each cause named. The stamp
  writes the git config last and says ARMED only after both settings read back.
- **What a push refuses.** A role that names no directory (`""`, `.`, `./`, `/`) is refused `SLH-ROLES-SHAPE` at
  commit, at push and by the trunk audit, the message naming the file, the key and the role. A trunk audit that dies
  by a signal or a crash, or ends without the line that counts what it audited, is refused as `SLH-AUDIT-CRASHED` at
  push and at the forge check, never as a history violation. A push through a branch the remote holds as a symbolic
  ref onto its trunk is audited as the trunk. A pushed tip with no `.claude/sdd.json` of its own is scanned and walked
  under the copy of the trunk commit it leaves from.
- **The approval rule is read from the base.** Where the base requires approval with a whole `attestation` block, the
  forge check judges a pull request that changes that block under the base's block (`FC-ATTESTATION-FROM-BASE`); the
  change applies from the next pull request.
- **Every refusal by code.** The stamp, the refresh, the removal, the board, the Part reader, the spec hash and
  attestation and the version readers refuse under `ST-` codes, the model probe under `MP-` and the forge check under
  `FC-`, each with one Next line, all in the refusal index. A path, a branch name, an argument or a forge answer
  reaches your terminal bounded, its control bytes, escape sequences and direction controls removed, so a value can
  no longer print a line of its own choosing.
- **The secret scan reads more shapes.** It reads a value on a secret-named key whole as well as by its parts. It reads
  past a type (`token: string = ...`, Go's `var apiKey string = ...`), a closing bracket (`config["api_key"] = ...`)
  and a `?` or `!` before a colon to find the value, reads a URL whose username carries an at sign to its password,
  knows Slack's app-level token (`xapp-`), refuses a random value with no digit in it again, and ends an unquoted value
  at a carriage return, so a dotted reference in a CRLF file passes.

Also in this release: a commit of many lines with no assignment costs less to scan. `model-probe.sh --claude` with no
value refuses `MP-USAGE`, where it looped; the attestation script's `--key` and `--approver` with no value refuse
`ST-USAGE`, where they exited with nothing printed. A script run from a plugin tree without its hook library refuses
`ST-PLUGIN-TREE-INCOMPLETE` with the reinstall line. The forge check prints its own coded lines beside a hook library
older than itself. The five messages that offered to switch a requirement off name the act first and the switch last,
as the repository owner's decision with its cost. A submodule setting no longer hides a gitlink bump under a role; a
`~user/` hooks path is expanded as git expands it; a commented or fenced STATUS row is not read as the active spec;
`/setlist:board --owns` keeps an empty driver field empty. The refresh report names a role path that names no
directory before the first commit meets the refusal, and the control-character refusal of the stamp's answers includes
U+061C. On Git for Windows the model ids, the system spec and the email reach the stamp record as given, and the
refresh names a tracked case variant of `specs/`, `.claude/` or `.githooks/` with its two-step rename. The
compatibility table gains rows H26 to H30, among them the sandbox's permission flow, the fallback footer and the skill-shell
event, the VS Code fallback note and `REVIEW.md`, and the `Interrupt` event. A skill's injected shell command is named
as a route past the bypass deny, and a turn a person interrupts as one that fires no Stop. Part 7 carries a
`REVIEW.md` snippet for `/code-review`.

Upgrading: `/setlist:upgrade` delivers the hook set as one and replaces the edition's three files. An instance stamped
before 2.20.0 has no `"profile"` key and reads as the full set. An instance whose roles hold `""`, `.`, `./` or `/` is
refused at its first commit after the upgrade until the entry names the real code paths or is removed. A spec approved
before the upgrade that quotes the Closing report heading in a fence, whether or not its real heading follows, reads as
drifted and, with attestation on, is refused until it is re-approved; the refusal's Next line says how. Where
`.claude/sdd.json` declares no `identity.user_email`, the upgrade asks for the Driver handle. Until you upgrade, hooks
stamped before 2.20.0 cut at the first heading, and the hash script warns of the difference (`ST-SPEC-CUT-SKEW`). It
migrates nothing in your own files.

The Known-limitations list as it stands in this release: 19 design boundaries, 0 open limitations, 0 upstream
conditions, one fewer than at 2.19.0. Retired: the boundary that the hashed range ends at the first `## Closing report`
line, fences included. The range now ends at the first such heading outside a fenced block, in the hash, the
attestation and the ownership reader alike, so a quoted template no longer moves it. No bullet was added; the forge
bullet gains the boundary of the forge check alone.

## 2.19.0

Edition v1.27, the stranger edition. 2.19.0 ships 2.18.0's, 2.17.0's and 2.16.0's bytes with it, so read the three
entries below as part of this release. A refusal now says what to do next. The README's first screen says what Setlist
refuses and where, and walks a first day in five steps. The stamp refuses a repository its hooks could not read.

- **The Next line.** Every refusal ends with one line beginning `Next:` that names the one command or edit that clears
  it. That holds for the hooks, the trunk audit, the forge check, the bypass deny, the Stop hook and the model probe.
  Where a message ended in its remedy, the Next line replaces that ending. A report, an OK line or an advisory refuses
  nothing and prints none. The refusal index in Appendix D carries each refusal's Next line beside its code.
- **What it refuses, and where.** The README opens with what Setlist refuses in the session, in the clone and on the
  pull request. A five-step first day follows: the one-command install, observe mode, session zero, the first close
  and the way out. It then lists what a stamp writes into a repository, file by file: 37 files, about 1.2 MB.
- **Session zero says where it stands.** After every round it prints the round, the rounds its mode has left at most,
  and what is decided and open, in ordinary and in deep mode. Measured on 2.19.0 in ordinary mode on a small
  command-line tool, it took three rounds of questions, 45 numbered items and 6 further questions. The model worked
  for 9 minutes 27 seconds.
- **Take it out, with `/setlist:remove`.** A new command: it shows the unstamp script's plan, asks, and hands over
  the one command to run in a terminal outside the session.
- **One shell command installs it:** `claude plugin install setlist --marketplace AlexCiortan/setlist`. Auto-update is
  off for a marketplace that is not Anthropic's, so `claude plugin update setlist@setlist`, then a restart, moves an
  installed Setlist. `/setlist:upgrade` says the same.
- **The stamp refuses a repository its hooks could not read**, before any write. It refuses a directory it writes
  that exists under another spelling on a filesystem that folds case, such as a tracked `Specs/` beside `specs/`. It
  refuses a role that is a case variant of `.claude`, `.githooks`, `specs`, `.git` or a stamped file, and a role that
  holds a file it writes. It records the plugin version only when all six files of the hook set are this plugin's.
  It and the refresh stop before their first write when `.claude/` or the clone's git config refuses writes.
- **The secret scan and the approval check at push.** On a secret-named key the secret scan refuses a value
  starting with `/`, `./` or `~/`, or a dotted value, with a part that reads as a literal. A part reads as a literal
  when a letter meets a digit in it four times or more, or when it is sixteen characters or more and the scan would
  refuse it standing alone as the value of that key. A reference whose parts read as names passes. The approval check at push reads each pushed tip's own
  `.claude/sdd.json`, as the content scans and the trunk audit already did.
- **Claude Code as it runs today.** A `/ship` or `/steward` watch runs its own git commands with the hooks off, and the
  forge check still reads its commits. A project's cloud thread runs no hook of a repository's `.claude/settings.json`.
  Claude Approvals can post an approving review with no person involved. `/setlist:validate` points at Claude Code's
  own `/status` list of hook matchers that never match. The hook cost is measured on a Mac, an x64 PC and an ARM64
  machine. x64 Git for Windows under an ARM machine's emulation is named as a place a refusal can be lost.

Also in this release: the trunk audit stops with SLH-NO-TOOLCHAIN when `tr` fails while it reads the roles, where it
reported the trunk clean. `pre-push`, the forge check and the refresh read an audit that ended without its tally line
as an audit that could not run. The refresh reads a spaced matcher list as the list it names. It reads a stamped hook
entry with `"async": true` or an `if` rule as not wired, and so is every hook when `.claude/settings.local.json` sets
`"disableAllHooks": true`. After a failed configuration write, its remedy names every field it carried.
`/setlist:new` and `/setlist:retrofit` ask which handle a spec's `Driver:` line carries. The stamped `/scaffold`
records `core.hooksPath` and `merge.ff` before it arms them, so `/setlist:remove` can put them back. The comments of
the shipped hooks and scripts say what the code does, and three scripts' `--help` text drops its history. The
tested-platforms limitation says what is read on Windows: a smoke of the regions where Windows differs at every push,
and the full suite on an x64 PC from time to time. The test runner prints a heartbeat while shards run, and each
failure again above its totals. The compatibility table gains row H25, the plan-mode subagent model fixes of 2.1.325
and 2.1.330; the floor stays 2.1.314.

Upgrading: `/setlist:upgrade` delivers the hook set and replaces the edition's three files, so the project's own copy
carries the Next lines in Appendix D. Every git hook and session hook differs from 2.18.0 in its comments and its
printed refusals, and is replaced with a backup, as every refresh does. It migrates nothing in your own files.

The Known-limitations list as it stands in this release: 20 design boundaries, 0 open limitations, 0 upstream
conditions, one fewer than at 2.15.0. "The scope hook's warning reaches the agent, and the agent may proceed anyway:
advisories persuade, hooks refuse." merged into "The session layer persuades; its one deny is a nudge a crafted command
passes.", since both say that the session layer advises and the git hooks refuse. No bullet was added.

## 2.18.0

Ships with 2.19.0. 2.18.0 was never published alone; its entry stands as written, and 2.19.0 carries its bytes.

Edition v1.26, the first-day edition. 2.18.0 ships 2.17.0's and 2.16.0's bytes with it, so read both entries below
as part of this release. The public repository now carries the plugin in `plugin/`, with the test suite and its
workflow beside it, and the marketplace entry names the folder; an existing install follows with the ordinary plugin
update. Every code a refusal prints can now be looked up, a push audits only what the clone has not read before, and
the first day says what comes next at each step.

- **The refusal index.** Every code the hooks, the trunk audit, the forge check, the session hooks and the scripts
  print (133 today) is listed with its message's first sentence in Appendix D of `setlist-operations.md`. The
  appendix is in the project's own copy of the edition from v1.26 and in the plugin. It is generated from the shell that ships, and the
  last line Setlist prints on a refused commit, merge or push names it.
- **The audit record.** A push of the trunk judges only the commits this clone has not read before. On a generated
  trunk of 125 merges the push took 65 s on a Mac and takes 0.4 s; on 2,000 commits it took 89 minutes and takes
  under half a second. The first push in a fresh clone, or after anything in the record's key changes, reads the
  whole frame once (about 29 s and 7 minutes on those trunks), and a walk the host stops keeps what it read.
- **The first day.** Observe mode ends by naming the command that adopts and the refusal index. Session zero reads
  what has changed since the edition was written before it asks, and shows the diagram command, the attestation and
  the em-dash scan as register lines with their defaults. The first close names the form "A refusal I did not expect".

Also in this release: the audit reads a page's spec number cells as text on every awk, so an unpadded cell such as
`05` no longer reads as the same spec as `5`. A URL whose part after the colon is a port and a path
(`http://localhost:5173/@vite/client`) is no longer refused as a URL carrying a password; a password before the `@`
still is, except one that starts with digits and then a `/`, which reads as a port and a path and passes.
A secret added to a `-diff` or `binary` text file in the commit that renames or copies it is refused at
commit and at push, as it is in place. The trunk audit's merge-edit report reads attributes from the merge's first parent alone from git 2.43, so
an untracked or local attribute file no longer changes which files it names. A refusal that lists names prints a name
carrying a newline or a blank as one name. SLH-ATTEST-DEFERRED names the spec by its number alone, observe mode prints
a commit subject carrying a byte that is not UTF-8 whole, and SLH-DIAGRAM-CLAIM's remedy names the field's grammar.
The upgrade's drift report reads a model alias only where the binding names it as one, and the checkpoint command's
row says it commits with a secret scan and an optional style check.

Upgrading: `/setlist:upgrade` delivers the hook set with the refusal line and the audit record, and replaces the
edition's three files, so the project's own copy carries Appendix D. The first push after the upgrade reads the whole
frame once. It migrates nothing in your own files.

The Known-limitations list as it stands in this release: 21 design boundaries, 0 open limitations, 0 upstream
conditions, as at 2.15.0. None could go: each of the 21 still bounds a capability that ships, and 2.18.0 added two
sentences inside the trunk audit frame's bullet (the audit record's custody, and the merge-edit report's attributes)
and no bullet.

## 2.17.0

Ships with 2.18.0. 2.17.0 was never published alone; its entry stands as written, and 2.18.0 carries its bytes.

Edition v1.25, the hardening edition. 2.17.0 ships 2.16.0's bytes with it, so read the 2.16.0 entry
below as part of this release. Where 2.16.0 closed five routes, 2.17.0 makes each check read its input
one way. Every hook takes a file name whole, and every line a hook prints bounds what it quotes. Every
push decision is one numbered row, and the stamp and the upgrade deliver the hook set as one. The secret scan
reads the key shapes providers publish, and the em-dash scan becomes a switch.

- **The secret scan reads key shapes.** It refuses the key shapes the common providers publish (AWS,
  GitHub, Stripe, Slack and Google keys, PEM private keys, JWTs), a connection string carrying a literal
  password, and a high-entropy literal assigned to a secret-named key. A reference to a secret, such as
  `process.env.TOKEN` or a vault lookup, is never refused. The refusal names the class, never the value.
- **The em-dash scan is a switch.** `scans.emdash` in `.claude/sdd.json` turns it on. A new instance has
  it off unless you answer yes at the stamp, and an instance upgraded from an earlier release keeps it on
  through a key the upgrade writes. A value other than `true` or `false` is refused as
  `SLH-SCAN-SWITCH-SHAPE`. The stamped golden rule 1 follows the switch.
- **The bypass deny reads PowerShell.** Its entry matches `Bash|PowerShell`. The deny also reads the
  PowerShell tool's commands with the same bash lexer, so a PowerShell spelling it does not know (an
  `$env:` assignment, a backtick escape, `Start-Process` with an argument list, a string PowerShell runs
  as code) passes it. On an instance stamped before 2.17.0, `/setlist:upgrade` reports the entry as not
  wired until its matcher is edited, and offers the edit.
- **The trunk table names every push decision.** `scripts/trunk-table.md` holds every decision
  `pre-push` and the trunk audit take about a push as numbered rows. A row says which refs are the trunk,
  from which floor, under whose configuration and with which report. `pre-push` prints one line per push naming the
  rows it took, and the audit's `since:` line names its row. With it, the push-time scans read each
  pushed tip's own exclusion set, and the skip names the file that supplied the glob. The claim checks
  are dated by the fork point as well as the tip. `git push origin main:staging` is audited as the trunk,
  while a release cut the remote's trunk already holds is not. A push that creates the trunk ref with a
  frame reached sideways reports how many commits below it the audit did not read (`SLH-BASELINE-UNWALKED`, a report).
- **The stamp records the trunk you merge onto.** It takes a `trunk=` answer, refuses one that names no
  local branch before it writes anything, and its summary says where the trunk came from.
  `/setlist:new` and `/setlist:retrofit` ask for it in the order `/setlist:upgrade` uses.
- **The hook set is delivered as one.** The three git hooks, their library, the trunk audit and the
  forge check are delivered together or not at all, by the stamp and the upgrade alike. A linked worktree
  and an instance below the worktree's top receive the set, and only the main worktree arms `core.hooksPath`
  and `merge.ff`. The version is recorded only when all six are this plugin's bytes; otherwise
  `SLH-VERSION-UNRECORDED` names the files and the instance keeps its version. A `.githooks/` holding a
  hook under one of these names that is not Setlist's gets none of the six, named.
- **Every name is read whole.** A file name git quotes, or one carrying a newline, is read as the name it
  is by every check. A diagram file so named is checked at the close, and the trunk audit reads a spec
  file or a diagram so named. The CODEOWNERS lookup keeps a backslash, the upgrade's role report counts
  such a file, and the board lists such a spec.
- **Every printed value is bounded.** Every refusal and report line bounds each value it quotes by its
  kind, so a name carrying a control character or a bidi override never reaches the terminal raw. The
  audit's header quotes an instance path carrying a space, and an ordinary header is unchanged.
- **The stamp refuses a role it cannot own.** A role path that is a variable, git's pathspec magic, or a
  directory the stamp or git owns is refused by name.

Also in this release: `refresh-instance.sh --delta` reads a frame at the tip as information on the
stamped side as well as the candidate's. The trunk audit refuses an exported `SLH_LIB_INTERFACE` standing
in for a library that declares none. The forge workflow reads back the installed parser's versions
against its pins. The merge-time stamp report words an unreadable or equal stamp as what it is, and the
audit's `SLH-AUDIT-LIBRARY` remedy names the worktree it is read in. The edition gains one dated table
for every Claude Code build and model reading it relies on (Part 2). Golden rule 10 says which stops are
deliberate and names the steps that ask first, and the README opens with where the process is enforced.

Upgrading: `/setlist:upgrade` delivers the hook set, the trunk audit and the forge check as one, writes
`scans.emdash: true` where your instance had the em-dash scan, and offers the stamped `CLAUDE.md`'s
changed rules and the PowerShell matcher for you to take or decline. It migrates nothing in your own
files.

The Known-limitations list as it stands in this release: 21 design boundaries, 0 open limitations, 0
upstream conditions, as at 2.15.0. None could go: 2.17.0 narrowed the session layer's bullet, the two
scanning bullets, the checkout bullet and the deliberate-evasion routes, and each of the 21 still bounds a
capability that ships.

## 2.16.0

Ships with 2.17.0. 2.16.0 was never published alone; its entry stands as written, and 2.17.0 carries its bytes.

Edition v1.24, the audit edition. In 2.15.0 five shapes of work reached the trunk without the
trunk audit or the git hooks reading what they carried. In 2.16.0 each is refused or read, the audit
reads its rules from the hook library instead of a copy, and a script takes Setlist out of a
repository again. The audit, `scripts/trunk-audit.sh`, now refuses the frame at the tip and a stamp written down.
The hooks' library, `templates/git-hooks/setlist-hook-lib.sh`, now refuses a control character in a name.
The new script is `scripts/unstamp.sh`.

- **The unstamp script.** `scripts/unstamp.sh` takes Setlist out of an instance: it prints what it
  would remove and asks for `yes` (`--dry-run` stops after the plan), removes each file the stamp
  wrote that is unchanged since the stamp, names and leaves every file you changed, every
  `.setlist-backup`, `specs/` and the status record, and restores `core.hooksPath` and `merge.ff`
  where the stamp recorded them in that clone. The stamp now records what it wrote in
  `.claude/stamp-record.json` and the two settings' earlier values in the clone's config. An
  instance stamped before 2.16.0, or upgraded to it, has no record: there unstamp removes only the
  files equal to the bytes the plugin ships, leaves every templated file, and says it cannot know
  the two settings' earlier values.
- **The trunk audit reads what 2.15.0 let past.** Five fixes a 2.15.0 instance's upgrade closes:
  - A branch forked before the baseline, with the trunk merged into it and pushed as the trunk,
    framed the audit at the pushed tip, so its own commits were never read. The push now walks
    from where the pushed tip meets the remote's trunk, and a run with no remote tip to read
    refuses that frame as `SLH-BASELINE-AT-TIP`. One shape stays open. Give such a branch one more
    commit above the merge and push it first to a remote without the trunk: it is framed at the
    merge. Known limitations names it under deliberate evasion.
  - A stamp written down by hand stepped outside the rules dated to a later plugin version. The
    audit refuses a trunk commit whose `plugin.version` is lower than any of its parents', or
    spelled as anything but two or three plain numbers, as `SLH-VERSION-DOWN`, `pre-merge-commit` reports it when the merge is made, and the forge check
    reports a pull request that touches `.claude/sdd.json`.
  - A file name git quotes, such as one with a space or a non-ASCII character, slipped past the
    hooks' merge-time and ownership checks, and past the approval check at push. The hooks now
    read those names whole, as the audit does.
  - A file name carrying a control character, such as a newline or a tab, read as two names and
    could match a declaration it is not. It is refused by name as `SLH-PATH-CONTROL-CHAR`, at every
    commit that stages it and at the audit's file-by-file check; a commit that deletes one is
    allowed.
  - A push was audited under the working tree's configuration, uncommitted edits included. The
    audit now reads each pushed tip's own `.claude/sdd.json` from every checkout, and its report
    header names it on the `config:` line.
  - A push that deleted `.claude/sdd.json` from the trunk left the hooks and the audit silent for it
    and every push after it. `templates/git-hooks/pre-push` now refuses it as `SLH-CONFIG-REMOVED`
    where the remote's tip of that branch carries the file, and as `SLH-CONFIG-UNREAD` where this
    clone does not hold that tip, `--force` included, until the branch is fetched;
    `scripts/unstamp.sh` is the way out. The refusal applies to a push whose tips carry no
    `.claude/sdd.json`; beside a pushed tip that carries the file, a trunk tip carrying none is
    reported unaudited by name (`SLH-REF-NOT-AUDITED`; Known limitations, the checkout switch).

  The audit also matches the trunk by its declared name on the remote and reads the remote's HEAD
  live at the push, never from a stale cache. It now reads its rules from the hook library it was
  delivered beside and carries no copy of them. Three verdicts move with that library beyond the
  items above: the owned-file overlap check reads a closed spec whose file has a non-ASCII slug, and
  a file whose name reads like a commit (`@zzz`), so such an overlap is refused where it passed or
  could not be read; a diagram path with a non-ASCII character is read as the path it is, so a
  declared one passes and an undeclared one is refused; and an octopus merge carrying no spec is
  counted once, not once per parent. It moves no verdict this entry does not name. An audit
  delivered without that library, or beside one written for another audit, refuses as
  `SLH-AUDIT-LIBRARY` at exit 2 and audits nothing.
- **Teams and diagrams in their own document.** The public README is rewritten short, around one
  code block and one diagram, with the Known limitations as titles linking their full text. The
  team and diagram material moved to `TEAMS-AND-DIAGRAMS.md`. The skills and agents carry no
  provenance tags, and each skill states its own happy path. The close reviewer reads the spec
  branch's diff from a file and runs no command; its tools are Read, Grep and Glob. A diagram node
  outside the repository, such as the `../app` session zero draws for a sibling repository, no
  longer refuses the close as a git read that failed, which it did since 2.12.0: it is reported as
  not verified beside `SLH-DIAGRAM-NODE-SKIPPED`, at the close and at the push, and a git that fails
  on a path inside the repository still refuses.

`/setlist:validate` on a partner platform (Claude Platform on AWS or a cloud-provider platform)
names the provider and prints the model id each probed tier was served. There an alias can change
what it serves between two runs of one CLI version. The hook suite counts a case it skips by
name as a skip, and its totals line reads passed, failed, skipped and total.

Upgrading: `/setlist:upgrade` delivers the changed hook library, `pre-merge-commit`, `pre-push`, the
trunk audit with the library it reads, the forge check, the three agents and the verify skill. It
offers the stamped `CLAUDE.md`'s changed rule for you to take or decline, and migrates nothing in
your own files. Its verdict delta may name the
new frame refusal on a history merged in the shape above; read it before it applies anything.

The Known-limitations list as it stands in this release: 21 design boundaries, 0 open
limitations, 0 upstream conditions. It held 21 at 2.15.0, and nothing entered or left. The five
fixes close defects inside existing boundaries. The frame bullet's paragraph on the tip says what it
refuses. It names the one route it leaves, under deliberate evasion. Unstamp bounds nothing a bullet does not already, and the Monitor route in the session
layer's bullet is a boundary of that bullet. No capability of this release makes a whole title
false.

## 2.15.0

Edition v1.23, the claims edition. A team's claims were visible from the trunk in 2.14.0, and
nothing refused them. In 2.15.0 the two claims that collide are refused at push, and the status
record carries who holds each spec. The hook that now refuses both is `templates/git-hooks/pre-push`,
through `templates/git-hooks/setlist-hook-lib.sh`, and the checkpoint writes the driver
(`skills/checkpoint/SKILL.md`).

- **A spec branch pushed before its flip is refused.** `pre-push` refuses a pushed
  `spec/NNNN-<slug>` whose spec the trunk does not carry at ACTIVE, as `SLH-CLAIM-NOT-ON-TRUNK`, and
  says to land the flip on the trunk first. The checkpoint's push of the flip and its empty branch
  together passes. A remote trunk your clone has not fetched refuses as `SLH-CLAIM-UNREADABLE`:
  fetch, then push again. An instance without a status record is not asked, and neither is one
  under `forge` custody, whose pull-request branch is pushed before its flip lands.
- **A spec number the remote already holds is refused.** `pre-push` refuses a pushed spec file
  whose number the remote's trunk or one of its `spec/` branches carries under another slug, and a
  pushed `spec/NNNN-<slug>` whose number the trunk's spec file carries under another slug, as
  `SLH-CLAIM-NUMBER-TAKEN`, and says to renumber from `board.sh --next`. Two cuts made apart still
  collide in the clones that made them, and the second push is where it stops.
- **The driver key.** The status record carries the spec's driver beside the header's `Driver:`
  line, written by the checkpoint at the ACTIVE flip. The board reads it first, and
  `/setlist:validate` tells you when the key and the line name different people. No gate reads it.
- **The upgrade to 2.15.0.** `/setlist:upgrade` delivers the changed hook library, `pre-commit`,
  `pre-push`, the trunk audit and the re-grounding hook, and migrates nothing in your own files.
  Both refusals are dated by the plugin version a commit stamps, so a branch cut before the
  upgrade is not asked, and every push after it is.

What you stop meeting: in a linked worktree on Git for Windows, the re-grounding hook calling the
last fetch "of unknown age" when it was minutes old. It no longer does (`templates/hooks/regrounding-hook.sh`).

The Known-limitations list as it stands in this release: 21 design boundaries, 0 open
limitations, 0 upstream conditions. It held 21 at 2.14.0, and nothing entered or left. The two
refusals bound nothing new: each narrows what [the declarations bullet](LIMITATIONS.md#declarations-claim)
allows, and its paragraph on parallel specs now says what is refused at push. No capability of this
release retires a whole boundary.

The status record's new key has one cost, stated in the edition's Part 3: the hooks from before
this release refuse a record that carries it. So a branch cut before the upgrade and not yet merged
with the trunk refuses a commit of such a record until it takes the upgrade. A record without the
key reads as before.

## 2.14.0

Edition v1.22, the session-zero edition. Session zero says what it is before it asks anything.
It no longer opens on a question (`skills/new/SKILL.md`, `skills/retrofit/SKILL.md`).

- **The session contract.** The first message of `/setlist:new` and `/setlist:retrofit` says what
  the session is, right after the model line. It names what the agent decides only with your
  approval and what it never decides for you: boundaries, data ownership, the repository split
  and anything with a cost. You can ask it anything at the level you work at.
- **The sizing question.** Session zero's second question, after what has changed, sizes the
  system: one deployable, several with their own pipelines, or an existing estate; who else builds
  here; and what already exists. The answers choose how deep the session goes and are written into
  `product.md` as its sizing line. The retrofit proposes the answer from what its inventory read.
- **The depth modes.** The sizing picks one of three: ordinary for one deployable, the round as
  before; deep for several, which adds one round per topic, each ending with what was decided and
  what stays open; and estate, deep plus a read of the sibling repositories. A deep round ends when
  its decisions are written or you say enough, never when the session runs out of defaults. Deep
  is never forced on one deployable; you can ask for it.
- **The deep rounds.** In deep and estate mode session zero asks six rounds, one topic each:
  boundaries and ownership, contracts between components, data, pipelines and deployment, failure
  modes and the riskiest integration, and observability, last. Every crossing gets a named contract
  or an open question. The answers go into the steering documents the stamp already writes
  (`structure.md`, `state.md`, `tech.md` and `RUNBOOK.md`), and the spike is scoped from the riskiest
  integration. The spec template gains an optional `Contracts touched:` line, which no hook reads.
- **The estate inventory.** `/setlist:retrofit` first asks whether the repository is the whole
  system or one of several. For several, it reads each sibling you name, by path or URL and
  read-only: its layout, languages, pipeline files and the crossings it can see. For an estate it
  writes a System section in `structure.md` from what it found, and every missing piece becomes an
  open question. Each role path is shown with its file count and confirmed by you, path by path;
  several code directories, or none, are asked about, never guessed.
- **The system spec.** A system of several repositories gets one system spec: `system.md` in a
  system repository (or the API's), with `contracts/` and the system's decisions beside it. Each
  repository's first spec cites it in an optional `Cites:` header line, and a change that crosses
  repositories is one system spec plus one spec in each repository, each citing its id.
  `/setlist:validate` reads the citation; no hook refuses on it. A system of one repository keeps
  its System section in `structure.md`.
- **The bootstrap plan.** `system.md` lists the repositories to stamp, in order, each with its
  directory, role paths and gate command. Session zero and the retrofit walk it one step at a time:
  each repository is stamped with the system spec's path recorded as `system_spec` in
  `.claude/sdd.json`, gets its own documents and a first spec that cites the system spec, and gets
  one progress line; the walk stops at the first failure. The refresh keeps the key, and
  `/setlist:validate` reports a system spec that is missing or unreadable, or that spec 0001 does
  not cite.
- **The readers read the register.** The spec reader also reads the Assumptions sections of the
  steering documents a spec names, and lists every assumption the spec depends on that you have
  not approved. The close review takes the register as a fifth input, and a criterion that rests on
  an assumption you left for later is a MAJOR finding (`templates/claude/agents/spec-reader.md`,
  `templates/claude/agents/close-reviewer.md`).
- **The assumption register.** Every decision your idea leaves open is a question or a written
  default: an id, the decision, the default taken, why, and the question that would change it.
  You answer each line: keep, change, or ask me later. The lines land in an Assumptions section
  of `product.md` and `tech.md`, and the ones you left for later in spec 0001's open questions.
- **Decisions first.** When the session cannot name the deployables, the users and the core data
  from what you told it, it derives the decisions your idea leaves open and asks them in order of
  consequence, three at a time, before it proposes anything.
- **The repository split.** Session zero asks which deployables your system has and, for each, its
  pipeline, its release cadence and its team. It proposes one repository per deployable that needs
  its own of any of the three, and one repository where they share all three, names the trade, and
  records the choice with its reason in `product.md`. Each repository is its own instance, and
  no gate reads across them: [the boundary](LIMITATIONS.md#one-repository).
- **The team round.** For a team, session zero and the retrofit ask who else builds and how many
  at once, how the trunk is protected, who approves a spec, who may flip it ACTIVE, and what
  happens to a claim nobody touches for some days. The answers go into a Team section of
  `product.md`, and the last one into an optional `stale_days` key in `.claude/sdd.json`.
- **The visibility block.** After every lifecycle flip `/setlist:checkpoint` prints four lines:
  what reached the trunk, what was pushed, who can see it now, and what is still only local. It
  reports; the checkpoint still pushes only when you ask.
- **The trunk claim.** `/setlist:checkpoint` makes the opening ACTIVE flip a commit on the trunk
  and pushes it, after you approve the push, before it cuts `spec/NNNN-<slug>`, in every instance
  and not only under `forge` custody. It refuses, in words, to open a branch whose spec the trunk
  does not carry at ACTIVE, so a claim never lives only on a local branch.
- **The Driver line.** A spec's header gains `Driver: <handle>`, written by the ACTIVE flip from
  `identity.user_email` in `.claude/sdd.json`, or git's `user.email`, inside the hashed range, so an
  attestation signs it. `/setlist:validate` reports it beside the spec's hash.
- **The spec board.** `/setlist:board`, and `/setlist:validate --board`, read the trunk and the
  remote from any clone, with no server (`scripts/board.sh`, `skills/board/SKILL.md`). They print
  every spec by state with its driver, its `Owns:` set, its branch and its last commit's age, and
  name each collision they can see: one number claimed twice, two ACTIVE specs declaring one file,
  a branch whose spec is not on the trunk, an ACTIVE spec with no branch, a BUILT spec waiting to
  merge. The board refuses nothing and cannot see a claim nobody pushed.
- **The next number.** A new spec takes the highest number on the trunk and among the remote's
  spec branches, plus one (`scripts/board.sh --next`), so a number a teammate pushed is not
  handed out again. When two cuts still collide, the first trunk landing keeps the number and the
  other renumbers before it merges.
- **The claim pushed.** The opening flip pushes the trunk and the empty `spec/NNNN-<slug>` branch in
  one atomic push, after you approve it, so `git branch -r` shows the claim in every clone that
  fetches. At each session start the re-grounding hook names the remote's other spec branches from
  the last fetch, with its age or that the age is unknown (`templates/hooks/regrounding-hook.sh`). It
  makes no network call.
- **The overlap report.** At each `Owns:` line the checkpoint appends, it names every other ACTIVE
  spec on the trunk, and every spec on a remote spec branch, that declares the same file, with its
  driver and the close's remedy, before the build writes the file. `/setlist:validate`'s double
  declaration item reaches the remote's spec branches too. Both report; the close still refuses the
  second of two overlapping closes.
- **The push race.** When two people flip one spec, git refuses the second push (or the stamped
  pre-push refuses it first, for a trunk this clone never fetched), and the checkpoint fetches,
  reads the trunk again and says who holds the spec instead of leaving a git error to read; it
  never retries or resets on its own. Under `forge` custody the second pull request shows the
  first's Driver line.
- **Stale claims.** The board shows an ACTIVE spec whose branch has had no commit for `stale_days`
  (`.claude/sdd.json`, seven by default) as stale, with its driver, and prints a count of ACTIVE
  specs per driver, which is reported and never enforced.
- **The design canvas.** The design surface for UI work is Claude Code's `/design`: a design intake
  drafts the screens as artboards on a canvas, and you pick one per screen. The locked redline, the
  picked artboards' exports and every decision a comment thread records are committed under
  `docs/design/` before the spec that builds to it goes ACTIVE, and design QA reads the committed
  redline (`skills/design-surface/SKILL.md`). The `docs/design/INDEX.md` stub names the export step.
  Without `/design`, a mock made another way is committed by the same rule.

- **Replace refs are ignored.** A local `git replace` made git read another commit in place of the
  one a push sends, so the git hooks and the trunk audit could be shown a compliant commit while
  the remote received an unspecced one. The hook library and the audit now read history with
  replace refs ignored, and judge the commit the remote receives.
- **A failed read of HEAD is refused.** When git cannot say which branch HEAD is on, the commit and
  merge hooks refuse by name (`SLH-AUDIT-GIT-FAILED`) where they used to read it as "not on the
  trunk" and let a merge pass ungated. A detached HEAD still reads as not on the trunk.
- **The example environment file is readable.** The stamped deny list's Bash rules name the same
  secret files as its Read rules, so a session can read `.env.example` with `cat` as well as with
  the Read tool. An existing instance keeps its own permissions; `/setlist:upgrade` offers the edit.
- **The hash refresh is reported.** With attestation off, the `Owns:` lines the checkpoint appends
  during a build change the spec's `Spec-hash:`. The checkpoint now refreshes it with
  `spec-hash.sh --refresh-owns`, which prints each appended file and the hash before and after, and
  refuses, writing nothing, when anything else in the spec moved since its last commit.
- **The first push to an empty remote.** An empty remote has no trunk yet, so `pre-push` used to
  audit every branch pushed to it as if it were the trunk, and refused a spec branch pushed first
  or beside the trunk. It now audits the trunk your instance declares and names every other pushed
  branch it did not audit (`SLH-REF-NOT-AUDITED`), with the two ways through: push the trunk first,
  and require the forge check on the trunk.

- **Delegated work never runs as a fork.** The checkpoint, gate and validate commands hand their
  mechanical half to a subagent on the delegated tier through the Agent tool with `model: haiku`,
  and never as a fork, which runs on your session's model. The journal line's model field shows
  which model ran it (`skills/checkpoint/SKILL.md`, `skills/gate/SKILL.md`,
  `skills/validate/SKILL.md`).
- **The model table, per provider.** The edition's model table is re-read at the current Claude
  Code: `haiku` is Haiku 4.5 on Claude Platform on AWS and on the cloud-provider platforms, `fable`
  and `best` retry once on the previous Fable model where the newest is unavailable, and a
  partner-operated platform's own retirement date applies where `sonnet` is Sonnet 4.5.
  `/setlist:validate` names the Haiku generation that served its own run when it is not Haiku 5.
- **Long commands stay whole through compaction.** `/setlist:checkpoint`, `/setlist:upgrade` and
  `/setlist:validate` keep what every run needs in their `SKILL.md`, each under 20,000 bytes, and
  read the rarely needed sections (releases, chores, the diagram half, the older upgrade deltas, the
  long checks, the gotchas) from `references/` files beside it, so a long session that compacts
  keeps the steps the close and the flip depend on (`skills/checkpoint/references/`,
  `skills/upgrade/references/`, `skills/validate/references/`).
- **The upgrade to 2.14.0.** `/setlist:upgrade` names every edit an instance receives: the changed
  hooks, the re-grounding hook and two agents through the refresh, the new header lines and keys
  read only where present, one offered edit to `.claude/settings.json`, and, for a UI project, the
  design record under `docs/design/`.

One design boundary leaves with the capability that retires it: "A first push to a brand-new EMPTY
remote audits every pushed branch as a trunk candidate." One enters, as the bound of the repository
split: [one repository is one instance](LIMITATIONS.md#one-repository). The Known-limitations list
as it stands in this release: 21 design boundaries, 0 open limitations, 0 upstream conditions.

## 2.13.0

Edition v1.21, the delegation edition. Part 2 binds each tier by its alias and never by a
version. Mechanical work goes to a cheaper tier, and the close review never does. A fresh reader
goes through each approved spec before the build. The bypass deny blocks a command when it fails
to run. The commit-time hooks refuse by name when a git call they depend on fails. The edition is
three files.

- **The model rule.** Part 2's table names the alias and the tier. What an alias served, with the
  model id, the CLI version and the date, is a dated reading beside it, re-read on Claude Code
  2.1.299. "Opus 5", "Sonnet 5" and "Haiku 5" name the latest version of that tier.
- **The delegated tier.** A fourth row binds `haiku` for bounded mechanical work: a checkpoint's
  survey and gate runs, a gate's leg checks, the health check, QA Pass 1 (`qa-verifier`, now on
  `haiku`) and the `verify` run. Planning, the close review and every decision that closes a spec
  stay on the stronger tiers. A delegating skill writes one journal line per phase: the model, the
  tokens, and the cost where Claude Code reports one.
- **The effort line.** The close-review block can record the effort level the review ran at, one
  line per round, and the stamped agents name their default level.
- **The spec reader.** At approval a read-only agent reads the spec as its Builder will and lists
  the questions it would still ask, each tied to a line. It is advice, and no gate reads it.
- **The bypass deny blocks when it fails to run.** From Claude Code 2.1.295 a bypass deny that
  times out or cannot start blocks the command; an older Claude Code ignores the setting and runs
  the hook as before. `/setlist:validate` reports a CLI below that version.
- **The commit layer refuses a failed git call.** A commit-time hook that cannot read the index, a
  tree or a merged branch refuses as `SLH-AUDIT-GIT-FAILED` and never reads the failure as an
  empty answer.
- **The edition's three files.** `setlist.md` holds Parts 1 to 6, `setlist-operations.md` Parts 7
  to 10 and the appendices, and `setlist-changelog.md` the Changelog. Without the plugin, read them
  in that order.
- **The forge check reads no credential.** The stamped workflow asks the forge for the trunk's
  protection and hands the answers to the check, which makes no network call of its own.

The package carries no image but its icon; the README shows the demo from the repository.

The Known-limitations list as it stands in this release: 21 design boundaries, 0 open
limitations, 0 upstream conditions. It held 25 at 2.12.0, and nothing was added. Three titles
left by a merge. The four bullets on how the session layer's one deny can be passed became one,
[the session layer's bullet](LIMITATIONS.md#hard-deny-expansion). Since 2.11.0 that layer refuses
nothing but that deny, so the four described a guarantee it no longer claims. Every claim they
made stays in the merged bullet, under its old title. The upstream condition "A timed-out hook is
a skipped gate." left too. The bypass deny now blocks a command when it times out or cannot start
(Claude Code 2.1.295 and later). What still skips is in the same bullet.

An upgraded instance receives the new agents, the changed hook library, the `verify` skill and the
audit through the refresh's report of changed bytes, each differing copy kept beside it as
`.setlist-backup`. The refresh prints the one edit that makes the bypass deny block on failure,
and `/setlist:upgrade` offers it, with the new golden rule, for you to take or decline. A forge
check workflow from before this release is reported stale with the one command that replaces it
with the template's: the check reads the forge's answers from the file the new workflow writes,
so until it is replaced the check asks the forge nothing and refuses under forge custody. No rule is
dated by 2.13.0, so your history is judged as before.

## 2.12.0

Edition v1.20, the plain-English edition. The trunk audit now names every verdict by a code
and refuses by name when a git call it depends on fails, so an audit that read nothing never
passes as clean. Every instance gains a `verify` skill that Claude Code runs before a commit.
The stamp records which model served each phase of `opusplan`, and the edition's Part 2 names
both ways a turn can be served by another model. The public text was rewritten for plain
English; a publish-time check holds it there. The Known-limitations list as it stands in this
release: 24 design boundaries, 0 open limitations, 1 upstream condition. Nothing was added to
it and nothing left it, because this release's capabilities are codes, a skill and prose, and
none of them closes a boundary the list names.

- **The audit's codes.** Every verdict the trunk audit prints carries a code a CI reader can
  match, six of them new and three shared with the git hooks, and the sentence after each code
  is unchanged. A configuration the audit cannot read, such as a `.claude/sdd.json` that does
  not parse or a trunk that does not resolve, stops it at exit 2 with a message naming the
  setting. A git call whose answer decides a verdict is read for its exit status, and a
  failure refuses as `SLH-AUDIT-GIT-FAILED`, naming the command and saying the audit audited
  nothing. A pushed octopus merge is refused with its remedy named: a recorded decision to
  start the audit after it.
- **The `verify` skill.** Every instance carries `.claude/skills/verify/SKILL.md`, which
  Claude Code asks for before a commit. It runs your gate command once and reports what it
  printed. It persuades the agent and refuses nothing, and the git hooks refuse whether or not
  it ran.
- **The `opusplan` probe records the served model.** A new instance records the model each
  phase served, and `/setlist:validate` names a phase whose model has changed since.
- **The stamped deny and ask rules have a version floor.** They hold under sandbox auto-allow
  from Claude Code 2.1.289, and `/setlist:validate` reports a CLI below that.
- **The close review** runs an agent whose tools list names no Write or Edit, and the harness
  enforces that list. Its Bash entry is a declaration, which the
  [close-review boundary](LIMITATIONS.md#close-review) states.
- **The model ladder** names two ways a turn is served by another model: the fallback chain,
  with a notice, and Claude Code's retry on the previous model of the same tier when a model is
  refused. Its bindings were re-checked on Claude Code 2.1.292.

Two boundaries gained a measured fact under their titles. A hook whose matcher is not a valid
pattern is skipped like a timed-out hook, and a call whose input cannot reach a hook is
blocked since Claude Code 2.1.288 ([the upstream condition](LIMITATIONS.md#hook-timeout)). The
harness no longer asks before a sandboxed heredoc piped into another command, so the trunk
audit is the catch for the spellings the frozen lexer does not read
([the Bash escape hatch](LIMITATIONS.md#bash-escape)). Nothing in this release is disclosed
rather than fixed.

An upgraded instance receives the new audit, the `verify` skill and the changed close
reviewer through the refresh's report of changed bytes, each differing copy kept beside it as
`.setlist-backup`, and a backup an earlier refresh made is never overwritten. Nothing is left for you to edit by hand, and no rule is dated by 2.12.0, so
your history is judged as before. Read the verdict delta before applying: refusals the old
audit printed as a sentence now carry their codes.

## 2.11.0

**Edition v1.19 (the boundary edition).** What a close must carry, what the audit computes, and
where the whole thing stops. A second model reads every close before git merges it; the trunk
audit's frame is computed from the history rather than taken on trust; a reader can watch what
Setlist would have refused on their own repository before installing anything; and the
Known-limitations list becomes a threat model, each boundary a fact about git, the forge or the
harness. 2.10.0 was never published: its whole content ships here, and this entry carries it.
**The Known-limitations list as it stands in this release: 24 design boundaries, 0 open limitations, 1 upstream condition.**
It goes from 2.9.0's 41 to 25, and nothing is hidden: five bullets retired because a fix made
them false (two scope-hook misses, both open limitations, the wiring check's spelling restriction)
and one because it described the mechanism working; thirteen merged into the bullets that now
carry them, each survivor keeping the old titles in its history (the rebase, reset and pathspec
routes into the sideways routes, the index scan into the best-effort scan, squash into
fast-forward, the escape variable into `--no-verify`, the render and path-shaped bullets into the
diagram bullet, two forge bullets into one, the signing key into the declarations bullet, and the
sideways routes and the merge edit into the deliberate-evasion bullet); one rewritten as the
audit's declared frame; two added from an external review of 2.9.0; and one added as the boundary
of a new capability, [the close review](LIMITATIONS.md#close-review) (a reviewer on your own
account shares the builder's blind spots on taste, not on bytes).

- **The close review.** At every close `/setlist:checkpoint` has the stamped `close-reviewer`
  agent, on the Opus tier in a fresh context, read the branch's diff against the spec's criteria
  and report each finding with a file and a line; you fix what it finds and it reads again, two
  rounds at most, and the call past them is yours, recorded as `ACCEPTED-BY-HUMAN`. The close gate
  and the trunk audit refuse a close whose `close-review` block does not end in a passed round,
  by code. It stops at a verdict per criterion, never a grade, and a documentation-only close is
  skipped by its role paths. Its boundary is [the close review](LIMITATIONS.md#close-review).
- **Observe mode, before you adopt.** `/setlist:retrofit --observe` runs the trunk audit and the
  close checks over a repository's last 50 merges in a private clone and prints every one that
  would have been refused, by commit and code, writing nothing. It stops at reporting.
- **The verdict delta, before you upgrade.** `/setlist:upgrade` prints the same reading as a
  delta between the audit an instance has and the one it is moving to, both ways, before anything
  is replaced.
- **Other harnesses find an `AGENTS.md` pointer.** New and retrofitted instances get an `AGENTS.md` that
  points other harnesses at `CLAUDE.md` and the edition, the upgrade adds it where missing, the
  drift report reads it, and a retrofit onto a repository that already has one names the file it
  would shadow. It is a pointer, never a second copy of the rules.
- **Another hook manager, chained.** Where husky, lefthook or pre-commit already runs, the stamp
  and the refresh arm `.githooks/` and run that manager's hook of the same name after Setlist's
  own verdict, so both refusals surface; git still allows one `core.hooksPath`, and a manager that
  re-points it on install switches Setlist off again, which the next session start reports.
- **The merge-edit report.** On git 2.38 and later the trunk audit compares each two-parent merge
  with the clean merge of its parents and names every file that differs outside the files that
  conflicted (`SLH-MERGE-EDIT-OUTSIDE-CONFLICT`). It reports and never refuses, and an edit inside
  a conflicted file reads as conflict resolution.
- **Parallel specs, refused only when they overlap.** Two specs on two branches close in turn when
  their `Owns:` sets are disjoint; when they overlap, the audit refuses the second close by name
  (`SLH-OWNS-OVERLAP`) until its branch carries the first close's change. It reads the trunk's own
  line, so a close landed by squash or pulled onto a stale trunk is not compared.
- **An octopus onto the trunk is refused by name** (`SLH-OCTOPUS-MERGE`), at merge and at push: a
  close merges one spec branch. The chained route through a spec branch stays open and listed.
- **`pre-push` reads the pushed commit's own configuration.** A push from a checkout that keeps
  its hooks but lacks `.claude/sdd.json` is governed by the pushed commit's own; a branch without
  `.githooks/` still runs no hook at all.
- **The trunk audit's baseline, declared and computed.** `audit.baseline` in `.claude/sdd.json`
  is where the audit's walk begins, and the upgrade records it when it delivers the git hooks, so
  an instance whose history predates its hooks is no longer refused at every push for merges no
  hook could have seen. A key that is not a full commit id, does not resolve, or is not an
  ancestor of the tip is refused by name before anything is walked; a key a merge brought in is
  framed at that merge. It stops at declaration: a key moved forward walks less, and it is
  reviewed like the rest of `.claude/`, not verified. The forge check passes its own base and
  never reads the key.
- **Refused merges complete the way the message says.** When `pre-merge-commit` refuses a merge
  for a missing record and you add the record while completing the merge, the push-time audit
  reads the merge commit's own record, as `pre-commit` already did. It stops at two-parent merges.
- **The armed check at session start.** A persistent `core.hooksPath` or `merge.ff` change, or a
  fresh clone whose `.git/config` was never armed, is reported on one line
  (`[SR-HOOKS-NOT-ARMED]`) naming the setting and `/setlist:upgrade`. It stops at reporting.
- **Code-owner review, read by the forge check.** The check reads "Require review from Code
  Owners", refuses without it under `forge` custody (`FC-NO-CODE-OWNER-REVIEW`) and reports it
  otherwise, and names a pull request's edits to `.githooks/`, `.claude/hooks/` or
  `.github/workflows/`. A protection field it could not read is refused by name wherever a verdict
  depends on it, never read as off. It stops where the check does: it runs the pull request's own
  copy of itself.
- **The bypass deny reads commands as a person writes them.** A heredoc behind a prefix or with
  no space before the operator is no longer refused, one piped into `bash`, `sh` or `zsh` is judged
  as commands, a walked wrapper's options are read by that wrapper's own grammar, and a reader that
  can run a shell (`awk`, `sed`, `less`, `more`) is no longer counted as data. It stops at a named
  list of spellings; the git hooks refuse what they would commit.
- **The scope hook's path matching, fixed.** A relative path resolves against the session's
  directory, a symlinked leaf resolves as its directory does, and a role directory spelled in
  another case matches where the filesystem folds case. It stays advisory.
- **The scope hook no longer answers the permission prompt, so an instance's edit prompts are the
  user's again.** It prints no permission decision; its warning still reaches the agent, and
  Claude Code asks you about each write as your permission mode decides.
- **The Stop hook's reasons lead with the fix.** Each refusal starts with the command that clears
  it, names each file once and fits in 480 characters, and a corrupt `.git` beneath an enclosing
  repository is refused by name. It is still a nudge, never a lock.
- **Inline edge labels are read as labels.** A Mermaid edge written inline, `a -- text --> b`,
  no longer refuses a close for a node nobody drew.
- **The stamp refuses a bad answer by name.** A role that is not a clean relative path, carries a
  `..` segment or a glob, is refused before anything is written, and `.claude/sdd.json` is built
  with `jq`, which the stamp now requires.
- **Secret files named, not a pattern.** The stamped deny list names the conventional
  secret-bearing `.env` files, so the `.env.example` the stamp writes is readable by the session
  told to keep it current. It stays a spelling list.
- **The model ladder, re-verified on the harness of the day.** When these names age, the fix is
  one row in the edition's bindings table and a settings edit, not a protocol change, and this is
  that row: on the Anthropic API `opus` now resolves to Opus 5.5 and `sonnet` to Sonnet 5.5 (other
  providers can sit a version or a generation behind, and the table says which); `fable` resolves
  to Fable 5 rather than 5.1 in Claude apps gateway sessions; `opusplan[1m]` changes nothing on
  the Anthropic API, where both phases already run a 1M window. Effort is recalibrated per model,
  so a setting carried over is re-read rather than kept, and the plan phase's reasoning does not
  reach the execution phase, only the written plan does.
- **The `opusplan` probe, re-run by `/setlist:validate`.** Validate runs both phases again as two
  short headless sessions, prints the model each served, and names a phase served by a model
  outside its tier, which a managed model allowlist changed after the stamp can cause. A probe
  that cannot run is reported, never passed.
- **Three golden rules for the execution tier.** A new instance's `CLAUDE.md`, the standing
  prompt of the model that types, tells it to carry a spec through to its acceptance and build
  nothing the spec did not ask for, to report a change done only after a real check ran on it, and
  to answer a request for options with options. They follow Anthropic's guide "Prompting Claude
  Sonnet 5.5", in the edition's own words.
- **Windows 11 under Git Bash.** The hooks, the scripts and the suite run under Git for Windows'
  bash, the one Claude Code uses there, with jq 1.7 or later on PATH: a native jq's CRLF output
  and the arguments MSYS rewrites, and a path spelled `C:\...`, `C:/...` or `/c/...`, are read as
  on every other platform, and the platform smoke runs on Windows at every push. Before this
  release every role verdict of the scope hook and the trunk audit failed open there.

Nothing in this release is disclosed rather than fixed: the four lines the 2.9.0 release page
disclosed are fixed here, and the Open group reads zero. Fixed along the way, each of them
something a user could meet: every reader of a record, a path or an added line reads bytes, so a
byte that is not valid UTF-8 no longer refuses a commit on macOS; the
content scan reads a text file a `.gitattributes` `-diff` or `binary` entry marks, except in a merge
commit's own change at push; the trunk audit asks about the role directory's own filesystem, refuses
by name where it cannot read (a shallow clone, a probe it cannot write), and reads a merge of
unrelated histories; a push refused for a reason other than its content no longer says the content
is the reason; an ordinary `git commit -m` continued across two lines with a backslash, and a
heredoc piped to `tee`, are no longer refused; the wiring check certifies a hook entry by the file
its command runs rather than by its spelling; a role path carrying `..` or a glob is refused where
it is written; the Stop hook's refusals name a path git accepts and carry their own code; and a
repository's own text in a report, a session-start line or the forge check's log is bounded so it
cannot read as the framework speaking. The upgrade's drift report names Claude Code's
`/doctor prompt-audit` for prompts written for older models, which it does not read. The code is
licensed Apache-2.0, with an SPDX line at the top of every stamped hook and script, and the
framework document stays CC BY 4.0. A `SECURITY.md`, a `CONTRIBUTING.md` and a short document for a
lead deciding on a team, `HOW-SETLIST-THINKS.md`, join the repository; its test workflow runs the
suite on hosted runners only; and the plugin has an icon. A retrofit's role paths are read from the
tree and never defaulted: the stamp refuses a role path the repository does not have, and the
refresh names one that holds no tracked file. The gate check a new instance's `/scaffold` gives
says jq is missing rather than passing.

**What an upgraded instance receives.** A key written: where the instance's history predates
its git hooks, the refresh records `audit.baseline` in the migration commit, and a key already
there is reported and never overwritten. The stamped hooks, the trunk audit and the forge check
replaced through the refresh's existing report of changed bytes, each with a licence line at the
top; the `close-reviewer` agent and `AGENTS.md` added where missing. `plugin.version` 2.11.0
recorded, which is what dates the close review, the overlap refusal and the merge-edit report:
a close made before the upgrade is never asked for them. Nothing is removed from an instance.
**Three things the refresh leaves to you**, because each is the team's own: under `forge`
custody, turn on "Require review from Code Owners" in the trunk's ruleset before upgrading, or
the check refuses your next closing pull request; `.claude/settings.json` keeps `Read(.env.*)`
until you replace it with the names the stamped template lists, which costs you only that
`.env.example` stays unreadable to the session; and the three golden rules reach your
`CLAUDE.md` only if you take the edit the upgrade proposes. The stamped workflow and CODEOWNERS
are never replaced once they exist, so an unedited 2.9.0 workflow is reported as differing from
the template, which gained a header sentence and a checkout pinned by commit.

## 2.9.0

**Edition v1.17 (the delivery edition).** What the session layer DELIVERS. A warning that
reached nobody now reaches the agent, a hook that refused before the repository existed is
silent there, and the upgrade reports the drift that let an instance describe a protocol it
was no longer running.
**The Known-limitations list as it stands in this release: 38 design boundaries, 2 open limitations, 1 upstream condition.**
The upstream bullet saying the scope
hook's reason was not delivered leaves, because the condition was measured and the fix ships
in the same release; a Design boundary takes its place, and a second enters for a miss found
by checking the scope hook's path matching case by case before its warning became visible.

- **The scope hook's warning reaches the agent.** Its reason rides `additionalContext`, the
  PreToolUse field Claude Code adds to the model's context and does not drop on `allow`, so
  a session writing feature code on the trunk reads the advice before the write lands.
  Through 2.8.0 the reason rode fields shown to you and not to the model, so the hook did
  not in fact warn the agent for an entire edition. It persuades and does not refuse: an
  agent may judge the write harmless and proceed, and the git hooks refuse at commit, merge
  and push. `systemMessage` leaves the allow path, measured dead; the user-facing reason
  stays. Delivery is re-checked at every release gate, and a release that finds it no longer
  delivered treats that as a regression.
- **The Stop hook is silent before the repository exists.** `/setlist:new` ends without a
  refusal: a project root with no `.git` entry of any type is the state the bootstrap leaves
  until `/scaffold` creates the repository. A linked worktree, a corrupt `.git` and a
  repository with `core.hooksPath` unset are judged exactly as before, so the next turn that
  leaves a spec or `specs/STATUS.md` change unstaged is still refused, except that a corrupt
  `.git` beneath an enclosing repository is read through that repository, as it always was. This is a FIX: the
  refusal was reproduced on unchanged bytes two releases running.
- **The drift report, in `/setlist:upgrade`.** The refresh reads your `CLAUDE.md`,
  `RUNBOOK.md`, `specs/TEMPLATE.md` and your instance's skills under `.claude/skills/` against the edition it is moving you
  to, and names every line claiming an older edition, or naming a model-ladder tier beside a
  model the edition binds elsewhere, with the file, the line, the string found and the value
  the edition holds. It reports and never rewrites, and the migration chore does not close
  while a listed line stands. Text inside a code fence or a blockquote is history and is not
  compared, and the report says how many lines it passed over.
- **The escalation tier is named by its binding, not by a model name.** The Quickstart and
  the bootstrap skill say which tier session zero runs on and read the model from the
  edition's Part 2 table, which is the one place a model name lives.

**An upgraded instance receives two stamped hooks whose bytes changed and nothing else.** No
file is removed, no `settings.json` entry moves, and the refresh's existing report names both
before it replaces them. **And the framework got smaller where it could:** the three longest
skills were read step by step against one question, whether a step produces bytes or instructs
a thinking shape, and every candidate cut had to be decided by running the skill with and
without the step rather than by reading it. One step was a candidate, and it stayed.

## 2.8.0

**Edition v1.16 (the deletion edition).** The session layer loses its two Bash advisory gates,
1,735 lines of frozen command-text parser whose verdicts Claude Code does not deliver to the agent
on `allow`. Every question they asked is answered by the git hooks, which refuse where the gates
only warned, or by `/setlist:validate`, or was a question about a command's text that leaves with
the parser that asked it. Nothing in the shipped plugin read their machine-readable verdict: no
skill, script or template consumes the `setlistAdvisory` field. This is the first release whose
edition delta removes files from an instance, and it says how an existing instance learns that.

- **The two Bash advisory gates are removed.** The commit gate and the close gate are no longer
  stamped, and `templates/claude/settings.json.tmpl` wires one Bash hook where 2.7.0 wired two.
  The close verification keeps three bindings (checkpoint, the forge check, the git hooks) and
  loses its advisory fourth. A declared git identity is compared by `/setlist:validate` at the
  health check, and nothing warns about it at commit time any more.
- **The bypass deny, the one refusal left in the session.** The session layer's one hard deny moves
  into `.claude/hooks/bypass-deny.sh`, a hook of its own at a new path, so an upgraded instance's
  entry for the old gate can never silently start to mean something else. It denies a command that
  would disarm the git hooks for its own run and prints nothing for any other; its lexer moved
  verbatim and is pinned by digest in the suite.
- **The retired-hooks report, for an instance that upgrades.** New instances get the deletion;
  existing instances get a report until they take it. `refresh-instance.sh` names the two stale
  files and the `.claude/settings.json` entries that still run them, in report mode and under
  `--apply` alike, and prints the exact edit that removes exactly those; it removes nothing itself,
  the report changes no exit status, and a fork of a retired hook is reported and left alone.
- **Legibility ceilings for diagrams.** The `diagrams` skill and edition Part 4 cap a figure at
  twelve edges, 45 characters per arrow label, 400 characters of arrow-label text and no subgraph
  as an edge endpoint, beside the twelve-node bound, with a label that needs a clause moved into
  the prose; the pipe form for arrow labels is stated at the top of the skill, because it is the
  one mitigation for Mermaid's inline edge-text refusal. Nothing mechanical reads the ceilings.
- **The container view in this README, redrawn.** Ten nodes and twelve edges under those ceilings:
  the two deleted gates and their arrows are gone, the one-member session box is dropped, and the
  prose under the figure names only nodes and arrows the block contains.

**Claims corrected in this release, said plainly.** A harness change costs the ceremony, the
session hooks and the `qa-verifier` agent, not only the advisories, as the README had said. The
upstream bullet no longer says it lifts by itself: the harness vendor documents the dropped reason
on `allow` as intended, a sibling field on the same event is documented to carry context to the
model, and Setlist has not measured it. The README now says what no enforcement layer reads (an
agent's account of its own work), cites the vendor's guidance that a task specified up front beats
one refined across turns, and recommends the built-in Concise output style.

**The Known-limitations list as it leaves this release: 36 design boundaries, 2 open
limitations, 2 upstream conditions.** Three bullets leave with their subject and none enters.
The backslash-heredoc misreading and the `@{u}` refusal were properties of the close gate's
command parser, and the pathspec hole (`git commit <file>` committing a file the staged scan
never read) was the commit gate's: the git `pre-commit` hook reads the index git builds for
that commit and refuses what it finds, measured for this release. Both gates are removed, so
none of the three is a boundary a reader can meet any more, and both layers lose the same
three titles.

**Fixed after this release's own adversarial review.** The bypass deny no longer refuses
ordinary work that only mentions a disarming spelling: a heredoc body written through `cat`,
`tee` or `git` in its SPACED spelling (`cat << EOF`), a read-only search such as `git log -S
--no-verify` or `git grep -- --no-verify`, and a `git commit -am "--no-verify"` whose message is
the spelling. The no-space spelling (`cat<<EOF`) is still refused when its body mentions a
disarming spelling, and writing `<< EOF` with a space is the whole of the workaround. Its lexer is
pinned by digest, and this was a decision to change it, not a drift. The degraded-mode messages
of the re-grounding and Stop hooks, and the `validate` and `new` skills, no longer name the two
gates this release removed. The same review measured more spellings that defeat the deny (a
wrapper before the escape variable, a redirection or a line continuation before the flag); they
stay documented under Known limitations rather than chased.

## 2.7.0

**Edition v1.15 (the diagram edition).** A diagram stops being a picture the close asks
about and becomes a set of claims the close checks: against the closing commit's diff,
against the tree, and against a command's output where one is declared. Two things
opt you in, a file under `docs/diagrams/` carrying the four-line header or a declared
`diagram_command`; with neither, every reader behaves byte for byte as 2.6.1 did, which a
differential fixture proves rather than assumes.

- **The diagram field names files, and the close compares it to the diff.**
  `Architecture diagram: updated (docs/diagrams/components/auth.md)` is refused when a named
  file is not in the closing commit, or names nothing at all (`SLH-DIAGRAM-CLAIM`), and
  `no impact` is refused when the commit touched a diagram (`SLH-DIAGRAM-UNDECLARED`). The
  merge hook, the trunk audit on both routes and the forge check ask it out of one library.
  The file list lives in the Closing report's field text and not in `.claude/status.json`:
  that record reads an unknown key as malformed, so a new key would make every 2.6.1 clone
  in the same repository refuse ordinary commits.
- **Node evidence, verified at the close.** A node is named by the path it draws, in the
  declaration's own label, and carries the spec that introduced it; the close resolves each
  path against the tree, refusing a stale node the closing spec drew and reporting an older
  one with its two honest exits. A name that is not path-shaped is printed with what it is,
  a node, a subgraph id or a subgraph title, never skipped in silence.
- **A generated view as a lockfile, opt-in.** Declare `diagram_command` beside
  `gate_command` and the file committed under `docs/diagrams/generated/` must equal what the
  command prints at every close (`SLH-DIAGRAM-DRIFT`); a command that fails, prints no
  Mermaid block, or has no single file to lock refuses instead (`SLH-DIAGRAM-SHAPE`). No
  extractor ships; the command is yours.
- **Render validation at the forge.** The forge check parses every Mermaid block under
  mermaid 11.14.0 and refuses one that does not parse (`FC-DIAGRAM-RENDER`). The stamped
  workflow's parser step fails the job rather than letting the check pass without a parser,
  and verifies itself in both directions before the check runs. Local git hooks never render.
- **Three diagram altitudes, one file per view.** Context, containers and components, each
  file opening with what it shows, its altitude, the spec that last synced it and what it
  encodes; twelve nodes reported at validate, beside undiagrammed ownership and earlier
  specs' stale nodes.
- **The Design sketch, and the `diagrams` skill.** A spec can draw the intended change in
  the type a routing test picks, and checkpoint absorbs what survives into the living
  diagrams at the close. The skill is the twelfth in the plugin and the fifth reference
  skill, with five type references it loads only when that type is being drawn.
- **The baseline chore, for an instance that upgrades.** `/setlist:upgrade` creates nothing
  and redraws nothing; it reports in one line that you are drawing at one altitude.
  `chore/diagram-baseline` is the opt-in and the one place scanning the code and drawing
  fresh is allowed, under your review file by file, after which a wholesale re-scan is
  refused.
- **The forge check reads the strict setting.** Under `forge` custody a trunk that requires
  this check but not "require branches to be up to date before merging" is refused by name
  (`FC-STRICT-NOT-REQUIRED`); under every other custody it is reported beside the review
  count.
- **The container view in this README.** One picture of a stamped project above Known
  limitations: the three command gates the session runs, the three git hooks and the library
  they source, the trunk audit that both `.githooks/pre-push` and the forge check run, the
  stamped workflow, and the two files every layer reads. Every node is a stamped path and
  every arrow a call or a read in those files. The one arrow out of the advisory box is
  dotted, because the commit gate's single refusal guards the git hooks rather than standing
  ahead of them. The block parses under the same pinned Mermaid version the forge check
  installs.

**What the session gates do NOT do, said plainly.** The three advisory Claude Code gates
gained no byte this release, so the close gate still asks the older question of the diagram
field and reports it unanswered when it reads the new form that names files. Nothing is
refused by that: the session layer has been advisory in mechanism since 2026-08-04, its
verdict is always `allow`, and its reason is not rendered to the agent on current harnesses,
which this project's per-release probe has now measured as unseen across four consecutive
releases. The gates are removed in 2.8.0.

**A note for anyone who maintains a fork of the hooks.** The delivery library's list of
known hook blobs is a UNION across releases and never a replacement. An operator's instance
may carry bytes from a version this clone can no longer reach, so regenerating that list
from the current tree alone would drop them and refuse a hook that really is ours.

**A correction to the 2.6.1 entry, dated 2026-09-10.** Two figures in that entry are
restated here rather than rewritten there, because a published entry is a record of what
was said. It reported that each relocated comment block "keeps one pointer line naming its
ruling and date": the 199 pointer lines are there, and 86 of them read "(undated)", because
the block carried no date of its own and the private record says so rather than supplying
one. It also reported "2,875 lines of rule history" leaving the five files, which is a
plain diff's removed-line count between the two published trees; git's own numstat of the
relocating commit reads 2,876 removed against 200 added, and GNU diff reads 2,877 against
201. The net is 2,676 by every one of the three.

**The Known-limitations full text points the way it means.** After 2.6.1 reordered the
list, five cross-references sent the reader above for a bullet that sits below, or below
for one that sits above; they are fixed in place in `LIMITATIONS.md`. One of them had been
pointing at the wrong section since before that release. No limitation changed, no title
moved, and both layers carried the same 37 titles at that point.

**The Known-limitations list as it leaves this release: 38 design boundaries, 3 open
limitations, 2 upstream conditions.** Six bullets enter and none leaves. Three are design
boundaries of the diagram half, in a group of their own: what a diagram check actually
compares (a claim to a diff, a lockfile to a command's output, and never a drawing to the
code), that only a path-shaped drawn name is verified, and that render validation lives at
the forge and reports rather than refuses anywhere else. The fourth is an OPEN limitation,
disclosed with its one-edit workaround: Mermaid's inline edge-text form puts its text where
a declaration's label goes, so a path written inside it can refuse a close for a node nobody
drew, and the pipe form every type reference teaches has no such hazard.

**The fifth and sixth enter in this release's fix round**, from its own adversarial review, and
they are boundaries of the layers rather than of the diagram half. The session layer's ONE hard
deny is defeated by ordinary variable expansion, so `git commit -m ${MSG} --no-verify` is allowed
in silence: read that deny as a nudge that stops an obvious spelling and never as a boundary,
because three crafted spellings defeat it too and the parser freeze of 2026-08-04 is why none is
repaired. And the push-time hooks read only the branch and tag namespaces, so a push to a
review-ref namespace, of which Gerrit's is the common one, is ungoverned by them; the hook now
REPORTS that skip by name rather than passing in silence, and the ways through are to push the
trunk directly or to require the forge check. Both layers carry the same six titles.

## 2.6.1

**Edition v1.14 (the team edition), unchanged.** A docs patch and a no-behaviour-change
chore, published together. No command changes, no gate asks a new question, and every
hook's executable lines are identical to 2.6.0's. Outside the hooks, two files carry
executable changes: the delivery library's pin list names the two moved git-hook files'
new blobs, and the test suite gains four lines that read `LIMITATIONS.md` for a bullet it
checks.

**The README says what a team gets.** 2.6.0 added six team capabilities, the README's
list gained their boundary bullets, and the prose above the list stood still for a
release. The Teams section landed in `README.md`, above Known limitations: the forge
check with the required check's name and the two trunk settings that belong beside it,
`forge` custody, the CODEOWNERS bridge, the three gate tiers, the lite tier and the Stop
hook, each pointing at its boundary bullet by title. The intro reads for one developer
or a team and counts the eight stamped hooks.

**The Known-limitations list in two layers, nothing deleted.** The README's section is
the short form (8,683 words to 1,816: each bullet its title and one sentence, with a
link to the full text), and `LIMITATIONS.md`, a new public file, carries the full text
(9,846 words: each bullet's claim, what to do, its status and its history). The 37
titles are identical on both layers; every sentence of the old section (207 bullet
sentences and 35 prose sentences) is present in the full text by a per-sentence check;
the export refuses the two layers disagreeing on a title.

**The hooks' comment history moves to a private record.** The relocation landed in
`templates/hooks/close-gate.sh`, `templates/hooks/commit-gate.sh`,
`templates/hooks/scope-hook.sh`, `templates/git-hooks/pre-push` and
`templates/git-hooks/setlist-hook-lib.sh`: the five files lose 2,875 lines of rule
history, their comment density falling from between 52 and 67 percent to between 27
and 40, and each block keeps one pointer line naming its ruling and date. The split
suite landed as a driver (`test/run-tests.sh`) plus sixteen shards under
`test/suite/`, cut at its banners in file order. The proof is a
two-view equivalence check (comments and blank lines stripped; a parser's minified
form): every executable line of the five files identical to the previous release, the
suite identical outside a sourcing seam of five removed and seven added lines printed
in full and the four lines named above, the check watched refusing a one-character
executable change before the real diff was accepted. Nothing a hook decides changes.

**The rule this release adds to itself.** The README's capability prose is derived
from the changelog and moves in the same cycle as the capability: the export refuses
while the newest entry names a capability the README body above Known limitations
does not say. That is the reason this README will not lag a release again.

**The Known-limitations list as it leaves this release: 33 design boundaries, 2 open
limitations, 2 upstream conditions.** Unchanged from 2.6.0, title for title.

**How this release is attested.** No adversarial review read these bytes and none was
owed: the executable lines of every hook and script are identical to the previous
release, which its own review and fix rounds attested. The mechanical evidence set ran
in full against this release, and the attestation chains through the previous
release's verified record under a bound written before the walk; the notes name the
two digests.

## 2.6.0

**Edition v1.14 (the team edition).** The team release. This entry is capped under 600 words by a standing rule
(the 2.5.0 entry ran past a thousand words); the release notes carry the rest.

- **The forge check, the layer that survives a clone.** `.claude/hooks/forge-check.sh`
  is stamped beside the trunk audit; `.github/workflows/setlist-forge-check.yml` runs
  it on every pull request as the status check `setlist forge check`. It makes the
  merge the forge has not made yet and asks it what the hooks ask, one token on
  stdout, never a pass on absence, no escape variable. Require it on the trunk with
  one approving review and the merge button enforces what the local gate would have;
  it cannot require itself, and reports until you do.
- **`forge` custody is built.** No key: the approval is the ACTIVE flip landing on
  the protected trunk through a required review, verified at the check from the
  trunk's protection (rulesets and classic protection, as the forge composes them)
  and the flip's ancestry; every pass says what that establishes; the local hooks
  defer to the check by name.
- **The CODEOWNERS bridge.** The stamped `.github/CODEOWNERS` makes `.githooks/`,
  `.claude/`, `specs/attest/` and `.github/` reviewed changes under an `@OWNER` slot
  you fill; the audit and the check judge `Owns:` declarations against it: refused at
  the forge on the author and at `pre-push` on an email owner, reported for a handle
  the audit cannot resolve, advised at the merge.
- **Three gate tiers.** `gates.commit`, `gates.close` and `gates.push` in `sdd.json`;
  an absent block reads as today's `gate_command`, and the upgrade writes exactly
  that. The close gate's in-session suite run is gone (the git hook runs it once, at
  the landing); its timeout fell from 1800 to 300 seconds.
- **The lite spec tier.** `Tier: lite` owns at most five files, refused past that at
  every close as `SLH-LITE-OVERSIZED`; absence is judged exactly as before.
  Checkpoint drafts the Closing report from the record, verdicts left to you.
- **A Stop hook, and the escape no longer coached.** The fifth session hook refuses
  to end a turn with an unstaged spec or `specs/STATUS.md` change, once per turn. No
  refusal names the escape variables any more; a bypass spelled inside a `git`
  command is the one thing the advisory commit gate denies outright. The deny list
  gains the deny entry for reading environment files and says it is a spelling list.

**The Known-limitations list as it leaves this release: 33 design boundaries, 2 open
limitations, 2 upstream conditions.** The remote-merge bypass leaves Open limitations
as built, retitled to its remaining boundary; three boundaries enter (the CODEOWNERS
bridge's grammar, the trunk's protection read as it stands, the Stop hook's reach);
five bullets are reworded for the check.

**Three blockers the release's own review found in the features above are fixed before
this tag:** the forge check's trunk comparison, the one deny's quoted and abbreviated
spellings, the ownership reader's inline comment and unreadable file.

**A correction to the 2.5.0 notes, stated plainly rather than quietly fixed.** The
2.5.0 entry named the instrument that checks the document's self-claims by a path this
repository does not contain. It is the maintainer's claims comparator, run per push in
the source repository. The 2.5.0 entry is not edited; the publish tooling now refuses
such a path in a public file.

**A second correction, to the framework document.** From v1.7 through v1.13 its
scanning paragraph said no path-scoping procedure existed and that `pre-push` did not
read the escape variable. The procedure shipped in v1.10 and `pre-push` has honoured
the variable since 2.2.0. Corrected in v1.14, dated; the comparator now reads
correction paragraphs against the document's body.

## 2.5.0

**Edition v1.13 (the toolchain edition).** The second maintenance release: one
hardening at the git-hook and session-gate layers, and an edition turn whose changes
are corrections to what the document says about itself.

- **A jq that exits 0 printing nothing, and a PATH that loses `cat`, no longer make a
  gate go silent, and the git hooks name the toolchain instead of the file.** The
  scheduled fix the jq bullet carried since 2.3.0, widened at 2.4.0 by that release's
  own review. Three mechanisms. The git-hook library (`templates/git-hooks/setlist-hook-lib.sh`)
  now RUNS jq on a known document and compares its output before it reads
  `.claude/sdd.json`, refusing under a new `SLH-JQ-BROKEN` that names jq and the three
  usual causes; until now a jq that failed refused under the config's own code with a
  message guessing that the toolchain was the likelier cause, and a jq that printed
  nothing refused as a file that "declares" an empty trunk. Both were fail-closed and
  both pointed at a file that was fine. Once jq is known good, a read that then fails
  points at the FILE, and `SLH-UNREADABLE-CONFIG` says so and puts
  `jq . .claude/sdd.json` first. The push-time audit (`scripts/trunk-audit.sh`) runs the
  same probe. The advisory gates (`templates/hooks/close-gate.sh`, `commit-gate.sh`,
  `scope-hook.sh`, `regrounding-hook.sh`) probe jq by OUTPUT rather than by status, so
  the silent shape routes to the existing `*-JQ-BROKEN` codes instead of producing zero
  bytes (or, at session start, a malformed object). And every advisory gate reads its
  payload with the shell rather than with `cat`, removing the one unprobed dependency;
  an empty payload at the close and commit gates is reported (`CG-NO-INPUT`,
  `CM-NO-INPUT`) rather than exiting 0 in silence. Every new code was pinned red on the
  2.4.1 bytes first, with a healthy control beside each. **The jq bullet leaves Open
  limitations in this release**, because its hole is closed: what remains true (the
  session gates are advisory on their failure paths too, and the git hooks are the layer
  that refuses) is the list's own preamble. **The counts as they leave: 29 design
  boundaries, 3 open limitations, 2 upstream conditions, 34 in all.**
- **The framework document corrects two claims it made about itself.** Its own
  limitations list still said that a headless build has no integrity chain and that the
  fix "is not built in v1.7", two editions after v1.11 built it and the same document's
  changelog said that bullet was replaced. The bullet leaves as fixed in v1.11 and left
  standing, found by the project's weekly external scan rather than by any gate here.
  The Part 2 model ladder named the family above Opus as "Claude Fable 5"; the alias it
  binds now resolves to Fable 5.1 (Claude Code 2.1.257), and the row says so. Both
  edits in `setlist.md`; the model-ladder skill (`skills/model-ladder/SKILL.md`) moves
  with the row.
- **This release's own adversarial review, and what it found.** Nineteen candidates,
  seven refuted, twelve surviving. **One was a blocker, and it was this release's own
  hole**: the hardening above said jq is probed by output at every layer and had reached
  the hooks and the audit but not the upgrade path. `scripts/refresh-instance.sh` located
  jq and read with it, so under a jq that exits 0 printing nothing the recorded plugin
  version read as empty, the downgrade guard stood down, the refresh ran, and the version
  write truncated the instance's `.claude/sdd.json` to zero bytes while the summary
  reported success. Fixed in this release at both halves, independently: the same
  output-compared probe before anything is read, and the rewritten config validated as
  one JSON object recording the version before it replaces the old file, which is
  otherwise left untouched. Both pinned red on the candidate first. **One was a public
  bullet that had been false for four releases**, corrected below. Six are spellings the
  session gates misread, recorded in the frozen-parsers bullet and not fixed, each
  measured at the advisory layer only with the git hooks judging the operation that ran.
  One is a degraded-toolchain residue at the advisory layer (an empty `code` field under a
  broken sed, the code still in the reason text), recorded in the list's introduction and
  filed. Three are defects in this project's own checking tools and its suite, deferred
  under the standing rule that a defect in a checker never blocks a release; they affect
  nothing you install.
- **The document's self-claims are now checked by the same instrument that checks the
  list.** The comparator that reads the Known-limitations list as one structure
  (`publish/claims-vs-bytes.sh`) gains two questions about the framework document:
  whether a phrase its changelog says was replaced or removed still stands in its body
  (the exact shape of the stale bullet above, watched failing on the pre-fix document),
  and whether every bullet of its shorter limitations list points at a bullet the
  public list carries, through a mapping kept beside the list's coverage table. Same
  gate, same per-push step; nothing new to run.

**A correction to the 2.3.0 notes, stated plainly rather than quietly fixed.** The
2.3.0 entry introduced the approval attestation and named `signer` custody as built and
`forge` custody as designed and not built. A third custody, `ci-secret` (a key the
build CAN reach, permitted and self-describing: every verification it emits says it
establishes that the run had the key, not that a person approved), also shipped in
2.3.0 alongside `signer`, and no entry ever said so; the 2.4.0 entry named no custody
at all. Found by the project's weekly external scan on 2026-09-02, which could not tell
from the public record which release it arrived in. It arrived in 2.3.0. The 2.3.0
entry is not edited, because a corrected historical entry is a rewritten record.

**A second correction, to the Known-limitations list itself.** It carried a bullet that
was true when written and false from the next release on, in the unsafe direction: "The
`SETLIST_SKIP_HOOKS=1` escape is not read by `pre-push`". The hook has honoured the
variable as its whole-hook escape since 2.2.0, skipping the trunk audit and the content
scan both, and the suite case behind the bullet reported a pass either way. Found by
this release's adversarial review; the bullet is replaced in place by the true boundary
(the count does not move), and the case pins the escape in its real direction, with the
narrow `SETLIST_SKIP_TRUNK_AUDIT=1` escape shown to leave the content scan running.

## 2.4.1

**Edition v1.12 (the record edition), unchanged.** A maintenance release, the first
since the limitations campaign closed at 2.4.0: documentation and hook hygiene, no
protocol change, no new command, and no new gate question.

- **A repository's own diff configuration could blind every content scan, and it is
  fixed.** The scans read the output of `git diff` and `git show`, which is a
  rendering the repository controls. With `color.ui=always` (or `color.diff=always`)
  git colours its output even into a pipe, the added-line filter matched nothing, and
  a live-shaped secret committed and pushed clean at exit 0 with nothing printed,
  at every layer. Found by the project's own records sweep at the 2.4.0 close (an
  unverified claim from that release's review, confirmed by control), fixed here at
  every site that renders a diff for a scan or a detector:
  `templates/git-hooks/pre-commit`, `templates/git-hooks/pre-merge-commit`,
  `templates/git-hooks/pre-push`, `templates/git-hooks/setlist-hook-lib.sh` (the
  lifecycle detector, which read the same rendering) and the advisory
  `templates/hooks/commit-gate.sh` at both of its sites. The fix is flags that ignore
  configuration (`--no-color`, `--no-ext-diff`, `--no-textconv`), each member measured
  before it was pinned: colour blinds every site; an external diff driver blinds the
  three sites that lacked `--no-ext-diff`; a textconv driver hides the content it
  converts; prefix settings blind nothing, so no prefix flag is pinned. Two more
  members came out of the same measurement. `log.showRoot=false` renders a ROOT commit
  as nothing, so a first push's first commit was scanned as empty, while the trunk
  audit in `scripts/trunk-audit.sh` could not find the commit that adopted the rules
  under the same setting and refused every push by accident, a false denial that hid
  the scan's blindness; both readers take `--root` now. And every site took its diff
  through a command substitution that lost git's own exit status, so a git that ran
  and died rendered nothing and nothing read as clean; every site now reads the
  status and refuses under the codes that already exist for a scan that could not
  run. The shipped suite pins all of it, each case watched red on the previous
  release's bytes first. No new refusal code: the scan asks the same question it
  always asked, of the bytes rather than of a rendering.
- **Two bullets move from Open limitations to Design boundaries.** The
  identity-by-commit alias bullet and the wiring-check bullet had carried Status
  lines reading "documented boundary" and "documented restriction" since 2.4.0's own
  review, while sitting under a heading that says "defects and gaps rather than
  decisions". Each now sits with the decisions, with the move and its date stated in
  the bullet's own text and nothing else in it changed.
- **Five more bullets are RULED design boundaries rather than open defects, and one
  duplicate is merged.** Each ruling is dated 2026-09-02 in the bullet's own text and
  argued against the standing policy (the list shrinks by fixing, never by editing; a
  bullet crosses only when its residue is a dated decision). The fast-forward and
  `--squash` bullets: their fixes shipped in 2.2.0 and 2.4.0 for a one-commit close,
  and what remains is that git fires no hook for a fast-forward and git's own error
  message names neither Setlist nor the setting. The tested-platforms bullet: a list
  is never a proof, however long it gets. The path-scoping bullet: its advisory half
  was ruled closed by honesty on 2026-08-28. The scanning bullet: its four scheduled
  holes were fixed in 2.2.0 and the rest is structural. And "The secret scan is a
  first cut" said, word for word, what the scanning bullet already says, so it is
  merged into that bullet's pattern-set sentence with its field-report line intact:
  the list goes from 35 to 34 by de-duplication, stated here so the count change is
  never read as a fix. **The counts as they leave: 29 design boundaries, 4 open
  limitations, 2 upstream conditions, 35 in all**, the fourth open limitation being
  the one this release's own review found, below.
- **This release's own adversarial review, and what it found.** Twenty-two candidates,
  fourteen refuted (two filed as blockers among them: the `.gitattributes` half of the
  scanning class, which the bullet deliberately leaves open, and a first-block QA reader
  the replay showed refusing). Eight survived. One is a false denial disclosed in the list
  rather than fixed: a merge completed on the trunk side as the hook's message prescribes
  lands at commit and is refused at push, present unchanged in 2.4.0 and scheduled. Three
  are recorded in the bullets whose class they are: a symlinked leaf the scope gate does
  not follow, a `&&`-then-`;` checkout spelling under the parser freeze, and a
  comma-joined matcher the wiring check reports in the safe direction. Four are defects in
  this project's own checking tools and its suite, which never block a release and are
  fixed after it.
- **The Known-limitations list is now checked by an instrument, not by a habit.**
  Before this release can be attested, and on every push to the source repository, a
  comparator reads the list as one structure (each group heading's count against the
  bullets under it, every Status paragraph against the bullet it belongs to, the three
  surfaces that count the same things against each other, this changelog's counts line
  against the headings) and reads every "landed", "shipped" or "fixed" sentence in the
  newest entry of this changelog against the diff behind it, refusing a claim with no
  diff and counting a claim that names no file rather than passing it. It found two
  defects on its first runs, the orphaned Status paragraph above and, inside itself, a
  counts-line reader that took the first line mentioning the phrase rather than the
  first line counting; both are fixed here. Its threshold is deliberately low: it
  catches a claim with nothing behind it, and does not pretend to judge whether a diff
  implements a sentence.
- **The suite runs sharded, and the Linux leg runs it a second time under GNU awk.**
  `test/run-tests.sh` gained `--shard K/N` over marked regions, `test/run-shards.sh` runs
  the shards and refuses a run that covered less than a serial one (a missing shard, a
  region claimed by nobody or by two), and `.github/workflows/test.yml` runs both, plus
  the alternate-awk leg that is the extension the tested-platforms bullet now names.
  These landed in the source repository after 2.4.0 shipped and reach the public tree
  with this release.
- **Four Status lines that had gone stale are put right in place.** The `--squash`
  bullet said its fix was scheduled for one release after the fix shipped in 2.4.0.
  The tested-platforms bullet said the matrix widening was queued after the first
  extension (the suite run a second time under GNU awk on the Linux leg) had
  landed. The path-scoping bullet called its advisory half "the remaining piece" for
  two releases after the 2026-08-28 ruling that closed it by honesty. And one Status
  paragraph had drifted two bullets away from the `@{u}` bullet it describes, so a
  reader attributed it to the wrong limitation. The frozen-parsers bullet also said
  two of its sentences twice.

## 2.4.0

**Edition v1.12 (the record edition).** Close and chore state become a record the
machine owns. The gates stop deriving facts from rendered markdown, which is the
architecture that produced the reader-class defects this changelog has been reporting
for four releases, and read `.claude/status.json` instead: a small JSON inventory with
one-token facts, written only by `/setlist:checkpoint`.

**What it does.** New and retrofitted instances are stamped with the record from birth.
Checkpoint records each spec at its cut, updates its lifecycle token at each flip,
writes the close facts (`qa_pass_1`, `diagram`) at the close, and records chores with
the files they touch. The git hooks and the push-time audit read those facts; the
STATUS.md page and the spec's Closing report stay exactly what they were, FOR PEOPLE,
and `/setlist:validate` reports record-versus-page divergence as information.

**A close now declares what it owns.** As a build acquires role-path files, checkpoint
appends `Owns:` lines to the spec's header. A single-parent close (`--squash` or
fast-forward) of a declaring spec is audited FILE BY FILE against that declared set,
so a close can no longer exempt a whole commit by flipping one status row: the
smuggled file is refused by name, with the two honest exits named in the message.
Chore closes take the same per-file question against the chore's declared files, which
is what finally lets a compliant `--squash` or fast-forward CHORE close through both
layers (the 2.2.0 release notes' item 4 debt, `F5-2026`, closed without widening
anything). The residual is disclosed in Known limitations rather than papered over:
the hooks verify coverage, not truth, and a spec that declares nothing closes under
the previous rules exactly.

**Nothing changes unless the record exists.** An instance without `.claude/status.json`
behaves byte-for-byte as it did on 2.3.0, proven by a pinned differential in the
shipped test suite rather than asserted; the two frozen page readers are retained
byte-identical as that path, permanently. A record that is present and malformed
REFUSES with a named code and never falls back. `/setlist:upgrade` mentions the record
and migrates nothing; opting an existing instance in is a one-time, human-confirmed
transcription by checkpoint.

**Known limitations moves by fixing, for the first time in this campaign.** The
Architecture-diagram last-match bullet leaves the list: its mechanical halves
(first-line-wins, the anchored answer) shipped in 2.3.0, the bullet had been stale
since, and the class itself cannot exist on the structured path, where the diagram
answer is a one-token record field. The single-parent content-exemption bullet is
REPLACED by a design boundary stating the declarations model and its limits, because
the exemption persists for closes that declare nothing and saying otherwise would be
an over-claim. The counts move with the bullets: 22 design boundaries, 11 open
limitations, 2 upstream conditions, 35 in all.

## 2.3.0

**Edition v1.11 (the attestation edition).** The headless build integrity chain. If
anything builds your project without a human watching (CI, a `claude -p` run, a
scripted batch), this release is the one that stops an unapproved build's output from
becoming a commit and, at push, from being shared.

**What it does.** Declare an `attestation` block in `.claude/sdd.json` and
`/setlist:checkpoint` writes and signs an approval when a spec goes ACTIVE, binding it
to that spec's exact bytes. The git hooks then refuse a build commit, a push, or a
close whose spec has drifted since that approval. The existing `Spec-hash` record and
its session-start warning stay exactly as they were and sit underneath it; the two
answer different questions, and a spec whose hash was quietly recomputed by hand passes
the first and fails the second.

**What it is worth, which the mechanism prints rather than leaves you to work out.** A
signature proves a key was used, not that a person decided. If your signing key sits
where the build process can read it, a headless run can sign its own approval and the
chain will verify, establishing that the run had the key, which is not the question. So
Setlist makes you DECLARE where your key lives and names that declaration in every
verification it emits, including the ones that pass. `signer` custody (a key you hold,
which the build cannot read) is the model that addresses the problem.

**Nothing changes unless you turn it on.** No `attestation` block means the feature is
off, and off is byte-for-byte the behaviour you have today; an upgrade delivers the
key set to `false` and migrates nothing. Turning it on is a decision about where your key
lives, not a migration step, and `/setlist:upgrade` will say so rather than doing it for
you. **`forge` custody is designed and not built:** declaring it refuses and tells you
why, and its verification arrives with the forge-side required check.

**A correction to an earlier draft of these notes, stated plainly rather than quietly
fixed.** A draft of this entry claimed four repairs as shipped that were not written.
The claim was false when it was made. It was caught before release by this project's own
adversarial review, which reads the changelog as ground truth and reported the code as
contradicting it; the repairs below are the ones that then actually landed, and the one
that did not is named as deferred rather than promised again. A release note is a claim
about bytes, and this one was audited against the bytes before it shipped.

**Also in this release.** A no-git probe in the commit gate, so a broken or missing git
can no longer make every staged-content check report clean having read nothing. A
correctly-wired hook is no longer certified NOT WIRED when its matcher is `*` or absent,
so `/setlist:upgrade` on a working instance no longer exits INCOMPLETE forever. The
Architecture-diagram field is read as an answer rather than as a sentence containing one,
and it is decided by the FIRST such field rather than the last, so a later note can
neither answer nor unanswer it. The QA verdict block is likewise decided by the FIRST
block, so an illustrative example placed after a real verdict no longer replaces it. A
secret on an added line whose text begins `++ ` is no longer deleted from the scanners'
own input at either layer. A `scaffolded` value that is present and not a boolean now
reports itself instead of silently standing the trunk-write gate down. The advisory
session gates carry a machine-readable code on every refusal, not only on some. The
advisory commit gate now says that path exclusions are evaluated at the git-hook layer
and that it does not read them, so you can tell from the message whether a commit will
actually be blocked. The Known-limitations list gains the empty-remote trunk-audit
boundary, which the framework document described and this list did not.

**What is NOT in this release, named rather than promised.** This release's own adversarial
review found more than it fixed, and the remainder is listed here rather than left for you
to discover.

A compliant chore close spelled `--ff` or `--squash` is still accepted at commit and
refused at push. Its scoped fix was measured during the review to widen a more serious
exemption in the same code, so it is deferred with that measurement published rather than
taken in a way that would trade a disclosed gap for an undisclosed one. That more serious
exemption is now a Known limitation in its own right, stated at its real width: a
single-parent trunk commit that closes a spec is content-exempt at the push-time audit.
Both are the same underlying gap and they are scheduled together.

A `scaffolded` value that is present and not a boolean still stands the session scope gate
down silently instead of reporting itself. The one-line fix was written during this cycle
and cut: it needs a new refusal code, a new code is a new question, and a new question
under this project's own release rules means a full adversarial review that a repair round
does not get. It is scheduled for a cycle that owes one anyway. The layer affected is the
advisory session gate; the git hooks, which are what refuse, are unaffected.

Two defects in this project's own private checking tools were also found and are deferred
under the rule that a defect in a checker never blocks a release. They do not affect
anything you install.

## 2.2.0

**Edition v1.10 (the scoping edition).** The enforcement release. Unlike the two
before it, this one changes the bytes that do the enforcing: the git hooks, the
push-time trunk audit, the advisory session gates, and the upgrade certification all
move. It is the first release since the hooks were pinned by content that REPLACES
hook bytes in an existing instance, so `/setlist:upgrade` does more here than move a
document.

- **The false denial disclosed in 2.1.0 is FIXED.** A spec that QUOTED the
  closing-report template inside a fenced code block, changed no lifecycle state, and
  did not stage `specs/STATUS.md`, was refused an ordinary commit with
  `[SLH-STATUS-MISSING]`. The detector read the raw staged diff and did not strip
  fences, so quoted text was read as if it were live. The same regex meant an indented
  `## Closing report` heading was not matched at all, while three other readers in the
  same release accepted it. Both halves are one fix, made in the SHARED reader rather
  than a fourth private copy, so all four readers now agree. The 2.1.0 notes promised
  this to this release; the reproduction from that disclosure is now a fixture, and it
  commits clean.
- **The staged-content scans can be PATH-SCOPED, and this is the release's one new
  feature.** Vendored trees, fixtures carrying dummy credentials and quoted external
  text are not your writing, and splitting the commit never separated them from the
  scanner. Declare the paths as repo-relative globs in `.claude/sdd.json`:
  `"scan_exclusions": ["vendor/**", "test/fixtures/**"]`, honoured by the em-dash and
  secret scans at the commit layer and the push layer alike. Four properties are part
  of the mechanism rather than incidental to it. **Every skip is printed, naming the
  file and the glob that matched it**, because an exclusion nobody is told about is a
  hole one directory over. The set reaches those two scans and nothing else, so it
  cannot quiet the trunk audit, the close checks or role-path judgment. A set that
  cannot be read, or one made only of wildcards, is refused with a named code rather
  than resolved in either direction, because a config error that quietly scans
  everything ignores a declaration while one that quietly scans nothing is an exemption
  nobody wrote. And declaring nothing leaves the scans exactly as they were. Where a
  match cannot be decided the scan RUNS: a case-variant spelling and a path git had to
  quote are scanned, and say so. This is scoping, not an off switch, and there is
  deliberately no pattern that means "all". **One piece is not done**: the in-session
  advisory commit gate is not path-scoped, so inside a Claude Code session a commit of
  excluded content is still denied there while the git hooks accept it.
- **A compliant SPEC close is no longer permanently unpushable.** A fast-forward or
  `--squash` close of a spec branch that is otherwise compliant was refused by the
  push-time trunk audit and could never be pushed at all. The audit now decides on parent
  COUNT, so one fix covers both spellings. **A compliant CHORE close spelled that way is
  still refused at push**, which is unchanged from previous releases and is disclosed in
  the release notes as a known open issue. Preferring `--no-ff` avoids both.
- **The skip variable stops being all-or-nothing.** `SETLIST_SKIP_TRUNK_AUDIT=1` now
  narrows to the audit arm alone: the secret and em-dash scans keep running, so a push
  that skips the history check is not also a push with the content checks off.
- **The push-time scan reads every commit in the pushed range**, rather than diffing the
  two endpoints, which missed content added and then removed across a range. A first
  push of the trunk derives a range that cannot be empty, and a tag push whose target
  introduces commits is either scanned or refused by name: a scan of nothing must never
  read as a scan that found nothing.
- **The advisory gates say so when they cannot run.** With `git` unusable, the close gate
  and the scope hook produced zero bytes, which reads as approval. They now probe for a
  usable repository and emit an explicit refusal code instead. Two pieces of advice that
  pointed at a variable with no effect at the refusal in question are corrected, and no
  gate message promises a denial it does not deliver.
- **The upgrade certification stops reporting the wrong answer in both directions.** It
  read one tool's matchers where a project may configure four, so a correctly protected
  instance could be reported unprotected and an under-protected one clean. It now reads
  every entry that runs the scope hook and takes the union.

## 2.1.1

**Edition v1.9 (the reckoning edition), unchanged.** A documentation release. No
command, hook, or gate behaviour changes, and the framework document is not edited:
the only executable change is five new test assertions that pin an existing defect
so the release that fixes it cannot ship with stale documentation.

- **Known limitations is now three lists instead of one.** The section carried 29
  bullets as a single undifferentiated wall, so sixteen deliberate design decisions
  read as defects while the genuinely open holes were buried among them. It now
  splits into **design boundaries** (decisions, each with its date and reason),
  **open limitations** (real defects and gaps, each carrying a status line naming
  what closes it), and **upstream conditions** (things this project does not
  control, each naming what would lift it and the check that re-measures it). An
  orientation paragraph carries the count per class. Every pre-existing bullet was
  MOVED, not rewritten: no claim, measurement or workaround changed.
- **Four limitations that were true but undocumented are now listed.** Three are
  routes the session gates do not read and the push-time trunk audit refuses:
  `git rebase` onto a spec branch, `git reset --hard` onto one, and the pathspec
  form of `git checkout`. Each was re-measured for this release with controls in
  both directions: all three put role-path code on the local trunk and all three
  are refused at push, remote untouched. The fourth discloses a false denial that
  is still present: a spec that QUOTES the closing-report template inside a fence
  is refused an ordinary commit, because the detector reads the raw staged diff and
  does not strip fenced blocks. That bullet names the workaround that actually
  works and, explicitly, the plausible one that does not.
- **The list shrinks by fixing, never by editing.** No bullet was deleted or
  softened in this release, and that is now the stated policy for the section. The
  fenced-template bullet above is scheduled to be deleted by the commit that fixes
  the defect, which is the intended shape.
- **An honest positioning note** in the Claude Code-native bullet: the enforcement
  guarantee itself is harness-agnostic, because it lives in git hooks that git runs
  from its own state and travels with the repository. What is Claude Code-specific
  is the ceremony that installs and tailors it, plus the advisory session layer.
- Housekeeping: the opening paragraph of Known limitations no longer restates a
  finding it now links to, and no longer ends by pointing at the section it is
  already inside.

## 2.1.0

**Edition v1.9 (the reckoning edition).** A corrections-and-doctrine release: the
framework document is edited for accuracy and gains one new principle. No command,
hook, or gate behaviour changes.

- The Part 8c upgrade description now names the git-hook boundary explicitly (which
  files a pre-v1.8 upgrade delivers, and the two git settings it turns on) instead of
  a generic description.
- The Known limitations "pathspec hole" is restored to its narrow, original meaning
  (`git commit <file>` only); the nested-repository index hole and the
  `GIT_INDEX_FILE` hole are named as their own, separate limitations instead of being
  folded into it.
- Two references to a private design document that was never published are removed
  from the edition text; the affected passages now name the mechanism directly.
- A stale README bullet claiming the shipped gate messages still promise a denial is
  corrected to match the shipped, advisory wording.
- This changelog's own 1.1.0 entry below gains a one-line note that it was an
  internal milestone, never tagged in this repository.
- **New doctrine (Part 6):** a comparison should assert the size of what it is
  comparing and refuse on zero rather than pass an empty comparison silently, and
  every green result should be labelled with what it is evidence of rather than
  assumed to mean more than it tested.

## 2.0.0

**Edition v1.8 (the boundary edition).** A MAJOR release because the guarantee's
semantics change, not because the mechanism was rewritten: the same hooks refuse the
same things, and what moves is which layer the project calls its guarantee.

- **The guarantee is the push-time trunk audit.** `pre-commit` and `pre-merge-commit`
  keep refusing at commit and merge time, with the same reasons, as early warning inside
  the boundary. The audit at `pre-push` is what stands between unreviewed work and a
  shared trunk. A route past a per-merge hook is a MAJOR in this project's severity
  model rather than a release blocker: the work is refused later than intended, at push,
  rather than not at all. This is the same reclassification v1.7 made for the session
  gates, one layer in, and for the same measured reason.
- **The audit decides by identity and ancestry, never by shape.** Its last shape-decided
  outcome is gone: a merge's parent count no longer decides whether the pre-rule
  exemption applies. Nothing was relaxed, and pre-adoption history keeps the exemption
  every pre-rule merge keeps.
- **`/setlist:retrofit` no longer switches off a hook layer it does not own.** The stamp
  wrote `core.hooksPath` unconditionally, so retrofitting into a project already using
  husky, lefthook or pre-commit disabled that project's own hooks, secret scanning
  included, with no warning. It now refuses before its first write, decides ownership by
  the CONTENT of the hooks directory rather than by its name, and keeps
  `SETLIST_ADOPT_HOOKSPATH=1` as the deliberate override. **If you retrofit into a
  project with an existing hook layer, this release will stop and tell you, where the
  previous one silently continued.**
- **The model bindings in Part 2 are re-verified against the live harness**, with the
  verification date and method recorded in the table.
- **First push to a brand-new EMPTY remote now audits every pushed branch as a trunk
  candidate.** An empty remote has no default branch yet and forges adopt the first pushed
  branch as the default, so the push-time audit cannot tell which pushed ref is about to
  become the trunk and audits them all. The clean trunk pushed on its own passes; a spec
  branch pushed first, or alongside the trunk, is refused, because unclosed feature code
  must not become a remote's default by a raw push. Push the trunk first, or use
  `SETLIST_SKIP_TRUNK_AUDIT=1` for a deliberate exception. This closes a case where such a
  branch was previously allowed while the audit read the local trunk instead.
- **The mandatory Architecture-diagram close field is read from live text only.** A line
  that appears only inside a fenced code block no longer answers it, at any layer including
  the push-time audit, matching how the inventory row and QA verdict are already read.

## 1.1.0

*An internal milestone: this version was never tagged in this repository and shipped as part of 2.0.0.*

**Edition v1.7 (the convergence edition).** The enforcement boundary moves from
the Claude Code hooks to GIT hooks, and one setting changes behaviour you will
notice on day one.

**Read this first: `merge.ff = false`.** The stamp now sets it, alongside
`core.hooksPath`. Merges that used to fast-forward will create merge commits.
This is not cosmetic and it is not optional: a fast-forward merge fires no git
hook at all, so without it a plain `git merge spec/0001-x` walks unreviewed work
onto your trunk past everything else. If you have tooling that assumes
fast-forward merges, this is the change to plan for.

**What moved and why.** The three PreToolUse gates decided what a command would
do by reading the command's text. Across five releases every hardening pass
closed one spelling and the next release found another, because a shell command
can compute its own arguments. Then 1.0.8 died on macOS for a reason that had
nothing to do with command text and allowed everything in silence, while a git
hook on the same machine in the same run was untouched.

So the guarantee moved. `pre-commit`, `pre-merge-commit` and `pre-push` are
stamped into a tracked `.githooks/` directory and git runs them from its own
state, after argument parsing and after `$(...)` is expanded. The PreToolUse
gates remain, are still useful, and are now described as ADVISORY: they warn
before the command runs, which no git hook can do. A new bypass spelling of that
layer is now a MAJOR rather than a release blocker, because the work still
cannot reach the trunk.

**The release rail.** Projects declare how they record a version in a `release`
block in `.claude/sdd.json`: `none` (the default, and the right answer if you
ship nothing yet), `tags`, or `version-file`. `/setlist:checkpoint` grows the cut
ceremony, with approval bound to OUTWARDNESS rather than to versioning.

**Also**: BUILT and PARKED join the spec lifecycle; a Closing report can now
record a criterion that is structurally blocked rather than merely unrun; the
QA-verdict rule was widened after it was measured rejecting 15 of 18 real specs
in a live project; and the edition gained a Known limitations section that says
plainly where the mechanical layer ends, including `--no-verify` and the fact
that the config pointing at your hooks is per-clone.

`/setlist:upgrade` performs all of it and will tell you about `merge.ff`.

## 1.0.9

Edition unchanged (v1.6). **If you are on macOS and running 1.0.8, update now.**
On a Mac, 1.0.8's commit gate and close gate did not deny anything. They did not
crash and they printed no error: they allowed, silently, every commit and every
merge they exist to check. Linux and WSL were never affected. 1.0.7 and earlier
were never affected on any platform.

**The cause was one stray character, and the platform decided whether it
mattered.** Both gates normalise the command they are given through a small awk
program, and in 1.0.8 that program ended with `}\'` instead of `}'`. GNU awk and
mawk, which is what Linux ships, accept the trailing backslash without comment.
The BWK "one true awk" that macOS ships as `/usr/bin/awk` rejects it: syntax
error, exit status 2, nothing written to standard output. The normalised command
therefore came back EMPTY, the test for "is this a command I govern" matched
nothing, and each gate concluded it had nothing to do. An empty read was
indistinguishable from an absent one, and absence read as permission.

That is the same failure this project fixed one layer down in 1.0.8 itself, when
a `jq` that existed but could not run made the gates allow in silence. There the
dependency was broken; here it was merely STRICTER. Both gates now carry the
rule in the file: the lexer's awk program must not end in a backslash, and a
gate whose lexer can fail must not treat lexer failure as a clean parse.

**Nothing else changed.** This is a two-file, two-byte repair plus the comments
explaining it. No new command spellings are recognised, no gate semantics moved,
no checks were added or removed. Everything 1.0.8 closed stays closed.

**How it escaped, stated plainly.** 1.0.8's evidence was real and it was
platform-scoped. Every mechanical leg ran under Linux and GNU awk, where the
defect is invisible by construction, and the release shipped with the macOS leg
listed as an outstanding debt to be watched after the push rather than a gate to
be passed before it. It went red on the first run: 169 of 451 assertions failed
on `macos-latest` while the Linux leg was green. For 1.0.9 that debt is a
blocking pre-publish gate instead of a note, and the suite is now also run
locally under bash 3.2 with BWK awk, the same implementations macOS ships.

## 1.0.8

Edition unchanged (v1.6). An adversarial review of the exact 1.0.7 tree found
nine ways past the gates; all nine are closed here, together with two older ones
that had been deferred. Every one of them was present in v1.0.6 as well, so this
is the release to take from any earlier version.

They turned out to be three defects rather than eleven, which is why they could
be fixed together.

**A ref is identified by the commit it names, not by how it is spelled.** The
gate used to recognise a spec branch by stripping three literal prefixes from
the merge argument. Every other spelling of the same commit read as an ordinary
sync merge and skipped every close check: `heads/spec/0001-x`,
`remotes/origin/spec/0001-x`, another remote's name, a TAG pointing at the
branch, an alias branch, a raw commit id. Worse, for `origin/spec/0001-x` the
strip produced the LOCAL branch name, so a compliant local branch could
green-light a non-compliant remote one: the thing checked was not the thing
merged. The gate now resolves the argument to a commit and asks git which refs
point at it. A spelling nobody has thought of resolves like one everybody knows.

This also closed a documented limitation without anyone aiming at it: merging a
spec branch under a second name was on the known-holes list because an alias is
a different string. An alias points at the same commit, so it is simply governed
now.

**Shell grammar no longer hides the command.** Wrapping a merge in `{ ...; }`,
`if ... then`, `for ... do`, or prefixing it with `!` moved the git verb out of
the position the gate inspects, and all four really did land a merge on the
trunk. Reserved words are stripped at the head of a segment now, in both gates.

**Quoted text is opaque.** The close gate deleted quote characters and kept
their contents, so a commit message that merely mentioned a checkout could
retarget the branch the gate believed it was standing on. The commit gate did
the opposite, deleting whole quoted spans, so quoting the word `git` or `commit`
deleted the word it matches on, and an odd number of quote characters in
ordinary prose swallowed the real command. Neither treatment could serve both
gates. A quoted span of one shell-safe word (a branch name, a binary, a
subcommand) is now kept as that word, and anything longer becomes a single inert
token that cannot supply a command or split a line. Escaped quotes are
understood, so the ordinary way of writing a contraction no longer confuses the
scan.

**Two smaller ones.** A `.claude/sdd.json` that is valid JSON but not a single
object (a top-level array, or two documents in one file, which a half-merged
config produces) silently disabled the trunk rule in both the close gate and the
scope hook; both now require one object. And the 1.0.7 upgrade check for
"are the gates wired" matched the hook filename anywhere in your settings, so
gates moved to the wrong hook event, or given a matcher that never names the
tool they govern, certified as a complete refresh. It checks the event and the
matcher now.

## 1.0.7

Edition unchanged (v1.6). Two more bypasses closed, both in code 1.0.6 added,
both found by an independent review of the shipped release, and both reachable
by typing something ordinary. If you are on 1.0.6, this is the upgrade to take.

**Wrapper flags that take a separate value no longer strand it.** 1.0.6 taught
both gates to look past a wrapper like `nice` or env. It stripped the wrapper
word and then stripped flags one word at a time, which is fine for a flag that
carries its own value (`stdbuf -o0`) and wrong for one that does not: in
`nice -n 5 git merge --no-ff spec/0001-x`, the `5` was left sitting at the
front of the command, the gate no longer recognised the line as starting with
git, and it was never judged at all. `env -u VAR git merge ...` went the same
way. A flag is now consumed together with the value that follows it, with one
exception that matters: the command word itself is never swallowed, so a
merge run through env with the environment cleared keeps its git.

**Discarding working-tree changes no longer looks like switching branches.**
`git checkout` is two commands sharing a name. With a branch it switches; with
a path it throws away local edits and switches nothing. The gate recorded the
argument as a branch either way, so `git checkout -- . && git merge --no-ff
spec/0001-x` concluded the merge would run on a branch named `.`, decided that
was not your trunk, and skipped every check. Discarding changes before a merge
is something people and agents do constantly, so nobody had to be trying. The
gate now tells the two apart: a real branch is tracked, an existing path leaves
the branch alone, anything after `--` is a path by definition, and an argument
that is neither refuses rather than guessing. `git restore` was never affected
and `git switch` needs none of this, because switch only ever takes a branch.

Both classes are now generated corpus axes in the test suite rather than
example cases, so they stay closed. The suite also checks that every shipped
skill's frontmatter parses, after `design-surface` shipped from 1.0.0 through
1.0.6 with an unquoted colon in its description: at runtime that skill loaded
with all of its metadata silently dropped, and the release gate that was
supposed to catch it had been pointed at the wrong manifest.

**Staging is more than `git add`.** The commit gate refuses a command that
writes the index and commits in one step, because it decides before the command
runs and would otherwise scan an index that does not hold your content yet. It
recognised `add`, `rm` and `mv`. Everything else that writes the index went
through, so `git stash pop && git commit -m x` and
`git restore --staged . && git commit -m x` committed content nothing had
scanned. `git stage`, a plain synonym for `add`, was missing too. The full
set is now recognised, and it is a generated corpus dimension checked against the
gate's own list, so the next verb cannot go missing quietly.

**A single `&` separates commands.** The gates split a command line on `&&`,
`||`, `;`, `|` and newlines, but not on a lone `&`, which backgrounds what came
before it and starts something new. So `echo hi & git merge --no-ff spec/0001-x`
was read as one command beginning with `echo`, and the merge was never judged.
`&&` is still one separator, not two, and an `&` inside a redirection such as
`2>&1` still is not one.

**A pathspec checkout is not a branch switch, even with a branch in front of
it.** 1.0.7 already handled `git checkout -- .`. It did not handle
`git checkout other-branch -- src/file`, which also restores files and switches
nothing: the gate recorded a switch that never happens and judged the next merge
against the wrong branch. The test is now the `--` separator itself, which is
what git uses to tell its own two commands apart.

**A closed spec's number cannot be reused to carry unreviewed work.** Every
close check reads the spec file as it stands on the branch being merged, which
settles what the artifacts say but not who wrote them. A branch cut from the
trunk after spec 0001 closed inherits that spec, Closing report and all, so a
branch named `spec/0001-anything` could merge arbitrary changes with no
artifacts of its own and pass every check. The gate now requires the branch to
have modified its own spec file. Writing the Closing report into the spec is
what closing a spec is, so an honest close is unaffected, including the common
case of planning a spec on the trunk and closing it on the branch.

**Upgrades check that the gates are actually wired.** `refresh-instance.sh`
verified your hook FILES were current and, separately, that the entries present
in `.claude/settings.json` were well formed. It never checked the gates were
there at all, so an instance with both gate entries deleted was reported as a
complete refresh, exit 0, with a note that the refreshed gates would bind from
the next session. They would never bind. It also claimed hooks it does not own:
a hook of yours living in `.claude/hooks/` with no timeout was reported as a
Setlist entry and produced an upgrade that could never be completed, because
the fix it demanded was editing your own file. Ownership is now by name.

## 1.0.6

Edition unchanged (v1.6). Two bypasses closed, both found by review of 1.0.5,
one of which fired on an everyday command.

**`git checkout -` no longer walks past the close gate.** The gate tracks
which branch each part of a command line runs on, so that a compound like
`git checkout main && git merge --no-ff spec/0001-x` is recognised as a close.
It read the branch name as the first argument that was not a flag, and `-` is
a flag as far as that reading goes, so it was skipped: the gate believed the
merge was still running on the spec branch, which is a case it deliberately
allows. `git checkout -` right after `git checkout spec/0001-x` is how a
person and an agent both return to the trunk, so this was reachable without
anyone trying. The gate now resolves `-` and `@{-1}` (it runs before your
command, so the previous branch is still there to resolve), and if it cannot,
it refuses rather than assuming the merge is harmless.

**Wrapper prefixes no longer escape either gate.**
`command git merge ...`, `env git merge ...`, `nice`, `nohup`, `exec`, and a leading `VAR=value`
assignment all reached the trunk unchecked, and `command git commit -am x`
walked past the commit gate the same way. Both gates now strip those prefixes
before deciding whether a command is one they govern. That list is not a claim
of completeness and cannot be one; the trunk audit is the designed catch for
the wider family, because it reads what ended up in your history and does not
care how the command was spelled.

**The two layers are now documented as one story.** Known limitations
previously described the Bash escape hatch as a file-writing route, without
saying that running git through another interpreter (`sh -c '...'`, a
backtick) is the same boundary, and the sideways-routes list did not mention
merging a spec branch under a second name. Both are named now, each is
cross-referenced to the trunk audit as the thing that catches it, and the test
suite pins the pairing: the interpreter forms pass the gate AND their outcome
is caught by the audit. The audit's opt-in status is stated plainly in the
same place, because until you install it the hooks are the only enforcement
running, and the hooks are the layer that can be spelled around.

## 1.0.5

Edition unchanged (v1.6). A release about how releases are checked, and one
substantial fix that its own new checking found at a scale no review had.

**A merge into your trunk can no longer hide behind the shape of the command
line.** 1.0.4 read the merge's arguments from the text after the LAST
occurrence of the word `merge`. Two consequences, both live: a compound like
`git merge --no-ff spec/0001-x && git merge main` discarded the first merge's
arguments entirely and passed with no close condition checked, and any commit
message containing the word, `-m "improve merge of main"`, displaced the real
arguments and did the same. The second is the serious one, because it fires on
ordinary usage with no intent at all.

The gate now splits the command line on its connectors and judges each segment
on its own, tracking which branch each segment runs on, and reads a merge's
arguments from the FIRST merge token in its own segment. A generated corpus
found 144 spellings of this class; all 144 now deny. The same change removed
an over-denial nobody had reported: `echo git merge spec/0001-x` was denied
though nothing merges. The commit gate received the same treatment, which
fixed the same shape of over-denial there.

**A trunk audit, advisory.** `scripts/trunk-audit.sh` reads your trunk's
history and reports any commit that put code into it outside a closed spec.
It answers a question no command parser can answer correctly, because a shell
command can compute its own arguments while history simply is what it is. It
catches by construction what a parser misses: chained merges, a branch renamed
to hide it, cherry-picks, tags, the merge button on your forge. Nothing calls
it automatically in this release, it gates nothing, and a finding blocks
nothing; run it yourself when you want to know. It was validated against 148
commits of real project history before shipping.

**The trunk audit can run at push time, if you want it to.** A sample git
`pre-push` hook ships alongside the audit. Copying it into `.git/hooks/` makes
the audit run at the last moment your history is still private, which is also
the only place a local hook can notice work that arrived through your forge's
merge button. It refuses the push rather than passing if it cannot find its
own tool, because a check that could not run has not passed. Nothing installs
it for you, and it is not part of the protocol.

**Generated tests, not just written ones.** The suite now generates its
adversarial inputs rather than enumerating them, for both the close gate and
the commit gate, and asserts the inverse in each case so a gate that denies
ordinary work fails too. Every deliberate limitation in Known limitations is
now either pinned by a test or recorded as unassertable with the manual
procedure that would check it, and the release tooling refuses to publish when
those two lists disagree.

## 1.0.4

Edition unchanged (v1.6). Fixes two defects introduced by 1.0.3 itself, both
found by review of the shipped tree.

**A trunk merge that names a real, non-spec branch is allowed again.** 1.0.3
denied every merge into your trunk that did not literally name a `spec/` or
`chore/` branch. That caught the case it was aimed at, but it also denied
`git merge origin/main`, release branches, and upstream syncs, none of which
are spec closes. Worse, `git pull` achieved the identical result and was never
gated, so the denial added friction without adding safety. The gate now
separates the two cases: a merge argument that resolves to a real ref is a
sync or an integration merge and passes, while forms whose target cannot be
read from the command at all (a shell variable, `-`, `@{-1}`, `FETCH_HEAD`, a
bare commit SHA) are still denied, because the close conditions cannot be
checked against a branch the gate cannot identify.

Related: the gate now reads only the arguments that follow `merge`. A compound
like `git checkout spec/0001-x && git merge main` previously had the spec
branch read off the `checkout` and gated as though it were being merged.

**The upgrade's settings check no longer misjudges your settings file.** 1.0.3
introduced a check that your `.claude/settings.json` carries the current hook
wiring, and it inspected the file as text. Two consequences, both reported from
real use: a project's own hook with no timeout (a formatter, say) produced an
INCOMPLETE that no edit to Setlist's wiring could clear, since the fix it
demanded was editing an unrelated hook; and because the count was per line
rather than per entry, a minified settings file could pass with hooks that had
no timeout at all. The check now reads the file as JSON, considers only the
four entries whose commands point into `.claude/hooks/`, ignores every hook you
added yourself, and names the exact entries that need attention. A settings
file that does not parse is reported as unreadable rather than assumed clean.

Also: the hook timeout unit is now verified live rather than assumed. It is
seconds, and a hook that exceeds it is cancelled while the tool call proceeds.
Both directions are recorded in the close gate's header.

## 1.0.3

Edition unchanged (v1.6). A hardening release: every fix is a change to what a
gate does when it cannot evaluate its own question.

- The close gate denies a merge into the trunk whose branch it cannot
  identify, instead of allowing it. Previously `git merge $BRANCH`,
  `git merge -`, `git merge @{-1}`, `git merge FETCH_HEAD`, and merging a raw
  commit SHA all reached the trunk with no close condition checked.
- The trunk rule covers every tool that writes a file. `NotebookEdit` was
  outside the matcher, so notebook changes landed on the trunk untouched. The
  hook also reads `notebook_path` as well as `file_path`, and denies a write
  event carrying neither.
- Every stamped hook entry carries an explicit timeout. A hook the harness
  cancels is a gate that did not run, and the close gate re-runs your full
  suite.
- `git rm` and `git mv` join `git add` as denied stage-and-commit compounds:
  all three write the index while the command runs, after the gate has already
  read it.
- Every silent pass inside a hook now carries a written justification, and the
  test suite fails if one appears without it.

Documentation: a minimum Claude Code version (2.1.193), and three additions to
Known limitations covering timeout cancellation, hooks running without your
interactive PATH, the sideways routes to the trunk that the close gate does not
parse, and the staged-content scans reading vendored code and fixtures.

## 1.0.2

Edition unchanged (v1.6). The upgrade path learns direction.

- `.claude/sdd.json` records the plugin version that stamped the project,
  written at stamp and at every refresh.
- The refresh refuses to move a project backwards, and refuses when it cannot
  determine either version rather than guessing. It reports by default and
  writes only with `--apply`, so a file you customised is surfaced before
  anything overwrites it.
- `/setlist:upgrade` and `/setlist:validate` state which plugin version they
  are operating from and compare it against the newest version in the plugin
  cache, because a session binds its plugin tree when it starts. If a newer one
  has arrived, they say so and refuse to refresh until the session restarts.
- The close gate stopped denying compliant merges: it found the end of the QA
  Pass 1 block by looking for the text "QA Pass 2" anywhere in a line, so a
  report whose QA-1 notes mentioned QA Pass 2 in passing had its verdict cut
  out of the block.

## 1.0.1

Edition unchanged (v1.6). Three fail-open fixes and the test suite.

- The gates deny rather than allow when `jq` is missing, and the session says
  so at startup.
- The scope hook canonicalises paths, so `./src/x.js` no longer reached the
  trunk by spelling.
- Both Bash gates tolerate the ways a git command can be written; a quoted
  branch name previously disabled the close gate outright.
- A hook test suite runs on Linux and macOS on every push.

## 1.0.0

The first Setlist release, carrying framework edition v1.6.
