#!/usr/bin/env bash
# spec-hash.sh - compute the BL-005 integrity hash of a spec file.
#
# WHAT IT HASHES, and every exclusion matters:
#
#   from the FIRST LINE of the file through the line immediately preceding the
#   first "## Closing report" heading OUTSIDE A CLOSED FENCE, with the
#   `Spec-hash:` field line itself removed, sha256 over those bytes exactly as
#   they sit on disk. A fence is up to three spaces, then three or more
#   backticks or tildes (a backtick run carries no backtick after it); it is
#   closed by the same character, a run at least as long, and blanks only. A
#   fence never closed hides nothing: the first heading inside it ends the range.
#
# The Closing report is excluded because it is APPENDED during the build by
# design; including it would make every faithful build read as drift, which is the
# fastest way to teach somebody to ignore a warning. The "## Changelog" section
# sits below Closing report in the template, so it is excluded with it.
#
# THE Spec-hash FIELD ITSELF IS EXCLUDED, and the intake spec did not say so
# because the problem only appears once you try to write the value: the field
# lives in the spec header, which is inside the hashed range, so hashing it would
# change the thing being hashed. Excluding the line makes writing the value
# idempotent, which is what lets the writer and the checker agree at all.
#
# LOCKSTEP: templates/hooks/regrounding-hook.sh and the hook library implement
# this same recipe INLINE, and the library ownership reader ends where it ends,
# because a stamped hook runs inside an instance and cannot depend on the
# plugin tree being reachable. Two implementations is a risk this repo has been
# bitten by, so the test suite drives BOTH over a corpus of fixtures and asserts
# they produce identical digests. That is a behavioural lockstep rather than a
# string comparison, which is the right kind here: the two are deliberately
# written differently and must agree on OUTPUT.
#
# Usage: spec-hash.sh <spec-file>
#        spec-hash.sh --refresh-owns <spec-file>
#        spec-hash.sh --append-owns <spec-file> [--] <file> [<file>...]
# Exit:  0 and the digest on stdout; 1 on a missing file; 3 when no sha256 tool
#        exists (the caller decides what that means, per the BL-001 rule that a
#        dependency which cannot run is reported, never silently skipped).
#        --refresh-owns, --append-owns: 0 after writing and reporting; 1 after refusing, nothing written.
#
# TWO WARNINGS, on stderr through the one printer, the digest still printed and the exit still 0, at a
# flip (the plain mode) and at an append: the range ends at a heading inside a fence never closed, so a
# fence line written later would move it (ST-SPEC-FENCE-OPEN); and the spec quotes the heading inside a
# closed fence above its real one while the instance records an older plugin, whose hooks end the range
# at the quote (ST-SPEC-CUT-SKEW). Outside an instance the second says nothing.
#
# --append-owns. One call declares each file and re-signs: it checks what --refresh-owns checks, and
# that nothing in the range moved since the last commit; it decides each file by the ownership grammar
# of the hook library (SLH_OWNS_AWK, the one grammar, so a leading dash, a space, a backslash and a
# newline are each read as the close reads them); it skips a file already declared and says so; it
# writes each Owns: line after the last one of the range, or after the Spec-hash line, and the new
# digest with them. The spec is then committed with the file. Any refusal writes nothing.
#
# --refresh-owns. With attestation off, the checkpoint `Owns:`
# appends drift the hash of the spec itself, because they sit inside the hashed range by design, and a
# refresh by hand leaves no trace. This mode compares the
# hashed range of the working spec with the one committed at HEAD, both without the Spec-hash line. It
# writes the new digest only when the committed spec was in step with its recorded hash and every
# difference is an APPENDED `Owns:` line, and it prints each appended file and both digests, so the
# drift is reported where the engineer reads it. Any other difference is the drift the field exists
# to show: refused, nothing written, the REVISED route named.

set -u

# BYTES, NOT CHARACTERS. This is the WRITE side of the hash the
# git-hook library verifies, and that verifier reads bytes: under a UTF-8
# locale macOS awk aborts on a byte that is not valid UTF-8, and this would hash
# a truncated text, which the verifier would then call stale.
LC_ALL=C; export LC_ALL

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
refuse() { # refuse <message> [<next>]: the message and that nothing was written, then the Next text on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "spec-hash.sh: NOT REFRESHED" "%t Nothing was written. Next: %t" "$1" "${2:-}"
  else printf '%s\n' "spec-hash.sh: NOT REFRESHED: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 1
}

MODE="hash"
case "${1:-}" in
  --refresh-owns) MODE=refresh; shift ;;
  --append-owns) MODE=append; shift; [[ "${1:-}" != "--" ]] || shift ;;
esac
SPEC="${1:-}"
if [[ -z "$SPEC" || ! -f "$SPEC" ]]; then
  if [ "$(type -t slh_say)" = function ]; then
    slh_say 2 "spec-hash.sh" "[ST-ARG-NOT-FOUND] no such spec file: %t. Next: run /setlist:checkpoint again with the path of the spec file, for example specs/0012-name.md." "${SPEC:-<none>}"
  else
    printf '%s\n' "spec-hash.sh: [ST-ARG-NOT-FOUND] no such spec file." "Next: run /setlist:checkpoint again with the path of the spec file, for example specs/0012-name.md." >&2
  fi
  exit 1
fi

# macOS ships shasum, Linux ships sha256sum, and a container may have neither.
if command -v sha256sum >/dev/null 2>&1; then
  HASHER() { sha256sum; }
elif command -v shasum >/dev/null 2>&1; then
  HASHER() { shasum -a 256; }
else
  if [ "$(type -t slh_say)" = function ]; then
    slh_say 2 "spec-hash.sh" "[ST-TOOL-MISSING] neither sha256sum nor shasum is available. Next: install sha256sum (GNU coreutils) or shasum (Perl), then run the command again."
  else
    printf '%s\n' "spec-hash.sh: [ST-TOOL-MISSING] neither sha256sum nor shasum is available" "Next: install sha256sum (GNU coreutils) or shasum (Perl), then run the command again." >&2
  fi
  exit 3
fi

# THE CUT: every line before the first line opening "## Closing report" that is not inside a closed
# fence. The lines are kept and the cut is made at the end, because only a later line can say whether
# a fence closes; a fence never closed hides nothing, so its first heading ends the range.
cut_range() { # the lines the range keeps, from stdin, the field line still in; with 1, only whether the range ended inside a fence never closed
  awk -v q="${1:-0}" '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0
         if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 }
         if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } }
         if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } }
       END { if (!e && o && h) { e = h; fo = 1 } if (q) { print fo + 0; exit } n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }'
}
hashed_range() { # the bytes the digest covers, from stdin
  cut_range | grep -v '^[-*+[:space:]]*Spec-hash:'
}
nlines() { awk 'END { print NR }'; } # nlines: the number of lines on stdin

# THE TWO WARNINGS, read from the bytes the digest was taken over. Each goes through the one printer with
# its code and one Next line; neither refuses, and the digest is printed before them.
range_notes() { # range_notes <spec-file>
  local f="$1" kept first top cfg rec this order shown
  kept="$(cut_range < "$f" | nlines)"
  shown="$(basename "$f")"
  # A fence never closed: the cut says itself whether its range ended at a heading inside one, so a fence of any
  # length is read; the skew below is read either way, since the quoted heading may be the only one.
  if [ "$(cut_range 1 < "$f")" = 1 ]; then
    if [ "$(type -t slh_say)" = function ]; then
      slh_say 2 "spec-hash.sh: WARNING" "[ST-SPEC-FENCE-OPEN] the hashed range of %t ends at a Closing report heading inside a fence opened above it and never closed, so a fence line written later in the Closing report (a pasted report has one) would close it and move the end of the range, and the hash would read as drifted at the close. Next: close the fence above the Closing report heading, then run the command again, before the spec is signed; once it is signed, the change goes through REVISED." "$shown"
    else
      printf '%s\n' "spec-hash.sh: WARNING: [ST-SPEC-FENCE-OPEN] the hashed range ends at a Closing report heading inside a fence never closed." "Next: close the fence above the Closing report heading, then run the command again, before the spec is signed; once it is signed, the change goes through REVISED." >&2
    fi
  fi
  # The older cut: the first heading, fences included. Said only inside an instance whose recorded plugin
  # is older than this one, an absent or unreadable record reading as older.
  first="$(grep -n -m1 '^##[[:space:]]*Closing report' "$f" | cut -d: -f1)"
  [ -n "$first" ] && [ "$((first - 1))" -ne "$kept" ] || return 0
  top="$(git -C "$(dirname "$f")" rev-parse --show-toplevel 2>/dev/null)" || top="$(cd "$(dirname "$f")/.." 2>/dev/null && pwd)" || return 0
  cfg="$top/.claude/sdd.json"
  [ -f "$cfg" ] || return 0
  this="$(bash "$(dirname "${BASH_SOURCE[0]}")/plugin-version.sh" 2>/dev/null)" || return 0
  rec="$(jq -r '.plugin.version // empty' "$cfg" 2>/dev/null)" || rec=""
  order="$(bash "$(dirname "${BASH_SOURCE[0]}")/plugin-version.sh" --compare "${rec:-none}" "$this" 2>/dev/null)" || order=older
  [ "$order" = older ] || return 0
  if [ "$(type -t slh_say)" = function ]; then
    slh_say 2 "spec-hash.sh: WARNING" "[ST-SPEC-CUT-SKEW] %t quotes the Closing report heading inside a closed fence above its real one, and this instance records plugin %t: hooks stamped by an older plugin end the hashed range at that quote, so until they are refreshed the session warning reads SPEC DRIFT and, with attestation on, the commit is refused SLH-ATTEST-STALE. Next: run /setlist:upgrade in this instance, which refreshes the hooks to this cut." "$shown" "${rec:-version none}"
  else
    printf '%s\n' "spec-hash.sh: WARNING: [ST-SPEC-CUT-SKEW] hooks stamped by an older plugin end the hashed range at a quoted heading above the real one." "Next: run /setlist:upgrade in this instance, which refreshes the hooks to this cut." >&2
  fi
}

if [[ "$MODE" == "hash" ]]; then
  hashed_range < "$SPEC" | HASHER | cut -d' ' -f1
  range_notes "$SPEC"
  exit 0
fi

# EVERY SPEC LINE THIS MODE QUOTES GOES THROUGH THE PRINTER: an appended Owns: line carrying cursor-up, erase-line
# and U+202E would erase itself from the report it is re-signed under. The text bound of the hook library, read from
# the plugin tree this script ships in.
SH_LIB="$(cd "$(dirname "$0")" && pwd)/../templates/git-hooks/setlist-hook-lib.sh"
[[ -f "$SH_LIB" ]] || refuse "[ST-PLUGIN-TREE-INCOMPLETE] the hook library is not beside this script ($SH_LIB), so a spec line could not be printed bounded." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:checkpoint again."
# shellcheck source=/dev/null
. "$SH_LIB"
sh_text() { slh_bound text "$1" | cut -c1-"${2:-100}"; } # sh_text <line> [cut]: one spec line as the report prints it
# The spec path, as every refusal below names it: the text bound,
# so an ordinary path prints as it stands.
SPEC_SHOWN="$(sh_text "$SPEC" 400)"
DIR="$(cd "$(dirname "$SPEC")" && pwd)" || refuse "[ST-ARG-NOT-FOUND] cannot enter the spec's directory." "check that the spec's directory can be read (ls -ld on it), then run /setlist:checkpoint again."
TOP="$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)" || refuse "[ST-NOT-A-REPO] $SPEC_SHOWN is not inside a git repository, so there is no committed spec to compare with." "run the refresh on the spec in the instance's clone."
REL="$(GIT_LITERAL_PATHSPECS=1 git -C "$DIR" ls-files --full-name -- "$(basename "$SPEC")" 2>/dev/null)" # the name of the file itself, read literally
[[ -n "$REL" ]] || refuse "[ST-SPEC-UNCOMMITTED] $SPEC_SHOWN is not tracked, so there is no committed spec to compare with." "commit the spec through /setlist:checkpoint, then run the refresh again."
W="$(mktemp -d "${TMPDIR:-/tmp}/spec-hash.XXXXXX")" || refuse "[ST-NO-TMPDIR] no scratch directory." "point TMPDIR at a writable directory, then run the refresh again."
trap 'rm -rf "$W"' EXIT
git -C "$TOP" show "HEAD:$REL" > "$W/committed" 2>/dev/null || refuse "[ST-SPEC-UNCOMMITTED] HEAD carries no $(sh_text "$REL" 400) to compare with." "commit the spec through /setlist:checkpoint, then run the refresh again."
OLD="$(grep -m1 '^[-*+[:space:]]*Spec-hash:' "$SPEC" | sed -E 's/^[-*+[:space:]]*Spec-hash:[[:space:]]*//; s/[[:space:]]+$//')"
[[ -n "$OLD" ]] || refuse "[ST-SPEC-UNHASHED] $SPEC_SHOWN carries no Spec-hash: field." "flip the spec to ACTIVE through /setlist:checkpoint, which writes the Spec-hash: field."
COMMITTED_HASH="$(hashed_range < "$W/committed" | HASHER | cut -d' ' -f1)"
# A working copy whose Spec-hash moved while the committed spec is in step with its own, and the working copy in step
# with its new one, as an append leaves it: an append not yet committed, named as that, never as a drifted spec. A
# working copy edited by hand, body and hash, is not in step with an append and meets the drifted refusal below.
COMMITTED_OLD="$(grep -m1 '^[-*+[:space:]]*Spec-hash:' "$W/committed" | sed -E 's/^[-*+[:space:]]*Spec-hash:[[:space:]]*//; s/[[:space:]]+$//')"
WORKING_HASH="$(hashed_range < "$SPEC" | HASHER | cut -d' ' -f1)"
__body_moved=0
cmp -s <(hashed_range < "$W/committed" | grep -v -E '^(Owns:|[-*+[:space:]]*Spec-hash:)') <(hashed_range < "$SPEC" | grep -v -E '^(Owns:|[-*+[:space:]]*Spec-hash:)') || __body_moved=1
[[ "$COMMITTED_HASH" == "$OLD" || "$COMMITTED_HASH" != "$COMMITTED_OLD" || "$WORKING_HASH" != "$OLD" || "$__body_moved" -eq 1 ]] || refuse "[ST-SPEC-UNCOMMITTED] the working copy of $SPEC_SHOWN carries a Spec-hash written since its last commit ($(sh_text "$OLD" 120); the committed spec records $COMMITTED_OLD and reads in step with it), so an earlier append is not committed yet." "commit the spec as it stands (or restore it with git restore), then run the command again."
[[ "$COMMITTED_HASH" == "$OLD" || "$COMMITTED_HASH" != "$COMMITTED_OLD" ]] || refuse "[ST-SPEC-DRIFTED] the working copy of $SPEC_SHOWN was edited by hand: its Spec-hash is not the one the committed spec records and reads in step with." "run git restore on the spec to drop the edit, or keep it through REVISED with Planner sign-off, re-approved with /setlist:checkpoint."
[[ "$COMMITTED_HASH" == "$OLD" ]] || refuse "[ST-SPEC-DRIFTED] the committed spec already reads drifted from its recorded Spec-hash ($(sh_text "$OLD" 120) against $COMMITTED_HASH), so this is not a refresh after Owns: appends." "set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE."
hashed_range < "$W/committed" > "$W/before"
hashed_range < "$SPEC" > "$W/after"

if [[ "$MODE" == "append" ]]; then
  shift
  cmp -s "$W/before" "$W/after" || refuse "[ST-SPEC-DRIFTED] the spec changed in its hashed range since its last commit ($(sh_text "$(diff "$W/before" "$W/after" | grep -m1 -E '^[<>]' | cut -c3-)" 98)), so the declaration would be signed with a change nobody approved." "commit or undo that change first; a change beyond an Owns: line goes to REVISED with Planner sign-off and is re-approved with /setlist:checkpoint on its return to ACTIVE."
  [[ $# -gt 0 ]] || refuse "[ST-USAGE] no file to declare was named after the spec." "run spec-hash.sh --append-owns <spec> <file> [<file>...] with each file the build acquired."
  awk "$SLH_OWNS_AWK" < "$SPEC" > "$W/declared" || refuse "[ST-OWNS-SHAPE] the ownership reader could not read $SPEC_SHOWN." "check that awk runs here (awk --version), then run the command again."
  : > "$W/new"; : > "$W/skipped"; __eoo=0
  for __f in "$@"; do
    if [[ "$__f" == "--" && "$__eoo" -eq 0 ]]; then __eoo=1; continue; fi
    # THE ONE GRAMMAR decides the argument: the line it would write must read back as the argument, alone.
    __read="$(printf 'Owns: %s\n' "$__f" | awk "$SLH_OWNS_AWK")"
    [[ "$__read" == "$__f" ]] || refuse "[ST-OWNS-SHAPE] $(sh_text "$__f" 200) is outside the ownership grammar (a glob, a directory, a quoted, escaped or empty path, a line break, or a path outside the repository), so it cannot be declared: a declared set that cannot be enumerated is an exemption wearing a declaration." "declare one verbatim repo-relative file per argument, then run the command again."
    [[ ! -d "$TOP/$__f" ]] || refuse "[ST-OWNS-SHAPE] $(sh_text "$__f" 200) names a directory, and a declaration names files: a directory declared would claim every file that ever lands under it." "declare each file under it by name, one repo-relative file per argument, then run the command again."
    if grep -qxF -- "$__f" "$W/declared" || grep -qxF -- "$__f" "$W/new"; then printf '%s\n' "$__f" >> "$W/skipped"; continue; fi
    printf '%s\n' "$__f" >> "$W/new"
  done
  if [[ ! -s "$W/new" ]]; then
    printf 'spec-hash.sh: nothing to append: every file named is already declared, and the recorded Spec-hash %s is current.\n' "$(sh_text "$OLD" 80)"
    while IFS= read -r -d '' __al; do printf '  already declared: %s\n' "$(sh_text "$__al" 400)"; done < <(tr '\n' '\000' < "$W/skipped")
    range_notes "$SPEC"
    exit 0
  fi
  # After the last Owns: line of the range, or after the Spec-hash line when there is none.
  __pos="$(cut_range < "$SPEC" | awk '/^Owns:/ { l = NR } /^[-*+[:space:]]*Spec-hash:/ && !s { s = NR } END { print (l ? l : s) + 0 }')"
  [[ "$__pos" -gt 0 ]] || refuse "[ST-SPEC-UNHASHED] $SPEC_SHOWN carries no Spec-hash: field inside its hashed range." "flip the spec to ACTIVE through /setlist:checkpoint, which writes the Spec-hash: field."
  SH_POS="$__pos" awk 'NR == FNR { a[++k] = $0; next } { print } FNR == ENVIRON["SH_POS"] + 0 { e = ($0 ~ /\r$/) ? "\r" : ""; for (i = 1; i <= k; i++) print "Owns: " a[i] e }' "$W/new" "$SPEC" > "$W/spec.new" \
    || refuse "[ST-WRITE-FAILED] the declarations could not be composed for $SPEC_SHOWN." "check that the scratch directory is writable (TMPDIR), then run the command again."
  __tok="$(awk "$SLH_OWNS_AWK" < "$W/spec.new" | grep '^!' | head -n1)"
  [[ "$__tok" != "!lite-oversized" ]] || refuse "[ST-LITE-OVERSIZED] $SPEC_SHOWN is declared Tier: lite and would declare more than five files under Owns:, and the close refuses a lite spec over five files." "drop the Tier: lite line through /setlist:checkpoint, or split the work, then declare the file."
  [[ -z "$__tok" ]] || refuse "[ST-OWNS-SHAPE] $SPEC_SHOWN already carries an Owns: line the ownership reader refuses ($(sh_text "$__tok" 40)), so a declaration added beside it would still be refused at the close." "rewrite that Owns: line through /setlist:checkpoint, one repo-relative file per line, then run the command again."
  NEW="$(hashed_range < "$W/spec.new" | HASHER | cut -d' ' -f1)"
  SH_OLD="$OLD" SH_NEW="$NEW" awk '!done && /^[-*+[:space:]]*Spec-hash:/ { sub(ENVIRON["SH_OLD"], ENVIRON["SH_NEW"]); done = 1 } { print }' "$W/spec.new" > "$W/spec" \
    && cat "$W/spec" > "$SPEC" || refuse "[ST-WRITE-FAILED] the declarations and the new digest could not be written into $SPEC_SHOWN." "check that the spec file is writable (ls -l on it), then run the command again."
  printf 'spec-hash.sh: Owns: DECLARED and the Spec-hash written with them, reported so the change is seen; commit the spec with the file:\n'
  while IFS= read -r -d '' __al; do printf '  appended: %s\n' "$(sh_text "$__al" 400)"; done < <(tr '\n' '\000' < "$W/new")
  while IFS= read -r -d '' __al; do printf '  already declared: %s\n' "$(sh_text "$__al" 400)"; done < <(tr '\n' '\000' < "$W/skipped")
  printf '  Spec-hash: %s -> %s\n' "$(sh_text "$OLD" 80)" "$(sh_text "$NEW" 80)"
  range_notes "$SPEC"
  exit 0
fi
diff "$W/before" "$W/after" > "$W/diff" 2>/dev/null
grep -E '^[<>]' "$W/diff" > "$W/changed" || true # fail-open-ok: no changed line is the grep exit 1, the "nothing appended" answer read below, never a pass
grep -q '^<' "$W/changed" && refuse "[ST-SPEC-DRIFTED] the spec changed beyond appended Owns: lines since its last commit (a line was removed or edited: $(sh_text "$(grep -m1 '^<' "$W/changed" | cut -c3-)" 98)). That is the drift the field exists to show." "set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE."
OTHER="$(sh_text "$(grep '^>' "$W/changed" | grep -v '^> Owns: ' | head -n1 | cut -c3-)" 98)"
[[ -z "$OTHER" ]] || refuse "[ST-SPEC-DRIFTED] the spec changed beyond appended Owns: lines since its last commit (added: $OTHER). That is the drift the field exists to show." "set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE."
if ! grep -q '^>' "$W/changed"; then
  printf 'spec-hash.sh: nothing to refresh: no Owns: line was appended since the last commit, and the recorded Spec-hash %s is current.\n' "$OLD"
  exit 0
fi
# THE ONE GRAMMAR reads the refreshed spec, as it reads an append: a line it refuses is not signed.
__tok="$(awk "$SLH_OWNS_AWK" < "$SPEC" | grep '^!' | head -n1)" || true # fail-open-ok: no refused line is the grep exit 1, read as empty below
[[ "$__tok" != "!lite-oversized" ]] || refuse "[ST-LITE-OVERSIZED] $SPEC_SHOWN is declared Tier: lite and would declare more than five files under Owns:, and the close refuses a lite spec over five files." "drop the Tier: lite line through /setlist:checkpoint, or split the work, then declare the file."
[[ -z "$__tok" ]] || refuse "[ST-OWNS-SHAPE] $SPEC_SHOWN already carries an Owns: line the ownership reader refuses ($(sh_text "$__tok" 40)), so a declaration added beside it would still be refused at the close." "rewrite that Owns: line through /setlist:checkpoint, one repo-relative file per line, then run the command again."
NEW="$(HASHER < "$W/after" | cut -d' ' -f1)"
awk -v old="$OLD" -v new="$NEW" '!done && /^[-*+[:space:]]*Spec-hash:/ { sub(old, new); done = 1 } { print }' "$SPEC" > "$W/spec" \
  && cat "$W/spec" > "$SPEC" || refuse "[ST-WRITE-FAILED] the new digest could not be written into $SPEC_SHOWN." "check that the spec file is writable (ls -l on it), then run the refresh again."
printf 'spec-hash.sh: Spec-hash REFRESHED after Owns: appends (attestation off), reported so the drift is seen:\n'
while IFS= read -r -d '' __al; do printf '  appended: %s\n' "$(sh_text "${__al#> }" 400)"; done < <(grep '^> Owns: ' "$W/changed" | tr '\n' '\000')
printf '  Spec-hash: %s -> %s\n' "$OLD" "$NEW"
