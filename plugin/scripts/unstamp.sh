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
#   - every other stamped file listed by name and left: changed since the stamp,
#     not equal to the bytes of this plugin (with no record, which cannot date a change),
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
  exit 1
}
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
  exit 1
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

# --- the stamp destination set (mirrors the file plan in scripts/stamp.sh) -----
# <dest> TAB <kind> TAB <source below the plugin root>
#   tmpl     templated at the stamp: removable only by the record
#   verbatim copied byte for byte: removable by the record, or when equal to <source>
#   keep     the status record and the spec template: left whatever its bytes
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
.claude/hooks/forge-check.sh	.claude/sdd.json
.claude/hooks/trunk-audit.sh	.claude/sdd.json
.githooks/pre-commit	.claude/sdd.json
.githooks/pre-merge-commit	.claude/sdd.json
.githooks/pre-push	.claude/sdd.json
.githooks/setlist-hook-lib.sh	.claude/sdd.json
"

nl_has() { # nl_has <newline list> <line>
  case $'\n'"$1" in *$'\n'"$2"$'\n'*) return 0 ;; esac; return 1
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
  [[ -f "$INST/$REC" && ! -L "$INST/$REC" ]] || die "[ST-RECORD-MALFORMED] refusing: $REC is not a regular file." "restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), then run /setlist:remove again."
  jq -e '.record == 1 and (.files | type) == "object" and (.dirs | type) == "array"' "$INST/$REC" >/dev/null 2>&1 \
    || die "[ST-RECORD-MALFORMED] refusing: $REC does not parse as the stamp's record, so what the stamp wrote cannot be read." "restore .claude/stamp-record.json from git (git checkout -- .claude/stamp-record.json), then run /setlist:remove again."
  HAVE_REC=1
fi
rec_blob() { [[ "$HAVE_REC" -eq 1 ]] || return 0; jq -r --arg p "$1" '.files[$p] // empty' "$INST/$REC"; }
# THE FORGE CHECK ALONE: a record of mode "forge", or with no record a config recording "profile": "forge", read by
# the reader the refresh uses, on an instance that carries no more than the forge set. That add writes no git
# setting and no templated file but the config, so neither is read as something it wrote. With the record, a hooks
# path set after the add alone keeps the shape. A FORGE RECORD OVER A LARGER SET is what a later stamp that kept the
# record leaves (a retrofit by an older plugin over the add): under a config of another set, or armed beside a pre-push
# hook or a trunk audit, the record names four files of an instance that carries the hook set, so the remove refuses
# rather than take the check and leave the clone armed. Unarmed, it is a grow that did not finish, read below.
FORGE_SHAPE=0; FORGE_MORE=""
if [[ "$HAVE_REC" -eq 1 ]] && jq -e -s 'length == 1 and (.[0] | type == "object") and .[0].mode == "forge"' "$INST/$REC" >/dev/null 2>&1; then
  FORGE_PROFILE="forge"; [[ ! -f "$INST/.claude/sdd.json" ]] || FORGE_PROFILE="$(setlist_profile "$INST/.claude/sdd.json")" || true # fail-open-ok: an unreadable config reads as not forge, and refuses below only where the instance carries more than the add
  FORGE_MORE="$(setlist_forge_carries_more "$INST")" || FORGE_MORE=""
  # A pre-push that neither sources the hook library nor names itself as a Setlist hook belongs to the repository, and
  # so does a hooks path at .githooks beside it: the add is taken and that hook is left, named. A pre-push this script
  # cannot read is read as a Setlist hook, so it refuses.
  FORGE_REST="${FORGE_MORE//core.hooksPath is set to .githooks/}"
  if [[ "$FORGE_MORE" == *".githooks/pre-push is present"* && -f "$INST/.githooks/pre-push" && ! -L "$INST/.githooks/pre-push" && -r "$INST/.githooks/pre-push" ]] \
     && ! grep -q -e 'setlist-hook-lib.sh' -e 'setlist pre-push' "$INST/.githooks/pre-push" 2>/dev/null; then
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
IGNORED=""
REC_GITKEEPS=""
GK_DIRS=""
for __k in src tests; do
  __r="$(jq -r --arg k "$__k" '(.roles[$k] // "") | strings' "$INST/.claude/sdd.json" 2>/dev/null || true)" # fail-open-ok: an unreadable role admits no .gitkeep, which leaves the file
  __r="${__r%/}"
  [[ -z "$__r" ]] || GK_DIRS="$GK_DIRS$__r/.gitkeep"$'\n'
done
if [[ "$HAVE_REC" -eq 1 ]]; then
  while IFS= read -r __j; do
    [[ -n "$__j" ]] || continue
    __p="$(jq -r '. + "|"' <<< "$__j")"; __p="${__p%|}"
    [[ -n "$__p" ]] || continue
    if ! ctl_bytes "$__p"; then
      if printf '%s' "$DESTS" | cut -f1 | grep -qxF -- "$__p"; then continue; fi
      if nl_has "$GK_DIRS" "$__p" && [[ -z "$(path_unsafe "$__p")" ]]; then REC_GITKEEPS="$REC_GITKEEPS$__p"$'\n'; continue; fi
    fi
    IGNORED="$IGNORED$(shown "$__p")"$'\n'
  done < <(jq -r '.files | keys[] | @json' "$INST/$REC")
fi

# --- in a Claude Code session on this instance, the apply refuses ------------------
# Row H22 of the edition compatibility table: a session whose
# settings wire the bypass deny, with onFailure block, blocks every Bash command
# once the file of that hook is gone. The session directory is read from the CLAUDE_PID
# working directory; a session whose directory cannot be read refuses too.
CC_HERE=""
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
    CC_HERE="this runs inside a Claude Code session in this instance ($(shown "$SD")), whose settings still call the hooks the apply would remove, and a missing bypass deny blocks every later command of that session"
  fi
fi

# --- the plan: classify every candidate ------------------------------------------
UNSAFE=""
REMOVE=""; REMOVE_WHY=""
LEFT_CHANGED=""; LEFT_NOTOURS=""; LEFT_NOREC=""; LEFT_NOTPLUGIN=""; LEFT_KEEP=""; LEFT_RUN=""; BACKUPS=""
CANDS="$(printf '%s' "$DESTS" | cut -f1)"$'\n'"$REC_GITKEEPS"
while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  [[ -e "$INST/$p" || -L "$INST/$p" ]] || continue
  ps="$(shown_path "$p")"
  WHY="$(path_unsafe "$p")"
  if [[ -n "$WHY" ]]; then UNSAFE="$UNSAFE$ps: $WHY"$'\n'; continue; fi
  line="$(printf '%s' "$DESTS" | grep -F -- "$p	" | SLH_P="$p" awk -F'\t' '$1 == ENVIRON["SLH_P"]' | head -n 1 || true)" # fail-open-ok: a record .gitkeep has no row, handled below
  kind="$(printf '%s' "$line" | cut -f2)"; src="$(printf '%s' "$line" | cut -f3)"
  [[ -n "$kind" ]] || kind=tmpl
  if [[ "$kind" == keep ]]; then LEFT_KEEP="$LEFT_KEEP$ps"$'\n'; continue; fi
  if [[ -L "$INST/$p" || ! -f "$INST/$p" ]]; then LEFT_CHANGED="$LEFT_CHANGED$ps (not a regular file)"$'\n'; continue; fi
  rb="$(rec_blob "$p")"
  if [[ "$HAVE_REC" -eq 1 && -z "$rb" ]]; then LEFT_NOTOURS="$LEFT_NOTOURS$ps"$'\n'; continue; fi
  if [[ "$FORGE_SHAPE" -eq 1 && "$HAVE_REC" -eq 0 && "$kind" == tmpl && "$p" != .claude/sdd.json ]]; then LEFT_NOTOURS="$LEFT_NOTOURS$ps"$'\n'; continue; fi
  if [[ "$HAVE_REC" -eq 0 && "$kind" == tmpl ]]; then LEFT_NOREC="$LEFT_NOREC$ps"$'\n'; continue; fi
  cur="$(git hash-object --no-filters -- "$INST/$p")"
  if [[ -n "$rb" && "$cur" == "$rb" ]]; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps"$'\n'
  elif [[ "$kind" == verbatim && -f "$ROOT/$src" ]] && cmp -s "$ROOT/$src" "$INST/$p"; then
    REMOVE="$REMOVE$p"$'\n'; REMOVE_WHY="$REMOVE_WHY$ps (equal to this plugin's bytes)"$'\n'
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
  if [[ -e "$INST/$p.setlist-backup" || -L "$INST/$p.setlist-backup" ]]; then BACKUPS_RAW="$BACKUPS_RAW$p.setlist-backup"$'\n'; BACKUPS="$BACKUPS$(shown "$p.setlist-backup")"$'\n'; fi
done <<< "$CANDS"
for __d in .githooks .claude; do
  if [[ -d "$INST/$__d" && ! -L "$INST/$__d" ]]; then
    while IFS= read -r -d '' p; do
      [[ -n "$p" ]] || continue; p="${p#./}"
      nl_has "$BACKUPS_RAW" "$p" || { BACKUPS_RAW="$BACKUPS_RAW$p"$'\n'; BACKUPS="$BACKUPS$(shown "$p")"$'\n'; }
    done < <(cd "$INST" && find "./$__d" -name '*.setlist-backup' -print0 2>/dev/null | LC_ALL=C sort -z)
  fi
done
[[ -z "$UNSAFE" ]] || die_list "[ST-PATH-UNSAFE] refusing, because a path this would touch is not safely inside %t:" "remove the symlink each listed path names, then run /setlist:remove again."

# The couplings: a partner stays while a kept file still names it, TO A FIXED POINT:
# a kept partner keeps its own partners, so a forge check kept for
# an edited workflow keeps the audit it runs, the audit its library, and every kept reader the
# configuration; one pass would keep the check and remove what it needs, and it could only exit 2.
CPL_MOVED=1
while [[ "$CPL_MOVED" -eq 1 ]]; do
CPL_MOVED=0
while IFS=$'\t' read -r k partner; do
  [[ -n "$k" ]] || continue
  nl_has "$REMOVE" "$partner" || continue
  [[ -f "$INST/$k" ]] || continue
  nl_has "$REMOVE" "$k" && continue
  grep -qF -- "$(basename "$partner")" "$INST/$k" || continue
  REMOVE="$(printf '%s' "$REMOVE" | grep -vxF -- "$partner" || true)"; [[ -z "$REMOVE" ]] || REMOVE="$REMOVE"$'\n' # fail-open-ok: grep -v of the last line prints nothing and exits 1
  REMOVE_WHY="$(printf '%s' "$REMOVE_WHY" | grep -vE "^$(printf '%s' "$partner" | sed 's/[.[\*^$/]/\\&/g')( \(|$)" || true)"; [[ -z "$REMOVE_WHY" ]] || REMOVE_WHY="$REMOVE_WHY"$'\n' # fail-open-ok: as above
  nl_has "$LEFT_RUN" "$partner (still run by $k, which stays)" || LEFT_RUN="$LEFT_RUN$partner (still run by $k, which stays)"$'\n'
  CPL_MOVED=1
done <<< "$COUPLINGS"
done

# The directories the record says the stamp created, deepest first: removed when
# nothing would be left in them, else left as holding work.
RMDIRS=""; RMDIRS_SHOWN=""; LEFT_WORK=""
if [[ "$HAVE_REC" -eq 1 ]]; then
  while IFS= read -r d; do
    [[ -n "$d" ]] || continue
    WHY="$(path_unsafe "$d/x")"
    if [[ -n "$WHY" ]]; then UNSAFE="$UNSAFE$(shown_path "$d"): $WHY"$'\n'; continue; fi
    printf '%s\n%s' "$CANDS" "$REC_GITKEEPS" | grep -q -- "^$(printf '%s' "$d" | sed 's/[.[\*^$/]/\\&/g')/" || { IGNORED="$IGNORED$(shown "$d/")"$'\n'; continue; }
    [[ -d "$INST/$d" && ! -L "$INST/$d" ]] || continue
    left=0
    # Each entry read whole, NUL-delimited: `ls -A` read
    # line by line splits a name carrying a newline into lines that could each match a removable file.
    while IFS= read -r -d '' e; do
      e="${e##*/}"
      [[ -n "$e" ]] || continue
      case "$e" in *$'\n'*) left=1; break ;; esac
      nl_has "$REMOVE" "$d/$e" || nl_has "$RMDIRS" "$d/$e" || { left=1; break; }
    done < <(find "$INST/$d" -mindepth 1 -maxdepth 1 -print0)
    if [[ "$left" -eq 0 ]]; then RMDIRS="$RMDIRS$d"$'\n'; RMDIRS_SHOWN="$RMDIRS_SHOWN$(shown_path "$d")"$'\n'; elif [[ "$d" != specs ]]; then LEFT_WORK="$LEFT_WORK$(shown_path "$d/")"$'\n'; fi
  done < <(jq -r '.dirs[]' "$INST/$REC" | awk -F/ '{ print NF "\t" $0 }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2 | cut -f2-)
fi
[[ -z "$UNSAFE" ]] || die_list "[ST-PATH-UNSAFE] refusing, because a directory this would touch is not safely inside %t:" "remove the symlink each listed directory names, then run /setlist:remove again."

# --- the settings ----------------------------------------------------------------
# One line per setting: <name> TAB <action> TAB <value> TAB <what the plan says>
SETTINGS=""
# The settings rows are <name> <action> <value> <text>, split on 0x1F:
# read treats a TAB as whitespace, so an empty value (core.hooksPath "") would vanish as a field
# and the row text would be written into the setting. 0x1F never sits inside a field: ctrl_in refuses a
# value carrying it, shown() replaces it, and the names are the two literal keys.
ROW_SEP=$'\037'
REPO_TOP=0
if git -C "$INST" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  __top="$(git -C "$INST" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: empty mismatches and no setting is touched
  __gd="$(git -C "$INST" rev-parse --git-dir 2>/dev/null || true)"        # fail-open-ok: as above
  __gc="$(git -C "$INST" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: as above
  if [[ -n "$__top" && "$__top" -ef "$INST" && "$__gd" == "$__gc" ]]; then REPO_TOP=1; fi
fi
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
ctrl_in() { # ctrl_in <value> -> 0 when it carries a byte 0x01 to 0x1F or 0x7F
  local c
  c="$(printf '%s' "$1" | LC_ALL=C tr -d '\001-\037\177')"
  [[ "$c" != "$1" ]]
}
plan_setting() { # plan_setting <git name> <stamped value> <record key>
  local name="$1" stamped="$2" rk="$3" cur="" has=0 was_on was_val now
  # Each value read whole through the reader family: $(...) drops a trailing newline,
  # so a recorded value ending in one would pass the control-character test below and be restored cut.
  if slh_git_z "$INST" config --local -z --get "$name"; then cur="${SLH_Z[0]-}"; has=1; fi
  # The forge check alone sets neither setting, whatever value is there now (a hooks path set after the add
  # included), so the sentence says that and no more.
  if [[ "$FORGE_SHAPE" -eq 1 ]]; then
    now="absent"; [[ "$has" -eq 0 ]] || now="$(shown "$cur")"
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $now; the forge check alone never sets it, so it is left as it is"$'\n'
    return 0
  fi
  if [[ "$has" -eq 0 || "$cur" != "$stamped" ]]; then
    if [[ "$has" -eq 0 ]]; then
      SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is absent, not the stamped $(shown "$stamped"): it was unset after the stamp, or a stamp or a grow stopped before it set it; left as it is"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is $(shown "$cur"), not the stamped $(shown "$stamped"), so something else wrote it after the stamp; left as it is"$'\n'
    fi
    return 0
  fi
  if slh_git_z "$INST" config --local -z --get "setlist-stamp.${rk}Set" && was_on="${SLH_Z[0]-}"; then
    if [[ "$was_on" == true ]] && slh_git_z "$INST" config --local -z --get "setlist-stamp.$rk" && was_val="${SLH_Z[0]-}"; then
      if ctrl_in "$was_val"; then
        SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is the stamped $(shown "$stamped"), and the value this clone recorded from before the stamp, $(shown "$was_val"), carries a control character, so it is not a value this script writes; left. To unset it: git config --local --unset $name"$'\n'
        return 0
      fi
      SETTINGS="$SETTINGS$name${ROW_SEP}restore${ROW_SEP}$was_val${ROW_SEP}restored to $(shown "$was_val"), its value before the stamp (recorded in this clone)"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset, as it was before the stamp (recorded in this clone)"$'\n'
    fi
  elif [[ "$name" == core.hooksPath && -n "$CHAIN" ]] && ctrl_in "$CHAIN"; then
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is the stamped $(shown "$stamped"), and \"hooks_chain\" in .claude/sdd.json, $(shown "$CHAIN"), carries a control character, so it is not a value this script writes; left. To unset it: git config --local --unset $name"$'\n'
  elif [[ "$name" == core.hooksPath && -n "$CHAIN" ]]; then
    if [[ "$CHAIN" == '$GIT_DIR/hooks' ]]; then
      SETTINGS="$SETTINGS$name${ROW_SEP}clear${ROW_SEP}-${ROW_SEP}unset, so git runs the chained layer in .git/hooks again (\"hooks_chain\" in .claude/sdd.json)"$'\n'
    else
      SETTINGS="$SETTINGS$name${ROW_SEP}restore${ROW_SEP}$CHAIN${ROW_SEP}restored to $(shown "$CHAIN"), the chained layer (\"hooks_chain\" in .claude/sdd.json)"$'\n'
    fi
  else
    SETTINGS="$SETTINGS$name${ROW_SEP}leave${ROW_SEP}-${ROW_SEP}is the stamped $(shown "$stamped"), and what it was before the stamp cannot be known here: this clone has no record of it (the stamp predates 2.16.0, /scaffold or you wrote it, or this is another clone); left. To unset it: git config --local --unset $name"$'\n'
  fi
}
if [[ "$REPO_TOP" -eq 1 ]]; then
  plan_setting core.hooksPath .githooks hooksPath
  plan_setting merge.ff false mergeFf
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
  section "$w, unchanged since the stamp:" "$REMOVE_WHY"
  if [[ "$1" == plan ]]; then section "$w, directories the stamp created that are now empty:" "$RMDIRS_SHOWN"
  else section "$w, directories the stamp created that are now empty:" "$RMDIRS_DONE"; fi
  section "$l, changed since the stamp:" "$LEFT_CHANGED"
  section "$l, not equal to this plugin's bytes (another release's, or yours):" "$LEFT_NOTPLUGIN"
  section "$l, not written by the stamp:" "$LEFT_NOTOURS"
  section "$l, templated at the stamp, and no record to compare:" "$LEFT_NOREC"
  section "$l, still run by a file that stays:" "$LEFT_RUN"
  section "$l, holding work:" "$LEFT_WORK"
  section "$l, the status record and specs/ (always kept):" "$(printf 'specs/\n%s' "$(printf '%s' "$LEFT_KEEP" | grep -v '^specs/' || true)")" # fail-open-ok: an empty filter is an empty list
  section "$l, backups (bytes from before Setlist replaced a file):" "$BACKUPS"
  section "Named in the record and ignored (outside the stamp's own paths):" "$IGNORED"
  if [[ "$REPO_TOP" -eq 1 ]]; then
    section "$r:" "$(printf '%s' "$SETTINGS" | awk -F "$ROW_SEP" 'NF { print $1 ": " $4 }')"
  else
    printf '%s\n  %s\n' "$r:" "none touched: $(shown "$INST") is not the top of its own git repository (or is a linked worktree)"
  fi
  # A required check that never reports holds its pull request: the removal of the workflow is one.
  if printf '%s\n' "$REMOVE_WHY" | grep -qx '.github/workflows/setlist-forge-check.yml'; then
    printf 'The forge:\n  where the trunk requires the status check "setlist forge check", the pull request that removes the workflow cannot merge until that requirement is taken out of the ruleset.\n'
  fi
  if [[ -n "$AREC" ]]; then
    if [[ "$1" == plan ]]; then printf 'The trunk audit record (a cache, rebuilt by the next push):\n  %s will be removed.\n' "$AREC"
    elif [[ ! -e "$INST/$AREC" ]]; then printf 'The trunk audit record:\n  %s removed.\n' "$AREC"; fi
  fi
  if [[ "$HAVE_REC" -eq 1 ]]; then
    if [[ "$1" == plan ]]; then printf 'The record:\n  %s will be removed last.\n' "$REC"; fi
  else
    printf 'The record:\n  none: this instance was stamped before 2.16.0, so only files equal to this plugin'"'"'s bytes are removed, every templated file is left, and no directory is removed.\n'
  fi
}

printf 'unstamp.sh: the plan for %s\n' "$(shown "$INST")"
print_lists plan
if [[ "$MODE" == dry ]]; then
  [[ -z "$CC_HERE" ]] || printf 'Note: an apply would refuse here: %s.\n' "$CC_HERE"
  printf 'unstamp.sh: dry run; nothing has been changed.\n'
  exit 0
fi
[[ -z "$CC_HERE" ]] || die "[ST-IN-SESSION] refusing to apply: $CC_HERE." "run the command /setlist:remove gave you from a terminal outside the Claude Code session."
if [[ "$MODE" == ask ]]; then
  printf 'Type yes to unstamp %s: ' "$(shown "$INST")"
  ANSWER=""; IFS= read -r ANSWER || true # fail-open-ok: EOF reads as no answer, which is not yes
  if [[ "$ANSWER" != yes ]]; then printf '\nunstamp.sh: not confirmed. Nothing has been changed.\n'; exit 3; fi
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
if [[ "$REPO_TOP" -eq 1 && -z "$FAILED" ]] && ! printf '%s' "$SETTINGS" | cut -d "$ROW_SEP" -f2 | grep -qx leave; then
  git -C "$INST" config --local --remove-section setlist-stamp 2>/dev/null || true # fail-open-ok: an absent section (a chained or unrecorded clone) is nothing to remove
fi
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
RMDIRS_DONE=""
while IFS= read -r d; do
  [[ -n "$d" ]] || continue
  if rmdir -- "$INST/$d" 2>/dev/null; then RMDIRS_DONE="$RMDIRS_DONE$(shown_path "$d")"$'\n'; else FAILED="$FAILED$(shown_path "$d/"): not empty or not removable, left"$'\n'; fi
done <<< "$RMDIRS"
if [[ -z "$FAILED" && "$CONFIG_LAST" -eq 1 ]]; then
  rm -f -- "$INST/.claude/sdd.json" || FAILED="$FAILED.claude/sdd.json: could not be removed"$'\n'
  [[ ! -e "$INST/.claude/sdd.json" ]] || FAILED="$FAILED.claude/sdd.json: still present"$'\n'
fi
if [[ -z "$FAILED" && "$HAVE_REC" -eq 1 ]]; then
  rm -f -- "$INST/$REC" || FAILED="$FAILED$REC: could not be removed"$'\n'
fi

printf '\nunstamp.sh: the result for %s\n' "$(shown "$INST")"
print_lists result
# A SETTING LEFT NAMING WHAT THIS RUN REMOVED: where
# core.hooksPath was left at the stamped .githooks and the run removed that directory, git runs no
# hook in this clone, and the line says so with the remedy.
if [[ "$REPO_TOP" -eq 1 && ! -e "$INST/.githooks" ]] && { slh_git_z "$INST" config --local -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == .githooks ]]; }; then # fail-open-ok: an unset or unreadable setting prints nothing, which names no dangling path
  printf 'Note:\n  core.hooksPath still names .githooks, which this run removed, so git runs no hook in this clone. To unset it: git config --local --unset core.hooksPath\n'
fi
if [[ "$HAVE_REC" -eq 1 ]]; then
  if [[ -z "$FAILED" ]]; then printf 'The record:\n  %s removed.\n' "$REC"; else printf 'The record:\n  %s kept, because a step failed; a re-run finishes.\n' "$REC"; fi
fi
if [[ -n "$FAILED" ]]; then
  section "Failed:" "$FAILED"
  exit 4
fi
printf 'unstamp.sh: done. Nothing was committed: review the working tree (git status) and commit the removal yourself.\n'
