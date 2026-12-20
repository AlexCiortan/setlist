#!/usr/bin/env bash
# test/suite/07-pre-push-and-suite-audits.sh: shard 7 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# THE OPT-IN PRE-PUSH HOOK (1.0.5, Tier 3 Stage A's delivery half)
# Both directions, plus the refusal that matters most: a check that cannot
# find its own tool must NOT exit 0.
# =============================================================================
# >>> SHARD-BEGIN prepush-suite-audits-07 cost=6
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region prepush-suite-audits-07; then

PP="$ROOT/templates/git-hooks/pre-push"
# STDIN IS CLOSED ON EVERY HAND-INVOCATION OF pre-push, and it must be.
#
# git feeds pre-push its refspecs on stdin. A test that invokes the hook
# directly supplies none, and `read` then BLOCKS until EOF: with stdin inherited
# from a pipe that never closes, the suite hangs forever rather than failing.
# Measured 2026-08-07: a suite run sat for 90 minutes inside this fixture with
# no output. The hook already handles empty stdin as its documented
# hand-invocation path, so </dev/null is what the test owed it.
PPD="$WORK/prepush-clean"; audit_fixture "$PPD" clean
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPD' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' </dev/null"
expect_script "pre-push a: a compliant trunk is allowed to push" 0

PPD="$WORK/prepush-dirty"; audit_fixture "$PPD" direct
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPD' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' </dev/null"
expect_script "pre-push b: feature code straight on the trunk refuses the push" 1 "did not arrive through a"

run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPD' && SETLIST_SKIP_TRUNK_AUDIT=1 CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' </dev/null"
expect_script "pre-push c: the documented escape hatch works and says so" 0 "skipped by SETLIST_SKIP"

run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPD' && bash '$PP' </dev/null"
expect_script "pre-push d: unable to find its own tool, it REFUSES rather than passing" 1 "has not passed"

# THE "AUDIT COULD NOT RUN" BRANCH IS REACHABLE (v1.7 gate, adversarial review F11).
#
# It was dead code: `RC=$?` sat after `if bash "$AUDIT" ...; then exit 0; fi`,
# and the status of an if-compound whose condition FAILED and which has no else
# branch is 0, not the condition's status. So RC was always 0, the RC==2 test
# never fired, and an audit that could not run at all was reported to the
# operator as "the trunk carries work that did not arrive through a closed spec",
# which is a statement about their history that nobody had checked.
#
# Not a bypass: both paths refuse, so the push is still blocked. It is a wrong
# diagnostic, which sends someone to rewrite history that may be perfectly fine.
PPD="$WORK/prepush-audit2"; audit_fixture "$PPD" clean
mkdir -p "$WORK/fakeplugin/scripts"
printf '#!/usr/bin/env bash\nprintf "trunk-audit.sh: simulated INVALID\\n" >&2\nexit 2\n' \
  > "$WORK/fakeplugin/scripts/trunk-audit.sh"
chmod +x "$WORK/fakeplugin/scripts/trunk-audit.sh"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPD' && CLAUDE_PLUGIN_ROOT='$WORK/fakeplugin' bash '$PP' </dev/null"
if [[ "$SCRIPT_RC" -eq 1 && "$SCRIPT_OUT" == *"simulated INVALID"* && "$SCRIPT_OUT" != *"did not arrive through a closed spec"* ]]; then
  ok "pre-push f: an audit that CANNOT RUN is reported in its own words, not as a dirty trunk"
else bad "pre-push f: an audit that CANNOT RUN is reported in its own words, not as a dirty trunk" "rc $SCRIPT_RC: ${SCRIPT_OUT:-<empty>}"; fi

PPD="$WORK/prepush-noinstance"; rm -rf "$PPD"; mkdir -p "$PPD"; git_init "$PPD"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPD' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' </dev/null"
expect_script "pre-push e: a repo that is not a framework instance is untouched" 0

# THE EMPTY-REMOTE FIRST-PUSH GAP (plugin-2.0.0 adversarial review, F1).
#
# On a FIRST push to an empty remote, `ls-remote --symref <remote> HEAD` prints
# nothing, so REMOTE_TRUNK is empty and REMOTE_UNREACHABLE is 0. A pushed branch
# whose name is not the local trunk used to miss PUSH_REFS, control fell through
# to auditing the LOCAL trunk, and unclosed feature code was ALLOWED onto the
# remote's about-to-be default branch, a ref the push never touched. The fix
# detects the empty remote (no HEAD symref AND no branch refs) and audited EVERY
# pushed ref as a trunk candidate. SINCE SPEC 0203 (the empty-remote retirement) it
# audits the DECLARED trunk alone and names every other pushed branch unaudited by
# SLH-REF-NOT-AUDITED: a spec branch is no longer refused as if it were the trunk,
# and the fall-through to the local trunk stays closed (nothing is audited in its
# place, and the report says so). These invoke the hook the way git does, with a
# remote name and stdin refspecs, against a real bare remote, because the fall-
# through only exists on that path (the </dev/null tests above cannot reach it).
ZERO=0000000000000000000000000000000000000000
PPE="$WORK/prepush-emptyremote"; audit_fixture "$PPE" clean
git -C "$PPE" checkout -q -b spec/0009-raw
printf 'raw feature, no closed spec\n' >> "$PPE/src/f.js"
git -C "$PPE" add -A && git -C "$PPE" commit -qm "raw feature straight on a spec branch"
FOID="$(git -C "$PPE" rev-parse spec/0009-raw)"
MOID="$(git -C "$PPE" rev-parse main)"

# g: a feature branch pushed FIRST to an EMPTY remote is named unaudited, never audited as the
# trunk (spec 0203; until then it was audited as a trunk candidate and refused, F1's fix).
git init --bare -q "$WORK/emptyremote-g.git"
git -C "$PPE" remote add origin_g "$WORK/emptyremote-g.git"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPE' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_g '$WORK/emptyremote-g.git' <<< 'refs/heads/spec/0009-raw $FOID refs/heads/spec/0009-raw $ZERO'"
expect_script "pre-push g: a feature branch pushed alone to an EMPTY remote is named unaudited, not audited as the trunk (0203)" 0 "SLH-REF-NOT-AUDITED" "refs/heads/spec/0009-raw"

# j: the trunk and a spec branch pushed together to an EMPTY remote: the declared trunk is
# audited (clean, so allowed) and the spec branch is named unaudited (spec 0203).
git init --bare -q "$WORK/emptyremote-j.git"
git -C "$PPE" remote add origin_j "$WORK/emptyremote-j.git"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPE' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_j '$WORK/emptyremote-j.git' <<< 'refs/heads/main $MOID refs/heads/main $ZERO
refs/heads/spec/0009-raw $FOID refs/heads/spec/0009-raw $ZERO'"
expect_script "pre-push j: the trunk and a spec branch pushed together to an EMPTY remote: the trunk audited clean, the spec branch named unaudited (0203)" 0 "SLH-REF-NOT-AUDITED" "refs/heads/spec/0009-raw" "audited"

# k (control): unspecced work on the declared trunk pushed to an EMPTY remote is refused, before
# and after spec 0203.
PPK="$WORK/prepush-emptyremote-k"; audit_fixture "$PPK" direct
git init --bare -q "$WORK/emptyremote-k.git"
git -C "$PPK" remote add origin_k "$WORK/emptyremote-k.git"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPK' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_k '$WORK/emptyremote-k.git' <<< 'refs/heads/main $(git -C "$PPK" rev-parse main) refs/heads/main $ZERO'"
expect_script "pre-push k (control): unspecced work on the trunk pushed to an EMPTY remote is refused" 1 "did not arrive through a"

# h: a clean trunk pushed first to an EMPTY remote still bootstraps (allow).
git init --bare -q "$WORK/emptyremote-h.git"
git -C "$PPE" remote add origin_h "$WORK/emptyremote-h.git"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPE' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_h '$WORK/emptyremote-h.git' <<< 'refs/heads/main $MOID refs/heads/main $ZERO'"
expect_script "pre-push h: a clean trunk pushed first to an EMPTY remote still bootstraps (allow)" 0

# i: the same feature branch pushed to a NON-EMPTY remote (has a default) is an
# ordinary spec-branch push: content-scanned, NOT trunk-audited, allowed. This is
# the other direction, proving the fix did not widen the audit past the empty case.
git init --bare -q "$WORK/nonempty-i.git"
git -C "$PPE" remote add origin_i "$WORK/nonempty-i.git"
git -C "$PPE" push -q origin_i main:refs/heads/main
git -C "$WORK/nonempty-i.git" symbolic-ref HEAD refs/heads/main
git -C "$PPE" fetch -q origin_i
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPE' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_i '$WORK/nonempty-i.git' <<< 'refs/heads/spec/0009-raw $FOID refs/heads/spec/0009-raw $ZERO'"
expect_script "pre-push i: a feature branch pushed to a NON-EMPTY remote is an ordinary spec push, allowed" 0

# n: A PUSH THAT CARRIES NO TRUNK REF DOES NOT AUDIT THE LOCAL TRUNK (spec 0220, fix round 18, the twelfth
# leg's F7). The hook's last arm audited the LOCAL trunk whenever no pushed line named the trunk, so a
# clean branch pushed from a clone whose main held unpushed direct work was refused for work it did not
# carry, the shape the empty-remote arm and PP-13 already refuse to read. A push whose lines name no
# trunk now says so and stands on the scan and the approval walk (n1); a push of the trunk from the same
# clone (n2) and a call by hand with no lines (n3) still audit it and refuse.
PPN="$WORK/prepush-notrunk"; audit_fixture "$PPN" clean
PPN_C="$(git -C "$PPN" rev-parse main)"
git init --bare -q "$WORK/notrunk-n.git"
git -C "$PPN" remote add origin_n "$WORK/notrunk-n.git"
git -C "$PPN" push -q origin_n main:refs/heads/main
git -C "$WORK/notrunk-n.git" symbolic-ref HEAD refs/heads/main
git -C "$PPN" fetch -q origin_n
printf 'direct\n' > "$PPN/src/direct.js"; git -C "$PPN" add -A && git -C "$PPN" -c core.hooksPath=/dev/null commit -qm "direct feature on the trunk"
git -C "$PPN" checkout -q -b notes "$PPN_C"; printf 'notes\n' > "$PPN/notes.txt"
git -C "$PPN" add -A && git -C "$PPN" -c core.hooksPath=/dev/null commit -qm "docs: notes"
PPN_N="$(git -C "$PPN" rev-parse notes)"; PPN_M="$(git -C "$PPN" rev-parse main)"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPN' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_n '$WORK/notrunk-n.git' <<< 'refs/heads/notes $PPN_N refs/heads/notes $ZERO'"
expect_script "pre-push n1: a branch pushed while the local trunk holds unpushed direct work is not judged by that trunk, and the push says the trunk audit runs when the trunk is pushed" 0 "no pushed ref is the trunk" "the trunk audit runs when the trunk is pushed"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPN' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_n '$WORK/notrunk-n.git' <<< 'refs/heads/main $PPN_M refs/heads/main $PPN_C'"
expect_script "pre-push n2 (control): the trunk pushed from the same clone is audited and refused" 1 "SLH-DIRECT-COMMIT"
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPN' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' < /dev/null"
expect_script "pre-push n3 (control): a call by hand with no ref lines still audits the local trunk and refuses" 1 "SLH-DIRECT-COMMIT"

# DE14, the review-ref namespace (F4 of the 2.7.0 leg, fix round 1). The hook
# matches refs/heads/* and refs/tags/* and nothing else, so a push to Gerrit's
# refs/for/<branch> ran neither the content scan nor the trunk audit AND SAID
# NOTHING, leaving at exit 0 looking governed. The scope is unchanged by ruling,
# because teaching this hook another forge's ref grammar ships a spelling nobody
# here can exercise; what changed is the silence. Both directions in one case:
# the report fires by its CODE (never its prose, per the rule below), and the
# push is still ALLOWED, so a hook that has merely declined to audit a ref it
# does not own denies nothing. It reuses origin_i because a resolvable remote is
# what lets the rest of the hook run to its ordinary end.
run_script env -u CLAUDE_PLUGIN_ROOT bash -c "cd '$PPE' && CLAUDE_PLUGIN_ROOT='$ROOT' bash '$PP' origin_i '$WORK/nonempty-i.git' <<< 'refs/heads/main $MOID refs/for/main $ZERO'"
expect_script "pre-push reviewref: a push to a namespace this hook does not read is REPORTED by code and still allowed" 0 "SLH-REF-NOT-AUDITED"

# =============================================================================
# NO TEST MAY MATCH A DENY ON ITS PROSE (cut worklist 4.5): the scan that stood
# here was scoped to CG-SPEC-NOT-AUTHORED's message and left with the close gate
# in 2.8.0 (spec 0144), with the three cases that tested its own verdict rule.
# =============================================================================

# F4: THE SUITE MUST GIVE THE SAME VERDICT FROM ANY CWD, which line 9 of this
# file states as its usage. One read of its own path was relative, so run from
# anywhere but the repo root the scan above matched no file, parsed zero
# assertions and printed PASS, while the guard beside it turned the whole suite
# red on a healthy tree. Both directions of law 3 on a single line. Every other
# read in the file is rooted on $ROOT or $HOOKS; this pins that.
SUITE_SELF_REL="$(grep -hn 'test/run-tests\.sh' "${SUITE_FILES[@]}" 2>/dev/null \
  | grep -vE '^[0-9]+:[[:space:]]*#' | grep -vF '$SUITE_ROOT/test/run-tests.sh' || true)" # fail-open-ok: an empty result is the healthy case and is asserted as such below, never defaulted
assert_true "suite F4: every read of the suite's own file is rooted, not relative to the cwd" \
  "an unrooted self-read makes the verdict depend on the working directory: [$SUITE_SELF_REL]" \
  test -z "$SUITE_SELF_REL"

# =============================================================================
# APPENDIX C FIELD ORDERING (cut worklist 4.5)
#
# The close gate extracts the QA Pass 1 verdict block between two field markers,
# `QA Pass 1 report` and `QA Pass 2`. D4's migrations field and D5's
# open-criterion field must therefore land AFTER the QA Pass 2 field. D5's is the
# trap: it is ABOUT a blocked QA Pass 2 criterion, so its natural label begins
# with the exact string that TERMINATES the block, and placing it between the two
# anchors truncates the verdict out of the extraction and rebuilds the false
# denial plugin 1.0.2 shipped a fix for.
#
# Pinned behaviourally rather than by grepping Appendix C, so the guard holds
# whatever wording the fields end up with.
# =============================================================================
# The STRUCTURAL half: the fields v1.7 actually added must sit after the QA Pass
# 2 marker in Appendix C itself. The behavioural cases below pin the RULE; this
# pins the EDITION obeying it, which is the thing a future edit would break.
APXC="$(bash "$SCRIPTS/part.sh" appendix-c 2>/dev/null)"  # the three edition files at the root (spec 0191)
apxc_line() { printf '%s\n' "$APXC" | grep -nE "$1" | head -n1 | cut -d: -f1; }
QA1_LN="$(apxc_line '^[-*+[:space:]]*QA Pass 1 report')"
QA2_LN="$(apxc_line '^[-*+[:space:]]*QA Pass 2')"
assert_true "appendix C structure: both QA field markers are present to order against" \
  "one of the anchors is missing, so the ordering assertions below would compare against nothing" \
  test -n "$QA1_LN" -a -n "$QA2_LN"
for apxc_field in 'Open mandatory criterion' 'Migrations'; do
  FLN="$(apxc_line "^[-*+[:space:]]*${apxc_field}")"
  if [[ -z "$FLN" ]]; then
    bad "appendix C structure: the '$apxc_field' field exists" "no such field in Appendix C"
  elif [[ "$FLN" -gt "$QA2_LN" ]]; then
    ok "appendix C structure: '$apxc_field' lands after the QA Pass 2 marker"
  else
    bad "appendix C structure: '$apxc_field' lands after the QA Pass 2 marker" \
        "it sits at line $FLN, between the QA anchors ($QA1_LN and $QA2_LN), which truncates the verdict out of the close gate's extraction"
  fi
done
# And the label itself must not begin with the terminating string, belt and
# braces: a field named "QA Pass 2 criterion ..." placed correctly today becomes
# the trap the moment anybody reorders the section.
if printf '%s\n' "$APXC" | grep -qE '^[-*+[:space:]]*QA Pass 2 [A-Za-z]'; then
  bad "appendix C structure: no Closing-report field label begins with the block terminator" \
      "a field label starting 'QA Pass 2 ...' would end the QA extraction wherever it sits"
else
  ok "appendix C structure: no Closing-report field label begins with the block terminator"
fi

# The public README edition invariant and its publish gate, moved here from shard
# 05 in spec 0144 when that shard left with commit-gate.sh; neither reads a gate.
# =============================================================================
# THE PUBLIC README NAMES EXACTLY ONE EDITION (found in external review)
#
# publish/README.public.md line 12 said "edition v1.6" while four other lines in
# the same file said v1.7, so a publish would have named the shipping edition
# wrong in its opening paragraph. The staged export passed anyway, and THAT is
# the finding: publish-setlist.sh checked the README CONTAINS "edition v1.7" and
# never checked for the absence of a prior one, while CLAUDE.md describes the
# script as refusing "if publish/README.public.md still names a prior edition
# version". The description claimed more than the check did.
#
# Same class as the lifecycle-list drift this branch already caught: a fix that
# covered every copy somebody thought of. Two assertions, because they fail for
# different reasons: the INVARIANT (the file names one edition) runs on every
# commit and would have caught the defect the day it was written, and the GATE
# (the publish script refuses a stale one) is what stops it reaching a publish.
# =============================================================================
PUBR="$SUITE_ROOT/publish/README.public.md"
if [[ ! -f "$PUBR" ]]; then
  skip "public README edition: SKIPPED, publish/ is absent (expected in the public repo, which does not carry the publish tooling)"
else
  ED_V="$(grep -oE '^\*\*Edition v[0-9]+\.[0-9]+' "$ROOT/setlist.md" | head -n1 | grep -oE 'v[0-9]+\.[0-9]+' || true)"
  assert_true "public README edition: the edition version was resolved from setlist.md" \
    "the Edition header could not be parsed, so the comparison below would compare against nothing" \
    test -n "$ED_V"
  # THE CLAIM LIVES ON ONE LINE, and the invariant is anchored there (narrowed
  # 2026-08-29 by owner ruling; the gate in publish-setlist.sh carries the full
  # reasoning and the cost). The self-description is the document's statement
  # about which edition users are getting; a provenance citation elsewhere
  # ("since v1.7") is a statement about when a claim was first made, and the
  # old whole-file rule could not tell those apart.
  PUB_SELF="$(grep -n 'The current edition of the framework document is' "$PUBR" | head -n1 || true)"
  PUB_SELF_EDS="$(printf '%s\n' "$PUB_SELF" | sed -E 's/v[0-9]+\.[0-9]+\.[0-9]+/ /g' | grep -oE 'v[0-9]+\.[0-9]+' | sort -u || true)"
  PUB_SELF_STALE="$(printf '%s\n' "$PUB_SELF_EDS" | grep -v '^$' | grep -vx "$ED_V" || true)"
  if [[ -n "$PUB_SELF" && -z "$PUB_SELF_STALE" && -n "$PUB_SELF_EDS" ]]; then
    ok "public README edition: the self-description names $ED_V and no other edition"
  else
    bad "public README edition: the self-description names $ED_V and no other edition" \
        "line=[${PUB_SELF:-<absent>}] stale=[$(printf '%s' "$PUB_SELF_STALE" | tr '\n' ' ')]; an absent line is a failure, not a pass, because a check that cannot find its subject has not checked it"
  fi

  # THE SECOND CHECK, weaker and stated as such: every OTHER two-component
  # version must sit in a provenance construction. A bare stale version
  # anywhere in the file still fails, so the narrowing bought the ratified
  # boundary sentence and not a general exemption. Two-component versions only,
  # and never part of a three-component one, so a plugin version like v1.1.0 is
  # not mistaken for an edition.
  PUB_EDS="$(sed -E 's/v[0-9]+\.[0-9]+\.[0-9]+/ /g' "$PUBR" | sed -E 's/(since|in) v[0-9]+\.[0-9]+/ /g' | grep -oE 'v[0-9]+\.[0-9]+' | sort -u || true)"
  PUB_STALE="$(printf '%s\n' "$PUB_EDS" | grep -v '^$' | grep -vx "$ED_V" || true)"
  if [[ -z "$PUB_STALE" ]]; then
    ok "public README edition: no BARE stale edition version outside a provenance citation"
  else
    bad "public README edition: no BARE stale edition version outside a provenance citation" \
        "it also names: $(printf '%s' "$PUB_STALE" | tr '\n' ' ')"
  fi

  # THE NARROWING IS NOT A HOLE, asserted rather than promised: a stale edition
  # planted BARE in the file must still fail the second check. Without this the
  # narrowing above is a claim about what the gate still catches, made by the
  # person who narrowed it.
  PUBN="$WORK/pub-narrow.md"; sed -e 's/$/ /' "$PUBR" > "$PUBN"
  printf 'This project has been on edition v0.9 for a while.\n' >> "$PUBN"
  PUBN_EDS="$(sed -E 's/v[0-9]+\.[0-9]+\.[0-9]+/ /g' "$PUBN" | sed -E 's/(since|in) v[0-9]+\.[0-9]+/ /g' | grep -oE 'v[0-9]+\.[0-9]+' | sort -u || true)"
  if printf '%s\n' "$PUBN_EDS" | grep -qx 'v0.9'; then
    ok "public README edition control: a BARE stale version planted in the file is still caught after the narrowing"
  else
    bad "public README edition control: a BARE stale version planted in the file is still caught after the narrowing" \
        "the narrowing let a bare stale edition through, which is a hole and not a scoping decision"
  fi
fi

# The GATE itself, extracted verbatim from publish-setlist.sh and driven against
# a seeded stale README. Extracted rather than reimplemented, for the reason the
# CI scope check gives: a copy drifts, and then the test asserts things about a
# gate that is no longer the one running.
PUBSH="$SUITE_ROOT/publish/publish-setlist.sh"
if [[ ! -f "$PUBSH" ]]; then
  skip "public README gate: SKIPPED, publish/ is absent (expected in the public repo)"
else
  PG="$WORK/pubgate"; rm -rf "$PG"; mkdir -p "$PG"
  awk '/# >>> EDITION-STRING-GATE-BEGIN/{f=1;next} /# <<< EDITION-STRING-GATE-END/{f=0} f' "$PUBSH" > "$PG/gate.sh"
  if [[ ! -s "$PG/gate.sh" ]]; then
    bad "public README gate: the EDITION-STRING-GATE markers exist in publish-setlist.sh" \
        "could not extract the gate; missing or renamed markers mean this check cannot run, which is a failure rather than a pass"
  else
    # THE SELF-DESCRIPTION LINE IS NOW THE GATE'S SUBJECT, so every fixture
    # carries one. That is not fixture bookkeeping: the gate anchors there
    # structurally (narrowed 2026-08-29), and a fixture without the line would
    # exercise only the absent-subject refusal and say nothing about the rule.
    SELF='The current edition of the framework document is setlist.md (edition v9.9).'

    # Clean: only the current edition. Must PASS.
    printf '%s\nSetlist, the current one.\n' "$SELF" > "$PG/README.public.md"
    if ( SCRIPT_DIR="$PG" EDITION_V="v9.9" bash "$PG/gate.sh" ) >/dev/null 2>&1; then
      ok "public README gate: a README naming only the current edition is accepted"
    else
      bad "public README gate: a README naming only the current edition is accepted" "it refused a clean file (rc $?)"
    fi
    # Stale: names a prior edition too, BARE. Must REFUSE.
    printf '%s\nBut this line still says edition v9.8.\n' "$SELF" > "$PG/README.public.md"
    if ( SCRIPT_DIR="$PG" EDITION_V="v9.9" bash "$PG/gate.sh" ) >/dev/null 2>&1; then
      bad "public README gate: a README still naming a PRIOR edition is refused" \
          "it accepted a file naming v9.8 alongside v9.9, which is the defect this gate exists for"
    else
      ok "public README gate: a README still naming a PRIOR edition is refused"
    fi
    # THE SELF-DESCRIPTION ITSELF NAMING A STALE EDITION. This is the defect the
    # gate was written for and the one the narrowing must not have loosened.
    printf 'The current edition of the framework document is setlist.md (edition v9.8).\n' > "$PG/README.public.md"
    if ( SCRIPT_DIR="$PG" EDITION_V="v9.9" bash "$PG/gate.sh" ) >/dev/null 2>&1; then
      bad "public README gate: a SELF-DESCRIPTION naming a stale edition is refused" \
          "the narrowing let the gate's own founding defect through, which would be a hole and not a scoping decision"
    else
      ok "public README gate: a SELF-DESCRIPTION naming a stale edition is refused"
    fi
    # ABSENT SUBJECT IS A REFUSAL, NOT A PASS. A check that cannot find the line
    # it judges has not judged it, which is this project's own rule about its
    # own checks and the reason the narrowing is safe to make at all.
    printf 'Setlist, edition v9.9, with no self-description anywhere.\n' > "$PG/README.public.md"
    if ( SCRIPT_DIR="$PG" EDITION_V="v9.9" bash "$PG/gate.sh" ) >/dev/null 2>&1; then
      bad "public README gate: a README with NO self-description line is refused" \
          "the gate passed a file whose subject it could not find, which is the empty-result-as-verdict class"
    else
      ok "public README gate: a README with NO self-description line is refused"
    fi
    # A PROVENANCE CITATION IS NOT A CLAIM ABOUT THE CURRENT EDITION. This is
    # what the narrowing bought, asserted rather than assumed, and it is the
    # ratified boundary sentence's exact shape.
    printf '%s\nwhere this project has said the real boundary lives since v1.7.\n' "$SELF" > "$PG/README.public.md"
    if ( SCRIPT_DIR="$PG" EDITION_V="v9.9" bash "$PG/gate.sh" ) >/dev/null 2>&1; then
      ok "public README gate: a 'since vX.Y' provenance citation is accepted, which is what the narrowing bought"
    else
      bad "public README gate: a 'since vX.Y' provenance citation is accepted, which is what the narrowing bought" \
          "the gate still cannot tell a citation of when a claim was made from a claim about what users are getting"
    fi
    # A three-component plugin version must not be read as an edition.
    printf '%s\nplugin v9.8.1 is irrelevant here.\n' "$SELF" > "$PG/README.public.md"
    if ( SCRIPT_DIR="$PG" EDITION_V="v9.9" bash "$PG/gate.sh" ) >/dev/null 2>&1; then
      ok "public README gate: a three-component plugin version is not mistaken for an edition"
    else
      bad "public README gate: a three-component plugin version is not mistaken for an edition" \
          "it refused on v9.8.1, so the gate would block ordinary publishes"
    fi
  fi
fi
fi
# <<< SHARD-END prepush-suite-audits-07

# >>> SHARD-BEGIN audit-tally-callers cost=3
if shard_region audit-tally-callers; then
# A CALLER THAT READS THE AUDIT'S EXIT STATUS. Every audit prints one line counting what it audited before it
# ends at 0 or 1, so an exit of 0 or 1 without that line is an audit that stopped reading, and each caller reads
# it as "could not run". The stand-in audit prints its header and ends at 0 with no tally; each case also runs
# the real audit on the same clean trunk, which still passes.
atc_silent() { # atc_silent <file>: an audit that prints its header and exits 0 with no tally line
  printf '#!/usr/bin/env bash\nprintf "trunk-audit.sh: auditing main\\n  since: 0000000 (stub)\\n"\nexit 0\n' > "$1"; chmod +x "$1"
}
ATC_LINE='without the line that counts what it audited, so it did not finish reading'
# the forge check, on a pull request of one docs commit onto a clean trunk
ATC_F="$WORK/atc-fc"; audit_fixture "$ATC_F" clean
git -C "$ATC_F" checkout -qb docs/x; printf 'n\n' > "$ATC_F/notes.md"; git -C "$ATC_F" add -A
git -C "$ATC_F" -c core.hooksPath=/dev/null commit -qm "docs: a note"; git -C "$ATC_F" checkout -q main
mkdir -p "$WORK/atc-fake/scripts"; atc_silent "$WORK/atc-fake/scripts/trunk-audit.sh"
ATC_O1="$(env -u CLAUDE_PLUGIN_ROOT bash "$SCRIPTS/forge-check.sh" --instance "$ATC_F" --base main --head docs/x --forge none 2>&1)"; ATC_R1=$?
ATC_O2="$(CLAUDE_PLUGIN_ROOT="$WORK/atc-fake" bash "$SCRIPTS/forge-check.sh" --instance "$ATC_F" --base main --head docs/x --forge none 2>&1)"; ATC_R2=$?
if [[ "$ATC_R1" -eq 0 && "$ATC_R2" -eq 2 ]] && grep -qF "could not run: [SLH-AUDIT-CRASHED] the trunk audit ended at exit 0 $ATC_LINE" <<< "$ATC_O2"; then
  ok "0241 row 33: the forge check reads an audit that ended at 0 without its tally as could not run, and the real audit still passes"
else bad "0241 row 33: the forge check reads an audit that ended at 0 without its tally as could not run, and the real audit still passes" "real rc $ATC_R1, silent rc $ATC_R2: $(tail -2 <<< "$ATC_O2" | tr '\n' '|' | cut -c1-300)"; fi
# the refresh's --observe report, with this plugin's audit replaced by the stand-in in a copy of the tree
ATC_R="$WORK/atc-rf"; audit_fixture "$ATC_R" clean
mkdir -p "$WORK/atc-plug"; cp -R "$ROOT/scripts" "$ROOT/templates" "$ROOT/.claude-plugin" "$WORK/atc-plug/"
atc_silent "$WORK/atc-plug/scripts/trunk-audit.sh"
ATC_O1="$(bash "$SCRIPTS/refresh-instance.sh" --observe --role src "$ATC_R" 2>&1)"; ATC_R1=$?
ATC_O2="$(bash "$WORK/atc-plug/scripts/refresh-instance.sh" --observe --role src "$ATC_R" 2>&1)"; ATC_R2=$?
if [[ "$ATC_R1" -eq 0 && "$ATC_R2" -eq 1 ]] && grep -qF 'the audit could not read this history (exit 2):' <<< "$ATC_O2" && grep -qF "$ATC_LINE" <<< "$ATC_O2"; then
  ok "0241 row 33: refresh --observe reads an audit that ended at 0 without its tally as could not read, and the real audit still reads"
else bad "0241 row 33: refresh --observe reads an audit that ended at 0 without its tally as could not read, and the real audit still reads" "real rc $ATC_R1, silent rc $ATC_R2: $(tail -3 <<< "$ATC_O2" | tr '\n' '|' | cut -c1-300)"; fi
# pre-push, on a stamped instance: its first push (nothing after the baseline), a docs push through the real
# audit, and the same push with the stamped audit replaced by the stand-in
ATC_P="$WORK/atc-pp"; mkdir -p "$ATC_P"
printf 'project_name=atc\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$ATC_P/ans"
git init -q -b main "$ATC_P/i"; bash "$SCRIPTS/stamp.sh" "$ATC_P/ans" "$ATC_P/i" > "$ATC_P/stamp.log" 2>&1
git -C "$ATC_P/i" config user.email t@example.invalid; git -C "$ATC_P/i" config user.name t; git -C "$ATC_P/i" config commit.gpgsign false
git -C "$ATC_P/i" add -A; git -C "$ATC_P/i" commit -qm stamp --no-verify
git init -q --bare "$ATC_P/r.git"; git -C "$ATC_P/i" remote add origin "$ATC_P/r.git"
ATC_O1="$(env -u CLAUDE_PLUGIN_ROOT git -C "$ATC_P/i" push origin main 2>&1)"; ATC_R1=$?
if [[ "$ATC_R1" -eq 0 ]] && grep -q '^audited 0 commits on ' <<< "$ATC_O1" && grep -q 'nothing to audit yet' <<< "$ATC_O1"; then
  ok "0241 row 33: the first push of a freshly stamped instance, nothing to audit, passes through the tally reading"
else bad "0241 row 33: the first push of a freshly stamped instance, nothing to audit, passes through the tally reading" "rc $ATC_R1: $(tail -4 <<< "$ATC_O1" | tr '\n' '|' | cut -c1-300)"; fi
printf 'n\n' > "$ATC_P/i/notes.md"; git -C "$ATC_P/i" add -A; git -C "$ATC_P/i" commit -qm "docs: a note" --no-verify
ATC_O1="$(env -u CLAUDE_PLUGIN_ROOT git -C "$ATC_P/i" push --dry-run origin main 2>&1)"; ATC_R1=$?
if [[ "$ATC_R1" -eq 0 ]] && grep -q '^audited 1 commits on ' <<< "$ATC_O1"; then
  ok "0241 row 33: a docs push of the trunk through the real audit passes"
else bad "0241 row 33: a docs push of the trunk through the real audit passes" "rc $ATC_R1: $(tail -4 <<< "$ATC_O1" | tr '\n' '|' | cut -c1-300)"; fi
atc_silent "$ATC_P/i/.claude/hooks/trunk-audit.sh"
ATC_O2="$(env -u CLAUDE_PLUGIN_ROOT git -C "$ATC_P/i" push --dry-run origin main 2>&1)"; ATC_R2=$?
if [[ "$ATC_R2" -ne 0 ]] && grep -qF "the trunk audit ended at exit 0 $ATC_LINE" <<< "$ATC_O2" && ! grep -qF 'did not arrive through a closed spec' <<< "$ATC_O2"; then
  ok "0241 row 33: pre-push refuses a push whose audit ended at 0 without its tally, as an audit that could not run"
else bad "0241 row 33: pre-push refuses a push whose audit ended at 0 without its tally, as an audit that could not run" "rc $ATC_R2: $(tail -4 <<< "$ATC_O2" | tr '\n' '|' | cut -c1-300)"; fi
fi; shard_region_end
# <<< SHARD-END audit-tally-callers

# >>> SHARD-BEGIN next-line-tails-0246 cost=3
if shard_region next-line-tails-0246; then
# A REFUSAL ENDS ON ITS NEXT LINE. Each case reaches one refusal of the git hooks, the trunk audit or the forge
# check and reads the last line it printed: for a git hook the last line before the fixed line naming the refusal
# index (that line follows it whenever the library could be sourced), for the audit and the forge check the last
# line of stderr. That line must be the Next line naming what to do, word for word. Each case also reads a control
# the earlier generations share: the same fixture without the fault passing, or the refusal itself happening.
NL="$WORK/nl"; mkdir -p "$NL"
NL_TRAILER='setlist: look up a code in brackets above in the refusal index'
NL_TAIL15='the audit could not run (see above). Refusing the push.'
nl_last() { # nl_last <text>: the last line that is not the refusal-index line
  awk -v t="$NL_TRAILER" 'index($0, t) != 1 { l = $0 } END { print l }' <<< "$1"
}
nl_paired() { # nl_paired <text>: 0 when each coded refusal line (a report line is none) has a Next line before the next one
  awk '/^setlist report / { next }
       /^(setlist[^:]*|VIOLATION [^ ]+ ) *\[[A-Z0-9][A-Z0-9-]*\]/ { if (open) bad = 1; open = 1; n++; next }
       /^Next: / { open = 0 } END { exit (bad || open || n == 0) }' <<< "$1"
}
nl_run() { # nl_run <dir> <stdin> <command...>: run in <dir> without CLAUDE_PLUGIN_ROOT; what it prints in NL_OUT, exit in NL_RC
  # A hook's stdout and stderr both reach the terminal through git, so both are read; NL_ERR=1 reads stderr alone.
  local d="$1" in="$2"; shift 2
  if [[ "${NL_ERR:-0}" -eq 1 ]]; then NL_OUT="$(cd "$d" && env -u CLAUDE_PLUGIN_ROOT "$@" 2>&1 >/dev/null <<< "$in")"; NL_RC=$?
  else NL_OUT="$(cd "$d" && env -u CLAUDE_PLUGIN_ROOT "$@" 2>&1 <<< "$in")"; NL_RC=$?; fi
}
nl_expect() { # nl_expect <name> <expected exit> <the Next line> <control: 0 when it held> [paired]: reads NL_OUT, NL_RC
  local last; last="$(nl_last "$NL_OUT")"
  if [[ "$4" -ne 0 ]]; then bad "$1" "the control did not hold (${NL_CTL_SAID:-see the case}), so the reading means nothing"
  elif [[ "$NL_RC" -ne "$2" ]]; then bad "$1" "exit $NL_RC, expected $2: $(tail -3 <<< "$NL_OUT" | tr '\n' '|' | cut -c1-300)"
  elif [[ "$last" != "$3" ]]; then bad "$1" "the last line is: $(cut -c1-300 <<< "$last")"
  elif [[ -n "${5:-}" ]] && ! nl_paired "$NL_OUT"; then bad "$1" "a coded refusal line above has no Next line of its own: $(tr '\n' '|' <<< "$NL_OUT" | cut -c1-400)"
  else ok "$1"; fi
}
nl_fault() { # nl_fault <source> <copy> <old> <new>: a copy of a shipped file with one literal text replaced; 1 when it did not occur
  awk -v a="$3" -v b="$4" 'BEGIN { f = 0 } { i = index($0, a); if (i > 0 && !f) { $0 = substr($0, 1, i - 1) b substr($0, i + length(a)); f = 1 } print } END { exit !f }' "$1" > "$2"
}

# A stamped instance with its trunk pushed through the hooks to a bare remote; every case works on a copy of
# it, and no case pushes, so the remote keeps the stamped trunk.
printf 'project_name=nl\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$NL/ans"
git init -q -b main "$NL/base"; bash "$SCRIPTS/stamp.sh" "$NL/ans" "$NL/base" > "$NL/stamp.log" 2>&1
git -C "$NL/base" config user.email t@example.invalid; git -C "$NL/base" config user.name t; git -C "$NL/base" config commit.gpgsign false
git -C "$NL/base" add -A; git -C "$NL/base" commit -qm stamp --no-verify
git init -q --bare "$NL/r.git"; git -C "$NL/base" remote add origin "$NL/r.git"
env -u CLAUDE_PLUGIN_ROOT git -C "$NL/base" push -q origin main > "$NL/push.log" 2>&1
NL_RO="$(git -C "$NL/base" rev-parse main)"
NL_Z=0000000000000000000000000000000000000000
nl_copy() { cp -R "$NL/base" "$NL/$1"; NL_I="$NL/$1"; }
nl_docs() { printf 'n\n' > "$NL_I/notes.md"; git -C "$NL_I" add notes.md; } # stages a docs file in NL_I

# The controls on the intact instance: a docs commit passes pre-commit, and a hand-invoked pre-push (no refspecs,
# so the local trunk is audited) passes.
nl_copy ctl; nl_docs; nl_run "$NL_I" "" git commit -qm "docs: a note"; NL_CTL_COMMIT=$NL_RC
nl_run "$NL_I" "" bash .githooks/pre-push origin "$NL/r.git"; NL_CTL_PUSH=$NL_RC
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S1: pre-commit cannot find its library
nl_copy s1; mv "$NL_I/.githooks/setlist-hook-lib.sh" "$NL_I/lib.aside"; nl_docs
nl_run "$NL_I" "" git commit -qm "docs: a note"
nl_expect "0246 round 1, S1: pre-commit without its library refuses and ends on the Next line naming the upgrade" 1 \
  "Next: run /setlist:upgrade in this worktree to deliver the hook library, then commit again." "$NL_CTL_COMMIT"

# S2: a commit refused for a secret-shaped string
NL_SHAPED="api_key = \"$(sx_join AKIA QQQQZZZZ 1234567890 abcd)\""
nl_copy s2; printf '%s\n' "$NL_SHAPED" > "$NL_I/src/leak.js"; git -C "$NL_I" add src/leak.js
nl_run "$NL_I" "" git commit -qm "leak"
nl_expect "0246 round 1, S2: a commit refused for a secret ends on the Next line, and each coded refusal carries its own" 1 \
  "Next: do what the Next line of each refusal above names, then commit again." "$NL_CTL_COMMIT" paired

# S3 and S4: a merge onto the trunk left uncommitted, judged by a hand-invoked pre-merge-commit
nl_merge() { # nl_merge <copy name> <file> <text>: NL_I on the trunk with branch side, carrying <file>, merged without a commit
  nl_copy "$1"; git -C "$NL_I" checkout -qb side; printf '%s\n' "$3" > "$NL_I/$2"; git -C "$NL_I" add -A
  git -C "$NL_I" commit -qm "docs: side" --no-verify; git -C "$NL_I" checkout -q main
  git -C "$NL_I" merge -q --no-ff --no-commit side > /dev/null 2>&1
}
nl_merge s3ctl notes.md n; nl_run "$NL_I" "" bash .githooks/pre-merge-commit; NL_CTL_MERGE=$NL_RC
nl_merge s3 notes.md n; mv "$NL_I/.githooks/setlist-hook-lib.sh" "$NL_I/lib.aside"
nl_run "$NL_I" "" bash .githooks/pre-merge-commit
nl_expect "0246 round 1, S3: pre-merge-commit without its library refuses and ends on the Next line naming the upgrade" 1 \
  "Next: run git merge --abort, then /setlist:upgrade in this worktree, which delivers the hook library, then merge again." "$NL_CTL_MERGE"
nl_merge s4 notes.md "$NL_SHAPED"
nl_run "$NL_I" "" bash .githooks/pre-merge-commit
nl_expect "0246 round 1, S4: a merge refused for a secret ends on the Next line, and each coded refusal carries its own" 1 \
  "Next: run git merge --abort, do what the Next line of each refusal above names, then merge again." "$NL_CTL_MERGE" paired

# S5: pre-push cannot find the trunk audit (CLAUDE_PLUGIN_ROOT unset, the instance copy moved aside)
nl_copy s5; mv "$NL_I/.claude/hooks/trunk-audit.sh" "$NL_I/audit.aside"
nl_run "$NL_I" "" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S5: pre-push without the trunk audit refuses and ends on the Next line naming the upgrade" 1 \
  "Next: run /setlist:upgrade in this worktree to deliver .claude/hooks/trunk-audit.sh, then push again." "$NL_CTL_PUSH"

# S6: pre-push cannot find its library
nl_copy s6; mv "$NL_I/.githooks/setlist-hook-lib.sh" "$NL_I/lib.aside"
nl_run "$NL_I" "" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S6: pre-push without its library refuses and ends on the Next line naming the upgrade" 1 \
  "Next: run /setlist:upgrade in this worktree to deliver the hook library, then push again." "$NL_CTL_PUSH"

# S7: a push of the trunk whose tip removed .claude/sdd.json, with the checkout carrying none
nl_copy s7; git -C "$NL_I" rm -q .claude/sdd.json; git -C "$NL_I" commit -qm "drop the config" --no-verify
nl_run "$NL_I" "refs/heads/main $(git -C "$NL_I" rev-parse main) refs/heads/main $NL_RO" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S7: a push removing the configuration ends on the Next line, and each coded refusal carries its own" 1 \
  "Next: do what the Next line of each refusal above names, then push again." "$NL_CTL_PUSH" paired

# S8: the checkout carries no .claude/sdd.json and the pushed commit does; its copy cannot be made
# (a) the workspace is not made: a mktemp that fails, first on PATH (mktemp -d with no template falls back past
# a TMPDIR it cannot use on some platforms, so a TMPDIR alone does not reach this exit everywhere)
mkdir -p "$NL/badtmp"; printf '#!/bin/sh\nexit 1\n' > "$NL/badtmp/mktemp"; chmod +x "$NL/badtmp/mktemp"
nl_copy s8; git -C "$NL_I" rm -q .claude/sdd.json; git -C "$NL_I" commit -qm "drop the config" --no-verify
NL_S8_IN="refs/heads/side $NL_RO refs/heads/side $NL_Z"
nl_run "$NL_I" "$NL_S8_IN" bash .githooks/pre-push origin "$NL/r.git"; NL_CTL_S8=$NL_RC
nl_run "$NL_I" "$NL_S8_IN" PATH="$NL/badtmp:$PATH" bash .githooks/pre-push origin "$NL/r.git"
NL_CTL_SAID="the same push with TMPDIR intact exited $NL_CTL_S8"
nl_expect "0246 round 1, S8: with no workspace (mktemp fails), a push governed by the pushed commit's configuration ends on the TMPDIR Next line" 1 \
  "Next: point TMPDIR at a writable directory, then push again." "$NL_CTL_S8"
# (b) the workspace is made and the copy fails
mkdir -p "$NL/f8"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$NL/f8/"
nl_fault "$ROOT/templates/git-hooks/pre-push" "$NL/f8/pre-push" 'git -C "$REPO" show "$CFG_FROM:.claude/sdd.json" >' 'false >'; NL_F=$?
nl_run "$NL_I" "$NL_S8_IN" bash "$NL/f8/pre-push" origin "$NL/r.git"
NL_CTL_SAID="the fault applied: $NL_F (0 is yes); the same push unfaulted exited $NL_CTL_S8"
nl_expect "0246 round 1, S8: by an injected fault (the copy of the pushed configuration fails), the push ends on the git fsck Next line" 1 \
  "Next: run git fsck to check that the .claude/sdd.json of the pushed commit can be read, then push again." "$((NL_F + NL_CTL_S8))"
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S9: the toolchain probe refuses: a tr that prints nothing, first on PATH
mkdir -p "$NL/badtr"; printf '#!/bin/sh\nexit 1\n' > "$NL/badtr/tr"; chmod +x "$NL/badtr/tr"
nl_copy s9
nl_run "$NL_I" "" PATH="$NL/badtr:$PATH" bash .githooks/pre-push origin "$NL/r.git"
NL_C=1; [[ "$NL_RC" -ne 0 ]] && grep -qF '[SLH-NO-TOOLCHAIN]' <<< "$NL_OUT" && NL_C=0
NL_CTL_SAID="the push with a broken tr refused as SLH-NO-TOOLCHAIN: $NL_C (0 is yes)"
nl_expect "0246 round 1, S9: a push whose toolchain probe refuses ends on the Next line naming the tool to repair" 1 \
  "Next: install or repair the tool the line above names, then push again." "$NL_C"
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S10: the recorded trunk names no local branch
NL_TRUNK_NEXT='Next: set "trunk" in .claude/sdd.json to the local branch this project merges onto, then push again.'
nl_copy s10; jq '.trunk = "no-such-branch"' "$NL_I/.claude/sdd.json" > "$NL_I/sdd.tmp"; mv "$NL_I/sdd.tmp" "$NL_I/.claude/sdd.json"
git -C "$NL_I" add .claude/sdd.json; git -C "$NL_I" commit -qm "config: a trunk that is no branch" --no-verify
nl_run "$NL_I" "" bash .githooks/pre-push origin "$NL/r.git"
NL_C=1; [[ "$NL_RC" -ne 0 ]] && grep -qF '[SLH-TRUNK-NOT-A-BRANCH]' <<< "$NL_OUT" && grep -qF -- 'Next: set "trunk" in .claude/sdd.json to the plain local branch name' <<< "$NL_OUT" && NL_C=0
NL_CTL_SAID="the push refused as SLH-TRUNK-NOT-A-BRANCH, its own Next line naming the trunk key: $NL_C (0 is yes)"
nl_expect "0246 round 1, S10: a push whose trunk is no local branch ends on the footer's Next line, the refusal above it naming the trunk key" 1 "Next: do what the Next line of the refusal above names, then push again." "$NL_C"
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S11: the reduced trunk is empty, by an injected fault on a copy of the hook
mkdir -p "$NL/f11"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$NL/f11/"
nl_fault "$ROOT/templates/git-hooks/pre-push" "$NL/f11/pre-push" 'TRUNK_NAME="$(slh_trunk "$REPO")"' 'TRUNK_NAME="$(slh_trunk "$REPO" >/dev/null)"'; NL_F=$?
nl_copy s11
nl_run "$NL_I" "" bash "$NL/f11/pre-push" origin "$NL/r.git"
NL_CTL_SAID="the fault applied: $NL_F (0 is yes); push $NL_CTL_PUSH"
nl_expect "0246 round 1, S11: by an injected fault (the reduced trunk is empty, which the library never returns), the push ends on the Next line that reports it" 1 \
  "Next: report this line, with the command that printed it, as a refusal issue in the Setlist repository." "$((NL_F + NL_CTL_PUSH))"
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S12: no workspace for the pushed commits' configuration: a mktemp that fails, first on PATH
nl_copy s12
nl_run "$NL_I" "" PATH="$NL/badtmp:$PATH" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S12: with no workspace (mktemp fails), a push ends on the TMPDIR Next line" 1 \
  "Next: point TMPDIR at a writable directory, then push again." "$NL_CTL_PUSH"

# S13a: the audit report has no workspace, by an injected fault on a copy of the hook
mkdir -p "$NL/f13"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$NL/f13/"
nl_fault "$ROOT/templates/git-hooks/pre-push" "$NL/f13/pre-push" '[[ -n "${CFG_TMPD:-}" ]] ||' '[[ -n "" ]] ||'; NL_F=$?
nl_copy s13a
nl_run "$NL_I" "" bash "$NL/f13/pre-push" origin "$NL/r.git"
NL_CTL_SAID="the fault applied: $NL_F (0 is yes); push $NL_CTL_PUSH"
nl_expect "0246 round 1, S13a: by an injected fault (no workspace for the audit report, which the refusal before it makes unreachable), the push ends on the Next line that reports it" 1 \
  "Next: report this line, with the command that printed it, as a refusal issue in the Setlist repository." "$((NL_F + NL_CTL_PUSH))"
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S13b and S15: the stamped audit replaced by one that prints its header and ends at 0 without its tally
nl_copy s13b
printf '#!/usr/bin/env bash\nprintf "trunk-audit.sh: auditing main\\n  since: 0000000 (stub)\\n"\nexit 0\n' > "$NL_I/.claude/hooks/trunk-audit.sh"
nl_run "$NL_I" "" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S13b: an audit that ended without its tally ends the push on the Next line naming the audit run by hand" 1 \
  "Next: run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) to see where it stops, then push again." "$NL_CTL_PUSH"
if [[ "$NL_CTL_PUSH" -ne 0 ]]; then bad "0246 round 1, S15: an audit that ended without its tally no longer prints the could-not-run tail" "the control did not hold ($NL_CTL_SAID)"
elif [[ "$NL_RC" -ne 1 ]] || grep -qF "$NL_TAIL15" <<< "$NL_OUT" || [[ "$(nl_last "$NL_OUT")" != "Next: "* ]]; then
  bad "0246 round 1, S15: an audit that ended without its tally no longer prints the could-not-run tail" "exit $NL_RC: $(tail -3 <<< "$NL_OUT" | tr '\n' '|' | cut -c1-300)"
else ok "0246 round 1, S15: an audit that ended without its tally no longer prints the could-not-run tail"; fi

# S15: the stamped audit exits 2 on its own (the instance's library is gone; the hook runs from the plugin)
nl_copy s15; mv "$NL_I/.githooks/setlist-hook-lib.sh" "$NL_I/lib.aside"
nl_run "$NL_I" "" bash "$ROOT/templates/git-hooks/pre-push" origin "$NL/r.git"
NL_C=1; grep -qF '[SLH-AUDIT-LIBRARY]' <<< "$NL_OUT" && NL_C=0
if [[ "$NL_C" -ne 0 || "$NL_CTL_PUSH" -ne 0 ]]; then bad "0246 round 1, S15: an audit that exited 2 ends the push on its own Next line, without the could-not-run tail" "the control did not hold: the audit's own refusal printed $NL_C (0 is yes), push $NL_CTL_PUSH"
elif [[ "$NL_RC" -ne 1 ]] || grep -qF "$NL_TAIL15" <<< "$NL_OUT" || [[ "$(nl_last "$NL_OUT")" != "Next: "* ]]; then
  bad "0246 round 1, S15: an audit that exited 2 ends the push on its own Next line, without the could-not-run tail" "exit $NL_RC: $(tail -3 <<< "$NL_OUT" | tr '\n' '|' | cut -c1-300)"
else ok "0246 round 1, S15: an audit that exited 2 ends the push on its own Next line, without the could-not-run tail"; fi

# S14: the two scan tails. Content: a pushed trunk commit carrying a secret. Other: a pushed tip that is no commit.
nl_copy s14a; printf '%s\n' "$NL_SHAPED" > "$NL_I/src/leak.js"; git -C "$NL_I" add src/leak.js; git -C "$NL_I" commit -qm leak --no-verify
nl_run "$NL_I" "refs/heads/main $(git -C "$NL_I" rev-parse main) refs/heads/main $NL_RO" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S14: a push refused for content ends on the Next line, and each coded refusal carries its own" 1 \
  "Next: do what the Next line of each refusal above names, then push again." "$NL_CTL_PUSH" paired
nl_copy s14b
nl_run "$NL_I" "refs/heads/side 1111111111111111111111111111111111111111 refs/heads/side $NL_Z" bash .githooks/pre-push origin "$NL/r.git"
nl_expect "0246 round 1, S14: a push refused for another reason (a tip that is no commit) ends on the Next line, and each coded refusal carries its own" 1 \
  "Next: do what the Next line of each refusal above names, then push again." "$NL_CTL_PUSH" paired

# S16: the trunk carries a feature commit that did not arrive through a closed spec
nl_copy s16; printf 'x\n' > "$NL_I/src/direct.sh"; git -C "$NL_I" add -A; git -C "$NL_I" commit -qm "feature straight onto the trunk" --no-verify
nl_run "$NL_I" "" bash .githooks/pre-push origin "$NL/r.git"
NL_C=1; grep -qF 'did not arrive through a' <<< "$NL_OUT" && NL_C=0
NL_CTL_SAID="the history refusal printed: $NL_C (0 is yes)"
nl_expect "0246 round 1, S16: a push refused for its history ends on the Next line, and each violation carries its own" 1 \
  "Next: do what the Next line of each violation the audit printed above names, then push again." "$NL_C" paired
NL_CTL_SAID="commit $NL_CTL_COMMIT, push $NL_CTL_PUSH"

# S17: the template-fence reader is empty, by an injected fault on a copy of the audit beside the plugin's library
mkdir -p "$NL/f17/scripts" "$NL/f17/templates/git-hooks"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$NL/f17/templates/git-hooks/"
nl_fault "$SCRIPTS/trunk-audit.sh" "$NL/f17/scripts/trunk-audit.sh" 'if [[ -z "$SLH_TEMPLATE_FENCE_AWK" ]]; then' 'SLH_TEMPLATE_FENCE_AWK=""; if [[ -z "$SLH_TEMPLATE_FENCE_AWK" ]]; then'; NL_F=$?
NL_ERR=1
nl_run "$NL/base" "" bash "$SCRIPTS/trunk-audit.sh" "$NL/base"; NL_C=$NL_RC
nl_run "$NL/base" "" bash "$NL/f17/scripts/trunk-audit.sh" "$NL/base"
NL_CTL_SAID="the fault applied: $NL_F (0 is yes); the shipped audit on the same instance exited $NL_C"
nl_expect "0246 round 1, S17: by an injected fault (the template-fence reader is empty), the audit ends on the Next line naming the reinstall" 2 \
  "Next: run /setlist:upgrade in this worktree to reinstall the trunk audit, then run it again." "$((NL_F + NL_C))"
NL_CTL_SAID=""

# S18: the forge check's could-not-run exits, on a pull request of one docs commit onto a clean trunk; stderr alone
NL_F18="$NL/fc"; audit_fixture "$NL_F18" clean
git -C "$NL_F18" checkout -qb docs/x; printf 'n\n' > "$NL_F18/notes.md"; git -C "$NL_F18" add -A
git -C "$NL_F18" -c core.hooksPath=/dev/null commit -qm "docs: a note"; git -C "$NL_F18" checkout -q main
nl_run "$NL" "" bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none; NL_CTL_FC=$NL_RC
NL_CTL_SAID="the shipped forge check on the fixture exited $NL_CTL_FC"
nl_fc() { # nl_fc <name> <the Next text> <control> <command...>: the forge check's could-not-run, exit 2, ending on that Next line
  local n="$1" t="$2" c="$3"; shift 3
  nl_run "$NL" "" "$@"; nl_expect "$n" 2 "Next: $t" "$c"
}
NL_T_INST='point --instance at a git checkout of the repository, as the stamped workflow does, then re-run the check.'
NL_T_DEPTH="set fetch-depth: 0 on the workflow's checkout step, then re-run the check."
NL_T_TMP='point TMPDIR at a writable directory with free space on the runner, then re-run the check.'
nl_fc "0246 round 1, S18: the forge check on an instance directory that does not exist ends on the --instance Next line" "$NL_T_INST" "$NL_CTL_FC" \
  bash "$SCRIPTS/forge-check.sh" --instance "$NL/no-such-dir" --base main --head docs/x --forge none
mkdir -p "$NL/not-a-repo"
nl_fc "0246 round 1, S18: the forge check on a directory that is not a git repository ends on the --instance Next line" "$NL_T_INST" "$NL_CTL_FC" \
  bash "$SCRIPTS/forge-check.sh" --instance "$NL/not-a-repo" --base main --head docs/x --forge none
# a copy of the check with its library and no trunk audit beside it, in the plugin tree or in the instance (since
# 0256 the absent audit is named after the library and the profile are read, so the library is given here)
mkdir -p "$NL/fc-alone/scripts" "$NL/fc-alone/templates/git-hooks"; cp "$SCRIPTS/forge-check.sh" "$NL/fc-alone/scripts/"
cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$NL/fc-alone/templates/git-hooks/"
nl_fc "0246 round 1, S18: the forge check that cannot find trunk-audit.sh ends on the Next line naming the upgrade" \
  "run /setlist:upgrade in the instance to deliver .claude/hooks/trunk-audit.sh, then re-run the check." "$NL_CTL_FC" \
  bash "$NL/fc-alone/scripts/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
# a copy of the check beside the audit, with no library beside them or in the instance
mkdir -p "$NL/fc-nolib/scripts"; cp "$SCRIPTS/forge-check.sh" "$SCRIPTS/trunk-audit.sh" "$NL/fc-nolib/scripts/"
nl_fc "0246 round 1, S18: the forge check that cannot find the hook library ends on the Next line naming the upgrade" \
  "run /setlist:upgrade in the instance to deliver .githooks/setlist-hook-lib.sh, then re-run the check." "$NL_CTL_FC" \
  bash "$NL/fc-nolib/scripts/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
nl_run "$NL" "" PATH="$NL/badtr:$PATH" bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
NL_C=1; grep -qF '[SLH-NO-TOOLCHAIN]' <<< "$NL_OUT" && NL_C=0
NL_CTL_SAID="the toolchain refusal printed: $NL_C (0 is yes); the shipped forge check exited $NL_CTL_FC"
nl_expect "0246 round 1, S18: the forge check whose toolchain probe refuses ends on the Next line naming the tool to repair" 2 \
  "Next: install or repair the tool the line above names on the runner, then re-run the check." "$((NL_C + NL_CTL_FC))"
# a PATH of links to the tools the check runs, jq left out
mkdir -p "$NL/nojq"
for NL_T in bash sh git awk sed tr grep mktemp rm cat dirname basename head tail wc sort cut tee env mkdir cp mv ls date uname od find xargs chmod ln readlink expr comm uniq; do
  NL_P="$(command -v "$NL_T" 2>/dev/null)" || continue
  case "$NL_P" in /*) ln -s "$NL_P" "$NL/nojq/$NL_T" ;; esac
done
if [[ ! -e "$NL/nojq/bash" || ! -e "$NL/nojq/git" ]]; then skip "0246 round 1, S18: the forge check without jq (a PATH of links without jq could not be built here)"
else
  NL_CTL_SAID="the shipped forge check exited $NL_CTL_FC"
  nl_fc "0246 round 1, S18: the forge check without jq ends on the Next line naming jq" \
    "install jq on the runner, as the stamped workflow does, then re-run the check." "$NL_CTL_FC" \
    PATH="$NL/nojq" bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
fi
NL_CTL_SAID="the shipped forge check exited $NL_CTL_FC"
nl_fc "0246 round 1, S18: the forge check whose head does not resolve ends on the fetch-depth Next line" "$NL_T_DEPTH" "$NL_CTL_FC" \
  bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head no-such-branch --forge none
nl_fc "0246 round 1, S18: the forge check whose base does not resolve ends on the fetch-depth Next line" "$NL_T_DEPTH" "$NL_CTL_FC" \
  bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base no-such-branch --head docs/x --forge none
nl_fc "0246 round 1, S18: the forge check with TMPDIR missing ends on the TMPDIR Next line" "$NL_T_TMP" "$NL_CTL_FC" \
  TMPDIR="$NL/no-such-dir" bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
# the three exits a fault reaches, each on a copy of the check that finds the audit and the library through CLAUDE_PLUGIN_ROOT
nl_fcf() { # nl_fcf <name> <Next text> <old> <new>
  mkdir -p "$NL/fcf"; nl_fault "$SCRIPTS/forge-check.sh" "$NL/fcf/forge-check.sh" "$3" "$4"; NL_F=$?
  NL_CTL_SAID="the fault applied: $NL_F (0 is yes); the shipped forge check exited $NL_CTL_FC"
  nl_fc "$1" "$2" "$((NL_F + NL_CTL_FC))" CLAUDE_PLUGIN_ROOT="$ROOT" bash "$NL/fcf/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
}
nl_fcf "0246 round 1, S18: by an injected fault (the private copy fails), the forge check ends on the TMPDIR Next line" "$NL_T_TMP" \
  'fc_private_copy >/dev/null 2>&1 ||' 'false ||'
nl_fcf "0246 round 1, S18: by an injected fault (the base cannot be checked out), the forge check ends on the fetch-depth Next line" "$NL_T_DEPTH" \
  'git -C "$FC_CLONE" checkout -q -B' 'false'
nl_fcf "0246 round 1, S18: by an injected fault (the scratch merge cannot be committed), the forge check ends on the TMPDIR Next line" "$NL_T_TMP" \
  'git -C "$FC_CLONE" commit -q --no-verify' 'false'
# the audit stood in for by one that ends at 0 without its tally, and by one that exits 2
NL_CTL_SAID="the shipped forge check exited $NL_CTL_FC"
mkdir -p "$NL/silent/scripts" "$NL/exit2/scripts"
printf '#!/usr/bin/env bash\nprintf "trunk-audit.sh: auditing main\\n  since: 0000000 (stub)\\n"\nexit 0\n' > "$NL/silent/scripts/trunk-audit.sh"
printf '#!/usr/bin/env bash\nprintf "trunk-audit.sh: simulated could not run\\n" >&2\nexit 2\n' > "$NL/exit2/scripts/trunk-audit.sh"
nl_fc "0246 round 1, S18: the forge check whose audit ended without its tally ends on the Next line naming the audit run by hand" \
  "run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) in a checkout of the merge to see where it stops, then re-run the check." "$NL_CTL_FC" \
  CLAUDE_PLUGIN_ROOT="$NL/silent" bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
nl_fc "0246 round 1, S18: the forge check whose audit exited 2 ends on the Next line pointing at the audit's own" \
  "do what the trunk audit's own Next line above names, then re-run the check." "$NL_CTL_FC" \
  CLAUDE_PLUGIN_ROOT="$NL/exit2" bash "$SCRIPTS/forge-check.sh" --instance "$NL_F18" --base main --head docs/x --forge none
NL_CTL_SAID=""; NL_ERR=0
fi; shard_region_end
# <<< SHARD-END next-line-tails-0246
