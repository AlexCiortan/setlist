#!/usr/bin/env bash
# The plugin version, read live from the manifest of a plugin tree, plus the ordered
# comparison every version-aware caller needs. One file owns version semantics
# so stamp.sh, refresh-instance.sh, and plugin-skew.sh cannot drift apart.
#
# Usage:
#   plugin-version.sh [tree-dir]        print the version of that plugin tree
#                                       (default: the tree this script lives in)
#   plugin-version.sh --name [tree-dir] print the plugin name that tree declares
#   plugin-version.sh --compare A B     print newer | older | same, comparing A to B
#
# Exit 0 on a determined answer, 1 on anything undeterminable, with the reason
# on stderr. Callers must treat exit 1 as "refuse", never as "assume equal":
# every downgrade this file exists to prevent looks exactly like an unknown
# version to the code above it.
#
# No jq. This reads the manifest of the plugin itself, a file the plugin controls and
# always ships pretty-printed, so a line-anchored extraction is sufficient and
# keeps the stamp free of runtime dependencies. If the manifest is ever shaped
# so the extraction cannot see the field, the answer is undeterminable and this
# script says so rather than returning an empty string that reads as a version.

set -u

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "plugin-version.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "plugin-version.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 1
}

# A plain SemVer triple, optionally with a prerelease or build suffix that the
# comparison below ignores. Anything else is undeterminable.
valid() { # valid <string>
  case "$1" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) return 1 ;;
  esac
  printf '%s' "$1" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+([.+-].*)?$'
}

# Compare the numeric triples. Pure shell arithmetic: `sort -V` is GNU-only in
# practice, so it is not relied on here.
part() { # part <version> <1|2|3>
  local v="${1%%[-+]*}"
  case "$2" in
    1) printf '%s' "${v%%.*}" ;;
    2) v="${v#*.}"; printf '%s' "${v%%.*}" ;;
    3) v="${v#*.*.}"; printf '%s' "${v%%.*}" ;;
  esac
}

compare() { # compare <a> <b>
  valid "$1" || die "[ST-VERSION-UNREADABLE] not a version: '$1'" "run the same command again with two versions of the form MAJOR.MINOR.PATCH, for example --compare 2.19.0 2.18.0."
  valid "$2" || die "[ST-VERSION-UNREADABLE] not a version: '$2'" "run the same command again with two versions of the form MAJOR.MINOR.PATCH, for example --compare 2.19.0 2.18.0."
  local i a b
  for i in 1 2 3; do
    a="$(part "$1" "$i")"
    b="$(part "$2" "$i")"
    # Compared as digits, never as a number: [[ -gt ]] read a leading zero as
    # OCTAL and fell through to "same" at exit 0, the one answer this file must
    # never give by accident, and shell arithmetic wraps past 64 bits, which gave
    # it again. Without its leading zeros the longer is the greater, and two of one
    # length compare in order.
    [[ "$a" =~ ^[0-9]+$ && "$b" =~ ^[0-9]+$ ]] || die "[ST-VERSION-UNREADABLE] not a version: '$1' or '$2' (component $i is not a number)" "run the same command again with two versions of the form MAJOR.MINOR.PATCH, for example --compare 2.19.0 2.18.0."
    a="${a#"${a%%[!0]*}"}"; b="${b#"${b%%[!0]*}"}"
    [[ "$a" != "$b" ]] || continue
    if [[ "${#a}" -gt "${#b}" ]] || { [[ "${#a}" -eq "${#b}" ]] && [[ "$a" > "$b" ]]; }; then printf 'newer\n'; else printf 'older\n'; fi
    return 0
  done
  printf 'same\n'
}

field() { # field <tree-dir> <json-key>
  local manifest="$1/.claude-plugin/plugin.json" value
  [[ -f "$manifest" ]] || die "[ST-VERSION-UNREADABLE] no plugin manifest at $manifest" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again."
  value="$(sed -n "s/^[[:space:]]*\"$2\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$manifest" | head -n1)"
  [[ -n "$value" ]] || die "[ST-VERSION-UNREADABLE] the manifest at $manifest declares no $2 field this script can read" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again."
  printf '%s\n' "$value"
}

MODE=version
if [[ "${1:-}" == "--compare" ]]; then
  [[ $# -eq 3 ]] || die "[ST-USAGE] usage: plugin-version.sh --compare <a> <b>" "run the same command again with exactly two versions after --compare, for example --compare 2.19.0 2.18.0."
  compare "$2" "$3"
  exit 0
elif [[ "${1:-}" == "--name" ]]; then
  MODE=name
  shift
fi

[[ $# -le 1 ]] || die "[ST-USAGE] usage: plugin-version.sh [--name] [tree-dir]" "run the same command again with at most one directory, the plugin tree to read."
if [[ $# -eq 1 ]]; then
  TREE="$1"
else
  TREE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
[[ -d "$TREE" ]] || die "[ST-ARG-NOT-FOUND] not a directory: $TREE" "run the same command again with the plugin tree's directory."

if [[ "$MODE" == "name" ]]; then
  field "$TREE" name
  exit 0
fi

VERSION="$(field "$TREE" version)"
valid "$VERSION" || die "[ST-VERSION-UNREADABLE] the manifest at $TREE/.claude-plugin/plugin.json declares an unreadable version: '$VERSION'" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again."
printf '%s\n' "$VERSION"
