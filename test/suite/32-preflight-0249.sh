# Shard 32: the stamp and the refresh check before they write (spec 0249). Sourced by test/run-tests.sh.
#
# =============================================================================
# NO REFUSAL FOLLOWS A WRITE, AND ARMED ONLY OVER AN ARMED BOUNDARY. Every directory the stamp and the
# refresh write into is asked before the first write (a link on the way, a file where a directory goes,
# a directory that refuses writes); both git settings are read as git will read them after the write;
# .claude/sdd.json is built outside the target; the config is written last and ARMED is printed only
# after both settings read back. Every refusal here leaves the tree and the git config byte-identical and
# ends in one Next line. Every instance is built by the real stamp under $WORK.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S32_ANS='project_name=S32\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\n'
s32_git() { # s32_git <dir> : a repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" symbolic-ref HEAD refs/heads/main \
    && git -C "$1" config user.email s32@example.invalid && git -C "$1" config user.name S32 && git -C "$1" config commit.gpgsign false
}
s32_repo() { # s32_repo <dir> : a repository with src/ and tests/ committed, the retrofit shape
  s32_git "$1" && mkdir -p "$1/src" "$1/tests" && echo a > "$1/src/a.sh" && echo t > "$1/tests/t.sh" \
    && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm init
}
s32_snap() { # s32_snap <dir> -> every path with its type, its link target or content id, then the clone's config files
  ( cd "$1" && find . \( -path ./.git/objects -o -path ./.git/logs \) -prune -o -print | LC_ALL=C sort | while IFS= read -r p; do
      if [[ -L "$p" ]]; then printf 'L %s %s\n' "$p" "$(readlink "$p")"
      elif [[ -d "$p" ]]; then printf 'D %s\n' "$p"
      else printf 'F %s %s\n' "$p" "$(git hash-object --no-filters -- "$p" 2>/dev/null)"; fi
    done; cat .git/config .git/config.worktree 2>/dev/null )
}
s32_answers() { # s32_answers <file> <answers lines> : the base answers, design_surface=no unless the lines set it
  local x="$2"; [[ "$x" == *design_surface=* ]] || x="${x}design_surface=no\n"
  printf "$S32_ANS%b" "$x" > "$1"
}
s32_stamp() { # s32_stamp <target> <answers lines> [<PATH prefix>] -> S32_RC, S32_OUT
  s32_answers "$1.answers" "$2"
  S32_RC=0; S32_OUT="$(PATH="${3:+$3:}$PATH" bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" 2>&1)" || S32_RC=$?
}
s32_refresh() { # s32_refresh <instance> [<PATH prefix>] [report] -> S32_RC, S32_OUT
  local a=--apply; [[ "${3:-}" != report ]] || a=""
  S32_RC=0; S32_OUT="$(PATH="${2:+$2:}$PATH" bash "$ROOT/scripts/refresh-instance.sh" $a "$1" < /dev/null 2>&1)" || S32_RC=$?
}
s32_inst() { # s32_inst <dir> : a stamped, armed instance on main, committed
  s32_repo "$1" && s32_stamp "$1" 'mode=retrofit\n' && git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm stamp
}
s32_age() { # s32_age <instance> : the files the refresh delivers made to differ or removed, so it writes in each directory
  local f
  for f in .claude/hooks/scope-hook.sh .claude/hooks/regrounding-hook.sh .claude/hooks/stop-hook.sh .claude/hooks/bypass-deny.sh \
           .claude/skills/verify/SKILL.md .claude/agents/close-reviewer.md .claude/agents/qa-verifier.md .claude/agents/spec-reader.md \
           .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh; do printf '\n# older\n' >> "$1/$f"; done
  # .githooks/ gets its write from a missing library: an edited hook there is a customised layer the refresh refuses.
  git -C "$1" rm -q -- .github/CODEOWNERS .github/workflows/setlist-forge-check.yml .githooks/setlist-hook-lib.sh
  git -C "$1" add -A && git -C "$1" -c core.hooksPath=/dev/null commit -qm older
}
s32_refused() { # s32_refused <snapshot before> <dir> <text the refusal must carry> -> 0 when refused with nothing written
  [[ "$S32_RC" -eq 1 && "$S32_OUT" == *"$3"* && "$(s32_snap "$2")" == "$1" ]] \
    && [[ "$(grep -c '^Next: ' <<< "$S32_OUT")" -eq 1 && "$(tail -n 1 <<< "$S32_OUT")" == "Next: "* ]]
}
s32_why() { printf 'rc=%s identical=%s: %s' "$S32_RC" "$([[ "$(s32_snap "$2")" == "$1" ]] && echo yes || echo no)" "$(grep -v '^Next' <<< "$S32_OUT" | tail -n 1 | cut -c1-200)"; }
s32_modes_bite() { # s32_modes_bite <scratch> -> 0 when a directory without write permission refuses this uid
  mkdir -p "$1/modeprobe"; chmod 555 "$1/modeprobe"
  if ( : > "$1/modeprobe/x" ) 2>/dev/null; then chmod 755 "$1/modeprobe"; return 1; fi
  chmod 755 "$1/modeprobe"; return 0
}
s32_links_work() { # s32_links_work <scratch> -> 0 when ln -s makes a link here (Git for Windows copies by default)
  mkdir -p "$1/lnprobe-t" && ln -s "$1/lnprobe-t" "$1/lnprobe" 2>/dev/null && [[ -L "$1/lnprobe" ]]
}
s32_written_dirs() { # s32_written_dirs <instance> -> each directory a file of the stamp's record lies in, its ancestors too
  jq -r '.files | keys[]' "$1/.claude/stamp-record.json" | while IFS= read -r f; do
    while [[ "$f" == */* ]]; do f="${f%/*}"; printf '%s\n' "$f"; done
  done | LC_ALL=C sort -u
}

# >>> SHARD-BEGIN pf-dirs-0249 tier=push cost=11
if shard_region pf-dirs-0249; then
S32="$WORK/s32d"; mkdir -p "$S32"
# 1. A DIRECTORY THE STAMP WRITES INTO REFUSES WRITES (0246-L1-F1, F2): asked before the first write,
# named, nothing written. Skipped where this uid writes through a directory without write permission.
if ! s32_modes_bite "$S32"; then
  skip "0249 F1, F2: a read-only .claude/skills, .claude/agents or specs/ refuses before the first write: this uid writes through a directory without write permission"
else
  S32_BAD=""
  for S32_D in .claude/skills .claude/agents specs; do
    for S32_M in retrofit new; do
      S32_T="$S32/${S32_D//\//_}-$S32_M"
      if [[ "$S32_M" == retrofit ]]; then s32_repo "$S32_T"; S32_A='mode=retrofit\n'; else s32_git "$S32_T"; S32_A=''; fi
      mkdir -p "$S32_T/$S32_D"; S32_B="$(s32_snap "$S32_T")"; chmod 555 "$S32_T/$S32_D"
      s32_stamp "$S32_T" "$S32_A"; chmod 755 "$S32_T/$S32_D"
      s32_refused "$S32_B" "$S32_T" "cannot write in $S32_D (" || S32_BAD="$S32_BAD $S32_D $S32_M: $(s32_why "$S32_B" "$S32_T");"
    done
  done
  if [[ -z "$S32_BAD" ]]; then ok "0249 F1, F2: a read-only .claude/skills, .claude/agents or specs/ refuses before the first write, named, in mode new and retrofit"
  else bad "0249 F1, F2: a read-only .claude/skills, .claude/agents or specs/ refuses before the first write, named, in mode new and retrofit" "$S32_BAD"; fi
fi
fi; shard_region_end
# <<< SHARD-END pf-dirs-0249

# >>> SHARD-BEGIN pf-file-0249 tier=push cost=11
if shard_region pf-file-0249; then
S32="$WORK/s32f"; mkdir -p "$S32"
# 2. A FILE WHERE THE STAMP WRITES A DIRECTORY (0246-L1-F3): steering and journal were written after the
# boundary was armed, so the stamp left core.hooksPath and merge.ff set with no record. Now refused first.
S32_BAD=""
for S32_D in steering journal specs .github docs .claude/agents .claude/skills; do
  S32_T="$S32/${S32_D//\//_}"; s32_repo "$S32_T"
  mkdir -p "$(dirname "$S32_T/$S32_D")"; echo x > "$S32_T/$S32_D"
  git -C "$S32_T" add -A && git -C "$S32_T" -c core.hooksPath=/dev/null commit -qm file
  S32_B="$(s32_snap "$S32_T")"
  s32_stamp "$S32_T" 'mode=retrofit\ndesign_surface=yes\n'
  s32_refused "$S32_B" "$S32_T" "$S32_D is a file where this run writes a directory" || S32_BAD="$S32_BAD $S32_D: $(s32_why "$S32_B" "$S32_T");"
done
if [[ -z "$S32_BAD" ]]; then ok "0249 F3: a file where the stamp writes a directory refuses before the first write, nothing armed, for each of seven"
else bad "0249 F3: a file where the stamp writes a directory refuses before the first write, nothing armed, for each of seven" "$S32_BAD"; fi
fi; shard_region_end
# <<< SHARD-END pf-file-0249

# >>> SHARD-BEGIN pf-link-0249 tier=push cost=4
if shard_region pf-link-0249; then
S32="$WORK/s32l"; mkdir -p "$S32"
# 3. A STAMPED DIRECTORY THAT IS A LINK: the .gitkeep of steering, journal and a mode-new role was written
# through it, outside the repository, under ARMED. Refused, and nothing appears where the link points.
if ! s32_links_work "$S32"; then
  skip "0249 links: steering, journal and a mode-new role linked outside refuse before the first write: ln -s makes no link here"
else
  S32_BAD=""
  for S32_D in steering journal src; do
    S32_T="$S32/t-$S32_D"; S32_O="$S32/outside-$S32_D"; mkdir -p "$S32_O"
    if [[ "$S32_D" == src ]]; then s32_git "$S32_T"; S32_A=''; else s32_repo "$S32_T"; S32_A='mode=retrofit\n'; fi
    ln -s "$S32_O" "$S32_T/$S32_D"; S32_B="$(s32_snap "$S32_T")"
    s32_stamp "$S32_T" "$S32_A"
    { s32_refused "$S32_B" "$S32_T" "$S32_D is a SYMLINK" && [[ -z "$(ls -A "$S32_O")" ]]; } \
      || S32_BAD="$S32_BAD $S32_D: $(s32_why "$S32_B" "$S32_T") outside: $(ls -A "$S32_O" | tr '\n' ' ');"
  done
  if [[ -z "$S32_BAD" ]]; then ok "0249 links: steering, journal and a mode-new role linked outside refuse before the first write, nothing written outside"
  else bad "0249 links: steering, journal and a mode-new role linked outside refuse before the first write, nothing written outside" "$S32_BAD"; fi
fi
fi; shard_region_end
# <<< SHARD-END pf-link-0249

# >>> SHARD-BEGIN pf-config-0249 tier=slow cost=30
if shard_region pf-config-0249; then
S32="$WORK/s32c"; mkdir -p "$S32"
# 4. THE TWO SETTINGS, READ AS GIT WILL READ THEM (0246-L1-X1 and its shapes). A worktree value, an
# include after the clone's own value, two values in the clone's own file, a value from the command line
# or the environment: each would leave git reading another value after the stamp writes, and each is
# refused before the first write. The controls arm.
S32_BAD=""
s32_cfg() { # s32_cfg <name> <expect refuse|arm> <text> <setup command> [<env assignment>...]
  local n="$1" want="$2" txt="$3" setup="$4"; shift 4
  S32_T="$S32/$n"; s32_repo "$S32_T"; ( cd "$S32_T" && eval "$setup" ); S32_B="$(s32_snap "$S32_T")"
  s32_answers "$S32_T.answers" 'mode=retrofit\n'
  S32_RC=0; S32_OUT="$(env "$@" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" 2>&1)" || S32_RC=$?
  if [[ "$want" == refuse ]]; then
    s32_refused "$S32_B" "$S32_T" "$txt" || S32_BAD="$S32_BAD $n: $(s32_why "$S32_B" "$S32_T");"
  else
    [[ "$S32_RC" -eq 0 && "$S32_OUT" == *"git-hook boundary ARMED"* ]] || S32_BAD="$S32_BAD $n (control): rc=$S32_RC;"
  fi
}
printf '[merge]\n\tff = true\n' > "$S32/inc.cfg"
s32_cfg worktree refuse 'merge.ff = true in .git/config.worktree is read after' 'git config extensions.worktreeConfig true && git config --worktree merge.ff true' S32=1
s32_cfg include refuse "merge.ff = true in $S32/inc.cfg is read after" "git config merge.ff false && git config include.path '$S32/inc.cfg'" S32=1
s32_cfg two-ff refuse '.git/config holds 2 values of merge.ff' 'git config merge.ff true && git config --add merge.ff true' S32=1
s32_cfg two-hp refuse '.git/config holds 2 values of core.hooksPath' 'git config core.hooksPath .githooks && git config --add core.hooksPath .githooks' S32=1
s32_cfg env-ff refuse 'comes from the command line or the environment' ':' GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=merge.ff GIT_CONFIG_VALUE_0=true
s32_cfg env-param refuse 'comes from the command line or the environment' ':' "GIT_CONFIG_PARAMETERS='merge.ff'='only'"
s32_cfg env-same arm '' ':' GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=merge.ff GIT_CONFIG_VALUE_0=false
s32_cfg env-other arm '' ':' GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=other
s32_cfg include-before arm '' "git config include.path '$S32/inc.cfg' && git config merge.ff no" S32=1
s32_cfg worktree-same arm '' 'git config extensions.worktreeConfig true && git config --worktree merge.ff false' S32=1
# The refresh reads the same way before its first write.
S32_T="$S32/refresh"; s32_inst "$S32_T"; s32_age "$S32_T"
git -C "$S32_T" config extensions.worktreeConfig true && git -C "$S32_T" config --worktree merge.ff true
S32_B="$(s32_snap "$S32_T")"; s32_refresh "$S32_T"
s32_refused "$S32_B" "$S32_T" 'merge.ff = true in .git/config.worktree is read after' || S32_BAD="$S32_BAD refresh worktree: $(s32_why "$S32_B" "$S32_T");"
if [[ -z "$S32_BAD" ]]; then ok "0249 X1: a value git would read over the one written (worktree, include, two values, the environment) refuses before the first write; the controls arm"
else bad "0249 X1: a value git would read over the one written (worktree, include, two values, the environment) refuses before the first write; the controls arm" "$S32_BAD"; fi
fi; shard_region_end
# <<< SHARD-END pf-config-0249

# >>> SHARD-BEGIN pf-armed-0249 tier=push cost=11
if shard_region pf-armed-0249; then
S32="$WORK/s32a"; mkdir -p "$S32"
# 5. ARMED ONLY AFTER BOTH SETTINGS READ BACK, AND THE RECORD BEFORE THE CONFIG. A git that answers 0 to
# the merge.ff write and writes nothing, and one that fails it: no ARMED line, NOT ARMED said, the record
# present, one Next line; the remedy that line names, run as written, arms. The temporary directory the
# run was given is left empty on each way out.
S32_GIT="$(command -v git)"; S32_BAD=""
for S32_K in drop fail; do
  mkdir -p "$S32/shim-$S32_K"
  if [[ "$S32_K" == drop ]]; then S32_X='exit 0'; else S32_X='echo "error: could not lock config file" >&2; exit 255'; fi
  printf '#!/usr/bin/env bash\nl1=""; l2=""; for a in "$@"; do l2="$l1"; l1="$a"; done\nif [[ " $* " == *" config "* && "$l2" == merge.ff && "$l1" == false ]]; then %s; fi\nexec "%s" "$@"\n' "$S32_X" "$S32_GIT" > "$S32/shim-$S32_K/git"
  chmod +x "$S32/shim-$S32_K/git"
  S32_T="$S32/$S32_K"; s32_repo "$S32_T"; S32_TMP="$S32/tmp-$S32_K"; mkdir -p "$S32_TMP"
  s32_answers "$S32_T.answers" 'mode=retrofit\n'
  S32_RC=0; S32_OUT="$(PATH="$S32/shim-$S32_K:$PATH" TMPDIR="$S32_TMP" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" 2>&1)" || S32_RC=$?
  S32_NX="$(grep '^Next: ' <<< "$S32_OUT" | sed 's/.*arm from inside the repository with //; s/ (the stamped files.*//')"
  [[ "$S32_K" != drop ]] || S32_DROP_NX="$S32_NX"
  # A write git answered 0 to and then reads back otherwise is an override the arm by hand would lose to again,
  # so that Next line names the reading that finds it (the table of 0251); the failed write keeps the arm by hand.
  [[ "$S32_K" == drop && "$S32_NX" == "Next: run git config --show-origin --get-all merge.ff here to find the value that wins." ]] \
    && S32_NX="git config core.hooksPath .githooks && git config merge.ff false"
  if [[ "$S32_RC" -eq 1 && "$S32_OUT" != *"boundary ARMED"* && "$S32_OUT" == *"NOT ARMED"* && -f "$S32_T/.claude/stamp-record.json" \
        && "$(grep -c '^Next: ' <<< "$S32_OUT")" -eq 1 && -z "$(ls -A "$S32_TMP")" && "$S32_NX" == "git config core.hooksPath .githooks && git config merge.ff false" ]]; then
    ( cd "$S32_T" && bash -c "$S32_NX" ) >/dev/null 2>&1
    [[ "$(git -C "$S32_T" config --get core.hooksPath)" == .githooks && "$(git -C "$S32_T" config --type=bool --get merge.ff)" == false ]] \
      || S32_BAD="$S32_BAD $S32_K: the remedy did not arm;"
  else
    S32_BAD="$S32_BAD $S32_K: rc=$S32_RC record=$([[ -f "$S32_T/.claude/stamp-record.json" ]] && echo yes || echo no) left=$(ls -A "$S32_TMP" | tr '\n' ' ') next=[$S32_NX];"
  fi
done
# THE DROP CASE'S NEXT LINE AGAINST A REAL OVERRIDE. Every real override the stamp can meet (a worktree or
# environment value read after its write) is refused by the pre-flight before the first write, so only a git that
# answers 0 to the write and reads back otherwise reaches the drop case, and the shim above is that git. Its printed
# Next line is run here as written in a clone where git itself made the override: a worktree-level merge.ff that
# wins over the clone's own. Its output names the file that wins.
S32_T="$S32/override"; s32_repo "$S32_T"
git -C "$S32_T" config merge.ff false; git -C "$S32_T" config extensions.worktreeConfig true; git -C "$S32_T" config --worktree merge.ff true
S32_RUN="$(sed -n 's/^Next: run \(git config --show-origin --get-all merge\.ff\) here to find the value that wins\.$/\1/p' <<< "${S32_DROP_NX:-}")"
S32_SAID="$( [[ -n "$S32_RUN" ]] && cd "$S32_T" && bash -c "$S32_RUN" 2>&1)"
if [[ -n "$S32_RUN" && "$(git -C "$S32_T" config --type=bool --get merge.ff)" == true && "$(tail -n1 <<< "$S32_SAID")" == *"config.worktree"*"true" ]]; then
  ok "0249 ARMED, the drop Next line run as written against a real worktree override: it names .git/config.worktree, the file that wins"
else bad "0249 ARMED, the drop Next line run as written against a real worktree override: it names .git/config.worktree, the file that wins" "the line [${S32_DROP_NX:-}] said [$S32_SAID]"; fi
# A clean stamp and a refusal at the build leave the temporary directory empty too.
S32_T="$S32/clean"; s32_repo "$S32_T"; S32_TMP="$S32/tmp-clean"; mkdir -p "$S32_TMP"
s32_answers "$S32_T.answers" 'mode=retrofit\n'
S32_RC=0; TMPDIR="$S32_TMP" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" >/dev/null 2>&1 || S32_RC=$?
[[ "$S32_RC" -eq 0 && -z "$(ls -A "$S32_TMP")" ]] || S32_BAD="$S32_BAD clean: rc=$S32_RC left=$(ls -A "$S32_TMP" | tr '\n' ' ');"
mkdir -p "$S32/shim-jq"; S32_JQ="$(command -v jq)"
printf '#!/usr/bin/env bash\nfor a in "$@"; do [[ "$a" == *".roles.src = \\$src"* ]] && exit 5; done\nexec "%s" "$@"\n' "$S32_JQ" > "$S32/shim-jq/jq"; chmod +x "$S32/shim-jq/jq"
S32_T="$S32/build"; s32_repo "$S32_T"; s32_answers "$S32_T.answers" 'mode=retrofit\n'; S32_TMP="$S32/tmp-build"; mkdir -p "$S32_TMP"; S32_B="$(s32_snap "$S32_T")"
S32_RC=0; S32_OUT="$(PATH="$S32/shim-jq:$PATH" TMPDIR="$S32_TMP" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" 2>&1)" || S32_RC=$?
{ s32_refused "$S32_B" "$S32_T" "could not build .claude/sdd.json" && [[ -z "$(ls -A "$S32_TMP")" ]]; } || S32_BAD="$S32_BAD build: $(s32_why "$S32_B" "$S32_T");"
if [[ -z "$S32_BAD" ]]; then ok "0249 ARMED: printed only after both settings read back; a dropped or failed merge.ff write leaves the record, says NOT ARMED, and its Next line arms; no temporary left"
else bad "0249 ARMED: printed only after both settings read back; a dropped or failed merge.ff write leaves the record, says NOT ARMED, and its Next line arms; no temporary left" "$S32_BAD"; fi
fi; shard_region_end
# <<< SHARD-END pf-armed-0249

# >>> SHARD-BEGIN pf-order-0249 tier=push cost=3
if shard_region pf-order-0249; then
S32="$WORK/s32o"; mkdir -p "$S32"
# 6. THE ORDER, BY AN INJECTED FAILURE, NEVER BY FILE TIMES. A copy that fails at a session hook stops the
# run there (a failure the pre-flight cannot see, by construction): .claude/settings.json, which wires the
# session hooks, is not yet written, the config is not, and the record names what was written and nothing else.
mkdir -p "$S32/shim"
printf '#!/usr/bin/env bash\nfor a in "$@"; do case "$a" in */hooks/stop-hook.sh) l="$a" ;; esac; done\ncase "${l:-}" in */hooks/stop-hook.sh) echo "cp: injected failure" >&2; exit 1 ;; esac\nexec cp "$@"\n' > "$S32/shim/cp.in"
S32_CP="$(command -v cp)"; sed "s|exec cp|exec \"$S32_CP\"|" "$S32/shim/cp.in" > "$S32/shim/cp"; chmod +x "$S32/shim/cp"
S32_T="$S32/t"; s32_repo "$S32_T"; s32_stamp "$S32_T" 'mode=retrofit\n' "$S32/shim"
if [[ "$S32_RC" -ne 0 && -f "$S32_T/.claude/hooks/scope-hook.sh" && ! -e "$S32_T/.claude/hooks/stop-hook.sh" && ! -e "$S32_T/.claude/settings.json" \
      && "$(jq -r '.files | [has(".claude/hooks/scope-hook.sh"), has(".claude/hooks/stop-hook.sh"), has(".claude/settings.json")] | map(tostring) | join(" ")' "$S32_T/.claude/stamp-record.json" 2>/dev/null)" == "true false false" && -z "$(git -C "$S32_T" config --get core.hooksPath)" ]]; then
  ok "0249 order: a session hook that fails to copy stops the run before .claude/settings.json and the config, and the record names what was written before it"
else bad "0249 order: a session hook that fails to copy stops the run before .claude/settings.json and the config, and the record names what was written before it" "rc=$S32_RC settings=$([[ -e "$S32_T/.claude/settings.json" ]] && echo yes || echo no) record=$([[ -e "$S32_T/.claude/stamp-record.json" ]] && echo yes || echo no)"; fi
fi; shard_region_end
# <<< SHARD-END pf-order-0249

# >>> SHARD-BEGIN pf-whole-0249 tier=slow cost=134
if shard_region pf-whole-0249; then
S32="$WORK/s32w"; mkdir -p "$S32"
# 7. THE LIST IS WHOLE, BY BEHAVIOUR. Every directory a clean stamp writes into (read from its own record,
# for mode new with the design surface on and for a retrofit) is held read-only in a fresh fixture, and
# every one it creates is replaced by a file: each run refuses before the first write, naming it. The same
# for the refresh, over the directories a clean refresh of an older instance changed. A directory a later
# release writes into is covered the day it is added; one the pre-flight does not ask fails here.
S32_BAD=""; S32_N=0; S32_BITES=0; s32_modes_bite "$S32" && S32_BITES=1
for S32_M in new retrofit; do
  if [[ "$S32_M" == new ]]; then S32_A='design_surface=yes\n'; else S32_A='mode=retrofit\n'; fi
  S32_C="$S32/clean-$S32_M"; if [[ "$S32_M" == new ]]; then s32_git "$S32_C"; else s32_repo "$S32_C"; fi
  s32_stamp "$S32_C" "$S32_A"
  [[ "$S32_RC" -eq 0 ]] || { S32_BAD="$S32_BAD $S32_M: the clean stamp failed rc=$S32_RC;"; continue; }
  while IFS= read -r S32_D; do
    [[ -n "$S32_D" ]] || continue
    if [[ "$S32_BITES" -eq 1 ]]; then
      S32_N=$((S32_N + 1)); S32_T="$S32/ro-$S32_M-$S32_N"
      if [[ "$S32_M" == new ]]; then s32_git "$S32_T"; else s32_repo "$S32_T"; fi
      mkdir -p "$S32_T/$S32_D"; S32_B="$(s32_snap "$S32_T")"; chmod 555 "$S32_T/$S32_D"
      s32_stamp "$S32_T" "$S32_A"; chmod 755 "$S32_T/$S32_D"
      s32_refused "$S32_B" "$S32_T" "cannot write in $S32_D (" || S32_BAD="$S32_BAD $S32_M read-only $S32_D: $(s32_why "$S32_B" "$S32_T");"
    fi
    if [[ "$S32_M" == new || ( "$S32_D" != src && "$S32_D" != tests && "$S32_D" != src/* && "$S32_D" != tests/* ) ]]; then
      S32_N=$((S32_N + 1)); S32_T="$S32/file-$S32_M-$S32_N"
      if [[ "$S32_M" == new ]]; then s32_git "$S32_T"; else s32_repo "$S32_T"; fi
      mkdir -p "$(dirname "$S32_T/$S32_D")"; echo x > "$S32_T/$S32_D"; S32_B="$(s32_snap "$S32_T")"
      s32_stamp "$S32_T" "$S32_A"
      s32_refused "$S32_B" "$S32_T" "$S32_D is a file where this run writes a directory" || S32_BAD="$S32_BAD $S32_M file $S32_D: $(s32_why "$S32_B" "$S32_T");"
    fi
  done <<< "$(s32_written_dirs "$S32_C")"
done
# The refresh: the directories a clean refresh of an older instance wrote into.
S32_C="$S32/rclean"; s32_inst "$S32_C"; s32_age "$S32_C"; s32_refresh "$S32_C"
# The directory each changed file lies in (its ancestors exist already, and a mode bit on one of them
# does not stop a write below it).
S32_RD="$(git -C "$S32_C" status --porcelain --untracked-files=all | sed 's/^...//' | while IFS= read -r f; do [[ "$f" != */* ]] || printf '%s\n' "${f%/*}"; done | LC_ALL=C sort -u)"
[[ -n "$S32_RD" ]] || S32_BAD="$S32_BAD refresh: the clean refresh changed nothing;"
while IFS= read -r S32_D; do
  [[ -n "$S32_D" && "$S32_BITES" -eq 1 ]] || continue
  S32_N=$((S32_N + 1)); S32_T="$S32/rro-$S32_N"; s32_inst "$S32_T"; s32_age "$S32_T"
  mkdir -p "$S32_T/$S32_D"; S32_B="$(s32_snap "$S32_T")"; chmod 555 "$S32_T/$S32_D"
  s32_refresh "$S32_T"; chmod 755 "$S32_T/$S32_D"
  s32_refused "$S32_B" "$S32_T" "cannot write in $S32_D (" || S32_BAD="$S32_BAD refresh read-only $S32_D: $(s32_why "$S32_B" "$S32_T");"
done <<< "$S32_RD"
S32_W="$(printf '%s ' $(s32_written_dirs "$S32/clean-new"))"
if [[ -z "$S32_BAD" && "$S32_N" -gt 0 ]]; then ok "0249 the list is whole: each directory a clean stamp (new, retrofit) or refresh writes into, read-only or a file, refuses before the first write ($S32_N runs; mode new writes into: $S32_W)"
else bad "0249 the list is whole: each directory a clean stamp (new, retrofit) or refresh writes into, read-only or a file, refuses before the first write" "runs=$S32_N:$S32_BAD"; fi
[[ -z "$S32_RD" ]] || printf '       the refresh writes into: %s\n' "$(printf '%s ' $S32_RD)"
[[ "$S32_BITES" -eq 1 ]] || skip "0249 the list is whole, the read-only half: this uid writes through a directory without write permission"
fi; shard_region_end
# <<< SHARD-END pf-whole-0249

# >>> SHARD-BEGIN pf-refresh-0249 tier=push cost=14
if shard_region pf-refresh-0249; then
S32="$WORK/s32r"; mkdir -p "$S32"
# 8. THE REFRESH, A DIRECTORY THAT REFUSES WRITES (0242-c): .claude/hooks named no cause, and with .claude
# itself read-only the refresh delivered everything, armed, then blamed jq. Both refused before the first
# write, the directory and the sandbox named, nothing changed.
if ! s32_modes_bite "$S32"; then
  skip "0249 0242-c: the refresh with .claude/hooks or .claude read-only refuses before the first write: this uid writes through a directory without write permission"
else
  S32_BAD=""
  for S32_D in .claude/hooks .claude; do
    S32_T="$S32/${S32_D//\//_}"; s32_inst "$S32_T"; s32_age "$S32_T"; S32_B="$(s32_snap "$S32_T")"; chmod 555 "$S32_T/$S32_D"
    s32_refresh "$S32_T"; chmod 755 "$S32_T/$S32_D"
    { s32_refused "$S32_B" "$S32_T" "cannot write in $S32_D (" && [[ "$S32_OUT" == *"nothing has been changed. Claude Code's Bash sandbox is documented to protect"* && "$S32_OUT" != *"once jq works"* ]]; } \
      || S32_BAD="$S32_BAD $S32_D: $(s32_why "$S32_B" "$S32_T");"
  done
  if [[ -z "$S32_BAD" ]]; then ok "0249 0242-c: the refresh with .claude/hooks or .claude read-only refuses before the first write, the directory and the sandbox named"
  else bad "0249 0242-c: the refresh with .claude/hooks or .claude read-only refuses before the first write, the directory and the sandbox named" "$S32_BAD"; fi
fi
fi; shard_region_end
# <<< SHARD-END pf-refresh-0249

# >>> SHARD-BEGIN pf-msys-0249 tier=push cost=4
if shard_region pf-msys-0249; then
S32="$WORK/s32m"; mkdir -p "$S32"
# 9. A VALUE THAT BEGINS WITH A SLASH, HANDED TO A NATIVE jq (row 34). Git for Windows converts an
# argument that begins /c/ to C:/ on its way to a native program; a stand-in does the same here. The four
# values the stamp writes to .claude/sdd.json that may begin with a slash read back as given.
mkdir -p "$S32/shim"; S32_JQ="$(command -v jq)"
printf '#!/usr/bin/env bash\na=(); for x in "$@"; do case "$x" in /[a-zA-Z]/*) x="$(printf %%s "${x:1:1}" | tr a-z A-Z):/${x:3}" ;; esac; a+=("$x"); done\nexec "%s" "${a[@]}"\n' "$S32_JQ" > "$S32/shim/jq"
chmod +x "$S32/shim/jq"
S32_T="$S32/t"; s32_repo "$S32_T"
printf 'project_name=S32\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=/c/pm\nexecution_model=/c/em\nmode=retrofit\ndesign_surface=no\nsystem_spec=/c/work/system/SPEC.md\nuser_email=/c/x\n' > "$S32_T.answers"
S32_RC=0; S32_OUT="$(PATH="$S32/shim:$PATH" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" 2>&1)" || S32_RC=$?
S32_GOT="$(jq -c '[.system_spec, .identity.user_email, .models.planning, .models.execution]' "$S32_T/.claude/sdd.json" 2>/dev/null)"
if [[ "$S32_RC" -eq 0 && "$S32_OUT" == *"git-hook boundary ARMED"* && "$S32_GOT" == '["/c/work/system/SPEC.md","/c/x","/c/pm","/c/em"]' ]]; then
  ok "0249 row 34: system_spec, user_email and both model ids beginning /c/ read back as given through a converting jq"
else bad "0249 row 34: system_spec, user_email and both model ids beginning /c/ read back as given through a converting jq" "rc=$S32_RC got=$S32_GOT: $(tail -n 2 <<< "$S32_OUT" | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END pf-msys-0249

# >>> SHARD-BEGIN pf-spelling-0249 tier=push cost=22
if shard_region pf-spelling-0249; then
S32="$WORK/s32s"; mkdir -p "$S32"
# 10. A DIRECTORY EVERY HOOK READS, TRACKED UNDER ANOTHER SPELLING (0242-a, 0242-b). Built from the index,
# so it reads the same on every filesystem: the refresh names it in report mode and under --apply, and
# the exit is what it would be without it. The control names nothing.
S32_BAD=""
S32_T="$S32/t"; s32_inst "$S32_T"
S32_H="$(printf 'x\n' | git -C "$S32_T" hash-object -w --stdin)"
git -C "$S32_T" update-index --add --cacheinfo "100644,$S32_H,Specs/Readme.md" && git -C "$S32_T" -c core.hooksPath=/dev/null commit -qm Specs
S32_C="$S32/c"; s32_inst "$S32_C"
for S32_MODE in report apply; do
  s32_refresh "$S32_C" '' "$S32_MODE"; S32_CRC="$S32_RC"; S32_COUT="$S32_OUT"
  s32_refresh "$S32_T" '' "$S32_MODE"
  [[ "$S32_OUT" == *"this repository tracks Specs/, a case variant of specs/"* && "$S32_OUT" == *"git mv Specs specs.tmp && git mv specs.tmp specs"* \
     && "$S32_RC" -eq "$S32_CRC" && "$S32_COUT" != *"a case variant of"* ]] || S32_BAD="$S32_BAD $S32_MODE: rc=$S32_RC control rc=$S32_CRC;"
done
if [[ -z "$S32_BAD" ]]; then ok "0249 0242-a, b: a tracked Specs/ is named by the refresh in both modes with the two-step rename, the exit unchanged; the control names nothing"
else bad "0249 0242-a, b: a tracked Specs/ is named by the refresh in both modes with the two-step rename, the exit unchanged; the control names nothing" "$S32_BAD"; fi
fi; shard_region_end
# <<< SHARD-END pf-spelling-0249

# >>> SHARD-BEGIN pf-newline-0249 tier=push cost=20
if shard_region pf-newline-0249; then
S32="$WORK/s32n"; mkdir -p "$S32"
# 11. A FOREIGN HOOK NAME CARRYING A NEWLINE IS ONE NAME (row 30). Read one name per line, x<newline>pre-push
# invented a delivered name: an armed instance refused to refresh, and a stamp below the worktree top
# withheld the whole set. Read whole, it is an extra name, as x-pre-push is.
case "${OSTYPE:-}" in
  msys*|cygwin*) skip "0249 row 30: a foreign hook name carrying a newline is one name: a file name carrying a newline is mapped on disk by MSYS here" ;;
  *)
  S32_BAD=""; S32_NL='x
pre-push'
  S32_I=0
  for S32_N in "$S32_NL" x-pre-push; do
    S32_I=$((S32_I + 1)); S32_T="$S32/a-$S32_I"; s32_inst "$S32_T"; git -C "$S32_T" config core.hooksPath .githooks; git -C "$S32_T" config merge.ff false
    printf '#!/bin/sh\nexit 0\n' > "$S32_T/.githooks/$S32_N"; chmod +x "$S32_T/.githooks/$S32_N"
    s32_refresh "$S32_T"
    [[ "$S32_RC" -eq 0 && "$S32_OUT" != *"refusing to arm"* ]] || S32_BAD="$S32_BAD armed refresh, name $S32_I of 2: rc=$S32_RC;"
  done
  S32_T="$S32/top"; s32_git "$S32_T"; mkdir -p "$S32_T/sub/.githooks" "$S32_T/sub/src" "$S32_T/sub/tests"; echo a > "$S32_T/sub/src/a.sh"; echo t > "$S32_T/sub/tests/t.sh"
  git -C "$S32_T" add -A && git -C "$S32_T" -c core.hooksPath=/dev/null commit -qm s
  printf '#!/bin/sh\nexit 0\n' > "$S32_T/sub/.githooks/$S32_NL"; chmod +x "$S32_T/sub/.githooks/$S32_NL"
  s32_stamp "$S32_T/sub" 'mode=retrofit\n'
  [[ "$S32_RC" -eq 4 && "$S32_OUT" != *"NONE of the hook set"* && -f "$S32_T/sub/.githooks/pre-push" ]] || S32_BAD="$S32_BAD below the top: rc=$S32_RC;"
  if [[ -z "$S32_BAD" ]]; then ok "0249 row 30: a foreign hook name carrying a newline is one name: the armed refresh proceeds as for x-pre-push, and the stamp below the top delivers the set"
  else bad "0249 row 30: a foreign hook name carrying a newline is one name: the armed refresh proceeds as for x-pre-push, and the stamp below the top delivers the set" "$S32_BAD"; fi
  ;;
esac
fi; shard_region_end
# <<< SHARD-END pf-newline-0249

# >>> SHARD-BEGIN pf-second-0249 tier=push cost=9
if shard_region pf-second-0249; then
S32="$WORK/s32x"; mkdir -p "$S32"
# 13. THE SECOND READING'S SHAPES. A key with no value is true to git: in the worktree file, or in
# GIT_CONFIG_PARAMETERS, it would win over the stamp's merge.ff=false, so it refuses before the first write.
# A mode-new stamp onto a relative target that does not exist yet is asked where it will be created, and
# stamps as before. A journal linked to a directory that already holds something gets no .gitkeep, so
# nothing is written through the link, and the stamp arms as before.
S32_BAD=""
S32_T="$S32/valueless"; s32_repo "$S32_T"; git -C "$S32_T" config extensions.worktreeConfig true; printf '[merge]\n\tff\n' >> "$S32_T/.git/config.worktree"
S32_B="$(s32_snap "$S32_T")"; s32_stamp "$S32_T" 'mode=retrofit\n'
s32_refused "$S32_B" "$S32_T" 'merge.ff = true in .git/config.worktree is read after' || S32_BAD="$S32_BAD valueless worktree key: $(s32_why "$S32_B" "$S32_T");"
S32_T="$S32/valueless-env"; s32_repo "$S32_T"; S32_B="$(s32_snap "$S32_T")"; s32_answers "$S32_T.answers" 'mode=retrofit\n'
S32_RC=0; S32_OUT="$(GIT_CONFIG_PARAMETERS="'merge.ff'" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" 2>&1)" || S32_RC=$?
s32_refused "$S32_B" "$S32_T" 'comes from the command line or the environment' || S32_BAD="$S32_BAD valueless environment key: $(s32_why "$S32_B" "$S32_T");"
s32_answers "$S32/rel.answers" ''
S32_RC=0; S32_OUT="$(cd "$S32" && bash "$ROOT/scripts/stamp.sh" rel.answers relnew 2>&1)" || S32_RC=$?
[[ "$S32_RC" -eq 0 && -f "$S32/relnew/.claude/stamp-record.json" ]] || S32_BAD="$S32_BAD relative new target: rc=$S32_RC: $(tail -n 1 <<< "$S32_OUT" | cut -c1-160);"
if s32_links_work "$S32"; then
  S32_T="$S32/linkfull"; s32_repo "$S32_T"; mkdir -p "$S32/journal-outside"; echo note > "$S32/journal-outside/n.md"; ln -s "$S32/journal-outside" "$S32_T/journal"
  s32_stamp "$S32_T" 'mode=retrofit\n'
  [[ "$S32_RC" -eq 0 && "$S32_OUT" == *"git-hook boundary ARMED"* && "$(ls -A "$S32/journal-outside")" == n.md ]] || S32_BAD="$S32_BAD journal linked to a full directory: rc=$S32_RC;"
fi
if [[ -z "$S32_BAD" ]]; then ok "0249 second reading: a valueless merge.ff refuses first; a relative new target and a journal linked to a full directory stamp as before"
else bad "0249 second reading: a valueless merge.ff refuses first; a relative new target and a journal linked to a full directory stamp as before" "$S32_BAD"; fi
fi; shard_region_end
# <<< SHARD-END pf-second-0249

# >>> SHARD-BEGIN pf-global-0249 tier=slow cost=46
if shard_region pf-global-0249; then
S32="$WORK/s32g"; mkdir -p "$S32"
# 14. A VALUE READ BEFORE THE ONE GIT USES NEVER FAILS THE READ-BACK. Every run here has a scratch HOME of
# its own (its global file and its XDG file), no system file and no environment config, so the machine's
# own config is never read. A global merge.ff = only (a documented value) or merge.ff = sometimes (no
# boolean to git) stands before the clone's own false, which wins: the stamp arms, a second stamp and the
# refresh read as without it. A worktree value and the environment, read after the clone's own, still
# refuse before the first write; the two stand-ins still read NOT ARMED.
s32g() { # s32g <home> <command...> : the command with only <home>'s config read
  local h="$1"; shift
  env -u GIT_CONFIG_GLOBAL -u GIT_CONFIG_PARAMETERS -u GIT_CONFIG_COUNT -u XDG_CONFIG_HOME HOME="$h" GIT_CONFIG_NOSYSTEM=1 "$@"
}
s32g_home() { # s32g_home <home> <global|xdg|none> <value> : a scratch HOME with merge.ff in that file
  mkdir -p "$1/.config/git"
  case "$2" in global) printf '[merge]\n\tff = %s\n' "$3" > "$1/.gitconfig" ;; xdg) printf '[merge]\n\tff = %s\n' "$3" > "$1/.config/git/config" ;; esac
}
s32g_stamp() { # s32g_stamp <home> <target> [<PATH prefix>] -> S32_RC, S32_OUT
  s32_answers "$2.answers" 'mode=retrofit\n'
  S32_RC=0; S32_OUT="$(PATH="${3:+$3:}$PATH" s32g "$1" bash "$ROOT/scripts/stamp.sh" "$2.answers" "$2" 2>&1)" || S32_RC=$?
}
s32g_armed() { [[ "$S32_RC" -eq 0 && "$S32_OUT" == *"git-hook boundary ARMED"* && "$S32_OUT" != *"NOT ARMED"* ]]; }
S32_BAD=""
s32g_home "$S32/h0" none ''
for S32_K in global:only xdg:only global:sometimes; do
  S32_H="$S32/h-${S32_K/:/-}"; s32g_home "$S32_H" "${S32_K%%:*}" "${S32_K#*:}"
  S32_T="$S32/t-${S32_K/:/-}"; s32_repo "$S32_T"; s32g_stamp "$S32_H" "$S32_T"
  s32g_armed || S32_BAD="$S32_BAD fresh stamp, $S32_K: rc=$S32_RC: $(grep -v '^Next' <<< "$S32_OUT" | tail -n 1 | cut -c1-160);"
  [[ "$(s32g "$S32_H" git -C "$S32_T" config --get merge.ff)" == false ]] || S32_BAD="$S32_BAD fresh stamp, $S32_K: the value git uses is not false;"
done
# A second stamp over the armed instance, and the refresh --apply of an aged one: the same rc, and the
# refresh the same report, with the global value and without it.
S32_H="$S32/h-global-only"
for S32_W in 0 1; do
  S32_HW="$S32/h0"; [[ "$S32_W" -eq 0 ]] || S32_HW="$S32_H"
  S32_T="$S32/two-$S32_W"; s32_repo "$S32_T"; s32g_stamp "$S32_HW" "$S32_T"
  git -C "$S32_T" add -A && git -C "$S32_T" -c core.hooksPath=/dev/null commit -qm stamp
  s32g_stamp "$S32_HW" "$S32_T"; eval "S32_RC2_$S32_W=\$S32_RC"
  S32_T="$S32/age-$S32_W"; s32_repo "$S32_T"; s32g_stamp "$S32_HW" "$S32_T"
  git -C "$S32_T" add -A && git -C "$S32_T" -c core.hooksPath=/dev/null commit -qm stamp; s32_age "$S32_T"
  S32_RC=0; S32_OUT="$(s32g "$S32_HW" bash "$ROOT/scripts/refresh-instance.sh" --apply "$S32_T" < /dev/null 2>&1)" || S32_RC=$?
  # The paths and the commit ids differ by construction (two instances, two clocks); the rest must not.
  S32_OUT="${S32_OUT//"$S32_T"/X}"; S32_OUT="$(sed -E 's/[0-9a-f]{40}/H/g; s/[0-9a-f]{7,12}/H/g' <<< "$S32_OUT")"
  eval "S32_RR_$S32_W=\$S32_RC"; eval "S32_RO_$S32_W=\$S32_OUT"
done
[[ "$S32_RC2_0" == "$S32_RC2_1" ]] || S32_BAD="$S32_BAD second stamp: rc $S32_RC2_1 with the global value, $S32_RC2_0 without;"
[[ "$S32_RR_0" == "$S32_RR_1" && "$S32_RO_0" == "$S32_RO_1" ]] \
  || S32_BAD="$S32_BAD refresh --apply: rc $S32_RR_1 with the global value, $S32_RR_0 without; $(diff <(printf '%s\n' "$S32_RO_0") <(printf '%s\n' "$S32_RO_1") | grep '^[<>]' | head -n 2 | cut -c1-160 | tr '\n' ' ');"
# Controls, with the global value present: the worktree file and the environment still refuse before the
# first write; the clone's own one value of only is replaced and arms.
S32_T="$S32/wt"; s32_repo "$S32_T"; git -C "$S32_T" config extensions.worktreeConfig true; git -C "$S32_T" config --worktree merge.ff only
S32_B="$(s32_snap "$S32_T")"; s32g_stamp "$S32_H" "$S32_T"
s32_refused "$S32_B" "$S32_T" 'in .git/config.worktree is read after' || S32_BAD="$S32_BAD worktree only: $(s32_why "$S32_B" "$S32_T");"
S32_T="$S32/env"; s32_repo "$S32_T"; S32_B="$(s32_snap "$S32_T")"; s32_answers "$S32_T.answers" 'mode=retrofit\n'
S32_RC=0; S32_OUT="$(s32g "$S32_H" env GIT_CONFIG_PARAMETERS="'merge.ff'='true'" bash "$ROOT/scripts/stamp.sh" "$S32_T.answers" "$S32_T" 2>&1)" || S32_RC=$?
s32_refused "$S32_B" "$S32_T" 'comes from the command line or the environment' || S32_BAD="$S32_BAD environment true: $(s32_why "$S32_B" "$S32_T");"
S32_T="$S32/own"; s32_repo "$S32_T"; git -C "$S32_T" config merge.ff only; s32g_stamp "$S32_H" "$S32_T"
s32g_armed || S32_BAD="$S32_BAD own only: rc=$S32_RC;"
# The two stand-ins, with the global value present: still NOT ARMED.
S32_GIT="$(command -v git)"
for S32_K in drop fail; do
  mkdir -p "$S32/shim-$S32_K"
  if [[ "$S32_K" == drop ]]; then S32_X='exit 0'; else S32_X='echo "error: could not lock config file" >&2; exit 255'; fi
  printf '#!/usr/bin/env bash\nl1=""; l2=""; for a in "$@"; do l2="$l1"; l1="$a"; done\nif [[ " $* " == *" config "* && "$l2" == merge.ff && "$l1" == false ]]; then %s; fi\nexec "%s" "$@"\n' "$S32_X" "$S32_GIT" > "$S32/shim-$S32_K/git"
  chmod +x "$S32/shim-$S32_K/git"
  S32_T="$S32/shim-t-$S32_K"; s32_repo "$S32_T"; s32g_stamp "$S32_H" "$S32_T" "$S32/shim-$S32_K"
  [[ "$S32_RC" -eq 1 && "$S32_OUT" == *"NOT ARMED"* && "$S32_OUT" != *"boundary ARMED"* ]] || S32_BAD="$S32_BAD stand-in $S32_K: rc=$S32_RC;"
done
if [[ -z "$S32_BAD" ]]; then ok "0249 C2 F1: a global or XDG merge.ff git uses no more (only, sometimes) never fails the read-back: the stamp arms, a second stamp and the refresh read as without it; later values still refuse first, the stand-ins read NOT ARMED"
else bad "0249 C2 F1: a global or XDG merge.ff git uses no more (only, sometimes) never fails the read-back: the stamp arms, a second stamp and the refresh read as without it; later values still refuse first, the stand-ins read NOT ARMED" "$S32_BAD"; fi
fi; shard_region_end
# <<< SHARD-END pf-global-0249

# >>> SHARD-BEGIN pf-gates-0249 tier=push cost=29
if shard_region pf-gates-0249; then
# 12. THE GATES BLOCK A REFRESH FINDS: none is given the three tiers, a whole one stands, and one that is
# there and malformed keeps the bytes a person wrote.
S32_G="$WORK/s32-gates"; mkdir -p "$S32_G"; s32_repo "$S32_G/base"; s32_stamp "$S32_G/base" 'mode=retrofit\n'; S32_BAD=""; S32_N=0
[[ "$S32_RC" -eq 0 ]] || S32_BAD=" the stamp: rc $S32_RC;"
for S32_J in 'del(.gates)' '.gates = null' '.gates = {"commit":"","close":"a","push":"b"}' '.gates = []' '.gates = {"commit":1,"close":"a","push":"b"}'; do
  S32_N=$((S32_N + 1)); S32_D="$S32_G/i$S32_N"; cp -R "$S32_G/base" "$S32_D"; jq "$S32_J" "$S32_G/base/.claude/sdd.json" > "$S32_D/.claude/sdd.json"
  S32_WAS="$(jq -c .gates "$S32_D/.claude/sdd.json")"; s32_refresh "$S32_D"; S32_IS="$(jq -c .gates "$S32_D/.claude/sdd.json" 2>&1)"
  if [[ "$S32_WAS" == null ]]; then
    jq -e '.gates | [.commit, .close, .push] | all(.[]; type == "string")' "$S32_D/.claude/sdd.json" >/dev/null 2>&1 && [[ "$S32_RC" -eq 0 ]] || S32_BAD="$S32_BAD [$S32_J] rc $S32_RC, now $S32_IS;"
  else [[ "$S32_IS" == "$S32_WAS" ]] || S32_BAD="$S32_BAD [$S32_J] now $S32_IS;"; fi
done
if [[ -z "$S32_BAD" ]]; then ok "0249 row 60: a refresh gives an instance with no gates block the three tiers, and leaves a whole one and a malformed one as they are"
else bad "0249 row 60: a refresh gives an instance with no gates block the three tiers, and leaves a whole one and a malformed one as they are" "$S32_BAD"; fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 31 does
# <<< SHARD-END pf-gates-0249
