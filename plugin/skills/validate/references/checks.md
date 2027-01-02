# The long checks of /setlist-sdd:validate: 13, 18 to 22 and 24, and one part of 2

2. **A settings file that turns the session hooks off.** Run
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session-hooks.sh" .` from the
    repository's top and quote its line. It writes nothing and starts no session.
    - Exit 1, `ST-SESSION-HOOKS-OFF`, is a FINDING: none of the four hooks runs
      in this clone on this machine, the SessionStart pointer included, so no
      session can say so. The
      line names each file that decides. The fix, on approval: take the key out
      of that file; or, where the user's own settings file is meant to keep it,
      set `"disableAllHooks": false` in `.claude/settings.local.json` at the
      repository's top (the main checkout's, in a linked worktree), which wins
      over the user's and the project's. A managed file is its manager's to
      change. A project settings file Claude Code skips is repaired. Never edit a
      settings file outside the repository yourself.
    - Exit 0 is no finding. A file the line names as skipped or unread is
      INFORMATION: nothing in it is in force, its permission rules included.
    - Exit 2 (`ST-NO-JQ`) read nothing: report it, never as a pass.
    To confirm the state, the user can open `/hooks` in a session here, on the
    build in row H32 of the compatibility table. Say what the script does not
    see: a `--settings` flag, a policy a server or a device manager
    delivers, and a file Claude Code rejects for the value of another key. Say
    too that a session started in a subdirectory loads no project settings, so
    none of the four runs there: start Claude Code at the instance's root.

13. The `release` block is COHERENT. An absent block
    is NOT a finding: it reads as `model: none`. A declared model has the marker
    it claims:
    - `model` is one of `none`, `tags`, `version-file`. Any other value is a
      finding.
    - `tags` with no tag matching the declared pattern: INFORMATION
      before the first release, a finding after one.
    - `version-file` with no file at the declared path: a finding, always.
    - A marker fact that is present but EMPTY (an empty tag pattern, an empty
      path) is a finding.

18. **The git-hook boundary is LIVE**. Any of these three missing is a FINDING:
    - `.githooks/` exists and carries `pre-commit`, `pre-merge-commit`,
      `pre-push` and `setlist-hook-lib.sh`, and the three hooks are
      EXECUTABLE: git skips a non-executable hook silently.
    - `git config core.hooksPath` is `.githooks`. Without it git runs
      `.git/hooks` and every file above is inert.
    - `git config merge.ff` is `false`. Without it a fast-forward merge fires
      NO hook at all.
    Both settings live in `.git/config`, which is not cloned, so a fresh
    clone lacks them and the fix is to re-run the refresh.
    Report what is missing and the exact command that restores it.
    - **No stamp or upgrade was stopped part way.** `.claude/setlist-run.json`
      stands only while one runs. Run the upgrade's report
      (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh-instance.sh" .`): where it
      says a run is under way, report that, with the step it gives for a note
      dated ahead of the clock, and no finding. Otherwise a note
      found here is a FINDING (`ST-RUN-STOPPED`), unless its `claim` field is
      true and its `command` is not `remove`, which says that run wrote nothing:
      the boundary may be half delivered, or half taken out by a remove, and the
      record may not yet name all that was written. Quote its `command` field
      and report the fix: run that command again (`/setlist-sdd:new`,
      `/setlist-sdd:retrofit`, `/setlist-sdd:upgrade`, `/setlist-sdd:upgrade grow`
      or `/setlist-sdd:remove`), which finishes it. One
      that does not parse as JSON is reported as unreadable, never as absent.
    - **The trunk audit's declared baseline** (`audit.baseline` in
      `.claude/sdd.json`), REPORT-ONLY. The audit walks from the commit that
      introduced `.claude/sdd.json` unless this key declares another. **Ask the audit's own
      question, never re-derive it:** run
      `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh-instance.sh" .` in REPORT
      mode (no `--apply`; it writes nothing) and quote its
      `.claude/sdd.json audit.baseline` line.
      - **Present** and usable: it should equal what the refresh writes, the commit
        that added `.githooks/pre-push`, or, when the refresh is delivering the
        boundary now, the trunk's tip at that
        moment. Any other usable value is a DECLARATION: say so, name both
        commits and how many merges
        lie between them, and leave it alone. A value the audit cannot use is
        reported with the refusal the line names, because every push is
        refused until it is corrected.
      - **Absent** while `.githooks/pre-push` was added in a LATER commit than
        `.claude/sdd.json` (compare the two with
        `git log --root --diff-filter=A --format=%H -- <path> | tail -n1`):
        a FINDING, because every push is refused. Name the refresh as the fix
        and the value it would write. Absent with the two arriving together is
        correct.

19. **The status record versus the page**. Where `.claude/status.json` is
    present, cross-check the
    record against specs/STATUS.md: a spec whose record token and inventory
    row disagree, a chore done in one and open in the other. **Divergence is
    INFORMATION, never a finding that blocks.** Report each
    divergence with both values so the human can fix the page (or discover the
    hand edit). An ABSENT record is a supported state. A record that is present and
    MALFORMED is a FINDING: every gate that reads it refuses, so the instance
    cannot close anything until it is fixed.

20. **Double declaration**: one file in two specs'
    `Owns:` sets, or in a spec's set and a chore's `files`. INFORMATION, never
    a finding: a file may change hands. What the audit refuses is the second close
    whose branch never took the first's change (`SLH-OWNS-OVERLAP`). Report
    the file and both owners. Then
    run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh"` and report each
    `overlap:` line it prints beside the local ones, still as INFORMATION.

21. **The two wiring files the refresh leaves when the team changed them**. Report, BY FILE, which
    of `.github/workflows/setlist-forge-check.yml` and `.github/CODEOWNERS`
    differs from its template (`cmp -s` against
    `${CLAUDE_PLUGIN_ROOT}/templates/root/.github/workflows/setlist-forge-check.yml`
    and `${CLAUDE_PLUGIN_ROOT}/templates/root/github/CODEOWNERS.tmpl`). Both are
    the team's: replace neither yourself.
    - The ownership file differing is INFORMATION once its `@OWNER` slot
      is filled (a standing slot is check 8's finding). One in which no line puts
      `/.github/` under an owner, as the refresh's report says, leaves the check's own wiring an unreviewed
      change: say so by path, and recommend
      the line under the team's own owner.
    - The workflow
      differing is INFORMATION, and a FINDING when its edited
      form no longer runs `.claude/hooks/forge-check.sh`, because then the
      required check verifies nothing. One the refresh's report says holds an
      older release's bytes is replaced by `/setlist-sdd:upgrade`: recommend it. One
      it calls STALE is a FINDING: quote its printed edit.
    - Either file ABSENT is a finding recommending `/setlist-sdd:upgrade`, with two
      exceptions for the ownership file. Under `"profile": "solo"` its
      absence is INFORMATION (`/setlist-sdd:upgrade grow`
      delivers it), unless `.claude/stamp-record.json` names it: the
      stamp then wrote the full set and solo was recorded after it, so say so, and keep it a
      finding if others build here. Where the
      project keeps its ownership file at the root or in `docs/`, that file is in
      force, and the finding is each protected path
      it does not put under an owner, as the refresh's report names them.

22. **The diagram reports**. Where no file under `docs/diagrams/` carries a
    `Synced by:` line and `.claude/sdd.json` declares no `diagram_command`, the
    diagram checks are not armed: report nothing. Otherwise these are REPORTS
    and never findings that block, each with its subject, the measured evidence
    and the one-edit fix:
    - **Over twelve nodes.** Any diagram file whose Mermaid block draws more
      than twelve primary nodes. Name the file and the count, and recommend the
      split (`docs/diagrams/components/<parent>/<child>.md`), or, for a diagram
      drawn INLINE in another document, cutting a node.
    - **Undiagrammed ownership.** Role paths appearing in closed specs' `Owns:`
      lines that no L3 diagram names as a node. Name the paths.
    - **Stale nodes from earlier specs.** Node names that are path-shaped and do
      not resolve in the tree, whose `%% spec NNNN` is not the current work.
      Name the node, the file, and the spec that introduced it, with the two
      exits: redraw it in a close that names the file in the diagram
      field, or retire it with a note.
    - **Generated edges no hand diagram draws**, where `diagram_command` is
      declared: edges present in `docs/diagrams/generated/` that appear in no
      hand-drawn file.
24. **The model binding answers now**. First, at no quota and whatever the
    settings say, run
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/session-hooks.sh" --served .` and quote
    its line: the model the last session here was served, as the Stop hook
    recorded it, and when. It is INFORMATION and never a verdict: it may be
    older than the last session, and it does not stand in for the
    probe below, which reads both phases. Then, where `.claude/settings.json` sets `"model":
    "opusplan"`, say first, before anything runs, that this check spends two
    short headless sessions of the user's quota (about 0.21 USD for the pair), then run
    `bash "${CLAUDE_PLUGIN_ROOT}/scripts/model-probe.sh" --plugin-dir "${CLAUDE_PLUGIN_ROOT}"` and quote its lines.
    It probes the plan phase and the execution phase of `opusplan` and prints
    the model each served, and a `served <phase> <id>` line per phase. Where
    `.claude/sdd.json` records `models` (the ids the bootstrap probe read),
    compare each live id with the recorded one and
    name a change ("planning: recorded <id>, served now <id>"): a report, not
    a finding, unless the family left its tier (rc 1 below). Where nothing is
    recorded, say so and print the live ids. rc 1
    (`[MP-PLAN-OFF-TIER]` or `[MP-EXEC-OFF-TIER]`) is a finding: a phase was
    served by a model outside its tier's family, which a managed allowlist or a
    provider that does not serve the family can cause; report the phase, the
    model and the script's sentence, and fix nothing. rc 2
    (`[MP-PROBE-UNAVAILABLE]`, `[MP-FAMILY-UNREADABLE]`) is a report with its
    reason, never a pass. A served version older than the one the edition's model table
    names, in the right family, is a line, not a finding. Where the model line
    is absent or names something else, say the
    check did not run and why. Then read the model this check's own delegated
    run was served (the journal line SKILL.md asks for): where it is not a
    Haiku 5 model, say which Haiku generation served it, as a line and never
    a finding, because `haiku` resolves to an earlier generation on some
    providers.
    Last, name the provider this session runs under, read from the provider
    selection in its environment and settings: the Anthropic API, Claude
    Platform on AWS, or a cloud-provider platform (name it by category). Where
    it cannot be told, say so. On anything but the Anthropic API, and where the
    provider cannot be told, print one line for every tier this check probed,
    its own delegated run included: `served <tier> <id> (Claude Code <version>,
    <date>)`, as lines and never findings. Quote the CLI version from `claude --version`.
