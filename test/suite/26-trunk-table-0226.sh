# Shard 26: the trunk table (spec 0226). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE TRUNK TABLE (spec 0226, M3). scripts/trunk-table.md is the one statement of what the push
# layer decides; this shard reads it. Two regions: the table's own check (every combination of each
# sub-table's domain in exactly one row, every row with a case, every code a row names known to the
# printer's table), and the generated cases, one per row, each driven by the row's id and asserting
# the row's decision and the row's id on the report line. Rows A8 (impossible) and the rows whose
# decision is inside the audit (F) are driven through the hook or the audit as the row says.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
T26_TABLE="$ROOT/scripts/trunk-table.md"
# The rows and codes whose commit has not landed yet (spec 0226 lands its row groups one commit each);
# each is a named SKIP until its commit empties it. Empty at the spec's close.
T26_PENDING=" "
# t26_cover <table-file> -> one line per sub-table: "<t> <rows> <combinations> <bad>", then a line per
# combination matching other than one row ("! <t> <combination> <n>"). Portable awk (no arrays of arrays).
T26_COVER_AWK='
function walk(t, k,   i, n, vals, j, r, ok, m, key) {
  if (k > nk[t]) {
    m = 0
    for (r = 1; r <= nr[t]; r++) {
      ok = 1
      for (i = 1; i <= nk[t]; i++) { key = kn[t, i]; if ((t, r, key) in pat && index("," pat[t, r, key] ",", "," cur[key] ",") == 0) { ok = 0; break } }
      if (ok) m++
    }
    combos[t]++
    if (m != 1) { bad[t]++; s = ""; for (i = 1; i <= nk[t]; i++) s = s " " kn[t, i] "=" cur[kn[t, i]]; print "! " t s " " m }
    return
  }
  n = split(kv[t, k], vals, ",")
  for (j = 1; j <= n; j++) { cur[kn[t, k]] = vals[j]; walk(t, k + 1) }
}
/^domain / { t = $2; tabs[++nt] = t; for (i = 3; i <= NF && $i != ";"; i++) { split($i, a, "="); nk[t]++; kn[t, nk[t]] = a[1]; kv[t, nk[t]] = a[2] } next }
/^\| [A-Z][0-9]+ \|/ { split($0, c, "|"); id = c[2]; gsub(/ /, "", id); t = substr(id, 1, 1); nr[t]++
  n = split(c[3], p, " "); for (i = 1; i <= n; i++) { split(p[i], a, "="); pat[t, nr[t], a[1]] = a[2] } }
END { for (x = 1; x <= nt; x++) { t = tabs[x]; walk(t, 1); print t, nr[t] + 0, combos[t] + 0, bad[t] + 0 } }'
t26_cover() { awk "$T26_COVER_AWK" "$1"; }
t26_rows() { awk '/^\| [A-Z][0-9]+ \|/ { split($0, c, "|"); id = c[2]; gsub(/ /, "", id); print id }' "$1"; }
t26_codes() { awk '/^\| [A-Z][0-9]+ \|/ { split($0, c, "|"); print c[5] }' "$1" | grep -oE 'SLH-[A-Z0-9]+(-[A-Z0-9]+)*' | sort -u; }

# >>> SHARD-BEGIN trunk-table-0226 tier=push cost=2
if shard_region trunk-table-0226; then

# a. Every combination of each sub-table's domain falls in exactly one row.
T26_COV="$(t26_cover "$T26_TABLE")"
T26_SUMMARY="$(printf '%s\n' "$T26_COV" | awk '!/^!/ { printf "%s%s %s/%s", (NR > 1 ? "; " : ""), $1, $3 - $4, $3 }')"
if [[ -n "$T26_COV" ]] && ! printf '%s\n' "$T26_COV" | grep -q '^!' && [[ "$(printf '%s\n' "$T26_COV" | grep -c '^[A-Z] ')" -eq 7 ]]; then
  ok "0226 table a: every combination of each of the seven domains falls in exactly one row ($T26_SUMMARY)"
else
  bad "0226 table a: every combination of each of the seven domains falls in exactly one row" "$(printf '%s\n' "$T26_COV" | head -12 | tr '\n' '|')"
fi

# b. The check refuses both ways: a row deleted leaves a gap, a row added overlaps.
T26_P="$WORK/t26-plant"; mkdir -p "$T26_P"
grep -v '^| A2 |' "$T26_TABLE" > "$T26_P/gap.md"
{ cat "$T26_TABLE"; printf '| F99 | frame=declared | planted | - | no |\n'; } > "$T26_P/overlap.md"
T26_GAP="$(t26_cover "$T26_P/gap.md" | grep -c '^! A ')"; T26_OVER="$(t26_cover "$T26_P/overlap.md" | grep -c '^! F ')"
if [[ "$T26_GAP" -eq 2 && "$T26_OVER" -eq 8 ]]; then
  ok "0226 table b: the check refuses a planted gap (A2 deleted: 2 combinations in no row) and a planted overlap (F99: 8 in two rows)"
else
  bad "0226 table b: the check refuses a planted gap and a planted overlap" "gap=$T26_GAP overlap=$T26_OVER"
fi

# c. Every code a row names is a code the shipped shell prints (or the printer's table lists).
T26_MISSING=""
for T26_CODE in $(t26_codes "$T26_TABLE"); do
  case "$T26_PENDING" in *" $T26_CODE "*) skip "0226 table c: $T26_CODE is named by a row whose commit has not landed"; continue ;; esac
  grep -rqF -- "$T26_CODE" "$ROOT/templates/git-hooks" "$ROOT/scripts/trunk-audit.sh" || T26_MISSING="$T26_MISSING $T26_CODE"
done
if [[ -z "$T26_MISSING" ]]; then
  ok "0226 table c: every code a row names is printed by the hooks or the audit ($(t26_codes "$T26_TABLE" | grep -c .) codes)"
else
  bad "0226 table c: every code a row names is printed by the hooks or the audit" "named by a row, printed nowhere:$T26_MISSING"
fi

# d. The shipped file carries the decisions only: no spec, leg, round or finding reference, no date.
if ! grep -nE '\b(spec [0-9]{4}|leg [0-9]+|round [0-9]+|F[0-9]+ of|20[0-9]{2}-[0-9]{2}-[0-9]{2}|MOVES)\b' "$T26_TABLE" >/dev/null; then
  ok "0226 table d: the table's file states decisions only (no spec, leg, round or date reference)"
else
  bad "0226 table d: the table's file states decisions only" "$(grep -nE '\b(spec [0-9]{4}|leg [0-9]+|round [0-9]+|F[0-9]+ of|20[0-9]{2}-[0-9]{2}-[0-9]{2}|MOVES)\b' "$T26_TABLE" | head -3)"
fi

fi; shard_region_end
# <<< SHARD-END trunk-table-0226

# --- The generated cases: one per row, the case's name read from the row ----------------------------
# A row's driver is t26_r_<id>; it builds what the row's condition names on a copy of one stamped
# instance (built once), pushes through the stamped hooks, and sets T26_OK (1 when the row's decision
# was taken) and T26_WHY. The report line must name the row: the "rows" line of pre-push for A to E,
# the audit's "since:" line for F. T26_DECISION_ONLY=1 reads the decision alone (the old bytes'
# reading, before the report line existed).
T26_SHAPED="const api_key = \"$(sx_join EXAMPLE_NOT_A_REAL _SEC RET_ 0123456789)\";"
T26_Z=0000000000000000000000000000000000000000
t26_c() { git -C "$1" add -A >/dev/null 2>&1; git -C "$1" -c core.hooksPath=/dev/null commit -q --allow-empty -m "$2" >/dev/null 2>&1; }
t26_sdd() { local d="$1"; shift; jq "$@" "$d/.claude/sdd.json" > "$d/.claude/sdd.new" && mv "$d/.claude/sdd.new" "$d/.claude/sdd.json"; }
t26_base() { # t26_base <dir>: a stamped instance on main, pushed to <dir>.git, the remote's HEAD main
  local d="$1"
  mkdir -p "$d"
  printf 'project_name=T26\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$d.answers"
  bash "$ROOT/scripts/stamp.sh" "$d.answers" "$d" > "$d.stamp.log" 2>&1 || return 1
  git -C "$d" init -q -b main 2>/dev/null || { git -C "$d" init -q && git -C "$d" checkout -q -b main; } || return 1
  git -C "$d" config user.email t26@x.test; git -C "$d" config user.name t26
  git -C "$d" config core.hooksPath .githooks; git -C "$d" config merge.ff false
  mkdir -p "$d/src" "$d/docs"; printf 'a\n' > "$d/docs/a.md"
  t26_c "$d" "chore: stamp" || return 1
  git init -q --bare "$d.git" && git --git-dir="$d.git" symbolic-ref HEAD refs/heads/main
  git -C "$d" remote add origin "$d.git"
  git -C "$d" -c core.hooksPath=/dev/null push -q origin main >/dev/null 2>&1 || return 1
  git -C "$d" fetch -q origin
}
T26_BASE="$WORK/t26-base"
t26_copy() { # t26_copy <name>: T26_D, a copy of the base and of its remote
  T26_D="$WORK/t26-$1"
  rm -rf "$T26_D" "$T26_D.git" "$T26_D-e.git" "$T26_D-other"
  cp -R "$T26_BASE" "$T26_D" && cp -R "$T26_BASE.git" "$T26_D.git" || return 1
  git -C "$T26_D" remote set-url origin "$T26_D.git"
}
t26_setpush() { git -C "$T26_D" -c core.hooksPath=/dev/null push -q "$@" >/dev/null 2>&1; } # a fixture's own push, no hook
t26_push() { # t26_push <git push args...>: T26_OUT and T26_RC, through the stamped hooks
  T26_OUT="$(cd "$T26_D" && env -u SETLIST_SKIP_HOOKS -u SETLIST_SKIP_TRUNK_AUDIT CLAUDE_PLUGIN_ROOT="$ROOT" git push "$@" 2>&1)"; T26_RC=$?
}
t26_hand() { # t26_hand <stdin-text> [args...]: pre-push called by hand
  local in="$1"; shift
  T26_OUT="$(cd "$T26_D" && printf '%s' "$in" | env -u SETLIST_SKIP_HOOKS CLAUDE_PLUGIN_ROOT="$ROOT" bash .githooks/pre-push "$@" 2>&1)"; T26_RC=$?
}
t26_has() { grep -qF -- "$1" <<< "$T26_OUT"; }
t26_why() { T26_WHY="rc=$T26_RC: $(printf '%s' "$T26_OUT" | grep -E 'SLH-|setlist|since|audited|rows' | head -6 | tr '\n' '|' | cut -c1-600)"; }
t26_direct() { mkdir -p "$T26_D/src"; printf 'direct\n' > "$T26_D/src/direct.js"; t26_c "$T26_D" "feat: straight onto the trunk"; }
t26_docs() { mkdir -p "$T26_D/docs"; printf '%s\n' "$2" > "$T26_D/docs/$1"; t26_c "$T26_D" "docs: $1"; }
t26_rowline() { # t26_rowline <id>: 0 when the report line names the row (the decision-only reading skips it)
  [[ "${T26_DECISION_ONLY:-0}" == 1 ]] && return 0
  case "$1" in
    F*) grep -E '^  since: ' <<< "$T26_OUT" | grep -qE "row $1([^0-9]|$)" ;;
    *) grep -E 'setlist pre-push: rows ' <<< "$T26_OUT" | grep -qE "(^|[ ;])$1([^0-9]|$)" ;;
  esac
}
t26_seen() { # t26_seen <id>: that row's own push, read again for a second row the same push decides; 1 when it did not hold
  [[ -f "$WORK/t26-seen/$1" ]] && T26_OUT="$(cat "$WORK/t26-seen/$1")"; }
t26_norow() { [[ "${T26_DECISION_ONLY:-0}" == 1 ]] || ! grep -q 'setlist pre-push: rows ' <<< "$T26_OUT"; }

t26_r_A1() { t26_copy a1 && t26_direct || return 1
  T26_OUT="$(cd "$T26_D" && SETLIST_SKIP_HOOKS=1 CLAUDE_PLUGIN_ROOT="$ROOT" git push -q origin main 2>&1)"; T26_RC=$?
  [[ "$T26_RC" -eq 0 ]] && t26_has 'skipped ENTIRELY' && t26_norow && T26_OK=1; }
t26_r_A2() { T26_D="$WORK/t26-a2"; rm -rf "$T26_D" "$T26_D.git"; mkdir -p "$T26_D"
  git -C "$T26_D" init -q -b main 2>/dev/null || git -C "$T26_D" init -q
  git -C "$T26_D" config user.email t26@x.test; git -C "$T26_D" config user.name t26
  cp -R "$T26_BASE/.githooks" "$T26_D/.githooks"; git -C "$T26_D" config core.hooksPath .githooks
  printf 'x\n' > "$T26_D/x.txt"; t26_c "$T26_D" "unrelated"; git init -q --bare "$T26_D.git"; git -C "$T26_D" remote add origin "$T26_D.git"
  t26_push -q origin HEAD:refs/heads/main
  [[ "$T26_RC" -eq 0 && -z "$T26_OUT" ]] && T26_OK=1; }
t26_r_A3() { t26_copy a3 || return 1; git -C "$T26_D" rm -q .claude/sdd.json; t26_c "$T26_D" "remove the configuration"
  t26_push -q origin main; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-CONFIG-REMOVED]' && t26_rowline A3 && T26_OK=1; }
t26_other_moves() { # t26_other_moves <ref>: another repository moves <ref> on the remote; this copy does not fetch it
  local o="$T26_D-other"; rm -rf "$o"; git init -q "$o"; git -C "$o" config user.email o@x.test; git -C "$o" config user.name o
  git -C "$o" fetch -q "$T26_D.git" main && git -C "$o" checkout -q -b w FETCH_HEAD && printf 'o\n' > "$o/docs/o.md" && t26_c "$o" "other" \
    && git -C "$o" -c core.hooksPath=/dev/null push -q "$T26_D.git" "w:refs/heads/$1" >/dev/null 2>&1; }
t26_r_A4() { t26_copy a4 && t26_other_moves main || return 1
  git -C "$T26_D" checkout -q -b evil; git -C "$T26_D" rm -q .claude/sdd.json; t26_c "$T26_D" "evil"
  t26_push -q --force origin evil:main; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-CONFIG-UNREAD]' && t26_rowline A4 && T26_OK=1; }
t26_r_A5() { t26_copy a5 && t26_other_moves b2 || return 1
  git -C "$T26_D" rm -q .claude/sdd.json; t26_c "$T26_D" "remove the configuration"
  t26_push -q --force origin main main:b2
  [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-CONFIG-REMOVED]' && t26_has '[SLH-CONFIG-UNREAD]' && t26_rowline A5 && T26_OK=1; }
t26_r_A6() { t26_copy a6 && t26_direct || return 1; t26_hand ''
  [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-DIRECT-COMMIT]' && t26_rowline A6 && T26_OK=1; }
t26_r_A7() { t26_copy a7 || return 1; git -C "$T26_D" checkout -q -b notes; t26_docs n.md notes
  t26_push -q origin notes; [[ "$T26_RC" -eq 0 ]] && t26_rowline A7 && T26_OK=1; }
t26_r_A8() { t26_copy a8 || return 1; git -C "$T26_D" checkout -q --orphan loose; git -C "$T26_D" rm -rq --cached . ; rm -f "$T26_D/.claude/sdd.json"
  t26_hand ''; [[ "$T26_RC" -eq 0 && -z "$T26_OUT" ]] && T26_OK=1; }
t26_r_A9() { t26_copy a9 || return 1; t26_docs n.md notes   # a line break in the local side: git writes one ref over two lines
  t26_push -q origin $':/docs: n.md\n:refs/heads/notes'; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-PUSH-LINE-UNREAD]' && t26_rowline A9 && T26_OK=1; }
t26_r_B1() { t26_copy b1 || return 1; t26_setpush origin main:refs/heads/gone
  t26_push -q origin :refs/heads/gone; [[ "$T26_RC" -eq 0 ]] && t26_rowline B1 && T26_OK=1; }
t26_r_B8() { t26_copy b8 || return 1   # a deletion through the remote's symbolic ref onto main deletes main itself
  git --git-dir="$T26_D.git" symbolic-ref refs/heads/master refs/heads/main
  t26_push -q origin :master; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-TRUNK-ALIAS-DELETE]' && t26_rowline B8 \
    && git --git-dir="$T26_D.git" rev-parse -q --verify refs/heads/main >/dev/null && T26_OK=1; }
t26_r_B3() { t26_copy b3 || return 1; git -C "$T26_D" tag t26blob "$(git -C "$T26_D" hash-object -w docs/a.md)"
  t26_push -q origin refs/tags/t26blob; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-TAG-UNSCANNABLE]' && t26_rowline B3 && T26_OK=1; }
t26_r_B4() { t26_copy b4 || return 1; t26_push -q origin main:refs/for/main
  [[ "$T26_RC" -eq 0 ]] && t26_has '[SLH-REF-NOT-AUDITED]' && t26_rowline B4 && T26_OK=1; }
# B5 is fed an id no object has. git sends ids it holds, so only a call by hand or a damaged store meets the row.
t26_r_B5() { t26_copy b5 || return 1; t26_hand "refs/heads/x 1234567890123456789012345678901234567890 refs/heads/x $T26_Z
" origin "$T26_D.git"; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-SCAN-UNRESOLVED-TIP]' && t26_rowline B5 && T26_OK=1; }
t26_r_B7() { t26_copy b7 || return 1; git -C "$T26_D" checkout -q --orphan loose; git -C "$T26_D" rm -rq --cached . ; rm -rf "$T26_D/.claude/sdd.json"
  mkdir -p "$T26_D/src"; printf '%s\n' "$T26_SHAPED" > "$T26_D/src/app.js"; git -C "$T26_D" add src/app.js; git -C "$T26_D" -c core.hooksPath=/dev/null commit -qm loose >/dev/null 2>&1
  git -C "$T26_D" checkout -q -f main; t26_sdd "$T26_D" '.scan_exclusions = ["src/app.js"]'
  t26_push -q origin loose; [[ "$T26_RC" -eq 0 ]] && t26_has '[SLH-SCAN-EXCLUDED]' && t26_new "in this checkout's .claude/sdd.json scan_exclusions" && t26_rowline B7 && T26_OK=1; }
t26_new() { [[ "${T26_DECISION_ONLY:-0}" == 1 ]] || t26_has "$1"; } # a line these bytes print and the old bytes did not
t26_r_B2() { t26_copy b2 || return 1; printf '%s\n' "$T26_SHAPED" > "$T26_D/docs/z.js"; t26_c "$T26_D" "a secret-shaped line"; git -C "$T26_D" tag -a -m t t26tag
  git -C "$T26_D" reset -q --hard HEAD~1; t26_sdd "$T26_D" '.scan_exclusions = ["docs/z.js"]'   # uncommitted, in the checkout only
  t26_push -q origin refs/tags/t26tag; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-SECRET]' && t26_rowline B2 && T26_OK=1; }
t26_r_B6() { t26_copy b6 || return 1; git -C "$T26_D" checkout -q -b work; printf '%s\n' "$T26_SHAPED" > "$T26_D/docs/z.js"; t26_c "$T26_D" "a secret-shaped line"
  t26_sdd "$T26_D" '.scan_exclusions = ["docs/z.js"]'   # uncommitted: the pushed commit's own set is empty
  t26_push -q origin work; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-SECRET]' && ! t26_has '[SLH-SCAN-EXCLUDED]' && t26_rowline B6 || return 0
  # a set the pushed commit carries is honoured, and the skip names that commit's file
  git -C "$T26_D" add .claude/sdd.json; t26_c "$T26_D" "the exclusion, committed"
  t26_push -q origin work; [[ "$T26_RC" -eq 0 ]] && t26_has '[SLH-SCAN-EXCLUDED]' && t26_new 'in the .claude/sdd.json of the pushed commit' && T26_OK=1; }
t26_srepo() { # t26_srepo <name> [origin-head]: a repository with code under src/ and tests/, on main, its remote's HEAD main when asked
  T26_D="$WORK/t26-s-$1"; rm -rf "$T26_D" "$T26_D.git"; mkdir -p "$T26_D/src" "$T26_D/tests"
  git -C "$T26_D" init -q -b main 2>/dev/null || { git -C "$T26_D" init -q && git -C "$T26_D" checkout -q -b main; }
  git -C "$T26_D" config user.email t26@x.test; git -C "$T26_D" config user.name t26
  printf 'a\n' > "$T26_D/src/a.js"; printf 't\n' > "$T26_D/tests/t.sh"; t26_c "$T26_D" "code"
  if [[ "${2:-}" == origin-head ]]; then git init -q --bare "$T26_D.git"; git -C "$T26_D" remote add origin "$T26_D.git"
    git -C "$T26_D" push -q origin main >/dev/null 2>&1; git -C "$T26_D" fetch -q origin; git -C "$T26_D" remote set-head origin main >/dev/null 2>&1; fi
  git -C "$T26_D" checkout -q -b develop
}
t26_stamp() { # t26_stamp [answer-lines]: a retrofit stamp of T26_D; T26_OUT, T26_RC, T26_TRUNK (what .claude/sdd.json records)
  printf 'project_name=T26\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=retrofit\n%s' "${1:-}" > "$T26_D.answers"
  T26_OUT="$(bash "$ROOT/scripts/stamp.sh" "$T26_D.answers" "$T26_D" 2>&1)"; T26_RC=$?
  T26_TRUNK="$(jq -r '.trunk' "$T26_D/.claude/sdd.json" 2>/dev/null)"
}
t26_unborn() { T26_D="$WORK/t26-s-$1"; rm -rf "$T26_D"; mkdir -p "$T26_D"; git -C "$T26_D" init -q -b master 2>/dev/null || { git -C "$T26_D" init -q && git -C "$T26_D" symbolic-ref HEAD refs/heads/master; }; }
t26_stamp_new() { printf 'project_name=T26\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n%s' "${1:-}" > "$T26_D.answers"
  T26_OUT="$(bash "$ROOT/scripts/stamp.sh" "$T26_D.answers" "$T26_D" 2>&1)"; T26_RC=$?; T26_TRUNK="$(jq -r '.trunk' "$T26_D/.claude/sdd.json" 2>/dev/null)"; }
t26_r_S1() { t26_srepo s1 origin-head || return 1; t26_stamp 'trunk=develop
'; [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == develop ]] && t26_new 'trunk=develop (answered)' || return 0
  t26_unborn s1u; t26_stamp_new 'trunk=master
'; [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == master ]] && T26_OK=1; }  # the unborn HEAD's own branch is a valid answer
t26_r_S2() { t26_srepo s2 origin-head || return 1; t26_stamp 'trunk=nosuch
'; [[ "$T26_RC" -ne 0 && ! -e "$T26_D/.claude/sdd.json" ]] && t26_has 'names no local branch' && T26_OK=1; }
t26_r_S3() { t26_srepo s3 origin-head || return 1; t26_stamp 'trunk=refs/heads/develop
'; [[ "$T26_RC" -ne 0 && ! -e "$T26_D/.claude/sdd.json" ]] && t26_has 'not a plain branch name' && T26_OK=1; }
t26_r_S4() { t26_srepo s4 origin-head || return 1; t26_stamp
  [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == main ]] && t26_new 'trunk=main (from origin/HEAD)' && T26_OK=1; }
t26_r_S5() { t26_srepo s5 || return 1; git -C "$T26_D" checkout -q main; t26_stamp   # main beside another branch
  [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == main ]] && t26_new 'trunk=main (the branch HEAD names)' || return 0
  t26_srepo s5o || return 1; git -C "$T26_D" branch -q -D main; t26_stamp   # the only local branch, whatever its name
  [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == develop ]] && t26_new 'trunk=develop (the branch HEAD names)' || return 0
  t26_unborn s5u; t26_stamp_new; [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == master ]] && T26_OK=1; }  # an unborn HEAD names its branch
t26_r_S6() { t26_srepo s6 || return 1; git -C "$T26_D" checkout -q --detach; t26_stamp
  [[ "$T26_RC" -eq 0 && "$T26_TRUNK" == main ]] && t26_new 'trunk=main (default)' && T26_OK=1; }
t26_r_S7() { local x; for x in full solo; do   # a feature branch checked out beside main, then no branch and no main
    t26_srepo "s7$x" || return 1; t26_stamp "$([[ "$x" == full ]] || printf 'profile=solo')
"; [[ "$T26_RC" -eq 1 && ! -e "$T26_D/.claude" ]] && t26_has 'is not the only local branch, so the trunk cannot be told' && t26_has 'Next: set trunk= in' || return 0
    git -C "$T26_D" checkout -q --detach; git -C "$T26_D" branch -q -m main trunk; t26_stamp
    [[ "$T26_RC" -eq 1 && ! -e "$T26_D/.claude" ]] && t26_has 'no branch is checked out and no local branch is named main' || return 0
  done; T26_OK=1; }
t26_r_C1() { t26_seen A7 && ! t26_has 'SLH-CLAIM' && t26_rowline C1 && T26_OK=1; }
t26_spec_branch() { git -C "$T26_D" checkout -q -b spec/0042-t26; mkdir -p "$T26_D/specs"; printf '# Spec\n' > "$T26_D/specs/0042-t26.md"; t26_c "$T26_D" "spec 0042"; }
t26_r_C2() { t26_copy c2 && t26_spec_branch || return 1
  t26_push -q origin spec/0042-t26; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-CLAIM-NOT-ON-TRUNK]' && t26_rowline C2 && T26_OK=1; }
t26_r_C3() { t26_copy c3 || return 1; t26_sdd "$T26_D" '.attestation = {"required": true, "custody": "forge"}'; t26_c "$T26_D" "forge custody"; t26_setpush origin main
  t26_spec_branch; t26_push -q origin spec/0042-t26
  ! t26_has '[SLH-CLAIM-NOT-ON-TRUNK]' && t26_rowline C3 && T26_OK=1; }
t26_r_C4() { t26_copy c4 && t26_spec_branch || return 1; t26_sdd "$T26_D" '.plugin.version = "2.10.0"'; t26_c "$T26_D" "the stamp written down on the branch"
  t26_push -q origin spec/0042-t26; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-CLAIM-NOT-ON-TRUNK]' && t26_rowline C4 && T26_OK=1; }
t26_r_C5() { t26_copy c5 || return 1; t26_sdd "$T26_D" '.plugin.version = "2.10.0"'; t26_c "$T26_D" "an old stamp"; t26_setpush origin main
  t26_spec_branch; t26_push -q origin spec/0042-t26
  [[ "$T26_RC" -eq 0 ]] && ! t26_has 'SLH-CLAIM' && t26_rowline C5 && T26_OK=1; }
t26_r_D1() { t26_copy d1 || return 1; t26_empty_remote; git -C "$T26_D" branch develop; t26_direct
  t26_sdd "$T26_D" '.trunk = "develop"'   # uncommitted: the checkout names develop, main's own names main
  t26_push -q e main; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-DIRECT-COMMIT]' && t26_rowline D1 && T26_OK=1; }
t26_r_D2() { t26_copy d2 || return 1; cp "$T26_D/.claude/sdd.json" "$T26_D/sdd.keep"; git -C "$T26_D" rm -q .claude/sdd.json; t26_c "$T26_D" "drop it"
  mv "$T26_D/sdd.keep" "$T26_D/.claude/sdd.json"
  t26_push -q origin main; t26_has 'config: working tree' && t26_rowline D2 && T26_OK=1; }
t26_r_D3() { t26_copy d3 || return 1; git -C "$T26_D" checkout -q -b sib; t26_docs s.md sib; git -C "$T26_D" checkout -q main
  git -C "$T26_D" rm -q .claude/sdd.json; t26_c "$T26_D" "drop it"
  t26_push -q origin sib main; t26_has '[SLH-REF-NOT-AUDITED]' && t26_has 'carries no .claude/sdd.json of its own' && t26_rowline D3 && T26_OK=1; }
t26_empty_remote() { git init -q --bare "$T26_D-e.git"; git -C "$T26_D" remote add e "$T26_D-e.git"; }
t26_r_D4() { t26_copy d4 && t26_direct || return 1   # a violating local main the remote does not hold
  t26_push -q origin main:staging; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-DIRECT-COMMIT]' && t26_rowline D4 && T26_OK=1; }
t26_r_D8() { t26_copy d8 && t26_direct || return 1   # a violating local main pushed through the remote's symbolic ref onto main
  git --git-dir="$T26_D.git" symbolic-ref refs/heads/master refs/heads/main
  t26_push -q origin main:master; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-DIRECT-COMMIT]' && t26_rowline D8 && T26_OK=1; }
t26_r_D7() { t26_copy d7 || return 1   # main level with the remote's main: a release cut
  t26_push -q origin main:release-1.2; [[ "$T26_RC" -eq 0 ]] && ! t26_has 'audited' && t26_rowline D7 && T26_OK=1; }
t26_r_D5() { t26_copy d5 || return 1; t26_empty_remote; git -C "$T26_D" checkout -q -b notes; t26_docs n.md notes
  t26_push -q e notes; [[ "$T26_RC" -eq 0 ]] && t26_has '[SLH-REF-NOT-AUDITED]' && t26_has 'is empty' && t26_rowline D5 && T26_OK=1; }
t26_r_D6() { t26_seen A7 && ! t26_has 'SLH-REF-NOT-AUDITED' && t26_rowline D6 && T26_OK=1; }
t26_r_E1() { t26_seen C2 && t26_rowline E1 && T26_OK=1; }
t26_r_E2() { t26_copy e2 && t26_direct || return 1
  T26_OUT="$(cd "$T26_D" && SETLIST_SKIP_TRUNK_AUDIT=1 CLAUDE_PLUGIN_ROOT="$ROOT" git push -q origin main 2>&1)"; T26_RC=$?
  [[ "$T26_RC" -eq 0 ]] && t26_has 'trunk audit skipped' && t26_rowline E2 && T26_OK=1; }
t26_r_E3() { t26_seen D1 && t26_rowline E3 && T26_OK=1; }
t26_r_E4() { t26_seen D5 && t26_rowline E4 && T26_OK=1; }
t26_r_E5() { t26_copy e5 || return 1; git -C "$T26_D" tag t26tag
  t26_hand "refs/tags/t26tag $(git -C "$T26_D" rev-parse t26tag) refs/tags/t26tag $T26_Z
" gone "$WORK/t26-no-such-remote.git"; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-REMOTE-UNRESOLVED]' && t26_rowline E5 && T26_OK=1; }
t26_r_E6() { t26_copy e6 || return 1; t26_direct; git -C "$T26_D" checkout -q -b notes origin/main; t26_docs n.md notes
  t26_push -q origin notes; [[ "$T26_RC" -eq 0 ]] && t26_has 'no pushed ref is the trunk' && t26_rowline E6 && T26_OK=1; }
t26_r_F1() { t26_copy f1 && t26_docs f.md one || return 1
  t26_push -q origin main; [[ "$T26_RC" -eq 0 ]] && grep -q '^  since: .*(default)' <<< "$T26_OUT" && t26_rowline F1 && T26_OK=1; }
t26_r_F2() { t26_copy f2 && t26_docs r.md remote || return 1; t26_setpush origin main
  git -C "$T26_D" reset -q --hard HEAD~1; t26_docs l.md local; t26_sdd "$T26_D" '.audit.baseline = $b' --arg b "$(git -C "$T26_D" rev-parse HEAD)"; t26_c "$T26_D" "baseline"
  t26_push -q --force origin main; [[ "$T26_RC" -eq 0 ]] && t26_has "walked from where the pushed tip meets the remote's trunk" && t26_rowline F2 && T26_OK=1; }
t26_r_F3() { t26_copy f3 && t26_docs d.md one || return 1; t26_setpush origin main
  t26_sdd "$T26_D" '.audit.baseline = $b' --arg b "$(git -C "$T26_D" rev-parse HEAD)"; t26_c "$T26_D" "baseline"
  t26_push -q origin main; [[ "$T26_RC" -eq 0 ]] && grep -q '^  since: .*(declared)' <<< "$T26_OUT" && t26_rowline F3 && T26_OK=1; }
t26_sideways() { # t26_sideways <above>: side forked at the stamp, main declares its own commit, main merged INTO side
  git -C "$T26_D" branch side; t26_docs m.md main; local c1; c1="$(git -C "$T26_D" rev-parse HEAD)"
  t26_sdd "$T26_D" '.audit.baseline = $b' --arg b "$c1"; t26_c "$T26_D" "baseline"
  git -C "$T26_D" checkout -q side; mkdir -p "$T26_D/$2"; printf 's\n' > "$T26_D/$2/s.js"; t26_c "$T26_D" "side work"
  git -C "$T26_D" -c core.hooksPath=/dev/null merge -q --no-ff -m "merge main into side" main >/dev/null 2>&1
  [[ "$1" == above ]] && t26_docs x.md above; return 0; }
t26_r_F4() { t26_copy f4 || return 1; t26_empty_remote; t26_sideways above src
  t26_push -q e side:main; [[ "$T26_RC" -eq 0 ]] && t26_has '[SLH-BASELINE-UNWALKED] 1 commit(s)' && t26_rowline F4 || return 0
  # the same on a record-less instance (DE15's standing question: the report decides before either route)
  t26_copy f4p || return 1; t26_empty_remote; git -C "$T26_D" rm -q .claude/status.json; t26_c "$T26_D" "no record"; t26_sideways above src
  t26_push -q e side:main; [[ "$T26_RC" -eq 0 ]] && t26_has '[SLH-BASELINE-UNWALKED] 1 commit(s)' || return 0
  # the control, the upgrade's merged shape: the declared commit's own parent is the merge's first parent, so nothing is unwalked
  t26_copy f4c || return 1; t26_empty_remote; git -C "$T26_D" checkout -q -b up; t26_docs u.md upgrade; local u; u="$(git -C "$T26_D" rev-parse HEAD)"
  git -C "$T26_D" checkout -q main; git -C "$T26_D" -c core.hooksPath=/dev/null merge -q --no-ff -m "merge the upgrade" up >/dev/null 2>&1
  t26_sdd "$T26_D" '.audit.baseline = $b' --arg b "$u"; t26_c "$T26_D" "baseline"
  t26_push -q e main; [[ "$T26_RC" -eq 0 ]] && ! t26_has 'SLH-BASELINE-UNWALKED' && t26_rowline F4 && T26_OK=1; }
t26_r_F8() { t26_copy f8 || return 1; t26_sideways above src; git -C "$T26_D" checkout -q main; git -C "$T26_D" reset -q --hard side
  T26_OUT="$(env -u CLAUDE_PLUGIN_ROOT bash "$ROOT/scripts/trunk-audit.sh" "$T26_D" 2>&1)"; T26_RC=$?
  [[ "$T26_RC" -eq 0 ]] && ! t26_has 'SLH-BASELINE-UNWALKED' && t26_rowline F8 && T26_OK=1; }
t26_r_F5() { t26_copy f5 || return 1; git -C "$T26_D" checkout -q main; t26_sideways tip docs; git -C "$T26_D" checkout -q main; t26_setpush origin main
  git -C "$T26_D" checkout -q side
  t26_push -q origin side:main; [[ "$T26_RC" -eq 0 ]] && t26_has "walked from where the pushed tip meets the remote's trunk" && t26_rowline F5 && T26_OK=1; }
t26_r_F6() { t26_copy f6 || return 1; t26_empty_remote; t26_sideways tip docs
  t26_push -q e side:main; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-BASELINE-AT-TIP]' && T26_OK=1; }
t26_r_F9() { t26_copy f9 && t26_docs r1.md one || return 1; t26_push -q origin main; [[ "$T26_RC" -eq 0 ]] || return 0
  t26_docs r2.md two || return 1; t26_push -q origin main
  [[ "$T26_RC" -eq 0 ]] && t26_has "replayed from this clone's record" && t26_rowline F1 && T26_OK=1; }
t26_r_F7() { t26_copy f7 || return 1; t26_sdd "$T26_D" '.audit.baseline = "not-a-commit"'; t26_c "$T26_D" "a bad key"
  t26_push -q origin main; [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-BASELINE-MALFORMED]' && T26_OK=1; }


# THE HERE-STRING (S3.22): a command inside a per-ref loop's body inherited the loop's remaining lines on
# its stdin, so a command that reads stdin took the refs after its own. The stand-in for such a command
# is a git that drains stdin on the body's own tip check (rev-parse --quiet --verify): the lines of a clean
# branch and then of a branch carrying a secret-shaped line, in that order. On the old bytes the second ref
# is never read and the push passes; with the lines read once into arrays it is scanned and refused.
t26_heredoc() { t26_copy hs || return 1
  local real; real="$(command -v git)"; mkdir -p "$T26_D-bin"
  printf '#!/bin/sh\ncase " $* " in *" rev-parse --quiet --verify "*) cat >/dev/null ;; esac\nexec "%s" "$@"\n' "$real" > "$T26_D-bin/git"; chmod +x "$T26_D-bin/git"
  git -C "$T26_D" checkout -q -b aa; t26_docs a2.md clean; git -C "$T26_D" checkout -q -b zz main
  printf '%s\n' "$T26_SHAPED" > "$T26_D/docs/z.js"; t26_c "$T26_D" "a secret-shaped line"
  T26_OUT="$(cd "$T26_D" && printf 'refs/heads/aa %s refs/heads/aa %s\nrefs/heads/zz %s refs/heads/zz %s\n' "$(git rev-parse aa)" "$T26_Z" "$(git rev-parse zz)" "$T26_Z" \
    | PATH="$T26_D-bin:$PATH" CLAUDE_PLUGIN_ROOT="$ROOT" bash .githooks/pre-push origin "$T26_D.git" 2>&1)"; T26_RC=$?
  [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-SECRET]' && T26_OK=1; }

# >>> SHARD-BEGIN trunk-cases-0226 tier=slow cost=113
if shard_region trunk-cases-0226; then
if t26_base "$T26_BASE"; then
  for T26_ID in $(t26_rows "$T26_TABLE"); do
    T26_NAME="0226 row $T26_ID: $(awk -v id="$T26_ID" -F' [|] ' '$1 == "| " id { print $3; exit }' "$T26_TABLE" | cut -c1-150)"
    case "$T26_PENDING" in *" $T26_ID "*) skip "$T26_NAME (its row group's commit has not landed)"; continue ;; esac
    if ! declare -F "t26_r_$T26_ID" >/dev/null; then bad "$T26_NAME" "no case drives this row"; continue; fi
    T26_OK=0; T26_OUT=""; T26_RC=""
    "t26_r_$T26_ID"
    if [[ "$T26_OK" -eq 1 ]]; then ok "$T26_NAME"; mkdir -p "$WORK/t26-seen"; printf '%s\n' "$T26_OUT" > "$WORK/t26-seen/$T26_ID"
    else t26_why; bad "$T26_NAME" "$T26_WHY"; fi
  done
  T26_OK=0; t26_heredoc
  if [[ "$T26_OK" -eq 1 ]]; then ok "0226 here-string: a command in a loop's body that reads stdin takes no pushed ref from the push (the second ref's secret is scanned and refused)"
  else t26_why; bad "0226 here-string: a command in a loop's body that reads stdin takes no pushed ref from the push" "$T26_WHY"; fi
  # F9 UNDER A JQ THAT WRITES CRLF (spec 0237, part W). The Windows build of jq ends each line with CRLF
  # unless given -b, so the hook library defines jq as a function that adds -b; the record key named its
  # tools by command -v, which names that function and not a file, so no key was made, no record written,
  # and every push walked the whole frame. A shim first on PATH writes CRLF the same way, then F9: two
  # pushes through the stamped hooks, the second replaying the first from the record.
  T26_JQ_DIR="$WORK/t26-crlf-jq"; mkdir -p "$T26_JQ_DIR"; T26_JQ_REAL="$(command -v jq)"
  cat > "$T26_JQ_DIR/jq" <<SHIM
#!/usr/bin/env bash
for x in "\$@"; do [[ "\$x" == -b ]] && exec "$T26_JQ_REAL" "\$@"; done
set -o pipefail
"$T26_JQ_REAL" "\$@" | awk '{ sub(/\\r\$/, ""); printf "%s\\r\\n", \$0 }'
SHIM
  chmod +x "$T26_JQ_DIR/jq"
  T26_OK=0; T26_OUT=""; T26_RC=""
  if t26_copy f9crlf && t26_docs r1.md one; then
    T26_PATH0="$PATH"; PATH="$T26_JQ_DIR:$PATH"; t26_push -q origin main; T26_RC1="$T26_RC"; PATH="$T26_PATH0"
    if [[ "$T26_RC1" -eq 0 ]] && t26_docs r2.md two; then
      PATH="$T26_JQ_DIR:$PATH"; t26_push -q origin main; PATH="$T26_PATH0"
      [[ "$T26_RC" -eq 0 && -s "$T26_D/.git/setlist/audit-record" ]] && t26_has "replayed from this clone's record" && T26_OK=1
    fi
  fi
  if [[ "$T26_OK" -eq 1 ]]; then ok "0226 row F9 under a jq that writes CRLF (0237 W): the record is written and the second push replays it, as the Windows build of jq needs"
  else t26_why; bad "0226 row F9 under a jq that writes CRLF (0237 W): the record is written and the second push replays it, as the Windows build of jq needs" "$T26_WHY; record: $(ls "$T26_D/.git/setlist" 2>&1 | head -1)"; fi
else
  bad "0226 trunk cases: fixture" "the base instance did not build: $(tail -3 "$T26_BASE.stamp.log" 2>/dev/null | tr '\n' '|')"
fi
fi; shard_region_end
# <<< SHARD-END trunk-cases-0226
