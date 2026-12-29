#!/usr/bin/env bash
set -u

__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
if [ "$(type -t slh_say)" != function ]; then
  printf '%s\n' "session-hooks.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so the settings files were not read." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2
  exit 2
fi
die() { slh_say 2 "session-hooks.sh" "%t Next: %t" "$1" "$2"; exit 2; } # die <message> <next>
MANAGED=""; WORD=0; SERVED=0; ROOT_DIR=""; BAD_ARGS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --managed-file) if [ $# -ge 2 ]; then MANAGED="$2"; shift; else BAD_ARGS=1; fi ;;
    --word) WORD=1 ;;
    --served) SERVED=1 ;;
    -*) BAD_ARGS=1 ;;
    *) [ -z "$ROOT_DIR" ] || BAD_ARGS=1; ROOT_DIR="$1" ;;
  esac
  shift
done
if [ "$BAD_ARGS" -eq 1 ] || [ -z "$ROOT_DIR" ]; then die "[ST-USAGE] this script takes one instance directory and the options its header names." "run session-hooks.sh <instance-dir>, or session-hooks.sh --served <instance-dir>."; fi
[ -d "$ROOT_DIR" ] || die "[ST-ARG-NOT-FOUND] not a directory: $ROOT_DIR" "run the same command again with the directory of the instance."
ROOT_DIR="$(cd "$ROOT_DIR" && pwd -P)" || die "[ST-ARG-NOT-FOUND] the directory named could not be entered." "run the same command again with the directory of the instance."

if [ "$SERVED" -eq 1 ]; then
  rec="$(git -C "$ROOT_DIR" rev-parse --absolute-git-dir 2>/dev/null)/setlist-served-model" # fail-open-ok: no git directory leaves a path that is no file, which reads as no record
  if [ -L "$rec" ] || ! [ -f "$rec" ]; then
    slh_say 1 "last served model" "no record in this clone. The Stop hook writes one at the end of a turn, on Claude Code 2.1.345 or later, while the session hooks run."
    exit 0
  fi
  line="$(head -c 200 "$rec" 2>/dev/null | LC_ALL=C tr '\000' '?')" || line="" # fail-open-ok: a record that cannot be read is said below
  shape='^[][A-Za-z0-9._:/@-]{1,100} [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'
  if [[ "$line" =~ $shape ]]; then
    slh_say 1 "last served model" "%t, at %t (recorded by the Stop hook, in the git directory of this clone, when a turn ended)." "${line% *}" "${line##* }"
  else
    slh_say 1 "last served model" "what stands at setlist-served-model in the git directory of this clone is not a record the Stop hook writes, so it is not shown."
  fi
  exit 0
fi

JQ_SAYS="$(printf '{"probe":"x"}' | jq -r .probe 2>/dev/null)" # fail-open-ok: an answer that is not the known one is refused on the next line
[ "${JQ_SAYS%$'\r'}" = x ] || die "[ST-NO-JQ] jq is missing or does not run, so whether a settings file turns the session hooks off was not read." "install or reinstall jq (jq --version names the failure), then run the command again."

FMT=""; ARGS=(); CAUSES=""; OFF_FMT=""; OFF_ARGS=()
STATE=""
shown() { # shown <path> -> SHOWN, the path with its middle taken out past 240 characters
  SHOWN="$1"; [ "${#1}" -le 240 ] || SHOWN="${1:0:100}...${1: -137}"
}
state_of() { # state_of <file> <key> -> STATE: absent, empty, unset, true, false, odd, notjson, notobject or unread
  STATE=absent; [ -e "$1" ] || [ -L "$1" ] || return 0
  if ! [ -f "$1" ] || ! [ -r "$1" ]; then STATE=unread; return 0; fi
  STATE="$(jq -rs --arg k "$2" 'if length == 0 then "empty" elif length != 1 or (.[0] | type) != "object" then "notobject" else .[0] | if has($k) | not then "unset" elif .[$k] == true then "true" elif .[$k] == false then "false" else "odd" end end' < "$1" 2>/dev/null)" || STATE=notjson
  STATE="${STATE%$'\r'}"; [ -n "$STATE" ] || STATE=unread
}
note() { # note <file> <key> [managed]: a file that could not be used is named in the line, whatever the verdict
  shown "$1"
  case "$STATE" in
    odd)
      if [ "${3:-}" = managed ]; then FMT="$FMT %p sets \"$2\" to a value that is neither true nor false, so that key is not counted here; what Claude Code does with it was not read."
      else FMT="$FMT %p sets \"$2\" to a value that is neither true nor false, so Claude Code skips the whole file."; fi ;;
    notjson) FMT="$FMT %p is not JSON, so Claude Code skips it." ;;
    notobject) FMT="$FMT %p is not one JSON object, so Claude Code skips it." ;;
    unread) FMT="$FMT %p could not be read." ;;
    *) return 0 ;;
  esac
  ARGS+=("$SHOWN")
}
cause() { # cause <who> <file> <words>: one more file that turns the hooks off
  shown "$2"; CAUSES="$CAUSES $1"; OFF_FMT="${OFF_FMT:+$OFF_FMT; }%p $3"; OFF_ARGS+=("$SHOWN")
}

WINDOWS=0
case "$(uname -s)" in
  Darwin) : "${MANAGED:=/Library/Application Support/ClaudeCode/managed-settings.json}" ;;
  MINGW*|MSYS*|CYGWIN*) WINDOWS=1; : "${MANAGED:=/c/Program Files/ClaudeCode/managed-settings.json}" ;;
  *) : "${MANAGED:=/etc/claude-code/managed-settings.json}" ;;
esac
M_SAYS="unset"; M_AT=""; M_ONLY="unset"; M_ONLY_AT=""
for f in "$MANAGED" "${MANAGED%.json}.d"/*.json; do
  state_of "$f" disableAllHooks; note "$f" disableAllHooks managed
  case "$STATE" in true|false) M_SAYS="$STATE"; M_AT="$f" ;; notjson|notobject|unread|absent|empty) continue ;; esac
  state_of "$f" allowManagedHooksOnly; [ "$STATE" != odd ] || note "$f" allowManagedHooksOnly managed
  case "$STATE" in true|false) M_ONLY="$STATE"; M_ONLY_AT="$f" ;; esac
done

PROJECT="$ROOT_DIR/.claude/settings.json"; LOCAL="$ROOT_DIR/.claude/settings.local.json"; TOP_LOCAL=""
main_top() { # main_top <dir> -> MAIN_TOP, the top of the main checkout that holds <dir>, or ""
  local d="$1" g c
  MAIN_TOP=""
  while [ ! -e "$d/.git" ]; do [ -n "$d" ] && [ "$d" != / ] || return 0; d="${d%/*}"; done
  MAIN_TOP="$d"; [ -f "$d/.git" ] || return 0
  IFS= read -r g < "$d/.git" || [ -n "$g" ] || return 0
  g="${g%$'\r'}"; g="${g#gitdir: }"; case "$g" in /*) ;; *) g="$d/$g" ;; esac
  [ -f "$g/commondir" ] || return 0
  IFS= read -r c < "$g/commondir" || [ -n "$c" ] || return 0
  case "$c" in /*) ;; *) c="$g/$c" ;; esac
  c="$(cd "$c" 2>/dev/null && pwd -P)" || return 0
  [ "${c##*/}" != .git ] || MAIN_TOP="${c%/.git}"
}
if [ "$WINDOWS" -eq 0 ]; then
  main_top "$ROOT_DIR"
  if [ -n "$MAIN_TOP" ] && ! [ "$MAIN_TOP" -ef "$ROOT_DIR" ] && ! [ "$MAIN_TOP" -ef "${HOME:-/}" ]; then TOP_LOCAL="$MAIN_TOP/.claude/settings.local.json"; fi
fi
L_SAYS="unset"; L_AT=""
for f in "$LOCAL" "$TOP_LOCAL"; do
  [ -n "$f" ] || continue
  state_of "$f" disableAllHooks; note "$f" disableAllHooks
  case "$STATE" in true|false) L_SAYS="$STATE"; L_AT="$f" ;; esac
done
USER_FILE="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}/settings.json"
state_of "$USER_FILE" disableAllHooks; note "$USER_FILE" disableAllHooks; U_SAYS="$STATE"
state_of "$PROJECT" disableAllHooks; note "$PROJECT" disableAllHooks; P_SAYS="$STATE"

SETS='sets "disableAllHooks": true'
[ "$M_SAYS" != true ] || cause managed "$M_AT" "$SETS"
[ "$M_ONLY" != true ] || cause managed "$M_ONLY_AT" 'sets "allowManagedHooksOnly": true'
if [ "$M_SAYS" != false ]; then
  [ "$L_SAYS" != true ] || cause local "$L_AT" "$SETS"
  if [ "$L_SAYS" != false ]; then
    [ "$U_SAYS" != true ] || cause user "$USER_FILE" "$SETS"
    [ "$P_SAYS" != true ] || cause project "$PROJECT" "$SETS"
  fi
fi
case "$P_SAYS" in
  absent) cause unloaded "$PROJECT" "is not there, and the hooks are wired in it" ;;
  empty) cause unloaded "$PROJECT" "is empty, and the hooks are wired in it" ;;
  odd|notjson|notobject|unread) cause unloaded "$PROJECT" "is a file Claude Code does not load, and the hooks are wired in it" ;;
esac

if [ -z "$CAUSES" ]; then
  [ "$WORD" -eq 0 ] || printf 'on\n'
  if [ "$WORD" -eq 0 ] || [ -n "$FMT" ]; then slh_say 1 "session hooks" "no settings file this check can read turns them off.$FMT" ${ARGS[@]+"${ARGS[@]}"}; fi
  exit 0
fi
[ "$WORD" -eq 0 ] || slh_say_items 1 "" "off$CAUSES"
slh_say 1 "session hooks" "[ST-SESSION-HOOKS-OFF] none of the four Setlist session hooks runs in this clone on this machine: $OFF_FMT. The git hooks are unaffected.$FMT Next: take the key out of each file named, restore the file where it is missing or empty, or repair it where Claude Code skips it (a managed file is changed by whoever manages this machine); where your own settings file is meant to keep the key, set \"disableAllHooks\": false in .claude/settings.local.json at the top of this repository; then start a new session." "${OFF_ARGS[@]}" ${ARGS[@]+"${ARGS[@]}"}
exit 1
