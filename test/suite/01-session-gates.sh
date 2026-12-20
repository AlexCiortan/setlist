#!/usr/bin/env bash
# test/suite/01-session-gates.sh: shard 1 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# close_fixture and MERGE_CMD: the shared spec-close fixture. The close gate it was
# written for left in 2.8.0 (spec 0144); the git-hook, audit and scope cases in
# later shards build their instances with it.
# =============================================================================

# close_fixture <dir> <closing> <qa> <diag> <statusrow> <dup> <gate_command>
#   closing:   yes|no      Closing report section present
#   qa:        yes|no|crossref|stray
#                yes       a PASS verdict between the QA Pass 1 and 2 fields
#                no        no verdict anywhere
#                crossref  QA-1 prose that cross-references QA Pass 2, ABOVE the
#                          verdict line: the 0112 field shape, which the bare
#                          substring anchor truncated into a false denial
#                stray     no verdict in the QA-1 block, but the word PASS
#                          AFTER the QA Pass 2 field marker: proves the end
#                          anchor still terminates the block
#   diag:      answered|unanswered
#   statusrow: yes|no      a CLOSED inventory row on the branch
#   dup:       yes|no      a second specs/0001-*.md file
close_fixture() {
  local d="$1" closing="$2" qa="$3" diag="$4" statusrow="$5" dup="$6" gate="$7"
  git_init "$d"
  sdd_json "$d" true main "$gate"
  git -C "$d" add .claude/sdd.json
  git -C "$d" commit -qm "sdd config"
  # A SECOND spec branch, added 1.0.7. Several findings need a payload to NAME
  # another spec branch, and until this existed such a payload named a branch
  # that does not exist: the gate could not resolve it and denied for the wrong
  # reason, so the assertion passed while testing nothing. A fixture that cannot
  # express a finding must never be read as evidence against it.
  git -C "$d" checkout -q -b spec/0002-other
  git -C "$d" checkout -q main
  git -C "$d" checkout -q -b spec/0001-thing
  mkdir -p "$d/specs"

  {
    printf '# Spec 0001 - thing\n\nStatus: CLOSED\n\n'
    if [[ "$closing" == "yes" ]]; then
      printf '## Closing report\n\n'
      # THE VERDICT IS THE STRUCTURED BLOCK (Part 6, 2026-08-05). The pasted
      # report stays beside it as the human-readable evidence and no gate reads
      # it any more, so the fixture emits both and only the block decides.
      [[ "$qa" == "yes" || "$qa" == "crossref" ]] && printf -- '- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n```\n\n'
      printf -- '- QA Pass 1 report (pasted verbatim):\n\n'
      [[ "$qa" == "crossref" ]] && printf 'Note: the visual criteria are deferred to QA Pass 2.\n\n'
      [[ "$qa" == "yes" || "$qa" == "crossref" ]] && printf 'criterion 1: PASS\n\n'
      printf -- '- QA Pass 2 (human): done\n\n'
      [[ "$qa" == "stray" ]] && printf -- '- Follow-ups filed: none; the regression suite came back PASS\n\n'
      if [[ "$diag" == "answered" ]]; then
        printf -- '- Architecture diagram: no impact\n'
      elif [[ "$diag" == "fenced" ]]; then
        # F6 (plugin-2.0.0 leg): the ONLY 'Architecture diagram:' line is inside
        # a fenced example, so it is not live text a reader routed through
        # SLH_LIVE_TEXT_AWK can see. The mandatory field is unanswered and must
        # be denied at every layer, including the push-time audit.
        printf 'Fill in the field like the example below:\n\n```\n- Architecture diagram: no impact\n```\n'
      else
        printf -- '- Architecture diagram: <updated in this commit | no impact>\n'
      fi
    fi
  } > "$d/specs/0001-thing.md"

  [[ "$dup" == "yes" ]] && cp "$d/specs/0001-thing.md" "$d/specs/0001-duplicate.md"

  {
    printf '# Spec inventory\n\n'
    printf '| Num | Title | Status | Note |\n'
    printf '| --- | --- | --- | --- |\n'
    if [[ "$statusrow" == "yes" ]]; then
      printf '| 0001 | Thing | CLOSED | shipped |\n'
    else
      printf '| 0001 | Thing | ACTIVE | in flight |\n'
    fi
  } > "$d/specs/STATUS.md"

  git -C "$d" add specs
  git -C "$d" commit -qm "spec 0001"
  git -C "$d" checkout -q main

  # A REAL remote-tracking ref (1.0.7, from F3). This fixture created none, so
  # its "a remote-tracking ref" case asserted a deny on a ref git itself could
  # not resolve: the deny came entirely from a string strip and had never once
  # been exercised against a remote-tracking ref that exists. A fixture that
  # cannot express a finding is not evidence against it, and this one silently
  # covered both halves of F3 for three releases.
  #
  # It points at the SAME commit as the local branch here, which is the ordinary
  # case. The divergent case (local compliant, remote not) is its own fixture in
  # the ref-identity axis, because it needs two different trees.
  git -C "$d" update-ref refs/remotes/origin/spec/0001-thing "$(git -C "$d" rev-parse spec/0001-thing)"
}

MERGE_CMD='git merge --no-ff spec/0001-thing'

# Shared with later shards (spec 0168, item 2): defined above the region.
sh_fixture() { # sh_fixture <dir> <status> <with-hash: yes|no> <body>
  local d="$1" st="$2" wh="$3" body="$4"
  rm -rf "$d"; mkdir -p "$d/specs" "$d/.claude"
  printf '{"trunk":"main","scaffolded":true,"scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$d/.claude/sdd.json"
  {
    printf '# Spec 0001 - thing\n\nStatus: %s\n' "$st"
    [[ "$wh" == "yes" ]] && printf 'Spec-hash: PLACEHOLDER\n'
    printf '\n## Goal\n%s\n\n## Closing report\n- What was built: pending\n' "$body"
  } > "$d/specs/0001-thing.md"
  printf '| Num | Title | Status | Note |\n|---|---|---|---|\n| 0001 | Thing | %s | wip |\n' "$st" > "$d/specs/STATUS.md"
  if [[ "$wh" == "yes" ]]; then
    local h; h="$(bash "$ROOT/scripts/spec-hash.sh" "$d/specs/0001-thing.md")"
    sed -e "s/Spec-hash: PLACEHOLDER/Spec-hash: $h/" "$d/specs/0001-thing.md" > "$d/specs/0001-thing.md.t" \
      && mv "$d/specs/0001-thing.md.t" "$d/specs/0001-thing.md"
  fi
}
sh_context() { printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty'; }

# THE FENCED LAYOUTS OF THE HASHED RANGE, shared by the lockstep regions of shards 1 and 9 (defined
# above every region, so each region stays independent). The range ends at the first line opening
# "## Closing report" outside a closed fence; a fence never closed hides nothing. Each member carries
# the sentinel line END-OF-RANGE as the last line its range keeps, so the expected range is read with
# head, never with a copy of the cut. The members: a control, a backtick fence, a tilde fence of four
# closed by four, an unclosed fence, a list fence at three spaces, four spaces (not a fence), a
# backtick in the info string (not a fence), a CRLF fence, a heading inside an HTML comment, and the
# unclosed fence of three that a four-backtick fence below the heading closes (open and closed states),
# and a fence of 250 backticks never closed.
FENCE_MEMBERS="plain backtick tilde4 unclosed list3 list4 infotick crlf htmlcomment open3 open3closed4 open250"
fence_member() { # fence_member <label> <file>: writes the member; prints the line number of END-OF-RANGE
  local lbl="$1" f="$2" h='## Closing report'
  {
    printf '# Spec 0001 - thing\n\nStatus: ACTIVE\nSpec-hash: PLACEHOLDER\n\n## Goal\nBuild the thing.\n\n'
    case "$lbl" in
      plain)        printf 'END-OF-RANGE\n%s\n- after\n' "$h" ;;
      backtick)     printf 'The close will read:\n\n```markdown\n%s\n\n- What was built: x\n```\n\nEND-OF-RANGE\n%s\n- after\n' "$h" "$h" ;;
      tilde4)       printf '~~~~\n%s\n~~~\nstill inside\n~~~~\nEND-OF-RANGE\n%s\n- after\n' "$h" "$h" ;;
      unclosed)     printf '```\nEND-OF-RANGE\n%s\n- after, never closed\n' "$h" ;;
      list3)        printf -- '- an item\n   ```\n%s\n   ```\nEND-OF-RANGE\n%s\n- after\n' "$h" "$h" ;;
      list4)        printf -- '- an item\n    ```\nEND-OF-RANGE\n%s\n- after\n    ```\n' "$h" ;;
      infotick)     printf '``` a`b\nEND-OF-RANGE\n%s\n- after\n```\n' "$h" ;;
      crlf)         printf '```\r\n%s\r\n```\r\nEND-OF-RANGE\r\n%s\r\n- after\r\n' "$h" "$h" ;;
      htmlcomment)  printf '<!--\nEND-OF-RANGE\n%s\n-->\n%s\n- after\n' "$h" "$h" ;;
      open3)        printf '```\nEND-OF-RANGE\n%s\n- What was built: x\n' "$h" ;;
      open3closed4) printf '```\n%s\n- What was built: x\n\n````text\nthe pasted report\n````\nEND-OF-RANGE\n' "$h" ;;
      open250)      printf '%s\nEND-OF-RANGE\n%s\n- What was built: x\n' "$(printf '%250s' '' | tr ' ' '`')" "$h" ;;
      *) return 1 ;;
    esac
  } > "$f"
  LC_ALL=C grep -n '^END-OF-RANGE' "$f" | head -n1 | cut -d: -f1
}
fence_expected() { # fence_expected <file> <k>: the digest of the first k lines without the field line
  LC_ALL=C head -n "$2" "$1" | LC_ALL=C grep -v '^[-*+[:space:]]*Spec-hash:' \
    | { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; } | cut -d' ' -f1
}

# >>> SHARD-BEGIN session-gates-01 cost=7
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region session-gates-01; then


# =============================================================================
# scope-hook.sh
# =============================================================================

SC="$WORK/scope"
git_init "$SC"
sdd_json "$SC"
mkdir -p "$SC/src" "$SC/specs"

# r. src/ on the trunk, absolute path
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/src/app.js")"
expect_deny "scope-hook r: src/ on the trunk, absolute path, is denied" "never lands directly on main"

# s. src/ on the trunk, relative path
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "src/app.js")"
expect_deny "scope-hook s: src/ on the trunk, relative path, is denied" "never lands directly on main"

# t. specs/ on the trunk
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/specs/0001-thing.md")"
expect_allow "scope-hook t: specs/ on the trunk is allowed"

# u. src/ on a spec branch
git -C "$SC" checkout -q -b spec/0001-thing
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/src/app.js")"
expect_allow "scope-hook u: src/ on a spec branch is allowed"
git -C "$SC" checkout -q main

# v. bootstrap exemption
sdd_json "$SC" false
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/src/app.js")"
expect_allow "scope-hook v: scaffolded=false exempts the bootstrap scaffold"
sdd_json "$SC" true

# The trunk is read from sdd.json and never assumed to be main, and role paths
# may be a list, a bare file, or the deliberately inert ".". All four were
# field-driven (Part 6) and all four are load-bearing for instances that are
# not a src/tests repo on main.
SCM="$WORK/scope-master"
git_init "$SCM" master
sdd_json "$SCM" true master
mkdir -p "$SCM/src"
run_hook "$HOOKS/scope-hook.sh" "$SCM" "$(edit_payload "$SCM/src/app.js")"
expect_deny "scope-hook trunk: a master-trunk instance is gated on master" "never lands directly on master"

git -C "$SCM" checkout -q -b spec/0001-thing
run_hook "$HOOKS/scope-hook.sh" "$SCM" "$(edit_payload "$SCM/src/app.js")"
expect_allow "scope-hook trunk: a spec branch off master is allowed"
git -C "$SCM" checkout -q master

# Path spelling must not decide enforcement. Each of these names the same file
# as case r; all three used to be allowed onto the trunk in silence.
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "./src/app.js")"
expect_deny "scope-hook path: a dot-prefixed relative path is gated" "never lands directly on main"
run_hook "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC//src/app.js")"
expect_deny "scope-hook path: a doubled slash in the project prefix is gated" "never lands directly on main"
run_hook "$HOOKS/scope-hook.sh" "$SC/" "$(edit_payload "$SC/src/app.js")"
expect_deny "scope-hook path: a trailing-slash project root is gated" "never lands directly on main"

SCL="$WORK/scope-listroles"
git_init "$SCL"
mkdir -p "$SCL/.claude" "$SCL/lib"
cat > "$SCL/.claude/sdd.json" <<'EOF'
{
  "scaffolded": true,
  "trunk": "main",
  "gate_command": "true",
  "roles": { "src": ["index.js", "lib"], "tests": "test.js" }
}
EOF
run_hook "$HOOKS/scope-hook.sh" "$SCL" "$(edit_payload "$SCL/lib/thing.js")"
expect_deny "scope-hook roles: a list-form role directory is gated" "never lands directly on main"
run_hook "$HOOKS/scope-hook.sh" "$SCL" "$(edit_payload "$SCL/index.js")"
expect_deny "scope-hook roles: a bare file named as a role is gated" "never lands directly on main"
run_hook "$HOOKS/scope-hook.sh" "$SCL" "$(edit_payload "$SCL/README.md")"
expect_allow "scope-hook roles: a path outside every role is allowed"

SCD="$WORK/scope-dotrole"
git_init "$SCD"
sdd_json "$SCD"
mkdir -p "$SCD/.claude"
cat > "$SCD/.claude/sdd.json" <<'EOF'
{
  "scaffolded": true,
  "trunk": "main",
  "gate_command": "true",
  "roles": { "src": ".", "tests": "." }
}
EOF
run_hook "$HOOKS/scope-hook.sh" "$SCD" "$(edit_payload "$SCD/anything.js")"
# The dot role covered nothing, silently, at every reader, and was pinned here as inert by
# design. Since spec 0180's fix round 2 (the 2.11.0 leg's F8) a `.` segment in a role path is
# refused by name at all three readers, the lone `.` included: it guards nothing, which is the
# class the refusal exists to name. The scope hook's refusal is advice, as ever.
expect_context "scope-hook roles: the dot role is named as a role that guards nothing (SH-ROLES-SHAPE), never inert in silence" "SH-ROLES-SHAPE"

# =============================================================================
# regrounding-hook.sh
# =============================================================================

RG="$WORK/reground"
git_init "$RG"
sdd_json "$RG"
mkdir -p "$RG/specs"
printf '# Status\n' > "$RG/specs/STATUS.md"

# w. the three observed sources each produce their own pointer
run_hook "$HOOKS/regrounding-hook.sh" "$RG" "$(hook_payload startup)"
expect_context "regrounding w1: startup points at specs/STATUS.md" "read specs/STATUS.md"
run_hook "$HOOKS/regrounding-hook.sh" "$RG" "$(hook_payload resume)"
expect_context "regrounding w2: resume warns the repo may have moved" "repo may have moved"
run_hook "$HOOKS/regrounding-hook.sh" "$RG" "$(hook_payload compact)"
expect_context "regrounding w3: compact warns a summary is not the spec" "a summary of the spec is not the spec"

# =============================================================================
# SPEC-HASH INTEGRITY (BL-005), the intake's acceptance criteria 1 through 5,
# plus the two things the intake did not specify and this build had to decide.
#
# The hash covers the spec from its first line to the line before "## Closing
# report", with the Spec-hash FIELD LINE ITSELF removed. That last exclusion is
# not in the intake, because the problem only appears when you try to write the
# value: the field lives in the header, inside the hashed range, so hashing it
# would change the thing being hashed. AC1 below is really an idempotence test.
#
# TWO IMPLEMENTATIONS, asserted to AGREE. scripts/spec-hash.sh serves checkpoint
# (which can reach the plugin tree); regrounding-hook.sh implements the recipe
# inline (which cannot, being stamped into an instance). This repo has been bitten
# by two copies of a rule often enough that the suite drives both over a corpus
# and compares OUTPUT, which is the right lockstep when the implementations are
# deliberately different in shape.
# =============================================================================

# (sh_fixture and sh_context are defined above region session-gates-01: later shards call them.)

# AC1: writing the computed value does not change the value. Without the
# field-line exclusion this is false and the mechanism cannot work at all.
SH1="$WORK/spechash-1"; sh_fixture "$SH1" ACTIVE yes "Build the thing."
SH1_BEFORE="$(grep -m1 'Spec-hash:' "$SH1/specs/0001-thing.md" | sed 's/.*Spec-hash: //')"
SH1_AFTER="$(bash "$ROOT/scripts/spec-hash.sh" "$SH1/specs/0001-thing.md")"
if [[ -n "$SH1_BEFORE" && "$SH1_BEFORE" == "$SH1_AFTER" ]]; then
  ok "spec-hash AC1: recomputing after the value is written yields the same value (idempotent)"
else
  bad "spec-hash AC1: recomputing after the value is written yields the same value (idempotent)" \
      "recorded [$SH1_BEFORE] but recomputed [$SH1_AFTER]; the field is being hashed into itself"
fi

# AC2: an untouched ACTIVE spec produces no drift warning.
run_hook "$HOOKS/regrounding-hook.sh" "$SH1" "$(hook_payload startup)"
if sh_context | grep -q 'SPEC DRIFT'; then
  bad "spec-hash AC2: an untouched spec produces NO drift warning" "it warned on a clean spec"
else
  ok "spec-hash AC2: an untouched spec produces NO drift warning"
fi
expect_context "spec-hash AC2b: the ordinary pointer still ships alongside the check" "read specs/STATUS.md"

# AC4 before AC3 on purpose: the Closing report is appended during every build,
# so if THIS warned, the mechanism would cry wolf on every honest close and be
# switched off within a day.
printf -- '- Deviations: none\n' >> "$SH1/specs/0001-thing.md"
run_hook "$HOOKS/regrounding-hook.sh" "$SH1" "$(hook_payload startup)"
if sh_context | grep -q 'SPEC DRIFT'; then
  bad "spec-hash AC4: editing the Closing report produces NO drift warning" "it warned on an ordinary build append"
else
  ok "spec-hash AC4: editing the Closing report produces NO drift warning"
fi

# AC3: one byte above the Closing report is drift, on all three sources.
SH3="$WORK/spechash-3"; sh_fixture "$SH3" ACTIVE yes "Build the thing."
sed -e 's/Build the thing./Build the OTHER thing./' "$SH3/specs/0001-thing.md" > "$SH3/t" && mv "$SH3/t" "$SH3/specs/0001-thing.md"
for sh_src in startup resume compact; do
  run_hook "$HOOKS/regrounding-hook.sh" "$SH3" "$(hook_payload "$sh_src")"
  if sh_context | grep -q 'SPEC DRIFT'; then
    ok "spec-hash AC3: a byte changed above the Closing report warns on source=$sh_src"
  else
    bad "spec-hash AC3: a byte changed above the Closing report warns on source=$sh_src" "no warning"
  fi
done

# AC5: a pre-v1.7 spec has no field. No warning, no error, valid JSON.
SH5="$WORK/spechash-5"; sh_fixture "$SH5" ACTIVE no "Build the thing."
run_hook "$HOOKS/regrounding-hook.sh" "$SH5" "$(hook_payload startup)"
if [[ "$HOOK_RC" -eq 0 ]] && printf '%s' "$HOOK_OUT" | jq -e . >/dev/null 2>&1 && ! sh_context | grep -q 'SPEC DRIFT'; then
  ok "spec-hash AC5: a spec with no Spec-hash field is silent and still emits valid JSON"
else
  bad "spec-hash AC5: a spec with no Spec-hash field is silent and still emits valid JSON" \
      "rc=$HOOK_RC out=${HOOK_OUT:-<empty>}"
fi

# AC9 in the direction that matters: no hasher must not read as "no drift". A
# silent skip here is the exact failure this project keeps writing down.
SHNH="$WORK/spechash-nohasher"; sh_fixture "$SHNH" ACTIVE yes "Build the thing."
sed -e 's/Build the thing./Build the OTHER thing./' "$SHNH/specs/0001-thing.md" > "$SHNH/t" && mv "$SHNH/t" "$SHNH/specs/0001-thing.md"
SHNH_BIN="$WORK/nohasher-bin"; mkdir -p "$SHNH_BIN"
for shim in sha256sum shasum; do printf '#!/bin/sh\nexit 127\n' > "$SHNH_BIN/$shim"; chmod +x "$SHNH_BIN/$shim"; done
HOOK_OUT="$(printf '%s' "$(hook_payload startup)" | PATH="$SHNH_BIN:$PATH" CLAUDE_PROJECT_DIR="$SHNH" bash "$HOOKS/regrounding-hook.sh" 2>/dev/null)"
if sh_context | grep -q 'SPEC INTEGRITY: UNVERIFIED'; then
  ok "spec-hash AC9: with no sha256 tool the check reports UNVERIFIED rather than staying silent"
else
  bad "spec-hash AC9: with no sha256 tool the check reports UNVERIFIED rather than staying silent" \
      "it said nothing, so a drifted spec would look clean on a machine with no hasher"
fi

# THE LOCKSTEP: the script and the hook's inline copy must agree on OUTPUT,
# across shapes that exercise every branch of the recipe.
SHL_OK=1
for shl_case in "plain body" "body with - Spec-hash: decoy inside it" "body
spanning
several lines"; do
  SHL="$WORK/spechash-lock"; sh_fixture "$SHL" ACTIVE no "$shl_case"
  SHL_SCRIPT="$(bash "$ROOT/scripts/spec-hash.sh" "$SHL/specs/0001-thing.md")"
  SHL_INLINE="$(awk 'BEGIN{keep=1} /^##[[:space:]]*Closing report/{keep=0} keep' "$SHL/specs/0001-thing.md" \
    | grep -v '^[-*+[:space:]]*Spec-hash:' | sha256sum | cut -d' ' -f1)"
  [[ "$SHL_SCRIPT" == "$SHL_INLINE" ]] || SHL_OK=0
done
if [[ "$SHL_OK" -eq 1 ]]; then
  ok "spec-hash lockstep: scripts/spec-hash.sh and the hook's inline recipe agree on every corpus shape"
else
  bad "spec-hash lockstep: scripts/spec-hash.sh and the hook's inline recipe agree on every corpus shape" \
      "the two implementations of one recipe disagree, which is how a checker and its writer drift apart"
fi

# THE DOCUMENTED LIMITATION, asserted: this WARNS and cannot deny. SessionStart
# has no deny mechanic, the public README says so, and the docs-tree lockstep
# requires the claim be pinned. If a future edit ever made this emit a denial,
# the README would be understating what Setlist does, which is the rarer but
# still real direction of drift.
run_hook "$HOOKS/regrounding-hook.sh" "$SH3" "$(hook_payload startup)"
if [[ "$HOOK_RC" -eq 0 ]] \
   && [[ -z "$(printf '%s' "$HOOK_OUT" | jq -r '.setlistAdvisory.verdict // .hookSpecificOutput.permissionDecision // empty')" ]] \
   && sh_context | grep -q 'SPEC DRIFT'; then
  ok "spec-hash limitation: drift WARNS and never denies (SessionStart has no deny mechanic)"
else
  bad "spec-hash limitation: drift WARNS and never denies (SessionStart has no deny mechanic)" \
      "rc=$HOOK_RC, decision=$(printf '%s' "$HOOK_OUT" | jq -r '.setlistAdvisory.verdict // .hookSpecificOutput.permissionDecision // empty')"
fi

# THE ADVISORY LAYER NAMES THE LAYER THAT VERIFIES, and says it does not (KL3
# section 7.1, applying the KL4-A1 ruling prospectively). One sentence, no second
# reader: SessionStart has no deny mechanic, so a verifier here could only warn
# about something the next commit refuses anyway, and a reader in this tree would
# be both an A9 violation and a dependency between two deliberately separate
# trees. Asserted on the DRIFT message, because that is the moment a user is
# most likely to think this notice is the enforcement.
run_hook "$HOOKS/regrounding-hook.sh" "$SH3" "$(hook_payload startup)"
if sh_context | grep -q 'verified at the git-hook layer, which is the only layer that can refuse'; then
  ok "spec-hash advisory boundary: the drift notice names the layer that verifies and states this one does not"
else
  bad "spec-hash advisory boundary: the drift notice names the layer that verifies and states this one does not" \
      "a user meeting this warning cannot tell it is advisory, which is the divergence the 2026-08-28 ruling closed by honesty"
fi

# AND IT STILL HAS NO VERIFIER, asserted structurally rather than by reading the
# file: one sentence was the whole of the fix, and a second reader arriving in
# this tree is exactly what this pins against.
if ! grep -q 'slh_attest_verify\|slh_attest_load' "$HOOKS/regrounding-hook.sh"; then
  ok "spec-hash advisory boundary: the advisory tree carries NO attestation verifier, only the sentence"
else
  bad "spec-hash advisory boundary: the advisory tree carries NO attestation verifier, only the sentence" \
      "a second reader appeared in templates/hooks/, which is the A9 violation the ruling refused to buy"
fi

# A spec that is not ACTIVE is not the one being built, so it is not checked.
SHQ="$WORK/spechash-queued"; sh_fixture "$SHQ" QUEUED yes "Build the thing."
sed -e 's/Build the thing./Build the OTHER thing./' "$SHQ/specs/0001-thing.md" > "$SHQ/t" && mv "$SHQ/t" "$SHQ/specs/0001-thing.md"
run_hook "$HOOKS/regrounding-hook.sh" "$SHQ" "$(hook_payload startup)"
if sh_context | grep -q 'SPEC DRIFT'; then
  bad "spec-hash scope: only the ACTIVE spec is checked" "it warned about a QUEUED spec"
else
  ok "spec-hash scope: only the ACTIVE spec is checked"
fi

# =============================================================================
# i. jq absent: the scope hook fails closed, the pointer still ships
# =============================================================================

run_hook_nojq "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/specs/0001-thing.md")"
expect_deny "no-jq i3: the scope hook fails closed" "jq"

run_hook_nojq "$HOOKS/regrounding-hook.sh" "$RG" "$(hook_payload startup)"
expect_context "no-jq i5: the pointer still ships and names the condition" "jq is not usable"

# =============================================================================
# i-b. jq PRESENT BUT BROKEN: the same contract, through the failure mode the
# no-jq fixture could not express (leg 4, F1).
#
# `command -v jq` tests whether a file of that name is on PATH. A jq that EXISTS
# and exits nonzero (a broken dynamic library, an out-of-memory kill, a
# wrong-architecture binary) satisfied that and then produced nothing: the
# parses returned the empty string with their status discarded, the
# applicability tests matched nothing, and the close gate and the commit gate
# ALLOWED, silently, against a README that promises the opposite in as many
# words.
#
# Every case below has a HEALTHY control immediately beside it, because a deny
# that fires in all three states would satisfy this block while telling us
# nothing. The controls are the assertions that make the fixture real.
# =============================================================================

run_hook_brokenjq "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/specs/0001-thing.md")"
expect_deny "broken-jq j3: the scope hook fails CLOSED" "jq"


# And it must name the TOOL, not the config. The pre-fix scope hook failed
# closed for the wrong stated reason, blaming a perfectly valid sdd.json, which
# sends the operator to fix a file that is not broken while the gate stays down.
if printf '%s' "$HOOK_OUT" | grep -q 'sdd.json is not the problem'; then
  ok "broken-jq j3b: the scope hook names the broken tool, not the valid config"
else
  bad "broken-jq j3b: the scope hook names the broken tool, not the valid config" \
      "the deny reason did not clear sdd.json: $HOOK_OUT"
fi

# GIT, THE ONE LOAD-BEARING DEPENDENCY THAT WAS NEVER PROBED (v1.9 leg, V19-F1
# with F7; one fix, two gates, so two assertions).
#
# git is the tool these gates DECIDE with: close-gate resolves the merged ref and
# reads the spec off the branch, scope-hook asks which branch HEAD is on. With
# git present but broken every one of those reads returned an empty string, and
# empty read as "nothing to object to", so both gates emitted ZERO BYTES and the
# operation proceeded unwarned. Watched RED first on the pre-fix bytes: both
# cases below produced no output at all, while all three controls already held.
#
# Asserted on the CODE, like its toolchain siblings above and for the same
# reason: the merge payload is one the healthy gate denies anyway, so a bare
# "did it deny" would pass with or without the probe.
# The close gate's half of this fix (t3) left with that gate in 2.8.0 (spec 0144);
# the scope hook's half is t4, below.
build_brokentool_bin git

# The scope hook's fail-open was one level further in: a broken git makes the
# branch read empty, empty never equals the trunk, and the gate exits 0 on a
# write it exists to warn about.
run_hook_brokentool "$HOOKS/scope-hook.sh" "$SC" "$(edit_payload "$SC/src/app.js")"
expect_deny "toolchain t4: the scope hook names a no-git code when git is broken" "SH-NO-GIT"

# The re-grounding hook emitted literally
#   {"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":}}
# because its final `jq -Rs .` produced nothing. So on the one machine where the
# gates have silently stopped enforcing, session start produced malformed JSON
# carrying no warning at all: the notice is suppressed by exactly the condition
# it exists to announce.
run_hook_brokenjq "$HOOKS/regrounding-hook.sh" "$RG" "$(hook_payload startup)"
if printf '%s' "$HOOK_OUT" | jq -e . >/dev/null 2>&1; then
  ok "broken-jq j5: the re-grounding hook still emits VALID JSON when jq is broken"
else
  bad "broken-jq j5: the re-grounding hook still emits VALID JSON when jq is broken" \
      "stdout does not parse: ${HOOK_OUT:-<empty>}"
fi
expect_context "broken-jq j6: and it carries the warning that the gates are down" "jq is not usable"

# =============================================================================
# x. no .claude/sdd.json: every hook stays silent
# =============================================================================

BARE="$WORK/bare"
git_init "$BARE"
run_hook "$HOOKS/scope-hook.sh" "$BARE" "$(edit_payload "$BARE/src/app.js")"
expect_allow "no-sdd x1: the scope hook stays silent outside an instance"
run_hook "$HOOKS/regrounding-hook.sh" "$BARE" "$(hook_payload startup)"
expect_allow "no-sdd x2: the regrounding hook stays silent outside an instance"

# --- M-4 (spec 0203, item 2): THE HASH REFRESHED AFTER `Owns:` APPENDS IS REPORTED, NEVER SILENT ---
# With attestation off, checkpoint's `Owns:` appends drift the spec's own Spec-hash (the lines are inside
# the hashed range), the re-grounding hook warns, and a refresh by hand reported nothing (2.13.0's cold
# run refreshed it twice). spec-hash.sh --refresh-owns writes the new digest only when every difference
# from the committed spec is an appended `Owns:` line, and prints each appended file and both digests;
# any other difference is refused with nothing written (run_script is a later shard's, so the output
# is captured here). Red first: before the mode existed both failed.
SHO="$WORK/spechash-owns"; sh_fixture "$SHO" ACTIVE yes "Build the thing."
git_init "$SHO"; git -C "$SHO" add -A; git -C "$SHO" -c core.hooksPath=/dev/null commit -qm "flip 0001 ACTIVE" >/dev/null 2>&1
SHO_OLD="$(grep -m1 'Spec-hash:' "$SHO/specs/0001-thing.md" | sed 's/.*Spec-hash: //')"
awk '{ print } /^Status: ACTIVE$/ { print "Owns: src/a.js"; print "Owns: src/b.js" }' "$SHO/specs/0001-thing.md" > "$SHO/t" && mv "$SHO/t" "$SHO/specs/0001-thing.md"
SHO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SHO/specs/0001-thing.md" 2>&1)"; SHO_RC=$?
SHO_NEW="$(grep -m1 'Spec-hash:' "$SHO/specs/0001-thing.md" | sed 's/.*Spec-hash: //')"
if [[ "$SHO_RC" -eq 0 && "$SHO_NEW" != "$SHO_OLD" && "$SHO_NEW" == "$(bash "$ROOT/scripts/spec-hash.sh" "$SHO/specs/0001-thing.md")" ]] \
   && grep -q 'REFRESHED' <<< "$SHO_OUT" && grep -qF 'src/a.js' <<< "$SHO_OUT" && grep -qF 'src/b.js' <<< "$SHO_OUT" \
   && grep -qF "$SHO_OLD" <<< "$SHO_OUT" && grep -qF "$SHO_NEW" <<< "$SHO_OUT"; then
  ok "0203 M-4 a: after Owns: appends the refresh writes the new digest and prints each appended file and both digests"
else
  bad "0203 M-4 a: after Owns: appends the refresh writes the new digest and prints each appended file and both digests" "rc=$SHO_RC field $SHO_OLD -> $SHO_NEW: $(tr '\n' ' ' <<< "$SHO_OUT" | cut -c1-220)"
fi
git -C "$SHO" checkout -q -- specs/0001-thing.md
awk '/^Build the thing\.$/ { print "Build a different thing."; next } { print } /^Status: ACTIVE$/ { print "Owns: src/a.js" }' "$SHO/specs/0001-thing.md" > "$SHO/t" && mv "$SHO/t" "$SHO/specs/0001-thing.md"
SHO_SUM="$(cksum < "$SHO/specs/0001-thing.md")"
SHO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SHO/specs/0001-thing.md" 2>&1)"; SHO_RC=$?
if [[ "$SHO_RC" -eq 1 && "$(cksum < "$SHO/specs/0001-thing.md")" == "$SHO_SUM" ]] && grep -q 'NOT REFRESHED' <<< "$SHO_OUT" && grep -q 'REVISED' <<< "$SHO_OUT"; then
  ok "0203 M-4 b: an Owns: append beside an edit to the spec's body is refused, the REVISED route named, the file unchanged"
else
  bad "0203 M-4 b: an Owns: append beside an edit to the spec's body is refused, the REVISED route named, the file unchanged" "rc=$SHO_RC: $(tr '\n' ' ' <<< "$SHO_OUT" | cut -c1-220)"
fi
# An appended Owns: line outside the ownership grammar (intake row 68): the refresh re-signed a glob that the append
# refuses. Red first on the bytes before it: REFRESHED. It reads the refreshed spec through the one grammar.
git -C "$SHO" checkout -q -- specs/0001-thing.md
awk '{ print } /^Status: ACTIVE$/ { print "Owns: src/*" }' "$SHO/specs/0001-thing.md" > "$SHO/t" && mv "$SHO/t" "$SHO/specs/0001-thing.md"
SHO_SUM="$(cksum < "$SHO/specs/0001-thing.md")"
SHO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SHO/specs/0001-thing.md" 2>&1)"; SHO_RC=$?
if [[ "$SHO_RC" -eq 1 && "$(cksum < "$SHO/specs/0001-thing.md")" == "$SHO_SUM" ]] && grep -q '\[ST-OWNS-SHAPE\]' <<< "$SHO_OUT" && grep -q 'NOT REFRESHED' <<< "$SHO_OUT"; then
  ok "0259 row 68: an appended Owns: glob is refused by the refresh as by the append, ST-OWNS-SHAPE, the file unchanged"
else
  bad "0259 row 68: an appended Owns: glob is refused by the refresh as by the append" "rc=$SHO_RC: $(tr '\n' ' ' <<< "$SHO_OUT" | cut -c1-220)"
fi
fi; shard_region_end
# <<< SHARD-END session-gates-01

# --- THE HASHED RANGE ENDS OUTSIDE A CLOSED FENCE: the writer and the session warning ---
# Each fenced member is hashed by scripts/spec-hash.sh and compared with the digest of its expected
# range, read with head; then the digest is written into the field and the regrounding hook, which
# prints no digest, gives its verdict: no SPEC DRIFT on a spec the writer signed.
# >>> SHARD-BEGIN fence-lock-01 cost=2
if shard_region fence-lock-01; then
FL1_N=0; FL1_BAD=""; FL1_HOOK_BAD=""
for fl1_m in $FENCE_MEMBERS; do
  FL1="$WORK/fence-lock-01-$fl1_m"; sh_fixture "$FL1" ACTIVE no "x"
  fl1_k="$(fence_member "$fl1_m" "$FL1/specs/0001-thing.md")"
  fl1_want="$(fence_expected "$FL1/specs/0001-thing.md" "$fl1_k")"
  fl1_got="$(bash "$ROOT/scripts/spec-hash.sh" "$FL1/specs/0001-thing.md" 2>/dev/null)"
  FL1_N=$((FL1_N + 1))
  [[ -n "$fl1_want" && "$fl1_got" == "$fl1_want" ]] || FL1_BAD="$FL1_BAD $fl1_m"
  LC_ALL=C sed -e "s/^Spec-hash: PLACEHOLDER/Spec-hash: $fl1_got/" "$FL1/specs/0001-thing.md" > "$FL1/t" && mv "$FL1/t" "$FL1/specs/0001-thing.md"
  run_hook "$HOOKS/regrounding-hook.sh" "$FL1" "$(hook_payload startup)"
  if [[ "$HOOK_RC" -ne 0 ]] || sh_context | grep -q 'SPEC DRIFT'; then FL1_HOOK_BAD="$FL1_HOOK_BAD $fl1_m"; fi
done
if [[ "$FL1_N" -eq 12 && -z "$FL1_BAD" ]]; then
  ok "fence lock 01 a: spec-hash.sh cuts the range at the first Closing report heading outside a closed fence, on all 12 fenced members"
else
  bad "fence lock 01 a: spec-hash.sh cuts the range at the first Closing report heading outside a closed fence, on all 12 fenced members" \
      "$FL1_N members read; the writer disagrees with the expected range on:$FL1_BAD"
fi
if [[ "$FL1_N" -eq 12 && -z "$FL1_HOOK_BAD" ]]; then
  ok "fence lock 01 b: the regrounding hook draws no SPEC DRIFT on any of the 12 fenced members the writer signed"
else
  bad "fence lock 01 b: the regrounding hook draws no SPEC DRIFT on any of the 12 fenced members the writer signed" \
      "$FL1_N members read; the session warning disagrees with the writer on:$FL1_HOOK_BAD"
fi
fi; shard_region_end
# <<< SHARD-END fence-lock-01

# --- ONE CALL DECLARES A FILE AND RE-SIGNS: spec-hash.sh --append-owns ---
# The order that cannot be got wrong: the call writes each Owns: line and the new digest together, and
# the spec is committed with the file. It checks what --refresh-owns checks (tracked, a recorded hash,
# the committed spec in step with it, no other change in the range), decides each file argument by the
# ownership grammar of the hook library (SLH_OWNS_AWK, the one grammar), and writes nothing on any
# refusal. A leading dash, a space, a backslash and a newline are each decided by that grammar, and the
# end-of-options marker is accepted.
# >>> SHARD-BEGIN append-owns-01 cost=2
if shard_region append-owns-01; then
AO_HOME="$HOME"; HOME="$WORK/append-owns-01-home"; export HOME; mkdir -p "$HOME"
ao_fixture() { # ao_fixture <dir>: an ACTIVE spec with its Spec-hash, committed
  sh_fixture "$1" ACTIVE yes "Build the thing."
  git_init "$1"; git -C "$1" add -A >/dev/null 2>&1; git -C "$1" -c core.hooksPath=/dev/null commit -qm "flip 0001 ACTIVE" >/dev/null 2>&1
}
ao_field() { grep -m1 'Spec-hash:' "$1" | sed 's/.*Spec-hash: //'; }
AO="$WORK/append-owns-01"; ao_fixture "$AO"; AO_S="$AO/specs/0001-thing.md"
AO_OLD="$(ao_field "$AO_S")"
AO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$AO_S" src/a.js 2>&1)"; AO_RC=$?
AO_NEW="$(ao_field "$AO_S")"
if [[ "$AO_RC" -eq 0 && "$AO_NEW" != "$AO_OLD" && "$AO_NEW" == "$(bash "$ROOT/scripts/spec-hash.sh" "$AO_S" 2>/dev/null)" ]] \
   && [[ "$(sed -n '/^Spec-hash:/{n;p;}' "$AO_S")" == "Owns: src/a.js" ]] \
   && grep -qF 'appended: src/a.js' <<< "$AO_OUT" && grep -qF "$AO_OLD" <<< "$AO_OUT" && grep -qF "$AO_NEW" <<< "$AO_OUT"; then
  ok "append owns a: one file is declared after the Spec-hash line, the new digest written equal to a fresh hash, the file and both digests printed"
else
  bad "append owns a: one file is declared after the Spec-hash line, the new digest written equal to a fresh hash, the file and both digests printed" "rc=$AO_RC $AO_OLD -> $AO_NEW: $(tr '\n' ' ' <<< "$AO_OUT" | cut -c1-300)"
fi
git -C "$AO" add -A >/dev/null 2>&1; git -C "$AO" -c core.hooksPath=/dev/null commit -qm "declare src/a.js" >/dev/null 2>&1
AO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$AO_S" src/b.js src/a.js 'src/c d.js' -- -e.js 2>&1)"; AO_RC=$?
AO_OWNS="$(grep '^Owns: ' "$AO_S" | tr '\n' '|')"
if [[ "$AO_RC" -eq 0 && "$AO_OWNS" == "Owns: src/a.js|Owns: src/b.js|Owns: src/c d.js|Owns: -e.js|" && "$(ao_field "$AO_S")" == "$(bash "$ROOT/scripts/spec-hash.sh" "$AO_S" 2>/dev/null)" ]] \
   && grep -qF 'already declared: src/a.js' <<< "$AO_OUT"; then
  ok "append owns b: several files in one call, each after the last Owns: line, one already declared skipped and said, a space and a leading dash kept as the grammar reads them, the end-of-options marker accepted"
else
  bad "append owns b: several files in one call, each after the last Owns: line, one already declared skipped and said, a space and a leading dash kept as the grammar reads them, the end-of-options marker accepted" "rc=$AO_RC owns=$AO_OWNS: $(tr '\n' ' ' <<< "$AO_OUT" | cut -c1-300)"
fi
git -C "$AO" add -A >/dev/null 2>&1; git -C "$AO" -c core.hooksPath=/dev/null commit -qm "declare three more" >/dev/null 2>&1
AO_REF_BAD=""
for ao_arg in 'src/*.js' 'src/' 'src\x.js' "$(printf 'src/x.js\nOwns: src/y.js')" './src/x.js' "src/x.js$(printf '\r')"; do
  AO_SUM="$(cksum < "$AO_S")"
  AO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$AO_S" src/fine.js "$ao_arg" 2>&1)"; AO_RC=$?
  if [[ "$AO_RC" -ne 1 || "$(cksum < "$AO_S")" != "$AO_SUM" ]] || ! grep -q '\[ST-OWNS-SHAPE\]' <<< "$AO_OUT" || ! grep -q '^Next: ' <<< "$AO_OUT"; then
    AO_REF_BAD="$AO_REF_BAD [$(printf '%s' "$ao_arg" | tr '\n\r' 'NR')] rc=$AO_RC"
  fi
done
if [[ -z "$AO_REF_BAD" ]]; then
  ok "append owns c: a glob, a directory, a backslash, a newline, a ./ path and a carriage return are each refused by the grammar with ST-OWNS-SHAPE and a Next line, nothing written"
else
  bad "append owns c: a glob, a directory, a backslash, a newline, a ./ path and a carriage return are each refused by the grammar with ST-OWNS-SHAPE and a Next line, nothing written" "$AO_REF_BAD"
fi
# An edited line in the range, and a committed spec already out of step: refused, nothing written.
sed -e 's/^Build the thing\.$/Build a different thing./' "$AO_S" > "$AO/t" && mv "$AO/t" "$AO_S"
AO_SUM="$(cksum < "$AO_S")"
AO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$AO_S" src/z.js 2>&1)"; AO_RC=$?
AO_E1=0; [[ "$AO_RC" -eq 1 && "$(cksum < "$AO_S")" == "$AO_SUM" ]] && grep -q '\[ST-SPEC-DRIFTED\]' <<< "$AO_OUT" && grep -q 'REVISED' <<< "$AO_OUT" && AO_E1=1
git -C "$AO" add -A >/dev/null 2>&1; git -C "$AO" -c core.hooksPath=/dev/null commit -qm "an edit committed" >/dev/null 2>&1
AO_SUM="$(cksum < "$AO_S")"
AO_OUT2="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$AO_S" src/z.js 2>&1)"; AO_RC2=$?
AO_E2=0; [[ "$AO_RC2" -eq 1 && "$(cksum < "$AO_S")" == "$AO_SUM" ]] && grep -q '\[ST-SPEC-DRIFTED\]' <<< "$AO_OUT2" && AO_E2=1
if [[ "$AO_E1" -eq 1 && "$AO_E2" -eq 1 ]]; then
  ok "append owns d: an edited line in the range, and a committed spec already out of step with its hash, are refused ST-SPEC-DRIFTED with nothing written"
else
  bad "append owns d: an edited line in the range, and a committed spec already out of step with its hash, are refused ST-SPEC-DRIFTED with nothing written" "edit rc=$AO_RC: $(tr '\n' ' ' <<< "$AO_OUT" | cut -c1-200) / committed rc=$AO_RC2: $(tr '\n' ' ' <<< "$AO_OUT2" | cut -c1-200)"
fi
# --refresh-owns stays, unchanged, for a line written by hand.
AO2="$WORK/append-owns-01-refresh"; ao_fixture "$AO2"
awk '{ print } /^Spec-hash:/ { print "Owns: src/h.js" }' "$AO2/specs/0001-thing.md" > "$AO2/t" && mv "$AO2/t" "$AO2/specs/0001-thing.md"
AO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$AO2/specs/0001-thing.md" 2>&1)"; AO_RC=$?
if [[ "$AO_RC" -eq 0 ]] && grep -q 'REFRESHED' <<< "$AO_OUT" && [[ "$(ao_field "$AO2/specs/0001-thing.md")" == "$(bash "$ROOT/scripts/spec-hash.sh" "$AO2/specs/0001-thing.md" 2>/dev/null)" ]]; then
  ok "append owns e: --refresh-owns still re-signs a line written by hand"
else
  bad "append owns e: --refresh-owns still re-signs a line written by hand" "rc=$AO_RC: $(tr '\n' ' ' <<< "$AO_OUT" | cut -c1-200)"
fi
# A spec with CRLF line endings: the declaration is written with the same ending as the line above it.
AO3="$WORK/append-owns-01-crlf"; ao_fixture "$AO3"; AO3_S="$AO3/specs/0001-thing.md"
LC_ALL=C sed -e 's/$/\r/' "$AO3_S" > "$AO3/t" && mv "$AO3/t" "$AO3_S"
AO3_H="$(bash "$ROOT/scripts/spec-hash.sh" "$AO3_S" 2>/dev/null)"
LC_ALL=C sed -e "s/^Spec-hash: [^[:space:]]*/Spec-hash: $AO3_H/" "$AO3_S" > "$AO3/t" && mv "$AO3/t" "$AO3_S"
git -C "$AO3" add -A >/dev/null 2>&1; git -C "$AO3" -c core.hooksPath=/dev/null commit -qm "crlf" >/dev/null 2>&1
AO_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$AO3_S" src/a.js 2>&1)"; AO_RC=$?
AO3_LF="$(LC_ALL=C grep -c $'[^\r]$' "$AO3_S")"
if [[ "$AO_RC" -eq 0 && "$AO3_LF" -eq 0 ]] && LC_ALL=C grep -q $'^Owns: src/a.js\r$' "$AO3_S" && [[ "$(ao_field "$AO3_S" | tr -d '\r')" == "$(bash "$ROOT/scripts/spec-hash.sh" "$AO3_S" 2>/dev/null)" ]]; then
  ok "append owns f: in a spec with CRLF line endings the declaration is written with CRLF, no line left without its CR, the digest equal to a fresh hash"
else
  bad "append owns f: in a spec with CRLF line endings the declaration is written with CRLF, no line left without its CR, the digest equal to a fresh hash" "rc=$AO_RC lines-without-CR=$AO3_LF: $(tr '\n' ' ' <<< "$AO_OUT" | cut -c1-200)"
fi
HOME="$AO_HOME"; export HOME
fi; shard_region_end
# <<< SHARD-END append-owns-01

# --- THE WRITER SAYS WHAT A READER WILL SEE: the cut skew and the fence never closed ---
# At a flip and at an append the writer warns, on stderr through the one printer, with a code and one
# Next line, the digest still on stdout and the exit 0: (1) when the spec quotes the Closing report
# heading in a closed fence above its real one AND the instance records a plugin.version older than
# this plugin's (absent or unreadable reads as older), because hooks stamped before this cut end the
# range at the quote; (2) when the range ends at a heading inside a fence never closed, because a
# fence line written later in the Closing report would close it and move the end. Outside an
# instance, and on a plain spec, nothing more is printed.
# >>> SHARD-BEGIN hash-warn-01 cost=2
if shard_region hash-warn-01; then
HW_HOME="$HOME"; HOME="$WORK/hash-warn-01-home"; export HOME; mkdir -p "$HOME"
HW_THIS="$(bash "$ROOT/scripts/plugin-version.sh")"
hw_case() { # hw_case <dir> <member> <recorded: a version | absent | garbage | none>: HW_OUT, HW_ERR, HW_RC
  local d="$1"
  sh_fixture "$d" ACTIVE no "x"
  fence_member "$2" "$d/specs/0001-thing.md" >/dev/null
  case "$3" in
    none) rm -f "$d/.claude/sdd.json" ;;
    absent) ;;
    garbage) printf '{"trunk":"main","plugin":{"version":"not a version"}}\n' > "$d/.claude/sdd.json" ;;
    *) printf '{"trunk":"main","scaffolded":true,"plugin":{"version":"%s"}}\n' "$3" > "$d/.claude/sdd.json" ;;
  esac
  HW_OUT="$(bash "$ROOT/scripts/spec-hash.sh" "$d/specs/0001-thing.md" 2>"$d.err")"; HW_RC=$?
  HW_ERR="$(cat "$d.err")"
}
HW_BAD=""
hw_case "$WORK/hw-skew-old" backtick 1.0.0
[[ "$HW_RC" -eq 0 && "$HW_OUT" =~ ^[0-9a-f]{64}$ ]] && grep -q '\[ST-SPEC-CUT-SKEW\]' <<< "$HW_ERR" && grep -q '^Next: .*/setlist:upgrade' <<< "$HW_ERR" || HW_BAD="$HW_BAD old:[$HW_RC $(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
hw_case "$WORK/hw-skew-absent" backtick absent
grep -q '\[ST-SPEC-CUT-SKEW\]' <<< "$HW_ERR" || HW_BAD="$HW_BAD absent:[$(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
hw_case "$WORK/hw-skew-garbage" backtick garbage
grep -q '\[ST-SPEC-CUT-SKEW\]' <<< "$HW_ERR" || HW_BAD="$HW_BAD garbage:[$(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
if [[ -z "$HW_BAD" ]]; then
  ok "hash warn a: a fenced quote above the real heading under a recorded plugin older than this one (or none, or unreadable) warns ST-SPEC-CUT-SKEW with a Next line naming /setlist:upgrade, the digest printed, exit 0"
else
  bad "hash warn a: a fenced quote above the real heading under a recorded plugin older than this one (or none, or unreadable) warns ST-SPEC-CUT-SKEW with a Next line naming /setlist:upgrade, the digest printed, exit 0" "$HW_BAD"
fi
HW_BAD=""
hw_case "$WORK/hw-skew-same" backtick "$HW_THIS"
[[ "$HW_RC" -eq 0 && -n "$HW_OUT" && -z "$HW_ERR" ]] || HW_BAD="$HW_BAD same:[$(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
hw_case "$WORK/hw-plain-old" plain 1.0.0
[[ "$HW_RC" -eq 0 && -n "$HW_OUT" && -z "$HW_ERR" ]] || HW_BAD="$HW_BAD plain:[$(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
hw_case "$WORK/hw-skew-outside" backtick none
[[ "$HW_RC" -eq 0 && -n "$HW_OUT" && -z "$HW_ERR" ]] || HW_BAD="$HW_BAD outside:[$(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
if [[ -z "$HW_BAD" ]]; then
  ok "hash warn b: the same spec under this plugin's own version, a plain spec under an older one, and a spec outside an instance print the digest and nothing more"
else
  bad "hash warn b: the same spec under this plugin's own version, a plain spec under an older one, and a spec outside an instance print the digest and nothing more" "$HW_BAD"
fi
HW_BAD=""
hw_case "$WORK/hw-open" open3 "$HW_THIS"
[[ "$HW_RC" -eq 0 && "$HW_OUT" =~ ^[0-9a-f]{64}$ ]] && grep -q '\[ST-SPEC-FENCE-OPEN\]' <<< "$HW_ERR" && grep -q '^Next: close the fence above the Closing report heading' <<< "$HW_ERR" || HW_BAD="$HW_BAD flip:[$HW_RC $(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-200)]"
HWA="$WORK/hw-open-append"; hw_case "$HWA" open3 "$HW_THIS"
LC_ALL=C sed -e "s/^Spec-hash: PLACEHOLDER/Spec-hash: $HW_OUT/" "$HWA/specs/0001-thing.md" > "$HWA/t" && mv "$HWA/t" "$HWA/specs/0001-thing.md"
git_init "$HWA"; git -C "$HWA" add -A >/dev/null 2>&1; git -C "$HWA" -c core.hooksPath=/dev/null commit -qm "flip" >/dev/null 2>&1
HW_OUT="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$HWA/specs/0001-thing.md" src/a.js 2>"$HWA.err")"; HW_RC=$?
[[ "$HW_RC" -eq 0 ]] && grep -q '\[ST-SPEC-FENCE-OPEN\]' "$HWA.err" && grep -qF 'appended: src/a.js' <<< "$HW_OUT" || HW_BAD="$HW_BAD append:[$HW_RC $(tr '\n' ' ' < "$HWA.err" | cut -c1-200)]"
# A fence of 250 backticks never closed (0257-L1-F5): a closing run of 200 did not close it, so nothing warned.
hw_case "$WORK/hw-open250" open250 "$HW_THIS"
[[ "$HW_RC" -eq 0 && "$HW_OUT" =~ ^[0-9a-f]{64}$ ]] && grep -q '\[ST-SPEC-FENCE-OPEN\]' <<< "$HW_ERR" || HW_BAD="$HW_BAD open250:[$HW_RC $(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-200)]"
hw_case "$WORK/hw-closed4" open3closed4 "$HW_THIS"
[[ "$HW_RC" -eq 0 && -z "$HW_ERR" ]] || HW_BAD="$HW_BAD closed:[$(tr '\n' ' ' <<< "$HW_ERR" | cut -c1-160)]"
if [[ -z "$HW_BAD" ]]; then
  ok "hash warn c: a range ending at a heading inside a fence never closed warns ST-SPEC-FENCE-OPEN at the flip and at an append, Next: close the fence above the Closing report heading, exit 0; once closed, nothing"
else
  bad "hash warn c: a range ending at a heading inside a fence never closed warns ST-SPEC-FENCE-OPEN at the flip and at an append, Next: close the fence above the Closing report heading, exit 0; once closed, nothing" "$HW_BAD"
fi
HW_Q="$WORK/hw-quote-only"; mkdir -p "$HW_Q/.claude" "$HW_Q/specs"
printf '{"trunk":"main","scaffolded":true,"plugin":{"version":"1.0.0"}}\n' > "$HW_Q/.claude/sdd.json"
printf '# Spec 0001\n\nSpec-hash: x\nOwns: a.txt\n\n```\n## Closing report\n```\n\nbody\n' > "$HW_Q/specs/0001-thing.md"
HW_OUT="$(bash "$ROOT/scripts/spec-hash.sh" "$HW_Q/specs/0001-thing.md" 2>"$HW_Q.err")"; HW_RC=$?
if [[ "$HW_RC" -eq 0 && "$HW_OUT" =~ ^[0-9a-f]{64}$ ]] && grep -q '\[ST-SPEC-CUT-SKEW\]' "$HW_Q.err"; then
  ok "hash warn d: a spec whose only Closing report heading is a fenced quote, under an older recorded plugin, warns ST-SPEC-CUT-SKEW (the older hooks still cut at the quote)"
else
  bad "hash warn d: a spec whose only Closing report heading is a fenced quote, under an older recorded plugin, warns ST-SPEC-CUT-SKEW (the older hooks still cut at the quote)" "rc=$HW_RC $(tr '\n' ' ' < "$HW_Q.err" | cut -c1-200)"
fi
HOME="$HW_HOME"; export HOME
fi; shard_region_end
# <<< SHARD-END hash-warn-01

# =============================================================================
# y. stamp integrity: hooks are copied byte-verbatim (C2)
# =============================================================================

STAMP_TARGET="$WORK/stamped"
cat > "$WORK/answers.txt" <<'EOF'
project_name=Fixture
stack=bash
working_mode=solo
ui=no
opusplan_verified=yes
design_surface=no
EOF
# The stamp RUNS here, in the prelude, because every shard reads its result (STAMP_TARGET and the
# answers file); its ASSERTION is a region of its own (spec 0168): a prelude that asserts only what
# cannot differ by platform keeps run-shards.sh's prelude-agreement refusal meaningful on Windows,
# where this case can fail in one shard and pass in the next.
STAMP_RC=0
bash "$ROOT/scripts/stamp.sh" "$WORK/answers.txt" "$STAMP_TARGET" >/dev/null 2>&1 || STAMP_RC=$?

# >>> SHARD-BEGIN stamp-verbatim-01 cost=1
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region stamp-verbatim-01; then
if [[ "$STAMP_RC" -eq 0 ]]; then
  STAMP_DIFF=""
  for h in scope-hook regrounding-hook stop-hook bypass-deny; do
    if ! cmp -s "$HOOKS/$h.sh" "$STAMP_TARGET/.claude/hooks/$h.sh"; then
      STAMP_DIFF="$STAMP_DIFF $h.sh"
    fi
  done
  if [[ -z "$STAMP_DIFF" ]]; then
    ok "stamp y: stamp.sh copies all four hooks byte-verbatim"
  else
    bad "stamp y: stamp.sh copies all four hooks byte-verbatim" \
        "these differ from templates/hooks:$STAMP_DIFF (substitution must never touch hook files)"
  fi
else
  bad "stamp y: stamp.sh copies all four hooks byte-verbatim" "stamp.sh exited $STAMP_RC"
fi
fi; shard_region_end
# <<< SHARD-END stamp-verbatim-01


# THE CLOSE REVIEWER, STAMPED (spec 0175, item 1): the prelude's stamp (STAMP_TARGET) writes the
# read-only agent byte-verbatim, its model line names the ALIAS (never a version: the edition's
# Part 2 table names tiers), and the two other places that deliver it say so: the upgrade adds it
# where missing, as it adds the qa-verifier, and STAMP-TREE maps it.
# >>> SHARD-BEGIN close-review-stamp-0175 cost=1
if shard_region close-review-stamp-0175; then
CRS_F="$STAMP_TARGET/.claude/agents/close-reviewer.md"
CRS_BAD=""
[[ "$STAMP_RC" -eq 0 ]] || CRS_BAD="$CRS_BAD stamp-rc=$STAMP_RC"
if [[ ! -f "$CRS_F" ]]; then CRS_BAD="$CRS_BAD agent-absent"
elif ! cmp -s "$ROOT/templates/claude/agents/close-reviewer.md" "$CRS_F"; then CRS_BAD="$CRS_BAD agent-not-byte-identical"; fi
CRS_FM="$(awk 'NR == 1 && $0 == "---" { on = 1; next } on && $0 == "---" { exit } on' "$CRS_F" 2>/dev/null || true)" # fail-open-ok: an empty frontmatter fails every line below
grep -qx 'name: close-reviewer' <<< "$CRS_FM" || CRS_BAD="$CRS_BAD name"
grep -qx 'model: opus' <<< "$CRS_FM" || CRS_BAD="$CRS_BAD model-not-the-opus-alias"
# Read-only since 2.12.0 by an allow-list (spec 0185, item 4): no Write, no Edit among its tools.
CRS_TOOLS="$(sed -n 's/^tools: //p' <<< "$CRS_FM")"
[[ -n "$CRS_TOOLS" ]] && ! grep -qwE 'Write|Edit|MultiEdit|NotebookEdit' <<< "$CRS_TOOLS" || CRS_BAD="$CRS_BAD not-read-only"
grep -qF 'templates/claude/agents/close-reviewer.md' "$ROOT/skills/upgrade/SKILL.md" || CRS_BAD="$CRS_BAD upgrade-does-not-add-it"
grep -qF '| `claude/agents/close-reviewer.md` | `.claude/agents/close-reviewer.md` |' "$ROOT/templates/STAMP-TREE.md" || CRS_BAD="$CRS_BAD stamp-tree-row"
if [[ -z "$CRS_BAD" ]]; then
  ok "0175 cr stamp: the stamp writes the close-reviewer agent byte-verbatim (opus alias, read-only), the upgrade adds it where missing, STAMP-TREE maps it"
else
  bad "0175 cr stamp: the stamp writes the close-reviewer agent byte-verbatim (opus alias, read-only), the upgrade adds it where missing, STAMP-TREE maps it" "$CRS_BAD"
fi
fi; shard_region_end
# <<< SHARD-END close-review-stamp-0175

# THE SPEC READER, STAMPED (spec 0194, item 4; C-80, R9.1): the pre-build reading at spec
# approval. The prelude's stamp writes it byte-verbatim; it runs on the delegated tier's alias,
# its tools are Read, Grep and Glob (no Bash, so no write the harness would not stop), and the
# places that deliver and describe it name it: STAMP-TREE, the upgrade skill, the spec-authoring
# skill's one advisory step and Part 7's loop.
# >>> SHARD-BEGIN spec-reader-stamp-0194 cost=1
if shard_region spec-reader-stamp-0194; then
SRS_F="$STAMP_TARGET/.claude/agents/spec-reader.md"
SRS_BAD=""
[[ "$STAMP_RC" -eq 0 ]] || SRS_BAD="$SRS_BAD stamp-rc=$STAMP_RC"
if [[ ! -f "$SRS_F" ]]; then SRS_BAD="$SRS_BAD agent-absent"
elif ! cmp -s "$ROOT/templates/claude/agents/spec-reader.md" "$SRS_F"; then SRS_BAD="$SRS_BAD agent-not-byte-identical"; fi
SRS_FM="$(awk 'NR == 1 && $0 == "---" { on = 1; next } on && $0 == "---" { exit } on' "$SRS_F" 2>/dev/null || true)" # fail-open-ok: an empty frontmatter fails every line below
grep -qx 'name: spec-reader' <<< "$SRS_FM" || SRS_BAD="$SRS_BAD name"
grep -qx 'model: haiku' <<< "$SRS_FM" || SRS_BAD="$SRS_BAD model-not-the-haiku-alias"
grep -qx 'tools: Read, Grep, Glob' <<< "$SRS_FM" || SRS_BAD="$SRS_BAD tools-not-read-grep-glob"
grep -qF 'templates/claude/agents/spec-reader.md' "$ROOT/skills/upgrade/SKILL.md" || SRS_BAD="$SRS_BAD upgrade"
grep -qF '| `claude/agents/spec-reader.md` | `.claude/agents/spec-reader.md` |' "$ROOT/templates/STAMP-TREE.md" || SRS_BAD="$SRS_BAD stamp-tree-row"
grep -qF 'run the stamped `spec-reader`' "$ROOT/skills/spec-authoring/SKILL.md" || SRS_BAD="$SRS_BAD spec-authoring-step"
grep -qF 'The pre-build reading (new in' "$ROOT/setlist-operations.md" || SRS_BAD="$SRS_BAD part-7"
if [[ -z "$SRS_BAD" ]]; then
  ok "0194 spec reader stamp: the stamp writes the spec-reader agent byte-verbatim (haiku alias, Read, Grep and Glob only), and STAMP-TREE, the upgrade, spec-authoring and Part 7 name it"
else
  bad "0194 spec reader stamp: the stamp writes the spec-reader agent byte-verbatim (haiku alias, Read, Grep and Glob only), and STAMP-TREE, the upgrade, spec-authoring and Part 7 name it" "$SRS_BAD"
fi
fi; shard_region_end
# <<< SHARD-END spec-reader-stamp-0194
