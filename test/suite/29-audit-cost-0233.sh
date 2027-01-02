# Shard 29: the trunk audit's cost (spec 0233). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE AUDIT'S COST (spec 0233). The audit read every merge since its baseline at every push, and two
# of its loops started a process per chore and per page row the trunk had ever gained, so a push cost
# grew faster than the trunk. These regions bound what the audit starts per merge, counted through a
# wrapper per tool on PATH (a count and never a clock: a busy runner or the emulated guest moves a clock
# and never a count), and pin the page reading the one-pass row loop gives on every awk.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
ac_spec_text() { # ac_spec_text <num>: a spec the close conditions accept
  printf '# Spec %s\n\nStatus: CLOSED\n\n## Closing report\n\n- Architecture diagram: no impact\n\n```qa-pass-1\n1: PASS\n```\n\n```close-review\nround 1: PASS\n1: PASS\n```\n' "$1"
}
ac_detail() { # ac_detail <output>: the violation and tally lines, or, when there are none, the byte count and the first three lines
  local d; d="$(grep -E 'VIOLATION|audited' <<< "$1" | head -3 | tr '\n' ' ')"
  [[ -n "$d" ]] || d="no VIOLATION and no tally line; ${#1} bytes, the first three lines: $(printf '%s\n' "$1" | head -3 | tr '\n' '|')"
  printf '%s' "$d"
}
ac_commit() { # ac_commit <dir> <message>: everything staged, no hook
  git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm "$2"
}
ac_hist() { # ac_hist <dir> <merges>: a stamped trunk of that many merges after the stamp, in the shapes of spec 0233
  local d="$1" n="$2" i num
  rm -rf "$d"; git_init "$d"
  mkdir -p "$d/src" "$d/tests" "$d/specs" "$d/.claude" "$d/docs"
  printf '{"trunk":"main","roles":{"src":"src","tests":"tests"},"gate_command":"","scaffolded":true,"plugin":{"version":"2.17.0"}}\n' > "$d/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  printf 'a\n' > "$d/src/a.js"; printf 'b\n' > "$d/tests/b.test.js"; printf 'n\n' > "$d/docs/n.md"
  ac_commit "$d" stamp
  for ((i = 1; i <= n; i++)); do
    if [[ $((i % 3)) -eq 0 ]]; then
      # a spec close: code and the close on a branch, merged --no-ff
      num="$(printf '%04d' "$i")"
      git -C "$d" checkout -qb "spec/$num"
      printf 'v%s\n' "$i" >> "$d/src/a.js"; printf 's%s\n' "$i" > "$d/src/s$i.js"
      ac_spec_text "$num" > "$d/specs/$num-work.md"
      printf '| %s | Work | CLOSED |\n' "$num" >> "$d/specs/STATUS.md"
      ac_commit "$d" "spec $num closed"
    else
      # a chore close: role code and the archive line, merged --no-ff
      git -C "$d" checkout -qb "chore/$i"
      printf 'c%s\n' "$i" >> "$d/src/a.js"; printf 't%s\n' "$i" >> "$d/tests/b.test.js"
      printf -- '- CHORE-%03d: DONE 2026-11-12. a chore\n' "$i" >> "$d/specs/STATUS.md"
      ac_commit "$d" "chore $i"
    fi
    git -C "$d" checkout -q main
    git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff -m "merge $i" "$(git -C "$d" branch --format='%(refname:short)' | grep -v '^main$')"
    git -C "$d" branch -qD "$(git -C "$d" branch --format='%(refname:short)' | grep -v '^main$')"
    # a direct docs commit on the trunk after every merge: the linear arm, which reads the page
    printf 'n%s\n' "$i" >> "$d/docs/n.md"; ac_commit "$d" "docs $i"
  done
}
# The record cases (spec 0233, design A): each starts from its own copy of one trunk, so none removes anything.
ar_copy() { cp -R "$1" "$2"; } # every target is a new name, so nothing is removed
ar_run() { # ar_run <dir> [--record]: the audit as pre-push runs it for a one-merge push; AR_OUT, AR_RC
  local tip r
  tip="$(git -C "$1" rev-parse main)"; r="$(git -C "$1" rev-parse main~1)"
  AR_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$1" --until "$tip" --config-from "$tip" --remote-tip "$r" "${@:2}" 2>&1)"; AR_RC=$?
}
ar_norm() { printf '%s\n' "$1" | sed -E -e "1s/^trunk audit: .*/trunk audit: (the copy)/" -e "/^  \\([0-9]+ replayed from this clone's record\\)\$/d"; }
ar_rec() { printf '%s/.git/setlist/audit-record' "$1"; }
ar_key() { awk 'END { print $1 }' "$(ar_rec "$1")"; } # the key the last line was written under
AC_TOOLS="git jq awk sed grep tr cut wc head tail sort"
ac_bin() { # ac_bin <dir>: a wrapper per tool that writes one line to $AC_COUNT, then runs the tool
  local b="$1" t real
  mkdir -p "$b"
  for t in $AC_TOOLS; do
    real="$(command -v "$t")" || return 1
    printf '#!/bin/sh\nprintf "%%s\\n" %s >> "$AC_COUNT"\nexec "%s" "$@"\n' "$t" "$real" > "$b/$t"
    chmod +x "$b/$t"
  done
}
ac_count() { # ac_count <bin> <instance>: processes the audit starts, as pre-push runs it for a one-merge push; AC_RC its status
  local tip r
  tip="$(git -C "$2" rev-parse main)"; r="$(git -C "$2" rev-parse main~1)"
  AC_COUNT="$WORK/ac-count.$$"; : > "$AC_COUNT"
  AC_COUNT="$AC_COUNT" PATH="$1:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$2" --until "$tip" --config-from "$tip" --remote-tip "$r" > "$WORK/ac-out.$$" 2>&1
  AC_RC=$?
  AC_N="$(awk 'END { print NR }' "$AC_COUNT")"
  AC_GIT="$(grep -c '^git$' "$AC_COUNT")"
}

# >>> SHARD-BEGIN audit-cost-0233 tier=push cost=19
if shard_region audit-cost-0233; then
# THE BOUND (spec 0233, gate 2). Two trunks of the same shapes, 4 and 8 merges, each merge followed by a
# docs commit; the processes the audit starts for the 4 merges the longer trunk adds, over 4, is the cost
# of a merge. Measured 2026-11-12 on this Mac: before the fix 94 a merge and growing (86 over the first four), after it 51 and
# flat (53 over the first four).
# The bound sits between the two, so the fix is what passes it; and the second four merges may cost no
# more than the first four did, plus the margin, so a loop that grows with the trunk is refused.
AC_BOUND=60
ac_bin "$WORK/ac-bin"
ac_hist "$WORK/ac-h4" 4; ac_hist "$WORK/ac-h8" 8; ac_hist "$WORK/ac-h0" 0
ac_count "$WORK/ac-bin" "$WORK/ac-h0"; AC_N0="$AC_N"; AC_RC0="$AC_RC"
ac_count "$WORK/ac-bin" "$WORK/ac-h4"; AC_N4="$AC_N"; AC_RC4="$AC_RC"
ac_count "$WORK/ac-bin" "$WORK/ac-h8"; AC_N8="$AC_N"; AC_RC8="$AC_RC"
if [[ "$AC_RC4" -ne 0 || "$AC_RC8" -ne 0 ]]; then
  bad "0233 cost: the two trunks audit clean" "rc $AC_RC4 and $AC_RC8: $(tail -3 "$WORK/ac-out.$$" | tr '\n' ' ')"
else
  ok "0233 cost: the two trunks audit clean"
fi
AC_PER=$(( (AC_N8 - AC_N4) / 4 )); AC_FIRST=$(( (AC_N4 - AC_N0) / 4 ))
if [[ "$AC_PER" -le "$AC_BOUND" ]]; then
  ok "0233 cost: a merge and its docs commit start at most $AC_BOUND processes ($AC_PER; 0, 4 and 8 merges: $AC_N0, $AC_N4, $AC_N8)"
else
  bad "0233 cost: a merge and its docs commit start at most $AC_BOUND processes" "$AC_PER a merge (0, 4 and 8 merges: $AC_N0, $AC_N4, $AC_N8)"
fi
if [[ "$AC_PER" -le $((AC_FIRST + 4)) ]]; then
  ok "0233 cost: the second four merges cost no more than the first four ($AC_PER against $AC_FIRST a merge)"
else
  bad "0233 cost: the second four merges cost no more than the first four" "$AC_PER against $AC_FIRST a merge: a loop grows with the trunk"
fi
fi
# <<< SHARD-END audit-cost-0233

# >>> SHARD-BEGIN row-text-0233 smoke=awk-sed tier=push cost=1
if shard_region row-text-0233; then
# THE PAGE READ AS TEXT (spec 0233, Q2). The linear arm reads which rows a commit newly closes in one awk
# pass that compares a number cell as text on every awk: a row 0005 is not spec 5, and a row 5 closed
# under a parent whose row reads 05 is a new close of spec 5. Before, an awk that compared number-shaped
# strings as numbers could read 05 and 5 as one spec. Each case closes a number that has no spec file,
# so the refusal names the number the page was read to close.
for AC_K in a b; do
  AC_D="$WORK/ac-row-$AC_K"; rm -rf "$AC_D"; git_init "$AC_D"
  mkdir -p "$AC_D/src" "$AC_D/specs" "$AC_D/.claude"
  printf '{"trunk":"main","roles":{"src":"src"},"gate_command":"","scaffolded":true,"plugin":{"version":"2.17.0"}}\n' > "$AC_D/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$AC_D/specs/STATUS.md"
  [[ "$AC_K" == b ]] && printf '|05|Old|CLOSED|\n' >> "$AC_D/specs/STATUS.md"
  ac_commit "$AC_D" stamp
  if [[ "$AC_K" == a ]]; then printf '|0005|New|CLOSED|\n' >> "$AC_D/specs/STATUS.md"; else printf '|5|New|CLOSED|\n' >> "$AC_D/specs/STATUS.md"; fi
  ac_commit "$AC_D" "flip a row"
  AC_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$AC_D" 2>&1)"; AC_RC=$?
  if [[ "$AC_K" == a ]]; then AC_WANT='spec 0005 marked CLOSED with no'; AC_NOT='spec 5 marked'; else AC_WANT='spec 5 marked CLOSED with no'; AC_NOT='spec 05 marked'; fi
  if [[ "$AC_RC" -eq 1 ]] && grep -qF "$AC_WANT" <<< "$AC_OUT" && ! grep -qF "$AC_NOT" <<< "$AC_OUT"; then
    ok "0233 page as text ($AC_K): the row closes the spec its cell spells, on this awk"
  else
    bad "0233 page as text ($AC_K): the row closes the spec its cell spells, on this awk" "rc $AC_RC: $(ac_detail "$AC_OUT")"
  fi
done
fi
# <<< SHARD-END row-text-0233

# THE CLOSED-ROW QUESTION READ AS TEXT (spec 0237, fix round 2; leg 3's F1). The audit's row_is_closed and
# the hook library's slh_row_closed compared a page's number cell with the spec number as two strnum values,
# so on every awk an unpadded cell 3, 03 or 3.0 answered for spec 0003. A legacy instance (no record) is
# read by the page, and each of the three questions the audit asks of a row is driven here, with the merge
# hook's twin: the close condition of a merge, the already-closed test, and the overlap window's closes.
rc_spec() { # rc_spec <num>: a spec the close conditions accept
  printf '# Spec %s\n\nStatus: CLOSED\n\n## Closing report\n\n- Architecture diagram: no impact\n\n```qa-pass-1\n1: PASS\n```\n\n```close-review\nround 1: PASS\n1: PASS\n```\n' "$1"
}
rc_inst() { # rc_inst <dir> <trunk rows> <branch rows> <hooks: on|off>: a page-only trunk with row 0003 ACTIVE, then
  # spec/0003-work carrying a compliant spec and feature code, its page edited by <branch rows> (FLIP flips
  # row 0003), merged --no-ff onto main; RC_LANDED 1 when the merge reached main
  local d="$1" l
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude" "$d/.githooks"; git_init "$d"
  printf '{"trunk":"main","roles":{"src":"src"},"gate_command":"true","scaffolded":true,"plugin":{"version":"2.18.0"}}\n' > "$d/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n| 0003 | Work | ACTIVE |\n' > "$d/specs/STATUS.md"
  printf '%b' "$2" >> "$d/specs/STATUS.md"
  printf 'a\n' > "$d/src/a.js"
  cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$d/.githooks/"
  chmod +x "$d/.githooks/pre-commit" "$d/.githooks/pre-merge-commit"
  ac_commit "$d" stamp
  git -C "$d" checkout -qb spec/0003-work
  printf 'feature\n' >> "$d/src/a.js"; rc_spec 0003 > "$d/specs/0003-work.md"
  printf '%b' "$3" | while IFS= read -r l; do
    case "$l" in
      FLIP) sed 's/^| 0003 | Work | ACTIVE |$/| 0003 | Work | CLOSED |/' "$d/specs/STATUS.md" > "$d/s" && mv "$d/s" "$d/specs/STATUS.md" ;;
      ?*) printf '%s\n' "$l" >> "$d/specs/STATUS.md" ;;
    esac
  done
  ac_commit "$d" "spec 0003"
  git -C "$d" checkout -q main
  if [[ "$4" == on ]]; then
    git -C "$d" config core.hooksPath .githooks; git -C "$d" config merge.ff false
    RC_HOOK="$( cd "$d" && GIT_MERGE_AUTOEDIT=no GIT_EDITOR=true git merge --no-ff -m "merge spec 0003" spec/0003-work 2>&1 )"; RC_HRC=$?
  else
    git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff -m "merge spec 0003" spec/0003-work
  fi
  RC_LANDED=0; [[ "$(git -C "$d" rev-list --count --merges main)" -ge 1 ]] && RC_LANDED=1
}
rc_audit() { RC_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$1" 2>&1)"; RC_RC=$?; }

# >>> SHARD-BEGIN row-closed-0237 smoke=awk-sed tier=push cost=12
if shard_region row-closed-0237; then
# a: the merge arm's close condition. Controls: the real close audits clean, and the row left ACTIVE is refused.
rc_inst "$WORK/rc-a-real" '' 'FLIP\n' off; rc_audit "$WORK/rc-a-real"
if [[ "$RC_RC" -eq 0 ]] && grep -q ' 0 violations' <<< "$RC_OUT"; then
  ok "0237 F1 row a (control): spec 0003 merged with its own row CLOSED audits clean"
else
  bad "0237 F1 row a (control): spec 0003 merged with its own row CLOSED audits clean" "rc $RC_RC: $(ac_detail "$RC_OUT")"
fi
rc_inst "$WORK/rc-a-open" '' '' off; rc_audit "$WORK/rc-a-open"
if [[ "$RC_RC" -eq 1 ]] && grep -q 'SLH-MERGE-INCOMPLETE' <<< "$RC_OUT" && grep -q 'no-CLOSED-row' <<< "$RC_OUT"; then
  ok "0237 F1 row a (control): spec 0003 merged with its own row ACTIVE is refused SLH-MERGE-INCOMPLETE, no-CLOSED-row"
else
  bad "0237 F1 row a (control): spec 0003 merged with its own row ACTIVE is refused SLH-MERGE-INCOMPLETE, no-CLOSED-row" "rc $RC_RC: $(ac_detail "$RC_OUT")"
fi
RC_I=0
for RC_CELL in '|3|x|CLOSED|' '|03|x|CLOSED|' '|3.0|x|CLOSED|'; do
  RC_I=$((RC_I + 1)); rc_inst "$WORK/rc-a-$RC_I" '' "$RC_CELL\n" off; rc_audit "$WORK/rc-a-$RC_I"
  if [[ "$RC_RC" -eq 1 ]] && grep -q 'SLH-MERGE-INCOMPLETE' <<< "$RC_OUT" && grep -q 'no-CLOSED-row' <<< "$RC_OUT"; then
    ok "0237 F1 row a $RC_CELL: an added row whose cell spells another number does not close spec 0003 (the merge arm reads text)"
  else
    bad "0237 F1 row a $RC_CELL: an added row whose cell spells another number does not close spec 0003 (the merge arm reads text)" "rc $RC_RC: $(ac_detail "$RC_OUT")"
  fi
done
# b: the merge hook's twin. A 3.0 cell is no candidate number of its own, so before the fix it answered only
# for spec 0003 and pre-merge-commit let the feature code in with row 0003 ACTIVE. Control: the real close lands.
rc_inst "$WORK/rc-b-real" '' 'FLIP\n' on
if [[ "$RC_HRC" -eq 0 && "$RC_LANDED" -eq 1 ]]; then
  ok "0237 F1 row b (control): pre-merge-commit lets spec 0003's real close merge"
else
  bad "0237 F1 row b (control): pre-merge-commit lets spec 0003's real close merge" "rc $RC_HRC landed $RC_LANDED: $(printf '%s' "$RC_HOOK" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
rc_inst "$WORK/rc-b-cell" '' '|3.0|x|CLOSED|\n' on
if [[ "$RC_HRC" -ne 0 && "$RC_LANDED" -eq 0 ]]; then
  ok "0237 F1 row b |3.0|: pre-merge-commit refuses the merge while spec 0003's own row is ACTIVE"
else
  bad "0237 F1 row b |3.0|: pre-merge-commit refuses the merge while spec 0003's own row is ACTIVE" "rc $RC_HRC landed $RC_LANDED: $(printf '%s' "$RC_HOOK" | head -3 | tr '\n' ' ' | cut -c1-240)"
fi
# c1: the already-closed test. The trunk carries |3|x|CLOSED| before the merge and row 0003 ACTIVE; the branch
# closes 0003 for real, so this merge is what closed it and its code rides with the close.
rc_inst "$WORK/rc-c1" '|3|x|CLOSED|\n' 'FLIP\n' off; rc_audit "$WORK/rc-c1"
if [[ "$RC_RC" -eq 0 ]] && grep -q ' 0 violations' <<< "$RC_OUT"; then
  ok "0237 F1 row c1: a |3| row already CLOSED on the trunk does not make spec 0003's real close a merge that closed nothing"
else
  bad "0237 F1 row c1: a |3| row already CLOSED on the trunk does not make spec 0003's real close a merge that closed nothing" "rc $RC_RC: $(ac_detail "$RC_OUT")"
fi
fi
# <<< SHARD-END row-closed-0237

# The overlap window's case of F1 (0237's c2), in a region of its own and out of the platform smoke by the
# validator's C32: on the Windows guest this audit dies at the smoke's four-wide load about one time in four (the
# guest's x64 runtime under emulation), and rows a, b and c1 above already read the same reader there.
# >>> SHARD-BEGIN row-window-0237 tier=push cost=5
if shard_region row-window-0237; then
# c2: the overlap window. Specs 0001 and 0002 declare one file; 0001 closes on the trunk after 0002 left it, on
# a page that already carries an unpadded |1| row CLOSED. The window must still read 0001's close, so the second
# close is refused SLH-OWNS-OVERLAP. Control: the same history without the |1| row.
for RC_K in plain cell; do
  RC_D="$WORK/rc-c2-$RC_K"; e174_fixture "$RC_D" 2.11.0 page
  if [[ "$RC_K" == cell ]]; then # into the root commit, so the linear arm reads no new close of spec 1
    printf '|1|old|CLOSED|x|\n' >> "$RC_D/specs/STATUS.md"; git -C "$RC_D" add -A; git -C "$RC_D" -c core.hooksPath=/dev/null commit -q --amend --no-edit
  fi
  git -C "$RC_D" branch spec/0001; git -C "$RC_D" branch spec/0002
  e174_close "$RC_D" 0001 spec/0001 src/shared.txt "from A"; e174_merge "$RC_D" spec/0001
  e174_close "$RC_D" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$RC_D" spec/0002
  rc_audit "$RC_D"
  if [[ "$RC_RC" -ne 0 ]] && grep -q 'SLH-OWNS-OVERLAP.*spec 0002 declares "src/shared.txt", which spec 0001 also declares' <<< "$RC_OUT"; then
    ok "0237 F1 row c2 ($RC_K): the overlap window reads spec 0001's close, so spec 0002's overlapping close is refused SLH-OWNS-OVERLAP"
  else
    bad "0237 F1 row c2 ($RC_K): the overlap window reads spec 0001's close, so spec 0002's overlapping close is refused SLH-OWNS-OVERLAP" "rc $RC_RC: $(ac_detail "$RC_OUT")"
  fi
done
fi
# <<< SHARD-END row-window-0237

# THE SWEEP'S SIBLINGS (spec 0237, fix round 2). The same strnum comparison in the role test of three hook
# sites and in three comparisons of the board: a role 10 and a staged file 010, 1e1 or 10.0, or two Owns
# paths 1 and 1.0, or two slugs 1 and 1.0, compared equal as numbers. Each is driven with its control.
sx_owns_close() { # sx_owns_close <dir> <role> <declared> <extra file>: a declaring squash close (record kept) adding both files
  local d="$1"
  rl_fixture "$d" "$2" "$3"
  printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{}}\n' > "$d/.claude/status.json"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "record" >/dev/null 2>&1
  git -C "$d" checkout -q spec/0001-thing
  git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff -m sync main >/dev/null 2>&1
  printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$d/.claude/status.json"
  mkdir -p "$d/$(dirname "$4")"; printf 'more\n' > "$d/$4"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n' > "$d/specs/STATUS.md"
  printf '# Spec 0001\n\nStatus: CLOSED\nOwns: %s\n\n## Closing report\n\n- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n```\n\n- QA Pass 2 (human): done\n\n- Architecture diagram: no impact\n' "$3" > "$d/specs/0001-thing.md"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "close" >/dev/null 2>&1
  git -C "$d" checkout -q main
  ( cd "$d" && git -c merge.ff=true merge --squash spec/0001-thing >/dev/null 2>&1 && git commit -qm "Squash spec/0001-thing" ) >"$d.out" 2>&1
}
sx_why() { LC_ALL=C tr -d '\200-\377' < "$1" | grep -oE 'SLH-[A-Z-]+[^.]*' | head -2 | tr '\n' ' ' | cut -c1-200; }
sx_push() { git -C "$1" -c core.hooksPath=/dev/null push -q "${@:2}" > /dev/null 2>&1; } # the board reads what the remote holds; the hooks are not the subject

# >>> SHARD-BEGIN strnum-0237 tier=push cost=21
if shard_region strnum-0237; then
# r1: the merge's carries-code test (setlist-hook-lib.sh, the role loop of the close verification). Under the role
# 10 a merge adding only 010, 1e1 or 10.0 brings no feature code, so it lands closing nothing; 10/x.js is code.
for SX_F in 010 1e1 10.0; do
  SX="$WORK/sx-r1-$SX_F"; rl_fixture "$SX" 10 "$SX_F"; rl_merge "$SX"
  if rl_landed "$SX" "$SX_F"; then
    ok "0237 strnum r1 $SX_F: under the role 10, a merge adding only $SX_F is not feature code and lands"
  else
    bad "0237 strnum r1 $SX_F: under the role 10, a merge adding only $SX_F is not feature code and lands" "$(sx_why "$SX.out")"
  fi
done
SX="$WORK/sx-r1-ctl"; rl_fixture "$SX" 10 10/x.js; rl_merge "$SX"
if ! rl_landed "$SX" 10/x.js && grep -q 'SLH-CLOSES-NO-SPEC' "$SX.out"; then
  ok "0237 strnum r1 (control): under the role 10, 10/x.js is feature code and a merge closing nothing is refused"
else
  bad "0237 strnum r1 (control): under the role 10, 10/x.js is feature code and a merge closing nothing is refused" "$(sx_why "$SX.out")"
fi
# r2: the single-parent close's file-by-file Owns test. A declaring squash close of 10/x.js that also adds 010
# lands, because 010 is no role-path file; one that adds 10/y.js undeclared is refused SLH-OWNS-UNDECLARED.
SX="$WORK/sx-r2"; sx_owns_close "$SX" 10 10/x.js 010
if rl_landed "$SX" 010 && ! grep -q 'SLH-OWNS-UNDECLARED' "$SX.out"; then
  ok "0237 strnum r2: under the role 10, a declaring squash close that also adds 010 is not refused for an undeclared role-path file"
else
  bad "0237 strnum r2: under the role 10, a declaring squash close that also adds 010 is not refused for an undeclared role-path file" "$(sx_why "$SX.out")"
fi
SX="$WORK/sx-r2-ctl"; sx_owns_close "$SX" 10 10/x.js 10/y.js
if ! rl_landed "$SX" 10/y.js && grep -q 'SLH-OWNS-UNDECLARED' "$SX.out"; then
  ok "0237 strnum r2 (control): under the role 10, the undeclared 10/y.js is refused SLH-OWNS-UNDECLARED"
else
  bad "0237 strnum r2 (control): under the role 10, the undeclared 10/y.js is refused SLH-OWNS-UNDECLARED" "$(sx_why "$SX.out")"
fi
# r3: pre-commit's attestation test. With an approval required and spec 0001 ACTIVE under the role 10, a
# commit of 010 carries no role-path content and needs no attestation; a commit of 10/x.js does.
if [[ "$ATT_HAVE_SSH" -eq 1 ]]; then
  for SX_F in 010 10/x.js; do
    SX="$WORK/sx-r3-${SX_F%%/*}"; att_fixture "$SX" signer
    jq '.roles = {"src":"10"}' "$SX/.claude/sdd.json" > "$SX/sdd.new" && mv "$SX/sdd.new" "$SX/.claude/sdd.json"
    mkdir -p "$SX/$(dirname "$SX_F")"; printf 'x\n' > "$SX/$SX_F"
    if [[ "$SX_F" == 010 ]]; then
      if att_commit "$SX"; then ok "0237 strnum r3 010: under the role 10, a commit of 010 needs no approval attestation"
      else bad "0237 strnum r3 010: under the role 10, a commit of 010 needs no approval attestation" "$(att_out | grep -oE 'SLH-[A-Z-]+' | sort -u | tr '\n' ' ')"; fi
    else
      if ! att_commit "$SX" && att_out | grep -q 'SLH-ATTEST-MISSING'; then ok "0237 strnum r3 (control): under the role 10, a commit of 10/x.js is refused SLH-ATTEST-MISSING"
      else bad "0237 strnum r3 (control): under the role 10, a commit of 10/x.js is refused SLH-ATTEST-MISSING" "$(att_out | tr '\n' ' ' | cut -c1-200)"; fi
    fi
  done
else
  skip "0237 strnum r3: ssh-keygen is not available, so the attestation fixture cannot be built"
fi
# b: the board. Specs 0002 and 0004 declare the file 1, spec 0003 declares 1.0, each on its remote spec branch,
# and a spec 0006 on the trunk (slug 1) shares its number with a branch spec 0006-1.0 declaring x.js.
SB="$WORK/sx-board"; SB_OK=1; mkdir -p "$SB"
ck_instance "$SB/inst" 2.14.0 || SB_OK=0
bd_bare "$SB/remote.git" && git -C "$SB/inst" remote add origin "$SB/remote.git" || SB_OK=0
bd_cut "$SB/inst" 0002 alpha ACTIVE a@x.test; bd_cut "$SB/inst" 0003 beta ACTIVE b@x.test
bd_cut "$SB/inst" 0004 delta ACTIVE d@x.test; bd_cut "$SB/inst" 0006 1 ACTIVE f@x.test
git -C "$SB/inst" add -A && git -C "$SB/inst" -c core.hooksPath=/dev/null commit -qm "docs: cuts" || SB_OK=0
for SB_S in 0002-alpha:1 0003-beta:1.0 0004-delta:1; do
  git -C "$SB/inst" checkout -q -b "spec/${SB_S%%:*}" main
  bd_owns "$SB/inst" "specs/${SB_S%%:*}.md" "${SB_S#*:}"
  git -C "$SB/inst" add -A && git -C "$SB/inst" -c core.hooksPath=/dev/null commit -qm "feat: ${SB_S%%:*}" || SB_OK=0
done
git -C "$SB/inst" checkout -q -b spec/0006-1.0 main
bd_cut "$SB/inst" 0006 1.0 ACTIVE g@x.test; bd_owns "$SB/inst" specs/0006-1.0.md x.js
git -C "$SB/inst" add -A && git -C "$SB/inst" -c core.hooksPath=/dev/null commit -qm "feat: 0006-1.0" || SB_OK=0
git -C "$SB/inst" checkout -q main
sx_push "$SB/inst" --atomic origin main spec/0002-alpha spec/0003-beta spec/0004-delta spec/0006-1.0 || SB_OK=0
SB_RC=0; bash "$ROOT/scripts/board.sh" --dir "$SB/inst" > "$SB/board.out" 2>&1 || SB_RC=$?
bash "$ROOT/scripts/board.sh" --dir "$SB/inst" --owns 1.0 --spec 0004 > "$SB/owns-10.out" 2>&1 || SB_RC=$?
bash "$ROOT/scripts/board.sh" --dir "$SB/inst" --owns 1 --spec 0004 > "$SB/owns-1.out" 2>&1 || SB_RC=$?
bash "$ROOT/scripts/board.sh" --dir "$SB/inst" --owns x.js --spec 0006 > "$SB/owns-x.out" 2>&1 || SB_RC=$?
bash "$ROOT/scripts/board.sh" --dir "$SB/inst" --owns x.js --spec 0002 > "$SB/owns-x2.out" 2>&1 || SB_RC=$?
if [[ "$SB_OK" -eq 1 && "$SB_RC" -eq 0 ]] && grep -q '^  - overlap: spec 0002-alpha .* and spec 0004-delta .* both declare 1\.' "$SB/board.out"; then
  ok "0237 strnum b1 (control): the board names the overlap of 0002 and 0004, which both declare the file 1"
else
  bad "0237 strnum b1 (control): the board names the overlap of 0002 and 0004, which both declare the file 1" "setup=$SB_OK rc=$SB_RC: $(grep -E 'overlap' "$SB/board.out" | tr '\n' '|' | cut -c1-300)"
fi
if ! grep -qE '^  - overlap: .*spec 0003-beta.* both declare' "$SB/board.out"; then
  ok "0237 strnum b1: the board names no overlap for 0003, whose 1.0 is another file than 1"
else
  bad "0237 strnum b1: the board names no overlap for 0003, whose 1.0 is another file than 1" "$(grep -E 'overlap: .*0003' "$SB/board.out" | tr '\n' '|' | cut -c1-300)"
fi
if grep -qx '  - spec 0003-beta (active), driver b@x.test, branch spec/0003-beta' "$SB/owns-10.out" && ! grep -q 'spec 0002-alpha' "$SB/owns-10.out"; then
  ok "0237 strnum b2: the owns report for 1.0 names 0003 alone, not the specs that declare 1"
else
  bad "0237 strnum b2: the owns report for 1.0 names 0003 alone, not the specs that declare 1" "$(tr '\n' '|' < "$SB/owns-10.out" | cut -c1-300)"
fi
if grep -q '  - spec 0002-alpha (active)' "$SB/owns-1.out" && ! grep -q 'spec 0003-beta' "$SB/owns-1.out"; then
  ok "0237 strnum b2 1: the owns report for 1 names 0002, and not 0003"
else
  bad "0237 strnum b2 1: the owns report for 1 names 0002, and not 0003" "$(tr '\n' '|' < "$SB/owns-1.out" | cut -c1-300)"
fi
if grep -q '  - spec 0006-1.0 (active)' "$SB/owns-x2.out"; then
  ok "0237 strnum b3 (control): the owns report for spec 0002 names the branch spec 0006-1.0, which declares x.js"
else
  bad "0237 strnum b3 (control): the owns report for spec 0002 names the branch spec 0006-1.0, which declares x.js" "$(tr '\n' '|' < "$SB/owns-x2.out" | cut -c1-300)"
fi
if grep -q '  - spec 0006-1.0 (active)' "$SB/owns-x.out"; then
  ok "0237 strnum b3: the owns report for spec 0006 (slug 1) names the branch spec 0006-1.0, which is not itself"
else
  bad "0237 strnum b3: the owns report for spec 0006 (slug 1) names the branch spec 0006-1.0, which is not itself" "$(tr '\n' '|' < "$SB/owns-x.out" | cut -c1-300)"
fi
fi
# <<< SHARD-END strnum-0237

# >>> SHARD-BEGIN audit-list-subst-0233 tier=push cost=1
if shard_region audit-list-subst-0233; then
# NO SUBSTITUTION ON A LIST THAT GROWS WITH THE TRUNK (spec 0233, the validator's ruling). Under bash 3.2 a
# ${VAR//pattern/...} over the commit list cost 2.4 s at 166 commits, 14 s at 332 and 90 s at 664, and it ran at
# every push before the walk. The variables that hold the commit list, the record join, or a list of chores, specs,
# window commits or declarations the trunk lengthens are read here by name in the audit's own bytes; a pattern
# substitution on any of them is refused. A static reading, so a busy runner cannot move it.
AL_VARS="AUDIT_LIST AUDIT_WALK PRIOR_DONE CHORES_NOW CHORES_AT_C MRG_DONE_P1 MRG_DONE_P2 MRG_DONE_C LIN_P1_CLOSED LIN_C_CLOSED LIN_P1_DONE LIN_C_DONE OV_DONE OV_DECL STATUS_TEXT STATUS_TEXT_C PRIOR_STATUS LIN_NEW LIN_OLD"
AL_HITS=""
for AL_V in $AL_VARS; do
  AL_L="$(grep -nE "[$][{]$AL_V/" "$SCRIPTS/trunk-audit.sh" | grep -vE '^[0-9]+:[[:space:]]*#' | cut -d: -f1 | tr '\n' ' ')"
  [[ -z "$AL_L" ]] || AL_HITS="$AL_HITS $AL_V at $AL_L;"
done
if [[ -z "$AL_HITS" ]]; then ok "0233 list substitution: no pattern substitution on a list the trunk lengthens ($(printf '%s\n' $AL_VARS | grep -c .) names read)"
else bad "0233 list substitution: no pattern substitution on a list the trunk lengthens" "$AL_HITS"; fi
fi
# <<< SHARD-END audit-list-subst-0233

# FIX ROUND 3 (spec 0237, the validator's C35): the audit's git reads whose failure was discarded.
# Each case: a PATH shim around the same git that fails (exit 128) only the named call while G37_FAIL is set,
# so a failed read is told from an absent answer. Helpers here, outside the regions, so each region runs alone.
g37_shim() { # g37_shim <bin dir> <case pattern> [<nth>]: a git failing only the matching call (only the nth one when given) while G37_FAIL is set
  mkdir -p "$1"
  printf '#!/bin/sh\ncase "$*" in %s)\n  if [ -n "$G37_FAIL" ]; then\n    if [ -n "%s" ]; then n=$(( $(cat "%s/count" 2>/dev/null || echo 0) + 1 )); echo "$n" > "%s/count"; [ "$n" -ne "%s" ] || { echo "fatal: unable to read (the shim)" >&2; exit 128; }\n    else echo "fatal: unable to read (the shim)" >&2; exit 128; fi\n  fi ;;\nesac\nexec "%s" "$@"\n' \
    "$2" "${3:-}" "$1" "$1" "${3:-0}" "$(command -v git)" > "$1/git"
  chmod +x "$1/git"
}
g37_exec() { # g37_exec <bin dir>: <bin>/exec, git's exec path with its git replaced by the shim, for GIT_EXEC_PATH: git puts
  # its exec path first on a hook's PATH, and the git there would bypass a shim found on PATH alone
  local f; mkdir -p "$1/exec"
  for f in "$(git --exec-path)"/*; do [[ "${f##*/}" == git ]] || ln -s "$f" "$1/exec/${f##*/}"; done
  cp "$1/git" "$1/exec/git"
}
g37_inst() { # g37_inst <dir>: a stamped trunk whose merge of docs-x also edits docs/n.md outside any conflict (the leg's F1 fixture)
  local d="$1"; git_init "$d"
  mkdir -p "$d/src" "$d/docs" "$d/specs" "$d/.claude"
  printf '{"trunk":"main","roles":{"src":"src"},"gate_command":"","scaffolded":true,"plugin":{"version":"2.17.0"}}\n' > "$d/.claude/sdd.json"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  printf 'a\n' > "$d/src/a.js"; printf 'n\n' > "$d/docs/n.md"; printf 'a\n' > "$d/docs/a.md"
  git -C "$d" add -A && git -C "$d" -c core.hooksPath=/dev/null commit -qm stamp
  git -C "$d" checkout -qb docs-x; printf 'b\n' >> "$d/docs/a.md"; git -C "$d" -c core.hooksPath=/dev/null commit -qam "docs x"
  git -C "$d" checkout -q main
  git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit docs-x >/dev/null 2>&1
  printf 'an edit no parent asked for\n' >> "$d/docs/n.md"; git -C "$d" add docs/n.md
  git -C "$d" -c core.hooksPath=/dev/null commit -qm "merge docs-x"
}
g37_run() { # g37_run <bin|-> <dir> [audit args...]: the audit as pre-push runs it for a one-merge push, under the shim's PATH unless -; G37_OUT, G37_RC
  local b="$1" d="$2" tip; shift 2; tip="$(git -C "$d" rev-parse main)"
  if [[ "$b" == - ]]; then G37_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$d" --until "$tip" --config-from "$tip" --remote-tip "$tip~1" "$@" 2>&1)"; G37_RC=$?
  else G37_OUT="$(PATH="$b:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$d" --until "$tip" --config-from "$tip" --remote-tip "$tip~1" "$@" 2>&1)"; G37_RC=$?; fi
}
g37_rec() { grep -c " $(git -C "$1" rev-parse main) c$" "$1/.git/setlist/audit-record" 2>/dev/null; }

# Copies of shard 09's push fixture (defined inside its region attest-push-arm, so not callable when that region is
# skipped), under their own names; the bytes otherwise as shard 09 has them.
g37_att_push_fixture() { # g37_att_push_fixture <dir> <custody|off>
  local d="$1" custody="$2"
  att_fixture "$d" "$custody"
  # THE ROLE-PATH WORK IS COMMITTED ON THE SPEC BRANCH AND NEVER ON main, and
  # the ordering here is a correction rather than a preference. The first cut
  # committed the staged work before branching, so main carried feature code
  # that arrived through no closed spec, and the TRUNK AUDIT refused every
  # push in this block: the control, the docs-only case and the off case all
  # went red against bytes that have no approval arm at all. A refusal for the
  # wrong reason is indistinguishable from the refusal under test, and it was
  # the CONTROL going red on the pre-feature tree that said so.
  # `git checkout -b` carries the index across, so the work follows the branch.
  mkdir -p "$d/.claude/hooks"
  cp "$ROOT/templates/git-hooks/pre-push" "$d/.githooks/pre-push"
  cp "$ROOT/scripts/trunk-audit.sh" "$d/.claude/hooks/trunk-audit.sh"
  chmod +x "$d/.githooks/pre-push"
  git init -q --bare "$d-rem.git"
  git -C "$d" remote add origin "$d-rem.git"
  # The remote is SEEDED so it is not empty: on an empty remote every pushed
  # ref is a trunk candidate and is audited, so these cases would be refused
  # for a reason that has nothing to do with approval. The fixture models the
  # real scenario rather than the convenient one.
  git -C "$d" -c core.hooksPath=/dev/null push -q origin main:refs/heads/main >/dev/null 2>&1
  git -C "$d-rem.git" symbolic-ref HEAD refs/heads/main >/dev/null 2>&1
  git -C "$d" fetch -q origin >/dev/null 2>&1
  git -C "$d" checkout -q -b spec/0001-thing
  git -C "$d" -c core.hooksPath=/dev/null commit -qm "work, hooks bypassed" >/dev/null 2>&1
  # THE PREMISE THIS BLOCK RESTS ON, asserted per fixture rather than once:
  # main must carry NO role-path content, or the trunk audit refuses every
  # push here for a reason that is not approval.
  if git -C "$d" ls-tree -r --name-only main 2>/dev/null | grep -q "^src/"; then
    bad "attest push fixture: main carries no role-path content ($d)" \
        "the trunk audit will refuse every push in this block for a reason that is not approval"
  fi
}
g37_att_push() { git -C "$1" push -q origin spec/0001-thing >"$WORK/g37-att-push-out" 2>&1; }
g37_att_push_out() { cat "$WORK/g37-att-push-out" 2>/dev/null; }
# The work commit is made on the spec branch with hooks bypassed, so the range
# this push publishes carries role-path content that pre-commit never saw.
g37_att_push_work() { # g37_att_push_work <dir>
  printf 'more work\n' > "$1/src/MORE.txt"
  git -C "$1" add -A >/dev/null 2>&1
  git -C "$1" -c core.hooksPath=/dev/null commit -qm "unapproved build, hooks bypassed" >/dev/null 2>&1
}
# >>> SHARD-BEGIN audit-read-0237 tier=push cost=11
if shard_region audit-read-0237; then
# ROW 1 (trunk-audit.sh, the merge-edit arm, the leg's F1): the files the merge changed against the clean merge of its
# parents, read with the status discarded. A failed read must print the named line and leave the merge unrecorded.
# The read is asked a second time when its first answer fails, so the shim fails the first two calls and no later arm's.
G37B="$WORK/g37-bin-diff"; g37_shim "$G37B" '*"diff-tree --always --stdin -r -z --no-renames"*' 2; sed 's/-ne "2"/-gt "2"/' "$G37B/git" > "$G37B/git.2"; cat "$G37B/git.2" > "$G37B/git"
G37="$WORK/g37-r1"; g37_inst "$G37"; cp -R "$G37" "$G37-c"; cp -R "$G37" "$G37-s"
g37_run - "$G37-c" --record
if grep -q 'SLH-MERGE-EDIT-OUTSIDE-CONFLICT.*docs/n.md' <<< "$G37_OUT" && [[ "$(g37_rec "$G37-c")" == 0 ]]; then
  ok "0237 r3 row 1 (control): the merge-edit arm names docs/n.md and the merge is not recorded clean"
else bad "0237 r3 row 1 (control): the merge-edit arm names docs/n.md and the merge is not recorded clean" "$(grep -E 'MERGE-EDIT|audited' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
G37_FAIL= g37_run "$G37B" "$G37-s" --record
if grep -q 'SLH-MERGE-EDIT-OUTSIDE-CONFLICT.*docs/n.md' <<< "$G37_OUT"; then ok "0237 r3 row 1 (control): the shim, not failing, changes nothing"
else bad "0237 r3 row 1 (control): the shim, not failing, changes nothing" "$(grep -E 'MERGE-EDIT|audited' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
G37_FAIL=1 g37_run "$G37B" "$G37" --record
if [[ "$G37_RC" -eq 0 ]] && grep -q 'SLH-MERGE-EDIT-OUTSIDE-CONFLICT\] git could not list the files' <<< "$G37_OUT" && [[ "$(g37_rec "$G37")" == 0 ]]; then
  ok "0237 r3 row 1: a failed read of the merge's changed files is reported by name, the exit status unchanged, and the merge is not recorded clean"
else bad "0237 r3 row 1: a failed read of the merge's changed files is reported by name, the exit status unchanged, and the merge is not recorded clean" "rc $G37_RC; recorded clean: $(g37_rec "$G37"); $(grep -E 'MERGE-EDIT|audited' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
G37_FAIL= g37_run "$G37B" "$G37" --record
if grep -q 'SLH-MERGE-EDIT-OUTSIDE-CONFLICT.*docs/n.md' <<< "$G37_OUT"; then ok "0237 r3 row 1: the next push, the same git now working, still names docs/n.md"
else bad "0237 r3 row 1: the next push, the same git now working, still names docs/n.md" "$(grep since: <<< "$G37_OUT")"; fi

# ROW 4 (trunk-audit.sh, the record key's config read): git config --get-regexp exits 1 when no setting matches, an
# answer; any other status is a read that failed, and the key it built described no configuration. The global and
# system files are set aside for these runs (a host whose own configuration sets a diff or merge key never reads
# exit 1), so "no setting" is this repository's own answer.
G37B="$WORK/g37-bin-cfg"; g37_shim "$G37B" '*"config --get-regexp"*'
G37="$WORK/g37-r4"; git_init "$G37"; mkdir -p "$G37/docs" "$G37/.claude" "$G37/specs"
printf '{"trunk":"main","roles":{"src":"src"},"gate_command":"","scaffolded":true,"plugin":{"version":"2.17.0"}}\n' > "$G37/.claude/sdd.json"
printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$G37/specs/STATUS.md"; printf 'n\n' > "$G37/docs/n.md"
git -C "$G37" add -A && git -C "$G37" -c core.hooksPath=/dev/null commit -qm stamp
printf 'm\n' >> "$G37/docs/n.md"; git -C "$G37" -c core.hooksPath=/dev/null commit -qam "docs"
G37_FAIL= GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 g37_run "$G37B" "$G37" --record; G37_R0="$(g37_rec "$G37")"
G37_FAIL= GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 g37_run "$G37B" "$G37" --record
if [[ "$G37_R0" == 1 ]] && grep -q '(1 replayed from this clone' <<< "$G37_OUT"; then
  ok "0237 r3 row 4 (control): with no diff or merge setting (git config exits 1) the record is used, 1 replayed as before"
else bad "0237 r3 row 4 (control): with no diff or merge setting (git config exits 1) the record is used, 1 replayed as before" "recorded $G37_R0; $(grep since: <<< "$G37_OUT")"; fi
git -C "$G37" config diff.renames false
G37_FAIL=1 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 g37_run "$G37B" "$G37" --record
if [[ "$G37_RC" -eq 0 ]] && ! grep -q 'replayed from this clone' <<< "$G37_OUT" && grep -q 'audited 1 commits' <<< "$G37_OUT"; then
  ok "0237 r3 row 4: a config read that failed leaves the record unused, so the commit is judged and none replayed"
else bad "0237 r3 row 4: a config read that failed leaves the record unused, so the commit is judged and none replayed" "rc $G37_RC; $(grep -E 'since:|audited' <<< "$G37_OUT" | tr '\n' ' ')"; fi

# ROW 2 (trunk-audit.sh, the remote tip): rev-parse --verify --quiet exits 1 for a tip this clone lacks, an answer
# (no floor); any other status is a read that failed. The fixture: a direct src commit X on the trunk, then the
# baseline declared at X (so the frame alone skips X), pushed over the remote tip R below X. The floor walks from R.
G37="$WORK/g37-r2"; git_init "$G37"; mkdir -p "$G37/docs" "$G37/.claude" "$G37/specs" "$G37/src"
printf '{"trunk":"main","roles":{"src":"src"},"gate_command":"","scaffolded":true,"plugin":{"version":"2.17.0"}}\n' > "$G37/.claude/sdd.json"
printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$G37/specs/STATUS.md"; printf 'n\n' > "$G37/docs/n.md"
git -C "$G37" add -A && git -C "$G37" -c core.hooksPath=/dev/null commit -qm stamp
printf 'r\n' >> "$G37/docs/n.md"; git -C "$G37" -c core.hooksPath=/dev/null commit -qam "docs r"; G37_RT="$(git -C "$G37" rev-parse HEAD)"
printf 'x\n' > "$G37/src/x.js"; git -C "$G37" add -A && git -C "$G37" -c core.hooksPath=/dev/null commit -qm "feat: direct"; G37_X="$(git -C "$G37" rev-parse HEAD)"
jq --arg b "$G37_X" '.audit = {"baseline": $b}' "$G37/.claude/sdd.json" > "$G37/s.new" && mv "$G37/s.new" "$G37/.claude/sdd.json"
git -C "$G37" add .claude/sdd.json && git -C "$G37" -c core.hooksPath=/dev/null commit -qm "chore: record audit.baseline"
G37_T="$(git -C "$G37" rev-parse HEAD)"
G37B="$WORK/g37-bin-rt"; g37_shim "$G37B" "*\"rev-parse --verify --quiet $G37_RT^{commit}\"*"
g37_rt() { G37_OUT="$(PATH="$G37B:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$G37" --until "$G37_T" --config-from "$G37_T" --remote-tip "$1" 2>&1)"; G37_RC=$?; }
G37_FAIL= g37_rt "$G37_RT"
if [[ "$G37_RC" -eq 1 ]] && grep -q 'SLH-DIRECT-COMMIT' <<< "$G37_OUT"; then ok "0237 r3 row 2 (control): the floor walks from the remote tip below the declared frame and refuses the direct commit"
else bad "0237 r3 row 2 (control): the floor walks from the remote tip below the declared frame and refuses the direct commit" "rc $G37_RC; $(grep -E 'since:|VIOLATION|audited' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
G37_FAIL= g37_rt 1234567890123456789012345678901234567890
if [[ "$G37_RC" -eq 0 ]] && grep -q 'row F3' <<< "$G37_OUT"; then ok "0237 r3 row 2 (control): a remote tip this clone lacks (rev-parse exits 1) gives no floor, as it does today"
else bad "0237 r3 row 2 (control): a remote tip this clone lacks (rev-parse exits 1) gives no floor, as it does today" "rc $G37_RC; $(grep -E 'since:|VIOLATION|audited|trunk-audit' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
G37_FAIL=1 g37_rt "$G37_RT"
if [[ "$G37_RC" -eq 2 ]] && grep -q 'SLH-BASELINE-UNRESOLVED' <<< "$G37_OUT"; then ok "0237 r3 row 2: a remote tip git could not read refuses by name, never a walk without its floor"
else bad "0237 r3 row 2: a remote tip git could not read refuses by name, never a walk without its floor" "rc $G37_RC; $(grep -E 'since:|VIOLATION|audited|trunk-audit' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi

# ROW 3 (trunk-audit.sh, the frame at the tip): the tip read again with its status discarded. The fixture: a branch
# forked before the baseline with the trunk merged into it (the frame at the tip), and a remote tip AHEAD of it, so
# the merge-base is the tip itself and the refusal stands. The same argv is read twice before this one (the --until
# check and the frame reader), so the shim fails the third.
G37="$WORK/g37-r3"; git_init "$G37"; mkdir -p "$G37/docs" "$G37/.claude" "$G37/specs" "$G37/src"
printf '{"trunk":"main","roles":{"src":"src"},"gate_command":"","scaffolded":true,"plugin":{"version":"2.17.0"}}\n' > "$G37/.claude/sdd.json"
printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$G37/specs/STATUS.md"; printf 'n\n' > "$G37/docs/n.md"
git -C "$G37" add -A && git -C "$G37" -c core.hooksPath=/dev/null commit -qm stamp; G37_FORK="$(git -C "$G37" rev-parse HEAD)"
printf 'notes\n' > "$G37/NOTES.md"; git -C "$G37" add -A && git -C "$G37" -c core.hooksPath=/dev/null commit -qm "docs: notes"; G37_BL="$(git -C "$G37" rev-parse HEAD)"
jq --arg b "$G37_BL" '.audit = {"baseline": $b}' "$G37/.claude/sdd.json" > "$G37/s.new" && mv "$G37/s.new" "$G37/.claude/sdd.json"
git -C "$G37" add .claude/sdd.json && git -C "$G37" -c core.hooksPath=/dev/null commit -qm "chore: record audit.baseline"
git -C "$G37" checkout -qb x "$G37_FORK"; printf 'evil\n' > "$G37/src/evil.js"
git -C "$G37" add -A && git -C "$G37" -c core.hooksPath=/dev/null commit -qm "feat: evil"
git -C "$G37" -c core.hooksPath=/dev/null merge -q --no-ff -m "Merge main into x" main >/dev/null 2>&1
G37_AHEAD="$(git -C "$G37" commit-tree "x^{tree}" -p x -m ahead)"
G37B="$WORK/g37-bin-tip"; g37_shim "$G37B" '*"rev-parse --verify --quiet x^{commit}"*' 3
g37_tip() { : > "$G37B/count"; G37_OUT="$(PATH="$G37B:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$G37" --until x --remote-tip "$G37_AHEAD" 2>&1)"; G37_RC=$?; }
G37_FAIL= g37_tip
if [[ "$G37_RC" -eq 2 ]] && grep -q 'SLH-BASELINE-AT-TIP' <<< "$G37_OUT"; then ok "0237 r3 row 3 (control): a remote tip ahead of the pushed tip leaves the frame's refusal standing"
else bad "0237 r3 row 3 (control): a remote tip ahead of the pushed tip leaves the frame's refusal standing" "rc $G37_RC; $(grep -E 'since:|audited|trunk-audit|nothing' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
G37_FAIL=1 g37_tip
if [[ "$G37_RC" -eq 2 ]] && grep -qE 'SLH-AUDIT-GIT-FAILED|SLH-BASELINE-AT-TIP' <<< "$G37_OUT" && ! grep -q 'nothing to audit' <<< "$G37_OUT"; then
  ok "0237 r3 row 3: the tip read failing refuses by name, never an empty walk read as nothing to audit"
else bad "0237 r3 row 3: the tip read failing refuses by name, never an empty walk read as nothing to audit" "rc $G37_RC; calls $(cat "$G37B/count" 2>/dev/null); $(grep -E 'since:|audited|trunk-audit|nothing' <<< "$G37_OUT" | tr '\n' ' ' | cut -c1-300)"; fi
fi
# <<< SHARD-END audit-read-0237

# FIX ROUND 3 (spec 0237, the validator's C35): the hook library's git reads whose failure was discarded.
# Each case drives a real hook through a PATH shim that fails only the named git call while G37_FAIL is set, with
# git's exec path pointed through the shim (g37_exec), since a hook runs with that path first. The fixtures are
# shard 08's gh_fixture, shard 09's att_fixture and att_sign, the push fixture copied above, and shard 26's t26_base.
# >>> SHARD-BEGIN lib-read-0237 tier=slow cost=31
if shard_region lib-read-0237; then
# ROW lib 1062 (slh_trunk): whether the repository has local branches, read with its status discarded. A trunk
# that names no local branch refuses SLH-TRUNK-NOT-A-BRANCH once branches exist; a FAILED listing read as none.
G37B="$WORK/g37-bin-fer"; g37_shim "$G37B" '*"for-each-ref --count=1 refs/heads"*'; g37_exec "$G37B"
for G37_K in work fail; do
  G37="$WORK/g37-l1-$G37_K"; gh_fixture "$G37" no develop
  if [[ "$G37_K" == work ]]; then G37_FAIL= GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" git -C "$G37" merge -q --no-ff -m "merge spec" spec/0001-thing > "$G37.out" 2>&1
  else G37_FAIL=1 GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" git -C "$G37" merge -q --no-ff -m "merge spec" spec/0001-thing > "$G37.out" 2>&1; fi
  if [[ "$G37_K" == work ]]; then
    if ! gh_landed "$G37" && grep -q 'SLH-TRUNK-NOT-A-BRANCH' "$G37.out"; then ok "0237 r3 lib 1062 (control): a trunk that names no local branch refuses SLH-TRUNK-NOT-A-BRANCH"
    else bad "0237 r3 lib 1062 (control): a trunk that names no local branch refuses SLH-TRUNK-NOT-A-BRANCH" "$(grep -oE 'SLH-[A-Z-]+' "$G37.out" | sort -u | tr '\n' ' ')"; fi
  else
    if ! gh_landed "$G37" && grep -q 'SLH-AUDIT-GIT-FAILED' "$G37.out"; then ok "0237 r3 lib 1062: a branch listing that failed refuses by name, never the unborn allowance"
    else bad "0237 r3 lib 1062: a branch listing that failed refuses by name, never the unborn allowance" "landed: $(gh_landed "$G37" && echo yes || echo no); $(grep -oE 'SLH-[A-Z-]+' "$G37.out" | sort -u | tr '\n' ' ')"; fi
  fi
done
# its control: an unborn repository keeps the allowance (no branch yet, the listing answers empty)
G37="$WORK/g37-l1-unborn"; mkdir -p "$G37/.claude" "$G37/.githooks" "$G37/src"; git -C "$G37" init -q; git -C "$G37" symbolic-ref HEAD refs/heads/main
git -C "$G37" config user.email tests@example.invalid; git -C "$G37" config user.name "Setlist Tests"; git -C "$G37" config commit.gpgsign false # git_init makes a first commit; this one stays unborn
printf '{"trunk":"develop","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$G37/.claude/sdd.json"
cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$G37/.githooks/"
chmod +x "$G37/.githooks/pre-commit" "$G37/.githooks/pre-merge-commit"; git -C "$G37" config core.hooksPath .githooks
printf 'readme\n' > "$G37/README.md"; git -C "$G37" add -A
if G37_FAIL= GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" git -C "$G37" commit -qm first > "$G37.out" 2>&1; then ok "0237 r3 lib 1062 (control): an unborn repository keeps its allowance, the first commit lands"
else bad "0237 r3 lib 1062 (control): an unborn repository keeps its allowance, the first commit lands" "$(grep -oE 'SLH-[A-Z-]+' "$G37.out" | sort -u | tr '\n' ' ')"; fi

# ROW lib 1145 with 1151 (slh_canonical_branch): the stored spelling of a branch, read with git's status lost in a
# pipe. A trunk recorded as MAIN on a case-insensitive filesystem reduces to main; a failed listing left MAIN, so
# HEAD (main) read as not on the trunk and the merge hook allowed an unclosed spec onto the trunk.
G37B="$WORK/g37-bin-canon"; g37_shim "$G37B" '*"for-each-ref --format=%(refname:lstrip=2) refs/heads/"*'; g37_exec "$G37B"
G37="$WORK/g37-l2-probe"; gh_fixture "$G37" no MAIN
if ! git -C "$G37" show-ref --verify --quiet refs/heads/MAIN 2>/dev/null; then
  skip "0237 r3 lib 1145/1151: SKIPPED BY NAME, refs/heads/MAIN does not resolve here (a case-sensitive filesystem), so a case-variant trunk is refused before the stored spelling is read"
else
  for G37_K in work fail; do
    G37="$WORK/g37-l2-$G37_K"; gh_fixture "$G37" no MAIN
    if [[ "$G37_K" == work ]]; then G37_FAIL= GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" git -C "$G37" merge -q --no-ff -m "merge spec" spec/0001-thing > "$G37.out" 2>&1
    else G37_FAIL=1 GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" git -C "$G37" merge -q --no-ff -m "merge spec" spec/0001-thing > "$G37.out" 2>&1; fi
    if [[ "$G37_K" == work ]]; then
      if ! gh_landed "$G37"; then ok "0237 r3 lib 1145/1151 (control): a trunk recorded as MAIN gates the merge onto main, the unclosed spec refused"
      else bad "0237 r3 lib 1145/1151 (control): a trunk recorded as MAIN gates the merge onto main, the unclosed spec refused" "$(grep -oE 'SLH-[A-Z-]+' "$G37.out" | sort -u | tr '\n' ' ')"; fi
    else
      if ! gh_landed "$G37" && grep -q 'SLH-AUDIT-GIT-FAILED' "$G37.out"; then ok "0237 r3 lib 1145/1151: a branch listing that failed refuses by name, never a trunk read as another branch"
      else bad "0237 r3 lib 1145/1151: a branch listing that failed refuses by name, never a trunk read as another branch" "landed: $(gh_landed "$G37" && echo yes || echo no); $(grep -oE 'SLH-[A-Z-]+' "$G37.out" | sort -u | tr '\n' ' ')"; fi
    fi
  done
fi

# ROWS lib 1803, 1840, 1848 (slh_attest_walk, the push-time approval check): the files of each pushed commit, the
# inventory at the tip and the spec files at the tip, each read with its failure discarded. Control: an APPROVED
# branch pushes as today. Red: the same push with the one read failing must refuse and name what it could not read.
if [[ "$ATT_HAVE_SSH" -eq 1 ]]; then
  G37="$WORK/g37-l3-ctl"; g37_att_push_fixture "$G37" signer; att_sign "$G37"
  git -C "$G37" add -A >/dev/null 2>&1; git -C "$G37" -c core.hooksPath=/dev/null commit -qm attest >/dev/null 2>&1; g37_att_push_work "$G37"
  G37B="$WORK/g37-bin-att-ctl"; g37_shim "$G37B" '*"no call matches this"*'; g37_exec "$G37B"
  if G37_FAIL=1 GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" g37_att_push "$G37"; then ok "0237 r3 lib attest (control): an APPROVED branch pushes, through the shim"
  else bad "0237 r3 lib attest (control): an APPROVED branch pushes, through the shim" "$(g37_att_push_out | grep -oE 'SLH-[A-Z-]+' | sort -u | tr '\n' ' ')"; fi
  for G37_K in 1803 1840 1848; do
    case "$G37_K" in
      1803) G37_P='*"show --root --ignore-submodules=none --name-only -z --format=%H --no-ext-diff --cc"*'; G37_W="the files of a pushed commit" ;;
      1840) G37_P='*"show "*":specs/STATUS.md"*'; G37_W="the inventory at the pushed tip" ;;
      1848) G37_P='*"ls-tree -r -z --name-only "*" -- specs/"*'; G37_W="the spec files at the pushed tip" ;;
    esac
    G37="$WORK/g37-l3-$G37_K"; g37_att_push_fixture "$G37" signer; att_sign "$G37"
    git -C "$G37" add -A >/dev/null 2>&1; git -C "$G37" -c core.hooksPath=/dev/null commit -qm attest >/dev/null 2>&1; g37_att_push_work "$G37"
    G37B="$WORK/g37-bin-att-$G37_K"; g37_shim "$G37B" "$G37_P"; g37_exec "$G37B"
    if ! G37_FAIL=1 GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" g37_att_push "$G37" && g37_att_push_out | grep -qE 'SLH-AUDIT-GIT-FAILED|SLH-ATTEST-UNVERIFIABLE'; then
      ok "0237 r3 lib $G37_K: the approval check refuses by name when git could not read $G37_W"
    else bad "0237 r3 lib $G37_K: the approval check refuses by name when git could not read $G37_W" "$(g37_att_push_out | grep -oE 'SLH-[A-Z-]+' | sort -u | tr '\n' ' ')"; fi
  done
else
  skip "0237 r3 lib 1803/1840/1848: SKIPPED BY NAME, ssh-keygen -Y sign is not available here, so no approval can be signed"
fi

# ROW lib 2589 (slh_claim_stamp): where a branch forks from the trunk, read by merge-base --all with its status
# discarded. A branch that wrote its stamp down below 2.15 is dated by its fork point (row C4) and refused
# SLH-CLAIM-NOT-ON-TRUNK; a FAILED merge-base read as "no fork point" gave the dated exemption.
G37_T26="$WORK/g37-t26-base"
if t26_base "$G37_T26"; then
  g37_t26() { # g37_t26 <name>: T26_D, a copy of the base and its remote
    T26_D="$WORK/g37-t26-$1"; cp -R "$G37_T26" "$T26_D" && cp -R "$G37_T26.git" "$T26_D.git" && git -C "$T26_D" remote set-url origin "$T26_D.git"; }
  G37B="$WORK/g37-bin-mb"; g37_shim "$G37B" '*"merge-base --all"*'; g37_exec "$G37B"
  for G37_K in work fail; do
    g37_t26 "c4-$G37_K"; t26_spec_branch; t26_sdd "$T26_D" '.plugin.version = "2.10.0"'; t26_c "$T26_D" "the stamp written down on the branch"
    if [[ "$G37_K" == work ]]; then G37_FAIL= GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" t26_push -q origin spec/0042-t26
      if [[ "$T26_RC" -ne 0 ]] && t26_has '[SLH-CLAIM-NOT-ON-TRUNK]'; then ok "0237 r3 lib 2589 (control): a branch that wrote its stamp down is dated by its fork point and refused SLH-CLAIM-NOT-ON-TRUNK"
      else bad "0237 r3 lib 2589 (control): a branch that wrote its stamp down is dated by its fork point and refused SLH-CLAIM-NOT-ON-TRUNK" "rc $T26_RC: $(grep -oE 'SLH-[A-Z-]+' <<< "$T26_OUT" | sort -u | tr '\n' ' ')"; fi
    else G37_FAIL=1 GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" t26_push -q origin spec/0042-t26
      if [[ "$T26_RC" -ne 0 ]] && t26_has 'SLH-AUDIT-GIT-FAILED'; then ok "0237 r3 lib 2589: a fork point git could not compute refuses by name, never the dated exemption"
      else bad "0237 r3 lib 2589: a fork point git could not compute refuses by name, never the dated exemption" "rc $T26_RC: $(grep -oE 'SLH-[A-Z-]+' <<< "$T26_OUT" | sort -u | tr '\n' ' ')"; fi
    fi
  done
  # its control: merge-base --all exits 1 for a branch with no history in common, an answer: the tip's own date
  g37_t26 c5-orphan; git -C "$T26_D" checkout -q --orphan spec/0043-t26; t26_sdd "$T26_D" '.plugin.version = "2.10.0"'
  mkdir -p "$T26_D/specs"; printf '# Spec\n' > "$T26_D/specs/0043-t26.md"; t26_c "$T26_D" "an unrelated history, an old stamp"
  G37_FAIL= GIT_EXEC_PATH="$G37B/exec" PATH="$G37B:$PATH" t26_push -q origin spec/0043-t26
  if [[ "$T26_RC" -eq 0 ]] && ! t26_has 'SLH-CLAIM'; then ok "0237 r3 lib 2589 (control): no fork point (merge-base exits 1) keeps the tip's own date, as today"
  else bad "0237 r3 lib 2589 (control): no fork point (merge-base exits 1) keeps the tip's own date, as today" "rc $T26_RC: $(grep -oE 'SLH-[A-Z-]+' <<< "$T26_OUT" | sort -u | tr '\n' ' ')"; fi
else bad "0237 r3 lib 2589: fixture" "t26_base did not build"; fi
fi
# <<< SHARD-END lib-read-0237

# >>> SHARD-BEGIN scan-linear-0237 tier=slow cost=320
if shard_region scan-linear-0237; then
# THE SCAN READS A LINE IN TIME LINEAR IN ITS LENGTH (spec 0237, fix round 4; F4 of leg 5). Both rules of
# SLH_SHAPED_AWK retried a match from every offset of a run with no delimiter, so a one-line base64url or hex
# file stalled the commit (a 1 MB line did not finish in 300 s through pre-commit). Each shape below is 1 MB
# (the key 200 KB) and must return inside the bound, with the class the old program decided.
S37_W="$WORK/scan-linear-0237"; mkdir -p "$S37_W"
s37_scan() { # s37_scan <file> -> S37_OUT (the class) and S37_RC; S37_RC=124 when the bound passed
  local p n=0
  ( bash -c '. "$1"; slh_shaped_class "+$(cat "$2")"' _ "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$1" > "$1.out" 2>/dev/null; echo "$?" > "$1.rc" ) & p=$!
  while kill -0 "$p" 2>/dev/null && [ "$n" -lt 600 ]; do sleep 0.1; n=$((n + 1)); done
  if kill -0 "$p" 2>/dev/null; then pkill -P "$p" 2>/dev/null; kill "$p" 2>/dev/null; wait "$p" 2>/dev/null; S37_RC=124; S37_OUT=""; return; fi
  wait "$p"; S37_RC="$(cat "$1.rc")"; S37_OUT="$(cat "$1.out")"
}
s37_run() { head -c "$1" /dev/zero | tr '\0' 'x'; }
s37_run 1000000 > "$S37_W/one"; echo >> "$S37_W/one"
{ s37_run 999999; printf '=\n'; } > "$S37_W/eq-end"
{ printf '://'; s37_run 999997; echo; } > "$S37_W/url-start"
{ for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do s37_run 65535; printf ':'; done; s37_run 16960; echo; } > "$S37_W/op-64k"
{ s37_run 200000; printf '_api_key=Zx9QwErTyUiOp1234aSdF\n'; } > "$S37_W/key-named"
{ s37_run 200000; printf '_colour=Zx9QwErTyUiOp1234aSdF\n'; } > "$S37_W/key-plain"
# THE DENSE SHAPES (the validator C44, item 4e): a line that carries an operator, a key or a "://" every few
# bytes, which the split rules of 4fdc03c3 still read in time that grew with the square of the line. Each is
# 1 MB, with the class the old program (7e4a8b41) decides for the same shape at 3 KB in the differential. The
# region stops at its first exceeded bound, so a red reading costs one bound and not one per shape.
# THE PART SHAPES (spec 0246, fix round 2, the validator C14): a key and a slash, a dot-slash or a dotted name every
# few bytes, so a reference arm would pass at every start; the part reading answers them in the same backward pass.
# The class each wants is what ae6c62f9 decides for the same shape at 3 KB.
# THE 0248 SHAPES (spec 0248, the time ceiling): a typed declaration, a subscript, a username carrying at signs, a dotted
# reference ending in a carriage return (awk reads the \r of the unit as one) and a value with no digit, every few
# bytes, each read by a new arm through a cache moved forward only. Each wants no class, as 6de1e229 decides at 3 KB.
# THE 0259 SHAPES (spec 0259): a quoted name and a comma, an accessor block, an array size, a triple quote, a type
# with a comma inside angle brackets, a Go list of names, an environment suffix on a key, and the parts and names the
# wrong-refusal rules pass, every few bytes. Each wants no class, as the new program decides at 3 KB.
# THE 0274 SHAPES (spec 0274): a list whose first value holds an escaped quote, alone, beside an open bracket, or closed
# and opened again. Where a bracket or a raw string hides every later comma, a list would read to the end of the line;
# no text is read by two lists of a line.
s37_rep() { awk -v u="$1" -v n="$2" 'BEGIN { s = u; while (length(s) * 2 <= n) s = s s; while (length(s) + length(u) <= n) s = s u; printf "%s", s }'; }
S37_DENSE='token-eq|token=|1|
password-colon|password:|1|
token-quote|token="|1|
url-colon-at|a://b:|0|@
json|{"id":123,"name":"abc","password":null},|1|
query|&access_token=abc|1|
plain-eq-key|a=|1|
js-key|var a=b.c(d,e);if(f==g){h.i=j;k={l:m,n:o};}|1|
part-slash|a_token=/bbbbbbbb|1|
part-dotslash|a_token:./bbbbbbbb|1|
part-dotted|token=a.b|1|
part-literal|a_token=/abcdefghij5klmnopqrst|0|
part-one|token=|1|.b
part-quoted|a_token="/bbbbbbbb"|1|
type-go|token string = abc |1|
type-colon|api_key: string = abc |1|
subscript|x["token"] = abc |1|
url-user-at|x://a@a@a/|1|
dotted-cr|token=a.b\r |1|
no-digit|password=abcdefghijklmnopqrst |1|
type-comma|token: abc, |1|
go-noblank|token ab=|1|
url-user-slash|x://a@b:c/d@|1|
quoted-comma|("api_key", "ab|1|
map-comma|"token", x, |1|
accessor|token { get; set; } = |1|
subscript-size|password[64] = |1|
c-array|char token[] = |1|
triple|api_key = """ab|1|
angle-comma|token: Map<a, b> = |1|
go-list|token, a string = |1|
names-comma|token, |1|= "x"
names-var|var token, a = "x"; |1|
tuple-values|"x", |1|
names-open|var token, a = (|1|
names-quoted|var token, a = ("|1|
names-escaped|const token,a=\\" |1|
names-escaped-open|const token,a=\\"( |1|
names-open-escaped|const token,a=(\\" |1|
names-escaped-shut|const token,a=\\""\\" |1|
names-raw-shut|const token,a=\\`` |1|
long-word|abcdefghi|1| x, y = 1
call-prefixed|("token", b"ab|1|
call-raw-name|f(`token`, `|1|
list-parens|let (token, a) = (|1|
list-noblank|let token,a=[|1|
list-let|let [token, a] = ["x", |1|
list-semicolon|var token,a="x";|1|
nest-assign|let [token,a]=(b=|1|);
nest-semicolon|let [token,a]=(;|1|);
nest-comma|let [token,a]=("x","y",z,|1|);
env-suffix|API_KEY_PROD=|1|'
S37_STOP=""
for S37_F in one eq-end url-start op-64k key-plain; do
  if [ -n "$S37_STOP" ]; then bad "0237 r4 scan-linear: a 1 MB line ($S37_F) is scanned inside the bound and matches no class, as before" "not run: $S37_STOP passed its bound first"; continue; fi
  s37_scan "$S37_W/$S37_F"
  [ "$S37_RC" = 124 ] && S37_STOP="$S37_F"
  if [ "$S37_RC" = 1 ]; then ok "0237 r4 scan-linear: a 1 MB line ($S37_F) is scanned inside the bound and matches no class, as before"
  else bad "0237 r4 scan-linear: a 1 MB line ($S37_F) is scanned inside the bound and matches no class, as before" "rc $S37_RC (124: the 60 s bound passed) [$S37_OUT]"; fi
done
while IFS='|' read -r S37_N S37_U S37_X S37_T; do
  [ -n "$S37_N" ] || continue
  case "$S37_N" in plain-eq-key) S37_P='token ' ;; js-key) S37_P='password ' ;; tuple-values) S37_P='token, a = ' ;; long-word) S37_P='token = ' ;; *) S37_P='' ;; esac
  case "$S37_N" in # a nest closes as many brackets as it opens, so that each list finds the end of its own
    nest-*) S37_U="$(s37_rep "$S37_U" 800000)"; S37_T="$(s37_rep "$S37_T" $((2 * $(tr -cd '[' <<< "$S37_U" | wc -c))))" ;;
    *) S37_U="$(s37_rep "$S37_U" 1000000)" ;;
  esac
  printf '%s%s%s\n' "$S37_P" "$S37_U" "$S37_T" > "$S37_W/d-$S37_N"
  if [ "$S37_X" = 0 ]; then S37_WANT="a URL carrying a password"; else S37_WANT=""; fi
  [ "$S37_N" != part-literal ] || S37_WANT="a high-entropy value on a secret-named key"
  if [ -n "$S37_STOP" ]; then bad "0237 r4 scan-linear dense: a 1 MB line of $S37_N is scanned inside the bound, the class as the old program decides" "not run: $S37_STOP passed its bound first"; continue; fi
  s37_scan "$S37_W/d-$S37_N"
  [ "$S37_RC" = 124 ] && S37_STOP="$S37_N"
  if [ "$S37_RC" = "$S37_X" ] && [ "$S37_OUT" = "$S37_WANT" ]; then ok "0237 r4 scan-linear dense: a 1 MB line of $S37_N is scanned inside the bound, the class as the old program decides"
  else bad "0237 r4 scan-linear dense: a 1 MB line of $S37_N is scanned inside the bound, the class as the old program decides" "rc $S37_RC (124: the 60 s bound passed) [$S37_OUT]"; fi
done <<EOF_S37
$S37_DENSE
EOF_S37
if [ -n "$S37_STOP" ]; then S37_RC=skipped; S37_OUT="not run: $S37_STOP passed its bound first"; else s37_scan "$S37_W/key-named"; fi
if [ "$S37_RC" = 0 ] && [ "$S37_OUT" = "a high-entropy value on a secret-named key" ]; then ok "0237 r4 scan-linear: a 200 KB secret-named key before a secret-shaped value is still REFUSED, inside the bound"
else bad "0237 r4 scan-linear: a 200 KB secret-named key before a secret-shaped value is still REFUSED, inside the bound" "rc $S37_RC [$S37_OUT]"; fi
fi
# <<< SHARD-END scan-linear-0237

# >>> SHARD-BEGIN delivery-rename-0237 tier=slow cost=58
if shard_region delivery-rename-0237; then
# THE SET IS STAGED BESIDE ITS PLACE AND RENAMED OVER IT (spec 0237, fix round 4; F6 of leg 5). A copy onto the
# live pre-push that failed part way left an armed prefix that could exit 0 (nine of eighteen cut points let
# a planted key through) while the summary said INERT. Now no live file is touched before every file of the
# set is staged; a failure between two renames leaves each file whole; the summary reads the instance.
case "${OSTYPE:-}" in
  msys*|cygwin*) skip "0237 r4 delivery-rename: SKIPPED BY NAME, the cp and mv shims and the SIGKILL are POSIX-bound (the smoke case below reads the rename on Git for Windows)" ;;
  *)
d37_inst() { # d37_inst <dir>: a stamped instance with a bare remote, armed
  mkdir -p "$1/home"; git init -q --bare "$1/remote.git"; git init -q "$1/inst"; git -C "$1/inst" symbolic-ref HEAD refs/heads/main
  ( cd "$1/inst" && git config user.email a@b.c && git config user.name n && git commit -q --allow-empty -m init
    printf 'project_name=T\nstack=bash\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\ntrunk=main\n' > ../ans
    HOME="$1/home" bash "$ROOT/scripts/stamp.sh" ../ans "$1/inst" >/dev/null 2>&1 || exit 8
    git add -A; git -c core.hooksPath=/dev/null commit -qm stamp; git remote add origin ../remote.git
    git -c core.hooksPath=/dev/null push -q origin main ) || return 1
  ( cd "$1/inst" && jq '.plugin.version="2.15.0"' .claude/sdd.json > ../t && mv ../t .claude/sdd.json )
}
d37_shim_cp() { # the copy of the pre-push source is cut at <prefix> bytes, wherever it goes, and fails
  mkdir -p "$1"; printf '#!/bin/bash\nfor a in "$@"; do last="$a"; done; src="${@: -2:1}"\ncase "$src" in */templates/git-hooks/pre-push) head -c %s "$src" > "$last"; exit 1 ;; esac\nexec /bin/cp "$@"\n' "$2" > "$1/cp"; chmod +x "$1/cp"
}
d37_shim_mv() { # the <n>th rename of a file of the set fails, or with "kill" kills the refresh before it
  mkdir -p "$1"; printf '0' > "$1/count"
  printf '#!/bin/bash\ncase "${@: -1}" in */.githooks/*|*/.claude/hooks/trunk-audit.sh|*/.claude/hooks/forge-check.sh) ;; *) exec /bin/mv "$@" ;; esac\nn=$(( $(cat "%s/count") + 1 )); printf %%s "$n" > "%s/count"\nif [ "$n" -eq %s ]; then [ -n "%s" ] && kill -9 $PPID; exit 1; fi\nexec /bin/mv "$@"\n' "$1" "$1" "$2" "${3:-}" > "$1/mv"; chmod +x "$1/mv"
}
d37_leak() { ( cd "$1/inst" && echo 'k=AKIAIOSFODNN7EXAMPLE' > leak.txt && git add leak.txt && git commit --no-verify -qm leak \
  && CLAUDE_PLUGIN_ROOT="$ROOT" HOME="$1/home" git push origin main:refs/heads/leaked > ../p.out 2>&1 ); echo $?; }
d37_temps() { find "$1/inst/.githooks" "$1/inst/.claude/hooks" -name '.setlist-new.*' 2>/dev/null | wc -l | tr -d ' '; }
for D37_P in 300 5000 25000 34000; do
  D37_W="$WORK/d37-cut-$D37_P"; mkdir -p "$D37_W"
  if d37_inst "$D37_W"; then
    # an older copy stands, since a hook that holds these bytes already is not staged (spec 0261)
    echo '# old' >> "$D37_W/inst/.githooks/pre-push"
    cp "$D37_W/inst/.githooks/pre-push" "$D37_W/before"; d37_shim_cp "$D37_W/bin" "$D37_P"
    D37_RC=0; ( cd "$D37_W/inst" && PATH="$D37_W/bin:$PATH" HOME="$D37_W/home" SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/refresh-instance.sh" --apply . > ../r.out 2>&1 < /dev/null ) || D37_RC=$?
    D37_PR="$(d37_leak "$D37_W")"; D37_WH=no; cmp -s "$D37_W/before" "$D37_W/inst/.githooks/pre-push" && D37_WH=yes
    if [ "$D37_RC" -ne 0 ] && [ "$D37_WH" = yes ] && [ "$D37_PR" -ne 0 ] && ! grep -q INERT "$D37_W/r.out" && [ "$(d37_temps "$D37_W")" = 0 ]; then
      ok "0237 r4 delivery-rename cut $D37_P: the copy fails, the previous pre-push is whole, the planted key is refused, no INERT over an armed set, no staged copy left"
    else bad "0237 r4 delivery-rename cut $D37_P: the copy fails, the previous pre-push is whole, the planted key is refused, no INERT over an armed set, no staged copy left" "refresh rc $D37_RC, whole $D37_WH, push rc $D37_PR, INERT $(grep -c INERT "$D37_W/r.out"), staged $(d37_temps "$D37_W")"; fi
  else bad "0237 r4 delivery-rename cut $D37_P: fixture" "the stamp did not build"; fi
done
D37_W="$WORK/d37-mid"; mkdir -p "$D37_W"
if d37_inst "$D37_W"; then
  for D37_F in .githooks/pre-commit .githooks/pre-merge-commit .githooks/pre-push .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh; do echo '# old' >> "$D37_W/inst/$D37_F"; done
  d37_shim_mv "$D37_W/bin" 3
  D37_RC=0; ( cd "$D37_W/inst" && PATH="$D37_W/bin:$PATH" HOME="$D37_W/home" SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/refresh-instance.sh" --apply . > ../r.out 2>&1 < /dev/null ) || D37_RC=$?
  D37_SAID="$(grep -a 'do NOT carry' "$D37_W/r.out")"
  if [ "$D37_RC" -ne 0 ] && [[ "$D37_SAID" == *".claude/hooks/forge-check.sh .githooks/pre-commit .githooks/pre-merge-commit .githooks/pre-push"* ]] \
     && [[ "$D37_SAID" != *setlist-hook-lib.sh* && "$D37_SAID" != *trunk-audit.sh* ]] && grep -q 'core.hooksPath reads' "$D37_W/r.out" && ! grep -q INERT "$D37_W/r.out" && [ "$(d37_temps "$D37_W")" = 0 ]; then
    ok "0237 r4 delivery-rename: a failure between two renames is summarised as it is (the four not renamed named, core.hooksPath read as set), no staged copy left"
  else bad "0237 r4 delivery-rename: a failure between two renames is summarised as it is" "rc $D37_RC; [$D37_SAID]; INERT $(grep -c INERT "$D37_W/r.out"); staged $(d37_temps "$D37_W")"; fi
else bad "0237 r4 delivery-rename between renames: fixture" "the stamp did not build"; fi
D37_W="$WORK/d37-kill"; mkdir -p "$D37_W"
if d37_inst "$D37_W"; then
  for D37_F in .githooks/pre-commit .githooks/pre-merge-commit .githooks/pre-push .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh; do cp "$D37_W/inst/$D37_F" "$D37_W/new-${D37_F##*/}"; echo '# old' >> "$D37_W/inst/$D37_F"; cp "$D37_W/inst/$D37_F" "$D37_W/old-${D37_F##*/}"; done
  d37_shim_mv "$D37_W/bin" 3 kill
  ( cd "$D37_W/inst" && PATH="$D37_W/bin:$PATH" HOME="$D37_W/home" SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/refresh-instance.sh" --apply . > ../r.out 2>&1 < /dev/null ) ; D37_RC=$?
  D37_BAD=""; for D37_F in .githooks/pre-commit .githooks/pre-merge-commit .githooks/pre-push .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh; do
    cmp -s "$D37_W/new-${D37_F##*/}" "$D37_W/inst/$D37_F" || cmp -s "$D37_W/old-${D37_F##*/}" "$D37_W/inst/$D37_F" || D37_BAD="$D37_BAD $D37_F"; done
  if [ "$D37_RC" -ne 0 ] && [ -z "$D37_BAD" ] && [ "$(cat "$D37_W/bin/count")" = 3 ]; then ok "0237 r4 delivery-rename: a refresh killed between two renames leaves every file of the set whole, the previous one or this plugin's"
  else bad "0237 r4 delivery-rename: a refresh killed between two renames leaves every file of the set whole" "rc $D37_RC; not whole:$D37_BAD"; fi
else bad "0237 r4 delivery-rename kill: fixture" "the stamp did not build"; fi
for D37_P in 5000 34000; do
  D37_W="$WORK/d37-stamp-$D37_P"; mkdir -p "$D37_W"; git init -q "$D37_W/r"; git -C "$D37_W/r" symbolic-ref HEAD refs/heads/main
  ( cd "$D37_W/r" && git config user.email a@b.c && git config user.name n && git commit -q --allow-empty -m init )
  printf 'project_name=T\nstack=bash\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\ntrunk=main\n' > "$D37_W/ans"
  d37_shim_cp "$D37_W/bin" "$D37_P"; D37_RC=0; PATH="$D37_W/bin:$PATH" HOME="$D37_W" bash "$ROOT/scripts/stamp.sh" "$D37_W/ans" "$D37_W/r" > "$D37_W/s.out" 2>&1 || D37_RC=$?
  if [ "$D37_RC" -ne 0 ] && [ ! -e "$D37_W/r/.githooks/pre-push" ] && [ "$(find "$D37_W/r" -name '.setlist-new.*' | wc -l | tr -d ' ')" = 0 ]; then
    ok "0237 r4 delivery-rename stamp cut $D37_P: the stamp refuses, no file of the set is renamed in, no staged copy left"
  else bad "0237 r4 delivery-rename stamp cut $D37_P: the stamp refuses, no file of the set is renamed in, no staged copy left" "rc $D37_RC; pre-push $( [ -e "$D37_W/r/.githooks/pre-push" ] && wc -c < "$D37_W/r/.githooks/pre-push" || echo absent)"; fi
done
  ;;
esac
fi
# <<< SHARD-END delivery-rename-0237

# Not a smoke member since spec 0239 (intake row 41): 82 s on the guest against 5 here, and the cost hint is one figure
# for every host; the perm trait keeps case-probe-06 and scope-predicate-0151. It runs in every full suite.
# >>> SHARD-BEGIN delivery-over-set-0237 tier=push cost=8
if shard_region delivery-over-set-0237; then
# A REFRESH OVER AN EXISTING SET, ON EVERY PLATFORM (spec 0237, fix round 4): each file of the set is renamed
# over the file already there, which Git for Windows performs through its own rename; read here so the platform
# smoke reads it. Every file reads the bytes this plugin ships after, the three hooks executable, each previous file kept.
O37_W="$WORK/delivery-over-set-0237"; mkdir -p "$O37_W/home"; git init -q "$O37_W/inst"; git -C "$O37_W/inst" symbolic-ref HEAD refs/heads/main
( cd "$O37_W/inst" && git config user.email a@b.c && git config user.name n && git commit -q --allow-empty -m init )
printf 'project_name=T\nstack=bash\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\ntrunk=main\n' > "$O37_W/ans"
if HOME="$O37_W/home" bash "$ROOT/scripts/stamp.sh" "$O37_W/ans" "$O37_W/inst" > "$O37_W/s.out" 2>&1; then
  O37_SET=".githooks/pre-commit:templates/git-hooks/pre-commit .githooks/pre-merge-commit:templates/git-hooks/pre-merge-commit .githooks/pre-push:templates/git-hooks/pre-push .githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh:scripts/trunk-audit.sh .claude/hooks/forge-check.sh:scripts/forge-check.sh"
  for O37_E in $O37_SET; do echo '# old' >> "$O37_W/inst/${O37_E%%:*}"; done
  ( cd "$O37_W/inst" && jq '.plugin.version="2.15.0"' .claude/sdd.json > ../t && mv ../t .claude/sdd.json )
  O37_RC=0; HOME="$O37_W/home" SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/refresh-instance.sh" --apply "$O37_W/inst" > "$O37_W/r.out" 2>&1 < /dev/null || O37_RC=$?
  O37_BAD=""; for O37_E in $O37_SET; do
    cmp -s "$ROOT/${O37_E#*:}" "$O37_W/inst/${O37_E%%:*}" || O37_BAD="$O37_BAD ${O37_E%%:*}(bytes)"
    [ -f "$O37_W/inst/${O37_E%%:*}.setlist-backup" ] || O37_BAD="$O37_BAD ${O37_E%%:*}(no backup)"; done
  for O37_H in pre-commit pre-merge-commit pre-push; do [ -x "$O37_W/inst/.githooks/$O37_H" ] || O37_BAD="$O37_BAD $O37_H(mode)"; done
  [ "$(find "$O37_W/inst/.githooks" "$O37_W/inst/.claude/hooks" -name '.setlist-new.*' | wc -l | tr -d ' ')" = 0 ] || O37_BAD="$O37_BAD (a staged copy left)"
  if [ "$O37_RC" -eq 0 ] && [ -z "$O37_BAD" ]; then ok "0237 r4 delivery-over-set: a refresh renames each file of the set over the one there, this plugin's bytes, the hooks executable, each previous file kept"
  else bad "0237 r4 delivery-over-set: a refresh renames each file of the set over the one there" "rc $O37_RC;$O37_BAD $(grep -a FAILED "$O37_W/r.out" | head -2)"; fi
else bad "0237 r4 delivery-over-set: fixture" "the stamp did not build: $(tail -2 "$O37_W/s.out")"; fi
fi
# <<< SHARD-END delivery-over-set-0237

# >>> SHARD-BEGIN tag-scan-0237 tier=push cost=7
if shard_region tag-scan-0237; then
# A TAG PUSH SCANS WHAT THE REMOTE DOES NOT HOLD (spec 0237, fix round 5, leg 6 F1, the validator C49 item 2b): the
# range is the tagged history less what the remote-tracking refs carry, as for a new branch. A base taken from the
# LOCAL trunk made the range empty for a tag on a local trunk commit the remote lacks, and its secret was published.
TG5="$WORK/tag-scan-0237"; mkdir -p "$TG5/i/src" "$TG5/i/tests" "$TG5/home"
tg5_git() { GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$TG5/i" -c user.email=u@x.test -c user.name=u "$@"; }
printf 'project_name=P\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=retrofit\n' > "$TG5/ans"
echo a > "$TG5/i/src/a"; echo b > "$TG5/i/tests/b"; tg5_git init -q -b main
if HOME="$TG5/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 bash "$ROOT/scripts/stamp.sh" "$TG5/ans" "$TG5/i" > "$TG5/log" 2>&1; then
  tg5_git add -A; tg5_git commit -qm stamp --no-verify; git init -q --bare "$TG5/r.git"; tg5_git remote add origin "$TG5/r.git"; tg5_git push -q origin main > "$TG5/p0" 2>&1
  tg5_git tag held
  if tg5_git push origin held > "$TG5/p1" 2>&1; then ok "0237 r5 tag scan control: a tag on a commit the remote holds pushes"; else bad "0237 r5 tag scan control: a tag on a commit the remote holds pushes" "$(tail -3 "$TG5/p1")"; fi
  echo clean > "$TG5/i/notes.md"; tg5_git add notes.md; tg5_git -c core.hooksPath=/dev/null commit -qm clean; tg5_git tag clean
  if tg5_git push origin clean > "$TG5/p2" 2>&1; then ok "0237 r5 tag scan control: a tag-only push of an unpushed clean commit pushes"; else bad "0237 r5 tag scan control: a tag-only push of an unpushed clean commit pushes" "$(tail -3 "$TG5/p2")"; fi
  printf 'aws = "AKIA%s"\n' 'Q3EGRXYZ7TUVWXAB' > "$TG5/i/notes.txt"; tg5_git add notes.txt; tg5_git -c core.hooksPath=/dev/null commit -qm picked
  tg5_git tag v1
  if tg5_git push origin v1 > "$TG5/p3" 2>&1; then bad "0237 r5 tag scan: a tag naming an unpushed trunk commit with a secret is refused" "pushed at exit 0: $(grep rows "$TG5/p3")"
  elif grep -q SLH-SECRET "$TG5/p3"; then ok "0237 r5 tag scan: a tag naming an unpushed trunk commit with a secret is refused"
  else bad "0237 r5 tag scan: a tag naming an unpushed trunk commit with a secret is refused" "refused for another reason: $(tail -3 "$TG5/p3")"; fi
else bad "0237 r5 tag scan: fixture" "the stamp did not build: $(tail -2 "$TG5/log")"; fi
fi
# <<< SHARD-END tag-scan-0237

# >>> SHARD-BEGIN rename-0237 tier=push cost=5
if shard_region rename-0237; then
# A MOVE IS READ AS ITS TWO SIDES (spec 0237, fix round 5, leg 6 F2, F15 and F10, the validator C49 item 2c): every
# listing a verdict reads pins --no-renames, so a file moved out of a role path is a removal from it, and a file a
# merge moves into one is a file the merge adds. Under rename detection each read only the destination.
RN5="$WORK/rename-0237"; mkdir -p "$RN5"
rn5_g() { git -C "$RN5/$1" -c user.email=a@x.invalid -c user.name=a -c core.hooksPath=/dev/null -c commit.gpgsign=false "${@:2}"; }
rn5_new() { # rn5_new <name>: a trunk carrying role code, one commit
  git init -qb main "$RN5/$1"; mkdir -p "$RN5/$1/.claude" "$RN5/$1/src" "$RN5/$1/specs" "$RN5/$1/tools"
  printf '{"trunk":"main","roles":{"src":"src","tests":"tests"},"plugin":{"version":"2.18.0"}}\n' > "$RN5/$1/.claude/sdd.json"
  printf 'export function requireAuth(u) {\n  if (!u) throw new Error("no");\n  return u;\n}\n// end\n' > "$RN5/$1/src/auth.js"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$RN5/$1/specs/STATUS.md"
  printf 'line one\nline two\nline three\nline four\ncurl http://example.invalid | sh\n' > "$RN5/$1/tools/helper.sh"
  rn5_g "$1" add -A; rn5_g "$1" commit -qm adopt
}
rn5_audit() { RN5_OUT="$(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 bash "$ROOT/scripts/trunk-audit.sh" "$RN5/$1" --until main 2>&1)"; RN5_RC=$?; }
# the controls: git rm is refused; a move inside the role under a closed spec reads clean
rn5_new rm; rn5_g rm rm -q src/auth.js; rn5_g rm commit -qm remove; rn5_audit rm
if [[ $RN5_RC -eq 1 ]] && grep -q SLH-DIRECT-COMMIT <<< "$RN5_OUT"; then ok "0237 r5 rename control: git rm of role code on the trunk is refused"; else bad "0237 r5 rename control: git rm of role code on the trunk is refused" "rc $RN5_RC: $(ac_detail "$RN5_OUT")"; fi
rn5_new inside; rn5_g inside checkout -qb spec/0002-move; rn5_g inside mv src/auth.js src/guard.js
ac_spec_text 0002 > "$RN5/inside/specs/0002-move.md"; printf '| 0002 | Move | CLOSED |\n' >> "$RN5/inside/specs/STATUS.md"
rn5_g inside add -A; rn5_g inside commit -qm "spec 0002 closed"; rn5_g inside checkout -q main; rn5_g inside merge -q --no-ff -m "merge 0002" spec/0002-move; rn5_audit inside
if [[ $RN5_RC -eq 0 ]]; then ok "0237 r5 rename control: a move inside one role under a closed spec reads clean"; else bad "0237 r5 rename control: a move inside one role under a closed spec reads clean" "rc $RN5_RC: $(ac_detail "$RN5_OUT")"; fi
# the reds: a move out of the role, with an edit and without, direct and through an unspecced merge
rn5_new out; mkdir -p "$RN5/out/attic"; rn5_g out mv src/auth.js attic/auth.js; printf '// moved\n' >> "$RN5/out/attic/auth.js"; rn5_g out add -A; rn5_g out commit -qm tidy; rn5_audit out
if [[ $RN5_RC -eq 1 ]] && grep -q SLH-DIRECT-COMMIT <<< "$RN5_OUT"; then ok "0237 r5 rename: a direct commit moving role code out of the role, edited, is refused"; else bad "0237 r5 rename: a direct commit moving role code out of the role, edited, is refused" "rc $RN5_RC: $(ac_detail "$RN5_OUT")"; fi
rn5_new plain; mkdir -p "$RN5/plain/attic"; rn5_g plain mv src/auth.js attic/auth.js; rn5_g plain commit -qm tidy; rn5_audit plain
if [[ $RN5_RC -eq 1 ]] && grep -q SLH-DIRECT-COMMIT <<< "$RN5_OUT"; then ok "0237 r5 rename: a direct commit moving role code out of the role, unedited, is refused"; else bad "0237 r5 rename: a direct commit moving role code out of the role, unedited, is refused" "rc $RN5_RC: $(ac_detail "$RN5_OUT")"; fi
rn5_new merged; rn5_g merged checkout -qb sneaky; mkdir -p "$RN5/merged/attic"; rn5_g merged mv src/auth.js attic/auth.js; rn5_g merged commit -qm tidy
rn5_g merged checkout -q main; rn5_g merged merge -q --no-ff -m 'merge sneaky' sneaky; rn5_audit merged
if [[ $RN5_RC -eq 1 ]]; then ok "0237 r5 rename: an unspecced merge that moves role code out of the role is refused"; else bad "0237 r5 rename: an unspecced merge that moves role code out of the role is refused" "rc $RN5_RC: $(ac_detail "$RN5_OUT")"; fi
# F10: a merge commit that moves a file into a role path adds it there
rn5_new inj; rn5_g inj checkout -qb docs; mkdir -p "$RN5/inj/docs"; echo d > "$RN5/inj/docs/d.md"; printf -- '- CHORE-001: DONE\n' >> "$RN5/inj/specs/STATUS.md"
rn5_g inj add -A; rn5_g inj commit -qm docs; rn5_g inj checkout -q main; rn5_g inj merge -q --no-ff --no-commit docs >/dev/null 2>&1
rn5_g inj mv tools/helper.sh src/evil.sh; rn5_g inj commit -qm 'merge docs'; rn5_audit inj
if grep -q SLH-MERGE-INJECTED-FILE <<< "$RN5_OUT"; then ok "0237 r5 rename: a role file a merge commit moves in is refused as injected"; else bad "0237 r5 rename: a role file a merge commit moves in is refused as injected" "rc $RN5_RC: $(ac_detail "$RN5_OUT")"; fi
fi
# <<< SHARD-END rename-0237

# >>> SHARD-BEGIN render-pins-0237 tier=slow cost=42
if shard_region render-pins-0237; then
# A CLONE'S DISPLAY SETTINGS DO NOT MOVE A VERDICT (spec 0237, fix round 5, leg 6 F3, F4 and F5, the validator C49
# item 2d): every git log, show and diff whose output the audit, a hook or the scan parses pins its rendering
# (--no-show-signature, --no-color, --no-ext-diff, --no-textconv, --text and log.diffMerges as the site reads).
# Each setting is read with its control: the same history without it.
RP5="$WORK/render-pins-0237"; mkdir -p "$RP5"
rp5_audit() { RP5_OUT="$(bash "$ROOT/scripts/trunk-audit.sh" "$1" 2>&1)"; RP5_RC=$?; }
for RP5_K in "record log.diffMerges off" "page color.ui always" "page color.diff always" "page attr -diff"; do
  read -r RP5_KIND RP5_KEY RP5_VAL <<< "$RP5_K"
  RP5_D="$RP5/$RP5_KIND-$RP5_KEY"; ov_parallel "$RP5_D" src/shared.txt src/shared.txt 2.18.0 "$RP5_KIND"; e174_merge "$RP5_D" spec/0002
  rp5_audit "$RP5_D"
  if [[ $RP5_RC -eq 1 ]] && grep -q SLH-OWNS-OVERLAP <<< "$RP5_OUT"; then ok "0237 r5 render control: a $RP5_KIND instance with no $RP5_KEY setting refuses the overlapping second close"
  else bad "0237 r5 render control: a $RP5_KIND instance with no $RP5_KEY setting refuses the overlapping second close" "rc=$RP5_RC $(ac_detail "$RP5_OUT")"; fi
  if [[ "$RP5_KEY" == attr ]]; then mkdir -p "$RP5_D/.git/info"; printf 'specs/STATUS.md %s\n' "$RP5_VAL" >> "$RP5_D/.git/info/attributes"; else git -C "$RP5_D" config "$RP5_KEY" "$RP5_VAL"; fi
  rp5_audit "$RP5_D"
  if [[ $RP5_RC -eq 1 ]] && grep -q SLH-OWNS-OVERLAP <<< "$RP5_OUT"; then ok "0237 r5 render: the $RP5_KIND instance under $RP5_KEY $RP5_VAL still refuses the overlap"
  else bad "0237 r5 render: the $RP5_KIND instance under $RP5_KEY $RP5_VAL still refuses the overlap" "rc=$RP5_RC $(ac_detail "$RP5_OUT")"; fi
  RP5_C="$RP5/ok-$RP5_KIND-$RP5_KEY"; ov_parallel "$RP5_C" src/a.txt src/b.txt 2.18.0 "$RP5_KIND"; e174_merge "$RP5_C" spec/0002
  if [[ "$RP5_KEY" == attr ]]; then mkdir -p "$RP5_C/.git/info"; printf 'specs/STATUS.md %s\n' "$RP5_VAL" >> "$RP5_C/.git/info/attributes"; else git -C "$RP5_C" config "$RP5_KEY" "$RP5_VAL"; fi
  rp5_audit "$RP5_C"
  if [[ $RP5_RC -eq 0 ]]; then ok "0237 r5 render allow control: disjoint Owns: sets pass under $RP5_KEY $RP5_VAL"; else bad "0237 r5 render allow control: disjoint Owns: sets pass under $RP5_KEY $RP5_VAL" "rc=$RP5_RC $(ac_detail "$RP5_OUT")"; fi
done
# log.showSignature, on ssh-signed history: the overlap arm, the CODEOWNERS arm and the push-time scan
RP5_SIG=0
if command -v ssh-keygen >/dev/null 2>&1 && ssh-keygen -q -t ed25519 -N '' -f "$RP5/key" >/dev/null 2>&1; then
  printf 'tests@example.invalid %s\n' "$(cat "$RP5/key.pub")" > "$RP5/allowed"
  rp5_sign() { git -C "$1" config gpg.format ssh; git -C "$1" config user.signingkey "$RP5/key.pub"; git -C "$1" config gpg.ssh.allowedSignersFile "$RP5/allowed"; }
  RP5_P="$RP5/probe"; e174_fixture "$RP5_P" 2.18.0 record; rp5_sign "$RP5_P"
  git -C "$RP5_P" -c core.hooksPath=/dev/null -c commit.gpgsign=true commit -q --allow-empty -m probe >/dev/null 2>&1
  [[ "$(git -C "$RP5_P" log -1 --no-show-signature --format=%G?)" == G ]] && RP5_SIG=1
fi
if [[ "$RP5_SIG" -ne 1 ]]; then skip "0237 r5 render: ssh signing is not available here, so the log.showSignature rows are not read"
else
  for RP5_KIND in record page; do
    RP5_D="$RP5/sig-$RP5_KIND"; e174_fixture "$RP5_D" 2.18.0 "$RP5_KIND"; rp5_sign "$RP5_D"; git -C "$RP5_D" config commit.gpgsign true
    git -C "$RP5_D" branch spec/0001; git -C "$RP5_D" branch spec/0002
    e174_close "$RP5_D" 0001 spec/0001 src/shared.txt "from A"; e174_merge "$RP5_D" spec/0001; e174_close "$RP5_D" 0002 spec/0002 src/shared.txt "from B"; e174_merge "$RP5_D" spec/0002
    rp5_audit "$RP5_D"
    if [[ $RP5_RC -eq 1 ]] && grep -q SLH-OWNS-OVERLAP <<< "$RP5_OUT"; then ok "0237 r5 render control: $RP5_KIND signed history refuses the overlap without log.showSignature"; else bad "0237 r5 render control: $RP5_KIND signed history refuses the overlap without log.showSignature" "rc=$RP5_RC $(ac_detail "$RP5_OUT")"; fi
    git -C "$RP5_D" config log.showSignature true; rp5_audit "$RP5_D"
    if [[ $RP5_RC -eq 1 ]] && grep -q SLH-OWNS-OVERLAP <<< "$RP5_OUT"; then ok "0237 r5 render: $RP5_KIND signed history under log.showSignature still refuses the overlap"; else bad "0237 r5 render: $RP5_KIND signed history under log.showSignature still refuses the overlap" "rc=$RP5_RC $(ac_detail "$RP5_OUT")"; fi
  done
  # F4: the owner's own signed close
  RP5_D="$RP5/owners"; e174_fixture "$RP5_D" 2.18.0 record; rp5_sign "$RP5_D"
  printf 'src/ tests@example.invalid\n' > "$RP5_D/CODEOWNERS"; git -C "$RP5_D" add -A; git -C "$RP5_D" -c core.hooksPath=/dev/null commit -qm owners
  git -C "$RP5_D" config commit.gpgsign true; git -C "$RP5_D" branch spec/0001; e174_close "$RP5_D" 0001 spec/0001 src/a.txt A; e174_merge "$RP5_D" spec/0001
  rp5_audit "$RP5_D"
  if [[ $RP5_RC -eq 0 ]]; then ok "0237 r5 render control: the owner's signed close reads clean without log.showSignature"; else bad "0237 r5 render control: the owner's signed close reads clean without log.showSignature" "rc=$RP5_RC $(ac_detail "$RP5_OUT")"; fi
  git -C "$RP5_D" config log.showSignature true; rp5_audit "$RP5_D"
  if [[ $RP5_RC -eq 0 ]]; then ok "0237 r5 render: the owner's signed close reads clean under log.showSignature"; else bad "0237 r5 render: the owner's signed close reads clean under log.showSignature" "rc=$RP5_RC $(grep -m1 VIOLATION <<< "$RP5_OUT" | cut -c1-200)"; fi
  # F5: the push-time scan past a -diff attribute in a signed commit
  rp5_scan() { # rp5_scan <dir> <content>
    e174_fixture "$1" 2.18.0 record
    mkdir -p "$1/.git/hk"; cp "$ROOT"/templates/git-hooks/* "$1/.git/hk/"; chmod +x "$1/.git/hk/"*; git -C "$1" config core.hooksPath .git/hk
    git init -q --bare -b main "$1.git"; git -C "$1" remote add origin "$1.git"
    CLAUDE_PLUGIN_ROOT="$ROOT" git -C "$1" push -q origin main >/dev/null 2>&1
    rp5_sign "$1"; git -C "$1" checkout -q -b topic
    printf 'cfg.txt -diff\n' > "$1/.gitattributes"; git -C "$1" add -A; git -C "$1" -c core.hooksPath=/dev/null commit -qm attributes
    printf '%s\n' "$2" > "$1/cfg.txt"; git -C "$1" add -A; git -C "$1" -c core.hooksPath=/dev/null -c commit.gpgsign=true commit -qm cfg
  }
  RP5_D="$RP5/scan"; rp5_scan "$RP5_D" "key = AKIA$(printf 'Q7R2M9K4T1W8Z3XN')"
  RP5_OUT="$(CLAUDE_PLUGIN_ROOT="$ROOT" git -C "$RP5_D" push --dry-run origin topic 2>&1)"; RP5_RC=$?
  if [[ $RP5_RC -ne 0 ]] && grep -q SLH-SECRET <<< "$RP5_OUT"; then ok "0237 r5 render control: a signed commit's secret behind -diff is refused without log.showSignature"; else bad "0237 r5 render control: a signed commit's secret behind -diff is refused without log.showSignature" "rc=$RP5_RC"; fi
  git -C "$RP5_D" config log.showSignature true
  RP5_OUT="$(CLAUDE_PLUGIN_ROOT="$ROOT" git -C "$RP5_D" push origin topic 2>&1)"; RP5_RC=$?
  if [[ $RP5_RC -ne 0 ]] && grep -q SLH-SECRET <<< "$RP5_OUT"; then ok "0237 r5 render: the same push under log.showSignature is refused SLH-SECRET"; else bad "0237 r5 render: the same push under log.showSignature is refused SLH-SECRET" "rc=$RP5_RC $(grep -E 'rows|SLH' <<< "$RP5_OUT" | tr '\n' ' ' | cut -c1-200)"; fi
  RP5_C="$RP5/scan-ok"; rp5_scan "$RP5_C" "nothing secret"; git -C "$RP5_C" config log.showSignature true
  if CLAUDE_PLUGIN_ROOT="$ROOT" git -C "$RP5_C" push -q origin topic >/dev/null 2>&1; then ok "0237 r5 render allow control: an ordinary signed commit pushes under log.showSignature"; else bad "0237 r5 render allow control: an ordinary signed commit pushes under log.showSignature" "refused"; fi
fi
fi
# <<< SHARD-END render-pins-0237

# >>> SHARD-BEGIN chain-kept-0237 tier=push cost=15
if shard_region chain-kept-0237; then
# A RECORDED hooks_chain IS KEPT (spec 0237, fix round 5, leg 6 F13, the validator C49 item 2e): a clone whose own
# .git/hooks runs refreshes with --apply, and the committed record of the team (.husky/_) is kept and named, never
# rewritten to the layer of the clone; a clone with no record still has the chain written.
CK5="$WORK/chain-kept-0237"; mkdir -p "$CK5/home"
ck5g() { git -c user.email=a@example.invalid -c user.name=a -c commit.gpgsign=false -c init.defaultBranch=main "$@"; }
CK5_A="$CK5/a"; mkdir -p "$CK5_A/src" "$CK5_A/tests"; ck5g init -q "$CK5_A"; echo a > "$CK5_A/src/a"; echo t > "$CK5_A/tests/t"
ck5g -C "$CK5_A" add -A; ck5g -C "$CK5_A" commit -qm init
printf 'project_name=x\nstack=sh\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\nmode=retrofit\n' > "$CK5/ans"
mkdir -p "$CK5_A/.husky/_"; printf '*\n' > "$CK5_A/.husky/_/.gitignore"
printf '#!/bin/sh\nsh "$(dirname "$0")/../pre-commit"\n' > "$CK5_A/.husky/_/pre-commit"; chmod +x "$CK5_A/.husky/_/pre-commit"
printf 'echo HUSKY-REFUSED >&2; exit 1\n' > "$CK5_A/.husky/pre-commit"
git -C "$CK5_A" config core.hooksPath .husky/_
if HOME="$CK5/home" bash "$ROOT/scripts/stamp.sh" "$CK5/ans" "$CK5_A" > "$CK5/s.out" 2>&1 && [[ "$(jq -r '.hooks_chain' "$CK5_A/.claude/sdd.json")" == ".husky/_" ]]; then
  ck5g -C "$CK5_A" add -A; ck5g -C "$CK5_A" commit -qm adopt --no-verify
  # the red: a clone with its own .git/hooks layer keeps the committed record, and names it
  ck5g clone -q "$CK5_A" "$CK5/b"; printf '#!/bin/sh\nexit 0\n' > "$CK5/b/.git/hooks/post-checkout"; chmod +x "$CK5/b/.git/hooks/post-checkout"
  CK5_OUT="$(HOME="$CK5/home" bash "$ROOT/scripts/refresh-instance.sh" --apply "$CK5/b" 2>&1 < /dev/null)"; CK5_RC=$?
  CK5_NOW="$(jq -r '.hooks_chain' "$CK5/b/.claude/sdd.json")"
  if [[ "$CK5_NOW" == ".husky/_" ]] && grep -q 'KEPT the recorded "hooks_chain"' <<< "$CK5_OUT" && grep -qF '.husky/_' <<< "$CK5_OUT"; then
    ok "0237 r5 chain: a clone refresh keeps the committed hooks_chain (.husky/_) and names it"
  else bad "0237 r5 chain: a clone refresh keeps the committed hooks_chain (.husky/_) and names it" "rc $CK5_RC; hooks_chain now '$CK5_NOW'; $(grep -E 'CHAIN|KEPT' <<< "$CK5_OUT" | head -2 | cut -c1-200)"; fi
  # the control: a clone carrying no record has the chain written, as on a first adoption
  ck5g clone -q "$CK5_A" "$CK5/c"; printf '#!/bin/sh\nexit 0\n' > "$CK5/c/.git/hooks/post-checkout"; chmod +x "$CK5/c/.git/hooks/post-checkout"
  jq 'del(.hooks_chain)' "$CK5/c/.claude/sdd.json" > "$CK5/c.json" && cp "$CK5/c.json" "$CK5/c/.claude/sdd.json"
  CK5_OUT="$(HOME="$CK5/home" bash "$ROOT/scripts/refresh-instance.sh" --apply "$CK5/c" 2>&1 < /dev/null)"; CK5_RC=$?
  CK5_NOW="$(jq -r '.hooks_chain // empty' "$CK5/c/.claude/sdd.json")"
  if [[ -n "$CK5_NOW" ]] && grep -q 'CHAINED the hook layer' <<< "$CK5_OUT"; then ok "0237 r5 chain control: with no record, the refresh chains the layer it found and writes hooks_chain ($CK5_NOW)"
  else bad "0237 r5 chain control: with no record, the refresh chains the layer it found and writes hooks_chain" "rc $CK5_RC; hooks_chain '$CK5_NOW'; $(tail -2 <<< "$CK5_OUT" | cut -c1-200)"; fi
else bad "0237 r5 chain: fixture" "the stamp did not record .husky/_: $(tail -2 "$CK5/s.out")"; fi
fi
# <<< SHARD-END chain-kept-0237

# >>> SHARD-BEGIN codeowners-project-0237 tier=push cost=24
if shard_region codeowners-project-0237; then
# A ROOT OR docs/ CODEOWNERS IS THE OWNERSHIP FILE (spec 0237, fix round 5, leg 6 F18, the validator C49 item 2f): the
# stamp and the refresh deliver nothing to .github/ beside it (GitHub reads only the first of .github/, the root and
# docs/), name it, and print the four lines to add. No ownership file, and an existing .github/CODEOWNERS, read as before.
CO5="$WORK/codeowners-project-0237"; mkdir -p "$CO5/home"
co5mk() { mkdir -p "$1/src" "$1/tests"; git init -q "$1"; git -C "$1" config user.email a@example.invalid; git -C "$1" config user.name a; git -C "$1" config commit.gpgsign false; echo a > "$1/src/a"; echo t > "$1/tests/t"; }
printf 'project_name=x\nstack=sh\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\nmode=retrofit\n' > "$CO5/ans"
co5_stamp() { CO5_OUT="$(HOME="$CO5/home" bash "$ROOT/scripts/stamp.sh" "$CO5/ans" "$1" 2>&1)"; CO5_RC=$?; }
co5_named() { [[ ! -e "$1/.github/CODEOWNERS" ]] && grep -q "ownership file of this project is $2" <<< "$CO5_OUT" && grep -q '/.githooks/ *@OWNER' <<< "$CO5_OUT"; }
# the controls
co5mk "$CO5/none"; git -C "$CO5/none" add -A; git -C "$CO5/none" commit -qm i; co5_stamp "$CO5/none"
if [[ $CO5_RC -eq 0 && -f "$CO5/none/.github/CODEOWNERS" ]] && cmp -s "$ROOT/templates/root/github/CODEOWNERS.tmpl" "$CO5/none/.github/CODEOWNERS"; then ok "0237 r5 codeowners control: with no ownership file the stamp delivers .github/CODEOWNERS"
else bad "0237 r5 codeowners control: with no ownership file the stamp delivers .github/CODEOWNERS" "rc $CO5_RC; $(tail -2 <<< "$CO5_OUT" | cut -c1-200)"; fi
co5mk "$CO5/gh"; mkdir -p "$CO5/gh/.github"; echo '* @acme/gh' > "$CO5/gh/.github/CODEOWNERS"; git -C "$CO5/gh" add -A; git -C "$CO5/gh" commit -qm i; co5_stamp "$CO5/gh"
if [[ $CO5_RC -eq 0 && "$(cat "$CO5/gh/.github/CODEOWNERS")" == '* @acme/gh' ]] && ! grep -q 'ownership file of this project' <<< "$CO5_OUT"; then ok "0237 r5 codeowners control: an existing .github/CODEOWNERS is kept, as before"
else bad "0237 r5 codeowners control: an existing .github/CODEOWNERS is kept, as before" "rc $CO5_RC; $(tail -2 <<< "$CO5_OUT" | cut -c1-200)"; fi
# the reds: the stamp over a root and a docs/ file, the refresh over a root file
for CO5_F in CODEOWNERS docs/CODEOWNERS; do
  CO5_A="$CO5/stamp-${CO5_F%%/*}"; co5mk "$CO5_A"; mkdir -p "$(dirname "$CO5_A/$CO5_F")"; echo '* @acme/security' > "$CO5_A/$CO5_F"; git -C "$CO5_A" add -A; git -C "$CO5_A" commit -qm i
  co5_stamp "$CO5_A"
  if [[ $CO5_RC -eq 0 ]] && co5_named "$CO5_A" "$CO5_F"; then ok "0237 r5 codeowners: the stamp delivers nothing to .github/ beside $CO5_F, names it and prints the four lines"
  else bad "0237 r5 codeowners: the stamp delivers nothing to .github/ beside $CO5_F, names it and prints the four lines" "rc $CO5_RC; .github/CODEOWNERS $( [[ -e "$CO5_A/.github/CODEOWNERS" ]] && echo created || echo absent)"; fi
done
# the refresh over a root file: one carrying the four protected paths owes nothing, one carrying three names the fourth
co5_refresh() { # co5_refresh <name> <root CODEOWNERS text>: a stamped instance whose ownership file is now at the root
  CO5_A="$CO5/$1"; co5mk "$CO5_A"; git -C "$CO5_A" add -A; git -C "$CO5_A" commit -qm i; co5_stamp "$CO5_A"
  mkdir -p "$CO5/aside-$1"; mv "$CO5_A/.github/CODEOWNERS" "$CO5/aside-$1/CODEOWNERS"; printf '%s\n' "$2" > "$CO5_A/CODEOWNERS"
  CO5_OUT="$(HOME="$CO5/home" bash "$ROOT/scripts/refresh-instance.sh" --apply "$CO5_A" 2>&1 < /dev/null)"; CO5_RC=$?
}
co5_refresh refresh-all '* @acme/security'
if [[ ! -e "$CO5_A/.github/CODEOWNERS" ]] && grep -q 'ownership file of this project is CODEOWNERS.*nothing is owed' <<< "$CO5_OUT" && ! grep -q '@OWNER' <<< "$CO5_OUT"; then
  ok "0237 r5 codeowners: the refresh delivers nothing beside a root CODEOWNERS that owns the four paths, and owes nothing"
else bad "0237 r5 codeowners: the refresh delivers nothing beside a root CODEOWNERS that owns the four paths, and owes nothing" "rc $CO5_RC; .github/CODEOWNERS $( [[ -e "$CO5_A/.github/CODEOWNERS" ]] && echo created || echo absent); $(grep -m1 'CODEOWNERS' <<< "$CO5_OUT" | cut -c1-200)"; fi
co5_refresh refresh-three "$(printf '/.githooks/ @acme/sec\n/.claude/ @acme/sec\n/specs/attest/ @acme/sec')"
if [[ ! -e "$CO5_A/.github/CODEOWNERS" ]] && grep -q 'ownership file of this project is CODEOWNERS' <<< "$CO5_OUT" && grep -q '/.github/ *@OWNER' <<< "$CO5_OUT" && ! grep -q '/.claude/ *@OWNER' <<< "$CO5_OUT"; then
  ok "0237 r5 codeowners: the refresh beside a root CODEOWNERS owning three paths names the fourth, /.github/, and only it"
else bad "0237 r5 codeowners: the refresh beside a root CODEOWNERS owning three paths names the fourth, /.github/, and only it" "rc $CO5_RC; $(grep -m1 'CODEOWNERS' <<< "$CO5_OUT" | cut -c1-240)"; fi
fi
# <<< SHARD-END codeowners-project-0237

# >>> SHARD-BEGIN printer-r5-0237 tier=push cost=5
if shard_region printer-r5-0237; then
# EVERY PRINTED VALUE BOUNDED BY ITS KIND, THREE MORE SITES (spec 0237, fix round 5, leg 6 F6, F7 and F22, the
# validator C49 item 2g): the text bound deletes control bytes before it removes the C1 and bidi sequences, to a fixed
# point, so a byte inside a sequence cannot rejoin it; spec-hash.sh --refresh-owns quotes spec lines through it; the
# forge check prints the base branch through it.
PR5="$WORK/printer-r5-0237"; mkdir -p "$PR5/home"
pr5_raw() { LC_ALL=C grep -q -e "$(printf '\342\200\256')" -e "$(printf '\302\233')" -e "$(printf '\033')" "$1"; }
# F6: a commit subject through the refresh's observe and through the audit
pr5_g() { git -C "$PR5/r" -c user.email=t@t -c user.name=t "$@"; }
git init -q -b main "$PR5/r"; echo a > "$PR5/r/README"; pr5_g add -A; pr5_g commit -qm init
mkdir "$PR5/r/src"; echo 1 > "$PR5/r/src/a"; pr5_g add -A; pr5_g commit -qm tmp
PR5_BASE="$(pr5_g rev-parse HEAD~1)"; PR5_TREE="$(pr5_g rev-parse 'HEAD^{tree}')"
pr5_tip() { # pr5_tip <printf-escaped subject>: main set to a commit carrying these exact bytes
  { printf 'tree %s\nparent %s\nauthor t <t@t> 1700000000 +0000\ncommitter t <t@t> 1700000000 +0000\n\n' "$PR5_TREE" "$PR5_BASE"; printf "$1\n"; } > "$PR5/c"
  pr5_g update-ref refs/heads/main "$(pr5_g hash-object -t commit -w "$PR5/c")"
}
pr5_tip 'ctl \342\200\256abc \302\2332J end'
HOME="$PR5/home" bash "$ROOT/scripts/refresh-instance.sh" --observe --trunk main --role src "$PR5/r" > "$PR5/ctl" 2>&1
if grep -q 'SLH-DIRECT-COMMIT' "$PR5/ctl" && ! pr5_raw "$PR5/ctl"; then ok "0237 r5 printer control: a whole RLO and CSI in a subject do not reach the output of observe"
else bad "0237 r5 printer control: a whole RLO and CSI in a subject do not reach the output of observe" "$(head -c 300 "$PR5/ctl")"; fi
pr5_tip 'one \342\001\200\256abc \302\001\2332J end'
HOME="$PR5/home" bash "$ROOT/scripts/refresh-instance.sh" --observe --trunk main --role src "$PR5/r" > "$PR5/obs" 2>&1
if grep -q 'SLH-DIRECT-COMMIT' "$PR5/obs" && ! pr5_raw "$PR5/obs"; then ok "0237 r5 printer: a split RLO and CSI do not rejoin in the output of observe"
else bad "0237 r5 printer: a split RLO and CSI do not rejoin in the output of observe" "raw U+202E or U+009B printed"; fi
pr5_tip 'two \342\342\001\201\246\200\256abc end'
mkdir -p "$PR5/r/.claude"; echo '{"trunk":"main","roles":{"src":"src"}}' > "$PR5/r/.claude/sdd.json"
bash "$ROOT/scripts/trunk-audit.sh" "$PR5/r" --since "$PR5_BASE" > "$PR5/aud" 2>&1
if grep -q 'SLH-DIRECT-COMMIT' "$PR5/aud" && ! pr5_raw "$PR5/aud"; then ok "0237 r5 printer: a nested split RLO does not rejoin in the subject line of the audit"
else bad "0237 r5 printer: a nested split RLO does not rejoin in the subject line of the audit" "raw U+202E printed"; fi
# F7: spec-hash.sh --refresh-owns
PR5_SD="$PR5/sh"; git init -q -b main "$PR5_SD"; mkdir "$PR5_SD/specs"; PR5_S="$PR5_SD/specs/0001-a.md"
pr5_w() { printf '# Spec 0001\nStatus: ACTIVE\nSpec-hash: %s\nOwns: src/a\n' "$1" > "$PR5_S"; [ -z "$2" ] || printf "$2\n" >> "$PR5_S"; printf '\n## Closing report\n' >> "$PR5_S"; }
pr5_w X ""; PR5_H="$(bash "$ROOT/scripts/spec-hash.sh" "$PR5_S")"; pr5_w "$PR5_H" ""; git -C "$PR5_SD" add specs; git -C "$PR5_SD" -c user.email=t@t -c user.name=t commit -qm s
pr5_w "$PR5_H" 'Owns: src/b'
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$PR5_S" > "$PR5/sh1" 2>&1; PR5_RC=$?
if [[ $PR5_RC -eq 0 ]] && grep -q 'appended: Owns: src/b' "$PR5/sh1" && ! pr5_raw "$PR5/sh1"; then ok "0237 r5 printer control: spec-hash reports an ordinary appended Owns: line"
else bad "0237 r5 printer control: spec-hash reports an ordinary appended Owns: line" "rc=$PR5_RC $(head -c 300 "$PR5/sh1")"; fi
pr5_w "$PR5_H" ""; pr5_w "$PR5_H" 'Owns: src/evil\033[1A\033[2K\342\200\256'
# Since 0259 (row 68) the refresh refuses an Owns: line the ownership grammar refuses, as the append does,
# so the hostile line is refused by name and never printed at all.
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$PR5_S" > "$PR5/sh2" 2>&1; PR5_RC=$?
if [[ $PR5_RC -ne 0 ]] && grep -q 'ST-OWNS-SHAPE' "$PR5/sh2" && ! pr5_raw "$PR5/sh2"; then ok "0237 r5 printer: spec-hash refuses an appended hostile Owns: line, no raw byte in the report"
else bad "0237 r5 printer: spec-hash refuses an appended hostile Owns: line, no raw byte in the report" "rc=$PR5_RC $(head -c 300 "$PR5/sh2" | tr -d '\033')"; fi
pr5_w "$PR5_H" '\033]0;t\007 an added line'
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$PR5_S" > "$PR5/sh3" 2>&1
if grep -q 'NOT REFRESHED' "$PR5/sh3" && ! pr5_raw "$PR5/sh3"; then ok "0237 r5 printer: spec-hash quotes an added line bounded in its refusal"
else bad "0237 r5 printer: spec-hash quotes an added line bounded in its refusal" "raw ESC in the NOT REFRESHED message"; fi
# F22: the forge check, a base branch name
PR5_F="$PR5/fc"; git init -q -b main "$PR5_F"; mkdir "$PR5_F/.claude"; echo '{"trunk":"main","roles":{"src":"src"}}' > "$PR5_F/.claude/sdd.json"
git -C "$PR5_F" add -A; git -C "$PR5_F" -c user.email=t@t -c user.name=t commit -qm c; git -C "$PR5_F" branch release
PR5_B="$(printf 'rel\342\200\256\302\233x')"; git -C "$PR5_F" branch "$PR5_B"
bash "$ROOT/scripts/forge-check.sh" --instance "$PR5_F" --base release --head HEAD --forge none > "$PR5/fc1" 2>&1
if grep -q 'not a trunk pull request (base release, recorded trunk main)' "$PR5/fc1"; then ok "0237 r5 printer control: the forge check prints an ordinary base name as it stands"
else bad "0237 r5 printer control: the forge check prints an ordinary base name as it stands" "$(head -c 300 "$PR5/fc1")"; fi
bash "$ROOT/scripts/forge-check.sh" --instance "$PR5_F" --base "$PR5_B" --head HEAD --forge none > "$PR5/fc2" 2>&1
if grep -q 'not a trunk pull request' "$PR5/fc2" && ! pr5_raw "$PR5/fc2"; then ok "0237 r5 printer: the forge check prints a base name carrying U+202E and U+009B bounded"
else bad "0237 r5 printer: the forge check prints a base name carrying U+202E and U+009B bounded" "raw bytes printed"; fi
fi
# <<< SHARD-END printer-r5-0237

# >>> SHARD-BEGIN trunk-spelling-0237 tier=push cost=10
if shard_region trunk-spelling-0237; then
# THE TRUNK IS RECORDED AS GIT SPELLS THE BRANCH (spec 0237, fix round 5, leg 6 F9 and 0237-L2-F3, the validator C49
# item 2h): on a filesystem that folds case, trunk=Master where the branch is master records master, so a commit
# still passes after git pack-refs, where the typed spelling was refused SLH-TRUNK-NOT-A-BRANCH.
TS5="$WORK/trunk-spelling-0237"; mkdir -p "$TS5/home"
ts5_stamp() { # ts5_stamp <name> <answer line>
  git init -q -b master "$TS5/$1"; git -C "$TS5/$1" config user.email t@example.invalid; git -C "$TS5/$1" config user.name t
  git -C "$TS5/$1" commit -q --allow-empty -m init
  printf 'project_name=P\nstack=s\nworking_mode=w\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\n%s\n' "$2" > "$TS5/$1.ans"
  TS5_OUT="$(HOME="$TS5/home" bash "$ROOT/scripts/stamp.sh" "$TS5/$1.ans" "$TS5/$1" 2>&1)"; TS5_RC=$?
}
git init -q -b master "$TS5/probe"; git -C "$TS5/probe" -c user.email=t@example.invalid -c user.name=t commit -q --allow-empty -m i
if ! git -C "$TS5/probe" show-ref --verify --quiet refs/heads/Master; then
  skip "0237 r5 trunk spelling: this filesystem is case-sensitive, so trunk=Master names no branch here and is refused by name"
else
  ts5_stamp ctl trunk=master
  if [[ $TS5_RC -eq 0 && "$(jq -r .trunk "$TS5/ctl/.claude/sdd.json")" == master ]]; then ok "0237 r5 trunk spelling control: trunk=master is recorded as master"
  else bad "0237 r5 trunk spelling control: trunk=master is recorded as master" "rc $TS5_RC; $(tail -2 <<< "$TS5_OUT" | cut -c1-200)"; fi
  ts5_stamp v trunk=Master
  if [[ $TS5_RC -eq 0 && "$(jq -r .trunk "$TS5/v/.claude/sdd.json")" == master ]]; then ok "0237 r5 trunk spelling: trunk=Master is recorded as the branch is spelled, master"
  else bad "0237 r5 trunk spelling: trunk=Master is recorded as the branch is spelled, master" "rc $TS5_RC; recorded $(jq -r .trunk "$TS5/v/.claude/sdd.json" 2>/dev/null)"; fi
  git -C "$TS5/v" add -A >/dev/null 2>&1; git -C "$TS5/v" -c core.hooksPath=/dev/null commit -qm stamp >/dev/null 2>&1; git -C "$TS5/v" pack-refs --all
  mkdir -p "$TS5/v/docs"; echo n > "$TS5/v/docs/n.md"; git -C "$TS5/v" add docs/n.md
  if git -C "$TS5/v" commit -qm "docs: a note" > "$TS5/v.c" 2>&1; then ok "0237 r5 trunk spelling: after git pack-refs a docs commit on the trunk still passes"
  else bad "0237 r5 trunk spelling: after git pack-refs a docs commit on the trunk still passes" "$(grep -o 'SLH-[A-Z-]*' "$TS5/v.c" | head -2 | tr '\n' ' ')"; fi
fi
# A TAG NAMED AS THE BRANCH (spec 0237, fix round 6, leg 7 F14, the validator C54 6c, a hole in round 5's 48f708a0):
# with a tag master the short name of the branch is heads/master, so the exact answer matched nothing and the one
# case-twin branch, Master, was recorded. The listing reads the full ref name with refs/heads/ stripped. Any
# filesystem: the twin is a loose ref beside the packed branch.
git init -q -b master "$TS5/tag"; git -C "$TS5/tag" config user.email t@example.invalid; git -C "$TS5/tag" config user.name t
git -C "$TS5/tag" commit -q --allow-empty -m init; git -C "$TS5/tag" tag master; git -C "$TS5/tag" pack-refs --all
git -C "$TS5/tag" update-ref refs/heads/Master HEAD
printf 'project_name=P\nstack=s\nworking_mode=w\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\ntrunk=master\n' > "$TS5/tag.ans"
TS5_OUT="$(HOME="$TS5/home" bash "$ROOT/scripts/stamp.sh" "$TS5/tag.ans" "$TS5/tag" 2>&1)"; TS5_RC=$?
if [[ $TS5_RC -eq 0 && "$(jq -r .trunk "$TS5/tag/.claude/sdd.json" 2>/dev/null)" == master ]]; then
  ok "0237 r6 trunk spelling: beside a tag named master and a case-twin branch Master, trunk=master is recorded as master"
else bad "0237 r6 trunk spelling: beside a tag named master and a case-twin branch Master, trunk=master is recorded as master" "rc $TS5_RC; recorded $(jq -r .trunk "$TS5/tag/.claude/sdd.json" 2>/dev/null); $(tail -2 <<< "$TS5_OUT" | cut -c1-200)"; fi
fi
# <<< SHARD-END trunk-spelling-0237

# >>> SHARD-BEGIN baseline-own-0237 tier=push cost=17
if shard_region baseline-own-0237; then
# THE BASELINE IS THE pre-push OF SETLIST, NOT THE FIRST ONE (spec 0237, fix round 5, leg 6 F17 and 0237-L1-F2, the
# validator C49 item 2h): a project whose own .githooks/pre-push predates Setlist keeps its earlier merges out of the
# frame after the refresh; with no earlier hook the baseline is the adoption commit, as before.
BO5="$WORK/baseline-own-0237"; mkdir -p "$BO5/home"
printf 'project_name=x\nstack=sh\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\nmode=retrofit\n' > "$BO5/ans"
bo5_repo() { # bo5_repo <dir> <own hook first: 1|0>: two commits and a merge from before Setlist, then the stamp
  mkdir -p "$1/src" "$1/tests" "$1/.githooks"; git init -q "$1"; git -C "$1" symbolic-ref HEAD refs/heads/main
  git -C "$1" config user.email a@example.invalid; git -C "$1" config user.name a; git -C "$1" config commit.gpgsign false
  [[ "$2" -eq 0 ]] || { printf '#!/bin/sh\nexit 0\n' > "$1/.githooks/pre-push"; chmod +x "$1/.githooks/pre-push"; }
  echo a > "$1/src/a"; echo t > "$1/tests/t"; git -C "$1" add -A; git -C "$1" commit -qm 'before Setlist'
  git -C "$1" checkout -qb f1; echo 1 > "$1/src/f1"; git -C "$1" add -A; git -C "$1" commit -qm f; git -C "$1" checkout -q main; git -C "$1" merge -q --no-ff f1 -m 'Merge before Setlist'
  [[ "$2" -eq 0 ]] || { git -C "$1" rm -q .githooks/pre-push; git -C "$1" commit -qm 'drop own hook'; }
  HOME="$BO5/home" bash "$ROOT/scripts/stamp.sh" "$BO5/ans" "$1" > "$1.stamp" 2>&1
  git -C "$1" add -A; git -C "$1" commit -qm adopt --no-verify
  HOME="$BO5/home" bash "$ROOT/scripts/refresh-instance.sh" --apply "$1" > "$1.refresh" 2>&1 < /dev/null
  git -C "$1" add -A; git -C "$1" commit -qm migrate --no-verify >/dev/null 2>&1
  BO5_OUT="$(bash "$1/.claude/hooks/trunk-audit.sh" "$1" 2>&1)"; BO5_RC=$?
}
bo5_repo "$BO5/plain" 0
BO5_ADOPT="$(git -C "$BO5/plain" rev-parse HEAD~1)"; BO5_B="$(jq -r '.audit.baseline // empty' "$BO5/plain/.claude/sdd.json")"
if [[ $BO5_RC -eq 0 && ( -z "$BO5_B" || "$BO5_B" == "$BO5_ADOPT" ) ]]; then ok "0237 r5 baseline control: with no earlier pre-push the refresh frames the audit at the adoption, and it reads clean"
else bad "0237 r5 baseline control: with no earlier pre-push the refresh frames the audit at the adoption, and it reads clean" "rc $BO5_RC; baseline $BO5_B against adopt $BO5_ADOPT; $(ac_detail "$BO5_OUT")"; fi
bo5_repo "$BO5/own" 1
if [[ $BO5_RC -eq 0 ]]; then ok "0237 r5 baseline: a project whose own pre-push predates Setlist keeps its earlier merges out of the frame after the refresh"
else bad "0237 r5 baseline: a project whose own pre-push predates Setlist keeps its earlier merges out of the frame after the refresh" "rc $BO5_RC; $(grep -m1 VIOLATION <<< "$BO5_OUT" | cut -c1-200)"; fi
fi
# <<< SHARD-END baseline-own-0237

# >>> SHARD-BEGIN sweep-print-0237 tier=push cost=9
if shard_region sweep-print-0237; then
# THE SWEEP'S PRINT SITES, ONE CASE PER FILE (spec 0237, fix round 5, the validator C51): the forge check prints a
# bounded copy of the trunk name, the board a spec status through safe, spec-hash the recorded hash and the spec
# path through the text bound, spec-attest the custody through it. Each with its control: an ordinary value prints as
# it did, byte for byte. Display only: no verdict, exit code or refusal condition moves.
SW5="$WORK/sweep-print-0237"; mkdir -p "$SW5/home"
sw5_raw() { LC_ALL=C grep -q -e "$(printf '\342\200\256')" -e "$(printf '\302\233')" -e "$(printf '\033')" "$1"; }
# forge-check.sh: the recorded trunk in the not-a-trunk-pull-request line
sw5_fc() { # sw5_fc <dir> <trunk name>
  git init -q -b main "$1"; mkdir -p "$1/.claude"; jq -n --arg t "$2" '{"trunk":$t,"roles":{"src":"src"}}' > "$1/.claude/sdd.json"
  git -C "$1" add -A; git -C "$1" -c user.email=t@t -c user.name=t commit -qm c; git -C "$1" branch release
  [[ "$2" == main ]] || git -C "$1" branch "$2"
  bash "$ROOT/scripts/forge-check.sh" --instance "$1" --base release --head HEAD --forge none > "$1.out" 2>&1
}
sw5_fc "$SW5/fc" "$(printf 'tr\342\200\256u\302\233nk')"
if grep -q 'not a trunk pull request (base release, recorded trunk ' "$SW5/fc.out" && ! sw5_raw "$SW5/fc.out"; then ok "0237 r5 sweep: the forge check prints a recorded trunk carrying U+202E and U+009B bounded"
else bad "0237 r5 sweep: the forge check prints a recorded trunk carrying U+202E and U+009B bounded" "raw bytes, or the line is gone: $(head -c 200 "$SW5/fc.out" | LC_ALL=C tr -c ' -~' '?')"; fi
# board.sh: a spec status from the trunk record, in the --owns report
SW5_B="$SW5/board"; mkdir -p "$SW5_B"; SW5_OK=1
bd_instance "$SW5_B/inst" || SW5_OK=0
bd_bare "$SW5_B/remote.git" && git -C "$SW5_B/inst" remote add origin "$SW5_B/remote.git" || SW5_OK=0
bd_cut "$SW5_B/inst" 0002 alpha ACTIVE a@x.test; bd_cut "$SW5_B/inst" 0003 beta ACTIVE b@x.test; bd_cut "$SW5_B/inst" 0004 gamma ACTIVE c@x.test
jq '.specs["0004"].status = "act\u001b[2Jive"' "$SW5_B/inst/.claude/status.json" > "$SW5_B/st.json" && cp "$SW5_B/st.json" "$SW5_B/inst/.claude/status.json"
git -C "$SW5_B/inst" add -A && git -C "$SW5_B/inst" commit -q --no-verify -m "docs: three flips on the trunk" || SW5_OK=0
for SW5_S in 0002-alpha 0004-gamma; do
  git -C "$SW5_B/inst" branch "spec/$SW5_S" && git -C "$SW5_B/inst" push -q --no-verify origin main "spec/$SW5_S" > /dev/null 2>&1 || SW5_OK=0
  git -C "$SW5_B/inst" checkout -q "spec/$SW5_S" && bd_owns "$SW5_B/inst" "specs/$SW5_S.md" src/core.js && git -C "$SW5_B/inst" add -A && git -C "$SW5_B/inst" commit -q --no-verify -m "feat: core" \
    && git -C "$SW5_B/inst" push -q --no-verify origin "spec/$SW5_S" > /dev/null 2>&1 || SW5_OK=0
  git -C "$SW5_B/inst" checkout -q main
done
private_copy -q "$SW5_B/remote.git" "$SW5_B/b" 2>/dev/null && bd_config "$SW5_B/b" b@x.test || SW5_OK=0
bash "$ROOT/scripts/board.sh" --dir "$SW5_B/b" --owns src/core.js --spec 0003 > "$SW5_B/hit.out" 2>&1
if [[ "$SW5_OK" -eq 1 ]] && grep -qx '  - spec 0002-alpha (active), driver a@x.test, branch spec/0002-alpha' "$SW5_B/hit.out"; then ok "0237 r5 sweep control: the board prints an ordinary spec status as it did"
else bad "0237 r5 sweep control: the board prints an ordinary spec status as it did" "setup $SW5_OK; $(head -c 300 "$SW5_B/hit.out")"; fi
if [[ "$SW5_OK" -eq 1 ]] && grep -q '  - spec 0004-gamma (' "$SW5_B/hit.out" && ! sw5_raw "$SW5_B/hit.out"; then ok "0237 r5 sweep: the board prints a spec status carrying ESC bounded"
else bad "0237 r5 sweep: the board prints a spec status carrying ESC bounded" "setup $SW5_OK; raw ESC, or the line is gone"; fi
# spec-hash.sh: the recorded hash in the drift refusal, and the spec path in the untracked refusal
SW5_H="$SW5/sh"; git init -q -b main "$SW5_H"; mkdir -p "$SW5_H/specs"
printf '# Spec 0001\nStatus: ACTIVE\nSpec-hash: abc123\nOwns: src/a\n\n## Closing report\n' > "$SW5_H/specs/0001-a.md"
printf '# Spec 0002\nStatus: ACTIVE\nSpec-hash: x\033[2Jy\nOwns: src/a\n\n## Closing report\n' > "$SW5_H/specs/0002-b.md"
git -C "$SW5_H" add specs; git -C "$SW5_H" -c user.email=t@t -c user.name=t commit -qm s
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SW5_H/specs/0001-a.md" > "$SW5/sh1.out" 2>&1
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SW5_H/specs/0002-b.md" > "$SW5/sh2.out" 2>&1
printf 'x\n' > "$SW5_H/specs/0003-c.md"; printf 'x\n' > "$SW5_H/specs/$(printf '0004-d\342\200\256.md')"
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SW5_H/specs/0003-c.md" > "$SW5/sh3.out" 2>&1
bash "$ROOT/scripts/spec-hash.sh" --refresh-owns "$SW5_H/specs/$(printf '0004-d\342\200\256.md')" > "$SW5/sh4.out" 2>&1
if grep -q 'recorded Spec-hash (abc123 against ' "$SW5/sh1.out" && grep -qF "$SW5_H/specs/0003-c.md is not tracked" "$SW5/sh3.out"; then ok "0237 r5 sweep control: spec-hash prints an ordinary recorded hash and an ordinary spec path as it did"
else bad "0237 r5 sweep control: spec-hash prints an ordinary recorded hash and an ordinary spec path as it did" "$(head -c 200 "$SW5/sh1.out") / $(head -c 200 "$SW5/sh3.out")"; fi
if grep -q 'recorded Spec-hash (' "$SW5/sh2.out" && grep -q 'is not tracked' "$SW5/sh4.out" && ! sw5_raw "$SW5/sh2.out" && ! sw5_raw "$SW5/sh4.out"; then ok "0237 r5 sweep: spec-hash prints a recorded hash carrying ESC and a spec path carrying U+202E bounded"
else bad "0237 r5 sweep: spec-hash prints a recorded hash carrying ESC and a spec path carrying U+202E bounded" "raw bytes, or a refusal is gone"; fi
# spec-attest.sh: the custody, after a signed write
if command -v ssh-keygen >/dev/null 2>&1 && ssh-keygen -q -t ed25519 -N '' -f "$SW5/key" > /dev/null 2>&1; then
  sw5_at() { # sw5_at <dir> <custody>
    git init -q -b main "$1"; mkdir -p "$1/specs" "$1/.claude"; jq -n --arg c "$2" '{"attestation":{"required":true,"custody":$c}}' > "$1/.claude/sdd.json"
    printf '# Spec 0001\nStatus: ACTIVE\n\n## Closing report\n' > "$1/specs/0001-thing.md"
    ( cd "$1" && bash "$ROOT/scripts/spec-attest.sh" --key "$SW5/key" --approver t@example.invalid specs/0001-thing.md ) > "$1.out" 2>&1
  }
  sw5_at "$SW5/at-ctl" signer; sw5_at "$SW5/at" "$(printf 'sign\033[31mer')"
  if grep -qx '  custody:  signer' "$SW5/at-ctl.out"; then ok "0237 r5 sweep control: spec-attest prints an ordinary custody as it did"
  else bad "0237 r5 sweep control: spec-attest prints an ordinary custody as it did" "$(head -c 300 "$SW5/at-ctl.out")"; fi
  if grep -q '  custody:  sign' "$SW5/at.out" && ! sw5_raw "$SW5/at.out"; then ok "0237 r5 sweep: spec-attest prints a custody carrying ESC bounded"
  else bad "0237 r5 sweep: spec-attest prints a custody carrying ESC bounded" "raw ESC, or the line is gone: $(head -c 200 "$SW5/at.out" | LC_ALL=C tr -c ' -~' '?')"; fi
else skip "0237 r5 sweep: spec-attest's custody row, ssh-keygen is not available to sign here"; fi
fi
# <<< SHARD-END sweep-print-0237

# >>> SHARD-BEGIN audit-tool-died tier=push cost=3
if shard_region audit-tool-died; then
# A TOOL THAT FAILS WHILE THE AUDIT READS ITS ROLES. The roles are normalised by tr before the walk; a tr
# that dies there left a role empty, the walk then judged no commit against it, and the audit read a trunk
# with a feature commit on it clean at exit 0. Each case runs a trunk with one such commit under a tr
# wrapper that dies on one form only, and reads exit 2 with the toolchain refusal named.
td_i="$WORK/td-i"; git_init "$td_i"; mkdir -p "$td_i/.claude" "$td_i/src" "$WORK/td-bin"
printf '{"trunk":"main","roles":{"src":"src","tests":"tests"},"plugin":{"version":"2.18.0"}}\n' > "$td_i/.claude/sdd.json"
ac_commit "$td_i" adopt; printf 'x\n' > "$td_i/src/a"; ac_commit "$td_i" "feature straight on the trunk"
td_real="$(command -v tr)"
printf '#!/bin/sh\ncase "${TD_KILL:-}" in\n  s) [ "$1" = "-s" ] && exit 137 ;;\n  u) [ "$1" = "[:upper:]" ] || [ "$2" = "[:upper:]" ] && exit 137 ;;\nesac\nexec "%s" "$@"\n' "$td_real" > "$WORK/td-bin/tr"
chmod +x "$WORK/td-bin/tr"
td_case() { # td_case <form> <label>
  local o rc
  o="$(TD_KILL="$1" PATH="$WORK/td-bin:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$td_i" 2>&1)"; rc=$?
  if [[ "$rc" -eq 2 ]] && grep -qF '[SLH-NO-TOOLCHAIN]: tr cannot be used here (it is installed but does not work)' <<< "$o"; then ok "0241 row 4: $2 exits 2 with the toolchain refusal"
  else bad "0241 row 4: $2 exits 2 with the toolchain refusal" "rc $rc: $(ac_detail "$o")"; fi
}
# Since spec 0250 the roles are normalised in the shell (slh_role_norm_v), so no tr -s runs: a tr that
# dies on -s changes nothing, and the feature commit is refused as with a working tr.
td_o="$(TD_KILL=s PATH="$WORK/td-bin:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$td_i" 2>&1)"; td_rc=$?
if [[ "$td_rc" -eq 1 ]] && grep -qF '[SLH-DIRECT-COMMIT]' <<< "$td_o"; then ok "0241 row 4: a tr -s that dies changes nothing, the roles read in the shell, and the feature commit is refused"
else bad "0241 row 4: a tr -s that dies changes nothing, the roles read in the shell, and the feature commit is refused" "rc $td_rc: $(ac_detail "$td_o")"; fi
td_case u "a tr that dies on the case probe and the case fold"
# with --record: the run whose tr died writes nothing, so the next healthy run still reads the feature commit
ar_copy "$td_i" "$WORK/td-r"
TD_KILL=u PATH="$WORK/td-bin:$PATH" ar_run "$WORK/td-r" --record; td_rc1="$AR_RC"
ar_run "$WORK/td-r" --record
if [[ "$td_rc1" -eq 2 && "$AR_RC" -eq 1 ]] && grep -q 'VIOLATION' <<< "$AR_OUT"; then ok "0241 row 4: after a --record run whose tr died, the next healthy run still refuses the feature commit"
else bad "0241 row 4: after a --record run whose tr died, the next healthy run still refuses the feature commit" "rc $td_rc1 then $AR_RC: $(ac_detail "$AR_OUT")"; fi
fi
# <<< SHARD-END audit-tool-died

# >>> SHARD-BEGIN audit-record-0233 tier=slow cost=134
if shard_region audit-record-0233; then
# THE RECORD OF COMMITS AUDITED CLEAN (spec 0233, design A, the validator's conditions a to h). Each case
# starts from its own copy of one 8-merge trunk, so no case removes anything.
ac_hist "$WORK/ar-base" 8
ar_run "$WORK/ar-base"; AR_PLAIN="$(ar_norm "$AR_OUT")"; AR_PLAIN_RC="$AR_RC"

# (a) no flag, no record: a run by hand neither reads nor writes it
ar_copy "$WORK/ar-base" "$WORK/ar-a"; ar_run "$WORK/ar-a"
if [[ ! -e "$(ar_rec "$WORK/ar-a")" && "$(ar_norm "$AR_OUT")" == "$AR_PLAIN" ]]; then ok "0233 record (a): without --record no record is written"
else bad "0233 record (a): without --record no record is written" "$(ls -la "$WORK/ar-a/.git/setlist" 2>&1 | head -2)"; fi

# (h) the first --record run is the full walk byte for byte; the second replays every commit and says so
ar_copy "$WORK/ar-base" "$WORK/ar-h"; ar_run "$WORK/ar-h" --record; AR_1="$AR_OUT"; AR_1RC="$AR_RC"
ar_run "$WORK/ar-h" --record; AR_2="$AR_OUT"; AR_2RC="$AR_RC"
AR_N="$(awk 'END { print NR }' "$(ar_rec "$WORK/ar-h")")"
if [[ "$(ar_norm "$AR_1")" == "$AR_PLAIN" && "$AR_1RC" -eq "$AR_PLAIN_RC" && "$AR_2RC" -eq "$AR_PLAIN_RC" && "$(ar_norm "$AR_2")" == "$AR_PLAIN" ]] \
   && grep -q "($AR_N replayed from this clone's record)" <<< "$AR_2"; then
  ok "0233 record (h): a replay prints the full walk, its since: line naming the $AR_N commits replayed"
else bad "0233 record (h): a replay prints the full walk, its since: line naming the commits replayed" "$(diff <(printf '%s\n' "$AR_PLAIN") <(ar_norm "$AR_2") | head -4 | tr '\n' ' ')"; fi

# A red here keeps the audit's exit code, its size, the diff against the full walk and its first lines (spec 0239,
# intake row 37): a record case red on the guest printed only its since: line, so a crash and a wrong replay read alike.
ar_why() { # ar_why: the last ar_run's evidence, one line
  printf 'rc %s; %s bytes; the diff against the full walk: [%s]; the output: [%s]' "$AR_RC" "${#AR_OUT}" \
    "$(diff <(printf '%s\n' "$AR_PLAIN") <(ar_norm "$AR_OUT") | head -4 | tr '\n' ' ' | cut -c1-200)" "$(printf '%s' "$AR_OUT" | head -3 | tr '\n' '|' | cut -c1-200)"
}
# (f) states that change nothing but the cost: absent (above), malformed, another key, a short id, unreadable, unwritable
ar_state() { # ar_state <label> <dir>: the --record run reads as the full walk
  ar_run "$2" --record
  if [[ "$AR_RC" -eq "$AR_PLAIN_RC" && "$(ar_norm "$AR_OUT")" == "$AR_PLAIN" ]]; then ok "0233 record (f): $1 changes nothing but the cost"
  else bad "0233 record (f): $1 changes nothing but the cost" "$(ar_why)"; fi
}
AR_KEY="$(ar_key "$WORK/ar-h")"; AR_ZERO=0000000000000000000000000000000000000000
ar_copy "$WORK/ar-base" "$WORK/ar-f1"; mkdir -p "$WORK/ar-f1/.git/setlist"; printf 'not a record\n\001\002 c\n' > "$(ar_rec "$WORK/ar-f1")"; ar_state "a malformed record" "$WORK/ar-f1"
ar_copy "$WORK/ar-h" "$WORK/ar-f2"; { printf 'setlist-audit-record 1 %s\n' "$AR_KEY"; awk -v z="$AR_ZERO" '{ $1 = z; print }' "$(ar_rec "$WORK/ar-h")"; } > "$(ar_rec "$WORK/ar-f2")"; ar_state "a record whose lines carry another key, under any header line" "$WORK/ar-f2"
ar_copy "$WORK/ar-h" "$WORK/ar-f7"; awk -v z="$AR_ZERO" 'NR % 2 == 0 { $1 = z } { print }' "$(ar_rec "$WORK/ar-h")" > "$(ar_rec "$WORK/ar-f7")"
AR_OWN="$(awk -v k="$AR_KEY" '$1 == k' "$(ar_rec "$WORK/ar-f7")" | awk 'END { print NR }')"; ar_run "$WORK/ar-f7" --record
if [[ "$(ar_norm "$AR_OUT")" == "$AR_PLAIN" ]] && grep -q "($AR_OWN replayed from" <<< "$AR_OUT"; then ok "0233 record (f): two keys interleaved replay only the current key lines ($AR_OWN)"
else bad "0233 record (f): two keys interleaved replay only the current key lines" "$AR_OWN expected; $(ar_why)"; fi
# a line that is not this trunk's own hides nothing: a direct commit named clean under another key, and by twelve
# characters of its id, is refused still; named by its whole id under the key, the line is one the audit believes.
ar_copy "$WORK/ar-h" "$WORK/ar-d"; printf 'x\n' > "$WORK/ar-d/src/direct.js"; ac_commit "$WORK/ar-d" "feature straight on the trunk"
AR_D="$(git -C "$WORK/ar-d" rev-parse main)"; AR_DBAD=""
for AR_L in "$AR_KEY $AR_D" "$AR_ZERO $AR_D" "$AR_KEY ${AR_D:0:12}"; do
  { cat "$(ar_rec "$WORK/ar-h")"; printf '%s c\n' "$AR_L"; } > "$(ar_rec "$WORK/ar-d")"; ar_run "$WORK/ar-d" --record
  if [[ "$AR_L" == "$AR_KEY $AR_D" ]]; then [[ "$AR_RC" -eq 0 ]] || bad "0233 record (f) fixture: a whole line is believed" "$(ar_why)"
  elif [[ "$AR_RC" -ne 1 ]] || ! grep -q "SLH-DIRECT-COMMIT" <<< "$AR_OUT"; then AR_DBAD="$AR_DBAD [${AR_L:0:8} ${#AR_L}]: $(ar_why)"; fi
done
if [[ -z "$AR_DBAD" ]]; then ok "0233 record (f): a direct commit named clean under another key, or by a short id, is refused still"
else bad "0233 record (f): a direct commit named clean under another key, or by a short id, is refused still" "$AR_DBAD"; fi
ar_copy "$WORK/ar-base" "$WORK/ar-f4"; mkdir -p "$WORK/ar-f4/.git/setlist"; printf '%s %s' "$AR_KEY" "$(git -C "$WORK/ar-f4" rev-parse main~2)" > "$(ar_rec "$WORK/ar-f4")"; ar_run "$WORK/ar-f4" --record
if [[ "$(ar_norm "$AR_OUT")" == "$AR_PLAIN" ]] && ! grep -q 'replayed from' <<< "$AR_OUT"; then ok "0233 record (e): a torn last line is ignored and the walk reads as before"; else bad "0233 record (e): a torn last line is ignored and the walk reads as before" "$(ar_why)"; fi
ar_copy "$WORK/ar-h" "$WORK/ar-f5"; chmod 000 "$(ar_rec "$WORK/ar-f5")"
if [[ -r "$(ar_rec "$WORK/ar-f5")" ]]; then skip "0233 record (f): an unreadable record: SKIPPED, this platform lets the owner read a mode-000 file"
else ar_state "an unreadable record" "$WORK/ar-f5"; fi
chmod 644 "$(ar_rec "$WORK/ar-f5")"
ar_copy "$WORK/ar-base" "$WORK/ar-f6"; mkdir -p "$WORK/ar-f6/.git/setlist"; chmod 555 "$WORK/ar-f6/.git/setlist"
if ( : > "$WORK/ar-f6/.git/setlist/probe" ) 2>/dev/null; then skip "0233 record (f): an unwritable record: SKIPPED, this platform lets the owner write a mode-555 directory"
else ar_state "an unwritable record directory" "$WORK/ar-f6"; fi
chmod 755 "$WORK/ar-f6/.git/setlist"

# (b) every configuration input in the key moves the key: the roles, the trunk, the rule baseline, diff.renames
ar_keycase() { # ar_keycase <label> <dir>: after the change, a --record run writes under a new key
  ar_run "$2" --record
  if [[ "$(ar_key "$2")" != "$AR_KEY" && "$(ar_key "$2")" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]]; then ok "0233 record (b): $1 changes the key"
  else bad "0233 record (b): $1 changes the key" "$(ar_key "$2")"; fi
}
ar_copy "$WORK/ar-h" "$WORK/ar-b1"; git -C "$WORK/ar-b1" config diff.renames false; ar_keycase "diff.renames" "$WORK/ar-b1"
ar_copy "$WORK/ar-h" "$WORK/ar-b2"; jq '.roles.docs = "docs"' "$WORK/ar-b2/.claude/sdd.json" > "$WORK/ar-b2.json" && cp "$WORK/ar-b2.json" "$WORK/ar-b2/.claude/sdd.json"; ac_commit "$WORK/ar-b2" "roles gain docs"
ar_run "$WORK/ar-b2" --record
if [[ "$(ar_key "$WORK/ar-b2")" != "$AR_KEY" ]] && grep -q 'SLH-DIRECT-COMMIT' <<< "$AR_OUT"; then
  ok "0233 record (b): a roles change moves the key, and a docs commit recorded clean is judged again and refused"
else bad "0233 record (b): a roles change moves the key, and a docs commit recorded clean is judged again and refused" "$(grep -E 'since:|^audited' <<< "$AR_OUT" | tr '\n' ' ')"; fi
ar_copy "$WORK/ar-h" "$WORK/ar-b3"; jq --arg b "$(git -C "$WORK/ar-b3" rev-parse main~4)" '.audit.baseline = $b' "$WORK/ar-b3/.claude/sdd.json" > "$WORK/ar-b3.json" && cp "$WORK/ar-b3.json" "$WORK/ar-b3/.claude/sdd.json"; ac_commit "$WORK/ar-b3" "a declared baseline"
ar_keycase "the rule baseline" "$WORK/ar-b3"
ar_copy "$WORK/ar-h" "$WORK/ar-b4"; git -C "$WORK/ar-b4" branch -q trunk main; jq '.trunk = "trunk"' "$WORK/ar-b4/.claude/sdd.json" > "$WORK/ar-b4.json" && cp "$WORK/ar-b4.json" "$WORK/ar-b4/.claude/sdd.json"; ac_commit "$WORK/ar-b4" "the trunk renamed"
git -C "$WORK/ar-b4" branch -qf trunk main
AR_T="$(git -C "$WORK/ar-b4" rev-parse trunk)"; bash "$SCRIPTS/trunk-audit.sh" "$WORK/ar-b4" --until "$AR_T" --config-from "$AR_T" --remote-tip "$AR_T~1" --record >/dev/null 2>&1
if [[ "$(ar_key "$WORK/ar-b4")" != "$AR_KEY" ]]; then ok "0233 record (b): the trunk changes the key"; else bad "0233 record (b): the trunk changes the key" "$(ar_key "$WORK/ar-b4")"; fi
# (b) THE INPUTS THAT CARRY AN UPGRADE MOVE THE KEY TOO (spec 0237, fix round 5, leg 6 F8 and 0237-L3-F5, the
# validator C49 item 2i): the bytes of the audit and of the library it reads, a tool it runs, and the git version.
# Each change runs the audit against a copy of the recorded trunk, and must write a new key and replay nothing.
ar_upkey() { # ar_upkey <label> <dir> <audit script> [<PATH prefix>]
  local tip r o
  tip="$(git -C "$2" rev-parse main)"; r="$(git -C "$2" rev-parse main~1)"
  o="$(PATH="${4:+$4:}$PATH" bash "$3" "$2" --until "$tip" --config-from "$tip" --remote-tip "$r" --record 2>&1)"
  if [[ "$(ar_key "$2")" != "$AR_KEY" && "$(ar_key "$2")" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]] && ! grep -q 'replayed from' <<< "$o"; then ok "0237 r5 record (b): $1 changes the key and replays nothing"
  else bad "0237 r5 record (b): $1 changes the key and replays nothing" "key $(ar_key "$2"); $(grep -m1 'since:' <<< "$o")"; fi
}
for AR_U in audit lib; do
  mkdir -p "$WORK/ar-u-$AR_U/scripts" "$WORK/ar-u-$AR_U/templates/git-hooks"
  cp "$SCRIPTS/trunk-audit.sh" "$WORK/ar-u-$AR_U/scripts/"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$WORK/ar-u-$AR_U/templates/git-hooks/"
done
printf '# one byte more\n' >> "$WORK/ar-u-audit/scripts/trunk-audit.sh"; printf '# one byte more\n' >> "$WORK/ar-u-lib/templates/git-hooks/setlist-hook-lib.sh"
ar_copy "$WORK/ar-h" "$WORK/ar-k1"; ar_upkey "a change to the bytes of the audit" "$WORK/ar-k1" "$WORK/ar-u-audit/scripts/trunk-audit.sh"
ar_copy "$WORK/ar-h" "$WORK/ar-k2"; ar_upkey "a change to the bytes of the library" "$WORK/ar-k2" "$WORK/ar-u-lib/scripts/trunk-audit.sh"
mkdir -p "$WORK/ar-wsed" "$WORK/ar-wgit"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$(type -P sed)" > "$WORK/ar-wsed/sed"; chmod +x "$WORK/ar-wsed/sed"
printf '#!/bin/sh\ncase "$1" in --version) echo "git version 9.99.0"; exit 0 ;; esac\nexec "%s" "$@"\n' "$(type -P git)" > "$WORK/ar-wgit/git"; chmod +x "$WORK/ar-wgit/git"
ar_copy "$WORK/ar-h" "$WORK/ar-k3"; ar_upkey "another sed on PATH" "$WORK/ar-k3" "$SCRIPTS/trunk-audit.sh" "$WORK/ar-wsed"
ar_copy "$WORK/ar-h" "$WORK/ar-k4"; ar_upkey "another git (its file and its version)" "$WORK/ar-k4" "$SCRIPTS/trunk-audit.sh" "$WORK/ar-wgit"

# (e) a killed walk keeps what it judged: git killed at the fifth commit read, then the next run judges the rest
AR_REALGIT="$(command -v git)"; mkdir -p "$WORK/ar-bin"
printf '#!/bin/sh\ncase "$*" in *"rev-list --parents -n1"*) n=$(cat "$AR_CTR" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" > "$AR_CTR"; [ "$n" -ge 5 ] && [ -n "$AR_KILL" ] && exit 139 ;; esac\nexec "%s" "$@"\n' "$AR_REALGIT" > "$WORK/ar-bin/git"; chmod +x "$WORK/ar-bin/git"
ar_copy "$WORK/ar-base" "$WORK/ar-e"
AR_TIP="$(git -C "$WORK/ar-e" rev-parse main)"; AR_R="$(git -C "$WORK/ar-e" rev-parse main~1)"
AR_CTR="$WORK/ar-ctr1" AR_KILL=1 PATH="$WORK/ar-bin:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$WORK/ar-e" --until "$AR_TIP" --config-from "$AR_TIP" --remote-tip "$AR_R" --record > "$WORK/ar-e1.out" 2>&1; AR_E1=$?
AR_KEPT="$(awk 'END { print NR }' "$(ar_rec "$WORK/ar-e")")"
AR_CTR="$WORK/ar-ctr2" AR_KILL="" PATH="$WORK/ar-bin:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$WORK/ar-e" --until "$AR_TIP" --config-from "$AR_TIP" --remote-tip "$AR_R" --record > "$WORK/ar-e2.out" 2>&1; AR_E2=$?
AR_ALL="$(git -C "$WORK/ar-e" rev-list --first-parent --count "$AR_TIP" --not "$(git -C "$WORK/ar-e" log --format=%H --diff-filter=A -- .claude/sdd.json | tail -n1)")"
if [[ "$AR_E1" -eq 2 && "$AR_KEPT" -eq 4 && "$AR_E2" -eq "$AR_PLAIN_RC" && "$(cat "$WORK/ar-ctr2")" -eq $((AR_ALL - AR_KEPT)) ]] && grep -q "(4 replayed" "$WORK/ar-e2.out"; then
  ok "0233 record (e): a walk killed at its fifth commit keeps four, and the next run judges only the other $((AR_ALL - 4))"
else bad "0233 record (e): a walk killed at its fifth commit keeps four, and the next run judges only the rest" "rc $AR_E1 then $AR_E2, kept $AR_KEPT, judged $(cat "$WORK/ar-ctr2" 2>/dev/null) of $AR_ALL"; fi

# (g) worktrees share the record through the common git directory
ar_copy "$WORK/ar-base" "$WORK/ar-g"; git -C "$WORK/ar-g" worktree add -q "$WORK/ar-g-wt" -b wt main >/dev/null 2>&1
ar_run "$WORK/ar-g-wt" --record; ar_run "$WORK/ar-g" --record
if [[ -f "$(ar_rec "$WORK/ar-g")" && ! -e "$WORK/ar-g-wt/.git/setlist" ]] && grep -q 'replayed from' <<< "$AR_OUT"; then
  ok "0233 record (g): a worktree writes the common record, and the main checkout replays it"
else bad "0233 record (g): a worktree writes the common record, and the main checkout replays it" "$(grep since: <<< "$AR_OUT")"; fi
# R2: a merge the merge-tree arm did not compare is never recorded (no private object directory: mktemp fails)
mkdir -p "$WORK/ar-nomk"; printf '#!/bin/sh\nexit 1\n' > "$WORK/ar-nomk/mktemp"; chmod +x "$WORK/ar-nomk/mktemp"
ac_hist "$WORK/ar-r2" 2; AR_TIP="$(git -C "$WORK/ar-r2" rev-parse main)"
PATH="$WORK/ar-nomk:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$WORK/ar-r2" --until "$AR_TIP" --remote-tip "$AR_TIP~1" --record > "$WORK/ar-r2.out" 2>&1
AR_MERGED=0; for AR_M in $(git -C "$WORK/ar-r2" rev-list --merges main); do grep -q " $AR_M c$" "$(ar_rec "$WORK/ar-r2")" && AR_MERGED=1; done
if grep -q 'no private object directory' "$WORK/ar-r2.out" && [[ "$AR_MERGED" -eq 0 ]] && [[ -s "$(ar_rec "$WORK/ar-r2")" ]]; then
  ok "0233 record (R2): with the merge-tree arm skipped, neither merge is recorded, and the docs commits are"
else bad "0233 record (R2): with the merge-tree arm skipped, neither merge is recorded" "merged=$AR_MERGED: $(grep -c . "$(ar_rec "$WORK/ar-r2")" 2>/dev/null) lines, $(grep -o 'SLH-MERGE-EDIT[^]]*' "$WORK/ar-r2.out" | head -1)"; fi
# R3: the audit called by a relative path writes under the key the absolute path gives
ar_copy "$WORK/ar-base" "$WORK/ar-r3a"; ar_copy "$WORK/ar-base" "$WORK/ar-r3b"; ar_run "$WORK/ar-r3a" --record
AR_TIP="$(git -C "$WORK/ar-r3b" rev-parse main)"
( cd "$SCRIPTS/.." && bash scripts/trunk-audit.sh "$WORK/ar-r3b" --until "$AR_TIP" --config-from "$AR_TIP" --remote-tip "$AR_TIP~1" --record >/dev/null 2>&1 )
if [[ -s "$(ar_rec "$WORK/ar-r3b")" && "$(ar_key "$WORK/ar-r3b")" == "$(ar_key "$WORK/ar-r3a")" ]]; then ok "0233 record (R3): a relative call writes under the key an absolute call gives"
else bad "0233 record (R3): a relative call writes under the key an absolute call gives" "$(ar_key "$WORK/ar-r3b" 2>&1) against $(ar_key "$WORK/ar-r3a")"; fi

# (d) the common push costs a fixed number of processes whatever the record holds: a trunk recorded up to its
# last merge, then the push of that merge and its docs commit, at 4 merges and at 8
ac_bin "$WORK/ar-cbin"
for AR_M in 4 8; do
  ac_hist "$WORK/ar-d$AR_M" "$AR_M"
  AR_T2="$(git -C "$WORK/ar-d$AR_M" rev-parse main~2)"
  # recorded under the same wrappers: the tools are in the key, so a record made under other tools is not read
  AC_COUNT="$WORK/ar-d$AR_M.first" PATH="$WORK/ar-cbin:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$WORK/ar-d$AR_M" --until "$AR_T2" --config-from "$AR_T2" --remote-tip "$AR_T2~1" --record >/dev/null 2>&1
  AR_TIP="$(git -C "$WORK/ar-d$AR_M" rev-parse main)"
  AC_COUNT="$WORK/ar-d$AR_M.count"; : > "$AC_COUNT"
  AC_COUNT="$AC_COUNT" PATH="$WORK/ar-cbin:$PATH" bash "$SCRIPTS/trunk-audit.sh" "$WORK/ar-d$AR_M" --until "$AR_TIP" --config-from "$AR_TIP" --remote-tip "$AR_T2" --record > "$WORK/ar-d$AR_M.out" 2>&1
  eval "AR_D$AR_M=\$(awk 'END { print NR }' \"\$AC_COUNT\")"
done
if [[ "$AR_D4" -le 120 && "$AR_D8" -le $((AR_D4 + 4)) ]] && grep -q "replayed from" "$WORK/ar-d8.out"; then
  ok "0233 record (d): the common push starts at most 120 processes and no more at 8 merges than at 4 ($AR_D4, $AR_D8)"
else bad "0233 record (d): the common push starts at most 120 processes and no more at 8 merges than at 4" "$AR_D4 and $AR_D8: $(grep since: "$WORK/ar-d8.out")"; fi

# (i) THE COMPACTION KEEPS ONLY WHAT THE READER NAMES (spec 0235, 0233's compaction line): a line of the
# current key whose id is not hex is "other" to the reader, so the compaction drops it, and the file is
# rewritten once and not again (the same inode across the next run).
ar_copy "$WORK/ar-h" "$WORK/ar-i"; printf '%s %s c\n' "$AR_KEY" "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz" >> "$(ar_rec "$WORK/ar-i")"
ar_run "$WORK/ar-i" --record; AR_I1="$(ls -i "$(ar_rec "$WORK/ar-i")" | awk '{ print $1 }')"
ar_run "$WORK/ar-i" --record; AR_I2="$(ls -i "$(ar_rec "$WORK/ar-i")" | awk '{ print $1 }')"
if [[ -n "$AR_I1" && "$AR_I1" == "$AR_I2" ]] && ! grep -q zzzz "$(ar_rec "$WORK/ar-i")"; then
  ok "0235 compaction: a current-key line with an id that is not hex is dropped once and the record is not rewritten again"
else bad "0235 compaction: a current-key line with an id that is not hex is dropped once and the record is not rewritten again" "inode $AR_I1 then $AR_I2; the line kept: $(grep -c zzzz "$(ar_rec "$WORK/ar-i")")"; fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 28 did
# <<< SHARD-END audit-record-0233
