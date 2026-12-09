#!/usr/bin/env bash
# Session-versus-plugin skew: is the plugin tree this session is bound to the
# newest one present in the plugin cache?
#
# Usage: plugin-skew.sh [tree-dir]     (default: the tree this script lives in)
#
# Why this exists (backlog item 21, second field occurrence). A session binds
# its plugin tree at session start, and the cache keeps every installed version
# side by side as <cache>/<marketplace>/<plugin>/<version>/. After a marketplace
# update, a session opened before it stays on the old tree and reports that
# version as it is, having no way to know a newer one arrived. In the field that
# session read the OLD upgrade instructions and would have refreshed an instance
# from the OLD hook bytes while reporting an upgrade. The document that would
# have warned about the situation was itself the stale thing.
#
# Exit codes, and the deliberate asymmetry between them:
#   0  no skew: sibling trees were found and none is newer than this one.
#   1  SKEW: a newer tree is demonstrably present. Callers refuse on this.
#   2  unverified: no sibling trees to compare against. A local checkout and a
#      single-version cache both look like this, so this is the normal state
#      outside the cache and callers must NOT refuse on it, only report it.
#      Refusing here would make the plugin unusable from a working checkout,
#      which is how a safety check turns into a habit of bypassing safety
#      checks. The refusal that protects the instance is the DIRECTION check in
#      refresh-instance.sh, which does refuse when undeterminable.
#
# No check here can prove the marketplace holds nothing newer; the true claim
# is about the trees present locally, and the output says only that.

set -u

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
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
# reported as UNVERIFIED (exit 2), which callers must not treat as clean.
CURRENT="$(bash "$VER_TOOL" "$TREE" 2>/dev/null || true)"
# fail-open-ok: same, handled by the emptiness check below.
NAME="$(bash "$VER_TOOL" --name "$TREE" 2>/dev/null || true)"
if [[ -z "$CURRENT" || -z "$NAME" ]]; then
  printf 'Plugin name or version undeterminable at %s, so session skew cannot be evaluated. Say so before refreshing anything.\n' "$TREE"
  exit 2
fi

# Sibling trees: the cache lays versions out beside each other under the
# plugin directory. A neighbour counts only if it declares the SAME plugin
# name: run from a working checkout, the neighbours are unrelated repositories,
# and comparing their versions produced a confident false SKEW the first time
# this script was pointed at one.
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
  # of this same plugin, and skipping it is the conservative reading.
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

# Coverage before result (backlog item 19): a check that compared against
# nothing must never read as a clean bill of health.
if [[ "$EXAMINED" -eq 0 ]]; then
  printf 'Plugin %s (%s), from %s.\n' "$CURRENT" "$NAME" "$TREE"
  printf 'No other %s trees sit beside it, so this check cannot prove the session is on the newest available plugin (a working checkout and a single-version cache both look like this). Unverified, not clean.\n' "$NAME"
  exit 2
fi

if [[ "$NEWEST_PATH" != "$TREE" ]]; then
  printf 'SKEW: this session is bound to plugin %s, from %s, but the plugin cache also holds %s, at %s.\n' \
    "$CURRENT" "$TREE" "$NEWEST" "$NEWEST_PATH"
  printf 'A session binds its plugin tree at session start, and /reload-plugins rebinds only the session that runs it, so this session cannot act on %s: its skills, templates, and hook bytes are all the %s ones. Restart the session before refreshing or upgrading anything.\n' \
    "$NEWEST" "$CURRENT"
  exit 1
fi

printf 'Plugin %s, from %s. Newest of the %d tree(s) present in the plugin cache, so no session skew.\n' \
  "$CURRENT" "$TREE" "$((EXAMINED + 1))"
if [[ "$UNREADABLE" -gt 0 ]]; then
  printf 'Note: %d neighbouring tree(s) declared no readable version and were not compared.\n' "$UNREADABLE"
fi
exit 0
