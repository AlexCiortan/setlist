# Shard 38: the upgrade of older instances (spec 0261). Sourced by test/run-tests.sh.
#
# =============================================================================
# WHAT A REFRESH READS, WRITES AND SAYS. The bytes of an older release are not in this tree, so a
# case makes them: a file of an instance the real stamp wrote is given one more line and committed,
# and a COPY of the plugin tree carries a row of the released list for that path and blob (the method
# of shard 37, whose rm_tree and us_* helpers are read here). Every run clears the session variables,
# has a scratch HOME and closed input.
# =============================================================================

up_env() { mkdir -p "$WORK/up-home"; env -u CLAUDECODE -u CLAUDE_PID -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PROJECT_DIR HOME="$WORK/up-home" GIT_CONFIG_NOSYSTEM=1 "$@"; }
up_commit() { git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm "${2:-step}"; }
up_base() { us_repo "$1" && us_stamp "$1" new && up_commit "$1" stamp; } # up_base <dir>: a full stamp, committed
up_forge() { # up_forge <dir>: a forge add over a small repository, committed
  us_repo "$1" && printf '# r\n' > "$1/README.md" && up_commit "$1" r && { us_answers "$1.answers" retrofit; printf 'trunk=main\nprofile=forge\n' >> "$1.answers"; } \
    && bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1 && up_commit "$1" add
}
up_row() { # up_row <tree> <instance> <path>...: a row of the list for each path and the blob the file there has now
  local t="$1" i="$2" p b; shift 2
  for p in "$@"; do
    b="$(git hash-object --no-filters -- "$i/$p")"; printf '%s\t%s\tcopy\t1.0.0\n' "$p" "$b" >> "$t/scripts/setlist-released-blobs.txt"
    # a git hook of a release is also one the library of that tree knows, or the apply refuses it as a customised hook
    case "$p" in .githooks/*) awk -v b="$b" '{ print } /^KNOWN_SETLIST_HOOK_BLOBS="$/ { print "  " b }' "$t/scripts/setlist-delivery-lib.sh" > "$t/lib.new" && cat "$t/lib.new" > "$t/scripts/setlist-delivery-lib.sh" ;; esac
  done
}
up_old() { # up_old <tree> <instance> <path>...: each file gets one more line, is committed and listed
  local t="$1" i="$2" p; shift 2
  for p in "$@"; do printf '# a line an older release carried\n' >> "$i/$p"; done
  up_row "$t" "$i" "$@" && up_commit "$i" older
}
up_run() { # up_run <tree> <refresh args>... -> UP_RC, UP_OUT
  local t="$1"; shift
  UP_RC=0; UP_OUT="$(up_env bash "$t/scripts/refresh-instance.sh" "$@" 2>&1 </dev/null)" || UP_RC=$?
}
up_backups() { find "$1" -path "$1/.git" -prune -o -name '*.setlist-backup' -print | sed "s#^$1/##" | LC_ALL=C sort | tr '\n' ' '; }
up_rec() { jq -r --arg p "$2" '.files[$p] // "none"' "$1/.claude/stamp-record.json"; }
up_blob() { git hash-object --no-filters -- "$1"; }
up_why() { printf 'rc=%s %s: %s' "$UP_RC" "${1:-}" "$(tail -n 2 <<< "$UP_OUT" | cut -c1-260 | tr '\n' ' ')"; }
up_is() { if [[ -z "$2" ]]; then ok "$1"; else bad "$1" "$2"; fi; } # up_is <label> <what failed, or nothing>

# >>> SHARD-BEGIN upgrade-proved-0261 tier=slow cost=37
if shard_region upgrade-proved-0261; then

UV="$WORK/upgrade-proved-0261"; mkdir -p "$UV"
UV_W=.github/workflows/setlist-forge-check.yml
if up_base "$UV/a" && rm_tree "$UV/t"; then
  cp -R "$UV/a" "$UV/edit"; cp -R "$UV/a" "$UV/pair"; cp -R "$UV/a" "$UV/list"
  up_old "$UV/t" "$UV/a" .claude/hooks/scope-hook.sh .githooks/pre-commit .claude/agents/spec-reader.md "$UV_W"
  up_run "$UV/t" "$UV/a"; UV_B=""
  { grep -q 'would be replaced with no backup:$' <<< "$UP_OUT" && grep -qx '    \.claude/hooks/scope-hook\.sh' <<< "$UP_OUT" && grep -qx '    \.githooks/pre-commit' <<< "$UP_OUT"; } || UV_B="$UV_B [the report does not name them]"
  grep -q 'setlist-forge-check.yml: holds the bytes an older Setlist release delivered' <<< "$UP_OUT" || UV_B="$UV_B [the report does not name the workflow]"
  ! grep -q 'LEFT AS IS (wiring' <<< "$UP_OUT" || UV_B="$UV_B [the workflow reads LEFT AS IS]"
  up_run "$UV/t" --apply "$UV/a"
  [[ "$UP_RC" -eq 0 && -z "$(up_backups "$UV/a")" ]] || UV_B="$UV_B [$(up_why "backups: $(up_backups "$UV/a")")]"
  for UV_P in .claude/hooks/scope-hook.sh:templates/hooks/scope-hook.sh .githooks/pre-commit:templates/git-hooks/pre-commit .claude/agents/spec-reader.md:templates/claude/agents/spec-reader.md "$UV_W:templates/root/$UV_W"; do
    cmp -s "$ROOT/${UV_P#*:}" "$UV/a/${UV_P%%:*}" || UV_B="$UV_B [${UV_P%%:*} is not this plugin's]"
  done
  up_is "0261 proved a: files holding an older release's bytes, committed and unchanged, the workflow among them, are named by the report and replaced with no backup" "$UV_B"

  # b: the same bytes committed, then edited: the edit is the user's, so it keeps its backup and the workflow stays.
  up_old "$UV/t" "$UV/edit" .claude/hooks/stop-hook.sh "$UV_W"
  printf '# my edit\n' >> "$UV/edit/.claude/hooks/stop-hook.sh"; printf '# my edit\n' >> "$UV/edit/$UV_W"; UV_E="$(up_blob "$UV/edit/$UV_W")"; UV_H="$(up_blob "$UV/edit/.claude/hooks/stop-hook.sh")"
  # and a listed blob of exactly the edited bytes, not committed: HEAD does not hold it, so it is not proved.
  up_row "$UV/t" "$UV/edit" .claude/hooks/stop-hook.sh "$UV_W"
  up_run "$UV/t" --apply "$UV/edit"; UV_B=""
  [[ "$UP_RC" -eq 0 && "$(up_blob "$UV/edit/.claude/hooks/stop-hook.sh.setlist-backup" 2>/dev/null)" == "$UV_H" ]] || UV_B="[$(up_why "the edited hook kept no backup")]"
  [[ "$(up_blob "$UV/edit/$UV_W")" == "$UV_E" ]] || UV_B="$UV_B [the edited workflow was replaced]"
  up_is "0261 proved b: an uncommitted edit is never read as a release's bytes, even where a row names it: the hook keeps its backup and the workflow is left" "$UV_B"

  # c: another listed path's bytes, committed at this path, are not proved here.
  up_old "$UV/t" "$UV/pair" AGENTS.md; cp "$UV/pair/AGENTS.md" "$UV/pair/.claude/hooks/bypass-deny.sh"; up_commit "$UV/pair" other
  UV_H="$(up_blob "$UV/pair/.claude/hooks/bypass-deny.sh")"; up_run "$UV/t" --apply "$UV/pair"; UV_B=""
  [[ "$UP_RC" -eq 0 && "$(up_blob "$UV/pair/.claude/hooks/bypass-deny.sh.setlist-backup" 2>/dev/null)" == "$UV_H" ]] || UV_B="[$(up_why "no backup of the other path's bytes")]"
  up_is "0261 proved c: bytes listed for another path, committed at this one, are replaced with a backup" "$UV_B"

  # d: a list that cannot be read whole proves nothing, and the run says so with its Next line.
  rm_tree "$UV/bad"; up_old "$UV/bad" "$UV/list" .claude/hooks/scope-hook.sh "$UV_W"; printf 'not a row\n' >> "$UV/bad/scripts/setlist-released-blobs.txt"
  up_run "$UV/bad" --apply "$UV/list"; UV_B=""
  [[ "$UP_RC" -eq 0 && "$(up_backups "$UV/list")" == ".claude/hooks/scope-hook.sh.setlist-backup " ]] || UV_B="[$(up_why "backups: $(up_backups "$UV/list")")]"
  grep -q 'ST-PLUGIN-TREE-INCOMPLETE.*could not be read whole' <<< "$UP_OUT" && grep -q '^Next: reinstall the Setlist plugin' <<< "$UP_OUT" || UV_B="$UV_B [not said]"
  ! cmp -s "$ROOT/templates/root/$UV_W" "$UV/list/$UV_W" || UV_B="$UV_B [the workflow was replaced]"
  up_is "0261 proved d: with a list that cannot be read whole every differing file is read as the user's, and the run says so" "$UV_B"

  # e: a git that cannot read HEAD proves nothing: every backup is kept.
  mkdir -p "$UV/shim"; printf '#!/bin/bash\ncase " $* " in *" ls-tree HEAD "*) exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$UV/shim/git"; chmod +x "$UV/shim/git"
  cp -R "$UV/list" "$UV/head"; printf '# older\n' >> "$UV/head/.claude/hooks/regrounding-hook.sh"; up_row "$UV/t" "$UV/head" .claude/hooks/regrounding-hook.sh; up_commit "$UV/head" older
  UP_RC=0; UP_OUT="$(PATH="$UV/shim:$PATH" up_env bash "$UV/t/scripts/refresh-instance.sh" --apply "$UV/head" 2>&1 </dev/null)" || UP_RC=$?; UV_B=""
  [[ "$UP_RC" -eq 0 && -f "$UV/head/.claude/hooks/regrounding-hook.sh.setlist-backup" ]] || UV_B="[$(up_why "no backup under a git that cannot read HEAD")]"
  up_is "0261 proved e: a HEAD git cannot read proves nothing, so the backup is kept" "$UV_B"
else bad "0261 proved: fixture" "$(tail -1 "$UV/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# f: the forge check alone: its three files and its record.
if up_forge "$UV/f" && rm_tree "$UV/tf"; then
  up_old "$UV/tf" "$UV/f" .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh "$UV_W"
  up_run "$UV/tf" --apply "$UV/f"; UV_B=""
  [[ "$UP_RC" -eq 0 && -z "$(up_backups "$UV/f")" ]] && cmp -s "$ROOT/templates/root/$UV_W" "$UV/f/$UV_W" || UV_B="[$(up_why "backups: $(up_backups "$UV/f")")]"
  for UV_P in .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh "$UV_W"; do [[ "$(up_rec "$UV/f" "$UV_P")" == "$(up_blob "$UV/f/$UV_P")" ]] || UV_B="$UV_B [the record does not name the new $UV_P]"; done
  up_is "0261 proved f: on the forge check alone the same holds for its check, its library and its workflow, and the record names the new bytes" "$UV_B"
else bad "0261 proved f: fixture" "$(tail -1 "$UV/f.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-proved-0261

# =============================================================================
# THE BACKUPS. A copy a person wrote is never left without a backup because an older one stands.
# =============================================================================
# >>> SHARD-BEGIN upgrade-backups-0261 tier=slow cost=38
if shard_region upgrade-backups-0261; then

UB="$WORK/upgrade-backups-0261"; mkdir -p "$UB"
if up_base "$UB/a"; then
  UB_P=".claude/hooks/scope-hook.sh .claude/skills/verify/SKILL.md .githooks/pre-commit .claude/hooks/trunk-audit.sh"; UB_B=""
  for UB_N in 1 2 3; do
    for UB_F in $UB_P; do printf '# edit %s\n' "$UB_N" >> "$UB/a/$UB_F"; cp "$UB/a/$UB_F" "$UB/${UB_F//\//_}.$UB_N"; done
    UP_RC=0; UP_OUT="$(up_env SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/refresh-instance.sh" --apply "$UB/a" 2>&1 </dev/null)" || UP_RC=$?
    [[ "$UP_RC" -eq 0 ]] || UB_B="$UB_B [$(up_why "refresh $UB_N")]"
  done
  for UB_F in $UB_P; do
    cmp -s "$UB/${UB_F//\//_}.1" "$UB/a/$UB_F.setlist-backup" && cmp -s "$UB/${UB_F//\//_}.2" "$UB/a/$UB_F.2.setlist-backup" \
      && cmp -s "$UB/${UB_F//\//_}.3" "$UB/a/$UB_F.3.setlist-backup" || UB_B="$UB_B [$UB_F: an edit is not retrievable]"
  done
  up_is "0261 backups a: three refreshes over three different edits leave all three, the first under the plain name and the next numbered" "$UB_B"

  # b: an edit whose bytes a standing backup already holds makes no second copy, and no backup moves.
  UB_S="$(up_backups "$UB/a")"; cp "$UB/.claude_hooks_scope-hook.sh.2" "$UB/a/.claude/hooks/scope-hook.sh"
  up_run "$ROOT" --apply "$UB/a"; UB_B=""
  [[ "$UP_RC" -eq 0 && "$(up_backups "$UB/a")" == "$UB_S" ]] && grep -q 'kept at .claude/hooks/scope-hook.sh.2.setlist-backup' <<< "$UP_OUT" \
    && cmp -s "$UB/.claude_hooks_scope-hook.sh.2" "$UB/a/.claude/hooks/scope-hook.sh.2.setlist-backup" || UB_B="[$(up_why "backups: $(up_backups "$UB/a")")]"
  up_is "0261 backups b: where a standing backup already holds the bytes about to be replaced, no second copy is made and the line names that backup" "$UB_B"

  # c: the foreign-file reading under .githooks/: with the setting gone the directory is read for hooks of another
  # layer before it is armed, a numbered copy that is executable among them, and the apply runs with no word to adopt.
  chmod +x "$UB/a/.githooks/pre-commit.2.setlist-backup"; git -C "$UB/a" config --unset core.hooksPath; up_run "$ROOT" --apply "$UB/a"; UB_B=""
  [[ "$UP_RC" -eq 0 && -f "$UB/a/.githooks/pre-commit.2.setlist-backup" ]] && ! grep -q 'ST-HOOKSPATH-FOREIGN' <<< "$UP_OUT" || UB_B="[$(up_why)]"
  up_is "0261 backups c: a numbered backup in .githooks/, executable, is never read as a hook of another layer: the apply runs" "$UB_B"

  # d: the remove lists a numbered backup, under its two directories and beside a path outside them.
  printf 'mine\n' > "$UB/a/AGENTS.md.2.setlist-backup"; up_commit "$UB/a" b
  UB_O="$(up_env bash "$ROOT/scripts/unstamp.sh" --yes "$UB/a" 2>&1 </dev/null)"; UB_B=""
  for UB_F in .githooks/pre-commit.2.setlist-backup .claude/hooks/scope-hook.sh.3.setlist-backup AGENTS.md.2.setlist-backup; do
    sed -n '/^Left, backups/,/^[A-Z]/p' <<< "$UB_O" | grep -qxF "  \"$UB_F\"" && [[ -f "$UB/a/$UB_F" ]] || UB_B="$UB_B [$UB_F not listed or gone]"
  done
  up_is "0261 backups d: the remove leaves a numbered backup and lists it as it lists the plain one, beside a path outside .githooks/ and .claude/ too" "$UB_B"
else bad "0261 backups: fixture" "$(tail -1 "$UB/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# e: the stamp's record names a numbered backup the delivery made.
if us_repo "$UB/s"; then
  mkdir -p "$UB/s/.githooks"; printf '#!/bin/sh\nexit 0\n' > "$UB/s/.githooks/pre-commit"; chmod +x "$UB/s/.githooks/pre-commit"; printf 'older\n' > "$UB/s/.githooks/pre-commit.setlist-backup"; mkdir "$UB/s/src" "$UB/s/tests"; printf 's\n' > "$UB/s/src/a.sh"; printf 's\n' > "$UB/s/tests/a.sh"; up_commit "$UB/s" own
  us_answers "$UB/s.answers" retrofit; UB_O="$(up_env SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/stamp.sh" "$UB/s.answers" "$UB/s" 2>&1 </dev/null)"; UB_B=""
  [[ "$(jq -c '.backups | sort' "$UB/s/.claude/stamp-record.json" 2>/dev/null)" == '[".githooks/pre-commit.2.setlist-backup",".githooks/pre-commit.setlist-backup"]' && "$(cat "$UB/s/.githooks/pre-commit.setlist-backup")" == older ]] \
    || UB_B="$(jq -c '.backups' "$UB/s/.claude/stamp-record.json" 2>&1 | head -1) $(tail -n 2 <<< "$UB_O" | cut -c1-200)"
  up_is "0261 backups e: a stamp over a hook with an earlier backup keeps both and its record names both" "$UB_B"
else bad "0261 backups e: fixture"; fi

# f: the forge check alone: the closing sentence, and the check's reading of a numbered backup on a pull request.
if up_forge "$UB/f"; then
  printf '# mine\n' >> "$UB/f/.claude/hooks/forge-check.sh"; up_run "$ROOT" --apply "$UB/f"
  printf '# mine again\n' >> "$UB/f/.claude/hooks/forge-check.sh"; up_run "$ROOT" --apply "$UB/f"; UB_B=""
  [[ "$UP_RC" -eq 0 && -f "$UB/f/.claude/hooks/forge-check.sh.2.setlist-backup" ]] && grep -q 'kept at .claude/hooks/forge-check.sh.2.setlist-backup' <<< "$UP_OUT" \
    && grep -qF '.claude/hooks/forge-check.sh.2.setlist-backup is the previous copy this run kept, to compare and delete' <<< "$UP_OUT" || UB_B="[$(up_why)]"
  git -C "$UB/f" checkout -q -- . ; find "$UB/f/.claude" -name '*.setlist-backup' -exec mv {} "$UB/" \;
  for UB_N in "" .2; do
    git -C "$UB/f" checkout -q main && git -C "$UB/f" checkout -q -b "pr$UB_N"; printf 'kept\n' > "$UB/f/.githooks/setlist-hook-lib.sh$UB_N.setlist-backup"; up_commit "$UB/f" pr
    up_env bash "$UB/f/.claude/hooks/forge-check.sh" --instance "$UB/f" --base main --head "pr$UB_N" --forge none > "$UB/fc$UB_N" 2>&1 </dev/null; printf 'rc=%s\n' "$?" >> "$UB/fc$UB_N"
  done
  grep -q 'setlist-hook-lib.sh.setlist-backup' "$UB/fc" || UB_B="$UB_B [the check does not name the plain one: $(tail -n 3 "$UB/fc" | tr '\n' ' ' | cut -c1-240)]"
  sed 's/\.2\.setlist-backup/.setlist-backup/g; s/[0-9a-f]\{7,40\}/ID/g; s/pr\.2/pr/g' "$UB/fc.2" > "$UB/fc.2n"; sed 's/[0-9a-f]\{7,40\}/ID/g' "$UB/fc" > "$UB/fcn"; cmp -s "$UB/fcn" "$UB/fc.2n" || UB_B="$UB_B [the two readings differ: $(diff "$UB/fcn" "$UB/fc.2n" | head -4 | tr '\n' ' ' | cut -c1-240)]"
  up_is "0261 backups f: on the forge check alone the closing sentence covers a numbered backup, and the check reads one on a pull request as it reads the plain one" "$UB_B"
else bad "0261 backups f: fixture" "$(tail -1 "$UB/f.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-backups-0261

# =============================================================================
# THE STAMP RECORD. An entry moves only over a file the stamp wrote and nobody changed; none is added for a file
# that stood there without one, and no record is made where there is none.
# =============================================================================
# >>> SHARD-BEGIN upgrade-record-0261 tier=slow cost=32
if shard_region upgrade-record-0261; then

UR="$WORK/upgrade-record-0261"; mkdir -p "$UR"
UR_A=.claude/hooks/scope-hook.sh; UR_C=.githooks/pre-push; UR_S=.claude/hooks/stop-hook.sh; UR_D=.claude/hooks/bypass-deny.sh
if up_base "$UR/base" && rm_tree "$UR/t"; then
  # a: an entry an earlier refresh left behind (a listed blob stands, the record names another), one whose file
  # already holds this plugin's bytes, one a person edited, and a file of the set with no entry.
  cp -R "$UR/base" "$UR/a"; up_old "$UR/t" "$UR/a" "$UR_A" "$UR_C"
  jq --arg a "$UR_A" --arg c "$UR_C" --arg s "$UR_S" --arg d "$UR_D" '.files[$a] = ("1" * 40) | .files[$c] = ("2" * 40) | .files[$s] = ("3" * 40) | del(.files[$d])' "$UR/a/.claude/stamp-record.json" > "$UR/r" && cp "$UR/r" "$UR/a/.claude/stamp-record.json"
  printf '# mine\n' >> "$UR/a/.claude/agents/spec-reader.md"; UR_E="$(up_rec "$UR/a" .claude/agents/spec-reader.md)"
  up_commit "$UR/a" stale; up_run "$UR/t" --apply "$UR/a"; UR_B=""; [[ "$UP_RC" -eq 0 ]] || UR_B="[$(up_why)]"
  for UR_P in "$UR_A" "$UR_C" "$UR_S"; do [[ "$(up_rec "$UR/a" "$UR_P")" == "$(up_blob "$UR/a/$UR_P")" ]] || UR_B="$UR_B [$UR_P: entry stale]"; done
  [[ "$(up_rec "$UR/a" .claude/agents/spec-reader.md)" == "$UR_E" ]] || UR_B="$UR_B [the edited agent's entry moved]"
  [[ "$(up_rec "$UR/a" "$UR_D")" == none ]] || UR_B="$UR_B [an entry was added for a file that stood there without one]"
  up_is "0261 record a: an entry left behind moves where the file is proved, an edited file keeps its old entry, and none is added for a file without one" "$UR_B"

  # b: no record, none written.
  cp -R "$UR/base" "$UR/b"; git -C "$UR/b" rm -q --cached .claude/stamp-record.json; mv "$UR/b/.claude/stamp-record.json" "$UR/kept"; git -C "$UR/b" -c core.hooksPath=/dev/null commit -q --amend -m stamp
  up_old "$UR/t" "$UR/b" "$UR_A"; up_run "$UR/t" --apply "$UR/b"; UR_B=""
  [[ "$UP_RC" -eq 0 && ! -e "$UR/b/.claude/stamp-record.json" ]] || UR_B="[$(up_why "a record was made, or the run failed")]"
  up_is "0261 record b: an instance with no record gets none" "$UR_B"

  # c: a record that does not parse is named, and not touched.
  cp -R "$UR/base" "$UR/c"; printf '{ "record": 1,' > "$UR/c/.claude/stamp-record.json"; up_commit "$UR/c" bad; UR_E="$(up_blob "$UR/c/.claude/stamp-record.json")"
  up_run "$ROOT" --apply "$UR/c"; UR_B=""
  [[ "$UP_RC" -eq 0 && "$(up_blob "$UR/c/.claude/stamp-record.json")" == "$UR_E" ]] || UR_B="[$(up_why)]"
  grep -q 'ST-CONFIG-UNREADABLE\] .claude/stamp-record.json could not be read' <<< "$UP_OUT" && grep -q '^Next: run jq . .claude/stamp-record.json' <<< "$UP_OUT" || UR_B="$UR_B [not named]"
  up_is "0261 record c: a record that cannot be read is named with its Next line and left as it is" "$UR_B"

  # d: a record deleted by hand, committed or not, is said with the way back; an instance that never had one, the
  # commit of a remove, and a git that cannot read its history say nothing.
  cp -R "$UR/base" "$UR/d"; mv "$UR/d/.claude/stamp-record.json" "$UR/kept.d"; up_run "$ROOT" "$UR/d"; UR_B=""
  grep -q 'is not here, and the last commit still holds it' <<< "$UP_OUT" && grep -qx 'Next: git checkout HEAD -- .claude/stamp-record.json, then run /setlist-sdd:upgrade again.' <<< "$UP_OUT" || UR_B="[uncommitted: $(up_why)]"
  up_commit "$UR/d" drop; UR_E="$(git -C "$UR/d" rev-parse HEAD)"; printf 'x\n' > "$UR/d/later.txt"; up_commit "$UR/d" later; up_run "$ROOT" --apply "$UR/d"
  grep -q "is not here, and commit ${UR_E:0:12} deleted it" <<< "$UP_OUT" && [[ "$UP_RC" -eq 0 && ! -e "$UR/d/.claude/stamp-record.json" ]] || UR_B="$UR_B [committed: $(up_why)]"
  git -C "$UR/d" checkout -q "${UR_E:0:12}^" -- .claude/stamp-record.json 2>/dev/null && cmp -s "$UR/kept.d" "$UR/d/.claude/stamp-record.json" || UR_B="$UR_B [the printed route does not bring it back]"
  up_run "$ROOT" "$UR/b"; ! grep -q 'the stamp record:' <<< "$UP_OUT" || UR_B="$UR_B [said of an instance that never had one]"
  up_is "0261 record d: a record deleted by hand is said with the commit and the command that restores it, and an instance that never had one hears nothing" "$UR_B"
  mkdir -p "$UR/shim"; printf '#!/bin/bash\ncase " $* " in *" --diff-filter=D "*|*" ls-tree HEAD -- .claude/stamp-record.json "*) exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$UR/shim/git"; chmod +x "$UR/shim/git"
  git -C "$UR/d" rm -q -f --cached .claude/stamp-record.json; mv "$UR/d/.claude/stamp-record.json" "$UR/kept.d2"; UP_RC=0; UP_OUT="$(PATH="$UR/shim:$PATH" up_env bash "$ROOT/scripts/refresh-instance.sh" "$UR/d" 2>&1 </dev/null)" || UP_RC=$?
  UR_B=""; [[ "$UP_RC" -eq 0 ]] && ! grep -q 'git checkout .*stamp-record.json' <<< "$UP_OUT" || UR_B="[the history unread: $(up_why)]"
  up_run "$ROOT" "$UR/d"; grep -q 'git checkout .*stamp-record.json' <<< "$UP_OUT" || UR_B="$UR_B [the history read: $(up_why)]"
  up_is "0261 record e: the command that restores a deleted record is printed where git reads the history, and never where it cannot" "$UR_B"
else bad "0261 record: fixture" "$(tail -1 "$UR/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-record-0261

# =============================================================================
# THE STOPPED RUN AND THE RUN THAT CHANGES NOTHING: the order of the renames, the copies a killed run leaves, what is
# written where the bytes stand already, a file that cannot be replaced, the mode bit.
# =============================================================================
up_kill() { # up_kill <dir> <glob>: a mv in <dir> that kills the refresh renaming onto a path matching <glob>
  # The rename runs in a command substitution, so the refresh is the parent of the parent: both are killed, the second
  # only when its own command line names the refresh.
  mkdir -p "$1" && cat > "$1/mv" <<UPKILL
#!/bin/bash
for a in "\$@"; do :; done
case "\$a" in $2)
  g="\$(ps -o ppid= -p "\$PPID" 2>/dev/null | tr -d ' ')"; [[ -n "\$g" ]] || g="\$(sed 's/^.*) //' "/proc/\$PPID/stat" 2>/dev/null | cut -d ' ' -f 2)"
  c="\$(ps -o args= -p "\${g:-0}" 2>/dev/null)"; [[ -n "\$c" ]] || c="\$(tr '\\0' ' ' < "/proc/\${g:-0}/cmdline" 2>/dev/null)"
  case "\$c" in *refresh-instance.sh*) kill -9 "\$g" ;; esac
  kill -9 "\$PPID"; exit 1 ;;
esac
exec $(printf '%q' "$(command -v mv)") "\$@"
UPKILL
  chmod +x "$1/mv"
}
up_path() { # up_path <dir> <tree> <refresh args>...: up_run with <dir> first on PATH
  local d="$1" t="$2"; shift 2
  UP_RC=0; UP_OUT="$(PATH="$d:$PATH" up_env bash "$t/scripts/refresh-instance.sh" "$@" 2>&1 </dev/null)" || UP_RC=$?
}
# >>> SHARD-BEGIN upgrade-order-0261 tier=push cost=14
if shard_region upgrade-order-0261; then

UO="$WORK/upgrade-order-0261"; mkdir -p "$UO"
UO_SET=".githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh .githooks/pre-commit .githooks/pre-merge-commit .githooks/pre-push"
if up_base "$UO/a" && rm_tree "$UO/t"; then
  # shellcheck disable=SC2086 # the six names are words
  up_old "$UO/t" "$UO/a" $UO_SET; UO_B=""
  for UO_K in .githooks/pre-commit .githooks/pre-push; do
    UO_I="$UO/k${UO_K##*/}"; cp -R "$UO/a" "$UO_I"; up_kill "$UO/mv${UO_K##*/}" "*/$UO_K"; up_path "$UO/mv${UO_K##*/}" "$UO/t" --apply "$UO_I"
    [[ "$UP_RC" -eq 137 ]] || UO_B="$UO_B [$UO_K: not killed, $(up_why)]"
    UO_N=new
    for UO_P in $UO_SET; do
      [[ "$UO_P" != "$UO_K" ]] || UO_N=old
      tail -n 1 "$UO_I/$UO_P" | grep -q '^# a line an older release carried$' && UO_G=old || UO_G=new
      [[ "$UO_G" == "$UO_N" ]] || UO_B="$UO_B [killed at $UO_K: $UO_P is $UO_G]"
    done
  done
  up_is "0261 order: a refresh killed between two renames has delivered the library, the audit and the check before any git hook" "$UO_B"
else bad "0261 order: fixture" "$(tail -1 "$UO/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-order-0261

# >>> SHARD-BEGIN upgrade-strays-0261 tier=push cost=18
if shard_region upgrade-strays-0261; then

UY="$WORK/upgrade-strays-0261"; mkdir -p "$UY"
if up_base "$UY/a" && rm_tree "$UY/t"; then
  up_old "$UY/t" "$UY/a" .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .githooks/pre-commit .githooks/pre-push; UY_B=""
  up_kill "$UY/mv" "*/.githooks/pre-commit"; up_path "$UY/mv" "$UY/t" --apply "$UY/a"
  UY_N="$(find "$UY/a" -name '.setlist-new.*' | wc -l | tr -d ' ')"; [[ "$UP_RC" -eq 137 && "$UY_N" -ge 1 ]] || UY_B="[the killed run left $UY_N copies, $(up_why)]"
  # beside them: an empty copy, a cut one, a whole one of a listed blob, a person's own file under such a name, a link.
  : > "$UY/a/.claude/agents/.setlist-new.aaaaa1"; head -c 400 "$ROOT/templates/hooks/stop-hook.sh" > "$UY/a/.claude/hooks/.setlist-new.aaaaa2"
  printf 'an older agent\n' > "$UY/a/.claude/agents/.setlist-new.aaaaa3"; printf '%s\t%s\tcopy\t1.0.0\n' .claude/agents/spec-reader.md "$(up_blob "$UY/a/.claude/agents/.setlist-new.aaaaa3")" >> "$UY/t/scripts/setlist-released-blobs.txt"
  printf 'my notes\n' > "$UY/a/.githooks/.setlist-new.mine01"; printf 'outside\n' > "$UY/out"; ln -s "$UY/out" "$UY/a/.githooks/.setlist-new.link01"
  UY_S="$(find "$UY/a" -name '.setlist-new.*' | wc -l | tr -d ' ')"; up_run "$UY/t" "$UY/a"
  grep -q 'left beside its files by a refresh that was stopped, would be removed:.*aaaaa1.*' <<< "$UP_OUT" && grep -q 'left for you to read and delete: .githooks/.setlist-new.mine01$' <<< "$UP_OUT" || UY_B="$UY_B [the report: $(grep 'stopped' <<< "$UP_OUT" | tr '\n' ' ' | cut -c1-300)]"
  [[ "$(find "$UY/a" -name '.setlist-new.*' | wc -l | tr -d ' ')" == "$UY_S" ]] || UY_B="$UY_B [the report removed one]"
  up_run "$UY/t" --apply "$UY/a"; [[ "$UP_RC" -eq 0 ]] || UY_B="$UY_B [$(up_why)]"
  [[ "$(find "$UY/a" -name '.setlist-new.*' | sed 's/.*\.//' | LC_ALL=C sort | tr '\n' ' ')" == "link01 mine01 " && "$(cat "$UY/out")" == outside ]] || UY_B="$UY_B [left: $(find "$UY/a" -name '.setlist-new.*' | sed 's/.*\.//' | tr '\n' ' ')]"
  up_is "0261 strays: the copies a killed refresh left are named by the report and removed by the next apply; a person's file under such a name and a link are left" "$UY_B"
else bad "0261 strays: fixture" "$(tail -1 "$UY/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-strays-0261
up_inodes() { (cd "$1" && find . -path ./.git -prune -o -type f -exec ls -i {} + | LC_ALL=C sort -k2); ls -i "$1/.git/config"; } # every file of an instance, and its git config, with its inode
# >>> SHARD-BEGIN upgrade-still-0261 tier=push cost=21
if shard_region upgrade-still-0261; then

UQ="$WORK/upgrade-still-0261"; mkdir -p "$UQ"
if up_base "$UQ/a"; then
  up_run "$ROOT" --apply "$UQ/a"; UQ_B=""; [[ "$UP_RC" -eq 0 ]] || UQ_B="[first: $(up_why)]"
  up_commit "$UQ/a" one; up_inodes "$UQ/a" > "$UQ/i1"; up_run "$ROOT" --apply "$UQ/a"; up_inodes "$UQ/a" > "$UQ/i2"
  cmp -s "$UQ/i1" "$UQ/i2" || UQ_B="$UQ_B [written again: $(diff "$UQ/i1" "$UQ/i2" | sed -n 's/^> *[0-9]* //p' | tr '\n' ' ' | cut -c1-300)]"
  [[ "$UP_RC" -eq 0 ]] && grep -q 'refresh-instance.sh: no file to write: the [0-9]* files this plugin delivers here held its bytes already\.$' <<< "$UP_OUT" && grep -q 'core.hooksPath and merge.ff are read as .githooks and false already\.$' <<< "$UP_OUT" && grep -q 'plugin .* stood recorded already in' <<< "$UP_OUT" || UQ_B="$UQ_B [$(up_why)]"
  up_is "0261 still a: a second refresh writes no file and no setting, and its closing line says so" "$UQ_B"

  printf '# mine\n' >> "$UQ/a/.claude/hooks/stop-hook.sh"; chmod -x "$UQ/a/.githooks/pre-push"; git -C "$UQ/a" config --unset merge.ff
  uq_sums() { ( cd "$UQ/a" && find . -path ./.git -prune -o -type f ! -name '*.setlist-backup' -print | LC_ALL=C sort | while IFS= read -r p; do printf '%s %s\n' "$(git hash-object --no-filters -- "$p")" "$p"; done ); }
  uq_sums > "$UQ/s1"; up_inodes "$UQ/a" > "$UQ/i1"; up_run "$ROOT" --apply "$UQ/a"; UQ_B=""; uq_sums > "$UQ/s2"; up_inodes "$UQ/a" > "$UQ/i2"
  [[ "$UP_RC" -eq 0 && -x "$UQ/a/.githooks/pre-push" && "$(git -C "$UQ/a" config --local merge.ff)" == false ]] || UQ_B="[$(up_why)]"
  UQ_W="$(comm -13 <(LC_ALL=C sort "$UQ/s1") <(LC_ALL=C sort "$UQ/s2") | sed 's/^[0-9a-f]* //' | tr '\n' ' ')"
  [[ "$UQ_W" == "./.claude/hooks/stop-hook.sh " ]] || UQ_B="$UQ_B [changed: $UQ_W]"
  UQ_W="$(comm -13 <(LC_ALL=C sort "$UQ/i1") <(LC_ALL=C sort "$UQ/i2") | sed 's/^ *[0-9]* //' | grep -v -e 'setlist-backup$' -e '/[.]git/config$' | LC_ALL=C sort | tr '\n' ' ')"
  [[ "$UQ_W" == "./.claude/hooks/stop-hook.sh " ]] || UQ_B="$UQ_B [written again: $UQ_W]"
  up_is "0261 still b: one edited file is the one written, a hook that lost its executable bit has it back, and a missing setting is set" "$UQ_B"
else bad "0261 still: fixture" "$(tail -1 "$UQ/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi
if up_forge "$UQ/f"; then
  up_run "$ROOT" --apply "$UQ/f"; up_commit "$UQ/f" one; up_inodes "$UQ/f" > "$UQ/i1"; up_run "$ROOT" --apply "$UQ/f"; up_inodes "$UQ/f" > "$UQ/i2"; UQ_B=""
  cmp -s "$UQ/i1" "$UQ/i2" || UQ_B="[written again: $(diff "$UQ/i1" "$UQ/i2" | sed -n 's/^> *[0-9]* //p' | tr '\n' ' ' | cut -c1-300)]"
  [[ "$UP_RC" -eq 0 ]] && grep -q 'nothing to write: the forge check and its library held this plugin.s bytes already' <<< "$UP_OUT" && ! grep -q 'now names the refreshed bytes' <<< "$UP_OUT" || UQ_B="$UQ_B [$(up_why)]"
  up_is "0261 still c: on the forge check alone a second refresh writes nothing and says so" "$UQ_B"
else bad "0261 still c: fixture" "$(tail -1 "$UQ/f.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-still-0261
# >>> SHARD-BEGIN upgrade-locked-0261 tier=push cost=19
if shard_region upgrade-locked-0261; then

UL="$WORK/upgrade-locked-0261"; mkdir -p "$UL/mv"
if up_base "$UL/a" && up_forge "$UL/f"; then
  # a: a rename that fails late prints its own reason and names a lock. A mv that refuses one name stands in for an
  # access rule, which the pre-flight cannot see.
  cp -R "$UL/a" "$UL/b"; printf '# mine\n' >> "$UL/b/.claude/hooks/trunk-audit.sh"
  printf '#!/bin/bash\nfor a in "$@"; do :; done\ncase "$a" in */.claude/hooks/trunk-audit.sh) echo "mv: rename: Operation not permitted" >&2; exit 1 ;; esac\nexec %q "$@"\n' "$(command -v mv)" > "$UL/mv/mv"; chmod +x "$UL/mv/mv"
  up_path "$UL/mv" "$ROOT" --apply "$UL/b"; UL_B=""
  [[ "$UP_RC" -eq 1 ]] && grep -q 'did not complete (mv: rename: Operation not permitted)' <<< "$UP_OUT" && grep -q '^Next: check that the file named is not locked or protected from deletion by an access rule' <<< "$UP_OUT" || UL_B="[$(up_why)]"
  up_is "0261 locked a: a rename that fails prints the reason the system gave and a Next line that names a lock" "$UL_B"
  # b: a locked file is refused before the first write, on the full set, on the forge check alone and by the stamp;
  # a locked file that already holds these bytes is not asked, since nothing replaces it.
  : > "$UL/probe"
  if chflags uchg "$UL/probe" 2>/dev/null && ! rm -f "$UL/probe" 2>/dev/null; then
    chflags nouchg "$UL/probe"; UL_B=""; UL_P=.githooks/setlist-hook-lib.sh
    for UL_I in a f; do
      printf '# mine\n' >> "$UL/$UL_I/$UL_P"; [[ "$UL_I" == f ]] || printf '# mine\n' >> "$UL/$UL_I/.claude/hooks/stop-hook.sh"
      cp -R "$UL/$UL_I" "$UL/$UL_I.was"; chflags uchg "$UL/$UL_I/$UL_P"; up_run "$ROOT" --apply "$UL/$UL_I"; chflags nouchg "$UL/$UL_I/$UL_P"
      [[ "$UP_RC" -eq 1 ]] && grep -q 'ST-PREFLIGHT-REFUSED' <<< "$UP_OUT" && grep -q 'setlist-hook-lib.sh.* cannot be changed or replaced (Operation not permitted)' <<< "$UP_OUT" && grep -q '^Next: .*chflags nouchg' <<< "$UP_OUT" || UL_B="$UL_B [$UL_I: $(up_why)]"
      diff -r "$UL/$UL_I" "$UL/$UL_I.was" > /dev/null || UL_B="$UL_B [$UL_I: something was written]"
    done
    cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$UL/a/$UL_P"; chflags uchg "$UL/a/$UL_P"; up_run "$ROOT" --apply "$UL/a"; chflags nouchg "$UL/a/$UL_P"
    [[ "$UP_RC" -eq 0 ]] || UL_B="$UL_B [a locked file that stands already: $(up_why)]"
    us_repo "$UL/s" && mkdir -p "$UL/s/.githooks" && printf '#!/bin/sh\nexit 0\n' > "$UL/s/.githooks/pre-commit" && chmod +x "$UL/s/.githooks/pre-commit" && mkdir "$UL/s/src" "$UL/s/tests" && printf 's\n' > "$UL/s/src/a.sh" && printf 's\n' > "$UL/s/tests/a.sh" && up_commit "$UL/s" own && us_answers "$UL/s.answers" retrofit && chflags uchg "$UL/s/.githooks/pre-commit"
    UP_RC=0; UP_OUT="$(up_env SETLIST_ADOPT_HOOKSPATH=1 bash "$ROOT/scripts/stamp.sh" "$UL/s.answers" "$UL/s" 2>&1 </dev/null)" || UP_RC=$?; chflags nouchg "$UL/s/.githooks/pre-commit"
    [[ "$UP_RC" -eq 1 && ! -e "$UL/s/.claude" ]] && grep -q 'pre-commit.* cannot be changed or replaced' <<< "$UP_OUT" || UL_B="$UL_B [the stamp: $(up_why)]"
    up_is "0261 locked b: a locked file a refresh or a stamp would replace is refused before the first write, named with the way to unlock it" "$UL_B"
  else skip "0261 locked b: a locked file refuses before the first write (this host gives a user no file flag that stops a rename)"; fi
else bad "0261 locked: fixture" "$(tail -1 "$UL/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-locked-0261
# >>> SHARD-BEGIN upgrade-mode-0261 tier=push cost=15
if shard_region upgrade-mode-0261; then

UM="$WORK/upgrade-mode-0261"; mkdir -p "$UM"; UM_C=.claude/hooks/forge-check.sh; UM_B=""
if [[ "${OSTYPE:-}" == msys* || "${OSTYPE:-}" == cygwin* ]]; then skip "0261 mode: a refresh keeps the mode of the file it replaces (this host reads the bit from the first line of a file)"
elif up_base "$UM/a" && up_forge "$UM/f"; then
  for UM_I in a f; do
    for UM_M in 755 644; do
      [[ "$UM_I$UM_M" != f644 ]] || continue # the refresh of the forge check alone gives the bit the add gave
      chmod "$UM_M" "$UM/$UM_I/$UM_C"; printf '# mine\n' >> "$UM/$UM_I/$UM_C"; up_run "$ROOT" --apply "$UM/$UM_I"
      UM_G=644; [[ ! -x "$UM/$UM_I/$UM_C" ]] || UM_G=755
      [[ "$UP_RC" -eq 0 && "$UM_G" == "$UM_M" ]] && cmp -s "$ROOT/scripts/forge-check.sh" "$UM/$UM_I/$UM_C" || UM_B="$UM_B [$UM_I: $UM_M became $UM_G, $(up_why)]"
    done
  done
  up_is "0261 mode: a refresh that replaces the forge check keeps the mode it had, 755 or 644, on the full set and on the check alone" "$UM_B"
else bad "0261 mode: fixture" "$(tail -1 "$UM/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-mode-0261
up_crlf() { awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' "$1" > "$1.c" && mv "$1.c" "$1"; }
up_ends() { printf '%s/%s' "$(tr -cd '\r' < "$1" | wc -c | tr -d ' ')" "$(tr -cd '\n' < "$1" | wc -c | tr -d ' ')"; } # <carriage returns>/<line feeds>
# >>> SHARD-BEGIN upgrade-ends-0261 tier=push cost=18
if shard_region upgrade-ends-0261; then

UE="$WORK/upgrade-ends-0261"; mkdir -p "$UE"; UE_C=.claude/sdd.json; UE_B=""
if up_base "$UE/a" && up_forge "$UE/f" && cp -R "$UE/f" "$UE/g" && cp -R "$UE/a" "$UE/m"; then
  for UE_I in a f; do
    jq '.plugin.version = "2.19.0"' "$UE/$UE_I/$UE_C" > "$UE/c" && cp "$UE/c" "$UE/$UE_I/$UE_C" && up_crlf "$UE/$UE_I/$UE_C"; up_commit "$UE/$UE_I" crlf
    up_run "$ROOT" --apply "$UE/$UE_I"; UE_E="$(up_ends "$UE/$UE_I/$UE_C")"; UE_N="$(git -C "$UE/$UE_I" diff --numstat -- "$UE_C" | cut -f2)"
    [[ "$UP_RC" -eq 0 && "${UE_E%/*}" == "${UE_E#*/}" && "${UE_N:-99}" -le 3 && "$(jq -r .plugin.version "$UE/$UE_I/$UE_C")" == "$(bash "$ROOT/scripts/plugin-version.sh")" ]] || UE_B="$UE_B [$UE_I: ends $UE_E, $UE_N lines changed, $(up_why)]"
  done
  up_crlf "$UE/g/$UE_C"; mkdir "$UE/g/src" "$UE/g/tests"; printf 's\n' > "$UE/g/src/a.sh"; printf 's\n' > "$UE/g/tests/a.sh"; up_commit "$UE/g" crlf; us_answers "$UE/g.answers" retrofit; printf 'trunk=main\nprofile=solo\n' >> "$UE/g.answers"
  UP_RC=0; UP_OUT="$(up_env bash "$ROOT/scripts/stamp.sh" "$UE/g.answers" "$UE/g" 2>&1 </dev/null)" || UP_RC=$?; UE_E="$(up_ends "$UE/g/$UE_C")"
  [[ "$UP_RC" -eq 0 && "${UE_E%/*}" == "${UE_E#*/}" && "$(jq -r .profile "$UE/g/$UE_C")" == solo && "$(up_rec "$UE/g" "$UE_C")" == "$(up_blob "$UE/g/$UE_C")" ]] || UE_B="$UE_B [the grow: ends $UE_E, $(up_why)]"
  up_is "0261 ends a: a config whose every line ends in CRLF keeps them over a refresh, a refresh of the forge check alone and a grow, and only the lines that say something new change" "$UE_B"
  jq '.plugin.version = "2.19.0"' "$UE/m/$UE_C" > "$UE/c" && { printf '{\r\n'; tail -n +2 "$UE/c"; } > "$UE/m/$UE_C"; up_commit "$UE/m" mixed; up_run "$ROOT" --apply "$UE/m"; UE_E="$(up_ends "$UE/m/$UE_C")"
  if [[ "$UP_RC" -eq 0 && "${UE_E#*/}" -gt 5 && ( "${UE_E%/*}" == 0 || "${OSTYPE:-}" == msys* ) ]]; then ok "0261 ends b: a config with mixed line ends is written with one kind"
  else bad "0261 ends b: a config with mixed line ends is written with one kind" "ends $UE_E, $(up_why)"; fi
else bad "0261 ends: fixture" "$(tail -1 "$UE/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-ends-0261

# =============================================================================
# WHAT THE STAMP READS: one line per answer, and the trunk where none is answered.
# =============================================================================
up_stamp() { # up_stamp <dir> <answer lines>: the real stamp, mode new, over the answers and these lines -> UP_RC, UP_OUT
  us_answers "$1.answers" "${3:-new}"; printf '%b' "$2" >> "$1.answers"
  UP_RC=0; UP_OUT="$(up_env bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" 2>&1 </dev/null)" || UP_RC=$?
}
# >>> SHARD-BEGIN upgrade-answers-0261 tier=push cost=8
if shard_region upgrade-answers-0261; then

UA="$WORK/upgrade-answers-0261"; mkdir -p "$UA"; UA_B=""; UA_N=0
for UA_L in 'Trunk=feature/x\n' 'trunk =feature/x\n' ' trunk=feature/x\n' 'trunk: feature/x\n' 'trunk:feature/x\n' 'export trunk=feature/x\n' 'trunk=main\ntrunk=feature/x\n' 'trunk=main\nTrunk: feature/x\n' \
            'profile: solo\n' 'profile:solo\n' 'export profile=solo\n'; do
  for UA_P in '' 'profile=solo\n' 'profile=forge\n'; do
    [[ "$UA_L" != *rofile* || -z "$UA_P" ]] || continue
    UA_N=$((UA_N + 1)); UA_D="$UA/r$UA_N"; us_repo "$UA_D"; git -C "$UA_D" -c core.hooksPath=/dev/null commit -q --allow-empty -m r; git -C "$UA_D" branch feature/x
    up_stamp "$UA_D" "$UA_P$UA_L"
    [[ "$UP_RC" -eq 1 && "$(ls -A "$UA_D")" == .git && "$(grep -c '^Next: ' <<< "$UP_OUT")" -eq 1 ]] && grep -qE 'ST-ANSWER-INVALID\] answers: ((trunk|profile) is given on 2 lines|line [0-9]+, .* is not key=value)' <<< "$UP_OUT" || UA_B="$UA_B [$UA_P$UA_L: $(up_why)]"
  done
done
up_is "0261 answers a: a trunk or profile line under a capital, a blank, a colon or export, and a second line, are refused by every stamp with nothing written" "$UA_B"
# A hash line is refused by its line since 0272 (it was passed over as a comment before): no writer makes one.
UA_B=""; UA_D="$UA/hash"; us_repo "$UA_D"; git -C "$UA_D" -c core.hooksPath=/dev/null commit -q --allow-empty -m r; git -C "$UA_D" branch feature/x; up_stamp "$UA_D" '# trunk: a note\ntrunk=feature/x\n'
[[ "$UP_RC" -eq 1 && "$(ls -A "$UA_D")" == .git ]] && grep -qE 'ST-ANSWER-INVALID\] answers: line [0-9]+, # trunk: a note, is not key=value' <<< "$UP_OUT" || UA_B="$UA_B [hash: $(up_why)]"
UA_D="$UA/ok"; us_repo "$UA_D"; git -C "$UA_D" -c core.hooksPath=/dev/null commit -q --allow-empty -m r; git -C "$UA_D" branch feature/x; up_stamp "$UA_D" 'trunk=feature/x\n'
[[ "$UP_RC" -eq 0 && "$(jq -r .trunk "$UA_D/.claude/sdd.json")" == feature/x ]] || UA_B="$UA_B [plain: $(up_why)]"
up_is "0261 answers b: one plain trunk line is read, and a hash line that speaks of the trunk is refused by its line with nothing written" "$UA_B"

fi; shard_region_end
# <<< SHARD-END upgrade-answers-0261
# >>> SHARD-BEGIN upgrade-compare-0261 tier=push cost=1
if shard_region upgrade-compare-0261; then

UC_B=""
while read -r UC_X UC_Y UC_W; do
  UC_G="$(bash "$ROOT/scripts/plugin-version.sh" --compare "$UC_X" "$UC_Y" 2>&1)"; [[ "$UC_G" == "$UC_W" ]] || UC_B="$UC_B [$UC_X against $UC_Y: $UC_G]"
done <<'EOT'
18446744073709551617.0.0 1.0.0 newer
1.0.0 18446744073709551617.0.0 older
1.0.9223372036854775808 1.0.9223372036854775807 newer
2.08.0 2.8.0 same
2.09.1 2.10.0 older
0.0.0 0.0.00 same
2.10.0 2.9.0 newer
EOT
up_is "0261 compare: versions are compared as digits, so a number past 64 bits is newer and a leading zero changes nothing" "$UC_B"

fi; shard_region_end
# <<< SHARD-END upgrade-compare-0261

# =============================================================================
# WHAT THE UPGRADE SAYS: the way out of a refused commit the remote holds, the delta below the top, the uncommitted
# work, the two shapes where nothing is armed.
# =============================================================================
# >>> SHARD-BEGIN upgrade-route-0261 tier=push cost=11
if shard_region upgrade-route-0261; then

UT="$WORK/upgrade-route-0261"; mkdir -p "$UT/shim"; UT_R='; or, as it is pushed, set audit.baseline there to '
ut_ver() { jq "$2" "$1/.claude/sdd.json" > "$UT/j" && cp "$UT/j" "$1/.claude/sdd.json"; }
ut_audit() { UP_RC=0; UP_OUT="$(PATH="${2:-}${2:+:}$PATH" up_env bash "$ROOT/scripts/trunk-audit.sh" "$1" 2>&1 </dev/null)" || UP_RC=$?; }
ut_merge() { git -C "$1" checkout -q -b "$2" && up_commit "$1" "$2" && git -C "$1" checkout -q main && git -C "$1" -c core.hooksPath=/dev/null merge -q --no-ff -m "$2" "$2"; }
ut_push() { UP_RC=0; UP_OUT="$(cd "$1" && up_env git push origin main 2>&1 </dev/null)" || UP_RC=$?; }
if up_base "$UT/a" && git init -q --bare "$UT/a.git" && git -C "$UT/a" remote add origin "$UT/a.git" && git -C "$UT/a" -c core.hooksPath=/dev/null push -q origin main; then
  ut_ver "$UT/a" '.plugin.version = "2.20.x-local"'; up_commit "$UT/a" hand; UT_H="$(git -C "$UT/a" rev-parse HEAD)"
  ut_ver "$UT/a" ".plugin.version = \"$(bash "$ROOT/scripts/plugin-version.sh")\""; ut_merge "$UT/a" up; UT_B=""
  ut_audit "$UT/a"; [[ "$UP_RC" -eq 1 ]] && grep -q 'SLH-VERSION-DOWN' <<< "$UP_OUT" && ! grep -qF "$UT_R" <<< "$UP_OUT" || UT_B="[not pushed: $(up_why)]"
  git -C "$UT/a" -c core.hooksPath=/dev/null push -q origin "$UT_H:refs/heads/side"; git -C "$UT/a" fetch -q origin; ut_audit "$UT/a"; ! grep -qF "$UT_R" <<< "$UP_OUT" || UT_B="$UT_B [another branch of the remote was enough]"
  git -C "$UT/a" -c core.hooksPath=/dev/null push -q origin "$UT_H:main"
  printf '#!/bin/bash\ncase " $* " in *" merge-base --is-ancestor %s refs/remotes/"*) exit 128 ;; esac\nexec %q "$@"\n' "$UT_H" "$(command -v git)" > "$UT/shim/git"; chmod +x "$UT/shim/git"
  ut_audit "$UT/a" "$UT/shim"; grep -q 'SLH-VERSION-DOWN' <<< "$UP_OUT" && ! grep -qF "$UT_R" <<< "$UP_OUT" || UT_B="$UT_B [a failed read printed the route]"
  ut_push "$UT/a"; [[ "$UP_RC" -ne 0 ]] && grep -qF "then make this commit again$UT_R$UT_H." <<< "$UP_OUT" || UT_B="$UT_B [pushed: $(up_why)]"
  up_is "0261 route a: a refused version the remote's trunk holds gets the second route with its commit id; one not pushed, one only another branch holds, and a failed read keep the line as it was" "$UT_B"
  ut_ver "$UT/a" ".audit.baseline = \"$UT_H\""; ut_merge "$UT/a" base; ut_push "$UT/a"; UT_B=""; [[ "$UP_RC" -eq 0 ]] || UT_B="[the push after the route: $(up_why)]"
  mkdir -p "$UT/a/src"; printf 'x\n' > "$UT/a/src/a.js"; up_commit "$UT/a" direct; ut_push "$UT/a"; [[ "$UP_RC" -ne 0 ]] && grep -q 'SLH-DIRECT-COMMIT' <<< "$UP_OUT" || UT_B="$UT_B [a later violation passed: $(up_why)]"
  up_is "0261 route b: the push passes after the route, and a commit after the new baseline is still audited" "$UT_B"
else bad "0261 route: fixture" "$(tail -1 "$UT/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-route-0261
# >>> SHARD-BEGIN upgrade-below-0261 tier=push cost=20
if shard_region upgrade-below-0261; then

UW="$WORK/upgrade-below-0261"; mkdir -p "$UW"
if us_repo "$UW/r" && mkdir -p "$UW/r/app" && printf 't\n' > "$UW/r/T" && { us_stamp "$UW/r/app" new || true; } && [[ -f "$UW/r/app/.claude/sdd.json" ]] && mv "$UW"/r/app.* "$UW/" && up_commit "$UW/r" stamp && up_base "$UW/top"; then
  up_run "$ROOT" --delta "$UW/r/app"; UW_B=""
  [[ "$UP_RC" -eq 0 && "$UP_OUT" == "NOTHING WAS COMPARED: "*"below the top of its git working tree"* ]] && ! grep -qi 'fsck\|ST-GIT-FAILED\|none' <<< "$UP_OUT" || UW_B="[below the top: $(up_why)]"
  up_run "$ROOT" --delta "$UW/top"; [[ "$UP_RC" -eq 0 ]] && ! grep -q 'NOTHING WAS COMPARED' <<< "$UP_OUT" || UW_B="$UW_B [at the top: $(up_why)]"
  up_is "0261 below a: the delta below the top of a repository says that nothing was compared and exits 0, and one at the top compares as before" "$UW_B"
  up_run "$ROOT" --apply "$UW/r/app"; UW_B=""; [[ -z "$(git -C "$UW/r" config --local --get core.hooksPath)" ]] || UW_B="[the outer repository was armed: $(up_why)]"
  us_repo "$UW/l"; printf 'project_name=L\nstack=bash\nworking_mode=r\nui=no\nopusplan_verified=yes\ndesign_surface=no\nmode=new\n' > "$UW/l.answers"
  UP_RC=0; UP_OUT="$(up_env bash "$ROOT/scripts/stamp.sh" "$UW/l.answers" "$UW/l" 2>&1 </dev/null)" || UP_RC=$?
  [[ "$UP_RC" -eq 0 && "$(jq -r '.model // empty' "$UW/l/.claude/settings.json")" == opusplan ]] || UW_B="$UW_B [the legacy answer: $(up_why)]"
  up_is "0261 below b: an apply below the top arms nothing in the outer repository, and an older answers file with the legacy model answer stamps the model setting" "$UW_B"
else bad "0261 below: fixture" "$(tail -1 "$UW"/app.stamp.log 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-below-0261
# >>> SHARD-BEGIN upgrade-uncommitted-0261 tier=push cost=20
if shard_region upgrade-uncommitted-0261; then

UU="$WORK/upgrade-uncommitted-0261"; mkdir -p "$UU/shim"; UU_B=""
if up_base "$UU/a" && up_forge "$UU/f"; then
  uu_first() { head -n 1 <<< "$UP_OUT"; }
  for UU_I in a f; do up_run "$ROOT" "$UU/$UU_I"; [[ "$(uu_first)" != *stop-hook.sh* && "$(uu_first)" != *forge-check.sh* ]] || UU_B="$UU_B [$UU_I, clean: $(uu_first | cut -c1-200)]"; done
  printf '# mine\n' >> "$UU/a/.claude/hooks/stop-hook.sh"; git -C "$UU/a" mv CLAUDE.md MOVED.md
  if [[ "${OSTYPE:-}" != msys* ]]; then printf 'n\n' > "$UU/a/$(printf 'a\nb\033c')"; fi
  up_run "$ROOT" "$UU/a"; [[ "$UP_RC" -eq 0 && "$(uu_first)" == *.claude/hooks/stop-hook.sh*MOVED.md* && "$UP_OUT" != *$'\033'* ]] || UU_B="$UU_B [the report's first line: $(uu_first | cut -c1-300)]"
  up_run "$ROOT" --apply "$UU/a"; [[ "$UP_RC" -eq 0 && "$(uu_first)" == *.claude/hooks/stop-hook.sh*MOVED.md* && "$UP_OUT" != *$'\033'* ]] || UU_B="$UU_B [the apply's first line: $(uu_first | cut -c1-300)]"
  printf '# mine\n' >> "$UU/f/.claude/hooks/forge-check.sh"; up_run "$ROOT" "$UU/f"
  [[ "$UP_RC" -eq 0 && "$(uu_first)" == *.claude/hooks/forge-check.sh* ]] || UU_B="$UU_B [the forge check alone: $(uu_first | cut -c1-300)]"
  up_is "0261 uncommitted a: the report and the apply open with the files that are not committed, no raw byte among them, and a clean instance has none named" "$UU_B"
  printf '#!/bin/bash\ncase " $* " in *" status --porcelain "*) exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$UU/shim/git"; chmod +x "$UU/shim/git"
  up_commit "$UU/f" mine; up_run "$ROOT" "$UU/f"; UU_CLEAN="$UP_RC $(uu_first)"; up_path "$UU/shim" "$ROOT" "$UU/f"
  if [[ "$UP_RC" -eq 0 && "$UU_CLEAN" == "0 "* && "$(uu_first)" != "${UU_CLEAN#0 }" ]]; then ok "0261 uncommitted b: a status git could not give does not read as a clean one"
  else bad "0261 uncommitted b: a status git could not give does not read as a clean one" "clean [$UU_CLEAN], unread [$UP_RC $(uu_first | cut -c1-200)]"; fi
else bad "0261 uncommitted: fixture" "$(tail -1 "$UU/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-uncommitted-0261

# =============================================================================
# A READ THAT FAILED IS NEVER AN ANSWER: where it decides what the apply writes, the apply stops before any write.
# =============================================================================
# >>> SHARD-BEGIN upgrade-unread-0261 tier=slow cost=43
if shard_region upgrade-unread-0261; then

UZ="$WORK/upgrade-unread-0261"; mkdir -p "$UZ/shim"
uz_shim() { printf '#!/bin/bash\ncase " $* " in %s) exit 128 ;; esac\nexec %q "$@"\n' "$1" "$(command -v git)" > "$UZ/shim/git"; chmod +x "$UZ/shim/git"; }
if up_base "$UZ/a"; then
  # an instance that records no baseline, its trunk two commits past the stamp, one hook edited
  jq 'del(.audit)' "$UZ/a/.claude/sdd.json" > "$UZ/j" && cp "$UZ/j" "$UZ/a/.claude/sdd.json"; printf '# mine\n' >> "$UZ/a/.claude/hooks/stop-hook.sh"; up_commit "$UZ/a" later
  UZ_F="$(git -C "$UZ/a" rev-list --max-parents=0 HEAD)"; cp -R "$UZ/a" "$UZ/ok"; UZ_B=""
  for UZ_P in '*" --diff-filter=AM "*' '*":./.githooks/pre-push "*' '*" rev-parse --git-common-dir "*' '*" rev-parse --git-dir "*' '*" rev-parse --show-toplevel "*'; do
    rm -rf "$UZ/w"; cp -R "$UZ/a" "$UZ/w"; uz_shim "$UZ_P"; up_path "$UZ/shim" "$ROOT" --apply "$UZ/w"
    [[ "$UP_RC" -eq 1 ]] && grep -q 'ST-GIT-FAILED\] refusing to refresh: git did not answer these reads' <<< "$UP_OUT" && grep -q '^Next: run git fsck' <<< "$UP_OUT" && [[ -z "$(git -C "$UZ/w" status --porcelain)" ]] && cmp -s "$UZ/a/.git/config" "$UZ/w/.git/config" || UZ_B="$UZ_B [$UZ_P apply: $(up_why)]"
    up_path "$UZ/shim" "$ROOT" "$UZ/w"; [[ "$UP_RC" -eq 0 ]] && grep -q '^git did not answer these reads, which decide what the apply writes, so --apply refuses:$' <<< "$UP_OUT" || UZ_B="$UZ_B [$UZ_P report: $(up_why)]"
  done
  up_is "0261 unread a: a failed read of the hook's history, its bytes or the git directories is named by the report and stops the apply before any write" "$UZ_B"
  up_run "$ROOT" --apply "$UZ/ok"; UZ_B=""; [[ "$UP_RC" -eq 0 && "$(jq -r .audit.baseline "$UZ/ok/.claude/sdd.json")" == "$UZ_F" ]] || UZ_B="[$(up_why "baseline $(jq -r .audit.baseline "$UZ/ok/.claude/sdd.json")")]"
  us_repo "$UZ/n"; cp -R "$UZ/a" "$UZ/n.t"; mv "$UZ/n.t/.git" "$UZ/n.git"; mv "$UZ/n/.git" "$UZ/n.t/.git"; up_run "$ROOT" --apply "$UZ/n.t"; ! grep -q 'ST-GIT-FAILED' <<< "$UP_OUT" || UZ_B="$UZ_B [a repository with no commit: $(up_why)]"
  up_is "0261 unread b: with git answering, the baseline is the commit that added the hook, and a repository with no commit yet is not a failed read" "$UZ_B"
else bad "0261 unread: fixture" "$(tail -1 "$UZ/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-unread-0261

# =============================================================================
# THE HOOKS PATH IS A DIRECTORY, NOT A SPELLING: git runs the same hooks, so nothing is owed and nothing is rewritten.
# =============================================================================
# >>> SHARD-BEGIN upgrade-spelling-0261 tier=slow cost=61
if shard_region upgrade-spelling-0261; then

UP="$WORK/upgrade-spelling-0261"; mkdir -p "$UP"; UP_N=0; UP_B=""; UP_C=""
if up_base "$UP/a"; then
  for UP_S in ./.githooks .githooks/ ABS link wt other; do
    UP_N=$((UP_N + 1)); UP_I="$UP/i$UP_N"; cp -R "$UP/a" "$UP_I"; UP_V="$UP_S"; git -C "$UP_I" config merge.ff no
    case "$UP_S" in
      ABS) UP_V="$UP_I/.githooks" ;;
      link) [[ "${OSTYPE:-}" != msys* ]] || continue; ln -s .githooks "$UP_I/link" ;;
      wt) UP_V=.githooks; git -C "$UP_I" config extensions.worktreeConfig true; git -C "$UP_I" config --worktree core.hooksPath ./.githooks ;;
      other) mkdir "$UP_I/other" ;;
    esac
    git -C "$UP_I" config --local core.hooksPath "$UP_V"; cp "$UP_I/.git/config" "$UP/c$UP_N"
    up_run "$ROOT" "$UP_I"; UP_G="$(grep -c 'still to set' <<< "$UP_OUT")"; up_run "$ROOT" --apply "$UP_I"
    if [[ "$UP_S" == other ]]; then
      [[ "$UP_RC" -eq 0 && "$UP_G" -eq 1 && "$(git -C "$UP_I" config --local --get core.hooksPath)" == .githooks ]] || UP_C="[still to set $UP_G, holds $(git -C "$UP_I" config --local --get core.hooksPath), $(up_why)]"
    else
      [[ "$UP_RC" -eq 0 && "$UP_G" -eq 0 ]] && cmp -s "$UP/c$UP_N" "$UP_I/.git/config" || UP_B="$UP_B [$UP_S: still to set $UP_G, config $(cmp -s "$UP/c$UP_N" "$UP_I/.git/config" && echo as it was || echo rewritten), $(up_why)]"
    fi
  done
  up_is "0261 spelling a: a setting that names .githooks in another spelling, or says false as no, in the clone or in its worktree config, is not still to set, does not refuse the apply and is left as it is written" "$UP_B"
  up_is "0261 spelling b: a setting that names another directory is still to set, and the apply sets it" "$UP_C"
  # c: a stamp meets a worktree-level spelling; a linked worktree whose shared setting is another spelling: in each the
  # hooks run, so a commit that carries a key is refused.
  up_key() { printf 'api_key = "%s"\n' "$(sx_join AKIA ABCDEFGH 12345678)" > "$1/key.txt"; git -C "$1" add key.txt; UP_K="$(up_env git -C "$1" commit -qm key 2>&1)" && return 1; [[ "$UP_K" == *"SLH-SECRET"* ]]; }
  us_repo "$UP/s"; git -C "$UP/s" config extensions.worktreeConfig true; git -C "$UP/s" config --worktree core.hooksPath ./.githooks; up_stamp "$UP/s" ''; UP_B=""
  [[ "$UP_RC" -eq 0 ]] && up_key "$UP/s" || UP_B="[the stamp: $(up_why) $(cut -c1-200 <<< "$UP_K")]"
  git -C "$UP/a" config core.hooksPath ./.githooks; git -C "$UP/a" worktree add -q -b side "$UP/w" > /dev/null 2>&1; up_run "$ROOT" --apply "$UP/w"
  [[ "$UP_RC" -eq 0 ]] && up_key "$UP/w" || UP_B="$UP_B [the linked worktree: $(up_why) $(cut -c1-200 <<< "$UP_K")]"
  up_is "0261 spelling c: a commit that carries a key is refused after a stamp over a worktree-level spelling, and in a linked worktree under another spelling" "$UP_B"
else bad "0261 spelling: fixture" "$(tail -1 "$UP/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-spelling-0261

# =============================================================================
# WHAT THE SECOND READING FOUND: each case is one of its reproductions, red on the bytes it read.
# =============================================================================
# >>> SHARD-BEGIN upgrade-reading-0261 tier=slow cost=132
if shard_region upgrade-reading-0261; then

UQ="$WORK/upgrade-reading-0261"; mkdir -p "$UQ/shim"
cat > "$UQ/shim/mktemp" <<'SHIM'
#!/bin/bash
# The first new copy made beside a live file: the user saves UQ_FILE at that moment, once.
case "$*" in *"/.setlist-new."*) [[ -f "$UQ_ONCE" ]] || { printf '# typed while the refresh ran\n' >> "$UQ_FILE"; : > "$UQ_ONCE"; } ;; esac
PATH="${PATH#*:}" exec mktemp "$@"
SHIM
chmod +x "$UQ/shim/mktemp"
if rm_tree "$UQ/t" && up_base "$UQ/a"; then
  # a: a proved file saved between the proof and the write is backed up, and the workflow is left.
  UQ_BAD=""
  for UQ_F in .claude/hooks/trunk-audit.sh .githooks/pre-push .claude/agents/spec-reader.md .github/workflows/setlist-forge-check.yml; do
    UQ_I="$UQ/a-${UQ_F##*/}"; cp -R "$UQ/a" "$UQ_I"; up_old "$UQ/t" "$UQ_I" "$UQ_F" .claude/hooks/scope-hook.sh
    UP_RC=0; UP_OUT="$(PATH="$UQ/shim:$PATH" UQ_FILE="$UQ_I/$UQ_F" UQ_ONCE="$UQ_I.once" up_env bash "$UQ/t/scripts/refresh-instance.sh" --apply "$UQ_I" 2>&1 </dev/null)" || UP_RC=$?
    UQ_K="$(grep -rl 'typed while the refresh ran' "$UQ_I" --exclude-dir=.git | sed "s#^$UQ_I/##")"
    case "$UQ_F" in .github/*) UQ_W="$UQ_F"; UQ_S='changed while this ran' ;; *) UQ_W="$UQ_F.setlist-backup"; UQ_S="the previous file is kept at $UQ_F.setlist-backup" ;; esac
    [[ -f "$UQ_I.once" && "$UQ_K" == "$UQ_W" ]] && grep -qF "$UQ_S" <<< "$UP_OUT" || UQ_BAD="$UQ_BAD [$UQ_F: the edit stands at '$UQ_K', $(up_why)]"
  done
  up_is "0261 reading a: a proved file saved while the refresh runs keeps a backup, named, and a workflow is left as it is" "$UQ_BAD"
  # b: the main worktree's own .githooks by its absolute path is in force in a linked worktree, once the main holds this set.
  UQ_I="$UQ/b"; cp -R "$UQ/a" "$UQ_I"; up_old "$UQ/t" "$UQ_I" .githooks/pre-push .githooks/setlist-hook-lib.sh
  git -C "$UQ_I" config core.hooksPath "$UQ_I/.githooks"; git -C "$UQ_I" worktree add -q -b side "$UQ/bw" > /dev/null 2>&1; UQ_BAD=""
  up_run "$UQ/t" --apply "$UQ/bw"; [[ "$UP_RC" -eq 3 ]] && grep -q 'run /setlist-sdd:upgrade from the main worktree' <<< "$UP_OUT" || UQ_BAD="[before the main one: $(up_why)]"
  up_run "$UQ/t" --apply "$UQ_I"; [[ "$UP_RC" -eq 0 && "$(git -C "$UQ_I" config --local --get core.hooksPath)" == "$UQ_I/.githooks" ]] || UQ_BAD="$UQ_BAD [the main one: $(up_why)]"
  up_run "$UQ/t" --apply "$UQ/bw"; [[ "$UP_RC" -eq 0 ]] && grep -q 'name the .githooks of the main worktree, which holds this plugin.s set, and merge.ff=false, so that set is in force here' <<< "$UP_OUT" || UQ_BAD="$UQ_BAD [after it: $(up_why)]"
  UQ_H="$(printf '{"cwd":"%s","source":"startup"}' "$UQ/bw" | hook_in "$UQ/bw" | CLAUDE_PROJECT_DIR="$UQ/bw" bash "$UQ/bw/.claude/hooks/regrounding-hook.sh" 2>&1)" || true
  [[ -n "$UQ_H" && "$UQ_H" != *SR-HOOKS-NOT-ARMED* ]] || UQ_BAD="$UQ_BAD [the session start: $(cut -c1-200 <<< "$UQ_H")]"
  up_is "0261 reading b: with the hooks path the absolute .githooks of the main worktree, a linked one ends at 0 after the main one is upgraded, and the session start there is silent" "$UQ_BAD"
  # c: a hook of the user's beside ours, the directory named through a link or another path to it: nothing is displaced.
  UQ_BAD=""
  if [[ "${OSTYPE:-}" != msys* ]]; then
    UQ_I="$UQ/c"; cp -R "$UQ/a" "$UQ_I"; printf '#!/bin/sh\nexit 0\n' > "$UQ_I/.githooks/commit-msg"; chmod +x "$UQ_I/.githooks/commit-msg"; ln -s "$UQ_I/.githooks" "$UQ/clink"; ln -s "$UQ_I" "$UQ/ctop"
    for UQ_F in "$UQ/clink" "$UQ/ctop/.githooks"; do git -C "$UQ_I" config core.hooksPath "$UQ_F"; up_run "$ROOT" --apply "$UQ_I"; [[ "$UP_RC" -eq 0 && "$(git -C "$UQ_I" config --get core.hooksPath)" == "$UQ_F" ]] || UQ_BAD="$UQ_BAD [$UQ_F: $(up_why)]"; done
    mkdir "$UQ/far"; cp "$UQ_I/.githooks/commit-msg" "$UQ/far/"; git -C "$UQ_I" config core.hooksPath "$UQ/far"; cp "$UQ_I/.git/config" "$UQ/cconf"; up_run "$ROOT" --apply "$UQ_I"
    [[ "$UP_RC" -eq 1 ]] && grep -q 'ST-HOOKSPATH-FOREIGN' <<< "$UP_OUT" && cmp -s "$UQ/cconf" "$UQ_I/.git/config" || UQ_BAD="$UQ_BAD [another directory is no longer refused: $(up_why)]"
  fi
  up_is "0261 reading c: a commit-msg beside the Setlist hooks displaces nothing where the setting reaches .githooks through a link, and another directory is still refused, the setting as it was" "$UQ_BAD"
  # d: what is unset is set, and a spelling that stands is left.
  UQ_BAD=""; UQ_I="$UQ/d"; cp -R "$UQ/a" "$UQ_I"
  for UQ_F in "./.githooks unset" "unset false" "unset unset"; do
    read -r UQ_H UQ_K <<< "$UQ_F"; UQ_W=.githooks
    if [[ "$UQ_H" == unset ]]; then git -C "$UQ_I" config --unset core.hooksPath; else UQ_W="$UQ_H"; git -C "$UQ_I" config core.hooksPath "$UQ_H"; fi
    [[ "$UQ_K" == false ]] || git -C "$UQ_I" config --unset merge.ff
    up_run "$ROOT" --apply "$UQ_I"
    [[ "$UP_RC" -eq 0 && "$(git -C "$UQ_I" config --local --get core.hooksPath)" == "$UQ_W" && "$(git -C "$UQ_I" config --local --get merge.ff)" == false ]] || UQ_BAD="$UQ_BAD [$UQ_F: holds $(git -C "$UQ_I" config --local --get-regexp '^(core\.hookspath|merge\.ff)$' | tr '\n' ' ') $(up_why)]"
  done
  up_is "0261 reading d: the apply sets the setting that is missing and leaves the one that stands as it is written" "$UQ_BAD"
  # e: the Next line for a record gone from the tree alone can be followed, and a remove is not read as a hand.
  UQ_BAD=""; UQ_I="$UQ/e"; cp -R "$UQ/a" "$UQ_I"; mv "$UQ_I/.claude/stamp-record.json" "$UQ/e.rec"; up_run "$ROOT" "$UQ_I"
  grep -qx 'Next: git checkout HEAD -- .claude/stamp-record.json, then run /setlist-sdd:upgrade again.' <<< "$UP_OUT" || UQ_BAD="[not committed: $(grep -A1 '^the stamp record' <<< "$UP_OUT" | tail -1)]"
  git -C "$UQ_I" checkout -q HEAD -- .claude/stamp-record.json; jq '.mine = true' "$UQ_I/.claude/sdd.json" > "$UQ/e.j"; cat "$UQ/e.j" > "$UQ_I/.claude/sdd.json"; git -C "$UQ_I" add -A; git -C "$UQ_I" -c core.hooksPath=/dev/null commit -qm mine
  env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$UQ_I" > "$UQ/e.rm" 2>&1 </dev/null || true
  [[ -f "$UQ_I/.claude/sdd.json" && ! -e "$UQ_I/.claude/stamp-record.json" ]] || UQ_BAD="$UQ_BAD [fixture: the remove left no config, or kept the record]"
  up_run "$ROOT" "$UQ_I"; ! grep -q '^the stamp record' <<< "$UP_OUT" || UQ_BAD="$UQ_BAD [after a remove not committed]"
  git -C "$UQ_I" add -A; git -C "$UQ_I" -c core.hooksPath=/dev/null commit -qm removed; up_run "$ROOT" "$UQ_I"; ! grep -q '^the stamp record' <<< "$UP_OUT" || UQ_BAD="$UQ_BAD [after a remove committed]"
  # a remove that kept an edited workflow, and with it the check, the audit and the library it runs.
  UQ_I="$UQ/e3"; cp -R "$UQ/a" "$UQ_I"; printf '# mine\n' >> "$UQ_I/.github/workflows/setlist-forge-check.yml"; up_commit "$UQ_I" mine; env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$UQ_I" > "$UQ/e3.rm" 2>&1 </dev/null || true
  [[ -f "$UQ_I/.claude/sdd.json" && -f "$UQ_I/.githooks/setlist-hook-lib.sh" && ! -e "$UQ_I/.githooks/pre-commit" ]] || UQ_BAD="$UQ_BAD [fixture: the remove kept other files]"
  for UQ_F in tree committed; do up_run "$ROOT" "$UQ_I"; ! grep -q '^the stamp record' <<< "$UP_OUT" || UQ_BAD="$UQ_BAD [after a remove that kept the workflow, $UQ_F]"; up_commit "$UQ_I" removed > /dev/null 2>&1 || true; done
  # the record goes in one change with a retired hook: that is a hand, and it is still said.
  UQ_I="$UQ/e2"; cp -R "$UQ/a" "$UQ_I"; printf '#!/bin/sh\n' > "$UQ_I/.claude/hooks/commit-gate.sh"; up_commit "$UQ_I" gate; git -C "$UQ_I" rm -q .claude/hooks/commit-gate.sh .claude/stamp-record.json; git -C "$UQ_I" -c core.hooksPath=/dev/null commit -qm retired
  up_run "$ROOT" "$UQ_I"; grep -q '^the stamp record: .* deleted it' <<< "$UP_OUT" || UQ_BAD="$UQ_BAD [silent beside a retired hook]"
  up_is "0261 reading e: a record gone from the tree alone is put back by the line as printed, and after a remove that kept the config nothing tells the user to restore it" "$UQ_BAD"
  # f: an instance whose whole directory is untracked below the top of a repository has what is written over named.
  us_repo "$UQ/f"; mkdir "$UQ/f/x"; cp -R "$UQ/a" "$UQ/f/x/app"; mv "$UQ/f/x/app/.git" "$UQ/f.git"; UQ_BAD=""
  up_run "$ROOT" "$UQ/f/x/app"; [[ "$(head -n 1 <<< "$UP_OUT")" != *scope-hook.sh* ]] || UQ_BAD="[unedited: $(head -n 1 <<< "$UP_OUT" | cut -c1-260)]"
  printf '# mine\n' >> "$UQ/f/x/app/.claude/hooks/scope-hook.sh"; up_run "$ROOT" "$UQ/f/x/app"
  [[ "$UP_RC" -eq 0 && "$(head -n 1 <<< "$UP_OUT")" == *.claude/hooks/scope-hook.sh* ]] || UQ_BAD="$UQ_BAD [edited: $(up_why) $(head -n 1 <<< "$UP_OUT" | cut -c1-260)]"
  up_is "0261 reading f: in an instance no file of which is tracked, the report opens with the edited file the refresh may write over, and names it only when it is edited" "$UQ_BAD"
  # h: a file that could not be replaced stands as the user left it, beside the copy made of it.
  UQ_I="$UQ/h"; UQ_F=.claude/hooks/trunk-audit.sh; cp -R "$UQ/a" "$UQ_I"; printf '# mine\n' >> "$UQ_I/$UQ_F"; cp "$UQ_I/$UQ_F" "$UQ/h.mine"; mkdir -p "$UQ/hmv"; UQ_BAD=""
  printf '#!/bin/bash\nfor a in "$@"; do :; done\ncase "$a" in */.claude/hooks/trunk-audit.sh) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v mv)" > "$UQ/hmv/mv"; chmod +x "$UQ/hmv/mv"
  up_path "$UQ/hmv" "$ROOT" --apply "$UQ_I"
  [[ "$UP_RC" -eq 1 ]] && cmp -s "$UQ/h.mine" "$UQ_I/$UQ_F" && cmp -s "$UQ/h.mine" "$UQ_I/$UQ_F.setlist-backup" || UQ_BAD="[$(up_why) $(ls "$UQ_I/.claude/hooks" | tr '\n' ' ')]"
  up_is "0261 reading h: a file the refresh could not replace is the user's still, with a backup of the same bytes, and the run fails" "$UQ_BAD"
  # i: what the user saves while the refresh runs is never recorded as the stamp's, so the remove leaves it.
  UQ_BAD=""; UQ_F=.github/workflows/setlist-forge-check.yml
  cat > "$UQ/shim2" <<'SHIM'
#!/bin/bash
# The first rewrite of the record: the user saves UQ_FILE at that moment, once.
case "$*" in *".plugin_version = "*) [[ -f "$UQ_ONCE" ]] || { printf '# typed while the refresh ran\n' >> "$UQ_FILE"; : > "$UQ_ONCE"; } ;; esac
PATH="${PATH#*:}" exec jq "$@"
SHIM
  mkdir "$UQ/shimj"; mv "$UQ/shim2" "$UQ/shimj/jq"; chmod +x "$UQ/shimj/jq"; up_forge "$UQ/fg"
  for UQ_W in "a shim $UQ_F" "fg shim $UQ_F" "a shimj .claude/hooks/scope-hook.sh" "fg shimj $UQ_F"; do
    read -r UQ_S UQ_H UQ_K <<< "$UQ_W"; UQ_I="$UQ/i-$UQ_S-$UQ_H"; cp -R "$UQ/$UQ_S" "$UQ_I"; up_old "$UQ/t" "$UQ_I" "$UQ_K" .claude/hooks/forge-check.sh
    [[ "$UQ_W" != "a shim "* ]] || up_old "$UQ/t" "$UQ_I" .claude/hooks/scope-hook.sh # staged before the workflow, so the save comes first
    UP_RC=0; UP_OUT="$(PATH="$UQ/$UQ_H:$PATH" UQ_FILE="$UQ_I/$UQ_K" UQ_ONCE="$UQ_I.once" up_env bash "$UQ/t/scripts/refresh-instance.sh" --apply "$UQ_I" 2>&1 </dev/null)" || UP_RC=$?
    [[ -f "$UQ_I.once" ]] && grep -q 'typed while' "$UQ_I/$UQ_K" && [[ "$(up_rec "$UQ_I" "$UQ_K")" != "$(up_blob "$UQ_I/$UQ_K")" && "$(up_rec "$UQ_I" .claude/hooks/forge-check.sh)" == "$(up_blob "$UQ_I/.claude/hooks/forge-check.sh")" ]] || UQ_BAD="$UQ_BAD [$UQ_W: $(up_why "record $(up_rec "$UQ_I" "$UQ_K" | cut -c1-8)")]"
    env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$UQ_I" > "$UQ_I.rm" 2>&1 </dev/null || true
    grep -q 'typed while' "$UQ_I/$UQ_K" 2>/dev/null || UQ_BAD="$UQ_BAD [$UQ_W: the remove took the edit]"
  done
  up_is "0261 reading i: an edit saved while the refresh runs is not recorded as the stamp's, on the full set and the forge check alone, and the remove leaves it" "$UQ_BAD"
  # j: the .githooks of the main worktree is in force only with its hooks executable and this instance's bytes.
  UQ_BAD=""
  if [[ "${OSTYPE:-}" != msys* ]]; then
    uq_start() { printf '{"cwd":"%s","source":"startup"}' "$UQ/bw" | hook_in "$UQ/bw" | CLAUDE_PROJECT_DIR="$UQ/bw" bash "$UQ/bw/.claude/hooks/regrounding-hook.sh" 2>&1; }
    chmod -x "$UQ"/b/.githooks/pre-*; up_run "$UQ/t" --apply "$UQ/bw"; [[ "$UP_RC" -eq 3 ]] || UQ_BAD="[not executable: $(up_why)]"
    [[ "$(uq_start)" == *SR-HOOKS-NOT-ARMED* ]] || UQ_BAD="$UQ_BAD [not executable: the session start is silent]"
    chmod +x "$UQ"/b/.githooks/pre-*; [[ "$(uq_start)" != *SR-HOOKS-NOT-ARMED* ]] || UQ_BAD="$UQ_BAD [executable again: the session start warns]"
    mv "$UQ/b/.githooks" "$UQ/b.hooks"; mkdir "$UQ/b/.githooks"; printf '#!/bin/sh\n' > "$UQ/b/.githooks/pre-commit"; chmod +x "$UQ/b/.githooks/pre-commit"
    [[ "$(uq_start)" == *SR-HOOKS-NOT-ARMED* ]] || UQ_BAD="$UQ_BAD [a team hook alone: the session start is silent]"
    up_run "$UQ/t" --apply "$UQ/bw"; [[ "$UP_RC" -eq 3 ]] || UQ_BAD="$UQ_BAD [a team hook alone: $(up_why)]"
  fi
  up_is "0261 reading j: in a linked worktree a main worktree whose hooks are not executable, or are not Setlist's, is not read as in force by the refresh or the session start" "$UQ_BAD"
  # k: a customised Setlist hook is named as one under any spelling of the setting, by the refresh and the stamp.
  UQ_I="$UQ/k"; cp -R "$UQ/a" "$UQ_I"; printf '# mine\n' >> "$UQ_I/.githooks/pre-commit"; up_commit "$UQ_I" mine; git -C "$UQ_I" config core.hooksPath "$UQ_I/.githooks"; UQ_BAD=""
  up_run "$ROOT" --apply "$UQ_I"; [[ "$UP_RC" -eq 1 ]] && grep -q "is Setlist's own directory" <<< "$UP_OUT" || UQ_BAD="[the refresh: $(up_why)]"
  up_is "0261 reading k: a customised hook is refused as one where the setting is the absolute path of .githooks" "$UQ_BAD"
else bad "0261 reading: fixture" "$(tail -1 "$UQ/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-reading-0261

# =============================================================================
# WHAT A REPORT COSTS IN GIT PROCESSES (spec 0266). Where each git process starts slowly, one process per
# stamped file made the report take minutes. The stamped files are read in one process, and the bars below are
# what an upgrade may cost: a reader that goes back to asking git once per file adds a dozen at least.
# =============================================================================
# >>> SHARD-BEGIN upgrade-gitcalls-0266 tier=push cost=19
if shard_region upgrade-gitcalls-0266; then

UG="$WORK/upgrade-gitcalls-0266"; mkdir -p "$UG/count" "$UG/short"
UG_GIT="$(command -v git)"
if up_base "$UG/a" && rm_tree "$UG/t"; then
  up_old "$UG/t" "$UG/a" .claude/hooks/scope-hook.sh .githooks/pre-commit .claude/agents/spec-reader.md .github/workflows/setlist-forge-check.yml
  # one commit in all, so what the delta asks about each later commit is not in the count
  git -C "$UG/a" reset -q --soft HEAD~1 && git -C "$UG/a" -c core.hooksPath=/dev/null commit -q --amend -m stamp
  # a git that writes one line per process, and one whose answer about many files is one line short
  printf '#!/bin/bash\nprintf "%%s\\n" "$1 $2 $3" >> "%s/calls"\nexec "%s" "$@"\n' "$UG" "$UG_GIT" > "$UG/count/git"
  cat > "$UG/short/git" <<SHIM
#!/bin/bash
if [[ "\$1 \$2" == "hash-object --no-filters" && "\$#" -gt 4 ]]; then "$UG_GIT" "\$@" | sed '\$d'; exit 0; fi
exec "$UG_GIT" "\$@"
SHIM
  chmod +x "$UG/count/git" "$UG/short/git"
  up_run "$UG/t" "$UG/a"; UG_PLAIN="$UP_RC $UP_OUT"; UG_BAD=""
  grep -q 'would be replaced with no backup:$' <<< "$UP_OUT" || UG_BAD="$UG_BAD [fixture: no file reads as a release's: $(up_why)]"
  for UG_W in "report 25" "--delta 57"; do
    read -r UG_M UG_BAR <<< "$UG_W"; UG_A=(); [[ "$UG_M" == report ]] || UG_A=("$UG_M"); : > "$UG/calls"
    UP_RC=0; UP_OUT="$(PATH="$UG/count:$PATH" up_env bash "$UG/t/scripts/refresh-instance.sh" ${UG_A[@]+"${UG_A[@]}"} "$UG/a" 2>&1 </dev/null)" || UP_RC=$?
    UG_N="$(grep -c . "$UG/calls" || true)"
    [[ "$UP_RC" -eq 0 && "$UG_N" -gt 5 && "$UG_N" -le "$UG_BAR" ]] || UG_BAD="$UG_BAD [$UG_M: $UG_N git processes, at most $UG_BAR; $(up_why)]"
    printf '  (%s: %s git processes, bar %s)\n' "$UG_M" "$UG_N" "$UG_BAR"
  done
  up_is "0266 git calls a: the report and the delta of a refresh stay within their count of git processes" "$UG_BAD"
  UP_RC=0; UP_OUT="$(PATH="$UG/short:$PATH" up_env bash "$UG/t/scripts/refresh-instance.sh" "$UG/a" 2>&1 </dev/null)" || UP_RC=$?
  if [[ "$UP_RC $UP_OUT" == "$UG_PLAIN" ]]; then UG_BAD=""; else UG_BAD="[$(diff <(printf '%s\n' "$UG_PLAIN") <(printf '%s\n' "$UP_RC $UP_OUT") | head -4 | cut -c1-200 | tr '\n' ' ')]"; fi
  up_is "0266 git calls b: an answer about many files that is one short names none of them, and the report reads as it does with a whole answer" "$UG_BAD"
else bad "0266 git calls: fixture" "$(tail -1 "$UG/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END upgrade-gitcalls-0266

# =============================================================================
# A RUN THAT STOPPED BEFORE ITS RECORD MOVED, RUN AGAIN (leg 2 of 2.21.0, F3, and leg 1, F4), and the spelling of the
# hooks path read the same with or without the directory (leg 1, F7). The run again records each path the stopped run
# delivered and did not record, says that it finished it, and removes and names the temporary copy of the record a killed run left.
# A config a person changed beyond the fields a refresh writes keeps its old entry.
# =============================================================================
# >>> SHARD-BEGIN refresh-record-0266-r2 tier=slow cost=52
if shard_region refresh-record-0266-r2; then

RK="$WORK/refresh-record-0266-r2"; mkdir -p "$RK"
RK_FIN='^refresh-instance.sh: finished what an earlier refresh left undone'
RK_STRAY='^refresh-instance.sh: removed .claude/stamp-record.json.refresh.[0-9][0-9]*, a temporary copy the run that was stopped left$'
rk_whole() { # rk_whole <instance> <path>...: the paths whose record entry is not the blob of the file
  local p; for p in "${@:2}"; do [[ "$(up_rec "$1" "$p")" == "$(up_blob "$1/$p")" ]] || printf ' %s' "$p"; done
}
# a: a grow stopped where the record is renamed into place (the rename fails), then run again.
mkdir -p "$RK/failmv"; printf '#!/bin/bash\nfor a in "$@"; do :; done\ncase "$a" in */.claude/stamp-record.json) echo "mv: refused" >&2; exit 1 ;; esac\nexec %q "$@"\n' "$(command -v mv)" > "$RK/failmv/mv"; chmod +x "$RK/failmv/mv"
if us_repo "$RK/a" && printf 'project_name=P\nstack=x\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\ntrunk=main\nprofile=solo\n' > "$RK/a.answers" \
   && bash "$ROOT/scripts/stamp.sh" "$RK/a.answers" "$RK/a" > "$RK/a.stamp.log" 2>&1 && up_commit "$RK/a" stamp; then
  up_path "$RK/failmv" "$ROOT" --apply --grow "$RK/a"; RK_B=""; RK_1="$UP_RC"
  [[ "$RK_1" -ne 0 && -f "$RK/a/.github/CODEOWNERS" ]] || RK_B="[fixture: the grow did not stop after the ownership file, $(up_why)]"
  up_run "$ROOT" --apply --grow "$RK/a"
  [[ "$UP_RC" -eq 0 ]] || RK_B="$RK_B [run again: $(up_why)]"
  RK_W="$(rk_whole "$RK/a" .github/CODEOWNERS .claude/sdd.json)"; [[ -z "$RK_W" ]] || RK_B="$RK_B [not recorded:$RK_W]"
  grep -q "$RK_FIN" <<< "$UP_OUT" && grep -q '^  .github/CODEOWNERS$' <<< "$UP_OUT" && grep -q '^  .claude/sdd.json$' <<< "$UP_OUT" || RK_B="$RK_B [the run again does not say what it finished: $(grep -A3 'stamp-record' <<< "$UP_OUT" | tr '\n' ' ' | cut -c1-300)]"
  up_is "0266 r2 record a: a grow stopped before its record moved is finished by the run again, which records the ownership file and the config and says so" "$RK_B"
else bad "0266 r2 record a: fixture" "$(tail -1 "$RK/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# b: a refresh killed at the rename of the record, run again; c: the same, with the config changed by a person before
# the run again, which keeps its old entry.
if up_base "$RK/b" && rm_tree "$RK/t"; then
  up_old "$RK/t" "$RK/b" .claude/hooks/scope-hook.sh; cp -R "$RK/b" "$RK/c"; up_kill "$RK/kill" "*/.claude/stamp-record.json"; RK_B=""
  for RK_I in b c; do
    up_path "$RK/kill" "$RK/t" --apply "$RK/$RK_I"; [[ "$UP_RC" -eq 137 ]] || RK_B="$RK_B [$RK_I: not killed, $(up_why)]"
  done
  RK_OLD="$(up_rec "$RK/b" .claude/sdd.json)"
  [[ "$RK_OLD" != "$(up_blob "$RK/b/.claude/sdd.json")" ]] || RK_B="$RK_B [fixture: the killed run left the record whole]"
  up_run "$RK/t" "$RK/b"; grep -q "^  left by a refresh that was stopped, a temporary copy nothing reads, yours to delete: .claude/stamp-record.json.refresh.[0-9][0-9]*$" <<< "$UP_OUT" || RK_B="$RK_B [the report does not name the copy: $(up_why)]"
  up_run "$RK/t" --apply "$RK/b"
  [[ "$UP_RC" -eq 0 ]] || RK_B="$RK_B [run again: $(up_why)]"
  RK_W="$(rk_whole "$RK/b" .claude/sdd.json .claude/hooks/scope-hook.sh)"; [[ -z "$RK_W" ]] || RK_B="$RK_B [not recorded:$RK_W]"
  grep -q "$RK_FIN" <<< "$UP_OUT" && grep -q '^  .claude/sdd.json$' <<< "$UP_OUT" || RK_B="$RK_B [the run again does not say what it finished]"
  grep -q "$RK_STRAY" <<< "$UP_OUT" && [[ -z "$(find "$RK/b/.claude" -name 'stamp-record.json.refresh.*')" ]] || RK_B="$RK_B [the copy the killed run left is not named, or not removed: $(up_why)]"
  up_is "0266 r2 record b: a refresh killed at the rename of its record is finished by the run again, which records the config, says so, and removes and names the copy the killed run left" "$RK_B"
  jq '.mine = 1' "$RK/c/.claude/sdd.json" > "$RK/c.cfg" && cat "$RK/c.cfg" > "$RK/c/.claude/sdd.json"; RK_OLD="$(up_rec "$RK/c" .claude/sdd.json)"
  up_run "$RK/t" --apply "$RK/c"; RK_B=""
  [[ "$UP_RC" -eq 0 && "$(up_rec "$RK/c" .claude/sdd.json)" == "$RK_OLD" ]] && ! grep -q "$RK_FIN" <<< "$UP_OUT" || RK_B="[the changed config was recorded, or the run failed: $(up_why)]"
  up_is "0266 r2 record c: a config changed beyond the fields a refresh writes keeps its old entry over the run again" "$RK_B"
else bad "0266 r2 record b: fixture" "$(tail -1 "$RK/b.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# d: the forge check alone, killed at the rename of its record after the config moved, then run again.
if up_forge "$RK/f"; then
  jq '.plugin.version = "2.19.0"' "$RK/f/.claude/sdd.json" > "$RK/f.cfg" && cat "$RK/f.cfg" > "$RK/f/.claude/sdd.json"
  jq --arg b "$(up_blob "$RK/f/.claude/sdd.json")" '.files[".claude/sdd.json"] = $b' "$RK/f/.claude/stamp-record.json" > "$RK/f.rec" && cat "$RK/f.rec" > "$RK/f/.claude/stamp-record.json"
  up_commit "$RK/f" older; up_path "$RK/kill" "$ROOT" --apply "$RK/f"; RK_B=""
  [[ "$UP_RC" -eq 137 && "$(up_rec "$RK/f" .claude/sdd.json)" != "$(up_blob "$RK/f/.claude/sdd.json")" ]] || RK_B="[fixture: not killed between the config and the record, $(up_why)]"
  up_run "$ROOT" --apply "$RK/f"
  [[ "$UP_RC" -eq 0 && -z "$(rk_whole "$RK/f" .claude/sdd.json)" ]] || RK_B="$RK_B [run again: $(up_why)]"
  grep -q "$RK_FIN.*\.claude/sdd\.json\.$" <<< "$UP_OUT" && grep -q "$RK_STRAY" <<< "$UP_OUT" || RK_B="$RK_B [the run again does not say what it finished, or the copy: $(up_why)]"
  up_is "0266 r2 record d: the forge check alone, killed at the rename of its record, is finished by the run again, which records the config and says so" "$RK_B"
else bad "0266 r2 record d: fixture" "$(tail -1 "$RK/f.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# e: one spelling of the hooks path: the remove takes back what names .githooks, in any spelling and whether or not the
# directory stands, and restores the earlier value; a setting that names another directory is left.
RK_B=""
if up_base "$RK/h"; then
  RK_N=0
  for RK_D in "present .githooks" "present .githooks/" "present ./.githooks/" "present .//.githooks" "present ././/.githooks" "present ABS//.githooks" "present ABS/./.githooks/" "absent .//.githooks" "absent ABS//.githooks" \
    "present other" "present ../.githooks" "present .githooksx" "present ./.githooksx/" "absent other"; do
    RK_N=$((RK_N + 1)); RK_I="$RK/h$RK_N"; cp -R "$RK/h" "$RK_I"; [[ "$RK_D" != absent* ]] || { rm -rf "$RK_I/.githooks"; up_commit "$RK_I" gone; }
    RK_V="${RK_D#* }"; RK_V="${RK_V/#ABS/$(cd "$RK_I" && pwd -P)}"; RK_W=.husky; case "$RK_D" in *other|*..*|*hooksx*) RK_W="$RK_V" ;; esac
    git -C "$RK_I" config core.hooksPath "$RK_V"; git -C "$RK_I" config setlist-stamp.hooksPathSet true; git -C "$RK_I" config setlist-stamp.hooksPath .husky
    up_env bash "$ROOT/scripts/unstamp.sh" --yes "$RK_I" > "$RK_I.out" 2>&1 </dev/null
    [[ "$(git -C "$RK_I" config --local --get core.hooksPath)" == "$RK_W" ]] || RK_B="$RK_B [$RK_D: holds '$(git -C "$RK_I" config --local --get core.hooksPath)', $(tail -n 1 "$RK_I.out" | cut -c1-160)]"
  done
else RK_B="[fixture: $(tail -1 "$RK/h.stamp.log" 2>/dev/null | cut -c1-200)]"; fi
up_is "0266 r2 hooks path: the remove restores the earlier value over every spelling of .githooks, the directory there or gone, and leaves a setting that names another directory" "$RK_B"

fi; shard_region_end
# <<< SHARD-END refresh-record-0266-r2

# >>> SHARD-BEGIN old-names-0284 tier=push cost=20
if shard_region old-names-0284; then
# THE OLD COMMAND NAMES AN INSTANCE STILL CARRIES (spec 0284). The names are planted by a printf, so this file holds none.
ON="$WORK/old-names"; mkdir -p "$ON/shim"; ON_S=setlist; ON_F=sdd-framework; ON_D=sdd; ON_H='old command names, REPORTED'
up_base "$ON/i" || bad "0284 old names: the fixture" "the stamp could not be made: $(tail -n 2 "$ON/i.stamp.log" 2>/dev/null)"
printf '\nThe repository is AlexCiortan/%s, its file is setlist.md, AlexCiortan/%s:main too, and http://host/%s:80 is a port.\nThe check is the setlist forge check. Run /setlist-sdd:new, or install setlist-sdd@setlist.\nsetlist: look up a code\n' "$ON_S" "$ON_S" "$ON_S" >> "$ON/i/CLAUDE.md"
printf 'docker run -v ~/%s:/work -v ${HOME}/%s:/work2 -v /%s:/work3 -v "$PWD":/%s:ro <owner>/%s:main /%s:newer me/%s:new, a checkout at ~/%s: go there, my-%s@setlist %s@setlist-old\n' "$ON_S" "$ON_S" "$ON_S" "$ON_S" "$ON_S" "$ON_S" "$ON_S" "$ON_S" "$ON_S" "$ON_S" >> "$ON/i/CLAUDE.md"
printf '{"permissions": {"deny": ["Skill(setlist-sdd:upgrade)", "Skill(setlist-sdd:*)"]}, "enabledPlugins": {"setlist-sdd@setlist": true}, "x": "%s: a word", "y": "Bash(npm run %s:build)", "z": "Bash(make %s:new)"}\n' "$ON_S" "$ON_D" "$ON_D" > "$ON/i/.claude/settings.local.json"
up_commit "$ON/i" control; up_run "$ROOT" "$ON/i"; ON_B=""
[[ "$UP_RC" -eq 0 && "$UP_OUT" == *"plugin"* && "$UP_OUT" != *"old command names"* ]] || ON_B="$(up_why report) $(grep -A3 'old command names' <<< "$UP_OUT" | tr '\n' ' ')"
up_is "0284 old names a: a fresh stamp, and text that names the repository, the files, the check, a mount, a port and the new names, print no old name" "$ON_B"
# Planted, one row each: <file>|<the text of its line>|<old>|<new>. One command stands in every file and on two lines of
# one, a line names one command twice, and an empty file stands in the list before the settings files.
ON_C="/$ON_S:checkpoint"; ON_NC=/setlist-sdd:checkpoint
ON_ROWS=("CLAUDE.md|in the primer $ON_C|$ON_C|$ON_NC" "AGENTS.md|in the agents file $ON_C|$ON_C|$ON_NC" "specs/TEMPLATE.md|in the template $ON_C|$ON_C|$ON_NC"
  ".gitignore|# in the ignore file $ON_C|$ON_C|$ON_NC" ".github/CODEOWNERS|# in the forge copy $ON_C|$ON_C|$ON_NC" "docs/CODEOWNERS|# in the docs copy $ON_C|$ON_C|$ON_NC"
  ".claude/skills/scaffold/SKILL.md|in the scaffold skill $ON_C|$ON_C|$ON_NC" "RUNBOOK.md|$ON_C in a fence|$ON_C|$ON_NC" "RUNBOOK.md|> $ON_C in a quote|$ON_C|$ON_NC"
  "RUNBOOK.md|bold **/$ON_F:gate** here|/$ON_F:gate|/setlist-sdd:gate" "RUNBOOK.md|twice \`/$ON_D:gate\` and /$ON_D:gate|/$ON_D:gate|/setlist-sdd:gate" "RUNBOOK.md|a form /$ON_S:<skill>|/$ON_S:|/setlist-sdd:"
  "RUNBOOK.md|<kbd>$ON_C</kbd>|$ON_C|$ON_NC" "RUNBOOK.md|they begin with /$ON_S:.|/$ON_S:|/setlist-sdd:" "RUNBOOK.md|the \`$ON_S:board\` skill|$ON_S:board|setlist-sdd:board" "RUNBOOK.md|a rule Skill($ON_S:gate) in prose|$ON_S:gate|setlist-sdd:gate"
  "RUNBOOK.md|the oldest id $ON_F@spec-driven-development|$ON_F@spec-driven-development|setlist-sdd@setlist" "RUNBOOK.md|run claude plugin update $ON_S@setlist.|$ON_S@setlist|setlist-sdd@setlist")
mkdir -p "$ON/i/docs" "$ON/i/.github" "$ON/i/journal"; : > "$ON/i/CODEOWNERS"; printf '\n```\n' >> "$ON/i/RUNBOOK.md"
for ON_R in "${ON_ROWS[@]}"; do ON_P="${ON_R%%|*}"; ON_X="${ON_R#*|}"; printf '%s\n' "${ON_X%%|*}" >> "$ON/i/$ON_P"; [[ "$ON_X" != *"in a fence"* ]] || printf '```\n' >> "$ON/i/$ON_P"; done
printf '{\n"permissions": {"deny": [\n"Skill(%s:upgrade)",\n"Skill(%s:*)",\n"Skill(setlist-sdd:new)"\n]},\n"enabledPlugins": {\n"%s@setlist": true\n}}\n' "$ON_S" "$ON_D" "$ON_F" > "$ON/i/.claude/settings.local.json"
jq --arg r "Skill($ON_S:upgrade)" '.permissions.deny = ((.permissions.deny // []) + [$r])' "$ON/i/.claude/settings.json" > "$ON/j" && cp "$ON/j" "$ON/i/.claude/settings.json"
for f in journal/0001-x.md specs/0099-x.md DECISIONS.md .claude/skills/verify/SKILL.md; do printf '\nWe ran /%s:new.\n' "$ON_S" >> "$ON/i/$f"; done
up_commit "$ON/i" planted
on_line() { grep -nxF -- "$2" "$ON/i/$1" | cut -d: -f1; }
on_want() { # on_want: the lines the report must print, sorted
  local r p x o; for r in "${ON_ROWS[@]}"; do p="${r%%|*}"; x="${r#*|}"; o="${x#*|}"; printf '  %s:%s names %s; it is now %s\n' "$p" "$(on_line "$p" "${x%%|*}")" "${o%%|*}" "${o#*|}"; done
  printf '  .claude/settings.json:%s names %s; it is now %s\n' "$(grep -nF "($ON_S:upgrade)" "$ON/i/.claude/settings.json" | cut -d: -f1)" "$ON_S:upgrade" setlist-sdd:upgrade
  printf '  .claude/settings.local.json:%s names %s; it is now %s\n' 3 "$ON_S:upgrade" setlist-sdd:upgrade 4 "$ON_D:*" 'setlist-sdd:*' 8 "$ON_F@setlist" setlist-sdd@setlist
}
on_read() { # on_read <word>: the report prints those lines and no other -> ON_B
  local d; ON_B=""; [[ "$UP_RC" -eq 0 && "$UP_OUT" == *"$ON_H"* ]] || ON_B="$(up_why "$1")"
  d="$(diff <(on_want | LC_ALL=C sort) <(grep '; it is now ' <<< "$UP_OUT" | LC_ALL=C sort))" || ON_B="$ON_B [wanted <, printed >: $(tr '\n' ' ' <<< "$d" | cut -c1-600)]"
}
up_run "$ROOT" "$ON/i"; on_read report
up_is "0284 old names b: the report names every old command of the files it reads, fences and quotes included, by line and new spelling, and nothing else" "$ON_B"
ON_FILES="CLAUDE.md AGENTS.md RUNBOOK.md specs/TEMPLATE.md .gitignore .github/CODEOWNERS docs/CODEOWNERS CODEOWNERS .claude/skills/scaffold/SKILL.md .claude/settings.json .claude/settings.local.json"
printf '# in the root copy %s\n' "$ON_C" > "$ON/i/CODEOWNERS"; ON_ROWS+=("CODEOWNERS|# in the root copy $ON_C|$ON_C|$ON_NC"); up_commit "$ON/i" root
# shellcheck disable=SC2086 # the names are words
ON_T="$(cd "$ON/i" && git hash-object $ON_FILES)"; up_run "$ROOT" --apply "$ON/i"; on_read apply
# shellcheck disable=SC2086 # the names are words
[[ -n "$ON_T" && "$ON_T" == "$(cd "$ON/i" && git hash-object $ON_FILES)" ]] || ON_B="$ON_B [a file of the project was edited]"
up_is "0284 old names c: the apply names the same lines, ends in the same status and edits none of the files" "$ON_B"
# Catches: a match() asked of the result of a function. One release of the BWK awk (20231127) frees that text before it
# reads where the match stood, and drops matches at random, so the report missed names there and nowhere else.
ON_B="$(cd "$ROOT" && grep -nE '(^|[^A-Za-z0-9_])match\([ ]*[A-Za-z_][A-Za-z0-9_]*\(' scripts/*.sh templates/git-hooks/* templates/hooks/*.sh 2>&1 | cut -c1-160)"
up_is "0285 old names awk: no shipped awk program asks match() of the result of a function" "$ON_B"
# Three awks that fail on this read alone: no output, records and an end but a bad status (one file unread), records and
# no end. Each is said, and never read as none or as the whole.
ON_B=""; ON_AWK="$(type -P awk)"
for ON_X in 'exit 2' 'printf "L\t1\t1\told\tnew\nS\n"; exit 2' 'printf "L\t1\t1\told\tnew\n"; exit 0'; do
  printf '#!/bin/bash\ncase "$*" in *"%s|%s"*) %s ;; esac\nexec %q "$@"\n' "$ON_S" "$ON_F" "${ON_X//\\/\\}" "$ON_AWK" > "$ON/shim/awk"; chmod +x "$ON/shim/awk"
  up_path "$ON/shim" "$ROOT" "$ON/i"
  [[ "$UP_RC" -eq 0 && "$UP_OUT" == *"old command names: NOT read to the end"* && "$UP_OUT" != *"$ON_H"* ]] || ON_B="$ON_B [$ON_X: $(up_why)]"
done
mkdir "$ON/bare"; cp -R "$ROOT/.claude-plugin" "$ROOT/scripts" "$ROOT/templates" "$ROOT/setlist.md" "$ROOT/setlist-operations.md" "$ROOT/setlist-changelog.md" "$ON/bare/"
up_run "$ON/bare" "$ON/i"
[[ "$UP_OUT" == *"old command names: NOT read to the end"* && "$UP_OUT" != *"$ON_H"* ]] || ON_B="$ON_B [no skills in the plugin: $(up_why)]"
up_is "0284 old names d: a read that fails, whole or in part, or a plugin with no skill to ask, is said, and is never taken for no old name" "$ON_B"
fi; shard_region_end
# <<< SHARD-END old-names-0284
