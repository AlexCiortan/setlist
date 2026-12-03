#!/usr/bin/env bash
# Refresh the stamped enforcement files of an existing instance from this plugin
# tree, with direction: a byte comparison alone cannot tell newer from older, and
# so could reinstall older hooks over newer ones while reporting success.
#
# Usage:
#   refresh-instance.sh <instance-dir>            report what would change
#   refresh-instance.sh --apply <instance-dir>    perform the refresh
#   refresh-instance.sh --observe [--merges N] [--trunk <name>] --role <path>... <repo>
#       what the trunk audit would have refused over the last N merges of a repository,
# for a repository Setlist never touched; writes nothing there
#   refresh-instance.sh --delta [--merges N] <instance-dir>
#       the verdict delta: the stamped audit and the plugin audit, both over the instance and its
# last N merges, printed both ways before an upgrade lands
#
# The default is a report because a stamped copy that differs may be a fork the
# instance made deliberately, and Part 8c is explicit that a customized stamped
# copy is a fork to surface, never a file to silently overwrite. The reporting
# run gives the upgrade session the file list to diff before it commits to
# anything.
#
# What this refuses, and why refusal rather than a best guess (a check that
# cannot evaluate its predicate denies and says why, and never falls through):
#   - the version of the plugin itself is undeterminable
#   - jq is absent, so the version the instance records cannot be read
#   - .claude/sdd.json is absent or does not parse
#   - sdd.json records a version this script cannot read
#   - the recorded version is NEWER than the version of this plugin (the downgrade case)
#   - a newer tree of this same plugin sits in the cache, meaning this session
#     is stale and its hook bytes are the old ones (--apply only)
# An instance that records no version at all is NOT a refusal: it was stamped
# before the field existed, which is a move forward by definition, and refusing
# would strand exactly the instances a refresh is meant to repair.
#
# Exit codes:
#   0  the refresh reported, or applied completely
#   1  a refusal (any of the conditions above); nothing was copied
#   3  applied INCOMPLETELY: the hook bytes and the version record are
#      current, but .claude/settings.json still needs a hand edit named in the
#      output. This script does not rewrite that file, because it holds the
#      instance permissions and model settings next to the hook block.
#      Part of what the new version promises is not in force until the edit
#      lands, and an incomplete refresh must not exit 0 and read as a finished
#      one.

set -u

die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  printf '%s\n' "refresh-instance.sh: $1" >&2
  [ -z "${2:-}" ] || printf 'Next: %s\n' "$2" >&2
  exit 1
}

# THE DELIVERY LIBRARY LOADS FIRST, so an argument this script refuses is
# printed through its printer (setlist_shown) like every other value an instance or a caller hands it.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] \
  || die "scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Refusing to continue."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
declare -f hooks_layer_is_ours >/dev/null \
  || die "setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to run with the displacement guard absent."

APPLY=no
# THE TWO REPORT MODES (--observe and --delta), parsed only when named
# first, so every existing spelling of this command reads as it did.
REPORT_MODE=""
OBS_MERGES=50
OBS_TRUNK=""
OBS_ROLES=()
if [[ "${1:-}" == "--observe" || "${1:-}" == "--delta" ]]; then
  REPORT_MODE="${1#--}"
  shift
  while [[ $# -gt 1 ]]; do
    case "$1" in
      --merges|--trunk|--role)
        [[ $# -ge 3 ]] || die "$1 needs a value, followed by the directory"
        case "$1" in
          --merges) OBS_MERGES="$2" ;;
          --trunk)  [[ "$REPORT_MODE" == "observe" ]] || die "--trunk is --observe's: --delta reads the trunk the instance records"; OBS_TRUNK="$2" ;;
          --role)   [[ "$REPORT_MODE" == "observe" ]] || die "--role is --observe's: --delta reads the roles the instance records"; OBS_ROLES[${#OBS_ROLES[@]}]="$2" ;;
        esac
        shift 2 ;;
      *) die "--$REPORT_MODE: unknown argument '$(setlist_shown path "$1")' (usage: --observe [--merges N] [--trunk <name>] --role <path>... <repo>, or --delta [--merges N] <instance-dir>)" ;;
    esac
  done
  [[ "$OBS_MERGES" =~ ^[1-9][0-9]*$ ]] || die "--merges takes a positive whole number of merges; got '$(setlist_shown path "$OBS_MERGES")'"
elif [[ "${1:-}" == "--apply" ]]; then
  APPLY=yes
  shift
fi
[[ $# -eq 1 ]] || die "usage: refresh-instance.sh [--apply] <instance-dir>, or --observe [--merges N] [--trunk <name>] --role <path>... <repo>, or --delta [--merges N] <instance-dir>"
INSTANCE="$1"
[[ -d "$INSTANCE" ]] || die "not a directory: $(setlist_shown path "$INSTANCE")"

# The private copy the report modes read (obs_clone below) is made by the one
# function in private-copy.sh, beside this file. Sourcing fails closed: without
# it no copy can be made, and the modes would have nothing private to read.
[[ -f "$SCRIPT_DIR/private-copy.sh" ]] \
  || die "scripts/private-copy.sh is missing, so the private copy the audit reads cannot be made. Nothing was written."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/private-copy.sh"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOKS="$ROOT/templates/hooks"
[[ -d "$HOOKS" ]] || die "templates/hooks/ not found at the plugin root ($ROOT)"

PLUGIN_VERSION="$(bash "$SCRIPT_DIR/plugin-version.sh" "$ROOT")" \
  || die "refusing to refresh: this plugin's own version is undeterminable, so the direction of the move cannot be established"

# --- OBSERVE AND THE VERDICT DELTA ---------------------------------
# Both modes ask the trunk audit what it WOULD refuse, over the last N merges on
# the first-parent line of the trunk, and both write NOTHING in the repository they
# read: the audit runs in a private clone (git clone --shared: the clone borrows
# the objects and the source is not touched), which is deleted on exit, and any
# configuration the question needs is written into that clone only. The clone
# is --no-checkout: checked out at
# the trunk it materialised the tracked symlinks of the history, and a link at
# .claude or .claude/sdd.json carried the configuration write out of the clone,
# into the observed repository, over a file outside it, and through an
# instance into its shared configuration, truncating it. With nothing checked out no
# tracked path exists to follow, and the audit reads history, not the worktree
# (its case probe beside a role directory falls back to the root of the clone). The
# audit reads history and runs no command from it, so a foreign history executes
# nothing. It carries the close checks too (the Closing report, the QA verdict,
# the close review, Owns:), so one run answers both; the forge check is not run,
# because a history has no pull request to ask the forge about.
OBS_DIR=""
OBS_CLONE=""
OBS_AUDIT_OUT=""
OBS_AUDIT_RC=0
obs_cleanup() { [[ -z "$OBS_DIR" ]] || rm -rf "$OBS_DIR"; }
obs_text() { # obs_text <text> -> one line, cut at 160 characters: the text bound of the family (spec 0225), C1 and bidi controls gone too
  slh_bound text "$1" | LC_ALL=C cut -c1-160
}
obs_clone() { # obs_clone <repo> <trunk> -> sets OBS_CLONE, the clone at the trunk with nothing checked out (never in a subshell: the trap belongs to this shell)
  local c
  if [[ -z "$OBS_DIR" ]]; then
    OBS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/setlist-observe.XXXXXX")" || die "no private workspace for the clone; check TMPDIR. Nothing was written."
    trap obs_cleanup EXIT
  fi
  c="$OBS_DIR/clone"
  private_copy -q --shared --no-checkout -b "$2" -- "$1" "$c" >/dev/null 2>&1 \
    || die "could not make a private copy of the repository to read it (a shared copy with nothing checked out, at the trunk $(obs_text "$2"), failed). Nothing was written."
  OBS_CLONE="$c"
}
obs_range() { # obs_range <repo> <tip> -> "since merges commits": the parent of the Nth-newest first-parent merge, or the root
  # Every call read for its status: otherwise a walk git could not
  # finish would read as an empty history and print "nothing to read" at exit 0. A failed
  # call returns 1, and the caller refuses by the code of the audit.
  local repo="$1" tip="$2" list nth since nm nc
  list="$(git -C "$repo" rev-list --first-parent --merges "$tip" 2>/dev/null)" || return 1
  nth="$(sed -n "${OBS_MERGES}p" <<< "$list")"
  if [[ -n "$nth" ]]; then
    since="$(git -C "$repo" rev-parse --verify --quiet "$nth^1" 2>/dev/null)" || return 1
  else
    list="$(git -C "$repo" rev-list --first-parent "$tip" 2>/dev/null)" || return 1
    since="$(tail -n1 <<< "$list")"
  fi
  [[ -n "$since" ]] || return 1
  list="$(git -C "$repo" rev-list --first-parent --merges "$since..$tip" 2>/dev/null)" || return 1
  nm="$(awk 'NF { n++ } END { print n + 0 }' <<< "$list")"
  list="$(git -C "$repo" rev-list --first-parent "$since..$tip" 2>/dev/null)" || return 1
  nc="$(awk 'NF { n++ } END { print n + 0 }' <<< "$list")"
  printf '%s %s %s' "$since" "$nm" "$nc"
}
obs_range_line() { # obs_range_line <repo> <trunk> <since> <merges> <commits>
  local repo="$1" since="$3" root=""
  [[ "$4" -lt "$OBS_MERGES" ]] && root=", fewer than $OBS_MERGES merges on this line, so the range reaches back to the root commit (the root itself is not audited)"
  printf 'range: the last %s merge(s) on %s, %s commit(s) on its first-parent line, after %s (%s, exclusive) up to %s (%s)%s\n' \
    "$4" "$(obs_text "$2")" "$5" "$(git -C "$repo" rev-parse --short "$since")" "$(obs_text "$(git -C "$repo" log --no-show-signature --no-color -1 --format=%s "$since")")" \
    "$(git -C "$repo" rev-parse --short "$2")" "$(obs_text "$(git -C "$repo" log --no-show-signature --no-color -1 --format=%s "$2")")" "$root"
}
obs_refusals() { # obs_refusals <audit output> <range commits, short, one per line> -> "sha<TAB>key<TAB>shown" per refusal in range
  local out="$1" inrange="$2" line sha rest code
  while IFS= read -r line; do
    case "$line" in VIOLATION\ *) ;; *) continue ;; esac
    rest="${line#VIOLATION }"; sha="${rest%% *}"; rest="${rest#"$sha"}"; rest="${rest#"${rest%%[! ]*}"}"
    grep -qx -- "$sha" <<< "$inrange" || continue
    if [[ "$rest" =~ ^\[(SLH-[A-Z0-9-]+)\] ]]; then
      code="${BASH_REMATCH[1]}"
      printf '%s\t%s\t[%s]\n' "$sha" "$code" "$code"
    else
      # No code: an audit stamped before plugin 2.12.0 printed nine refusals as a
      # sentence alone, and 2.12.0 gives each a code. Such
      # a sentence is keyed by the code it now carries, so the delta across the
      # upgrade compares a refusal with itself rather than listing it on both sides;
      # any other codeless line is keyed by its first six words.
      code=""
      case "$rest" in
        "parentless commit carrying feature code offered as "*) code=SLH-PARENTLESS-COMMIT ;;
        "feature code committed directly to "*) code=SLH-DIRECT-COMMIT ;;
        "chore-shaped merge with no recorded completion"*) code=SLH-UNSPECCED-MERGE ;;
        "spec "*" has several files matching specs/"*) code=SLH-SPEC-DUPLICATE ;;
        "spec "*" marked CLOSED with no specs/"*) code=SLH-CLOSES-NO-SPEC-FILE ;;
        "spec "*" was marked CLOSED without:"*) code=SLH-CLOSE-INCOMPLETE ;;
        "spec "*" reached "*" without:"*) code=SLH-MERGE-INCOMPLETE ;;
        "role-path code reached "*" under specs that were already CLOSED before it"*) code=SLH-CLOSES-NO-SPEC ;;
        "the merge commit itself introduced role-path files that no parent carries"*) code=SLH-MERGE-INJECTED-FILE ;;
      esac
      if [[ -n "$code" ]]; then
        printf '%s\t%s\t[%s]\n' "$sha" "$code" "$code"
      else
        printf '%s\t%s\t%s\n' "$sha" "$(awk '{ for (i = 1; i <= 6 && i <= NF; i++) printf "%s%s", (i > 1 ? " " : ""), $i }' <<< "$rest")" "$(obs_text "$rest")"
      fi
    fi
  done <<< "$out"
}
obs_audit() { # obs_audit <audit-script> <clone> [args] -> sets OBS_AUDIT_OUT and OBS_AUDIT_RC (never in a subshell)
  OBS_AUDIT_RC=0
  OBS_AUDIT_OUT="$(env -u CLAUDE_PLUGIN_ROOT bash "$1" "$2" "${@:3}" 2>&1)" || OBS_AUDIT_RC=$?
  # An exit of 0 or 1 with no line counting what was audited is an audit that did
  # not finish reading, so it reads as exit 2 and the sentence joins the output.
  if [[ "$OBS_AUDIT_RC" -le 1 ]] && ! grep -qE '^audited [0-9]+ commits on ' <<< "$OBS_AUDIT_OUT"; then
    OBS_AUDIT_OUT="${OBS_AUDIT_OUT:+$OBS_AUDIT_OUT
}the trunk audit ended at exit $OBS_AUDIT_RC without the line that counts what it audited, so it did not finish reading; a check that could not run has not passed."
    OBS_AUDIT_RC=2
  fi
}
OBS_HEADER='what the trunk audit WOULD refuse had this repository adopted Setlist at the start of the range (by commit; the code where the audit gives one, its own sentence where it does not):'

# THE JQ LINE ENDING. A native jq on Windows ends every line in CRLF,
# and Git Bash drops a CR only at the very end of a command substitution, so
# every line of a jq list but the last kept one ("src\r") and each verdict read
# from a list failed open. jq -b (jq 1.7 and later) writes LF there. The probe
# reads a two-line list, so a jq that ends lines in CR is found on any platform;
# one that also refuses -b fails the output probe of this file and is refused by name.
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
if [[ "$REPORT_MODE" == "observe" ]]; then
  OBS_REPO="$INSTANCE"
  git -C "$OBS_REPO" rev-parse --git-dir >/dev/null 2>&1 || die "--observe: $(obs_text "$OBS_REPO") is not a git repository, so there is no history to read. Nothing was written."
  [[ "$(git -C "$OBS_REPO" rev-parse --is-shallow-repository 2>/dev/null)" != "true" ]] \
    || die "--observe: this is a shallow clone, so the merges in the range may not be here to read; fetch the full history (git fetch --unshallow) and retry. Nothing was written."
  command -v jq >/dev/null 2>&1 && [[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" == "x" ]] \
    || die "--observe: jq is missing or not working here, and the audit reads its configuration with it. Nothing was written."
  if [[ -z "$OBS_TRUNK" ]]; then
    OBS_TRUNK="$(git -C "$OBS_REPO" symbolic-ref --short HEAD 2>/dev/null || true)" # fail-open-ok: an empty trunk is refused on the next line
  fi
  [[ -n "$OBS_TRUNK" ]] && git -C "$OBS_REPO" rev-parse --verify --quiet "refs/heads/$OBS_TRUNK^{commit}" >/dev/null 2>&1 \
    || die "--observe: the trunk $(obs_text "${OBS_TRUNK:-(none: HEAD is detached)}") is not a local branch here; name the branch this project merges onto with --trunk. Nothing was written."
  [[ "${#OBS_ROLES[@]}" -gt 0 ]] \
    || die "--observe: no --role given. The audit judges the commits that touch a role path (where the feature code lives: src, lib, app ...), so it needs at least one. Nothing was written."
  for r in "${OBS_ROLES[@]}"; do
    case "$r" in ''|/*|*..*|.) die "--observe: the role path $(obs_text "$r") is not a clean path relative to the repository root. Nothing was written." ;; esac
  done
  obs_clone "$OBS_REPO" "$OBS_TRUNK"; OBS_C="$OBS_CLONE"
  mkdir -p "$OBS_C/.claude"
  jq -n --arg trunk "$OBS_TRUNK" --arg version "$PLUGIN_VERSION" '{trunk: $trunk, roles: {src: $ARGS.positional}, plugin: {version: $version}}' --args "${OBS_ROLES[@]}" > "$OBS_C/.claude/sdd.json" \
    || die "--observe: could not write the configuration into the private clone. Nothing was written in the repository."
  OBS_RANGE="$(obs_range "$OBS_C" "$OBS_TRUNK")" \
    || die "[SLH-AUDIT-GIT-FAILED] --observe: git could not read the history of $(obs_text "$OBS_TRUNK") (a missing or corrupt object, an object file git cannot read, or a git process killed mid-read), so observe read nothing: an answer git could not produce is not an empty answer. Nothing was written." "run git fsck in the repository to name the damaged object."
  read -r OBS_SINCE OBS_NM OBS_NC <<< "$OBS_RANGE"
  printf 'observe (plugin %s): %s, read in a private clone; nothing was installed or written in it.\n' "$PLUGIN_VERSION" "$(obs_text "$OBS_REPO")"
  printf 'roles: %s\n' "$(obs_text "${OBS_ROLES[*]}")"
  obs_range_line "$OBS_C" "$OBS_TRUNK" "$OBS_SINCE" "$OBS_NM" "$OBS_NC"
  if [[ "$OBS_NC" -eq 0 ]]; then
    printf 'nothing to read: %s carries no commit after its root.\n' "$(obs_text "$OBS_TRUNK")"
    exit 0
  fi
  obs_audit "$SCRIPT_DIR/trunk-audit.sh" "$OBS_C" --since "$OBS_SINCE"; OBS_OUT="$OBS_AUDIT_OUT"
  if [[ "$OBS_AUDIT_RC" -ge 2 ]]; then
    printf 'the audit could not read this history (exit %s):\n' "$OBS_AUDIT_RC"
    printf '%s\n' "$OBS_OUT" | tail -n3 | while IFS= read -r l; do printf '  %s\n' "$(obs_text "$l")"; done
    exit 1
  fi
  OBS_INRANGE="$(git -C "$OBS_C" log --no-show-signature --no-color --first-parent --format=%h "$OBS_SINCE..$OBS_TRUNK")"
  OBS_LIST="$(obs_refusals "$OBS_OUT" "$OBS_INRANGE")"
  printf '%s\n' "$OBS_HEADER"
  if [[ -z "$OBS_LIST" ]]; then
    printf '  none\n'
  else
    printf '%s\n' "$OBS_LIST" | while IFS="$(printf '\t')" read -r sha _ shown; do
      printf '  %s %s  %s\n' "$sha" "$shown" "$(obs_text "$(git -C "$OBS_C" log --no-show-signature --no-color -1 --format=%s "$sha")")"
    done
  fi
  printf '%s\n' "$OBS_OUT" | grep -E '^audited ' | sed 's/^/the audit: /'
  printf 'This is a report: nothing above was refused, and exit 0 says the read completed. To adopt, run /setlist:retrofit here: it installs the hooks that would refuse these. Each code is listed in the refusal index, Appendix D of setlist-operations.md in the Setlist plugin.\n'
  exit 0
fi

SDD="$INSTANCE/.claude/sdd.json"
# The instance path and its config path as printed: the path kind, so a
# plain path prints as it stands and one carrying a control byte prints quoted with the byte replaced.
SDD_SHOWN="$(setlist_shown path "$SDD")"
[[ -f "$SDD" ]] || die "refusing to refresh: no .claude/sdd.json at $(setlist_shown path "$INSTANCE"), so this is not a framework instance (or its config is missing)"

command -v jq >/dev/null 2>&1 \
  || die "refusing to refresh: jq is not installed, so the version recorded in .claude/sdd.json cannot be read and a downgrade would be indistinguishable from an upgrade. Install jq, then retry."

# JQ PRESENT IS NOT JQ USABLE. jq is probed by OUTPUT before the config is
# read. Under a jq that exits 0 printing nothing the recorded version would
# read as EMPTY, the empty read would be taken as "stamped before the version
# was recorded", the downgrade guard would stand down, and the version write
# below would truncate .claude/sdd.json to zero bytes while the summary
# reported success.
[[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" == "x" ]] \
  || die "refusing to refresh: jq is installed but does not work here (run on a one-key document it did not print the value back: it exited nonzero, or exited 0 and printed nothing), so the version recorded in .claude/sdd.json cannot be read and a downgrade would be indistinguishable from an upgrade. \
Run 'jq --version' to see the failure; a broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. Nothing was written."

jq -e . "$SDD" >/dev/null 2>&1 \
  || die "refusing to refresh: $SDD_SHOWN does not parse as JSON, so the recorded plugin version cannot be read. Fix the file, then retry."

# ABSENT AND UNREADABLE ARE DIFFERENT ANSWERS. When .plugin is present but
# not an object, reading .plugin.version directly makes jq exit nonzero
# with "Cannot index string with string"; the error goes to stderr, the
# substitution captures an empty stdout, and the empty value would read as
# "stamped before the plugin version was recorded". An instance recording a
# NEWER plugin in a malformed field would then be refreshed FORWARD, the older
# enforcement files written over the newer ones, and report mode would print
# "forward". So that shape is refused here, and the downgrade guard cannot
# fail open.
if ! RECORDED="$(jq -r 'if has("plugin") and ((.plugin | type) != "object") then error("plugin-not-object") else (.plugin.version // empty) end' "$SDD" 2>/dev/null)"; then
  die "refusing to refresh: .claude/sdd.json has a .plugin field that is not an object, so the version this instance records cannot be read and a downgrade would be indistinguishable from an upgrade. A check that could not run has not passed. Make .plugin an object, for example {\"version\": \"2.6.1\"}, then retry. Nothing was written."
fi

# --- direction ----------------------------------------------------------------

if [[ -z "$RECORDED" ]]; then
  DIRECTION=forward
  FROM="none recorded (stamped before the plugin version was recorded)"
else
  FROM="$RECORDED"
  # fail-open-ok: an empty CMP is handled by the *) branch below, which
  # refuses. The error is discarded here so the refusal can name the value.
  CMP="$(bash "$SCRIPT_DIR/plugin-version.sh" --compare "$PLUGIN_VERSION" "$RECORDED" 2>/dev/null || true)"
  case "$CMP" in
    newer) DIRECTION=forward ;;
    same)  DIRECTION=same ;;
    older)
      die "refusing to refresh: this would move the instance BACKWARDS. The instance records plugin $(setlist_shown text "$RECORDED"); this plugin tree is $PLUGIN_VERSION. Refreshing would reinstall the older enforcement files over the newer ones and report success. If the older plugin is the one you want, say so deliberately by editing .plugin.version in $SDD_SHOWN first."
      ;;
    *)
      # The value is text from the instance, so it is printed through the printer family.
      __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
      slh_line "%t" "$RECORDED"
      if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
      die "refusing to refresh: $SDD_SHOWN records a plugin version this script cannot read ('$SLH_LINE'), so the direction of the move cannot be established. Correct the value, then retry."
      ;;
  esac
fi

# --- session skew --------------------------------------------------------------

SKEW_OUT="$(bash "$SCRIPT_DIR/plugin-skew.sh" "$ROOT" 2>&1)"
SKEW_RC=$?
if [[ "$SKEW_RC" -eq 1 && "$APPLY" == "yes" ]]; then
  printf '%s\n' "$SKEW_OUT" >&2
  die "refusing to refresh: this session is not bound to the newest plugin tree present in the cache, so it would install the older hook bytes and report an upgrade. Restart the session, then retry."
fi

# --- the four stamped enforcement files ---

STAMPED_HOOKS="scope-hook regrounding-hook stop-hook bypass-deny"
# RETIRED: the two Bash advisory gates. No longer stamped,
# and never removed by this script: removal from a repository someone else owns is
# destructive, so what is left of them is REPORTED with the exact edit and the
# owner makes it.
RETIRED_HOOKS="commit-gate close-gate"
CHANGED=""
SAME=""
NEW=""
for h in $STAMPED_HOOKS; do
  dest="$INSTANCE/.claude/hooks/$h.sh"
  if [[ ! -f "$dest" ]]; then
    NEW="$NEW $h.sh"
  elif cmp -s "$HOOKS/$h.sh" "$dest"; then
    SAME="$SAME $h.sh"
  else
    CHANGED="$CHANGED $h.sh"
  fi
done

# --- the stamped skill and agent files ----------------------
# These template files reach an upgraded instance through the same NEW / SAME /
# CHANGED shape as the session hooks: the verify skill Claude Code asks for
# before a commit, the close reviewer, the qa-verifier, and the spec reader
# (the pre-build reading at approval). Without this an agent arrives only
# where it is missing, so an instance keeps the one it was stamped with. A
# differing copy is replaced and kept beside it as .setlist-backup, the rule of
# the git hooks.
STAMPED_FILES=".claude/skills/verify/SKILL.md .claude/agents/close-reviewer.md .claude/agents/qa-verifier.md .claude/agents/spec-reader.md"
SF_CHANGED=""; SF_SAME=""; SF_NEW=""
stamped_file_src() { # stamped_file_src <.claude/rel> -> the template it is stamped from
  printf '%s/templates/claude/%s' "$ROOT" "${1#.claude/}"
}
for f in $STAMPED_FILES; do
  if [[ ! -f "$INSTANCE/$f" ]]; then
    SF_NEW="$SF_NEW $f"
  elif cmp -s "$(stamped_file_src "$f")" "$INSTANCE/$f"; then
    SF_SAME="$SF_SAME $f"
  else
    SF_CHANGED="$SF_CHANGED $f"
  fi
done

# The retired files still present. A symlink counts and is not followed.
RETIRED_FILES=""
for h in $RETIRED_HOOKS; do
  if [[ -e "$INSTANCE/.claude/hooks/$h.sh" || -L "$INSTANCE/.claude/hooks/$h.sh" ]]; then
    RETIRED_FILES="$RETIRED_FILES .claude/hooks/$h.sh"
  fi
done

# --- the GIT hooks, the enforcement boundary -----------------------------------
#
# The four files above are the ADVISORY layer; the guarantee lives in git hooks
# stamped into a tracked .githooks/ plus two git config settings. A refresh that
# skipped them would leave an UPGRADED instance recording the new plugin and
# reporting its hooks current with no boundary at all, while a freshly stamped
# one has one: strictly weaker than before the upgrade while told it is current.
# The set and its delivery belong to the delivery library: its state is read once here, for
# the report, which names the audit and the forge check apart from the four in .githooks/.
GIT_HOOK_LIB="setlist-hook-lib.sh"
GITHOOKS_SRC="$ROOT/templates/git-hooks"
GH_CHANGED=""; GH_NEW=""; TOOL_NOTES=""
setlist_hook_set_state "$ROOT" "$INSTANCE"
for __e in "${SETLIST_STATE[@]}"; do
  __st="${__e%% *}"; __d="${__e#* }"
  case "$__st:$__d" in
    new:.githooks/*) GH_NEW="$GH_NEW ${__d#.githooks/}" ;;
    changed:.githooks/*) GH_CHANGED="$GH_CHANGED ${__d#.githooks/}" ;;
    new:.claude/*) TOOL_NOTES="$TOOL_NOTES  $__d: missing, would be delivered"$'\n' ;;
    changed:.claude/*) TOOL_NOTES="$TOOL_NOTES  $__d: bytes differ, would be REPLACED"$'\n' ;;
  esac
done
# A FOREIGN HOOKS LAYER IS NOT AN UNSET ONE. Where a repository already points
# core.hooksPath at husky, lefthook or pre-commit, setting it to .githooks
# unconditionally would switch that layer off without printing, recording or
# backing up the previous value, and report mode would say "git config still to
# set: core.hooksPath" while it IS set.
#
# What gets displaced is frequently itself a control: gitleaks, detect-secrets
# and commit-msg validation are commonly wired exactly this way, so the failure
# is a project losing its secret scanning to a tool that arrived offering
# guarantees. git supports ONE hooksPath, so merging the layers is not on the
# table; the defect would be a displacement that is invisible, not that it happens.
# THE OWNERSHIP RULE LIVES IN setlist-delivery-lib.sh, NOT HERE.
# stamp.sh needs the same rule, and a second copy drifts, so the definition
# lives in the shared library and both delivery
# scripts source it. The full reasoning travels with the function.
#
# Sourcing FAILS CLOSED: a guard that silently fails to load is a guard that
# silently stops guarding.
# (loaded above the observe arm, so obs_text prints through the slh_bound of the family)
FOREIGN_HOOKSPATH="$(foreign_hookspath "$INSTANCE")"
# core.hooksPath is REPOSITORY TEXT: git stores
# whatever `git config` was given, a newline included, so a message printing it whole
# would let a value put a line of its own choosing on stderr. The value is printed through the
# stamp bound itself (the path set, 80 characters, the edit said), computed once here and used by
# every message; the LOGIC keeps reading FOREIGN_HOOKSPATH. The stamp and the refresh carry the same
# expression, and the suite pins the pair.
FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "$FOREIGN_HOOKSPATH")"
# WHICH OF THE TWO SHAPES THIS IS, decided once and used by the
# report and by the refusal, so both tell the same story.
#
# hooks_layer_is_ours decides by BYTES, deliberately: every text-based reading
# of "is this file ours" breaks in both directions,
# and to a byte test a CUSTOMISED Setlist hook and a foreign file under a
# Setlist name are the same thing. Refusing is right for both. But one REASON
# printed for both would tell an operator who had edited
# .githooks/pre-push that the layer of another tool was about to be switched off
# and to move their gitleaks checks into the directory they were already in.
#
# The shape is named by what is observable: git already runs the Setlist
# directory, and every file the ownership test objects to carries one of the
# three stamped hook names. What cannot be observed is whether a person edited
# them, and the message says so rather than guessing.
FOREIGN_HOOK_NAMES=""
FOREIGN_HOOK_NAMES_SHOWN=""
SD2_OURS_EDITED=0
if [[ -n "$FOREIGN_HOOKSPATH" ]] && git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # The printed form beside it: the names read NUL-delimited, each bounded as a
  # name, so a name carrying a newline prints as one; the decision below keeps reading the list as it was.
  FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$INSTANCE" "$FOREIGN_HOOKSPATH")" 2>/dev/null)" # fail-open-ok: display only, beside the list below
  FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$INSTANCE" "$FOREIGN_HOOKSPATH")" 2>/dev/null | tr '\n' ' ')" # fail-open-ok: an empty list leaves SD2_OURS_EDITED at 0 and the DISPLACEMENT reason, which is the reason this refusal has always given
  if [[ "$FOREIGN_HOOKSPATH" == ".githooks" ]] \
     && slh_git_z "$INSTANCE" config -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == ".githooks" ]] \
     && [[ -n "${FOREIGN_HOOK_NAMES// /}" ]]; then
    SD2_OURS_EDITED=1
    for _fh in $FOREIGN_HOOK_NAMES; do
      case "$_fh" in
        pre-commit|pre-merge-commit|pre-push) ;;
        *) SD2_OURS_EDITED=0 ;;
      esac
    done
  fi
fi
# The boundary-skip decision is computed HERE, before the report, so report
# mode and apply mode describe the same future. Two
# skip states, both loud:
# - below the worktree top
# - a LINKED worktree: core.hooksPath lives in the
#     SHARED config, so arming from here would repoint the MAIN worktree
#     hooks; a guard resolving the value against the linked top would see
#     nothing, and a husky layer in the main worktree would be displaced.
GITHOOKS_SKIP_NOTE=""
LINKED=0
if git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  INSTANCE_TOP="$(git -C "$INSTANCE" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: emptiness lands in the mismatch branch below and skips the arm, never performs it blind
  INSTANCE_REAL="$(cd "$INSTANCE" 2>/dev/null && pwd -P)"
  GIT_DIR_HERE="$(git -C "$INSTANCE" rev-parse --git-dir 2>/dev/null || true)"       # fail-open-ok: both empty compares equal and the linked test stays quiet; the worktree-top test above still governs
  GIT_COMMON_HERE="$(git -C "$INSTANCE" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: same
  # The instance and the top git reports are compared as DIRECTORIES (-ef: the same device and
  # inode), never as strings: pwd -P in bash keeps the typed case of a path and git reports
  # the stored one, so on a filesystem that folds case a correct instance read as
  # sitting below its own top and was never armed.
  if [[ -z "$INSTANCE_TOP" ]] || ! [[ "$INSTANCE_TOP" -ef "$INSTANCE" ]]; then
    GITHOOKS_SKIP_NOTE="this instance ($(setlist_shown path "$INSTANCE_REAL")) sits BELOW the top of its git working tree ($(setlist_shown path "$INSTANCE_TOP")); git resolves core.hooksPath at the top, so the settings set from here would be inert or displace the parent's layer, and they were NOT touched. The hook files arrive as one set and stay inert here. Make the instance its own repository, or run Setlist from the worktree top."
  elif [[ -n "$GIT_DIR_HERE" && -n "$GIT_COMMON_HERE" && "$GIT_DIR_HERE" != "$GIT_COMMON_HERE" ]]; then
    LINKED=1
    GITHOOKS_SKIP_NOTE="this instance is a LINKED worktree; core.hooksPath and merge.ff live in the shared config, so setting them from here would repoint the MAIN worktree's hooks (and the guard cannot see that worktree's layer from here), and they were NOT touched. This worktree's hook files arrive as one set. Arm from the main worktree."
  fi
fi

# THE SET OR NOTHING WHERE THE SETTINGS ARE NOT TOUCHED. A linked worktree and an
# instance below the top receive the six as a main worktree does; only the settings stay the main
# worktree ones. Their own .githooks/ holding a hook under a delivered name that Setlist does not own (a live
# per-worktree layer) gets NONE of the six, named, unless SETLIST_ADOPT_HOOKSPATH=1.
SET_FOREIGN=""
if [[ -n "$GITHOOKS_SKIP_NOTE" && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  SET_FOREIGN="$(hooks_layer_foreign_entries "$INSTANCE/.githooks" 2>/dev/null | grep -xE 'pre-commit|pre-merge-commit|pre-push|\(directory unreadable\)' | tr '\n' ' ')"
fi
SET_NONE_NOTE="NONE of the hook set (the three git hooks, the library, the trunk audit and the forge check) is delivered here: .githooks/ holds ${SET_FOREIGN% } under a delivered hook name, which is not this plugin's (a customised hook, or another tool's); SETLIST_ADOPT_HOOKSPATH=1 delivers them, the previous files kept as .setlist-backup."

# CHAIN RATHER THAN REFUSE, so another hook manager keeps running. A
# foreign layer this run can SEE (a directory that exists and lists) is chained: the
# boundary is armed, the location of the layer is recorded as "hooks_chain" in
# .claude/sdd.json, a fixed pass-through is written under each other hook name it
# carries, and every Setlist git hook runs its hook of the same name after its own
# verdict. What still refuses: the Setlist directory itself with edited files (the
# reason above), and a layer this run cannot see (unresolvable, absent, unlistable),
# because a guard that cannot see a layer cannot promise to run it.
# SETLIST_ADOPT_HOOKSPATH=1 keeps its meaning: displace, nothing chained.
# AND THE ARMING TARGET IS ASKED FIRST: chaining arms .githooks, so a
# foreign hook already vendored there, dormant while the other layer ran, would go
# live with nothing said, where the path without a chain refuses to arm. A .githooks
# holding a file that Setlist does not own is not chained: the refusal below names it,
# as the unchained guard names it.
CHAIN_MODE=0; CHAIN_VALUE=""; CHAIN_DIR=""; CHAIN_NAMES=""
if [[ -n "$FOREIGN_HOOKSPATH" && -z "$GITHOOKS_SKIP_NOTE" && "$SD2_OURS_EDITED" -eq 0 && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  CHAIN_DIR="$(setlist_refusal_dir "$INSTANCE" "$FOREIGN_HOOKSPATH")"
  if [[ -n "$(setlist_arming_target_foreign "$INSTANCE")" ]]; then
    FOREIGN_HOOKSPATH=".githooks"; FOREIGN_HOOKSPATH_SHOWN='".githooks"'
    FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$INSTANCE" .githooks)" 2>/dev/null | tr '\n' ' ')" # fail-open-ok: an empty list prints "unresolvable" in the refusal, which still refuses
    FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$INSTANCE" .githooks)" 2>/dev/null)" # fail-open-ok: display only
  elif setlist_chainable "$INSTANCE" "$CHAIN_DIR"; then
    CHAIN_MODE=1
    CHAIN_VALUE="$(setlist_chain_value "$INSTANCE")"
    CHAIN_NAMES="$(setlist_chain_passthrough_names "$CHAIN_DIR" | tr '\n' ' ')"
  fi
fi
# A RECORDED CHAIN BELONGS TO THE TEAM AND IS KEPT: a
# committed "hooks_chain" that differs from the layer this clone runs is never rewritten, as audit.baseline and the
# gates are not: a clone that runs its own .git/hooks (the post-checkout of a tool) would replace .husky/_ of the team
# with it, and every clone that took the commit would stop running the chained manager. The record is kept and named.
CHAIN_KEPT=""
if [[ "$CHAIN_MODE" -eq 1 ]]; then
  CHAIN_KEPT="$(jq -r 'if (.hooks_chain | type) == "string" then .hooks_chain else empty end' "$SDD" 2>/dev/null || true)" # fail-open-ok: an unreadable record leaves nothing to keep, and the chain is recorded as before
  [[ "$CHAIN_KEPT" != "$CHAIN_VALUE" ]] || CHAIN_KEPT=""
fi

# THE BASELINE OF THE TRUNK AUDIT.
#
# The default baseline of the audit is the commit that introduced .claude/sdd.json,
# which is right for a project born with its hooks and WRONG in the worst
# direction for one that was not: every merge between the stamp and the boundary
# was made when no pre-merge-commit existed to record the completion the audit
# asks for, so the audit refuses every push from then on and says those commits
# were "made after this instance adopted the rules". Measured on a real
# instance: 33 violations at the default, 0 at the commit that delivered
# .githooks/.
#
# This script is the one moment that knows both dates, so this is where the
# baseline is recorded. DECIDED HERE, before the report, so report mode and
# --apply describe the same future, and WRITTEN in the same
# jq write that records the plugin version, so it lands in the migration commit
# /setlist:upgrade makes.
#
# Never over a value that is already there: the key is a declaration in a
# reviewed file, and a declaration belongs to its declarer. A present value that fails
# the tests of the audit itself is REPORTED as a finding with what this refresh would
# have written, because a report is what this script owes and rewriting that
# declaration to fix it is not.
AUDIT_BASELINE_WRITE=""
AUDIT_BASELINE_NOTE=""
# THE BASELINE FRAME is slh_baseline_frame in the hook library, the one reader
# the trunk audit, the probe of this refresh and /setlist:validate step 18 share, so
# no copy is carried byte for byte here to drift. Its caller below reads it in a command
# substitution, so only its one verdict line crosses into this script.
if git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # The tip of the recorded trunk, falling back to HEAD: the value written on a FIRST
  # delivery has to be a commit the migration commit will descend from, and the
  # branch a refresh happens to run on may not be the trunk.
  AUDIT_TRUNK_NAME="$(jq -r '.trunk // "main"' "$SDD" 2>/dev/null || true)" # fail-open-ok: an unreadable trunk name leaves the tip resolution to HEAD below, which writes a commit this history carries either way
  AUDIT_TRUNK_TIP="$(git -C "$INSTANCE" rev-parse --verify --quiet "refs/heads/${AUDIT_TRUNK_NAME}^{commit}" 2>/dev/null || true)" # fail-open-ok: an unresolvable trunk writes NO key, handled below
  # NO HEAD FALLBACK. Falling back to HEAD and calling the result
  # "the tip of this trunk" is wrong: run from a spec
  # branch in a clone whose recorded trunk is not a local branch (a
  # --single-branch clone, a renamed default branch, a typo in the key), it
  # wrote the HEAD of that branch, and every later push from the trunk was refused
  # by name, SLH-BASELINE-NOT-ANCESTOR, or SLH-BASELINE-UNRESOLVED once the
  # branch was gone. A key this instance cannot use is worse than no key.
  AUDIT_TRUNK_TIP_MISSING=""
  # Held as printed: the quoted name kind, set exactly when the raw name was.
  [[ -n "$AUDIT_TRUNK_TIP" || -z "$AUDIT_TRUNK_NAME" ]] || AUDIT_TRUNK_TIP_MISSING="$(setlist_shown quoted "$AUDIT_TRUNK_NAME")"
  # THE ONE READER: the verdict comes from slh_baseline_frame, the
  # function the audit itself runs, against the tip of the recorded trunk. With no
  # trunk tip here there is nothing to measure ancestry against, and a present
  # key is reported as unchecked rather than guessed at.
  # Sourced in the shell of the substitution itself: the library sets the byte
  # locale, GIT_NO_REPLACE_OBJECTS and GIT_GRAFT_FILE for every process that sources it, and all are put back
  # to the values of this script before the frame reads, so the reads of the refresh are the ones it made
  # when it carried the function.
  AUDIT_BASELINE_VERDICT="$(
    _rf_lc_set="${LC_ALL+1}" _rf_lc="${LC_ALL-}" _rf_nr_set="${GIT_NO_REPLACE_OBJECTS+1}" _rf_nr="${GIT_NO_REPLACE_OBJECTS-}" _rf_gf_set="${GIT_GRAFT_FILE+1}" _rf_gf="${GIT_GRAFT_FILE-}"
    # shellcheck source=/dev/null
    . "$GITHOOKS_SRC/$GIT_HOOK_LIB" || exit 1
    if [[ -n "$_rf_lc_set" ]]; then LC_ALL="$_rf_lc"; else unset LC_ALL; fi
    if [[ -n "$_rf_nr_set" ]]; then GIT_NO_REPLACE_OBJECTS="$_rf_nr"; else unset GIT_NO_REPLACE_OBJECTS; fi
    if [[ -n "$_rf_gf_set" ]]; then GIT_GRAFT_FILE="$_rf_gf"; else unset GIT_GRAFT_FILE; fi
    slh_baseline_frame "$INSTANCE" "$SDD" "${AUDIT_TRUNK_TIP:-}")"
  # DISPLAY ONLY: the value as written, quoted back in the note.
  # Bounded as a path where it is built: a commit id is printable ASCII and
  # prints as it stands, so the comparison with the frame below reads as it did; any other value never matched it.
  AUDIT_BASELINE_SHOWN="$(setlist_shown path "$(jq -r '(.audit.baseline? // empty) | tostring' "$SDD" 2>/dev/null || true)")" # fail-open-ok: display only, the verdict above decides
  # The commit that ADDED .githooks/pre-push: the arrival of the push-time audit
  # is the arrival of the boundary, and --root is here for the same reason the
  # audit carries it: without it git renders a ROOT commit as adding
  # nothing.
  # THE pre-push OF SETLIST, NOT THE FIRST ONE: in a project whose own pre-push predates Setlist, taking its root as
  # the baseline would refuse every push on history from before the instance had these hooks. The commit read is the
  # oldest that adds or changes .githooks/pre-push to a file carrying the line every shipped pre-push has carried in
  # its first five ("# Setlist ").
  AUDIT_BASELINE_ADDED=""
  while IFS= read -r -d '' __bc; do
    git -C "$INSTANCE" show "$__bc:.githooks/pre-push" 2>/dev/null | head -n5 | grep -q '^# Setlist ' && AUDIT_BASELINE_ADDED="$__bc"
  done < <(git -C "$INSTANCE" log --no-show-signature --no-color --root --diff-filter=AM --format=%H -z -- .githooks/pre-push 2>/dev/null || true) # fail-open-ok: no adding commit means the boundary is arriving now, handled as a first delivery below
  AUDIT_BASELINE_WOULD="$AUDIT_BASELINE_ADDED"
  [[ -n "$AUDIT_BASELINE_WOULD" ]] || AUDIT_BASELINE_WOULD="$AUDIT_TRUNK_TIP"
  if [[ -n "$SET_FOREIGN" ]]; then
    : # none of the hook set is delivered here (A5), so there is no boundary to record; elsewhere the
      # baseline follows the delivery, a linked worktree and below the top included
  elif [[ "$AUDIT_BASELINE_VERDICT" != "absent" ]]; then
    # PRESENT: reported, never rewritten. A declaration belongs to its declarer.
    case "$AUDIT_BASELINE_VERDICT" in
      "frame "*)
        read -r _ AUDIT_BASELINE_FRAME _ <<< "$AUDIT_BASELINE_VERDICT"
        if [[ "$AUDIT_BASELINE_FRAME" == "$AUDIT_BASELINE_SHOWN" ]]; then
          AUDIT_BASELINE_NOTE="already recorded ($AUDIT_BASELINE_SHOWN), left as declared; the audit walks from $AUDIT_BASELINE_FRAME, the declared commit itself"
        else
          AUDIT_BASELINE_NOTE="already recorded ($AUDIT_BASELINE_SHOWN), left as declared; the audit walks from $AUDIT_BASELINE_FRAME, the first commit on the trunk's own line that contains it"
        fi
        ;;
      "refuse SLH-BASELINE-UNRESOLVED git")
        if [[ -n "$AUDIT_TRUNK_TIP_MISSING" ]]; then
          AUDIT_BASELINE_NOTE="recorded as '$AUDIT_BASELINE_SHOWN' and left as declared, but NOT checked: this instance records its trunk as $AUDIT_TRUNK_TIP_MISSING, which is not a branch in this clone, so there is no history to measure it against here"
        else
          AUDIT_BASELINE_NOTE="recorded as '$AUDIT_BASELINE_SHOWN', which the trunk audit refuses [SLH-BASELINE-UNRESOLVED] (git could not compute its frame here); this refresh would have written $AUDIT_BASELINE_WOULD and leaves your declaration alone"
        fi
        ;;
      "refuse SLH-BASELINE-AT-TIP "*)
        # Information, not a failure: the key is an ancestor of the trunk and
        # reached through the second parent of the tip, which is the merged shape of the upgrade itself. A
        # push walks from where it meets the trunk of the remote; a bare audit refuses until the
        # trunk moves past this merge.
        AUDIT_BASELINE_NOTE="already recorded ($AUDIT_BASELINE_SHOWN), left as declared; the trunk's tip is the merge that brought it in, so a push walks from where the trunk meets the remote's, and a bare audit refuses [SLH-BASELINE-AT-TIP] until the trunk carries a commit after that merge"
        ;;
      "refuse "*)
        read -r _ AUDIT_BASELINE_CODE AUDIT_BASELINE_WHY <<< "$AUDIT_BASELINE_VERDICT"
        case "$AUDIT_BASELINE_WHY" in
          type)     AUDIT_BASELINE_WHY="the \"audit\" value is not an object, or the baseline is not a string" ;;
          shape)    AUDIT_BASELINE_WHY="it is not a full 40-character lowercase commit id" ;;
          commit)   AUDIT_BASELINE_WHY="no such commit in this repository" ;;
          ancestry) AUDIT_BASELINE_WHY="it is not an ancestor of this trunk" ;;
        esac
        AUDIT_BASELINE_NOTE="recorded as '$AUDIT_BASELINE_SHOWN', which the trunk audit refuses [$AUDIT_BASELINE_CODE] ($AUDIT_BASELINE_WHY), so every push is refused until it is corrected; this refresh would have written $AUDIT_BASELINE_WOULD and leaves your declaration alone"
        ;;
    esac
  elif [[ -z "$AUDIT_BASELINE_ADDED" && -n "$AUDIT_TRUNK_TIP_MISSING" ]]; then
    # A first delivery whose trunk ref does not resolve here: nothing is written,
    # and the note names the branch it looked for.
    AUDIT_BASELINE_NOTE="NOT recorded: this instance records its trunk as $AUDIT_TRUNK_TIP_MISSING, which is not a branch in this clone, so the commit the audit should start from cannot be named here and writing the current branch's tip would refuse every later push from the trunk. Run the refresh where that branch exists, or correct the \"trunk\" key first"
  elif [[ -n "$AUDIT_BASELINE_WOULD" ]]; then
    AUDIT_BASELINE_WRITE="$AUDIT_BASELINE_WOULD"
    if [[ -n "$AUDIT_BASELINE_ADDED" ]]; then
      AUDIT_BASELINE_NOTE="would be recorded as $AUDIT_BASELINE_WOULD, the commit that added .githooks/pre-push, so the audit stops judging history from before this instance had any hooks"
    else
      AUDIT_BASELINE_NOTE="would be recorded as $AUDIT_BASELINE_WOULD, this trunk's tip, which the commit delivering the boundary will descend from"
    fi
  fi
fi

GH_CFG_NEEDED=""
if ! { slh_git_z "$INSTANCE" config -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == ".githooks" ]]; }; then  # fail-open-ok: this read DETECTS what needs setting rather than deciding anything; an unreadable config yields the empty string, which does not equal the wanted value, so the setting is reported as needed and then SET below, failing toward doing the work
  GH_CFG_NEEDED="$GH_CFG_NEEDED core.hooksPath"
fi
if ! { slh_git_z "$INSTANCE" config -z --get merge.ff && [[ "${SLH_Z[0]-}" == "false" ]]; }; then  # fail-open-ok: same as above, the read only detects; an unreadable value is not "false" so merge.ff is reported as needed and then written
  GH_CFG_NEEDED="$GH_CFG_NEEDED merge.ff"
fi

# --- the settings wiring -------------------------------------------------------
#
# The hooks are only half the enforcement layer; the other half is how
# .claude/settings.json WIRES them, and that half is not a stamped file this
# script can copy: it carries the permissions of the instance itself, model settings,
# and any hooks the project added for itself. Fixes can live entirely in that
# wiring (a write-tool matcher and per-hook timeouts both do), so a
# refresh that copied hook bytes and reported success would install neither
# while claiming the instance is current.
#
# READ THE STRUCTURE, NEVER THE TEXT. grep cannot see JSON, in two ways:
#   - `grep -c` counts LINES, not occurrences. Against a
#     minified settings.json (Claude Code rewrites this file when a user
#     toggles config) four command entries carrying one timeout read as
#     "1 and 1", the comparison balances, and the refresh would exit 0 over
#     three untimed hooks: a check that cannot evaluate its predicate passing
#     as clean.
#   - Counting EVERY command hook and matching `NotebookEdit` anywhere in the
#     file, a prettier hook of the project itself with no timeout produces a permanent
#     INCOMPLETE that no edit to the Setlist wiring itself could clear, and a
#     foreign hook merely MENTIONING NotebookEdit masks a stale scope matcher.
# jq is guaranteed present here: this script has already refused without it.
# So the checks below address the four entries this plugin owns, identified by
# their command path, and ignore every hook the project added for itself.
SETTINGS="$INSTANCE/.claude/settings.json"
SETTINGS_SHOWN="$(setlist_shown path "$SETTINGS")"
WIRING_GAPS=""
if [[ ! -f "$SETTINGS" ]]; then
  WIRING_GAPS="  .claude/settings.json is missing entirely; the hooks are stamped but nothing runs them."
elif ! jq -e . "$SETTINGS" >/dev/null 2>&1; then
  WIRING_GAPS="  .claude/settings.json does not parse as JSON, so the wiring cannot be
  read at all. Fix the file, then re-run: this check does not guess."
else
  # Our own hook entries are identified BY NAME, not by the command path
  # containing `.claude/hooks/`: that is the directory the instance keeps ALL of
  # its hooks in, the four of Setlist and its own alike. A selector on that path
  # would count a project hook living where it belongs as ours: a prettier hook at
  # .claude/hooks/prettier.sh with no timeout would produce
  #
  #     these Setlist hook entries carry no explicit "timeout": prettier.sh
  #
  # and a permanent exit 3 that no edit to the Setlist wiring could clear, because
  # the Setlist wiring is already correct. "every hook in our directory" is
  # still not "our four".
  #
  # The four names are the ones this script stamps, so the list cannot drift
  # from what is actually installed.
  # `[.]sh`, not `\.sh`. A backslash here has to survive shell interpolation AND
  # arrive as a valid JSON string escape inside the jq program, and `"\."` is not
  # one: jq rejects the whole program, prints it to stderr, and the command
  # substitution below yields the empty string. That reads as "no untimed
  # entries" and the check passes while not running.
  # A character class needs no escape and cannot lose one.
  # WHAT COUNTS AS ONE OF OURS.
  #
  # A test of how the command string of an entry is SPELLED cannot say whether the
  # entry runs the file this script stamps. A substring or anchored-pattern test
  # accepts a FORK (a different file under .claude/hooks/local/), a MENTION (an
  # echo naming the path), a renamed copy (close-gate.sh.disabled, which is how a
  # person turns a gate off), and the same name under any root (a sibling
  # package root, the $HOME root, a vendored one), and each of those would certify the
  # instance clean. An enumerated set of command words misses the reverse: `bash <path>`
  # RUNS the stamped file and reads as not wired, while `<path> >/dev/null` throws
  # its stdout (the JSON decision) away and reads as wired.
  #
  # THE PREDICATE IS IDENTITY, NOT SPELLING.
  # A set of names cannot express "the file I stamped"; the file system can. So an
  # entry counts when the file its command RUNS is, by
  # device and inode (`-ef`), the file this script stamps:
  #
  #   - the command is read by wiring_cmd_file, a restricted word reader: bare, single-quoted and
  #     double-quoted words, and $CLAUDE_PROJECT_DIR or ${CLAUDE_PROJECT_DIR} replaced by this
  #     instance path in absolute form. ANY other shell construct (another `$`, a backtick, a backslash,
  #     `;`, `|`, `&`, a redirect, a subshell, a glob, a comment) makes the entry not ours, because a
  #     reader that guessed at a construct it does not model would be the spelling test again;
  #   - the command is exactly one word naming the file, or `bash` or `sh` then exactly one word;
  #     anything after it (an argument, a redirect) is not the stamped hook speaking for itself;
  #   - the named path is absolute after expansion (the working directory of a hook is that of the session,
  #     not that of the instance, so a relative path does not reliably name the stamped file), and it is
  #     the same file as <instance>/.claude/hooks/<hook>.sh; for a hook this release no longer
  #     stamps, whose file may be gone, the same resolved directory and name.
  #
  # ours_spellings <hook> keeps its name and its contract for every caller below (the wiring loop,
  # the scope matcher reader, the timeouts, the retired entries): a JSON array of the command
  # strings in this settings file that run the file, which OURS_TEST tests by whole-string
  # membership. A settings file jq cannot read yields an empty array, which reads as NOT WIRED:
  # fail closed.
wiring_cmd_file() { # wiring_cmd_file <command> -> the path the command runs; 1 when it is not one plain run of one file
  local c="$1" i=0 n ch q="" w="" inword=0 abs
  local -a words=()
  abs="$(cd "$INSTANCE" 2>/dev/null && pwd)" || abs="$INSTANCE" # fail-open-ok: an unreadable instance falls back to the given path, and the caller has already refused a missing one
  n=${#c}
  while (( i < n )); do
    ch="${c:i:1}"
    if [[ "$q" == "'" ]]; then
      if [[ "$ch" == "'" ]]; then q=""; else w="$w$ch"; fi
      i=$((i + 1)); continue
    fi
    if [[ "$q" == '"' ]]; then
      case "$ch" in
        '"') q=""; i=$((i + 1)); continue ;;
        '`'|'\') return 1 ;;
        '$') ;;
        *) w="$w$ch"; i=$((i + 1)); continue ;;
      esac
    else
      case "$ch" in
        ' '|$'\t')
          if (( inword )); then words+=("$w"); w=""; inword=0; fi
          i=$((i + 1)); continue ;;
        "'"|'"') q="$ch"; inword=1; i=$((i + 1)); continue ;;
        '$') ;;
        [A-Za-z0-9/._+=:@%,-]) w="$w$ch"; inword=1; i=$((i + 1)); continue ;;
        *) return 1 ;;
      esac
    fi
    # A `$`, bare or inside double quotes: only the project variable is modelled.
    if [[ "${c:i:21}" == '${CLAUDE_PROJECT_DIR}' ]]; then
      w="$w$abs"; inword=1; i=$((i + 21)); continue
    fi
    if [[ "${c:i:19}" == '$CLAUDE_PROJECT_DIR' ]] && [[ ! "${c:i+19:1}" =~ [A-Za-z0-9_] ]]; then
      w="$w$abs"; inword=1; i=$((i + 19)); continue
    fi
    return 1
  done
  [[ -z "$q" ]] || return 1
  if (( inword )); then words+=("$w"); fi
  case "${#words[@]}" in
    1) w="${words[0]}" ;;
    2) case "${words[0]}" in bash) w="${words[1]}" ;; sh) w="${words[1]}" ;; *) return 1 ;; esac ;;
    *) return 1 ;;
  esac
  # A drive spelling (C:/...) is absolute too, under MSYS or Cygwin only, where settings.json
  # on Windows spells an absolute hook path that way and -ef compares it as a file;
  # elsewhere C:/x is a relative path, and a relative path is not the stamped file.
  case "$w" in
    /*) printf '%s' "$w" ;;
    [A-Za-z]:/*) case "${OSTYPE:-}" in msys*|cygwin*) printf '%s' "$w" ;; *) return 1 ;; esac ;;
    *) return 1 ;;
  esac
}
wiring_runs_stamped() { # wiring_runs_stamped <command> <hook> -> 0 when the command runs <instance>/.claude/hooks/<hook>.sh
  local f target fd td
  f="$(wiring_cmd_file "$1")" || return 1
  target="$INSTANCE/.claude/hooks/$2.sh"
  if [[ -e "$f" && -e "$target" ]]; then
    [[ "$f" -ef "$target" ]]; return
  fi
  # The file of a retired hook may be gone: the same resolved directory and the same name.
  [[ "${f##*/}" == "$2.sh" ]] || return 1
  fd="$(cd "${f%/*}" 2>/dev/null && pwd -P)" || return 1
  td="$(cd "$INSTANCE/.claude/hooks" 2>/dev/null && pwd -P)" || return 1
  [[ "$fd" == "$td" ]]
}
ours_spellings() { # ours_spellings <hook> -> JSON array of the command strings in $SETTINGS that run the stamped <hook>
  local h="$1" j c
  local -a hit=()
  while IFS= read -r j; do
    [[ -n "$j" ]] || continue
    c="$(printf '%s' "$j" | jq -r . 2>/dev/null)" || continue
    wiring_runs_stamped "$c" "$h" && hit+=("$j")
  done <<< "$(jq -c '[.hooks // {} | .. | objects | select(has("command")) | .command | strings] | unique | .[]' "$SETTINGS" 2>/dev/null)"
  # The certified strings go back to jq as the JSON strings they already are, on stdin, never
  # as --args: MSYS rewrites a path-shaped argument it hands a native program, and
  # "$CLAUDE_PROJECT_DIR"/.claude/hooks/x.sh reached a Windows jq as "$CLAUDE_PROJECT_DIR"C:/Program
  # Files/Git/.claude/hooks/x.sh, so the wiring check certified nothing there.
  printf '%s\n' ${hit[@]+"${hit[@]}"} | jq -cs .
}

# MATCHER_DEF -> a jq function, covers($t), over one matcher string, read the way Claude Code reads it:
# empty or "*" covers every tool; a matcher of only letters, digits, _, -, spaces, commas and bars is a
# list of exact names split on , and | with the spaces around each name trimmed; any other matcher is a
# regex, anchored, its commas read as bars.
MATCHER_DEF='def covers($t): if (. == "" or . == "*") then true
  elif test("^[A-Za-z0-9_ ,|-]+$") then ([splits("[,|]")] | map(gsub("^ +| +$"; "")) | any(. == $t))
  else (. as $m | $t | test("^(" + ($m | gsub(","; "|")) + ")$")) end;'

# ours_test <hook> -> a jq boolean expression over one hook entry: a command hook whose command
# is one of the strings ours_spellings certified. Whole-string membership only, with no
# first-word clause, because a first word alone would certify `X >/dev/null`.
OURS_TEST='
  (.type // "command") == "command"
  and ((.command // "") as $c | ($allowed | index($c)) != null)
'
  OURS_ALL="$(for h in $STAMPED_HOOKS; do ours_spellings "$h"; done | jq -s 'add')"
  OURS="[.hooks | to_entries[] | .value[]? | .hooks[]? | select($OURS_TEST)]"

  # THE GATES MUST BE WIRED AT ALL.
  # The block below verifies the matcher of the scope hook and the timeout of every entry,
  # so it can only ever find fault with an entry that is PRESENT. With the
  # commit gate and close gate entries deleted outright there would be nothing left to
  # object to: the refresh would report a complete apply, exit 0, and say the
  # refreshed gates bind from the next session, of a pair of gates that
  # would never bind again.
  #
  # An upgrade path that certifies a disarmed instance is worse than no check:
  # it converts "you must verify this yourself" into "this was verified".
  # WIRED MEANS WIRED IN THE RIGHT EVENT, WITH A MATCHER THAT REACHES THE TOOL.
  # A test of whether the hook FILENAME appears as a substring of any command,
  # in any hook event, with no matcher constraint, is satisfied by three things
  # that must not satisfy it:
  #
  #   - both gates moved from PreToolUse to a Stop hook, where a PreToolUse deny
  #     does nothing at all
  #   - `echo not-really/commit-gate.sh /close-gate.sh` in an unrelated entry
  #   - a gate wired on a matcher that never names Bash
  #
  # Each stamped hook declares the EVENT it must live in and the TOOL its matcher
  # must reach. A matcher is a regex, so coverage is tested by matching the tool
  # name against it rather than by comparing strings.
  UNWIRED=""
  SCOPE_WANTS="$(setlist_settings_wants "$ROOT" scope-hook)"; BD_WANTS="$(setlist_settings_wants "$ROOT" bypass-deny)"
  # A FILE THAT TURNS EVERY HOOK OFF: with
  # "disableAllHooks": true Claude Code runs none of the hooks in this file, so no entry in it is wired in
  # a way that runs it, however it is spelled. Every stamped hook is named, and the key is.
  DISABLE_ALL=0
  if jq -e '.disableAllHooks == true' "$SETTINGS" >/dev/null 2>&1; then DISABLE_ALL=1; fi
  # THE SETTINGS FILE OF THE CLONE TURNS THEM OFF TOO: Claude Code reads .claude/settings.local.json above
  # .claude/settings.json, so "disableAllHooks": true there runs none of the hooks of this project in this
  # clone. A local file that is not JSON is skipped by Claude Code, which says so at start, so it is
  # named here and read as setting nothing.
  SETTINGS_LOCAL="$INSTANCE/.claude/settings.local.json"; DISABLE_LOCAL=0
  if [[ -f "$SETTINGS_LOCAL" && -n "$(tr -d ' \t\r\n' < "$SETTINGS_LOCAL" 2>/dev/null)" ]]; then
    if ! jq -e . "$SETTINGS_LOCAL" >/dev/null 2>&1; then
      printf '.claude/settings.local.json is not JSON, so Claude Code skips it (and says so when a session starts): nothing in it is in force in this clone, and it was not read for "disableAllHooks".\n'
    elif jq -e '.disableAllHooks == true' "$SETTINGS_LOCAL" >/dev/null 2>&1; then
      DISABLE_ALL=1; DISABLE_LOCAL=1
    fi
  fi
  for h in $STAMPED_HOOKS; do
    if [[ "$DISABLE_ALL" -eq 1 ]]; then UNWIRED="$UNWIRED $h.sh"; continue; fi
    # THE EVENT AND THE TOOLS COME FROM THE TEMPLATE, read through the settings row of the set:
    # each tool its matcher names is asked on its own, so an entry naming them in another order or
    # beside others is wired. The scope hook asks its first here; the coverage check below asks all.
    __w="$(setlist_settings_wants "$ROOT" "$h")"; ev="${__w%%|*}"; __rest="${__w#*|}|"
    [[ "$h" != scope-hook ]] || __rest="${__rest%%|*}|"
    while :; do
    tool="${__rest%%|*}"; __rest="${__rest#*|}"
    # A MATCH-ALL MATCHER IS COVERAGE, NOT A GAP.
    #
    # A regex built by interpolation, `test("^(" + ($m // "") + ")$")`, breaks
    # on two ordinary spellings, both in the direction that reports a
    # WORKING instance as broken. `"*"` makes `^(*)$`, which is not a valid
    # regex at all, so jq ERRORS and `jq -e` fails, which this reads as
    # unwired. An ABSENT matcher makes `^()$`, which matches only the empty
    # string, so no tool name matches and it also reads as unwired.
    #
    # The consequence is not cosmetic: --apply would exit 3 INCOMPLETE every
    # time, so an instance whose protection is live could never certify.
    # Claude Code treats an absent matcher and `*` as "every tool", so both are
    # FULL coverage and the check says so before it builds any regex.
    #
    # The empty-$tool case (a hook with no tool to reach, like SessionStart)
    # keeps its own arm above; this one is about a tool that IS named and a
    # matcher that covers everything.
    if ! jq -e --arg ev "$ev" --arg tool "$tool" --argjson allowed "$(ours_spellings "$h")" "$MATCHER_DEF
          [ (.hooks[\$ev] // [])[]
            | select(any(.hooks[]?; $OURS_TEST))
            | select((\$tool == \"\") or ((.matcher // \"\") | covers(\$tool)))
          ] | length > 0" "$SETTINGS" >/dev/null 2>&1; then
      UNWIRED="$UNWIRED $h.sh"; break
    fi
    [[ -n "$__rest" ]] || break
    done
  done
  # AN ENTRY THE HOST BACKGROUNDS OR CONDITIONS IS NOT WIRED: with "async": true Claude Code runs the hook
  # in the background, where it cannot block or deny, and with an "if" rule it runs the hook only on the
  # tool calls that rule matches. Each such entry of a stamped hook is named with the field and the edit.
  WIRING_FLAGGED=""
  if [[ "$DISABLE_ALL" -eq 0 ]]; then
    for h in $STAMPED_HOOKS; do
      while IFS=$'\t' read -r __kevent __kname __kvalue; do
        [[ -n "$__kevent" ]] || continue
        case " $UNWIRED " in *" $h.sh "*) ;; *) UNWIRED="$UNWIRED $h.sh" ;; esac
        if [[ "$__kname" == async ]]; then
          WIRING_FLAGGED="$WIRING_FLAGGED
  The $h.sh entry in $__kevent carries \"async\": true, so Claude Code runs it in the
  background, where it cannot block or deny; remove \"async\" from that entry."
        else
          WIRING_FLAGGED="$WIRING_FLAGGED
  The $h.sh entry in $__kevent carries \"if\": $(setlist_shown text "$__kvalue"), so Claude Code runs it
  only on the tool calls that rule matches; remove \"if\" from that entry."
        fi
      done < <(jq -r --argjson allowed "$(ours_spellings "$h")" '
          .hooks // {} | to_entries[] | .key as $ev | .value[]? | .hooks[]?
          | select((.type // "command") == "command" and ((.command // "") as $c | ($allowed | index($c)) != null))
          | (if .async == true then [$ev, "async", ""] else empty end), (if has("if") then [$ev, "if", (.if | tostring)] else empty end)
          | @tsv' "$SETTINGS" 2>/dev/null)
    done
  fi
  if [[ -n "$UNWIRED" ]]; then
    WIRING_GAPS="$WIRING_GAPS
  these Setlist hooks are stamped into .claude/hooks/ but are NOT WIRED IN A WAY
  THAT RUNS THEM:$UNWIRED
  Being present in the file is not the same as being in force: an entry in the
  wrong hook event, or on a matcher that never names the tool it governs, never
  fires. Restore each entry from the plugin's templates/claude/settings.json.tmpl
  (the scope hook on ${SCOPE_WANTS%%|*} matching ${SCOPE_WANTS#*|}, the
  bypass deny on ${BD_WANTS%%|*} matching ${BD_WANTS#*|}, the
  re-grounding hook on SessionStart, the stop hook on Stop), keeping this file's
  own permissions and model settings."
    if [[ "$DISABLE_ALL" -eq 1 && "$DISABLE_LOCAL" -eq 0 ]]; then
      WIRING_GAPS="$WIRING_GAPS
  This settings file sets \"disableAllHooks\": true, so Claude Code runs none of
  its hooks and every entry above is off; remove the key, or set it to false,
  to put them back in force."
    fi
    if [[ "$DISABLE_LOCAL" -eq 1 ]]; then
      WIRING_GAPS="$WIRING_GAPS
  .claude/settings.local.json sets \"disableAllHooks\": true, so Claude Code runs
  none of this project's hooks in this clone; remove the key, or set it to false."
    fi
    WIRING_GAPS="$WIRING_GAPS$WIRING_FLAGGED"
  fi

  # The scope hook is identified by what its entry EXECUTES, and only ITS
  # matcher is read.
  #
  # An unanchored substring here would let a fork at .claude/hooks/local/ or a
  # bare MENTION of the filename satisfy it, and the matcher of a hook that
  # never runs would be read as the one for the scope hook.
  # COVERAGE OVER THE FULL TOOL SET, EVERY ENTRY, ONE FIX. Three ways one
  # predicate fails, handled together in one function:
  #
  #   - a bash SUBSTRING search such as `[[ "$SCOPE_MATCHER" != *NotebookEdit* ]]`:
  #     `Write|Edit|MultiEdit|NotebookEditor` contains the token and covers
  #     nothing, so it would certify CLEAN; and `Write|NotebookEdit` would
  #     certify CLEAN while Edit and MultiEdit were checked by nothing at all:
  #     an UNDER-protected instance told it is wired.
  #   - reading only the FIRST entry running the scope hook (`| first`): a
  #     correctly protected instance carrying two registrations would be told
  #     notebook writes reach the trunk, which sends an operator to repair a
  #     boundary that is already in force.
  #   - a catch-all matcher (`*`, `.*`, empty, absent) is MATCH-ALL and must
  #     not read as covering nothing; the `Write,Edit` comma spelling the
  #     harness also accepts must not become one impossible alternative; and a
  #     jq that ERRORS must read as "could not be checked", not as "does not
  #     count".
  #
  # So: the matcher of every entry, the UNION of what they cover, tested per tool as
  # an ANCHORED alternation, with match-all and the comma spelling handled
  # before the regex is built and a jq failure reported as a gap rather than
  # swallowed.
  SCOPE_MATCHERS="$(jq -c --argjson allowed "$(ours_spellings scope-hook)" "[.hooks.PreToolUse[]?
      | select(any(.hooks[]?; $OURS_TEST))
      | .matcher // \"\"]" "$SETTINGS" 2>/dev/null)" || SCOPE_MATCHERS=""
  if [[ -z "$SCOPE_MATCHERS" ]]; then
    WIRING_GAPS="$WIRING_GAPS
  the scope hook's wiring could not be READ from $SETTINGS_SHOWN, so whether the trunk
  rule runs is unknown. That is reported as a gap rather than as a pass: a check
  that could not run has not passed."
  elif [[ "$SCOPE_MATCHERS" == "[]" ]]; then
    WIRING_GAPS="$WIRING_GAPS
  the scope hook is not wired in PreToolUse at all, so the trunk rule never runs."
  else
    # An invalid regex in a matcher makes test() in jq throw. The status is
    # CARRIED so that failure becomes "could not be checked" below, never an
    # empty uncovered-list that reads as full coverage.
    # The matchers as printed: jq -c escapes C0 but passes C1 and the
    # direction controls, so the list is bounded as text; the evaluation below reads the list as it is.
    SCOPE_MATCHERS_SHOWN="$(setlist_shown text "$SCOPE_MATCHERS")"
    SCOPE_UNCOVERED="$(printf '%s' "$SCOPE_MATCHERS" | jq -r --arg want "${SCOPE_WANTS#*|}" "$MATCHER_DEF"'
      def matchall: (. == "" or . == "*" or . == ".*");
      . as $ms
      | ($want | split("|"))
      | map(. as $t
            | select(($ms | any(matchall)) | not)
            | select(($ms | any(covers($t))) | not))
      | join(", ")' 2>/dev/null)" || SCOPE_UNCOVERED="<unreadable>"
    if [[ "$SCOPE_UNCOVERED" == "<unreadable>" ]]; then
      WIRING_GAPS="$WIRING_GAPS
  the scope hook's matcher(s) $SCOPE_MATCHERS_SHOWN could not be evaluated as a
  pattern, so which tools they cover is unknown. Reported as a gap rather than
  a pass. Set the matcher to \"${SCOPE_WANTS#*|}\"."
    elif [[ -n "$SCOPE_UNCOVERED" ]]; then
      WIRING_GAPS="$WIRING_GAPS
  the scope hook's matcher(s) $SCOPE_MATCHERS_SHOWN do not cover: $SCOPE_UNCOVERED.
  Set that entry's matcher to
    \"${SCOPE_WANTS#*|}\"
  or a write through an uncovered tool reaches the trunk without tripping the
  scope rule."
    fi
  fi

  # Timeouts, on OUR entries only, and the message names each offender.
  UNTIMED="$(jq -r --argjson allowed "$OURS_ALL" "$OURS"' | map(select(.timeout == null))
      | map((.command // "") | split("/") | last | sub("\"$"; ""))
      | join(", ")' "$SETTINGS")"
  if [[ -n "$UNTIMED" ]]; then
    WIRING_GAPS="$WIRING_GAPS
  these Setlist hook entries carry no explicit \"timeout\": $(setlist_shown text "$UNTIMED")
  A hook the harness cancels is a gate that did not run, verified live on
  Claude Code 2.1.x: a hook exceeding its timeout is dropped and the tool call
  PROCEEDS. The value is in SECONDS. The template ships 120 for the scope
  hook, 300 for the bypass deny, 60 for the
  re-grounding hook and 60 for the Stop hook."
  fi

  # RETIRED ENTRIES. The wiring check above asks whether a STAMPED hook
  # is wired, so an entry that runs a hook this release no longer stamps is never
  # a gap to it and would go unseen. It is read here with the same predicate, so a
  # retired entry means exactly what a wired one means one check up; a command
  # word naming a retired hook at any OTHER path is a FORK, named and never edited.
  RETIRED_SPELLINGS="$(for h in $RETIRED_HOOKS; do ours_spellings "$h"; done | jq -s -c 'add')"
  RETIRED_ENTRIES="$(jq -r --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select('"$OURS_TEST"') | "\($ev): \(.command)"] | unique | .[]' "$SETTINGS" 2>/dev/null)" \
    || RETIRED_ENTRIES="<unreadable>"
  # The printed form of each list: the same selection as a JSON array, read
  # by index, so a newline inside an event name or a command never splits one entry into two lines.
  RETIRED_ENTRIES_J="$(jq -c --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select('"$OURS_TEST"') | "\($ev): \(.command)"] | unique' "$SETTINGS" 2>/dev/null)" || RETIRED_ENTRIES_J='[]'
  RETIRED_FORKS_J="$(jq -c --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select(('"$OURS_TEST"') | not) | select((.command // "") | split(" ")[0] | test("(^|/)(commit|close)-gate[.]sh\"?$")) | "\($ev): \(.command)"] | unique' "$SETTINGS" 2>/dev/null)" || RETIRED_FORKS_J='[]'
  RETIRED_FORKS="$(jq -r --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select(('"$OURS_TEST"') | not) | select((.command // "") | split(" ")[0] | test("(^|/)(commit|close)-gate[.]sh\"?$")) | "\($ev): \(.command)"] | unique | .[]' "$SETTINGS" 2>/dev/null)" \
    || RETIRED_FORKS="<unreadable>"
fi

# THE VERDICT DELTA. Computed here because everything the next
# push will be judged under is known now and nothing has been printed or written:
# the OLD side is the stamped audit of the instance under its current configuration,
# the NEW side is the audit of this plugin under the configuration --apply would
# write (the audit.baseline computed above, the version of this plugin). Each walks
# from its OWN frame, because an explicit --since switches the frame off and the
# frame is exactly what an upgrade can move; the range of the last N merges
# bounds which refusals are printed. Two lists, both ways, and it writes nothing.
verdict_delta() { # verdict_delta -> prints the delta; exit status 0 when both sides were read
  local trunk tip c old new since nm nc inrange ol nl oldl newl only_new only_old l
  trunk="$(jq -r '.trunk // "main"' "$SDD" 2>/dev/null || printf 'main')" # fail-open-ok: an unreadable name falls back to main, and a trunk that is no branch refuses below
  tip="$(git -C "$INSTANCE" rev-parse --verify --quiet "refs/heads/${trunk}^{commit}" 2>/dev/null)" \
    || die "--delta: the recorded trunk $(obs_text "$trunk") is not a local branch here, so there is no history to compare. Nothing was written."
  # The shallow question read for its status, so a killed call never
  # reads as "not shallow".
  DELTA_SHALLOW="$(git -C "$INSTANCE" rev-parse --is-shallow-repository 2>/dev/null)" \
    || die "[SLH-AUDIT-GIT-FAILED] --delta: git could not answer whether this clone is shallow, so the range cannot be trusted to be here: an answer git could not produce is not an empty answer. Nothing was written." "run git rev-parse --is-shallow-repository here to see the failure."
  [[ "$DELTA_SHALLOW" != "true" ]] \
    || die "--delta: this is a shallow clone, so the merges in the range may not be here to read. Nothing was written."
  obs_clone "$INSTANCE" "$trunk"; c="$OBS_CLONE"
  mkdir -p "$c/.claude" && cp "$SDD" "$c/.claude/sdd.json"
  since="$(obs_range "$c" "$trunk")" \
    || die "[SLH-AUDIT-GIT-FAILED] --delta: git could not read the history of $(obs_text "$trunk") (a missing or corrupt object, an object file git cannot read, or a git process killed mid-read), so the delta read nothing: an answer git could not produce is not an empty answer. Nothing was written." "run git fsck in the repository to name the damaged object."
  read -r since nm nc <<< "$since"
  printf 'verdict delta (plugin %s against the audit this instance has stamped), read in a private clone; nothing was written.\n' "$PLUGIN_VERSION"
  obs_range_line "$c" "$trunk" "$since" "$nm" "$nc"
  inrange="$(git -C "$c" log --no-show-signature --no-color --first-parent --format=%h "$since..$trunk")"
  oldl=""
  if [[ -f "$INSTANCE/.claude/hooks/trunk-audit.sh" ]]; then
    obs_audit "$INSTANCE/.claude/hooks/trunk-audit.sh" "$c"; old="$OBS_AUDIT_OUT"
    printf 'the stamped audit:  %s\n' "$(obs_text "$(printf '%s\n' "$old" | grep -m1 -E '^  since: ' | sed 's/^  //')")"
    # A DELTA NEEDS BOTH SIDES. With the stamped side
    # unread, every refusal of the new side was listed as "the new edition would refuse, the old
    # allowed" at exit 0. One line now, the first line of the stamped audit whole (control bytes taken
    # out, never cut), neither list, and exit 1, as the failure of the new side below. A frame at the tip
    # (SLH-BASELINE-AT-TIP at exit 2) is not that: the stamped audit walks nothing there and lists no
    # refusal, read as information, as the new side reads the same code below.
    if [[ "$OBS_AUDIT_RC" -eq 2 ]] && grep -qF '[SLH-BASELINE-AT-TIP]' <<< "$old"; then
      printf '  a frame at the tip of the trunk (SLH-BASELINE-AT-TIP), read as information: the stamped audit walks nothing here, so it lists no refusal\n'
    elif [[ "$OBS_AUDIT_RC" -ge 2 ]]; then
      printf 'delta not computable: the stamped audit could not read this history (exit %s): %s\n' "$OBS_AUDIT_RC" \
        "$(setlist_shown text "$(printf '%s\n' "$old" | head -n 1)")"
      return 1
    else
      oldl="$(obs_refusals "$old" "$inrange" | sort -u)"
    fi
  else
    printf 'the stamped audit:  none (.claude/hooks/trunk-audit.sh is not in this instance), so only the new side is printed.\n'
  fi
  jq --arg v "$PLUGIN_VERSION" --arg b "${AUDIT_BASELINE_WRITE:-}" \
    '.plugin = ((.plugin // {}) + {version: $v}) | if $b != "" then .audit = ((.audit // {}) + {baseline: $b}) else . end' \
    "$SDD" > "$c/.claude/sdd.json" 2>/dev/null \
    || die "--delta: could not write the upgraded configuration into the private clone. Nothing was written in the instance."
  obs_audit "$SCRIPT_DIR/trunk-audit.sh" "$c"; new="$OBS_AUDIT_OUT"
  # A FRAME AT THE TIP IS INFORMATION HERE (as the report of the refresh reads it):
  # the merge that brought the declared commit in is the tip of the trunk, so a run with no remote tip
  # refuses SLH-BASELINE-AT-TIP, while the commit --apply makes lands on top of that merge and the
  # next push walks from it. The new side walks nothing before --apply, so it lists no refusal.
  if [[ "$OBS_AUDIT_RC" -eq 2 ]] && grep -qF '[SLH-BASELINE-AT-TIP]' <<< "$new"; then
    printf 'this plugin\047s audit: since: %s (the trunk\047s tip, the merge that brought the declared commit in: SLH-BASELINE-AT-TIP, read as information; the push after --apply walks from that merge)%s\n' \
      "$(git -C "$c" rev-parse --short "$tip" 2>/dev/null)" \
      "$([[ -n "${AUDIT_BASELINE_WRITE:-}" ]] && printf ' (under the audit.baseline --apply would record, %s)' "$(git -C "$c" rev-parse --short "$AUDIT_BASELINE_WRITE" 2>/dev/null)")"
    new=""; OBS_AUDIT_RC=0
  else
    printf 'this plugin\047s audit: %s%s\n' "$(obs_text "$(printf '%s\n' "$new" | grep -m1 -E '^  since: ' | sed 's/^  //')")" \
      "$([[ -n "${AUDIT_BASELINE_WRITE:-}" ]] && printf ' (under the audit.baseline --apply would record, %s)' "$(git -C "$c" rev-parse --short "$AUDIT_BASELINE_WRITE" 2>/dev/null)")"
  fi
  if [[ "$OBS_AUDIT_RC" -ge 2 ]]; then
    printf '  it could not read this history (exit %s): %s\n' "$OBS_AUDIT_RC" "$(obs_text "$(printf '%s\n' "$new" | grep -v '^Next:' | tail -n1)")"
    return 1
  fi
  newl="$(obs_refusals "$new" "$inrange" | sort -u)"
  ol="$(cut -f1,2 <<< "$oldl" | sort -u)"; nl="$(cut -f1,2 <<< "$newl" | sort -u)"
  only_new="$(comm -13 <(printf '%s\n' "$ol") <(printf '%s\n' "$nl") | grep -v '^$' || true)" # fail-open-ok: an empty difference is the answer "none", printed below
  only_old="$(comm -23 <(printf '%s\n' "$ol") <(printf '%s\n' "$nl") | grep -v '^$' || true)" # fail-open-ok: as above
  printf 'the new edition would refuse, the old allowed:\n'
  if [[ -z "$only_new" ]]; then printf '  none\n'; else
    while IFS= read -r l; do
      printf '  %s %s  %s\n' "${l%%	*}" "$(grep -F -m1 "$l	" <<< "$newl" | cut -f3)" "$(obs_text "$(git -C "$c" log --no-show-signature --no-color -1 --format=%s "${l%%	*}")")"
    done <<< "$only_new"
  fi
  printf 'the old refused, the new allows:\n'
  if [[ -z "$only_old" ]]; then printf '  none\n'; else
    while IFS= read -r l; do
      printf '  %s %s  %s\n' "${l%%	*}" "$(grep -F -m1 "$l	" <<< "$oldl" | cut -f3)" "$(obs_text "$(git -C "$c" log --no-show-signature --no-color -1 --format=%s "${l%%	*}")")"
    done <<< "$only_old"
  fi
  printf 'A report: it refuses nothing. Read it before --apply, so the next push meets no surprise.\n'
  return 0
}
if [[ "$REPORT_MODE" == "delta" ]]; then
  verdict_delta || exit 1
  exit 0
fi

printf 'refresh-instance.sh: plugin %s -> instance recorded %s (%s)\n' "$PLUGIN_VERSION" "$(setlist_shown text "$FROM")" "$DIRECTION"
printf '%s\n' "$SKEW_OUT"
[[ -n "$NEW" ]]     && printf '  missing, would be stamped:%s\n' "$NEW"
[[ -n "$CHANGED" ]] && printf '  bytes differ, would be replaced:%s\n' "$CHANGED"
[[ -n "$SAME" ]]    && printf '  already byte-identical:%s\n' "$SAME"
[[ -n "$SF_NEW" ]]     && printf '  missing, would be stamped:%s\n' "$SF_NEW"
[[ -n "$SF_CHANGED" ]] && printf '  bytes differ, would be replaced (the previous file is kept as .setlist-backup):%s\n' "$SF_CHANGED"
SF_KEPT=""; for f in $SF_CHANGED; do [[ -f "$INSTANCE/$f.setlist-backup" ]] && SF_KEPT="$SF_KEPT $f"; done
[[ -n "$SF_KEPT" ]] && printf '  a .setlist-backup from an earlier refresh is already there and is kept, so the file now in place is not:%s\n' "$SF_KEPT"
[[ -n "$SF_SAME" ]]    && printf '  already byte-identical:%s\n' "$SF_SAME"
# THE BYPASS DENY BLOCKS ON FAILURE. The stamped entry
# carries "onFailure": "block", so from the build in row H17 of the edition
# compatibility table (Part 2) a bypass deny that
# times out or cannot start blocks the command. This script never edits
# .claude/settings.json (the wiring block above says why), so an instance whose
# entry lacks the key is told the one edit. It is a report and never a wiring
# gap: the hook runs either way, and only what a failed run does moves.
# The stamped entry is the one the wiring check
# certifies (ours_spellings), never any command containing the name, so a project hook
# of that name is neither edited nor allowed to silence the report; the report fires when ANY
# stamped entry lacks the key; the edit addresses each such entry by its position, so the
# printed program carries no path a Windows shell could rewrite; and a PreToolUse that cannot
# be read is named rather than passed over.
BD_OURS="$(ours_spellings bypass-deny 2>/dev/null)"; [[ -n "$BD_OURS" ]] || BD_OURS='[]'
BD_RC=0
BD_AT="$( { printf '%s\n' "$BD_OURS"; cat "$INSTANCE/.claude/settings.json" 2>/dev/null; } | jq -s -c '
  .[0] as $ours | .[1]
  | [ (.hooks.PreToolUse // []) as $p | ($p | if type == "array" then . else error("PreToolUse is not a list") end)
      | to_entries[] | .key as $i | (.value.hooks // []) | to_entries[]
      | select((.value.command // "") as $c | ($ours | index($c)) != null)
      | select(.value.onFailure != "block") | [$i, .key] ]' 2>/dev/null)" || BD_RC=$?
if [[ "$BD_RC" -ne 0 ]]; then
  printf '.claude/settings.json could not be read for the bypass deny\047s "onFailure" key (its hooks.PreToolUse is not a list jq can read), so whether a bypass deny that times out or cannot start blocks the command is unknown. Fix the file\047s shape, then refresh again.\n'
elif [[ "$BD_AT" != "[]" && -n "$BD_AT" ]]; then
  BD_ONFAIL_PROG="$(printf '%s' "$BD_AT" | jq -r 'map(".hooks.PreToolUse[\(.[0])].hooks[\(.[1])] += {\"onFailure\": \"block\"}") | join(" | ")')"
  printf '.claude/settings.json: the bypass deny\047s entry carries no "onFailure": "block", so a bypass deny that times out or cannot start still lets the command through. The one edit, which keeps everything else in the file (the key needs the Claude Code build in row H17 of the compatibility table, Part 2 of setlist.md; an older one ignores it and runs the hook as before):\n'
  printf "    jq '%s' .claude/settings.json > .claude/settings.json.new && mv .claude/settings.json.new .claude/settings.json\n" "$BD_ONFAIL_PROG"
fi
# THE SERVED MODEL IS NOT MIGRATED, IT IS REPORTED. Since 2.12.0 the stamp records "models" (the id each phase of the
# planning binding served at the bootstrap probe). An instance stamped earlier
# recorded a yes or a no in an answers file that is not kept, and a yes names no
# model, so there is nothing to translate; the refresh spends no quota to measure
# one. It says so where settings.json binds a model (the stamp writes that line
# only when the probe passed), and the re-probe by validate names the live ids. No
# alias is named here: this file holds none of its own.
if [[ -n "$(jq -r '.model // empty' "$INSTANCE/.claude/settings.json" 2>/dev/null)" ]] \
   && ! jq -e '.models | type == "object"' "$SDD" >/dev/null 2>&1; then
  printf '.claude/sdd.json records no served model ("models"), so /setlist:validate has no stamp-time model to compare a phase with; its re-probe reads the live ids and names them. The refresh records none it did not measure.\n'
  LEGACY_OP="$(sed -n 's/^opusplan_verified=//p' "$INSTANCE/.claude/stamp-answers.txt" 2>/dev/null | tail -n1)"
  [[ -z "$LEGACY_OP" ]] || printf '  .claude/stamp-answers.txt carries opusplan_verified=%s, the legacy yes or no: it names no model and is not migrated.\n' "$(obs_text "$LEGACY_OP")"
fi
# THE SYSTEM SPEC: reported, never judged. The one write
# below merges into this file, so a recorded system_spec is kept as it is;
# /setlist:validate reports whether it resolves. Absent, nothing is printed.
SYSTEM_SPEC_SHOWN="$(jq -r 'if (.system_spec | type) == "string" then .system_spec else empty end' "$SDD" 2>/dev/null || true)" # fail-open-ok: a report line only; an unreadable value prints nothing and decides nothing
[[ -z "$SYSTEM_SPEC_SHOWN" ]] || printf '.claude/sdd.json records the system spec: system_spec=%s (kept as it is; /setlist:validate reports whether it resolves).\n' "$(obs_text "$SYSTEM_SPEC_SHOWN")"
# THE GIT-HOOK BOUNDARY IS REPORTED TOO.
#
# GH_NEW, GH_CHANGED and GH_CFG_NEEDED are computed a hundred lines above; left
# unprinted, report mode would say nothing about the guarantee layer, and an
# instance with NO boundary at all would read "already
# byte-identical: <the four advisory hooks>" and "Re-run with --apply", which is
# a true sentence about the wrong layer and reads as an all-clear. The operator
# deciding whether to apply would not see that the thing they are deciding about
# is missing entirely.
# The audit and the forge check ARE DELIVERED FILES, reported by name
# rather than delivered in silence. The workflow of the forge check is WIRING, delivered only when absent,
# because an instance that edited it (a runner label, a matrix) keeps its edit; a workflow
# without the step that writes the answers of the forge for --protection-file is
# reported STALE with the one edit, below.
[[ -z "$TOOL_NOTES" || -n "$SET_FOREIGN" ]] || printf '%s' "$TOOL_NOTES"
FCW_SRC="$ROOT/templates/root/.github/workflows/setlist-forge-check.yml"
FCW_DEST="$INSTANCE/.github/workflows/setlist-forge-check.yml"
FCW_NOTE=""; FCW_EDIT=""
if [[ -f "$FCW_SRC" ]]; then
  if [[ ! -f "$FCW_DEST" ]]; then FCW_NOTE="missing, would be delivered (wiring: the required check's workflow)"
  elif ! grep -qF -- '--protection-file' "$FCW_DEST"; then
    # The check reads the forge
    # answers only from --protection-file, which the workflow of the template writes. A workflow from
    # before 2.13.0 hands the refreshed check no file, so it asks the forge nothing and every forge
    # question reads as unanswered. That workflow is not wiring alone: it is reported STALE
    # with the one edit, and never edited here (the exit is unchanged).
    FCW_NOTE="is STALE: it hands the refreshed check no --protection-file (it predates 2.13.0), so the check asks the forge nothing and every forge question reads as unanswered; under forge custody every pull request refuses. Replace it with the template's, then re-apply any edit of your own (a runner label, a matrix):"
    FCW_EDIT="    cp \"$FCW_SRC\" .github/workflows/setlist-forge-check.yml"
  elif ! cmp -s "$FCW_SRC" "$FCW_DEST"; then FCW_NOTE="differs from the template and is LEFT AS IS (wiring, not mechanism; the check it runs is refreshed above)"
  fi
fi
[[ -n "$FCW_NOTE" ]] && printf '  .github/workflows/setlist-forge-check.yml: %s\n' "$FCW_NOTE"
[[ -n "${FCW_EDIT:-}" ]] && printf '%s\n' "$FCW_EDIT"
# THE QUESTION IS COVERAGE, NOT A SPELLING. One regex such as
# `^[[:space:]]*/\.github/([[:space:]]|$)` is wrong in both directions at once: a
# strictly BROADER rule (`.github/**`, or a catch-all `*`) reads as missing, and
# an OWNERLESS `/.github/` line silences it while leaving the path owned by nobody.
#
# What a reader of the report actually needs to know is whether a change under
# .github/ requires review by an owner, and in CODEOWNERS that is decided by the
# LAST matching line: a later ownerless line takes the path back out of an
# earlier line that named an owner. So this walks every line, keeps the last one whose
# pattern covers the path, and answers with whether THAT line names an owner.
#
# The covering patterns are enumerated rather than glob-matched, because a
# CODEOWNERS pattern language re-implemented here would be a second place to be
# wrong: `*`, `.github`, `/.github`, and each of those directory spellings with
# a trailing slash or a trailing `/**`. A narrower rule (`/.github/workflows/`)
# or a single-level one (`/.github/*`) does NOT cover the path, and the note
# fires, which is the safe direction: the team is told to add a line.
codeowners_covers() { # codeowners_covers <file> <path> -> 0 when <path> (no leading or trailing slash) is owned
  CO_WANT="$2" awk '
    { sub(/#.*/, "") }
    { gsub(/^[[:space:]]+|[[:space:]]+$/, "") }
    $0 == "" { next }
    {
      p = $1
      sub(/\/\*\*$/, "", p)
      sub(/\/$/, "", p)
      sub(/^\//, "", p)
      if (p == ENVIRON["CO_WANT"] || $1 == "*") { owned = (NF >= 2) }
    }
    END { exit(owned ? 0 : 1) }
  ' "$1" 2>/dev/null
}
codeowners_covers_github() { codeowners_covers "$1" .github; } # codeowners_covers_github <file> -> 0 when .github/ is owned

# The ownership file rides the same rule as the workflow: wiring
# the team edits (the @OWNER slot is theirs to fill), delivered when absent and
# otherwise left as is.
CO_SRC="$ROOT/templates/root/github/CODEOWNERS.tmpl"
CO_DEST="$INSTANCE/.github/CODEOWNERS"
CO_NOTE=""
# A PROJECT OWNERSHIP FILE AT THE ROOT OR IN docs/ IS THE OWNERSHIP FILE, as in stamp.sh: GitHub reads only
# the first of .github/, the root and docs/, so nothing is delivered to .github/ over it; the file is named and
# the four lines to add are printed.
CO_PROJECT=""
if [[ ! -e "$CO_DEST" && ! -L "$CO_DEST" ]]; then
  for __co in CODEOWNERS docs/CODEOWNERS; do if [[ -e "$INSTANCE/$__co" || -L "$INSTANCE/$__co" ]]; then CO_PROJECT="$__co"; break; fi; done
fi
# The lines still owed: each protected path of the template that the file of the project does not already put under an
# owner, read per path by the reader of the fourth-path check, so a file that carries all four owes nothing.
CO_LINES=""
if [[ -n "$CO_PROJECT" && -f "$CO_SRC" ]]; then
  while IFS= read -r -d '' __col; do
    __cop="${__col%%[[:space:]]*}"; __cop="${__cop#/}"; __cop="${__cop%/}"
    codeowners_covers "$INSTANCE/$CO_PROJECT" "$__cop" || CO_LINES="${CO_LINES:+$CO_LINES; }$__col"
  done < <(grep -v -e '^#' -e '^[[:space:]]*$' "$CO_SRC" | tr '\n' '\000')
fi
if [[ -f "$CO_SRC" ]]; then
  if [[ -n "$CO_PROJECT" && -z "$CO_LINES" ]]; then CO_NOTE="NOT delivered: the ownership file of this project is $CO_PROJECT, which GitHub reads in place of one in .github/, and it already puts the four protected paths under an owner, so nothing is owed"
  elif [[ -n "$CO_PROJECT" ]]; then CO_NOTE="NOT delivered: the ownership file of this project is $CO_PROJECT, and GitHub reads only the first of .github/CODEOWNERS, CODEOWNERS and docs/CODEOWNERS, so a new one in .github/ would replace it; add these lines for the protected paths it does not yet put under an owner, under the owner of the team: $CO_LINES"
  elif [[ ! -f "$CO_DEST" ]]; then CO_NOTE="missing, would be delivered (wiring: the ownership file with its @OWNER slot)"
  elif ! cmp -s "$CO_SRC" "$CO_DEST"; then
    CO_NOTE="differs from the template and is LEFT AS IS (the team fills its slot and owns its edits)"
    # An instance stamped before the fourth
    # path carries three. The file is left as it is; the report SAYS what
    # the file lacks, by path, so the team adds the line under its own owner
    # rather than diffing the template to find out.
    codeowners_covers_github "$CO_DEST" \
      || CO_NOTE="$CO_NOTE; no line in it puts the fourth protected path /.github/ under an owner (2.6.0 amendment 5: the check's workflow, the ownership file and the issue form), which the team adds under its own owner"
  fi
fi
[[ -n "$CO_NOTE" ]] && printf '  .github/CODEOWNERS: %s\n' "$CO_NOTE"
# The displacement warning is printed WHENEVER apply would refuse, not only
# when boundary files also happen to differ (otherwise a current
# boundary behind an unreadable directory would report "present and
# byte-identical, config already set" while apply refused).
if [[ -n "$FOREIGN_HOOKSPATH" && -z "$GITHOOKS_SKIP_NOTE" && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  if [[ "$SD2_OURS_EDITED" -eq 1 ]]; then
    printf 'the git-hook boundary: --apply will REFUSE: git already runs Setlist\047s own %s, and the file(s) in it do not match any Setlist release byte for byte:%s (a customised stamped hook, or a foreign file under a Setlist name; this check cannot tell them apart).\n' "$FOREIGN_HOOKSPATH_SHOWN" " $FOREIGN_HOOK_NAMES_SHOWN"
  elif [[ "$CHAIN_MODE" -eq 1 ]]; then
    printf 'the git-hook boundary: --apply will CHAIN the hook layer that runs from %s: git runs one hooks directory, so Setlist arms .githooks and each Setlist git hook then runs that layer\047s hook of the same name after its own verdict, both refusals surfacing (recorded as "hooks_chain" in .claude/sdd.json).\n' "$FOREIGN_HOOKSPATH_SHOWN"
    [[ -z "$CHAIN_KEPT" ]] || printf 'the git-hook boundary: the recorded "hooks_chain" (%s) is KEPT, not rewritten to this clone\047s %s: a recorded chain is the team\047s, so --apply leaves it, and each Setlist git hook runs the recorded layer. Change it by hand in .claude/sdd.json if this clone is right.\n' "$(setlist_shown path "$CHAIN_KEPT")" "$(setlist_shown path "$CHAIN_VALUE")"
  else
    printf 'the git-hook boundary: --apply will REFUSE: a hook layer that is not Setlist\047s (or cannot be verified) runs from, or would be switched on at, %s.\n' "$FOREIGN_HOOKSPATH_SHOWN"
  fi
fi
if [[ -n "$AUDIT_BASELINE_NOTE" ]]; then
  printf '  .claude/sdd.json audit.baseline (the trunk audit\047s frame): %s\n' "$AUDIT_BASELINE_NOTE"
fi
if [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  if [[ "$LINKED" -eq 1 && -z "$GH_CFG_NEEDED" ]]; then
    printf 'the git-hook boundary: the settings of this LINKED worktree read core.hooksPath=.githooks and merge.ff=false (set from the main worktree), so the hook set delivered here is in force.\n'
  else printf 'the git-hook boundary: NOT ARMED here and will not be: %s\n' "$GITHOOKS_SKIP_NOTE"; fi
  if [[ -n "$SET_FOREIGN" ]]; then printf '  --apply: %s\n' "$SET_NONE_NOTE"
  else
    [[ -z "$GH_NEW" ]] || printf '  missing, would be delivered:%s\n' "$GH_NEW"
    [[ -z "$GH_CHANGED" ]] || printf '  bytes differ, would be replaced (the previous file is kept as .setlist-backup):%s\n' "$GH_CHANGED"
  fi
elif [[ -n "$GH_NEW" || -n "$GH_CHANGED" || -n "$GH_CFG_NEEDED" ]]; then
  printf 'the git-hook boundary (this is the layer that carries the guarantee):\n'
  [[ -n "$GH_NEW" ]]     && printf '  missing, would be delivered:%s\n' "$GH_NEW"
  [[ -n "$GH_CHANGED" ]] && printf '  bytes differ, would be replaced (the previous file is kept as .setlist-backup):%s\n' "$GH_CHANGED"
  GH_KEPT_R=""; for h in $GH_CHANGED; do [[ -f "$INSTANCE/.githooks/$h.setlist-backup" ]] && GH_KEPT_R="$GH_KEPT_R $h"; done
  [[ -n "$GH_KEPT_R" ]] && printf '  a .setlist-backup from an earlier refresh is already there and is kept, so the file now in place is not:%s\n' "$GH_KEPT_R"
  [[ -n "$GH_CFG_NEEDED" ]] && printf '  git config still to set:%s   (without BOTH of these the hooks are inert)\n' "$GH_CFG_NEEDED"
  if [[ -n "$FOREIGN_HOOKSPATH" && "$SD2_OURS_EDITED" -eq 1 ]]; then
    printf '  WOULD REPLACE FILES THAT ARE NOT THIS RELEASE%ss:%s in %s\n' "'" " $FOREIGN_HOOK_NAMES_SHOWN" "$FOREIGN_HOOKSPATH_SHOWN"
    printf '    git already runs that directory, so nothing is switched off; what changes is\n'
    printf '    the bytes of the hook(s) above. --apply REFUSES rather than overwrite an edit\n'
    printf '    it cannot distinguish from a foreign file. Re-run with SETLIST_ADOPT_HOOKSPATH=1\n'
    printf '    to take this plugin%ss versions (the previous file is kept as .setlist-backup).\n' "'"
  elif [[ "$CHAIN_MODE" -eq 1 ]]; then
    printf '  WOULD CHAIN ANOTHER HOOK LAYER: hooks that are not Setlist%ss run from %s (foreign: %s)\n' "'" "$FOREIGN_HOOKSPATH_SHOWN" "$FOREIGN_HOOK_NAMES_SHOWN"
    printf '    git runs one hooks directory, so --apply arms .githooks and records that\n'
    printf '    layer as "hooks_chain" in .claude/sdd.json; each Setlist git hook runs the\n'
    printf '    layer%ss hook of the same name after its own verdict, and both refusals print.\n' "'"
    [[ -z "${CHAIN_NAMES// /}" ]] || printf '    Pass-throughs would be written for the names Setlist does not stamp:%s\n' " ${CHAIN_NAMES% }"
    printf '    SETLIST_ADOPT_HOOKSPATH=1 displaces the layer instead, chaining nothing.\n'
  elif [[ -n "$FOREIGN_HOOKSPATH" ]]; then
    printf '  WOULD DISPLACE ANOTHER HOOK LAYER: hooks that are not Setlist%ss already run from %s\n' "'" "$FOREIGN_HOOKSPATH_SHOWN"
    printf '    git runs one hook layer, so arming Setlist here SWITCHES THAT OFF. This is\n'
    printf '    true whether core.hooksPath points there or it is the default .git/hooks\n'
    printf '    (where pre-commit and lefthook install themselves with hooksPath unset).\n'
    printf '    Whatever runs from %s stops running: often gitleaks, detect-secrets\n' "$FOREIGN_HOOKSPATH_SHOWN"
    printf '    or commit-msg validation. --apply REFUSES rather than do this silently.\n'
    printf '    Decide deliberately: move those checks into %s/, or re-run with\n' ".githooks"
    printf '    SETLIST_ADOPT_HOOKSPATH=1 to displace %s on purpose.\n' "$FOREIGN_HOOKSPATH_SHOWN"
  fi
else
  printf 'the git-hook boundary: present and byte-identical, config already set.\n'
fi
if [[ -n "$WIRING_GAPS" ]]; then
  printf 'settings wiring, NOT refreshed by this script (it holds your own permissions and model settings):%s\n' "$WIRING_GAPS"
fi
# THE EDITION AND BINDING DRIFT REPORT. Printed in report mode and under --apply alike, and like
# the retired-hooks report below it changes NO exit status.
#
# THE CLASS. An instance can run plugin versions and editions behind its stamp
# with nothing surfacing it. An upgraded instance can keep a CLAUDE.md header
# naming an older edition, because the
# CLAUDE.md rewrite is delta-driven and a stale edition string in phase-2 prose
# is in no delta. And a skill can tell session zero to run
# `/model opus` on the escalation tier while the bindings table of Part 2 binds that
# tier to `fable`. Text that names a version or a model is a SECOND COPY of
# something setlist.md already holds, and a second copy drifts.
#
# ONE VALUE, READ, NEVER COPIED. The new edition is read from the committed
# setlist.md at the root of this plugin, and the bindings from the table of Part 2 in the
# same file, by the tier name in column 1 and the backticked aliases in column
# 2. Nothing here holds an edition string or a model alias: a check that held
# either would be this drift class itself, one layer down, and the suite asserts
# the absence over these bytes rather than trusting the sentence.
#
# THE FAMILY NAMES IN THE BINDING CELLS ARE NOT THE VOCABULARY, and that is a
# decision rather than a simplification: the escalation cell names Opus
# twice in prose about what Fable sits above, so reading family names would put
# `opus` in the escalation set and make the exact drift this arm was built to
# catch invisible to it. Backticked aliases only, and only where the word before
# the backtick is "alias" or "via": a backticked name in the
# prose of a cell about another tier (the escalation cell saying what Fable sits
# above) is not that tier binding. The boundary: a cell that names its alias in
# any other way reads as binding nothing, and the report then names the tier
# with an empty list, which is a prose edit in Part 2 to make, never a guess here.
#
# WHAT IT READS: the CLAUDE.md of the instance, AGENTS.md, RUNBOOK.md,
# specs/TEMPLATE.md and every markdown file under .claude/skills/. History is excluded by RULE, not by
# judgement: ADRs, journal/ and closed specs are not in the set at all, and
# inside the set a fenced code block or a blockquote is not compared, with the
# number of lines skipped for that reason PRINTED rather than dropped.
#
# THE WINDOW FOR A BINDING CLAIM IS THE SENTENCE, cut at ". " inside a paragraph
# whose wrapped lines are joined first, because these files wrap prose at their
# own width and a line-sized window splits "the escalation tier ... /model opus"
# in half. A sentence naming MORE THAN ONE tier restates the Part 2 table rather
# than claiming the binding of one tier, so it is not compared; it is printed with
# its file and line, on the same rule as every other thing this project skips.
#
# IT NEVER WRITES AND NEVER EDITS. Rewriting text in a repository someone else owns is
# their act, on the same precedent as the retired-hooks report. What holds the
# migration chore open is a step of the upgrade skill, which quotes this output.
EDITION_SRC="$ROOT/setlist.md"
DRIFT_ED=""
DRIFT_BIND=""
if [[ -f "$EDITION_SRC" ]]; then
  DRIFT_ED="$(grep -oE '^\*\*Edition v[0-9]+\.[0-9]+' "$EDITION_SRC" | head -n1 | grep -oE 'v[0-9]+\.[0-9]+' || true)" # fail-open-ok: an edition header this grep cannot find yields the empty string, and the guard below runs the whole report only when BOTH the edition and the bindings were read, so an unreadable edition reports nothing rather than comparing against nothing
  DRIFT_BIND="$(awk -F'|' '
    /^\| Tier \| Binding \|/ { f = 1; next }
    f && /^\|[[:space:]]*---/ { next }
    f && /^\|/ {
      t = $2
      gsub(/^[ \t]+|[ \t]+$/, "", t)
      n = split($3, p, "`")
      printf "%s:", tolower(t)
      for (i = 2; i <= n; i += 2) if (p[i - 1] ~ /(^|[^A-Za-z])(alias|via)[ \t]+$/) printf " %s", p[i]
      printf ";"
    }
    f && !/^\|/ { f = 0 }
  ' "$EDITION_SRC")"
fi
DRIFT_SET=()
drift_rel() { # drift_rel <place> -> DRIFT_REL: the name DRIFT_SET holds at that place (1-based), the instance prefix
  # removed; a variable, not a substitution, so a name ending in a newline keeps it
  local f=""; DRIFT_REL=""; [[ "${1:-}" =~ ^[0-9]+$ && "$1" -gt 0 ]] || return 0
  f="${DRIFT_SET[$(( $1 - 1 ))]-}"; DRIFT_REL="${f#"$INSTANCE"/}"
}
# AGENTS.md too: an agent that reads only AGENTS.md is primed
# by it, so a stale edition there is the same drift as one in CLAUDE.md.
for f in CLAUDE.md AGENTS.md RUNBOOK.md specs/TEMPLATE.md; do
  [[ -f "$INSTANCE/$f" ]] && DRIFT_SET[${#DRIFT_SET[@]}]="$INSTANCE/$f"
done
if [[ -d "$INSTANCE/.claude/skills" ]]; then
  # Each name read whole, NUL-delimited: a skill file named across a newline is one file.
  while IFS= read -r -d '' f; do
    [[ -n "$f" ]] && DRIFT_SET[${#DRIFT_SET[@]}]="$f"
  done < <(find "$INSTANCE/.claude/skills" -type f -name '*.md' -print0 2>/dev/null | LC_ALL=C sort -z)
fi
if [[ -n "$DRIFT_ED" && -n "$DRIFT_BIND" && "${#DRIFT_SET[@]}" -gt 0 ]]; then
  DRIFT_RAW="$(awk -v NEWED="$DRIFT_ED" -v BIND="$DRIFT_BIND" '
BEGIN {
  nb = split(BIND, rows, ";")
  for (i = 1; i <= nb; i++) {
    if (rows[i] == "") continue
    p = index(rows[i], ":")
    t = substr(rows[i], 1, p - 1)
    al = substr(rows[i], p + 1)
    tierset[t] = " " al " "
    na = split(al, aa, " ")
    for (j = 1; j <= na; j++) if (aa[j] != "") vocab[aa[j]] = 1
  }
  ntier = split("planning execution escalation", TIERS, " ")
  skipped = 0; np = 0
}
function paraline(pat,   a) {
  for (a = 1; a <= np; a++) if (index(tolower(ptext[a]), pat) > 0) return pline[a]
  return pline[1]
}
function flushpara(   i, J, ns, s, low, k, tname, seen, cand, nc, c, tok, ln, rest) {
  if (np == 0) return
  J = ""
  for (i = 1; i <= np; i++) J = (J == "" ? ptext[i] : J " " ptext[i])
  gsub(/\. /, "\001", J)
  ns = split(J, SENT, "\001")
  for (s = 1; s <= ns; s++) {
    low = tolower(SENT[s])
    tname = ""; seen = 0
    for (k = 1; k <= ntier; k++)
      if (index(low, TIERS[k] " tier") > 0) { seen++; if (tname == "") tname = TIERS[k] }
    if (seen == 0) continue
    if (seen > 1) { printf "M\t%s\t%d\n", pfile, paraline(tname " tier"); continue }
    cand = ""
    rest = low
    while (match(rest, /`[^`]*`/)) {
      cand = cand " " substr(rest, RSTART + 1, RLENGTH - 2)
      rest = substr(rest, RSTART + RLENGTH)
    }
    rest = low
    while (match(rest, /\/model[ \t]+[a-z0-9_.-]+/)) {
      c = substr(rest, RSTART, RLENGTH)
      sub(/^\/model[ \t]+/, "", c)
      cand = cand " " c
      rest = substr(rest, RSTART + RLENGTH)
    }
    gsub(/\/model/, " ", cand)
    nc = split(cand, CW, /[^a-z0-9_.-]+/)
    for (c = 1; c <= nc; c++) {
      tok = CW[c]
      if (tok == "" || !(tok in vocab)) continue
      if (index(tierset[tname], " " tok " ") > 0) continue
      ln = paraline(tok)
      if ((pfile SUBSEP ln SUBSEP tok) in reported) continue
      reported[pfile SUBSEP ln SUBSEP tok] = 1
      printf "B\t%s\t%d\t%s\t%s\n", pfile, ln, tok, tname
    }
  }
  np = 0
}
# A FENCE, read the way CommonMark reads one (spec 0154, fix round 1; findings
# F5 and F7 of the 2.9.0 leg): up to three spaces, then a run of at least three backticks or
# tildes. It closes only on the SAME character at a run at least as long, with
# nothing after it. Four spaces or a tab before the marker make it text, not a
# delimiter. A fence still open at the end of a file is a GAP, reported by file
# and line, never a clean read.
function fencerun(s,   i, n, c) {
  i = 1
  while (substr(s, i, 1) == " ") i++
  if (i > 4) return 0
  c = substr(s, i, 1)
  if (c != "`" && c != "~") return 0
  n = 0
  while (substr(s, i + n, 1) == c) n++
  if (n < 3) return 0
  FR_CHAR = c; FR_LEN = n; FR_REST = substr(s, i + n)
  return 1
}
function fencegap() {
  if (infence) printf "U\t%s\t%d\n", pfile, fstart
  infence = 0
}
# A FILE IS NAMED BY ITS PLACE IN THE ARGUMENT LIST (spec 0237, fix round 4): a name carrying a newline
# or a tab split the record it was printed into, so the report named a file that does not exist and dropped
# the finding. The shell maps the place back to the name it passed, whole.
FNR == 1 { flushpara(); fencegap(); while (ai < ARGC - 1) { ai++; if (ARGV[ai] == FILENAME) break }; pfile = ai }
{
  line = $0
  if (infence) {
    if (fencerun(line) && FR_CHAR == fchar && FR_LEN >= flen && FR_REST ~ /^[[:space:]]*$/) infence = 0
    skipped++; next
  }
  if (fencerun(line) && !(FR_CHAR == "`" && index(FR_REST, "`") > 0)) {
    flushpara(); infence = 1; fchar = FR_CHAR; flen = FR_LEN; fstart = FNR; skipped++; next
  }
  if (line ~ /^[[:space:]]*>/) { flushpara(); skipped++; next }
  if (line ~ /^[[:space:]]*$/) { flushpara(); next }
  low = tolower(line); off = 0
  while (match(low, /edition v[0-9]+\.[0-9]+/)) {
    ver = substr(low, RSTART, RLENGTH); ver = substr(ver, index(ver, "v"))
    if (ver != tolower(NEWED))
      printf "E\t%s\t%d\t%s\n", pfile, FNR, substr(line, off + RSTART, RLENGTH)
    off = off + RSTART + RLENGTH - 1
    low = substr(low, RSTART + RLENGTH)
  }
  np++; ptext[np] = line; pline[np] = FNR
}
END { flushpara(); fencegap(); printf "S\t%d\n", skipped }
' "${DRIFT_SET[@]}")"
  DRIFT_FINDINGS="$(printf '%s\n' "$DRIFT_RAW" | grep -E '^(E|B)	' || true)" # fail-open-ok: grep exits 1 when the awk pass found no drift, which is the CLEAN case and the only case this discards; the block below prints nothing for an empty value, which is what a clean instance should see
  if [[ -n "$DRIFT_FINDINGS" ]]; then
    printf 'edition and binding drift, REPORTED and never rewritten by this script (the words are yours):\n'
    printf '  the edition this refresh moves you to is %s, and Part 2 binds the tiers as: %s\n' \
      "$DRIFT_ED" "$(printf '%s' "$DRIFT_BIND" | sed -e 's/;$//' -e 's/;/; /g')"
    # Every value is printed through the printer family by its kind: the file as a path,
    # the words it names as text, so no control byte in a name an instance carries reaches the terminal raw.
    printf '%s\n' "$DRIFT_FINDINGS" | while IFS="$(printf '\t')" read -r kind fno line found tier; do
      drift_rel "$fno"; LC_ALL=C
      slh_line '%p' "$DRIFT_REL"; rel="$SLH_LINE"; slh_line '%t' "$found"; found="$SLH_LINE"
      case "$kind" in
        E) printf '  %s:%s [SLH-EDITION-DRIFT] names "%s"; the edition this instance is moving to is %s.\n' \
             "$rel" "$line" "$found" "$DRIFT_ED" ;;
        B) slh_line '%t' "$(printf '%s' "$DRIFT_BIND" | tr ';' '\n' | sed -n "s/^$tier://p")"
           printf '  %s:%s [SLH-BINDING-DRIFT] names the %s tier beside "%s"; Part 2 binds that tier to:%s.\n' \
             "$rel" "$line" "$tier" "$found" "$SLH_LINE" ;;
      esac
    done
    printf '  Each line above is a second copy of something setlist.md already holds, and a second copy drifts:\n'
    printf '  that is how an instance comes to describe a protocol it is no longer running. Rewrite a\n'
    printf '  current-state sentence to the value named beside it; where the text is a provenance citation\n'
    printf '  (the edition a field arrived in), record it as reconciled in the umbrella ADR. The migration\n'
    printf '  chore does not close while a listed line stands.\n'
    # fail-open-ok: grep exits 1 when no sentence named more than one tier, which is the ordinary case; an empty value prints no "not compared" line, and the drift lines themselves are unaffected
    # each file by its place in the list, printed as a path; the places and lines are numbers
    DRIFT_MULTI="$(for __m in $(printf '%s\n' "$DRIFT_RAW" | awk -F'\t' '$1 == "M" && $2 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ { print $2 ":" $3 }'); do
      drift_rel "${__m%%:*}"; LC_ALL=C; slh_line '%p' "$DRIFT_REL"; printf '%s%s:%s' "${__sep-}" "$SLH_LINE" "${__m#*:}"; __sep=", "; done)"
    [[ -n "$DRIFT_MULTI" ]] && \
      printf '  These sentences name more than one tier and restate Part 2 rather than claim one tier, so they\n  were not compared: %s\n' "$DRIFT_MULTI"
  fi
  # THE COUNT OF WHAT WAS NOT READ, AND ANY FILE NOT READ TO ITS END, printed
  # whether or not a line was listed:
  # the run that lists nothing is the one where a reader most needs to know what
  # it did not compare. Under the drift block when there is one; under its own
  # lead-in when there is not, so a clean instance still draws no drift block.
  DRIFT_SKIPPED="$(printf '%s\n' "$DRIFT_RAW" | sed -n 's/^S	//p' | head -n1)"
  # fail-open-ok: grep exits 1 when every fence closed, the ordinary case; an empty value prints no gap line
  DRIFT_GAPS="$(printf '%s\n' "$DRIFT_RAW" | grep -E '^U	' || true)"
  if [[ "${DRIFT_SKIPPED:-0}" -gt 0 || -n "$DRIFT_GAPS" ]]; then
    [[ -n "$DRIFT_FINDINGS" ]] || printf 'drift report: no stale edition or binding line was found in the text it compared.\n'
    [[ "${DRIFT_SKIPPED:-0}" -gt 0 ]] && \
      printf '  %s line(s) inside a code fence or a blockquote were not compared (history is excluded by rule).\n' "$DRIFT_SKIPPED"
    [[ -n "$DRIFT_GAPS" ]] && printf '%s\n' "$DRIFT_GAPS" | while IFS="$(printf '\t')" read -r kind fno line; do
      drift_rel "$fno"; LC_ALL=C; slh_line '%p' "$DRIFT_REL"
      printf '  %s:%s opens a code fence that never closes, so no line after it was compared: that file was NOT read to its end.\n' \
        "$SLH_LINE" "$line"
    done
  fi
  # THE OTHER HALF OF THE QUESTION, NAMED. The Claude Code /doctor
  # prompt-audit (row H10 of the compatibility table) reads the same kinds of file for prompts written for older
  # models and for stale paths; this report reads them for what the edition binds.
  # One line, printed whenever the report ran, so a reader knows which tool asks which.
  printf 'model-era wording is not what this report reads: Claude Code\047s /doctor prompt-audit (row H10 of the compatibility table, Part 2 of setlist.md) reads the same files for prompts written for older models and for stale paths, and this report reads them for what the edition binds.\n'
fi
# WHAT LOADS FROM OUTSIDE THE INSTANCE, NAMED (report-only). Claude Code loads skills and plugins the user owns, and the
# ones the account syncs onto this machine, into every session here, beside the
# instance ones. No Setlist reader compares them: the drift report above reads the
# files of the instance only. So a stale edition claim or model binding living there
# is not in any report, and this block at least NAMES what loaded, by directory
# or install key only, reading no content. Printed in report mode and under
# --apply alike; it changes no exit status. The paths are the ones measured on
# the build in row H11 of the compatibility table: skills/<name>/ and skills/synced/<bucket>/<name>/;
# the plugin keys of plugins/installed_plugins.json and plugins/synced/<bucket>/<name>/.
# Each name is bounded as it is collected: the short kind, so a plain name
# prints as it stands (cut at 80) and one carrying a control byte, a newline among them, prints quoted on one line.
outside_names() { # outside_names <dir> [depth-2] -> the directory names under it, one per line, each bounded, dot-files and files excluded
  local d="$1" e
  [[ -d "$d" ]] || return 0
  for e in "$d"/*/; do
    [[ -d "$e" ]] || continue
    e="${e%/}"; e="${e##*/}"
    [[ "$e" == "synced" ]] && continue
    if [[ -n "${2:-}" ]]; then outside_names "$d/$e"; else printf '%s\n' "$(setlist_shown short "$e")"; fi
  done
}
outside_line() { # outside_line <label> <names> -> one report line, at most 20 names and the rest counted
  local n=0 out="" l
  while IFS= read -r l; do
    [[ -n "$l" ]] || continue
    n=$((n + 1))
    [[ "$n" -le 20 ]] && out="${out:+$out, }$l"
  done <<< "$2"
  [[ "$n" -gt 0 ]] || return 0
  [[ "$n" -gt 20 ]] && out="$out and $((n - 20)) more"
  printf '  %s: %s\n' "$1" "$out"
}
OUTSIDE_BASE="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}"
OUTSIDE_PLUGINS=""
if [[ -f "$OUTSIDE_BASE/plugins/installed_plugins.json" ]]; then
  if OUTSIDE_PLUGINS="$(jq -c '(.plugins // {}) | keys' "$OUTSIDE_BASE/plugins/installed_plugins.json" 2>/dev/null)"; then # fail-open-ok: an unreadable file is named as unreadable, never as empty
    OUTSIDE_PLUGINS="$(setlist_json_shown short '' "$OUTSIDE_PLUGINS")"
  else OUTSIDE_PLUGINS="(installed_plugins.json could not be read)"; fi
fi
OUTSIDE_TEXT="$(outside_line 'your skills' "$(outside_names "$OUTSIDE_BASE/skills")")
$(outside_line 'skills synced from your account' "$(outside_names "$OUTSIDE_BASE/skills/synced" 2)")
$(outside_line 'your plugins' "$OUTSIDE_PLUGINS")
$(outside_line 'plugins synced from your account' "$(outside_names "$OUTSIDE_BASE/plugins/synced" 2)")"
OUTSIDE_TEXT="$(grep -v '^$' <<< "$OUTSIDE_TEXT" || true)" # fail-open-ok: no names at all is the empty answer, and nothing is printed for it
if [[ -n "$OUTSIDE_TEXT" ]]; then
  printf 'outside this instance, and read by no Setlist check (they load into every Claude Code session on this machine; a stale edition or model binding in them is not in any report above):\n'
  printf '%s\n' "$OUTSIDE_TEXT"
fi
# THE RETIRED-HOOKS REPORT. Printed in
# report mode and under --apply alike, and it changes no exit status: a stale
# advisory gate PERMITS, the git hooks carry every refusal, so nothing this release
# promises is out of force, and removing files from a repository someone else owns is the
# act of its owner. The edit is printed between two fixed lines so it can be run as
# printed, and the suite runs it exactly that way.
RETIRED_JQ='def retired_entry: ((.type // "command") == "command") and ((.command // "") as $c | (($retired | index($c)) != null) or (($retired | index($c | split(" ")[0])) != null)); .hooks |= with_entries(((.value // []) | length) as $n | .value |= ((. // []) | map(if ((.hooks | type) == "array") '\
'and any(.hooks[]; retired_entry) then (.hooks |= map(select(retired_entry | not))) | select((.hooks | length) > 0) else . end)) | select(($n == 0) or ((.value | length) > 0)))'
if [[ -n "$RETIRED_FILES" || ( -n "${RETIRED_ENTRIES:-}" && "${RETIRED_ENTRIES:-}" != "<unreadable>" ) || ( -n "${RETIRED_FORKS:-}" && "${RETIRED_FORKS:-}" != "<unreadable>" ) ]]; then
  printf 'retired hooks, NOT removed by this script (removing files from your repository is yours to do):\n'
  [[ -n "$RETIRED_FILES" ]] && printf '  these hooks were retired with 2.8.0 and are still in this instance:%s\n' "$RETIRED_FILES"
  if [[ "${RETIRED_ENTRIES:-}" == "<unreadable>" ]]; then
    printf '  whether .claude/settings.json still runs them could not be read, so the edit below removes the files only.\n'
  elif [[ -n "${RETIRED_ENTRIES:-}" ]]; then
    printf '  .claude/settings.json still runs them:\n'
    setlist_json_shown text '    ' "$RETIRED_ENTRIES_J"
  fi
  printf '  They are the commit and close gates, advisory parsers whose questions the git hooks now answer;\n'
  printf '  left in place they keep running on every Bash call. If you changed either file, keep a copy first.\n'
  if [[ -n "$RETIRED_FILES" || ( -n "${RETIRED_ENTRIES:-}" && "${RETIRED_ENTRIES:-}" != "<unreadable>" ) ]]; then
    printf '  To remove exactly what is named here and nothing else, run from the instance root:\n'
    printf '  --- the edit, verbatim ---\n'
    [[ -n "$RETIRED_FILES" ]] && printf '    rm -f --%s\n' "$RETIRED_FILES"
    if [[ -n "${RETIRED_ENTRIES:-}" && "${RETIRED_ENTRIES:-}" != "<unreadable>" ]]; then
      RETIRED_SPELLINGS_Q="$(setlist_shown text "${RETIRED_SPELLINGS//\'/\'\\\'\'}")"
      printf "    jq --argjson retired '%s' '%s' .claude/settings.json > .claude/settings.json.new && mv .claude/settings.json.new .claude/settings.json\n" "$RETIRED_SPELLINGS_Q" "$RETIRED_JQ"
    fi
    printf '  --- end of the edit ---\n'
  fi
  if [[ -n "${RETIRED_FORKS:-}" && "${RETIRED_FORKS:-}" != "<unreadable>" ]]; then
    printf '  a FORK of a retired hook is wired, and the edit above leaves it alone:\n'
    setlist_json_shown text '    ' "$RETIRED_FORKS_J"
    printf '  Setlist no longer ships the file it was forked from; keep it, or delete it and its entry yourself.\n'
  fi
fi
# THE gates BLOCK MIGRATION. An
# instance stamped before the block reads, through the one reader of the library,
# exactly as if the block said {commit: "", close: gate_command, push:
# gate_command}; --apply WRITES that block so the shape is visible and
# editable, and no verdict changes. A present block is left alone. A block the
# reader would refuse (SLH-GATES-SHAPE) is reported here and left alone too: a
# declaration somebody wrote is not for this script to rewrite. Computed HERE,
# before the report, so report mode and apply mode describe the same future.
GATES_WRITE=0
GATES_STATE="$(jq -r 'if (.gates == null) then "absent" elif ((.gates | type) != "object") then "shape" elif ([.gates.commit, .gates.close, .gates.push] | map(type == "string") | all) then "present" else "shape" end' "$SDD" 2>/dev/null || printf 'unreadable')" # fail-open-ok: an unreadable answer is reported below and nothing is written for it
GATES_SINGLE="$(jq -r '.gate_command // ""' "$SDD" 2>/dev/null || printf '')" # fail-open-ok: the value is only echoed into the report; the write reads the file again through jq
case "$GATES_STATE" in
  absent)
    GATES_WRITE=1
    printf '.claude/sdd.json: no gates block (the three gate tiers, 2.6.0); --apply writes {"commit": "", "close": "%s", "push": "%s"}, the single gate_command at the close and push tiers and nothing at commit, which is what the hooks already read for an absent block, so no verdict changes.\n' "$(setlist_shown text "$GATES_SINGLE")" "$(setlist_shown text "$GATES_SINGLE")" ;;
  shape)
    printf '.claude/sdd.json: the gates block is not an object of three string tiers (commit, close, push), so the hooks refuse SLH-GATES-SHAPE until it is written as {"commit": "", "close": "<the full gate>", "push": "<the full suite>"} or removed; --apply LEAVES it as it is.\n' ;;
  present) ;;
  *)
    printf '.claude/sdd.json: the gates block could not be read; --apply leaves it as it is.\n' ;;
esac

# THE EM-DASH SWITCH KEPT ON THE UPGRADE: since 2.17.0 an absent
# "scans" reads as the em-dash scan off, so an instance stamped before 2.17.0, which had the scan, gets
# "scans": {"emdash": true} written with the version, and keeps the refusal it had. The constant is the
# release that made the switch, never the version of this plugin itself; a present "scans" belongs to the instance.
SCANS_WRITE=0
if [[ "$(jq -r 'if has("scans") then "present" else "absent" end' "$SDD" 2>/dev/null)" == absent ]] \
   && { [[ -z "$RECORDED" ]] || [[ "$(bash "$SCRIPT_DIR/plugin-version.sh" --compare 2.17.0 "$RECORDED" 2>/dev/null)" == newer ]]; }; then
  SCANS_WRITE=1
  printf '.claude/sdd.json: no "scans" key, and since plugin 2.17.0 that reads as the em-dash scan off; --apply writes "scans": {"emdash": true}, the behaviour this instance had through %s. Set it to false to switch the em-dash scan off.\n' "$(setlist_shown text "${RECORDED:-its stamp}")"
fi

# A ROLE PATH THAT HOLDS NOTHING IS NAMED. Every layer judges code by the role paths, so a role that names a
# directory the repository does not have, or one that holds no tracked file,
# governs nothing while the instance reads armed: the shape a retrofit stamped
# with the default src and tests left on a project laid out otherwise. Reported
# in both modes, with the tracked files by top-level directory beside it (the
# inventory scan of the retrofit skill, the same ranking, held equal by the suite);
# nothing is rewritten, because which directory holds the code is for the operator to decide.
ROLE_SCAN_AWK='{ top = (NF > 1) ? $(1) : "."; k = split($NF, part, "."); ext = (k > 1) ? tolower(part[k]) : "" } ext ~ /^(c|cc|cpp|cs|go|java|js|jsx|kt|m|mjs|php|py|rb|rs|scala|sh|swift|ts|tsx|vue|dart|ex|exs|clj|lua|r|sql|hs|ml|fs|elm|erl|zig)$/ { n[top]++ } END { for (d in n) printf "%d %s%s\n", n[d], d, (tolower(d) ~ /^(test|tests|spec|__tests__|e2e|testing)$/ ? " (tests)" : "") }'
ROLE_EMPTY=""
while IFS= read -r ROLE_R; do
  ROLE_R="${ROLE_R%/}"
  [[ -n "$ROLE_R" && "$ROLE_R" != "." ]] || continue
  if [[ ! -e "$INSTANCE/$ROLE_R" ]]; then
    ROLE_EMPTY="$ROLE_EMPTY \"$(obs_text "$ROLE_R")\" (does not exist)"
  elif git -C "$INSTANCE" rev-parse --git-dir >/dev/null 2>&1 \
       && { slh_git_z "$INSTANCE" ls-files -z -- "$ROLE_R" || true; [[ "${#SLH_Z[@]}" -eq 0 ]]; }; then # fail-open-ok: an unreadable listing reads as no tracked file, a report line, as before spec 0224
    ROLE_EMPTY="$ROLE_EMPTY \"$(obs_text "$ROLE_R")\" (holds no tracked file)"
  fi
done <<< "$(jq -r 'if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string")' "$SDD" 2>/dev/null)"
if [[ -n "$ROLE_EMPTY" ]]; then
  slh_git_z "$INSTANCE" ls-files -z || true # fail-open-ok: an unreadable listing reports no candidates, as before; each name whole, a newline in one read as a space (spec 0224)
  ROLE_TOP="$(for __rt in ${SLH_Z[@]+"${SLH_Z[@]}"}; do printf '%s\n' "${__rt//$'\n'/ }"; done | awk -F/ "$ROLE_SCAN_AWK" | sort -rn | head -n 5 | awk '{ $1 = $1 " source files in"; print }' | tr '\n' ';' | sed 's/;$/./; s/;/; /g')"
  printf '.claude/sdd.json: the role path%s, so no layer judges any code by it. The tracked source files by top-level directory (the retrofit inventory scan): %s Record the directories the code lives in as "roles" (each a string or a list of strings); nothing is rewritten here.\n' \
    "$ROLE_EMPTY" "$(obs_text "${ROLE_TOP:-none found.}")"
fi

if [[ "$APPLY" != "yes" ]]; then
  if [[ -n "$CHANGED" || -n "$SF_CHANGED" ]]; then
    printf 'Report only. Diff each differing file against the plugin template before applying: a deliberate instance edit is a fork to surface in the umbrella ADR, not a file to overwrite in silence.\n'
  fi
  printf 'Re-run with --apply to perform the refresh and record plugin %s in the instance.\n' "$PLUGIN_VERSION"
  exit 0
fi

# THE REFUSAL COMES BEFORE THE FIRST WRITE, AND "FIRST" MEANS FIRST. A refusal
# placed below the four .claude/hooks session-gate copies would perform four
# unbacked writes and then print "Nothing has been changed", a sentence that
# has to be true when it prints. Every
# input this decision needs (FOREIGN_HOOKSPATH, the override, the work-tree
# test) is known before any write, so the decision sits at the top of
# apply mode, above everything, and the suite asserts the CLASS generically:
# a run that ends in this refusal leaves the whole instance snapshot-identical.
# THE BOUNDARY LIVES AT THE WORKTREE TOP OR NOWHERE. git resolves
# core.hooksPath against the top of the working
# tree, so an instance in a SUBDIRECTORY would have its .githooks delivered
# where git never looks and core.hooksPath pointed where nothing was
# delivered: an inert boundary under a success message. Refusing is the
# truth: per-subdirectory git hooks do not exist in git.
# A hard die here would also block
# the four ADVISORY .claude/hooks copies, which have nothing to do with
# core.hooksPath, so a subdirectory instance could never receive even a
# session-gate update and report mode would promise a refresh that apply then
# refused. So the boundary half is SKIPPED, loudly, with the reason; the
# advisory half proceeds; the run exits 3 because part of what this version
# promises is not in force here.

if [[ -n "$FOREIGN_HOOKSPATH" && -z "$GITHOOKS_SKIP_NOTE" && "$CHAIN_MODE" -eq 0 && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]] \
   && git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # The reason that fits the shape decided at the top of this run: the refusal
  # is the same in both directions; only the reason differs.
  if [[ "$SD2_OURS_EDITED" -eq 1 ]]; then
    die "refusing to arm: the hook layer git already runs from, $FOREIGN_HOOKSPATH_SHOWN, is Setlist's own directory, and these file(s) in it do not match any Setlist release byte for byte: $FOREIGN_HOOK_NAMES_SHOWN. \
That is what a customised stamped hook looks like (the edition's Part 8c calls it a fork to surface), and it is also what a foreign file under a Setlist name looks like: this check decides by BYTES, deliberately, and cannot tell the two apart. Refreshing would replace them either way. Nothing has been changed. \
If you edited them, re-run with SETLIST_ADOPT_HOOKSPATH=1 to take this plugin's versions (the previous file is kept as .setlist-backup), or move your changes into a hook of your own; if they are another tool's, move those checks out of .githooks/ first."
  fi
    # The list as the refusal printed it, a blank after the last name, or unresolvable when there is none.
    FOREIGN_HOOK_NAMES_DIE="unresolvable"; [[ -z "$FOREIGN_HOOK_NAMES" ]] || FOREIGN_HOOK_NAMES_DIE="$FOREIGN_HOOK_NAMES_SHOWN "
    die "refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, $FOREIGN_HOOKSPATH_SHOWN (foreign: $FOREIGN_HOOK_NAMES_DIE), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from $FOREIGN_HOOKSPATH_SHOWN with it (gitleaks, detect-secrets and commit-msg validation are \
commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Nothing has been changed. Move those checks into .githooks/, or re-run with SETLIST_ADOPT_HOOKSPATH=1 to displace $FOREIGN_HOOKSPATH_SHOWN on purpose."
fi

# The boundary directory must be a real directory in the repository, not a
# symlink git would resolve to write the boundary outside it. Checked before
# the first write, on both delivery paths.
SET_UNSAFE="$(setlist_boundary_dir_unsafe "$INSTANCE" 2>/dev/null)"
[[ -n "$SET_UNSAFE" || -n "$SET_FOREIGN" ]] || SET_UNSAFE="$(setlist_hook_set_unsafe "$INSTANCE")"
[[ -z "$SET_UNSAFE" ]] || die "refusing to arm: $SET_UNSAFE Nothing has been changed."

# THE CONFIG THIS RUN WILL WRITE IS WRITABLE, OR NOTHING IS CHANGED. A clone whose git config refuses
# writes (a sandbox, a read-only mount, a mode bit) took the session-hook copies and their backups,
# then stopped at core.hooksPath. Where the run will arm, one entry of the git config of this clone is
# written, read back and removed with its section before the first write.
if [[ -z "$GITHOOKS_SKIP_NOTE" && -d "$GITHOOKS_SRC" ]] && git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  WP_ERR="$(setlist_config_probe "$INSTANCE")"
  [[ -z "$WP_ERR" ]] || die "cannot write this clone's git config, .git/config ($(setlist_shown text "$WP_ERR")) here; nothing has been changed. Claude Code's Bash sandbox is documented to protect the .claude/ settings and hooks and .git/config; if this session runs under it, run the refresh from a terminal, or approve the unsandboxed retry when Claude Code asks."
fi

# THE SAME CLASS AS THE GIT-HOOK COPIES BELOW. A failed copy here
# leaves the PREVIOUS session gate in place, which is a working file, so nothing
# downstream notices and the summary reports the hooks refreshed.
#
# THE REFUSAL COMES BEFORE THE FIRST WRITE, here too. These copies are the
# first writes of apply mode, and with a bare cp a symlink at
# .claude/hooks/close-gate.sh would have cp resolve it and write the shipped
# gate OVER the linked file, outside the instance, with no backup, under the
# "refreshed the four stamped hooks" success line. Every advisory destination
# is checked before the first one is written, so this refusal can still say
# "Nothing has been changed" and mean it.
for h in $STAMPED_HOOKS; do
  ADV_UNSAFE="$(setlist_deliver_dest_unsafe "$INSTANCE" ".claude/hooks/$h.sh" 2>/dev/null)"
  [[ -z "$ADV_UNSAFE" ]] || die "refusing to refresh: $ADV_UNSAFE Nothing has been changed."
done
for f in $STAMPED_FILES; do
  ADV_UNSAFE="$(setlist_deliver_dest_unsafe "$INSTANCE" "$f" 2>/dev/null)"
  [[ -z "$ADV_UNSAFE" ]] || die "refusing to refresh: $ADV_UNSAFE Nothing has been changed."
done
mkdir -p "$INSTANCE/.claude/hooks" \
  || die "could not create .claude/hooks in $(setlist_shown path "$INSTANCE"); nothing was refreshed."
for h in $STAMPED_HOOKS; do
  ADV_NOTE="$(setlist_deliver_file "$HOOKS/$h.sh" "$INSTANCE" ".claude/hooks/$h.sh")" \
    || die "could not refresh .claude/hooks/$h.sh: ${ADV_NOTE:-the copy failed} Nothing has been recorded, so re-run once the cause is fixed."
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
done
# fail-open-ok: cosmetic. A filesystem that refuses the mode bit does not
# make the copied hook bytes wrong, and the hooks are invoked via bash.
# NAMED, NOT GLOBBED. A glob over .claude/hooks/ would flip the mode on
# every foreign script sitting in that directory, a prettier.sh the project
# keeps as its own among them. Only the files this loop just copied are
# ours to chmod.
for h in $STAMPED_HOOKS; do
  chmod +x "$INSTANCE/.claude/hooks/$h.sh" 2>/dev/null || true # fail-open-ok: cosmetic, the hooks are invoked via bash
done
for f in $STAMPED_FILES; do
  mkdir -p "$INSTANCE/$(dirname "$f")" \
    || die "could not create $(dirname "$f") in $(setlist_shown path "$INSTANCE"); $f was not delivered. Nothing has been recorded, so re-run once the cause is fixed."
  ADV_NOTE="$(setlist_deliver_file "$(stamped_file_src "$f")" "$INSTANCE" "$f")" \
    || die "could not deliver $f: ${ADV_NOTE:-the copy failed} Nothing has been recorded, so re-run once the cause is fixed."
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
done

# The git hooks and their two config settings. Both halves, because either alone
# is inert: the hooks without core.hooksPath are never invoked, and the config
# without merge.ff leaves the fast-forward path (which fires no hook at all) wide
# open.
# deliver() reports a failed write with its command and stderr and dies with
# the partial-state summary; it is defined at top level because the
# trunk-audit delivery runs above the gated boundary block.
set_failed() { # the partial state after a failed write, READ from the instance as it is; then exit 1
  # Fixed text said ".githooks/ was NOT updated" and "INERT" over files already replaced and a core.hooksPath
  # still set: the summary now reads the set and the two settings.
  local nt hp ff
  nt="$(setlist_hook_set_not_this "$ROOT" "$INSTANCE" | tr '\n' ' ')"
  hp="$(git -C "$INSTANCE" config --get core.hooksPath 2>/dev/null || true)" # fail-open-ok: an unset value is said below as unset
  ff="$(git -C "$INSTANCE" config --get merge.ff 2>/dev/null || true)" # fail-open-ok: as above
  printf '\nPARTIAL APPLICATION. What is true right now, read from the instance:\n' >&2
  if [[ -z "${nt// /}" ]]; then printf '  - the hook set: all six files carry this plugin\047s bytes\n' >&2
  else printf '  - the hook set: these do NOT carry this plugin\047s bytes, each whole (the previous file, or none): %s\n' "${nt% }" >&2; fi
  if [[ -n "$hp" ]]; then
    printf '  - core.hooksPath reads %s and merge.ff reads %s: git runs the hooks found there now\n' "$(slh_bound name "$hp")" "$(slh_bound name "${ff:-unset}")" >&2
  else
    printf '  - core.hooksPath is unset, so the hooks in .githooks/ are INERT; merge.ff reads %s\n' "$(slh_bound name "${ff:-unset}")" >&2
  fi
  printf '  - .claude/sdd.json still records the PREVIOUS plugin version, deliberately:\n' >&2
  printf '    an instance must never claim a version whose boundary it does not carry.\n' >&2
  printf '\nFix the cause above and re-run; this script is idempotent.\n' >&2
  exit 1
}
deliver() { __sl_run refresh-instance.sh "$@" || set_failed; } # deliver <what> <cmd...>

if [[ -f "$CO_SRC" && ! -e "$CO_DEST" && ! -L "$CO_DEST" && -z "$CO_PROJECT" ]]; then
  mkdir -p "$INSTANCE/.github" # fail-open-ok: the guarded delivery below reports the failure by name
  ADV_NOTE="$(setlist_deliver_file "$CO_SRC" "$INSTANCE" ".github/CODEOWNERS")" \
    || die "could not deliver the ownership file to .github/CODEOWNERS: ${ADV_NOTE:-the copy failed}"
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
fi
[[ -z "$CO_PROJECT" || ! -f "$CO_SRC" ]] || printf 'refresh-instance.sh: .github/CODEOWNERS %s\n' "$CO_NOTE"
if [[ -f "$FCW_SRC" && ! -e "$FCW_DEST" && ! -L "$FCW_DEST" ]]; then
  mkdir -p "$INSTANCE/.github/workflows" # fail-open-ok: the guarded delivery below reports the failure by name
  ADV_NOTE="$(setlist_deliver_file "$FCW_SRC" "$INSTANCE" ".github/workflows/setlist-forge-check.yml")" \
    || die "could not deliver the forge check's workflow to .github/workflows/: ${ADV_NOTE:-the copy failed}"
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
fi

# THE SET, ALL SIX, TO EVERY WORKTREE: the three hooks, the library, the audit and the forge
# check, through the one function of the delivery library: a differing file backed up and named,
# a link never written through, every write read for its status and a failure
# named with the partial state, the hooks executable or the run stops. The displacement refusal
# fires at the top of apply mode, before any write; with SET_FOREIGN set nothing is delivered, named.
if [[ -n "$SET_FOREIGN" ]]; then
  printf 'refresh-instance.sh: %s\n' "$SET_NONE_NOTE"
elif [[ -d "$GITHOOKS_SRC" ]]; then
  setlist_deliver_hook_set "$ROOT" "$INSTANCE" refresh-instance.sh || set_failed
fi
# A LINKED WORKTREE IS IN FORCE WHEN ITS SETTINGS READ ARMED: a relative
# core.hooksPath resolves to the .githooks/ of this worktree itself, so with the six from this plugin and the two
# settings reading armed as git reads them here (a worktree-level value counts), nothing is missing.
LINKED_ARMED=0
if [[ "$LINKED" -eq 1 && -z "$SET_FOREIGN" && -z "$(setlist_hook_set_not_this "$ROOT" "$INSTANCE")" ]] \
   && slh_git_z "$INSTANCE" config -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == ".githooks" ]] \
   && slh_git_z "$INSTANCE" config -z --get merge.ff && [[ "${SLH_Z[0]-}" == "false" ]]; then
  LINKED_ARMED=1
  printf 'refresh-instance.sh: the settings of this linked worktree read core.hooksPath=.githooks and merge.ff=false (set from the main worktree), so the hook set delivered here is in force.\n'
elif [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  printf '\nrefresh-instance.sh: git-hook boundary NOT ARMED: %s\n' "$GITHOOKS_SKIP_NOTE" >&2
fi
if [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  : # the settings are those of the main worktree (or cannot be armed below the top)
elif [[ -d "$GITHOOKS_SRC" ]]; then
  # The pass-throughs of the chain: one fixed file under each other hook
  # name the displaced layer carries, so its commit-msg (say) keeps running. A file
  # already at that name in .githooks is left alone and named: it belongs to someone.
  if [[ "$CHAIN_MODE" -eq 1 ]]; then
    for h in $CHAIN_NAMES; do
      if [[ -e "$INSTANCE/.githooks/$h" || -L "$INSTANCE/.githooks/$h" ]]; then
        cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$INSTANCE/.githooks/$h" \
          || printf 'refresh-instance.sh: .githooks/%s already exists and is not the chain pass-through; it was left as is, so the chained layer%ss %s hook runs only if that file runs it.\n' "$h" "'" "$h"
        continue
      fi
      deliver "installing the chain pass-through .githooks/$h" cp "$GITHOOKS_SRC/setlist-chain-passthrough" "$INSTANCE/.githooks/$h"
      chmod +x "$INSTANCE/.githooks/$h" 2>/dev/null || true # fail-open-ok: the test on the next line dies unless the file is executable
      [[ -x "$INSTANCE/.githooks/$h" ]] || die "wrote the chain pass-through .githooks/$h but it is not executable; git would skip it in silence. Fix the mode, then re-run."
    done
  fi
  # THE TOOL OF THE HOOK ITSELF SHIPS WITH THE HOOK.
  #
  # pre-push resolves trunk-audit.sh from $CLAUDE_PLUGIN_ROOT/scripts/ or from
  # .claude/hooks/trunk-audit.sh. The first is unset in any ordinary terminal,
  # so without the second a stamped instance would refuse every push from
  # outside a Claude Code session with "cannot find trunk-audit.sh".
  # Delivering a hook without the tool it runs delivers a boundary that can only
  # fail, which is the same defect class as delivering hooks with no hooksPath.
  if git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    # The displacement refusal now fires BEFORE the copy loop above, so by the
    # time control reaches here either there was nothing foreign to displace or
    # the operator asked for it with SETLIST_ADOPT_HOOKSPATH=1.
    deliver "setting core.hooksPath" git -C "$INSTANCE" config core.hooksPath .githooks
    deliver "setting merge.ff"        git -C "$INSTANCE" config merge.ff false
    # Read BACK rather than trusting the writes: a config that reports success
    # and does not hold the value delivers the same inert boundary.
    { slh_git_z "$INSTANCE" config -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == ".githooks" ]]; } \
      || die "core.hooksPath was written without error but does not read back as .githooks, so the hooks would be inert. Check for a conflicting include or a repository-level override."
    { slh_git_z "$INSTANCE" config -z --get merge.ff && [[ "${SLH_Z[0]-}" == "false" ]]; } \
      || die "merge.ff was written without error but does not read back as false, so a fast-forward merge would bypass pre-merge-commit."
  else
    printf 'WARNING: %s is not a git work tree, so core.hooksPath and merge.ff were NOT set.\n' "$(setlist_shown path "$INSTANCE")" >&2
    printf '         The git hooks are copied but INERT until those two settings exist.\n' >&2
  fi
fi

# Record the stamping version. Written last, so a failed copy never leaves an
# instance claiming a version whose bytes it does not carry.
TMP="$SDD.refresh.$$"
# The gates block rides the same write when it is owed (GATES_WRITE, decided
# above before the report), appended after every existing key on the STAMP-TREE
# rule, its close and push tiers the single gate_command read from the file
# itself here rather than from the echo of the report.
# The baseline of the audit rides this write too, for the reason the
# gates block does: one write, one read-back, and the value lands in the same
# migration commit as the version it belongs to. Empty means nothing to record
# (a present declaration, or no boundary here), and then this expression is the
# identity it always was.
# The record of the chain rides the same write, only when this run chained.
CHAIN_WRITE=""
[[ "$CHAIN_MODE" -eq 1 && -z "$CHAIN_KEPT" ]] && CHAIN_WRITE="$CHAIN_VALUE"
# THE VERSION IS RECORDED ONLY OVER THE SIX OF THIS PLUGIN, so a recorded version never
# claims files another release delivered: read at the instance after
# the delivery, through the one reader of the delivery library; otherwise none is written, the file keeps
# the version it had, and the refusal names the files (SLH-VERSION-UNRECORDED, below).
V_NOT="$(setlist_hook_set_not_this "$ROOT" "$INSTANCE")"
V_WRITE="$PLUGIN_VERSION"
[[ -z "$V_NOT" ]] || V_WRITE=""
# THE REMEDY NAMES EVERY FIELD THIS WRITE CARRIES. A hand edit that records the version alone raises it
# past the release whose fields the next run would write (the em-dash switch is decided by the recorded
# version), so the remedy names each field with its value, and says that a re-run writes them all.
CFG_FIELDS=""
[[ -z "$V_WRITE" ]] || CFG_FIELDS="$CFG_FIELDS, .plugin.version = \"$PLUGIN_VERSION\""
[[ "$SCANS_WRITE" -eq 0 ]] || CFG_FIELDS="$CFG_FIELDS, .scans = {\"emdash\": true}"
[[ "$GATES_WRITE" -eq 0 ]] || CFG_FIELDS="$CFG_FIELDS, .gates = {\"commit\": \"\", \"close\": <the gate_command>, \"push\": <the gate_command>}"
[[ -z "$AUDIT_BASELINE_WRITE" ]] || CFG_FIELDS="$CFG_FIELDS, .audit.baseline = \"$AUDIT_BASELINE_WRITE\""
[[ -z "$CHAIN_WRITE" ]] || CFG_FIELDS="$CFG_FIELDS, .hooks_chain = $(setlist_shown text "$CHAIN_WRITE")"
CFG_FIELDS="${CFG_FIELDS#, }"
CFG_REMEDY="re-run this script once jq works, which writes them all, or record every one of these by hand: ${CFG_FIELDS:-none}"
if ! jq --arg v "$V_WRITE" --argjson g "$GATES_WRITE" --arg ab "$AUDIT_BASELINE_WRITE" --arg hc "$CHAIN_WRITE" --argjson sw "$SCANS_WRITE" 'if ($v != "") then .plugin = ((.plugin // {}) + {version: $v}) else . end | if ($g == 1 and .gates == null) then .gates = {commit: "", close: (.gate_command // ""), push: (.gate_command // "")} else . end | if ($ab != "") then .audit = ((.audit // {}) +
 {baseline: $ab}) else . end | if ($hc != "") then .hooks_chain = $hc else . end
    | if ($sw == 1 and .scans == null) then .scans = {emdash: true} else . end' "$SDD" > "$TMP"; then
  rm -f "$TMP"
  die "the hooks were refreshed but recording the plugin version in $SDD_SHOWN failed; $CFG_REMEDY. Do this before closing"
fi
# THE OUTPUT IS VALIDATED BEFORE IT REPLACES THE CONFIG, not only the jq
# status. A jq healthy at the top of this run can die between there and
# here, and a jq that exits 0 having written nothing would produce an EMPTY
# temp file that the mv below would make the instance config. The write must
# be one JSON object carrying the version it claims to record, or the old
# file stays and the refusal names the state.
if ! [[ -s "$TMP" ]] \
   || ! jq -e -s --arg v "$V_WRITE" --argjson g "$GATES_WRITE" --arg ab "$AUDIT_BASELINE_WRITE" --arg hc "$CHAIN_WRITE" --argjson sw "$SCANS_WRITE" 'length == 1 and (.[0] | type == "object") and ($v == "" or .[0].plugin.version == $v) and ($g == 0 or ((.[0].gates | type) == "object" and all(.[0].gates.commit, .[0].gates.close, .[0].gates.push; type == "string"))) and ($ab == "" or
 (.[0].audit.baseline == $ab)) and ($hc == "" or (.[0].hooks_chain == $hc))
      and ($sw == 0 or .[0].scans.emdash == true)' "$TMP" >/dev/null 2>&1; then
  rm -f "$TMP"
  die "the hooks were refreshed but the rewritten $SDD_SHOWN did not read back as one JSON object recording plugin $PLUGIN_VERSION, so the old file is left in place untouched (jq exited 0 and wrote nothing, or wrote something else). Check 'jq --version', then $CFG_REMEDY. Do this before closing"
fi
# The version is only recorded if the file really moved. A failed mv here would
# leave the OLD sdd.json in place while the summary below announces the new
# version.
mv "$TMP" "$SDD" \
  || { rm -f "$TMP"; die "the hooks and the git-hook boundary were delivered, but writing the recorded plugin version to $SDD_SHOWN failed: $CFG_REMEDY."; }

[[ "$SCANS_WRITE" -eq 1 ]] && printf 'refresh-instance.sh: wrote "scans": {"emdash": true} to %s, so the em-dash scan this instance had stays on; commit it with the migration, since a branch reads its own copy.\n' "$SDD_SHOWN"
[[ "$GATES_WRITE" -eq 1 ]] && printf 'refresh-instance.sh: wrote the gates block to %s (commit empty; close and push the single gate_command), the shape the hooks already read for an absent block.\n' "$SDD_SHOWN"
[[ -n "$AUDIT_BASELINE_WRITE" ]] && printf 'refresh-instance.sh: recorded audit.baseline %s in %s, so the trunk audit judges this history from the commit this instance was first governed at rather than from the stamp.\n' "$AUDIT_BASELINE_WRITE" "$SDD_SHOWN"
SUM="refresh-instance.sh: refreshed the four stamped hooks and the stamped skill and agent files"
if [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  [[ -n "$SET_FOREIGN" ]] || SUM="$SUM, delivered the hook set (.githooks/ and the audit and forge check in .claude/hooks/)"
  printf '%s%s; core.hooksPath and merge.ff were NOT touched (see above).\n' "$SUM" "${V_WRITE:+, and recorded plugin $V_WRITE in $SDD_SHOWN}"
else
  printf '%s, delivered the git-hook boundary (.githooks/ plus core.hooksPath and merge.ff)%s\n' "$SUM" "${V_WRITE:+, and recorded plugin $V_WRITE in $SDD_SHOWN}"
  if [[ "$CHAIN_MODE" -eq 1 && -n "$CHAIN_KEPT" ]]; then printf 'refresh-instance.sh: KEPT the recorded "hooks_chain" (%s) in .claude/sdd.json, not rewritten to the layer this clone ran from (%s): a recorded chain is the team\047s, and each Setlist git hook runs the recorded layer after its own verdict%s. Change it by hand if this clone is right.\n' "$(setlist_shown path "$CHAIN_KEPT")" "$FOREIGN_HOOKSPATH_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}"
  elif [[ "$CHAIN_MODE" -eq 1 ]]; then printf 'refresh-instance.sh: CHAINED the hook layer that ran from %s (foreign: %s): it is recorded as "hooks_chain" in .claude/sdd.json, and each Setlist git hook runs its hook of the same name after its own verdict%s. '\
'Commit .claude/sdd.json%s with the migration.\n' "$FOREIGN_HOOKSPATH_SHOWN" "$FOREIGN_HOOK_NAMES_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}" "${CHAIN_NAMES:+ and those .githooks files}"; fi
fi
if [[ -n "$V_NOT" ]]; then
  # Printed under the byte locale, assigned for the call and restored.
  __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
  # With the two versions equal there is no contrast to draw, so the sentence names the files only.
  if [[ "${RECORDED:-}" == "$PLUGIN_VERSION" ]]; then
    slh_line_next ".claude/sdd.json KEPT the version it records (%n): %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Next: put this plugin's copies of those files in place (the notes above say how), then run /setlist:upgrade again." "$RECORDED" "$V_NOT"
  else
    slh_line_next ".claude/sdd.json KEPT the version it records (%n), not plugin %n: %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Next: put this plugin's copies of those files in place (the notes above say how), then run /setlist:upgrade again." "${RECORDED:-none}" "$PLUGIN_VERSION" "$V_NOT"
  fi
  if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
  printf 'refresh-instance.sh [SLH-VERSION-UNRECORDED]: %s\nNext: %s\n' "$SLH_LINE" "$SLH_NEXT" >&2
fi
printf 'Hooks load at session start, so the refreshed gates bind from the NEXT session onward.\n'

# An INCOMPLETE refresh must not read as a finished one. The hook bytes are
# current and the version is recorded, but if the wiring above is stale then
# part of what this version promises is not in force, and the operator has to
# know that from the exit status, not from reading past a success line.
[[ "$LINKED_ARMED" -eq 0 ]] || GITHOOKS_SKIP_NOTE=""
if [[ -n "$WIRING_GAPS" || -n "$GITHOOKS_SKIP_NOTE" || -n "$V_NOT" ]]; then
  [[ -n "$WIRING_GAPS" ]] && printf '\nINCOMPLETE: the hooks are current but .claude/settings.json still needs the edit(s) named above.\n' >&2 \
    && printf 'Make them by hand (the file carries your own settings, so this script will not rewrite it), then re-run to confirm.\n' >&2
  [[ -n "$GITHOOKS_SKIP_NOTE" ]] && printf '\nINCOMPLETE: the git-hook boundary is NOT in force here (see the NOT ARMED note above).\n' >&2
  exit 3
fi
