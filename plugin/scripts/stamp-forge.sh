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
FORGE_GROW="run /setlist:retrofit with profile=solo on a branch of the trunk, which grows it in one step, and merge that pull request before any other (Part 8b, the grow from the forge check alone)"

git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  && [[ "$(git -C "$TARGET" rev-parse --show-toplevel 2>/dev/null)" -ef "$TARGET" ]] \
  || die "[ST-FORGE-NOT-A-REPOSITORY] profile=forge adds the forge check to an existing repository, and $TARGET_SHOWN is not the top of one. Nothing has been written." "run the stamp again with the top of the repository's working tree as its target."

# THE TRUNK. An answer must be a branch git takes and one this clone has, locally or as the branch of that name
# on origin. With no answer: the default branch of origin; with no such default, the branch HEAD names only when
# it is the only local branch, so a feature branch is never recorded as the trunk.
FT="$TRUNK_ANSWER"
if [[ -n "$FT" ]]; then
  git check-ref-format --branch "$FT" >/dev/null 2>&1 \
    || die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' is not a name git takes for a branch. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, then run the stamp again."
  git -C "$TARGET" show-ref --verify -q "refs/heads/$FT" || git -C "$TARGET" show-ref --verify -q "refs/remotes/origin/$FT" \
    || die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' is neither a local branch of this clone nor origin's branch of that name, so the check would guard a branch that is not here. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch pull requests merge onto, spelled as git branch -a shows it here, then run the stamp again."
  FT_FROM="answered"
  # THE BRANCH IS RECORDED AS GIT SPELLS IT, as the full stamp records it: on a filesystem that folds case a loose
  # ref answers for trunk=Main where the branch is main, and the check would then read every pull request into main
  # as not a trunk pull request. The names are the local branches and the branches of origin, the full ref name with
  # its prefix stripped. An exact name is kept; else one name in another case is recorded; two or more are refused.
  # fail-open-ok: no ref listed leaves the answer as the exists-check above took it
  FT_TWINS="$( { git -C "$TARGET" for-each-ref --format='%(refname)' refs/heads/ refs/remotes/origin/ 2>/dev/null || true; } \
    | FT_ANSWER="$FT" awk '{ sub(/^refs\/heads\//, ""); sub(/^refs\/remotes\/origin\//, ""); a = ENVIRON["FT_ANSWER"] }
      $0 == "HEAD" { next } $0 == a { e = 1 } tolower($0) == tolower(a) && !s[$0]++ { m[++n] = $0 }
      END { if (!e) for (i = 1; i <= n; i++) print m[i] }')"
  if [[ -n "$FT_TWINS" ]]; then
    if [[ "$(printf '%s\n' "$FT_TWINS" | wc -l | tr -d ' ')" -eq 1 ]]; then
      FT_FROM="answered as '$FT', recorded as the branch is spelled"; FT="$FT_TWINS"
    else
      die "[ST-ANSWER-INVALID] answers: trunk '$(setlist_shown text "$FT")' matches branches only in case: $(setlist_shown text "$(printf '%s' "$FT_TWINS" | tr '\n' ' ')"). Nothing has been written." "set trunk in .claude/stamp-answers.txt to one of them as git branch -a spells it, then run the stamp again."
    fi
  fi
else
  FT="$(git -C "$TARGET" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)"; FT="${FT#origin/}"; FT_FROM="origin's default branch" # fail-open-ok: no remote default falls to the one local branch below
  if [[ -z "$FT" ]]; then
    FT_HEAD="$(git -C "$TARGET" symbolic-ref -q --short HEAD 2>/dev/null || true)" # fail-open-ok: a detached HEAD names no branch and is refused below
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
[[ -z "$FC_COLL" ]] || die "[ST-TARGET-NOT-EMPTY] refusing to add the forge check: these paths already exist:$FC_COLL.$FC_INST Nothing has been written." "move the named paths aside, or keep the instance and run /setlist:upgrade in it."
# THE FORGE SET AND NOTHING MORE, read on the target as every later reader reads it: a hooks path of .githooks, or
# a pre-push hook or a trunk audit already there, would make the check, the refresh and the remove read more than
# the forge set from the first day. This release does not add the check beside them.
if FC_MORE="$(setlist_forge_carries_more "$TARGET")"; then
  # The Next line answers each reading the reason gives, so following it ends somewhere other than this refusal.
  FC_NEXT=""
  [[ "$FC_MORE" != *"stamp-record.json"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }a stamp record here means a stamp of this plugin is in place: run /setlist:upgrade there, or delete .claude/stamp-record.json in a pull request of its own where no stamp is in use"
  [[ "$FC_MORE" != *"core.hooksPath is set to .githooks"* ]] || FC_NEXT="${FC_NEXT:+$FC_NEXT; }move the hooks this repository keeps in .githooks to a directory of their own and point core.hooksPath at it, or unset it where .githooks holds none of them (git config --unset core.hooksPath)"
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
  exit 1
fi
mkdir -p "$TARGET/.github/workflows" "$TARGET/.claude/hooks" "$TARGET/.githooks" \
  || die "[ST-WRITE-FAILED] could not create the directories of the forge check." "check that the repository is writable, then run the stamp again."
FC_WRITTEN=()
for __e in "${FORGE_FILES[@]}"; do
  cp "$ROOT/${__e#*:}" "$TARGET/${__e%%:*}" \
    || die "[ST-WRITE-FAILED] could not write ${__e%%:*}; the files before it may already be written." "remove what was written (git status names it), then run the stamp again."
  FC_WRITTEN+=("${__e%%:*}")
done
chmod +x "$TARGET/.claude/hooks/forge-check.sh" 2>/dev/null || true # fail-open-ok: the workflow runs the check through bash
jq -n --arg t "$FT" --arg v "$PLUGIN_VERSION" '{trunk: $t, profile: "forge", plugin: {version: $v}}' > "$TARGET/$FORGE_CFG" \
  && jq -e --arg t "$FT" --arg v "$PLUGIN_VERSION" '.trunk == $t and .profile == "forge" and .plugin.version == $v' "$TARGET/$FORGE_CFG" >/dev/null 2>&1 \
  || die "[ST-WRITE-FAILED] could not write $FORGE_CFG with jq." "check that jq runs (jq --version), then run the stamp again."
FC_WRITTEN+=("$FORGE_CFG")
# The version is recorded over the forge set, read back as the full stamp reads its six.
FC_NOT="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
[[ -z "$FC_NOT" ]] || die "[ST-WRITE-FAILED] the check or its library at the target is not this plugin's bytes after the copy ($(setlist_shown text "$FC_NOT"))." "remove what was written (git status names it), then run the stamp again."

FC_REC_FILES=""
for __p in "${FC_WRITTEN[@]}"; do
  __b="$(git hash-object --no-filters -- "$TARGET/$__p")" || die "[ST-WRITE-FAILED] could not read the blob id of $__p for $FORGE_REC." "run git hash-object --no-filters -- $__p in the target to see the failure."
  FC_REC_FILES="$FC_REC_FILES$__p"$'\t'"$__b"$'\n'
done
jq -n --arg v "$PLUGIN_VERSION" --arg files "$FC_REC_FILES" --arg dirs "$FC_DIRS" \
  '{record: 1, plugin_version: $v, mode: "forge", arm: "none",
    files: ([$files | split("\n")[] | select(. != "") | split("\t") | {(.[0]): .[1]}] | add // {}),
    dirs: [$dirs | split("\n")[] | select(. != "")], backups: []}' > "$TARGET/$FORGE_REC" \
  && jq -e --argjson n "${#FC_WRITTEN[@]}" '.record == 1 and (.files | length) == $n' "$TARGET/$FORGE_REC" >/dev/null 2>&1 \
  || die "[ST-WRITE-FAILED] could not write $FORGE_REC; the files above are written, and scripts/unstamp.sh will read them without a record." "check that .claude/ is writable, then run the stamp again."
FC_WRITTEN+=("$FORGE_REC")

echo "stamp.sh: added the forge check alone: wrote $((${#FC_WRITTEN[@]})) files into $TARGET_SHOWN (profile=forge, trunk=$(setlist_shown text "$FT") ($(setlist_shown text "$FT_FROM")), plugin=$(setlist_shown text "$PLUGIN_VERSION")):"
for __p in "${FC_WRITTEN[@]}"; do printf '  %s\n' "$(setlist_shown path "$__p")"; done
echo "stamp.sh: nothing was armed: no git setting was written and no local hook of this plugin runs. A push straight to $(setlist_shown text "$FT") is read by nothing."
echo "stamp.sh: the check governs only where $(setlist_shown text "$FT") requires it. On the forge, protect $(setlist_shown text "$FT") with a ruleset that requires a pull request with at least one approving review, and requires the status check named \"setlist forge check\" with branches up to date before merging."
echo "stamp.sh: it asks no spec question: it scans each pull request's commits for secrets, runs gates.push when .claude/sdd.json names one, parses the Mermaid blocks under docs/diagrams/, and reports how the trunk is protected. A secret-shaped test fixture is excused under \"scan_exclusions\" in .claude/sdd.json."
echo "stamp.sh: commit these files on a branch and open a pull request; the pull request that adds the check is judged under the config it adds. /setlist:remove takes the check out again. To grow this repository to solo later: $FORGE_GROW."
exit 0
