# How Setlist thinks

This is the short account of Setlist for someone deciding whether a team should use it, and the
sections before "How it holds, in detail" take about ten minutes to read. That last section is the
reference a reader opens when a refusal needs explaining. The [README](README.md) says how to start,
and [`setlist.md`](plugin/setlist.md) is the protocol itself, which nobody needs to read in order to
decide.

## The problem it answers

An agent that writes code is fast, and the bottleneck moves to the person directing it. What limits
you is no longer how quickly code appears. It is how much of it you can review before the next
thing is built on top of it. A process helps only if it survives the moments when nobody is
watching: a long session, a compacted context, a model swapped mid-feature, a teammate's clone, a
Friday afternoon. Instructions an agent is asked to follow do not survive those moments reliably.

Setlist moves the part of the process that must hold out of the conversation and into the
repository. There git enforces it, whether or not anyone remembers it.

## Why the discipline lives in git

The first versions of Setlist enforced the process inside the Claude Code session. Hooks read each
shell command and denied the ones that would skip a step. A shell command can compute its own
arguments, so the set of spellings to deny has no end.

A git hook runs after the shell is done: git has already parsed the arguments, resolved the refs and
decided what the operation is. A merge is a merge however it was typed. So the guarantee lives in
hooks that git runs from its own state. They are stamped into a tracked `.githooks/` directory, so
they are versioned, reviewed in diffs and present in every clone. They hold under Claude Code, under
another agent, or under no agent at all.

What stays in the session is advice. A scope hook tells the agent when a write to feature code or
tests lands on the trunk; on any other branch it says nothing. A re-grounding hook points a new or
resumed session at the current state. A Stop hook nudges a session not to end with a spec change
unstaged. And one deny stops an obvious spelling of switching the git hooks off.

## What a spec is

A spec is a short file under `specs/` that says what one piece of work will do and what it will not
do. It also says how anyone will know the work is done: acceptance criteria a person can check. You
approve it before code is written. It declares the files it owns (`Owns:` lines). The audit compares
overlapping closes by them, and reads a close that lands as one commit file by file against them. A
`--no-ff` close is judged by the spec it closes, so an undeclared file in it passes the audit, and the
review is where to catch it.

One spec is active at a time in a checkout, by design. Ten features built in parallel are not ten
times the progress if you can review two. Across a team, two people can each run a spec on their own
branch, and the audit keeps them apart. Disjoint `Owns:` sets close in any order. If two specs own
the same file, the second must merge the trunk before it can close.

The spec is also the memory. A decision that is not in the spec or its plan has not been handed
over. A model's reasoning does not travel from one session to the next, and the file does.

## What a close is

A close is the merge that brings a spec's branch to the trunk. It is made with `--no-ff`, so that it
is a merge commit git can judge. Before git merges it, `/setlist-sdd:checkpoint` runs the close
checklist. The checklist covers the gates the project declared (its tests, its type-checker, its
build) and a Closing report in the spec with the first QA pass, an automated check of each
criterion, written down. It also covers a review by a second model in a fresh context. That model
reads the branch's diff against the spec's criteria and reports every finding with a file and a
line. You fix what it finds, and it reads again. After two rounds the call is yours, recorded as
yours. The second QA pass is always yours: you use the feature and check at least one criterion by
hand.

Then git decides. The merge hook refuses a merge that brings feature code to the trunk without
closing a spec or recording a chore. At push the trunk audit walks the history again, from the
commit the instance adopted the rules. It refuses feature code that reached the trunk without a
closed spec or a recorded chore, a small change to no product behavior that takes one line in
`specs/STATUS.md` instead of a spec. The audit reads history, whatever command produced it. So it
sees work that arrived by a renamed branch, a cherry-pick or the forge's merge button.

## The four levels

You adopt Setlist in levels, and each level refuses something the one before cannot.

- **The git hooks**, in every clone. `pre-commit` and `pre-merge-commit` refuse a merge, and
  `pre-push` a push, whose history skipped the process; a commit straight onto the trunk passes at
  commit time and is refused at push. This level carries the guarantee, and it works for one
  developer with one clone.
- **The forge check**, for a team. CI asks the same questions on every pull request, about the merge
  the button would make, in a place no committer's clone controls. It governs the merge button only
  where the trunk requires it, beside a review and, where the set stamps an ownership file,
  code-owner review. Added to a repository alone (`/setlist-sdd:retrofit --forge-only`), it asks no
  spec question: it scans, runs the push gate and reports the protection, and nothing runs at a
  commit or a push. `/setlist-sdd:retrofit` with the solo answer grows it to the solo set in one step.
- **The session layer**, optional. Advice inside Claude Code: the scope warning, the re-grounding
  pointer, the Stop nudge, the one deny. The guarantee does not rest on it.
- **Custody**, the question of who may approve a spec. One answer is a signing key, which is only as
  strong as where it lives. The other is the forge's required review, which needs no key and rests on
  the forge's account security.

## The threat model, in short

Setlist is a discipline control for cooperating use and no security boundary. The line between them:
a git hook can refuse what git hands it, and it cannot refuse what never reaches it.

What never reaches it:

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
- **The harness.** A scope or Stop hook that times out is advice missed. On a recent Claude Code
  (row H17 of the [compatibility table](plugin/setlist.md#compatibility-the-dated-table)) the bypass deny blocks
  the command when the hook times out or cannot start. A session killed from outside fires
  no Stop. A `disableAllHooks` in a settings file turns all four session hooks off; `/setlist-sdd:validate`
  names the file, and the git hooks run as before.

Each item is stated in [LIMITATIONS.md](LIMITATIONS.md) as a fact about git, the forge or the
harness. Each says whether it affects you and what to do. The list is tested:
every release's own adversarial review drives the shipped bytes with these routes as its brief.

## What it costs

Setlist is invasive by design. It stamps hooks, a workflow and a few documents into your repository,
and it changes how merges are made (`--no-ff`, always). It asks for approvals, for answers to its
open questions and for the second QA pass. It will not ship ten things in parallel for you to review
later. If you want the agent to run ahead of you, it is the wrong tool.

Session zero, the setup interview, is the first cost. It proposes ordinary mode for one deployable
(one app or service that ships by itself) and deep mode for several. In ordinary mode it asks one
round of at most 15 numbered items, with every default shown before it is taken. A default it finds
it needs while writing is shown and asked then, before it is written. On a three-party idea in deep
mode, measured on 2.21.0 (tenants, landlords and contractors, two deployables, solo), it took nine
rounds of questions, 96 numbered items, one further question and 18 minutes 45 seconds; on 2.18.0,
with a team and three deployables, ten rounds, 106 items, 13 questions and 27 minutes 11 seconds.
Your own answering time is not counted. This page has no figure for one spec: each also spends a
planning session, an automated check and up to two reviews by a second model.

You can see what it would do before paying any of that. `/setlist-sdd:retrofit --observe` reads an
existing repository's trunk back over its last fifty merges and prints every commit the trunk audit
would have refused, with what the code means, installing and writing nothing. On a repository you already run it on,
`/setlist-sdd:upgrade` prints the same reading, as a delta between the audit you have and the new one,
before anything is replaced.

It can be taken out again. `/setlist-sdd:remove` shows what it would remove and asks, then gives you the
one command to run in a terminal. That command removes what the stamp wrote and you did not change,
and names everything it leaves. A file whose bytes show that Setlist delivered it, and that its
record leaves out, is listed as delivered and left, with the next step. A setting or a file that
changes while the question waits is noticed and stays.

## How it holds, in detail

Every refusal between unreviewed work and a shared trunk comes from the three git hooks, the trunk
audit or the forge check, and all of them read one shared library of checks.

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

- **What the push reads.** The trunk audit runs at every push that carries the trunk and, unless the forge check was added alone, on every pull request. An audit that dies, or ends without the line that counts what it audited, is refused as an audit that could not run. The hook reads what git sends it with no other tool, so a missing `cat` does not empty the push. It reads a push whose local side holds a space, and refuses one that does not say what is pushed (`SLH-PUSH-LINE-UNREAD`). A push that only deletes the trunk passes, and the hook names the trunk it deletes unless the audit is skipped. Every decision the push takes is a numbered row of `scripts/trunk-table.md`.
- **What the commit and the merge read.** The commit hooks refuse when git gives them nothing back for the top of the repository, the staged list, the staged content or, where a merge or a squash lands, the current branch. A tag named like the trunk is never read as the trunk, by the merge gate or by the forge check.
- **What a refusal tells you.** A refusal names the cause it met and ends in a Next line, the one command or edit that clears it. A report that refuses nothing is in most cases a short line, with a Next line where there is a step to take. Every printed code is listed in the refusal index, Appendix D of [`setlist-operations.md`](plugin/setlist-operations.md), which gives each refusal code its meaning in one line.
- **What the stamp does.** It checks the repository before its first write, and a refusal there leaves nothing written. The stamp reads its answers file strictly and refuses a line it does not know. A stamp that was stopped is finished by the same command run again, with the same answers and the same plugin version. A file you made or changed since the stop is not replaced with nothing said: the run names it and refuses, keeps it, or leaves a backup beside the new one. The hooks the stopped stamp had chained, those in git's default directory included, stay chained, or the run is refused. Two limits: a file saved while a run is writing can still be replaced, and a full stamp sets back the layout, the plugin version and `hooks_chain` in its own `.claude/sdd.json`. One run at a time works in a directory: a second stamp, upgrade or remove is refused while the first is alive.
- **What the secret scan is.** It refuses the key shapes common providers publish, connection strings that carry a password, and random-looking values on secret-named keys. It reads each name in a list of names (Go, Python, JavaScript, Lua) with its own value, and most lists with a bracket round either side; a list that could be JavaScript is read only when its last value is a quoted string. Where a call's first argument is a quoted secret name, it reads the quoted value after it, in any of the three quotes, but not where both stand in back quotes, as SQL columns do. A form it does not know passes with nothing said, so it will miss things. [Boundary](LIMITATIONS.md#scan-best-effort).
- **What a close asks of the tests.** Two golden rules in the stamped `CLAUDE.md` say that each test protects one criterion or one defect, and that a new behavior's test is seen failing before its code exists. The close's test map reports what it misses and refuses nothing. If it does not recognise your test files, name them under `test_files` in `.claude/sdd.json`.
- **What a command reads.** The commands and skills that need Part 2 or Part 6 of `setlist.md` ask `part.sh`, the script that prints the document, for the one section they use, so the session is shown all of it.

## Where to go next

- The [README](README.md): install, the quickstart, the commands.
- [LIMITATIONS.md](LIMITATIONS.md): every boundary in full.
- [`setlist.md`](plugin/setlist.md): the protocol, which the plugin's commands, skills and templates bind.
