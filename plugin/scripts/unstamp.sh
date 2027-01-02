#!/usr/bin/env bash
#     copies byte for byte, where it equals the bytes this plugin ships;

set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true # fail-open-ok: bash 3.2 and 4.x have no such option, which is the state wanted

__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message and that nothing changed, then the Next text on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "unstamp.sh" "%t Nothing has been changed. Next: %t" "$1" "${2:-}"
  else printf '%s\n' "unstamp.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  UN_SAID=1; exit 1
}
UN_SAID=0; UN_SIG=""
un_stopped() {
  local rc=$? cmd="${BASH_COMMAND%%[[:space:]]*}"
  trap '' INT TERM HUP # one that came while this runs would cut it short, and leave the claim
  [[ "$rc:$UN_SAID" != 0:0 ]] || rc=1
  [[ -z "${SETLIST_RUN_HELD:-}" ]] || setlist_run_drop unstamp.sh "$INST" || true # fail-open-ok: a claim that stays is one of a run that ended, and the next takes it over
  [[ "$UN_SAID" -eq 1 ]] || { printf 'unstamp.sh: ' >&2; if declare -F setlist_stop_say >/dev/null; then setlist_stop_say "$rc" "$cmd" "$UN_SIG"; else printf '[ST-TOOL-MISSING] a command this script runs failed before it removed anything.\nNext: run git --version and jq --version here, then run the same command again.\n' >&2; fi; } || true # fail-open-ok: the status of the run stands
  exit "$rc"
}
trap un_stopped EXIT; trap 'trap "" INT TERM HUP; UN_SIG=INT; exit 130' INT; trap 'trap "" INT TERM HUP; UN_SIG=TERM; exit 143' TERM; trap 'trap "" INT TERM HUP; UN_SIG=HUP; exit 129' HUP
shown() { # shown <value> -> the value quoted, bounded to a path set and 80 characters, its tail kept
  local v="$1" b e=""
  b="$(LC_ALL=C; printf '%s' "${v//[^A-Za-z0-9._\/ :+=@-]/?}")"
  [[ "$b" == "$v" ]] || e=" (characters outside a path set replaced with ?)"
  [[ "${#b}" -le 80 ]] || { b="...${b:$((${#b} - 77))}"; e="$e (cut at 80 characters)"; }
  printf '"%s"%s' "$b" "$e"
}
die_list() { # die_list <sentence with one %t> <next>: the head names the instance, then UNSAFE one bounded line per item
  [ "$(type -t slh_say)" = function ] || die "$1" "$2"
  slh_say 2 unstamp.sh "$1" "$(shown "$INST")"
  slh_say_items 2 "  " "$UNSAFE"
  printf '%s\n' "Nothing has been changed." "Next: $2" >&2
  UN_SAID=1; exit 1
}
shown_path() { # shown_path <value> -> the value unchanged when it is a plain path, else shown <value>
  local v="$1" b
  b="$(LC_ALL=C; printf '%s' "${v//[^A-Za-z0-9._\/ :+=@-]/?}")"
  if [[ "$b" == "$v" && "${#v}" -le 80 ]]; then printf '%s' "$v"; else shown "$v"; fi
}

MODE=ask
while [[ $# -gt 1 ]]; do
  case "$1" in
    --dry-run) [[ "$MODE" == ask || "$MODE" == dry ]] || die "[ST-USAGE] --dry-run and --yes name two modes. usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run /setlist-sdd:remove again with one of --dry-run or --yes."; MODE=dry ;;
    --yes) [[ "$MODE" == ask || "$MODE" == yes ]] || die "[ST-USAGE] --dry-run and --yes name two modes. usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run /setlist-sdd:remove again with one of --dry-run or --yes."; MODE=yes ;;
    *) die "[ST-USAGE] unknown option $(shown "$1"); usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run /setlist-sdd:remove again with --dry-run or --yes and the instance directory." ;;
  esac
  shift
done
[[ $# -eq 1 ]] || die "[ST-USAGE] usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run the same command with the instance directory last, as /setlist-sdd:remove shows it."
case "$1" in -*) die "[ST-USAGE] the instance directory $(shown "$1") begins with a dash, so cd would read it as an option." "run the same unstamp.sh command again with the directory given as $(shown "./$1"), or with the instance directory last if $(shown "$1") was meant as an option." ;; esac
[[ -d "$1" && ! -L "$1" ]] || die "[ST-ARG-NOT-FOUND] $(shown "$1") is not a directory." "run /setlist-sdd:remove again with the instance's directory itself, not a symlink to it."
INST="$(cd "$1" && pwd -P)"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
[[ "$INST" != "$ROOT" ]] || die "[ST-NOT-AN-INSTANCE] $(shown "$INST") is this plugin's own tree, not an instance." "run /setlist-sdd:remove again with the directory of the instance to remove Setlist from."
[[ -f "$INST/.claude/sdd.json" || -f "$INST/.claude/stamp-record.json" || ! -f "$INST/.claude/setlist-run.json" ]] || die "[ST-NOT-AN-INSTANCE] $(shown "$INST") has no .claude/sdd.json and no stamp record, only the note of a run, .claude/setlist-run.json." "read its command field. Where it says remove and that run has ended, it had taken out the rest: delete the note and the directories it left empty, and, only where this directory is the top of its own repository and not a linked worktree, run git config --local --remove-section setlist-stamp. Where it names another command, wait until that run has ended, then run that command again."
[[ -f "$INST/.claude/sdd.json" || -f "$INST/.claude/stamp-record.json" ]] || die "[ST-NOT-AN-INSTANCE] $(shown "$INST") has no .claude/sdd.json, so it is not a Setlist instance." "run /setlist-sdd:remove again with the directory that carries .claude/sdd.json."
[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] scripts/setlist-delivery-lib.sh is missing beside this script." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:remove again."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
[[ -n "${SETLIST_GIT_HOOK_NAMES:-}" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded without SETLIST_GIT_HOOK_NAMES." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:remove again."

case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
[[ "$(jq -n 1 2>/dev/null || true)" == "1" ]] || die "[ST-NO-JQ] jq is missing or not working here (jq -n 1 did not print 1)." "install or reinstall jq (jq --version names the failure), then run /setlist-sdd:remove again." # fail-open-ok: a failing jq prints nothing and refuses

setlist_git_works || die "[ST-TOOL-MISSING] git is missing or not working here: it named no id for an empty input." "run git --version to see the failure, install or reinstall git, then run the same command again."

SETLIST_RUN_TEXT=""; __n=0
while [[ -e "$INST/$SETLIST_RUN_NOTE" || -L "$INST/$SETLIST_RUN_NOTE" ]]; do
  SETLIST_RUN_CLAIM=""; __n=$((__n + 1)); [[ ! -f "$INST/$SETLIST_RUN_NOTE" || -s "$INST/$SETLIST_RUN_NOTE" ]] || SETLIST_RUN_CLAIM=true # one stopped before it was filled
  if setlist_run_parse "$INST/$SETLIST_RUN_NOTE"; then ! setlist_run_busy unstamp.sh "$INST" || { UN_SAID=1; exit 1; }; fi
  [[ "$__n" -lt 5 && "$(cat -- "$INST/$SETLIST_RUN_NOTE" 2>/dev/null)" != "$SETLIST_RUN_TEXT" ]] || break
done
[[ ! -e "$INST/$SETLIST_RUN_NOTE" && ! -L "$INST/$SETLIST_RUN_NOTE" || "${SETLIST_RUN_CLAIM:-}" == true ]] \
  || die "[ST-RUN-STOPPED] .claude/setlist-run.json stands: a stamp or an upgrade was stopped or failed, and the record may not yet name all it wrote." "run that command again (cat .claude/setlist-run.json names it), which finishes it, then run /setlist-sdd:remove again; to remove the stamp as it stands instead, delete the note first, and every file the record does not name is left, named."

#   verbatim copied byte for byte: removable by the record, or when equal to <source>
DESTS="
CLAUDE.md	tmpl	-
AGENTS.md	verbatim	templates/root/AGENTS.md
README.md	tmpl	-
ROADMAP.md	tmpl	-
DECISIONS.md	tmpl	-
.gitignore	verbatim	templates/root/gitignore
.env.example	verbatim	templates/root/env.example
specs/STATUS.md	keep	-
specs/TEMPLATE.md	keep	-
.claude/settings.json	tmpl	-
.claude/sdd.json	tmpl	-
.claude/status.json	keep	-
.claude/agents/qa-verifier.md	verbatim	templates/claude/agents/qa-verifier.md
.claude/agents/close-reviewer.md	verbatim	templates/claude/agents/close-reviewer.md
.claude/agents/spec-reader.md	verbatim	templates/claude/agents/spec-reader.md
.claude/skills/verify/SKILL.md	verbatim	templates/claude/skills/verify/SKILL.md
.claude/skills/scaffold/SKILL.md	tmpl	-
.claude/skills/browser-qa/SKILL.md	verbatim	templates/claude/skills/browser-qa/SKILL.md
.claude/hooks/scope-hook.sh	verbatim	templates/hooks/scope-hook.sh
.claude/hooks/regrounding-hook.sh	verbatim	templates/hooks/regrounding-hook.sh
.claude/hooks/stop-hook.sh	verbatim	templates/hooks/stop-hook.sh
.claude/hooks/bypass-deny.sh	verbatim	templates/hooks/bypass-deny.sh
.claude/hooks/trunk-audit.sh	verbatim	scripts/trunk-audit.sh
.claude/hooks/forge-check.sh	verbatim	scripts/forge-check.sh
.claude/hooks/close-gate.sh	released	-
.claude/hooks/commit-gate.sh	released	-
.githooks/pre-commit	verbatim	templates/git-hooks/pre-commit
.githooks/pre-merge-commit	verbatim	templates/git-hooks/pre-merge-commit
.githooks/pre-push	verbatim	templates/git-hooks/pre-push
.githooks/setlist-hook-lib.sh	verbatim	templates/git-hooks/setlist-hook-lib.sh
.github/workflows/setlist-forge-check.yml	verbatim	templates/root/.github/workflows/setlist-forge-check.yml
.github/CODEOWNERS	tmpl	-
docs/design/INDEX.md	verbatim	templates/docs-design/INDEX.md
setlist.md	verbatim	setlist.md
setlist-operations.md	verbatim	setlist-operations.md
setlist-changelog.md	verbatim	setlist-changelog.md
steering/.gitkeep	tmpl	-
journal/.gitkeep	tmpl	-
"
for __h in $SETLIST_GIT_HOOK_NAMES; do
  case "$__h" in pre-commit|pre-merge-commit|pre-push) ;; *) DESTS="$DESTS.githooks/$__h	verbatim	templates/git-hooks/setlist-chain-passthrough"$'\n' ;; esac
done

COUPLINGS=".claude/settings.json	.claude/hooks/scope-hook.sh
.claude/settings.json	.claude/hooks/close-gate.sh
.claude/settings.json	.claude/hooks/commit-gate.sh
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
.claude/hooks/close-gate.sh	.claude/sdd.json
.claude/hooks/commit-gate.sh	.claude/sdd.json
.claude/hooks/forge-check.sh	.claude/sdd.json
.claude/hooks/trunk-audit.sh	.claude/sdd.json
.githooks/pre-commit	.claude/sdd.json
.githooks/pre-merge-commit	.claude/sdd.json
.githooks/pre-push	.claude/sdd.json
.githooks/setlist-hook-lib.sh	.claude/sdd.json
"
for __h in $SETLIST_GIT_HOOK_NAMES; do
  case "$__h" in pre-commit|pre-merge-commit|pre-push) ;; *) COUPLINGS="$COUPLINGS.githooks/$__h	.githooks/setlist-hook-lib.sh"$'\n' ;; esac
done

dest_row() { local t=$'\n'"$DESTS"; DEST_ROW=""; [[ "$t" == *$'\n'"$1"$'\t'* ]] || return 1; DEST_ROW="${t#*$'\n'"$1"$'\t'}"; DEST_ROW="${DEST_ROW%%$'\n'*}"; }
ctrl_in() { # ctrl_in <value> -> 0 when it carries a byte 0x01 to 0x1F or 0x7F
  local c
  c="$(printf '%s@' "$1" | LC_ALL=C tr -d '\001-\037\177')" && [[ "$c" == *@ ]] \
    || die "[ST-TOOL-MISSING] refusing: tr failed while reading whether a name or a setting carries a control character, so it was not read, and the record stays." "run echo a | tr -d x here (it prints a) to see whether tr fails, reinstall it, then run /setlist-sdd:remove again."
  [[ "${c%@}" != "$1" ]]
}
nl_has() { # nl_has <newline list> <line>
  case $'\n'"$1" in *$'\n'"$2"$'\n'*) return 0 ;; esac; return 1
}
nl_drop() { # nl_drop <newline list> <line> -> NL_DROPPED, the list without each such line
  local t=$'\n'"$1"
  while [[ "$t" == *$'\n'"$2"$'\n'* ]]; do t="${t%%$'\n'"$2"$'\n'*}"$'\n'"${t#*$'\n'"$2"$'\n'}"; done
  NL_DROPPED="${t#$'\n'}"
}
pdir() { if [[ "$1" == */* ]]; then PDIR="${1%/*}"; else PDIR=.; fi; } # pdir <relative path> -> PDIR, its parent, in the shell
dir_holds() { # dir_holds <dir>: 0 when anything stands in it, read by the shell
  local f; for f in "$1"/* "$1"/.*; do case "${f##*/}" in .|..) continue ;; esac; [[ ! -e "$f" && ! -L "$f" ]] || return 0; done; return 1
}
unread() { # unread <line>: a read not taken, named once, and the record and the config stay
  KEEP_REC=1; nl_has "$LEFT_UNREAD" "$1" || LEFT_UNREAD="$LEFT_UNREAD$1"$'\n'
}
untold() { # untold <shown name> <why>: a file the record does not name and nobody could read, said so under either heading
  LEFT_UNNAMED="$LEFT_UNNAMED$1 ($2)"$'\n'; LEFT_NOTOURS="${LEFT_NOTOURS%"$1"$'\n'}$1 ($2)"$'\n'
}
READ_IDS=""
still_ours() { # still_ours <path> -> 0 when it may go: gone already, or the bytes the plan read; else 1, the reason in STILL_WHY
  local b
  STILL_WHY="$(path_unsafe "$1")"
  if [[ -n "$STILL_WHY" ]]; then STILL_WHY="$STILL_WHY, not removed"; return 1; fi
  [[ -e "$INST/$1" || -L "$INST/$1" ]] || return 0
  if [[ ! -L "$INST/$1" && -f "$INST/$1" ]]; then
    b="$(git hash-object --no-filters -- "$INST/$1" 2>/dev/null)" && [[ -n "$b" ]] || { STILL_WHY="git could not read it again, so it was not removed"; return 1; }
    ! nl_has "$READ_IDS" "$1"$'\t'"$b" || return 0
  fi
  STILL_WHY="it changed after the plan above was read, so it was not removed"; return 1
}

path_unsafe() { # path_unsafe <relative path> -> prints why it is unsafe, or nothing
  local rel="$1" acc="" seg rest real parent
  [[ -n "$rel" && "$rel" != /* ]] || { printf 'it is not a relative path'; return 0; }
  ! ctl_bytes "$rel" && [[ "$rel" != *\\* ]] || { printf 'it carries a control character or a backslash'; return 0; }
  case "/$rel/" in */../*|*/./*|*//*) printf 'it has an empty, . or .. segment'; return 0 ;; esac
  rest="$rel"
  while [[ "$rest" == */* ]]; do
    seg="${rest%%/*}"; rest="${rest#*/}"
    acc="${acc:+$acc/}$seg"
    if [[ -L "$INST/$acc" ]]; then printf '%s on its way is a symlink' "$(shown_path "$acc")"; return 0; fi
    [[ -e "$INST/$acc" ]] || return 0
  done
  pdir "$rel"; parent="$PDIR"
  if [[ -d "$INST/$parent" ]]; then
    real="$(cd "$INST/$parent" && pwd -P)"
    case "$real/" in "$INST"/*) ;; *) printf 'its directory resolves to %s, outside the instance' "$(shown "$real")"; return 0 ;; esac
  fi
}

REC=".claude/stamp-record.json"
HAVE_REC=0
if [[ -e "$INST/$REC" || -L "$INST/$REC" ]]; then
  WHY="$(path_unsafe "$REC")"; [[ -z "$WHY" ]] || die "[ST-PATH-UNSAFE] refusing: $REC: $WHY." "remove the symlink the message names, then run /setlist-sdd:remove again."
  [[ -f "$INST/$REC" && ! -L "$INST/$REC" ]] || die "[ST-RECORD-MALFORMED] refusing: $REC is not a regular file." "restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), or, where git holds no copy of it, delete it, then run /setlist-sdd:remove again."
  setlist_jq_true "$INST/$REC" '.record == 1 and (.files | type) == "object" and (.dirs | type) == "array"' \
    || die "[ST-RECORD-MALFORMED] refusing: $REC does not parse as the stamp's record, so what the stamp wrote cannot be read." "restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), or, where git holds no copy of it, delete it, then run /setlist-sdd:remove again."
  HAVE_REC=1
fi
rec_blob() { # rec_blob <path> -> the blob id the record names, empty where it names none; 1 when jq did not read it to the end
  local v; [[ "$HAVE_REC" -eq 1 ]] || return 0
  v="$(jq -r --arg p "$1" '(.files[$p] // "") + "@end@"' "$INST/$REC" </dev/null)" && [[ "$v" == *@end@ ]] || return 1
  printf '%s' "${v%@end@}"
}
REC_CONV=0
if [[ "$HAVE_REC" -eq 1 ]]; then
  __wt="$(git -C "$INST" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: no work tree means no converted reading, which leaves the file as changed
  [[ -z "$__wt" || ! "$__wt" -ef "$INST" ]] || REC_CONV=1
fi
rec_conv() { # rec_conv <path> <recorded blob> -> 0 the file read through the filters of this clone is that blob, held so in the index; 1 not; 2 git did not answer
  local b ix
  [[ "$REC_CONV" -eq 1 ]] || return 1
  b="$(git -C "$INST" hash-object --path="$1" -- "$INST/$1" 2>/dev/null)" && [[ -n "$b" ]] || return 2
  [[ "$b" == "$2" ]] || return 1
  ix="$(git -C "$INST" ls-files -s -- ":(literal)$1" 2>/dev/null)" || return 2
  [[ "$ix" == *" $b 0"$'\t'"$1" ]]
}

SETLIST_REL_STATE=none
[[ "$HAVE_REC" -eq 1 ]] || setlist_released_read "$SCRIPT_DIR/setlist-released-blobs.txt" "$INST"
REL_UNREAD="[ST-PLUGIN-TREE-INCOMPLETE] the list of released bytes beside this script, scripts/setlist-released-blobs.txt, could not be read whole (missing, unreadable, or a line that is not a row of the list), so no file is removed by it; a file equal to this plugin's bytes still goes. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:remove again."
FORGE_SHAPE=0; FORGE_MORE=""; FORGE_REC=0
__st=1; [[ "$HAVE_REC" -ne 1 ]] || { __st=0; setlist_rec_forge "$INST/$REC" || __st=$?; }
[[ "$__st" -ne 2 ]] || die "[ST-CONFIG-UNREADABLE] refusing: the mode of $REC could not be read, so whether it records the forge check alone is unknown. Nothing has been changed." "run jq .mode .claude/stamp-record.json to see what it prints, then run /setlist-sdd:remove again."
if [[ "$__st" -eq 0 ]]; then
  FORGE_REC=1
  FORGE_PROFILE="forge"; [[ ! -f "$INST/.claude/sdd.json" ]] || FORGE_PROFILE="$(setlist_profile "$INST/.claude/sdd.json")" || true # fail-open-ok: an unreadable config reads as not forge, and refuses below only where the instance carries more than the add
  FORGE_MORE="$(setlist_forge_carries_more "$INST")" || FORGE_MORE=""
  FORGE_REST="${FORGE_MORE//core.hooksPath is set to .githooks/}"
  if [[ "$FORGE_MORE" == *".githooks/pre-push is present"* && -f "$INST/.githooks/pre-push" && ! -L "$INST/.githooks/pre-push" && -r "$INST/.githooks/pre-push" ]] \
     && { __st=0; grep -q -e 'setlist-hook-lib.sh' -e 'setlist pre-push' "$INST/.githooks/pre-push" 2>/dev/null || __st=$?; [[ "$__st" -eq 1 ]]; }; then
    FORGE_REST="${FORGE_REST//.githooks\/pre-push is present/}"
  fi
  FORGE_REST="${FORGE_REST//;/}"; FORGE_REST="${FORGE_REST// /}"
  if [[ -z "$FORGE_REST" ]]; then FORGE_SHAPE=1
  elif [[ "$FORGE_PROFILE" != forge || "$FORGE_MORE" == *"core.hooksPath is set to .githooks"* ]]; then
    die "[ST-FORGE-RECORD-KEPT] refusing: .claude/stamp-record.json records the forge check alone, and this instance carries more than that set ($FORGE_MORE), so the record does not name what this instance carries." "in one commit take .claude/stamp-record.json out (git rm .claude/stamp-record.json): it is the forge add's, and this instance no longer reads as the forge check alone. Then run /setlist-sdd:remove again; with no record it reads the instance by what it carries."
  fi
elif [[ "$(setlist_profile "$INST/.claude/sdd.json" 2>/dev/null)" == forge ]] && ! setlist_forge_carries_more "$INST" >/dev/null; then FORGE_SHAPE=1; fi # fail-open-ok: an unreadable file reads as not the forge shape, which plans as before

IGNORED=""; LEFT_UNREAD=""; KEEP_REC=0
REC_GITKEEPS=""
GK_DIRS=""
GK_READ=0
gk_dirs() {
  local k r
  [[ "$GK_READ" -eq 0 ]] || return 0; GK_READ=1
  [[ -f "$INST/.claude/sdd.json" ]] || return 0
  for k in src tests; do
    r="$(jq -r --arg k "$k" '((.roles[$k] // "") | if type == "string" then . else "" end) + "@end@"' "$INST/.claude/sdd.json" 2>/dev/null)" && [[ "$r" == *@end@ ]] \
      || { unread ".claude/sdd.json (its roles could not be read, so a .gitkeep the stamp wrote under them stays)"; continue; }
    r="${r%@end@}"; r="${r%/}"
    [[ -z "$r" ]] || GK_DIRS="$GK_DIRS$r/.gitkeep"$'\n'
  done
}
if [[ "$HAVE_REC" -eq 1 ]]; then
  __last=""; while IFS= read -r __j; do
    __last="$__j"; [[ -n "$__j" && "$__j" != @end@ ]] || continue
    __p="$(jq -r '. + "|"' <<< "$__j" 2>/dev/null)" && [[ "$__p" == *"|" ]] || { unread "$REC (a path it names could not be decoded, so a path it names outside the stamp's own may not be listed)"; continue; }
    __p="${__p%|}"
    [[ -n "$__p" ]] || continue
    if ! ctl_bytes "$__p"; then
      if dest_row "$__p"; then continue; fi
      [[ "$__p" != */.gitkeep ]] || gk_dirs
      if nl_has "$GK_DIRS" "$__p" && [[ -z "$(path_unsafe "$__p")" ]]; then REC_GITKEEPS="$REC_GITKEEPS$__p"$'\n'; continue; fi
    fi
    IGNORED="$IGNORED$(shown "$__p")"$'\n'
  done < <(jq -r '(.files | keys[] | @json), "@end@"' "$INST/$REC" 2>/dev/null)
  [[ "$__last" == @end@ ]] || KEEP_REC=1 LEFT_UNREAD="$LEFT_UNREAD$REC (its list of paths could not be read, so a path it names outside the stamp's own is not listed)"$'\n'
  if __b="$(git hash-object --no-filters -- "$INST/$REC" 2>/dev/null)" && [[ -n "$__b" ]]; then READ_IDS="$REC"$'\t'"$__b"$'\n'
  else unread "$REC (git could not read its bytes)"; fi
fi

CC_HERE=""; CC_IN_INST=""
if [[ -n "${CLAUDECODE:-}" ]]; then
  SD=""
  if [[ "${CLAUDE_PID:-}" =~ ^[0-9]+$ ]]; then
    [[ -e "/proc/$CLAUDE_PID/cwd" ]] && SD="$(cd "/proc/$CLAUDE_PID/cwd" 2>/dev/null && pwd -P || true)" # fail-open-ok: an unreadable cwd leaves SD empty, which refuses below
    if [[ -z "$SD" ]] && command -v lsof >/dev/null 2>&1; then
      SD="$(lsof -a -p "$CLAUDE_PID" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -n 1 || true)" # fail-open-ok: as above
      [[ -z "$SD" || ! -d "$SD" ]] || SD="$(cd "$SD" && pwd -P)"
    fi
  fi
  if [[ -z "$SD" ]]; then
    CC_HERE="this runs inside a Claude Code session (the CLAUDECODE variable is present) whose directory cannot be read from CLAUDE_PID"
  elif [[ "$SD" == "$INST" || "$SD" == "$INST"/* ]]; then
    CC_IN_INST="$(shown "$SD")"
    CC_HERE="this runs inside a Claude Code session in this instance ($CC_IN_INST), whose settings still call the hooks the apply would remove, and a missing bypass deny blocks every later command of that session"
  fi
fi

LEFT_ANSWERS=""
[[ ! -e "$INST/.claude/stamp-answers.txt" && ! -L "$INST/.claude/stamp-answers.txt" ]] || LEFT_ANSWERS="$(shown_path .claude/stamp-answers.txt)"$'\n'
UNSAFE=""
REMOVE=""; REMOVE_WHY=""
LEFT_DELIV=""; DELIV_N=0; LEFT_UNNAMED=""; NOTOURS_SURE=""; __rv=""; STOOD=""
LEFT_CHANGED=""; LEFT_NOTOURS=""; LEFT_NOREC=""; LEFT_NOTPLUGIN=""; LEFT_KEEP=""; LEFT_RUN=""; BACKUPS=""
__st=0; CANDS="$(printf '%s' "$DESTS" | cut -f1)" || __st=$?
__want=0; while IFS= read -r __l; do [[ -z "$__l" ]] || __want=$((__want + 1)); done <<< "$DESTS"
__got=0; while IFS= read -r __l; do [[ -z "$__l" ]] || __got=$((__got + 1)); done <<< "$CANDS"
[[ "$__st" -eq 0 && "$__want" -gt 0 && "$__got" -eq "$__want" ]] || die "[ST-TOOL-MISSING] refusing: the list of the paths the stamp writes came back short from cut (status $__st, $__got of $__want paths), so which files here are Setlist files was not read, and the record stays." "run echo a | cut -f1 here (it prints a) to see whether cut fails, reinstall it, then run /setlist-sdd:remove again."
CANDS="$CANDS"$'\n'"$REC_GITKEEPS"
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  [[ -e "$INST/$p" || -L "$INST/$p" ]] || continue
  STOOD="$STOOD$p"$'\n'
  ps="$(shown_path "$p")"
  WHY="$(path_unsafe "$p")"
  if [[ -n "$WHY" ]]; then UNSAFE="$UNSAFE$ps: $WHY"$'\n'; continue; fi
  kind=""; src=""; ! dest_row "$p" || { kind="${DEST_ROW%%$'\t'*}"; src="${DEST_ROW#*$'\t'}"; } # a record .gitkeep has no row
  [[ -n "$kind" ]] || kind=tmpl
  if [[ "$kind" == keep ]]; then LEFT_KEEP="$LEFT_KEEP$ps"$'\n'; continue; fi
  if [[ -L "$INST/$p" || ! -f "$INST/$p" ]]; then LEFT_CHANGED="$LEFT_CHANGED$ps (not a regular file)"$'\n'; continue; fi
  if ! rb="$(rec_blob "$p" 2>/dev/null)"; then KEEP_REC=1; LEFT_UNREAD="$LEFT_UNREAD$ps (its entry in the record could not be read)"$'\n'; continue; fi
  if [[ "$FORGE_REC" -eq 1 && -z "$rb" && "$p" != .githooks/pre-push && "$p" != .claude/hooks/trunk-audit.sh ]] \
     && setlist_profile_leaves forge "$p"; then continue; fi
  if [[ "$HAVE_REC" -eq 1 && -z "$rb" ]]; then
    LEFT_NOTOURS="$LEFT_NOTOURS$ps"$'\n'
    if [[ "$FORGE_REC" -eq 1 ]] && setlist_profile_leaves forge "$p"; then NOTOURS_SURE="$NOTOURS_SURE$ps"$'\n'; continue; fi
    if [[ ! -s "$INST/$p" ]]; then LEFT_UNNAMED="$LEFT_UNNAMED$ps (empty)"$'\n'; continue; fi
    [[ "$SETLIST_REL_STATE" != none ]] || setlist_released_read "$SCRIPT_DIR/setlist-released-blobs.txt" "$INST"
    if ! cur="$(git hash-object --no-filters -- "$INST/$p" 2>/dev/null)" || [[ -z "$cur" ]]; then untold "$ps" "git could not read its bytes"; continue; fi
    __st=1; __rv="this plugin"
    [[ "$kind" != verbatim || ! -f "$ROOT/$src" ]] || ! cmp -s -- "$ROOT/$src" "$INST/$p" || __st=0
    if [[ "$__st" -ne 0 ]] && __rv="$(setlist_released_first "$p" "$cur")"; then __st=0; __rv="Setlist $__rv"; fi
    if [[ "$__st" -ne 0 ]]; then __st=0; __rv="$(setlist_released_converted "$INST" "$p")" || __st=$?; __rv="Setlist $__rv, read through the filters of this clone"; fi
    [[ "$__st" -ne 2 ]] || { untold "$ps" "git could not read it through the filters of this clone"; continue; }
    if [[ "$__st" -eq 0 ]]; then LEFT_DELIV="$LEFT_DELIV$ps (the bytes of $__rv)"$'\n'; DELIV_N=$((DELIV_N + 1))
    elif [[ "$kind" == tmpl || "$SETLIST_REL_STATE" != read ]]; then LEFT_UNNAMED="$LEFT_UNNAMED$ps"$'\n'
    else NOTOURS_SURE="$NOTOURS_SURE$ps"$'\n'; fi
    continue
  fi
  if [[ "$FORGE_SHAPE" -eq 1 && "$HAVE_REC" -eq 0 && "$kind" == tmpl && "$p" != .claude/sdd.json ]]; then LEFT_NOTOURS="$LEFT_NOTOURS$ps"$'\n'; continue; fi
  if ! cur="$(git hash-object --no-filters -- "$INST/$p" 2>/dev/null)" || [[ -z "$cur" ]]; then KEEP_REC=1; LEFT_UNREAD="$LEFT_UNREAD$ps (git could not read its bytes)"$'\n'; continue; fi
  READ_IDS="$READ_IDS$p"$'\t'"$cur"$'\n'
  __cv=1; [[ -z "$rb" || "$cur" == "$rb" ]] || { __cv=0; rec_conv "$p" "$rb" || __cv=$?; }
  [[ "$__cv" -ne 2 ]] || { unread "$ps (git could not read it through the filters of this clone)"; continue; }
  __sb=""; if [[ "$kind" == verbatim && -f "$ROOT/$src" ]]; then
    __sb="$(git hash-object --no-filters -- "$ROOT/$src" 2>/dev/null)" && [[ -n "$__sb" ]] || { unread "$ps (git could not read the bytes this plugin ships for it)"; continue; }
  fi
  if [[ -n "$rb" && "$cur" == "$rb" ]]; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps"$'\n'
  elif [[ "$__cv" -eq 0 ]]; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (read through the filters of this clone)"$'\n'
  elif [[ -n "$__sb" && "$cur" == "$__sb" ]]; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (equal to this plugin's bytes)"$'\n'
  elif [[ "$HAVE_REC" -eq 0 ]] && rv1="$(setlist_released_first "$p" "$cur")"; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (the bytes Setlist $rv1 delivered)"$'\n'
  elif [[ "$HAVE_REC" -eq 0 ]] && { __st=0; rv="$(setlist_released_converted "$INST" "$p")" || __st=$?; [[ "$__st" -ne 1 ]]; }; then
    [[ "$__st" -eq 0 ]] || { unread "$ps (git could not read it through the filters of this clone)"; continue; }
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (the bytes Setlist $rv delivered, read through the filters of this clone)"$'\n'
  elif [[ "$HAVE_REC" -eq 0 && "$kind" == tmpl ]]; then
    LEFT_NOREC="$LEFT_NOREC$ps"$'\n'
  elif [[ "$HAVE_REC" -eq 0 ]]; then
    LEFT_NOTPLUGIN="$LEFT_NOTPLUGIN$ps"$'\n'
  else
    LEFT_CHANGED="$LEFT_CHANGED$ps"$'\n'
  fi
done <<< "$CANDS"
if [[ "$DELIV_N" -gt 0 ]]; then LEFT_NOTOURS="$NOTOURS_SURE"; else LEFT_UNNAMED=""; fi
BACKUPS_RAW=""
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  for __bk in "$INST/$p".setlist-backup "$INST/$p".[0-9]*.setlist-backup; do # numbered where an earlier one stood
    if [[ -e "$__bk" || -L "$__bk" ]]; then __bk="${__bk#"$INST"/}"; BACKUPS_RAW="$BACKUPS_RAW$__bk"$'\n'; BACKUPS="$BACKUPS$(shown "$__bk")"$'\n'; fi
  done
done <<< "$CANDS"
for __d in .githooks .claude; do
  if [[ -d "$INST/$__d" && ! -L "$INST/$__d" ]]; then
    __bks=(); __rc=""
    while IFS= read -r -d '' p; do case "$p" in @rc=*) __rc="${p#@rc=}" ;; *) [[ -z "$p" ]] || __bks+=("$p") ;; esac; done \
      < <(cd "$INST" && { find "./$__d" -name '*.setlist-backup' -print0 2>/dev/null; printf '@rc=%s\0' "$?"; })
    [[ "$__rc" == 0 ]] || unread "$__d/ (find could not list all its backups, so the list above may be short)"
    if [[ "${#__bks[@]}" -gt 1 ]]; then
      __srt=(); __rc=""
      while IFS= read -r -d '' p; do case "$p" in @rc=*) __rc="${p#@rc=}" ;; *) __srt+=("$p") ;; esac; done \
        < <(printf '%s\0' "${__bks[@]}" | LC_ALL=C sort -z 2>/dev/null; printf '@rc=%s\0' "$?")
      [[ "$__rc" != 0 || "${#__srt[@]}" -ne "${#__bks[@]}" ]] || __bks=("${__srt[@]}")
    fi
    for p in ${__bks[@]+"${__bks[@]}"}; do
      p="${p#./}"
      nl_has "$BACKUPS_RAW" "$p" || { BACKUPS_RAW="$BACKUPS_RAW$p"$'\n'; BACKUPS="$BACKUPS$(shown "$p")"$'\n'; }
    done
  fi
done
[[ -z "$UNSAFE" ]] || die_list "[ST-PATH-UNSAFE] refusing, because a path this would touch is not safely inside %t:" "remove the symlink each listed path names, then run /setlist-sdd:remove again."

cpl_read() {
CPL_TREE=""
for __hd in .githooks .claude/hooks; do
  [[ -d "$INST/$__hd" && ! -L "$INST/$__hd" ]] || continue
  __seen=0; for __f in "$INST/$__hd"/* "$INST/$__hd"/.*; do if [[ ( -e "$__f" || -L "$__f" ) && ! -d "$__f" ]]; then __seen=$((__seen + 1)); fi; done
  __named=0; __rc=""
  while IFS= read -r -d '' __f; do
    case "$__f" in @rc=*) __rc="${__f#@rc=}"; continue ;; esac
    __r="${__f#"$INST"/}"
    [[ "${__r#"$__hd"/}" == */* ]] || __named=$((__named + 1))
    case "$__r" in *.setlist-backup) continue ;; esac
    __how="read"
    if ctrl_in "$__r"; then __r="$__hd/(a file whose name carries a control character)"; __how=any
    elif dest_row "$__r"; then continue
    elif [[ -L "$__f" || ! -f "$__f" || ! -r "$__f" ]]; then __how=any; fi
    for __pt in .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/sdd.json; do
      [[ "$__r" != "$__pt" ]] && CPL_TREE="$CPL_TREE$__r"$'\t'"$__pt"$'\t'"$__how"$'\n'
    done
  done < <(find "$INST/$__hd" -mindepth 1 ! -type d -print0 2>/dev/null; printf '@rc=%s\0' "$?")
  if [[ "$__rc" != 0 || "$__named" -lt "$__seen" ]]; then
    unread "$__hd/ (find could not list all its files, so what they may run stays)"
    for __pt in .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/sdd.json; do
      CPL_TREE="$CPL_TREE$__hd/(a file this could not list)"$'\t'"$__pt"$'\t'any$'\n'
    done
  fi
done
}
cpl_read
keep_partners() { # keep_partners: takes out of REMOVE each file that one staying still runs, and says so in LEFT_RUN
local k partner how __st __rw __a __b CPL_MOVED=1
while [[ "$CPL_MOVED" -eq 1 ]]; do
CPL_MOVED=0
while IFS=$'\t' read -r k partner how; do
  [[ -n "$k" ]] || continue
  nl_has "$REMOVE" "$partner" || continue
  nl_has "$REMOVE" "$k" && continue
  if [[ "$how" == any ]]; then :
  else
    [[ -f "$INST/$k" ]] || continue
    __st=0; grep -qF -- "${partner##*/}" "$INST/$k" 2>/dev/null || __st=$?
    [[ "$__st" -ne 1 ]] || continue
    [[ "$__st" -eq 0 ]] || unread "$(shown_path "$k") (grep could not read it, so what it may run stays)"
  fi
  __rw=""; while IFS= read -r __a && IFS= read -r __b <&3; do [[ -z "$__a" || "$__a" == "$partner" ]] || __rw="$__rw$__b"$'\n'; done <<< "$REMOVE" 3<<< "$REMOVE_WHY"
  REMOVE_WHY="$__rw"; nl_drop "$REMOVE" "$partner"; REMOVE="$NL_DROPPED"
  nl_has "$LEFT_RUN" "$partner (still run by $k, which stays)" || LEFT_RUN="$LEFT_RUN$partner (still run by $k, which stays)"$'\n'
  CPL_MOVED=1
done <<< "$COUPLINGS$CPL_TREE"
done
}
keep_partners

RMDIRS=""; RMDIRS_SHOWN=""; LEFT_WORK=""; LEFT_WORK_RAW=""
DIRC=""
if [[ "$HAVE_REC" -eq 1 ]]; then
  __st=0; jq -e '.dirs | type == "array"' "$INST/$REC" >/dev/null 2>&1 || __st=$?
  if [[ "$__st" -eq 0 ]]; then
    while IFS= read -r -d '' d; do
      [[ -n "$d" ]] || continue
      WHY="$(path_unsafe "$d/x")"
      if [[ -n "$WHY" ]]; then UNSAFE="$UNSAFE$(shown_path "$d"): $WHY"$'\n'; continue; fi
      case $'\n'"$CANDS"$'\n'"$REC_GITKEEPS" in *$'\n'"$d"/*) ;; *) IGNORED="$IGNORED$(shown "$d/")"$'\n'; continue ;; esac
      DIRC="$DIRC$d"$'\n'
    done < <(jq -j '(.dirs[] | strings | (., "\u0000")), "@end@"' "$INST/$REC" 2>/dev/null)
    [[ "$d" == @end@ ]] || __st=2
  fi
  [[ "$__st" -eq 0 ]] || unread "$REC (its list of directories; no directory it names is removed)"
fi
REC_GOES=0; [[ "$HAVE_REC" -eq 0 || -z "${REMOVE//$'\n'/}" ]] || REC_GOES=1
if [[ "$HAVE_REC" -eq 1 && "$REC_GOES" -eq 0 && "$KEEP_REC" -eq 0 && -f "$INST/.claude/sdd.json" ]] && [[ -n "$(rec_blob .claude/sdd.json 2>/dev/null)" ]]; then
  REC_GOES=1
  while IFS= read -r p; do
    [[ -n "$p" && "$p" != .claude/sdd.json ]] && [[ -e "$INST/$p" || -L "$INST/$p" ]] || continue
    ! dest_row "$p" || [[ "${DEST_ROW%%$'\t'*}" != keep ]] || continue # the status record always stays
    __b="$(rec_blob "$p" 2>/dev/null)" && [[ -z "$__b" ]] || { REC_GOES=0; break; }
  done <<< "$CANDS"
fi
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  pdir "$p"; d="$PDIR"
  while [[ "$d" != . && -n "$d" ]]; do
    case "$d" in specs|specs/*|.git|.git/*) break ;; esac
    DIRC="$DIRC$d"$'\n'; pdir "$d"; d="$PDIR"
  done
done <<< "$REMOVE"
GOING="$REMOVE$SETLIST_RUN_NOTE"$'\n'; [[ "$REC_GOES" -eq 0 ]] || GOING="$GOING$REC"$'\n'
__dl=""; __dmax=0
while IFS= read -r d; do
  [[ -n "$d" ]] && ! nl_has "$__dl" "$d" || continue
  __dl="$__dl$d"$'\n'; __x="${d//[!\/]/}"; [[ "${#__x}" -lt "$__dmax" ]] || __dmax="${#__x}"
done <<< "$DIRC"
DIRS_DEEP=""
while [[ "$__dmax" -ge 0 ]]; do
  while IFS= read -r d; do [[ -n "$d" ]] || continue; __x="${d//[!\/]/}"; [[ "${#__x}" -ne "$__dmax" ]] || DIRS_DEEP="$DIRS_DEEP$d"$'\n'; done <<< "$__dl"
  __dmax=$((__dmax - 1))
done
while IFS= read -r d; do
  [[ -n "$d" ]] || continue
  case "$d" in specs|specs/*|.git|.git/*) continue ;; esac
  [[ -d "$INST/$d" && ! -L "$INST/$d" ]] || continue
  if [[ ! -r "$INST/$d" || ! -x "$INST/$d" ]]; then unread "$(shown_path "$d/")"; continue; fi
  left=0
  __n=0; __rc=""; __seen=0
  for __f in "$INST/$d"/* "$INST/$d"/.*; do case "${__f##*/}" in .|..) continue ;; esac; [[ ! -e "$__f" && ! -L "$__f" ]] || __seen=$((__seen + 1)); done
  while IFS= read -r -d '' e; do
    case "$e" in @rc=*) __rc="${e#@rc=}"; continue ;; esac
    __n=$((__n + 1)); e="${e##*/}"
    [[ -n "$e" && "$left" -eq 0 ]] || continue
    case "$e" in *$'\n'*) left=1; continue ;; esac
    nl_has "$GOING" "$d/$e" || nl_has "$RMDIRS" "$d/$e" || left=1
  done < <(find "$INST/$d" -mindepth 1 -maxdepth 1 -print0 2>/dev/null; printf '@rc=%s\0' "$?")
  if [[ "$left" -eq 0 && ( "$__rc" != 0 || "$__n" -lt "$__seen" ) ]]; then unread "$(shown_path "$d/") (find could not list all its entries, so it is not removed)"; continue; fi
  if [[ "$left" -eq 0 ]]; then RMDIRS="$RMDIRS$d"$'\n'; RMDIRS_SHOWN="$RMDIRS_SHOWN$(shown_path "$d")"$'\n'
  elif [[ "$d" != specs ]]; then LEFT_WORK="$LEFT_WORK$(shown_path "$d/")"$'\n'; LEFT_WORK_RAW="$LEFT_WORK_RAW$d"$'\n'; fi
done <<< "$DIRS_DEEP"
[[ -z "$UNSAFE" ]] || die_list "[ST-PATH-UNSAFE] refusing, because a directory this would touch is not safely inside %t:" "remove the symlink each listed directory names, then run /setlist-sdd:remove again."

SETTINGS=""
ROW_SEP=$'\037'
REC_NONE="none: this instance has no record (stamped before 2.16.0, or the record was taken out)"; REC_WRITER=0
if [[ "$HAVE_REC" -eq 0 ]]; then
  __v="$(jq -r '.plugin.version | strings' "$INST/.claude/sdd.json" 2>/dev/null | head -n 1)" || __v="" # fail-open-ok: an unread version prints the neutral line
  if [[ "$__v" =~ ^([0-9]+)[.]([0-9]+)[.]([0-9]+)$ ]] && (( BASH_REMATCH[1] > 2 || (BASH_REMATCH[1] == 2 && BASH_REMATCH[2] >= 16) )); then
    REC_WRITER=1
    REC_NONE="none, while .claude/sdd.json records plugin $__v, which writes one at the stamp: this instance was stamped before 2.16.0 and refreshed since, an earlier remove took it, or it was taken out by hand"
  fi
fi
REPO_TOP=0; LINKED=0
NONE_WHY="none touched: $(shown "$INST") is not the top of its own git repository (or is a linked worktree)"
__in=0; git -C "$INST" rev-parse --is-inside-work-tree >/dev/null 2>&1 || __in=$?
if [[ -e "$INST/.git" && "$__in" -ne 0 ]]; then
  NONE_WHY="none touched: git could not read the repository at $(shown "$INST") (git rev-parse failed), so no setting is read"
elif [[ "$__in" -eq 0 ]]; then
  __top="$(git -C "$INST" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: empty mismatches and no setting is touched
  __gd="$(git -C "$INST" rev-parse --git-dir 2>/dev/null || true)"        # fail-open-ok: as above
  __gc="$(git -C "$INST" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: as above
  if [[ -n "$__top" && "$__top" -ef "$INST" && "$__gd" == "$__gc" ]]; then REPO_TOP=1
  elif [[ -n "$__top" && "$__top" -ef "$INST" && -n "$__gd" && -n "$__gc" ]]; then LINKED=1
  elif [[ -z "$__top" || -z "$__gd" || -z "$__gc" ]]; then NONE_WHY="none touched: git could not read the repository at $(shown "$INST") (git rev-parse failed), so no setting is read"; fi
fi
[[ "$NONE_WHY" != *"git rev-parse failed"* ]] || KEEP_REC=1 # a setting nobody read is left, and so is what a later run reads it by
AREC=""
if [[ "$REPO_TOP" -eq 1 && -f "$INST/.git/setlist/audit-record" && ! -L "$INST/.git/setlist" && ! -L "$INST/.git/setlist/audit-record" ]]; then AREC=".git/setlist/audit-record"; fi
SREC=""
if [[ "$REPO_TOP" -eq 1 && -f "$INST/.git/setlist-served-model" && ! -L "$INST/.git/setlist-served-model" ]]; then SREC=".git/setlist-served-model"; fi
CHAIN=""; CHAIN_UNREAD=0
chain_read() { # chain_read -> CHAIN and CHAIN_UNREAD, as .claude/sdd.json holds the chain now
  local c
  CHAIN=""; CHAIN_UNREAD=0
  [[ -f "$INST/.claude/sdd.json" ]] || return 0
  c="$(jq -r '(if (.hooks_chain | type) == "string" then "s" + .hooks_chain else "n" end) + "|"' "$INST/.claude/sdd.json" 2>/dev/null)" && [[ "$c" == [sn]*"|" ]] || CHAIN_UNREAD=1
  [[ "$CHAIN_UNREAD" -eq 1 || "$c" != s* ]] || { CHAIN="${c#s}"; CHAIN="${CHAIN%|}"; }
}
chain_read
cfg_z() { local r=0; set +e; slh_git_z "$INST" config --local -z --get "$1"; r=$?; set -e; [[ "$r" -ne 0 || "${#SLH_Z[@]}" -gt 0 ]] || { SLH_Z_RC=0; SLH_Z_WHY="printed nothing"; r=2; }; return "$r"; }
HP_AS=""; HP_ST='the stamped ".githooks"'; HP_TOP="$INST"; [[ "$LINKED" -eq 0 ]] || HP_TOP="${__gc%/*}"
plan_setting() { # plan_setting <git name> <stamped value> <record key>
  local name="$1" stamped="$2" rk="$3" cur="" has=0 was="" was_val="" now st
  if cfg_z "$name"; then cur="${SLH_Z[0]-}"; has=1
  elif [[ "$SLH_Z_RC" != 1 ]]; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}could not be read (git config $SLH_Z_WHY); left as it is"$'\n'; KEEP_REC=1; return 0
  fi
  if [[ "$FORGE_SHAPE" -eq 1 || "$FORGE_REC" -eq 1 ]]; then
    now="absent from this clone's own config"; [[ "$has" -eq 0 ]] || now="$(shown "$cur")"
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $now; the forge check alone never sets it, so it is left as it is"$'\n'
    return 0
  fi
  st="the stamped $(shown "$2")"
  if [[ "$cur" != "$stamped" ]] && setlist_names_githooks "$HP_TOP" "$cur"; then
    HP_AS="$cur"; st="$(shown "$cur"), another spelling of $st"; HP_ST="$st"
  elif [[ "$has" -eq 0 || "$cur" != "$stamped" ]]; then
    if [[ "$has" -eq 0 ]]; then
      now="it was unset after the stamp, or never set in this clone"; [[ "$REC_WRITER" -eq 0 ]] || now="$now (an earlier remove unsets it where this clone recorded it)"
      SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is absent, not the stamped $(shown "$stamped"): $now, or a stamp or a grow stopped before it set it; left as it is"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $(shown "$cur"), not the stamped $(shown "$stamped"), so something else wrote it after the stamp; left as it is"$'\n'
    fi
    return 0
  fi
  if cfg_z "setlist-stamp.${rk}Set"; then was=none
    if [[ "${SLH_Z[0]}" != true ]]; then :; elif cfg_z "setlist-stamp.$rk"; then was=value; was_val="${SLH_Z[0]}"; elif [[ "$SLH_Z_RC" != 1 ]]; then was=unread; fi
  elif [[ "$SLH_Z_RC" != 1 ]]; then was=unread; fi
  if [[ "$was" == unread ]]; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and the value this clone recorded from before the stamp could not be read (git config $SLH_Z_WHY); left. To unset it: git config --local --unset $name"$'\n'
    KEEP_REC=1; return 0
  fi
  if [[ -n "$was" ]]; then
    if [[ "$was" == value ]]; then
      if ctrl_in "$was_val"; then
        SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and the value this clone recorded from before the stamp, $(shown "$was_val"), carries a control character, so it is not a value this script writes; left. To unset it: git config --local --unset $name"$'\n'
        return 0
      fi
      if nl_has "$RMDIRS" .githooks && setlist_names_githooks "$HP_TOP" "$was_val"; then
        SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset: its value before the stamp, $(shown "$was_val"), is .githooks, removed here"$'\n'; return 0
      fi
      SETTINGS="$SETTINGS$name${ROW_SEP}restore${ROW_SEP}$was_val${ROW_SEP}restored to $(shown "$was_val"), its value before the stamp (recorded in this clone)"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset, as it was before the stamp (recorded in this clone)"$'\n'
    fi
  elif [[ "$name" == core.hooksPath && "$CHAIN_UNREAD" -eq 1 ]]; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and \"hooks_chain\" in .claude/sdd.json could not be read, so whether a chained layer runs before it is unknown; left as it is"$'\n'
    KEEP_REC=1
  elif [[ "$name" == core.hooksPath && -n "$CHAIN" ]] && ctrl_in "$CHAIN"; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and \"hooks_chain\" in .claude/sdd.json, $(shown "$CHAIN"), carries a control character, so it is not a value this script writes; left. To unset it: git config --local --unset $name"$'\n'
  elif [[ "$name" == core.hooksPath && -n "$CHAIN" ]]; then
    if [[ "$CHAIN" == '$GIT_DIR/hooks' ]]; then
      SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset, so git runs the chained layer in .git/hooks again (\"hooks_chain\" in .claude/sdd.json)"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}restore${ROW_SEP}$CHAIN${ROW_SEP}restored to $(shown "$CHAIN"), the chained layer (\"hooks_chain\" in .claude/sdd.json)"$'\n'
    fi
  else
    now="is $st, and what it was before the stamp cannot be known here: this clone has no record of it (the stamp predates 2.16.0, /scaffold or you wrote it, or this is another clone); left. To unset it: git config --local --unset $name"
    if [[ "$name" == core.hooksPath && -n "$GH_KEPT" ]]; then
      now="is $st, and what it was before the stamp cannot be known here: this clone has no record of it; left. A Setlist hook stays in .githooks ($GH_KEPT, named above), so git keeps running it in this clone, and it audits the commit of this removal as work on the trunk: unset the setting before you commit the removal: git config --local --unset core.hooksPath"
    fi
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}$now"$'\n'
  fi
}
GH_KEPT=""
for __h in pre-commit pre-merge-commit pre-push; do
  __f="$INST/.githooks/$__h"
  [[ -e "$__f" || -L "$__f" ]] || continue
  nl_has "$REMOVE" ".githooks/$__h" && continue
  __st=0; [[ -L "$__f" || ! -f "$__f" || ! -r "$__f" ]] || { grep -q -e 'setlist-hook-lib.sh' -e 'setlist pre-push' "$__f" 2>/dev/null || __st=$?; }
  if [[ "$__st" -ne 1 ]]; then # a grep that could not read it reads it as a Setlist hook
    GH_KEPT="${GH_KEPT:+$GH_KEPT, }.githooks/$__h"
  fi
done
if [[ "$REPO_TOP" -eq 1 || "$LINKED" -eq 1 ]]; then
  plan_setting core.hooksPath .githooks hooksPath
  plan_setting merge.ff false mergeFf
fi
if [[ "$LINKED" -eq 1 ]]; then
  __lw=""
  while IFS="$ROW_SEP" read -r name act val _txt; do
    [[ -n "$name" ]] || continue
    __sv="$HP_ST"; [[ "$name" == core.hooksPath ]] || __sv='the stamped "false"'
    __m="this is a linked worktree, which shares the settings of its main clone, so it is left here. Once this removal merges in the main worktree, run there:"
    case "$act" in
      clear) _txt="is $__sv; $__m git config --local --unset $name" ;;
      restore)
        if [[ "$val" =~ ^[A-Za-z0-9._/:@+=-]+$ ]]; then _txt="is $__sv; $__m git config --local $name $val"
        else _txt="is $__sv; $__m git config --local --unset $name, then set it back to $(shown "$val") by hand"; fi ;;
    esac
    __lw="$__lw$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}$_txt"$'\n'
  done <<< "$SETTINGS"
  SETTINGS="$__lw"
fi

section() { # section <heading> <newline list>
  [[ -n "${2//$'\n'/}" ]] || return 0
  local x; printf '%s\n' "$1"
  while IFS= read -r x; do [[ -z "$x" ]] || printf '  %s\n' "$x"; done <<< "$2"
}
KEPT_CFG=0
if [[ "$KEEP_REC" -eq 1 ]]; then
  if nl_has "$REMOVE" .claude/sdd.json; then
    __rw=""; while IFS= read -r __a && IFS= read -r __b <&3; do [[ -z "$__a" || "$__a" == .claude/sdd.json ]] || __rw="$__rw$__b"$'\n'; done <<< "$REMOVE" 3<<< "$REMOVE_WHY"
    REMOVE_WHY="$__rw"; nl_drop "$REMOVE" .claude/sdd.json; REMOVE="$NL_DROPPED"; KEPT_CFG=1
  fi
  REC_GOES=0; __rd=""; __rs=""
  while IFS= read -r __a && IFS= read -r __b <&3; do
    [[ -n "$__a" ]] || continue
    [[ ".claude/sdd.json" == "$__a"/* || "$REC" == "$__a"/* ]] || { __rd="$__rd$__a"$'\n'; __rs="$__rs$__b"$'\n'; }
  done <<< "$RMDIRS" 3<<< "$RMDIRS_SHOWN"
  RMDIRS="$__rd"; RMDIRS_SHOWN="$__rs"
fi
AK_REST=""; while IFS= read -r __x; do [[ -z "$__x" || "$__x" == specs/* ]] || AK_REST="$AK_REST$__x"$'\n'; done <<< "$LEFT_KEEP"
AK_SPECS=""; [[ ! -d "$INST/specs" || -L "$INST/specs" ]] || AK_SPECS="specs/"$'\n'
SET_LINES=""; while IFS="$ROW_SEP" read -r __n _ _ __t; do [[ -z "$__n" ]] || SET_LINES="$SET_LINES$__n: $__t"$'\n'; done <<< "$SETTINGS"
SET_PRINT="$SET_LINES"; [[ "$REPO_TOP" -eq 1 || "$LINKED" -eq 1 ]] || SET_PRINT="$NONE_WHY"$'\n'
FORGE_LINE=""; ! nl_has "$REMOVE" .github/workflows/setlist-forge-check.yml || FORGE_LINE='where the trunk requires the status check "setlist forge check", the pull request that removes the workflow cannot merge until that requirement is taken out of the ruleset.'
AREC_LINE=""; [[ -z "$AREC" ]] || AREC_LINE="$AREC will be removed."
SREC_LINE=""; [[ -z "$SREC" ]] || SREC_LINE="$SREC will be removed."
REC_LINE="$REC_NONE, so a file is removed only where its bytes are those a Setlist release delivered at that path, and every other file it reads is left, named."
if [[ "$HAVE_REC" -eq 1 && "$REC_GOES" -eq 1 ]]; then REC_LINE="$REC will be removed last."
elif [[ "$HAVE_REC" -eq 1 && "$KEEP_REC" -eq 1 ]]; then REC_LINE="$REC stays, because a file or a setting above could not be read; a re-run finishes."
elif [[ "$HAVE_REC" -eq 1 ]]; then REC_LINE="$REC stays: this run takes no file it names, so a later /setlist-sdd:remove reads them by it."; fi
[[ "$KEPT_CFG" -eq 0 ]] || REC_LINE="$REC_LINE .claude/sdd.json stays until a re-run reads what could not be read."
REL_LINE=""; [[ "$SETLIST_REL_STATE" != unread ]] || REL_LINE="$REL_UNREAD"
pl_heads() { # pl_heads <plan|result>: the headings, read by the printer and by the check of the plan alike
  if [[ "$1" == plan ]]; then H_W="Will remove"; H_R="The two settings, as they will be"; H_L="Will leave"; else H_W="Removed"; H_R="The two settings"; H_L="Left"; fi
  H_RM="$H_W, the bytes Setlist wrote, unchanged:"; [[ "$HAVE_REC" -eq 0 ]] || H_RM="$H_W, unchanged since the stamp:"
  H_NP="$H_L, not equal to this plugin's bytes (another release's, or yours):"; [[ "$SETLIST_REL_STATE" != read ]] || H_NP="$H_L, not the bytes of a Setlist release at that path (changed, or yours):"
  H_AK="$H_L, the status record (always kept):"
  if [[ -n "$AK_SPECS" && -n "$AK_REST" ]]; then H_AK="$H_L, the status record and specs/ (always kept):"; elif [[ -n "$AK_SPECS" ]]; then H_AK="$H_L, specs/ (always kept):"; fi
}
print_lists() { # print_lists <plan|result>
  pl_heads "$1"
  local rw="$REMOVE_WHY" rp rq
  if [[ "$1" == result ]]; then rw=""
    while IFS= read -r rp && IFS= read -r rq <&3; do [[ -z "$rp" || -e "$INST/$rp" || -L "$INST/$rp" ]] || rw="$rw$rq"$'\n'; done <<< "$REMOVE" 3<<< "$REMOVE_WHY"
  fi
  section "$H_RM" "$rw"
  if [[ "$1" == plan ]]; then section "$H_W, directories now empty:" "$RMDIRS_SHOWN"
  else section "$H_W, directories now empty:" "$RMDIRS_DONE"; fi
  section "$H_L, changed since the stamp:" "$LEFT_CHANGED"
  section "$H_NP" "$LEFT_NOTPLUGIN"
  section "$H_L, delivered by Setlist and not named in the record, so not taken:" "$LEFT_DELIV"
  section "$H_L, not named in the record, and not told from a file of yours:" "$LEFT_UNNAMED"
  section "$H_L, not written by the stamp:" "$LEFT_NOTOURS"
  section "$H_L, a path the stamp templates, with no record to tell its bytes from yours:" "$LEFT_NOREC"
  section "$H_L, still run by a file that stays:" "$LEFT_RUN"
  if [[ "$1" == plan ]]; then section "$H_L, not empty after the remove:" "$LEFT_WORK"
  else section "$H_L, not empty after the remove:" "$LEFT_WORK_AFTER"; fi
  section "$H_L, could not be read:" "$LEFT_UNREAD"
  section "$H_L, the answers the stamp read (yours to delete or keep):" "$LEFT_ANSWERS"
  section "$H_AK" "$AK_SPECS$AK_REST"
  section "$H_L, backups (bytes from before Setlist replaced a file):" "$BACKUPS"
  section "Named in the record and ignored (outside the stamp's own paths):" "$IGNORED"
  local sp="$SET_PRINT" fl="$FORGE_LINE"
  if [[ "$1" == result ]]; then sp=""
    while IFS= read -r rp; do [[ -z "$rp" || $'\n'"$FAILED" == *$'\n'"${rp%%: *}: "* ]] || sp="$sp$rp"$'\n'; done <<< "$SET_PRINT"
    [[ ! -e "$INST/.github/workflows/setlist-forge-check.yml" ]] || fl=""
  fi
  section "$H_R:" "$sp"
  section "The forge:" "$fl"
  if [[ "$1" == plan ]]; then section "The trunk audit record (a cache, rebuilt by the next push):" "$AREC_LINE"
  elif [[ -n "$AREC" && ! -e "$INST/$AREC" ]]; then section "The trunk audit record:" "$AREC removed."; fi
  if [[ "$1" == plan ]]; then section "The last served model (one line of the Stop hook):" "$SREC_LINE"
  elif [[ -n "$SREC" && ! -e "$INST/$SREC" ]]; then section "The last served model:" "$SREC removed."; fi
  if [[ "$1" == plan ]]; then section "The record:" "$REC_LINE"
  elif [[ "$HAVE_REC" -eq 0 ]]; then section "The record:" "$REC_LINE"; fi
  section "The released bytes:" "$REL_LINE"
}

PA_ROWS=""; PA_N=0; PA_WHY=""
pa_list() { # pa_list <heading> <name|line> <newline list>: each item stands under the heading, and as many lines as items
  local h="$1" x r got=0 n=0 w
  while IFS= read -r x; do
    [[ -n "$x" ]] || continue
    n=$((n + 1)); w="the line \"$x\""; [[ "$2" != name ]] || { x="$(shown_path "$x")"; w="$x"; }
    case $'\n'"$PA_ROWS" in
      *$'\n'"$h"$'\t'"$x"$'\n'*) ;;
      *$'\n'"$h"$'\t'"$x ("*) [[ "$2" == name ]] || { PA_WHY="$w is not listed under \"$h\""; return 1; } ;;
      *) PA_WHY="$w is not listed under \"$h\""; return 1 ;;
    esac
  done <<< "$3"
  while IFS= read -r r; do [[ "$r" != "$h"$'\t'* ]] || got=$((got + 1)); done <<< "$PA_ROWS"
  [[ "$got" -ne "$n" ]] || { PA_N=$((PA_N + n)); return 0; }
  PA_WHY="\"$h\" lists $got, and the remove holds $n"
  while IFS= read -r r; do
    [[ "$r" == "$h"$'\t'* ]] || continue; r="${r#"$h"$'\t'}"
    while IFS= read -r x; do
      [[ -n "$x" ]] || continue; [[ "$2" != name ]] || x="$(shown_path "$x")"
      [[ "$r" != "$x" && "$r" != "$x ("* ]] && continue
      continue 2
    done <<< "$3"
    PA_WHY="the line \"$r\" is listed under \"$h\", and the remove holds no such item ($got lines, $n items)"; break
  done <<< "$PA_ROWS"
  return 1
}
plan_agree() { # plan_agree <plan text> -> 0 when it lists what the apply takes and leaves; else PA_WHY names the first difference
  local h="" l n=0
  PA_ROWS=""; PA_N=0; PA_WHY=""
  while IFS= read -r l; do
    case "$l" in "") ;; "  "*) PA_ROWS="$PA_ROWS$h"$'\t'"${l#  }"$'\n'; n=$((n + 1)) ;; *) h="$l" ;; esac
  done <<< "$1"
  pl_heads plan
  pa_list "$H_RM" name "$REMOVE" && pa_list "$H_W, directories now empty:" line "$RMDIRS_SHOWN" \
    && pa_list "$H_L, changed since the stamp:" line "$LEFT_CHANGED" && pa_list "$H_NP" line "$LEFT_NOTPLUGIN" \
    && pa_list "$H_L, delivered by Setlist and not named in the record, so not taken:" line "$LEFT_DELIV" \
    && pa_list "$H_L, not named in the record, and not told from a file of yours:" line "$LEFT_UNNAMED" \
    && pa_list "$H_L, not written by the stamp:" line "$LEFT_NOTOURS" \
    && pa_list "$H_L, a path the stamp templates, with no record to tell its bytes from yours:" line "$LEFT_NOREC" \
    && pa_list "$H_L, still run by a file that stays:" line "$LEFT_RUN" && pa_list "$H_L, not empty after the remove:" line "$LEFT_WORK" \
    && pa_list "$H_L, could not be read:" line "$LEFT_UNREAD" && pa_list "$H_L, the answers the stamp read (yours to delete or keep):" line "$LEFT_ANSWERS" \
    && pa_list "$H_AK" line "$AK_SPECS$AK_REST" && pa_list "$H_L, backups (bytes from before Setlist replaced a file):" line "$BACKUPS" \
    && pa_list "Named in the record and ignored (outside the stamp's own paths):" line "$IGNORED" && pa_list "$H_R:" line "$SET_PRINT" \
    && pa_list "The forge:" line "$FORGE_LINE" && pa_list "The trunk audit record (a cache, rebuilt by the next push):" line "$AREC_LINE" \
    && pa_list "The last served model (one line of the Stop hook):" line "$SREC_LINE" \
    && pa_list "The record:" line "$REC_LINE" && pa_list "The released bytes:" line "$REL_LINE" || return 1
  [[ "$PA_N" -eq "$n" ]] || { PA_WHY="the plan lists $n lines, and the lists it stands for hold $PA_N"; return 1; }
}

CC_CALLS=0
while IFS=$'\t' read -r k partner; do
  [[ "$k" == .claude/settings.json ]] && nl_has "$REMOVE" "$partner" && CC_CALLS=1
done <<< "$COUPLINGS"
nl_has "$REMOVE" .claude/settings.json && CC_CALLS=1
if [[ -n "$CC_IN_INST" && "$CC_CALLS" -eq 0 ]]; then
  CC_HERE="this runs inside a Claude Code session in this instance ($CC_IN_INST), and the remove is applied from a terminal outside it"
fi
short_end() { # short_end <verb of the files>
  printf 'unstamp.sh: not complete: %s of the files Setlist delivered %s here, because %s does not name them. Next: read each one listed as delivered by Setlist, delete those you do not want, and commit.\n' "$DELIV_N" "$1" "$REC"
}
PLAN="$(print_lists plan; printf '@end@')"; PLAN="${PLAN%@end@}"
printf 'unstamp.sh: the plan for %s\n' "$(setlist_shown path "$INST")"
printf '%s' "$PLAN"
plan_agree "$PLAN" || die "[ST-PLAN-MISMATCH] refusing: the plan above does not list what the remove would take: $PA_WHY, so nothing is asked." "report this line, with the command that printed it, as a refusal issue in the Setlist repository."
if [[ "$MODE" == dry ]]; then
  [[ -z "$CC_HERE" ]] || slh_say_items 1 "Note: " "an apply would refuse here: $CC_HERE."
  if [[ "$KEEP_REC" -eq 0 && "$DELIV_N" -gt 0 ]]; then printf 'unstamp.sh: dry run; nothing has been changed.\n'; short_end "would stay"; UN_SAID=1; exit 5; fi
  if [[ "$KEEP_REC" -eq 0 ]]; then printf 'unstamp.sh: dry run; nothing has been changed.\n'; UN_SAID=1; exit 0; fi
  printf 'unstamp.sh: dry run; nothing has been changed. A file or a setting above could not be read, so the remove would not finish.\n'
  UN_SAID=1; exit 4
fi
[[ -z "$CC_HERE" ]] || die "[ST-IN-SESSION] refusing to apply: $CC_HERE." "run the command /setlist-sdd:remove gave you from a terminal outside the Claude Code session."
if [[ "$MODE" == ask ]]; then
  printf 'Type yes to unstamp %s: ' "$(setlist_shown path "$INST")"
  ANSWER=""; IFS= read -r ANSWER || true # fail-open-ok: EOF reads as no answer, which is not yes
  if [[ "$ANSWER" != yes ]]; then printf '\nunstamp.sh: not confirmed. Nothing has been changed.\n'; UN_SAID=1; exit 3; fi
fi

# shellcheck disable=SC2034  # read by the claim, in the delivery library
PLUGIN_VERSION="$(bash "$SCRIPT_DIR/plugin-version.sh" "$ROOT" 2>/dev/null)" || PLUGIN_VERSION="" # fail-open-ok: the claim names it for a reader, and nothing here decides by it
setlist_run_claim unstamp.sh "$INST" remove "" || { UN_SAID=1; exit 1; }
[[ -n "$SETLIST_RUN_HELD" || -L "$INST/.claude" || ! -w "$INST/.claude" ]] \
  || die "[ST-WRITE-FAILED] could not write .claude/setlist-run.json, the note that keeps a second run out. Nothing has been changed." "check that the disk has room and that .claude/ can be written to, then run /setlist-sdd:remove again."

FAILED=""
stays() { # stays <path>: a file of the plan that is left after all, named, with what it runs
  local rw="" a b
  FAILED="$FAILED$(shown_path "$1"): $STILL_WHY"$'\n'
  while IFS= read -r a && IFS= read -r b <&3; do [[ -z "$a" || "$a" == "$1" ]] || rw="$rw$b"$'\n'; done <<< "$REMOVE" 3<<< "$REMOVE_WHY"
  REMOVE_WHY="$rw"; nl_drop "$REMOVE" "$1"; REMOVE="$NL_DROPPED"
  keep_partners
}
while IFS= read -r p; do
  [[ -z "$p" ]] || still_ours "$p" || stays "$p"
done <<< "$REMOVE"
cpl_read; __was="$REMOVE"; keep_partners
[[ "$REMOVE" == "$__was" ]] || FAILED="${FAILED}what a hook that came or changed after the plan above was read runs: not removed, each named above as still run"$'\n'
[[ "$REC_GOES" -eq 0 ]] || still_ours "$REC" || FAILED="$FAILED$REC: $STILL_WHY"$'\n'
while IFS= read -r p; do
  [[ -n "$p" ]] && [[ -e "$INST/$p" || -L "$INST/$p" ]] || continue
  nl_has "$STOOD" "$p" || FAILED="$FAILED$(shown_path "$p"): it came after the plan above was read, so it was not removed"$'\n'
done <<< "$CANDS"
[[ "$HAVE_REC" -eq 1 || ! -e "$INST/$REC" ]] || FAILED="$FAILED$REC: it came after the plan above was read, so it was not removed"$'\n'
while IFS= read -r d; do
  [[ -n "$d" ]] || continue
  for p in "$INST/$d"/* "$INST/$d"/.*; do
    p="${p##*/}"; case "$p" in .|..) continue ;; esac
    [[ -e "$INST/$d/$p" || -L "$INST/$d/$p" ]] || continue
    nl_has "$GOING$CANDS" "$d/$p" || nl_has "$RMDIRS" "$d/$p" || FAILED="$FAILED$(shown_path "$d/$p"): it came after the plan above was read, so its directory stays"$'\n'
  done
done <<< "$RMDIRS"
SET_WAIT=0; [[ -z "$FAILED" ]] || SET_WAIT=1
while IFS="$ROW_SEP" read -r name act val txt; do
  [[ -n "$name" ]] || continue
  case "$name" in core.hooksPath|merge.ff) ;; *) FAILED="$FAILED$(shown "$name"): not a setting this script writes, refused"$'\n'; continue ;; esac
  case "$act" in restore|clear)
    if [[ "$SET_WAIT" -eq 1 ]]; then FAILED="$FAILED$name: left as it is, because what is named above was not removed; the run again reads it afresh"$'\n'; continue; fi
    __was=false; [[ "$name" != core.hooksPath ]] || __was="${HP_AS:-.githooks}"
    if ! cfg_z "$name" || [[ "${SLH_Z[0]-}" != "$__was" ]]; then FAILED="$FAILED$name: it changed, or could not be read again, after the plan above was read, so it was not written"$'\n'; continue; fi
    if [[ "$txt" == *'("hooks_chain" in .claude/sdd.json)' ]]; then
      __was="$CHAIN_UNREAD$CHAIN"; chain_read
      [[ "$CHAIN_UNREAD$CHAIN" == "$__was" ]] || { FAILED="$FAILED$name: \"hooks_chain\" in .claude/sdd.json changed after the plan above was read, so it was not written"$'\n'; continue; }
    fi ;;
  esac
  case "$act" in
    restore) if ! git -C "$INST" config --local "$name" "$val"; then FAILED="$FAILED$name: could not be written"$'\n'
             elif ! cfg_z "$name" || [[ "${SLH_Z[0]-}" != "$val" ]]; then FAILED="$FAILED$name: written, and not read back as written"$'\n'; fi ;;
    clear) if ! git -C "$INST" config --local --unset-all "$name"; then FAILED="$FAILED$name: could not be cleared"$'\n'
           elif cfg_z "$name" || [[ "$SLH_Z_RC" != 1 ]]; then FAILED="$FAILED$name: cleared, and not read back as absent"$'\n'; fi ;;
  esac
done <<< "$SETTINGS"
if [[ -n "$AREC" ]]; then
  rm -f -- "$INST/.git/setlist/audit-record" || FAILED="$FAILED.git/setlist/audit-record: could not be removed"$'\n'
  [[ ! -e "$INST/.git/setlist/audit-record" ]] || FAILED="$FAILED.git/setlist/audit-record: still present"$'\n'
  rmdir -- "$INST/.git/setlist" 2>/dev/null || true # fail-open-ok: a directory holding anything else is left, and nothing reads it
fi
if [[ -n "$SREC" ]]; then
  rm -f -- "$INST/$SREC" || FAILED="$FAILED$SREC: could not be removed"$'\n'
  [[ ! -e "$INST/$SREC" ]] || FAILED="$FAILED$SREC: still present"$'\n'
fi
TAKE="$REMOVE"
for p in .claude/hooks/forge-check.sh .claude/hooks/trunk-audit.sh .githooks/setlist-hook-lib.sh; do
  if nl_has "$TAKE" "$p"; then nl_drop "$TAKE" "$p"; TAKE="$NL_DROPPED$p"$'\n'; fi
done
CONFIG_LAST=0
while IFS= read -r p; do
  [[ -n "$p" ]] && nl_has "$REMOVE" "$p" || continue
  if [[ "$p" == .claude/sdd.json ]]; then CONFIG_LAST=1; continue; fi
  still_ours "$p" || { stays "$p"; continue; }
  rm -f -- "$INST/$p" || FAILED="$FAILED$(shown_path "$p"): could not be removed"$'\n'
  [[ ! -e "$INST/$p" ]] || FAILED="$FAILED$(shown_path "$p"): still present"$'\n'
done <<< "$TAKE"
if [[ -z "$FAILED" && "$KEEP_REC" -eq 0 && "$CONFIG_LAST" -eq 1 ]] && { [[ "$REC_GOES" -eq 0 ]] || still_ours "$REC" || { FAILED="$FAILED$REC: $STILL_WHY"$'\n'; false; }; } \
   && { still_ours .claude/sdd.json || { stays .claude/sdd.json; false; }; }; then
  rm -f -- "$INST/.claude/sdd.json" || FAILED="$FAILED.claude/sdd.json: could not be removed"$'\n'
  [[ ! -e "$INST/.claude/sdd.json" ]] || FAILED="$FAILED.claude/sdd.json: still present"$'\n'
fi
REC_GONE=0
if [[ -z "$FAILED" && "$KEEP_REC" -eq 0 && "$REC_GOES" -eq 1 ]] && { still_ours "$REC" || { FAILED="$FAILED$REC: $STILL_WHY"$'\n'; false; }; }; then
  rm -f -- "$INST/$REC" || FAILED="$FAILED$REC: could not be removed"$'\n'
  [[ -e "$INST/$REC" ]] || REC_GONE=1
fi
RMDIRS_DONE=""
while IFS= read -r d; do
  [[ -n "$d" && "$d" != .claude && -z "$FAILED" ]] || continue
  if rmdir -- "$INST/$d" 2>/dev/null && [[ ! -e "$INST/$d" && ! -L "$INST/$d" ]]; then RMDIRS_DONE="$RMDIRS_DONE$(shown_path "$d")"$'\n'; else FAILED="$FAILED$(shown_path "$d/"): not empty or not removable, left"$'\n'; fi
done <<< "$RMDIRS"
if [[ "$REPO_TOP" -eq 1 && -z "$FAILED" && "$KEEP_REC" -eq 0 ]]; then
  git -C "$INST" config --local --remove-section setlist-stamp 2>/dev/null || true # fail-open-ok: an absent section (a chained or unrecorded clone) is nothing to remove, and the read below says whether any key stays
  __ks=0; git -C "$INST" config --local --get-regexp '^setlist-stamp[.]' >/dev/null 2>&1 || __ks=$?
  [[ "$__ks" -eq 1 ]] || FAILED="${FAILED}setlist-stamp.* in the config of this clone: could not be removed"$'\n'
fi
setlist_run_drop unstamp.sh "$INST"
if [[ -z "$FAILED" ]] && nl_has "$RMDIRS" .claude; then
  if rmdir -- "$INST/.claude" 2>/dev/null && [[ ! -e "$INST/.claude" && ! -L "$INST/.claude" ]]; then RMDIRS_DONE="$RMDIRS_DONE$(shown_path .claude)"$'\n'; else FAILED="$FAILED$(shown_path .claude/): not empty or not removable, left"$'\n'; fi
fi

LEFT_WORK_AFTER=""
while IFS= read -r d; do
  [[ -n "$d" && -d "$INST/$d" && ! -L "$INST/$d" ]] && dir_holds "$INST/$d" || continue
  LEFT_WORK_AFTER="$LEFT_WORK_AFTER$(shown_path "$d/")"$'\n'
done <<< "$LEFT_WORK_RAW"
printf '\nunstamp.sh: the result for %s\n' "$(setlist_shown path "$INST")"
print_lists result
if [[ "$REPO_TOP" -eq 1 && ! -e "$INST/.githooks" ]] && cfg_z core.hooksPath && [[ "${SLH_Z[0]-}" == "${HP_AS:-.githooks}" ]]; then # fail-open-ok: an unset or unreadable setting prints nothing, which names no dangling path
  printf 'Note:\n  core.hooksPath still names .githooks, which this run removed, so git runs no hook in this clone. To unset it: git config --local --unset core.hooksPath\n'
fi
if [[ "$HAVE_REC" -eq 1 ]]; then
  if [[ "$REC_GONE" -eq 1 ]]; then printf 'The record:\n  %s removed.\n' "$REC"
  elif [[ -z "$FAILED" && "$KEEP_REC" -eq 0 ]]; then printf 'The record:\n  %s kept: this run took no file it names, so a later /setlist-sdd:remove reads them by it.\n' "$REC"
  else printf 'The record:\n  %s kept, because %s; a re-run finishes.\n' "$REC" "$([[ -n "$FAILED" ]] && echo 'a file or a step is named under Failed below' || echo 'a file above could not be read')"; fi
fi
if [[ -n "$FAILED" ]]; then
  section "Failed:" "$FAILED"
  UN_SAID=1; exit 4
fi
if [[ "$KEEP_REC" -ne 0 ]]; then
  __find=0; __other=0
  while IFS= read -r p; do case "$p" in "") ;; *" (find could not list all its "*|*/|*/\") __find=1 ;; *) __other=1 ;; esac; done <<< "$LEFT_UNREAD"
  [[ "$SET_PRINT" != *"could not"* ]] || __other=1
  __try="git --version and jq --version here"
  if [[ "$__find" -eq 1 && "$__other" -eq 0 ]]; then __try="find . -maxdepth 0 here (it prints .), and where it does, give yourself read access to the directory named above and to each one in it"
  elif [[ "$__find" -eq 1 ]]; then __try="git --version, jq --version and find . -maxdepth 0 here"; fi
  printf 'unstamp.sh: not finished: a file or a setting above could not be read, so it, .claude/sdd.json and the record stay. Run %s, then run /setlist-sdd:remove again.\n' "$__try"
  UN_SAID=1; exit 4
fi
if [[ "$DELIV_N" -gt 0 ]]; then
  short_end stay; UN_SAID=1; exit 5
fi
printf 'unstamp.sh: done. Nothing was committed: review the working tree (git status) and commit the removal yourself.\n'
UN_SAID=1
