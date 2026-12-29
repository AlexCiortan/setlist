#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -u

advise() { # advise <code> <reason>
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":%s},"setlistAdvisory":{"gate":"scope","verdict":"deny","code":%s,"reason":%s}}\n' \
    "$(printf 'setlist scope hook (advisory; the write proceeds): %s' "$2" | jq -Rs .)" \
    "$(printf '%s' "$1" | jq -Rs .)" \
    "$(printf '%s' "$2" | jq -Rs .)"
  # fail-open-ok: the gate is advisory by design as of 2026-08-04. It has
  exit 0
}
deny() { advise "$@"; }

advise_literal() { # advise_literal <code> <fixed reason>
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"setlist scope hook (advisory; the write proceeds): %s"},"setlistAdvisory":{"gate":"scope","verdict":"deny","code":"%s","reason":"%s"}}\n' "$2" "$1" "$2"
  # fail-open-ok: advisory by design; see advise() above.
  exit 0
}
deny_literal() { advise_literal "$@"; }

# caller pays no subshell. LOCKSTEP: byte-identical in scope-hook.sh and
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
# or Cygwin, where slh_path_norm writes one; elsewhere C:/x stays relative. LOCKSTEP too.
slh_path_abs() { case "$1" in /*) return 0 ;; [A-Za-z]:/*) case "${OSTYPE:-}" in msys*|cygwin*) return 0 ;; esac ;; esac; return 1; }
# THE TEXT BOUND, the hook library function of the same name byte for byte (the suite holds the two identical): a
slh_bound_text() { # slh_bound_text <value>: its control bytes, escapes, C1 controls, directional and line controls gone
  local v="$1" w
  v="${v//$'\n'/ }"; v="${v//$'\r'/ }"; v="${v//$'\t'/ }"
  if w="$(printf '%s' "$v" | LC_ALL=C tr -d '\000-\037\177' 2>/dev/null && printf '|')"; then v="${w%|}"; else v="$(LC_ALL=C; printf '%s|' "${v//[[:cntrl:]]/}")"; v="${v%|}"; fi
  v="$(LC_ALL=C; while :; do w="$v"; v="${v//$'\302'[$'\200'-$'\237']/}"; v="${v//$'\342\200'[$'\216'$'\217'$'\250'$'\251'$'\252'-$'\256']/}"; v="${v//$'\342\201'[$'\246'-$'\251']/}"; v="${v//$'\330\234'/}"; [ "$v" = "$w" ] && break; done; printf '%s|' "$v")"
  printf '%s' "${v%|}"
}
sh_text() { SH_TEXT="$1"; [[ "$1" != *[!\ -~]* ]] || SH_TEXT="$(slh_bound_text "$1")"; } # sh_text <value> -> SH_TEXT
IFS= read -r -d '' INPUT || true
PROJ_GIVEN="${CLAUDE_PROJECT_DIR:-.}"
PROJ_GIVEN="${PROJ_GIVEN%/}"
slh_path_norm "$PROJ_GIVEN"; PROJ_GIVEN="$SLH_PATH_NORMED"
PROJ="$(cd "$PROJ_GIVEN" && pwd)"
SDD_JSON="$PROJ/.claude/sdd.json"

# fail-open-ok: no sdd.json means no framework contract to enforce; gating a
[[ -f "$SDD_JSON" ]] || exit 0

case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
if ! command -v jq >/dev/null 2>&1; then
  deny_literal SH-NO-JQ "scope hook [SH-NO-JQ]: jq is not installed, so this gate cannot read .claude/sdd.json and cannot tell whether this write lands on the trunk. Install jq (apt-get install jq, brew install jq, or the package manager for this system), then retry. \
Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi
if [[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" != "x" ]]; then
  deny_literal SH-JQ-BROKEN "scope hook [SH-JQ-BROKEN]: jq is installed but does not work on this machine (it exits nonzero, or exits 0 and prints nothing), so this gate cannot read .claude/sdd.json and cannot tell whether this write lands on the trunk. Run jq --version to see the failure; a broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. \
Your .claude/sdd.json is not the problem. Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi

SH_TOOLCHAIN_BROKEN=""
_shp="$(printf 'x\n' | awk '{ print }' 2>/dev/null)" || _shp=""
[[ "$_shp" == "x" ]] || SH_TOOLCHAIN_BROKEN="awk"
if [[ -z "$SH_TOOLCHAIN_BROKEN" ]]; then
  _shp="$(printf 'x\n' | sed 's/x/y/' 2>/dev/null)" || _shp=""
  [[ "$_shp" == "y" ]] || SH_TOOLCHAIN_BROKEN="sed"
fi
if [[ -z "$SH_TOOLCHAIN_BROKEN" ]]; then
  _shp="$(printf 'x\n' | tr 'x' 'y' 2>/dev/null)" || _shp=""
  [[ "$_shp" == "y" ]] || SH_TOOLCHAIN_BROKEN="tr"
fi
if [[ -z "$SH_TOOLCHAIN_BROKEN" ]]; then
  _shp="$(printf 'x\n' | grep -E '^x$' 2>/dev/null)" || _shp=""
  [[ "$_shp" == "x" ]] || SH_TOOLCHAIN_BROKEN="grep"
fi
if [[ -n "$SH_TOOLCHAIN_BROKEN" ]]; then
  SH_TOOL_CAUSE="it is installed but does not work"; command -v "$SH_TOOLCHAIN_BROKEN" >/dev/null 2>&1 || SH_TOOL_CAUSE="it is not on the PATH"
  deny_literal SH-NO-TOOLCHAIN "scope hook [SH-NO-TOOLCHAIN]: $SH_TOOLCHAIN_BROKEN cannot be used here ($SH_TOOL_CAUSE), so this gate cannot normalise the path it is meant to check. \
Run '$SH_TOOLCHAIN_BROKEN --version' to see the failure; a broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi

if ! jq -e -s 'length == 1 and (.[0] | type == "object")' "$SDD_JSON" >/dev/null 2>&1; then
  deny_literal SH-SDD-SHAPE "scope hook [SH-SDD-SHAPE]: .claude/sdd.json is not a single JSON OBJECT (it does not parse, or it is an array, or it contains more than one document), so this gate cannot read the trunk name or the role paths and cannot tell whether this write lands on the trunk. Fix the file (jq -s . \
.claude/sdd.json shows both the syntax and how many documents it holds), then retry. Gates report their verdict and PERMIT: advisory since v1.7, so this warns and the git hooks are what refuse."
fi

SH_SCAFFOLDED="$(jq -r 'if (.scaffolded == null) then "off" elif (.scaffolded == true) then "on" elif (.scaffolded == false) then "off" else "shape" end' "$SDD_JSON" 2>/dev/null)" || SH_SCAFFOLDED=""
if [[ "$SH_SCAFFOLDED" == "shape" ]]; then
  deny_literal SH-SCAFFOLDED-SHAPE "scope hook [SH-SCAFFOLDED-SHAPE]: .claude/sdd.json has a scaffolded value that is present and is not a boolean, so this gate cannot tell whether the trunk rule is in force. Set scaffolded to true or false (a JSON boolean, not a quoted string). \
Gates report their verdict and PERMIT: advisory since v1.7, so this warns and the git hooks are what refuse."
fi
if [[ -z "$SH_SCAFFOLDED" ]]; then
  deny_literal SH-SCAFFOLDED-UNREADABLE "scope hook [SH-SCAFFOLDED-UNREADABLE]: the scaffolded flag in .claude/sdd.json could not be read (the reader returned no verdict), so whether the trunk rule is in force is not established and this hook cannot check the write. Check jq --version and jq . .claude/sdd.json. \
Gates report their verdict and PERMIT: advisory since v1.7, so this warns and the git hooks are what refuse."
fi
# fail-open-ok: pre-scaffold, the trunk rule is deliberately not yet in force.
[[ "$SH_SCAFFOLDED" == "on" ]] || exit 0

TRUNK="$(jq -r 'if (.trunk == null) then "main" elif ((.trunk | type) == "string" and (.trunk | length) > 0) then .trunk else "" end' "$SDD_JSON" 2>/dev/null)" # fail-open-ok: an unreadable value yields the empty string, which the check on the next line refuses
[[ -n "$TRUNK" ]] || deny SH-TRUNK-INVALID "scope hook [SH-TRUNK-INVALID]: .claude/sdd.json declares a \"trunk\" that is not a non-empty string, so the trunk this project protects cannot be determined and this hook cannot check the write. Set \"trunk\" to your trunk branch name (for example \"main\" or \"master\"), or remove the key to accept the default."

if [[ -n "$TRUNK" ]] && ! git -C "$PROJ" show-ref --verify --quiet "refs/heads/$TRUNK" 2>/dev/null; then
  TRUNK_FULL="$(git -C "$PROJ" rev-parse --symbolic-full-name "$TRUNK" 2>/dev/null || true)" # fail-open-ok: an unresolvable spelling leaves TRUNK unchanged and is refused below
  case "$TRUNK_FULL" in
    refs/heads/*)
      TRUNK="${TRUNK_FULL#refs/heads/}"
      ;;
    refs/remotes/*)
      TRUNK_CAND="${TRUNK_FULL#refs/remotes/}"
      TRUNK_CAND="${TRUNK_CAND#*/}"
      if git -C "$PROJ" show-ref --verify --quiet "refs/heads/$TRUNK_CAND" 2>/dev/null; then
        TRUNK="$TRUNK_CAND"
      fi
      ;;
  esac
  if ! git -C "$PROJ" show-ref --verify --quiet "refs/heads/$TRUNK" 2>/dev/null \
     && [[ -n "$(git -C "$PROJ" for-each-ref --count=1 refs/heads 2>/dev/null)" ]]; then
    SH_TS="$(LC_ALL=C; t="${TRUNK//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""
      [[ "$t" == "$TRUNK" ]] || e=" (characters outside a path set replaced with ?)"
      if [[ "${#t}" -gt 80 ]]; then t="${t:0:80}"; e="$e (cut at 80 characters)"; fi
      printf '"%s"%s' "$t" "$e")"
    deny SH-TRUNK-NOT-A-BRANCH "scope hook [SH-TRUNK-NOT-A-BRANCH]: .claude/sdd.json records trunk $SH_TS, which is not a local branch in this repository, so the trunk this project protects cannot be established and this hook cannot check the write. \
Record the plain branch NAME (for example \"main\"), not a ref path such as refs/remotes/origin/main, which names a remote-tracking ref rather than a local branch."
  fi
fi
canonical_branch() { # canonical_branch <name> -> the stored git spelling of it
  local name="$1" ci
  [[ -n "$name" ]] || return 0
  if git -C "$PROJ" for-each-ref --format='%(refname:lstrip=2)' refs/heads/ 2>/dev/null \
     | grep -qxF -- "$name"; then
    printf '%s' "$name"; return 0
  fi
  ci="$(git -C "$PROJ" for-each-ref --format='%(refname:lstrip=2)' refs/heads/ 2>/dev/null \
        | SH_CB_NAME="$name" awk 'tolower($0) == tolower(ENVIRON["SH_CB_NAME"]) { print; exit }')" # fail-open-ok: no match leaves this empty and the name is returned unchanged, which is the behaviour for any branch that is not a case variant
  if [[ -n "$ci" ]]; then printf '%s' "$ci"; return 0; fi
  printf '%s' "$name"
}
_shgit="$(git -C "$PROJ" rev-parse --git-dir 2>/dev/null)" || _shgit=""
if [[ -z "$_shgit" ]]; then
  deny_literal SH-NO-GIT "scope hook [SH-NO-GIT]: git is not usable here (it is missing, broken, or this is not a git repository), so this gate cannot tell which branch this write lands on. \
Run 'git rev-parse --git-dir' in this directory to see the failure; a missing binary, a broken dynamic library, a wrong-architecture build and a directory that is not a repository all look like this. \
Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi

BRANCH="$(git -C "$PROJ" symbolic-ref --quiet HEAD 2>/dev/null || true)" # fail-open-ok: a detached HEAD yields empty here exactly as it did before, and a detached HEAD is not the trunk
BRANCH="${BRANCH#refs/heads/}"
BRANCH="$(canonical_branch "$BRANCH")"
TRUNK="$(canonical_branch "$TRUNK")"
# fail-open-ok: off the trunk, writes are the point of a spec branch; this
[[ "$BRANCH" == "$TRUNK" ]] || exit 0

FILE_PATH="$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')"
slh_path_norm "$FILE_PATH"; FILE_PATH="$SLH_PATH_NORMED"
if [[ -z "$FILE_PATH" ]]; then
  sh_text "$TRUNK"
  deny SH-NO-PATH "scope hook [SH-NO-PATH]: this tool call carries neither file_path nor notebook_path, so the gate cannot tell whether the write lands on $SH_TEXT and will not guess. If the harness has changed its tool-input shape, update .claude/hooks/scope-hook.sh (and report it); removing this hook entry from .claude/settings.json is the deliberate way to work without the gate."
fi
if ! slh_path_abs "$FILE_PATH"; then
    SH_CWD="$(printf '%s' "$INPUT" | jq -r '.cwd // empty' 2>/dev/null)" || SH_CWD="" # fail-open-ok: an unreadable cwd leaves the root reading below, the behaviour before this read existed
    slh_path_norm "$SH_CWD"; SH_CWD="$SLH_PATH_NORMED"
    [[ -n "$SH_CWD" ]] && FILE_PATH="${SH_CWD%/}/$FILE_PATH"
fi

ROLES_WHY=""
if [[ "$(jq -r 'if (.roles == null) then "absent" elif ((.roles | type) == "object") then "ok" else "bad" end' "$SDD_JSON" 2>/dev/null)" == "bad" ]]; then
  ROLES_WHY='has a "roles" value that is not an object'
else
  ROLE_PATHS="$(jq -r 'if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string")' "$SDD_JSON")"
  [[ -n "$ROLE_PATHS" ]] || ROLES_WHY='declares "roles" but none of its values is a path string or a list of them'
  while IFS= read -r SH_R; do
    case "/$SH_R/" in */../*) ROLES_WHY='declares a role path with a .. segment, which names no directory any layer can match' ;; esac
    SH_RT="$SH_R"; while [[ "${SH_RT#./}" != "$SH_RT" ]]; do SH_RT="${SH_RT#./}"; done
    case "/$SH_RT/" in */./*) ROLES_WHY='declares a role path with a . segment after its start, which names no directory any layer can match' ;; esac
    case "$SH_R" in *'*'*|*'?'*|*'['*) ROLES_WHY='declares a role path with a glob character (* ? [), which the layers that read it would not agree about; name the directory itself' ;; esac
  done <<< "$ROLE_PATHS"
fi
if [[ -n "$ROLES_WHY" ]]; then
  deny SH-ROLES-SHAPE "scope hook [SH-ROLES-SHAPE]: .claude/sdd.json $ROLES_WHY, so the role paths this hook guards cannot be read and this hook cannot check the write. Set \"roles\" to an object whose values are paths, such as {\"src\": \"src\", \"tests\": \"tests\"}, or remove the key to accept the defaults."
fi

SH_DS=//; SH_S=/
REL="$FILE_PATH"; while [[ "$REL" == *//* ]]; do REL="${REL//$SH_DS/$SH_S}"; done
REL="${REL#"$PROJ"/}"
REL="${REL#"$PROJ_GIVEN"/}"
while [[ "$REL" == ./* ]]; do REL="${REL#./}"; done

lex_norm() { # lex_norm <relative-path> -> the same path with . and .. collapsed
  local p="$1" out="" seg
  local IFS=/
  for seg in $p; do
    case "$seg" in
      ''|.) continue ;;
      ..)   [[ -n "$out" ]] && out="${out%/*}" ;;
      *)    out="$out/$seg" ;;
    esac
  done
  printf '%s' "${out#/}"
}

canon_rel() { # canon_rel <path> -> path relative to the real project root
  local p="$1" d b missing="" real t n=0
  slh_path_abs "$p" || p="$PROJ/$p"
  while [[ -L "$p" && "$n" -lt 16 ]]; do
    t="$(readlink "$p" 2>/dev/null)" || break
    if slh_path_abs "$t"; then p="$t"; else p="$(dirname "$p")/$t"; fi
    n=$((n + 1))
  done
  d="$(dirname "$p")"; b="$(basename "$p")"
  while [[ ! -d "$d" && "$d" != "/" && "$d" != "." && -n "$d" ]]; do
    missing="$(basename "$d")/$missing"; d="$(dirname "$d")"
  done
  real="$(cd -P "$d" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s%s' "$real" "$missing" "$b"
}
PROJ_REAL="$(cd "$PROJ" 2>/dev/null && pwd -P || printf '%s' "$PROJ")" # fail-open-ok: an unreachable project dir falls back to the given path, and the string comparison below then behaves exactly as it did before canonicalisation existed rather than skipping the check
REL="$(lex_norm "$REL")"

REL_PHYS=""
CANON="$(canon_rel "$FILE_PATH" 2>/dev/null || true)" # fail-open-ok: a path that cannot be resolved leaves this empty, and the lexically normalised REL above is still checked against every role path below
[[ -n "$CANON" ]] && CANON="/$(lex_norm "$CANON")"
if [[ -n "$CANON" ]]; then
  case "$CANON" in
    "$PROJ_REAL"/*) REL_PHYS="${CANON#"$PROJ_REAL"/}" ;;
  esac
fi
case "/$FILE_PATH/" in
  */../*) [[ -n "$CANON" ]] && REL="$REL_PHYS" ;;
esac
# LOCKSTEP: scripts/trunk-audit.sh and setlist-hook-lib.sh normalise identically.
SH_FOLD_SEEN=""
sh_folds_case() { # sh_folds_case <role> -> rc 0 when the filesystem of the role directory folds case
  local n u dir="$PROJ_REAL/$1" ans
  while [[ ! -d "$dir" && "$dir" != "$PROJ_REAL" && "$dir" == "$PROJ_REAL"/* ]]; do dir="$(dirname "$dir")"; done
  [[ -d "$dir" ]] || dir="$PROJ_REAL"
  case "$SH_FOLD_SEEN" in
    *"|$dir=yes|"*) return 0 ;;
    *"|$dir=no|"*) return 1 ;;
  esac
  ans=no
  n=".setlist-case-probe.$$.${RANDOM:-0}"
  u="$(printf '%s' "$n" | LC_ALL=C tr '[:lower:]' '[:upper:]')"
  if ( : > "$dir/$n" ) 2>/dev/null; then
    [[ -e "$dir/$u" ]] && ans=yes
    rm -f "$dir/$n" 2>/dev/null
  fi
  SH_FOLD_SEEN="$SH_FOLD_SEEN|$dir=$ans|"
  [[ "$ans" == yes ]]
}
sh_lower() { # sh_lower <text> -> SH_LOWERED
  local s="$1" o="" c t u=ABCDEFGHIJKLMNOPQRSTUVWXYZ l=abcdefghijklmnopqrstuvwxyz
  while [[ -n "$s" ]]; do
    c="${s:0:1}"; s="${s:1}"
    case "$c" in [ABCDEFGHIJKLMNOPQRSTUVWXYZ]) t="${u%%"$c"*}"; c="${l:${#t}:1}" ;; esac
    o="$o$c"
  done
  SH_LOWERED="$o"
}
sh_lower "$REL"; REL_L="$SH_LOWERED"; sh_lower "$REL_PHYS"; REL_PHYS_L="$SH_LOWERED"
while IFS= read -r ROLE; do
  [[ -n "$ROLE" && "$ROLE" != "." ]] || continue
  while [[ "$ROLE" == ./* ]]; do ROLE="${ROLE#./}"; done
  while [[ "$ROLE" == *//* ]]; do ROLE="${ROLE//$SH_DS/$SH_S}"; done
  ROLE="${ROLE#/}"
  ROLE="${ROLE%/}"
  [[ -n "$ROLE" && "$ROLE" != "." ]] || continue
  sh_lower "$ROLE"; ROLE_L="$SH_LOWERED"
  if [[ "$REL" == "$ROLE"/* || "$REL" == "$ROLE" ]] \
     || [[ -n "$REL_PHYS" && ( "$REL_PHYS" == "$ROLE"/* || "$REL_PHYS" == "$ROLE" ) ]] \
     || { { [[ "$REL_L" == "$ROLE_L"/* || "$REL_L" == "$ROLE_L" ]] \
            || [[ -n "$REL_PHYS_L" && ( "$REL_PHYS_L" == "$ROLE_L"/* || "$REL_PHYS_L" == "$ROLE_L" ) ]]; } && sh_folds_case "$ROLE"; }; then
    sh_text "$TRUNK"
    deny SH-TRUNK-WRITE "[SH-TRUNK-WRITE] feature code never lands directly on $SH_TEXT; open a spec or chore branch via /setlist-sdd:checkpoint."
  fi
done <<< "$ROLE_PATHS"
link_capped() { # link_capped <path> -> 0 when it is still a link after the cap
  local p="$1" t n=0
  slh_path_abs "$p" || p="$PROJ/$p"
  while [[ -L "$p" && "$n" -lt 16 ]]; do
    t="$(readlink "$p" 2>/dev/null)" || return 1
    if slh_path_abs "$t"; then p="$t"; else p="$(dirname "$p")/$t"; fi
    n=$((n + 1))
  done
  [[ -L "$p" ]]
}
if link_capped "$FILE_PATH"; then
  advise SH-LINK-CAP "[SH-LINK-CAP] this path is still a symbolic link after sixteen links, so the scope gate stopped following it and judged what it had reached; a longer chain ending in a role path is not seen here. Shorten the chain, or write the file the link points at."
fi
# fail-open-ok: the write matched no role path; docs-only trunk writes are
exit 0
