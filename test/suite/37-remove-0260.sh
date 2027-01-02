# Shard 37: the remove, its no-record reading and its printed lines (spec 0260). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE RELEASED BYTES. With no stamp record, scripts/unstamp.sh reads the list beside it
# (scripts/setlist-released-blobs.txt): a file goes only when its path is one of the remove's
# own destinations and its blob is a row for that path; a list that cannot be read whole is
# not read at all, and the plan says so. Every case runs a COPY of the plugin tree whose list
# is the real one plus rows made here, because the bytes of an older release are not in this
# tree: a row made of an instance file's own blob stands for those bytes. Every instance is
# built by the real stamp, its record then taken out, and every run of the script clears
# CLAUDECODE and CLAUDE_PID.
# =============================================================================

rm_tree() { # rm_tree <dir>: a copy of the plugin tree the remove reads (its scripts, templates and edition)
  mkdir -p "$1" && cp -R "$ROOT/scripts" "$ROOT/templates" "$ROOT/.claude-plugin" "$1/" \
    && cp "$ROOT/setlist.md" "$ROOT/setlist-operations.md" "$ROOT/setlist-changelog.md" "$1/"
}
rm_list() { # rm_list <tree> <rows>: the real list with <rows> (TAB separated, one per line) appended
  { cat "$ROOT/scripts/setlist-released-blobs.txt"; printf '%s' "$2"; } > "$1/scripts/setlist-released-blobs.txt"
}
rm_norec() { # rm_norec <dir>: a stamped instance, committed, its record then taken out
  us_repo "$1" && us_stamp "$1" new && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm stamp \
    && rm -f -- "$1/.claude/stamp-record.json"
}
rm_plan() { # rm_plan <tree> <instance>: the dry run, outside any session
  env -u CLAUDECODE -u CLAUDE_PID bash "$1/scripts/unstamp.sh" --dry-run "$2" 2>&1 </dev/null
}
rm_yes() { # rm_yes <instance> [<stub dir>]: the remove run, outside any session -> RM_RC, RM_OUT
  RM_RC=0; RM_OUT="$(env -u CLAUDECODE -u CLAUDE_PID PATH="${2:+$2:}$PATH" bash "$ROOT/scripts/unstamp.sh" --yes "$1" 2>&1 </dev/null)" || RM_RC=$?
}
rm_there() { # rm_there <plan text> <setting> <main worktree>: run there the git command the plan prints for a setting
  local l c; l="$(grep "^  $2: " <<< "$1" | grep -o 'run there: git config .*')" || return 1
  read -r -a c <<< "${l#run there: git }"; git -C "$3" "${c[@]}"
}
rm_section() { # rm_section <plan text> <heading prefix>: the lines under the first heading that starts so
  awk -v h="$2" 'index($0, h) == 1 { on = 1; next } on && /^[^ ]/ { exit } on { sub(/^  /, ""); print }' <<< "$1"
}

# >>> SHARD-BEGIN remove-list-0260 tier=slow cost=37
if shard_region remove-list-0260; then

RL="$WORK/remove-list-0260"
mkdir -p "$RL"
if rm_norec "$RL/base"; then
  # The instance an older release left: AGENTS.md carries bytes this plugin does not ship, and the list
  # names them at that path. The same bytes at .env.example, and an edited setlist.md, are not a row.
  printf 'a line an older release carried\n' >> "$RL/base/AGENTS.md"
  RL_B="$(git hash-object --no-filters -- "$RL/base/AGENTS.md")"
  RL_ROW="AGENTS.md	$RL_B	copy	1.0.0"$'\n'
  cp "$RL/base/AGENTS.md" "$RL/base/.env.example"
  printf 'a line the user added\n' >> "$RL/base/setlist.md"
  rm_tree "$RL/t" && rm_list "$RL/t" "$RL_ROW"

  # a: the pair rule. The row takes AGENTS.md; the same bytes at another path and an edited file stay.
  RL_OUT="$(rm_plan "$RL/t" "$RL/base")"; RL_RC=$?
  RL_GONE="$(rm_section "$RL_OUT" 'Will remove, ')"; RL_LEFT="$(rm_section "$RL_OUT" 'Will leave, not the bytes of a Setlist release')"
  if [[ "$RL_RC" -eq 0 ]] && grep -qxF 'AGENTS.md (the bytes Setlist 1.0.0 delivered)' <<< "$RL_GONE" \
     && grep -qxF '.env.example' <<< "$RL_LEFT" && grep -qxF 'setlist.md' <<< "$RL_LEFT" && ! grep -q 'could not be read whole' <<< "$RL_OUT"; then
    ok "0260 list a: with no record, a file whose path and blob are a row of the list is removed and named with its release; the same bytes at another path and an edited file are left, named"
  else
    bad "0260 list a: with no record, a file whose path and blob are a row of the list is removed and named with its release; the same bytes at another path and an edited file are left, named" "rc=$RL_RC removed=[$(tr '\n' '|' <<< "$RL_GONE")] left=[$(tr '\n' '|' <<< "$RL_LEFT")]"
  fi

  # b: the list this tree ships is read: a file it alone can prove, the settings one, goes.
  RL_OUT="$(rm_plan "$ROOT" "$RL/base")"
  if grep -q '^\.claude/settings\.json (' <<< "$(rm_section "$RL_OUT" 'Will remove, ')" && ! grep -q 'ST-PLUGIN-TREE-INCOMPLETE' <<< "$RL_OUT"; then
    ok "0260 list b: the list this tree ships is read by the remove, which takes the settings file on its word"
  else
    bad "0260 list b: the list this tree ships is read by the remove, which takes the settings file on its word" "$(grep -E 'settings.json|INCOMPLETE' <<< "$RL_OUT" | tr '\n' ' ' | cut -c1-240)"
  fi

  # c: one carriage return at each row end (a converted checkout of the plugin) is dropped: the list is read.
  rm_tree "$RL/tc" && rm_list "$RL/tc" "$RL_ROW" && sed 's/$/\r/' "$RL/tc/scripts/setlist-released-blobs.txt" > "$RL/tc.list" \
    && cp "$RL/tc.list" "$RL/tc/scripts/setlist-released-blobs.txt"
  RL_OUT="$(rm_plan "$RL/tc" "$RL/base")"
  if grep -qxF 'AGENTS.md (the bytes Setlist 1.0.0 delivered)' <<< "$(rm_section "$RL_OUT" 'Will remove, ')" && ! grep -q 'could not be read whole' <<< "$RL_OUT"; then
    ok "0260 list c: a list with a carriage return at every row end is read, and its rows take what they name"
  else
    bad "0260 list c: a list with a carriage return at every row end is read, and its rows take what they name" "$(rm_section "$RL_OUT" 'Will remove, ' | tr '\n' '|' | cut -c1-240)"
  fi

  # d: a list that cannot be read whole is not read at all: nothing is taken by it, and the plan says so. Each refusal
  # the reader documents is one shape here (leg 1 of 2.21.0 found the kind, the release, the list of no rows and the
  # link unexercised), and a host that copies a link names that shape skipped.
  RL_D_BAD=""; RL_D_SKIP=""
  for RL_SHAPE in missing three crmid emptyblob blank kind release norows link; do
    rm_tree "$RL/td-$RL_SHAPE" && rm_list "$RL/td-$RL_SHAPE" "$RL_ROW"
    RL_L="$RL/td-$RL_SHAPE/scripts/setlist-released-blobs.txt"
    case "$RL_SHAPE" in
      missing) rm -f -- "$RL_L" ;;
      three) awk 'NR == 5 { sub(/\t[^\t]*$/, "") } 1' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      crmid) awk -F'\t' -v OFS='\t' 'NR == 5 { $2 = $2 "\r" } 1' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      emptyblob) awk -F'\t' -v OFS='\t' 'NR == 5 { $2 = "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391" } 1' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      blank) awk 'NR == 5 { print "" } 1' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      kind) awk -F'\t' -v OFS='\t' 'NR == 5 { $3 = "copied" } 1' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      release) awk -F'\t' -v OFS='\t' 'NR == 5 { $4 = "1.0" } 1' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      norows) grep '^#' "$RL/t/scripts/setlist-released-blobs.txt" > "$RL_L" ;;
      link) cp "$RL/t/scripts/setlist-released-blobs.txt" "$RL/td-link.list" && rm -f -- "$RL_L" && ln -s "$RL/td-link.list" "$RL_L"
        [[ -L "$RL_L" ]] || { RL_D_SKIP="$RL_D_SKIP link"; continue; } ;;
    esac
    RL_OUT="$(rm_plan "$RL/td-$RL_SHAPE" "$RL/base")"
    if ! grep -q '\[ST-PLUGIN-TREE-INCOMPLETE\] the list of released bytes' <<< "$RL_OUT" || ! grep -q '^Next: \|Next: reinstall' <<< "$RL_OUT" \
       || grep -q '^AGENTS.md' <<< "$(rm_section "$RL_OUT" 'Will remove, ')"; then RL_D_BAD="$RL_D_BAD $RL_SHAPE"; fi
  done
  if [[ -z "$RL_D_BAD" ]]; then
    ok "0260 list d: a missing list, a row of three fields, a carriage return inside a row, a row naming the empty blob, a blank line, a kind that is none of the three, a release that is not x.y.z, a list of no rows and a list that is a link each leave the whole list unread: nothing taken by it, the code and its Next line printed"
  else
    bad "0260 list d: a missing list, a row of three fields, a carriage return inside a row, a row naming the empty blob, a blank line, a kind that is none of the three, a release that is not x.y.z, a list of no rows and a list that is a link each leave the whole list unread: nothing taken by it, the code and its Next line printed" "shapes that read or took:$RL_D_BAD"
  fi
  [[ -z "$RL_D_SKIP" ]] || skip "0260 list d: SKIPPED BY NAME, the shape$RL_D_SKIP: this host copies a symlink, so it cannot build a list that is a link"

  # e: the apply takes what the plan names and nothing else.
  cp -R "$RL/base" "$RL/apply"
  RL_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$RL/t/scripts/unstamp.sh" --yes "$RL/apply" 2>&1 </dev/null)"; RL_RC=$?
  if [[ "$RL_RC" -eq 0 && ! -e "$RL/apply/AGENTS.md" && -f "$RL/apply/.env.example" && -f "$RL/apply/setlist.md" && -f "$RL/apply/CLAUDE.md" && -f "$RL/apply/.claude/sdd.json" ]]; then
    ok "0260 list e: the apply removes the listed file and leaves the same bytes at another path, the edited file and the files templated by the answers that no release delivered"
  else
    bad "0260 list e: the apply removes the listed file and leaves the same bytes at another path, the edited file and the files templated by the answers that no release delivered" "rc=$RL_RC: $(tail -3 <<< "$RL_OUT" | tr '\n' ' ' | cut -c1-240)"
  fi

  # f: a retired session hook with listed bytes goes, unless a settings file that stays still names it.
  cp -R "$RL/base" "$RL/f"
  printf '#!/usr/bin/env bash\n# an older session hook, its bytes a row of the list\nexit 0\n' > "$RL/f/.claude/hooks/close-gate.sh"
  RL_C="$(git hash-object --no-filters -- "$RL/f/.claude/hooks/close-gate.sh")"
  rm_tree "$RL/tf" && rm_list "$RL/tf" "$RL_ROW.claude/hooks/close-gate.sh	$RL_C	copy	1.0.0"$'\n'
  RL_OUT1="$(rm_plan "$RL/tf" "$RL/f")"
  printf '{"hooks":{"PreToolUse":[{"command":".claude/hooks/close-gate.sh"}]},"mine":true}\n' > "$RL/f/.claude/settings.json"
  RL_OUT2="$(rm_plan "$RL/tf" "$RL/f")"
  if grep -qxF '.claude/hooks/close-gate.sh (the bytes Setlist 1.0.0 delivered)' <<< "$(rm_section "$RL_OUT1" 'Will remove, ')" \
     && grep -qxF '.claude/hooks/close-gate.sh (still run by .claude/settings.json, which stays)' <<< "$(rm_section "$RL_OUT2" 'Will leave, still run by')"; then
    ok "0260 list f: a retired session hook whose bytes are a row is removed, and kept, named, while a settings file that stays still names it"
  else
    bad "0260 list f: a retired session hook whose bytes are a row is removed, and kept, named, while a settings file that stays still names it" "first=[$(rm_section "$RL_OUT1" 'Will remove, ' | grep close | tr '\n' '|')] second=[$(rm_section "$RL_OUT2" 'Will leave, still run by' | tr '\n' '|')]"
  fi

  # g: a link at a listed path, to a file holding the listed bytes inside the instance or outside it, is not
  # taken: the list reads a regular file only. A host that copies a link cannot build the shape.
  cp -R "$RL/base" "$RL/g"; mkdir -p "$RL/g-out"
  cp "$RL/base/AGENTS.md" "$RL/g/held.md" && cp "$RL/base/AGENTS.md" "$RL/g-out/held.md"
  rm -f -- "$RL/g/AGENTS.md" && ln -s held.md "$RL/g/AGENTS.md"
  rm -f -- "$RL/g/.env.example" && ln -s "$RL/g-out/held.md" "$RL/g/.env.example"
  if [[ ! -L "$RL/g/AGENTS.md" ]]; then
    skip "0260 list g: SKIPPED BY NAME, this host copies a symlink, so it cannot build a link at a listed path"
  else
    rm_list "$RL/t" "$RL_ROW.env.example	$RL_B	copy	1.0.0"$'\n'
    env -u CLAUDECODE -u CLAUDE_PID bash "$RL/t/scripts/unstamp.sh" --yes "$RL/g" >/dev/null 2>&1 </dev/null
    if [[ -L "$RL/g/AGENTS.md" && -L "$RL/g/.env.example" && -f "$RL/g/held.md" && -f "$RL/g-out/held.md" ]]; then
      ok "0260 list g: a link at a listed path is not taken, whether it points inside the instance or outside it, and neither target moves"
    else
      bad "0260 list g: a link at a listed path is not taken, whether it points inside the instance or outside it, and neither target moves" "$(ls -la "$RL/g" | tr '\n' ' ' | cut -c1-240)"
    fi
  fi
else bad "0260 list: fixture" "the stamp did not run: $(tail -2 "$RL/base.stamp.log" 2>/dev/null | tr '\n' ' ')"; fi

fi; shard_region_end
# <<< SHARD-END remove-list-0260

# THE CONVERTED CHECKOUT. A clone with core.autocrlf true writes CRLF, so the bytes on disk are no
# listed blob; the second reading takes the blob the clean filter of the repository gives, only where
# the index holds that very blob at that path.
# >>> SHARD-BEGIN remove-crlf-0260 smoke=crlf tier=push cost=10
if shard_region remove-crlf-0260; then

RC="$WORK/remove-crlf-0260"
mkdir -p "$RC"
if rm_norec "$RC/base" && printf 'a line an older release carried\n' >> "$RC/base/AGENTS.md" \
   && git -C "$RC/base" add -A && git -C "$RC/base" -c core.hooksPath=/dev/null commit -qm older \
   && git clone -q -c core.autocrlf=true "$RC/base" "$RC/c"; then
  RC_B="$(git -C "$RC/base" rev-parse HEAD:AGENTS.md)"
  rm_tree "$RC/t" && rm_list "$RC/t" "AGENTS.md	$RC_B	copy	1.0.0"$'\n'
  RC_CR="$(od -c "$RC/c/AGENTS.md" | grep -c '\\r')"
  RC_OUT="$(rm_plan "$RC/t" "$RC/c")"
  cp -R "$RC/c" "$RC/e"; printf 'a line the user added\r\n' >> "$RC/e/AGENTS.md"
  RC_OUT2="$(rm_plan "$RC/t" "$RC/e")"
  if [[ "$RC_CR" -gt 0 ]] && grep -qxF 'AGENTS.md (the bytes Setlist 1.0.0 delivered, read through the filters of this clone)' <<< "$(rm_section "$RC_OUT" 'Will remove, ')" \
     && ! grep -q '^AGENTS.md' <<< "$(rm_section "$RC_OUT2" 'Will remove, ')"; then
    ok "0260 crlf: in a clone with core.autocrlf true a listed file is read through the clone line-end conversion and removed, and an edited one is left"
  else
    bad "0260 crlf: in a clone with core.autocrlf true a listed file is read through the clone line-end conversion and removed, and an edited one is left" "cr=$RC_CR first=[$(rm_section "$RC_OUT" 'Will remove, ' | tr '\n' '|' | cut -c1-160)] edited=[$(rm_section "$RC_OUT2" 'Will remove, ' | grep AGENTS | tr '\n' '|')]"
  fi
else bad "0260 crlf: fixture" "the stamp or the clone did not run: $(tail -2 "$RC/base.stamp.log" 2>/dev/null | tr '\n' ' ')"; fi

fi; shard_region_end
# <<< SHARD-END remove-crlf-0260

# =============================================================================
# THE RECORD MOVES WITH THE REFRESH AND THE GROW. A file the refresh writes over bytes the record names
# unchanged gets its new blob in the record, and a file a grow delivers where none stood gets an entry,
# so the remove after an upgrade or a grow takes them; a file the user wrote or changed keeps its old
# reading and is left, named.
# =============================================================================
rm_retro() { # rm_retro <dir> <extra answers>: a retrofit of a repository with a test file, committed
  us_repo "$1" && mkdir -p "$1/tests" "$1/src" && printf 't\n' > "$1/tests/t" && printf 'a\n' > "$1/src/a" && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm t \
    && { us_answers "$1.answers" retrofit; printf 'trunk=main\n%b' "$2" >> "$1.answers"; bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1; } \
    && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm stamp
}
rm_refresh() { # rm_refresh <dir> [--grow]: the refresh applied, committed
  env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/refresh-instance.sh" --apply ${2:+"$2"} "$1" > "$1.refresh.log" 2>&1 </dev/null
  git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm refresh
}

# >>> SHARD-BEGIN remove-record-0260 tier=slow cost=32
if shard_region remove-record-0260; then

RR="$WORK/remove-record-0260"
mkdir -p "$RR"
# a: a full retrofit refreshed: the configuration the refresh rewrote is taken, not named as changed.
if rm_retro "$RR/a" '' && rm_refresh "$RR/a"; then
  RR_OUT="$(rm_plan "$ROOT" "$RR/a")"
  if ! grep -q '^Will leave, changed since the stamp:' <<< "$RR_OUT" && grep -qxF '.claude/sdd.json' <<< "$(rm_section "$RR_OUT" 'Will remove, ')"; then
    ok "0260 record a: after a refresh, the configuration it rewrote is named in the record and the remove takes it"
  else
    bad "0260 record a: after a refresh, the configuration it rewrote is named in the record and the remove takes it" "$(rm_section "$RR_OUT" 'Will leave, changed' | tr '\n' '|') :: $(grep 'stamp-record' "$RR/a.refresh.log" | cut -c1-160)"
  fi
else bad "0260 record a: fixture" "the retrofit or the refresh did not run: $(tail -2 "$RR/a.refresh.log" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; fi
# b: a solo retrofit grown to the full set: the ownership file the grow delivered is taken, and its directory.
if rm_retro "$RR/b" 'profile=solo\n' && rm_refresh "$RR/b" --grow && [[ -f "$RR/b/.github/CODEOWNERS" ]]; then
  cp -R "$RR/b" "$RR/b2"
  RR_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RR/b2" 2>&1 </dev/null)"; RR_RC=$?
  if [[ "$RR_RC" -eq 0 && ! -e "$RR/b2/.github" && ! -e "$RR/b2/.claude/sdd.json" ]] && ! grep -q 'not written by the stamp' <<< "$RR_OUT"; then
    ok "0260 record b: after a grow from solo, the ownership file and the configuration are removed with their directory, none named as not written by the stamp"
  else
    bad "0260 record b: after a grow from solo, the ownership file and the configuration are removed with their directory, none named as not written by the stamp" "rc=$RR_RC: $(sed -n '/^Left, /,/^The two/p' <<< "$RR_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
else bad "0260 record b: fixture" "the retrofit or the grow did not run: $(tail -2 "$RR/b.refresh.log" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; fi
# c: the population the rule opens. The ownership file the user wrote before the grow, and a session hook the
# user edited before a refresh, are each left by the remove, named, with the backup the refresh kept.
if rm_retro "$RR/c" 'profile=solo\n' && mkdir -p "$RR/c/.github" && printf '* @the-team\n' > "$RR/c/.github/CODEOWNERS" \
   && printf '# a line the user added\n' >> "$RR/c/.claude/hooks/scope-hook.sh" && git -C "$RR/c" add -A && git -C "$RR/c" -c core.hooksPath=/dev/null commit -qm own \
   && rm_refresh "$RR/c" --grow; then
  RR_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RR/c" 2>&1 </dev/null)"; RR_RC=$?
  if [[ "$RR_RC" -eq 0 && "$(cat "$RR/c/.github/CODEOWNERS" 2>/dev/null)" == '* @the-team' ]] && grep -q '# a line the user added' "$RR/c/.claude/hooks/scope-hook.sh"* 2>/dev/null \
     && grep -qxF '.github/CODEOWNERS' <<< "$(rm_section "$(sed -n '/^unstamp.sh: the result/,$p' <<< "$RR_OUT")" 'Left, not written by the stamp:')"; then
    ok "0260 record c: the ownership file the user wrote before a grow, and the bytes of a hook the user edited before it, are left by the remove, named"
  else
    bad "0260 record c: the ownership file the user wrote before a grow, and the bytes of a hook the user edited before it, are left by the remove, named" "rc=$RR_RC: $(sed -n '/^unstamp.sh: the result/,/^The two/p' <<< "$RR_OUT" | tr '\n' '|' | cut -c1-260)"
  fi
else bad "0260 record c: fixture" "the retrofit or the grow did not run: $(tail -2 "$RR/c.refresh.log" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-record-0260

# =============================================================================
# THE DIRECTORIES, on the remove's side. A directory goes only when it is a parent of a file this run removed,
# or one the record says the stamp made, and nothing is left in it once the configuration and the record are
# gone; never the instance top, specs/ or the git directory; one that cannot be read is kept, and the plan says so.
# =============================================================================
# >>> SHARD-BEGIN remove-dirs-0260 tier=push cost=22
if shard_region remove-dirs-0260; then

RD="$WORK/remove-dirs-0260"
mkdir -p "$RD"
# a: the forge check alone, added and removed: .claude/, .githooks/ and .github/ all go, none held as work.
if us_repo "$RD/a" && printf '# readme\n' > "$RD/a/README.md" && git -C "$RD/a" add -A && git -C "$RD/a" -c core.hooksPath=/dev/null commit -qm r \
   && { us_answers "$RD/a.answers" retrofit; printf 'trunk=main\nprofile=forge\n' >> "$RD/a.answers"; bash "$ROOT/scripts/stamp.sh" "$RD/a.answers" "$RD/a" > "$RD/a.stamp.log" 2>&1; }; then
  RD_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RD/a" 2>&1 </dev/null)"; RD_RC=$?
  if [[ "$RD_RC" -eq 0 && ! -e "$RD/a/.claude" && ! -e "$RD/a/.githooks" && ! -e "$RD/a/.github" && -d "$RD/a/.git" && -f "$RD/a/README.md" ]] \
     && grep -qx '\.claude' <<< "$(rm_section "$RD_OUT" 'Removed, directories now empty:')"; then
    ok "0260 dirs a: the forge check alone removed leaves no empty directory it made, the configuration and the record counted as going"
  else
    bad "0260 dirs a: the forge check alone removed leaves no empty directory it made, the configuration and the record counted as going" "rc=$RD_RC: $(ls -A "$RD/a" | tr '\n' ' ') :: $(sed -n '/the result/,$p' <<< "$RD_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
else bad "0260 dirs a: fixture" "$(tail -1 "$RD/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# b: no record (a retrofit of 2.15.0's shape, the record taken out): the parents of removed files go when empty;
# an empty directory of the user beside them, specs/, the git directory and the top stay.
if rm_retro "$RD/b" '' && git -C "$RD/b" rm -q .claude/stamp-record.json && git -C "$RD/b" -c core.hooksPath=/dev/null commit -qm norec \
   && mkdir -p "$RD/b/.claude/mine" "$RD/b/specs/empty"; then
  RD_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RD/b" 2>&1 </dev/null)"; RD_RC=$?
  if [[ "$RD_RC" -eq 0 && ! -e "$RD/b/.githooks" && ! -e "$RD/b/.claude/hooks" && -d "$RD/b/.claude/mine" && -d "$RD/b/specs/empty" && -d "$RD/b/.git" && -d "$RD/b" ]] \
     && ! grep -q '^\(specs\|\.git\|\.\)$' <<< "$(rm_section "$RD_OUT" 'Removed, directories now empty:')"; then
    ok "0260 dirs b: with no record, the directories above removed files go when empty; the user's empty directory, specs/, the git directory and the top stay"
  else
    bad "0260 dirs b: with no record, the directories above removed files go when empty; the user's empty directory, specs/, the git directory and the top stay" "rc=$RD_RC: $(ls -A "$RD/b" "$RD/b/.claude" 2>&1 | tr '\n' ' ' | cut -c1-200)"
  fi
else bad "0260 dirs b: fixture" "$(tail -1 "$RD/b.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# c: a directory that can be entered but not listed is kept, and the plan names it (one that cannot be entered
# refuses the run, ST-PATH-UNSAFE). Skipped by name where the user reads every mode.
if rm_retro "$RD/c" ''; then
  chmod 333 "$RD/c/steering" 2>/dev/null
  if [[ -r "$RD/c/steering" ]]; then
    chmod 755 "$RD/c/steering"
    skip "0260 dirs c: a directory that cannot be read is kept and named (this user reads a mode-333 directory)"
  else
    RD_OUT="$(rm_plan "$ROOT" "$RD/c")"
    chmod 755 "$RD/c/steering"
    if grep -qx 'steering/' <<< "$(rm_section "$RD_OUT" 'Will leave, could not be read:')" && ! grep -qx 'steering' <<< "$(rm_section "$RD_OUT" 'Will remove, directories now empty:')"; then
      ok "0260 dirs c: a directory that cannot be read is kept and named"
    else
      bad "0260 dirs c: a directory that cannot be read is kept and named" "$(sed -n '/^Will /,/^The two/p' <<< "$RD_OUT" | tr '\n' '|' | cut -c1-300)"
    fi
  fi
else bad "0260 dirs c: fixture" "$(tail -1 "$RD/c.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# d: a record that names the top, specs/ and the git directory among its directories removes none of them.
if rm_retro "$RD/d" '' && jq '.dirs += [".", "specs", ".git", "/"]' "$RD/d/.claude/stamp-record.json" > "$RD/d.rec" && mv "$RD/d.rec" "$RD/d/.claude/stamp-record.json"; then
  rm -f "$RD/d/specs/STATUS.md" "$RD/d/specs/TEMPLATE.md"
  RD_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RD/d" 2>&1 </dev/null)"; RD_RC=$?
  if [[ -d "$RD/d/specs" && -d "$RD/d/.git" && -d "$RD/d" ]]; then
    ok "0260 dirs d: a record naming the top, specs/ and the git directory removes none of them (rc=$RD_RC)"
  else
    bad "0260 dirs d: a record naming the top, specs/ and the git directory removes none of them" "rc=$RD_RC: $(ls -A "$RD/d" 2>&1 | tr '\n' ' ')"
  fi
else bad "0260 dirs d: fixture" "$(tail -1 "$RD/d.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# e: a record directory whose name carries a newline is read as one name and refused as one, never split into two
# names that each pass the control test (here the second half is the git directory).
if rm_retro "$RD/e" '' && jq '.dirs += [".claude/hooks\n.git"]' "$RD/e/.claude/stamp-record.json" > "$RD/e.rec" && mv "$RD/e.rec" "$RD/e/.claude/stamp-record.json"; then
  RD_H="$(git -C "$RD/e" rev-parse HEAD)"; rm_yes "$RD/e"
  if [[ "$RM_RC" -eq 1 && "$(git -C "$RD/e" rev-parse HEAD 2>&1)" == "$RD_H" && -z "$(git -C "$RD/e" status --porcelain 2>&1 | grep -v ' .claude/stamp-record.json$')" ]]; then
    ok "0260 dirs e: a record directory carrying a newline is refused as one name, and nothing of the instance or of the git directory its second half names moves"
  else
    bad "0260 dirs e: a record directory carrying a newline is refused as one name, and nothing of the instance or of the git directory its second half names moves" "rc=$RM_RC: $(tail -2 <<< "$RM_OUT" | tr '\n' '|' | cut -c1-300)"
  fi
else bad "0260 dirs e: fixture" "$(tail -1 "$RD/e.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-dirs-0260

# =============================================================================
# THE FORGE REMOVE'S LISTS. specs/ is named only where it stands, and a path outside the forge set that the add
# never wrote is not listed as one the remove leaves.
# =============================================================================
# >>> SHARD-BEGIN remove-forge-lists-0260 tier=push cost=2
if shard_region remove-forge-lists-0260; then

RF="$WORK/remove-forge-lists-0260"
mkdir -p "$RF"
if us_repo "$RF/a" && printf '# readme\n' > "$RF/a/README.md" && git -C "$RF/a" add -A && git -C "$RF/a" -c core.hooksPath=/dev/null commit -qm r \
   && { us_answers "$RF/a.answers" retrofit; printf 'trunk=main\nprofile=forge\n' >> "$RF/a.answers"; bash "$ROOT/scripts/stamp.sh" "$RF/a.answers" "$RF/a" > "$RF/a.stamp.log" 2>&1; }; then
  RF_OUT="$(rm_plan "$ROOT" "$RF/a")"
  # a: no specs/ here, so none is named.
  if [[ ! -e "$RF/a/specs" ]] && ! grep -q 'specs/' <<< "$(sed -n '/^Will leave/,/^The two/p' <<< "$RF_OUT")"; then
    ok "0260 forge lists a: a forge add with no specs/ names no specs/ among what stays"
  else
    bad "0260 forge lists a: a forge add with no specs/ names no specs/ among what stays" "$(sed -n '/^Will leave/,/^The two/p' <<< "$RF_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
  # b: the repository's own README is not a path the add wrote, and is not listed.
  if ! grep -q 'README.md' <<< "$RF_OUT"; then
    ok "0260 forge lists b: the repository's own README is not listed by the remove of a forge add"
  else
    bad "0260 forge lists b: the repository's own README is not listed by the remove of a forge add" "$(grep -B2 'README.md' <<< "$RF_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
  # c: the guard: a specs/ the user made is named, alone under its own heading.
  mkdir -p "$RF/a/specs" && printf 'x\n' > "$RF/a/specs/mine.md"
  RF_OUT="$(rm_plan "$ROOT" "$RF/a")"
  if [[ "$(rm_section "$RF_OUT" 'Will leave, specs/ (always kept):')" == 'specs/' ]]; then
    ok "0260 forge lists c: a specs/ that stands is named, under a heading that names only it"
  else
    bad "0260 forge lists c: a specs/ that stands is named, under a heading that names only it" "$(sed -n '/^Will leave/,/^The two/p' <<< "$RF_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
else bad "0260 forge lists: fixture" "$(tail -1 "$RF/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-forge-lists-0260

# =============================================================================
# THE KEPT HOOKS. A file under .githooks/ or .claude/hooks/ that stays keeps what it runs, read from the tree,
# not from a fixed list; a link or a file that cannot be read keeps all of it. Where a Setlist git hook stays and
# core.hooksPath stays at .githooks, the settings line says what that does and what to run.
# =============================================================================
# >>> SHARD-BEGIN remove-kept-hooks-0260 tier=slow cost=29
if shard_region remove-kept-hooks-0260; then

RK="$WORK/remove-kept-hooks-0260"
mkdir -p "$RK"
rk_forge() { # rk_forge <dir>: a forge add with the repository's own pre-push running a Setlist pre-push copy
  us_repo "$1" && printf '# readme\n' > "$1/README.md" && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm r \
    && { us_answers "$1.answers" retrofit; printf 'trunk=main\nprofile=forge\n' >> "$1.answers"; bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1; } \
    && mkdir -p "$1/.githooks" && cp "$ROOT/templates/git-hooks/pre-push" "$1/.githooks/setlist-pre-push" \
    && printf '#!/bin/sh\n"$(dirname "$0")/setlist-pre-push" "$@"\n' > "$1/.githooks/pre-push" && chmod +x "$1/.githooks/pre-push" "$1/.githooks/setlist-pre-push" \
    && git -C "$1" config core.hooksPath .githooks
}
# a: the copy under another name keeps the library it sources and the configuration it reads.
if rk_forge "$RK/a"; then
  RK_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RK/a" 2>&1 </dev/null)"; RK_RC=$?
  if [[ "$RK_RC" -eq 0 && -f "$RK/a/.githooks/setlist-hook-lib.sh" && -f "$RK/a/.claude/sdd.json" ]] \
     && grep -q 'setlist-hook-lib.sh (still run by .githooks/setlist-pre-push, which stays)' <<< "$RK_OUT"; then
    ok "0260 kept hooks a: a Setlist pre-push copied under another name keeps the library and the configuration, named"
  else
    bad "0260 kept hooks a: a Setlist pre-push copied under another name keeps the library and the configuration, named" "rc=$RK_RC: $(sed -n '/the result/,/^The two/p' <<< "$RK_OUT" | tr '\n' '|' | cut -c1-260)"
  fi
else bad "0260 kept hooks a: fixture" "$(tail -1 "$RK/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# b: a link under .claude/hooks that stays keeps every partner.
if rk_forge "$RK/b" && rm -f "$RK/b/.githooks/setlist-pre-push" "$RK/b/.githooks/pre-push" && git -C "$RK/b" config --unset core.hooksPath \
   && ln -s "$RK/elsewhere" "$RK/b/.claude/hooks/mine.sh" 2>/dev/null && [[ -L "$RK/b/.claude/hooks/mine.sh" ]]; then
  RK_OUT="$(rm_plan "$ROOT" "$RK/b")"
  if grep -qx '.githooks/setlist-hook-lib.sh (still run by .claude/hooks/mine.sh, which stays)' <<< "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')" \
     && grep -qx '.claude/sdd.json (still run by .claude/hooks/mine.sh, which stays)' <<< "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')"; then
    ok "0260 kept hooks b: a link under .claude/hooks that stays keeps the library and the configuration"
  else
    bad "0260 kept hooks b: a link under .claude/hooks that stays keeps the library and the configuration" "$(sed -n '/^Will /,/^The two/p' <<< "$RK_OUT" | tr '\n' '|' | cut -c1-260)"
  fi
elif [[ ! -L "$RK/b/.claude/hooks/mine.sh" ]]; then skip "0260 kept hooks b: a link under .claude/hooks keeps every partner (this host makes no symbolic link)"
else bad "0260 kept hooks b: fixture" "$(tail -1 "$RK/b.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# c: a file under .githooks that cannot be read keeps every partner. Skipped by name where the user reads every mode.
if rk_forge "$RK/c" && rm -f "$RK/c/.githooks/setlist-pre-push" "$RK/c/.githooks/pre-push" && git -C "$RK/c" config --unset core.hooksPath \
   && printf 'x\n' > "$RK/c/.githooks/post-checkout-mine" && chmod 000 "$RK/c/.githooks/post-checkout-mine"; then
  if [[ -r "$RK/c/.githooks/post-checkout-mine" ]]; then
    chmod 644 "$RK/c/.githooks/post-checkout-mine"
    skip "0260 kept hooks c: a file that cannot be read keeps every partner (this user reads a mode-000 file)"
  else
    RK_OUT="$(rm_plan "$ROOT" "$RK/c")"
    chmod 644 "$RK/c/.githooks/post-checkout-mine"
    if grep -qx '.githooks/setlist-hook-lib.sh (still run by .githooks/post-checkout-mine, which stays)' <<< "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')"; then
      ok "0260 kept hooks c: a file under .githooks that cannot be read keeps the library"
    else
      bad "0260 kept hooks c: a file under .githooks that cannot be read keeps the library" "$(sed -n '/^Will /,/^The two/p' <<< "$RK_OUT" | tr '\n' '|' | cut -c1-260)"
    fi
  fi
else bad "0260 kept hooks c: fixture" "$(tail -1 "$RK/c.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# d: a full retrofit in a clone with no record of the settings, its pre-push edited: the remove leaves the hook and
# the hooks path that runs it (C1 Q5).
if rm_retro "$RK/d" '' && git -C "$RK/d" config --local --remove-section setlist-stamp 2>/dev/null; [[ -f "$RK/d/.githooks/pre-push" ]] \
   && printf '# a line the team added\n' >> "$RK/d/.githooks/pre-push"; then
  rm_yes "$RK/d"
  if [[ "$RM_RC" -eq 0 && -f "$RK/d/.githooks/pre-push" && "$(git -C "$RK/d" config --local --get core.hooksPath)" == .githooks ]]; then
    ok "0260 kept hooks d: a Setlist pre-push the team edited stays, with the hooks path that runs it"
  else
    bad "0260 kept hooks d: a Setlist pre-push the team edited stays, with the hooks path that runs it" "rc=$RM_RC, hooks path [$(git -C "$RK/d" config --local --get core.hooksPath)]: $(ls "$RK/d/.githooks" 2>&1 | tr '\n' ' ')"
  fi
else bad "0260 kept hooks d: fixture" "$(tail -1 "$RK/d.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# e: a session hook of the table that the user edited is read by the fixed couplings alone: it names the library
# and the audit in comments and runs neither, so both still go, and only the configuration it reads stays.
if rm_retro "$RK/e" '' && printf '\n# my edit\n' >> "$RK/e/.claude/hooks/scope-hook.sh"; then
  RK_OUT="$(rm_plan "$ROOT" "$RK/e")"
  RK_RUN="$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')"
  if [[ "$RK_RUN" == '.claude/sdd.json (still run by .claude/hooks/scope-hook.sh, which stays)' ]] \
     && grep -qx '.githooks/setlist-hook-lib.sh' <<< "$(rm_section "$RK_OUT" 'Will remove, ')"; then
    ok "0260 kept hooks e: an edited session hook keeps the configuration it reads, not the library and the audit its comments name"
  else
    bad "0260 kept hooks e: an edited session hook keeps the configuration it reads, not the library and the audit its comments name" "$(printf '%s' "$RK_RUN" | tr '\n' '|' | cut -c1-260)"
  fi
else bad "0260 kept hooks e: fixture" "$(tail -1 "$RK/e.stamp.log" 2>/dev/null | cut -c1-200)"; fi

# f: a pass-through the user edited keeps the library its exit trap sources.
if rm_retro "$RK/f" '' && cp "$ROOT/templates/git-hooks/setlist-chain-passthrough" "$RK/f/.githooks/commit-msg" \
   && printf '# a line the team added\n' >> "$RK/f/.githooks/commit-msg"; then
  RK_OUT="$(rm_plan "$ROOT" "$RK/f")"
  if grep -qx '.githooks/setlist-hook-lib.sh (still run by .githooks/commit-msg, which stays)' <<< "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')"; then
    ok "0260 kept hooks f: an edited pass-through keeps the library its exit trap sources"
  else
    bad "0260 kept hooks f: an edited pass-through keeps the library its exit trap sources" "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:' | tr '\n' '|' | cut -c1-240)"
  fi
else bad "0260 kept hooks f: fixture" "$(tail -1 "$RK/f.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# g: a retired close-gate the user edited, beside a record naming the configuration, keeps the configuration it reads.
if rm_retro "$RK/g" '' && cp "$ROOT/templates/hooks/scope-hook.sh" "$RK/g/.claude/hooks/close-gate.sh" 2>/dev/null \
   && printf '# reads .claude/sdd.json\n' >> "$RK/g/.claude/hooks/close-gate.sh"; then
  RK_OUT="$(rm_plan "$ROOT" "$RK/g")"
  if grep -qx '.claude/sdd.json (still run by .claude/hooks/close-gate.sh, which stays)' <<< "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')"; then
    ok "0260 kept hooks g: a close-gate that stays keeps the configuration it reads"
  else
    bad "0260 kept hooks g: a close-gate that stays keeps the configuration it reads" "$(sed -n '/^Will /,/^The two/p' <<< "$RK_OUT" | tr '\n' '|' | cut -c1-260)"
  fi
else bad "0260 kept hooks g: fixture" "$(tail -1 "$RK/g.stamp.log" 2>/dev/null | cut -c1-200)"; fi
# h: a file under .githooks whose name ends in a newline keeps every partner, whatever the table holds.
if rm_retro "$RK/h" '' && printf '. "$(dirname "$0")/setlist-hook-lib.sh"\n' > "$RK/h/.githooks/myhook
" 2>/dev/null && [[ -f "$RK/h/.githooks/myhook
" ]]; then
  RK_OUT="$(rm_plan "$ROOT" "$RK/h")"
  if grep -q '^\.githooks/setlist-hook-lib\.sh (still run by \.githooks/(a file whose name carries a control character), which stays)$' <<< "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:')"; then
    ok "0260 kept hooks h: a name ending in a newline keeps the library"
  else
    bad "0260 kept hooks h: a name ending in a newline keeps the library" "$(rm_section "$RK_OUT" 'Will leave, still run by a file that stays:' | tr '\n' '|' | cut -c1-240)"
  fi
elif [[ "${OSTYPE:-}" == msys* || "${OSTYPE:-}" == cygwin* ]]; then skip "0260 kept hooks h: a name ending in a newline (this platform refuses such a name)"
else bad "0260 kept hooks h: fixture" "the file could not be made"; fi

fi; shard_region_end
# <<< SHARD-END remove-kept-hooks-0260

# =============================================================================
# THE LINKED WORKTREE. The settings are the main clone's: nothing is written from a linked worktree, and each
# line names what to run in the main worktree once the removal merges there.
# =============================================================================
# >>> SHARD-BEGIN remove-linked-0260 tier=push cost=9
if shard_region remove-linked-0260; then

RW="$WORK/remove-linked-0260"
mkdir -p "$RW"
if rm_retro "$RW/m" '' && git -C "$RW/m" worktree add -q -b side "$RW/w" >/dev/null 2>&1; then
  RW_OUT="$(rm_plan "$ROOT" "$RW/w")"; rm_yes "$RW/w"
  if [[ "$RM_RC" -eq 0 && "$(git -C "$RW/m" config --local --get core.hooksPath)" == .githooks && "$(git -C "$RW/m" config --local --get merge.ff)" == false ]]; then
    ok "0260 linked: the apply in a linked worktree writes neither setting"
  else
    bad "0260 linked: the apply in a linked worktree writes neither setting" "rc=$RM_RC: $(git -C "$RW/m" config --local --get-regexp 'core.hookspath|merge.ff' | tr '\n' ' ')"
  fi
  # what the plan prints for the main worktree, run there once the removal has landed
  git -C "$RW/w" add -A; git -C "$RW/w" -c core.hooksPath=/dev/null commit -qm removed; git -C "$RW/m" -c core.hooksPath=/dev/null merge -q --no-ff side -m removed >/dev/null 2>&1
  rm_there "$RW_OUT" core.hooksPath "$RW/m"; rm_there "$RW_OUT" merge.ff "$RW/m"
  if [[ ! -e "$RW/m/.githooks/pre-commit" && -z "$(git -C "$RW/m" config --local --get-regexp '^(core\.hookspath|merge\.ff)$')" ]]; then
    ok "0260 linked: the two commands a linked worktree plans, run in the main one after the merge, unset both settings"
  else
    bad "0260 linked: the two commands a linked worktree plans, run in the main one after the merge, unset both settings" "left: $(git -C "$RW/m" config --local --get-regexp 'core.hookspath|merge.ff' | tr '\n' ' ') plan: $(grep 'run there' <<< "$RW_OUT" | tr '\n' '|' | cut -c1-300)"
  fi
else bad "0260 linked: fixture" "the retrofit or the worktree add did not run"; fi

fi; shard_region_end
# <<< SHARD-END remove-linked-0260

# =============================================================================
# A SECOND REMOVE. The first keeps the configuration while a kept file reads it and takes the record; the second, with
# no record, leaves the same files and settings, whatever version the configuration names.
# =============================================================================
# >>> SHARD-BEGIN remove-second-0260 tier=push cost=22
if shard_region remove-second-0260; then

R2="$WORK/remove-second-0260"
mkdir -p "$R2"
if rm_retro "$R2/a" '' && printf '# a line the team added\n' >> "$R2/a/.githooks/pre-commit" \
   && env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$R2/a" > "$R2/a.first" 2>&1 </dev/null && [[ -f "$R2/a/.claude/sdd.json" ]]; then
  r2_files() { ( cd "$1" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | tr '\n' ' ' ); git -C "$1" config --local --get-regexp '^(core\.hookspath|merge\.ff)$'; }
  R2_K="$(cat "$R2/a/.githooks/pre-commit")"; R2_S="$(git -C "$R2/a" config --local --get-regexp '^(core\.hookspath|merge\.ff)$')"; cp -R "$R2/a" "$R2/a2"
  rm_yes "$R2/a"
  if [[ "$RM_RC" -eq 0 && "$(cat "$R2/a/.githooks/pre-commit" 2>&1)" == "$R2_K" && "$(git -C "$R2/a" config --local --get-regexp '^(core\.hookspath|merge\.ff)$')" == "$R2_S" ]]; then
    ok "0260 second remove: run again over what the first left, the remove ends at 0 with the edited hook and the settings as they were"
  else
    bad "0260 second remove: run again over what the first left, the remove ends at 0 with the edited hook and the settings as they were" "rc=$RM_RC settings before [$R2_S] $(r2_files "$R2/a" | tr '\n' ' ' | cut -c1-300)"
  fi
  # a version that is not a release stops nothing and changes nothing of it
  jq '.plugin.version = "next"' "$R2/a2/.claude/sdd.json" > "$R2/a.sdd" && cp "$R2/a.sdd" "$R2/a2/.claude/sdd.json"; rm_yes "$R2/a2"
  if [[ "$RM_RC" -eq 0 && "$(r2_files "$R2/a2")" == "$(r2_files "$R2/a")" ]]; then
    ok "0260 second remove: a version that is not a release leaves what a release's leaves"
  else
    bad "0260 second remove: a version that is not a release leaves what a release's leaves" "rc=$RM_RC [$(r2_files "$R2/a2" | tr '\n' ' ' | cut -c1-200)] against [$(r2_files "$R2/a" | tr '\n' ' ' | cut -c1-200)]"
  fi
else bad "0260 second remove: fixture" "$(tail -3 "$R2/a.first" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; fi
# The songbook's shape: an instance stamped before the record (its version read as 2.15.0, no record), refreshed by
# this plugin, which records its own version and writes no record. The remove takes what the refresh delivered.
if rm_retro "$R2/b" '' && rm -f "$R2/b/.claude/stamp-record.json" && jq '.plugin.version = "2.15.0"' "$R2/b/.claude/sdd.json" > "$R2/b.sdd" \
   && cp "$R2/b.sdd" "$R2/b/.claude/sdd.json" && git -C "$R2/b" add -A && git -C "$R2/b" -c core.hooksPath=/dev/null commit -qm old \
   && { env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/refresh-instance.sh" --apply "$R2/b" > "$R2/b.refresh" 2>&1 </dev/null; [[ ! -e "$R2/b/.claude/stamp-record.json" ]]; }; then
  rm_yes "$R2/b"
  if [[ "$RM_RC" -eq 0 && ! -e "$R2/b/.githooks/pre-push" && ! -e "$R2/b/.claude/hooks/trunk-audit.sh" ]]; then
    ok "0260 second remove: an instance stamped before the record and refreshed since is removed, its hooks and its audit gone"
  else
    bad "0260 second remove: an instance stamped before the record and refreshed since is removed, its hooks and its audit gone" "rc=$RM_RC: $(ls "$R2/b/.githooks" "$R2/b/.claude/hooks" 2>&1 | tr '\n' ' ' | cut -c1-200)"
  fi
else bad "0260 second remove: the refreshed fixture" "$(tail -2 "$R2/b.refresh" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; fi

# The no-record line claims no more than the plan does: the settings file, templated by one answer, goes where its
# bytes are a release's, so the line says every OTHER file is left.
if rm_norec "$R2/c"; then
  R2_OUT="$(rm_plan "$ROOT" "$R2/c")"
  if grep -q '^\.claude/settings\.json (the bytes Setlist [0-9.]* delivered)$' <<< "$(rm_section "$R2_OUT" 'Will remove, ')" \
     && grep -q 'delivered at that path, and every other file it reads is left, named\.$' <<< "$R2_OUT" && ! grep -q 'every file templated by your answers is left' <<< "$R2_OUT"; then
    ok "0260 second remove: with no record, the line claims every other file is left, not every templated one, since the settings file goes"
  else
    bad "0260 second remove: with no record, the line claims every other file is left, not every templated one, since the settings file goes" "$(grep -n 'settings.json\|is left' <<< "$R2_OUT" | tr '\n' '|' | cut -c1-260)"
  fi
else bad "0260 second remove: the no-record fixture" "the stamp did not run"; fi

fi; shard_region_end
# <<< SHARD-END remove-second-0260

# =============================================================================
# THE IN-SESSION REASON. The apply still refuses inside a session in the instance, and the reason names the hooks
# only where the plan removes one or the settings that call them: the forge check alone carries neither.
# =============================================================================
# >>> SHARD-BEGIN remove-in-session-0260 tier=fast cost=2
if shard_region remove-in-session-0260; then

RS="$WORK/remove-in-session-0260"
mkdir -p "$RS"
if us_repo "$RS/a" && printf '# readme\n' > "$RS/a/README.md" && git -C "$RS/a" add -A && git -C "$RS/a" -c core.hooksPath=/dev/null commit -qm r \
   && { us_answers "$RS/a.answers" retrofit; printf 'trunk=main\nprofile=forge\n' >> "$RS/a.answers"; bash "$ROOT/scripts/stamp.sh" "$RS/a.answers" "$RS/a" > "$RS/a.stamp.log" 2>&1; }; then
  ( cd "$RS/a" && exec sleep 30 ) & RS_PID=$!
  RS_OUT="$(CLAUDECODE=1 CLAUDE_PID="$RS_PID" bash "$ROOT/scripts/unstamp.sh" --yes "$RS/a" 2>&1 </dev/null)"; RS_RC=$?
  kill "$RS_PID" 2>/dev/null; wait "$RS_PID" 2>/dev/null
  if grep -q 'cannot be read from CLAUDE_PID' <<< "$RS_OUT"; then
    skip "0260 in session: the forge add's reason (this host cannot read another process's directory)"
  elif [[ "$RS_RC" -eq 1 && -f "$RS/a/.claude/sdd.json" ]] && grep -q '\[ST-IN-SESSION\] refusing to apply: this runs inside a Claude Code session in this instance (.*), and the remove is applied from a terminal outside it\.' <<< "$RS_OUT" \
       && ! grep -q 'whose settings still call the hooks' <<< "$RS_OUT"; then
    ok "0260 in session: on a forge add the apply refuses inside the session with a reason that names no hook"
  else
    bad "0260 in session: on a forge add the apply refuses inside the session with a reason that names no hook" "rc=$RS_RC: $(grep 'ST-IN-SESSION' <<< "$RS_OUT" | cut -c1-260)"
  fi
else bad "0260 in session: fixture" "$(tail -1 "$RS/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-in-session-0260

# =============================================================================
# THE ANSWERS FILE. The interview writes it and the stamp reads it; no record names it. It is named, left.
# =============================================================================
# >>> SHARD-BEGIN remove-answers-0260 tier=push cost=6
if shard_region remove-answers-0260; then

RA="$WORK/remove-answers-0260"
mkdir -p "$RA"
if rm_retro "$RA/a" '' && cp "$RA/a.answers" "$RA/a/.claude/stamp-answers.txt" && git -C "$RA/a" add -A && git -C "$RA/a" -c core.hooksPath=/dev/null commit -qm answers; then
  RA_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RA/a" 2>&1 </dev/null)"; RA_RC=$?
  if [[ "$RA_RC" -eq 0 && -f "$RA/a/.claude/stamp-answers.txt" ]] \
     && [[ "$(rm_section "$(sed -n '/^unstamp.sh: the result/,$p' <<< "$RA_OUT")" 'Left, the answers the stamp read (yours to delete or keep):')" == .claude/stamp-answers.txt ]]; then
    ok "0260 answers: the answers file is named, left, under its own heading"
  else
    bad "0260 answers: the answers file is named, left, under its own heading" "rc=$RA_RC: $(sed -n '/the result/,/^The two/p' <<< "$RA_OUT" | tr '\n' '|' | cut -c1-260)"
  fi
else bad "0260 answers: fixture" "$(tail -1 "$RA/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-answers-0260

# =============================================================================
# A READ THAT FAILS IS SAID. Where a read of the record, of a file's bytes or of a setting fails, the file or the
# setting is left and named under "could not be read", and the run goes on; a list read short says so. Each
# failure is made by a stub of the one tool on the PATH of the run, a file under the scratch directory.
# =============================================================================
# >>> SHARD-BEGIN remove-failed-reads-0260 tier=push cost=22
if shard_region remove-failed-reads-0260; then

RE="$WORK/remove-failed-reads-0260"
mkdir -p "$RE"
re_stub() { # re_stub <dir> <tool> <test on "$*">: a stub that exits 5 with no output when the test holds, else runs the tool
  mkdir -p "$1" && printf '#!/bin/bash\nif %s; then exit 5; fi\nexec %q "$@"\n' "$3" "$(command -v "$2")" > "$1/$2" && chmod +x "$1/$2"
}
re_plan() { # re_plan <stub dir> <instance>: the dry run with the stub first on the PATH
  env -u CLAUDECODE -u CLAUDE_PID PATH="$1:$PATH" bash "$ROOT/scripts/unstamp.sh" --dry-run "$2" 2>&1 </dev/null
}
if rm_retro "$RE/i" ''; then
  # F1: the record entry of AGENTS.md cannot be read.
  re_stub "$RE/f1" jq '[[ "$*" == *".files[\$p] // \"\""* && "$*" == *" AGENTS.md "* ]]'
  RE_OUT="$(re_plan "$RE/f1" "$RE/i")"; RE_RC=$?
  if [[ "$RE_RC" -eq 4 ]] && grep -qx 'AGENTS.md (its entry in the record could not be read)' <<< "$(rm_section "$RE_OUT" 'Will leave, could not be read:')" \
     && ! grep -qx 'AGENTS.md' <<< "$(rm_section "$RE_OUT" 'Will remove, ')"; then
    ok "0260 failed reads F1: a record entry that cannot be read leaves its file, named, and the plan goes on"
  else
    bad "0260 failed reads F1: a record entry that cannot be read leaves its file, named, and the plan goes on" "rc=$RE_RC: $(grep -B1 -A1 'AGENTS' <<< "$RE_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
  # F4: git cannot read the bytes of AGENTS.md.
  re_stub "$RE/f4" git '[[ "$1" == hash-object && "${@: -1}" == */AGENTS.md ]]'
  RE_OUT="$(re_plan "$RE/f4" "$RE/i")"; RE_RC=$?
  if [[ "$RE_RC" -eq 4 ]] && grep -qx 'AGENTS.md (git could not read its bytes)' <<< "$(rm_section "$RE_OUT" 'Will leave, could not be read:')" \
     && grep -q '^unstamp.sh: dry run; nothing has been changed' <<< "$RE_OUT"; then
    ok "0260 failed reads F4: a file whose bytes git cannot read is left, named, and the plan goes on to its end"
  else
    bad "0260 failed reads F4: a file whose bytes git cannot read is left, named, and the plan goes on to its end" "rc=$RE_RC: $(tail -3 <<< "$RE_OUT" | tr '\n' '|' | cut -c1-240)"
  fi
  # F9: git config cannot read core.hooksPath: the remove ends at 4 and the setting stands as it was.
  re_stub "$RE/f9" git '[[ "$*" == *"config --local -z --get core.hooksPath"* ]]'
  cp -R "$RE/i" "$RE/i9"; rm_yes "$RE/i9" "$RE/f9"
  if [[ "$RM_RC" -eq 4 && "$(git -C "$RE/i9" config --local --get core.hooksPath)" == .githooks ]]; then
    ok "0260 failed reads F9: a setting git config cannot read is left as it is, and the remove ends at 4"
  else
    bad "0260 failed reads F9: a setting git config cannot read is left as it is, and the remove ends at 4" "rc=$RM_RC, holds [$(git -C "$RE/i9" config --local --get core.hooksPath)]"
  fi
  # F9, the recorded value: the stamp's record of the earlier value cannot be read: left, never unset.
  re_stub "$RE/f9r" git '[[ "$*" == *"config --local -z --get setlist-stamp.mergeFfSet"* ]]'
  cp -R "$RE/i" "$RE/i9r"; rm_yes "$RE/i9r" "$RE/f9r"
  if [[ "$RM_RC" -eq 4 && "$(git -C "$RE/i9r" config --local --get merge.ff)" == false ]]; then
    ok "0260 failed reads F9: a recorded earlier value that cannot be read leaves the setting, and the remove ends at 4"
  else
    bad "0260 failed reads F9: a recorded earlier value that cannot be read leaves the setting, and the remove ends at 4" "rc=$RM_RC, holds [$(git -C "$RE/i9r" config --local --get merge.ff)]"
  fi
  # F2: the record's list of paths cannot be read.
  re_stub "$RE/f2" jq '[[ "$*" == *".files | keys[] | @json"* ]]'
  RE_OUT="$(re_plan "$RE/f2" "$RE/i")"; RE_RC=$?
  if [[ "$RE_RC" -eq 4 ]] && grep -qx '\.claude/stamp-record\.json (its list of paths could not be read, so a path it names outside the stamp.s own is not listed)' <<< "$(rm_section "$RE_OUT" 'Will leave, could not be read:')"; then
    ok "0260 failed reads F2: a record whose list of paths cannot be read says so"
  else
    bad "0260 failed reads F2: a record whose list of paths cannot be read says so" "rc=$RE_RC: $(rm_section "$RE_OUT" 'Will leave, could not be read:' | tr '\n' '|' | cut -c1-240)"
  fi
  # F13: the backups cannot all be listed.
  re_stub "$RE/f13" find '[[ "$*" == *".setlist-backup"* ]]'
  RE_OUT="$(re_plan "$RE/f13" "$RE/i")"; RE_RC=$?
  if [[ "$RE_RC" -eq 4 ]] && grep -qx '\.claude/ (find could not list all its backups, so the list above may be short)' <<< "$(rm_section "$RE_OUT" 'Will leave, could not be read:')"; then
    ok "0260 failed reads F13: a backup listing that fails says the list may be short"
  else
    bad "0260 failed reads F13: a backup listing that fails says the list may be short" "rc=$RE_RC: $(rm_section "$RE_OUT" 'Will leave, could not be read:' | tr '\n' '|' | cut -c1-240)"
  fi
else bad "0260 failed reads: fixture" "$(tail -1 "$RE/i.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-failed-reads-0260

# =============================================================================
# THE FORGE RECORD BESIDE A SETLIST HOOK, UNARMED. The record is read as written: its files go where unchanged, the
# hook beside it stays, named, with what it runs; the settings lines say the add never set them, and a path of the
# repository the add never wrote is not listed. And a git that cannot read the repository is said, not read as
# "not the top".
# =============================================================================
# >>> SHARD-BEGIN remove-forge-beside-0260 tier=push cost=4
if shard_region remove-forge-beside-0260; then

RB="$WORK/remove-forge-beside-0260"
mkdir -p "$RB"
if us_repo "$RB/a" && printf '# readme\n' > "$RB/a/README.md" && git -C "$RB/a" add -A && git -C "$RB/a" -c core.hooksPath=/dev/null commit -qm r \
   && { us_answers "$RB/a.answers" retrofit; printf 'trunk=main\nprofile=forge\n' >> "$RB/a.answers"; bash "$ROOT/scripts/stamp.sh" "$RB/a.answers" "$RB/a" > "$RB/a.stamp.log" 2>&1; } \
   && cp "$ROOT/templates/git-hooks/pre-push" "$RB/a/.githooks/pre-push"; then
  RB_OUT="$(rm_plan "$ROOT" "$RB/a")"; RB_RC=$?
  RB_SET="$(rm_section "$RB_OUT" 'The two settings, as they will be:')"
  if [[ "$RB_RC" -eq 0 ]] && grep -qx '.githooks/pre-push' <<< "$(rm_section "$RB_OUT" 'Will leave, not written by the stamp:')" \
     && ! grep -q 'README.md' <<< "$RB_OUT" && [[ "$(grep -c 'the forge check alone never sets it' <<< "$RB_SET")" -eq 2 ]] \
     && grep -qx '.claude/hooks/forge-check.sh' <<< "$(rm_section "$RB_OUT" 'Will remove, unchanged since the stamp:')"; then
    ok "0260 forge beside: the add's files go, the Setlist pre-push beside it stays, named, the settings lines say the add never set them, and the README is not listed"
  else
    bad "0260 forge beside: the add's files go, the Setlist pre-push beside it stays, named, the settings lines say the add never set them, and the README is not listed" "rc=$RB_RC: $(sed -n '/^Will leave/,/^The record/p' <<< "$RB_OUT" | tr '\n' '|' | cut -c1-320)"
  fi
  # F7: git rev-parse cannot read the top here.
  mkdir -p "$RB/f7" && printf '#!/bin/bash\nif [[ "$*" == *"rev-parse --show-toplevel"* ]]; then exit 5; fi\nexec %q "$@"\n' "$(command -v git)" > "$RB/f7/git" && chmod +x "$RB/f7/git"
  RB_OUT="$(env -u CLAUDECODE -u CLAUDE_PID PATH="$RB/f7:$PATH" bash "$ROOT/scripts/unstamp.sh" --dry-run "$RB/a" 2>&1 </dev/null)"; RB_RC=$?
  if [[ "$RB_RC" -eq 4 ]] && grep -q '^none touched: git could not read the repository at .* (git rev-parse failed), so no setting is read$' <<< "$(rm_section "$RB_OUT" 'The two settings, as they will be:')"; then
    ok "0260 forge beside F7: a rev-parse that fails is said, not read as \"not the top of its own git repository\""
  else
    bad "0260 forge beside F7: a rev-parse that fails is said, not read as \"not the top of its own git repository\"" "rc=$RB_RC: $(rm_section "$RB_OUT" 'The two settings, as they will be:' | cut -c1-240)"
  fi
else bad "0260 forge beside: fixture" "$(tail -1 "$RB/a.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-forge-beside-0260

# =============================================================================
# THE HOOKS PATH IN ANOTHER SPELLING (spec 0261, row 62). The remove compares the directory, through the function the
# refresh calls. A spelling compared as text was left naming the directory the remove had just taken, with no note.
# =============================================================================
# >>> SHARD-BEGIN remove-spelling-0261 tier=slow cost=67
if shard_region remove-spelling-0261; then

RY="$WORK/remove-spelling-0261"; mkdir -p "$RY"; RY_N=0
ry_run() { # ry_run <spelling> <recorded value, or none> <unrecorded: 1>: a copy of the instance under that spelling, removed -> RY_I, RY_OUT, RY_RC, RY_V
  local v="$1"; RY_N=$((RY_N + 1)); RY_I="$RY/i$RY_N"; cp -R "$RY/b" "$RY_I"
  case "$v" in ABS) v="$RY_I/.githooks" ;; link) ln -s .githooks "$RY_I/link" ;; esac
  git -C "$RY_I" config --local core.hooksPath "$v"
  if [[ "$2" == none ]]; then git -C "$RY_I" config --local --remove-section setlist-stamp
  else git -C "$RY_I" config --local setlist-stamp.hooksPathSet true; git -C "$RY_I" config --local setlist-stamp.hooksPath "${2/#ABS/$RY_I/.githooks}"; fi
  RY_RC=0; RY_OUT="$(env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" --yes "$RY_I" 2>&1 </dev/null)" || RY_RC=$?
  RY_V="$(git -C "$RY_I" config --local --get core.hooksPath)" || RY_V=unset
}
if rm_retro "$RY/b" ''; then
  RY_L="./.githooks .githooks/ ABS"; [[ "${OSTYPE:-}" == msys* ]] || RY_L="$RY_L link" # a link is a copy on Git for Windows
  RY_A=""; RY_B=""; RY_C=""
  for RY_S in .githooks $RY_L; do
    ry_run "$RY_S" .husky
    [[ "$RY_RC" -eq 0 && "$RY_V" == .husky && ! -e "$RY_I/.githooks" ]] && grep -q 'core.hooksPath: restored to ".husky", its value before the stamp' <<< "$RY_OUT" && ! grep -q 'still names .githooks' <<< "$RY_OUT" \
      || RY_A="$RY_A [$RY_S: rc=$RY_RC, holds $RY_V: $(grep 'core.hooksPath' <<< "$RY_OUT" | tail -1 | cut -c1-200)]"
    [[ "$RY_S" != .githooks ]] || continue
    ry_run "$RY_S" none; RY_W="$RY_S"; [[ "$RY_S" != ABS ]] || RY_W="$RY_I/.githooks"
    [[ "$RY_RC" -eq 0 && "$RY_V" == "$RY_W" && ! -e "$RY_I/.githooks" ]] && grep -q 'core.hooksPath: is ".*"[^,]*, another spelling of the stamped ".githooks", and what it was before the stamp cannot be known here' <<< "$RY_OUT" \
      && grep -q 'core.hooksPath still names .githooks, which this run removed' <<< "$RY_OUT" || RY_B="$RY_B [$RY_S: rc=$RY_RC, holds $RY_V: $(grep 'core.hooksPath' <<< "$RY_OUT" | tail -1 | cut -c1-200)]"
  done
  for RY_S in .githooks $RY_L; do
    ry_run .githooks "$RY_S"; [[ "$RY_S" != link ]] || { ry_run link link; }
    [[ "$RY_RC" -eq 0 && "$RY_V" == unset && ! -e "$RY_I/.githooks" ]] && grep -q 'core.hooksPath: unset: its value before the stamp, ".*"[^,]*, is .githooks, removed here' <<< "$RY_OUT" && ! grep -q 'still names .githooks' <<< "$RY_OUT" \
      || RY_C="$RY_C [recorded $RY_S: rc=$RY_RC, holds $RY_V: $(grep 'core.hooksPath' <<< "$RY_OUT" | tail -1 | cut -c1-200)]"
  done
  ry_is() { if [[ -z "$2" ]]; then ok "$1"; else bad "$1" "$2"; fi; }
  ry_is "0261 remove spelling a: a hooks path naming .githooks in another spelling goes back to the value this clone recorded, as the plain one does" "$RY_A"
  ry_is "0261 remove spelling b: with no recorded value the spelling is named and left, and the note says it names what this run removed, a link and an absolute path too" "$RY_B"
  ry_is "0261 remove spelling c: a recorded value that is itself .githooks, in any spelling, is not written back over a directory the run removes: the setting is unset, said" "$RY_C"
  # d: the directory stays (a file of the user's own is in it), so the recorded spelling is restored and no note prints.
  printf 'mine\n' > "$RY/b/.githooks/notes.txt"; git -C "$RY/b" add -A; git -C "$RY/b" -c core.hooksPath=/dev/null commit -qm notes; ry_run .githooks ./.githooks
  RY_D=""; [[ "$RY_RC" -eq 0 && "$RY_V" == ./.githooks && -f "$RY_I/.githooks/notes.txt" ]] && grep -q 'core.hooksPath: restored to "./.githooks"' <<< "$RY_OUT" && ! grep -q 'still names' <<< "$RY_OUT" || RY_D="[rc=$RY_RC, holds $RY_V: $(grep 'core.hooksPath' <<< "$RY_OUT" | tail -1 | cut -c1-200)]"
  ry_is "0261 remove spelling d: where .githooks stays, a recorded spelling of it is restored as it was" "$RY_D"
  # e: the command a linked worktree prints for the main one unsets the value held there, in another spelling too.
  git -C "$RY/b" rm -q .githooks/notes.txt; git -C "$RY/b" -c core.hooksPath=/dev/null commit -qm none; git -C "$RY/b" worktree add -q -b side "$RY/w" >/dev/null 2>&1; RY_E=""
  for RY_S in ./.githooks "$RY/b/.githooks"; do
    git -C "$RY/b" config --local core.hooksPath "$RY_S"; git -C "$RY/b" config --local setlist-stamp.hooksPathSet false; RY_OUT="$(rm_plan "$ROOT" "$RY/w")"
    rm_there "$RY_OUT" core.hooksPath "$RY/b" && [[ -z "$(git -C "$RY/b" config --local --get core.hooksPath)" ]] || RY_E="$RY_E [$RY_S: $(grep 'core.hooksPath' <<< "$RY_OUT" | head -1 | cut -c1-260)]"
  done
  ry_is "0261 remove spelling e: in a linked worktree the command printed for the main clone unsets the hooks path there, in either spelling" "$RY_E"
else bad "0261 spelling: fixture" "$(tail -1 "$RY/b.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-spelling-0261

# >>> SHARD-BEGIN remove-short-lists-0266 tier=push cost=22
if shard_region remove-short-lists-0266; then
# A LIST THE REMOVE READS THROUGH A TOOL, COME BACK SHORT. The list of the paths the stamp writes, read by cut: empty
# at status 0 or failing, the remove refuses with the record, the files and the settings as they stood. The list of
# what goes, once a partner stays: read in the shell, so a grep that fails moves nothing. The files under .githooks
# that the table does not name, listed by find: a find that names none of them keeps the library they may run.
RS="$WORK/remove-short-lists-0266"; mkdir -p "$RS"
rs_is() { if [[ -z "$2" ]]; then ok "$1"; else bad "$1" "$2"; fi; }
rs_stub() { # rs_stub <dir> <tool> <status> <test on "$*">: prints nothing and exits <status> when the test holds, else runs the tool
  mkdir -p "$1" && printf '#!/bin/bash\nif %s; then cat >/dev/null; exit %s; fi\nexec %q "$@"\n' "$4" "$3" "$(command -v "$2")" > "$1/$2" && chmod +x "$1/$2"
}
rs_run() { # rs_run <stub dir or -> <mode flag> <instance> -> RS_RC, RS_OUT
  local p="$PATH"; [[ "$1" == - ]] || p="$1:$PATH"
  RS_RC=0; RS_OUT="$(cd "$RS" && env -u CLAUDECODE -u CLAUDE_PID PATH="$p" bash "$ROOT/scripts/unstamp.sh" "$2" "$3" 2>&1 </dev/null)" || RS_RC=$?
}
if us_repo "$RS/base" && us_stamp "$RS/base" new && git -C "$RS/base" add -A && git -C "$RS/base" -c core.hooksPath=/dev/null commit -qm stamp; then
  RS_B=""
  for RS_M in 0 5; do
    cp -R "$RS/base" "$RS/c$RS_M"
    rs_stub "$RS/s-cut$RS_M" cut "$RS_M" '[[ "$*" == -f1 ]]'
    rs_run "$RS/s-cut$RS_M" --yes "$RS/c$RS_M"
    [[ "$RS_RC" -eq 1 ]] || RS_B="$RS_B [cut $RS_M: exit $RS_RC]"
    grep -q '\[ST-TOOL-MISSING\] refusing: the list of the paths the stamp writes came back short from cut' <<< "$RS_OUT" || RS_B="$RS_B [cut $RS_M: no refusal by name]"
    grep -q '^Next: ' <<< "$RS_OUT" || RS_B="$RS_B [cut $RS_M: no next step]"
    [[ -e "$RS/c$RS_M/.claude/stamp-record.json" && -e "$RS/c$RS_M/CLAUDE.md" && -e "$RS/c$RS_M/.githooks/pre-commit" ]] || RS_B="$RS_B [cut $RS_M: a file went]"
    [[ "$(git -C "$RS/c$RS_M" config --local --get core.hooksPath)" == .githooks && "$(git -C "$RS/c$RS_M" config --local --get merge.ff)" == false ]] || RS_B="$RS_B [cut $RS_M: a setting moved]"
    [[ -z "$(git -C "$RS/c$RS_M" status --porcelain)" ]] || RS_B="$RS_B [cut $RS_M: the tree moved]"
  done
  rs_is "0266 short lists a: a list of the stamp paths that comes back empty or failing refuses by name with the record, the files and the settings kept" "$RS_B"
  # b: a partner kept by an edited settings file; a grep that fails when asked to drop a line changes no plan.
  cp -R "$RS/base" "$RS/b"; printf '\n' >> "$RS/b/.claude/settings.json"
  rs_run - --dry-run "$RS/b"; RS_PLAIN="$RS_RC $RS_OUT"
  rs_stub "$RS/s-grep" grep 2 '[[ "$1" == -vxF ]]'
  rs_run "$RS/s-grep" --dry-run "$RS/b"
  RS_B=""
  grep -q '^  .claude/hooks/scope-hook.sh (still run by .claude/settings.json, which stays)$' <<< "$RS_PLAIN" || RS_B="[the fixture keeps no partner]"
  [[ "$RS_RC $RS_OUT" == "$RS_PLAIN" ]] || RS_B="$RS_B [$(diff <(printf '%s\n' "$RS_PLAIN") <(printf '%s\n' "$RS_RC $RS_OUT") | head -4 | cut -c1-160 | tr '\n' ' ')]"
  rs_is "0266 short lists b: the files a kept partner holds back are dropped from the plan in the shell, so a grep that fails there moves nothing" "$RS_B"
  # c: a hook of the repository under .githooks that the table does not name runs the library.
  cp -R "$RS/base" "$RS/h"; printf '#!/bin/sh\n. .githooks/setlist-hook-lib.sh\n' > "$RS/h/.githooks/own-check"
  RS_B=""
  rs_run - --dry-run "$RS/h"
  grep -q '^  .githooks/setlist-hook-lib.sh (still run by .githooks/own-check, which stays)$' <<< "$RS_OUT" || RS_B="[plain: the library is not kept]"
  for RS_M in 0 5; do
    rs_stub "$RS/s-find$RS_M" find "$RS_M" '[[ "$*" == *"-mindepth 1 ! -type d -print0" ]]'
    rs_run "$RS/s-find$RS_M" --dry-run "$RS/h"
    grep -q '^  .githooks/setlist-hook-lib.sh (still run by .githooks/(a file this could not list), which stays)$' <<< "$RS_OUT" || RS_B="$RS_B [find $RS_M: the library is not kept]"
    grep -q '^  .claude/hooks/trunk-audit.sh (still run by ' <<< "$RS_OUT" || RS_B="$RS_B [find $RS_M: the audit is not kept]"
    grep -qx '.githooks/ (find could not list all its files, so what they may run stays)' <<< "$(rm_section "$RS_OUT" 'Will leave, could not be read:')" || RS_B="$RS_B [find $RS_M: the listing is not named unread]"
    grep -q 'the remove would not finish' <<< "$RS_OUT" || RS_B="$RS_B [find $RS_M: the record is not kept]"
  done
  rs_is "0266 short lists c: a listing of .githooks that names none of its files, or fails, keeps the library, the audit, the configuration and the record, and names the listing" "$RS_B"
else bad "0266 short lists: fixture" "$(tail -1 "$RS/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi

fi; shard_region_end
# <<< SHARD-END remove-short-lists-0266

# =============================================================================
# THE RECORDED SETTINGS GO WITH A REMOVE THAT FINISHES (leg 2 of 2.21.0, F2). The stamp records the two settings as
# they stood before it, as setlist-stamp keys in the config of the clone, and keeps keys it finds. A remove that
# finishes takes them whatever each settings row read, a changed setting it leaves included, so the next stamp
# records the settings the repository set in between and the remove after it gives them back. A remove that does
# not finish keeps them with its record, for the re-run it promises.
# =============================================================================
# >>> SHARD-BEGIN remove-stamp-keys-0266 tier=slow cost=38
if shard_region remove-stamp-keys-0266; then
RK6="$WORK/remove-stamp-keys-0266"; mkdir -p "$RK6"
rk6_is() { if [[ -z "$2" ]]; then ok "$1"; else bad "$1" "$2"; fi; }
rk6_un() { # rk6_un <stub dir or -> <instance> <log>: the remove applied, outside any session -> its status
  local p="$PATH"; [[ "$1" == - ]] || p="$1:$PATH"
  env -u CLAUDECODE -u CLAUDE_PID PATH="$p" bash "$ROOT/scripts/unstamp.sh" --yes "$2" > "$3" 2>&1 </dev/null
}
rk6_keys() { git -C "$1" config --local --get-regexp '^setlist-stamp[.]' 2>/dev/null | cut -d' ' -f1 | LC_ALL=C sort | tr '\n' ' '; }
rk6_flow() { # rk6_flow <dir> <yes|no>: stamp, remove (merge.ff unset by hand first when yes), own settings, stamp, remove
  local d="$1"; RK6_WHY=""
  rm_retro "$d" '' || { RK6_WHY="the first stamp: $(tail -1 "$d.stamp.log" 2>/dev/null)"; return 1; }
  [[ "$2" == no ]] || git -C "$d" config --local --unset merge.ff
  rk6_un - "$d" "$d.un1.log" || { RK6_WHY="the first remove: $(tail -1 "$d.un1.log")"; return 1; }
  RK6_AFTER1="$(rk6_keys "$d")"
  mkdir -p "$d/.hooks" && printf '#!/bin/sh\nexit 0\n' > "$d/.hooks/pre-commit" && chmod +x "$d/.hooks/pre-commit"
  git -C "$d" config --local core.hooksPath .hooks && git -C "$d" config --local merge.ff true \
    && git -C "$d" add -A && git -C "$d" -c core.hooksPath=/dev/null commit -qm own || { RK6_WHY="the own settings"; return 1; }
  bash "$ROOT/scripts/stamp.sh" "$d.answers" "$d" > "$d.stamp2.log" 2>&1 || { RK6_WHY="the second stamp: $(tail -1 "$d.stamp2.log")"; return 1; }
  git -C "$d" add -A && git -C "$d" -c core.hooksPath=/dev/null commit -qm restamp || { RK6_WHY="the restamp commit"; return 1; }
  rk6_un - "$d" "$d.un2.log" || { RK6_WHY="the second remove: $(tail -1 "$d.un2.log")"; return 1; }
  RK6_SET="$(git -C "$d" config --local --get core.hooksPath || echo UNSET) $(git -C "$d" config --local --get merge.ff || echo UNSET)"
}
# a: the leg's red case. Its control (no setting changed by hand) restores the repository's own settings too.
RK6_B=""
for RK6_T in no yes; do
  if rk6_flow "$RK6/f-$RK6_T" "$RK6_T"; then
    [[ -z "$RK6_AFTER1" ]] || RK6_B="$RK6_B [$RK6_T: the first remove finished and kept: $RK6_AFTER1]"
    [[ "$RK6_SET" == ".hooks true" ]] || RK6_B="$RK6_B [$RK6_T: the second remove left the settings at '$RK6_SET', not '.hooks true']"
  else RK6_B="$RK6_B [$RK6_T: fixture, $RK6_WHY]"; fi
done
rk6_is "0266 stamp keys a: a remove that finishes takes the setlist-stamp keys even where it left a setting changed by hand, so a later stamp and remove give the repository its own settings back" "$RK6_B"
# b: a remove that does not finish keeps the keys with its record: a step that fails (a file rm could not remove),
# and a setting that could not be read. The remove run again then finishes and takes them.
RK6_B=""
if rm_retro "$RK6/u" ''; then
  RK6_K="$(rk6_keys "$RK6/u")"
  [[ "$RK6_K" == *"setlist-stamp.hookspathset "*"setlist-stamp.mergeffset "* ]] || RK6_B="[the stamp recorded: $RK6_K]"
  cp -R "$RK6/u" "$RK6/k"
  mkdir -p "$RK6/s-rm" && printf '#!/bin/bash\ncase "$*" in */.githooks/pre-commit) exit 5 ;; esac\nexec %q "$@"\n' "$(command -v rm)" > "$RK6/s-rm/rm" && chmod +x "$RK6/s-rm/rm"
  mkdir -p "$RK6/s-git" && printf '#!/bin/bash\ncase "$*" in *"config --local -z --get setlist-stamp.mergeFfSet"*) exit 5 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$RK6/s-git/git" && chmod +x "$RK6/s-git/git"
  for RK6_T in rm git; do
    RK6_D="$RK6/u"; [[ "$RK6_T" == rm ]] || RK6_D="$RK6/k"
    RK6_RC=0; rk6_un "$RK6/s-$RK6_T" "$RK6_D" "$RK6_D.un1.log" || RK6_RC=$?
    [[ "$RK6_RC" -eq 4 ]] || RK6_B="$RK6_B [$RK6_T: exit $RK6_RC: $(tail -1 "$RK6_D.un1.log" | cut -c1-160)]"
    [[ -e "$RK6_D/.claude/stamp-record.json" ]] || RK6_B="$RK6_B [$RK6_T: the record is gone]"
    [[ "$(rk6_keys "$RK6_D")" == "$RK6_K" ]] || RK6_B="$RK6_B [$RK6_T: the keys read '$(rk6_keys "$RK6_D")', not '$RK6_K']"
    RK6_RC=0; rk6_un - "$RK6_D" "$RK6_D.un2.log" || RK6_RC=$?
    [[ "$RK6_RC" -eq 0 && ! -e "$RK6_D/.claude/stamp-record.json" && -z "$(rk6_keys "$RK6_D")" ]] || RK6_B="$RK6_B [$RK6_T, run again: exit $RK6_RC, keys '$(rk6_keys "$RK6_D")']"
  done
else RK6_B="[fixture: $(tail -1 "$RK6/u.stamp.log" 2>/dev/null | cut -c1-160)]"; fi
rk6_is "0266 stamp keys b: a remove that does not finish, a step failed or a setting unread, keeps the setlist-stamp keys with its record, and the remove run again takes them" "$RK6_B"

fi; shard_region_end
# <<< SHARD-END remove-stamp-keys-0266

# >>> SHARD-BEGIN remove-r3-0266 tier=push cost=16
if shard_region remove-r3-0266; then
# THREE DEFECTS OF THE REMOVE (the 2.21.0 scoped leg, F1, F5 and F6), each from the leg's red case.
R3="$WORK/r3-0266"; mkdir -p "$R3/home" "$R3/bin"
r3env() { env -u CLAUDECODE -u CLAUDE_PID -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$R3/home" GIT_CONFIG_NOSYSTEM=1 "$@"; }
# F1. A directory that begins with a dash is refused, and its Next line names it through the quoted, bounded printer:
# the line run as printed runs no command substitution the name carries.
mkdir -p "$R3/f1"; R3_D="-my dir\$(touch $R3/f1/RAN)"
R3_OUT="$(cd "$R3/f1" && r3env bash "$ROOT/scripts/unstamp.sh" --dry-run "$R3_D" 2>&1 </dev/null)"
R3_CMD="$(sed -n 's/^Next: run the same unstamp.sh command again with the directory given as \(.*\), or with the instance directory last.*/\1/p' <<< "$R3_OUT")"
(cd "$R3/f1" && r3env bash -c "bash \"$ROOT/scripts/unstamp.sh\" --dry-run $R3_CMD" >/dev/null 2>&1 </dev/null)
if [[ -n "$R3_CMD" && ! -e "$R3/f1/RAN" && "$R3_CMD" =~ ^\"[A-Za-z0-9._/\ :+=@?-]*\" ]]; then
  ok "0266 r3 F1: the dash refusal names the directory quoted and bounded, and its Next line run as printed runs nothing"
else bad "0266 r3 F1: the dash refusal names the directory quoted and bounded" "Next printed [$R3_CMD]; the substitution ran: $([[ -e "$R3/f1/RAN" ]] && echo yes || echo no)"; fi
# F5. A remove that does not finish (the read of the recorded settings fails) lists as removed only what is gone.
mkdir -p "$R3/f5/src" "$R3/f5/tests" "$R3/f5bin"; git -C "$R3/f5" init -q && git -C "$R3/f5" symbolic-ref HEAD refs/heads/main && git -C "$R3/f5" config user.email u@x.test && git -C "$R3/f5" config user.name u
printf 'a\n' > "$R3/f5/src/a"; printf 't\n' > "$R3/f5/tests/t"; git -C "$R3/f5" add -A; git -C "$R3/f5" -c core.hooksPath=/dev/null commit -qm t
printf 'project_name=U\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=retrofit\ntrunk=main\n' > "$R3/f5.ans"
r3env bash "$ROOT/scripts/stamp.sh" "$R3/f5.ans" "$R3/f5" > "$R3/f5.stamp" 2>&1; git -C "$R3/f5" add -A; git -C "$R3/f5" -c core.hooksPath=/dev/null commit -qm s
printf '#!/bin/bash\ncase "$*" in *config*setlist-stamp*) exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$R3/f5bin/git"; chmod +x "$R3/f5bin/git"
R3_OUT="$(PATH="$R3/f5bin:$PATH" r3env bash "$ROOT/scripts/unstamp.sh" --yes "$R3/f5" 2>&1 </dev/null)"
R3_RM="$(sed -n '/^Removed, unchanged since the stamp:/,/^Removed, directories\|^Left/p' <<< "$R3_OUT")"
if [[ ! -e "$R3/f5/AGENTS.md" && -e "$R3/f5/.claude/sdd.json" ]] && grep -qx '  AGENTS.md' <<< "$R3_RM" && ! grep -qx '  .claude/sdd.json' <<< "$R3_RM"; then
  ok "0266 r3 F5: a remove that does not finish lists as removed what is gone and not the config it keeps"
else bad "0266 r3 F5: a remove that does not finish lists as removed only what is gone" "AGENTS.md gone: $([[ -e "$R3/f5/AGENTS.md" ]] && echo no || echo yes); the config listed: $(grep -cx '  .claude/sdd.json' <<< "$R3_RM")"; fi
# F6. A tr that fails is a refusal that names tr, before anything is changed; the record and the files stay.
mkdir -p "$R3/f6" && git -C "$R3/f6" init -q && git -C "$R3/f6" symbolic-ref HEAD refs/heads/main
printf 'project_name=S\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\n' > "$R3/f6.ans"
r3env bash "$ROOT/scripts/stamp.sh" "$R3/f6.ans" "$R3/f6" >/dev/null 2>&1; cp -R "$R3/f6" "$R3/f6c"
r3env bash "$ROOT/scripts/unstamp.sh" --yes "$R3/f6c" >/dev/null 2>&1 </dev/null; R3_RC=$?
printf '#!/bin/bash\nexit 5\n' > "$R3/bin/tr"; chmod +x "$R3/bin/tr"
R3_OUT="$(PATH="$R3/bin:$PATH" r3env bash "$ROOT/scripts/unstamp.sh" --yes "$R3/f6" 2>&1 </dev/null)"; R3_RC2=$?
if [[ "$R3_RC" -eq 0 && ! -e "$R3/f6c/.githooks/setlist-hook-lib.sh" && "$R3_RC2" -ne 0 && -f "$R3/f6/.claude/stamp-record.json" \
  && -f "$R3/f6/.githooks/setlist-hook-lib.sh" && "$R3_OUT" == *"tr failed"* && "$R3_OUT" != *"carries a control character)"* ]]; then
  ok "0266 r3 F6: a failing tr refuses by name with the record and the files kept; a healthy remove takes the files"
else bad "0266 r3 F6: a failing tr refuses by name with the record and the files kept" "control rc $R3_RC; rc $R3_RC2; record $([[ -f "$R3/f6/.claude/stamp-record.json" ]] && echo kept || echo gone): $(printf '%s' "$R3_OUT" | grep -m1 -E 'ST-|control character' | cut -c1-160)"; fi
fi; shard_region_end
# <<< SHARD-END remove-r3-0266

# =============================================================================
# THE PLAN A PERSON ANSWERS YES TO, AGAINST WHAT THE REMOVE TAKES (spec 0271). A fault is a tool first on the PATH of
# the one remove under test, failing (status 5) or ending 0 with no output where its arguments hold a text. Each run is
# judged by one invariant, never by a sentence of the plan: exit 0 with nothing it could not read, and every file
# gone named in the plan's lists of what goes, and each so named gone; exit 4 with every file gone named, and the config
# and the record in place unless every file the plan named is gone; any other exit with the instance as it stood. A file the plain remove keeps never goes.
# The r71_* helpers are read by the failed-read table of shard 40 as well.
# =============================================================================
r71_env() { env -u CLAUDECODE -u CLAUDE_PID -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT GIT_CONFIG_NOSYSTEM=1 "$@"; }
r71_shim() { # r71_shim <dir> <tool> <fail|empty> [@nth:K@][@unless:<file>:<text>@]<text>[~or~<text>...]: <dir>/<tool> goes wrong where its arguments hold a text ("" every call), only at the K-th such call or only while <file> does not hold <text> where asked, and leaves <dir>/<tool>.hit
  local r e=0 x="$4" q="" k=0 uf="" ut="" g; mkdir -p "$1"; r="$(command -v "$2")"; g="$(command -v grep)"; [[ "$3" == fail ]] && e=5
  if [[ "$x" == @nth:* ]]; then k="${x#@nth:}"; k="${k%%@*}"; x="${x#@nth:*@}"; fi
  if [[ "$x" == @unless:* ]]; then uf="${x#@unless:}"; uf="${uf%%@*}"; x="${x#@unless:*@}"; ut="${uf#*:}"; uf="${uf%%:*}"; fi
  while [[ "$x" == *"~or~"* ]]; do q="$q*$(printf '%q' "${x%%"~or~"*}")*|"; x="${x#*"~or~"}"; done; q="$q*$(printf '%q' "$x")*"
  { printf '#!/bin/bash\ncase "$*" in %s)\n' "$q"
    [[ "$k" -eq 0 ]] || printf '  printf x >> %q; [[ "$(wc -c < %q)" -eq %s ]] || exec %q "$@"\n' "$1/$2.n" "$1/$2.n" "$k" "$r"
    [[ -z "$uf" ]] || printf '  ! %q -qF -- %q %q || exec %q "$@"\n' "$g" "$ut" "$uf" "$r"
    printf '  : > %q; cat >/dev/null 2>&1; exit %s ;;\nesac\nexec %q "$@"\n' "$1/$2.hit" "$e" "$r"; } > "$1/$2" && chmod +x "$1/$2"
}
r71_run() { # r71_run <shim dir or -> <flag> <instance> -> R71_RC, R71_OUT; the tree read is R71_TREE, else the plugin's
  local p="$PATH"; [[ "$1" == - ]] || p="$1:$PATH"; R71_RC=0
  R71_OUT="$(cd "${3%/*}" && PATH="$p" r71_env bash "${R71_TREE:-$ROOT}/scripts/unstamp.sh" "$2" "$3" 2>&1 </dev/null)" || R71_RC=$?
}
r71_commit() { git -C "$1" add -A >/dev/null && git -C "$1" -c core.hooksPath=/dev/null commit -qm "${2:-step}" >/dev/null 2>&1; }
r71_base() { # r71_base <dir>: a full stamp into an empty repository with a docs file of its own, committed
  us_repo "$1" && us_stamp "$1" new && mkdir -p "$1/docs" && printf 'n\n' > "$1/docs/n.md" && r71_commit "$1" stamp
}
r71_snap() { git -C "$1" status --porcelain --untracked-files=all; git -C "$1" config --local --get-regexp '^(core[.]hookspath|merge[.]ff|setlist-stamp[.].*)$' 2>/dev/null; return 0; }
r71_gone() { git -C "$1" ls-files --deleted | LC_ALL=C sort; }
r71_planned() { # r71_planned <output> -> the paths the plan says go, its record line included, one per line, sorted
  awk '/^unstamp.sh: the result for/ { exit }
       rec { if (index($0, ".claude/stamp-record.json will be removed last.")) print ".claude/stamp-record.json"; rec = 0 }
       /^The record:$/ { rec = 1; on = 0; next }
       /^Will remove, directories now empty:$/ { on = 0; next }
       /^Will remove, / { on = 1; next }
       /^[^ ]/ { on = 0 }
       on && /^  / { s = substr($0, 3); i = index(s, " ("); if (i) s = substr(s, 1, i - 1); print s }' <<< "$1" | LC_ALL=C sort
}
r71_plan_part() { awk '/^unstamp.sh: the result for/ { exit } { print }' <<< "$1"; }
r71_setting_lines() { awk '/^unstamp.sh: the result for/ { exit } /^The two settings, as they will be:$/ { on = 1; next } /^[^ ]/ { on = 0 } on' <<< "$1"; }
r71_prep() { # r71_prep <fixture> <copy>: the copy, its snapshot and its two settings as they stand (R71_SNAP, R71_HP, R71_FF)
  cp -R "$1" "$2" && R71_SNAP="$(r71_snap "$2")" && R71_HP="$(git -C "$2" config --local --get core.hooksPath)" ; R71_FF="$(git -C "$2" config --local --get merge.ff)"; return 0
}
r71_inv() { # r71_inv <copy> <label> <the gone list of the plain remove of its fixture>: adds to R71_BAD what breaks the invariant
  local d="$1" l="$2" g p x n
  g="$(r71_gone "$d")"; p="$(r71_planned "$R71_OUT")"
  case "$R71_RC" in
    0) [[ "$R71_OUT" != *", could not be read:"* ]] || R71_BAD="$R71_BAD [$l: exit 0 beside a file it could not read]"
       [[ "$g" == "$p" ]] || R71_BAD="$R71_BAD [$l: exit 0, and gone differs from planned: $(diff <(printf '%s\n' "$p") <(printf '%s\n' "$g") | grep '^[<>]' | head -3 | tr '\n' ' ')]" ;;
    # exit 4 keeps the config and the record for the re-run, unless the step that failed came after them, once every
    # file the plan named was gone (a directory, the recorded settings): the directories wait for the record.
    4) [[ -e "$d/.claude/sdd.json" && "$g" != *.claude/stamp-record.json* ]] || [[ "$g" == "$p" ]] || R71_BAD="$R71_BAD [$l: exit 4 took the config or the record before the files the plan named]"
       x="$(comm -23 <(printf '%s\n' "$g") <(printf '%s\n' "$p") | sed '/^$/d')"; [[ -z "$x" ]] || R71_BAD="$R71_BAD [$l: exit 4 took what the plan did not list: $(head -3 <<< "$x" | tr '\n' ' ')]"
       # where no step failed, the plan the person answered is what happened: a read not taken is said in the plan
       [[ "$R71_OUT" == *$'\n'"Failed:"$'\n'* || "$g" == "$p" ]] || R71_BAD="$R71_BAD [$l: exit 4 with no step failed, and gone differs from planned: $(diff <(printf '%s\n' "$p") <(printf '%s\n' "$g") | grep '^[<>]' | head -3 | tr '\n' ' ')]" ;;
    *) [[ "$(r71_snap "$d")" == "$R71_SNAP" ]] || R71_BAD="$R71_BAD [$l: exit $R71_RC changed the instance]" ;;
  esac
  x="$(comm -23 <(printf '%s\n' "$g") <(printf '%s\n' "$3") | sed '/^$/d')"; [[ -z "$x" ]] || R71_BAD="$R71_BAD [$l: took what the plain remove keeps: $(head -3 <<< "$x" | tr '\n' ' ')]"
  for n in core.hooksPath merge.ff; do
    x="$(git -C "$d" config --local --get "$n")"; [[ "$n" == merge.ff ]] && [[ "$x" == "$R71_FF" ]] && continue; [[ "$n" == core.hooksPath && "$x" == "$R71_HP" ]] && continue
    grep -q "^  $n: " <<< "$(r71_setting_lines "$R71_OUT")" || R71_BAD="$R71_BAD [$l: $n moved and the plan has no line for it]"
  done
}
r71_plain() { # r71_plain <fixture> <copy> -> R71_PLAIN, the gone list of the remove with no fault
  cp -R "$1" "$2" && r71_run - --yes "$2"; R71_PLAIN="$(r71_gone "$2")"
}
r71_is() { if [[ -z "$2" ]]; then ok "$1"; else bad "$1" "$2"; fi; }

# >>> SHARD-BEGIN remove-plan-0271 tier=push cost=24
if shard_region remove-plan-0271; then
# THE ROWS OF THE PLAN (SL2-2, 0266-C11 at both sites, 0266-R2-2), each its red case of spec 0271.
R71="$WORK/remove-plan-0271"; mkdir -p "$R71"
if r71_base "$R71/base"; then
  cp -R "$R71/base" "$R71/kept"; printf '\n' >> "$R71/kept/.claude/settings.json"; r71_commit "$R71/kept" kept
  r71_plain "$R71/base" "$R71/p-base"; R71_PB="$R71_PLAIN"; r71_plain "$R71/kept" "$R71/p-kept"; R71_PK="$R71_PLAIN"
  R71_BAD=""; [[ -n "$R71_PB" && -n "$R71_PK" ]] || R71_BAD="[the plain remove took nothing]"
  for R71_M in empty fail; do
    r71_prep "$R71/base" "$R71/sed-$R71_M"; r71_shim "$R71/s-sed-$R71_M" sed "$R71_M" ""
    r71_run "$R71/s-sed-$R71_M" --yes "$R71/sed-$R71_M"; r71_inv "$R71/sed-$R71_M" "sed $R71_M" "$R71_PB"
  done
  r71_is "0271 SL2-2: a sed that prints nothing or fails blanks no plan list, and --yes takes only what the plan lists" "$R71_BAD"
  R71_BAD=""
  for R71_M in empty fail; do
    r71_prep "$R71/kept" "$R71/vE-$R71_M"; r71_shim "$R71/s-vE-$R71_M" grep "$R71_M" "-vE"
    r71_run "$R71/s-vE-$R71_M" --yes "$R71/vE-$R71_M"; r71_inv "$R71/vE-$R71_M" "grep -vE $R71_M" "$R71_PK"
  done
  r71_is "0271 C11 reasons: a tool that fails or prints nothing where a kept partner leaves the plan drops no line of what goes" "$R71_BAD"
  R71_BAD=""
  for R71_M in empty fail; do
    r71_prep "$R71/base" "$R71/aw-$R71_M"; r71_shim "$R71/s-aw-$R71_M" awk "$R71_M" "NF { print"
    r71_run "$R71/s-aw-$R71_M" --yes "$R71/aw-$R71_M"; r71_inv "$R71/aw-$R71_M" "awk $R71_M" "$R71_PB"
  done
  r71_is "0271 C11 settings: an awk that fails or prints nothing leaves no setting the apply writes out of the plan" "$R71_BAD"
  R71_BAD=""
  for R71_M in empty fail; do
    r71_shim "$R71/s-sp-$R71_M" grep "$R71_M" "^specs/"; r71_run "$R71/s-sp-$R71_M" --dry-run "$R71/base"
    grep -qx '  .claude/status.json' <<< "$(r71_plan_part "$R71_OUT")" || R71_BAD="$R71_BAD [grep $R71_M: the status record is not named; rc $R71_RC]"
  done
  r71_is "0271 R2-2: a grep that fails or prints nothing leaves the status record named in the plan" "$R71_BAD"
else bad "0271 plan rows: fixture" "$(tail -1 "$R71/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END remove-plan-0271

# >>> SHARD-BEGIN remove-plan-reads-0271 tier=push cost=15
if shard_region remove-plan-reads-0271; then
# THE READS OF THE PLAN (0266-R2-3, V:L87, the config kept beside a read not taken, the moved tool lines under a
# locale), each its red case of spec 0271.
R71="$WORK/remove-plan-reads-0271"; mkdir -p "$R71"
if r71_base "$R71/base"; then
  cp -R "$R71/base" "$R71/kept"; printf '\n' >> "$R71/kept/.claude/settings.json"; r71_commit "$R71/kept" kept
  r71_plain "$R71/base" "$R71/p-base"; R71_PB="$R71_PLAIN"; r71_plain "$R71/kept" "$R71/p-kept"; R71_PK="$R71_PLAIN"
  R71_BAD=""
  r71_prep "$R71/kept" "$R71/g-all"; r71_shim "$R71/s-g-all" grep fail ""
  r71_run "$R71/s-g-all" --yes "$R71/g-all"; r71_inv "$R71/g-all" "every grep fails" "$R71_PK"
  [[ "$R71_RC" -eq 4 ]] || R71_BAD="$R71_BAD [wanted exit 4, got $R71_RC]"
  grep -qx '\.claude/settings\.json (.*' <<< "$(rm_section "$(r71_plan_part "$R71_OUT")" 'Will leave, could not be read:')" || R71_BAD="$R71_BAD [the kept file grep could not read is not named unread]"
  r71_is "0271 R2-3: every grep failing, the remove takes no file a kept file runs, names the kept file it could not read and ends at 4" "$R71_BAD"
  R71_BAD=""
  r71_shim "$R71/s-l87" jq empty ".githooks/pre-push"; r71_run "$R71/s-l87" --dry-run "$R71/base"
  [[ -e "$R71/s-l87/jq.hit" ]] || R71_BAD="[the jq fault met no call]"
  [[ "$R71_RC" -eq 4 ]] || R71_BAD="$R71_BAD [a dry run beside a file it could not read ended at $R71_RC, not 4]"
  r71_is "0271 V:L87: a dry run beside a file it could not read ends at 4, the status the apply ends at" "$R71_BAD"
  # A READ NOT TAKEN KEEPS THE CONFIG AND THE RECORD, so the plan the person answers lists neither as going.
  R71_BAD=""; r71_prep "$R71/base" "$R71/kc"; r71_shim "$R71/s-kc" jq empty ".githooks/pre-push"
  r71_run "$R71/s-kc" --yes "$R71/kc"; r71_inv "$R71/kc" "one entry unread" "$R71_PB"
  [[ "$R71_RC" -eq 4 ]] || R71_BAD="$R71_BAD [wanted exit 4, got $R71_RC]"
  R71_M="$(r71_planned "$R71_OUT")"; [[ "$R71_M" != *.claude/sdd.json* && "$R71_M" != *.claude/stamp-record.json* ]] || R71_BAD="$R71_BAD [the plan lists the config or the record as going beside a read not taken]"
  [[ -e "$R71/kc/.claude/sdd.json" && -e "$R71/kc/.claude/stamp-record.json" ]] || R71_BAD="$R71_BAD [the config or the record is gone]"
  [[ "$R71_OUT" != *"Failed:"* ]] || R71_BAD="$R71_BAD [a step failed: $(rm_section "$R71_OUT" 'Failed:' | head -2 | tr '\n' ' ')]"
  r71_is "0271 kept config: a read not taken keeps the config and the record, and the plan lists neither, nor .claude/, as going" "$R71_BAD"
  # THE MOVED TOOL LINES UNDER A LOCALE: the sort of the backups and the read of a name by tr are pinned to bytes, so a
  # shell whose locale orders _ and the case of a letter otherwise prints the same plan, the backups in byte order.
  R71_BAD=""; cp -R "$R71/base" "$R71/loc"
  for R71_M in B a _c $'\xc3\xa9'; do printf 'b\n' > "$R71/loc/.claude/$R71_M.md.setlist-backup"; done
  R71_C="$(cd "$R71" && r71_env env LC_ALL=C bash "$ROOT/scripts/unstamp.sh" --dry-run "$R71/loc" 2>&1 </dev/null)" || true
  R71_U="$(cd "$R71" && r71_env env -u LC_ALL -u LC_CTYPE LANG=en_US.UTF-8 bash "$ROOT/scripts/unstamp.sh" --dry-run "$R71/loc" 2>&1 </dev/null)" || true
  [[ "$R71_U" == "$R71_C" ]] || R71_BAD="[the plan under en_US.UTF-8 differs from the plan under C: $(diff <(printf '%s\n' "$R71_C") <(printf '%s\n' "$R71_U") | head -n 6 | tr '\n' '|' | cut -c1-300)]"
  R71_M="$(grep -o '\.claude/[^ ]*\.md\.setlist-backup' <<< "$R71_U" | tr '\n' ' ')"
  [[ "$R71_M" == ".claude/B.md.setlist-backup .claude/_c.md.setlist-backup .claude/a.md.setlist-backup "* ]] || R71_BAD="$R71_BAD [the backups are not listed in byte order: $R71_M]"
  r71_is "0271 locale: under LANG=en_US.UTF-8 with LC_ALL and LC_CTYPE unset the plan is the plan under C, the backups in byte order" "$R71_BAD"
else bad "0271 plan reads: fixture" "$(tail -1 "$R71/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END remove-plan-reads-0271

# >>> SHARD-BEGIN remove-record-0271 tier=push cost=27
if shard_region remove-record-0271; then
# THE ROWS OF THE RECORD (V:L28 in its two shapes, V:L108, the entry over a deleted file, 0266-R2-8), each its red case.
R72="$WORK/remove-record-0271"; mkdir -p "$R72"
r72_refresh() { R71_RC=0; R71_OUT="$(cd "$R72" && r71_env bash "$ROOT/scripts/refresh-instance.sh" "$@" 2>&1 </dev/null)" || R71_RC=$?; }
r72_edit() { # r72_edit <instance> <path to spare or "">: every file the record names edited but the one spared, committed
  local p
  while IFS= read -r p; do
    [[ -n "$p" && "$p" != "$2" && -f "$1/$p" ]] || continue
    case "$p" in *.json) jq '. + {"mine": 1}' "$1/$p" > "$1/$p.t" && cat "$1/$p.t" > "$1/$p" && rm -f -- "$1/$p.t" ;; *) printf '\n# mine\n' >> "$1/$p" ;; esac
  done < <(jq -r '.files | keys[]' "$1/.claude/stamp-record.json")
  r71_commit "$1" "edited"
}
R72_GONE_LINE='the stamp record: .claude/stamp-record.json is not here'
if r71_base "$R72/base"; then
  R71_BAD=""
  cp -R "$R72/base" "$R72/all"; r72_edit "$R72/all" ""
  r71_run - --yes "$R72/all"; r71_commit "$R72/all" "the remove"
  [[ "$R71_RC" -eq 0 ]] || R71_BAD="[the remove did not finish: rc $R71_RC]"
  [[ -f "$R72/all/.claude/stamp-record.json" ]] || R71_BAD="$R71_BAD [the remove that took no file the record names took the record; rc $R71_RC]"
  r72_refresh "$R72/all"; [[ "$R71_OUT" != *"$R72_GONE_LINE"* ]] || R71_BAD="$R71_BAD [after a remove that took only the record, the upgrade says it was deleted by hand]"
  r71_is "0271 V:L28 a: a remove that takes no file the record names keeps the record, and the next upgrade says no hand deleted it" "$R71_BAD"
  R71_BAD=""
  cp -R "$R72/base" "$R72/one"; r72_edit "$R72/one" AGENTS.md
  r71_run - --yes "$R72/one"; r71_commit "$R72/one" "the remove"
  [[ ! -e "$R72/one/AGENTS.md" ]] || R71_BAD="[the fixture: AGENTS.md was not taken; rc $R71_RC]"
  r72_refresh "$R72/one"; ! grep -q 'git checkout .*stamp-record.json' <<< "$R71_OUT" || R71_BAD="$R71_BAD [after a remove that took a file and the record, the upgrade gives the command that restores the record]"
  cp -R "$R72/base" "$R72/hand"; git -C "$R72/hand" rm -q .claude/stamp-record.json; r71_commit "$R72/hand" "by hand"; r72_refresh "$R72/hand"
  grep -q 'git checkout .*stamp-record.json' <<< "$R71_OUT" || R71_BAD="$R71_BAD [after a record deleted by hand, no command restores it]"
  r71_is "0271 V:L28 b: the upgrade gives the command that restores the record where a hand deleted it, and not after a remove that took it with a file it names" "$R71_BAD"
  R71_BAD=""
  git clone -q "$R72/base" "$R72/lf" 2>/dev/null && git clone -q -c core.autocrlf=true "$R72/base" "$R72/crlf" 2>/dev/null \
    || R71_BAD="[the two clones were not made]"
  for R72_C in lf crlf; do git -C "$R72/$R72_C" config user.email "c-$R72_C@x.test"; git -C "$R72/$R72_C" config user.name "c $R72_C"; done
  r71_run - --dry-run "$R72/lf"; R72_LF="$(r71_planned "$R71_OUT")"
  r71_run - --dry-run "$R72/crlf"; R72_CR="$(r71_planned "$R71_OUT")"
  [[ -n "$R72_LF" && "$R72_LF" == "$R72_CR" ]] || R71_BAD="$R71_BAD [under core.autocrlf the plan takes $(grep -c . <<< "$R72_CR") files, where the plain clone takes $(grep -c . <<< "$R72_LF")]"
  r71_is "0271 V:L108: an untouched clone under core.autocrlf=true plans what a plain clone plans" "$R71_BAD"
  R71_BAD=""; R72_P=.claude/hooks/scope-hook.sh
  cp -R "$R72/base" "$R72/i1"; R72_OLD="$(printf 'an older release\n' | git hash-object --stdin)"
  jq --arg p "$R72_P" --arg b "$R72_OLD" '.files[$p] = $b' "$R72/i1/.claude/stamp-record.json" > "$R72/i1.j" && cat "$R72/i1.j" > "$R72/i1/.claude/stamp-record.json"
  git -C "$R72/i1" rm -q -- "$R72_P"; r71_commit "$R72/i1" "an older entry, the file deleted by a person"
  r72_refresh --apply "$R72/i1"
  [[ -f "$R72/i1/$R72_P" ]] || R71_BAD="[the upgrade did not deliver the file again; rc $R71_RC]"
  [[ "$(jq -r --arg p "$R72_P" '.files[$p]' "$R72/i1/.claude/stamp-record.json")" == "$(git hash-object --no-filters -- "$R72/i1/$R72_P" 2>/dev/null)" ]] \
    || R71_BAD="$R71_BAD [the record still names the old bytes of a file the upgrade delivered again]"
  r71_is "0271 I1: a file an upgrade delivers where a person deleted it is recorded with the bytes delivered" "$R71_BAD"
  R71_BAD=""
  if s36_add "$R72/i1f"; then
    for R72_P in .claude/hooks/forge-check.sh .github/workflows/setlist-forge-check.yml; do
      jq --arg p "$R72_P" --arg b "$R72_OLD" '.files[$p] = $b' "$R72/i1f/.claude/stamp-record.json" > "$R72/i1f.j" && cat "$R72/i1f.j" > "$R72/i1f/.claude/stamp-record.json"
      git -C "$R72/i1f" rm -q -- "$R72_P"; r71_commit "$R72/i1f" "an older entry, the file deleted by a person"
      r72_refresh --apply "$R72/i1f"; r71_commit "$R72/i1f" upgrade
      [[ -f "$R72/i1f/$R72_P" && "$(jq -r --arg p "$R72_P" '.files[$p]' "$R72/i1f/.claude/stamp-record.json")" == "$(git hash-object --no-filters -- "$R72/i1f/$R72_P" 2>/dev/null)" ]] \
        || R71_BAD="$R71_BAD [$R72_P: delivered again with the old entry kept; rc $R71_RC]"
    done
  else R71_BAD="[the forge add fixture]"; fi
  r71_is "0271 I1 forge: a file of the forge check an upgrade delivers where a person deleted it is recorded with the bytes delivered" "$R71_BAD"
else bad "0271 record rows: fixture" "$(tail -1 "$R72/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi
R71_BAD=""
if rm_retro "$R72/r28" ""; then
  git -C "$R72/r28" config --unset core.hooksPath; git -C "$R72/r28" config --unset merge.ff
  git -C "$R72/r28" rm -rq .githooks .claude/stamp-record.json; r71_commit "$R72/r28" "taken out by hand"
  mkdir -p "$R72/r28/.hooks"; printf '#!/bin/sh\nexit 0\n' > "$R72/r28/.hooks/pre-commit"; chmod +x "$R72/r28/.hooks/pre-commit"
  git -C "$R72/r28" config core.hooksPath .hooks; git -C "$R72/r28" config merge.ff true; r71_commit "$R72/r28" own
  R72_RC=0; bash "$ROOT/scripts/stamp.sh" "$R72/r28.answers" "$R72/r28" > "$R72/r28.stamp2.log" 2>&1 </dev/null || R72_RC=$?; r71_commit "$R72/r28" again
  [[ "$R72_RC" -eq 0 && "$(git -C "$R72/r28" config --local --get core.hooksPath)" == .githooks ]] || R71_BAD="[the second stamp did not arm the clone: rc $R72_RC, $(tail -1 "$R72/r28.stamp2.log" | cut -c1-120)]"
  # 5: the second stamp names the files it wrote, so those the first left here stay, each named (spec 0290)
  r71_run - --yes "$R72/r28"; [[ "$R71_RC" -eq 5 ]] || R71_BAD="$R71_BAD [the remove did not finish: rc $R71_RC]"
  [[ "$(git -C "$R72/r28" config --local --get core.hooksPath)" == .hooks && "$(git -C "$R72/r28" config --local --get merge.ff)" == true ]] \
    || R71_BAD="$R71_BAD [the repository's own settings are gone: hooksPath [$(git -C "$R72/r28" config --local --get core.hooksPath)] merge.ff [$(git -C "$R72/r28" config --local --get merge.ff)]; rc $R71_RC]"
  r71_is "0271 R2-8: a stamp over the keys a removal by hand left records the settings as they stand, so the next remove restores the repository's own" "$R71_BAD"
else bad "0271 R2-8: fixture" "$(tail -1 "$R72/r28.stamp.log" 2>/dev/null | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END remove-record-0271

# >>> SHARD-BEGIN remove-plan-check-0271 tier=push cost=24
if shard_region remove-plan-check-0271; then
# THE CHECK OF THE PLAN, PROVED BY BREAKS PLANTED IN A COPY OF THE SCRIPT (spec 0271, criterion 9). Each break is run
# twice: in a copy with the check, which must refuse by its code with the instance as it stood, and in a copy with the
# check taken out, which must answer over a plan that differs from what it takes, so the refusal is the check's.
R73="$WORK/remove-plan-check-0271"; mkdir -p "$R73"
r73_plant() { # r73_plant <tree> <old text> <new text> [<old text> <new text>]: a copy of the plugin tree with the remove changed so
  local f="$1/scripts/unstamp.sh"
  rm_tree "$1" || return 1; shift
  while [[ $# -ge 2 ]]; do # awk reads the texts from its environment, so no escape in them is read; a pattern substitution on the whole file was minutes under bash 3.2
    R73_O="$1" R73_N="$2" awk 'BEGIN { o = ENVIRON["R73_O"]; n = ENVIRON["R73_N"] } !done && (i = index($0, o)) { $0 = substr($0, 1, i - 1) n substr($0, i + length(o)); done = 1 } { print } END { exit !done }' "$f" > "$f.p" \
      || { R71_BAD="$R71_BAD [the plant did not apply: ${1:0:60}]"; return 1; }
    cat "$f.p" > "$f"; shift 2
  done
}
R73_CHECK='plan_agree "$PLAN" || die'
R73_RM='  section "$H_RM" "$rw"'
R73_CH='  section "$H_L, changed since the stamp:" "$LEFT_CHANGED"'
R73_RL='  if [[ "$1" == plan ]]; then section "The record:" "$REC_LINE"'
if r71_base "$R73/base"; then
  cp -R "$R73/base" "$R73/kept-all"
  while IFS= read -r R73_P; do
    [[ -n "$R73_P" && -f "$R73/kept-all/$R73_P" ]] || continue
    case "$R73_P" in *.json) jq '. + {"mine": 1}' "$R73/kept-all/$R73_P" > "$R73/k.t" && cat "$R73/k.t" > "$R73/kept-all/$R73_P" ;; *) printf '\n# mine\n' >> "$R73/kept-all/$R73_P" ;; esac
  done < <(jq -r '.files | keys[]' "$R73/base/.claude/stamp-record.json"); r71_commit "$R73/kept-all" edited
  r71_plain "$R73/base" "$R73/p-base"; R73_PB="$R71_PLAIN"
  R73_FIRST="$(rm_section "$(cd "$R73" && r71_env bash "$ROOT/scripts/unstamp.sh" --dry-run "$R73/base" 2>&1 </dev/null)" 'Will remove, unchanged since the stamp:' | head -n 1)"; R73_FIRST="${R73_FIRST%% (*}"
  r73_case() { # r73_case <name> <fixture> <wanted in the refusal> <old> <new> [<old> <new>]
    local n="$1" fx="$2" w="$3"; shift 3; R71_BAD=""
    r73_plant "$R73/t-$n" "$@" && r73_plant "$R73/u-$n" "$@" "$R73_CHECK" 'true || die' || { r71_is "0271 plan check $n" "$R71_BAD"; return 0; }
    r71_prep "$fx" "$R73/a-$n"; R71_TREE="$R73/t-$n" r71_run - --yes "$R73/a-$n"
    [[ "$R71_RC" -eq 1 && "$R71_OUT" == *"[ST-PLAN-MISMATCH]"* ]] || R71_BAD="$R71_BAD [with the check: wanted the refusal, got rc $R71_RC]"
    grep '\[ST-PLAN-MISMATCH\]' <<< "$R71_OUT" | grep -qF -- "$w" || R71_BAD="$R71_BAD [the refusal does not name $w]"
    [[ "$(r71_snap "$R73/a-$n")" == "$R71_SNAP" ]] || R71_BAD="$R71_BAD [with the check: the instance moved]"
    r71_prep "$fx" "$R73/b-$n"; R71_TREE="$R73/u-$n" r71_run - --yes "$R73/b-$n"
    R73_INV="$R71_BAD"; r71_inv "$R73/b-$n" without "$R73_PB"
    if [[ "$R71_BAD" == "$R73_INV" && ! ( "$n" == record && -e "$R73/b-$n/.claude/stamp-record.json" && "$R71_OUT" == *"will be removed last."* ) ]]; then
      R71_BAD="$R71_BAD [without the check the planted plan was answered and nothing differed: the plant proves nothing]"
    else R71_BAD="$R73_INV"; fi
    r71_is "0271 plan check $n: a plan that differs from what the remove takes refuses by name, and without the check it is answered" "$R71_BAD"
  }
  r73_case "line-dropped" "$R73/base" "$R73_FIRST" "$R73_RM" '  section "$H_RM" "${rw#*$'"'"'\n'"'"'}"'
  r73_case "line-added" "$R73/base" "docs/n.md" "$R73_RM" '  section "$H_RM" "${rw}docs/n.md"$'"'"'\n'"'"''
  r73_case "wrong-heading" "$R73/base" "$R73_FIRST" "$R73_RM" '  section "$H_RM" "${rw#*$'"'"'\n'"'"'}"' \
    "$R73_CH" '  section "$H_L, changed since the stamp:" "$LEFT_CHANGED${rw%%$'"'"'\n'"'"'*}"$'"'"'\n'"'"''
  r73_case "setting-dropped" "$R73/base" "core.hooksPath" '  section "$H_R:" "$sp"' '  section "$H_R:" "${sp#*$'"'"'\n'"'"'}"'
  r73_case "record" "$R73/kept-all" ".claude/stamp-record.json" "$R73_RL" '  if [[ "$1" == plan ]]; then section "The record:" "$REC will be removed last."'
else bad "0271 plan check: fixture" "$(tail -1 "$R73/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END remove-plan-check-0271

# >>> SHARD-BEGIN remove-changed-0285 tier=push cost=60
if shard_region remove-changed-0285; then
# WHAT CHANGED SINCE THE PLAN (spec 0285, the first leg's F1 and F5). The question waits as long as the person leaves it,
# so an editor or a second session can write in that time: a file that no longer holds the bytes the plan read stays,
# named, with what it runs, and the remove ends at 4 with its record. The break each case catches is named at it.
R85="$WORK/remove-changed-0285"; mkdir -p "$R85"
r85_ask() { # r85_ask <instance> <command run in it while the question waits, or :> -> R71_RC, R71_OUT
  local o="$1.ask" i=0; : > "$o"; R71_RC=0
  { until grep -q 'Type yes' "$o"; do i=$((i + 1)); [[ "$i" -lt 900 ]] || exit 0; sleep 0.1; done; ( cd "$1" && eval "$2" ) >/dev/null 2>&1; echo yes; } \
    | ( cd "$R85" && r71_env bash "$ROOT/scripts/unstamp.sh" "$1" > "$o" 2>&1; exit "$?" ) || R71_RC=$?
  R71_OUT="$(cat "$o")"
}
r85_left() { # r85_left <label> <instance> <path> <text it must hold>: the file stands with the text and the result names it as not removed
  grep -qF -- "$4" "$2/$3" 2>/dev/null || R71_BAD="$R71_BAD [$1: $3 lost what was written into it]"
  grep -qF -- "$3: " <<< "$(rm_section "$R71_OUT" 'Failed:')" || R71_BAD="$R71_BAD [$1: the result does not name $3]"
}
r85_open() { # r85_open <label> <instance>: the run ended at 4 with the config and the record in place
  [[ "$R71_RC" -eq 4 ]] || R71_BAD="$R71_BAD [$1: wanted exit 4, got $R71_RC]"
  [[ -e "$2/.claude/sdd.json" && -e "$2/.claude/stamp-record.json" ]] || R71_BAD="$R71_BAD [$1: the config or the record is gone]"
}
if r71_base "$R85/base"; then
  # Catches: an apply that takes the plan's list with no second reading (F1).
  R71_BAD=""; cp -R "$R85/base" "$R85/ctl"; r85_ask "$R85/ctl" :
  [[ "$R71_RC" -eq 0 && ! -e "$R85/ctl/AGENTS.md" && ! -e "$R85/ctl/.githooks" ]] || R71_BAD="[the control, nothing written while the question waits: rc $R71_RC]"
  cp -R "$R85/base" "$R85/a"; r85_ask "$R85/a" 'echo "my edit" >> AGENTS.md; echo "# my edit" >> .githooks/pre-commit; echo "# my edit" >> .githooks/pre-push'
  r85_left edited "$R85/a" AGENTS.md "my edit"; r85_left edited "$R85/a" .githooks/pre-commit "# my edit"; r85_open edited "$R85/a"
  [[ ! -e "$R85/a/CLAUDE.md" ]] || R71_BAD="$R71_BAD [a file nobody changed stayed]"
  r71_is "0285 remove a: a file changed while the question waits stays with the change, named, the run ends at 4, and the rest goes" "$R71_BAD"
  # Catches: a hook that stays because it changed, with the library or the audit it runs taken from under it, or git
  # told to stop running it.
  R71_BAD=""; [[ -e "$R85/a/.githooks/setlist-hook-lib.sh" && -e "$R85/a/.claude/hooks/trunk-audit.sh" ]] || R71_BAD="[the library or the audit a changed hook runs is gone]"
  [[ "$(git -C "$R85/a" config --local --get core.hooksPath)" == .githooks ]] && grep -q '^core\.hooksPath: left as it is' <<< "$(rm_section "$R71_OUT" 'Failed:')" || R71_BAD="$R71_BAD [core.hooksPath was written beside a changed hook, or not named]"
  [[ -z "$(rm_section "$(sed -n '/^unstamp.sh: the result/,$p' <<< "$R71_OUT")" 'The two settings:')" ]] || R71_BAD="$R71_BAD [the result says a setting was written that was not]"
  grep -q '^\.githooks/setlist-hook-lib\.sh (still run by \.githooks/pre-commit, which stays)$' <<< "$(rm_section "$(sed -n '/^unstamp.sh: the result/,$p' <<< "$R71_OUT")" 'Left, still run by')" || R71_BAD="$R71_BAD [the library is not named as still run]"
  r71_run - --yes "$R85/a"; [[ "$R71_RC" -eq 0 && -z "$(git -C "$R85/a" config --local --get core.hooksPath)" ]] && grep -q 'my edit' "$R85/a/AGENTS.md" && grep -q 'my edit' "$R85/a/.githooks/pre-commit" || R71_BAD="$R71_BAD [the run again: rc $R71_RC, an edit is gone, or the setting stays]"
  r71_is "0285 remove b: what a changed hook runs stays with it, and the run again ends at 0 with both changes kept" "$R71_BAD"
  # Catches: a second reading that follows a link, or that reads the config apart from the other files.
  R71_BAD=""; cp -R "$R85/base" "$R85/c"; r85_ask "$R85/c" 'cp AGENTS.md docs/same.md; rm -f AGENTS.md; ln -s docs/same.md AGENTS.md; printf "\n" >> .claude/sdd.json'
  if [[ -L "$R85/c/AGENTS.md" || ! -e "$R85/c/AGENTS.md" ]]; then
    [[ -L "$R85/c/AGENTS.md" ]] || R71_BAD="[the link put in the place of AGENTS.md was removed]"
    r85_left linked "$R85/c" .claude/sdd.json trunk; r85_open linked "$R85/c"
    r71_is "0285 remove c: a link put in the place of a file, and a config changed while the question waits, both stay" "$R71_BAD"
  else skip "0285 remove c: a link put in the place of a file (this host makes no links)"; fi
  # Catches: a setting or the record written or removed over what another session put there while the question waited.
  R71_BAD=""; cp -R "$R85/base" "$R85/g"; r85_ask "$R85/g" 'git config core.hooksPath .husky'
  [[ "$(git -C "$R85/g" config --local --get core.hooksPath)" == .husky ]] || R71_BAD="[the setting written while the question waited is gone]"
  grep -q '^core\.hooksPath: it changed' <<< "$(rm_section "$R71_OUT" 'Failed:')" || R71_BAD="$R71_BAD [the result does not name core.hooksPath]"; r85_open setting "$R85/g"
  cp -R "$R85/base" "$R85/g2"; r85_ask "$R85/g2" 'printf "\n" >> .claude/stamp-record.json'
  r85_left record "$R85/g2" .claude/stamp-record.json files; r85_open record "$R85/g2"
  r71_is "0285 remove g: a setting and a record changed while the question waits stay as they are, named, and the config with them" "$R71_BAD"
  # Catches: one reading before the first removal and none beside each: the first rm writes into the last file of the plan.
  R71_BAD=""; cp -R "$R85/base" "$R85/d"; mkdir -p "$R85/s-rm"
  R85_L="$(r71_run - --dry-run "$R85/d"; rm_section "$R71_OUT" 'Will remove, unchanged' | grep -v -e '^\.claude/sdd\.json' -e '^\.claude/stamp-record' | tail -n 1)"; R85_L="${R85_L%% (*}"
  printf '#!/bin/bash\n[ -e %q ] || { : > %q; echo "my late edit" >> %q; }\nexec %q "$@"\n' "$R85/s-rm/hit" "$R85/s-rm/hit" "$R85/d/$R85_L" "$(command -v rm)" > "$R85/s-rm/rm"; chmod +x "$R85/s-rm/rm"
  r71_run "$R85/s-rm" --yes "$R85/d"; [[ -e "$R85/s-rm/hit" && -n "$R85_L" ]] || R71_BAD="[the fault met no call]"
  r85_left late "$R85/d" "$R85_L" "my late edit"; r85_open late "$R85/d"
  r71_is "0285 remove d: a file changed after the first removal is read again just before its own, and stays" "$R71_BAD"
  # Catches: a hook that comes while the question waits, left without the library it runs.
  R71_BAD=""; cp -R "$R85/base" "$R85/i"; r85_ask "$R85/i" 'cp .githooks/pre-commit .githooks/commit-msg'
  [[ -e "$R85/i/.githooks/commit-msg" && -e "$R85/i/.githooks/setlist-hook-lib.sh" ]] || R71_BAD="[the new hook or the library it runs is gone]"; r85_open came "$R85/i"
  r71_is "0285 remove i: a hook put in place while the question waits keeps the library it runs, and the run ends at 4" "$R71_BAD"
  # Catches: a hook, or the config, that changes after the first removal, taken all the same or left without what it runs.
  R71_BAD=""
  s36_add "$R85/forge" >/dev/null 2>&1 || R71_BAD="[the forge fixture]"
  for R85_L in .githooks/pre-push .claude/sdd.json .claude/stamp-record.json .github/workflows/setlist-forge-check.yml .claude/hooks/forge-check.sh; do
    R85_T="$R85/h-${R85_L##*/}"; R85_P="$R85/base"; case "$R85_L" in *forge-check*) R85_P="$R85/forge" ;; esac; cp -R "$R85_P" "$R85_T"; mkdir -p "$R85_T.s"
    printf 'm\n' > "$R85_T/.git/setlist-served-model" # goes before every file of the plan, so the first rm stands before each of them
    printf '#!/bin/bash\n[ -e %q ] || { : > %q; echo "# my late edit" >> %q; }\nexec %q "$@"\n' "$R85_T.s/hit" "$R85_T.s/hit" "$R85_T/$R85_L" "$(command -v rm)" > "$R85_T.s/rm"; chmod +x "$R85_T.s/rm"
    r71_run "$R85_T.s" --yes "$R85_T"; [[ -e "$R85_T.s/hit" ]] || R71_BAD="$R71_BAD [$R85_L: the fault met no call]"
    r85_left "late $R85_L" "$R85_T" "$R85_L" "my late edit"; r85_open "late $R85_L" "$R85_T"
  done
  [[ -e "$R85/h-pre-push/.claude/hooks/trunk-audit.sh" && -e "$R85/h-pre-push/.githooks/setlist-hook-lib.sh" ]] || R71_BAD="$R71_BAD [what the late hook runs is gone]"
  [[ -e "$R85/h-setlist-forge-check.yml/.claude/hooks/forge-check.sh" && -e "$R85/h-forge-check.sh/.githooks/setlist-hook-lib.sh" ]] || R71_BAD="$R71_BAD [what the late workflow or the late check runs is gone]"
  r71_is "0285 remove h: a hook, the workflow, the check, the config and the record that change after the first removal stay, each with what it runs" "$R71_BAD"
  # Catches: a second reading git did not give, taken as unchanged, or called a change.
  R71_BAD=""; r71_prep "$R85/base" "$R85/e"; r71_shim "$R85/s-git" git empty "@nth:2@/e/AGENTS.md"
  r71_run "$R85/s-git" --yes "$R85/e"; [[ -e "$R85/s-git/git.hit" ]] || R71_BAD="[the git fault met no call]"
  [[ -e "$R85/e/AGENTS.md" ]] || R71_BAD="$R71_BAD [a file git did not read again was taken]"
  grep -q '^AGENTS\.md: git could not read it again' <<< "$(rm_section "$R71_OUT" 'Failed:')" || R71_BAD="$R71_BAD [the result does not say git could not read it]"; r85_open unread "$R85/e"
  r71_is "0285 remove e: a file git cannot read a second time stays, said as unread and not as changed" "$R71_BAD"
  # Catches: a listing find did not give, sent to git and jq (F5). The PATH holds every tool of the run but find.
  R71_BAD=""; mkdir -p "$R85/nofind"
  for R85_T in bash sh sed awk head tail cut dirname basename cat sort uniq date mktemp rm mv cp mkdir ls wc env readlink ps sleep kill diff cmp tee od expr id uname true false test ln chmod touch shasum sha256sum comm paste rmdir git jq tr grep stat lsof; do
    R85_P="$(type -P "$R85_T")" || continue; ln -s "$R85_P" "$R85/nofind/$R85_T" 2>/dev/null
  done
  if [[ -L "$R85/nofind/git" ]]; then
    cp -R "$R85/base" "$R85/f"; R71_RC=0; R71_OUT="$(cd "$R85" && PATH="$R85/nofind" r71_env bash "$ROOT/scripts/unstamp.sh" --yes "$R85/f" 2>&1 </dev/null)" || R71_RC=$?
    r85_open "no find" "$R85/f"; R85_T="$(tail -n 1 <<< "$R71_OUT")"
    [[ "$R85_T" == *"Run find "* && "$R85_T" != *"git --version"* ]] || R71_BAD="$R71_BAD [the last line does not send the person to find: ${R85_T:0:200}]"
    grep -q 'find could not list' <<< "$(rm_section "$R71_OUT" 'Will leave, could not be read:')" || R71_BAD="$R71_BAD [no line of the plan names find]"
    r71_is "0285 remove f: with no find the remove names find, and does not send the person to git and jq" "$R71_BAD"
  else skip "0285 remove f: with no find the remove names find (this host makes no links)"; fi
else bad "0285 remove: fixture" "$(tail -1 "$R85/base.stamp.log" 2>/dev/null | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END remove-changed-0285
