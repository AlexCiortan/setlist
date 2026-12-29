# Shard 27: the tracked hook set, delivered by one function (spec 0227). Sourced by test/run-tests.sh.
#
# =============================================================================
# EVERY TRACKED HOOK FILE EVERYWHERE (spec 0227, M4). The three git hooks, the library, the trunk
# audit and the forge check are delivered by scripts/setlist-delivery-lib.sh's one function, all six
# or none, to every worktree; only the main worktree arms core.hooksPath and merge.ff; the refresh
# records the version only over this plugin's six files and refuses the record by name otherwise. Every
# instance here is built from the real stamp under $WORK; every linked worktree is a scratch one.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
D27_ANS_NEW='project_name=D27\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n'
d27_git() { # d27_git <dir> : a repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" symbolic-ref HEAD refs/heads/main \
    && git -C "$1" config user.email d27@example.invalid && git -C "$1" config user.name D27 && git -C "$1" config commit.gpgsign false
}
d27_six() { # d27_six <instance> -> "this" for each of the six that carries this plugin's bytes, else its name
  local r o=""
  for r in .githooks/pre-commit:templates/git-hooks/pre-commit .githooks/pre-merge-commit:templates/git-hooks/pre-merge-commit \
      .githooks/pre-push:templates/git-hooks/pre-push .githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh \
      .claude/hooks/trunk-audit.sh:scripts/trunk-audit.sh .claude/hooks/forge-check.sh:scripts/forge-check.sh; do
    if cmp -s "$ROOT/${r#*:}" "$1/${r%%:*}"; then o="$o this"; else o="$o ${r%%:*}"; fi
  done
  printf '%s' "${o# }"
}

# >>> SHARD-BEGIN delivery-0227 tier=slow cost=85
if shard_region delivery-0227; then
D27="$WORK/d27"; mkdir -p "$D27"
# THE PRINTER UNDER THE CALLER'S LOCALE (spec 0227, E6 as ruled). slh_line sits above the library's
# readers-only cut, so refresh and stamp reach it with their own locale, and its bracket ranges were
# written under the library's LC_ALL=C. Refresh's call site takes the byte locale by assignment for the
# call and restores it after; the same call under C and under a UTF-8 locale prints one bounded line.
D27_V="$(printf 'a\302\233b\342\200\256c\377d\303\251e')"
D27_LONG="$(printf 'n%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 51 52 53 54 55 56 57 58 59 60 61 62 63 64 65 66 67 68 69 70 71 72 73 74 75 76 77 78 79 80 81)"
d27_line() { # d27_line <locale> : refresh's call site, in a fresh bash under <locale>
  env LC_ALL="$1" LANG="$1" bash -c '. "$1/scripts/setlist-delivery-lib.sh" || exit 9
    __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
    slh_line "files %N, kept %n, text %t, plain %p, long %n" "$2" "$2" "$2" "$2" "$3"
    if [ -n "$__ls" ]; then LC_ALL="$__lv"; else unset LC_ALL; fi
    printf "%s|%s" "$SLH_LINE" "${LC_ALL-unset}"' d27 "$ROOT" "$D27_V" "$D27_LONG"
}
D27_C="$(d27_line C)"
if ! locale -a 2>/dev/null | grep -qixE 'en_US\.utf-?8'; then
  skip "0227 printer locale: SKIPPED BY NAME, this host has no en_US.UTF-8 locale"
else
  D27_U="$(d27_line en_US.UTF-8 2>&1)"
  if [[ -n "$D27_C" && "${D27_C%|*}" == "${D27_U%|*}" && "${D27_U##*|}" == en_US.UTF-8 && "$D27_C" != *$'\302\233'* && "$D27_C" != *$'\342\200\256'* && "$D27_C" == *'(cut at 80 characters)'* ]]; then
    ok "0227 printer locale: slh_line as refresh calls it prints one bounded line under C and under en_US.UTF-8, and the caller's locale is restored"
  else
    bad "0227 printer locale: slh_line as refresh calls it prints one bounded line under C and under en_US.UTF-8, and the caller's locale is restored" "C [$(printf '%s' "$D27_C" | od -c | head -3 | tr -s ' ' | tr '\n' ' ')] UTF-8 [$(printf '%s' "$D27_U" | od -c | head -3 | tr -s ' ' | tr '\n' ' ')]"
  fi
fi
D27_PV="$(bash "$SCRIPTS/plugin-version.sh" "$ROOT" 2>/dev/null)"
printf "$D27_ANS_NEW" > "$D27/ans"
d27_inst() { # d27_inst <dir> <pd|this> : an instance in <dir>/m, armed, committed, and a linked worktree <dir>/w
  bash "$ROOT/scripts/stamp.sh" "$D27/ans" "$1/m" > "$1.stamp.log" 2>&1 || return 1
  git -C "$1/m" init -q && git -C "$1/m" symbolic-ref HEAD refs/heads/main && git -C "$1/m" config user.email d27@example.invalid \
    && git -C "$1/m" config user.name D27 && git -C "$1/m" config commit.gpgsign false || return 1
  if [[ "$2" == pd ]]; then
    cp "$SUITE_ROOT/test/fixtures/pre-diagram-hooks/setlist-hook-lib.sh" "$1/m/.githooks/setlist-hook-lib.sh"
    cp "$SUITE_ROOT/test/fixtures/pre-diagram-hooks/trunk-audit.sh" "$1/m/.claude/hooks/trunk-audit.sh"
    jq '.plugin.version = "2.6.1"' "$1/m/.claude/sdd.json" > "$1/s" && mv "$1/s" "$1/m/.claude/sdd.json"
  else
    jq '.plugin.version = "2.15.0"' "$1/m/.claude/sdd.json" > "$1/s" && mv "$1/s" "$1/m/.claude/sdd.json"
  fi
  git -C "$1/m" add -A > /dev/null 2>&1 && git -C "$1/m" -c core.hooksPath=/dev/null commit -qm inst > /dev/null 2>&1 || return 1
  git -C "$1/m" config core.hooksPath .githooks && git -C "$1/m" config merge.ff false
  git -C "$1/m" worktree add -q "$1/w" -b w > /dev/null 2>&1
}
# R1, THE PROOF (M4): a linked worktree of a pre-diagram instance (2.6.1), refreshed there. The six arrive
# as this plugin's, the version is recorded, the audit runs under the library it came with, and the main
# worktree's settings and files are untouched. Red first on cca963fb: the audit and the forge check not
# delivered, the version kept at 2.6.1. The control (0213's case e, carried): a worktree whose branch
# already carries this plugin's set gets the same.
for D27_K in pd this; do
  D27_I="$D27/r1-$D27_K"
  if d27_inst "$D27_I" "$D27_K"; then
    D27_OUT="$(bash "$SCRIPTS/refresh-instance.sh" --apply "$D27_I/w" 2>&1)"; D27_RC=$?
    D27_AOUT="$(env -u CLAUDE_PLUGIN_ROOT bash "$D27_I/w/.claude/hooks/trunk-audit.sh" "$D27_I/w" 2>&1)"; D27_ARC=$?
    D27_W="$(jq -r '.plugin.version' "$D27_I/w/.claude/sdd.json" 2>/dev/null) $(d27_six "$D27_I/w")"
    D27_M="$(git -C "$D27_I/m" config --get core.hooksPath) $(git -C "$D27_I/m" config --get merge.ff) $(jq -r '.plugin.version' "$D27_I/m/.claude/sdd.json")"
    D27_WANT_M=".githooks false 2.6.1"; [[ "$D27_K" == pd ]] || D27_WANT_M=".githooks false 2.15.0"
    if [[ "$D27_W" == "$D27_PV this this this this this this" && "$D27_ARC" -ne 2 && "$D27_AOUT" != *SLH-AUDIT-LIBRARY* && "$D27_M" == "$D27_WANT_M" ]]; then
      ok "0227 R1 [$D27_K]: a linked worktree's refresh delivers all six as this plugin's, records $D27_PV, the audit runs under its own library, and the main worktree is untouched"
    else
      bad "0227 R1 [$D27_K]: a linked worktree's refresh delivers all six as this plugin's, records $D27_PV, the audit runs under its own library, and the main worktree is untouched" \
        "rc=$D27_RC worktree [$D27_W] main [$D27_M] audit rc=$D27_ARC: $(head -n 1 <<< "$D27_AOUT" | cut -c1-160) | $(tail -n 2 <<< "$D27_OUT" | tr '\n' ' ' | cut -c1-200)"
    fi
  else bad "0227 R1 [$D27_K]: fixture" "the instance did not build: $(tail -n 2 "$D27_I.stamp.log" | tr '\n' ' ')"; fi
done
# R2, A5 (the version over foreign bytes): the linked worktree's own .githooks/pre-commit is a live
# scanner that is not Setlist's, under core.hooksPath=.githooks. NONE of the six is written (its older
# audit stays), the version is not recorded and the refusal names the file, rc 3, the scanner still
# runs. Red first on cca963fb: this plugin's audit delivered beside the foreign hook, no code printed.
D27_I="$D27/r2"
if d27_inst "$D27_I" this; then
  printf '#!/bin/sh\necho "W SCANNER refuses" >&2\nexit 1\n' > "$D27_I/w/.githooks/pre-commit"; chmod +x "$D27_I/w/.githooks/pre-commit"
  cp "$SUITE_ROOT/test/fixtures/pre-diagram-hooks/trunk-audit.sh" "$D27_I/w/.claude/hooks/trunk-audit.sh"
  D27_OUT="$(bash "$SCRIPTS/refresh-instance.sh" --apply "$D27_I/w" 2>&1)"; D27_RC=$?
  D27_C=0; git -C "$D27_I/w" commit --allow-empty -qm p > /dev/null 2>&1 || D27_C=1
  if [[ "$D27_RC" -eq 3 && "$D27_OUT" == *'refresh-instance.sh [SLH-VERSION-UNRECORDED]: .claude/sdd.json KEPT the version it records ("2.15.0")'*'".githooks/pre-commit"'* \
        && "$D27_OUT" == *"NONE of the hook set"* && "$(jq -r '.plugin.version' "$D27_I/w/.claude/sdd.json")" == 2.15.0 && "$D27_C" -eq 1 ]] \
     && grep -q 'W SCANNER' "$D27_I/w/.githooks/pre-commit" && cmp -s "$SUITE_ROOT/test/fixtures/pre-diagram-hooks/trunk-audit.sh" "$D27_I/w/.claude/hooks/trunk-audit.sh"; then
    ok "0227 R2: a linked worktree whose own pre-commit is not Setlist's gets none of the six, the version is not recorded and SLH-VERSION-UNRECORDED names the file"
  else
    bad "0227 R2: a linked worktree whose own pre-commit is not Setlist's gets none of the six, the version is not recorded and SLH-VERSION-UNRECORDED names the file" \
      "rc=$D27_RC commit-refused=$D27_C version=$(jq -r '.plugin.version' "$D27_I/w/.claude/sdd.json"): $(grep -E 'SLH-|NONE' <<< "$D27_OUT" | tr '\n' ' ' | cut -c1-300)"
  fi
else bad "0227 R2: fixture" "the instance did not build"; fi
# R3, THE STAMP'S HALF (E2): stamped below an enclosing repository's top, and into a linked worktree, the
# six arrive with the audit's library, so the audit runs; the settings are not touched, exit 4. Red
# first on cca963fb: the audit delivered alone, refusing SLH-AUDIT-LIBRARY.
D27_O="$D27/r3-outer"; d27_git "$D27_O" && git -C "$D27_O" commit -q --allow-empty -m o
git -C "$D27_O" worktree add -q "$D27/r3-wt" -b wt > /dev/null 2>&1
for D27_T in "$D27_O/sub" "$D27/r3-wt"; do
  # spec 0261: the trunk is answered from the feature branch a linked worktree is on
  cp "$D27/ans" "$D27/r3.ans"; [[ "$D27_T" != "$D27/r3-wt" ]] || printf 'trunk=main\n' >> "$D27/r3.ans"
  bash "$ROOT/scripts/stamp.sh" "$D27/r3.ans" "$D27_T" > "$D27/r3.log" 2>&1; D27_RC=$?
  D27_AOUT="$(env -u CLAUDE_PLUGIN_ROOT bash "$D27_T/.claude/hooks/trunk-audit.sh" "$D27_T" 2>&1)"
  if [[ "$D27_RC" -eq 4 && "$(d27_six "$D27_T")" == "this this this this this this" && "$D27_AOUT" != *SLH-AUDIT-LIBRARY* ]] \
     && [[ -z "$(git -C "$D27_O" config --get core.hooksPath)" ]]; then
    ok "0227 R3 [${D27_T##*/}]: the stamp delivers all six where it arms nothing, so the audit runs, and sets no git setting"
  else
    bad "0227 R3 [${D27_T##*/}]: the stamp delivers all six where it arms nothing, so the audit runs, and sets no git setting" \
      "rc=$D27_RC six [$(d27_six "$D27_T")] hooksPath [$(git -C "$D27_O" config --get core.hooksPath)]: $(head -n 1 <<< "$D27_AOUT" | cut -c1-200)"
  fi
done
# R4, E3: a linked worktree whose settings read armed as git reads them there exits 0, the six being this
# plugin's; with core.hooksPath unset (the control) it exits 3 and says to arm from the main worktree.
# Red first on cca963fb: rc 3 both ways.
for D27_K in armed unset; do
  D27_I="$D27/r4-$D27_K"
  if d27_inst "$D27_I" this; then
    [[ "$D27_K" == armed ]] || git -C "$D27_I/m" config --unset core.hooksPath
    D27_OUT="$(bash "$SCRIPTS/refresh-instance.sh" --apply "$D27_I/w" 2>&1)"; D27_RC=$?
    if [[ "$D27_K" == armed && "$D27_RC" -eq 0 && "$D27_OUT" == *"so the hook set delivered here is in force"* ]] \
       || [[ "$D27_K" == unset && "$D27_RC" -eq 3 && "$D27_OUT" == *"Arm from the main worktree"* ]]; then
      ok "0227 R4 [$D27_K]: a linked worktree exits $([[ "$D27_K" == armed ]] && echo 0 || echo 3) when its settings read $D27_K there"
    else
      bad "0227 R4 [$D27_K]: a linked worktree exits $([[ "$D27_K" == armed ]] && echo 0 || echo 3) when its settings read $D27_K there" "rc=$D27_RC: $(tail -n 3 <<< "$D27_OUT" | tr '\n' ' ' | cut -c1-300)"
    fi
  else bad "0227 R4 [$D27_K]: fixture" "the instance did not build"; fi
done
# R5 and R7, E5 (the baseline follows the delivery) and THE MERGE-BACK: an instance with no
# audit.baseline and no .githooks/pre-push in its history; its main worktree refreshed and committed on the
# trunk; a linked worktree on a branch cut before that commit refreshed and committed there (R5: the key
# is written there, the trunk's tip; red first on cca963fb: none); the branch merged into the trunk, the
# conflict on .claude/sdd.json resolved each way, and the trunk pushed through the delivered hooks to a
# remote seeded with the pre-upgrade main. Both resolutions push clean: main's value walks from the
# declared commit (row F3), the branch's walks from where the push meets the remote's trunk (row F2).
printf 'project_name=R7\nstack=python\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n' > "$D27/r7.ans"
for D27_K in ours theirs; do
  D27_M="$D27/r7-$D27_K/m"; mkdir -p "$D27_M/src"; d27_git "$D27_M"
  printf 'print(1)\n' > "$D27_M/src/app.py"; git -C "$D27_M" add -A && git -C "$D27_M" commit -qm seed
  bash "$ROOT/scripts/stamp.sh" "$D27/r7.ans" "$D27_M" > "$D27/r7.stamp.log" 2>&1
  jq '.scaffolded = true | .trunk = "main" | .gate_command = "true" | .gates = {commit: "", close: "true", push: "true"} | .roles = {src: "src"} | .plugin.version = "2.15.0"' \
    "$D27_M/.claude/sdd.json" > "$D27/r7.t" && mv "$D27/r7.t" "$D27_M/.claude/sdd.json"
  rm -rf "$D27_M/.githooks"; git -C "$D27_M" config --unset core.hooksPath; git -C "$D27_M" config --unset merge.ff
  git -C "$D27_M" add -A && git -C "$D27_M" commit -qm "stamped, no git-hook boundary yet"
  D27_C0="$(git -C "$D27_M" rev-parse HEAD)"
  git init -q --bare "$D27/r7-$D27_K/remote.git"; git -C "$D27_M" remote add origin "$D27/r7-$D27_K/remote.git"
  git -C "$D27_M" push -q origin main && git -C "$D27_M" fetch -q origin && git -C "$D27_M" branch feat "$D27_C0"
  git -C "$D27_M" worktree add -q "$D27/r7-$D27_K/w" feat > /dev/null 2>&1
  bash "$SCRIPTS/refresh-instance.sh" --apply "$D27_M" > "$D27/r7.rm.log" 2>&1
  git -C "$D27_M" add -A && git -C "$D27_M" commit -qm "chore: upgrade to this release (the migration commit)" > "$D27/r7.cm.log" 2>&1
  D27_U="$(git -C "$D27_M" rev-parse HEAD)"
  bash "$SCRIPTS/refresh-instance.sh" --apply "$D27/r7-$D27_K/w" > "$D27/r7.rw.log" 2>&1
  D27_WB="$(jq -r '.audit.baseline // "none"' "$D27/r7-$D27_K/w/.claude/sdd.json")"
  git -C "$D27/r7-$D27_K/w" add -A && git -C "$D27/r7-$D27_K/w" commit -qm "chore: upgrade this worktree" > "$D27/r7.cw.log" 2>&1
  D27_MRC=0; git -C "$D27_M" merge --no-ff -m "Merge feat" feat > "$D27/r7.merge.log" 2>&1 || D27_MRC=$?
  D27_CONF="$(git -C "$D27_M" diff --name-only --diff-filter=U | tr '\n' ' ')"
  git -C "$D27_M" checkout -q "--$D27_K" -- .claude/sdd.json && git -C "$D27_M" add .claude/sdd.json
  D27_CRC=0; git -C "$D27_M" commit -q --no-edit > "$D27/r7.mc.log" 2>&1 || D27_CRC=$?
  D27_PRC=0; D27_P="$(git -C "$D27_M" push origin main 2>&1)" || D27_PRC=$?
  D27_ROW=F3; D27_SINCE="${D27_C0:0:7}"; [[ "$D27_K" == ours ]] || { D27_ROW=F2; D27_SINCE="${D27_C0:0:7} (stamped, no git-hook boundary yet) (declared ${D27_U:0:7}, walked from where the pushed tip meets the remote"; }
  if [[ "$D27_K" == ours && "$D27_WB" == "$D27_U" ]]; then ok "0227 R5: a linked worktree's first delivery records audit.baseline (the trunk's tip there), as a main worktree's does"
  elif [[ "$D27_K" == ours ]]; then bad "0227 R5: a linked worktree's first delivery records audit.baseline (the trunk's tip there), as a main worktree's does" "worktree baseline [$D27_WB], trunk tip [$D27_U]"; fi
  if [[ "$D27_MRC" -ne 0 && "$D27_CONF" == ".claude/sdd.json " && "$D27_CRC" -eq 0 && "$D27_PRC" -eq 0 && "$D27_P" == *"since: $D27_SINCE"*"row $D27_ROW"* \
        && "$D27_P" == *"audited 2 commits on main: 2 clean"* && "$D27_P" != *"[SLH-"* ]]; then
    ok "0227 R7 [$D27_K]: the merge-back conflicts on .claude/sdd.json alone, and resolved with the $([[ "$D27_K" == ours ]] && echo "trunk's" || echo "branch's") baseline the trunk pushes clean through the delivered hooks (row $D27_ROW)"
  else
    bad "0227 R7 [$D27_K]: the merge-back conflicts on .claude/sdd.json alone, and resolved with the $([[ "$D27_K" == ours ]] && echo "trunk's" || echo "branch's") baseline the trunk pushes clean through the delivered hooks (row $D27_ROW)" \
      "merge rc=$D27_MRC conflicts [$D27_CONF] commit rc=$D27_CRC push rc=$D27_PRC: $(grep -E 'since:|audited|SLH-' <<< "$D27_P" | tr '\n' ' ' | cut -c1-300) $(tail -n 2 "$D27/r7.mc.log" | tr '\n' ' ' | cut -c1-200)"
  fi
done
# R6, E1: the wiring check reads each stamped hook's event and tools from the template, through the set's
# settings row, so a template whose bypass-deny matcher reads Bash|PowerShell names an instance wired on
# Bash alone as not wired (red first on cca963fb: no gap, the tool hard-coded), and an instance naming
# the template's tools in another order beside another tool reads wired. Today's template reads every
# verdict as before (the suite's wiring cases, unchanged).
D27_P="$D27/r6-plugin"; mkdir -p "$D27_P"
cp -R "$ROOT/scripts" "$ROOT/templates" "$ROOT/.claude-plugin" "$ROOT/setlist.md" "$D27_P/"
cp "$ROOT/templates/claude/settings.json.tmpl" "$D27_P/templates/claude/settings.json.tmpl" # Bash|PowerShell since spec 0228 (M23)
D27_I="$D27/r6"
if grep -q '"Bash|PowerShell"' "$D27_P/templates/claude/settings.json.tmpl" && d27_inst "$D27_I" this; then
  jq '.hooks.PreToolUse[1].matcher = "Bash"' "$D27_I/m/.claude/settings.json" > "$D27/r6.s" && mv "$D27/r6.s" "$D27_I/m/.claude/settings.json" # an instance wired before M23
  D27_OUT="$(bash "$D27_P/scripts/refresh-instance.sh" "$D27_I/m" 2>&1)"
  jq '.hooks.PreToolUse[1].matcher = "PowerShell|Other|Bash"' "$D27_I/m/.claude/settings.json" > "$D27/r6.s" && mv "$D27/r6.s" "$D27_I/m/.claude/settings.json"
  D27_OUT2="$(bash "$D27_P/scripts/refresh-instance.sh" "$D27_I/m" 2>&1)"
  if [[ "$D27_OUT" == *"THAT RUNS THEM: bypass-deny.sh"* && "$D27_OUT" == *"bypass deny on PreToolUse matching Bash|PowerShell"* && "$D27_OUT2" != *"NOT WIRED"* ]]; then
    ok "0227 R6: the wiring check asks each tool the template names, so Bash|PowerShell there names a Bash-only entry, and another order beside another tool reads wired"
  else
    bad "0227 R6: the wiring check asks each tool the template names, so Bash|PowerShell there names a Bash-only entry, and another order beside another tool reads wired" \
      "$(grep -E 'NOT WIRED|RUNS THEM|matching' <<< "$D27_OUT" | tr '\n' ' ' | cut -c1-240) | control: $(grep -E 'NOT WIRED|RUNS THEM' <<< "$D27_OUT2" | tr '\n' ' ' | cut -c1-120)"
  fi
else bad "0227 R6: fixture" "the template copy or the instance did not build"; fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 26's does
# <<< SHARD-END delivery-0227
