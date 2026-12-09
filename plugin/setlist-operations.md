**Edition v1.28 (the tiers edition)**

This is the second of the edition's three files, Parts 7 to 10 and Appendices A to D;
`setlist.md` holds the core (Parts 1 to 6) and `setlist-changelog.md` the Changelog.

## Part 7 - The operating loop (how you develop once the project exists)

This is the generic day-to-day manual. Bootstrap (Part 8, Step 5) turns it into the project's
`RUNBOOK.md`, with the concrete commands for that stack.

### The per-feature loop

1. **Plan.** Open Claude Code in the repo (`claude`). CLAUDE.md loads on its own, and the
   model is `opusplan`. Shift+Tab into plan mode: "spec NNNN is next, here is roughly what I
   want." The Planner re-grounds from STATUS.md (the stamped re-grounding hook injects the
   pointer at session start, Part 6), checks the premise against the code, asks one
   structured round for any real forks, and proposes the spec. Design-heavy entries route
   through the design intake first (a `/design` session, Part 5c) and are specced against the
   locked redline committed under `docs/design/`. You
   approve. The session leaves plan mode; the Builder writes the spec from
   `specs/TEMPLATE.md`, updates the inventory and commits on the trunk. **The pre-build reading (new in
   v1.21)** follows at once: the stamped `spec-reader` agent, read-only and on the delegated
   tier (Part 2), reads the written spec and its owner docs as the Builder will and lists the
   questions it would still need to ask, each tied to a line. It also reads the Assumptions
   sections of those owner docs and lists every assumption the spec depends on that the engineer
   has not approved (new in v1.22). The Planner answers each in the
   spec or dismisses it with a reason, before the spec goes ACTIVE. It is advice: no hook and
   no gate reads it, and "No questions." is an answer.
2. **Branch.** `/setlist:checkpoint` makes the opening flip on the trunk and pushes it, after
   the ask, before anything else (new in v1.22, Part 5): the spec reads ACTIVE on the trunk with
   its `Spec-hash:` and its `Driver:` line. Only then does it open `spec/NNNN-<slug>`, and it
   refuses to open one whose spec the trunk does not carry at ACTIVE; since v1.23 `pre-push` refuses
   the push of such a branch too (`SLH-CLAIM-NOT-ON-TRUNK`, Part 5). It prints the visibility block
   (new in v1.22): what landed on the trunk, what was pushed, who can see it now, and what is
   still only local, so you know whether a teammate can see the spec is taken. If a split was
   pre-agreed at plan time, the sibling number is already decided (Part 6, the suffix
   convention). Read the STATUS STATE of anything this spec depends on: only CLOSED means the
   work is on the trunk.
3. **Build.** "Build NNNN." The Builder implements in small spec-scoped commits and runs the
   gates as it goes. Real ambiguities are parked in STATUS.md's open questions and surfaced to
   you, never improvised. You answer inline, or flip into plan mode if the answer
   is architectural. If the Builder loops on a bug, escalate the session up the model ladder
   (Part 2).
4. **QA Pass 1.** With the gates green, run the automated criterion check (for web UIs,
   `/browser-qa` against the production build). Paste the PASS/PARTIAL/FAIL report into the
   spec's Closing report.
5. **QA Pass 2.** Use the feature yourself, in context, for several minutes. Spot-check at
   least one criterion the verifier passed. Design-heavy specs also complete design QA
   against the committed redline and its artboard export (Part 5c).
6. **Close.** Complete the Closing report: deviations, test counts, the diagram field, and
   follow-up chores or parking-lot rows. Write a journal entry if the session was
   substantive. `/setlist:checkpoint` runs the close checks and merges with `--no-ff`, and the
   merge hook refuses an incomplete close. The visibility block says what the close put on the
   trunk and what is still only local. The first close also names the issue form for a refusal
   that surprised the user (new in v1.26). STATUS.md names the next action. Under a declared
   release model, this is also where a version bump rides the close commit (`version-file`),
   or where the release notes learn what this spec added (`tags`). Under `none`, neither
   applies and nothing is owed. If the close pushed to the trunk, the CI run it triggered is
   observed and reported, or its debt recorded.
7. **Next.** Shift+Tab, and repeat from 1. Open chores get done between specs.

#### A reviewer's file for `/code-review`

From the build in row H29 of the compatibility table (Part 2), Claude Code's `/code-review`
follows a `REVIEW.md` at the root of the repository's default branch. Setlist stamps no such
file, which is the team's own; a team that wants a review to read the spec may paste
this into its `REVIEW.md` and change it as it likes:

```markdown
## Reviewing a change in a Setlist project

- Read the spec the branch names (`specs/NNNN-*.md`): its acceptance criteria and its
  "Out of scope" list are what this change is judged against.
- Report work the spec puts out of scope, and an acceptance criterion the diff leaves unmet.
- The close review (`.claude/agents/close-reviewer.md`) and the git hooks are the gate; this
  review is advice to the author.
```

#### What checkpoint records along the way (new in v1.12)

`/setlist:checkpoint` is the ONE writer of the status record (Part 3). The spec's entry lands at the cut, beside its STATUS.md row.
Every lifecycle flip updates the one token in the same commit as the row edit. As the build
acquires role-path files, checkpoint appends `Owns:` lines to the spec header (Appendix C), one
verbatim repo-relative file each. It refuses a glob or a directory at declaration time,
because a declared set you cannot enumerate is an exemption wearing a declaration. At each append
it reports who else declares the file (new in v1.22): every other ACTIVE spec on the trunk and
every spec on a remote `spec/` branch, read by the board's script, with the close's remedy. The
report refuses nothing; the close-time refusal stays the guarantee. Under
declared attestation custody those appends drift the hash, the SessionStart warning fires, and
re-attestation happens at the next checkpoint, WHERE THE HUMAN ALREADY IS: the ownership set is
a thing an approver should re-approve. With attestation off checkpoint writes each
declaration and the new hash in one call, `spec-hash.sh --append-owns`, committed with the file;
it prints each appended file and both digests and refuses any other edit. At the close, checkpoint DRAFTS the Closing
report from what the record and the tree already hold (new in v1.14). It scaffolds the QA
verdict block one line per criterion with the verdict left blank, writes what was built from
the branch's commit subjects, takes test counts from the gate run where the runner prints them,
and fills the field names for the rest. The verdicts and the diagram answer are the human's,
never pre-filled, because a "no impact" written by a tool is the claim the field exists to make
a person make. Then checkpoint writes the close facts (`qa_pass_1`, `diagram`) into the record
from the QA it just gated, on the branch, before the merge.

#### The machine-safety axis

The rest of this document reasons about the repo and the working tree, never about
the MACHINE the session runs on, and for any project whose product changes a host (installers,
dotfiles, infrastructure, CLI tooling) that is the dangerous axis.

The firing: an instance found mid-thread that the shell every previous session had treated
as an isolated build sandbox was the developer's real machine, the one those
sessions believed they were keeping for QA Pass 2. An `apt-get download`, read-only in intent,
had already written a stray file to the real disk.

So the Builder does not test, install, or run probes with side effects on the **real
machine**. Not "carefully". Not "just this once to check". A command that is read-only in intent may write in
effect, and the difference is discovered afterwards.

Whether an isolated environment is reachable is a fact about one session. When the answer is
no, it belongs in STATUS.md as a blocking fact ("no isolated environment reachable from this
session"), checked before any verification work is planned. A machine
unreachable this afternoon may be reachable tomorrow, and recording it as a property of the
project is how an owed verification becomes a forgotten one.

The escalating isolation ladder runs cheapest first. Take the lowest rung that answers the
question:

1. **A noop interpreter.** Print the line count and hash instead of executing. It proves a
   pinned download is the artifact you think it is without running it.
2. **A tampered COPY, redirected by an environment variable**, and never an edit of the real
   file. A crash mid-test then cannot leave the repo poisoned.
3. **A real install into a scratch HOME**, verified afterwards by mtime to have touched
   nothing else.
4. **A disposable container**, with the repo snapshotted in through `git archive` and never
   through a live mount, torn down at session end. A live mount gives no isolation; it is the
   working tree with extra steps.

Worktree isolation protects the working tree, which is a
different concern.

Credentials and provisioning sit on the same axis, one step out. A Builder that touches live
infrastructure or secrets follows four rules, all tested in the field:

1. **Developer-owned logins happen in the developer's own terminal.** The agent picks up the
   resulting CLI token as the same user. It does not drive the login.
2. **Generated secrets pipe straight into a write-only store and are never printed.** A
   secret that reaches a transcript has been disclosed.
3. **Key material is filtered to the public-by-design piece BEFORE it reaches a command
   line**, and never after. Selecting the anon key out of a blob is a different act from
   having pasted the blob.
4. **Temporary broad write access is DECLINED.** It is never managed. This is the essential
   rule, and it is a refusal, stronger than a caution. Anything pasted into a transcript is
   compromised regardless of later revocation, and live infrastructure has no branch-like
   undo. The replacement shape is a read-only scoped token plus a local script the developer
   runs themselves. In the field that shape is what surfaced the actual security finding, so
   it was more than the safer option: it worked better.

### Your actual inputs as the human

Plan-mode conversations and approvals, answers to parked questions, QA Pass 2, and reading
Closing reports and change summaries. You never type code and never type Git. Everything
durable you decide lands in the repo in the same session it is decided.

### When things go wrong

- **A gate fails and the Builder cannot resolve it within the spec's scope:** the failure is
  parked as an open question, the session ends cleanly with STATUS.md truthful, and the next
  session (plan mode, if it is architectural) resolves it. Never widen scope to "fix" a gate.
- **The Builder loops on a bug:** two failed fix attempts, or fixes that spawn new failures,
  mean stop and escalate the model (Part 2). Trying harder on the same rung is not the move.
- **Pass 2 reveals a design problem, and no bug:** the spec moves to REVISED. Plan mode
  rewrites only the failing section's criteria, the spec re-enters ACTIVE for a second
  build pass, and the Closing report covers both passes.
- **A build went wrong enough to abandon:** uncommitted work is discarded and the branch is
  reset to its last good commit, through `/setlist:checkpoint` with your explicit confirmation
  (destructive operations always ask). `main` is always the retreat point. If the
  whole spec was a mistake, that is a planning decision: park it, decide in plan mode, and
  record the outcome.
- **You return after weeks away:** read STATUS.md. That is the entire re-entry procedure. If
  it is not, STATUS.md has broken its style rules, and fixing that is the first chore.
---

## Part 7b - Stage gates and the transition protocol

The staged plan in ROADMAP.md has teeth only if the transitions are checked, and nobody
assumes them. This Part was distilled from a transition prompt that evolved in the field and
ran a real gate.

### Stages, rows, and gates

- **Only the current stage holds spec numbers.** Later stages are **backlog rows**, one line
  of scope each. A row becomes the next sequential spec number only when its turn comes,
  written fresh in a planning session against the repo as it exists THEN: the
  just-in-time principle, against DRAFT proliferation (Appendix B). A row may also
  be born mid-stage from what a closed spec taught: the roadmap is reconciled, and never simply
  obeyed.
- **Each stage ends at a written gate** with concrete legs: spec statuses, evidence of usage
  or demand and, where the product is for the developer, a candid check of their desire for it.
  Gates are gated by evidence and never by time. A gate that reverses a standing constraint
  (for example "no backend") gets a dedicated session for heavyweight planning, not the
  standard prompt.

### The transition session (planning only; no code)

With the plugin installed, `/setlist:gate` drives this session (shipped in the field under
v1.5, canonical as of v1.6). The five steps below, in order, are the contract either way.

1. **Re-ground and scan.** Read STATUS.md, ROADMAP.md (the gate and the next stage's table)
   and the DECISIONS.md index. Run `/setlist:validate` and report its findings. Compare
   `specs/` against the inventory. Confirm the tree is clean and the trunk is green and
   integrable (invariant (a), Part 6). A gate asks whether the trunk is healthy, and whether it
   has been released is invariant (b), a separate question. Skim the Closing reports of specs
   closed since the last transition, for deviations and follow-ups only. Where a design surface
   exists, read its committed record, `docs/design/INDEX.md` and the redlines locked since the
   last transition, for drift (Part 5c). The repo as it exists is the ground
   truth, and the roadmap's assumptions are not.
2. **Verify the gate, leg by leg.** Quote each leg and state PASS or FAIL with evidence. The
   human answers the usage and desire legs, and their answers are the evidence. If ANY leg
   fails, stop. **A failed gate is a finding to act on, and arguing with it is no move.** Name
   the smallest work that addresses the failing leg as the next action, and end the session.
3. **Reconcile the next stage's backlog.** For each row: keep it, amend its one-line scope
   (citing what the closed specs taught), reorder it, demote it to the parking lot, or add a
   row. Add one only if it traces to a follow-up in a Closing report or to an open question;
   nothing speculative. Changes that touch the constitution need an ADR, and reordering and
   edits to a scope line do not. This is also where ADR consolidation happens (Part 4). Ask one
   structured round, for real forks only.
4. **Spec the first entry** of the new stage from TEMPLATE.md, with the next sequential
   number. Design-heavy first entries route through the design intake before this step.
5. **Close on one commit:** the reconciled ROADMAP, the new spec, STATUS.md (the phase line,
   the inventory row, the named next action), and a journal entry carrying the gate evidence
   and the reconciliation decisions. Then `/setlist:checkpoint` opens the spec branch.

### Far-future stages: decided on paper, zero code

A stage that is gated off may still carry **reference designs**. They are non-binding
documents in a dedicated directory (any name; paths are roles), listed in the ROADMAP so no
session can miss that they exist, and ratified into ADRs and specs only when the gate fires.
These rules keep them truthful:

- **Dated validation addenda.** Reference designs rot in specific, predictable ways: every
  consequence of a decision since superseded. Re-validate them against the repo periodically
  and at every pivot. Append a dated addendum with the findings, and never edit the original
  (the annotate-never-rewrite rule, pointed forward).
- **Validation is grounded in the code.** A check at the level of decisions ("do these still
  agree with the ADRs?") is no validation. Probe the code: the real drift hides in shipped
  shapes the paper design assumed away. External facts the design relies on (pricing tiers,
  platform APIs) are re-verified live, and again at the gate session.
- **The runway file.** A live checklist the eventual gate session reads first. It holds what
  runs before the gate, the **discipline riders** the reference design imposes on CURRENT work
  (the forward-compatibility rules, such as "per-entity state lives on the entity, never keyed
  ad hoc in device storage"), the decisions the gate session must make, and explicit
  not-before guardrails so nobody starts the stage early by accident.
- **Habits need homes.** An ongoing obligation ("collect 20 real fixture inputs before the
  gate") takes effect only once it has a repo location, a README defining the habit,
  and a countable target. A roadmap line with no home produces nothing, as one the field
  carried for weeks proved.

### The stage playbook (optional route artifact)

A stage with many phases across the surfaces (design, planning, building) can carry a
**playbook**: an execution plan for the stage. It holds the phase sequence, the planning prompts
for each phase ready to paste, the QA handoffs, an **exit gate** per phase ("do not start a
phase until the prior phase's gate is green"), and a short list of standing principles with
**drift tripwires** ("a spec starts redesigning something mid-build: you skipped a design
batch"; "the polish pass is growing new bullets: re-fence it"). The field version lived in the
design project and paid for itself twice over. The exit gates stopped later-phase work from
being pulled forward. The tripwires caught the switch of discipline from developer-facing to
release-facing work, where density and depth stop being virtues the moment a stranger with ten
seconds is the audience.

One hard rule keeps it truthful: **the playbook is the route, and STATUS.md is the baton.**
STATUS.md remains the single source of truth for state. When a playbook phase completes, it
gets a one-line consumed or closed marker pointing at the spec and the journal, and it never
re-narrates what closed. The observed failure mode: paragraphs about closed
phases accreting in the playbook, duplicating STATUS.md and needing reconciliation by hand. If
maintaining the playbook starts to feel like maintaining a second STATUS, trim it back to
prompts, gates and tripwires.

### The release-readiness sweep

The launch entry of a stage carries a standing checklist, written down when the stage starts
and never improvised at the worst moment. Rotate or delete the credentials of the development
era, including anything the transcript-secrets rule burned (Part 3). Verify that deploy tokens
carry a single permission and expire. Run a dependency audit. Check the license and attribution
of any shipped content. The field improvised exactly this list on its launch row, and making it
standing costs one paragraph.

### Feedback capture without scope acceptance

External feedback (testers, early users) is recorded the day it arrives, as parking-lot rows
with explicit triggers. A row may even be marked do-not-promote,
because it re-litigates a cut pillar, purely so the feedback is not lost. Every ask gets a home:
a trigger, a named future intake, or an explicit refusal with the reason.
---

## Part 7c - Non-interactive operation (claude -p and CI)

The loop in Part 7 assumes an interactive session: plan mode is the Planner's room,
Shift+Tab is the ritual, and the human answers at every gate. Headless operation (`claude
-p`, CI jobs, scripted batch runs) has none of that, and no human watching mid-turn. The roles still hold, because they never depended on the terminal
UI. This is how they bind:

- **The role boundary binds to branches and paths.** Plan mode is not needed for it. The
  stamped scope hook (Part 6) reports a verdict on src and tests writes on the trunk without
  refusing them, and the trunk audit at `pre-push` refuses the commits they become. That is
  the substitute for plan mode: a headless session on the trunk can work the planning
  artifacts, and role-path work reaches a shared trunk only through the spec branch
  `/setlist:checkpoint` opens. PreToolUse hooks fire under `claude -p` before and independent
  of permission checks, in whatever permission mode the operator chose, so the scope hook and
  the bypass deny are the session discipline that survives when nobody is watching.
  SessionStart fires under `claude -p` as well (startup, resume and post-compaction restarts
  alike, whole on a resume from the build in row H8 of the compatibility table, Part 2), so headless runs re-ground by mechanism
  too.
- **The permission stance is the operator's, set outside the plugin.** Bare `claude -p`
  cannot answer a permission prompt, so a scripted run stops at the first tool call that needs
  one. How a headless run is permitted is the operator's decision, made in their own settings
  or on their own command line. This edition neither recommends a stance nor sets one. The
  plugin never sets a permission mode, never answers a permission prompt (the scope hook
  prints no permission decision, new in v1.19), and never launches a session with prompts
  off. The stamped hooks enforce in whatever mode the operator chose: the bypass deny refuses,
  and from the build in row H17 of the compatibility table it blocks a command when it times out or cannot start (Part 6);
  the scope hook reports, and the git hooks refuse at commit, merge and push however the
  session was permitted.
- **The model is chosen explicitly.** `opusplan` is an interactive binding, and plan mode is
  what switches it. A headless invocation states its model per the ladder (Part 2): planning
  runs on Opus, the build runs on Sonnet, and the escalation rules are unchanged.
- **Judgment gates stay human when nobody is present.** QA Pass 2, interview forks,
  deviation ratification and overrides are human decisions. A headless run that reaches one
  parks it (an open question in STATUS.md, or a resume note) and ends cleanly. It never
  certifies itself. The hooks make the mechanical subset unbypassable, and everything else
  waits for a human session. A design intake is interactive by mechanism as well: artifacts
  are off under `claude -p`, so a headless run never drafts a `/design` canvas (Part 5c).
- **CI is the team binding of the same gates, and since v1.14 it is a stamped one.** The forge
  check (`.claude/hooks/forge-check.sh`, run by the stamped
  `.github/workflows/setlist-forge-check.yml` as the required status check `setlist forge
  check`) runs the close verification, the attestation walk, the content scan, the `push` gate
  tier and the trunk audit against the merge a pull request would make, and refuses on any of
  them. The hooks are the solo binding of the same predicates. A team repo runs both without
  conflict: the hook gates the agent's local merge attempt, the check gates the pull request,
  and the merge button enforces the check where the trunk requires it.
- **The session-end checklist still applies.** A headless session ends with the gates run,
  STATUS.md truthful and the next action named, like an interactive one. A scripted
  run that cannot complete the checklist ends by parking, and never by guessing.
- **The integrity chain for headless BUILDS is BUILT (new in v1.11).** Until v1.11 nothing
  mechanically prevented a headless Builder from executing a spec nobody approved; Part 6
  describes the mechanism. At the point
  of the headless run: **it does not stop the build; it stops the build's
  OUTPUT becoming a commit and, at push, being shared.** The `Spec-hash` warning at
  SessionStart is still a warning and still cannot deny, and it sits under the attestation in
  its own layer, unreplaced. Two conditions carry over unchanged. The chain is as
  strong as the instance's key custody, and a key the headless run can reach is no custody:
  such a run can sign its own approval, and the chain verifies while proving only that the run
  had the key. Under `forge` custody (v1.14) there is no key at all: the approval is the flip
  landing through the forge's required review, verified by the forge check. And git hooks
  enforce it, so the bypasses in Part 6's Known limitations apply to it too, except at the
  forge check, which is the layer they do not reach. **A headless run that meets a refusal
  PARKS**, per this Part's rule above. It does not re-sign or certify itself around a refusal.
- **Observing CI takes the RECORD-THE-DEBT path by default.** A `claude -p` session cannot
  sit in a watch loop. So a headless run that pushes to the trunk writes the one-line `CI run
  <id> unobserved` debt in STATUS.md, and it neither waits nor claims a result it did not read.
  That is the truthful default, not a degraded one: the obligation lands where the next
  session must re-read it, the half of the duty that holds.
---

## Part 8 - Bootstrap Protocol (for an AI generating a new project's framework)

> If you are an AI assistant and a user has given you this document plus a description of
> their project, your job is to generate a *tailored instance* of this framework: the full
> file set from Part 3, customized as follows.

### Step 1 - Interview the user (ask, don't assume)
Session zero opens by stating its contract (new in v1.22). It is an architecture session the
engineer drives, not a wizard. Its first message opens with one line naming the plugin's version
and the directory it loaded from, then the model line (Part 2), then the contract in three
sentences, before any question. What the agent decides only with the engineer's approval:
the stack, the core data model, the scope, and every default it writes down. What it never decides
for them: boundaries, data ownership, the repository split, and anything with a cost. And how to go
deeper: "ask me anything at the level you work at; I keep going until you stop me."

A high-level idea is derived before anything is proposed (new in v1.22). The idea is high-level when
the agent cannot name the deployables, the users and the core data from what it was told. Then it
first derives the decisions the idea leaves open.
In ordinary mode they are the round's numbered items and default lines; in deep and estate it asks
them in order of consequence, three at a time, and Part 2's stopping rule does not apply until the
derivation is done. The decisions it finds are the register's first lines.

Every decision the idea leaves open is a numbered item or a default line. A numbered item needs an
answer and carries its recommendation inline. A default line is shown and stands unless the engineer
names it: a line of the assumption register, an id (`A-07`), the decision, the default taken, why,
and where it is recorded with how to change it later. A line left for later reads "ask me later" as
its default and "not set" as its why, in the chat as on disk. No default is taken before it is
shown, so every default phase 2 or `/scaffold` writes is in the table first. Gather:
- **What has changed since the edition was written**: the tooling, the model lineup, the
  workflow. It comes first, because it surfaces structural drift the rest of the interview will
  not. Read it where it can be read: the build the probe's first line names, read without a
  session by `model-probe.sh --which`, against Part 2's compatibility table (when that line says it
  passed over the calling session, the build is the one on its route, not necessarily the
  session's), and the models the probe serves when it runs. Write each
  difference as a register line, and ask the engineer only what a reading cannot show.
- **The sizing** (new in v1.22), asked second, on three axes: the deployables (one; several,
  each with its own pipeline; or an existing estate), who else builds here (solo, a team,
  several teams), and what already exists (nothing, a prototype, production). The answers
  select the mode and its rounds (below). They are written into `product.md` as the sizing
  line and into the answers file as `sizing=`. An answer of solo also writes `profile=solo`
  into the answers file unless the engineer says full: the stamp then leaves out the ownership
  file (Step 3) and records `"profile": "solo"` in `.claude/sdd.json`, and no hook decides
  anything differently for it (Part 8c, the solo set).
- **The product:** what it is, the core user job, the one-sentence pitch.
- **The developer:** their skills and **whether they write code or only review.**
- **Constraints:** budget, solo or team, time, and legal, safety and privacy concerns, the
  licence among them: which one, and its holder, asked with no value filled in and never read from
  git's identity.
- **The team round** (new in v1.22), where the answer is team: who else builds here and how many
  at once; whether the trunk is protected and by what (a ruleset, required reviews); who approves
  a spec; who may flip it ACTIVE; and what happens to a claim nobody touches for N days. The
  answers write a Team section in `product.md`. Who may flip ACTIVE feeds Step 2's attestation
  question, whose default stays OFF, and the stale-claim answer is `stale_days` in
  `.claude/sdd.json` (Part 3). The CODEOWNERS owner is a default line, shown only where the
  ownership file is stamped, and the headless-build question stays as it is.
- **Environment:** the OS, languages, hosting, and anything mandated. Claude Code is assumed.
  Confirm that `opusplan` actually *resolves* in the environment by running it in each phase
  and reading the model each served. Access on paper is not resolution in practice, and a
  managed API gateway or enterprise proxy is where it most often fails. If it is unverified,
  leave the model line out of settings.json and park it with a named owner for the
  verification.
- **The QA tooling** available for this project type. For web UIs the default is the Part 5
  browser-QA binding (Playwright and Chromium in-repo). Confirm the environment can run
  headless Chromium; on Linux and WSL that means the system libraries, a one-time install.
  For other stacks: terminal capture, HTTP assertions. This decides what shape acceptance
  criteria take.
- **The design surface** (UI projects): will design-heavy entries route through Claude
  Code's `/design` (Part 5c)? Yes commits the instance to three things: each design intake is
  an interactive `/design` session; each locked redline and its artboard exports are committed
  under `docs/design/` before the spec that builds to it goes ACTIVE; and design QA reads the
  committed redline. `/design` needs a claude.ai sign-in with the Design template on; an
  instance without it can still answer yes and commit mocks made another way. With yes,
  `docs/design/` is part of the file set.
- **The pipelines** (new in v1.22): which deployables the system has, and for each its build
  and release pipeline, its release cadence and the team that owns it. The answer decides the
  repository split (Step 2).
- **The riskiest assumption** worth a spike.

#### The depth modes (new in v1.22)

The sizing selects one of three modes, and the agent says
which, and what it will ask, once the sizing is answered:
- **Ordinary**, for one deployable: one round, the first reply, at most 15 numbered items and the
  defaults table. A team answer at the sizing opens the team round as a second exchange. An answer
  that changes a decision moves its consequences into default lines of the next reply, never into a
  second round.
- **Deep**, for several deployables: the round above, then the deep rounds below, one topic per
  round. Each round ends with two written lists, what was decided and what stays open, and
  every open item is a register line or an open question.
- **Estate**, for a system that already runs as several repositories: deep, plus the estate
  inventory of Part 8b Step 1, which reads the sibling repositories before the deep rounds ask
  about them.

The engineer may ask for deep on one deployable; the agent never forces it there. In deep and
estate the stopping rule is per round: a round ends when its decisions are written or the
engineer says enough, never when the agent runs out of defaults. One round per topic is right,
a second on a hard topic is fine, and a third on the same topic is procrastination.

#### The deep rounds (new in v1.22, deep and estate modes only)

Six rounds, in this order, one topic each. Each writes into a
steering document the stamp already emits, so the steering set does not grow.
- **Boundaries and ownership.** Which components exist, what each owns (data, decisions, a
  user-facing surface), what crosses each boundary, and who may change a boundary. Ask for the
  three hardest boundaries first, and name the ones you would otherwise have assumed. Where the
  system has end users, ask how they sign in and which component owns their identity. It writes
  the component list into `structure.md` beside the core model and the L2 view, with one owner
  line per component and a named owner for every piece of state.
- **Contracts between components.** For every crossing: the protocol (HTTP, events, a queue, a
  shared table), the shape (a schema, or a reference to one), versioning and compatibility, and
  who publishes the contract and where it lives. Propose a `contracts/` location and record it;
  the session creates no directory. No crossing is left without a named contract or an open
  question. A crossing between two OTHER repositories is an open question by id, owned by the
  session of the repository that publishes its contract, and carried like any other open
  question. It writes one contract line per crossing into `structure.md`, beside the components.
- **Data.** Where each kind of record lives, which copy is the truth, the consistency each user
  flow needs (strong, eventual or best effort, asked per flow and never per table), how schemas
  migrate and who runs the migrations, and retention and privacy per store. It writes `state.md`,
  which becomes data, persistence and the request lifecycle (Customization, below).
- **Pipelines and deployment.** One pipeline per deployable or one shared; the build and test
  stages; the environments; who approves a deploy; rollback; secrets; and whether a deploy of one
  component forces a deploy of another. The commands go into `RUNBOOK.md` (Step 5) and the rules
  into `tech.md`, and the full-suite command of each repository is named for `/scaffold` to record
  as that instance's `gate_command`. In deep mode this round takes the place of the pipelines
  bullet above, and its answers decide the repository split (Step 2).
- **Failure modes and the riskiest integration.** For each crossing: what happens when the other
  side is down, slow or wrong; timeouts, retries, idempotency and dead letters. Then the one
  integration most likely to fail, and the spike that proves it. In deep and estate mode this
  round replaces the single riskiest-assumption bullet above with one question per crossing. It writes a failure line beside each crossing's contract line
  in `structure.md`, and Step 4's spike 0000 is scoped from the riskiest integration.
- **Observability and operations**, asked last because it is the round skipped under time
  pressure and the one regretted after: logs, metrics and traces per component, correlation ids
  across crossings, on-call and alerting, and the dashboards that must exist before launch. It
  writes an Operations section in `tech.md`.

### Step 2 - Make the foundational decisions WITH the user
- **The stack**, and what was rejected and why -> `tech.md`.
- **The core data model or central abstraction**, the single most important design decision
  -> `structure.md`. Spend the most effort here, and include the initial architecture diagram.
- **Scope and the explicit out-of-scope list** -> `product.md`.
- **The repository split** (new in v1.22), from the pipelines answer -> `product.md`. Propose one
  repository per deployable that needs its own pipeline, release cadence or team, and one
  repository, a monorepo, where the deployables share all three. Name the trade: each repository
  is its own instance under its own hooks, and a change that spans them becomes one spec in each.
  Record the choice and its reason.
- **The working mode** (writes code, or only reviews) -> spec strictness and `review.md`.
- **The approval attestation: a register line, and the DEFAULT IS OFF** (new in v1.11, the
  line new in v1.26). Its question: "will anything build this project headlessly, in CI or
  under `claude -p`?" If no, leave it off and say so: the feature costs a key to manage and
  buys nothing where a human is present at every commit. If yes, the follow-up is the only one that matters: **where
  would the signing key live, and can the build process read it?** A key the build can reach
  gives the same protection as no key at all. So a "yes" here means `signer` custody with a
  key the approver holds, or the feature stays off openly. Do not turn it on to be thorough.
  An integrity chain whose strength nobody can describe is worse than none, because it
  reports green.
- **A generated diagram view: a register line, and the DEFAULT IS NONE** (new in v1.15, the
  line new in v1.26). Its question: "Is there a command in this stack that prints a
  dependency or module graph as Mermaid?" If yes,
  it becomes `diagram_command` (Part 3), and its output is committed as a lockfile. If no, or
  if nobody would look at it, leave the key empty, as the stamp writes it, and the instance behaves as though the
  feature did not exist. Do not invent one to be thorough: a generated view nobody reads is a
  file that fails closes.
- Record each as an ADR (entry plus index row) -> `DECISIONS.md`.

### Step 3 - Generate the files (two phases, new in v1.5)

Generation splits by information content: files whose content the framework fixes are stamped
mechanically, and files that encode the Step 2 decisions are written by the model.
Never hand-write what a stamp can emit, and never stamp what a decision shapes.

#### A system of repositories (new in v1.22)

Where Step 2's repository split named two or more repositories, the session writes the system
spec first (Part 4), in the system repository: `system.md` with the bootstrap plan in it, the
contract files the contracts round named under `contracts/`, and the system's founding ADRs.
Before it walks the plan it checks each contract file it wrote against its own format (an OpenAPI
document with an OpenAPI linter, a JSON Schema with a schema validator, at the least a parse) and
fixes what fails, so no repository is stamped against a contract that does not validate. Then it
walks the plan: Phase 1 and Phase 2 below, once per repository, in the plan's order.
Each repository's spec 0001 carries a `Cites:` line naming `system.md`. A system of one
repository skips this paragraph.

The **bootstrap plan** is a `## Bootstrap plan` section of `system.md`: one numbered step per
repository, in stamp order. The system repository's documents come first, then each repository
the split named, a contract's publisher before its consumers. Each step names the repository's
directory (a sibling path such as `../api`), its role paths (agreed in the interview, or read
from its layout in a retrofit), its gate command from the pipelines round, for `/scaffold` to
record, and its `system_spec`, the system spec's path as that repository sees it
(`../shop-system/system.md`) or its URL. For each step the session writes that repository's
answers file with the `system_spec=` line, runs the Phase 1 stamp into its directory, writes
its Phase 2 and its spec 0001, and reports one progress line: `plan step 2 of 3, api: stamped
(exit 0), phase 2 written, spec 0001 cites ../shop-system/system.md`. A stamp exit other than 0,
or a step that cannot be written, stops the plan at that step: the session names it with the
stamp's own message and lists the steps left undone. Resuming is that step, re-run after the
fix. The list is complete and the session walks it; no script loops over it. Because the plan
is in `system.md`, a later session reads where the bootstrap stands, and each step is marked done
there as it lands, the system repository's own commit included.

#### Phase 1, the mechanical stamp (zero model tokens)

With the plugin installed, `/setlist:new` writes a small answers file from the interview: the
project name, the stack, the working mode, UI or not, the model each `opusplan` phase served,
the design surface, the src and tests role paths, the sizing (`sizing=`, the mode Step 1
selected, a record the stamp does not read) and, in a system of repositories, `system_spec=`,
which the stamp records in `.claude/sdd.json` and reads back (new in v1.22). It invokes the bundled stamp script once. The stamp emits every file the framework fixes:
- the directory tree;
- **`specs/TEMPLATE.md`, extracted verbatim from the bundled edition's Appendix C at stamp
  time**, never a second copy someone maintains;
- `specs/STATUS.md`, pre-seeded with the bounded sections (Current state, Spec inventory,
  Open chores, Open questions, Pointers), each header present even when empty;
- `DECISIONS.md` with its empty index table, and the `.gitignore` and `.env.example`
  skeletons;
- **`.claude/settings.json` with `opusplan` (only if verified), the fallback chain, the
  permission rules and the hook wiring**;
- **`.claude/sdd.json`**: the role paths, the gate command `/scaffold` fills, the `gates`
  block with three empty tiers `/scaffold` records, the `scaffolded` flag, and `system_spec`
  where the answers carry one;
- **`.claude/status.json`, the status record (new in v1.12), so a stamped instance is
  structured from birth**. It is born with `setlist_status: 1` and empty maps, valid against
  the grammar the gates read, and `/setlist:checkpoint` is its one writer from the first spec
  on; tell the user this file exists and that checkpoint owns it, in one sentence in the
  hand-off;
- **the four stamped session hooks in `.claude/hooks/`, enabled**: the scope hook, the bypass
  deny (v1.16), session re-grounding, and the Stop hook (v1.14). Beside them sit the trunk
  audit and **the forge check (v1.14)**, with its workflow under `.github/workflows/`, and
  **`.github/CODEOWNERS` carrying the four protected paths under an `@OWNER` slot that phase 2
  fills** (a project that already keeps `CODEOWNERS` at its root or in `docs/` keeps it as its
  ownership file: nothing is stamped beside it, and the stamp prints the four lines to add to it),
  because a required check whose bytes any pull request can edit protects nothing. The ownership
  file is the full set's: a stamp told `profile=solo` does not write it, prints no ownership advice,
  and records `"profile": "solo"` (Part 8c, the solo set);
- the `scaffold` and `verify` skills (`verify` runs `gate_command` when Claude Code asks for it
  before a commit, and refuses nothing; web UIs also get `browser-qa`; the health check ships as
  `/setlist:validate`), the `.claude/agents/qa-verifier.md` stub, the
  `.claude/agents/close-reviewer.md` agent (the close review, Part 5) and the
  `.claude/agents/spec-reader.md` agent (the pre-build reading, Part 7, v1.21);
- **the framework markdown itself, committed into the repo** as the audit trail of which
  edition governed which work (upgrades replace it, Part 8c);
- `docs/design/INDEX.md` as a stub, for UI projects with a design surface, naming the
  surface and the export step;
- **`templates/root/DIAGRAM-HEADER.md`'s four-line header, the shape every diagram file opens
  with (new in v1.15)**, which the stamp carries and phase 2 uses;
- an empty `journal/`;
- `AGENTS.md` beside `CLAUDE.md`, a pointer to it, to this document and to `specs/STATUS.md`
  for agents that read `AGENTS.md`, holding no rule of its own so it cannot disagree with
  them (plugin 2.11.0);
- and skeletons of `CLAUDE.md`, `README.md` and `ROADMAP.md` carrying the invariant golden
  rules (the no-em-dash style rule, the transcript-secrets rule, the role boundary, the read
  budget), with marked slots for phase 2.

Before its first write the stamp asks every directory it writes into, and reads `core.hooksPath`
and `merge.ff` as git will read them, from every file and setting git reads; a link on the way, a
file where a directory goes, a directory that refuses writes or a value that would override the one
it writes refuses the stamp with nothing written, each cause named (plugin 2.20.0). It writes the
git config last and reports the boundary ARMED only after both settings read back; otherwise it
says NOT ARMED and names the remedy. The refresh runs the same check.

Without the plugin, in a session primed with this document, the same split still governs.
Generate the fixed set faithfully from Part 3 and the list above first, without deliberating
over it: only the emitter differs.

#### Phase 2, tailored generation (the part that is the product)

The model writes only what encodes decisions made with the user: the steering docs' content
(structure.md, with its initial L2 container diagram, remains the largest single item), the
founding ADRs (entry plus index row), the first specs (Step 4), `RUNBOOK.md` (Step 5), and
every slot the stamp left marked. No slot marker survives this phase, and `/setlist:validate`
reports any that do.

#### `docs/diagrams/` is seeded HERE, in phase 2, and never by the stamp (new in v1.15)

The reason is the one the split exists for: a diagram is content, and an empty directory of
headers is no diagram. The seed is two files written from the decisions just made: the L1
context view, and the L2 container block in `structure.md` beside the core model. Each opens
with the four-line header and `Synced by: bootstrap`, with node names taken from the role paths
the interview recorded, so they resolve against the tree from the first close. It is a default
line of the round, shown before phase 2 writes it, because its presence ARMS the close's diagram
checks from the first spec onward. That is the intended
state for a project born under this edition, and a user who wants to start without it deletes
the directory.

### Step 4 - Write the first specs
Write a **spike (0000)** for the riskiest assumption, if there is one (in deep and estate mode,
for the riskiest integration the failure-modes round named); **0001**, the
foundational feature, which usually establishes and exercises the core model; and
**0002-0003**, the next solid features. Later features become DRAFTs with their assumptions
listed, or parking-lot rows. Every register line the engineer
answered "ask me later" is carried by spec 0001 under an `## Open questions` heading, by its id,
and STATUS.md's open questions for the Planner name the same ids. In deep and estate mode every
crossing the contracts round left open is one of those questions, by its id. In a system of
repositories each repository's spec 0001 cites the system spec (Part 4) in a `Cites:` line, and
a crossing left open is carried by the spec 0001 of the repository that publishes its contract.

### Step 5 - Hand off
Turn Part 7 into the project's **`RUNBOOK.md`**, with the exact commands for this stack: how
to unpack, init Git, run `/scaffold`, run a spike, the per-feature loop, both QA passes, the
Closing report, the session-end checklist, and `/setlist:checkpoint`. Include the chore-vs-spec
test, when to write a journal entry, the read budget, the model ladder, and the "when things go
wrong" procedures.

### Customization by project type
- **Non-UI** (CLI, library, pipeline): drop `design-tokens.md`, `docs/design/` and Part 5c.
  `structure.md` and a clear module or API boundary matter even more. `docs/diagrams/` is NOT
  dropped with them: it is the architecture surface, not visual design.
- **Backend or service:** `state.md` becomes data, persistence and the request lifecycle; hard
  rules on secrets, auth and migrations come early.
- **Data or ML:** add a doc on provenance, reproducibility and evaluation. Acceptance criteria
  center on metrics and dataset fixtures.
- **Team:** add a contribution and ownership doc, and lean on pull requests and CI.
- **If the human writes code too:** relax spec strictness, and `review.md` becomes lighter.
---

## Part 8b - Retrofit Protocol (adopting the framework on an existing codebase)

> Use this when the codebase exists but the framework does not: legacy code, projects not
> built with AI, projects with no formal methodology. It mirrors Part 8 step
> for step. The whole protocol is planning plus documentation: reading the de-facto `src/`
> and `tests/` is required; editing them is forbidden.

### Step 1 - Inventory (read-only)
Ask one question before exploring (new in v1.22): is this repository the whole system, or one
of several? For several, ask for each sibling's local path or URL and read each one, read-only:
its layout, its languages, its pipeline files, and the crossings it can see (imports, HTTP
clients, queue names). A local path is read in place. A URL is read through a shallow clone
into a temporary directory, removed afterwards, with the engineer's own access. Nothing in a
sibling is written, and a sibling the session cannot read is asked about, never guessed. The
inventory then covers the siblings too, and the interview confirms it.
`/setlist:new` in estate mode reads the siblings of a new repository the same way.

Explore before asking. Identify the actual stack and versions; the de-facto core data model,
meaning the central abstraction the code revolves around, even if it was never reified; state
ownership; error handling as it is practiced, which may differ from what the documents say;
the real test coverage (zero is common); secrets handling; and the riskiest areas. Identify
the de-facto `src/` and `tests/` locations; paths are roles (Part 3), and they may not exist by
those names. The role-path scan's candidates are shown with their file counts, and each role
path is confirmed by the engineer, path by path, before it is written (new in v1.22). Where the
scan finds several code directories, or none, the role paths are asked, never written from the
first candidate. If git history is shallow or squashed, identify the source that can stand in for a
journal (a CHANGELOG, release notes, a wiki) and cite it. The output is an inventory report
shown to the user before Step 2. It proposes the answer to Part 8 Step 1's sizing question
from what it read: the deployables it found, the contributors in the history, and whether the
code runs in production; the interview confirms it. The report stays ephemeral: its findings are summarized in
journal/0001 and feed the traceability of Step 4.

#### Observe, on request, before anything is written (plugin 2.11.0)

A user who wants to see what adopting would mean asks for it
(`/setlist:retrofit --observe`, or a yes to the command's first question). Once the inventory
has found the role paths, the plugin's trunk audit, which carries the close checks, reads the
repository's last 50 merges (`refresh-instance.sh --observe`, in a private clone). It prints
what it WOULD have refused, by commit and code, with the range it read. Nothing is installed
and nothing is written, so the user decides with their own history in front of them. The
bootstrap has no equivalent and needs none: a new project has no history, and Part 8's
interview proposes every decision before a file is written.

### Step 2 - Interview
The interview follows Part 8 Step 1's rules for a structured round, the contract in the first
message, the assumption register, the depth mode the sizing selects and its stopping rule included. A retrofit's
ordinary mode keeps Part 2's stopping rule (one round is right, two is fine, three is procrastination): its
inventory reading comes first, and the one-round shape is a new project's. It adds one question specific to a retrofit: which existing constraints are
**sacred**, meaning they cannot be redesigned in the coming months, and which are
disposable? A new project has nothing sacred yet, and an existing one always does. The team round
applies too, and a retrofit records the team as it works today: its protection, its approvers and
how it treats a stale claim.

Part 8 Step 2's attestation question applies here unchanged, and **the default is still OFF**
(new in v1.11). A retrofit has one extra reason to leave it off at first: the repo's specs
predate the framework, so nothing has an approval to attest to until the first spec goes
ACTIVE under Setlist. Turning it on later
is a config edit. Turning it on now, over a history it cannot describe, is a green that covers
nothing.

### Step 3 - Generate
The Part 8 Step 3 file set, generated in the same two phases, with these differences for a
retrofit:
- Phase 1 runs the stamp in retrofit mode (`/setlist:retrofit` does this; new in v1.5). A file
  the repo already has is never overwritten: the stamp skips it, reports the skip, and the
  framework content merges into the existing file by hand in phase 2. The role paths in
  `.claude/sdd.json` are the de-facto src and tests locations the inventory found.
  `gate_command` is the repo's real full-suite command, and `scaffolded` flips to true once it
  runs, so the gates bind immediately.
- **A repository that governs its agents through `AGENTS.md` alone is told what the new
  `CLAUDE.md` shadows (plugin 2.11.0).** Claude Code reads `CLAUDE.md` where both exist. So
  the stamp prints a notice naming `AGENTS.md` before its first write and leaves the file as
  it is, and phase 2 merges what it says into `CLAUDE.md`. Where the repository carries
  neither, the stamp writes the pointer `AGENTS.md`, as for a new instance.
- **For an estate, the system is written from what exists (new in v1.22).** For a system of
  several repositories, phase 2 writes the system spec (Part 4), `system.md` in the system
  repository, from the inventory: the components as found, the crossings as found, and the
  contracts as found or missing. Each repository's `structure.md` points at it, and each
  repository the engineer adopts is a step of the bootstrap plan (Part 8 Step 3). For a system of
  one repository, phase 2 writes the same as a **System** section in its `structure.md`. Every
  missing piece is an open question, carried by spec 0001's `## Open questions` by its id, and
  the specs that fill the gaps follow, each traced to the inventory. Spec 0001 stays the
  characterization harness (Step 4).
- Steering docs DESCRIBE the system as it is. Wherever the inventory found divergence between
  reality and intent, use the Current vs target callout (Part 4). A retrofit steering doc with
  no callouts is suspicious: either the project is at target everywhere, which is rare, or the
  agent wrote fiction.
- DECISIONS.md is seeded with INFERRED ADRs (Part 4), one per de-facto decision read off the
  code. The **flip ceremony**, in which the human walks the index and confirms or supersedes
  each row, is the first Planner action of the next session, before any spec runs.
- The initial diagrams depict what exists, drawn from the real import or dependency graph and
  never from intent. **A retrofit is seeded like a new project (new in v1.15)**, in phase 2:
  `docs/diagrams/context.md` at L1 and the L2 container view in `structure.md`, both from the
  Step 1 inventory, each `Synced by: retrofit`, with node names taken from the de-facto role
  paths the inventory found. This is the ONE scan-and-draw-fresh a retrofit gets, the
  act `chore/diagram-baseline` performs for an UPGRADED instance, with no second chore
  because the whole retrofit is already a scan the human reviews.
  Show the seeded files before the retrofit commit, the way the inventory was shown. A diagram
  the user cannot read as true of their own code is redrawn now, before it is accepted. Where
  a `diagram_command` exists for the stack, the interview records it.
- No `/scaffold` is emitted, because the project is already scaffolded, and the health check
  ships as `/setlist:validate` (web UIs still get `browser-qa`).
- **A retrofit gets the forge side too (new in v1.14):** the forge check beside the audit,
  its workflow, and the ownership file with its `@OWNER` slot, which the retrofit fills with
  the team that owns the enforcement layer; and the `gates` block. The team round's answer of
  one person writes `profile=solo`, and the ownership file is then left out as in new mode.
  Where the repository already has `.claude/sdd.json`, the retrofit keeps it, and the stamp
  refuses before any write a profile that differs from the one that file records
  (`ST-PROFILE-KEPT`). Requiring the check on the
  trunk is the team's act at the forge, named in the hand-off and never assumed.
- **A retrofit is structured from birth too (new in v1.12):** the stamp writes
  `.claude/status.json` with empty maps in retrofit mode as in new mode. The existing
  specs the inventory found get their entries at their next checkpoint touch, and the stamp
  never back-fills them. Only the UPGRADE path (Part 8c) withholds the record, because only an
  upgrade has history a transcription could misread.
- The retrofit lands as ONE commit on the default branch, with the message prefix
  `framework:`. Spec-scoped commit granularity resumes at the first spec.
- Discoveries during Step 3 are normal. Route them. One that changes a current
  decision becomes a steering edit plus a new ADR. One that changes future work becomes a new
  spec or chore in the queue. One that corrects a gap in the inventory becomes a note in
  journal/0001, since the inventory report is a frozen audit and no wiki.

### Step 4 - The queue
Spec 0001 is normative: **characterization tests around the de-facto core abstraction**.
They are black-box assertions against observable behavior at the current HEAD, and the harness
passes against the unmodified codebase before any other spec lands. No gate in this framework
means anything until that baseline exists. A different spec 0001 requires explicit
justification in its Goal section. Spec 0002 typically reifies the de-facto core into an
explicit form. Every proposed refactor or enhancement runs through the spec-vs-chore test and
traces to a Step 1 finding, and nothing speculative enters the queue.

#### The urgent-fix exception

A fix may jump ahead of the harness spec only if it is small and mechanical, observable on its
own, and blocking daily work. Its Closing report must state: "Pre-harness; the test
harness from Spec NNNN is the retroactive regression net." Its Pass 2 spot-checks the behavior
around the change, beyond the changed lines.

### Step 5 - Hand off
The hand-off is Part 8 Step 5's, plus one line in RUNBOOK.md saying when the retrofit
happened, where the record lives (journal/0001), and that the flip ceremony for the inferred
ADRs is the first planning action.

### The forge check alone (new in v1.28)

Some repositories want the forge check and nothing else: no session layer, no git hook, no
spec. `/setlist:retrofit --forge-only` adds the check to an existing repository alone. It
writes `profile=forge` and the trunk into the answers, and the stamp then writes five files
and nothing else: the workflow, the check (`.claude/hooks/forge-check.sh`), the hook library
the check sources (`.githooks/setlist-hook-lib.sh`), `.claude/sdd.json` recording the trunk,
`"profile": "forge"` and the plugin version, and the stamp record. It writes no git setting
and arms nothing, so no local hook of this plugin runs and a push straight to the trunk is
read by nothing. It reads two answers, `profile` and `trunk`, and refuses no other line.

- **What the check asks under forge.** It reads the profile from the trunk's config, the
  base of the pull request (the head's only on the pull request that adds it). It scans each
  pull request's commits for secrets, runs `gates.push` where the config names one, parses the
  Mermaid blocks under `docs/diagrams/`, refuses a head that is not an instance, and reports
  how the trunk is protected. It asks no spec question: no close verification, no attestation
  walk, no trunk audit and no ownership bridge, and its pass line says so. It governs the
  merge button only where the trunk requires it, as Part 6 says for every instance.
- **What it refuses to add over.** An existing `.claude/sdd.json` (an instance is never
  stamped down to the check alone). The config alone, with nothing else of a stamp beside it,
  is what `/setlist:remove` leaves: delete it in a pull request of its own and merge that, then
  add the check on a branch of the trunk in a second pull request. A repository whose hooks
  path is `.githooks` (read as the directory git runs hooks from, however it is spelled), whose
  `.githooks` holds a `pre-push` hook, or whose `.claude/hooks` holds a trunk audit is refused
  (`ST-FORGE-CARRIES-MORE`), every finding named and a Next line for each: every later reader
  would read more than the forge set there, so this release does not add the check beside those
  hooks. An answered trunk that is no branch
  of this clone, and with no answer a branch that is neither the remote's default nor the only
  local branch, are refused naming the trunk answer.
- **The pull request that adds it** is judged under the config it adds. A branch forked
  before the adoption carries no config, and its pull request is refused as not an instance:
  merge the trunk into that branch first.
- **No pull request lightens the check it is judged by.** A head that records `forge` over a
  base whose `.claude/sdd.json` does not is refused (`FC-NOT-AN-INSTANCE`), into any branch. Forge is honoured only
  where the tree that records it carries no stamp record of another mode, no `.githooks/pre-push`
  and no `.claude/hooks/trunk-audit.sh`; anywhere else every question is asked, with a report
  naming what was found (`FC-PROFILE-FORGE-OVER-SET`).
- **The refresh.** `/setlist:upgrade` refreshes the check and the library, records the version
  over them, delivers the workflow where it is missing and nothing else, and arms nothing. A file
  nobody changed since the add is
  replaced with no backup, and the record moves with it. It refuses a forge config on an instance
  that carries more (a record of another mode, the hooks path at `.githooks`, a `pre-push` hook
  or the trunk audit; `ST-PROFILE-FORGE-OVER-SET`), every finding named, before it reports
  anything. A forge add is refreshed or grown only by a plugin at least as new as the version
  it records: an older plugin's `/setlist:retrofit` over it arms the clone, puts back a check
  that reads no key and keeps the add's record; the newer `/setlist:upgrade` then refuses, and
  its Next line sets the profile and takes that record out in one commit. A refresh that meets
  the add's record under another set refuses it (`ST-FORGE-RECORD-KEPT`).
- **The grow from the forge check alone,** to the solo set, is one step: on a branch of the
  trunk, run `/setlist:retrofit` with the solo answer. The stamp reads `"profile": "forge"`,
  keeps the trunk the config records, writes the solo set (the add's workflow is kept; its
  check and library are delivered with the hook set, one that differs kept as a
  `.setlist-backup`), merges `.claude/sdd.json` keeping every key it carried with
  `profile` solo (a declared `audit.baseline` is kept, else one is recorded at the commit that
  added a Setlist pre-push where the trunk's history holds one, else at the local trunk's
  tip; a config with no `gates` block gets the one its `gate_command` is read as), writes one record naming the
  forge files and the new ones, and arms the clone. It refuses before any write where the
  branch does not contain the trunk's tip, where the local trunk is behind its remote-tracking
  branch, or where the record is not the one the add wrote. `/setlist:upgrade grow` refuses a
  forge add and names this step (`ST-GROW-FORGE`). Commit the result as one pull request; it is
  judged under forge, its base. Merge the grow pull request before any other: a pull request
  merged on the trunk after the grow branch is cut and before the grow merges is a merge after
  the baseline that no local hook saw, and the first push from the armed clone names it
  (`SLH-UNSPECCED-MERGE`); one commit setting `audit.baseline` to that merge clears it. A stamp
  with any other answer over a kept forge record is refused (`ST-FORGE-RECORD-KEPT`). Where the
  forge record is gone, the forge files present and equal to this plugin's bytes are named in
  the new record, so a later remove takes them. A grow that stopped part way leaves the solo set
  beside a config and a record that still say forge, unarmed: the grow run again and the refresh
  both name that state and write nothing, and the Next line says to take out what the earlier
  run wrote (`git stash -u`) and run the grow again.
- **The remove.** `/setlist:remove` takes the four files and the record, leaving and naming
  any of the four changed since the add (`.claude/sdd.json` once it names `gates.push`), and the
  check and the library it loads while a workflow it leaves still runs them, and
  says of the two git settings that the forge check alone never sets them, whatever they hold. A forge record
  beside a Setlist `.githooks/pre-push` or a trunk audit, armed or under another set, is
  refused (`ST-FORGE-RECORD-KEPT`); a pre-push of the repository is left, named.
---

## Part 8c - Upgrade Protocol (migrating a project to a newer framework edition)

> Use this when the repo already runs an earlier edition of this framework. An upgrade is a
> planning-and-documentation act with the same boundary as a retrofit: reading `src/` is
> permitted (for example, to draw a truthful diagram); editing it is not.

- **Timing.** Prefer the window between specs. If a spec is ACTIVE and waiting is not viable,
  pause it cleanly first: commit, update STATUS.md, and write a **resume prompt** for the
  build in flight (the spec, its remaining criteria, the branch state), so the build resumes
  grounded after the upgrade lands.
- **Plan first.** Diff the repo's framework files against the new edition and list every gap.
  Ask one structured round, real forks only, with defaults recommended inline.
- **Read the verdict delta before anything lands (plugin 2.11.0).** The upgrade runs the
  instance's stamped trunk audit and the new plugin's over the instance's last 50 merges, each
  under the configuration it would read at the next push (the new side with the baseline the
  refresh would record). It prints both frames, what the new edition would refuse that the old
  allowed, and the reverse (`refresh-instance.sh --delta`, in a private clone). It refuses
  nothing and writes nothing, and it is read beside the drift report, so an upgrading instance
  meets no surprise at its next push.
- **Execute on a single chore branch** (`chore/vNN-migration`). The whole upgrade is one chore
  with one archive line in STATUS.md.
- **Relocate verbatim; annotate, never rewrite** (Part 4, Historical text). Content that moves
  (post-mortems into Closing reports, scaffold logs into journal/0001) moves word for word,
  under a provenance banner stating where it came from and anything now known to be stale.
- **Style rules are forward-only.** New content follows the new edition. Existing and
  relocated text is not retrofitted.
- **One umbrella ADR** records the edition change as a whole, with its index row, naming the
  conventions adopted. Respect reserved ADR numbers, and state the next free number inside the
  entry.
- **Replace the committed framework markdown** with the new edition in the same commit. Since
  the setlist cutover the committed copy is always named `setlist.md`. An instance coming from
  an earlier edition renames its committed edition file to
  `setlist.md` in that same commit, as a git rename, so the history survives.
- **Refresh applies to unmodified stamped copies only (new in v1.6).** The upgrade refreshes
  stamped files the framework fixes (`specs/TEMPLATE.md` from the new edition's Appendix C,
  the hooks, the stamped skills) where the instance's copy is unmodified. A customized copy is
  a fork to surface, and never a file to overwrite. Keep the customization, record it under
  the umbrella ADR's accepted deviations, and fold the new edition's delta in by hand where it
  matters.
- **Upgrades deliver stamp parity.** Whatever the current stamp emits for a new instance and
  the repo lacks (a hook, the `.claude/agents/qa-verifier.md` stub, `AGENTS.md`, a config
  key) is stamped in by the upgrade, subject to the unmodified-copies rule above. For example, an
  upgrade of a pre-v1.8 instance delivers
  `.githooks/` (`pre-commit`, `pre-merge-commit`, `pre-push`, `setlist-hook-lib.sh`), plus
  `trunk-audit.sh` into `.claude/hooks/` (the audit `pre-push` runs, whose findings refuse the
  push), and sets
  `core.hooksPath` and `merge.ff = false`.
- **Mention the `attestation` block, and migrate NOTHING (new in v1.11).** Stamp parity above
  delivers the key as `"attestation": {"required": false}`, which is OFF and is byte for byte
  the behaviour the instance already had. **Do not turn it on as part of an upgrade.** Turning
  it on means deciding where the signing key lives, which is a statement about the project's
  threat model and no migration step. A key the build process can reach lets a headless run
  sign its own approval, so switching it on without that conversation hands somebody a chain
  whose strength nobody established. This is BL-005's own precedent applied twice. The
  `Spec-hash` field was mentioned and never back-filled, because a hash computed today over a
  spec approved months ago attests to nothing, and an approval manufactured during a migration
  attests to less. Tell the human that the block exists and what `signer` custody costs and
  buys, and let them decide in a session of their own.
- **Mention the status record, and migrate NOTHING (new in v1.12; BL-005's precedent applied
  a third time).** An upgrade never creates `.claude/status.json`. Stamp parity above
  EXCLUDES it, because the one path that may create the record unattended is a
  birth, where there is nothing to transcribe and so nothing to launder. Until the file exists
  the instance is a legacy instance and loses nothing it had: the page readers keep deciding,
  byte for byte. **Opting in is `/setlist:checkpoint`'s one-time transcription, confirmed by
  the human.** Checkpoint reads STATUS.md, lists exactly what it would record (each spec's
  number and lifecycle state, each chore and its state), and writes the file only after the
  human confirms the list. An automatic transcriber would read the page
  with the frozen readers one last time and write their output into the authoritative record,
  turning "a reader may misread a page" into "a reader's misreading is now the record". A human
  confirming the transcription is the difference between migrating data and laundering it.
  Transcribed closed specs carry no close facts, correctly: the record manufactures
  no evidence about closes it never saw, and only specs closed AFTER the record exists are held
  to the record's close facts.
- **The solo set and the grow (new in v1.28).** One key, `"profile"` in `.claude/sdd.json`,
  decides what a stamp writes and a refresh delivers, never what a git hook decides (under
  `"forge"`, Part 8b, it also decides which questions the forge check asks). Absent, it is
  the full set, which is every instance an earlier release stamped. `"solo"`, written only by a
  stamp told `profile=solo`, leaves out `.github/CODEOWNERS`: a one-person repository has no
  second reviewer to name, so the owner slot would stand for ever. The refresh reads the key
  after the direction of the move and never delivers what the profile leaves out; its report
  says the profile and what it found (the file absent, present and left in place, or a project's
  own ownership file, or a key recorded after a full stamp, which the stamp record shows). A value
  this plugin does not know is refused (`ST-PROFILE-UNKNOWN`) with nothing written. The grow is
  `refresh-instance.sh --apply --grow` (`/setlist:upgrade grow`): it removes the key in the same
  config write and delivers the difference, one step per run; run again it says there is nothing
  to grow. On a forge add (`"profile": "forge"`, Part 8b) the refresh refreshes the check and its
  library and delivers the workflow where it is missing; it refuses the grow (`ST-GROW-FORGE`), naming Part 8b's one step, the
  retrofit with the solo answer. There is no
  scripted move the other way. An existing one-person instance takes the
  hand route: add `"profile": "solo"` to `.claude/sdd.json` and delete its unfilled
  `.github/CODEOWNERS`, in one commit through a spec or a chore, since both are protected paths.
- **The v1.14 delta: the forge side, the Stop hook and the `gates` block (new in v1.14).**
  `refresh-instance.sh --apply` delivers the forge check beside the audit, under the audit's
  backup discipline. It delivers the Stop hook with the other four, its `settings.json` entry
  restored from the template, which the wiring check now enumerates on the Stop event. It
  delivers the two wiring files, `.github/workflows/setlist-forge-check.yml` and
  `.github/CODEOWNERS`, when ABSENT, the ownership file unless the profile leaves it out (the
  solo set, above). The ownership file is not delivered where the project keeps
  one at its root or in `docs/`, because the forge reads only the first of the three places; the
  refresh names that file and the protected paths it does not yet put under an owner. When
  either differs from its template it is LEFT AS IS,
  and the divergence is reported BY FILE, in report mode and on `--apply`, because both are the
  team's own (a runner label, a matrix; the `@OWNER` slot and the paths the team adds). An
  ownership file that does not name the fourth protected path, `/.github/`, is told so by path.
  The `gates` block IS migrated, the one exception to BL-005's precedent, because the
  migration changes no verdict: `close` and `push` are written from the single `gate_command`
  and `commit` is left empty, which is exactly what the reader returns for an absent block. A
  present block is left alone. `forge` custody stops refusing on the day of the upgrade
  wherever the stamped check is in the tree. Requiring the check on the trunk is the team's act
  at the forge, and the check reports until they do.
- **The v1.15 delta: the diagram half is DETECTED and MIGRATED NOT AT ALL (new in v1.15;
  BL-005's precedent applied a fourth time).** An upgrade never creates `docs/diagrams/`, never
  redraws the instance's one diagram, and never turns the close checks on. It only
  reports, in one line, that the instance has a `structure.md` with a Mermaid section
  and no `docs/diagrams/`, so it is drawing at one altitude while the edition now describes
  three. Everything else waits for `chore/diagram-baseline` (Part 5b), a chore the human cuts,
  because seeding the altitudes means SCANNING THE CODE AND DRAWING FRESH. A drawing produced
  during a migration and never reviewed is the laundering the record's own rule was written
  against. The bundled `specs/TEMPLATE.md` gains the Design sketch block through the ordinary
  refresh of unmodified copies, and a spec written before the block existed is not rewritten to
  have one. Until the chore lands, the instance's diagram field answers as it did, and
  every reader behaves as in v1.14.
- **The v1.16 delta: two session hooks LEAVE, and the upgrade REPORTS them and removes
  nothing (new in v1.16).** The commit gate and the close
  gate, the two Bash advisory gates, are no longer stamped. The bypass deny is stamped in their
  place as the one PreToolUse refusal on Bash, and its `settings.json` entry is restored from
  the template like any other. **A new instance gets the deletion, and an existing instance
  gets a REPORT until its owner takes it.** `refresh-instance.sh` never removes a file from
  someone's repository on its own authority, by the same precedent by which it chains another
  hook manager and does not displace it (v1.19). In
  report mode and under `--apply` alike, it names `.claude/hooks/commit-gate.sh` and
  `.claude/hooks/close-gate.sh` where they are still present, names the `settings.json` entries
  that still run them, and prints the exact edit that removes exactly those, which the owner
  runs. The report changes no exit status, because a stale advisory gate permits and the git
  hooks carry every refusal. Until the edit is taken, the two gates keep running on every Bash
  call. A fork of a retired hook is reported and left alone. Record the edit, taken or
  deferred, under the umbrella ADR.
- **The v1.17 delta: two stamped hooks change byte for byte, and the upgrade REPORTS edition and
  binding drift (new in v1.17).** Nothing is removed from an instance and no `settings.json`
  entry moves, so this delta asks for no hand edit. Two hook files differ.
  `scope-hook.sh` carries its reason in `additionalContext`, the PreToolUse field Claude Code
  adds to the model's context and does not drop on `allow`, so the advisory reaches the agent
  for the first time. `stop-hook.sh` is silent when the project root has no `.git` entry of any
  type. Both arrive through the refresh's existing CHANGED arm ("bytes differ, would be
  replaced"). **And the refresh now reads the instance's
  own prose against this edition.** It reports every `edition v1.N` in `CLAUDE.md`, `AGENTS.md`
  (since plugin 2.11.0), `RUNBOOK.md`, `specs/TEMPLATE.md` and the instance-owned skills that is
  not this edition. It reports every sentence naming a model-ladder tier beside a model alias
  that Part 2 binds to a different tier. Each is reported with its file, its line, the string
  found and the value this document holds (`SLH-EDITION-DRIFT`, `SLH-BINDING-DRIFT`). The report
  reads the edition from this file's own Edition header and the bindings from Part 2's table, so
  it holds no copy of either. It names history by rule, never by judgement: it compares neither
  a fenced block nor a blockquote, and it prints how many lines it passed over. And it REPORTS,
  never rewriting a word and changing no exit status, because prose in somebody's repository is
  theirs. **The migration chore does not close while a listed line stands.** This is the class
  that let an instance upgraded to v1.14 keep a `CLAUDE.md` header naming v1.6: a stale edition
  string in phase-2 prose is in no changelog delta, so no rewrite driven by a delta ever reaches
  it, and until v1.17 nothing else looked. Since v1.19 the report's last line names Claude
  Code's `/doctor prompt-audit` (the compatibility table, row H10), which reads the same kinds of file for
  prompts written for older models and for stale paths. The two answer different questions,
  and the report says which asks which.
- **The v1.18 delta: the audit's baseline is RECORDED, the stamped hooks change, and one hand
  edit is optional (new in v1.18).** When the refresh delivers the git hooks, or finds them
  delivered earlier with no key, it records `audit.baseline` in `.claude/sdd.json`, in the same
  write that records `plugin.version`, so the migration commit carries it. The baseline is the
  commit that added `.githooks/pre-push` when the hooks were delivered before, or the trunk's
  tip when they are delivered now. The refresh never overwrites a key already there, and it
  reports the key beside `core.hooksPath` and `merge.ff`. **An instance whose history predates
  its git hooks stops needing the per-push escape once the refresh records the baseline**, and
  the migration commit is the one that carries it. The stamped hooks, the audit and the forge
  check arrive through the refresh's existing CHANGED arm. The refresh leaves two things alone,
  because each is the team's own file. It leaves `.claude/settings.json`'s `permissions`
  alone, so an upgraded instance keeps `Read(.env.*)` and the earlier Bash entry until someone
  narrows them by hand to the names Part 3 lists; the only cost of not doing so is that
  `.env.example` stays unreadable to the session (to the Read tool, and since v1.22 to `cat`). And it leaves a trunk's protection alone, so under `forge` custody a team turns
  on "Require review from Code Owners" before upgrading, or the check refuses its next closing
  pull request (`FC-NO-CODE-OWNER-REVIEW`).
- **The v1.19 delta: new rules dated by the version the refresh records, one agent and one
  pointer stamped, and nothing judged backwards (new in v1.19).** The refresh records
  `plugin.version` 2.11.0 in the migration commit, and that record is what puts the close
  review, the overlap refusal and the merge-edit report in force. Each is dated by the plugin
  version a close's own `.claude/sdd.json` records, so a close made before the upgrade is never
  asked for a `close-review` block, never compared for an overlapping `Owns:` set, and never
  reported for a merge edit. Read the verdict delta before `--apply`: it is the reading of the
  instance's own last merges under both audits. The stamped hooks, the audit and the forge check
  arrive through the CHANGED arm, and the new `scope-hook.sh` answers no permission prompt. From
  the upgrade on, Claude Code's own edit prompt appears on the writes it watches, as the
  session's permission mode decides. `.claude/agents/close-reviewer.md` and `AGENTS.md` arrive
  where missing, and are reported by diff where the project has its own. Where another hook
  manager holds `core.hooksPath`, the refresh chains it and records `hooks_chain` in
  `.claude/sdd.json`, which the migration commit carries with the pass-throughs under
  `.githooks/`.
- **The v1.20 delta: a `verify` skill stamped, the audit's codes, and nothing by hand (new
  in v1.20).** The refresh delivers the changed audit, the stamped hooks and the forge check
  through its existing CHANGED arm. Since plugin 2.12.0 two template files arrive through the
  same arm: the `verify` skill, new to every instance, and the close reviewer, whose tool list
  moved. A copy that differs is replaced, and the previous one is kept beside it as
  `.setlist-backup`; a backup an earlier refresh made is kept and never overwritten. The refresh records `plugin.version` 2.12.0, which dates no new rule, so
  nothing in the instance's history is judged differently. Read the verdict delta before
  `--apply`. Each refusal the old audit printed as a sentence alone now carries its code, and
  the delta keys the old sentence by its new code, so an unchanged verdict reads as unchanged.
  The model each phase served (`models` in `.claude/sdd.json`) is written only by a bootstrap
  probe and never migrated, so `/setlist:validate` compares a phase's served model only where
  one is recorded. The stamped deny and ask rules hold from the build in row H15 of the compatibility table, and validate
  reports a CLI below that floor.
- **The v1.21 delta: the delegated tier, the spec reader, the bypass deny blocking on failure,
  and one offered edit (new in v1.21).** The refresh delivers three agent files through its
  CHANGED arm: `qa-verifier`, now on the delegated tier (`model: haiku`), which the refresh never
  delivered before, so a domain-adapted copy is kept as `.setlist-backup` beside the new one;
  `close-reviewer`, which gains an `effort:` default and the effort line it writes; and
  `spec-reader`, new, the pre-build reading at approval. It delivers the changed hook library
  (the commit layer refuses a failed git call by name, and the close-review reader accepts the
  effort line), the verify skill (its run delegated) and the audit through the same arm. The
  bypass deny's `"onFailure": "block"` lives in `.claude/settings.json`, which the refresh never
  edits, so its report prints the one `jq` edit where the entry lacks the key, and the upgrade
  offers it as one edit the owner takes or declines; it needs the build in row H17, and an older
  one ignores the key and runs the hook as before. The forge check now reads the forge's answers
  only from the file its workflow writes, so a `.github/workflows/setlist-forge-check.yml` from
  before v1.21 is reported STALE with the one edit that replaces it with the template's, which the
  upgrade offers the same way; until it is replaced the check asks the forge nothing and refuses
  under forge custody. The upgrade also offers golden rule 13 (Part
  4), in the template's words, as one edit to the instance's `CLAUDE.md`. Part 2's table gains
  the Delegated work row, and its Binding column names aliases and tiers only, so the drift
  report reads the same aliases as before plus `haiku`. The refresh records `plugin.version`
  2.13.0, which dates no new rule: the effort line is optional, so every close already in the
  history reads as it did.
- **The v1.22 delta: hooks and two agents through the refresh, two additive keys read when
  present, one offered settings edit, and the design surface on `/design` (new in v1.22).** The
  refresh delivers through its CHANGED arm the hook library and the three git hooks (a local replace
  ref no longer substitutes a commit for any git read; a `symbolic-ref` git cannot answer is refused
  by name at the merge hook and at `pre-commit`'s landing path; on an empty remote `pre-push` audits
  the declared trunk alone and names every other pushed branch unaudited), the trunk audit, the
  re-grounding hook (it names the remote's other spec branches from the last fetch, offline), and
  the `close-reviewer` and `spec-reader` agents, which now read the assumption register; a differing
  agent copy is kept as `.setlist-backup` beside the new one. Nothing in the instance's own files is
  migrated. The `Driver:` line is written by the next ACTIVE flip and read where present; the
  `Cites:` and `Contracts touched:` lines are optional and read by no hook; `system_spec` and
  `stale_days` are additive keys in `.claude/sdd.json`, absent reading as before (`stale_days` as 7),
  and the refresh keeps a recorded `system_spec` and names it; the Assumptions sections of
  `product.md` and `tech.md` arrive with the next default written down. `specs/TEMPLATE.md` is
  refreshed from Appendix C as in every upgrade, so it gains the `Driver:`, `Cites:` and `Contracts
  touched:` lines, and its `Design contract:` line names the committed redline. The refresh never
  edits `.claude/settings.json`, so the upgrade offers one edit the human takes or declines: the
  earlier Bash entry for reading environment files replaced by the template's `Bash(cat <name>)`
  entries for the seven names, which deny the same secret files and let the session read
  `.env.example` from the shell; declining costs only that. A UI instance's design surface is
  Claude Code's `/design` (Part 5c): the upgrade offers the stub `docs/design/INDEX.md` where it
  is absent, and tells the human that a design locked on the standalone design site is committed
  under `docs/design/` before that site closes (the compatibility table, row P1),
  because its chats and comments do not move. The edition's three files are replaced as
  in every upgrade. The refresh records `plugin.version` 2.14.0, which dates no new rule; read the
  verdict delta before `--apply`.
- **The v1.23 delta: the hooks through the refresh, two push refusals dated by the stamp, one
  optional record key, nothing migrated (new in v1.23).** The refresh delivers through its CHANGED
  arm the hook library, `pre-commit` and `pre-push` (the status record's shape check admits the
  `driver` key; `pre-push` refuses a spec branch pushed before its flip is on the trunk and a spec
  number the remote carries under another slug), the trunk audit (the same shape check), and the
  re-grounding hook (a linked worktree on Git for Windows reads its repository's fetch age). Nothing
  in the instance's own files is migrated: a record without `driver` reads as before, and the key
  arrives with the next ACTIVE flip. The refresh records `plugin.version` 2.15.0, and that stamp is
  what puts the two refusals in force: each is asked of a pushed commit whose own `.claude/sdd.json`,
  or whose fork point from the trunk (since v1.25), stamps 2.15 or later, so a branch cut before the
  upgrade is not asked until it merges the trunk,
  and a branch cut before the upgrade refuses a record that carries the key as
  `SLH-RECORD-MALFORMED` until it does (Part 3). An instance without `.claude/status.json` is not
  asked by the flip refusal and is asked by the number refusal. The edition's three files are
  replaced as in every upgrade; read the verdict delta before `--apply`.
- **The v1.24 delta: the audit and the hooks through the refresh, the audit beside its library,
  the agents and the verify skill, one rule offered, nothing migrated (new in v1.24).** The refresh
  delivers through its CHANGED arm the hook library (staged names read NUL-separated, a control
  character in a name refused as `SLH-PATH-CONTROL-CHAR` at every commit that stages it), `pre-merge-commit` (it
  reports a stamp written down), `pre-push`, the trunk audit (the frame never at the tip, refused as
  `SLH-BASELINE-AT-TIP` where no remote tip can be read; `SLH-VERSION-DOWN`; the pushed tip's own
  configuration named on the report's `config:` line; the trunk matched by name and the live remote
  HEAD), and the forge check (a pull request touching `.claude/sdd.json` reported by name). The
  audit and the library are delivered together, because an audit beside a library of another
  interface refuses as `SLH-AUDIT-LIBRARY` and audits nothing. The three agents and the verify skill
  arrive as stamped files: the close reviewer reads the diff from `.git/setlist-close-review.diff`
  and carries no Bash. The stamped `CLAUDE.md`'s delegation rule gains one sentence (where no
  subagent can be started, the session runs the phase itself, once, and its journal line names the
  model), offered for the human to take or decline. Nothing in the instance's own files is migrated.
  The verdict delta may read the new frame refusal on a history merged in the adoption shape, as
  information, so it is read before `--apply`. An instance stamped before 2.16.0, or upgraded to
  it, carries no `.claude/stamp-record.json`: `scripts/unstamp.sh` there (`/setlist:remove` shows its
  plan and hands over its command from v1.27) removes only the files
  equal to the plugin's bytes and says it cannot know the two git settings' earlier values. The
  refresh records `plugin.version` 2.16.0, which dates no new rule. The edition's three files are
  replaced as in every upgrade.
- **The v1.25 delta: the hook set as one, the em-dash switch, the PowerShell matcher, two rules
  offered (new in v1.25).** The refresh delivers the three hooks, the library, the audit and the forge
  check to every worktree as one set, a linked worktree and an instance below the top included, and sets
  `core.hooksPath` and `merge.ff` only from the main worktree; it records the version only where all six
  are this plugin's bytes, and otherwise keeps the version the instance records and names the files
  (`SLH-VERSION-UNRECORDED`). It writes `"scans": {"emdash": true}` into an instance upgraded from below
  2.17.0 that has no `scans` key, so the instance keeps the scan it had; a branch cut before the upgrade
  commit reads the scan off until it carries the key. The template's bypass deny matches
  `Bash|PowerShell`; the refresh never edits `.claude/settings.json`, so an instance stamped before reads
  that entry `NOT WIRED IN A WAY THAT RUNS THEM` at exit 3 until its matcher is edited to the template's,
  the one edit the upgrade offers, with the `_comment` that now points at Part 3 and the compatibility
  table. The stamped `CLAUDE.md`'s golden rule 10 (the stops named) and rule 1 (following the switch)
  are offered for the human to take or decline. Nothing in the instance's own files is migrated. The
  refresh records `plugin.version` 2.17.0. The edition's three files are replaced as in every upgrade.
- **The v1.26 delta: the refusal line, the audit record, the index (new in v1.26).** The refresh
  delivers the hook set as one, as in v1.25: the library prints the refusal index's line last on a
  refused commit, merge or push, and the audit keeps `.git/setlist/audit-record` in each clone, so the
  first push after the upgrade walks the whole frame once (the audit's bytes are in the record's key).
  The edition's three files are replaced as in every upgrade, so the project's own copy carries Appendix
  D. The session hooks differ in comments and in message lines set on several lines that print the same
  words, and are replaced with a backup, as every refresh does.
  Nothing in the instance's own files is migrated, and no stamped settings entry changes. The stamped
  `CLAUDE.md`'s golden rule 13 gains one sentence in the template ("Planning is never forked, phase 2
  for each repository of a system included: a fork spends the parent session's model on a copy of the
  parent's context."), which the upgrade offers and the user takes by hand, as every template rule
  change. The refresh records `plugin.version` 2.18.0.
- **The v1.27 delta: the Next line, the stamp's refusals (new in v1.27).** The refresh delivers the
  hook set as one, as in v1.25: every git hook and session hook differs from 2.18.0 in comments and
  in printed refusals, each refusal ending with its Next line, and is replaced with a backup, as
  every refresh does. The edition's three files are replaced, so the project's own copy carries the
  Next lines in Appendix D. No stamped settings entry changes and nothing in the instance's own
  files is migrated. The refresh records `plugin.version` 2.19.0.
- **The v1.28 delta: the hashed range outside a fence, the role that names nothing, the handle
  asked, the solo set and the forge check alone (new in v1.28).** The refresh delivers the hook set
  as one, as in v1.25: the hashed range ends at the first `## Closing report` line outside a fenced
  block in the hooks, the audit and the hash script alike; a role that names no directory is refused
  `SLH-ROLES-SHAPE`; an audit that crashes or ends without its count line is refused
  `SLH-AUDIT-CRASHED` at push and at the forge check; the forge check reads `"profile"` from the
  base and asks no spec question under `"forge"`; and every script refuses by code with one Next
  line. The regrounding and scope hooks differ in comments and in bounding every outside value
  they print, and are replaced with a backup. Before its first write the
  refresh checks every directory it writes into and the two git settings as git will read them,
  and refuses with nothing written. An instance stamped before has no `"profile"` key and reads as
  the full set: nothing is left out and nothing is offered. The solo set and the forge check alone
  are new stamps (the solo bullet above, and Part 8b); a stamp of either records 2.20.0, so a plugin
  older than 2.20.0 refuses to refresh it as a move backwards. Three things can meet an upgrading
  instance. An instance whose roles hold `""`, `.`, `./` or `/` is refused at its first commit
  after the upgrade until that entry is replaced with the real code paths or removed. A spec
  approved before the upgrade that quotes the Closing report heading in a fence, whether or not its
  real heading follows, reads SPEC DRIFT and, with attestation on, is refused `SLH-ATTEST-STALE`
  until it is re-approved.
  An instance with no `identity.user_email` is asked for the Driver handle, with no value offered;
  without it an unattended flip parks and names the edit that ends it. No stamped settings entry
  changes and no file of the instance's own is migrated. The edition's three files are replaced
  as in every upgrade. The refresh records `plugin.version` 2.20.0.
- **Accepted deviations are recorded, and never erased.** If the repo keeps a non-canonical
  layout (paths are roles), say so in the umbrella ADR; a future chore can relocate it.
- **Close like any chore:** the gates pass (docs-only, so the results must match the ones
  before the migration), a journal entry, the bounded STATUS update with a named next action,
  and a merge with `--no-ff`.
---

## Part 9 - The framework health check

The framework itself is a living document, revised between projects. When auditing it:

1. **Read the previous version's journal first.** It holds the filter and the context the
   audit needs; skipping it produces findings the journal already invalidated.
2. **Then ask: "what has changed since this was written?"** Tooling, models, workflow, the
   developer's mode. This surfaces structural drift. Only then ask "what would this
   project's experience add?", which surfaces additive insight. Both matter, and the first
   gets skipped unless someone asks it on purpose.
3. **Audit for original gaps** the new evidence highlights, beyond the additions.
4. **Trace every proposed addition to an Appendix A principle.** If it does not trace, it
   goes to the parking lot until a project supplies the evidence. Convergent evidence, the
   same need surfacing in independent contexts, is the strongest signal to promote; findings
   from a single context default to the parking lot. One project taken deep can supply
   convergence on its own when the same need recurs across many specs, which is how the
   design surface earned Part 5c.
5. **Prune.** Ask which earlier additions got used, and cut what sat unread.
   Frameworks decay by accreting. If a revision makes session
   zero more expensive, that revision is wrong.

---

## Part 10 - Quick-start summary

1. Install the plugin (`/plugin marketplace add AlexCiortan/setlist`, then install `setlist`)
   and run the entry command: `/setlist:new` for a new project, `/setlist:retrofit` for an
   existing codebase, `/setlist:upgrade` for an earlier framework edition. No plugin? Prime an
   AI Planner with this document and name the entry mode; the protocols (Parts 8, 8b, 8c) are
   identical.
2. It reads what has changed since this edition, asks you one round of numbered items with its
   defaults shown, makes the foundational decisions with you, and generates your tailored
   framework, including your `RUNBOOK.md`.
3. Unpack into a repo and run `/scaffold`. `/setlist:validate` checks the instance's health
   after that.
4. (Optional) Run a spike to validate the riskiest assumption.
5. Per feature, follow the operating loop (Part 7, or your RUNBOOK): the spec in plan mode
   (with the design intake first if the entry is design-heavy, Part 5c), the branch, the
   build, QA Pass 1 with its report committed, QA Pass 2 with a spot-check, design QA where it
   is bound, the Closing report with its diagram field, the session-end checklist, and the
   close through `/setlist:checkpoint`.
6. Between specs: chores. At a stage boundary: the transition session (Part 7b,
   `/setlist:gate`). For the next spec: Shift+Tab, and STATUS.md re-grounds the session.
7. Repeat. The repo remembers everything, and the sessions are disposable.
---

## Appendix A - The principles behind the mechanics (the "why")

The durable ideas; everything in Parts 1-10 is one implementation of them.

- **Durable memory beats clever context.** AI context is fragile; written
  decisions re-ground any session. The foundation everything rests on, and the reason the
  memory files (STATUS.md, the ADR index, the architecture diagram) must stay *bounded and
  truthful*: a memory that grows with project age stops being cheap to load, and a memory
  that lags reality confidently lies.
- **Constraints are a feature.** Locking the stack, scope, data model, and design system
  *reduces* the agent's freedom to drift and *increases* coherence.
- **The bottleneck is review, and generation is cheap.** Throughput is gated by how fast and
  how well you can review. Optimize for reviewability: small commits, tests that read as a
  behavior spec, plain-language summaries, pure logic kept isolated, and diffable artifacts
  (which is why diagram source is text, never binary).
- **Sequential beats parallel for coupled work.** Parallel agents shine on independent tasks
  and cause incoherence when everything shares a core model. One feature at a time, one
  branch. The rule guards writes: read-only research (inventories, probes, verification)
  parallelizes freely.
- **Validate feel before building structure.** The cheapest time to learn the central
  assumption is wrong is week one, via a throwaway spike.
- **Tests review the logic so the human doesn't have to read every line.** Why
  correctness-critical logic stays pure and framework-free: it's the part that's both most
  important and most testable.
- **The tools change; the loop does not.** Roles, specs, gates, and the QA loop are the
  contract; any specific tool (a chat surface, a CLI, a browser extension, a model alias) is
  a binding. When tooling churns, rewrite the binding and keep the loop, as v1.2 did with
  Part 2 and v1.4 with the QA binding and the model ladder.
- **Candour about limits.** No framework guarantees working code or catches "technically
  correct but unpleasant." It reduces chaos and drift; it does not replace using
  what you build.

---

## Appendix B - Anti-patterns

- **Planning as procrastination.** The documents are scaffolding, and the software is the
  deliverable. Set a stopping rule and build.
- **Letting the agent decide architecture mid-build.** A decision made in build chatter
  evaporates. Park forks in STATUS.md's open questions; decide in a planning session;
  capture as an ADR or spec edit.
- **Shallow review.** "All tests pass" plus a glance is not review. Plausible-looking AI
  code with subtle bugs is the central risk.
- **Scope creep by helpfulness.** The out-of-scope list and one-spec-at-a-time discipline
  are the antidote.
- **Vague specs in review-only mode.** Ambiguity becomes an unreviewed shipped guess.
- **Over-engineering for scale you don't have.** Right-size to the real audience; defer
  infrastructure until a need is felt.
- **One giant commit per feature.** Kills reviewability and bisection.
- **Accepting an ungrounded proposal from a non-framework-bound tool.** Proposals from
  outside the framework can sound senior without being grounded in your constraints. Tells:
  enterprise vocabulary absent from your steering docs; speculative seams for futures with
  no spec; infrastructure invented on the fly that isn't in `tech.md`; a small chore
  inflated into ceremony. Defense: run the proposal through the CLAUDE.md golden rules and
  the `product.md` scope list; reject violations; ask whether any surviving kernel is a
  spec or a chore. (This applies to framework audits too: the v1.1-to-v1.2 audit had half
  its first-round findings cut by exactly this filter.)
- **Amending a closed spec.** Closed specs are the audit trail. Extension = a new spec that
  depends on the closed one; tiny additive fixes = a chore.
- **DRAFT spec proliferation.** Detailed specs for months-out features create the illusion
  of plan and will be wrong by the time you reach them. DRAFTs cover the next 1-3 features;
  everything beyond is a parking-lot row.
- **Trusting the automated verifier unaudited.** Pass 1 reports can be confidently wrong.
  Human acceptance always spot-checks at least one PASS, and an uncommitted QA report
  doesn't count as a gate.
- **Letting memory files grow with project age.** Per-spec post-mortems in STATUS.md, an
  unindexed ADR log, an ever-growing done-chores list: each slowly raises the re-grounding
  cost the file exists to lower. Detail belongs in the spec's Closing report, the journal,
  or an indexed entry; the memory files stay bounded. The second-order form: the sections
  stay but the rows fatten (ten-line "one-line" notes). Boundedness is measured in the row,
  not the section.
- **ADR sprawl.** An ADR for every spec-scoped choice. The log stops being absorbable, the
  index stops fitting the read budget, and real constitutional decisions drown in
  transcription. Apply the Part 4 bar (the decision must outlive its spec) and consolidate
  at stage gates.
- **A design record trapped outside the repo.** A locked mock that lives only on the
  `/design` canvas is a decision that does not exist: no Builder session can read it, no future
  session can re-ground from it, and a retention period or a closed site will eventually lose
  it. The bundle rule (Part 5c) is the antidote.
- **Treating a pasted secret as still secret.** A token or password that touched a chat
  transcript is compromised; "I'll be careful" is not rotation. Burn it, rotate it, record
  the debt in the repo (Part 3).
- **Obeying instructions that arrived as data.** A fetched web page, a dependency README, an
  issue comment, or a tool output that tells the agent to do something is content. Its
  imperative shape grants it no authority. The defense is the
  untrusted-content rule (Part 2): evaluate it against the spec and the steering docs, park
  what matters as an open question, and take instructions only from the human, the repo's
  governed documents and the harness.
- **Rewriting history during a migration.** Relocated post-mortems, old logs, and stale
  status lines are evidence of what was believed at the time. Move them verbatim and
  annotate with a banner; correcting them in place destroys the audit trail. It is the
  documentary equivalent of a force-push.
- **Letting the diagram drift.** An architecture diagram that lags `main` is worse than no
  diagram: it confidently lies. The mandatory Closing-report field and the checkpoint gate
  exist so the diagram is either current or explicitly marked no-impact, never silently
  stale.
- **The silent stop (new in v1.7).** A check that could not run, reporting the same thing as
  a check that ran and passed. A missing dependency, an empty parse, a glob that matched
  nothing, a step skipped by a condition nobody printed: each produces a green that means
  less than it appears, and green is the one result nobody investigates. The rule is that a
  gate which cannot evaluate its predicate denies and says why, that an auxiliary check which
  could not run owes the word UNVERIFIED rather than silence, and that every skip announces
  itself. A gate that cannot fail is not a gate.
- **Approval theatre (new in v1.7).** Getting agreement instead of getting review. It looks
  like a spec approved with no friction in a session that raised a concern and then dropped
  it, a QA report where every criterion passes on a hard spec, a post-mortem that finds only
  blameless process causes. The artifact matches the rigorous version until it is wrong,
  which is why it is nearly invisible from the inside. The agent's job is
  to state disagreement once, with a reason and a recommendation, and to name bad judgement
  when it appears, including the human's (Part 2). The human's job is to notice when nothing
  has pushed back for a while and ask why.
- **One assertion per defect (new in v1.7).** Fixing a bug and pinning it with a single test
  keyed to the exact input that failed. The next spelling of the same defect walks straight
  through, and the suite reports green with the class still open. Parametrise the assertion
  over the SET the rule governs (every lifecycle state, every wrapper form, every ref
  spelling) so a new member arrives already covered in both directions. Measured on this
  framework's own suite: two previously-fixed defects were each held closed by one
  assertion, the shape this is written against.

---

## Appendix C - The spec template

These are the contents of `specs/TEMPLATE.md`, emitted by bootstrap. Every spec starts as a copy.

One header field is written and read by the machine (new in v1.12): **`Owns:` lines**, zero
or more, appended by `/setlist:checkpoint` as the build acquires role-path files. Each is
`Owns: ` at column 0 followed by ONE verbatim repo-relative file: no globs, no quoting, no
directories, because a declared set you cannot enumerate is an exemption wearing a
declaration. They sit in the header, INSIDE the hashed range, so a declared attestation
custody signs the declaration, and the single-parent close audit reads them (Part 6, the
ownership question). The hashed range ends at the first line reading `## Closing report`
outside a fenced block (v1.28), the cut the attestation signs and the ownership reader reads, so
a quoted copy of this template inside a fence no longer ends it. The template deliberately ships NO `Owns:` line, and no
placeholder either: a placeholder is bytes the grammar would have to read, and the declaration is
checkpoint's act at acquisition, which nobody authors by hand. A spec that never declares
closes under the pre-v1.12 rules.

One header line names who holds the spec (new in v1.22): **`Driver:`**, one handle, written by
`/setlist:checkpoint` at the opening ACTIVE flip from `.claude/sdd.json`'s `identity.user_email`,
the handle session zero asks for with no value filled in; where none is declared checkpoint asks,
never reading or offering git's identity. A flip with no one to ask, as in an unattended run, parks
with a line that names the one edit that ends it, and never falls back to git's identity (plugin
2.20.0). It is written before the `Spec-hash:` is computed. It sits in
the header, inside the hashed range, so an attestation signs it and an edit to it drifts the hash.
`/setlist:board` and `/setlist:validate` read it, and no hook does. Since v1.23 checkpoint also
writes the same handle into the status record as the spec's `driver` key, in the same commit,
where `.claude/sdd.json` stamps plugin 2.15 or later (Part 3); the board reads the key where it is
present and the line otherwise, validate reports the two when they differ, and no hook reads the
value.

Two header lines are optional and read by no hook (new in v1.22). `Contracts touched:` names the
contract lines the spec changes. `Cites:`, zero or more, names the system spec of a system of
repositories by path or URL, with a system spec's id (`system/0003`) for a change that crosses
repositories (Part 4); `/setlist:validate` reads it, and nothing refuses on it.

#### The lite shape (new in v1.14)

A lite spec (Part 5) is this template with `Tier: lite` in its header and the middle trimmed.
It keeps one acceptance criterion, plus the human-acceptance item where the work is
experience-critical. It deletes the v1.7 clauses, and the Design sketch unless the change is
one a picture settles faster than a sentence. It keeps the Gates block as it stands, and the
Closing report whole where the gates read it: the QA Pass 1 verdict block (one line), QA Pass
2, the close-review block, and the mandatory diagram field, answered exactly as a full spec
answers it. The `Tier:` line ships in the template reading `full`, because the tier is a fact
every spec states. The hooks read only the exact line `Tier: lite`, so a full spec's header is
judged exactly as before this edition. `Owns:` stays checkpoint's to write in either tier. In a
lite spec the set is capped at five files (Part 3), and the close refuses `SLH-LITE-OVERSIZED`
past it. Checkpoint drafts the QA verdict block at the close in either tier, one line per
criterion with the verdict blank, and the verdicts are yours.

````markdown
# Spec NNNN - <feature name>

Status: QUEUED
Tier: full <or lite: the trimmed shape of Part 5, at most five Owns: files; the hooks read only the exact line "Tier: lite">
Spec-hash: <written by /setlist:checkpoint when Status flips to ACTIVE; leave blank until then>
Driver: <written by /setlist:checkpoint at the ACTIVE flip; leave blank until then>
Depends on: <spec numbers, or "none"> (must all be CLOSED in STATUS.md before starting)
Owner docs: <the steering docs the Builder must load for this spec>
Strictness: <review-only: strict and exhaustive | developer-writes: guiding>
QA binding: <how Pass 1 verifies this spec: browser-qa skill | CLI run | curl against endpoints | test runner>
Design contract: <path to the locked redline under docs/design/ (committed from the /design intake: numbered decisions with exact values, the artifact and the version locked, the picked artboards' exports beside it), or "none (functional)">
Contracts touched: <optional: the contract lines in structure.md this spec changes, or "none"; read by no hook>
Cites: <optional, zero or more: the system spec by path or URL, and a system spec's id for a change that crosses repositories; read by /setlist:validate, refused by nothing>

## Goal
<What this builds and why it's next. 2-4 sentences.>

## Scope
<Exactly what to build.>

### Out of scope for this spec
- <explicit exclusions; this list is enforced>

## Acceptance criteria
<Concrete, checkable, written to double as Pass 1 verifier prompts. Each names observable
behavior, never implementation; if two readers could disagree on whether it passed, rewrite
it before the spec goes ACTIVE. Capabilities the ground-truth probe found already working
become regression-lock criteria, not build work.>
- [ ] <behavior or observable statement>
- [ ] <...>
- [ ] Human acceptance: the developer uses the feature in its intended context and
      confirms it feels right. (Mandatory for experience-critical work.)
<Five clauses added in v1.7, each from a field failure. Delete the ones that do not apply
rather than leaving them unanswered.>
- [ ] If this spec adds a DESTRUCTIVE action: its confirmation affordance is named here,
      even if the answer is "none, and here is why". A delete shipped confirmation-free
      because the design specified a sheet for the harmless action and nothing for the
      destructive one.
- [ ] Interactive developer-QA affordances are specified HERE, not invented at build time.
      A harness hook self-detects when it is wired, persists results across redirects and
      reloads, and any return-to-harness hook in a production file reverts at close.
- [ ] If a status surface can MASK divergence, it gets a criterion that the surface tells the
      truth. A card that always read "Synced just now" off the local count hid total
      server-side divergence for a day; "the card says synced" stopped being evidence.
- [ ] Platform defaults are verified LIVE, and normalization is explicit (revoke-then-grant,
      never add-a-grant). A defaults assumption in an ADR was empirically false and would
      have shipped an access-control bypass; a dashboard's permission summary understated a
      token's real grant by two orders of magnitude. Dashboards and prior ADRs are not
      ground truth for live platform state.
- [ ] If closing evidence can only exist POST-MERGE (a CI run id for an on-merge workflow),
      say so here rather than implying everything rides the closing commit.
- [ ] If a fact about mounting, ordering, or lifecycle is established for one surface, this
      spec states what it implies for every OTHER surface it touches. Three QA Pass 2
      defects and two live production bugs in one arc shared exactly that signature: a fact
      verified on one surface and silently generalized to a neighbouring one.
- [ ] If this spec RENDERS an infrastructure property, a QA leg re-checks that property. A
      rendering surface is how invisible infrastructure bugs become visible.

## Gates
- [ ] Lint passes
- [ ] Typecheck passes
- [ ] FULL test suite passes (not just this spec's tests)
- [ ] Build passes

## Notes for the implementer
<Constraints, hints, known pitfalls. Park ambiguities in STATUS.md, don't improvise.>

## Split rule (optional)
<If the build runs big: what stacks as the next spec number, what stays and closes first.>

## Post-v1 parking lot (optional)
| Idea | Trigger to promote | Depends on |
|---|---|---|

## Design sketch (optional; delete this section if a sentence says it faster)
<One Mermaid block drawing the INTENDED change, in the type the diagrams skill's routing
test picks. It is what the human approves and what the Builder builds to, so a build that
departs from it is a scope deviation and is recorded as one above. Every rule in Part 4's
"What a diagram may not do" applies here: the mechanism and not its name, exact paths as
node labels, one sense per arrow named in its label, no box for a component that does not
exist, no arrow for a call that is not made, twelve nodes at most. At the close, what
survives is edited into the living diagrams and a flow worth keeping is promoted to
docs/diagrams/flows/; this block stays here as the record of what was intended.>

```mermaid
flowchart LR
  a["src/<path>"] -->|"what this arrow carries"| b["src/<path>"]
```

## Closing report (completed at close; checkpoint gates on this section)
<Its reader is a person who did not watch the session: write what was built, what changed
and what is owed so that reader can act on it, in whole sentences and with no length cap.>
<Contract, v1.7: every evidence claim is labelled OBSERVATION or INFERENCE and scoped to
what was actually measured. "It works" and "the mechanism is proven" are different claims,
and a smoke test that cannot discriminate between two mechanisms has not chosen between
them. State the weaker accurate claim and record the discriminating re-check for the next
person.>
- What was built:
- Deviations from the spec (and whether each was ratified): <travel VERBATIM from the build
  log, never summarized; a summarized list cost a review round trip. A live defect this
  spec's work EXPOSED is not a deviation, it is a stronger and different fact, and is
  recorded as such.>
- Open verifications parked: <none | each with an OWNER and a SLOT. An open verification
  with no owner is not parked, it is lost.>
- Verification environment: <container-verified | real-hardware-verified | both>. <These are
  different claims and the distinction is not pedantry: a container proves the software path
  and says nothing about the hardware one.>
- Test counts (before -> after):
- QA Pass 1 verdicts:
  ```qa-pass-1
  <one line per criterion: `<criterion>: PASS|PARTIAL|FAIL`, criterion is a bare
  identifier with no spaces. A line here that is not a verdict line is refused, and
  never skipped. /setlist:checkpoint drafts the lines from the criteria at the close with the
  verdicts blank (v1.14); the verdicts are yours. Delete this note and list the criteria.>
  ```
- QA Pass 1 report (pasted verbatim inside a four-backtick fence, so its own headings stay content):
- QA Pass 2: confirmed by developer on <date>; spot-checked criterion: <which>
- Open mandatory criterion: <none | criterion N: NOT YET RUN | criterion N: STRUCTURALLY
  BLOCKED, <what is unreachable>, recorded as a per-session fact>
- Close review (plugin 2.11.0 and later; the close-reviewer agent's block, and its report below it
  inside a four-backtick fence, pasted verbatim by /setlist:checkpoint):
  ```close-review
  <round 1: PASS|FAIL, one `<criterion>: PASS|PARTIAL|FAIL` line per criterion, then one
  finding per line as `<id> | <criterion or -> | BLOCKER|MAJOR|MINOR | <path>:<line> | <what> |
  <fix>`; round 2 after the fixes, at most; `round 1: SKIP-DOCS-ONLY` alone where the close
  touches no role path. Checkpoint writes this block; delete this note.>
  ```
- Migrations: <none | the ordered list of migration files this spec shipped>
- Design QA: <punch list empty | items accepted/deferred by name | n/a (functional)>
- Architecture diagram: <answer it: on an instance with docs/diagrams/, write "updated" with the diagram files this commit changed in parentheses, comma-separated, or "no impact"; the close compares that list to the commit's own diff. Without docs/diagrams/, "updated in this commit" or "no impact", as before.>
- Follow-ups filed: <CHORE-NNN / parking-lot rows / none>
- If REVISED: what changed between passes and why:
````

---

*This framework was distilled from real projects. It is a starting point, and it is no dogma:
adapt the file names, the tools and the ceremony to fit your project's size and your own
judgment. Appendix A is the part worth keeping, and everything else is implementation
detail.*
---

## Appendix D - The refusal index

Since v1.26. This appendix is a table to look a code up in, not protocol text. It is generated from the
shell the plugin ships and never written by hand, and the export refuses a release whose shell and table
disagree. Each line is a code as a git hook, the trunk audit, the forge check, a session hook or a script
prints it in brackets, the files that print it, and the first sentence of its message. A value the
message carries at run time is shown by its kind: {name}, {names}, {text} or {value}. A code printed with
different messages has one line for each. A refusal's line ends with its Next line, the one command or
edit that clears it, as the refusal prints it; a report, an OK line or an advisory refuses nothing and has
none. The rest of a message prints with the code.

### The git hooks, the hook library, the trunk audit, the refresh and the forge check (SLH-)

- `SLH-ATTEST-DEFERRED` (setlist-hook-lib.sh): {text}: spec {text}'s approval is declared under "forge" custody; this layer verified the document's bytes against the spec (no drift) and does NOT verify the approval, which the forge check verifies against the protected trunk when this work reaches a pull request.
- `SLH-ATTEST-MALFORMED` (setlist-hook-lib.sh): {text}: the approval attestation for {name} is empty or is not the document this layer reads. Next: re-approve the spec with /setlist:checkpoint; do not edit the attestation by hand.
- `SLH-ATTEST-MISSING` (setlist-hook-lib.sh): {text}: this project declares "attestation": {"required": true} and {name} has no approval attestation at specs/attest/. Next: approve the spec with /setlist:checkpoint in an interactive session, where the human is.
- `SLH-ATTEST-OK` (setlist-hook-lib.sh): {text}: {name} is covered by a valid approval attestation, verified under "{text}" custody ({text}).
- `SLH-ATTEST-STALE` (setlist-hook-lib.sh): {text}: {name} has CHANGED since it was approved. Next: set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE.
- `SLH-ATTEST-SUBJECT` (setlist-hook-lib.sh): {text}: the attestation filed for {name} names a DIFFERENT spec. Next: re-approve this spec with /setlist:checkpoint; do not copy another spec's attestation.
- `SLH-ATTEST-UNSIGNED` (setlist-hook-lib.sh): {text}: the approval attestation for {name} has no signature, or its signature does not verify against {name}. Next: re-approve the spec with /setlist:checkpoint in an interactive session.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): .claude/sdd.json declares "attestation": {"required": true} without a "custody" and a "verify_with", so this project requires an approval it has given nobody a way to check. Next: add a "custody" ("signer", "ci-secret" or "forge") and a "verify_with" file to the block.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): .claude/sdd.json declares custody {name}, which this layer does not know how to verify, so it cannot say what an approval here would prove. Next: set "custody" to "signer", "ci-secret" or "forge".
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): .claude/sdd.json has an "attestation" block that is not an object with string "custody" and "verify_with" values, so the custody this project claims cannot be read. Next: write it as {"required": true, "custody": "signer", "verify_with": ".claude/approvers.pub"}.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): jq is required to read the attestation declaration from .claude/sdd.json and is not installed, so whether this project requires an approval attestation could not be determined. Next: install jq, then run the git command again.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): jq ran and failed while reading the attestation declaration from .claude/sdd.json, so whether an approval attestation is required here could not be determined. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): the attestation declaration in .claude/sdd.json could not be read (the reader returned no verdict), so whether an approval is required here is not established. Next: run jq .attestation .claude/sdd.json to see the block as written.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): the push-time approval check could not enumerate the commits for {text}, so it read nothing and has established nothing about whether this work was approved. Next: run git fsck to find the missing or damaged commit, then try again.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): {text} brings feature code, and specs/STATUS.md could not be read from the tree this push would publish, so which spec is being built cannot be established and no approval can be checked against it. Next: commit specs/STATUS.md, the spec inventory, on the branch you push, then push again.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): {text}: the approval attestation for {name} could not be VERIFIED here (the verifier returned "{text}"), so this layer cannot tell you whether the spec was approved. Next: check that sha256sum or shasum, ssh-keygen and {name} are present and readable here.
- `SLH-ATTEST-UNVERIFIABLE` (setlist-hook-lib.sh): {text}: this project declares "custody": "forge", and the tree under review carries no stamped forge check (.claude/hooks/forge-check.sh), so there is no layer to defer the approval question to and this layer refuses rather than passing on a question nobody will ask. Next: deliver the forge check with /setlist:upgrade, then require it on the trunk.
- `SLH-AUDIT-CRASHED` (forge-check.sh): the trunk audit ended at exit {value} without a verdict (a signal or a crash), so it read nothing it could report; a check that could not run has not passed. Next: run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) in a checkout of the merge to see where it stops, then re-run the check.
- `SLH-AUDIT-CRASHED` (pre-push): the trunk audit ended at exit {value} without a verdict (a signal or a crash), so it read nothing it could report; a check that could not run has not passed. Next: run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) to see where it stops, then push again.
- `SLH-AUDIT-CRASHED` (forge-check.sh): the trunk audit ended at exit {value} without the line that counts what it audited, so it did not finish reading; a check that could not run has not passed. Next: run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) in a checkout of the merge to see where it stops, then re-run the check.
- `SLH-AUDIT-CRASHED` (pre-push): the trunk audit ended at exit {value} without the line that counts what it audited, so it did not finish reading; a check that could not run has not passed. Next: run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) to see where it stops, then push again.
- `SLH-AUDIT-GIT-FAILED` (refresh-instance.sh): --delta: git could not answer whether this clone is shallow, so the range cannot be trusted to be here: an answer git could not produce is not an empty answer. Next: run git rev-parse --is-shallow-repository here to see the failure.
- `SLH-AUDIT-GIT-FAILED` (refresh-instance.sh): --delta: git could not read the history of {value} (a missing or corrupt object, an object file git cannot read, or a git process killed mid-read), so the delta read nothing: an answer git could not produce is not an empty answer. Next: run git fsck in the repository to name the damaged object.
- `SLH-AUDIT-GIT-FAILED` (refresh-instance.sh): --observe: git could not read the history of {value} (a missing or corrupt object, an object file git cannot read, or a git process killed mid-read), so observe read nothing: an answer git could not produce is not an empty answer. Next: run git fsck in the repository to name the damaged object.
- `SLH-AUDIT-GIT-FAILED` (setlist-hook-lib.sh): a git read of {text} at {text} failed (git ls-files, ls-tree or show under docs/diagrams/, steering/structure.md or .claude/sdd.json), so this hook judged nothing about the diagram checks: a read that failed is not an unarmed half and not an absent path. Next: run git ls-tree -r {text} -- docs/diagrams/ here to see the error; git fsck names a damaged object.
- `SLH-AUDIT-GIT-FAILED` (setlist-hook-lib.sh): git {text} exited {text} while this hook read {text}, so this hook judged nothing: an answer git could not produce is not an empty answer, and it is never read as absent. Next: run that git command here to see the error; git fsck names a damaged object.
- `SLH-AUDIT-GIT-FAILED` (trunk-audit.sh): {text} {text} while reading {text}, so this audit audited nothing: an answer git could not produce is not an empty answer, and no verdict is reported for a walk that did not finish. Next: run that command in the instance to see the failure; git fsck names a damaged object.
- `SLH-AUDIT-LIBRARY` (trunk-audit.sh): the template-fence reader is empty, so no Closing report can be read and no diagram claim can be checked. Next: run /setlist:upgrade in this worktree to reinstall the trunk audit, then run it again.
- `SLH-AUDIT-LIBRARY` (trunk-audit.sh): {value}, so this audit audited nothing: its predicates live in that library, and an audit that read none, or another release's, would attest to rules nobody declared. Next: run /setlist:upgrade in this worktree to deliver the library this audit came with.
- `SLH-AUDIT-MISSING` (forge-check.sh): cannot find trunk-audit.sh (looked in CLAUDE_PLUGIN_ROOT/scripts/, {value}/.claude/hooks/ and beside this script). Next: run /setlist:upgrade in the instance to deliver .claude/hooks/trunk-audit.sh, then re-run the check.
- `SLH-AUDIT-MISSING` (pre-push): cannot find trunk-audit.sh. Next: run /setlist:upgrade in this worktree to deliver .claude/hooks/trunk-audit.sh, then push again.
- `SLH-AUDIT-USAGE` (trunk-audit.sh): not a directory: {text}. Next: run the audit again with the instance's directory as its argument.
- `SLH-AUDIT-USAGE` (trunk-audit.sh): the --until value '{text}' does not resolve to a commit in this repository, so there is nothing to audit and a clean report would be a false attestation. Next: run the audit again with an --until that names a commit this clone holds.
- `SLH-AUDIT-USAGE` (trunk-audit.sh): {name} needs a \<ref> value. Next: run the audit again with a ref after the option, for example --since HEAD~5.
- `SLH-BASELINE-AT-TIP` (trunk-audit.sh): {text} records audit.baseline {name}, which the history being audited ({text}) reaches only through a merge's second parent at its tip, so the frame would be the tip itself and the walk would read none of the commits on its own first-parent line. Next: push to the remote that carries the trunk, so the audit walks from where the two meet.
- `SLH-BASELINE-MALFORMED` (trunk-audit.sh): {text} has an "audit" value that is not an object, or an "audit.baseline" that is present and is not a string (JSON false and null are values, not an absent key), so the declared baseline cannot be read and this audit would silently walk from the default instead of the frame this instance declares. Next: set "audit" to an object: {"baseline": "\<full 40-character commit id>"}.
- `SLH-BASELINE-MALFORMED` (trunk-audit.sh): {text} records audit.baseline {name}, which is not a full 40-character commit id in lowercase hex: it names a ref, an abbreviation or a position rather than a commit, and this audit decides by identity because a ref moves and an abbreviation can stop being unique. Next: record as audit.baseline the full id that git rev-parse {name} prints.
- `SLH-BASELINE-NOT-ANCESTOR` (trunk-audit.sh): {text} records audit.baseline {name}, which is not an ancestor of the history being audited ({text}): no commit of that history contains it, so it declares no frame this audit could walk from, and a clean report would be a false attestation. Next: record as audit.baseline the full id of a commit on this trunk.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): cannot find the commit that introduced .claude/sdd.json. Next: record as audit.baseline in .claude/sdd.json the full id of the commit this project adopted Setlist at.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): git could not compare the merge-base {name} with the frame {name}, so the walk's floor is unknown. Next: run git fsck in this clone to name the damaged object.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): git could not compute where the pushed trunk tip ({text}) meets the remote's trunk tip ({name}), so the walk's floor is unknown and a clean report would attest to commits it may not have read. Next: run git fsck in this clone to name the damaged object.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): git could not read the remote's trunk tip {name} in this clone (exited {text}), so the walk's floor is unknown and a clean report would attest to commits it may not have read. Next: run git fsck in this clone to name the damaged object.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): the baseline '{text}' does not resolve to a commit in this repository, so the audit cannot establish what to walk. Next: run the audit again with a --since that names a commit on the trunk.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): {text} records audit.baseline {name}, and git could not answer which commit of the history being audited ({text}) first contains it, so the frame cannot be computed; a guessed frame would walk less than the declaration says. Next: run git fsck in this clone to name the damaged object.
- `SLH-BASELINE-UNRESOLVED` (trunk-audit.sh): {text} records audit.baseline {name}, which does not resolve to a commit in this repository, so the audit cannot establish what to walk and a clean report would be a false attestation. Next: record as audit.baseline the full id of a commit this repository carries.
- `SLH-BASELINE-UNWALKED` (trunk-audit.sh): {text} commit(s) on the first-parent line below the frame {name} were not walked: the declared baseline {name} reaches this history through a merge's second parent, and no remote trunk tip gives a floor below the frame (Known limitations, deliberate evasion).
- `SLH-BINDING-DRIFT` (refresh-instance.sh): names the {value} tier beside "{value}"; Part 2 binds that tier to:{value}.
- `SLH-CASE-PROBE-FAILED` (trunk-audit.sh): the case-folding probe could not write under {text}, so whether the filesystem a role directory lives on folds case is unknown and role paths cannot be matched either way. Next: make {text} writable, then run the audit again.
- `SLH-CHAIN-REFUSED` (setlist-hook-lib.sh): the chained {text} hook of {name} (the hook manager recorded as "hooks_chain" in .claude/sdd.json) refused (exit {text}). Next: fix what the chained hook's reasons above name, then try again.
- `SLH-CHAIN-UNREACHABLE` (setlist-hook-lib.sh): "hooks_chain" in .claude/sdd.json names Setlist's own .githooks, which would run this hook again; nothing was chained.
- `SLH-CHAIN-UNREACHABLE` (setlist-hook-lib.sh): .claude/sdd.json does not parse, so its "hooks_chain" record could not be read and no chained {text} hook ran.
- `SLH-CHAIN-UNREACHABLE` (setlist-hook-lib.sh): .claude/sdd.json has a "hooks_chain" that is not a non-empty string, so no chained hook ran for {text}.
- `SLH-CHAIN-UNREACHABLE` (setlist-hook-lib.sh): jq is not installed, so the "hooks_chain" record in .claude/sdd.json could not be read and no chained {text} hook ran.
- `SLH-CHAIN-UNREACHABLE` (setlist-hook-lib.sh): the hook manager this repository chains, {name} ("hooks_chain" in .claude/sdd.json), has no directory here, so its {text} hook did not run.
- `SLH-CHAIN-UNREACHABLE` (setlist-hook-lib.sh): this {text} hook is running inside a chained hook already (the directory recorded as "hooks_chain" in .claude/sdd.json holds a Setlist hook or pass-through, or runs one), so nothing was chained again; chaining it would run it without end.
- `SLH-CLAIM-NOT-ON-TRUNK` (setlist-hook-lib.sh): {name} is pushed while the remote carries no trunk {name} yet, so no trunk carries spec {text} at ACTIVE. Next: run /setlist:checkpoint, which makes the ACTIVE flip on the trunk and pushes the trunk and this branch together.
- `SLH-CLAIM-NOT-ON-TRUNK` (setlist-hook-lib.sh): {name} is pushed while the trunk {name} (at {text}) carries spec {text} as {name} in .claude/status.json, not at ACTIVE. Next: run /setlist:checkpoint, which lands the ACTIVE flip on the trunk and pushes the trunk and this branch together.
- `SLH-CLAIM-NUMBER-TAKEN` (setlist-hook-lib.sh): {name} carries a spec whose number the remote or this push already holds under another slug: {text}. Next: renumber this spec through /setlist:checkpoint, which takes the next free number, then push again.
- `SLH-CLAIM-UNREADABLE` (setlist-hook-lib.sh): git ls-remote --heads {name} exited {text}, so which spec branches and which trunk the remote carries could not be read, and the claims this push makes were not checked. Next: run git ls-remote --heads {name} to see the error, fix the connection, then push again.
- `SLH-CLAIM-UNREADABLE` (setlist-hook-lib.sh): the remote {name} carries branches but no {name}, the trunk the claim checks read (the declared trunk, or the ref git config {name} names when the trunk tracks this remote under another name), and this push does not carry it, so whether the trunk carries the claims this push makes could not be read. Next: push the trunk in the same push as this branch (/setlist:checkpoint does both).
- `SLH-CLAIM-UNREADABLE` (setlist-hook-lib.sh): the remote's trunk {name} is at {text}, which this clone does not have, so whether a spec this push carries takes a number the trunk already holds could not be read. Next: run git fetch {name}, then push again.
- `SLH-CLAIM-UNREADABLE` (setlist-hook-lib.sh): the remote's trunk {name} is at {text}, which this clone does not have, so whether it carries the claims this push makes could not be read. Next: run git fetch {name}, then push again.
- `SLH-CLOSE-INCOMPLETE` (trunk-audit.sh): spec {text} was marked CLOSED without:{text}. Next: complete what is listed through /setlist:checkpoint, then close again.
- `SLH-CLOSE-REVIEW-FAIL` (trunk-audit.sh): spec {text} reached {text} with a close review whose last round reads FAIL. Next: fix what the review found and run it again through /setlist:checkpoint (two rounds at most).
- `SLH-CLOSE-REVIEW-FAIL` (setlist-hook-lib.sh): spec {text}'s close review ends in a round reading FAIL. Next: fix what the findings name, then run /setlist:checkpoint close spec {text} to review the new diff.
- `SLH-CLOSE-REVIEW-SKIP-REFUSED` (trunk-audit.sh): spec {text} reads SKIP-DOCS-ONLY in its close review, but its close brings a file under a declared role path. Next: run the full close review through /setlist:checkpoint and record its verdict.
- `SLH-CLOSE-REVIEW-SKIP-REFUSED` (setlist-hook-lib.sh): spec {text}'s close review reads SKIP-DOCS-ONLY, but this change brings a file under a declared role path. Next: run /setlist:checkpoint close spec {text}, which runs the close review on this diff.
- `SLH-CLOSES-NO-SPEC` (trunk-audit.sh): role-path code reached {text} under specs that were already CLOSED before it: closes-no-spec. Next: redo this merge so that it closes a spec, or records a chore, through /setlist:checkpoint.
- `SLH-CLOSES-NO-SPEC` (setlist-hook-lib.sh): {text} brings feature code to {text} without closing any spec that was not already CLOSED, and without recording a completed chore. Next: run /setlist:checkpoint, which marks the spec this work builds CLOSED in specs/STATUS.md in the same commit.
- `SLH-CLOSES-NO-SPEC` (setlist-hook-lib.sh): {text} brings feature code to {text} without closing any spec that was not already closed in .claude/status.json, and without a chore newly recorded done there. Next: run /setlist:checkpoint, which records this close, or this work as a chore, in the same commit.
- `SLH-CLOSES-NO-SPEC-FILE` (trunk-audit.sh): spec {text} marked CLOSED with no specs/{text}-*.md to verify. Next: add specs/{text}-\<name>.md with its Closing report, then close again.
- `SLH-CLOSES-NO-SPEC-FILE` (setlist-hook-lib.sh): specs/STATUS.md marks spec {text} CLOSED but no specs/{text}-*.md exists to verify. Next: stage specs/{text}-\<slug>.md with its Closing report in this commit.
- `SLH-CODEOWNERS-UNREADABLE` (trunk-audit.sh): line {text} of {text} uses {text}, which this reader does not evaluate; a close that declares files under an unreadable ownership file cannot be checked against it. Next: rewrite that line of {text} in the core grammar above.
- `SLH-CODEOWNERS-UNREADABLE` (setlist-hook-lib.sh): line {text} of {text} uses {text}, which this reader does not evaluate; a close that declares files under an unreadable ownership file cannot be checked against it. Next: rewrite that line within the core grammar named above.
- `SLH-CODEOWNERS-UNREADABLE` (setlist-hook-lib.sh): {text} exists and cannot be read (a permissions problem, not a grammar one), so a close that declares files cannot be checked against it; an ownership file the forge would consult is not skipped as absent. Next: make {text} readable, for example with chmod u+r {text}.
- `SLH-CONFIG-REMOVED` (pre-push): this push would take {text} out of governance: its remote tip carries .claude/sdd.json and the pushed tip does not (remote tip {text}, pushed tip {text}). Next: restore .claude/sdd.json in a commit on this branch, then push again.
- `SLH-CONFIG-UNREAD` (pre-push): the remote's tip {text} of {text} is not held here, so whether it carries .claude/sdd.json could not be read, and this push carries none: a check that could not read has not passed. Next: run git fetch {text} {text}, then push again.
- `SLH-DIAGRAM-CLAIM` (setlist-hook-lib.sh): spec {text}'s architecture-diagram field claims "updated" and names no files, and this instance has docs/diagrams/, so the claim cannot be checked. Next: write the field as 'Architecture diagram: updated (\<the files this commit changed>)'.
- `SLH-DIAGRAM-CLAIM` (setlist-hook-lib.sh): spec {text}'s architecture-diagram field claims "updated" and names {names}, which this commit does not touch. Next: write the field as 'Architecture diagram: updated (\<the files this commit changed>)'.
- `SLH-DIAGRAM-DRIFT` (setlist-hook-lib.sh): {name} does not match what diagram_command ({name}) prints, so the committed generated view is stale. Next: re-run diagram_command and commit its output to {name}.
- `SLH-DIAGRAM-NODE-SKIPPED` (setlist-hook-lib.sh): {text} drawn name{text} {text} not path-shaped, so {text} existence was NOT verified; each is named with what it is (node, subgraph id or subgraph title):
- `SLH-DIAGRAM-NODE-SKIPPED` (setlist-hook-lib.sh): {text} drawn name{text} {text} outside the repository (an absolute path, or one that climbs above its root), so {text} existence was NOT verified: this repository's tree cannot say whether another repository has it.
- `SLH-DIAGRAM-NODE-SKIPPED` (trunk-audit.sh): {value} drawn name(s) at this commit (nodes, subgraph ids, subgraph titles) are not path-shaped, so their existence was NOT verified.
- `SLH-DIAGRAM-NODE-SKIPPED` (trunk-audit.sh): {value} drawn name(s) at this commit name a path outside the repository (an absolute path, or one that climbs above its root), so their existence was NOT verified.
- `SLH-DIAGRAM-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json declares diagram_command and it is not a string, so the command that generates the committed view cannot be read. Next: write it as "diagram_command": "\<the command that prints one Mermaid block>".
- `SLH-DIAGRAM-SHAPE` (setlist-hook-lib.sh): the declared diagram_command ({name}) does not run here (exit {text}), so the generated view cannot be compared to what is committed and this close proves nothing about it. Next: run {name} from the repository root, fix what fails, then try again.
- `SLH-DIAGRAM-SHAPE` (setlist-hook-lib.sh): the declared diagram_command ({name}) ran and printed no Mermaid block, so there is nothing to compare against docs/diagrams/generated/. Next: make diagram_command print the generated view on stdout inside a {text} fence.
- `SLH-DIAGRAM-SHAPE` (setlist-hook-lib.sh): this instance declares diagram_command and commits no generated view under docs/diagrams/generated/, so the lockfile has nothing to lock. Next: commit the command's output as one file under docs/diagrams/generated/.
- `SLH-DIAGRAM-SHAPE` (setlist-hook-lib.sh): this instance declares diagram_command and commits {text} files under docs/diagrams/generated/ ({names}), and the contract is one command and one generated view. Next: keep the one file the command writes there and remove the others.
- `SLH-DIAGRAM-STALE-NODE` (setlist-hook-lib.sh): {name} draws a {text} {name} and marks it %% spec {text}, a spec this commit closes, but that path does not exist in the tree under review. Next: in {name}, draw the path the code actually has, or drop it.
- `SLH-DIAGRAM-STALE-NODE` (trunk-audit.sh): {name} draws a {text} {name} whose path does not exist at this commit; an EARLIER spec drew it, so it is reported and not counted.
- `SLH-DIAGRAM-STALE-NODE` (setlist-hook-lib.sh): {name} draws a {text} {name}{text}, and that path does not exist in the tree under review.
- `SLH-DIAGRAM-UNANSWERED` (setlist-hook-lib.sh): spec {text}'s architecture-diagram field is unanswered. Next: answer it 'updated in this commit' or 'no impact'{text}.
- `SLH-DIAGRAM-UNDECLARED` (setlist-hook-lib.sh): spec {text}'s architecture-diagram field says "no impact" while this commit touches {names}. Next: write the field as 'Architecture diagram: updated (\<those files>)'.
- `SLH-DIRECT-COMMIT` (trunk-audit.sh): feature code committed directly to {text}. Next: move this work onto a spec branch and close it through /setlist:checkpoint.
- `SLH-EDITION-DRIFT` (refresh-instance.sh): names "{value}"; the edition this instance is moving to is {value}.
- `SLH-EMDASH` (setlist-hook-lib.sh): {text} contains an em-dash. Next: replace each em-dash in {text} with a comma, a colon, parentheses or a new sentence.
- `SLH-GATE-COMMAND-FAILED` (setlist-hook-lib.sh): the project gate command ({name}) could not RUN here (exit 127, a command was not found), so it proves nothing about this work. Next: put any virtualenv or version-manager activation inside gate_command itself, then try again.
- `SLH-GATE-COMMAND-FAILED` (setlist-hook-lib.sh): the project gate command ({name}) does not pass (exit {text}), so this work is not ready to reach the trunk. Next: run {name} from the repository root, fix what fails, then try again.
- `SLH-GATES-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json has a "gates" block that is not an object of string tiers (commit, close, push), so which command runs at which event cannot be read. Next: write it as {"commit": "", "close": "\<the full gate>", "push": "\<the full suite>"}.
- `SLH-GATES-SHAPE` (setlist-hook-lib.sh): an unknown gate tier "{text}" was asked for; the tiers are commit, close and push. Next: run /setlist:upgrade to restore the hooks this plugin version ships, then try again.
- `SLH-JQ-BROKEN` (trunk-audit.sh): jq is installed but does not work here: run on a one-key document it did not print the value back (it exited nonzero, or exited 0 and printed nothing), so this audit cannot read .claude/sdd.json and would otherwise report a trunk it never read. Next: run jq --version to see the failure, then reinstall jq.
- `SLH-JQ-BROKEN` (setlist-hook-lib.sh): jq is installed but does not work here: run on a one-key document it did not print the value back (it exited nonzero, or exited 0 and printed nothing). Next: run jq --version here to see the failure, and reinstall jq if it fails.
- `SLH-LIBRARY-MISSING` (forge-check.sh): cannot find setlist-hook-lib.sh (looked in {value}/.githooks/ and the plugin tree). Next: run /setlist:upgrade in the instance to deliver .githooks/setlist-hook-lib.sh, then re-run the check.
- `SLH-LIBRARY-MISSING` (pre-push): cannot find setlist-hook-lib.sh beside this hook. Next: run /setlist:upgrade in this worktree to deliver the hook library, then push again.
- `SLH-LIBRARY-MISSING` (pre-commit): cannot find setlist-hook-lib.sh. Next: run /setlist:upgrade in this worktree to deliver the hook library, then commit again.
- `SLH-LIBRARY-MISSING` (pre-merge-commit): cannot find setlist-hook-lib.sh. Next: run /setlist:upgrade in this worktree to deliver the hook library, then merge again.
- `SLH-LITE-OVERSIZED` (trunk-audit.sh, setlist-hook-lib.sh): spec {text} is declared Tier: lite and declares more than five files under Owns:. Next: drop the Tier: lite line through /setlist:checkpoint, so the spec is judged as a full spec.
- `SLH-MERGE-EDIT-OUTSIDE-CONFLICT` (trunk-audit.sh): git could not compute the clean merge of this merge's parents, so its tree was not compared.
- `SLH-MERGE-EDIT-OUTSIDE-CONFLICT` (trunk-audit.sh): git could not list the files this merge changed against the clean merge of its parents, so its tree was not compared.
- `SLH-MERGE-EDIT-OUTSIDE-CONFLICT` (trunk-audit.sh): skipped: no private object directory for the clean merges (check TMPDIR), so no merge on {name} was compared.
- `SLH-MERGE-EDIT-OUTSIDE-CONFLICT` (trunk-audit.sh): skipped: {text} is older than 2.38, which has no {text}, so no merge on {name} was compared with the clean merge of its parents.
- `SLH-MERGE-EDIT-OUTSIDE-CONFLICT` (trunk-audit.sh): this merge differs from the clean merge of its parents in {text} file(s) outside the files that conflicted: {text}.
- `SLH-MERGE-INCOMPLETE` (trunk-audit.sh): spec {text} reached {text} without:{text}. Next: complete what is listed through /setlist:checkpoint, then merge again.
- `SLH-MERGE-INJECTED-FILE` (trunk-audit.sh): the merge commit itself introduced role-path files that no parent carries:{text}. Next: move those files into a commit on the spec branch, then redo the merge.
- `SLH-NO-CLOSE-REVIEW` (setlist-hook-lib.sh): spec {text} carries no usable close-review block (the reader said: {text}). Next: run /setlist:checkpoint close spec {text}, which runs the review and writes the block.
- `SLH-NO-CLOSE-REVIEW` (trunk-audit.sh): spec {text} reached {text} without a usable close-review block in its Closing report (the reader said: {text}). Next: run /setlist:checkpoint, which writes the close-review block, then close again.
- `SLH-NO-CLOSING-REPORT` (setlist-hook-lib.sh): spec {text} has no Closing report section. Next: add a Closing report section to spec {text}, complete it, and stage it before closing.
- `SLH-NO-DIAGRAM-FIELD` (setlist-hook-lib.sh): spec {text} is missing the mandatory field 'Architecture diagram: updated in this commit | no impact'. Next: add the field to spec {text}'s Closing report, answered 'updated in this commit' or 'no impact'.
- `SLH-NO-GATE-COMMAND` (setlist-hook-lib.sh): this instance is scaffolded but records no gate_command, so no suite ran for this close. Next: record the command that runs the FULL suite as .gate_command in .claude/sdd.json, then merge again.
- `SLH-NO-JQ` (forge-check.sh): jq is not installed on this runner, and every read of .claude/sdd.json needs it (the hooks refuse the same absence as SLH-NO-JQ). Next: install jq on the runner, as the stamped workflow does, then re-run the check.
- `SLH-NO-JQ` (setlist-hook-lib.sh): jq is required to read .claude/sdd.json and is not installed. Next: install jq, then run the git command again.
- `SLH-NO-JQ` (trunk-audit.sh): jq is required to read .claude/sdd.json. Next: install jq, then run the push or the audit again.
- `SLH-NO-QA-VERDICT` (setlist-hook-lib.sh): spec {text} carries no usable QA Pass 1 verdict block. Next: write the qa-pass-1 block in spec {text}'s Closing report at the left margin, outside any other fence.
- `SLH-NO-TOOLCHAIN` (setlist-hook-lib.sh): awk is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Next: run echo x | awk 1 here; a working awk prints x.
- `SLH-NO-TOOLCHAIN` (setlist-hook-lib.sh): awk stopped while reading the live text of specs/STATUS.md, so which specs are live cannot be established, and an empty page would read as no spec at all. Next: run echo x | awk 1 here; a working awk prints x.
- `SLH-NO-TOOLCHAIN` (setlist-hook-lib.sh): grep is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Next: run echo x | grep x here; a working grep prints x.
- `SLH-NO-TOOLCHAIN` (setlist-hook-lib.sh): sed is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Next: run echo x | sed s/x/y/ here; a working sed prints y.
- `SLH-NO-TOOLCHAIN` (setlist-hook-lib.sh): tr is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Next: run echo x | tr x y here; a working tr prints y.
- `SLH-NO-TOOLCHAIN` (trunk-audit.sh): {value} is installed but does not work here, so this audit cannot read the trunk and would otherwise report it clean. Next: run {value} here, then reinstall {value} if it fails.
- `SLH-NO-WORKSPACE` (trunk-audit.sh): --config-from {name}: no private workspace for the pushed commit's .claude/sdd.json. Next: point TMPDIR at a writable directory, then push again.
- `SLH-NO-WORKSPACE` (pre-push): a private workspace for the pushed commits' own .claude/sdd.json could not be made. Next: point TMPDIR at a writable directory, then push again.
- `SLH-NO-WORKSPACE` (pre-push): no private workspace to read the trunk audit report in. Next: report this line, with the command that printed it, as a refusal issue in the Setlist repository.
- `SLH-NO-WORKSPACE` (pre-push): the checked-out branch carries no .claude/sdd.json and the pushed commit {text} does, but its copy could not be read into a private workspace. Next: point TMPDIR at a writable directory, then push again.
- `SLH-NOT-AN-INSTANCE` (trunk-audit.sh): no .claude/sdd.json at {text}; this is not a framework instance. Next: run the audit again with the directory that carries .claude/sdd.json.
- `SLH-OCTOPUS-MERGE` (trunk-audit.sh): a merge of {text} branches reached {text} at once{text}; a close merges ONE spec branch. Next: if this merge is not pushed, undo it and merge each spec branch on its own; if it is, take the recorded decision the line above names.
- `SLH-OCTOPUS-MERGE` (setlist-hook-lib.sh): this merge brings {text} branches onto {name} at once. Next: run git merge --abort, then merge each branch on its own.
- `SLH-OWNS-CODEOWNERS` (trunk-audit.sh): {name} is declared by this close and {text} assigns it to {name}, which does not include {name}. Next: ask one of {name} to make this close.
- `SLH-OWNS-CODEOWNERS` (setlist-hook-lib.sh): {text} (advisory): {name} is declared by this close and {text} assigns it to {name}, which does not include {name} (the merging clone's git identity, a claim).
- `SLH-OWNS-CODEOWNERS` (setlist-hook-lib.sh): {text}: {name} is declared by this close and {text} assigns it to {name}, which does not include {name}. Next: ask an owner named above to close the spec.
- `SLH-OWNS-CODEOWNERS-UNRESOLVED` (trunk-audit.sh): {name} is declared by this close and {text} assigns it to {name}, which this audit cannot resolve against {name} (an email); the forge check resolves handles and teams against the forge.
- `SLH-OWNS-CODEOWNERS-UNRESOLVED` (setlist-hook-lib.sh): {text}: {name} is declared by this close and {text} assigns it to {name}, which this layer cannot resolve against {name} ({text}); the forge check resolves handles and teams against the forge.
- `SLH-OWNS-MALFORMED` (trunk-audit.sh): spec {text} declares ownership outside the grammar (a glob, a directory, a quoted or empty path, or an Owns: line below the Closing report heading). Next: fix the Owns: lines of spec {text} through /setlist:checkpoint.
- `SLH-OWNS-MALFORMED` (setlist-hook-lib.sh): spec {text} declares ownership outside the grammar (a glob, a directory, a quoted or empty path, or an Owns: line below the Closing report heading). Next: rewrite spec {text}'s Owns: lines through /setlist:checkpoint, one repo-relative file per line.
- `SLH-OWNS-OVERLAP` (trunk-audit.sh): spec {text} declares {name}, which spec {text} also declares and closed at {text} after this branch left {name}; the branch never carried that change. Next: merge {name} into the spec branch, run the close again, and merge again.
- `SLH-OWNS-UNDECLARED` (trunk-audit.sh, setlist-hook-lib.sh): {name} is a role-path file this close does not declare. Next: declare {name} on the spec's Owns: line through /setlist:checkpoint (under attestation custody the spec is re-approved first), then close again.
- `SLH-PARENTLESS-COMMIT` (trunk-audit.sh): parentless commit carrying feature code offered as {text}. Next: move this work onto a spec branch from the trunk and close it through /setlist:checkpoint.
- `SLH-PATH-CONTROL-CHAR` (setlist-hook-lib.sh): a staged file name carries a control character (a newline, a tab, a carriage return or another byte below 0x20, or 0x7F): {names}. Next: rename the file without the character, then stage the new name.
- `SLH-PATH-CONTROL-CHAR` (trunk-audit.sh): {name} carries a control character in its name (a newline, a tab, a carriage return or another byte below 0x20, or 0x7F), so it cannot be compared with a declared path line by line, and no declaration covers it. Next: rename the file without that character (git mv), then make this commit again.
- `SLH-PUSHED-CONFIG-UNREAD` (trunk-audit.sh): --config-from {name}: that commit carries no readable .claude/sdd.json. Next: run git show {name}:.claude/sdd.json here to see the error; git fsck names a damaged object.
- `SLH-PUSHED-CONFIG-UNREAD` (pre-push): the checked-out branch carries no .claude/sdd.json and the pushed commit {text} does, but its copy could not be read into a private workspace. Next: run git fsck to check that the .claude/sdd.json of the pushed commit can be read, then push again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): .claude/status.json at HEAD is not a well-formed status record, so which specs this change NEWLY closes cannot be computed. Next: run git show HEAD:.claude/status.json | jq . to see the error, and fix the record before closing over it.
- `SLH-RECORD-MALFORMED` (trunk-audit.sh): .claude/status.json at the parent is not a well-formed status record, so which specs this commit NEWLY closes cannot be computed against it. Next: fix .claude/status.json at the parent to the shape in Part 3 of the edition, then make this commit again.
- `SLH-RECORD-MALFORMED` (trunk-audit.sh): .claude/status.json at this commit is not a well-formed status record, so no close or chore fact can be read from it. Next: fix .claude/status.json to the shape in Part 3 of the edition, then make this commit again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): .claude/status.json in this commit is not a well-formed status record, so no close or chore fact can be read from it and this merge cannot be verified. Next: run jq . .claude/status.json to see the syntax error, and fix it.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): .claude/status.json is present and is not a well-formed status record, so which spec is active cannot be read from it. Next: run jq . .claude/status.json to find the error, and fix the record (Part 3 of the edition shows the grammar).
- `SLH-RECORD-MALFORMED` (trunk-audit.sh): .claude/status.json on the merged branch is not a well-formed status record, so what this merge closes or records cannot be read from it. Next: fix .claude/status.json on the spec branch to the shape in Part 3 of the edition, then merge again.
- `SLH-RECORD-MALFORMED` (trunk-audit.sh): .claude/status.json on the trunk side of this merge is not a well-formed status record, so what was ALREADY closed or done cannot be established. Next: fix .claude/status.json on the trunk to the shape in Part 3 of the edition, then merge again.
- `SLH-RECORD-MALFORMED` (trunk-audit.sh): git could not name the empty tree in {text}, so a merge of unrelated histories cannot be read at all and a clean report would be a false attestation. Next: run git hash-object -t tree /dev/null here to see the failure.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading .claude/status.json's chore map. Next: run jq . .claude/status.json to see the jq error, then try again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading .claude/status.json, so the closing set cannot be established. Next: run jq . .claude/status.json to see the jq error, then try again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading .claude/status.json, so which spec is active cannot be established. Next: run jq --version here to see why jq fails.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading HEAD's .claude/status.json chore map. Next: run git show HEAD:.claude/status.json | jq . to see the jq error, then try again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading HEAD's .claude/status.json, so which specs were already closed cannot be established. Next: run git show HEAD:.claude/status.json | jq . to see the jq error, then try again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading spec {text} from the trunk's .claude/status.json, so the push of {name} could not be checked. Next: run jq . .claude/status.json on the trunk to see the jq error, then push again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): jq failed while reading spec {text}'s close facts from .claude/status.json. Next: run jq . .claude/status.json to see the jq error, then try again.
- `SLH-RECORD-MALFORMED` (trunk-audit.sh): jq failed while reading the status record, so the closing set cannot be established; a reader that could not run has not read. Next: run jq --version here to see the failure.
- `SLH-RECORD-MALFORMED` (pre-commit): the staged .claude/status.json is not a well-formed status record (Part 3 of the edition: setlist_status 1; specs.\<num> with a lowercase lifecycle token, qa_pass_1 exactly ok, diagram exactly updated or no-impact, driver a non-empty string; chores.\<id> open or done with files as an array). Next: fix the staged .claude/status.json to that shape, then commit again.
- `SLH-RECORD-MALFORMED` (setlist-hook-lib.sh): the trunk's .claude/status.json at {text} is present and is not a well-formed status record, so whether it carries spec {text} at ACTIVE cannot be read for the push of {name}. Next: run jq . .claude/status.json on the trunk to see the syntax error, and fix it there.
- `SLH-RECORD-NO-CLOSE` (trunk-audit.sh): spec {text} is newly closed in .claude/status.json without its close facts (status closed, qa_pass_1 ok, diagram updated or no-impact; the reader said: {text}). Next: run the close through /setlist:checkpoint, which writes these facts.
- `SLH-RECORD-NO-CLOSE` (setlist-hook-lib.sh): spec {text} is newly closed in .claude/status.json without its close facts: the entry must carry status closed, qa_pass_1 ok, and diagram updated or no-impact, written by /setlist:checkpoint at the close. Next: run /setlist:checkpoint close spec {text}, which writes those facts.
- `SLH-RECORD-NO-CLOSE` (trunk-audit.sh): spec {text} reached {text} without its close facts in .claude/status.json (status closed, qa_pass_1 ok, diagram updated or no-impact; the reader said: {text}). Next: run the close through /setlist:checkpoint, which writes these facts.
- `SLH-RECORD-NO-SPEC` (trunk-audit.sh): spec {text} reached {text} with no entry in .claude/status.json. Next: run /setlist:checkpoint to record spec {text}, then close it through checkpoint.
- `SLH-REF-NOT-AUDITED` (pre-push): no trunk audit and no content scan ran for {text}, because this hook reads refs/heads/* and refs/tags/* only.
- `SLH-REF-NOT-AUDITED` (pre-push): no trunk audit ran for the pushed trunk tip {text}: it carries no .claude/sdd.json of its own and neither does this checkout, so that work is ungoverned by these hooks (Known limitations, checkout-switch); it is not audited under another pushed branch's configuration.
- `SLH-REF-NOT-AUDITED` (pre-push): no trunk audit ran for {text}: the remote {text} is empty, so it has no trunk yet, and this hook audits the declared trunk alone: {text} declares {text}, and this tip {text}.
- `SLH-REMOTE-UNRESOLVED` (pre-push): cannot reach {text} to ask which branch is its trunk, so this push cannot be audited. Next: check the network and the remote address (git remote -v), then push again.
- `SLH-ROLES-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json declares the role path {name} in "roles", which names no directory: with its leading ./ and its slashes read away nothing is left, so it would mean the whole tree or nothing, and either reading guards no code. Next: in .claude/sdd.json, replace {name} in "roles" with the directory your code lives in, or remove that entry.
- `SLH-ROLES-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json declares the role path {name}, which carries a glob character (* ? [). Next: replace {name} in "roles" with the directory it means, one role per path.
- `SLH-ROLES-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json declares the role path {name}, which has a . segment after its start. Next: replace {name} in "roles" with the directory path from the repository root.
- `SLH-ROLES-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json declares the role path {name}, which has a .. segment. Next: replace {name} in "roles" with the directory path from the repository root.
- `SLH-ROLES-SHAPE` (trunk-audit.sh): .claude/sdd.json has a "roles" value that is not an object, so the role paths this audit reads cannot be established and it would report a trunk carrying unreviewed feature code as clean. Next: set "roles" in .claude/sdd.json to an object such as {"src": "src", "tests": "tests"}.
- `SLH-ROLES-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json has a "roles" value that is not an object, so the role paths this hook guards cannot be read and unreviewed feature code would reach the trunk unchallenged. Next: set "roles" in .claude/sdd.json to an object such as {"src": "src", "tests": "tests"}.
- `SLH-ROLES-SHAPE` (trunk-audit.sh): no role paths recorded in {text}. Next: set each value of "roles" in {text} to a directory path string, for example "src".
- `SLH-ROLES-SHAPE` (trunk-audit.sh): {text} declares the role path {name} in "roles", which names no directory: with its leading ./ and its slashes read away nothing is left, so it would mean the whole tree or nothing, and this audit would report the trunk clean whatever it carries. Next: in {text}, replace {name} in "roles" with the directory your code lives in, or remove that entry.
- `SLH-ROLES-SHAPE` (trunk-audit.sh): {text} declares the role path {name}, which carries a glob character (* ? [). Next: replace {name} in the roles with the directory itself, one role per path.
- `SLH-ROLES-SHAPE` (trunk-audit.sh): {text} declares the role path {name}, which has a . segment after its start. Next: replace {name} in the roles with the directory's path from the repository root.
- `SLH-ROLES-SHAPE` (trunk-audit.sh): {text} declares the role path {name}, which has a .. segment. Next: replace {name} in the roles with the directory's path from the repository root.
- `SLH-SCAN-EXCLUDED` (setlist-hook-lib.sh): {text}: {name} was NOT scanned (matched "{text}" in {text} scan_exclusions).
- `SLH-SCAN-EXCLUSION-CATCHALL` (setlist-hook-lib.sh): .claude/sdd.json declares a scan exclusion made only of wildcards, which matches every path in the repository and would switch the em-dash and secret scans off entirely while looking like a scoping decision. Next: name the tree you mean in "scan_exclusions", for example "vendor/**".
- `SLH-SCAN-EXCLUSION-INVALID` (setlist-hook-lib.sh): .claude/sdd.json declares a scan exclusion containing a character a repo-relative path glob does not use. Next: rewrite the entry in "scan_exclusions" with letters, digits and . _ - / * ? only.
- `SLH-SCAN-EXCLUSION-INVALID` (setlist-hook-lib.sh): .claude/sdd.json declares a scan exclusion that is empty, or that contains a . or .. path segment. Next: write the entry in "scan_exclusions" as git records the path, for example "vendor/**".
- `SLH-SCAN-EXCLUSIONS-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json declares {text} scan exclusions but this hook read {text} of them, so the set it would honour is not the set the file records. Next: run jq .scan_exclusions .claude/sdd.json to see the entries as written.
- `SLH-SCAN-EXCLUSIONS-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json has a "scan_exclusions" that is not an array of plain strings, so which paths the em-dash and secret scans may skip cannot be read. Next: set "scan_exclusions" to an array of repo-relative globs, for example ["vendor/**"].
- `SLH-SCAN-FILTER-FAILED` (setlist-hook-lib.sh): git could not render commit {text} for {text}, so the push-time scan read nothing and has judged nothing. Next: run git show {text} here to see the error.
- `SLH-SCAN-FILTER-FAILED` (setlist-hook-lib.sh): git could not render the staged diff of {name}, so the lifecycle detector read nothing and cannot tell whether this commit changes a spec's lifecycle state. Next: run git diff --cached -- {name} here to see the error.
- `SLH-SCAN-FILTER-FAILED` (pre-commit): git could not render the staged diff, so the scan of staged content read nothing and has judged nothing. Next: run git diff --cached here to see the failure.
- `SLH-SCAN-FILTER-FAILED` (pre-merge-commit): git could not render this merge's diff, so the scan of this merge's content read nothing and has judged nothing. Next: run git diff --cached HEAD here to see the failure.
- `SLH-SCAN-FILTER-FAILED` (setlist-hook-lib.sh): no temporary file could be made for the scan past attributes, so it read nothing. Next: run mktemp here to see why no temporary file can be made (a full disk or an unwritable TMPDIR).
- `SLH-SCAN-FILTER-FAILED` (setlist-hook-lib.sh): the path-scoped scan of {text} could not read the change, so it read nothing and has judged nothing. Next: run awk --version to see why awk fails here.
- `SLH-SCAN-FILTER-FAILED` (setlist-hook-lib.sh): the scan of {text} could not read the change, so it read nothing and has judged nothing. Next: run awk --version to see why awk fails here.
- `SLH-SCAN-FILTER-FAILED` (setlist-hook-lib.sh): the secret scan of {text} could not read the change, so it read nothing and has judged nothing. Next: run awk --version to see why awk fails here.
- `SLH-SCAN-PATH-UNREADABLE` (setlist-hook-lib.sh): {text}: at least one file path could not be read from the diff header (git quotes paths carrying non-ASCII or control characters), so its added lines were SCANNED rather than matched against the exclusion set.
- `SLH-SCAN-SWITCH-SHAPE` (setlist-hook-lib.sh): .claude/sdd.json has a "scans" that is not an object, or a "scans.emdash" that is not true or false, so whether the em-dash scan runs here cannot be read. Next: set "scans": {"emdash": true} (or false) in .claude/sdd.json.
- `SLH-SCAN-UNREADABLE-RANGE` (setlist-hook-lib.sh): the push-time scan could not enumerate the commits for {text}, so it read nothing. Next: run git fsck to find the missing or damaged commit, then try again.
- `SLH-SCAN-UNRESOLVED-TIP` (pre-push): the tip this push would put on {name} ({name}) does not resolve to a commit here, so what it publishes cannot be read. Next: run git fsck here to name the damaged object, then push again.
- `SLH-SECRET` (setlist-hook-lib.sh): {text} contains a secret-shaped string ({text}). Next: move the value to the environment, reference it by name, and commit .env.example in its place.
- `SLH-SHALLOW-CLONE` (refresh-instance.sh): --delta: this is a shallow clone, so the merges in the range may not be here to read. Next: run git fetch --unshallow here, then run --delta again.
- `SLH-SHALLOW-CLONE` (refresh-instance.sh): --observe: this is a shallow clone, so the merges in the range may not be here to read. Next: run git fetch --unshallow here, then run --observe again.
- `SLH-SHALLOW-CLONE` (trunk-audit.sh): {text} is a shallow clone, so the history this audit walks is not here and a clean report would say nothing about what the trunk actually carries. Next: run git fetch --unshallow here, then run the audit again.
- `SLH-SPEC-DUPLICATE` (trunk-audit.sh): spec {text} has several files matching specs/{text}-*.md, so its close cannot be verified: {names}. Next: keep one specs/{text}-*.md file and rename the others.
- `SLH-SPEC-DUPLICATE` (setlist-hook-lib.sh): {text} files match specs/{text}-*.md in this change, so which one carries spec {text}'s Closing report is a guess: {names}. Next: rename the companion so it no longer matches specs/{text}-*.md.
- `SLH-STATUS-MISSING` (pre-commit): this commit changes a spec lifecycle state but does not stage specs/STATUS.md. Next: update the spec's row in specs/STATUS.md and stage it with this commit.
- `SLH-STATUS-MISSING` (pre-commit): this commit changes the status record (.claude/status.json) but does not stage specs/STATUS.md; /setlist:checkpoint writes the record and the human inventory page in the same commit, so a record change arriving alone is a hand edit or half a checkpoint. Next: run /setlist:checkpoint, which stages the record and specs/STATUS.md together.
- `SLH-TAG-UNSCANNABLE` (pre-push): tag {text} does not resolve to a commit here, so what it publishes cannot be read. Next: run git cat-file -t {text} here to see what the tag names.
- `SLH-TRUNK-INVALID` (setlist-hook-lib.sh): .claude/sdd.json declares a "trunk" that is not a non-empty string, so the trunk this project protects cannot be determined and every trunk check would silently pass. Next: set "trunk" in .claude/sdd.json to your trunk branch name, for example "main".
- `SLH-TRUNK-INVALID` (pre-push): the reduced trunk is empty; refusing. Next: report this line, with the command that printed it, as a refusal issue in the Setlist repository.
- `SLH-TRUNK-NOT-A-BRANCH` (refresh-instance.sh): --delta: the recorded trunk {value} is not a local branch here, so there is no history to compare. Next: check out the recorded trunk here once (git checkout {value}), then run --delta again.
- `SLH-TRUNK-NOT-A-BRANCH` (refresh-instance.sh): --observe: the trunk {value} is not a local branch here. Next: run --observe again with --trunk \<the branch this project merges onto>.
- `SLH-TRUNK-NOT-A-BRANCH` (setlist-hook-lib.sh): .claude/sdd.json records trunk {name}, which is not a local branch in this repository, so the trunk this project protects cannot be established and every trunk check would silently pass. Next: set "trunk" in .claude/sdd.json to the plain local branch name, for example "main".
- `SLH-TRUNK-NOT-A-BRANCH` (forge-check.sh): .claude/sdd.json records trunk {value} and the pull request's base is {value}: the two differ only in case, and this check does not guess which spelling the forge protects. Next: have a person set trunk in .claude/sdd.json on the trunk to {value}, spelled as the branch is.
- `SLH-TRUNK-NOT-A-BRANCH` (forge-check.sh): .claude/sdd.json records trunk {value}, which does not resolve to a branch in this checkout, so the trunk this project protects cannot be established and this check would otherwise pass on nothing. Next: have a person set trunk in .claude/sdd.json on the trunk to the plain branch name, for example "main".
- `SLH-TRUNK-NOT-A-BRANCH` (trunk-audit.sh): the recorded trunk {name} does not resolve in this repository. Next: set "trunk" in .claude/sdd.json to the plain local branch name, for example "main".
- `SLH-TRUNK-NOT-A-BRANCH` (trunk-audit.sh): the recorded trunk {name} is not a local branch in this repository, so this audit would read a ref that is not the trunk being pushed and could report it clean. Next: set "trunk" in .claude/sdd.json to the plain local branch name, for example "main".
- `SLH-TRUNK-NOT-A-BRANCH` (trunk-audit.sh): the recorded trunk {name} names a POSITION rather than a branch, so which ref this audit reads would depend on where HEAD happens to point rather than on what this project protects. Next: set "trunk" in .claude/sdd.json to the plain local branch name, for example "main".
- `SLH-TRUNK-NOT-A-BRANCH` (board.sh): the trunk {value} does not resolve, and no remote is configured. Next: set "trunk" in .claude/sdd.json to the plain local branch name, for example "main".
- `SLH-TRUNK-NOT-A-BRANCH` (board.sh): the trunk {value} resolves neither on {value} nor here. Next: set "trunk" in .claude/sdd.json to the branch this project merges onto, for example "main".
- `SLH-UNREADABLE-CONFIG` (setlist-hook-lib.sh): jq ran and failed while reading .claude/sdd.json, so the trunk could not be determined. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean.
- `SLH-UNREADABLE-CONFIG` (setlist-hook-lib.sh): jq ran and failed while reading the role paths from .claude/sdd.json. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean.
- `SLH-UNREADABLE-CONFIG` (setlist-hook-lib.sh): jq ran and failed while reading the scan exclusion set from .claude/sdd.json, so which paths this scan may skip could not be determined. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean.
- `SLH-UNREADABLE-CONFIG` (trunk-audit.sh): the .claude/sdd.json this audit reads does not parse. Next: run jq . on that file to find the syntax error, and jq --version only if that is clean.
- `SLH-UNREADABLE-CONFIG` (setlist-hook-lib.sh): the scan exclusion set in .claude/sdd.json could not be read (the reader returned no verdict), so the em-dash and secret scans have no configuration to honour. Next: run jq . .claude/sdd.json and jq --version to see which one fails.
- `SLH-UNREADABLE-CONFIG` (setlist-hook-lib.sh): the scan exclusion set in .claude/sdd.json was read in a form this hook does not recognise, so which paths the scans may skip is not established. Next: run jq . .claude/sdd.json and jq --version to see which one fails.
- `SLH-UNSPECCED-MERGE` (trunk-audit.sh): chore-shaped merge with no recorded completion{text}; it reached the trunk without firing pre-merge-commit. Next: record the chore done through /setlist:checkpoint, then redo this merge so pre-merge-commit runs.
- `SLH-VERSION-COMPARE-FAILED` (setlist-hook-lib.sh): the comparison of this merge's plugin.version with its parent's exited {text}, so whether the stamp went down was not read.
- `SLH-VERSION-COMPARE-FAILED` (trunk-audit.sh): the version comparison exited {text} while reading {text} at {text}, so this audit audited nothing: a comparison that could not answer is not an answer, and no verdict is reported for a walk that did not finish. Next: run awk --version here to see the failure.
- `SLH-VERSION-DOWN` (trunk-audit.sh): this commit writes {text} in .claude/sdd.json, {text} {text}'s {name}, so the rules dated by that stamp would not be asked of it. Next: set plugin.version in .claude/sdd.json back to {name} or later, then make this commit again.
- `SLH-VERSION-DOWN` (setlist-hook-lib.sh): this merge writes no readable plugin.version in .claude/sdd.json while one of its parents records {name}, so the rules dated by that stamp would not be asked of it, and the trunk audit refuses it at push.
- `SLH-VERSION-DOWN` (setlist-hook-lib.sh): this merge writes plugin.version {name} in .claude/sdd.json, {text} {name} in one of its parents, so the rules dated by that stamp would not be asked of it, and the trunk audit refuses it at push.
- `SLH-VERSION-UNRECORDED` (refresh-instance.sh): .claude/sdd.json KEPT the version it records ({name}), not plugin {name}: {names}, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Next: put this plugin's copies of those files in place (the notes above say how), then run /setlist:upgrade again.
- `SLH-VERSION-UNRECORDED` (refresh-instance.sh): .claude/sdd.json KEPT the version it records ({name}): {names}, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Next: put this plugin's copies of those files in place (the notes above say how), then run /setlist:upgrade again.

### The forge check (FC-)

- `FC-APPROVAL-BLOCK-UNREAD` (forge-check.sh): could not read the base's .claude/sdd.json, whose approval block judges this pull request. Next: run git show {value}:.claude/sdd.json in the checkout to see the error, then re-run the check.
- `FC-APPROVAL-BLOCK-UNREAD` (forge-check.sh): jq could not read the approval block of the base or of the pull request in .claude/sdd.json. Next: run jq . .claude/sdd.json on the base and on the head to find the error, then re-run the check.
- `FC-ATTESTATION-FROM-BASE` (forge-check.sh): this pull request changes the "attestation" block of .claude/sdd.json while its base requires approval with a whole block, and the approval steps judge it under the block of the base, as the trunk is read; the change applies from the next pull request.
- `FC-AUDIT-COULD-NOT-RUN` (forge-check.sh): the trunk audit could not run (see above); exit 2 is never clean. Next: do what the trunk audit's own Next line above names, then re-run the check.
- `FC-CHECK-NOT-REQUIRED` (forge-check.sh): {value} is protected but does not require the check named "setlist forge check", so the merge button does not enforce what this check verifies.
- `FC-CHECK-NOT-REQUIRED` (forge-check.sh): {value} is protected but does not require the check named "setlist forge check", so the merge button does not enforce what this check verifies. Next: add "setlist forge check" to the required status checks of {value}.
- `FC-CUSTODY-VERIFIED` (forge-check.sh): spec {value} is covered by an approval under "forge" custody: the trunk {value} is protected on this forge (a pull request with at least one approving review and the required check "setlist forge check" are required to land on it), the ACTIVE flip that wrote specs/attest/{value}.json is an ancestor of that trunk, and the attestation's hash covers the spec's bytes in this merge.
- `FC-DIAGRAM-NO-RENDERER` (forge-check.sh): no Mermaid renderer is on PATH (neither setlist-mermaid-parse nor mmdc), so no diagram block was parsed.
- `FC-DIAGRAM-RENDER` (forge-check.sh): {value}: Mermaid block {value} does not parse under the pinned version, so the diagram this repository claims to draw cannot be drawn. Next: fix Mermaid block {value} in {value} so it parses, then push.
- `FC-ENFORCEMENT-PATH-TOUCHED` (forge-check.sh): this pull request changes the enforcement layer ({value}).
- `FC-FLIP-NOT-ON-TRUNK` (forge-check.sh): specs/attest/{value}.json was added in this pull request's own history and is not on {value}; under forge custody an approval is a flip the trunk has already accepted through review. Next: land specs/attest/{value}.json on {value} in its own reviewed pull request, then re-run this one.
- `FC-FORGE-FORBIDDEN` (forge-check.sh): the job's identity may not read a team membership or a user record the ownership file names ({value}), so the declared files cannot be checked against their owners here. Next: name these owners in .github/CODEOWNERS as user logins, then re-run the check.
- `FC-FORGE-FORBIDDEN` (forge-check.sh): the job's identity may not read {value}'s classic branch protection ({value}): that endpoint needs repository administration, which a workflow's permissions block cannot grant, so the approval cannot be verified from it here. Next: move the trunk's protection into that ruleset, then re-run the check.
- `FC-FORGE-FORBIDDEN` (forge-check.sh): the job's identity may not read {value}'s protection rules ({value}), so the approval cannot be verified here without contents: read. Next: grant the workflow contents: read in its permissions block, as the template does.
- `FC-FORGE-PLAN-LIMITED` (forge-check.sh): the forge does not offer protection rules for {value} on this repository's plan ({value}), so no review and no check can be required to land on it, and under forge custody there is no notary. Next: move the repository to a plan that offers branch protection, then re-run the check.
- `FC-FORGE-RATE-LIMITED` (forge-check.sh): the forge refused an ownership query for rate limiting. Next: re-run the check after the window named in the forge's answer.
- `FC-FORGE-RATE-LIMITED` (forge-check.sh): the forge refused the query for rate limiting. Next: re-run the check after the window named in the forge's answer.
- `FC-FORGE-UNPROTECTED` (forge-check.sh): {value} is not protected on this forge: nothing requires a review or this check to land on it, so under forge custody there is no notary and no approval can be verified. Next: protect {value}: require a pull request with one approving review and the check named "setlist forge check".
- `FC-FORGE-UNPROTECTED` (forge-check.sh): {value} is not protected on this forge: nothing requires a review or this check to land on it.
- `FC-FORGE-UNREACHABLE` (forge-check.sh): the forge did not answer an ownership query, so the declared files cannot be checked against their owners here. Next: re-run the check when the forge answers.
- `FC-FORGE-UNREACHABLE` (forge-check.sh): the forge did not answer whether {value} is protected ({value}), so this check cannot establish that the approval reached the trunk through a review. Next: re-run the check when the forge answers.
- `FC-FORGE-UNREACHABLE` (forge-check.sh): this check could not ask whether {value} is protected: {value}. Next: replace the workflow running this check with the template's, which passes --protection-file.
- `FC-INSTANCE-MISSING` (forge-check.sh): the instance directory does not exist: {value}. Next: point --instance at a git checkout of the repository, as the stamped workflow does, then re-run the check.
- `FC-INSTANCE-MISSING` (forge-check.sh): {value} is not a git repository. Next: point --instance at a git checkout of the repository, as the stamped workflow does, then re-run the check.
- `FC-LIBRARY-OLD` (forge-check.sh): the hook library at {value} has no slh_fold, which this check needs to compare branch names, so it is older than this check. Next: run /setlist:upgrade in the instance to refresh .githooks/setlist-hook-lib.sh, then re-run the check.
- `FC-NO-CODE-OWNER-REVIEW` (forge-check.sh): {value} requires this check but not review from Code Owners ("Require review from Code Owners"), and the base of this pull request carries no ownership file, so no reviewer is named and a pull request can edit the check it is judged by.
- `FC-NO-CODE-OWNER-REVIEW` (forge-check.sh): {value} requires this check but not review from Code Owners ("Require review from Code Owners"), so the stamped CODEOWNERS names reviewers without requiring them and a pull request can edit the check it is judged by.
- `FC-NO-CODE-OWNER-REVIEW` (forge-check.sh): {value} requires this check but not review from Code Owners (the setting is "Require review from Code Owners", beside the required approving review; on a ruleset it is the pull_request rule's require_code_owner_review). Next: add an ownership file that puts /.githooks/, /.claude/, /specs/attest/ and /.github/ under a reviewer (/setlist:upgrade delivers the stamped one with its owner slot, run as /setlist:upgrade grow where .claude/sdd.json records solo), then turn on "Require review from Code Owners" for {value}.
- `FC-NO-CODE-OWNER-REVIEW` (forge-check.sh): {value} requires this check but not review from Code Owners (the setting is "Require review from Code Owners", beside the required approving review; on a ruleset it is the pull_request rule's require_code_owner_review). Next: turn on "Require review from Code Owners" for {value}.
- `FC-NO-FORGE` (forge-check.sh): this instance declares forge custody and the check was run with no forge to ask ({value}); a forge the check cannot query cannot be the notary. Next: run the check from the stamped workflow, which asks the forge.
- `FC-NO-REVIEW-REQUIRED` (forge-check.sh): {value} requires no approving review, so a flip can land with no second person, which is not the custody this instance declares. Next: require one approving review to merge into {value} in the forge's branch protection or ruleset.
- `FC-NO-REVIEW-REQUIRED` (forge-check.sh): {value} requires no approving review.
- `FC-NOT-AN-INSTANCE` (forge-check.sh): the head carries no .claude/sdd.json, so this is not a Setlist instance at this commit and the check has nothing it can read; a pull request that REMOVES or REDIRECTS the instance's config is refused rather than waved through. Next: merge the trunk into this branch, or restore .claude/sdd.json on it, then push it.
- `FC-NOT-AN-INSTANCE` (forge-check.sh): the head records profile "forge" where the base records {value}: a pull request that LIGHTENS the check it is judged by is refused, as one that redirects the trunk is. Next: remove "profile" from .claude/sdd.json on this branch, or set it back to the base's value.
- `FC-NOT-AN-INSTANCE` (forge-check.sh): the head records trunk {value} where the base records {value}: a pull request that REDIRECTS the instance's trunk is refused rather than judged under the config it rewrote. Next: set trunk in .claude/sdd.json on this branch back to {value}.
- `FC-NOT-MERGEABLE` (forge-check.sh): the head does not merge onto {value} without conflicts, so there is no merge to verify. Next: merge {value} into the branch, resolve the conflicts, and push.
- `FC-PROFILE-FORGE-OVER-SET` (forge-check.sh): .claude/sdd.json records profile "forge", the forge check alone, and the tree that records it carries more than that set ({value}), so every question is asked, as for the full set.
- `FC-PROFILE-UNKNOWN` (forge-check.sh): .claude/sdd.json records a profile this check does not know, so every question is asked, as for the full set.
- `FC-REBASE-MERGE-ENABLED` (forge-check.sh): this repository allows rebase merges; a rebase merge lands every commit of this branch on {value} as direct feature code and the next check will refuse the trunk.
- `FC-REF-UNRESOLVED` (forge-check.sh): the base {value} does not resolve to a commit in {value} (tried the remote's branch, a local branch, and the value itself). Next: set fetch-depth: 0 on the workflow's checkout step, then re-run the check.
- `FC-REF-UNRESOLVED` (forge-check.sh): the head {value} does not resolve to a commit in {value}. Next: set fetch-depth: 0 on the workflow's checkout step, then re-run the check.
- `FC-SCRATCH-FAILED` (forge-check.sh): could not check out the base {value} as {value} in the scratch clone. Next: set fetch-depth: 0 on the workflow's checkout step, then re-run the check.
- `FC-SCRATCH-FAILED` (forge-check.sh): could not commit the scratch merge. Next: point TMPDIR at a writable directory with free space on the runner, then re-run the check.
- `FC-SCRATCH-FAILED` (forge-check.sh): could not copy the checkout privately into a scratch directory. Next: point TMPDIR at a writable directory with free space on the runner, then re-run the check.
- `FC-SCRATCH-FAILED` (forge-check.sh): could not create a scratch directory. Next: point TMPDIR at a writable directory with free space on the runner, then re-run the check.
- `FC-SCRATCH-FAILED` (forge-check.sh): could not write the copy of .claude/sdd.json the approval steps read. Next: check that the temporary directory is writable, then re-run the check.
- `FC-SHALLOW-CHECKOUT` (forge-check.sh): the checkout has no history (a shallow clone), so the audit would read nothing. Next: set fetch-depth: 0 on the workflow's checkout step, then re-run the check.
- `FC-STRICT-NOT-REQUIRED` (forge-check.sh): {value} requires this check but does not require branches to be up to date before merging (the setting is "Require branches to be up to date before merging", beside the required status checks; on a ruleset it is the required_status_checks rule's strict policy). Next: turn on "Require branches to be up to date before merging" for {value}.
- `FC-STRICT-NOT-REQUIRED` (forge-check.sh): {value} requires this check but does not require branches to be up to date before merging, so two pull requests can both be green against a stale base.
- `FC-TOOLCHAIN-REFUSED` (forge-check.sh): the toolchain probe refused (see above); every predicate below needs it. Next: install or repair the tool the line above names on the runner, then re-run the check.
- `FC-USAGE` (forge-check.sh): --author needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --base and --head are required. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --base needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --forge must be github or none. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --forge needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --forge-query needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --head needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --instance needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --protection-file needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): --repo needs a value. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): give --protection-file or --forge-query, not both. Next: run the same script with --help as its only argument to see the options it takes.
- `FC-USAGE` (forge-check.sh): unknown argument {text}. Next: run the same script with --help as its only argument to see the options it takes.

### The session hooks (SH-, SP-, SR- and CM-)

- `CM-BYPASS-SPELLED` (bypass-deny.sh): this command {value}. Next: run the command without the escape, and fix what the refusing hook named.
- `CM-HOOKSPATH-MOVED` (bypass-deny.sh): this git command moves core.hooksPath for its own run, which disarms every Setlist git hook at once (commit, merge and push) without touching the repository's configuration. Next: run the git command without -c core.hooksPath, and fix what the refusing hook named.
- `SH-JQ-BROKEN` (scope-hook.sh): jq is installed but does not work on this machine (it exits nonzero, or exits 0 and prints nothing), so this gate cannot read .claude/sdd.json and cannot tell whether this write lands on the trunk.
- `SH-LINK-CAP` (scope-hook.sh): this path is still a symbolic link after sixteen links, so the scope gate stopped following it and judged what it had reached; a longer chain ending in a role path is not seen here.
- `SH-NO-GIT` (scope-hook.sh): git is not usable here (it is missing, broken, or this is not a git repository), so this gate cannot tell which branch this write lands on and would otherwise allow feature code straight onto the trunk unchallenged.
- `SH-NO-JQ` (scope-hook.sh): jq is not installed, so this gate cannot read .claude/sdd.json and cannot tell whether this write lands on the trunk; it would otherwise allow feature code straight onto the trunk unchallenged.
- `SH-NO-PATH` (scope-hook.sh): this tool call carries neither file_path nor notebook_path, so the gate cannot tell whether the write lands on {value} and will not guess.
- `SH-NO-TOOLCHAIN` (scope-hook.sh): {value} is installed but does not work on this machine, so this gate cannot normalise the path it is meant to check and would otherwise allow feature code straight onto the trunk unchallenged.
- `SH-ROLES-SHAPE` (scope-hook.sh): .claude/sdd.json {value}, so the role paths this hook guards cannot be read and every write to the trunk would silently pass.
- `SH-SCAFFOLDED-SHAPE` (scope-hook.sh): .claude/sdd.json has a scaffolded value that is present and is not a boolean, so this gate cannot tell whether the trunk rule is in force and would otherwise stand down in silence, allowing feature code straight onto the trunk.
- `SH-SCAFFOLDED-UNREADABLE` (scope-hook.sh): the scaffolded flag in .claude/sdd.json could not be read (the reader returned no verdict), so whether the trunk rule is in force is not established.
- `SH-SDD-SHAPE` (scope-hook.sh): .claude/sdd.json is not a single JSON OBJECT (it does not parse, or it is an array, or it contains more than one document), so this gate cannot read the trunk name or the role paths and cannot tell whether this write lands on the trunk.
- `SH-TRUNK-INVALID` (scope-hook.sh): .claude/sdd.json declares a "trunk" that is not a non-empty string, so the trunk this project protects cannot be determined and every trunk check would silently pass.
- `SH-TRUNK-NOT-A-BRANCH` (scope-hook.sh): .claude/sdd.json records trunk {value}, which is not a local branch in this repository, so the trunk this project protects cannot be established and every trunk check would silently pass.
- `SH-TRUNK-WRITE` (scope-hook.sh): feature code never lands directly on {value}; open a spec or chore branch via /setlist:checkpoint.
- `SP-JQ-BROKEN` (stop-hook.sh): jq is broken here; run jq --version.
- `SP-NO-GIT` (stop-hook.sh): git could not read {value} as a work tree (git missing from PATH, a corrupt .git, or not the instance root), so the spec record cannot be checked. Next: run git status in the project root to see the failure, repair it, then end the turn.
- `SP-NO-GIT` (stop-hook.sh): git read {value} in place of {value}, so the spec record cannot be checked. Next: run git status in the project root, repair its .git, then end the turn.
- `SP-NO-GIT` (stop-hook.sh): git status -- specs/ failed in {value}, so the spec record cannot be checked. Next: run git status -- specs/ in the project root to see the failure, repair it, then end the turn.
- `SP-UNSTAGED-SPEC` (stop-hook.sh): the spec record ({value}) is unstaged; the next session reads the committed page.{value}{value} Use git restore on what was not meant. Next: run git add specs/ and commit it, then end the turn.
- `SP-UNSTAGED-STATUS` (stop-hook.sh): STATUS.md and {value} are unstaged; the next session reads the committed page.{value}{value} Use git restore on what was not meant. Next: run git add specs/ and commit it, then end the turn.
- `SP-UNSTAGED-STATUS` (stop-hook.sh): specs/STATUS.md is unstaged, and the next session re-grounds on the committed page. Next: run git add specs/STATUS.md and commit it with its work, then end the turn.
- `SR-CONFIG-UNREADABLE` (regrounding-hook.sh): this clone's git configuration could not be read (git config --local --get {value} failed), so whether the git hooks are armed is unknown here and nothing about them is claimed.
- `SR-HOOKS-NOT-ARMED` (regrounding-hook.sh): the git hooks are not armed: {value}, {value}

### The model probe (MP-)

- `MP-EXEC-OFF-TIER` (model-probe.sh): the {value} phase of opusplan was served {value}, not a {value} model. Next: ask whoever manages this machine's settings to permit the model Part 2 binds.
- `MP-FAMILY-UNREADABLE` (model-probe.sh): {value}: {value} names no model family, so this probe cannot say whether the {value} tier holds. Next: look up {value} in your provider's model list to see which family serves it.
- `MP-PLAN-OFF-TIER` (model-probe.sh): the {value} phase of opusplan was served {value}, not a {value} model. Next: ask whoever manages this machine's settings to permit the model Part 2 binds.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): could not create a scratch directory to probe from. Next: point TMPDIR at a writable directory, then re-run this probe.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): jq is not on PATH, so no result can be read. Next: install jq (brew install jq or apt-get install jq), then re-run this probe.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): the claude binary is not on PATH, so neither phase could be probed. Next: put claude on PATH, or pass its path with --claude, then re-run this probe.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): the claude binary {name} is not on PATH, so neither phase could be probed. Next: put claude on PATH, or pass its path with --claude, then re-run this probe.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): {value}: the probe exited {value}: {value}. Next: fix what the error names, then re-run this probe.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): {value}: the result is an error or unreadable: {value}. Next: fix what the result names, then re-run this probe.
- `MP-PROBE-UNAVAILABLE` (model-probe.sh): {value}: the result names no unique served model (modelUsage against usage). Next: re-run this probe, and report it to Setlist if this line repeats.
- `MP-USAGE` (model-probe.sh): --claude needs the path of the claude binary after it. Next: run the probe again with no argument, or with --which, --claude \<path-to-claude>, --plugin-dir \<dir> or --setting-sources \<user,project,local>, the options it takes.
- `MP-USAGE` (model-probe.sh): --plugin-dir names no directory: {value}. Next: pass the directory of the plugin tree, for a skill ${CLAUDE_PLUGIN_ROOT}, then run the probe again.
- `MP-USAGE` (model-probe.sh): --plugin-dir needs a plugin directory after it. Next: run the probe again with no argument, or with --which, --claude \<path-to-claude>, --plugin-dir \<dir> or --setting-sources \<user,project,local>, the options it takes.
- `MP-USAGE` (model-probe.sh): --setting-sources needs user, project or local, comma-joined, after it. Next: run the probe again with no argument, or with --which, --claude \<path-to-claude>, --plugin-dir \<dir> or --setting-sources \<user,project,local>, the options it takes.
- `MP-USAGE` (model-probe.sh): unknown argument: {value}. Next: run the probe again with no argument, or with --which, --claude \<path-to-claude>, --plugin-dir \<dir> or --setting-sources \<user,project,local>, the options it takes.

### The stamp, the refresh, unstamp and the other scripts (ST-)

- `ST-ANSWER-INVALID` (stamp.sh): answers: a profile line is spelled with a capital or a blank, so the stamp would not read it. Next: write the line as profile=solo or profile=forge, in lower case with no blanks, or remove it for the full set, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: mode must be new or retrofit. Next: set mode in .claude/stamp-answers.txt to new or retrofit, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp-forge.sh): answers: no trunk is given, this clone has no remote default branch, and the branch checked out is not the only local branch, so the trunk cannot be told from a feature branch. Next: set trunk= in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: profile carries a control character. Next: set profile in .claude/stamp-answers.txt to solo or forge as plain text, or remove the line for the full set, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: profile is given on {value} lines, and the stamp reads one. Next: keep one profile line in .claude/stamp-answers.txt (profile=solo for a one-person repository, profile=forge for the forge check alone, or no line for the full set of files), then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: profile must be solo, forge or full (got '{value}'). Next: set profile in .claude/stamp-answers.txt to solo for a one-person repository, to forge for the forge check alone, or leave the line out for the full set, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: project_name is required. Next: set project_name in .claude/stamp-answers.txt, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: stack is required. Next: set stack in .claude/stamp-answers.txt, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp-forge.sh): answers: the trunk read from this clone ('{value}') is not a name git takes for a branch. Next: set trunk= in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp-forge.sh): answers: trunk '{value}' is neither a local branch of this clone nor origin's branch of that name, so the check would guard a branch that is not here. Next: set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, spelled as git branch -a shows it here, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp-forge.sh): answers: trunk '{value}' is not a name git takes for a branch. Next: set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp-forge.sh): answers: trunk '{value}' matches branches only in case: {value}. Next: set trunk in .claude/stamp-answers.txt to one of them as git branch -a spells it, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: trunk is {value}, which git does not accept as a branch name. Next: set trunk in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: trunk is {value}, which is not a plain branch name (no refs/ path, no leading -, no space or control character). Next: set trunk in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: trunk is {value}, which names no local branch in this repository. Next: set trunk in .claude/stamp-answers.txt to a branch git branch lists here, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: user_email carries a control character. Next: set user_email in .claude/stamp-answers.txt to the handle as plain text, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: user_email is longer than 200 characters. Next: set user_email in .claude/stamp-answers.txt to one handle of at most 200 characters, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: working_mode is required. Next: set working_mode in .claude/stamp-answers.txt, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: {value} is not a model id (letters, digits and . _ : @ / [ ] - only). Next: set {value} in .claude/stamp-answers.txt to the id the probe printed, or to nothing when the probe could not read that phase, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: {value} is {value}, which does not exist in this repository, and a retrofit governs the code the repository already has, so its role paths come from the tree, never from the default. Next: set {value} in .claude/stamp-answers.txt to a directory this repository has (git ls-files lists them), then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: {value} is {value}, which {value} {value}, a file this stamp writes; a role path is a directory of your code, never a file the stamp writes, a path below one, nor a directory holding one. Next: set {value} in .claude/stamp-answers.txt to the directory your code (or your tests) lives in, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: {value} must be a clean relative path (non-empty, no .. segment, no leading /, no quote, no backslash, no control character); got {value}, and {value}. Next: set {value} in .claude/stamp-answers.txt to the directory your code lives in as a plain relative path, for example src, then run the stamp again.
- `ST-ANSWER-INVALID` (stamp.sh): answers: {value} must be yes or no (got '{value}'). Next: set {value} in .claude/stamp-answers.txt to yes or no, then run the stamp again.
- `ST-ARG-NOT-FOUND` (stamp.sh): answers file not found: {value}. Next: write the answers to .claude/stamp-answers.txt (the /setlist:new interview does), then run the stamp again.
- `ST-ARG-NOT-FOUND` (spec-hash.sh): cannot enter the spec's directory. Next: check that the spec's directory can be read (ls -ld on it), then run /setlist:checkpoint again.
- `ST-ARG-NOT-FOUND` (part.sh): edition file not found: {value}. Next: run the same command again with the path of an existing edition file, or with no file to read the plugin's own edition.
- `ST-ARG-NOT-FOUND` (part.sh): no Part matches id "{text}" in {text}; available ids:. Next: run the same command with one of the ids listed above.
- `ST-ARG-NOT-FOUND` (part.sh): no Part matches that id. Next: run the same command with one of the ids the edition lists.
- `ST-ARG-NOT-FOUND` (spec-hash.sh): no such spec file. Next: run /setlist:checkpoint again with the path of the spec file, for example specs/0012-name.md.
- `ST-ARG-NOT-FOUND` (spec-hash.sh): no such spec file: {text}. Next: run /setlist:checkpoint again with the path of the spec file, for example specs/0012-name.md.
- `ST-ARG-NOT-FOUND` (spec-attest.sh): no such spec file: {value}. Next: run /setlist:checkpoint again with the path of the spec file, for example specs/0012-name.md.
- `ST-ARG-NOT-FOUND` (refresh-instance.sh): not a directory: {value}. Next: run the command again with the instance's directory.
- `ST-ARG-NOT-FOUND` (plugin-skew.sh): not a directory: {value}. Next: run the same command again with the plugin tree's directory, or with no argument for the tree it ships in.
- `ST-ARG-NOT-FOUND` (plugin-version.sh): not a directory: {value}. Next: run the same command again with the plugin tree's directory.
- `ST-ARG-NOT-FOUND` (unstamp.sh): {value} is not a directory. Next: run /setlist:remove again with the instance's directory itself, not a symlink to it.
- `ST-ARM-FAILED` (refresh-instance.sh): core.hooksPath was written without error but does not read back as .githooks, so the hooks would be inert. Next: run git config --show-origin --get-all core.hooksPath in the instance to find the value that wins.
- `ST-ARM-FAILED` (stamp.sh): core.hooksPath was written without error but does not read back as .githooks; the git-hook boundary is NOT ARMED: the hooks would be inert. Next: run git config --show-origin --get-all core.hooksPath here to find the value that wins.
- `ST-ARM-FAILED` (stamp.sh): could not record the pre-stamp {value} in {value}'s config; the git-hook boundary is NOT ARMED. Next: arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and {value} stay as they are).
- `ST-ARM-FAILED` (stamp.sh): could not set core.hooksPath in {value}; the git-hook boundary is NOT ARMED: the hooks are stamped but INERT. Next: arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and {value} stay as they are).
- `ST-ARM-FAILED` (stamp.sh): could not set merge.ff in {value}; the git-hook boundary is NOT ARMED: a fast-forward merge would bypass pre-merge-commit. Next: arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and {value} stay as they are).
- `ST-ARM-FAILED` (refresh-instance.sh): merge.ff was written without error but does not read back as false, so a fast-forward merge would bypass pre-merge-commit. Next: run git config --show-origin --get-all merge.ff in the instance to find the value that wins.
- `ST-ARM-FAILED` (stamp.sh): merge.ff was written without error but does not read back as false; the git-hook boundary is NOT ARMED: a fast-forward merge would bypass pre-merge-commit. Next: run git config --show-origin --get-all merge.ff here to find the value that wins.
- `ST-ARM-FAILED` (stamp.sh): no .githooks/ was stamped, so there is no git-hook boundary to arm. Next: report this line, with the command that printed it, as a refusal issue in the Setlist repository.
- `ST-ATTEST-UNDECLARED` (spec-attest.sh): .claude/sdd.json declares no attestation custody. Next: declare it in .claude/sdd.json as "attestation": {"required": true, "custody": "signer", "verify_with": ".claude/approvers.pub"}, then approve the spec again with /setlist:checkpoint.
- `ST-CASE-COLLISION` (stamp.sh): refusing to stamp: this repository has {value}, and on this filesystem {value} is the same directory, so what the stamp writes there would be recorded as {value}, where no Setlist hook reads it, and the instance would read armed while its spec checks read nothing. Next: rename {value} with git mv (in two steps, through {value}.tmp, when only the case changes), then run the stamp again.
- `ST-CONFIG-UNREADABLE` (board.sh): .claude/sdd.json does not parse. Next: run jq . .claude/sdd.json to find the syntax error, then fix it.
- `ST-CONFIG-UNREADABLE` (refresh-instance.sh): refusing to refresh: .claude/sdd.json has a .plugin field that is not an object, so the version this instance records cannot be read and a downgrade would be indistinguishable from an upgrade. Next: set "plugin" in .claude/sdd.json to an object such as {"version": "\<the version this instance was stamped with>"}, then run /setlist:upgrade again.
- `ST-CONFIG-UNREADABLE` (refresh-instance.sh): refusing to refresh: {value} does not parse as JSON, so the recorded plugin version cannot be read. Next: run jq . .claude/sdd.json to find the syntax error, fix it, then run /setlist:upgrade again.
- `ST-EDITION-UNREADABLE` (stamp.sh): Appendix C extraction produced an empty specs/TEMPLATE.md. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:remove and then /setlist:new again.
- `ST-EDITION-UNREADABLE` (part.sh): extraction failed with status {value} in {value}. Next: run echo x | awk 1 here; a working awk prints x.
- `ST-EDITION-UNREADABLE` (part.sh): extraction failed with status {value}. Next: report this line, with the command that printed it, as a refusal issue in the Setlist repository.
- `ST-EDITION-UNREADABLE` (part.sh): id "{value}" matches more than one heading in {value}; the edition is malformed. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-EDITION-UNREADABLE` (part.sh): no SDD-LIFECYCLE-STATES block found in {value}; the canonical lifecycle enumeration is missing or its markers were renamed. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-FORGE-CARRIES-MORE` (stamp-forge.sh): refusing to add the forge check: {value}. Next: for what was found: {value}; then run the stamp again where the add is still wanted.
- `ST-FORGE-NOT-A-REPOSITORY` (stamp-forge.sh): profile=forge adds the forge check to an existing repository, and {value} is not the top of one. Next: run the stamp again with the top of the repository's working tree as its target.
- `ST-FORGE-RECORD-KEPT` (refresh-instance.sh): refusing to refresh: .claude/stamp-record.json records the forge check alone and .claude/sdd.json the {value} set, so a refresh would leave that record over a larger set. Next: in one commit take .claude/stamp-record.json out (git rm .claude/stamp-record.json): it is the forge add's, and this instance no longer reads as the forge check alone. Then run /setlist:upgrade again.
- `ST-FORGE-RECORD-KEPT` (stamp.sh): refusing to stamp: the kept .claude/stamp-record.json records the forge check alone, and a stamp kept beside it would leave that record over a larger set. Next: with .claude/sdd.json recording "profile": "forge" as the add wrote it (git log -p -- .claude/sdd.json shows it), run /setlist:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b); /setlist:upgrade grow then takes the solo instance to the full set.
- `ST-FORGE-RECORD-KEPT` (unstamp.sh): refusing: .claude/stamp-record.json records the forge check alone, and this instance carries more than that set ({value}), so the record does not name what this instance carries. Next: in one commit take .claude/stamp-record.json out (git rm .claude/stamp-record.json): it is the forge add's, and this instance no longer reads as the forge check alone. Then run /setlist:remove again; with no record it reads the instance by what it carries.
- `ST-GIT-FAILED` (refresh-instance.sh): could not make a private copy of the repository to read it (a shared copy with nothing checked out, at the trunk {value}, failed). Next: run git fsck in the repository to name the damaged object, then run the command again.
- `ST-GIT-FAILED` (board.sh): git fetch of {value} from {value} failed: {value}. Next: run git fetch {value} here to see the error, then run the board again.
- `ST-GIT-FAILED` (board.sh): git for-each-ref over refs/remotes/{value}/spec/ failed. Next: run git for-each-ref refs/remotes/{value}/spec/ here to see the error; git fsck names a damaged object.
- `ST-GIT-FAILED` (board.sh): git log of {value} failed. Next: run git log -1 {value} here to see the error; git fsck names a damaged object.
- `ST-GIT-FAILED` (board.sh): git ls-tree of the trunk's specs/ failed. Next: run git ls-tree {value} specs/ here to see the error; git fsck names a damaged object.
- `ST-GIT-FAILED` (board.sh): git ls-tree of {value} failed. Next: run git ls-tree {value} specs/ here to see the error; git fsck names a damaged object.
- `ST-GIT-FAILED` (board.sh): git show {value}:{value} failed. Next: run git show {value}:{value} here to see the error; git fsck names a damaged object.
- `ST-GROW-FORGE` (refresh-instance.sh): refusing to grow here: forge grows to solo by a stamp, not a refresh (it writes the session layer, the git hooks and the edition, merges .claude/sdd.json and records the audit frame). Next: run /setlist:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b). Commit the result, open the pull request and merge it before any other.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/sdd.json already names "roles" other than the answers: it records {value}, and the answers are src_role={value}, tests_role={value}. Next: answer src_role and tests_role as .claude/sdd.json records them, or remove "roles" from it and commit, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/sdd.json declares an audit.baseline the trunk audit refuses ({value}), and every push from the armed clone would be refused. Next: correct or remove audit.baseline in .claude/sdd.json, commit, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/sdd.json names "profile" {value} times, and a reader that keeps the first would not read what jq reads. Next: leave one "profile": "forge" in .claude/sdd.json, commit, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/sdd.json records "profile": "forge", and {value}, as a grow that did not finish leaves it (or hooks this repository added after the forge check). Next: take out what an earlier run of the grow wrote (git status names it; git stash -u sets it aside), move hooks this repository keeps there itself to a directory of their own, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/sdd.json records "profile": "forge", but .claude/stamp-record.json is not the record the forge add writes (mode forge, the four files and the directories of the add, no backups). Next: restore the record the forge add wrote (git log -- .claude/stamp-record.json), or move it aside, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/sdd.json records no trunk git takes for a branch ('{value}'). Next: set "trunk" in .claude/sdd.json to the branch pull requests merge onto, commit, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: .claude/stamp-record.json is not a plain file. Next: restore the record the forge add wrote (git log -- .claude/stamp-record.json), then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: origin/{value} ({value}) is not contained in the local {value} ({value}), so the baseline would be older than merges the forge already made, and the first push from the armed clone would judge them. Next: bring the local {value} up to the remote (git switch {value} && git pull --ff-only), fork the grow branch from it, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: the answers name the trunk '{value}' and .claude/sdd.json records '{value}'; the grow keeps the recorded trunk. Next: leave trunk out of the answers, or set it to the recorded trunk, then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: the recorded trunk '{value}' is not a branch in this clone, so the commit the audit starts from cannot be named. Next: check out the trunk once (git branch --track {value} origin/{value}), then run the retrofit again.
- `ST-GROW-FORGE` (stamp-grow.sh): refusing to grow: this branch does not contain the tip of {value} ({value}), which the grow records as audit.baseline, so the grow commit would not descend from it. Next: fork the grow branch from {value} as it stands (git switch -c grow {value}), then run the retrofit again.
- `ST-HOOK-NOT-EXECUTABLE` (setlist-delivery-lib.sh): .githooks/{text} was delivered but is not executable; git would skip it in silence. Next: run chmod +x .githooks/{text} in the instance, then run /setlist:upgrade.
- `ST-HOOK-NOT-EXECUTABLE` (stamp.sh): .githooks/{value} (the chain pass-through) is not executable; git would skip it silently. Next: run chmod +x .githooks/{value} here, then run /setlist:upgrade in this directory to finish the delivery.
- `ST-HOOK-NOT-EXECUTABLE` (refresh-instance.sh): wrote the chain pass-through .githooks/{value} but it is not executable; git would skip it in silence. Next: run chmod +x .githooks/{value} in the instance, then run /setlist:upgrade again.
- `ST-HOOKSPATH-FOREIGN` (refresh-instance.sh): refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, {value} (foreign: {value}), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from {value} with it (gitleaks, detect-secrets and commit-msg validation are commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Next: put the hooks that are not Setlist's in a directory of their own outside .githooks/ that the refresh can read (where core.hooksPath names a directory that is missing, install or repair the tool that owns it), point core.hooksPath at that directory, then run /setlist:upgrade again. The refresh chains a layer it can read.
- `ST-HOOKSPATH-FOREIGN` (stamp.sh): refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, {value} (foreign: {value}), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from {value} with it (gitleaks, detect-secrets and commit-msg validation are commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Next: put the hooks that are not Setlist's in a directory of their own outside .githooks/ that the stamp can read (where core.hooksPath names a directory that is missing, install or repair the tool that owns it), point core.hooksPath at that directory, then run the stamp again; the stamp chains a layer it can read.
- `ST-HOOKSPATH-FOREIGN` (refresh-instance.sh): refusing to arm: the hook layer git already runs from, {value}, is Setlist's own directory, and these file(s) in it do not match any Setlist release byte for byte: {value}. Next: move the listed files out of .githooks/ (keep your changes in a hook of your own), then run /setlist:upgrade again.
- `ST-HOOKSPATH-FOREIGN` (stamp.sh): refusing to arm: the hook layer git already runs from, {value}, is Setlist's own directory, and these file(s) in it do not match any Setlist release byte for byte: {value}. Next: move the listed files out of .githooks/ (keep your changes in a hook of your own), then run the stamp again.
- `ST-IN-SESSION` (unstamp.sh): refusing to apply: {value}. Next: run the command /setlist:remove gave you from a terminal outside the Claude Code session.
- `ST-LITE-OVERSIZED` (spec-hash.sh): {value} is declared Tier: lite and would declare more than five files under Owns:, and the close refuses a lite spec over five files. Next: drop the Tier: lite line through /setlist:checkpoint, or split the work, then declare the file.
- `ST-NO-APPROVER` (spec-attest.sh): no approver identity. Next: set git user.email here (git config user.email \<your address>), then approve the spec again with /setlist:checkpoint.
- `ST-NO-JQ` (refresh-instance.sh): --observe: jq is missing or not working here, and the audit reads its configuration with it. Next: install or reinstall jq (jq --version names the failure), then run --observe again.
- `ST-NO-JQ` (board.sh): jq is missing or does not run (the board reads .claude/sdd.json and the status record with it). Next: install or reinstall jq (jq --version names the failure), then run the board again.
- `ST-NO-JQ` (spec-attest.sh): jq is missing or does not run, so the attestation custody in .claude/sdd.json cannot be read. Next: install or reinstall jq (jq --version names the failure), then approve the spec again with /setlist:checkpoint.
- `ST-NO-JQ` (stamp.sh): jq is missing or not working here (jq -n 1 did not print 1). Next: install jq (brew install jq or apt-get install jq), then run the stamp again.
- `ST-NO-JQ` (unstamp.sh): jq is missing or not working here (jq -n 1 did not print 1). Next: install or reinstall jq (jq --version names the failure), then run /setlist:remove again.
- `ST-NO-JQ` (refresh-instance.sh): refusing to refresh: jq is installed but does not work here (run on a one-key document it did not print the value back: it exited nonzero, or exited 0 and printed nothing), so the version recorded in .claude/sdd.json cannot be read and a downgrade would be indistinguishable from an upgrade. Next: run jq --version to see the failure, then reinstall jq.
- `ST-NO-JQ` (refresh-instance.sh): refusing to refresh: jq is not installed, so the version recorded in .claude/sdd.json cannot be read and a downgrade would be indistinguishable from an upgrade. Next: install jq, then run /setlist:upgrade again.
- `ST-NO-TMPDIR` (stamp.sh): could not make a temporary directory to build .claude/sdd.json in; nothing has been written. Next: point TMPDIR at a writable directory, then run the stamp again.
- `ST-NO-TMPDIR` (refresh-instance.sh): no private workspace for the clone. Next: point TMPDIR at a writable directory, then run the command again.
- `ST-NO-TMPDIR` (spec-hash.sh): no scratch directory. Next: point TMPDIR at a writable directory, then run the refresh again.
- `ST-NO-TMPDIR` (board.sh): no temporary directory. Next: point TMPDIR at a writable directory, then run the board again.
- `ST-NOT-A-REPO` (refresh-instance.sh): --observe: {value} is not a git repository, so there is no history to read. Next: run --observe again with the repository's directory as its last argument.
- `ST-NOT-A-REPO` (spec-hash.sh): {value} is not inside a git repository, so there is no committed spec to compare with. Next: run the refresh on the spec in the instance's clone.
- `ST-NOT-A-REPO` (board.sh): {value} is not inside a git repository. Next: run the board again with --dir pointing at a clone of the instance.
- `ST-NOT-AN-INSTANCE` (refresh-instance.sh): refusing to refresh: no .claude/sdd.json at {value}, so this is not a framework instance (or its config is missing). Next: run /setlist:upgrade from the instance's root, the directory that carries .claude/sdd.json.
- `ST-NOT-AN-INSTANCE` (unstamp.sh): {value} has no .claude/sdd.json, so it is not a Setlist instance. Next: run /setlist:remove again with the directory that carries .claude/sdd.json.
- `ST-NOT-AN-INSTANCE` (board.sh): {value} has no .claude/sdd.json, so it is not a Setlist instance. Next: run the board again with --dir pointing at the clone that carries .claude/sdd.json.
- `ST-NOT-AN-INSTANCE` (unstamp.sh): {value} is this plugin's own tree, not an instance. Next: run /setlist:remove again with the directory of the instance to remove Setlist from.
- `ST-OWNS-SHAPE` (spec-hash.sh): the ownership reader could not read {value}. Next: check that awk runs here (awk --version), then run the command again.
- `ST-OWNS-SHAPE` (spec-hash.sh): {value} already carries an Owns: line the ownership reader refuses ({value}), so a declaration added beside it would still be refused at the close. Next: rewrite that Owns: line through /setlist:checkpoint, one repo-relative file per line, then run the command again.
- `ST-OWNS-SHAPE` (spec-hash.sh): {value} is outside the ownership grammar (a glob, a directory, a quoted, escaped or empty path, a line break, or a path outside the repository), so it cannot be declared: a declared set that cannot be enumerated is an exemption wearing a declaration. Next: declare one verbatim repo-relative file per argument, then run the command again.
- `ST-OWNS-SHAPE` (spec-hash.sh): {value} names a directory, and a declaration names files: a directory declared would claim every file that ever lands under it. Next: declare each file under it by name, one repo-relative file per argument, then run the command again.
- `ST-PATH-UNSAFE` (setlist-delivery-lib.sh): could not deliver {text}: {text}. Next: remove the symlink or directory the reason names, then run /setlist:upgrade.
- `ST-PATH-UNSAFE` (refresh-instance.sh): refusing to arm: {value} Nothing has been changed. Next: remove the symlink or directory the message names, then run /setlist:upgrade again.
- `ST-PATH-UNSAFE` (stamp.sh): refusing to stamp: {value} Nothing has been written. Next: remove the .githooks symlink, then run the stamp again.
- `ST-PATH-UNSAFE` (unstamp.sh): refusing, because a directory this would touch is not safely inside {text}:. Next: remove the symlink each listed directory names, then run /setlist:remove again.
- `ST-PATH-UNSAFE` (unstamp.sh): refusing, because a path this would touch is not safely inside {text}:. Next: remove the symlink each listed path names, then run /setlist:remove again.
- `ST-PATH-UNSAFE` (unstamp.sh): refusing: {value}: {value}. Next: remove the symlink the message names, then run /setlist:remove again.
- `ST-PLUGIN-TREE-INCOMPLETE` (refresh-instance.sh): scripts/private-copy.sh is missing, so the private copy the audit reads cannot be made. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:upgrade again.
- `ST-PLUGIN-TREE-INCOMPLETE` (unstamp.sh): scripts/setlist-delivery-lib.sh is missing beside this script. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:remove again.
- `ST-PLUGIN-TREE-INCOMPLETE` (stamp.sh): scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again.
- `ST-PLUGIN-TREE-INCOMPLETE` (refresh-instance.sh): scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:upgrade again.
- `ST-PLUGIN-TREE-INCOMPLETE` (stamp.sh): setlist-delivery-lib.sh loaded but ctl_bytes is not defined; refusing to stamp with the control-character test absent. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again.
- `ST-PLUGIN-TREE-INCOMPLETE` (refresh-instance.sh): setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to run with the displacement guard absent. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:upgrade again.
- `ST-PLUGIN-TREE-INCOMPLETE` (stamp.sh): setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to stamp with the displacement guard absent. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again.
- `ST-PLUGIN-TREE-INCOMPLETE` (unstamp.sh): setlist-delivery-lib.sh loaded without SETLIST_GIT_HOOK_NAMES. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:remove again.
- `ST-PLUGIN-TREE-INCOMPLETE` (stamp.sh): template missing: templates/{value} (STAMP-TREE.md and the tree disagree). Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again.
- `ST-PLUGIN-TREE-INCOMPLETE` (stamp.sh): templates/ not found at the plugin root ({value}). Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again.
- `ST-PLUGIN-TREE-INCOMPLETE` (refresh-instance.sh): templates/hooks/ not found at the plugin root ({value}). Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:upgrade again.
- `ST-PLUGIN-TREE-INCOMPLETE` (spec-hash.sh): the hook library is not beside this script ({value}), so a spec line could not be printed bounded. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:checkpoint again.
- `ST-PLUGIN-TREE-INCOMPLETE` (setlist-delivery-lib.sh): the reader family did not load from the hook library of the plugin tree (templates/git-hooks/setlist-hook-lib.sh). Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-PLUGIN-TREE-INCOMPLETE` (stamp.sh): {value} not found at the plugin root ({value}); the edition is three files. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again.
- `ST-PLUGIN-TREE-INCOMPLETE` (part.sh): {value} not found at the plugin root ({value}); the edition is three files. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-PREFLIGHT-REFUSED` (setlist-delivery-lib.sh): refusing to {value}:. Next: for the lines above, {value}, then {value}.
- `ST-PROFILE-FORGE-OVER-SET` (refresh-instance.sh): refusing to refresh: .claude/sdd.json and .claude/stamp-record.json record the forge check alone, and {value}, unarmed, as a grow from the forge check that did not finish leaves it (or hooks this repository added after the forge check). Next: take out what the earlier grow wrote (git status names it; git stash -u sets it aside), then run /setlist:retrofit with profile=solo on a branch of the trunk to grow it, or run /setlist:upgrade again to refresh the check alone.
- `ST-PROFILE-FORGE-OVER-SET` (refresh-instance.sh): refusing to refresh: .claude/sdd.json records "profile": "forge", the forge check alone, and this instance carries more than that set ({value}), so a refresh of the check alone would leave the rest at another version. Next: take out what the reason above names, or, where this instance is meant to carry it, in one commit remove "profile" from .claude/sdd.json for the full set, or set it to "solo" for the solo set{value}, then run /setlist:upgrade again.
- `ST-PROFILE-FORGE-OVER-SET` (refresh-instance.sh): refusing to refresh: .claude/sdd.json records "profile": "forge", the forge check alone, and this instance carries more than that set ({value}), so a refresh of the check alone would leave the rest at another version. Next: the record names the set a later stamp wrote over the forge add: in one commit, remove "profile" from .claude/sdd.json where .github/CODEOWNERS is present, for the full set, or set it to "solo" where it is not, then run /setlist:upgrade again.
- `ST-PROFILE-FORGE-OVER-SET` (refresh-instance.sh): refusing to refresh: .claude/sdd.json records "profile": "forge", the forge check alone, and {value}, so what this instance carries cannot be established. Next: restore .claude/stamp-record.json as the add wrote it (git log -p -- .claude/stamp-record.json shows it), then run /setlist:upgrade again.
- `ST-PROFILE-KEPT` (stamp.sh): refusing to stamp: the answers say profile={value} and the kept .claude/sdd.json does not read as a JSON object, so a retrofit, which keeps that file, could not record the profile in it. Next: repair .claude/sdd.json and add "profile": "{value}" to it, or remove the profile line from .claude/stamp-answers.txt for the full set, then run the stamp again.
- `ST-PROFILE-KEPT` (stamp.sh): refusing to stamp: the answers say profile={value} and the kept .claude/sdd.json records {value}; a retrofit keeps that file, so the stamp would write one set and record the other. Next: make the two agree: for a one-person repository add "profile": "solo" to .claude/sdd.json by hand and keep profile=solo in the answers; for the full set remove the key and the profile line; then run the stamp again.
- `ST-PROFILE-KEPT` (stamp.sh): refusing to stamp: the answers say profile={value} and the kept .claude/sdd.json records {value}; a retrofit keeps that file, so the stamp would write one set and record the other. Next: run /setlist:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b); /setlist:upgrade grow then takes the solo instance to the full set.
- `ST-PROFILE-UNKNOWN` (refresh-instance.sh): refusing to refresh: .claude/sdd.json records "profile" as {value}, which this plugin does not know (it knows solo and forge; absent is the full set of files). Next: set "profile" in .claude/sdd.json back to the value the instance was stamped with (git log -p -- .claude/sdd.json shows it): "forge" for the forge check alone, which arms nothing, or "solo"; or remove the key for the full set, which arms the git hooks; then run /setlist:upgrade again.
- `ST-PROFILE-UNKNOWN` (stamp.sh): refusing to stamp: the kept .claude/sdd.json records "profile" as {value}, which this plugin does not read as a profile (it knows solo and forge; absent is the full set of files), and a retrofit keeps that file. Next: set "profile" in .claude/sdd.json to "solo" or "forge" as the repository was stamped (git log -p -- .claude/sdd.json shows what it recorded), or remove the key for the full set, then run the stamp again.
- `ST-RECORD-MALFORMED` (unstamp.sh): refusing: {value} does not parse as the stamp's record, so what the stamp wrote cannot be read. Next: restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), then run /setlist:remove again.
- `ST-RECORD-MALFORMED` (unstamp.sh): refusing: {value} is not a regular file. Next: restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), then run /setlist:remove again.
- `ST-REFRESH-BACKWARDS` (stamp-grow.sh): refusing to grow: this would move the instance BACKWARDS. Next: update the Setlist plugin the way it was installed (the README's Install section has the commands), restart the session, then run /setlist:retrofit again.
- `ST-REFRESH-BACKWARDS` (refresh-instance.sh): refusing to refresh: this would move the instance BACKWARDS. Next: update the Setlist plugin the way it was installed (the README's Install section has the commands), restart the session, then run /setlist:upgrade again.
- `ST-REFRESH-INCOMPLETE` (refresh-instance.sh): INCOMPLETE: the git-hook boundary is NOT in force here (see the NOT ARMED note above). Next: in a linked worktree, run /setlist:upgrade from the main worktree; below the top of a repository, make the instance its own repository.
- `ST-REFRESH-INCOMPLETE` (refresh-instance.sh): INCOMPLETE: the hooks are current but .claude/settings.json still needs the edit(s) named above. Next: make the edit(s) named above in .claude/settings.json by hand, then run the refresh again until it exits 0.
- `ST-SESSION-STALE` (refresh-instance.sh): refusing to refresh: this session is not bound to the newest plugin tree present in the cache, so it would install the older hook bytes and report an upgrade. Next: restart the Claude Code session, then run /setlist:upgrade again.
- `ST-SIGN-FAILED` (spec-attest.sh): ssh-keygen -Y sign failed, so no attestation was written. Next: load your signing key into ssh-agent (ssh-add \<path-to-private-key>), then approve the spec again with /setlist:checkpoint.
- `ST-SPEC-CUT-SKEW` (spec-hash.sh): {text} quotes the Closing report heading inside a closed fence above its real one, and this instance records plugin {text}: hooks stamped by an older plugin end the hashed range at that quote, so until they are refreshed the session warning reads SPEC DRIFT and, with attestation on, the commit is refused SLH-ATTEST-STALE. Next: run /setlist:upgrade in this instance, which refreshes the hooks to this cut.
- `ST-SPEC-DRIFTED` (spec-hash.sh): the committed spec already reads drifted from its recorded Spec-hash ({value} against {value}), so this is not a refresh after Owns: appends. Next: set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE.
- `ST-SPEC-DRIFTED` (spec-hash.sh): the spec changed beyond appended Owns: lines since its last commit (a line was removed or edited: {value}). Next: set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE.
- `ST-SPEC-DRIFTED` (spec-hash.sh): the spec changed beyond appended Owns: lines since its last commit (added: {value}). Next: set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE.
- `ST-SPEC-DRIFTED` (spec-hash.sh): the spec changed in its hashed range since its last commit ({value}), so the declaration would be signed with a change nobody approved. Next: commit or undo that change first; a change beyond an Owns: line goes to REVISED with Planner sign-off and is re-approved with /setlist:checkpoint on its return to ACTIVE.
- `ST-SPEC-FENCE-OPEN` (spec-hash.sh): the hashed range of {text} ends at a Closing report heading inside a fence opened above it and never closed, so a fence line written later in the Closing report (a pasted report has one) would close it and move the end of the range, and the hash would read as drifted at the close. Next: close the fence above the Closing report heading, then run the command again, before the spec is signed; once it is signed, the change goes through REVISED.
- `ST-SPEC-UNCOMMITTED` (spec-hash.sh): HEAD carries no {value} to compare with. Next: commit the spec through /setlist:checkpoint, then run the refresh again.
- `ST-SPEC-UNCOMMITTED` (spec-hash.sh): the working copy of {value} carries a Spec-hash written since its last commit ({value}; the committed spec records {value} and reads in step with it), so an earlier append is not committed yet. Next: commit the spec as it stands (or restore it with git restore), then run the command again.
- `ST-SPEC-UNCOMMITTED` (spec-hash.sh): {value} is not tracked, so there is no committed spec to compare with. Next: commit the spec through /setlist:checkpoint, then run the refresh again.
- `ST-SPEC-UNHASHED` (spec-hash.sh): {value} carries no Spec-hash: field inside its hashed range. Next: flip the spec to ACTIVE through /setlist:checkpoint, which writes the Spec-hash: field.
- `ST-SPEC-UNHASHED` (spec-hash.sh): {value} carries no Spec-hash: field. Next: flip the spec to ACTIVE through /setlist:checkpoint, which writes the Spec-hash: field.
- `ST-TARGET-NOT-EMPTY` (stamp-forge.sh): refusing to add the forge check: .claude/sdd.json already exists and nothing else of a stamp is here, which is what /setlist:remove leaves. Next: delete .claude/sdd.json in a pull request of its own and merge it, then run the add on a branch of the trunk and open the pull request that adds the check.
- `ST-TARGET-NOT-EMPTY` (stamp-forge.sh): refusing to add the forge check: these paths already exist:{value}.{value} Nothing has been written. Next: move the named paths aside, or keep the instance and run /setlist:upgrade in it.
- `ST-TARGET-NOT-EMPTY` (stamp.sh): refusing to overwrite existing files (mode=new stamps onto an empty directory):. Next: run /setlist:retrofit in this directory, which stamps onto a project that already has files.
- `ST-TOOL-MISSING` (spec-hash.sh): neither sha256sum nor shasum is available. Next: install sha256sum (GNU coreutils) or shasum (Perl), then run the command again.
- `ST-TOOL-MISSING` (spec-attest.sh): ssh-keygen is required to sign and is not installed. Next: install OpenSSH 8.0 or later, which carries ssh-keygen -Y sign, then approve the spec again with /setlist:checkpoint.
- `ST-USAGE` (refresh-instance.sh): --apply is given twice. Next: run the command again with --apply once.
- `ST-USAGE` (spec-attest.sh): --approver needs an identity after it. Next: run /setlist:checkpoint again with only --key \<path> and --approver \<identity> beside the spec file.
- `ST-USAGE` (board.sh): --dir wants a path. Next: run the board again with the instance directory after --dir.
- `ST-USAGE` (unstamp.sh): --dry-run and --yes name two modes. Next: run /setlist:remove again with one of --dry-run or --yes.
- `ST-USAGE` (refresh-instance.sh): --grow is given twice. Next: run the command again with --grow once.
- `ST-USAGE` (spec-attest.sh): --key needs the path of the private signing key after it. Next: run /setlist:checkpoint again with only --key \<path> and --approver \<identity> beside the spec file.
- `ST-USAGE` (refresh-instance.sh): --merges takes a positive whole number of merges; got '{value}'. Next: run the command again with a positive whole number after --merges, for example --merges 50.
- `ST-USAGE` (refresh-instance.sh): --observe: no --role given. Next: run --observe again with --role \<path> for each directory your feature code lives in.
- `ST-USAGE` (refresh-instance.sh): --observe: the role path {value} is not a clean path relative to the repository root. Next: run --observe again with each --role a path relative to the repository root, for example --role src.
- `ST-USAGE` (board.sh): --owns \<file> needs --spec \<NNNN>, the spec making the append. Next: run the board again with --spec \<NNNN> beside --owns, naming the spec that makes the append.
- `ST-USAGE` (board.sh): --owns wants a file. Next: run the board again with a file after --owns, for example --owns src/app.ts --spec 0012.
- `ST-USAGE` (refresh-instance.sh): --role is --observe's: --delta reads the roles the instance records. Next: run --delta again without --role.
- `ST-USAGE` (board.sh): --spec wants a number. Next: run the board again with the spec number after --spec, for example --spec 0012.
- `ST-USAGE` (board.sh): --spec wants a spec number, got {value}. Next: run the board again with a spec number after --spec, for example --spec 0012.
- `ST-USAGE` (refresh-instance.sh): --trunk is --observe's: --delta reads the trunk the instance records. Next: run --delta again without --trunk.
- `ST-USAGE` (refresh-instance.sh): --{value}: unknown argument '{value}'. Next: run the command again in the shape --observe [--merges N] [--trunk \<name>] --role \<path>... \<repo>, or --delta [--merges N] \<instance-dir>.
- `ST-USAGE` (spec-hash.sh): no file to declare was named after the spec. Next: run spec-hash.sh --append-owns \<spec> \<file> [\<file>...] with each file the build acquired.
- `ST-USAGE` (board.sh): unknown argument: {value}. Next: run /setlist:board again, or the same script with --help as its only argument to see the options it takes.
- `ST-USAGE` (spec-attest.sh): unknown option {value}. Next: run /setlist:checkpoint again with only --key \<path> and --approver \<identity> beside the spec file.
- `ST-USAGE` (unstamp.sh): unknown option {value}; usage: unstamp.sh [--dry-run | --yes] \<instance-dir>. Next: run /setlist:remove again with --dry-run or --yes and the instance directory.
- `ST-USAGE` (part.sh): usage: part.sh \<part-id>|--list [edition-file]. Next: run the same command with --list to see the ids it takes.
- `ST-USAGE` (plugin-version.sh): usage: plugin-version.sh --compare \<a> \<b>. Next: run the same command again with exactly two versions after --compare, for example --compare 2.19.0 2.18.0.
- `ST-USAGE` (plugin-version.sh): usage: plugin-version.sh [--name] [tree-dir]. Next: run the same command again with at most one directory, the plugin tree to read.
- `ST-USAGE` (refresh-instance.sh): usage: refresh-instance.sh [--apply] [--grow] \<instance-dir>, or --observe [--merges N] [--trunk \<name>] --role \<path>... \<repo>, or --delta [--merges N] \<instance-dir>. Next: run /setlist:upgrade, which calls this script with the instance directory.
- `ST-USAGE` (stamp.sh): usage: stamp.sh \<answers-file> \<target-dir>. Next: run /setlist:new again, which writes the answers file and passes it with the target directory.
- `ST-USAGE` (unstamp.sh): usage: unstamp.sh [--dry-run | --yes] \<instance-dir>. Next: run the same command with the instance directory last, as /setlist:remove shows it.
- `ST-USAGE` (spec-attest.sh): {value} does not begin with a spec number, so no attestation path can be derived. Next: run /setlist:checkpoint again on the spec file whose name begins with its number, for example specs/0012-name.md.
- `ST-USAGE` (refresh-instance.sh): {value} needs a value, followed by the directory. Next: run the command again with a value after {value} and the directory last, for example --observe --role src .
- `ST-VERSION-UNREADABLE` (stamp.sh): cannot determine this plugin's version, so the instance would be stamped without one; see the message above. Next: do what the Next line of the message above names, then run the stamp again.
- `ST-VERSION-UNREADABLE` (plugin-version.sh): no plugin manifest at {value}. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-VERSION-UNREADABLE` (plugin-version.sh): not a version: '{value}' or '{value}' (component {value} is not a number). Next: run the same command again with two versions of the form MAJOR.MINOR.PATCH, for example --compare 2.19.0 2.18.0.
- `ST-VERSION-UNREADABLE` (plugin-version.sh): not a version: '{value}'. Next: run the same command again with two versions of the form MAJOR.MINOR.PATCH, for example --compare 2.19.0 2.18.0.
- `ST-VERSION-UNREADABLE` (stamp-grow.sh): refusing to grow: .claude/sdd.json records a plugin version this script cannot read ('{value}'), so the direction of the move cannot be established. Next: set "plugin.version" in .claude/sdd.json to the version this instance was stamped with, for example "2.19.0", then run /setlist:retrofit again.
- `ST-VERSION-UNREADABLE` (refresh-instance.sh): refusing to refresh: this plugin's own version is undeterminable, so the direction of the move cannot be established. Next: do what the Next line of the message above names, then run /setlist:upgrade again.
- `ST-VERSION-UNREADABLE` (refresh-instance.sh): refusing to refresh: {value} records a plugin version this script cannot read ('{value}'), so the direction of the move cannot be established. Next: set "plugin.version" in .claude/sdd.json to the version this instance was stamped with, for example "2.19.0", then run /setlist:upgrade again.
- `ST-VERSION-UNREADABLE` (plugin-version.sh): the manifest at {value} declares no {value} field this script can read. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-VERSION-UNREADABLE` (plugin-version.sh): the manifest at {value}/.claude-plugin/plugin.json declares an unreadable version: '{value}'. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again.
- `ST-WRITE-FAILED` (refresh-instance.sh): --delta: could not write the upgraded configuration into the private clone. Next: point TMPDIR at a writable directory with free space, then run --delta again.
- `ST-WRITE-FAILED` (refresh-instance.sh): --observe: could not write the configuration into the private clone. Next: point TMPDIR at a writable directory with free space, then run --observe again.
- `ST-WRITE-FAILED` (stamp.sh): .claude/sdd.json, built before the first write, does not read back: .{value} is {value}, the stamp asked for {value}; nothing has been written. Next: check the jq on PATH (jq --version, and which jq), then run the stamp again.
- `ST-WRITE-FAILED` (stamp.sh): could not build .claude/sdd.json from templates/claude/sdd.json.tmpl with jq; nothing has been written. Next: check that jq runs (jq --version), then run the stamp again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not create .claude/hooks in {value}; nothing was refreshed. Next: run mkdir -p .claude/hooks in the instance to see why it fails, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (stamp-forge.sh): could not create the directories of the forge check. Next: check that the repository is writable, then run the stamp again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not create {value} in {value}; {value} was not delivered. Next: run mkdir -p {value} in the instance to see why it fails, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not deliver the forge check's workflow to .github/workflows/: {value}. Next: remove or repair the path the reason names, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not deliver the ownership file to .github/CODEOWNERS: {value}. Next: remove or repair the path the reason names, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not deliver the workflow: {value}. Next: remove or repair the path the reason names, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not deliver {value}: {value} Nothing has been recorded. Next: remove or repair the path the reason names, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (stamp-forge.sh): could not read the blob id of {value} for {value}. Next: run git hash-object --no-filters -- {value} in the target to see the failure.
- `ST-WRITE-FAILED` (stamp.sh): could not read the blob id of {value} for {value}; the files above are stamped, and scripts/unstamp.sh will read this instance as stamped without a record. Next: run git hash-object --no-filters -- {value} in the target to see the failure.
- `ST-WRITE-FAILED` (stamp.sh): could not record "hooks_chain" in .claude/sdd.json, so the hook layer this stamp chains would stop running; the boundary is not armed. Next: run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist:upgrade in this directory to finish the delivery.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not record plugin {value} in {value}; the old file is left in place. Next: run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (stamp.sh): could not record plugin.version in .claude/sdd.json after the hook set was delivered; the files above are stamped, and this instance records no version until a refresh records it. Next: run /setlist:upgrade in this directory, which records the version.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not record the refreshed bytes in .claude/stamp-record.json; the check and the version are refreshed, and the old record is left in place. Next: run jq . .claude/stamp-record.json to see why jq cannot rewrite it, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): could not refresh .claude/hooks/{value}.sh: {value} Nothing has been recorded. Next: remove or repair the path the reason names, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (stamp.sh): could not write the chain pass-through .githooks/{value}; the chained layer's {value} hook would stop running in silence. Next: check that .githooks/ is writable (ls -ld .githooks), then run /setlist:upgrade in this directory to finish the delivery.
- `ST-WRITE-FAILED` (stamp-forge.sh): could not write {value} with jq. Next: check that jq runs (jq --version), then run the stamp again.
- `ST-WRITE-FAILED` (stamp.sh): could not write {value}; the files above are stamped, and scripts/unstamp.sh will read this instance as stamped without a record. Next: check that .claude/ in the target is writable (ls -ld .claude).
- `ST-WRITE-FAILED` (stamp-forge.sh): could not write {value}; the files above are written, and scripts/unstamp.sh will read them without a record. Next: check that .claude/ is writable, then run the stamp again.
- `ST-WRITE-FAILED` (stamp-forge.sh): could not write {value}; the files before it may already be written. Next: remove what was written (git status names it), then run the stamp again.
- `ST-WRITE-FAILED` (setlist-delivery-lib.sh): installing {text} FAILED: the rename of its new copy over it did not complete; {text}. Next: check that the directory of the file named is writable and has free space, then run /setlist:upgrade.
- `ST-WRITE-FAILED` (setlist-delivery-lib.sh): staging {text} FAILED: its new copy could not be written beside it; no file of the set was replaced. Next: check that the directory of the file named is writable and has free space, then run /setlist:upgrade.
- `ST-WRITE-FAILED` (stamp-forge.sh): the check or its library at the target is not this plugin's bytes after the copy ({value}). Next: remove what was written (git status names it), then run the stamp again.
- `ST-WRITE-FAILED` (spec-hash.sh): the declarations and the new digest could not be written into {value}. Next: check that the spec file is writable (ls -l on it), then run the command again.
- `ST-WRITE-FAILED` (spec-hash.sh): the declarations could not be composed for {value}. Next: check that the scratch directory is writable (TMPDIR), then run the command again.
- `ST-WRITE-FAILED` (refresh-instance.sh): the forge check and its library were not delivered (named above). Next: do what the Next line of the failure above names, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): the forge check or its library is not this plugin's bytes after the delivery, so no version is recorded. Next: run /setlist:upgrade again.
- `ST-WRITE-FAILED` (stamp-grow.sh): the grow could not {value}; the retrofit files above are written and not armed, {value}. Next: run git status to see what the retrofit wrote, take it out (git stash -u, or git checkout -- . and git clean on the named paths), then run the retrofit again.
- `ST-WRITE-FAILED` (refresh-instance.sh): the hooks and the git-hook boundary were delivered, but writing the recorded plugin version to {value} failed. Next: check that .claude/sdd.json is writable (ls -l .claude/sdd.json), then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): the hooks were refreshed but recording the plugin version in {value} failed. Next: run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (refresh-instance.sh): the hooks were refreshed but the rewritten {value} did not read back as one JSON object recording plugin {value}, so the old file is left in place untouched (jq exited 0 and wrote nothing, or wrote something else). Next: run jq --version to see the failure, then run /setlist:upgrade again.
- `ST-WRITE-FAILED` (spec-hash.sh): the new digest could not be written into {value}. Next: check that the spec file is writable (ls -l on it), then run the refresh again.
- `ST-WRITE-FAILED` (stamp.sh): the tracked hook set was not delivered (named above); the files listed before it may already be stamped. Next: do what the Next line of the failure above names, then run /setlist:upgrade in this directory to finish the delivery.
- `ST-WRITE-FAILED` (setlist-delivery-lib.sh): {text} FAILED (exit {text}). Next: run the command printed above in the instance to see why it fails, then run /setlist:upgrade.
