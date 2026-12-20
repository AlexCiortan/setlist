# shellcheck shell=bash
# stamp-grow.sh: the grow from the forge check alone to the solo profile. SOURCED by stamp.sh when mode=retrofit
# meets an existing .claude/sdd.json, after the answers are read and jq is probed and before the trunk is read or
# anything is written. Not a program of its own.
#
# A retrofit with profile=solo onto a repository whose .claude/sdd.json records "profile": "forge" GROWS it, in one
# run of the stamp: the retrofit stamps as it always does (the forge files read as present; the check and the
# library are delivered whole with the hook set, as two of its six files), then grow_forge_finish merges the config (every key
# the forge config carried is kept, profile becomes solo), records audit.baseline at the tip of the trunk, and writes
# ONE record naming the new files and the forge files, before the stamp arms. Every refusal here comes before any
# write, so the forge config, the forge record and the tree are as they were.
#
# Every other shape returns at once, and the kept-profile reading of the stamp decides it as before.

GROW_FORGE=0; GROW_GATES_WROTE=0
GROW_CFG=".claude/sdd.json"; GROW_REC=".claude/stamp-record.json"
GROW_FORGE_PATHS=" .github/workflows/setlist-forge-check.yml .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh .claude/sdd.json "
GROW_FORGE_DIRS=" .github .github/workflows .claude .claude/hooks .githooks "

[[ "$PROFILE" == solo && -f "$TARGET/$GROW_CFG" && ! -L "$TARGET/$GROW_CFG" ]] || return 0
[[ "$(setlist_profile "$TARGET/$GROW_CFG" 2>/dev/null)" == forge ]] || return 0

# A config that names the profile twice is read by jq as its last value, by a person as its first; refused.
GROW_N="$(jq -c --stream 'select(length == 2 and .[0] == ["profile"])' "$TARGET/$GROW_CFG" 2>/dev/null | wc -l | tr -d ' ')"
[[ "$GROW_N" == 1 ]] \
  || die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json names \"profile\" $GROW_N times, and a reader that keeps the first would not read what jq reads. Nothing has been written." "leave one \"profile\": \"forge\" in .claude/sdd.json, commit, then run the retrofit again."

# THE DIRECTION, as the refresh reads it: a forge add recorded by a newer plugin is grown only by a plugin at least
# as new, since the grow replaces the check and its library and records the version of this plugin over them.
# The mark is printed last, so an answer without it is a read that did not finish, never "none recorded". A plugin
# that is not an object is named with the other types below.
GROW_RECORDED="$(jq -rs '(.[] | .plugin | objects | .version // empty | tostring), "@end@"' "$TARGET/$GROW_CFG" 2>/dev/null)" && [[ "$GROW_RECORDED" == *@end@ ]] \
  || die "[ST-CONFIG-UNREADABLE] refusing to grow: the plugin version .claude/sdd.json records could not be read, so a downgrade would be indistinguishable from an upgrade. Nothing has been written." "run jq .plugin .claude/sdd.json to see what it prints, then run the retrofit again."
GROW_RECORDED="$(printf '%s' "${GROW_RECORDED%@end@}")"
GROW_CMP=""; [[ -z "$GROW_RECORDED" ]] || GROW_CMP="$(bash "$SCRIPT_DIR/plugin-version.sh" --compare "$PLUGIN_VERSION" "$GROW_RECORDED" 2>/dev/null)" || GROW_CMP="" # fail-open-ok: an empty answer is refused on the next lines
[[ -z "$GROW_RECORDED" || -n "$GROW_CMP" ]] \
  || die "[ST-VERSION-UNREADABLE] refusing to grow: .claude/sdd.json records a plugin version this script cannot read ('$(setlist_shown text "$GROW_RECORDED")'), so the direction of the move cannot be established. Nothing has been written." "set \"plugin.version\" in .claude/sdd.json to the version this instance was stamped with, for example \"2.19.0\", then run /setlist:retrofit again."
if [[ "$GROW_CMP" == older ]]; then
  die "[ST-REFRESH-BACKWARDS] refusing to grow: this would move the instance BACKWARDS. The instance records plugin $(setlist_shown text "$GROW_RECORDED"); this plugin tree is $PLUGIN_VERSION. Growing would put the older check over the newer one. Nothing has been written." "update the Setlist plugin the way it was installed (the README's Install section has the commands), restart the session, then run /setlist:retrofit again."
fi

# The record, when there is one, is the forge add record and names only what the add writes.
if [[ -e "$TARGET/$GROW_REC" || -L "$TARGET/$GROW_REC" ]]; then
  [[ -f "$TARGET/$GROW_REC" && ! -L "$TARGET/$GROW_REC" ]] \
    || die "[ST-GROW-FORGE] refusing to grow: .claude/stamp-record.json is not a plain file. Nothing has been written." "restore the record the forge add wrote (git log -- .claude/stamp-record.json), then run the retrofit again."
  setlist_jq_true "$TARGET/$GROW_REC" \
    '.record == 1 and .mode == "forge" and (.files | type) == "object" and (.dirs | type) == "array"
     and ((.backups // []) == []) and all(.files | keys[]; . as $k | $fp | contains(" " + $k + " "))
     and all(.files[]; type == "string") and all(.dirs[]; type == "string" and (. as $k | $fd | contains(" " + $k + " ")))' \
    --arg fp "$GROW_FORGE_PATHS" --arg fd "$GROW_FORGE_DIRS" \
    || die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json records \"profile\": \"forge\", but .claude/stamp-record.json is not the record the forge add writes (mode forge, the four files and the directories of the add, no backups). Nothing has been written." "restore the record the forge add wrote (git log -- .claude/stamp-record.json), or move it aside, then run the retrofit again."
fi

# A GROW THAT DID NOT FINISH leaves the solo set beside a config and a record that still say forge, unarmed. A run
# over it would skip what is there and record only what it wrote, so the state is named and nothing is written.
if GROW_MORE="$(setlist_forge_carries_more "$TARGET")"; then
  die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json records \"profile\": \"forge\", and $GROW_MORE, as a grow that did not finish leaves it (or hooks this repository added after the forge check). Nothing has been written." "take out what Setlist left: an earlier run of the grow (git status names it; git stash -u sets it aside), or a file an older Setlist set left there (git rm it and commit). Move a hook of your own, one Setlist did not write, out of .githooks to a directory of its own. Then run the retrofit again."
fi

# THE TYPES THE MERGE READS, before the first write: a gate_command that is not a string would be written into the
# gates block as it stands, and a plugin, audit or gates of another type fails the merge after the files are written.
GROW_TYPES="$(jq -r '[ (if .gate_command == null or (.gate_command | type) == "string" then empty else "\"gate_command\" is not a string" end),
    (("plugin", "audit", "gates") as $k | if .[$k] == null or (.[$k] | type) == "object" then empty else "\"\($k)\" is not an object" end),
    (if (.gates | type) == "object" and any(.gates[]; . != null and type != "string") then "a tier of \"gates\" is not a string" else empty end) ] | join(", ") + "@end@"' "$TARGET/$GROW_CFG" 2>/dev/null)" && [[ "$GROW_TYPES" == *@end@ ]] || GROW_TYPES="it could not be read"
GROW_TYPES="${GROW_TYPES%@end@}"
[[ -z "$GROW_TYPES" ]] \
  || die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json holds a value the grow cannot merge: $GROW_TYPES. Nothing has been written." "correct the named keys in .claude/sdd.json (gate_command and the tiers of gates are strings; plugin, audit and gates are objects), commit, then run the retrofit again."

# The roles are the answers, read against the tree by the retrofit; a forge config that already names other roles
# would win in the merge over the answers the retrofit checked, so the two must agree. Roles the tree does not hold,
# or that are not one directory each, cannot be answered, so the Next line then names the one step that can be taken.
GROW_ROLES_NEXT="answer src_role and tests_role as .claude/sdd.json records them, or remove \"roles\" from it and commit"
for __rk in src tests; do
  __rv="$(jq -r --arg k "$__rk" '.roles[$k]? | strings' "$TARGET/$GROW_CFG" 2>/dev/null)" || __rv="" # fail-open-ok: an unread role takes the step that asks no answer
  [[ -n "$__rv" && -d "$TARGET/$__rv" ]] || GROW_ROLES_NEXT="remove \"roles\" from .claude/sdd.json and commit, since the answers take one directory each that is in the tree (a list goes back in once the grow has run)"
done
setlist_jq_true "$TARGET/$GROW_CFG" 'has("roles") | not' \
  || setlist_jq_true "$TARGET/$GROW_CFG" '.roles == {src: $s, tests: $t}' --arg s "$SRC_ROLE" --arg t "$TESTS_ROLE" \
  || die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json already names \"roles\" other than the answers: it records $(setlist_shown text "$(jq -c '.roles' "$TARGET/$GROW_CFG" 2>/dev/null)"), and the answers are src_role=$(setlist_shown text "$SRC_ROLE"), tests_role=$(setlist_shown text "$TESTS_ROLE"). The merge keeps what the config carries. Nothing has been written." "for the roles, $GROW_ROLES_NEXT, then run the retrofit again."

# The trunk is the one the forge config records. An answer that names another branch is refused; no answer takes it.
GROW_TRUNK="$(jq -r 'if (.trunk | type) == "string" then .trunk else "" end' "$TARGET/$GROW_CFG" 2>/dev/null || true)" # fail-open-ok: empty is refused on the next line
[[ -n "$GROW_TRUNK" ]] && git check-ref-format --branch "$GROW_TRUNK" >/dev/null 2>&1 \
  || die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json records no trunk git takes for a branch ('$(setlist_shown text "$GROW_TRUNK")'). Nothing has been written." "set \"trunk\" in .claude/sdd.json to the branch pull requests merge onto, commit, then run the retrofit again."
# shellcheck disable=SC2034  # GROW_TRUNK_FROM_CFG is read by stamp.sh, which sources this file, for its summary
if [[ -z "$TRUNK_ANSWER" ]]; then TRUNK_ANSWER="$GROW_TRUNK"; GROW_TRUNK_FROM_CFG=1
elif [[ "$TRUNK_ANSWER" != "$GROW_TRUNK" ]]; then
  die "[ST-GROW-FORGE] refusing to grow: the answers name the trunk '$(setlist_shown text "$TRUNK_ANSWER")' and .claude/sdd.json records '$(setlist_shown text "$GROW_TRUNK")'; the grow keeps the recorded trunk. Nothing has been written." "leave trunk out of the answers, or set it to the recorded trunk, then run the retrofit again."
fi

# THE TIP the baseline is taken from is refs/heads/<trunk> in this clone, the ref the refresh reads: the grow runs
# on a branch, and the commit it records must be one the grow commit descends from. So the branch the grow runs on
# must carry that tip, and the remote-tracking trunk, where this clone has one, must be at or behind it: a local
# trunk behind the remote would record an older commit, and every forge-era merge after it would be judged at the
# first push. Nothing is fetched; the remote-tracking ref is as old as the last fetch.
# THE TRUNK IS THE BRANCH AS GIT SPELLS IT: on a disk that folds case a loose ref answers for Main where the branch is
# main, the config would keep Main, and once the refs are packed every push is refused.
branch_twins "$GROW_TRUNK" refs/heads/; GROW_TWIN="$TWINS"; [[ "$GROW_TWIN" != *$'\n'* ]] || GROW_TWIN=""
[[ -z "$GROW_TWIN" ]] \
  || die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json records the trunk '$(setlist_shown text "$GROW_TRUNK")', and the branch is spelled '$(setlist_shown text "$GROW_TWIN")'. Nothing has been written." "set \"trunk\" in .claude/sdd.json to the branch as it is spelled, commit, then run the retrofit again."
GROW_TIP="$(git -C "$TARGET" rev-parse --verify --quiet "refs/heads/$GROW_TRUNK^{commit}" 2>/dev/null || true)" # fail-open-ok: empty is refused on the next line
[[ -n "$GROW_TIP" ]] \
  || die "[ST-GROW-FORGE] refusing to grow: the recorded trunk '$(setlist_shown text "$GROW_TRUNK")' is not a branch in this clone, so the commit the audit starts from cannot be named. Nothing has been written." "make a local branch of the trunk .claude/sdd.json records$(setlist_named_command "$GROW_TRUNK" " (git branch --track {} origin/{})" "; its name holds a character a shell acts on, so no command is printed"), then run the retrofit again."
setlist_is_ancestor "$TARGET" "$GROW_TIP" HEAD \
  || die "[ST-GROW-FORGE] refusing to grow: this branch does not contain the tip of $(setlist_shown text "$GROW_TRUNK") ($GROW_TIP), which the grow records as audit.baseline, so the grow commit would not descend from it. Nothing has been written." "fork the grow branch from $(setlist_shown text "$GROW_TRUNK") as it stands$(setlist_named_command "$GROW_TRUNK" " (git switch -c grow {})" "; its name holds a character a shell acts on, so no command is printed"), then run the retrofit again."
# The two refs are listed in one reading, the local trunk last: it is there, so a list that does not end in it was not read.
GROW_RT="$(git -C "$TARGET" for-each-ref --sort=-refname --format='%(objectname) %(refname)' "refs/heads/$GROW_TRUNK" "refs/remotes/origin/$GROW_TRUNK" 2>/dev/null)" && [[ "$GROW_RT" == *"$GROW_TIP refs/heads/$GROW_TRUNK" ]] \
  || die "[ST-GIT-FAILED] refusing to grow: git did not list the trunk and its copy of origin, so whether the local one is behind is unknown. Nothing has been written." "run git for-each-ref in this repository to see what fails, then run the retrofit again."
if [[ "$GROW_RT" == *" refs/remotes/origin/$GROW_TRUNK"$'\n'* ]]; then
  GROW_RT="${GROW_RT%% *}"
  setlist_is_ancestor "$TARGET" "$GROW_RT" "$GROW_TIP" \
    || die "[ST-GROW-FORGE] refusing to grow: origin/$(setlist_shown text "$GROW_TRUNK") ($GROW_RT) is not contained in the local $(setlist_shown text "$GROW_TRUNK") ($GROW_TIP), so the baseline would be older than merges the forge already made, and the first push from the armed clone would judge them. Nothing has been written." "bring the local $(setlist_shown text "$GROW_TRUNK") up to the remote$(setlist_named_command "$GROW_TRUNK" " (git switch {} && git pull --ff-only)" "; its name holds a character a shell acts on, so no command is printed"), fork the grow branch from it, then run the retrofit again."
fi

# THE BASELINE: never over a declared value (a valid one is kept, an invalid one refuses here rather than after the
# writes); else the trunk tip. A grow never runs over a pre-push (refused above), so one the history holds belongs to
# a set this repository has since taken out, and what was merged between the two was judged by no audit.
GROW_BASELINE_VERDICT="$(
  GITHOOKS_SRC="$ROOT/templates/git-hooks"; GIT_HOOK_LIB=setlist-hook-lib.sh
  # shellcheck source=/dev/null
  . "$GITHOOKS_SRC/$GIT_HOOK_LIB" || exit 1
  slh_baseline_frame "$TARGET" "$TARGET/$GROW_CFG" "$GROW_TIP")" || GROW_BASELINE_VERDICT="refuse SLH-BASELINE-UNRESOLVED library"
GROW_BASELINE_WRITE=""; GROW_BASELINE_FROM=""
case "$GROW_BASELINE_VERDICT" in
  absent)
    GROW_BASELINE_WRITE="$GROW_TIP"; GROW_BASELINE_FROM="the tip of refs/heads/$(setlist_shown text "$GROW_TRUNK")" ;;
  frame\ *) GROW_BASELINE_FROM="declared in .claude/sdd.json, kept" ;;
  *) die "[ST-GROW-FORGE] refusing to grow: .claude/sdd.json declares an audit.baseline the trunk audit refuses (${GROW_BASELINE_VERDICT#refuse }), and every push from the armed clone would be refused. Nothing has been written." "correct or remove audit.baseline in .claude/sdd.json, commit, then run the retrofit again." ;;
esac
# shellcheck disable=SC2034  # read by stamp.sh, which sources this file
GROW_FORGE=1
GROW_HAD_REC=0; [[ ! -e "$TARGET/$GROW_REC" && ! -L "$TARGET/$GROW_REC" ]] || GROW_HAD_REC=1

# grow_forge_finish: called by stamp.sh after the retrofit wrote its files and skipped the config and the record,
# before it arms. Both files are built beside their places and read back, then moved in, the record first.
grow_forge_finish() {
  local new="$TARGET/$GROW_CFG.grow.$$" merged="$TARGET/$GROW_CFG.merged.$$" rec="$TARGET/$GROW_REC.grow.$$"
  local v_not v_want="" files="" backups="" p b forge_rec='{"files":{},"dirs":[]}' n
  GROW_TMPS=("$new" "$merged" "$rec"); GROW_OLD="$TARGET/$GROW_REC.before.$$"; GROW_KEPT=0
  # A failure puts the config and the record back as they stood before the run, so one sentence is true wherever it
  # stops: the config moves last, and the record is put back from the copy kept beside it, or taken out where none stood.
  grow_fail() { local st="and .claude/sdd.json and .claude/stamp-record.json are as they were before this run"
    rm -f -- "${GROW_TMPS[@]}"; [[ "$GROW_KEPT" -eq 1 ]] || rm -f -- "$GROW_OLD" # a copy that failed part way is never put back
    if [[ "$GROW_HAD_REC" -eq 0 ]]; then
      st="and .claude/sdd.json is as it was before this run, with no record beside it"
      rm -f -- "$TARGET/$GROW_REC"; [[ ! -e "$TARGET/$GROW_REC" ]] || st="and .claude/stamp-record.json, which this run wrote, could not be taken out: delete it"
    elif [[ "$GROW_KEPT" -eq 1 ]] && ! mv -f -- "$GROW_OLD" "$TARGET/$GROW_REC"; then st="and .claude/stamp-record.json could not be put back: the one the forge add wrote is ${GROW_OLD#"$TARGET"/}"; fi
    die "[ST-WRITE-FAILED] the grow could not $1; the retrofit files above are written and not armed, $st." "run git status to see what the retrofit wrote, take it out (git stash -u, or git checkout -- . and git clean on the named paths), then run the retrofit again."; }
  ( stamp_sdd_json "$TPL/claude/sdd.json.tmpl" "$new" ) >/dev/null 2>&1 || grow_fail "build .claude/sdd.json from its template with jq (jq --version shows whether it runs)"
  # The check keeps the execute bit the forge add gave it (the staged delivery of the set writes 644).
  chmod +x "$TARGET/.claude/hooks/forge-check.sh" 2>/dev/null || true # fail-open-ok: the workflow runs the check through bash
  v_not="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
  [[ -n "$v_not" ]] || v_want="$PLUGIN_VERSION"
  # Every key the forge config carried wins over the template default (trunk, gates, scan_exclusions, plugin and
  # any key this release does not know); the profile becomes solo; the version is this plugin when the six are its.
  # A forge config with no gates block is read as its gate_command at close and push; the template brings a block of
  # three empty tiers, so the forge config takes the block it is read as first, by the reader the refresh writes with.
  if jq -e '.gates == null' "$TARGET/$GROW_CFG" >/dev/null 2>&1; then GROW_GATES_WROTE=1; fi
  jq -s --arg v "$v_want" --arg b "$GROW_BASELINE_WRITE" "$SETLIST_JQ_GATES_FROM_SINGLE"'
    (.[0] * (.[1] | setlist_gates_from_single)) | .profile = "solo"
     | if $v != "" then .plugin = ((.plugin // {}) + {version: $v}) else del(.plugin.version) end
     | if $b != "" then .audit = ((.audit // {}) + {baseline: $b}) else . end' \
    "$new" "$TARGET/$GROW_CFG" > "$merged" 2>/dev/null || grow_fail "merge .claude/sdd.json"
  # The read back compares against the forge config as the merge used it: a gates block that was null or absent comes
  # back as the block written for it, and every other path is compared as the forge config holds it.
  jq -e -n --slurpfile f "$TARGET/$GROW_CFG" --slurpfile m "$merged" --arg t "$GROW_TRUNK" --arg v "$v_want" --arg b "$GROW_BASELINE_WRITE" \
    "$SETLIST_JQ_GATES_FROM_SINGLE"'($f[0] | setlist_gates_from_single) as $f | ($m[0]) as $m
     | $m.profile == "solo" and $m.trunk == $t
     | . and all($f | paths(type != "object"); . as $p | $p == ["profile"] or $p == ["plugin", "version"] or ($m | getpath($p)) == ($f | getpath($p)))
     | . and (if $v != "" then $m.plugin.version == $v else ($m.plugin | has("version") | not) end)
     | . and ($b == "" or $m.audit.baseline == $b)' >/dev/null 2>&1 || grow_fail "read back the merged .claude/sdd.json"
  setlist_keep_line_ends "$TARGET/$GROW_CFG" "$merged" || grow_fail "give the merged .claude/sdd.json the line ends it had"
  [[ -f "$TARGET/$GROW_REC" ]] && forge_rec="$(<"$TARGET/$GROW_REC")"
  WRITTEN+=("$GROW_CFG")
  for p in "${WRITTEN[@]}"; do
    if [[ "$p" == "$GROW_CFG" ]]; then b="$(git hash-object --no-filters -- "$merged")" && [[ -n "$b" ]] || grow_fail "read the blob id of the merged config"
    else b="$(git hash-object --no-filters -- "$TARGET/$p")" && [[ -n "$b" ]] || grow_fail "read the blob id of $p"; fi
    files="$files$p"$'\t'"$b"$'\n'
    b="$(setlist_backups_of "$TARGET" "$p")"; [[ -z "$b" ]] || backups="$backups$b"$'\n'
  done
  # A FORGE FILE NO RECORD NAMES (no forge record, or one moved aside) is named when it is present and equal to
  # the bytes of this plugin, so the remove takes it with the rest; a file that differs is left out and stays with the user.
  for p in .github/workflows/setlist-forge-check.yml:templates/root/.github/workflows/setlist-forge-check.yml \
           .claude/hooks/forge-check.sh:scripts/forge-check.sh .githooks/setlist-hook-lib.sh:templates/git-hooks/setlist-hook-lib.sh; do
    b="${p%%:*}"
    [[ "$files" == *"$b"$'\t'* ]] && continue
    jq -e --arg k "$b" '.files | has($k)' <<< "$forge_rec" >/dev/null 2>&1 && continue
    if [[ -f "$TARGET/$b" && ! -L "$TARGET/$b" ]] && cmp -s "$ROOT/${p#*:}" "$TARGET/$b"; then
      p="$(git hash-object --no-filters -- "$TARGET/$b")" && [[ -n "$p" ]] && files="$files$b"$'\t'"$p"$'\n' || grow_fail "read the blob id of $b"
    fi
  done
  # The forge files the retrofit did not write (present and equal, or the workflow it skips) keep the blob the
  # forge add recorded; a file the retrofit replaced is named with its new blob.
  jq -n --arg v "$PLUGIN_VERSION" --arg arm "$ARM_DECISION" --argjson o "$forge_rec" \
      --arg files "$files" --arg dirs "$STAMP_NEW_DIRS" --arg backups "$backups" \
    '{record: 1, plugin_version: $v, mode: "retrofit", arm: $arm,
      files: (($o.files // {}) + ([$files | split("\n")[] | select(. != "") | split("\t") | {(.[0]): .[1]}] | add // {})),
      dirs: ((($o.dirs // []) + [$dirs | split("\n")[] | select(. != "")]) | unique),
      backups: [$backups | split("\n")[] | select(. != "")]}' > "$rec" 2>/dev/null || grow_fail "build .claude/stamp-record.json"
  n="$(jq -r --argjson o "$forge_rec" '[(.files | keys[]), ($o.files | keys[])] | unique | length' "$rec" 2>/dev/null || true)" # fail-open-ok: an unread count reads as 0 in the read-back below, which then refuses
  jq -e --argjson o "$forge_rec" --argjson n "${n:-0}" '. as $r | .record == 1 and (.files | length) == $n and all($o.files | keys[]; . as $k | ($r.files | has($k)))' "$rec" >/dev/null 2>&1 \
    && [[ "$(jq -r '.files | length' "$rec")" -ge "${#WRITTEN[@]}" ]] || grow_fail "read back .claude/stamp-record.json"
  # The two moves, the record first: between them the record names the solo files while the config still says
  # forge, which a re-run refuses by name; the window is one rename.
  if [[ "$GROW_HAD_REC" -eq 1 ]]; then
    { cp -p -- "$TARGET/$GROW_REC" "$GROW_OLD" && cmp -s -- "$TARGET/$GROW_REC" "$GROW_OLD"; } 2>/dev/null || grow_fail "keep a copy of .claude/stamp-record.json beside it"
    GROW_KEPT=1
  fi
  mv -f -- "$rec" "$TARGET/$GROW_REC" || grow_fail "move .claude/stamp-record.json into place"
  mv -f -- "$merged" "$TARGET/$GROW_CFG" || grow_fail "move .claude/sdd.json into place"
  rm -f -- "$new" "$GROW_OLD"
  GROW_REC_N="$n" # counted above, so nothing is left to fail between the two moves and the arming
  # shellcheck disable=SC2034  # read by the summary line of stamp.sh
  [[ -n "$v_want" ]] && V_RECORDED=1
  # The summary of the stamp reads these: the config and the record were written, not skipped.
  local c kept=()
  for c in "${COLLISIONS[@]}"; do [[ "$c" == "$GROW_CFG" || "$c" == "$GROW_REC" ]] || kept+=("$c"); done
  COLLISIONS=(${kept[@]+"${kept[@]}"}); kept=()
  for c in ${SKIPPED[@]+"${SKIPPED[@]}"}; do [[ "$c" == "$GROW_CFG" || "$c" == "$GROW_REC"* ]] || kept+=("$c"); done
  SKIPPED=(${kept[@]+"${kept[@]}"})
}

# grow_forge_report: the one line, after the arming.
grow_forge_report() {
  local armed="armed (core.hooksPath=.githooks, merge.ff=false)" t
  [[ "${GH_ARMED:-0}" -eq 1 ]] || armed="NOT armed (see above)"
  t="$(setlist_shown text "$GROW_TRUNK")"
  printf 'stamp.sh: grew the forge check to the solo profile.\n'
  slh_say_items 1 "  " ".claude/stamp-record.json names $GROW_REC_N files: the ${#WRITTEN[@]} this run wrote and $([[ "$GROW_HAD_REC" -eq 1 ]] && printf 'those of the forge add' || printf 'the files of the forge check it found')
.claude/sdd.json was merged with every key it carried: the trunk $t kept, profile solo
audit.baseline is $(jq -r '.audit.baseline // "none"' "$TARGET/$GROW_CFG" 2>/dev/null) ($GROW_BASELINE_FROM)
$armed"
  slh_say_items 1 "" "Commit on this branch and open the pull request: it is judged under the forge profile its base records.
Merge it before any other pull request: one merged on $t first is a merge after this baseline that no local
hook saw, and the first push names it. To clear that, set audit.baseline to that merge in one commit."
  [[ "$GROW_GATES_WROTE" -ne 1 ]] || printf 'stamp.sh: .claude/sdd.json had no gates block, so the grow wrote the single gate_command at close and push:\n  %s\n' \
    "$(setlist_shown text "$(jq -c '.gates' "$TARGET/$GROW_CFG" 2>/dev/null)")"
}
