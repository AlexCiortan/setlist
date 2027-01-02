# shellcheck shell=bash
# Shard 43: answers and the trunk read strictly (spec 0272). Sourced by test/run-tests.sh.
#
# =============================================================================
# FOUR REGIONS, ONE ROW OR CRITERION PER CASE, EACH NAMING THE BREAK IT CATCHES. The answers file is read by one
# pass that takes a line only as key=value with a key the stamp reads; a tag named like the trunk changes no decision
# of the forge check, the forge add, the stamp, the refresh, the merge gate or the scope hook; the forge check runs the
# trunk's own audit and asks the trunk's push-gate rule; a commit hook that reads nothing from git refuses. The s36_*
# helpers of shard 36 and the f63_* helpers of shard 40 are read here. Every stamp runs under a scratch HOME with the
# session variables unset; a shim stands first on the PATH of the one command under test and nowhere else.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
s72_tagged() { # s72_tagged <dir>: a repository on main with one empty commit (no file, so a new stamp takes it) and a tag named main
  s36_git "$1" && git -C "$1" -c core.hooksPath=/dev/null commit -q --allow-empty -m seed && git -C "$1" tag main
}
s72_ans() { # s72_ans <dir> <answers, printf %b> -> S36_RC, S36_OUT: an empty repository, the answers as given
  s36_git "$1"; s36_stamp "$1" "$2"
}
s72_cfg() { jq -r "$2" "$1/.claude/sdd.json" 2>/dev/null; } # s72_cfg <dir> <filter>
s72_refused() { # s72_refused <label> <dir> <line number>: refused by name with the line, nothing written
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-ANSWER-INVALID] answers: line $3"* && ! -e "$2/.claude" ]] \
    || F72_BAD="$F72_BAD [$1: $(s36_why)]"
}
S72_A='project_name=S72\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n'
s72_hook() { # s72_hook <instance> <hook> <shim dir or -> -> S36_RC, S36_OUT: the hook run by bash from the checkout, as shard 40 runs one
  f63_run "$3" dfl bash -c 'cd "$1" && bash ".githooks/$2"' _ "$1" "$2"
}

# >>> SHARD-BEGIN answers-shape-0272 tier=push cost=8
if shard_region answers-shape-0272; then
printf '\n== an answers line the stamp does not take is refused by name (spec 0272) ==\n'
F72="$WORK/f72a"; mkdir -p "$F72"; B72=$'\xef\xbb\xbf'
F72_BAD=""; F62_BAD=""; s72_ans "$F72/bomp" "${B72}profile=solo\n$S72_A"; s72_refused profile "$F72/bomp" 1
s72_ans "$F72/bomt" "${B72}trunk=main\n$S72_A"; s72_refused trunk "$F72/bomt" 1
s36_verdict "0272 SL2-3: a byte-order mark before the first answer is refused naming line 1, where profile= and trunk= fell to their defaults" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""; F72_N=0
for F72_L in '"trunk"=develop' "'profile'=solo" '- trunk=develop' '* profile=solo' '\tprofile=solo' ' profile=solo' 'Stack=bash' 'profile:solo' 'export profile=solo' '- emdash_scan=yes' '"src_role"=lib'; do
  F72_N=$((F72_N + 1)); s72_ans "$F72/near$F72_N" "$S72_A$F72_L\n"; s72_refused "near $F72_N" "$F72/near$F72_N" 9
done
s36_verdict "0272 V:L27: a quoted key, a list dash or star, a blank, a capital, a colon or export before a key is refused naming its line, where any key with a default fell to it" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""; s72_ans "$F72/typo" "${S72_A}profle=solo\n"; s72_refused typo "$F72/typo" 9
s36_verdict "0272 V:L27 unknown key: a key the stamp does not read is refused naming its line, where a misspelled key fell to its default" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""; s72_ans "$F72/hash" "# answers\n$S72_A"; s72_refused hash "$F72/hash" 1
s36_verdict "0272 a hash line is refused naming its line, not passed over as a comment no writer makes" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""; s72_ans "$F72/crlf" "${S72_A//\\n/\\r\\n}"; s72_refused crlf "$F72/crlf" 1
s36_verdict "0272 a line ending in a carriage return (a file saved on Windows) is refused naming its line, where a value carried the byte" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
s72_ans "$F72/ok" "profile=solo\n$S72_A"; [[ "$S36_RC" -eq 0 && "$(s72_cfg "$F72/ok" .profile)" == solo ]] || F72_BAD="$F72_BAD [interview: $(s36_why)]"
s72_ans "$F72/okt" "trunk=main\n$S72_A"; [[ "$S36_RC" -eq 0 && "$(s72_cfg "$F72/okt" .trunk)" == main ]] || F72_BAD="$F72_BAD [trunk: $(s36_why)]"
s72_ans "$F72/okb" "\n   \n\t\nsizing=ordinary\nopusplan_verified=yes\nemdash_scan=yes\n$S72_A"; [[ "$S36_RC" -eq 0 && "$(s72_cfg "$F72/okb" .scans.emdash)" == true ]] || F72_BAD="$F72_BAD [blank lines, sizing, the older key: $(s36_why)]"
s36_verdict "0272 the interview's own lines, blank lines, sizing= and opusplan_verified= (written by releases up to 2.11.0) stamp as before" "$F72_BAD$F62_BAD"
fi; shard_region_end
# <<< SHARD-END answers-shape-0272

# >>> SHARD-BEGIN trunk-tag-0272 tier=push cost=20
if shard_region trunk-tag-0272; then
printf '\n== a tag named like the trunk changes no decision (spec 0272) ==\n'
F72="$WORK/f72t"; mkdir -p "$F72"; F72_BAD=""; F62_BAD=""
for F72_T in ok:develop ctl:nosuchname tag:main; do
  F72_D="$F72/fc-${F72_T%%:*}"; git init -q -b develop "$F72_D"; git -C "$F72_D" config user.email s72@example.invalid; git -C "$F72_D" config user.name S72
  mkdir "$F72_D/.claude"; printf '{"trunk":"%s"}\n' "${F72_T#*:}" > "$F72_D/.claude/sdd.json"; printf 'a\n' > "$F72_D/f"; s36_commit "$F72_D" init
  git -C "$F72_D" checkout -q -b feat; printf 'b\n' >> "$F72_D/f"; s36_commit "$F72_D" x
done
git -C "$F72/fc-tag" tag main develop
F72_RC=0; F72_O="$(s36_env bash "$ROOT/scripts/forge-check.sh" --base develop --head feat --instance "$F72/fc-tag" --forge none 2>&1)" || F72_RC=$?
[[ "$F72_RC" -eq 1 && "$F72_O" == *"[SLH-TRUNK-NOT-A-BRANCH]"* ]] || F72_BAD="$F72_BAD [tag: rc=$F72_RC $(printf '%s' "$F72_O" | tail -1)]"
F72_RC=0; s36_env bash "$ROOT/scripts/forge-check.sh" --base develop --head feat --instance "$F72/fc-ctl" --forge none >/dev/null 2>&1 || F72_RC=$?
[[ "$F72_RC" -eq 1 ]] || F72_BAD="$F72_BAD [control: rc=$F72_RC]"
F72_RC=0; s36_env bash "$ROOT/scripts/forge-check.sh" --base develop --head feat --instance "$F72/fc-ok" --forge none >/dev/null 2>&1 || F72_RC=$?
[[ "$F72_RC" -eq 0 ]] || F72_BAD="$F72_BAD [the real branch: rc=$F72_RC]"
s36_verdict "0272 SL2-4: a trunk named only by a tag is refused SLH-TRUNK-NOT-A-BRANCH by the forge check, where a pull request to the real branch passed as nothing to verify" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
s36_seed "$F72/add"; git -C "$F72/add" tag main
s36_stamp "$F72/add" 'profile=forge\n'; [[ "$S36_RC" -eq 0 && "$(s72_cfg "$F72/add" .trunk)" == main ]] || F72_BAD="$F72_BAD [forge add: trunk [$(s72_cfg "$F72/add" .trunk)] $(s36_why)]"
for F72_P in full solo; do
  s72_tagged "$F72/$F72_P"
  F72_X=""; [[ "$F72_P" == full ]] || F72_X='profile=solo\n'
  s36_stamp "$F72/$F72_P" "$F72_X$S72_A"; [[ "$S36_RC" -eq 0 && "$(s72_cfg "$F72/$F72_P" .trunk)" == main ]] || F72_BAD="$F72_BAD [$F72_P: $(s36_why)]"
done
s36_verdict "0272 V:L78: beside a tag named main the forge add records main and the full and solo stamps record it, where the add recorded heads/main and the stamps refused" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
F72_I="$F72/twin"; s36_full "$F72_I" 'trunk=main\n'
git -C "$F72_I" checkout -q -b feat; mkdir -p "$F72_I/src"; printf 'x = 1\n' > "$F72_I/src/a.py"; s36_commit "$F72_I" feat
git -C "$F72_I" checkout -q main; printf 'd\n' > "$F72_I/docs/d.md"; s36_commit "$F72_I" docs; git -C "$F72_I" tag main
F72_M="$(git -C "$F72_I" rev-parse refs/heads/main)"
F72_RC=0; F72_O="$(cd "$F72_I" && s36_env git merge --no-ff -m "merge feat" feat 2>&1)" || F72_RC=$?
[[ "$F72_RC" -ne 0 && "$F72_O" == *"[SLH-CLOSES-NO-SPEC]"* ]] || F72_BAD="$F72_BAD [merge onto main: rc=$F72_RC]"
git -C "$F72_I" merge --abort >/dev/null 2>&1; git -C "$F72_I" reset -q --hard "$F72_M"
git -C "$F72_I" checkout -q feat; F72_RC=0; ( cd "$F72_I" && s36_env git merge --no-ff -m "catch up" refs/heads/main ) >/dev/null 2>&1 || F72_RC=$?
[[ "$F72_RC" -eq 0 ]] || F72_BAD="$F72_BAD [catch-up into feat refused: rc=$F72_RC]"
git -C "$F72_I" checkout -q main
F72_RC=0; ( cd "$F72_I" && git -c merge.ff=true merge --squash feat >/dev/null 2>&1 ); F72_O="$(cd "$F72_I" && s36_env git commit -m "squash feat" 2>&1)" || F72_RC=$?
[[ "$F72_RC" -ne 0 && "$F72_O" == *"[SLH-CLOSES-NO-SPEC]"* ]] || F72_BAD="$F72_BAD [squash onto main: rc=$F72_RC]"
s36_verdict "0272 the merge-gate twin: beside a tag named main a merge or a squash of an unspecced change onto main is refused, where the gate read HEAD as heads/main and stood down" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
s36_seed "$F72/obs"; git -C "$F72/obs" tag main; printf 'y = 2\n' > "$F72/obs/src/b.py"; s36_commit "$F72/obs" second
F72_RC=0; F72_O="$(s36_env env -u LC_ALL -u LC_CTYPE LANG=en_US.UTF-8 bash "$ROOT/scripts/refresh-instance.sh" --observe --role src "$F72/obs" </dev/null 2>&1)" || F72_RC=$?
[[ "$F72_RC" -eq 0 && "$F72_O" == *"1 commit(s) on its first-parent line"* && "$F72_O" != *"nothing to read"* ]] || F72_BAD="$F72_BAD [observe beside a tag on the root: rc=$F72_RC $(printf '%s' "$F72_O" | grep -m1 -E 'range:|nothing to read|\[' | cut -c1-160)]"
s36_seed "$F72/loc"; git -C "$F72/loc" tag main
printf 'profile=forge\n' > "$F72/loc.answers"; F72_RC=0; s36_env env -u LC_ALL -u LC_CTYPE LANG=en_US.UTF-8 bash "$ROOT/scripts/stamp.sh" "$F72/loc.answers" "$F72/loc" >/dev/null 2>&1 || F72_RC=$?
[[ "$F72_RC" -eq 0 && "$(s72_cfg "$F72/loc" .trunk)" == main ]] || F72_BAD="$F72_BAD [forge add under UTF-8: rc=$F72_RC trunk [$(s72_cfg "$F72/loc" .trunk)]]"
s36_verdict "0272 bar 2: beside a tag named main on the root the refresh observes the one commit main carries after it, where it read the tag and found nothing to read, and, under LANG=en_US.UTF-8 with LC_ALL and LC_CTYPE unset, the forge add records main, where observe refused the trunk" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
f62_cfg "$F72_I" '.scaffolded = true'; git -C "$F72_I" checkout -q main
F72_O="$(cd "$F72_I" && jq -nc --arg p "$F72_I/src/c.py" '{tool_name:"Write", tool_input:{file_path:$p}}' | hook_in "$F72_I" | s36_env env CLAUDE_PROJECT_DIR="$F72_I" bash .claude/hooks/scope-hook.sh 2>/dev/null)"
[[ "$F72_O" == *SH-TRUNK-WRITE* ]] || F72_BAD="$F72_BAD [scope hook silent on main beside a tag]"
s36_verdict "0272 Q6: on the trunk beside a tag named main the scope hook still gives its trunk-write advisory, where it read the branch as heads/main and stood down" "$F72_BAD$F62_BAD"
fi; shard_region_end
# <<< SHARD-END trunk-tag-0272

# >>> SHARD-BEGIN forge-routes-0272 tier=push cost=19
if shard_region forge-routes-0272; then
printf '\n== the forge check reads the trunk for its own audit and its push-gate rule (spec 0272) ==\n'
F72="$WORK/f72f"; mkdir -p "$F72"; F72_BAD=""; F62_BAD=""
F72_I="$F72/aud"; s36_add "$F72_I"; mkdir -p "$F72_I/.claude/hooks"; cp "$ROOT/scripts/trunk-audit.sh" "$F72_I/.claude/hooks/trunk-audit.sh"; s36_commit "$F72_I" audit
s36_branch "$F72_I" out; git -C "$F72_I" rm -q .claude/hooks/trunk-audit.sh; s36_commit "$F72_I" out; s36_fc "$F72_I" out
[[ "$S36_RC" -eq 0 && "$S36_TOK" == PASS* && "$S36_ERR" == *"[FC-PROFILE-FORGE-OVER-SET]"* ]] || F72_BAD="$F72_BAD [audit taken out: $(s36_fwhy)]"
s36_verdict "0272 V:L64: a pull request that takes the audit out of a forge trunk that carries it is judged with the trunk's audit, where the check could not run" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
F72_I="$F72/capr"; s36_add "$F72_I"; jq -c '.mode = "Forge"' "$F72_I/.claude/stamp-record.json" > "$F72_I.r" && cat "$F72_I.r" > "$F72_I/.claude/stamp-record.json"; s36_commit "$F72_I" F
s36_branch "$F72_I" mend; jq -c '.mode = "forge"' "$F72_I/.claude/stamp-record.json" > "$F72_I.r" && cat "$F72_I.r" > "$F72_I/.claude/stamp-record.json"; s36_commit "$F72_I" mend; s36_fc "$F72_I" mend
[[ "$S36_RC" -eq 2 && "$S36_ERR" == *"[SLH-AUDIT-MISSING]"* && "$S36_ERR" == *"Next: have a person who may push to the trunk commit the mend there"* ]] || F72_BAD="$F72_BAD [Forge record mended: $(s36_fwhy)]"
F72_I="$F72/capp"; s36_add "$F72_I"; f62_cfg "$F72_I" '.profile = "Forge"'; s36_commit "$F72_I" P
s36_branch "$F72_I" mend; f62_cfg "$F72_I" '.profile = "forge"'; s36_commit "$F72_I" mend; s36_fc "$F72_I" mend
[[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[FC-NOT-AN-INSTANCE]"* && "$S36_ERR" == *"Next: have a person who may push to the trunk commit there a profile"* ]] || F72_BAD="$F72_BAD [Forge profile mended: $(s36_fwhy)]"
s36_verdict "0272 V:L64 spellings (Q3): a trunk whose record or config spells forge as Forge stays more than the forge set, and the refusal of its mend by pull request names the commit on the trunk, the one route there is" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
for F72_P in full solo; do
  F72_I="$F72/nj-$F72_P"; F72_X=""; [[ "$F72_P" == full ]] || F72_X='profile=solo\n'; s36_git "$F72_I"; s36_full "$F72_I" "${F72_X}trunk=main\n"
  cp "$F72_I/.claude/sdd.json" "$F72_I.good"; printf '{ not json\n' > "$F72_I/.claude/sdd.json"; s36_commit "$F72_I" broken
  s36_branch "$F72_I" repair; cat "$F72_I.good" > "$F72_I/.claude/sdd.json"; s36_commit "$F72_I" repair; s36_fc "$F72_I" repair
  [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[FC-NOT-AN-INSTANCE]"* && "$S36_ERR" != *REDIRECTS* ]] || F72_BAD="$F72_BAD [$F72_P: $(s36_fwhy)]"
  s36_branch "$F72_I" other; mkdir -p "$F72_I/docs"; printf 'o\n' > "$F72_I/docs/o.md"; s36_commit "$F72_I" other; s36_fc "$F72_I" other
  [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[FC-NOT-AN-INSTANCE]"* ]] || F72_BAD="$F72_BAD [$F72_P, the config left alone: $(s36_fwhy)]"
done
s36_verdict "0272 V:L69: a base whose config is not JSON is refused as a base with no readable trunk, by a pull request that repairs it or leaves it alone, where it was read as a recorded trunk the pull request redirected or as a trunk named by nothing" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
for F72_P in full solo; do
  F72_I="$F72/sc-$F72_P"; F72_X=""; [[ "$F72_P" == full ]] || F72_X='profile=solo\n'; s36_git "$F72_I"; s36_full "$F72_I" "${F72_X}trunk=main\n"
  f62_cfg "$F72_I" '.scaffolded = true | del(.gate_command) | del(.gates)'; s36_commit "$F72_I" scaffolded
  s36_branch "$F72_I" both; f62_cfg "$F72_I" '.scaffolded = false'; printf 'l\n' > "$F72_I/docs/x.md"; s36_commit "$F72_I" both
  f62_fc "$F72_I" both GATE-RED "[SLH-NO-GATE-COMMAND]"
  s36_branch "$F72_I" alone; f62_cfg "$F72_I" '.scaffolded = false'; s36_commit "$F72_I" alone; f62_fc "$F72_I" alone pass
done
s36_verdict "0272 V:L70: scaffolded false written beside another change over a scaffolded base with no push gate is refused SLH-NO-GATE-COMMAND, solo and full, and the config alone passes" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
F72_I="$F72/sc-full"; s36_branch "$F72_I" gate; f62_cfg "$F72_I" '.gate_command = "true"'; mkdir -p "$F72_I/docs"; printf 'm\n' > "$F72_I/docs/y.md"; s36_commit "$F72_I" gate
f62_fc "$F72_I" gate GATE-RED "[SLH-NO-GATE-COMMAND]"
s36_branch "$F72_I" gatealone; f62_cfg "$F72_I" '.gate_command = "true"'; s36_commit "$F72_I" gatealone; f62_fc "$F72_I" gatealone pass
s36_verdict "0272 V:L70 addition 4: a gate added beside another change over a scaffolded base with none is refused, and the gate added by the config alone passes" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""; git -C "$F72_I" checkout -q gate
f63_shim "$F72/jqe" jq empty ".scaffolded == null"; f63_run "$F72/jqe" dfl bash "$F72_I/.claude/hooks/forge-check.sh" --instance "$F72_I" --base main --head gate --forge none
[[ "$S36_RC" -eq 2 && "$S36_OUT" == *"[FC-APPROVAL-BLOCK-UNREAD]"* ]] || F72_BAD="$F72_BAD [the scaffolded read answered nothing: $(s36_why)]"; f63_hit jqe "$F72/jqe" jq
f63_run - dfl env FC_GATE_UNREAD=1 FC_OVER_SET=trunk FC_SPELLED=1 bash "$F72_I/.claude/hooks/forge-check.sh" --instance "$F72_I" --base main --head gate --forge none
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-NO-GATE-COMMAND]"* ]] || F72_BAD="$F72_BAD [the run's flags set in the environment: $(s36_why)]"
s36_verdict "0272 V:L70 second reading: a scaffolded read of the base that answers nothing stops the check, and flags of the run set in its environment change nothing, where either let the gate beside other work pass" "$F72_BAD$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-routes-0272

# >>> SHARD-BEGIN empty-reads-0272 tier=push cost=12
if shard_region empty-reads-0272; then
printf '\n== a commit hook that reads nothing from git refuses (spec 0272) ==\n'
F72="$WORK/f72e"; mkdir -p "$F72"; F72_BAD=""; F62_BAD=""
s72_inst() { s36_full "$1" 'trunk=main\nemdash_scan=yes\n'; git -C "$1" checkout -q -b feat; }
s72_inst "$F72/c"; printf 'a \xe2\x80\x94 b\n' > "$F72/c/notes.md"; git -C "$F72/c" add notes.md
s72_hook "$F72/c" pre-commit -; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-EMDASH]"* ]] || F72_BAD="$F72_BAD [control: $(s36_why)]"
for F72_M in empty fail; do
  f63_shim "$F72/top-$F72_M" git "$F72_M" "rev-parse --show-toplevel"; s72_hook "$F72/c" pre-commit "$F72/top-$F72_M"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-AUDIT-GIT-FAILED]"* ]] || F72_BAD="$F72_BAD [top $F72_M: $(s36_why)]"; f63_hit "top $F72_M" "$F72/top-$F72_M" git
done
s36_git "$F72/plain"; printf 'x\n' > "$F72/plain/f"; git -C "$F72/plain" add f; mkdir -p "$F72/plain/.githooks"; cp "$F72/c/.githooks/"* "$F72/plain/.githooks/"
s72_hook "$F72/plain" pre-commit "$F72/top-empty"; [[ "$S36_RC" -eq 0 ]] || F72_BAD="$F72_BAD [no Setlist config here, refused: $(s36_why)]"
s36_verdict "0272 V:L104 and row 200: a repository top git answers with nothing, or fails, is refused at a commit where a Setlist config is here, where it was taken as the current directory or as not an instance" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
f63_shim "$F72/list" git empty "--name-only -z"; s72_hook "$F72/c" pre-commit "$F72/list"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-AUDIT-GIT-FAILED]"* ]] || F72_BAD="$F72_BAD [staged list empty: $(s36_why)]"; f63_hit list "$F72/list" git
f63_shim "$F72/render" git empty "--unified=0"; s72_hook "$F72/c" pre-commit "$F72/render"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-SCAN-FILTER-FAILED]"* ]] || F72_BAD="$F72_BAD [staged rendering empty: $(s36_why)]"; f63_hit render "$F72/render" git
git -C "$F72/c" reset -q; F72_RC=0; ( cd "$F72/c" && s36_env git commit -q --allow-empty -m empty ) >/dev/null 2>&1 || F72_RC=$?
[[ "$F72_RC" -eq 0 ]] || F72_BAD="$F72_BAD [an empty commit refused: rc=$F72_RC]"
s36_verdict "0272 row 200: an empty staged list or an empty staged rendering at status 0 is refused, where it read as nothing staged or as clean; an empty commit passes" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
# A git that answers the quiet diff before its filter (exit 1 or a failure where the filtered set is empty) is
# stood in for by a shim that fails every quiet diff given a filter; the same reads run beside it on this git.
f63_shim "$F72/oldq" git fail "--quiet~~--diff-filter="
s72_inst "$F72/q"; [[ -f "$F72/q/.claude/status.json" ]] || F72_BAD="$F72_BAD [the instance has no status record, so the M read is not reached]"
mkdir -p "$F72/q/docs"; printf 'n\n' > "$F72/q/docs/new.md"; git -C "$F72/q" add docs/new.md
for F72_S in - "$F72/oldq"; do
  s72_hook "$F72/q" pre-commit "$F72_S"; [[ "$S36_RC" -eq 0 ]] || F72_BAD="$F72_BAD [one added file, M list empty, shim $F72_S: $(s36_why)]"
done
git -C "$F72/q" -c core.hooksPath=/dev/null commit -q -m add; git -C "$F72/q" rm -q docs/new.md
for F72_S in - "$F72/oldq"; do
  f63_run "$F72_S" dfl bash -c '. "$1/.githooks/setlist-hook-lib.sh" && slh_staged_files "$1" d' _ "$F72/q"
  [[ "$S36_RC" -eq 0 && -z "$S36_OUT" ]] || F72_BAD="$F72_BAD [one deletion, d list empty, shim $F72_S: $(s36_why)]"
done
s36_verdict "0272 C2b: a filtered staged list that is empty while other changes are staged reads as empty, at a commit staging one added file (M) and at a read staging one deletion (d), on this git and where the quiet diff misreads its filter" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
s72_inst "$F72/m"; mkdir -p "$F72/m/src"; printf 'x = 1\n' > "$F72/m/src/a.py"; s36_commit "$F72/m" feat; git -C "$F72/m" checkout -q main
git -C "$F72/m" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit feat >/dev/null 2>&1
s72_hook "$F72/m" pre-merge-commit -; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-CLOSES-NO-SPEC]"* ]] || F72_BAD="$F72_BAD [control: $(s36_why)]"
f63_shim "$F72/mtop" git empty "rev-parse --show-toplevel"; s72_hook "$F72/m" pre-merge-commit "$F72/mtop"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-AUDIT-GIT-FAILED]"* ]] || F72_BAD="$F72_BAD [top empty: $(s36_why)]"; f63_hit mtop "$F72/mtop" git
s36_verdict "0272 V:L104: a repository top git answers with nothing is refused at a merge commit, where it was taken as not an instance" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
f63_shim "$F72/mren" git empty "--unified=0"; s72_hook "$F72/m" pre-merge-commit "$F72/mren"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-SCAN-FILTER-FAILED]"* ]] || F72_BAD="$F72_BAD [merge rendering empty: $(s36_why)]"; f63_hit mren "$F72/mren" git
s36_verdict "0272 row 200 at a merge: an empty rendering of a merge result that differs from the first parent is refused, where its content went unscanned" "$F72_BAD$F62_BAD"
F72_BAD=""; F62_BAD=""
f63_shim "$F72/sym" git empty "symbolic-ref --quiet"; s72_hook "$F72/m" pre-merge-commit "$F72/sym"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[SLH-AUDIT-GIT-FAILED]"* ]] || F72_BAD="$F72_BAD [branch empty: $(s36_why)]"; f63_hit sym "$F72/sym" git
git -C "$F72/m" merge --abort >/dev/null 2>&1; git -C "$F72/m" checkout -q --detach main
git -C "$F72/m" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit feat >/dev/null 2>&1
s72_hook "$F72/m" pre-merge-commit -; [[ "$S36_RC" -eq 0 ]] || F72_BAD="$F72_BAD [a detached HEAD merge refused: $(s36_why)]"
git -C "$F72/m" merge --abort >/dev/null 2>&1; git -C "$F72/m" checkout -q --detach main
git -C "$F72/m" -c core.hooksPath=/dev/null merge -q -s ours --no-ff --no-commit feat >/dev/null 2>&1
s72_hook "$F72/m" pre-merge-commit -; [[ "$S36_RC" -eq 0 ]] || F72_BAD="$F72_BAD [a merge whose result is the first parent refused: $(s36_why)]"
s36_verdict "0272 row 201: a current branch git answers with nothing at status 0 is refused at a merge, where it read as not the trunk; a detached HEAD passes, and a merge made with the ours strategy, which renders nothing, passes" "$F72_BAD$F62_BAD"
fi; shard_region_end # the last region of the last shard file closes itself, as shard 42 does
# <<< SHARD-END empty-reads-0272
