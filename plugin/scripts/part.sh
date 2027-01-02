#!/usr/bin/env bash

set -euo pipefail

__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "part.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "part.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 1
}

[[ $# -ge 1 ]] || die "[ST-USAGE] usage: part.sh <part-id> [--section <title>] [edition-file], or part.sh --list [edition-file]" "run the same command with --list to see the ids it takes."
TARGET="$1"
SECTION=""
if [[ "${2:-}" == "--section" ]]; then
  [[ -n "${3:-}" ]] || die "[ST-USAGE] --section needs the title of a section." "run the same command with a title part.sh --list prints, quoted, after --section."
  [[ $# -le 4 && ( $# -lt 4 || -f "$4" ) ]] || die "[ST-USAGE] --section takes one title, and what follows it is no edition file." "run the same command again with the whole title quoted, so that its words stay together, and after it the path of an existing edition file if you name one."
  [[ "$1" != --list && "$1" != lifecycle-states ]] || die "[ST-USAGE] --section goes with the id of a Part." "run the same command with an id part.sh --list prints in place of $1."
  SECTION="$3"; set -- "$1" ${4+"$4"}
else
  for a in "$@"; do [[ "$a" != --section ]] || die "[ST-USAGE] --section stands right after the id of the Part." "run part.sh again with the id first, then --section and the quoted title, then the edition file if you name one."; done
fi
EDITION="${2:-}"

EDITIONS=()
if [[ -z "$EDITION" ]]; then
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  for f in setlist.md setlist-operations.md setlist-changelog.md; do
    [[ -f "$ROOT/$f" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] $f not found at the plugin root ($ROOT); the edition is three files" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again."
    EDITIONS+=("$ROOT/$f")
  done
  EDITION="${EDITIONS[*]}"
else
  [[ -f "$EDITION" ]] || die "[ST-ARG-NOT-FOUND] edition file not found: $EDITION" "run the same command again with the path of an existing edition file, or with no file to read the plugin's own edition."
  EDITIONS=("$EDITION")
fi

run_awk() {  # run_awk <mode> <target> <file>: one file, never the three joined
  awk -v mode="$1" -v target="$2" '
    function heading_id(line,   parts, id) {
      split(line, parts, /[[:space:]]+/)
      # parts[1]="##", parts[2]="Part"|"Appendix", parts[3]=the anchor token
      id = tolower(parts[3])
      sub(/[^0-9a-z].*$/, "", id)   # strip trailing punctuation, keep "8b"
      if (tolower(parts[2]) == "appendix") id = "appendix-" id
      return id
    }
    /^```/ { fence = !fence }
    !fence && /^## / {
      printing = 0
      if ($0 ~ /^## (Part|Appendix) /) {
        id = heading_id($0)
        if (mode == "list") printf "%s\t%s\n", id, $0
        if (mode == "extract" && id == target) { printing = 1; matches++ }
      }
    }
    printing { print }
    END {
      if (mode == "extract") exit (matches == 1 ? 0 : (matches == 0 ? 3 : 4))
    }
  ' "$3"
}
list_all() { local f; for f in "${EDITIONS[@]}"; do run_awk list "" "$f"; done; }

section_awk() { # section_awk <mode>
  LC_ALL=C awk -v mode="$1" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    NR == 1 { want = tolower(trim($0)); next }
    { text = 0; run = 0; level = 0 }
    match($0, /^```+/) {
      run = RLENGTH
      if (!open) { open = run; text = 1 }
      else if (run >= open && substr($0, run + 1) ~ /^[ \t\r]*$/) { open = 0; text = 1 }
    }
    !open && !text && match($0, /^#+[ \t]/) { level = RLENGTH - 1 }
    level == 2 {
      split($0, word, /[ \t]+/); id = ""; in_part = ($0 ~ /^## (Part|Appendix) /)
      if (in_part) { id = tolower(word[3]); sub(/[^0-9a-z].*$/, "", id); if (word[2] == "Appendix") id = "appendix-" id }
      if (in_part && mode == "list") printf "%s\t%s\n", id, $0
    }
    level == 3 || level == 4 {
      if (in_part && mode == "list") printf "%s\t%s\n", id, $0
      if (in_part && mode == "titles") print
    }
    level && printing && level <= printing { printing = 0 }
    in_part && (level == 3 || level == 4) && mode == "print" && tolower(trim(substr($0, level + 1))) == want {
      found++; if (!printing) printing = level
    }
    printing { print }
    END { if (mode == "print") exit (found == 1 ? 0 : (found ? 4 : 3)) }
  '
}

if [[ "$TARGET" == "--list" ]]; then
  LIST=""
  for f in "${EDITIONS[@]}"; do
    out="$({ printf '\n'; cat "$f"; } | section_awk list)" || die "[ST-EDITION-UNREADABLE] the sections could not be read in $f" "run echo x | awk 1 here; a working awk prints x."
    [[ -n "$out" || "$f" == "${ROOT:-}/setlist-changelog.md" ]] || die "[ST-EDITION-UNREADABLE] no Part was read in $f" "name an edition file that holds Parts, or none for the plugin's own; if you named none, run echo x | awk 1 here, and where that prints x, reinstall the Setlist plugin the way it was installed."
    LIST="$LIST${out:+$out$'\n'}"
  done
  printf '%s' "$LIST"
  exit 0
fi

# This is what makes the lifecycle lockstep REAL rather than a convention. The
if [[ "$TARGET" == "lifecycle-states" ]]; then
  STATES="$(awk '
    /<!-- SDD-LIFECYCLE-STATES:BEGIN -->/ { inblock = 1; next }
    /<!-- SDD-LIFECYCLE-STATES:END -->/   { inblock = 0 }
    inblock && !/^```/ && NF { print $1 }
  ' "${EDITIONS[@]}")"
  [[ -n "$STATES" ]] || die "[ST-EDITION-UNREADABLE] no SDD-LIFECYCLE-STATES block found in $EDITION; the canonical lifecycle enumeration is missing or its markers were renamed" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again."
  printf '%s\n' "$STATES"
  exit 0
fi

ID="$(printf '%s' "$TARGET" | LC_ALL=C tr '[:upper:]' '[:lower:]')" && [[ -n "$ID" || -z "${TARGET//$'\n'/}" ]] \
  || die "[ST-TOOL-MISSING] tr is missing or failed, so the id asked for could not be read." "run echo A | tr A a here (it prints a), mend or reinstall tr, then run the same command again."
[[ "$ID" != *$'\n'* ]] || die "[ST-ARG-NOT-FOUND] no Part matches that id: it holds a line break, which no Part id holds." "run the same command with one of the ids part.sh --list prints."
FOUND=0; OUTPUT=""; STATUS=3
for f in "${EDITIONS[@]}"; do
  set +e
  out="$(run_awk extract "$ID" "$f")"; rc=$?
  set -e
  case $rc in
    0) FOUND=$((FOUND + 1)); OUTPUT="$out" ;;
    3) ;;
    4) FOUND=$((FOUND + 2)) ;;
    *) die "[ST-EDITION-UNREADABLE] extraction failed with status $rc in $f" "run echo x | awk 1 here; a working awk prints x." ;;
  esac
done
[[ "$FOUND" -eq 1 ]] && STATUS=0
[[ "$FOUND" -gt 1 ]] && STATUS=4

case $STATUS in
  0)
    [[ -n "$SECTION" ]] || { printf '%s\n' "$OUTPUT"; exit 0; }
    rc=3; NAMED="$ID${2:+ \"$2\"}" # the id, and the edition file where one was given
    if [[ "$SECTION" != *$'\n'* ]]; then
      rc=0; out="$(printf '%s\n%s\n' "$SECTION" "$OUTPUT" | section_awk print)" || rc=$?
    fi
    case $rc in
      0) printf '%s\n' "$out"; exit 0 ;;
      3) ;;
      4) die "[ST-SECTION-AMBIGUOUS] more than one section of Part $ID has the title \"$SECTION\"." "run part.sh $NAMED with no --section, and read the section you want in the Part." ;;
      *) die "[ST-EDITION-UNREADABLE] the sections could not be read in Part $ID" "run echo x | awk 1 here; a working awk prints x." ;;
    esac
    TITLES="$(printf '\n%s\n' "$OUTPUT" | section_awk titles)" || die "[ST-EDITION-UNREADABLE] the sections could not be read in Part $ID" "run echo x | awk 1 here; a working awk prints x."
    [[ -n "$TITLES" ]] || die "[ST-SECTION-NOT-FOUND] Part $ID has no sections." "run part.sh $NAMED with no --section to read it."
    [ "$(type -t slh_say_items)" = function ] || die "[ST-SECTION-NOT-FOUND] no section of that Part has that title." "run the same command with a title part.sh --list prints."
    slh_say 2 "part.sh" "[ST-SECTION-NOT-FOUND] no section of Part %t has the title \"%t\"; its sections:" "$ID" "$SECTION"
    slh_say_items 2 "  " "$TITLES"
    printf '%s\n' "Next: run the same command with one of the titles listed above, without its hashes and quoted." >&2
    exit 1
    ;;
  3)
    [ "$(type -t slh_say_items)" = function ] || die "[ST-ARG-NOT-FOUND] no Part matches that id." "run the same command with one of the ids the edition lists."
    __names="${EDITIONS[*]##*/}"; [[ "${#EDITIONS[@]}" -ne 1 ]] || __names="$EDITION"
    slh_say 2 "part.sh" "[ST-ARG-NOT-FOUND] no Part matches id \"%t\" in %t; available ids:" "$TARGET" "$__names"
    slh_say_items 2 "  " "$(list_all)"
    printf '%s\n' "Next: run the same command with one of the ids listed above." >&2
    exit 1
    ;;
  4)
    die "[ST-EDITION-UNREADABLE] id \"$TARGET\" matches more than one heading in $EDITION; the edition is malformed" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again."
    ;;
  *) die "[ST-EDITION-UNREADABLE] extraction failed with status $STATUS" "report this line, with the command that printed it, as a refusal issue in the Setlist repository." ;;
esac
