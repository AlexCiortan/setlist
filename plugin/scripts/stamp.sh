#!/usr/bin/env bash

set -euo pipefail
unset SETLIST_DELIVER_OWN
shopt -u patsub_replacement 2>/dev/null || true # fail-open-ok: bash 3.2 and 4.x have no such option and refuse the name, which is the state this line wants anyway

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
STAMP_SAID=0; STAMP_SIG=""; STAMP_T=""; CONFIG_BUILD_DIR=""; STAMP_REC_DUE=0; STAMP_ARMING=0
stamp_cleanup() {
  local rc=$? cmd="${BASH_COMMAND%%[[:space:]]*}"
  trap '' INT TERM HUP # one that came while this runs would cut it short, and leave the claim and what the write check made
  if [[ -n "$CONFIG_BUILD_DIR" ]]; then rm -f -- "$CONFIG_BUILD_DIR/sdd.json" "$CONFIG_BUILD_DIR/sdd.theirs.json" "$CONFIG_BUILD_DIR/sdd.set.json" "$CONFIG_BUILD_DIR/sdd.merged.json" "$CONFIG_BUILD_DIR/stamp-record.json" "$CONFIG_BUILD_DIR/template" "$CONFIG_BUILD_DIR/asked"; rmdir -- "$CONFIG_BUILD_DIR" 2>/dev/null || true; fi # fail-open-ok: a directory something else filled is left, which is what it holds
  [[ -z "$STAMP_T" ]] || rm -f -- "$STAMP_T"
  [[ "$STAMP_REC_DUE" -eq 0 ]] || ( STAMP_REC_DUE=0; stamp_record ) || true # fail-open-ok: it said why, and the status of the run stands
  [[ -z "${SETLIST_RUN_HELD:-}" ]] || setlist_run_drop stamp.sh "$TARGET" || true # fail-open-ok: a claim that stays is one of a run that ended, and the next takes it over
  [[ "$STAMP_ARMING:$rc:$STAMP_SIG" != 1:[1-9]*: ]] || stamp_note_up 2>/dev/null || true # fail-open-ok: a note left stands, and the remove names it
  [[ "$rc:$STAMP_SAID" != 0:0 ]] || rc=1
  case "$rc:$STAMP_SAID" in 4:*|*:1) ;; *) printf 'stamp.sh: ' >&2; if declare -F setlist_stop_say >/dev/null; then setlist_stop_say "$rc" "$cmd" "$STAMP_SIG"; else printf '[ST-TOOL-MISSING] a command this script runs failed before it wrote anything.\nNext: run git --version and jq --version here, then run the same command again.\n' >&2; fi ;; esac # fail-open-ok: the status of the run stands
  exit "$rc"
}
stamp_symref() { # stamp_symref <ref> -> STAMP_SYMREF, the branch the ref points at (origin/<name> for a remote one), empty when it points at none
  local s=0; STAMP_SYMREF="$(git -C "$TARGET" symbolic-ref -q "$1" 2>/dev/null)" || s=$?
  STAMP_SYMREF="${STAMP_SYMREF#refs/heads/}"; STAMP_SYMREF="${STAMP_SYMREF#refs/remotes/}"
  [[ "$s" -ne 0 || -n "$STAMP_SYMREF" ]] && [[ "$s" -le 1 ]] \
    || die "[ST-GIT-FAILED] refusing to stamp: git did not say what $(setlist_shown path "$1") points at, so the branch this project merges onto is unknown. Nothing has been written." "run git symbolic-ref HEAD in this repository to see what fails, or set trunk= in .claude/stamp-answers.txt, then run the stamp again."
}
trap stamp_cleanup EXIT; trap 'trap "" INT TERM HUP; STAMP_SIG=INT; exit 130' INT; trap 'trap "" INT TERM HUP; STAMP_SIG=TERM; exit 143' TERM; trap 'trap "" INT TERM HUP; STAMP_SIG=HUP; exit 129' HUP

[[ $# -eq 2 ]] || die "[ST-USAGE] usage: stamp.sh <answers-file> <target-dir>" "run /setlist-sdd:new again, which writes the answers file and passes it with the target directory."
ANSWERS="$1"
TARGET="$2"; [[ "$TARGET" != -* ]] || TARGET="./$TARGET" # a dash at its head would read as an option of every tool it is handed to

SCRIPT_DIR="$(cd "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TPL="$ROOT/templates"
[[ -d "$TPL" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] templates/ not found at the plugin root ($ROOT)" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:new again."

[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Refusing to stamp." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:new again."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
declare -f ctl_bytes >/dev/null \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded but ctl_bytes is not defined; refusing to stamp with the control-character test absent." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:new again."
[[ -f "$ANSWERS" ]] || die "[ST-ARG-NOT-FOUND] answers file not found: $(setlist_shown path "$ANSWERS")" "write the answers to .claude/stamp-answers.txt (the /setlist-sdd:new interview does), then run the stamp again."
TARGET_SHOWN="$(setlist_shown path "$TARGET")"

EDITION_FILE="setlist.md"
EDITION_FILES=(setlist.md setlist-operations.md setlist-changelog.md)
for __ef in "${EDITION_FILES[@]}"; do
  [[ -f "$ROOT/$__ef" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] $__ef not found at the plugin root ($ROOT); the edition is three files" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:new again."
done

PLUGIN_VERSION="$(bash "$SCRIPT_DIR/plugin-version.sh" "$ROOT")" \
  || die "[ST-VERSION-UNREADABLE] cannot determine this plugin's version, so the instance would be stamped without one; see the message above" "do what the Next line of the message above names, then run the stamp again."


get() { # get <key> [default]
  if answered "$1"; then printf '%s' "$GOT"; else printf '%s' "${2-}"; fi
}
answered() { # answered <key> -> GOT, the value of its last line; 1 when no line gives it
  local l r=1; GOT=""
  while IFS= read -r l || [[ -n "$l" ]]; do case "$l" in "$1="*) GOT="${l#*=}"; r=0 ;; esac; done < "$ANSWERS"
  return "$r"
}

branch_twins() { # branch_twins <name> <ref prefix>... -> TWINS: empty where a branch is spelled so, else those that differ from it only in case
  local l a="$1"; shift
  l="$(git -C "$TARGET" for-each-ref --format='%(refname)' "$@" 2>/dev/null)" && { [[ -n "$l" ]] || ! git -C "$TARGET" show-ref --verify --quiet "refs/heads/$a" 2>/dev/null; } \
    && TWINS="$(TWIN_OF="$a" awk '{ sub(/^refs\/heads\//, ""); sub(/^refs\/remotes\/origin\//, ""); a = ENVIRON["TWIN_OF"] }
      $0 == "HEAD" { next } $0 == a { e = 1 } tolower($0) == tolower(a) && !s[$0]++ { m[++n] = $0 }
      END { if (!e) for (i = 1; i <= n; i++) print m[i]; print "." }' <<< "$l")" && [[ "$TWINS" == *. ]] \
    || die "[ST-GIT-FAILED] the branches of this repository could not be listed, so how the trunk is spelled is not known. Nothing has been written." "run git branch -a and echo x | awk 1 here to see which fails, then run the same command again."
  TWINS="${TWINS%.}"; TWINS="${TWINS%$'\n'}"
}

ANSWER_NAMES=" project_name stack working_mode ui planning_model execution_model design_surface emdash_scan src_role tests_role trunk sizing system_spec user_email profile mode opusplan_verified "
answers_once() { # answers_once <key> <lines> <an example line> <what no line means>
  [[ "$2" -le 1 ]] || die "[ST-ANSWER-INVALID] answers: $1 is given on $2 lines, and the stamp reads one. Nothing has been written." "keep one $1 line in .claude/stamp-answers.txt ($3, or no line for $4), then run the stamp again."
}
answers_read() {
  local l k n=0 np=0 nt=0
  while IFS= read -r l || [[ -n "$l" ]]; do
    n=$((n + 1))
    [[ "$n" -ne 1 || "$l" != $'\xef\xbb\xbf'* ]] || die "[ST-ANSWER-INVALID] answers: line 1 begins with a byte-order mark, so the key on it would not be read. Nothing has been written." "save .claude/stamp-answers.txt without the mark, as plain UTF-8, then run the stamp again."
    [[ "$l" != *$'\r' ]] || die "[ST-ANSWER-INVALID] answers: line $n ends in a carriage return, the line end of a file saved on Windows, so its value would carry it. Nothing has been written." "save .claude/stamp-answers.txt with Unix line ends, then run the stamp again."
    [[ -n "${l//[$' \t']/}" ]] || continue
    k="${l%%=*}"
    [[ "$l" == *=* && -n "$k" && "$k" != *[!abcdefghijklmnopqrstuvwxyz_]* ]] || die "[ST-ANSWER-INVALID] answers: line $n, $(setlist_shown text "${l:0:40}"), is not key=value with the key in lower case, so the stamp would pass it over. Nothing has been written." "write it as /setlist-sdd:new writes it, for example profile=solo, or remove it, then run the stamp again."
    [[ "$ANSWER_NAMES" == *" $k "* ]] || die "[ST-ANSWER-INVALID] answers: line $n names the key $(setlist_shown text "${k:0:40}"), which the stamp does not read, so the answer it was meant to give would fall to its default. Nothing has been written." "spell the key as /setlist-sdd:new writes it, or remove the line, then run the stamp again."
    case "$k" in profile) np=$((np + 1)) ;; trunk) nt=$((nt + 1)) ;; esac
  done < "$ANSWERS"
  answers_once profile "$np" "profile=solo or profile=forge" "the full set of files"
  answers_once trunk "$nt" "trunk=<branch>" "the branch the repository names"
}
answers_read
PROFILE="$(get profile full)"
! answer_ctl_bytes "$PROFILE" || die "[ST-ANSWER-INVALID] answers: profile carries a control character. Nothing has been written." "set profile in .claude/stamp-answers.txt to solo or forge as plain text, or remove the line for the full set, then run the stamp again."
case "$PROFILE" in full|solo|forge) ;; *) die "[ST-ANSWER-INVALID] answers: profile must be solo, forge or full (got '$(setlist_shown text "$PROFILE")')" "set profile in .claude/stamp-answers.txt to solo for a one-person repository, to forge for the forge check alone, or leave the line out for the full set, then run the stamp again." ;; esac

PROJECT_NAME="$(get project_name)"
STACK="$(get stack)"
WORKING_MODE="$(get working_mode)"
UI="$(get ui)"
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
SYSTEM_SPEC="$(get system_spec)"
TRUNK_ANSWER="$(get trunk)"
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

role_unclean() { # role_unclean <value> -> prints why it is not clean, or nothing
  local v="$1" seg segs
  [[ -n "$v" ]] || { printf 'it is empty'; return 0; }
  [[ "$v" != /* ]] || { printf 'it begins with /'; return 0; }
  [[ "$v" != -* ]] || { printf 'it begins with -'; return 0; }
  case "$v" in *\"*|*\'*) printf 'it contains a quote'; return 0 ;; esac
  case "$v" in *\\*) printf 'it contains a backslash'; return 0 ;; esac
  ! answer_ctl_bytes "$v" || { printf 'it contains a control character'; return 0; } # bytes, whatever the locale
  case "$v" in *'*'*|*'?'*|*'['*) printf 'it carries a glob character (* ? [), and a role path is a directory, not a pattern'; return 0 ;; esac
  [[ "$v" != */ ]] || { printf 'it ends with /'; return 0; }
  [[ "$v" != ./* ]] || { printf 'it begins with ./'; return 0; }
  case "$v" in *//*) printf 'it has an empty path segment (//)'; return 0 ;; esac
  case "$v" in *'$'*) printf 'it contains a $, and a role path is read literally, never expanded'; return 0 ;; esac
  case "$v" in :*) printf 'it begins with :, which git reads as pathspec magic'; return 0 ;; esac
  case "$(setlist_name_canon "${v%%/*}")" in
    .claude|.githooks|specs|.git)
      if [[ "$(setlist_name_canon "${v%%/*}")" == "${v%%/*}" ]]; then printf 'it names %s, a directory the stamp or git owns' "${v%%/*}"
      else printf 'it names %s, which is %s in another case, a directory the stamp or git owns' "${v%%/*}" "$(setlist_name_canon "${v%%/*}")"; fi
      return 0 ;;
  esac
  IFS=/ read -r -a segs <<< "$v"
  for seg in "${segs[@]}"; do
    [[ "$seg" != ".." ]] || { printf 'it has a .. segment'; return 0; }
    [[ "$seg" != "." ]] || { printf 'it has a . segment'; return 0; }
  done
}
for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
  [[ "$PROFILE" != forge ]] || break # the forge add writes no role
  ROLE_WHY="$(role_unclean "${pair#*=}")"
  [[ -z "$ROLE_WHY" ]] || die "[ST-ANSWER-INVALID] answers: ${pair%%=*} must be a clean relative path (non-empty, no .. \
segment, no leading /, no quote, no backslash, no control character); got $(LC_ALL=C; v="${pair#*=}"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"), and ${ROLE_WHY}. Nothing has been written." "set ${pair%%=*} in .claude/stamp-answers.txt to the directory your code lives in as a plain relative path, for example src, then run the stamp again."
done

case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
# one anyway (SLH-NO-JQ), so refusing here moves that moment to the one where
JQ_PROBE="$(jq -n 1 2>/dev/null || true)" # fail-open-ok: a jq that fails prints nothing, which fails the comparison below and refuses
[[ "$JQ_PROBE" == "1" ]] \
  || die "[ST-NO-JQ] jq is missing or not working here (jq -n 1 did not print 1). The stamp builds .claude/sdd.json with jq, and the git hooks it delivers refuse every commit without it. Nothing has been written." "install jq (brew install jq or apt-get install jq), then run the stamp again."

setlist_git_works || die "[ST-TOOL-MISSING] git is missing or not working here: it named no id for an empty input." "run git --version to see the failure, install or reinstall git, then run the same command again."

RUN_ANSWERS_BLOB="$(git hash-object --no-filters -- "$ANSWERS")"
setlist_run_claim stamp.sh "$TARGET" "$MODE" "$RUN_ANSWERS_BLOB" || { STAMP_SAID=1; exit 1; }
[[ "$SETLIST_RUN_OURS" -eq 0 ]] || STAMP_DATE="$SETLIST_RUN_DATE"
TARGET_STOOD=1; GIT_DIR_WAS="${GIT_DIR:-}"; ! setlist_run_made || { TARGET_STOOD=0; export GIT_DIR="$TARGET/.git"; }
run_ours() { [[ "$SETLIST_RUN_OURS" -eq 1 && $'\n'"$SETLIST_RUN_ABSENT" == *$'\n'"$1"$'\n'* ]]; }
run_left() {
  local f="$TARGET/.githooks/$1"
  [[ -e "$f" || -L "$f" ]] && ! { run_ours ".githooks/$1" && [[ -f "$f" && ! -L "$f" ]] && cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$f"; }
}
stamp_chain_was() { # stamp_chain_was -> the hook layer a stopped run of this stamp chained, where it armed
  setlist_runs_githooks "$TARGET" && git -C "$TARGET" config --local --get setlist-stamp.hooksChain 2>/dev/null
}
stamp_note_up() { # the last write is made: the note is taken up, and the key of the chained layer with it; 1 said
  setlist_run_done stamp.sh "$TARGET" || return 1
  [[ "${CHAIN_MODE:-0}" -eq 1 && ! -e "$TARGET/$SETLIST_RUN_NOTE" ]] || return 0
  git -C "$TARGET" config --local --unset-all setlist-stamp.hooksChain 2>/dev/null || true # fail-open-ok: the next stamp takes a key that stays before its first write
}
run_keep() { run_ours "$1/.gitkeep" && [[ ! -s "$TARGET/$1/.gitkeep" ]]; } # run_keep <dir> -> 0 while its .gitkeep is noted and holds nothing

if [[ "$PROFILE" == forge ]]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/stamp-forge.sh"
fi
if [[ "$MODE" == retrofit ]] && [[ -e "$TARGET/.claude/sdd.json" || -L "$TARGET/.claude/sdd.json" ]]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/stamp-grow.sh"
fi


PLAN=()
add() { PLAN+=("$1	$2"); }

add root/CLAUDE.md.tmpl        CLAUDE.md
add root/AGENTS.md             AGENTS.md
add root/README.md.tmpl        README.md
add root/ROADMAP.md.tmpl       ROADMAP.md
add root/DECISIONS.md.tmpl     DECISIONS.md
add root/gitignore             .gitignore
add root/env.example           .env.example
add specs/STATUS.md.tmpl       specs/STATUS.md
add claude/settings.json.tmpl  .claude/settings.json
add claude/sdd.json.tmpl       .claude/sdd.json
add claude/status.json         .claude/status.json
add claude/agents/qa-verifier.md .claude/agents/qa-verifier.md
add claude/agents/close-reviewer.md .claude/agents/close-reviewer.md
add claude/agents/spec-reader.md .claude/agents/spec-reader.md
add claude/skills/verify/SKILL.md .claude/skills/verify/SKILL.md
add hooks/scope-hook.sh        .claude/hooks/scope-hook.sh
add hooks/regrounding-hook.sh  .claude/hooks/regrounding-hook.sh
add hooks/stop-hook.sh         .claude/hooks/stop-hook.sh
add hooks/bypass-deny.sh       .claude/hooks/bypass-deny.sh
add git-hooks/pre-commit           .githooks/pre-commit
add git-hooks/pre-merge-commit     .githooks/pre-merge-commit
add git-hooks/pre-push             .githooks/pre-push
add git-hooks/setlist-hook-lib.sh  .githooks/setlist-hook-lib.sh
add root/.github/workflows/setlist-forge-check.yml  .github/workflows/setlist-forge-check.yml
CO_PROJECT=""
if [[ ! -e "$TARGET/.github/CODEOWNERS" && ! -L "$TARGET/.github/CODEOWNERS" ]]; then
  for __co in CODEOWNERS docs/CODEOWNERS; do if [[ -e "$TARGET/$__co" || -L "$TARGET/$__co" ]]; then CO_PROJECT="$__co"; break; fi; done
fi
[[ -z "$CO_PROJECT" ]] && add root/github/CODEOWNERS.tmpl  .github/CODEOWNERS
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
  [[ -f "$TPL/$src" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] template missing: templates/$src (STAMP-TREE.md and the tree disagree)" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:new again."
done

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


TRUNK=""; TRUNK_FROM="default"
_head="$(git -C "$TARGET" symbolic-ref --quiet HEAD 2>/dev/null || true)" # fail-open-ok: a detached HEAD, or no repository, names no branch; an unborn HEAD names its own
_head="${_head#refs/heads/}"
if [[ -n "$TRUNK_ANSWER" ]]; then
  TA_SHOWN="$(LC_ALL=C; v="$TRUNK_ANSWER"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e")"
  TA_PLAIN=1; ! answer_ctl_bytes "$TRUNK_ANSWER" || TA_PLAIN=0
  case "$TRUNK_ANSWER" in -*|refs/*|*[[:space:]]*) TA_PLAIN=0 ;; esac
  [[ "$TA_PLAIN" -eq 1 ]] || die "[ST-ANSWER-INVALID] answers: trunk is $TA_SHOWN, which is not a plain branch name (no refs/ path, no leading -, no space or control character). Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again."
  git check-ref-format --branch "$TRUNK_ANSWER" >/dev/null 2>&1 \
    || die "[ST-ANSWER-INVALID] answers: trunk is $TA_SHOWN, which git does not accept as a branch name. Nothing has been written." "set trunk in .claude/stamp-answers.txt to the branch this project merges onto, as git branch lists it, then run the stamp again."
  setlist_ref_there "$TARGET" "refs/heads/$TRUNK_ANSWER" || [[ "$_head" == "$TRUNK_ANSWER" ]] \
    || die "[ST-ANSWER-INVALID] answers: trunk is $TA_SHOWN, which names no local branch in this repository. Nothing has been written." "set trunk in .claude/stamp-answers.txt to a branch git branch lists here, then run the stamp again."
  TRUNK="$TRUNK_ANSWER"; TRUNK_FROM="answered"
  branch_twins "$TRUNK_ANSWER" refs/heads/
  [[ -z "$TWINS" || "$TWINS" == *$'\n'* ]] || { TRUNK="$TWINS"; TRUNK_FROM="answered as $TA_SHOWN, recorded as the branch is spelled"; }
  [[ "${GROW_TRUNK_FROM_CFG:-0}" -ne 1 ]] || TRUNK_FROM="recorded in .claude/sdd.json"
elif [[ -e "$TARGET/.git" ]] || git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  stamp_symref refs/remotes/origin/HEAD; TRUNK="${STAMP_SYMREF#origin/}"
  if [[ -n "$TRUNK" ]]; then TRUNK_FROM="from origin/HEAD"
  else
    _why=""; stamp_symref HEAD; _head="$STAMP_SYMREF"
    if [[ -n "$_head" ]]; then
      TRUNK="$_head"; TRUNK_FROM="the branch HEAD names"
      if [[ "$_head" != main && "$_head" != master ]]; then
        _others="$(git -C "$TARGET" for-each-ref --format='%(refname)' refs/heads/ 2>/dev/null)" || _others="unread"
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

declare -f hooks_layer_is_ours >/dev/null \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to stamp with the displacement guard absent." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:new again."
if [[ "$MODE" == "retrofit" ]]; then
  for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
    [[ -e "$TARGET/${pair#*=}" ]] \
      || die "[ST-ANSWER-INVALID] answers: ${pair%%=*} is $(slh_bound name "${pair#*=}"), which does not exist in this repository, and a retrofit governs the code the repository already has, so its role paths come from the tree, never from the default. \
Where your code lives in more than one directory, stamp with one and list the rest in .claude/sdd.json's \"roles\", which takes a list. A repository with no tests yet creates the directory its tests will live in first. Nothing has been written." "set ${pair%%=*} in .claude/stamp-answers.txt to a directory this repository has (git ls-files lists them), then run the stamp again."
  done
fi
# shellcheck disable=SC2034  # read by hooks_layer_is_ours in the sourced library, which is the contract the header of that file states
GITHOOKS_SRC="$TPL/git-hooks"
ARM_PROBE="$TARGET"
while [[ ! -d "$ARM_PROBE" && "$ARM_PROBE" != "/" && -n "$ARM_PROBE" ]]; do
  ARM_PROBE="$(dirname -- "$ARM_PROBE")"
done
BOUNDARY_UNSAFE="$(setlist_boundary_dir_unsafe "$TARGET" 2>/dev/null)"
[[ -z "$BOUNDARY_UNSAFE" ]] || die "[ST-PATH-UNSAFE] refusing to stamp: $(printf '%s' "${BOUNDARY_UNSAFE% Remove the symlink, or point core.hooksPath at a real .githooks.}" | tr '\n\r\t' '   ' | tr -d '\000-\037\177') Nothing has been written." "remove the .githooks symlink, then run the stamp again."
[[ "$TARGET_STOOD" -eq 1 ]] || { unset GIT_DIR; [[ -z "$GIT_DIR_WAS" ]] || export GIT_DIR="$GIT_DIR_WAS"; ARM_PROBE="$(dirname -- "${SETLIST_RUN_MADE[0]}")"; } # the directory that stood before the claim
if git -C "$ARM_PROBE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TARGET_TOP="$(git -C "$ARM_PROBE" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: an empty top mismatches below and the arm is skipped, never performed blind
  GIT_DIR_HERE="$(git -C "$ARM_PROBE" rev-parse --git-dir 2>/dev/null || true)"       # fail-open-ok: both empty compares equal; the top test still governs
  GIT_COMMON_HERE="$(git -C "$ARM_PROBE" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: same
  if [[ -z "$TARGET_TOP" ]] || ! [[ -d "$TARGET" && "$TARGET_TOP" -ef "$TARGET" ]]; then
    ARM_DECISION=skip-subdir
  elif [[ -n "$GIT_DIR_HERE" && -n "$GIT_COMMON_HERE" && "$GIT_DIR_HERE" != "$GIT_COMMON_HERE" ]]; then
    ARM_DECISION=skip-linked
  else
    ARM_DECISION=arm
    CHAIN_MODE=0; CHAIN_VALUE=""; CHAIN_DIR=""; CHAIN_NAMES=""
    FOREIGN_HOOKSPATH="$(foreign_hookspath "$TARGET")"
    FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "$FOREIGN_HOOKSPATH")"
    if [[ -n "$FOREIGN_HOOKSPATH" && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
      FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")" 2>/dev/null | tr '\n' ' ')"
      FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")" 2>/dev/null || true)" # fail-open-ok: display only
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
        FOREIGN_HOOK_NAMES_DIE="unresolvable"; [[ -z "$FOREIGN_HOOK_NAMES" ]] || FOREIGN_HOOK_NAMES_DIE="$FOREIGN_HOOK_NAMES_SHOWN "
        die "[ST-HOOKSPATH-FOREIGN] refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, $FOREIGN_HOOKSPATH_SHOWN (foreign: $FOREIGN_HOOK_NAMES_DIE), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from $FOREIGN_HOOKSPATH_SHOWN with it (gitleaks, detect-secrets and commit-msg validation are \
commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Nothing has been written. Re-running with SETLIST_ADOPT_HOOKSPATH=1 also clears this, and is the repository owner's decision: it displaces $FOREIGN_HOOKSPATH_SHOWN, and whatever runs from it stops running." "put the hooks that are not Setlist's in a directory of their own outside .githooks/ that the stamp can read (where core.hooksPath names a directory that is missing, install or repair the tool that owns it), point core.hooksPath at that directory, then run the stamp again; the stamp chains a layer it can read."
      fi
    fi
    if { [[ -z "$FOREIGN_HOOKSPATH" ]] || setlist_names_githooks "$TARGET" "$FOREIGN_HOOKSPATH"; } && [[ "$CHAIN_MODE" -eq 0 && "$SETLIST_RUN_OURS" -eq 1 ]] && run_ours .claude/sdd.json \
       && CHAIN_VALUE="$(stamp_chain_was)" && [[ -n "$CHAIN_VALUE" ]]; then
      CHAIN_DIR="$(setlist_chain_dir_of "$TARGET" "$CHAIN_VALUE")" || CHAIN_DIR="" # a name git cannot expand is refused below as a layer that is gone
      if [[ -n "$CHAIN_DIR" ]] && setlist_chainable "$TARGET" "$CHAIN_DIR"; then
        CHAIN_MODE=1; CHAIN_NAMES="$(setlist_chain_passthrough_names "$CHAIN_DIR" | tr '\n' ' ')"
        FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "${CHAIN_VALUE/#\$GIT_DIR/.git}")"
        FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$CHAIN_DIR" 2>/dev/null || true)" # fail-open-ok: display only
      elif [[ "${SETLIST_ADOPT_HOOKSPATH:-0}" != 1 ]]; then
        FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "${CHAIN_VALUE/#\$GIT_DIR/.git}")"
        die "[ST-RUN-STOPPED] refusing to finish the stopped stamp: it chained the hook layer at $FOREIGN_HOOKSPATH_SHOWN, which is not there now or cannot be read, so this run would switch those hooks off. Nothing has been written." "put $FOREIGN_HOOKSPATH_SHOWN back and run the stamp again. If its hooks are to go, run it with SETLIST_ADOPT_HOOKSPATH=1, the repository owner's decision."
      else CHAIN_VALUE=""; CHAIN_DIR=""; fi
    else CHAIN_VALUE="${CHAIN_VALUE:-}"; fi
  fi
else
  [[ ! -e "$ARM_PROBE/.git" ]] || die "[ST-GIT-FAILED] git does not read the repository at $TARGET_SHOWN, so whether its hooks can be armed is not known. Nothing has been written." "run git status there to see the error, then run the same command again."
  ARM_DECISION=skip-norepo
fi
SET_FOREIGN=""
if [[ "$ARM_DECISION" == skip-subdir || "$ARM_DECISION" == skip-linked ]] && [[ "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  SET_FOREIGN="$(setlist_foreign_delivered "$TARGET/.githooks" 2>/dev/null | tr '\n' ' ')"
fi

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
  { [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] && [[ $'\n'"$SETLIST_RUN_DIRS" != *$'\n'"$__d"$'\n'* ]] && ! setlist_run_fresh "$TARGET" "$__d"; } || STAMP_NEW_DIRS="$STAMP_NEW_DIRS$__d"$'\n'
done < <(printf '%s%s' "$REC_DIR_CANDS" "$SETLIST_RUN_DIRS" | LC_ALL=C sort -u)
WRITTEN=()


SPELL_DIRS=(); SPELL_LIST=""
for __sd in "${STAMP_DESTS[@]}"; do
  [[ "$__sd" == */* ]] && SPELL_DIRS+=("${__sd%/*}")
done
if [[ -d "$TARGET" ]]; then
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

__k=(); for __c in ${COLLISIONS[@]+"${COLLISIONS[@]}"}; do run_ours "$__c" || __k+=("$__c"); done; COLLISIONS=(${__k[@]+"${__k[@]}"})
if [[ "$MODE" == "new" && ${#COLLISIONS[@]} -gt 0 ]]; then
  slh_say 2 stamp.sh "[ST-TARGET-NOT-EMPTY] refusing to overwrite existing files (mode=new stamps onto an empty directory):"
  for __c in "${COLLISIONS[@]}"; do printf '  %s\n' "$(slh_bound text "$__c")" >&2; done
  printf '%s\n' "Next: run /setlist-sdd:retrofit in this directory, which stamps onto a project that already has files." >&2
  STAMP_SAID=1; exit 1
fi

skip() { # skip <dest> -> 0 if this dest collided in retrofit mode
  local d
  for d in ${COLLISIONS[@]+"${COLLISIONS[@]}"}; do
    [[ "$d" == "$1" ]] && return 0
  done
  return 1
}

kept_unread() { # kept_unread <rel>: no word came from a kept file; it goes on only where jq says the file is not JSON
  setlist_no_json "$TARGET/$1" || die "[ST-CONFIG-UNREADABLE] refusing to stamp: the kept $1 could not be read, so what this repository records of its set is unknown. Nothing has been written." "run jq . $1 to see why, then run the stamp again."
}
KEPT_MODE=""
if [[ "${GROW_FORGE:-0}" -ne 1 ]] && skip "$REC_PATH"; then
  KEPT_MODE="$(jq -r '(if type == "object" then (.mode | strings | ascii_downcase | gsub("[[:space:]]"; "") | select(. != "")) else empty end) // "no mode"' "$TARGET/$REC_PATH" 2>/dev/null)" || [[ "$KEPT_MODE" == *forge* ]] || KEPT_MODE="" # fail-open-ok: no word refuses on the next line
  [[ -n "$KEPT_MODE" ]] || kept_unread "$REC_PATH"
  KEPT_MODE="${KEPT_MODE//no mode$'\n'/}"; KEPT_MODE="${KEPT_MODE%$'\n'no mode}" # one answer for each document, those with no mode passed over
fi
if [[ "$KEPT_MODE" == forge ]]; then
  die "[ST-FORGE-RECORD-KEPT] refusing to stamp: the kept .claude/stamp-record.json records the forge check alone, and a stamp kept beside it would leave that record over a larger set. Nothing has been written." "with .claude/sdd.json recording \"profile\": \"forge\" as the add wrote it (git log -p -- .claude/sdd.json shows it), run /setlist-sdd:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b); /setlist-sdd:upgrade grow then takes the solo instance to the full set."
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
    || die "[ST-PROFILE-KEPT] refusing to stamp: the answers say profile=$PROFILE and the kept .claude/sdd.json records $([[ "$KEPT_PROFILE" == full ]] && printf 'no profile, so the full set of files' || printf '"profile": "%s"' "$KEPT_PROFILE"); a retrofit keeps that file, so the stamp would write one set and record the other. Nothing has been written." "run /setlist-sdd:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b); /setlist-sdd:upgrade grow then takes the solo instance to the full set."
  [[ "$KEPT_PROFILE" == "$PROFILE" ]] \
    || die "[ST-PROFILE-KEPT] refusing to stamp: the answers say profile=$PROFILE and the kept .claude/sdd.json records $([[ "$KEPT_PROFILE" == full ]] && printf 'no profile, so the full set of files' || printf '"profile": "%s"' "$KEPT_PROFILE"); a retrofit keeps that file, so the stamp would write one set and record the other. Nothing has been written." "make the two agree: for a one-person repository add \"profile\": \"solo\" to .claude/sdd.json by hand and keep profile=solo in the answers; for the full set remove the key and the profile line; then run the stamp again."
fi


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
if [[ -z "$SET_FOREIGN" ]]; then
  for __e in "${SETLIST_HOOK_SET[@]}"; do STAMP_WRITES+=("${__e%%:*}"); done
fi
if [[ "${CHAIN_MODE:-0}" -eq 1 && "$ARM_DECISION" != skip-subdir && "$ARM_DECISION" != skip-linked ]]; then
  for h in $CHAIN_NAMES; do run_left "$h" || STAMP_WRITES+=(".githooks/$h"); done
  STAMP_WRITES+=(".claude/sdd.json.stamp.$$")
fi
STAMP_DIRS=(steering journal)
[[ "$MODE" == "new" ]] && STAMP_DIRS+=("$SRC_ROLE" "$TESTS_ROLE")
for d in "${STAMP_DIRS[@]}"; do
  if [[ -d "$TARGET/$d" && -n "$(ls -A "$TARGET/$d" 2>/dev/null)" ]] && ! run_keep "$d"; then continue; fi
  STAMP_WRITES+=("$d/.gitkeep")
done
PF_HITS="$(setlist_write_preflight "$TARGET" ${STAMP_WRITES[@]+"${STAMP_WRITES[@]}"})" || true # fail-open-ok: the hits are the answer, read on the next lines
if ! printf '%s' "$PF_HITS" | grep -q '^link|' && [[ -z "$SET_FOREIGN" ]]; then
  DEST_REASON="$(setlist_hook_set_unsafe "$TARGET")"
  [[ -z "$DEST_REASON" ]] || PF_HITS="${PF_HITS}hookset|$DEST_REASON"$'\n'
fi
if [[ -z "$PF_HITS" && -z "$SET_FOREIGN" ]]; then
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

if [[ "$MODE" == "retrofit" && -e "$TARGET/AGENTS.md" && ! -e "$TARGET/CLAUDE.md" ]]; then
  printf 'stamp.sh: NOTICE: this repository carries AGENTS.md and no CLAUDE.md. The retrofit writes CLAUDE.md, and Claude Code reads CLAUDE.md where both exist, so your AGENTS.md will be shadowed: it stops being what Claude Code loads (agents that read only AGENTS.md still read it). AGENTS.md is left byte-unchanged (skipped below); merge what it says into CLAUDE.md in phase 2.\n'
fi


STAMP_ASK=0; STAMP_OTHER=""; STAMP_BEFORE="; the files before it are"
stamp_same() { # stamp_same <path in the target> -> 0 unless the note names it and it holds other bytes than STAMP_T does
  [[ ! -e "$TARGET/$1" ]] || ! run_ours "$1" || cmp -s "$STAMP_T" "$TARGET/$1" || { [[ "$1" == .claude/sdd.json ]] \
    && jq -e -n --slurpfile a "$STAMP_T" --slurpfile b "$TARGET/$1" 'def k: del(.plugin.version, .hooks_chain) | if .plugin == {} then del(.plugin) else . end; ($a[0] | k) == ($b[0] | k)' >/dev/null 2>&1; }
}
stamp_put() { # stamp_put <abs-src> <path in the target> [<text to write in place of the source>]
  STAMP_T="$TARGET/$2.stamp.$$"; [[ "$STAMP_ASK" -eq 0 ]] || { STAMP_T="$CONFIG_BUILD_DIR/asked"; rm -f -- "$STAMP_T"; } # one name for all: a copy that is read-only is not opened again
  if [[ -n "${3:-}" ]]; then { printf '%s\n' "$3" > "$STAMP_T"; } 2>/dev/null; else cp "$1" "$STAMP_T" 2>/dev/null && cmp -s "$1" "$STAMP_T"; fi \
    && { if [[ "$STAMP_ASK" -eq 1 ]]; then stamp_same "$2" || STAMP_OTHER="$STAMP_OTHER $2"; return 0; fi
      stamp_same "$2" || die "[ST-RUN-STOPPED] $2 was written or changed while this ran, so this run did not write over it; the files before it are written." "move $2 aside, then run the stamp again."; } \
    && mv -f -- "$STAMP_T" "$TARGET/$2" 2>/dev/null && return 0
  [[ "$STAMP_ASK" -eq 0 ]] || die "[ST-WRITE-FAILED] could not build $2 to compare it with the one that stands there. Nothing has been written." "check that the disk of TMPDIR is not full, then run the stamp again."
  die "[ST-WRITE-FAILED] could not write $2 whole, so it is not there; the files before it are." "check the free space and that its directory is writable (df -h . and ls -ld .), then run /setlist-sdd:retrofit here to finish."
}
stamp_tmpl() { # stamp_tmpl <abs-src> <path in the target>
  local content
  content="$(<"$1")"
  if [[ "$OPUSPLAN" == "yes" ]]; then
    content="$(printf '%s\n' "$content" | sed 's/^{{IF:OPUSPLAN}}//')"
  else
    # fail-open-ok: grep exits 1 when every line is filtered out, which is a
    content="$(printf '%s\n' "$content" | grep -v '^{{IF:OPUSPLAN}}' || [[ $? -eq 1 ]])"
  fi
  local em_keep=EMDASH em_drop=NOEMDASH
  [[ "$EMDASH_SCAN" == yes ]] || { em_keep=NOEMDASH; em_drop=EMDASH; }
  # fail-open-ok: grep exits 1 when every line is filtered out, a legitimate result for a template
  content="$(printf '%s\n' "$content" | grep -v "^{{IF:$em_drop}}" | sed "s/^{{IF:$em_keep}}//" || [[ $? -eq 1 ]])"
  [[ -n "$content" ]] || die "[ST-TOOL-MISSING] a template of the plugin could not be read through grep and sed, so the file it makes is not written$STAMP_BEFORE." "run echo x | grep x and echo x | sed s/x/y/ here to see which fails, then run /setlist-sdd:retrofit here to finish."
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

stamp_sdd_json() { # stamp_sdd_json <abs-src> <abs-dest>
  local field want got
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

stamp_cfg() {
  if slh_git_z "$TARGET" config --local -z --get "$1"; then [[ "${#SLH_Z[@]}" -eq 0 ]] || return 0
  elif [[ "$SLH_Z_RC" -eq 1 ]]; then return 1; fi
  die "[ST-GIT-FAILED] git did not read $1 in the config of $TARGET_SHOWN, so the value to restore is not known and the git-hook boundary is NOT ARMED. The files above are stamped and named in $REC_PATH." "run git config --local --list here to see the error, then run /setlist-sdd:retrofit here to finish."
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
      slh_say 2 stamp.sh "[ST-CONFIG-UNREADABLE] $REC_PATH could not be read as the record a stamp writes, so it is left as it is and does not name the files this run wrote. Next: run jq . $REC_PATH to see why, restore it as the stamp wrote it (git log -p -- $REC_PATH shows it), then run /setlist-sdd:retrofit here again."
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
stamp_one() { # stamp_one <entry of the plan>: its file, put in place, or compared while STAMP_ASK is 1
  local src="${1%%	*}" dest="${1#*	}"
  if [[ "$dest" == ".claude/sdd.json" ]]; then
    stamp_put "$CONFIG_BUILD_DIR/sdd.json" "$dest"
  elif [[ "$src" == *.tmpl ]]; then
    stamp_tmpl "$TPL/$src" "$dest"
  else
    stamp_put "$TPL/$src" "$dest"
  fi
}
stamp_spec_tmpl() { # stamp_spec_tmpl <file to build it in>
  __tpl="$(bash "$SCRIPT_DIR/part.sh" appendix-c "$ROOT/setlist-operations.md")" \
    || die "[ST-EDITION-UNREADABLE] specs/TEMPLATE.md could not be taken out of Appendix C of the plugin's setlist-operations.md, for the reason in the message above. It is not written$STAMP_BEFORE." "do what the Next line of the message above names, then run /setlist-sdd:retrofit here to finish."
  printf '%s\n' "$__tpl" | awk '/^````/ { infence = !infence; next } infence { print }' \
    > "$1" && [[ -s "$1" ]] \
    || { rm -f -- "$1"; die "[ST-EDITION-UNREADABLE] specs/TEMPLATE.md could not be taken out of Appendix C of the plugin's setlist-operations.md: that file or awk could not be read to the end. It is not written$STAMP_BEFORE." "run echo x | awk 1 here, which prints x when awk works. Mend awk, or reinstall the Setlist plugin when awk works, then run /setlist-sdd:retrofit here to finish."; }
  stamp_put "$1" specs/TEMPLATE.md; rm -f -- "$1"
}
stamp_chain_set() { # stamp_chain_set <config> <file for its rewrite>: the chain recorded in it, and read back
  jq --arg hc "$CHAIN_VALUE" '.hooks_chain = $hc' "$1" > "$2" \
    && jq -e --arg hc "$CHAIN_VALUE" '.hooks_chain == $hc' "$2" >/dev/null 2>&1
}
if ! skip ".claude/sdd.json" || [[ "$SETLIST_RUN_OURS" -eq 1 ]]; then
  CONFIG_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/setlist-stamp.XXXXXX")" \
    || die "[ST-NO-TMPDIR] could not make a temporary directory to build .claude/sdd.json in; nothing has been written." "point TMPDIR at a writable directory, then run the stamp again."
  for entry in "${PLAN[@]}"; do
    [[ "${entry#*	}" != ".claude/sdd.json" ]] || skip ".claude/sdd.json" || stamp_sdd_json "$TPL/${entry%%	*}" "$CONFIG_BUILD_DIR/sdd.json"
  done
fi

if [[ "$SETLIST_RUN_OURS" -eq 1 ]]; then
  STAMP_ASK=1; STAMP_BEFORE=", and neither is anything else"
  for entry in "${PLAN[@]}"; do
    [[ "${entry#*	}" == .githooks/* ]] || ! run_ours "${entry#*	}" || [[ ! -e "$TARGET/${entry#*	}" ]] || stamp_one "$entry"
  done
  ! run_ours specs/TEMPLATE.md || [[ ! -e "$TARGET/specs/TEMPLATE.md" ]] || stamp_spec_tmpl "$CONFIG_BUILD_DIR/template"
  for __ef in "${EDITION_FILES[@]}"; do ! run_ours "$__ef" || [[ ! -e "$TARGET/$__ef" ]] || stamp_put "$ROOT/$__ef" "$__ef"; done
  [[ -z "$STAMP_OTHER" ]] || die "[ST-RUN-STOPPED] refusing to finish the stopped stamp. These hold other bytes than this run writes there:$STAMP_OTHER. They were written or changed since the stopped run, or the trunk or the directories it reads were. Nothing has been written." "move$STAMP_OTHER aside, then run the stamp again, which finishes the stamp."
  STAMP_ASK=0; STAMP_BEFORE="; the files before it are"
  if [[ "${CHAIN_MODE:-0}" -eq 1 && -f "$CONFIG_BUILD_DIR/sdd.json" ]]; then
    stamp_chain_set "$CONFIG_BUILD_DIR/sdd.json" "$CONFIG_BUILD_DIR/sdd.set.json" && mv -f -- "$CONFIG_BUILD_DIR/sdd.set.json" "$CONFIG_BUILD_DIR/sdd.json" \
      || die "[ST-WRITE-FAILED] could not record \"hooks_chain\" in .claude/sdd.json, built before the first write; nothing has been written." "check that jq runs (jq --version) and the disk of TMPDIR is not full, then run the stamp again."
  fi
fi

RUN_ABSENT=""; RUN_OLD=(.claude/sdd.json "$REC_PATH")
for __p in ${STAMP_WRITES[@]+"${STAMP_WRITES[@]}"}; do
  case "$__p" in *.stamp.*) continue ;; esac
  RUN_OLD+=("$__p"); { [[ -e "$TARGET/$__p" || -L "$TARGET/$__p" ]] && ! run_ours "$__p"; } || RUN_ABSENT="$RUN_ABSENT$__p"$'\n'
done
[[ "$SETLIST_RUN_OURS" -eq 0 ]] || setlist_run_strays stamp.sh "$TARGET" "$SETLIST_RUN_PIDS" "${RUN_OLD[@]}"
if [[ "$ARM_DECISION" == arm && "$SETLIST_RUN_OURS" -eq 0 ]] && git -C "$TARGET" config --local --get-all setlist-stamp.hooksChain >/dev/null 2>&1; then
  git -C "$TARGET" config --local --unset-all setlist-stamp.hooksChain \
    || die "[ST-WRITE-FAILED] could not take setlist-stamp.hooksChain, which an earlier stamp left, out of the git configuration of $TARGET_SHOWN. Nothing has been written." "run git config --local --unset-all setlist-stamp.hooksChain there to see the error, then run the stamp again."
fi
setlist_run_put stamp.sh "$TARGET" "$MODE" "$RUN_ANSWERS_BLOB" "$STAMP_DATE" "$RUN_ABSENT" "$STAMP_NEW_DIRS" || { STAMP_SAID=1; exit 1; }
STAMPED=0
SKIPPED=()
mkdir -p "$TARGET"
[[ "${GROW_FORGE:-0}" -eq 1 ]] || STAMP_REC_DUE=1 # a grow builds its own record and puts the old one back
STAMP_ORDER=()
for entry in "${PLAN[@]}"; do [[ "${entry#*	}" == .claude/settings.json ]] || STAMP_ORDER+=("$entry"); done
for entry in "${PLAN[@]}"; do [[ "${entry#*	}" != .claude/settings.json ]] || STAMP_ORDER+=("$entry"); done
for entry in "${STAMP_ORDER[@]}"; do
  dest="${entry#*	}"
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
  stamp_one "$entry"
  WRITTEN+=("$dest")
  STAMPED=$((STAMPED + 1))
done
# fail-open-ok: cosmetic, as in refresh-instance.sh; the hooks run via bash.
chmod +x "$TARGET/.claude/hooks/"*.sh 2>/dev/null || true
if [[ -n "$SET_FOREIGN" ]]; then
  printf 'stamp.sh: NONE of the hook set (the three git hooks, the library, the trunk audit and the forge check) is delivered here: .githooks/ holds %s under a delivered hook name, which is not this plugin'"'"'s (a customised hook, or another tool'"'"'s);' "${SET_FOREIGN% }"
  printf ' SETLIST_ADOPT_HOOKSPATH=1 delivers them, the previous files kept as .setlist-backup. The stamped workflow calls .claude/hooks/forge-check.sh, which is not here.\n'
else
  setlist_hook_set_state "$ROOT" "$TARGET"
  setlist_deliver_hook_set "$ROOT" "$TARGET" stamp.sh \
    || die "[ST-WRITE-FAILED] the tracked hook set was not delivered (named above); the files listed before it may already be stamped." "do what the Next line of the failure above names, then run the same command again, which finishes the delivery."
  for __e in "${SETLIST_STATE[@]}"; do
    if [[ "${__e%% *}" != same || "${__e#* }" == .githooks/* ]] || run_ours "${__e#* }"; then WRITTEN+=("${__e#* }"); fi
  done
fi
if [[ -d "$TARGET/.githooks" && "${ARM_DECISION:-}" != "skip-subdir" && "${ARM_DECISION:-}" != "skip-linked" ]]; then
  if [[ "${CHAIN_MODE:-0}" -eq 1 ]]; then
    for h in $CHAIN_NAMES; do
      __f="$TARGET/.githooks/$h"; __l=0; ! run_left "$h" || __l=1
      [[ "$__l" -eq 1 ]] || cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$__f" || setlist_cp_new "$GITHOOKS_SRC/setlist-chain-passthrough" "$__f" || { [[ -e "$__f" || -L "$__f" ]] && __l=1; } \
        || die "[ST-WRITE-FAILED] could not write the chain pass-through .githooks/$h; the chained layer's $h hook would stop running in silence." "check that .githooks/ is writable (ls -ld .githooks), then run the same command again, which finishes the delivery."
      if [[ "$__l" -eq 1 ]]; then
        cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$TARGET/.githooks/$h" \
          || printf 'stamp.sh: .githooks/%s already exists and is not the chain pass-through; it was left as is, so the chained layer%ss %s hook runs only if that file runs it.\n' "$h" "'" "$h"
        continue
      fi
      chmod +x "$TARGET/.githooks/$h" 2>/dev/null || true # fail-open-ok: the test on the next line dies unless the file is executable
      [[ -x "$TARGET/.githooks/$h" ]] || die "[ST-HOOK-NOT-EXECUTABLE] .githooks/$h (the chain pass-through) is not executable; git would skip it silently" "run chmod +x .githooks/$h here, then run the same command again, which finishes the delivery."
      WRITTEN+=(".githooks/$h")
    done
    CHAIN_TMP="$TARGET/.claude/sdd.json.stamp.$$"
    { stamp_chain_set "$TARGET/.claude/sdd.json" "$CHAIN_TMP" \
      && setlist_keep_line_ends "$TARGET/.claude/sdd.json" "$CHAIN_TMP" && mv "$CHAIN_TMP" "$TARGET/.claude/sdd.json"; } \
      || { rm -f "$CHAIN_TMP"; die "[ST-WRITE-FAILED] could not record \"hooks_chain\" in .claude/sdd.json, so the hook layer this stamp chains would stop running; the boundary is not armed. Nothing further was changed." "run jq . .claude/sdd.json to see why jq cannot rewrite it, then run the same command again, which finishes the delivery."; }
    printf 'stamp.sh: CHAINED the hook layer that ran from %s (foreign: %s): recorded as "hooks_chain" in .claude/sdd.json; each Setlist git hook runs its hook of the same name after its own verdict%s.\n' "$FOREIGN_HOOKSPATH_SHOWN" "$FOREIGN_HOOK_NAMES_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}"
  fi
  fi

V_NOT=""; V_RECORDED=0
if ! skip ".claude/sdd.json"; then
  V_NOT="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
  if [[ -z "$V_NOT" ]]; then
    V_TMP="$TARGET/.claude/sdd.json.stamp.$$"
    { jq --arg v "$PLUGIN_VERSION" '.plugin = ((.plugin // {}) + {version: $v})' "$TARGET/.claude/sdd.json" > "$V_TMP" \
      && jq -e --arg v "$PLUGIN_VERSION" '.plugin.version == $v' "$V_TMP" >/dev/null 2>&1 \
      && mv "$V_TMP" "$TARGET/.claude/sdd.json"; } \
      || { rm -f "$V_TMP"; die "[ST-WRITE-FAILED] could not record plugin.version in .claude/sdd.json after the hook set was delivered; the files above are stamped, and this instance records no version until a refresh records it." "run the same command again, which records the version."; }
    V_RECORDED=1
  else
    __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
    slh_line ".claude/sdd.json records no plugin version: %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Deliver them (the refresh does, and records the version), then commit." "$V_NOT"
    if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
    printf 'stamp.sh: NOTICE: %s\n' "$SLH_LINE"
  fi
fi

if skip "specs/TEMPLATE.md"; then
  SKIPPED+=("specs/TEMPLATE.md")
else
  mkdir -p "$TARGET/specs"
  stamp_spec_tmpl "$TARGET/specs/TEMPLATE.md.add.$$"
  WRITTEN+=("specs/TEMPLATE.md")
  STAMPED=$((STAMPED + 1))
fi

for __ef in "${EDITION_FILES[@]}"; do
  if skip "$__ef"; then
    SKIPPED+=("$__ef")
  else
    stamp_put "$ROOT/$__ef" "$__ef"
    WRITTEN+=("$__ef")
    STAMPED=$((STAMPED + 1))
  fi
done

for d in "${STAMP_DIRS[@]}"; do
  mkdir -p "$TARGET/$d"
  if [[ -z "$(ls -A "$TARGET/$d")" ]]; then touch "$TARGET/$d/.gitkeep"; WRITTEN+=("$d/.gitkeep")
  elif run_keep "$d" && [[ -f "$TARGET/$d/.gitkeep" ]]; then WRITTEN+=("$d/.gitkeep"); fi
done

[[ "${GROW_FORGE:-0}" -eq 1 ]] || stamp_record
if [[ "${GROW_FORGE:-0}" -eq 1 ]]; then grow_forge_finish; fi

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
  STAMP_ARMING=1
  for __pair in "core.hooksPath hooksPath" "merge.ff mergeFf"; do
    if stamp_cfg "setlist-stamp.${__pair#* }Set" && stamp_cfg "${__pair% *}"; then # each setting by itself: a run that stopped between the two has recorded one
      if [[ "${__pair% *}" == merge.ff ]]; then [[ "${SLH_Z[0]}" != false ]] || continue
      elif setlist_names_githooks "$TARGET" "${SLH_Z[0]}"; then continue; fi
    fi
    if stamp_cfg "${__pair% *}" && __val="${SLH_Z[0]}"; then
      git -C "$TARGET" config --local "setlist-stamp.${__pair#* }" "$__val" \
        && git -C "$TARGET" config --local "setlist-stamp.${__pair#* }Set" true
    else
      git -C "$TARGET" config --local "setlist-stamp.${__pair#* }Set" false
    fi || die "[ST-ARM-FAILED] could not record the pre-stamp ${__pair% *} in $TARGET_SHOWN's config; the git-hook boundary is NOT ARMED. The files above are stamped and named in $REC_PATH." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  done
  if [[ "${CHAIN_MODE:-0}" -eq 1 ]]; then git -C "$TARGET" config --local setlist-stamp.hooksChain "$CHAIN_VALUE"
  elif stamp_cfg setlist-stamp.hooksChain; then git -C "$TARGET" config --local --unset-all setlist-stamp.hooksChain; fi \
    || die "[ST-ARM-FAILED] could not record the chained hook layer in $TARGET_SHOWN's config; the git-hook boundary is NOT ARMED. The files above are stamped and named in $REC_PATH." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  git -C "$TARGET" config core.hooksPath .githooks \
    || die "[ST-ARM-FAILED] could not set core.hooksPath in $TARGET_SHOWN; the git-hook boundary is NOT ARMED: the hooks are stamped but INERT." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  git -C "$TARGET" config merge.ff false \
    || die "[ST-ARM-FAILED] could not set merge.ff in $TARGET_SHOWN; the git-hook boundary is NOT ARMED: a fast-forward merge would bypass pre-merge-commit." "arm from inside the repository with git config core.hooksPath .githooks && git config merge.ff false (the stamped files and $REC_PATH stay as they are)."
  setlist_runs_githooks "$TARGET" \
    || die "[ST-ARM-FAILED] core.hooksPath was written without error but does not read back as .githooks; the git-hook boundary is NOT ARMED: the hooks would be inert." "run git config --show-origin --get-all core.hooksPath here to find the value that wins."
  [[ "$(setlist_config_effective_bool "$TARGET" merge.ff)" == false ]] \
    || die "[ST-ARM-FAILED] merge.ff was written without error but does not read back as false; the git-hook boundary is NOT ARMED: a fast-forward merge would bypass pre-merge-commit." "run git config --show-origin --get-all merge.ff here to find the value that wins."
  GH_ARMED=1
else
  GH_ARMED=0
  printf '\nstamp.sh: NOT ARMED. %s is not a git repository yet, so core.hooksPath and\n' "$TARGET_SHOWN" >&2
  printf 'merge.ff could NOT be set. The hooks are stamped into .githooks/ and are INERT\n' >&2
  printf 'until both are set. This is the ordinary state right after /setlist-sdd:new, and\n' >&2
  printf '/scaffold arms them when it creates the repository. If you are not running\n' >&2
  printf '/scaffold next, arm them by hand from inside the repository:\n' >&2
  printf '    git config core.hooksPath .githooks\n' >&2
  printf '    git config merge.ff false\n' >&2
fi

stamp_note_up || { STAMP_SAID=1; exit 1; }
[[ "$SETLIST_RUN_OURS" -eq 0 ]] || slh_say 1 stamp.sh "finished what a /setlist-sdd:%t that was stopped had begun: the files it wrote are named in %p with the rest." "$MODE" "$REC_PATH"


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
    echo "stamp.sh: profile solo: the ownership file .github/CODEOWNERS this repository has is left as it is; the advice on the four protected paths is the full set's, which /setlist-sdd:upgrade grow restores."
  elif [[ -n "$CO_OWN" ]]; then
    case "$CO_OWN" in
      docs/CODEOWNERS) echo "stamp.sh: profile solo: this project keeps its own ownership file, docs/CODEOWNERS, left as it is; the advice on the four protected paths is the full set's, which /setlist-sdd:upgrade grow restores." ;;
      *) echo "stamp.sh: profile solo: this project keeps its own ownership file, CODEOWNERS, left as it is; the advice on the four protected paths is the full set's, which /setlist-sdd:upgrade grow restores." ;;
    esac
  else
    echo "stamp.sh: profile solo: .github/CODEOWNERS, a team file that names who reviews the enforcement layer, is not written."; echo "stamp.sh: /setlist-sdd:upgrade grow takes this instance to the full set and delivers it."
  fi
fi
if [[ "${GROW_FORGE:-0}" -eq 1 ]]; then echo "stamp.sh: recorded $(setlist_shown short "${GROW_REC_N:-0}") files in .claude/stamp-record.json, those it wrote and those of the forge check it found."; echo "stamp.sh: /setlist-sdd:remove reads that record to take them out again."
else skip "$REC_PATH" || slh_say_items 1 "stamp.sh: " "the record is $REC_PATH itself, one file more; /setlist-sdd:remove reads it to take these files out again."; fi
echo "stamp.sh: phase 2 (tailored generation) still owes every [PHASE 2 SLOT] marker."
if skip ".claude/settings.json" && ! grep -qE '(scope-hook|regrounding-hook|stop-hook|bypass-deny)\.sh' "$TARGET/.claude/settings.json" 2>/dev/null; then
  echo "stamp.sh: the session hooks are NOT WIRED: .claude/settings.json was here and is kept, and it names none of the hooks in .claude/hooks/. They run only once phase 2 merges the wiring of templates/claude/settings.json.tmpl into it."
fi
if [[ "${GROW_FORGE:-0}" -eq 1 ]]; then grow_forge_report; fi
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
