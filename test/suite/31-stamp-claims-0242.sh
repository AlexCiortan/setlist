# Shard 31: what the stamp and the refresh claim (spec 0242). Sourced by test/run-tests.sh.
#
# =============================================================================
# WHAT THE STAMP AND THE REFRESH CLAIM. The stamp refuses a spelling its hooks cannot read and a role
# that is, in any case, a directory it owns or one holding a file it writes; it records the plugin
# version only over a hook set it delivered; the refresh prints a remedy naming every key it could not
# write, and reads the hook wiring the way the host runs it. Every instance is built by the real stamp
# under $WORK.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S31_ANS='project_name=S31\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\n'
s31_git() { # s31_git <dir> : a repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" symbolic-ref HEAD refs/heads/main \
    && git -C "$1" config user.email s31@example.invalid && git -C "$1" config user.name S31 && git -C "$1" config commit.gpgsign false
}
s31_stamp() { # s31_stamp <target> <answers lines> -> S31_RC, S31_OUT
  printf "$S31_ANS%b" "$2" > "$1.answers"
  S31_RC=0; S31_OUT="$(bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" 2>&1)" || S31_RC=$?
}
s31_files() { # s31_files <dir> -> the files below <dir>, .git excluded, one per line, sorted
  [[ -d "$1" ]] || return 0
  ( cd "$1" && find . \( -path ./.git -prune \) -o \( -type f -o -type d \) -print | LC_ALL=C sort )
}
s31_folds() { # s31_folds <dir> -> 0 when the filesystem <dir> sits on answers for a name in another case
  mkdir -p "$1/fold-probe/A" && [[ -e "$1/fold-probe/a" ]]
}
s31_inst() { # s31_inst <dir> : a stamped, armed instance on main
  s31_stamp "$1" '' && s31_git "$1" && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm stamp \
    && git -C "$1" config core.hooksPath .githooks && git -C "$1" config merge.ff false
}
s31_set() { # s31_set <instance> <jq edit of .claude/settings.json>
  jq "$2" "$1/.claude/settings.json" > "$1/.s31" && mv "$1/.s31" "$1/.claude/settings.json"
}
s31_refresh() { # s31_refresh <instance> [<PATH prefix>] -> S31_RC, S31_OUT
  S31_RC=0; S31_OUT="$(PATH="${2:+$2:}$PATH" bash "$ROOT/scripts/refresh-instance.sh" --apply "$1" < /dev/null 2>&1)" || S31_RC=$?
}

# >>> SHARD-BEGIN stamp-spelling-0242 tier=push cost=3
if shard_region stamp-spelling-0242; then
S31="$WORK/s31"; mkdir -p "$S31"
# 1. A RETROFIT ONTO A TRACKED Specs/. Where the filesystem folds case the stamp refuses before any
# write, the target unchanged; where it does not, specs/ is a directory of its own and git tracks
# specs/STATUS.md beside Specs/Readme.md. Decided by a probe of this directory, never by the OS name.
S31_T="$S31/up"; s31_git "$S31_T"; mkdir -p "$S31_T/Specs" "$S31_T/src" "$S31_T/tests"
echo x > "$S31_T/Specs/Readme.md"; echo a > "$S31_T/src/a.js"; echo t > "$S31_T/tests/t.js"
git -C "$S31_T" add -A && git -C "$S31_T" -c core.hooksPath=/dev/null commit -qm init
S31_BEFORE="$(s31_files "$S31_T")"
s31_stamp "$S31_T" 'mode=retrofit\n'
if s31_folds "$S31"; then
  if [[ "$S31_RC" -eq 1 && "$S31_OUT" == *"this repository has Specs, and on this filesystem specs is the same directory"* \
        && "$S31_OUT" == *"Next: rename Specs with git mv (in two steps, through specs.tmp, when only the case changes)"* && "$S31_OUT" == *"Nothing has been written."* \
        && "$(s31_files "$S31_T")" == "$S31_BEFORE" && -z "$(git -C "$S31_T" config --local --get core.hooksPath)" ]]; then
    ok "0242 row 1 [folding filesystem]: a retrofit onto a tracked Specs/ is refused before any write, both renames named"
  else
    bad "0242 row 1 [folding filesystem]: a retrofit onto a tracked Specs/ is refused before any write, both renames named" "rc=$S31_RC: $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-240)"
  fi
else
  git -C "$S31_T" add -A >/dev/null 2>&1
  if [[ "$S31_RC" -eq 0 ]] && git -C "$S31_T" ls-files --error-unmatch specs/STATUS.md Specs/Readme.md >/dev/null 2>&1; then
    ok "0242 row 1 [case-sensitive filesystem]: beside a tracked Specs/ the stamp writes specs/, and git tracks both"
  else
    bad "0242 row 1 [case-sensitive filesystem]: beside a tracked Specs/ the stamp writes specs/, and git tracks both" "rc=$S31_RC: $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-240)"
  fi
fi
# 2. The canonical spelling stamps and arms.
S31_T="$S31/low"; s31_git "$S31_T"; mkdir -p "$S31_T/specs" "$S31_T/src" "$S31_T/tests"
echo x > "$S31_T/specs/Readme.md"; echo a > "$S31_T/src/a.js"; echo t > "$S31_T/tests/t.js"
git -C "$S31_T" add -A && git -C "$S31_T" -c core.hooksPath=/dev/null commit -qm init
s31_stamp "$S31_T" 'mode=retrofit\n'
if [[ "$S31_RC" -eq 0 && "$S31_OUT" == *"git-hook boundary ARMED"* && -f "$S31_T/specs/STATUS.md" ]]; then
  ok "0242 row 1 green: a retrofit onto a tracked specs/ in the stamp's own spelling stamps and arms"
else bad "0242 row 1 green: a retrofit onto a tracked specs/ in the stamp's own spelling stamps and arms" "rc=$S31_RC: $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-240)"; fi
fi; shard_region_end
# <<< SHARD-END stamp-spelling-0242

# >>> SHARD-BEGIN stamp-roles-0242 tier=push cost=13
if shard_region stamp-roles-0242; then
S31="$WORK/s31r"; mkdir -p "$S31"
S31_N=0
s31_role() { # s31_role <answers line> -> S31_RC, S31_OUT, S31_LEFT (the entries a fresh target holds after)
  S31_N=$((S31_N + 1)); s31_stamp "$S31/n$S31_N" "$1"; S31_LEFT="$(s31_files "$S31/n$S31_N" | grep -c . || true)"
}
# 3. A case variant of an owned directory as a role, refused by name with nothing written.
S31_BAD=""
for S31_V in Specs .CLAUDE .GIT .GitHooks; do
  s31_role "src_role=$S31_V\n"
  [[ "$S31_RC" -eq 1 && "$S31_OUT" == *"it names $S31_V, which is"*"in another case, a directory the stamp or git owns"* && "$S31_LEFT" -eq 0 ]] \
    || S31_BAD="$S31_BAD $S31_V: rc=$S31_RC left=$S31_LEFT $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-120);"
done
if [[ -z "$S31_BAD" ]]; then ok "0242 row 8: Specs, .CLAUDE, .GIT and .GitHooks are refused as roles by name, nothing written"
else bad "0242 row 8: Specs, .CLAUDE, .GIT and .GitHooks are refused as roles by name, nothing written" "$S31_BAD"; fi
# 4. A role below a parent in another case, and a role directory that is not owned, still stamp.
S31_BAD=""
for S31_V in Packages/Specs Lib/Claude Src; do
  s31_role "src_role=$S31_V\n"
  [[ "$S31_RC" -eq 0 && -d "$S31/n$S31_N/$S31_V" ]] || S31_BAD="$S31_BAD $S31_V: rc=$S31_RC $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-120);"
done
if [[ -z "$S31_BAD" ]]; then ok "0242 row 8 green: Packages/Specs, Lib/Claude and Src stamp as roles"
else bad "0242 row 8 green: Packages/Specs, Lib/Claude and Src stamp as roles" "$S31_BAD"; fi
# 5. A stamped file in another case as a role, refused before any write on every filesystem.
s31_role 'tests_role=claude.md\n'
if [[ "$S31_RC" -eq 1 && "$S31_OUT" == *'tests_role is "claude.md", which is, in another case, CLAUDE.md, a file this stamp writes'* && "$S31_LEFT" -eq 0 ]]; then
  ok "0242 row 9: tests_role=claude.md is refused before any write"
else bad "0242 row 9: tests_role=claude.md is refused before any write" "rc=$S31_RC left=$S31_LEFT: $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-200)"; fi
# 6. A role that is a directory holding files the stamp writes, refused; one that holds none, stamps.
S31_BAD=""
for S31_V in .github:.github/workflows/setlist-forge-check.yml journal:journal/.gitkeep steering:steering/.gitkeep .github/workflows:.github/workflows/setlist-forge-check.yml; do
  s31_role "src_role=${S31_V%%:*}\n"
  [[ "$S31_RC" -eq 1 && "$S31_OUT" == *"src_role is \"${S31_V%%:*}\", which holds ${S31_V#*:}, a file this stamp writes"* && "$S31_LEFT" -eq 0 ]] \
    || S31_BAD="$S31_BAD $S31_V: rc=$S31_RC left=$S31_LEFT $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-120);"
done
s31_role 'design_surface=yes\nsrc_role=docs\n'
[[ "$S31_RC" -eq 1 && "$S31_OUT" == *'src_role is "docs", which holds docs/design/INDEX.md, a file this stamp writes'* && "$S31_LEFT" -eq 0 ]] \
  || S31_BAD="$S31_BAD docs with the design surface: rc=$S31_RC left=$S31_LEFT $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-120);"
for S31_V in docs .github/scripts; do
  s31_role "src_role=$S31_V\n"
  [[ "$S31_RC" -eq 0 ]] || S31_BAD="$S31_BAD $S31_V without a stamped file below it: rc=$S31_RC $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-120);"
done
if [[ -z "$S31_BAD" ]]; then ok "0242 row 10: .github, journal, steering, .github/workflows, and docs with the design surface are refused as roles that hold a stamped file; docs without it and .github/scripts stamp"
else bad "0242 row 10: .github, journal, steering, .github/workflows, and docs with the design surface are refused as roles that hold a stamped file; docs without it and .github/scripts stamp" "$S31_BAD"; fi
fi; shard_region_end
# <<< SHARD-END stamp-roles-0242

# >>> SHARD-BEGIN stamp-version-0242 tier=push cost=18
if shard_region stamp-version-0242; then
S31="$WORK/s31v"; mkdir -p "$S31"
# 7. THE VERSION ONLY OVER A DELIVERED SET. Below the worktree top, with a foreign pre-commit in the
# target's .githooks, the stamp withholds all six and records no version, saying so; a stamp that
# delivers them records it, and unstamp reads .claude/sdd.json as unchanged since the stamp.
S31_T="$S31/w"; s31_git "$S31_T"; mkdir -p "$S31_T/sub/src" "$S31_T/sub/tests" "$S31_T/sub/.githooks"
printf '#!/bin/sh\necho foreign\n' > "$S31_T/sub/.githooks/pre-commit"; chmod +x "$S31_T/sub/.githooks/pre-commit"
echo a > "$S31_T/sub/src/a.js"; echo t > "$S31_T/sub/tests/t.js"
git -C "$S31_T" add -A && git -C "$S31_T" -c core.hooksPath=/dev/null commit -qm init
s31_stamp "$S31_T/sub" 'mode=retrofit\n'
S31_V="$(jq -r '.plugin.version // "none"' "$S31_T/sub/.claude/sdd.json" 2>/dev/null)"
if [[ "$S31_RC" -eq 4 && "$S31_V" == none && "$S31_OUT" == *".claude/sdd.json records no plugin version:"*".claude/hooks/forge-check.sh"* && "$S31_OUT" == *", version not recorded"* ]]; then
  ok "0242 row 3: a stamp that withholds the hook set records no plugin version and names the files"
else bad "0242 row 3: a stamp that withholds the hook set records no plugin version and names the files" "rc=$S31_RC version=$S31_V: $(grep -E 'records no plugin|stamped [0-9]' <<< "$S31_OUT" | tr '\n' ' ' | cut -c1-240)"; fi
S31_T="$S31/d"; s31_stamp "$S31_T" ''
s31_git "$S31_T" >/dev/null 2>&1
S31_V="$(jq -r '.plugin.version // "none"' "$S31_T/.claude/sdd.json" 2>/dev/null)"
S31_U="$(bash "$ROOT/scripts/unstamp.sh" "$S31_T" < /dev/null 2>&1 | awk '/^Will remove, unchanged since the stamp:/ { f = 1; next } /^[^ ]/ { f = 0 } f' )"
if [[ "$S31_RC" -eq 0 && "$S31_V" == "$(bash "$ROOT/scripts/plugin-version.sh" "$ROOT")" && "$S31_U" == *"  .claude/sdd.json"* ]]; then
  ok "0242 row 3 green: a stamp that delivers the set records the version, and unstamp reads .claude/sdd.json as unchanged since the stamp"
else bad "0242 row 3 green: a stamp that delivers the set records the version, and unstamp reads .claude/sdd.json as unchanged since the stamp" "rc=$S31_RC version=$S31_V unchanged: $(printf '%s' "$S31_U" | tr '\n' ' ' | cut -c1-200)"; fi
# The first merge after a refresh records the version over an instance that recorded none: the stamp
# went from none to a version, never down, so neither the merge nor the audit reads SLH-VERSION-DOWN.
S31_T="$S31/m"; s31_git "$S31_T"; s31_stamp "$S31_T" ''
jq 'del(.plugin.version)' "$S31_T/.claude/sdd.json" > "$S31/m.s" && mv "$S31/m.s" "$S31_T/.claude/sdd.json"
git -C "$S31_T" add -A && git -C "$S31_T" -c core.hooksPath=/dev/null commit -qm adopt
git -C "$S31_T" checkout -q -b chore/upgrade
S31_R="$(bash "$ROOT/scripts/refresh-instance.sh" --apply "$S31_T" 2>&1)"; S31_RR=$?
git -C "$S31_T" add -A && git -C "$S31_T" -c core.hooksPath=/dev/null commit -qm upgrade
git -C "$S31_T" checkout -q main
S31_M="$(git -C "$S31_T" merge --no-ff -m "Merge chore: upgrade" chore/upgrade 2>&1)"; S31_MR=$?
S31_A="$(bash "$ROOT/scripts/trunk-audit.sh" "$S31_T" 2>&1)"
if [[ "$S31_RR" -eq 0 && "$(jq -r '.plugin.version // "none"' "$S31_T/.claude/sdd.json")" != none && "$S31_MR" -eq 0 \
      && "$S31_M$S31_A" != *"SLH-VERSION-DOWN"* && "$S31_A" == *"audited "* ]]; then
  ok "0242 row 3 green: the first merge after the refresh records the version over none reads no SLH-VERSION-DOWN, at merge or in the audit"
else bad "0242 row 3 green: the first merge after the refresh records the version over none reads no SLH-VERSION-DOWN, at merge or in the audit" "refresh rc=$S31_RR merge rc=$S31_MR: $(grep -E 'SLH-|audited' <<< "$S31_M$S31_A" | tr '\n' ' ' | cut -c1-240)"; fi
fi; shard_region_end
# <<< SHARD-END stamp-version-0242

# >>> SHARD-BEGIN refresh-remedy-0242 tier=push cost=14
if shard_region refresh-remedy-0242; then
S31="$WORK/s31f"; mkdir -p "$S31"
# 8. A FAILED CONFIG WRITE, AND THE REMEDY FOLLOWED WHOLE. An instance from before the em-dash switch (no
# "scans", version 2.16.0); a jq that fails the one call writing the config, once. The remedy names
# every key the write carried, and an owner who follows it keeps the em-dash scan the instance had.
S31_T="$S31/r7"; s31_inst "$S31_T"
jq 'del(.scans) | .plugin.version = "2.16.0"' "$S31_T/.claude/sdd.json" > "$S31/r7.s" && mv "$S31/r7.s" "$S31_T/.claude/sdd.json"
mkdir -p "$S31/shim"; S31_JQ="$(command -v jq)"
printf '#!/usr/bin/env bash\nfor a in "$@"; do if [[ "$a" == sw && ! -e "%s/fired" ]]; then : > "%s/fired"; exit 5; fi; done\nexec "%s" "$@"\n' "$S31/shim" "$S31/shim" "$S31_JQ" > "$S31/shim/jq"
chmod +x "$S31/shim/jq"
s31_refresh "$S31_T" "$S31/shim"
S31_V="$(bash "$ROOT/scripts/plugin-version.sh" "$ROOT")"
if [[ "$S31_RC" -eq 1 && "$S31_OUT" == *".plugin.version = \"$S31_V\", .scans = {\"emdash\": true}"* && "$S31_OUT" == *"by a run of /setlist-sdd:upgrade once jq works (it writes them all) or by hand"* ]]; then
  jq --arg v "$S31_V" '.plugin.version = $v | .scans = {"emdash": true}' "$S31_T/.claude/sdd.json" > "$S31/r7.s" && mv "$S31/r7.s" "$S31_T/.claude/sdd.json"
  s31_refresh "$S31_T"
  if [[ "$(jq -r '.scans.emdash' "$S31_T/.claude/sdd.json")" == true ]]; then
    ok "0242 row 7: the remedy after a failed config write names every key, and followed whole it keeps the em-dash scan on"
  else bad "0242 row 7: the remedy after a failed config write names every key, and followed whole it keeps the em-dash scan on" "after the remedy: scans=$(jq -c .scans "$S31_T/.claude/sdd.json")"; fi
else bad "0242 row 7: the remedy after a failed config write names every key, and followed whole it keeps the em-dash scan on" "rc=$S31_RC: $(grep -E 'by hand|re-run' <<< "$S31_OUT" | tail -n 1 | cut -c1-260)"; fi
fi; shard_region_end
# <<< SHARD-END refresh-remedy-0242

# >>> SHARD-BEGIN refresh-wiring-0242 tier=slow cost=48
if shard_region refresh-wiring-0242; then
S31="$WORK/s31w"; mkdir -p "$S31"
# 9. A SPACED MATCHER LIST IS THE LIST IT NAMES, as the host reads it: wired; a list in another case is not.
S31_T="$S31/r12"; s31_inst "$S31_T"
s31_set "$S31_T" '.hooks.PreToolUse[1].matcher = "Bash, PowerShell" | .hooks.PreToolUse[0].matcher = "Write, Edit, MultiEdit, NotebookEdit"'
s31_refresh "$S31_T"; S31_RC1="$S31_RC"; S31_O1="$S31_OUT"
s31_set "$S31_T" '.hooks.PreToolUse[1].matcher = "bash|powershell"'
s31_refresh "$S31_T"
if [[ "$S31_RC1" -eq 0 && "$S31_O1" != *"NOT WIRED"* && "$S31_O1" != *"do not cover"* && "$S31_RC" -eq 3 && "$S31_OUT" == *"THAT RUNS THEM: bypass-deny.sh"* ]]; then
  ok "0242 row 12: a spaced matcher list reads wired for both hooks, and a list in another case reads NOT WIRED"
else bad "0242 row 12: a spaced matcher list reads wired for both hooks, and a list in another case reads NOT WIRED" "spaced rc=$S31_RC1 $(grep -E 'NOT WIRED|THAT RUNS|do not cover' <<< "$S31_O1" | tr '\n' ' ' | cut -c1-160) | other case rc=$S31_RC"; fi
# 10. disableAllHooks in the clone's own settings file turns the project's hooks off: every stamped hook is
# NOT WIRED and the file is named. A local file that is not JSON is named and changes no verdict.
S31_T="$S31/r13l"; s31_inst "$S31_T"
printf '{"disableAllHooks": true}\n' > "$S31_T/.claude/settings.local.json"
s31_refresh "$S31_T"; S31_RC1="$S31_RC"; S31_O1="$S31_OUT"
printf '{"disableAllHooks": true,,\n' > "$S31_T/.claude/settings.local.json"
s31_refresh "$S31_T"
if [[ "$S31_RC1" -eq 3 && "$S31_O1" == *"THAT RUNS THEM: scope-hook.sh regrounding-hook.sh stop-hook.sh bypass-deny.sh"* \
      && "$S31_O1" == *'.claude/settings.local.json sets "disableAllHooks": true, so Claude Code runs'* \
      && "$S31_RC" -eq 0 && "$S31_OUT" == *".claude/settings.local.json is not JSON, so Claude Code skips it"* ]]; then
  ok "0242 row 13: disableAllHooks in settings.local.json reads every stamped hook NOT WIRED with the file named; a local file that is not JSON is named and changes nothing"
else bad "0242 row 13: disableAllHooks in settings.local.json reads every stamped hook NOT WIRED with the file named; a local file that is not JSON is named and changes nothing" "local rc=$S31_RC1 $(grep -E 'RUNS THEM|settings.local' <<< "$S31_O1" | tr '\n' ' ' | cut -c1-200) | not JSON rc=$S31_RC"; fi
# 11. An entry the host backgrounds or conditions is not wired, and the paragraph names the key.
S31_BAD=""
S31_T="$S31/r13a"; s31_inst "$S31_T"; s31_set "$S31_T" '.hooks.PreToolUse[1].hooks[0].async = true'; s31_refresh "$S31_T"
[[ "$S31_RC" -eq 3 && "$S31_OUT" == *'The bypass-deny.sh entry in PreToolUse carries "async": true, so Claude Code runs it in the'* && "$S31_OUT" == *'remove "async" from that entry.'* ]] || S31_BAD="$S31_BAD async rc=$S31_RC;"
S31_T="$S31/r13i"; s31_inst "$S31_T"; s31_set "$S31_T" '.hooks.PreToolUse[1].hooks[0].if = "Bash(git *)"'; s31_refresh "$S31_T"
[[ "$S31_RC" -eq 3 && "$S31_OUT" == *'The bypass-deny.sh entry in PreToolUse carries "if": Bash(git *), so Claude Code runs it'* ]] || S31_BAD="$S31_BAD if rc=$S31_RC $(grep -E 'carries' <<< "$S31_OUT" | cut -c1-160);"
S31_T="$S31/r13f"; s31_inst "$S31_T"; s31_set "$S31_T" '.hooks.PreToolUse[1].hooks[0].async = false'; s31_refresh "$S31_T"
[[ "$S31_RC" -eq 0 && "$S31_OUT" != *"NOT WIRED"* ]] || S31_BAD="$S31_BAD async false rc=$S31_RC;"
if [[ -z "$S31_BAD" ]]; then ok "0242 row 13: a stamped entry with async true or an if rule reads NOT WIRED with the key named; async false reads wired"
else bad "0242 row 13: a stamped entry with async true or an if rule reads NOT WIRED with the key named; async false reads wired" "$S31_BAD"; fi
fi; shard_region_end
# <<< SHARD-END refresh-wiring-0242

# >>> SHARD-BEGIN stamp-identity-0242 tier=push cost=14
if shard_region stamp-identity-0242; then
S31="$WORK/s31i"; mkdir -p "$S31"
# 12. THE DRIVER HANDLE THE INTERVIEW ASKED FOR is written as identity.user_email; with no answer no key
# is written, as before; a handle carrying a control character is refused with nothing written.
S31_BAD=""
s31_stamp "$S31/a" 'user_email=a@example.invalid\n'
[[ "$S31_RC" -eq 0 && "$(jq -r '.identity.user_email // "none"' "$S31/a/.claude/sdd.json")" == a@example.invalid ]] || S31_BAD="$S31_BAD answered rc=$S31_RC;"
s31_stamp "$S31/b" ''
[[ "$S31_RC" -eq 0 && "$(jq -r 'has("identity")' "$S31/b/.claude/sdd.json")" == false ]] || S31_BAD="$S31_BAD unanswered rc=$S31_RC;"
s31_stamp "$S31/c" "user_email=a$(printf '\033')b\\n"
[[ "$S31_RC" -eq 1 && "$S31_OUT" == *"user_email carries a control character"* && ! -e "$S31/c" ]] || S31_BAD="$S31_BAD control rc=$S31_RC;"
if [[ -z "$S31_BAD" ]]; then ok "0242 identity: user_email= is written as identity.user_email, no answer writes no key, a control character is refused"
else bad "0242 identity: user_email= is written as identity.user_email, no answer writes no key, a control character is refused" "$S31_BAD"; fi
# 13. THE SCAFFOLD RECORDS WHAT IT REPLACES. The stamped scaffold skill's record lines, run as printed in a
# repository just made, then its arming lines: unstamp plans both settings unset, as they were. With the
# owner's own core.hooksPath set before the scaffold, unstamp plans its restoration instead.
s31_stamp "$S31/s" ''
S31_REC="$(awk '/^       if ! git config --local --get setlist-stamp/ { f = 1 } f { print substr($0, 8) } f && /^       fi$/ { exit }' "$S31/s/.claude/skills/scaffold/SKILL.md")"
S31_BAD=""
for S31_K in fresh owned; do
  S31_T="$S31/sc-$S31_K"; cp -R "$S31/s" "$S31_T"; s31_git "$S31_T"
  [[ "$S31_K" == fresh ]] || git -C "$S31_T" config core.hooksPath .husky
  ( cd "$S31_T" && bash -c "$S31_REC" ) >/dev/null 2>&1
  git -C "$S31_T" config core.hooksPath .githooks; git -C "$S31_T" config merge.ff false
  S31_U="$(bash "$ROOT/scripts/unstamp.sh" "$S31_T" < /dev/null 2>&1)"
  if [[ "$S31_K" == fresh ]]; then
    [[ -n "$S31_REC" && "$(grep -c 'unset, as it was before the stamp (recorded in this clone)' <<< "$S31_U")" -eq 2 ]] || S31_BAD="$S31_BAD fresh: $(grep -E 'core.hooksPath|merge.ff' <<< "$S31_U" | tr '\n' ' ' | cut -c1-200);"
  else
    [[ "$S31_U" == *'restored to ".husky", its value before the stamp (recorded in this clone)'* || "$S31_U" == *'restored to .husky, its value before the stamp (recorded in this clone)'* ]] || S31_BAD="$S31_BAD owned: $(grep -E 'core.hooksPath' <<< "$S31_U" | tr '\n' ' ' | cut -c1-200);"
  fi
done
if [[ -z "$S31_BAD" ]]; then ok "0242 scaffold record: the stamped scaffold records both settings before it arms, so unstamp plans them unset, or restores the owner's own hooks path"
else bad "0242 scaffold record: the stamped scaffold records both settings before it arms, so unstamp plans them unset, or restores the owner's own hooks path" "$S31_BAD"; fi
fi; shard_region_end
# <<< SHARD-END stamp-identity-0242

# >>> SHARD-BEGIN write-preflight-0242 tier=push cost=19
if shard_region write-preflight-0242; then
S31="$WORK/s31p"; mkdir -p "$S31"
# 14. A WRITE REFUSED PART WAY LEAVES NOTHING. A directory that refuses writes stands in for whatever
# refuses them (a sandbox, a read-only mount, a mode bit): the stamp and the refresh stop before their
# first write, with the path and the error named, and the target is byte-unchanged, directories
# included. Skipped where this uid writes through a directory without write permission, by a probe.
s31_snap() { ( cd "$1" && find . -path ./.git/objects -prune -o -print | LC_ALL=C sort; find . -path ./.git/objects -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do git hash-object --no-filters -- "$f"; done ) }
mkdir -p "$S31/modeprobe"; chmod 555 "$S31/modeprobe"
if ( : > "$S31/modeprobe/x" ) 2>/dev/null; then
  chmod 755 "$S31/modeprobe"
  skip "0242 write pre-flight: a write refused part way leaves the target unchanged, stamp and refresh: this uid writes through a directory without write permission, so a mode bit cannot stand in for a refused write"
else
  chmod 755 "$S31/modeprobe"
  S31_BAD=""
  # The stamp, .claude/ refusing writes.
  S31_T="$S31/sc"; s31_git "$S31_T"; mkdir -p "$S31_T/.claude"; S31_B="$(s31_snap "$S31_T")"; chmod 555 "$S31_T/.claude"
  s31_stamp "$S31_T" ''; chmod 755 "$S31_T/.claude"
  [[ "$S31_RC" -eq 1 && "$S31_OUT" == *"cannot write in .claude ("*"nothing has been written. Claude Code's Bash sandbox is documented to protect"* && "$(s31_snap "$S31_T")" == "$S31_B" ]] \
    || S31_BAD="$S31_BAD stamp .claude: rc=$S31_RC $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-140);"
  # The stamp, .git/ refusing writes, where it arms.
  S31_T="$S31/sg"; s31_git "$S31_T"; S31_B="$(s31_snap "$S31_T"; cat "$S31_T/.git/config")"; chmod 555 "$S31_T/.git"
  s31_stamp "$S31_T" ''; chmod 755 "$S31_T/.git"
  [[ "$S31_RC" -eq 1 && "$S31_OUT" == *"cannot write this clone's git config, .git/config ("*"nothing has been written."* && "$(s31_snap "$S31_T"; cat "$S31_T/.git/config")" == "$S31_B" ]] \
    || S31_BAD="$S31_BAD stamp .git: rc=$S31_RC $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-140);"
  # The refresh, .git/ refusing writes, with a session hook to replace.
  # One of the two settings is gone, so the run has it to write (spec 0261: with both held nothing writes there).
  S31_T="$S31/rg"; s31_inst "$S31_T"; git -C "$S31_T" config --unset merge.ff; printf '\n# older\n' >> "$S31_T/.claude/hooks/scope-hook.sh"
  S31_B="$(s31_snap "$S31_T"; cat "$S31_T/.git/config")"; chmod 555 "$S31_T/.git"
  s31_refresh "$S31_T"; chmod 755 "$S31_T/.git"
  [[ "$S31_RC" -eq 1 && "$S31_OUT" == *"cannot write this clone's git config, .git/config ("*"nothing has been changed."* && "$(s31_snap "$S31_T"; cat "$S31_T/.git/config")" == "$S31_B" ]] \
    || S31_BAD="$S31_BAD refresh .git: rc=$S31_RC $(printf '%s' "$S31_OUT" | tail -n 1 | cut -c1-140);"
  # The refresh, .claude/hooks/ refusing writes: it already stopped with nothing changed, and still does.
  S31_T="$S31/rh"; s31_inst "$S31_T"; printf '\n# older\n' >> "$S31_T/.claude/hooks/scope-hook.sh"
  S31_B="$(s31_snap "$S31_T")"; chmod 555 "$S31_T/.claude/hooks"
  s31_refresh "$S31_T"; chmod 755 "$S31_T/.claude/hooks"
  [[ "$S31_RC" -eq 1 && "$(s31_snap "$S31_T")" == "$S31_B" ]] || S31_BAD="$S31_BAD refresh .claude/hooks: rc=$S31_RC;"
  # An ordinary stamp leaves no probe behind.
  s31_stamp "$S31/ok" ''
  [[ "$S31_RC" -eq 0 && ! -e "$S31/ok/.claude/hooks/.setlist-write-probe.$$" ]] && ! ls -a "$S31/ok/.claude/hooks" | grep -q setlist-write-probe || S31_BAD="$S31_BAD ordinary: rc=$S31_RC;"
  if [[ -z "$S31_BAD" ]]; then ok "0242 write pre-flight: a write refused part way leaves the target unchanged, stamp and refresh"
  else bad "0242 write pre-flight: a write refused part way leaves the target unchanged, stamp and refresh" "$S31_BAD"; fi
fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 30 does
# <<< SHARD-END write-preflight-0242
