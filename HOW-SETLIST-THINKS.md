# How Setlist thinks

This is the short account of Setlist for someone deciding whether a team should use it, and the
sections before "How it holds, in detail" take about ten minutes to read. That last section is the
reference a reader opens when a refusal needs explaining. The [README](README.md) says how to start,
and [`setlist.md`](plugin/setlist.md) is the protocol itself, which nobody needs to read in order to decide.

## The problem it answers

An agent that writes code is fast, and the bottleneck moves to the person directing it. What limits
you is no longer how quickly code appears. It is how much of it you can review before the next
thing is built on top of it. A process helps only if it survives the moments when nobody is
watching: a long session, a compacted context, a model swapped mid-feature, a teammate's clone, a
Friday afternoon. Instructions an agent is asked to follow do not survive those moments reliably.
They are text in a context window, and a context window forgets, summarises and reinterprets.

Setlist moves the part of the process that must hold out of the conversation and into the
repository. There git enforces it, whether or not anyone remembers it.

## Why the discipline lives in git

The first versions of Setlist enforced the process inside the Claude Code session. Hooks read each
shell command and denied the ones that would skip a step. Every release closed one spelling of a
bypass and the next release found another. A shell command can compute its own arguments, so
the set of spellings has no end. Then the command parser failed on one platform for a reason that had
nothing to do with commands. It failed open and allowed everything, while a git hook on the same
machine in the same run was untouched.

A git hook runs after the shell is done: git has already
parsed the arguments, resolved the refs and decided what the operation is. A merge is a merge
however it was typed. So the guarantee lives in hooks that git runs from its own state. They are
stamped into a tracked `.githooks/` directory, so they are versioned, reviewed in diffs and present
in every clone. They hold under Claude Code, under another agent, or under no agent at all.

The session layer stayed, as advice, which is what it could truthfully be. A scope hook tells the agent when a write lands somewhere the active spec does not cover. A
re-grounding hook points a new or resumed session at the current state. A Stop hook nudges a
session not to end with a spec change unstaged. And one deny stops an obvious spelling of switching
the git hooks off. Advice persuades; hooks refuse.

## What a spec is

A spec is a short file under `specs/` that says what one piece of work will do and what it will not
do. It also says how anyone will know the work is done: acceptance criteria a person can check. You
approve it before code is written. It declares the files it owns (`Owns:` lines), which is how the
hooks tell work that belongs to it from work that wandered in.

One spec is active at a time in a checkout, by design: the tooling could do otherwise. Ten features built in parallel are not ten times the progress if you can review two.
Across a team, two people can each run a spec on their own branch, and the audit keeps them apart.
Disjoint `Owns:` sets close in any order. Overlapping ones are refused at the second close until its
branch carries the first close's change.

The spec is also the memory. A decision that is not in the spec or its plan has not been handed
over. A model's reasoning does not travel from one session to the next, and the file does.

## What a close is

A close is the merge that brings a spec's branch to the trunk. It is made with `--no-ff`, so that it
is a merge commit git can judge. Before git merges it, `/setlist:checkpoint` runs the close
checklist. The checklist covers the gates the project declared (its tests, its type-checker, its
build) and a Closing report in the spec with the first QA pass written down. It also covers a review
by a second model in a fresh context. That model reads the branch's diff against the spec's criteria
and reports every finding with a file and a line. You fix what it finds, and it reads again. After
two rounds the call is yours, recorded as yours. The second QA pass is always yours: you use the
feature and check at least one criterion by hand.

Then git decides. The merge hook refuses a close that brings feature code without closing a spec. At
push the trunk audit walks the history again, from the commit the instance adopted the rules. It
refuses anything that reached the trunk without a closed spec's lineage. The audit reads history,
whatever command produced it. So it sees work that arrived by a renamed branch, a cherry-pick or the
forge's merge button.

## The four levels

You adopt Setlist in levels, and each level refuses something the one before cannot.

- **The git hooks**, in every clone. `pre-commit` and `pre-merge-commit` refuse a merge, and
  `pre-push` a push, whose history skipped the process; a commit straight onto the trunk passes at
  commit time and is refused at push. This level carries the guarantee, and it works for one
  developer with one clone.
- **The forge check**, for a team. CI asks the same questions on every pull request, about the merge
  the button would make, in a place no committer's clone controls. It governs the merge button only
  where the trunk requires it, beside a review and, where the set stamps an ownership file,
  code-owner review. Added to a repository alone (`/setlist:retrofit --forge-only`), it asks no
  spec question: it scans, runs the push gate and reports the protection, and nothing runs at a
  commit or a push. `/setlist:retrofit` with the solo answer grows it to the solo set in one step.
- **The session layer**, optional. Advice inside Claude Code: the scope warning, the re-grounding
  pointer, the Stop nudge, the one deny. It refuses nothing the git hooks do not also refuse.
- **Custody**, the question of who may approve a spec. One answer is a signing key, which is only as
  strong as where it lives. The other is the forge's required review, which needs no key and rests on
  the forge's account security.

## The threat model, in short

Setlist is a discipline control for cooperating use. It is no security boundary, and it says so
before you install it. The line between them: a git hook can refuse what git hands it,
and it cannot refuse what never reaches it.

What never reaches it, in the groups the full list uses:

- **The escapes.** `--no-verify` and Setlist's own `SETLIST_SKIP_HOOKS=1` skip the git hooks. They are
  deliberate acts with obvious names. The forge check has neither, and it is the answer.
- **The clone.** Hooks are per-clone configuration. A fresh clone is unprotected until it is armed.
  Another hook manager can point git elsewhere on install. A branch that never carried Setlist runs
  no hook when it is checked out. The session start reports a disarmed clone, and the forge check
  does not live in a clone at all.
- **The forge.** The forge check judges what the forge exposes when it runs: the protection as it
  stands now, and the pull request's own copy of the check. It is as strong as the trunk's rules.
- **Declarations.** An `Owns:` line and a signed approval are claims. The hooks verify that they are
  present, consistent and signed, and never that they are true.
- **Deliberate evasion.** A committer who crafts history to pass the audit can. Some routes are
  closed and the rest are named: a chained merge, five sideways commands, and a merge that edits a
  file outside its conflicts, which the audit reports.
- **The harness.** A scope or Stop hook that times out is advice missed. The bypass deny blocks a
  command when it cannot run, from the Claude Code build the [compatibility table](plugin/setlist.md#compatibility-the-dated-table)
  names. A session killed from outside fires
  no Stop.

Each item is stated in [LIMITATIONS.md](LIMITATIONS.md) as a fact about git, the forge or the
harness. Each comes with the date it was decided, the reason, and what to do. The list is tested:
every release's own adversarial review drives the shipped bytes with these routes as its brief. A route it finds is fixed before the release ships, or it is named as the boundary of
a new capability. A release never grows the list for any other reason.

## What it costs

Setlist is invasive by design. It stamps hooks, a workflow and a few documents into your repository,
and it changes how merges are made (`--no-ff`, always). It asks for approvals, for answers to parked
questions and for the second QA pass. It will not ship ten things in parallel for you to review
later. If you want the agent to run ahead of you, it is the wrong tool.

Session zero is the first cost. In ordinary mode, for one deployable, it asks one round of at most 15 numbered
items, with every default shown before it is taken. A default it finds it needs while writing is shown and
asked then, before it is written. On a three-party idea in deep mode, measured on 2.21.0 (tenants, landlords
and contractors, two deployables, solo), it took nine rounds of questions, 96 numbered items, one further
question and 18 minutes 45 seconds; on 2.18.0, with a team and three deployables, ten rounds, 106 items, 13
questions and 27 minutes 11 seconds. Your own answering time is not counted.

You can see what it would do before paying any of that. `/setlist:retrofit --observe` reads an
existing repository's last fifty merges and prints every one the trunk audit would have refused,
installing and writing nothing. On a repository you already run it on, `/setlist:upgrade` prints the
same reading, as a delta between the audit you have and the new one, before anything is replaced.

It can be taken out again: `/setlist:remove` runs the unstamp script, which removes what the stamp wrote and you did not change, and names everything else.

## How it holds, in detail

The README's first table says what Setlist refuses and where. This section is the reference behind it: what each layer reads, what each upgrade delivered, and how to take Setlist out again.

The guarantee lives in git hooks, which git runs from its own state after the shell is done. So it travels with the repository. A merge that brings feature code to the trunk without closing a spec or recording a chore is refused in your clone. The forge check asks the same questions on the pull request. It refuses a spec claim the trunk does not carry and a close that touched files its spec does not own (not when the check is added alone, which asks no spec question). The audit's codes name every verdict it prints. A git call that the audit or a commit-time hook depends on is refused by name when it fails, so a check that read nothing never passes as clean. You adopt it in levels, in this order:

| Level | Who needs it | What it refuses |
|-------|--------------|-----------------|
| **The git hooks** (`pre-commit`, `pre-merge-commit`, `pre-push`) | Everyone, in every clone | A merge or a push whose history skipped a spec; a commit straight onto the trunk is refused at push |
| **The forge check** | A team | The pull request's merge, where the trunk requires the check beside a review |
| **The session layer** | Optional | Nothing: it warns the agent, and its one deny nudges |
| **Custody** | Whoever approves specs | A build whose spec approval is missing or drifted (a key, or the forge's review) |

Every instance carries a `verify` skill. Claude Code asks for a skill of that name before a commit, and this one runs your gate command and reports what it printed. It persuades the agent and refuses nothing, and the git hooks refuse whether or not it ran. For Claude Code's `/code-review`, Part 7 carries a `REVIEW.md` snippet you can copy to your repository's root; Setlist stamps none. The model probe runs the binary, the setting sources and the plugin tree of the session that calls it, and its first line names the binary and how it was found. The forge check reads no credential: the stamped workflow asks the forge and hands it the answers.

The secret scan refuses the key shapes the common providers publish, a connection string carrying a password and a high-entropy literal on a secret-named key. A reference to a secret passes when its parts read as names; one with a part that reads as a literal is refused as a literal. A part reads as a literal when a letter meets a digit in it four times or more, or when it is sixteen characters or more and the scan would refuse it standing alone as the value. A value whose parts read as names is still refused when, read whole and sixteen characters or more, it holds two lone lowercase letters (a lowercase letter with a capital or a digit on each side), six places where a letter meets a digit, one lone lowercase letter and three such places, or, with no digit, one lone lowercase letter and two capitals side by side. The value is what follows the assignment, also when a type or a closing bracket stands between the name and the operator, and so does a `?` or `!` before the colon. The key is read from its last twenty-four characters, so a secret word with an environment suffix is read, and the value is also read after an array size, an accessor block, a quoted name as the first argument of a call and a comma, a Go list of names, a type with a comma inside angle brackets, an opening triple quote, and on the next line when a keyed line ends in a backslash. It knows Slack's app-level token, its refresh token and its webhook address, reads a URL whose username carries an at sign to its password, and ends an unquoted value at a carriage return. The em-dash scan is a switch, `scans.emdash` in `.claude/sdd.json`, off unless the stamp's answer turns it on. The bypass deny also reads the PowerShell tool's commands with the same bash lexer, so a PowerShell spelling it does not know passes it. Every decision the push layer takes is one numbered row of the trunk table, `scripts/trunk-table.md`, and `pre-push` prints the rows each push took. The stamp records the trunk you merge onto, and the stamp refuses a role it cannot own. The git hooks and the trunk audit refuse a role that names no directory (`""`, `.`, `./`, `/`), naming the file, the key and the role. The hook set is delivered as one, by the stamp and the upgrade alike, to every worktree. The hooks and the scripts read every name whole, a name git quotes or one carrying a newline included, and every printed value is bounded by its kind, so no control byte reaches your terminal raw.

```mermaid
flowchart TD
  subgraph clone["run by git from core.hooksPath, in your clone"]
    precommit[".githooks/pre-commit"]
    premerge[".githooks/pre-merge-commit"]
    prepush[".githooks/pre-push"]
    lib[".githooks/setlist-hook-lib.sh"]
  end
  subgraph forge["run by CI on the pull request, in no clone the committer controls"]
    workflow[".github/workflows/setlist-forge-check.yml"]
    check[".claude/hooks/forge-check.sh"]
  end
  audit[".claude/hooks/trunk-audit.sh"]
  sdd[".claude/sdd.json"]
  record[".claude/status.json"]
  remote["the remote: the declared trunk and its spec branches"]
  lib -->|"reads the trunk and the role paths"| sdd
  precommit -->|"sources the predicates"| lib
  premerge -->|"sources the predicates"| lib
  prepush -->|"sources the predicates"| lib
  check -->|"sources the same predicates"| lib
  audit -->|"sources the same predicates"| lib
  lib -->|"reads which specs this change closes"| record
  prepush -->|"reads the trunk's live head (ls-remote)"| remote
  prepush -->|"gates the push on its exit status"| audit
  workflow -->|"runs forge-check.sh --base --head"| check
  check -->|"runs it over the merge in a scratch clone"| audit
  audit -->|"walks the trunk against it"| record
```

What the arrows assert: every refusal between unreviewed work and a shared trunk comes from `.githooks/pre-commit`, `.githooks/pre-merge-commit`, `.githooks/pre-push` through `.claude/hooks/trunk-audit.sh`, or `.claude/hooks/forge-check.sh`. All four source one set of predicates in `.githooks/setlist-hook-lib.sh`. `pre-push` reads the declared trunk's live head and the remote's spec branches once per push, and the claim refusals judge against that read. Two reads stay out of the figure. The forge check also reads `.claude/sdd.json` at the head. The scope hook, `.claude/hooks/scope-hook.sh`, reads the trunk and the role paths there too, a read that ends in advice and never in a refusal.

The trunk audit runs at every push that carries the trunk and on every pull request (not where the forge check is added alone, which runs no audit). It reads history rather than commands, so it sees work that arrived through a renamed branch, a cherry-pick or the forge's merge button. An audit that dies by a signal or a crash, or ends without the line that counts what it audited, is refused at push and at the forge check as an audit that could not run, never as a history violation. A push to a branch the remote holds as a symbolic ref onto the trunk is audited as a push of the trunk, and a deletion through it is refused, because the remote would delete the trunk itself. It walks from the trunk audit's baseline, which `/setlist:upgrade` records in `.claude/sdd.json` where an instance's history predates its hooks. The audit record under `.git/setlist/`, the trunk audit's record of commits audited clean in this clone, lets a later push of the trunk judge only what it has not read before; a fresh clone, or a change to anything in the record's key, reads the whole frame once. Refused merges complete the way the message says, at push as at commit. The armed check reports at session start when `core.hooksPath` or `merge.ff` is off, and names the file when an included file or a worktree config sets the hooks path, and the stamp refuses a bad answer by name. On a checked-out branch without `.claude/sdd.json`, `pre-commit` and `pre-merge-commit` exit in silence, and `pre-push` reads the pushed commits' own, and, for a pushed tip that carries none, the copy of the trunk commit it leaves from, and refuses by name (`SLH-CONFIG-REMOVED`) a push that would delete the file from a branch the remote carries it on, and (`SLH-CONFIG-UNREAD`) such a push over a remote tip this clone does not hold, until that branch is fetched. A branch without `.githooks/` runs no hook. Another hook manager (husky, lefthook, pre-commit) is chained, its hook running beside Setlist's verdict.

An octopus onto the trunk is refused by name. The hooks and the audit read history with replace refs and grafts ignored, so they judge the commits a push sends. A failed read of HEAD is refused by name at commit and merge time. Every code the hooks and scripts print is listed with the first sentence of a message that prints it and that message's Next line, in the refusal index, Appendix D of `setlist-operations.md`, generated from the shell that ships; the scripts refuse under codes of their own, `ST-` for the stamp, the refresh and the other scripts, `MP-` for the model probe and `FC-` for the forge check, and a script run from an incomplete plugin tree says to reinstall; it is in the plugin, and in a project's own copy of the edition since v1.26. The last line Setlist prints on a refused commit, merge or push says where it is. On a first push to an empty remote, `pre-push` audits the trunk the instance declares and names every other pushed branch it did not audit. A committer who crafts merges to evade the audit can, and those routes are the Known limitations. Every release passes a dogfood gate: a fresh agent given only this repository takes a small application from an empty directory to a merged, twice-QA-passed feature. The suite behind the CI badge drives every hook through fixture repositories on Linux and macOS at every push, and its platform smoke on Windows.

Before its first write, the stamp refuses a repository whose hooks could not read it: a directory it writes that exists under another spelling on a filesystem that folds case, or a role that is a case variant of a path it owns, and it names the rename. Before their first write, the stamp and the refresh also ask every directory they write into, and refuse with nothing written when a link stands on the way, a file stands where a directory goes, a directory refuses writes, or git would read a value of `core.hooksPath` or `merge.ff` over the one they write (from a worktree config, an include, a second value in the clone's config, or the environment); each cause is named, with one Next line. The stamp writes the git config last and reports the boundary ARMED only after both settings read back.

To take Setlist out of a repository, the unstamp script (`scripts/unstamp.sh`) prints what it would remove and asks first. It removes the stamped files you did not change, names every one you did and leaves it, leaves by name a file that one you kept still runs (and what that file runs in turn), keeps `specs/` and the status record, removes the trunk audit's record of commits audited clean under `.git/setlist/`, and restores `core.hooksPath` and `merge.ff` where the stamp recorded them (a recorded hooks path that names the `.githooks/` it removes is unset instead). Where a repository has no record of its stamp, it reads a list of the bytes every release delivered, so it removes only what a release wrote.


### What each upgrade delivered

The long commands, `/setlist:checkpoint`, `/setlist:upgrade` and `/setlist:validate`, keep each `SKILL.md` under 20,000 bytes. They read their rarely needed sections from `references/` files beside it, so the steps a flip and a close depend on survive a long session's compaction. The upgrade to 2.21.0 delivers the hook set as one and replaces the edition's three files: from it an upgrade leaves no backup of a file you never changed, a second upgrade writes nothing and says so, a stamp or an upgrade that stops says what stopped it, the remove reads what older releases wrote, and the printed lines it reworded fit 160 columns; it migrates nothing in your own files. The upgrade to 2.20.0 delivers the hook set as one, asks for the Driver handle where none is declared, refuses at the first commit an instance whose roles name no directory until the entry is replaced (its report names such a role first), and migrates nothing in your own files; an instance stamped before it reads as the full set. A solo set or a forge check alone is stamped by 2.20.0 or newer, and the stamp records its version, so an older plugin refuses to refresh it as a move backwards. The upgrade to 2.19.0 delivers the hook set with every refusal ending in its Next line, replaces the edition's three files, and migrates nothing in your own files. The upgrade to 2.18.0 delivers the refusal line and the audit record with the hook set, replaces the edition's three files with Appendix D among them, and migrates nothing in your own files. The upgrade to 2.17.0 delivers the hook set as one, the trunk audit and the forge check, writes `scans.emdash: true` where your instance had the em-dash scan, offers the PowerShell matcher and the changed golden rules for you to take or decline, and migrates nothing in your own files. On an instance, `/setlist:upgrade` prints the observe reading as a verdict delta between the audit you have and the new one, both ways, before anything is replaced. The upgrade to 2.15.0 migrated nothing, and the plugin version it records is what puts the two push refusals in force, so a branch cut before it is not asked until it merges the trunk. The upgrade to 2.14.0 migrated nothing either: its new header lines and settings keys are read only where present.

## Where to go next

- The [README](README.md): install, the operating loop, the commands.
- [LIMITATIONS.md](LIMITATIONS.md): every boundary in full.
- [`setlist.md`](plugin/setlist.md): the protocol, which the plugin's commands, skills and templates bind.
