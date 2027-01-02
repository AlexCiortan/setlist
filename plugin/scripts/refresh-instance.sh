#!/usr/bin/env bash

set -u
unset SETLIST_DELIVER_OWN

__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "refresh-instance.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "refresh-instance.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 1
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Refusing to continue." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:upgrade again."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
declare -f hooks_layer_is_ours >/dev/null \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to run with the displacement guard absent." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:upgrade again."

APPLY=no
GROW=no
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
        [[ $# -ge 3 ]] || die "[ST-USAGE] $1 needs a value, followed by the directory" "run the command again with a value after $1 and the directory last, for example --observe --role src ."
        case "$1" in
          --merges) OBS_MERGES="$2" ;;
          --trunk)  [[ "$REPORT_MODE" == "observe" ]] || die "[ST-USAGE] --trunk is --observe's: --delta reads the trunk the instance records" "run --delta again without --trunk."; OBS_TRUNK="$2" ;;
          --role)   [[ "$REPORT_MODE" == "observe" ]] || die "[ST-USAGE] --role is --observe's: --delta reads the roles the instance records" "run --delta again without --role."; OBS_ROLES[${#OBS_ROLES[@]}]="$2" ;;
        esac
        shift 2 ;;
      *) die "[ST-USAGE] --$REPORT_MODE: unknown argument '$(setlist_shown path "$1")'" "run the command again in the shape --observe [--merges N] [--trunk <name>] --role <path>... <repo>, or --delta [--merges N] <instance-dir>." ;;
    esac
  done
  [[ "$OBS_MERGES" =~ ^[1-9][0-9]*$ ]] || die "[ST-USAGE] --merges takes a positive whole number of merges; got '$(setlist_shown path "$OBS_MERGES")'" "run the command again with a positive whole number after --merges, for example --merges 50."
else
  while [[ "${1:-}" == "--apply" || "${1:-}" == "--grow" ]]; do
    if [[ "$1" == "--apply" ]]; then [[ "$APPLY" == no ]] || die "[ST-USAGE] --apply is given twice" "run the command again with --apply once."; APPLY=yes
    else [[ "$GROW" == no ]] || die "[ST-USAGE] --grow is given twice" "run the command again with --grow once."; GROW=yes; fi
    shift
  done
fi
[[ $# -eq 1 ]] || die "[ST-USAGE] usage: refresh-instance.sh [--apply] [--grow] <instance-dir>, or --observe [--merges N] [--trunk <name>] --role <path>... <repo>, or --delta [--merges N] <instance-dir>" "run /setlist-sdd:upgrade, which calls this script with the instance directory."
INSTANCE="$1"
[[ -d "$INSTANCE" ]] || die "[ST-ARG-NOT-FOUND] not a directory: $(setlist_shown path "$INSTANCE")" "run the command again with the instance's directory."

[[ -f "$SCRIPT_DIR/private-copy.sh" ]] \
  || die "[ST-PLUGIN-TREE-INCOMPLETE] scripts/private-copy.sh is missing, so the private copy the audit reads cannot be made. Nothing was written." "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:upgrade again."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/private-copy.sh"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOKS="$ROOT/templates/hooks"
[[ -d "$HOOKS" ]] || die "[ST-PLUGIN-TREE-INCOMPLETE] templates/hooks/ not found at the plugin root ($ROOT)" "reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:upgrade again."

PLUGIN_VERSION="$(bash "$SCRIPT_DIR/plugin-version.sh" "$ROOT")" \
  || die "[ST-VERSION-UNREADABLE] refusing to refresh: this plugin's own version is undeterminable, so the direction of the move cannot be established" "do what the Next line of the message above names, then run /setlist-sdd:upgrade again."

OBS_DIR=""
OBS_CLONE=""
OBS_AUDIT_OUT=""
OBS_AUDIT_RC=0
obs_cleanup() { [[ -z "$OBS_DIR" ]] || rm -rf "$OBS_DIR"; }
rf_subject() { git -C "$1" log --no-show-signature --no-color -1 --format=%s "$2" 2>/dev/null || printf '(git could not read its subject)'; } # fail-open-ok: a report line, named
obs_text() { # obs_text <text> -> one line, cut at 160 characters: the text bound of the family, C1 and bidi controls gone too
  slh_bound text "$1" | LC_ALL=C cut -c1-160
}
rf_role_norm() { # rf_role_norm <role> -> RF_ROLE_NORMED: the reading of slh_role_norm_v in the hook library, which this
  local rp="$1" ds=// s=/
  while [ "${rp#./}" != "$rp" ]; do rp="${rp#./}"; done
  while [ "${rp#*//}" != "$rp" ]; do rp="${rp//$ds/$s}"; done
  rp="${rp#/}"; rp="${rp%/}"
  [ "$rp" = "." ] && rp=""
  RF_ROLE_NORMED="$rp"
}
obs_clone() { # obs_clone <repo> <trunk> -> sets OBS_CLONE, the clone at the trunk with nothing checked out (never in a subshell: the trap belongs to this shell)
  local c
  if [[ -z "$OBS_DIR" ]]; then
    OBS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/setlist-observe.XXXXXX")" || die "[ST-NO-TMPDIR] no private workspace for the clone. Nothing was written." "point TMPDIR at a writable directory, then run the command again."
    trap obs_cleanup EXIT
  fi
  c="$OBS_DIR/clone"
  private_copy -q --shared --no-checkout -b "$2" -- "$1" "$c" >/dev/null 2>&1 \
    || die "[ST-GIT-FAILED] could not make a private copy of the repository to read it (a shared copy with nothing checked out, at the trunk $(obs_text "$2"), failed). Nothing was written." "run git fsck in the repository to name the damaged object, then run the command again."
  OBS_CLONE="$c"
}
obs_range() { # obs_range <repo> <tip> -> "since merges commits": the parent of the Nth-newest first-parent merge, or the root
  local repo="$1" tip="refs/heads/$2" list nth since nm nc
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
    "$(git -C "$repo" rev-parse --short "refs/heads/$2")" "$(obs_text "$(git -C "$repo" log --no-show-signature --no-color -1 --format=%s "refs/heads/$2")")" "$root"
}
obs_meanings() { # obs_meanings <the rows obs_refusals prints> -> the same rows, "[CODE]" as "[CODE] what it means:"
  local o
  [[ -n "$1" ]] || return 0
  if o="$(LC_ALL=C awk -F'\t' '
    FILENAME != "-" { if (/^## Appendix D /) on = 1; if (on && match($0, /^- `[A-Z0-9-]+`: /)) g[substr($0, 4, RLENGTH - 6)] = substr($0, RLENGTH + 1); next }
    { print $1 "\t" $2 "\t" $3 ($3 == "[" $2 "]" && ($2 in g) ? " " g[$2] ":" : "") }' "$ROOT/setlist-operations.md" - <<< "$1" 2>/dev/null)" \
    && [[ -n "$o" && "$(grep -c '' <<< "$o")" -eq "$(grep -c '' <<< "$1")" ]]; then printf '%s\n' "$o"; else printf '%s\n' "$1"; fi
}
obs_refusals() { # obs_refusals <audit output> <range commits, short, one per line> -> "sha<TAB>key<TAB>shown" per refusal in range
  local out="$1" inrange="$2" line sha rest code
  while IFS= read -r line; do
    case "$line" in VIOLATION\ *) ;; *) continue ;; esac
    rest="${line#VIOLATION }"; sha="${rest%% *}"; rest="${rest#"$sha"}"; rest="${rest#"${rest%%[! ]*}"}"
    grep -qx -- "$sha" <<< "$inrange" || continue
    if [[ "$rest" =~ ^\[(SLH-[A-Z0-9-]+)\] ]]; then
      code="${BASH_REMATCH[1]}"
      printf '%s\t%s\t%s\n' "$sha" "$code" "[$code]"
    else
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
        printf '%s\t%s\t%s\n' "$sha" "$code" "[$code]"
      else
        printf '%s\t%s\t%s\n' "$sha" "$(awk '{ for (i = 1; i <= 6 && i <= NF; i++) printf "%s%s", (i > 1 ? " " : ""), $i }' <<< "$rest")" "$(obs_text "$rest")"
      fi
    fi
  done <<< "$out"
}
obs_audit() { # obs_audit <audit-script> <clone> [args] -> sets OBS_AUDIT_OUT and OBS_AUDIT_RC (never in a subshell)
  OBS_AUDIT_RC=0
  OBS_AUDIT_OUT="$(env -u CLAUDE_PLUGIN_ROOT bash "$1" "$2" "${@:3}" 2>&1)" || OBS_AUDIT_RC=$?
  if [[ "$OBS_AUDIT_RC" -le 1 ]] && ! grep -qE '^audited [0-9]+ commits on ' <<< "$OBS_AUDIT_OUT"; then
    OBS_AUDIT_OUT="${OBS_AUDIT_OUT:+$OBS_AUDIT_OUT
}the trunk audit ended at exit $OBS_AUDIT_RC without the line that counts what it audited, so it did not finish reading; a check that could not run has not passed."
    OBS_AUDIT_RC=2
  fi
}
OBS_HEADER='what the trunk audit WOULD refuse had this repository adopted Setlist at the start of the range (by commit; the code where the audit gives one, its own sentence where it does not):'

case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
if [[ "$REPORT_MODE" == "observe" ]]; then
  OBS_REPO="$INSTANCE"
  git -C "$OBS_REPO" rev-parse --git-dir >/dev/null 2>&1 || die "[ST-NOT-A-REPO] --observe: $(obs_text "$OBS_REPO") is not a git repository, so there is no history to read. Nothing was written." "run --observe again with the repository's directory as its last argument."
  [[ "$(git -C "$OBS_REPO" rev-parse --is-shallow-repository 2>/dev/null)" != "true" ]] \
    || die "[SLH-SHALLOW-CLONE] --observe: this is a shallow clone, so the merges in the range may not be here to read. Nothing was written." "run git fetch --unshallow here, then run --observe again."
  command -v jq >/dev/null 2>&1 && [[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" == "x" ]] \
    || die "[ST-NO-JQ] --observe: jq is missing or not working here, and the audit reads its configuration with it. Nothing was written." "install or reinstall jq (jq --version names the failure), then run --observe again."
  if [[ -z "$OBS_TRUNK" ]]; then
    OBS_TRUNK="$(git -C "$OBS_REPO" symbolic-ref HEAD 2>/dev/null || true)" # fail-open-ok: an empty trunk is refused on the next line
    OBS_TRUNK="${OBS_TRUNK#refs/heads/}"
  fi
  [[ -n "$OBS_TRUNK" ]] && git -C "$OBS_REPO" rev-parse --verify --quiet "refs/heads/$OBS_TRUNK^{commit}" >/dev/null 2>&1 \
    || die "[SLH-TRUNK-NOT-A-BRANCH] --observe: the trunk $(obs_text "${OBS_TRUNK:-(none: HEAD is detached)}") is not a local branch here. Nothing was written." "run --observe again with --trunk <the branch this project merges onto>."
  [[ "${#OBS_ROLES[@]}" -gt 0 ]] \
    || die "[ST-USAGE] --observe: no --role given. The audit judges the commits that touch a role path (where the feature code lives: src, lib, app ...), so it needs at least one. Nothing was written." "run --observe again with --role <path> for each directory your feature code lives in."
  for r in "${OBS_ROLES[@]}"; do
    case "$r" in ''|/*|*..*|.) die "[ST-USAGE] --observe: the role path $(obs_text "$r") is not a clean path relative to the repository root. Nothing was written." "run --observe again with each --role a path relative to the repository root, for example --role src." ;; esac
  done
  obs_clone "$OBS_REPO" "$OBS_TRUNK"; OBS_C="$OBS_CLONE"
  mkdir -p "$OBS_C/.claude"
  jq -n --arg trunk "$OBS_TRUNK" --arg version "$PLUGIN_VERSION" '{trunk: $trunk, roles: {src: $ARGS.positional}, plugin: {version: $version}}' --args "${OBS_ROLES[@]}" > "$OBS_C/.claude/sdd.json" \
    || die "[ST-WRITE-FAILED] --observe: could not write the configuration into the private clone. Nothing was written in the repository." "point TMPDIR at a writable directory with free space, then run --observe again."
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
  OBS_INRANGE="$(git -C "$OBS_C" log --no-show-signature --no-color --first-parent --format=%h "$OBS_SINCE..refs/heads/$OBS_TRUNK")"
  OBS_LIST="$(obs_meanings "$(obs_refusals "$OBS_OUT" "$OBS_INRANGE")")"
  printf '%s\n' "$OBS_HEADER"
  if [[ -z "$OBS_LIST" ]]; then
    printf '  none\n'
  else
    printf '%s\n' "$OBS_LIST" | while IFS="$(printf '\t')" read -r sha _ shown; do
      printf '  %s %s  %s\n' "$sha" "$shown" "$(obs_text "$(rf_subject "$OBS_C" "$sha")")"
    done
  fi
  printf '%s\n' "$OBS_OUT" | grep -E '^audited ' | sed 's/^/the audit: /'
  printf 'This is a report: nothing above was refused, and exit 0 says the read completed. To adopt, run /setlist-sdd:retrofit here: it installs the hooks that would refuse these.\n'
  if grep -qE $'\t\\[[A-Z0-9-]+\\]$' <<< "$OBS_LIST"; then
    printf 'Where a code stands with only the subject of its commit after it, the setlist-operations.md of this plugin has no line for the code, or the line could not be read.\n'
  fi
  exit 0
fi

SDD="$INSTANCE/.claude/sdd.json"
SDD_SHOWN=".claude/sdd.json"
[[ -f "$SDD" ]] || die "[ST-NOT-AN-INSTANCE] refusing to refresh: no .claude/sdd.json at $(setlist_shown path "$INSTANCE"), so this is not a framework instance (or its config is missing)" "run /setlist-sdd:upgrade from the instance's root, the directory that carries .claude/sdd.json."

command -v jq >/dev/null 2>&1 \
  || die "[ST-NO-JQ] refusing to refresh: jq is not installed, so the version recorded in .claude/sdd.json cannot be read and a downgrade would be indistinguishable from an upgrade." "install jq, then run /setlist-sdd:upgrade again."

[[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" == "x" ]] \
  || die "[ST-NO-JQ] refusing to refresh: jq is installed but does not work here (run on a one-key document it did not print the value back: it exited nonzero, or exited 0 and printed nothing), so the version recorded in .claude/sdd.json cannot be read and a downgrade would be indistinguishable from an upgrade. \
A broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. Nothing was written." "run jq --version to see the failure, then reinstall jq."

setlist_git_works || die "[ST-TOOL-MISSING] git is missing or not working here: it named no id for an empty input." "run git --version to see the failure, install or reinstall git, then run the same command again."

RF_GROW_WORD=""; [[ "$GROW" == no ]] || RF_GROW_WORD=" grow" # a stopped grow is run again as a grow
RF_NOTE_READ=""; SETLIST_RUN_OURS=0
if [[ "$APPLY" == yes ]]; then
  trap '__rc=$?; trap "" INT TERM HUP; setlist_run_drop refresh-instance.sh "$INSTANCE"; [[ "$__rc" -ne 0 ]] || __rc=1; exit "$__rc"' EXIT
  trap 'trap "" INT TERM HUP; exit 130' INT; trap 'trap "" INT TERM HUP; exit 143' TERM; trap 'trap "" INT TERM HUP; exit 129' HUP
  setlist_run_claim refresh-instance.sh "$INSTANCE" "upgrade$RF_GROW_WORD" "" || exit 1
  RF_NOTE_READ=1
else
  setlist_probe_left refresh-instance.sh "$INSTANCE" report
  if setlist_run_parse "$INSTANCE/$SETLIST_RUN_NOTE"; then
    __rc=0; setlist_run_state "$INSTANCE/$SETLIST_RUN_NOTE" || __rc=$?
    [[ "$__rc" -eq 1 ]] || { RF_NOTE_READ=1; slh_say 1 refresh-instance.sh "a run of /setlist-sdd:%t is under way here, or may be (process %t on host %t), so what is read below may change under it: run this report again once it has ended." "$SETLIST_RUN_CMD" "$SETLIST_RUN_PID" "$SETLIST_RUN_HOST"; }
    [[ "$__rc" -ne 2 || "$SETLIST_RUN_AGE" -ge 0 ]] || slh_say 1 refresh-instance.sh "its note is dated ahead of the clock here, so its age does not tell: where you know that run was stopped, give the note an old date, as the user who owns it (touch -t 200001010000 .claude/setlist-run.json), and run this report again."
  fi
fi

jq -e . "$SDD" >/dev/null 2>&1 \
  || die "[ST-CONFIG-UNREADABLE] refusing to refresh: $SDD_SHOWN does not parse as JSON, so the recorded plugin version cannot be read." "run jq . .claude/sdd.json to find the syntax error, fix it, then run /setlist-sdd:upgrade again."

rf_unread() { die "[ST-CONFIG-UNREADABLE] refusing to refresh: jq did not answer for $1, so what this run would overwrite or switch off is unknown. Nothing was written." "run jq . .claude/sdd.json and jq . .claude/stamp-record.json to see which fails, then run /setlist-sdd:upgrade again."; }
if ! RECORDED="$(jq -rs '(.[] | if has("plugin") and ((.plugin | type) != "object") then error("plugin-not-object") else (.plugin.version // empty) end), "@end@"' "$SDD" 2>/dev/null)"; then
  die "[ST-CONFIG-UNREADABLE] refusing to refresh: .claude/sdd.json has a .plugin field that is not an object, so the version this instance records cannot be read and a downgrade would be indistinguishable from an upgrade. A check that could not run has not passed. Nothing was written." "set \"plugin\" in .claude/sdd.json to an object such as {\"version\": \"<the version this instance was stamped with>\"}, then run /setlist-sdd:upgrade again."
fi

[[ "$RECORDED" == *@end@ ]] || rf_unread "the plugin version .claude/sdd.json records"
RECORDED="$(printf '%s' "${RECORDED%@end@}")"


if [[ -z "$RECORDED" ]]; then
  DIRECTION=forward
  FROM="none recorded (stamped before the plugin version was recorded)"
else
  FROM="$RECORDED"
  # fail-open-ok: an empty CMP is handled by the *) branch below, which
  CMP="$(bash "$SCRIPT_DIR/plugin-version.sh" --compare "$PLUGIN_VERSION" "$RECORDED" 2>/dev/null || true)"
  case "$CMP" in
    newer) DIRECTION=forward ;;
    same)  DIRECTION=same ;;
    older)
      die "[ST-REFRESH-BACKWARDS] refusing to refresh: this would move the instance BACKWARDS. The instance records plugin $(setlist_shown text "$RECORDED"); this plugin tree is $PLUGIN_VERSION. Refreshing would reinstall the older enforcement files over the newer ones and report success. If the older plugin is the one you want, say so deliberately by editing .plugin.version in $SDD_SHOWN first." "update the Setlist plugin the way it was installed (the README's Install section has the commands), restart the session, then run /setlist-sdd:upgrade again."
      ;;
    *)
      __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
      slh_line "%t" "$RECORDED"
      if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
      die "[ST-VERSION-UNREADABLE] refusing to refresh: $SDD_SHOWN records a plugin version this script cannot read ('$SLH_LINE'), so the direction of the move cannot be established." "set \"plugin.version\" in .claude/sdd.json to the version this instance was stamped with, for example \"2.19.0\", then run /setlist-sdd:upgrade again."
      ;;
  esac
fi

PROFILE_NOW="$(setlist_profile "$SDD")" \
  || die "[ST-PROFILE-UNKNOWN] refusing to refresh: .claude/sdd.json records \"profile\" as $PROFILE_NOW, which this plugin does not know (it knows solo and forge; absent is the full set of files). Nothing was written." "set \"profile\" in .claude/sdd.json back to the value the instance was stamped with (git log -p -- .claude/sdd.json shows it): \"forge\" for the forge check alone, which arms nothing, or \"solo\"; or remove the key for the full set, which arms the git hooks; then run /setlist-sdd:upgrade again."
PROFILE="$PROFILE_NOW"
[[ "$GROW" == no ]] || PROFILE="$(setlist_profile_grown "$PROFILE_NOW")"
PROFILE_WRITE=""
if [[ "$PROFILE" != "$PROFILE_NOW" ]]; then
  if [[ "$PROFILE" == full ]]; then PROFILE_WRITE="-"; else PROFILE_WRITE="$PROFILE"; fi
fi


SKEW_OUT="$(bash "$SCRIPT_DIR/plugin-skew.sh" "$ROOT" 2>&1)"
SKEW_RC=$?
if [[ "$SKEW_RC" -eq 1 && "$APPLY" == "yes" ]]; then
  slh_say_items 2 "" "$SKEW_OUT"
  die "[ST-SESSION-STALE] refusing to refresh: this session is not bound to the newest plugin tree present in the cache, so it would install the older hook bytes and report an upgrade." "restart the Claude Code session, then run /setlist-sdd:upgrade again."
fi

FG_REC_FORGE=0
RF_R=0; setlist_rec_forge "$INSTANCE/.claude/stamp-record.json" || RF_R=$?
[[ "$RF_R" -ne 2 ]] || rf_unread "the mode .claude/stamp-record.json records"
[[ "$RF_R" -ne 0 ]] || FG_REC_FORGE=1
if [[ "$PROFILE_NOW" != forge && "$FG_REC_FORGE" -eq 1 ]]; then
  die "[ST-FORGE-RECORD-KEPT] refusing to refresh: .claude/stamp-record.json records the forge check alone and .claude/sdd.json the $PROFILE_NOW set, so a refresh would leave that record over a larger set. Nothing was written." "in one commit take .claude/stamp-record.json out (git rm .claude/stamp-record.json): it is the forge add's, and this instance no longer reads as the forge check alone. Then run /setlist-sdd:upgrade again."
fi

RF_PROVED=""; RF_STOOD=""; RF_OWN=""; RF_PAIRS=()
rf_prove_read() { # rf_prove_read <path>:<file>...: what rf_prove asks of git for all of them, in two calls
  local e; local -a r=() f=()
  for e in "$@"; do r+=("${e%%:*}"); f+=("$INSTANCE/${e%%:*}" "${e#*:}"); done
  setlist_heads_read "$INSTANCE" "${r[@]}"; setlist_blobs_read "${f[@]}"
}
rf_prove() { # rf_prove <path> <the file of this plugin>: adds <path> to the list it belongs to, or to neither
  local b
  RF_PAIRS+=("$1:$2")
  [[ -f "$2" && -f "$INSTANCE/$1" ]] && b="$(setlist_blob_of "$INSTANCE/$1")" && setlist_delivered_bytes "$INSTANCE" "$1" "$2" || return 0
  if cmp -s "$2" "$INSTANCE/$1"; then RF_STOOD="$RF_STOOD$1"$'\n'; else RF_PROVED="$RF_PROVED$1"$'\n'; RF_OWN="$RF_OWN$1"$'\t'"$b"$'\n'; fi
}
rf_yours() { # rf_yours <prefix> <suffix> <names> -> those of <names> whose path is not proved, each after a blank
  local n; for n in $3; do rf_proved "$1$n$2" || printf ' %s' "$n"; done
}
RF_CFG_BLOB=""
rf_bytes_read() { RF_B="$(setlist_blob_of "$INSTANCE/$1")" && [[ -n "$RF_B" ]] || die "[ST-GIT-FAILED] git named no blob for $(setlist_shown path "$1"), so whether it still holds the bytes .claude/stamp-record.json names is not known. Nothing was written." "run git hash-object $(setlist_shown path "$1") here to see the error, then run /setlist-sdd:upgrade again."; }
rf_src_of() { # rf_src_of <path> -> RF_S, the file of this plugin for it
  local e; RF_S=""
  for e in "${RF_PAIRS[@]}"; do [[ "${e%%:*}" != "$1" ]] || RF_S="${e#*:}"; done
  [[ "$1" != .github/CODEOWNERS ]] || RF_S="$CO_SRC"
  RF_S="${RF_S:-$ROOT/templates/git-hooks/setlist-chain-passthrough}"
}
rf_blobs_read() { # rf_blobs_read <path>...: the blobs of those files and of the files of this plugin for them, in one call
  local p; local -a f=()
  for p in "$@"; do [[ -n "$p" ]] || continue; rf_src_of "$p"; f+=("$INSTANCE/$p" "$RF_S"); done
  [[ "${#f[@]}" -eq 0 ]] || setlist_blobs_read "${f[@]}"
}
rf_wrote_blob() {
  local b d
  case "$1" in
    .claude/sdd.json) b="$RF_CFG_BLOB" ;;
    *) rf_src_of "$1"; b="$(setlist_blob_of "$RF_S")" || return 2 ;;
  esac
  d="$(setlist_blob_of "$INSTANCE/$1")" && [[ -n "$d" && -n "$b" ]] || return 2
  [[ "$d" == "$b" ]] || return 1
  printf '%s' "$b"
}
rf_cfg_recorded() {
  local h r; h="$(git hash-object --no-filters -- "$SDD" 2>/dev/null)" \
    && r="$(jq -r '.files[".claude/sdd.json"] // "none"' "$INSTANCE/.claude/stamp-record.json" 2>/dev/null)" && [[ -n "$h" && -n "$r" ]] || return 2
  [[ "$h" == "$r" ]]
}
rf_late() {
  local h
  [[ -f "$INSTANCE/$1" && ! -L "$INSTANCE/$1" ]] || return 1
  if [[ "$1" == .claude/sdd.json ]]; then
    local c=0 l; l="$(setlist_head_line "$INSTANCE" "$1")" && l="${l#* blob }" && [[ "${l%%$'\t'*}" == "$2" ]] && c=1
    [[ -n "$2" ]] && h="$(git -C "$INSTANCE" cat-file blob "$2" 2>/dev/null)" || return 1
    jq -e -n --argjson o "$h" --argjson c "$c" --slurpfile n "$SDD" 'def k: del(.plugin.version, .profile) | if .plugin == {} then del(.plugin) else . end;
      ($n[0] | type) == "object" and ($o | type) == "object"
      and ((reduce (if $c == 1 then "gates", "scans", "hooks_chain", "audit" else "audit" end) as $x ($n[0]; if ($o | has($x)) then . else del(.[$x]) end)
        | if (.audit | type) == "object" and ($o.audit | type) == "object" and ($o.audit | has("baseline") | not) then .audit |= del(.baseline) else . end
        | k) == ($o | k))' >/dev/null 2>&1
    return
  fi
  h="$(setlist_head_line "$INSTANCE" "$1")" || return 1
  h="${h#* blob }"; h="${h%%$'\t'*}"
  [[ "$h" == "$2" ]] || return 1
  rf_src_of "$1"; cmp -s "$RF_S" "$INSTANCE/$1"
}
rf_probe_rec() { local h; h="$(setlist_replace_probe "$INSTANCE" .claude/stamp-record.json)"; [[ -z "$h" ]] || { setlist_preflight_refusal refresh-instance.sh "nothing has been changed." "run /setlist-sdd:upgrade$RF_GROW_WORD again" "$h"$'\n'; exit 1; }; }
rf_note_read() { [[ -n "$RF_NOTE_READ" ]] || { setlist_run_read refresh-instance.sh "$INSTANCE" "upgrade$RF_GROW_WORD" "" || exit 1; RF_NOTE_READ=1; }; }
rf_ours() { [[ "$SETLIST_RUN_OURS" -eq 1 && $'\n'"$SETLIST_RUN_ABSENT" == *$'\n'"$1"$'\n'* ]]; }
rf_left() {
  local at="$INSTANCE/.githooks/$1"
  [[ -e "$at" || -L "$at" ]] && ! { rf_ours ".githooks/$1" && [[ -f "$at" && ! -L "$at" ]] && cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$at"; }
}
rf_note() {
  local p a=""
  rf_note_read
  [[ "$SETLIST_RUN_OURS" -eq 0 ]] || setlist_run_strays refresh-instance.sh "$INSTANCE" "$SETLIST_RUN_PIDS" "$@" .claude/sdd.json .claude/stamp-record.json .github/CODEOWNERS .github/workflows/setlist-forge-check.yml
  for p in "$@"; do case "$p" in .githooks/*) { [[ -e "$INSTANCE/$p" || -L "$INSTANCE/$p" ]] && ! rf_ours "$p"; } || a="$a$p"$'\n' ;; esac; done
  setlist_run_put refresh-instance.sh "$INSTANCE" "upgrade$RF_GROW_WORD" "" "" "$a" "" || exit 1
  trap - EXIT INT TERM HUP
}
rf_note_done() { setlist_run_done refresh-instance.sh "$INSTANCE" || exit 1; }
rf_cfg_unread() { die "[ST-CONFIG-UNREADABLE] git or jq did not read whether $SDD_SHOWN still holds the bytes .claude/stamp-record.json names, so the config and the record are left as they were.$1" "run git hash-object .claude/sdd.json and jq . .claude/stamp-record.json to see which fails, then run /setlist-sdd:upgrade again."; }
rf_dangling() { printf 'is a link to nothing, so no workflow runs the check; it is left as it is. Remove the link (rm .github/workflows/setlist-forge-check.yml), then run /setlist-sdd:upgrade again, which delivers the workflow\n'; }
rf_late_workflow() { printf 'refresh-instance.sh: .github/workflows/setlist-forge-check.yml changed while this ran; it is wiring and is left as it is.\n'; }
rf_proved() { [[ $'\n'"$RF_PROVED" == *$'\n'"$1"$'\n'* ]]; }
setlist_released_read "$SCRIPT_DIR/setlist-released-blobs.txt"
[[ "$SETLIST_REL_STATE" == read ]] || slh_say 2 refresh-instance.sh "[ST-PLUGIN-TREE-INCOMPLETE] the list of released bytes beside this script, scripts/setlist-released-blobs.txt, could not be read whole, so a file that differs from this plugin is read as yours: its backup is kept, and a workflow that differs is left as it is. Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run /setlist-sdd:upgrade again."

rf_strays() { # rf_strays report|apply
  local k r
  while IFS='|' read -r k r; do
    case "$1:$k" in
      apply:own) rm -f -- "$INSTANCE/$r"; printf 'refresh-instance.sh: removed what a stopped refresh left beside its files: %s\n' "$(setlist_shown path "$r")" ;;
      report:own) printf '  left beside its files by a refresh that was stopped, would be removed: %s\n' "$(setlist_shown path "$r")" ;;
      *:other) printf '  named as a copy a stopped refresh leaves, but not bytes Setlist delivers there, so left for you to read and delete: %s\n' "$(setlist_shown path "$r")" ;;
    esac
  done <<< "$(setlist_strays "$INSTANCE" "${RF_PAIRS[@]}")"
  for r in "$INSTANCE"/.claude/sdd.json.refresh.* "$INSTANCE"/.claude/stamp-record.json.refresh.*; do
    [[ -f "$r" && ! -L "$r" && "${r##*/}" =~ ^(sdd|stamp-record)\.json\.refresh\.[0-9]+(\.n)?$ ]] || continue
    if [[ "$1" == report ]]; then printf '  left by a refresh that was stopped, a temporary copy nothing reads, yours to delete: %s\n' "$(setlist_shown path "${r#"$INSTANCE"/}")"
    else printf 'refresh-instance.sh: a refresh that was stopped left a temporary copy nothing reads, yours to delete: %s\n' "$(setlist_shown path "${r#"$INSTANCE"/}")"; fi
  done
}
uncommitted_note() {
  local i=0 n=0 p pre="" e s names="" over=""
  git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  if ! { pre="$(git -C "$INSTANCE" rev-parse --show-prefix 2>/dev/null)" \
         && GIT_OPTIONAL_LOCKS=0 slh_git_z "$INSTANCE" status --porcelain -z --untracked-files=normal -- .; }; then
    printf 'uncommitted work: git status could not be read here, so whether this instance has work not committed is unknown. Commit or stash it first, so the upgrade is a commit of its own.\n'
    return 0
  fi
  while [[ "$i" -lt "${#SLH_Z[@]}" ]]; do
    e="${SLH_Z[$i]}"; i=$((i + 1)); [[ -n "$e" ]] || continue
    case "${e:0:2}" in *[RC]*) i=$((i + 1)) ;; esac # a rename or a copy carries its old name in the next field
    p="${e:3}"; case "${p#"$pre"}" in "$SETLIST_RUN_NOTE"|"$SETLIST_RUN_NOTE".new.*) continue ;; esac # the claim of this run
    n=$((n + 1))
    if [[ -n "$pre" && "$pre" == "$p"* ]]; then p=./; else p="${p#"$pre"}"; fi # no file of the instance is tracked
    [[ "$n" -gt 10 ]] || names="$names, $(setlist_shown path "$p")"; [[ "$p" != ./ ]] || names="$names (the whole instance)"
    for e in "${RF_PAIRS[@]}" ".claude/sdd.json:" ".claude/stamp-record.json:"; do
      s="${e%%:*}" # a directory no file of which is tracked is one name, ending in a slash
      [[ "$s" != .github/* && -f "$INSTANCE/$s" ]] && [[ "$s" == "$p" || "$p" == ./ || ( "$p" == */ && "$s" == "$p"* ) ]] || continue
      cmp -s "${e#*:}" "$INSTANCE/$s" || over="$over, $s"
    done
  done
  [[ "$n" -gt 0 ]] || return 0
  [[ "$n" -le 10 ]] || names="$names and $((n - 10)) more"
  if [[ "$n" -eq 1 ]]; then names="1 path here is not committed: ${names#, }"; else names="$n paths here are not committed: ${names#, }"; fi
  printf 'uncommitted work: %s. Commit or stash first, so the upgrade is a commit of its own.%s\n' "$(setlist_shown path "$names")" "$(setlist_shown path "${over:+ This refresh may write over: ${over#, }.}")"
}
record_gone() {
  local p=.claude/stamp-record.json c d from m w=", commit it" k
  local -a s=()
  [[ ! -e "$INSTANCE/$p" && ! -L "$INSTANCE/$p" ]] || return 0
  c="$(git -C "$INSTANCE" ls-tree HEAD -- "$p" 2>/dev/null)" || return 0
  if [[ -n "$c" ]]; then from=HEAD; c="the last commit still holds it"; w=""
  else
    c="$(git -C "$INSTANCE" log --no-show-signature --no-color -1 --diff-filter=D --format=%H HEAD -- "$p" 2>/dev/null)" || return 0
    [[ "$c" =~ ^[0-9a-f]{40}$ ]] && git -C "$INSTANCE" cat-file -e "$c:./.claude/sdd.json" 2>/dev/null || return 0
    from="${c:0:12}^"; c="commit ${c:0:12} deleted it"
  fi
  while IFS= read -r -d '' k; do [[ -z "$k" ]] || s+=("$k"); done < <(git -C "$INSTANCE" show "$from:./$p" 2>/dev/null | jq -j '.files | keys[] | (., "\u0000")' 2>/dev/null)
  [[ "${#s[@]}" -gt 0 ]] || return 0
  if [[ "$from" == HEAD ]]; then
    d="$(set -o pipefail; GIT_LITERAL_PATHSPECS=1 git -C "$INSTANCE" diff -z --name-only --diff-filter=D HEAD -- "${s[@]}" 2>/dev/null | tr -dc '\0' | wc -c)" || return 0
  else
    d="$(set -o pipefail; GIT_LITERAL_PATHSPECS=1 git -C "$INSTANCE" diff-tree -z --no-commit-id -r --name-only --diff-filter=D "${from%^}" -- "${s[@]}" 2>/dev/null | tr -dc '\0' | wc -c)" || return 0
  fi
  [[ "$d" -eq 0 ]] || return 0 # they went with it: a remove, not a hand
  m="$(git -C "$INSTANCE" show "$from:./$p" 2>/dev/null | jq -r 'select(.record == 1) | .mode' 2>/dev/null)" || return 0
  [[ -n "$m" ]] && [[ "$m" != forge || "$PROFILE_NOW" == forge ]] || return 0
  printf 'the stamp record: .claude/stamp-record.json is not here, and %s. Without it /setlist-sdd:remove takes only what the list of released bytes proves, and this refresh writes none in its place.\nNext: git checkout %s -- .claude/stamp-record.json%s, then run /setlist-sdd:upgrade again.\n' "$(slh_bound text "$c")" "$(slh_bound text "$from")" "$(slh_bound text "$w")"
}

if [[ "$PROFILE_NOW" == forge ]]; then
  if FG_MORE="$(setlist_forge_carries_more "$INSTANCE")"; then
    if [[ "$FG_MORE" == *"could not be read"* ]]; then
      die "[ST-PROFILE-FORGE-OVER-SET] refusing to refresh: .claude/sdd.json records \"profile\": \"forge\", the forge check alone, and $FG_MORE, so what this instance carries cannot be established. Nothing was written." "restore .claude/stamp-record.json as the add wrote it (git log -p -- .claude/stamp-record.json shows it), or, where git holds no copy of it, delete it, then run /setlist-sdd:upgrade again."
    fi
    if [[ "$FG_MORE" != *"stamp-record.json"* && "$FG_MORE" != *"core.hooksPath"* ]] \
       && jq -e '.mode == "forge"' "$INSTANCE/.claude/stamp-record.json" >/dev/null 2>&1; then
      die "[ST-PROFILE-FORGE-OVER-SET] refusing to refresh: .claude/sdd.json and .claude/stamp-record.json record the forge check alone, and $FG_MORE, unarmed, as a grow from the forge check that did not finish leaves it (or hooks this repository added after the forge check). Nothing was written." "take out what the earlier grow wrote (git status names it; git stash -u sets it aside), then run /setlist-sdd:retrofit with profile=solo on a branch of the trunk to grow it, or run /setlist-sdd:upgrade again to refresh the check alone."
    fi
    [[ "$FG_MORE" != *"spells its mode another way"* ]] \
      || die "[ST-PROFILE-FORGE-OVER-SET] refusing to refresh: .claude/sdd.json records \"profile\": \"forge\", and $FG_MORE, so nothing here can tell which set it names. Nothing was written." "set \"mode\" to \"forge\" in .claude/stamp-record.json, in those letters, as the add wrote it (git log -p -- .claude/stamp-record.json shows it), commit it, then run /setlist-sdd:upgrade again."
    [[ "$FG_MORE" != *"records a stamp that is not the forge check alone"* ]] \
      || die "[ST-PROFILE-FORGE-OVER-SET] refusing to refresh: .claude/sdd.json records \"profile\": \"forge\", the forge check alone, and this instance carries more than that set ($FG_MORE), so a refresh of the check alone would leave the rest at another version. Nothing was written." "the record names a set that is not the forge check alone: in one commit, remove \"profile\" from .claude/sdd.json where .github/CODEOWNERS is present, for the full set, or set it to \"solo\" where it is not, then run /setlist-sdd:upgrade again."
    FG_REC_STEP=""; [[ "$FG_REC_FORGE" -ne 1 ]] || FG_REC_STEP=", and take .claude/stamp-record.json out (git rm .claude/stamp-record.json), the forge add's record"
    die "[ST-PROFILE-FORGE-OVER-SET] refusing to refresh: .claude/sdd.json records \"profile\": \"forge\", the forge check alone, and this instance carries more than that set ($FG_MORE), so a refresh of the check alone would leave the rest at another version. Nothing was written." "take out what the reason above names, or, where this instance is meant to carry it, in one commit remove \"profile\" from .claude/sdd.json for the full set, or set it to \"solo\" for the solo set${FG_REC_STEP}, then run /setlist-sdd:upgrade again."
  fi
  if [[ "$GROW" == yes ]]; then
    die "[ST-GROW-FORGE] refusing to grow here: forge grows to solo by a stamp, not a refresh (it writes the session layer, the git hooks and the edition, merges .claude/sdd.json and records the audit frame). Nothing was written." "run /setlist-sdd:retrofit with profile=solo on a branch of the trunk: it grows the forge check to solo in one step (Part 8b). Commit the result, open the pull request and merge it before any other."
  fi
  setlist_hook_set_profile forge
  FW_SRC="$ROOT/templates/root/.github/workflows/setlist-forge-check.yml"; FW_DEST="$INSTANCE/.github/workflows/setlist-forge-check.yml"
  FG_NOT="$(setlist_hook_set_not_this "$ROOT" "$INSTANCE")"
  RF_ASK=(); for __r in "${SETLIST_HOOK_SET[@]}" ".github/workflows/setlist-forge-check.yml:templates/root/.github/workflows/setlist-forge-check.yml"; do RF_ASK+=("${__r%%:*}:$ROOT/${__r#*:}"); done
  rf_prove_read "${RF_ASK[@]}"
  for __r in "${RF_ASK[@]}"; do rf_prove "${__r%%:*}" "${__r#*:}"; done
  setlist_blobs_drop
  uncommitted_note
  printf 'the profile: forge (recorded in .claude/sdd.json): the forge check alone. Only what it carries is refreshed; no local hook is delivered and no git setting is written.\n'
  record_gone
  for __r in "${SETLIST_HOOK_SET[@]}"; do
    __d="${__r%%:*}"
    if [[ ! -f "$INSTANCE/$__d" ]]; then printf '  %s: missing, would be delivered\n' "$(setlist_shown path "$__d")"
    elif printf '%s\n' "$FG_NOT" | grep -qxF -- "$__d"; then printf '  %s: differs from this plugin, would be refreshed\n' "$(setlist_shown path "$__d")"
    else printf '  %s: current\n' "$(setlist_shown path "$__d")"; fi
  done
  FW_MISSING=0
  if [[ ! -e "$FW_DEST" && ! -L "$FW_DEST" ]]; then FW_MISSING=1; printf '  .github/workflows/setlist-forge-check.yml: missing, would be delivered\n'
  elif rf_proved .github/workflows/setlist-forge-check.yml; then FW_MISSING=1; printf '  .github/workflows/setlist-forge-check.yml: holds the bytes an older Setlist release delivered, changed by nobody; would be replaced, no backup needed\n'
  elif [[ ! -e "$FW_DEST" ]]; then printf '  .github/workflows/setlist-forge-check.yml: '; rf_dangling
  elif ! cmp -s "$FW_SRC" "$FW_DEST"; then printf '  .github/workflows/setlist-forge-check.yml: differs from this plugin; it is wiring and is left as it is\n'
  else printf '  .github/workflows/setlist-forge-check.yml: current\n'; fi
  if [[ "$APPLY" != yes ]]; then
    rf_strays report
    printf 'Re-run with --apply to refresh the forge check and record plugin %s in the instance.\n' "$(setlist_shown short "$PLUGIN_VERSION")"
    exit 0
  fi
  FG_WRITES=(.githooks/setlist-hook-lib.sh .claude/hooks/forge-check.sh .claude/sdd.json)
  [[ "$FW_MISSING" -eq 0 ]] || FG_WRITES+=(.github/workflows/setlist-forge-check.yml)
  PF_HITS="$(setlist_write_preflight "$INSTANCE" "${FG_WRITES[@]}")" || true # fail-open-ok: the hits are the answer, read on the next lines
  if ! printf '%s' "$PF_HITS" | grep -q '^link|'; then
    FG_UNSAFE="$(setlist_hook_set_unsafe "$INSTANCE")"
    [[ -z "$FG_UNSAFE" ]] || PF_HITS="${PF_HITS}hookset|$FG_UNSAFE"$'\n'
  fi
  if [[ -z "$PF_HITS" ]]; then
    FG_WRITES=(); while IFS= read -r __p; do FG_WRITES+=("$__p"); done <<< "$FG_NOT"
    [[ "$FW_MISSING" -eq 0 ]] || FG_WRITES+=(.github/workflows/setlist-forge-check.yml)
    [[ -z "$FG_NOT" && "$FW_MISSING" -eq 0 && "${RECORDED:-}" == "$PLUGIN_VERSION" ]] || FG_WRITES+=(.claude/sdd.json .claude/stamp-record.json)
    PF_HITS="$(setlist_replace_probe "$INSTANCE" "${FG_WRITES[@]}")"; [[ -z "$PF_HITS" ]] || PF_HITS="$PF_HITS"$'\n'
  fi
  if [[ -n "$PF_HITS" ]]; then
    setlist_preflight_refusal refresh-instance.sh "nothing was written." "run /setlist-sdd:upgrade again" "$PF_HITS"
    exit 1
  fi
  FG_REC_OWN=""; FG_LATE=""; FG_BK_WAS=$'\n'"$(for __p in .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh; do setlist_backups_of "$INSTANCE" "$__p"; done)"$'\n'
  if [[ "$FG_REC_FORGE" -eq 1 ]]; then
    rf_blobs_read .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh .github/workflows/setlist-forge-check.yml .claude/sdd.json
    for __p in .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh .github/workflows/setlist-forge-check.yml .claude/sdd.json; do
      if [[ "$__p" != .claude/sdd.json && ! -e "$INSTANCE/$__p" && ! -L "$INSTANCE/$__p" ]]; then FG_REC_OWN="$FG_REC_OWN$__p"$'\n'; continue; fi
      __b="$(jq -r --arg p "$__p" '.files[$p] // empty' "$INSTANCE/.claude/stamp-record.json" 2>/dev/null)" || __b="" # fail-open-ok: an unread entry reads as changed since the add, which keeps the backup
      [[ -n "$__b" && -f "$INSTANCE/$__p" && ! -L "$INSTANCE/$__p" ]] || continue
      rf_bytes_read "$__p"
      if [[ $'\n'"$RF_PROVED$RF_STOOD" == *$'\n'"$__p"$'\n'* ]]; then FG_REC_OWN="$FG_REC_OWN$__p"$'\n'
      elif [[ "$RF_B" == "$__b" ]]; then FG_REC_OWN="$FG_REC_OWN$__p"$'\n'
      elif [[ "$__p" != .claude/sdd.json ]] && rf_wrote_blob "$__p" >/dev/null; then FG_REC_OWN="$FG_REC_OWN$__p"$'\n'
      elif [[ "$__p" == .claude/sdd.json ]] && rf_late "$__p" "$__b"; then FG_LATE="$__p"$'\n'; fi
    done
    setlist_blobs_drop
  fi
  [[ -z "$FG_LATE" ]] || rf_probe_rec
  rf_note .githooks/setlist-hook-lib.sh .claude/hooks/forge-check.sh
  rf_strays apply
  if [[ -n "$FG_NOT" ]]; then
    SETLIST_DELIVER_OWN="$RF_OWN" setlist_deliver_hook_set "$ROOT" "$INSTANCE" refresh-instance.sh \
      || die "[ST-WRITE-FAILED] the forge check and its library were not delivered (named above)." "do what the Next line of the failure above names, then run /setlist-sdd:upgrade again."
  fi
  chmod +x "$INSTANCE/.claude/hooks/forge-check.sh" 2>/dev/null || true # fail-open-ok: the workflow runs the check through bash; the bit keeps the file as the add wrote it
  if [[ "$FW_MISSING" -eq 1 && -e "$FW_DEST" ]] && ! SETLIST_DELIVER_OWN="$RF_OWN" setlist_own_now "$INSTANCE" .github/workflows/setlist-forge-check.yml; then
    FW_MISSING=0; rf_late_workflow
  fi
  if [[ "$FW_MISSING" -eq 1 ]]; then
    mkdir -p "$INSTANCE/.github/workflows" 2>/dev/null || true # fail-open-ok: a directory that cannot be made fails the write below, which refuses by name
    ADV_NOTE="$(SETLIST_DELIVER_OWN="$RF_OWN" setlist_deliver_file "$FW_SRC" "$INSTANCE" ".github/workflows/setlist-forge-check.yml")" \
      || die "[ST-WRITE-FAILED] could not deliver the workflow: ${ADV_NOTE:-the copy failed}" "remove or repair the path the reason names, then run /setlist-sdd:upgrade again."
    [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
  fi
  [[ -z "$(setlist_hook_set_not_this "$ROOT" "$INSTANCE")" ]] \
    || die "[ST-WRITE-FAILED] the forge check or its library is not this plugin's bytes after the delivery, so no version is recorded." "run /setlist-sdd:upgrade again."
  TMP="$SDD.refresh.$$"
  FG_DONE="$(printf '%s' "$FG_NOT" | tr '\n' ' ')"; [[ "$FW_MISSING" -eq 0 ]] || FG_DONE="$FG_DONE .github/workflows/setlist-forge-check.yml"
  FG_DONE="${FG_DONE# }"; FG_DONE="${FG_DONE% }"; FG_DONE="${FG_DONE:+ This run had already delivered $FG_DONE.}"
  RF_R=0; [[ "$FG_REC_OWN" != *.claude/sdd.json$'\n'* ]] || rf_cfg_recorded || RF_R=$?
  [[ "$RF_R" -ne 2 ]] || rf_cfg_unread "$FG_DONE"
  [[ "$RF_R" -eq 0 ]] || FG_REC_OWN="${FG_REC_OWN/.claude\/sdd.json$'\n'/}"
  FG_REC_OWN="$FG_REC_OWN$FG_LATE"
  { jq --arg v "$PLUGIN_VERSION" '.plugin = ((.plugin // {}) + {version: $v})' "$SDD" > "$TMP" \
    && jq -e --arg v "$PLUGIN_VERSION" '.plugin.version == $v and .profile == "forge"' "$TMP" >/dev/null 2>&1 \
    && setlist_keep_line_ends "$SDD" "$TMP" \
    && RF_CFG_BLOB="$(git hash-object --no-filters -- "$TMP" 2>/dev/null)" \
    && FG_V=1; } \
    || { rm -f "$TMP"; die "[ST-WRITE-FAILED] could not record plugin $PLUGIN_VERSION in $SDD_SHOWN; the old file is left in place.$FG_DONE" "run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist-sdd:upgrade again."; }
  FG_CFG_OLD=""
  if cmp -s "$TMP" "$SDD"; then FG_V=0; rm -f "$TMP"
  else
    if [[ -n "$FG_REC_OWN" ]]; then
      { cp -p "$SDD" "$SDD.before.$$" && cmp -s "$SDD" "$SDD.before.$$"; } 2>/dev/null \
        || { rm -f "$TMP" "$SDD.before.$$"; die "[ST-WRITE-FAILED] could not keep a copy of $SDD_SHOWN beside it, so it still records the version it did; the old file is left in place.$FG_DONE" "check that .claude/ is writable and the disk has room, then run /setlist-sdd:upgrade again."; }
      FG_CFG_OLD="$SDD.before.$$"
    fi
    mv "$TMP" "$SDD" 2>/dev/null \
      || { rm -f "$TMP" "$SDD.before.$$"; die "[ST-WRITE-FAILED] could not move the rewritten config into place over $SDD_SHOWN, so it still records the version it did; the old file is left in place.$FG_DONE" "check that .claude/ and .claude/sdd.json are writable (ls -ld .claude .claude/sdd.json), then run /setlist-sdd:upgrade again, which completes the refresh."; }
  fi
  if [[ -n "$FG_REC_OWN" ]]; then
    FG_REC_TMP="$INSTANCE/.claude/stamp-record.json.refresh.$$"; FG_REC_OK=yes; FG_SAID=""; FG_FIN=""
    jq --arg v "$PLUGIN_VERSION" '.plugin_version = $v' "$INSTANCE/.claude/stamp-record.json" > "$FG_REC_TMP" 2>/dev/null || FG_REC_OK=no
    rf_blobs_read .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh .github/workflows/setlist-forge-check.yml # every file is written by now
    for __p in .claude/hooks/forge-check.sh .githooks/setlist-hook-lib.sh .github/workflows/setlist-forge-check.yml .claude/sdd.json; do
      [[ "$FG_REC_OWN" == *"$__p"$'\n'* && "$FG_REC_OK" == yes ]] || continue
      __b="$(rf_wrote_blob "$__p")" || { [[ $? -eq 1 ]] || FG_REC_OK=no; continue; }
      if [[ "$FG_LATE" == "$__p"$'\n' ]]; then FG_FIN="$__p"; else FG_SAID="$FG_SAID $__p"; fi
      { jq --arg p "$__p" --arg b "$__b" '.files[$p] = $b' "$FG_REC_TMP" > "$FG_REC_TMP.n" && mv "$FG_REC_TMP.n" "$FG_REC_TMP"; } 2>/dev/null || FG_REC_OK=no
    done
    { [[ "$FG_REC_OK" == yes ]] && jq -e '.record == 1 and .mode == "forge" and (.files | type) == "object"' "$FG_REC_TMP" >/dev/null 2>&1 \
      && { FG_R=1; if cmp -s "$FG_REC_TMP" "$INSTANCE/.claude/stamp-record.json"; then FG_R=0; rm -f "$FG_REC_TMP"; else mv "$FG_REC_TMP" "$INSTANCE/.claude/stamp-record.json"; fi; }; } \
      || { rm -f "$FG_REC_TMP" "$FG_REC_TMP.n"; FG_ST="it and .claude/sdd.json are as they were before this run"
           [[ -z "$FG_CFG_OLD" ]] || mv "$FG_CFG_OLD" "$SDD" 2>/dev/null || FG_ST="it is as it was, and .claude/sdd.json, which this run rewrote, could not be put back: move .claude/${FG_CFG_OLD##*/} over it first"
           die "[ST-WRITE-FAILED] could not record the refreshed bytes in .claude/stamp-record.json; $FG_ST.$FG_DONE" "run jq . .claude/stamp-record.json to see why jq cannot rewrite it, then run /setlist-sdd:upgrade again."; }
    [[ -z "$FG_CFG_OLD" ]] || rm -f "$FG_CFG_OLD"
    [[ "$FG_R" -eq 0 || -z "$FG_SAID" ]] || printf 'refresh-instance.sh: .claude/stamp-record.json now names the refreshed bytes of %s, the files the add wrote and nobody changed since.\n' "${FG_SAID# }"
    [[ "$FG_R" -eq 0 || -z "$FG_FIN" ]] || printf 'refresh-instance.sh: finished what an earlier refresh left undone: .claude/stamp-record.json now names the bytes it had delivered to %s.\n' "$(setlist_shown path "$FG_FIN")"
  fi
  rf_note_done
  if [[ -z "$FG_NOT" && "$FW_MISSING" -eq 0 && "$FG_V" -eq 0 ]]; then
    printf 'refresh-instance.sh: nothing to write: the forge check and its library held this plugin\047s bytes already, and plugin %s stood recorded already in %s; nothing was armed.\n' "$(setlist_shown short "$PLUGIN_VERSION")" "$SDD_SHOWN"
    exit 0
  fi
  [[ "$FW_MISSING" -eq 0 ]] || printf 'refresh-instance.sh: delivered the workflow of the check, .github/workflows/setlist-forge-check.yml.\n'
  for __p in $(setlist_backups_of "$INSTANCE" .claude/hooks/forge-check.sh; setlist_backups_of "$INSTANCE" .githooks/setlist-hook-lib.sh); do
    if [[ "$FG_BK_WAS" == *$'\n'"$__p"$'\n'* ]]; then printf 'refresh-instance.sh: %s stood before this run: compare it with the file beside it, and delete it when it is not needed.\n' "$(setlist_shown path "$__p")"
    else printf 'refresh-instance.sh: %s is the previous copy this run kept, to compare and delete, not to commit.\n' "$(setlist_shown path "$__p")"; fi
  done
  printf 'refresh-instance.sh: refreshed the forge check alone and recorded plugin %s in %s; nothing was armed. Commit the changed files.\n' "$(setlist_shown short "$PLUGIN_VERSION")" "$SDD_SHOWN"
  exit 0
fi


STAMPED_HOOKS="scope-hook regrounding-hook stop-hook bypass-deny"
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

RETIRED_FILES=""
for h in $RETIRED_HOOKS; do
  if [[ -e "$INSTANCE/.claude/hooks/$h.sh" || -L "$INSTANCE/.claude/hooks/$h.sh" ]]; then
    RETIRED_FILES="$RETIRED_FILES .claude/hooks/$h.sh"
  fi
done

RF_ASK=(); for h in $STAMPED_HOOKS; do RF_ASK+=(".claude/hooks/$h.sh:$HOOKS/$h.sh"); done
for f in $STAMPED_FILES; do RF_ASK+=("$f:$(stamped_file_src "$f")"); done
for __e in "${SETLIST_HOOK_SET[@]}"; do RF_ASK+=("${__e%%:*}:$ROOT/${__e#*:}"); done
rf_prove_read "${RF_ASK[@]}" ".github/workflows/setlist-forge-check.yml:$ROOT/templates/root/.github/workflows/setlist-forge-check.yml"
for __e in "${RF_ASK[@]}"; do rf_prove "${__e%%:*}" "${__e#*:}"; done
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
FOREIGN_HOOKSPATH="$(foreign_hookspath "$INSTANCE")"
FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "$FOREIGN_HOOKSPATH")"
FOREIGN_HOOK_NAMES=""
FOREIGN_HOOK_NAMES_SHOWN=""
SD2_OURS_EDITED=0
if [[ -n "$FOREIGN_HOOKSPATH" ]] && git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$INSTANCE" "$FOREIGN_HOOKSPATH")" 2>/dev/null)" # fail-open-ok: display only, beside the list below
  FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$INSTANCE" "$FOREIGN_HOOKSPATH")" 2>/dev/null | tr '\n' ' ')" # fail-open-ok: an empty list leaves SD2_OURS_EDITED at 0 and the DISPLACEMENT reason, which is the reason this refusal has always given
  if setlist_names_githooks "$INSTANCE" "$FOREIGN_HOOKSPATH" \
     && setlist_runs_githooks "$INSTANCE" \
     && setlist_foreign_only_delivered "$(setlist_refusal_dir "$INSTANCE" "$FOREIGN_HOOKSPATH")"; then
    SD2_OURS_EDITED=1
  fi
fi
GITHOOKS_SKIP_NOTE=""; RF_UNREAD=""
LINKED=0
INSTANCE_IN_GIT="" # yes where the instance is in a git work tree, asked once: a report counts its git processes
if git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  INSTANCE_IN_GIT=yes
  INSTANCE_TOP="$(git -C "$INSTANCE" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: as the next two
  INSTANCE_REAL="$(cd "$INSTANCE" 2>/dev/null && pwd -P)"
  GIT_DIR_HERE="$(git -C "$INSTANCE" rev-parse --git-dir 2>/dev/null || true)"       # fail-open-ok: an empty answer is read below as not read, and the apply refuses
  GIT_COMMON_HERE="$(git -C "$INSTANCE" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: same
  if [[ -z "$INSTANCE_TOP" || -z "$GIT_DIR_HERE" || -z "$GIT_COMMON_HERE" ]]; then
    RF_UNREAD="the top or the git directories of this working tree"
    GITHOOKS_SKIP_NOTE="git could not give the top or the git directories of this working tree, so whether core.hooksPath and merge.ff can be set from here is not known, and they were NOT touched."
  elif ! [[ "$INSTANCE_TOP" -ef "$INSTANCE" ]]; then
    GITHOOKS_SKIP_NOTE="this instance ($(setlist_shown path "$INSTANCE_REAL")) sits BELOW the top of its git working tree ($(setlist_shown path "$INSTANCE_TOP")); git resolves core.hooksPath at the top, so the settings set from here would be inert or displace the parent's layer, and they were NOT touched. The hook files arrive as one set and stay inert here. Make the instance its own repository."
  elif [[ "$GIT_DIR_HERE" != "$GIT_COMMON_HERE" ]]; then
    LINKED=1
    GITHOOKS_SKIP_NOTE="this instance is a LINKED worktree; core.hooksPath and merge.ff live in the shared config, so setting them from here would repoint the MAIN worktree's hooks (and the guard cannot see that worktree's layer from here), and they were NOT touched. This worktree's hook files arrive as one set. Arm from the main worktree."
  fi
fi

SET_FOREIGN=""
if [[ -n "$GITHOOKS_SKIP_NOTE" && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  SET_FOREIGN="$(setlist_foreign_delivered "$INSTANCE/.githooks" 2>/dev/null | tr '\n' ' ')"
fi
SET_NONE_NOTE="NONE of the hook set (the three git hooks, the library, the trunk audit and the forge check) is delivered here: .githooks/ holds ${SET_FOREIGN% } under a delivered hook name, which is not this plugin's (a customised hook, or another tool's); SETLIST_ADOPT_HOOKSPATH=1 delivers them, the previous files kept as .setlist-backup."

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
if [[ "$CHAIN_MODE" -eq 0 && -z "$FOREIGN_HOOKSPATH" && -z "$GITHOOKS_SKIP_NOTE" ]]; then
  rf_note_read
  if [[ "$SETLIST_RUN_OURS" -eq 1 && $'\n'"$SETLIST_RUN_ABSENT" == *$'\n'.githooks/* ]] \
     && CHAIN_VALUE="$(jq -r '.hooks_chain // empty | strings' "$SDD" 2>/dev/null)" && [[ -n "$CHAIN_VALUE" ]] \
     && CHAIN_DIR="$(setlist_chain_dir_of "$INSTANCE" "$CHAIN_VALUE")" && [[ -n "$CHAIN_DIR" ]] && setlist_chainable "$INSTANCE" "$CHAIN_DIR"; then
    CHAIN_MODE=1; CHAIN_NAMES="$(setlist_chain_passthrough_names "$CHAIN_DIR" | tr '\n' ' ')"
    FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "${CHAIN_VALUE/#\$GIT_DIR/.git}")"
    FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$CHAIN_DIR" 2>/dev/null || true)" # fail-open-ok: display only
  else CHAIN_VALUE=""; CHAIN_DIR=""; fi
fi
CHAIN_KEPT=""
if [[ "$CHAIN_MODE" -eq 1 ]]; then
  CHAIN_KEPT="$(jq -r 'if (.hooks_chain | type) == "string" then .hooks_chain else empty end' "$SDD" 2>/dev/null || true)" # fail-open-ok: an unreadable record leaves nothing to keep, and the chain is recorded as before
  [[ "$CHAIN_KEPT" != "$CHAIN_VALUE" ]] || CHAIN_KEPT=""
fi

AUDIT_BASELINE_WRITE=""
AUDIT_BASELINE_NOTE=""
# no copy is carried byte for byte here to drift. Its caller below reads it in a command
if [[ -n "$INSTANCE_IN_GIT" ]]; then
  AUDIT_TRUNK_NAME="$(jq -r '.trunk // "main"' "$SDD" 2>/dev/null || true)" # fail-open-ok: an unreadable trunk name leaves the tip resolution to HEAD below, which writes a commit this history carries either way
  AUDIT_TRUNK_TIP="$(git -C "$INSTANCE" rev-parse --verify --quiet "refs/heads/${AUDIT_TRUNK_NAME}^{commit}" 2>/dev/null || true)" # fail-open-ok: an unresolvable trunk writes NO key, handled below
  # by name, SLH-BASELINE-NOT-ANCESTOR, or SLH-BASELINE-UNRESOLVED once the
  AUDIT_TRUNK_TIP_MISSING=""
  [[ -n "$AUDIT_TRUNK_TIP" || -z "$AUDIT_TRUNK_NAME" ]] || AUDIT_TRUNK_TIP_MISSING="$(setlist_shown quoted "$AUDIT_TRUNK_NAME")"
  AUDIT_BASELINE_VERDICT="$(
    _rf_lc_set="${LC_ALL+1}" _rf_lc="${LC_ALL-}" _rf_nr_set="${GIT_NO_REPLACE_OBJECTS+1}" _rf_nr="${GIT_NO_REPLACE_OBJECTS-}" _rf_gf_set="${GIT_GRAFT_FILE+1}" _rf_gf="${GIT_GRAFT_FILE-}"
    # shellcheck source=/dev/null
    . "$GITHOOKS_SRC/$GIT_HOOK_LIB" || exit 1
    if [[ -n "$_rf_lc_set" ]]; then LC_ALL="$_rf_lc"; else unset LC_ALL; fi
    if [[ -n "$_rf_nr_set" ]]; then GIT_NO_REPLACE_OBJECTS="$_rf_nr"; else unset GIT_NO_REPLACE_OBJECTS; fi
    if [[ -n "$_rf_gf_set" ]]; then GIT_GRAFT_FILE="$_rf_gf"; else unset GIT_GRAFT_FILE; fi
    slh_baseline_frame "$INSTANCE" "$SDD" "${AUDIT_TRUNK_TIP:-}")"
  AUDIT_BASELINE_SHOWN="$(setlist_shown path "$(jq -r '(.audit.baseline? // empty) | tostring' "$SDD" 2>/dev/null || true)")" # fail-open-ok: display only, the verdict above decides
  AUDIT_BASELINE_ADDED=""; AUDIT_BASELINE_UNREAD=""
  if slh_git_z "$INSTANCE" log --no-show-signature --no-color --root --diff-filter=AM --format=%H -z -- .githooks/pre-push; then
    if [[ "${#SLH_Z[@]}" -eq 0 && "$(git -C "$INSTANCE" rev-list --count HEAD -- .githooks/pre-push 2>/dev/null)" != 0 ]]; then
      slh_git_z "$INSTANCE" -c log.diffMerges=separate log --no-show-signature --no-color --root -m -s --diff-filter=AM --format=%H -z -- .githooks/pre-push \
        && [[ "${#SLH_Z[@]}" -gt 0 && "$(git -C "$INSTANCE" rev-list --no-walk --count --max-parents=1 "${SLH_Z[@]}" 2>/dev/null)" == 0 ]] || AUDIT_BASELINE_UNREAD=1
    fi
    for __bc in ${SLH_Z[@]+"${SLH_Z[@]}"}; do
      __bt="$(git -C "$INSTANCE" show "$__bc:./.githooks/pre-push" 2>/dev/null)" && [[ -n "$__bt" || "$(git -C "$INSTANCE" cat-file -s "$__bc:./.githooks/pre-push" 2>/dev/null)" == [01] ]] || { AUDIT_BASELINE_UNREAD=1; break; }
      for __bl in 1 2 3 4 5; do [[ "$__bt" != "# Setlist "* ]] || { AUDIT_BASELINE_ADDED="$__bc"; break; }; [[ "$__bt" == *$'\n'* ]] || break; __bt="${__bt#*$'\n'}"; done
    done
  else
    __bt="$(git -C "$INSTANCE" symbolic-ref -q HEAD 2>/dev/null)" && ! git -C "$INSTANCE" show-ref --verify --quiet "$__bt" 2>/dev/null || AUDIT_BASELINE_UNREAD=1
  fi
  AUDIT_BASELINE_WOULD="$AUDIT_BASELINE_ADDED"
  [[ -z "$AUDIT_BASELINE_UNREAD" ]] || AUDIT_BASELINE_WOULD="a commit git could not name here"
  [[ -n "$AUDIT_BASELINE_WOULD" ]] || AUDIT_BASELINE_WOULD="$AUDIT_TRUNK_TIP"
  if [[ -n "$SET_FOREIGN" ]]; then
    : # none of the hook set is delivered here (A5), so there is no boundary to record; elsewhere the
  elif [[ "$AUDIT_BASELINE_VERDICT" != "absent" ]]; then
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
  elif [[ -n "$AUDIT_BASELINE_UNREAD" ]]; then
    RF_UNREAD="${RF_UNREAD:+$RF_UNREAD, and }which commit first brought .githooks/pre-push to this trunk"; RF_NX="git fsck; if it finds nothing damaged, set .claude/sdd.json audit.baseline to the merge that added the hooks"
    AUDIT_BASELINE_NOTE="NOT known: git names no commit that first brought .githooks/pre-push to this trunk"$'\n'"(a read that failed, or hooks that came, went and came back inside a merge), so --apply refuses"
  elif [[ -z "$AUDIT_BASELINE_ADDED" && -n "$AUDIT_TRUNK_TIP_MISSING" ]]; then
    AUDIT_BASELINE_NOTE="NOT recorded: this instance records its trunk as $AUDIT_TRUNK_TIP_MISSING, which is not a branch in this clone, so the commit the audit should start from cannot be named here and writing the current branch's tip would refuse every later push from the trunk. Run the refresh where that branch exists, or correct the \"trunk\" key first"
  elif [[ -n "$AUDIT_BASELINE_WOULD" ]]; then
    AUDIT_BASELINE_WRITE="$AUDIT_BASELINE_WOULD"
    if [[ -n "$AUDIT_BASELINE_ADDED" ]]; then
      AUDIT_BASELINE_NOTE="would be recorded as $AUDIT_BASELINE_WOULD,"$'\n'"  the commit that added .githooks/pre-push, so the audit stops judging history from before this instance had any hooks"
    else
      AUDIT_BASELINE_NOTE="would be recorded as $AUDIT_BASELINE_WOULD, this trunk's tip, which the commit delivering the boundary will descend from"
    fi
  fi
fi

MAIN_RUNS=0
rf_linked_says() {
  if [[ "$MAIN_RUNS" -eq 1 ]]; then printf 'the settings of this linked worktree name the .githooks of the main worktree, which holds this plugin\047s set, and merge.ff=false, so that set is in force here.\n'
  else printf 'the settings of this linked worktree are read as core.hooksPath=.githooks and merge.ff=false (set from the main worktree), so the hook set delivered here is in force.\n'; fi
}
rf_main_runs() {
  local m v
  [[ "$LINKED" -eq 1 && "$GIT_COMMON_HERE" == */* ]] && slh_git_z "$INSTANCE" config -z --get core.hooksPath || return 1
  v="${SLH_Z[0]-}"; m="${GIT_COMMON_HERE%/*}"
  [[ -n "$v" ]] && v="$(setlist_resolve_hookspath "$INSTANCE" "$v")" && [[ -n "$v" && -d "$v" && "$v" -ef "$m/.githooks" ]] || return 1
  [[ -z "$(setlist_hook_set_not_this "$ROOT" "$m")" && -x "$m/.githooks/pre-commit" && -x "$m/.githooks/pre-merge-commit" && -x "$m/.githooks/pre-push" ]] || return 1
  MAIN_RUNS=1
}
GH_CFG_NEEDED=""
if ! setlist_runs_githooks "$INSTANCE" && ! rf_main_runs; then  # fail-open-ok: this read DETECTS what needs setting rather than deciding anything; an unreadable config yields the empty string, which does not equal the wanted value, so the setting is reported as needed and then SET below, failing toward doing the work
  GH_CFG_NEEDED="$GH_CFG_NEEDED core.hooksPath"
fi
if [[ "$(setlist_config_effective_bool "$INSTANCE" merge.ff)" != false ]]; then  # fail-open-ok: same as above, the read only detects; an unreadable value is not "false" so merge.ff is reported as needed and then written
  GH_CFG_NEEDED="$GH_CFG_NEEDED merge.ff"
fi

SETTINGS="$INSTANCE/.claude/settings.json"
SETTINGS_SHOWN="$(setlist_shown path "$SETTINGS")"
WIRING_GAPS=""
if [[ ! -f "$SETTINGS" ]]; then
  WIRING_GAPS="  .claude/settings.json is missing entirely; the hooks are stamped but nothing runs them."
elif ! jq -e . "$SETTINGS" >/dev/null 2>&1; then
  WIRING_GAPS="  .claude/settings.json does not parse as JSON, so the wiring cannot be
  read at all. Fix the file, then re-run: this check does not guess."
else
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
  printf '%s\n' ${hit[@]+"${hit[@]}"} | jq -cs .
}

MATCHER_DEF='def covers($t): if (. == "" or . == "*") then true
  elif test("^[A-Za-z0-9_ ,|-]+$") then ([splits("[,|]")] | map(gsub("^ +| +$"; "")) | any(. == $t))
  else (. as $m | $t | test("^(" + ($m | gsub(","; "|")) + ")$")) end;'

OURS_TEST='
  (.type // "command") == "command"
  and ((.command // "") as $c | ($allowed | index($c)) != null)
'
  OURS_ALL="$(for h in $STAMPED_HOOKS; do ours_spellings "$h"; done | jq -s 'add')"
  OURS="[.hooks | to_entries[] | .value[]? | .hooks[]? | select($OURS_TEST)]"

  UNWIRED=""
  SCOPE_WANTS="$(setlist_settings_wants "$ROOT" scope-hook)"; BD_WANTS="$(setlist_settings_wants "$ROOT" bypass-deny)"
  DISABLE_ALL=0; DISABLE_LOCAL=0; DISABLE_PROJECT=0; DISABLE_UNREAD=0
  HOOKS_OFF="$(bash "$SCRIPT_DIR/session-hooks.sh" --word "$INSTANCE" 2>/dev/null)" # fail-open-ok: a reader that could not answer gives no verdict word, which the last arm reads as a gap
  case " ${HOOKS_OFF%%$'\n'*} " in
    " on "*|" off "*)
      case " ${HOOKS_OFF%%$'\n'*} " in *" local "*) DISABLE_ALL=1; DISABLE_LOCAL=1 ;; esac
      case " ${HOOKS_OFF%%$'\n'*} " in *" project "*|*" unloaded "*) DISABLE_ALL=1 ;; esac
      case " ${HOOKS_OFF%%$'\n'*} " in *" project "*) DISABLE_PROJECT=1 ;; esac
      case "$HOOKS_OFF" in *$'\n'*) slh_say_items 1 "" "${HOOKS_OFF#*$'\n'}" ;; esac ;;
    *) DISABLE_UNREAD=1; slh_say_items 1 "" "$(bash "$SCRIPT_DIR/session-hooks.sh" --word "$INSTANCE" 2>&1)" ;; # run again for its refusal, which is on stderr
  esac
  for h in $STAMPED_HOOKS; do
    if [[ "$DISABLE_ALL" -eq 1 ]]; then UNWIRED="$UNWIRED $h.sh"; continue; fi
    __w="$(setlist_settings_wants "$ROOT" "$h")"; ev="${__w%%|*}"; __rest="${__w#*|}|"
    [[ "$h" != scope-hook ]] || __rest="${__rest%%|*}|"
    while :; do
    tool="${__rest%%|*}"; __rest="${__rest#*|}"
    if [[ "$(jq --arg ev "$ev" --arg tool "$tool" --argjson allowed "$(ours_spellings "$h")" "$MATCHER_DEF
          [ (.hooks[\$ev] // [])[]
            | select(any(.hooks[]?; $OURS_TEST))
            | select((\$tool == \"\") or ((.matcher // \"\") | covers(\$tool)))
          ] | length > 0" "$SETTINGS" 2>/dev/null)" != true ]]; then
      UNWIRED="$UNWIRED $h.sh"; break
    fi
    [[ -n "$__rest" ]] || break
    done
  done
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
    if [[ "$DISABLE_PROJECT" -eq 1 ]]; then
      WIRING_GAPS="$WIRING_GAPS
  This settings file sets \"disableAllHooks\": true, so Claude Code runs none of
  its hooks and every entry above is off; remove the key, or set it to false,
  to put them back in force."
    fi
    if [[ "$DISABLE_LOCAL" -eq 1 ]]; then
      WIRING_GAPS="$WIRING_GAPS
  .claude/settings.local.json sets \"disableAllHooks\": true, so Claude Code runs
  none of this project's hooks in this clone; in the file the ST-SESSION-HOOKS-OFF
  line above names (the one at the top of the main checkout, where that is another
  directory), remove the key, or set it to false."
    fi
    if [[ "$DISABLE_ALL" -eq 1 && "$DISABLE_PROJECT" -eq 0 && "$DISABLE_LOCAL" -eq 0 ]]; then
      WIRING_GAPS="$WIRING_GAPS
  Claude Code skips this settings file whole (the ST-SESSION-HOOKS-OFF line above
  says why), so every entry above is off; repair the file to put them back in force."
    fi
    WIRING_GAPS="$WIRING_GAPS$WIRING_FLAGGED"
  fi
  if [[ "$DISABLE_UNREAD" -eq 1 ]]; then
    WIRING_GAPS="$WIRING_GAPS
  whether a settings file turns the session hooks off could not be read (the
  reader's own words, where it gave any, are above). That is reported as a gap: a check that could not run has not passed."
  fi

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

  RETIRED_SPELLINGS="$(for h in $RETIRED_HOOKS; do ours_spellings "$h"; done | jq -s -c 'add')"
  RETIRED_ENTRIES="$(jq -r --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select('"$OURS_TEST"') | "\($ev): \(.command)"] | unique | .[]' "$SETTINGS" 2>/dev/null)" \
    || RETIRED_ENTRIES="<unreadable>"
  RETIRED_ENTRIES_J="$(jq -c --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select('"$OURS_TEST"') | "\($ev): \(.command)"] | unique' "$SETTINGS" 2>/dev/null)" || RETIRED_ENTRIES_J='[]'
  RETIRED_FORKS_J="$(jq -c --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select(('"$OURS_TEST"') | not) | select((.command // "") | split(" ")[0] | test("(^|/)(commit|close)-gate[.]sh\"?$")) | "\($ev): \(.command)"] | unique' "$SETTINGS" 2>/dev/null)" || RETIRED_FORKS_J='[]'
  RETIRED_FORKS="$(jq -r --argjson allowed "$RETIRED_SPELLINGS" '[.hooks | to_entries[] | .key as $ev | .value[]? | .hooks[]? | select(('"$OURS_TEST"') | not) | select((.command // "") | split(" ")[0] | test("(^|/)(commit|close)-gate[.]sh\"?$")) | "\($ev): \(.command)"] | unique | .[]' "$SETTINGS" 2>/dev/null)" \
    || RETIRED_FORKS="<unreadable>"
fi

verdict_delta() { # verdict_delta -> prints the delta; exit status 0 when both sides were read
  local trunk tip c old new since nm nc inrange ol nl oldl newl only_new only_old l
  trunk="$(jq -r '.trunk // "main"' "$SDD" 2>/dev/null || printf 'main')" # fail-open-ok: an unreadable name falls back to main, and a trunk that is no branch refuses below
  tip="$(git -C "$INSTANCE" rev-parse --verify --quiet "refs/heads/${trunk}^{commit}" 2>/dev/null)" \
    || die "[SLH-TRUNK-NOT-A-BRANCH] --delta: the recorded trunk $(obs_text "$trunk") is not a local branch here, so there is no history to compare. Nothing was written." "check out here once the trunk .claude/sdd.json records$(setlist_named_command "$trunk" " (git checkout {})" "; its name holds a character a shell acts on, so no command is printed"), then run --delta again."
  DELTA_SHALLOW="$(git -C "$INSTANCE" rev-parse --is-shallow-repository 2>/dev/null)" \
    || die "[SLH-AUDIT-GIT-FAILED] --delta: git could not answer whether this clone is shallow, so the range cannot be trusted to be here: an answer git could not produce is not an empty answer. Nothing was written." "run git rev-parse --is-shallow-repository here to see the failure."
  [[ "$DELTA_SHALLOW" != "true" ]] \
    || die "[SLH-SHALLOW-CLONE] --delta: this is a shallow clone, so the merges in the range may not be here to read. Nothing was written." "run git fetch --unshallow here, then run --delta again."
  obs_clone "$INSTANCE" "$trunk"; c="$OBS_CLONE"
  mkdir -p "$c/.claude" && cp "$SDD" "$c/.claude/sdd.json"
  since="$(obs_range "$c" "$trunk")" \
    || die "[SLH-AUDIT-GIT-FAILED] --delta: git could not read the history of $(obs_text "$trunk") (a missing or corrupt object, an object file git cannot read, or a git process killed mid-read), so the delta read nothing: an answer git could not produce is not an empty answer. Nothing was written." "run git fsck in the repository to name the damaged object."
  read -r since nm nc <<< "$since"
  printf 'verdict delta (plugin %s against the audit this instance has stamped), read in a private clone; nothing was written.\n' "$PLUGIN_VERSION"
  obs_range_line "$c" "$trunk" "$since" "$nm" "$nc"
  inrange="$(git -C "$c" log --no-show-signature --no-color --first-parent --format=%h "$since..refs/heads/$trunk")"
  oldl=""
  if [[ -f "$INSTANCE/.claude/hooks/trunk-audit.sh" ]]; then
    obs_audit "$INSTANCE/.claude/hooks/trunk-audit.sh" "$c"; old="$OBS_AUDIT_OUT"
    printf 'the stamped audit:  %s\n' "$(obs_text "$(printf '%s\n' "$old" | grep -m1 -E '^  since: ' | sed 's/^  //')")"
    if [[ "$OBS_AUDIT_RC" -eq 2 ]] && grep -qF '[SLH-BASELINE-AT-TIP]' <<< "$old"; then
      printf '  a frame at the tip of the trunk (SLH-BASELINE-AT-TIP), read as information: the stamped audit walks nothing here, so it lists no refusal\n'
    elif [[ "$OBS_AUDIT_RC" -ge 2 ]]; then
      printf 'delta not computable: the stamped audit could not read this history (exit %s): %s\n' "$OBS_AUDIT_RC" \
        "$(setlist_shown text "$(printf '%s\n' "$old" | head -n 1)")"
      return 1
    else
      oldl="$(obs_meanings "$(obs_refusals "$old" "$inrange" | sort -u)")"
    fi
  else
    printf 'the stamped audit:  none (.claude/hooks/trunk-audit.sh is not in this instance), so only the new side is printed.\n'
  fi
  jq --arg v "$PLUGIN_VERSION" --arg b "${AUDIT_BASELINE_WRITE:-}" \
    '.plugin = ((.plugin // {}) + {version: $v}) | if $b != "" then .audit = ((.audit // {}) + {baseline: $b}) else . end' \
    "$SDD" > "$c/.claude/sdd.json" 2>/dev/null \
    || die "[ST-WRITE-FAILED] --delta: could not write the upgraded configuration into the private clone. Nothing was written in the instance." "point TMPDIR at a writable directory with free space, then run --delta again."
  obs_audit "$SCRIPT_DIR/trunk-audit.sh" "$c"; new="$OBS_AUDIT_OUT"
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
  newl="$(obs_meanings "$(obs_refusals "$new" "$inrange" | sort -u)")"
  ol="$(cut -f1,2 <<< "$oldl" | sort -u)"; nl="$(cut -f1,2 <<< "$newl" | sort -u)"
  only_new="$(comm -13 <(printf '%s\n' "$ol") <(printf '%s\n' "$nl") | grep -v '^$' || true)" # fail-open-ok: an empty difference is the answer "none", printed below
  only_old="$(comm -23 <(printf '%s\n' "$ol") <(printf '%s\n' "$nl") | grep -v '^$' || true)" # fail-open-ok: as above
  printf 'the new edition would refuse, the old allowed:\n'
  if [[ -z "$only_new" ]]; then printf '  none\n'; else
    while IFS= read -r l; do
      printf '  %s %s  %s\n' "${l%%	*}" "$(grep -F -m1 "$l	" <<< "$newl" | cut -f3)" "$(obs_text "$(rf_subject "$c" "${l%%	*}")")"
    done <<< "$only_new"
  fi
  printf 'the old refused, the new allows:\n'
  if [[ -z "$only_old" ]]; then printf '  none\n'; else
    while IFS= read -r l; do
      printf '  %s %s  %s\n' "${l%%	*}" "$(grep -F -m1 "$l	" <<< "$oldl" | cut -f3)" "$(obs_text "$(rf_subject "$c" "${l%%	*}")")"
    done <<< "$only_old"
  fi
  printf 'A report: it refuses nothing. Read it before --apply, so the next push meets no surprise.\n'
  return 0
}
if [[ "$REPORT_MODE" == "delta" ]]; then
  if [[ -n "${INSTANCE_TOP:-}" ]] && ! [[ "$INSTANCE_TOP" -ef "$INSTANCE" ]]; then
    printf 'NOTHING WAS COMPARED: this instance sits below the top of its git working tree (%s). git runs no hook from here, so no push from it is audited, and this is no reading of what the upgrade would refuse. Make the instance its own repository to have the boundary and this reading; the upgrade goes on without it.\n' "$(setlist_shown path "$INSTANCE_TOP")"
    exit 0
  fi
  verdict_delta || exit 1
  exit 0
fi

uncommitted_note
[[ -z "$RF_UNREAD" ]] || slh_say_items 1 "" "git did not answer these reads, which decide what the apply writes, so --apply refuses:
  ${RF_UNREAD//, and /$'\n'  }
  run ${RF_NX:-git fsck in the instance to name a damaged object}."
printf 'refresh-instance.sh: plugin %s -> instance recorded %s (%s)\n' "$PLUGIN_VERSION" "$(setlist_shown text "$FROM")" "$DIRECTION"
printf '%s\n' "$SKEW_OUT"
[[ -n "$NEW" ]]     && printf '  missing, would be stamped:%s\n' "$NEW"
CHANGED_YOURS="$(rf_yours .claude/hooks/ "" "$CHANGED")"; SF_YOURS="$(rf_yours "" "" "$SF_CHANGED")"; GH_YOURS="$(rf_yours .githooks/ "" "$GH_CHANGED")"
record_gone
RF_PROVED_L="$(for f in $RF_PROVED; do [[ "$f" == .github/* ]] || printf ' %s' "$f"; done)"
[[ -z "$RF_PROVED_L" ]] || { printf '  bytes a Setlist release delivered, committed and changed by nobody since, would be replaced with no backup:\n'; slh_say_items 1 "    " "${RF_PROVED_L// /$'\n'}"; }
[[ -n "$CHANGED_YOURS" ]] && printf '  bytes differ, would be replaced:%s\n' "$CHANGED_YOURS"
[[ -n "$SAME" ]]    && printf '  already byte-identical:%s\n' "$SAME"
[[ -n "$SF_NEW" ]]     && printf '  missing, would be stamped:%s\n' "$SF_NEW"
[[ -n "$SF_YOURS" ]] && printf '  bytes differ, would be replaced (the previous file is kept as .setlist-backup):%s\n' "$SF_YOURS"
SF_KEPT=""; for f in $SF_YOURS; do [[ -f "$INSTANCE/$f.setlist-backup" ]] && SF_KEPT="$SF_KEPT $f"; done
[[ -n "$SF_KEPT" ]] && printf '  a .setlist-backup from an earlier refresh is already there and is kept; the file now in place is kept beside it under a numbered name (<file>.2.setlist-backup), unless a backup already holds its bytes:%s\n' "$SF_KEPT"
[[ -n "$SF_SAME" ]]    && printf '  already byte-identical:%s\n' "$SF_SAME"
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
if [[ -n "$(jq -r '.model // empty' "$INSTANCE/.claude/settings.json" 2>/dev/null)" ]] \
   && ! jq -e '.models | type == "object"' "$SDD" >/dev/null 2>&1; then
  printf '.claude/sdd.json records no served model ("models"), so /setlist-sdd:validate has no stamp-time model to compare a phase with; its re-probe reads the live ids and names them. The refresh records none it did not measure.\n'
  LEGACY_OP="$(sed -n 's/^opusplan_verified=//p' "$INSTANCE/.claude/stamp-answers.txt" 2>/dev/null | tail -n1)"
  [[ -z "$LEGACY_OP" ]] || printf '  .claude/stamp-answers.txt carries opusplan_verified=%s, the legacy yes or no: it names no model and is not migrated.\n' "$(obs_text "$LEGACY_OP")"
fi
SYSTEM_SPEC_SHOWN="$(jq -r 'if (.system_spec | type) == "string" then .system_spec else empty end' "$SDD" 2>/dev/null || true)" # fail-open-ok: a report line only; an unreadable value prints nothing and decides nothing
[[ -z "$SYSTEM_SPEC_SHOWN" ]] || printf '.claude/sdd.json records the system spec: system_spec=%s (kept as it is; /setlist-sdd:validate reports whether it resolves).\n' "$(obs_text "$SYSTEM_SPEC_SHOWN")"
# byte-identical: <the four advisory hooks>" and "Re-run with --apply", which is
[[ -z "$TOOL_NOTES" || -n "$SET_FOREIGN" ]] || printf '%s' "$TOOL_NOTES"
FCW_SRC="$ROOT/templates/root/.github/workflows/setlist-forge-check.yml"
FCW_DEST="$INSTANCE/.github/workflows/setlist-forge-check.yml"
FCW_NOTE=""; FCW_EDIT=""
if [[ -f "$FCW_SRC" ]]; then
  rf_prove .github/workflows/setlist-forge-check.yml "$FCW_SRC"; setlist_blobs_drop
  if [[ -L "$FCW_DEST" && ! -e "$FCW_DEST" ]]; then FCW_NOTE="$(rf_dangling)"
  elif [[ ! -f "$FCW_DEST" ]]; then FCW_NOTE="missing, would be delivered (wiring: the required check's workflow)"
  elif rf_proved .github/workflows/setlist-forge-check.yml; then FCW_NOTE="holds the bytes an older Setlist release delivered, changed by nobody; would be replaced, no backup needed"
  elif ! grep -qF -- '--protection-file' "$FCW_DEST"; then
    FCW_NOTE="is STALE: it hands the refreshed check no --protection-file (it predates 2.13.0), so the check asks the forge nothing and every forge question reads as unanswered; under forge custody every pull request refuses. Replace it with the template's, then re-apply any edit of your own (a runner label, a matrix):"
    FCW_EDIT="    cp \"$FCW_SRC\" .github/workflows/setlist-forge-check.yml"
  elif ! cmp -s "$FCW_SRC" "$FCW_DEST"; then FCW_NOTE="differs from the template and is LEFT AS IS (wiring, not mechanism; the check it runs is refreshed above)"
  fi
fi
[[ -n "$FCW_NOTE" ]] && printf '  .github/workflows/setlist-forge-check.yml: %s\n' "$FCW_NOTE"
[[ -n "${FCW_EDIT:-}" ]] && printf '%s\n' "$FCW_EDIT"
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

CO_SRC="$ROOT/templates/root/github/CODEOWNERS.tmpl"
CO_DEST="$INSTANCE/.github/CODEOWNERS"
CO_NOTE=""
CO_PROJECT=""
if [[ ! -e "$CO_DEST" && ! -L "$CO_DEST" ]]; then
  for __co in CODEOWNERS docs/CODEOWNERS; do if [[ -e "$INSTANCE/$__co" || -L "$INSTANCE/$__co" ]]; then CO_PROJECT="$__co"; break; fi; done
fi
CO_LINES=""; CO_UNREAD=0
if [[ -n "$CO_PROJECT" && -f "$CO_SRC" ]]; then
  while IFS= read -r -d '' __col; do
    __cop="${__col%%[[:space:]]*}"; __cop="${__cop#/}"; __cop="${__cop%/}"
    __cr=0; codeowners_covers "$INSTANCE/$CO_PROJECT" "$__cop" || __cr=$?
    [[ "$__cr" -eq 0 ]] || CO_LINES="${CO_LINES:+$CO_LINES; }$__col"; [[ "$__cr" -lt 2 ]] || CO_UNREAD=1
  done < <(grep -v -e '^#' -e '^[[:space:]]*$' "$CO_SRC" | tr '\n' '\000')
fi
CO_OWN="$CO_PROJECT"
if setlist_profile_leaves "$PROFILE" .github/CODEOWNERS; then CO_PROJECT=""; CO_LINES=""; CO_LEFT=1; else CO_LEFT=0; fi
if [[ -f "$CO_SRC" ]]; then
  if [[ -n "$CO_PROJECT" && -z "$CO_LINES" ]]; then CO_NOTE="NOT delivered: the ownership file of this project is $CO_PROJECT, which GitHub reads in place of one in .github/, and it already puts the four protected paths under an owner, so nothing is owed"
  elif [[ "$CO_LEFT" -eq 1 ]]; then :
  elif [[ -n "$CO_PROJECT" ]]; then CO_NOTE="NOT delivered: the ownership file of this project is $CO_PROJECT, and GitHub reads only the first of .github/CODEOWNERS, CODEOWNERS and docs/CODEOWNERS, so a new one in .github/ would replace it; add these lines for the protected paths it does not yet put under an owner, under the owner of the team: $CO_LINES"
  elif [[ ! -f "$CO_DEST" ]]; then CO_NOTE="missing, would be delivered (wiring: the ownership file with its @OWNER slot)"
  elif ! cmp -s "$CO_SRC" "$CO_DEST"; then
    CO_NOTE="differs from the template and is LEFT AS IS (the team fills its slot and owns its edits)"
    codeowners_covers_github "$CO_DEST" \
      || CO_NOTE="$CO_NOTE; no line in it puts the fourth protected path /.github/ under an owner (2.6.0 amendment 5: the check's workflow, the ownership file and the issue form), which the team adds under its own owner"
  fi
fi
[[ "$CO_LEFT" -eq 0 ]] || CO_UNREAD=0
co_unread_say() { # co_unread_say: why the ownership file of the project was not read, and its Next line
  if [[ -f "$INSTANCE/$CO_PROJECT" && -r "$INSTANCE/$CO_PROJECT" ]]; then slh_say 1 "refresh-instance.sh" "[ST-TOOL-MISSING] awk could not read %t, so which of the four protected paths it covers is not known. Next: run awk --version to see what fails, then run /setlist-sdd:upgrade again." "$CO_PROJECT"
  else slh_say 1 "refresh-instance.sh" "[ST-CONFIG-UNREADABLE] %t cannot be read here, so which of the four protected paths it covers is not known. Next: make the file readable (ls -l on it shows who may read it), then run /setlist-sdd:upgrade again." "$CO_PROJECT"; fi
}
if [[ "$CO_UNREAD" -eq 1 ]]; then co_unread_say; elif [[ -n "$CO_NOTE" ]]; then printf '  .github/CODEOWNERS: %s\n' "$CO_NOTE"; fi
if [[ "$GROW" == yes && "$PROFILE" == "$PROFILE_NOW" ]]; then
  printf 'the profile: --grow: this instance already has the full set (no "profile" in .claude/sdd.json); nothing to grow, and this run is an ordinary refresh.\n'
elif [[ "$GROW" == yes ]]; then
  if [[ "$APPLY" == yes ]]; then
    printf 'the profile: --grow takes this instance from %s to full: removes "profile" from .claude/sdd.json, and what %s left out is delivered where it is missing (the ownership line above says whether it is).\n' "$(obs_text "$PROFILE_NOW")" "$(obs_text "$PROFILE_NOW")"
  else
    printf 'the profile: --grow takes this instance from %s to full: removes "profile" from .claude/sdd.json, and what %s left out is delivered where it is missing (the ownership line above says whether it is). Re-run with --apply --grow to do it.\n' "$(obs_text "$PROFILE_NOW")" "$(obs_text "$PROFILE_NOW")"
  fi
elif [[ "$PROFILE" != full ]]; then
  if [[ -e "$CO_DEST" || -L "$CO_DEST" ]]; then
    PROFILE_CO=".github/CODEOWNERS is present and left in place"$'\n'"(this profile neither delivers nor removes it, and says nothing about its owners)"
  elif [[ -n "$CO_OWN" ]]; then
    PROFILE_CO="this project keeps its own ownership file, $CO_OWN, left as it is;"$'\n'"the advice on the four protected paths is the full set's"
  else
    PROFILE_CO=".github/CODEOWNERS is a team file and is not delivered"
    if jq -e '.files | has(".github/CODEOWNERS")' "$INSTANCE/.claude/stamp-record.json" >/dev/null 2>&1; then
      PROFILE_CO="$PROFILE_CO."$'\n'"The stamp recorded the full set here (.claude/stamp-record.json names .github/CODEOWNERS) and $PROFILE was recorded after it."$'\n'"If others build here, remove \"profile\" from .claude/sdd.json and run /setlist-sdd:upgrade, which delivers the file"
    fi
  fi
  slh_say_items 1 "" "the profile: $PROFILE (recorded in .claude/sdd.json): $PROFILE_CO.
/setlist-sdd:upgrade grow (refresh-instance.sh --apply --grow) takes this instance to the full set."
fi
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
  slh_say_items 1 "  " ".claude/sdd.json audit.baseline (the trunk audit's frame): $AUDIT_BASELINE_NOTE"
fi
if [[ -f "$SDD" && "$(slh_scaffolded "$SDD")" == shape ]]; then
  slh_say 1 "refresh-instance.sh" "[SLH-SCAFFOLDED-SHAPE] scaffolded in .claude/sdd.json is neither true nor false; where no gate is recorded, a close is refused. Next: set scaffolded to true or false in .claude/sdd.json, without quotes."
fi
if [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  if [[ "$LINKED" -eq 1 && -z "$GH_CFG_NEEDED" ]]; then
    printf 'the git-hook boundary: '; rf_linked_says
  else printf 'the git-hook boundary: NOT ARMED here and will not be: %s\n' "$GITHOOKS_SKIP_NOTE"; fi
  if [[ -n "$SET_FOREIGN" ]]; then printf '  --apply: %s\n' "$SET_NONE_NOTE"
  else
    [[ -z "$GH_NEW" ]] || printf '  missing, would be delivered:%s\n' "$GH_NEW"
    [[ -z "$GH_YOURS" ]] || printf '  bytes differ, would be replaced (the previous file is kept as .setlist-backup):%s\n' "$GH_YOURS"
  fi
elif [[ -n "$GH_NEW" || -n "$GH_CHANGED" || -n "$GH_CFG_NEEDED" ]]; then
  printf 'the git-hook boundary (this is the layer that carries the guarantee):\n'
  [[ -n "$GH_NEW$GH_YOURS$GH_CFG_NEEDED$FOREIGN_HOOKSPATH" ]] || printf '  every hook that differs is among the files above that need no backup.\n'
  [[ -n "$GH_NEW" ]]     && printf '  missing, would be delivered:%s\n' "$GH_NEW"
  [[ -n "$GH_YOURS" ]] && printf '  bytes differ, would be replaced (the previous file is kept as .setlist-backup):%s\n' "$GH_YOURS"
  GH_KEPT_R=""; for h in $GH_YOURS; do [[ -f "$INSTANCE/.githooks/$h.setlist-backup" ]] && GH_KEPT_R="$GH_KEPT_R $h"; done
  [[ -n "$GH_KEPT_R" ]] && printf '  a .setlist-backup from an earlier refresh is already there and is kept; the file now in place is kept beside it under a numbered name (<file>.2.setlist-backup), unless a backup already holds its bytes:%s\n' "$GH_KEPT_R"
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
  local f=""; DRIFT_REL=""; [[ "${1:-}" =~ ^[0-9]+$ && "$1" -gt 0 ]] || return 0
  f="${DRIFT_SET[$(( $1 - 1 ))]-}"; DRIFT_REL="${f#"$INSTANCE"/}"
}
for f in CLAUDE.md AGENTS.md RUNBOOK.md specs/TEMPLATE.md; do
  [[ -f "$INSTANCE/$f" ]] && DRIFT_SET[${#DRIFT_SET[@]}]="$INSTANCE/$f"
done
if [[ -d "$INSTANCE/.claude/skills" ]]; then
  while IFS= read -r -d '' f; do
    [[ -n "$f" ]] && DRIFT_SET[${#DRIFT_SET[@]}]="$f"
  done < <(find "$INSTANCE/.claude/skills" -type f -name '*.md' -print0 2>/dev/null | LC_ALL=C sort -z)
fi
DRIFT_RAW=""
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
# A FILE IS NAMED BY ITS PLACE IN THE ARGUMENT LIST: a name carrying a newline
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
' "${DRIFT_SET[@]}")" || DRIFT_RAW=""
fi
if [[ "${#DRIFT_SET[@]}" -gt 0 && ! "$DRIFT_RAW" =~ (^|$'\n')S$'\t'[0-9]+$ ]]; then
  printf 'refresh-instance.sh: [ST-EDITION-UNREADABLE] the edition and binding drift of this instance was NOT read: awk, grep or setlist.md of the plugin could not be read to the end, so no line here says whether one is stale.\nNext: run echo x | awk 1 here, which prints x when awk works; mend awk, or reinstall the Setlist plugin when it works, then run /setlist-sdd:upgrade again.\n'
elif [[ -n "$DRIFT_RAW" ]]; then
  DRIFT_FINDINGS="$(printf '%s\n' "$DRIFT_RAW" | grep -E '^(E|B)	' || true)" # fail-open-ok: grep exits 1 when the awk pass found no drift, which is the CLEAN case and the only case this discards; the block below prints nothing for an empty value, which is what a clean instance should see
  if [[ -n "$DRIFT_FINDINGS" ]]; then
    printf 'edition and binding drift, REPORTED and never rewritten by this script (the words are yours):\n'
    printf '  the edition this refresh moves you to is %s, and Part 2 binds the tiers as: %s\n' \
      "$DRIFT_ED" "$(printf '%s' "$DRIFT_BIND" | sed -e 's/;$//' -e 's/;/; /g')"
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
    DRIFT_MULTI="$(for __m in $(printf '%s\n' "$DRIFT_RAW" | awk -F'\t' '$1 == "M" && $2 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ { print $2 ":" $3 }'); do
      drift_rel "${__m%%:*}"; LC_ALL=C; slh_line '%p' "$DRIFT_REL"; printf '%s%s:%s' "${__sep-}" "$SLH_LINE" "${__m#*:}"; __sep=", "; done)"
    [[ -n "$DRIFT_MULTI" ]] && \
      printf '  These sentences name more than one tier and restate Part 2 rather than claim one tier, so they\n  were not compared: %s\n' "$DRIFT_MULTI"
  fi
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
  printf 'This report reads what the edition binds. For prompts written for older models and for stale paths,\nrun Claude Code\047s /doctor prompt-audit (row H10 of the compatibility table, Part 2 of setlist.md).\n'
fi
LEFT_SET=()
for f in CLAUDE.md AGENTS.md RUNBOOK.md specs/TEMPLATE.md .gitignore .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS .claude/settings.json .claude/settings.local.json; do
  [[ -f "$INSTANCE/$f" ]] && LEFT_SET[${#LEFT_SET[@]}]="$INSTANCE/$f"
done
for f in ${DRIFT_SET[@]+"${DRIFT_SET[@]}"}; do
  case "$f" in "$INSTANCE/.claude/skills/verify/SKILL.md") ;; "$INSTANCE/.claude/skills/"*) LEFT_SET[${#LEFT_SET[@]}]="$f" ;; esac
done
if [[ "${#LEFT_SET[@]}" -gt 0 ]]; then
  LEFT_CMDS=" "; for f in "$ROOT"/skills/*/SKILL.md; do f="${f%/SKILL.md}"; LEFT_CMDS="$LEFT_CMDS${f##*/} "; done
  LEFT_RAW="$(LC_ALL=C awk -v cmds="$LEFT_CMDS" '
FNR == 1 { while (ai < ARGC - 1) { ai++; if (ARGV[ai] == FILENAME) break } }
{
  at = 1
  while ((txt = substr($0, at)) != "" && match(txt, /(setlist|sdd-framework|sdd)(:[a-z][a-z-]*|:\*|:|@setlist|@spec-driven-development)/)) {
    s = at + RSTART - 1; tok = substr($0, s, RLENGTH); at = s + RLENGTH; rest = substr($0, at)
    before = (s > 1) ? substr($0, s - 1, 1) : ""; lead = (s > 2) ? substr($0, s - 2, 1) : ""
    if (tok ~ /@/) {
      if (before ~ /[A-Za-z0-9_.@\/-]/ || rest ~ /^([A-Za-z0-9_\/-]|\.[A-Za-z0-9])/) continue
      old = tok; new = "setlist-sdd@setlist"
    } else {
      name = substr(tok, index(tok, ":") + 1)
      if (name == "") { if (lead ~ /[~}]/ || rest ~ /^([A-Za-z0-9_\/]|\.[A-Za-z0-9\/])/) continue }
      else if (name != "*" && (rest ~ /^[A-Za-z0-9_]/ || index(cmds, " " name " ") == 0)) continue
      if (before == "/" && lead !~ /[A-Za-z0-9_.@-]/) { old = "/" tok; new = "/setlist-sdd:" name }
      else if (name != "" && before !~ /[A-Za-z0-9_.@\/-]/ && (tok ~ /^setlist/ || (s > 6 && substr($0, s - 6, 6) == "Skill("))) { old = tok; new = "setlist-sdd:" name }
      else continue
    }
    if (seen[ai, FNR, old]++) continue
    printf "L\t%d\t%d\t%s\t%s\n", ai, FNR, old, new
  }
}
END { print "S" }
' "${LEFT_SET[@]}" 2>/dev/null)" || LEFT_RAW=""
  [[ "$LEFT_CMDS" == *" upgrade "* ]] || LEFT_RAW="" # a plugin tree whose skills cannot be listed knows no command
  if [[ "$LEFT_RAW" != "S" && "$LEFT_RAW" != *$'\n'"S" ]]; then
    printf 'old command names: NOT read to the end, so no line here says whether the text of this project still names one.\n'
  elif [[ "$LEFT_RAW" != "S" ]]; then
    printf 'old command names, REPORTED and never rewritten by this script (the words are yours):\n'
    printf '  the plugin and its commands are named setlist-sdd now, and a command under an old name no longer runs.\n'
    printf '%s\n' "$LEFT_RAW" | while IFS="$(printf '\t')" read -r kind fno line found new; do
      [[ "$kind" == L ]] || continue
      f="${LEFT_SET[$((fno - 1))]}"; LC_ALL=C; slh_line '%p' "${f#"$INSTANCE"/}"
      printf '  %s:%s names %s; it is now %s\n' "$SLH_LINE" "$line" "$found" "$new"
    done
    printf '  /setlist-sdd:upgrade offers to rewrite them. Read here: CLAUDE.md, AGENTS.md, RUNBOOK.md, specs/TEMPLATE.md, .gitignore,\n  CODEOWNERS, the settings files and the skills of .claude/. No other file was read, a status page or a README included.\n'
  fi
fi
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
RETIRED_JQ='def retired_entry: ((.type // "command") == "command") and ((.command // "") as $c | ($retired | index($c)) != null); .hooks |= with_entries(((.value // []) | length) as $n | .value |= ((. // []) | map(if ((.hooks | type) == "array") '\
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
GATES_WRITE=0
GATES_STATE="$(jq -r 'if (.gates == null) then "absent" elif ((.gates | type) != "object") then "shape" elif all(.gates.commit, .gates.close, .gates.push; type == "string") then "present" else "shape" end' "$SDD" 2>/dev/null || printf 'unreadable')" # fail-open-ok: an unreadable answer is reported below and nothing is written for it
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

SCANS_WRITE=0
RF_SCANS="$(jq -r 'if has("scans") then "present" else "absent" end' "$SDD" 2>/dev/null)" || RF_SCANS=""
RF_CMP=newer; [[ -z "$RECORDED" ]] || RF_CMP="$(bash "$SCRIPT_DIR/plugin-version.sh" --compare 2.17.0 "$RECORDED" 2>/dev/null)" || RF_CMP=""
[[ -n "$RF_SCANS" && -n "$RF_CMP" ]] || rf_unread "whether .claude/sdd.json has scans and records a version older than 2.17.0"
if [[ "$RF_SCANS" == absent && "$RF_CMP" == newer ]]; then
  SCANS_WRITE=1
  printf '.claude/sdd.json: no "scans" key, and since plugin 2.17.0 that reads as the em-dash scan off; --apply writes "scans": {"emdash": true}, the behaviour this instance had through %s. Set it to false to switch the em-dash scan off.\n' "$(setlist_shown text "${RECORDED:-its stamp}")"
fi

ROLE_SCAN_AWK='{ top = (NF > 1) ? $(1) : "."; k = split($NF, part, "."); ext = (k > 1) ? tolower(part[k]) : "" } ext ~ /^(c|cc|cpp|cs|go|java|js|jsx|kt|m|mjs|php|py|rb|rs|scala|sh|swift|ts|tsx|vue|dart|ex|exs|clj|lua|r|sql|hs|ml|fs|elm|erl|zig)$/ { n[top]++ } END { for (d in n) printf "%d %s%s\n", n[d], d, (tolower(d) ~ /^(test|tests|spec|__tests__|e2e|testing)$/ ? " (tests)" : "") }'
ROLE_EMPTY=""
ROLE_NONE_SHOWN=""
ROLE_RAW="$(jq -r 'if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string")' "$SDD" 2>/dev/null; printf x)" # fail-open-ok: no role read names no role, as the hooks read it
ROLE_REST="${ROLE_RAW%x}"
while [[ -n "$ROLE_REST" ]]; do
  ROLE_R="${ROLE_REST%%$'\n'*}"
  case "$ROLE_REST" in *$'\n'*) ROLE_REST="${ROLE_REST#*$'\n'}" ;; *) ROLE_REST="" ;; esac
  rf_role_norm "$ROLE_R"
  [[ -n "$RF_ROLE_NORMED" ]] || { ROLE_NONE_SHOWN="$ROLE_NONE_SHOWN \"$(obs_text "$ROLE_R")\""; continue; }
  ROLE_R="${ROLE_R%/}"
  [[ -n "$ROLE_R" && "$ROLE_R" != "." ]] || continue
  if [[ ! -e "$INSTANCE/$ROLE_R" ]]; then
    ROLE_EMPTY="$ROLE_EMPTY \"$(obs_text "$ROLE_R")\" (does not exist)"
  elif git -C "$INSTANCE" rev-parse --git-dir >/dev/null 2>&1 \
       && { __rr=0; slh_git_z "$INSTANCE" ls-files -z -- "$ROLE_R" || __rr=1; [[ "${#SLH_Z[@]}" -eq 0 ]]; }; then # fail-open-ok: a report line, and an unreadable listing is named
    if [[ "$__rr" -eq 1 ]]; then printf '[ST-GIT-FAILED] git could not list the files under the role path "%s", so whether it holds one is not known.\nNext: run git status in the instance to see the fault git names, then run /setlist-sdd:upgrade again.\n' "$(obs_text "$ROLE_R")"
    else ROLE_EMPTY="$ROLE_EMPTY \"$(obs_text "$ROLE_R")\" (holds no tracked file)"; fi
  fi
done
if [[ -n "$ROLE_NONE_SHOWN" ]]; then
  printf '.claude/sdd.json: the role path%s names no directory: with its leading ./ and its slashes read away nothing is left, so the commit hooks refuse the first commit after this refresh [SLH-ROLES-SHAPE] with this Next line: in .claude/sdd.json, replace each such path in "roles" with the directory your code lives in, or remove that entry. Nothing is rewritten here.\n' "$ROLE_NONE_SHOWN"
fi
if [[ -n "$ROLE_EMPTY" ]]; then
  slh_git_z "$INSTANCE" ls-files -z || true # fail-open-ok: an unreadable listing reports no candidates, as before; each name whole, a newline in one read as a space
  ROLE_TOP="$(for __rt in ${SLH_Z[@]+"${SLH_Z[@]}"}; do printf '%s\n' "${__rt//$'\n'/ }"; done | awk -F/ "$ROLE_SCAN_AWK" | sort -rn | head -n 5 | awk '{ $1 = $1 " source files in"; print }' | tr '\n' ';' | sed 's/;$/./; s/;/; /g')"
  printf '.claude/sdd.json: the role path%s, so no layer judges any code by it. The tracked source files by top-level directory (the retrofit inventory scan): %s Record the directories the code lives in as "roles" (each a string or a list of strings); nothing is rewritten here.\n' \
    "$ROLE_EMPTY" "$(obs_text "${ROLE_TOP:-none found.}")"
fi

SPELL_SEEN=""
if slh_git_z "$INSTANCE" ls-files -z; then
  for __sp in ${SLH_Z[@]+"${SLH_Z[@]}"}; do
    [[ "$__sp" == */* ]] || continue
    __sp="${__sp%%/*}"
    case "$__sp" in specs|.claude|.githooks) continue ;; esac
    case "$(setlist_name_canon "$__sp")" in specs|.claude|.githooks) ;; *) continue ;; esac
    [[ " $SPELL_SEEN " == *" $__sp "* ]] || SPELL_SEEN="${SPELL_SEEN:+$SPELL_SEEN }$__sp"
  done
fi
for __sp in $SPELL_SEEN; do
  __sw="$(setlist_name_canon "$__sp")"; __sd="$(setlist_shown path "$__sp")"
  printf 'refresh-instance.sh: this repository tracks %s/, a case variant of %s/: on a filesystem that folds case the two are one directory, so what is written to %s/ is recorded as %s/, where no Setlist hook reads it.\nNext: if %s/ is this project'"'"'s %s/, rename it in two steps: git mv %s %s.tmp && git mv %s.tmp %s; if it is something else, rename it to a name of your own.\n' \
    "$__sd" "$__sw" "$__sw" "$__sd" "$__sd" "$__sw" "$__sd" "$__sw" "$__sw" "$__sw"
done

rf_offer_audit() {
  [[ -n "$INSTANCE_IN_GIT" ]] || return 0
  git -C "$INSTANCE" grep -q -E '^Test audit: plugin [0-9]' HEAD -- ':(glob)specs/*.md' 2>/dev/null && return 0 # fail-open-ok: a search that failed prints the offer, two lines that block nothing
  slh_say 1 "refresh-instance.sh" "no test audit was found in the committed specs, and nothing waits on one. Next: run /setlist-sdd:test-audit to have the existing tests read, or to decline, which ends this line; it writes one spec and changes no test."
}

if [[ "$APPLY" != "yes" ]]; then
  rf_strays report
  if [[ -n "$CHANGED_YOURS" || -n "$SF_YOURS" ]]; then
    printf 'Report only. Diff each differing file against the plugin template before applying: a deliberate instance edit is a fork to surface in the umbrella ADR, not a file to overwrite in silence.\n'
  fi
  rf_offer_audit
  printf 'Re-run with --apply%s to perform the refresh and record plugin %s in the instance: a file above that reads byte-identical is not written, and a version recorded already stays as it is.\n' "$([[ "$GROW" == yes ]] && printf ' --grow')" "$PLUGIN_VERSION"
  exit 0
fi

if [[ -n "$RF_UNREAD" ]]; then
  [ "$(type -t slh_say_items)" = function ] || die "[ST-GIT-FAILED] refusing to refresh: git did not answer a read that decides what this refresh writes. Nothing has been changed." "run git fsck in the instance to name a damaged object, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  slh_say 2 "refresh-instance.sh" "[ST-GIT-FAILED] refusing to refresh: git did not answer these reads, which decide what it writes, so nothing has been changed:"
  slh_say_items 2 "  " "${RF_UNREAD//, and /$'\n'}"
  slh_say_items 2 "" "Next: run ${RF_NX:-git fsck in the instance to name a damaged object}, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  exit 1
fi


if [[ -n "$FOREIGN_HOOKSPATH" && -z "$GITHOOKS_SKIP_NOTE" && "$CHAIN_MODE" -eq 0 && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]] \
   && git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if [[ "$SD2_OURS_EDITED" -eq 1 ]]; then
    die "[ST-HOOKSPATH-FOREIGN] refusing to arm: the hook layer git already runs from, $FOREIGN_HOOKSPATH_SHOWN, is Setlist's own directory, and these file(s) in it do not match any Setlist release byte for byte: $FOREIGN_HOOK_NAMES_SHOWN. \
That is what a customised stamped hook looks like (the edition's Part 8c calls it a fork to surface), and it is also what a foreign file under a Setlist name looks like: this check decides by BYTES, deliberately, and cannot tell the two apart. Refreshing would replace them either way. Nothing has been changed. Re-running with SETLIST_ADOPT_HOOKSPATH=1 also clears this, and is the repository owner's decision: it replaces those files with this plugin's versions (each previous file kept as .setlist-backup)." \
      "move the listed files out of .githooks/ (keep your changes in a hook of your own), then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  fi
    FOREIGN_HOOK_NAMES_DIE="unresolvable"; [[ -z "$FOREIGN_HOOK_NAMES" ]] || FOREIGN_HOOK_NAMES_DIE="$FOREIGN_HOOK_NAMES_SHOWN "
    die "[ST-HOOKSPATH-FOREIGN] refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, $FOREIGN_HOOKSPATH_SHOWN (foreign: $FOREIGN_HOOK_NAMES_DIE), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from $FOREIGN_HOOKSPATH_SHOWN with it (gitleaks, detect-secrets and commit-msg validation are \
commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Nothing has been changed. Re-running with SETLIST_ADOPT_HOOKSPATH=1 also clears this, and is the repository owner's decision: it displaces $FOREIGN_HOOKSPATH_SHOWN, and whatever runs from it stops running." \
      "put the hooks that are not Setlist's in a directory of their own outside .githooks/ that the refresh can read (where core.hooksPath names a directory that is missing, install or repair the tool that owns it), point core.hooksPath at that directory, then run /setlist-sdd:upgrade$RF_GROW_WORD again. The refresh chains a layer it can read."
fi

SET_UNSAFE="$(setlist_boundary_dir_unsafe "$INSTANCE" 2>/dev/null)"
[[ -n "$SET_UNSAFE" || -n "$SET_FOREIGN" ]] || SET_UNSAFE="$(setlist_hook_set_unsafe "$INSTANCE")"
[[ -z "$SET_UNSAFE" ]] || die "[ST-PATH-UNSAFE] refusing to refresh: ${SET_UNSAFE% Remove *} Nothing has been changed." "remove the symlink or directory the message names, then run /setlist-sdd:upgrade$RF_GROW_WORD again."

RF_WRITES=()
for h in $STAMPED_HOOKS; do RF_WRITES+=(".claude/hooks/$h.sh"); done
for f in $STAMPED_FILES; do RF_WRITES+=("$f"); done
[[ ! -f "$CO_SRC" || -e "$CO_DEST" || -L "$CO_DEST" || -n "$CO_PROJECT" || "$CO_LEFT" -eq 1 ]] || RF_WRITES+=(.github/CODEOWNERS)
[[ ! -f "$FCW_SRC" ]] || { [[ -e "$FCW_DEST" || -L "$FCW_DEST" ]] && ! rf_proved .github/workflows/setlist-forge-check.yml; } || RF_WRITES+=(.github/workflows/setlist-forge-check.yml)
if [[ -z "$SET_FOREIGN" && -d "$GITHOOKS_SRC" ]]; then
  for __e in "${SETLIST_HOOK_SET[@]}"; do RF_WRITES+=("${__e%%:*}"); done
fi
if [[ -z "$GITHOOKS_SKIP_NOTE" && -d "$GITHOOKS_SRC" && "$CHAIN_MODE" -eq 1 ]]; then
  rf_note_read
  for h in $CHAIN_NAMES; do rf_left "$h" || RF_WRITES+=(".githooks/$h"); done
fi
RF_WRITES+=(".claude/sdd.json.refresh.$$")
RF_N=0; RF_WROTE_N=0; RF_WROTE=""
for __p in "${RF_WRITES[@]}"; do
  case "$__p" in *.refresh.*) continue ;; esac
  RF_N=$((RF_N + 1)); __s=""
  for __e in "${RF_PAIRS[@]}"; do [[ "${__e%%:*}" != "$__p" ]] || __s="${__e#*:}"; done
  if [[ -n "$__s" && -f "$INSTANCE/$__p" && ! -L "$INSTANCE/$__p" ]] && cmp -s "$__s" "$INSTANCE/$__p"; then continue; fi
  RF_WROTE_N=$((RF_WROTE_N + 1)); RF_WROTE="$RF_WROTE, $__p"
done
PF_HITS="$(setlist_write_preflight "$INSTANCE" "${RF_WRITES[@]}")" || true # fail-open-ok: the hits are the answer, read on the next lines
if [[ -z "$PF_HITS" ]]; then
  RF_REPLACES=()
  for __p in "${RF_WRITES[@]}"; do [[ ", $RF_WROTE, " != *", $__p, "* ]] || RF_REPLACES+=("$__p"); done
  [[ "$RF_WROTE_N" -eq 0 && "${RECORDED:-}" == "$PLUGIN_VERSION" && -z "${AUDIT_BASELINE_WRITE:-}${PROFILE_WRITE:-}" && "$GATES_WRITE$SCANS_WRITE$CHAIN_MODE" == 000 ]] || RF_REPLACES+=(.claude/sdd.json .claude/stamp-record.json)
  PF_HITS="$(setlist_replace_probe "$INSTANCE" ${RF_REPLACES[@]+"${RF_REPLACES[@]}"})"; [[ -z "$PF_HITS" ]] || PF_HITS="$PF_HITS"$'\n'
fi
if [[ -z "$PF_HITS" && -z "$GITHOOKS_SKIP_NOTE" && -d "$GITHOOKS_SRC" ]] && git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  RF_SETS=()
  setlist_runs_githooks "$INSTANCE" --local || RF_SETS+=("core.hooksPath .githooks")
  [[ "$(git -C "$INSTANCE" config --local --type=bool --get merge.ff 2>/dev/null)" == false ]] || RF_SETS+=("merge.ff false")
  WP_ERR=""; [[ "${#RF_SETS[@]}" -eq 0 ]] || WP_ERR="$(setlist_config_probe "$INSTANCE")"
  if [[ -n "$WP_ERR" ]]; then
    PF_HITS="config|cannot write this clone's git config, .git/config ($(setlist_shown text "$WP_ERR"))"$'\n'
  else
    for __pair in "core.hooksPath .githooks" "merge.ff false"; do
      __h="$(setlist_config_preread "$INSTANCE" "${__pair% *}" "${__pair#* }")" || PF_HITS="$PF_HITS$__h"$'\n'
    done
  fi
fi
if [[ -n "$PF_HITS" ]]; then
  setlist_preflight_refusal refresh-instance.sh "nothing has been changed." "run the upgrade again (/setlist-sdd:upgrade$RF_GROW_WORD)" "$PF_HITS"
  exit 1
fi
RS_OWN=""; RS_NEW=""; RS_DIRS=""; RS_LATE=""; RS_REC="$INSTANCE/.claude/stamp-record.json"
if [[ ! -e "$RS_REC" && ! -L "$RS_REC" ]]; then :
elif [[ -L "$RS_REC" ]] || ! jq -e '.record == 1 and (.files | type) == "object" and (.dirs | type) == "array"' "$RS_REC" >/dev/null 2>&1; then
  slh_say 2 refresh-instance.sh "[ST-CONFIG-UNREADABLE] .claude/stamp-record.json could not be read as the record a stamp writes, so it does not move with this refresh and /setlist-sdd:remove will not read the refreshed files as Setlist's. Next: run jq . .claude/stamp-record.json to see why, restore it as the stamp wrote it (git log -p -- .claude/stamp-record.json shows it), then run /setlist-sdd:upgrade again."
else
  rf_blobs_read "${RF_WRITES[@]}" .claude/sdd.json
  for __p in "${RF_WRITES[@]}" .claude/sdd.json; do
    case "$__p" in *.refresh.*) continue ;; esac
    __b="$(jq -r --arg p "$__p" '.files[$p] // empty' "$RS_REC" 2>/dev/null)" || __b="" # fail-open-ok: an unread entry reads as changed since the stamp, which keeps the old entry
    if [[ -n "$__b" && -f "$INSTANCE/$__p" && ! -L "$INSTANCE/$__p" ]]; then
      rf_bytes_read "$__p"
      if [[ $'\n'"$RF_PROVED$RF_STOOD" == *$'\n'"$__p"$'\n'* || "$RF_B" == "$__b" ]]; then RS_OWN="$RS_OWN$__p"$'\n'
      elif rf_late "$__p" "$__b"; then RS_LATE="$RS_LATE$__p"$'\n'; fi
    elif [[ ! -e "$INSTANCE/$__p" && ! -L "$INSTANCE/$__p" ]]; then
      RS_NEW="$RS_NEW$__p"$'\n'; __d="$(dirname "$__p")"
      while [[ "$__d" != . && ! -e "$INSTANCE/$__d" ]]; do RS_DIRS="$RS_DIRS$__d"$'\n'; __d="$(dirname "$__d")"; done
    elif [[ -z "$__b" ]] && rf_late "$__p" ""; then RS_LATE="$RS_LATE$__p"$'\n'
    fi
  done
  setlist_blobs_drop
  if [[ -n "$PROFILE_WRITE" && -f "$CO_DEST" && ! -L "$CO_DEST" ]] && cmp -s "$CO_SRC" "$CO_DEST" && ! jq -e '.files | has(".github/CODEOWNERS")' "$RS_REC" >/dev/null 2>&1; then RS_NEW="$RS_NEW.github/CODEOWNERS"$'\n'; fi
  for __p in .github/CODEOWNERS .github/workflows/setlist-forge-check.yml; do
    [[ " ${RF_WRITES[*]} " != *" $__p "* && "$RS_NEW" != *"$__p"$'\n'* && ( "$__p" != .github/CODEOWNERS || "$CO_LEFT" -eq 0 ) ]] || continue
    __b="$(jq -r --arg p "$__p" '.files[$p] // empty' "$RS_REC" 2>/dev/null)" || continue
    ! rf_late "$__p" "$__b" || RS_LATE="$RS_LATE$__p"$'\n'
  done
fi
[[ -z "$RS_LATE" || " ${RF_REPLACES[*]-} " == *" .claude/stamp-record.json "* ]] || rf_probe_rec
rf_note "${RF_WRITES[@]}"
rf_strays apply
# shellcheck disable=SC2034 # read by the delivery functions of the sourced library
SETLIST_DELIVER_OWN="$RF_OWN"
mkdir -p "$INSTANCE/.claude/hooks" \
  || die "[ST-WRITE-FAILED] could not create .claude/hooks in $(setlist_shown path "$INSTANCE"); nothing was refreshed." "run mkdir -p .claude/hooks in the instance to see why it fails, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
for h in $STAMPED_HOOKS; do
  ADV_NOTE="$(setlist_deliver_file "$HOOKS/$h.sh" "$INSTANCE" ".claude/hooks/$h.sh")" \
    || die "[ST-WRITE-FAILED] could not refresh .claude/hooks/$h.sh: ${ADV_NOTE:-the copy failed} Nothing has been recorded." "remove or repair the path the reason names, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
done
# fail-open-ok: cosmetic. A filesystem that refuses the mode bit does not
for h in $STAMPED_HOOKS; do
  chmod +x "$INSTANCE/.claude/hooks/$h.sh" 2>/dev/null || true # fail-open-ok: cosmetic, the hooks are invoked via bash
done
for f in $STAMPED_FILES; do
  mkdir -p "$INSTANCE/$(dirname "$f")" \
    || die "[ST-WRITE-FAILED] could not create $(dirname "$f") in $(setlist_shown path "$INSTANCE"); $f was not delivered. Nothing has been recorded." "run mkdir -p $(dirname "$f") in the instance to see why it fails, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  ADV_NOTE="$(setlist_deliver_file "$(stamped_file_src "$f")" "$INSTANCE" "$f")" \
    || die "[ST-WRITE-FAILED] could not deliver $f: ${ADV_NOTE:-the copy failed} Nothing has been recorded." "remove or repair the path the reason names, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
done

set_failed() { # the partial state after a failed write, READ from the instance as it is; then exit 1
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
  if [[ -n "$RF_GROW_WORD" ]]; then printf '\nNext: do what the Next line of the failure above names, then run /setlist-sdd:upgrade grow again.\n' >&2
  else printf '\nNext: do what the Next line of the failure above names, then run /setlist-sdd:upgrade again.\n' >&2; fi
  exit 1
}
deliver() { __sl_run refresh-instance.sh "$@" || set_failed; } # deliver <what> <cmd...>

if [[ "$CO_UNREAD" -eq 1 ]]; then co_unread_say; elif [[ -n "$CO_PROJECT" && -f "$CO_SRC" ]]; then printf 'refresh-instance.sh: .github/CODEOWNERS %s\n' "$CO_NOTE"; fi
if [[ -f "$FCW_SRC" && -e "$FCW_DEST" ]] && rf_proved .github/workflows/setlist-forge-check.yml && ! setlist_own_now "$INSTANCE" .github/workflows/setlist-forge-check.yml; then rf_late_workflow
elif [[ -f "$FCW_SRC" ]] && { rf_proved .github/workflows/setlist-forge-check.yml || [[ ! -e "$FCW_DEST" && ! -L "$FCW_DEST" ]]; }; then
  mkdir -p "$INSTANCE/.github/workflows" # fail-open-ok: the guarded delivery below reports the failure by name
  ADV_NOTE="$(setlist_deliver_file "$FCW_SRC" "$INSTANCE" ".github/workflows/setlist-forge-check.yml")" \
    || die "[ST-WRITE-FAILED] could not deliver the forge check's workflow to .github/workflows/: ${ADV_NOTE:-the copy failed}" "remove or repair the path the reason names, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
  [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
fi

if [[ -n "$SET_FOREIGN" ]]; then
  printf 'refresh-instance.sh: %s\n' "$SET_NONE_NOTE"
elif [[ -d "$GITHOOKS_SRC" ]]; then
  setlist_deliver_hook_set "$ROOT" "$INSTANCE" refresh-instance.sh || set_failed
fi
LINKED_ARMED=0
if [[ "$LINKED" -eq 1 && -z "$SET_FOREIGN" && -z "$(setlist_hook_set_not_this "$ROOT" "$INSTANCE")" ]] \
   && { setlist_runs_githooks "$INSTANCE" || rf_main_runs; } \
   && [[ "$(setlist_config_effective_bool "$INSTANCE" merge.ff)" == false ]]; then
  LINKED_ARMED=1
  printf 'refresh-instance.sh: '; rf_linked_says
elif [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  printf '\nrefresh-instance.sh: git-hook boundary NOT ARMED: %s\n' "$(slh_bound text "$GITHOOKS_SKIP_NOTE")" >&2
fi
if [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then
  : # the settings are those of the main worktree (or cannot be armed below the top)
elif [[ -d "$GITHOOKS_SRC" ]]; then
  if [[ "$CHAIN_MODE" -eq 1 ]]; then
    for h in $CHAIN_NAMES; do
      __f="$INSTANCE/.githooks/$h"; __l=0; ! rf_left "$h" || __l=1
      [[ "$__l" -eq 1 ]] || cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$__f" || setlist_cp_new "$GITHOOKS_SRC/setlist-chain-passthrough" "$__f" || { [[ -e "$__f" || -L "$__f" ]] && __l=1; } \
        || deliver "installing the chain pass-through .githooks/$h" setlist_cp_new "$GITHOOKS_SRC/setlist-chain-passthrough" "$__f"
      if [[ "$__l" -eq 1 ]]; then
        cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$INSTANCE/.githooks/$h" \
          || printf 'refresh-instance.sh: .githooks/%s already exists and is not the chain pass-through; it was left as is, so the chained layer%ss %s hook runs only if that file runs it.\n' "$h" "'" "$h"
        continue
      fi
      chmod +x "$INSTANCE/.githooks/$h" 2>/dev/null || true # fail-open-ok: the test on the next line dies unless the file is executable
      [[ -x "$INSTANCE/.githooks/$h" ]] || die "[ST-HOOK-NOT-EXECUTABLE] wrote the chain pass-through .githooks/$h but it is not executable; git would skip it in silence." "run chmod +x .githooks/$h in the instance, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
    done
  fi
  if git -C "$INSTANCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    RF_SET="core.hooksPath and merge.ff are read as .githooks and false already"
    if [[ "$CHAIN_MODE" -eq 1 && -z "$CHAIN_KEPT" && "${RF_SETS[*]-}" == *hooksPath* ]] \
       && [[ "$(jq -r '.hooks_chain // empty | strings' "$SDD" 2>/dev/null)" != "$CHAIN_VALUE" ]]; then
      RF_R_PRE=0; [[ "$RS_OWN" != *.claude/sdd.json$'\n'* ]] || rf_cfg_recorded || RF_R_PRE=$? # read before this write moves it
      RF_CHAIN_FIRST=1
      { jq --arg hc "$CHAIN_VALUE" '.hooks_chain = $hc' "$SDD" > "$SDD.refresh.$$" && jq -e --arg hc "$CHAIN_VALUE" '.hooks_chain == $hc' "$SDD.refresh.$$" >/dev/null 2>&1 \
        && setlist_keep_line_ends "$SDD" "$SDD.refresh.$$" && mv -f -- "$SDD.refresh.$$" "$SDD"; } \
        || { rm -f -- "$SDD.refresh.$$"; die "[ST-WRITE-FAILED] could not record \"hooks_chain\" in $SDD_SHOWN before arming, so the hook layer this upgrade chains would stop running; nothing is armed." "run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist-sdd:upgrade$RF_GROW_WORD again, which records it and arms."; }
    fi
    for __pair in ${RF_SETS[@]+"${RF_SETS[@]}"}; do
      deliver "setting ${__pair% *}" git -C "$INSTANCE" config "${__pair% *}" "${__pair#* }"
    done
    case "${RF_SETS[*]-}" in
      *hooksPath*merge*) RF_SET="core.hooksPath and merge.ff were set to .githooks and false" ;;
      *hooksPath*) RF_SET="core.hooksPath was set to .githooks, and merge.ff is read as false already" ;;
      *merge*) RF_SET="merge.ff was set to false, and core.hooksPath is read as .githooks already" ;;
    esac
    setlist_runs_githooks "$INSTANCE" \
      || die "[ST-ARM-FAILED] core.hooksPath was written without error but does not read back as .githooks, so the hooks would be inert." "run git config --show-origin --get-all core.hooksPath in the instance to find the value that wins."
    [[ "$(setlist_config_effective_bool "$INSTANCE" merge.ff)" == false ]] \
      || die "[ST-ARM-FAILED] merge.ff was written without error but does not read back as false, so a fast-forward merge would bypass pre-merge-commit." "run git config --show-origin --get-all merge.ff in the instance to find the value that wins."
  else
    printf 'WARNING: %s is not a git work tree, so core.hooksPath and merge.ff were NOT set.\n' "$(setlist_shown path "$INSTANCE")" >&2
    printf '         The git hooks are copied but INERT until those two settings exist.\n' >&2
  fi
fi

TMP="$SDD.refresh.$$"
CHAIN_WRITE=""
[[ "$CHAIN_MODE" -eq 1 && -z "$CHAIN_KEPT" ]] && CHAIN_WRITE="$CHAIN_VALUE"
V_NOT="$(setlist_hook_set_not_this "$ROOT" "$INSTANCE")"
V_WRITE="$PLUGIN_VERSION"
[[ -z "$V_NOT" ]] || V_WRITE=""
CFG_FIELDS=""
[[ -z "$V_WRITE" ]] || CFG_FIELDS="$CFG_FIELDS, .plugin.version = \"$PLUGIN_VERSION\""
[[ "$SCANS_WRITE" -eq 0 ]] || CFG_FIELDS="$CFG_FIELDS, .scans = {\"emdash\": true}"
[[ "$GATES_WRITE" -eq 0 ]] || CFG_FIELDS="$CFG_FIELDS, .gates = {\"commit\": \"\", \"close\": <the gate_command>, \"push\": <the gate_command>}"
[[ -z "$AUDIT_BASELINE_WRITE" ]] || CFG_FIELDS="$CFG_FIELDS, .audit.baseline = \"$AUDIT_BASELINE_WRITE\""
[[ -z "$CHAIN_WRITE" ]] || CFG_FIELDS="$CFG_FIELDS, .hooks_chain = $(setlist_shown text "$CHAIN_WRITE")"
case "$PROFILE_WRITE" in
  -) CFG_FIELDS="$CFG_FIELDS, del(.profile)" ;;
  ?*) CFG_FIELDS="$CFG_FIELDS, .profile = \"$(obs_text "$PROFILE_WRITE")\"" ;;
esac
CFG_FIELDS="${CFG_FIELDS#, }"
CFG_REMEDY="Before closing, record every field this write carries, by a run of /setlist-sdd:upgrade once jq works (it writes them all) or by hand: ${CFG_FIELDS:-none}."
RF_R=0; if [[ -n "${RF_CHAIN_FIRST:-}" ]]; then RF_R="$RF_R_PRE"; else [[ "$RS_OWN" != *.claude/sdd.json$'\n'* ]] || rf_cfg_recorded || RF_R=$?; fi
[[ "$RF_R" -ne 2 ]] || rf_cfg_unread " The hooks were refreshed. $CFG_REMEDY"
[[ "$RF_R" -eq 0 ]] || RS_OWN="${RS_OWN/.claude\/sdd.json$'\n'/}"
RS_OWN="$RS_OWN$RS_LATE"
if ! jq --arg v "$V_WRITE" --argjson g "$GATES_WRITE" --arg ab "$AUDIT_BASELINE_WRITE" --arg hc "$CHAIN_WRITE" --argjson sw "$SCANS_WRITE" --arg pw "$PROFILE_WRITE" "$SETLIST_JQ_GATES_FROM_SINGLE"'if ($v != "") then .plugin = ((.plugin // {}) + {version: $v}) else . end | if ($g == 1) then setlist_gates_from_single else . end | if ($ab != "") then .audit = ((.audit // {}) +
 {baseline: $ab}) else . end | if ($hc != "") then .hooks_chain = $hc else . end
    | if ($sw == 1 and .scans == null) then .scans = {emdash: true} else . end
    | if $pw == "-" then del(.profile) elif $pw != "" then .profile = $pw else . end' "$SDD" > "$TMP"; then
  rm -f "$TMP"
  die "[ST-WRITE-FAILED] the hooks were refreshed but recording the plugin version in $SDD_SHOWN failed. $CFG_REMEDY" "run jq . .claude/sdd.json to see why jq cannot rewrite it, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
fi
if ! [[ -s "$TMP" ]] \
   || ! jq -e -s --arg v "$V_WRITE" --argjson g "$GATES_WRITE" --arg ab "$AUDIT_BASELINE_WRITE" --arg hc "$CHAIN_WRITE" --argjson sw "$SCANS_WRITE" --arg pw "$PROFILE_WRITE" 'length == 1 and (.[0] | type == "object") and ($v == "" or .[0].plugin.version == $v) and ($g == 0 or ((.[0].gates | type) == "object" and all(.[0].gates.commit, .[0].gates.close, .[0].gates.push; type == "string"))) and ($ab == "" or
 (.[0].audit.baseline == $ab)) and ($hc == "" or (.[0].hooks_chain == $hc))
      and ($sw == 0 or .[0].scans.emdash == true)
      and ($pw == "" or ($pw == "-" and (.[0] | has("profile") | not)) or .[0].profile == $pw)' "$TMP" >/dev/null 2>&1; then
  rm -f "$TMP"
  die "[ST-WRITE-FAILED] the hooks were refreshed but the rewritten $SDD_SHOWN did not read back as one JSON object recording plugin $PLUGIN_VERSION, so the old file is left in place untouched (a gate_command that is not a string, or a jq that wrote something else). $CFG_REMEDY" "make gate_command in .claude/sdd.json one string where it is not, else run jq --version to see the failure, then run /setlist-sdd:upgrade$RF_GROW_WORD again."
fi
{ setlist_keep_line_ends "$SDD" "$TMP" && RF_CFG_BLOB="$(git hash-object --no-filters -- "$TMP" 2>/dev/null)" && if cmp -s "$TMP" "$SDD"; then rm -f "$TMP"; else mv "$TMP" "$SDD"; fi; } \
  || { rm -f "$TMP"; die "[ST-WRITE-FAILED] the hooks and the git-hook boundary were delivered, but writing the recorded plugin version to $SDD_SHOWN failed. $CFG_REMEDY" "check that .claude/sdd.json is writable (ls -l .claude/sdd.json), then run /setlist-sdd:upgrade$RF_GROW_WORD again."; }
CO_FAILED=""
if [[ -f "$CO_SRC" && ! -e "$CO_DEST" && ! -L "$CO_DEST" && -z "$CO_PROJECT" && "$CO_LEFT" -eq 0 ]]; then
  mkdir -p "$INSTANCE/.github" # fail-open-ok: the guarded delivery below reports the failure by name
  if ADV_NOTE="$(setlist_deliver_file "$CO_SRC" "$INSTANCE" ".github/CODEOWNERS")"; then [[ -z "$ADV_NOTE" ]] || printf 'refresh-instance.sh: %s\n' "$ADV_NOTE"
  else CO_FAILED="${ADV_NOTE:-the copy failed}"; RS_NEW="${RS_NEW/.github\/CODEOWNERS$'\n'/}"; fi # said once the record is written
fi
if [[ -n "$RS_OWN$RS_NEW" ]]; then
  RS_TMP="$RS_REC.refresh.$$"; RS_OK=yes; RS_SAID=""; RS_DONE=""
  jq --arg v "$PLUGIN_VERSION" '.plugin_version = $v' "$RS_REC" > "$RS_TMP" 2>/dev/null || RS_OK=no
  RF_ASK=(); while IFS= read -r __p; do RF_ASK+=("$__p"); done <<< "$RS_OWN$RS_NEW"; rf_blobs_read "${RF_ASK[@]}" # every file is written by now
  while IFS= read -r __p; do
    [[ -n "$__p" && "$RS_OK" == yes && -f "$INSTANCE/$__p" && ! -L "$INSTANCE/$__p" ]] || continue
    __b="$(rf_wrote_blob "$__p")" || { [[ $? -eq 1 ]] || RS_OK=no; continue; }
    [[ "$(jq -r --arg p "$__p" '.files[$p] // empty' "$RS_TMP" 2>/dev/null)" != "$__b" ]] || continue
    { jq --arg p "$__p" --arg b "$__b" '.files[$p] = $b' "$RS_TMP" > "$RS_TMP.n" && mv "$RS_TMP.n" "$RS_TMP"; } 2>/dev/null || RS_OK=no
    if [[ $'\n'"$RS_LATE" == *$'\n'"$__p"$'\n'* ]]; then RS_DONE="$RS_DONE $__p"; else RS_SAID="$RS_SAID $__p"; fi
  done <<< "$RS_OWN$RS_NEW"
  while IFS= read -r __d; do
    [[ -n "$__d" && "$RS_OK" == yes && -d "$INSTANCE/$__d" && ! -L "$INSTANCE/$__d" ]] || continue
    { jq --arg d "$__d" '.dirs = ((.dirs + [$d]) | unique)' "$RS_TMP" > "$RS_TMP.n" && mv "$RS_TMP.n" "$RS_TMP"; } 2>/dev/null || RS_OK=no
  done <<< "$RS_DIRS"
  if [[ "$RS_OK" == yes && -z "$RS_SAID$RS_DONE" ]]; then rm -f "$RS_TMP"; RS_OWN=""; RS_NEW=""; fi
fi
if [[ -n "$RS_OWN$RS_NEW" ]]; then
  { [[ "$RS_OK" == yes ]] && jq -e '.record == 1 and (.files | type) == "object" and (.dirs | type) == "array"' "$RS_TMP" >/dev/null 2>&1 \
    && mv "$RS_TMP" "$RS_REC"; } \
    || { rm -f "$RS_TMP" "$RS_TMP.n"; die "[ST-WRITE-FAILED] could not record the refreshed bytes in .claude/stamp-record.json; the hooks and the version are refreshed, and the old record is left in place." "run jq . .claude/stamp-record.json to see why jq cannot rewrite it, then run /setlist-sdd:upgrade again."; }
  [[ -z "$RS_SAID" ]] || { printf 'refresh-instance.sh: .claude/stamp-record.json now names the bytes these files hold after this run:\n'; slh_say_items 1 "  " "${RS_SAID// /$'\n'}"; }
  [[ -z "$RS_DONE" ]] || { printf 'refresh-instance.sh: finished what an earlier refresh left undone: .claude/stamp-record.json now names the bytes it had delivered to these files:\n'; slh_say_items 1 "  " "${RS_DONE// /$'\n'}"; }
fi
[[ -z "$CO_FAILED" ]] \
  || die "[ST-WRITE-FAILED] could not deliver the ownership file to .github/CODEOWNERS: $CO_FAILED. The rest of this refresh is written." "remove or repair the path the reason names, then run /setlist-sdd:upgrade again."
rf_note_done

[[ "$SCANS_WRITE" -eq 1 ]] && printf 'refresh-instance.sh: wrote "scans": {"emdash": true} to %s, so the em-dash scan this instance had stays on; commit it with the migration, since a branch reads its own copy.\n' "$SDD_SHOWN"
[[ "$GATES_WRITE" -eq 1 ]] && printf 'refresh-instance.sh: wrote the gates block to %s (commit empty; close and push the single gate_command), the shape the hooks already read for an absent block.\n' "$SDD_SHOWN"
[[ -n "$AUDIT_BASELINE_WRITE" ]] && printf 'refresh-instance.sh: recorded audit.baseline in %s:\n  %s\nThe trunk audit judges this history from that commit, the first this instance was governed at.\n' "$SDD_SHOWN" "$(setlist_shown short "$AUDIT_BASELINE_WRITE")"
[[ -z "$PROFILE_WRITE" ]] || printf 'refresh-instance.sh: the profile is now %s: %s %s; commit it with the delivered files.\n' "$PROFILE" "$([[ "$PROFILE_WRITE" == - ]] && printf 'removed "profile" from' || printf 'recorded "profile": "%s" in' "$PROFILE_WRITE")" "$SDD_SHOWN"
if [[ "$RF_WROTE_N" -eq 0 ]]; then SUM="no file to write: the $RF_N files this plugin delivers here held its bytes already"
else printf 'refresh-instance.sh: wrote:\n'; slh_say_items 1 "  " "${RF_WROTE//, /$'\n'}"
  SUM="$RF_WROTE_N of the $RF_N files this plugin delivers here were written$([[ "$RF_WROTE_N" -eq "$RF_N" ]] || printf ', and the rest held its bytes already')"; fi
if [[ -n "$GITHOOKS_SKIP_NOTE" ]]; then SUM="$SUM; core.hooksPath and merge.ff were NOT touched (see above)"
else SUM="$SUM; ${RF_SET:-core.hooksPath and merge.ff were NOT set (see the WARNING above)}"; fi
[[ -z "$V_WRITE" ]] || SUM="$SUM; plugin $V_WRITE $([[ "${RECORDED:-}" == "$V_WRITE" ]] && printf 'stood recorded already in' || printf 'is now recorded in') $SDD_SHOWN"
slh_say_items 1 "refresh-instance.sh: " "${SUM//; /.$'\n'}."
if [[ -z "$GITHOOKS_SKIP_NOTE" ]]; then
  if [[ "$CHAIN_MODE" -eq 1 && -n "$CHAIN_KEPT" ]]; then printf 'refresh-instance.sh: KEPT the recorded "hooks_chain" (%s) in .claude/sdd.json, not rewritten to the layer this clone ran from (%s): a recorded chain is the team\047s, and each Setlist git hook runs the recorded layer after its own verdict%s. Change it by hand if this clone is right.\n' "$(setlist_shown path "$CHAIN_KEPT")" "$FOREIGN_HOOKSPATH_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}"
  elif [[ "$CHAIN_MODE" -eq 1 ]]; then printf 'refresh-instance.sh: CHAINED the hook layer that ran from %s (foreign: %s): it is recorded as "hooks_chain" in .claude/sdd.json, and each Setlist git hook runs its hook of the same name after its own verdict%s. '\
'Commit .claude/sdd.json%s with the migration.\n' "$FOREIGN_HOOKSPATH_SHOWN" "$FOREIGN_HOOK_NAMES_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}" "${CHAIN_NAMES:+ and those .githooks files}"; fi
fi
if [[ -n "$V_NOT" ]]; then
  __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
  if [[ "${RECORDED:-}" == "$PLUGIN_VERSION" ]]; then
    slh_line_next ".claude/sdd.json KEPT the version it records (%n): %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Next: put this plugin's copies of those files in place (the notes above say how), then run /setlist-sdd:upgrade again." "$RECORDED" "$V_NOT"
  else
    slh_line_next ".claude/sdd.json KEPT the version it records (%n), not plugin %n: %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Next: put this plugin's copies of those files in place (the notes above say how), then run /setlist-sdd:upgrade again." "${RECORDED:-none}" "$PLUGIN_VERSION" "$V_NOT"
  fi
  if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
  printf 'refresh-instance.sh [SLH-VERSION-UNRECORDED]: %s\nNext: %s\n' "$SLH_LINE" "$SLH_NEXT" >&2
fi
rf_offer_audit
printf 'Hooks load at session start, so the refreshed gates bind from the NEXT session onward.\n'

[[ "$LINKED_ARMED" -eq 0 ]] || GITHOOKS_SKIP_NOTE=""
if [[ -n "$WIRING_GAPS" || -n "$GITHOOKS_SKIP_NOTE" || -n "$V_NOT" ]]; then
  [[ -n "$WIRING_GAPS" ]] && printf '\n' >&2 \
    && slh_say 2 refresh-instance.sh "[ST-REFRESH-INCOMPLETE] INCOMPLETE: the hooks are current but .claude/settings.json still needs the edit(s) named above. The file carries your own settings, so this script will not rewrite it. Next: make the edit(s) named above in .claude/settings.json by hand, then run the refresh again until it exits 0."
  [[ -n "$GITHOOKS_SKIP_NOTE" ]] && printf '\n' >&2 \
    && slh_say 2 refresh-instance.sh "[ST-REFRESH-INCOMPLETE] INCOMPLETE: the git-hook boundary is NOT in force here (see the NOT ARMED note above). Next: in a linked worktree, run /setlist-sdd:upgrade from the main worktree (and, if this prints again, set core.hooksPath to .githooks and merge.ff to false in the last file git config --show-origin --list names for each here, or with git config where it names none); below the top of a repository, make the instance its own repository."
  exit 3
fi
