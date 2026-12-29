#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -u

SLH_AUDIT_WANTS_INTERFACE=4
SLH_AUDIT_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
SLH_AUDIT_READ=""
SLH_AUDIT_LIB=""
case "$SLH_AUDIT_HERE" in
  */.claude/hooks) SLH_AUDIT_TRY="$(cd "$SLH_AUDIT_HERE/../.." 2>/dev/null && pwd)/.githooks/setlist-hook-lib.sh" ;;
  *) SLH_AUDIT_TRY="$(cd "$SLH_AUDIT_HERE/.." 2>/dev/null && pwd)/templates/git-hooks/setlist-hook-lib.sh" ;;
esac
SLH_AUDIT_READ="$SLH_AUDIT_TRY" # printed below with every byte outside printable ASCII as ?: no library, so no printer
[[ -n "$SLH_AUDIT_HERE" && -f "$SLH_AUDIT_TRY" ]] && SLH_AUDIT_LIB="$SLH_AUDIT_TRY"
unset SLH_LIB_INTERFACE # only the library read here may declare it, never the environment of the caller
if [[ -n "$SLH_AUDIT_LIB" ]]; then
  # shellcheck source=/dev/null
  . "$SLH_AUDIT_LIB"
fi
if [[ -z "$SLH_AUDIT_LIB" || "${SLH_LIB_INTERFACE:-}" != "$SLH_AUDIT_WANTS_INTERFACE" ]]; then
  if [[ -z "$SLH_AUDIT_LIB" ]]; then SLH_AUDIT_WHY="there is no hook library at ${SLH_AUDIT_READ:-a path beside it}"
  else SLH_AUDIT_WHY="the hook library at $SLH_AUDIT_READ declares interface ${SLH_LIB_INTERFACE:-none}, and this audit reads interface $SLH_AUDIT_WANTS_INTERFACE"; fi
  printf 'trunk-audit.sh [SLH-AUDIT-LIBRARY]: %s, so this audit audited nothing: its predicates live in that library, and an audit that read none, or another release'"'"'s, would attest to rules nobody declared. Refusing rather than passing: a check that cannot run has not passed. '\
'Merging the trunk that carries .githooks/setlist-hook-lib.sh also delivers it, and the plugin'"'"'s own audit carries its own.\nNext: run /setlist-sdd:upgrade in this worktree to deliver the library this audit came with.
' "$(printf '%s' "$SLH_AUDIT_WHY" | LC_ALL=C tr -c ' -~' '?')" >&2
  exit 2
fi

INSTANCE="."
SINCE=""
SINCE_GIVEN=0
UNTIL=""
CONFIG_FROM=""
REMOTE_TIP=""
AUDIT_RECORD=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --since=*) SINCE="${1#--since=}"; SINCE_GIVEN=1; shift ;;
    --until=*) UNTIL="${1#--until=}"; shift ;;
    --config-from=*) CONFIG_FROM="${1#--config-from=}"; shift ;;
    --remote-tip=*) REMOTE_TIP="${1#--remote-tip=}"; shift ;;
    --record) AUDIT_RECORD=1; shift ;;
    --since|--until|--config-from|--remote-tip)
      if [[ $# -lt 2 ]]; then
        slh_line_next "[SLH-AUDIT-USAGE] %n needs a <ref> value. A missing value used to loop forever rather than say so. Next: run the audit again with a ref after the option, for example --since HEAD~5." "$1"; printf 'trunk-audit.sh: %s\nNext: %s\n' "$SLH_LINE" "$SLH_NEXT" >&2
        exit 2
      fi
      case "$1" in --since) SINCE="$2"; SINCE_GIVEN=1 ;; --until) UNTIL="$2" ;; --remote-tip) REMOTE_TIP="$2" ;; *) CONFIG_FROM="$2" ;; esac
      shift 2
      ;;
    *) INSTANCE="$1"; shift ;;
  esac
done

die() { # the head of the line after the prefix, then the text from its last " Next: " on its own line
  slh_line_next "$@"; printf 'trunk-audit.sh: %s\n' "$SLH_LINE" >&2
  [ -z "$SLH_NEXT" ] || printf 'Next: %s\n' "$SLH_NEXT" >&2
  exit 2
}
audit_violation_line() { # audit_violation_line <code> <sentence> [<value>...]: the VIOLATION line, its Next line, VIOLATIONS + 1
  local c="$1"; shift; slh_line_next "$@"; printf 'VIOLATION %s  [%s] %s\n' "$SHORT" "$c" "$SLH_LINE"
  [ -z "$SLH_NEXT" ] || printf 'Next: %s\n' "$SLH_NEXT"
  VIOLATIONS=$((VIOLATIONS + 1))
}
audit_subject() { [[ -n "$SUBJ" ]] || SUBJ="$(git -C "$INSTANCE" log --no-show-signature --no-color -1 --format=%s "$C" | cut -c1-58)"; slh_line "%t" "$SUBJ"; printf '          %s\n' "$SLH_LINE"; }
audit_violation() { audit_violation_line "$@"; audit_subject; } # the VIOLATION line, then the commit subject under it

# child. A failure refuses by name in the SLH-REF-NOT-AUDITED shape (the code,
audit_what() { # audit_what <sentence> [<value>...]: AW_S, AW_V (one value per directive) and AW_N, the words they take
  local r="$1"; AW_S="$1"; AW_V=(); AW_N=1; shift
  while [[ "$r" == *%[nNtp]* ]]; do r="${r#*%[nNtp]}"; AW_V+=("${1-}"); [ $# -eq 0 ] || shift; AW_N=$((AW_N + 1)); done
}
audit_git_refuse() { # audit_git_refuse <what> [<value>...] <status phrase> <git args...>: the what read by audit_what
  local st cmd; audit_what "$@"; shift "$AW_N"; st="$1"; shift
  cmd="$(printf 'git %s' "$*" | cut -c1-240)"; slh_line "$AW_S" ${AW_V[@]+"${AW_V[@]}"}
  slh_line_next "%t %t while reading %t, so this audit audited nothing: an answer git could not produce is not an empty answer, and no verdict is reported for a walk that did not finish. A check that could not read has not passed. \
A missing or corrupt object, an object file git cannot read and a git process killed mid-read all look like this. Next: run that command in the instance to see the failure; git fsck names a damaged object." "$cmd" "$st" "$SLH_LINE"
  printf 'trunk-audit.sh [SLH-AUDIT-GIT-FAILED]: %s\nNext: %s\n' "$SLH_LINE" "$SLH_NEXT" >&2
  exit 2
}
audit_git() { # audit_git <var> <what> [<value>...] <git args...>: the var set to the git output; any nonzero status refuses
  local __agv="$1" __ago __agr=0; shift; audit_what "$@"; shift "$AW_N"
  __ago="$(git -C "$INSTANCE" "$@" 2>/dev/null)" || __agr=$?
  if [[ "$__agr" -eq 0 ]]; then printf -v "$__agv" '%s' "$__ago"; return 0; fi
  audit_git_refuse "$AW_S" ${AW_V[@]+"${AW_V[@]}"} "exited $__agr" "$@"
}
AUDIT_Z=()
audit_git_z() { # audit_git_z <what> [<value>...] <git args...>: AUDIT_Z set to the records; any nonzero status refuses
  audit_what "$@"; shift "$AW_N"
  slh_git_z "$INSTANCE" "$@" || audit_git_refuse "$AW_S" ${AW_V[@]+"${AW_V[@]}"} "$SLH_Z_WHY" "$@"
  AUDIT_Z=(${SLH_Z[@]+"${SLH_Z[@]}"})
}
audit_changed() { # audit_changed <what> [<value>...] <from> <to> [<diff option>...]: AUDIT_Z the paths that differ; a read that failed, or that printed not even the id it was given, refuses
  audit_what "$@"; shift "$AW_N"
  slh_changed "$INSTANCE" "$@" || audit_git_refuse "$AW_S" ${AW_V[@]+"${AW_V[@]}"} "$SLH_Z_WHY" diff-tree -r --name-only "$@"
  AUDIT_Z=(${SLH_Z[@]+"${SLH_Z[@]}"})
}
audit_spec_hits() { # audit_spec_hits <num>
  local f; SPEC_HITS=""; SPEC_HITS_N=0; SPEC_HIT1=""; SPEC_HITS_SHOWN=""
  for f in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do
    case "$f" in specs/"$1"-*.md) ;; *) continue ;; esac
    case "${f#specs/}" in */*) continue ;; esac
    SPEC_HITS="$SPEC_HITS${SPEC_HITS:+
}$f"; SPEC_HITS_N=$((SPEC_HITS_N + 1)); [[ -n "$SPEC_HIT1" ]] || SPEC_HIT1="$f"
    SPEC_HITS_SHOWN="$SPEC_HITS_SHOWN${SPEC_HITS_SHOWN:+
}${f//[$'\n\r']/?}"
  done
}
audit_in_lines() { # audit_in_lines <word> <text>: 0 when one line of the text is the word exactly
  case $'\n'"$2"$'\n' in *$'\n'"$1"$'\n'*) return 0 ;; esac
  return 1
}
AC_PK=("" "" "" "" "" "" "" "" "" "" "" "" "" "" "" ""); AC_PV=("" "" "" "" "" "" "" "" "" "" "" "" "" "" "" ""); AC_PN=0
AC_FK=("" "" "" "" "" "" "" ""); AC_FV=("" "" "" "" "" "" "" ""); AC_FN=0
AC_SK=("" "" "" ""); AC_SV=("" "" "" ""); AC_SN=0
AC_GK=("" "" "" ""); AC_GV=("" "" "" ""); AC_GN=0
audit_present() { # audit_present <rev> <path>: 0 present, 1 absent; a failed read refuses
  local __apf __apk="$1:$2" __api
  for ((__api = 0; __api < 16; __api++)); do [[ "${AC_PK[$__api]}" != "$__apk" ]] || return "${AC_PV[$__api]}"; done
  audit_git_z "whether %n exists at %n" "$2" "$1" --literal-pathspecs ls-tree -z --name-only "$1" -- "$2" # a tree name read literally
  AC_PK[$AC_PN]="$__apk"; AC_PV[$AC_PN]=1
  for __apf in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do [[ "$__apf" == "$2" ]] && { AC_PV[$AC_PN]=0; break; }; done
  __api=$AC_PN; AC_PN=$(( (AC_PN + 1) % 16 ))
  return "${AC_PV[$__api]}"
}
audit_file() { # audit_file <var> <rev> <path>: the var set to the file text, empty when absent; a failed read refuses
  local __afv="$1" __afk="$2:$3" __afi __aft=""
  for ((__afi = 0; __afi < 8; __afi++)); do [[ "${AC_FK[$__afi]}" != "$__afk" ]] || { printf -v "$__afv" '%s' "${AC_FV[$__afi]}"; return 0; }; done
  if audit_present "$2" "$3"; then
    audit_git __aft "%n at %n" "$3" "$2" show "$2:$3"
  fi
  printf -v "$__afv" '%s' "$__aft"
  AC_FK[$AC_FN]="$__afk"; AC_FV[$AC_FN]="$__aft"; AC_FN=$(( (AC_FN + 1) % 8 ))
}
audit_stamp() { # audit_stamp <var> <rev>: the plugin.version slh_stamp_version reads in the commit .claude/sdd.json
  local __asv="$1" __asi __ast
  for ((__asi = 0; __asi < 4; __asi++)); do [[ "${AC_SK[$__asi]}" != "$2" ]] || { printf -v "$__asv" '%s' "${AC_SV[$__asi]}"; return 0; }; done
  audit_file __ast "$2" .claude/sdd.json
  AC_SK[$AC_SN]="$2"; AC_SV[$AC_SN]="$(slh_stamp_version "$__ast")"
  printf -v "$__asv" '%s' "${AC_SV[$AC_SN]}"; AC_SN=$(( (AC_SN + 1) % 4 ))
}
audit_page() { # audit_page <var> <rev>: the commit specs/STATUS.md through the live-text reader, empty when absent
  local __agv="$1" __agi __agt
  for ((__agi = 0; __agi < 4; __agi++)); do [[ "${AC_GK[$__agi]}" != "$2" ]] || { printf -v "$__agv" '%s' "${AC_GV[$__agi]}"; return 0; }; done
  audit_file __agt "$2" specs/STATUS.md
  AC_GK[$AC_GN]="$2"; AC_GV[$AC_GN]="$(awk "$SLH_LIVE_TEXT_AWK" <<< "$__agt")" || tool_died awk "echo x | awk 1 (a working awk prints x)"
  printf -v "$__agv" '%s' "${AC_GV[$AC_GN]}"; AC_GN=$(( (AC_GN + 1) % 4 ))
}

[[ -d "$INSTANCE" ]] || die "[SLH-AUDIT-USAGE] not a directory: %t. Next: run the audit again with the instance's directory as its argument." "$INSTANCE"
command -v jq >/dev/null 2>&1 || die "[SLH-NO-JQ] jq is required to read .claude/sdd.json. Next: install jq, then run the push or the audit again."
if [[ "$(printf '{"probe":"x"}\n' | jq -r '.probe' 2>/dev/null)" != "x" ]]; then
  printf 'trunk-audit.sh [SLH-JQ-BROKEN]: jq is installed but does not work here: run on a one-key document it did not print the value back (it exited nonzero, or exited 0 and printed nothing), so this audit cannot read .claude/sdd.json and would otherwise report a trunk it never read. '\
'A broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this, and your .claude/sdd.json is not the problem.\nNext: run jq --version to see the failure, then reinstall jq.\n' >&2
  exit 2
fi

tool_died() { # tool_died <name> [<probe>]: the refusal for a tool that failed while the audit read, exit 2; the probe is the one-line check that shows it
  local why="it is installed but does not work"; command -v "$1" >/dev/null 2>&1 || why="it is not on the PATH"
  printf 'trunk-audit.sh [SLH-NO-TOOLCHAIN]: %s cannot be used here (%s), so this audit cannot read the trunk and would otherwise report it clean. The audit stops rather than passing.\nNext: run %s here, then reinstall %s if it fails.\n' "$1" "$why" "${2:-"echo x | $1"}" "$1" >&2
  exit 2
}
probe_tool() { # probe_tool <name> <expected> <command...>
  local name="$1" want="$2" got; shift 2
  got="$(printf 'x\n' | "$@" 2>/dev/null)" || got="" # fail-open-ok: a failure leaves got empty, which is not the expected value, so the guard below fires
  got="${got//[[:space:]]/}"
  [ "$got" = "$want" ] && return 0
  local a d=""; for a in "$@"; do case "$a" in *[!A-Za-z0-9/^.=_-]*) d="$d '$a'" ;; *) d="$d $a" ;; esac; done # the probe as a person types it
  tool_died "$name" "echo x |$d (a working $name prints $want)"
}
probe_tool awk  x awk '{ print }'
probe_tool sed  y sed 's/x/y/'
probe_tool tr   y tr 'x' 'y'
probe_tool grep x grep -E '^x$'
probe_tool cut  x cut -c1
probe_tool wc   1 wc -l
probe_tool head x head -n1
probe_tool tail x tail -n1
probe_tool sort x sort
SDD="$INSTANCE/.claude/sdd.json"
CFG_TMPD=""
if [[ -n "$CONFIG_FROM" ]]; then
  CFG_TMPD="$(mktemp -d 2>/dev/null)" || CFG_TMPD=""
  [[ -n "$CFG_TMPD" ]] || die "[SLH-NO-WORKSPACE] --config-from %n: no private workspace for the pushed commit's .claude/sdd.json. Next: point TMPDIR at a writable directory, then push again." "$CONFIG_FROM"
  trap 'rm -rf "$CFG_TMPD"' EXIT
  git -C "$INSTANCE" show "$CONFIG_FROM:.claude/sdd.json" > "$CFG_TMPD/sdd.json" 2>/dev/null \
    || die "[SLH-PUSHED-CONFIG-UNREAD] --config-from %n: that commit carries no readable .claude/sdd.json. Next: run git show %n:.claude/sdd.json here to see the error; git fsck names a damaged object." "$CONFIG_FROM" "$CONFIG_FROM"
  SDD="$CFG_TMPD/sdd.json"
fi
cfg_shown() { if [[ -n "${CFG_TMPD:-}" ]]; then printf '.claude/sdd.json at %s' "$(slh_bound name "$CONFIG_FROM")"; else printf '%s' "$SDD"; fi; }
[[ -f "$SDD" ]] || die "[SLH-NOT-AN-INSTANCE] no .claude/sdd.json at %t; this is not a framework instance. Next: run the audit again with the directory that carries .claude/sdd.json." "$INSTANCE"
jq -e . "$SDD" >/dev/null 2>&1 || die "[SLH-UNREADABLE-CONFIG] the .claude/sdd.json this audit reads does not parse. Next: run jq . on that file to find the syntax error, and jq --version only if that is clean."

TRUNK="$(jq -r '.trunk // "main"' "$SDD")"
mapfile_roles() { jq -r 'if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string")' "$SDD"; }
# THE SHAPE, in lockstep with the hook library and the scope hook (1.1.0 final leg, F13).
if [[ "$(jq -r 'if (.roles == null) then "absent" elif ((.roles | type) == "object") then "ok" else "bad" end' "$SDD" 2>/dev/null)" == "bad" ]]; then
  die "[SLH-ROLES-SHAPE] .claude/sdd.json has a \"roles\" value that is not an object, so the role paths this audit reads cannot be established and it would report a trunk carrying unreviewed feature code as clean. Next: set \"roles\" in .claude/sdd.json to an object such as {\"src\": \"src\", \"tests\": \"tests\"}."
fi
# refuses the same ([FC-SHALLOW-CHECKOUT]), and this is the layer that runs at
AUDIT_SHALLOW=""
audit_git AUDIT_SHALLOW "whether this clone is shallow" rev-parse --is-shallow-repository
if [[ "$AUDIT_SHALLOW" == "true" ]]; then
  die "[SLH-SHALLOW-CLONE] %t is a shallow clone, so the history this audit walks is not here and a clean report would say nothing about what the trunk actually carries. A check that could not read has not passed. A clone that has the full history can be audited instead. Next: run git fetch --unshallow here, then run the audit again." "$INSTANCE"
fi

ROLES="$(mapfile_roles)"
_roles_all="$(mapfile_roles; printf x)"; _roles_all="${_roles_all%x}"
while [[ -n "$_roles_all" ]]; do
  _role="${_roles_all%%$'\n'*}"
  case "$_roles_all" in *$'\n'*) _roles_all="${_roles_all#*$'\n'}" ;; *) _roles_all="" ;; esac
  slh_role_norm_v "$_role"
  [[ -n "$SLH_ROLE_NORMED" ]] || die "[SLH-ROLES-SHAPE] %t declares the role path %n in \"roles\", which names no directory: with its leading ./ and its slashes read away nothing is left, so it would mean the whole tree or nothing, and this audit would report the trunk clean whatever it carries. \
Next: in %t, replace %n in \"roles\" with the directory your code lives in, or remove that entry." "$(cfg_shown)" "$_role" "$(cfg_shown)" "$_role"
done
[[ -n "$ROLES" ]] || die "[SLH-ROLES-SHAPE] no role paths recorded in %t. Next: set each value of \"roles\" in %t to a directory path string, for example \"src\"." "$SDD" "$SDD"

while IFS= read -r _role; do
  [[ -n "$_role" ]] || continue
  case "$_role" in
    *'*'*|*'?'*|*'['*)
      die "[SLH-ROLES-SHAPE] %t declares the role path %n, which carries a glob character (* ? [). This audit matches role paths literally and the commit-time hooks would expand it against the working directory, so one spelling would mean two different sets and this report could not be trusted either way. \
Next: replace %n in the roles with the directory itself, one role per path." "$(cfg_shown)" "$_role" "$_role" ;;
  esac
  case "/$_role/" in
    */../*)
      die "[SLH-ROLES-SHAPE] %t declares the role path %n, which has a .. segment. Git records no path with one, so this audit would match nothing under it and report the trunk clean whatever it carries. Next: replace %n in the roles with the directory's path from the repository root." "$(cfg_shown)" "$_role" "$_role" ;;
  esac
  _rt="$_role"; while [[ "${_rt#./}" != "$_rt" ]]; do _rt="${_rt#./}"; done
  case "/$_rt/" in
    */./*)
      die "[SLH-ROLES-SHAPE] %t declares the role path %n, which has a . segment after its start. Git records no path with one, so this audit would match nothing under it and report the trunk clean whatever it carries. Next: replace %n in the roles with the directory's path from the repository root." "$(cfg_shown)" "$_role" "$_role" ;;
  esac
done <<EOF
$ROLES
EOF

case "$TRUNK" in
  HEAD|@|*@\{*\}*)
    die "[SLH-TRUNK-NOT-A-BRANCH] the recorded trunk %n names a POSITION rather than a branch, so which ref this audit reads would depend on where HEAD happens to point rather than on what this project protects. Next: set \"trunk\" in .claude/sdd.json to the plain local branch name, for example \"main\"." "$TRUNK"
    ;;
esac

git -C "$INSTANCE" rev-parse --verify --quiet "$TRUNK" >/dev/null 2>&1 \
  || die "[SLH-TRUNK-NOT-A-BRANCH] the recorded trunk %n does not resolve in this repository. Next: set \"trunk\" in .claude/sdd.json to the plain local branch name, for example \"main\"." "$TRUNK"

if ! git -C "$INSTANCE" show-ref --verify --quiet "refs/heads/$TRUNK" 2>/dev/null; then
  TRUNK_FULL="$(git -C "$INSTANCE" rev-parse --symbolic-full-name "$TRUNK" 2>/dev/null || true)" # fail-open-ok: an unresolvable spelling leaves TRUNK unchanged and is refused by the show-ref check below, never audited
  case "$TRUNK_FULL" in
    refs/heads/*)
      TRUNK="${TRUNK_FULL#refs/heads/}"
      ;;
    refs/remotes/*)
      TRUNK_CAND="${TRUNK_FULL#refs/remotes/}"
      TRUNK_CAND="${TRUNK_CAND#*/}"
      if git -C "$INSTANCE" show-ref --verify --quiet "refs/heads/$TRUNK_CAND" 2>/dev/null; then
        TRUNK="$TRUNK_CAND"
      fi
      ;;
  esac
  git -C "$INSTANCE" show-ref --verify --quiet "refs/heads/$TRUNK" 2>/dev/null \
    || die "[SLH-TRUNK-NOT-A-BRANCH] the recorded trunk %n is not a local branch in this repository, so this audit would read a ref that is not the trunk being pushed and could report it clean. Next: set \"trunk\" in .claude/sdd.json to the plain local branch name, for example \"main\"." "$TRUNK"
fi

AUDIT_TIP="$TRUNK"
if [[ -n "$UNTIL" ]]; then
  git -C "$INSTANCE" rev-parse --verify --quiet "${UNTIL}^{commit}" >/dev/null 2>&1 \
    || die "[SLH-AUDIT-USAGE] the --until value '%t' does not resolve to a commit in this repository, so there is nothing to audit and a clean report would be a false attestation. Next: run the audit again with an --until that names a commit this clone holds." "$UNTIL"
  AUDIT_TIP="$UNTIL"
fi
AUDIT_REV="$AUDIT_TIP"
[[ -n "$UNTIL" ]] || AUDIT_REV="refs/heads/$TRUNK"

DECLARED_BASELINE=""
BASELINE_FRAME=""
BASELINE_FLOOR=""
REMOTE_TIP_REV=""
if [[ -n "$REMOTE_TIP" && "$REMOTE_TIP" == *[!0]* ]]; then
  if REMOTE_TIP_REV="$(git -C "$INSTANCE" rev-parse --verify --quiet "${REMOTE_TIP}^{commit}" 2>/dev/null)"; then _rc=0; else _rc=$?; REMOTE_TIP_REV=""; fi
  [[ "$_rc" -le 1 ]] || die "[SLH-BASELINE-UNRESOLVED] git could not read the remote's trunk tip %n in this clone (exited %t), so the walk's floor is unknown and a clean report would attest to commits it may not have read. Next: run git fsck in this clone to name the damaged object." "$REMOTE_TIP" "$_rc"
fi
F_ROW=""; FLOOR_MB=""; NEW_REF=0
case "$REMOTE_TIP" in *[!0]*|"") ;; *) NEW_REF=1 ;; esac # an all-zero remote tip: this push creates the trunk ref (the newref row of table F)
if [[ "$SINCE_GIVEN" -eq 0 ]]; then
  BL_VERDICT="$(slh_baseline_frame "$INSTANCE" "$SDD" "$AUDIT_REV")"
  BL_SHOWN="$(jq -r '(.audit.baseline? // empty) | tostring' "$SDD" 2>/dev/null || true)" # fail-open-ok: display only, the verdict above decides
  case "$BL_VERDICT" in
    "frame "*|"refuse SLH-BASELINE-AT-TIP "*)
      if [[ -n "$REMOTE_TIP_REV" ]]; then
        if FLOOR_MB="$(git -C "$INSTANCE" merge-base "$AUDIT_REV" "$REMOTE_TIP_REV" 2>/dev/null)"; then _rc=0; else _rc=$?; FLOOR_MB=""; fi
        [[ "$_rc" -le 1 ]] || die "[SLH-BASELINE-UNRESOLVED] git could not compute where the pushed trunk tip (%t) meets the remote's trunk tip (%n), so the walk's floor is unknown and a clean report would attest to commits it may not have read. Next: run git fsck in this clone to name the damaged object." "$AUDIT_TIP" "$REMOTE_TIP"
      fi ;;
  esac
  case "$BL_VERDICT" in
    absent) F_ROW=F1 ;;
    "frame "*)
      read -r _ BASELINE_FRAME DECLARED_BASELINE <<< "$BL_VERDICT"
      SINCE="$BASELINE_FRAME"; F_ROW=F3; [[ "$BASELINE_FRAME" == "$DECLARED_BASELINE" ]] || F_ROW=F8; [[ "$F_ROW$NEW_REF" != F81 ]] || F_ROW=F4
      if [[ -n "$FLOOR_MB" && "$FLOOR_MB" != "$SINCE" ]]; then
        if git -C "$INSTANCE" merge-base --is-ancestor "$FLOOR_MB" "$SINCE" 2>/dev/null; then _rc=0; else _rc=$?; fi
        [[ "$_rc" -le 1 ]] || die "[SLH-BASELINE-UNRESOLVED] git could not compare the merge-base %n with the frame %n, so the walk's floor is unknown. Next: run git fsck in this clone to name the damaged object." "$FLOOR_MB" "$SINCE"
        if [[ "$_rc" -eq 0 ]]; then SINCE="$FLOOR_MB"; BASELINE_FLOOR="$FLOOR_MB"; F_ROW=F2; fi
      fi
      ;;
    "refuse SLH-BASELINE-AT-TIP "*)
      _tip=""; audit_git _tip "the pushed trunk tip %n" "$AUDIT_TIP" rev-parse --verify --quiet "${AUDIT_REV}^{commit}" # its status read: an empty tip read as a floor below it
      if [[ -n "$FLOOR_MB" && "$FLOOR_MB" != "$_tip" ]]; then
        BASELINE_FRAME="$_tip"; DECLARED_BASELINE="$BL_SHOWN"; SINCE="$FLOOR_MB"; BASELINE_FLOOR="$FLOOR_MB"; F_ROW=F5
      else
        die "[SLH-BASELINE-AT-TIP] %t records audit.baseline %n, which the history being audited (%t) reaches only through a merge's second parent at its tip, so the frame would be the tip itself and the walk would read none of the commits on its own first-parent line. That is the shape of a branch forked before the baseline with the trunk merged into it. \
A baseline recorded on the trunk's first-parent line also clears it. Next: push to the remote that carries the trunk, so the audit walks from where the two meet." "$(cfg_shown)" "$BL_SHOWN" "$AUDIT_TIP"
      fi
      ;;
    "refuse SLH-BASELINE-MALFORMED type")
      die "[SLH-BASELINE-MALFORMED] %t has an \"audit\" value that is not an object, or an \"audit.baseline\" that is present and is not a string (JSON false and null are values, not an absent key), so the declared baseline cannot be read and this audit would silently walk from the default instead of the frame this instance declares. \
Removing the key audits from the commit that introduced .claude/sdd.json. Next: set \"audit\" to an object: {\"baseline\": \"<full 40-character commit id>\"}." \
        "$(cfg_shown)" ;;
    "refuse SLH-BASELINE-MALFORMED shape")
      die "[SLH-BASELINE-MALFORMED] %t records audit.baseline %n, which is not a full 40-character commit id in lowercase hex: it names a ref, an abbreviation or a position rather than a commit, and this audit decides by identity because a ref moves and an abbreviation can stop being unique. \
Removing the key audits from the commit that introduced .claude/sdd.json. Next: record as audit.baseline the full id that git rev-parse %n prints." "$(cfg_shown)" "$BL_SHOWN" "$BL_SHOWN" ;;
    "refuse SLH-BASELINE-UNRESOLVED commit")
      die "[SLH-BASELINE-UNRESOLVED] %t records audit.baseline %n, which does not resolve to a commit in this repository, so the audit cannot establish what to walk and a clean report would be a false attestation. Removing the key audits from the commit that introduced .claude/sdd.json. Next: record as audit.baseline the full id of a commit this repository carries." "$(cfg_shown)" "$BL_SHOWN" ;;
    "refuse SLH-BASELINE-NOT-ANCESTOR "*)
      die "[SLH-BASELINE-NOT-ANCESTOR] %t records audit.baseline %n, which is not an ancestor of the history being audited (%t): no commit of that history contains it, so it declares no frame this audit could walk from, and a clean report would be a false attestation. \
Removing the key audits from the commit that introduced .claude/sdd.json. Next: record as audit.baseline the full id of a commit on this trunk." "$(cfg_shown)" "$BL_SHOWN" "$AUDIT_TIP" ;;
    *)
      die "[SLH-BASELINE-UNRESOLVED] %t records audit.baseline %n, and git could not answer which commit of the history being audited (%t) first contains it, so the frame cannot be computed; a guessed frame would walk less than the declaration says. \
Removing the key audits from the commit that introduced .claude/sdd.json. Next: run git fsck in this clone to name the damaged object." "$(cfg_shown)" "$BL_SHOWN" "$AUDIT_TIP" ;;
  esac
fi

if [[ -z "$SINCE" ]]; then
  _since_adds=""
  audit_git _since_adds "the history for the commit that introduced .claude/sdd.json" log --no-show-signature --no-color --root --format=%H --diff-filter=A ${CONFIG_FROM:+"$CONFIG_FROM"} -- .claude/sdd.json
  SINCE="$(tail -n1 <<< "$_since_adds")"
  [[ -n "$SINCE" ]] || die "[SLH-BASELINE-UNRESOLVED] cannot find the commit that introduced .claude/sdd.json. Next: record as audit.baseline in .claude/sdd.json the full id of the commit this project adopted Setlist at."
fi

git -C "$INSTANCE" rev-parse --verify --quiet "${SINCE}^{commit}" >/dev/null 2>&1 \
  || die "[SLH-BASELINE-UNRESOLVED] the baseline '%t' does not resolve to a commit in this repository, so the audit cannot establish what to walk. Next: run the audit again with a --since that names a commit on the trunk." "$SINCE"

# report stays byte-identical (the differentials in shards 14 and 17 compare it); any other prints quoted
__in="$(cd "$INSTANCE" && pwd)"; slh_line "trunk audit: %p" "${__in##*/}"; printf '%s\n' "$SLH_LINE"
_cfg_src="working tree"
[[ -z "${CFG_TMPD:-}" ]] || _cfg_src="$(git -C "$INSTANCE" rev-parse --short "$CONFIG_FROM" 2>/dev/null || slh_bound name "$CONFIG_FROM")" # fail-open-ok: display only, the configuration was read above
slh_line "  trunk: %p   roles: %p   config: %t" "$TRUNK" "$ROLES" "$_cfg_src"; printf '%s\n' "$SLH_LINE"
# check stderr stays byte-identical (0157 ruling E-b).
BASELINE_NOTE=""
if [[ "$SINCE_GIVEN" -eq 0 ]]; then
  if [[ -z "$DECLARED_BASELINE" ]]; then BASELINE_NOTE=" (default)"
  elif [[ "$BASELINE_FRAME" == "$DECLARED_BASELINE" ]]; then BASELINE_NOTE=" (declared)"
  else BASELINE_NOTE=" (declared $(git -C "$INSTANCE" rev-parse --short "$DECLARED_BASELINE"), framed at the first trunk commit that contains it)"; fi
  [[ -z "$BASELINE_FLOOR" ]] || BASELINE_NOTE=" (declared $(git -C "$INSTANCE" rev-parse --short "$DECLARED_BASELINE"), walked from where the pushed tip meets the remote's trunk)"
  BASELINE_NOTE="$BASELINE_NOTE, row $F_ROW"
fi
AUDIT_SINCE_SHORT="$(git -C "$INSTANCE" rev-parse --short "$SINCE")"; AUDIT_SINCE_SUBJ="$(git -C "$INSTANCE" log --no-show-signature --no-color -1 --format=%s "$SINCE" | cut -c1-40)"
slh_line "  since: %t (%t)%t" "$AUDIT_SINCE_SHORT" "$AUDIT_SINCE_SUBJ" "$BASELINE_NOTE"
AUDIT_F4_LINE=""
[[ "$AUDIT_RECORD" -eq 1 ]] || printf '%s\n\n' "$SLH_LINE"
if [[ "$F_ROW" == F4 ]]; then
  audit_git _uw "the commits below the frame %n" "$BASELINE_FRAME" rev-list --count --first-parent "$BASELINE_FRAME^1" --not "$DECLARED_BASELINE"
  if [[ "${_uw:-0}" -gt 0 ]]; then
    _fs="$(git -C "$INSTANCE" rev-parse --short "$BASELINE_FRAME")"; _ds="$(git -C "$INSTANCE" rev-parse --short "$DECLARED_BASELINE")"
    slh_line_next "%t commit(s) below the frame %n were not walked; the declared baseline %n is not among them. Next: read those commits by hand; Known limitations, deliberate evasion, says why they are not walked." "$_uw" "$_fs" "$_ds"
    if [[ "$AUDIT_RECORD" -eq 1 ]]; then AUDIT_F4_LINE="$SLH_LINE"$'\n'"Next: $SLH_NEXT"; else printf 'report    [SLH-BASELINE-UNWALKED] %s\nNext: %s\n\n' "$SLH_LINE" "$SLH_NEXT"; fi
  fi
fi

AUDIT_PAGE_FLIPS_AWK='function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x } FILENAME == ARGV[1] { if (NF >= 5 && trim($4) == "CLOSED") old[trim($2)] = 1; next } NF >= 5 { t = trim($2); if (trim($4) == "CLOSED") cl[t] = 1; if (t ~ /^[0-9]+[a-z]*$/) l[++k] = t } END { for (i = 1; i <= k; i++) if ((l[i] in cl) && !(l[i] in old)) print l[i] }'
row_is_closed() { # row_is_closed <status-md-text> <spec-num>
  printf '%s\n' "$1" | sed 's/\\|/ /g' | SLH_NUM="$2" awk -F'|' '
    function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x }
    # AS TEXT: a field and an ENVIRON value are both strnum, so an unpadded cell 3,
    # 03 or 3.0 equalled 0003 as a number on every awk; the concatenation with "" makes each a string.
    NF >= 5 && (trim($2) "") == (ENVIRON["SLH_NUM"] "") && trim($4) == "CLOSED" { found = 1 }
    END { exit found ? 0 : 1 }
  '
}

ROLE_FOLDS=""   # one line per role: "<0|1><TAB><role as declared>"
_rf_seen=""
while IFS= read -r _rrole; do
  [[ -n "$_rrole" ]] || continue
  _rfdir="$INSTANCE/$_rrole"
  while [[ ! -d "$_rfdir" && "$_rfdir" == "$INSTANCE"/* ]]; do _rfdir="$(dirname "$_rfdir")"; done
  [[ -d "$_rfdir" ]] || _rfdir="$INSTANCE"
  case "$_rf_seen" in
    *"|$_rfdir=1|"*) _rf=1 ;;
    *"|$_rfdir=0|"*) _rf=0 ;;
    *)
      _rf=0
      _rfname=".setlist-case-probe.$$.${RANDOM:-0}"
      _rfupper="$(printf '%s' "$_rfname" | tr '[:lower:]' '[:upper:]')" || tool_died tr "echo x | tr x y (a working tr prints y)"
      if ( : > "$_rfdir/$_rfname" ) 2>/dev/null; then
        [[ -e "$_rfdir/$_rfupper" ]] && _rf=1
        rm -f "$_rfdir/$_rfname" 2>/dev/null
      else
        die "[SLH-CASE-PROBE-FAILED]: the case-folding probe could not write under %t, so whether the filesystem a role directory lives on folds case is unknown and role paths cannot be matched either way. A check that could not run has not passed. A copy of the instance where it is writable can be audited instead. Next: make %t writable, then run the audit again." "$_rfdir" "$_rfdir"
      fi
      _rf_seen="$_rf_seen|$_rfdir=$_rf|" ;;
  esac
  ROLE_FOLDS="$ROLE_FOLDS$_rf	$_rrole
"
done <<ROLESEOF
$ROLES
ROLESEOF

ROLE_N_F=(); ROLE_N_R=(); ROLE_N_L=()
while IFS='	' read -r _nrf _nr; do
  [[ -n "$_nr" ]] || continue
  slh_role_norm_v "$_nr"; _nr="$SLH_ROLE_NORMED"
  [[ -n "$_nr" ]] || continue
  _nrl=""; if [[ "$_nrf" == "1" ]]; then slh_fold "$_nr"; _nrl="$SLH_FOLD"; fi
  ROLE_N_F+=("$_nrf"); ROLE_N_R+=("$_nr"); ROLE_N_L+=("$_nrl")
done <<FOLDSEOF
$ROLE_FOLDS
FOLDSEOF
audit_fold() { slh_fold "$1"; AUDIT_FOLD="$SLH_FOLD"; } # audit_fold <text> -> AUDIT_FOLD
touches_role_file() { # touches_role_file <path> -> 0 if the path is under a role
  local f="$1" fl="" r i n=${#ROLE_N_R[@]}
  for ((i = 0; i < n; i++)); do
    if [[ "${ROLE_N_F[$i]}" == "1" ]]; then
      [[ -n "$fl" ]] || { audit_fold "$f"; fl="$AUDIT_FOLD"; }
      r="${ROLE_N_L[$i]}"
      case "$fl" in "$r"/*|"$r") return 0 ;; esac
    else
      r="${ROLE_N_R[$i]}"
      case "$f" in "$r"/*|"$r") return 0 ;; esac
    fi
  done
  return 1
}

touches_role() { # touches_role <from> <to>
  local f
  audit_changed "the files changed between %n and %n" "$1" "$2" "$1" "$2"
  for f in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do
    [[ -n "$f" ]] || continue
    touches_role_file "$f" && return 0
  done
  return 1
}

touches_role_tree() { # touches_role_tree <commit>
  local f
  audit_git_z "the tree of %n" "$1" ls-tree -r -z --name-only "$1"
  for f in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do
    [[ -n "$f" ]] || continue
    touches_role_file "$f" && return 0
  done
  return 1
}

RULE_BASELINE="$BASELINE_FRAME"
_rb_adds=""
if [[ -z "$RULE_BASELINE" ]]; then
  audit_git _rb_adds "the history for the commit that introduced .claude/sdd.json" log --no-show-signature --no-color --root --diff-filter=A --format=%H ${CONFIG_FROM:+"$CONFIG_FROM"} -- .claude/sdd.json
  RULE_BASELINE="$(tail -n1 <<< "$_rb_adds")"
fi
if [[ -z "$RULE_BASELINE" ]]; then
  audit_git _rb_adds "the history for the commit that introduced .githooks/setlist-hook-lib.sh" log --no-show-signature --no-color --root --diff-filter=A --format=%H ${CONFIG_FROM:+"$CONFIG_FROM"} -- .githooks/setlist-hook-lib.sh
  RULE_BASELINE="$(tail -n1 <<< "$_rb_adds")"
fi

audit_is_ancestor() { # audit_is_ancestor <a> <b>: 0 when a is an ancestor of b, 1 when not; a failed call refuses
  local __air=0
  git -C "$INSTANCE" merge-base --is-ancestor "$1" "$2" >/dev/null 2>&1 || __air=$?
  case "$__air" in 0|1) return "$__air" ;; esac
  audit_git_refuse "whether %n is an ancestor of %n" "$1" "$2" "exited $__air" merge-base --is-ancestor "$1" "$2"
}
post_baseline() {
  [[ -n "$RULE_BASELINE" ]] || return 0
  audit_is_ancestor "$RULE_BASELINE" "$1"
}

in_established_history() {
  [[ -n "$RULE_BASELINE" ]] || return 1
  audit_is_ancestor "$1" "$RULE_BASELINE"
}

adoption_clause() { # adoption_clause -> the clause a post-baseline refusal carries
  if [[ -n "$RULE_BASELINE" ]]; then
    printf ', made after this instance adopted the rules'
  else
    printf ', in a history that records no adoption point, so it is read as made under the rules'
  fi
}

VIOLATIONS=0
AUDITED=0
AUDIT_SAID=0
audit_said() { AUDIT_SAID=1; printf "$@"; } # audit_said <printf arguments>: a report line, the commit marked
audit_next() { [ -z "$SLH_NEXT" ] || printf 'Next: %s\n' "$SLH_NEXT"; SLH_NEXT=""; } # audit_next: the Next line of the report slh_line_next read last
CLEAN=0
CHORES=0

if [[ -z "$SLH_TEMPLATE_FENCE_AWK" ]]; then
  die "[SLH-AUDIT-LIBRARY] the template-fence reader is empty, so no Closing report can be read and no diagram claim can be checked. Refusing rather than reporting clean. Next: run /setlist-sdd:upgrade in this worktree to reinstall the trunk audit, then run it again."
fi


audit_diagram_armed() { # audit_diagram_armed <base>: 0 armed, 1 unarmed; a read that failed refuses
  local __ada=0
  slh_diagram_switch_on "$INSTANCE" "$1" || __ada=$?
  [[ "$__ada" -ne 2 ]] || audit_git_refuse "whether the diagram half is armed at %n" "$1" "failed" ls-tree -r -z --name-only "$1" -- .claude/sdd.json docs/diagrams/ "(or a git show of a file it lists)"
  return "$__ada"
}
AUDIT_DTOK=""
audit_diagram_tokens() { # audit_diagram_tokens <base> <commit> <spec-text> -> AUDIT_DTOK, the MISSING tokens
  local base="$1" rev="$2" text="$3" line answer named touched changed f __adt=0
  AUDIT_DTOK=""
  audit_diagram_armed "$base" || return 0
  line="$(slh_diagram_field_line "$text")"
  [ -n "$line" ] || return 0
  answer="$(slh_diagram_field_answer "$line")"
  audit_changed "the files changed between %n and %n" "$base" "$rev" "$base" "$rev"
  changed=""; [[ "${#AUDIT_Z[@]}" -eq 0 ]] || changed="$(printf '%s\n' "${AUDIT_Z[@]//[$'\n\r']/?}")"
  touched="$(slh_diagram_touched "$INSTANCE" "$base" "$rev" "$changed")" || __adt=$?
  [[ "$__adt" -ne 2 ]] || audit_git_refuse "steering/structure.md's diagram blocks at %n and %n" "$base" "$rev" "failed" show "$base:steering/structure.md" "$rev:steering/structure.md"
  case "$answer" in
    updated)
      named="$(slh_diagram_field_files "$line")"
      if [ -z "$named" ]; then AUDIT_DTOK=' diagram-claim-names-nothing'; return 0; fi
      while IFS= read -r f; do
        [ -n "$f" ] || continue
        grep -qxF "$f" <<< "$changed" || { AUDIT_DTOK=" diagram-claim-unbacked($(slh_bound name "$f"))"; return 0; }
      done <<EOF
$named
EOF
      ;;
    no-impact)
      [ -z "$touched" ] || AUDIT_DTOK=" diagram-undeclared($(slh_bound names "$touched"))" ;;
  esac
  return 0
}

AUDIT_DNODE=""
audit_diagram_nodes() { # audit_diagram_nodes <base> <commit> <closing-nums> -> AUDIT_DNODE, the tokens; every report goes to stderr
  local base="$1" rev="$2" closing="$3" files f blob sp kind label skipped=0 outside=0 out="" __adn
  AUDIT_DNODE=""
  audit_diagram_armed "$base" || return 0
  audit_git_z "the diagram files at %n" "$rev" ls-tree -r -z --name-only "$rev" -- docs/diagrams/ steering/structure.md
  files=(${AUDIT_Z[@]+"${AUDIT_Z[@]}"}) # raw names, one element each (never re-split on a newline)
  for f in ${files[@]+"${files[@]}"}; do
    case "$f" in docs/diagrams/generated/*) continue ;; *.md) ;; *) continue ;; esac
    audit_git blob "%n at %n" "$f" "$rev" show "$rev:$f"
    [ -n "$blob" ] || continue
    while IFS="$(printf '\t')" read -r sp kind label; do
      [ -n "$label" ] || continue
      case "$label" in
        */*) case "$label" in *[[:space:]]*) skipped=$((skipped+1)); continue ;; esac ;;
        *) skipped=$((skipped+1)); continue ;;
      esac
      if slh_diagram_outside "$label"; then outside=$((outside+1)); continue; fi
      __adn=0; slh_diagram_path_exists "$INSTANCE" "$rev" "$label" || __adn=$?
      [[ "$__adn" -ne 2 ]] || audit_git_refuse "whether the drawn path %n exists at %n" "$label" "$rev" "failed" ls-tree -r -z --name-only "$rev" -- "$label"
      [[ "$__adn" -ne 0 ]] || continue
      if [ "$sp" != "-" ] && grep -qw "$sp" <<< "$closing"; then
        out="$out diagram-stale-node($(slh_bound name "$f:$label"))"
      else
        slh_line_next "%n draws a %t %n, a path not at this commit; an EARLIER spec drew it, so it is not counted. Next: redraw it in a close that names the file, or retire it with a note." "$f" "$kind" "$label"
        audit_said 'REPORT   %s  [SLH-DIAGRAM-STALE-NODE] %s\n' "$SHORT" "$SLH_LINE" >&2; audit_next >&2
      fi
    done <<EOF
$(printf '%s\n' "$blob" | awk "$SLH_DIAGRAM_NODE_AWK")
EOF
  done
  if [ "$skipped" -gt 0 ]; then
    slh_line_next "%t drawn name(s) at this commit (nodes, subgraph ids, subgraph titles) are not path-shaped: none verified." "$skipped"
    audit_said 'REPORT   %s  [SLH-DIAGRAM-NODE-SKIPPED] %s\n' "$SHORT" "$SLH_LINE" >&2; audit_next >&2
  fi
  if [ "$outside" -gt 0 ]; then
    slh_line_next "%t drawn name(s) at this commit name a path outside the repository, so none was verified." "$outside"
    audit_said 'REPORT   %s  [SLH-DIAGRAM-NODE-SKIPPED] %s\n' "$SHORT" "$SLH_LINE" >&2; audit_next >&2
  fi
  AUDIT_DNODE="$out"
  return 0
}







codeowners_arm() { # codeowners_arm <rev-with-the-file> <closing-commit> <declared-files, newline-separated> -> adds VIOLATIONS; 0 when nothing refused
  local rev="$1" c="$2" list="$3" cand text="" path="" bad f owners o ident lc_ident lc_o matched unresolved before
  before="$VIOLATIONS"
  for cand in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
    audit_present "$rev" "$cand" || continue
    audit_git text "the ownership file %t at %n" "$cand" "$rev" show "$rev:$cand"
    path="$cand"; break
  done
  [[ -n "$path" ]] || return 0
  bad="$(printf '%s\n' "$text" | awk -v mode=parse "$SLH_CODEOWNERS_AWK" | grep '^!unreadable' || true)" # fail-open-ok: an empty result means the file parsed; a parse that printed nothing at all yields no owners below, which is "no owner", how the design itself reads an owner-less pattern
  if [[ -n "$bad" ]]; then
    audit_violation_line "SLH-CODEOWNERS-UNREADABLE" "line %t of %t uses %t, which this reader does not evaluate; a close that declares files under an unreadable ownership file cannot be checked against it. The reader accepts the core grammar the forges share (a path pattern with /, * and **, then owners as @login, @org/team or an email; last match wins). \
Next: rewrite that line of %t in the core grammar above." \
      "$(printf '%s' "$bad" | cut -f2)" "$path" "$(slh_codeowners_what "$(printf '%s' "$bad" | cut -f3)")" "$path"
    return 1
  fi
  audit_git ident "the closing commit's author" log --no-show-signature --no-color -1 --format=%ae "$c"
  audit_fold "$ident"; lc_ident="$AUDIT_FOLD"
  while IFS= read -r f; do
    [[ -n "$f" && "$f" != !* ]] || continue
    owners="$(printf '%s\n' "$text" | SLH_CO_FILE="$f" awk -v mode=owners "$SLH_CODEOWNERS_AWK")"
    [[ -n "$owners" ]] || continue
    matched=0; unresolved=""
    for o in $owners; do
      case "$o" in
        @*) unresolved="$unresolved $o" ;;
        *)  audit_fold "$o"; lc_o="$AUDIT_FOLD"; [[ "$lc_o" == "$lc_ident" ]] && matched=1 ;;
      esac
      [[ "$matched" == "1" ]] && break
    done
    [[ "$matched" == "1" ]] && continue
    if [[ -n "$unresolved" ]]; then
      slh_line_next "%n is declared by this close and %t assigns it to %n, not resolved here against %n. Next: read the forge check, which resolves handles and teams against the forge; this is reported, not refused." "$f" "$path" "${unresolved# }" "${ident:-an unreadable author}"
      audit_said 'report    %s  [SLH-OWNS-CODEOWNERS-UNRESOLVED] %s\n' "$SHORT" "$SLH_LINE"; audit_next
      continue
    fi
    audit_violation_line "SLH-OWNS-CODEOWNERS" "%n is declared by this close and %t assigns it to %n, which does not include %n. A close may declare only files its closer owns under the repository's own ownership file, and the ownership file changes only through its own review. Next: ask one of %n to make this close." "$f" "$path" "$owners" "${ident:-an unreadable author}" "$owners"
  done <<EOF
$list
EOF
  [[ "$VIOLATIONS" -eq "$before" ]]
}

RIF_ASKED=""; RIF_RC=1  # the last answer: both arms ask it of the same merge in turn
rule_in_force() { # rule_in_force <commit> <major.minor> -> 0 when the sdd.json of the commit itself stamps that version or later
  local v
  [[ "$RIF_ASKED" != "$1 $2" ]] || return "$RIF_RC"
  RIF_ASKED="$1 $2"; RIF_RC=1
  audit_stamp v "$1"   # a stamp git could not read refuses by name; a stamp that is absent or does not read is the pre-rule exemption this function exists to state
  local rc=0
  slh_version_at_least "$v" "$2" || rc=$?
  [[ "$rc" -le 1 ]] || version_compare_failed "$rc" "$1" "whether a dated rule is in force"
  [[ "$rc" -ne 0 ]] || RIF_RC=0
  return "$RIF_RC"
}

VD_OWN=""; VD_PARENT=""; VD_AT=""
version_went_down() { # version_went_down <commit> <parent>... -> 0 when the commit stamp is lower than any parent stamp; the stamps and that parent kept for the message
  local c="$1" p rc
  shift
  audit_stamp VD_OWN "$c" # an own stamp that is absent or does not read under a readable parent reads as down, which refuses
  for p in "$@"; do
    audit_stamp VD_PARENT "$p" # a parent stamp that is absent or does not read is not compared, in the direction of the pre-rule exemption
    rc=0; slh_version_down "$VD_OWN" "$VD_PARENT" || rc=$?
    [[ "$rc" -le 1 ]] || version_compare_failed "$rc" "$c" "whether its plugin.version went down"
    if [[ "$rc" -eq 0 ]]; then VD_AT="$p"; return 0; fi
  done
  return 1
}
version_compare_failed() { # version_compare_failed <rc> <commit> <what>: refuses by name, exit 2
  slh_line_next "the version comparison exited %t while reading %t at %t, so this audit audited nothing: a comparison that could not answer is not an answer, and no verdict is reported for a walk that did not finish. Next: run awk --version here to see the failure." "$1" "$3" "$(git -C "$INSTANCE" rev-parse --short "$2" 2>/dev/null || printf '%s' "$2")"
  printf 'trunk-audit.sh [SLH-VERSION-COMPARE-FAILED]: %s\nNext: %s\n' "$SLH_LINE" "$SLH_NEXT" >&2
  exit 2
}

close_review_text_at() { # close_review_text_at <var> <rev> <path>
  local __crt
  audit_file __crt "$2" "$3"
  printf -v "$1" '%s' "$(awk "$SLH_TEMPLATE_FENCE_AWK" <<< "$__crt")"
}
audit_close_review() { # audit_close_review <commit> <spec-text, template-stripped> <spec-num> <first-parent> -> adds VIOLATIONS; 0 when nothing refused
  local c="$1" out vword
  rule_in_force "$c" 2.11 || return 0
  out="$(printf '%s\n' "$2" | awk "$SLH_CLOSE_REVIEW_AWK")"
  vword="${out%% *}"
  case "$vword" in
    pass|accepted) return 0 ;;
    skip)
      touches_role "$4" "$c" || return 0
      audit_violation_line "SLH-CLOSE-REVIEW-SKIP-REFUSED" "spec %t reads SKIP-DOCS-ONLY in its close review, but its close brings a file under a declared role path. The skip is decided by the role paths, never by the reviewer: it covers a close that touches no role path. Next: run the full close review through /setlist-sdd:checkpoint and record its verdict." "$3" ;;
    fail)
      audit_violation_line "SLH-CLOSE-REVIEW-FAIL" "spec %t reached %t with a close review whose last round reads FAIL. After round 2 the decision is a person's, written as verdict: ACCEPTED-BY-HUMAN with the ids it accepts. Next: fix what the review found and run it again through /setlist-sdd:checkpoint (two rounds at most)." "$3" "$TRUNK" ;;
    *)
      audit_violation_line "SLH-NO-CLOSE-REVIEW" "spec %t reached %t without a usable close-review block in its Closing report (the reader said: %t). Next: run /setlist-sdd:checkpoint, which writes the close-review block, then close again." "$3" "$TRUNK" "${out:-nothing}" ;;
  esac
  return 1
}

OV_DONE=$'\n'  # the window commits already read, one per line
OV_DECL=""      # "<commit><TAB><spec><TAB><file>": each file a spec declares, keyed by the commit that closed it
ov_window_commits() { # ov_window_commits: from AUDIT_Z (the window -z log), each commit that changed the record or the page, once
  local r c="" next=0 first=0 seen=$'\n'
  for r in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do
    if [[ -z "$r" ]]; then next=1; continue; fi
    if [[ "$next" -eq 1 ]]; then c="$r"; next=0; first=1; continue; fi
    if [[ "$first" -eq 1 ]]; then r="${r#$'\n'}"; first=0; fi
    [[ "$r" == ".claude/status.json" || "$r" == "specs/STATUS.md" ]] || continue
    case "$seen" in *$'\n'"$c"$'\n'*) continue ;; esac
    seen="$seen$c"$'\n'; printf '%s\n' "$c"
  done
}
audit_owns_overlap() { # audit_owns_overlap <merge> <p1> <base> <spec-num> <declared, newline-separated> -> adds VIOLATIONS; 0 when nothing refused
  local c="$1" p1="$2" base="$3" num="$4" list="$5" before="$VIOLATIONS" e e1 closed0 closed1 pg0 pg1 n sf f hit reported=$'\n' ov_r0 ov_r1 ov_t ov_window ov_d ov_s
  [[ -n "$list" ]] || return 0
  rule_in_force "$c" 2.11 || return 0
  audit_git ov_t "the kind of object %n is" "$base" cat-file -t "$base"
  [[ "$ov_t" == "commit" ]] || return 0 # unrelated histories: the branch never left this trunk, so there is no window
  audit_git_z "the trunk's first-parent commits after %n up to %n" "$base" "$p1" -c log.diffMerges=first-parent log --ignore-submodules=none --no-show-signature --no-color --first-parent -m --name-only -z --no-renames --format='%x00%H' "$p1" "^$base"
  ov_window="$(ov_window_commits)"
  while IFS= read -r e; do
    [[ -n "$e" ]] || continue
    case "$OV_DONE" in *$'\n'"$e"$'\n'*) ;; *)
      OV_DONE="$OV_DONE$e"$'\n'
      audit_git ov_t "the parents of %n" "$e" rev-list --parents -n1 "$e"
      e1="$(awk '{ print $2 }' <<< "$ov_t")"
      [[ -n "$e1" ]] || continue # a root has nothing before it to have closed since
      if record_present_at "$e"; then
        audit_record ov_r1 "$e"; audit_record ov_r0 "$e1"
        closed1="$(jq -r "$SLH_RECORD_CLOSED_JQ" <<< "$ov_r1" 2>/dev/null || true)" # fail-open-ok: a record that does not parse at E closes nothing here; the merge arm refuses a malformed record on its own
        closed0="$(jq -r "$SLH_RECORD_CLOSED_JQ" <<< "$ov_r0" 2>/dev/null || true)" # fail-open-ok: as above; an absent record before E reads as nothing closed, so the whole closed set of E is new
      else
        closed1=""; closed0=""; pg1=""; pg0=""
        audit_file pg1 "$e" specs/STATUS.md; pg1="$(awk "$SLH_LIVE_TEXT_AWK" <<< "$pg1")" || tool_died awk "echo x | awk 1 (a working awk prints x)" # an absent page at E closes nothing here
        audit_file pg0 "$e1" specs/STATUS.md; pg0="$(awk "$SLH_LIVE_TEXT_AWK" <<< "$pg0")" || tool_died awk "echo x | awk 1 (a working awk prints x)" # an absent page before E reads as nothing closed
        audit_git ov_d "the page's change at %n" "$e" diff --no-color --no-ext-diff --no-textconv --text "$e1" "$e" -- specs/STATUS.md
        while IFS= read -r n; do
          [[ -n "$n" ]] || continue
          row_is_closed "$pg1" "$n" || continue
          row_is_closed "$pg0" "$n" && continue
          closed1="$closed1$n"$'\n'
        done < <(sed -n 's/^+[[:space:]]*|[[:space:]]*\([0-9][0-9]*[a-z]*\)[[:space:]]*|.*/\1/p' <<< "$ov_d")
      fi
      while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        grep -qxF -- "$n" <<< "$closed0" && continue
        audit_git_z "the spec files at %n" "$e" ls-tree -z --name-only "$e" specs/
        audit_spec_hits "$n"; sf="$SPEC_HIT1" # raw names; a closed spec whose file is gone declares nothing to compare
        [[ -n "$sf" ]] || continue
        audit_file ov_s "$e" "$sf"
        while IFS= read -r f; do
          [[ -n "$f" ]] && OV_DECL="$OV_DECL$e"$'\t'"$n"$'\t'"$f"$'\n'
        done < <(awk "$SLH_OWNS_AWK" <<< "$ov_s" | grep -v '^!' || true) # fail-open-ok: no declarations is the blockless close, never compared
      done <<< "$closed1"
    ;; esac
    while IFS=$'\t' read -r _ n f; do
      [[ -n "$n" && "$n" != "$num" ]] || continue
      case "$reported" in *$'\n'"$e $n"$'\n'*) continue ;; esac
      grep -qxF -- "$f" <<< "$list" || continue
      hit="$f"; reported="$reported$e $n"$'\n'
      audit_violation_line "SLH-OWNS-OVERLAP" "spec %t declares %n, which spec %t also declares and closed at %t after this branch left %n; the branch never carried that change. Next: merge %n into the spec branch, run the close again, and merge again." "$num" "$hit" "$n" "$(git -C "$INSTANCE" rev-parse --short "$e")" "$TRUNK" "$TRUNK"
    done < <(grep -F -- "$e"$'\t' <<< "$OV_DECL" || true) # fail-open-ok: no line is E declaring nothing
  done <<< "$ov_window"
  [[ "$VIOLATIONS" -eq "$before" ]]
}

MT_STATE=""     # "", ok (git 2.38 to 2.42), attr (git 2.43 and later), old, nowhere
MT_OBJDIR=""
MT_GITDIR=""
MT_REALOBJ=""
audit_merge_tree() { # audit_merge_tree <merge> <p1> <p2> <short>: prints report lines only
  local c="$1" p1="$2" p2="$3" short="$4" gv maj=0 min=0 tree f conflicted=$'\n' shown="" n=0
  if [[ -z "$MT_STATE" ]]; then
    gv="$(git version 2>/dev/null || true)" # fail-open-ok: an unreadable version is read as below 2.38 and the arm is skipped by name, never run blind
    if [[ "$gv" =~ ([0-9]+)\.([0-9]+) ]]; then maj="${BASH_REMATCH[1]}"; min="${BASH_REMATCH[2]}"; fi
    if [[ "$maj" -gt 2 ]] || [[ "$maj" -eq 2 && "$min" -ge 43 ]]; then
      MT_STATE=attr
    elif [[ "$maj" -eq 2 && "$min" -ge 38 ]]; then
      MT_STATE=ok
    else
      MT_STATE=old
      slh_line_next "skipped: %t is older than 2.38, which has no %t, so no merge on %n was compared. Next: install git 2.38 or later to have each merge compared with the clean merge of its parents; nothing is refused." "${gv:-an unreadable git version}" '`git merge-tree --write-tree`' "$TRUNK"
      audit_said 'report    [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$SLH_LINE"; audit_next
    fi
  fi
  [[ "$MT_STATE" == "ok" || "$MT_STATE" == "attr" ]] || { AUDIT_SAID=1; return 0; }
  if [[ -z "$MT_OBJDIR" ]]; then
    MT_REALOBJ="$(git -C "$INSTANCE" rev-parse --path-format=absolute --git-path objects 2>/dev/null || true)" # fail-open-ok: an empty answer is caught on the next line and reported
    MT_OBJDIR="$(mktemp -d 2>/dev/null || true)" # fail-open-ok: as above
    [[ "$MT_STATE" != "attr" ]] || MT_GITDIR="$(mktemp -d 2>/dev/null || true)" # fail-open-ok: as above
    trap 'rm -rf "${CFG_TMPD:-}" "${MT_OBJDIR:-}" "${MT_GITDIR:-}"' EXIT
    if [[ "$MT_STATE" == "attr" && -n "$MT_GITDIR" ]] && ! git init -q --bare --template= "$MT_GITDIR" >/dev/null 2>&1; then
      MT_GITDIR=""
    fi
    if [[ -z "$MT_REALOBJ" || -z "$MT_OBJDIR" || ( "$MT_STATE" == "attr" && -z "$MT_GITDIR" ) ]]; then
      MT_STATE=nowhere
      slh_line_next "skipped: no private object directory for the clean merges, so no merge on %n was compared. Next: check that TMPDIR names a writable directory, then run the audit again; nothing is refused." "$TRUNK"
      audit_said 'report    [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$SLH_LINE"; audit_next
      return 0
    fi
  fi
  if [[ "$MT_STATE" == "attr" ]]; then
    GIT_DIR="$MT_GITDIR" GIT_ATTR_NOSYSTEM=1 GIT_OBJECT_DIRECTORY="$MT_OBJDIR" GIT_ALTERNATE_OBJECT_DIRECTORIES="$MT_REALOBJ${GIT_ALTERNATE_OBJECT_DIRECTORIES:+:$GIT_ALTERNATE_OBJECT_DIRECTORIES}" \
      slh_git_z "$INSTANCE" --attr-source="$p1" -c core.attributesFile=/dev/null merge-tree --write-tree -z --name-only --no-messages "$p1" "$p2" || true # fail-open-ok: as below
  else
    GIT_OBJECT_DIRECTORY="$MT_OBJDIR" GIT_ALTERNATE_OBJECT_DIRECTORIES="$MT_REALOBJ${GIT_ALTERNATE_OBJECT_DIRECTORIES:+:$GIT_ALTERNATE_OBJECT_DIRECTORIES}" \
      slh_git_z "$INSTANCE" merge-tree --write-tree -z --name-only --no-messages "$p1" "$p2" || true # fail-open-ok: merge-tree exits 1 on a conflict, an answer here; a computation that failed gives no tree id, reported below
  fi
  tree="${SLH_Z[0]-}"
  if [[ ! "$tree" =~ ^[0-9a-f]{40,64}$ ]]; then
    slh_line_next "git could not compute the clean merge of this merge's parents, so its tree was not compared. Next: run git fsck here to name a damaged object; this is reported, not refused."
    audit_said 'report    %s  [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$short" "$SLH_LINE"; audit_next
    return 0
  fi
  for f in "${SLH_Z[@]:1}"; do conflicted="$conflicted$f"$'\n'; done # one name each, never re-split
  if ! GIT_OBJECT_DIRECTORY="$MT_OBJDIR" GIT_ALTERNATE_OBJECT_DIRECTORIES="$MT_REALOBJ${GIT_ALTERNATE_OBJECT_DIRECTORIES:+:$GIT_ALTERNATE_OBJECT_DIRECTORIES}" \
    slh_changed "$INSTANCE" "$tree" "$c"; then
    slh_line_next "git could not list the files this merge changed against the clean merge, so its tree was not compared. Next: run git fsck here to name a damaged object; this is reported, not refused."
    audit_said 'report    %s  [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$short" "$SLH_LINE"; audit_next
    return 0
  fi
  for f in ${SLH_Z[@]+"${SLH_Z[@]}"}; do
    [[ -n "$f" ]] || continue
    case "$conflicted" in *$'\n'"$f"$'\n'*) continue ;; esac
    n=$((n + 1))
    [[ "$n" -le 20 ]] && shown="$shown${shown:+, }$(slh_bound name "$f")"
  done
  [[ "$n" -gt 20 ]] && shown="$shown and $((n - 20)) more"
  [[ "$n" -eq 0 ]] && return 0
  slh_line_next "this merge changes %t file(s) that had no conflict, against the clean merge of its parents: %t. Next: review each at the forge, since a conflict resolution changes only conflicted files; this is reported, not refused." "$n" "$shown"
  audit_said 'report    %s  [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$short" "$SLH_LINE"; audit_next
}

record_present_at() { audit_present "$1" .claude/status.json; }
audit_record() { # audit_record <var> <rev>: the record text, empty when absent; a failed read refuses
  audit_file "$1" "$2" .claude/status.json
}

merge_completion_may_read_commit() { # merge_completion_may_read_commit -> 0 for a two-parent merge
  [[ "$NPAR" -eq 2 ]]
}
record_verdict() { printf '%s' "$1" | jq -r "$SLH_RECORD_CHECK_JQ" 2>/dev/null || printf 'malformed'; }

audit_git AUDIT_LIST "the commits on %n after the baseline" "$TRUNK" rev-list --first-parent "$SINCE..$AUDIT_REV"
if [[ "$AUDIT_LIST" != *[![:space:]]* ]] && ! audit_is_ancestor "$AUDIT_REV" "$SINCE"; then
  audit_git_refuse "the commits on %n after the baseline" "$TRUNK" "answered no commits, though the tip is not an ancestor of the baseline," rev-list --first-parent "$SINCE..$AUDIT_REV"
fi
AUDIT_REC_FILE=""; AUDIT_REC_DIGEST=""; AUDIT_REC_W=0; AUDIT_REPLAYED=0; AUDIT_WALK="$AUDIT_LIST"
if [[ "$AUDIT_RECORD" -eq 1 && "$AUDIT_LIST" == *[![:space:]]* ]]; then
  _rk_gv="$(git version 2>/dev/null || true)" # fail-open-ok: an unreadable version leaves the record unused, a full walk
  _rk_maj=0; _rk_min=0
  if [[ "$_rk_gv" =~ ([0-9]+)\.([0-9]+) ]]; then _rk_maj="${BASH_REMATCH[1]}"; _rk_min="${BASH_REMATCH[2]}"; fi
  _rk_dir=""
  if [[ "$_rk_maj" -gt 2 ]] || [[ "$_rk_maj" -eq 2 && "$_rk_min" -ge 38 ]]; then
    _rk_dir="$(git -C "$INSTANCE" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)" # fail-open-ok: no directory leaves the record unused, a full walk
  fi
  if [[ -n "$_rk_dir" && -d "$_rk_dir" ]]; then
    _rk_ok=1; _rk_tools=(); _rk_n=0
    for _rk_t in awk sed grep tr cut wc head tail sort jq git; do
      _rk_p="$(type -P "$_rk_t" 2>/dev/null || true)" # fail-open-ok: a tool not found leaves the record unused
      [[ "$_rk_p" == /* ]] || _rk_ok=0
      _rk_tools+=("$_rk_p"); _rk_n=$((_rk_n + 1))
    done
    _rk_bytes="$(git -C "$INSTANCE" hash-object --no-filters -- "$SLH_AUDIT_HERE/${BASH_SOURCE[0]##*/}" "$SLH_AUDIT_LIB" 2>/dev/null || true)" # fail-open-ok: checked on the next line
    [[ "$_rk_bytes" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$'\n'[0-9a-f]{40}([0-9a-f]{24})?$ ]] || _rk_ok=0
    _rk_sums=""; [[ "$_rk_ok" -eq 0 ]] || _rk_sums="$(cksum "${_rk_tools[@]}" 2>/dev/null || true)" # fail-open-ok: counted on the next line
    [[ "$(printf '%s\n' "$_rk_sums" | awk 'NF >= 3 { n++ } END { print n + 0 }')" -eq "$_rk_n" ]] || _rk_ok=0
    _rk_cfg=""; _rk_cs=0
    [[ "$_rk_ok" -eq 0 ]] || { _rk_cfg="$(git -C "$INSTANCE" config --get-regexp '^(diff|merge)[.]' 2>/dev/null)" || _rk_cs=$?; }
    [[ "$_rk_cs" -le 1 ]] || _rk_ok=0
    if [[ "$_rk_ok" -eq 1 ]]; then
      _rk_text="setlist-audit-record-key 2
$_rk_bytes
$_rk_sums
bash $BASH_VERSION
$_rk_gv
trunk $TRUNK
rule-baseline $RULE_BASELINE
roles
$ROLE_FOLDS
config
$_rk_cfg"
      AUDIT_REC_DIGEST="$(printf '%s\n' "$_rk_text" | git -C "$INSTANCE" hash-object --stdin 2>/dev/null || true)" # fail-open-ok: no key leaves the record unused, a full walk
    fi
  fi
  if [[ "$AUDIT_REC_DIGEST" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]]; then
    AUDIT_REC_FILE="$_rk_dir/setlist/audit-record"
    _rk_in="$AUDIT_REC_FILE"; [[ -f "$_rk_in" && -r "$_rk_in" ]] || _rk_in=/dev/null
    AUDIT_WALK="$(SLH_REC_DIGEST="$AUDIT_REC_DIGEST" awk '
      FILENAME == ARGV[1] { if (NF == 3 && ($1 "") == (ENVIRON["SLH_REC_DIGEST"] "") && $3 == "c" && $2 ~ /^[0-9a-f]+$/) rec[$2] = 1; else other++; next }
      FNR == 1 { idn = length($0) }
      length($0) == idn && ($0 in rec) { r++; next }
      { print }
      END { print "#" r + 0 " " other + 0 }' "$_rk_in" <(printf '%s\n' "$AUDIT_LIST") 2>/dev/null)" || AUDIT_WALK="$AUDIT_LIST
#0 0"
    _rk_tail="${AUDIT_WALK##*#}"; AUDIT_WALK="${AUDIT_WALK%#*}"
    AUDIT_REPLAYED="${_rk_tail%% *}"; _rk_other="${_rk_tail##* }"
    [[ "$AUDIT_REPLAYED" =~ ^[0-9]+$ && "$_rk_other" =~ ^[0-9]+$ ]] || { AUDIT_REPLAYED=0; _rk_other=0; AUDIT_WALK="$AUDIT_LIST"; }
    if [[ -d "$_rk_dir/setlist" ]] || mkdir "$_rk_dir/setlist" 2>/dev/null; then
      if [[ "$_rk_other" -gt 0 && "$_rk_in" != /dev/null ]]; then
        { SLH_REC_DIGEST="$AUDIT_REC_DIGEST" awk 'NF == 3 && ($1 "") == (ENVIRON["SLH_REC_DIGEST"] "") && $3 == "c" && $2 ~ /^[0-9a-f]+$/' "$AUDIT_REC_FILE" > "$AUDIT_REC_FILE.$$" \
            && mv -f "$AUDIT_REC_FILE.$$" "$AUDIT_REC_FILE"; } 2>/dev/null || rm -f "$AUDIT_REC_FILE.$$" 2>/dev/null
      fi
      { : >> "$AUDIT_REC_FILE"; } 2>/dev/null && AUDIT_REC_W=1
    fi
  fi
fi
if [[ "$AUDIT_RECORD" -eq 1 ]]; then
  slh_line "  since: %t (%t)%t" "$AUDIT_SINCE_SHORT" "$AUDIT_SINCE_SUBJ" "$BASELINE_NOTE"
  printf '%s\n' "$SLH_LINE"
  [[ "$AUDIT_REPLAYED" -eq 0 ]] || { slh_line "  (%t replayed from this clone's record)" "$AUDIT_REPLAYED"; printf '%s\n' "$SLH_LINE"; }
  printf '\n'
  [[ -z "$AUDIT_F4_LINE" ]] || printf 'report    [SLH-BASELINE-UNWALKED] %s\n\n' "$AUDIT_F4_LINE"
fi
lin_record_read() { # lin_record_read: reads the record pair of this commit and its first parent
  if [[ -n "$P1" ]] && record_present_at "$C"; then
    LIN_STRUCTURED=1
    audit_record LIN_REC_C "$C"
    if [[ "$(record_verdict "$LIN_REC_C")" != "ok" ]]; then
      audit_violation "SLH-RECORD-MALFORMED" ".claude/status.json at this commit is not a well-formed status record, so no close or chore fact can be read from it. Nothing falls back to the page readers. Only /setlist-sdd:checkpoint writes this file. Next: fix .claude/status.json to the shape in Part 3 of the edition, then make this commit again."
    elif record_present_at "$P1"; then
      audit_record LIN_REC_P1 "$P1"
      if [[ "$(record_verdict "$LIN_REC_P1")" != "ok" ]]; then
        audit_violation "SLH-RECORD-MALFORMED" ".claude/status.json at the parent is not a well-formed status record, so which specs this commit NEWLY closes cannot be computed against it. Next: fix .claude/status.json at the parent to the shape in Part 3 of the edition, then make this commit again."
      else
        LIN_C_CLOSED="$(printf '%s' "$LIN_REC_C" | jq -r "$SLH_RECORD_CLOSED_JQ" 2>/dev/null || printf '\n!jq-failed')"
        LIN_P1_CLOSED="$(printf '%s' "$LIN_REC_P1" | jq -r "$SLH_RECORD_CLOSED_JQ" 2>/dev/null || printf '\n!jq-failed')"
        if grep -q '^!jq-failed$' <<< "$LIN_C_CLOSED$LIN_P1_CLOSED"; then
          audit_violation_line "SLH-RECORD-MALFORMED" "jq failed while reading the status record, so the closing set cannot be established; a reader that could not run has not read. Next: run jq --version here to see the failure."
        else
          for LIN_NUM in $LIN_C_CLOSED; do
            audit_in_lines "$LIN_NUM" "$LIN_P1_CLOSED" && continue
            LIN_NEWLY="$LIN_NEWLY $LIN_NUM"
          done
          LIN_C_DONE="$(printf '%s' "$LIN_REC_C" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)"   # fail-open-ok: an empty done set flips no chore and grants nothing
          LIN_P1_DONE="$(printf '%s' "$LIN_REC_P1" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: as above, empty grants nothing
          for LIN_CN in $LIN_C_DONE; do
            audit_in_lines "$LIN_CN" "$LIN_P1_DONE" && continue
            LIN_CHORE_NEW="$LIN_CHORE_NEW $LIN_CN"
          done
        fi
      fi
    fi
  fi
}
lin_record_close_one() { # lin_record_close_one: judges the close of spec $LIN_NUM read from the record
  audit_git_z "the spec files at %t" "$SHORT" ls-tree -r -z --name-only "$C"
  audit_spec_hits "$LIN_NUM"; LIN_HITS="$SPEC_HITS"
  if [ "$SPEC_HITS_N" -gt 1 ]; then
    audit_violation_line "SLH-SPEC-DUPLICATE" "spec %t has several files matching specs/%t-*.md, so its close cannot be verified: %N. Next: keep one specs/%t-*.md file and rename the others." "$LIN_NUM" "$LIN_NUM" "$SPEC_HITS_SHOWN" "$LIN_NUM"
    return 0
  fi
  LIN_FILE="$LIN_HITS"
  if [[ -z "$LIN_FILE" ]]; then
    audit_violation_line "SLH-CLOSES-NO-SPEC-FILE" "spec %t marked CLOSED with no specs/%t-*.md to verify. Next: add specs/%t-<name>.md with its Closing report, then close again." "$LIN_NUM" "$LIN_NUM" "$LIN_NUM"
    return 0
  fi
  LIN_FACTS="$(printf '%s' "$LIN_REC_C" | jq -r --arg num "$LIN_NUM" "$SLH_RECORD_FACTS_JQ" 2>/dev/null || printf 'jq-failed')"
  if [[ "$LIN_FACTS" != "ok" ]]; then
    audit_violation "SLH-RECORD-NO-CLOSE" "spec %t is newly closed in .claude/status.json without its close facts (status closed, qa_pass_1 ok, diagram updated or no-impact; the reader said: %t). Next: run the close through /setlist-sdd:checkpoint, which writes these facts." "$LIN_NUM" "${LIN_FACTS:-nothing at all}"
    return 0
  fi
  audit_file LIN_SPEC_RAW "$C" "$LIN_FILE"
  LIN_DIAG_TEXT="$(awk "$SLH_TEMPLATE_FENCE_AWK" <<< "$LIN_SPEC_RAW")"
  audit_diagram_tokens "$P1" "$C" "$LIN_DIAG_TEXT"; audit_diagram_nodes "$P1" "$C" "$LIN_NUM"
  LIN_DMISS="$AUDIT_DTOK$AUDIT_DNODE"
  if [[ -n "$LIN_DMISS" ]]; then
    audit_violation "SLH-CLOSE-INCOMPLETE" "spec %t was marked CLOSED without:%t. Next: complete what is listed through /setlist-sdd:checkpoint, then close again." "$LIN_NUM" "$LIN_DMISS"
    return 0
  fi
  if ! audit_close_review "$C" "$LIN_DIAG_TEXT" "$LIN_NUM" "$P1"; then
    audit_subject
    return 0
  fi
  LIN_OWNS_OUT="$(awk "$SLH_OWNS_AWK" <<< "$LIN_SPEC_RAW")"
  if grep -q '^!lite-oversized$' <<< "$LIN_OWNS_OUT"; then
    audit_violation "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist-sdd:checkpoint also clears it. Next: drop the Tier: lite line through /setlist-sdd:checkpoint, so the spec is judged as a full spec." "$LIN_NUM"
    LIN_OWNS_OUT="$(printf '%s\n' "$LIN_OWNS_OUT" | grep -v '^!lite-oversized$')"
  fi
  if grep -q '^!' <<< "$LIN_OWNS_OUT"; then
    audit_violation "SLH-OWNS-MALFORMED" "spec %t declares ownership outside the grammar (a glob, a directory, a quoted or empty path, or an Owns: line below the Closing report heading). One verbatim repo-relative file per \"Owns: \" line, at column 0, inside the hashed range. \
The range ends at the first line reading \"## Closing report\" outside a fenced block, the cut attestation signs: a quoted heading outside a fence ABOVE your declaration ends the range early, and the fix is one edit (fence the quote, move the declaration above it, or drop the quoted heading line). \
A declared set that cannot be enumerated is an exemption wearing a declaration, so this close exempts nothing until it is fixed. Next: fix the Owns: lines of spec %t through /setlist-sdd:checkpoint." "$LIN_NUM" "$LIN_NUM"
    LIN_OWNS_SHAPE_BAD=1
  elif [[ -z "$LIN_OWNS_OUT" ]]; then
    LIN_BLOCKLESS=1
    LIN_CLOSED_OK=1
  else
    LIN_DECLARING=1
    LIN_OWNS_LIST="$LIN_OWNS_LIST
$LIN_OWNS_OUT"
  fi
}
lin_page_close_one() { # lin_page_close_one: judges the close of spec $LIN_NUM read from the page
  audit_git_z "the spec files at %t" "$SHORT" ls-tree -r -z --name-only "$C"
  audit_spec_hits "$LIN_NUM"; LIN_HITS="$SPEC_HITS"
  if [ "$SPEC_HITS_N" -gt 1 ]; then
    audit_violation_line "SLH-SPEC-DUPLICATE" "spec %t has several files matching specs/%t-*.md, so its close cannot be verified: %N. Next: keep one specs/%t-*.md file and rename the others." "$LIN_NUM" "$LIN_NUM" "$SPEC_HITS_SHOWN" "$LIN_NUM"
    return 0
  fi
  LIN_FILE="$LIN_HITS"
  if [[ -z "$LIN_FILE" ]]; then
    audit_violation_line "SLH-CLOSES-NO-SPEC-FILE" "spec %t marked CLOSED with no specs/%t-*.md to verify. Next: add specs/%t-<name>.md with its Closing report, then close again." "$LIN_NUM" "$LIN_NUM" "$LIN_NUM"
    return 0
  fi
  audit_file LIN_TEXT "$C" "$LIN_FILE"
  LIN_TEXT="$(printf '%s\n' "$LIN_TEXT" | awk "$SLH_TEMPLATE_FENCE_AWK")"
  LIN_MISS=""
  grep -qE $'^ {0,3}#{1,6}[ \t]+Closing report' <<< "$LIN_TEXT" || LIN_MISS="$LIN_MISS no-closing-report"
  [[ "$(printf '%s\n' "$LIN_TEXT" | awk "$SLH_QA_PASS1_AWK")" == "ok" ]] || LIN_MISS="$LIN_MISS no-qa-verdict"
  LIN_DIAG="$(printf '%s\n' "$LIN_TEXT" | awk "$SLH_LIVE_TEXT_AWK" | grep -E '^[-*+>[:space:]]*Architecture diagram:' | awk 'NR == 1')" # fail-open-ok: empty is the missing field, tested next
  LIN_ANS="$(printf '%s' "$LIN_DIAG" | sed -e 's/^[-*+>[:space:]]*Architecture diagram:[[:space:]]*//')"
  LIN_ANS="$(printf '%s' "$LIN_ANS" | sed 's/<[^>]*>//g')"
  LIN_ARMED=0; audit_diagram_armed "$P1" && LIN_ARMED=1
  if [[ -z "$LIN_DIAG" ]]; then LIN_MISS="$LIN_MISS no-diagram-field"
  elif ! grep -qE '^(updated in this commit|no impact)([^A-Za-z]|$)' <<< "$(printf '%s' "$LIN_ANS" | sed 's/^[[:space:]]*//')" \
       && ! { [[ "$LIN_ARMED" == "1" ]] && grep -qE '^updated[[:space:]]*\(' <<< "$(printf '%s' "$LIN_ANS" | sed 's/^[[:space:]]*//')"; }; then LIN_MISS="$LIN_MISS diagram-unanswered"; fi
  audit_diagram_tokens "$P1" "$C" "$LIN_TEXT"; LIN_MISS="$LIN_MISS$AUDIT_DTOK"
  audit_diagram_nodes "$P1" "$C" "$LIN_NUM"; LIN_MISS="$LIN_MISS$AUDIT_DNODE"
  LIN_CR_OK=1
  if ! audit_close_review "$C" "$LIN_TEXT" "$LIN_NUM" "$P1"; then
    audit_subject
    LIN_CR_OK=0
  fi
  if [[ -n "$LIN_MISS" ]]; then
    audit_violation "SLH-CLOSE-INCOMPLETE" "spec %t was marked CLOSED without:%t. Next: complete what is listed through /setlist-sdd:checkpoint, then close again." "$LIN_NUM" "$LIN_MISS"
  elif [[ "$LIN_CR_OK" == "1" ]]; then
    LIN_CLOSED_OK=1
  fi
}
lin_parentless() { # lin_parentless: judges a commit with no parent at all, on its own tree
  if in_established_history "$C"; then
    CLEAN=$((CLEAN + 1))
  elif touches_role_tree "$C"; then
    audit_violation "SLH-PARENTLESS-COMMIT" "parentless commit carrying feature code offered as %t. Next: move this work onto a spec branch from the trunk and close it through /setlist-sdd:checkpoint." "$TRUNK"
    printf '          It has no parent to diff against, so it was judged on its own tree.\n'
    printf '          It shares no history with the commit that stamped this instance, so\n'
    printf '          it cannot have closed a spec and is not this trunk being advanced.\n'
  else
    CLEAN=$((CLEAN + 1))
  fi
}
# spec 0005 declared set, so the byte-identical commit that used to
lin_per_file() { # lin_per_file: judges a declaring close file by file against its declared set and CODEOWNERS
  LIN_OWNS_VIOL=0
  audit_changed "the files %t brings" "$SHORT" "$P1" "$C" --diff-filter=d
  LIN_RFS=( ${AUDIT_Z[@]+"${AUDIT_Z[@]}"} )
  for LIN_RF in ${LIN_RFS[@]+"${LIN_RFS[@]}"}; do
    [[ -n "$LIN_RF" ]] || continue
    case "$LIN_RF" in
      *["$SLH_CTRL_CHARS"]*)
        audit_violation "SLH-PATH-CONTROL-CHAR" "%n carries a control character in its name (a newline, a tab, a carriage return or another byte below 0x20, or 0x7F), so it cannot be compared with a declared path line by line, and no declaration covers it. Next: rename the file without that character (git mv), then make this commit again." "$LIN_RF"
        LIN_OWNS_VIOL=1
        continue
        ;;
    esac
    touches_role_file "$LIN_RF" || continue
    if ! grep -qxF -- "$LIN_RF" <<< "$LIN_OWNS_LIST"; then
      audit_violation "SLH-OWNS-UNDECLARED" "%n is a role-path file this close does not declare. A declaring close is audited file by file against its declared set, so a whole commit can no longer be exempted by one row flip. \
The other way out is the --no-ff merge route, whose arm asks the provenance question instead. Next: declare %n on the spec's Owns: line through /setlist-sdd:checkpoint (under attestation custody the spec is re-approved first), then close again." "$LIN_RF" "$LIN_RF"
      LIN_OWNS_VIOL=1
    fi
  done
  if [[ "$LIN_OWNS_VIOL" == "0" ]] && ! codeowners_arm "$C" "$C" "$LIN_OWNS_LIST"; then
    audit_subject
    LIN_OWNS_VIOL=1
  fi
  if [[ "$LIN_OWNS_VIOL" == "0" && "$VIOLATIONS" -eq "$LIN_V0" ]]; then
    CLEAN=$((CLEAN + 1))
  fi
}
lin_verdict() { # lin_verdict: a commit no close or declaration decided: clean, compliant or a direct commit
  if [[ "$LIN_CLOSED_OK" -eq 1 ]]; then
    [[ "$VIOLATIONS" -gt "$LIN_V0" ]] || CLEAN=$((CLEAN + 1))
  elif touches_role "$P1" "$C"; then
    audit_violation "SLH-DIRECT-COMMIT" "feature code committed directly to %t. Next: move this work onto a spec branch and close it through /setlist-sdd:checkpoint." "$TRUNK"
  else
    CLEAN=$((CLEAN + 1))
  fi
}
walk_linear() { # walk_linear: judges a commit with one parent or none; every exit is the commit decided
  local LIN_ANS LIN_ARMED LIN_BLOCKLESS LIN_CF LIN_CHORE_FLIP LIN_CHORE_NEW LIN_CLOSED_OK LIN_CN LIN_CR_OK LIN_C_CLOSED LIN_C_DONE LIN_DECLARING LIN_DIAG LIN_DIAG_TEXT LIN_DMISS LIN_FACTS LIN_FILE LIN_HITS LIN_MISS LIN_NEW LIN_NEWLY LIN_NUM LIN_OLD LIN_OWNS_LIST LIN_OWNS_OUT LIN_OWNS_SHAPE_BAD \
    LIN_OWNS_VIOL LIN_P1_CLOSED LIN_P1_DONE LIN_REC_C LIN_REC_P1 LIN_RF LIN_RFS LIN_SPEC_RAW LIN_STRUCTURED LIN_TEXT LIN_V0
  LIN_CLOSED_OK=0
  LIN_V0="$VIOLATIONS"   # a commit is counted in ONE bucket
  LIN_STRUCTURED=0
  LIN_NEWLY=""
  LIN_CHORE_NEW=""
  LIN_DECLARING=0
  LIN_BLOCKLESS=0
  LIN_CHORE_FLIP=0
  LIN_OWNS_SHAPE_BAD=0
  LIN_OWNS_LIST=""
  lin_record_read
  if [[ "$LIN_STRUCTURED" == "1" ]]; then
    for LIN_NUM in $LIN_NEWLY; do
      lin_record_close_one
    done
    for LIN_CN in $LIN_CHORE_NEW; do
      LIN_CHORE_FLIP=1
      LIN_CF="$(printf '%s' "$LIN_REC_C" | jq -r --arg id "$LIN_CN" "$SLH_RECORD_CHORE_FILES_JQ" 2>/dev/null || true)" # fail-open-ok: no files declared covers nothing, it cannot widen
      [[ -n "$LIN_CF" ]] && LIN_OWNS_LIST="$LIN_OWNS_LIST
$LIN_CF"
    done
  elif [[ -n "$P1" ]]; then
    # extraction, in lockstep with the library guard_close.
    # and the frozen readers decide, byte-identical to what shipped before.
    audit_page LIN_NEW "$C"
    audit_page LIN_OLD "$P1"
    for LIN_NUM in $(awk -F'|' "$AUDIT_PAGE_FLIPS_AWK" <(printf '%s\n' "$LIN_OLD" | sed 's/\\|/ /g') <(printf '%s\n' "$LIN_NEW" | sed 's/\\|/ /g')); do  # sed: GFM escaped pipe
      lin_page_close_one
    done
  fi
  if [[ -z "$P1" ]]; then
    lin_parentless
    return 0
  fi
  if [[ "$LIN_STRUCTURED" == "1" && "$LIN_BLOCKLESS" == "0" && "$LIN_OWNS_SHAPE_BAD" == "0" && ( "$LIN_DECLARING" == "1" || "$LIN_CHORE_FLIP" == "1" ) ]]; then
    lin_per_file
    return 0
  fi
  lin_verdict
}

mrg_record_from_commit() { # mrg_record_from_commit: the starting reads, and the record the merge commit itself carries
  # one takes the page path below, byte-identical to what shipped before.
  MRG_STRUCTURED=0
  MRG_REC_P2=""
  MRG_REC_P1=""
  STATUS_TEXT_C=""
  if merge_completion_may_read_commit; then
    audit_page STATUS_TEXT_C "$C" # an absent STATUS.md yields empty, which fails every test below and cannot excuse a merge
  fi
  MRG_REC_FROM_C=0
  if ! record_present_at "$P2" && merge_completion_may_read_commit && record_present_at "$C"; then
    audit_record MRG_REC_C0 "$C"
    if [[ "$(record_verdict "$MRG_REC_C0")" == "ok" ]]; then
      MRG_REC_P10=""
      record_present_at "$P1" && audit_record MRG_REC_P10 "$P1"
      if [[ -n "$SPECS_TOUCHED" ]]; then
        MRG_NEW_C="$(printf '%s' "$MRG_REC_C0" | jq -r "$SLH_RECORD_CLOSED_JQ" 2>/dev/null || true)" # fail-open-ok: an empty closed set completes nothing and leaves the page path in charge
        MRG_OLD_P1="$(printf '%s' "$MRG_REC_P10" | jq -r "$SLH_RECORD_CLOSED_JQ" 2>/dev/null || true)" # fail-open-ok: an unreadable trunk-side record reads as nothing closed before, the permissive direction the record path already takes
        for MRG_SF in ${SPECS_TOUCHED_Z[@]+"${SPECS_TOUCHED_Z[@]}"}; do
          MRG_SN="$(printf '%s' "$MRG_SF" | sed -e 's#^specs/##' -e 's#-.*##')"
          if grep -qxF -- "$MRG_SN" <<< "$MRG_NEW_C" && ! grep -qxF -- "$MRG_SN" <<< "$MRG_OLD_P1"; then
            MRG_REC_FROM_C=1; break
          fi
        done
      else
        MRG_NEW_C="$(printf '%s' "$MRG_REC_C0" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: an empty done set completes nothing and leaves the page path in charge
        MRG_OLD_P1="$(printf '%s' "$MRG_REC_P10" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: as above
        while IFS= read -r MRG_SN; do
          [[ -n "$MRG_SN" ]] || continue
          if ! grep -qxF -- "$MRG_SN" <<< "$MRG_OLD_P1"; then MRG_REC_FROM_C=1; break; fi
        done <<< "$MRG_NEW_C"
      fi
    fi
  fi
}
mrg_record_reads() { # mrg_record_reads: reads the branch-side and trunk-side records and the chore they record
  MRG_STRUCTURED=1
  if [[ "$MRG_REC_FROM_C" == "1" ]]; then MRG_REC_P2="$MRG_REC_C0"; else audit_record MRG_REC_P2 "$P2"; fi
  if [[ "$(record_verdict "$MRG_REC_P2")" != "ok" ]]; then
    audit_violation "SLH-RECORD-MALFORMED" ".claude/status.json on the merged branch is not a well-formed status record, so what this merge closes or records cannot be read from it. Nothing falls back to the page readers; only /setlist-sdd:checkpoint writes this file. Next: fix .claude/status.json on the spec branch to the shape in Part 3 of the edition, then merge again."
    SEEN_BAD=1
    return 0
  fi
  if record_present_at "$P1"; then
    audit_record MRG_REC_P1 "$P1"
    if [[ "$(record_verdict "$MRG_REC_P1")" != "ok" ]]; then
      audit_violation "SLH-RECORD-MALFORMED" ".claude/status.json on the trunk side of this merge is not a well-formed status record, so what was ALREADY closed or done cannot be established. Next: fix .claude/status.json on the trunk to the shape in Part 3 of the edition, then merge again."
      SEEN_BAD=1
      return 0
    fi
  fi
  RECORDED_CHORE=""
  MRG_DONE_P2="$(printf '%s' "$MRG_REC_P2" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: an empty done set cannot excuse a merge, only fail to excuse it
  MRG_DONE_P1=""
  [[ -n "$MRG_REC_P1" ]] && MRG_DONE_P1="$(printf '%s' "$MRG_REC_P1" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: as above, the empty direction suppresses the excuse
  while IFS= read -r CN; do
    [[ -n "$CN" ]] || continue
    if ! audit_in_lines "$CN" "$MRG_DONE_P1"; then
      RECORDED_CHORE="$CN"; break
    fi
  done <<< "$MRG_DONE_P2"
  if [[ -z "$RECORDED_CHORE" ]] && merge_completion_may_read_commit && record_present_at "$C"; then
    audit_record MRG_REC_C "$C"
    if [[ "$(record_verdict "$MRG_REC_C")" == "ok" ]]; then
      MRG_DONE_C="$(printf '%s' "$MRG_REC_C" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: an empty done set cannot excuse a merge, only fail to excuse it
      while IFS= read -r CN; do
        [[ -n "$CN" ]] || continue
        if ! audit_in_lines "$CN" "$MRG_DONE_P1"; then
          RECORDED_CHORE="$CN"; break
        fi
      done <<< "$MRG_DONE_C"
    fi
  fi
  return 1
}
mrg_page_reads() { # mrg_page_reads: reads the specs/STATUS.md of both sides and the chore it records
  # fail-open-ok: same, an unreadable STATUS.md fails the row test below.
  audit_page STATUS_TEXT "$P2" # an absent STATUS.md yields empty, which fails the row test and cannot excuse a merge
  # fail-open-ok: empty prior STATUS suppresses a finding, it cannot invent one.
  audit_page PRIOR_STATUS "$P1"

  # THE CHORE ROUTE, IN LOCKSTEP WITH THE HOOKS (v1.7 gate, F30). Same rule,
  CHORES_NOW="$(printf '%s\n' "$STATUS_TEXT" | grep -oE "$SLH_CHORE_DONE_RE" 2>/dev/null | grep -oE 'CHORE-[0-9]+' || true)"  # fail-open-ok: no archive line leaves this EMPTY, which cannot excuse a merge, only fail to excuse it
  RECORDED_CHORE=""
  PRIOR_DONE="$(printf '%s\n' "$PRIOR_STATUS" | sed -n -E 's/^[-*+>[:space:]]*(CHORE-[0-9]+)[[:space:]]*:[[:space:]]*DONE([^A-Za-z]|$).*/\1/p')"
  while IFS= read -r CN; do
    [[ -n "$CN" ]] || continue
    if ! audit_in_lines "$CN" "$PRIOR_DONE"; then
      RECORDED_CHORE="$CN"; break
    fi
  done <<< "$CHORES_NOW"
  if [[ -z "$RECORDED_CHORE" ]] && merge_completion_may_read_commit; then
    CHORES_AT_C="$(printf '%s\n' "$STATUS_TEXT_C" | grep -oE "$SLH_CHORE_DONE_RE" 2>/dev/null | grep -oE 'CHORE-[0-9]+' || true)" # fail-open-ok: no archive line leaves this EMPTY, which cannot excuse a merge, only fail to excuse it
    while IFS= read -r CN; do
      [[ -n "$CN" ]] || continue
      if ! audit_in_lines "$CN" "$PRIOR_DONE"; then
        RECORDED_CHORE="$CN"; break
      fi
    done <<< "$CHORES_AT_C"
  fi
}
mrg_base() { # mrg_base: reads the merge base and the spec files the merged parent brings

  BASE_RC=0
  BASE="$(git -C "$INSTANCE" merge-base "$P1" "$P2" 2>/dev/null)" || BASE_RC=$?
  case "$BASE_RC" in
    0) ;;
    1) BASE="" ;;
    *) audit_git_refuse "the merge base of %t's parents" "$SHORT" "exited $BASE_RC" merge-base "$P1" "$P2" ;;
  esac
  if [[ -z "$BASE" ]]; then
    # fail-open-ok: an empty answer here cannot be swallowed, the die below refuses the audit
    BASE="$(git -C "$INSTANCE" hash-object -t tree /dev/null 2>/dev/null || true)"
    [[ -n "$BASE" ]] || die "[SLH-RECORD-MALFORMED] git could not name the empty tree in %t, so a merge of unrelated histories cannot be read at all and a clean report would be a false attestation. Next: run git hash-object -t tree /dev/null here to see the failure." "$INSTANCE"
  fi
  audit_changed "the files the merged branch carries at %t" "$SHORT" "$BASE" "$P2"
  SPECS_TOUCHED=""; SPECS_TOUCHED_Z=(); local __st
  for __st in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do [[ "$__st" =~ ^specs/[0-9]+[a-z]*-[^/]*\.md$ ]] && SPECS_TOUCHED_Z+=("$__st"); done # each name as it is
  [[ "${#SPECS_TOUCHED_Z[@]}" -eq 0 ]] || SPECS_TOUCHED="$(printf '%s\n' "${SPECS_TOUCHED_Z[@]}")" # the flag and the report text; none is no spec on the branch, a chore below
}
mrg_no_spec() { # mrg_no_spec: judges a merged parent that touches no spec file
  if [[ -n "$RECORDED_CHORE" ]]; then
    return 0
  fi
  if post_baseline "$C"; then
    SEEN_BAD=1
    [[ "$MRG_UNSPECCED_SAID" -eq 0 ]] || return 0
    MRG_UNSPECCED_SAID=1
    audit_violation "SLH-UNSPECCED-MERGE" "chore-shaped merge with no recorded completion%t; it reached the trunk without firing pre-merge-commit. Next: record the chore done through /setlist-sdd:checkpoint, then redo this merge so pre-merge-commit runs." "$(adoption_clause)"
    return 0
  fi
  audit_said 'unverifiable %s  chore-shaped merge with no recorded completion; predates this instance adopting the archive-line rule\n' "$SHORT"
  CHORES=$((CHORES + 1))
  SEEN_CHORE=1
}
mrg_spec_record() { # mrg_spec_record: judges the close of spec $SPEC_NUM from the merged branch record
  MRG_REC_EFF="$MRG_REC_P2"
  MRG_ST="$(printf '%s' "$MRG_REC_EFF" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_STATUS_JQ" 2>/dev/null || printf 'jq-failed')"
  MRG_FACTS_EFF="$(printf '%s' "$MRG_REC_EFF" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_FACTS_JQ" 2>/dev/null || printf 'jq-failed')"
  if [[ "$MRG_FACTS_EFF" != "ok" ]] && merge_completion_may_read_commit && record_present_at "$C"; then
    audit_record MRG_REC_C_SPEC "$C"
    if [[ "$(record_verdict "$MRG_REC_C_SPEC")" == "ok" ]] \
       && [[ "$(printf '%s' "$MRG_REC_C_SPEC" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_FACTS_JQ" 2>/dev/null || printf 'jq-failed')" == "ok" ]]; then
      MRG_REC_EFF="$MRG_REC_C_SPEC"
      MRG_ST="$(printf '%s' "$MRG_REC_EFF" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_STATUS_JQ" 2>/dev/null || printf 'jq-failed')"
    fi
  fi
  if [[ "$MRG_ST" == "absent" || "$MRG_ST" == "jq-failed" || -z "$MRG_ST" ]]; then
    audit_violation "SLH-RECORD-NO-SPEC" "spec %t reached %t with no entry in .claude/status.json. A spec cut before the record existed gets its entry backfilled at its next checkpoint touch. Next: run /setlist-sdd:checkpoint to record spec %t, then close it through checkpoint." "$SPEC_NUM" "$TRUNK" "$SPEC_NUM"
    SEEN_BAD=1
    return 0
  fi
  MRG_FACTS="$(printf '%s' "$MRG_REC_EFF" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_FACTS_JQ" 2>/dev/null || printf 'jq-failed')"
  if [[ "$MRG_FACTS" != "ok" ]]; then
    audit_violation "SLH-RECORD-NO-CLOSE" "spec %t reached %t without its close facts in .claude/status.json (status closed, qa_pass_1 ok, diagram updated or no-impact; the reader said: %t). Next: run the close through /setlist-sdd:checkpoint, which writes these facts." "$SPEC_NUM" "$TRUNK" "${MRG_FACTS:-nothing at all}"
    SEEN_BAD=1
    return 0
  fi
  audit_file MRG_SPEC_RAW "$P2" "$SPEC_FILE"
  MRG_DIAG_TEXT="$(awk "$SLH_TEMPLATE_FENCE_AWK" <<< "$MRG_SPEC_RAW")"
  audit_diagram_tokens "$P1" "$C" "$MRG_DIAG_TEXT"; audit_diagram_nodes "$P1" "$C" "$SPEC_NUM"
  MRG_DMISS="$AUDIT_DTOK$AUDIT_DNODE"
  if [[ -n "$MRG_DMISS" ]]; then
    audit_violation "SLH-MERGE-INCOMPLETE" "spec %t reached %t without:%t. Next: complete what is listed through /setlist-sdd:checkpoint, then merge again." "$SPEC_NUM" "$TRUNK" "$MRG_DMISS"
    SEEN_BAD=1
    return 0
  fi
  MRG_PRIOR_ST="absent"
  if [[ -n "$MRG_REC_P1" ]]; then
    MRG_PRIOR_ST="$(printf '%s' "$MRG_REC_P1" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_STATUS_JQ" 2>/dev/null || printf 'absent')" # fail-open-ok: an unreadable prior record suppresses the suppression by the already-closed excuse, i.e. it lets this merge count as the closer, the same permissive direction the page path takes
  fi
  if [[ "$MRG_PRIOR_ST" != "closed" ]]; then
    CLOSED_SOMETHING=1
    if grep -q '^!lite-oversized$' <<< "$(awk "$SLH_OWNS_AWK" <<< "$MRG_SPEC_RAW")"; then
      audit_violation "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist-sdd:checkpoint also clears it. Next: drop the Tier: lite line through /setlist-sdd:checkpoint, so the spec is judged as a full spec." "$SPEC_NUM"
      SEEN_BAD=1
    fi
    MRG_OWNS="$(awk "$SLH_OWNS_AWK" <<< "$MRG_SPEC_RAW" | grep -v '^!' || true)" # fail-open-ok: no declarations is the blockless close, never judged by file
    if [[ -n "$MRG_OWNS" ]] && ! codeowners_arm "$C" "$P2" "$MRG_OWNS"; then
      audit_subject
      SEEN_BAD=1
    fi
    if [[ -n "$MRG_OWNS" ]] && ! audit_owns_overlap "$C" "$P1" "$BASE" "$SPEC_NUM" "$MRG_OWNS"; then
      audit_subject
      SEEN_BAD=1
    fi
    close_review_text_at MRG_CR_TEXT "$C" "$SPEC_FILE"
    if ! audit_close_review "$C" "$MRG_CR_TEXT" "$SPEC_NUM" "$P1"; then
      audit_subject
      SEEN_BAD=1
    fi
  fi
}
mrg_spec_page() { # mrg_spec_page: reads spec $SPEC_NUM from the page route into MISSING

  # fail-open-ok: an unreadable spec yields empty text, and every check
  audit_file SPEC_TEXT "$P2" "$SPEC_FILE"

  SPEC_TEXT="$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_TEMPLATE_FENCE_AWK")"

  MISSING=""
  grep -qE $'^ {0,3}#{1,6}[ \t]+Closing report' <<< "$SPEC_TEXT" || MISSING="$MISSING no-closing-report"

  [[ "$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_QA_PASS1_AWK")" == "ok" ]] \
    || MISSING="$MISSING no-qa-verdict"

  if ! row_is_closed "$STATUS_TEXT" "$SPEC_NUM" \
     && ! { merge_completion_may_read_commit && row_is_closed "$STATUS_TEXT_C" "$SPEC_NUM"; }; then
    MISSING="$MISSING no-CLOSED-row"
  fi

  # LOCKSTEP with the setlist-hook-lib.sh reader: field-shaped, anchored past a
  DIAG_LINE="$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_LIVE_TEXT_AWK" | grep -E '^[-*+>[:space:]]*Architecture diagram:' | awk 'NR == 1')" # fail-open-ok: no line yields empty, which the test below reads as the missing field it is
  # LOCKSTEP MEANS THE SAME TEST, NOT THE SAME LINE (v1.7 final claims pass).
  # refused SLH-DIAGRAM-UNANSWERED at merge time and reported clean by the
  # above claimed lockstep with setlist-hook-lib.sh while the code did not
  DIAG_ANSWER="$(printf '%s' "$DIAG_LINE" | sed -e 's/^[-*+>[:space:]]*Architecture diagram:[[:space:]]*//')"
  if [ -z "$DIAG_LINE" ]; then
    MISSING="$MISSING no-diagram-field"
  elif ! grep -qE '^(updated in this commit|no impact)([^A-Za-z]|$)' <<< "$(printf '%s' "$DIAG_ANSWER" | sed 's/<[^>]*>//g' | sed 's/^[[:space:]]*//')" \
       && ! { MRG_ARMED=0; audit_diagram_armed "$P1" && MRG_ARMED=1; [[ "$MRG_ARMED" == "1" ]] && grep -qE '^updated[[:space:]]*\(' <<< "$(printf '%s' "$DIAG_ANSWER" | sed 's/<[^>]*>//g' | sed 's/^[[:space:]]*//')"; }; then
    MISSING="$MISSING diagram-unanswered"
  fi
  audit_diagram_tokens "$P1" "$C" "$SPEC_TEXT"; MISSING="$MISSING$AUDIT_DTOK"
  audit_diagram_nodes "$P1" "$C" "$SPEC_NUM"; MISSING="$MISSING$AUDIT_DNODE"

}
mrg_spec_verdict() { # mrg_spec_verdict: the page route verdict for spec $SPEC_NUM
  if [[ -n "$MISSING" ]]; then
    audit_violation "SLH-MERGE-INCOMPLETE" "spec %t reached %t without:%t. Next: complete what is listed through /setlist-sdd:checkpoint, then merge again." "$SPEC_NUM" "$TRUNK" "$MISSING"
    SEEN_BAD=1
  elif ! row_is_closed "$PRIOR_STATUS" "$SPEC_NUM"; then
    CLOSED_SOMETHING=1
    if grep -q '^!lite-oversized$' <<< "$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_OWNS_AWK")"; then
      audit_violation "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist-sdd:checkpoint also clears it. Next: drop the Tier: lite line through /setlist-sdd:checkpoint, so the spec is judged as a full spec." "$SPEC_NUM"
      SEEN_BAD=1
    fi
    MRG_OWNS="$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_OWNS_AWK" | grep -v '^!' || true)" # fail-open-ok: no declarations is the blockless close, which this arm never judged by file
    if [[ -n "$MRG_OWNS" ]] && ! codeowners_arm "$C" "$P2" "$MRG_OWNS"; then
      audit_subject
      SEEN_BAD=1
    fi
    if [[ -n "$MRG_OWNS" ]] && ! audit_owns_overlap "$C" "$P1" "$BASE" "$SPEC_NUM" "$MRG_OWNS"; then
      audit_subject
      SEEN_BAD=1
    fi
    close_review_text_at MRG_CR_TEXT "$C" "$SPEC_FILE"
    if ! audit_close_review "$C" "$MRG_CR_TEXT" "$SPEC_NUM" "$P1"; then
      audit_subject
      SEEN_BAD=1
    fi
  fi
}
mrg_spec_one() { # mrg_spec_one: judges one spec file the merged parent brings
  [[ -n "$SPEC_FILE" ]] || return 0
  SPEC_NUM="$(printf '%s' "$SPEC_FILE" | sed -e 's#^specs/##' -e 's#-.*##')"
  case "$MRG_DUP_SEEN" in *" $SPEC_NUM "*) return 0 ;; esac
  audit_git_z "the spec files at %t" "$SHORT" ls-tree -r -z --name-only "$C"
  audit_spec_hits "$SPEC_NUM"; MRG_HITS="$SPEC_HITS_SHOWN"
  if [ "$SPEC_HITS_N" -gt 1 ]; then
    audit_violation "SLH-SPEC-DUPLICATE" "spec %t has several files matching specs/%t-*.md, so its close cannot be verified: %N. Next: keep one specs/%t-*.md file and rename the others." "$SPEC_NUM" "$SPEC_NUM" "$MRG_HITS" "$SPEC_NUM"
    SEEN_BAD=1
    MRG_DUP_SEEN="$MRG_DUP_SEEN$SPEC_NUM "
    return 0
  fi

  if [[ "$MRG_STRUCTURED" == "1" ]]; then
    mrg_spec_record
    return 0
  fi
  mrg_spec_page
  mrg_spec_verdict
}
mrg_parent() { # mrg_parent <merged-parent>: judges what one merged parent brings; every early exit is that parent decided
  local P2="$1" BASE BASE_RC CHORES_AT_C CHORES_NOW CLOSED_SOMETHING CN DIAG_ANSWER DIAG_LINE MISSING MRG_ARMED MRG_CR_TEXT MRG_DIAG_TEXT MRG_DMISS MRG_DONE_C MRG_DONE_P1 MRG_DONE_P2 MRG_DUP_SEEN MRG_FACTS MRG_FACTS_EFF MRG_HITS MRG_NEW_C MRG_OLD_P1
  local MRG_OWNS MRG_PRIOR_ST MRG_REC_C MRG_REC_C0 MRG_REC_C_SPEC MRG_REC_EFF MRG_REC_FROM_C MRG_REC_P1 MRG_REC_P10 MRG_REC_P2 MRG_SF MRG_SN MRG_SPEC_RAW MRG_ST MRG_STRUCTURED PRIOR_STATUS RECORDED_CHORE SPECS_TOUCHED SPEC_FILE SPEC_NUM SPEC_TEXT STATUS_TEXT STATUS_TEXT_C SPECS_TOUCHED_Z
  mrg_base

  mrg_record_from_commit
  if record_present_at "$P2" || [[ "$MRG_REC_FROM_C" == "1" ]]; then
    if mrg_record_reads; then return 0; fi
  else
    mrg_page_reads
  fi

  if [[ -z "$SPECS_TOUCHED" ]]; then
    mrg_no_spec
    return 0
  fi

  CLOSED_SOMETHING=0
  MRG_DUP_SEEN=" "
  for SPEC_FILE in ${SPECS_TOUCHED_Z[@]+"${SPECS_TOUCHED_Z[@]}"}; do mrg_spec_one; done # one element per name

  if [[ "$SEEN_BAD" -eq 0 && "$CLOSED_SOMETHING" -eq 0 ]] && touches_role "$BASE" "$P2"; then
    audit_violation "SLH-CLOSES-NO-SPEC" "role-path code reached %t under specs that were already CLOSED before it: closes-no-spec. Next: redo this merge so that it closes a spec, or records a chore, through /setlist-sdd:checkpoint." "$TRUNK"
    SEEN_BAD=1
  fi
}

mrg_injected() { # mrg_injected: refuses a merge that introduced role-path files of its own
  INJECTED=""
  audit_changed "the files %t adds" "$SHORT" "$P1" "$C" --diff-filter=A
  INJ_ADDED=( ${AUDIT_Z[@]+"${AUDIT_Z[@]}"} )
  for nf in ${INJ_ADDED[@]+"${INJ_ADDED[@]}"}; do
    [[ -n "$nf" ]] || continue
    touches_role_file "$nf" || continue
    IN_A_PARENT=0
    for PP in $PARENTS; do
      audit_present "$PP" "$nf" && { IN_A_PARENT=1; break; }
    done
    [[ "$IN_A_PARENT" -eq 0 ]] && INJECTED="$INJECTED $(slh_bound name "$nf")"
  done
  if [[ -n "$INJECTED" ]]; then
    audit_violation "SLH-MERGE-INJECTED-FILE" "the merge commit itself introduced role-path files that no parent carries:%t. Next: move those files into a commit on the spec branch, then redo the merge." "$INJECTED"
    SEEN_BAD=1
  fi
}
walk_merge() { # walk_merge: judges a merge commit; every exit is the commit decided
  local SEEN_BAD SEEN_CHORE MERGED_PARENTS P2 INJECTED INJ_ADDED nf IN_A_PARENT PP MRG_UNSPECCED_SAID
  if [[ "$NPAR" -eq 2 ]] && rule_in_force "$C" 2.11; then
    audit_merge_tree "$C" "$P1" "${PARENT_ARR[2]}" "$SHORT"
  fi

  if ! touches_role "$P1" "$C"; then
    CLEAN=$((CLEAN + 1))
    return 0
  fi

  MERGED_PARENTS="${PARENT_ARR[*]:2}"
  SEEN_BAD=0
  SEEN_CHORE=0
  MRG_UNSPECCED_SAID=0
  for P2 in $MERGED_PARENTS; do
    mrg_parent "$P2"
  done
  mrg_injected

  if [[ "$SEEN_BAD" -eq 0 && "$SEEN_CHORE" -eq 0 ]]; then
    CLEAN=$((CLEAN + 1))
  fi
}

walk_commit() { # walk_commit <commit>: judges one commit; adds to the tallies, prints its report lines
  local C="$1" PARENT_LIST PARENT_ARR P1 PARENTS NPAR SUBJ SHORT VD_SHOWN
  AUDITED=$((AUDITED + 1))
  audit_git PARENT_LIST "the parents of %t" "$C" rev-list --parents -n1 "$C"
  # shellcheck disable=SC2206 # deliberate word-splitting: git prints one line of hashes
  PARENT_ARR=( $PARENT_LIST )
  P1="${PARENT_ARR[1]:-}"
  PARENTS="${PARENT_ARR[*]:1}"
  NPAR=$(( ${#PARENT_ARR[@]} - 1 ))
  SUBJ=""
  SHORT="$(git -C "$INSTANCE" rev-parse --short "$C")"

  if [[ "$NPAR" -gt 2 ]] && post_baseline "$C" && rule_in_force "$C" 2.11; then
    audit_violation "SLH-OCTOPUS-MERGE" "a merge of %t branches reached %t at once%t; a close merges ONE spec branch. \
A merge already pushed cannot be undone, and its remedy is a recorded decision to start the audit after it: set audit.baseline in .claude/sdd.json to its full commit id, %t, which also stops the audit reading every commit before it. \
Next: if this merge is not pushed, undo it and merge each spec branch on its own; if it is, take the recorded decision the line above names." "$((NPAR - 1))" "$TRUNK" "$(adoption_clause)" "$C"
    return 0
  fi

  # shellcheck disable=SC2086  # PARENTS is the parent list, one word per commit id
  if [[ -n "$P1" ]] && version_went_down "$C" $PARENTS; then
    VD_SHOWN="no readable plugin.version"; [[ -z "$VD_OWN" ]] || VD_SHOWN="plugin.version $(slh_bound name "$VD_OWN")"
    VD_WHICH="its first parent"; [[ "$VD_AT" == "$P1" ]] || VD_WHICH="its parent $(git -C "$INSTANCE" rev-parse --short "$VD_AT" 2>/dev/null || printf '%s' "$VD_AT")"
    VD_HOW="lower than"
    if [[ -n "$VD_OWN" ]] && ! SLH_VER_V="$VD_OWN" awk 'BEGIN { exit !(ENVIRON["SLH_VER_V"] ~ /'"$SLH_VERSION_RE"'/) }'; then
      VD_HOW="which is not two or three plain numbers, under"
    fi
    VD_OR=""; VD_UP="$(git -C "$INSTANCE" for-each-ref --format='%(upstream)' "refs/heads/$TRUNK" 2>/dev/null)"
    git -C "$INSTANCE" merge-base --is-ancestor "$C" "${VD_UP:-refs/remotes/origin/$TRUNK}" 2>/dev/null && VD_OR="; or, as it is pushed, set audit.baseline there to $C"
    audit_violation "SLH-VERSION-DOWN" "this commit writes %t in .claude/sdd.json, %t %t's %n, so the rules dated by that stamp would not be asked of it. A stamp records the plugin the instance runs and only the upgrade moves it, upward. Next: set plugin.version in .claude/sdd.json back to %n or later, then make this commit again%t." "$VD_SHOWN" "$VD_HOW" "$VD_WHICH" "$VD_PARENT" "$VD_PARENT" "$VD_OR"
    return 0
  fi

  if [[ "$NPAR" -lt 2 ]]; then
    walk_linear
    return 0
  fi

  walk_merge
}
while IFS= read -r C; do
  [[ -n "$C" ]] || continue
  _rw_v="$VIOLATIONS"; _rw_c="$CLEAN"; _rw_h="$CHORES"; AUDIT_SAID=0
  walk_commit "$C"
  if [[ "$AUDIT_REC_W" -eq 1 && "$AUDIT_SAID" -eq 0 && "$VIOLATIONS" -eq "$_rw_v" && "$CHORES" -eq "$_rw_h" && "$CLEAN" -eq $((_rw_c + 1)) ]]; then
    { printf '%s %s c\n' "$AUDIT_REC_DIGEST" "$C" >> "$AUDIT_REC_FILE"; } 2>/dev/null || AUDIT_REC_W=0
  fi
done <<< "$AUDIT_WALK"
AUDITED=$((AUDITED + AUDIT_REPLAYED)); CLEAN=$((CLEAN + AUDIT_REPLAYED))

printf '\n-----------------------------------------------\n'
slh_line "audited %t commits on %p: %t clean, %t chore merges (unverifiable), %t violations" "$AUDITED" "$TRUNK" "$CLEAN" "$CHORES" "$VIOLATIONS"
printf '%s\n' "$SLH_LINE"
if [[ "$AUDITED" -eq 0 ]]; then
  slh_line "nothing to audit yet: %p carries no commits after the baseline." "$TRUNK"; printf '%s\n' "$SLH_LINE"
fi
[[ "$VIOLATIONS" -eq 0 ]] || exit 1
