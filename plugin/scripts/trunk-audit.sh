#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Trunk audit: does the trunk HISTORY show every piece of feature code
# arriving through a closed spec?
#
# Usage:
#   trunk-audit.sh [<instance-dir>] [--since <ref>] [--until <ref>] [--config-from <commit>] [--remote-tip <commit>] [--record]
#
# THIS FILE IS A GATE. `templates/git-hooks/pre-push` RUNS this script on every
# push and REFUSES the push on its verdict.
#
# What is true now, stated at the strength the bytes support:
#   - Run from pre-push on every push, and its exit status decides the push.
#   - Also runnable by hand and from /setlist:validate, which is still the
#     best way to read a whole history at once.
#   - It reads real project HISTORY rather than parsing commands, which is why
#     it catches what the session gates miss by construction.
# The escape is named where it is honoured: SETLIST_SKIP_TRUNK_AUDIT=1 skips
# this audit at push time and leaves the content scan running.
#
# Why this exists, and why it is different in kind from the hooks. The three
# PreToolUse gates decide by parsing a shell command before it runs, and a
# shell command can compute its own arguments: no parser can be correct about
# what a command will do. This asks a question that needs no parsing at all,
# and is decidable:
#
#   Every commit on the trunk that touches a role path is either part of a
#   merge from a branch whose spec carries a Closing report and a CLOSED
#   inventory row, or it is a violation.
#
# That catches what the parser misses BY CONSTRUCTION: chained merges, a
# branch renamed to hide it, a cherry-pick, a tag, a squash, the forge merge
# button, and the ways nobody has thought of yet. All of them leave history,
# and history is what this reads.
#
# What it cannot do, stated so it is not oversold:
#   - A squash merge has no second parent, so the branch it came from is not
#     recoverable from history. Squashed work is reported as a direct commit.
#   - Rewritten or force-pushed history defeats it, as it defeats any audit.
#   - It says nothing about whether the QA behind a Closing report was sound.
#     It checks that the artifacts exist, not that they were earned.

set -u

# THE HOOK LIBRARY IS THE READERS OF THIS AUDIT. The predicates this audit shares with
# the git hooks (the bounded value, the close readers, the record readers, the diagram readers,
# the baseline frame, the ownership grammar) live once, in setlist-hook-lib.sh, and are sourced
# here rather than carried as a copy. So are the process settings every reader depends on: the
# byte locale (LC_ALL=C), the objects a push sends (GIT_NO_REPLACE_OBJECTS=1) and the jq line
# ending, each with its reasoning in the library. The library is the one this file was delivered
# beside, found by the path of this file itself and never by an environment variable, so an audit and
# its library always come from one tree: the .claude/hooks/ of an instance beside its .githooks/, or
# the plugin scripts/ beside its templates/git-hooks/. A library that is absent, or written for
# another audit (its SLH_LIB_INTERFACE is not the one below), is refused by name at exit 2, as a
# check that could not run: an audit that read the predicates of another release would attest to
# rules nobody declared.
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
'Merging the trunk that carries .githooks/setlist-hook-lib.sh also delivers it, and the plugin'"'"'s own audit carries its own.\nNext: run /setlist:upgrade in this worktree to deliver the library this audit came with.
' "$(printf '%s' "$SLH_AUDIT_WHY" | LC_ALL=C tr -c ' -~' '?')" >&2
  exit 2
fi

INSTANCE="."
SINCE=""
# WHERE THE WALK START CAME FROM, not merely what it is. The
# instance may DECLARE its baseline in .claude/sdd.json, and a declared value is
# read only when the command line named none: scripts/forge-check.sh passes the
# base of the pull request itself with --since, and a key read there would let a pull
# request move the forge pre-rule exemption by editing a file in its own
# checkout. So this flag, and not the emptiness of SINCE, decides.
SINCE_GIVEN=0
# --until <ref>: audit the history ending at THIS commit rather than at the
# current tip of the trunk. pre-push receives the OID actually being pushed
# and must audit that rather than whatever the local trunk happens to point
# at. Defaults to the trunk, which is every other caller.
UNTIL=""
# --config-from <commit>: read .claude/sdd.json from THIS commit.
# pre-push passes each pushed trunk
# tip that carries the file, so a push is audited under the configuration of the
# pushed history itself, whatever is checked out, because the working tree copy carries
# uncommitted edits, and an uncommitted roles edit would turn a refusal clean. Without
# the flag (a run by hand, /setlist:validate) the working tree file is read, and the
# header line of the report says which was read.
CONFIG_FROM=""
# --remote-tip <commit>: the current remote tip of the trunk ref being pushed.
# pre-push passes the remote oid of the ref line; with it the walk
# starts no later than the merge-base of the pushed tip and that commit, so a branch forked
# before the baseline and pushed as the trunk has its own commits walked. The floor only
# ever walks MORE than the frame. Absent, or not a commit in this clone, the frame alone
# decides, and a frame at the tip is refused (SLH-BASELINE-AT-TIP).
REMOTE_TIP=""
# --record: read and write the record of commits this clone has audited clean. Only
# pre-push passes it; every other caller walks in full, so a reading by hand is always a full reading.
AUDIT_RECORD=0
# A VALUE-LESS --since OR --until IS REFUSED, NOT ABSORBED.
#
# These read `SINCE="${2:-}"; shift 2`, and `shift 2` with only one argument
# left is an ERROR in bash that leaves $# UNCHANGED, so `trunk-audit.sh --since`
# looped forever on the same argument. Not reachable from pre-push, which always
# passes a value, but a human or a CI job running the CLI hangs.
#
# The `=` spelling is accepted here rather than left to fail as an instance path.
# `--since=HEAD~5` is the form every other git-adjacent tool takes, and the old
# loop silently treated it as the INSTANCE directory, which then failed with
# "not a directory: --since=HEAD~5": a confusing error for a correct command.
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

# THE PRINTERS OF THE AUDIT: every line it prints is the library slh_line, each value bounded by
# the kind of its directive and the line as text. The commit subject is read when a violation prints it, never
# for a clean commit, so the clean walk pays no git call and no fork for it.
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

# AN ANSWER GIT COULD NOT PRODUCE IS NOT AN EMPTY ANSWER. The calls whose output decides a verdict read the git exit
# status through these, because the audit runs without pipefail and would otherwise read
# a failed call as an empty answer: a walked commit whose object is gone would read "audited 0 commits"
# at exit 0, a walked commit whose tree is gone or unreadable "2 clean, 0 violations" at exit 0, and a
# merge whose second parent cannot be read would be refused as "parentless", a false reason; the same
# holds for an answer cut short by a killed
# child. A failure refuses by name in the SLH-REF-NOT-AUDITED shape (the code,
# what was not audited, why, the way through) and exits 2, the audit code for the
# documented "could not run", which pre-push reads as such and refuses; no tally
# is printed after it, because no verdict exists for a walk that did not finish.
# Each runs in the calling shell, never inside a command substitution, so its
# exit is the exit of the audit itself.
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
# The NUL-delimited lists, read whole into AUDIT_Z by the library reader family, so the
# four path classes -z exists for (a non-ASCII byte, a quote, a backslash, a control
# character) read as one name each, and a list cut short by a killed writer
# refuses as well.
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
# The spec files AUDIT_Z holds for one number: SPEC_HITS one per line for the report,
# SPEC_HITS_N their count, SPEC_HIT1 the first. The exact number then a hyphen, and a count, never
# head -n1 (0002b is another spec, and a pick among several is a guess); each name matched as
# it is, never in the quoted form git gives (a quoted name would read as "no spec file", an over-refusal).
# SPEC_HITS_SHOWN is the same list for the printed value only: each name with a newline or
# a carriage return mapped to ?, as the diagram tokens are, so a name across a newline prints as one name.
# The decision reads SPEC_HITS, raw.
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
# ONE LINE AMONG LINES, ASKED WITH NO PROCESS: the answer grep -qxF gives for a word that
# holds no newline, read against the text as a here-string reads it. The loops over a record or a page
# asked it once per closed spec or done chore, a process each, so their cost grew with the trunk.
audit_in_lines() { # audit_in_lines <word> <text>: 0 when one line of the text is the word exactly
  case $'\n'"$2"$'\n' in *$'\n'"$1"$'\n'*) return 0 ;; esac
  return 1
}
# PRESENCE IS ASKED OF THE TREE, FAILURE OF THE STATUS.
# `git cat-file -e` and `git show` exit 128 for an absent path and for a tree they
# cannot read alike, so presence is `git ls-tree`, which
# exits 0 with no output for an absent path and nonzero for a tree it cannot read,
# matched literally, and named whole with -z.
# THE LAST ANSWERS KEPT. The walk reads a commit as the parent of the commit above it and
# then as the commit itself, and several arms of one commit read the same file, so each answer git gave
# about a commit (whether a path is there, the text of a file, the stamp in it, the page as its live text
# reads) is kept for the next few reads, by the full commit id the walk holds. A git object never changes,
# so a kept answer is the answer the read would give again; the first read of each is made in place,
# so a read that fails still refuses there by name.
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
# the jq line ending is the one the library sets, set when it was sourced above.
command -v jq >/dev/null 2>&1 || die "[SLH-NO-JQ] jq is required to read .claude/sdd.json. Next: install jq, then run the push or the audit again."
# jq is RUN and its OUTPUT compared before it reads anything (the
# same probe the hook library runs in slh_require_toolchain): a jq that exits 0
# printing nothing would pass `jq -e .` below and the trunk would read as empty,
# so the audit would die with "no role paths recorded", a true refusal with a
# false reason pointing at a file that is fine.
if [[ "$(printf '{"probe":"x"}\n' | jq -r '.probe' 2>/dev/null)" != "x" ]]; then
  printf 'trunk-audit.sh [SLH-JQ-BROKEN]: jq is installed but does not work here: run on a one-key document it did not print the value back (it exited nonzero, or exited 0 and printed nothing), so this audit cannot read .claude/sdd.json and would otherwise report a trunk it never read. '\
'A broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this, and your .claude/sdd.json is not the problem.\nNext: run jq --version to see the failure, then reinstall jq.\n' >&2
  exit 2
fi

# THE TOOLCHAIN PROBE.
#
# setlist-hook-lib.sh carries slh_require_toolchain for the three git hooks. This
# file is the standalone invocation the README documents and the one a CI job
# would call, so it probes too.
#
# Here a broken tool would FLIP the verdict, not only miss a detection: a parent
# count read through a broken tool yields the empty string, `[[ "" -lt 2 ]]` is
# true in bash arithmetic, so every merge commit would be classified as a
# non-merge, skip the entire merged-parent loop, and land in the "clean" bucket
# at exit 0, never in the "unverifiable" bucket this script has for the cases
# history cannot decide: a violating trunk reported as clean, silently.
#
# The probe is owned by this file rather than the library: the code that makes the audit
# source the library, moved no check. That buys a lockstep obligation instead, which the suite asserts: both probes must cover
# the same four tools, and this one must die rather than warn. The tr on the
# parent count is also gone, because `wc -w` compares correctly under bash
# arithmetic without stripping, and a check that needs no tool cannot be broken
# by one.
tool_died() { # tool_died <name> [<probe>]: the refusal for a tool that failed while the audit read, exit 2; the probe is the one-line check that shows it
  printf 'trunk-audit.sh [SLH-NO-TOOLCHAIN]: %s is installed but does not work here, so this audit cannot read the trunk and would otherwise report it clean. The audit stops rather than passing.\nNext: run %s here, then reinstall %s if it fails.\n' "$1" "${2:-"echo x | $1"}" "$1" >&2
  exit 2
}
probe_tool() { # probe_tool <name> <expected> <command...>
  local name="$1" want="$2" got; shift 2
  got="$(printf 'x\n' | "$@" 2>/dev/null)" || got="" # fail-open-ok: a failure leaves got empty, which is not the expected value, so the guard below fires
  # `wc -l` pads with leading spaces on macOS, so comparing its raw output
  # to "1" would refuse on a HEALTHY system. Normalised with a builtin rather
  # than a tool, because normalising the toolchain probe with a member of the
  # toolchain is circular.
  got="${got//[[:space:]]/}"
  [ "$got" = "$want" ] && return 0
  local a d=""; for a in "$@"; do case "$a" in *[!A-Za-z0-9/^.=_-]*) d="$d '$a'" ;; *) d="$d $a" ;; esac; done # the probe as a person types it
  tool_died "$name" "echo x |$d (a working $name prints $want)"
}
probe_tool awk  x awk '{ print }'
probe_tool sed  y sed 's/x/y/'
probe_tool tr   y tr 'x' 'y'
probe_tool grep x grep -E '^x$'
# The tools above are the library set. These are the ones THIS file also
# decides with, and leaving them unprobed is what let the cut fail-open ship.
probe_tool cut  x cut -c1
probe_tool wc   1 wc -l
probe_tool head x head -n1
probe_tool tail x tail -n1
probe_tool sort x sort
SDD="$INSTANCE/.claude/sdd.json"
# Emptied first: the exit traps remove CFG_TMPD, so it holds only what mktemp gave this process.
CFG_TMPD=""
if [[ -n "$CONFIG_FROM" ]]; then
  # The configuration of the commit being pushed, materialised once; a copy that
  # cannot be made refuses (exit 2), never audits under no configuration.
  CFG_TMPD="$(mktemp -d 2>/dev/null)" || CFG_TMPD=""
  [[ -n "$CFG_TMPD" ]] || die "[SLH-NO-WORKSPACE] --config-from %n: no private workspace for the pushed commit's .claude/sdd.json. Next: point TMPDIR at a writable directory, then push again." "$CONFIG_FROM"
  trap 'rm -rf "$CFG_TMPD"' EXIT
  git -C "$INSTANCE" show "$CONFIG_FROM:.claude/sdd.json" > "$CFG_TMPD/sdd.json" 2>/dev/null \
    || die "[SLH-PUSHED-CONFIG-UNREAD] --config-from %n: that commit carries no readable .claude/sdd.json. Next: run git show %n:.claude/sdd.json here to see the error; git fsck names a damaged object." "$CONFIG_FROM" "$CONFIG_FROM"
  SDD="$CFG_TMPD/sdd.json"
fi
# What a message calls the file: its path, or, when read from a pushed commit, the copy in that commit.
# Formatted at the refusal that prints it, so a push that refuses nothing forks nothing for it.
cfg_shown() { if [[ -n "${CFG_TMPD:-}" ]]; then printf '.claude/sdd.json at %s' "$(slh_bound name "$CONFIG_FROM")"; else printf '%s' "$SDD"; fi; }
[[ -f "$SDD" ]] || die "[SLH-NOT-AN-INSTANCE] no .claude/sdd.json at %t; this is not a framework instance. Next: run the audit again with the directory that carries .claude/sdd.json." "$INSTANCE"
jq -e . "$SDD" >/dev/null 2>&1 || die "[SLH-UNREADABLE-CONFIG] the .claude/sdd.json this audit reads does not parse. Next: run jq . on that file to find the syntax error, and jq --version only if that is clean."

TRUNK="$(jq -r '.trunk // "main"' "$SDD")"
# ONE EXPRESSION, THREE READERS.
#
# These three read .roles and must agree in two ways. `to_entries[] | .value`
# does not flatten, so a LIST-valued role path would print raw JSON: an open
# bracket, "packages/app", "packages/lib", a close bracket, none of which is a
# path; carries_code would stay 0, and an unclosed spec branch would merge past
# the GUARANTEE layer in silence. A control with roles.src as a string is
# refused SLH-CLOSES-NO-SPEC. A list is not exotic; Part 3 of the edition
# itself names `packages/*` when it says paths are roles.
#
# A reader counting EVERY declared role key while the other two read only src
# and tests would govern a project declaring a third role differently at the
# gate and at its backstop.
#
# The unified rule: every declared role value, flattened, strings only, falling
# back to src and tests when .roles is absent or empty so a project that declares
# nothing still gets the documented defaults. The suite asserts all three copies
# produce the same output over a corpus of role shapes, because the same text of
# the expression is not the same claim as agreement on behaviour.
mapfile_roles() { jq -r 'if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string")' "$SDD"; }
# THE SHAPE, in lockstep with the other two readers (1.1.0 final leg, F13).
if [[ "$(jq -r 'if (.roles == null) then "absent" elif ((.roles | type) == "object") then "ok" else "bad" end' "$SDD" 2>/dev/null)" == "bad" ]]; then
  die "[SLH-ROLES-SHAPE] .claude/sdd.json has a \"roles\" value that is not an object, so the role paths this audit reads cannot be established and it would report a trunk carrying unreviewed feature code as clean. Next: set \"roles\" in .claude/sdd.json to an object such as {\"src\": \"src\", \"tests\": \"tests\"}."
fi
# A SHALLOW CLONE CANNOT BE AUDITED. `git clone --depth 1` keeps the
# tip and grafts away the history this walk reads, so the audit would find no
# commits after the baseline and print "nothing to audit yet" at exit 0 over a
# history it could not see: a violating trunk reported clean. scripts/forge-check.sh
# refuses the same ([FC-SHALLOW-CHECKOUT]), and this is the layer that runs at
# every push.
# Read for its status, so a killed call never reads as "not
# shallow" and the walk never reads "nothing to audit yet" at exit 0.
AUDIT_SHALLOW=""
audit_git AUDIT_SHALLOW "whether this clone is shallow" rev-parse --is-shallow-repository
if [[ "$AUDIT_SHALLOW" == "true" ]]; then
  die "[SLH-SHALLOW-CLONE] %t is a shallow clone, so the history this audit walks is not here and a clean report would say nothing about what the trunk actually carries. A check that could not read has not passed. A clone that has the full history can be audited instead. Next: run git fetch --unshallow here, then run the audit again." "$INSTANCE"
fi

ROLES="$(mapfile_roles)"
# A ROLE THAT NAMES NO DIRECTORY (empty, ., ./, /, //), by the question the hook library asks: every value is
# read, an empty one too (the x keeps the newlines a command substitution drops), before the list is used.
_roles_all="$(mapfile_roles; printf x)"; _roles_all="${_roles_all%x}"
while [[ -n "$_roles_all" ]]; do
  _role="${_roles_all%%$'\n'*}"
  case "$_roles_all" in *$'\n'*) _roles_all="${_roles_all#*$'\n'}" ;; *) _roles_all="" ;; esac
  slh_role_norm_v "$_role"
  [[ -n "$SLH_ROLE_NORMED" ]] || die "[SLH-ROLES-SHAPE] %t declares the role path %n in \"roles\", which names no directory: with its leading ./ and its slashes read away nothing is left, so it would mean the whole tree or nothing, and this audit would report the trunk clean whatever it carries. \
Next: in %t, replace %n in \"roles\" with the directory your code lives in, or remove that entry." "$(cfg_shown)" "$_role" "$(cfg_shown)" "$_role"
done
[[ -n "$ROLES" ]] || die "[SLH-ROLES-SHAPE] no role paths recorded in %t. Next: set each value of \"roles\" in %t to a directory path string, for example \"src\"." "$SDD" "$SDD"

# A GLOB IN A ROLE VALUE IS REFUSED HERE TOO, by the same question the
# hook library asks: this reader matches `packages/*` literally while the close
# verification would expand it against the working directory, so one declared
# spelling would mean two different sets and a merge the hooks refused would
# audit clean at push. One question,
# one answer.
while IFS= read -r _role; do
  [[ -n "$_role" ]] || continue
  case "$_role" in
    *'*'*|*'?'*|*'['*)
      die "[SLH-ROLES-SHAPE] %t declares the role path %n, which carries a glob character (* ? [). This audit matches role paths literally and the commit-time hooks would expand it against the working directory, so one spelling would mean two different sets and this report could not be trusted either way. \
Next: replace %n in the roles with the directory itself, one role per path." "$(cfg_shown)" "$_role" "$_role" ;;
  esac
  # A `..` SEGMENT, refused by the same question the hook library asks: such a
  # role would match no path, so this audit would report a trunk
  # carrying direct feature code as clean at rc 0.
  case "/$_role/" in
    */../*)
      die "[SLH-ROLES-SHAPE] %t declares the role path %n, which has a .. segment. Git records no path with one, so this audit would match nothing under it and report the trunk clean whatever it carries. Next: replace %n in the roles with the directory's path from the repository root." "$(cfg_shown)" "$_role" "$_role" ;;
  esac
  # And a `.` segment after any leading ./ (the hook library says why).
  _rt="$_role"; while [[ "${_rt#./}" != "$_rt" ]]; do _rt="${_rt#./}"; done
  case "/$_rt/" in
    */./*)
      die "[SLH-ROLES-SHAPE] %t declares the role path %n, which has a . segment after its start. Git records no path with one, so this audit would match nothing under it and report the trunk clean whatever it carries. Next: replace %n in the roles with the directory's path from the repository root." "$(cfg_shown)" "$_role" "$_role" ;;
  esac
done <<EOF
$ROLES
EOF

# A TRUNK THAT NAMES "WHEREVER HEAD IS" NAMES NO TRUNK.
#
# `HEAD`, `@` and `@{-1}` all RESOLVE, and the reducer below then turns them into
# whatever branch is checked out at audit time: the audited ref becomes a
# property of the working tree rather than of the recorded configuration, so the
# same repository audits a different branch depending on where somebody happened
# to leave HEAD, and a spec branch can be audited as though it were the trunk.
# `@{-1}` is worse still, naming the PREVIOUSLY checked-out branch.
#
# This EXTENDS a guard that already fires rather than teaching the audit to tell
# a crafted shape from an ordinary one: the reducer below already refuses a
# spelling that names no local branch, and these three slip past only because
# they name a real one indirectly. Reaching this needs one of the three written
# into the sdd.json "trunk", which is not ordinary work; the refusal is cheap and
# the silent misdirection is not.
#
# The reflog forms are refused as a FAMILY (`@{...}` anywhere) rather than
# enumerated, because @{0}, @{1}, @{upstream} and @{-1} are one syntax and an
# enumeration is always one spelling short of the next one.
case "$TRUNK" in
  HEAD|@|*@\{*\}*)
    die "[SLH-TRUNK-NOT-A-BRANCH] the recorded trunk %n names a POSITION rather than a branch, so which ref this audit reads would depend on where HEAD happens to point rather than on what this project protects. Next: set \"trunk\" in .claude/sdd.json to the plain local branch name, for example \"main\"." "$TRUNK"
    ;;
esac

git -C "$INSTANCE" rev-parse --verify --quiet "$TRUNK" >/dev/null 2>&1 \
  || die "[SLH-TRUNK-NOT-A-BRANCH] the recorded trunk %n does not resolve in this repository. Next: set \"trunk\" in .claude/sdd.json to the plain local branch name, for example \"main\"." "$TRUNK"

# THE TRUNK VALUE MUST NAME A LOCAL BRANCH, and "it resolves" is not that check.
# A remote-tracking spelling resolves perfectly well, so the rev-parse
# above passes it straight through: this script would then audit refs/remotes/origin/
# main, a violating merge on LOCAL main would not be in the range, and it would
# report "1 clean, 0 violations" at exit 0 while pre-push allowed the push.
# Same root cause as in slh_trunk, different file, so fixing the library
# does not fix this.
#
# Reduced by ASKING GIT, the same way close-gate.sh and setlist-hook-lib.sh do.
# The suite asserts the outcome of all three rather than the text, because this
# is the third place the rule lives.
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

# The tip to audit. --until names it explicitly; otherwise it is the trunk.
# Refused rather than defaulted if it does not resolve, because an unresolvable
# tip would walk no commits and report a clean trunk, turning a typo into an
# attestation.
AUDIT_TIP="$TRUNK"
if [[ -n "$UNTIL" ]]; then
  git -C "$INSTANCE" rev-parse --verify --quiet "${UNTIL}^{commit}" >/dev/null 2>&1 \
    || die "[SLH-AUDIT-USAGE] the --until value '%t' does not resolve to a commit in this repository, so there is nothing to audit and a clean report would be a false attestation. Next: run the audit again with an --until that names a commit this clone holds." "$UNTIL"
  AUDIT_TIP="$UNTIL"
fi
# The revision git walks: the trunk as a BRANCH, spelled
# refs/heads/<name>, because git resolves a bare name to a tag of that name first, and a tag
# named like the trunk turned the walk onto the tag history and read a violating trunk
# clean. The checks above prove refs/heads/$TRUNK exists. Messages keep the name.
AUDIT_REV="$AUDIT_TIP"
[[ -n "$UNTIL" ]] || AUDIT_REV="refs/heads/$TRUNK"

# THE DECLARED BASELINE.
#
# The default below is the commit that introduced .claude/sdd.json, and it is
# right for every instance whose stamp and hooks arrived together. For the
# instances where it is wrong it is wrong in the worst direction: an instance
# stamped before the git hooks existed has merges that no pre-merge-commit could
# have witnessed, and this audit refuses every push from then on while printing
# "made after this instance adopted the rules" about commits made before any
# rule existed. Measured on a real instance: 33 violations at the default
# baseline, 0 at the commit that delivered .githooks/.
#
# So the frame is DECLARABLE: one key, .audit.baseline, a full commit id in the
# file this audit already takes its trunk, its roles and its exclusions from.
# A commit id and never a ref, for the reason the trunk key refuses a POSITION
# a hundred lines above: this audit decides by identity and a ref moves.
#
# READ ONLY WHEN --since IS ABSENT, and then by BOTH baseline readers, the walk
# start here and the RULE_BASELINE of the pre-rule exemption below. Under --since the
# command line wins outright and neither reader touches the key, which is what
# keeps scripts/forge-check.sh (whose only call passes --since) byte-for-byte
# unaffected and stops a pull request moving the forge exemption by editing
# sdd.json in its own checkout.
#
# A key that cannot be USED is a refusal, never a fallback to the default: the
# instance declared a frame and an audit that silently walked a different one
# would attest to something nobody asked for. Same reason the --until and
# --since resolutions refuse rather than default.
# THE BASELINE FRAME is slh_baseline_frame in the hook library, the one reader the
# audit, the refresh probe and /setlist:validate step 18 share; its verdicts are listed there.
DECLARED_BASELINE=""
BASELINE_FRAME=""
BASELINE_FLOOR=""
# The remote tip counts only when it is a commit this clone carries: an all-zero oid (an
# empty remote, a new ref) or an object never fetched gives no floor, and the frame decides.
REMOTE_TIP_REV=""
if [[ -n "$REMOTE_TIP" && "$REMOTE_TIP" == *[!0]* ]]; then
  # Read with the status git returns: exit 1 is a tip this clone lacks, which gives no floor and
  # leaves a frame at the tip refused below; any other status is a read that failed, and a walk without the floor
  # it should have would read fewer commits.
  if REMOTE_TIP_REV="$(git -C "$INSTANCE" rev-parse --verify --quiet "${REMOTE_TIP}^{commit}" 2>/dev/null)"; then _rc=0; else _rc=$?; REMOTE_TIP_REV=""; fi
  [[ "$_rc" -le 1 ]] || die "[SLH-BASELINE-UNRESOLVED] git could not read the remote's trunk tip %n in this clone (exited %t), so the walk's floor is unknown and a clean report would attest to commits it may not have read. Next: run git fsck in this clone to name the damaged object." "$REMOTE_TIP" "$_rc"
fi
# TABLE F OF THE PLUGIN FILE scripts/trunk-table.md: where the walk starts, named on the
# since: line of the report as the row it took. THE FLOOR, READ ONCE: the merge-base of the pushed tip and
# the remote trunk tip, a floor only when it is a strict ancestor of where the frame
# would start, so it only ever walks MORE (a merge-base
# that is the tip itself, or none at all, gives no floor). merge-base exits 1 for histories with no
# common commit and above 1 when git failed, which refuses: a floor git could not compute is not a
# floor that does not exist.
F_ROW=""; FLOOR_MB=""; NEW_REF=0
case "$REMOTE_TIP" in *[!0]*|"") ;; *) NEW_REF=1 ;; esac # an all-zero remote tip: this push creates the trunk ref (the newref row of table F)
if [[ "$SINCE_GIVEN" -eq 0 ]]; then
  BL_VERDICT="$(slh_baseline_frame "$INSTANCE" "$SDD" "$AUDIT_REV")"
  # DISPLAY ONLY: the value as written, quoted back in a refusal. It decides
  # nothing; the verdict above belongs to the one reader.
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
      # A declared frame newer than the floor walks from the floor instead, so every commit the
      # push adds to the remote trunk is read.
      if [[ -n "$FLOOR_MB" && "$FLOOR_MB" != "$SINCE" ]]; then
        if git -C "$INSTANCE" merge-base --is-ancestor "$FLOOR_MB" "$SINCE" 2>/dev/null; then _rc=0; else _rc=$?; fi
        [[ "$_rc" -le 1 ]] || die "[SLH-BASELINE-UNRESOLVED] git could not compare the merge-base %n with the frame %n, so the walk's floor is unknown. Next: run git fsck in this clone to name the damaged object." "$FLOOR_MB" "$SINCE"
        if [[ "$_rc" -eq 0 ]]; then SINCE="$FLOOR_MB"; BASELINE_FLOOR="$FLOOR_MB"; F_ROW=F2; fi
      fi
      ;;
    "refuse SLH-BASELINE-AT-TIP "*)
      # Framed at the tip: the floor walks from the merge-base; without one there is
      # nothing to walk from and a clean report would attest to the commits the frame skipped.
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
      # ONE MEANING: not an ancestor of the tip at all. A commit a
      # merge brought in from a side branch IS an ancestor and is framed at
      # that merge; this refusal is only for a commit no part of the audited
      # history contains, where no frame exists to declare.
      die "[SLH-BASELINE-NOT-ANCESTOR] %t records audit.baseline %n, which is not an ancestor of the history being audited (%t): no commit of that history contains it, so it declares no frame this audit could walk from, and a clean report would be a false attestation. \
Removing the key audits from the commit that introduced .claude/sdd.json. Next: record as audit.baseline the full id of a commit on this trunk." "$(cfg_shown)" "$BL_SHOWN" "$AUDIT_TIP" ;;
    *)
      die "[SLH-BASELINE-UNRESOLVED] %t records audit.baseline %n, and git could not answer which commit of the history being audited (%t) first contains it, so the frame cannot be computed; a guessed frame would walk less than the declaration says. \
Removing the key audits from the commit that introduced .claude/sdd.json. Next: run git fsck in this clone to name the damaged object." "$(cfg_shown)" "$BL_SHOWN" "$AUDIT_TIP" ;;
  esac
fi

# Baseline. Everything before the instance was stamped is pre-framework and
# not the business of this audit; auditing it would produce noise that trains the
# reader to ignore the report.
if [[ -z "$SINCE" ]]; then
  # --root at every `log --diff-filter=A` here: under
  # `log.showRoot=false` git renders a ROOT commit as adding nothing, so an
  # instance whose first commit adopted the rules would have no findable baseline
  # and every push would be refused. Measured: 0 commits without it, 1 with.
  # Under --config-from the walk starts at the pushed commit rather than HEAD:
  # with no configuration checked out, HEAD is the branch that lacks it, and
  # its history has no adding commit to find. Without the flag, HEAD.
  # Read with its own status, so a walk git could not finish never reads
  # as "no adding commit" and dies with that false reason.
  _since_adds=""
  audit_git _since_adds "the history for the commit that introduced .claude/sdd.json" log --no-show-signature --no-color --root --format=%H --diff-filter=A ${CONFIG_FROM:+"$CONFIG_FROM"} -- .claude/sdd.json
  SINCE="$(tail -n1 <<< "$_since_adds")"
  [[ -n "$SINCE" ]] || die "[SLH-BASELINE-UNRESOLVED] cannot find the commit that introduced .claude/sdd.json. Next: record as audit.baseline in .claude/sdd.json the full id of the commit this project adopted Setlist at."
fi

# The baseline must RESOLVE. Since an empty range now reports clean, a --since
# that names nothing would otherwise walk no commits and report a clean trunk,
# turning a typo into an attestation. Checked explicitly rather than inferred
# from the walk being empty, because those are different facts.
git -C "$INSTANCE" rev-parse --verify --quiet "${SINCE}^{commit}" >/dev/null 2>&1 \
  || die "[SLH-BASELINE-UNRESOLVED] the baseline '%t' does not resolve to a commit in this repository, so the audit cannot establish what to walk. Next: run the audit again with a --since that names a commit on the trunk." "$SINCE"

# THE HEADER VALUES AS DECLARED, BOUNDED ONLY WHEN THEY NEED TO BE (the trunk, the instance
# path and each role by the %p kind): a value, or each
# role of the list, whose every byte is in [A-Za-z0-9._/+=@-] prints unchanged, so an ordinary
# report stays byte-identical (the differentials in shards 14 and 17 compare it); any other prints quoted
# and bounded, so a role carrying spaces and a "config:" cannot forge a field of this line.
__in="$(cd "$INSTANCE" && pwd)"; slh_line "trunk audit: %p" "${__in##*/}"; printf '%s\n' "$SLH_LINE"
# WHICH CONFIGURATION, said in the report: the pushed commit copy under
# --config-from, the working tree file otherwise.
_cfg_src="working tree"
[[ -z "${CFG_TMPD:-}" ]] || _cfg_src="$(git -C "$INSTANCE" rev-parse --short "$CONFIG_FROM" 2>/dev/null || slh_bound name "$CONFIG_FROM")" # fail-open-ok: display only, the configuration was read above
slh_line "  trunk: %p   roles: %p   config: %t" "$TRUNK" "$ROLES" "$_cfg_src"; printf '%s\n' "$SLH_LINE"
# WHICH FRAME PRODUCED THIS REPORT, said in the report. Under
# --since the line keeps the bytes of today exactly: the caller named the range, the
# word would describe nothing the caller does not already know, and the forge
# check stderr stays byte-identical (0157 ruling E-b).
BASELINE_NOTE=""
if [[ "$SINCE_GIVEN" -eq 0 ]]; then
  # When the frame is not the declared commit itself (it came in on a merged
  # branch), both are named, so the report says what was declared and where
  # the walk actually starts. When they are the same commit the
  # line says (declared).
  if [[ -z "$DECLARED_BASELINE" ]]; then BASELINE_NOTE=" (default)"
  elif [[ "$BASELINE_FRAME" == "$DECLARED_BASELINE" ]]; then BASELINE_NOTE=" (declared)"
  else BASELINE_NOTE=" (declared $(git -C "$INSTANCE" rev-parse --short "$DECLARED_BASELINE"), framed at the first trunk commit that contains it)"; fi
  [[ -z "$BASELINE_FLOOR" ]] || BASELINE_NOTE=" (declared $(git -C "$INSTANCE" rev-parse --short "$DECLARED_BASELINE"), walked from where the pushed tip meets the remote's trunk)"
  BASELINE_NOTE="$BASELINE_NOTE, row $F_ROW"
fi
AUDIT_SINCE_SHORT="$(git -C "$INSTANCE" rev-parse --short "$SINCE")"; AUDIT_SINCE_SUBJ="$(git -C "$INSTANCE" log --no-show-signature --no-color -1 --format=%s "$SINCE" | cut -c1-60)"
slh_line "  since: %t (%t)%t" "$AUDIT_SINCE_SHORT" "$AUDIT_SINCE_SUBJ" "$BASELINE_NOTE"
# Under --record this line waits for the record, so it can say how many commits the record replayed; it
# and the report below are printed together, in this order, just before the walk.
AUDIT_F4_LINE=""
[[ "$AUDIT_RECORD" -eq 1 ]] || printf '%s\n\n' "$SLH_LINE"
# ROW F4: at a push that creates the trunk ref, a frame
# reached through a second parent with no floor walks from the frame, and the commits on its first-parent
# line below it that the declared commit does not contain are counted and reported, never read. A call by
# hand or a push to an existing ref reports nothing: there they are the history the trunk had.
if [[ "$F_ROW" == F4 ]]; then
  audit_git _uw "the commits below the frame %n" "$BASELINE_FRAME" rev-list --count --first-parent "$BASELINE_FRAME^1" --not "$DECLARED_BASELINE"
  if [[ "${_uw:-0}" -gt 0 ]]; then
    _fs="$(git -C "$INSTANCE" rev-parse --short "$BASELINE_FRAME")"; _ds="$(git -C "$INSTANCE" rev-parse --short "$DECLARED_BASELINE")"
    slh_line "%t commit(s) on the first-parent line below the frame %n were not walked: the declared baseline %n reaches this history through a merge's second parent, and no remote trunk tip gives a floor below the frame (Known limitations, deliberate evasion)." "$_uw" "$_fs" "$_ds"
    if [[ "$AUDIT_RECORD" -eq 1 ]]; then AUDIT_F4_LINE="$SLH_LINE"; else printf 'report    [SLH-BASELINE-UNWALKED] %s\n\n' "$SLH_LINE"; fi
  fi
fi

# The rows a page newly closes, for the linear arm: the first operand is the parent copy and the
# second this commit copy, each with its escaped pipes blanked; printed in this copy row order, a number
# once per row that carries it, when some row of this copy reads it CLOSED and no row of the parent does.
AUDIT_PAGE_FLIPS_AWK='function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x } FILENAME == ARGV[1] { if (NF >= 5 && trim($4) == "CLOSED") old[trim($2)] = 1; next } NF >= 5 { t = trim($2); if (trim($4) == "CLOSED") cl[t] = 1; if (t ~ /^[0-9]+[a-z]*$/) l[++k] = t } END { for (i = 1; i <= k; i++) if ((l[i] in cl) && !(l[i] in old)) print l[i] }'
row_is_closed() { # row_is_closed <status-md-text> <spec-num>
  # The status is a CELL, not a word anywhere in the row. Factored
  # out because the audit asks this question twice: once of
  # the merged branch (did it close the spec?) and once of the trunk BEFORE the
  # merge (was it already closed, so this merge closed nothing?).
  # GFM escaped pipe is literal, not a field separator; it never
  # appears in the number or status cell, so a space keeps the field count right.
  printf '%s\n' "$1" | sed 's/\\|/ /g' | SLH_NUM="$2" awk -F'|' '
    function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x }
    # AS TEXT: a field and an ENVIRON value are both strnum, so an unpadded cell 3,
    # 03 or 3.0 equalled 0003 as a number on every awk; the concatenation with "" makes each a string.
    NF >= 5 && (trim($2) "") == (ENVIRON["SLH_NUM"] "") && trim($4) == "CLOSED" { found = 1 }
    END { exit found ? 0 : 1 }
  '
}

# IS THIS FILESYSTEM CASE-INSENSITIVE?
#
# On a case-insensitive filesystem where the role directory ALREADY EXISTS in
# its canonical spelling, the variant is folded back before git sees it. When
# the directory does not exist, git records the literal `TESTS/foo.js`, and a
# case-sensitive role match would miss it in BOTH layers: the advisory gate
# and the guarantee layer, with the push succeeding.
#
# So the audit matches role paths case-insensitively exactly when the
# filesystem is case-insensitive, which is when `TESTS/` and `tests/` are the
# same directory and treating them as different is the mistake. On a
# case-sensitive filesystem they really are different directories and matching
# them together would cry wolf about a path that is not a role path.
# The probe is done once rather than per file.
#
# IT PROBES THE REPOSITORY, NOT THE TEMPORARY DIRECTORY. A probe under
# TMPDIR answers a question about a DIFFERENT filesystem: measured, one
# repository on a case-insensitive disk read 1 violation with the ordinary
# TMPDIR and 0 with TMPDIR on a case-sensitive volume, and the reverse arm
# refused legitimate work on a case-sensitive repository whose TMPDIR folds
# case. The scope hook asks the same question under the project root
# (templates/hooks/scope-hook.sh, sh_folds_case); this asks it under the
# instance, so the two layers answer about one filesystem.
#
# AND A PROBE THAT CANNOT RUN REFUSES, rather than leaving ROLE_FOLD at its
# unset default: with an unwritable or absent TMPDIR, a probe that printed
# the mktemp error and read no status would report a violating trunk clean at
# exit 0. A check that could not run has not passed.
# AND IT PROBES BESIDE EACH ROLE DIRECTORY: a repository
# can span volumes, and a role directory mounted from a volume whose case
# behaviour differs from the instance root, judged by the root, would give
# a false VIOLATION one way and a silent pass the other. Each role is probed
# in the deepest directory of its path that exists, inside the instance, once
# per directory, and it folds only where its own probe folded. The scope hook
# asks the same question the same way
# (templates/hooks/scope-hook.sh, sh_folds_case).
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

# THE ROLES NORMALISED ONCE: each role as touches_role_file matches it, its fold and its
# folded spelling, computed here by the same commands that computed them for every file of every walked
# commit, so the per-file test starts no process.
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
# The fold is the one copy in the library (slh_fold); this name stays for the callers below.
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
  # ONE ROLE RULE, not two. The per-file normalise-and-match logic lives in
  # touches_role_file alone: with a copy here, a fix to one (the case
  # folding) would miss the other, and THIS function decides the
  # direct-commit case. So the per-file decision is made in exactly one
  # place and this walks the diff.
  # NUL-DELIMITED, BECAUSE git QUOTES PATHS.
  # Without -z, `--name-only` emits a path carrying a non-ASCII byte, a double
  # quote, a backslash or a control character as a QUOTED C string, escapes and
  # surrounding quotes included, and the touches_role_file prefix match cannot see
  # `src/` through them. A role-path file would then be invisible to the role test
  # and unreviewed feature code would reach the trunk at exit 0.
  #
  # -z RATHER THAN core.quotePath=false: the config flag rescues the
  # NON-ASCII case ONLY. A quote, a
  # backslash and a control character are quoted unconditionally at every
  # setting. -z emits the raw bytes with a NUL terminator and no quoting at all,
  # which is the only spelling that covers all four classes. The suite runs each
  # class with the flag BOTH ways for exactly this reason.
  # Read whole and for its status: a diff git could not produce would
  # read as "no role path touched", and the commit would be counted clean.
  local f
  audit_changed "the files changed between %n and %n" "$1" "$2" "$1" "$2"
  for f in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do
    [[ -n "$f" ]] || continue
    touches_role_file "$f" && return 0
  done
  return 1
}

touches_role_tree() { # touches_role_tree <commit>
  # The same question as touches_role, asked of a commit that has NO parent to
  # diff against: does its own tree carry role-path code? Routed through
  # touches_role_file for the reason the comment above gives, so the normalise
  # and match rule still exists in exactly one place.
  # NUL-delimited for the reason touches_role gives one screen up: ls-tree quotes
  # the same four path classes that diff does, and the root-commit arm must not
  # be the one place the role test stays blind.
  local f
  audit_git_z "the tree of %n" "$1" ls-tree -r -z --name-only "$1"
  for f in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do
    [[ -n "$f" ]] || continue
    touches_role_file "$f" && return 0
  done
  return 1
}

# ===========================================================================
# WHEN DID THE RULES START?
#
# A chore-shaped merge with no recorded completion, reported "unverifiable"
# and tallied as a CHORE, leaves VIOLATIONS at 0 and the exit code at 0, which
# is the only thing pre-push reads. So if the exemption went by shape, a merge
# that reached the trunk WITHOUT firing pre-merge-commit (detached HEAD,
# --no-verify, core.hooksPath=/dev/null, SETLIST_SKIP_HOOKS, and by commit
# shape the forge merge button) would be excused by the backstop and pushed
# clean, while the README names those routes and claims "Every one of them
# is caught by the trunk audit below".
#
# Shape is a proxy for age and a bad one, because a merge made today that
# skipped the hook has exactly the same shape as one made before the rule
# existed.
#
# So the question is answered directly instead: when did this instance adopt the
# rules? The stamp writes .claude/sdd.json, so the commit that ADDED it is the
# baseline. A merge that descends from that commit is not pre-rule history and
# gets no exemption. A merge that does not is older and keeps it,
# which is the restraint that stops the backstop crying wolf about the past.
#
# IF NO BASELINE CAN BE ESTABLISHED the exemption is refused rather than
# granted. The exemption is a claim about being older than the rules; an audit
# that cannot say when the rules started cannot grant it. This is the fail-CLOSED
# direction, chosen deliberately.
# ONE VALUE FOR BOTH READERS. When the instance declares its
# baseline the walk start above and this exemption come from the SAME commit, so
# a merge the walk reaches never gets the pre-rule excuse and a merge older than
# the declaration is not walked at all. Under --since neither reads the key and
# this is computed from the commit that introduced .claude/sdd.json.
# The COMPUTED frame, not the declared commit: for every commit the
# walk reaches, post_baseline answers the same for either, and one value keeps
# the walk start and the exemption on the same commit by construction.
RULE_BASELINE="$BASELINE_FRAME"
# Each read with its own status: an empty answer is "no adoption
# point", handled below by refusing the exemption; a failed walk is not that
# answer and refuses by name.
_rb_adds=""
if [[ -z "$RULE_BASELINE" ]]; then
  audit_git _rb_adds "the history for the commit that introduced .claude/sdd.json" log --no-show-signature --no-color --root --diff-filter=A --format=%H ${CONFIG_FROM:+"$CONFIG_FROM"} -- .claude/sdd.json
  RULE_BASELINE="$(tail -n1 <<< "$_rb_adds")"
fi
if [[ -z "$RULE_BASELINE" ]]; then
  audit_git _rb_adds "the history for the commit that introduced .githooks/setlist-hook-lib.sh" log --no-show-signature --no-color --root --diff-filter=A --format=%H ${CONFIG_FROM:+"$CONFIG_FROM"} -- .githooks/setlist-hook-lib.sh
  RULE_BASELINE="$(tail -n1 <<< "$_rb_adds")"
fi

# post_baseline <commit> -> 0 when the commit is at or after the instance
# adopted the rules, so the pre-rule exemption does not apply to it.
# An ancestry test answers 0 or 1; any other status is a failed call,
# which would otherwise read as "no" and grant the pre-rule exemption.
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

# in_established_history <commit> -> 0 when the commit belongs to the history
# the stamp sits in, which is what makes a PARENTLESS commit belong to this repository as its
# own root rather than one injected over the trunk.
#
# Note the direction: post_baseline asks whether the BASELINE is an ancestor of
# the commit (is this newer than the rules), and this asks the reverse (is this
# older than, or is, the stamp). An injected orphan answers no to BOTH, because
# it shares no history with the baseline in either direction, and that is
# precisely what distinguishes it from the root.
#
# No baseline means no exemption, the same fail-CLOSED choice post_baseline
# documents: the fail-open direction is the finding.
in_established_history() {
  [[ -n "$RULE_BASELINE" ]] || return 1
  audit_is_ancestor "$1" "$RULE_BASELINE"
}

# WHAT A REFUSAL MAY SAY ABOUT WHEN.
# post_baseline answers "after the rules" in two cases: the commit descends from
# the adoption point, or no adoption point exists in this history at all (the
# fail-closed direction for the exemption). Only the first is "made after this
# instance adopted the rules"; the second is what observe mode reads, a history
# that never adopted, and a sentence about adopting is false of it. One rule for
# the two refusals that carry the clause, the unspecced merge and the octopus.
adoption_clause() { # adoption_clause -> the clause a post-baseline refusal carries
  if [[ -n "$RULE_BASELINE" ]]; then
    printf ', made after this instance adopted the rules'
  else
    printf ', in a history that records no adoption point, so it is read as made under the rules'
  fi
}

VIOLATIONS=0
AUDITED=0
# A report line printed while a commit is judged marks the commit as one the record never holds:
# a recorded commit replays no text, so only a commit that printed nothing may be recorded.
AUDIT_SAID=0
audit_said() { AUDIT_SAID=1; printf "$@"; } # audit_said <printf arguments>: a report line, the commit marked
CLEAN=0
CHORES=0

# THE READERS THESE ARMS SHARE WITH THE HOOKS are the ones in the library, sourced at the top: the
# qa-pass-1 verdict (SLH_QA_PASS1_AWK), the close-review block and the version comparison
# (SLH_CLOSE_REVIEW_AWK, SLH_VERSION_AT_LEAST_AWK), the template-fence and live-text readers,
# and the seven SLH_RECORD_*_JQ readers of the status record. Where a tree carries
# .claude/status.json, inventory, chore and close facts are read from the record and the frozen
# page readers DO NOT RUN for it; where it is absent, the page path is what shipped before the
# record existed (the pre-record differential in the suite proves that). PRESENT AND MALFORMED
# IS A VIOLATION, never a pass and never a fallback to the page readers. The audit refuses per
# COMMIT, so a range whose early commits predate the record is judged page-wise there and
# record-wise from the adoption commit on. The library carries the grammar of each reader.
#
# The diagram half readers are in the library too. The ARMS that
# consume them are NOT shared: the hook refuses through slh_refuse, the audit accumulates a
# MISSING token and prints a VIOLATION line, two outputs of the same question by design.
# A READER THAT COULD NOT RUN HAS NOT READ, and an empty awk program reads every
# document as empty, which would make every diagram claim below pass in silence.
# The guard costs one test and removes the whole class.
if [[ -z "$SLH_TEMPLATE_FENCE_AWK" ]]; then
  die "[SLH-AUDIT-LIBRARY] the template-fence reader is empty, so no Closing report can be read and no diagram claim can be checked. Refusing rather than reporting clean. Next: run /setlist:upgrade in this worktree to reinstall the trunk audit, then run it again."
fi


# THE ARMS OF THE AUDIT ITSELF over the shared readers above. One function, called from
# both routes, because the single-parent route and the merge route ask the same
# question of different commits, and two copies would let the audit
# close-condition set drift to a strict SUBSET of the hook set.
#
# THE SWITCH IS THE FIRST PARENT TREE, which is what
# makes this readable backwards at all: history from before docs/diagrams/
# existed has an unarmed first parent and is never judged, and the adoption
# commit itself is judged by the tree it started from rather than the one it
# created. An audit that armed on the tree of the commit itself would condemn the
# baseline chore the moment it walked past it, which is the retroactive shape
# this file guards against.
# THE ARMS RUN IN THE CALLING SHELL: each sets its tokens in a variable
# rather than printing them into a command substitution, so a read that fails
# inside one refuses by name and stops the audit, where an exit inside $(...)
# would leave only the subshell.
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
  # NUL-delimited and handed on one per line, as the commit hook slh_staged_files reads them
  #: without -z a non-ASCII diagram name arrived
  # quoted, missed under "no impact" and unmatchable under "updated (...)".
  audit_changed "the files changed between %n and %n" "$base" "$rev" "$base" "$rev"
  # One name a line for the line readers below, so a newline or carriage return inside a name is a ? here:
  # the name stays whole in the diagram-undeclared token.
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

# The node evidence, per commit rather than per spec, for the reason the library
# gives at its own call site: both readers read the whole diagram surface.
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
      # A path outside the repository is not verified (the library slh_diagram_outside).
      if slh_diagram_outside "$label"; then outside=$((outside+1)); continue; fi
      __adn=0; slh_diagram_path_exists "$INSTANCE" "$rev" "$label" || __adn=$?
      [[ "$__adn" -ne 2 ]] || audit_git_refuse "whether the drawn path %n exists at %n" "$label" "$rev" "failed" ls-tree -r -z --name-only "$rev" -- "$label"
      [[ "$__adn" -ne 0 ]] || continue
      if [ "$sp" != "-" ] && grep -qw "$sp" <<< "$closing"; then
        out="$out diagram-stale-node($(slh_bound name "$f:$label"))"
      else
        slh_line "%n draws a %t %n whose path does not exist at this commit; an EARLIER spec drew it, so it is reported and not counted. Redraw it in a close that names the file, or retire it with a note." "$f" "$kind" "$label"
        audit_said 'REPORT   %s  [SLH-DIAGRAM-STALE-NODE] %s\n' "$SHORT" "$SLH_LINE" >&2
      fi
    done <<EOF
$(printf '%s\n' "$blob" | awk "$SLH_DIAGRAM_NODE_AWK")
EOF
  done
  # A skip is PRINTED. The count alone here rather than the ids, because the
  # audit walks many commits and the hook already names them one close at a time.
  [ "$skipped" -eq 0 ] || audit_said 'REPORT   %s  [SLH-DIAGRAM-NODE-SKIPPED] %s drawn name(s) at this commit (nodes, subgraph ids, subgraph titles) are not path-shaped, so their existence was NOT verified.\n' "$SHORT" "$skipped" >&2
  [ "$outside" -eq 0 ] || audit_said 'REPORT   %s  [SLH-DIAGRAM-NODE-SKIPPED] %s drawn name(s) at this commit name a path outside the repository (an absolute path, or one that climbs above its root), so their existence was NOT verified.\n' "$SHORT" "$outside" >&2
  AUDIT_DNODE="$out"
  return 0
}




# THE OWNERSHIP FACT is read by the library SLH_OWNS_AWK: `Owns:`
# lines inside the hashed range of the spec, one verbatim path each, and any line outside the
# grammar a "!" token the consumer refuses on (SLH-OWNS-MALFORMED).


# THE CODEOWNERS BRIDGE AT THE AUDIT. For a declaring close landing on the trunk, the
# owners of each declared file (the LAST matching pattern of the repository
# CODEOWNERS, read at the commit under audit) must include the closer, and the
# closer at THIS layer is the closing commit author EMAIL, the one identity a
# local audit can read. So: an email owner that does not match REFUSES
# (SLH-OWNS-CODEOWNERS); owners that are handles or teams cannot be resolved
# here and are REPORTED (SLH-OWNS-CODEOWNERS-UNRESOLVED), never refused, because
# refusing on an identity this layer cannot read is a false denial by
# construction; the forge check resolves them against
# the forge. A file this reader cannot parse refuses by name
# (SLH-CODEOWNERS-UNREADABLE) when a declaring close is being judged, and is
# never consulted otherwise. The grammar is the library SLH_CODEOWNERS_AWK.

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
      slh_line "%n is declared by this close and %t assigns it to %n, which this audit cannot resolve against %n (an email); the forge check resolves handles and teams against the forge. Reported, not refused." "$f" "$path" "${unresolved# }" "${ident:-an unreadable author}"
      audit_said 'report    %s  [SLH-OWNS-CODEOWNERS-UNRESOLVED] %s\n' "$SHORT" "$SLH_LINE"
      continue
    fi
    audit_violation_line "SLH-OWNS-CODEOWNERS" "%n is declared by this close and %t assigns it to %n, which does not include %n. A close may declare only files its closer owns under the repository's own ownership file, and the ownership file changes only through its own review. Next: ask one of %n to make this close." "$f" "$path" "$owners" "${ident:-an unreadable author}" "$owners"
  done <<EOF
$list
EOF
  [[ "$VIOLATIONS" -eq "$before" ]]
}

# A RULE IS DATED BY THE RELEASE THAT INTRODUCED IT.
# The audit re-walks the whole post-baseline history at every push, so a question added in
# 2.11.0 and asked of history made under 2.6.0 to 2.10.0 would condemn (or report on, at
# every push, with no remedy) work that was compliant when it was made; post_baseline dates
# a rule by the ADOPTION of the instance, which is the wrong date for a rule added later. So an
# arm introduced in 2.11.0 is in force for a merge only when the OWN tree of the merge stamps
# `plugin.version` 2.11.0 or later in .claude/sdd.json (the upgrade refresh moves the
# key, so the first close after an upgrade carries it). Older, absent or unreadable: not in
# force, the direction of the pre-rule exemption, stated rather than hidden.
RIF_ASKED=""; RIF_RC=1  # the last answer: both arms ask it of the same merge in turn
rule_in_force() { # rule_in_force <commit> <major.minor> -> 0 when the sdd.json of the commit itself stamps that version or later
  # the slh_rule_in_force test on the judged commit tree, not the index; a failed read exits 2 here, and the answer is kept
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

# A STAMP NEVER GOES DOWN UNNOTICED. The dated
# rules above read the OWN stamp of a commit, so a commit that wrote plugin.version lower than its
# parent stamp would switch every dated arm off for itself: an octopus with its stamp written to 2.10.0
# would read clean. This comparison is NOT dated (a rule dated by the stamp it reads is the hole
# itself): a commit any of whose parents carries a readable stamp its own stamp is lower than,
# or absent or unreadable under, went down. EVERY PARENT: a branch forked before the
# upgrade that merged the upgraded trunk as its SECOND parent, kept its older stamp, and pushed as
# the trunk would take the trunk stamp down with no commit lower than its first parent. A parent with no readable stamp is not compared, the pre-rule
# exemption direction. Major, minor and patch compared as numbers. Readable is the
# one grammar of the library (SLH_VERSION_RE): "2.16 " or 2.16-0 under a
# readable parent went down, and a stamp carrying a control character is unreadable before awk is
# asked (slh_stamp_version). an awk exit other than 0 and 1 is never an answer: it refuses by name.
# The control characters a file name may not carry (SLH_CTRL_CHARS) and the version
# comparison (SLH_VERSION_DOWN_AWK) are in the library.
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

# THE CLOSE REVIEW: the close-review block read with the one reader of the library
# (SLH_CLOSE_REVIEW_AWK above), at the four places this audit judges a close: the linear arm
# record and page paths, and the two landings of the merge arm beside codeowners_arm and
# audit_owns_overlap. A fast-forward or a forge-button close fires no merge hook, so the linear
# arm is the only reader it meets, which is why the linear arm reads the block too.
# Each read is dated by rule_in_force on the plugin.version of the close itself, so an upgrade
# never condemns a close made before the review existed; each refusal carries the code of the gate.
# A SKIP-DOCS-ONLY block is accepted only where the close brings no role-path change: the role
# paths decide the skip, never the reviewer.
# THE TREE THE GATE READ. The close gate reads
# the block from the index, and at a merge the index IS the merge commit. Read from the
# merged parent copy, one close would be judged two ways: a block written in the merge
# resolution would pass the gate and be refused at push, and a FAIL written over the branch PASS
# would reach the trunk reading clean. So at a merge the block is read from the tree of the merge
# commit itself, the question pre-commit asked, as merge_completion_may_read_commit does for the
# record; the linear arm reads the tree of the commit itself. The other readers of the merge arms
# keep the merged parent: only the close review reads the merge commit.
# An absent file yields empty text, which the reader answers "none", a refusal; a
# read git could not make refuses by name.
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
      audit_violation_line "SLH-CLOSE-REVIEW-SKIP-REFUSED" "spec %t reads SKIP-DOCS-ONLY in its close review, but its close brings a file under a declared role path. The skip is decided by the role paths, never by the reviewer: it covers a close that touches no role path. Next: run the full close review through /setlist:checkpoint and record its verdict." "$3" ;;
    fail)
      audit_violation_line "SLH-CLOSE-REVIEW-FAIL" "spec %t reached %t with a close review whose last round reads FAIL. After round 2 the decision is a person's, written as verdict: ACCEPTED-BY-HUMAN with the ids it accepts. Next: fix what the review found and run it again through /setlist:checkpoint (two rounds at most)." "$3" "$TRUNK" ;;
    *)
      audit_violation_line "SLH-NO-CLOSE-REVIEW" "spec %t reached %t without a usable close-review block in its Closing report (the reader said: %t). Next: run /setlist:checkpoint, which writes the close-review block, then close again." "$3" "$TRUNK" "${out:-nothing}" ;;
  esac
  return 1
}

# TWO SPECS IN FLIGHT THAT DECLARE ONE FILE. Disjoint `Owns:` sets let two specs proceed on two branches and close in turn. When
# the sets overlap, the SECOND close is the one whose branch never saw the change of the first close:
# its branch left the trunk before the first close landed. That is decidable from the history
# this audit already walks, with no other branch read: the close under audit is a two-parent
# merge C with the trunk side P1 and the branch P2, BASE is their merge base (computed by the
# merge arm), and the window is the first-parent commits of the trunk itself after BASE up to P1. Each
# window commit E closed the specs whose status is closed at E and not at E^1 (the record
# closed set where E carries .claude/status.json, the page CLOSED cell otherwise); each such
# spec `Owns:` set is read from its file AT E with the one ownership reader. A file in both
# sets refuses C by name, with the exact remedy: a catch-up merge of the trunk into the branch
# moves BASE past E, so the window no longer holds it and the same close is accepted. The first
# close is never refused (its window cannot hold the later one), nor is sequential work (a spec
# cut after E has BASE at or after E). NOT SEEN, and stated in the public text: a second close
# that is not a two-parent merge (squash, fast-forward: no branch point), and the `git pull`
# sync shape, which puts the earlier close on the SECOND parent of the pull merge, off the
# first-parent line. REFUSED ALTHOUGH COMPLIANT, and stated too: a
# branch that took the earlier spec by merging its BRANCH rather than the trunk keeps BASE
# before E; the remedy the message names still works. Dated by rule_in_force.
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
  # Every read below with its own status: a window git could not walk
  # would otherwise read as an empty window, which compares nothing.
  audit_git ov_t "the kind of object %n is" "$base" cat-file -t "$base"
  [[ "$ov_t" == "commit" ]] || return 0 # unrelated histories: the branch never left this trunk, so there is no window
  # NUL-delimited: a commit is an empty record followed by its id, which
  # no file name can be, and git puts one newline before the first name of each commit. Read with
  # --name-only and no -z, a file named "@zzz" was taken for a commit id.
  audit_git_z "the trunk's first-parent commits after %n up to %n" "$base" "$p1" -c log.diffMerges=first-parent log --ignore-submodules=none --no-show-signature --no-color --first-parent -m --name-only -z --no-renames --format='%x00%H' "$p1" "^$base"
  ov_window="$(ov_window_commits)"
  while IFS= read -r e; do
    [[ -n "$e" ]] || continue
    # What E closed and declared is a fact about E alone, read once per audit: windows of
    # branches in flight together overlap, and each would read the same commits again.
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
        # The page: a close flips its row, so the candidates are the rows E changed, each
        # confirmed CLOSED at E and not at E^1 by the one cell reader of the page.
        # Each copy read through the live-text rule, as every page read here is: a row quoted
        # in a fence or a comment is not a close.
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
  # Only the window commits that changed the record or the page can have closed anything, and
  # git names them in ONE read, each commit diffed against its FIRST parent (`-m` with
  # --first-parent): measured, a branch that lived through 200 trunk commits paid 20 s at every
  # push reading every one. NOT a pathspec: the git path-limited walk drops a
  # merge that is TREESAME to its second parent, which is exactly a --no-ff close of a branch
  # the trunk had not moved past (measured, control h read accepted under it).
  done <<< "$ov_window"
  [[ "$VIOLATIONS" -eq "$before" ]]
}

# THE EVIL-EDIT ARM, REPORT-ONLY. The injected-file
# check below reads the ADDED files of a merge itself; an EDIT to a file both parents carry answered
# no to it by construction. git 2.38 and later can compute the clean merge of two parents
# without a worktree (`git merge-tree --write-tree`), and the tree of a merge commit differs from
# that clean merge in exactly two ways: inside the files that CONFLICTED (a hand resolution,
# which is the business of every real merge) and outside them (an edit the merge made that no
# parent asked for). This names every file of the second kind, every file and not role paths
# only, as a `report` line under [SLH-MERGE-EDIT-OUTSIDE-CONFLICT]; it adds no violation and
# never moves the exit status: a refusing arm needs a release of measurement first. Below git
# 2.38 it is skipped BY NAME, once per audit. A merge it cannot compute is reported by name
# and the audit goes on. merge-tree WRITES the clean tree objects; they go to a private
# object directory with the object store of the instance as an alternate, removed at exit, so the audit
# writes nothing into the repository it reads (decision 4).
# THE ATTRIBUTES COME FROM THE COMMITS. Run in the instance, merge-tree read
# attributes from outside the commits too: an untracked or staged .gitattributes, info/attributes and
# core.attributesFile, so a merge=union written there made a conflicting merge read clean and the hand
# resolution read as an edit outside the conflicts. From git 2.43 the call runs in a private bare GIT_DIR
# made with no template (no index, no working tree, no info/attributes), with the system and global
# attribute files off and the attributes read from the merge first parent tree (git --attr-source, new in
# 2.41; merge-tree crashed with it before 2.43, per the git release notes). On git 2.38 to 2.42 the call
# keeps the spelling it had, which still reads those files; that boundary is stated in the limitations.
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
      slh_line "skipped: %t is older than 2.38, which has no %t, so no merge on %n was compared with the clean merge of its parents. Reported, not refused." "${gv:-an unreadable git version}" '`git merge-tree --write-tree`' "$TRUNK"
      audit_said 'report    [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$SLH_LINE"
    fi
  fi
  # A merge the arm did not compare is never recorded clean: marked as one that printed a line.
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
      slh_line "skipped: no private object directory for the clean merges (check TMPDIR), so no merge on %n was compared. Reported, not refused." "$TRUNK"
      audit_said 'report    [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$SLH_LINE"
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
    audit_said 'report    %s  [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] git could not compute the clean merge of this merge'"'"'s parents, so its tree was not compared. Reported, not refused.\n' "$short"
    return 0
  fi
  for f in "${SLH_Z[@]:1}"; do conflicted="$conflicted$f"$'\n'; done # one name each, never re-split
  # THE FILES THE MERGE CHANGED, read with the status git returns: read through a process
  # substitution whose status nobody read, a failed diff counted no file, the arm returned in silence and the
  # record stored the merge clean. A list git could not produce is reported by name, so the merge is said.
  if ! GIT_OBJECT_DIRECTORY="$MT_OBJDIR" GIT_ALTERNATE_OBJECT_DIRECTORIES="$MT_REALOBJ${GIT_ALTERNATE_OBJECT_DIRECTORIES:+:$GIT_ALTERNATE_OBJECT_DIRECTORIES}" \
    slh_changed "$INSTANCE" "$tree" "$c"; then
    audit_said 'report    %s  [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] git could not list the files this merge changed against the clean merge of its parents, so its tree was not compared. Reported, not refused.\n' "$short"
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
  slh_line "this merge differs from the clean merge of its parents in %t file(s) outside the files that conflicted: %t. A conflict resolution changes only conflicted files, so each of these is an edit the merge itself made; review it at the forge. Reported, not refused." "$n" "$shown"
  audit_said 'report    %s  [SLH-MERGE-EDIT-OUTSIDE-CONFLICT] %s\n' "$short" "$SLH_LINE"
}

# Presence from the tree and the text with its status: a record git
# could not read would otherwise read as empty, which record_verdict calls malformed, a
# refusal for a false reason. audit_record sets a var in the calling shell, so its
# refusal is the exit of the audit itself.
record_present_at() { audit_present "$1" .claude/status.json; }
audit_record() { # audit_record <var> <rev>: the record text, empty when absent; a failed read refuses
  audit_file "$1" "$2" .claude/status.json
}

# THE COMPLETION OF THE MERGE COMMIT ITSELF.
#
# pre-merge-commit refuses a merge that records no completion and its message
# says to add the line "in this same commit"; git then says to complete the
# merge with `git commit`, which fires pre-commit, whose merge-completion
# verification reads the INDEX and accepts. That index becomes the MERGE COMMIT.
# An arm that read only the merged PARENT would accept that commit at
# commit time and refuse it at push, on the route the refusal text itself
# prescribes.
#
# So when the merged parent answers the completion question with nothing, the
# question is asked of the merge commit against the trunk side, which is exactly
# what pre-commit asked of the index. TWO PARENTS ONLY: crediting one record
# written on a merge commit to SEVERAL merged parents would re-open a
# laundering route (`git merge spec/0001-ok sneaky`), and the
# refused-then-completed case is the ordinary two-parent one.
#
# It widens WHERE a completion may be written and nothing else: a merge with the
# completion on neither side is refused, and the suite pins
# both controls beside the flipped case.
merge_completion_may_read_commit() { # merge_completion_may_read_commit -> 0 for a two-parent merge
  [[ "$NPAR" -eq 2 ]]
}
# ONE TOKEN OUT, the calling convention of the attestation verifier: the caller
# refuses anything that is not exactly "ok", so an empty result, a crashed jq
# or a truncated read refuses BY CONSTRUCTION. The jq exit status is carried.
record_verdict() { printf '%s' "$1" | jq -r "$SLH_RECORD_CHECK_JQ" 2>/dev/null || printf 'malformed'; }

# THE COMMIT LIST, read whole and for its status BEFORE any commit is judged
#: a walk git could not finish would otherwise read as fewer commits, and an
# empty one as "nothing to audit yet" at exit 0.
audit_git AUDIT_LIST "the commits on %n after the baseline" "$TRUNK" rev-list --first-parent "$SINCE..$AUDIT_REV"
# AN EMPTY LIST IS CHECKED AGAINST ANCESTRY: the
# range is empty only when the tip is the baseline or behind it. A list that came back empty
# for a tip the baseline does not reach is an answer git did not finish (a child whose status
# was lost reads as success), so it refuses by the same code as a failed call.
# The list is empty when no byte of it is outside the space class, asked by one glob: the
# substitution this asked it with costs bash 3.2 time that grows faster than the square of the list.
if [[ "$AUDIT_LIST" != *[![:space:]]* ]] && ! audit_is_ancestor "$AUDIT_REV" "$SINCE"; then
  audit_git_refuse "the commits on %n after the baseline" "$TRUNK" "answered no commits, though the tip is not an ancestor of the baseline," rev-list --first-parent "$SINCE..$AUDIT_REV"
fi
# THE RECORD OF COMMITS AUDITED CLEAN, read and written only under --record, which only
# pre-push passes. It lives in the common git directory of the instance, so worktrees share it, and holds one
# line per commit this clone judged clean while printing nothing: the KEY it was judged under, the full commit
# id and the bucket. The key is a digest of every input a clean verdict reads beyond the commit objects: the
# audit and the library bytes, the tools by their bytes, the bash and git versions, the trunk, the roles with
# each fold, the rule baseline, and the diff and merge configuration. A commit a line names under the current
# key is counted clean and not judged; every other commit is judged, and a clean one that printed nothing is
# appended at once, so a killed walk keeps what it judged. A line under another key names nothing; when the
# file carries any, the lines of the current key are copied to a new file beside it and renamed over it, so the
# file holds the current key and what other keys appended since. A record that is absent, unreadable, malformed,
# of another key or unwritable changes nothing but the cost: every commit is judged. Deleting the file is the
# reset. A key input that could not be read leaves the record unused, and so does a git without merge-tree
# --write-tree, which prints a line once per walk.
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
    # Every input checked, or no key: the two digests as two full object ids (the script by its own absolute
    # path, so the caller directory does not matter), one cksum line per tool named, each tool found.
    _rk_ok=1; _rk_tools=(); _rk_n=0
    # The FILE each name runs, by type -P: where jq writes CRLF the hook library defines jq as a function
    # adding -b, and command -v names that function, not a file.
    for _rk_t in awk sed grep tr cut wc head tail sort jq git; do
      _rk_p="$(type -P "$_rk_t" 2>/dev/null || true)" # fail-open-ok: a tool not found leaves the record unused
      [[ "$_rk_p" == /* ]] || _rk_ok=0
      _rk_tools+=("$_rk_p"); _rk_n=$((_rk_n + 1))
    done
    _rk_bytes="$(git -C "$INSTANCE" hash-object --no-filters -- "$SLH_AUDIT_HERE/${BASH_SOURCE[0]##*/}" "$SLH_AUDIT_LIB" 2>/dev/null || true)" # fail-open-ok: checked on the next line
    [[ "$_rk_bytes" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$'\n'[0-9a-f]{40}([0-9a-f]{24})?$ ]] || _rk_ok=0
    _rk_sums=""; [[ "$_rk_ok" -eq 0 ]] || _rk_sums="$(cksum "${_rk_tools[@]}" 2>/dev/null || true)" # fail-open-ok: counted on the next line
    [[ "$(printf '%s\n' "$_rk_sums" | awk 'NF >= 3 { n++ } END { print n + 0 }')" -eq "$_rk_n" ]] || _rk_ok=0
    # The diff and merge settings, read with the status git returns: exit 1 is the answer of no such
    # setting; any other status is a read that failed, and a key built from it would describe no configuration.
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
    # ONE PASS joins the commit list with the record: the commits it does not name, in walk order, then the
    # count it does and the count of lines under another key. A line names a commit only when it reads the
    # current key, a full id of the length the list carries and the bucket, whole; any other line, a torn
    # last line included, names nothing.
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
    # Written by appending only; a file carrying lines of another key is rewritten as a new file holding the
    # current key lines and renamed over the old one, so no line is rewritten in place. A write that fails
    # leaves the walk as it is and records nothing.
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
  _rk_note="$BASELINE_NOTE"
  [[ "$AUDIT_REPLAYED" -eq 0 ]] || _rk_note="$_rk_note ($AUDIT_REPLAYED replayed from this clone's record)"
  slh_line "  since: %t (%t)%t" "$AUDIT_SINCE_SHORT" "$AUDIT_SINCE_SUBJ" "$_rk_note"
  printf '%s\n\n' "$SLH_LINE"
  [[ -z "$AUDIT_F4_LINE" ]] || printf 'report    [SLH-BASELINE-UNWALKED] %s\n\n' "$AUDIT_F4_LINE"
fi
# THE LINEAR ARM: a commit with one parent, or none. Its working variables are
# the walk_linear locals, handed to its helpers by the bash dynamic scope, so none outlives the commit.
# lin_record_read: which specs and chores this commit newly closes, read from the status record
# where the commit carries one (LIN_STRUCTURED, LIN_NEWLY, LIN_CHORE_NEW); a malformed record is a
# VIOLATION here and leaves LIN_STRUCTURED set, so no page reader runs for it.
lin_record_read() { # lin_record_read: reads the record pair of this commit and its first parent
  if [[ -n "$P1" ]] && record_present_at "$C"; then
    # THE RECORD DECIDES. The tree of the commit itself carries the status
    # record, so which specs this commit newly closes is a diff of two jq
    # queries, and the close facts are the tokens checkpoint wrote, not a
    # parse of the rendered markdown of the spec.
    LIN_STRUCTURED=1
    audit_record LIN_REC_C "$C"
    if [[ "$(record_verdict "$LIN_REC_C")" != "ok" ]]; then
      audit_violation "SLH-RECORD-MALFORMED" ".claude/status.json at this commit is not a well-formed status record, so no close or chore fact can be read from it. Nothing falls back to the page readers. Only /setlist:checkpoint writes this file. Next: fix .claude/status.json to the shape in Part 3 of the edition, then make this commit again."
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
          # Chores newly done in the record of this commit: the
          # same before-and-after rule as the specs, and the declared set is
          # chores.<id>.files, gathered below into the same per-file
          # question. Exempting the COMMIT on the presence of the archive
          # line would widen the exemption; per-file coverage against the
          # declared files of the chore cannot.
          LIN_C_DONE="$(printf '%s' "$LIN_REC_C" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)"   # fail-open-ok: an empty done set flips no chore and grants nothing
          LIN_P1_DONE="$(printf '%s' "$LIN_REC_P1" | jq -r "$SLH_RECORD_DONE_JQ" 2>/dev/null || true)" # fail-open-ok: as above, empty grants nothing
          for LIN_CN in $LIN_C_DONE; do
            audit_in_lines "$LIN_CN" "$LIN_P1_DONE" && continue
            LIN_CHORE_NEW="$LIN_CHORE_NEW $LIN_CN"
          done
        fi
      fi
    fi
    # THE ADOPTION COMMIT CLOSES NOTHING: a record present here and absent at
    # the parent is the instance opting in, and entries arriving already
    # closed are transcription. Demanding close facts of them would refuse
    # every opt-in whose history predates the record; granting the exemption
    # would let an adoption commit buy what a close must earn. LIN_NEWLY
    # stays empty: nothing demanded, nothing granted.
  fi
}
# lin_record_close_one: one spec this commit newly closes in its record (LIN_NUM): its file, its close
# facts, its diagram claims, its close review and its Owns: declaration. A refusal is a VIOLATION
# and the turn of the spec ends there, as each `continue` of the loop did; a compliant close sets
# LIN_CLOSED_OK or adds its declared files to LIN_OWNS_LIST for the per-file arm.
lin_record_close_one() { # lin_record_close_one: judges the close of spec $LIN_NUM read from the record
  # The spec file by the audit_spec_hits rule: the exact number, a hyphen, a count; names as they are.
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
  # THE CLOSE FACTS ARE THE RECORD TOKENS: qa_pass_1 and diagram,
  # written by checkpoint at the close. The prose Closing report of the spec
  # stays a human artifact this arm does not parse; running the page
  # checks here too would be two readers per fact, which the
  # record exists to end.
  LIN_FACTS="$(printf '%s' "$LIN_REC_C" | jq -r --arg num "$LIN_NUM" "$SLH_RECORD_FACTS_JQ" 2>/dev/null || printf 'jq-failed')"
  if [[ "$LIN_FACTS" != "ok" ]]; then
    audit_violation "SLH-RECORD-NO-CLOSE" "spec %t is newly closed in .claude/status.json without its close facts (status closed, qa_pass_1 ok, diagram updated or no-impact; the reader said: %t). Next: run the close through /setlist:checkpoint, which writes these facts." "$LIN_NUM" "${LIN_FACTS:-nothing at all}"
    return 0
  fi
  # THE DIAGRAM ARMS RUN HERE TOO.
  #
  # On the absence path alone they would never run on an instance that
  # closes through /setlist:checkpoint, which writes .claude/status.json:
  # the field would never be compared to the diff and no drawn node
  # resolved, so every close route that fires no merge hook (a fast-forward,
  # a --squash, a cherry-pick, the forge merge button) would carry an
  # unbacked diagram claim to the remote while this audit printed clean.
  #
  # THIS IS NOT THE SECOND READER THE RECORD EXISTS TO END. The
  # record carries the diagram ANSWER token and deliberately not the file
  # list, because a new key would make every 2.6.1 clone in the same
  # repository refuse ordinary commits. So the claim-versus-diff question
  # has no reader on the structured path at all, and these two arms are
  # its only one rather than a duplicate of those in the record.
  audit_file LIN_SPEC_RAW "$C" "$LIN_FILE"
  LIN_DIAG_TEXT="$(awk "$SLH_TEMPLATE_FENCE_AWK" <<< "$LIN_SPEC_RAW")"
  audit_diagram_tokens "$P1" "$C" "$LIN_DIAG_TEXT"; audit_diagram_nodes "$P1" "$C" "$LIN_NUM"
  LIN_DMISS="$AUDIT_DTOK$AUDIT_DNODE"
  if [[ -n "$LIN_DMISS" ]]; then
    audit_violation "SLH-CLOSE-INCOMPLETE" "spec %t was marked CLOSED without:%t. Next: complete what is listed through /setlist:checkpoint, then close again." "$LIN_NUM" "$LIN_DMISS"
    return 0
  fi
  # THE CLOSE REVIEW on the record path of the linear route: the block lives in
  # the Closing report on both paths, as the diagram field does.
  if ! audit_close_review "$C" "$LIN_DIAG_TEXT" "$LIN_NUM" "$P1"; then
    audit_subject
    return 0
  fi
  # A COMPLIANT CLOSE, ON A COMMIT WITH FEWER THAN TWO PARENTS,
  # established by the record. WHAT IT EXEMPTS is the ownership
  # question: a spec that DECLARES its files gets
  # per-file coverage instead of the whole-commit exemption; a spec
  # declaring NOTHING keeps the whole-commit exemption, the only
  # answer that does not refuse a compliant legacy squash close. A
  # declaration outside the grammar refuses at this arm, because a
  # declared set you cannot enumerate is an exemption wearing a
  # declaration.
  LIN_OWNS_OUT="$(awk "$SLH_OWNS_AWK" <<< "$LIN_SPEC_RAW")"
  # THE LITE TIER CAP: the reader appends the token
  # when a `Tier: lite` spec declares more than five files; refused here
  # as at the hooks, then stripped so the declared set is still judged.
  if grep -q '^!lite-oversized$' <<< "$LIN_OWNS_OUT"; then
    audit_violation "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist:checkpoint also clears it. Next: drop the Tier: lite line through /setlist:checkpoint, so the spec is judged as a full spec." "$LIN_NUM"
    LIN_OWNS_OUT="$(printf '%s\n' "$LIN_OWNS_OUT" | grep -v '^!lite-oversized$')"
  fi
  if grep -q '^!' <<< "$LIN_OWNS_OUT"; then
    audit_violation "SLH-OWNS-MALFORMED" "spec %t declares ownership outside the grammar (a glob, a directory, a quoted or empty path, or an Owns: line below the Closing report heading). One verbatim repo-relative file per \"Owns: \" line, at column 0, inside the hashed range. \
The range ends at the first line reading \"## Closing report\" outside a fenced block, the cut attestation signs: a quoted heading outside a fence ABOVE your declaration ends the range early, and the fix is one edit (fence the quote, move the declaration above it, or drop the quoted heading line). \
A declared set that cannot be enumerated is an exemption wearing a declaration, so this close exempts nothing until it is fixed. Next: fix the Owns: lines of spec %t through /setlist:checkpoint." "$LIN_NUM" "$LIN_NUM"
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
# lin_page_close_one: one spec whose specs/STATUS.md row this commit flips to CLOSED (LIN_NUM), read
# from the page where the commit carries no record: its file, its Closing report, its QA verdict,
# its diagram field and claims, its close review. LIN_CLOSED_OK is set by a compliant close.
lin_page_close_one() { # lin_page_close_one: judges the close of spec $LIN_NUM read from the page
  # The spec file by the audit_spec_hits rule: the exact number, a hyphen, a count; names as they are.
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
  # A FENCED EXAMPLE IS NOT A CLOSING REPORT, here too (2026-08 consolidation).
  # This arm read LIN_TEXT raw while the merge arm below stripped SPEC_TEXT
  # through SLH_TEMPLATE_FENCE_AWK first: a spec whose Closing report existed
  # only inside a quoted ```markdown example satisfied the heading grep in
  # THIS arm alone. Stripped once, exactly as the merge arm does, so a
  # docs-only or fast-forward close is judged by the same reading as a
  # merge close.
  LIN_TEXT="$(printf '%s\n' "$LIN_TEXT" | awk "$SLH_TEMPLATE_FENCE_AWK")"
  LIN_MISS=""
  grep -qE $'^ {0,3}#{1,6}[ \t]+Closing report' <<< "$LIN_TEXT" || LIN_MISS="$LIN_MISS no-closing-report"
  [[ "$(printf '%s\n' "$LIN_TEXT" | awk "$SLH_QA_PASS1_AWK")" == "ok" ]] || LIN_MISS="$LIN_MISS no-qa-verdict"
  LIN_DIAG="$(printf '%s\n' "$LIN_TEXT" | awk "$SLH_LIVE_TEXT_AWK" | grep -E '^[-*+>[:space:]]*Architecture diagram:' | awk 'NR == 1')" # fail-open-ok: empty is the missing field, tested next
  LIN_ANS="$(printf '%s' "$LIN_DIAG" | sed -e 's/^[-*+>[:space:]]*Architecture diagram:[[:space:]]*//')"
  # PLACEHOLDER SHAPE, NOT THE CHARACTER "<". Matching the character would
  # refuse `updated in this commit (added <auth> box)`. Same rule, same
  # direction, same reasoning as the merge arm DIAG_ANSWER.
  LIN_ANS="$(printf '%s' "$LIN_ANS" | sed 's/<[^>]*>//g')"
  # THE ARMED FORM IS AN ANSWER TOO, and only when armed,
  # for the reason the library states at its own copy: widening the reader
  # on an unarmed instance would change what it accepts, which the
  # absence differential forbids.
  LIN_ARMED=0; audit_diagram_armed "$P1" && LIN_ARMED=1
  if [[ -z "$LIN_DIAG" ]]; then LIN_MISS="$LIN_MISS no-diagram-field"
  elif ! grep -qE '^(updated in this commit|no impact)([^A-Za-z]|$)' <<< "$(printf '%s' "$LIN_ANS" | sed 's/^[[:space:]]*//')" \
       && ! { [[ "$LIN_ARMED" == "1" ]] && grep -qE '^updated[[:space:]]*\(' <<< "$(printf '%s' "$LIN_ANS" | sed 's/^[[:space:]]*//')"; }; then LIN_MISS="$LIN_MISS diagram-unanswered"; fi
  # THE FIELD AGAINST THE DIFF, AND THE NODES AGAINST THE TREE.
  audit_diagram_tokens "$P1" "$C" "$LIN_TEXT"; LIN_MISS="$LIN_MISS$AUDIT_DTOK"
  audit_diagram_nodes "$P1" "$C" "$LIN_NUM"; LIN_MISS="$LIN_MISS$AUDIT_DNODE"
  # THE CLOSE REVIEW on the page path of the linear route: its own line, with
  # the code of the gate; a close that fails it is not the compliant close below.
  LIN_CR_OK=1
  if ! audit_close_review "$C" "$LIN_TEXT" "$LIN_NUM" "$P1"; then
    audit_subject
    LIN_CR_OK=0
  fi
  if [[ -n "$LIN_MISS" ]]; then
    audit_violation "SLH-CLOSE-INCOMPLETE" "spec %t was marked CLOSED without:%t. Next: complete what is listed through /setlist:checkpoint, then close again." "$LIN_NUM" "$LIN_MISS"
  elif [[ "$LIN_CR_OK" == "1" ]]; then
    # A COMPLIANT CLOSE, ON A COMMIT WITH FEWER THAN TWO PARENTS.
    LIN_CLOSED_OK=1
  fi
}
# A PARENTLESS commit. A guard of `[[ -n "$P1" ]] && touches_role "$P1" "$C"`
# would fail for a commit with no first parent, fall through to CLEAN, and
# tally it as audited with its content examined by NOTHING: an orphan commit
# force-pushed over the trunk would read "1 clean, 0 violations" at exit 0,
# and the whole trunk would become one unreviewed file. That is the
# fail-open class this script exists to refuse, sitting in the one branch
# where the parent-diff predicate cannot be evaluated at all.
#
# THE TRAP, and why this is not simply "refuse parentless commits": every
# repository has a ROOT commit that is parentless too, and it is entirely ordinary
# for it to carry feature code. Shape cannot tell the two apart, because
# the attack has exactly the shape of the root. IDENTITY can: the real root is
# an ancestor of the commit that stamped this instance, and an injected
# orphan shares no history with the stamp whatsoever. That is the same
# "answer the question directly rather than by proxy" move that the
# RULE_BASELINE comment of this file already makes about the chore exemption.
#
# With no baseline the exemption is REFUSED rather than granted, matching
# post_baseline: an audit that cannot say where its own history starts
# cannot certify that a parentless commit belongs to it.
lin_parentless() { # lin_parentless: judges a commit with no parent at all, on its own tree
  if in_established_history "$C"; then
    CLEAN=$((CLEAN + 1))
  elif touches_role_tree "$C"; then
    audit_violation "SLH-PARENTLESS-COMMIT" "parentless commit carrying feature code offered as %t. Next: move this work onto a spec branch from the trunk and close it through /setlist:checkpoint." "$TRUNK"
    printf '          It has no parent to diff against, so it was judged on its own tree.\n'
    printf '          It shares no history with the commit that stamped this instance, so\n'
    printf '          it cannot have closed a spec and is not this trunk being advanced.\n'
  else
    CLEAN=$((CLEAN + 1))
  fi
}
# A direct commit on the trunk. Docs-only is the allowed case the whole
# loop exists to distinguish.
#
# A COMPLIANT FAST-FORWARD OR SQUASH CLOSE IS NOT "CODE COMMITTED DIRECTLY"
# (the two spellings are one shape). A `git merge --ff` of a linear
# spec branch creates no merge commit; a `git merge --squash` creates a
# commit with no second parent. Both therefore land role-path work on the
# trunk in a commit with fewer than two parents, pre-commit allows them, and
# calling them violations would refuse the push every time, with no way
# forward but rewriting history, for work that satisfied every close
# condition the framework asks for.
#
# KEYED ON THE PARENT COUNT, which is why one rule covers both. This arm is
# already the "fewer than two parents" arm, and the close verification above
# has already asked the real question of this exact commit: did a row flip to
# CLOSED, and does the spec carry its Closing report, its QA verdict and its
# diagram field. A commit that passed that is a close, whatever flag produced
# it. A rule keyed on the flag NAME would cover neither, since
# neither flag is visible in the history this script reads.
#
# The direction is narrow on purpose: LIN_CLOSED_OK is set only where the
# close verification found a flip AND found nothing missing. A commit that
# flips a row and fails a condition is still a violation, reported by that
# loop with the condition named; a commit that carries code and closes
# nothing is still "feature code committed directly".
# THE PER-FILE ARM, replacing the whole-commit exemption for
# a close that DECLARES and for a chore flip: for each role-path file in
# this commit, is it in the declared set read from the bytes IN THIS
# COMMIT? Every file covered: clean. Any file not covered: refused, the
# false-deny direction, with the two exits named. The attack
# fails on SHAPE: src/wip.txt of still-active spec 0004 is not in closing
# spec 0005 declared set, so the byte-identical commit that used to
# audit "1 clean, 0 violations" refuses. A true squash close passes
# on shape, its files declared at checkpoint commits during the build.
# A blockless close never reaches this arm (LIN_BLOCKLESS above), and a
# malformed declaration already refused and exempts nothing.
lin_per_file() { # lin_per_file: judges a declaring close file by file against its declared set and CODEOWNERS
  LIN_OWNS_VIOL=0
  audit_changed "the files %t brings" "$SHORT" "$P1" "$C" --diff-filter=d
  LIN_RFS=( ${AUDIT_Z[@]+"${AUDIT_Z[@]}"} )
  for LIN_RF in ${LIN_RFS[@]+"${LIN_RFS[@]}"}; do
    [[ -n "$LIN_RF" ]] || continue
    # A NAME CARRYING A CONTROL CHARACTER IS REFUSED BEFORE ANY COMPARISON:
    # `grep -qxF` reads a pattern holding a newline as two
    # patterns, so src/declared.js<LF>x matched the declared line src/declared.js.
    case "$LIN_RF" in
      *["$SLH_CTRL_CHARS"]*)
        audit_violation "SLH-PATH-CONTROL-CHAR" "%n carries a control character in its name (a newline, a tab, a carriage return or another byte below 0x20, or 0x7F), so it cannot be compared with a declared path line by line, and no declaration covers it. Next: rename the file without that character (git mv), then make this commit again." "$LIN_RF"
        LIN_OWNS_VIOL=1
        continue
        ;;
    esac
    touches_role_file "$LIN_RF" || continue
    # Declared paths match by EXACT bytes, never by fold or glob: a
    # case-variant of a declared path is a different string, reads as
    # undeclared, and refuses, which is the safe direction (the PD9 class).
    if ! grep -qxF -- "$LIN_RF" <<< "$LIN_OWNS_LIST"; then
      audit_violation "SLH-OWNS-UNDECLARED" "%n is a role-path file this close does not declare. A declaring close is audited file by file against its declared set, so a whole commit can no longer be exempted by one row flip. \
The other way out is the --no-ff merge route, whose arm asks the provenance question instead. Next: declare %n on the spec's Owns: line through /setlist:checkpoint (under attestation custody the spec is re-approved first), then close again." "$LIN_RF" "$LIN_RF"
      LIN_OWNS_VIOL=1
    fi
  done
  # --diff-filter=d: the arm asks what ARRIVES on the trunk,
  # and a deleted path arrives nowhere; without the filter the same
  # retirement would pass spelled `git mv` and refuse spelled `git rm`. The
  # merge arm provenance sibling already filters (--diff-filter=A below).
  # The declared set against the ownership file of the repository, on the
  # closing commit author email (the arm above has already read the declared files).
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
    # A sibling spec that closed well does not make a commit that already printed a
    # violation clean as well.
    [[ "$VIOLATIONS" -gt "$LIN_V0" ]] || CLEAN=$((CLEAN + 1))
  elif touches_role "$P1" "$C"; then
    audit_violation "SLH-DIRECT-COMMIT" "feature code committed directly to %t. Next: move this work onto a spec branch and close it through /setlist:checkpoint." "$TRUNK"
  else
    CLEAN=$((CLEAN + 1))
  fi
}
walk_linear() { # walk_linear: judges a commit with one parent or none; every exit is the commit decided
  local LIN_ANS LIN_ARMED LIN_BLOCKLESS LIN_CF LIN_CHORE_FLIP LIN_CHORE_NEW LIN_CLOSED_OK LIN_CN LIN_CR_OK LIN_C_CLOSED LIN_C_DONE LIN_DECLARING LIN_DIAG LIN_DIAG_TEXT LIN_DMISS LIN_FACTS LIN_FILE LIN_HITS LIN_MISS LIN_NEW LIN_NEWLY LIN_NUM LIN_OLD LIN_OWNS_LIST LIN_OWNS_OUT LIN_OWNS_SHAPE_BAD \
    LIN_OWNS_VIOL LIN_P1_CLOSED LIN_P1_DONE LIN_REC_C LIN_REC_P1 LIN_RF LIN_RFS LIN_SPEC_RAW LIN_STRUCTURED LIN_TEXT LIN_V0
  # CLOSE VERIFICATION BINDS TO THE EVENT, NOT TO THE MERGE SHAPE. A close
  # condition reachable only past the NPAR>=2 guard of the merged-parent loop
  # below would never check a close that produced no merge commit. Two
  # ordinary routes produce none: a `git merge --ff` of a linear spec branch,
  # and a docs-only commit that flips a STATUS row to CLOSED, which this
  # framework explicitly permits on the trunk.
  #
  # The rule is the ROW FLIP, and it is asked of every commit.
  # Did this commit COMPLIANTLY close a spec? Set by the loop below and read
  # by the touches-role decision at the end of this arm.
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
    # The chore half of the declared set: files come from the record, and a
    # chore that declares no files covers nothing, which is the false-deny
    # direction with the exits named below.
    for LIN_CN in $LIN_CHORE_NEW; do
      LIN_CHORE_FLIP=1
      LIN_CF="$(printf '%s' "$LIN_REC_C" | jq -r --arg id "$LIN_CN" "$SLH_RECORD_CHORE_FILES_JQ" 2>/dev/null || true)" # fail-open-ok: no files declared covers nothing, it cannot widen
      [[ -n "$LIN_CF" ]] && LIN_OWNS_LIST="$LIN_OWNS_LIST
$LIN_CF"
    done
  elif [[ -n "$P1" ]]; then
    # LIVE TEXT AT THE SOURCE (2026-08 consolidation): the row readers judge
    # STATUS.md by what the rendered file shows, so a fenced example row or a
    # commented-out row is not an inventory row here either. Stripped once at
    # extraction, in lockstep with the library guard_close.
    # THIS IS THE ABSENCE PATH: no record at this commit, so the page
    # and the frozen readers decide, byte-identical to what shipped before.
    # No STATUS.md at a commit yields empty (no row newly closed; an absent parent
    # copy makes every present row new, which accuses); a read git could not make
    # refuses by name.
    audit_page LIN_NEW "$C"
    audit_page LIN_OLD "$P1"
    # ONE PASS OVER THE TWO PAGES: the rows of this copy, in order, whose number reads CLOSED
    # here and not at the parent, by the cell test row_is_closed makes; it was asked twice per row, a
    # process pipeline each time, so a linear commit cost a pipeline per row the page had ever gained.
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

# THE MERGE ARM, ONE MERGED PARENT AT A TIME. mrg_parent judges what the parent
# P2 brings to the trunk; its working variables are the mrg_parent locals, handed to its helpers by
# the bash dynamic scope. A parent the arms decide returns at once.
# mrg_record_from_commit: the reads every parent starts from, and whether a two-parent merge whose
# branch carries no record is decided by the record of the commit itself (MRG_REC_FROM_C).
mrg_record_from_commit() { # mrg_record_from_commit: the starting reads, and the record the merge commit itself carries
  # THE RECORD, OR THE PAGE: the branch side carrying .claude/status.json
  # answers the chore and close questions from the record; a branch without
  # one takes the page path below, byte-identical to what shipped before.
  # Malformed is a violation for THIS parent, never a fallback.
  MRG_STRUCTURED=0
  MRG_REC_P2=""
  MRG_REC_P1=""
  # The page of the merge commit itself, read once for the two completion questions
  # asked of it (the archive line and the CLOSED row). Empty when the
  # merge is not a two-parent one, so nothing reads it there.
  STATUS_TEXT_C=""
  if merge_completion_may_read_commit; then
    audit_page STATUS_TEXT_C "$C" # an absent STATUS.md yields empty, which fails every test below and cannot excuse a merge
  fi
  # WHICH RULEBOOK: THE READING OF THE MERGE COMMIT ITSELF. pre-commit chooses record or page from
  # the INDEX of the commit completing a merge, and that index becomes C. Choosing
  # from the merged parent P2 alone, a branch cut before the
  # instance adopted .claude/status.json, its refused merge completed on the
  # trunk side as the message prescribes, would pass by the record at commit and
  # be refused by the page at push, with no amend able to fix it. So for a
  # TWO-PARENT merge whose branch carries no record, the record of C itself decides
  # when it COMPLETES this merge against the trunk side: it newly closes a
  # spec the branch touched, or, for a branch touching no spec, newly marks a
  # chore done. A C record that completes nothing leaves the page path on P2
  # exactly as it was, so no pre-record history is newly refused. An octopus
  # is not credited (merge_completion_may_read_commit says why). Inline rather
  # than a helper: the question is asked once, here.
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
# mrg_record_reads: the record route. Returns 0 when a malformed record decided the parent, 1 to go on.
mrg_record_reads() { # mrg_record_reads: reads the branch-side and trunk-side records and the chore they record
  MRG_STRUCTURED=1
  # The branch record, or, on the mixed shape above, the merge commit record:
  # the record pre-commit read in the index.
  if [[ "$MRG_REC_FROM_C" == "1" ]]; then MRG_REC_P2="$MRG_REC_C0"; else audit_record MRG_REC_P2 "$P2"; fi
  if [[ "$(record_verdict "$MRG_REC_P2")" != "ok" ]]; then
    audit_violation "SLH-RECORD-MALFORMED" ".claude/status.json on the merged branch is not a well-formed status record, so what this merge closes or records cannot be read from it. Nothing falls back to the page readers; only /setlist:checkpoint writes this file. Next: fix .claude/status.json on the spec branch to the shape in Part 3 of the edition, then merge again."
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
  # The chore route from the record: a chore whose entry reads done on the
  # branch and did not on the trunk side. The trunk side having no record
  # yet reads as nothing-done-before, the same permissive direction the
  # page path takes with an unreadable prior STATUS, and for the same
  # reason: this is a report, and a fabricated violation trains the reader
  # to ignore real ones.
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
  # ...and, when the branch records none, the record of the merge commit itself
  #: the completion written while completing a refused merge
  # lands there, which is where pre-commit read it.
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
# mrg_page_reads: the page route, specs/STATUS.md on both sides and the chore archive line.
mrg_page_reads() { # mrg_page_reads: reads the specs/STATUS.md of both sides and the chore it records
  # fail-open-ok: same, an unreadable STATUS.md fails the row test below.
  # LIVE TEXT AT THE SOURCE (2026-08 consolidation): stripped ONCE at
  # extraction, so every consumer below, the chore greps AND the row readers,
  # judges the same text a human sees in the rendered file. A fenced example
  # row was reaching row_is_closed here while the chore grep was already
  # protected, which is the one-loop-over drift this round exists to end.
  audit_page STATUS_TEXT "$P2" # an absent STATUS.md yields empty, which fails the row test and cannot excuse a merge
  # The trunk STATUS as it stood BEFORE this merge. Used only to ask whether
  # a spec was ALREADY closed, so this merge cannot be what closed it. An
  # unreadable prior STATUS yields empty and row_is_closed then returns false,
  # which is the PERMISSIVE answer here: it can only ever suppress the
  # closes-no-spec finding below, never manufacture one. That direction is
  # deliberate, because a fabricated violation trains the reader to ignore
  # real ones, and this is a report rather than a gate.
  # fail-open-ok: empty prior STATUS suppresses a finding, it cannot invent one.
  # An ABSENT prior page is the empty answer above; one git could not
  # read is not that answer, because empty here suppresses closes-no-spec.
  audit_page PRIOR_STATUS "$P1"

  # THE CHORE ROUTE, IN LOCKSTEP WITH THE HOOKS (v1.7 gate, F30). Same rule,
  # same spelling, read from history instead of from the index: a merge that
  # RECORDS a chore completion in the archive-line form of Part 5b, and did not
  # already have it, arrives legitimately.
  #
  # LIVE TEXT ONLY: a fenced example, an HTML comment or an
  # indented illustration in STATUS.md must not count as an archive line here
  # either, or the backstop shares the blindness of the hook itself. The strip
  # happens once at extraction above, so these greps read STATUS_TEXT and
  # PRIOR_STATUS directly and cannot diverge from the row readers beside them.
  CHORES_NOW="$(printf '%s\n' "$STATUS_TEXT" | grep -oE "$SLH_CHORE_DONE_RE" 2>/dev/null | grep -oE 'CHORE-[0-9]+' || true)"  # fail-open-ok: no archive line leaves this EMPTY, which cannot excuse a merge, only fail to excuse it
  RECORDED_CHORE=""
  # The chores the trunk side already records done, read once: a line matches the per-chore
  # pattern this loop asked of each chore exactly when this one anchored match names that chore.
  PRIOR_DONE="$(printf '%s\n' "$PRIOR_STATUS" | sed -n -E 's/^[-*+>[:space:]]*(CHORE-[0-9]+)[[:space:]]*:[[:space:]]*DONE([^A-Za-z]|$).*/\1/p')"
  while IFS= read -r CN; do
    [[ -n "$CN" ]] || continue
    if ! audit_in_lines "$CN" "$PRIOR_DONE"; then
      RECORDED_CHORE="$CN"; break
    fi
  done <<< "$CHORES_NOW"
  # The page path half: the archive line added while completing
  # a refused merge is on the MERGE COMMIT, which is the text pre-commit read
  # in the index. Same two-parent bound, same trunk-side comparison.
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
# mrg_base: the merge base of the trunk side and P2 (the empty tree for unrelated histories) and the
# spec files the merged branch carries since it (BASE, SPECS_TOUCHED).
mrg_base() { # mrg_base: reads the merge base and the spec files the merged parent brings

  # Which spec did the merged branch carry? Read it from the branch side, so a
  # renamed branch or a lost branch name changes nothing.
  # Unrelated histories have no merge-base, and an empty BASE does not widen
  # the search: `git diff --name-only "" <p2>` is a fatal argument
  # error, the search would read NOTHING, and a merge that imported a whole
  # subproject with --allow-unrelated-histories would audit clean while its spec
  # and its role-path files sat on the trunk. So with no merge-base the branch is diffed against the EMPTY TREE, which
  # really is its whole content.
  # merge-base exits 1 when there is no merge base, the unrelated-histories case,
  # where the empty tree below reads the whole branch rather than nothing; any
  # other nonzero status is a call that failed and refuses.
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
  # Spec numbers carry an optional letter suffix in the field: 0005b and
  # 0008c are ordinary parallel-track specs, and a regex requiring
  # digits-then-dash would read every one of them as "no spec file" and
  # report a compliant merge as a violation.
  # EVERY spec file the branch touched, not just the first.
  # With `| head -n1`, since `git diff --name-only` emits path order, a
  # branch touching an older ALREADY-CLOSED spec and a new non-compliant one
  # would get the older, compliant spec validated and the real work never
  # looked at: a one-line amendment to a closed spec would launder an
  # unspecified change onto the trunk, and the audit would report it clean.
  audit_changed "the files the merged branch carries at %t" "$SHORT" "$BASE" "$P2"
  SPECS_TOUCHED=""; SPECS_TOUCHED_Z=(); local __st
  for __st in ${AUDIT_Z[@]+"${AUDIT_Z[@]}"}; do [[ "$__st" =~ ^specs/[0-9]+[a-z]*-[^/]*\.md$ ]] && SPECS_TOUCHED_Z+=("$__st"); done # each name as it is
  [[ "${#SPECS_TOUCHED_Z[@]}" -eq 0 ]] || SPECS_TOUCHED="$(printf '%s\n' "${SPECS_TOUCHED_Z[@]}")" # the flag and the report text; none is no spec on the branch, a chore below
}
# mrg_no_spec: a merged parent that carries no spec file: a recorded chore, an unspecced merge, or one
# that predates the archive-line rule. Every path through it decides the parent.
mrg_no_spec() { # mrg_no_spec: judges a merged parent that touches no spec file
  if [[ -n "$RECORDED_CHORE" ]]; then
    # Verifiable, rather than unverifiable by construction: giving the
    # archive line a form lets history answer the question rather than
    # shrug at it.
    #
    # COUNTED ONCE, BY THE ONE PLACE THAT COUNTS. This is the PER-PARENT
    # loop: counting CLEAN here would count a merge whose parents each
    # record a chore once per parent, and then again in the per-commit
    # bucket at the bottom of the loop, so `clean` could exceed `audited`
    # and the report would print an impossible pair. The bucket below is the ONE
    # site that counts a commit, and it counts it once.
    return 0
  fi
  # No spec and no recorded chore. UNVERIFIABLE rather than a
  # violation, and that restraint is deliberate: this audit runs over
  # history that predates the archive-line rule, and promoting the old
  # shape to a violation would refuse pushes on every instance, on its existing
  # trunk. A backstop that cries wolf about the past gets switched off, and
  # then it guards nothing. Going forward the hooks refuse this shape at
  # merge time, which is where it can still be fixed.
  # NO ARITY ARM. The parent count of a merge is a spelling, and inferring
  # AGE from SHAPE is the proxy the RULE_BASELINE comment above refuses. The
  # question that decides the exemption is WHEN: did this commit happen after
  # the instance adopted the rules? Ancestry answers that for every arity at
  # once, `post_baseline` asks it, and it needs no list of shapes to keep
  # current, only one merge-base query.
  #
  # A post-adoption octopus with an unjustified role-carrying parent descends
  # from the baseline, so the ancestry question condemns it (asserted as
  # "audit age c"). A PRE-adoption octopus keeps the same exemption every
  # other pre-rule merge keeps ("audit age d"): an audit cannot condemn
  # history made before the rules it is auditing against, whatever the arity.
  if post_baseline "$C"; then
    # ONCE PER MERGE: this line names the merge,
    # never the parent, and this is the per-parent loop, so an octopus with no readable stamp (the
    # dated SLH-OCTOPUS-MERGE arm off) printed it once per merged parent and counted each, and the
    # report read "audited 1 commits ... 3 violations". The decision is the same at the first parent.
    SEEN_BAD=1
    [[ "$MRG_UNSPECCED_SAID" -eq 0 ]] || return 0
    MRG_UNSPECCED_SAID=1
    audit_violation "SLH-UNSPECCED-MERGE" "chore-shaped merge with no recorded completion%t; it reached the trunk without firing pre-merge-commit. Next: record the chore done through /setlist:checkpoint, then redo this merge so pre-merge-commit runs." "$(adoption_clause)"
    return 0
  fi
  audit_said 'unverifiable %s  chore-shaped merge with no recorded completion; predates this instance adopting the archive-line rule\n' "$SHORT"
  CHORES=$((CHORES + 1))
  SEEN_CHORE=1
}
# THE RECORD DECIDES. A spec file this branch touched must have an
# entry in the branch record: no entry is the pre-upgrade spec whose
# close was attempted without checkpoint, and the way out is the one-line
# fix the message names. The close facts are the record tokens; the
# prose Closing report is a human artifact this arm does not parse on
# the structured path.
mrg_spec_record() { # mrg_spec_record: judges the close of spec $SPEC_NUM from the merged branch record
  # The record that answers for this spec: the branch record, or, when the
  # branch record says nothing and this is a two-parent merge, the merge
  # commit record. The close facts written while completing a
  # refused merge are there, and that is the record pre-commit read.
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
    audit_violation "SLH-RECORD-NO-SPEC" "spec %t reached %t with no entry in .claude/status.json. A spec cut before the record existed gets its entry backfilled at its next checkpoint touch. Next: run /setlist:checkpoint to record spec %t, then close it through checkpoint." "$SPEC_NUM" "$TRUNK" "$SPEC_NUM"
    SEEN_BAD=1
    return 0
  fi
  MRG_FACTS="$(printf '%s' "$MRG_REC_EFF" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_FACTS_JQ" 2>/dev/null || printf 'jq-failed')"
  if [[ "$MRG_FACTS" != "ok" ]]; then
    audit_violation "SLH-RECORD-NO-CLOSE" "spec %t reached %t without its close facts in .claude/status.json (status closed, qa_pass_1 ok, diagram updated or no-impact; the reader said: %t). Next: run the close through /setlist:checkpoint, which writes these facts." "$SPEC_NUM" "$TRUNK" "${MRG_FACTS:-nothing at all}"
    SEEN_BAD=1
    return 0
  fi
  # THE DIAGRAM ARMS RUN HERE TOO; the
  # linear arm above carries the full reasoning. The merge route reads the
  # merge commit C against its FIRST parent P1, the trunk side, because
  # that diff is what the merge BRINGS to the trunk.
  audit_file MRG_SPEC_RAW "$P2" "$SPEC_FILE"
  MRG_DIAG_TEXT="$(awk "$SLH_TEMPLATE_FENCE_AWK" <<< "$MRG_SPEC_RAW")"
  audit_diagram_tokens "$P1" "$C" "$MRG_DIAG_TEXT"; audit_diagram_nodes "$P1" "$C" "$SPEC_NUM"
  MRG_DMISS="$AUDIT_DTOK$AUDIT_DNODE"
  if [[ -n "$MRG_DMISS" ]]; then
    audit_violation "SLH-MERGE-INCOMPLETE" "spec %t reached %t without:%t. Next: complete what is listed through /setlist:checkpoint, then merge again." "$SPEC_NUM" "$TRUNK" "$MRG_DMISS"
    SEEN_BAD=1
    return 0
  fi
  # Compliant. Was it ALREADY closed on the trunk side? Then this merge
  # is not what closed it and it cannot authorise the code riding along
  # (the laundering rule, read from the record).
  MRG_PRIOR_ST="absent"
  if [[ -n "$MRG_REC_P1" ]]; then
    MRG_PRIOR_ST="$(printf '%s' "$MRG_REC_P1" | jq -r --arg num "$SPEC_NUM" "$SLH_RECORD_STATUS_JQ" 2>/dev/null || printf 'absent')" # fail-open-ok: an unreadable prior record suppresses the suppression by the already-closed excuse, i.e. it lets this merge count as the closer, the same permissive direction the page path takes
  fi
  if [[ "$MRG_PRIOR_ST" != "closed" ]]; then
    CLOSED_SOMETHING=1
    # On the structured path: the branch declared set against the
    # ownership file, on the branch tip author email (see the page
    # path note below; the same ADDED read, not the completion question).
    # The lite tier cap on the structured merge route: the tier is a
    # claim about the spec, not about how it landed.
    if grep -q '^!lite-oversized$' <<< "$(awk "$SLH_OWNS_AWK" <<< "$MRG_SPEC_RAW")"; then
      audit_violation "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist:checkpoint also clears it. Next: drop the Tier: lite line through /setlist:checkpoint, so the spec is judged as a full spec." "$SPEC_NUM"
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
    # THE CLOSE REVIEW, at the merge that closes the spec, read from the
    # tree of the merge commit itself (the audit_close_review header says why).
    close_review_text_at MRG_CR_TEXT "$C" "$SPEC_FILE"
    if ! audit_close_review "$C" "$MRG_CR_TEXT" "$SPEC_NUM" "$P1"; then
      audit_subject
      SEEN_BAD=1
    fi
  fi
}
# mrg_spec_page: the page reading of spec $SPEC_NUM where the merged branch carries no record: its
# text at P2, its Closing report, its QA verdict, its CLOSED row, its diagram field and claims, each
# missing one named in MISSING for mrg_spec_verdict.
mrg_spec_page() { # mrg_spec_page: reads spec $SPEC_NUM from the page route into MISSING

  # fail-open-ok: an unreadable spec yields empty text, and every check
  # below is a grep that FAILS on empty, so the merge is reported as a
  # violation. Unreadable evidence counts against the merge, never for it.
  audit_file SPEC_TEXT "$P2" "$SPEC_FILE"

  # A FENCED EXAMPLE IS NOT A CLOSING REPORT, in the backstop too. Unstripped,
  # a spec quoting the shipped template would satisfy every check below and
  # the audit would report it clean. Stripped once, before all of them,
  # exactly as setlist-hook-lib.sh does.
  #
  # NARROWED: a block is a TEMPLATE QUOTE exactly when its own body carries a
  # Closing-report heading; a pasted verifier report never does. A wider strip
  # would condemn trunk history that merged legitimately, at which point
  # pre-push would refuse the push.
  #
  # The reader is in the library, shared with the linear close check.
  SPEC_TEXT="$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_TEMPLATE_FENCE_AWK")"

  MISSING=""
  grep -qE $'^ {0,3}#{1,6}[ \t]+Closing report' <<< "$SPEC_TEXT" || MISSING="$MISSING no-closing-report"

  # THE VERDICT IS A PASTED BLOCK, NOT A WORD IN PROSE.
  # A `grep PASS|PARTIAL|FAIL` over the WHOLE spec would accept "the browser
  # tests PASS on my machine but mobile was never run", text the close gate
  # refuses, which is the worst possible disagreement between two layers that are
  # supposed to cover each other.
  # ONE PROGRAM WITH templates/git-hooks/setlist-hook-lib.sh: the
  # verdict is read by the library SLH_QA_PASS1_AWK, which this audit sources,
  # so a widening cannot reach one layer and miss the other.
  #
  # The rule asks whether the verdict is a FIELD (a table cell, a bracketed verdict,
  # a labelled value, a verdict-as-label, or the first or last thing on its
  # line) rather than where on the line it happens to sit. Prose is refused;
  # and a tally (a count of passes) is deliberately never read as a verdict,
  # because a pattern wide enough to admit one is wide enough to admit a
  # sentence containing one.
  [[ "$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_QA_PASS1_AWK")" == "ok" ]] \
    || MISSING="$MISSING no-qa-verdict"

  # The row, on the branch or on the merge commit itself: a close
  # completed on the trunk side after pre-merge-commit refused it flips the
  # row in the commit pre-commit accepted, and both layers now read it there.
  if ! row_is_closed "$STATUS_TEXT" "$SPEC_NUM" \
     && ! { merge_completion_may_read_commit && row_is_closed "$STATUS_TEXT_C" "$SPEC_NUM"; }; then
    MISSING="$MISSING no-CLOSED-row"
  fi

  # THE DIAGRAM FIELD. pre-merge-commit reads it, and a fast-forward skips
  # pre-merge-commit entirely, so a merge built off-trunk and fast-forwarded
  # on, which is what a forge merge button produces, would carry an
  # unanswered diagram field to the remote unless this audit reads it too.
  # That is the ordinary pull-request flow rather than a crafted evasion.
  #
  # LOCKSTEP with the setlist-hook-lib.sh reader: field-shaped, anchored past a
  # list bullet, FIRST match wins, the ANSWER
  # anchored to the start of the value, and the template
  # placeholder does not count as an answer.
  DIAG_LINE="$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_LIVE_TEXT_AWK" | grep -E '^[-*+>[:space:]]*Architecture diagram:' | awk 'NR == 1')" # fail-open-ok: no line yields empty, which the test below reads as the missing field it is
  # LOCKSTEP MEANS THE SAME TEST, NOT THE SAME LINE (v1.7 final claims pass).
  #
  # A check that found the same line as the hook and then
  # applied a WEAKER test (refusing only an empty field and a `<` placeholder)
  # would let `TBD`, `n/a` and `see structure.md` be
  # refused SLH-DIAGRAM-UNANSWERED at merge time and reported clean by the
  # audit, which is the one thing the field exists to establish. The comment
  # above claimed lockstep with setlist-hook-lib.sh while the code did not
  # have it. The hook test is a POSITIVE match on the two answers Appendix
  # C offers, and it is reproduced here rather than approximated.
  DIAG_ANSWER="$(printf '%s' "$DIAG_LINE" | sed -e 's/^[-*+>[:space:]]*Architecture diagram:[[:space:]]*//')"
  if [ -z "$DIAG_LINE" ]; then
    MISSING="$MISSING no-diagram-field"
  # PLACEHOLDER SHAPE, NOT THE CHARACTER "<". This blanked the answer
  # on any "<", which was written for the template placeholder
  # `<updated in this commit | no impact>` and fired on ordinary prose: a
  # comparison, a generic, an HTML comment. Measured:
  # `updated in this commit (added <auth> box)` was refused.
  # Stripping <...> spans and THEN requiring the answer settles both directions,
  # because the real unfilled template strips to nothing and stays refused.
  # Asserted across the value space rather than at a spelling: this field has
  # been corrected three times, twice by repairing only the case reported.
  elif ! grep -qE '^(updated in this commit|no impact)([^A-Za-z]|$)' <<< "$(printf '%s' "$DIAG_ANSWER" | sed 's/<[^>]*>//g' | sed 's/^[[:space:]]*//')" \
       && ! { MRG_ARMED=0; audit_diagram_armed "$P1" && MRG_ARMED=1; [[ "$MRG_ARMED" == "1" ]] && grep -qE '^updated[[:space:]]*\(' <<< "$(printf '%s' "$DIAG_ANSWER" | sed 's/<[^>]*>//g' | sed 's/^[[:space:]]*//')"; }; then
    MISSING="$MISSING diagram-unanswered"
  fi
  # THE FIELD AGAINST THE DIFF, AND THE NODES AGAINST THE TREE. The
  # merge route reads the merge commit C against its FIRST parent P1, which
  # is the trunk side: the diff is what the merge BRINGS to the trunk.
  audit_diagram_tokens "$P1" "$C" "$SPEC_TEXT"; MISSING="$MISSING$AUDIT_DTOK"
  audit_diagram_nodes "$P1" "$C" "$SPEC_NUM"; MISSING="$MISSING$AUDIT_DNODE"

}
# mrg_spec_verdict: what the page reading of spec $SPEC_NUM found (MISSING) decides it: refused, or a
# close newly made here whose Owns:, CODEOWNERS, overlap and close review are then asked.
mrg_spec_verdict() { # mrg_spec_verdict: the page route verdict for spec $SPEC_NUM
  if [[ -n "$MISSING" ]]; then
    audit_violation "SLH-MERGE-INCOMPLETE" "spec %t reached %t without:%t. Next: complete what is listed through /setlist:checkpoint, then merge again." "$SPEC_NUM" "$TRUNK" "$MISSING"
    SEEN_BAD=1
  elif ! row_is_closed "$PRIOR_STATUS" "$SPEC_NUM"; then
    # Compliant AND not already closed on the trunk: this merge is what
    # closed it, so it can authorise the code riding with it.
    CLOSED_SOMETHING=1
    # A declaring close landing by merge is judged against the
    # ownership file too, on the branch tip author email; the declared
    # set is the Owns: lines of the spec as the branch carries them (a
    # malformed declaration was already refused at the merge hook and
    # declares nothing here). An ADDED read of the merge arm, not a change
    # to the completion question.
    # The lite tier cap on the merge route too: the
    # tier is a claim about the spec, not about how it landed.
    if grep -q '^!lite-oversized$' <<< "$(printf '%s\n' "$SPEC_TEXT" | awk "$SLH_OWNS_AWK")"; then
      audit_violation "SLH-LITE-OVERSIZED" "spec %t is declared Tier: lite and declares more than five files under Owns:. A lite spec is at most five files (Part 3 of the edition). \
The tier is a claim about size, and a claim the close cannot honour is refused rather than reread. Splitting the work through /setlist:checkpoint also clears it. Next: drop the Tier: lite line through /setlist:checkpoint, so the spec is judged as a full spec." "$SPEC_NUM"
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
    # THE CLOSE REVIEW, at the merge that closes the spec, read from the
    # tree of the merge commit itself (the audit_close_review header says why).
    close_review_text_at MRG_CR_TEXT "$C" "$SPEC_FILE"
    if ! audit_close_review "$C" "$MRG_CR_TEXT" "$SPEC_NUM" "$P1"; then
      audit_subject
      SEEN_BAD=1
    fi
  fi
}
# mrg_spec_one: one spec file the merged branch touches (SPEC_FILE): its number, its one file, then the
# record half or the page half. Its turn ends at each refusal, as each `continue` of the loop did.
mrg_spec_one() { # mrg_spec_one: judges one spec file the merged parent brings
  [[ -n "$SPEC_FILE" ]] || return 0
  SPEC_NUM="$(printf '%s' "$SPEC_FILE" | sed -e 's#^specs/##' -e 's#-.*##')"
  # ONE FILE PER SPEC NUMBER ON THIS ROUTE TOO: the
  # linear arm counts the files matching specs/<num>-*.md in the commit tree and
  # refuses a pick among several; the merge arm read each touched file as the spec, so
  # the record route passed a duplicate clean. The same count, on the tree the merge
  # brings to the trunk, reported once per number.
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

  # A MERGE CARRYING CODE MUST CLOSE SOMETHING. Dispositioning every spec is
  # not sufficient on its own: a branch can touch exactly one spec, have that
  # spec be entirely compliant, and still be laundering, because the spec was
  # closed by an EARLIER merge and this one only amends a line of it.
  #
  # Scoped to parents that actually carry role-path changes, so a docs-only
  # parent of an octopus merge cannot raise this.
  # NO CHAINED-MERGE OR OCTOPUS-PARENT DEFENCE. A check refusing merge TOPOLOGY
  # crafted to evade this audit (unspecced code merged into a spec branch, then
  # that branch merged with a compliant close, and the octopus spelling of the
  # same trick) would also refuse ORDINARY WORK: two clones of one instance, the
  # second doing a fully compliant close and pushing it, the first making one
  # docs commit and running the sync git itself instructs, would have that merge
  # refused, naming as the offender a close merge this audit passed clean. A
  # false denial on the commonest team workflow costs more than the bypass it
  # prevents: a gate everybody routes around is not a guarantee.
  #
  # The route is not left silent. The edition and the public README name it,
  # under a heading that says the list of known evasion routes is maintained
  # rather than complete, and they state that the git hooks are
  # a discipline control for cooperating use rather than a boundary against a
  # committer crafting merges.
  if [[ "$SEEN_BAD" -eq 0 && "$CLOSED_SOMETHING" -eq 0 ]] && touches_role "$BASE" "$P2"; then
    audit_violation "SLH-CLOSES-NO-SPEC" "role-path code reached %t under specs that were already CLOSED before it: closes-no-spec. Next: redo this merge so that it closes a spec, or records a chore, through /setlist:checkpoint." "$TRUNK"
    SEEN_BAD=1
  fi
}

  # A commit is counted once, in exactly one bucket: a violation if any merged
  # parent failed, otherwise unverifiable if any parent was a chore, otherwise
  # clean. Counting it clean AND chore would inflate the clean figure, which is the
  # kind of reporting error that makes a report reassuring rather than true.
  # CONTENT NO PARENT SUPPLIED, which is derived from git rather than enumerated.
  # `git commit --amend` on a completed merge adds files
  # to the trunk that came from nowhere: pre-commit skips its close verification
  # because MERGE_HEAD is already gone, and a merge justified by its parents
  # says nothing of what the tree of the commit itself contains. The
  # same hole is an "evil merge" under another name.
  #
  # Asking git which role-path files exist in the commit and in NONE of its
  # parents needs no list of shapes: amend, evil merge, and any future spelling
  # that injects a file into a merge all answer the same question.
  #
  # LIMIT, stated rather than papered over: this catches an ADDED file, not an
  # edit to a file a parent already had. A merge that edits an existing file is
  # indistinguishable by content from an ordinary conflict resolution, and
  # flagging those would refuse every real merge, which is the false-denial
  # direction this repository treats as the more dangerous one. That residue is
  # named in Known limitations.
  # mrg_injected: role-path files the merge commit itself adds and no parent carries.
mrg_injected() { # mrg_injected: refuses a merge that introduced role-path files of its own
  INJECTED=""
  # EACH NAME WHOLE: the git -z output was turned
  # back into newlines before it was read, so a file name holding a newline
  # was judged and printed as fragments. NUL-delimited, as touches_role reads.
  # Read whole and for their status, the presence test from the tree.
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
# THE MERGE ARM: a commit with two parents or more. walk_merge reads the merge
# tree report, then each merged parent through mrg_parent; SEEN_BAD and SEEN_CHORE are its locals,
# set by the arms of the parents and read once, for the clean count, after the last parent.
walk_merge() { # walk_merge: judges a merge commit; every exit is the commit decided
  local SEEN_BAD SEEN_CHORE MERGED_PARENTS P2 INJECTED INJ_ADDED nf IN_A_PARENT PP MRG_UNSPECCED_SAID
  # AN EDIT NO PARENT ASKED FOR: the evil-edit arm (audit_merge_tree),
  # report-only, for every two-parent merge made under the release that introduced it,
  # asked HERE, before the role-path shortcut below: a merge that brings no role-path
  # change (a docs branch, a `-s ours` merge that drops one side) can still edit a file.
  if [[ "$NPAR" -eq 2 ]] && rule_in_force "$C" 2.11; then
    audit_merge_tree "$C" "$P1" "${PARENT_ARR[2]}" "$SHORT"
  fi

  if ! touches_role "$P1" "$C"; then
    CLEAN=$((CLEAN + 1))
    return 0
  fi

  # EVERY merged parent, not just the second. An octopus merge has three
  # or more parents, and reading only parent 2 would validate the compliant
  # spec branch while ignoring everything else merged in the same commit:
  # `git merge spec/0001-ok sneaky` would put unspecced feature code on the
  # trunk and this would report "1 clean, 0 violations".
  MERGED_PARENTS="${PARENT_ARR[*]:2}"
  # SEEN_BAD starts HERE for each merge, ahead of the per-parent reads below.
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

# THE WALK, ONE COMMIT AT A TIME. Each commit of the first-parent trunk
# line since the frame is judged by walk_commit and its arms. The verdict of a commit lands in the
# four tallies the report prints (AUDITED, CLEAN, CHORES, VIOLATIONS) and in the report lines
# written as it is judged; nothing else crosses back to this loop. A commit the arms decide
# returns at once, which is what the `continue` of each arm did when the walk was one loop.
# Every working variable is declared local in the function that owns it, and the bash dynamic
# scope hands it to the helpers that function calls, so a value never outlives its commit.
walk_commit() { # walk_commit <commit>: judges one commit; adds to the tallies, prints its report lines
  local C="$1" PARENT_LIST PARENT_ARR P1 PARENTS NPAR SUBJ SHORT VD_SHOWN
  AUDITED=$((AUDITED + 1))
  # NO EXTERNAL TOOL DECIDES THE PARENT STRUCTURE.
  #
  # Read through cut on a space and `| wc -w`, a broken cut would yield the empty string,
  # NPAR would become 0, `[[ 0 -lt 2 ]]` is true, so every merge would be classified a
  # non-merge, skip the merged-parent loop below, and a violating trunk would be reported
  # CLEAN at exit 0 with no reason printed.
  #
  # The probe covers cut and wc, but a probe is the second line of
  # defence. Word-splitting a space-separated list is something the shell does
  # natively, so this asks no tool anything and cannot be broken by one.
  audit_git PARENT_LIST "the parents of %t" "$C" rev-list --parents -n1 "$C"
  # shellcheck disable=SC2206 # deliberate word-splitting: git prints one line of hashes
  PARENT_ARR=( $PARENT_LIST )
  P1="${PARENT_ARR[1]:-}"
  PARENTS="${PARENT_ARR[*]:1}"
  NPAR=$(( ${#PARENT_ARR[@]} - 1 ))
  SUBJ=""
  SHORT="$(git -C "$INSTANCE" rev-parse --short "$C")"

  # THE OCTOPUS ONTO THE TRUNK.
  # A close merges ONE spec branch, so a commit on the trunk with more than two parents is
  # never a compliant close, whatever its parents carry: it is refused BY NAME, ahead of and
  # instead of the per-parent reading, which would judge it as a chore-shaped merge with no
  # recorded completion, or pass it when every parent was a compliant close.
  # Post-adoption only (post_baseline): an audit does not condemn history made before its
  # rules, and a pre-adoption octopus keeps that exemption ("audit age d"). The CHAINED route,
  # an octopus merged INTO a spec branch and closed with two parents, is untouched: it is the
  # `git pull` shape (Known limitations, crafted merges).
  # DATED BY THE RELEASE THAT INTRODUCED IT: this is a 2.11.0
  # rule, so it is in force only for a merge whose OWN tree stamps plugin.version 2.11.0 or later
  # (rule_in_force; the reason is at the rule_in_force comment above). An octopus a 2.9.0 or
  # 2.10.0 instance made and pushed after adoption was accepted then, and refusing it now would
  # refuse every later push with a remedy that cannot apply to pushed history ("audit age e").
  # Such a merge still takes the per-parent reading below, so an unjustified parent is still a
  # violation ("audit age c").
  if [[ "$NPAR" -gt 2 ]] && post_baseline "$C" && rule_in_force "$C" 2.11; then
    # THE HAND REMEDY FOR A PUSHED OCTOPUS: merging each branch on its own cannot apply to history
    # already pushed, so the refusal names the one decision that can, moving the
    # frame past it. A declared audit.baseline that IS this merge frames the walk at
    # it, and the walk starts after its frame.
    audit_violation "SLH-OCTOPUS-MERGE" "a merge of %t branches reached %t at once%t; a close merges ONE spec branch. \
A merge already pushed cannot be undone, and its remedy is a recorded decision to start the audit after it: set audit.baseline in .claude/sdd.json to its full commit id, %t, which also stops the audit reading every commit before it. \
Next: if this merge is not pushed, undo it and merge each spec branch on its own; if it is, take the recorded decision the line above names." "$((NPAR - 1))" "$TRUNK" "$(adoption_clause)" "$C"
    return 0
  fi

  # THE STAMP WENT DOWN: refused ahead of every dated arm, which would read the
  # lowered stamp and switch itself off for this commit.
  # shellcheck disable=SC2086  # PARENTS is the parent list, one word per commit id
  if [[ -n "$P1" ]] && version_went_down "$C" $PARENTS; then
    VD_SHOWN="no readable plugin.version"; [[ -z "$VD_OWN" ]] || VD_SHOWN="plugin.version $(slh_bound name "$VD_OWN")"
    VD_WHICH="its first parent"; [[ "$VD_AT" == "$P1" ]] || VD_WHICH="its parent $(git -C "$INSTANCE" rev-parse --short "$VD_AT" 2>/dev/null || printf '%s' "$VD_AT")"
    # WHICH, SAID: a stamp spelled outside the one
    # grammar is refused as not two or three plain numbers, which is what it is; "lower than" stays
    # for a readable stamp that compares lower, and for no readable stamp at all. The verdict, the
    # code and the exit are the same either way. Read through ENVIRON by the anchor of the grammar itself.
    VD_HOW="lower than"
    if [[ -n "$VD_OWN" ]] && ! SLH_VER_V="$VD_OWN" awk 'BEGIN { exit !(ENVIRON["SLH_VER_V"] ~ /'"$SLH_VERSION_RE"'/) }'; then
      VD_HOW="which is not two or three plain numbers, under"
    fi
    # The route for a commit the remote trunk holds.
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
  # Clean, in one bucket, and silent: the one verdict the record holds.
  if [[ "$AUDIT_REC_W" -eq 1 && "$AUDIT_SAID" -eq 0 && "$VIOLATIONS" -eq "$_rw_v" && "$CHORES" -eq "$_rw_h" && "$CLEAN" -eq $((_rw_c + 1)) ]]; then
    { printf '%s %s c\n' "$AUDIT_REC_DIGEST" "$C" >> "$AUDIT_REC_FILE"; } 2>/dev/null || AUDIT_REC_W=0
  fi
done <<< "$AUDIT_WALK"
AUDITED=$((AUDITED + AUDIT_REPLAYED)); CLEAN=$((CLEAN + AUDIT_REPLAYED))

printf '\n-----------------------------------------------\n'
slh_line "audited %t commits on %p: %t clean, %t chore merges (unverifiable), %t violations" "$AUDITED" "$TRUNK" "$CLEAN" "$CHORES" "$VIOLATIONS"
printf '%s\n' "$SLH_LINE"
if [[ "$AUDITED" -eq 0 ]]; then
  # NOTHING TO AUDIT IS A CLEAN ANSWER, not an error.
  #
  # An exit 2 here would read at pre-push as "the audit could not run", and a
  # freshly stamped instance would REFUSE EVERY PUSH before its owner had
  # written a line. An empty range here means the trunk carries no
  # commits after the baseline, which is exactly what a new project looks like.
  #
  # The misconfigurations such an exit would guard against are caught earlier
  # and explicitly: a trunk that is not a local branch dies above, and an
  # unresolvable baseline dies at the --since check. Neither can reach this line,
  # so treating an empty range as clean cannot launder a typo into a pass.
  slh_line "nothing to audit yet: %p carries no commits after the baseline." "$TRUNK"; printf '%s\n' "$SLH_LINE"
fi
[[ "$VIOLATIONS" -eq 0 ]] || exit 1
