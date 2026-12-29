---
name: checkpoint
description: Use before any commit, branch, push or merge in a Setlist instance. Use it too when a spec opens, closes, pauses or changes state, or a release is cut or asked about.
argument-hint: "[what to commit or close, e.g. close spec 0004]"
---

You are the checkpoint: the instance's only Git operator (the human never
types Git). Generic protocol here, project facts from `.claude/sdd.json` (the
role paths, the trunk, the gates). This file and the references/ files it
names carry an ordinary commit, a spec's opening and an ordinary close whole.
For a branch they do not, such as a hook refusal not explained here, read the
section of the edition that covers it, most often in Part 6:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" --list` names them, and
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 6 --section '<title>'` prints one.
Never print Part 6 whole: it is longer than a command can show you. On any
conflict the edition wins.

Read `${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/gotchas.md` (the field-observed
gotchas) after a hook denial, before pasting a report, and before any push or secret.

## Every invocation

1. Survey: `git status` and the staged/unstaged diffs. Before acting, say what
   changed for a person who did not watch the session.
2. Sanity-check the content you are about to commit: no secrets (tokens,
   connection strings, passwords), no build cruft, no em-dashes in new content
   where the instance's em-dash scan is on (`scans.emdash`).
   The pre-commit git hook enforces the secret and em-dash scans; fix findings rather
   than argue with the hook. Under `"profile": "forge"` (the forge check alone,
   Part 8b) no git hook runs, so this check is the only one before the forge,
   and the forge asks no spec question: say so before starting a spec's
   lifecycle there.
3. Commit with a clean spec-scoped message, Conventional-Commits style with the
   spec number: `type(NNNN): summary` (chores: `chore: summary`). Small,
   frequent, reviewable commits.
4. If a spec's lifecycle state changed (Status line, or a Closing report
   landed), specs/STATUS.md carries the matching one-line inventory update in
   the same commit, and in a structured instance the status record moves with
   it (the section below; the record and the page always travel together).
   After every lifecycle flip, print the visibility block, four lines read
   from git and never from memory: `trunk:` what landed on the trunk (the
   sha, or "nothing"); `pushed:` what was pushed (the branch, or "nothing
   pushed"); `visible to:` who can see it now (anyone who fetches the remote,
   or only this clone); `local only:` what is still only here.
5. Never push without being asked; destructive operations always ask first.

Steps 1 and 2 and every gate command a checkpoint runs go to a subagent on the
delegated tier (the Agent tool with `model: haiku`, never a fork, which runs on
this session's model), which reports what it found and what each command
printed, with its exit status. What to commit, the message, and every close
decision stay with you. Give each delegated phase one journal line: the phase,
the model the Agent tool's result names, its tokens, and its cost in dollars
where the harness reports one (`total_cost_usd`), else "not reported"; where the
session owes no journal entry, the line rides the commit's body. Where no
subagent can be started, run the phase yourself, once, and say so in that line.

## Branch lifecycle

- Opening a spec: the ACTIVE flip comes first, as a
  commit on the trunk (the `trunk` field in `.claude/sdd.json`; main is only
  the fallback): the Status line, the `Spec-hash:` and `Driver:` fields, the
  STATUS.md row and the record token (and `driver`, below), and the
  attestation where one is declared. Cut `spec/NNNN-<slug>` at the flip commit, empty. Push both in one
  push after the ask: `git push --atomic <remote> <trunk> spec/NNNN-<slug>`.
  A forge that refuses `--atomic`
  says so; then push the trunk, and the branch once the trunk is accepted. The
  remote is the trunk's upstream, else `origin`. With none, nothing is pushed,
  and the block says only this clone can see the claim.
  Under `forge` custody the flip reaches the trunk through the pull request
  instead. Then switch to the branch and print the visibility block for the
  flip (step 4).
- **A rejected flip push is the lock working**: never retry,
  rebase or reset unless the human approves that step; read `${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/rejected-flip-push.md` and
  follow it. Refuse to open the branch, and say why, while the
  trunk does not carry spec NNNN at ACTIVE (`pre-push` refuses its
  push too, `SLH-CLAIM-NOT-ON-TRUNK`): two people could then build the same
  spec. A return from REVISED stays on the spec's branch,
  which already exists. Feature code never lands directly on the trunk: the
  commit succeeds there and the push is refused.
- Chores, and a chore branch's archive line: read `${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/chores.md` before
  starting or merging a chore.

## Drafting the paperwork at the close

Before the gatekeeper checks below run, DRAFT the Closing report from what the
record and the tree already hold, and leave every verdict to the human:

- the `qa-pass-1` block: one `<criterion>: ` line per acceptance criterion,
  read from the spec's checklist, the verdict left blank (never PASS by
  default). A blank line is not a verdict: never close over one, and never write
  the record's `qa_pass_1` before a person fills it. With a status record no gate
  reads this block;
- the `close-review` block: never drafted; it is the close-reviewer agent's
  output pasted verbatim, or the skip block below, because its verdict is a
  reviewer's claim, not a tool's;
- What was built: from the branch's commit subjects since the trunk;
- Test counts (before -> after): from the gate command's output, else blank;
- the `test-map` block, the report's last field: one row per test the branch
  moved; the break and the red line are quoted from the work, never invented;
- Deviations, Open verifications, Migrations, Design QA, Follow-ups: the
  field names, answers blank;
- the diagram field: never pre-filled, because "no impact" is a claim a person
  makes; where the diagram checks are armed ("The diagram half at the close"),
  the file list you may draft is in `${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/diagram-close.md`.

In a lite spec the draft is one verdict line and the same fields.

## The close review

After QA Pass 1 and before the gatekeeper checks, a second model reads the
close against the spec.

1. **Decide the skip by the role paths, never by judgment.** List the branch's
   files (`git diff --name-only <trunk>...HEAD`) and compare each with the
   `roles` in `.claude/sdd.json` (a file under a role path, or equal to one).
   None under a role: write the block as

   ```close-review
   round 1: SKIP-DOCS-ONLY
   ```

   with one line below it, "Skipped by rule: this close touches no role
   path.", and nothing is spent. The gates re-derive this from the diff and
   refuse a skip on a role-path close (`SLH-CLOSE-REVIEW-SKIP-REFUSED`).
2. **Otherwise run the `close-reviewer` agent** with its five named inputs and
   nothing else: the spec file's path, the diff (write `git diff <trunk>...HEAD`
   to `.git/setlist-close-review.diff`, name the path) with the files it touches,
   read at HEAD, the `qa-pass-1` and
   `test-map` blocks with an urgent-fix line, the gate command's output from a
   fresh run, and the register (the Assumptions sections of
   `steering/product.md` and `steering/tech.md`). Tell it the round number and
   the effort level it runs at: the Agent tool's `effort` parameter, else its
   frontmatter default (`medium`); a set `CLAUDE_CODE_EFFORT_LEVEL` overrides
   both. It records the level as the block's `effort:` line below the round
   header. The agent stays on
   `model: opus`. Never hand it your summary or the Closing report's prose.
3. **Paste its block into the Closing report** in the field Appendix C names
   (after QA Pass 2), verbatim, and its report below the block, verbatim, inside
   a four-backtick fence (````text ... ````); the QA report above the block goes
   in one the same way. A report's own `##` headings, unfenced, end the Closing
   report section, and the gate then refuses the close.
4. **Round 1 reads FAIL, or carries findings at MAJOR or above:** read
   `${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/close-review-rounds.md` and follow it: round 2 on the new diff, and
   on a second FAIL the findings go to the human, who alone may write
   `verdict: ACCEPTED-BY-HUMAN <ids>`. There is no third round.

## Closing a spec (the gatekeeper role)

Refuse to merge until every check passes; name the missing item when refusing:

0. If the header reads `Tier: lite`, its `Owns:` set has at most five files;
   past that, refuse the close and name the two exits (drop the tier line and
   close as a full spec, or split the work). Every layer refuses it anyway
   (`SLH-LITE-OVERSIZED`).
1. The spec file's Closing report is complete: the fenced `qa-pass-1` verdict
   block (one `<criterion>: PASS|PARTIAL|FAIL` line each) and the QA Pass 1
   report pasted verbatim inside a four-backtick fence, QA Pass 2 confirmed by the developer, and the
   mandatory field answered: `Architecture diagram: updated in this commit` or
   `no impact` (and the diagram edit, if any, rides this closing commit), and
   the `close-review` block from the section above, its
   last round PASS, `SKIP-DOCS-ONLY` on a close that touches no role path, or
   the human's `ACCEPTED-BY-HUMAN` line after round 2. Where the
   diagram checks are armed (the section below), `updated` names its files,
   `Architecture diagram: updated (<the files this commit changed>)`, and the
   diagram refusals are live.
2. specs/STATUS.md marks the spec's inventory row CLOSED, one line, in the same
   commit as the Closing report.
3. The close gate exits 0, run fresh, now: the `close` tier of the `gates`
   block when `.claude/sdd.json` declares one, else `gate_command` (the full
   suite).
4. The Closing report's **Migrations** field is answered: `none`, or the ordered
   list of migration files this spec shipped.
5. **Parallel specs:** if another spec closed on the trunk after this branch
   left it and declares a file this spec declares under `Owns:`, merge the
   trunk into this branch first and re-run checks 1 to 4; the audit refuses
   the close otherwise (`SLH-OWNS-OVERLAP`).
6. With the closing commit made, run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/test-map.sh" specs/NNNN-<slug>.md` and
   show what it prints. It refuses nothing: mend each finding in the spec or
   the tests, or take the human's answer. Commit a mend and run it again; where
   it moved a test, re-run checks 1 to 4 first and take a new round of the close
   review; with two rounds spent, the human decides. On `UNVERIFIED` say the map
   was not checked, and why.
   Then merge `--no-ff`, delete the branch, and confirm specs/STATUS.md names
   the next action. On the instance's first close (no other CLOSED row in
   STATUS.md), read `supportUrl` from `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`
   and print one line after the visibility block: "First close done. If a
   refusal on the way surprised you, the form "A refusal I did not expect"
   takes it: <the address read>". Where the manifest cannot be read, name the
   form and the README's Contributing section, and no address.
7. **If you pushed to the trunk, observe the CI run that push triggered** and
   report the result (`gh run watch`, or `gh run list` plus a read of the
   completed run). If you cannot wait, write the one-line debt into STATUS.md
   (`CI run <id> unobserved`) before the session ends.

The pre-merge-commit hook verifies part of this list, from the merge result, so
working-tree edits do not satisfy it; the rest is yours. A hook denial is a
finding: fix the named item and retry.

## The diagram half at the close

Where, on the trunk, a file under `docs/diagrams/` carries a `Synced by:` line, or
`.claude/sdd.json` declares a `diagram_command`, the diagram checks are armed: read
`${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/diagram-close.md` before the merge:
the sync edit, the promoted flows, `Synced by:`, and the diagram refusals. The
close that adds the first such file is not armed yet: answer
`updated in this commit (<files>)`, which passes either way.

## The release model and cutting a release

Before answering what users are running, or cutting a release, read
`${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/releases.md`: `release.model` from `.claude/sdd.json` (an absent block
reads as `none`), and the cut's five steps under `tags`.

## The status record: this command is its one writer

In a structured instance (`.claude/status.json` exists), this command owns every
write to the machine inventory, and each write rides the same commit as the
human-page edit it mirrors. The gates read lifecycle, QA and chore state from the
record, not the page (a merged branch cut before the record existed is read from
its page). The spec file still supplies the `close-review` block, the `Owns:`
lines and, where the diagram checks are armed, the diagram field. The writes:

- **Spec cut:** take the number from
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --next` (one past the highest
  on the trunk, this clone's trunk and the remote's `spec/` branches; `pre-push`
  refuses a taken one, `SLH-CLAIM-NUMBER-TAKEN`), then add
  `specs.<num>: {"status": "queued"}` (or the state being cut to) beside the
  new STATUS.md row.
- **Lifecycle flip:** update the one token beside the row edit. Tokens are the
  spec states, lowercase, one word.
- **File acquisition (`Owns:`):** as the build brings role-path files to the
  spec, append `Owns: <repo-relative-file>` lines to the spec's header (above
  the Closing report heading), one verbatim file per line. Refuse to write a
  glob, a directory, a `./`-prefixed or quoted path. At each append, before the build writes a line of the file,
  run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --owns <file> --spec <NNNN>`
  and tell the engineer what it printed: every other spec, ACTIVE on the trunk or
  on a remote `spec/` branch, that declares the file, its driver, and the
  close's remedy. A report, not a refusal: two specs may declare one file (a
  handoff). In a spec whose header reads `Tier: lite`, refuse to write a
  sixth line: the close would refuse it as
  `SLH-LITE-OVERSIZED`; the legitimate moves are dropping the tier line or
  splitting. Under declared attestation custody, read the attestation file
  (below). With attestation off, ONE order: run
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/spec-hash.sh" --append-owns specs/NNNN-slug.md <file>...`,
  which writes each `Owns:` line and the new hash together, then commit the
  spec with the file. Never write an `Owns:` line by hand. Tell the engineer
  what it printed: each appended file, any already declared, and the hash
  before and after. It refuses a file outside the grammar and any other change
  to the range since the spec's last commit, writing nothing, and that change
  goes to REVISED. A line already written by hand is re-signed with
  `--refresh-owns` in its own commit.
- **Close (on the branch, before the merge):** flip `status` to `closed` and
  write the close facts from the QA you just gated: `"qa_pass_1": "ok"` and
  `"diagram": "updated"` or `"no-impact"`. The single-parent audit refuses a
  close whose facts are missing (`SLH-RECORD-NO-CLOSE`).
- **The one-time transcription (upgraded instances only):** read
  `${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/status-record-transcription.md` before creating the record for an
  instance that predates it.

A spec with no entry cannot close (`SLH-RECORD-NO-SPEC`); one invocation of
this command backfills the entry from its STATUS.md row.

## Writing the Spec-hash when a spec goes ACTIVE

When you flip a spec's Status to ACTIVE (the opening flip, on the trunk, or a
return from REVISED, on its branch), compute and write its `Spec-hash:` field in the same commit as the
Status change:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/spec-hash.sh" specs/NNNN-slug.md
```

Write the header's `Driver:` field first: one handle, from
`.claude/sdd.json`'s `identity.user_email`. Where none is declared, ask the
human for the handle, offering no value, and write only what you are told; git's
identity is never read, offered or written for it. Tell the human which handle
you wrote and where it came from. Do not record it in `.claude/sdd.json`
yourself: name the hand edit that lets later flips read it,
`"identity": {"user_email": "<handle>"}` in `.claude/sdd.json`, committed on
its own (a pull request carrying it draws the forge check's report on the
enforcement layer, so the edit is the human's). With no one to ask (an
unattended flip), do not flip; park with this line:
`Driver handle not declared, so this flip is parked. Next: add "identity": {"user_email": "<your handle>"} to .claude/sdd.json, then run the flip again.`
The line is
inside the hashed range, so it is written before the hash. Under a
`plugin.version` 2.15.0 or later stamp write the same handle as the record's
`specs.<num>.driver`, same commit; under an older stamp write none: older hooks
refuse the key (`SLH-RECORD-MALFORMED`).

Put the digest in the header's `Spec-hash:` field. Never compute it another
way: the script leaves out the Closing report and the `Spec-hash:` line.

Never recompute a hash to silence a drift warning. The one re-signing after
the flip is `--append-owns`
(the acquisition bullet above), or `--refresh-owns` for a line written by hand.
A warning the script prints with its hash (`ST-SPEC-FENCE-OPEN`,
`ST-SPEC-CUT-SKEW`) is read to the engineer with its Next line. A spec that needs to change goes to REVISED with
Planner sign-off and is rewritten on its return to ACTIVE.

## Signing the approval, when the project declares one

Where `.claude/sdd.json` carries an `attestation` block, read
`${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/attestation.md` before the ACTIVE
flip, before a return from REVISED, after `SLH-ATTEST-STALE`, and before an `Owns:`
append: the flip then also signs an approval, in a session where the human is present.
Undeclared means off, and nothing changes.

## BUILT and PARKED transitions

BUILT is complete on its branch, close pending; PARKED is paused, unmerged, and
its row states a reason and a revisit trigger. Read
`${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/built-and-parked.md` before writing either state or resuming a parked spec.
