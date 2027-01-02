# Known limitations, in full

Setlist's guarantee lives in the git hooks, and the push-time trunk audit is what stands between unreviewed work and a shared trunk. The hooks at commit and merge time refuse earlier, and a route past one of them is still refused at push. The Claude Code session layer is advice.

A git hook can refuse what git hands it. It cannot refuse what never reaches it: a flag that skips it, a clone that never armed it, a checkout that removes it, content the forge does not show the check, or a committer who crafts history to pass the audit.

### Design boundaries (18)

#### Week one, one developer

<a id="per-clone-hooks"></a>
- **Git hooks are per-clone, and the tracked directory narrows that without closing it.** Affects you if anyone works in a second clone: a fresh clone runs no hook until it is armed. Run `/setlist-sdd:upgrade` (or `scripts/refresh-instance.sh --apply .`) in every clone, and for a team require the forge check on the trunk.
  - The hooks travel in the tracked `.githooks/`. The git settings that point at them, `core.hooksPath` and `merge.ff=false`, do not travel. The second makes merges that used to fast-forward create merge commits.
  - The hooks run what the repository carries: the commands in the `gates` block of `.claude/sdd.json` (its `gate_command` where there is no block), its `diagram_command`, and the hooks of the directory `hooks_chain` names. The forge check runs the `push` gate in CI. Review a change to those keys as you would a change to the hooks.
  - A push run from outside the checkout, with `--git-dir` or `GIT_DIR`, runs no hook.

<a id="no-verify"></a>
<a id="skip-hooks-escape"></a>
- **`--no-verify` and `SETLIST_SKIP_HOOKS=1` skip the git hooks, the push-time audit included.** Affects you if anyone uses either, or runs a `/ship` or `/steward` watch, where Claude Code follows a pull request for you. Use `SETLIST_SKIP_TRUNK_AUDIT=1` when you mean to skip the audit alone, never carry the wide variable in a shell profile, and require the forge check if the trunk must hold against them.
  - At push the wide variable skips the trunk audit and the content scan, and says so on stderr. The narrow one skips the audit alone; the content scan (secrets and style) and the claim checks (is the spec open on the trunk, is its number free) still run.
  - By the vendor's documentation, a watch runs its own commits, merges and pushes with the git hooks off. The forge check on the pull request still reads them. No watch starts on native Windows, or where a deny rule matches `git push`, so such a rule prevents one.
  - `pre-push` finds the trunk audit through `CLAUDE_PLUGIN_ROOT` when the variable is set. A value pointing at a tree you do not trust runs that tree's audit.

<a id="hookspath-conflict"></a>
- **git allows one `core.hooksPath`, so Setlist runs another hook manager's hooks through its own rather than beside them.** Affects you if the repository uses husky, lefthook or pre-commit. Commit `.claude/sdd.json` and the `.githooks/` pass-throughs with the migration, and run `/setlist-sdd:upgrade` when a session opens with `[SR-HOOKS-NOT-ARMED]` after a dependency install.
  - The other layer is chained: its location is recorded as `hooks_chain`, and every Setlist hook runs that layer's hook of the same name. In `pre-commit` and `pre-merge-commit` it runs before Setlist's checks, and in the other hooks after them.
  - A manager that sets `core.hooksPath` back on install switches Setlist off until the refresh runs again. husky's `prepare` script does this on `npm install`.
  - A clone where the manager was never installed runs Setlist's hooks and reports the chained layer as missing. The stamp and the upgrade refuse to arm over a configured directory that is absent or unreadable, or, where git does not run `.githooks/` yet, over a `.githooks/` that already holds an executable hook that is not Setlist's.
  - `SETLIST_ADOPT_HOOKSPATH=1` displaces the other layer and chains nothing.

<a id="fast-forward"></a>
- **`git merge --ff-only`, `--ff` and `--squash`: a fast-forward fires no merge hook, and squash needs one flag under the stamped setting.** Affects you if you merge by hand, from a GUI, or by squash. Close with `/setlist-sdd:checkpoint`, which uses `--no-ff`, and for a one-off squash run `git -c merge.ff=true merge --squash <branch>`.
  - An explicit `--ff` or `--ff-only` beats the `merge.ff=false` Setlist sets, and git then has no merge hook to run. The audit at push reads the result. A compliant close that arrives as one commit passes: a squash, or a fast-forward of a one-commit branch. A fast-forward of a longer branch is refused on its earlier commits that carry feature code.
  - A plain `--squash` under the setting fails with `fatal: options '--squash' and '--no-ff.' cannot be used together`.

<a id="trunk-name"></a>
- **The trunk audit's frame is declared in `.claude/sdd.json`, the trunk by name and the baseline by commit, and a declaration is a claim under the same custody as the rest of `.claude/`.** Affects you if the branch you merge onto is not the one recorded, if someone edits those keys, or if you push from a fresh clone of a long history. The file says which branch is audited and from which commit, so whoever can edit it can weaken the audit. Record the branch you merge onto, and review a change to it, to `audit.baseline`, to `roles` (the paths that hold feature code and tests) or to `plugin.version` as a change to the hooks.
  - An instance that merges onto a branch with another name is ungoverned. At push, a ref at the local trunk's tip is audited as the trunk whatever it is called, unless the remote's trunk already holds that commit. So is a branch the remote holds as a symbolic ref onto its trunk (rows D4, D7 and D8 of the plugin's `scripts/trunk-table.md`).
  - The audit walks what descends from `audit.baseline`, and with no key from the commit that introduced `.claude/sdd.json`. A baseline moved to the tip leaves it nothing to walk. At push, a declared baseline's walk starts no later than where the pushed tip meets the remote's trunk, where this clone holds the remote's tip.
  - A trunk commit that writes `plugin.version` lower than a parent's is refused at push (`SLH-VERSION-DOWN`).
  - The first push of the trunk in a fresh clone walks the whole frame once, about 7 minutes for 2,000 commits on a Mac. So does the first after an upgrade, a new git, bash, jq or core tool, or a change to the trunk, the roles, the baseline or git's diff and merge settings. A walk that is stopped goes on from where it was. On git older than 2.38 nothing is kept, so every push of the trunk walks the whole frame. Moving a declared `audit.baseline` forward, as a reviewed change, shortens a long one.
  - Commits this clone audited clean, with no report line, are kept in `.git/setlist/audit-record` and not judged again here. A shell can append to that file. Every other clone reads the commit the first time it pushes a trunk that holds it; the forge check reads only what a pull request brings. Delete the file, or run the audit by hand, for a full reading.

#### Ordinary use

<a id="review-ref-namespace"></a>
- **The push-time hooks read only the branch and tag namespaces, so a push to a review-ref namespace is ungoverned by them.** Affects you if you push to Gerrit's `refs/for/<branch>` or a similar namespace. Require the forge check where your forge is GitHub, or push the trunk directly so the audit reads it.
  - `pre-push` reads `refs/heads/*` and `refs/tags/*`, and reports by name any other ref it skipped, except one the push deletes.

<a id="scan-scoping"></a>
<a id="scan-best-effort"></a>
- **Secret and style scanning is best-effort early warning, not a guarantee.** Affects everyone who commits: the scan catches accidents and will miss things. Treat any secret that reached a commit as COMPROMISED and rotate it, whatever the hooks reported.
  - It reads how random a value is and not what it says, so `password = "correct-horse-battery-staple"` passes.
  - It reads a random value on a secret-named key in the forms of assignment, list and call that Part 6 names. Any other form passes with nothing said, so a real key there is not seen unless it has a provider's own shape: a list with a plain `=` and a comma after its last value, a pair in brackets (`["API_KEY", "..."]`, `{"API_KEY", "..."}`), a name and a value both in back quotes, a name in back quotes before a `=`, a name that is not a call's first argument, a value inside a call of its own (`String("...")`), a sign before the quote in a call (`Set("API_KEY", @"...")`), and a list that could be JavaScript and whose last value is no quoted string (`token, user = "...", name;`).
  - It cannot tell vendored code, quoted text or test fixtures from your own writing, and splitting the commit does not help. Declare repo-relative globs in `scan_exclusions`, for example `["vendor/**", "test/fixtures/**"]`. Every skip is printed with its glob, and `*.*` excludes every path with an extension.
  - git fires no commit hook for `git cherry-pick`, `git rebase` or `git am`, so what they bring is scanned at push. A merge commit's own change to a path marked binary or `-diff` in the attributes is not read there. Nor, on a line written in the merge commit itself, is a list of names with no keyword before it, but for its last name with the first value, where no round bracket stands round the names and no bracket round the values.
  - The em-dash scan runs only where `scans.emdash` is true. A new stamp leaves it off unless you answer yes. An upgrade from before 2.17.0 keeps it on; set the key to false to stop it.

<a id="checkout-switch"></a>
- **A checkout decides which hooks exist: a branch that does not carry `.githooks/` runs no git hook, and commit and merge time read the checked-out `.claude/sdd.json`.** Affects you if some branches predate Setlist. Keep `.claude/sdd.json` and `.githooks/` on every branch that carries governed work, and require the forge check on the trunk, which reads the pull request's branch whatever is checked out.
  - `pre-commit` and `pre-merge-commit` exit in silence where the checked-out branch carries no `.claude/sdd.json`.
  - At push, the trunk audit, the content scans and the approval check read each pushed tip's own configuration where it carries one (rows B2, B6 and B7 of the plugin's `scripts/trunk-table.md`). A branch tip with none is scanned under the file of the trunk commit it leaves from, then your checkout's, then that of the first pushed tip that has one. A trunk tip with none is audited under the checkout's file, uncommitted edits included, and is reported unaudited (`SLH-REF-NOT-AUDITED`) when the checkout has none either and another pushed tip carries one.
  - From a checkout without the file, a push whose tips carry none is refused where the remote's branch carries it (`SLH-CONFIG-REMOVED`), or where the remote's tip is not held here, until you fetch it (`SLH-CONFIG-UNREAD`). `scripts/unstamp.sh`, through `/setlist-sdd:remove`, is the way out.

<a id="platform-list"></a>
- **The set of tested platforms is a list, not a proof.** Affects you if you run anything but Linux or macOS, or if a gate command needs a tool your shell profile puts on PATH. Read the release notes' platform list as the claim, and on Windows run Git for Windows with jq 1.7 or later on PATH.
  - The suite runs without its slow tier on Linux under two awks and on macOS under bash 3.2 at every push; the slow tier runs there only when the workflow is started by hand. Windows gets a smoke at every push, and the full suite on an x64 PC from time to time, not before every release.
  - On Windows a hook call costs several times a Mac's: 1.24 s for a docs commit on an x64 PC, against 0.22 s on a Mac.
  - On ARM Windows running x64 Git for Windows, a hook's bash has been seen to die after it decided to refuse, so git read success and the refusal was lost. Setlist does not detect that machine. Use a Git for Windows built for ARM64, which was not measured here.
  - The hooks run in a non-interactive shell. A tool that nvm or pyenv puts on PATH from your profile is not found there, so set PATH inside the gate command.

<a id="close-review"></a>
- **The close review is a second model on your own account: it shares the builder's blind spots on taste, not on bytes, so its block is a verdict per criterion and never a grade.** Affects every close that touches your code or tests. Use it to learn whether each criterion is met, do not rely on it for design judgement, and keep trying the feature yourself.
  - git refuses a close of feature code whose `close-review` block ends in neither a passed round nor your written acceptance. The hook reads the block and not who wrote it, so a person can type one.
  - The reviewer has a fresh context and tools that only read and search. The session writes the diff to a file for it.
  - After two rounds the decision is yours: `verdict: ACCEPTED-BY-HUMAN` with the finding ids records it beside the reviewer's verdict. A close that touches no role path is not reviewed; its block reads `round 1: SKIP-DOCS-ONLY`, and git refuses the close without it.

#### Diagrams as claims (2.7.0)

<a id="diagram-checks"></a>
<a id="path-shaped-names"></a>
<a id="render-check"></a>
- **A diagram check compares a claim to a diff and a lockfile to a command's output; it does not judge whether a drawing is true of the code.** Affects you once the diagram checks are armed. Review a diagram the way you review a Closing report, and read the printed list of names it did not check.
  - Two things arm them: a file under `docs/diagrams/` with a `Synced by:` header line, or a `diagram_command` in `.claude/sdd.json`. A `docs/diagrams/` directory with neither stays unarmed.
  - The checks establish that every file a close names is one it touched, that every path marked `%% spec NNNN` with the closing spec's number exists, and that the generated view equals what the declared command prints. A touched diagram the close does not name passes beside one it does, and a missing path with another spec's mark, or with none, is reported and not refused.
  - A drawn name is a path when it contains a slash and no whitespace: `api["src/api"]` is checked and `api["The API"]` is not. A path outside the repository is not checked either. Write the path in the node's own label.
  - The first `Architecture diagram:` line of the spec decides, wherever it stands. Keep that label on one line, inside the Closing report and nowhere above it, and name the files of a change, `updated (<files>)`: `updated in this commit` is refused.
  - Three Mermaid spellings are not read: a `{...}` label, a `>...]` label, and a label separated from its node by a space.
  - The render check runs in the forge check's workflow and can refuse there. It fetches its parser from the npm registry, so a registry that is down can hold a pull request. Local hooks never render.

#### The session layer: advisory, and its one parser frozen

<a id="hard-deny-expansion"></a>
<a id="parser-spellings"></a>
<a id="armed-check"></a>
<a id="bash-escape"></a>
<a id="hook-timeout"></a>
<a id="advisory-persuades"></a>
- **The session layer persuades; its one deny is a nudge a crafted command passes.** Affects you if you count on the session hooks to stop an agent. Put the boundary where it holds, the git hooks and a forge check the trunk requires, and run `/setlist-sdd:upgrade` when a session opens with `[SR-HOOKS-NOT-ARMED]`, from the main worktree if you are in a linked one.
  - **It advises.** The scope hook's warning reaches the agent with the write's result, and the agent may go on. It speaks of writes under the role paths on the trunk, and on any branch it says when it cannot use its tools, `.claude/sdd.json`, its `scaffolded` or its `trunk`, a trunk that names no local branch included. Until `/scaffold` has run it does not check `trunk`. A `roles` value it cannot use is named on the trunk alone. Otherwise, on another branch and on a detached HEAD, it says nothing.
  - **It can be off.** `"disableAllHooks": true` in a settings file turns off all four hooks, and a hook that is off cannot say so. Two things undo it: a false in a managed file or, for a true in your own or the project's file, a false in the clone's `.claude/settings.local.json` (row H32 of the [compatibility table](plugin/setlist.md#compatibility-the-dated-table)). `/setlist-sdd:validate` and the upgrade's report name the file (`ST-SESSION-HOOKS-OFF`). They do not read a `--settings` flag, a policy a server or a device manager delivers, or a file Claude Code rejects for the value of another key.
  - **It can be absent.** A session started in a subdirectory runs none of the four. By the vendor's documentation, neither does a cloud thread in a Claude Code project.
  - **It can be edited.** In auto mode, an edit that disarms the bypass deny was made when the prompt asked for it; accept-edits mode refused the hook-script edits it was asked for.
  - **The deny reads spellings.** These pass it:
    - an expansion before the flag (`git commit -m ${MSG} --no-verify`), or a git alias that carries the flag;
    - a persistent `git config core.hooksPath /dev/null`, which the next session start reports and does not refuse;
    - the skip variable behind a wrapper other than a bare `env` or `export`;
    - another interpreter (`bash -c "git commit -n"`), git's configuration in the environment, or a PowerShell spelling it does not know;
    - a command a skill injects as it loads, and, below the build in row H21 of the [compatibility table](plugin/setlist.md#compatibility-the-dated-table), one the Monitor tool starts. From the build in row H28, a `PreSkillShellCommand` hook of your own can refuse the skill's command.
  - **Bash is not watched for writes.** `cat >`, `sed -i` or a heredoc draws no warning from the scope hook. The stamped deny on reading `.env` files covers seven file names.
  - **A hook that fails to run is mostly skipped.** Past its `timeout`, the scope hook or the Stop hook is skipped and the call proceeds; raise `timeout` in `.claude/settings.json` if that happens. The bypass deny blocks the command instead, from the build in row H17 of the table; without a working jq or awk it allows in silence.
  - **A matcher that is no valid pattern never runs.** On Claude Code 2.1.287 and 2.1.292 a PreToolUse hook with the matcher `Write|(` did not run and the write went through. The inverse case fails closed: since 2.1.288, by the vendor's changelog, a call whose input cannot be handed to a hook is blocked.

#### Teams: the forge, ownership and custody

<a id="forge-check-required"></a>
<a id="forge-protection-now"></a>
<a id="forge-own-copy"></a>
- **The forge check reads what the forge exposes: it governs the merge button only where the trunk requires it, reads the trunk's protection as it stands now, and runs the pull request's own copy of itself.** Affects every team that merges on GitHub. In a ruleset on the trunk require the check, one approving review and review from Code Owners, require branches to be up to date, disable rebase merging, and fill the CODEOWNERS `@OWNER` slot.
  - A pull request that edits the workflow, the hooks or the check is judged by its own edit. The full set's CODEOWNERS names those paths, and only the forge's Code Owners setting makes that review binding. The solo set stamps none, so there the one approving review reads such an edit. The check's enforcement-path line is the cue.
  - A rebase merge of a branch of several commits lands its earlier feature commits straight on the trunk, and every armed clone's push then refuses that trunk.
  - Protection is read now. A trunk protected after an unreviewed approval landed still verifies that approval, so protect it first. Under `forge` custody a trunk without the review, the required check, up-to-date branches or Code Owners review is refused; under any other custody it is reported. Under `forge` custody use a ruleset, because a workflow cannot read classic branch protection.
  - Scan keys and the push gate are judged under the base's as well, and signatures against the base's signers file where it holds one, so land such a change by itself.
  - Added to a repository alone, the check asks no spec question, and nothing runs at a commit or a push. Require the check and one approving review; it stamps no CODEOWNERS. It judges neither a commit made straight on the trunk nor a grow committed there.
  - The check does not ask the file-by-file question the audit asks of a single-parent close.

<a id="codeowners-bridge"></a>
- **The CODEOWNERS bridge reads a subset of the file's grammar, and a pattern is a claim about paths.** Affects you if the repository has a CODEOWNERS file. Write it as plain patterns with `@login`, `@org/team` or email owners, and let the forge resolve handles.
  - The audit and the forge check refuse a close that declares a file another owner's pattern claims. The last match wins. A section, a negation, a character class, a `?`, an escaped space or an owner in another form refuses a close that declares files (`SLH-CODEOWNERS-UNREADABLE`). A handle or a team is reported locally and resolved at the forge. Where the repository has no such file, as in a solo instance that has not added one, nothing is asked.

<a id="declarations-claim"></a>
<a id="custody-key"></a>
- **A declaration is a claim, not a verified fact: the single-parent close arm is as strong as your `Owns:` lines, and the integrity chain as strong as where your signing key lives.** Affects you if you close by squash or fast-forward, sign approvals, or work beside another person's spec. Declare `Owns:` in every spec, and keep the signing key where the build cannot reach it.
  - The role-path files of a single-parent close (a squash or a fast-forward) are audited one by one against the spec's `Owns:` lines, where the commit carries `.claude/status.json`; without it a compliant close exempts the whole commit. A `--no-ff` close is judged by the spec it closes and not file by file, so a file it brings undeclared passes. A spec that declares nothing closes under an older rule that exempts the whole commit. A chore's declared files carry no approval.
  - An approval binds a spec's exact bytes. With attestation on, the hooks refuse a build commit whose spec drifted since; with it off, the default, the session start reports the active spec's drift and no commit is refused for it. The git hooks read the signers file from the tree under review; the forge check reads the base's, where it holds one.
  - A close that declares a file another spec closed on the trunk since the branch left it is refused (`SLH-OWNS-OVERLAP`). Merge the trunk into the branch and close again. A close by squash or fast-forward is not compared, nor is one made on a stale trunk and then joined by `git pull`. A branch that merged the other spec's branch instead of the trunk is refused too, and merging the trunk clears it.
  - The claim checks at push read only the push and the remote. A claim nobody pushed and a forge merge are outside them, and a branch cut before the upgrade to plugin 2.15.0 is not asked (row C5 of the trunk table). A push that is not atomic can land the spec branch when the remote refuses the trunk (row C2).
  - A file name with a control character is refused at every commit that stages it. Clear one with `git rm`. One brought by `git cherry-pick` outside the role paths is not caught.

<a id="stop-hook"></a>
- **A session killed from outside fires no Stop, and the Stop hook is a nudge, never a lock.** Affects you if you interrupt or kill sessions with spec changes unstaged. Stage the spec and `specs/STATUS.md` before you end a turn.
  - The hook refuses once per turn and then allows the continuation, so a change that cannot be staged costs one refusal and never a hang. By the vendor's reference, a turn a person interrupts fires no Stop.
  - It says nothing where the project's root has no `.git`.

<a id="one-repository"></a>
- **One repository is one instance: no gate reads across repositories, and a change that spans them is governed by each repository's own hooks and by a citation no hook verifies.** Affects you if one change must land in two repositories. Write one spec in each, have each name the other, and review the pair together.
  - Whether the two specs agree is a reviewer's question. A repository nested inside another needs its own instance.

#### Deliberate evasion

<a id="crafted-merges"></a>
<a id="sideways-routes"></a>
<a id="evil-merge-edit"></a>
- **Deliberate evasion: a committer who crafts history to pass the trunk audit can, and the list of known routes is maintained rather than complete.** Affects you if a committer is in your threat model. Put branch protection and required checks on your forge, declare `Owns:` in every spec, and read the audit's report of edits outside a merge's conflicts.
  - **Crafted merges.** Unspecced code merged INTO a spec branch, by a chained or an octopus merge, reaches the trunk behind a compliant close. An octopus onto the trunk is refused (`SLH-OCTOPUS-MERGE`).
  - **Sideways routes to the trunk.** `git cherry-pick`, a merge on a detached HEAD, `git rebase` onto a spec branch, `git reset --hard <spec-branch>` and `git checkout <spec-branch> -- <path>` fire no hook that reads provenance. The audit refuses the feature code each brings, at push. Combined with a squash close whose spec declares no files, they get through.
  - **A merge that edits a file outside its conflicts.** On git 2.38 or later, for a two-parent merge stamped 2.11.0 or later, the audit names up to 20 such files a merge and counts the rest (`SLH-MERGE-EDIT-OUTSIDE-CONFLICT`). It is a report and never a refusal, and an edit inside a file that did conflict reads as its resolution. On git 2.38 to 2.42 the comparison also reads this checkout's own attribute files, so its result can differ.
  - **A frame one commit above the trunk merge, on a first push.** A branch forked before the baseline, with the trunk merged in and one more commit on top, pushed as the trunk to a remote that has none, is not read below that merge. The audit reports how many commits it did not walk (`SLH-BASELINE-UNWALKED`, row F4 of the trunk table). It only reports, because a normal upgrade makes the same history. Read those commits by hand.

### Open limitations (0)

None stands at 2.23.0.

### Upstream conditions (0)

None stands at 2.23.0.
