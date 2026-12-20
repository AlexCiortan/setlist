# shellcheck shell=bash
# stamp-forge.sh: the forge check alone, SOURCED by stamp.sh when the answers say profile=forge, after the
# answers file, the plugin version and both libraries are read and jq is probed. Not a program of its own.
#
# What it writes into an existing git repository, and nothing else: the workflow, the check, the library the
# check sources, .claude/sdd.json recording the trunk, "profile": "forge" and the plugin version, and the stamp
# record. No git setting is written and nothing is armed: no local hook of this plugin runs. The collision rule
# is that of mode=new over these five paths: any of them present refuses the whole add before any write, an
# existing .claude/sdd.json above all (an instance is never stamped down to the check alone). The add also
# refuses a repository that already carries more than those five files of this plugin (the reading of the delivery
# library, setlist_forge_carries_more), since every later reader reads the forge set as the five and no more.

FORGE_FILES=(".github/workflows/setlist-forge-check.yml:templates/root/.github/workflows/setlist-forge-check.yml"
  ".claude/hooks/forge-check.sh:scripts/forge-check.sh"
  ".githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh")
FORGE_CFG=".claude/sdd.json"; FORGE_REC=".claude/stamp-record.json"

[[ "$(git -C "$TARGET" rev-parse --is-bare-repository 2>/dev/null)" != true ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check to an existing repository's files, and $TARGET_SHOWN is a bare repository, which has no working tree to add them to. Nothing has been written." "clone it, and run the stamp again with the clone as its target."
git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  && [[ "$(git -C "$TARGET" rev-parse --show-toplevel 2>/dev/null)" -ef "$TARGET" ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check to an existing repository, and $TARGET_SHOWN is not the top of one. Nothing has been written." "run the stamp again with the top of the repository's working tree as its target."

# NO COMMIT, NO TRUNK: asked before the trunk, whose two refusals would otherwise each name the other as the remedy.
git -C "$TARGET" rev-parse --verify -q 'HEAD^{commit}' >/dev/null 2>&1 || [[ -n "$(git -C "$TARGET" for-each-ref --count=1 2>/dev/null)" ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check in a pull request onto the trunk, and $TARGET_SHOWN has no commit yet, so it has no trunk. Nothing has been written." "make the first commit on the branch pull requests will merge onto, then run the stamp again on a branch of it."

# THE TRUNK. An answer must be a branch git takes and one this clone has, locally or as the branch of that name
# on origin. With no answer: the default branch of origin; with no such default, the branch HEAD names only when
# it is the only local branch, so a feature branch is never recorded as the trunk.
FT="$TRUNK_ANSWER"
if [[ -n "$FT" ]]; then
  git check-ref-format --branch "$FT" >/dev/null 2>&1 \
    || die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' is not a name git takes for a branch. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again."
  setlist_ref_there "$TARGET" "refs/heads/$FT" || setlist_ref_there "$TARGET" "refs/remotes/origin/$FT" \
    || die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' is neither a local branch of this clone nor origin's branch of that name, so the check would guard a branch that is not here. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, spelled as git branch -a shows it here, then run the stamp again."
  FT_FROM="answered"
  # THE BRANCH IS RECORDED AS GIT SPELLS IT, as the full stamp records it: on a filesystem that folds case a loose
  # ref answers for trunk=Main where the branch is main, and the check would then read every pull request into main
  # as not a trunk pull request. The names are the local branches and the branches of origin, the full ref name with
  # its prefix stripped. An exact name is kept; else one name in another case is recorded; two or more are refused.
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

# Collisions, before any write.
FC_COLL=""
for __e in "${FORGE_FILES[@]}" "$FORGE_CFG:" "$FORGE_REC:"; do
  __d="${__e%%:*}"
  [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] && FC_COLL="$FC_COLL $__d"
done
if [[ "$FC_COLL" == " .claude/sdd.json" && ! -e "$TARGET/.githooks/pre-push" && ! -e "$TARGET/.claude/hooks/trunk-audit.sh" ]]; then
  # The config alone, with no stamped file beside it, is what /setlist:remove leaves.
  die "[ST-TARGET-NOT-EMPTY] refusing to add the forge check: .claude/sdd.json already exists and nothing else of a stamp is here, which is what /setlist:remove leaves. Added over it, the pull request would be judged under that config and refused. Nothing has been written." "delete .claude/sdd.json in a pull request of its own and merge it, then run the add on a branch of the trunk and open the pull request that adds the check."
fi
FC_INST=""; [[ "$FC_COLL " != *" .claude/sdd.json "* ]] || FC_INST=" A repository that has .claude/sdd.json is an instance, and an instance is not stamped down to the check alone."
[[ -z "$FC_COLL" ]] || die "[ST-TARGET-NOT-EMPTY] refusing to add the forge check: these paths already exist:$FC_COLL.$FC_INST Nothing has been written." "where an add that was stopped left them (git status lists them as untracked), delete them and run the stamp again; else move the named paths aside, or keep the instance and run /setlist:upgrade in it."
# THE FORGE SET AND NOTHING MORE, read on the target as every later reader reads it: a hooks path of .githooks, or
# a pre-push hook or a trunk audit already there, would make the check, the refresh and the remove read more than
# the forge set from the first day. This release does not add the check beside them.
FC_MORE="$(setlist_forge_carries_more "$TARGET")" || FC_MORE=""
# That reader asks the own config of the clone, as the refresh and the grow do of an instance that stands. The add
# asks the value git uses here, wherever it is set: an include, the worktree file, the global file or the environment.
if [[ "$FC_MORE" != *"core.hooksPath is set to .githooks"* ]] && setlist_runs_githooks "$TARGET"; then FC_MORE="${FC_MORE:+$FC_MORE; }core.hooksPath reads .githooks here, set outside the clone's own config"; fi
if [[ -n "$FC_MORE" ]]; then
  # The Next line answers each reading the reason gives, so following it ends somewhere other than this refusal.
  FC_NEXT=""
  [[ "$FC_MORE" != *"stamp-record.json"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }a stamp record here means a stamp of this plugin is in place: run /setlist:upgrade there, or delete .claude/stamp-record.json in a pull request of its own where no stamp is in use"
  [[ "$FC_MORE" != *"core.hooksPath is set to .githooks"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }move the hooks this repository keeps in .githooks to a directory of their own and point core.hooksPath at it, or unset it where .githooks holds none of them (git config --unset core.hooksPath)"
  [[ "$FC_MORE" != *"set outside the clone's own config"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }git config --show-origin --get core.hooksPath names where the value is set: change or unset it there, or give this clone its own (git config core.hooksPath, and the directory its hooks are in)"
  [[ "$FC_MORE" != *".githooks/pre-push is present"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }move .githooks/pre-push and the hooks beside it to a directory of their own and point core.hooksPath there"
  [[ "$FC_MORE" != *"trunk-audit.sh is present"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }.claude/hooks/trunk-audit.sh has no .claude/sdd.json beside it, so it is no instance /setlist:upgrade refreshes: move it to a directory of its own where this repository keeps it as its own audit, or delete it in a pull request of its own where nothing runs it"
  die "[ST-FORGE-CARRIES-MORE] refusing to add the forge check: $FC_MORE. The forge check alone is added only where core.hooksPath is not .githooks, .githooks holds no pre-push hook and .claude/hooks holds no trunk audit, since every later reader reads the forge set as the five files and no more. Nothing has been written." "for what was found: ${FC_NEXT}; then run the stamp again where the add is still wanted."
fi
setlist_hook_set_profile forge

# The directories this add creates, recorded so the remove takes them out again.
FC_DIRS=""
for __d in .github .github/workflows .claude .claude/hooks .githooks; do
  [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] || FC_DIRS="$FC_DIRS$__d"$'\n'
done
# THE WRITE PRE-FLIGHT OF THE STAMP, over every destination and every parent on its way, before the first directory
# is made: a link on the way, a file where a directory goes, or a directory that refuses a write is named, and
# nothing is made or written. Then the own reading of the hook set, as the full stamp asks it.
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
# AN ADD THAT FAILS LEAVES NOTHING IT MADE. The collision rule above proved all five paths absent, so each file is
# written beside its place and renamed in, the record last, and a failure takes out the files this run renamed in
# and the directories it made. What could not be taken out is named. A retry then starts as the first run did.
FC_WRITTEN=(); FC_TMP_FILE=""; FC_UNDONE=""
fc_undo() { # fc_undo -> FC_UNDONE, the sentence that says what is left
  local p left=""
  [[ -z "$FC_TMP_FILE" ]] || {
    rm -f -- "$FC_TMP_FILE" || true # fail-open-ok: the next test reads whether it still stands, and it is named then
    [[ ! -e "$FC_TMP_FILE" ]] || left=" ${FC_TMP_FILE#"$TARGET"/}"; }
  for p in ${FC_WRITTEN[@]+"${FC_WRITTEN[@]}"}; do
    rm -f -- "$TARGET/$p" 2>/dev/null || true # fail-open-ok: the next test reads whether it still stands, and it is named then
    [[ ! -e "$TARGET/$p" && ! -L "$TARGET/$p" ]] || left="$left $p"
  done
  # the deepest directory first; one that holds a file of somebody else stays
  for p in .github/workflows .github .claude/hooks .claude .githooks; do
    [[ $'\n'"$FC_DIRS" != *$'\n'"$p"$'\n'* ]] || rmdir "$TARGET/$p" 2>/dev/null || true # fail-open-ok: it holds a file of somebody else
  done
  FC_UNDONE="What this run had written was taken out again, so nothing of the forge check is left here."
  [[ -z "$left" ]] || FC_UNDONE="This run could not take out again what it had written, so delete it first:$left."
}
mkdir -p "$TARGET/.github/workflows" "$TARGET/.claude/hooks" "$TARGET/.githooks" \
  || { fc_undo; die "[ST-WRITE-FAILED] could not create the directories of the forge check. $FC_UNDONE" "check that the repository is writable, then run the stamp again."; }
for __e in "${FORGE_FILES[@]}"; do
  FC_TMP_FILE="$(setlist_stage_copy "$ROOT/${__e#*:}" "$TARGET/${__e%%:*}")" && mv -f -- "$FC_TMP_FILE" "$TARGET/${__e%%:*}" \
    || { fc_undo; die "[ST-WRITE-FAILED] could not write ${__e%%:*}. $FC_UNDONE" "check that its directory is writable and the disk is not full, then run the stamp again."; }
  FC_TMP_FILE=""; FC_WRITTEN+=("${__e%%:*}")
done
chmod +x "$TARGET/.claude/hooks/forge-check.sh" 2>/dev/null || true # fail-open-ok: the workflow runs the check through bash
FC_TMP_FILE="$TARGET/$FORGE_CFG.add.$$"
jq -n --arg t "$FT" --arg v "$PLUGIN_VERSION" '{trunk: $t, profile: "forge", plugin: {version: $v}}' > "$FC_TMP_FILE" \
  && jq -e --arg t "$FT" --arg v "$PLUGIN_VERSION" '.trunk == $t and .profile == "forge" and .plugin.version == $v' "$FC_TMP_FILE" >/dev/null 2>&1 \
  && mv -f -- "$FC_TMP_FILE" "$TARGET/$FORGE_CFG" \
  || { fc_undo; die "[ST-WRITE-FAILED] could not write $FORGE_CFG with jq. $FC_UNDONE" "check that jq runs (jq --version) and .claude/ is writable, then run the stamp again."; }
FC_TMP_FILE=""; FC_WRITTEN+=("$FORGE_CFG")
# The version is recorded over the forge set, read back as the full stamp reads its six.
FC_NOT="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
[[ -z "$FC_NOT" ]] || { fc_undo; die "[ST-WRITE-FAILED] the check or its library at the target is not this plugin's bytes after the copy ($(setlist_shown text "$FC_NOT")). $FC_UNDONE" "check the disk the repository is on, then run the stamp again."; }

FC_REC_FILES=""
for __p in "${FC_WRITTEN[@]}"; do
  __b="$(git hash-object --no-filters -- "$TARGET/$__p")" && [[ -n "$__b" ]] || { fc_undo; die "[ST-WRITE-FAILED] could not read the blob id of $__p for $FORGE_REC. $FC_UNDONE" "check that git hash-object runs in the target, then run the stamp again."; }
  FC_REC_FILES="$FC_REC_FILES$__p"$'\t'"$__b"$'\n'
done
FC_TMP_FILE="$TARGET/$FORGE_REC.add.$$"
jq -n --arg v "$PLUGIN_VERSION" --arg files "$FC_REC_FILES" --arg dirs "$FC_DIRS" \
  '{record: 1, plugin_version: $v, mode: "forge", arm: "none",
    files: ([$files | split("\n")[] | select(. != "") | split("\t") | {(.[0]): .[1]}] | add // {}),
    dirs: [$dirs | split("\n")[] | select(. != "")], backups: []}' > "$FC_TMP_FILE" \
  && jq -e --argjson n "${#FC_WRITTEN[@]}" '.record == 1 and (.files | length) == $n' "$FC_TMP_FILE" >/dev/null 2>&1 \
  && mv -f -- "$FC_TMP_FILE" "$TARGET/$FORGE_REC" \
  || { fc_undo; die "[ST-WRITE-FAILED] could not write $FORGE_REC. $FC_UNDONE" "check that jq runs (jq --version) and .claude/ is writable, then run the stamp again."; }
FC_TMP_FILE=""; FC_WRITTEN+=("$FORGE_REC")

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
echo "stamp.sh: /setlist:remove takes the check out again."
echo "stamp.sh: to grow this repository to solo later, run /setlist:retrofit with profile=solo on a branch of the trunk (Part 8b),"
echo "and merge that pull request before any other."
# shellcheck disable=SC2034  # read by the exit trap of stamp.sh, which sources this file
STAMP_SAID=1
exit 0
