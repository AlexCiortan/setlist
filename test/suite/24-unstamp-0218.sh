# Shard 24: unstamp (spec 0218). Sourced by test/run-tests.sh.
#
# =============================================================================
# UNSTAMP (spec 0218, plan row 18, R15). scripts/unstamp.sh reverses what
# scripts/stamp.sh did: the stamped files removed where unchanged since the stamp,
# every other one named and left, specs/ and the status record left, the two
# settings restored where this clone recorded them, and nothing outside the
# instance touched. Every instance here is built from the real stamp. Every run of
# the script clears CLAUDECODE and CLAUDE_PID, because the suite may itself run
# inside a Claude Code session and the script refuses an apply there (decision 5);
# the case that measures that refusal sets them on purpose.
# =============================================================================

# Helpers, defined outside every region so a region skipped by the independence
# run takes nothing another region needs with it.
us_answers() { # us_answers <file> <mode> : the answers for a bash project
  printf 'project_name=Unstamp\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=%s\n' "$2" > "$1"
}
us_repo() { # us_repo <dir> : an empty repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; } || return 1
  git -C "$1" config user.email u@x.test && git -C "$1" config user.name u
}
us_stamp() { # us_stamp <dir> <mode> : the real stamp, its log beside the dir
  us_answers "$1.answers" "$2"
  bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" > "$1.stamp.log" 2>&1
}
us_run() { # us_run <args>... : the script, outside any Claude Code session
  env -u CLAUDECODE -u CLAUDE_PID bash "$ROOT/scripts/unstamp.sh" "$@"
}
us_tree() { # us_tree <dir> : every path below <dir> but .git, with its blob id (files) or a slash (directories)
  ( cd "$1" && find . -path ./.git -prune -o -print | LC_ALL=C sort | while IFS= read -r f; do
      [[ "$f" == . || "$f" == ./.git ]] && continue
      if [[ -L "$f" ]]; then printf '%s -> %s\n' "$f" "$(readlink "$f")"
      elif [[ -d "$f" ]]; then printf '%s/\n' "$f"
      else printf '%s %s\n' "$f" "$(git hash-object --no-filters -- "$f")"; fi
    done )
}
us_config() { # us_config <dir> : the local settings unstamp may move, one per line
  git -C "$1" config --local --list 2>/dev/null | grep -iE '^(core\.hookspath|merge\.ff|setlist-stamp\.)' | LC_ALL=C sort
}
us_git() { # us_git <dir> : HEAD and the index, which unstamp never moves (it never commits and never stages)
  printf 'HEAD %s\n' "$(git -C "$1" rev-parse -q --verify HEAD 2>/dev/null)"
  git -C "$1" ls-files -s 2>/dev/null
}

# >>> SHARD-BEGIN unstamp-0218 cost=1
if shard_region unstamp-0218; then

US="$WORK/unstamp-0218"
mkdir -p "$US"

# r1: a stamped instance, unstamped: the stamped files that are unchanged are gone.
if us_repo "$US/r1" && us_stamp "$US/r1" new; then
  US_OUT="$(us_run --yes "$US/r1" 2>&1)"; US_RC=$?
  # The session hook layer too (spec 0220, fix round 3, the leg's F3): settings.json and the bypass deny.
  if [[ "$US_RC" -eq 0 && ! -e "$US/r1/AGENTS.md" && ! -e "$US/r1/.githooks/pre-push" && ! -e "$US/r1/.claude/stamp-record.json" && -f "$US/r1/specs/STATUS.md" ]] \
     && [[ ! -e "$US/r1/.claude/settings.json" && ! -e "$US/r1/.claude/hooks/bypass-deny.sh" ]]; then
    ok "0218 unstamp r1: the stamped files unchanged since the stamp are removed (.claude/settings.json and the bypass deny among them), the record last, and specs/ stays"
  else
    bad "0218 unstamp r1: the stamped files unchanged since the stamp are removed (.claude/settings.json and the bypass deny among them), the record last, and specs/ stays" "rc=$US_RC: $(printf '%s' "$US_OUT" | tail -3 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0218 unstamp r1: fixture" "the stamp did not run: $(tail -2 "$US/r1.stamp.log" 2>/dev/null | tr '\n' ' ')"; fi

# r2: the refusal. .claude/ is a symlink to a directory outside the instance: the
# script refuses the whole run, exit 1, and nothing inside or outside moves.
if us_repo "$US/r2/inst" && us_stamp "$US/r2/inst" new; then
  mkdir -p "$US/r2/outside" && mv "$US/r2/inst/.claude" "$US/r2/outside/claude" && ln -s ../outside/claude "$US/r2/inst/.claude"
  US_OUTSIDE_BEFORE="$(us_tree "$US/r2/outside")"; US_INST_BEFORE="$(us_tree "$US/r2/inst")"
  # A FIXTURE THAT CANNOT EXIST HERE (spec 0220, fix round 2, the x64 readings of 2cc9f44c and 879614c8): under MSYS
  # or Cygwin without native symlinks `ln -s` copies the target, so .claude is a real directory and there is no
  # symlink for the script to refuse. The case is skipped by name there (0168's shape); the script's bytes stand.
  case "${OSTYPE:-}" in msys*|cygwin*) [[ -L "$US/r2/inst/.claude" ]] || US_R2_SKIP=1 ;; esac
  if [[ "${US_R2_SKIP:-0}" -eq 1 ]]; then
    skip "0218 unstamp r2: SKIPPED BY NAME, MSYS copies a symlink, so this host cannot build a directory that is a symlink out of the instance"
  else
  US_OUT="$(us_run --yes "$US/r2/inst" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 1 ]] && grep -q 'symlink' <<< "$US_OUT" && grep -q 'Nothing has been changed' <<< "$US_OUT" \
     && [[ "$(us_tree "$US/r2/outside")" == "$US_OUTSIDE_BEFORE" && "$(us_tree "$US/r2/inst")" == "$US_INST_BEFORE" ]]; then
    ok "0218 unstamp r2: a path whose directory is a symlink out of the instance refuses the run by name, exit 1, nothing inside or outside moved"
  else
    bad "0218 unstamp r2: a path whose directory is a symlink out of the instance refuses the run by name, exit 1, nothing inside or outside moved" "rc=$US_RC: $(printf '%s' "$US_OUT" | head -3 | tr '\n' ' ' | cut -c1-240)"
  fi
  fi
else bad "0218 unstamp r2: fixture" "the stamp did not run"; fi

# r3: a stamped file the user changed is named and left.
if us_repo "$US/r3" && us_stamp "$US/r3" new; then
  printf 'our own rule\n' >> "$US/r3/CLAUDE.md"; US_B="$(git hash-object --no-filters -- "$US/r3/CLAUDE.md")"
  US_OUT="$(us_run --yes "$US/r3" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && -f "$US/r3/CLAUDE.md" && "$(git hash-object --no-filters -- "$US/r3/CLAUDE.md")" == "$US_B" ]] \
     && sed -n '/^Left, changed since the stamp:/,/^[A-Z]/p' <<< "$US_OUT" | grep -qx '  CLAUDE.md'; then
    ok "0218 unstamp r3: a stamped file changed since the stamp is left byte for byte and named under \"changed since the stamp\""
  else
    bad "0218 unstamp r3: a stamped file changed since the stamp is left byte for byte and named under \"changed since the stamp\"" "rc=$US_RC: $(printf '%s' "$US_OUT" | grep -A2 'changed since' | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0218 unstamp r3: fixture" "the stamp did not run"; fi

# r4: the confirmation. With no flag the plan is printed and "yes" is asked for; EOF
# is not yes: exit 3, the tree and the settings as they were.
if us_repo "$US/r4" && us_stamp "$US/r4" new; then
  US_BEFORE="$(us_tree "$US/r4")"; US_CFG="$(us_config "$US/r4")"
  US_OUT="$(us_run "$US/r4" 2>&1 < /dev/null)"; US_RC=$?
  if [[ "$US_RC" -eq 3 ]] && grep -q '^Will remove, unchanged since the stamp:' <<< "$US_OUT" && grep -q 'not confirmed. Nothing has been changed' <<< "$US_OUT" \
     && [[ "$(us_tree "$US/r4")" == "$US_BEFORE" && "$(us_config "$US/r4")" == "$US_CFG" ]]; then
    ok "0218 unstamp r4: without --yes the plan is printed and EOF at the confirmation exits 3 with nothing changed"
  else
    bad "0218 unstamp r4: without --yes the plan is printed and EOF at the confirmation exits 3 with nothing changed" "rc=$US_RC: $(printf '%s' "$US_OUT" | tail -2 | tr '\n' ' ' | cut -c1-240)"
  fi
  # The settings too (spec 0220, fix round 16, the eleventh leg's F1): a dry run that unset merge.ff passed
  # while this compared the tree alone.
  US_OUT="$(us_run --dry-run "$US/r4" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 ]] && grep -q 'dry run; nothing has been changed' <<< "$US_OUT" && [[ "$(us_tree "$US/r4")" == "$US_BEFORE" && "$(us_config "$US/r4")" == "$US_CFG" ]]; then
    ok "0218 unstamp r4: --dry-run prints the plan and exits 0 with nothing changed, the tree and the settings"
  else
    bad "0218 unstamp r4: --dry-run prints the plan and exits 0 with nothing changed, the tree and the settings" "rc=$US_RC cfg-before=[$(tr '\n' ' ' <<< "$US_CFG")] cfg-after=[$(us_config "$US/r4" | tr '\n' ' ')]"
  fi
else bad "0218 unstamp r4: fixture" "the stamp did not run"; fi

# c1 to c3: the couplings (E5). A kept file that still names a removable one keeps
# it, and the result names the pair with the reason.
us_coupling() { # us_coupling <case> <kept file> <partner>...
  local c="$1" k="$2" p miss="" out rc
  shift 2
  us_repo "$US/$c" && us_stamp "$US/$c" new || { bad "0218 unstamp $c: fixture" "the stamp did not run"; return 0; }
  printf '\n' >> "$US/$c/$k"
  out="$(us_run --yes "$US/$c" 2>&1)"; rc=$?
  for p in "$@"; do
    [[ -f "$US/$c/$p" ]] || miss="$miss $p:removed"
    grep -qxF -- "  $p (still run by $k, which stays)" <<< "$out" || miss="$miss $p:unnamed"
  done
  if [[ "$rc" -eq 0 && -z "$miss" && -f "$US/$c/$k" ]]; then
    ok "0218 unstamp $c: a kept $k keeps what it runs ($*), each named with the reason"
  else
    bad "0218 unstamp $c: a kept $k keeps what it runs ($*), each named with the reason" "rc=$rc:$miss"
  fi
}
us_coupling c1 .claude/settings.json .claude/hooks/bypass-deny.sh .claude/hooks/scope-hook.sh .claude/hooks/regrounding-hook.sh .claude/hooks/stop-hook.sh
if grep -q '"onFailure": "block"' "$US/c1/.claude/settings.json" 2>/dev/null; then
  ok "0218 unstamp c1: the kept settings.json is the one whose bypass deny entry carries onFailure block"
else
  bad "0218 unstamp c1: the kept settings.json is the one whose bypass deny entry carries onFailure block" "no onFailure block in the fixture's settings"
fi
us_coupling c2 .github/workflows/setlist-forge-check.yml .claude/hooks/forge-check.sh
us_coupling c3 .githooks/pre-push .claude/hooks/trunk-audit.sh .githooks/setlist-hook-lib.sh

# c4: THE OTHER DIRECTION (spec 0220, fix round 9, the sixth leg's F5). A kept settings.json that no
# longer names one hook lets that hook go and keeps the three it still runs; c1 to c3 asserted the
# keep direction alone, so a coupling that kept every partner passed them.
if us_repo "$US/c4" && us_stamp "$US/c4" new; then
  jq 'del(.hooks.Stop)' "$US/c4/.claude/settings.json" > "$US/c4/s.new" && mv "$US/c4/s.new" "$US/c4/.claude/settings.json"
  US_OUT="$(us_run --yes "$US/c4" 2>&1)"; US_RC=$?
  US_MISS=""
  [[ ! -e "$US/c4/.claude/hooks/stop-hook.sh" ]] || US_MISS="$US_MISS stop-hook.sh:kept"
  ! grep -qF 'stop-hook.sh (still run by' <<< "$US_OUT" || US_MISS="$US_MISS stop-hook.sh:named-as-run"
  for US_P in scope-hook.sh regrounding-hook.sh bypass-deny.sh; do
    [[ -f "$US/c4/.claude/hooks/$US_P" ]] || US_MISS="$US_MISS $US_P:removed"
  done
  if [[ "$US_RC" -eq 0 && -z "$US_MISS" ]]; then
    ok "0218 unstamp c4: a kept settings.json that no longer names the stop hook lets it go and keeps the three it still runs"
  else
    bad "0218 unstamp c4: a kept settings.json that no longer names the stop hook lets it go and keeps the three it still runs" "rc=$US_RC:$US_MISS"
  fi
else bad "0218 unstamp c4: fixture" "the stamp did not run"; fi

# c5: TO A FIXED POINT (spec 0220, fix round 9, the sixth leg's F7). An edited workflow keeps the forge
# check, and the kept check keeps the audit it runs, the audit its library, and every kept reader the
# configuration; one pass kept the check and removed the rest, and the kept check could only exit 2.
if us_repo "$US/c5" && us_stamp "$US/c5" new; then
  git -C "$US/c5" add -A >/dev/null 2>&1 && git -C "$US/c5" -c core.hooksPath=/dev/null commit -qm stamp >/dev/null 2>&1
  printf '\n# my runner tweak\n' >> "$US/c5/.github/workflows/setlist-forge-check.yml"
  git -C "$US/c5" add -A >/dev/null 2>&1 && git -C "$US/c5" -c core.hooksPath=/dev/null commit -qm tweak >/dev/null 2>&1
  US_OUT="$(us_run --yes "$US/c5" 2>&1)"; US_RC=$?
  US_MISS=""
  for US_P in .claude/hooks/forge-check.sh .claude/hooks/trunk-audit.sh .githooks/setlist-hook-lib.sh .claude/sdd.json; do
    [[ -f "$US/c5/$US_P" ]] || US_MISS="$US_MISS $US_P:removed"
  done
  git -C "$US/c5" checkout -q -b spec/0001-x >/dev/null 2>&1; printf 'y\n' > "$US/c5/f"
  git -C "$US/c5" add f >/dev/null 2>&1; git -C "$US/c5" -c core.hooksPath=/dev/null commit -qm f >/dev/null 2>&1; git -C "$US/c5" checkout -q main >/dev/null 2>&1
  US_FC="$(env -u CLAUDE_PLUGIN_ROOT bash "$US/c5/.claude/hooks/forge-check.sh" --instance "$US/c5" --base main --head spec/0001-x --forge none 2>&1)"; US_FRC=$?
  if [[ "$US_RC" -eq 0 && -z "$US_MISS" && "$US_FC" != *"cannot find trunk-audit.sh"* && "$US_FC" != *"cannot find setlist-hook-lib.sh"* ]]; then
    ok "0218 unstamp c5: an edited workflow keeps the forge check, the audit, the library and the configuration it needs; the kept check finds its tools (rc $US_FRC)"
  else
    bad "0218 unstamp c5: an edited workflow keeps the forge check, the audit, the library and the configuration it needs; the kept check finds its tools" "rc=$US_RC:$US_MISS; forge check rc=$US_FRC: $(grep -E 'could not run|cannot find' <<< "$US_FC" | head -2 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0218 unstamp c5: fixture" "the stamp did not run"; fi

# n1: NO RECORD, NO "SINCE THE STAMP" (spec 0220, fix round 9, the sixth leg's F6). An instance stamped
# before 2.16.0 carries no record, so a verbatim file that differs from this plugin's bytes and from
# every release's (spec 0260, the list) is left under its own heading and never called changed.
if us_repo "$US/n1" && us_stamp "$US/n1" new; then
  rm -f "$US/n1/.claude/stamp-record.json"; git -C "$US/n1" config --local --remove-section setlist-stamp >/dev/null 2>&1
  printf '\n<!-- another release -->\n' >> "$US/n1/setlist.md"
  US_OUT="$(us_run --dry-run "$US/n1" 2>&1)"; US_RC=$?
  US_NP="$(sed -n "/not the bytes of a Setlist release at that path/,/^[^ ]/p" <<< "$US_OUT")"
  US_CH="$(sed -n '/changed since the stamp:/,/^[^ ]/p' <<< "$US_OUT")"
  if [[ "$US_RC" -eq 0 ]] && grep -qxF '  setlist.md' <<< "$US_NP" && ! grep -qxF '  setlist.md' <<< "$US_CH"; then
    ok "0218 unstamp n1: with no record, a verbatim file unequal to the bytes of every release is left as not a release's, never as changed since the stamp"
  else
    bad "0218 unstamp n1: with no record, a verbatim file unequal to the bytes of every release is left as not a release's, never as changed since the stamp" "rc=$US_RC: $(grep -B1 -A1 'setlist.md' <<< "$US_OUT" | head -4 | tr '\n' '|' | cut -c1-240)"
  fi
else bad "0218 unstamp n1: fixture" "the stamp did not run"; fi

# s1: EVERY ACCEPTED ROLE SPELLING ROUND-TRIPS (spec 0220, fix round 9, the sixth leg's F3): what the
# stamp accepts, unstamp can take out; app/. stamped and could never be unstamped.
US_SR_BAD=""
US_SR_I=0
for US_SR in app app/src a..b 'my src' packages/core-x; do
  US_SR_I=$((US_SR_I + 1)); US_SD="$US/s1-$US_SR_I"
  us_repo "$US_SD" && us_answers "$US_SD.answers" new && printf 'src_role=%s\n' "$US_SR" >> "$US_SD.answers"
  if bash "$ROOT/scripts/stamp.sh" "$US_SD.answers" "$US_SD" > "$US_SD.stamp.log" 2>&1; then
    US_OUT="$(us_run --yes "$US_SD" 2>&1)" || US_SR_BAD="$US_SR_BAD [$US_SR]: unstamp rc=$?: $(tail -1 <<< "$US_OUT" | cut -c1-120);"
  else
    US_SR_BAD="$US_SR_BAD [$US_SR]: the stamp refused it;"
  fi
done
if [[ -z "$US_SR_BAD" ]]; then
  ok "0218 unstamp s1: every accepted role spelling (app, app/src, a..b, a space, a dash) stamps and unstamps"
else
  bad "0218 unstamp s1: every accepted role spelling (app, app/src, a..b, a space, a dash) stamps and unstamps" "$US_SR_BAD"
fi

# d5: inside a Claude Code session on the same instance, the apply refuses. The
# script reads CLAUDECODE and the working directory of CLAUDE_PID; a process started
# in the instance stands in for the session. The control: the same session variable
# naming a process outside the instance does not refuse.
if us_repo "$US/d5" && us_stamp "$US/d5" new; then
  ( cd "$US/d5" && exec sleep 30 ) & US_PID=$!
  US_BEFORE="$(us_tree "$US/d5")"
  US_OUT="$(CLAUDECODE=1 CLAUDE_PID="$US_PID" bash "$ROOT/scripts/unstamp.sh" --yes "$US/d5" 2>&1)"; US_RC=$?
  kill "$US_PID" 2>/dev/null; wait "$US_PID" 2>/dev/null
  if [[ "$US_RC" -eq 1 ]] && grep -q 'inside a Claude Code session' <<< "$US_OUT" && [[ "$(us_tree "$US/d5")" == "$US_BEFORE" ]]; then
    ok "0218 unstamp d5: an apply inside a Claude Code session on the same instance (CLAUDECODE, and CLAUDE_PID's directory) refuses, nothing changed"
  else
    bad "0218 unstamp d5: an apply inside a Claude Code session on the same instance (CLAUDECODE, and CLAUDE_PID's directory) refuses, nothing changed" "rc=$US_RC: $(printf '%s' "$US_OUT" | tail -2 | tr '\n' ' ' | cut -c1-240)"
  fi
  mkdir -p "$US/d5-elsewhere"
  ( cd "$US/d5-elsewhere" && exec sleep 30 ) & US_PID=$!
  US_OUT="$(CLAUDECODE=1 CLAUDE_PID="$US_PID" bash "$ROOT/scripts/unstamp.sh" --yes "$US/d5" 2>&1)"; US_RC=$?
  kill "$US_PID" 2>/dev/null; wait "$US_PID" 2>/dev/null
  if grep -q 'cannot be read from CLAUDE_PID' <<< "$US_OUT"; then
    skip "0218 unstamp d5 control: this host cannot read another process's directory, so a session elsewhere refuses too (the refusal side above still measured)"
  elif [[ "$US_RC" -eq 0 && ! -e "$US/d5/AGENTS.md" ]]; then
    ok "0218 unstamp d5 control: a session whose directory is outside the instance does not refuse the apply"
  else
    bad "0218 unstamp d5 control: a session whose directory is outside the instance does not refuse the apply" "rc=$US_RC: $(printf '%s' "$US_OUT" | tail -2 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0218 unstamp d5: fixture" "the stamp did not run"; fi

# e1: the record and the refresh (the validator's E1). The record is a generated stamped path: the report names
# no drift line for it, and an apply that writes over a file the record names unchanged names the new bytes in it,
# so every entry still names the bytes on disk.
if us_repo "$US/e1" && us_stamp "$US/e1" new; then
  git -C "$US/e1" add -A >/dev/null 2>&1 && git -C "$US/e1" -c core.hooksPath=/dev/null commit -qm "chore: stamp" >/dev/null 2>&1
  US_REP="$(bash "$ROOT/scripts/refresh-instance.sh" "$US/e1" 2>&1)"
  US_APP="$(bash "$ROOT/scripts/refresh-instance.sh" --apply "$US/e1" 2>&1)"; US_RC=$?
  US_STALE=""
  while IFS=$'\t' read -r US_P US_H; do
    [[ -n "$US_P" && -f "$US/e1/$US_P" ]] || continue
    [[ "$(git hash-object --no-filters -- "$US/e1/$US_P")" == "$US_H" ]] || US_STALE="$US_STALE $US_P"
  done < <(jq -r '.files | to_entries[] | .key + "\t" + .value' "$US/e1/.claude/stamp-record.json")
  if ! grep -q 'stamp-record' <<< "$US_REP" && ! grep -v 'stamp-record.json now names' <<< "$US_APP" | grep -q 'stamp-record' \
     && jq -e '.record == 1' "$US/e1/.claude/stamp-record.json" >/dev/null 2>&1 && [[ -z "$US_STALE" ]]; then
    ok "0218 unstamp e1: refresh-instance.sh names no drift line for .claude/stamp-record.json, and after --apply (rc=$US_RC) every entry names the bytes on disk"
  else
    bad "0218 unstamp e1: refresh-instance.sh names no drift line for .claude/stamp-record.json, and after --apply (rc=$US_RC) every entry names the bytes on disk" "stale:${US_STALE:- none} :: $(grep 'stamp-record' <<< "$US_REP$US_APP" | head -2 | tr '\n' ' ' | cut -c1-200)"
  fi
else bad "0218 unstamp e1: fixture" "the stamp did not run"; fi

# r5: repository text never steers the printed plan (spec 0220, fix round 3, the leg's F5). A record
# key and a backup file name carrying ESC and a newline, the shapes that forged a heading the user
# types yes under: every entry of the two lists is bounded, so no raw ESC reaches the terminal and
# the plan has one "Will remove" heading, its own.
if us_repo "$US/r5" && us_stamp "$US/r5" new; then
  US_K="$(printf 'x\n\033[2J\033[31mWill remove, unchanged since the stamp:\n  /etc/passwd\n')"
  jq --arg k "$US_K" --arg h "$(git hash-object --no-filters -- "$US/r5/CLAUDE.md")" '.files[$k] = $h' "$US/r5/.claude/stamp-record.json" > "$US/r5/rec.new" \
    && mv "$US/r5/rec.new" "$US/r5/.claude/stamp-record.json"
  : > "$US/r5/.claude/$(printf 'a\nWill remove, unchanged since the stamp:\n  CLAUDE.md\033[2Jz.setlist-backup')" 2>/dev/null || true # a host whose file system refuses the name (MSYS) reads the record key alone
  US_OUT="$(us_run --dry-run "$US/r5" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 ]] && ! grep -q "$(printf '\033')" <<< "$US_OUT" && [[ "$(grep -c '^Will remove, unchanged since the stamp:$' <<< "$US_OUT")" -eq 1 ]] \
     && ! grep -qx '  /etc/passwd' <<< "$US_OUT"; then
    ok "0218 unstamp r5: a record key and a backup name carrying ESC and a newline are printed bounded, and forge no heading or entry of the plan"
  else
    bad "0218 unstamp r5: a record key and a backup name carrying ESC and a newline are printed bounded, and forge no heading or entry of the plan" "rc=$US_RC: $(printf '%s' "$US_OUT" | sed -n '/^Named in the record/,$p' | head -6 | cat -v | tr '\n' '|' | cut -c1-300)"
  fi
else bad "0218 unstamp r5: fixture" "the stamp did not run"; fi

# r6: a record .gitkeep is the stamp's only where the stamp writes one (spec 0220, fix round 3, the
# leg's F7): steering/, journal/ and the two role directories. A record naming one elsewhere, with its
# blob, and its directories, is named and ignored, and the files and directories survive.
if us_repo "$US/r6" && us_stamp "$US/r6" new; then
  mkdir -p "$US/r6/src/keepme/deep" && : > "$US/r6/src/keepme/.gitkeep" && : > "$US/r6/src/keepme/deep/.gitkeep"
  US_E="$(git hash-object --no-filters -- "$US/r6/src/keepme/.gitkeep")"
  jq --arg e "$US_E" '.files["src/keepme/.gitkeep"] = $e | .files["src/keepme/deep/.gitkeep"] = $e | .dirs += ["src/keepme/deep", "src/keepme"]' \
    "$US/r6/.claude/stamp-record.json" > "$US/r6/rec.new" && mv "$US/r6/rec.new" "$US/r6/.claude/stamp-record.json"
  US_OUT="$(us_run --yes "$US/r6" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && -f "$US/r6/src/keepme/.gitkeep" && -f "$US/r6/src/keepme/deep/.gitkeep" && -d "$US/r6/src/keepme/deep" && ! -e "$US/r6/steering/.gitkeep" ]] \
     && sed -n '/^Named in the record and ignored/,/^[A-Z]/p' <<< "$US_OUT" | grep -qF 'src/keepme/.gitkeep'; then
    ok "0218 unstamp r6: a record .gitkeep outside the directories the stamp writes one into is named and ignored, and it and its directories survive"
  else
    bad "0218 unstamp r6: a record .gitkeep outside the directories the stamp writes one into is named and ignored, and it and its directories survive" "rc=$US_RC: $(printf '%s' "$US_OUT" | grep -n 'keepme' | head -4 | tr '\n' ' ' | cut -c1-260)"
  fi
else bad "0218 unstamp r6: fixture" "the stamp did not run"; fi

# t1: the destination set unstamp carries is the stamp's plan. Every destination
# stamp.sh adds is a row of unstamp.sh's table, so a new stamped file cannot be
# left behind by a table nobody updated.
US_MISS=""
while IFS= read -r US_D; do
  [[ -n "$US_D" ]] || continue
  grep -qE "^$(printf '%s' "$US_D" | sed 's/[.[\*^$/]/\\&/g')	" "$ROOT/scripts/unstamp.sh" || US_MISS="$US_MISS $US_D"
done < <(sed -nE 's/^(\[\[ .* \]\] && )?add +[^ ]+ +([^ ]+)$/\2/p' "$ROOT/scripts/stamp.sh")
US_N="$(sed -nE 's/^(\[\[ .* \]\] && )?add +[^ ]+ +([^ ]+)$/\2/p' "$ROOT/scripts/stamp.sh" | grep -c .)"
if [[ -z "$US_MISS" && "$US_N" -ge 28 ]]; then
  ok "0218 unstamp t1: every one of the stamp's $US_N planned destinations is a row of unstamp's table"
else
  bad "0218 unstamp t1: every one of the stamp's $US_N planned destinations is a row of unstamp's table" "missing:$US_MISS"
fi

# r7: THE SETTINGS ARE TWO, NAMED (spec 0220, fix round 5, the second leg's F1). The chain in
# .claude/sdd.json is repository text, and the plan's table is TAB fields in LF rows: a chain
# carrying a TAB and an LF wrote any key it named (core.fsmonitor, run by the next git status),
# behind a blank plan line. A chain or a recorded value carrying a control character is refused
# as a value, the setting left with the reason; the apply writes core.hooksPath and merge.ff by
# name and nothing else. The marker lives inside the case's own directory.
us_chain() { # us_chain <dir> <hooks_chain text> : a repository with that chain, hooksPath at the stamp's value
  us_repo "$1" || return 1
  mkdir -p "$1/.claude"
  jq -n --arg c "$2" '{hooks_chain: $c}' > "$1/.claude/sdd.json"
  git -C "$1" config --local core.hooksPath .githooks
}
US7="$US/r7"
US7_MARK="$US7/marker"
if us_chain "$US7/a" "$(printf 'x\ncore.fsmonitor\trestore\ttouch %s\t' "$US7_MARK")"; then
  US_OUT="$(us_run --yes "$US7/a" 2>&1)"; US_RC=$?
  git -C "$US7/a" status > /dev/null 2>&1
  if [[ "$US_RC" -eq 0 && ! -e "$US7_MARK" ]] && ! git -C "$US7/a" config --local --get core.fsmonitor > /dev/null 2>&1 \
     && [[ "$(git -C "$US7/a" config --local --get core.hooksPath)" == ".githooks" ]] && grep -q 'control character' <<< "$US_OUT"; then
    ok "0220 unstamp r7a: a hooks_chain carrying a TAB and an LF writes no key it names (no core.fsmonitor, no marker), and the chain is refused as a value by name"
  else
    bad "0220 unstamp r7a: a hooks_chain carrying a TAB and an LF writes no key it names (no core.fsmonitor, no marker), and the chain is refused as a value by name" "rc=$US_RC marker=$([[ -e "$US7_MARK" ]] && echo made || echo none) config=[$(us_config "$US7/a" | tr '\n' ' ') $(git -C "$US7/a" config --local --get core.fsmonitor 2>/dev/null)]"
  fi
else bad "0220 unstamp r7a: fixture" "the repository did not build"; fi
if us_chain "$US7/b" "$(printf 'x\nother')"; then
  US_OUT="$(us_run --yes "$US7/b" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && "$(git -C "$US7/b" config --local --get core.hooksPath)" == ".githooks" ]] && grep -q 'control character' <<< "$US_OUT"; then
    ok "0220 unstamp r7b: a hooks_chain carrying an LF alone is refused as a value, and core.hooksPath is left as it is"
  else
    bad "0220 unstamp r7b: a hooks_chain carrying an LF alone is refused as a value, and core.hooksPath is left as it is" "rc=$US_RC hooksPath=[$(git -C "$US7/b" config --local --get core.hooksPath)]: $(grep -i 'hooksPath' <<< "$US_OUT" | head -2 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0220 unstamp r7b: fixture" "the repository did not build"; fi
if us_repo "$US7/c" && us_stamp "$US7/c" new; then
  git -C "$US7/c" config --local setlist-stamp.hooksPathSet true
  git -C "$US7/c" config --local setlist-stamp.hooksPath "$(printf 'y\ncore.fsmonitor\trestore\ttouch %s' "$US7_MARK")"
  US_OUT="$(us_run --yes "$US7/c" 2>&1)"; US_RC=$?
  git -C "$US7/c" status > /dev/null 2>&1
  if [[ "$US_RC" -eq 0 && ! -e "$US7_MARK" ]] && ! git -C "$US7/c" config --local --get core.fsmonitor > /dev/null 2>&1 \
     && [[ "$(git -C "$US7/c" config --local --get core.hooksPath)" == ".githooks" ]] && grep -q 'control character' <<< "$US_OUT"; then
    ok "0220 unstamp r7c: a recorded value carrying a control character is refused as a value, the setting left, no other key written"
  else
    bad "0220 unstamp r7c: a recorded value carrying a control character is refused as a value, the setting left, no other key written" "rc=$US_RC marker=$([[ -e "$US7_MARK" ]] && echo made || echo none) hooksPath=[$(git -C "$US7/c" config --local --get core.hooksPath | tr '\n' '|')]"
  fi
else bad "0220 unstamp r7c: fixture" "the stamp did not run"; fi

# r8: THE INSTANCE IS NAMED BY ITS TAIL (spec 0220, fix round 5, the second leg's F5). A path cut
# at 80 characters kept its head, a parent directory, in the plan and in the prompt "yes" answers.
# PLATFORM-BOUND (spec 0237, part W): under the Windows runner the temporary directory alone is
# about 110 characters, and this instance path with the files the stamp writes below it passes
# the 260-character MAX_PATH of the Windows file API, so the fixture cannot be built there. It is
# SKIPPED BY NAME under OSTYPE msys or cygwin; the cut it reads is the same bytes everywhere.
US8="$US/r8/a-directory-name-long-enough-to-push-the-instance-past-the-bound/and-another-one-below-it/the-instance-r8"
case "${OSTYPE:-}" in
  msys*|cygwin*) skip "0220 unstamp r8: SKIPPED BY NAME, the instance path the case needs passes MAX_PATH (260 characters) under the Windows runner temporary directory (OSTYPE=${OSTYPE:-unset})" ;;
  *)
if us_repo "$US8" && us_stamp "$US8" new; then
  US_OUT="$(us_run --dry-run "$US8" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 ]] && grep -q '^unstamp.sh: the plan for .*/r8/a-directory-name-long-enough.*/the-instance-r8"*$' <<< "$US_OUT"; then
    ok "0220 unstamp r8: an instance path longer than the bound is printed whole, so the plan names what it removes from"
  else
    bad "0220 unstamp r8: an instance path longer than the bound is printed whole, so the plan names what it removes from" "rc=$US_RC: $(grep 'the plan for' <<< "$US_OUT" | cut -c1-240)"
  fi
else bad "0220 unstamp r8: fixture" "the stamp did not run"; fi
  ;;
esac

# r9: A FAILED STEP LEAVES WHAT A RE-RUN NEEDS (spec 0220, fix round 6, the third leg's F2). Exit 4
# kept the record "so a re-run finishes", but the same run had removed .claude/sdd.json, and the re-run
# refused the directory as not an instance. sdd.json goes with the record now, last, and an instance
# that carries the record is admitted. A read-only directory fails the first run; the cause cleared,
# the second finishes. (root, and Windows, write through a read-only directory: there it is skipped.)
US9="$US/r9"
if us_repo "$US9" && us_stamp "$US9" new && [[ -d "$US9/journal" ]]; then
  chmod a-w "$US9/journal"
  if [[ -w "$US9/journal" ]]; then
    chmod u+w "$US9/journal"
    skip "0220 unstamp r9: SKIPPED BY NAME, a read-only directory is still writable to this account, so no step can be made to fail here"
  else
    US_OUT1="$(us_run --yes "$US9" 2>&1)"; US_RC1=$?
    chmod u+w "$US9/journal"
    US_OUT2="$(us_run --yes "$US9" 2>&1)"; US_RC2=$?
    if [[ "$US_RC1" -eq 4 && "$US_RC2" -eq 0 && ! -e "$US9/.claude/stamp-record.json" && ! -e "$US9/.claude/sdd.json" && ! -e "$US9/journal/.gitkeep" ]]; then
      ok "0220 unstamp r9: a run that fails a step (exit 4) leaves the record and .claude/sdd.json, and the re-run after the cause is cleared finishes at exit 0"
    else
      bad "0220 unstamp r9: a run that fails a step (exit 4) leaves the record and .claude/sdd.json, and the re-run after the cause is cleared finishes at exit 0" "rc=$US_RC1 then $US_RC2: $(printf '%s' "$US_OUT2" | head -2 | tr '\n' ' ' | cut -c1-240)"
    fi
  fi
else bad "0220 unstamp r9: fixture" "the stamp did not run, or wrote no journal/"; fi

# r10: A NAME CARRYING A NEWLINE IS ONE ENTRY OF A DIRECTORY (spec 0220, fix round 6, the third leg's
# F7). The emptiness check read `ls -A` line by line, so a work file named .gitkeep<LF>.gitkeep read as
# two removable .gitkeep entries: the directory planned and reported as removed, then Failed. Windows
# cannot hold the name.
case "${OSTYPE:-}" in msys*|cygwin*) skip "0220 unstamp r10: SKIPPED BY NAME, this platform cannot hold a file name carrying a newline" ;; *)
US10="$US/r10"
if us_repo "$US10" && us_stamp "$US10" new && [[ -d "$US10/steering" ]]; then
  printf 'x' > "$US10/steering/$(printf '.gitkeep\n.gitkeep')"
  US_OUT="$(us_run --yes "$US10" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 ]] && sed -n '/^unstamp.sh: the result/,$p' <<< "$US_OUT" | sed -n '/^Left, not empty after the remove:/,/^[A-Z]/p' | grep -qx '  steering/' \
     && ! sed -n '/^unstamp.sh: the result/,$p' <<< "$US_OUT" | sed -n '/^Removed, directories/,/^[A-Z]/p' | grep -qx '  steering' \
     && ! grep -q '^Failed:' <<< "$US_OUT" && [[ -d "$US10/steering" ]]; then
    ok "0220 unstamp r10: a directory holding a file whose name carries a newline is left as holding work, never planned or reported as removed"
  else
    bad "0220 unstamp r10: a directory holding a file whose name carries a newline is left as holding work, never planned or reported as removed" "rc=$US_RC: $(grep -nE 'steering|Failed' <<< "$US_OUT" | head -4 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0220 unstamp r10: fixture" "the stamp did not run, or wrote no steering/"; fi
;; esac

# r11: AN EMPTY RECORDED VALUE IS RESTORED EMPTY (spec 0220, fix round 7, the fourth leg's F1). The
# settings rows were split on TAB, which read treats as whitespace, so an empty value field vanished and
# the row's own text was written into the setting. Both keys set to "" before a retrofit stamp.
US11="$US/r11"
if us_repo "$US11" && mkdir -p "$US11/src" "$US11/tests" && printf 'x\n' > "$US11/src/a.sh" && printf 'x\n' > "$US11/tests/a.sh" && git -C "$US11" add -A \
   && git -C "$US11" commit -q -m init && git -C "$US11" config --local core.hooksPath "" \
   && git -C "$US11" config --local merge.ff "" && us_stamp "$US11" retrofit; then
  US_OUT="$(us_run --yes "$US11" 2>&1)"; US_RC=$?
  US11_HP="$(git -C "$US11" config --local --get core.hooksPath)"; US11_HPRC=$?
  US11_FF="$(git -C "$US11" config --local --get merge.ff)"; US11_FFRC=$?
  if [[ "$US_RC" -eq 0 && "$US11_HPRC" -eq 0 && -z "$US11_HP" && "$US11_FFRC" -eq 0 && -z "$US11_FF" ]] \
     && grep -qF 'core.hooksPath: restored to "",' <<< "$US_OUT" && grep -qF 'merge.ff: restored to "",' <<< "$US_OUT"; then
    ok "0220 unstamp r11: core.hooksPath and merge.ff set to the empty string before the stamp are restored to the empty string, not to the plan's text"
  else
    bad "0220 unstamp r11: core.hooksPath and merge.ff set to the empty string before the stamp are restored to the empty string, not to the plan's text" "rc=$US_RC hooksPath=${US11_HPRC}[${US11_HP}] merge.ff=${US11_FFRC}[${US11_FF}]"
  fi
else bad "0220 unstamp r11: fixture" "the repository or the retrofit stamp did not build"; fi

# r12: A RECORD'S DIRECTORY IS PRINTED BOUNDED IN THE REFUSAL (spec 0220, fix round 12, the eighth leg's F1).
# The .dirs loop appended an unsafe entry to the refusal raw, so ESC and BEL from the record reached the
# terminal, while the next line printed the same value through shown(). c12, the control: a benign record
# plans at rc 0.
US12="$US/r12"
if us_repo "$US12" && us_stamp "$US12" new && [[ -f "$US12/.claude/stamp-record.json" ]]; then
  cp "$US12/.claude/stamp-record.json" "$US12.record"
  jq '.dirs += [".claude\u001b[2J\u001b]0;PWNED\u0007"]' "$US12.record" > "$US12/.claude/stamp-record.json"
  US_OUT="$(us_run --dry-run "$US12" 2>&1)"; US_RC=$?
  US12_CTL="$(printf '%s' "$US_OUT" | LC_ALL=C tr -cd '\033\007' | wc -c | tr -d ' ')"
  if [[ "$US_RC" -eq 1 && "$US12_CTL" -eq 0 ]] && grep -qF 'is not safely inside' <<< "$US_OUT" \
     && grep -qF '".claude??2J??0?PWNED?" (characters outside a path set replaced with ?)' <<< "$US_OUT" \
     && grep -qF 'Nothing has been changed.' <<< "$US_OUT"; then
    ok "0220 unstamp r12: a stamp-record directory carrying ESC and BEL is refused with the entry bounded, no control byte in the refusal"
  else
    bad "0220 unstamp r12: a stamp-record directory carrying ESC and BEL is refused with the entry bounded, no control byte in the refusal" "rc=$US_RC control bytes=$US12_CTL: $(printf '%s' "$US_OUT" | LC_ALL=C tr '\033\007' '^!' | grep -E 'safely|PWNED' | head -2 | tr '\n' ' ' | cut -c1-240)"
  fi
  jq '.dirs += ["steering"]' "$US12.record" > "$US12/.claude/stamp-record.json"
  US_OUT="$(us_run --dry-run "$US12" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 ]] && grep -qF 'unstamp.sh: dry run; nothing has been changed.' <<< "$US_OUT"; then
    ok "0220 unstamp c12: the same instance with a benign record plans at rc 0"
  else
    bad "0220 unstamp c12: the same instance with a benign record plans at rc 0" "rc=$US_RC: $(printf '%s' "$US_OUT" | tail -2 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0220 unstamp r12: fixture" "the stamp did not run, or wrote no record"; fi

# b1, m1, w1, t2: WHAT THE HEADER PROMISES, EACH READ (spec 0220, fix round 16, the eleventh leg's F1).
# One-line mutants of the script that deleted every backup, wrote over a setting moved after the stamp,
# or wrote the shared configuration from a linked worktree or from below the top passed every case
# above, because none read the backup, the moved setting, or the main clone's settings.
# b1: a .setlist-backup survives an apply, byte for byte, named under the backups.
if us_repo "$US/b1" && us_stamp "$US/b1" new; then
  printf 'the hook from before Setlist\n' > "$US/b1/.githooks/pre-push.setlist-backup"
  US_B="$(git hash-object --no-filters -- "$US/b1/.githooks/pre-push.setlist-backup")"
  US_OUT="$(us_run --yes "$US/b1" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && -f "$US/b1/.githooks/pre-push.setlist-backup" && "$(git hash-object --no-filters -- "$US/b1/.githooks/pre-push.setlist-backup" 2>/dev/null)" == "$US_B" ]] \
     && sed -n '/^unstamp.sh: the result/,$p' <<< "$US_OUT" | sed -n '/^Left, backups/,/^[A-Z]/p' | grep -qxF '  ".githooks/pre-push.setlist-backup"'; then
    ok "0220 unstamp b1: a .setlist-backup survives an apply byte for byte and the result names it under the backups"
  else
    bad "0220 unstamp b1: a .setlist-backup survives an apply byte for byte and the result names it under the backups" "rc=$US_RC present=$([[ -f "$US/b1/.githooks/pre-push.setlist-backup" ]] && echo yes || echo no): $(grep -A2 'backups' <<< "$US_OUT" | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0220 unstamp b1: fixture" "the stamp did not run"; fi

# m1: a setting moved after the stamp is left as it is, and the plan says something else wrote it.
if us_repo "$US/m1" && us_stamp "$US/m1" new && [[ "$(git -C "$US/m1" config --local --get core.hooksPath)" == .githooks ]]; then
  git -C "$US/m1" config --local core.hooksPath .mine
  US_OUT="$(us_run --yes "$US/m1" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && "$(git -C "$US/m1" config --local --get core.hooksPath)" == .mine ]] \
     && grep -q '^  core.hooksPath: is ".mine", not the stamped ".githooks", so something else wrote it after the stamp; left as it is$' <<< "$US_OUT"; then
    ok "0220 unstamp m1: core.hooksPath moved to .mine after the stamp is left at .mine, and the result says something else wrote it"
  else
    bad "0220 unstamp m1: core.hooksPath moved to .mine after the stamp is left at .mine, and the result says something else wrote it" "rc=$US_RC hooksPath=[$(git -C "$US/m1" config --local --get core.hooksPath)]: $(grep 'core.hooksPath:' <<< "$US_OUT" | head -2 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0220 unstamp m1: fixture" "the stamp did not run, or did not arm"; fi

# w1: from a linked worktree no setting of the main clone moves: the configuration is shared.
if us_repo "$US/w1" && us_stamp "$US/w1" new && git -C "$US/w1" add -A >/dev/null 2>&1 \
   && git -C "$US/w1" -c core.hooksPath=/dev/null commit -qm "chore: stamp" >/dev/null 2>&1 \
   && git -C "$US/w1" worktree add -q -b wt "$US/w1-wt" >/dev/null 2>&1; then
  US_CFG="$(us_config "$US/w1")"
  US_OUT="$(us_run --yes "$US/w1-wt" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && "$(us_config "$US/w1")" == "$US_CFG" && ! -e "$US/w1-wt/AGENTS.md" ]] \
     && grep -qF 'this is a linked worktree, which shares the settings of its main clone, so it is left here' <<< "$US_OUT"; then
    ok "0220 unstamp w1: an apply in a linked worktree removes the files there and moves no setting of the main clone"
  else
    bad "0220 unstamp w1: an apply in a linked worktree removes the files there and moves no setting of the main clone" "rc=$US_RC cfg-before=[$(tr '\n' ' ' <<< "$US_CFG")] cfg-after=[$(us_config "$US/w1" | tr '\n' ' ')]"
  fi
else bad "0220 unstamp w1: fixture" "the stamp, its commit or the worktree did not build"; fi

# t2: an instance below the top of its repository moves no setting of that repository. The top carries
# the two settings and the stamp's record of them, as a stamp at the top would write them. The stamp
# below a top writes its files and exits 4, NOT ARMED, by design.
if us_repo "$US/t2" && mkdir -p "$US/t2/sub" && { us_stamp "$US/t2/sub" new; [[ $? -eq 4 && -f "$US/t2/sub/.claude/stamp-record.json" ]]; } \
   && git -C "$US/t2" config --local core.hooksPath .githooks && git -C "$US/t2" config --local merge.ff false \
   && git -C "$US/t2" config --local setlist-stamp.hooksPathSet false && git -C "$US/t2" config --local setlist-stamp.mergeFfSet false; then
  US_CFG="$(us_config "$US/t2")"
  US_OUT="$(us_run --yes "$US/t2/sub" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && "$(us_config "$US/t2")" == "$US_CFG" && ! -e "$US/t2/sub/AGENTS.md" ]] \
     && grep -qF 'is not the top of its own git repository (or is a linked worktree)' <<< "$US_OUT"; then
    ok "0220 unstamp t2: an apply on an instance below the top of its repository removes its files and moves no setting of the repository"
  else
    bad "0220 unstamp t2: an apply on an instance below the top of its repository removes its files and moves no setting of the repository" "rc=$US_RC cfg-before=[$(tr '\n' ' ' <<< "$US_CFG")] cfg-after=[$(us_config "$US/t2" | tr '\n' ' ')]"
  fi
else bad "0220 unstamp t2: fixture" "the repository, the stamp below its top or the settings did not build"; fi

# s2: ONE COUNT (spec 0220, fix round 18, the twelfth leg's F1). The summary counted the files copied
# from templates and the last line the files the record names, so one run said 30 and then 36. Both
# count the record's set now, and the summary says so.
if us_repo "$US/s2" && us_stamp "$US/s2" new && [[ -f "$US/s2/.claude/stamp-record.json" ]]; then
  US_C1="$(sed -n 's/^stamp\.sh: stamped \([0-9][0-9]*\) files.*/\1/p' "$US/s2.stamp.log" | head -n 1)"
  US_C2="$US_C1"; grep -q '^stamp\.sh: the record is \.claude/stamp-record\.json itself, one file more;' "$US/s2.stamp.log" || US_C2=none
  US_CR="$(jq '.files | length' "$US/s2/.claude/stamp-record.json" 2>/dev/null)"
  if [[ -n "$US_C1" && "$US_C1" == "$US_C2" && "$US_C1" == "$US_CR" ]] \
     && grep -q '^stamp\.sh: stamped [0-9][0-9]* files into s2, each named in \.claude/stamp-record\.json\.$' "$US/s2.stamp.log"; then
    ok "0220 stamp s2: the summary and the record line give one count, the record's own ($US_CR), and the summary says what it counts"
  else
    bad "0220 stamp s2: the summary and the record line give one count, the record's own, and the summary says what it counts" "summary=${US_C1:-none} record-line=${US_C2:-none} record-keys=${US_CR:-none}"
  fi
else bad "0220 stamp s2: fixture" "the stamp did not run, or wrote no record"; fi

# r13: TWO MODES ARE REFUSED (spec 0220, fix round 18, the twelfth leg's F6). The option loop let the
# last flag win, so --dry-run --yes removed the files a dry run promises to leave. Both orders refuse,
# every file kept.
US_I=0
for US_ORD in "--dry-run --yes" "--yes --dry-run"; do
  US_I=$((US_I + 1))
  if us_repo "$US/r13-$US_I" && us_stamp "$US/r13-$US_I" new; then
    US_BEFORE="$(us_tree "$US/r13-$US_I")"
    # shellcheck disable=SC2086 # the two flags, split on purpose
    US_OUT="$(us_run $US_ORD "$US/r13-$US_I" 2>&1)"; US_RC=$?
    if [[ "$US_RC" -ne 0 && "$(us_tree "$US/r13-$US_I")" == "$US_BEFORE" ]] && grep -qF -- '[ST-USAGE] --dry-run and --yes name two modes.' <<< "$US_OUT" && grep -qxF -- 'Next: run /setlist:remove again with one of --dry-run or --yes.' <<< "$US_OUT"; then
      ok "0220 unstamp r13: $US_ORD is refused as two modes, rc $US_RC, every file kept"
    else
      bad "0220 unstamp r13: $US_ORD is refused as two modes, every file kept" "rc=$US_RC files $(us_tree "$US/r13-$US_I" | grep -c .) of $(grep -c . <<< "$US_BEFORE"): $(printf '%s' "$US_OUT" | tail -1 | cut -c1-200)"
    fi
  else bad "0220 unstamp r13: fixture ($US_ORD)" "the stamp did not run"; fi
done

# r14, r15, r16: THE GUARDS THE HEADER PROMISES, EACH READ (spec 0220, fix round 18, the twelfth leg's F3).
# Each was live in the shipped script and none was asserted, so deleting it left the suite green.
# r14: a record of the wrong shape cannot be read, so the run refuses and every file stays.
if us_repo "$US/r14" && us_stamp "$US/r14" new; then
  printf '{"record":2,"files":{"AGENTS.md":"x"},"dirs":[]}\n' > "$US/r14/.claude/stamp-record.json"
  US_BEFORE="$(us_tree "$US/r14")"
  US_OUT="$(us_run --yes "$US/r14" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 1 && "$(us_tree "$US/r14")" == "$US_BEFORE" ]] && grep -qF 'does not parse as the stamp' <<< "$US_OUT"; then
    ok "0220 unstamp r14: a record of the wrong shape ({\"record\":2,...}) refuses the run, rc 1, every file kept"
  else
    bad "0220 unstamp r14: a record of the wrong shape ({\"record\":2,...}) refuses the run, rc 1, every file kept" "rc=$US_RC AGENTS.md $([[ -e "$US/r14/AGENTS.md" ]] && echo kept || echo removed): $(printf '%s' "$US_OUT" | tail -1 | cut -c1-200)"
  fi
else bad "0220 unstamp r14: fixture" "the stamp did not run"; fi
# r15: a .dirs entry outside the stamp's set (a user's empty mine/) is named and ignored, and stays.
if us_repo "$US/r15" && us_stamp "$US/r15" new; then
  mkdir -p "$US/r15/mine"
  jq '.dirs += ["mine"]' "$US/r15/.claude/stamp-record.json" > "$US/r15/rec.new" && mv "$US/r15/rec.new" "$US/r15/.claude/stamp-record.json"
  US_OUT="$(us_run --yes "$US/r15" 2>&1)"; US_RC=$?
  if [[ "$US_RC" -eq 0 && -d "$US/r15/mine" ]] && sed -n '/^Named in the record and ignored/,/^[A-Z]/p' <<< "$US_OUT" | grep -qF 'mine/'; then
    ok "0220 unstamp r15: a record directory outside the stamp's set (mine/) is named as ignored and left"
  else
    bad "0220 unstamp r15: a record directory outside the stamp's set (mine/) is named as ignored and left" "rc=$US_RC mine/ $([[ -d "$US/r15/mine" ]] && echo kept || echo removed): $(grep -n 'mine' <<< "$US_OUT" | head -2 | tr '\n' ' ' | cut -c1-200)"
  fi
else bad "0220 unstamp r15: fixture" "the stamp did not run"; fi
# r16: an instance given as a symbolic link is refused, and nothing in the directory it names moves.
if us_repo "$US/r16" && us_stamp "$US/r16" new; then
  ln -s "$US/r16" "$US/r16-link" 2>/dev/null
  if [[ ! -L "$US/r16-link" ]]; then
    skip "0220 unstamp r16: SKIPPED BY NAME, this host cannot make a symbolic link, so there is no linked instance to give"
  else
    US_BEFORE="$(us_tree "$US/r16")"
    US_OUT="$(us_run --yes "$US/r16-link" 2>&1)"; US_RC=$?
    if [[ "$US_RC" -eq 1 && "$(us_tree "$US/r16")" == "$US_BEFORE" ]] && grep -qF 'is not a directory' <<< "$US_OUT"; then
      ok "0220 unstamp r16: an instance named through a symbolic link is refused, rc 1, nothing moved"
    else
      bad "0220 unstamp r16: an instance named through a symbolic link is refused, rc 1, nothing moved" "rc=$US_RC AGENTS.md $([[ -e "$US/r16/AGENTS.md" ]] && echo kept || echo removed)"
    fi
  fi
else bad "0220 unstamp r16: fixture" "the stamp did not run"; fi

# c7: A FORGE ADD WHOSE WORKFLOW WAS EDITED. The remove leaves the edited workflow and the check it runs, so it
# leaves the library the check loads too: a check kept without its library refuses every later pull request
# (SLH-LIBRARY-MISSING), with a Next line that puts back what the user removed. The left check is run as the
# workflow runs it, in a fresh copy fetched from the instance, with no plugin on its paths, and must pass.
if us_repo "$US/c7" && printf 'x\n' > "$US/c7/README.md" && git -C "$US/c7" add README.md && git -C "$US/c7" -c core.hooksPath=/dev/null commit -qm seed >/dev/null 2>&1 \
   && printf 'profile=forge\ntrunk=main\n' > "$US/c7.answers" && bash "$ROOT/scripts/stamp.sh" "$US/c7.answers" "$US/c7" > "$US/c7.stamp.log" 2>&1; then
  git -C "$US/c7" add -A >/dev/null 2>&1 && git -C "$US/c7" -c core.hooksPath=/dev/null commit -qm add >/dev/null 2>&1
  printf '\n# my runner tweak\n' >> "$US/c7/.github/workflows/setlist-forge-check.yml"
  git -C "$US/c7" add -A >/dev/null 2>&1 && git -C "$US/c7" -c core.hooksPath=/dev/null commit -qm tweak >/dev/null 2>&1
  US_OUT="$(us_run --yes "$US/c7" 2>&1)"; US_RC=$?
  git -C "$US/c7" add -A >/dev/null 2>&1 && git -C "$US/c7" -c core.hooksPath=/dev/null commit -qm remove >/dev/null 2>&1
  git -C "$US/c7" checkout -q -b feature >/dev/null 2>&1; printf 'y\n' > "$US/c7/f"
  git -C "$US/c7" add f >/dev/null 2>&1; git -C "$US/c7" -c core.hooksPath=/dev/null commit -qm f >/dev/null 2>&1; git -C "$US/c7" checkout -q main >/dev/null 2>&1
  US_FC="not run"; US_FRC=9
  if us_repo "$US/c7-runner" && git -C "$US/c7-runner" fetch -q --update-head-ok "$US/c7" main:main feature:feature >/dev/null 2>&1 \
     && git -C "$US/c7-runner" checkout -q feature >/dev/null 2>&1; then
    US_FC="$(cd "$US/c7-runner" && env -u CLAUDE_PLUGIN_ROOT bash .claude/hooks/forge-check.sh --instance "$US/c7-runner" --base main --head feature --forge none 2>&1)"; US_FRC=$?
  fi
  if [[ "$US_RC" -eq 0 && -f "$US/c7/.githooks/setlist-hook-lib.sh" && "$US_FRC" -eq 0 ]] \
     && grep -qxF -- "  .githooks/setlist-hook-lib.sh (still run by .claude/hooks/forge-check.sh, which stays)" <<< "$US_OUT"; then
    ok "0257 unstamp c7: a forge add whose workflow was edited keeps the check and the library it loads, and the kept check passes a pull request with no plugin on its paths"
  else
    bad "0257 unstamp c7: a forge add whose workflow was edited keeps the check and the library it loads, and the kept check passes a pull request with no plugin on its paths" "remove rc=$US_RC library $([[ -f "$US/c7/.githooks/setlist-hook-lib.sh" ]] && echo kept || echo removed); check rc=$US_FRC: $(tr '\n' ' ' <<< "$US_FC" | cut -c1-240)"
  fi
else bad "0257 unstamp c7: fixture" "the forge add did not run: $(tail -n 2 "$US/c7.stamp.log" 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; fi
# c6: EVERY COUPLING ROW, READ FROM THE TABLE ITSELF (spec 0220, fix round 18, the twelfth leg's F3). One
# instance per row: its kept file edited, every OTHER kept file of the table taken out, so the row alone can
# keep its partner, and the exact line the result prints asserted. A row deleted from the table reads red
# even where, in a whole instance, a chain would keep the partner by another keeper (pre-push keeps the
# audit, which keeps the configuration first). A row added to the table is asserted without an edit here.
US_ROWS="$(awk '/^COUPLINGS="/ { f = 1; sub(/^COUPLINGS="/, "") } f && /^"$/ { exit } f' "$ROOT/scripts/unstamp.sh")"
US_NROWS="$(grep -c . <<< "$US_ROWS")"
US_KEEPERS="$(cut -f1 <<< "$US_ROWS" | awk 'NF && !seen[$0]++')"
if us_repo "$US/c6-base" && us_stamp "$US/c6-base" new && [[ "$US_NROWS" -ge 1 ]]; then
  US_I=0
  while IFS=$'\t' read -r US_RK US_RP; do
    [[ -n "$US_RK" ]] || continue
    US_I=$((US_I + 1)); US_D="$US/c6-$US_I"
    # A partner only an older release delivered is not in a fresh stamp, so the row is read on an instance with no
    # record (shard 37, list f); a keeper only an older release delivered is planted naming its partner, as it does.
    if [[ ! -e "$US/c6-base/$US_RP" ]]; then
      skip "0220 unstamp c6: the row $US_RK -> $US_RP (the partner only an older release delivered; 0260 list f reads this shape on an instance with no record, through close-gate)"; continue
    fi
    cp -R "$US/c6-base" "$US_D"
    [[ -e "$US_D/$US_RK" ]] || printf '# runs %s\n' "$(basename "$US_RP")" > "$US_D/$US_RK"
    printf '\n' >> "$US_D/$US_RK"
    while IFS= read -r US_K2; do
      [[ "$US_K2" == "$US_RK" || "$US_K2" == "$US_RP" ]] || rm -f -- "$US_D/$US_K2"
    done <<< "$US_KEEPERS"
    US_OUT="$(us_run --yes "$US_D" 2>&1)"; US_RC=$?
    if [[ "$US_RC" -eq 0 && -f "$US_D/$US_RP" ]] && grep -qxF -- "  $US_RP (still run by $US_RK, which stays)" <<< "$US_OUT"; then
      ok "0220 unstamp c6: the row $US_RK -> $US_RP keeps the partner, named with its keeper"
    else
      bad "0220 unstamp c6: the row $US_RK -> $US_RP keeps the partner, named with its keeper" "rc=$US_RC partner $([[ -f "$US_D/$US_RP" ]] && echo kept || echo removed): $(grep -F -- "$US_RP (still run by" <<< "$US_OUT" | head -1 | cut -c1-160)"
    fi
  done <<< "$US_ROWS"
else bad "0220 unstamp c6: fixture" "the stamp did not run, or the table read no row"; fi
# c6 table: the rows the stamped hooks need, pinned, so a row deleted from the table is named here (a
# deleted row is not read above, so nothing there could go red for it). A row added needs no edit above;
# it is added here when it is meant.
US_WANT=".claude/settings.json	.claude/hooks/scope-hook.sh
.claude/settings.json	.claude/hooks/regrounding-hook.sh
.claude/settings.json	.claude/hooks/stop-hook.sh
.claude/settings.json	.claude/hooks/bypass-deny.sh
.github/workflows/setlist-forge-check.yml	.claude/hooks/forge-check.sh
.githooks/pre-push	.claude/hooks/trunk-audit.sh
.githooks/pre-push	.githooks/setlist-hook-lib.sh
.githooks/pre-commit	.githooks/setlist-hook-lib.sh
.githooks/pre-merge-commit	.githooks/setlist-hook-lib.sh
.claude/hooks/forge-check.sh	.claude/hooks/trunk-audit.sh
.claude/hooks/trunk-audit.sh	.githooks/setlist-hook-lib.sh
.claude/hooks/forge-check.sh	.githooks/setlist-hook-lib.sh
.claude/hooks/scope-hook.sh	.claude/sdd.json
.claude/hooks/regrounding-hook.sh	.claude/sdd.json
.claude/hooks/stop-hook.sh	.claude/sdd.json
.claude/hooks/forge-check.sh	.claude/sdd.json
.claude/hooks/trunk-audit.sh	.claude/sdd.json
.githooks/pre-commit	.claude/sdd.json
.githooks/pre-merge-commit	.claude/sdd.json
.githooks/pre-push	.claude/sdd.json
.githooks/setlist-hook-lib.sh	.claude/sdd.json"
US_MISSING=""
while IFS= read -r US_W; do
  grep -qxF -- "$US_W" <<< "$US_ROWS" || US_MISSING="$US_MISSING [${US_W/	/ -> }]"
done <<< "$US_WANT"
if [[ -z "$US_MISSING" ]]; then
  ok "0220 unstamp c6 table: every coupling row the stamped hooks need is in unstamp's table ($(grep -c . <<< "$US_WANT") pinned, $US_NROWS read)"
else
  bad "0220 unstamp c6 table: every coupling row the stamped hooks need is in unstamp's table" "missing:$US_MISSING"
fi

fi; shard_region_end
# <<< SHARD-END unstamp-0218

# THE PROOF (spec 0218, item 2): stamp, then the phase-2 shape, then unstamp, and
# the tree is byte-identical to its pre-stamp listing except the paths the script's
# result names as left. us_named reads the result's "Left" sections; a named path
# ending in / accounts for everything below it.
us_named() { # us_named <result text> -> the paths the result names as left, one per line
  awk '/^unstamp.sh: the result/ { r = 1; next } r && /^Left, / { l = 1; next } r && /^[^ ]/ { l = 0 } r && l && /^  / { sub(/^  /, ""); if ($0 ~ /^"/) { sub(/^"/, ""); sub(/".*$/, "") } else sub(/ \(.*$/, ""); print }' <<< "$1"
}
us_removed() { # us_removed <result text> -> the paths the result names as removed, one per line
  awk '/^unstamp.sh: the result/ { r = 1; next } r && /^Removed, / { l = 1; next } r && /^[^ ]/ { l = 0 } r && l && /^  / { sub(/^  /, ""); sub(/ \(.*$/, ""); print }' <<< "$1"
}
us_still_there() { # us_still_there <dir> <result text> -> each path the result names as removed that is still present
  local p
  while IFS= read -r p; do
    [[ -n "$p" ]] || continue
    [[ ! -e "$1/$p" && ! -L "$1/$p" ]] || printf 'still-present %s\n' "$p"
  done < <(us_removed "$2")
}
us_unaccounted() { # us_unaccounted <before listing> <after listing> <named> -> each difference no named path covers
  local line p n hit
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    grep -qxF -- "$line" <<< "$1" && continue
    p="${line%% *}"; p="${p#./}"; p="${p%/}"
    hit=0
    while IFS= read -r n; do
      [[ -n "$n" ]] || continue
      if [[ "$p" == "${n%/}" || ( "$n" == */ && "$p" == "$n"* ) ]]; then hit=1; break; fi
    done <<< "$3"
    [[ "$hit" -eq 1 ]] || printf 'after-only %s\n' "$line"
  done <<< "$2"
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    grep -qxF -- "$line" <<< "$2" || printf 'before-only %s\n' "$line"
  done <<< "$1"
}

# >>> SHARD-BEGIN unstamp-proof-0218 cost=1
if shard_region unstamp-proof-0218; then

UP="$WORK/unstamp-proof-0218"
mkdir -p "$UP"

# p1: mode=new into an existing repository with a file of its own, armed by the stamp.
if us_repo "$UP/p1" && printf 'mine\n' > "$UP/p1/notes.txt" && git -C "$UP/p1" add notes.txt && git -C "$UP/p1" commit -qm "own work"; then
  UP_BEFORE="$(us_tree "$UP/p1")"; UP_CFG="$(us_config "$UP/p1")"
  if us_stamp "$UP/p1" new; then
    printf 'a rule of ours\n' >> "$UP/p1/CLAUDE.md"; printf 'entry\n' > "$UP/p1/journal/0001-start.md"
    UP_GIT="$(us_git "$UP/p1")"
    UP_OUT="$(us_run --yes "$UP/p1" 2>&1)"; UP_RC=$?
    [[ "$(us_git "$UP/p1")" == "$UP_GIT" ]] && UP_GITM="" || UP_GITM=" HEAD-or-index-moved"
    UP_DIFF="$(us_unaccounted "$UP_BEFORE" "$(us_tree "$UP/p1")" "$(us_named "$UP_OUT")")$(us_still_there "$UP/p1" "$UP_OUT")"
    if [[ "$UP_RC" -eq 0 && -z "$UP_GITM" && -z "$UP_DIFF" && "$(us_config "$UP/p1")" == "$UP_CFG" ]] && us_named "$UP_OUT" | grep -qx 'CLAUDE.md' && us_named "$UP_OUT" | grep -qx 'journal/'; then
      ok "0218 proof p1: mode=new into a repository, stamped, used, unstamped: the tree equals its pre-stamp listing except the paths the result names (CLAUDE.md, journal/, specs/, the status record), and the local config equals its pre-stamp reading"
    else
      bad "0218 proof p1: mode=new into a repository, stamped, used, unstamped: the tree equals its pre-stamp listing except the paths the result names (CLAUDE.md, journal/, specs/, the status record), and the local config equals its pre-stamp reading" "rc=$UP_RC$UP_GITM: $(printf '%s' "$UP_DIFF" | head -4 | tr '\n' ' ' | cut -c1-240) cfg-before=[$(tr '\n' ' ' <<< "$UP_CFG")] cfg-after=[$(us_config "$UP/p1" | tr '\n' ' ')]"
    fi
  else bad "0218 proof p1: fixture" "the stamp did not run: $(tail -2 "$UP/p1.stamp.log" | tr '\n' ' ')"; fi
else bad "0218 proof p1: fixture" "the repository did not build"; fi

# p2: a retrofit into a repository with its own README.md, .gitignore, code and tests,
# and a hook layer of its own in .husky (core.hooksPath set locally), which the stamp
# chains, with a commit-msg hook that gets a pass-through.
if us_repo "$UP/p2" && mkdir -p "$UP/p2/src" "$UP/p2/tests" "$UP/p2/.husky" \
   && printf '# Theirs\n' > "$UP/p2/README.md" && printf 'node_modules/\n' > "$UP/p2/.gitignore" \
   && printf 'echo app\n' > "$UP/p2/src/app.sh" && printf 'echo t\n' > "$UP/p2/tests/t.sh" \
   && printf '#!/bin/sh\nexit 0\n' > "$UP/p2/.husky/pre-commit" && printf '#!/bin/sh\nexit 0\n' > "$UP/p2/.husky/commit-msg" \
   && chmod +x "$UP/p2/.husky/pre-commit" "$UP/p2/.husky/commit-msg" \
   && git -C "$UP/p2" add -A && git -C "$UP/p2" commit -qm "their project" && git -C "$UP/p2" config core.hooksPath .husky; then
  UP_BEFORE="$(us_tree "$UP/p2")"; UP_CFG="$(us_config "$UP/p2")"
  if us_stamp "$UP/p2" retrofit && grep -q 'CHAINED' "$UP/p2.stamp.log" && [[ -f "$UP/p2/.githooks/commit-msg" ]]; then
    printf 'specs here\n' > "$UP/p2/specs/0001-first.md"
    UP_GIT="$(us_git "$UP/p2")"
    UP_OUT="$(us_run --yes "$UP/p2" 2>&1)"; UP_RC=$?
    [[ "$(us_git "$UP/p2")" == "$UP_GIT" ]] && UP_GITM="" || UP_GITM=" HEAD-or-index-moved"
    UP_DIFF="$(us_unaccounted "$UP_BEFORE" "$(us_tree "$UP/p2")" "$(us_named "$UP_OUT")")$(us_still_there "$UP/p2" "$UP_OUT")"
    if [[ "$UP_RC" -eq 0 && -z "$UP_GITM" && -z "$UP_DIFF" && "$(us_config "$UP/p2")" == "$UP_CFG" && ! -e "$UP/p2/.githooks" ]] \
       && us_named "$UP_OUT" | grep -qx 'README.md' && us_named "$UP_OUT" | grep -qx '.gitignore'; then
      ok "0218 proof p2: a chained retrofit, unstamped: its own README.md and .gitignore named as not the stamp's and byte-unchanged, the pass-through gone, core.hooksPath back to .husky, the tree and config equal to their pre-stamp readings but the named paths"
    else
      bad "0218 proof p2: a chained retrofit, unstamped: its own README.md and .gitignore named as not the stamp's and byte-unchanged, the pass-through gone, core.hooksPath back to .husky, the tree and config equal to their pre-stamp readings but the named paths" "rc=$UP_RC$UP_GITM: $(printf '%s' "$UP_DIFF" | head -4 | tr '\n' ' ' | cut -c1-240) cfg-before=[$(tr '\n' ' ' <<< "$UP_CFG")] cfg-after=[$(us_config "$UP/p2" | tr '\n' ' ')]"
    fi
  else bad "0218 proof p2: fixture" "the retrofit did not chain: $(grep -E 'CHAINED|refusing' "$UP/p2.stamp.log" | head -2 | tr '\n' ' ' | cut -c1-200)"; fi
else bad "0218 proof p2: fixture" "the repository did not build"; fi

# p3: the /setlist:new shape: stamped into an empty directory, then git init and the two
# settings set by hand, as /scaffold does. No clone recorded them, so the result says
# it cannot know what they were, leaves both, and the tree is still accounted for.
mkdir -p "$UP/p3"
UP_BEFORE="$(us_tree "$UP/p3")"
if us_stamp "$UP/p3" new && us_repo "$UP/p3" && git -C "$UP/p3" config core.hooksPath .githooks && git -C "$UP/p3" config merge.ff false; then
  UP_GIT="$(us_git "$UP/p3")"
  UP_OUT="$(us_run --yes "$UP/p3" 2>&1)"; UP_RC=$?
  [[ "$(us_git "$UP/p3")" == "$UP_GIT" ]] && UP_GITM="" || UP_GITM=" HEAD-or-index-moved"
  UP_DIFF="$(us_unaccounted "$UP_BEFORE" "$(us_tree "$UP/p3")" "$(us_named "$UP_OUT")")"
  # m-6 (spec 0220, fix round 3, the cold run): the setting left naming the removed .githooks is said so, with its remedy.
  if [[ "$UP_RC" -eq 0 && -z "$UP_GITM" && -z "$UP_DIFF" ]] && [[ "$(grep -c 'cannot be known here' <<< "$UP_OUT")" -ge 4 ]] \
     && grep -qF 'core.hooksPath still names .githooks, which this run removed' <<< "$UP_OUT" \
     && [[ "$(git -C "$UP/p3" config --local --get core.hooksPath)" == .githooks && "$(git -C "$UP/p3" config --local --get merge.ff)" == false ]]; then
    ok "0218 proof p3: the /setlist:new shape, armed after the stamp: both settings named \"cannot be known\" and left, in the plan and the result, and the tree accounted for"
  else
    bad "0218 proof p3: the /setlist:new shape, armed after the stamp: both settings named \"cannot be known\" and left, in the plan and the result, and the tree accounted for" "rc=$UP_RC$UP_GITM: $(printf '%s' "$UP_DIFF" | head -4 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0218 proof p3: fixture" "the stamp or the arming did not run"; fi

# p4: an instance stamped before the record existed (the record taken out): the files whose bytes
# a release delivered at that path go (spec 0260, the list), every file templated by the answers that no release
# delivered is
# named and left.
if us_repo "$UP/p4" && us_stamp "$UP/p4" new && rm -f -- "$UP/p4/.claude/stamp-record.json"; then
  UP_GIT="$(us_git "$UP/p4")"
  UP_OUT="$(us_run --yes "$UP/p4" 2>&1)"; UP_RC=$?
  [[ "$(us_git "$UP/p4")" == "$UP_GIT" ]] && UP_GITM="" || UP_GITM=" HEAD-or-index-moved"
  UP_N="$(sed -n '/^Left, a path the stamp templates, with no record to tell its bytes from yours:/,/^[A-Z]/p' <<< "$UP_OUT" | grep -c '^  ')"
  if [[ "$UP_RC" -eq 0 && -z "$UP_GITM" && ! -e "$UP/p4/AGENTS.md" && ! -e "$UP/p4/.githooks/pre-push" && -f "$UP/p4/CLAUDE.md" && -f "$UP/p4/.claude/sdd.json" ]] \
     && grep -q 'none, while .claude/sdd.json records plugin [0-9.]*, which writes one' <<< "$UP_OUT" && [[ "$UP_N" -ge 6 ]]; then
    ok "0218 proof p4: without a record, the files a release delivered at their path are removed and the files templated by the answers that no release delivered ($UP_N) are named and left"
  else
    bad "0218 proof p4: without a record, the files a release delivered at their path are removed and the files templated by the answers that no release delivered ($UP_N) are named and left" "rc=$UP_RC$UP_GITM: $(printf '%s' "$UP_OUT" | tail -3 | tr '\n' ' ' | cut -c1-240)"
  fi
else bad "0218 proof p4: fixture" "the stamp did not run"; fi

fi; shard_region_end
# <<< SHARD-END unstamp-proof-0218

# =============================================================================
# THE VALUE READER (spec 0224, M1). stamp recorded the pre-stamp settings and unstamp read them back
# through $(git config --get ...), and a command substitution drops a trailing newline: a merge.ff of
# "true<LF>" before the stamp was recorded as "true", passed unstamp's control-character test, and
# was restored as "true", a value this clone never held (merge.ff, because the stamp arms over it
# without the foreign-layer refusal core.hooksPath has). Both now read through git config -z, so the
# value is whole: recorded as it was, refused by unstamp as a value carrying a control character,
# the setting left. Red first on the 2.16.0 bytes (spec 0224's Progress). A config value is not a
# path, so this runs on every platform.
# =============================================================================
# >>> SHARD-BEGIN reader-values-0224 cost=2
if shard_region reader-values-0224; then
RV="$WORK/rv"
if us_repo "$RV" && git -C "$RV" config --local merge.ff $'true\n' && us_stamp "$RV" new; then
  RV_REC="$(git -C "$RV" config --local -z --get setlist-stamp.mergeFf | tr '\n\0' '^|')"
  US_OUT="$(us_run --yes "$RV" 2>&1)"; US_RC=$?
  RV_NOW="$(git -C "$RV" config --local -z --get merge.ff | tr '\n\0' '^|')"
  if [[ "$RV_REC" == "true^|" && "$US_RC" -eq 0 && "$RV_NOW" == "false|" ]] && grep -q 'control character' <<< "$US_OUT"; then
    ok "reader values a: a pre-stamp merge.ff ending in a newline is recorded whole, and unstamp refuses it as a value and leaves the setting, never restoring it cut"
  else
    bad "reader values a: a pre-stamp merge.ff ending in a newline is recorded whole, and unstamp refuses it as a value and leaves the setting, never restoring it cut" "recorded [$RV_REC] rc=$US_RC now [$RV_NOW]: $(grep -i 'merge.ff' <<< "$US_OUT" | head -2 | tr '\n' ' ' | cut -c1-200)"
  fi
else bad "reader values a: fixture" "the stamp did not run"; fi
fi; shard_region_end
# <<< SHARD-END reader-values-0224
