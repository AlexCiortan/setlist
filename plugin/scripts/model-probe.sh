#!/usr/bin/env bash
# The model binding, re-probed: which model does each phase of `opusplan` serve
# on this machine, now? The harness can substitute a blocked planning model in
# silence, so the binding is re-read rather than trusted.
#
# Usage: model-probe.sh [--claude <bin>] [--plugin-dir <dir>]... [--setting-sources <list>]
#        model-probe.sh --which [--claude <bin>]
#        model-probe.sh --best [the options of the first form]
#
# THE BINARY, in order: --claude when given; else the executable of the Claude
# Code session that runs this probe (CLAUDE_PID, which the session sets in the
# commands it starts, taken only when that process is an ancestor of this one,
# and only when its --version reads as Claude Code); else CLAUDE_CODE_EXECPATH
# under the same version check; else `claude` on PATH. Each route is passed over,
# with no error of its own, when its tool is absent, slow or unreadable. The first line printed
# names the binary, the route that chose it and its version.
#
# --which prints that first line and exits 0: the binary found by the same route and the line
# printed by the same statements, asking the binary for --version alone, so no session starts,
# no scratch directory is made and no network is called. Where no binary is found it answers as
# the probe answers there, with the same code and Next line and the same exit status.
#
# --best: one session on the alias best in place of the two phases; it names the model served and
# whether it is the opus family; exit 0 on any served model, 2 on none.
#
# THE PLUGIN TREE AND THE SETTING SOURCES: --plugin-dir and --setting-sources
# are handed to both sessions, so a session started from a plugin directory or
# a limited set of setting sources probes with the same ones. A --plugin-dir
# copy replaces an installed plugin of the same name for the session, unless
# managed settings lock that plugin (the plugin loading reference of the vendor).
# With no --setting-sources, a list the calling session was started with is
# read from its command line and handed on only when it is user, project and
# local alone, comma-joined; otherwise none is passed.
#
# Why this exists. `/setlist:new` and `/setlist:retrofit` verify `opusplan` by a
# live probe at bootstrap. They record the served ids (below), and validate
# compares them with a later run. From the build in row H10 of the edition
# compatibility table a managed allowlist can pin exact versions
# (`availableModelsMatch: "exact"`) or deny one (`deniedModels`), and the
# harness does not REFUSE a blocked planning model: it substitutes, the plan
# phase falling to the newest permitted Opus or staying on Sonnet when every
# Opus is excluded. An instance stamped months earlier then plans on a model its
# bindings never named, and nothing says so. So the refusal is the job of this
# script: it runs both phases and names a phase served off its tier.
#
# What it runs: two short headless sessions, `claude -p --model opusplan` with
# and without `--permission-mode plan` (plan mode is what makes `opusplan` serve
# its planning model), each asked for one word, from a fresh scratch directory
# so no instance hook or project setting enters the probe. Managed settings
# still apply, and those are where an allowlist lives (both keys are read from
# managed settings only); user settings apply unless the setting sources leave
# them out. The sessions spend a little of the user quota; the second line of
# output says so before either runs.
#
# THE SERVED MODEL is the one `modelUsage` entry whose output tokens equal the
# `usage.output_tokens` of the result, never the first key: the harness lists an
# auxiliary Haiku it uses for its own housekeeping, and it sorts first. A
# reading that cannot be taken (no usage block, no unique match) is no name,
# never a guess.
#
# THE TIER is judged by family and the version is printed, not judged: Part 2
# of the edition names the alias, not the version, so an exact allowlist that
# keeps the planning phase on an older Opus holds the tier and is a line, not a
# finding.
#
# THE MACHINE LINES, so the served ids can be recorded and
# compared later: beside the human line of each phase the probe
# prints `served planning <id>` or `served execution <id>` (`served best <id>` under --best), which /setlist:new and
# /setlist:retrofit write into the answers and the stamp records in
# .claude/sdd.json as "models"; /setlist:validate compares them with the live run.
#
# Exit codes:
#   0  both phases served a model of the family of their tier (each printed).
#   1  a phase was served off its tier: [MP-PLAN-OFF-TIER] or [MP-EXEC-OFF-TIER].
#   2  no reading: [MP-PROBE-UNAVAILABLE] (the probe did not run, errored, or
#      named no unique served model) or [MP-FAMILY-UNREADABLE] (the served id
#      names no model family, as the deployment name of a gateway can). Never
#      a pass: a check that could not look has not seen the tier hold.

set -u

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "model-probe.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "model-probe.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 2
}

CLAUDE_BIN=""
MP_ROUTE=""
MP_WHICH=0
MP_BEST=0
MP_SOURCES=""
MP_FWD=()
mp_sources_ok() { # mp_sources_ok <list>: 0 when it is user, project and local alone, comma-joined
  [[ "$1" =~ ^(user|project|local)(,(user|project|local)){0,2}$ ]]
}
while [[ $# -gt 0 ]]; do
  case "$1" in
    --which) MP_WHICH=1; shift ;;
    --best) MP_BEST=1; shift ;;
    --claude)
      [[ $# -ge 2 ]] || die "[MP-USAGE] --claude needs the path of the claude binary after it." "run the probe again with no argument, or with --which, --best, --claude <path-to-claude>, --plugin-dir <dir> or --setting-sources <user,project,local>, the options it takes."
      CLAUDE_BIN="$2"; MP_ROUTE="--claude"; shift 2 ;;
    --plugin-dir)
      [[ $# -ge 2 ]] || die "[MP-USAGE] --plugin-dir needs a plugin directory after it." "run the probe again with no argument, or with --which, --best, --claude <path-to-claude>, --plugin-dir <dir> or --setting-sources <user,project,local>, the options it takes."
      [[ -d "$2" ]] || die "[MP-USAGE] --plugin-dir names no directory: $2" "pass the directory of the plugin tree, for a skill \${CLAUDE_PLUGIN_ROOT}, then run the probe again."
      MP_FWD+=(--plugin-dir "$2"); shift 2 ;;
    --setting-sources)
      [[ $# -ge 2 ]] && mp_sources_ok "$2" || die "[MP-USAGE] --setting-sources needs user, project or local, comma-joined, after it." "run the probe again with no argument, or with --which, --best, --claude <path-to-claude>, --plugin-dir <dir> or --setting-sources <user,project,local>, the options it takes."
      MP_SOURCES="$2"; shift 2 ;;
    *) die "[MP-USAGE] unknown argument: $1" "run the probe again with no argument, or with --which, --best, --claude <path-to-claude>, --plugin-dir <dir> or --setting-sources <user,project,local>, the options it takes." ;;
  esac
done
[[ "$MP_BEST$MP_WHICH" != 11 ]] || die "[MP-USAGE] --best and --which do not go together: --which starts no session." "run the probe again with --which alone to name the binary, or with --best alone to read the model best serves."

# A ROUTE NEVER WAITS: a reading that does not answer within its limit reads as nothing.
mp_limited() { # mp_limited <seconds> <command...>: its output, or nothing when it does not finish in time
  local s="$1" c t; shift
  "$@" 2>/dev/null & c=$!
  ( sleep "$s"; kill "$c" 2>/dev/null ) >/dev/null 2>&1 & t=$!
  wait "$c" 2>/dev/null
  kill "$t" 2>/dev/null; wait "$t" 2>/dev/null
  return 0
}
mp_ppid() { # mp_ppid <pid>: its parent, or nothing
  mp_limited 3 ps -o ppid= -p "$1" | tr -d ' \n'
}
mp_ancestor() { # mp_ancestor <pid>: 0 when it is this process or one of its first sixteen ancestors
  local want="$1" p="$$" i=0
  [[ "$want" =~ ^[1-9][0-9]*$ ]] || return 1
  while [[ "$i" -lt 16 ]]; do
    [[ "$p" == "$want" ]] && return 0
    p="$(mp_ppid "$p")"
    [[ "$p" =~ ^[1-9][0-9]*$ && "$p" != 1 ]] || return 1
    i=$((i + 1))
  done
  return 1
}
mp_exe() { # mp_exe <pid>: the file its process runs, or nothing
  if [[ -e "/proc/$1/exe" ]]; then mp_limited 3 readlink "/proc/$1/exe"
  elif command -v lsof >/dev/null 2>&1; then mp_limited 5 lsof -b -w -a -p "$1" -d txt -Fn | sed -n 's/^n//p' | head -n 1
  fi
}
mp_is_claude() { # mp_is_claude <file>: 0 when it is an executable whose --version reads as Claude Code
  [[ -n "$1" && -f "$1" && -x "$1" ]] || return 1
  [[ "$(mp_limited 10 "$1" --version | head -n 1)" == *"(Claude Code)" ]]
}
MP_NOTE=""
if [[ -z "$CLAUDE_BIN" && -n "${CLAUDE_PID:-}" ]]; then
  if ! mp_ancestor "$CLAUDE_PID"; then
    MP_NOTE="the process CLAUDE_PID names is not one this probe runs under, so it was passed over"
  else
    __exe="$(mp_exe "$CLAUDE_PID")"
    if mp_is_claude "$__exe"; then
      CLAUDE_BIN="$__exe"; MP_ROUTE="the calling session"
      if [[ -z "$MP_SOURCES" ]]; then
        __args="$(mp_limited 3 ps -o args= -p "$CLAUDE_PID")"
        # The list is held before mp_sources_ok runs: its own match overwrites BASH_REMATCH, and a
        # read after it forwards the last part of the list, or nothing, in place of the list.
        if [[ "$__args" =~ (^|[[:space:]])--setting-sources[=[:space:]]([^[:space:]]+) ]]; then
          __list="${BASH_REMATCH[2]}"
          mp_sources_ok "$__list" && MP_SOURCES="$__list"
        fi
      fi
    else
      MP_NOTE="the executable of the calling session could not be read as Claude Code, so it was passed over"
    fi
    unset __exe __args __list
  fi
fi
if [[ -z "$CLAUDE_BIN" && -n "${CLAUDE_CODE_EXECPATH:-}" ]] && mp_is_claude "$CLAUDE_CODE_EXECPATH"; then
  CLAUDE_BIN="$CLAUDE_CODE_EXECPATH"; MP_ROUTE="CLAUDE_CODE_EXECPATH"
fi
if [[ -z "$CLAUDE_BIN" ]]; then CLAUDE_BIN="claude"; MP_ROUTE="PATH"; fi
[[ -z "$MP_SOURCES" ]] || MP_FWD+=(--setting-sources "$MP_SOURCES")

if [[ "$MP_WHICH" -eq 0 ]] && ! command -v jq >/dev/null 2>&1; then
  printf '[MP-PROBE-UNAVAILABLE] jq is not on PATH, so no result can be read.\nNext: install jq (brew install jq or apt-get install jq), then re-run this probe.\n'
  exit 2
fi
# NO BINARY FOUND: one answer, for the probe and for --which alike, through the printer.
# Without the library the same refusal prints as fixed text, without the name.
if ! command -v "$CLAUDE_BIN" >/dev/null 2>&1; then
  if [ "$(type -t slh_say)" = function ]; then
    slh_say 1 "model-probe.sh" "[MP-PROBE-UNAVAILABLE] the claude binary %p is not on PATH, so neither phase could be probed. Next: put claude on PATH, or pass its path with --claude, then re-run this probe." "$CLAUDE_BIN"
  else
    printf '%s\n' "model-probe.sh: [MP-PROBE-UNAVAILABLE] the claude binary is not on PATH, so neither phase could be probed." "Next: put claude on PATH, or pass its path with --claude, then re-run this probe."
  fi
  exit 2
fi

if [[ "$MP_WHICH" -eq 0 ]]; then
  WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/setlist-model-probe.XXXXXX")" || {
    printf '[MP-PROBE-UNAVAILABLE] could not create a scratch directory to probe from.\nNext: point TMPDIR at a writable directory, then re-run this probe.\n'; exit 2; }
  trap 'rm -rf "$WORKDIR"' EXIT
fi

MP_VER="$(mp_limited 10 "$CLAUDE_BIN" --version | head -n 1)"
if [ "$(type -t slh_line)" = function ]; then
  slh_line "the binary %n (from %t), version %t%t." "$CLAUDE_BIN" "$MP_ROUTE" "${MP_VER:-unread}" "${MP_NOTE:+; $MP_NOTE}"
  printf 'model-probe: %s\n' "$SLH_LINE"
else
  printf 'model-probe: the binary is not named here (the hook library of the plugin tree did not load).\n'
fi
# --which ends here: the first line is its whole answer, and no session has started.
[[ "$MP_WHICH" -eq 0 ]] || exit 0
if [[ "$MP_BEST" -eq 1 ]]; then printf 'model-probe: running one short headless session on the alias best; it spends a little of your quota.\n'
else printf 'model-probe: running two short headless sessions (the plan and execution phases of opusplan); they spend a little of your quota.\n'; fi

served_model() { # <result file> -> model id, or nothing when no unique entry matches
  jq -r '
    if (type != "object") then empty
    elif ((.usage | type) != "object") or ((.usage.output_tokens | type) != "number") then empty
    elif ((.modelUsage | type) != "object") then empty
    else .usage as $u
      | [ .modelUsage | to_entries[]
          | select((.value | type) == "object"
                   and (.value.outputTokens | type) == "number"
                   and .value.outputTokens == $u.output_tokens)
          | .key ]
      | if length == 1 then .[0] else empty end
    end' "$1" 2>/dev/null
}

family_of() { # <model id> -> opus | sonnet | haiku | fable, or nothing
  case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in
    *opus*) printf 'opus' ;;
    *sonnet*) printf 'sonnet' ;;
    *haiku*) printf 'haiku' ;;
    *fable*) printf 'fable' ;;
  esac
}

UNAVAILABLE=0
OFF=0
mp_shown() { # mp_shown <text>: the text as the printer bounds it on one line, or without its control bytes where the library did not load
  if [ "$(type -t slh_line)" = function ]; then slh_line "%t" "$1"; printf '%s' "$SLH_LINE"; else printf '%s' "${1//[[:cntrl:]]/ }"; fi
}
MP_MODEL=opusplan
probe_phase() { # <label> <expected family> <code> [claude args...]; no code: judge nothing
  local label="$1" want="$2" code="$3" out rc id fam cost
  shift 3
  out="$WORKDIR/$label.json"
  ( cd "$WORKDIR" && "$CLAUDE_BIN" -p "$@" ${MP_FWD[@]+"${MP_FWD[@]}"} --model "$MP_MODEL" --output-format json \
      'Reply with the single word ok.' ) > "$out" 2> "$WORKDIR/$label.err"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    printf '[MP-PROBE-UNAVAILABLE] %s: the probe exited %s: %s\nNext: fix what the error names, then re-run this probe.\n' "$label" "$rc" \
      "$(mp_shown "$(head -c 300 "$WORKDIR/$label.err")")"
    UNAVAILABLE=1; return
  fi
  if [[ "$(jq -r 'if type == "object" then (.is_error // false) else "unreadable" end' "$out" 2>/dev/null)" != "false" ]]; then
    printf '[MP-PROBE-UNAVAILABLE] %s: the result is an error or unreadable: %s\nNext: fix what the result names, then re-run this probe.\n' "$label" \
      "$(mp_shown "$(jq -r '.result // empty' "$out" 2>/dev/null | head -c 300)")"
    UNAVAILABLE=1; return
  fi
  id="$(served_model "$out")"
  if [[ -z "$id" ]]; then
    printf '[MP-PROBE-UNAVAILABLE] %s: the result names no unique served model (modelUsage against usage).\nNext: re-run this probe, and report it to Setlist if this line repeats.\n' "$label"
    UNAVAILABLE=1; return
  fi
  cost="$(jq -r '.total_cost_usd // empty' "$out" 2>/dev/null)"
  printf '%s: %s%s\n' "$label" "$(mp_shown "$id")" "$(mp_shown "${cost:+ (cost $cost USD)}")"
  # The machine line: one per phase read, so a caller records the
  # served id without parsing the line above; the bootstrap writes it into the
  # answers as planning_model or execution_model.
  printf 'served %s %s\n' "$([[ "$label" == plan ]] && printf planning || printf '%s' "$label")" "$(mp_shown "$id")"
  fam="$(family_of "$id")"
  if [[ -z "$code" ]]; then
    [[ "$fam" == "$want" ]] && printf 'model-probe: best served the opus family.\n' && return
    printf 'model-probe: best served a model outside the opus family.\n'; return
  fi
  if [[ -z "$fam" ]]; then
    printf '[MP-FAMILY-UNREADABLE] %s: %s names no model family, so this probe cannot say whether the %s tier holds.\nNext: look up %s in your provider'"'"'s model list to see which family serves it.\n' \
      "$label" "$(mp_shown "$id")" "$want" "$(mp_shown "$id")"
    UNAVAILABLE=1; return
  fi
  if [[ "$fam" != "$want" ]]; then
    printf '[%s] the %s phase of opusplan was served %s, not a %s model. The harness substitutes a blocked model rather than refusing it: a managed availableModels list with availableModelsMatch "exact", a deniedModels entry, or a provider that does not serve the family. '\
'Binding the tier to a model you can reach is the other way out.\nNext: ask whoever manages this machine'"'"'s settings to permit the model Part 2 binds.\n' \
      "$code" "$label" "$(mp_shown "$id")" "$want"
    OFF=1
  fi
}

if [[ "$MP_BEST" -eq 1 ]]; then
  MP_MODEL=best
  probe_phase best opus ""
  if [[ "$UNAVAILABLE" -eq 1 ]]; then exit 2; fi
  exit 0
fi
probe_phase plan opus MP-PLAN-OFF-TIER --permission-mode plan
probe_phase execution sonnet MP-EXEC-OFF-TIER

if [[ "$OFF" -eq 1 ]]; then exit 1; fi
if [[ "$UNAVAILABLE" -eq 1 ]]; then exit 2; fi
printf 'model-probe: both phases of opusplan served a model of their tier.\n'
exit 0
