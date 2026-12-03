#!/usr/bin/env bash
# test/suite/06-trunk-audit.sh: shard 6 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# THE TRUNK AUDIT (1.0.5, advisory)
#
# The hooks decide by parsing a command before it runs; this reads history
# after the fact, which is decidable where the parser never can be. Covered
# in both directions, and the fixtures mirror the shapes real history turned
# out to have: a suffixed spec number (0005b), and a chore merge with no spec
# at all. Both were false positives on the first run against a real repo.
# =============================================================================

audit_fixture() { # audit_fixture <dir> <mode: clean|direct|unclosed>
  local d="$1" mode="$2"
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs"
  git_init "$d"
  sdd_json "$d"
  git -C "$d" add .claude/sdd.json && git -C "$d" commit -qm "stamp"
  # a compliant spec close, with a SUFFIXED number
  git -C "$d" checkout -q -b spec/0005b-thing
  mkdir -p "$d/src"
  printf 'feature\n' > "$d/src/f.js"
  {
    printf '# Spec 0005b\n\nStatus: CLOSED\n\n## Closing report\n\n'
    printf -- '- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n```\n\n- QA Pass 1 report (pasted verbatim):\n\ncriterion 1: PASS\n\n'
    # THE DIAGRAM FIELD, which this fixture omitted. It was "compliant" only
    # against the audit's OLD close-condition subset; the merge hook has always
    # required this line, so a spec without it would be refused at merge time.
    # Round 6 gave the audit the same check, and that is what exposed the gap.
    printf -- '- QA Pass 2 (human): done\n- Architecture diagram: no impact\n'
  } > "$d/specs/0005b-thing.md"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0005b | Thing | CLOSED |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A && git -C "$d" commit -qm "spec 0005b"
  if [[ "$mode" == "unclosed" ]]; then
    printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0005b | Thing | ACTIVE |\n' > "$d/specs/STATUS.md"
    git -C "$d" add -A && git -C "$d" commit -qm "not closed after all"
  fi
  git -C "$d" checkout -q main
  git -C "$d" merge -q --no-ff -m "Merge spec 0005b" spec/0005b-thing
  # A chore merge carrying role-path changes and no spec. It RECORDS ITS
  # COMPLETION, which is what makes it legitimate rather than merely
  # unfalsifiable.
  #
  # This fixture used to omit the archive line and the comment here called it
  # "legitimate, and indistinguishable from an unspecced feature in history".
  # The second half was true and is exactly the finding: F2/F7 of the 2026-08-05
  # leg showed that the audit excused every such merge as "unverifiable" at exit
  # 0, so any route reaching the trunk without firing pre-merge-commit was waved
  # through by the backstop. Part 5b's rule is that a chore records an archive
  # line; a chore merge without one, made after the instance adopted the rules,
  # is a violation now. So the compliant fixture is compliant.
  git -C "$d" checkout -q -b chore/tidy
  printf 'tidy\n' >> "$d/src/f.js"
  printf -- '- CHORE-007: DONE 2026-08-05. tidy the source tree\n' >> "$d/specs/STATUS.md"
  git -C "$d" add -A && git -C "$d" commit -qm "chore work"
  git -C "$d" checkout -q main
  git -C "$d" merge -q --no-ff -m "Merge chore: tidy" chore/tidy
  if [[ "$mode" == "direct" ]]; then
    printf 'snuck in\n' >> "$d/src/f.js"
    git -C "$d" add -A && git -C "$d" commit -qm "hotfix straight onto the trunk"
  fi
  # F1 of the 2.2.0 leg: the same direct-commit violation as "direct" above,
  # differing ONLY in the filename. Each of these four names is emitted QUOTED by
  # git's --name-only, which is what made the role test blind to it. The ASCII
  # sibling is `plainrole` and runs first as the control, so a green row here is
  # evidence about the NAME and not about the fixture builder.
  case "$mode" in
    plainrole)  TA_NAME='plain.js' ;;
    utf8role)   TA_NAME="$(printf 'caf\303\251.js')" ;;
    bslashrole) TA_NAME='ba\ck.js' ;;
    quoterole)  TA_NAME='qu"ote.js' ;;
    tabrole)    TA_NAME="$(printf 'ta\tb.js')" ;;
    *)          TA_NAME='' ;;
  esac
  if [[ -n "$TA_NAME" ]]; then
    printf 'const b=2\n' > "$d/src/$TA_NAME"
    git -C "$d" add -A && git -C "$d" commit -qm "direct role-path commit"
    # The fixture ASSERTS ITS OWN SHAPE before the audit reads it. A path git
    # refused to stage would leave a commit that touches nothing, and every case
    # below would then pass by testing an empty diff, which is the vacuous
    # comparison this suite exists to refuse.
    if [[ -z "$(git -C "$d" diff --name-only HEAD~1 HEAD 2>/dev/null)" ]]; then
      printf 'FIXTURE BROKEN: audit_fixture %s staged no path\n' "$mode" >&2
    fi
  fi
  # B6, all three shapes. Each rides on the fixture above, which has left spec
  # 0005b CLOSED on the trunk: that already-closed spec is the laundering
  # vehicle in two of the three.
  if [[ "$mode" == "prose" ]]; then
    # A Closing report whose QA block carries NO pasted verdict, only prose
    # that happens to contain the word PASS. The close gate rejects this; its
    # backstop accepted it, which is the half of B6 that makes an audit worse
    # than useless: it reports clean on the exact text the gate refuses.
    git -C "$d" checkout -q -b spec/0006-prose
    printf 'more\n' >> "$d/src/f.js"
    {
      printf '# Spec 0006\n\nStatus: CLOSED\n\n## Closing report\n\n'
      printf -- '- QA Pass 1 report (pasted verbatim):\n\n'
      printf 'the browser tests PASS on my machine but mobile was never run\n\n'
      printf -- '- QA Pass 2 (human): done\n'
    } > "$d/specs/0006-prose.md"
    printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0005b | Thing | CLOSED |\n| 0006 | Prose | CLOSED |\n' > "$d/specs/STATUS.md"
    git -C "$d" add -A && git -C "$d" commit -qm "spec 0006"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge spec 0006" spec/0006-prose
  fi
  if [[ "$mode" == "fencedclose" ]]; then
    # The audit's half of adversarial review F9. close-gate.sh strips fenced spans
    # before its close checks; this script never did, so a spec whose entire
    # Closing report is a quoted example was reported clean by the backstop that
    # README:176 sells as reading "what ended up in your history".
    git -C "$d" checkout -q -b spec/0008-fenced
    printf 'fenced\n' >> "$d/src/f.js"
    cat > "$d/specs/0008-fenced.md" <<'AUDITFENCED'
# Spec 0008

Status: CLOSED

I will fill this in later; here is the shape:

```markdown
## Closing report

- QA Pass 1 report (pasted verbatim):

criterion 1: PASS

- QA Pass 2 (human): done

- Architecture diagram: no impact
```
AUDITFENCED
    printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0005b | Thing | CLOSED |\n| 0008 | Fenced | CLOSED |\n' > "$d/specs/STATUS.md"
    git -C "$d" add -A && git -C "$d" commit -qm "spec 0008"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge spec 0008" spec/0008-fenced
  fi
  if [[ "$mode" == "secondspec" ]]; then
    # A branch touching TWO spec files: the already-CLOSED 0005b (which sorts
    # first, so `head -n1` picked it) and a genuinely non-compliant 0007. The
    # audit validated the compliant one and never looked at the other.
    git -C "$d" checkout -q -b spec/0007-second
    printf 'second\n' >> "$d/src/f.js"
    printf '\nA one-line amendment.\n' >> "$d/specs/0005b-thing.md"
    printf '# Spec 0007\n\nStatus: ACTIVE\n\nNo closing report at all.\n' > "$d/specs/0007-second.md"
    git -C "$d" add -A && git -C "$d" commit -qm "spec 0007 plus an edit to 0005b"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge spec 0007" spec/0007-second
  fi
  if [[ "$mode" == "tablecell" ]]; then
    # Item 35's positive direction on the BACKSTOP side. A compliant close whose
    # QA verdicts are table cells, which is the commonest real shape and which
    # the pre-widening rule refused. If the gate widens and the audit does not,
    # the audit starts reporting violations against merges the gate permits,
    # which is F8's disagreement running the other way.
    git -C "$d" checkout -q -b spec/0008-table
    printf 'table\n' >> "$d/src/f.js"
    {
      printf '# Spec 0008\n\nStatus: CLOSED\n\n## Closing report\n\n'
      printf -- '- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n2: PARTIAL\n```\n\n'
      printf -- '- QA Pass 1 report (pasted verbatim):\n\n'
      printf '| # | Criterion | Verdict | Evidence |\n'
      printf '|---|-----------|---------|----------|\n'
      printf '| 1 | the thing works | PASS | bats 76-80 ok |\n'
      printf '| 2 | the other thing | PARTIAL | no hardware here |\n\n'
      printf -- '- QA Pass 2 (human): done\n- Architecture diagram: no impact\n'
    } > "$d/specs/0008-table.md"
    printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0005b | Thing | CLOSED |\n| 0008 | Table | CLOSED |\n' > "$d/specs/STATUS.md"
    git -C "$d" add -A && git -C "$d" commit -qm "spec 0008"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge spec 0008" spec/0008-table
  fi
  if [[ "$mode" == "launder" ]]; then
    # Role-path code merged under a spec that was ALREADY CLOSED on the trunk
    # before this merge. Every spec the branch touches is compliant, so
    # dispositioning all of them is not enough on its own: the question is
    # whether this merge CLOSED anything, and it did not.
    git -C "$d" checkout -q -b spec/0005b-again
    printf 'laundered\n' >> "$d/src/f.js"
    printf '\nA one-line amendment.\n' >> "$d/specs/0005b-thing.md"
    git -C "$d" add -A && git -C "$d" commit -qm "amend 0005b and slip code in"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge spec 0005b again" spec/0005b-again
  fi
}
# THE DECLARED BASELINE (spec 0157, 0156 section 1). An instance whose
# .claude/sdd.json was committed long before its .githooks/ arrived: every merge
# between the two was made when no pre-merge-commit existed to write the
# completion the audit asks for, so the default baseline refuses the push
# forever and the sentence it prints ("made after this instance adopted the
# rules") is false about every one of them. Measured on the owner's own instance
# at 33 violations before the fix and 0 at the hook boundary.
baseline_fixture() { # baseline_fixture <dir> <mode: bare|after-clean|after-dirty>
  local d="$1" mode="${2:-bare}" i
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs"
  git_init "$d"
  sdd_json "$d"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "stamp"
  # three merges of role-path work with no completion, the pre-rule era
  for i in 1 2 3; do
    git -C "$d" checkout -q -b "work/$i"
    printf 'feature %s\n' "$i" >> "$d/src/f.js"
    git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "work $i"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge work/$i" "work/$i"
  done
  # the boundary arrives: this commit is what the refresh records as the baseline
  mkdir -p "$d/.githooks"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$d/.githooks/pre-push"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$d/.githooks/setlist-hook-lib.sh"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "deliver the git-hooks boundary"
  case "$mode" in
    after-clean|after-dirty)
      git -C "$d" checkout -q -b chore/after
      printf 'tidy\n' >> "$d/src/f.js"
      [[ "$mode" == "after-clean" ]] \
        && printf -- '- CHORE-001: DONE 2026-09-22. tidy after the boundary\n' >> "$d/specs/STATUS.md"
      git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "chore work after the boundary"
      git -C "$d" checkout -q main
      git -C "$d" merge -q --no-ff -m "Merge chore/after" chore/after
      ;;
  esac
}

# The key as a person or the refresh writes it: one value in .claude/sdd.json,
# never a ref, never a position (the `trunk` key's own rule, one file over).
baseline_id() { # baseline_id <dir> <value>
  local d="$1" v="$2"
  jq --arg b "$v" '.audit = ((.audit // {}) + {baseline: $b})' "$d/.claude/sdd.json" > "$d/.claude/sdd.json.new"
  mv "$d/.claude/sdd.json.new" "$d/.claude/sdd.json"
}
baseline_hook_commit() { # baseline_hook_commit <dir> -> the commit that ADDED .githooks/pre-push
  git -C "$1" log --root --diff-filter=A --format=%H -- .githooks/pre-push | tail -n1
}

# >>> SHARD-BEGIN trunk-audit cost=25
if shard_region trunk-audit; then

# A PARENTLESS commit offered as the new trunk (F2 of the 2026-08-11 leg).
#
# The attack is `git checkout --orphan`, commit role-path code, then
# `git push --force <orphan>:refs/heads/main`. pre-push audits the oid that
# WOULD become the remote trunk with --until, which is why this fixture leaves
# the real trunk alone and returns the orphan's name: that is the shape the
# hook actually evaluates.
#
# The old walk asked `[[ -n "$P1" ]] && touches_role "$P1" "$C"`, so a commit
# with no first parent failed the guard and fell to the CLEAN arm having had
# its content read by nothing, and the whole trunk could be replaced at
# "0 violations", exit 0.
audit_orphan_fixture() { # audit_orphan_fixture <dir> <mode: code|docs>
  local d="$1" mode="$2"
  audit_fixture "$d" clean
  git -C "$d" checkout -q --orphan wholesale
  git -C "$d" rm -rq --cached . >/dev/null 2>&1
  ( cd "$d" && rm -rf src specs .claude seed.txt )
  if [[ "$mode" == "code" ]]; then
    mkdir -p "$d/src"
    printf 'unreviewed feature\n' > "$d/src/evil.js"
  else
    mkdir -p "$d/docs"
    printf 'just docs\n' > "$d/docs/notes.md"
  fi
  git -C "$d" add -A >/dev/null 2>&1
  git -C "$d" commit -qm "wholesale replacement" >/dev/null 2>&1
  git -C "$d" checkout -q -f main >/dev/null 2>&1
}

# THE OTHER DIRECTION, and the one a careless fix breaks: every repository's
# ROOT commit is parentless and entirely legitimate. Here the root carries
# feature code AND the stamp, so it is both parentless and role-touching, which
# is exactly the shape the orphan attack has. What separates them is identity,
# not shape: the root is an ancestor of the rule baseline and the injected
# orphan shares no history with it at all.
audit_rootcode_fixture() { # audit_rootcode_fixture <dir>
  local d="$1"
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs"
  git -C "$d" init -q
  git -C "$d" symbolic-ref HEAD refs/heads/main
  git -C "$d" config user.email "tests@example.invalid"
  git -C "$d" config user.name "Setlist Tests"
  git -C "$d" config commit.gpgsign false
  sdd_json "$d"
  printf 'feature\n' > "$d/src/f.js"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A
  git -C "$d" commit -qm "root commit: feature code and the stamp together"
  git -C "$d" checkout -q -b spec/0005b-thing
  printf 'more\n' >> "$d/src/f.js"
  {
    printf '# Spec 0005b\n\nStatus: CLOSED\n\n## Closing report\n\n'
    printf -- '- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n```\n\n- QA Pass 1 report (pasted verbatim):\n\ncriterion 1: PASS\n\n'
    printf -- '- QA Pass 2 (human): done\n- Architecture diagram: no impact\n'
  } > "$d/specs/0005b-thing.md"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0005b | Thing | CLOSED |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A && git -C "$d" commit -qm "spec 0005b"
  git -C "$d" checkout -q main
  git -C "$d" merge -q --no-ff -m "Merge spec 0005b" spec/0005b-thing
}

AUD="$WORK/audit-clean"; audit_fixture "$AUD" clean
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit a: a compliant trunk reports zero violations" 0 "0 violations"
expect_script "trunk audit b: a suffixed spec number (0005b) is recognised, not flagged" 0 "0 violations"
# A RECORDED chore merge is CLEAN, not merely unverifiable. The old expectation
# here was that it landed in the "unverifiable" bucket, which is the bucket F2/F7
# showed was excusing hook-skipping merges at exit 0. A chore that records its
# completion is distinguishable from an unspecced feature, which is the whole
# point of the archive line; the unrecorded case is asserted as a VIOLATION by
# "audit age a" further down, and the pre-adoption exemption by "audit age b".
expect_script "trunk audit c: a chore merge that records its completion is clean, not a violation" 0 "0 violations"

AUD="$WORK/audit-direct"; audit_fixture "$AUD" direct
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit d: feature code committed straight to the trunk is a violation" 1 \
  "feature code committed directly" "1 violations"

AUD="$WORK/audit-unclosed"; audit_fixture "$AUD" unclosed
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit e: a merge whose spec has no CLOSED row is a violation" 1 "no-CLOSED-row"

# F2, 2026-08-11 leg. Both directions, and the second one is the trap: the fix
# must separate an INJECTED parentless commit from a repository's own ROOT
# commit, which is parentless too and completely ordinary.
AUD="$WORK/audit-orphan-code"; audit_orphan_fixture "$AUD" code
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD" --until wholesale
expect_script "audit orphan a: a parentless commit carrying role code is a violation, not clean" 1 \
  "parentless" "1 violations"

# The false-positive direction of the same fix: it must judge the CONTENT of a
# parentless commit, not refuse the shape outright.
AUD="$WORK/audit-orphan-docs"; audit_orphan_fixture "$AUD" docs
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD" --until wholesale
expect_script "audit orphan b: a parentless commit touching no role path is not flagged" 0 "0 violations"

# THE ROOT-COMMIT CONTROL. Parentless and role-touching, exactly like the
# attack, and it must still audit clean.
AUD="$WORK/audit-rootcode"; audit_rootcode_fixture "$AUD"
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "audit root a: a repository whose ROOT commit carries feature code still audits clean" 0 \
  "0 violations"

# THE TRUNK SPELLING, in the BACKSTOP. The v1.7 gate found the same root cause
# here as in slh_trunk, in a different file, so fixing the library does not touch
# this: trunk-audit.sh audited whatever ref .trunk NAMED, and a remote-tracking
# spelling made it walk the REMOTE's history instead of the local trunk being
# pushed. `rev-parse --verify` does not catch it, because a remote-tracking ref
# resolves perfectly well. The violating merge simply was not in the audited
# range, so the audit reported "1 clean, 0 violations", exit 0, and pre-push
# allowed the push. README:176 sells this script as the layer that "reads what
# ended up in your history and does not care how the command was spelled".
#
# Same bytes, same history, only the SPELLING of the trunk differs from case e.
for ta_tv in refs/remotes/origin/main origin/main refs/heads/main heads/main; do
  AUD="$WORK/audit-spell"; audit_fixture "$AUD" unclosed
  # origin/main deliberately sits BEHIND local main, at the stamp commit, which
  # is the ordinary state of a repo with unpushed work and the state in which the
  # defect reports a clean sheet rather than "nothing was audited".
  git -C "$AUD" update-ref refs/remotes/origin/main \
    "$(git -C "$AUD" log --format=%H --diff-filter=A -- .claude/sdd.json | tail -n1)" 2>/dev/null || true
  ta_tmp="$(jq --arg t "$ta_tv" '.trunk = $t' "$AUD/.claude/sdd.json")" && printf '%s\n' "$ta_tmp" > "$AUD/.claude/sdd.json"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
  expect_script "trunk audit f: trunk spelled [$ta_tv] still audits the LOCAL trunk" 1 "no-CLOSED-row"
done

# And the refusal direction, in the two shapes it actually comes in. They take
# DIFFERENT paths through the script and the first draft of this block tested the
# wrong one twice: a value that does not resolve at all is caught by the older
# rev-parse check and never reaches the reduction, so asserting it proves nothing
# about the reduction.
#
# g1: resolves, but names no local branch and tracks none. A TAG is the honest
# case here, and it is the only one that reaches the new show-ref refusal.
AUD="$WORK/audit-tagtrunk"; audit_fixture "$AUD" unclosed
git -C "$AUD" tag audit-tag-trunk main 2>/dev/null || true
ta_tmp="$(jq '.trunk = "audit-tag-trunk"' "$AUD/.claude/sdd.json")" && printf '%s\n' "$ta_tmp" > "$AUD/.claude/sdd.json"
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit g1: a trunk that RESOLVES but is not a local branch is refused" 2 "not a local branch"

# g2: does not resolve at all. Older path, asserted so it stays refused.
AUD="$WORK/audit-nobranch"; audit_fixture "$AUD" unclosed
ta_tmp="$(jq '.trunk = "no-such-branch"' "$AUD/.claude/sdd.json")" && printf '%s\n' "$ta_tmp" > "$AUD/.claude/sdd.json"
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit g2: a trunk that does not resolve at all is refused" 2 "does not resolve"

# B6 (leg 5, F15/F29). The backstop was satisfied by ordinary prose and read
# only the FIRST spec file a branch touched. Both halves are fixed here, ahead
# of item 28 Stage B promoting this script to Part 6 enforcement: promoting a
# backstop that prose satisfies converts an honest "opt-in" into a false
# "enforced", which is worse than the opt-in it replaces.
AUD="$WORK/audit-prose"; audit_fixture "$AUD" prose
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit B6a: a QA block of prose containing the word PASS is not a verdict" 1 "no-qa-verdict"

# A FRESHLY STAMPED INSTANCE MUST BE PUSHABLE (v1.7 gate session 4, leg F2).
#
# It was not. The audit exits 2 on "nothing was audited", which pre-push correctly
# reports as a refusal, so the stamp handed the user a repository configured to
# reject every push before they had written anything. "Nothing to audit" is not an
# error when the baseline IS the trunk tip: it is a clean trunk with no work on it
# yet. It stays an error when the range is malformed, because an audit that walks
# the wrong range and reports clean is the fail-open this script exists to avoid.
AUD="$WORK/audit-fresh"; rm -rf "$AUD"; mkdir -p "$AUD"; git_init "$AUD"; sdd_json "$AUD"
git -C "$AUD" add .claude/sdd.json >/dev/null 2>&1
git -C "$AUD" commit -qm "stamp" >/dev/null 2>&1
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit h1: a freshly stamped instance with no work yet is CLEAN" 0 "audited 0"

# The other direction, so h1 cannot be satisfied by simply making the script
# permissive. Once "nothing to audit" becomes a clean answer, an UNRESOLVABLE
# baseline must not quietly borrow it: that would turn a typo into a clean sheet,
# which is the exact fail-open this script exists to avoid. The first draft of
# this case used an orphan commit as --since, which does NOT produce an empty
# range (it lists the whole trunk), so it tested nothing about the empty path.
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD" --since no-such-baseline-ref
expect_script "trunk audit h2: an UNRESOLVABLE --since is an error, not a clean sheet" 2 "does not resolve"

AUD="$WORK/audit-fenced"; audit_fixture "$AUD" fencedclose
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit F9: a Closing report that exists only inside a fence is a violation" 1 "spec 0008"

AUD="$WORK/audit-secondspec"; audit_fixture "$AUD" secondspec
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit B6b: EVERY spec a branch touches is dispositioned, not just the first" 1 "spec 0007"

# Item 35 on the backstop: a table-cell verdict is a verdict here too. Paired
# with B6a above, which keeps prose refused, these two are the lockstep's two
# directions expressed against the audit rather than against the gate.
AUD="$WORK/audit-tablecell"; audit_fixture "$AUD" tablecell
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit item 35: a table-cell QA verdict is accepted, not reported as no-qa-verdict" 0 "0 violations"

# --- THE DECLARED BASELINE (spec 0157) ---------------------------------------
#
# Every case below reads .audit.baseline out of the fixture's own sdd.json, the
# file the audit already takes its whole frame from. The key is read by BOTH
# baseline readers (the walk start and the pre-rule exemption) and by neither
# when --since is on the command line, which is what keeps the forge check,
# whose only caller passes --since, byte-for-byte unaffected.

# (a) THE DEFECT, and the fix, on one fixture.
BLD="$WORK/audit-baseline-default"; baseline_fixture "$BLD" bare
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLD"
expect_script "0157 baseline a1: with NO key the default still refuses the pre-boundary merges, unchanged" 1 \
  "3 violations" "made after this instance adopted the rules"
case "$SCRIPT_OUT" in
  *"(default)"*) ok "0157 baseline a2: the report header says the frame is the DEFAULT one" ;;
  *) bad "0157 baseline a2: the report header says the frame is the DEFAULT one" "no (default) in the since: line: ${SCRIPT_OUT:-<empty>}" ;;
esac

BL_HOOK="$(baseline_hook_commit "$BLD")"
baseline_id "$BLD" "$BL_HOOK"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLD"
expect_script "0157 baseline a3: with the key at the hook boundary the same instance reads CLEAN" 0 \
  "0 violations" "(declared)"
case "$SCRIPT_OUT" in
  *"Merge work/"*) bad "0157 baseline a4: nothing before the declared baseline is walked" "a pre-baseline merge was reported: ${SCRIPT_OUT:-<empty>}" ;;
  *) ok "0157 baseline a4: nothing before the declared baseline is walked, so the false sentence cannot be printed about it" ;;
esac

# (a) BOTH READERS ON ONE VALUE. A merge made AFTER the declared baseline gets
# no pre-rule exemption: if the exemption's baseline were later than the walk
# start, this merge would be excused and the report would read clean.
BLA="$WORK/audit-baseline-after-dirty"; baseline_fixture "$BLA" after-dirty
baseline_id "$BLA" "$(baseline_hook_commit "$BLA")"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLA"
expect_script "0157 baseline a5: a merge with no completion made AFTER the declared baseline is still a violation" 1 \
  "1 violation" "Merge chore/after"
BLC="$WORK/audit-baseline-after-clean"; baseline_fixture "$BLC" after-clean
baseline_id "$BLC" "$(baseline_hook_commit "$BLC")"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLC"
expect_script "0157 baseline a6: a merge that RECORDS its completion after the baseline is clean" 0 "0 violations"

# (b) THE THREE REFUSALS, each drawn by its input: exit 2, the code in the
# message, and nothing walked. A baseline that cannot be used is never a clean
# sheet, the same rule --since has carried since the empty range became clean.
baseline_refused() { # baseline_refused <name> <dir> <code>
  local name="$1" d="$2" code="$3"
  if [[ "$SCRIPT_RC" -ne 2 ]]; then
    bad "$name" "expected rc 2, got $SCRIPT_RC: ${SCRIPT_OUT:-<empty>}"; return
  fi
  case "$SCRIPT_OUT" in *"$code"*) ;; *) bad "$name" "no $code in: ${SCRIPT_OUT:-<empty>}"; return ;; esac
  # Nothing walked: the refusal happens before the report header, so neither the
  # header's trunk line nor a walk tally nor a finding can be in the output.
  case "$SCRIPT_OUT" in
    *"commits on"*|*"VIOLATION"*|*"  trunk: "*) bad "$name" "something was walked before the refusal: ${SCRIPT_OUT:-<empty>}"; return ;;
  esac
  case "$SCRIPT_OUT" in
    *SETLIST_SKIP*) bad "$name" "the refusal offers a bypass: ${SCRIPT_OUT:-<empty>}"; return ;;
  esac
  ok "$name"
}
BLR="$WORK/audit-baseline-refusals"; baseline_fixture "$BLR" bare
BLR_HOOK="$(baseline_hook_commit "$BLR")"
baseline_id "$BLR" "main"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
baseline_refused "0157 baseline b1: a REF name as the baseline is refused by name" "$BLR" "[SLH-BASELINE-MALFORMED]"
baseline_id "$BLR" "${BLR_HOOK:0:12}"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
baseline_refused "0157 baseline b2: an ABBREVIATED commit id is refused, because the key is an identity" "$BLR" "[SLH-BASELINE-MALFORMED]"
baseline_id "$BLR" "$(printf '%s' "$BLR_HOOK" | tr 'a-f' 'A-F')"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
baseline_refused "0157 baseline b3: an uppercase-hex spelling is refused rather than silently accepted" "$BLR" "[SLH-BASELINE-MALFORMED]"
baseline_id "$BLR" "0000000000000000000000000000000000000000"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
baseline_refused "0157 baseline b4: a well-formed id that names no commit here is refused" "$BLR" "[SLH-BASELINE-UNRESOLVED]"
git -C "$BLR" checkout -q -b sideways
printf 'elsewhere\n' >> "$BLR/src/f.js"
git -C "$BLR" add -A >/dev/null 2>&1 && git -C "$BLR" commit -qm "a commit on another branch"
BLR_SIDE="$(git -C "$BLR" rev-parse HEAD)"
git -C "$BLR" checkout -q main
baseline_id "$BLR" "$BLR_SIDE"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
baseline_refused "0157 baseline b5: a baseline that is not an ancestor of the audited tip is refused, not walked from" "$BLR" "[SLH-BASELINE-NOT-ANCESTOR]"
baseline_id "$BLR" "$(git -C "$BLR" rev-parse main)"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
expect_script "0157 baseline b6: a baseline equal to the tip is an EMPTY walk and reports clean, a declaration and not a refusal" 0 "audited 0"
jq '.audit = "yes"' "$BLR/.claude/sdd.json" > "$BLR/.claude/sdd.json.new" && mv "$BLR/.claude/sdd.json.new" "$BLR/.claude/sdd.json"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLR"
baseline_refused "0157 baseline b7: an \"audit\" value that is not an object is refused rather than read as absent" "$BLR" "[SLH-BASELINE-MALFORMED]"

# (c) --SINCE ON THE COMMAND LINE WINS, and the key is not read at all: this is
# what makes scripts/forge-check.sh, whose every call passes --since, unaffected
# by the key, and what stops a pull request that moves the key in its own
# checkout moving the forge's exemption with it.
BLS="$WORK/audit-baseline-since"; baseline_fixture "$BLS" bare
BLS_HOOK="$(baseline_hook_commit "$BLS")"
baseline_id "$BLS" "main"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLS" --since "$BLS_HOOK"
expect_script "0157 baseline c1: --since overrides a present key, malformed or not, and the key is never read" 0 "0 violations"
case "$SCRIPT_OUT" in
  *SLH-BASELINE*|*"(declared)"*|*"(default)"*)
    bad "0157 baseline c2: under --since the header keeps today's bytes and no key is read" "the run mentioned the key: ${SCRIPT_OUT:-<empty>}" ;;
  *) ok "0157 baseline c2: under --since the header keeps today's bytes and no key is read" ;;
esac
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLS" --since="$BLS_HOOK"
expect_script "0157 baseline c3: the --since=<ref> spelling overrides the key too" 0 "0 violations"

# (d) THE ORPHAN, with a key: the force-pushed orphan tip does not descend from
# the declared baseline, so the audit refuses to run rather than walking a tip
# under a frame nobody declared. Still refused at push, by the fail-CLOSED arm.
BLO="$WORK/audit-baseline-orphan"; audit_orphan_fixture "$BLO" code
baseline_id "$BLO" "$(git -C "$BLO" log --root --diff-filter=A --format=%H -- .claude/sdd.json | tail -n1)"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLO" --until wholesale
baseline_refused "0157 baseline d1: an orphan tip audited under a declared baseline is refused, never reported clean" "$BLO" "[SLH-BASELINE-NOT-ANCESTOR]"


# (e) THE CHECKERS SAY THE SAME THING AS THE MECHANISM. /setlist:validate is
# prose a session executes, so what the suite can hold is that the step names
# both directions of the key and stays REPORT-ONLY, and that the upgrade skill
# tells an instance with pre-boundary history what changed for it. A checker
# that knows only the present direction leaves the refused instance, which is
# the one the key exists for, with nothing said about it.
# Step 18's full text lives in the skill's references file since spec 0204 (C-83, the
# compaction budget); SKILL.md keeps its number, title and pointer.
BL_VS="$ROOT/skills/validate/references/checks.md"
if grep -q 'audit.baseline' "$BL_VS" \
   && awk '/^18\./{f=1} /^19\./{f=0} f' "$BL_VS" | grep -q 'audit.baseline'; then
  ok "0157 validate e1: step 18 carries the baseline part, beside the three that were already there"
else
  bad "0157 validate e1: step 18 carries the baseline part, beside the three that were already there" \
      "the git-hook boundary step says nothing about audit.baseline, so the health check cannot see the instance the key exists for"
fi
BL_S18="$(awk '/^18\./{f=1} /^19\./{f=0} f' "$BL_VS")"
# The accepted values moved with the writer (spec 0164, fix round 2, F12): the
# refresh writes the commit that added .githooks/pre-push, or the trunk tip when
# it is delivering the boundary now. Spec 0167 moved the predicate: the key must
# be an ANCESTOR of the trunk, framed at the first first-parent commit that
# contains it, and step 18 reaches that answer through the refresh's report
# mode rather than re-deriving it (e5 below). Step 18 names what the refresh can
# write, not a third value.
if printf '%s' "$BL_S18" | grep -q 'an ancestor of the recorded trunk' \
   && printf '%s' "$BL_S18" | grep -q 'tip' \
   && printf '%s' "$BL_S18" | grep -qi 'absent' \
   && printf '%s' "$BL_S18" | grep -q 'FINDING'; then
  ok "0157 validate e2: both directions are named, the accepted values and the absent-key finding"
else
  bad "0157 validate e2: both directions are named, the accepted values and the absent-key finding" \
      "one direction is missing from step 18, so half the instances it is for read as clean"
fi
if printf '%s' "$BL_S18" | grep -qi 'report-only\|REPORT-ONLY\|leave it alone'; then
  ok "0157 validate e3: the baseline part reports and fixes nothing, like the rest of the step"
else
  bad "0157 validate e3: the baseline part reports and fixes nothing, like the rest of the step" \
      "nothing in the step says the check is report-only, and a health check that edits sdd.json is not one"
fi
# e5 (spec 0167, ruling E-b): step 18 asks through the ONE function by running
# the refresh in report mode, and says so; a step that re-derived the answer in
# prose is how its accepted values went stale in 0164 and again here.
if printf '%s' "$BL_S18" | grep -q 'refresh-instance.sh' \
   && printf '%s' "$BL_S18" | grep -q 'slh_baseline_frame' \
   && printf '%s' "$BL_S18" | grep -q 'REPORT'; then
  ok "0167 validate e5: step 18 reads the baseline through the refresh's report mode, the audit's own function"
else
  bad "0167 validate e5: step 18 reads the baseline through the refresh's report mode, the audit's own function" \
      "step 18 does not route the question through refresh-instance.sh and slh_baseline_frame"
fi
if grep -rq 'audit.baseline' "$ROOT/skills/upgrade/"; then   # SKILL.md or its references/ (spec 0204)
  ok "0157 upgrade e4: the upgrade skill tells an instance with pre-boundary history what the migration commit records"
else
  bad "0157 upgrade e4: the upgrade skill tells an instance with pre-boundary history what the migration commit records" \
      "Part 8c's delta says nothing about the baseline, so the operator meets it only as a changed file"
fi


# --- THE BASELINE FRAME, COMPUTED (spec 0167, the 2.11.0 intake design 1) -----
#
# The 2.10.0 second leg's F1, F3, F4, F5 and F9 were ONE defect: the audit
# required audit.baseline on the trunk's first-parent line, the refresh wrote
# the commit that ADDED .githooks/pre-push, which sits on a side branch
# whenever the hooks arrived through a merge (the upgrade skill's chore branch
# under merge.ff=false makes that the ordinary shape), and the refresh's probe
# asked plain ancestry. Every push after such an upgrade was refused by name
# while the refresh reported the key healthy. Now the frame is COMPUTED: any
# ancestor of the tip is a valid declaration, and the walk starts at the OLDEST
# first-parent commit that contains it. The three readers (the audit, the
# refresh's probe, and validate step 18 through the refresh's report mode) take
# their verdict from one function, slh_baseline_frame, and the key corpus below
# compares them by bytes.
frame_fixture() { # frame_fixture <dir> : the hooks arrive on a MERGED chore branch
  local d="$1" i
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs"
  git_init "$d"; sdd_json "$d"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "stamp"
  for i in 1 2; do
    git -C "$d" checkout -q -b "work/$i"
    printf 'feature %s\n' "$i" >> "$d/src/f.js"
    git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "work $i"
    git -C "$d" checkout -q main
    git -C "$d" merge -q --no-ff -m "Merge work/$i" "work/$i"
  done
  # the boundary arrives on a chore branch while the trunk moves on
  git -C "$d" checkout -q -b chore/hooks
  mkdir -p "$d/.githooks"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$d/.githooks/pre-push"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$d/.githooks/setlist-hook-lib.sh"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "deliver the git-hooks boundary"
  printf 'hooks readme\n' > "$d/.githooks/README"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "hooks readme"
  git -C "$d" checkout -q main
  printf 'notes\n' > "$d/NOTES.md"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "trunk moves meanwhile"
  git -C "$d" merge -q --no-ff -m "Merge chore/hooks" chore/hooks
  # a later trunk commit, so the tip is never the frame (E-a's guard)
  printf 'more notes\n' >> "$d/NOTES.md"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "later trunk commit"
  # a side branch never merged, and a commit sharing no history at all
  git -C "$d" checkout -q -b side/never "Merge chore/hooks^1" 2>/dev/null || git -C "$d" checkout -q -b side/never HEAD~2
  printf 'never\n' > "$d/NEVER.md"
  git -C "$d" add -A >/dev/null 2>&1 && git -C "$d" commit -qm "side commit never merged"
  git -C "$d" checkout -q main
}
frame_merge_of() { git -C "$1" log --first-parent --format=%H --grep='^Merge chore/hooks$' main | head -n1; }
frame_side_of() { git -C "$1" rev-parse side/never; }
frame_orphan_of() { # a commit that shares no history with the trunk
  git -C "$1" commit-tree "$(git -C "$1" mktree </dev/null)" -m orphan
}
frame_value() { # frame_value <dir> <json-value>
  local t; t="$(jq --argjson v "$2" '.audit = {baseline: $v}' "$1/.claude/sdd.json")" && printf '%s\n' "$t" > "$1/.claude/sdd.json"
}
frame_absent() { local t; t="$(jq 'del(.audit)' "$1/.claude/sdd.json")" && printf '%s\n' "$t" > "$1/.claude/sdd.json"; }

# The three readers, each normalised to one line: `absent`, `frame <short-id>`,
# or `refuse <CODE>`. A reader that cannot produce one of the three prints
# `unreadable`, which never equals a verdict, so a missing reader is red.
frame_norm_audit() { # the audit, run as pre-push runs it; its header names the frame
  local d="$1" out rc code sh
  out="$(audit_direct "$d" 2>&1)"; rc=$?
  if [[ "$rc" -eq 2 ]]; then
    code="$(printf '%s\n' "$out" | grep -oE 'SLH-BASELINE-[A-Z-]+' | head -n1)"
    [[ -n "$code" ]] && { printf 'refuse %s\n' "$code"; return; }
    printf 'unreadable\n'; return
  fi
  case "$out" in *"(default)"*) printf 'absent\n'; return ;; esac
  sh="$(printf '%s\n' "$out" | sed -n 's/^  since: \([0-9a-f][0-9a-f]*\) .*/\1/p' | head -n1)"
  [[ -n "$sh" ]] && printf 'frame %s\n' "$sh" || printf 'unreadable\n'
}
frame_norm_refresh() { # the refresh in REPORT mode, which is validate step 18's route
  local d="$1" line code id
  line="$(bash "$SCRIPTS/refresh-instance.sh" "$d" 2>&1 | grep 'audit.baseline (the trunk audit' | head -n1)"
  code="$(printf '%s' "$line" | grep -oE 'SLH-BASELINE-[A-Z-]+' | head -n1)"
  if [[ -n "$code" ]]; then printf 'refuse %s\n' "$code"; return; fi
  case "$line" in *"would be recorded"*) printf 'absent\n'; return ;; esac
  id="$(printf '%s' "$line" | sed -n 's/.*the audit walks from \([0-9a-f]\{40\}\).*/\1/p')"
  [[ -n "$id" ]] && printf 'frame %s\n' "$(git -C "$d" rev-parse --short "$id")" || printf 'unreadable\n'
}
frame_norm_fn() { # frame_norm_fn <script> <dir> : the function as it stands in that file, called directly
  local f="$1" d="$2" body v
  body="$(awk '/^# --- THE BASELINE FRAME \(spec 0167\)/{p=1} p{print} /^# --- END THE BASELINE FRAME/{p=0}' "$f")"
  [[ -n "$body" ]] || { printf 'unreadable\n'; return; }
  printf '%s\n' "$body" > "$WORK/frame-norm-fn.sh"   # sourced from a file, never run as a string (spec 0193)
  v="$( . "$WORK/frame-norm-fn.sh"; slh_baseline_frame "$d" "$d/.claude/sdd.json" main 2>/dev/null )"
  case "$v" in
    absent) printf 'absent\n' ;;
    "refuse "*) printf 'refuse %s\n' "$(printf '%s' "$v" | awk '{print $2}')" ;;
    "frame "*) printf 'frame %s\n' "$(git -C "$d" rev-parse --short "$(printf '%s' "$v" | awk '{print $2}')")" ;;
    *) printf 'unreadable\n' ;;
  esac
}

FRD="$WORK/audit-frame-merged"; frame_fixture "$FRD"
FR_ADDED="$(baseline_hook_commit "$FRD")"
FR_MERGE="$(frame_merge_of "$FRD")"
FR_MERGE_S="$(git -C "$FRD" rev-parse --short "$FR_MERGE")"

# (a) F1: the refresh's own choice on the merged-branch shape. Red on the
# folded bytes: [SLH-BASELINE-NOT-ANCESTOR] at exit 2, every push refused.
baseline_id "$FRD" "$FR_ADDED"
run_script bash "$SCRIPTS/trunk-audit.sh" "$FRD"
expect_script "0167 frame a1: the commit that added .githooks/pre-push on a MERGED branch is a valid baseline, framed at the merge" 0 \
  "0 violations" "since: $FR_MERGE_S" "declared $(git -C "$FRD" rev-parse --short "$FR_ADDED")"
case "$SCRIPT_OUT" in
  *"Merge work/"*) bad "0167 frame a2: nothing before the computed frame is walked" "a pre-frame merge was reported: ${SCRIPT_OUT:-<empty>}" ;;
  *) ok "0167 frame a2: nothing before the computed frame is walked" ;;
esac

# (a) BOTH READERS ON ONE VALUE, after the frame: a merge with no completion
# made after the hooks' merge is still a violation, so the pre-rule exemption
# begins at the frame and not later.
git -C "$FRD" checkout -q -b chore/later
printf 'later\n' >> "$FRD/src/f.js"
git -C "$FRD" add -A >/dev/null 2>&1 && git -C "$FRD" commit -qm "chore work after the frame"
git -C "$FRD" checkout -q main
git -C "$FRD" merge -q --no-ff -m "Merge chore/later" chore/later
run_script bash "$SCRIPTS/trunk-audit.sh" "$FRD"
expect_script "0167 frame a3: a merge with no completion after the computed frame is still a violation" 1 \
  "1 violation" "Merge chore/later"
git -C "$FRD" reset -q --hard HEAD~1

# (b) F9: a HAND-EDITED ancestor, both ways. A later commit on the merged
# chore branch is usable and framed at the same merge by BOTH readers; a
# commit on a branch never merged is refused by BOTH, with the same code.
# Red on the folded bytes: the refresh read "already recorded ..., left as
# declared" for the first while the audit refused it.
baseline_id "$FRD" "$(git -C "$FRD" rev-parse chore/hooks)"
FR_A="$(frame_norm_audit "$FRD")"; FR_R="$(frame_norm_refresh "$FRD")"
if [[ "$FR_A" == "frame $FR_MERGE_S" && "$FR_R" == "$FR_A" ]]; then
  ok "0167 frame b1: a hand-edited ancestor off the first-parent line: the refresh and the audit both frame it at the merge"
else
  bad "0167 frame b1: a hand-edited ancestor off the first-parent line: the refresh and the audit both frame it at the merge" \
      "audit '$FR_A', refresh '$FR_R', wanted 'frame $FR_MERGE_S' from both"
fi
baseline_id "$FRD" "$(frame_side_of "$FRD")"
FR_A="$(frame_norm_audit "$FRD")"; FR_R="$(frame_norm_refresh "$FRD")"
if [[ "$FR_A" == "refuse SLH-BASELINE-NOT-ANCESTOR" && "$FR_R" == "$FR_A" ]]; then
  ok "0167 frame b2: a hand-edited commit that is no ancestor: the refresh names the audit's own refusal"
else
  bad "0167 frame b2: a hand-edited commit that is no ancestor: the refresh names the audit's own refusal" \
      "audit '$FR_A', refresh '$FR_R', wanted 'refuse SLH-BASELINE-NOT-ANCESTOR' from both"
fi

# (c) F5: ONE FUNCTION. The refresh's probe asked `merge-base --is-ancestor`
# where the audit asked first-parent membership; now both files carry one
# definition, byte for byte, and the old probe is gone.
FR_FL="$(awk '/^# --- THE BASELINE FRAME \(spec 0167\)/{p=1} p{print} /^# --- END THE BASELINE FRAME/{p=0}' "$ROOT/templates/git-hooks/setlist-hook-lib.sh")"
# shellcheck disable=SC2016  # the dollar signs are the literal text searched for
if [[ -n "$FR_FL" ]] && printf '%s' "$FR_FL" | grep -q '^slh_baseline_frame() {' \
   && ! grep -q '^slh_baseline_frame() {' "$SCRIPTS/trunk-audit.sh" "$SCRIPTS/refresh-instance.sh" \
   && grep -qF '. "$GITHOOKS_SRC/$GIT_HOOK_LIB" || exit 1' "$SCRIPTS/refresh-instance.sh"; then
  ok "0167 frame c1: slh_baseline_frame is one copy, in the hook library; the audit sources it and the refresh reads it there (spec 0213)"
else
  bad "0167 frame c1: slh_baseline_frame is one copy, in the hook library; the audit sources it and the refresh reads it there (spec 0213)" \
      "the block is missing from the library, or a copy is back in the audit or the refresh, or the refresh does not read the library's"
fi
if grep -q 'audit_baseline_usable' "$SCRIPTS/refresh-instance.sh"; then
  bad "0167 frame c2: the refresh's own weaker probe is gone" "audit_baseline_usable is still in refresh-instance.sh"
else
  ok "0167 frame c2: the refresh's own weaker probe is gone"
fi

# (d) THE KEY CORPUS (analysis A.3.2): every shape through all three readers,
# normalised, byte-identical, and each equal to the verdict the design says.
# The readers: the audit; the refresh's report mode (validate step 18's
# route); and the function as the library carries it, called directly (one
# copy since spec 0213; until then each file's copy was called).
FR_TIP="$(git -C "$FRD" rev-parse main)"
FR_LINEAR="$(git -C "$FRD" rev-parse "$FR_MERGE^1")"
FR_WANT=""; FR_GOT=""
for fr_shape in linear merged hand-edited non-ancestor side-branch false null abbreviation absent tip; do
  case "$fr_shape" in
    linear)       baseline_id "$FRD" "$FR_LINEAR";        fr_want="frame $(git -C "$FRD" rev-parse --short "$FR_LINEAR")" ;;
    merged)       baseline_id "$FRD" "$FR_ADDED";         fr_want="frame $FR_MERGE_S" ;;
    hand-edited)  baseline_id "$FRD" "$(git -C "$FRD" rev-parse chore/hooks)"; fr_want="frame $FR_MERGE_S" ;;
    non-ancestor) baseline_id "$FRD" "$(frame_orphan_of "$FRD")"; fr_want="refuse SLH-BASELINE-NOT-ANCESTOR" ;;
    side-branch)  baseline_id "$FRD" "$(frame_side_of "$FRD")";   fr_want="refuse SLH-BASELINE-NOT-ANCESTOR" ;;
    false)        frame_value "$FRD" false;                fr_want="refuse SLH-BASELINE-MALFORMED" ;;
    null)         frame_value "$FRD" null;                 fr_want="refuse SLH-BASELINE-MALFORMED" ;;
    abbreviation) baseline_id "$FRD" "${FR_ADDED:0:12}";  fr_want="refuse SLH-BASELINE-MALFORMED" ;;
    absent)       frame_absent "$FRD";                     fr_want="absent" ;;
    tip)          baseline_id "$FRD" "$FR_TIP";           fr_want="frame $(git -C "$FRD" rev-parse --short "$FR_TIP")" ;;
  esac
  FR_WANT="$FR_WANT$fr_shape $fr_want"$'\n'
  FR_GOT="$FR_GOT$fr_shape audit $(frame_norm_audit "$FRD") | refresh $(frame_norm_refresh "$FRD") | fn-library $(frame_norm_fn "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$FRD")"$'\n'
done
FR_BAD=""
while IFS= read -r fr_line; do
  [[ -n "$fr_line" ]] || continue
  fr_shape="${fr_line%% *}"
  fr_want="$(printf '%s' "$FR_WANT" | sed -n "s/^$fr_shape //p")"
  fr_expect="$fr_shape audit $fr_want | refresh $fr_want | fn-library $fr_want"
  [[ "$fr_line" == "$fr_expect" ]] || FR_BAD="$FR_BAD"$'\n'"  got:  $fr_line"$'\n'"  want: $fr_expect"
done <<< "$FR_GOT"
if [[ -z "$FR_BAD" ]]; then
  ok "0167 frame d1: the key corpus, ten shapes through the three readers, byte-identical and as designed"
else
  bad "0167 frame d1: the key corpus, ten shapes through the three readers, byte-identical and as designed" "$FR_BAD"
fi
# E-a's guard: for a declaration older than the tip the frame is NEVER the tip,
# which would walk nothing and attest every trunk clean.
baseline_id "$FRD" "$FR_ADDED"
if [[ "$(frame_norm_audit "$FRD")" == "frame $(git -C "$FRD" rev-parse --short "$FR_TIP")" ]]; then
  bad "0167 frame d2: the frame of an older declaration is never the tip" "the audit framed at the tip, so it walked nothing"
elif [[ "$(frame_norm_fn "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$FRD")" == "frame $FR_MERGE_S" ]]; then
  ok "0167 frame d2: the frame of an older declaration is never the tip, it is the oldest first-parent commit containing it"
else
  bad "0167 frame d2: the frame of an older declaration is never the tip, it is the oldest first-parent commit containing it" \
      "the function read '$(frame_norm_fn "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$FRD")', wanted 'frame $FR_MERGE_S'"
fi

fi; shard_region_end
# >>> SHARD-BEGIN trunk-audit-late-06 cost=3
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region trunk-audit-late-06; then

# (h) UNRELATED HISTORIES ARE READ, NOT SKIPPED (spec 0164, fix round 2, F5 of
# the 2.10.0 leg). With no merge-base the discovery diffed against an empty
# string, which is a fatal argument error, so it read NOTHING and the arm that
# followed named the wrong defect: a merge carrying a spec and role-path files
# was reported as a chore-shaped merge with no completion record. Red watched
# on the pre-fix bytes: that wrong reason. The branch is diffed against the
# empty tree now, so its whole content is read.
BLU="$WORK/audit-unrelated"
rm -rf "$BLU"; mkdir -p "$BLU/src" "$BLU/specs"
git_init "$BLU"; sdd_json "$BLU"
printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$BLU/specs/STATUS.md"
git -C "$BLU" add -A >/dev/null 2>&1 && git -C "$BLU" commit -qm stamp >/dev/null 2>&1
git -C "$BLU" checkout -q --orphan imported
git -C "$BLU" rm -rq --cached . >/dev/null 2>&1
rm -rf "$BLU/src" "$BLU/specs" "$BLU/.claude"
mkdir -p "$BLU/src" "$BLU/specs"
printf 'code\n' > "$BLU/src/2.js"
printf '# Spec 0002 - imported\n\nStatus: ACTIVE\n\n## Closing report\n- pending\n' > "$BLU/specs/0002-imported.md"
git -C "$BLU" add -A >/dev/null 2>&1 && git -C "$BLU" commit -qm "imported subproject" >/dev/null 2>&1
git -C "$BLU" checkout -q main
git -C "$BLU" merge -q --no-ff --allow-unrelated-histories -m "merge imported" imported >/dev/null 2>&1
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLU"
expect_script "0164 unrelated h1: a merge of unrelated histories is read, and the spec it carries is named" 1 "spec 0002"
case "$SCRIPT_OUT" in
  *"no recorded completion"*) bad "0164 unrelated h2: the reason is the defect that is there, not a missing chore record" "$SCRIPT_OUT" ;;
  *) ok "0164 unrelated h2: the reason is the defect that is there, not a missing chore record" ;;
esac

# (i) A SHALLOW CLONE IS REFUSED BY NAME (spec 0164, fix round 2, F7). The walk
# reads history a --depth 1 clone does not have, so the audit reported "nothing
# to audit yet" at exit 0 over a violating trunk; the forge check has refused
# this since 2.6.0. Red watched on the pre-fix bytes: exit 0 with that line.
BLSH="$WORK/audit-shallow-src"; baseline_fixture "$BLSH" bare
rm -rf "$WORK/audit-shallow"
if private_copy -q --depth 1 --no-local "file://$BLSH" "$WORK/audit-shallow" 2>/dev/null \
   && [[ "$(git -C "$WORK/audit-shallow" rev-parse --is-shallow-repository 2>/dev/null)" == "true" ]]; then
  run_script bash "$SCRIPTS/trunk-audit.sh" "$WORK/audit-shallow"
  expect_script "0164 shallow i1: a shallow clone is refused by name, never reported clean" 2 "SLH-SHALLOW-CLONE"
else
  skip "0164 shallow i1: SKIPPED BY NAME, this host could not build a shallow clone of the fixture"
fi

# (g) A GLOB IN A ROLE VALUE IS REFUSED BY BOTH LAYERS (spec 0164, fix round 2,
# F3 of the 2.10.0 leg). The close verification expanded it against the working
# directory while this audit matched it literally, so `packages/*` made a merge
# the hooks refused audit clean at push, and `*` refused a docs-only merge.
# Red watched on the pre-fix bytes: "nothing to audit yet", exit 0.
BLG="$WORK/audit-roles-glob"; baseline_fixture "$BLG" bare
for blg_v in 'packages/*' 'src?' 'tests[0-9]'; do
  blg_tmp="$(jq --arg r "$blg_v" '.roles.src = $r' "$BLG/.claude/sdd.json")" \
    && printf '%s\n' "$blg_tmp" > "$BLG/.claude/sdd.json"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$BLG"
  expect_script "0164 roles g ($blg_v): a glob in a role path is refused by name, not matched literally" 2 "SLH-ROLES-SHAPE"
done
blg_tmp="$(jq '.roles.src = "src"' "$BLG/.claude/sdd.json")" && printf '%s\n' "$blg_tmp" > "$BLG/.claude/sdd.json"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLG"
case "$SCRIPT_RC" in
  2) bad "0164 roles g control: an ordinary role path still audits" "refused (rc $SCRIPT_RC): ${SCRIPT_OUT:-<empty>}" ;;
  *) ok "0164 roles g control: an ordinary role path still audits" ;;
esac

# (e2) A PRESENT BASELINE THAT IS NOT A STRING IS MALFORMED (spec 0164, fix
# round 2, F21 of the 2.10.0 leg). `// empty` read JSON false and null as "no
# key", so those two were the one wrong type the audit accepted: it walked the
# default frame while the file declared another. Red watched on the pre-fix
# bytes: exit 1 over the default frame, no code printed.
BLN="$WORK/audit-baseline-nonstring"; baseline_fixture "$BLN" bare
for bln_v in false null 0 '[]'; do
  bln_tmp="$(jq --argjson v "$bln_v" '.audit = {baseline: $v}' "$BLN/.claude/sdd.json")" \
    && printf '%s\n' "$bln_tmp" > "$BLN/.claude/sdd.json"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$BLN"
  expect_script "0164 baseline e2 ($bln_v): a present baseline that is not a string is refused by name" 2 \
    "SLH-BASELINE-MALFORMED"
done

# (f) THE BASELINE MUST LIE ON THE TRUNK'S OWN LINE (spec 0164, fix round 2,
# F2 of the 2.10.0 leg). `merge-base --is-ancestor` says yes to a commit a
# merge brought in from a side branch, while the walk reads --first-parent, so
# such a key framed the audit by a commit the walk never passes and a
# chore-shaped merge with no completion record was excused as predating the
# rules. Red watched on the pre-fix bytes: "0 violations, 1 chore merges
# (unverifiable)" where the control read "1 violations".
BLS="$WORK/audit-baseline-sideline"
rm -rf "$BLS"; mkdir -p "$BLS/src" "$BLS/specs"
git_init "$BLS"; sdd_json "$BLS"
printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$BLS/specs/STATUS.md"
git -C "$BLS" add -A >/dev/null 2>&1 && git -C "$BLS" commit -qm "stamp" >/dev/null 2>&1
bls_stamp="$(git -C "$BLS" rev-parse HEAD)"
git -C "$BLS" checkout -q -b chore/early
printf 'feature\n' >> "$BLS/src/f.js"
git -C "$BLS" add -A >/dev/null 2>&1 && git -C "$BLS" commit -qm "chore work" >/dev/null 2>&1
git -C "$BLS" checkout -q main
git -C "$BLS" merge -q --no-ff -m "chore: merge chore/early" chore/early
git -C "$BLS" checkout -q -b side "$bls_stamp"
printf 'docs\n' > "$BLS/NOTES.md"
git -C "$BLS" add -A >/dev/null 2>&1 && git -C "$BLS" commit -qm "side docs" >/dev/null 2>&1
bls_side="$(git -C "$BLS" rev-parse HEAD)"
git -C "$BLS" checkout -q main
git -C "$BLS" merge -q --no-ff -m "merge side docs" side
# the control: with no key the merge is a violation
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLS"
expect_script "0164 baseline f1: with no key the chore-shaped merge is a violation (the control)" 1 "1 violations"
# the payload: a key on the side branch, reachable but not on the walk's line.
# FLIPPED BY SPEC 0167 (the frame computed). 0164 refused this key, and that
# refusal was the 2.10.0 second leg's F1: the refresh writes exactly such a
# commit whenever the hooks arrive by a merge. The defect f2 guarded against,
# a walk from a commit the first-parent line never passes, cannot happen now:
# the walk starts at the merge that brought the side commit in ("merge side
# docs"), the pre-rule exemption begins at that same commit, and nothing
# before it is walked or excused. Here nothing follows it, so the walk is
# empty, which is the key moved forward walking less, disclosed and reviewed
# like the rest of .claude/.
# FLIPPED AGAIN BY SPEC 0212 (the external audit of 2.15.0, 6.1; Q1 as the validator ruled):
# with the merge that brought the key in at the TIP, the frame is the tip and the walk read
# nothing, which is also the shape of a branch forked before the baseline with the trunk merged
# into it and pushed. A run with no remote tip to walk from now refuses that frame by name; at
# push the floor walks from where the pushed tip meets the remote's trunk (region frame-tip-0212).
baseline_id "$BLS" "$bls_side"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLS"
expect_script "0164 baseline f2 (flipped by 0212): a baseline reached through the tip's second parent refuses a run with no remote tip" 2 \
  "[SLH-BASELINE-AT-TIP]"
# 0167's meaning, one commit later: the merge that brought the key in is no longer the tip, so
# the frame is that merge, the walk reads what follows it, and the report names both commits.
bls_merge="$(git -C "$BLS" rev-parse --short HEAD)"
printf 'more docs\n' >> "$BLS/NOTES.md"
git -C "$BLS" add -A >/dev/null 2>&1 && git -C "$BLS" commit -qm "docs after the merge" >/dev/null 2>&1
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLS"
expect_script "0164 baseline f2b (0167's frame, kept by 0212): a baseline off the first-parent line is framed at the merge that brought it in" 0 \
  "audited 1" "since: $bls_merge" "declared $(git -C "$BLS" rev-parse --short "$bls_side")"
# and the on-line control still audits, so f2 is about the line and not about keys (the same
# commit as before f2b, the chore merge: third on the line now that a docs commit follows)
baseline_id "$BLS" "$(git -C "$BLS" rev-list --first-parent HEAD | sed -n 3p)"
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLS"
expect_script "0164 baseline f3: a baseline ON the first-parent line is honoured, declared" 0 "(declared)"

fi; shard_region_end
# <<< SHARD-END trunk-audit-late-06

# >>> SHARD-BEGIN case-probe-06 smoke=path,mktemp,perm cost=3
# Split out of trunk-audit-late-06 so the platform smoke carries mktemp and TMPDIR, permissions and the audit's role reads at the case probe's cost alone (spec 0168, item 8).
if shard_region case-probe-06; then
# ===========================================================================
# THE CASE-FOLD PROBE ASKS ABOUT THE REPOSITORY (spec 0164, fix round 2; F1 and
# F4 of the 2.10.0 leg). It used to probe under TMPDIR, so the verdict followed
# a filesystem nobody was auditing: measured on this project, one repository
# read 1 violation with the ordinary TMPDIR and 0 with TMPDIR on a
# case-sensitive volume, and the mirror refused legitimate work. A probe that
# cannot run now refuses by name instead of reading an unset status.
# ===========================================================================
cfp_fixture() { # cfp_fixture <dir> <role-dir-spelling> : one direct trunk commit under that spelling
  local d="$1" spell="$2"
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs" "$d/$spell"
  git_init "$d"; sdd_json "$d"
  printf '# inv\n\n| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" commit -qm stamp >/dev/null 2>&1
  printf 'code\n' > "$d/$spell/f.js"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" commit -qm "direct trunk commit" >/dev/null 2>&1
}
# The fixture needs a volume whose case behaviour DIFFERS from the one the audit
# would otherwise have probed. macOS builds one with hdiutil; elsewhere the case
# is skipped BY NAME rather than passing over a fixture that does not exist.
CFP_ALT=""; CFP_DMG=""
if command -v hdiutil >/dev/null 2>&1; then
  CFP_DMG="$WORK/cfp-cs.dmg"; CFP_ALT="$WORK/cfp-cs"
  if hdiutil create -size 10m -fs "Case-sensitive APFS" -volname cfpcs "$CFP_DMG" >/dev/null 2>&1 \
     && hdiutil attach "$CFP_DMG" -mountpoint "$CFP_ALT" -nobrowse >/dev/null 2>&1; then :; else CFP_ALT=""; fi
fi
if [[ -n "$CFP_ALT" ]]; then
  # This host's own disk folds case (the fixture below is built on it), so the
  # alternate volume is the case-sensitive one and TESTS/ is a real role path
  # here whichever directory the probe writes in. The verdict must not move.
  cfp_fixture "$WORK/cfp-a" TESTS
  cfp_out1="$(audit_direct "$WORK/cfp-a" 2>&1)"; cfp_rc1=$?
  cfp_out2="$(TMPDIR="$CFP_ALT" audit_direct "$WORK/cfp-a" 2>&1)"; cfp_rc2=$?
  if [[ "$cfp_rc1" == "$cfp_rc2" ]] && [[ "$(printf '%s' "$cfp_out1" | grep -c VIOLATION)" == "$(printf '%s' "$cfp_out2" | grep -c VIOLATION)" ]]; then
    ok "case probe a: the verdict does not follow TMPDIR's filesystem (rc $cfp_rc1 both ways)"
  else
    bad "case probe a: the verdict does not follow TMPDIR's filesystem" \
        "rc $cfp_rc1 with the ordinary TMPDIR, rc $cfp_rc2 with TMPDIR on another volume"
  fi
  # The mirror, on the alternate volume: a case-sensitive repository where
  # TESTS/ is genuinely NOT the role path, audited from a host whose TMPDIR
  # folds case. Refusing it is the false denial F1 filed.
  cfp_fixture "$CFP_ALT/cfp-b" TESTS
  cfp_outb="$(audit_direct "$CFP_ALT/cfp-b" 2>&1)"; cfp_rcb=$?
  if [[ "$cfp_rcb" -eq 0 ]]; then
    ok "case probe b: a case-sensitive repository is not refused for a path that only looks like a role"
  else
    bad "case probe b: a case-sensitive repository is not refused for a path that only looks like a role" \
        "rc $cfp_rcb: $(printf '%s' "$cfp_outb" | grep VIOLATION | head -n1)"
  fi
  hdiutil detach "$CFP_ALT" >/dev/null 2>&1 || true
else
  skip "case probe a/b: SKIPPED BY NAME, this host cannot build a volume whose case behaviour differs (no hdiutil); the macOS leg asserts the pair"
fi
# A probe that cannot run refuses BY NAME, on every platform. Skipped BY NAME where the
# denial does not hold for this account (root, or a Windows administrator; spec 0179
# measures the condition instead of assuming it from the uid, perm_holds).
cfp_fixture "$WORK/cfp-ro" TESTS
# Since 0169 the probe stands in each role directory (L2 F16), so the
# directories it writes in are the ones made read-only: the instance root and
# both role directories (tests resolves to TESTS/ on a folding disk).
chmod 555 "$WORK/cfp-ro" "$WORK/cfp-ro/src" "$WORK/cfp-ro/TESTS"
for cfp_d in "$WORK/cfp-ro" "$WORK/cfp-ro/src" "$WORK/cfp-ro/TESTS"; do perm_deny "$cfp_d" W; done
if perm_holds "$WORK/cfp-ro" W && perm_holds "$WORK/cfp-ro/src" W && perm_holds "$WORK/cfp-ro/TESTS" W; then
  cfp_outro="$(audit_direct "$WORK/cfp-ro" 2>&1)"; cfp_rcro=$?
  for cfp_d in "$WORK/cfp-ro" "$WORK/cfp-ro/src" "$WORK/cfp-ro/TESTS"; do perm_undeny "$cfp_d"; done
  chmod 755 "$WORK/cfp-ro" "$WORK/cfp-ro/src" "$WORK/cfp-ro/TESTS"
  if [[ "$cfp_rcro" -eq 2 ]] && printf '%s' "$cfp_outro" | grep -q 'SLH-CASE-PROBE-FAILED'; then
    ok "case probe c: a probe that cannot write refuses by name instead of reporting clean"
  else
    bad "case probe c: a probe that cannot write refuses by name instead of reporting clean" \
        "rc $cfp_rcro: $(printf '%s' "$cfp_outro" | tail -n1 | cut -c1-160)"
  fi
else
  for cfp_d in "$WORK/cfp-ro" "$WORK/cfp-ro/src" "$WORK/cfp-ro/TESTS"; do perm_undeny "$cfp_d"; done
  chmod 755 "$WORK/cfp-ro" "$WORK/cfp-ro/src" "$WORK/cfp-ro/TESTS"
  skip "case probe c: SKIPPED BY NAME, $PERM_WHY"
fi
# The probe leaves nothing behind.
cfp_fixture "$WORK/cfp-clean" TESTS
audit_direct "$WORK/cfp-clean" >/dev/null 2>&1
# Since 0169 the probe stands beside each role directory, so every directory is looked in.
cfp_left="$(find "$WORK/cfp-clean" -name '.setlist-case-probe*' 2>/dev/null)"
if [[ -z "$cfp_left" ]]; then
  ok "case probe d: the probe file is removed after the run"
else
  bad "case probe d: the probe file is removed after the run" "$cfp_left"
fi

fi; shard_region_end
# <<< SHARD-END case-probe-06

# --- THE CASE PROBE MEASURES THE ROLE DIRECTORY'S VOLUME (spec 0169, L2 F16) ----
# 2.10.0 moved the probe from TMPDIR to the project root; a repository can span
# volumes, so a role directory mounted from a volume whose case behaviour
# differs from the root's was judged by the root's, at the scope hook and at
# the audit alike. Both arms: a case-SENSITIVE role directory inside a folding
# root (the leg's arm, a false denial), and a FOLDING role directory inside a
# case-sensitive root (the mirror, a silent pass the leg could not build).
# And the fold itself is ASCII-only at both layers (the validator's ruling on
# E-b), so the two cannot disagree about a non-ASCII capital.
cv_instance() { # cv_instance <dir> <roles-json-object>: git and sdd.json, on the trunk, nothing committed under src
  local d="$1"
  mkdir -p "$d/specs" "$d/.claude"
  git_init "$d"
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","roles":%s}\n' "$2" > "$d/.claude/sdd.json"
  printf '# inv\n\n| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  git -C "$d" add .claude specs >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm stamp >/dev/null 2>&1
}
cv_scope() { # cv_scope <proj> <abs-path> -> the advisory code, or "silent"
  local o
  o="$(jq -nc --arg p "$2" --arg c "$1" '{tool_name:"Write",tool_input:{file_path:$p,content:"x"},cwd:$c}' \
    | CLAUDE_PROJECT_DIR="$1" bash "$HOOKS/scope-hook.sh" 2>/dev/null | jq -r '.setlistAdvisory.code // "silent"' 2>/dev/null)"
  printf '%s' "${o:-silent}"
}
cv_audit() { # cv_audit <proj> <relative-file>: commit it straight onto main, then audit -> "rc=N violations=M"
  local d="$1" f="$2" o rc
  mkdir -p "$d/$(dirname "$f")"; printf 'x\n' > "$d/$f"
  git -C "$d" add -- "$f" >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "write $f" >/dev/null 2>&1
  o="$(audit_direct "$d" 2>&1)"; rc=$?
  git -C "$d" -c core.hooksPath=/dev/null reset -q --hard HEAD~1 >/dev/null 2>&1
  printf 'rc=%s violations=%s' "$rc" "$(printf '%s\n' "$o" | grep -c '^VIOLATION')"
}
cv_folds() { local p="$1/.cv-probe.$$"; : > "$p" 2>/dev/null || return 2; [[ -e "$1/.CV-PROBE.$$" ]]; local r=$?; rm -f "$p"; return $r; }

# >>> SHARD-BEGIN case-volume-0169 cost=4
if shard_region case-volume-0169; then
CV_MOUNTS=""
cv_mount() { # cv_mount <fs> <mountpoint>: a 10 MB image of that filesystem, mounted there
  local img="$WORK/cv-$RANDOM.dmg"
  hdiutil create -size 10m -fs "$1" -volname cv "$img" >/dev/null 2>&1 \
    && hdiutil attach "$img" -mountpoint "$2" -nobrowse >/dev/null 2>&1 \
    && CV_MOUNTS="$2 $CV_MOUNTS"
}
if command -v hdiutil >/dev/null 2>&1 && cv_folds "$WORK"; then
  # ARM 1, the leg's: the root folds (this host's disk), src/ is case-sensitive.
  CV1="$WORK/cv-arm1"; rm -rf "$CV1"; mkdir -p "$CV1/src"
  if cv_mount "Case-sensitive APFS" "$CV1/src"; then
    cv_instance "$CV1" '{"src":"src/app","tests":"tests"}'
    mkdir -p "$CV1/src/app" "$CV1/src/APP"
    cv_s="$(cv_scope "$CV1" "$CV1/src/APP/b.txt")"; cv_a="$(cv_audit "$CV1" src/APP/b.txt)"
    [[ "$cv_s" == silent ]] && ok "case volume 1a: src/APP on a case-sensitive role volume is not the role src/app, and the scope hook is silent" \
      || bad "case volume 1a: src/APP on a case-sensitive role volume is not the role src/app, and the scope hook is silent" "got [$cv_s]"
    [[ "$cv_a" == "rc=0 violations=0" ]] && ok "case volume 1b: the audit reads the same commit clean" \
      || bad "case volume 1b: the audit reads the same commit clean" "got [$cv_a]"
    cv_s="$(cv_scope "$CV1" "$CV1/src/app/a.txt")"; cv_a="$(cv_audit "$CV1" src/app/a.txt)"
    [[ "$cv_s" == SH-TRUNK-WRITE && "$cv_a" == "rc=1 violations=1" ]] && ok "case volume 1c: the role path itself still draws the advisory and the violation (the control)" \
      || bad "case volume 1c: the role path itself still draws the advisory and the violation (the control)" "scope [$cv_s] audit [$cv_a]"
  else
    bad "case volume arm 1: the case-sensitive image mounts" "hdiutil could not build or mount it under $CV1/src"
  fi
  # ARM 2, the mirror: the root is case-sensitive, the role directory folds.
  # macOS refuses a user a mount inside a mounted image ("hdiutil: attach
  # failed - Permission denied", measured with and without -owners on), so the
  # folding role directory reaches the case-sensitive root through a link to
  # this host's own disk, which is also how a directory on another volume is
  # commonly placed. The commit is made while src/ is a real directory, then
  # src becomes the link: the audit reads the committed path and probes where
  # the role directory now lives.
  CV2R="$WORK/cv-arm2-root"; rm -rf "$CV2R" "$WORK/cv-arm2-fold"; mkdir -p "$CV2R" "$WORK/cv-arm2-fold/app"
  if cv_mount "Case-sensitive APFS" "$CV2R"; then
    CV2="$CV2R/p"; mkdir -p "$CV2"
    cv_instance "$CV2" '{"src":"src/app","tests":"tests"}'
    mkdir -p "$CV2/src/APP"; printf 'x\n' > "$CV2/src/APP/b.txt"
    git -C "$CV2" add -- src/APP/b.txt >/dev/null 2>&1; git -C "$CV2" -c core.hooksPath=/dev/null commit -qm "write src/APP/b.txt" >/dev/null 2>&1
    rm -rf "$CV2/src"; ln -s "$WORK/cv-arm2-fold" "$CV2/src"
    cv_a="$(audit_direct "$CV2" 2>&1)"; cv_arc=$?
    cv_a="rc=$cv_arc violations=$(printf '%s\n' "$cv_a" | grep -c '^VIOLATION')"
    cv_s="$(cv_scope "$CV2" "$CV2/src/APP/c.txt")"
    [[ "$cv_s" == SH-TRUNK-WRITE ]] && ok "case volume 2a: src/APP where the role directory folds IS the role src/app, and the scope hook advises" \
      || bad "case volume 2a: src/APP where the role directory folds IS the role src/app, and the scope hook advises" "got [$cv_s]"
    [[ "$cv_a" == "rc=1 violations=1" ]] && ok "case volume 2b: the audit reports the committed src/APP/b.txt as feature code on the trunk" \
      || bad "case volume 2b: the audit reports the committed src/APP/b.txt as feature code on the trunk" "got [$cv_a]"
    cv_s="$(cv_scope "$CV2" "$CV2/README.md")"
    [[ "$cv_s" == silent ]] && ok "case volume 2c: a docs write on the case-sensitive root stays silent (the control)" \
      || bad "case volume 2c: a docs write on the case-sensitive root stays silent (the control)" "got [$cv_s]"
  else
    bad "case volume arm 2: the case-sensitive image mounts" "hdiutil could not build or mount it at $CV2R"
  fi
  for cv_m in $CV_MOUNTS; do hdiutil detach "$cv_m" >/dev/null 2>&1 || hdiutil detach -force "$cv_m" >/dev/null 2>&1 || true; done
else
  skip "case volume 1 and 2: SKIPPED BY NAME, this host cannot build a volume whose case behaviour differs from its own (no hdiutil, or a root that does not fold); the macOS leg asserts both arms"
fi
# E-b, THE FOLD IS ASCII-ONLY AT BOTH LAYERS: a role whose name carries a
# non-ASCII capital, written in its lower-case spelling where no such directory
# exists yet. Neither layer folds it, so they agree; the residue is named in the
# spec's Closing report. Needs a root that folds; skipped by name elsewhere.
if cv_folds "$WORK"; then
  CVB="$WORK/cv-eb"; rm -rf "$CVB"; mkdir -p "$CVB"
  cv_instance "$CVB" "$(printf '{"src":"\303\204dir","tests":"tests"}')"
  cv_s="$(cv_scope "$CVB" "$(printf '%s/\303\244dir/x.txt' "$CVB")")"
  cv_a="$(cv_audit "$CVB" "$(printf '\303\244dir/x.txt')")"
  [[ "$cv_s" == silent ]] && ok "case fold eb1: the scope hook folds ASCII only, so a non-ASCII capital is not folded" \
    || bad "case fold eb1: the scope hook folds ASCII only" "got [$cv_s]"
  [[ "$cv_a" == "rc=0 violations=0" ]] && ok "case fold eb2: the trunk audit folds ASCII only, so a non-ASCII capital is not folded" \
    || bad "case fold eb2: the trunk audit folds ASCII only" "got [$cv_a]"
  if { [[ "$cv_s" == silent ]] && [[ "$cv_a" == "rc=0 violations=0" ]]; } || { [[ "$cv_s" == SH-TRUNK-WRITE ]] && [[ "$cv_a" == "rc=1 violations=1" ]]; }; then
    ok "case fold eb3: the scope hook and the trunk audit AGREE about a non-ASCII case variant of a role directory"
  else
    bad "case fold eb3: the scope hook and the trunk audit agree about a non-ASCII case variant of a role directory" "scope [$cv_s] audit [$cv_a]"
  fi
else
  skip "case fold eb1 to eb3: SKIPPED BY NAME, this host's disk does not fold case, so no layer folds and there is nothing to disagree about"
fi
fi; shard_region_end
# <<< SHARD-END case-volume-0169
# <<< SHARD-END trunk-audit
# --- F1 of the 2.2.0 leg: git QUOTES paths, and the role test read the quotes ---
# >>> SHARD-BEGIN role-path-quoting cost=10
if shard_region role-path-quoting; then
#
# THE BLOCKER. `git diff --name-only` and `git ls-tree --name-only` emit a path
# containing a non-ASCII byte, a double quote, a backslash or a control
# character as a QUOTED C string: "src/caf\303\251.js", quotes and octal escapes
# included. touches_role fed that 15-byte string to touches_role_file, whose
# `case "$f" in "$r"/*)` cannot match `src/`, so the file was invisible to the
# role test and unreviewed feature code landed on the trunk at exit 0 with the
# push allowed. The trunk audit IS the guarantee, so this sat above MAJOR.
#
# WHY -z AND NOT core.quotePath=false. Measured before the fix was written:
# flipping core.quotePath restores the NON-ASCII case only. A double quote, a
# backslash and a control character are quoted UNCONDITIONALLY at any setting.
# `-z` emits paths NUL-delimited and unquoted, which is the only spelling that
# covers all four classes, so every case below is run with quotePath BOTH ways
# and must give the same answer.
#
# The ASCII control runs FIRST in each pair. Four cases that all expect "1
# violations" prove nothing if the fixture builder silently produced no commit.
for TA_QP in true false; do
  AUD="$WORK/audit-qp-ascii-$TA_QP"; audit_fixture "$AUD" plainrole
  git -C "$AUD" config core.quotePath "$TA_QP"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
  expect_script "trunk audit F1 control [quotePath=$TA_QP]: an ASCII role path committed direct to the trunk IS a violation" 1 "1 violations"

  AUD="$WORK/audit-qp-utf8-$TA_QP"; audit_fixture "$AUD" utf8role
  git -C "$AUD" config core.quotePath "$TA_QP"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
  expect_script "trunk audit F1 [quotePath=$TA_QP]: a NON-ASCII role path is seen by the role test" 1 "1 violations"

  # A backslash in a file name, which NTFS cannot hold (spec 0179, name_holds).
  if name_holds 'x\y.txt'; then
  AUD="$WORK/audit-qp-bslash-$TA_QP"; audit_fixture "$AUD" bslashrole
  git -C "$AUD" config core.quotePath "$TA_QP"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
  expect_script "trunk audit F1 [quotePath=$TA_QP]: a BACKSLASH role path is seen (quoted at any setting)" 1 "1 violations"
  else
    skip "trunk audit F1 [quotePath=$TA_QP]: a BACKSLASH role path: SKIPPED BY NAME, $NAME_WHY"
  fi

  AUD="$WORK/audit-qp-quote-$TA_QP"; audit_fixture "$AUD" quoterole
  git -C "$AUD" config core.quotePath "$TA_QP"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
  expect_script "trunk audit F1 [quotePath=$TA_QP]: a DOUBLE-QUOTE role path is seen (quoted at any setting)" 1 "1 violations"

  AUD="$WORK/audit-qp-tab-$TA_QP"; audit_fixture "$AUD" tabrole
  git -C "$AUD" config core.quotePath "$TA_QP"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
  expect_script "trunk audit F1 [quotePath=$TA_QP]: a TAB role path is seen (quoted at any setting)" 1 "1 violations"
done

AUD="$WORK/audit-launder"; audit_fixture "$AUD" launder
run_script bash "$SCRIPTS/trunk-audit.sh" "$AUD"
expect_script "trunk audit B6c: code merged under an already-CLOSED spec closes nothing and is a violation" 1 "closes-no-spec"

fi; shard_region_end
# <<< SHARD-END role-path-quoting
# =============================================================================
# GENERATOR 6: DEGRADED ENVIRONMENT (1.0.5)
#
# The gates are only ever exercised against a healthy repo in the cases above.
# Real repos are detached, unborn, half-configured, and reformatted by the
# harness itself. Every one of these is an input the gates must survive, and
# the question for each is the one from Phase 4: when the check cannot
# evaluate its predicate, does it deny or does it fall through?
# =============================================================================

# >>> SHARD-BEGIN trunk-degraded-06 smoke=path cost=1
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region trunk-degraded-06; then
DEG="$WORK/degraded"
close_fixture "$DEG" no no answered no no true

# DETACHED HEAD. `branch --show-current` returns empty, so no gate can tell
# whether it is on the trunk. Documented as a sideways route; asserted here so
# the day it closes we find out.
DEG_HEAD="$(git -C "$DEG" rev-parse main)"
git -C "$DEG" checkout -q --detach "$DEG_HEAD"
run_hook "$HOOKS/scope-hook.sh" "$DEG" "$(jq -nc --arg p "$DEG/src/x.js" '{tool_name:"Edit", tool_input:{file_path:$p}}')"
expect_allow "degraded b: on a detached HEAD the scope hook passes (same route)"
git -C "$DEG" checkout -q main

# UNPARSEABLE sdd.json. jq is present, the file is not readable as JSON. The
# hooks read the trunk and role paths from it; with neither, they cannot tell
# a trunk write from a branch write.
DEG2="$WORK/degraded-badjson"
close_fixture "$DEG2" no no answered no no true
printf '{ "trunk": \n' > "$DEG2/.claude/sdd.json"
run_hook "$HOOKS/scope-hook.sh" "$DEG2" "$(jq -nc --arg p "$DEG2/src/x.js" '{tool_name:"Write", tool_input:{file_path:$p}}')"
expect_deny "degraded c: an unparseable sdd.json denies the write rather than guessing" "scope hook"

# EMPTY role paths. A config that parses but records nothing usable.
DEG4="$WORK/degraded-noroles"
close_fixture "$DEG4" no no answered no no true
jq '.roles = {}' "$DEG4/.claude/sdd.json" > "$DEG4/t" && mv "$DEG4/t" "$DEG4/.claude/sdd.json"
run_hook "$HOOKS/scope-hook.sh" "$DEG4" "$(jq -nc --arg p "$DEG4/src/x.js" '{tool_name:"Write", tool_input:{file_path:$p}}')"
expect_deny "degraded f: absent role paths fall back to src/tests rather than allowing everything" "never lands"

# --- interpreter forms: the audit catch (moved here from shard 04 in spec 0144) --
# The interpreter forms (sh -c, bash -c, timeout, sudo) passed the close gate by
# design and were pinned together with what catches their outcome: this audit.
# The gate half left with close-gate.sh in 2.8.0; the catch stays. The branch must
# carry ROLE-PATH changes for the audit to have an opinion.
INTERP="$WORK/interpreter"
close_fixture "$INTERP" no no answered no no true
git -C "$INTERP" checkout -q spec/0001-thing
mkdir -p "$INTERP/src"; printf 'feature\n' > "$INTERP/src/f.js"
git -C "$INTERP" add -A && git -C "$INTERP" commit -qm "feature code, spec still unclosed"
git -C "$INTERP" checkout -q main
git -C "$INTERP" merge -q --no-ff -m "merge as an interpreter form would leave it" spec/0001-thing
run_script bash "$SCRIPTS/trunk-audit.sh" "$INTERP"
expect_script "interpreter: the trunk audit CATCHES the outcome the gate let past" 1 "VIOLATION"
fi; shard_region_end
# <<< SHARD-END trunk-degraded-06

# =============================================================================
# SPEC 0174: THE EVIL-EDIT ARM (report-only) AND TE1's OVERLAP REFUSAL.
# Helpers here, outside the regions, so shard 16's merge-landing pin can use them
# too. e174_fixture builds a structured instance (the record and the page both
# carried, roles src and tests) with specs 0001 and 0002 active and, unless told
# otherwise, "plugin":{"version":"2.11.0"} in .claude/sdd.json: both new arms are
# dated by the plugin version in the merge's own tree (spec 0174, decision 3), so
# a fixture that carries none exercises the pre-rule exemption, not the arm.
# e174_fixture <dir> [plugin-version|none] [record|page]
e174_fixture() {
  local d="$1" v="${2:-2.11.0}" kind="${3:-record}" pv=""
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude"
  git_init "$d"
  [[ "$v" == "none" ]] || pv=',"plugin":{"version":"'"$v"'"}'
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}%s}\n' "$pv" > "$d/.claude/sdd.json"
  [[ "$kind" == "page" ]] || printf '{"setlist_status":1,"specs":{"0001":{"status":"active"},"0002":{"status":"active"}},"chores":{}}\n' > "$d/.claude/status.json"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | A | ACTIVE | wip |\n| 0002 | B | ACTIVE | wip |\n' > "$d/specs/STATUS.md"
  printf 'shared v0\n' > "$d/src/shared.txt"; printf 'other\n' > "$d/src/other.txt"; printf 'readme\n' > "$d/README.md"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm base >/dev/null 2>&1
}
# e174_close <dir> <num> <branch> <file> <content> : on <branch>, spec <num> declares <file>,
# writes it and closes (the spec file, the record when the instance carries one, the page row)
e174_close() {
  local d="$1" n="$2" b="$3" f="$4"
  git -C "$d" checkout -q "$b"
  printf '# Spec %s\n\nStatus: CLOSED\nOwns: %s\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n\n```close-review\nround 1: PASS\na: PASS\n```\n' "$n" "$f" > "$d/specs/$n-x.md"
  mkdir -p "$(dirname "$d/$f")"; printf '%s\n' "$5" > "$d/$f"
  if [[ -f "$d/.claude/status.json" ]]; then
    jq --arg n "$n" '.specs[$n]={"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}' "$d/.claude/status.json" > "$d/.claude/status.json.new" \
      && mv "$d/.claude/status.json.new" "$d/.claude/status.json"
  fi
  sed -e "s/^| $n | \(.\) | ACTIVE |/| $n | \1 | CLOSED |/" "$d/specs/STATUS.md" > "$d/specs/STATUS.md.new" && mv "$d/specs/STATUS.md.new" "$d/specs/STATUS.md"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "close $n" >/dev/null 2>&1
}
# e174_merge <dir> <branch> [target] : --no-ff onto the target (main by default), hooks off. A
# conflict is resolved by hand the way a person would: the record and the page keep every
# close from both sides, and any other conflicted path takes the merged branch's side.
e174_merge() {
  local d="$1" t="${3:-main}" f
  git -C "$d" checkout -q "$t"
  git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff -m "merge $2" "$2" >/dev/null 2>&1 && return 0
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    case "$f" in
      .claude/status.json)
        { git -C "$d" show ":2:$f"; git -C "$d" show ":3:$f"; } | jq -s '.[0] as $a | .[1] as $b | ($a * $b) | .specs = ([$a.specs, $b.specs] | map(to_entries) | add | group_by(.key) | map({key: .[0].key, value: (map(.value) | (map(select(.status == "closed")) + .)[0])}) | from_entries)' > "$d/$f" ;; # stdin, never <(...): a native jq cannot open /proc/<pid>/fd (spec 0179)
      specs/STATUS.md)
        git -C "$d" show ":3:$f" > "$d/$f"
        git -C "$d" show ":2:$f" | awk -F' [|] ' '$3 == "CLOSED" { sub(/^[|] /, "", $1); print $1 }' | while IFS= read -r n; do
          sed -e "s/^| $n | \(.\) | ACTIVE |/| $n | \1 | CLOSED |/" "$d/$f" > "$d/$f.new" && mv "$d/$f.new" "$d/$f"
        done ;;
      *) git -C "$d" checkout -q --theirs -- "$f" ;;
    esac
  done < <(git -C "$d" diff --name-only --diff-filter=U)
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "merge $2 (resolved)" >/dev/null 2>&1
}
# mt_evil <dir> <file-edited-in-the-merge> : spec 0001 closes on its branch (declaring src/a.txt),
# and its --no-ff close merge onto main also edits a file neither side changed
mt_evil() {
  git -C "$1" branch spec/0001; e174_close "$1" 0001 spec/0001 src/a.txt A; git -C "$1" checkout -q main
  git -C "$1" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit spec/0001 >/dev/null 2>&1
  printf 'EVIL\n' >> "$1/$2"; git -C "$1" add -A >/dev/null 2>&1
  git -C "$1" -c core.hooksPath=/dev/null commit -qm "merge spec/0001" >/dev/null 2>&1
}
# mt_git_shim <dir> [version] : a PATH entry whose git reports the version (2.37.0 by default) and runs the real git for everything else
mt_git_shim() {
  rm -rf "$1"; mkdir -p "$1"
  printf '#!/bin/sh\ncase "$1" in version|--version) echo "git version %s"; exit 0 ;; esac\nexec %s "$@"\n' "${2:-2.37.0}" "$(command -v git)" > "$1/git"
  chmod +x "$1/git"
}

# >>> SHARD-BEGIN merge-tree-0174 cost=4
if shard_region merge-tree-0174; then
MT_CODE='SLH-MERGE-EDIT-OUTSIDE-CONFLICT'
# a: the close merge edits a role-path file neither side changed.
MTA="$WORK/mt-a"; e174_fixture "$MTA"; mt_evil "$MTA" src/other.txt
MT_OUT="$(audit_direct "$MTA" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && grep -q "^report .*\[$MT_CODE\].*\"src/other.txt\"" <<< "$MT_OUT" && ! grep -q '"src/a.txt"' <<< "$MT_OUT"; then
  ok "0174 mt a: a close merge that edits a file outside its conflicts is REPORTED by name, the exit status unchanged"
else
  bad "0174 mt a: a close merge that edits a file outside its conflicts is REPORTED by name, the exit status unchanged" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# a2: every file, not role paths only.
MTA2="$WORK/mt-a2"; e174_fixture "$MTA2"; mt_evil "$MTA2" README.md
MT_OUT="$(audit_direct "$MTA2" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && grep -q "^report .*\[$MT_CODE\].*\"README.md\"" <<< "$MT_OUT"; then
  ok "0174 mt a2: an edit to a file outside every role (README.md) is named too"
else
  bad "0174 mt a2: an edit to a file outside every role (README.md) is named too" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# b (control): a real conflict, resolved by hand; the merge differs from the clean merge only
# inside the conflicted set, so nothing is reported.
MTB="$WORK/mt-b"; e174_fixture "$MTB"; git -C "$MTB" branch spec/0001
git -C "$MTB" checkout -q spec/0001; printf 'readme from the branch\n' > "$MTB/README.md"; git -C "$MTB" add -A >/dev/null 2>&1; git -C "$MTB" -c core.hooksPath=/dev/null commit -qm "branch readme" >/dev/null 2>&1
e174_close "$MTB" 0001 spec/0001 src/a.txt A; git -C "$MTB" checkout -q main
printf 'readme on the trunk\n' > "$MTB/README.md"; git -C "$MTB" add -A >/dev/null 2>&1; git -C "$MTB" -c core.hooksPath=/dev/null commit -qm "trunk readme" >/dev/null 2>&1
git -C "$MTB" -c core.hooksPath=/dev/null merge -q --no-ff spec/0001 >/dev/null 2>&1
MTB_CONFLICT="$(git -C "$MTB" diff --name-only --diff-filter=U)"
printf 'readme, resolved by hand\n' > "$MTB/README.md"; git -C "$MTB" add -A >/dev/null 2>&1; git -C "$MTB" -c core.hooksPath=/dev/null commit -qm "merge spec/0001 (resolved)" >/dev/null 2>&1
MT_OUT="$(audit_direct "$MTB" 2>&1)"; MT_RC=$?
if [[ "$MTB_CONFLICT" == "README.md" && "$MT_RC" -eq 0 ]] && ! grep -q "$MT_CODE" <<< "$MT_OUT"; then
  ok "0174 mt b (control): a conflict resolved by hand differs only inside the conflicted set and is not reported"
else
  bad "0174 mt b (control): a conflict resolved by hand differs only inside the conflicted set and is not reported" "conflicted=[$MTB_CONFLICT] rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# b2 (control): a clean close merge.
MTB2="$WORK/mt-b2"; e174_fixture "$MTB2"; git -C "$MTB2" branch spec/0001; e174_close "$MTB2" 0001 spec/0001 src/a.txt A; e174_merge "$MTB2" spec/0001
MT_OUT="$(audit_direct "$MTB2" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && ! grep -q "$MT_CODE" <<< "$MT_OUT"; then
  ok "0174 mt b2 (control): a clean close merge is not reported"
else
  bad "0174 mt b2 (control): a clean close merge is not reported" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# c: git below 2.38 (a shim that reports 2.37.0): the arm is skipped BY NAME, once, and no
# merge is compared.
mt_git_shim "$WORK/mt-oldgit"
MT_OUT="$(PATH="$WORK/mt-oldgit:$PATH" audit_direct "$MTA" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && [[ "$(grep -c "$MT_CODE" <<< "$MT_OUT")" == "1" ]] && grep -q "^report .*\[$MT_CODE\].*skipped.*2\.37\.0" <<< "$MT_OUT" && ! grep -q '"src/other.txt"' <<< "$MT_OUT"; then
  ok "0174 mt c: under git 2.37.0 the arm is SKIPPED BY NAME once, and no merge is compared"
else
  bad "0174 mt c: under git 2.37.0 the arm is SKIPPED BY NAME once, and no merge is compared" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# d (control): the same merge in an instance whose stamp predates the arm (2.10.0) is not compared.
MTD="$WORK/mt-d"; e174_fixture "$MTD" 2.10.0; mt_evil "$MTD" src/other.txt
MT_OUT="$(audit_direct "$MTD" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && ! grep -q "$MT_CODE" <<< "$MT_OUT"; then
  ok "0174 mt d (control): a merge whose own tree stamps plugin 2.10.0 is not compared (the pre-rule exemption)"
else
  bad "0174 mt d (control): a merge whose own tree stamps plugin 2.10.0 is not compared (the pre-rule exemption)" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# e (DE15): the record-less (page-only) instance reports the same merge.
MTE="$WORK/mt-e"; e174_fixture "$MTE" 2.11.0 page; mt_evil "$MTE" src/other.txt
MT_OUT="$(audit_direct "$MTE" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && grep -q "^report .*\[$MT_CODE\].*\"src/other.txt\"" <<< "$MT_OUT"; then
  ok "0174 mt e: a record-less (page-only) instance reports the same edit (DE15)"
else
  bad "0174 mt e: a record-less (page-only) instance reports the same edit (DE15)" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# f: the audit writes nothing into the repository it reads (merge-tree's objects go elsewhere).
MTF="$WORK/mt-f"; e174_fixture "$MTF"; mt_evil "$MTF" src/other.txt
MTF_BEFORE="$(git -C "$MTF" count-objects -v | grep -E '^(count|in-pack):' | tr '\n' ' ')"
MT_OUT="$(audit_direct "$MTF" 2>&1)"; MT_RC=$?
MTF_AFTER="$(git -C "$MTF" count-objects -v | grep -E '^(count|in-pack):' | tr '\n' ' ')"
if [[ "$MT_RC" -eq 0 && "$MTF_BEFORE" == "$MTF_AFTER" ]] && grep -q "$MT_CODE" <<< "$MT_OUT"; then
  ok "0174 mt f: the compared merge leaves the repository's object count unchanged"
else
  bad "0174 mt f: the compared merge leaves the repository's object count unchanged" "rc=$MT_RC before=[$MTF_BEFORE] after=[$MTF_AFTER] reported=$(grep -c "$MT_CODE" <<< "$MT_OUT")"
fi
# g: a merge that brings NO role-path change (a docs-only branch) and edits README.md in the
# merge itself: the arm is asked before the audit's role-path shortcut.
MTG="$WORK/mt-g"; e174_fixture "$MTG"; git -C "$MTG" checkout -q -b docs
printf 'notes\n' > "$MTG/NOTES.md"; git -C "$MTG" add -A >/dev/null 2>&1; git -C "$MTG" -c core.hooksPath=/dev/null commit -qm notes >/dev/null 2>&1
git -C "$MTG" checkout -q main; git -C "$MTG" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit docs >/dev/null 2>&1
printf 'EVIL\n' >> "$MTG/README.md"; git -C "$MTG" add -A >/dev/null 2>&1; git -C "$MTG" -c core.hooksPath=/dev/null commit -qm "merge docs" >/dev/null 2>&1
MT_OUT="$(audit_direct "$MTG" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && grep -q "^report .*\[$MT_CODE\].*\"README.md\"" <<< "$MT_OUT" && ! grep -q '"NOTES.md"' <<< "$MT_OUT"; then
  ok "0174 mt g: a merge bringing no role-path change that edits a file itself is named (asked before the role-path shortcut)"
else
  bad "0174 mt g: a merge bringing no role-path change that edits a file itself is named (asked before the role-path shortcut)" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# M1 OF SPEC 0233, BUILT IN SPEC 0235 (design (a), the branch at git 2.43): from git 2.43 the clean merge reads
# attributes from the first parent alone, in a private bare GIT_DIR, never from the checkout. On git 2.38 to 2.42
# the arm keeps the spelling it had, which also reads the checkout's own attribute files. Cases h1 to h5 and f2
# run the 2.43 spelling wherever the real git is 2.43 or later: fw-linux's git 2.43.0 is the near side of the
# boundary, fw-macos's 2.55.0 and the guest's 2.55.0.windows.5 are past it. Case i shims git to 2.42.2, the far
# side, and reads the old spelling there.
# mt_conflicted <dir> : README.md conflicts between spec/0001 and main; the merge resolves it by hand
mt_conflicted() {
  e174_fixture "$1"; git -C "$1" branch spec/0001
  git -C "$1" checkout -q spec/0001; printf 'readme from the branch\n' > "$1/README.md"; git -C "$1" add -A >/dev/null 2>&1; git -C "$1" -c core.hooksPath=/dev/null commit -qm "branch readme" >/dev/null 2>&1
  e174_close "$1" 0001 spec/0001 src/a.txt A; git -C "$1" checkout -q main
  printf 'readme on the trunk\n' > "$1/README.md"; git -C "$1" add -A >/dev/null 2>&1; git -C "$1" -c core.hooksPath=/dev/null commit -qm "trunk readme" >/dev/null 2>&1
  git -C "$1" -c core.hooksPath=/dev/null merge -q --no-ff spec/0001 >/dev/null 2>&1
  printf 'readme, resolved by hand\n' > "$1/README.md"; git -C "$1" add -A >/dev/null 2>&1; git -C "$1" -c core.hooksPath=/dev/null commit -qm "merge spec/0001 (resolved)" >/dev/null 2>&1
}
# h1 to h4: a merge=union attribute from outside the commits (an untracked .gitattributes, a staged one, the
# clone's info/attributes, core.attributesFile) made the conflicting merge read clean, so the hand resolution
# was reported as an edit outside the conflicts. Each must read as the no-attributes control b does.
for MT_SRC in untracked staged info attributesfile; do
  MTH="$WORK/mt-h-$MT_SRC"; rm -rf "$MTH"; mt_conflicted "$MTH"
  case "$MT_SRC" in
    untracked) printf 'README.md merge=union\n' > "$MTH/.gitattributes" ;;
    staged) printf 'README.md merge=union\n' > "$MTH/.gitattributes"; git -C "$MTH" add .gitattributes; rm -f "$MTH/.gitattributes" ;;
    info) mkdir -p "$MTH/.git/info"; printf 'README.md merge=union\n' > "$MTH/.git/info/attributes" ;;
    attributesfile) printf 'README.md merge=union\n' > "$MTH.attr"; git -C "$MTH" config core.attributesFile "$MTH.attr" ;;
  esac
  MT_OUT="$(audit_direct "$MTH" 2>&1)"; MT_RC=$?
  if [[ "$MT_RC" -eq 0 ]] && ! grep -q "$MT_CODE" <<< "$MT_OUT"; then
    ok "0235 M1 mt h ($MT_SRC): an attribute from outside the commits does not move the clean merge (read as the no-attributes control)"
  else
    bad "0235 M1 mt h ($MT_SRC): an attribute from outside the commits does not move the clean merge (read as the no-attributes control)" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
  fi
done
# h5 (control): the same attribute COMMITTED on both sides is still read. The union merge is clean, so a merge
# that writes something else into README.md is an edit outside the conflicts, reported by name.
MTH5="$WORK/mt-h5"; e174_fixture "$MTH5"
printf 'README.md merge=union\n' > "$MTH5/.gitattributes"; git -C "$MTH5" add -A >/dev/null 2>&1; git -C "$MTH5" -c core.hooksPath=/dev/null commit -qm attributes >/dev/null 2>&1
git -C "$MTH5" branch spec/0001
git -C "$MTH5" checkout -q spec/0001; printf 'readme\nfrom the branch\n' > "$MTH5/README.md"; git -C "$MTH5" add -A >/dev/null 2>&1; git -C "$MTH5" -c core.hooksPath=/dev/null commit -qm "branch readme" >/dev/null 2>&1
e174_close "$MTH5" 0001 spec/0001 src/a.txt A; git -C "$MTH5" checkout -q main
printf 'readme\non the trunk\n' > "$MTH5/README.md"; git -C "$MTH5" add -A >/dev/null 2>&1; git -C "$MTH5" -c core.hooksPath=/dev/null commit -qm "trunk readme" >/dev/null 2>&1
git -C "$MTH5" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit spec/0001 >/dev/null 2>&1
printf 'readme, written over in the merge\n' > "$MTH5/README.md"; git -C "$MTH5" add -A >/dev/null 2>&1; git -C "$MTH5" -c core.hooksPath=/dev/null commit -qm "merge spec/0001" >/dev/null 2>&1
MT_OUT="$(audit_direct "$MTH5" 2>&1)"; MT_RC=$?
if [[ "$MT_RC" -eq 0 ]] && grep -q "^report .*\[$MT_CODE\].*\"README.md\"" <<< "$MT_OUT"; then
  ok "0235 M1 mt h5 (control): a merge=union attribute committed on both sides is still read, so the merge's own edit is named"
else
  bad "0235 M1 mt h5 (control): a merge=union attribute committed on both sides is still read, so the merge's own edit is named" "rc=$MT_RC: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# i: git 2.42.2 (a shim), the far side of the boundary: the arm COMPARES on the spelling it had (the evil edit of
# case a is named), and that spelling still reads the clone's info/attributes (case h, info, reads as before).
mt_git_shim "$WORK/mt-git242" 2.42.2
MT_OUT="$(PATH="$WORK/mt-git242:$PATH" audit_direct "$MTA" 2>&1)"; MT_RC=$?
MT_OUT2="$(PATH="$WORK/mt-git242:$PATH" audit_direct "$WORK/mt-h-info" 2>&1)"; MT_RC2=$?
if [[ "$MT_RC" -eq 0 && "$MT_RC2" -eq 0 ]] && grep -q "^report .*\[$MT_CODE\].*\"src/other.txt\"" <<< "$MT_OUT" && ! grep -q 'skipped' <<< "$MT_OUT" \
   && grep -q "^report .*\[$MT_CODE\].*\"README.md\"" <<< "$MT_OUT2"; then
  ok "0235 M1 mt i: under git 2.42.2 the arm compares on the spelling it had, which still reads the clone's info/attributes"
else
  bad "0235 M1 mt i: under git 2.42.2 the arm compares on the spelling it had, which still reads the clone's info/attributes" "rc=$MT_RC/$MT_RC2: $(grep -E 'report|VIOLATION|audited' <<< "$MT_OUT$MT_OUT2" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# f2: the private GIT_DIR and object directory live under the audit's own TMPDIR and are gone after it exits, and
# nothing under the instance's .git moves but the audit's own record.
MTF2="$WORK/mt-f2"; e174_fixture "$MTF2"; mt_evil "$MTF2" src/other.txt; MTF2_T="$WORK/mt-f2-tmp"; rm -rf "$MTF2_T"; mkdir -p "$MTF2_T"
MTF2_BEFORE="$(cd "$MTF2/.git" && find . -type f ! -path './setlist/*' | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done)"
MT_OUT="$(TMPDIR="$MTF2_T" audit_direct "$MTF2" 2>&1)"; MT_RC=$?
MTF2_AFTER="$(cd "$MTF2/.git" && find . -type f ! -path './setlist/*' | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done)"
MTF2_LEFT="$(ls -A "$MTF2_T")"
if [[ "$MT_RC" -eq 0 && "$MTF2_BEFORE" == "$MTF2_AFTER" && -z "$MTF2_LEFT" ]] && grep -q "\"src/other.txt\"" <<< "$MT_OUT"; then
  ok "0235 M1 mt f2: the compared merge leaves the instance's .git unchanged but for the record, and the private directories removed"
else
  bad "0235 M1 mt f2: the compared merge leaves the instance's .git unchanged but for the record, and the private directories removed" "rc=$MT_RC left=[$MTF2_LEFT] changed=[$(diff <(printf '%s\n' "$MTF2_BEFORE") <(printf '%s\n' "$MTF2_AFTER") | head -4 | tr '\n' ' ')]"
fi
fi; shard_region_end
# <<< SHARD-END merge-tree-0174

# ov_squash <dir> <branch> : --squash onto main, the conflict resolved as e174_merge resolves one
ov_squash() {
  local d="$1" f
  git -C "$d" checkout -q main
  git -C "$d" -c core.hooksPath=/dev/null merge -q --squash "$2" >/dev/null 2>&1
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    case "$f" in
      .claude/status.json)
        { git -C "$d" show ":2:$f"; git -C "$d" show ":3:$f"; } | jq -s '.[0] as $a | .[1] as $b | ($a * $b) | .specs = ([$a.specs, $b.specs] | map(to_entries) | add | group_by(.key) | map({key: .[0].key, value: (map(.value) | (map(select(.status == "closed")) + .)[0])}) | from_entries)' > "$d/$f" ;; # stdin, never <(...): a native jq cannot open /proc/<pid>/fd (spec 0179)
      specs/STATUS.md)
        git -C "$d" show ":3:$f" > "$d/$f"
        git -C "$d" show ":2:$f" | awk -F' [|] ' '$3 == "CLOSED" { sub(/^[|] /, "", $1); print $1 }' | while IFS= read -r n; do
          sed -e "s/^| $n | \(.\) | ACTIVE |/| $n | \1 | CLOSED |/" "$d/$f" > "$d/$f.new" && mv "$d/$f.new" "$d/$f"
        done ;;
      *) git -C "$d" checkout -q --theirs -- "$f" ;;
    esac
  done < <(git -C "$d" diff --name-only --diff-filter=U)
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "squash $2" >/dev/null 2>&1
}
# ov_parallel <dir> <file-A> <file-B> [version] [record|page] : specs 0001 and 0002 both branch from
# main before either closes; 0001 closes declaring <file-A> and merges; 0002 closes on its branch
# declaring <file-B> (the caller merges it, so each case chooses how)
ov_parallel() {
  e174_fixture "$1" "${4:-2.11.0}" "${5:-record}"
  git -C "$1" branch spec/0001; git -C "$1" branch spec/0002
  e174_close "$1" 0001 spec/0001 "$2" "from A"; e174_merge "$1" spec/0001
  e174_close "$1" 0002 spec/0002 "$3" "from B"
}

# >>> SHARD-BEGIN owns-overlap-0174 cost=4
if shard_region owns-overlap-0174; then
OV_CODE='SLH-OWNS-OVERLAP'
ov_refused() { # ov_refused <audit-output> : the second close refused by name, naming the file and both specs, the first not
  grep -q "^VIOLATION .*\[$OV_CODE\] spec 0002 declares \"src/shared.txt\", which spec 0001 also declares and closed at [0-9a-f]* after this branch left \"main\"" <<< "$1" \
    && [[ "$(grep -c "\[$OV_CODE\]" <<< "$1")" == "1" ]] && grep -q '^Next: merge "main" into the spec branch' <<< "$1"
}
# a: overlapping sets, both --no-ff.
OVA="$WORK/ov-a"; ov_parallel "$OVA" src/shared.txt src/shared.txt; e174_merge "$OVA" spec/0002
OV_OUT="$(audit_direct "$OVA" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -ne 0 ]] && ov_refused "$OV_OUT"; then
  ok "0174 overlap a: two parallel specs declaring one file: the SECOND close is refused by name (SLH-OWNS-OVERLAP), the first accepted"
else
  bad "0174 overlap a: two parallel specs declaring one file: the SECOND close is refused by name (SLH-OWNS-OVERLAP), the first accepted" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# b (control): disjoint sets.
OVB="$WORK/ov-b"; ov_parallel "$OVB" src/a.txt src/b.txt; e174_merge "$OVB" spec/0002
OV_OUT="$(audit_direct "$OVB" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 0 ]] && ! grep -q "$OV_CODE" <<< "$OV_OUT"; then
  ok "0174 overlap b (control): two parallel specs with disjoint Owns: sets both close"
else
  bad "0174 overlap b (control): two parallel specs with disjoint Owns: sets both close" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# c (control): the remedy. 0002's branch takes the trunk (a catch-up merge) before it closes.
OVC="$WORK/ov-c"; e174_fixture "$OVC"; git -C "$OVC" branch spec/0001; git -C "$OVC" branch spec/0002
e174_close "$OVC" 0001 spec/0001 src/shared.txt "from A"; e174_merge "$OVC" spec/0001
e174_merge "$OVC" main spec/0002; e174_close "$OVC" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$OVC" spec/0002
OV_OUT="$(audit_direct "$OVC" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 0 ]] && ! grep -q "$OV_CODE" <<< "$OV_OUT"; then
  ok "0174 overlap c (control): after a catch-up merge of the trunk into the second branch, the same overlapping close is accepted"
else
  bad "0174 overlap c (control): after a catch-up merge of the trunk into the second branch, the same overlapping close is accepted" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# d (control): sequential. 0002 is cut from main after 0001 closed, both declaring the file.
OVD="$WORK/ov-d"; e174_fixture "$OVD"; git -C "$OVD" branch spec/0001
e174_close "$OVD" 0001 spec/0001 src/shared.txt "from A"; e174_merge "$OVD" spec/0001
git -C "$OVD" branch spec/0002 main; e174_close "$OVD" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$OVD" spec/0002
OV_OUT="$(audit_direct "$OVD" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 0 ]] && ! grep -q "$OV_CODE" <<< "$OV_OUT"; then
  ok "0174 overlap d (control): a spec cut after the earlier close, declaring the same file, is accepted (a double declaration across time)"
else
  bad "0174 overlap d (control): a spec cut after the earlier close, declaring the same file, is accepted (a double declaration across time)" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# e (control): overlap a in an instance whose stamp predates the rule (2.10.0).
OVE="$WORK/ov-e"; ov_parallel "$OVE" src/shared.txt src/shared.txt 2.10.0; e174_merge "$OVE" spec/0002
OV_OUT="$(audit_direct "$OVE" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 0 ]] && ! grep -q "$OV_CODE" <<< "$OV_OUT"; then
  ok "0174 overlap e (control): the same overlap under a plugin 2.10.0 stamp is not judged (the pre-rule exemption)"
else
  bad "0174 overlap e (control): the same overlap under a plugin 2.10.0 stamp is not judged (the pre-rule exemption)" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# f (DE15): overlap a on a record-less (page-only) instance.
OVF="$WORK/ov-f"; ov_parallel "$OVF" src/shared.txt src/shared.txt 2.11.0 page; e174_merge "$OVF" spec/0002
OV_OUT="$(audit_direct "$OVF" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -ne 0 ]] && ov_refused "$OV_OUT"; then
  ok "0174 overlap f: on a record-less (page-only) instance the second overlapping close is refused by name (DE15)"
else
  bad "0174 overlap f: on a record-less (page-only) instance the second overlapping close is refused by name (DE15)" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# g (pin, the stated boundary): the second close lands by --squash, which has no branch point.
OVG="$WORK/ov-g"; ov_parallel "$OVG" src/shared.txt src/shared.txt; ov_squash "$OVG" spec/0002
OV_OUT="$(audit_direct "$OVG" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 0 ]] && ! grep -q "$OV_CODE" <<< "$OV_OUT"; then
  ok "0174 overlap g (pin): a second overlapping close landed by --squash is not judged (no branch point; the stated boundary)"
else
  bad "0174 overlap g (pin): a second overlapping close landed by --squash is not judged (no branch point; the stated boundary)" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# h (control, ruling E-b): the second branch took spec 0001's change by merging 0001's BRANCH, not
# the trunk: refused with the remedy (the stated false refusal); after the catch-up merge of the
# trunk, the same close is accepted.
OVH="$WORK/ov-h"; e174_fixture "$OVH"; git -C "$OVH" branch spec/0001; git -C "$OVH" branch spec/0002
e174_close "$OVH" 0001 spec/0001 src/shared.txt "from A"; e174_merge "$OVH" spec/0001
# (0002 has work of its own first, as a branch in flight does; without it, its --no-ff merge of
# 0001's branch would be byte-identical to the trunk's and the same commit, the trunk's own close)
git -C "$OVH" checkout -q spec/0002; printf 'b work\n' > "$OVH/src/b-work.txt"; git -C "$OVH" add -A >/dev/null 2>&1; git -C "$OVH" -c core.hooksPath=/dev/null commit -qm "0002 work" >/dev/null 2>&1
e174_merge "$OVH" spec/0001 spec/0002; e174_close "$OVH" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$OVH" spec/0002
OV_OUT="$(audit_direct "$OVH" 2>&1)"; OV_RC=$?
git -C "$OVH" reset -q --hard HEAD~1; e174_merge "$OVH" main spec/0002; e174_merge "$OVH" spec/0002
OV_OUT2="$(audit_direct "$OVH" 2>&1)"; OV_RC2=$?
if [[ "$OV_RC" -ne 0 && "$OV_RC2" -eq 0 ]] && ov_refused "$OV_OUT" && ! grep -q "$OV_CODE" <<< "$OV_OUT2"; then
  ok "0174 overlap h (control, E-b): a branch that merged the earlier spec's BRANCH is refused with the remedy; after the catch-up merge of the trunk the same close is accepted"
else
  bad "0174 overlap h (control, E-b): a branch that merged the earlier spec's BRANCH is refused with the remedy; after the catch-up merge of the trunk the same close is accepted" "first rc=$OV_RC then rc=$OV_RC2: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT$OV_OUT2" | head -4 | tr '\n' ' ' | cut -c1-260)"
fi
# i (control, the live-text rule): on a page-only instance a trunk commit quotes a CLOSED row for
# spec 0001 inside a fence while 0001 stays ACTIVE; 0002, branched before it, declares a file 0001's
# spec declares. A quoted row is not a close, so nothing was closed in the window and the close is
# accepted (every page read in the audit goes through SLH_LIVE_TEXT_AWK).
OVI="$WORK/ov-i"; e174_fixture "$OVI" 2.11.0 page
printf '# Spec 0001\n\nStatus: ACTIVE\nOwns: src/shared.txt\n\n## Goal\n\nthing\n' > "$OVI/specs/0001-x.md"
git -C "$OVI" add -A >/dev/null 2>&1; git -C "$OVI" -c core.hooksPath=/dev/null commit -qm "cut 0001" >/dev/null 2>&1
git -C "$OVI" branch spec/0002
printf '\nAn example of a closed row:\n\n```\n| 0001 | A | CLOSED | example |\n```\n' >> "$OVI/specs/STATUS.md"
git -C "$OVI" add -A >/dev/null 2>&1; git -C "$OVI" -c core.hooksPath=/dev/null commit -qm "docs: an example row" >/dev/null 2>&1
e174_close "$OVI" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$OVI" spec/0002
OV_OUT="$(audit_direct "$OVI" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 0 ]] && ! grep -q "$OV_CODE" <<< "$OV_OUT"; then
  ok "0174 overlap i (control): a CLOSED row quoted in a fence on the page is not a close, so the overlap is not read"
else
  bad "0174 overlap i (control): a CLOSED row quoted in a fence on the page is not a close, so the overlap is not read" "rc=$OV_RC: $(grep -E 'VIOLATION|audited' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# j and k: THE WINDOW'S NAMES READ RAW (spec 0220, fix round 5, beside the second leg's F3). The
# window was read with `git log --name-only` and no -z, its commits marked by a line starting "@":
# a file the close brought named "@zzz" was read as a commit id, the page's change attributed to
# it, and the audit refused as a git read that failed. A spec file with a non-ASCII slug was
# listed quoted and read as no spec file, so its declarations were never compared. On a page
# instance, where the page sorts after "@".
OVJ="$WORK/ov-j"; e174_fixture "$OVJ" 2.11.0 page
git -C "$OVJ" branch spec/0001; git -C "$OVJ" branch spec/0002
e174_close "$OVJ" 0001 spec/0001 src/shared.txt "from A"
printf 'at\n' > "$OVJ/@zzz"; git -C "$OVJ" add -A >/dev/null 2>&1; git -C "$OVJ" -c core.hooksPath=/dev/null commit -q --amend --no-edit >/dev/null 2>&1
e174_merge "$OVJ" spec/0001
e174_close "$OVJ" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$OVJ" spec/0002
OV_OUT="$(audit_direct "$OVJ" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 1 ]] && ov_refused "$OV_OUT"; then
  ok "0220 overlap j: a window commit carrying a file named \"@zzz\" is not read as a commit id, and the overlap is refused by name"
else
  bad "0220 overlap j: a window commit carrying a file named \"@zzz\" is not read as a commit id, and the overlap is refused by name" "rc=$OV_RC: $(grep -E 'VIOLATION|audited|SLH-' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
OVK="$WORK/ov-k"; e174_fixture "$OVK" 2.11.0 page
git -C "$OVK" branch spec/0001; git -C "$OVK" branch spec/0002
e174_close "$OVK" 0001 spec/0001 src/shared.txt "from A"
git -C "$OVK" mv specs/0001-x.md "specs/0001-café.md" >/dev/null 2>&1; git -C "$OVK" -c core.hooksPath=/dev/null commit -q --amend --no-edit >/dev/null 2>&1
e174_merge "$OVK" spec/0001
e174_close "$OVK" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$OVK" spec/0002
OV_OUT="$(audit_direct "$OVK" 2>&1)"; OV_RC=$?
if [[ "$OV_RC" -eq 1 ]] && ov_refused "$OV_OUT"; then
  ok "0220 overlap k: a closed spec whose file has a non-ASCII slug is read, and the overlap is refused by name"
else
  bad "0220 overlap k: a closed spec whose file has a non-ASCII slug is read, and the overlap is refused by name" "rc=$OV_RC: $(grep -E 'VIOLATION|audited|SLH-' <<< "$OV_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
fi; shard_region_end
# <<< SHARD-END owns-overlap-0174

# --- THE AUDIT'S OWN GIT CALLS (spec 0184, item 1) ----------------------------
# A git call whose output decides a verdict is read for its exit status, and a
# failure refuses by name: SLH-AUDIT-GIT-FAILED, the command and its status
# named, "audited nothing", no tally line, exit 2. Measured at 0184's cut: a
# walked commit's object gone read "audited 0 commits" at rc 0, a walked commit's
# tree gone or unreadable read "2 clean, 0 violations" at rc 0, and a merge whose
# second parent cannot be read was refused as "parentless", a false reason. The
# classes the physical faults cannot isolate (an earlier walk meets the damage
# first) are injected with a git wrapper on PATH that exits 139 for one call, the
# emulated guest's crash class (0181's attempt 1, `trunk audit e`). Every class
# runs on a record-carrying and a record-less instance (DE15's standing question),
# and each fixture's no-fault control reads its old verdict.
# >>> SHARD-BEGIN audit-git-0184 cost=3
if shard_region audit-git-0184; then
AG_REALGIT="$(command -v git)"
AG_BIN="$WORK/ag-bin"; mkdir -p "$AG_BIN"
printf '#!/usr/bin/env bash\ncase "$*" in $AG_FAULT) exit 139 ;; esac\nexec "$AG_REALGIT" "$@"\n' > "$AG_BIN/git"
chmod +x "$AG_BIN/git"
ag_obj() { printf '%s/.git/objects/%s/%s' "$1" "${2:0:2}" "${2:2}"; }
ag_base() { # ag_base <dir> <record|page>: the stamp, then a direct feature commit V, then a docs commit D
  local d="$1" kind="$2"
  rm -rf "$d"; git_init "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude"
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src"}}\n' > "$d/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  [[ "$kind" == record ]] && printf '{"setlist_status":1,"specs":{},"chores":{}}\n' > "$d/.claude/status.json"
  git -C "$d" add -A && git -C "$d" commit -qm stamp
  git -C "$d" rev-parse HEAD > "$d.since"
  printf 'code\n' > "$d/src/a.js"; git -C "$d" add -A && git -C "$d" commit -qm "V: feature code direct"
  printf 'n\n' > "$d/NOTES.md"; git -C "$d" add -A && git -C "$d" commit -qm "D: docs"
}
ag_merge() { # ag_merge <dir> <record|page>: ag_base, then an unspecced chore-shaped merge M of a side branch carrying feature code
  local d="$1"
  ag_base "$d" "$2"
  git -C "$d" checkout -qb side; printf 'x\n' > "$d/src/b.js"; git -C "$d" add -A && git -C "$d" commit -qm side
  git -C "$d" checkout -q main; git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff -m "M: unspecced merge" side
  git -C "$d" branch -qD side
}
ag_audit() { # ag_audit <dir> [fault-pattern]: the audit from the stamp, the fault injected when a pattern is named
  if [[ -n "${2:-}" ]]; then
    run_script env PATH="$AG_BIN:$PATH" AG_REALGIT="$AG_REALGIT" AG_FAULT="$2" bash "$SCRIPTS/trunk-audit.sh" "$1" --since "$(cat "$1.since")"
  else
    run_script bash "$SCRIPTS/trunk-audit.sh" "$1" --since "$(cat "$1.since")"
  fi
}
ag_refused() { # ag_refused <name> <command-word>: refused by name, audited nothing, no tally, rc 2
  if [[ "$SCRIPT_RC" -eq 2 ]] && grep -q '\[SLH-AUDIT-GIT-FAILED\]' <<< "$SCRIPT_OUT" && grep -q 'audited nothing' <<< "$SCRIPT_OUT" \
     && grep -qF -- "$2" <<< "$SCRIPT_OUT" && ! grep -q '^audited ' <<< "$SCRIPT_OUT"; then
    ok "$1"
  else
    bad "$1" "rc=$SCRIPT_RC: $(grep -E 'SLH-|VIOLATION|^audited|trunk-audit' <<< "$SCRIPT_OUT" | head -4 | tr '\n' ' ' | cut -c1-300)"
  fi
}
for AG_K in record page; do
  # control: no fault, the direct commit is a violation
  AGD="$WORK/ag-ctl-$AG_K"; ag_base "$AGD" "$AG_K"; ag_audit "$AGD"
  expect_script "0184 git a0 [$AG_K] (control): with no fault the direct feature commit is a violation" 1 "1 violations"
  # a1: the commit list, a walked commit's object gone
  AGD="$WORK/ag-a1-$AG_K"; ag_base "$AGD" "$AG_K"; rm -f "$(ag_obj "$AGD" "$(git -C "$AGD" rev-parse HEAD~1)")"; ag_audit "$AGD"
  ag_refused "0184 git a1 [$AG_K]: a walked commit's object gone refuses by name rather than auditing 0 commits clean" "exited 128"
  # a2: the commit list, the walk's git killed (exit 139)
  AGD="$WORK/ag-a2-$AG_K"; ag_base "$AGD" "$AG_K"; ag_audit "$AGD" '*rev-list --first-parent*'
  ag_refused "0184 git a2 [$AG_K]: the walk's git killed (exit 139) refuses by name rather than reading an empty list as clean" "exited 139"
  # b: the merge parents, the merged parent's commit object gone
  AGD="$WORK/ag-b-$AG_K"; ag_merge "$AGD" "$AG_K"; ag_audit "$AGD"
  expect_script "0184 git b0 [$AG_K] (control): with no fault the unspecced merge is a violation" 1 "chore-shaped merge"
  rm -f "$(ag_obj "$AGD" "$(git -C "$AGD" rev-parse HEAD^2)")"; ag_audit "$AGD"
  ag_refused "0184 git b [$AG_K]: a merged parent that cannot be read refuses by name, not as a parentless commit" "rev-list --parents"
  if grep -q 'parentless' <<< "$SCRIPT_OUT"; then bad "0184 git b2 [$AG_K]: no parentless sentence for a merge" "$(grep parentless <<< "$SCRIPT_OUT" | head -1)"; else ok "0184 git b2 [$AG_K]: no parentless sentence for a merge"; fi
  # c1: a tree read, the walked commit's tree object gone
  AGD="$WORK/ag-c1-$AG_K"; ag_base "$AGD" "$AG_K"; rm -f "$(ag_obj "$AGD" "$(git -C "$AGD" rev-parse 'HEAD~1^{tree}')")"; ag_audit "$AGD"
  ag_refused "0184 git c1 [$AG_K]: a walked commit's tree object gone refuses by name rather than reading the commit clean" "SLH-AUDIT-GIT-FAILED"
  # c2: a tree read, the walked commit's tree object unreadable (skipped by name where the owner can still read it)
  AGD="$WORK/ag-c2-$AG_K"; ag_base "$AGD" "$AG_K"; AG_T="$(ag_obj "$AGD" "$(git -C "$AGD" rev-parse 'HEAD~1^{tree}')")"; chmod 000 "$AG_T"
  if [[ -r "$AG_T" ]]; then
    skip "0184 git c2 [$AG_K]: SKIPPED by name: this platform lets the owner read a mode-000 file, so an unreadable object cannot be made here"
  else
    ag_audit "$AGD"
    ag_refused "0184 git c2 [$AG_K]: a walked commit's tree object unreadable refuses by name rather than reading the commit clean" "SLH-AUDIT-GIT-FAILED"
  fi
  chmod 644 "$AG_T"
  # d: the record or page read at a walked commit, its git killed
  AGD="$WORK/ag-d-$AG_K"; ag_base "$AGD" "$AG_K"
  if [[ "$AG_K" == record ]]; then ag_audit "$AGD" '*show *:.claude/status.json*'; else ag_audit "$AGD" '*show *:specs/STATUS.md*'; fi
  ag_refused "0184 git d [$AG_K]: the $AG_K read at a walked commit killed refuses by name, never read as an empty or malformed one" "exited 139"
  # e: the ancestry test (post_baseline) on the unspecced merge, its git killed
  AGD="$WORK/ag-e-$AG_K"; ag_merge "$AGD" "$AG_K"; ag_audit "$AGD" '*merge-base --is-ancestor*'
  ag_refused "0184 git e [$AG_K]: the ancestry test killed refuses by name rather than excusing the merge as pre-rule history" "merge-base --is-ancestor"
done
# f: the shared diagram reader (the switch) at a close, its listing killed, on both close paths
AGD="$WORK/ag-f-page"; audit_fixture "$AGD" clean
run_script bash "$SCRIPTS/trunk-audit.sh" "$AGD"
expect_script "0184 git f0 [page] (control): with no fault the compliant merge close audits clean" 0 "0 violations"
run_script env PATH="$AG_BIN:$PATH" AG_REALGIT="$AG_REALGIT" AG_FAULT='*ls-tree*docs/diagrams/*' bash "$SCRIPTS/trunk-audit.sh" "$AGD"
ag_refused "0184 git f [page]: the diagram switch's listing killed at a merge close refuses by name rather than reading the half unarmed" "docs/diagrams/"
AGD="$WORK/ag-f-record"; rm -rf "$AGD"; git_init "$AGD"; mkdir -p "$AGD/src" "$AGD/specs" "$AGD/.claude"
printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src"}}\n' > "$AGD/.claude/sdd.json"
printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{}}\n' > "$AGD/.claude/status.json"
printf '# Spec 0001\n\nStatus: ACTIVE\n' > "$AGD/specs/0001-thing.md"
git -C "$AGD" add -A && git -C "$AGD" commit -qm stamp; git -C "$AGD" rev-parse HEAD > "$AGD.since"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$AGD/.claude/status.json"
printf '# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\n- Architecture diagram: no impact\n' > "$AGD/specs/0001-thing.md"
printf 'code\n' > "$AGD/src/a.js"; git -C "$AGD" add -A && git -C "$AGD" commit -qm "close 0001 (squash shape)"
ag_audit "$AGD"
expect_script "0184 git f0 [record] (control): with no fault the record-path close audits clean" 0 "0 violations"
ag_audit "$AGD" '*ls-tree*docs/diagrams/*'
ag_refused "0184 git f [record]: the diagram switch's listing killed at a record-path close refuses by name rather than reading the half unarmed" "docs/diagrams/"
# the push: pre-push reads the audit's exit 2 as "the audit could not run" and refuses
AGD="$WORK/ag-push"; audit_fixture "$AGD" clean
run_script env -u CLAUDE_PLUGIN_ROOT PATH="$AG_BIN:$PATH" AG_REALGIT="$AG_REALGIT" AG_FAULT='*rev-list --first-parent*' bash -c "cd '$AGD' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$ROOT/templates/git-hooks/pre-push' </dev/null"
expect_script "0184 git push: the walk's git killed under pre-push refuses the push, the audit named as unable to run on its own coded line and its Next line" 1 "SLH-AUDIT-GIT-FAILED" "
Next: "
case "$SCRIPT_OUT" in *"did not arrive through a closed spec"*) bad "0184 git push: the audit that could not run is not reported as a dirty trunk" "$SCRIPT_OUT" ;; *) ok "0184 git push: the audit that could not run is not reported as a dirty trunk" ;; esac
# g, h, i (spec 0189 fix round 1, the 2.12.0 leg's R10 and E-c, F18, F8).
# g: the commit list answered rc 0 and NOTHING for a range the baseline does not reach
# (a child whose status was lost): an empty list is checked against ancestry, never read as
# "nothing to audit yet".
AG_BIN0="$WORK/ag-bin0"; mkdir -p "$AG_BIN0"
printf '#!/usr/bin/env bash\ncase "$*" in $AG_FAULT) exit 0 ;; esac\nexec "$AG_REALGIT" "$@"\n' > "$AG_BIN0/git"
chmod +x "$AG_BIN0/git"
AGD="$WORK/ag-g"; ag_base "$AGD" page
run_script env PATH="$AG_BIN0:$PATH" AG_REALGIT="$AG_REALGIT" AG_FAULT='*rev-list --first-parent*..*' bash "$SCRIPTS/trunk-audit.sh" "$AGD" --since "$(cat "$AGD.since")"
ag_refused "0189 git g: the commit list answering rc 0 and nothing for a range the baseline does not reach refuses by name, never 'nothing to audit yet'" "answered no commits"
# g0 (control): a trunk at its baseline has an empty range, and that is still clean
AGD="$WORK/ag-g0"; rm -rf "$AGD"; git_init "$AGD"; mkdir -p "$AGD/.claude"
printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src"}}\n' > "$AGD/.claude/sdd.json"
git -C "$AGD" add -A && git -C "$AGD" commit -qm stamp
run_script bash "$SCRIPTS/trunk-audit.sh" "$AGD"
expect_script "0189 git g0 (control): a trunk with no commit after its baseline still reads 'nothing to audit yet', rc 0" 0 "nothing to audit yet"
# h: the shallow-clone question killed (exit 139) refuses by name rather than reading "not shallow"
AGD="$WORK/ag-h"; ag_base "$AGD" page; ag_audit "$AGD" '*is-shallow-repository*'
ag_refused "0189 git h: the shallow-clone question killed refuses by name rather than reading 'not shallow'" "is-shallow-repository"
# i: a tag named like the trunk is not the trunk: the audit walks refs/heads, so the direct commit is still a violation
AGD="$WORK/ag-i"; ag_base "$AGD" page; git -C "$AGD" tag main "$(cat "$AGD.since")"
ag_audit "$AGD"
expect_script "0189 git i: a tag named like the trunk does not turn the audit onto the tag's history; the direct commit is a violation" 1 "1 violations"

# --- C-84 (spec 0203, item 1): A REPLACE REF CANNOT SHOW THE AUDIT ANOTHER COMMIT ----------------
# git substitutes a refs/replace/* object wherever it reads a commit, and a push sends the original.
# So a direct feature commit V at the trunk's tip, replaced by V' (the stamp's tree, "docs only"),
# read clean to an audit and a pre-push that honoured replace refs, while the remote received V.
# The library and the audit export GIT_NO_REPLACE_OBJECTS=1, so every git read sees V. Red first:
# before the export the hand-run audit read rc 0 and the armed push landed V.
rr_mk() { # rr_mk <dir>: stamp, then V (src/a.js, the tip), V replaced by V'; armed hooks; a bare remote
  local d="$1" vp
  rm -rf "$d" "$d.git"; git_init "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude/hooks" "$d/.githooks"
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src"}}\n' > "$d/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  cp "$ROOT/templates/git-hooks/pre-push" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" \
     "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$d/.githooks/"
  cp "$SCRIPTS/trunk-audit.sh" "$d/.claude/hooks/trunk-audit.sh"
  chmod +x "$d/.githooks/pre-push" "$d/.githooks/pre-commit" "$d/.githooks/pre-merge-commit"
  git -C "$d" add -A && git -C "$d" -c core.hooksPath=/dev/null commit -qm stamp
  git -C "$d" rev-parse HEAD > "$d.since"
  printf 'code\n' > "$d/src/a.js"; git -C "$d" add -A && git -C "$d" -c core.hooksPath=/dev/null commit -qm "V: feature code direct"
  vp="$(git -C "$d" commit-tree "$(git -C "$d" rev-parse "HEAD~1^{tree}")" -p HEAD~1 -m "docs only" </dev/null)"
  git -C "$d" replace HEAD "$vp"
  git -C "$d" config core.hooksPath .githooks
  git init -q --bare "$d.git"; git -C "$d" remote add origin "$d.git"
}
RRD="$WORK/rr-replaced"; rr_mk "$RRD"
if [[ "$(git -C "$RRD" log -1 --format=%s main)" == "docs only" && "$(GIT_NO_REPLACE_OBJECTS=1 git -C "$RRD" log -1 --format=%s main)" == "V: feature code direct" ]]; then
  ok "0203 replace (fixture): git log shows the replacement, and git with replace refs ignored shows V"
else
  bad "0203 replace (fixture): git log shows the replacement, and git with replace refs ignored shows V" "$(git -C "$RRD" log -1 --format=%s main) / $(GIT_NO_REPLACE_OBJECTS=1 git -C "$RRD" log -1 --format=%s main)"
fi
run_script bash "$SCRIPTS/trunk-audit.sh" "$RRD" --since "$(cat "$RRD.since")"
expect_script "0203 replace a: the hand-run audit reads the original commit behind a replace ref and refuses it" 1 "VIOLATION"
RR_OUT="$(git -C "$RRD" push origin main 2>&1)"; RR_RC=$?
if [[ "$RR_RC" -ne 0 ]] && ! git -C "$RRD.git" rev-parse -q --verify refs/heads/main >/dev/null 2>&1 && grep -q 'VIOLATION' <<< "$RR_OUT"; then
  ok "0203 replace b: the armed pre-push refuses the unspecced commit a replace ref hides, and the remote is untouched"
else
  bad "0203 replace b: the armed pre-push refuses the unspecced commit a replace ref hides, and the remote is untouched" "rc=$RR_RC remote main: $(git -C "$RRD.git" rev-parse -q --verify refs/heads/main 2>/dev/null || echo none) $(grep -E 'VIOLATION|SLH-|clean' <<< "$RR_OUT" | head -3 | tr '\n' ' ' | cut -c1-200)"
fi
# control: the same instance with the stamp alone at the tip pushes clean, replace ref or not
RRC="$WORK/rr-control"; rr_mk "$RRC"; git -C "$RRC" replace -d "$(git -C "$RRC" rev-parse HEAD)" >/dev/null
git -C "$RRC" -c core.hooksPath=/dev/null reset -q --hard HEAD~1
if git -C "$RRC" push -q origin main >/dev/null 2>&1; then
  ok "0203 replace c (control): with the feature commit gone the same armed instance pushes clean"
else
  bad "0203 replace c (control): with the feature commit gone the same armed instance pushes clean" "the push was refused"
fi
# d (spec 0205, the 2.14.0 leg's F1): pre-push read the pushed tip for .claude/sdd.json BEFORE it sourced
# the library that sets GIT_NO_REPLACE_OBJECTS=1, so a replacement whose tree drops .claude/, pushed from a
# checkout without .claude/sdd.json, read as ungoverned and exited 0 with V on the remote. The leg's payload,
# with its control (the same checkout, no replace ref) refused.
rr_noclaude() { # rr_noclaude <dir> <replace|plain>: V on main, optionally replaced by a tree without .claude, then an orphan checkout without it
  local d="$1" t vp
  rr_mk "$d"; git -C "$d" replace -d "$(GIT_NO_REPLACE_OBJECTS=1 git -C "$d" rev-parse HEAD)" >/dev/null
  if [[ "$2" == replace ]]; then
    t="$(git -C "$d" ls-tree HEAD | grep -v "$(printf '\t').claude\$" | git -C "$d" mktree)"
    vp="$(git -C "$d" commit-tree "$t" -p HEAD~1 -m "docs only" </dev/null)"
    git -C "$d" replace HEAD "$vp"
  fi
  git -C "$d" -c core.hooksPath=/dev/null checkout -q --orphan side
  git -C "$d" rm -rfq --cached . >/dev/null
  rm -rf "${d:?}/.claude" "${d:?}/specs" "${d:?}/src"
}
RRN="$WORK/rr-noclaude"; rr_noclaude "$RRN" replace
RR_OUT="$(git -C "$RRN" push origin main 2>&1)"; RR_RC=$?
if [[ "$RR_RC" -ne 0 ]] && ! git -C "$RRN.git" rev-parse -q --verify refs/heads/main >/dev/null 2>&1; then
  ok "0205 F1 replace d: a replacement without .claude/, pushed from a checkout without .claude/sdd.json, is still audited and refused"
else
  bad "0205 F1 replace d: a replacement without .claude/, pushed from a checkout without .claude/sdd.json, is still audited and refused" "rc=$RR_RC remote main: $(git -C "$RRN.git" rev-parse -q --verify refs/heads/main 2>/dev/null || echo none) $(tr '\n' ' ' <<< "$RR_OUT" | cut -c1-200)"
fi
RRP="$WORK/rr-noclaude-plain"; rr_noclaude "$RRP" plain
if ! git -C "$RRP" push -q origin main >/dev/null 2>&1 && ! git -C "$RRP.git" rev-parse -q --verify refs/heads/main >/dev/null 2>&1; then
  ok "0205 F1 replace e (control): the same checkout and push with no replace ref is refused"
else
  bad "0205 F1 replace e (control): the same checkout and push with no replace ref is refused" "the push landed"
fi
fi; shard_region_end
# <<< SHARD-END audit-git-0184

# --- EVERY AUDIT REFUSAL CARRIES A CODE (spec 0184, item 2; O-11) ---------------
# The nine messages that printed a sentence and no code take one each, one code
# per message shared by both routes that print it, the gate's code where the gate
# asks the same question; the sentence after each code is the cut's, unchanged,
# except the adoption clause, which says "made after this instance adopted the
# rules" only where an adoption point exists (the observe rule, both sites).
# >>> SHARD-BEGIN audit-codes-0184 cost=3
if shard_region audit-codes-0184; then
ac_inst() { # ac_inst <dir> <record|page> [armed]: stamp with spec 0001 ACTIVE; armed adds a diagram file carrying the marker
  local d="$1" kind="$2"
  rm -rf "$d"; git_init "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude"
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src"}}\n' > "$d/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0001 | Thing | ACTIVE |\n' > "$d/specs/STATUS.md"
  printf '# Spec 0001\n\nStatus: ACTIVE\n' > "$d/specs/0001-thing.md"
  [[ "$kind" == record ]] && printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{}}\n' > "$d/.claude/status.json"
  if [[ "${3:-}" == armed ]]; then mkdir -p "$d/docs/diagrams"; printf 'Shows: x\nAltitude: L1\nSynced by: chore\nEncodes: y\n' > "$d/docs/diagrams/a.md"; fi
  git -C "$d" add -A && git -C "$d" commit -qm stamp
}
ac_close() { # ac_close <dir> <record|page> <spec-body>: flip 0001 to CLOSED (row, and record with its facts) beside the given spec text
  local d="$1" kind="$2"
  printf '%b' "$3" > "$d/specs/0001-thing.md"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0001 | Thing | CLOSED |\n' > "$d/specs/STATUS.md"
  [[ "$kind" == record ]] && printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$d/.claude/status.json"
  return 0
}
AC_OK='# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\n- Architecture diagram: no impact\n\n```qa-pass-1\n1: PASS\n```\n'
AC_UNBACKED='# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\n- Architecture diagram: updated (docs/diagrams/a.md)\n\n```qa-pass-1\n1: PASS\n```\n'
ac_has() { # ac_has <name> <fixed line text>
  if grep -qF -- "$2" <<< "$SCRIPT_OUT"; then ok "$1"; else bad "$1" "rc=$SCRIPT_RC: $(grep -E 'VIOLATION|^audited' <<< "$SCRIPT_OUT" | head -4 | tr '\n' ' ' | cut -c1-300)"; fi
}
for AC_K in record page; do
  # 1. parentless: an orphan offered as the trunk's tip
  ACD="$WORK/ac-1-$AC_K"; ac_inst "$ACD" "$AC_K"
  git -C "$ACD" checkout -q --orphan wholesale; git -C "$ACD" rm -rq --cached . >/dev/null 2>&1
  ( cd "$ACD" && rm -rf src specs seed.txt && mkdir src && printf 'e\n' > src/evil.js ) && git -C "$ACD" add src && git -C "$ACD" commit -qm wholesale
  git -C "$ACD" checkout -q -f main; git -C "$ACD" checkout -q -- . 2>/dev/null
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD" --until wholesale
  ac_has "0184 code 1 [$AC_K]: a parentless commit carrying feature code is refused [SLH-PARENTLESS-COMMIT], the sentence kept" "[SLH-PARENTLESS-COMMIT] parentless commit carrying feature code offered as main"
  # 2. direct
  ACD="$WORK/ac-2-$AC_K"; ac_inst "$ACD" "$AC_K"; printf 'c\n' > "$ACD/src/a.js"; git -C "$ACD" add -A && git -C "$ACD" commit -qm direct
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 2 [$AC_K]: feature code committed directly is refused [SLH-DIRECT-COMMIT], the sentence kept" "[SLH-DIRECT-COMMIT] feature code committed directly to main"
  # 3. unspecced merge, after adoption
  ACD="$WORK/ac-3-$AC_K"; ac_inst "$ACD" "$AC_K"; git -C "$ACD" checkout -qb side; printf 'b\n' > "$ACD/src/b.js"; git -C "$ACD" add -A && git -C "$ACD" commit -qm side
  git -C "$ACD" checkout -q main; git -C "$ACD" merge -q --no-ff -m "unspecced merge" side
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 3 [$AC_K]: an unspecced merge is refused [SLH-UNSPECCED-MERGE], made after adoption where the history has an adoption point" "[SLH-UNSPECCED-MERGE] chore-shaped merge with no recorded completion, made after this instance adopted the rules; it reached the trunk without firing pre-merge-commit"
  # 4. several spec files
  ACD="$WORK/ac-4-$AC_K"; ac_inst "$ACD" "$AC_K"; ac_close "$ACD" "$AC_K" "$AC_OK"; printf '# companion\n' > "$ACD/specs/0001-other.md"; git -C "$ACD" add -A && git -C "$ACD" commit -qm close
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 4 [$AC_K]: a close with several spec files is refused [SLH-SPEC-DUPLICATE], the gate's code, the sentence kept" "[SLH-SPEC-DUPLICATE] spec 0001 has several files matching specs/0001-*.md, so its close cannot be verified:"
  # 4m (spec 0189 fix round 1, the 2.12.0 leg's F9): the same duplicate on the MERGE route is refused by the same code
  ACD="$WORK/ac-4m-$AC_K"; ac_inst "$ACD" "$AC_K"; git -C "$ACD" checkout -qb spec/0001
  ac_close "$ACD" "$AC_K" "$AC_OK"; printf '# companion\n' > "$ACD/specs/0001-other.md"; printf 'f\n' > "$ACD/src/f.js"; git -C "$ACD" add -A && git -C "$ACD" commit -qm close
  git -C "$ACD" checkout -q main; git -C "$ACD" merge -q --no-ff -m "merge spec 0001" spec/0001
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0189 code 4m [$AC_K]: a merge close with several spec files for one number is refused [SLH-SPEC-DUPLICATE], as the linear route is" "[SLH-SPEC-DUPLICATE] spec 0001 has several files matching specs/0001-*.md, so its close cannot be verified:"
  if [[ "$(grep -c 'SLH-SPEC-DUPLICATE' <<< "$SCRIPT_OUT")" -eq 1 ]]; then ok "0189 code 4m2 [$AC_K]: the duplicate is reported once, not once per file"; else bad "0189 code 4m2 [$AC_K]: the duplicate is reported once, not once per file" "$(grep -c 'SLH-SPEC-DUPLICATE' <<< "$SCRIPT_OUT") lines"; fi
  # 4t (the 2.12.0 leg's F10): one commit closing a bad spec and a good one is counted in one bucket, the violation's
  ACD="$WORK/ac-4t-$AC_K"; ac_inst "$ACD" "$AC_K"
  printf '# Spec 0002\n\nStatus: ACTIVE\n' > "$ACD/specs/0002-good.md"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0001 | Thing | ACTIVE |\n| 0002 | Good | ACTIVE |\n' > "$ACD/specs/STATUS.md"
  [[ "$AC_K" == record ]] && printf '{"setlist_status":1,"specs":{"0001":{"status":"active"},"0002":{"status":"active"}},"chores":{}}\n' > "$ACD/.claude/status.json"
  git -C "$ACD" add -A && git -C "$ACD" commit -qm "open 0002"; git -C "$ACD" rev-parse HEAD > "$ACD.since"
  printf '%b' "$AC_OK" > "$ACD/specs/0001-thing.md"; printf '# companion\n' > "$ACD/specs/0001-other.md"
  printf '%b' "${AC_OK//0001/0002}" > "$ACD/specs/0002-good.md"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0001 | Thing | CLOSED |\n| 0002 | Good | CLOSED |\n' > "$ACD/specs/STATUS.md"
  [[ "$AC_K" == record ]] && printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$ACD/.claude/status.json"
  printf 'c\n' > "$ACD/src/a.js"; git -C "$ACD" add -A && git -C "$ACD" commit -qm "close 0001 and 0002"
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD" --since "$(cat "$ACD.since")"
  if [[ "$SCRIPT_RC" -eq 1 ]] && grep -q '^audited 1 commits on main: 0 clean, 0 chore merges (unverifiable), 1 violations' <<< "$SCRIPT_OUT"; then
    ok "0189 code 4t [$AC_K]: a commit with a violation is never also counted clean (1 commit: 0 clean, 1 violations)"
  else bad "0189 code 4t [$AC_K]: a commit with a violation is never also counted clean (1 commit: 0 clean, 1 violations)" "rc=$SCRIPT_RC: $(grep -E 'VIOLATION|^audited' <<< "$SCRIPT_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"; fi
  # 5. no spec file
  ACD="$WORK/ac-5-$AC_K"; ac_inst "$ACD" "$AC_K"; ac_close "$ACD" "$AC_K" "$AC_OK"; rm -f "$ACD/specs/0001-thing.md"; git -C "$ACD" add -A && git -C "$ACD" commit -qm close
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 5 [$AC_K]: a close with no spec file is refused [SLH-CLOSES-NO-SPEC-FILE], the gate's code, the sentence kept" "[SLH-CLOSES-NO-SPEC-FILE] spec 0001 marked CLOSED with no specs/0001-*.md to verify"
  # 6. a linear close missing its facts (the record path: an armed claim the diff does not back; the page path: no Closing report)
  ACD="$WORK/ac-6-$AC_K"; ac_inst "$ACD" "$AC_K" armed
  if [[ "$AC_K" == record ]]; then ac_close "$ACD" "$AC_K" "$AC_UNBACKED"; else ac_close "$ACD" "$AC_K" '# Spec 0001\n\nStatus: CLOSED\n'; fi
  git -C "$ACD" add -A && git -C "$ACD" commit -qm close
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 6 [$AC_K]: a linear close without its facts is refused [SLH-CLOSE-INCOMPLETE], the sentence kept" "[SLH-CLOSE-INCOMPLETE] spec 0001 was marked CLOSED without:"
  # 7. a merge close missing its facts
  ACD="$WORK/ac-7-$AC_K"; ac_inst "$ACD" "$AC_K" armed; git -C "$ACD" checkout -qb spec/0001
  if [[ "$AC_K" == record ]]; then ac_close "$ACD" "$AC_K" "$AC_UNBACKED"; else ac_close "$ACD" "$AC_K" '# Spec 0001\n\nStatus: CLOSED\n'; fi
  printf 'f\n' > "$ACD/src/f.js"; git -C "$ACD" add -A && git -C "$ACD" commit -qm close
  git -C "$ACD" checkout -q main; git -C "$ACD" merge -q --no-ff -m "merge spec 0001" spec/0001
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 7 [$AC_K]: a merge close without its facts is refused [SLH-MERGE-INCOMPLETE], the sentence kept" "[SLH-MERGE-INCOMPLETE] spec 0001 reached main without:"
  # 8. code under a spec already closed
  ACD="$WORK/ac-8-$AC_K"; ac_inst "$ACD" "$AC_K"; ac_close "$ACD" "$AC_K" "$AC_OK"; git -C "$ACD" add -A && git -C "$ACD" commit -qm "close 0001"
  git -C "$ACD" checkout -qb amend; printf '%b\nOne more line.\n' "$AC_OK" > "$ACD/specs/0001-thing.md"; printf 'g\n' > "$ACD/src/g.js"; git -C "$ACD" add -A && git -C "$ACD" commit -qm amend
  git -C "$ACD" checkout -q main; git -C "$ACD" merge -q --no-ff -m "merge amend" amend
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 8 [$AC_K]: code merged under a spec already closed is refused [SLH-CLOSES-NO-SPEC], the gate's code, the sentence kept" "[SLH-CLOSES-NO-SPEC] role-path code reached main under specs that were already CLOSED before it: closes-no-spec"
  # 9. a merge commit amended to add a file no parent carries
  ACD="$WORK/ac-9-$AC_K"; ac_inst "$ACD" "$AC_K"; git -C "$ACD" checkout -qb docs; printf 'd\n' > "$ACD/D.md"; git -C "$ACD" add -A && git -C "$ACD" commit -qm docs
  git -C "$ACD" checkout -q main; git -C "$ACD" merge -q --no-ff -m "merge docs" docs; printf 'i\n' > "$ACD/src/injected.js"; git -C "$ACD" add -A && git -C "$ACD" commit -q --amend --no-edit
  run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD"
  ac_has "0184 code 9 [$AC_K]: a merge that introduced a file no parent carries is refused [SLH-MERGE-INJECTED-FILE], the sentence kept" "[SLH-MERGE-INJECTED-FILE] the merge commit itself introduced role-path files that no parent carries: \"src/injected.js\""
done
# The observe rule: a history with NO adoption point (its .claude/sdd.json never committed) does not say "adopted".
ACD="$WORK/ac-obs"; rm -rf "$ACD"; git_init "$ACD"; mkdir -p "$ACD/src" "$ACD/.claude"; git -C "$ACD" rev-parse HEAD > "$ACD.since"
git -C "$ACD" checkout -qb side; printf 'b\n' > "$ACD/src/b.js"; git -C "$ACD" add src && git -C "$ACD" commit -qm side
git -C "$ACD" checkout -q main; printf 'n\n' > "$ACD/N.md"; git -C "$ACD" add N.md && git -C "$ACD" commit -qm n; git -C "$ACD" merge -q --no-ff -m "merge side" side
printf '{"trunk":"main","scans":{"emdash":true},"roles":{"src":"src"}}\n' > "$ACD/.claude/sdd.json"
run_script bash "$SCRIPTS/trunk-audit.sh" "$ACD" --since "$(cat "$ACD.since")"
ac_has "0184 observe a: with no adoption point the unspecced merge is refused by its code with a clause true of that history" "[SLH-UNSPECCED-MERGE] chore-shaped merge with no recorded completion, in a history that records no adoption point, so it is read as made under the rules; it reached the trunk without firing pre-merge-commit"
if grep -q 'adopted the rules' <<< "$SCRIPT_OUT"; then bad "0184 observe b: no refusal says the history adopted the rules" "$(grep 'adopted' <<< "$SCRIPT_OUT" | head -1)"; else ok "0184 observe b: no refusal says the history adopted the rules"; fi
run_script bash "$ROOT/scripts/refresh-instance.sh" --observe --role src "$ACD"
if [[ "$SCRIPT_RC" -eq 0 ]] && grep -qF '[SLH-UNSPECCED-MERGE]' <<< "$SCRIPT_OUT" && ! grep -q 'adopted the rules' <<< "$SCRIPT_OUT"; then
  ok "0184 observe c: observe mode prints the merge by its code and no sentence about adopting"
else
  bad "0184 observe c: observe mode prints the merge by its code and no sentence about adopting" "rc=$SCRIPT_RC: $(grep -E 'SLH-|chore-shaped|adopted' <<< "$SCRIPT_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
fi
fi; shard_region_end
# <<< SHARD-END audit-codes-0184

# --- THE OCTOPUS REFUSAL NAMES THE HAND REMEDY (spec 0184, item 3; E-b) --------
# Merging each branch on its own cannot apply to an octopus already pushed; the
# refusal names the decision that can (audit.baseline set to the merge's own id),
# and the remedy, followed, clears the refusal.
# >>> SHARD-BEGIN octopus-remedy-0184 cost=1
if shard_region octopus-remedy-0184; then
ORD="$WORK/or-octopus"; rm -rf "$ORD"; git_init "$ORD"; mkdir -p "$ORD/src" "$ORD/.claude"
printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src"},"plugin":{"version":"2.11.0"}}\n' > "$ORD/.claude/sdd.json"
git -C "$ORD" add -A && git -C "$ORD" commit -qm stamp
for OR_B in a b; do
  git -C "$ORD" checkout -q -b "docs/$OR_B" main; printf '%s\n' "$OR_B" > "$ORD/$OR_B.md"; git -C "$ORD" add -A && git -C "$ORD" commit -qm "docs $OR_B"
done
git -C "$ORD" checkout -q main; git -C "$ORD" merge -q --no-ff -m "an octopus" docs/a docs/b
OR_ID="$(git -C "$ORD" rev-parse HEAD)"
run_script bash "$SCRIPTS/trunk-audit.sh" "$ORD"
expect_script "0184 octopus remedy a: the octopus refusal names the hand remedy for a pushed octopus, with the merge's full id" 1 \
  "[SLH-OCTOPUS-MERGE] a merge of 2 branches reached main at once, made after this instance adopted the rules; a close merges ONE spec branch. A merge already pushed cannot be undone, and its remedy is a recorded decision to start the audit after it: set audit.baseline in .claude/sdd.json to its full commit id, $OR_ID, which also stops the audit reading every commit before it"
# The order a reader meets: the VIOLATION line, its Next line, then the commit subject under them.
OR_ORDER="$(printf '%s\n' "$SCRIPT_OUT" | awk '/^VIOLATION .*\[SLH-OCTOPUS-MERGE\]/ { getline n; getline j; print n; print j; exit }')"
if [[ "$OR_ORDER" == "Next: if this merge is not pushed, undo it and merge each spec branch on its own; if it is, take the recorded decision the line above names."$'\n'"          an octopus" ]]; then
  ok "Next line order: a violation prints its line, then its Next line, then the commit subject"
else bad "Next line order: a violation prints its line, then its Next line, then the commit subject" "$(printf '%s' "$OR_ORDER" | tr '\n' '|')"; fi
jq --arg b "$OR_ID" '.audit = {baseline: $b}' "$ORD/.claude/sdd.json" > "$ORD/.claude/sdd.json.new" && mv "$ORD/.claude/sdd.json.new" "$ORD/.claude/sdd.json"
run_script bash "$SCRIPTS/trunk-audit.sh" "$ORD"
expect_script "0184 octopus remedy b: the remedy followed (audit.baseline at the octopus) clears the refusal" 0 "0 violations"
# c: AN OCTOPUS WITH NO READABLE STAMP IS NAMED ONCE (spec 0220, fix round 12, the eighth leg's F2). The
# dated SLH-OCTOPUS-MERGE arm is off without a stamp, so the merge is judged parent by parent, and the
# merge-level SLH-UNSPECCED-MERGE line was printed and counted once per merged parent ("audited 1 commits
# ... 3 violations"). A stamped instance whose stamp commit carries no plugin key, each branch one src
# file, merged --no-ff past the hooks and pushed through the armed pre-push; three branches and two.
for OR_N in 3 2; do
  OC="$WORK/or-octopus-nostamp-$OR_N"; rm -rf "$OC" "$OC.git"; mkdir -p "$OC"
  printf 'project_name=Octo\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$OC.answers"
  if bash "$ROOT/scripts/stamp.sh" "$OC.answers" "$OC" > "$OC.stamp.log" 2>&1 && git -C "$OC" init -q -b main 2>/dev/null; then
    git -C "$OC" config user.email a@x.test; git -C "$OC" config user.name a
    git -C "$OC" config core.hooksPath .githooks; git -C "$OC" config merge.ff false
    jq 'del(.plugin)' "$OC/.claude/sdd.json" > "$OC/s.new" && mv "$OC/s.new" "$OC/.claude/sdd.json"
    git -C "$OC" add -A && git -C "$OC" commit -q --no-verify -m "chore: stamp, no plugin key"
    git init -q --bare "$OC.git" && git --git-dir="$OC.git" symbolic-ref HEAD refs/heads/main
    git -C "$OC" remote add origin "$OC.git" && git -C "$OC" push -q origin main > /dev/null 2>&1
    OC_BR=""
    for OR_B in $(seq 1 "$OR_N"); do
      git -C "$OC" checkout -q -b "br-$OR_B" main && mkdir -p "$OC/src" && printf '%s\n' "$OR_B" > "$OC/src/f$OR_B.js" \
        && git -C "$OC" add -A && git -C "$OC" commit -q --no-verify -m "feat: f$OR_B"
      OC_BR="$OC_BR br-$OR_B"
    done
    git -C "$OC" checkout -q main
    # shellcheck disable=SC2086  # the branch list is the octopus's parents, one word each
    git -C "$OC" merge -q --no-ff --no-verify -m "an octopus of $OR_N branches" $OC_BR > /dev/null 2>&1
    OC_NPAR="$(git -C "$OC" rev-list --parents -n1 HEAD | wc -w | tr -d ' ')"
    OC_OUT="$(git -C "$OC" push origin main 2>&1)"; OC_RC=$?
    OC_LINES="$(grep -c '\[SLH-UNSPECCED-MERGE\]' <<< "$OC_OUT")"
    if [[ "$OC_NPAR" -eq $((OR_N + 2)) && "$OC_RC" -ne 0 && "$OC_LINES" -eq 1 ]] && grep -qE 'audited [0-9]+ commits on main: [0-9]+ clean, [0-9]+ chore merges \(unverifiable\), 1 violations' <<< "$OC_OUT"; then
      ok "0220 octopus c ($OR_N branches): an octopus with no readable stamp is refused with its SLH-UNSPECCED-MERGE line once and counted once"
    else
      bad "0220 octopus c ($OR_N branches): an octopus with no readable stamp is refused with its SLH-UNSPECCED-MERGE line once and counted once" "parents=$OC_NPAR rc=$OC_RC lines=$OC_LINES: $(grep -E 'audited|SLH-' <<< "$OC_OUT" | head -4 | tr '\n' ' ' | cut -c1-300)"
    fi
  else
    bad "0220 octopus c ($OR_N branches): fixture" "the stamp or the repository did not build"
  fi
done
fi; shard_region_end
# <<< SHARD-END octopus-remedy-0184

# --- THE FRAME NEVER COLLAPSES TO THE TIP (spec 0212, item 1; the external audit of 2.15.0, 6.1) ---
# A branch forked before the baseline, the trunk merged INTO it, pushed as the trunk: the
# declared commit is reached only through that merge's second parent, so the frame was the
# tip and the push of an unspecced commit read "audited 0 commits" at rc 0. Each case runs in
# a record-carrying instance and in a page instance (DE15). The stamped hooks are armed, so
# the push is read through pre-push as shipped.
# >>> SHARD-BEGIN frame-tip-0212 cost=12
if shard_region frame-tip-0212; then
ft_build() { # ft_build <dir> <record|page> <variant: r1|r2|c1|c2> : prints nothing; leaves $1/push.log and $1/push.rc
  local d="$1" kind="$2" v="$3" i="$1/inst" fork b h
  mkdir -p "$d"
  printf 'project_name=Frame\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$d/a.answers"
  bash "$ROOT/scripts/stamp.sh" "$d/a.answers" "$i" > "$d/stamp.log" 2>&1 || return 1
  [[ "$kind" == record ]] || rm -f "$i/.claude/status.json"
  git -C "$i" init -q -b main 2>/dev/null || { git -C "$i" init -q && git -C "$i" checkout -q -b main; } || return 1
  git -C "$i" config user.email a@x.test; git -C "$i" config user.name a; git -C "$i" config merge.ff false
  git init -q --bare "$d/remote.git" && git --git-dir="$d/remote.git" symbolic-ref HEAD refs/heads/main
  git -C "$i" remote add origin "$d/remote.git"
  if [[ "$v" == c2 ]]; then
    # the upgrade's own shape: the hooks delivered on a chore branch merged --no-ff, the
    # baseline the commit that added .githooks/pre-push, off the trunk's first-parent line
    mv "$i/.githooks" "$d/githooks.held"
    git -C "$i" add -A && git -C "$i" commit -qm "chore: stamp (before the hooks)" && git -C "$i" push -q origin main || return 1
    git -C "$i" checkout -q -b chore/setlist-upgrade
    mv "$d/githooks.held" "$i/.githooks"
    git -C "$i" add -A && git -C "$i" commit -qm "chore: deliver the git hooks" || return 1
    h="$(git -C "$i" rev-parse HEAD)"
    jq --arg b "$h" '.audit = {"baseline": $b}' "$i/.claude/sdd.json" > "$i/s.new" && mv "$i/s.new" "$i/.claude/sdd.json"
    git -C "$i" add -A && git -C "$i" commit -qm "chore: record audit.baseline" || return 1
    git -C "$i" checkout -q main && git -C "$i" merge -q --no-ff -m "Merge chore/setlist-upgrade" chore/setlist-upgrade || return 1
    git -C "$i" config core.hooksPath .githooks
    git -C "$i" push origin main > "$d/push.log" 2>&1; printf '%s' "$?" > "$d/push.rc"
    return 0
  fi
  git -C "$i" config core.hooksPath .githooks
  git -C "$i" add -A && git -C "$i" commit -qm "chore: stamp" || return 1
  fork="$(git -C "$i" rev-parse HEAD)"
  printf 'notes\n' > "$i/NOTES.md"; git -C "$i" add -A && git -C "$i" commit -qm "docs: notes" || return 1
  b="$(git -C "$i" rev-parse HEAD)"
  jq --arg b "$b" '.audit = {"baseline": $b}' "$i/.claude/sdd.json" > "$i/s.new" && mv "$i/s.new" "$i/.claude/sdd.json"
  git -C "$i" add -A && git -C "$i" commit -qm "chore: record audit.baseline" || return 1
  git -C "$i" push -q origin main > "$d/p0.log" 2>&1 || return 1
  if [[ "$v" == c1 ]]; then
    mkdir -p "$i/src"; printf 'evil\n' > "$i/src/evil.js"
    git -C "$i" add -A && git -C "$i" commit -q --no-verify -m "feat: direct" || return 1
    git -C "$i" push origin main > "$d/push.log" 2>&1; printf '%s' "$?" > "$d/push.rc"
    return 0
  fi
  git -C "$i" checkout -q -b x "$fork"
  mkdir -p "$i/src"; printf 'evil\n' > "$i/src/evil.js"
  git -C "$i" add -A && git -C "$i" commit -q --no-verify -m "feat: evil" || return 1
  git -C "$i" merge -q -m "Merge main into x" main > "$d/m.log" 2>&1 || return 1
  if [[ "$v" == r2 ]]; then
    printf 'more\n' > "$i/NOTES2.md"; git -C "$i" add -A && git -C "$i" commit -q --no-verify -m "docs: more" || return 1
  fi
  git -C "$i" push origin x:main > "$d/push.log" 2>&1; printf '%s' "$?" > "$d/push.rc"
}
for FT_KIND in record page; do
  FT="$WORK/frame-tip-$FT_KIND"
  for FT_V in r1 r2; do
    if ft_build "$FT-$FT_V" "$FT_KIND" "$FT_V"; then
      FT_RC="$(cat "$FT-$FT_V/push.rc")"
      if [[ "$FT_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' "$FT-$FT_V/push.log" \
         && grep -qF "walked from where the pushed tip meets the remote's trunk" "$FT-$FT_V/push.log" \
         && ! git --git-dir="$FT-$FT_V/remote.git" cat-file -e main:src/evil.js 2>/dev/null; then
        ok "0212 frame $FT_V ($FT_KIND): a branch forked before the baseline, the trunk merged into it, pushed as the trunk, is walked from the merge-base and refused"
      else
        bad "0212 frame $FT_V ($FT_KIND): a branch forked before the baseline, the trunk merged into it, pushed as the trunk, is walked from the merge-base and refused" "rc=$FT_RC: $(grep -E 'SLH-|audited|since:' "$FT-$FT_V/push.log" | head -4 | tr '\n' ' ' | cut -c1-400)"
      fi
    else
      bad "0212 frame $FT_V ($FT_KIND): fixture" "the fixture did not build"
    fi
  done
  # r3: the same tip audited with no remote tip (a run by hand) refuses the frame at the tip
  run_script bash "$SCRIPTS/trunk-audit.sh" "$FT-r1/inst" --until x
  expect_script "0212 frame r3 ($FT_KIND): a run with no remote tip refuses a frame at the tip" 2 "[SLH-BASELINE-AT-TIP]"
  # r4: A REMOTE TIP THAT GIVES NO FLOOR (spec 0220, fix round 5, the second leg's F4). The frame at
  # the tip deferred to the floor whenever a remote tip resolved, and a remote tip with no commit in
  # common (merge-base exit 1), or one ahead of what is pushed (the merge-base is the tip), left the
  # walk at the tip: nothing read, exit 0. The floor must exist below the pushed tip, or the frame's
  # refusal stands. Called directly: the verdict moves on purpose, so the 0213 differential's
  # vendored audit would read the old one (its PROVENANCE.md).
  FT_I="$FT-r1/inst"
  FT_ORPHAN="$(git -C "$FT_I" commit-tree "$(git -C "$FT_I" hash-object -t tree -w /dev/null)" -m orphan 2>/dev/null)"
  FT_AHEAD="$(git -C "$FT_I" commit-tree "x^{tree}" -p x -m ahead 2>/dev/null)"
  for FT_W in orphan ahead; do
    if [[ "$FT_W" == orphan ]]; then FT_RT="$FT_ORPHAN"; else FT_RT="$FT_AHEAD"; fi
    SCRIPT_OUT="$(audit_direct "$FT_I" --until x --remote-tip "$FT_RT" 2>&1)"; SCRIPT_RC=$?
    expect_script "0220 frame r4 ($FT_KIND, $FT_W): a remote tip that gives no floor below the pushed tip leaves the frame's refusal standing" 2 "[SLH-BASELINE-AT-TIP]"
  done
  # c3: under --since, the forge check's spelling, the key is not read and the tip refusal never fires
  run_script bash "$SCRIPTS/trunk-audit.sh" "$FT-r1/inst" --since "$(git -C "$FT-r1/inst" rev-parse main)" --until x
  if [[ "$SCRIPT_RC" -eq 1 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$SCRIPT_OUT" && ! grep -qE 'AT-TIP|walked from|declared' <<< "$SCRIPT_OUT"; then
    ok "0212 frame c3 ($FT_KIND): under --since the frame and the floor are not read, and the walk refuses the commit"
  else
    bad "0212 frame c3 ($FT_KIND): under --since the frame and the floor are not read, and the walk refuses the commit" "rc=$SCRIPT_RC: $(grep -E 'SLH-|since:' <<< "$SCRIPT_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
  fi
  if ft_build "$FT-c1" "$FT_KIND" c1; then
    FT_RC="$(cat "$FT-c1/push.rc")"
    if [[ "$FT_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' "$FT-c1/push.log" && grep -qE 'since: [0-9a-f]+ \(docs: notes\) \(declared\), row F3( \([0-9]+ replayed from this clone.s record\))?$' "$FT-c1/push.log"; then
      ok "0212 frame c1 ($FT_KIND): a trunk whose first-parent line carries the baseline is framed at it, as before"
    else
      bad "0212 frame c1 ($FT_KIND): a trunk whose first-parent line carries the baseline is framed at it, as before" "rc=$FT_RC: $(grep -E 'SLH-|since:' "$FT-c1/push.log" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
  else
    bad "0212 frame c1 ($FT_KIND): fixture" "the fixture did not build"
  fi
  if ft_build "$FT-c2" "$FT_KIND" c2; then
    FT_RC="$(cat "$FT-c2/push.rc")"
    if [[ "$FT_RC" -eq 0 ]] && grep -qF '0 violations' "$FT-c2/push.log"; then
      ok "0212 frame c2 ($FT_KIND): the upgrade's merged shape, pushed, walks its merge and passes"
    else
      bad "0212 frame c2 ($FT_KIND): the upgrade's merged shape, pushed, walks its merge and passes" "rc=$FT_RC: $(grep -E 'SLH-|audited|since:' "$FT-c2/push.log" | head -4 | tr '\n' ' ' | cut -c1-300)"
    fi
    run_script bash "$SCRIPTS/refresh-instance.sh" "$FT-c2/inst"
    if grep -qF 'a bare audit refuses [SLH-BASELINE-AT-TIP] until the trunk carries a commit after that merge' <<< "$SCRIPT_OUT" && ! grep -qF 'so every push is refused' <<< "$SCRIPT_OUT"; then
      ok "0212 frame c2 ($FT_KIND): the refresh reads a frame at the tip as information, never as a key every push refuses"
    else
      bad "0212 frame c2 ($FT_KIND): the refresh reads a frame at the tip as information, never as a key every push refuses" "$(grep -F 'audit.baseline' <<< "$SCRIPT_OUT" | head -2 | cut -c1-300)"
    fi
    # The verdict delta (--delta), the refresh's report the upgrade reads before --apply, reads it the
    # same way (rule 10's seam check found it refusing at the freeze, spec 0212 item 8): rc 0, the
    # frame named as information, no refusal listed on the new side.
    run_script bash "$SCRIPTS/refresh-instance.sh" --delta "$FT-c2/inst"
    if [[ "$SCRIPT_RC" -eq 0 ]] && grep -qF 'SLH-BASELINE-AT-TIP, read as information' <<< "$SCRIPT_OUT" \
       && [[ "$(awk '/^the new edition would refuse, the old allowed:/{f=1; next} /^the old refused, the new allows:/{f=0} f' <<< "$SCRIPT_OUT")" == "  none" ]]; then
      ok "0212 frame c2 ($FT_KIND): the verdict delta reads a frame at the tip as information and lists no refusal for it"
    else
      bad "0212 frame c2 ($FT_KIND): the verdict delta reads a frame at the tip as information and lists no refusal for it" "rc=$SCRIPT_RC: $(tr '\n' ' ' <<< "$SCRIPT_OUT" | cut -c1-400)"
    fi
  else
    bad "0212 frame c2 ($FT_KIND): fixture" "the fixture did not build"
  fi
done
fi; shard_region_end
# <<< SHARD-END frame-tip-0212

# --- A STAMP NEVER GOES DOWN UNNOTICED (spec 0212, item 2; the external audit of 2.15.0, 6.2) ---
# The dated rules read a commit's OWN plugin.version, so an octopus whose stamp was written
# down to 2.10.0 read "2 clean". The audit refuses a trunk commit whose stamp is lower than any
# of its parents' (SLH-VERSION-DOWN, every parent since spec 0220's fix round 5), undated; the
# merge hook reports the same comparison against HEAD and every merged head. Each
# case runs on a record-carrying and a page instance (DE15).
# >>> SHARD-BEGIN version-down-0212 cost=8
if shard_region version-down-0212; then
vd_inst() { # vd_inst <dir> <record|page> : a stamped instance at 2.15.0, hooks armed, one commit on main
  mkdir -p "$1"
  printf 'project_name=Stamp\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$1.answers"
  bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1 || return 1
  [[ "$2" == record ]] || rm -f "$1/.claude/status.json"
  jq '.plugin.version = "2.15.0"' "$1/.claude/sdd.json" > "$1/s.new" && mv "$1/s.new" "$1/.claude/sdd.json"
  git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; } || return 1
  git -C "$1" config user.email a@x.test; git -C "$1" config user.name a
  git -C "$1" config core.hooksPath .githooks; git -C "$1" config merge.ff false
  git -C "$1" add -A && git -C "$1" commit -qm "chore: stamp"
}
vd_stamp() { # vd_stamp <dir> <version|absent> : rewrite the working tree's stamp
  if [[ "$2" == absent ]]; then jq 'del(.plugin)' "$1/.claude/sdd.json" > "$1/s.new"
  else jq --arg v "$2" '.plugin.version = $v' "$1/.claude/sdd.json" > "$1/s.new"; fi
  mv "$1/s.new" "$1/.claude/sdd.json"
}
vd_octopus() { # vd_octopus <dir> <stamp-in-the-merge> : an octopus onto main, its own stamp as given
  local b
  for b in a b; do
    git -C "$1" checkout -q -b "docs/$b" main && printf '%s\n' "$b" > "$1/$b.md" \
      && git -C "$1" add -A && git -C "$1" commit -q --no-verify -m "docs $b" || return 1
  done
  git -C "$1" checkout -q main
  git -C "$1" merge -q --no-ff --no-commit docs/a docs/b > /dev/null 2>&1 || return 1
  vd_stamp "$1" "$2"; git -C "$1" add -A && git -C "$1" commit -q --no-verify -m "an octopus" > /dev/null 2>&1
}
for VD_KIND in record page; do
  VD="$WORK/version-down-$VD_KIND"
  # r1: the octopus reproduction, its own stamp 2.15.0 (the control) and 2.10.0 (the payload)
  if vd_inst "$VD-o15" "$VD_KIND" && vd_octopus "$VD-o15" 2.15.0; then
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD-o15"
    expect_script "0212 version r1a ($VD_KIND): an octopus whose stamp stays at 2.15.0 is refused as an octopus" 1 "[SLH-OCTOPUS-MERGE]"
  else bad "0212 version r1a ($VD_KIND): fixture" "the fixture did not build"; fi
  if vd_inst "$VD-o10" "$VD_KIND" && vd_octopus "$VD-o10" 2.10.0; then
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD-o10"
    expect_script "0212 version r1b ($VD_KIND): the same octopus with its stamp written to 2.10.0 is refused, not read clean" 1 \
      "[SLH-VERSION-DOWN]" '"2.10.0"' '"2.15.0"'
  else bad "0212 version r1b ($VD_KIND): fixture" "the fixture did not build"; fi
  # r2: an ordinary commit on the trunk that writes the stamp down, and one that removes it
  if vd_inst "$VD-c10" "$VD_KIND"; then
    vd_stamp "$VD-c10" 2.14.0; git -C "$VD-c10" add -A && git -C "$VD-c10" commit -q --no-verify -m "chore: stamp" > /dev/null 2>&1
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD-c10"
    expect_script "0212 version r2 ($VD_KIND): a single-parent trunk commit writing the stamp down is refused" 1 "[SLH-VERSION-DOWN]"
    vd_stamp "$VD-c10" absent; git -C "$VD-c10" add -A && git -C "$VD-c10" commit -q --no-verify -m "chore: no stamp" > /dev/null 2>&1
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD-c10"
    expect_script "0212 version r2b ($VD_KIND): a stamp removed under a readable parent stamp went down" 1 "[SLH-VERSION-DOWN] this commit writes no readable plugin.version"
  else bad "0212 version r2 ($VD_KIND): fixture" "the fixture did not build"; fi
  # r3: the merge hook on the trunk reports the stamp written down, and refuses nothing on it
  if vd_inst "$VD-m" "$VD_KIND"; then
    git -C "$VD-m" checkout -q -b chore/down
    vd_stamp "$VD-m" 2.10.0; printf -- '- CHORE-001: DONE 2026-10-30. lower the stamp\n' >> "$VD-m/specs/STATUS.md"
    git -C "$VD-m" add -A && git -C "$VD-m" commit -q --no-verify -m "chore: lower the stamp" > /dev/null 2>&1
    git -C "$VD-m" checkout -q main
    VD_OUT="$(git -C "$VD-m" merge --no-ff -m "Merge chore/down" chore/down 2>&1)"; VD_RC=$?
    if grep -qF 'setlist report [SLH-VERSION-DOWN]' <<< "$VD_OUT" && ! grep -qF 'setlist [SLH-VERSION-DOWN]' <<< "$VD_OUT"; then
      ok "0212 version r3 ($VD_KIND): the merge hook on the trunk reports a stamp written down, and refuses nothing on it"
    else
      bad "0212 version r3 ($VD_KIND): the merge hook on the trunk reports a stamp written down, and refuses nothing on it" "rc=$VD_RC: $(grep -E 'SLH-|report' <<< "$VD_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
  else bad "0212 version r3 ($VD_KIND): fixture" "the fixture did not build"; fi
  # c1: the upgrade moves the stamp UP; c2: no stamp before a commit that adds one
  if vd_inst "$VD-up" "$VD_KIND"; then
    vd_stamp "$VD-up" 2.16.0; git -C "$VD-up" add -A && git -C "$VD-up" commit -q --no-verify -m "chore: stamp" > /dev/null 2>&1
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD-up"
    expect_script "0212 version c1 ($VD_KIND): a stamp moved up is clean" 0 "0 violations"
  else bad "0212 version c1 ($VD_KIND): fixture" "the fixture did not build"; fi
  if vd_inst "$VD-none" "$VD_KIND"; then
    vd_stamp "$VD-none" absent; git -C "$VD-none" add -A && git -C "$VD-none" commit -q --amend --no-verify -m "chore: stamp" > /dev/null 2>&1
    vd_stamp "$VD-none" 2.15.0; git -C "$VD-none" add -A && git -C "$VD-none" commit -q --no-verify -m "chore: stamp" > /dev/null 2>&1
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD-none"
    expect_script "0212 version c2 ($VD_KIND): a stamp added where the parent carried none is not compared" 0 "0 violations"
  else bad "0212 version c2 ($VD_KIND): fixture" "the fixture did not build"; fi
done
# r14: A PATCH-ONLY DESCENT (spec 0220, fix round 14, the tenth leg's F3). Every descent above drops the
# minor number, so a comparison narrowed to major.minor passed the whole suite. 2.16.0 under 2.16.1: refused
# at the audit, reported at the merge hook; c14, its control, 2.16.1 under 2.16.0 is clean. The audit is
# called directly, as the spellings below are.
if vd_inst "$VD-p" record; then
  vd_stamp "$VD-p" 2.16.1; git -C "$VD-p" add -A && git -C "$VD-p" commit -q --no-verify -m "chore: stamp 2.16.1" > /dev/null 2>&1
  git -C "$VD-p" branch c14-base HEAD
  vd_stamp "$VD-p" 2.16.0; git -C "$VD-p" add -A && git -C "$VD-p" commit -q --no-verify -m "chore: stamp 2.16.0" > /dev/null 2>&1
  SCRIPT_OUT="$(audit_direct "$VD-p" 2>&1)"; SCRIPT_RC=$?
  expect_script "0220 version r14a: a patch-only descent (2.16.0 under 2.16.1) on the trunk is refused" 1 "[SLH-VERSION-DOWN]" '"2.16.0"' '"2.16.1"'
  git -C "$VD-p" reset -q --hard c14-base
  git -C "$VD-p" checkout -q -b chore/patch-down
  vd_stamp "$VD-p" 2.16.0; printf -- '- CHORE-002: DONE 2026-11-07. lower the patch\n' >> "$VD-p/specs/STATUS.md"
  git -C "$VD-p" add -A && git -C "$VD-p" commit -q --no-verify -m "chore: lower the patch" > /dev/null 2>&1
  git -C "$VD-p" checkout -q main
  VD_OUT="$(git -C "$VD-p" merge --no-ff -m "Merge chore/patch-down" chore/patch-down 2>&1)"; VD_RC=$?
  if grep -qF 'setlist report [SLH-VERSION-DOWN]' <<< "$VD_OUT"; then
    ok "0220 version r14b: the merge hook reports a patch-only descent (2.16.0 under 2.16.1)"
  else
    bad "0220 version r14b: the merge hook reports a patch-only descent (2.16.0 under 2.16.1)" "rc=$VD_RC: $(grep -E 'SLH-|report' <<< "$VD_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
  fi
else bad "0220 version r14: fixture" "the fixture did not build"; fi
if vd_inst "$VD-pc" record; then
  vd_stamp "$VD-pc" 2.16.0; git -C "$VD-pc" add -A && git -C "$VD-pc" commit -q --no-verify -m "chore: stamp 2.16.0" > /dev/null 2>&1
  vd_stamp "$VD-pc" 2.16.1; git -C "$VD-pc" add -A && git -C "$VD-pc" commit -q --no-verify -m "chore: stamp 2.16.1" > /dev/null 2>&1
  SCRIPT_OUT="$(audit_direct "$VD-pc" 2>&1)"; SCRIPT_RC=$?
  expect_script "0220 version c14: a patch moved up (2.16.1 under 2.16.0) is clean" 0 "0 violations"
else bad "0220 version c14: fixture" "the fixture did not build"; fi
# ONE GRAMMAR FOR A STAMP (spec 0220, fix round 3, the leg's F1, F4 and F6). The down check read
# "2.16 ", 2.16-x, 2.16-0 and 9.0rc as readable and not lower, while every dated rule read the same
# stamp as unreadable and so not in force: an octopus with its stamp spelled so read clean. A stamp
# carrying a newline made awk exit 2, which both readers took as an answer. One readability anchor
# now, read by both programs: two or three numbers and nothing after. A stamp that fails it under a
# readable parent went down. These runs call the audit directly: the verdict moves on purpose, so
# the vendored audit of the 0213 differential would read the old one (its PROVENANCE.md).
vd_audit() { SCRIPT_OUT="$(audit_direct "$1" 2>&1)"; SCRIPT_RC=$?; }
# esc-dot and esc-octal (spec 0220, fix round 5, the second leg's F7): awk -v decoded a backslash
# escape before the anchor read the stamp, so 2\.16.0 and \062.16.0 read as 2.16.0. The stamp
# reaches each program through ENVIRON now, which awk does not decode.
VD4_L=(space dash-x dash-0 rc-suffix patch-rc parent-rc lf-up lf-down esc-dot esc-octal)
VD4_V=('2.16 ' 2.16-x 2.16-0 9.0rc 2.16.0-rc1 2.15.0-rc1 "$(printf '2.16.0\nx')" "$(printf '1.0.0\nx')" '2\.16.0' '\062.16.0')
VD4="$WORK/version-down-spell"
if vd_inst "$VD4-base" record; then
  VD4_I=0
  while [[ "$VD4_I" -lt "${#VD4_L[@]}" ]]; do
    VD4_N="${VD4_L[$VD4_I]}"; VD4_S="${VD4_V[$VD4_I]}"
    # r4: the audit, an octopus whose own stamp carries the spelling
    cp -R "$VD4-base" "$VD4-o-$VD4_N"
    if vd_octopus "$VD4-o-$VD4_N" "$VD4_S"; then
      vd_audit "$VD4-o-$VD4_N"
      expect_script "0220 version r4 ($VD4_N): an octopus whose stamp is spelled outside the grammar under a readable 2.15.0 is refused as a stamp gone down, not read clean" 1 \
        "[SLH-VERSION-DOWN] this commit writes" '"2.15.0"'
    else bad "0220 version r4 ($VD4_N): fixture" "the fixture did not build"; fi
    # r5: the merge-time report on the trunk, the same spelling on a chore branch
    cp -R "$VD4-base" "$VD4-m-$VD4_N"
    git -C "$VD4-m-$VD4_N" checkout -q -b chore/down
    vd_stamp "$VD4-m-$VD4_N" "$VD4_S"; printf -- '- CHORE-001: DONE 2026-11-04. respell the stamp\n' >> "$VD4-m-$VD4_N/specs/STATUS.md"
    git -C "$VD4-m-$VD4_N" add -A && git -C "$VD4-m-$VD4_N" commit -q --no-verify -m "chore: respell the stamp" > /dev/null 2>&1
    git -C "$VD4-m-$VD4_N" checkout -q main
    VD_OUT="$(git -C "$VD4-m-$VD4_N" merge --no-ff -m "Merge chore/down" chore/down 2>&1)"; VD_RC=$?
    if grep -qF 'setlist report [SLH-VERSION-DOWN]' <<< "$VD_OUT"; then
      ok "0220 version r5 ($VD4_N): the merge hook on the trunk reports a stamp spelled outside the grammar as gone down"
    else
      bad "0220 version r5 ($VD4_N): the merge hook on the trunk reports a stamp spelled outside the grammar as gone down" "rc=$VD_RC: $(grep -E 'SLH-|report|awk' <<< "$VD_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
    VD4_I=$((VD4_I + 1))
  done
  # r6: awk's exit other than 0 or 1 is never an answer. An awk that fails on the down program
  # (exit 2) refuses the audit by name and is reported at merge, never read as "not down".
  VD6_BIN="$WORK/version-down-awk2"; mkdir -p "$VD6_BIN"
  printf '#!/usr/bin/env bash\ncase "$*" in *"function n(s, x)"*) exit 2 ;; esac\nexec %q "$@"\n' "$(command -v awk)" > "$VD6_BIN/awk"; chmod +x "$VD6_BIN/awk"
  cp -R "$VD4-base" "$VD4-a2"
  vd_stamp "$VD4-a2" 2.16.0; git -C "$VD4-a2" add -A && git -C "$VD4-a2" commit -q --no-verify -m "chore: stamp" > /dev/null 2>&1
  SCRIPT_OUT="$(PATH="$VD6_BIN:$PATH" audit_direct "$VD4-a2" 2>&1)"; SCRIPT_RC=$?
  expect_script "0220 version r6a: a version comparison awk could not answer (exit 2) refuses the audit by name, not read as not down" 2 "[SLH-VERSION-COMPARE-FAILED]"
  cp -R "$VD4-base" "$VD4-a2m"
  git -C "$VD4-a2m" checkout -q -b chore/up
  vd_stamp "$VD4-a2m" 2.16.0; printf -- '- CHORE-001: DONE 2026-11-04. move the stamp\n' >> "$VD4-a2m/specs/STATUS.md"
  git -C "$VD4-a2m" add -A && git -C "$VD4-a2m" commit -q --no-verify -m "chore: move the stamp" > /dev/null 2>&1
  git -C "$VD4-a2m" checkout -q main
  VD_OUT="$(PATH="$VD6_BIN:$PATH" git -C "$VD4-a2m" merge --no-ff -m "Merge chore/up" chore/up 2>&1)"; VD_RC=$?
  if grep -qF 'setlist report [SLH-VERSION-COMPARE-FAILED]' <<< "$VD_OUT"; then
    ok "0220 version r6b: the merge hook reports a version comparison awk could not answer, never silence"
  else
    bad "0220 version r6b: the merge hook reports a version comparison awk could not answer, never silence" "rc=$VD_RC: $(grep -E 'SLH-|report' <<< "$VD_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
  fi
  # r8: EVERY PARENT (spec 0220, fix round 5, the second leg's F2). A branch forked before the
  # upgrade merges the upgraded trunk as its SECOND parent and keeps its own older stamp: no commit
  # is lower than its first parent, and pushed as the trunk the trunk's stamp went from 2.16.0 down.
  # r8a the merge alone; r8b the leg's whole shape, an octopus at 2.10.0 above it; c8 the control,
  # the same catch-up merge taking the trunk's stamp, which is clean.
  vd_catchup() { # vd_catchup <dir> <stamp-the-merge-keeps|take> [octopus-stamp] : X forks at the stamp, main upgrades, X merges main, main := X
    git -C "$1" branch x || return 1
    vd_stamp "$1" 2.16.0; git -C "$1" add -A && git -C "$1" commit -q --no-verify -m "chore: upgrade" > /dev/null 2>&1 || return 1
    git -C "$1" checkout -q x
    git -C "$1" merge -q --no-ff --no-commit main > /dev/null 2>&1
    [[ "$2" == take ]] || vd_stamp "$1" "$2"
    git -C "$1" add -A && git -C "$1" commit -q --no-verify -m "Merge main into x" > /dev/null 2>&1 || return 1
    if [[ -n "${3:-}" ]]; then git -C "$1" branch -f main x && git -C "$1" checkout -q main && vd_octopus "$1" "$3" || return 1; git -C "$1" branch -f x main; fi
    git -C "$1" checkout -q main && git -C "$1" reset -q --hard x
  }
  cp -R "$VD4-base" "$VD4-c8a"
  if vd_catchup "$VD4-c8a" 2.15.0; then
    vd_audit "$VD4-c8a"
    expect_script "0220 version r8a: a merge keeping 2.15.0 under a second parent at 2.16.0 is refused as a stamp gone down" 1 \
      "[SLH-VERSION-DOWN] this commit writes plugin.version \"2.15.0\"" '"2.16.0"'
  else bad "0220 version r8a: fixture" "the fixture did not build"; fi
  cp -R "$VD4-base" "$VD4-c8b"
  vd_stamp "$VD4-c8b" 2.10.0; git -C "$VD4-c8b" add -A && git -C "$VD4-c8b" commit -q --amend --no-verify -m "chore: stamp" > /dev/null 2>&1
  if vd_catchup "$VD4-c8b" 2.10.0 2.10.0; then
    vd_audit "$VD4-c8b"
    expect_script "0220 version r8b: the leg's shape, the merge keeping 2.10.0 under 2.16.0 and an octopus at 2.10.0 above it, is refused, not read clean" 1 \
      "[SLH-VERSION-DOWN] this commit writes plugin.version \"2.10.0\"" '"2.16.0"'
  else bad "0220 version r8b: fixture" "the fixture did not build"; fi
  cp -R "$VD4-base" "$VD4-c8c"
  if vd_catchup "$VD4-c8c" take; then
    vd_audit "$VD4-c8c"
    if ! grep -qF 'SLH-VERSION-DOWN' <<< "$SCRIPT_OUT" && [[ "$(git -C "$VD4-c8c" show HEAD:.claude/sdd.json | jq -r .plugin.version)" == 2.16.0 ]]; then
      ok "0220 version c8: the same catch-up merge taking the trunk's stamp is never read as a stamp gone down"
    else
      bad "0220 version c8: the same catch-up merge taking the trunk's stamp is never read as a stamp gone down" "rc=$SCRIPT_RC: $(grep -E 'SLH-' <<< "$SCRIPT_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
  else bad "0220 version c8: fixture" "the fixture did not build"; fi
  # r9: the merge-time report reads every merged head. A merge staged on the trunk with its stamp
  # kept at 2.15.0 under a merged head at 2.16.0 is reported; HEAD alone reads it as not down.
  cp -R "$VD4-base" "$VD4-r9"
  git -C "$VD4-r9" checkout -q -b chore/up
  vd_stamp "$VD4-r9" 2.16.0; printf -- '- CHORE-001: DONE 2026-11-04. move the stamp\n' >> "$VD4-r9/specs/STATUS.md"
  git -C "$VD4-r9" add -A && git -C "$VD4-r9" commit -q --no-verify -m "chore: move the stamp" > /dev/null 2>&1
  git -C "$VD4-r9" checkout -q main
  git -C "$VD4-r9" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit chore/up > /dev/null 2>&1
  vd_stamp "$VD4-r9" 2.15.0; git -C "$VD4-r9" add -A
  VD_OUT="$( ( . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1; slh_version_down_report "$VD4-r9" ) 2>&1)"
  if grep -qF 'SLH-VERSION-DOWN' <<< "$VD_OUT" && grep -qF '"2.16.0"' <<< "$VD_OUT"; then
    ok "0220 version r9: the merge-time report compares the stamp with every merged head, not HEAD alone"
  else
    bad "0220 version r9: the merge-time report compares the stamp with every merged head, not HEAD alone" "$(printf '%s' "$VD_OUT" | tr '\n' ' ' | cut -c1-300)"
  fi
  # r10: THE REFUSAL SAYS WHICH (spec 0220, fix round 8, the fifth leg's F6). A stamp spelled outside
  # the grammar was refused with "lower than", which it is not; it now says the spelling is not two or
  # three plain numbers. A readable stamp that compares lower keeps "lower than". The verdict, the
  # code and the exit do not move.
  for VD10_S in 2.16.0.1 2.15.0; do
    cp -R "$VD4-base" "$VD4-r10-$VD10_S"
    vd_stamp "$VD4-r10-$VD10_S" 2.16.0; git -C "$VD4-r10-$VD10_S" add -A && git -C "$VD4-r10-$VD10_S" commit -q --no-verify -m "chore: upgrade" > /dev/null 2>&1
    vd_stamp "$VD4-r10-$VD10_S" "$VD10_S"; git -C "$VD4-r10-$VD10_S" add -A && git -C "$VD4-r10-$VD10_S" commit -q --no-verify -m "chore: respell" > /dev/null 2>&1
    vd_audit "$VD4-r10-$VD10_S"
    VD10_LINE="$(grep -F '[SLH-VERSION-DOWN]' <<< "$SCRIPT_OUT" | head -1)"
    if [[ "$VD10_S" == 2.16.0.1 ]]; then
      if [[ "$SCRIPT_RC" -eq 1 ]] && grep -qF 'plugin.version "2.16.0.1" in .claude/sdd.json, which is not two or three plain numbers' <<< "$VD10_LINE" && ! grep -qF 'lower than' <<< "$VD10_LINE"; then
        ok "0220 version r10a: a stamp spelled outside the grammar is refused as not two or three plain numbers, never as lower"
      else
        bad "0220 version r10a: a stamp spelled outside the grammar is refused as not two or three plain numbers, never as lower" "rc=$SCRIPT_RC: $(cut -c1-300 <<< "$VD10_LINE")"
      fi
    else
      if [[ "$SCRIPT_RC" -eq 1 ]] && grep -qF 'plugin.version "2.15.0" in .claude/sdd.json, lower than its first parent'"'"'s "2.16.0"' <<< "$VD10_LINE"; then
        ok "0220 version r10b: a readable stamp lower than its parent's keeps the words lower than"
      else
        bad "0220 version r10b: a readable stamp lower than its parent's keeps the words lower than" "rc=$SCRIPT_RC: $(cut -c1-300 <<< "$VD10_LINE")"
      fi
    fi
  done
  # r11: THE CONFLICTED MERGE, COMPLETED BY git commit (spec 0220, fix round 9, the sixth leg's F4).
  # git fires no pre-merge-commit when a merge stops on a conflict; the resolution, where a stamp is
  # edited by hand, is committed through pre-commit, which now reports the stamp written down too.
  # c11, the control: the same conflict resolved keeping the stamp reports nothing.
  for VD11_S in 1.0.0 keep; do
    VD11="$VD4-r11-$VD11_S"; cp -R "$VD4-base" "$VD11"
    git -C "$VD11" checkout -q -b conf
    jq '.gate_command = "true # conf"' "$VD11/.claude/sdd.json" > "$VD11/s.new" && mv "$VD11/s.new" "$VD11/.claude/sdd.json"
    git -C "$VD11" add -A && git -C "$VD11" commit -q --no-verify -m "chore: conf edits the config" > /dev/null 2>&1
    git -C "$VD11" checkout -q main
    jq '.gate_command = "true # main"' "$VD11/.claude/sdd.json" > "$VD11/s.new" && mv "$VD11/s.new" "$VD11/.claude/sdd.json"
    git -C "$VD11" add -A && git -C "$VD11" commit -q --no-verify -m "chore: main edits the config" > /dev/null 2>&1
    git -C "$VD11" merge -q --no-ff -m "Merge conf" conf > /dev/null 2>&1
    git -C "$VD11" show main:.claude/sdd.json > "$VD11/.claude/sdd.json"
    [[ "$VD11_S" == keep ]] || vd_stamp "$VD11" "$VD11_S"
    git -C "$VD11" add -A
    VD_OUT="$(git -C "$VD11" commit -qm "Merge conf, resolved" 2>&1)"; VD_RC=$?
    if [[ ! -f "$VD11/.git/MERGE_HEAD" && "$VD_RC" -eq 0 ]] && [[ "$VD11_S" == keep ]] && ! grep -qF 'SLH-VERSION-DOWN' <<< "$VD_OUT"; then
      ok "0220 version c11: a conflicted merge resolved keeping the stamp and completed by git commit reports nothing"
    elif [[ "$VD11_S" == 1.0.0 && "$VD_RC" -eq 0 ]] && grep -qF 'setlist report [SLH-VERSION-DOWN]' <<< "$VD_OUT"; then
      ok "0220 version r11: a conflicted merge completed by git commit with its stamp written down is reported at commit, as at pre-merge-commit"
    else
      bad "0220 version r11/c11 ($VD11_S): the conflicted merge completed by git commit reports a stamp written down, and only then" "rc=$VD_RC: $(grep -E 'SLH-|completes a merge' <<< "$VD_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
  done
  # h1: THE TRUNK NAME IN THE HEADER, BOUNDED WHEN IT NEEDS TO BE (spec 0220, fix round 8, the fifth
  # leg's F4). A branch name git accepts may carry a bidi override; the header printed it raw while
  # the roles beside it were bounded. Bounded now only when a byte falls outside the path set, so an
  # ordinary trunk's line keeps its bytes (h1b, the control).
  # The C1 byte too (spec 0220, fix round 18, the twelfth leg's F4): U+009B, the one-byte CSI.
  VDH_T="$(printf 'evil\342\200\256\302\233X')"
  cp -R "$VD4-base" "$VD4-h1"
  git -C "$VD4-h1" branch -m main "$VDH_T" > /dev/null 2>&1
  jq --arg t "$VDH_T" '.trunk = $t' "$VD4-h1/.claude/sdd.json" > "$VD4-h1/s.new" && mv "$VD4-h1/s.new" "$VD4-h1/.claude/sdd.json"
  git -C "$VD4-h1" add -A && git -C "$VD4-h1" commit -q --no-verify -m "chore: record the trunk" > /dev/null 2>&1
  vd_audit "$VD4-h1"
  VDH_LINE="$(grep -E '^  trunk: ' <<< "$SCRIPT_OUT" | head -1)"
  if [[ "$VDH_LINE" == '  trunk: "evil'*'X" (characters outside a path set replaced with ?)   roles: '* ]] && ! LC_ALL=C grep -q $'\342\200\256' <<< "$VDH_LINE" \
     && ! LC_ALL=C grep -q $'\302\233' <<< "$VDH_LINE"; then
    ok "0220 header h1a: a trunk name carrying a bidi override and a C1 CSI is bounded in the report header, neither printed there"
  else
    bad "0220 header h1a: a trunk name carrying a bidi override and a C1 CSI is bounded in the report header, neither printed there" "rc=$SCRIPT_RC line: $(LC_ALL=C od -c <<< "$VDH_LINE" | head -2 | tr '\n' ' ' | cut -c1-300)"
  fi
  # h1c: FREE TEXT LOSES WHAT NAME LOSES OF THE FORMAT AND C1 BYTES (spec 0220, fix round 18, the twelfth
  # leg's F4). slh_bound text kept U+202E and U+009B while it took ESC out, so a commit subject carried
  # a bidi override and a one-byte CSI into the header's since line. It keeps every other character.
  VDH_C="$( ( . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1
             slh_bound text "$(printf 'a\342\200\256b\302\2332Jc\033d')" ) | LC_ALL=C od -An -tx1 | tr -s ' \n' ' ' | sed 's/^ //; s/ $//')"
  VDH_K="$( ( . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1
             slh_bound text "$(printf 'caf\303\251 \342\200\224 \342\200\234q\342\200\235')" ) | LC_ALL=C od -An -tx1 | tr -s ' \n' ' ' | sed 's/^ //; s/ $//')"
  if [[ "$VDH_C" == "61 62 32 4a 63 64" && "$VDH_K" == "63 61 66 c3 a9 20 e2 80 94 20 e2 80 9c 71 e2 80 9d" ]]; then
    ok "0220 header h1c: slh_bound text takes out U+202E, the C1 CSI and ESC, and keeps every other character (an accent, a dash, curly quotes)"
  else
    bad "0220 header h1c: slh_bound text takes out U+202E, the C1 CSI and ESC, and keeps every other character (an accent, a dash, curly quotes)" "stripped=[$VDH_C] kept=[$VDH_K]"
  fi
  vd_audit "$VD4-base"
  if grep -qE '^  trunk: main   roles: src tests   config: working tree$' <<< "$SCRIPT_OUT"; then
    ok "0220 header h1b: an ordinary trunk's header line keeps its bytes"
  else
    bad "0220 header h1b: an ordinary trunk's header line keeps its bytes" "$(grep -E '^  trunk: ' <<< "$SCRIPT_OUT" | head -1 | cut -c1-300)"
  fi
else bad "0220 version r4: fixture" "the fixture did not build"; fi
# r7: the prove. The two programs agree on readability for every spelling: readable in both or in
# neither. Readable to the dated reader: in force at 0.0. Readable to the down check: a readable
# parent above an absent own stamp went down. Both through the library's two callers, the ones
# every site uses (spec 0220, fix round 5): a spelling the prove reads the way no site does proves
# nothing. The escape spellings are unreadable to both, and no site passes a stamp through awk -v.
VD7_BAD=""
(
  . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1
  for VD7_S in 2.16.0 2.16 2.10.0 10.20.30 0.0 "${VD4_V[@]}" v2.16.0 2.16.0. 2..0 '' ' 2.16.0' 2.16.0.1; do
    slh_version_at_least "$VD7_S" 0.0 2>/dev/null; VD7_A=$?
    slh_version_down "" "$VD7_S" 2>/dev/null; VD7_D=$?
    [[ "$VD7_A" -eq 0 ]] && VD7_A=readable || VD7_A=unreadable
    [[ "$VD7_D" -eq 0 ]] && VD7_D=readable || VD7_D=unreadable
    [[ "$VD7_A" == "$VD7_D" ]] || printf '%q: dated %s, down %s; ' "$VD7_S" "$VD7_A" "$VD7_D"
  done
) > "$WORK/version-down-prove.out" 2>&1
VD7_BAD="$(cat "$WORK/version-down-prove.out")"
( . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1
  for VD7_S in '2\.16.0' '\062.16.0'; do slh_version_at_least "$VD7_S" 0.0 2>/dev/null && printf '%s: readable; ' "$VD7_S"; done
) >> "$WORK/version-down-prove.out" 2>&1
VD7_BAD="$(cat "$WORK/version-down-prove.out")"
VD7_AV="$(grep -nE 'awk -v [^|]*SLH_VERSION_(AT_LEAST|DOWN)_AWK' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$SCRIPTS/trunk-audit.sh" | sed "s|$ROOT/||" | tr '\n' ' ')"
[[ -z "$VD7_AV" ]] || VD7_BAD="$VD7_BAD a stamp through awk -v at: $VD7_AV"
if [[ -z "$VD7_BAD" ]] && grep -qE '^SLH_VERSION_RE=' "$ROOT/templates/git-hooks/setlist-hook-lib.sh"; then
  ok "0220 version r7: the dated reader and the down check agree on readability for every spelling, from one anchor"
else
  bad "0220 version r7: the dated reader and the down check agree on readability for every spelling, from one anchor" "${VD7_BAD:-no SLH_VERSION_RE in the library}"
fi
# r15: THE VERSIONS ARE COMPARED AS NUMBERS (spec 0220, fix round 16, the eleventh leg's F2). Every
# stamp pair above has two-digit minors, so a mutant comparing the fields as strings passed the whole
# suite. Over a 2.16.0 parent: 2.9.0 went down; 10.0.0 and 2.100.0 went up; 02.16.0 is the same
# version, read as numbers; and a stamp written as a JSON number is not a stamp, so it reads as
# removed, which went down (slh_stamp_version reads strings only).
VD15="$WORK/version-down-numbers"
if vd_inst "$VD15" record; then
  vd_stamp "$VD15" 2.16.0; git -C "$VD15" add -A && git -C "$VD15" commit -q --no-verify -m "chore: stamp 2.16.0" > /dev/null 2>&1
  VD15_BASE="$(git -C "$VD15" rev-parse HEAD)"
  vd15() { # vd15 <stamp text|number:N> : one commit over the 2.16.0 parent, then the audit
    git -C "$VD15" reset -q --hard "$VD15_BASE"
    case "$1" in
      number:*) jq --argjson v "${1#number:}" '.plugin.version = $v' "$VD15/.claude/sdd.json" > "$VD15/s.new" && mv "$VD15/s.new" "$VD15/.claude/sdd.json" ;;
      *) vd_stamp "$VD15" "$1" ;;
    esac
    git -C "$VD15" add -A && git -C "$VD15" commit -q --no-verify -m "chore: stamp" > /dev/null 2>&1
    run_script bash "$SCRIPTS/trunk-audit.sh" "$VD15"
  }
  vd15 2.9.0;  expect_script "0220 version r15a: 2.9.0 over a 2.16.0 parent went down (9 is less than 16 as a number)" 1 "[SLH-VERSION-DOWN]" '"2.9.0"' '"2.16.0"'
  vd15 10.0.0; expect_script "0220 version r15b: 10.0.0 over a 2.16.0 parent went up (10 is more than 2 as a number)" 0 "0 violations"
  vd15 2.100.0; expect_script "0220 version r15c: 2.100.0 over a 2.16.0 parent went up (100 is more than 16 as a number)" 0 "0 violations"
  vd15 02.16.0; expect_script "0220 version r15d: 02.16.0 over a 2.16.0 parent is the same version read as numbers, and passes" 0 "0 violations"
  vd15 number:3.5; expect_script "0220 version r15e: a stamp written as the JSON number 3.5 is not a readable stamp, so under a readable parent it went down" 1 "[SLH-VERSION-DOWN] this commit writes no readable plugin.version"
else bad "0220 version r15: fixture" "the fixture did not build"; fi
fi; shard_region_end
# <<< SHARD-END version-down-0212

# --- THE PUSH IS AUDITED UNDER THE PUSHED TIP'S OWN CONFIGURATION (spec 0212, item 5; the external audit of 2.15.0, 6.5) ---
# The audit read --config-from only when the checkout carried no .claude/sdd.json, and pre-push
# passed it only then, so an ordinary push was audited under the working tree's file: an
# uncommitted roles edit turned SLH-DIRECT-COMMIT at rc 1 into "clean" at rc 0. On a record and a
# page instance (DE15).
# >>> SHARD-BEGIN config-from-0212 cost=6
if shard_region config-from-0212; then
cf_inst() { # cf_inst <dir> <record|page> : a stamped instance, hooks armed, pushed to a bare remote, then a direct role-path commit
  mkdir -p "$1"
  printf 'project_name=Config\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$1.answers"
  bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1 || return 1
  [[ "$2" == record ]] || rm -f "$1/.claude/status.json"
  git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; } || return 1
  git -C "$1" config user.email a@x.test; git -C "$1" config user.name a
  git -C "$1" config core.hooksPath .githooks; git -C "$1" config merge.ff false
  git -C "$1" add -A && git -C "$1" commit -qm "chore: stamp" || return 1
  git init -q --bare "$1.git" && git --git-dir="$1.git" symbolic-ref HEAD refs/heads/main
  git -C "$1" remote add origin "$1.git" && git -C "$1" push -q origin main > /dev/null 2>&1 || return 1
  mkdir -p "$1/src" && printf 'direct\n' > "$1/src/direct.js"
  git -C "$1" add -A && git -C "$1" commit -q --no-verify -m "feat: straight onto the trunk"
}
for CF_KIND in record page; do
  CF="$WORK/config-from-$CF_KIND"
  if cf_inst "$CF" "$CF_KIND"; then
    # r1: the roles edited in the working tree and not committed, so src/ is no role there
    jq '.roles = {"tests": "tests"}' "$CF/.claude/sdd.json" > "$CF/s.new" && mv "$CF/s.new" "$CF/.claude/sdd.json"
    CF_OUT="$(git -C "$CF" push origin main 2>&1)"; CF_RC=$?
    if [[ "$CF_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$CF_OUT" && grep -qE "roles: src.*config: [0-9a-f]{7,}" <<< "$CF_OUT"; then
      ok "0212 config r1 ($CF_KIND): an uncommitted roles edit no longer turns the push's refusal clean; the header names the pushed commit's configuration"
    else
      bad "0212 config r1 ($CF_KIND): an uncommitted roles edit no longer turns the push's refusal clean; the header names the pushed commit's configuration" "rc=$CF_RC: $(grep -E 'SLH-|roles:|audited' <<< "$CF_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
    # r2: a run by hand reads the working tree's file, and says so
    run_script bash "$SCRIPTS/trunk-audit.sh" "$CF"
    if [[ "$SCRIPT_RC" -eq 0 ]] && grep -qE 'roles: tests +config: working tree$' <<< "$SCRIPT_OUT"; then
      ok "0212 config r2 ($CF_KIND): a run by hand reads the working tree's configuration and the header says so"
    else
      bad "0212 config r2 ($CF_KIND): a run by hand reads the working tree's configuration and the header says so" "rc=$SCRIPT_RC: $(grep -E 'roles:|audited' <<< "$SCRIPT_OUT" | head -2 | tr '\n' ' ' | cut -c1-300)"
    fi
    # c1: the working tree restored, the push refused as before
    git -C "$CF" checkout -q -- .claude/sdd.json
    CF_OUT="$(git -C "$CF" push origin main 2>&1)"; CF_RC=$?
    if [[ "$CF_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$CF_OUT"; then
      ok "0212 config c1 ($CF_KIND): with the working tree as committed, the push is refused as before"
    else
      bad "0212 config c1 ($CF_KIND): with the working tree as committed, the push is refused as before" "rc=$CF_RC: $(grep -E 'SLH-|audited' <<< "$CF_OUT" | head -2 | tr '\n' ' ' | cut -c1-300)"
    fi
  else
    bad "0212 config ($CF_KIND): fixture" "the fixture did not build"
  fi
done
# THE TRUNK AXIS (spec 0220, fix round 11, the seventh leg's F1): the configuration the audit runs
# under was the tip's own, and WHICH pushed ref is the trunk was still the checkout's, so an
# uncommitted .trunk rename left the real trunk unaudited: rc 0 to an empty remote (t1) and to a
# remote whose HEAD names the renamed-to branch (t2), and the converse (t3), the checkout naming
# main while the pushed tip's own names develop, let a direct commit on develop through.
cf_trunk_inst() { # cf_trunk_inst <dir> <empty|remotehead|converse> : the shapes of the axis
  mkdir -p "$1"
  printf 'project_name=Config\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$1.answers"
  bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1 || return 1
  git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; } || return 1
  git -C "$1" config user.email a@x.test; git -C "$1" config user.name a
  git -C "$1" config core.hooksPath .githooks; git -C "$1" config merge.ff false
  git -C "$1" add -A && git -C "$1" commit -qm "chore: stamp" || return 1
  git init -q --bare "$1.git" && git --git-dir="$1.git" symbolic-ref HEAD refs/heads/main
  git -C "$1" remote add origin "$1.git"
  case "$2" in
    empty) ;;
    remotehead)
      git -C "$1" push -q origin main > /dev/null 2>&1 || return 1
      git -C "$1" branch develop || return 1
      git -C "$1" push -q origin develop > /dev/null 2>&1 || return 1
      git --git-dir="$1.git" symbolic-ref HEAD refs/heads/develop ;;
    converse)
      git -C "$1" push -q origin main > /dev/null 2>&1 || return 1
      git -C "$1" checkout -q -b develop || return 1
      jq '.trunk = "develop"' "$1/.claude/sdd.json" > "$1/s.new" && mv "$1/s.new" "$1/.claude/sdd.json"
      git -C "$1" add .claude/sdd.json && git -C "$1" commit -q --no-verify -m "chore: the trunk is develop" || return 1 ;;
  esac
  mkdir -p "$1/src" && printf 'direct\n' > "$1/src/direct.js"
  git -C "$1" add src/direct.js && git -C "$1" commit -q --no-verify -m "feat: straight onto the trunk" || return 1
  case "$2" in
    empty|remotehead)
      git -C "$1" branch -f develop HEAD~1 > /dev/null 2>&1 || return 1
      jq '.trunk = "develop"' "$1/.claude/sdd.json" > "$1/s.new" && mv "$1/s.new" "$1/.claude/sdd.json" ;;
    converse)
      jq '.trunk = "main"' "$1/.claude/sdd.json" > "$1/s.new" && mv "$1/s.new" "$1/.claude/sdd.json" ;;
  esac
}
for CF_SHAPE in empty:main remotehead:main converse:develop; do
  CF_NAME="${CF_SHAPE%%:*}"; CF_REF="${CF_SHAPE#*:}"
  case "$CF_NAME" in empty) CF_ID=t1 ;; remotehead) CF_ID=t2 ;; *) CF_ID=t3 ;; esac
  CF="$WORK/config-trunk-$CF_NAME"
  if cf_trunk_inst "$CF" "$CF_NAME"; then
    CF_OUT="$(git -C "$CF" push origin "$CF_REF" 2>&1)"; CF_RC=$?
    if [[ "$CF_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$CF_OUT" && [[ -z "$(git --git-dir="$CF.git" log --oneline -1 --grep='straight onto the trunk' "$CF_REF" -- 2>/dev/null)" ]]; then
      ok "0220 config $CF_ID ($CF_NAME): an uncommitted .trunk in the checkout no longer decides which pushed ref is the trunk; $CF_REF's own configuration names it, and the direct commit is refused"
    else
      bad "0220 config $CF_ID ($CF_NAME): an uncommitted .trunk in the checkout no longer decides which pushed ref is the trunk; $CF_REF's own configuration names it, and the direct commit is refused" "rc=$CF_RC: $(grep -E 'SLH-|audited' <<< "$CF_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
    fi
    if [[ "$CF_NAME" == empty ]]; then
      # c2: the same fixture with the working tree as committed, refused before the fix and after
      git -C "$CF" checkout -q -- .claude/sdd.json
      CF_OUT="$(git -C "$CF" push origin main 2>&1)"; CF_RC=$?
      if [[ "$CF_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$CF_OUT"; then
        ok "0220 config c2 (empty): with the working tree as committed, the push to an empty remote is refused"
      else
        bad "0220 config c2 (empty): with the working tree as committed, the push to an empty remote is refused" "rc=$CF_RC: $(grep -E 'SLH-|audited' <<< "$CF_OUT" | head -2 | tr '\n' ' ' | cut -c1-300)"
      fi
    fi
  else
    bad "0220 config $CF_ID ($CF_NAME): fixture" "the fixture did not build"
  fi
done
fi; shard_region_end
# <<< SHARD-END config-from-0212

# --- A GRAFT SHOWS THE AUDIT NOTHING OF THE OBJECTS A PUSH SENDS (spec 0220, fix round 6, the third leg's F3) ---
# GIT_NO_REPLACE_OBJECTS kept refs/replace/* from showing the audit another history, and a
# .git/info/grafts entry did the same thing by another door: the violating commit grafted parentless,
# the push read "audited 0 commits" and the remote received it on top of the trunk. Every reader that
# sets GIT_NO_REPLACE_OBJECTS sets GIT_GRAFT_FILE=/dev/null beside it. A shallow clone stays refused by
# name (SLH-SHALLOW-CLONE), elsewhere.
# >>> SHARD-BEGIN grafts-0220 cost=2
if shard_region grafts-0220; then
gr_inst() { # gr_inst <dir> : a stamped instance, hooks armed, pushed to a bare remote, then a direct role-path commit
  mkdir -p "$1"
  printf 'project_name=Graft\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$1.answers"
  bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1 || return 1
  git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; } || return 1
  git -C "$1" config user.email a@x.test; git -C "$1" config user.name a
  git -C "$1" config core.hooksPath .githooks; git -C "$1" config merge.ff false
  git -C "$1" add -A && git -C "$1" commit -qm "chore: stamp" || return 1
  git init -q --bare "$1.git" && git --git-dir="$1.git" symbolic-ref HEAD refs/heads/main
  git -C "$1" remote add origin "$1.git" && git -C "$1" push -q origin main > /dev/null 2>&1 || return 1
  mkdir -p "$1/src" && printf 'direct\n' > "$1/src/direct.js"
  git -C "$1" add -A && git -C "$1" commit -q --no-verify -m "feat: straight onto the trunk"
}
GR="$WORK/grafts-0220"
if gr_inst "$GR"; then
  GR_REMOTE0="$(git --git-dir="$GR.git" rev-parse main)"
  git -C "$GR" rev-parse HEAD > "$GR/.git/info/grafts"
  GR_OUT="$(git -C "$GR" push origin +main 2>&1)"; GR_RC=$?
  if [[ "$GR_RC" -ne 0 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$GR_OUT" && [[ "$(git --git-dir="$GR.git" rev-parse main)" == "$GR_REMOTE0" ]]; then
    ok "0220 grafts: a commit grafted parentless in .git/info/grafts is audited as the commit the push sends, and the push is refused"
  else
    bad "0220 grafts: a commit grafted parentless in .git/info/grafts is audited as the commit the push sends, and the push is refused" "rc=$GR_RC: $(grep -E 'SLH-|audited|since:' <<< "$GR_OUT" | head -3 | tr '\n' ' ' | cut -c1-300)"
  fi
else bad "0220 grafts: fixture" "the fixture did not build"; fi
fi; shard_region_end
# <<< SHARD-END grafts-0220

# =============================================================================
# THE 0213 DIFFERENTIAL, HALF B (spec 0213, item 3). The audit as it stood before it sourced the
# hook library (test/fixtures/pre-0213-audit/) and the current audit, over the same fixtures,
# with standard output and standard error compared APART and the exit status beside them: the
# baseline frame's shapes and spec 0212's (the frame at the tip with and without a remote tip,
# the octopus with its stamp written down, the configuration read, a control character in a
# name), a push through pre-push and a pull request through the forge check, each with the
# instance's stamped audit replaced by the vendored one for the before reading. Half A, in
# run_script, reads every audit run the rest of the suite makes through run_script (a direct call is
# not compared, PROVENANCE.md names them); this half reads what it cannot.
# =============================================================================
# >>> SHARD-BEGIN audit-differential-0213 cost=10
if shard_region audit-differential-0213; then
ADF_VENDORED="$SUITE_ROOT/test/fixtures/pre-0213-audit/trunk-audit.sh"
ADF_BAD=""
ADF_N=0
# THE KEEP PATCH (spec 0237, part W, the validator's C4): a difference names its bytes, the first lines of the
# diff as od -c prints them, so a red on the guest names what differed. It adds to the detail only.
adf_bytes() { diff "$1" "$2" | od -An -c | head -4 | tr -s ' \n' ' ' | cut -c1-300; }
adf_cmp() { # adf_cmp <label> <current-audit> <audit-args...>: the vendored audit and <current-audit> apart, stdout, stderr and rc
  local label="$1" cur="$2" d="$WORK/adf-out" rc1 rc2
  shift 2
  mkdir -p "$d"
  bash "$cur" "$@" > "$d/o1" 2> "$d/e1"; rc1=$?
  bash "$ADF_VENDORED" "$@" > "$d/o2" 2> "$d/e2"; rc2=$?
  # exit 139 is a crash of bash itself (the guest runner's class), not a reading: that side runs once
  # more, and a second 139 is reported as the difference it is
  [[ "$rc1" -ne 139 ]] || { bash "$cur" "$@" > "$d/o1" 2> "$d/e1"; rc1=$?; }
  [[ "$rc2" -ne 139 ]] || { bash "$ADF_VENDORED" "$@" > "$d/o2" 2> "$d/e2"; rc2=$?; }
  sed -e "$AUDIT_ROW_F_SED" "$d/o1" > "$d/o1.f" && mv "$d/o1.f" "$d/o1" # the declared delta of spec 0226: the since: line's row
  ! grep -q -e "$FROZEN_SIGPIPE_RE" "$d/e2" || norm_frozen_sigpipe "$d/e2"   # the vendored side only, and only when the line is there (spec 0180, E-l; spec 0220 fix round 0)
  for f in o1 o2 e1 e2; do norm_next_line "$d/$f"; done # the declared delta of the Next line: the remedy moved, no verdict
  ADF_N=$((ADF_N + 1))
  if [[ "$rc1" -ne "$rc2" ]] || ! cmp -s "$d/o1" "$d/o2" || ! cmp -s "$d/e1" "$d/e2"; then
    ADF_BAD="$ADF_BAD [$label: rc $rc1/$rc2; stdout $(diff "$d/o1" "$d/o2" | sed -n '2p' | cut -c1-160); stderr $(diff "$d/e1" "$d/e2" | sed -n '2p' | cut -c1-160); bytes: stdout $(adf_bytes "$d/o1" "$d/o2"); stderr $(adf_bytes "$d/e1" "$d/e2")]"
  fi
}
adf_inst() { # adf_inst <dir> <record|page> : a stamped instance, hooks armed, its trunk pushed to a bare remote
  mkdir -p "$1"
  printf 'project_name=Differ\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$1.answers"
  bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1 || return 1
  [[ "$2" == record ]] || rm -f "$1/.claude/status.json"
  git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; } || return 1
  git -C "$1" config user.email a@x.test; git -C "$1" config user.name a; git -C "$1" config merge.ff false
  git -C "$1" config core.hooksPath .githooks
  git -C "$1" add -A && git -C "$1" commit -qm "chore: stamp" || return 1
  git init -q --bare "$1.git" && git --git-dir="$1.git" symbolic-ref HEAD refs/heads/main
  git -C "$1" remote add origin "$1.git" && git -C "$1" push -q origin main > /dev/null 2>&1
}
adf_push_pair() { # adf_push_pair <label> <instance> <refspec>: the same push from two copies, the stamped audit swapped in one
  local label="$1" src="$2" spec="$3" k out rc
  for k in cur ven; do
    # A COPY THAT COULD NOT BE MADE IS NAMED (spec 0228, E9, S6.7): on a filesystem that refuses the copy,
    # both sides failed alike and compared equal, a pair dropped in silence.
    { rm -rf "$WORK/adf-push-$k" && mkdir -p "$WORK/adf-push-$k" \
        && cp -R "$src" "$WORK/adf-push-$k/inst" && cp -R "$src.git" "$WORK/adf-push-$k/inst.git"; } \
      || { ADF_BAD="$ADF_BAD [$label: the $k copy of the instance could not be made]"; return 0; }
    git -C "$WORK/adf-push-$k/inst" remote set-url origin "$WORK/adf-push-$k/inst.git"
    # The vendored generation predates --record (spec 0233), which pre-push now passes: a wrapper in its place drops
    # that one flag and runs the vendored copy with every other argument, so the pair compares the walk alone.
    if [[ "$k" != cur ]]; then
      cp "$ADF_VENDORED" "$WORK/adf-push-$k/inst/.claude/hooks/trunk-audit-vendored.sh"
      printf '#!/usr/bin/env bash\na=()\nfor x in "$@"; do [ "$x" = --record ] || a+=("$x"); done\nexec bash "$(dirname "$0")/trunk-audit-vendored.sh" "${a[@]}"\n' > "$WORK/adf-push-$k/inst/.claude/hooks/trunk-audit.sh"
    fi
    out="$(cd "$WORK/adf-push-$k/inst" && env -u CLAUDE_PLUGIN_ROOT git push origin "$spec" 2>&1)"; rc=$?
    # Normalised by the copy's name, not by the $WORK prefix: on Git for Windows $WORK is the MSYS
    # spelling (/tmp/...) while git names the remote by its native one (C:/Users/...), so a prefix
    # match left the two copies' names in git's own stderr (the x64 reading of 1bce7525).
    printf '%s\n' "$out" | sed -e "s|[^' ]*adf-push-$k|<copy>|g" -e "$AUDIT_ROW_F_SED" > "$WORK/adf-push-$k.out"; printf '%s' "$rc" > "$WORK/adf-push-$k.rc" # the since: line's row is spec 0226's declared delta
    [[ "$k" == cur ]] || ! grep -q -e "$FROZEN_SIGPIPE_RE" "$WORK/adf-push-$k.out" || norm_frozen_sigpipe "$WORK/adf-push-$k.out"   # the vendored side only (spec 0180, E-l)
  done
  ADF_N=$((ADF_N + 1))
  norm_next_line "$WORK/adf-push-cur.out"; norm_next_line "$WORK/adf-push-ven.out" # the declared delta of the Next line
  if ! cmp -s "$WORK/adf-push-cur.out" "$WORK/adf-push-ven.out" || ! cmp -s "$WORK/adf-push-cur.rc" "$WORK/adf-push-ven.rc"; then
    ADF_BAD="$ADF_BAD [$label: rc $(cat "$WORK/adf-push-cur.rc")/$(cat "$WORK/adf-push-ven.rc"); $(diff "$WORK/adf-push-cur.out" "$WORK/adf-push-ven.out" | sed -n '2p' | cut -c1-200)]"
  fi
}
ADF_CUR="$SCRIPTS/trunk-audit.sh"
for ADF_KIND in record page; do
  A="$WORK/adf-$ADF_KIND"
  if adf_inst "$A" "$ADF_KIND"; then
    # the frame's shapes: no key, then a declared baseline on the first-parent line
    adf_cmp "$ADF_KIND no key" "$ADF_CUR" "$A"
    printf 'notes\n' > "$A/NOTES.md"; git -C "$A" add -A && git -C "$A" commit -qm "docs: notes"
    ADF_B="$(git -C "$A" rev-parse HEAD)"; ADF_FORK="$(git -C "$A" rev-parse HEAD~1)"
    for ADF_BL in "$ADF_B" "${ADF_B:0:12}" main 0000000000000000000000000000000000000000; do
      jq --arg b "$ADF_BL" '.audit = {"baseline": $b}' "$A/.claude/sdd.json" > "$A/s.new" && mv "$A/s.new" "$A/.claude/sdd.json"
      adf_cmp "$ADF_KIND key ${ADF_BL:0:12}" "$ADF_CUR" "$A"
    done
    jq '.audit = {"baseline": false}' "$A/.claude/sdd.json" > "$A/s.new" && mv "$A/s.new" "$A/.claude/sdd.json"
    adf_cmp "$ADF_KIND key false" "$ADF_CUR" "$A"
    jq --arg b "$ADF_B" '.audit = {"baseline": $b}' "$A/.claude/sdd.json" > "$A/s.new" && mv "$A/s.new" "$A/.claude/sdd.json"
    git -C "$A" add -A && git -C "$A" commit -qm "chore: record audit.baseline"
    git -C "$A" push -q origin main > /dev/null 2>&1
    ADF_REMOTE="$(git -C "$A" rev-parse main)"
    # a direct role-path commit on the trunk, then the auditor's HIGH beside it on a branch:
    # forked before the baseline, the trunk merged in (the hand reproduction of spec 0212)
    git -C "$A" checkout -q -b x "$ADF_FORK"
    mkdir -p "$A/src"; printf 'evil\n' > "$A/src/evil.js"
    git -C "$A" add -A && git -C "$A" commit -q --no-verify -m "feat: evil"
    git -C "$A" merge -q -m "Merge main into x" main > /dev/null 2>&1
    adf_cmp "$ADF_KIND frame at tip, bare" "$ADF_CUR" "$A" --until x
    adf_cmp "$ADF_KIND frame at tip, remote tip" "$ADF_CUR" "$A" --until x --remote-tip "$ADF_REMOTE"
    adf_cmp "$ADF_KIND frame at tip, all-zero remote tip" "$ADF_CUR" "$A" --until x --remote-tip 0000000000000000000000000000000000000000
    adf_cmp "$ADF_KIND frame at tip, since" "$ADF_CUR" "$A" --since "$ADF_REMOTE" --until x
    adf_cmp "$ADF_KIND frame at tip, config-from" "$ADF_CUR" "$A" --until x --config-from "$(git -C "$A" rev-parse x)" --remote-tip "$ADF_REMOTE"
    adf_push_pair "$ADF_KIND push x:main" "$A" x:main
    printf 'more\n' > "$A/NOTES2.md"; git -C "$A" add -A && git -C "$A" commit -q --no-verify -m "docs: more"
    adf_cmp "$ADF_KIND frame one past the tip, remote tip" "$ADF_CUR" "$A" --until x --remote-tip "$ADF_REMOTE"
    adf_push_pair "$ADF_KIND push x:main, one commit later" "$A" x:main
    git -C "$A" checkout -q main
    # the octopus with its stamp written down (spec 0212 item 2), and its control
    for ADF_V in 2.15.0 2.10.0 absent; do
      git -C "$A" checkout -q -B "oct-$ADF_V" main
      for ADF_BR in a b; do
        git -C "$A" checkout -q -b "docs-$ADF_V-$ADF_BR" "oct-$ADF_V" && printf '%s\n' "$ADF_BR" > "$A/$ADF_BR.md" \
          && git -C "$A" add -A && git -C "$A" commit -q --no-verify -m "docs $ADF_BR"
      done
      git -C "$A" checkout -q "oct-$ADF_V"
      git -C "$A" merge -q --no-ff --no-commit "docs-$ADF_V-a" "docs-$ADF_V-b" > /dev/null 2>&1
      if [[ "$ADF_V" == absent ]]; then jq 'del(.plugin)' "$A/.claude/sdd.json" > "$A/s.new"
      else jq --arg v "$ADF_V" '.plugin.version = $v' "$A/.claude/sdd.json" > "$A/s.new"; fi
      mv "$A/s.new" "$A/.claude/sdd.json"; git -C "$A" add -A && git -C "$A" commit -q --no-verify -m "an octopus" > /dev/null 2>&1
      adf_cmp "$ADF_KIND octopus stamp $ADF_V" "$ADF_CUR" "$A" --until "oct-$ADF_V"
      git -C "$A" checkout -q main
    done
    # the configuration read (spec 0212 item 5): the working tree's roles edited, then the commit's
    git -C "$A" checkout -q -B cfg main
    mkdir -p "$A/src"; printf 'direct\n' > "$A/src/direct.js"
    git -C "$A" add -A && git -C "$A" commit -q --no-verify -m "feat: straight onto the trunk"
    jq '.roles = {"tests": "tests"}' "$A/.claude/sdd.json" > "$A/s.new" && cp "$A/.claude/sdd.json" "$A/s.keep" && mv "$A/s.new" "$A/.claude/sdd.json"
    adf_cmp "$ADF_KIND config working tree" "$ADF_CUR" "$A" --until cfg
    adf_cmp "$ADF_KIND config from the tip" "$ADF_CUR" "$A" --until cfg --config-from "$(git -C "$A" rev-parse cfg)"
    adf_cmp "$ADF_KIND config from a missing commit" "$ADF_CUR" "$A" --until cfg --config-from 0123456789abcdef0123456789abcdef01234567
    mv "$A/s.keep" "$A/.claude/sdd.json"
    # a control character in a file name, committed straight onto a role path (spec 0212 item 4); a
    # TAB, and 0x01, ESC and DEL beside it (spec 0220, fix round 6, the third leg's F5)
    for ADF_CC in tab soh esc del; do
      git -C "$A" checkout -q -B "ctl-$ADF_CC" main
      case "$ADF_CC" in tab) ADF_CB="$(printf '\t')" ;; soh) ADF_CB="$(printf '\001')" ;; esc) ADF_CB="$(printf '\033')" ;; del) ADF_CB="$(printf '\177')" ;; esac # printf, never $'...': bash 3.2 mishandles \001 and \177 there
      if printf 'x\n' > "$A/src/a${ADF_CB}b.js" 2>/dev/null; then
        git -C "$A" add -A && git -C "$A" commit -q --no-verify -m "feat: a $ADF_CC in a name" > /dev/null 2>&1
        adf_cmp "$ADF_KIND control character ($ADF_CC)" "$ADF_CUR" "$A" --until "ctl-$ADF_CC"
      fi
      git -C "$A" checkout -q main
    done
    # the pushes of an ordinary trunk: clean, then a direct commit refused
    adf_push_pair "$ADF_KIND push main, clean" "$A" main
    git -C "$A" merge -q --ff-only cfg 2>/dev/null || git -C "$A" reset -q --hard cfg
    adf_push_pair "$ADF_KIND push main, a direct commit" "$A" main
  else
    bad "0213 differential half B ($ADF_KIND): fixture" "the fixture did not build"
  fi
done
# the forge check over a compliant close and an unclosed branch, its stamped audit swapped
FC_DIFF_SCRIPT="$ROOT/scripts/forge-check.sh"
for ADF_FC in closed open; do
  F="$WORK/adf-fc-$ADF_FC-src"; rm -rf "$F"; mkdir -p "$F/src" "$F/specs" "$F/.claude/hooks" "$F/.githooks"
  git -C "$F" init -q; git -C "$F" symbolic-ref HEAD refs/heads/main
  git -C "$F" config user.email "tests@example.invalid"; git -C "$F" config user.name "Setlist Tests"; git -C "$F" config commit.gpgsign false
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$F/.claude/sdd.json"
  cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$ROOT/templates/git-hooks/pre-push" \
     "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$F/.githooks/"
  cp "$ROOT/scripts/trunk-audit.sh" "$FC_DIFF_SCRIPT" "$F/.claude/hooks/"
  printf '# Spec 0001 - thing\n\nStatus: ACTIVE\n\n## Goal\nBuild the thing.\n\n## Closing report\n- pending\n' > "$F/specs/0001-thing.md"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n' > "$F/specs/STATUS.md"
  printf 'seed\n' > "$F/seed.txt"
  git -C "$F" add -A >/dev/null; git -C "$F" -c core.hooksPath=/dev/null commit -qm seed >/dev/null 2>&1
  git -C "$F" checkout -q -b spec/0001-thing
  printf 'work\n' > "$F/src/FEATURE.txt"
  git -C "$F" add -A >/dev/null; git -C "$F" -c core.hooksPath=/dev/null commit -qm work >/dev/null 2>&1
  if [[ "$ADF_FC" == closed ]]; then
    printf '# Spec 0001 - thing\n\nStatus: CLOSED\n\n## Goal\nBuild it.\n\n## Closing report\n\n- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n```\n\n- QA Pass 2 (human): done\n\n- Architecture diagram: no impact\n' > "$F/specs/0001-thing.md"
    printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | shipped |\n' > "$F/specs/STATUS.md"
    git -C "$F" add -A >/dev/null; git -C "$F" -c core.hooksPath=/dev/null commit -qm "close 0001" >/dev/null 2>&1
  fi
  git -C "$F" checkout -q main
  # one fixture, copied, so both readings see the same commits; only the stamped audit differs
  for k in cur ven; do
    F="$WORK/adf-fc-$ADF_FC-$k"; rm -rf "$F"; cp -R "$WORK/adf-fc-$ADF_FC-src" "$F"
    [[ "$k" == cur ]] || cp "$ADF_VENDORED" "$F/.claude/hooks/trunk-audit.sh"
    (cd "$F" && env -u CLAUDE_PLUGIN_ROOT bash "$F/.claude/hooks/forge-check.sh" --instance "$F" --base main --head spec/0001-thing --forge none) \
      > "$WORK/adf-fc-$ADF_FC-$k.o" 2> "$WORK/adf-fc-$ADF_FC-$k.e"; printf '%s' "$?" > "$WORK/adf-fc-$ADF_FC-$k.rc"
    # the forge check names its own scratch clone, a fresh mktemp directory per run
    sed -i.bak -e "s|$F|<copy>|g" -e 's|setlist-forge-check\.[A-Za-z0-9]*|setlist-forge-check.<scratch>|g' "$WORK/adf-fc-$ADF_FC-$k.o" "$WORK/adf-fc-$ADF_FC-$k.e"
    if [[ "$k" == ven ]]; then for s in o e; do ! grep -q -e "$FROZEN_SIGPIPE_RE" "$WORK/adf-fc-$ADF_FC-$k.$s" || norm_frozen_sigpipe "$WORK/adf-fc-$ADF_FC-$k.$s"; done; fi   # the vendored side only (spec 0180, E-l)
  done
  ADF_N=$((ADF_N + 1))
  for s in o e; do norm_next_line "$WORK/adf-fc-$ADF_FC-cur.$s"; norm_next_line "$WORK/adf-fc-$ADF_FC-ven.$s"; done # the declared delta of the Next line
  for s in o e rc; do
    cmp -s "$WORK/adf-fc-$ADF_FC-cur.$s" "$WORK/adf-fc-$ADF_FC-ven.$s" \
      || ADF_BAD="$ADF_BAD [forge check $ADF_FC, $s: $(diff "$WORK/adf-fc-$ADF_FC-cur.$s" "$WORK/adf-fc-$ADF_FC-ven.$s" | sed -n '2p' | cut -c1-200); bytes: $(adf_bytes "$WORK/adf-fc-$ADF_FC-cur.$s" "$WORK/adf-fc-$ADF_FC-ven.$s")]"
  done
done
if [[ -z "$ADF_BAD" && "$ADF_N" -ge 40 ]]; then
  ok "0213 differential half B: $ADF_N readings over the frame's shapes, 0212's, pre-push and the forge check, the vendored and the current audit byte-identical (stdout and stderr apart, exit status)"
else
  bad "0213 differential half B: the vendored and the current audit byte-identical over the corpus" "$ADF_N readings:${ADF_BAD:- none differed, but fewer than 40 ran}"
fi
# THE INSTRUMENT'S OWN CONTROL: a copy of the current audit with one byte of one message
# changed, laid out as the plugin tree is, must read as a difference naming that line.
ADF_MUT="$WORK/adf-mut"; mkdir -p "$ADF_MUT/scripts" "$ADF_MUT/templates/git-hooks"
sed 's/nothing to audit yet/nothing to audit yet!/' "$SCRIPTS/trunk-audit.sh" > "$ADF_MUT/scripts/trunk-audit.sh"
cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$ADF_MUT/templates/git-hooks/"
ADF_SAVED_BAD="$ADF_BAD"; ADF_BAD=""
A="$WORK/adf-ctl"
if adf_inst "$A" record; then
  adf_cmp "control" "$ADF_MUT/scripts/trunk-audit.sh" "$A"
  case "$ADF_BAD" in
    *"control: rc 0/0; stdout"*"nothing to audit yet!"*)
      ok "0213 differential control: one changed byte in one message reads as a difference naming that line" ;;
    *) bad "0213 differential control: one changed byte in one message reads as a difference naming that line" "read:${ADF_BAD:- no difference}" ;;
  esac
else
  bad "0213 differential control: fixture" "the fixture did not build"
fi
ADF_BAD="$ADF_SAVED_BAD"
fi; shard_region_end
# <<< SHARD-END audit-differential-0213

# =============================================================================
# THE AUDIT REFUSES WITHOUT ITS LIBRARY, BY NAME (spec 0213, ruling Q2). The audit sources the
# hook library found by its own path, and refuses SLH-AUDIT-LIBRARY at exit 2 when the library is
# absent or declares another interface. The refresh delivers the audit unconditionally and
# .githooks/ only when it arms, so two shapes put an audit where its library is not: an instance
# stamped below the top of its working tree (no .githooks/ at all), and a linked worktree whose
# checked-out library predates the audit the refresh wrote beside it. Read red first by hand on
# the bytes of 15388cdf (each ran alone and reported, rc 0; spec 0213's Progress quotes both).
# =============================================================================
# >>> SHARD-BEGIN audit-library-0213 cost=3
if shard_region audit-library-0213; then
AL_ANS="$WORK/al.answers"
printf 'project_name=Lib\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$AL_ANS"
# (a) below the top of its working tree, the library taken away by hand (since spec 0227 the stamp
# delivers it there with the audit, so the absence is built, as (b) builds an older library)
AL_O="$WORK/al-outer"
git init -q "$AL_O" && git -C "$AL_O" symbolic-ref HEAD refs/heads/main
git -C "$AL_O" config user.email a@x.test; git -C "$AL_O" config user.name a
printf 'x\n' > "$AL_O/README"; git -C "$AL_O" add -A && git -C "$AL_O" commit -qm outer
bash "$ROOT/scripts/stamp.sh" "$AL_ANS" "$AL_O/sub" > "$WORK/al-sub.log" 2>&1
git -C "$AL_O" add -A && git -C "$AL_O" commit -qm "stamp sub" > /dev/null 2>&1
if [[ -f "$AL_O/sub/.claude/hooks/trunk-audit.sh" ]] && rm -f "$AL_O/sub/.githooks/setlist-hook-lib.sh"; then
  AL_OUT="$(bash "$AL_O/sub/.claude/hooks/trunk-audit.sh" "$AL_O/sub" 2>&1)"; AL_RC=$?
  if [[ "$AL_RC" -eq 2 && "$AL_OUT" == *"[SLH-AUDIT-LIBRARY]: there is no hook library at "*"/sub/.githooks/setlist-hook-lib.sh, so this audit audited nothing"* ]]; then
    ok "0213 library a: an instance below the top of its working tree carries the audit and no library, and the audit refuses by name"
  else
    bad "0213 library a: an instance below the top of its working tree carries the audit and no library, and the audit refuses by name" "rc=$AL_RC: $(printf '%s' "$AL_OUT" | tr '\n' ' ' | cut -c1-300)"
  fi
else
  bad "0213 library a: fixture" "the stamp below the top did not leave the audit without .githooks/: $(tr '\n' ' ' < "$WORK/al-sub.log" | cut -c1-200)"
fi
# (b) a linked worktree: the checked-out library is the cut's (no interface), the audit the new one
AL_M="$WORK/al-main"
bash "$ROOT/scripts/stamp.sh" "$AL_ANS" "$AL_M" > /dev/null 2>&1
git -C "$AL_M" init -q 2>/dev/null && git -C "$AL_M" symbolic-ref HEAD refs/heads/main
git -C "$AL_M" config user.email a@x.test; git -C "$AL_M" config user.name a
grep -v '^SLH_LIB_INTERFACE=' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" > "$AL_M/.githooks/setlist-hook-lib.sh"
git -C "$AL_M" add -A && git -C "$AL_M" commit -qm "stamp, an older library" > /dev/null 2>&1
git -C "$AL_M" worktree add -q "$WORK/al-wt" -b wt > /dev/null 2>&1
if [[ -f "$WORK/al-wt/.githooks/setlist-hook-lib.sh" ]]; then
  cp "$SCRIPTS/trunk-audit.sh" "$WORK/al-wt/.claude/hooks/trunk-audit.sh"
  # The interface the audit reads is read from the audit, not typed here (2 to 3 in spec 0224, E5).
  AL_OUT="$(bash "$WORK/al-wt/.claude/hooks/trunk-audit.sh" "$WORK/al-wt" 2>&1)"; AL_RC=$?
  if [[ "$AL_RC" -eq 2 && "$AL_OUT" == *"[SLH-AUDIT-LIBRARY]: the hook library at "*"/al-wt/.githooks/setlist-hook-lib.sh declares interface none, and this audit reads interface $(sed -n 's/^SLH_AUDIT_WANTS_INTERFACE=//p' "$SCRIPTS/trunk-audit.sh")"* ]]; then
    ok "0213 library b: a linked worktree whose library predates the audit beside it is refused by name, not read with the older predicates"
  else
    bad "0213 library b: a linked worktree whose library predates the audit beside it is refused by name, not read with the older predicates" "rc=$AL_RC: $(printf '%s' "$AL_OUT" | tr '\n' ' ' | cut -c1-300)"
  fi
  # (c) the control: the same worktree with the library the audit came with reads as before
  cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$WORK/al-wt/.githooks/setlist-hook-lib.sh"
  AL_OUT="$(bash "$WORK/al-wt/.claude/hooks/trunk-audit.sh" "$WORK/al-wt" 2>&1)"; AL_RC=$?
  if [[ "$AL_RC" -eq 0 && "$AL_OUT" == *"nothing to audit yet"* && "$AL_OUT" != *SLH-AUDIT-LIBRARY* ]]; then
    ok "0213 library c: with the library it came with, the same audit in the same worktree reads as it did"
  else
    bad "0213 library c: with the library it came with, the same audit in the same worktree reads as it did" "rc=$AL_RC: $(printf '%s' "$AL_OUT" | tr '\n' ' ' | cut -c1-300)"
  fi
else
  bad "0213 library b: fixture" "the linked worktree did not build"
fi
# (d) and (e), the refresh over a linked worktree, retired with spec 0227: the refresh delivers the
# whole set there, so (d)'s kept audit and kept version are false by design; (e) is carried to
# test/suite/27-delivery-0227.sh as the proof case's control.
fi; shard_region_end
# <<< SHARD-END audit-library-0213
