#!/usr/bin/env bash
# unstamp.sh - take Setlist out of an instance: the reverse of scripts/stamp.sh.
#
# Usage: unstamp.sh [--dry-run | --yes] <instance-dir>
#
#   (no flag)  print the plan, then ask for "yes" before anything moves
#   --dry-run  print the plan and stop; nothing moves
#   --yes      print the plan and proceed without asking (a script, the suite)
#
# What it does, in this order, and only inside the instance it is given:
#   - the two settings the stamp wrote, core.hooksPath and merge.ff, restored to
#     what they were before the stamp where the config of this clone recorded them
#     (setlist-stamp.*), core.hooksPath to the location of a chained layer where only
#     "hooks_chain" says it, and otherwise left with the reason: it cannot know;
#     a value carrying a control character is never written, and no other key is;
#   - every file the stamp wrote removed where its bytes are unchanged since the
#     stamp (the blob id in .claude/stamp-record.json), or, for a file the stamp
#     copies byte for byte, where it equals the bytes this plugin ships;
#   - with no record, also every file whose path is one of the destinations below and
#     whose bytes are those a tagged release delivered at that path (the list of released
#     bytes beside this script); a list that cannot be read whole is not read at all;
#   - every other stamped file listed by name and left: changed since the stamp,
#     not the bytes of a release (with no record, which cannot date a change),
#     not written by the stamp, or still run by a file that stays, to a fixed point;
#   - specs/ and the status record left whole, and said so; every .setlist-backup
#     listed and left, because it holds bytes from before Setlist replaced a file;
#   - each directory the stamp created removed with rmdir when nothing is left in
#     it, and left, named, when it holds work;
#   - the record itself removed last.
# It never commits, never stages and never touches history: the removal is a
# working-tree change for you to review and commit.
#
# THE REMOVAL RULE. Every removal is `rm -f --` or `rmdir --` on ONE literal path
# below the instance. No glob, no recursive removal, no path from an unset
# variable (set -u). A path is a candidate only if it is in the stamp
# destination set written below, never because the record names it: the record
# is repository text, and a record that names another path is reported and
# ignored. Any candidate with a symlinked directory on its way, or whose parent
# resolves outside the instance, refuses the whole run before anything moves.
#
# Exit codes: 0 done (or the dry run printed); 1 a refusal, nothing changed;
# 3 not confirmed, nothing changed; 4 applied with a step that failed, named
# (the record is then kept, so a re-run can finish).

set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true # fail-open-ok: bash 3.2 and 4.x have no such option, which is the state wanted

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message and that nothing changed, then the Next text on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "unstamp.sh" "%t Nothing has been changed. Next: %t" "$1" "${2:-}"
  else printf '%s\n' "unstamp.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  UN_SAID=1; exit 1
}
# A COMMAND THAT FAILS WHERE NO LINE ANSWERS FOR IT ends this script by errexit: the way out names it, never silence.
# The older bash ends at 0 on an unset value under an exit trap, so a 0 counts only once the last line set UN_SAID.
UN_SAID=0; UN_SIG=""
un_stopped() {
  local rc=$? cmd="${BASH_COMMAND%%[[:space:]]*}"
  [[ "$rc:$UN_SAID" != 0:0 ]] || rc=1
  [[ "$UN_SAID" -eq 1 ]] || { printf 'unstamp.sh: ' >&2; if declare -F setlist_stop_say >/dev/null; then setlist_stop_say "$rc" "$cmd" "$UN_SIG"; else printf '[ST-TOOL-MISSING] a command this script runs failed before it removed anything.\nNext: run git --version and jq --version here, then run the same command again.\n' >&2; fi; } || true # fail-open-ok: the status of the run stands
  exit "$rc"
}
trap un_stopped EXIT; trap 'UN_SIG=INT; exit 130' INT; trap 'UN_SIG=TERM; exit 143' TERM; trap 'UN_SIG=HUP; exit 129' HUP
shown() { # shown <value> -> the value quoted, bounded to a path set and 80 characters, its tail kept
  # The TAIL is kept when it cuts: the head of a path is a
  # parent directory, and the plan and the prompt "yes" answers must name the instance itself.
  # It stays local to this script by design: slh_bound name keeps the head when it cuts.
  local v="$1" b e=""
  b="$(LC_ALL=C; printf '%s' "${v//[^A-Za-z0-9._\/ :+=@-]/?}")"
  [[ "$b" == "$v" ]] || e=" (characters outside a path set replaced with ?)"
  [[ "${#b}" -le 80 ]] || { b="...${b:$((${#b} - 77))}"; e="$e (cut at 80 characters)"; }
  printf '"%s"%s' "$b" "$e"
}
die_list() { # die_list <sentence with one %t> <next>: the head names the instance, then UNSAFE one bounded line per item
  [ "$(type -t slh_say)" = function ] || die "$1" "$2"
  slh_say 2 unstamp.sh "$1" "$(shown "$INST")"
  slh_say_items 2 "  " "$UNSAFE"
  printf '%s\n' "Nothing has been changed." "Next: $2" >&2
  UN_SAID=1; exit 1
}
# A PATH FROM THE RECORD OR THE INSTANCE IS PRINTED BOUNDED:
# the .dirs refusal appended a record entry raw, and ESC and BEL from the record reached the terminal.
# shown_path prints a value as it is when every byte is in the path set and it fits in 80 characters, so
# an ordinary plan line keeps its bytes, and anything else as shown() bounds it. Every list the plan and
# the result print takes a value read from the record, the instance or a backup name through one of
# the two; the destination table and couplings of the plugin itself are constants of this script.
shown_path() { # shown_path <value> -> the value unchanged when it is a plain path, else shown <value>
  local v="$1" b
  b="$(LC_ALL=C; printf '%s' "${v//[^A-Za-z0-9._\/ :+=@-]/?}")"
  if [[ "$b" == "$v" && "${#v}" -le 80 ]]; then printf '%s' "$v"; else shown "$v"; fi
}

MODE=ask
# ONE MODE: if the last flag won, --dry-run --yes would
# remove the files a dry run promises to leave. A second mode is refused, whatever the order.
while [[ $# -gt 1 ]]; do
  case "$1" in
    --dry-run) [[ "$MODE" == ask || "$MODE" == dry ]] || die "[ST-USAGE] --dry-run and --yes name two modes. usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run /setlist:remove again with one of --dry-run or --yes."; MODE=dry ;;
    --yes) [[ "$MODE" == ask || "$MODE" == yes ]] || die "[ST-USAGE] --dry-run and --yes name two modes. usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run /setlist:remove again with one of --dry-run or --yes."; MODE=yes ;;
    *) die "[ST-USAGE] unknown option $(shown "$1"); usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run /setlist:remove again with --dry-run or --yes and the instance directory." ;;
  esac
  shift
done
[[ $# -eq 1 ]] || die "[ST-USAGE] usage: unstamp.sh [--dry-run | --yes] <instance-dir>." "run the same command with the instance directory last, as /setlist:remove shows it."
case "$1" in -*) die "[ST-USAGE] the instance directory $(shown "$1") begins with a dash, so cd would read it as an option." "run the same unstamp.sh command again with the directory given as $(shown "./$1"), or with the instance directory last if $(shown "$1") was meant as an option." ;; esac
[[ -d "$1" && ! -L "$1" ]] || die "[ST-ARG-NOT-FOUND] $(shown "$1") is not a directory." "run /setlist:remove again with the instance's directory itself, not a symlink to it."
INST="$(cd "$1" && pwd -P)"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
[[ "$INST" != "$ROOT" ]] || die "[ST-NOT-AN-INSTANCE] $(shown "$INST") is this plugin's own tree, not an instance." "run /setlist:remove again with the directory of the instance to remove Setlist from."
# An instance is one that carries .claude/sdd.json, or the stamp record:
# a run that failed a step keeps the record so a re-run can finish, and the re-run must be let in.
[[ -f "$INST/.claude/sdd.json" || -f "$INST/.claude/stamp-record.json" ]] || die "[ST-NOT-AN-INSTANCE] $(shown "$INST") has no .claude/sdd.json, so it is not a Setlist instance." "run /setlist:remove again with the directory that carries .claude/sdd.json."
[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] scripts/setlist-delivery-lib.sh is missing beside this script." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:remove again."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
[[ -n "${SETLIST_GIT_HOOK_NAMES:-}" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded without SETLIST_GIT_HOOK_NAMES." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:remove again."

# jq, probed by output, with the stamp line-ending rule.
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
[[ "$(jq -n 1 2>/dev/null || true)" == "1" ]] || die "[ST-NO-JQ] jq is missing or not working here (jq -n 1 did not print 1)." "install or reinstall jq (jq --version names the failure), then run /setlist:remove again." # fail-open-ok: a failing jq prints nothing and refuses

# git, probed by output too: a record is judged by the blob ids git names, and a git that names none leaves every file.
setlist_git_works || die "[ST-TOOL-MISSING] git is missing or not working here: it named no id for an empty input." "run git --version to see the failure, install or reinstall git, then run the same command again."

# --- the stamp destination set (mirrors the file plan in scripts/stamp.sh) -----
# <dest> TAB <kind> TAB <source below the plugin root>
#   tmpl     templated at the stamp: removable only by the record
#   verbatim copied byte for byte: removable by the record, or when equal to <source>
#   keep     the status record and the spec template: left whatever its bytes
#   released delivered by earlier releases only: removable by the record, or by the list
DESTS="
CLAUDE.md	tmpl	-
AGENTS.md	verbatim	templates/root/AGENTS.md
README.md	tmpl	-
ROADMAP.md	tmpl	-
DECISIONS.md	tmpl	-
.gitignore	verbatim	templates/root/gitignore
.env.example	verbatim	templates/root/env.example
specs/STATUS.md	keep	-
specs/TEMPLATE.md	keep	-
.claude/settings.json	tmpl	-
.claude/sdd.json	tmpl	-
.claude/status.json	keep	-
.claude/agents/qa-verifier.md	verbatim	templates/claude/agents/qa-verifier.md
.claude/agents/close-reviewer.md	verbatim	templates/claude/agents/close-reviewer.md
.claude/agents/spec-reader.md	verbatim	templates/claude/agents/spec-reader.md
.claude/skills/verify/SKILL.md	verbatim	templates/claude/skills/verify/SKILL.md
.claude/skills/scaffold/SKILL.md	tmpl	-
.claude/skills/browser-qa/SKILL.md	verbatim	templates/claude/skills/browser-qa/SKILL.md
.claude/hooks/scope-hook.sh	verbatim	templates/hooks/scope-hook.sh
.claude/hooks/regrounding-hook.sh	verbatim	templates/hooks/regrounding-hook.sh
.claude/hooks/stop-hook.sh	verbatim	templates/hooks/stop-hook.sh
.claude/hooks/bypass-deny.sh	verbatim	templates/hooks/bypass-deny.sh
.claude/hooks/trunk-audit.sh	verbatim	scripts/trunk-audit.sh
.claude/hooks/forge-check.sh	verbatim	scripts/forge-check.sh
.claude/hooks/close-gate.sh	released	-
.claude/hooks/commit-gate.sh	released	-
.githooks/pre-commit	verbatim	templates/git-hooks/pre-commit
.githooks/pre-merge-commit	verbatim	templates/git-hooks/pre-merge-commit
.githooks/pre-push	verbatim	templates/git-hooks/pre-push
.githooks/setlist-hook-lib.sh	verbatim	templates/git-hooks/setlist-hook-lib.sh
.github/workflows/setlist-forge-check.yml	verbatim	templates/root/.github/workflows/setlist-forge-check.yml
.github/CODEOWNERS	tmpl	-
docs/design/INDEX.md	verbatim	templates/docs-design/INDEX.md
setlist.md	verbatim	setlist.md
setlist-operations.md	verbatim	setlist-operations.md
setlist-changelog.md	verbatim	setlist-changelog.md
steering/.gitkeep	tmpl	-
journal/.gitkeep	tmpl	-
"
for __h in $SETLIST_GIT_HOOK_NAMES; do
  case "$__h" in pre-commit|pre-merge-commit|pre-push) ;; *) DESTS="$DESTS.githooks/$__h	verbatim	templates/git-hooks/setlist-chain-passthrough"$'\n' ;; esac
done

# THE COUPLINGS: a removable file stays while a file that stays
# still names it, because the kept file would run it and fail. A fixed list:
# <kept file> TAB <partner>.
COUPLINGS=".claude/settings.json	.claude/hooks/scope-hook.sh
.claude/settings.json	.claude/hooks/close-gate.sh
.claude/settings.json	.claude/hooks/commit-gate.sh
.claude/settings.json	.claude/hooks/regrounding-hook.sh
.claude/settings.json	.claude/hooks/stop-hook.sh
.claude/settings.json	.claude/hooks/bypass-deny.sh
.github/workflows/setlist-forge-check.yml	.claude/hooks/forge-check.sh
.githooks/pre-push	.claude/hooks/trunk-audit.sh
.githooks/pre-push	.githooks/setlist-hook-lib.sh
.githooks/pre-commit	.githooks/setlist-hook-lib.sh
.githooks/pre-merge-commit	.githooks/setlist-hook-lib.sh
.claude/hooks/forge-check.sh	.claude/hooks/trunk-audit.sh
.claude/hooks/trunk-audit.sh	.githooks/setlist-hook-lib.sh
.claude/hooks/forge-check.sh	.githooks/setlist-hook-lib.sh
.claude/hooks/scope-hook.sh	.claude/sdd.json
.claude/hooks/regrounding-hook.sh	.claude/sdd.json
.claude/hooks/stop-hook.sh	.claude/sdd.json
.claude/hooks/close-gate.sh	.claude/sdd.json
.claude/hooks/commit-gate.sh	.claude/sdd.json
.claude/hooks/forge-check.sh	.claude/sdd.json
.claude/hooks/trunk-audit.sh	.claude/sdd.json
.githooks/pre-commit	.claude/sdd.json
.githooks/pre-merge-commit	.claude/sdd.json
.githooks/pre-push	.claude/sdd.json
.githooks/setlist-hook-lib.sh	.claude/sdd.json
"
# Each pass-through sources the library in its exit trap.
for __h in $SETLIST_GIT_HOOK_NAMES; do
  case "$__h" in pre-commit|pre-merge-commit|pre-push) ;; *) COUPLINGS="$COUPLINGS.githooks/$__h	.githooks/setlist-hook-lib.sh"$'\n' ;; esac
done

# The row of a path in that table, read in the shell: a tool that failed here read a file the remove keeps as one it takes.
dest_row() { local t=$'\n'"$DESTS"; DEST_ROW=""; [[ "$t" == *$'\n'"$1"$'\t'* ]] || return 1; DEST_ROW="${t#*$'\n'"$1"$'\t'}"; DEST_ROW="${DEST_ROW%%$'\n'*}"; }
ctrl_in() { # ctrl_in <value> -> 0 when it carries a byte 0x01 to 0x1F or 0x7F
  # A tr that fails is no answer: the remove refuses before it changes anything, and the record stays.
  local c
  c="$(printf '%s' "$1" | LC_ALL=C tr -d '\001-\037\177')" \
    || die "[ST-TOOL-MISSING] refusing: tr failed while reading whether a name or a setting carries a control character, so it was not read, and the record stays." "run echo a | tr -d x here (it prints a) to see whether tr fails, reinstall it, then run /setlist:remove again."
  [[ "$c" != "$1" ]]
}
nl_has() { # nl_has <newline list> <line>
  case $'\n'"$1" in *$'\n'"$2"$'\n'*) return 0 ;; esac; return 1
}
nl_drop() { # nl_drop <newline list> <line> -> NL_DROPPED, the list without each such line
  local t=$'\n'"$1"
  while [[ "$t" == *$'\n'"$2"$'\n'* ]]; do t="${t%%$'\n'"$2"$'\n'*}"$'\n'"${t#*$'\n'"$2"$'\n'}"; done
  NL_DROPPED="${t#$'\n'}"
}

# --- path safety -----------------------------------------------------------------
path_unsafe() { # path_unsafe <relative path> -> prints why it is unsafe, or nothing
  local rel="$1" acc="" seg rest real parent
  [[ -n "$rel" && "$rel" != /* ]] || { printf 'it is not a relative path'; return 0; }
  # The control test reads bytes whatever the locale (ctl_bytes, setlist-delivery-lib.sh).
  ! ctl_bytes "$rel" && [[ "$rel" != *\\* ]] || { printf 'it carries a control character or a backslash'; return 0; }
  case "/$rel/" in */../*|*/./*|*//*) printf 'it has an empty, . or .. segment'; return 0 ;; esac
  rest="$rel"
  while [[ "$rest" == */* ]]; do
    seg="${rest%%/*}"; rest="${rest#*/}"
    acc="${acc:+$acc/}$seg"
    if [[ -L "$INST/$acc" ]]; then printf '%s on its way is a symlink' "$(shown_path "$acc")"; return 0; fi
    [[ -e "$INST/$acc" ]] || return 0
  done
  parent="$(dirname "$rel")"
  if [[ -d "$INST/$parent" ]]; then
    real="$(cd "$INST/$parent" && pwd -P)"
    case "$real/" in "$INST"/*) ;; *) printf 'its directory resolves to %s, outside the instance' "$(shown "$real")"; return 0 ;; esac
  fi
}

# --- the record ------------------------------------------------------------------
REC=".claude/stamp-record.json"
HAVE_REC=0
if [[ -e "$INST/$REC" || -L "$INST/$REC" ]]; then
  WHY="$(path_unsafe "$REC")"; [[ -z "$WHY" ]] || die "[ST-PATH-UNSAFE] refusing: $REC: $WHY." "remove the symlink the message names, then run /setlist:remove again."
  [[ -f "$INST/$REC" && ! -L "$INST/$REC" ]] || die "[ST-RECORD-MALFORMED] refusing: $REC is not a regular file." "restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), or, where git holds no copy of it, delete it, then run /setlist:remove again."
  setlist_jq_true "$INST/$REC" '.record == 1 and (.files | type) == "object" and (.dirs | type) == "array"' \
    || die "[ST-RECORD-MALFORMED] refusing: $REC does not parse as the stamp's record, so what the stamp wrote cannot be read." "restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), or, where git holds no copy of it, delete it, then run /setlist:remove again."
  HAVE_REC=1
fi
rec_blob() { # rec_blob <path> -> the blob id the record names, empty where it names none; 1 when jq did not read it to the end
  local v; [[ "$HAVE_REC" -eq 1 ]] || return 0
  v="$(jq -r --arg p "$1" '(.files[$p] // "") + "@end@"' "$INST/$REC")" && [[ "$v" == *@end@ ]] || return 1
  printf '%s' "${v%@end@}"
}

# THE RELEASED BYTES, read only where there is no record, by the one reader the refresh uses too (setlist_released_*,
# scripts/setlist-delivery-lib.sh, which says how the list is read and when it is not). A row never adds a path:
# only a destination above is read.
SETLIST_REL_STATE=none
[[ "$HAVE_REC" -eq 1 ]] || setlist_released_read "$SCRIPT_DIR/setlist-released-blobs.txt" "$INST"
REL_UNREAD="[ST-PLUGIN-TREE-INCOMPLETE] the list of released bytes beside this script, scripts/setlist-released-blobs.txt, could not be read whole (missing, unreadable, or a line that is not a row of the list), so no file is removed by it; a file equal to this plugin's bytes still goes. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist:remove again."
# THE FORGE CHECK ALONE: a record of mode "forge", or with no record a config recording "profile": "forge", read by
# the reader the refresh uses, on an instance that carries no more than the forge set. That add writes no git
# setting and no templated file but the config, so neither is read as something it wrote. With the record, a hooks
# path set after the add alone keeps the shape. A FORGE RECORD OVER A LARGER SET is what a later stamp that kept the
# record leaves (a retrofit by an older plugin over the add): under a config of another set, or armed beside a pre-push
# hook or a trunk audit, the record names four files of an instance that carries the hook set, so the remove refuses
# rather than take the check and leave the clone armed. Unarmed, it is a grow that did not finish, read below.
FORGE_SHAPE=0; FORGE_MORE=""; FORGE_REC=0
__st=1; [[ "$HAVE_REC" -ne 1 ]] || { __st=0; setlist_rec_forge "$INST/$REC" || __st=$?; }
[[ "$__st" -ne 2 ]] || die "[ST-CONFIG-UNREADABLE] refusing: the mode of $REC could not be read, so whether it records the forge check alone is unknown. Nothing has been changed." "run jq .mode .claude/stamp-record.json to see what it prints, then run /setlist:remove again."
if [[ "$__st" -eq 0 ]]; then
  FORGE_REC=1
  FORGE_PROFILE="forge"; [[ ! -f "$INST/.claude/sdd.json" ]] || FORGE_PROFILE="$(setlist_profile "$INST/.claude/sdd.json")" || true # fail-open-ok: an unreadable config reads as not forge, and refuses below only where the instance carries more than the add
  FORGE_MORE="$(setlist_forge_carries_more "$INST")" || FORGE_MORE=""
  # A pre-push that neither sources the hook library nor names itself as a Setlist hook belongs to the repository, and
  # so does a hooks path at .githooks beside it: the add is taken and that hook is left, named. A pre-push this script
  # cannot read is read as a Setlist hook, so it refuses.
  FORGE_REST="${FORGE_MORE//core.hooksPath is set to .githooks/}"
  if [[ "$FORGE_MORE" == *".githooks/pre-push is present"* && -f "$INST/.githooks/pre-push" && ! -L "$INST/.githooks/pre-push" && -r "$INST/.githooks/pre-push" ]] \
     && { __st=0; grep -q -e 'setlist-hook-lib.sh' -e 'setlist pre-push' "$INST/.githooks/pre-push" 2>/dev/null || __st=$?; [[ "$__st" -eq 1 ]]; }; then
    FORGE_REST="${FORGE_REST//.githooks\/pre-push is present/}"
  fi
  FORGE_REST="${FORGE_REST//;/}"; FORGE_REST="${FORGE_REST// /}"
  if [[ -z "$FORGE_REST" ]]; then FORGE_SHAPE=1
  elif [[ "$FORGE_PROFILE" != forge || "$FORGE_MORE" == *"core.hooksPath is set to .githooks"* ]]; then
    die "[ST-FORGE-RECORD-KEPT] refusing: .claude/stamp-record.json records the forge check alone, and this instance carries more than that set ($FORGE_MORE), so the record does not name what this instance carries." "in one commit take .claude/stamp-record.json out (git rm .claude/stamp-record.json): it is the forge add's, and this instance no longer reads as the forge check alone. Then run /setlist:remove again; with no record it reads the instance by what it carries."
  fi
elif [[ "$(setlist_profile "$INST/.claude/sdd.json" 2>/dev/null)" == forge ]] && ! setlist_forge_carries_more "$INST" >/dev/null; then FORGE_SHAPE=1; fi # fail-open-ok: an unreadable file reads as not the forge shape, which plans as before

# Record paths outside the destination set are named and ignored. Each record key is read whole (as
# JSON, one per line, then decoded), so a key carrying a newline is one entry, and every entry of
# IGNORED and BACKUPS is printed through shown(): the record and a backup name are repository
# text, and they never steer the printed plan.
# A record .gitkeep is a candidate only where the stamp writes one, so no other .gitkeep is removed. scripts/stamp.sh,
# the only writer of the record (refresh-instance.sh and /scaffold write no .gitkeep), writes one in
# each directory of STAMP_DIRS that is empty: "STAMP_DIRS=(steering journal)", and for a new project
# [[ "$MODE" == "new" ]] && STAMP_DIRS+=("$SRC_ROLE" "$TESTS_ROLE"), the two role paths sdd.json
# carries as roles.src and roles.tests. steering/ and journal/ are rows of the table above; the two
# role directories are admitted here, and a record .gitkeep anywhere else is named and ignored.
# KEEP_REC: a path of the record could not be judged, so the configuration and the record stay for the run that judges it.
IGNORED=""; LEFT_UNREAD=""; KEEP_REC=0
REC_GITKEEPS=""
GK_DIRS=""
for __k in src tests; do
  __r="$(jq -r --arg k "$__k" '(.roles[$k] // "") | strings' "$INST/.claude/sdd.json" 2>/dev/null || true)" # fail-open-ok: an unreadable role admits no .gitkeep, which leaves the file
  __r="${__r%/}"
  [[ -z "$__r" ]] || GK_DIRS="$GK_DIRS$__r/.gitkeep"$'\n'
done
if [[ "$HAVE_REC" -eq 1 ]]; then
  __last=""; while IFS= read -r __j; do
    __last="$__j"; [[ -n "$__j" && "$__j" != @end@ ]] || continue
    __p="$(jq -r '. + "|"' <<< "$__j")"; __p="${__p%|}"
    [[ -n "$__p" ]] || continue
    if ! ctl_bytes "$__p"; then
      if dest_row "$__p"; then continue; fi
      if nl_has "$GK_DIRS" "$__p" && [[ -z "$(path_unsafe "$__p")" ]]; then REC_GITKEEPS="$REC_GITKEEPS$__p"$'\n'; continue; fi
    fi
    IGNORED="$IGNORED$(shown "$__p")"$'\n'
  done < <(jq -r '(.files | keys[] | @json), "@end@"' "$INST/$REC" 2>/dev/null)
  # Every name is printed in quotes and the last line is not one, so a list cut short is told from its end.
  [[ "$__last" == @end@ ]] || KEEP_REC=1 LEFT_UNREAD="$LEFT_UNREAD$REC (its list of paths could not be read, so a path it names outside the stamp's own is not listed)"$'\n'
fi

# --- in a Claude Code session on this instance, the apply refuses ------------------
# Row H22 of the edition compatibility table: a session whose
# settings wire the bypass deny, with onFailure block, blocks every Bash command
# once the file of that hook is gone. The session directory is read from the CLAUDE_PID
# working directory; a session whose directory cannot be read refuses too.
CC_HERE=""; CC_IN_INST=""
if [[ -n "${CLAUDECODE:-}" ]]; then
  SD=""
  if [[ "${CLAUDE_PID:-}" =~ ^[0-9]+$ ]]; then
    [[ -e "/proc/$CLAUDE_PID/cwd" ]] && SD="$(cd "/proc/$CLAUDE_PID/cwd" 2>/dev/null && pwd -P || true)" # fail-open-ok: an unreadable cwd leaves SD empty, which refuses below
    if [[ -z "$SD" ]] && command -v lsof >/dev/null 2>&1; then
      SD="$(lsof -a -p "$CLAUDE_PID" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -n 1 || true)" # fail-open-ok: as above
      [[ -z "$SD" || ! -d "$SD" ]] || SD="$(cd "$SD" && pwd -P)"
    fi
  fi
  if [[ -z "$SD" ]]; then
    CC_HERE="this runs inside a Claude Code session (the CLAUDECODE variable is present) whose directory cannot be read from CLAUDE_PID"
  elif [[ "$SD" == "$INST" || "$SD" == "$INST"/* ]]; then
    CC_IN_INST="$(shown "$SD")"
    CC_HERE="this runs inside a Claude Code session in this instance ($CC_IN_INST), whose settings still call the hooks the apply would remove, and a missing bypass deny blocks every later command of that session"
  fi
fi

# --- the plan: classify every candidate ------------------------------------------
# The answers file the interview wrote and the stamp read holds the answers of the user, and no record names it: it
# is named, left, never taken.
LEFT_ANSWERS=""
[[ ! -e "$INST/.claude/stamp-answers.txt" && ! -L "$INST/.claude/stamp-answers.txt" ]] || LEFT_ANSWERS="$(shown_path .claude/stamp-answers.txt)"$'\n'
UNSAFE=""
REMOVE=""; REMOVE_WHY=""
LEFT_CHANGED=""; LEFT_NOTOURS=""; LEFT_NOREC=""; LEFT_NOTPLUGIN=""; LEFT_KEEP=""; LEFT_RUN=""; BACKUPS=""
# THE CANDIDATES ARE READ WHOLE: a list that came back short names no Setlist file, and a remove that went on would
# unset the settings and take the record while every file stays, so it refuses before anything is changed.
__st=0; CANDS="$(printf '%s' "$DESTS" | cut -f1)" || __st=$?
__want=0; while IFS= read -r __l; do [[ -z "$__l" ]] || __want=$((__want + 1)); done <<< "$DESTS"
__got=0; while IFS= read -r __l; do [[ -z "$__l" ]] || __got=$((__got + 1)); done <<< "$CANDS"
[[ "$__st" -eq 0 && "$__want" -gt 0 && "$__got" -eq "$__want" ]] || die "[ST-TOOL-MISSING] refusing: the list of the paths the stamp writes came back short from cut (status $__st, $__got of $__want paths), so which files here are Setlist files was not read, and the record stays." "run echo a | cut -f1 here (it prints a) to see whether cut fails, reinstall it, then run /setlist:remove again."
CANDS="$CANDS"$'\n'"$REC_GITKEEPS"
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  [[ -e "$INST/$p" || -L "$INST/$p" ]] || continue
  ps="$(shown_path "$p")"
  WHY="$(path_unsafe "$p")"
  if [[ -n "$WHY" ]]; then UNSAFE="$UNSAFE$ps: $WHY"$'\n'; continue; fi
  kind=""; src=""; ! dest_row "$p" || { kind="${DEST_ROW%%$'\t'*}"; src="${DEST_ROW#*$'\t'}"; } # a record .gitkeep has no row
  [[ -n "$kind" ]] || kind=tmpl
  if [[ "$kind" == keep ]]; then LEFT_KEEP="$LEFT_KEEP$ps"$'\n'; continue; fi
  if [[ -L "$INST/$p" || ! -f "$INST/$p" ]]; then LEFT_CHANGED="$LEFT_CHANGED$ps (not a regular file)"$'\n'; continue; fi
  if ! rb="$(rec_blob "$p" 2>/dev/null)"; then KEEP_REC=1; LEFT_UNREAD="$LEFT_UNREAD$ps (its entry in the record could not be read)"$'\n'; continue; fi
  # The forge add with its record writes its four files and nothing else: a path outside that set was never a
  # candidate, so it is not listed. A Setlist pre-push or trunk audit beside the record keeps its reading below.
  if [[ "$FORGE_REC" -eq 1 && -z "$rb" && "$p" != .githooks/pre-push && "$p" != .claude/hooks/trunk-audit.sh ]] \
     && setlist_profile_leaves forge "$p"; then continue; fi
  if [[ "$HAVE_REC" -eq 1 && -z "$rb" ]]; then LEFT_NOTOURS="$LEFT_NOTOURS$ps"$'\n'; continue; fi
  if [[ "$FORGE_SHAPE" -eq 1 && "$HAVE_REC" -eq 0 && "$kind" == tmpl && "$p" != .claude/sdd.json ]]; then LEFT_NOTOURS="$LEFT_NOTOURS$ps"$'\n'; continue; fi
  if ! cur="$(git hash-object --no-filters -- "$INST/$p" 2>/dev/null)" || [[ -z "$cur" ]]; then KEEP_REC=1; LEFT_UNREAD="$LEFT_UNREAD$ps (git could not read its bytes)"$'\n'; continue; fi
  if [[ -n "$rb" && "$cur" == "$rb" ]]; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps"$'\n'
  elif [[ "$kind" == verbatim && -f "$ROOT/$src" ]] && cmp -s "$ROOT/$src" "$INST/$p"; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (equal to this plugin's bytes)"$'\n'
  elif [[ "$HAVE_REC" -eq 0 ]] && rv="$(setlist_released_first "$p" "$cur")"; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (the bytes Setlist $rv delivered)"$'\n'
  elif [[ "$HAVE_REC" -eq 0 ]] && rv="$(setlist_released_converted "$INST" "$p")"; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (the bytes Setlist $rv delivered, read through the filters of this clone)"$'\n'
  elif [[ "$HAVE_REC" -eq 0 && "$kind" == tmpl ]]; then
    LEFT_NOREC="$LEFT_NOREC$ps"$'\n'
  elif [[ "$HAVE_REC" -eq 0 ]]; then
    # NO RECORD, SO NO "SINCE THE STAMP": without a
    # record this run knows only the bytes of this plugin, and a file that differs from them may be
    # from another release, untouched, or yours. It is left, under its own heading, never called changed.
    LEFT_NOTPLUGIN="$LEFT_NOTPLUGIN$ps"$'\n'
  else
    LEFT_CHANGED="$LEFT_CHANGED$ps"$'\n'
  fi
done <<< "$CANDS"
# The backups: beside every candidate, under .githooks/ and .claude/, and the list in the record itself.
# BACKUPS_RAW is the names, for the duplicate test; BACKUPS is what is printed, each through shown(),
# and the names from find are read NUL-separated, so a name carrying a newline is one entry.
BACKUPS_RAW=""
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  for __bk in "$INST/$p".setlist-backup "$INST/$p".[0-9]*.setlist-backup; do # numbered where an earlier one stood
    if [[ -e "$__bk" || -L "$__bk" ]]; then __bk="${__bk#"$INST"/}"; BACKUPS_RAW="$BACKUPS_RAW$__bk"$'\n'; BACKUPS="$BACKUPS$(shown "$__bk")"$'\n'; fi
  done
done <<< "$CANDS"
for __d in .githooks .claude; do
  if [[ -d "$INST/$__d" && ! -L "$INST/$__d" ]]; then
    while IFS= read -r -d '' p; do
      [[ -n "$p" ]] || continue; p="${p#./}"
      nl_has "$BACKUPS_RAW" "$p" || { BACKUPS_RAW="$BACKUPS_RAW$p"$'\n'; BACKUPS="$BACKUPS$(shown "$p")"$'\n'; }
    done < <(cd "$INST" && find "./$__d" -name '*.setlist-backup' -print0 2>/dev/null | LC_ALL=C sort -z)
    (cd "$INST" && find "./$__d" -name '*.setlist-backup' >/dev/null 2>&1) || LEFT_UNREAD="$LEFT_UNREAD$__d/ (its backups could not all be listed, so the list above may be short)"$'\n'
  fi
done
[[ -z "$UNSAFE" ]] || die_list "[ST-PATH-UNSAFE] refusing, because a path this would touch is not safely inside %t:" "remove the symlink each listed path names, then run /setlist:remove again."

# The couplings: a partner stays while a kept file still names it, TO A FIXED POINT:
# a kept partner keeps its own partners, so a forge check kept for
# an edited workflow keeps the audit it runs, the audit its library, and every kept reader the
# configuration; one pass would keep the check and remove what it needs, and it could only exit 2.
# THE COUPLINGS READ FROM THE TREE: a file under .githooks/ or .claude/hooks/ that the list above does not name
# (a copy of a Setlist hook under another name, a hook of the repository) runs what it names as well. Each such file
# that stays keeps the library, the audit and the configuration it names; a link, a file this cannot read, or a name
# this cannot carry in a list keeps all three. A backup is bytes kept for the reader, never run.
CPL_TREE=""
for __hd in .githooks .claude/hooks; do
  [[ -d "$INST/$__hd" && ! -L "$INST/$__hd" ]] || continue
  # A LISTING THAT CAME BACK SHORT keeps all three: find ends with its status, and the files the shell sees at the
  # top of the directory are counted against the ones find named there, so a find that printed nothing is not read
  # as a directory holding no other hook.
  __seen=0; for __f in "$INST/$__hd"/* "$INST/$__hd"/.*; do if [[ ( -e "$__f" || -L "$__f" ) && ! -d "$__f" ]]; then __seen=$((__seen + 1)); fi; done
  __named=0; __rc=""
  while IFS= read -r -d '' __f; do
    case "$__f" in @rc=*) __rc="${__f#@rc=}"; continue ;; esac
    __r="${__f#"$INST"/}"
    [[ "${__r#"$__hd"/}" == */* ]] || __named=$((__named + 1))
    case "$__r" in *.setlist-backup) continue ;; esac
    __how="read"
    if ctrl_in "$__r"; then __r="$__hd/(a file whose name carries a control character)"; __how=any
    # A file of the table above is read by the fixed couplings: its comments name files it does not run.
    elif dest_row "$__r"; then continue
    elif [[ -L "$__f" || ! -f "$__f" || ! -r "$__f" ]]; then __how=any; fi
    for __pt in .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/sdd.json; do
      [[ "$__r" != "$__pt" ]] && CPL_TREE="$CPL_TREE$__r"$'\t'"$__pt"$'\t'"$__how"$'\n'
    done
  done < <(find "$INST/$__hd" -mindepth 1 ! -type d -print0 2>/dev/null; printf '@rc=%s\0' "$?")
  if [[ "$__rc" != 0 || "$__named" -lt "$__seen" ]]; then
    KEEP_REC=1; LEFT_UNREAD="$LEFT_UNREAD$__hd/ (its files could not all be listed, so what they may run stays)"$'\n'
    for __pt in .githooks/setlist-hook-lib.sh .claude/hooks/trunk-audit.sh .claude/sdd.json; do
      CPL_TREE="$CPL_TREE$__hd/(a file this could not list)"$'\t'"$__pt"$'\t'any$'\n'
    done
  fi
done
CPL_MOVED=1
while [[ "$CPL_MOVED" -eq 1 ]]; do
CPL_MOVED=0
while IFS=$'\t' read -r k partner how; do
  [[ -n "$k" ]] || continue
  nl_has "$REMOVE" "$partner" || continue
  nl_has "$REMOVE" "$k" && continue
  if [[ "$how" == any ]]; then :
  else
    [[ -f "$INST/$k" ]] || continue
    grep -qF -- "$(basename "$partner")" "$INST/$k" || continue
  fi
  nl_drop "$REMOVE" "$partner"; REMOVE="$NL_DROPPED" # read in the shell: a tool that failed here emptied the list, and the settings and the record went without the files
  REMOVE_WHY="$(printf '%s' "$REMOVE_WHY" | grep -vE "^$(printf '%s' "$partner" | sed 's/[.[\*^$/]/\\&/g')( \(|$)" || true)"; [[ -z "$REMOVE_WHY" ]] || REMOVE_WHY="$REMOVE_WHY"$'\n' # fail-open-ok: as above
  nl_has "$LEFT_RUN" "$partner (still run by $k, which stays)" || LEFT_RUN="$LEFT_RUN$partner (still run by $k, which stays)"$'\n'
  CPL_MOVED=1
done <<< "$COUPLINGS$CPL_TREE"
done

# THE DIRECTORIES, deepest first: the ones the record says the stamp created, and every directory above a file
# this run removes, up to the instance top and never the top itself, specs/ or the git directory. Each is removed
# when nothing would be left in it, counting the configuration and the record, which go before the directories;
# else it is left as holding work. A directory that cannot be read, or a record whose list of directories cannot,
# keeps what it names, and the plan says so.
RMDIRS=""; RMDIRS_SHOWN=""; LEFT_WORK=""; LEFT_WORK_RAW=""
DIRC=""
if [[ "$HAVE_REC" -eq 1 ]]; then
  # Each name read whole, NUL-delimited, so a name carrying a newline reaches path_unsafe as one name.
  __st=0; jq -e '.dirs | type == "array"' "$INST/$REC" >/dev/null 2>&1 || __st=$?
  if [[ "$__st" -eq 0 ]]; then
    while IFS= read -r -d '' d; do
      [[ -n "$d" ]] || continue
      WHY="$(path_unsafe "$d/x")"
      if [[ -n "$WHY" ]]; then UNSAFE="$UNSAFE$(shown_path "$d"): $WHY"$'\n'; continue; fi
      printf '%s\n%s' "$CANDS" "$REC_GITKEEPS" | grep -q -- "^$(printf '%s' "$d" | sed 's/[.[\*^$/]/\\&/g')/" || { IGNORED="$IGNORED$(shown "$d/")"$'\n'; continue; }
      DIRC="$DIRC$d"$'\n'
    done < <(jq -j '(.dirs[] | strings | (., "\u0000")), "@end@"' "$INST/$REC" 2>/dev/null)
    [[ "$d" == @end@ ]] || __st=2
  fi
  [[ "$__st" -le 1 ]] || KEEP_REC=1
  if [[ "$__st" -ne 0 ]]; then
    LEFT_UNREAD="$LEFT_UNREAD$REC (its list of directories; no directory it names is removed)"$'\n'
  fi
fi
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  d="$(dirname "$p")"
  while [[ "$d" != . && "$d" != / ]]; do
    case "$d" in specs|specs/*|.git|.git/*) break ;; esac
    DIRC="$DIRC$d"$'\n'; d="$(dirname "$d")"
  done
done <<< "$REMOVE"
GOING="$REMOVE"; [[ "$HAVE_REC" -eq 0 ]] || GOING="$GOING$REC"$'\n'
while IFS= read -r d; do
  [[ -n "$d" ]] || continue
  case "$d" in specs|specs/*|.git|.git/*) continue ;; esac
  [[ -d "$INST/$d" && ! -L "$INST/$d" ]] || continue
  if [[ ! -r "$INST/$d" || ! -x "$INST/$d" ]]; then LEFT_UNREAD="$LEFT_UNREAD$(shown_path "$d/")"$'\n'; continue; fi
  left=0
  # Each entry read whole, NUL-delimited: `ls -A` read
  # line by line splits a name carrying a newline into lines that could each match a removable file.
  while IFS= read -r -d '' e; do
    e="${e##*/}"
    [[ -n "$e" ]] || continue
    case "$e" in *$'\n'*) left=1; break ;; esac
    nl_has "$GOING" "$d/$e" || nl_has "$RMDIRS" "$d/$e" || { left=1; break; }
  done < <(find "$INST/$d" -mindepth 1 -maxdepth 1 -print0)
  if [[ "$left" -eq 0 ]]; then RMDIRS="$RMDIRS$d"$'\n'; RMDIRS_SHOWN="$RMDIRS_SHOWN$(shown_path "$d")"$'\n'
  elif [[ "$d" != specs ]]; then LEFT_WORK="$LEFT_WORK$(shown_path "$d/")"$'\n'; LEFT_WORK_RAW="$LEFT_WORK_RAW$d"$'\n'; fi
done < <(printf '%s' "$DIRC" | awk -F/ 'NF && !seen[$0]++ { print NF "\t" $0 }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2 | cut -f2-)
[[ -z "$UNSAFE" ]] || die_list "[ST-PATH-UNSAFE] refusing, because a directory this would touch is not safely inside %t:" "remove the symlink each listed directory names, then run /setlist:remove again."

# --- the settings ----------------------------------------------------------------
# One line per setting: <name> TAB <action> TAB <value> TAB <what the plan says>
SETTINGS=""
# The settings rows are <name> <action> <value> <text>, split on 0x1F:
# read treats a TAB as whitespace, so an empty value (core.hooksPath "") would vanish as a field
# and the row text would be written into the setting. 0x1F never sits inside a field: ctrl_in refuses a
# value carrying it, shown() replaces it, and the names are the two literal keys.
ROW_SEP=$'\037'
# NO RECORD, READ WITH THE VERSION THE CONFIGURATION RECORDS: a release the test below admits writes a record at the
# stamp, and the configuration records the last release that refreshed it, not the one that stamped it. So its absence
# there means a stamp older than the record and refreshed since, an earlier remove that took it (that remove keeps the
# configuration while a kept file still reads it), or a hand. A version this cannot read says none of them.
REC_NONE="none: this instance has no record (stamped before 2.16.0, or the record was taken out)"; REC_WRITER=0
if [[ "$HAVE_REC" -eq 0 ]]; then
  __v="$(jq -r '.plugin.version | strings' "$INST/.claude/sdd.json" 2>/dev/null | head -n 1)" || __v="" # fail-open-ok: an unread version prints the neutral line
  if [[ "$__v" =~ ^([0-9]+)[.]([0-9]+)[.]([0-9]+)$ ]] && (( BASH_REMATCH[1] > 2 || (BASH_REMATCH[1] == 2 && BASH_REMATCH[2] >= 16) )); then
    REC_WRITER=1
    REC_NONE="none, while .claude/sdd.json records plugin $__v, which writes one at the stamp: this instance was stamped before 2.16.0 and refreshed since, an earlier remove took it, or it was taken out by hand"
  fi
fi
REPO_TOP=0; LINKED=0
NONE_WHY="none touched: $(shown "$INST") is not the top of its own git repository (or is a linked worktree)"
# A read of git that fails is said, not read as "not the top": a .git here that git cannot read is one.
__in=0; git -C "$INST" rev-parse --is-inside-work-tree >/dev/null 2>&1 || __in=$?
if [[ -e "$INST/.git" && "$__in" -ne 0 ]]; then
  NONE_WHY="none touched: git could not read the repository at $(shown "$INST") (git rev-parse failed), so no setting is read"
elif [[ "$__in" -eq 0 ]]; then
  __top="$(git -C "$INST" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: empty mismatches and no setting is touched
  __gd="$(git -C "$INST" rev-parse --git-dir 2>/dev/null || true)"        # fail-open-ok: as above
  __gc="$(git -C "$INST" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: as above
  if [[ -n "$__top" && "$__top" -ef "$INST" && "$__gd" == "$__gc" ]]; then REPO_TOP=1
  elif [[ -n "$__top" && "$__top" -ef "$INST" && -n "$__gd" && -n "$__gc" ]]; then LINKED=1
  elif [[ -z "$__top" || -z "$__gd" || -z "$__gc" ]]; then NONE_WHY="none touched: git could not read the repository at $(shown "$INST") (git rev-parse failed), so no setting is read"; fi
fi
[[ "$NONE_WHY" != *"git rev-parse failed"* ]] || KEEP_REC=1 # a setting nobody read is left, and so is what a later run reads it by
# THE TRUNK AUDIT RECORD: the commits this clone audited clean, a cache the stamp never wrote and pre-push
# keeps under .git/setlist/. It is removed with the stamp where this instance is the top of its own repository and the
# path is a plain file below it; a linked worktree shares it with the main checkout and leaves it.
AREC=""
if [[ "$REPO_TOP" -eq 1 && -f "$INST/.git/setlist/audit-record" && ! -L "$INST/.git/setlist" && ! -L "$INST/.git/setlist/audit-record" ]]; then AREC=".git/setlist/audit-record"; fi
CHAIN="$(jq -r 'if (.hooks_chain | type) == "string" then .hooks_chain + "|" else empty end' "$INST/.claude/sdd.json" 2>/dev/null || true)" # fail-open-ok: an unreadable sdd.json reads as no chain, which leaves the setting; the "|" keeps a trailing newline
CHAIN="${CHAIN%|}"
# A VALUE IS ONE LINE OF PRINTABLE TEXT. The table
# below is TAB fields in LF rows, and the chain is repository text: a chain carrying a TAB and an
# LF wrote any key it named (core.fsmonitor, run by the next git status), behind a blank plan line.
# A chain or a recorded value carrying a control character is not a value this script writes.
# The reader runs with errexit off: the process substitution inside it inherits -e, and git exiting 1 (an absent
# key) would end it before its status is written, so every read that fails would read as cut short.
cfg_z() { local r=0; set +e; slh_git_z "$INST" config --local -z --get "$1"; r=$?; set -e; [[ "$r" -ne 0 || "${#SLH_Z[@]}" -gt 0 ]] || { SLH_Z_RC=0; SLH_Z_WHY="printed nothing"; r=2; }; return "$r"; }
# HP_AS: a hooks path naming .githooks in another spelling, read while it stands, for the note.
# HP_TOP: the top it is read against, the main one when linked.
HP_AS=""; HP_ST='the stamped ".githooks"'; HP_TOP="$INST"; [[ "$LINKED" -eq 0 ]] || HP_TOP="${__gc%/*}"
plan_setting() { # plan_setting <git name> <stamped value> <record key>
  local name="$1" stamped="$2" rk="$3" cur="" has=0 was="" was_val="" now st
  # Each value read whole through the reader family: $(...) drops a trailing newline,
  # so a recorded value ending in one would pass the control-character test below and be restored cut.
  if cfg_z "$name"; then cur="${SLH_Z[0]-}"; has=1
  elif [[ "$SLH_Z_RC" != 1 ]]; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}could not be read (git config $SLH_Z_WHY); left as it is"$'\n'; KEEP_REC=1; return 0
  fi
  # The forge check alone sets neither setting, whatever value is there now (a hooks path set after the add
  # included), so the sentence says that and no more; so does a forge record read beside a hook it did not write.
  if [[ "$FORGE_SHAPE" -eq 1 || "$FORGE_REC" -eq 1 ]]; then
    now="absent from this clone's own config"; [[ "$has" -eq 0 ]] || now="$(shown "$cur")"
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $now; the forge check alone never sets it, so it is left as it is"$'\n'
    return 0
  fi
  st="the stamped $(shown "$2")"
  if [[ "$cur" != "$stamped" ]] && setlist_names_githooks "$HP_TOP" "$cur"; then
    HP_AS="$cur"; st="$(shown "$cur"), another spelling of $st"; HP_ST="$st"
  elif [[ "$has" -eq 0 || "$cur" != "$stamped" ]]; then
    if [[ "$has" -eq 0 ]]; then
      now="it was unset after the stamp, or never set in this clone"; [[ "$REC_WRITER" -eq 0 ]] || now="$now (an earlier remove unsets it where this clone recorded it)"
      SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is absent, not the stamped $(shown "$stamped"): $now, or a stamp or a grow stopped before it set it; left as it is"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $(shown "$cur"), not the stamped $(shown "$stamped"), so something else wrote it after the stamp; left as it is"$'\n'
    fi
    return 0
  fi
  # A recorded value that cannot be read is never read as unrecorded: the setting is left, said.
  # Asked once: a second asking could fail where the first did not.
  if cfg_z "setlist-stamp.${rk}Set"; then was=none
    if [[ "${SLH_Z[0]}" != true ]]; then :; elif cfg_z "setlist-stamp.$rk"; then was=value; was_val="${SLH_Z[0]}"; elif [[ "$SLH_Z_RC" != 1 ]]; then was=unread; fi
  elif [[ "$SLH_Z_RC" != 1 ]]; then was=unread; fi
  if [[ "$was" == unread ]]; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and the value this clone recorded from before the stamp could not be read (git config $SLH_Z_WHY); left. To unset it: git config --local --unset $name"$'\n'
    KEEP_REC=1; return 0
  fi
  if [[ -n "$was" ]]; then
    if [[ "$was" == value ]]; then
      if ctrl_in "$was_val"; then
        SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and the value this clone recorded from before the stamp, $(shown "$was_val"), carries a control character, so it is not a value this script writes; left. To unset it: git config --local --unset $name"$'\n'
        return 0
      fi
      if nl_has "$RMDIRS" .githooks && setlist_names_githooks "$HP_TOP" "$was_val"; then
        SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset: its value before the stamp, $(shown "$was_val"), is .githooks, removed here"$'\n'; return 0
      fi
      SETTINGS="$SETTINGS$name${ROW_SEP}restore${ROW_SEP}$was_val${ROW_SEP}restored to $(shown "$was_val"), its value before the stamp (recorded in this clone)"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset, as it was before the stamp (recorded in this clone)"$'\n'
    fi
  elif [[ "$name" == core.hooksPath && -n "$CHAIN" ]] && ctrl_in "$CHAIN"; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $st, and \"hooks_chain\" in .claude/sdd.json, $(shown "$CHAIN"), carries a control character, so it is not a value this script writes; left. To unset it: git config --local --unset $name"$'\n'
  elif [[ "$name" == core.hooksPath && -n "$CHAIN" ]]; then
    if [[ "$CHAIN" == '$GIT_DIR/hooks' ]]; then
      SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset, so git runs the chained layer in .git/hooks again (\"hooks_chain\" in .claude/sdd.json)"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}restore${ROW_SEP}$CHAIN${ROW_SEP}restored to $(shown "$CHAIN"), the chained layer (\"hooks_chain\" in .claude/sdd.json)"$'\n'
    fi
  else
    now="is $st, and what it was before the stamp cannot be known here: this clone has no record of it (the stamp predates 2.16.0, /scaffold or you wrote it, or this is another clone); left. To unset it: git config --local --unset $name"
    if [[ "$name" == core.hooksPath && -n "$GH_KEPT" ]]; then
      now="is $st, and what it was before the stamp cannot be known here: this clone has no record of it; left. A Setlist hook stays in .githooks ($GH_KEPT, named above), so git keeps running it in this clone, and it audits the commit of this removal as work on the trunk: unset the setting before you commit the removal: git config --local --unset core.hooksPath"
    fi
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}$now"$'\n'
  fi
}
# A Setlist git hook that stays under .githooks/: one that sources the hook library, or one this cannot read.
GH_KEPT=""
for __h in pre-commit pre-merge-commit pre-push; do
  __f="$INST/.githooks/$__h"
  [[ -e "$__f" || -L "$__f" ]] || continue
  nl_has "$REMOVE" ".githooks/$__h" && continue
  if [[ -L "$__f" || ! -f "$__f" || ! -r "$__f" ]] || grep -q -e 'setlist-hook-lib.sh' -e 'setlist pre-push' "$__f" 2>/dev/null; then
    GH_KEPT="${GH_KEPT:+$GH_KEPT, }.githooks/$__h"
  fi
done
if [[ "$REPO_TOP" -eq 1 || "$LINKED" -eq 1 ]]; then
  plan_setting core.hooksPath .githooks hooksPath
  plan_setting merge.ff false mergeFf
fi
# A LINKED WORKTREE shares the settings of its main clone, which still runs the hooks until this removal merges
# there: nothing is written here, and each line that would write says what to run in the main worktree after the merge.
if [[ "$LINKED" -eq 1 ]]; then
  __lw=""
  while IFS="$ROW_SEP" read -r name act val _txt; do
    [[ -n "$name" ]] || continue
    __sv="$HP_ST"; [[ "$name" == core.hooksPath ]] || __sv='the stamped "false"'
    __m="this is a linked worktree, which shares the settings of its main clone, so it is left here. Once this removal merges in the main worktree, run there:"
    case "$act" in
      clear) _txt="is $__sv; $__m git config --local --unset $name" ;;
      restore)
        if [[ "$val" =~ ^[A-Za-z0-9._/:@+=-]+$ ]]; then _txt="is $__sv; $__m git config --local $name $val"
        else _txt="is $__sv; $__m git config --local --unset $name, then set it back to $(shown "$val") by hand"; fi ;;
    esac
    __lw="$__lw$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}$_txt"$'\n'
  done <<< "$SETTINGS"
  SETTINGS="$__lw"
fi

# --- printing --------------------------------------------------------------------
section() { # section <heading> <newline list>
  [[ -n "${2//$'\n'/}" ]] || return 0
  printf '%s\n' "$1"
  printf '%s\n' "$2" | sed '/^$/d; s/^/  /'
}
print_lists() { # print_lists <plan|result>
  local w r l
  if [[ "$1" == plan ]]; then w="Will remove"; r="The two settings, as they will be"; l="Will leave"; else w="Removed"; r="The two settings"; l="Left"; fi
  # The result names a file as removed only where it is gone: a run that stopped short keeps some of the plan.
  local rw="$REMOVE_WHY" rp rq
  if [[ "$1" == result ]]; then rw=""
    while IFS= read -r rp && IFS= read -r rq <&3; do [[ -z "$rp" || -e "$INST/$rp" || -L "$INST/$rp" ]] || rw="$rw$rq"$'\n'; done <<< "$REMOVE" 3<<< "$REMOVE_WHY"
  fi
  if [[ "$HAVE_REC" -eq 1 ]]; then section "$w, unchanged since the stamp:" "$rw"
  else section "$w, the bytes Setlist wrote, unchanged:" "$rw"; fi
  if [[ "$1" == plan ]]; then section "$w, directories now empty:" "$RMDIRS_SHOWN"
  else section "$w, directories now empty:" "$RMDIRS_DONE"; fi
  section "$l, changed since the stamp:" "$LEFT_CHANGED"
  if [[ "$SETLIST_REL_STATE" == read ]]; then section "$l, not the bytes of a Setlist release at that path (changed, or yours):" "$LEFT_NOTPLUGIN"
  else section "$l, not equal to this plugin's bytes (another release's, or yours):" "$LEFT_NOTPLUGIN"; fi
  section "$l, not written by the stamp:" "$LEFT_NOTOURS"
  section "$l, a path the stamp templates, with no record to tell its bytes from yours:" "$LEFT_NOREC"
  section "$l, still run by a file that stays:" "$LEFT_RUN"
  if [[ "$1" == plan ]]; then section "$l, not empty after the remove:" "$LEFT_WORK"
  else section "$l, not empty after the remove:" "$LEFT_WORK_AFTER"; fi
  section "$l, could not be read:" "$LEFT_UNREAD"
  section "$l, the answers the stamp read (yours to delete or keep):" "$LEFT_ANSWERS"
  # Always kept, and named only where it stands: specs/ where the directory is here, the status record where it is.
  ak_rest="$(printf '%s' "$LEFT_KEEP" | grep -v '^specs/' || true)" # fail-open-ok: an empty filter is an empty list
  ak_specs=""; [[ ! -d "$INST/specs" || -L "$INST/specs" ]] || ak_specs="specs/"
  if [[ -n "$ak_specs" && -n "$ak_rest" ]]; then section "$l, the status record and specs/ (always kept):" "$ak_specs"$'\n'"$ak_rest"
  elif [[ -n "$ak_specs" ]]; then section "$l, specs/ (always kept):" "$ak_specs"
  else section "$l, the status record (always kept):" "$ak_rest"; fi
  section "$l, backups (bytes from before Setlist replaced a file):" "$BACKUPS"
  section "Named in the record and ignored (outside the stamp's own paths):" "$IGNORED"
  if [[ "$REPO_TOP" -eq 1 || "$LINKED" -eq 1 ]]; then
    section "$r:" "$(printf '%s' "$SETTINGS" | awk -F "$ROW_SEP" 'NF { print $1 ": " $4 }')"
  else
    printf '%s\n  %s\n' "$r:" "$NONE_WHY"
  fi
  # A required check that never reports holds its pull request: the removal of the workflow is one.
  if nl_has "$REMOVE" .github/workflows/setlist-forge-check.yml; then
    printf 'The forge:\n  where the trunk requires the status check "setlist forge check", the pull request that removes the workflow cannot merge until that requirement is taken out of the ruleset.\n'
  fi
  if [[ -n "$AREC" ]]; then
    if [[ "$1" == plan ]]; then printf 'The trunk audit record (a cache, rebuilt by the next push):\n  %s will be removed.\n' "$AREC"
    elif [[ ! -e "$INST/$AREC" ]]; then printf 'The trunk audit record:\n  %s removed.\n' "$AREC"; fi
  fi
  local __rl=""
  if [[ "$HAVE_REC" -eq 1 ]]; then
    [[ "$1" != plan ]] || __rl="$REC will be removed last."
  else
    __rl="$REC_NONE, so a file is removed only where its bytes are those a Setlist release delivered at that path, and every other file it reads is left, named."
  fi
  [[ -z "$__rl" ]] || printf 'The record:\n  %s\n' "$__rl"
  [[ "$HAVE_REC" -eq 1 || "$SETLIST_REL_STATE" != unread ]] || section "The released bytes:" "$REL_UNREAD"
}

# The reason names the hooks only where the plan removes a session hook (a partner of the settings in the couplings)
# or the settings that call them: the forge check alone carries neither, and the apply still runs outside the
# session, as the skill says.
CC_CALLS=0
while IFS=$'\t' read -r k partner; do
  [[ "$k" == .claude/settings.json ]] && nl_has "$REMOVE" "$partner" && CC_CALLS=1
done <<< "$COUPLINGS"
nl_has "$REMOVE" .claude/settings.json && CC_CALLS=1
if [[ -n "$CC_IN_INST" && "$CC_CALLS" -eq 0 ]]; then
  CC_HERE="this runs inside a Claude Code session in this instance ($CC_IN_INST), and the remove is applied from a terminal outside it"
fi
printf 'unstamp.sh: the plan for %s\n' "$(setlist_shown path "$INST")"
print_lists plan
if [[ "$MODE" == dry ]]; then
  [[ -z "$CC_HERE" ]] || slh_say_items 1 "Note: " "an apply would refuse here: $CC_HERE."
  if [[ "$KEEP_REC" -eq 0 ]]; then printf 'unstamp.sh: dry run; nothing has been changed.\n'
  else printf 'unstamp.sh: dry run; nothing has been changed. A file or a setting above could not be read, so the remove would not finish.\n'; fi
  UN_SAID=1; exit 0
fi
[[ -z "$CC_HERE" ]] || die "[ST-IN-SESSION] refusing to apply: $CC_HERE." "run the command /setlist:remove gave you from a terminal outside the Claude Code session."
if [[ "$MODE" == ask ]]; then
  printf 'Type yes to unstamp %s: ' "$(setlist_shown path "$INST")"
  ANSWER=""; IFS= read -r ANSWER || true # fail-open-ok: EOF reads as no answer, which is not yes
  if [[ "$ANSWER" != yes ]]; then printf '\nunstamp.sh: not confirmed. Nothing has been changed.\n'; UN_SAID=1; exit 3; fi
fi

# --- apply: the settings first, so no Setlist hook runs on what follows ----------
FAILED=""
while IFS="$ROW_SEP" read -r name act val _; do
  [[ -n "$name" ]] || continue
  # Two keys, by name: a row naming any other key is never written.
  case "$name" in core.hooksPath|merge.ff) ;; *) FAILED="$FAILED$(shown "$name"): not a setting this script writes, refused"$'\n'; continue ;; esac
  case "$act" in
    restore) git -C "$INST" config --local "$name" "$val" || FAILED="$FAILED$name: could not be written"$'\n' ;;
    clear) git -C "$INST" config --local --unset-all "$name" || FAILED="$FAILED$name: could not be cleared"$'\n' ;;
  esac
done <<< "$SETTINGS"
if [[ -n "$AREC" ]]; then
  rm -f -- "$INST/.git/setlist/audit-record" || FAILED="$FAILED.git/setlist/audit-record: could not be removed"$'\n'
  rmdir -- "$INST/.git/setlist" 2>/dev/null || true # fail-open-ok: a directory holding anything else is left, and nothing reads it
fi
CONFIG_LAST=0
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  # .claude/sdd.json goes with the record, last, so a step
  # that fails leaves both and the re-run the result promises can finish.
  if [[ "$p" == .claude/sdd.json ]]; then CONFIG_LAST=1; continue; fi
  WHY="$(path_unsafe "$p")"
  if [[ -n "$WHY" ]]; then FAILED="$FAILED$(shown_path "$p"): $WHY, not removed"$'\n'; continue; fi
  rm -f -- "$INST/$p" || FAILED="$FAILED$(shown_path "$p"): could not be removed"$'\n'
  [[ ! -e "$INST/$p" ]] || FAILED="$FAILED$(shown_path "$p"): still present"$'\n'
done <<< "$REMOVE"
if [[ -z "$FAILED" && "$KEEP_REC" -eq 0 && "$CONFIG_LAST" -eq 1 ]]; then
  rm -f -- "$INST/.claude/sdd.json" || FAILED="$FAILED.claude/sdd.json: could not be removed"$'\n'
  [[ ! -e "$INST/.claude/sdd.json" ]] || FAILED="$FAILED.claude/sdd.json: still present"$'\n'
fi
REC_GONE=0
if [[ -z "$FAILED" && "$KEEP_REC" -eq 0 && "$HAVE_REC" -eq 1 ]]; then
  rm -f -- "$INST/$REC" || FAILED="$FAILED$REC: could not be removed"$'\n'
  [[ -e "$INST/$REC" ]] || REC_GONE=1
fi
# The directories last: one that held the configuration or the record is empty only once they are gone. A step
# that failed above keeps every directory, so the record and what it names stay together for the re-run.
RMDIRS_DONE=""
while IFS= read -r d; do
  [[ -n "$d" && -z "$FAILED" ]] || continue
  if rmdir -- "$INST/$d" 2>/dev/null; then RMDIRS_DONE="$RMDIRS_DONE$(shown_path "$d")"$'\n'; else FAILED="$FAILED$(shown_path "$d/"): not empty or not removable, left"$'\n'; fi
done <<< "$RMDIRS"
# THE RECORDED SETTINGS, the setlist-stamp keys, go when the remove finishes, whatever each row above read (restore,
# clear or leave): a key left behind would be kept by a later stamp, and the remove after it would set the settings
# back to what they were before the first stamp. A remove that does not finish keeps them with its record, for the
# re-run it promises. A linked worktree shares them with its main clone and leaves them. Keys still there after the
# removal are a step that failed, since the next stamp would keep them.
if [[ "$REPO_TOP" -eq 1 && -z "$FAILED" && "$KEEP_REC" -eq 0 ]]; then
  git -C "$INST" config --local --remove-section setlist-stamp 2>/dev/null || true # fail-open-ok: an absent section (a chained or unrecorded clone) is nothing to remove, and the read below says whether any key stays
  __ks=0; git -C "$INST" config --local --get-regexp '^setlist-stamp[.]' >/dev/null 2>&1 || __ks=$?
  [[ "$__ks" -eq 1 ]] || FAILED="${FAILED}setlist-stamp.* in the config of this clone: could not be removed"$'\n'
fi

# Holding work, as read after the apply: a directory the plan named that still holds something.
LEFT_WORK_AFTER=""
while IFS= read -r d; do
  [[ -n "$d" && -d "$INST/$d" && ! -L "$INST/$d" && -n "$(find "$INST/$d" -mindepth 1 -maxdepth 1 -print 2>/dev/null | head -n 1)" ]] || continue
  LEFT_WORK_AFTER="$LEFT_WORK_AFTER$(shown_path "$d/")"$'\n'
done <<< "$LEFT_WORK_RAW"
printf '\nunstamp.sh: the result for %s\n' "$(setlist_shown path "$INST")"
print_lists result
# A SETTING LEFT NAMING WHAT THIS RUN REMOVED: where
# core.hooksPath was left at the stamped .githooks and the run removed that directory, git runs no
# hook in this clone, and the line says so with the remedy.
if [[ "$REPO_TOP" -eq 1 && ! -e "$INST/.githooks" ]] && cfg_z core.hooksPath && [[ "${SLH_Z[0]-}" == "${HP_AS:-.githooks}" ]]; then # fail-open-ok: an unset or unreadable setting prints nothing, which names no dangling path
  printf 'Note:\n  core.hooksPath still names .githooks, which this run removed, so git runs no hook in this clone. To unset it: git config --local --unset core.hooksPath\n'
fi
if [[ "$HAVE_REC" -eq 1 ]]; then
  if [[ "$REC_GONE" -eq 1 ]]; then printf 'The record:\n  %s removed.\n' "$REC"; else printf 'The record:\n  %s kept, because %s; a re-run finishes.\n' "$REC" "$([[ -n "$FAILED" ]] && echo 'a step failed' || echo 'a file above could not be read')"; fi
fi
if [[ -n "$FAILED" ]]; then
  section "Failed:" "$FAILED"
  UN_SAID=1; exit 4
fi
[[ "$KEEP_REC" -eq 0 ]] || { printf 'unstamp.sh: not finished: a file or a setting above could not be read, so it, .claude/sdd.json and the record stay. Run git --version and jq --version here, then run /setlist:remove again.\n'; UN_SAID=1; exit 4; }
printf 'unstamp.sh: done. Nothing was committed: review the working tree (git status) and commit the removal yourself.\n'
UN_SAID=1
