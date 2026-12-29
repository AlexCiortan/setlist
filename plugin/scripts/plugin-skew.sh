#!/usr/bin/env bash

set -u

__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "plugin-skew.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "plugin-skew.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 2
}

VER_TOOL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/plugin-version.sh"

if [[ $# -ge 1 ]]; then
  TREE="$1"
else
  TREE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

if [[ ! -d "$TREE" ]]; then
  die "[ST-ARG-NOT-FOUND] not a directory: $TREE" "run the same command again with the plugin tree's directory, or with no argument for the tree it ships in."
fi
TREE="$(cd "$TREE" && pwd)"

# fail-open-ok: an undeterminable version is checked immediately below and
CURRENT="$(bash "$VER_TOOL" "$TREE" 2>/dev/null || true)"
# fail-open-ok: same, handled by the emptiness check below.
NAME="$(bash "$VER_TOOL" --name "$TREE" 2>/dev/null || true)"
if [[ -z "$CURRENT" || -z "$NAME" ]]; then
  printf 'Plugin name or version undeterminable at %s, so session skew cannot be evaluated. Say so before refreshing anything.\n' "$TREE"
  exit 2
fi

PARENT="$(dirname "$TREE")"
EXAMINED=0
NEWEST="$CURRENT"
NEWEST_PATH="$TREE"
UNREADABLE=0

for candidate in "$PARENT"/*; do
  [[ -d "$candidate" ]] || continue
  [[ -f "$candidate/.claude-plugin/plugin.json" ]] || continue
  candidate="$(cd "$candidate" && pwd)"
  [[ "$candidate" == "$TREE" ]] && continue
  # fail-open-ok: an unreadable neighbour cannot be shown to be a NEWER tree
  [[ "$(bash "$VER_TOOL" --name "$candidate" 2>/dev/null || true)" == "$NAME" ]] || continue
  EXAMINED=$((EXAMINED + 1))
  # fail-open-ok: same; an unparseable candidate cannot outrank this tree.
  found="$(bash "$VER_TOOL" "$candidate" 2>/dev/null || true)"
  if [[ -z "$found" ]]; then
    UNREADABLE=$((UNREADABLE + 1))
    continue
  fi
  if [[ "$(bash "$VER_TOOL" --compare "$found" "$NEWEST" 2>/dev/null)" == "newer" ]]; then
    NEWEST="$found"
    NEWEST_PATH="$candidate"
  fi
done

FORMER_NOTE=""
if [[ "$(basename "$PARENT")" == "$NAME" ]]; then
  for former in setlist sdd-framework sdd; do
    [[ "$former" != "$NAME" ]] || continue
    held=""
    for candidate in "$(dirname "$PARENT")/$former"/*; do
      [[ -f "$candidate/.claude-plugin/plugin.json" ]] || continue
      # fail-open-ok: a manifest that cannot be read declares no name, and the tree is then not named here
      [[ "$(bash "$VER_TOOL" --name "$candidate" 2>/dev/null || true)" == "$former" ]] || continue
      # fail-open-ok: a tree with no readable version is still named, without one
      found="$(bash "$VER_TOOL" "$candidate" 2>/dev/null || true)"
      held="$held${held:+, }${found:-no readable version}"
    done
    [[ -z "$held" ]] || FORMER_NOTE="${FORMER_NOTE}Note: the plugin cache still holds this plugin under its former name $former ($held), at $(dirname "$PARENT")/$former. It was not compared."$'\n'
  done
fi

if [[ "$EXAMINED" -eq 0 ]]; then
  printf 'Plugin %s (%s), from %s.\n' "$CURRENT" "$NAME" "$TREE"
  printf 'No other %s trees sit beside it, so this check cannot prove the session is on the newest available plugin (a working checkout and a single-version cache both look like this). Unverified, not clean.\n' "$NAME"
  printf '%s' "$FORMER_NOTE"
  exit 2
fi

if [[ "$NEWEST_PATH" != "$TREE" ]]; then
  printf 'SKEW: this session is bound to plugin %s, from %s, but the plugin cache also holds %s, at %s.\n' \
    "$CURRENT" "$TREE" "$NEWEST" "$NEWEST_PATH"
  printf 'A session binds its plugin tree at session start, and /reload-plugins rebinds only the session that runs it, so this session cannot act on %s: its skills, templates, and hook bytes are all the %s ones. Restart the session before refreshing or upgrading anything.\n' \
    "$NEWEST" "$CURRENT"
  printf '%s' "$FORMER_NOTE"
  exit 1
fi

printf 'Plugin %s, from %s. Newest of the %d tree(s) present in the plugin cache, so no session skew.\n' \
  "$CURRENT" "$TREE" "$((EXAMINED + 1))"
if [[ "$UNREADABLE" -gt 0 ]]; then
  printf 'Note: %d neighbouring tree(s) declared no readable version and were not compared.\n' "$UNREADABLE"
fi
printf '%s' "$FORMER_NOTE"
exit 0
