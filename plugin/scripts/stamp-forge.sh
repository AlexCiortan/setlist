# shellcheck shell=bash

[[ "${BASH_SOURCE[0]}" != "$0" ]] || { printf '%s\n' "stamp-forge.sh: [ST-USAGE] this file is read by stamp.sh and is not run alone. Nothing has been written." "Next: run /setlist-sdd:new, which runs stamp.sh." >&2; exit 2; }
FORGE_FILES=(".github/workflows/setlist-forge-check.yml:templates/root/.github/workflows/setlist-forge-check.yml"
  ".claude/hooks/forge-check.sh:scripts/forge-check.sh"
  ".githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh")
FORGE_CFG=".claude/sdd.json"; FORGE_REC=".claude/stamp-record.json"

[[ "$(git -C "$TARGET" rev-parse --is-bare-repository 2>/dev/null)" != true ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check to an existing repository's files, and $TARGET_SHOWN is a bare repository, which has no working tree to add them to. Nothing has been written." "clone it, and run the stamp again with the clone as its target."
git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  && [[ "$(git -C "$TARGET" rev-parse --show-toplevel 2>/dev/null)" -ef "$TARGET" ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check to an existing repository, and $TARGET_SHOWN is not the top of one. Nothing has been written." "run the stamp again with the top of the repository's working tree as its target."

git -C "$TARGET" rev-parse --verify -q 'HEAD^{commit}' >/dev/null 2>&1 || [[ -n "$(git -C "$TARGET" for-each-ref --count=1 2>/dev/null)" ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check in a pull request onto the trunk, and $TARGET_SHOWN has no commit yet, so it has no trunk. Nothing has been written." "make the first commit on the branch pull requests will merge onto, then run the stamp again on a branch of it."

FT="$TRUNK_ANSWER"
if [[ -n "$FT" ]]; then
  git check-ref-format --branch "$FT" >/dev/null 2>&1 \
    || die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' is not a name git takes for a branch. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again."
  setlist_ref_there "$TARGET" "refs/heads/$FT" || setlist_ref_there "$TARGET" "refs/remotes/origin/$FT" \
    || die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' is neither a local branch of this clone nor origin's branch of that name, so the check would guard a branch that is not here. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, spelled as git branch -a shows it here, then run the stamp again."
  FT_FROM="answered"
  branch_twins "$FT" refs/heads/ refs/remotes/origin/; FT_TWINS="$TWINS"
  if [[ -n "$FT_TWINS" ]]; then
    if [[ "$(printf '%s\n' "$FT_TWINS" | wc -l | tr -d ' ')" -eq 1 ]]; then
      FT_FROM="answered as '$FT', recorded as the branch is spelled"; FT="$FT_TWINS"
    else
      die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' matches branches only in case: $(setlist_shown text "$(printf '%s' "$FT_TWINS" | tr '\n' ' ')"). Nothing has been written." "set trunk in .claude/stamp-answers.txt to one of them as git branch -a spells it, then run the stamp again."
    fi
  fi
else
  stamp_symref refs/remotes/origin/HEAD; FT="${STAMP_SYMREF#origin/}"; FT_FROM="origin's default branch"
  if [[ -z "$FT" ]]; then
    stamp_symref HEAD; FT_HEAD="$STAMP_SYMREF"
    FT_N="$(git -C "$TARGET" for-each-ref --format=x refs/heads 2>/dev/null | wc -l | tr -d ' ')"
    [[ -n "$FT_HEAD" && "$FT_N" == 1 ]] \
      || die "[ST-ANSWER-INVALID] answers: no trunk is given, this clone has no remote default branch, and the branch checked out is not the only local branch, so the trunk cannot be told from a feature branch. Nothing has been written." "set trunk= in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again."
    FT="$FT_HEAD"; FT_FROM="the only local branch"
  fi
  git check-ref-format --branch "$FT" >/dev/null 2>&1 \
    || die "[ST-ANSWER-INVALID] answers: the trunk read from this clone ('$(setlist_shown text "$FT")') is not a name git takes for a branch. Nothing has been written." "set trunk= in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again."
fi

FC_COLL=""
for __e in "${FORGE_FILES[@]}" "$FORGE_CFG:" "$FORGE_REC:"; do
  __d="${__e%%:*}"
  [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] && ! run_ours "$__d" && FC_COLL="$FC_COLL $__d"
done
if [[ "$FC_COLL" == " .claude/sdd.json" && ! -e "$TARGET/.githooks/pre-push" && ! -e "$TARGET/.claude/hooks/trunk-audit.sh" ]]; then
  die "[ST-TARGET-NOT-EMPTY] refusing to add the forge check: .claude/sdd.json already exists and nothing else of a stamp is here, which is what /setlist-sdd:remove leaves. Added over it, the pull request would be judged under that config and refused. Nothing has been written." "delete .claude/sdd.json in a pull request of its own and merge it, then run the add on a branch of the trunk and open the pull request that adds the check."
fi
FC_INST=""; [[ "$FC_COLL " != *" .claude/sdd.json "* ]] || FC_INST=" A repository that has .claude/sdd.json is an instance, and an instance is not stamped down to the check alone."
[[ -z "$FC_COLL" ]] || die "[ST-TARGET-NOT-EMPTY] refusing to add the forge check: these paths already exist:$FC_COLL.$FC_INST Nothing has been written." "where an add that was stopped left them (git status lists them as untracked), delete them and run the stamp again; else move the named paths aside, or keep the instance and run /setlist-sdd:upgrade in it."
FC_MORE="$(setlist_forge_carries_more "$TARGET")" || FC_MORE=""
[[ "$SETLIST_RUN_OURS" -eq 0 ]] || FC_MORE="" # what an add of this note that was stopped wrote is its own
if [[ "$FC_MORE" != *"core.hooksPath is set to .githooks"* ]] && setlist_runs_githooks "$TARGET"; then FC_MORE="${FC_MORE:+$FC_MORE; }core.hooksPath reads .githooks here, set outside the clone's own config"; fi
if [[ -n "$FC_MORE" ]]; then
  FC_NEXT=""
  [[ "$FC_MORE" != *"stamp-record.json"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }a stamp record here means a stamp of this plugin is in place: run /setlist-sdd:upgrade there, or delete .claude/stamp-record.json in a pull request of its own where no stamp is in use"
  [[ "$FC_MORE" != *"core.hooksPath is set to .githooks"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }move the hooks this repository keeps in .githooks to a directory of their own and point core.hooksPath at it, or unset it where .githooks holds none of them (git config --unset core.hooksPath)"
  [[ "$FC_MORE" != *"set outside the clone's own config"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }git config --show-origin --get core.hooksPath names where the value is set: change or unset it there, or give this clone its own (git config core.hooksPath, and the directory its hooks are in)"
  [[ "$FC_MORE" != *".githooks/pre-push is present"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }move .githooks/pre-push and the hooks beside it to a directory of their own and point core.hooksPath there"
  [[ "$FC_MORE" != *"trunk-audit.sh is present"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }.claude/hooks/trunk-audit.sh has no .claude/sdd.json beside it, so it is no instance /setlist-sdd:upgrade refreshes: move it to a directory of its own where this repository keeps it as its own audit, or delete it in a pull request of its own where nothing runs it"
  die "[ST-FORGE-CARRIES-MORE] refusing to add the forge check: $FC_MORE. The forge check alone is added only where core.hooksPath is not .githooks, .githooks holds no pre-push hook and .claude/hooks holds no trunk audit, since every later reader reads the forge set as the five files and no more. Nothing has been written." "for what was found: ${FC_NEXT}; then run the stamp again where the add is still wanted."
fi
setlist_hook_set_profile forge

FC_DIRS=""
for __d in .github .github/workflows .claude .claude/hooks .githooks; do
  { [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] && [[ $'\n'"$SETLIST_RUN_DIRS" != *$'\n'"$__d"$'\n'* ]] && ! setlist_run_fresh "$TARGET" "$__d"; } || FC_DIRS="$FC_DIRS$__d"$'\n'
done
FC_WRITES=()
for __e in "${FORGE_FILES[@]}" "$FORGE_CFG:" "$FORGE_REC:"; do FC_WRITES+=("${__e%%:*}"); done
PF_HITS="$(setlist_write_preflight "$TARGET" "${FC_WRITES[@]}")" || true # fail-open-ok: the hits are the answer, read on the next lines
if ! printf '%s' "$PF_HITS" | grep -q '^link|'; then
  FC_UNSAFE="$(setlist_hook_set_unsafe "$TARGET")"
  [[ -z "$FC_UNSAFE" ]] || PF_HITS="${PF_HITS}hookset|$FC_UNSAFE"$'\n'
fi
if [[ -n "$PF_HITS" ]]; then
  setlist_preflight_refusal stamp.sh "nothing has been written." "run the stamp again" "$PF_HITS"
  # shellcheck disable=SC2034  # read by the way out of stamp.sh, which sources this file
  STAMP_SAID=1; exit 1
fi
FC_NIL="Nothing has been written."; [[ "$SETLIST_RUN_OURS" -eq 1 ]] || FC_NIL="Nothing has been written, so nothing of the forge check is left here." # what a stop before the first write says
CONFIG_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/setlist-stamp.XXXXXX")" \
  || die "[ST-NO-TMPDIR] could not make a temporary directory to build .claude/sdd.json in; nothing has been written." "point TMPDIR at a writable directory, then run the stamp again."
fc_src() { # fc_src <path> -> FC_S, the file that holds what this run writes there
  local e; FC_S="$CONFIG_BUILD_DIR/${1##*/}"
  for e in "${FORGE_FILES[@]}"; do [[ "${e%%:*}" != "$1" ]] || FC_S="$ROOT/${e#*:}"; done
}
fc_same() { fc_src "$1"; [[ -f "$TARGET/$1" && ! -L "$TARGET/$1" ]] && cmp -s "$FC_S" "$TARGET/$1"; } # fc_same <path> -> 0 while it holds what this run writes there
jq -n --arg t "$FT" --arg v "$PLUGIN_VERSION" '{trunk: $t, profile: "forge", plugin: {version: $v}}' > "$CONFIG_BUILD_DIR/sdd.json" \
  && jq -e --arg t "$FT" --arg v "$PLUGIN_VERSION" '.trunk == $t and .profile == "forge" and .plugin.version == $v' "$CONFIG_BUILD_DIR/sdd.json" >/dev/null 2>&1 \
  || die "[ST-WRITE-FAILED] could not build $FORGE_CFG with jq. $FC_NIL" "check that jq runs (jq --version) and the disk is not full, then run the stamp again."
FC_REC_FILES=""; FC_N=0
for __p in "${FC_WRITES[@]}"; do
  [[ "$__p" != "$FORGE_REC" ]] || continue
  fc_src "$__p"; __b="$(git hash-object --no-filters -- "$FC_S")" && [[ -n "$__b" ]] \
    || die "[ST-WRITE-FAILED] could not read the blob id of $__p for $FORGE_REC. $FC_NIL" "check that git hash-object runs in the target, then run the stamp again."
  FC_REC_FILES="$FC_REC_FILES$__p"$'\t'"$__b"$'\n'; FC_N=$((FC_N + 1))
done
jq -n --arg v "$PLUGIN_VERSION" --arg files "$FC_REC_FILES" --arg dirs "$FC_DIRS" \
  '{record: 1, plugin_version: $v, mode: "forge", arm: "none",
    files: ([$files | split("\n")[] | select(. != "") | split("\t") | {(.[0]): .[1]}] | add // {}),
    dirs: [$dirs | split("\n")[] | select(. != "")], backups: []}' > "$CONFIG_BUILD_DIR/stamp-record.json" \
  && jq -e --argjson n "$FC_N" '.record == 1 and (.files | length) == $n' "$CONFIG_BUILD_DIR/stamp-record.json" >/dev/null 2>&1 \
  || die "[ST-WRITE-FAILED] could not build $FORGE_REC with jq. $FC_NIL" "check that jq runs (jq --version) and the disk is not full, then run the stamp again."

FC_CFG=""; FC_CFG_SET=""; FC_THEIRS=""
if [[ "$SETLIST_RUN_OURS" -eq 1 ]]; then
  for __p in "${FC_WRITES[@]}"; do
    [[ -e "$TARGET/$__p" || -L "$TARGET/$__p" ]] && ! fc_same "$__p" || continue
    if [[ "$__p" != "$FORGE_CFG" ]]; then FC_THEIRS="$FC_THEIRS $__p"; continue; fi
    FC_CFG=unread; cp -p "$TARGET/$FORGE_CFG" "$CONFIG_BUILD_DIR/sdd.theirs.json" 2>/dev/null \
      || die "[ST-WRITE-FAILED] could not copy $FORGE_CFG to read it. $FC_NIL" "check that $FORGE_CFG is a file you can read (ls -l $FORGE_CFG) and that the disk of TMPDIR is not full, then run the stamp again."
    jq -e -s 'length == 1 and (.[0] | type) == "object"' "$CONFIG_BUILD_DIR/sdd.theirs.json" >/dev/null 2>&1 || continue
    jq --slurpfile o "$CONFIG_BUILD_DIR/sdd.json" '.trunk = $o[0].trunk | .profile = $o[0].profile | .plugin = ((.plugin | objects) // {}) + $o[0].plugin' "$CONFIG_BUILD_DIR/sdd.theirs.json" > "$CONFIG_BUILD_DIR/sdd.set.json" \
      && setlist_keep_line_ends "$CONFIG_BUILD_DIR/sdd.theirs.json" "$CONFIG_BUILD_DIR/sdd.set.json" \
      && cp -p "$CONFIG_BUILD_DIR/sdd.theirs.json" "$CONFIG_BUILD_DIR/sdd.merged.json" && chmod u+w "$CONFIG_BUILD_DIR/sdd.merged.json" \
      && cat "$CONFIG_BUILD_DIR/sdd.set.json" > "$CONFIG_BUILD_DIR/sdd.merged.json" && cmp -s "$CONFIG_BUILD_DIR/sdd.set.json" "$CONFIG_BUILD_DIR/sdd.merged.json" \
      && { [[ "$(ls -ld "$CONFIG_BUILD_DIR/sdd.theirs.json")" == ??w* ]] || chmod u-w "$CONFIG_BUILD_DIR/sdd.merged.json"; } \
      && FC_CFG_SET="$(jq -r -n --slurpfile a "$CONFIG_BUILD_DIR/sdd.theirs.json" --slurpfile b "$CONFIG_BUILD_DIR/sdd.merged.json" \
        '[(["trunk"], ["profile"], (if ($a[0].plugin | type) as $t | $t == "object" or $t == "null" then ["plugin", "version"] else ["plugin"] end)) as $k | ($a[0] | getpath($k)) as $o | ($b[0] | getpath($k)) as $n | select($o != $n)
          | "\($k | join(".")) to \($n | tojson) (\(if $o == null then "it was not there" else "it held \($o | tojson)" end))"] | join(", ")')" \
      || die "[ST-WRITE-FAILED] could not set the keys of the forge check in $FORGE_CFG with jq. $FC_NIL" "check that jq runs (jq --version) and the disk is not full, then run the stamp again."
    FC_CFG=merge; [[ -n "$FC_CFG_SET" ]] || FC_CFG=keep
  done
  if [[ -n "$FC_THEIRS" || "$FC_CFG" == unread ]]; then
    FC_MSG=""; [[ "$FC_CFG" != unread ]] || FC_MSG=" $FORGE_CFG is not one JSON object, so the keys of the forge check cannot be set beside yours."
    FC_JSON="make $FORGE_CFG one JSON object (jq . $FORGE_CFG shows the error; {} is enough where it holds nothing)"
    [[ -n "$FC_THEIRS" ]] || die "[ST-RUN-STOPPED] refusing to finish the stopped forge add.$FC_MSG Nothing has been written." "make $FORGE_CFG one JSON object (jq . $FORGE_CFG shows the error; {} is enough where it holds nothing), then run the stamp again, which finishes the add."
    die "[ST-RUN-STOPPED] refusing to finish the stopped forge add. These hold other bytes than this run writes there:$FC_THEIRS. They were written or changed since the stopped run, or the trunk or the directories it reads were.$FC_MSG Nothing has been written." "move$FC_THEIRS aside${FC_MSG:+, $FC_JSON}, then run the stamp again, which finishes the add."
  fi
fi

RUN_ABSENT=""; for __p in "${FC_WRITES[@]}"; do { [[ -e "$TARGET/$__p" || -L "$TARGET/$__p" ]] && ! run_ours "$__p"; } || RUN_ABSENT="$RUN_ABSENT$__p"$'\n'; done
[[ "$SETLIST_RUN_OURS" -eq 0 ]] || setlist_run_strays stamp.sh "$TARGET" "$SETLIST_RUN_PIDS" "${FC_WRITES[@]}"
setlist_run_put stamp.sh "$TARGET" "$MODE" "$RUN_ANSWERS_BLOB" "$STAMP_DATE" "$RUN_ABSENT" "$FC_DIRS" || { STAMP_SAID=1; exit 1; }
FC_WRITTEN=(); FC_TMP_FILE=""; FC_UNDONE=""; FC_NOTE=1
fc_undo() { # fc_undo -> FC_UNDONE, the sentence that says what is left, and FC_STEP, what the Next line asks for before a run again
  local p t left="" kept="" move=""; FC_STEP=""
  [[ -z "$FC_TMP_FILE" ]] || {
    rm -f -- "${FC_TMP_FILE:?}" || true # fail-open-ok: the next test reads whether it still stands, and it is named then
    [[ ! -e "$FC_TMP_FILE" ]] || left=" ${FC_TMP_FILE#"$TARGET"/}"; }
  if [[ "${FC_NOTE:-0}" -eq 1 ]] && ! setlist_run_mine "$TARGET/$SETLIST_RUN_NOTE"; then
    FC_UNDONE="The note of this run is gone or is another's, so another run may have taken this directory over while this one stood still, and nothing it may have written was taken out: read what stands here (git status names it)."
    [[ -z "$left" ]] || FC_UNDONE="$FC_UNDONE This copy of this run is left:$left."
    t="its files"; [[ ! -e "$TARGET/$SETLIST_RUN_NOTE" ]] || t="its files other than $FORGE_CFG"
    FC_STEP="${left:+, delete$left}, wait until any other run here has ended, stop here if the forge check stands whole, move $t aside if it does not"
    return 0
  fi
  for p in "${FC_WRITES[@]}"; do
    [[ -e "$TARGET/$p" || -L "$TARGET/$p" ]] || continue
    # A configuration this run merged goes back to what it held, byte for byte, and counts as theirs.
    if [[ "$p" == "$FORGE_CFG" && "$FC_CFG" == merge ]] && cmp -s "$CONFIG_BUILD_DIR/sdd.merged.json" "$TARGET/$p"; then
      kept="$kept $p"; t="$(setlist_stage_copy "$CONFIG_BUILD_DIR/sdd.theirs.json" "$TARGET/$p")" && mv -f -- "$t" "$TARGET/$p" 2>/dev/null \
        || { [[ -z "$t" ]] || rm -f -- "$t"; kept="$kept (with the keys of the add set in it)"; }
      continue
    fi
    fc_same "$p" || { kept="$kept $p"; [[ "$p" == "$FORGE_CFG" ]] || move="$move $p"; continue; }
    rm -f -- "$TARGET/$p" 2>/dev/null || true # fail-open-ok: the next test reads whether it still stands, and it is named then
    [[ ! -e "$TARGET/$p" && ! -L "$TARGET/$p" ]] || left="$left $p"
  done
  if [[ "${FC_NOTE:-0}" -eq 1 && -z "$kept" ]]; then
    rm -f -- "$TARGET/$SETLIST_RUN_NOTE" 2>/dev/null || true # fail-open-ok: the next test reads whether it still stands, and it is named then
    [[ ! -e "$TARGET/$SETLIST_RUN_NOTE" ]] || left="$left $SETLIST_RUN_NOTE"
  fi
  for p in .github/workflows .github .claude/hooks .claude .githooks; do
    [[ $'\n'"$FC_DIRS" != *$'\n'"$p"$'\n'* ]] || rmdir "$TARGET/$p" 2>/dev/null || true # fail-open-ok: it holds a file of somebody else
  done
  FC_UNDONE="What this run had written was taken out again, so nothing of the forge check is left here."
  [[ -z "$kept" ]] || FC_UNDONE="What this run had written was taken out again, but$kept did not hold what the add writes there and was left, and the note of this run with it."
  [[ -z "$left" ]] || FC_UNDONE="This run could not take out again what it had written, so this is left:$left.${kept:+ Left, since it did not hold what the add writes there:$kept.}"
  FC_STEP="${left:+, delete$left}${move:+, move$move aside}"
}
fc_late() { # fc_late <path>: it was saved or deleted after the readings above and before its rename, so nothing is written there
  fc_undo
  die "[ST-WRITE-FAILED] $1 was written, changed or deleted while this ran, so this run did not write over it. $FC_UNDONE" "see what else works in this directory$FC_STEP, then run the stamp again."
}
fc_put() {
  [[ ! -f "$TARGET/$1" || -L "$TARGET/$1" ]] || ! cmp -s "$2" "$TARGET/$1" || return 0
  FC_TMP_FILE="$(setlist_stage_copy "$2" "$TARGET/$1")" || { FC_TMP_FILE=""; return 1; }
  if [[ -n "${3:-}" ]]; then [[ ! -L "$TARGET/$1" ]] && cmp -s "$3" "$TARGET/$1" || fc_late "$1"
  elif [[ -e "$TARGET/$1" || -L "$TARGET/$1" ]]; then fc_late "$1"; fi
  mv -f -- "$FC_TMP_FILE" "$TARGET/$1" || return 1
  FC_TMP_FILE=""
}
mkdir -p "$TARGET/.github/workflows" "$TARGET/.claude/hooks" "$TARGET/.githooks" \
  || { fc_undo; die "[ST-WRITE-FAILED] could not create the directories of the forge check. $FC_UNDONE" "check that the repository is writable$FC_STEP, then run the stamp again."; }
for __e in "${FORGE_FILES[@]}"; do
  fc_put "${__e%%:*}" "$ROOT/${__e#*:}" \
    || { fc_undo; die "[ST-WRITE-FAILED] could not write ${__e%%:*}. $FC_UNDONE" "check that its directory is writable and the disk is not full$FC_STEP, then run the stamp again."; }
  FC_WRITTEN+=("${__e%%:*}")
done
chmod +x "$TARGET/.claude/hooks/forge-check.sh" 2>/dev/null || true # fail-open-ok: the workflow runs the check through bash
case "$FC_CFG" in
  keep) slh_say 1 stamp.sh "%p holds other bytes than this add writes there, with the keys of the add as they should be, so it is left as it is." "$FORGE_CFG" ;;
  merge) slh_say 1 stamp.sh "%p holds other bytes than this add writes there; this run sets %t, and keeps your other keys and values." "$FORGE_CFG" "$FC_CFG_SET" ;;
esac
case "$FC_CFG" in
  "") fc_put "$FORGE_CFG" "$CONFIG_BUILD_DIR/sdd.json" ;;
  merge) fc_put "$FORGE_CFG" "$CONFIG_BUILD_DIR/sdd.merged.json" "$CONFIG_BUILD_DIR/sdd.theirs.json" ;;
esac || { fc_undo; die "[ST-WRITE-FAILED] could not write $FORGE_CFG. $FC_UNDONE" "check that .claude/ is writable and the disk is not full$FC_STEP, then run the stamp again."; }
FC_WRITTEN+=("$FORGE_CFG") # listed also where it was left: it is one of the files to commit
FC_NOT="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
[[ -z "$FC_NOT" ]] || { fc_undo; die "[ST-WRITE-FAILED] the check or its library at the target is not this plugin's bytes after the copy ($(setlist_shown text "$FC_NOT")). $FC_UNDONE" "check the disk the repository is on$FC_STEP, then run the stamp again."; }

fc_put "$FORGE_REC" "$CONFIG_BUILD_DIR/stamp-record.json" \
  || { fc_undo; die "[ST-WRITE-FAILED] could not write $FORGE_REC. $FC_UNDONE" "check that .claude/ is writable and the disk is not full$FC_STEP, then run the stamp again."; }
FC_WRITTEN+=("$FORGE_REC")
setlist_run_done stamp.sh "$TARGET" || { STAMP_SAID=1; exit 1; }
[[ "$SETLIST_RUN_OURS" -eq 0 ]] || slh_say 1 stamp.sh "finished what a /setlist-sdd:%t that was stopped had begun: the files it wrote are named in %p with the rest." "$MODE" "$FORGE_REC"

echo "stamp.sh: added the forge check alone: wrote $((${#FC_WRITTEN[@]} - 1)) files and the record that names them (profile=forge, trunk=$(setlist_shown text "$FT") ($(setlist_shown text "$FT_FROM")), plugin=$(setlist_shown text "$PLUGIN_VERSION")):"
for __p in "${FC_WRITTEN[@]}"; do printf '  %s\n' "$(setlist_shown path "$__p")"; done
echo "stamp.sh: nothing was armed: no git setting was written and no local hook of this plugin runs. A push straight to $(setlist_shown text "$FT") is read by nothing."
echo "stamp.sh: the check governs only where $(setlist_shown text "$FT") requires it. On the forge, protect it with a ruleset that requires:"
echo "  a pull request with at least one approving review"
echo "  the status check named \"setlist forge check\", with branches up to date before merging"
echo "stamp.sh: it asks no spec question. On each pull request it scans the commits for secrets, runs gates.push when .claude/sdd.json names one,"
echo "parses the Mermaid blocks under docs/diagrams/ and reports how the trunk is protected."
echo "stamp.sh: a secret-shaped test fixture is excused under \"scan_exclusions\" in .claude/sdd.json."
echo "stamp.sh: commit these files on a branch and open a pull request, which is judged under the config it adds."
echo "stamp.sh: /setlist-sdd:remove takes the check out again."
echo "stamp.sh: to grow this repository to solo later, run /setlist-sdd:retrofit with profile=solo on a branch of the trunk (Part 8b),"
echo "and merge that pull request before any other."
# shellcheck disable=SC2034  # read by the exit trap of stamp.sh, which sources this file
STAMP_SAID=1
exit 0
