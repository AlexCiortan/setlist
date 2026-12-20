#!/usr/bin/env bash
# Setlist phase-1 mechanical stamp. Copies the templates/ tree into a new framework
# instance with placeholder substitution, per the contract in
# templates/STAMP-TREE.md. Deterministic, zero model tokens, re-runnable onto an
# empty directory. The invoking command writes the answers file from the
# interview; nothing here asks anything.
#
# Usage: stamp.sh <answers-file> <target-dir>
#
# Answers file: NAME=VALUE lines (blank lines and # comments ignored).
#   Required: project_name, stack, working_mode,
#             ui=yes|no, design_surface=yes|no, and the served models:
#             planning_model=<id or empty>, execution_model=<id or empty>
#             (the "served" lines of scripts/model-probe.sh), or,
#             in an older answers file, the legacy opusplan_verified=yes|no
#   Optional: src_role (default src), tests_role (default tests),
#             trunk=<the local branch this project merges onto> (absent,
#             the stamp reads origin/HEAD, then the branch HEAD names,
#             and refuses where that one may be a feature branch),
#             mode=new|retrofit (default new), and system_spec=<path or URL>
#             (the system spec of a system of repositories,
#             recorded in .claude/sdd.json as given; absent or empty writes
#             no key), and emdash_scan=yes|no (default no: the
#             em-dash scan, written to .claude/sdd.json as scans.emdash either way), and
#             user_email=<handle> (the driver handle the interview asked for, written as
#             identity.user_email; absent or empty writes no key), and profile=<name> (absent,
#             the full set of files; the names and what each holds are in Part 8b)
#
# Substitution runs ONLY on templates named *.tmpl (suffix stripped at the
# destination). Everything else, notably templates/hooks/ and templates/git-hooks/,
# is copied byte-verbatim: the git-hook library builds its em-dash pattern from an
# escape sequence that must survive untouched.
#
# Collisions: in mode=new any existing destination file aborts the whole stamp
# before anything is written. In mode=retrofit existing files are skipped and
# reported (the repo already has a README; phase 2 merges by hand).
#
# Exit codes: 0 stamped (armed, or NOT-ARMED-no-repository, the ordinary
# /setlist:new state); 1 a refusal, nothing written; 4 stamped but the
# boundary was NOT armed because the target sits below its worktree top or is
# a linked worktree, so arming would be inert or displace the parent
# repository layer.

set -euo pipefail
# The list of hooks the delivery replaces with no backup is set by this script alone, never by the shell it runs in.
unset SETLIST_DELIVER_OWN
# Answers are substituted LITERALLY: every placeholder is filled in one pass and a value is never read for
# placeholders of its own, so an answer that carries
# "{{STACK}}" is stamped with those bytes. bash 5.2 turns patsub_replacement on by default, and under it an
# unquoted & in the replacement of ${content//pat/$VAR} means the matched
# text, so "R&D Tracker" was stamped as "R{{PROJECT_NAME}}D Tracker". Off here,
# a no-op on bash 3.2 and 4.x, which have no such option.
shopt -u patsub_replacement 2>/dev/null || true # fail-open-ok: bash 3.2 and 4.x have no such option and refuse the name, which is the state this line wants anyway

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "stamp.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "stamp.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  STAMP_SAID=1; exit 1
}
# A COMMAND THAT FAILS WHERE NO LINE ANSWERS FOR IT ends this script by errexit: the way out names it, never silence.
# The older bash ends at 0 on an unset value under an exit trap, so a 0 counts only once the last line set STAMP_SAID.
STAMP_SAID=0; STAMP_SIG=""; STAMP_T=""; CONFIG_BUILD_DIR=""; STAMP_REC_DUE=0
stamp_cleanup() {
  local rc=$? cmd="${BASH_COMMAND%%[[:space:]]*}"
  if [[ -n "$CONFIG_BUILD_DIR" ]]; then rm -f -- "$CONFIG_BUILD_DIR/sdd.json"; rmdir -- "$CONFIG_BUILD_DIR" 2>/dev/null || true; fi # fail-open-ok: a directory something else filled is left, which is what it holds
  [[ -z "$STAMP_T" ]] || rm -f -- "$STAMP_T"
  [[ "$STAMP_REC_DUE" -eq 0 ]] || ( STAMP_REC_DUE=0; stamp_record ) || true # fail-open-ok: it said why, and the status of the run stands
  [[ "$rc:$STAMP_SAID" != 0:0 ]] || rc=1
  case "$rc:$STAMP_SAID" in 4:*|*:1) ;; *) printf 'stamp.sh: ' >&2; if declare -F setlist_stop_say >/dev/null; then setlist_stop_say "$rc" "$cmd" "$STAMP_SIG"; else printf '[ST-TOOL-MISSING] a command this script runs failed before it wrote anything.\nNext: run git --version and jq --version here, then run the same command again.\n' >&2; fi ;; esac # fail-open-ok: the status of the run stands
  exit "$rc"
}
# git says a ref is no symbolic one with status 1 and no word; any other end without a name is a read that failed.
stamp_symref() { # stamp_symref <ref> -> STAMP_SYMREF, the short name the ref points at, empty when it points at none
  local s=0; STAMP_SYMREF="$(git -C "$TARGET" symbolic-ref -q --short "$1" 2>/dev/null)" || s=$?
  [[ "$s" -ne 0 || -n "$STAMP_SYMREF" ]] && [[ "$s" -le 1 ]] \
    || die "[ST-GIT-FAILED] refusing to stamp: git did not say what $(setlist_shown path "$1") points at, so the branch this project merges onto is unknown. Nothing has been written." "run git symbolic-ref HEAD in this repository to see what fails, or set trunk= in .claude/stamp-answers.txt, then run the stamp again."
}
trap stamp_cleanup EXIT; trap 'STAMP_SIG=INT; exit 130' INT; trap 'STAMP_SIG=TERM; exit 143' TERM; trap 'STAMP_SIG=HUP; exit 129' HUP

[[ $# -eq 2 ]] || die "[ST-USAGE] usage: stamp.sh <answers-file> <target-dir>" "run /setlist:new again, which writes the answers file and passes it with the target directory."
ANSWERS="$1"
TARGET="$2"

SCRIPT_DIR="$(cd "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TPL="$ROOT/templates"
[[ -d "$TPL" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] templates/ not found at the plugin root ($ROOT)" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again."

# THE DELIVERY LIBRARY, loaded before the answers are read: the control
# test (ctl_bytes) lives there with the hook-layer ownership rule below. Loading writes nothing, and a
# library that did not load is a refusal, never a stamp without its guards.
[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Refusing to stamp." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
declare -f ctl_bytes >/dev/null \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded but ctl_bytes is not defined; refusing to stamp with the control-character test absent." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again."
# The answers path and the target as printed: the path kind of the library,
# so a plain path prints as it stands and one carrying a control byte prints quoted with the byte replaced.
[[ -f "$ANSWERS" ]] || die "[ST-ARG-NOT-FOUND] answers file not found: $(setlist_shown path "$ANSWERS")" "write the answers to .claude/stamp-answers.txt (the /setlist:new interview does), then run the stamp again."
TARGET_SHOWN="$(setlist_shown path "$TARGET")"

# The bundled edition: the stable setlist.md at the plugin root (same rule as
# part.sh). The edition version lives inside the file, never in the filename.
# The edition is three files, read in this order: setlist.md
# (the core, Parts 1 to 6), setlist-operations.md (Parts 7 to 10 and Appendices
# A to D, so the spec template and the refusal index) and setlist-changelog.md (the Changelog). All
# three are copied into the instance; a missing one is fatal before any write.
# EDITION_FILE stays the opening file, the name templates substitute.
EDITION_FILE="setlist.md"
EDITION_FILES=(setlist.md setlist-operations.md setlist-changelog.md)
for __ef in "${EDITION_FILES[@]}"; do
  [[ -f "$ROOT/$__ef" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] $__ef not found at the plugin root ($ROOT); the edition is three files" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again."
done

# The stamping plugin version, read live from the manifest of this tree and recorded
# in the instance sdd.json. Never a hardcoded string: a stamp that names the
# wrong version is worse than one that names none, because the refresh
# downgrade refusal trusts what it finds there. Undeterminable is fatal for the
# same reason.
PLUGIN_VERSION="$(bash "$SCRIPT_DIR/plugin-version.sh" "$ROOT")" \
  || die "[ST-VERSION-UNREADABLE] cannot determine this plugin's version, so the instance would be stamped without one; see the message above" "do what the Next line of the message above names, then run the stamp again."

# --- answers -----------------------------------------------------------------

get() { # get <key> [default]
  if answered "$1"; then printf '%s' "$GOT"; else printf '%s' "${2-}"; fi
}
# Read in the shell, so no tool can fail into "no answer": an add asked for the forge check alone then wrote the full set.
answered() { # answered <key> -> GOT, the value of its last line; 1 when no line gives it
  local l r=1; GOT=""
  while IFS= read -r l || [[ -n "$l" ]]; do case "$l" in "$1="*) GOT="${l#*=}"; r=0 ;; esac; done < "$ANSWERS"
  return "$r"
}

# HOW GIT SPELLS A BRANCH, ONE READER for the add, the forge add and the grow. No branch at all is an answer only where
# the name is no branch either (an unborn HEAD): for a name git holds, a listing that prints nothing was not read.
branch_twins() { # branch_twins <name> <ref prefix>... -> TWINS: empty where a branch is spelled so, else those that differ from it only in case
  local l a="$1"; shift
  l="$(git -C "$TARGET" for-each-ref --format='%(refname)' "$@" 2>/dev/null)" && { [[ -n "$l" ]] || ! git -C "$TARGET" show-ref --verify --quiet "refs/heads/$a" 2>/dev/null; } \
    && TWINS="$(TWIN_OF="$a" awk '{ sub(/^refs\/heads\//, ""); sub(/^refs\/remotes\/origin\//, ""); a = ENVIRON["TWIN_OF"] }
      $0 == "HEAD" { next } $0 == a { e = 1 } tolower($0) == tolower(a) && !s[$0]++ { m[++n] = $0 }
      END { if (!e) for (i = 1; i <= n; i++) print m[i]; print "." }' <<< "$l")" && [[ "$TWINS" == *. ]] \
    || die "[ST-GIT-FAILED] the branches of this repository could not be listed, so how the trunk is spelled is not known. Nothing has been written." "run git branch -a and echo x | awk 1 here to see which fails, then run the same command again."
  TWINS="${TWINS%.}"; TWINS="${TWINS%$'\n'}"
}

# THE PROFILE: profile=solo|forge|full (absent: full, the set every earlier release stamped). solo is written as
# "profile": "solo" in .claude/sdd.json; full writes no key, so a default stamp is the bytes it was; forge is the
# forge check added alone (scripts/stamp-forge.sh, below). It decides which files the stamp writes.
PROFILE="$(get profile full)"
# ONE LINE FOR THE PROFILE AND ONE FOR THE TRUNK, SPELLED AS THE OTHERS ARE: a second line, or a line that reads as
# the key under case, blanks, a colon or export, is refused rather than passed over, since the last exact line wins
# and a near miss is no line: the stamp then recorded another trunk, or another set of files, than the one asked for.
# Read before every other answer check, so the forge add is reached only on answers these lines accept.
one_answer_line() { # one_answer_line <key> <an example line> <what no line means>
  local n
  n="$(grep -c -i -E "^[[:space:]]*(export[[:space:]]+)?$1[[:space:]]*[=:]" "$ANSWERS")" || [[ $? -eq 1 ]] \
    || die "[ST-TOOL-MISSING] grep could not read the answers, so whether $1 is given once is not known. Nothing has been written." "run git --version, jq --version, echo x | awk 1 and echo x | grep x here to see which tool fails, then run the same command again."
  [[ "$n" -le 1 ]] || die "[ST-ANSWER-INVALID] answers: $1 is given on $n lines, and the stamp reads one. Nothing has been written." "keep one $1 line in .claude/stamp-answers.txt ($2, or no line for $3), then run the stamp again."
  [[ "$n" -eq 0 ]] || answered "$1" || die "[ST-ANSWER-INVALID] answers: a $1 line is spelled with a capital, a blank, a colon or export, so the stamp would not read it. Nothing has been written." "write the line as $2, the key in lower case with no blanks, or remove it for $3, then run the stamp again."
}
one_answer_line profile "profile=solo or profile=forge" "the full set of files"
one_answer_line trunk "trunk=<branch>" "the branch the repository names"
! answer_ctl_bytes "$PROFILE" || die "[ST-ANSWER-INVALID] answers: profile carries a control character. Nothing has been written." "set profile in .claude/stamp-answers.txt to solo or forge as plain text, or remove the line for the full set, then run the stamp again."
case "$PROFILE" in full|solo|forge) ;; *) die "[ST-ANSWER-INVALID] answers: profile must be solo, forge or full (got '$(setlist_shown text "$PROFILE")')" "set profile in .claude/stamp-answers.txt to solo for a one-person repository, to forge for the forge check alone, or leave the line out for the full set, then run the stamp again." ;; esac
# THE FORGE CHECK ALONE reads two answers, the profile above and the trunk, and no other: every check below on an
# answer it does not read is skipped for it, so a line it ignores is never what refuses it.

PROJECT_NAME="$(get project_name)"
STACK="$(get stack)"
WORKING_MODE="$(get working_mode)"
UI="$(get ui)"
# THE SERVED MODEL PER PHASE. The bootstrap probe
# (scripts/model-probe.sh) reads the model each phase of opusplan served, and the
# answers carry those ids as planning_model and execution_model, recorded in
# .claude/sdd.json as "models", so the /setlist:validate re-probe can name a change
# against what was served at the stamp. An older answers file carries a yes or
# a no (opusplan_verified), which names no version; it is still read
# when neither new key is present, and the summary line says so.
PLANNING_MODEL="$(get planning_model)"
EXECUTION_MODEL="$(get execution_model)"
MODELS_LEGACY=0
if [[ "$PROFILE" != forge ]] && { answered planning_model || answered execution_model; }; then
  MODEL_ID_RE='^[][A-Za-z0-9._:@/-]*$'
  for pair in "planning_model=$PLANNING_MODEL" "execution_model=$EXECUTION_MODEL"; do
    [[ "${pair#*=}" =~ $MODEL_ID_RE ]] \
      || die "[ST-ANSWER-INVALID] answers: ${pair%%=*} is not a model id (letters, digits and . _ : @ / [ ] - only)" "set ${pair%%=*} in .claude/stamp-answers.txt to the id the probe printed, or to nothing when the probe could not read that phase, then run the stamp again."
  done
  model_family() { case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in *opus*) printf opus ;; *sonnet*) printf sonnet ;; esac; }
  if [[ "$(model_family "$PLANNING_MODEL")" == "opus" && "$(model_family "$EXECUTION_MODEL")" == "sonnet" ]]; then
    OPUSPLAN="yes"
  else
    OPUSPLAN="no"
  fi
else
  OPUSPLAN="$(get opusplan_verified)"
  MODELS_LEGACY=1
fi
DESIGN_SURFACE="$(get design_surface)"
EMDASH_SCAN="$(get emdash_scan no)"
SRC_ROLE="$(get src_role src)"
TESTS_ROLE="$(get tests_role tests)"
MODE="$(get mode new)"
# THE SYSTEM SPEC. A system of repositories has one
# system spec (Part 4), and each repository bootstrap-plan step stamps with
# its path or URL, recorded in .claude/sdd.json as "system_spec" by --arg and
# read back with the other values. It is a record: no hook reads it, the stamp
# refuses nothing for it, and /setlist:validate reports whether it resolves.
# Absent or empty, no key is written and the file is what it was before.
SYSTEM_SPEC="$(get system_spec)"
# THE BRANCH THE PROJECT MERGES ONTO: answered by the retrofit and new skills in
# the upgrade skill order, validated below with the other trunk reads (table S of
# scripts/trunk-table.md). Absent, the stamp reads the trunk from the repository.
TRUNK_ANSWER="$(get trunk)"
# THE DRIVER HANDLE, when the interview asked for one: written as identity.user_email by --arg, the
# handle the checkpoint writes into the Driver: line of each spec and the status record, both tracked.
# Absent or empty, nothing is written and the checkpoint asks for the handle at the first flip, offering no value.
USER_EMAIL="$(get user_email)"
STAMP_DATE="$(date +%F)"

if [[ "$PROFILE" != forge ]]; then # the answers a full or solo stamp reads; the forge add reads none of them
[[ -n "$PROJECT_NAME" ]] || die "[ST-ANSWER-INVALID] answers: project_name is required" "set project_name in .claude/stamp-answers.txt, then run the stamp again."
[[ -n "$STACK" ]] || die "[ST-ANSWER-INVALID] answers: stack is required" "set stack in .claude/stamp-answers.txt, then run the stamp again."
[[ -n "$WORKING_MODE" ]] || die "[ST-ANSWER-INVALID] answers: working_mode is required" "set working_mode in .claude/stamp-answers.txt, then run the stamp again."
for pair in "ui=$UI" "$([[ "$MODELS_LEGACY" -eq 1 ]] && printf 'opusplan_verified' || printf 'the probe answer')=$OPUSPLAN" "design_surface=$DESIGN_SURFACE" "emdash_scan=$EMDASH_SCAN"; do
  case "${pair#*=}" in
    yes|no) ;;
    *) die "[ST-ANSWER-INVALID] answers: ${pair%%=*} must be yes or no (got '$(setlist_shown text "${pair#*=}")')" "set ${pair%%=*} in .claude/stamp-answers.txt to yes or no, then run the stamp again." ;;
  esac
done
case "$MODE" in new|retrofit) ;; *) die "[ST-ANSWER-INVALID] answers: mode must be new or retrofit" "set mode in .claude/stamp-answers.txt to new or retrofit, then run the stamp again." ;; esac
if [[ -n "$USER_EMAIL" ]]; then
  ! answer_ctl_bytes "$USER_EMAIL" || die "[ST-ANSWER-INVALID] answers: user_email carries a control character. Nothing has been written." "set user_email in .claude/stamp-answers.txt to the handle as plain text, then run the stamp again."
  [[ "${#USER_EMAIL}" -le 200 ]] || die "[ST-ANSWER-INVALID] answers: user_email is longer than 200 characters. Nothing has been written." "set user_email in .claude/stamp-answers.txt to one handle of at most 200 characters, then run the stamp again."
fi
fi

# THE ROLE ANSWERS ARE CLEAN RELATIVE PATHS, OR THE STAMP REFUSES BY NAME
#. A role is written into
# .claude/sdd.json, which every hook reads, and becomes a directory below the
# target. Unchecked, src_role=src","evil":"1 injected a key, src_role=src\app
# left the file unparseable, and tests_role=../../etc created a directory two
# levels ABOVE the target. Checked here, with the other answers, so a refusal
# precedes every probe and every write.
role_unclean() { # role_unclean <value> -> prints why it is not clean, or nothing
  local v="$1" seg segs
  [[ -n "$v" ]] || { printf 'it is empty'; return 0; }
  [[ "$v" != /* ]] || { printf 'it begins with /'; return 0; }
  # A ROLE IS NEVER AN OPTION: -rf reached dirname, which
  # read it as its own option and died on a usage error, the refusal unsaid.
  [[ "$v" != -* ]] || { printf 'it begins with -'; return 0; }
  case "$v" in *\"*|*\'*) printf 'it contains a quote'; return 0 ;; esac
  case "$v" in *\\*) printf 'it contains a backslash'; return 0 ;; esac
  ! answer_ctl_bytes "$v" || { printf 'it contains a control character'; return 0; } # bytes, whatever the locale
  # A GLOB, A TRAILING SLASH AND A./ PREFIX: the hooks read this
  # value four ways, and these three spellings would make the readers disagree (a glob expanded against the working
  # directory in one layer and matched literally in another; "src/" and "./src"
  # matched nothing in the attestation trigger). The hooks refuse a glob at read
  # time now and normalise the other two, and this refuses them where the value
  # is written, so an instance never carries a spelling that means two things.
  case "$v" in *'*'*|*'?'*|*'['*) printf 'it carries a glob character (* ? [), and a role path is a directory, not a pattern'; return 0 ;; esac
  [[ "$v" != */ ]] || { printf 'it ends with /'; return 0; }
  [[ "$v" != ./* ]] || { printf 'it begins with ./'; return 0; }
  case "$v" in *//*) printf 'it has an empty path segment (//)'; return 0 ;; esac
  # NOT A VARIABLE, NOT PATHSPEC MAGIC, NOT A DIRECTORY THE STAMP OR GIT OWNS: the
  # value is read literally by every hook, so $HOME names a directory called $HOME, a leading : is the git
  # pathspec magic, and a role over .claude, .githooks, specs or .git would make the role boundary govern
  # the files of the framework itself.
  case "$v" in *'$'*) printf 'it contains a $, and a role path is read literally, never expanded'; return 0 ;; esac
  case "$v" in :*) printf 'it begins with :, which git reads as pathspec magic'; return 0 ;; esac
  # The first segment is compared in one case, because a checkout on a filesystem that folds case makes
  # .CLAUDE the .claude directory itself.
  case "$(setlist_name_canon "${v%%/*}")" in
    .claude|.githooks|specs|.git)
      if [[ "$(setlist_name_canon "${v%%/*}")" == "${v%%/*}" ]]; then printf 'it names %s, a directory the stamp or git owns' "${v%%/*}"
      else printf 'it names %s, which is %s in another case, a directory the stamp or git owns' "${v%%/*}" "$(setlist_name_canon "${v%%/*}")"; fi
      return 0 ;;
  esac
  IFS=/ read -r -a segs <<< "$v"
  for seg in "${segs[@]}"; do
    [[ "$seg" != ".." ]] || { printf 'it has a .. segment'; return 0; }
    # A. SEGMENT: app/. stamped, and the record it
    # wrote made unstamp refuse for good, since unstamp refuses an empty, . or .. segment. One grammar.
    [[ "$seg" != "." ]] || { printf 'it has a . segment'; return 0; }
  done
}
for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
  [[ "$PROFILE" != forge ]] || break # the forge add writes no role
  ROLE_WHY="$(role_unclean "${pair#*=}")"
  [[ -z "$ROLE_WHY" ]] || die "[ST-ANSWER-INVALID] answers: ${pair%%=*} must be a clean relative path (non-empty, no .. \
segment, no leading /, no quote, no backslash, no control character); got $(LC_ALL=C; v="${pair#*=}"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"), and ${ROLE_WHY}. Nothing has been written." "set ${pair%%=*} in .claude/stamp-answers.txt to the directory your code lives in as a plain relative path, for example src, then run the stamp again."
done

# THE JQ LINE ENDING. A native jq on Windows ends every line in CRLF,
# and Git Bash drops a CR only at the very end of a command substitution, so
# every line of a jq list but the last kept one ("src\r") and each verdict read
# from a list failed open. jq -b (jq 1.7 and later) writes LF there. The probe
# reads a two-line list, so a jq that ends lines in CR is found on any platform;
# one that also refuses -b fails the output probe of this file and is refused by name.
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
# jq, PROBED BY OUTPUT. .claude/sdd.json is built by jq below,
# every value entering by --arg, so a working jq is a precondition of a
# correct stamp; the git hooks this stamp delivers refuse every commit without
# one anyway (SLH-NO-JQ), so refusing here moves that moment to the one where
# it can be fixed. By output, the way the hooks probe it: a jq that exists and
# prints nothing is as absent as a missing one.
JQ_PROBE="$(jq -n 1 2>/dev/null || true)" # fail-open-ok: a jq that fails prints nothing, which fails the comparison below and refuses
[[ "$JQ_PROBE" == "1" ]] \
  || die "[ST-NO-JQ] jq is missing or not working here (jq -n 1 did not print 1). The stamp builds .claude/sdd.json with jq, and the git hooks it delivers refuse every commit without it. Nothing has been written." "install jq (brew install jq or apt-get install jq), then run the stamp again."

# git, PROBED BY OUTPUT as jq is, before an answer about the trunk or the repository is taken from it.
setlist_git_works || die "[ST-TOOL-MISSING] git is missing or not working here: it named no id for an empty input." "run git --version to see the failure, install or reinstall git, then run the same command again."

# THE FORGE CHECK ALONE (profile=forge): its own short path, after the answers are read and jq is probed and
# wrapped above, so its config is written by the jq every other write of the stamp uses. Nothing below runs for it
# (no plan, no arming, no edition). scripts/stamp-forge.sh says what it writes.
if [[ "$PROFILE" == forge ]]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/stamp-forge.sh"
fi
# THE GROW FROM THE FORGE CHECK ALONE: a solo retrofit that meets a config recording forge reads it in its own short
# file before the trunk and any write; scripts/stamp-grow.sh says what it refuses and what it merges. Every other
# retrofit over a config is decided below by the kept-profile reading, as before.
if [[ "$MODE" == retrofit ]] && [[ -e "$TARGET/.claude/sdd.json" || -L "$TARGET/.claude/sdd.json" ]]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/stamp-grow.sh"
fi

# --- the file plan (mirrors templates/STAMP-TREE.md) ---------------------------

# Each entry: <source-relative-to-templates>TAB<dest-relative-to-target>
# .tmpl sources are templated; all others copy byte-verbatim.
PLAN=()
add() { PLAN+=("$1	$2"); }

add root/CLAUDE.md.tmpl        CLAUDE.md
# AGENTS.md BESIDE IT: a POINTER for any agent that reads
# AGENTS.md (pi, Codex, OpenCode; Claude Code where a project has no CLAUDE.md),
# never a second copy of the golden rules, which would drift the way the upgrade
# drift report exists to catch. Byte-verbatim: nothing in it is per-project.
add root/AGENTS.md             AGENTS.md
add root/README.md.tmpl        README.md
add root/ROADMAP.md.tmpl       ROADMAP.md
add root/DECISIONS.md.tmpl     DECISIONS.md
add root/gitignore             .gitignore
add root/env.example           .env.example
add specs/STATUS.md.tmpl       specs/STATUS.md
add claude/settings.json.tmpl  .claude/settings.json
add claude/sdd.json.tmpl       .claude/sdd.json
# The structured status record: stamped instances are
# structured FROM BIRTH, in both modes. Upgrades never receive this file (the
# BL-005 rule: mention the field, migrate NOTHING); an upgraded instance opts
# in through the human-confirmed checkpoint transcription, so the one path that
# creates the record unattended is a birth, where there is nothing to
# transcribe and therefore nothing to launder.
add claude/status.json         .claude/status.json
add claude/agents/qa-verifier.md .claude/agents/qa-verifier.md
add claude/agents/close-reviewer.md .claude/agents/close-reviewer.md
# THE SPEC READER: the pre-build reading at spec
# approval, a read-only agent on the delegated tier. Advisory: no gate reads it.
add claude/agents/spec-reader.md .claude/agents/spec-reader.md
# THE VERIFY SKILL: Claude Code asks for a skill named
# verify before a commit, so every instance carries one that runs gate_command
# and reports. It persuades; the git hooks refuse. Byte-verbatim, both modes.
add claude/skills/verify/SKILL.md .claude/skills/verify/SKILL.md
add hooks/scope-hook.sh        .claude/hooks/scope-hook.sh
add hooks/regrounding-hook.sh  .claude/hooks/regrounding-hook.sh
add hooks/stop-hook.sh         .claude/hooks/stop-hook.sh
add hooks/bypass-deny.sh       .claude/hooks/bypass-deny.sh
# The GIT hooks, into a TRACKED directory (.githooks/), not .git/hooks. The
# whole point of core.hooksPath is that .git/hooks is not cloned, so a hook that
# lives there protects exactly one working copy and a fresh clone is bare. A
# tracked directory is cloned, reviewed in diffs, and versioned with the code it
# governs. What is still per-clone is the CONFIG POINTING at it, which is the
# residual gap and is stated as such in the Known limitations of the edition rather
# than glossed.
add git-hooks/pre-commit           .githooks/pre-commit
add git-hooks/pre-merge-commit     .githooks/pre-merge-commit
add git-hooks/pre-push             .githooks/pre-push
add git-hooks/setlist-hook-lib.sh  .githooks/setlist-hook-lib.sh
# THE FORGE CHECK WIRING: the workflow
# that runs the stamped check as a required status check on every pull
# request. Stamped "always", byte-verbatim (ratification decision 6): a
# repository not on a forge carries one inert file, and an instance that is on
# one has the check from birth. It carries NO mechanism byte; the check it runs
# is .claude/hooks/forge-check.sh, delivered beside the audit below.
add root/.github/workflows/setlist-forge-check.yml  .github/workflows/setlist-forge-check.yml
# THE OWNERSHIP FILE: four protected paths under a
# phase-2 @OWNER slot. A required check whose bytes any pull request can edit
# protects nothing; with .githooks/, .claude/, specs/attest/ and .github/ owned
# (the fourth for the check workflow,
# this file and the issue form), the check, the config, the approvals and the
# wiring that runs the check are reviewed changes wherever the forge enforces
# the file, and the audit reads the same file for the T1 verdicts.
# A PROJECT OWNERSHIP FILE AT THE ROOT OR IN docs/ IS THE OWNERSHIP FILE:
# GitHub reads .github/CODEOWNERS, then CODEOWNERS, then docs/CODEOWNERS, and only the first,
# so a delivered .github/CODEOWNERS would replace the file of the project on the forge and in the audit with nothing
# said. Nothing is delivered then; the file found is named and the four lines to add are printed below.
CO_PROJECT=""
if [[ ! -e "$TARGET/.github/CODEOWNERS" && ! -L "$TARGET/.github/CODEOWNERS" ]]; then
  for __co in CODEOWNERS docs/CODEOWNERS; do if [[ -e "$TARGET/$__co" || -L "$TARGET/$__co" ]]; then CO_PROJECT="$__co"; break; fi; done
fi
[[ -z "$CO_PROJECT" ]] && add root/github/CODEOWNERS.tmpl  .github/CODEOWNERS
# WHAT THE PROFILE LEAVES OUT is taken out of the plan by the one reader of the delivery library, so the
# stamp, the refresh and a later profile read one list. A left-out file is not written and not recorded, and
# no advice is printed about an ownership file the project keeps: that advice is the full set.
CO_OWN=""
if [[ "$PROFILE" != full ]]; then
  __kept=(); for entry in "${PLAN[@]}"; do setlist_profile_leaves "$PROFILE" "${entry#*	}" || __kept+=("$entry"); done
  PLAN=("${__kept[@]}"); unset __kept
  if setlist_profile_leaves "$PROFILE" .github/CODEOWNERS; then CO_OWN="$CO_PROJECT"; CO_PROJECT=""; fi
fi
[[ "$MODE" == "new" ]] && add claude/skills/scaffold/SKILL.md.tmpl .claude/skills/scaffold/SKILL.md
[[ "$UI" == "yes" ]] && add claude/skills/browser-qa/SKILL.md .claude/skills/browser-qa/SKILL.md
[[ "$DESIGN_SURFACE" == "yes" ]] && add docs-design/INDEX.md docs/design/INDEX.md

for entry in "${PLAN[@]}"; do
  src="${entry%%	*}"
  [[ -f "$TPL/$src" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] template missing: templates/$src (STAMP-TREE.md and the tree disagree)" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again."
done

# A ROLE IS NEVER A FILE THE STAMP WRITES, NOR BELOW ONE. role_unclean reads a role
# spelling, and the collision pre-flight reads the tree against the plan, never a role against the
# plan: tests_role=CLAUDE.md would pass both, every document and hook would be written, and the role
# mkdir would then die on "File exists" with no record written, against "1 a refusal, nothing
# written". Checked here, once the plan is known and before the first write.
# Compared in one case, because on a filesystem that folds case claude.md is CLAUDE.md; and a role that
# HOLDS a file the stamp writes is refused too, since the role boundary would then govern that file.
STAMP_DESTS=("${PLAN[@]#*	}" .claude/stamp-record.json specs/TEMPLATE.md "${EDITION_FILES[@]}" \
  .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh steering/.gitkeep journal/.gitkeep)
STAMP_DESTS_C=()
while IFS= read -r __dc; do STAMP_DESTS_C+=("$__dc"); done <<< "$(setlist_name_canon "$(printf '%s\n' "${STAMP_DESTS[@]}")")"
for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
  ROLE_V="${pair#*=}"
  ROLE_C="$(setlist_name_canon "$ROLE_V")"
  __i=0
  for dest in "${STAMP_DESTS[@]}"; do
    __dc="${STAMP_DESTS_C[$__i]}"; __i=$((__i + 1))
    ROLE_REL=""
    if [[ "$ROLE_C" == "$__dc" ]]; then ROLE_REL="is"
    elif [[ "$ROLE_C" == "$__dc"/* ]]; then ROLE_REL="lies below"
    elif [[ "$__dc" == "$ROLE_C"/* ]]; then ROLE_REL="holds"
    fi
    if [[ -n "$ROLE_REL" ]]; then
      [[ "$ROLE_V" == "$dest" || "$ROLE_V" == "$dest"/* || "$dest" == "$ROLE_V"/* ]] || ROLE_REL="$ROLE_REL, in another case,"
      die "[ST-ANSWER-INVALID] answers: ${pair%%=*} is $(LC_ALL=C; v="$ROLE_V"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"), which $ROLE_REL $dest, a file this stamp writes; a role path is \
a directory of your code, never a file the stamp writes, a path below one, nor a directory holding one. Nothing has been written." "set ${pair%%=*} in .claude/stamp-answers.txt to the directory your code (or your tests) lives in, then run the stamp again."
    fi
  done
done

# --- trunk detection -----------------------------------------------------------

# The trunk branch name is resolved from the target repo at stamp time and
# recorded in sdd.json; the scope and close hooks read it instead of assuming
# main. An answered trunk= is recorded when it names a local
# branch, or the branch an unborn HEAD names, and refused otherwise, before any
# write. Unanswered, the order is origin/HEAD, the branch HEAD names, main; a
# branch that may be a feature branch is refused and never recorded. A mode=new
# target that is not yet a git repo gets main, which matches the branch the
# /scaffold git init creates later. The summary names which.
TRUNK=""; TRUNK_FROM="default"
_head="$(git -C "$TARGET" symbolic-ref --quiet --short HEAD 2>/dev/null || true)" # fail-open-ok: a detached HEAD, or no repository, names no branch; an unborn HEAD names its own
if [[ -n "$TRUNK_ANSWER" ]]; then
  TA_SHOWN="$(LC_ALL=C; v="$TRUNK_ANSWER"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e")"
  # The control test reads bytes whatever the locale (answer_ctl_bytes, the list of the answers).
  TA_PLAIN=1; ! answer_ctl_bytes "$TRUNK_ANSWER" || TA_PLAIN=0
  case "$TRUNK_ANSWER" in -*|refs/*|*[[:space:]]*) TA_PLAIN=0 ;; esac
  [[ "$TA_PLAIN" -eq 1 ]] || die "[ST-ANSWER-INVALID] answers: trunk is $TA_SHOWN, which is not a plain branch name (no refs/ path, no leading -, no space or control character). Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again."
  git check-ref-format --branch "$TRUNK_ANSWER" >/dev/null 2>&1 \
    || die "[ST-ANSWER-INVALID] answers: trunk is $TA_SHOWN, which git does not accept as a branch name. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again."
  setlist_ref_there "$TARGET" "refs/heads/$TRUNK_ANSWER" || [[ "$_head" == "$TRUNK_ANSWER" ]] \
    || die "[ST-ANSWER-INVALID] answers: trunk is $TA_SHOWN, which names no local branch in this repository. Nothing has been written." "set trunk in .claude/stamp-answers.txt to a branch git branch lists here, then run the stamp again."
  TRUNK="$TRUNK_ANSWER"; TRUNK_FROM="answered"
  # THE BRANCH IS RECORDED AS GIT SPELLS IT: on a filesystem that folds case a loose ref answers
  # for trunk=Master where the branch is master, and once the refs are packed every trunk commit would be
  # refused. An answer that names no branch exactly but one branch in another case records that branch.
  # The listing is the full ref name with refs/heads/ stripped: beside a tag of the same name the
  # short name reads heads/master, and the case twin would be recorded instead.
  branch_twins "$TRUNK_ANSWER" refs/heads/
  [[ -z "$TWINS" || "$TWINS" == *$'\n'* ]] || { TRUNK="$TWINS"; TRUNK_FROM="answered as $TA_SHOWN, recorded as the branch is spelled"; }
  # A grow that took the trunk from the forge config, not from the answers, says so in the summary.
  [[ "${GROW_TRUNK_FROM_CFG:-0}" -ne 1 ]] || TRUNK_FROM="recorded in .claude/sdd.json"
elif [[ -e "$TARGET/.git" ]] || git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # No origin/HEAD is the normal case for a fresh repo; the branch HEAD names, then "main", follow.
  stamp_symref refs/remotes/origin/HEAD; TRUNK="${STAMP_SYMREF#origin/}"
  if [[ -n "$TRUNK" ]]; then TRUNK_FROM="from origin/HEAD"
  # An UNBORN HEAD names its branch too (git init -b master reads master); only a detached HEAD names none.
  # Same swap as the gates: branch --show-current needs git 2.22.
  else
    # THE BRANCH CHECKED OUT MAY BE A FEATURE BRANCH: one that is neither main nor master, beside other local
    # branches, was recorded as the trunk, and every check then guarded a branch that goes away at its merge. The
    # forge add refuses the same shape. A listing git could not give reads as other branches.
    _why=""; stamp_symref HEAD; _head="$STAMP_SYMREF"
    if [[ -n "$_head" ]]; then
      TRUNK="$_head"; TRUNK_FROM="the branch HEAD names"
      if [[ "$_head" != main && "$_head" != master ]]; then
        _others="$(git -C "$TARGET" for-each-ref --format='%(refname)' refs/heads/ 2>/dev/null)" || _others="unread"
        # A branch with a commit is in its own list, so an empty list there was not read.
        [[ -n "$_others" ]] || ! setlist_ref_there "$TARGET" "refs/heads/$_head" || _others="unread"
        [[ -z "$_others" || "$_others" == "refs/heads/$_head" ]] || _why="the branch checked out is neither main nor master and is not the only local branch"
      fi
    else
      setlist_ref_there "$TARGET" refs/heads/main || _why="no branch is checked out and no local branch is named main"
    fi
    [[ -z "$_why" ]] || die "[ST-ANSWER-INVALID] answers: no trunk is given, this clone has no remote default branch, and $_why, so the trunk cannot be told from a feature branch. Nothing has been written." "set trunk= in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again."
  fi
fi
[[ -n "$TRUNK" ]] || TRUNK="main"

# --- foreign hooks layer: refuse BEFORE the first write ------
#
# Without this guard, a retrofit onto a repository whose core.hooksPath points
# at husky would move that value to .githooks with no warning and no refusal,
# switching off the hook layer of the project itself, and what runs there is
# frequently itself a control (gitleaks, detect-secrets, commit-msg validation).
# refresh-instance.sh carries the same guard.
#
# ONE RULE, ONE DEFINITION. The ownership test lives in setlist-delivery-lib.sh
# and is sourced, not copied: a second copy would drift apart. Sourcing fails
# closed, because a guard that fails to load has not degraded, it has vanished.
#
# BEFORE ANY WRITE: a refusal that fired after the copy loop would print
# "Nothing has been changed" while it was false. This guard runs before the collision
# pre-flight mkdir, so a refused stamp leaves the target byte-untouched.
# The library itself is loaded near the top of this script, since the control
# test reads with it; it is checked here, where the rule it carries is first needed.
declare -f hooks_layer_is_ours >/dev/null \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to stamp with the displacement guard absent." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:new again."
# THE ROLE PATHS OF A RETROFIT ARE READ FROM THE TREE, NEVER DEFAULTED. The
# answers default to src and tests, so creating the role directories in both modes
# would stamp an empty src/ and tests/ on a retrofit laid out otherwise, and every
# layer would judge role paths that hold none of the real code while the boundary
# read armed. In retrofit mode a role path must already exist in the
# target; the directories are created in new mode only, below. Checked here, after the delivery library
# loads, so the name prints through its slh_bound (nothing is written before this point).
if [[ "$MODE" == "retrofit" ]]; then
  for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
    [[ -e "$TARGET/${pair#*=}" ]] \
      || die "[ST-ANSWER-INVALID] answers: ${pair%%=*} is $(slh_bound name "${pair#*=}"), which does not exist in this repository, and a retrofit governs the code the repository already has, so its role paths come from the tree, never from the default. \
Where your code lives in more than one directory, stamp with one and list the rest in .claude/sdd.json's \"roles\", which takes a list. A repository with no tests yet creates the directory its tests will live in first. Nothing has been written." "set ${pair%%=*} in .claude/stamp-answers.txt to a directory this repository has (git ls-files lists them), then run the stamp again."
  done
fi
# shellcheck disable=SC2034  # read by hooks_layer_is_ours in the sourced library, which is the contract the header of that file states
GITHOOKS_SRC="$TPL/git-hooks"
# ONE ARMING DECISION, COMPUTED BEFORE THE FIRST WRITE AND NEVER RE-DERIVED.
# Testing is-inside-work-tree twice, once against $TARGET and once in the arming
# block after the mkdir, would let a mode=new target that did not exist yet fail
# the first test (guards skipped), be created by the mkdir INSIDE a monorepo, and pass
# the second: core.hooksPath would land in the monorepo config, the monorepo
# pre-commit would stop running, and .githooks would sit where git never looks. So the
# decision is made ONCE, here, probing the nearest EXISTING ancestor of the
# target, and the arming block reads the decision instead of re-testing.
#
#   ARM_DECISION=arm          the target is (or will be) its own worktree top
#   ARM_DECISION=skip-norepo  no repository here: stamp, say NOT ARMED loudly
#   ARM_DECISION=skip-subdir  inside a worktree but below its top: stamp the
#                             files, NEVER touch config, say NOT ARMED loudly
#                             with the reason (git resolves hooks at the top,
#                             so arming here is either inert or a displacement
#                             of the parent repository layer)
ARM_PROBE="$TARGET"
while [[ ! -d "$ARM_PROBE" && "$ARM_PROBE" != "/" && -n "$ARM_PROBE" ]]; do
  ARM_PROBE="$(dirname -- "$ARM_PROBE")"
done
BOUNDARY_UNSAFE="$(setlist_boundary_dir_unsafe "$TARGET" 2>/dev/null)"
[[ -z "$BOUNDARY_UNSAFE" ]] || die "[ST-PATH-UNSAFE] refusing to stamp: $(printf '%s' "${BOUNDARY_UNSAFE% Remove the symlink, or point core.hooksPath at a real .githooks.}" | tr '\n\r\t' '   ' | tr -d '\000-\037\177') Nothing has been written." "remove the .githooks symlink, then run the stamp again."
if git -C "$ARM_PROBE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TARGET_TOP="$(git -C "$ARM_PROBE" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: an empty top mismatches below and the arm is skipped, never performed blind
  GIT_DIR_HERE="$(git -C "$ARM_PROBE" rev-parse --git-dir 2>/dev/null || true)"       # fail-open-ok: both empty compares equal; the top test still governs
  GIT_COMMON_HERE="$(git -C "$ARM_PROBE" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: same
  # Compared as DIRECTORIES (-ef), never as strings, for the reason the refresh twin
  # test gives: a target typed in another case on a filesystem that
  # folds case is the same directory as the git top. A target that does not exist yet
  # cannot be the top.
  if [[ -z "$TARGET_TOP" ]] || ! [[ -d "$TARGET" && "$TARGET_TOP" -ef "$TARGET" ]]; then
    ARM_DECISION=skip-subdir
  elif [[ -n "$GIT_DIR_HERE" && -n "$GIT_COMMON_HERE" && "$GIT_DIR_HERE" != "$GIT_COMMON_HERE" ]]; then
    # A LINKED worktree shares its config with the main
    # worktree, so arming from here repoints the MAIN worktree hooks while
    # the guard, anchored at the linked top, sees nothing to displace. Its
    # own decision value, because the below-top message would tell a linked-worktree
    # operator to go to the top they are already at.
    ARM_DECISION=skip-linked
  else
    ARM_DECISION=arm
    CHAIN_MODE=0; CHAIN_VALUE=""; CHAIN_DIR=""; CHAIN_NAMES=""
    FOREIGN_HOOKSPATH="$(foreign_hookspath "$TARGET")"
    # core.hooksPath is REPOSITORY TEXT: git stores
    # whatever `git config` was given, a newline included, and a message that printed it whole
    # would let a value put a line of its own choosing on stderr. The value is printed through the
    # bound of the stamp itself (the path set, 80 characters), computed once here and used by
    # every message; the LOGIC keeps reading FOREIGN_HOOKSPATH. The stamp and the refresh carry the same
    # expression, and the suite pins the pair.
    FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "$FOREIGN_HOOKSPATH")"
    if [[ -n "$FOREIGN_HOOKSPATH" && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
      FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")" 2>/dev/null | tr '\n' ' ')"
      # The printed form beside it: read NUL-delimited, each name bounded.
      FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")" 2>/dev/null || true)" # fail-open-ok: display only
      # WHICH OF THE TWO SHAPES THIS IS. The ownership test decides by BYTES,
      # deliberately, so a CUSTOMISED Setlist hook and a foreign file under a
      # Setlist name are one thing to it, and refusing is right for both. The
      # reason differs: when git already runs the .githooks of Setlist itself and every
      # objected-to file carries a stamped hook name, the displacement story
      # (move the checks of another tool) answers a question nobody asked. The shape
      # test and the second reason are those of the refresh (scripts/refresh-instance.sh),
      # with two words of the stamp itself, and the suite holds them equal.
      # Each name is read whole, so a name carrying a newline is one name and never reads as two.
      SD2_OURS_EDITED=0
      if setlist_names_githooks "$TARGET" "$FOREIGN_HOOKSPATH" \
         && setlist_runs_githooks "$TARGET" \
         && setlist_foreign_only_delivered "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")"; then
        SD2_OURS_EDITED=1
      fi
      if [[ "$SD2_OURS_EDITED" -eq 1 ]]; then
        die "[ST-HOOKSPATH-FOREIGN] refusing to arm: the hook layer git already runs from, $FOREIGN_HOOKSPATH_SHOWN, is Setlist's own directory, and these file(s) in it do not match any Setlist release byte for byte: $FOREIGN_HOOK_NAMES_SHOWN. \
That is what a customised stamped hook looks like (the edition's Part 8c calls it a fork to surface), and it is also what a foreign file under a Setlist name looks like: this check decides by BYTES, deliberately, and cannot tell the two apart. Stamping would replace them either way. Nothing has been written. Re-running with SETLIST_ADOPT_HOOKSPATH=1 also clears this, and is the repository owner's decision: it replaces those files with this plugin's versions (each previous file kept as .setlist-backup)." "move the listed files out of .githooks/ (keep your changes in a hook of your own), then run the stamp again."
      fi
      # CHAIN RATHER THAN REFUSE, so another hook manager keeps running,
      # the refresh rule through the shared helpers: a layer this stamp can see is
      # chained (recorded as "hooks_chain" in .claude/sdd.json, pass-throughs under the
      # other hook names it carries); a layer it cannot see still refuses.
      # The arming target is asked first (the refresh says why): a
      # .githooks holding a file that is not from Setlist is not chained, and the refusal
      # below names it.
      CHAIN_DIR="$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")"
      if [[ -n "$(setlist_arming_target_foreign "$TARGET")" ]]; then
        FOREIGN_HOOKSPATH_SHOWN='".githooks"'
        FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$TARGET" .githooks)" 2>/dev/null | tr '\n' ' ')" # fail-open-ok: an empty list prints "unresolvable" in the refusal, which still refuses
        FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$TARGET" .githooks)" 2>/dev/null || true)" # fail-open-ok: display only
        CHAIN_DIR=""
      fi
      if [[ -n "$CHAIN_DIR" ]] && setlist_chainable "$TARGET" "$CHAIN_DIR"; then
        CHAIN_MODE=1
        CHAIN_VALUE="$(setlist_chain_value "$TARGET")"
        CHAIN_NAMES="$(setlist_chain_passthrough_names "$CHAIN_DIR" | tr '\n' ' ')"
      else
        # The list as the refusal printed it, a blank after the last name, or unresolvable when there is none.
        FOREIGN_HOOK_NAMES_DIE="unresolvable"; [[ -z "$FOREIGN_HOOK_NAMES" ]] || FOREIGN_HOOK_NAMES_DIE="$FOREIGN_HOOK_NAMES_SHOWN "
        die "[ST-HOOKSPATH-FOREIGN] refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, $FOREIGN_HOOKSPATH_SHOWN (foreign: $FOREIGN_HOOK_NAMES_DIE), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from $FOREIGN_HOOKSPATH_SHOWN with it (gitleaks, detect-secrets and commit-msg validation are \
commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Nothing has been written. Re-running with SETLIST_ADOPT_HOOKSPATH=1 also clears this, and is the repository owner's decision: it displaces $FOREIGN_HOOKSPATH_SHOWN, and whatever runs from it stops running." "put the hooks that are not Setlist's in a directory of their own outside .githooks/ that the stamp can read (where core.hooksPath names a directory that is missing, install or repair the tool that owns it), point core.hooksPath at that directory, then run the stamp again; the stamp chains a layer it can read."
      fi
    fi
  fi
else
  [[ ! -e "$ARM_PROBE/.git" ]] || die "[ST-GIT-FAILED] git does not read the repository at $TARGET_SHOWN, so whether its hooks can be armed is not known. Nothing has been written." "run git status there to see the error, then run the same command again."
  ARM_DECISION=skip-norepo
fi
# THE SET OR NOTHING WHERE NOTHING IS ARMED: below the top and in a linked
# worktree the six arrive as at the top, the settings never; a .githooks/ there holding a hook under a
# delivered name that is not from Setlist (a live per-worktree layer) gets none of
# them, named, unless SETLIST_ADOPT_HOOKSPATH=1.
SET_FOREIGN=""
if [[ "$ARM_DECISION" == skip-subdir || "$ARM_DECISION" == skip-linked ]] && [[ "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  SET_FOREIGN="$(setlist_foreign_delivered "$TARGET/.githooks" 2>/dev/null | tr '\n' ' ')"
fi

# --- the record scripts/unstamp.sh reads ----------------------------
#
# The stamp writes .claude/stamp-record.json as its last write: every path it
# wrote with its git blob id, the directories it created, and the backups it
# kept. Without it the files of a retrofit itself cannot be told from those of the stamp (the
# skip rule below leaves them), and a templated file can never be read as
# unchanged. The directories are probed HERE, before the first write, because
# a directory the stamp creates cannot be told from one that was there after.
REC_PATH=".claude/stamp-record.json"
REC_DIR_CANDS=""
rec_add_dirs() { # rec_add_dirs <relative dir>: it and its ancestors below the target
  local d="$1"
  while [[ -n "$d" && "$d" != "." && "$d" != "/" ]]; do
    REC_DIR_CANDS="$REC_DIR_CANDS$d"$'\n'
    d="$(dirname -- "$d")"
  done
}
for entry in "${PLAN[@]}"; do rec_add_dirs "$(dirname -- "${entry#*	}")"; done
rec_add_dirs specs; rec_add_dirs .claude/hooks; rec_add_dirs steering; rec_add_dirs journal
if [[ "$MODE" == "new" ]]; then rec_add_dirs "$SRC_ROLE"; rec_add_dirs "$TESTS_ROLE"; fi
STAMP_NEW_DIRS=""
while IFS= read -r __d; do
  [[ -n "$__d" ]] || continue
  [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] || STAMP_NEW_DIRS="$STAMP_NEW_DIRS$__d"$'\n'
done < <(printf '%s' "$REC_DIR_CANDS" | LC_ALL=C sort -u)
WRITTEN=()

# --- spelling pre-flight -------------------------------------------------------

# EVERY DIRECTORY THE STAMP WRITES INTO IS SPELLED ON DISK AS THE HOOKS READ IT. On a filesystem that
# folds case, a tracked Specs/ answers for specs/, so specs/STATUS.md would land in Specs/ and git would
# record it as Specs/STATUS.md, where every hook reads specs/ case-exactly: the instance would read armed
# while its spec checks read nothing. Each directory of each path written is read against the entries
# of its parent directory before the first write.
SPELL_DIRS=(); SPELL_LIST=""
for __sd in "${STAMP_DESTS[@]}"; do
  [[ "$__sd" == */* ]] && SPELL_DIRS+=("${__sd%/*}")
done
if [[ -d "$TARGET" ]]; then
  # sort only takes out the doubles, so where it gives nothing the list is read as it stands.
  SPELL_LIST="$(printf '%s\n' "${SPELL_DIRS[@]}" | LC_ALL=C sort -u)" && [[ -n "$SPELL_LIST" ]] || SPELL_LIST="$(printf '%s\n' "${SPELL_DIRS[@]}")"
  while IFS= read -r __sd; do
    SPELL_HIT="$(setlist_spelled_otherwise "$TARGET" "$__sd")"
    [[ -n "$SPELL_HIT" ]] || continue
    SPELL_WANT="$(setlist_shown path "${SPELL_HIT%|*}")"
    SPELL_DISK="${SPELL_HIT%|*}"; SPELL_DISK="${SPELL_DISK%/*}"; [[ "$SPELL_DISK" == "${SPELL_HIT%|*}" ]] && SPELL_DISK="" || SPELL_DISK="$SPELL_DISK/"
    SPELL_DISK="$(setlist_shown path "$SPELL_DISK${SPELL_HIT#*|}")"
    die "[ST-CASE-COLLISION] refusing to stamp: this repository has $SPELL_DISK, and on this filesystem $SPELL_WANT is the same directory, so what the stamp writes there would be recorded as $SPELL_DISK, where no Setlist hook reads it, and the instance would read armed while its spec checks read nothing. Nothing has been written." "rename $SPELL_DISK with git mv (in two steps, through $SPELL_WANT.tmp, when only the case changes), then run the stamp again."
  done <<< "$SPELL_LIST"
fi

# --- collision pre-flight ------------------------------------------------------

COLLISIONS=()
for entry in "${PLAN[@]}"; do
  dest="${entry#*	}"
  [[ -e "$TARGET/$dest" ]] && COLLISIONS+=("$dest")
done
[[ -e "$TARGET/$REC_PATH" || -L "$TARGET/$REC_PATH" ]] && COLLISIONS+=("$REC_PATH")
[[ -e "$TARGET/specs/TEMPLATE.md" ]] && COLLISIONS+=("specs/TEMPLATE.md")
for __ef in "${EDITION_FILES[@]}"; do
  [[ -e "$TARGET/$__ef" ]] && COLLISIONS+=("$__ef")
done

if [[ "$MODE" == "new" && ${#COLLISIONS[@]} -gt 0 ]]; then
  # A LIST: the head through the printer, then one bounded line per file, then the Next line.
  slh_say 2 stamp.sh "[ST-TARGET-NOT-EMPTY] refusing to overwrite existing files (mode=new stamps onto an empty directory):"
  for __c in "${COLLISIONS[@]}"; do printf '  %s\n' "$(slh_bound text "$__c")" >&2; done
  printf '%s\n' "Next: run /setlist:retrofit in this directory, which stamps onto a project that already has files." >&2
  STAMP_SAID=1; exit 1
fi

skip() { # skip <dest> -> 0 if this dest collided in retrofit mode
  local d
  for d in ${COLLISIONS[@]+"${COLLISIONS[@]}"}; do
    [[ "$d" == "$1" ]] && return 0
  done
  return 1
}

# A KEPT CONFIG KEEPS ITS PROFILE, so the stamp reads it with the reader the refresh uses and refuses
# before any write whenever the answers name another set: the files written and the set recorded agree.
# A kept file that does not read as a JSON object records no profile; the full set stamps over it as
# before, and only an answer of solo, which could not be recorded in it, is refused.
# A KEPT RECORD OF THE FORGE CHECK ALONE names the five files of that add and no more; a stamp kept beside it would
# leave a record that says forge over a larger set, and the remove would read the instance by it. Refused before
# any write. The mode is read without its case or any blank, since a hand that wrote Forge meant the same add.
kept_unread() { # kept_unread <rel>: no word came from a kept file; it goes on only where jq says the file is not JSON
  setlist_no_json "$TARGET/$1" || die "[ST-CONFIG-UNREADABLE] refusing to stamp: the kept $1 could not be read, so what this repository records of its set is unknown. Nothing has been written." "run jq . $1 to see why, then run the stamp again."
}
KEPT_MODE=""
if [[ "${GROW_FORGE:-0}" -ne 1 ]] && skip "$REC_PATH"; then
  KEPT_MODE="$(jq -r '(if type == "object" then (.mode | strings | ascii_downcase | gsub("[[:space:]]"; "")) else empty end) // "no mode"' "$TARGET/$REC_PATH" 2>/dev/null)" || [[ "$KEPT_MODE" == *forge* ]] || KEPT_MODE="" # fail-open-ok: no word refuses on the next line
  [[ -n "$KEPT_MODE" ]] || kept_unread "$REC_PATH"
  KEPT_MODE="${KEPT_MODE//no mode$'\n'/}"; KEPT_MODE="${KEPT_MODE%$'\n'no mode}" # one answer for each document, those with no mode passed over
fi
if [[ "$KEPT_MODE" == forge ]]; then
  die "[ST-FORGE-RECORD-KEPT] refusing to stamp: the kept .claude/stamp-record.json records the forge check alone, and a stamp kept beside it would leave that record over a larger set. Nothing has been written." "with .claude/sdd.json recording \"profile\": \"forge\" as the add wrote it (git log -p -- .claude/sdd.json shows it), run /setlist:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b); /setlist:upgrade grow then takes the solo instance to the full set."
fi
KEPT_OBJECT=""
if skip ".claude/sdd.json"; then
  KEPT_OBJECT="$(jq 'type == "object"' "$TARGET/.claude/sdd.json" 2>/dev/null)" || KEPT_OBJECT="" # fail-open-ok: no word refuses on the next line, unless the file is not JSON
  [[ -n "$KEPT_OBJECT" ]] || kept_unread ".claude/sdd.json"
  KEPT_OBJECT="${KEPT_OBJECT##*$'\n'}"
fi
if skip ".claude/sdd.json" && [[ "$KEPT_OBJECT" != true ]]; then
  [[ "$PROFILE" == full ]] \
    || die "[ST-PROFILE-KEPT] refusing to stamp: the answers say profile=$PROFILE and the kept .claude/sdd.json does not read as a JSON object, so a retrofit, which keeps that file, could not record the profile in it. Nothing has been written." "repair .claude/sdd.json and add \"profile\": \"$PROFILE\" to it, or remove the profile line from .claude/stamp-answers.txt for the full set, then run the stamp again."
elif [[ "${GROW_FORGE:-0}" -ne 1 ]] && skip ".claude/sdd.json"; then
  KEPT_PROFILE="$(setlist_profile "$TARGET/.claude/sdd.json")" \
    || die "[ST-PROFILE-UNKNOWN] refusing to stamp: the kept .claude/sdd.json records \"profile\" as $KEPT_PROFILE, which this plugin does not read as a profile (it knows solo and forge; absent is the full set of files), and a retrofit keeps that file. Nothing has been written." "set \"profile\" in .claude/sdd.json to \"solo\" or \"forge\" as the repository was stamped (git log -p -- .claude/sdd.json shows what it recorded), or remove the key for the full set, then run the stamp again."
  [[ "$KEPT_PROFILE" != forge || "$KEPT_PROFILE" == "$PROFILE" ]] \
    || die "[ST-PROFILE-KEPT] refusing to stamp: the answers say profile=$PROFILE and the kept .claude/sdd.json records $([[ "$KEPT_PROFILE" == full ]] && printf 'no profile, so the full set of files' || printf '"profile": "%s"' "$KEPT_PROFILE"); a retrofit keeps that file, so the stamp would write one set and record the other. Nothing has been written." "run /setlist:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b); /setlist:upgrade grow then takes the solo instance to the full set."
  [[ "$KEPT_PROFILE" == "$PROFILE" ]] \
    || die "[ST-PROFILE-KEPT] refusing to stamp: the answers say profile=$PROFILE and the kept .claude/sdd.json records $([[ "$KEPT_PROFILE" == full ]] && printf 'no profile, so the full set of files' || printf '"profile": "%s"' "$KEPT_PROFILE"); a retrofit keeps that file, so the stamp would write one set and record the other. Nothing has been written." "make the two agree: for a one-person repository add \"profile\": \"solo\" to .claude/sdd.json by hand and keep profile=solo in the answers; for the full set remove the key and the profile line; then run the stamp again."
fi

# --- write pre-flight ----------------------------------------------------------

# THE STAMP CAN WRITE EVERYTHING IT IS ABOUT TO WRITE, OR WRITES NOTHING. A write refused part way, by a
# sandbox, a read-only mount, a mode bit, a file standing where a directory goes, or a link on the way,
# left files, no record and, where the refusal came after arming, the boundary set over an instance unstamp
# cannot read. So every destination this run writes is asked before the first write, through the one
# function of the delivery library the refresh asks too, fed from the list the stamp writes from:
# STAMP_DESTS less what the retrofit keeps, the hook set (unless it is withheld), the chain pass-throughs,
# and the .gitkeep of each directory created empty. Where it will arm, the git config of this clone is
# written once and read back (a probe entry, removed), and both settings are read as git will read them
# after this run writes them. Every hit is printed together, then one Next line.
STAMP_WRITES=()
skip ".claude/settings.json" || STAMP_WRITES+=(.claude/settings.json) # first, so the name the sandbox protects is asked as itself
for entry in "${PLAN[@]}"; do
  dest="${entry#*	}"
  case "$dest" in .githooks/*|.claude/settings.json) continue ;; esac
  skip "$dest" || STAMP_WRITES+=("$dest")
done
for dest in "specs/TEMPLATE.md" "${EDITION_FILES[@]}" "$REC_PATH"; do
  skip "$dest" || STAMP_WRITES+=("$dest")
done
# All six are asked, a file that already holds these bytes too, which is then not written; a chain path already
# there is left as it is, so it is not asked.
if [[ -z "$SET_FOREIGN" ]]; then
  for __e in "${SETLIST_HOOK_SET[@]}"; do STAMP_WRITES+=("${__e%%:*}"); done
fi
if [[ "${CHAIN_MODE:-0}" -eq 1 && "$ARM_DECISION" != skip-subdir && "$ARM_DECISION" != skip-linked ]]; then
  for h in $CHAIN_NAMES; do [[ -e "$TARGET/.githooks/$h" || -L "$TARGET/.githooks/$h" ]] || STAMP_WRITES+=(".githooks/$h"); done
  STAMP_WRITES+=(".claude/sdd.json.stamp.$$")
fi
STAMP_DIRS=(steering journal)
[[ "$MODE" == "new" ]] && STAMP_DIRS+=("$SRC_ROLE" "$TESTS_ROLE")
for d in "${STAMP_DIRS[@]}"; do
  # A directory that already holds something (read through a link, as the write below reads it) gets no
  # .gitkeep, so nothing is written there.
  if [[ -d "$TARGET/$d" && -n "$(ls -A "$TARGET/$d" 2>/dev/null)" ]]; then continue; fi
  STAMP_WRITES+=("$d/.gitkeep")
done
PF_HITS="$(setlist_write_preflight "$TARGET" ${STAMP_WRITES[@]+"${STAMP_WRITES[@]}"})" || true # fail-open-ok: the hits are the answer, read on the next lines
if ! printf '%s' "$PF_HITS" | grep -q '^link|' && [[ -z "$SET_FOREIGN" ]]; then
  DEST_REASON="$(setlist_hook_set_unsafe "$TARGET")"
  [[ -z "$DEST_REASON" ]] || PF_HITS="${PF_HITS}hookset|$DEST_REASON"$'\n'
fi
if [[ -z "$PF_HITS" && -z "$SET_FOREIGN" ]]; then
  # The files of the set are the ones a stamp replaces: one that refuses is named before the first write.
  for __e in "${SETLIST_HOOK_SET[@]}"; do
    if [[ -f "$TARGET/${__e%%:*}" ]] && ! cmp -s "$ROOT/${__e#*:}" "$TARGET/${__e%%:*}"; then
      __h="$(setlist_replace_probe "$TARGET" "${__e%%:*}")"; [[ -z "$__h" ]] || PF_HITS="$PF_HITS$__h"$'\n'
    fi
  done
fi
if [[ -z "$PF_HITS" && "$ARM_DECISION" == arm ]]; then
  WP_ERR="$(setlist_config_probe "$TARGET")"
  if [[ -n "$WP_ERR" ]]; then
    PF_HITS="config|cannot write this clone's git config, .git/config ($(setlist_shown text "$WP_ERR"))"$'\n'
  else
    for __pair in "core.hooksPath .githooks" "merge.ff false"; do
      __h="$(setlist_config_preread "$TARGET" "${__pair% *}" "${__pair#* }")" || PF_HITS="$PF_HITS$__h"$'\n'
    done
  fi
fi
if [[ -n "$PF_HITS" ]]; then
  setlist_preflight_refusal stamp.sh "nothing has been written." "run the stamp again" "$PF_HITS"
  STAMP_SAID=1; exit 1
fi

# THE FILE THIS RETROFIT SHADOWS, SAID BEFORE THE FIRST WRITE.
# Claude Code reads AGENTS.md where a project has no CLAUDE.md, and CLAUDE.md
# where both exist, so writing CLAUDE.md into a repository that governs its agents
# through AGENTS.md alone silently demotes the instructions of the project itself. The
# stamp cannot merge them (phase 2 does, by hand); it says so, and the retrofit
# skip rule leaves AGENTS.md byte-unchanged. With a CLAUDE.md already present the
# stamp shadows nothing new, and says nothing.
if [[ "$MODE" == "retrofit" && -e "$TARGET/AGENTS.md" && ! -e "$TARGET/CLAUDE.md" ]]; then
  printf 'stamp.sh: NOTICE: this repository carries AGENTS.md and no CLAUDE.md. The retrofit writes CLAUDE.md, and Claude Code reads CLAUDE.md where both exist, so your AGENTS.md will be shadowed: it stops being what Claude Code loads (agents that read only AGENTS.md still read it). AGENTS.md is left byte-unchanged (skipped below); merge what it says into CLAUDE.md in phase 2.\n'
fi

# --- stamping ------------------------------------------------------------------

# A FILE ARRIVES WHOLE OR NOT AT ALL: written beside its place, compared, then moved in. A copy cut short in place was
# kept by the next run as a file of the project, and a session hook of a few bytes was armed.
stamp_put() { # stamp_put <abs-src> <path in the target> [<text to write in place of the source>]
  STAMP_T="$TARGET/$2.stamp.$$"
  if [[ -n "${3:-}" ]]; then { printf '%s\n' "$3" > "$STAMP_T"; } 2>/dev/null; else cp "$1" "$STAMP_T" 2>/dev/null && cmp -s "$1" "$STAMP_T"; fi \
    && mv -f -- "$STAMP_T" "$TARGET/$2" 2>/dev/null && return 0
  die "[ST-WRITE-FAILED] could not write $2 whole, so it is not there; the files before it are." "check the free space and that its directory is writable (df -h . and ls -ld .), then run /setlist:retrofit here to finish."
}
stamp_tmpl() { # stamp_tmpl <abs-src> <path in the target>
  local content
  content="$(<"$1")"
  # Conditional lines first: keep (marker stripped) or drop whole lines.
  if [[ "$OPUSPLAN" == "yes" ]]; then
    content="$(printf '%s\n' "$content" | sed 's/^{{IF:OPUSPLAN}}//')"
  else
    # fail-open-ok: grep exits 1 when every line is filtered out, which is a
    # legitimate result here (a template that is entirely conditional).
    content="$(printf '%s\n' "$content" | grep -v '^{{IF:OPUSPLAN}}' || [[ $? -eq 1 ]])"
  fi
  # The em-dash switch picks one of two golden-rule lines; the other is dropped whole.
  local em_keep=EMDASH em_drop=NOEMDASH
  [[ "$EMDASH_SCAN" == yes ]] || { em_keep=NOEMDASH; em_drop=EMDASH; }
  # fail-open-ok: grep exits 1 when every line is filtered out, a legitimate result for a template
  content="$(printf '%s\n' "$content" | grep -v "^{{IF:$em_drop}}" | sed "s/^{{IF:$em_keep}}//" || [[ $? -eq 1 ]])"
  [[ -n "$content" ]] || die "[ST-TOOL-MISSING] a template of the plugin could not be read through grep and sed, so the file it makes is not written; the files before it are." "run echo x | grep x and echo x | sed s/x/y/ here to see which fails, then run /setlist:retrofit here to finish."
  # Placeholders, ONE PASS, a value never rescanned. The
  # nine placeholders were replaced one after another with ${content//pat/$VAR}, so a value that
  # itself carried a later placeholder was expanded again: project_name "Evil {{STACK}} end" was
  # stamped "Evil node end". The scan takes the text before the next "{{" into the output, then either
  # the value of one placeholder or the two characters "{{" themselves, and never reads the output again.
  # Parameter expansion only: no regex, no external process, the same on bash 3.2, 5 and Git Bash.
  local out="" rest="$content" head
  while [[ "$rest" == *'{{'* ]]; do
    head="${rest%%'{{'*}"
    out="$out$head"
    rest="${rest#"$head"}"
    case "$rest" in
      '{{PROJECT_NAME}}'*)   out="$out$PROJECT_NAME";   rest="${rest#'{{PROJECT_NAME}}'}" ;;
      '{{STACK}}'*)          out="$out$STACK";          rest="${rest#'{{STACK}}'}" ;;
      '{{WORKING_MODE}}'*)   out="$out$WORKING_MODE";   rest="${rest#'{{WORKING_MODE}}'}" ;;
      '{{SRC_ROLE}}'*)       out="$out$SRC_ROLE";       rest="${rest#'{{SRC_ROLE}}'}" ;;
      '{{TESTS_ROLE}}'*)     out="$out$TESTS_ROLE";     rest="${rest#'{{TESTS_ROLE}}'}" ;;
      '{{TRUNK}}'*)          out="$out$TRUNK";          rest="${rest#'{{TRUNK}}'}" ;;
      '{{STAMP_DATE}}'*)     out="$out$STAMP_DATE";     rest="${rest#'{{STAMP_DATE}}'}" ;;
      '{{EDITION_FILE}}'*)   out="$out$EDITION_FILE";   rest="${rest#'{{EDITION_FILE}}'}" ;;
      '{{PLUGIN_VERSION}}'*) out="$out$PLUGIN_VERSION"; rest="${rest#'{{PLUGIN_VERSION}}'}" ;;
      *)                     out="$out{{";              rest="${rest#'{{'}" ;;
    esac
  done
  content="$out$rest"
  stamp_put "$1" "$2" "$content"
}

#.claude/sdd.json IS BUILT, NOT SUBSTITUTED. The template parses as JSON as it stands, each placeholder
# being a JSON string, so jq reads it and sets the four values that land in the
# file, each by --arg: a value is data to jq and can never become syntax. The
# template stays the one copy of the file shape (jq -n would be a second).
# Then read back, as the refresh reads back its own jq write: a jq that exits
# 0 with other bytes refuses too. The plugin version is left out here and written only once the hook
# set is delivered and every one of the six carries the bytes of this plugin (below the chain record).
stamp_sdd_json() { # stamp_sdd_json <abs-src> <abs-dest>
  local field want got
  # A VALUE THAT MAY BEGIN WITH A SLASH REACHES jq WITHOUT IT, and the filter puts it back: under Git for
  # Windows a native jq receives an argument that begins with a slash as a Windows path (/c/x as C:/x).
  # Each is handed over with its leading slashes removed and their number beside it.
  local pm_s="${PLANNING_MODEL%%[!/]*}" em_s="${EXECUTION_MODEL%%[!/]*}" ss_s="${SYSTEM_SPEC%%[!/]*}" ue_s="${USER_EMAIL%%[!/]*}"
  jq --arg src "$SRC_ROLE" --arg tests "$TESTS_ROLE" --arg trunk "$TRUNK" \
    --arg pm "${PLANNING_MODEL#"$pm_s"}" --argjson pmn "${#pm_s}" --arg em "${EXECUTION_MODEL#"$em_s"}" --argjson emn "${#em_s}" \
    --arg ss "${SYSTEM_SPEC#"$ss_s"}" --argjson ssn "${#ss_s}" --arg ed "$EMDASH_SCAN" --arg pf "$PROFILE" --arg ue "${USER_EMAIL#"$ue_s"}" --argjson uen "${#ue_s}" \
    'def sl($n): if $n > 0 then ([range($n) | "/"] | add) else "" end;
     (sl($pmn) + $pm) as $pm | (sl($emn) + $em) as $em | (sl($ssn) + $ss) as $ss | (sl($uen) + $ue) as $ue
     | .roles.src = $src | .roles.tests = $tests | .trunk = $trunk | del(.plugin.version) | .scans = {emdash: ($ed == "yes")}
     | ({planning: $pm, execution: $em} | with_entries(select(.value != ""))) as $m
     | if ($m | length) > 0 then .models = $m else . end
     | if $ss != "" then .system_spec = $ss else . end
     | if $ue != "" then .identity = ((.identity // {}) + {user_email: $ue}) else . end
     | if $pf != "full" then .profile = $pf else . end' \
    "$1" > "$2" \
    || die "[ST-WRITE-FAILED] could not build .claude/sdd.json from templates/claude/sdd.json.tmpl with jq; nothing has been written." "check that jq runs (jq --version), then run the stamp again."
  for field in roles.src roles.tests trunk plugin.version scans.emdash $([[ -n "$SYSTEM_SPEC" ]] && printf 'system_spec') $([[ -n "$USER_EMAIL" ]] && printf 'identity.user_email') $([[ -n "$PLANNING_MODEL" ]] && printf 'models.planning') $([[ -n "$EXECUTION_MODEL" ]] && printf 'models.execution') $([[ "$PROFILE" != full ]] && printf 'profile'); do
    case "$field" in
      roles.src) want="$SRC_ROLE" ;;
      roles.tests) want="$TESTS_ROLE" ;;
      trunk) want="$TRUNK" ;;
      plugin.version) want="null" ;;
      scans.emdash) want="$([[ "$EMDASH_SCAN" == yes ]] && printf true || printf false)" ;;
      system_spec) want="$SYSTEM_SPEC" ;;
      identity.user_email) want="$USER_EMAIL" ;;
      models.planning) want="$PLANNING_MODEL" ;;
      models.execution) want="$EXECUTION_MODEL" ;;
      profile) want="$PROFILE" ;;
    esac
    got="$(jq -r ".$field" "$2" 2>/dev/null || true)" # fail-open-ok: an unreadable file reads empty and differs, which refuses below
    [[ "$got" == "$want" ]] \
      || die "[ST-WRITE-FAILED] .claude/sdd.json, built before the first write, does not read back: .$field is $(LC_ALL=C; slh_bound name "$got"), the stamp asked for $(LC_ALL=C; slh_bound name "$want"); nothing has been written." "check the jq on PATH (jq --version, and which jq), then run the stamp again."
  done
}

# .claude/sdd.json IS BUILT AND READ BACK BEFORE THE FIRST WRITE, outside the target, in a directory of
# its own that is removed on every way out; a jq that cannot build it, or one that hands back other bytes
# (a native jq under Git for Windows given a path-shaped value), refuses with nothing written.
# WHAT THIS RUN WROTE IS RECORDED, HOWEVER THE RUN ENDS: added to the record an earlier run left, or in a new one, by
# the last step of a run that finishes and by the exit trap of one that stops after its first write. A record that
# named only the last run left the files of the one before it to nobody.
stamp_cfg() {
  if slh_git_z "$TARGET" config --local -z --get "$1"; then [[ "${#SLH_Z[@]}" -eq 0 ]] || return 0
  elif [[ "$SLH_Z_RC" -eq 1 ]]; then return 1; fi
  die "[ST-GIT-FAILED] git did not read $1 in the config of $TARGET_SHOWN, so the value to restore is not known and the git-hook boundary is NOT ARMED. The files above are stamped and named in $REC_PATH." "run git config --local --list here to see the error, then run /setlist:retrofit here to finish."
}
stamp_record() {
  local p b out old='{}' files="" backups="" st=0
  STAMP_REC_DUE=0; [[ ${#WRITTEN[@]} -gt 0 ]] || return 0
  for p in "${WRITTEN[@]}"; do
    b="$(git hash-object --no-filters -- "$TARGET/$p")" && [[ -n "$b" ]] \
      || die "[ST-WRITE-FAILED] could not read the blob id of $p for $REC_PATH; the files above are stamped, and scripts/unstamp.sh will read this instance as stamped without a record." "run git hash-object --no-filters -- $p in the target to see the failure."
    files="$files$p"$'\t'"$b"$'\n'
    b="$(setlist_backups_of "$TARGET" "$p")"; [[ -z "$b" ]] || backups="$backups$b"$'\n'
  done
  if [[ -f "$TARGET/$REC_PATH" ]]; then
    old="$(cat -- "$TARGET/$REC_PATH")"
    jq -Rse 'try (fromjson | .record == 1 and (.files | type) == "object" and (.dirs | type) == "array") catch false' <<< "$old" >/dev/null 2>&1 || st=$? # 1 is a text that is no record; a jq that failed is refused below
    if [[ "$st" -eq 1 ]]; then
      slh_say 2 stamp.sh "[ST-CONFIG-UNREADABLE] $REC_PATH could not be read as the record a stamp writes, so it is left as it is and does not name the files this run wrote. Next: run jq . $REC_PATH to see why, restore it as the stamp wrote it (git log -p -- $REC_PATH shows it), then run /setlist:retrofit here again."
      return 0
    fi
  fi
  out="$TARGET/$REC_PATH.stamp.$$"
  { mkdir -p "$TARGET/.claude" && jq -n --argjson old "$old" --arg v "$PLUGIN_VERSION" --arg mode "$MODE" --arg arm "$ARM_DECISION" \
      --arg files "$files" --arg dirs "$STAMP_NEW_DIRS" --arg backups "$backups" \
      'def lines: split("\n") | map(select(. != ""));
       {record: 1, plugin_version: $v, mode: $mode, arm: $arm} + $old
       | .files = ((.files // {}) + ([$files | lines[] | split("\t") | {(.[0]): .[1]}] | add // {}))
       | .dirs = (((.dirs // []) + ($dirs | lines)) | unique) | .backups = (((.backups // []) + ($backups | lines)) | unique)' > "$out" \
    && jq -e --arg files "$files" '.record == 1 and (.files as $f | all($files | split("\n")[] | select(. != "") | split("\t"); $f[.[0]] == .[1]))' "$out" >/dev/null 2>&1 \
    && mv "$out" "$TARGET/$REC_PATH"; } \
    || { rm -f "$out"; die "[ST-WRITE-FAILED] could not write $REC_PATH; the files above are stamped, and scripts/unstamp.sh will read this instance as stamped without a record." "check that .claude/ in the target is writable (ls -ld .claude)."; }
}
if ! skip ".claude/sdd.json"; then
  CONFIG_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/setlist-stamp.XXXXXX")" \
    || die "[ST-NO-TMPDIR] could not make a temporary directory to build .claude/sdd.json in; nothing has been written." "point TMPDIR at a writable directory, then run the stamp again."
  for entry in "${PLAN[@]}"; do
    [[ "${entry#*	}" == ".claude/sdd.json" ]] && stamp_sdd_json "$TPL/${entry%%	*}" "$CONFIG_BUILD_DIR/sdd.json"
  done
fi

STAMPED=0
SKIPPED=()
mkdir -p "$TARGET"
[[ "${GROW_FORGE:-0}" -eq 1 ]] || STAMP_REC_DUE=1 # a grow builds its own record and puts the old one back
# .claude/settings.json is written LAST of the files in the plan: it wires the session hooks, so it never
# names a hook that is not there yet.
STAMP_ORDER=()
for entry in "${PLAN[@]}"; do [[ "${entry#*	}" == .claude/settings.json ]] || STAMP_ORDER+=("$entry"); done
for entry in "${PLAN[@]}"; do [[ "${entry#*	}" != .claude/settings.json ]] || STAMP_ORDER+=("$entry"); done
for entry in "${STAMP_ORDER[@]}"; do
  src="${entry%%	*}"
  dest="${entry#*	}"
  # THE BOUNDARY FILES ARE NEVER SILENTLY KEPT: the retrofit skip rule is right
  # for READMEs and wrong for .githooks/, so the four are delivered after this loop with the audit and
  # the forge check, by the one function of the delivery library, which replaces a differing
  # file with a named backup exactly as the refresh does.
  case "$dest" in
    .githooks/*)
      [[ -z "$SET_FOREIGN" ]] || SKIPPED+=("$dest (not delivered, as the note on the hook set says)")
      continue
      ;;
    *)
      if skip "$dest"; then SKIPPED+=("$dest"); continue; fi
      ;;
  esac
  mkdir -p "$TARGET/$(dirname -- "$dest")"
  if [[ "$dest" == ".claude/sdd.json" ]]; then
    stamp_put "$CONFIG_BUILD_DIR/sdd.json" "$dest"
  elif [[ "$src" == *.tmpl ]]; then
    stamp_tmpl "$TPL/$src" "$dest"
  else
    stamp_put "$TPL/$src" "$dest"
  fi
  WRITTEN+=("$dest")
  STAMPED=$((STAMPED + 1))
done
# fail-open-ok: cosmetic, as in refresh-instance.sh; the hooks run via bash.
chmod +x "$TARGET/.claude/hooks/"*.sh 2>/dev/null || true
# NOT cosmetic: git refuses to run a hook that is not executable, and it does so
# SILENTLY. A non-executable pre-merge-commit is a boundary that reports nothing
# and stops nothing, which is the fail-open shape this whole mechanism exists to
# remove, so this one is checked rather than shrugged off.
# THE SET: the four in .githooks/ with the audit and the forge check, all six, through the
# one function of the delivery library, wherever the stamp writes, or none, named in the summary family
# the refresh prints. A file belongs to the stamp for the record when it was absent or replaced (backed up).
if [[ -n "$SET_FOREIGN" ]]; then
  printf 'stamp.sh: NONE of the hook set (the three git hooks, the library, the trunk audit and the forge check) is delivered here: .githooks/ holds %s under a delivered hook name, which is not this plugin'"'"'s (a customised hook, or another tool'"'"'s);' "${SET_FOREIGN% }"
  printf ' SETLIST_ADOPT_HOOKSPATH=1 delivers them, the previous files kept as .setlist-backup. The stamped workflow calls .claude/hooks/forge-check.sh, which is not here.\n'
else
  setlist_hook_set_state "$ROOT" "$TARGET"
  setlist_deliver_hook_set "$ROOT" "$TARGET" stamp.sh \
    || die "[ST-WRITE-FAILED] the tracked hook set was not delivered (named above); the files listed before it may already be stamped." "do what the Next line of the failure above names, then run /setlist:upgrade in this directory to finish the delivery."
  for __e in "${SETLIST_STATE[@]}"; do
    if [[ "${__e%% *}" != same || "${__e#* }" == .githooks/* ]]; then WRITTEN+=("${__e#* }"); fi
  done
fi
if [[ -d "$TARGET/.githooks" && "${ARM_DECISION:-}" != "skip-subdir" && "${ARM_DECISION:-}" != "skip-linked" ]]; then
  # The chain: the pass-through under each other hook name the
  # displaced layer carries, and the layer location recorded in .claude/sdd.json.
  if [[ "${CHAIN_MODE:-0}" -eq 1 ]]; then
    for h in $CHAIN_NAMES; do
      if [[ -e "$TARGET/.githooks/$h" || -L "$TARGET/.githooks/$h" ]]; then
        cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$TARGET/.githooks/$h" \
          || printf 'stamp.sh: .githooks/%s already exists and is not the chain pass-through; it was left as is, so the chained layer%ss %s hook runs only if that file runs it.\n' "$h" "'" "$h"
        continue
      fi
      cp "$GITHOOKS_SRC/setlist-chain-passthrough" "$TARGET/.githooks/$h" \
        || die "[ST-WRITE-FAILED] could not write the chain pass-through .githooks/$h; the chained layer's $h hook would stop running in silence." "check that .githooks/ is writable (ls -ld .githooks), then run /setlist:upgrade in this directory to finish the delivery."
      chmod +x "$TARGET/.githooks/$h" 2>/dev/null || true # fail-open-ok: the test on the next line dies unless the file is executable
      [[ -x "$TARGET/.githooks/$h" ]] || die "[ST-HOOK-NOT-EXECUTABLE] .githooks/$h (the chain pass-through) is not executable; git would skip it silently" "run chmod +x .githooks/$h here, then run /setlist:upgrade in this directory to finish the delivery."
      WRITTEN+=(".githooks/$h")
    done
    CHAIN_TMP="$TARGET/.claude/sdd.json.stamp.$$"
    { jq --arg hc "$CHAIN_VALUE" '.hooks_chain = $hc' "$TARGET/.claude/sdd.json" > "$CHAIN_TMP" \
      && jq -e --arg hc "$CHAIN_VALUE" '.hooks_chain == $hc' "$CHAIN_TMP" >/dev/null 2>&1 \
      && setlist_keep_line_ends "$TARGET/.claude/sdd.json" "$CHAIN_TMP" && mv "$CHAIN_TMP" "$TARGET/.claude/sdd.json"; } \
      || { rm -f "$CHAIN_TMP"; die "[ST-WRITE-FAILED] could not record \"hooks_chain\" in .claude/sdd.json, so the hook layer this stamp chains would stop running; the boundary is not armed. Nothing further was changed." "run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist:upgrade in this directory to finish the delivery."; }
    printf 'stamp.sh: CHAINED the hook layer that ran from %s (foreign: %s): recorded as "hooks_chain" in .claude/sdd.json; each Setlist git hook runs its hook of the same name after its own verdict%s.\n' "$FOREIGN_HOOKSPATH_SHOWN" "$FOREIGN_HOOK_NAMES_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}"
  fi
  fi

# THE VERSION IS RECORDED ONLY OVER THE SIX OF THIS PLUGIN, read at the target after the delivery through
# the reader the refresh uses, so a recorded version never claims a hook set this stamp withheld or
# failed to deliver. Otherwise .claude/sdd.json records none, and the line below names the files.
V_NOT=""; V_RECORDED=0
if ! skip ".claude/sdd.json"; then
  V_NOT="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
  if [[ -z "$V_NOT" ]]; then
    V_TMP="$TARGET/.claude/sdd.json.stamp.$$"
    { jq --arg v "$PLUGIN_VERSION" '.plugin = ((.plugin // {}) + {version: $v})' "$TARGET/.claude/sdd.json" > "$V_TMP" \
      && jq -e --arg v "$PLUGIN_VERSION" '.plugin.version == $v' "$V_TMP" >/dev/null 2>&1 \
      && mv "$V_TMP" "$TARGET/.claude/sdd.json"; } \
      || { rm -f "$V_TMP"; die "[ST-WRITE-FAILED] could not record plugin.version in .claude/sdd.json after the hook set was delivered; the files above are stamped, and this instance records no version until a refresh records it." "run /setlist:upgrade in this directory, which records the version."; }
    V_RECORDED=1
  else
    __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
    slh_line ".claude/sdd.json records no plugin version: %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Deliver them (the refresh does, and records the version), then commit." "$V_NOT"
    if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
    printf 'stamp.sh: NOTICE: %s\n' "$SLH_LINE"
  fi
fi

# specs/TEMPLATE.md: Appendix C extracted from the bundled edition at stamp
# time, unfenced (the template body between the ````markdown fences).
#
# FOUR BACKTICKS, and the toggle below counts them. The template itself now
# contains a fenced qa-pass-1 block (the structured QA verdict of Part 6), and this
# extractor is a plain TOGGLE: with a three-backtick outer fence the inner
# block opener would flip it off and the stamped template would be truncated
# mid-field, silently, in every instance created after that change. Widening
# the outer delimiter keeps the reader trivial instead of teaching it CommonMark
# nesting, which is the repair this repository has already paid for five times
# in its own report checker.
if skip "specs/TEMPLATE.md"; then
  SKIPPED+=("specs/TEMPLATE.md")
else
  mkdir -p "$TARGET/specs"
  "$SCRIPT_DIR/part.sh" appendix-c "$ROOT/setlist-operations.md" \
    | awk '/^````/ { infence = !infence; next } infence { print }' \
    > "$TARGET/specs/TEMPLATE.md" && [[ -s "$TARGET/specs/TEMPLATE.md" ]] \
    || { rm -f -- "$TARGET/specs/TEMPLATE.md"; die "[ST-EDITION-UNREADABLE] specs/TEMPLATE.md could not be taken out of Appendix C of the plugin's setlist-operations.md: that file or awk could not be read to the end. It is not written; the files before it are." "run echo x | awk 1 here, which prints x when awk works. Mend awk, or reinstall the Setlist plugin when awk works, then run /setlist:retrofit here to finish."; }
  WRITTEN+=("specs/TEMPLATE.md")
  STAMPED=$((STAMPED + 1))
fi

# The edition copy: the audit-trail rule (Part 8 Step 3), all three files.
for __ef in "${EDITION_FILES[@]}"; do
  if skip "$__ef"; then
    SKIPPED+=("$__ef")
  else
    stamp_put "$ROOT/$__ef" "$__ef"
    WRITTEN+=("$__ef")
    STAMPED=$((STAMPED + 1))
  fi
done

# The role directories (STAMP_DIRS, listed for the write pre-flight). .gitkeep only where the directory is
# (still) empty. The two role paths are created for a NEW project only: in a retrofit they
# already exist, refused above otherwise, and one may be a file.
for d in "${STAMP_DIRS[@]}"; do
  mkdir -p "$TARGET/$d"
  if [[ -z "$(ls -A "$TARGET/$d")" ]]; then touch "$TARGET/$d/.gitkeep"; WRITTEN+=("$d/.gitkeep"); fi
done

# The record, the last write to the tree, before the git config. Every value enters jq by
# --arg, and the file is read back before it is moved into place. A retrofit
# onto an instance that already carries one keeps it (the skip rule): it
# describes the stamp that wrote those files.
[[ "${GROW_FORGE:-0}" -eq 1 ]] || stamp_record
if [[ "${GROW_FORGE:-0}" -eq 1 ]]; then grow_forge_finish; fi

# Point git at the tracked hooks directory, and stop fast-forward merges.
#
# BOTH settings, and the second is not a style preference:
# a fast-forward merge fires NO git hook whatsoever, so `git merge spec/0001-x`
# walks unreviewed work onto the trunk past an otherwise airtight boundary. With
# merge.ff=false every merge creates a merge commit, which is what fires
# pre-merge-commit. The protocol of the framework itself already merges spec branches
# with --no-ff, so this makes the config agree with the practice.
#
# These are per-clone settings written to .git/config, which is NOT cloned. That
# is the residual hole core.hooksPath narrows rather than closes, and the
# Known limitations of the edition say so in those words.
# ARM, OR SAY SO. NEVER SKIP IN SILENCE.
#
# /setlist:new runs in an EMPTY directory, so a target that is not yet a work tree
# is the ordinary case, not the edge one. Skipping the two settings there in
# silence would ship every new project with .githooks/ present, core.hooksPath
# unset, and therefore NO enforcement at all, while the README says /scaffold
# arms the hooks.
#
# A delivery that could not deliver has not delivered, which is the same rule
# refresh-instance.sh already follows. When the repository exists the settings
# are written and read back; when it does not, the operator is told exactly what
# is not armed and what to run, because /scaffold creates the repository later
# and arming it there is the supported path.
if [[ ! -d "$TARGET/.githooks" && "${ARM_DECISION:-}" != "skip-subdir" && "${ARM_DECISION:-}" != "skip-linked" ]]; then
  die "[ST-ARM-FAILED] no .githooks/ was stamped, so there is no git-hook boundary to arm." "report this line, with the command that printed it, as a refusal issue in the Setlist repository."
fi
if [[ "$ARM_DECISION" == "skip-linked" ]]; then
  GH_ARMED=0
  printf '\nstamp.sh: git-hook boundary NOT ARMED. %s is a LINKED worktree: core.hooksPath\n' "$TARGET_SHOWN" >&2
  printf 'lives in the config SHARED with the main worktree, so arming from here would\n' >&2
  printf 'repoint the main worktree'"'"'s hooks while this guard cannot see that layer.\n' >&2
  printf 'The hook files were delivered here (or none, as the note on the hook set says); the two\nsettings were not. Arm from the main worktree.\n' >&2
elif [[ "$ARM_DECISION" == "skip-subdir" ]]; then
  GH_ARMED=0
  printf '\nstamp.sh: git-hook boundary NOT ARMED. %s sits BELOW the top of its git\n' "$TARGET_SHOWN" >&2
  printf 'working tree (%s), and git resolves core.hooksPath at the top, so arming here\n' "$(setlist_shown path "${TARGET_TOP:-unknown}")" >&2
  printf 'would either be inert or displace the parent repository'"'"'s own hook layer.\n' >&2
  printf 'The hook files were delivered here and stay inert; the two settings were not. To get an\n' >&2
  printf 'armed boundary, make this instance its own repository, or run Setlist from\n' >&2
  printf 'the worktree top.\n' >&2
elif [[ "$ARM_DECISION" == "arm" ]]; then
  # The way out of a run that stopped here, in the Next line of each refusal below: the files and the record
  # stay, and the two settings are set by hand once the cause is fixed.
  # THE TWO SETTINGS AS THEY STOOD BEFORE THIS STAMP, recorded in this
  # config of the clone itself, where the settings live, for scripts/unstamp.sh. Once only:
  # a re-run finds the keys and keeps the first reading, which is the one from
  # before any stamp. A clone without the keys is one unstamp cannot restore.
  # git answers 1 for a setting that is not there, and always prints one that is: any other answer was no reading.
  for __pair in "core.hooksPath hooksPath" "merge.ff mergeFf"; do
    # The value read whole through the reader family: $(...) dropped a trailing newline.
    stamp_cfg "setlist-stamp.${__pair#* }Set" && continue # each setting by itself: a run that stopped between the two has recorded one
    if stamp_cfg "${__pair% *}" && __val="${SLH_Z[0]}"; then
      git -C "$TARGET" config --local "setlist-stamp.${__pair#* }Set" true \
        && git -C "$TARGET" config --local "setlist-stamp.${__pair#* }" "$__val"
    else
      git -C "$TARGET" config --local "setlist-stamp.${__pair#* }Set" false
    fi || die "[ST-ARM-FAILED] could not record the pre-stamp ${__pair% *} in $TARGET_SHOWN's config; the git-hook boundary is NOT ARMED. The files above are stamped and named in $REC_PATH." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  done
  git -C "$TARGET" config core.hooksPath .githooks \
    || die "[ST-ARM-FAILED] could not set core.hooksPath in $TARGET_SHOWN; the git-hook boundary is NOT ARMED: the hooks are stamped but INERT." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  git -C "$TARGET" config merge.ff false \
    || die "[ST-ARM-FAILED] could not set merge.ff in $TARGET_SHOWN; the git-hook boundary is NOT ARMED: a fast-forward merge would bypass pre-merge-commit." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  # BOTH read back, as git reads them in this environment, before ARMED is printed: a config that reports
  # success and does not hold the value, or a value read after it, delivers the same unarmed boundary.
  setlist_runs_githooks "$TARGET" \
    || die "[ST-ARM-FAILED] core.hooksPath was written without error but does not read back as .githooks; the git-hook boundary is NOT ARMED: the hooks would be inert." "run git config --show-origin --get-all core.hooksPath here to find the value that wins."
  # merge.ff is read as the one value git uses, so a value read before it that does not win (a global
  # merge.ff = only) never fails the reading.
  [[ "$(setlist_config_effective_bool "$TARGET" merge.ff)" == false ]] \
    || die "[ST-ARM-FAILED] merge.ff was written without error but does not read back as false; the git-hook boundary is NOT ARMED: a fast-forward merge would bypass pre-merge-commit." "run git config --show-origin --get-all merge.ff here to find the value that wins."
  GH_ARMED=1
else
  GH_ARMED=0
  printf '\nstamp.sh: NOT ARMED. %s is not a git repository yet, so core.hooksPath and\n' "$TARGET_SHOWN" >&2
  printf 'merge.ff could NOT be set. The hooks are stamped into .githooks/ and are INERT\n' >&2
  printf 'until both are set. This is the ordinary state right after /setlist:new, and\n' >&2
  printf '/scaffold arms them when it creates the repository. If you are not running\n' >&2
  printf '/scaffold next, arm them by hand from inside the repository:\n' >&2
  printf '    git config core.hooksPath .githooks\n' >&2
  printf '    git config merge.ff false\n' >&2
fi

# --- report --------------------------------------------------------------------

# ONE COUNT, AND THE TRUNK BOUNDED. The summary
# counted the files copied from templates (STAMPED) while the last line counted the files the record names,
# so one run said 30 and then 36; both read the record set now, and the summary says so. The trunk
# name is repository text: a byte outside the path set (a bidi override git accepts in a branch name)
# is replaced with ?, as the hooks and the audit header print it, and an ordinary name keeps its bytes.
TRUNK_SHOWN="$(LC_ALL=C; v="$TRUNK"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; if [ "$b" = "$v" ] && [ "${#v}" -le 80 ]; then printf '%s' "$v"; else e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"; fi)"
STAMP_INTO="$(cd "$TARGET" 2>/dev/null && pwd)" || STAMP_INTO="$TARGET"; STAMP_INTO="${STAMP_INTO%/}"; STAMP_INTO="${STAMP_INTO##*/}"
STAMP_LINE="stamped ${#WRITTEN[@]} files into $(setlist_shown path "${STAMP_INTO:-/}")"; skip "$REC_PATH" || STAMP_LINE="$STAMP_LINE, each named in $REC_PATH"
slh_say_items 1 "stamp.sh: " "$STAMP_LINE.
answers: mode=$MODE, ui=$UI, opusplan=$OPUSPLAN, design_surface=$DESIGN_SURFACE, emdash_scan=$EMDASH_SCAN, trunk=$TRUNK_SHOWN ($TRUNK_FROM), plugin=$PLUGIN_VERSION$([[ "$V_RECORDED" -eq 1 ]] || skip .claude/sdd.json || printf ', version not recorded')$([[ "$PROFILE" == full ]] || printf ', profile=%s' "$PROFILE")"
if [[ "$MODELS_LEGACY" -eq 1 ]]; then
  echo "stamp.sh: NOTICE: the answers carry opusplan_verified, a yes or a no that names no model; it is read while the answers carry neither new key. Record the probe's ids as planning_model and execution_model (scripts/model-probe.sh prints them), so .claude/sdd.json records what each phase served."
else
  slh_say_items 1 "stamp.sh: " "recorded the served models in .claude/sdd.json: planning=${PLANNING_MODEL:-not read}, execution=${EXECUTION_MODEL:-not read}"
fi
if [[ -n "$SYSTEM_SPEC" ]]; then
  echo "stamp.sh: recorded the system spec in .claude/sdd.json: system_spec=$(LC_ALL=C; v="$SYSTEM_SPEC"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 200 ] || { b="${b:0:200}"; e="$e (cut at 200 characters)"; }; printf '"%s"%s' "$b" "$e")"
fi
if [[ ${#SKIPPED[@]} -gt 0 ]]; then
  echo "stamp.sh: skipped existing files (retrofit; phase 2 merges by hand):"
  slh_say_items 1 "  " "$(printf '%s\n' "${SKIPPED[@]}")"
fi
if [[ -n "$CO_PROJECT" ]]; then
  slh_say_items 1 "stamp.sh: " ".github/CODEOWNERS NOT delivered: the ownership file of this project is $CO_PROJECT, which a new one in .github/ would replace.
add these four lines to $CO_PROJECT under the owner of the team:"
  grep -v -e '^#' -e '^[[:space:]]*$' "$ROOT/templates/root/github/CODEOWNERS.tmpl" | sed 's/^/  /'
fi
if [[ "$PROFILE" == solo ]]; then
  if [[ -e "$TARGET/.github/CODEOWNERS" || -L "$TARGET/.github/CODEOWNERS" ]]; then
    echo "stamp.sh: profile solo: the ownership file .github/CODEOWNERS this repository has is left as it is; the advice on the four protected paths is the full set's, which /setlist:upgrade grow restores."
  elif [[ -n "$CO_OWN" ]]; then
    case "$CO_OWN" in
      docs/CODEOWNERS) echo "stamp.sh: profile solo: this project keeps its own ownership file, docs/CODEOWNERS, left as it is; the advice on the four protected paths is the full set's, which /setlist:upgrade grow restores." ;;
      *) echo "stamp.sh: profile solo: this project keeps its own ownership file, CODEOWNERS, left as it is; the advice on the four protected paths is the full set's, which /setlist:upgrade grow restores." ;;
    esac
  else
    echo "stamp.sh: profile solo: .github/CODEOWNERS, a team file that names who reviews the enforcement layer, is not written."; echo "stamp.sh: /setlist:upgrade grow takes this instance to the full set and delivers it."
  fi
fi
if [[ "${GROW_FORGE:-0}" -eq 1 ]]; then echo "stamp.sh: recorded $(setlist_shown short "${GROW_REC_N:-0}") files in .claude/stamp-record.json, those it wrote and those of the forge check it found; /setlist:remove reads it to take them out again."
else skip "$REC_PATH" || slh_say_items 1 "stamp.sh: " "the record is $REC_PATH itself, one file more; /setlist:remove reads it to take these files out again."; fi
echo "stamp.sh: phase 2 (tailored generation) still owes every [PHASE 2 SLOT] marker."
# A kept settings file that names none of the session hooks wires none of them, whatever the git boundary below says.
if skip ".claude/settings.json" && ! grep -qE '(scope-hook|regrounding-hook|stop-hook|bypass-deny)\.sh' "$TARGET/.claude/settings.json" 2>/dev/null; then
  echo "stamp.sh: the session hooks are NOT WIRED: .claude/settings.json was here and is kept, and it names none of the hooks in .claude/hooks/. They run only once phase 2 merges the wiring of templates/claude/settings.json.tmpl into it."
fi
if [[ "${GROW_FORGE:-0}" -eq 1 ]]; then grow_forge_report; fi
# The arming state is repeated at the END as well as at the moment it happens,
# because the stamp prints a lot and the one line that decides whether this
# instance has an enforcement boundary should not scroll away.
if [[ "${GH_ARMED:-0}" -eq 1 ]]; then
  echo "stamp.sh: git-hook boundary ARMED (core.hooksPath=.githooks, merge.ff=false)."
else
  if [[ "${ARM_DECISION:-}" == "skip-subdir" || "${ARM_DECISION:-}" == "skip-linked" ]]; then
    echo "stamp.sh: git-hook boundary NOT ARMED: the target sits below its worktree top or is a linked worktree, so arming would be inert or would displace the parent repository's layer (see the note above). Exit 4 states this for callers."
  else
    echo "stamp.sh: git-hook boundary NOT ARMED (no repository yet). The hooks are INERT until core.hooksPath and merge.ff are configured; /scaffold does this when it creates the repository."
  fi
if [[ "${ARM_DECISION:-}" == "skip-subdir" || "${ARM_DECISION:-}" == "skip-linked" ]]; then
  exit 4
fi
fi
STAMP_SAID=1
