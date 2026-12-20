#!/usr/bin/env bash
# test/suite/03-trunk-rules-and-hook-audits.sh: shard 3 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# 1.0.3, IN-3: NotebookEdit reaches the trunk rule (notebook_path), and a
# pathless write-tool event denies instead of slipping through.
# =============================================================================

# >>> SHARD-BEGIN trunk-rules-audits-03 cost=1
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region trunk-rules-audits-03; then
NB="$WORK/scope-notebook"
git_init "$NB"
sdd_json "$NB"

notebook_payload() { # notebook_payload <notebook_path>
  jq -nc --arg p "$1" '{tool_name:"NotebookEdit", tool_input:{notebook_path:$p}}'
}

run_hook "$HOOKS/scope-hook.sh" "$NB" "$(notebook_payload "$NB/src/model.ipynb")"
expect_deny "scope nb-a: NotebookEdit into src/ on the trunk is denied" "never lands"

git -C "$NB" checkout -q -b spec/0002-notebooks
run_hook "$HOOKS/scope-hook.sh" "$NB" "$(notebook_payload "$NB/src/model.ipynb")"
expect_allow "scope nb-b: NotebookEdit into src/ on a spec branch is allowed"
git -C "$NB" checkout -q main

# A matched write tool that carries NEITHER path field is a harness-shape
# change the gate cannot evaluate; it denies rather than guessing (this was
# the exact silent path NotebookEdit used to take).
run_hook "$HOOKS/scope-hook.sh" "$NB" "$(jq -nc '{tool_name:"Edit", tool_input:{}}')"
expect_deny "scope nb-c: a pathless write-tool event on the trunk is denied" "neither file_path nor notebook_path"

# Off the trunk the pathless event stays silent: the gate only guards the trunk.
git -C "$NB" checkout -q spec/0002-notebooks
run_hook "$HOOKS/scope-hook.sh" "$NB" "$(jq -nc '{tool_name:"Edit", tool_input:{}}')"
expect_allow "scope nb-d: a pathless write-tool event off the trunk is allowed"
git -C "$NB" checkout -q main

# The template wires the full write-tool matcher list.
if grep -q '"matcher": "Write|Edit|MultiEdit|NotebookEdit"' "$ROOT/templates/claude/settings.json.tmpl"; then
  ok "scope nb-e: settings.json.tmpl wires the full write-tool matcher list"
else
  bad "scope nb-e: settings.json.tmpl wires the full write-tool matcher list" \
      "the Write|Edit|MultiEdit|NotebookEdit matcher is missing from the template"
fi

# =============================================================================
# 1.0.3, IN-2: every command hook in the template carries an explicit timeout.
# A timed-out hook is cancelled by the harness and the tool call proceeds, so
# a hook with no timeout key is a gate wearing the harness default as a
# silent ceiling.
# =============================================================================

# ENTRIES, NOT LINES (CHK-SUITE's timeout arm, 0148's E-4, taken in spec 0150).
# The count was two greps, so a newline-stripped template was ONE line and
# passed having evaluated one entry. It now reads the template as JSON: every
# command hook under every event, and those whose timeout is a number. The
# {{IF:...}} markers are resolved by deleting the marker, not the line, because
# the suite's `grep -v '^{{IF:'` would erase a one-line template whole.
timeout_entries() { # timeout_entries <template> -> "<commands> <with a numeric timeout>", or nothing when unparseable
  sed -e 's/{{IF:[A-Z_]*}}//' -e 's/{{[A-Z_]*}}/x/g' "$1" \
    | jq -r '[.hooks[][] | .hooks[] | select(.type == "command")] | "\(length) \([.[] | select(.timeout | type == "number")] | length)"' 2>/dev/null
}
TO_MUT="$WORK/settings-oneline.tmpl"
awk '{ l[NR] = $0 } END { for (i = 1; i <= NR; i++) if (!d && l[i] ~ /"timeout":/) { sub(/,[[:space:]]*$/, "", l[i-1]); skip[i] = 1; d = 1 }
                         for (i = 1; i <= NR; i++) if (!skip[i]) print l[i] }' "$ROOT/templates/claude/settings.json.tmpl" > "$TO_MUT.a"
tr -d '\n' < "$TO_MUT.a" > "$TO_MUT"
TO_MUT_READ="$(timeout_entries "$TO_MUT")"
if [[ -n "$TO_MUT_READ" && "${TO_MUT_READ% *}" -ne "${TO_MUT_READ#* }" ]]; then
  ok "timeout b: a newline-stripped template with one entry's timeout removed is caught ($TO_MUT_READ)"
else
  bad "timeout b: a newline-stripped template with one entry's timeout removed is caught" \
      "read '${TO_MUT_READ:-<unparseable>}'; the count cannot see the entry it lost"
fi
TO_READ="$(timeout_entries "$ROOT/templates/claude/settings.json.tmpl")"
TYPE_COUNT="${TO_READ% *}"; TIMEOUT_COUNT="${TO_READ#* }"
if [[ -z "$TO_READ" ]]; then
  bad "timeout a: every command hook in the template carries a timeout" \
      "the template did not parse as JSON with its markers resolved; the check exercised nothing"
elif [[ "$TYPE_COUNT" -eq 0 ]]; then
  bad "timeout a: every command hook in the template carries a timeout" \
      "found zero command hooks in the template; the check exercised nothing"
elif [[ "$TYPE_COUNT" -eq "$TIMEOUT_COUNT" ]]; then
  ok "timeout a: all $TYPE_COUNT command hooks in the template carry an explicit timeout"
else
  bad "timeout a: every command hook in the template carries a timeout" \
      "$TYPE_COUNT command hooks but $TIMEOUT_COUNT timeout keys"
fi

# =============================================================================
# 1.0.3, IN-9: every exit 0 in a stamped hook justifies itself. A silent pass
# with no written reason is how IN-1 survived two releases: the reviewer
# found it by reading for unannotated exits, so the suite now reads for them
# forever. The annotation is `# fail-open-ok:` within the three lines above
# the exit.
# =============================================================================

# EVERY SESSION HOOK, BY GLOB, WITH A COUNT (F16 of the 2.8.0 leg, spec 0148).
# This loop named three hooks, `stop-hook.sh` was the stamped fourth, and a
# hardcoded list with no count reports nothing about the file it forgot. So it
# reads templates/hooks/*.sh and asserts the count equals the hooks the settings
# template wires, the shape the git-hooks loop below already uses.
#
# NO KNOWN SITES. Spec 0148 pinned stop-hook.sh's two out-of-window annotations
# with a staleness assertion owed to that hook's next edit; spec 0150 (DE11's fix,
# 0148's E-2) moved both inside the window and retired the pins with it.
FOK_TOTAL=0
FOK_HOOK_N=0
for HF in "$HOOKS"/*.sh; do
  [[ -f "$HF" ]] || continue
  hook="$(basename "$HF" .sh)"
  FOK_HOOK_N=$((FOK_HOOK_N + 1))
  UNANNOTATED="$(awk '
    { lines[NR] = $0 }
    # A BARE `exit` exits with the status of the last command, which is 0 far
    # more often than not, so it is a silent pass wearing different clothes. The
    # audit matched the literal string `exit 0` and could not see it, which is
    # item 26 exactly (grep-enforced, not meaning-enforced) and was found live by
    # the third 1.0.8 leg rather than remembered off the backlog.
    #
    # `exit 1`, `exit 2` and `exit "$rc"` are deliberately NOT matched: the first
    # two are refusals and the third is a status this audit cannot evaluate, so
    # flagging it would be noise that trains people to ignore the check.
    #
    # The match reads the CODE, not a trailing comment: `refuse() { # ... exit 0`
    # in stop-hook.sh matched on its comment text (found by F16 of the leg), a false
    # positive. A ` # ` after code starts a comment; `${#x}` has no space before.
    {
      code = $0
      sub(/[[:space:]]#[[:space:]].*$/, "", code)
    }
    (code ~ /(^|[;[:space:](])exit[[:space:]]*(0[[:space:]]*)?(;|\)|$)/) && $0 !~ /^[[:space:]]*#/ {
      ok = 0
      for (i = NR - 3; i < NR; i++) if (lines[i] ~ /fail-open-ok/) ok = 1
      if (!ok) print NR": "$0
    }' "$HF")"
  ANNOTATED_N="$(grep -c 'fail-open-ok' "$HF")"
  FOK_TOTAL=$((FOK_TOTAL + ANNOTATED_N))
  if [[ -z "$UNANNOTATED" ]]; then
    ok "fail-open audit: every exit 0 in $hook.sh is annotated ($ANNOTATED_N justifications)"
  else
    bad "fail-open audit: every exit 0 in $hook.sh is annotated" \
        "unannotated silent passes: $UNANNOTATED"
  fi
done
# The audit greps for `exit 0`, so a hook that simply FALLS OFF THE END has no
# literal exit to annotate and passes the scan reporting nothing (1.0.4: found
# by review, latent rather than live, since all four hooks end explicitly
# today). A hook that ends by falling through exits with whatever its last
# command returned, which is a silent pass nobody wrote down. Require the last
# effective line of every hook to be an explicit exit.
FOK_WIRED_N="$(grep -oE '/\.claude/hooks/[A-Za-z0-9_-]+\.sh' "$ROOT/templates/claude/settings.json.tmpl" | sort -u | grep -c .)"
if [[ "$FOK_HOOK_N" -ge 4 && "$FOK_HOOK_N" -eq "$FOK_WIRED_N" ]]; then
  ok "fail-open audit: all $FOK_HOOK_N session hooks were read, the $FOK_WIRED_N the settings template wires"
else
  bad "fail-open audit: every session hook the settings template wires was read" \
      "read $FOK_HOOK_N files under templates/hooks/, the template wires $FOK_WIRED_N; a hook outside this audit is a silent pass nobody reads"
fi
for HF in "$HOOKS"/*.sh; do
  [[ -f "$HF" ]] || continue
  hook="$(basename "$HF" .sh)"
  LAST="$(grep -vE '^[[:space:]]*(#|$)' "$HF" | tail -n1)"
  case "$LAST" in
    exit\ [0-9]*) ok "fail-open audit: $hook.sh ends with an explicit exit" ;;
    *) bad "fail-open audit: $hook.sh ends with an explicit exit" \
           "ends with '$LAST', so it falls through with the previous command's status: a silent pass with no annotation to audit" ;;
  esac
done

# The same discipline, extended to scripts/ (1.0.5). The 1.0.3 wiring bug was
# NOT in a hook, so the audit above could never have seen it: a `|| true`
# swallowed grep's non-zero exit, the captured value made a numeric comparison
# a silent syntax error, and the check passed on exactly the input it existed
# to catch. `|| true` is the idiom that discards an error, so in scripts that
# CHECK things it is the place a predicate goes unevaluated. Each site must
# say why discarding the error is correct there.
SCRIPT_FOK=0
for s in "$SCRIPTS"/*.sh; do
  [[ -f "$s" ]] || continue
  sname="$(basename "$s")"
  UNJUSTIFIED="$(awk '
    { lines[NR] = $0 }
    /\|\| (true|:)([^A-Za-z0-9_]|$)/ && $0 !~ /^[[:space:]]*#/ {
      ok = 0
      for (i = NR - 3; i <= NR; i++) if (lines[i] ~ /fail-open-ok/) ok = 1
      if (!ok) print NR": "$0
    }' "$s")"
  if [[ -z "$UNJUSTIFIED" ]]; then
    ok "fail-open audit (scripts): every error-discarding site in $sname is justified"
  else
    bad "fail-open audit (scripts): every error-discarding site in $sname is justified" \
        "unjustified '|| true':$(printf '\n       %s' "$UNJUSTIFIED")"
  fi
  SCRIPT_FOK=$((SCRIPT_FOK + 1))
done
if [[ "$SCRIPT_FOK" -ge 3 ]]; then
  ok "fail-open audit (scripts): $SCRIPT_FOK scripts were scanned"
else
  bad "fail-open audit (scripts): the scan found scripts to read" \
      "only $SCRIPT_FOK scripts scanned; scripts/ should hold several"
fi

# THE SAME DISCIPLINE, EXTENDED TO THE GIT HOOKS (v1.7 dogfood gate, F26).
#
# This is the structural finding of that gate, and it is worth stating plainly:
# the audit above reads the session hooks and scripts/*.sh, and it had
# NEVER read templates/git-hooks/. v1.7 moved the enforcement guarantee into that
# directory and the tool whose entire job is finding silent passes was not
# looking at it. Eleven unannotated exit sites lived there, one of which was the
# BLOCKER: pre-merge-commit's `exit 0` for "not on the trunk", taken without ever
# evaluating its predicate because slh_trunk returned an unreduced ref path.
#
# A gate is only as good as the set of files its auditor knows about, and that
# set is a list somebody has to remember to extend. This is that extension, and
# the count assertion below is what makes forgetting it visible.
# THE CODE, NOT THE COMMENT (spec 0220, fix round 18, the twelfth leg's F5): the exit arm matched the
# whole line, so `exit 0   # not a framework instance` ended in a comment, not at the line's end, and
# passed unread; pre-commit and pre-merge-commit each carried one. The line is read with its trailing
# comment taken off, as the session-hook arm above reads it.
gh_unann() { # gh_unann <file> -> each unannotated silent-pass site, "line: text"
  awk '
    { lines[NR] = $0; code = $0; sub(/[[:space:]]#[[:space:]].*$/, "", code) }
    (code ~ /(^|[;[:space:](])exit[[:space:]]*(0[[:space:]]*)?(;|\)|$)/) && $0 !~ /^[[:space:]]*#/ {
      ok = 0
      for (i = NR - 3; i < NR; i++) if (lines[i] ~ /fail-open-ok/) ok = 1
      if (!ok) print NR": "$0
    }
    /\|\| (true|:)([^A-Za-z0-9_]|$)/ && $0 !~ /^[[:space:]]*#/ {
      ok = 0
      for (i = NR - 3; i <= NR; i++) if (lines[i] ~ /fail-open-ok/) ok = 1
      if (!ok) print NR": "$0
    }' "$1"
}
GITHOOK_FOK=0
GITHOOK_ANN=0
for g in "$ROOT"/templates/git-hooks/*; do
  [[ -f "$g" ]] || continue
  gname="$(basename "$g")"
  GH_UNANN="$(gh_unann "$g")"
  GH_ANN_N="$(grep -c 'fail-open-ok' "$g" || true)"
  GITHOOK_ANN=$((GITHOOK_ANN + GH_ANN_N))
  if [[ -z "$GH_UNANN" ]]; then
    ok "fail-open audit (git hooks): every silent-pass site in $gname is annotated"
  else
    bad "fail-open audit (git hooks): every silent-pass site in $gname is annotated" \
        "unannotated silent passes:$(printf '\n       %s' "$GH_UNANN")"
  fi
  GITHOOK_FOK=$((GITHOOK_FOK + 1))
done
# The scan must have found the directory at all. A loop over a path that does not
# match reports nothing and reads as clean, which is the defect class this whole
# block exists for.
if [[ "$GITHOOK_FOK" -ge 4 ]]; then
  ok "fail-open audit (git hooks): $GITHOOK_FOK git-hook files were scanned"
else
  bad "fail-open audit (git hooks): the scan found the git hooks to read" \
      "only $GITHOOK_FOK scanned; templates/git-hooks/ ships pre-commit, pre-merge-commit, pre-push and the library"
fi
# The mutation case (spec 0220, fix round 18, the twelfth leg's F5): an `exit 0` planted as the first act
# of a copy of pre-push, once with a trailing comment and once bare; the audit names both.
GH_MUT="$WORK/fail-open-mutation"; mkdir -p "$GH_MUT"; GH_MUT_BAD=""
# Two more plants (spec 0228, E1): an exit 0 that closes a subshell, and an error discarded by `|| :`.
for GH_MUT_LINE in 'exit 0 # gone' 'exit 0' '( exit 0)' 'git status >/dev/null 2>&1 || :'; do
  awk -v l="$GH_MUT_LINE" '/^PUSH_LINES="\$\(cat\)"$/ && !d { print l; d = 1 } { print }' "$ROOT/templates/git-hooks/pre-push" > "$GH_MUT/pre-push"
  grep -qxF -- "$GH_MUT_LINE" "$GH_MUT/pre-push" || GH_MUT_BAD="$GH_MUT_BAD [$GH_MUT_LINE]:not-planted"
  gh_unann "$GH_MUT/pre-push" | grep -qF ": $GH_MUT_LINE" || GH_MUT_BAD="$GH_MUT_BAD [$GH_MUT_LINE]:not-named"
done
if [[ -z "$GH_MUT_BAD" ]]; then
  ok "fail-open audit (git hooks): an exit 0 planted in pre-push is named, with a trailing comment and without, closing a subshell, and an error discarded by || :"
else
  bad "fail-open audit (git hooks): an exit 0 planted in pre-push is named, with a trailing comment and without" "$GH_MUT_BAD"
fi

# The audit must have exercised something: four hooks with zero annotations
# between them means the scan broke, not that the hooks are clean.
if [[ "$FOK_TOTAL" -ge 10 ]]; then
  ok "fail-open audit: the scan exercised $FOK_TOTAL annotations across the audited hooks"
else
  bad "fail-open audit: the scan exercised the hooks" \
      "only $FOK_TOTAL fail-open-ok annotations found; the audit covered almost nothing"
fi

# =============================================================================
# Reference integrity (parked by the artifact-fidelity chore, riding 1.0.3):
# every ${CLAUDE_PLUGIN_ROOT} path named in shipped skills and templates
# resolves in this tree. The publish script runs the same sweep over the
# staged export (gate 5f); this is the suite-side half, so a stale reference
# fails CI on the push that creates it instead of at the next publish.
# =============================================================================

REF_MISS=""
REF_N=0
REFS="$(grep -rohE '\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9._/-]+' "$ROOT/skills" "$ROOT/templates" 2>/dev/null | sort -u || true)"
while IFS= read -r ref; do
  [[ -n "$ref" ]] || continue
  p="${ref#\$\{CLAUDE_PLUGIN_ROOT\}/}"
  p="${p%.}"
  REF_N=$((REF_N + 1))
  [[ -e "$ROOT/$p" ]] || REF_MISS="$REF_MISS $p"
done <<EOF
$REFS
EOF
if [[ "$REF_N" -eq 0 ]]; then
  bad "reference integrity: plugin-root paths in skills/templates resolve" \
      "extracted zero references; the tree is known to carry them, so the sweep is broken"
elif [[ -z "$REF_MISS" ]]; then
  ok "reference integrity: all $REF_N plugin-root paths named in skills/templates resolve"
else
  bad "reference integrity: plugin-root paths in skills/templates resolve" \
      "stale references:$REF_MISS"
fi
fi; shard_region_end
# <<< SHARD-END trunk-rules-audits-03


# =============================================================================
# THE READER FAMILY (spec 0224, M1): one door for untrusted bytes. slh_git_z reads a list git
# writes NUL-delimited, one element per name whatever it carries; slh_read_fields reads values a
# producer writes NUL-terminated; the library's reader block loads alone under SLH_READERS_ONLY
# set to the sourcing shell's own pid, which is how the delivery library gives stamp, unstamp and
# refresh the same readers without the library's settings. PLATFORM-BOUND: a name carrying a
# newline, a tab or a backslash is refused by Git for Windows in the index ("Invalid path"), and a
# double quote is no Windows file name (the guest wrote q"uote.txt as quote.txt, run 42783155735),
# so those four are SKIPPED BY NAME under OSTYPE msys or cygwin; the space and non-ASCII names run
# everywhere. The jq case is E2's measurement: each jq the suite runs under writes NUL.
# =============================================================================
# >>> SHARD-BEGIN reader-family-0224 smoke=path cost=1
if shard_region reader-family-0224; then
RF_LIB="$ROOT/templates/git-hooks/setlist-hook-lib.sh"
RF_R="$WORK/reader-family"; mkdir -p "$RF_R"; git -C "$RF_R" init -q
RF_NAMES=('sp ace.txt' $'caf\303\251.txt')
case "${OSTYPE:-}" in
  msys*|cygwin*) skip "reader family a2: SKIPPED BY NAME, a double quote is no Windows file name and Git for Windows refuses a newline, a tab or a backslash in an index path (OSTYPE=${OSTYPE:-unset})" ;;
  *) RF_NAMES+=('q"uote.txt' $'new\nline.txt' $'t\tab.txt' 'back\slash.txt') ;;
esac
for rf_n in "${RF_NAMES[@]}"; do printf 'x' > "$RF_R/$rf_n"; done
git -C "$RF_R" add -A
rf_out="$(/bin/bash -c '. "$1" || exit 9; slh_git_z "$2" ls-files -z || exit 8; for x in "${SLH_Z[@]}"; do printf "%s\001" "$x"; done' _ "$RF_LIB" "$RF_R" 2>&1)"
rf_want="$(printf '%s\n' "${RF_NAMES[@]//$'\n'/<LF>}" | LC_ALL=C sort | tr '\n' '|')"
rf_got="$(printf '%s' "$rf_out" | awk 'BEGIN { RS = "\001" } { gsub(/\n/, "<LF>"); print }' | LC_ALL=C sort | tr '\n' '|')"
if [[ "$rf_got" == "$rf_want" ]]; then
  ok "reader family a: slh_git_z reads ${#RF_NAMES[@]} hostile names as ${#RF_NAMES[@]} elements, none split, quoted or recoded"
else
  bad "reader family a: slh_git_z reads ${#RF_NAMES[@]} hostile names as ${#RF_NAMES[@]} elements, none split, quoted or recoded" "want [$rf_want] got [$rf_got]"
fi
rf_out="$(/bin/bash -c '. "$1" || exit 9; git() { printf "a\0"; sh -c "kill -9 \$PPID"; }; slh_git_z "$2" ls-files -z; echo "rc=$? RC=$SLH_Z_RC"' _ "$RF_LIB" "$RF_R" 2>&1)"
if [[ "$rf_out" == "rc=2 RC=141" ]]; then
  ok "reader family b: a list cut short (its writer killed before git's status) returns 2, never a short answer"
else
  bad "reader family b: a list cut short (its writer killed before git's status) returns 2, never a short answer" "got [$rf_out]"
fi
rf_out="$(/bin/bash -c '. "$1" || exit 9; slh_git_z "$2" ls-tree -z --name-only no-such-rev; echo "rc=$? RC=$SLH_Z_RC"' _ "$RF_LIB" "$RF_R" 2>&1)"
if [[ "$rf_out" == "rc=2 RC=128" ]]; then
  ok "reader family c: a git read that fails returns 2 with git's status, never an empty list"
else
  bad "reader family c: a git read that fails returns 2 with git's status, never an empty list" "got [$rf_out]"
fi
git -C "$RF_R" config setlist-test.v $'one\ntwo'
rf_out="$(/bin/bash -c '. "$1" || exit 9; slh_git_z "$2" config -z --get setlist-test.v || exit 7; printf "[%s]" "${SLH_Z[0]}" | tr "\n" "^"; slh_git_z "$2" config -z --get setlist-test.none; echo " unset=$SLH_Z_RC"' _ "$RF_LIB" "$RF_R" 2>&1)"
if [[ "$rf_out" == "[one^two] unset=1" ]]; then
  ok "reader family d: a config value carrying a newline is read whole through git config -z, and an unset key reads as status 1"
else
  bad "reader family d: a config value carrying a newline is read whole through git config -z, and an unset key reads as status 1" "got [$rf_out]"
fi
rf_out="$(/bin/bash -c '. "$1" || exit 9; jq -nj "[\"a\nb\", \"c\td\"] | .[] | ., \"\u0000\"" | { slh_read_fields x y || exit 6; printf "[%s][%s]" "$x" "$y" | tr "\n\t" "^~"; slh_read_fields z || echo " end"; }' _ "$RF_LIB" 2>&1)"
if [[ "$rf_out" == "[a^b][c~d] end" ]]; then
  ok "reader family e: jq -j writes NUL after each value (E2), and slh_read_fields reads each whole, then reports the end"
else
  bad "reader family e: jq -j writes NUL after each value (E2), and slh_read_fields reads each whole, then reports the end" "got [$rf_out] from $(jq --version 2>&1)"
fi
rf_out="$(env -u LC_ALL -u GIT_NO_REPLACE_OBJECTS -u GIT_GRAFT_FILE /bin/bash -c 'SLH_READERS_ONLY=$$; . "$1" || exit 9; printf "%s|%s|%s|%s|%s|%s" "${LC_ALL-unset}" "${GIT_NO_REPLACE_OBJECTS-unset}" "${GIT_GRAFT_FILE-unset}" "$(type -t slh_git_z)" "$(type -t slh_refuse)" "${SLH_READERS_ONLY-unset}"' _ "$RF_LIB" 2>&1)"
if [[ "$rf_out" == "unset|unset|unset|function||unset" ]]; then
  ok "reader family f: sourced readers-only, the library sets none of LC_ALL, GIT_NO_REPLACE_OBJECTS and GIT_GRAFT_FILE and stops after the readers"
else
  bad "reader family f: sourced readers-only, the library sets none of LC_ALL, GIT_NO_REPLACE_OBJECTS and GIT_GRAFT_FILE and stops after the readers" "got [$rf_out]"
fi
rf_out="$(SLH_READERS_ONLY=1 env -u LC_ALL /bin/bash -c '. "$1" || exit 9; printf "%s|%s" "${LC_ALL-unset}" "$(type -t slh_refuse)"' _ "$RF_LIB" 2>&1)"
if [[ "$rf_out" == "C|function" ]]; then
  ok "reader family g: SLH_READERS_ONLY inherited from the environment never cuts a hook's library short (only the sourcing shell's own pid counts)"
else
  bad "reader family g: SLH_READERS_ONLY inherited from the environment never cuts a hook's library short (only the sourcing shell's own pid counts)" "got [$rf_out]"
fi
rf_out="$(env -u LC_ALL /bin/bash -c 'set -euo pipefail; GITHOOKS_SRC="$1/templates/git-hooks"; source "$1/scripts/setlist-delivery-lib.sh"; printf "%s|%s|%s" "$(type -t slh_git_z)" "$(type -t slh_read_fields)" "${LC_ALL-unset}"' _ "$ROOT" 2>&1)"
if [[ "$rf_out" == "function|function|unset" ]]; then
  ok "reader family h: the delivery library gives stamp, unstamp and refresh the reader family and leaves their locale alone"
else
  bad "reader family h: the delivery library gives stamp, unstamp and refresh the reader family and leaves their locale alone" "got [$rf_out]"
fi
fi; shard_region_end
# <<< SHARD-END reader-family-0224

# =============================================================================
# THE LIBRARY'S READER SITES THROUGH THE FAMILY (spec 0224, M1), the sites whose old read a
# case can see. slh_spec_path_for listed specs/<num>-*.md with ls-files WITHOUT -z, so a spec
# file whose name git quotes came back with its quotes and named no file; the CODEOWNERS lookup
# passed the file to awk with -v, which decodes backslash escapes, so the literal name
# src\057x.js was looked up as src/x.js and given that path's owners. Both red first on the
# 2.16.0 bytes (spec 0224's Progress). The CODEOWNERS case is a string, never a file, and runs
# everywhere; of the two spec files the non-ASCII one runs everywhere and the one carrying a double
# quote, which is no Windows file name, is SKIPPED BY NAME under OSTYPE msys or cygwin.
# =============================================================================
# >>> SHARD-BEGIN reader-sites-0224 cost=1
if shard_region reader-sites-0224; then
RS_LIB="$ROOT/templates/git-hooks/setlist-hook-lib.sh"
RS_R="$WORK/reader-sites"; mkdir -p "$RS_R/specs"; git -C "$RS_R" init -q
printf 'x' > "$RS_R/specs/0007-caf$(printf '\303\251').md"; RS_Q="specs/0008-q\"uote.md"
case "${OSTYPE:-}" in
  msys*|cygwin*) RS_Q="specs/0008-quote.md"; skip "reader sites a2: SKIPPED BY NAME, a double quote is no Windows file name (OSTYPE=${OSTYPE:-unset})" ;;
esac
printf 'x' > "$RS_R/$RS_Q"
git -C "$RS_R" add -A
rs_out="$(/bin/bash -c '. "$1" || exit 9; printf "[%s][%s]" "$(slh_spec_path_for "$2" 0007)" "$(slh_spec_path_for "$2" 0008)"' _ "$RS_LIB" "$RS_R" 2>&1)"
if [[ "$rs_out" == "[specs/0007-caf$(printf '\303\251').md][$RS_Q]" ]]; then
  ok "reader sites a: slh_spec_path_for returns a spec file whose name git quotes as the name it is"
else
  bad "reader sites a: slh_spec_path_for returns a spec file whose name git quotes as the name it is" "got $rs_out"
fi
rs_out="$(/bin/bash -c '. "$1" || exit 9; SLH_CODEOWNERS_STATE=ok; SLH_CODEOWNERS_TEXT=$'"'"'* @all\n/src/ @src'"'"'; printf "[%s][%s]" "$(slh_codeowners_owners_of '"'"'src\057x.js'"'"')" "$(slh_codeowners_owners_of src/x.js)"' _ "$RS_LIB" 2>&1)"
if [[ "$rs_out" == "[@all][@src]" ]]; then
  ok "reader sites b: a CODEOWNERS lookup reads the file name as written (the literal src\\057x.js is not src/x.js), and src/x.js keeps its owners"
else
  bad "reader sites b: a CODEOWNERS lookup reads the file name as written (the literal src\\057x.js is not src/x.js), and src/x.js keeps its owners" "got $rs_out"
fi
fi; shard_region_end
# <<< SHARD-END reader-sites-0224

# =============================================================================
# THE READER LINT (spec 0224, M1). Every shipped shell file (scripts/*.sh, templates/hooks/*.sh,
# templates/git-hooks/*) is scanned, the reader family's own block skipped, for four kinds of site:
# a git name list read without -z (ls-files, ls-tree, --name-only, --name-status), an awk -v whose
# value carries a $ (awk decodes its escapes), a read or mapfile without -d '', and a tr that recodes
# NUL. Each site is counted by file, function and kind against the allow-list below, whose every
# entry carries its reason; an unlisted site, a count the list does not allow, and a stale entry all
# refuse, so a site that moves takes its entry with it. WHAT IT CANNOT SEE (D2): it is a fixed-string
# scan of logical lines (a backslash continuation, a string or a $( ) spanning lines joined, a
# comment and quoted text blanked), not a shell parser; a reader spelled through a variable or eval
# is not a site to it, and a logical line over 1000 lines is refused as unparsed rather than read (400 until the list
# of known hook blobs in the delivery library, one string, reached 400 lines in 2.21.0).
# The plants are the red cases: each is a reader the lint must refuse, in a scratch copy of the tree.
# =============================================================================
# >>> SHARD-BEGIN reader-lint-0224 cost=1
if shard_region reader-lint-0224; then
RL_AWK="$WORK/reader-lint.awk"
cat > "$RL_AWK" <<'RLAWKEOF'
# reader-scan.awk: FILE|FUNCTION|KIND|LINE for each reader site outside the reader family
function codeview(s,   out, i, n, c, d, m) {
  n = length(s); out = ""; d = 1; m[1] = "c"; sq = 0
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (m[d] == "c") {
      if (c == "\\") { out = out substr(s, i, 2); i++; continue }
      if (c == "'") { out = out "'"; while (i < n && substr(s, i + 1, 1) != "'") { i++; out = out " " }; if (i < n) { i++; out = out "'" } else sq = 1; continue }
      if (c == "\"") { d++; m[d] = "d"; out = out c; continue }
      if (c == "#" && (i == 1 || substr(s, i - 1, 1) ~ /[[:space:];]/)) { while (i < n && substr(s, i + 1, 1) != "\n") i++; continue }
      if (c == "(") { d++; m[d] = "c"; out = out c; continue }
      if (c == ")") { if (d > 1) d--; out = out c; continue }
      out = out c
    } else {
      if (c == "\\") { out = out "  "; i++; continue }
      if (c == "\"") { d--; out = out c; continue }
      if (c == "$" && substr(s, i + 1, 1) == "(") { d++; m[d] = "c"; out = out "$("; i++; continue }
      out = out " "
    }
  }
  cvopen = (d > 1 || sq)
  return out
}
function flush(   cv, nseg, seg, i, raw) {
  if (buf == "") return
  raw = buf; cv = codeview(buf)
  nseg = split(cv, seg, /[|;&\n]|\$\(|<\(/)
  for (i = 1; i <= nseg; i++) {
    if (seg[i] ~ /(^|[^A-Za-z0-9_-])(ls-files|ls-tree|--name-only|--name-status)([^A-Za-z0-9_-]|$)/ && seg[i] !~ /(^|[[:space:]])-[A-Za-y]*z([[:space:]]|$)/) emit("name-no-z")
    if (seg[i] ~ /(^|[[:space:]({])(IFS=[^[:space:]]*[[:space:]]+)?(read|mapfile|readarray)([[:space:]]|$)/ && seg[i] !~ /-[A-Za-z]*d[[:space:]]*(''|"")/) emit("read-no-d")
  }
  if (cv ~ /(^|[^A-Za-z0-9_])awk[[:space:]]/ && raw ~ /-v[[:space:]]+[A-Za-z_][A-Za-z0-9_]*=("[^"]*)?\$/) emit("awk-v-text")
  if (raw ~ /(^|[^A-Za-z0-9_])tr[[:space:]]+'[^']*\\(0|000)([^-0-9]|')/) emit("tr-nul")
  buf = ""
}
function emit(k) { printf "%s|%s|%s|%d\n", bfile, bfn, k, start }
FNR == 1 { flush(); fn = "(top)"; fam = 0; buf = ""; hd = "" }
{
  line = $0
  if (hd != "") { if (line == hd) hd = ""; next }
  if (FILENAME ~ /setlist-hook-lib\.sh$/) {
    if (line ~ /^# THE READER FAMILY \(spec 0224/) fam = 1
    if (fam && line ~ /^\[ "\$\{SLH_READERS_ONLY:-\}" != "\$\$" \]/) { fam = 0; next }
    if (fam) next
  }
  if (buf == "") {
    if (line ~ /^[[:space:]]*#/) next
    if (line ~ /^[[:space:]]*(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)[[:space:]]*\{/ && line !~ /\}[[:space:]]*(#.*)?$/) { f = line; sub(/^[[:space:]]*(function[[:space:]]+)?/, "", f); sub(/[[:space:]]*\(.*/, "", f); fn = f }
    else if (line ~ /^\}/) fn = "(top)"
    start = FNR; bfile = FILENAME; bfn = fn; nphys = 0
  }
  nphys++
  if (line ~ /<<-?[[:space:]]*'?[A-Za-z_][A-Za-z0-9_]*'?[[:space:]]*$/ && line !~ /<<</) { t = line; sub(/.*<<-?[[:space:]]*'?/, "", t); sub(/'?[[:space:]]*$/, "", t); hd = t }
  if (line ~ /\\$/ && hd == "") { buf = buf substr(line, 1, length(line) - 1) " "; next }
  buf = buf line
  codeview(buf)
  if (cvopen && nphys < 1000) { buf = buf "\n"; next }
  if (cvopen) emit("unparsed")
  flush()
}
END { flush() }
RLAWKEOF
RL_ALLOW="$WORK/reader-lint-allow.txt"
cat > "$RL_ALLOW" <<'RLALLOWEOF'
scripts/board.sh|(top)|awk-v-text|4|outside M1's named files, placed for 0228 by name (E3)
scripts/board.sh|(top)|read-no-d|7|outside M1's named files, placed for 0228 by name (E3); the three spec lists read NUL-separated since 0228 (D4)
scripts/board.sh|read_header|awk-v-text|1|outside M1's named files, placed for 0228 by name (E3)
scripts/forge-check.sh|(top)|awk-v-text|1|outside M1's named files, placed for 0228 by name (E3)
scripts/forge-check.sh|(top)|name-no-z|1|outside M1's named files, placed for 0228 by name (E3); the enforcement-path list read NUL-separated since 0228 (D3)
scripts/forge-check.sh|(top)|read-no-d|1|outside M1's named files, placed for 0228 by name (E3)
scripts/forge-check.sh|fc_private_copy|awk-v-text|1|outside M1's named files, placed for 0228 by name (E3)
scripts/part.sh|run_awk|awk-v-text|1|outside M1's named files, placed for 0228 by name (E3)
scripts/spec-hash.sh|(top)|awk-v-text|1|outside M1's named files, placed for 0228 by name (E3)
scripts/spec-hash.sh|(top)|name-no-z|1|outside M1's named files, placed for 0228 by name (E3)
scripts/spec-hash.sh|cut_range|awk-v-text|1|the flag q is the caller's own 0 or 1, never repository text (spec 0259, 0257-L1-F5)
templates/hooks/regrounding-hook.sh|armed_from|read-no-d|1|for-each-ref refnames, git's own format: a refname carries no newline, so a line reader reads each whole (spec 0228, D2)
templates/hooks/scope-hook.sh|(top)|read-no-d|2|outside M1's named files, placed for 0228 by name (E3)
scripts/refresh-instance.sh|(top)|awk-v-text|1|the plugin's own text: the edition's version and Part 2's binding table, read from the plugin, never from the instance
scripts/refresh-instance.sh|(top)|read-no-d|13|verdict lines and report rows the refresh and the audit compute; the drift program's report rows, where a skill file whose name carries a tab shifts that one report line and refuses nothing; the event, key and if rule of a stamped hook entry, read from jq @tsv, which escapes a tab or a newline in a value; the paths the refresh delivered and the directories it made for them, which the record takes (the refresh's own fixed destinations, spec 0260), the same destinations asked before a write, and one comparison with the state word read (spec 0261); and the fixed list of paths this run wrote (spec 0266)
scripts/refresh-instance.sh|obs_refusals|read-no-d|1|the audit's own VIOLATION lines, bounded by the audit's printer
scripts/refresh-instance.sh|ours_spellings|read-no-d|1|JSON lines from jq -c, one value per line by JSON's own escaping
scripts/refresh-instance.sh|outside_line|read-no-d|1|a work-tree directory listing printed in a report line through a control-byte strip; a name carrying a newline prints as two and decides nothing (E10)
scripts/refresh-instance.sh|verdict_delta|read-no-d|3|the delta's own rows: a verdict line, and comm output of rows built from the audits' report lines
scripts/stamp.sh|(top)|read-no-d|3|the stamp's own plan directories and its validated roles; the plan's destinations folded to one case, and their directories sorted, both the stamp's own fixed names
scripts/stamp.sh|answered|read-no-d|1|the answers file, one key=value a line by its own format, written by the interview (spec 0263)
scripts/stamp.sh|role_unclean|read-no-d|1|a role split on / by design, to refuse its unclean segments
scripts/refresh-instance.sh|record_gone|name-no-z|1|whether git lists one literal path, the stamp record: an answer or none, and the name printed is the literal (spec 0261)
scripts/refresh-instance.sh|rf_strays|read-no-d|1|the rows setlist_strays composes: a fixed directory and a name of fixed letters, digits and one prefix (spec 0261)
scripts/setlist-delivery-lib.sh|setlist_blobs_read|read-no-d|1|blob ids, one per file asked and in that order: each line is held to hex and the count to the files, no name is printed or read (spec 0266)
scripts/setlist-delivery-lib.sh|setlist_head_line|name-no-z|1|the tree line of one literal path, for the function that reads its mode, type and blob (spec 0266, moved from the caller)
scripts/setlist-delivery-lib.sh|setlist_heads_read|name-no-z|1|the same lines for a fixed list of literal paths: a line is taken by its whole name, and a name git quotes matches none (spec 0266)
scripts/setlist-delivery-lib.sh|setlist_released_converted|name-no-z|1|the index line of one literal path, compared whole with the path and its blob: a name git quotes never matches, so nothing is taken by it (spec 0260, moved to the library by 0261)
scripts/setlist-delivery-lib.sh|setlist_released_converted|read-no-d|1|the word read is the state of the list of released bytes, compared, not a reader (spec 0260, moved to the library by 0261)
scripts/setlist-delivery-lib.sh|setlist_released_first|read-no-d|1|the word read is the state of the list of released bytes, compared, not a reader (spec 0260, moved to the library by 0261)
scripts/setlist-delivery-lib.sh|setlist_strays|read-no-d|1|the same word read, compared (spec 0261)
scripts/unstamp.sh|(top)|read-no-d|15|JSON lines (jq -c); the stamp's own path table, and its first column counted against it; plan rows whose values ctrl_in keeps free of control bytes; paths path_unsafe refuses with a control byte or backslash; the record's dirs (jq -r): a newline reads as two, each through path_unsafe, removed only when empty and holding a stamp file; a terminal answer; the remove's own lists: the files it plans to remove and their parent directories (paths path_unsafe and ctrl_in passed), the settings rows of a linked worktree, and the directories it removes or found holding work after the apply (spec 0260)
scripts/unstamp.sh|print_lists|read-no-d|3|the word read is the state of the list of released bytes, compared, not a reader (spec 0260); and the result reads the plan list and its shown lines in step, both strings this script built, to name as removed only what is gone (spec 0266)
templates/git-hooks/pre-commit|(top)|read-no-d|2|staged names from slh_staged_files, which reads NUL-separated and refuses a name carrying a control character (SLH-PATH-CONTROL-CHAR); role paths
templates/git-hooks/pre-push|(top)|read-no-d|5|git's own ref lines on pre-push's stdin, read once into arrays (spec 0226), and the two lists of them the configuration guard composes: oids and refnames, free of whitespace by git check-ref-format; and the ls-remote lines and the claim heads built from them, split on a tab, a refname carrying no newline by the same rule (spec 0250)
templates/git-hooks/pre-push|pp_carries|name-no-z|1|whether a tree lists one literal path: an answer or none, the name never read (spec 0263)
templates/git-hooks/pre-push|pp_alias_of_trunk|read-no-d|1|the remote's symbolic refs, one alias and its target a line split on a tab, refnames that carry no newline by git check-ref-format (spec 0250)
scripts/trunk-audit.sh|(top)|read-no-d|5|role paths, glob-refused; the frame's verdict line; the commit list, oids from rev-list; the audit's own role table, rows built from the glob-refused roles, read once into arrays (spec 0233)
scripts/trunk-audit.sh|audit_changed|name-no-z|1|the words of the refusal, naming the command slh_changed runs NUL-separated; nothing is read here (spec 0263)
scripts/trunk-audit.sh|audit_diagram_nodes|read-no-d|1|the node parser's own rows, each from one line of a diagram, the label the last field
scripts/trunk-audit.sh|audit_diagram_tokens|read-no-d|1|the files a spec's diagram field names, parsed from that one line
scripts/trunk-audit.sh|audit_owns_overlap|read-no-d|5|oids; spec numbers matched by sed or read from the record; Owns: declarations, one per line by their grammar, and the arm's own rows of them
scripts/trunk-audit.sh|codeowners_arm|read-no-d|1|Owns: declarations, one per line by their grammar
scripts/trunk-audit.sh|mrg_page_reads|read-no-d|2|CHORE ids matched by grep -o
scripts/trunk-audit.sh|mrg_record_from_commit|read-no-d|1|spec numbers jq reads from the record
scripts/trunk-audit.sh|mrg_record_reads|read-no-d|2|chore ids jq reads from the record
templates/git-hooks/setlist-hook-lib.sh|slh_attest_walk|read-no-d|2|oids from rev-list; role paths
templates/git-hooks/setlist-hook-lib.sh|slh_baseline_frame|read-no-d|1|oids from rev-list --first-parent
templates/git-hooks/setlist-hook-lib.sh|slh_chores_completed|read-no-d|1|CHORE ids matched by grep -o
templates/git-hooks/setlist-hook-lib.sh|slh_claim_number|read-no-d|1|the claim composition's own rows, every name in them recoded by slh_claim_specs so none carries a tab or a newline
templates/git-hooks/setlist-hook-lib.sh|slh_diagram_check_field|read-no-d|1|the files a spec's diagram field names, parsed from that one line
templates/git-hooks/setlist-hook-lib.sh|slh_diagram_check_nodes|read-no-d|1|the node parser's own rows, each from one line of a diagram, the label the last field
templates/git-hooks/setlist-hook-lib.sh|slh_diagram_touched|read-no-d|1|the changed names its callers hand it, one a line: a name carrying a control character is refused or recoded before it (spec 0263)
templates/git-hooks/setlist-hook-lib.sh|slh_diagram_outside|read-no-d|1|a drawn label, one line of a diagram, split on / by design
templates/git-hooks/setlist-hook-lib.sh|slh_lifecycle_added|read-no-d|1|lines compared line by line by design: the lifecycle words against a diff's added lines
templates/git-hooks/setlist-hook-lib.sh|slh_path_excluded|read-no-d|1|the exclusion globs, each refused by the reader's charset check before it lands here
templates/git-hooks/setlist-hook-lib.sh|slh_rows_newly_closed|read-no-d|1|spec numbers matched to ^[0-9]+[a-z]*$
templates/git-hooks/setlist-hook-lib.sh|slh_scan_exclusions_load|read-no-d|1|a jq list printed one entry per line with a > prefix, a line without it refused
templates/git-hooks/setlist-hook-lib.sh|slh_scan_scoped_added|read-no-d|1|the paths of a unified diff's headers, which git quotes; a quoted path is marked unreadable and scanned, never skipped
templates/git-hooks/setlist-hook-lib.sh|slh_scan_walk|read-no-d|1|oids from rev-list
templates/git-hooks/setlist-hook-lib.sh|slh_verify_close|read-no-d|4|role paths; staged names from slh_staged_files, a name carrying a control character refused upstream; the declared Owns paths, one line of the spec each, so none carries a newline (spec 0250)
RLALLOWEOF
rl_check() { # rl_check <tree>: one line per site the allow-list does not cover, per count it does not allow, per stale entry
  ( cd "$1" && awk -f "$RL_AWK" scripts/*.sh templates/hooks/*.sh templates/git-hooks/* ) > "$WORK/reader-lint.sites" || { echo "scan failed"; return 0; }
  awk -F'|' 'NR == FNR { want[$1 "|" $2 "|" $3] = $4; next } { k = $1 "|" $2 "|" $3; have[k]++; at[k] = at[k] " :" $4 }
    END { for (k in have) if (!(k in want)) print "unlisted " k at[k]; else if (have[k] != want[k]) print "count " k " carries " have[k] " where the list allows " want[k] at[k]
          for (k in want) if (!(k in have)) print "stale " k " (listed " want[k] ", none in the tree)" }' "$RL_ALLOW" "$WORK/reader-lint.sites" | LC_ALL=C sort
}
RL_FILES="$(cd "$ROOT" && printf '%s\n' scripts/*.sh templates/hooks/*.sh templates/git-hooks/* | wc -l | tr -d ' ')"
RL_N="$(wc -l < "$RL_ALLOW" | tr -d ' ')"; RL_SUM="$(awk -F'|' '{ s += $4 } END { print s + 0 }' "$RL_ALLOW")"
RL_OUT="$(rl_check "$ROOT")"
if [[ -z "$RL_OUT" ]]; then
  ok "reader lint a: every reader of repository output in the $RL_FILES shipped shell files reads through the family or is on the allow-list ($RL_N entries, $RL_SUM sites)"
else
  bad "reader lint a: every reader of repository output in the $RL_FILES shipped shell files reads through the family or is on the allow-list" "$(printf '%s' "$RL_OUT" | head -n 5 | tr '\n' ' ' | cut -c1-300)"
fi
RL_NOREASON="$(awk -F'|' 'NF < 5 || $5 == "" { print NR }' "$RL_ALLOW" | tr '\n' ' ')"
if [[ -z "$RL_NOREASON" ]]; then ok "reader lint b: every allow-list entry carries its reason"
else bad "reader lint b: every allow-list entry carries its reason" "entries without one: $RL_NOREASON"; fi
RL_P="$WORK/reader-lint-plant"
rl_plant() { # rl_plant <file> <text>: a fresh copy of the shipped shell files with <text> appended to <file>
  rm -rf "$RL_P"; mkdir -p "$RL_P/templates"
  cp -R "$ROOT/scripts" "$RL_P/" && cp -R "$ROOT/templates/hooks" "$ROOT/templates/git-hooks" "$RL_P/templates/" && printf '\n%s\n' "$2" >> "$RL_P/$1"
}
rl_plant scripts/stamp.sh $'rl_planted() {\n  git -C "$1" ls-files\n}'
RL_OUT="$(rl_check "$RL_P")"
if [[ "$RL_OUT" == *"unlisted scripts/stamp.sh|rl_planted|name-no-z"* ]]; then ok "reader lint c: a planted git ls-files without -z is refused by file, function and kind"
else bad "reader lint c: a planted git ls-files without -z is refused by file, function and kind" "got [$(printf '%s' "$RL_OUT" | tr '\n' ' ' | cut -c1-240)]"; fi
rl_plant scripts/unstamp.sh $'rl_planted() {\n  printf x | awk -v n="$1" \'{ print n }\'\n}'
RL_OUT="$(rl_check "$RL_P")"
if [[ "$RL_OUT" == *"unlisted scripts/unstamp.sh|rl_planted|awk-v-text"* ]]; then ok "reader lint d: a planted awk -v carrying a value is refused"
else bad "reader lint d: a planted awk -v carrying a value is refused" "got [$(printf '%s' "$RL_OUT" | tr '\n' ' ' | cut -c1-240)]"; fi
rl_plant scripts/refresh-instance.sh $'rl_planted() {\n  while IFS= read -r f; do :; done < <(git -C "$1" ls-tree -r --name-only HEAD)\n}'
RL_OUT="$(rl_check "$RL_P")"
if [[ "$RL_OUT" == *"unlisted scripts/refresh-instance.sh|rl_planted|name-no-z"* && "$RL_OUT" == *"unlisted scripts/refresh-instance.sh|rl_planted|read-no-d"* ]]; then
  ok "reader lint e: a planted line reader over ls-tree without -z is refused twice, the read and the list"
else bad "reader lint e: a planted line reader over ls-tree without -z is refused twice, the read and the list" "got [$(printf '%s' "$RL_OUT" | tr '\n' ' ' | cut -c1-240)]"; fi
rl_plant templates/git-hooks/pre-push 'while read -r _a _b; do :; done'
RL_OUT="$(rl_check "$RL_P")"
if [[ "$RL_OUT" == *"count templates/git-hooks/pre-push|(top)|read-no-d carries 6 where the list allows 5"* ]]; then ok "reader lint f: one read more in an allowed place is refused by its count"
else bad "reader lint f: one read more in an allowed place is refused by its count" "got [$(printf '%s' "$RL_OUT" | tr '\n' ' ' | cut -c1-240)]"; fi
rl_plant scripts/stamp.sh $'rl_planted() {\n  slh_git_z "$1" ls-files -z || return 2\n  while IFS= read -r -d \'\' f; do :; done < <(printf "a\\0")\n}'
RL_OUT="$(rl_check "$RL_P")"
if [[ -z "$RL_OUT" ]]; then ok "reader lint g (control): a planted reader through the family, and a read with -d '', refuse nothing"
else bad "reader lint g (control): a planted reader through the family, and a read with -d '', refuse nothing" "got [$(printf '%s' "$RL_OUT" | tr '\n' ' ' | cut -c1-240)]"; fi
fi; shard_region_end
# <<< SHARD-END reader-lint-0224
