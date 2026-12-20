#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Shared logic for the Setlist git hooks. Sourced by pre-commit and
# pre-merge-commit; not executable on its own.
#
# WHY A LIBRARY RATHER THAN TWO COPIES. The close verification runs from two
# hooks, because git fires different hooks for a true merge and for the commit
# that completes a squash (see the pre-commit header). Two copies of a rule can go
# blind together or agree on something wrong; one copy, sourced twice, cannot.
#
# The QA verdict rule below is the one copy: scripts/trunk-audit.sh sources this
# file, where until then it carried a second copy the suite asserted
# byte for byte (a third left in 2.8.0). One text cannot drift from itself.
#
# EVERYTHING IN THE GIT-HOOK LAYER FAILS CLOSED: a dependency that is absent,
# broken, or merely stricter than expected routes to a refusal, never to a
# silent pass, because an empty string from a failed awk would read as "nothing
# to govern". The scope is this layer: the session gates in
# templates/hooks/ are advisory, so a broken jq there leaves the write
# to the permission mode and this layer refuses it afterwards.

# THE READER FAMILY (spec 0224, M1): ONE DOOR FOR UNTRUSTED BYTES. Every byte a repository
# chooses (a path, a config value, a heading, a recorded value) enters the hooks, the audit,
# stamp, unstamp and refresh through slh_git_z (a list git writes NUL-delimited), slh_read_fields
# (values a producer writes NUL-terminated) and slh_bound (printing one). NUL is the one byte no
# path, config value or bash variable can carry, so nothing read here splits, recodes or
# interpolates; the suite reader lint (shard 03) refuses a reader of repository output outside
# this block. The delivery library sets SLH_READERS_ONLY to its own $$ and sources this file for
# the block alone, so stamp, unstamp and refresh keep their own locale; only the
# pid of the sourcing shell itself counts, so an inherited value never cuts the library of a hook short.
#
# A VALUE THE REPOSITORY CHOSE, IN A SENTENCE THIS FILE SPEAKS. A refusal is read
# by the model driving git and by a CI log a forge parses for workflow commands, so repository
# text printed whole could forge report lines or read as the framework speaking. Three kinds:
#   name  <v>     a path, a trunk, a role, a label, a token, an identity or a
#                 configured string: quoted, every byte outside the set a path
#                 needs replaced with ?, cut at 80 characters, and the edit said.
#   names <list>  one name per line, each bounded as above, joined with ", ",
#                 at most 20 and the rest counted.
#   text  <v>     free text by design (a commit subject, the output of a command):
#                 its characters and the cap of the caller kept, its control bytes,
#                 escapes, C1 controls, directional overrides, line separators
#                 and newlines gone, so U+009B and U+202E never reach the audit header.
slh_bound() { # slh_bound <name|names|text> <value>
  local k="$1" v="$2" s e="" n=0 l out=""
  case "$k" in
    text) slh_bound_text "$v"; return 0 ;;
    names)
      while IFS= read -r l; do
        [ -n "$l" ] || continue
        n=$((n + 1))
        [ "$n" -le 20 ] && out="${out:+$out, }$(slh_bound name "$l")"
      done <<SLHBOUNDEOF
$v
SLHBOUNDEOF
      [ "$n" -gt 20 ] && out="$out and $((n - 20)) more"
      printf '%s' "$out"
      return 0 ;;
  esac
  s="${v//[^A-Za-z0-9._\/ :+=@-]/?}"
  [ "$s" = "$v" ] || e=" (characters outside a path set replaced with ?)"
  if [ "${#s}" -gt 80 ]; then s="${s:0:80}"; e="$e (cut at 80 characters)"; fi
  printf '"%s"%s' "$s" "$e"
}
# THE TEXT BOUND, ONE FUNCTION THE SCOPE HOOK CARRIES BYTE FOR BYTE: it runs whether or not the git layer
# was stamped, so it sources nothing, and the suite holds its copy identical to this one.
slh_bound_text() { # slh_bound_text <value>: its control bytes, escapes, C1 controls, directional and line controls gone
  local v="$1" w
  v="${v//$'\n'/ }"; v="${v//$'\r'/ }"; v="${v//$'\t'/ }"
  # THE CONTROL BYTES GO FIRST, THEN THE SEQUENCES TO A FIXED POINT. Deleting a control byte after the
  # sequences were removed would rejoin one split by it, and removing one sequence could rejoin another
  # around it, so U+202E or U+009B would reach the terminal raw. The
  # byte patterns, under the C locale: the second control range (c2 80 to c2 9f), U+200E and U+200F, U+202A to U+202E,
  # U+2028 and U+2029 (e2 80 ..), U+2066 to U+2069 (e2 81 a6 to a9) and U+061C (d8 9c). The loop ends: a
  # pass that changes the value removes at least two bytes, and a pass that changes nothing stops it.
  if w="$(printf '%s' "$v" | LC_ALL=C tr -d '\000-\037\177' 2>/dev/null && printf '|')"; then v="${w%|}"; else v="$(LC_ALL=C; printf '%s|' "${v//[[:cntrl:]]/}")"; v="${v%|}"; fi
  v="$(LC_ALL=C; while :; do w="$v"; v="${v//$'\302'[$'\200'-$'\237']/}"; v="${v//$'\342\200'[$'\216'$'\217'$'\250'$'\251'$'\252'-$'\256']/}"; v="${v//$'\342\201'[$'\246'-$'\251']/}"; v="${v//$'\330\234'/}"; [ "$v" = "$w" ] && break; done; printf '%s|' "$v")"
  printf '%s' "${v%|}"
}
SLH_Z=(); SLH_Z_RC=0; SLH_Z_WHY=""
slh_git_z() { # slh_git_z <dir> <git args...>: SLH_Z set to the NUL-delimited records of git; 2 when git failed or the list was cut short (SLH_Z_RC, SLH_Z_WHY)
  local __d="$1" __t="SLH-RC-$$-${RANDOM:-0}:" __r __n __l; shift
  SLH_Z=(); SLH_Z_RC=0; SLH_Z_WHY=""
  while IFS= read -r -d '' __r; do SLH_Z+=("$__r"); done < <(__r=0; git -C "$__d" "$@" 2>/dev/null || __r=$?; printf '%s%s\0' "$__t" "$__r")
  __n=${#SLH_Z[@]}; __l=""; [ "$__n" -eq 0 ] || __l="${SLH_Z[$((__n - 1))]}"
  case "$__l" in
    "$__t"*) unset "SLH_Z[$((__n - 1))]"; SLH_Z_RC="${__l#"$__t"}"; [ "$SLH_Z_RC" != 0 ] || return 0; SLH_Z_WHY="exited $SLH_Z_RC" ;;
    *) SLH_Z_RC=141; SLH_Z_WHY="gave no exit status (the list was cut short, so git or its reader was killed)" ;;
  esac
  return 2
}
# IS THE PATH THERE, ONE READER. The listing gives the status: it fails on a tree git cannot read. An empty one is
# believed only when git, asked for the object by name, prints that it is missing, because a git that died at status 0
# prints nothing either; that line alone would cover an unreadable tree, so it is asked second.
slh_there() { # slh_there <dir> <rev, empty for the index> <path>: 0 there, 1 not, 2 a read that failed (SLH_Z_RC)
  if [ -z "$2" ]; then slh_git_z "$1" --literal-pathspecs ls-files --error-unmatch --cached -z -- "$3" || [ "$SLH_Z_RC" -ne 1 ] || return 1; [ "$SLH_Z_RC" -eq 0 ]
  else slh_git_z "$1" --literal-pathspecs ls-tree -z --name-only "$2" -- "$3"; fi || return 2
  [ -z "${SLH_Z[0]-}" ] || return 0
  [[ "$(git -C "$1" cat-file --batch-check <<< "$2:$3" 2>/dev/null)" != *" missing" ]] || return 1
  SLH_Z_WHY="printed nothing"; return 2
}
slh_tree_files() { # slh_tree_files <dir> <rev> <path>...: SLH_Z the files under them; an empty list only where the commit holds none of them
  local d="$1" r="$2" p; shift 2
  slh_git_z "$d" ls-tree -r -z --name-only "$r" -- "$@" || return 2
  [ "${#SLH_Z[@]}" -eq 0 ] || return 0
  # Empty is a fact where git names nothing there, or for a directory a link, a file or a submodule.
  for p; do case "$p$(git -C "$d" cat-file --batch-check <<< "$r:${p%/}" 2>/dev/null)" in "$p"|*" tree "*|*.md*" blob "*) SLH_Z_RC="0 and printed nothing"; return 2 ;; esac; done
}
# shellcheck disable=SC2034  # SLH_Z_RC and SLH_Z_WHY are read by every caller
slh_changed() { # slh_changed <dir> <from> <to> [<diff option>...]: SLH_Z the paths that differ between two full ids, which git prints first; 2 when the read failed or no id came
  local d="$1" a="$2" b="$3" ask two=none; shift 3; ask="$b $a"
  while :; do
    slh_git_z "$d" diff-tree --always --stdin -r -z --no-renames --ignore-submodules=none --name-only "$@" <<< "$ask"
    case "$SLH_Z_RC:${SLH_Z[0]-}" in
      "0:$b") SLH_Z=(${SLH_Z[@]+"${SLH_Z[@]:1}"}); return 0 ;;
      "0:$two"$'\n'*) SLH_Z[0]="${SLH_Z[0]#*$'\n'}"; return 0 ;;
      "141:$two"$'\n'SLH-RC-*:0) SLH_Z=(); return 0 ;; # two trees, nothing differs: no NUL parts the ids from the status
    esac
    # A pair that holds a tree is asked once more as two trees, from first: the order above is that of a commit and its parent.
    [ "$two" = none ] && ask="$(git -C "$d" rev-parse "$a^{tree}" "$b^{tree}" 2>/dev/null)" && [ -n "$ask" ] || break
    ask="${ask/$'\n'/ }"; two="$ask"
  done
  [ "$SLH_Z_RC" -ne 0 ] || SLH_Z_WHY="printed nothing"; SLH_Z=(); return 2
}
slh_read_fields() { # slh_read_fields <var>...: one NUL-terminated field from stdin into each var; 1 when the input ends first
  local __v; for __v in "$@"; do IFS= read -r -d '' "$__v" || return 1; done
}
# THE PRINTER BOUNDS BY CONSTRUCTION: a sentence this file owns, each %n, %N, %t or %p
# taking the next value as a name, names, text, or plain-or-name (the kinds above; %p prints a value as it is
# when its bytes are in [A-Za-z0-9._/+=@-]), the line then bounded as text. Never a format; lint in shard 25.
slh_line() { # slh_line <sentence> [<value>...] -> SLH_LINE
  local f="$1" o="" k v; shift
  while [[ "$f" == *%[nNtp]* ]]; do
    k="${f#*%[nNtp]}"; o="$o${f%"$k"}"; f="$k"; k="${o: -1}"; o="${o%??}"; v="${1-}"; [ $# -eq 0 ] || shift
    case "$k" in
      n) if [[ "$v" == *[!A-Za-z0-9._/\ :+=@-]* || ${#v} -gt 80 ]]; then v="$(slh_bound name "$v")"; else v="\"$v\""; fi ;;
      N) v="$(slh_bound names "$v")" ;;
      t) [[ "$v" != *[!\ -~]* ]] || v="$(slh_bound text "$v")" ;;
      p) if [[ "$v" != *[!A-Za-z0-9._/+=@$'\n'-]* ]]; then v="${v//$'\n'/ }"; elif [[ "$v" == *$'\n'* ]]; then v="$(slh_bound names "$v")"
         else k="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; if [[ "$k" == "$v" ]]; then v="\"$v\""; else v="\"$k\" (characters outside a path set replaced with ?)"; fi; fi ;;
    esac
    o="$o$v"
  done
  o="$o$f"; [[ "$o" != *[!\ -~]* ]] || o="$(slh_bound text "$o")"
  SLH_LINE="$o"
}
# THE NEXT LINE IS TAKEN FROM THE SENTENCE, NEVER FROM A VALUE. A sentence this file owns may end with
# " Next: " and the one command or edit that clears the refusal. The split is made in the sentence before any
# value is placed, the head takes the values its directives count and the Next text the rest, so a value that
# carries the marker stays inside the line it was given to and never starts a line of its own.
slh_line_next() { # slh_line_next <sentence> [<value>...] -> SLH_LINE the head, SLH_NEXT the Next text or ""
  local f="$1" h r k=0; shift; SLH_NEXT=""
  case "$f" in *" Next: "*) ;; *) slh_line "$f" "$@"; return 0 ;; esac
  h="${f% Next: *}"; r="$h"
  while [[ "$r" == *%[nNtp]* ]]; do r="${r#*%[nNtp]}"; k=$((k + 1)); done
  slh_line "${f##* Next: }" "${@:$((k + 1))}"; SLH_NEXT="$SLH_LINE"
  slh_line "$h" "${@:1:$k}"
}
# ONE PRINTER FOR EVERY SCRIPT THAT REFUSES OR REPORTS. Each script keeps its own head, its stream and its exit
# status, and prints nothing of its own: its die, refuse or say is one line over this. The sentence is read as
# slh_line_next reads it, so a value never starts a line, and a Next text that is empty prints no Next line.
slh_say() { # slh_say <1|2> <head> <sentence> [<value>...]: "<head>: <line>" on fd 1 or 2, then "Next: <next>"
  local __fd="$1" __h="$2" __r; shift 2
  __r="${__h//[A-Za-z0-9 ._:-]/}"; __r="${__r//\[/}"; __r="${__r//\]/}"
  [ -n "$__h" ] && [ -z "$__r" ] || __h="setlist"
  slh_line_next "$@"
  if [ "$__fd" = 1 ]; then
    printf '%s: %s\n' "$__h" "$SLH_LINE"; [ -z "$SLH_NEXT" ] || printf 'Next: %s\n' "$SLH_NEXT"
  else
    { printf '%s: %s\n' "$__h" "$SLH_LINE"; [ -z "$SLH_NEXT" ] || printf 'Next: %s\n' "$SLH_NEXT"; } >&2
  fi
}
slh_say_items() { # slh_say_items <1|2> <indent> <text>: each non-empty line of the text bounded as text, one a line
  local __rest="$3" __l
  while [ -n "$__rest" ]; do
    __l="${__rest%%$'\n'*}"
    case "$__rest" in *$'\n'*) __rest="${__rest#*$'\n'}" ;; *) __rest="" ;; esac
    [ -n "$__l" ] || continue
    if [ "$1" = 1 ]; then printf '%s%s\n' "$2" "$(slh_bound text "$__l")"; else printf '%s%s\n' "$2" "$(slh_bound text "$__l")" >&2; fi
  done
}
[ "${SLH_READERS_ONLY:-}" != "$$" ] || { unset SLH_READERS_ONLY; return 0; }

# EVERY READER IN THIS PROCESS READS BYTES. One byte that is not valid UTF-8
# aborted macOS awk and sed mid-read under the locale of the caller, so a compliant close was
# refused with a false reason and a close after the byte was never seen. Set ONCE here,
# where every hook that sources this file and every process it starts inherits it, because
# the stage-by-stage fix covered five sites and missed ten. The C locale reads a whole answer
# from any byte; the git messages read in English, and a case fold here is ASCII-only.
LC_ALL=C; export LC_ALL

# EVERY GIT READ IN THIS PROCESS READS THE OBJECTS A PUSH SENDS. git substitutes a
# refs/replace/* object wherever it reads a commit, and a push sends the original, so a local
# `git replace` showed these hooks and the audit a compliant commit while the remote received an
# unspecced one. A GRAFT IS THE SAME DOOR: a .git/info/grafts entry rewrote the commit
# parents for every local read while the push sent the real ones. GIT_GRAFT_FILE names a path that
# can never exist (below /dev/null, a file), so no graft is read; /dev/null itself would make git
# print a deprecation hint at every read. A shallow clone is refused by name (SLH-SHALLOW-CLONE).
GIT_NO_REPLACE_OBJECTS=1; export GIT_NO_REPLACE_OBJECTS
GIT_GRAFT_FILE=/dev/null/setlist-no-grafts; export GIT_GRAFT_FILE

# NO READER EXITS BEFORE ITS WRITER IS DONE. `printf ... | grep -q` let grep exit at
# its first match while the writer was still writing; where SIGPIPE is ignored (the Linux CI
# runner) the writer printed "write error: Broken pipe" into the output, so a report varied under
# load. Readers of computed text are fed from a here-string, and a first line is taken by a reader
# that reads the whole text. A git writer is left as it is: git exits without a message.

# The description the CODEOWNERS reader gives of a line it does not evaluate is
# fixed text, except the one that quotes the offending owner token: only that
# token belongs to the repository, so only it is bounded.
slh_codeowners_what() { # slh_codeowners_what <description> -> the description with its owner token bounded
  local d="$1" t
  case "$d" in
    "an owner that is not @login, @org/team or an email ("*")")
      t="${d#an owner that is not @login, @org/team or an email (}"; t="${t%)}"
      printf 'an owner that is not @login, @org/team or an email (%s)' "$(slh_bound name "$t")" ;;
    *) printf '%s' "$d" ;;
  esac
}


# THE JQ LINE ENDING. A native jq on Windows ends every line in CRLF and Git Bash
# drops only the last CR of a command substitution, so every line of a jq list but the last
# kept one ("src\r") and each verdict read from a list failed open. jq -b (1.7 and later) writes
# LF. The probe reads a two-line list; a jq that also refuses -b fails the output probe by name.
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac

# THE INTERFACE THE TRUNK AUDIT READS. The audit sources this file for its
# predicates and refuses by name, SLH-AUDIT-LIBRARY, when the number here is not the one it
# was written against: a library from another release would decide the questions of that audit
# with the answers of another release. The number moves only when a function or value the audit
# reads changes its arguments, its outputs or its name. At 3 the version programs read the awk
# environment array, every git list goes through slh_git_z, and the audit reads slh_line. At 4 the audit folds
# case through slh_fold and normalises a role through slh_role_norm_v, the one copy of each.
# shellcheck disable=SC2034  # read by scripts/trunk-audit.sh, which sources this file
SLH_LIB_INTERFACE=4

# --- THE BASELINE FRAME (spec 0167) -------------------------------------------
# ONE COPY, HERE. The trunk audit sources this file, and the refresh reads
# the function through a command substitution that sources it, so the verdict line below
# is all that crosses into the refresh. Until spec 0213 the block was carried byte for byte
# in scripts/trunk-audit.sh and scripts/refresh-instance.sh.
#
# ONE READER FOR THREE CALLERS (the audit, the refresh probe, /setlist:validate step 18),
# because three questions of one key refused every push after a merged upgrade while the
# refresh called the key healthy.
#
# So the frame is COMPUTED, not required. Any ancestor of the tip is a valid declaration,
# and the walk starts at the OLDEST commit on the first-parent line of the tip that contains it:
# the declared commit itself when it is on that line, otherwise the merge that brought it
# in. Containment is monotone along the line, so walking from the tip and stopping at the
# first commit that does NOT contain it finds that frame. Never the tip for an older
# declaration: that would walk nothing and attest every trunk clean.
#
# One line out, compared by bytes across the callers by the suite key corpus:
#   absent                                  no key
#   frame <frame-id> <declared-id>          walk from <frame-id>
#   refuse SLH-BASELINE-<CODE> <reason>     the audit refuses it at exit 2
# A git failure while computing the frame refuses: a later frame walks less, so
# a guessed one is the fail-open direction. Every git call is tested with
# if/else rather than `$?` so the function behaves the same under `set -e`.
slh_baseline_frame() { # slh_baseline_frame <repo> <sdd.json> <tip>
  local repo="$1" sdd="$2" tip="$3" v c prev="" rc fp
  # The shape guard: a present "audit" that is not an object, or a present baseline that is
  # not a string (JSON false and null included), is MALFORMED, never read as "no key".
  if ! v="$(jq -r 'if has("audit") and ((.audit | type) != "object") then error("audit-not-object")
        elif ((.audit // {}) | has("baseline")) and ((.audit.baseline | type) != "string") then error("baseline-not-string")
        else "-" + (.audit.baseline // "") end' "$sdd" 2>/dev/null)"; then
    printf 'refuse SLH-BASELINE-MALFORMED type\n'; return 0
  fi
  if [[ "$v" == - ]]; then printf 'absent\n'; return 0; fi
  # LC_ALL=C: a shell bracket range collates by the LOCALE, so under a UTF-8
  # locale `[!0-9a-f]` does not match `A` (case b3 of the suite).
  if ! LC_ALL=C grep -qE '^-[0-9a-f]{40}$' <<< "$v"; then
    printf 'refuse SLH-BASELINE-MALFORMED shape\n'; return 0
  fi
  v=${v#-}
  if ! git -C "$repo" rev-parse --verify --quiet "${v}^{commit}" >/dev/null 2>&1; then
    printf 'refuse SLH-BASELINE-UNRESOLVED commit\n'; return 0
  fi
  if git -C "$repo" merge-base --is-ancestor "$v" "$tip" >/dev/null 2>&1; then rc=0; else rc=$?; fi
  case "$rc" in
    0) ;;
    1) printf 'refuse SLH-BASELINE-NOT-ANCESTOR ancestry\n'; return 0 ;;
    *) printf 'refuse SLH-BASELINE-UNRESOLVED git\n'; return 0 ;;
  esac
  if ! fp="$(git -C "$repo" rev-list --first-parent "$tip" 2>/dev/null)"; then
    printf 'refuse SLH-BASELINE-UNRESOLVED git\n'; return 0
  fi
  while IFS= read -r c; do
    [[ -n "$c" ]] || continue
    if git -C "$repo" merge-base --is-ancestor "$v" "$c" >/dev/null 2>&1; then rc=0; else rc=$?; fi
    case "$rc" in
      0) prev="$c" ;;
      1) break ;;
      *) printf 'refuse SLH-BASELINE-UNRESOLVED git\n'; return 0 ;;
    esac
  done <<SLH_FRAME_EOF
$fp
SLH_FRAME_EOF
  if [[ -z "$prev" ]]; then printf 'refuse SLH-BASELINE-UNRESOLVED git\n'; return 0; fi
  # THE FRAME IS NEVER THE TIP FOR A COMMIT THE TIP REACHED SIDEWAYS. A branch
  # forked before the baseline, with the trunk merged INTO it and pushed as the trunk, carries
  # the declared commit only through the second parent of the merge, so the frame would be the tip
  # and the walk would read nothing. The merged shape of the upgrade is the same, so the audit
  # refuses it only where no remote trunk tip gives it a floor, and the refresh reports it.
  if ! fp="$(git -C "$repo" rev-parse --verify --quiet "${tip}^{commit}" 2>/dev/null)"; then
    printf 'refuse SLH-BASELINE-UNRESOLVED git\n'; return 0
  fi
  if [[ "$prev" == "$fp" && "$v" != "$fp" ]]; then printf 'refuse SLH-BASELINE-AT-TIP tip\n'; return 0; fi
  printf 'frame %s %s\n' "$prev" "$v"
}
# --- END THE BASELINE FRAME ---------------------------------------------------
# The verdict rule, read here and by the trunk audit, which sources this file.
#
# SCOPED: the block that decides is the FIRST qa-pass-1 fence at fence depth ZERO inside a
# Closing report section. The reader tracks fences the way the template stripper does (open on
# three or more backticks or tildes, close on a bare fence of the same character and at least
# the same length), and an opener inside another fence is CONTENT, so a block nested in a
# pasted verifier report cannot satisfy the check and an illustrative quote outside the
# Closing report cannot poison a real verdict.
#
# FIRST WINS. The Closing report owns ONE verdict; an illustrative block
# comes after the real one, and a revision edits the verdict in place, so a second block is
# read as an ordinary fence that neither satisfies nor poisons. Headings are read only at
# depth zero and the section ends at the next heading of the same or shallower level. A
# HEADING IS WHAT MARKDOWN SAYS A HEADING IS: at most three spaces of indent, one to six
# hashes, then space, tab or end of line, so an issue reference (#1234) or a shebang in a
# snippet does not close the section. The OPEN branch requires the same strict ATX shape as
# the close branch and the section-exists greps, since a loose open beside a strict close
# builds a section nothing can leave. Lines are CR-stripped at ingest. SETEXT headings are a
# KNOWN, PINNED limitation (ATX only; the suite pin makes a widening a judged decision).
# A tab-indented heading is a code block per markdown and fails the section-exists grep
# too, so its refusal names the section at both layers.
# The suite asserts the layers agree BY OUTCOME over a corpus, beside the byte-identity lockstep,
# because three identical readers can be three readers wrong together.
SLH_QA_PASS1_AWK='{ __l = $0; sub(/\r$/, "", __l); sub(/^[[:space:]]*/, "", __l); if (incmt) { if (index(__l, "-->")) incmt = 0; next } if (!fence && !inb && $0 ~ /^ ? ? ?<!--/ && !index(__l, "-->")) { incmt = 1; next } __c = substr(__l, 1, 1); if ((__c == "`" || __c == "~") && $0 ~ /^ ? ? ?[`~]/) { __m = 0; while (substr(__l, __m + 1, 1) == __c) __m++; __raw = substr(__l, __m + 1); __r = __raw; gsub(/[[:space:]]/, "", __r); if (__m >= 3 && !(__c == "`" && index(__raw, "`"))) { if (inb) { if (__c == qch && __m >= qlen && __r == "") { inb = 0; qa_seen = 1; next } } else if (fence) { if (__c == fch && __m >= flen && __r == "") { fence = 0; next } } else { if (__r == "qa-pass-1" && inclose && !qa_seen) { inb = 1; qch = __c; qlen = __m; n = 0; bad = 0; next } fence = 1; fch = __c; flen = __m; next } } } if (fence) next; if (inb) { l = $0; sub(/^[[:space:]]+/, "", l); sub(/[[:space:]]+$/, "", l); if (l == "") next; if (l ~ /^[A-Za-z0-9._-]+[[:space:]]*:[[:space:]]*(PASS|PARTIAL|FAIL)$/) n++; else bad = 1; next } if (__c == "#" && $0 ~ /^ ? ? ?#/) { __lev = 0; while (substr(__l, __lev + 1, 1) == "#") __lev++; __hn = substr(__l, __lev + 1, 1); if (__lev <= 6 && (__hn == " " || __hn == "\t") && __l ~ /^#+[ \t]+Closing report/) { inclose = 1; clevel = __lev } else if (__lev <= 6 && (__hn == "" || __hn == " " || __hn == "\t") && inclose && __lev <= clevel) inclose = 0 } } END { if (incmt) print "unclosed-comment"; else if (inb) print "unclosed"; else if (!qa_seen) print "none"; else if (bad) print "malformed"; else if (n == 0) print "empty"; else print "ok" }'

# THE CLOSE REVIEW BLOCK, read here and by the trunk audit, which sources this file.
#
# The verdict of the close-reviewer agent is a STRUCTURE for the reason of the qa-pass-1 block: a pattern
# over prose cannot decide it. The block is the FIRST close-review fence at depth zero AFTER the
# Closing report heading, fences, comments and the end of the section read as the qa-pass-1 reader
# reads them. THE HEADINGS OF A PASTED REPORT STAY CONTENT:
# a pasted heading and a real later section are the same bytes, so /setlist:checkpoint pastes
# each report inside a four-backtick fence, and a block found after a heading that ended the
# section is refused with both lines named, never reported absent.
# THE SECTION AND THE FENCE ARE READ AS MARKDOWN READS THEM. Only a heading that IS
# "Closing report" opens the section (the template parenthetical and closing hashes allowed),
# so a decoy "## Closing report contract" cannot pre-empt the real section under first-wins.
# The info string is compared trimmed, never squeezed ("close - review" is a `close` block to
# every renderer). A block no reader reached because an ordinary fence above it was left open
# is refused with that fence named by line (by the count the reader keeps), never read as absent.
# Every line inside the block is one of five shapes:
#   round <1|2>: PASS|FAIL|SKIP-DOCS-ONLY            the verdict of the reviewer for the round
#   effort: low|medium|high|xhigh|max                optional, once per reviewed round:
#                                                    the effort the review was asked to run at
#   <criterion>: PASS|PARTIAL|FAIL                   one per criterion, the qa-pass-1 grammar
#   <id> | <criterion or -> | BLOCKER|MAJOR|MINOR | <path>:<line> | <what> | <fix>
#   verdict: ACCEPTED-BY-HUMAN <id>...               the decision of the human at the cap
# Any other line refuses, never skips. Rounds run 1 then 2, never a third (the cap of the loop); a
# finding without a file and a line is not a finding; a reviewed round carries at least one
# criterion verdict; a round reading PASS beside a FAIL criterion or a finding at MAJOR or above
# disagrees with itself and refuses, naming the disagreement; SKIP-DOCS-ONLY is round 1 and the
# only round, and carries nothing. The line of the human comes last, only after a round 2 reading
# FAIL, and names every round-2 finding at MAJOR or above and nothing round 2 does not carry, so
# the verdict of the reviewer stays verbatim beside the override instead of under it. ONE LINE out,
# its first word the token: none | unclosed | unclosed-comment | empty | malformed <why>
# | pass | fail | skip | accepted.
SLH_CLOSE_REVIEW_AWK='{ __l = $0; sub(/\r$/, "", __l); sub(/^[[:space:]]*/, "", __l); if (incmt) { if (index(__l, "-->")) incmt = 0; next } if (!fence && !inb && $0 ~ /^ ? ? ?<!--/ && !index(__l, "-->")) { incmt = 1; next } __c = substr(__l, 1, 1); if ((__c == "`" || __c == "~") && $0 ~ /^ ? ? ?[`~]/) { __m = 0; while (substr(__l, __m + 1, 1) == __c) __m++; __raw = substr(__l, __m + 1);
 __r = __raw; gsub(/[[:space:]]/, "", __r); __ti = __raw; sub(/^[ \t]+/, "", __ti); sub(/[ \t]+$/, "", __ti); if (__m >= 3 && !(__c == "`" && index(__raw, "`"))) { if (inb) { if (__c == qch && __m >= qlen && __r == "") { inb = 0; seen = 1; next } } else if (fence) { if (__c == fch && __m >= flen && __r == "") { fence = 0; next } if (__ti == "close-review" && inclose && !seen && !nin) { nin = NR;
 ninl = fline; nint = ftext } } else { if (__ti == "close-review" && inclose && !seen) { inb = 1; qch = __c; qlen = __m; next } if (__ti == "close-review" && !inclose && endl && !seen && !late) late = NR; fence = 1; fch = __c; flen = __m; fline = NR; ftext = substr(__l, 1, 40); next } } } if (fence) next; if (inb) { l = $0; sub(/^[[:space:]]+/, "", l); sub(/[[:space:]]+$/, "", l); if (l == "" ||
 bad != "") next; if (acc) { bad = "a line after the ACCEPTED-BY-HUMAN verdict"; next } if (l ~ /^round[ \t]+[0-9]+[ \t]*:[ \t]*(PASS|FAIL|SKIP-DOCS-ONLY)$/) { __n = l; sub(/^round[ \t]+/, "", __n); sub(/[ \t]*:.*$/, "", __n); __n = __n + 0; __t = l; sub(/^[^:]*:[ \t]*/, "", __t); if (__n > 2) bad = "a third round"; else if (__n != nr + 1) bad = "round " __n " out of order"; else if (nr >= 1 &&
 (vword[1] == "SKIP-DOCS-ONLY" || __t == "SKIP-DOCS-ONLY")) bad = "SKIP-DOCS-ONLY beside another round"; else { nr = __n; vword[nr] = __t } next } if (l ~ /^verdict[ \t]*:/) { if (l !~ /^verdict[ \t]*:[ \t]*ACCEPTED-BY-HUMAN([ \t]|$)/) { bad = "a verdict line other than ACCEPTED-BY-HUMAN"; next } if (nr != 2) { bad = "ACCEPTED-BY-HUMAN outside round 2"; next } if (vword[2] != "FAIL") {
 bad = "ACCEPTED-BY-HUMAN beside round 2 reading " vword[2]; next } __ids = l; sub(/^verdict[ \t]*:[ \t]*ACCEPTED-BY-HUMAN[ \t]*/, "", __ids); __k = split(__ids, __a, /[ \t]+/); if (__k == 0) { bad = "ACCEPTED-BY-HUMAN names no finding"; next } for (__i = 1; __i <= __k; __i++) { if (__a[__i] !~ /^[A-Za-z0-9._-]+$/) { bad = "ACCEPTED-BY-HUMAN names something that is not a finding id";
 next } acc_id[__a[__i]] = 1; acc_list = acc_list " " __a[__i] } acc = 1; next } if (nr == 0) { bad = "a line before the first round header"; next } if (vword[nr] == "SKIP-DOCS-ONLY") { bad = "a SKIP-DOCS-ONLY round that carries lines"; next } if (l ~ /^[A-Za-z0-9._-]+[ \t]*:[ \t]*(PASS|PARTIAL|FAIL)$/) { cn[nr]++; if (l ~ /FAIL$/ && cf[nr] == "") { __cn = l; sub(/[ \t]*:.*$/, "", __cn);
 cf[nr] = __cn } next } if (l ~ /^effort[ \t]*:/) { if (l !~ /^effort[ \t]*:[ \t]*(low|medium|high|xhigh|max)$/) { bad = "an effort line whose level is not low, medium, high, xhigh or max"; next } if (eff[nr] != "") { bad = "two effort lines in round " nr; next } eff[nr] = l; next } if (index(l, "|")) { __k = split(l, __f, "|"); if (__k < 6) { bad = "a finding line with fewer than six fields";
 next } for (__i = 1; __i <= 5; __i++) { sub(/^[ \t]+/, "", __f[__i]); sub(/[ \t]+$/, "", __f[__i]) } __fx = __f[6]; for (__i = 7; __i <= __k; __i++) __fx = __fx "|" __f[__i]; sub(/^[ \t]+/, "", __fx); sub(/[ \t]+$/, "", __fx); if (__f[1] !~ /^[A-Za-z0-9._-]+$/) { bad = "a finding whose id is not a bare identifier"; next } if (__f[2] !~ /^([A-Za-z0-9._-]+|-)$/) {
 bad = "finding " __f[1] " names no criterion"; next } if (__f[3] !~ /^(BLOCKER|MAJOR|MINOR)$/) { bad = "finding " __f[1] " has no severity"; next } if (__f[4] !~ /^[^ \t|]+:[0-9]+$/) { bad = "finding " __f[1] " has no file and line"; next } if (__f[5] == "" || __fx == "") { bad = "finding " __f[1] " says no what or no fix"; next } __key = nr SUBSEP __f[1]; if (__key in fid) {
 bad = "finding " __f[1] " appears twice in round " nr; next } fid[__key] = __f[3]; if (__f[3] != "MINOR") { if (mj[nr] == "") mj[nr] = __f[1] " " __f[3]; if (nr == 2) mj2[__f[1]] = __f[3] } next } bad = "a line that is not a round header, a criterion verdict, a finding or the human verdict"; next } if (__c == "#" && $0 ~ /^ ? ? ?#/) { __lev = 0; while (substr(__l, __lev + 1, 1) == "#") __lev++;
 __hn = substr(__l, __lev + 1, 1); if (__lev <= 6 && (__hn == " " || __hn == "\t") && __l ~ /^#+[ \t]+Closing report([ \t]+\(.*\))?[ \t]*(#+[ \t]*)?$/) { inclose = 1; clevel = __lev } else if (__lev <= 6 && (__hn == "" || __hn == " " || __hn == "\t") && inclose && __lev <= clevel) { inclose = 0; endl = NR; endh = substr(__l, 1, 60) } } } END { if (incmt) { print "unclosed-comment";
 exit } if (inb) { print "unclosed"; exit } if (!seen && nin) { print "malformed the close-review fence at line " nin " opens inside a fence opened at line " ninl " (" nint ") that is not closed before it, so it is read as content of that fence"; exit } if (!seen && late) {
 print "malformed the close-review fence at line " late " sits after the heading \"" endh "\" at line " endl ", which ends the Closing report section; a report pasted into the Closing report goes inside a fence, where its headings are content"; exit } if (fence && !seen) {
 print "malformed an unclosed fence opened at line " fline " (" ftext ") runs to the end of the spec, so no block after it is read"; exit } if (!seen) { print "none"; exit } if (bad != "") { print "malformed " bad; exit } if (nr == 0) { print "empty"; exit } for (__i = 1; __i <= nr; __i++) { if (vword[__i] == "SKIP-DOCS-ONLY") continue; if (cn[__i] == 0) {
 print "malformed round " __i " carries no criterion verdict"; exit } if (vword[__i] == "PASS" && mj[__i] != "") { print "malformed round " __i " reads PASS beside " mj[__i]; exit } if (vword[__i] == "PASS" && cf[__i] != "") { print "malformed round " __i " reads PASS beside criterion " cf[__i] " FAIL"; exit } } if (acc) { __k = split(acc_list, __a, " "); for (__i = 1; __i <= __k; __i++) {
 __key = 2 SUBSEP __a[__i]; if (!(__key in fid)) { print "malformed ACCEPTED-BY-HUMAN names " __a[__i] ", which round 2 does not carry"; exit } } for (__x in mj2) if (!(__x in acc_id)) { print "malformed ACCEPTED-BY-HUMAN leaves round 2 finding " __x " " mj2[__x] " unaccepted"; exit } print "accepted"; exit } if (vword[nr] == "PASS") print "pass"; else if (vword[nr] == "FAIL") print "fail";
 else print "skip" }'

# A RULE IN FORCE BY THE VERSION OF THE CLOSE ITSELF, shared so the gate and the audit
# (which reads this one) date one rule the same way. Exit 0 when v (a plugin
# version) is at least want (major.minor). An empty or unreadable version is not in force:
# the direction of the pre-rule exemption, stated rather than hidden.
# ONE GRAMMAR FOR A STAMP, read by both version programs, this one and
# SLH_VERSION_DOWN_AWK below, because two anchors let one stamp read as readable to the down
# check and unreadable to every dated rule. Two or three numbers and nothing after: "2.16 ",
# 2.16-x, 9.0rc and 2.16.0-rc1 are unreadable; a release stamp is never a pre-release spelling.
SLH_VERSION_RE='^[0-9]+\.[0-9]+(\.[0-9]+)?$'
# THE STAMP REACHES AWK THROUGH ENVIRON: awk -v decodes backslash escapes, so
# 2\.16.0 would arrive as 2.16.0 and pass the anchor. ENVIRON is not decoded, and every site
# calls the programs through slh_version_at_least and slh_version_down below.
# fail-open-ok: every exit below is the answer of the awk program (0 in force, 1 not), never the hook verdict.
SLH_VERSION_AT_LEAST_AWK='BEGIN { v = ENVIRON["SLH_VER_V"]; want = ENVIRON["SLH_VER_WANT"]; if (v !~ /'"$SLH_VERSION_RE"'/) exit 1; split(v, a, /[.]/); split(want, w, /[.]/); if (a[1] + 0 > w[1] + 0) exit 0; if (a[1] + 0 == w[1] + 0 && a[2] + 0 >= w[2] + 0) exit 0; exit 1 }'

# A FENCED EXAMPLE IS NOT A CLOSING REPORT, stated ONCE here because it has two callers:
# slh_verify_close and the lifecycle detector below, which reads it rather than a private
# copy. It moved out of slh_verify_close on 2026-08-26; the value is unchanged, byte for byte,
# and the reasoning for what it strips stays at its use site in that function. The trunk
# audit reads this one.
SLH_TEMPLATE_FENCE_AWK='function __f(k,  i){ if(k) for(i=1;i<=n;i++) print b[i]; n=0 } { __l=$0; sub(/\r$/,"",__l); sub(/^[[:space:]]*/,"",__l); if (incmt) { __cb[++__cn]=$0; if (index(__l, "-->")) { incmt = 0; __cn=0 } next } if (!fence && $0 ~ /^ ? ? ?<!--/ && !index(__l, "-->")) { incmt = 1; __cn=0; __cb[++__cn]=$0; next } __c=substr(__l,1,1); if ((__c=="`" || __c=="~") && $0 ~ /^ ? ? ?[`~]/) { __m=0; while(substr(__l,__m+1,1)==__c) __m++; __raw=substr(__l,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=3 && !(__c=="`" && index(__raw,"`"))) { if (!fence) { fence=1; fch=__c; flen=__m; n=0; t=0; b[++n]=$0; next } else if (__c==fch && __m>=flen && __r=="") { fence=0; b[++n]=$0; __f(!t); next } } } if (fence) { b[++n]=$0; if($0 ~ /^ ? ? ?#+[ \t]+Closing report/) t=1; next } print } END { if(fence) __f(!t); if(incmt) for(__ci=1;__ci<=__cn;__ci++) print __cb[__ci] }'

# A HEADING IS WHAT MARKDOWN SAYS A HEADING IS, IN THE FOURTH READER TOO: one definition,
# used by every reader in this file, so no two readers disagree about a heading.
SLH_CLOSING_REPORT_RE=$'^ {0,3}#{1,6}[ \t]+Closing report'

# THE LIFECYCLE DETECTOR READS AS THE OTHER READERS DO (the index, the template stripper, one heading form), because a raw diff grep refused a quoted template.
slh_lifecycle_added() { # slh_lifecycle_added <proj> <states-re> <spec-path...> -> 0 when this change ADDS a live lifecycle line
  local proj="$1" states_re="$2"; shift 2
  local f live added __ldiff st
  for f in "$@"; do
    [ -n "$f" ] || continue
    # A path with no index version (a deletion) has no live text, and a removed
    # Status line was never an added one. The old detector read added lines only
    # for the same reason.
    # fail-open-ok: no live lifecycle line in this spec is nothing to pair with an inventory row.
    live="$(slh_index_show "$proj" "$f")" || { SLH_REFUSED=1; return 1; }
    st=0; slh_filter "$SLH_TEMPLATE_FENCE_AWK" "$live" || st=2
    [ "$st" -ne 0 ] || live="$(grep -E "^Status:[[:space:]]*(${states_re})|${SLH_CLOSING_REPORT_RE}" <<< "$SLH_FILTERED")" || st=$?
    [ "$st" -le 1 ] || { slh_awk_stopped "the staged $f"; return 1; }
    [ -n "$live" ] || continue
    # THE SAME RENDERING AND FLAGS AS THE SCANS, and the git status is read: a detector that could not run cannot say "no lifecycle line".
    if ! __ldiff="$(GIT_LITERAL_PATHSPECS=1 git -C "$proj" diff --cached --text --unified=0 --no-color --no-ext-diff --no-textconv -- "$f" 2>/dev/null)" || [ -z "$__ldiff" ]; then # a staged path prints a header at the least
      slh_refuse "SLH-SCAN-FILTER-FAILED" "git could not render the staged diff of %n, so the lifecycle detector read nothing and cannot tell whether this commit changes a spec's lifecycle state. A reader that could not run has not passed. Next: run git diff --cached -- %n here to see the error." "$f" "$f"
      return 1
    fi
    # fail-open-ok: a file whose staged diff adds nothing adds no lifecycle line.
    slh_filter '/^[+]/ && !/^[+][+][+]/ { print substr($0, 2) }' "$__ldiff" || { slh_awk_stopped "the staged $f"; return 1; }
    added="$SLH_FILTERED"; [ -n "$added" ] || continue
    # A multi-line `live` cannot be passed to grep -F as one pattern argument
    # without matching the JOINED text, so the set test is done line by line.
    while IFS= read -r __lline; do
      [ -n "$__lline" ] || continue
      case $'\n'"$added"$'\n' in *$'\n'"$__lline"$'\n'*) return 0 ;; esac
    done <<EOF
$live
EOF
  done
  return 1
}

# CONTENT SCANNING, BOUND TO CONTENT RATHER THAN TO AN OPERATION, because cherry-pick, rebase, am and merge commit without firing pre-commit.
SLH_EMDASH="$(printf '\342\200\224')"
# THE SECRET SCAN: provider key shapes and a high-entropy literal on a secret-named key; a reference to a
# secret passes when its parts read as names (litrun below). The provider classes are grep -E (an interval
# is POSIX ERE in every grep; an awk without intervals would read the braces literally and miss a key in
# silence); awk reads the URL class and the keyed rule, whose lengths need no interval. Each class is
# bounded on the left.
SLH_SHAPED_B='(^|[^A-Za-z0-9])'
SLH_SHAPED_CLASSES=(
  "an AWS access key id|${SLH_SHAPED_B}(A3T[A-Z0-9]|AKIA|ASIA|ABIA|ACCA)[A-Z0-9]{16}([^A-Za-z0-9]|\$)"
  "a GitHub token|${SLH_SHAPED_B}(gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,})"
  "a Stripe secret key|${SLH_SHAPED_B}[sr]k_(live|test)_[A-Za-z0-9]{16,}"
  "a Slack token|${SLH_SHAPED_B}(xox[abposr]-[A-Za-z0-9-]{10,}|xoxe-[0-9]+-[A-Za-z0-9-]{10,}|xapp-[0-9]+-[A-Za-z0-9-]{10,})"
  "a Slack webhook address|[Hh][Oo][Oo][Kk][Ss][.][Ss][Ll][Aa][Cc][Kk][.][Cc][Oo][Mm](:[0-9]+)?[\\]?/(services|workflows|triggers)[\\]?/[\\A-Za-z0-9_/-]{20,}"
  "a Google API key|${SLH_SHAPED_B}AIza[0-9A-Za-z_-]{35}([^A-Za-z0-9_-]|\$)"
  "a private key|-----BEGIN ([A-Z0-9]+ )*PRIVATE KEY( BLOCK)?-----"
  "a JSON web token|(^|[^A-Za-z0-9_-])eyJ[A-Za-z0-9_-]{10,}[.]eyJ[A-Za-z0-9_-]{10,}[.][A-Za-z0-9_-]{10,}"
)
SLH_SHAPED_AWK='
# A KEY IS READ AS namedk() READS IT, lowercased with "-" as "_", from its last twenty-four characters (the
# longest name it tests is twenty-two: a secret word, an underscore and the name of an environment). It is built one character at a time here: on BWK awk a gsub() allocates a
# buffer the size of the longest record read, so one per key on a long line was a square.
function namedk(k) { return k ~ /(api_?key|secret|secret_?key|password|passwd|token|private_?key|access_?key)(_(prod|production|dev|development|staging|stage|test|qa|uat|live|local|sandbox))?$/ }
function cls(a, s,   i) { for (i = 1; i <= length(s); i++) a[substr(s, i, 1)] = 1 }
BEGIN { up = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"; lo = "abcdefghijklmnopqrstuvwxyz"; dg = "0123456789"
  cls(cN, up lo dg "_.-"); cls(cS, up lo dg "+.-"); cls(cL, up lo); cls(cD, dg); cls(cU, up); cls(cW, up lo dg "_")
  cls(cI, up lo dg "_."); cls(cJ, up lo "_"); cls(cC, up "_"); cls(cA, lo); cls(cR, lo dg "+.-"); cls(cF, "][(){}<>$%")
  cls(cP, "{(" up lo "_"); cls(cT, " \t\r;,)"); cls(cV, "/@ \t:"); cls(cB, "@ \t"); cls(cX, "\"\047`(){};=#,")
  for (i = 1; i <= 26; i++) LOW[substr(up, i, 1)] = substr(lo, i, 1) }
# THE LINE AS FIXED CHUNKS: chunk k holds characters 64k-63 to 64k, cut by halving at multiples of 64,
# so no string operation below reads the whole line more than a constant number of times.
function mkchunks(s, n,   m, i, k, nb, h, more) { split("", K); split("", P); split("", PL); split("", Q); split("", QL)
  m = 1; P[1] = s; PL[1] = n; more = (n > 64)
  while (more) { more = 0; k = 0
    for (i = 1; i <= m; i++) {
      if (PL[i] > 64) { nb = int((PL[i] + 63) / 64); h = 64 * int(nb / 2)
        Q[++k] = substr(P[i], 1, h); QL[k] = h; Q[++k] = substr(P[i], h + 1); QL[k] = PL[i] - h
        if (h > 64 || PL[i] - h > 64) more = 1 }
      else { Q[++k] = P[i]; QL[k] = PL[i] } }
    split("", P); split("", PL); for (i = 1; i <= k; i++) { P[i] = Q[i]; PL[i] = QL[i] } split("", Q); split("", QL); m = k }
  for (i = 1; i <= m; i++) K[i] = P[i]
  split("", P); split("", PL); return m }
function ch(i) { if (i < 1 || i > NL) return ""; return substr(K[int((i - 1) / 64) + 1], (i - 1) % 64 + 1, 1) }
# The next position at or after x holding a character of the class a (its cache named by w); 0 when
# none. Each cache is read at increasing x, so every scan starts past the last answer.
function nextin(a, w, x,   i) { if ((w, "f") in NX && x >= NX[w, "f"] && x <= NX[w, "a"]) return (NX[w, "a"] > NL) ? 0 : NX[w, "a"]
  for (i = x; i <= NL && !(ch(i) in a); i++) ; NX[w, "f"] = x; NX[w, "a"] = i; return (i > NL) ? 0 : i }
function nextch(q, x,   i) { if ((q, "f") in NX && x >= NX[q, "f"] && x <= NX[q, "a"]) return (NX[q, "a"] > NL) ? 0 : NX[q, "a"]
  for (i = x; i <= NL && ch(i) != q; i++) ; NX[q, "f"] = x; NX[q, "a"] = i; return (i > NL) ? 0 : i }
function nextpair(x,   i, c) { if (("p", "f") in NX && x >= NX["p", "f"] && x <= NX["p", "a"]) return NX["p", "a"]
  for (i = x; i < NL; i++) { if (ch(i) == "$") { c = ch(i + 1); if (c == "{" || c == "(") break } }
  if (i >= NL) i = NL + 1; NX["p", "f"] = x; NX["p", "a"] = i; return i }
# Is there a character outside [A-Za-z0-9_] in [x, y]? A cache per y, read at a growing x.
function nonw(x, y,   i) { if (x > y) return 0
  if (y in WZ) { if (WZ[y] > 0) return WZ[y] >= x; if (x >= WB[y]) return 0 }
  for (i = y; i >= x && (ch(i) in cW); i--) ; if (i >= x) { WZ[y] = i; return 1 } WZ[y] = 0; WB[y] = x; return 0 }
# The URL rule at the "://" at o: 1 when it carries a password that is no reference.
# THE PASSWORD IS READ FOR A REFERENCE, NOT THE AUTHORITY (spec 0237, fix round 5, leg 6 F11, the validator C49 item
# 2h): a username that is a reference exempted the literal password after it. A ${...} or $(...) username ends at its
# closing bracket, and the colon of the password is read after it.
# A PORT IS DIGITS AND THEN A "/": digits and then a "?"
# or a "#" read as a port too, so a password of digits and then a "#" before the "@" committed, which v2.15.0 refused.
# A "?" or "#" arm holds only where no "@" follows in the token, and the "@" at j always does, so only the "/" arm is
# left: a port, a path and a later "@" is the declared trade of the changelog. No example URL is written here:
# this file is committed in every instance, and its own scan reads it.
function urlat(o,   a, b, c, j, f, l, L, p, e, u) { a = o + 3; e = a
  if (ch(a) == "$" && ch(a + 1) == "{") { e = nextch("}", a + 2); if (!e) return 0; e++ }
  else if (ch(a) == "$" && ch(a + 1) == "(") { e = nextch(")", a + 2); if (!e) return 0; e++ }
  b = nextin(cV, "V", e)
  # THE USERINFO ENDS AT THE LAST AT SIGN BEFORE THE HOST: an at sign in the username is passed,
  # so the password after the next colon is read.
  # A password after such a username holds no slash: a git address pinned to a ref (git@host:org/repo.git@v1) is no
  # password.
  u = 0; while (b && ch(b) == "@") { b = nextin(cV, "V", b + 1); u = 1 }
  if (!b || ch(b) != ":") return 0
  if (u && (c = nextin(cV, "V", b + 1)) && ch(c) == "/") return 0
  j = nextin(cB, "B", b + 1); if (!j || ch(j) != "@" || j < b + 2) return 0
  if (nextpair(b + 1) <= j - 2) return 0
  f = ch(b + 1); l = ch(j - 1); L = j - 1 - b
  if (f == "$") return 0
  if (f == "{" && l == "}" && L >= 2) return 0
  if (f == "<" && l == ">" && L >= 2) return 0
  if (L == 2 && f == "%" && l == "s") return 0
  if (f == "%" && L >= 5 && ch(b + 2) == "(" && ch(j - 2) == ")" && l == "s" && !nonw(b + 3, j - 3)) return 0
  if (f == "%" && L >= 3 && l == "%" && (ch(b + 2) in cJ) && !nonw(b + 3, j - 2)) return 0
  if (f in cD) { p = b + 1; while (ch(p) in cD) p++; if (p <= j - 1 && ch(p) == "/") return 0 }
  return 1 }
# lit() for every start in g[1..k], each value running to ve; one backward pass, so values that are
# suffixes of one run cost the run once. 1 when one of them is a high-entropy literal.
# A REFERENCE IS A VALUE WHOSE PARTS READ AS NAMES. A path or a dotted name passes when each of its parts, split at
# a dot or a slash, has fewer than four places where a letter meets a digit (sg and sm count them, ns the slashes),
# and no part of sixteen characters or more reads as a literal standing alone as the same value; a part with four or
# more meets reads as a literal too. A quoted path passes with a directory and a name, two slashes; a dotted name
# passes unquoted alone (q is 0), since a quoted string is a literal.
# A VALUE IS ALSO READ WHOLE: it reads as a literal when it holds two
# lone lowercase letters (lw: a lowercase letter with a capital or a digit on each side), or six places where a
# letter meets a digit (wm), or one lone lowercase letter and three such meets, or, with no digit in it, one lone
# lowercase letter and two capitals side by side (uq).
# The path arm, the dotted arm and the no-digit exemption pass a value only when it does not. The counters run in
# the same backward pass and are never reset at a separator.
# A PART READS AS IT WOULD READ ALONE, IN THE SAME PASS: as the backward pass crosses a dot or a slash, the part to its
# right (pe is its end) is complete, and partlit reads it once as a whole value, quoted as the whole value is; fl
# turns to 1 when any such part reads as a literal. A start where a reference arm would pass is a literal when fl is 1;
# otherwise its own first part is still open, so the start is held (GP) and read with the others of that part in one
# partlit call when the part closes. Each part is read at most twice however many starts the run carries, so the line
# stays linear. A part holds no dot and no slash, so neither reference arm can answer for it inside partlit.
function partlit(g, n, e, q) { return litrun(g, n, e, q) }
function litrun(g, k, ve, q,   lw, wm, uq, nn, wl, i, t, c, nx, L, hb, hd, hl, fb, qp, dv, dot, cv, nsr, nir, cve, cnt, kk, e, r, pk, pc, po, sg, sm, ns, pe, fl, np, j) {
  if (k < 1 || ve < g[1]) return 0
  split("", cnt); hb = hd = hl = fb = qp = dv = dot = cv = sg = sm = ns = 0; nsr = nir = 0; nx = ""; cve = ch(ve); t = k
  pe = ve; fl = 0; np = 0
  while (t >= 1 && g[t] > ve) t--
  pk = int((ve - 1) / 64) + 1; pc = K[pk]; po = (ve - 1) % 64 + 1
  for (i = ve; i >= g[1]; i--) { if (po < 1) { pk--; pc = K[pk]; po = 64 } c = substr(pc, po, 1); po--; cnt[c]++
    if (c == "." || c == "/") {
      if (np > 0) { split("", G3); for (j = 1; j <= np; j++) G3[j] = GP[np - j + 1]; np = 0; if (partlit(G3, j - 1, pe, q)) return 1 }
      if (pe - i >= 16) { split("", G2); G2[1] = i + 1; if (partlit(G2, 1, pe, q)) fl = 1 }
      pe = i - 1 }
    if (c == " " || c == "\t") hb = 1
    if (c in cD) hd = 1
    if (c in cL) hl = 1
    if (c in cF) fb = 1
    if (nx != "" && ((c == "$" && (nx in cP)) || (c == "#" && nx == "{") || (c == "{" && nx == "{") || (c == "%" && (nx == "(" || nx == "{" || nx == "s")))) qp = 1
    if (!(c in cI)) dv = 1
    if (c == ".") { dot = 1; if (i == ve || !(nx in cJ)) dv = 1 }
    if (!(c in cC)) cv = 1
    if (c == "/") ns++
    if (c == "." || c == "/") { if (sg > sm) sm = sg; sg = 0 }
    else if (((c in cD) && (nx in cL)) || ((c in cL) && (nx in cD))) sg++
    if (((c in cD) && (nx in cL)) || ((c in cL) && (nx in cD))) wm++
    if ((nx in cA) && ((c in cU) || (c in cD)) && ((nn in cU) || (nn in cD))) lw++
    if ((c in cU) && (nx in cU)) uq++
    wl = (lw >= 2 || wm >= 6 || (lw >= 1 && wm >= 3) || (!hd && lw >= 1 && uq >= 1))
    while (t >= 1 && g[t] == i) { t--; L = ve - i + 1; r = 1
      if (L < 16 || hb) r = 0
      else if ((c in cA) && nsr > 0 && nsr + 2 <= ve && ch(nsr) == ":" && ch(nsr + 1) == "/" && ch(nsr + 2) == "/") r = 0
      else if ((!q || ns >= 2) && (sg > sm ? sg : sm) < 4 && (c == "/" || ((c == "." || c == "~") && nx == "/"))) { r = (fl || wl); if (!r && c == "~") GP[++np] = i }
      else if (!q && !dv && (sg > sm ? sg : sm) < 4 && (c in cJ) && dot) { r = (fl || wl); if (!r) GP[++np] = i }
      else if (!cv && (c in cU) && (cve in cU)) r = 0
      else if (q && (qp || (c == "<" && cve == ">") || ((c in cJ) && nir > 0 && nir <= ve - 1 && ch(nir) == "(" && cve == ")"))) r = 0
      else if (!q && fb) r = 0
      else if (!hl || (!hd && !wl)) r = 0
      else { e = 0; for (kk in cnt) e -= (cnt[kk] / L) * log(cnt[kk] / L); if (e / log(2) < 3.0) r = 0 }
      if (r) return 1 }
    if (!(c in cR)) nsr = i
    if (!(c in cI)) nir = i
    nn = nx; nx = c }
  if (np > 0) { split("", G3); for (j = 1; j <= np; j++) G3[j] = GP[np - j + 1]; if (partlit(G3, np, pe, q)) return 1 }
  return 0 }
# The keyed rule at the name run from r to x - 1; its last twenty-four characters are its key for namedk(). TC is the
# same key with a "_" before each capital that follows a lowercase letter, so a name written in camel case with an
# environment suffix is also read as its snake case spelling.
function tailk(r, rx,   i, c, tl, p) { tl = TC = ""; for (i = (r > rx - 24) ? r : rx - 24; i < rx; i++) { c = ch(i)
    if (c in LOW) { if (p in cA) TC = TC "_"; p = c; c = LOW[c] } else { p = c; if (c == "-") c = "_" } tl = tl c; TC = TC c } return tl }
# THE VALUE IS WHAT FOLLOWS THE ASSIGNMENT: a closing quote or bracket, a "?" or "!"
# before a ":", or a type may stand between the name and the operator. typedeq answers the "=" that ends a type
# region starting at p, or 0: at most 64 characters, a letter in it, none of the stops in cX before it (a comma ends a
# type, so the default of a later parameter is no value of the key, unless it stands inside angle brackets; the
# quote of a lifetime after an ampersand or an angle bracket is no stop), and not "==" or "=>". Its stop is found through a
# cache moved forward only, so the line is still read once. gotype holds the Go form to one word and a blank before the
# "=", so prose and a shell "local" are no declaration.
function typedeq(p,   e, k, d) { e = nextin(cX, "X", p)
  while (e && e - p <= 64) {
    if (ch(e) == "\047" && (ch(e - 1) == "&" || ch(e - 1) == "<") && (ch(e + 1) in cA)) { e = nextin(cX, "X", e + 1); continue }
    if (ch(e) != ",") break
    for (k = p; k < e; k++) { if (ch(k) == "<") d++; else if (ch(k) == ">") d-- }
    if (d <= 0) break; d = 0; e = nextin(cX, "X", e + 1) }
  if (!e || ch(e) != "=" || e - p > 64) return 0
  k = ch(e + 1); if (k == "=" || k == ">") return 0
  for (k = p; k < e && !(ch(k) in cL); k++) ; return (k < e) ? e : 0 }
function gotype(p, e,   k) { if (ch(e - 1) != " " && ch(e - 1) != "\t") return 0
  for (k = p; k < e && ch(k) != " " && ch(k) != "\t"; k++) ;
  for (; k < e; k++) if (ch(k) != " " && ch(k) != "\t") return 0
  return 1 }
# The value read from s, the first character after the operator: a quoted value at once, unquoted starts batched to
# the next end of a value and read together. 1 when it reads as a literal.
function valat(s,   c, qp) { c = ch(s); while (c == " " || c == "\t") { s++; c = ch(s) }
  if ((c == "\"" || c == "\047") && ch(s + 1) == c && ch(s + 2) == c) s += 2
  if (c == "\"" || c == "\047" || c == "`") { qp = nextch(c, s + 1); if (!qp) return 0
    split("", G1); G1[1] = s + 1; return litrun(G1, 1, qp - 1, 1) }
  if (c == "=" || c == "") return 0
  if (GK > 0 && s < GE) { G[++GK] = s; return 0 }
  if (GK > 0 && litrun(G, GK, GE - 1, 0)) { GK = 0; return 1 }
  GE = nextin(cT, "T", s); if (!GE) GE = NL + 1; split("", G); G[1] = s; GK = 1; return 0 }
# Before the operator a subscript or an array size (blanks before or inside the brackets of a size), a closing brace
# and an accessor block between braces are passed. A quoted name as the first argument of a call, a comma and a quoted
# value read that value; a Go list of two names, a type and "=" reads the first, as do two names and ":=" at the start
# of a line and const, two names and "=".
# A Go list is read only at the start of a line or after var or const, so a parameter list is no Go list.
# A triple quote opens a value that ends at the next quote. A keyed line ending in a backslash after its operator is
# read alone and with the next line, once: a carriage return may stand before the line end, and where the first line
# carries the "+" of an added line the next line is joined without its own.
# After a ":" the plain value is read first and the typed one after it, so the typed reading only adds; a Go
# declaration (a blank and a letter after the name) has only the typed one, and its name is tested first.
function keyat(x, r,   c, ol, rx, y, qn, p, w) { rx = x; c = ch(x); qn = 0; if (c == "\"" || c == "\047") { qn = (ch(r - 1) == c); x++; c = ch(x) }
  if (c == " " || c == "\t") { for (y = x; ch(y) == " " || ch(y) == "\t"; y++) ; if (ch(y) == "[") { for (p = y + 1; (ch(p) in cD) || ch(p) == " "; p++) ; if (ch(p) == "]") { x = y; c = "[" } } }
  if (c == "[") { x++; while ((ch(x) in cD) || ch(x) == " ") x++; c = ch(x) }
  while (c == " " || c == "\t") { x++; c = ch(x) }
  if (c == "{") { for (y = x + 1; (ch(y) in cL) || ch(y) == ";" || ch(y) == " "; y++) ; if (ch(y) == "}") { x = y; c = "}" } }
  if (c == "]" || c == "}") { x++; c = ch(x); while (c == " " || c == "\t") { x++; c = ch(x) } }
  if ((c == "?" || c == "!") && ch(x + 1) == ":") { x++; c = ":" }
  if (c == ":") ol = (ch(x + 1) == "=") ? 2 : 1
  else if (c == "=") ol = (ch(x + 1) == ">") ? 2 : 1
  else if (x > rx && (c in cJ)) ol = 0
  else if (c == ",") ol = 3
  else return 0
  if (!namedk(tailk(r, rx)) && !namedk(TC)) return 0
  if (ol == 3) { if (qn) { for (y = r - 2; ch(y) == " "; y--) ; if (ch(y) != "(") return 0 }
    for (y = x + 1; ch(y) == " "; y++) ; c = ch(y)
    if (qn) return (c == "\"" || c == "\047") ? valat(y) : 0
    for (p = r - 1; ch(p) == " " || ch(p) == "\t"; p--) ; for (w = ""; ch(p) in cW; p--) w = ch(p) w
    if ((w != "" || p > 1 || (p == 1 && ch(1) != "+")) && w != "var" && w != "const") return 0
    if (!(c in cW)) return 0; while (ch(y) in cW) y++; while (ch(y) == " ") y++
    if (ch(y) == ":" && ch(y + 1) == "=" && w == "") return valat(y + 2)
    if (ch(y) == "=" && ch(y + 1) != "=" && w == "const") return valat(y + 1)
    if (!(ch(y) in cL)) return 0; while ((ch(y) in cW) || ch(y) == ".") y++; while (ch(y) == " ") y++
    return (ch(y) == "=" && ch(y + 1) != "=") ? valat(y + 1) : 0 }
  if (ol == 0) { y = typedeq(x); return (y && gotype(x, y)) ? valat(y + 1) : 0 }
  if (valat(x + ol)) return 1
  if (ol == 1 && c == ":") { y = typedeq(x + 1); if (y) return valat(y + 1) }
  return 0 }
{ line = (jn != "") ? jn ((jp && substr($0, 1, 1) == "+") ? substr($0, 2) : $0) : $0; j1 = (jn != ""); jn = ""
  if (!j1 && line ~ /[=:][ \t]*\\[ \t\r]*$/ && tolower(line) ~ /api[-_]?key|secret|passw(or)?d|token|private[-_]?key|access[-_]?key/) { sub(/\\[ \t\r]*$/, "", line); jn = line; jp = (substr(line, 1, 1) == "+") }
  NL = length(line)
  uu = (index(line, "://") && index(line, "@"))
  kk = (tolower(line) ~ /api[-_]?key|secret|passw(or)?d|token|private[-_]?key|access[-_]?key/)
  # THE KEYED RULE NEEDS AN OPERATOR: keyat answers only after a "=" or a ":", or a quoted name and a comma (blanks
  # may stand between them), so a line naming a secret word with none of them is read by nothing here.
  if (kk && !index(line, "=") && !index(line, ":") && line !~ /["\047][ \t]*,/) kk = 0
  if (!uu && !kk) next
  # EACH LINE IS READ IN TIME LINEAR IN ITS LENGTH: the line is
  # read one character at a time from fixed chunks, every lookup moves forward from the last, and a value
  # that is a suffix of another is scored in the same backward pass. What the rules decide is the program
  # as it stood before the round (7e4a8b41), read without a regular expression over the line.
  m = mkchunks(line, NL); split("", NX); split("", WZ); split("", WB); split("", G)
  GK = 0; GE = 0; uh = 0; kh = 0; sl = 0; rs = 0
  for (ci = 1; ci <= m && !uh; ci++) { pc = K[ci]; pn = length(pc); base = (ci - 1) * 64
    for (cj = 1; cj <= pn; cj++) { c = substr(pc, cj, 1)
      if (uu) { if (c == ":" && sl && ch(base + cj + 1) == "/" && ch(base + cj + 2) == "/" && urlat(base + cj)) { uh = 1; break }
        if (c in cS) { if (!sl && (c in cL)) sl = 1 } else sl = 0 }
      if (kk && !kh) { if (c in cN) { if (!rs) rs = base + cj } else if (rs) { if (keyat(base + cj, rs)) kh = 1; rs = 0 } } } }
  if (uh) { print "a URL carrying a password"; exit 0 }
  if (kk && !kh && GK > 0 && litrun(G, GK, GE - 1, 0)) kh = 1
  if (kh) { print "a high-entropy value on a secret-named key"; exit 0 }
}'
# A FILTER SAYS THAT IT REACHED ITS END. An awk that died leaves text that reads as a clean answer,
# so each program prints one last word, taken off here. A line of content ends in a newline, which the z keeps;
# the word has none.
slh_filter() { # slh_filter <awk-program> <text> [<awk argument>...] -> SLH_FILTERED; 2 when awk did not reach its end
  local p="$1" t="$2"; shift 2
  SLH_FILTERED="$(slh_text "$t" | awk "$@" "$p"$'\nEND { printf "@end@" }' && printf z)" || return 2
  [[ "$SLH_FILTERED" == *@end@z ]] || return 2
  SLH_FILTERED="${SLH_FILTERED%@end@z}"; SLH_FILTERED="${SLH_FILTERED%$'\n'}"
}
# THE PROVIDER CLASSES ARE READ ONLY WHEN AN ANCHOR IS THERE: each class holds one of these strings (the webhook
# host in any letter case, every other anchor in its own case), so text none of them matches matches no class, and
# one grep stands in for eight pattern greps on ordinary text.
slh_shaped_class() { # slh_shaped_class <added-text> -> prints the first class that matched, 0; 1 when none
  local pair st=0
  LC_ALL=C grep -qE -e A3T -e AKIA -e ASIA -e ABIA -e ACCA -e ghp_ -e gho_ -e ghu_ -e ghs_ -e ghr_ -e github_pat_ \
       -e k_live_ -e k_test_ -e xox -e xapp- -e '[Hh][Oo][Oo][Kk][Ss][.][Ss][Ll][Aa][Cc][Kk][.][Cc][Oo][Mm]' -e AIza -e 'PRIVATE KEY' -e eyJ <<< "$1" || st=$?
  [ "$st" -ne 0 ] || for pair in "${SLH_SHAPED_CLASSES[@]}"; do
    st=0; LC_ALL=C grep -qE -- "${pair#*|}" <<< "$1" || st=$?
    case "$st" in 0) printf '%s' "${pair%%|*}"; return 0 ;; 1) ;; *) return 2 ;; esac
  done
  [ "$st" -le 1 ] || return 2 # grep answers 1 for no match; anything above is a grep that could not read
  LC_ALL=C slh_filter "$SLH_SHAPED_AWK" "$1" || return 2
  [ -n "$SLH_FILTERED" ] || return 1
  printf '%s' "$SLH_FILTERED"
}

# PATH-SCOPED SCANS: THE DECLARED EXCLUSION SET, NAMED OUT LOUD.
# A project may exclude a vendored tree or the dummy credential of a fixture from the content
# scans, and every skip is announced with the path and the glob that matched it.
# ABSENCE IS BYTE-IDENTICAL TO THE PRE-FEATURE BEHAVIOUR, BY CONSTRUCTION: with nothing
# declared, slh_scan_added takes the SAME two greps over the SAME input it always took and
# the scoped path is not entered, because reproducing old behaviour inside new code is how a
# rewrite ships a difference nobody meant.

# The glob charset. A pattern is interpolated into a `case` pattern, which is what makes shell globbing available at all, and an unrestricted string there would be config-driven code:
SLH_SCAN_GLOB_BAD='[!A-Za-z0-9._/*?-]'

# The diff reader. ONE program, two modes, because the path census and the line filter must agree about what a header is:
SLH_SCAN_SCOPE_AWK='
BEGIN { if ("SLH_SCAN_EXLIST" in ENVIRON && ENVIRON["SLH_SCAN_EXLIST"] != "") { __n = split(ENVIRON["SLH_SCAN_EXLIST"], __a, "\n"); for (__i = 1; __i <= __n; __i++) if (__a[__i] != "") ex[__a[__i]] = 1 } }
{
  if ($0 ~ /^diff --git / || $0 ~ /^diff --cc /) { inhunk = 0; path = ""; known = 0; next }
  if (!inhunk && $0 ~ /^@@/) { inhunk = 1; next }
  if (!inhunk) {
    if ($0 ~ /^\+\+\+ /) {
      if ($0 ~ /^\+\+\+ b\//) { path = substr($0, 7); known = 1 }
      else if ($0 == "+++ /dev/null") { path = ""; known = 1 }
      else { path = ""; known = 0; unreadable = 1 }
    }
    next
  }
  if ($0 !~ /^\+/) next
  if (mode == "paths") {
    if (known && path != "") { if (!(path in seen)) { seen[path] = 1; print path } }
    else if (!known) unattributed = 1
    next
  }
  if (known && path != "" && (path in ex)) next
  print
}
END { if (mode == "paths" && (unreadable || unattributed)) print "\001unreadable" }
'

# THE ONE READER for both layers and scans; globals rather than output, so a refusal survives and the set is read once per run.
SLH_SCAN_EXCLUSIONS=""
SLH_SCAN_EXCLUSIONS_STATE=""
SLH_SCAN_EMDASH=off
slh_scan_exclusions_load() { # slh_scan_exclusions_load <proj> -> 0 with SLH_SCAN_EXCLUSIONS set, 1 after refusing
  # THE ENTRIES ARE PREFIXED AND COUNTED, because `$(jq ...)` strips trailing newlines and an empty array read as one empty entry.
  local proj="$1" raw verdict glob_rule lit out="" declared="" seen=0 __ds=// __s1=/ __wild="[*?/]"
  if [ -n "$SLH_SCAN_EXCLUSIONS_STATE" ]; then
    [ "$SLH_SCAN_EXCLUSIONS_STATE" = "ok" ] && return 0
    return 1
  fi
  # the jq STATUS is carried, not discarded, for the same reason slh_trunk carries it:
  # THE EM-DASH SWITCH is read in the same pass and from the same file as the set, so the
  # two can never come from different copies: absent is off, a value other than true or false is refused.
  if ! raw="$(jq -r '
        (if (.scans == null) then "off" elif ((.scans | type) != "object") then "shape"
         elif (.scans.emdash == null) then "off" elif ((.scans.emdash | type) != "boolean") then "shape"
         elif .scans.emdash then "on" else "off" end) + "\n" +
        if (.scan_exclusions == null) then "absent"
        elif ((.scan_exclusions | type) != "array") then "shape"
        elif ([.scan_exclusions[] | select(type != "string")] | length) > 0 then "shape"
        elif ([.scan_exclusions[] | select(contains("\n") or contains("\r"))] | length) > 0 then "shape"
        else ((["ok " + (.scan_exclusions | length | tostring)]) + [.scan_exclusions[] | ">" + .] | join("\n")) end' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null)" || [ -z "$raw" ]; then
    SLH_SCAN_EXCLUSIONS_STATE="bad"
    slh_refuse "SLH-UNREADABLE-CONFIG" "jq ran and failed while reading the scan exclusion set from .claude/sdd.json, so which paths this scan may skip could not be determined. THE LIKELIER CAUSE IS THE FILE: jq was probed working before anything was read (a jq that fails refuses under SLH-JQ-BROKEN first). \
Refusing rather than scanning against a configuration nobody read. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean."
    return 1
  fi
  SLH_SCAN_EMDASH="${raw%%$'\n'*}"; raw="${raw#*$'\n'}"
  case "$SLH_SCAN_EMDASH" in
    on|off) ;;
    *)
      SLH_SCAN_EXCLUSIONS_STATE="bad"
      slh_refuse "SLH-SCAN-SWITCH-SHAPE" ".claude/sdd.json has a \"scans\" that is not an object, or a \"scans.emdash\" that is not true or false, so whether the em-dash scan runs here cannot be read. Refusing rather than guessing in either direction. Next: set \"scans\": {\"emdash\": true} (or false) in .claude/sdd.json."
      return 1
      ;;
  esac
  verdict="${raw%%$'\n'*}"
  case "$verdict" in
    "ok "*) declared="${verdict#ok }" ;;
  esac
  case "$verdict" in
    ok*) verdict="ok" ;;
  esac
  case "$verdict" in
    absent)
      SLH_SCAN_EXCLUSIONS_STATE="ok"
      SLH_SCAN_EXCLUSIONS=""
      return 0
      ;;
    ok) ;;
    shape)
      SLH_SCAN_EXCLUSIONS_STATE="bad"
      slh_refuse "SLH-SCAN-EXCLUSIONS-SHAPE" ".claude/sdd.json has a \"scan_exclusions\" that is not an array of plain strings, so which paths the em-dash and secret scans may skip cannot be read. Refusing rather than guessing in either direction: scanning everything would ignore a set this project declared, and scanning nothing would turn an unreadable line into a silent exemption. \
Or remove the key to scan every path. Next: set \"scan_exclusions\" to an array of repo-relative globs, for example [\"vendor/**\"]."
      return 1
      ;;
    *)
      # An empty or unrecognised verdict means the reader did not read. That is
      # a refusal, never a default: this is the one place where "no evidence of
      # an exclusion" and "no exclusion" must not be conflated.
      SLH_SCAN_EXCLUSIONS_STATE="bad"
      slh_refuse "SLH-UNREADABLE-CONFIG" "the scan exclusion set in .claude/sdd.json could not be read (the reader returned no verdict), so the em-dash and secret scans have no configuration to honour. Refusing rather than scanning against an unread file. Next: run jq . .claude/sdd.json and jq --version to see which one fails."
      return 1
      ;;
  esac
  while IFS= read -r glob_rule; do
    # An empty line here is the trailing newline of the heredoc itself, never an entry:
    # a real entry always carries the ">" prefix, including an empty one.
    [ -n "$glob_rule" ] || continue
    case "$glob_rule" in
      ">"*) glob_rule="${glob_rule#>}" ;;
      *)
        SLH_SCAN_EXCLUSIONS_STATE="bad"
        slh_refuse "SLH-UNREADABLE-CONFIG" "the scan exclusion set in .claude/sdd.json was read in a form this hook does not recognise, so which paths the scans may skip is not established. Refusing rather than proceeding on a partial read. Next: run jq . .claude/sdd.json and jq --version to see which one fails."
        return 1
        ;;
    esac
    seen=$((seen + 1))
    # NORMALISED as role paths are, because "./vendor", "/vendor" and "vendor/" name one directory.
    while [ "${glob_rule#*//}" != "$glob_rule" ]; do glob_rule="${glob_rule//$__ds/$__s1}"; done # squeezed in the shell: no tool to die mid-read
    glob_rule="${glob_rule#/}"
    while [ "${glob_rule#./}" != "$glob_rule" ]; do glob_rule="${glob_rule#./}"; done
    while [ "${glob_rule%/}" != "$glob_rule" ]; do glob_rule="${glob_rule%/}"; done
    case "$glob_rule" in
      *$SLH_SCAN_GLOB_BAD*)
        SLH_SCAN_EXCLUSIONS_STATE="bad"
        slh_refuse "SLH-SCAN-EXCLUSION-INVALID" ".claude/sdd.json declares a scan exclusion containing a character a repo-relative path glob does not use. A glob here is letters, digits and . _ - / * ?; anything else is refused rather than sanitised, because these patterns are matched as shell globs and a value carrying shell syntax would be configuration deciding what this hook runs. \
A path that needs one of those characters cannot be excluded and will be scanned. Next: rewrite the entry in \"scan_exclusions\" with letters, digits and . _ - / * ? only."
        return 1
        ;;
    esac
    case "/$glob_rule/" in
      *//*|*/./*|*/../*)
        SLH_SCAN_EXCLUSIONS_STATE="bad"
        slh_refuse "SLH-SCAN-EXCLUSION-INVALID" ".claude/sdd.json declares a scan exclusion that is empty, or that contains a . or .. path segment. Git paths are repo-relative and carry neither, so such a pattern can never match anything: it would sit in the config reading as coverage while excluding nothing. \
Next: write the entry in \"scan_exclusions\" as git records the path, for example \"vendor/**\"."
        return 1
        ;;
    esac
    # A PATTERN MUST NAME SOMETHING: all wildcards matches every path, and that is no scope.
    lit="${glob_rule//$__wild/}"
    if [ -z "$lit" ]; then
      SLH_SCAN_EXCLUSIONS_STATE="bad"
      slh_refuse "SLH-SCAN-EXCLUSION-CATCHALL" ".claude/sdd.json declares a scan exclusion made only of wildcards, which matches every path in the repository and would switch the em-dash and secret scans off entirely while looking like a scoping decision. The exclusion set scopes these scans to make foreign content committable; it is not an off switch. \
Next: name the tree you mean in \"scan_exclusions\", for example \"vendor/**\"."
      return 1
    fi
    out="$out$glob_rule
"
  done <<EOF
$(printf '%s\n' "$raw" | tail -n +2)
EOF
  # THE COUNT IS ASSERTED BEFORE THE SET IS USED: a short read means the reader is wrong about the file.
  if [ -n "$declared" ] && [ "$seen" != "$declared" ]; then
    SLH_SCAN_EXCLUSIONS_STATE="bad"
    slh_refuse "SLH-SCAN-EXCLUSIONS-SHAPE" ".claude/sdd.json declares %t scan exclusions but this hook read %t of them, so the set it would honour is not the set the file records. Refusing rather than scanning against a partial read of a configuration. Next: run jq .scan_exclusions .claude/sdd.json to see the entries as written." "$declared" "$seen"
    return 1
  fi
  SLH_SCAN_EXCLUSIONS="$out"
  SLH_SCAN_EXCLUSIONS_STATE="ok"
  return 0
}

# slh_path_excluded <path> <globs> -> prints the glob that matched, or nothing.
# `$g` is deliberately unquoted: that is the glob match. The charset check in the
# reader above is what makes it safe, and the two belong together.
slh_path_excluded() { # slh_path_excluded <path> <globs>
  local p="$1" g
  while IFS= read -r g; do
    [ -n "$g" ] || continue
    # shellcheck disable=SC2254  # The unquoted expansion IS the mechanism: these
    # patterns are declared globs, and quoting would match "vendor/**" literally.
    # The CHARSET check in the reader above makes it safe: it refuses any pattern
    # outside [A-Za-z0-9._/*?-], so a `)` or `;` never reaches here as code.
    case "$p" in
      $g|$g/*) printf '%s' "$g"; return 0 ;;
    esac
  done <<EOF
$2
EOF
  return 1
}

# The scoped filter. Announcements go to STDERR from inside here on purpose: they are notices, so nothing has to survive the substitution.
slh_scan_scoped_added() { # slh_scan_scoped_added <diff-text> <globs> <what-it-is>
  local diff_text="$1" globs="$2" where="$3" paths p g ex=""
  # EVERY AWK STAGE CARRIES ITS OWN STATUS: a failed stage prints nothing, which reads as a clean diff.
  LC_ALL=C slh_filter "$SLH_SCAN_SCOPE_AWK" "$diff_text" -v mode=paths || return 2; paths="$SLH_FILTERED"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if [ "$p" = "$(printf '\001unreadable')" ]; then
      slh_line "%t: at least one file path could not be read from the diff header (git quotes paths carrying non-ASCII or control characters), so its added lines were SCANNED rather than matched against the exclusion set. That is the safe direction and it is reported rather than assumed." "$where"
      printf 'setlist [SLH-SCAN-PATH-UNREADABLE]: %s\n' "$SLH_LINE" >&2
      continue
    fi
    g="$(slh_path_excluded "$p" "$globs")" || continue
    ex="$ex$p
"
    slh_line "%t: %n was NOT scanned (matched \"%t\" in %t scan_exclusions). Nothing in that file was read by the em-dash or secret scan." "$where" "$p" "$g" "${SLH_SCAN_CFG_SAID:-.claude/sdd.json}" # pre-push names the file it read, which may be the file of a pushed tip
    printf 'setlist [SLH-SCAN-EXCLUDED]: %s\n' "$SLH_LINE" >&2
  done <<EOF
$paths
EOF
  SLH_SCAN_EXLIST="$ex" LC_ALL=C slh_filter "$SLH_SCAN_SCOPE_AWK" "$diff_text" -v mode=filter
}

# slh_scan_added <proj> <diff-text> <what-it-is> Reads a unified diff and refuses on added lines only, so pre-existing content is never re-judged by a later layer.
slh_rows_newly_closed() {
  local status_new="$1" status_old="$2" num
  printf '%s\n' "$status_new" | sed 's/\\|/ /g' | awk -F'|' 'NF >= 5 { gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); if ($2 ~ /^[0-9]+[a-z]*$/) print $2 }' | while IFS= read -r num; do  # sed: GFM escaped pipe is literal, not a field separator
    [ -n "$num" ] || continue
    if slh_row_closed "$status_new" "$num" && ! slh_row_closed "$status_old" "$num"; then
      printf '%s\n' "$num"
    fi
  done
}

# slh_spec_path_for <proj> <num> -> the spec file for a number, read from the
# INDEX, for the case where a row flipped without the file being staged.
slh_spec_path_for() {
  local proj="$1" num="$2" hits n
  # EXACT NUMBER, THEN A HYPHEN: specs/0002b-*.md is another spec, never a candidate for 0002.
  local st=0
  # Read through the reader family: a name git quotes is the name it is.
  slh_git_z "$proj" ls-files --error-unmatch -z "specs/${num}-*.md" || st=$SLH_Z_RC
  # git answers 1 when nothing matches, so nothing at status 0 is a listing that was not read.
  [ "$st" -ne 1 ] || return 0
  [ "$st" -ne 0 ] || [ "${#SLH_Z[@]}" -gt 0 ] || st=0-and-printed-nothing
  # A failed listing refuses by name and returns 2, never "no spec file".
  [ "$st" = 0 ] || { slh_git_failed "$st" "ls-files specs/${num}-*.md" "the spec file for spec $num"; return 2; }
  # A pick among several is a guess. Report nothing and let the caller refuse,
  # rather than return the alphabetically first and call it the spec.
  [ "${#SLH_Z[@]}" -eq 1 ] || return 0
  printf '%s\n' "${SLH_Z[0]}"
}

# THE HEADER STRIP IS POSITIONAL, because an added line can have exactly the shape of a header.
# A unified diff prefixes every added line with ONE `+`, so an added line whose content
# begins `++ b/` arrives as `+++ b/...` and is
# BYTE-IDENTICAL to a header; no pattern over a single line can separate them, and a
# secret on such a line once passed both layers. So a line is a header by POSITION, from
# the structure git itself gives: outside a hunk, between `diff --git`/`diff --cc` and the first `@@`.
SLH_ADDED_AWK='
{
  if ($0 ~ /^diff --git / || $0 ~ /^diff --cc /) { inhunk = 0; next }
  if (!inhunk && $0 ~ /^@@/) { inhunk = 1; next }
  if (!inhunk) next
  if ($0 ~ /^\+/) print
}'


# BYTES, NOT CHARACTERS. Every awk and grep stage of the content scans runs
# under LC_ALL=C, because under a UTF-8 locale macOS awk aborts on a byte that is not valid
# UTF-8 and a Latin-1 file was refused as unreadable. Both patterns are bytes already (the
# em-dash as three UTF-8 bytes, an ASCII secret pattern), so nothing a person would call a
# match is lost. SLH_SCAN_CONTENT_REFUSED records that a refusal was about the content, so
# pre-push says "fix the content" only when that is true.
# shellcheck disable=SC2034 # read by pre-push, which sources this file
SLH_SCAN_CONTENT_REFUSED=0

slh_scan_unread() { # slh_scan_unread <what-it-is>
  slh_refuse "SLH-SCAN-FILTER-FAILED" "the scan of %t could not read the change to its end, because awk or grep failed or stopped, so it has judged nothing. A scan that could not run has not passed. Next: run awk --version and grep --version to see which one fails here, then try again." "$1"
}
slh_scan_added() {
  local proj="$1" diff_text="$2" where="$3" added __sc __sr
  # The exclusion set is read ONCE per run, here and outside a substitution, so no layer scans unasked and its refusal survives.
  if ! slh_scan_exclusions_load "$proj"; then
    SLH_REFUSED=1
    return 1
  fi
  if [ -z "$SLH_SCAN_EXCLUSIONS" ]; then
    # NOTHING DECLARED: the pre-feature path, entered verbatim rather than reproduced, so the feature is invisible until asked for.
    LC_ALL=C slh_filter "$SLH_ADDED_AWK" "$diff_text" || { slh_scan_unread "$where"; return 1; }
  else
    # NOT fail-open-ok, and deliberately the only branch here that is not: the
    # scoped filter can FAIL, and a failed filter prints nothing, which the
    # emptiness test below would read as a clean diff. A scan that could not run
    # has not passed.
    if ! slh_scan_scoped_added "$diff_text" "$SLH_SCAN_EXCLUSIONS" "$where"; then
      slh_refuse "SLH-SCAN-FILTER-FAILED" "the path-scoped scan of %t could not read the change, so it read nothing and has judged nothing. A scan that could not run has not passed. This points at the toolchain rather than at the content. Remove \"scan_exclusions\" from .claude/sdd.json to fall back to scanning every path. Next: run awk --version to see why awk fails here." "$where"
      return 1
    fi
  fi
  added="$SLH_FILTERED"
  [ -n "$added" ] || return 0
  __sr=1; [ "$SLH_SCAN_EMDASH" != on ] || { LC_ALL=C grep -q "$SLH_EMDASH" <<< "$added"; __sr=$?; }
  # shellcheck disable=SC2034 # the flag is read by pre-push, which sources this file
  if [ "$__sr" -gt 1 ]; then slh_scan_unread "$where"
  elif [ "$__sr" -eq 0 ]; then
    slh_refuse "SLH-EMDASH" "%t contains an em-dash. This scan is on because .claude/sdd.json sets scans.emdash to true. Next: replace each em-dash in %t with a comma, a colon, parentheses or a new sentence." "$where" "$where"
    SLH_SCAN_CONTENT_REFUSED=1
  fi
  __sc="$(slh_shaped_class "$added")"; __sr=$?
  # shellcheck disable=SC2034 # the flag is read by pre-push, which sources this file
  if [ "$__sr" -eq 2 ]; then
    slh_scan_unread "$where"
  elif [ "$__sr" -eq 0 ]; then
    slh_refuse "SLH-SECRET" "%t contains a secret-shaped string (%t). Next: move the value to the environment, reference it by name, and commit .env.example in its place." "$where" "$__sc"
    SLH_SCAN_CONTENT_REFUSED=1
  fi
}

# The chore completion rule (the archive line of Part 5b), read here and by the trunk audit,
# which sources this file. DONE is the first token after the colon of the chore, a
# FIELD and not a word in a sentence, so "this is done once CHORE-007 lands" does not count.
SLH_CHORE_DONE_RE='^[-*+>[:space:]]*(CHORE-[0-9]+)[[:space:]]*:[[:space:]]*DONE([^A-Za-z]|$)'

# LIVE TEXT ONLY: an archive line a rendered page hides (a comment, a fence) must not count. The session start carries a copy.
# The trunk audit reads this one. A NEW function rather than an edit to the
# frozen reader pair (SLH_QA_PASS1_AWK, SLH_TEMPLATE_FENCE_AWK), which find one block and keep
# content they are not stripping for; this one deletes everything that is not live prose
# (comments, fences, quotes, HTML blocks) before a plain grep runs over what remains.
SLH_LIVE_TEXT_AWK='{ __l=$0; sub(/\r$/,"",__l); __para=PARA; PARA=0; if (incmt) { if (index(__l, "-->")) incmt = 0; next } if (inhtml) { if (index(tolower(__l), htag)) inhtml = 0; next } if (!fence) { while ((__ci=index(__l, "<!--")) > 0) { __after=substr(__l, __ci+2); __cj=index(__after, "-->"); if (__cj > 0) { __l = substr(__l, 1, __ci-1) substr(__after, __cj+3) } else { __l = substr(__l, 1, __ci-1); incmt = 1; break } } } __t=__l; __d=0; while (1) { __save=__t; sub(/^ ? ? ?/,"",__t); if (__t ~ /^>/) { sub(/^> ?/,"",__t); __d++ } else { __t=__save; break } } if (fence) { if (__d==fbq && !(__t ~ /^(    |\t)/)) { __x=__t; sub(/^[[:space:]]*/,"",__x); __c=substr(__x,1,1); if (__c==fch) { __m=0; while(substr(__x,__m+1,1)==__c) __m++; __raw=substr(__x,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=flen && __r=="") fence=0 } } next } __hx=tolower(__t); sub(/^[[:space:]]*/,"",__hx); if (__hx ~ /^<(script|style|textarea|pre)([ \t>]|$)/) { if (__hx ~ /^<script/) htag="</script>"; else if (__hx ~ /^<style/) htag="</style>"; else if (__hx ~ /^<textarea/) htag="</textarea>"; else htag="</pre>"; if (index(__hx, htag)) { next } inhtml=1; next } __ic=__t; __peeled=0; while (1) { __s2=__ic; sub(/^ ? ? ?/,"",__ic); if (__ic ~ /^([-*+]|[0-9]+[.)])[ \t]/) { sub(/^([-*+]|[0-9]+[.)]) ?/,"",__ic); __peeled=1 } else if (__ic ~ /^>/) { sub(/^> ?/,"",__ic); __peeled=1 } else { __ic=__s2; break } } if (__peeled && __ic ~ /^(    |\t)/) { next } if (__d>0 && __t ~ /^(    |\t)/) { next } if (__d==0 && __t ~ /^(    |\t)/) { if (!__para) next } __o=__t; sub(/^([-*+]|[0-9]+[.)])[[:space:]]+/,"",__o); sub(/^[[:space:]]*/,"",__o); __c=substr(__o,1,1); if (__c=="`" || __c=="~") { __m=0; while(substr(__o,__m+1,1)==__c) __m++; __raw=substr(__o,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=3 && !(__c=="`" && index(__raw,"`"))) { fence=1; fch=__c; flen=__m; fbq=__d; next } } if ((__d>0 || __peeled) && __ic ~ /^[[:space:]]*[|]/) next; print __l; if (__l ~ /^[[:space:]]*$/) { intable=0 } else if (__d==0) { __ps=__t; sub(/^[[:space:]]*/,"",__ps); if (__ps ~ /^\|?[ \t|:-]*-[ \t|:-]*$/ && index(__ps,"|")) { intable=1 } else if (index(__ps,"|") && intable) { } else { intable=0; if (!(__ps ~ /^#+([ \t]|$)/) && !(__ps ~ /^[-=]+[ \t]*$/) && !(__ps ~ /^[*_]+[ \t]*$/)) PARA=1 } } }'

# THE LIVE TEXT, READ FOR ITS STATUS: an awk that stops mid-read leaves an empty page, and an empty page reads as
# no spec active, so the approval walk and the close checks would find nothing to ask about. It refuses instead.
slh_live_text() { # slh_live_text <text> -> SLH_LIVE, the text under the rule above; 1 after refusing an awk that stopped
  slh_filter "$SLH_LIVE_TEXT_AWK" "$1" && { SLH_LIVE="$SLH_FILTERED"; return 0; }
  slh_awk_stopped "the live text of specs/STATUS.md"
  return 1
}
slh_awk_stopped() { # slh_awk_stopped <what it was reading>
  slh_refuse "SLH-NO-TOOLCHAIN" "awk or grep stopped while reading %t, so it read nothing this check can use, and an empty answer would read as nothing to ask about. Hooks fail closed by design. Next: run echo x | awk 1 and echo x | grep x here; each prints x when it works." "$1"
}
SLH_REFUSED=0

# Set to 1 by a CALLER (the pre-commit squash-landing branch) before slh_verify_close when the verified commit will have a SINGLE parent, where no merge asks the ownership question:
SLH_CLOSE_SINGLE_PARENT=0

# THE PUSH-TIME SCAN WALKS THE RANGE PER COMMIT (slh_scan_walk), because an endpoint diff misses content added and removed inside it.
# TEXT PAST THE ATTRIBUTE. The scans read the git diff, a RENDERING the repository
# controls, so a `-diff` or `binary` attribute let a secret reach a remote at exit 0. `--text`
# on EVERY path would feed real binaries to the em-dash scan, so only paths rendered as binary
# whose NEW blob passes the git text test (no NUL in its first 8,000 bytes) are re-rendered: an
# attribute cannot hide text, and a real binary stays unread. Prints the extra diff text for
# the caller to hand to slh_scan_added.
#   slh_scan_text_past_attributes <proj> cached [<rev>]   the index against <rev> (none: the git default)
#   slh_scan_text_past_attributes <proj> commit <c>       one non-merge commit against its parent
# The combined diff of a merge commit (--cc) prints "Binary files differ" under --text as well, so
# the push walk does not ask it; that residue is named in Known limitations.
slh_index_is() { # slh_index_is <proj> <rev>: 0 when git says the index is the tree of that commit, so an empty staged diff is a fact
  local i h; i="$(git -C "$1" write-tree 2>/dev/null)" && h="$(git -C "$1" rev-parse --verify -q "$2^{tree}" 2>/dev/null)" && [ -n "$i" ] && [ "$i" = "$h" ]
}
slh_scan_text_past_attributes() { # slh_scan_text_past_attributes <proj> <cached|commit> [<rev>]; 2 after refusing a git read that failed
  local proj="$1" kind="$2" rev="${3:-}" rec path head nul o st=0 lst ps
  # Each kind spells its git subcommand where it runs, because the plugin directory
  # scanner refuses a git subcommand built from a run-time array. The git arguments are unchanged.
  case "$kind" in cached|commit) ;; *) return 0 ;; esac
  # NO PAIRING: git prints a rename, or a copy under diff.renames=copies, as
  # one record with an empty path field and two names after it, which this reader took for no name, so
  # a secret added to a moved file passed at exit 0. --no-renames lists the new path as an add, whole.
  # EVERY READ HERE IS READ FOR ITS STATUS: a failed listing, presence test, NUL probe
  # or --text rendering read as "nothing to add" let a staged blob go unscanned. A read that fails
  # refuses by name; the listing goes through a file so its status survives.
  lst="$(mktemp 2>/dev/null)" || { slh_refuse "SLH-SCAN-FILTER-FAILED" "no temporary file could be made for the scan past attributes, so it read nothing. A scan that could not run has not passed. Next: run mktemp here to see why no temporary file can be made (a full disk or an unwritable TMPDIR)."; return 2; }
  if [ "$kind" = "cached" ]; then
    git -C "$proj" diff --cached --ignore-submodules=none --numstat -z --no-renames --no-ext-diff --no-textconv ${rev:+"$rev"} > "$lst" 2>/dev/null || st=$?
  else
    git -C "$proj" show --no-show-signature --root --numstat -z --no-renames --format=%H --no-ext-diff --no-textconv "$rev" > "$lst" 2>/dev/null || st=$?
  fi
  # A commit is listed under its id, and a staged change that renders has a listing: an empty one was not read.
  [ "$st" -ne 0 ] || [ -s "$lst" ] || { [ "$kind" = cached ] && slh_index_is "$proj" "${rev:-HEAD}"; } || st="0 and printed nothing"
  [ "$st" = 0 ] || { rm -f "$lst"; slh_git_failed "$st" "diff --numstat, or show --numstat ${rev:-}" "which paths the plain rendering reported as binary"; return 2; }
  while IFS= read -r -d '' rec; do
    rec="${rec#$'\n'}" # the first one follows the line of the commit id
    case "$rec" in -$'\t'-$'\t'*) ;; *) continue ;; esac
    path="${rec#-$'\t'-$'\t'}"
    [ -n "$path" ] || continue
    # Present in the new tree? A deleted path is not, which is a true answer. Every name read from
    # the index or a tree goes to git as a LITERAL pathspec, because a staged ":(bad)x.bin"
    # read as pathspec magic made git exit 128 and refused every commit. Scoped to each such read.
    o="$rev"; [ "$kind" = commit ] || o=""
    slh_there_say "$proj" "$o" "$path" "whether $(slh_bound name "$path") is in the tree the scan reads" || st=$?
    case "$st" in 1) st=0; continue ;; 2) rm -f "$lst"; return 2 ;; esac
    # The NUL probe. head closes the pipe after 8,000 bytes, so git may end on SIGPIPE (141),
    # which is the probe working; any other nonzero status is a read that failed.
    if [ "$kind" = "cached" ]; then
      head="$(git -C "$proj" show ":$path" 2>/dev/null | head -c 8000 | od -An -c | grep -c '\\0'; printf ' %s' "${PIPESTATUS[0]}")"
    else
      head="$(git -C "$proj" show "$rev:$path" 2>/dev/null | head -c 8000 | od -An -c | grep -c '\\0'; printf ' %s' "${PIPESTATUS[0]}")"
    fi
    ps="${head##* }"; head="${head%%[!0-9]*}"
    case "$ps" in 0|141) ;; *) rm -f "$lst"; slh_git_failed "$ps" "show ${rev}:$(slh_bound name "$path")" "the first bytes of $(slh_bound name "$path")"; return 2 ;; esac
    nul="${head:-0}"
    [ "$nul" = "0" ] || continue
    if [ "$kind" = "cached" ]; then
      o="$(GIT_LITERAL_PATHSPECS=1 git -C "$proj" diff --cached --text --unified=0 --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ ${rev:+"$rev"} -- "$path" 2>/dev/null)" || st=$?
    else
      o="$(GIT_LITERAL_PATHSPECS=1 git -C "$proj" show --no-show-signature --root --text --unified=0 --format=%n --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ "$rev" -- "$path" 2>/dev/null)" || st=$?
    fi
    [ "$st" -ne 0 ] || [ -n "$o" ] || st="0 and printed nothing"; printf '%s\n' "$o"
    [ "$st" = 0 ] || { rm -f "$lst"; slh_git_failed "$st" "diff --text, or show --text, -- $(slh_bound name "$path")" "the text of $(slh_bound name "$path") past its attribute"; return 2; }
  done < "$lst"
  rm -f "$lst"
  return 0
}

# AN EMPTY RANGE IS COUNTED. rev-list prints nothing for a range with no commit and for a git that died with status
# 0, so an empty list is taken only when git, asked again, prints the count 0.
slh_range() { # slh_range <proj> <rev-list-arg...> -> SLH_REVS, the commits, one per line; 1 when git could not list them
  local p="$1"; shift
  SLH_REVS="$(git -C "$p" rev-list "$@" 2>/dev/null)" || return 1
  [ -n "$SLH_REVS" ] || [ "$(git -C "$p" rev-list --count "$@" 2>/dev/null)" = 0 ]
}
slh_scan_walk() { # slh_scan_walk <proj> <what-it-is> <rev-list-arg...>
  local proj="$1" what="$2"; shift 2
  local c revs __DIFF
  if ! slh_range "$proj" "$@"; then
    slh_refuse "SLH-SCAN-UNREADABLE-RANGE" "the push-time scan could not enumerate the commits for %t, so it read nothing. A scan that could not run has not passed. Next: run git fsck to find the missing or damaged commit, then try again." "$what"
    return 1
  fi
  revs="$SLH_REVS"
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    # The commit id leads the output (%H), so a git that printed nothing is not a commit that adds nothing.
    # The flags ignore the diff configuration of the repository itself (the reasons are at the pre-commit scan site), plus --root, which is a member of this site alone:
    if ! __DIFF="$(git -C "$proj" show --no-show-signature --root --unified=0 --cc --format=%H --no-color --no-ext-diff --no-textconv \
                        --src-prefix=a/ --dst-prefix=b/ "$c" 2>/dev/null)" || [[ "$__DIFF" != "$c"* ]]; then
      slh_refuse "SLH-SCAN-FILTER-FAILED" "git could not render commit %t for %t, so the push-time scan read nothing and has judged nothing. A scan that could not run has not passed. A configuration value git cannot parse, or a diff driver that fails, looks like this. Next: run git show %t here to see the error." "$c" "$what" "$c"
      return 1
    fi
    # Text past a -diff or binary attribute, for a commit with one parent or none:
    # the combined diff of a merge does not render past the attribute even under --text.
    if [ "$(git -C "$proj" rev-list --parents -n1 "$c" 2>/dev/null | wc -w)" -le 2 ]; then
      local __xt
      __xt="$(slh_scan_text_past_attributes "$proj" commit "$c")" || { SLH_REFUSED=1; return 1; }
      __DIFF="$__DIFF
$__xt"
    fi
    slh_scan_added "$proj" "$__DIFF" "$what ($c)"
  done <<EOF
$revs
EOF
  return 0
}

slh_refuse() { # slh_refuse <code> <sentence> [<value>...]
  local code="$1"; shift; slh_line_next "$@"
  printf 'setlist [%s]: %s\n' "$code" "$SLH_LINE" >&2
  [ -z "$SLH_NEXT" ] || printf 'Next: %s\n' "$SLH_NEXT" >&2
  SLH_REFUSED=1
}

# THE GIT READS OF THE COMMIT LAYER. Every git call these hooks make to read the index,
# a tree or the parent of a merge for a verdict is read for its exit status, and a call that FAILS
# refuses by name with the code the audit itself uses, SLH-AUDIT-GIT-FAILED, because a corrupt object, an
# unreadable index or a killed git looked like an empty answer, which it is not. Absent and
# failed are told apart by asking existence first with a call that answers "not there" as an
# empty success (ls-files --cached, ls-tree), never by parsing the git stderr, which is no contract.
slh_git_failed() { # slh_git_failed <status> <the git command, as typed> <what this hook was reading>
  slh_refuse "SLH-AUDIT-GIT-FAILED" "git %t exited %t while this hook read %t, so this hook judged nothing: an answer git could not produce is not an empty answer, and it is never read as absent. A check that could not read has not passed. \
A missing or corrupt object, an index git cannot read and a git process killed mid-read all look like this. Next: run that git command here to see the error; git fsck names a damaged object." "$2" "$1" "$3"
}

slh_there_say() { # slh_there_say <proj> <rev-or-""> <path> <what>: slh_there, a failed read refused by name
  local st=0; slh_there "$1" "$2" "$3" || st=$?
  [ "$st" -ne 2 ] || { if [ -n "$2" ]; then st="ls-tree --name-only $2"; else st="ls-files --cached"; fi; slh_git_failed "$SLH_Z_RC" "$st -- $(slh_bound name "$3")" "$4"; return 2; }
  return "$st"
}
# slh_git_blob <proj> <rev-or-""> <path> <what> -> the text of the path on stdout, nothing when
# the path is not there; returns 2 after refusing by name when a read failed. "" is the index.
slh_git_blob() {
  local o st=0
  slh_there_say "$1" "$2" "$3" "$4" || { [ "$?" -eq 2 ] && return 2; return 0; }
  o="$(git -C "$1" show "$2:$3" 2>/dev/null)" || st=$?
  [ "$st" -ne 0 ] || [ -n "$o" ] || [[ "$(git -C "$1" cat-file -s "$2:$3" 2>/dev/null)" =~ ^[0-9]$ ]] || st="0 and printed nothing" # blank only where git gives it under ten bytes
  [ "$st" = 0 ] || { slh_git_failed "$st" "show $2:$3" "$4"; return 2; }
  printf '%s\n' "$o"
}

# slh_text <string> -> the string and a newline, or nothing for an empty string: a blob read
# into a variable, handed to a filter exactly as the blob itself would have been.
slh_text() { [ -z "$1" ] || printf '%s\n' "$1"; }

# slh_diagram_read_failed <rev-or-""> <what>: the refusal for status 2 from a shared diagram reader,
# which it returns when a read it made failed, without a message of its own.
slh_diagram_read_failed() {
  slh_refuse "SLH-AUDIT-GIT-FAILED" "a git read of %t at %t failed (git ls-files, ls-tree or show under docs/diagrams/, steering/structure.md or .claude/sdd.json), so this hook judged nothing about the diagram checks: a read that failed is not an unarmed half and not an absent path. A check that could not read has not passed. \
Next: run git ls-tree -r %t -- docs/diagrams/ here to see the error; git fsck names a damaged object." "$2" "${1:-the index}" "${1:-HEAD}"
}

# Is this repository a framework instance at all? A repo with no sdd.json is
# a repo of somebody else and none of our business.
slh_is_instance() { [ -f "$1/.claude/sdd.json" ]; }

# THE CONFIGURATION THIS RUN READS. Every reader of .claude/sdd.json here asks
# slh_sdd for the file, so a hook reads ONE configuration however many readers run. It is the
# working tree file unless the hook set SLH_SDD: pre-push points it at a private copy of a
# file from a pushed tip when the checked-out branch carries none, so governed history is governed
# by its own configuration. It is emptied when the library loads, so the environment cannot
# choose it: only the code of a hook itself, after sourcing, can.
SLH_SDD=""
slh_sdd() { printf '%s' "${SLH_SDD:-$1/.claude/sdd.json}"; } # slh_sdd <proj> -> the configuration file to read
# Inside this file each reader spells "${SLH_SDD:-$proj/.claude/sdd.json}" itself rather than
# calling slh_sdd in a command substitution: the same bytes without a fork per read.

# THE STRUCTURED STATUS RECORD: machines read a grammar this project owns, and anything outside it refuses.
# THE SWITCH IS THE PRESENCE OF THE FILE, per tree. Absent: the instance is a
# legacy instance and every reader takes the page path below, byte-identical,
# frozen awk readers and all (the suite pre-record differential proves it). Present:
# these readers are authoritative and the page readers do not run; there is no mixed mode,
# because two readers per fact makes drift invisible. The seven SLH_RECORD_*_JQ readers are
# the one copy the trunk audit sources. The frozen page readers
# themselves are RETAINED byte-identical as the permanent absence path, never
# repaired and never removed.
SLH_RECORD_CHECK_JQ='if (type != "object") or (.setlist_status != 1) or (((keys - ["setlist_status","specs","chores"]) | length) > 0) or (((.specs // {}) | type) != "object") or (((.chores // {}) | type) != "object") then "malformed" elif (((.specs // {}) | to_entries | all((.key | test("^[0-9]+[a-z]*$")) and (.value | if type != "object" then false else (((keys -
 ["status","qa_pass_1","diagram","driver"]) | length) == 0) and (.status as $s | (["draft","queued","active","revised","built","parked","closed"] | index($s)) != null) and ((.qa_pass_1 == null) or (.qa_pass_1 == "ok")) and ((.diagram == null) or (.diagram == "updated") or (.diagram == "no-impact")) and ((.driver == null) or (((.driver | type) == "string") and ((.driver | length) > 0))) end))) |
 not) then "malformed" elif (((.chores // {}) | to_entries | all((.key | test("^CHORE-[0-9]+$")) and (.value | if type != "object" then false else (((keys - ["status","files"]) | length) == 0) and ((.status == "open") or (.status == "done")) and ((.files == null) or (((.files | type) == "array") and (.files | all(type == "string")))) end))) | not) then "malformed" else "ok" end'
SLH_RECORD_CLOSED_JQ='((.specs // {}) | to_entries[] | select(.value.status == "closed") | .key)'
SLH_RECORD_ACTIVE_JQ='((.specs // {}) | to_entries[] | select(.value.status == $st) | .key)'
SLH_RECORD_DONE_JQ='((.chores // {}) | to_entries[] | select(.value.status == "done") | .key)'
# shellcheck disable=SC2034  # the full reader set is defined here, the one copy the trunk audit also sources; each consumer reads its subset
SLH_RECORD_STATUS_JQ='((.specs // {})[$num]) | if . == null then "absent" else .status end'
SLH_RECORD_FACTS_JQ='((.specs // {})[$num]) | if . == null then "absent" elif ((.status == "closed") and (.qa_pass_1 == "ok") and ((.diagram == "updated") or (.diagram == "no-impact"))) then "ok" else "missing" end'
SLH_RECORD_CHORE_FILES_JQ='(((.chores // {})[$id].files) // []) | .[]'

# THE OWNERSHIP FACT: `Owns:` header lines inside the HASHED RANGE of the spec (first line to
# the line before the first "## Closing report" outside a closed fence, the boundary
# scripts/spec-hash.sh cuts, so attestation custody signs the declaration; a fence never closed
# hides nothing). The lines are kept and read at the end, because only a later line says whether
# a fence closes. Grammar: `Owns: ` at column 0 and ONE verbatim repo-relative
# path, no globs, quoting or directories, because a set you cannot enumerate is an exemption.
# Anything outside the grammar prints as a "!" token, and the consumer REFUSES on any "!".
# The trunk audit reads this one: its single-parent arm asks the same
# question of the pushed history.
SLH_OWNS_AWK='{ A[NR]=$0; l=$0; sub(/\r$/,"",l); u=l; sub(/^[[:space:]]*/,"",u); c=substr(u,1,1); f=0; if ((c=="`" || c=="~") && l ~ /^ ? ? ?[`~]/) { m=0; while (substr(u,m+1,1)==c) m++; w=substr(u,m+1); v=w; gsub(/[[:space:]]/,"",v); if (m>=3 && !(c=="`" && index(w,"`"))) f=1 } if (f) { if (!o) { o=1; fc=c; fl=m; h=0; next } if (c==fc && m>=fl && v=="") { o=0; h=0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e=NR; else if (!h) h=NR } }
 END{ N=NR; if (!e && o && h) e=h; for (i=1; i<=N; i++) { l=A[i]; sub(/\r$/,"",l); r=(e && i>=e); if (!r && l=="Tier: lite") t=1; if (l !~ /^Owns:/) continue; if (r) { print "!range"; continue } if (substr(l,1,6) != "Owns: ") { print "!shape"; continue } p=substr(l,7); if (p=="" || p ~ /^[ \t]/ || p ~ /[ \t]$/ || index(p,"*") || index(p,"?") || index(p,"[") || index(p,"]") || index(p,"\\") || index(p,"\"") || index(p,"\047") ||
 substr(p,1,1)=="/" || substr(p,1,2)=="./" || substr(p,length(p),1)=="/" || p ~ /(^|\/)\.\.(\/|$)/) { print "!shape"; continue } n++; print p } if (t && n>5) print "!lite-oversized" }'

slh_record_present() { # slh_record_present <proj> <rev>  ("" means the index): 0 present, 1 absent, 2 a read that failed, refused by name
  slh_there_say "$1" "$2" .claude/status.json "whether ${2:-the index} carries the status record"
}

slh_record_show() { # slh_record_show <proj> <rev>  ("" means the index); 2 after refusing a read that failed
  # Called only once slh_record_present said the record is there, so a show that fails is
  # a failed read, refused by name, never handed on as an empty, malformed record.
  slh_git_blob "$1" "$2" .claude/status.json "the status record${2:+ at $2}"
}

slh_record_verdict() { # slh_record_verdict <record-text> -> ONE TOKEN: ok | malformed
  # The jq exit status is carried, not discarded: a jq that exists and fails
  # while reading the record is a refusal (SLH-RECORD-MALFORMED at the caller),
  # never a silent pass and never a fallback.
  printf '%s' "$1" | jq -r "$SLH_RECORD_CHECK_JQ" 2>/dev/null || printf 'malformed'
}

# The query readers below run ONLY on a record slh_record_verdict already
# passed; each still carries the jq exit status so a mid-query failure reaches
# the caller as a refusal rather than as an empty (and therefore quieter) set.
slh_record_query() { # slh_record_query <record-text> <query> [<jq argument>...]: the lines of the query; 1 when jq did not reach its end
  local v r="$1" q="($2 | ., \"\n\"), \"@end@\""; shift 2
  v="$(printf '%s' "$r" | jq -j "$@" "$q" 2>/dev/null && printf z)" && [[ "$v" == *@end@z ]] || return 1
  v="${v%@end@z}"; slh_text "${v%$'\n'}"
}
slh_record_closed() { slh_record_query "$1" "$SLH_RECORD_CLOSED_JQ"; }
slh_record_done()   { slh_record_query "$1" "$SLH_RECORD_DONE_JQ"; }
slh_record_facts()  { printf '%s' "$1" | jq -r --arg num "$2" "$SLH_RECORD_FACTS_JQ" 2>/dev/null; }

# The one place the "which specs are ACTIVE" question switches between the
# record and the page, used by the pre-commit attestation arm. The page half is
# the same reading the legacy path of slh_attest_walk performs.
slh_active_specs() { # slh_active_specs <proj> <rev-or-""-for-index> [revised] -> the spec numbers in that state (active by default); refuses and returns 1 on a malformed record
  local proj="$1" rev="$2" st="${3:-active}" rec rp page
  slh_record_present "$proj" "$rev"; rp=$?
  [ "$rp" -ne 2 ] || return 1
  if [ "$rp" -eq 0 ]; then
    rec="$(slh_record_show "$proj" "$rev")" || return 1
    if [ "$(slh_record_verdict "$rec")" != "ok" ]; then
      slh_refuse "SLH-RECORD-MALFORMED" ".claude/status.json is present and is not a well-formed status record, so which spec is active cannot be read from it. Nothing falls back to the STATUS.md page, because a fallback would let one syntax error buy back the frozen page readers' residual class. \
Or restore it from HEAD. Next: run jq . .claude/status.json to find the error, and fix the record (Part 3 of the edition shows the grammar)."
      return 1
    fi
    slh_record_query "$rec" "$SLH_RECORD_ACTIVE_JQ" --arg st "$st" || {
      slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading .claude/status.json, so which spec is active cannot be established. A reader that could not run has not read; refusing rather than treating the failure as an empty set. Next: run jq --version here to see why jq fails."
      return 1
    }
  else
    # The page, read from the index or the tree; a read that fails refuses.
    page="$(slh_git_blob "$proj" "$rev" specs/STATUS.md "the STATUS.md page${rev:+ at $rev}")" || return 1
    slh_live_text "$page" || return 1
    slh_attest_active_specs "$SLH_LIVE" "$st"
  fi
}

# THE TOOLS THIS FILE RUNS ON MUST WORK: a broken tool prints nothing, and nothing reads as a pass.
slh_require_toolchain() { # slh_require_toolchain
  local probe
  probe="$(printf 'x\n' | awk '{ print }' 2>/dev/null)" || probe=""
  if [ "$probe" != "x" ]; then
    slh_refuse "SLH-NO-TOOLCHAIN" "awk is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Hooks fail closed by design. Next: run echo x | awk 1 here; a working awk prints x."
    return 1
  fi
  probe="$(printf 'x\n' | sed 's/x/y/' 2>/dev/null)" || probe=""
  if [ "$probe" != "y" ]; then
    slh_refuse "SLH-NO-TOOLCHAIN" "sed is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Hooks fail closed by design. Next: run echo x | sed s/x/y/ here; a working sed prints y."
    return 1
  fi
  probe="$(printf 'x\n' | tr 'x' 'y' 2>/dev/null)" || probe=""
  if [ "$probe" != "y" ]; then
    slh_refuse "SLH-NO-TOOLCHAIN" "tr is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Hooks fail closed by design. Next: run echo x | tr x y here; a working tr prints y."
    return 1
  fi
  probe="$(printf 'x\n' | grep -E '^x$' 2>/dev/null)" || probe=""
  if [ "$probe" != "x" ]; then
    slh_refuse "SLH-NO-TOOLCHAIN" "grep is installed but does not work here, so the close verification cannot read the spec and would otherwise let this through unchecked. Hooks fail closed by design. Next: run echo x | grep x here; a working grep prints x."
    return 1
  fi
  # jq, RUN and its OUTPUT compared, so a broken jq refuses under its own code rather than blaming a sound .claude/sdd.json.
  if command -v jq >/dev/null 2>&1; then
    probe="$(printf '{"probe":"x"}\n' | jq -r '.probe' 2>/dev/null)" || probe=""
    if [ "$probe" != "x" ]; then
      slh_refuse "SLH-JQ-BROKEN" "jq is installed but does not work here: run on a one-key document it did not print the value back (it exited nonzero, or exited 0 and printed nothing). Every reader of .claude/sdd.json in this layer needs jq, so nothing below can be trusted and this refuses before reading anything. \
A broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. Your .claude/sdd.json is not the problem. Hooks fail closed by design. Next: run jq --version here to see the failure, and reinstall jq if it fails."
      return 1
    fi
  fi
  return 0
}

# The trunk name, refused when present and invalid as close-gate.sh does, because guessing "main" governs a branch nobody named:
slh_trunk() { # slh_trunk <proj>  -> prints the REDUCED trunk, or refuses
  local proj="$1" v full cand heads="" st=0
  if ! command -v jq >/dev/null 2>&1; then
    slh_refuse "SLH-NO-JQ" "jq is required to read .claude/sdd.json and is not installed. Refusing rather than assuming a trunk: a gate that cannot read its own configuration has not passed. Next: install jq, then run the git command again."
    return 1
  fi
  # The exit status is carried: a jq that EXISTS and fails would otherwise yield an
  # empty string indistinguishable from a legitimate absent key.
  if ! v="$(jq -r 'if (.trunk == null) then "main" elif ((.trunk | type) == "string" and (.trunk | length) > 0) then .trunk else "" end' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null)"; then
    slh_refuse "SLH-UNREADABLE-CONFIG" "jq ran and failed while reading .claude/sdd.json, so the trunk could not be determined. THE LIKELIER CAUSE IS THE FILE: jq was probed working before anything was read (a jq that fails refuses under SLH-JQ-BROKEN first). Refusing rather than defaulting. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean."
    return 1
  fi
  if [ -z "$v" ]; then
    slh_refuse "SLH-TRUNK-INVALID" ".claude/sdd.json declares a \"trunk\" that is not a non-empty string, so the trunk this project protects cannot be determined and every trunk check would silently pass. Or remove the key to accept the default. Next: set \"trunk\" in .claude/sdd.json to your trunk branch name, for example \"main\"."
    return 1
  fi

  # THE VALUE MUST NAME A LOCAL BRANCH (reduced by asking git); one that names none governs nothing.
  if ! git -C "$proj" show-ref --verify --quiet "refs/heads/$v" 2>/dev/null; then
    # fail-open-ok: an unresolvable spelling leaves `full` empty, the case below
    # matches nothing, and the show-ref test then REFUSES. Empty routes to a
    # refusal here, never to a pass.
    full="$(git -C "$proj" rev-parse --symbolic-full-name "$v" 2>/dev/null || true)"
    case "$full" in
      refs/heads/*)
        v="${full#refs/heads/}"
        ;;
      refs/remotes/*)
        cand="${full#refs/remotes/}"
        cand="${cand#*/}"
        if git -C "$proj" show-ref --verify --quiet "refs/heads/$cand" 2>/dev/null; then
          v="$cand"
        fi
        ;;
    esac
    # The guard bites only once the repository HAS local branches, so a fresh
    # scaffold on an unborn branch is not refused for being new. Whether it has any is read with the status
    # git returns: a listing that failed was read as none, and the guard stood down.
    if ! git -C "$proj" show-ref --verify --quiet "refs/heads/$v" 2>/dev/null; then
      heads="$(git -C "$proj" for-each-ref --count=1 refs/heads 2>/dev/null)" || st=$?
      [ "$st" -eq 0 ] || { slh_git_failed "$st" "for-each-ref --count=1 refs/heads" "whether this repository has local branches"; return 1; }
    fi
    if [ -n "$heads" ]; then
      slh_refuse "SLH-TRUNK-NOT-A-BRANCH" ".claude/sdd.json records trunk %n, which is not a local branch in this repository, so the trunk this project protects cannot be established and every trunk check would silently pass. A ref path such as refs/remotes/origin/main names a remote-tracking ref, not a local branch. \
Next: set \"trunk\" in .claude/sdd.json to the plain local branch name, for example \"main\"." "$v"
      return 1
    fi
  fi

  # AND THE CASE-VARIANT SPELLING: "MAIN" resolves on a case-insensitive filesystem, so the STORED spelling in git is returned.
  v="$(slh_canonical_branch "$proj" "$v")" || return 1 # a listing that failed refused by name inside

  printf '%s' "$v"
}

# The role paths (src, tests, ...) this project declares. Feature code lives
# under these; docs, specs and journals do not.
slh_role_paths() { # slh_role_paths <proj>
  local proj="$1"
  # THE SHAPE IS CHECKED HERE TOO: a non-object "roles" printed nothing and an unclosed spec merged in silence.
  local shape
  if ! shape="$(jq -r 'if (.roles == null) then "absent" elif ((.roles | type) == "object") then "ok" else "bad" end' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null)"; then
    slh_refuse "SLH-UNREADABLE-CONFIG" "jq ran and failed while reading the role paths from .claude/sdd.json. THE LIKELIER CAUSE IS THE FILE: jq was probed working before anything was read (a jq that fails refuses under SLH-JQ-BROKEN first). \
Refusing rather than treating an unreadable config as a project with no feature code. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean."
    return 1
  fi
  if [ "$shape" = "bad" ]; then
    slh_refuse "SLH-ROLES-SHAPE" ".claude/sdd.json has a \"roles\" value that is not an object, so the role paths this hook guards cannot be read and unreviewed feature code would reach the trunk unchallenged. Or remove the key to accept the defaults. Next: set \"roles\" in .claude/sdd.json to an object such as {\"src\": \"src\", \"tests\": \"tests\"}."
    return 1
  fi
  # The `|| true` below: grep exits non-zero when this project declared NO role paths, a
  # permissive direction the project chose in sdd.json; every close check still runs.
  # fail-open-ok: no declared role paths, so there is no feature code to detect.
  # A GLOB IN A ROLE VALUE IS REFUSED AT READ TIME: the close verification
  # expanded it against the working directory while the trunk audit matched it literally,
  # so one spelling gave two answers. A glob is not a path this layer can decide by.
  local __roles_raw __r __rest __roles_out=""
  # Every value read, an empty one too: the x keeps the trailing newlines a command substitution drops.
  # jq prints the x itself, last, and the z keeps the newline before it: a list cut short is refused.
  __roles_raw="$(jq -rj '(if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string") | . + "\n"), "x"' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null && printf z)" || __roles_raw=""
  __rest="${__roles_raw%xz}"
  [ "$__rest" != "$__roles_raw" ] || { slh_refuse "SLH-UNREADABLE-CONFIG" "jq ran and failed while reading the role paths from .claude/sdd.json, so which files are feature code is not established. Next: run jq .roles .claude/sdd.json and jq --version to see which one fails."; return 1; }
  while [ -n "$__rest" ]; do
    __r="${__rest%%$'\n'*}"
    case "$__rest" in *$'\n'*) __rest="${__rest#*$'\n'}" ;; *) __rest="" ;; esac
    # A ROLE THAT NAMES NO DIRECTORY (empty, ., ./, /, //) is refused: with its leading ./ and its
    # slashes read away nothing is left, so it would mean the whole tree or nothing and guard no code.
    slh_role_norm_v "$__r"
    if [ -z "$SLH_ROLE_NORMED" ]; then
      slh_refuse "SLH-ROLES-SHAPE" ".claude/sdd.json declares the role path %n in \"roles\", which names no directory: with its leading ./ and its slashes read away nothing is left, so it would mean the whole tree or nothing, and either reading guards no code. \
Next: in .claude/sdd.json, replace %n in \"roles\" with the directory your code lives in, or remove that entry." "$__r" "$__r"
      return 1
    fi
    case "$__r" in
      *'*'*|*'?'*|*'['*)
        slh_refuse "SLH-ROLES-SHAPE" ".claude/sdd.json declares the role path %n, which carries a glob character (* ? [). The layers that read this list would not agree about it: the close verification would expand it against the working directory while the push-time audit matches it literally, so one spelling would mean two different sets and work could reach the trunk unchallenged. \
Next: replace %n in \"roles\" with the directory it means, one role per path." "$__r" "$__r"
        return 1 ;;
    esac
    # A `..` SEGMENT IS REFUSED THE SAME WAY: the paths git gives never carry one, so
    # such a role matched nothing and guarded nothing. It is never collapsed.
    case "/$__r/" in
      */../*)
        slh_refuse "SLH-ROLES-SHAPE" ".claude/sdd.json declares the role path %n, which has a .. segment. Git records no path with one, so the role would match nothing at any layer and the work under it would reach the trunk unchallenged, with nothing said. Next: replace %n in \"roles\" with the directory path from the repository root." "$__r" "$__r"
        return 1 ;;
    esac
    # AND A `.` SEGMENT, which the paths git gives never carry either, so `src/./`
    # guarded nothing. A LEADING ./ is not one: every reader drops it, and ./src is src.
    __rt="$__r"; while [ "${__rt#./}" != "$__rt" ]; do __rt="${__rt#./}"; done
    case "/$__rt/" in
      */./*)
        slh_refuse "SLH-ROLES-SHAPE" ".claude/sdd.json declares the role path %n, which has a . segment after its start. Git records no path with one, so the role would match nothing at any layer and the work under it would reach the trunk unchallenged, with nothing said. Next: replace %n in \"roles\" with the directory path from the repository root." "$__r" "$__r"
        return 1 ;;
    esac
    __roles_out="$__roles_out$__r
"
  done
  printf '%s' "$__roles_out"
}

# The one normalisation every reader of a role path uses: leading ./
# dropped, runs of / collapsed, a leading and a trailing / removed. Written out at
# three sites, it was forgotten at a fourth, where `src/` then matched nothing.
# THE ONE CASE FOLD: the ASCII fold the C locale gives tr, A to Z and nothing else, with the trailing newlines a
# command substitution drops dropped too, so a name folds to the bytes the tr pipeline gave it. In the shell, so a
# tr that dies mid-read can never turn a name into an empty answer that matches another empty one.
slh_fold() { # slh_fold <text> -> SLH_FOLD
  local v="$1"
  v="${v//A/a}"; v="${v//B/b}"; v="${v//C/c}"; v="${v//D/d}"; v="${v//E/e}"; v="${v//F/f}"; v="${v//G/g}"
  v="${v//H/h}"; v="${v//I/i}"; v="${v//J/j}"; v="${v//K/k}"; v="${v//L/l}"; v="${v//M/m}"; v="${v//N/n}"
  v="${v//O/o}"; v="${v//P/p}"; v="${v//Q/q}"; v="${v//R/r}"; v="${v//S/s}"; v="${v//T/t}"; v="${v//U/u}"
  v="${v//V/v}"; v="${v//W/w}"; v="${v//X/x}"; v="${v//Y/y}"; v="${v//Z/z}"
  while [ "${v%$'\n'}" != "$v" ]; do v="${v%$'\n'}"; done
  SLH_FOLD="$v"
}
slh_role_norm_v() { # slh_role_norm_v <role> -> SLH_ROLE_NORMED, the comparable path, empty when there is none; no fork
  local rp="$1"
  local ds=// s=/ # runs of / squeezed in the shell, not by tr, which saves a fork and cannot die mid-read
  while [ "${rp#./}" != "$rp" ]; do rp="${rp#./}"; done
  while [ "${rp#*//}" != "$rp" ]; do rp="${rp//$ds/$s}"; done
  rp="${rp#/}"
  rp="${rp%/}"
  [ "$rp" = "." ] && rp=""
  SLH_ROLE_NORMED="$rp"
}
slh_role_in() { # slh_role_in <lines> <normalised role>: 0 when a line is the role or lies under it, with no process that can fail
  case $'\n'"$1"$'\n' in *$'\n'"$2"/*|*$'\n'"$2"$'\n'*) return 0 ;; esac; return 1
}
slh_role_norm() { # slh_role_norm <role> -> the comparable path on stdout, empty when there is none
  slh_role_norm_v "$1"; printf '%s' "$SLH_ROLE_NORMED"
}

# A BRANCH NAME IS A REF, NOT A STRING: on a case-insensitive filesystem HEAD can answer "MAIN", so names compare by the stored spelling in git.
slh_canonical_branch() { # slh_canonical_branch <proj> <name> -> stored spelling; 2 after refusing a listing that failed
  local proj="$1" name="$2" heads st=0
  [ -n "$name" ] || return 0
  # The branches, read once with the status git returns: through a pipe the status was lost, a
  # listing that failed matched nothing, and a case-variant trunk read as another branch, so the gates of the trunk
  # stood down. A listing git could not produce refuses by name.
  heads="$(git -C "$proj" for-each-ref --format='%(refname:short)' refs/heads/ 2>/dev/null)" || st=$?
  [ "$st" -eq 0 ] || { slh_git_failed "$st" "for-each-ref --format=%(refname:short) refs/heads/" "the stored spelling of a branch name"; return 2; }
  case $'\n'"$heads"$'\n' in *$'\n'"$name"$'\n'*) printf '%s' "$name"; return 0 ;; esac
  # The name reaches awk through ENVIRON, not -v: -v reads escapes, and
  # The BWK awk error for a name holding a newline echoed the trunk into the output.
  SLH_BRANCH="$name" slh_filter '!n && tolower($0) == tolower(ENVIRON["SLH_BRANCH"]) { print; n = 1 }' "$heads" || { slh_awk_stopped "the branches"; return 2; }
  [ -z "$SLH_FILTERED" ] || name="$SLH_FILTERED"
  printf '%s' "$name"
}

slh_on_trunk() { # slh_on_trunk <proj> <trunk>: 0 on it, 1 not, 2 after refusing a read that failed
  # A DETACHED HEAD is "not on the trunk": symbolic-ref exits 1 for it, and commits
  # made there advance no branch ref. ANY OTHER FAILURE IS NOT A DETACHED HEAD: exit
  # 128 is git unable to read HEAD, and reading it as "not on the trunk" would let
  # pre-merge-commit pass a merge onto the trunk ungated. It refuses; callers act on 2.
  local head st=0 a b
  head="$(git -C "$1" symbolic-ref --quiet --short HEAD 2>/dev/null)" || st=$?
  case "$st" in
    0) ;;
    1) return 1 ;; # fail-open-ok: a detached HEAD, measured by the exit 1 of symbolic-ref itself, is not the trunk
    *) slh_git_failed "$st" "symbolic-ref --quiet --short HEAD" "which branch HEAD is on"; return 2 ;;
  esac
  [ -n "$head" ] || return 1
  # THE UPSTREAM DISCRIMINATOR IS REMOVED: whether a branch IS the trunk under another name is not for this hook to answer.
  # The stored spellings, each status carried out of its substitution.
  a="$(slh_canonical_branch "$1" "$head")" || return 2
  b="$(slh_canonical_branch "$1" "$2")" || return 2
  [ "$a" = "$b" ]
}

# The control characters a file name may not carry, because a line reader splits a name holding
# one: 0x01 to 0x1F and 0x7F, a bracket set. The trunk audit reads this one.
SLH_CTRL_OCTAL='\0001\0002\0003\0004\0005\0006\0007\0010\0011\0012\0013\0014\0015\0016\0017\0020\0021\0022\0023\0024\0025\0026\0027\0030\0031\0032\0033\0034\0035\0036\0037\0177'
SLH_CTRL_CHARS="$(printf '%b' "$SLH_CTRL_OCTAL")"

# Files staged for this commit, relative to HEAD (the whole index without one); the filter serves the ownership arm, which a deletion cannot fail.
slh_staged_files() { # slh_staged_files <proj> [diff-filter]; 2 after refusing a listing that failed
  # NUL-SEPARATED, AS touches_role IN THE AUDIT READS. Without -z git QUOTES a
  # name carrying a non-ASCII byte, a quote, a backslash or a control character, so
  # src/café.js failed every role test and an unspecced merge passed this hook. Each name is
  # handed on raw, one per line, so every caller keeps its interface; a list that failed or
  # was cut short refuses.
  local proj="$1" filt="${2:-}" st=0 n i out="" head=""
  local -a recs=()
  git -C "$proj" rev-parse -q --verify HEAD >/dev/null 2>&1 && head=HEAD
  slh_git_z "$proj" diff --cached --ignore-submodules=none --name-only -z --no-renames ${filt:+--diff-filter="$filt"} ${head:+"$head"} || st=$SLH_Z_RC
  recs=(${SLH_Z[@]+"${SLH_Z[@]}"}); n=${#recs[@]}
  # An empty list is "nothing staged" only when git answered; a failed listing refuses.
  [ "$st" = "0" ] || { slh_git_failed "$st" "diff --cached --name-only -z" "the list of staged files"; return 2; }
  # A NAME CARRYING A CONTROL CHARACTER IS REFUSED BY NAME, before any caller
  # compares it: a newline splits one name into two lines of this list, and `grep -qxF`
  # reads a pattern holding one as two, so an undeclared src/declared.js<LF>x matched the
  # declared src/declared.js. Refused here once, so every commit is asked (the audit asks
  # at its ownership site).
  # A DELETION IS EXEMPT, AND NEVER LISTED: a deleted name is compared with
  # nothing, so an instance holding such a name can clear it with git rm. Deletions are read
  # by their own status (--diff-filter=D) only when such a name is staged; the list callers
  # read stays unfiltered. Each refused name is bounded as found, so a newline in one name
  # never splits the message into names that are not files.
  local bad="" dels="" drec dst=0 j nlcr=$'\n\r' tab=$'\t'
  local -a drecs=()
  i=0
  while [ "$i" -lt "$n" ]; do
    case "${recs[$i]}" in
      *["$SLH_CTRL_CHARS"]*)
        if [ -z "$dels" ] && [ -z "$filt" ]; then
          dels="-"
          slh_git_z "$proj" diff --cached --ignore-submodules=none --name-only -z --no-renames --diff-filter=D ${head:+"$head"} || dst=$SLH_Z_RC
          drecs=(${SLH_Z[@]+"${SLH_Z[@]}"})
          [ "$dst" = "0" ] || { slh_git_failed "$dst" "diff --cached --name-only -z --diff-filter=D" "the list of staged deletions"; return 2; }
        fi
        drec=0
        j=0
        while [ "$j" -lt "${#drecs[@]}" ]; do
          [ "${drecs[$j]}" != "${recs[$i]}" ] || { drec=1; break; }
          j=$((j + 1))
        done
        [ "$drec" -eq 1 ] || bad="$bad${recs[$i]//[$nlcr]/$tab}"$'\n' ;;
      *) out="$out${recs[$i]}"$'\n' ;;
    esac
    i=$((i + 1))
  done
  if [ -n "$bad" ]; then
    slh_refuse "SLH-PATH-CONTROL-CHAR" "a staged file name carries a control character (a newline, a tab, a carriage return or another byte below 0x20, or 0x7F): %N. A line-by-line reader splits such a name, so it could match a declared path it is not; no hook compares it. Next: rename the file without the character, then stage the new name." "$bad"
    return 2
  fi
  printf '%s' "$out"
}

# The INDEX version of a path. `git show :path` reads the index, which is what
# both hooks are judging: the content about to become a commit, not the content
# on disk and not the content already committed.
slh_index_show() { # slh_index_show <proj> <path>; nothing for a path the index does not carry, 2 after refusing a read that failed
  # A read that failed refuses by name: empty text here once read as a missing
  # field at one check and as the pre-rule exemption at slh_rule_in_force.
  slh_git_blob "$1" "" "$2" "the index's $2"
}

slh_head_show() { # slh_head_show <proj> <path>; nothing for a path HEAD does not carry, 2 after refusing a read that failed
  slh_git_blob "$1" HEAD "$2" "HEAD's $2"
}

# Is the row of spec NUM in this STATUS.md text CLOSED? The status is a CELL, not a word anywhere
# in the row, so an ACTIVE spec whose note mentions the closure of another spec does not count.
slh_row_closed() { # slh_row_closed <status-text> <num>
  # GFM ESCAPED PIPE: `\|` is literal in a cell, so it becomes a space before the split, which keeps CLOSED in field 4:
  printf '%s\n' "$1" | sed 's/\\|/ /g' | SLH_NUM="$2" awk -F'|' '
    function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x }
    # AS TEXT: a field and an ENVIRON value are both strnum, so an unpadded cell 3,
    # 03 or 3.0 equalled 0003 as a number on every awk; the concatenation with "" makes each a string.
    NF >= 4 && (trim($2) "") == (ENVIRON["SLH_NUM"] "") {
      s = toupper(trim($4))
      if (s == "CLOSED") { found = 1 }
    }
    END { exit(found ? 0 : 1) }
  '
}

# Which chores does this change RECORD as completed? An archive line new in STATUS.md, because one already there closes nothing now.
slh_chores_completed() { # slh_chores_completed <status-new> <status-old>
  local new old line num
  # LIVE TEXT ONLY: a fenced example, an HTML comment or an
  # indented illustration reads as absent, not as an archive line.
  new="$(printf '%s\n' "$1" | awk "$SLH_LIVE_TEXT_AWK")"
  old="$(printf '%s\n' "$2" | awk "$SLH_LIVE_TEXT_AWK")"
  # fail-open-ok: grep finds nothing when no chore is archived here, which leaves
  # the result EMPTY and therefore ACCUSES: an empty list cannot satisfy the
  # closes-no-spec check, it can only fail to.
  printf '%s\n' "$new" | grep -oE "$SLH_CHORE_DONE_RE" 2>/dev/null | while IFS= read -r line; do
    num="$(printf '%s' "$line" | grep -oE 'CHORE-[0-9]+')"
    [ -n "$num" ] || continue
    # Already archived before this change? Then it is not being completed now.
    if ! grep -qE "^[-*+>[:space:]]*${num}[[:space:]]*:[[:space:]]*DONE([^A-Za-z]|$)" <<< "$old"; then
      printf '%s\n' "$num"
    fi
  done
}

# THE HEADLESS BUILD INTEGRITY CHAIN: a signature proves a key was used, not that a person decided.

# The namespace ssh-keygen signatures are bound to. A signature made for some
# other purpose with the same key must not verify as an approval, and the
# namespace is what makes that true rather than hoped.
SLH_ATTEST_NS="setlist-attestation"

# The custody models this layer knows; forge authority belongs to the stamped forge check, which this layer cannot ask.
SLH_ATTEST_CUSTODIES="signer ci-secret forge"

SLH_ATTEST_STATE=""       # "" unread, off, on, bad
SLH_ATTEST_CUSTODY=""
SLH_ATTEST_VERIFY_WITH=""
# THE CODEOWNERS BRIDGE: a close declares only files its closer owns.
#
# SLH_CODEOWNERS_AWK is the one copy: the trunk audit sources this file.
# ===========================================================================
SLH_CODEOWNERS_AWK='
function pat2re(p,   re, i, c, n, anchored, dir) {
  dir = 0; anchored = 0
  if (substr(p, length(p), 1) == "/") { dir = 1; p = substr(p, 1, length(p) - 1) }
  if (substr(p, 1, 1) == "/") { anchored = 1; p = substr(p, 2) }
  else if (index(p, "/") > 0) { anchored = 1 }
  re = ""; n = length(p); i = 1
  while (i <= n) {
    c = substr(p, i, 1)
    if (c == "*") {
      if (substr(p, i + 1, 1) == "*") {
        # ** across segments; "**/" or "/**" or "/**/" eat the slash too
        if (substr(p, i + 2, 1) == "/") { re = re "(.*/)?"; i += 3; continue }
        re = re ".*"; i += 2; continue
      }
      re = re "[^/]*"; i++; continue
    }
    if (c ~ /[.^$+(){}|\\]/) { re = re "\\" c; i++; continue }
    re = re c; i++
  }
  # an unanchored pattern matches at any depth; a match is the path itself or a
  # directory prefix of it (gitignore semantics, which the forges follow)
  if (!anchored) re = "(.*/)?" re
  return "^" re "(/.*)?$"
}
BEGIN { n = 0; bad = "" }
{
  line = $0; sub(/\r$/, "", line); ln = NR
  if (line ~ /^[[:space:]]*$/ || line ~ /^[[:space:]]*#/) next
  if (bad != "") next
  if (line ~ /^[[:space:]]*\^?\[/) { bad = "a section header ([Section] or ^[Section])"; badln = ln; next }
  if (line ~ /^[[:space:]]*!/) { bad = "a negated pattern (!pattern)"; badln = ln; next }
  if (line ~ /\\ /) { bad = "an escaped space in a pattern"; badln = ln; next }
  sub(/^[[:space:]]+/, "", line)
  # an inline comment (whitespace then #, the documented form on the forges) ends the line
  sub(/[[:space:]]+#.*$/, "", line)
  # the pattern is the first field; owners follow, whitespace-separated
  m = split(line, f, /[[:space:]]+/)
  glob_rule = f[1]
  if (glob_rule ~ /[\[\]?]/) { bad = "a character class or ? wildcard in a pattern"; badln = ln; next }
  owners = ""
  for (i = 2; i <= m; i++) {
    if (f[i] == "") continue
    if (f[i] !~ /^@[A-Za-z0-9][A-Za-z0-9_.-]*(\/[A-Za-z0-9][A-Za-z0-9_.-]*)?$/ && f[i] !~ /^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$/) { bad = "an owner that is not @login, @org/team or an email (" f[i] ")"; badln = ln; break }
    owners = owners (owners == "" ? "" : " ") f[i]
  }
  if (bad != "") next
  n++; P[n] = glob_rule; O[n] = owners
}
END {
  if (bad != "") { printf "!unreadable\t%d\t%s\n", badln, bad; exit 0 }
  if (mode == "parse") { for (i = 1; i <= n; i++) printf "%s\t%s\n", P[i], O[i]; exit 0 }
  if (mode == "owners") {
    hit = ""; found = 0
    for (i = 1; i <= n; i++) { if (ENVIRON["SLH_CO_FILE"] ~ pat2re(P[i])) { hit = O[i]; found = 1 } }
    if (found) printf "%s\n", hit
    # fail-open-ok: awk leaving its END block after printing the owners (or nothing, for an unowned path); not a shell exit
    exit 0
  }
}'

SLH_CODEOWNERS_STATE=""    # "" unread, absent, ok, bad
SLH_CODEOWNERS_PATH=""
SLH_CODEOWNERS_TEXT=""
slh_codeowners_load() { # slh_codeowners_load <proj> [rev] -> 0 with the file read (or absent), 1 after refusing an unreadable one
  local proj="$1" rev="${2:-}" cand text bad
  SLH_CODEOWNERS_STATE="absent"; SLH_CODEOWNERS_PATH=""; SLH_CODEOWNERS_TEXT=""
  for cand in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
    if [ -n "$rev" ]; then
      # Read for its status: a candidate not there is skipped; a read that failed
      # refuses by name, never as an ownership file that is absent.
      text="$(slh_git_blob "$proj" "$rev" "$cand" "the ownership file $cand at $rev")" || { SLH_CODEOWNERS_STATE="bad"; SLH_CODEOWNERS_PATH="$cand"; SLH_REFUSED=1; return 1; }
      [ -n "$text" ] || continue
    else
      [ -f "$proj/$cand" ] || continue
      # A file that EXISTS and cannot be read is refused, never skipped as absent: skipping
      # fell through to a root CODEOWNERS the forge would never consult.
      if ! text="$(cat "$proj/$cand" 2>/dev/null)"; then
        SLH_CODEOWNERS_STATE="bad"; SLH_CODEOWNERS_PATH="$cand"
        slh_refuse "SLH-CODEOWNERS-UNREADABLE" "%t exists and cannot be read (a permissions problem, not a grammar one), so a close that declares files cannot be checked against it; an ownership file the forge would consult is not skipped as absent. \
Removing the file also clears this, and is the repository owner's decision: it gives up the ownership check, so no close is compared with the owners it names and the forge stops requiring their review. Next: make %t readable, for example with chmod u+r %t." "$cand" "$cand" "$cand"
        return 1
      fi
    fi
    SLH_CODEOWNERS_PATH="$cand"; SLH_CODEOWNERS_TEXT="$text"
    break
  done
  [ -n "$SLH_CODEOWNERS_PATH" ] || return 0
  bad="$(printf '%s\n' "$SLH_CODEOWNERS_TEXT" | awk -v mode=parse "$SLH_CODEOWNERS_AWK" | grep '^!unreadable' || true)" # fail-open-ok: no refusal line means the file parsed; the emptiness is the pass, and an awk that died leaves the parse below empty, which owners_of reads as "no owners" and the check as "nothing to compare", which is the reading the design itself gives of an owner-less pattern
  if [ -n "$bad" ]; then
    SLH_CODEOWNERS_STATE="bad"
    slh_refuse "SLH-CODEOWNERS-UNREADABLE" "line %t of %t uses %t, which this reader does not evaluate; a close that declares files under an unreadable ownership file cannot be checked against it. \
The reader accepts the core grammar the forges share (a path pattern with /, * and **, then owners as @login, @org/team or an email; last match wins). Or remove the declaring close's files from the file's scope. Next: rewrite that line within the core grammar named above." \
      "$(printf '%s' "$bad" | cut -f2)" "$SLH_CODEOWNERS_PATH" "$(slh_codeowners_what "$(printf '%s' "$bad" | cut -f3)")"
    return 1
  fi
  SLH_CODEOWNERS_STATE="ok"
  return 0
}
slh_codeowners_owners_of() { # slh_codeowners_owners_of <file> -> the owners of the last matching pattern, space-separated (empty when none)
  [ "$SLH_CODEOWNERS_STATE" = "ok" ] || return 0
  printf '%s\n' "$SLH_CODEOWNERS_TEXT" | SLH_CO_FILE="$1" awk -v mode=owners "$SLH_CODEOWNERS_AWK" # the file through ENVIRON, never escape-decoded
}
# slh_owns_codeowners_check <what> <verdict-mode> <identity-kind> <identity> <file...>: an unmatched identity is reported, never refused.
SLH_CODEOWNERS_RESOLVER=""
slh_owns_codeowners_check() {
  local what="$1" mode="$2" kind="$3" ident="$4"; shift 4
  local f owners o matched unresolved lc_ident lc_o ans
  [ "$SLH_CODEOWNERS_STATE" = "ok" ] || return 0
  slh_fold "$ident"; lc_ident="$SLH_FOLD"
  for f in "$@"; do
    owners="$(slh_codeowners_owners_of "$f")"
    [ -n "$owners" ] || continue
    matched=0; unresolved=""
    for o in $owners; do
      slh_fold "$o"; lc_o="$SLH_FOLD"
      case "$kind:$o" in
        email:@*)
          unresolved="$unresolved $o" ;;
        email:*)
          [ "$lc_o" = "$lc_ident" ] && matched=1 ;;
        login:@*/*)
          ans="unknown"; [ -n "$SLH_CODEOWNERS_RESOLVER" ] && ans="$("$SLH_CODEOWNERS_RESOLVER" "$o" "$ident")"
          case "$ans" in yes) matched=1 ;; no) ;; *) unresolved="$unresolved $o" ;; esac ;;
        login:@*)
          [ "$lc_o" = "@$lc_ident" ] && matched=1 ;;
        login:*)
          ans="unknown"; [ -n "$SLH_CODEOWNERS_RESOLVER" ] && ans="$("$SLH_CODEOWNERS_RESOLVER" "$o" "$ident")"
          case "$ans" in yes) matched=1 ;; no) ;; *) unresolved="$unresolved $o" ;; esac ;;
      esac
      [ "$matched" = "1" ] && break
    done
    [ "$matched" = "1" ] && continue
    if [ -n "$unresolved" ]; then
      # REPORT, never a refusal: an identity this layer cannot read is not a mismatch,
      # so refusing on it would be a false denial. The forge check resolves it.
      slh_line "%t: %n is declared by this close and %t assigns it to %n, which this layer cannot resolve against %n (%t); the forge check resolves handles and teams against the forge. Reported, not refused." "$what" "$f" "$SLH_CODEOWNERS_PATH" "${unresolved# }" "$ident" "$kind"
      printf 'setlist [SLH-OWNS-CODEOWNERS-UNRESOLVED] %s\n' "$SLH_LINE" >&2
      continue
    fi
    if [ "$mode" = "refuse" ]; then
      slh_refuse "SLH-OWNS-CODEOWNERS" "%t: %n is declared by this close and %t assigns it to %n, which does not include %n. A close may declare only files its closer owns under the repository's own ownership file. Or change the ownership file through its own review. Next: ask an owner named above to close the spec." "$what" "$f" "$SLH_CODEOWNERS_PATH" "$owners" "$ident"
    else
      slh_line "%t (advisory): %n is declared by this close and %t assigns it to %n, which does not include %n (the merging clone's git identity, a claim). The push-time audit and the forge check refuse on this; fix it before pushing." "$what" "$f" "$SLH_CODEOWNERS_PATH" "$owners" "$ident"
      printf 'setlist [SLH-OWNS-CODEOWNERS] %s\n' "$SLH_LINE" >&2
    fi
  done
  return 0
}

# What slh_verify_close last declared, for step 9 of the forge check (its own identity); empty when the close declared nothing.
SLH_OWNS_DECLARED=""
SLH_CODEOWNERS_MODE="advise"

# THE FORGE CHECK REGISTERS ITSELF HERE, and nothing else does: it is reset at load, so the environment cannot supply a verifier.
SLH_ATTEST_FORGE_VERIFIER=""

# slh_attest_load <proj> -> 0 with the three globals set, 1 after refusing.
# THREE RULES:
#   1. `required` absent or false means the feature is OFF, and off is
#      byte-identical to an instance that never heard of it: no warning, no half-mechanism.
#      The suite pins the pre-feature hook blobs (in KNOWN_SETLIST_HOOK_BLOBS), runs both
#      generations over the same cases and compares stdout, stderr and exit BYTE FOR BYTE.
#   2. `required: true` with no readable custody and verify_with is a REFUSAL, NOT a
#      default: a half-configured integrity chain must not be reachable by omission.
#   3. Whatever is declared is PRINTED at every verification (in slh_attest_require).
slh_attest_load() { # slh_attest_load <proj>
  local proj="$1" raw verdict rest known c
  if [ -n "$SLH_ATTEST_STATE" ]; then
    [ "$SLH_ATTEST_STATE" = "bad" ] && return 1
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    SLH_ATTEST_STATE="bad"
    slh_refuse "SLH-ATTEST-UNVERIFIABLE" "jq is required to read the attestation declaration from .claude/sdd.json and is not installed, so whether this project requires an approval attestation could not be determined. That is not the same as 'not required', and it is not cleared by setting \"required\": false, because reading that setting needs jq too. \
Next: install jq, then run the git command again."
    return 1
  fi
  # the jq STATUS is carried rather than discarded, for the reason slh_trunk and slh_scan_exclusions_load both carry it:
  if ! raw="$(jq -r '
        (.attestation // null) as $a
        | if ($a == null) then "off"
          elif (($a | type) != "object") then "shape"
          elif (($a.required // false) != true) then "off"
          elif ((($a.custody // "") | type) != "string") then "shape"
          elif ((($a.verify_with // "") | type) != "string") then "shape"
          elif (($a.custody // "") == "" or ($a.verify_with // "") == "") then "incomplete"
          else "on " + $a.custody + " " + $a.verify_with end' \
        "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null)"; then
    SLH_ATTEST_STATE="bad"
    slh_refuse "SLH-ATTEST-UNVERIFIABLE" "jq ran and failed while reading the attestation declaration from .claude/sdd.json, so whether an approval attestation is required here could not be determined. THE LIKELIER CAUSE IS THE FILE: jq was probed working before anything was read (a jq that fails refuses under SLH-JQ-BROKEN first). \
Refusing rather than treating an unread file as a project that requires nothing. Next: run jq . .claude/sdd.json to find the syntax error, and jq --version only if that is clean."
    return 1
  fi
  verdict="${raw%% *}"
  case "$verdict" in
    off)
      SLH_ATTEST_STATE="off"
      return 0
      ;;
    shape)
      SLH_ATTEST_STATE="bad"
      slh_refuse "SLH-ATTEST-UNVERIFIABLE" ".claude/sdd.json has an \"attestation\" block that is not an object with string \"custody\" and \"verify_with\" values, so the custody this project claims cannot be read. Refusing rather than guessing: an unreadable custody declaration is the one state worse than declaring none, because it looks like a decision and establishes nothing. \
Removing the block also clears this, and is the repository owner's decision: it gives up the approval check, so no commit is then refused for a spec nobody approved. Next: write it as {\"required\": true, \"custody\": \"signer\", \"verify_with\": \".claude/approvers.pub\"}."
      return 1
      ;;
    incomplete)
      SLH_ATTEST_STATE="bad"
      slh_refuse "SLH-ATTEST-UNVERIFIABLE" ".claude/sdd.json declares \"attestation\": {\"required\": true} without a \"custody\" and a \"verify_with\", so this project requires an approval it has given nobody a way to check. \
THIS IS A REFUSAL AND NOT A DEFAULT: a half-configured integrity chain would verify nothing while reporting green, which is the failure this whole mechanism exists to remove. \
Setting \"required\": false also clears this, and is the repository owner's decision: it gives up the approval check, so no commit is then refused for a spec nobody approved. Next: add a \"custody\" (\"signer\", \"ci-secret\" or \"forge\") and a \"verify_with\" file to the block."
      return 1
      ;;
    on) ;;
    *)
      # An empty or unrecognised verdict means the reader did not read, a refusal and never a default.
      SLH_ATTEST_STATE="bad"
      slh_refuse "SLH-ATTEST-UNVERIFIABLE" "the attestation declaration in .claude/sdd.json could not be read (the reader returned no verdict), so whether an approval is required here is not established. Refusing rather than proceeding on an unread configuration. Next: run jq .attestation .claude/sdd.json to see the block as written."
      return 1
      ;;
  esac
  rest="${raw#on }"
  SLH_ATTEST_CUSTODY="${rest%% *}"
  SLH_ATTEST_VERIFY_WITH="${rest#* }"
  known=0
  for c in $SLH_ATTEST_CUSTODIES; do
    [ "$c" = "$SLH_ATTEST_CUSTODY" ] && known=1
  done
  if [ "$known" != "1" ]; then
    SLH_ATTEST_STATE="bad"
    slh_refuse "SLH-ATTEST-UNVERIFIABLE" ".claude/sdd.json declares custody %n, which this layer does not know how to verify, so it cannot say what an approval here would prove. The declared custody is printed in every verification precisely so that the strength of the claim travels with the claim, and a custody nobody can name has no strength to print. \
\"signer\" is a human-held key the build cannot read; \"ci-secret\" is a key the build CAN reach, which establishes that the run had the key and not that a person approved. Next: set \"custody\" to \"signer\", \"ci-secret\" or \"forge\"." "$SLH_ATTEST_CUSTODY"
    return 1
  fi
  SLH_ATTEST_STATE="on"
  return 0
}

# slh_attest_spec_hash <spec-file> -> the BL-005 digest, or nothing.
# The third implementation of one recipe (beside scripts/spec-hash.sh and the regrounding
# hook inline copy), because a stamped hook cannot depend on the plugin tree. So the suite
# drives all three over a corpus, asserts identical OUTPUT and pins the count at three; that lockstep
# is the price of the independence of the stamped hooks.
slh_attest_hash_stdin() { # slh_attest_hash_stdin  <spec bytes on stdin>
  local out=""
  # THE CUT: the lines before the first "## Closing report" outside a closed fence, read at the end
  # because only a later line says whether a fence closes; a fence never closed hides nothing.
  if command -v sha256sum >/dev/null 2>&1; then
    out="$(awk '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0; if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 } if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } } END { if (!e && o && h) e = h; n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }' | grep -v '^[-*+[:space:]]*Spec-hash:' | sha256sum | cut -d' ' -f1)"
  elif command -v shasum >/dev/null 2>&1; then
    out="$(awk '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0; if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 } if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } } END { if (!e && o && h) e = h; n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }' | grep -v '^[-*+[:space:]]*Spec-hash:' | shasum -a 256 | cut -d' ' -f1)"
  fi
  # PRESENT IS NOT WORKING. A hasher that exists and exits nonzero prints nothing, and an empty digest compared against a recorded one is not "no drift", it is no answer.
  printf '%s' "$out"
}

# THE RECIPE TAKES STDIN AND THIS IS ITS ONLY FILE WRAPPER, which is the whole reason the two are split.
slh_attest_spec_hash() { # slh_attest_spec_hash <spec-file>
  [ -f "$1" ] || return 0
  slh_attest_hash_stdin < "$1"
}

# READING A PATH FROM EITHER SOURCE (the working tree or a revision), so the verifier below has exactly one body.
slh_attest_exists() { # slh_attest_exists <proj> <rev> <path>: 0 there, 1 not, 2 a read that failed at a revision, refused by name
  if [ -z "$2" ]; then [ -f "$1/$3" ]; else slh_there_say "$1" "$2" "$3" "whether $2 carries $(slh_bound name "$3")"; fi
}

slh_attest_cat() { # slh_attest_cat <proj> <rev> <path>; the exact bytes (a hash and a signature read them); at a revision, 2 after refusing a read that failed
  local st=0
  if [ -z "$2" ]; then
    cat "$1/$3" 2>/dev/null
  else
    git -C "$1" show "$2:$3" 2>/dev/null || st=$?
    [ "$st" -eq 0 ] || { slh_git_failed "$st" "show $2:$3" "$3 at $2"; return 2; }
  fi
}

# slh_attest_verify <proj> <spec-path> -> ONE TOKEN on stdout; the caller refuses all but VERIFIED.
slh_attest_say() { # slh_attest_say <tmp> <token>
  [ -n "$1" ] && rm -rf "$1"
  printf '%s' "$2"
}

slh_attest_verify() { # slh_attest_verify <proj> <spec-path> [rev]
  local proj="$1" spec="$2" rev="${3:-}" num base docp sigp json_ok claimed_spec claimed_num
  local claimed_hash actual approver tmp doc sig allowed
  base="${spec##*/}"
  num="${base%%-*}"
  docp="specs/attest/${num}.json"
  sigp="specs/attest/${num}.sig"

  local __ae=0
  slh_attest_exists "$proj" "$rev" "$docp" || __ae=$?
  # A tree git could not read is no missing attestation: the refusal is
  # printed, and the token tells slh_attest_require it was a failed read.
  [ "$__ae" -ne 2 ] || { printf 'GIT-FAILED'; return 0; }
  [ "$__ae" -eq 0 ] || { printf 'NO-ATTESTATION'; return 0; }
  if ! command -v jq >/dev/null 2>&1; then printf 'UNVERIFIABLE-NO-TOOL'; return 0; fi
  # Nothing is materialised above this line, so these two exits need no cleanup.

  # THE DOCUMENT IS MATERIALISED ONCE, and only when the source is a tree, so jq and ssh-keygen read the same bytes.
  tmp=""
  if [ -n "$rev" ]; then
    tmp="$(mktemp -d 2>/dev/null)" || tmp=""
    # A verifier that cannot obtain a workspace has not verified.
    [ -n "$tmp" ] || { printf 'UNVERIFIABLE-NO-TOOL'; return 0; }
    slh_attest_cat "$proj" "$rev" "$docp" > "$tmp/doc" || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
    __ae=0; slh_attest_exists "$proj" "$rev" "$sigp" || __ae=$?
    [ "$__ae" -ne 2 ] || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
    if [ "$__ae" -eq 0 ]; then
      slh_attest_cat "$proj" "$rev" "$sigp" > "$tmp/sig" || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
    fi
    doc="$tmp/doc"; sig="$tmp/sig"
  else
    doc="$proj/$docp"; sig="$proj/$sigp"
  fi

  # THE SCHEMA IS CHECKED BEFORE ANY FIELD IS BELIEVED; empty or malformed is NEVER a pass.
  json_ok="$(jq -r '
      if (type != "object") then "no"
      elif (.setlist_attestation != 1) then "no"
      elif ((.spec // "") | type) != "string" or (.spec // "") == "" then "no"
      elif ((.spec_number // "") | type) != "string" or (.spec_number // "") == "" then "no"
      elif ((.spec_hash // "") | type) != "string" or ((.spec_hash // "") | test("^[0-9a-f]{64}$") | not) then "no"
      elif (.verdict != "APPROVED") then "no"
      elif ((.custody // "") | type) != "string" or (.custody // "") == "" then "no"
      elif ((.approver // "") | type) != "string" or (.approver // "") == "" then "no"
      else "yes" end' "$doc" 2>/dev/null)" || json_ok=""
  [ "$json_ok" = "yes" ] || { slh_attest_say "$tmp" MALFORMED; return 0; }

  # THE SUBJECT IS CHECKED: a signed attestation about another spec proves nothing here.
  claimed_spec="$(jq -r '.spec' "$doc" 2>/dev/null)" || claimed_spec=""
  claimed_num="$(jq -r '.spec_number' "$doc" 2>/dev/null)" || claimed_num=""
  if [ "$claimed_spec" != "${spec#"$proj"/}" ] && [ "$claimed_spec" != "$spec" ]; then
    slh_attest_say "$tmp" SUBJECT-MISMATCH; return 0
  fi
  [ "$claimed_num" = "$num" ] || { slh_attest_say "$tmp" SUBJECT-MISMATCH; return 0; }

  # WHAT BINDS IS THE BYTES, not a commit sha: the working tree a headless Builder reads changes without a commit.
  claimed_hash="$(jq -r '.spec_hash' "$doc" 2>/dev/null)" || claimed_hash=""
  if [ -n "$rev" ]; then
    # Read into the workspace first, so a failed show refuses by name
    # rather than hashing nothing into a HASH-MISMATCH.
    slh_attest_cat "$proj" "$rev" "${spec#"$proj"/}" > "$tmp/spec" || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
    actual="$(slh_attest_hash_stdin < "$tmp/spec")"
  else
    actual="$(slh_attest_cat "$proj" "$rev" "${spec#"$proj"/}" | slh_attest_hash_stdin)"
  fi
  [ -n "$actual" ] || { slh_attest_say "$tmp" UNVERIFIABLE-NO-TOOL; return 0; }
  [ "$actual" = "$claimed_hash" ] || { slh_attest_say "$tmp" HASH-MISMATCH; return 0; }

  case "$SLH_ATTEST_CUSTODY" in
    signer|ci-secret)
      [ -f "$sig" ] || { slh_attest_say "$tmp" SIGNATURE-FAILED; return 0; }
      # THE ALLOWED-SIGNERS FILE COMES FROM THE SAME SOURCE, so a push enrolling a key is judged by the keys it publishes.
      if [ -n "$rev" ]; then
        __ae=0; slh_attest_exists "$proj" "$rev" "$SLH_ATTEST_VERIFY_WITH" || __ae=$?
        [ "$__ae" -ne 2 ] || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
        [ "$__ae" -eq 0 ] || { slh_attest_say "$tmp" UNVERIFIABLE-CUSTODY; return 0; }
        slh_attest_cat "$proj" "$rev" "$SLH_ATTEST_VERIFY_WITH" > "$tmp/allowed" || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
        allowed="$tmp/allowed"
      else
        [ -f "$proj/$SLH_ATTEST_VERIFY_WITH" ] || { slh_attest_say "$tmp" UNVERIFIABLE-CUSTODY; return 0; }
        allowed="$proj/$SLH_ATTEST_VERIFY_WITH"
      fi
      command -v ssh-keygen >/dev/null 2>&1 || { slh_attest_say "$tmp" UNVERIFIABLE-NO-TOOL; return 0; }
      approver="$(jq -r '.approver' "$doc" 2>/dev/null)" || approver=""
      [ -n "$approver" ] || { slh_attest_say "$tmp" MALFORMED; return 0; }
      if ssh-keygen -Y verify -f "$allowed" -I "$approver" \
           -n "$SLH_ATTEST_NS" -s "$sig" < "$doc" >/dev/null 2>&1; then
        slh_attest_say "$tmp" VERIFIED; return 0
      fi
      slh_attest_say "$tmp" SIGNATURE-FAILED; return 0
      ;;
    forge)
      # CUSTODY C (forge): bytes verified above; authority deferred by name to the stamped forge check where the tree carries one.
      __ae=0; slh_attest_exists "$proj" "$rev" ".claude/hooks/forge-check.sh" || __ae=$?
      [ "$__ae" -ne 2 ] || { slh_attest_say "$tmp" GIT-FAILED; return 0; }
      if [ "$__ae" -eq 0 ]; then
        slh_attest_say "$tmp" DEFERRED-TO-FORGE; return 0
      fi
      slh_attest_say "$tmp" UNVERIFIABLE-CUSTODY; return 0
      ;;
  esac
  slh_attest_say "$tmp" UNVERIFIABLE-CUSTODY
}

# slh_attest_require <proj> <spec-path> <where> -> 0 allowed, 1 refused; the custody is named on a pass too, since a key the build can reach proves less.
slh_attest_require() { # slh_attest_require <proj> <spec-path> <where> [rev] [revised]
  local proj="$1" spec="$2" where="$3" rev="${4:-}" vword strength __forge_no_check
  slh_attest_load "$proj" || return 1
  [ "$SLH_ATTEST_STATE" = "on" ] || return 0
  # A REVISED SPEC IS BEING PLANNED AGAIN, so no approval covers work under the roles until it returns to ACTIVE.
  # At commit the revision is staged on its own; at push the range may hold work committed before it, so the push
  # names the order that passes: that work first, the revision after it.
  if [ "${5:-}" = "revised" ] && [ -n "$rev" ]; then
    slh_refuse "SLH-ATTEST-REVISED" "%t: this project declares \"attestation\": {\"required\": true} and %n is REVISED at the tip of this push, so no approval covers feature code until it returns to ACTIVE, whichever spec the code is for, as while an ACTIVE spec has no approval. Next: push the commits that carry that work without the revision (git push <remote> <the last commit before the revision>:<branch>), then push the revision on its own; or return that spec to ACTIVE through /setlist:checkpoint, which re-approves it, and push again." "$where" "$spec"
    return 1
  elif [ "${5:-}" = "revised" ]; then
    slh_refuse "SLH-ATTEST-REVISED" "%t: this project declares \"attestation\": {\"required\": true} and %n is REVISED, so no approval covers feature code until it returns to ACTIVE, whichever spec the code is for, as while an ACTIVE spec has no approval. Next: leave the files under the role paths out of the commit until that spec returns to ACTIVE through /setlist:checkpoint, which re-approves it; the revision itself commits on its own." "$where" "$spec"
    return 1
  fi

  vword="$(slh_attest_verify "$proj" "$spec" "$rev")"

  case "$SLH_ATTEST_CUSTODY" in
    signer) strength="a key the build process cannot read, which is the only custody that addresses the threat" ;;
    ci-secret) strength="A KEY THE BUILD CAN REACH: this establishes that the run had the key, not that a person approved this spec" ;;
    forge) strength="the forge as notary: the approval is the ACTIVE flip landing on the protected trunk through a required review, verified by the stamped forge check where it is required" ;;
    *) strength="an unnamed custody" ;;
  esac

  # The caller refuses anything that is not exactly VERIFIED. The default arm below
  # catches an empty token, the token of a future version and a verifier that died silent.
  case "$vword" in
    GIT-FAILED)
      # The git read of the verifier failed and it printed SLH-AUDIT-GIT-FAILED in its
      # command-substitution child, so the refusal is recorded here.
      SLH_REFUSED=1; return 1
      ;;
    VERIFIED)
      slh_line "%t: %n is covered by a valid approval attestation, verified under \"%t\" custody (%t)." "$where" "$spec" "$SLH_ATTEST_CUSTODY" "$strength"
      printf 'setlist [SLH-ATTEST-OK]: %s\n' "$SLH_LINE" >&2
      return 0
      ;;
    DEFERRED-TO-FORGE)
      # THE BYTES HALF HAS BEEN VERIFIED; THE AUTHORITY HALF IS NAMED AS UNVERIFIED AND DEFERRED TO THE LAYER THAT CAN (ratification decision 2).
      if [ -n "$SLH_ATTEST_FORGE_VERIFIER" ]; then
        local ftok num
        num="${spec##*/}"; num="${num%%-*}"
        ftok="$("$SLH_ATTEST_FORGE_VERIFIER" "$proj" "$spec" "$num" "$rev")"
        # The default arm matters here too: an empty token, a dead verifier or a
        # token from a future version all refuse.
        case "$ftok" in
          VERIFIED) return 0 ;;
          *) SLH_REFUSED=1; return 1 ;;
        esac
      fi
      local dnum; dnum="${spec##*/}"; dnum="${dnum%%-*}" # the number alone, by the expansion above: a name across a newline keeps no second line
      slh_line "%t: spec %t's approval is declared under \"forge\" custody; this layer verified the document's bytes against the spec (no drift) and does NOT verify the approval, which the forge check verifies against the protected trunk when this work reaches a pull request. This is not an approval and is not treated as one here." "$where" "$dnum"
      printf 'setlist [SLH-ATTEST-DEFERRED] %s\n' "$SLH_LINE" >&2
      return 0
      ;;
    NO-ATTESTATION)
      slh_refuse "SLH-ATTEST-MISSING" "%t: this project declares \"attestation\": {\"required\": true} and %n has no approval attestation at specs/attest/. A commit carrying feature code while that spec is ACTIVE must be covered by an approval over the spec's CURRENT bytes (declared custody: %t). \
Setting \"required\": false is the repository owner's decision and gives up the approval check, so feature code then lands on a spec nobody approved: \
it clears this commit at once, and at the forge check, where the trunk already requires approval, it applies from the pull request after the one that carries it. Next: approve the spec with /setlist:checkpoint in an interactive session, where the human is." \
        "$where" "$spec" "$SLH_ATTEST_CUSTODY"
      ;;
    MALFORMED)
      slh_refuse "SLH-ATTEST-MALFORMED" "%t: the approval attestation for %n is empty or is not the document this layer reads. EMPTY OR MALFORMED IS NEVER A PASS: an attestation nobody could parse establishes nothing, and treating it as an approval would make the whole chain decorative. \
(Declared custody: %t.) Next: re-approve the spec with /setlist:checkpoint; do not edit the attestation by hand." \
        "$where" "$spec" "$SLH_ATTEST_CUSTODY"
      ;;
    SIGNATURE-FAILED)
      slh_refuse "SLH-ATTEST-UNSIGNED" "%t: the approval attestation for %n has no signature, or its signature does not verify against %n. An unsigned or unverifiable attestation is treated exactly as an absent one. If a signing key was rotated, the retired public key stays enrolled for as long as attestations signed by it must still verify. \
(Declared custody: %t.) Next: re-approve the spec with /setlist:checkpoint in an interactive session." "$where" "$spec" "$SLH_ATTEST_VERIFY_WITH" "$SLH_ATTEST_CUSTODY"
      ;;
    SUBJECT-MISMATCH)
      slh_refuse "SLH-ATTEST-SUBJECT" "%t: the attestation filed for %n names a DIFFERENT spec. It may be perfectly valid and perfectly signed and it is still about something else, and a mechanism that checks a claim without checking its SUBJECT is checking nothing. (Declared custody: %t.) \
Next: re-approve this spec with /setlist:checkpoint; do not copy another spec's attestation." "$where" "$spec" "$SLH_ATTEST_CUSTODY"
      ;;
    HASH-MISMATCH)
      slh_refuse "SLH-ATTEST-STALE" "%t: %n has CHANGED since it was approved. The attestation covers the approved bytes and the current bytes hash to something else, so what is being built is not what anybody approved. \
Editing the spec and recomputing the hash by hand is the act this mechanism exists to make visible. (Declared custody: %t.) Next: set the spec to REVISED with Planner sign-off, then re-approve it with /setlist:checkpoint on its return to ACTIVE." \
        "$where" "$spec" "$SLH_ATTEST_CUSTODY"
      ;;
    *)
      # (The token is matched as a case pattern, unquoted, so an identifier
      # extraction does not read this test as a new identifier: the token
      # belongs to the verifier.)
      case "$SLH_ATTEST_CUSTODY:$vword" in forge:UNVERIFIABLE-CUSTODY) __forge_no_check=1 ;; *) __forge_no_check=0 ;; esac
      if [ "$__forge_no_check" = "1" ]; then
        slh_refuse "SLH-ATTEST-UNVERIFIABLE" "%t: this project declares \"custody\": \"forge\", and the tree under review carries no stamped forge check (.claude/hooks/forge-check.sh), so there is no layer to defer the approval question to and this layer refuses rather than passing on a question nobody will ask. \
Or declare a custody this layer can verify without a forge. Nothing is wrong with %n. Next: deliver the forge check with /setlist:upgrade, then require it on the trunk." \
          "$where" "$spec"
      else
        slh_refuse "SLH-ATTEST-UNVERIFIABLE" "%t: the approval attestation for %n could not be VERIFIED here (the verifier returned \"%t\"), so this layer cannot tell you whether the spec was approved. THAT IS NOT THE SAME AS NO DRIFT and it is not the same as no approval: the check could not run. \
A missing sha256 tool, a missing ssh-keygen, and an unreadable allowed-signers file at %n all look like this. (Declared custody: %t.) Next: check that sha256sum or shasum, ssh-keygen and %n are present and readable here." "$where" "$spec" "${vword:-nothing at all}" "$SLH_ATTEST_VERIFY_WITH" "$SLH_ATTEST_CUSTODY" "$SLH_ATTEST_VERIFY_WITH"
      fi
      ;;
  esac
  return 1
}

# slh_attest_walk <proj> <what> <tip> <rev-list-arg...> -> 0 allowed, 1 refused: the arm of the push layer, the last before work is shared.
slh_attest_walk() { # slh_attest_walk <proj> <what> <tip> <rev-list-arg...>
  local proj="$1" what="$2" tip="$3"; shift 3
  local revs c touched roles rp num sf status_text hits n
  slh_attest_load "$proj" || return 1
  [ "$SLH_ATTEST_STATE" = "on" ] || return 0

  # THE DIFFERENCE BETWEEN "READ NOTHING" AND "THERE WAS NOTHING", which slh_scan_walk states for the scan and which is not inherited by being written underneath it.
  if ! slh_range "$proj" "$@"; then
    slh_refuse "SLH-ATTEST-UNVERIFIABLE" "the push-time approval check could not enumerate the commits for %t, so it read nothing and has established nothing about whether this work was approved. A check that could not run has not passed. Next: run git fsck to find the missing or damaged commit, then try again." "$what"
    return 1
  fi
  revs="$SLH_REVS"; [ -n "$revs" ] || return 0

  roles="$(slh_role_paths "$proj")" || { SLH_REFUSED=1; return 1; } # the refusal was made in a substitution
  [ -n "$roles" ] || return 0

  # Does this range introduce role-path content at all? A docs-only push carries no
  # build to approve, and refusing it would make the gate a toll on every commit.
  touched=0
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    # --name-only over the commit, first parent by default and --cc for a merge, as
    # slh_scan_walk reads: the conflict resolution of a merge exists in no parent.
    local __af
    # --root because `log.showRoot=false` renders a ROOT commit as nothing. -z
    # because a name git quotes ("src/caf\303\251.js") matched no role and the push passed
    # what pre-commit refused; read through the reader family.
    # A commit git could not render refuses by name: read as no files, it carried no
    # feature code, and the approval check passed a push it had not read.
    slh_git_z "$proj" show --root --ignore-submodules=none --name-only -z --format=%H --no-ext-diff --cc --no-renames --no-show-signature --no-color "$c" \
      && [ "${SLH_Z[0]-}" = "$c" ] || { slh_git_failed "$SLH_Z_RC" "show --root --name-only -z --cc $c" "the files of a commit this push publishes"; return 1; }
    [ -z "${SLH_Z[1]-}" ] || SLH_Z[1]="${SLH_Z[1]#$'\n'}" # git prints the id first, always, and a line end before the first name
    while IFS= read -r rp; do
      [ -n "$rp" ] || continue
      slh_role_norm_v "$rp"; rp="$SLH_ROLE_NORMED"
      [ -n "$rp" ] || continue
      # A ROLE IS A LITERAL PREFIX, as the trunk audit reads it: read as a
      # regular expression, `c++` made grep exit 2 and `a.b` matched `axb/`.
      for __af in ${SLH_Z[@]+"${SLH_Z[@]}"}; do case "$__af" in "$rp" | "$rp"/*) touched=1 ;; esac; done
    done <<EOF
$roles
EOF
    [ "$touched" = "1" ] && break
  done <<EOF
$revs
EOF
  [ "$touched" = "1" ] || return 0

  # THE STATE THIS PUSH PUBLISHES, read from the tree of the tip; an unreadable inventory refuses.
  # THE RECORD, OR THE PAGE: a tip carrying .claude/status.json answers the
  # ACTIVE question from the record (malformed refuses), and the page path below is byte-identical to what shipped before.
  local active_specs revised_specs="" st __rp=0
  slh_record_present "$proj" "$tip" || __rp=$?
  [ "$__rp" -ne 2 ] || return 1
  if [ "$__rp" -eq 0 ]; then
    # THE STATUS IS CARRIED ACROSS THE SUBSHELL: slh_refuse in the helper ran in a
    # command-substitution child, so the refusal is re-recorded where the caller sees it.
    if ! active_specs="$(slh_active_specs "$proj" "$tip")" || ! revised_specs="$(slh_active_specs "$proj" "$tip" revised)"; then
      SLH_REFUSED=1
      return 1
    fi
  else
    __rp=0; slh_there_say "$proj" "$tip" specs/STATUS.md "whether this push publishes specs/STATUS.md" || __rp=$?
    [ "$__rp" -ne 2 ] || return 1
    if [ "$__rp" -eq 1 ]; then
      slh_refuse "SLH-ATTEST-UNVERIFIABLE" "%t brings feature code, and specs/STATUS.md could not be read from the tree this push would publish, so which spec is being built cannot be established and no approval can be checked against it. Refusing rather than treating an unreadable inventory as a push with nothing active. \
Next: commit specs/STATUS.md, the spec inventory, on the branch you push, then push again." "$what"
      return 1
    fi
    # Read with the status git returns: through a pipe a failed read gave an empty inventory, no
    # ACTIVE spec, and nothing to check.
    status_text="$(slh_git_blob "$proj" "$tip" specs/STATUS.md "the inventory this push would publish")" || { SLH_REFUSED=1; return 1; }
    slh_live_text "$status_text" || return 1; status_text="$SLH_LIVE"
    active_specs="$(slh_attest_active_specs "$status_text")" && revised_specs="$(slh_attest_active_specs "$status_text" revised)" || { SLH_REFUSED=1; return 1; }
  fi
  for num in $active_specs $revised_specs; do
    # The spec file AS THE TIP HOLDS IT, by the slh_spec_path_for exact-number-then-hyphen
    # rule, refusing a multiple match because sort order is not a choice of spec. Names are
    # read NUL-separated through the reader family, because otherwise a spec file whose name
    # git quotes would be found by no lookup and the zero-hit skip would pass the push.
    # A listing git could not produce refuses by name; a read that finds no spec file
    # still leaves none, and that skip is a question for the close verification, not this one.
    slh_tree_files "$proj" "$tip" specs/ \
      || { slh_git_failed "$SLH_Z_RC" "ls-tree -r -z --name-only $tip -- specs/" "the spec files this push would publish"; return 1; }
    sf=""; n=0
    for __af in ${SLH_Z[@]+"${SLH_Z[@]}"}; do case "$__af" in specs/"$num"-*.md) case "${__af#specs/}" in */*) ;; *) sf="$__af"; n=$((n + 1)) ;; esac ;; esac; done
    [ "$n" = "1" ] || continue
    case " $revised_specs " in *" $num "*) st=revised ;; *) st="" ;; esac
    # fail-open-ok: the refusal is recorded in SLH_REFUSED and decided by the
    # caller, so a non-zero return must not stop the remaining ACTIVE specs
    # from being checked; the operator gets all the reasons at once.
    slh_attest_require "$proj" "$sf" "$what" "$tip" "$st" || true
  done
  return 0
}

# Which specs are ACTIVE according to a STATUS.md text? The attestation predicate is about the spec being BUILT, and ACTIVE is what "being built" is spelled as.
slh_attest_active_specs() { # slh_attest_active_specs <status-text> [revised]
  slh_filter '
    function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x }
    { gsub(/\\[|]/, " ") }
    NF >= 4 && toupper(trim($4)) == toupper(st) && trim($2) ~ /^[0-9]+[a-z]*$/ { print trim($2) }
  ' "$1" -F'|' -v st="${2:-active}" && { slh_text "$SLH_FILTERED"; return 0; }
  slh_awk_stopped "which specs specs/STATUS.md records as ${2:-active}"
  return 1
}

# THE CLOSE VERIFICATION, over the index: a clean automatic merge has no MERGE_HEAD to name the close.
# --- THE DIAGRAM HALF -----------------------------
#
# A diagram is a set of CLAIMS about the tree, and this block compares each claim to a
# fact. Nothing runs on an instance that has not opted in: while docs/diagrams/ is absent
# every reader below returns before reading, so such an instance
# behaves byte-identically (the absence differential in the suite proves it).
#
# THE SWITCH IS READ IN THE TREE OF THE FIRST PARENT, never the worktree tip
# or the tree of the commit itself, so history from before the directory existed is never armed and
# the commit that CREATES docs/diagrams/ is not judged by the checks it turns on: an opt-in
# must not become a wall.
#
# The file list comes from the FIELD TEXT of the Closing report, not .claude/status.json:
# the record refuses any spec key outside status, qa_pass_1, diagram and
# driver as malformed on the ordinary path, so a new key would make every older
# clone in the repository refuse ordinary commits.

slh_report() { # slh_report <code> <sentence> [<value>...]: prints, never refuses
  local code="$1"; shift; slh_line "$@"
  printf 'setlist report [%s]: %s\n' "$code" "$SLH_LINE" >&2
}
slh_items() { # slh_items <lines> <more>: the list of a report, one bounded line each, then "and <more> more" when <more> > 0
  local l r="$1"$'\n'; while [ -n "$r" ]; do l="${r%%$'\n'*}"; r="${r#*$'\n'}"; [ -z "$l" ] || { slh_line "%t" "$l"; printf '%s\n' "$SLH_LINE" >&2; }; done
  [ "${2:-0}" -le 0 ] || printf '  and %s more\n' "$2" >&2
}

# THE OCTOPUS ONTO THE TRUNK, refused BY NAME at merge. A close merges ONE spec
# branch, so a merge bringing two or more heads onto the trunk is never a compliant close.
# The hooks count heads differently because git hands them different state: pre-commit
# reads $GIT_DIR/MERGE_HEAD of a merge git left staged; pre-merge-commit runs inside the
# merge, where NO MERGE_HEAD exists and the only signal is the GITHEAD_<sha> variables of git.
# That variable is not a documented hook interface, so this is an early refusal only: the
# trunk audit refuses the same commit at push (SLH-OCTOPUS-MERGE), and the suite pins the
# variable on each platform so a git that stops setting it fails a case.
# slh_merged_head <proj> -> the ONE head the merge brings in, read as said above;
# an octopus, or no merge, prints nothing.
slh_merged_head() { # slh_merged_head <proj>
  local gd heads
  gd="$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null)" || return 0
  if [ -f "$gd/MERGE_HEAD" ]; then
    heads="$(awk 'NF' "$gd/MERGE_HEAD" 2>/dev/null)"
  else
    heads="$(compgen -v GITHEAD_ | grep -E '^GITHEAD_[0-9a-f]{40}$' | sed 's/^GITHEAD_//' || true)" # fail-open-ok: the variable-name listing on the GITHEAD_ prefix lists only those names; no variable is no merge head, and nothing below is excused by an empty read
  fi
  [ "$(grep -c . <<< "$heads")" = "1" ] && printf '%s' "$heads"
  return 0
}
slh_refuse_octopus() { # slh_refuse_octopus <trunk> <merged-head-count>
  [ "${2:-0}" -gt 1 ] 2>/dev/null || return 0
  slh_refuse "SLH-OCTOPUS-MERGE" "this merge brings %t branches onto %n at once. A close merges ONE spec branch, so an octopus onto the trunk is never a compliant close, whatever its branches carry. Next: run git merge --abort, then merge each branch on its own." "$2" "$1"
}

# THE WINDOWS SPELLINGS OF A PATH, READ AS ONE. Under Git Bash a path can
# arrive as C:\x\y, C:/x/y or /c/x/y (file_path, cwd, CLAUDE_PROJECT_DIR, --git-common-dir,
# a recorded core.hooksPath), and a reader testing for a leading / read the first two as
# relative. Under MSYS or Cygwin all three become the spelling git itself uses, C:/x/y, because that is
# the one whose `cd -P` answers the form of the project root wherever a mount covers the path (Git
# Bash mounts Temp at /tmp). Elsewhere the value is unchanged, since "C:" is an ordinary
# directory name there. The result is left in SLH_PATH_NORMED, so a
# caller pays no subshell. LOCKSTEP: byte-identical in scope-hook.sh and
# setlist-hook-lib.sh, asserted.
slh_path_norm() { # slh_path_norm <path> -> SLH_PATH_NORMED
  local p="$1"
  case "${OSTYPE:-}" in
    msys*|cygwin*)
      case "$p" in
        [A-Za-z]:[\\/]*|[A-Za-z]:) p="${p//\\//}"; [ "${#p}" -eq 2 ] && p="$p/" ;;
        /[A-Za-z]/*|/[A-Za-z]) p="${p:1:1}:/${p:3}" ;;
      esac ;;
  esac
  SLH_PATH_NORMED="$p"
}
# slh_path_abs <path>: rc 0 for an absolute path, a drive spelling counting only under MSYS
# or Cygwin, where slh_path_norm writes one; elsewhere C:/x stays relative. LOCKSTEP too.
slh_path_abs() { case "$1" in /*) return 0 ;; [A-Za-z]:/*) case "${OSTYPE:-}" in msys*|cygwin*) return 0 ;; esac ;; esac; return 1; }
# THE CHAIN RUNNER. git runs ONE hooks directory, so arming Setlist would switch
# another hook manager off, so the refresh and the stamp CHAIN it: they record its location
# as "hooks_chain" in .claude/sdd.json, and every stamped hook runs its hook of the same name
# AFTER its own verdict (unstamped names get a pass-through file). Both refusals print; the
# exit is non-zero when either refused, the Setlist status first. The record is read
# from the .claude/sdd.json of the WORKING TREE only (slh_sdd is not asked), so no pushed history
# can name a directory a hook will execute. Values: a path as core.hooksPath held it
# (relative to the top, absolute, or ~/...), or the literal "$GIT_DIR/hooks" for a manager
# in the default directory of git. A missing directory is REPORTED and refuses nothing (the other
# layer being absent is not a Setlist verdict); the directory can never be .githooks itself
# (a loop), and a record that is not a string is reported, not run.
#
# Four rules:
# - WHERE THE INDEX BECOMES THE COMMIT, THE CHAINED HOOK RUNS FIRST: a chained pre-commit
#   that restages (lint-staged) would commit bytes the Setlist scan never read, so pre-commit
#   and pre-merge-commit call slh_chain_first first and the exit trap reuses its stored status.
# - A RECORD THAT CANNOT BE READ IS NAMED (jq absent, sdd.json unparsable), never the same
#   silent return as no record, which would drop a refusing chained hook.
# - NO RE-ENTRY: the chained hook runs with SETLIST_CHAIN_DEPTH set, and a Setlist hook that
#   finds it set chains nothing and says so, rather than recursing without end.
# - ZERO REF LINES STAY ZERO: the pre-push chained hook reads no line on a push that updates
#   nothing, where a here-string would hand it one blank line.
SLH_CHAIN_RAN=""
SLH_CHAIN_CRC=0
SLH_CHAIN_V=""
slh_chain_run() { # slh_chain_run <top> <hook-name> [hook args...] -> sets SLH_CHAIN_RAN, SLH_CHAIN_CRC (0 when nothing refused) and SLH_CHAIN_V
  local top="$1" name="$2" v dir hook
  shift 2
  SLH_CHAIN_RAN=1; SLH_CHAIN_CRC=0; SLH_CHAIN_V=""
  [ -f "$top/.claude/sdd.json" ] || return 0
  grep -q 'hooks_chain' "$top/.claude/sdd.json" 2>/dev/null || [ "$?" -ne 1 ] || return 0 # 1 is no such text; above 1 grep read nothing, and jq answers
  if [ -n "${SETLIST_CHAIN_DEPTH:-}" ]; then
    slh_report "SLH-CHAIN-UNREACHABLE" "this %t hook is running inside a chained hook already (the directory recorded as \"hooks_chain\" in .claude/sdd.json holds a Setlist hook or pass-through, or runs one), so nothing was chained again; chaining it would run it without end. Record the directory the other manager's own hooks run from." "$name"
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    slh_report "SLH-CHAIN-UNREACHABLE" "jq is not installed, so the \"hooks_chain\" record in .claude/sdd.json could not be read and no chained %t hook ran. Install jq; Setlist's own hooks refuse without it too." "$name"
    return 0
  fi
  if ! v="$(jq -r 'if has("hooks_chain") then (if ((.hooks_chain | type) == "string" and (.hooks_chain | length) > 0) then "ok " + .hooks_chain else "shape" end) else "none" end' "$top/.claude/sdd.json" 2>/dev/null)" || [ -z "$v" ]; then
    slh_report "SLH-CHAIN-UNREACHABLE" "jq could not read .claude/sdd.json, so its \"hooks_chain\" record could not be read and no chained %t hook ran. Run jq . .claude/sdd.json to see the error: repair the file, or jq." "$name"
    return 0
  fi
  case "$v" in
    none) return 0 ;;
    shape)
      slh_report "SLH-CHAIN-UNREACHABLE" ".claude/sdd.json has a \"hooks_chain\" that is not a non-empty string, so no chained hook ran for %t. Set it to the directory the displaced hook manager runs from, or remove the key." "$name"
      return 0 ;;
  esac
  v="${v#ok }"
  slh_path_norm "$v"; v="$SLH_PATH_NORMED"
  # shellcheck disable=SC2088  # the quoted tilde is DELIBERATE: it matches the literal spelling a record holds, expanded by hand
  case "$v" in
    '$GIT_DIR/hooks')
      # The DEFAULT directory of git, asked of the common directory: `git rev-parse --git-path
      # hooks` answers core.hooksPath when it is set, which here is .githooks itself.
      dir="$(git -C "$top" rev-parse --git-common-dir 2>/dev/null)" || dir=""
      slh_path_norm "$dir"; dir="$SLH_PATH_NORMED"
      if [ -z "$dir" ]; then :; elif slh_path_abs "$dir"; then dir="$dir/hooks"; else dir="$top/$dir/hooks"; fi ;;
    /*) dir="$v" ;;
    [A-Za-z]:/*) if slh_path_abs "$v"; then dir="$v"; else dir="$top/$v"; fi ;;
    # A TILDE, ~/ or ~user/, expanded as git expands core.hooksPath, by git itself on a key only the command line
    # sets (no file of any scope read); a user git cannot expand, or no HOME, leaves the layer unreachable.
    '~'*) dir="$(GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -c setlist.chainpath="$v" config --type=path --get setlist.chainpath 2>/dev/null)" || dir="" ;;
    *) dir="$top/$v" ;;
  esac
  if [ -z "$dir" ] || [ ! -d "$dir" ]; then
    slh_report "SLH-CHAIN-UNREACHABLE" "the hook manager this repository chains, %n (\"hooks_chain\" in .claude/sdd.json), has no directory here, so its %t hook did not run. Install it in this clone, or remove the key if it is gone." "$v" "$name"
    return 0
  fi
  if [ "$dir" -ef "$top/.githooks" ]; then
    slh_report "SLH-CHAIN-UNREACHABLE" "\"hooks_chain\" in .claude/sdd.json names Setlist's own .githooks, which would run this hook again; nothing was chained. Record the directory the other manager runs from."
    return 0
  fi
  hook="$dir/$name"
  [ -f "$hook" ] && [ -x "$hook" ] || return 0
  SLH_CHAIN_V="$v"
  if [ -z "${PUSH_LINES+x}" ]; then
    SETLIST_CHAIN_DEPTH=1 "$hook" "$@"; SLH_CHAIN_CRC=$?
  elif [ -z "$PUSH_LINES" ]; then
    SETLIST_CHAIN_DEPTH=1 "$hook" "$@" < /dev/null; SLH_CHAIN_CRC=$?
  else
    SETLIST_CHAIN_DEPTH=1 "$hook" "$@" <<< "$PUSH_LINES"; SLH_CHAIN_CRC=$?
  fi
  return 0
}
slh_chain_first() { # slh_chain_first <top> <hook-name> [hook args...]: the chained hook, before the first predicate of this hook
  slh_chain_run "$@"
}
slh_chain_displaced() { # slh_chain_displaced <top> <hook-name> <own-status> [hook args...] -> the combined status
  local top="$1" name="$2" rc="$3"
  shift 3
  [ -n "$SLH_CHAIN_RAN" ] || slh_chain_run "$top" "$name" "$@"
  if [ "$SLH_CHAIN_CRC" -ne 0 ]; then
    slh_line_next "the chained %t hook of %n (the hook manager recorded as \"hooks_chain\" in .claude/sdd.json) refused (exit %t). Its reasons are above; Setlist's own verdict was %t. Next: fix what the chained hook's reasons above name, then try again." "$name" "$SLH_CHAIN_V" "$SLH_CHAIN_CRC" "$([ "$rc" -eq 0 ] && printf 'a pass' || printf 'a refusal too')"
    printf 'setlist [SLH-CHAIN-REFUSED]: %s\nNext: %s\n' "$SLH_LINE" "$SLH_NEXT" >&2
    [ "$rc" -ne 0 ] || rc="$SLH_CHAIN_CRC"
  fi
  [ "$rc" -eq 0 ] || slh_refusal_index_line
  return "$rc"
}
# THE LINE A REFUSAL ENDS WITH. Every git hook leaves through the EXIT trap that calls
# slh_chain_displaced, so a refused commit, merge or push prints this one fixed line once, after every
# reason, however many codes it carried. Only at the outer depth: a chained Setlist hook runs with
# SETLIST_CHAIN_DEPTH set, so the line is never printed twice. It names the appendix and the file and both
# places a reader has them (the project root from edition v1.26 on, and the plugin), and no path: a hook
# cannot know where the host installed the plugin, and a clone with no plugin has the project copy only.
slh_refusal_index_line() {
  [ -z "${SETLIST_CHAIN_DEPTH:-}" ] || return 0
  slh_line "setlist: look up a code in brackets above in the refusal index, Appendix D of setlist-operations.md, at this project root or in the Setlist plugin."
  printf '%s\n' "$SLH_LINE" >&2
}

# Present means "carries at least one tracked file". git cannot track an empty
# directory, so "the switch directory created empty" is ABSENT here by
# construction rather than by a test, which is the answer the equivalence
# generator case wants.
slh_diagram_switch_on() { # slh_diagram_switch_on <proj> <base-rev> -> 0 when armed
  # ARMED BY WHAT THE DIAGRAM HALF ITSELF WRITES, NOT BY A DIRECTORY NAME. docs/diagrams/
  # is a conventional path, so arming on any file there judged closes by checks nobody opted
  # into; the half is opt-in. Narrowing to Markdown would not help: such projects keep
  # Markdown diagrams there.
  # TWO MARKERS, because the half creates two different things: the four-line header the
  # skill requires of every drawing (written by chore/diagram-baseline or /setlist:new), and
  # a declared diagram_command, whose generated view carries no header. Both are opt-ins the
  # operator wrote. A tree whose files carry neither stays unarmed, which Known limitations
  # discloses with how to arm it.
  # A READ THAT FAILED IS NOT AN ANSWER: status 2, never 1 ("unarmed"). The hook
  # library callers read any nonzero as unarmed, so the commit layer does not move; the
  # trunk audit refuses on 2. The NUL-delimited listing reads a name git would quote.
  local proj="$1" base="$2" f t st
  [ -n "$base" ] || return 1
  slh_git_z "$proj" ls-tree -z --name-only "$base" -- .claude/sdd.json || return 2; t="${SLH_Z[0]-}"
  if [ -n "$t" ]; then
    t="$(git -C "$proj" show "$base:.claude/sdd.json" 2>/dev/null)" || return 2
    st=0; jq -Rse '((fromjson? | .diagram_command?) // "") != ""' >/dev/null 2>&1 <<< "$t" || st=$? # no JSON is a 1
    case "$st" in 0) return 0 ;; 1) ;; *) return 2 ;; esac
  fi
  # The listing is read whole by the reader family, so no writer is left mid-stream
  # and a failed listing is 2 before any answer; the first decisive file then answers.
  slh_tree_files "$proj" "$base" docs/diagrams/ || return 2
  for f in ${SLH_Z[@]+"${SLH_Z[@]}"}; do
    [ -n "$f" ] || continue
    t="$(git -C "$proj" show "$base:$f" 2>/dev/null)" || return 2
    st=0; grep -qE '^Synced by:' <<< "$t" || st=$?
    case "$st" in 0) return 0 ;; 1) ;; *) return 2 ;; esac
  done
  return 1 # fail-open-ok: a tree READ IN FULL that carries neither marker leaves the half UNARMED, exactly the behaviour before the half existed; a read that failed returns 2 above
}

# The text of one file at a revision, or in the index when the revision is empty:
# nothing when the path is absent, status 2 when git could not read it.
slh_diagram_blob() { # slh_diagram_blob <proj> <rev-or-""> <path>
  slh_there "$1" "$2" "$3" || { [ "$?" -eq 2 ] && return 2; return 0; }
  git -C "$1" show "$2:$3" 2>/dev/null || return 2
}

# The contents of every ```mermaid fence, in order, with the fences dropped. Two
# versions of steering/structure.md compared through this reader answer "did the
# diagram section change" by BYTES rather than by hunk arithmetic: a prose edit
# above the diagram leaves this output identical, and any edit inside a block
# changes it.
SLH_DIAGRAM_MERMAID_AWK='{ l=$0; sub(/\r$/,"",l) } l ~ /^[[:space:]]*```[[:space:]]*mermaid[[:space:]]*$/ { inb=1; next } inb && l ~ /^[[:space:]]*```/ { inb=0; next } inb { print l }'

# The SAME fences, one block at a time. `-v want=N` prints block N alone, and
# `-v want=0` prints the number of blocks. The render step needs each block on
# its own because a refusal has to name the block that failed, and a whole-file
# parse can only say the file is bad.
# shellcheck disable=SC2034  # consumed by the render step of scripts/forge-check.sh, which SOURCES this library; defined here, the one copy the trunk audit also sources, so the full reader set is one place
SLH_DIAGRAM_MERMAID_BLOCK_AWK='{ l=$0; sub(/\r$/,"",l) } l ~ /^[[:space:]]*```[[:space:]]*mermaid[[:space:]]*$/ { inb=1; n++; next } inb && l ~ /^[[:space:]]*```/ { inb=0; next } inb && want > 0 && n == want { print l } END { if (want == 0) print n+0 }'

# One candidate DRAWN NAME per line as "<spec-or-dash>\t<kind>\t<name>", kind being `node`,
# `subgraph id` or `subgraph title`. The spec is the `%% spec NNNN` comment on a line of its
# own directly above the declaration: Mermaid 11.14.0, the pinned forge check
# parser, reads a `%%` comment only on its own line. It attributes the next non-blank line;
# the trailing spelling is still read for drawings already made that way. The spec decides
# whose node a stale one is; the kind lets every message name what it is talking about.
#
# A DRAWN NAME COMES ONLY FROM A DECLARATION, because reading
# every bracket pair on a line would refuse ordinary Mermaid over a path nobody drew:
#
#   a["src/a"] -->|"reads (src/gone/config.json), sync"| b["src/b"] %% spec 0142
#
# So: a `%%` comment is never a declaration (the spec number is taken out of it first); edge
# label text between pipes is removed before anything is read; and a label is read only
# where its opening bracket is ATTACHED to an identifier, which is how Mermaid spells a node.
#
# SUBGRAPHS ARE READ: the id and the title are two drawn names, resolved when path-shaped and
# PRINTED as SLH-DIAGRAM-NODE-SKIPPED when not, because the skill promises every unresolved
# name comes back to the drawer.
#
# THE TRAILING TRIM: shape punctuation is stripped from both ends until neither carries any,
# and a `/` or `\` only in a matched pair, so `circ((("src/circ")))` and the cylinder,
# stadium and subroutine shapes read their path and an absolute path keeps its leading slash.
#
# NOT READ, stated rather than discovered later: the rhombus and hexagon (`{...}`) and
# asymmetric (`>...]`) shapes, which the skill does not teach, and a label attached by a space
# (`a ["src/a"]`). The render check stands behind the third.
#
# INLINE EDGE TEXT IS A LABEL. `a -- reads(src/gone/x) --> b` puts the span
# against an identifier, so the line is read the way the Mermaid lexer reads it, left to right:
# a TEXT OPENER is exactly `--`, `==` or `-.` not followed by a further link character, and
# the edge text runs to the first link token that ends it (`--` then one of `-`, `x`, `o`,
# `>`; `==` then one of `=`, `x`, `o`, `>`; a dot run then `-`), and is blanked first. Any
# other link is stepped over whole, so `a --- b(src/b)` still declares a node, as Mermaid
# 11.14.0 draws it; an opener that never closes leaves a declaration, which refuses rather than hides.
SLH_DIAGRAM_NODE_AWK='
function slh_link_end(s, j, ch) {
  while (substr(s, j, 1) == ch) j++
  if (index(">ox", substr(s, j, 1)) > 0 && substr(s, j, 1) != "") j++
  return j
}
function slh_edge_blank(s,    n, i, c, c3, o, rest, q) {
  n=length(s); i=1
  while (i < n) {
    c=substr(s, i, 2); c3=substr(s, i+2, 1); o=""
    if (c == "--") {
      if (c3 == "" || index("-xo>", c3) > 0) { i=slh_link_end(s, i+2, "-"); continue }
      o="-"
    } else if (c == "==") {
      if (c3 == "" || index("=xo>", c3) > 0) { i=slh_link_end(s, i+2, "="); continue }
      o="="
    } else if (c == "-.") {
      if (c3 == "." || c3 == "-") {
        i+=2
        while (substr(s, i, 1) == "-" || substr(s, i, 1) == ".") i++
        if (substr(s, i, 1) != "" && index(">ox", substr(s, i, 1)) > 0) i++
        continue
      }
      o="."
    } else { i++; continue }
    rest=substr(s, i+2)
    if (o == "-") q=match(rest, /--[-xo>]/)
    else if (o == "=") q=match(rest, /==[=xo>]/)
    else q=match(rest, /\.+-/)
    if (q == 0) { i+=2; continue }
    s=substr(s, 1, i+1) sprintf("%" (RSTART-1) "s", "") substr(s, i+1+RSTART)
    i=i+1+RSTART
  }
  return s
}
{ l=$0; sub(/\r$/,"",l) }
l ~ /^[[:space:]]*```[[:space:]]*mermaid[[:space:]]*$/ { inb=1; pend=""; next }
inb && l ~ /^[[:space:]]*```/ { inb=0; next }
!inb { next }
l ~ /^[[:space:]]*%%[[:space:]]*spec[[:space:]]*[0-9]+[[:space:]]*$/ {
  pend=l; sub(/^[[:space:]]*%%[[:space:]]*spec[[:space:]]*/, "", pend); sub(/[[:space:]]+$/, "", pend); next
}
l ~ /^[[:space:]]*$/ { next }
{
  sp="-"
  if (match(l, /%%[[:space:]]*spec[[:space:]]*[0-9]+/)) {
    s=substr(l, RSTART, RLENGTH); sub(/^%%[[:space:]]*spec[[:space:]]*/, "", s); sp=s
    l=substr(l, 1, RSTART-1)
  } else if (pend != "") sp=pend
  pend=""
  sub(/%%.*$/, "", l)
  while (match(l, /\|[^|]*\|/)) l=substr(l, 1, RSTART-1) " " substr(l, RSTART+RLENGTH)
  nc=0
  if (match(l, /^[[:space:]]*subgraph[[:space:]]/) || l ~ /^[[:space:]]*subgraph[[:space:]]*$/) {
    rest=l; sub(/^[[:space:]]*subgraph[[:space:]]*/, "", rest)
    if (match(rest, /[[(]/)) {
      nc++; ck[nc]="subgraph id"; cv[nc]=substr(rest, 1, RSTART-1)
      tail=substr(rest, RSTART); cl=(substr(tail, 1, 1) == "[") ? "]" : ")"
      ci=index(substr(tail, 2), cl)
      if (ci > 0) { nc++; ck[nc]="subgraph title"; cv[nc]=substr(tail, 2, ci-1) }
    } else { nc++; ck[nc]="subgraph id"; cv[nc]=rest }
  } else {
    rest=slh_edge_blank(l)
    while (match(rest, /[A-Za-z0-9_.-][[(]/)) {
      tail=substr(rest, RSTART+RLENGTH-1); cl=(substr(tail, 1, 1) == "[") ? "]" : ")"
      ci=index(substr(tail, 2), cl)
      if (ci == 0) { rest=substr(rest, RSTART+RLENGTH); continue }
      nc++; ck[nc]="node"; cv[nc]=substr(tail, 2, ci-1)
      rest=substr(tail, ci+2)
    }
  }
  for (i=1; i <= nc; i++) {
    vword=cv[i]; ch=1; g=0
    while (ch == 1 && g < 8) {
      g++; ch=0
      sub(/^[[:space:]]+/, "", vword); sub(/[[:space:]]+$/, "", vword)
      n=length(vword); a=substr(vword, 1, 1); b=substr(vword, n, 1)
      if (n < 2) { ch=0 }
      else if ((a == "\"" && b == "\"") || (a == "\047" && b == "\047")) { vword=substr(vword, 2, n-2); ch=1 }
      else if ((a == "/" || a == "\\") && (b == "/" || b == "\\")) { vword=substr(vword, 2, n-2); ch=1 }
      else {
        if (index("[(", a) > 0) { vword=substr(vword, 2); ch=1 }
        n=length(vword)
        if (n >= 1 && index(")]", substr(vword, n, 1)) > 0) { vword=substr(vword, 1, n-1); ch=1 }
      }
    }
    if (vword != "") print sp "\t" ck[i] "\t" vword
  }
}'

# The field line, read through the same two filters the rest of the close
# verification reads a spec through: a fenced example is not a Closing report
# and commented-out text is not live.
slh_diagram_field_line() { # slh_diagram_field_line <spec-text> -> the field line, or empty
  # ONE LINE, deliberately: the suite live-text pin reads each field reader as a single
  # line and requires the live-text rule ON IT, so a split reader would read as a raw grep.
  printf '%s\n' "$1" | awk "$SLH_TEMPLATE_FENCE_AWK" | awk "$SLH_LIVE_TEXT_AWK" | grep -E '^[-*+>[:space:]]*Architecture diagram:' | awk 'NR == 1'
}

slh_diagram_field_answer() { # slh_diagram_field_answer <field-line> -> updated | no-impact | ""
  local a
  a="${1#*Architecture diagram:}"
  a="$(printf '%s' "$a" | sed -e 's/<[^>]*>//g' -e 's/^[[:space:]]*//')"
  case "$a" in
    updated*)   printf 'updated' ;;
    "no impact"*) printf 'no-impact' ;;
    *) printf '' ;;
  esac
}

# The parenthesised list, one path per line. A path containing a comma cannot be named,
# and the check below then reads it as "named and not in the diff", which REFUSES: the
# safe direction, chosen over a parser that guesses where a file name ends.
slh_diagram_field_files() { # slh_diagram_field_files <field-line> -> one path per line
  local a inner
  a="${1#*Architecture diagram:}"
  a="$(printf '%s' "$a" | sed -e 's/<[^>]*>//g')"
  case "$a" in *"("*")"*) ;; *) return 0 ;; esac
  inner="${a#*(}"; inner="${inner%)*}"
  printf '%s' "$inner" | tr ',' '\n' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^`//' -e 's/`$//' | grep -v '^$' || true # fail-open-ok: grep exits 1 on an empty list and the caller reads an empty list as "updated, naming nothing", which REFUSES as SLH-DIAGRAM-CLAIM; the status can only suppress a non-match, never hide a match
}

# The diagram files THIS change touched: anything under docs/diagrams/, plus
# steering/structure.md when and only when its Mermaid blocks differ between the
# two trees. `rev_new` empty means the index, which is what the hooks judge.
slh_diagram_touched() { # slh_diagram_touched <proj> <base-rev> <rev-new-or-""> <changed-files>
  # A version git could not read yields empty text, which DIFFERS from a present one and
  # counts the file as touched (the accusing direction); the status is 2
  # when a read failed, of git or of awk, and both callers refuse on it.
  local proj="$1" base="$2" new="$3" changed="$4" old_b new_b st=0 f
  while IFS= read -r f; do case "$f" in docs/diagrams/*) printf '%s\n' "$f" ;; esac; done <<< "$changed"
  if [[ $'\n'"$changed"$'\n' == *$'\n'steering/structure.md$'\n'* ]]; then
    old_b="$(slh_diagram_blob "$proj" "$base" steering/structure.md)" || st=2
    old_b="$(awk "$SLH_DIAGRAM_MERMAID_AWK" <<< "$old_b")" || st=2
    new_b="$(slh_diagram_blob "$proj" "$new" steering/structure.md)" || st=2
    new_b="$(awk "$SLH_DIAGRAM_MERMAID_AWK" <<< "$new_b")" || st=2
    [ "$old_b" = "$new_b" ] || printf '%s\n' 'steering/structure.md'
  fi
  return "$st"
}

# A DRAWN PATH OUTSIDE THE REPOSITORY: an absolute path, or one whose `..` segments
# climb above the root once `.` and empty segments are dropped (`../app`, `src/../../x`). git
# refuses such a path with exit 128, a failed read, so the node checks ask this first and
# report the name as not verified, while a git that fails on a path inside stays a refusal.
slh_diagram_outside() { # slh_diagram_outside <path> -> 0 when the path is absolute or leaves the repository
  local seg d=0
  local -a segs
  case "$1" in /*) return 0 ;; esac
  IFS=/ read -r -a segs <<< "$1"
  for seg in ${segs[@]+"${segs[@]}"}; do
    case "$seg" in
      ''|.) ;;
      ..) d=$((d - 1)); [ "$d" -ge 0 ] || return 0 ;;
      *) d=$((d + 1)) ;;
    esac
  done
  return 1
}

slh_diagram_path_exists() { slh_there "$@"; } # slh_diagram_path_exists <proj> <rev-or-""> <path>: 0 exists, 1 absent, 2 a read that failed

# THE TWO FIELD CHECKS (contract item 2). Both read the diff of the closing commit
# against the files the closer named, and neither runs unless the switch is on.
slh_diagram_check_field() { # slh_diagram_check_field <proj> <base> <new-or-""> <num> <spec-text> <changed-files>
  local proj="$1" base="$2" new="$3" num="$4" text="$5" changed="$6"
  local line answer named touched f missing="" __sw=0
  slh_diagram_switch_on "$proj" "$base" || __sw=$?
  case "$__sw" in 0) ;; 2) slh_diagram_read_failed "$base" "whether the diagram checks are armed"; return 1 ;; *) return 0 ;; esac
  line="$(slh_diagram_field_line "$text")"
  [ -n "$line" ] || return 0
  answer="$(slh_diagram_field_answer "$line")"
  __sw=0; touched="$(slh_diagram_touched "$proj" "$base" "$new" "$changed")" || __sw=$?
  [ "$__sw" -ne 2 ] || { slh_diagram_read_failed "${new:-}" "steering/structure.md's diagram section"; return 1; }
  case "$answer" in
    updated)
      named="$(slh_diagram_field_files "$line")"
      if [ -z "$named" ]; then
        slh_refuse "SLH-DIAGRAM-CLAIM" "spec %t's architecture-diagram field claims \"updated\" and names no files, and this instance has docs/diagrams/, so the claim cannot be checked. A claim that names nothing is not a claim. This commit touched: %t. Next: write the field as 'Architecture diagram: updated (<the files this commit changed>)'." \
          "$num" "$(if [ -n "$touched" ]; then slh_bound names "$touched"; else printf 'no diagram files at all'; fi)"
        return 1
      fi
      while IFS= read -r f; do
        [ -n "$f" ] || continue
        grep -qxF "$f" <<< "$changed" || missing="$missing${missing:+
}$f" # one name per line, as %N reads it (spec 0235, row 2)
      done <<EOF
$named
EOF
      if [ -n "$missing" ]; then
        slh_refuse "SLH-DIAGRAM-CLAIM" "spec %t's architecture-diagram field claims \"updated\" and names %N, which this commit does not touch. The files it DID touch under docs/diagrams/ or in steering/structure.md's diagram section: %t. \
Changing the named files also clears it. Next: write the field as 'Architecture diagram: updated (<the files this commit changed>)'." "$num" "$missing" "$(if [ -n "$touched" ]; then slh_bound names "$touched"; else printf 'none'; fi)"
        return 1
      fi ;;
    no-impact)
      if [ -n "$touched" ]; then
        slh_refuse "SLH-DIAGRAM-UNDECLARED" "spec %t's architecture-diagram field says \"no impact\" while this commit touches %N. A diagram changed and the close did not declare it. Next: write the field as 'Architecture diagram: updated (<those files>)'." "$num" "$touched"
        return 1
      fi ;;
    *) return 0 ;;
  esac
  return 0
}

# NODE EVIDENCE (contract item 5). Every path-shaped DRAWN NAME is resolved
# against the tree under review. A stale name the CLOSING spec drew refuses; a
# stale name an earlier spec drew is reported with its two exits.
#
# A name that is NOT path-shaped is not resolved and is REPORTED, never skipped in silence,
# because a skip nobody is told about is a hole one directory over.
# Path-shaped means "contains a slash", the only test that separates a drawn path from a
# drawn word without guessing. EVERY MESSAGE HERE NAMES THE KIND: a subgraph
# title reported as a node label is a check whose subject is not what its words say.
slh_diagram_check_nodes() { # slh_diagram_check_nodes <proj> <base> <rev-or-""> <closing-nums>
  local proj="$1" base="$2" rev="$3" closing="$4"
  local -a files; local f blob sp kind label skipped=0 skiplist="" n=0 rc=0 __sw=0 st=0 outside=0 outlist="" on=0
  slh_diagram_switch_on "$proj" "$base" || __sw=$?
  case "$__sw" in 0) ;; 2) slh_diagram_read_failed "$base" "whether the diagram checks are armed"; return 1 ;; *) return 0 ;; esac
  # The diagram files and their text, each read for its status: a listing or a
  # blob git could not read refuses by name, never reads as no diagrams or no nodes.
  if [ -z "$rev" ]; then
    slh_git_z "$proj" ls-files --cached -z -- 'docs/diagrams/*.md' 'steering/structure.md' || st=$SLH_Z_RC
    [ "$st" -eq 0 ] || { slh_git_failed "$st" "ls-files --cached -- docs/diagrams/*.md steering/structure.md" "the diagram files"; return 1; }
  else
    slh_tree_files "$proj" "$rev" docs/diagrams/ steering/structure.md || st=$SLH_Z_RC
    [ "$st" = 0 ] || { slh_git_failed "$st" "ls-tree -r --name-only $rev -- docs/diagrams/ steering/structure.md" "the diagram files"; return 1; }
  fi
  # Read through the reader family, so a name git quotes is the name it is;
  # copied, because the blob reads below use the family too. Markdown files only.
  files=(${SLH_Z[@]+"${SLH_Z[@]}"})
  for f in ${files[@]+"${files[@]}"}; do
    case "$f" in docs/diagrams/generated/*) continue ;; *.md) ;; *) continue ;; esac
    blob="$(slh_git_blob "$proj" "$rev" "$f" "the diagram file $f")" || { SLH_REFUSED=1; return 1; }
    [ -n "$blob" ] || continue
    while IFS="$(printf '\t')" read -r sp kind label; do
      [ -n "$label" ] || continue
      case "$label" in
        */*) case "$label" in *[[:space:]]*) skipped=$((skipped+1)); [ "$n" -lt 10 ] && { skiplist="$skiplist
  $(slh_bound name "$f"): $kind $(slh_bound name "$label")"; n=$((n+1)); }; continue ;; esac ;;
        *) skipped=$((skipped+1)); [ "$n" -lt 10 ] && { skiplist="$skiplist
  $(slh_bound name "$f"): $kind $(slh_bound name "$label")"; n=$((n+1)); }; continue ;;
      esac
      if slh_diagram_outside "$label"; then
        outside=$((outside+1)); [ "$on" -lt 10 ] && { outlist="$outlist
  $(slh_bound name "$f"): $kind $(slh_bound name "$label")"; on=$((on+1)); }
        continue
      fi
      __sw=0; slh_diagram_path_exists "$proj" "$rev" "$label" || __sw=$?
      [ "$__sw" -ne 0 ] || continue
      [ "$__sw" -ne 2 ] || { slh_diagram_read_failed "$rev" "whether the drawn path $label exists"; return 1; }
      if [ "$sp" != "-" ] && grep -qw "$sp" <<< "$closing"; then
        slh_refuse "SLH-DIAGRAM-STALE-NODE" "%n draws a %t %n and marks it %% spec %t, a spec this commit closes, but that path does not exist in the tree under review. A %t the closing spec introduced must be true of the tree it closes against. Next: in %n, draw the path the code actually has, or drop it." "$f" "$kind" "$label" "$sp" "$kind" "$f"
        rc=1
      else
        slh_report "SLH-DIAGRAM-STALE-NODE" "%n draws a %t %n%t, and that path does not exist in the tree under review. This is an EARLIER spec's drawing, so it is reported and not refused. The two ways out: redraw it in this close and name the file in the diagram field, or retire it with a note." "$f" "$kind" "$label" "$([ "$sp" != "-" ] && printf ' (%%%% spec %s)' "$sp")"
      fi
    done <<EOF
$(printf '%s\n' "$blob" | awk "$SLH_DIAGRAM_NODE_AWK")
EOF
  done
  if [ "$skipped" -gt 0 ]; then
    slh_report "SLH-DIAGRAM-NODE-SKIPPED" "%t drawn name%t %t not path-shaped, so %t existence was NOT verified; each is named with what it is (node, subgraph id or subgraph title):" "$skipped" "$([ "$skipped" -gt 1 ] && printf 's')" "$([ "$skipped" -gt 1 ] && printf 'are' || printf 'is')" "$([ "$skipped" -gt 1 ] && printf 'their' || printf 'its')"; slh_items "$skiplist" "$((skipped-n))"
  fi
  if [ "$outside" -gt 0 ]; then
    slh_report "SLH-DIAGRAM-NODE-SKIPPED" "%t drawn name%t %t outside the repository (an absolute path, or one that climbs above its root), so %t existence was NOT verified: this repository's tree cannot say whether another repository has it. \
Each is named with what it is:" "$outside" "$([ "$outside" -gt 1 ] && printf 's')" "$([ "$outside" -gt 1 ] && printf 'name a path' || printf 'names a path')" "$([ "$outside" -gt 1 ] && printf 'their' || printf 'its')"; slh_items "$outlist" "$((outside-on))"
  fi
  return "$rc"
}

# THE GENERATED VIEW AS A LOCKFILE (contract item 3). Absent, this reader
# returns before it reads anything and the instance is byte-identical to v1.14.
slh_command_unread() { # slh_command_unread <which declared command>
  slh_refuse "SLH-UNREADABLE-CONFIG" "jq did not read whether .claude/sdd.json declares a command for %t, so none was run and this hook judged nothing. Next: run jq . .claude/sdd.json and jq --version to see which fails." "$1"
}
slh_diagram_command_for() { # slh_diagram_command_for <proj> -> prints the command (maybe empty); 1 after refusing
  local proj="$1" raw
  raw="$(jq -r 'if has("diagram_command") then (if ((.diagram_command // "") | type) == "string" then "ok " + (.diagram_command // "") else "shape" end) else "ok " end' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null)" || raw=""
  case "$raw" in
    # The marker is stripped from the whole string once: a per-line strip
    # changed every indented line of a multi-line command.
    "ok "*) printf '%s' "${raw#ok }" ;;
    shape)
      slh_refuse "SLH-DIAGRAM-SHAPE" ".claude/sdd.json declares diagram_command and it is not a string, so the command that generates the committed view cannot be read. Refusing rather than guessing. Removing the key also clears it. Next: write it as \"diagram_command\": \"<the command that prints one Mermaid block>\"."
      return 1 ;;
    *) slh_command_unread diagram_command; return 1 ;;
  esac
  return 0
}

slh_diagram_check_lockfile() { # slh_diagram_check_lockfile <proj> <base> <rev-or-"">
  local proj="$1" base="$2" rev="$3" cmd out rc gen committed n __sw=0 st=0
  slh_diagram_switch_on "$proj" "$base" || __sw=$?
  case "$__sw" in 0) ;; 2) slh_diagram_read_failed "$base" "whether the diagram checks are armed"; return 1 ;; *) return 0 ;; esac
  cmd="$(slh_diagram_command_for "$proj")" || { SLH_REFUSED=1; return 1; }
  [ -n "$cmd" ] || return 0
  out="$( ( cd "$proj" && bash -c "$cmd" ) 2>&1 )" && rc=0 || rc=$?
  if [ "$rc" != "0" ]; then
    slh_refuse "SLH-DIAGRAM-SHAPE" "the declared diagram_command does not run here (exit %t), so the generated view cannot be compared to what is committed and this close proves nothing about it. Last output: %t Next: run the value of diagram_command in .claude/sdd.json from the repository root, fix what fails, then try again." "$rc" "$(printf '%s\n' "$out" | tail -3)"
    return 1
  fi
  if [ -z "$(printf '%s\n' "$out" | awk "$SLH_DIAGRAM_MERMAID_AWK")" ]; then
    slh_refuse "SLH-DIAGRAM-SHAPE" "the declared diagram_command (%n) ran and printed no Mermaid block, so there is nothing to compare against docs/diagrams/generated/. A command that emits no diagram is never a pass. Next: make diagram_command print the generated view on stdout inside a %t fence." "$cmd" '```mermaid'
    return 1
  fi
  if [ -z "$rev" ]; then
    slh_git_z "$proj" ls-files --cached -z -- 'docs/diagrams/generated/*' || st=$SLH_Z_RC
  else
    slh_git_z "$proj" ls-tree -r -z --name-only "$rev" -- docs/diagrams/generated/ || st=$SLH_Z_RC
  fi
  # A listing that failed refuses by name, never as a view that is not committed.
  [ "$st" -eq 0 ] || { slh_git_failed "$st" "ls-files or ls-tree under docs/diagrams/generated/" "the committed generated view"; return 1; }
  n=${#SLH_Z[@]}; gen=""; [ "$n" -eq 0 ] || gen="$(printf '%s\n' "${SLH_Z[@]}")"; [ "$n" -ne 1 ] || gen="${SLH_Z[0]}" # the one name exactly
  if [ "${n:-0}" -eq 0 ]; then
    slh_refuse "SLH-DIAGRAM-SHAPE" "this instance declares diagram_command and commits no generated view under docs/diagrams/generated/, so the lockfile has nothing to lock. Removing diagram_command also clears it. Next: commit the command's output as one file under docs/diagrams/generated/."
    return 1
  fi
  if [ "${n:-0}" -gt 1 ]; then
    slh_refuse "SLH-DIAGRAM-SHAPE" "this instance declares diagram_command and commits %t files under docs/diagrams/generated/ (%N), and the contract is one command and one generated view. Refusing rather than guessing which file the command's output belongs to. Dropping the declaration also clears it. Next: keep the one file the command writes there and remove the others." "$n" "$gen"
    return 1
  fi
  committed="$(slh_git_blob "$proj" "$rev" "$gen" "the committed generated view $gen")" || { SLH_REFUSED=1; return 1; }
  if [ "$(printf '%s\n' "$committed" | awk "$SLH_DIAGRAM_MERMAID_AWK")" != "$(printf '%s\n' "$out" | awk "$SLH_DIAGRAM_MERMAID_AWK")" ]; then
    slh_refuse "SLH-DIAGRAM-DRIFT" "%n does not match what diagram_command (%n) prints, so the committed generated view is stale. The difference: %t. \
Next: re-run diagram_command and commit its output to %n." "$gen" "$cmd" "$(diff <(printf '%s\n' "$committed" | awk "$SLH_DIAGRAM_MERMAID_AWK") <(printf '%s\n' "$out" | awk "$SLH_DIAGRAM_MERMAID_AWK") 2>/dev/null | awk 'NR <= 20' | tr '\n' '~' | sed 's/~/ | /g')" "$gen"
    return 1
  fi
  return 0
}

slh_rule_in_force() { # slh_rule_in_force <proj> <major.minor> -> 0 when the .claude/sdd.json in the INDEX stamps that version or later
  # The tree of the close is the index this hook judges, as rule_in_force in the audit reads the
  # tree of the commit itself: one rule dated one way at both layers, so an upgraded
  # instance is never refused for a close made before the rule existed. The two readers stay
  # two because they read different trees and refuse differently.
  local v
  v="$(slh_index_show "$1" .claude/sdd.json)" || return 2
  v="$(slh_stamp_version "$v")" # a stamp that does not read is the pre-rule exemption this function exists to state; a stamp git could not read refused above
  slh_version_at_least "$v" "$2"
}

# THE STAMP WENT DOWN, REPORTED AT MERGE. The trunk audit refuses a trunk commit
# whose plugin.version is lower than that of any parent (SLH-VERSION-DOWN), because every dated rule
# reads the stamp of the commit itself and a lowered one switches them off. This is the early word at
# merge, by SLH_VERSION_DOWN_AWK from the audit itself. A report, never a refusal:
# the audit at push is the guarantee. A stamp that fails SLH_VERSION_RE is unreadable, and
# under a readable parent it went down.
# fail-open-ok: every exit below is the answer of the awk program (0 went down, 1 did not), never the hook verdict.
SLH_VERSION_DOWN_AWK='function n(s, x) { if (s !~ /'"$SLH_VERSION_RE"'/) return 0; split(s, x, /[.]/); x[3] += 0; return 1 } BEGIN { own = ENVIRON["SLH_VER_OWN"]; parent = ENVIRON["SLH_VER_PARENT"]; if (!n(parent, p)) exit 1; if (!n(own, o)) exit 0; for (i = 1; i <= 3; i++) { if (o[i] + 0 < p[i] + 0) exit 0; if (o[i] + 0 > p[i] + 0) exit 1 } exit 1 }'
# THE STAMP AS ONE WORD: plugin.version out of the text of an sdd.json, empty when
# absent, not a string, or carrying a byte of SLH_CTRL_CHARS, because a newline made awk -v
# exit 2 and every caller read that as an answer; macOS awk and gawk now read it alike.
# The two callers every site uses: the operands in the environment of awk alone, never -v.
slh_version_at_least() { # slh_version_at_least <stamp> <major.minor> -> the awk answer: 0 in force, 1 not, above 1 failed
  SLH_VER_V="$1" SLH_VER_WANT="$2" awk "$SLH_VERSION_AT_LEAST_AWK"
}
slh_version_down() { # slh_version_down <own> <parent> -> the awk answer: 0 went down, 1 did not, above 1 failed
  SLH_VER_OWN="$1" SLH_VER_PARENT="$2" awk "$SLH_VERSION_DOWN_AWK"
}
slh_stamp_version() { # slh_stamp_version <sdd.json text> -> the stamp on stdout, or nothing
  local v
  v="$(slh_text "$1" | jq -r '(.plugin.version // "") | strings | . + "|"' 2>/dev/null || true)" # fail-open-ok: a stamp jq cannot read prints nothing, which every caller reads as unreadable; the "|" keeps a trailing newline from being cut
  v="${v%|}"
  case "$v" in *["$SLH_CTRL_CHARS"]*) v="" ;; esac
  printf '%s' "$v"
}
slh_version_down_report() { # slh_version_down_report <proj>; 2 after refusing a read that failed
  # EVERY PARENT: HEAD and each merged head, as the audit compares every parent
  # (slh_merged_head says how both hooks read them). The first one the stamp is lower than is reported.
  local t own parent rc gd h heads __how
  t="$(slh_git_blob "$1" "" .claude/sdd.json "the stamp this merge writes")" || return 2
  own="$(slh_stamp_version "$t")" # an absent or unreadable stamp under a readable parent reads as down, which reports
  gd="$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null)" || gd=""
  if [ -n "$gd" ] && [ -f "$gd/MERGE_HEAD" ]; then
    heads="$(awk 'NF' "$gd/MERGE_HEAD" 2>/dev/null || true)" # fail-open-ok: an unreadable MERGE_HEAD compares HEAD alone, which the audit at push covers
  else
    heads="$(compgen -v GITHEAD_ | grep -E '^GITHEAD_[0-9a-f]{40}$' | sed 's/^GITHEAD_//' || true)" # fail-open-ok: the variable-name listing on the GITHEAD_ prefix lists only those names; none is HEAD alone
  fi
  for h in HEAD $heads; do
    t="$(slh_git_blob "$1" "$h" .claude/sdd.json "the stamp of a parent of this merge ($h)")" || return 2
    parent="$(slh_stamp_version "$t")" # a parent stamp that does not read is not compared, as the audit reads it
    rc=0; slh_version_down "$own" "$parent" || rc=$?
    # An awk exit other than 0 (went down) and 1 (did not) is never an answer.
    if [ "$rc" -gt 1 ]; then
      slh_report "SLH-VERSION-COMPARE-FAILED" "the comparison of this merge's plugin.version with its parent's exited %t, so whether the stamp went down was not read. A comparison that could not answer is not a stamp that did not go down; the trunk audit refuses it at push. Run awk --version in this clone to see the failure." "$rc"
      return 0
    elif [ "$rc" -eq 0 ]; then
      # A stamp out of the one grammar, or none, is named as what it is, never as "lower than" a version it
      # does not state, as the audit words it.
      if [ -z "$own" ]; then
        slh_report "SLH-VERSION-DOWN" "this merge writes no readable plugin.version in .claude/sdd.json while one of its parents records %n, so the rules dated by that stamp would not be asked of it, and the trunk audit refuses it at push. Restore plugin.version to %n or later before you commit the merge." "$parent" "$parent"
      else
        __how="lower than"; SLH_VER_V="$own" awk 'BEGIN { exit !(ENVIRON["SLH_VER_V"] ~ /'"$SLH_VERSION_RE"'/) }' || __how="which is not two or three plain numbers, under"
        slh_report "SLH-VERSION-DOWN" "this merge writes plugin.version %n in .claude/sdd.json, %t %n in one of its parents, so the rules dated by that stamp would not be asked of it, and the trunk audit refuses it at push. Only the upgrade moves the stamp, upward: restore it to %n or later before you commit the merge." "$own" "$__how" "$parent" "$parent"
      fi
      return 0
    fi
  done
  return 0
}

# THE CLAIM ARMS: what each pushed branch is asked is rows C1 to C5 of
# scripts/trunk-table.md; this comment keeps only what the table does not say. A claim that
# lives only on a branch is invisible to every other clone, which is why a flip not on the
# trunk refuses (slh_claim_flip), and a number another slug holds refuses (slh_claim_number).
# Both read the remote as the push finds it: its heads from one git ls-remote per push, its
# trunk from the objects of this clone, and no fetch is made. The dating at 2.15 is the one slh_rule_in_force makes,
# so an in-flight branch flipped under the older rule is not asked until it takes the upgrade.
SLH_CLAIM_HEADS=""        # the heads of the remote, "<sha> <ref>" lines, read once per push
SLH_CLAIM_HEADS_READ=0
SLH_CLAIM_TRUNK_REV=""    # the trunk the push answers to, set by slh_claim_trunk
SLH_CLAIM_ST_AT=""; SLH_CLAIM_ST="" # the date pre-push read for one pushed tip (table C), which the arms read again

slh_claim_stamp() { # slh_claim_stamp <proj> <rev> [<trunk-commit>] -> new | forge | old, " lowered" after the first two when the fork point dated them; 2 after refusing a read that failed
  # "new": the claim arms are in force; "forge": in force, under forge custody, where the flip
  # reaches the trunk through a pull request whose branch is pushed first; "old": not in force.
  [ "$SLH_CLAIM_ST_AT" != "$2" ] || { printf '%s' "$SLH_CLAIM_ST"; return 0; }
  local t v c b bs lw="" st=0
  t="$(slh_git_blob "$1" "$2" .claude/sdd.json "the configuration the pushed commit $2 carries")" || return 2
  v="$(slh_stamp_version "$t")" # a stamp that is absent or does not read is the pre-rule exemption, as slh_rule_in_force states it; a stamp git could not read refused above
  if ! slh_version_at_least "$v" 2.15; then
    # A BRANCH THAT WROTE ITS OWN STAMP DOWN: the commit where it forks from the trunk
    # dates it too, so a branch cut before the upgrade keeps the exemption and one that lowered its stamp
    # does not. Any merge-base that stamps 2.15 or later counts; none held is the date of the tip itself.
    [ -n "${3:-}" ] || { printf 'old'; return 0; }
    # Read with the status git returns: exit 1 is no fork point, an answer; any other status is a
    # read that failed, which read as none gave the dated exemption.
    bs="$(git -C "$1" merge-base --all "$2" "$3" 2>/dev/null)" || st=$?
    [ "$st" -le 1 ] || { slh_git_failed "$st" "merge-base --all $2 $3" "where the pushed commit forks from the trunk"; return 2; }
    for b in $bs; do
      t="$(slh_git_blob "$1" "$b" .claude/sdd.json "the configuration where $2 forks from the trunk ($b)")" || return 2
      ! slh_version_at_least "$(slh_stamp_version "$t")" 2.15 || { lw=" lowered"; break; }
    done
    [ -n "$lw" ] || { printf 'old'; return 0; }
  fi
  c="$(slh_text "$t" | jq -r 'if ((.attestation.required // false) == true) then ((.attestation.custody // "") | strings) else "" end' 2>/dev/null || true)" # fail-open-ok: an unreadable custody is read as no custody, which ASKS the flip arm rather than exempting it
  if [ "$c" = "forge" ]; then printf 'forge%s' "$lw"; else printf 'new%s' "$lw"; fi
}

slh_claim_heads() { # slh_claim_heads <proj> <remote> -> 0 once SLH_CLAIM_HEADS holds the heads, 1 after refusing
  [ "$SLH_CLAIM_HEADS_READ" -eq 0 ] || return 0
  local st=0
  SLH_CLAIM_HEADS="$(git -C "$1" ls-remote --heads "$2" 2>/dev/null)" || st=$?
  if [ "$st" -ne 0 ]; then
    slh_refuse "SLH-CLAIM-UNREADABLE" "git ls-remote --heads %n exited %t, so which spec branches and which trunk the remote carries could not be read, and the claims this push makes were not checked. A check that cannot run has not passed. Next: run git ls-remote --heads %n to see the error, fix the connection, then push again." "$2" "$st" "$2"
    return 1
  fi
  SLH_CLAIM_HEADS_READ=1
}

slh_claim_trunk_missing() { # slh_claim_trunk_missing <remote> <trunk> -> refuses SLH-CLAIM-UNREADABLE by name
  # A remote with branches but no ref with the name of the trunk, the trunk not in the push: the arms
  # read the declared trunk (or the ref of its upstream), never the HEAD of the remote, so a missing ref
  # is a trunk that could not be read, not one that carries nothing. An empty
  # remote has no trunk yet and is not this refusal.
  local d="${SLH_CLAIM_DECLARED:-$2}"
  slh_refuse "SLH-CLAIM-UNREADABLE" "the remote %n carries branches but no %n, the trunk the claim checks read (the declared trunk, or the ref git config %n names when the trunk tracks this remote under another name), and this push does not carry it, so whether the trunk carries the claims this push makes could not be read. \
A check that cannot run has not passed. If the remote's trunk has another name, set %n to this remote and %n to refs/heads/<that name>. Next: push the trunk in the same push as this branch (/setlist:checkpoint does both)." "$1" "refs/heads/$2" "branch.$d.merge" "branch.$d.remote" "branch.$d.merge"
}

slh_claim_trunk() { # slh_claim_trunk <proj> <remote> <trunk> <pushed-trunk-oid-or-""> -> 0 once SLH_CLAIM_TRUNK_REV names the trunk (empty for a remote with no trunk), 1 after refusing
  # The trunk the push answers to: the pushed trunk tip when the trunk is in this push (the
  # checkpoint atomic flip push), else the remote trunk as ls-remote names it, read from the objects of this
  # clone. A hand invocation with no remote reads the local trunk.
  local sha
  SLH_CLAIM_TRUNK_REV=""
  if [ -n "$4" ]; then SLH_CLAIM_TRUNK_REV="$4"; return 0; fi
  if [ -z "$2" ]; then
    SLH_CLAIM_TRUNK_REV="$(git -C "$1" rev-parse --verify -q "refs/heads/$3^{commit}" 2>/dev/null || true)" # fail-open-ok: no local trunk leaves the revision empty, which the callers read as a trunk that carries no claim
    return 0
  fi
  slh_claim_heads "$1" "$2" || return 1
  sha="$(SLH_REF="refs/heads/$3" awk '$2 == ENVIRON["SLH_REF"] { print $1; exit }' <<< "$SLH_CLAIM_HEADS")"
  if [ -z "$sha" ]; then
    [ -z "$SLH_CLAIM_HEADS" ] || { slh_claim_trunk_missing "$2" "$3"; return 1; }
    return 0
  fi
  if ! git -C "$1" cat-file -e "$sha^{commit}" 2>/dev/null; then
    slh_refuse "SLH-CLAIM-UNREADABLE" "the remote's trunk %n is at %t, which this clone does not have, so whether it carries the claims this push makes could not be read. A check that cannot run has not passed. Next: run git fetch %n, then push again." "$3" "$sha" "$2"
    return 1
  fi
  SLH_CLAIM_TRUNK_REV="$sha"
}

slh_claim_flip() { # slh_claim_flip <proj> <remote> <trunk> <branch> <tip> <pushed-trunk-oid-or-""> -> 1 after refusing by name
  local proj="$1" remote="$2" trunk="$3" name="$4" tip="$5" num st rec rp state
  [[ "$name" =~ ^spec/([0-9]+[a-z]*)- ]] || return 0 # fail-open-ok: a branch outside spec/NNNN-<slug> names no spec the record can answer for
  num="${BASH_REMATCH[1]}"
  st="$(slh_claim_stamp "$proj" "$tip")" || { SLH_REFUSED=1; return 1; }
  [ "$st" = "new" ] || return 0 # fail-open-ok: dated (older stamp) or forge custody, where FC-FLIP-NOT-ON-TRUNK of the forge check and the required review are the exclusion
  slh_claim_trunk "$proj" "$remote" "$trunk" "$6" || return 1
  if [ -z "$SLH_CLAIM_TRUNK_REV" ]; then
    slh_refuse "SLH-CLAIM-NOT-ON-TRUNK" "%n is pushed while the remote carries no trunk %n yet, so no trunk carries spec %t at ACTIVE. Next: run /setlist:checkpoint, which makes the ACTIVE flip on the trunk and pushes the trunk and this branch together." "$name" "$trunk" "$num"
    return 1
  fi
  slh_record_present "$proj" "$SLH_CLAIM_TRUNK_REV"; rp=$?
  [ "$rp" -ne 2 ] || return 1
  [ "$rp" -eq 0 ] || return 0 # fail-open-ok: a trunk without .claude/status.json is a legacy instance, read through the page path, and this arm belongs to the record
  rec="$(slh_record_show "$proj" "$SLH_CLAIM_TRUNK_REV")" || { SLH_REFUSED=1; return 1; }
  if [ "$(slh_record_verdict "$rec")" != "ok" ]; then
    slh_refuse "SLH-RECORD-MALFORMED" "the trunk's .claude/status.json at %t is present and is not a well-formed status record, so whether it carries spec %t at ACTIVE cannot be read for the push of %n. Part 3 of the edition shows the grammar. Next: run jq . .claude/status.json on the trunk to see the syntax error, and fix it there." "$SLH_CLAIM_TRUNK_REV" "$num" "$name"
    return 1
  fi
  if ! state="$(printf '%s' "$rec" | jq -r --arg num "$num" "$SLH_RECORD_STATUS_JQ" 2>/dev/null)"; then
    slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading spec %t from the trunk's .claude/status.json, so the push of %n could not be checked. A reader that could not run has not read. Next: run jq . .claude/status.json on the trunk to see the jq error, then push again." "$num" "$name"
    return 1
  fi
  case "$state" in
    active|revised|built|parked|closed) return 0 ;; # the opening flip is on the trunk; every later state passes
  esac
  slh_refuse "SLH-CLAIM-NOT-ON-TRUNK" "%n is pushed while the trunk %n (at %t) carries spec %t as %n in .claude/status.json, not at ACTIVE. A spec branch whose claim is not on the trunk is invisible to every other clone, so two people can build the same spec. \
Next: run /setlist:checkpoint, which lands the ACTIVE flip on the trunk and pushes the trunk and this branch together." "$name" "$trunk" "${SLH_CLAIM_TRUNK_REV:0:12}" "$num" "${state:-nothing}"
  return 1
}

# The number arm: the spec files a pushed tip carries that the trunk of the remote does not carry at
# the same path (see T by T below), each compared, number to number as scripts/board.sh
# normalises them, with every other source of a claim, so one push cannot land two
# slugs of one number by any pair of sources. The sources: T the spec files of the remote trunk, B the remote spec/ branch
# names (the pushed ref and the refs this push deletes left out), P the pushed trunk spec
# files, Q the other spec/ refs of the push, M the spec files of this tip that neither trunk carries, N
# the name of the pushed ref itself when it is a spec/NNNN-<slug> claim. Every pair, and whether this
# arm compares it:
#   M by T, M by B, M by P, M by Q  compared: a new file against every number already claimed.
#   M by M                          compared: two new files of one number in one tip.
#   P by T, P by B, P by Q          compared, as M: the pushed trunk is a ref of this push, and the
#                                   arm run for that ref reads the new files of P as its own M.
#   T by T, P by P                  not compared: a legacy trunk already holding two files of one
#                                   number is not refused at every push.
#   B by B, Q by Q, B by Q          not compared: branch names carry no spec file, and this arm
#                                   reads the spec file (the number in a branch name is for the flip arm).
#   T by B                          not compared: the remote as it stands, which no push moves.
#   N by T, N by P                  compared: a
#                                   claim branch whose slug no trunk spec file of its number
#                                   carries is a number taken, even with no spec file of its own.
#   N by B, N by Q, N by M          not compared: two branch names are for the flip arm, and M is
#                                   already compared with every source above.
SLH_CLAIM_NUMBER_AWK='function norm(n,   d, s) { d = n; sub(/[a-z]+$/, "", d); s = substr(n, length(d) + 1); sub(/^0+/, "", d); if (d == "") d = "0"; return d s }
$1 == "T" || $1 == "B" { if (match($2, /^[0-9]+[a-z]*-/)) { n = substr($2, 1, RLENGTH - 1); g = substr($2, RLENGTH + 1); k = norm(n); th[k] = th[k] "\n" g "\t" $3 } next }
$1 == "M" { if (match($2, /^[0-9]+[a-z]*-/)) { m[++c] = $2; mn[c] = norm(substr($2, 1, RLENGTH - 1)); mg[c] = substr($2, RLENGTH + 1) } next }
$1 == "N" { if (match($2, /^[0-9]+[a-z]*-/)) { nb = $2; nn = norm(substr($2, 1, RLENGTH - 1)); ng = substr($2, RLENGTH + 1) } next }
END { if (nb != "") { q = split(th[nn], a, "\n"); has = 0; hit = 0; fw = ""; for (j = 2; j <= q; j++) { split(a[j], b, "\t"); if (b[2] !~ /^[TP]:/) continue; has = 1; if (b[1] == ng) hit = 1; else if (fw == "") fw = b[2] } if (has && !hit) print "spec/" nb "\t" fw }
  for (i = 1; i <= c; i++) { q = split(th[mn[i]], a, "\n"); for (j = 2; j <= q; j++) { split(a[j], b, "\t"); if (b[1] != mg[i]) print "specs/" m[i] ".md\t" b[2] }
  for (j = i + 1; j <= c; j++) if (mn[j] == mn[i] && mg[j] != mg[i]) print "specs/" m[i] ".md\tM:specs/" m[j] ".md" } }'

slh_claim_specs() { # slh_claim_specs <proj> <rev> -> the paths under specs/ at <rev>, one per line; the git status on failure
  # Read NUL-separated through the reader family, because a plain ls-tree
  # quotes a name holding a quote, a backslash, a tab or a control byte, and a quoted name never
  # matched the spec filter, so it was no claim. A tab and a newline inside a name become \035
  # and \036 for the tab-and-line composition below, on both sides alike, so each is still
  # compared as the name it is.
  local __cs; slh_git_z "$1" ls-tree -z --name-only "$2" specs/ || return "$SLH_Z_RC"
  for __cs in ${SLH_Z[@]+"${SLH_Z[@]}"}; do __cs="${__cs//$'\t'/$'\035'}"; printf '%s\n' "${__cs//$'\n'/$'\036'}"; done
}

slh_claim_number() { # slh_claim_number <proj> <remote> <trunk> <ref-name> <tip> <deleted-refs> [<pushed-spec-refs> <pushed-trunk-oid>] -> 1 after refusing by name
  local proj="$1" remote="$2" trunk="$3" name="$4" tip="$5" deleted="$6" pushed="${7:- }" ptrunk="${8:-}" st rtrunk rfiles pfiles="" mine hits gst=0
  [ -n "$remote" ] || return 0 # fail-open-ok: a hand invocation names no remote, so there is no remote claim to compare with
  st="$(slh_claim_stamp "$proj" "$tip")" || { SLH_REFUSED=1; return 1; }
  [ "$st" != "old" ] || return 0 # fail-open-ok: dated, as the flip arm is
  slh_claim_heads "$proj" "$remote" || return 1
  rtrunk="$(SLH_REF="refs/heads/$trunk" awk '$2 == ENVIRON["SLH_REF"] { print $1; exit }' <<< "$SLH_CLAIM_HEADS")"
  rfiles=""
  if [ -z "$rtrunk" ] && [ -z "$ptrunk" ] && [ -n "$SLH_CLAIM_HEADS" ]; then
    slh_claim_trunk_missing "$remote" "$trunk"
    return 1
  fi
  if [ -n "$rtrunk" ]; then
    if ! git -C "$proj" cat-file -e "$rtrunk^{commit}" 2>/dev/null; then
      slh_refuse "SLH-CLAIM-UNREADABLE" "the remote's trunk %n is at %t, which this clone does not have, so whether a spec this push carries takes a number the trunk already holds could not be read. A check that cannot run has not passed. Next: run git fetch %n, then push again." "$trunk" "$rtrunk" "$remote"
      return 1
    fi
    rfiles="$(slh_claim_specs "$proj" "$rtrunk")" || gst=$?
    [ "$gst" -eq 0 ] || { slh_git_failed "$gst" "ls-tree -z --name-only $rtrunk specs/" "the spec files on the remote's trunk"; return 1; }
  fi
  if [ -n "$ptrunk" ] && [ "$name" != "$trunk" ]; then
    pfiles="$(slh_claim_specs "$proj" "$ptrunk")" || gst=$?
    [ "$gst" -eq 0 ] || { slh_git_failed "$gst" "ls-tree -z --name-only $ptrunk specs/" "the spec files on the trunk this push carries"; return 1; }
  fi
  mine="$(slh_claim_specs "$proj" "$tip")" || gst=$?
  [ "$gst" -eq 0 ] || { slh_git_failed "$gst" "ls-tree -z --name-only $tip specs/" "the spec files $(slh_bound name "$name") carries"; return 1; }
  hits="$( {
      printf '%s\n' "$rfiles" | awk '/^specs\/[0-9]+[a-z]*-.+\.md$/ { f = $0; sub(/^specs\//, "", f); sub(/\.md$/, "", f); print "T\t" f "\tT:" $0 }'
      printf '%s\n' "$pfiles" | awk '/^specs\/[0-9]+[a-z]*-.+\.md$/ { f = $0; sub(/^specs\//, "", f); sub(/\.md$/, "", f); print "T\t" f "\tP:" $0 }'
      printf '%s\n' "$SLH_CLAIM_HEADS" | SLH_OWN="refs/heads/$name" SLH_DEL="$deleted$pushed" awk '$2 ~ /^refs\/heads\/spec\// && $2 != ENVIRON["SLH_OWN"] && index(ENVIRON["SLH_DEL"], " " $2 " ") == 0 { b = $2; sub(/^refs\/heads\//, "", b); f = b; sub(/^spec\//, "", f); print "B\t" f "\tB:" b }'
      printf '%s\n' "$name" | awk '/^spec\/[0-9]+[a-z]*-./ { f = $0; sub(/^spec\//, "", f); print "N\t" f }'
      printf '%s\n' $pushed | SLH_OWN="refs/heads/$name" awk '$1 ~ /^refs\/heads\/spec\// && $1 != ENVIRON["SLH_OWN"] { b = $1; sub(/^refs\/heads\//, "", b); f = b; sub(/^spec\//, "", f); print "B\t" f "\tQ:" b }'
      printf '%s\n' "$mine" | SLH_HAVE="$(printf '%s\n' "$rfiles" "$pfiles" | tr '\n' '\034')" awk '/^specs\/[0-9]+[a-z]*-.+\.md$/ && index("\034" ENVIRON["SLH_HAVE"], "\034" $0 "\034") == 0 { f = $0; sub(/^specs\//, "", f); sub(/\.md$/, "", f); print "M\t" f }'
    } | awk -F'\t' "$SLH_CLAIM_NUMBER_AWK" )" # fail-open-ok: the reads above carried their statuses; this composes their text
  [ -n "$hits" ] || return 0
  # Each path is a value the repository chose, so it goes through slh_bound name:
  # a spec slug written as prose is quoted and cut, never read as this file speaking.
  local list="" n=0 f w d
  while IFS="$(printf '\t')" read -r f w; do
    [ -n "$f" ] || continue
    n=$((n + 1)); [ "$n" -le 5 ] || continue
    case "$w" in
      T:*) d="the remote holds it as $(slh_bound name "${w#T:}") on the trunk" ;;
      P:*) d="this push carries it as $(slh_bound name "${w#P:}") on the trunk" ;;
      Q:*) d="this push carries it as the branch $(slh_bound name "${w#Q:}")" ;;
      M:*) d="this push carries it as $(slh_bound name "${w#M:}")" ;;
      *) d="the remote holds it as the branch $(slh_bound name "${w#B:}")" ;;
    esac
    list="${list:+$list; }$(slh_bound name "$f") ($d)"
  done <<SLHNUMEOF
$hits
SLHNUMEOF
  # A list cut at five says how many it left out, as slh_bound names does.
  [ "$n" -le 5 ] || list="$list; and $((n - 5)) more"
  slh_refuse "SLH-CLAIM-NUMBER-TAKEN" "%n carries a spec whose number the remote or this push already holds under another slug: %t. Two specs cannot hold one number. The first trunk landing keeps the number; delete the old spec branch from the remote if it was pushed. Next: renumber this spec through /setlist:checkpoint, which takes the next free number, then push again." "$name" "$list"
  return 1
}

slh_close_review_check() { # slh_close_review_check <proj> <num> <spec-text> <carries-code 0|1> -> 1 after refusing by name
  # THE CLOSE REVIEW: the LAST round of the close-review block, read by the one reader
  # the audit shares. The skip is decided by the role paths, never by the reviewer: a
  # SKIP-DOCS-ONLY block is accepted only on a change that brings no role-path file.
  local out vword
  local __rif=0
  slh_rule_in_force "$1" 2.11 || __rif=$?
  # The read of the stamp refused in a command-substitution child; recorded here.
  [ "$__rif" -ne 2 ] || { SLH_REFUSED=1; return 1; }
  [ "$__rif" -eq 0 ] || return 0
  out="$(printf '%s\n' "$3" | awk "$SLH_TEMPLATE_FENCE_AWK" | awk "$SLH_CLOSE_REVIEW_AWK")"
  vword="${out%% *}"
  case "$vword" in
    pass|accepted) return 0 ;;
    skip)
      [ "$4" = "1" ] || return 0
      slh_refuse "SLH-CLOSE-REVIEW-SKIP-REFUSED" "spec %t's close review reads SKIP-DOCS-ONLY, but this change brings a file under a declared role path. The skip is decided by the role paths, never by the reviewer or the session: it covers a close that touches no role path. Next: run /setlist:checkpoint close spec %t, which runs the close review on this diff." "$2" "$2"
      return 1 ;;
    fail)
      slh_refuse "SLH-CLOSE-REVIEW-FAIL" "spec %t's close review ends in a round reading FAIL. Two rounds at most; after round 2 the decision is yours, written as the block's last line: verdict: ACCEPTED-BY-HUMAN followed by the ids of the round-2 findings you accept. Next: fix what the findings name, then run /setlist:checkpoint close spec %t to review the new diff." "$2" "$2"
      return 1 ;;
    *)
      slh_refuse "SLH-NO-CLOSE-REVIEW" "spec %t carries no usable close-review block (the reader said: %t). \
Since plugin 2.11.0 a close carries, in its Closing report beside the qa-pass-1 block, the block /setlist:checkpoint writes from the close-reviewer agent: a round header (round 1 or round 2: PASS or FAIL), one <criterion>: PASS|PARTIAL|FAIL line per criterion, and each finding as <id> | <criterion or -> | BLOCKER|MAJOR|MINOR | <path>:<line> | <what> | <fix>; a close that touches no role path \
carries round 1: SKIP-DOCS-ONLY alone. A line that is none of these is refused, not skipped. Next: run /setlist:checkpoint close spec %t, which runs the review and writes the block." "$2" "${out:-nothing}" "$2"
      return 1 ;;
  esac
}

slh_verify_close() { # slh_verify_close <proj> <trunk> <what>
  local proj="$1" trunk="$2" what="$3"
  local staged spec_files role_paths closing_specs f num status_new status_old text

  staged="$(slh_staged_files "$proj")" || { SLH_REFUSED=1; return 1; }
  # Nothing staged is nothing to judge. Note the direction: an EMPTY staged list
  # is the only thing that short-circuits, and it short-circuits to "fine"
  # because an empty commit carries no work to the trunk.
  [ -n "$staged" ] || return 0

  # fail-open-ok: no staged spec files leaves the closing set empty, so feature
  # code arriving with it triggers SLH-CLOSES-NO-SPEC. Empty accuses, not excuses.
  spec_files="$(printf '%s\n' "$staged" | grep -E '^specs/[0-9]+[a-z]*-[^/]*\.md$' || true)"
  # THE STATUS IS CARRIED ACROSS THE SUBSHELL: a refusal recorded in `$(...)` dies there and the merge landed.
  if ! role_paths="$(slh_role_paths "$proj")"; then
    SLH_REFUSED=1
    return 1
  fi

  # THE RECORD, OR THE PAGE. A structured instance is one
  # whose index carries .claude/status.json: its close and chore facts are read
  # from the record and the page readers below DO NOT RUN. A legacy instance
  # takes the page path, byte-identical to what shipped before the record
  # existed. A record present at either end and malformed is a refusal here and
  # now, because every set computed below would be a guess.
  #
  # THE ADOPTION COMMIT CLOSES NOTHING, by construction: entries arriving closed are transcription:
  local structured=0 record_new="" record_old="" newly_closed="" __rp=0
  slh_record_present "$proj" "" || __rp=$?
  [ "$__rp" -ne 2 ] || return 1
  if [ "$__rp" -eq 0 ]; then
    structured=1
    record_new="$(slh_record_show "$proj" "")" || { SLH_REFUSED=1; return 1; }
    if [ "$(slh_record_verdict "$record_new")" != "ok" ]; then
      slh_refuse "SLH-RECORD-MALFORMED" ".claude/status.json in this commit is not a well-formed status record, so no close or chore fact can be read from it and this merge cannot be verified. Nothing falls back to the STATUS.md page: a fallback would let one syntax error buy back the frozen page readers' residual class. \
Part 3 of the edition shows the grammar, and only /setlist:checkpoint writes this file. Next: run jq . .claude/status.json to see the syntax error, and fix it."
      return 1
    fi
    __rp=0; slh_record_present "$proj" HEAD || __rp=$?
    [ "$__rp" -ne 2 ] || return 1
    if [ "$__rp" -eq 0 ]; then
      record_old="$(slh_head_show "$proj" .claude/status.json)" || { SLH_REFUSED=1; return 1; }
      if [ "$(slh_record_verdict "$record_old")" != "ok" ]; then
        slh_refuse "SLH-RECORD-MALFORMED" ".claude/status.json at HEAD is not a well-formed status record, so which specs this change NEWLY closes cannot be computed. Next: run git show HEAD:.claude/status.json | jq . to see the error, and fix the record before closing over it."
        return 1
      fi
    fi
    local __rec_new_closed __rec_old_closed __rn
    if ! __rec_new_closed="$(slh_record_closed "$record_new")"; then
      slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading .claude/status.json, so the closing set cannot be established. A reader that could not run has not read. Next: run jq . .claude/status.json to see the jq error, then try again."
      return 1
    fi
    __rec_old_closed=""
    if [ -n "$record_old" ]; then
      if ! __rec_old_closed="$(slh_record_closed "$record_old")"; then
        slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading HEAD's .claude/status.json, so which specs were already closed cannot be established. A reader that could not run has not read. Next: run git show HEAD:.claude/status.json | jq . to see the jq error, then try again."
        return 1
      fi
      for __rn in $__rec_new_closed; do
        grep -qxF -- "$__rn" <<< "$__rec_old_closed" && continue
        newly_closed="$newly_closed $__rn"
      done
    fi
  else
    # LIVE TEXT AT THE SOURCE: STATUS.md is judged as rendered, stripped ONCE here so no later reader is blind by default.
    # Each page read for its status first, then through the live-text rule on the same line.
    status_new="$(slh_index_show "$proj" specs/STATUS.md)" || { SLH_REFUSED=1; return 1; }; slh_live_text "$status_new" || return 1; status_new="$SLH_LIVE"
    status_old="$(slh_head_show "$proj" specs/STATUS.md)" || { SLH_REFUSED=1; return 1; }; slh_live_text "$status_old" || return 1; status_old="$SLH_LIVE"
    newly_closed="$(slh_rows_newly_closed "$status_new" "$status_old")"
  fi

  # Which specs does this change CLOSE? One whose entry (or row) reads closed now and did not before; one already closed closes nothing.
  closing_specs=""
  for num in $newly_closed; do
    # SORT ORDER IS NOT A CHOICE OF SPEC: a companion document sorting first once decided the close.
    f="$(printf '%s\n' "$spec_files" | grep -E "^specs/${num}-[^/]*\.md$" || true)" # fail-open-ok: no match leaves f empty and the index fallback below runs
    if [ -n "$f" ] && [ "$(printf '%s\n' "$f" | grep -c .)" -ne 1 ]; then
      slh_refuse "SLH-SPEC-DUPLICATE" "%t files match specs/%t-*.md in this change, so which one carries spec %t's Closing report is a guess: %N. Spec numbers must be unique. Giving the companion its own number also clears it. Next: rename the companion so it no longer matches specs/%t-*.md." "$(printf '%s\n' "$f" | grep -c .)" "${num}" "$num" "$f" "$num"
      continue
    fi
    if [ -z "$f" ]; then
      # The row flipped but the file is not in this change: read it from the
      # index so the close conditions are checked against what the tree will
      # hold, rather than skipped because the author did not touch the file.
      f="$(slh_spec_path_for "$proj" "$num")" || { SLH_REFUSED=1; return 1; }
    fi
    [ -n "$f" ] || {
      slh_refuse "SLH-CLOSES-NO-SPEC-FILE" "specs/STATUS.md marks spec %t CLOSED but no specs/%t-*.md exists to verify. If the row is wrong, correct it instead. Next: stage specs/%t-<slug>.md with its Closing report in this commit." "$num" "${num}" "$num"
      continue
    }
    closing_specs="$closing_specs $num:$f"
  done

  # Is feature code arriving? Any staged path under a declared, normalised role ("./src" matched nothing).
  local carries_code=0 rp
  if [ -n "$role_paths" ]; then
    # QUOTED, read line by line: `for rp in $role_paths` split on whitespace and
    # expanded globs against the working directory, so `packages/*` became whatever existed.
    while IFS= read -r rp; do
      rp="$(slh_role_norm "$rp")"
      [ -n "$rp" ] || continue
      # A ROLE MAY NAME A FILE: a flat-root role such as "app.js" never set carries_code.
      # A literal prefix, as the audit reads a role, so both layers agree on what it covers.
      if slh_role_in "$staged" "$rp"; then carries_code=1; break; fi
    done <<EOF
$role_paths
EOF
  fi

  # THE CHORE ROUTE: role-path maintenance lands through a chore branch, whose archive line Part 5b defines.
  local closing_chores
  if [ "$structured" = "1" ]; then
    # The chore map of the record, same before-and-after rule: a chore whose entry
    # reads done now and did not before. The adoption commit records nothing
    # here either, for the same both-directions-safe reason as the specs.
    local __rec_new_done __rec_old_done __rc
    if ! __rec_new_done="$(slh_record_done "$record_new")"; then
      slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading .claude/status.json's chore map. A reader that could not run has not read. Next: run jq . .claude/status.json to see the jq error, then try again."
      return 1
    fi
    __rec_old_done=""
    closing_chores=""
    if [ -n "$record_old" ]; then
      if ! __rec_old_done="$(slh_record_done "$record_old")"; then
        slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading HEAD's .claude/status.json chore map. A reader that could not run has not read. Next: run git show HEAD:.claude/status.json | jq . to see the jq error, then try again."
        return 1
      fi
      for __rc in $__rec_new_done; do
        grep -qxF -- "$__rc" <<< "$__rec_old_done" && continue
        closing_chores="$closing_chores $__rc"
      done
      closing_chores="${closing_chores# }"
    fi
  else
    closing_chores="$(slh_chores_completed "$status_new" "$status_old")"
  fi

# THE PAGE FALLBACK ON THE MERGED BRANCH. A branch cut BEFORE the instance adopted
# .claude/status.json records a chore on its own page, and the record in the index completes
# nothing, so this hook refused a merge the audit accepted (the audit keeps the page path on
# the merged parent). The hook now asks the same question of the same bytes: the one merged
# head without a record, its archive lines against the page of the trunk side. An octopus is
# refused on its own ground.
  if [ "$structured" = "1" ] && [ "$carries_code" = "1" ] && [ -z "$closing_specs" ] && [ -z "$closing_chores" ]; then
    local __mh
    __mh="$(slh_merged_head "$proj")"
    if [ -n "$__mh" ]; then
      __rp=0; slh_record_present "$proj" "$__mh" || __rp=$?
      [ "$__rp" -ne 2 ] || return 1
      if [ "$__rp" -eq 1 ]; then
        # The page of the merged head and that of HEAD, each read for its status: a page
        # that is not there completes nothing; a read that failed refuses by name.
        local __mhp __hp
        __mhp="$(slh_git_blob "$proj" "$__mh" specs/STATUS.md "the merged branch's STATUS.md page")" || { SLH_REFUSED=1; return 1; }; slh_live_text "$__mhp" || return 1; __mhp="$SLH_LIVE"
        __hp="$(slh_head_show "$proj" specs/STATUS.md)" || { SLH_REFUSED=1; return 1; }; slh_live_text "$__hp" || return 1; __hp="$SLH_LIVE"
        closing_chores="$(slh_chores_completed "$__mhp" "$__hp")"
      fi
    fi
  fi

  if [ "$carries_code" = "1" ] && [ -z "$closing_specs" ] && [ -z "$closing_chores" ]; then
    if [ "$structured" = "1" ]; then
      slh_refuse "SLH-CLOSES-NO-SPEC" "%t brings feature code to %t without closing any spec that was not already closed in .claude/status.json, and without a chore newly recorded done there. Work reaches the trunk through a closed spec or a completed chore, and /setlist:checkpoint is what records both. \
If this closes a spec cut before the record existed, run checkpoint first to record the spec, then close. Next: run /setlist:checkpoint, which records this close, or this work as a chore, in the same commit." "$what" "$trunk"
    else
      slh_refuse "SLH-CLOSES-NO-SPEC" "%t brings feature code to %t without closing any spec that was not already CLOSED, and without recording a completed chore. Work reaches the trunk through a closed spec or a recorded chore. If this is deliberate maintenance, add its archive line to specs/STATUS.md in this same commit, in the form: - CHORE-007: DONE %t. \
<what changed> Next: run /setlist:checkpoint, which marks the spec this work builds CLOSED in specs/STATUS.md in the same commit." "$what" "$trunk" "$(date +%F)"
    fi
  fi

  # Every spec this change closes must satisfy the close conditions, read from
  # the index rather than from a branch tip.
  local entry __owns_list="" __owns_declaring=0 __owns_blockless=0 __owns_shape_bad=0
  # THE SWITCH, READ ONCE, IN THE TREE OF THE FIRST PARENT. HEAD is the
  # first parent of the commit this index is about to become.
  local __armed=0 __sw=0
  slh_diagram_switch_on "$proj" HEAD || __sw=$?
  case "$__sw" in
    0) __armed=1 ;;
    2) slh_diagram_read_failed HEAD "whether the diagram checks are armed"; return 1 ;;
  esac
  for entry in $closing_specs; do
    num="${entry%%:*}"; f="${entry#*:}"
    text="$(slh_index_show "$proj" "$f")" || { SLH_REFUSED=1; return 1; }

    # THE CLOSE IS THE STRONGEST POINT IN THE ATTESTATION CHAIN, and nearly free: this
    # function already knows which specs the change closes, so requiring the approval to
    # cover the FINAL bytes of the spec costs one call. A spec revised mid-build goes ACTIVE ->
    # REVISED -> ACTIVE and checkpoint makes a new attestation on the way back.
    # fail-open-ok: the refusal is recorded in SLH_REFUSED and decided by the
    # caller, so a non-zero return must not skip the four checks below.
    slh_attest_require "$proj" "$f" "$what" || true

    # THE DIAGRAM FIELD, COMPARED TO THE DIFF. Placed ABOVE the structured
    # path `continue` deliberately: the record and the page disagree about where the close
    # FACTS live, not about where the diagram field lives (the Closing report in both), so one
    # call site serves both paths and they cannot drift apart.
    # fail-open-ok: the refusal is recorded in SLH_REFUSED by slh_refuse itself
    # and decided by the caller, so a non-zero return must not skip what follows.
    slh_diagram_check_field "$proj" HEAD "" "$num" "$text" "$staged" || true

    # THE CLOSE REVIEW, above the `continue` of the structured path for the diagram
    # field reason: the record carries three keys and no review, so
    # both paths read the block from the one Closing report. Dated by the index from its own
    # plugin.version inside the call. The forge check reaches this same line.
    # fail-open-ok: the refusal is recorded in SLH_REFUSED by slh_refuse itself and decided by
    # the caller, so a non-zero return must not skip what follows.
    slh_close_review_check "$proj" "$num" "$text" "$carries_code" || true

    # THE CLOSE FACTS COME FROM THE RECORD on the structured path: page checks too would be two readers per fact:
    if [ "$structured" = "1" ]; then
      local __facts __owns_out
      if ! __facts="$(slh_record_facts "$record_new" "$num")"; then
        slh_refuse "SLH-RECORD-MALFORMED" "jq failed while reading spec %t's close facts from .claude/status.json. A reader that could not run has not read. Next: run jq . .claude/status.json to see the jq error, then try again." "$num"
        continue
      fi
      if [ "$__facts" != "ok" ]; then
        slh_refuse "SLH-RECORD-NO-CLOSE" "spec %t is newly closed in .claude/status.json without its close facts: the entry must carry status closed, qa_pass_1 ok, and diagram updated or no-impact, written by /setlist:checkpoint at the close. Next: run /setlist:checkpoint close spec %t, which writes those facts." "$num" "$num"
      fi
      # The ownership declaration, gathered here and consumed after the loop at a single-parent landing (design 8.2):
      __owns_out="$(slh_index_show "$proj" "$f")" || { SLH_REFUSED=1; return 1; }
      __owns_out="$(slh_text "$__owns_out" | awk "$SLH_OWNS_AWK")" || __owns_out="!read-failed"
      # THE CAP OF THE LITE TIER: `Tier: lite` declares at most five files, refused at every close since the tier is the claim of the spec:
      if grep -q '^!lite-oversized$' <<< "$__owns_out"; then
        slh_refuse "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist:checkpoint also clears it. Next: drop the Tier: lite line through /setlist:checkpoint, so the spec is judged as a full spec." \
          "$num"
        __owns_out="$(printf '%s\n' "$__owns_out" | grep -v '^!lite-oversized$')"
      fi
      if grep -q '^!' <<< "$__owns_out"; then
        if [ "$SLH_CLOSE_SINGLE_PARENT" = "1" ]; then
          slh_refuse "SLH-OWNS-MALFORMED" "spec %t declares ownership outside the grammar (a glob, a directory, a quoted or empty path, or an Owns: line below the Closing report heading). One verbatim repo-relative file per 'Owns: ' line, at column 0, inside the hashed range. \
The range ends at the first line reading '## Closing report' outside a fenced block, the cut attestation signs: a quoted heading outside a fence ABOVE your declaration ends the range early, and the fix is one edit (fence the quote, move the declaration above it, or drop the quoted heading line). \
A declared set that cannot be enumerated is an exemption wearing a declaration. Next: rewrite spec %t's Owns: lines through /setlist:checkpoint, one repo-relative file per line." \
            "$num" "$num"
        fi
        __owns_shape_bad=1
      elif [ -z "$__owns_out" ]; then
        __owns_blockless=1
      else
        __owns_declaring=1
        __owns_list="$__owns_list
$__owns_out"
      fi
      continue
    fi

    # A FENCED EXAMPLE IS NOT A CLOSING REPORT: the template ships fenced, and quoting it once passed every check.
    # The value is defined once at the top of this file, and the trunk audit sources it, because the
    # lifecycle detector reads it too.
    text="$(printf '%s\n' "$text" | awk "$SLH_TEMPLATE_FENCE_AWK")"

    if ! grep -qE "$SLH_CLOSING_REPORT_RE" <<< "$text"; then
      slh_refuse "SLH-NO-CLOSING-REPORT" "spec %t has no Closing report section. Next: add a Closing report section to spec %t, complete it, and stage it before closing." "$num" "$num"
      continue
    fi

    if [[ "$(printf '%s\n' "$text" | awk "$SLH_QA_PASS1_AWK")" != "ok" ]]; then
      slh_refuse "SLH-NO-QA-VERDICT" "spec %t carries no usable QA Pass 1 verdict block. Part 6 requires a fenced qa-pass-1 block whose every line is <criterion>: PASS|PARTIAL|FAIL, the criterion a bare identifier with no spaces. \
The block must sit inside the Closing report section at fence depth zero: one nested inside a pasted-report fence is content, not a verdict, and a fenced example elsewhere neither satisfies nor poisons this check. A line inside that is not a verdict line is refused, not skipped, because skipping is how a sentence gets in. \
An HTML comment opened with <!-- and never closed refuses too, because the reader cannot see past it. The reader reads the document FLAT: a block indented four or more spaces, including inside a numbered list item, is indented code. Next: write the qa-pass-1 block in spec %t's Closing report at the left margin, outside any other fence." \
        "$num" "$num"
    fi

    local diag answer
    # A FIELD, NOT A SUBSTRING, so prose repeating the label cannot decide the check.
    diag="$(printf '%s\n' "$text" | awk "$SLH_LIVE_TEXT_AWK" | grep -E '^[-*+>[:space:]]*Architecture diagram:' | awk 'NR == 1')"
    if [ -z "$diag" ]; then
      slh_refuse "SLH-NO-DIAGRAM-FIELD" "spec %t is missing the mandatory field 'Architecture diagram: updated in this commit | no impact'. Next: add the field to spec %t's Closing report, answered 'updated in this commit' or 'no impact'." "$num" "$num"
    else
      answer="${diag#*Architecture diagram:}"
      # PLACEHOLDER SHAPE, NOT THE CHARACTER "<", which ordinary prose carries.
      answer="$(printf '%s' "$answer" | sed 's/<[^>]*>//g')"
      # THE ARMED FORM IS AN ANSWER TOO, and ONLY when armed: widening
      # the reader on an instance with no docs/diagrams/ would change what an unarmed
      # instance accepts, which the absence differential forbids.
      if ! grep -qE '^(updated in this commit|no impact)([^A-Za-z]|$)' <<< "$(printf '%s' "$answer" | sed 's/^[[:space:]]*//')" \
         && ! { [ "$__armed" = "1" ] && grep -qE '^updated[[:space:]]*\(' <<< "$(printf '%s' "$answer" | sed 's/^[[:space:]]*//')"; }; then
        slh_refuse "SLH-DIAGRAM-UNANSWERED" "spec %t's architecture-diagram field is unanswered. Next: answer it 'updated in this commit' or 'no impact'%t." "$num" "$([ "$__armed" = "1" ] && printf ", or name the files this commit changed as 'updated (<files>)'")"
      fi
    fi
  done

  # NODE EVIDENCE AND THE LOCKFILE, ONCE PER CHANGE rather than once per spec: both read the
  # whole diagram surface, so the loop would repeat the work and print a report twice. The
  # closing set is passed in, because whose node a stale one is decides refuse or report.
  # fail-open-ok: both record their own refusals through slh_refuse; the `|| true`
  # keeps a refusal from skipping the arm below it.
  slh_diagram_check_nodes "$proj" HEAD "" "$(printf '%s\n' $closing_specs | sed 's/:.*$//')" || true
  slh_diagram_check_lockfile "$proj" HEAD "" || true

  # THE PER-FILE OWNERSHIP QUESTION AT THE SINGLE-PARENT LANDING (design 8.2), the NPAR<2 arm of the audit early, so one record flip cannot exempt a squash:
  if [ "$structured" = "1" ] && [ "$SLH_CLOSE_SINGLE_PARENT" = "1" ] && \
     [ "$__owns_blockless" = "0" ] && [ "$__owns_shape_bad" = "0" ] && \
     { [ "$__owns_declaring" = "1" ] || [ -n "$closing_chores" ]; }; then
    local __ch __cf __sf __owns_staged
    # The arm asks what ARRIVES on the trunk, so deletions are out of scope:
    __owns_staged="$(slh_staged_files "$proj" d)" || { SLH_REFUSED=1; return 1; }
    for __ch in $closing_chores; do
      __cf="$(printf '%s' "$record_new" | jq -r --arg id "$__ch" "$SLH_RECORD_CHORE_FILES_JQ" 2>/dev/null || true)" # fail-open-ok: no files declared covers nothing, it cannot widen
      [ -n "$__cf" ] && __owns_list="$__owns_list
$__cf"
    done
    while IFS= read -r __sf; do
      [ -n "$__sf" ] || continue
      # The same role test carries_code used, one file at a time; declared
      # paths match by EXACT bytes, never by fold or glob (the PD9 class reads
      # as undeclared and refuses, the safe direction).
      # LINE BY LINE, as the other role loops of the library read the list: an
      # unquoted `for` split a role holding a space into two roles and expanded a glob.
      local __is_role=0 __rp2
      while IFS= read -r __rp2; do
        slh_role_norm_v "$__rp2"; __rp2="$SLH_ROLE_NORMED"
        [ -n "$__rp2" ] || continue
        if slh_role_in "$__sf" "$__rp2"; then __is_role=1; break; fi
      done <<SLHOWNSROLES
$role_paths
SLHOWNSROLES
      [ "$__is_role" = "1" ] || continue
      if ! grep -qxF -- "$__sf" <<< "$__owns_list"; then
        slh_refuse "SLH-OWNS-UNDECLARED" "%n is a role-path file this close does not declare. A declaring close is audited file by file against its declared set, so a whole commit can no longer be exempted by one record flip. \
The other way out is the --no-ff merge route, whose arm asks the provenance question instead. Next: declare %n on the spec's Owns: line through /setlist:checkpoint (under attestation custody the spec is re-approved first), then close again." "$__sf" "$__sf"
      fi
    done <<EOF
$__owns_staged
EOF
  fi

  # The CODEOWNERS check at THIS layer, at BOTH landings, ADVISORY: the identity of the merging clone is a claim:
  SLH_OWNS_DECLARED=""
  if [ "$structured" = "1" ] && [ "$__owns_declaring" = "1" ] && [ "$__owns_shape_bad" = "0" ]; then
    # Joined in the shell, one path a line, so no tool that dies mid-read empties the set step 9a compares.
    local __od
    while IFS= read -r __od; do
      [ -n "$__od" ] || continue
      SLH_OWNS_DECLARED="${SLH_OWNS_DECLARED:+$SLH_OWNS_DECLARED }$__od"
    done <<SLHOWNSDECL
$__owns_list
SLHOWNSDECL
    if [ -n "$SLH_CODEOWNERS_MODE" ] && [ -n "$SLH_OWNS_DECLARED" ]; then
      if slh_codeowners_load "$proj"; then
        # shellcheck disable=SC2086  # the declared set is space-separated by construction (Owns: forbids spaces)
        slh_owns_codeowners_check "$what" "$SLH_CODEOWNERS_MODE" email "$(git -C "$proj" config --get user.email 2>/dev/null || printf 'nobody')" $SLH_OWNS_DECLARED
      fi
    fi
  fi

  [ "$SLH_REFUSED" = "0" ]
}

# The gate command of the project itself, run at merge because it can be the full suite.
slh_gate_command_for() { # slh_gate_command_for <proj> <commit|close|push> -> prints the command (maybe empty); 1 after refusing
  local proj="$1" tier="$2" raw
  case "$tier" in commit|close|push) ;; *) slh_refuse "SLH-GATES-SHAPE" "an unknown gate tier \"%t\" was asked for; the tiers are commit, close and push. Next: run /setlist:upgrade to restore the hooks this plugin version ships, then try again." "$tier"; return 1 ;; esac
  # The query always prints a first word, so a failure and nothing printed are one answer: the tier was not read.
  raw="$(jq -r --arg t "$tier" '
        (.gates // null) as $g
        | if ($g == null) then
            (if $t == "commit" then "" else (.gate_command // "") end | if type == "string" then "ok " + . else "shape" end)
          elif (($g | type) != "object") then "shape"
          elif ((($g[$t] // "") | type) != "string") then "shape"
          else "ok " + ($g[$t] // "") end' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null)" || raw=""
  case "$raw" in
    # The marker is stripped from the whole string once: a per-line strip
    # changed every indented line of a multi-line command.
    "ok "*) printf '%s' "${raw#ok }" ;;
    shape)
      slh_refuse "SLH-GATES-SHAPE" ".claude/sdd.json has a \"gates\" block that is not an object of string tiers (commit, close, push), so which command runs at which event cannot be read. Refusing rather than guessing: an unreadable declaration is worse than none. \
Removing the block reads the single gate_command as before. Next: write it as {\"commit\": \"\", \"close\": \"<the full gate>\", \"push\": \"<the full suite>\"}."
      return 1 ;;
    *) slh_command_unread "the $tier gate"; return 1 ;;
  esac
  return 0
}

slh_run_gate_command() { # slh_run_gate_command <proj> [commit|close|push]
  local proj="$1" tier="${2:-close}" cmd out rc last
  # AN EMPTY gate_command IS THE STAMPED DEFAULT, SO SKIPPING IT SILENTLY WAS A FAIL-OPEN IN THE DEFAULT STATE.
  # Before scaffolding the skip is still right, so the flag decides.
  # THE REFUSAL OF THE READER MUST SURVIVE THE SUBSTITUTION: a refusal recorded in `$(...)`
  # dies there and would print and allow, so the caller records it on the status.
  cmd="$(slh_gate_command_for "$proj" "$tier")" || { SLH_REFUSED=1; return 1; }
  if [ -z "$cmd" ]; then
    # THE commit TIER IS EMPTY BY DEFAULT AND THAT IS NOT A DECLARATION
    # MISSING: no commit-time gate is the ordinary case (design section 8), so
    # the scaffolded rule below applies to the close and push tiers only.
    [ "$tier" = "commit" ] && return 0
    local scaffolded
    scaffolded="$(jq -r '.scaffolded // false' "${SLH_SDD:-$proj/.claude/sdd.json}" 2>/dev/null || printf 'true')" # fail-open-ok: an unreadable file yields "true", which refuses rather than skips, and that is the safe direction here
    if [ "$scaffolded" = "true" ]; then
      slh_refuse "SLH-NO-GATE-COMMAND" "this instance is scaffolded but records no gate_command, so no suite ran for this close. Next: record the command that runs the FULL suite as .gate_command in .claude/sdd.json, then try again."
      return 1
    fi
    return 0
  fi
  # The output is CAPTURED rather than discarded: a refusal that cannot say why sends the
  # operator to their own shell, where the command passes, and then to SETLIST_SKIP_HOOKS=1.
  # The `&& rc=0 || rc=$?` tail keeps a failing substitution from ABORTING under `set -e`,
  # which would turn this refusal into a no-op in any caller that sets it.
  out="$( ( cd "$proj" && bash -c "$cmd" ) 2>&1 )" && rc=0 || rc=$?
  [ "$rc" = "0" ] && return 0
  last="$(printf '%s\n' "$out" | tail -3)"
  # 127 is "a command in the gate was not found", which is a DIFFERENT fact from "the suite failed":
  case "$cmd" in *[!\ -~]*) cmd="gates.$tier or gate_command in .claude/sdd.json, not printable here" ;; esac
  if [ "$rc" = "127" ]; then
    slh_refuse "SLH-GATE-COMMAND-FAILED" "the project gate command could not RUN here (exit 127, a command was not found), so it proves nothing about this work. Hooks run it in a bare shell. Last output: %t Next: put any virtualenv or version-manager activation inside gate_command itself, then try again. The gate is: %t" "$last" "$cmd"
  else
    slh_refuse "SLH-GATE-COMMAND-FAILED" "the project gate command does not pass (exit %t), so this work is not ready to reach the trunk. Last output: %t Next: run the gate from the repository root, fix what fails, then try again. The gate is: %t" "$rc" "$last" "$cmd"
  fi
  return 1
}
