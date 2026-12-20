#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Setlist scope hook: PreToolUse on matcher "Write|Edit|MultiEdit|NotebookEdit",
# stamped into the instance. (MultiEdit is absent from current Claude Code,
# folded into Edit; it stays in the matcher defensively for older harnesses,
# where matching a tool that never fires costs nothing and missing one that
# does costs the trunk. NotebookEdit is live and sends notebook_path, not
# file_path; both are read below.)
# Enforces Part 6: feature code never lands directly on the trunk branch
# (read from .claude/sdd.json, never assumed to be main).
# Output: one JSON object on stdout, exit 0 on every path; the reason reaches the
# agent through additionalContext. It answers no permission prompt.
# Requires jq: without jq the scaffolded flag, the trunk name, and the role
# paths all read empty, so every check would fall through and feature
# code could land on the trunk unchallenged. Because none of those facts are
# readable without jq, the jq-less path REPORTS rather than guesses: it emits
# the SH-NO-JQ code below (unbracketed here on purpose: the suite reads a
# bracketed code twice in this file as two denials sharing one code), whose
# own text says gates report their verdict and PERMIT, this hook being
# advisory, and the git hooks are what refuse.
# Bash is untouched, so the session can install jq and continue.
# Disable with a one-line edit: remove the entry of this hook from
# .claude/settings.json.

set -u

# THE scope ADVISES, IT DOES NOT VETO (the advisory-gate decision).
#
# ADVISORIES PERSUADE; HOOKS REFUSE. The reason below reaches the
# agent context (additionalContext, measured delivered on PreToolUse,
# row H7 of the compatibility table), and an agent that receives it may still judge the
# write harmless and proceed: a delivered warning is not an enforcement channel.
# What refuses is the git hooks themselves, at commit, merge and push, which run
# from the internal git state after argument parsing and ref resolution and, for cooperating use, have
# nothing left to spell around.
#
# THE PERMISSION PROMPT BELONGS TO THE USER. A PreToolUse hook that prints a
# permission decision ANSWERS the permission prompt of the user, which would approve
# every write this hook speaks about on behalf of the user. The hook prints no decision field and no decision reason on any
# path, so the harness asks the user exactly as it would with no hook at all, in
# whatever permission mode the user chose. Its verdict, its code and its reason
# are the advisory; the prompt answer belongs to the user.
#
# WHY, in one number. Roughly a fifth of shell command parser repairs introduce
# a new defect, a property of changing such a parser at all, not of any one
# change, and if the parsers could DENY, every one of those defects would be a
# release blocker.
#
# THE CONTRACT, frozen with the parsers:
#   hookSpecificOutput   {hookEventName: "PreToolUse", additionalContext} and
#                        nothing else: NO decision field and NO decision reason,
#                        so the permission prompt stays with the user.
#   additionalContext    the reason, prefixed, for the MODEL: documented as added
#                        to the Claude context beside the tool result, measured
#                        delivered on this event with no decision field (row H7
#                        of the compatibility table).
#   setlistAdvisory      {gate, verdict: deny|allow, code, reason}
# `systemMessage` is not used because it is measured never reaching the model.
# No decision reason is printed, because it would be the
# reason of an answer the hook does not give.
#
# `setlistAdvisory.verdict` is evidence about THIS layer only. Every
# guarantee-layer check binds to observed repository state instead, because a
# guarantee that asked the parser whether the parser was right would launder the
# verdict of the parser, one layer up.
# THE CODE BELONGS TO THE CALLER, NEVER READ BACK OUT OF THE REASON (as in
# the Stop hook). A code extracted with sed would go empty under a sed that exits 0
# printing nothing, and a code taken as the last bracketed token of the
# reason could be one the reason quoted: a reason can quote text from the repository itself,
# and the not-a-branch reason quotes the recorded trunk, so a trunk carrying a
# bracketed token would become setlistAdvisory.code. Each emitter takes the code
# as its first argument, and the reason keeps its own bracket, so a reader of
# either sees the same code. No sed and no scan: a quoted token never becomes
# the code, by construction.
advise() { # advise <code> <reason>
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":%s},"setlistAdvisory":{"gate":"scope","verdict":"deny","code":%s,"reason":%s}}\n' \
    "$(printf 'setlist scope hook (advisory; the write proceeds): %s' "$2" | jq -Rs .)" \
    "$(printf '%s' "$1" | jq -Rs .)" \
    "$(printf '%s' "$2" | jq -Rs .)"
  # fail-open-ok: the gate is advisory by design as of 2026-08-04. It has
  # reported its verdict, answered no permission prompt, and the session proceeds
  # as the permission mode of the user decides; the git hooks carry the guarantee.
  exit 0
}
deny() { advise "$@"; }

# Advise with a fixed literal reason, for the paths where jq is unavailable to escape one, so the text carries no double quote, backslash or newline.
advise_literal() { # advise_literal <code> <fixed reason>
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"setlist scope hook (advisory; the write proceeds): %s"},"setlistAdvisory":{"gate":"scope","verdict":"deny","code":"%s","reason":"%s"}}\n' "$2" "$1" "$2"
  # fail-open-ok: advisory by design; see advise() above.
  exit 0
}
deny_literal() { advise_literal "$@"; }

# THE WINDOWS SPELLINGS OF A PATH, READ AS ONE. Under Git Bash a
# path can arrive as C:\x\y, C:/x/y or /c/x/y (the Claude Code file_path and cwd,
# CLAUDE_PROJECT_DIR, the git --git-common-dir, a recorded core.hooksPath), and a reader
# that tested for a leading / would read the first two as relative and match nothing.
# Under MSYS or Cygwin (OSTYPE) all three become the native git spelling, C:/x/y, its
# backslashes read as separators: that is the one spelling whose `cd -P` answers the
# same form as the project root wherever a mount covers the path (Git Bash mounts
# the user Temp at /tmp, and `cd -P /c/...` there answers /c/..., `cd -P C:/...`
# answers /tmp/..., measured on the probe machine). A reader then treats a leading
# drive as absolute. On every other platform, and for every other path, the value
# comes back unchanged, because there "C:" is an ordinary directory name and a
# backslash an ordinary character. The result is left in SLH_PATH_NORMED, so a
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
# THE TEXT BOUND, the hook library function of the same name byte for byte (the suite holds the two identical): a
# value the repository chose is printed with its control bytes, escapes and directional controls gone. Reached only
# on a path that prints, and a value of printable ASCII is used as it is, with no fork.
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
sh_text() { SH_TEXT="$1"; [[ "$1" != *[!\ -~]* ]] || SH_TEXT="$(slh_bound_text "$1")"; } # sh_text <value> -> SH_TEXT
# THE INPUT IS READ BY THE SHELL, NOT BY cat, because a PATH without cat emptied the input and suppressed every deny at once.
IFS= read -r -d '' INPUT || true
# Normalize to an absolute path so the prefix strip below works whether file_path arrives absolute or relative (hooks run with cwd = project dir); the given and resolved forms are both kept, because they differ behind a symlink or a trailing slash.
PROJ_GIVEN="${CLAUDE_PROJECT_DIR:-.}"
PROJ_GIVEN="${PROJ_GIVEN%/}"
slh_path_norm "$PROJ_GIVEN"; PROJ_GIVEN="$SLH_PATH_NORMED"
PROJ="$(cd "$PROJ_GIVEN" && pwd)"
SDD_JSON="$PROJ/.claude/sdd.json"

# Not a Setlist instance, or pre-stamp: stay silent.
# fail-open-ok: no sdd.json means no framework contract to enforce; gating a
# repo that never opted in would make the plugin unusable outside instances.
[[ -f "$SDD_JSON" ]] || exit 0

# THE JQ LINE ENDING. A native jq on Windows ends every line in CRLF,
# and Git Bash drops a CR only at the very end of a command substitution, so
# every line of a jq list but the last kept one ("src\r") and each verdict read
# from a list failed open. jq -b (jq 1.7 and later) writes LF there. The probe
# reads a two-line list, so a jq that ends lines in CR is found on any platform;
# one that also refuses -b fails the output probe of this file and is refused by name.
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
# Decide WITHOUT jq when it is absent, and report, because without jq sdd.json cannot be read and the branch rule cannot be evaluated at all.
if ! command -v jq >/dev/null 2>&1; then
  deny_literal SH-NO-JQ "scope hook [SH-NO-JQ]: jq is not installed, so this gate cannot read .claude/sdd.json and cannot tell whether this write lands on the trunk; it would otherwise allow feature code straight onto the trunk unchallenged. Install jq (apt-get install jq, brew install jq, or the package manager for this system), then retry. \
Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi
if [[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" != "x" ]]; then
  # OUTPUT compared, not only status: a jq that exits 0 printing
  # nothing would walk past `jq -e .` and this hook would refuse under a config
  # code for a file that is fine.
  deny_literal SH-JQ-BROKEN "scope hook [SH-JQ-BROKEN]: jq is installed but does not work on this machine (it exits nonzero, or exits 0 and prints nothing), so this gate cannot read .claude/sdd.json and cannot tell whether this write lands on the trunk. Run jq --version to see the failure; a broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. \
Your .claude/sdd.json is not the problem. Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi

# AND THE REST OF THE TOOLCHAIN, each tool RUN and its output checked, because a broken tool emptied the path, which then matched no role and exited 0 in silence.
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
  deny_literal SH-NO-TOOLCHAIN "scope hook [SH-NO-TOOLCHAIN]: $SH_TOOLCHAIN_BROKEN is installed but does not work on this machine, so this gate cannot normalise the path it is meant to check and would otherwise allow feature code straight onto the trunk unchallenged. \
Run '$SH_TOOLCHAIN_BROKEN --version' to see the failure; a broken dynamic library, a wrong-architecture binary and an out-of-memory kill all look like this. Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi

# The config must PARSE and be one object, because a truncated or half-merged sdd.json makes every extraction below empty and the hook exit 0 having checked nothing.
if ! jq -e -s 'length == 1 and (.[0] | type == "object")' "$SDD_JSON" >/dev/null 2>&1; then
  deny_literal SH-SDD-SHAPE "scope hook [SH-SDD-SHAPE]: .claude/sdd.json is not a single JSON OBJECT (it does not parse, or it is an array, or it contains more than one document), so this gate cannot read the trunk name or the role paths and cannot tell whether this write lands on the trunk. It would otherwise allow feature code straight onto the trunk unchallenged. Fix the file (jq -s . \
.claude/sdd.json shows both the syntax and how many documents it holds), then retry. Gates report their verdict and PERMIT: advisory since v1.7, so this warns and the git hooks are what refuse."
fi

# Active only after /scaffold flips the flag, so the one-time bootstrap scaffold on main is not blocked.
SH_SCAFFOLDED="$(jq -r 'if (.scaffolded == null) then "off" elif (.scaffolded == true) then "on" elif (.scaffolded == false) then "off" else "shape" end' "$SDD_JSON" 2>/dev/null)" || SH_SCAFFOLDED=""
if [[ "$SH_SCAFFOLDED" == "shape" ]]; then
  deny_literal SH-SCAFFOLDED-SHAPE "scope hook [SH-SCAFFOLDED-SHAPE]: .claude/sdd.json has a scaffolded value that is present and is not a boolean, so this gate cannot tell whether the trunk rule is in force and would otherwise stand down in silence, allowing feature code straight onto the trunk. Set scaffolded to true or false (a JSON boolean, not a quoted string). \
Gates report their verdict and PERMIT: advisory since v1.7, so this warns and the git hooks are what refuse."
fi
if [[ -z "$SH_SCAFFOLDED" ]]; then
  deny_literal SH-SCAFFOLDED-UNREADABLE "scope hook [SH-SCAFFOLDED-UNREADABLE]: the scaffolded flag in .claude/sdd.json could not be read (the reader returned no verdict), so whether the trunk rule is in force is not established. Refusing to proceed on an unread configuration rather than standing down in silence. Check jq --version and jq . .claude/sdd.json. \
Gates report their verdict and PERMIT: advisory since v1.7, so this warns and the git hooks are what refuse."
fi
# fail-open-ok: pre-scaffold, the trunk rule is deliberately not yet in force.
# Reached only for a value this gate READ and understood as false or absent.
[[ "$SH_SCAFFOLDED" == "on" ]] || exit 0

# The trunk branch name is recorded in sdd.json at stamp or upgrade time; main is only the fallback for instances stamped before the field existed, and an empty or non-string value is refused, because it would disable the trunk rule in silence.
TRUNK="$(jq -r 'if (.trunk == null) then "main" elif ((.trunk | type) == "string" and (.trunk | length) > 0) then .trunk else "" end' "$SDD_JSON" 2>/dev/null)" # fail-open-ok: an unreadable value yields the empty string, which the check on the next line refuses
[[ -n "$TRUNK" ]] || deny SH-TRUNK-INVALID "scope hook [SH-TRUNK-INVALID]: .claude/sdd.json declares a \"trunk\" that is not a non-empty string, so the trunk this project protects cannot be determined and every trunk check would silently pass. Set \"trunk\" to your trunk branch name (for example \"main\" or \"master\"), or remove the key to accept the default."

# THE TRUNK VALUE MUST NAME A LOCAL BRANCH, not merely be a non-empty string, because a recorded ref path such as refs/remotes/origin/main never equals the branch checked out.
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
    # THE RECORDED TRUNK IS REPOSITORY TEXT, AND THIS REASON IS READ BY THE
    # MODEL. It failed to name a
    # branch, so the git ref-name rules never bounded it: it is printed through the
    # path set every Setlist message uses (every other byte a ?, 80 characters at
    # most, the edit said), inline, so no second copy of the rule lives here. Its
    # length was unbounded too, which made the output of this hook longer than the
    # harness 10,000-character spill threshold (C-62, measured 12,431).
    SH_TS="$(LC_ALL=C; t="${TRUNK//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""
      [[ "$t" == "$TRUNK" ]] || e=" (characters outside a path set replaced with ?)"
      if [[ "${#t}" -gt 80 ]]; then t="${t:0:80}"; e="$e (cut at 80 characters)"; fi
      printf '"%s"%s' "$t" "$e")"
    deny SH-TRUNK-NOT-A-BRANCH "scope hook [SH-TRUNK-NOT-A-BRANCH]: .claude/sdd.json records trunk $SH_TS, which is not a local branch in this repository, so the trunk this project protects cannot be established and every trunk check would silently pass. \
Record the plain branch NAME (for example \"main\"), not a ref path such as refs/remotes/origin/main, which names a remote-tracking ref rather than a local branch."
  fi
fi
# A BRANCH NAME IS NOT A STRING, IT IS A REF, so both sides take the stored git spelling, because on a case-insensitive filesystem `git checkout MAIN` reads MAIN and the comparison failed open.
canonical_branch() { # canonical_branch <name> -> the stored git spelling of it
  local name="$1" ci
  [[ -n "$name" ]] || return 0
  if git -C "$PROJ" for-each-ref --format='%(refname:short)' refs/heads/ 2>/dev/null \
     | grep -qxF -- "$name"; then
    printf '%s' "$name"; return 0
  fi
  ci="$(git -C "$PROJ" for-each-ref --format='%(refname:short)' refs/heads/ 2>/dev/null \
        | SH_CB_NAME="$name" awk 'tolower($0) == tolower(ENVIRON["SH_CB_NAME"]) { print; exit }')" # fail-open-ok: no match leaves this empty and the name is returned unchanged, which is the behaviour for any branch that is not a case variant
  if [[ -n "$ci" ]]; then printf '%s' "$ci"; return 0; fi
  printf '%s' "$name"
}
# GIT IS A DEPENDENCY, AND ITS VERSION IS PART OF IT, so git is probed first and read through symbolic-ref, because an empty branch read took the ordinary exit in silence.
_shgit="$(git -C "$PROJ" rev-parse --git-dir 2>/dev/null)" || _shgit=""
if [[ -z "$_shgit" ]]; then
  deny_literal SH-NO-GIT "scope hook [SH-NO-GIT]: git is not usable here (it is missing, broken, or this is not a git repository), so this gate cannot tell which branch this write lands on and would otherwise allow feature code straight onto the trunk unchallenged. \
Run 'git rev-parse --git-dir' in this directory to see the failure; a missing binary, a broken dynamic library, a wrong-architecture build and a directory that is not a repository all look like this. \
Gates report their verdict and PERMIT (they are advisory since v1.7, so this is a warning and not a block; the git hooks are what refuse); removing this hook entry from .claude/settings.json is the deliberate way to work without it."
fi

BRANCH="$(git -C "$PROJ" symbolic-ref --quiet --short HEAD 2>/dev/null || true)" # fail-open-ok: a detached HEAD yields empty here exactly as it did before, and a detached HEAD is not the trunk
BRANCH="$(canonical_branch "$BRANCH")"
TRUNK="$(canonical_branch "$TRUNK")"
# fail-open-ok: off the trunk, writes are the point of a spec branch; this
# gate only guards the trunk. (Detached HEAD reads as empty, never equals the
# trunk, and passes: named in Known limitations.)
[[ "$BRANCH" == "$TRUNK" ]] || exit 0

# file_path for Write/Edit/MultiEdit; notebook_path for NotebookEdit, and neither denies, because a gate that cannot see the path cannot tell whether the write lands on the trunk.
FILE_PATH="$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')"
slh_path_norm "$FILE_PATH"; FILE_PATH="$SLH_PATH_NORMED"
if [[ -z "$FILE_PATH" ]]; then
  sh_text "$TRUNK"
  deny SH-NO-PATH "scope hook [SH-NO-PATH]: this tool call carries neither file_path nor notebook_path, so the gate cannot tell whether the write lands on $SH_TEXT and will not guess. If the harness has changed its tool-input shape, update .claude/hooks/scope-hook.sh (and report it); removing this hook entry from .claude/settings.json is the deliberate way to work without the gate."
fi
# A RELATIVE PATH BELONGS TO THE SESSION, NOT THE ROOT. A path that is not
# absolute is resolved against the payload
# cwd field, the working directory the session wrote from; a.txt written from src/
# is src/a.txt. Only when the payload carries no cwd is it read against the project
# root, the only directory left to read it against.
if ! slh_path_abs "$FILE_PATH"; then
    SH_CWD="$(printf '%s' "$INPUT" | jq -r '.cwd // empty' 2>/dev/null)" || SH_CWD="" # fail-open-ok: an unreadable cwd leaves the root reading below, the behaviour before this read existed
    slh_path_norm "$SH_CWD"; SH_CWD="$SLH_PATH_NORMED"
    [[ -n "$SH_CWD" ]] && FILE_PATH="${SH_CWD%/}/$FILE_PATH"
fi

# Role paths: a string or a list of strings (multi-prefix repos, and flat-root repos that enumerate their shippable files); `.roles` must be an object, because any other shape reads EMPTY and the loop below would allow every write.
# ONE QUESTION, ONE SITE: can the role paths be read at all. It
# has two causes, and they share this one code
# on this one deny: a "roles" value that is not an object, and a roles OBJECT whose
# values yield no path string (an object, null, an empty list, a number), which
# the extraction reads EMPTY and the loop below would end in silence on a
# trunk write the roles were declared to guard. The extraction is the three
# readers in a shared expression and does not change.
ROLES_WHY=""
if [[ "$(jq -r 'if (.roles == null) then "absent" elif ((.roles | type) == "object") then "ok" else "bad" end' "$SDD_JSON" 2>/dev/null)" == "bad" ]]; then
  ROLES_WHY='has a "roles" value that is not an object'
else
  ROLE_PATHS="$(jq -r 'if ((.roles // {}) | length) == 0 then ["src","tests"] else [(.roles // {}) | .[]] end | flatten | .[] | select(type == "string")' "$SDD_JSON")"
  [[ -n "$ROLE_PATHS" ]] || ROLES_WHY='declares "roles" but none of its values is a path string or a list of them'
  # A `..` SEGMENT IS REFUSED BY NAME, as the hook library and the trunk audit
  # refuse it: such a role matches no write in this loop and
  # this hook would fall silent on the trunk writes it was declared to guard.
  # And a GLOB, which the hook library and the trunk audit refuse by name and
  # this hook would match literally, so the layers would disagree.
  while IFS= read -r SH_R; do
    case "/$SH_R/" in */../*) ROLES_WHY='declares a role path with a .. segment, which names no directory any layer can match' ;; esac
    # And a `.` segment after any leading ./ (the hook library says why).
    SH_RT="$SH_R"; while [[ "${SH_RT#./}" != "$SH_RT" ]]; do SH_RT="${SH_RT#./}"; done
    case "/$SH_RT/" in */./*) ROLES_WHY='declares a role path with a . segment after its start, which names no directory any layer can match' ;; esac
    case "$SH_R" in *'*'*|*'?'*|*'['*) ROLES_WHY='declares a role path with a glob character (* ? [), which the layers that read it would not agree about; name the directory itself' ;; esac
  done <<< "$ROLE_PATHS"
fi
if [[ -n "$ROLES_WHY" ]]; then
  deny SH-ROLES-SHAPE "scope hook [SH-ROLES-SHAPE]: .claude/sdd.json $ROLES_WHY, so the role paths this hook guards cannot be read and every write to the trunk would silently pass. Set \"roles\" to an object whose values are paths, such as {\"src\": \"src\", \"tests\": \"tests\"}, or remove the key to accept the defaults."
fi

# Canonicalize before comparing, because a path merely SPELLED differently (./src/app.js, src//app.js) matched no role path and was allowed in silence.
# Runs of / squeezed in the shell, not by tr: each fork is tens of
# milliseconds under Git Bash, and this runs on every write.
SH_DS=//; SH_S=/
REL="$FILE_PATH"; while [[ "$REL" == *//* ]]; do REL="${REL//$SH_DS/$SH_S}"; done
REL="${REL#"$PROJ"/}"
REL="${REL#"$PROJ_GIVEN"/}"
while [[ "$REL" == ./* ]]; do REL="${REL#./}"; done

# Slash squeezing and prefix stripping are not enough, because two spellings of the SAME file were reaching two different verdicts: `docs/../src/app.js` and a symlinked role directory, so . and .. are collapsed here and links resolved below.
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
  # A SYMLINKED LEAF is resolved too: with the directory resolved
  # physically and the final name re-attached literally, a link whose target is a
  # role-path file would draw no advisory. A chain is followed, sixteen links at most.
  while [[ -L "$p" && "$n" -lt 16 ]]; do
    t="$(readlink "$p" 2>/dev/null)" || break
    if slh_path_abs "$t"; then p="$t"; else p="$(dirname "$p")/$t"; fi
    n=$((n + 1))
  done
  d="$(dirname "$p")"; b="$(basename "$p")"
  while [[ ! -d "$d" && "$d" != "/" && "$d" != "." && -n "$d" ]]; do
    missing="$(basename "$d")/$missing"; d="$(dirname "$d")"
  done
  # PHYSICAL, NOT LOGICAL: the bash default cd collapses
  # `link/..` in the TEXT before pwd -P runs, so a `..` after a symlinked
  # component would resolve to the wrong directory; -P hands the path to the kernel.
  real="$(cd -P "$d" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s%s' "$real" "$missing" "$b"
}
# PROJ is canonicalised the same way or the prefix strip cannot match: on macOS
# TMPDIR itself lives behind a symlink, so a resolved path and an unresolved
# project root never share a prefix.
PROJ_REAL="$(cd "$PROJ" 2>/dev/null && pwd -P || printf '%s' "$PROJ")" # fail-open-ok: an unreachable project dir falls back to the given path, and the string comparison below then behaves exactly as it did before canonicalisation existed rather than skipping the check
REL="$(lex_norm "$REL")"

# Physical resolution on top, for what lexical normalisation cannot see: both readings are checked and either one matching advises, because a gate with two readings of a path takes the stricter.
REL_PHYS=""
CANON="$(canon_rel "$FILE_PATH" 2>/dev/null || true)" # fail-open-ok: a path that cannot be resolved leaves this empty, and the lexically normalised REL above is still checked against every role path below
# The resolved directory is physical, so a `..` left in the part that does not
# exist yet (a directory the write will create) collapses correctly as text.
[[ -n "$CANON" ]] && CANON="/$(lex_norm "$CANON")"
if [[ -n "$CANON" ]]; then
  case "$CANON" in
    "$PROJ_REAL"/*) REL_PHYS="${CANON#"$PROJ_REAL"/}" ;;
    # Resolves outside the project entirely. The trunk rule is about THIS
    # repository role paths, so there is nothing here to govern, and no
    # verdict is invented from it.
  esac
fi
# A `..` SEGMENT IS JUDGED WHERE THE KERNEL PUTS IT. The
# lexical collapse above reads `src/lnk/../a.txt` as `src/a.txt` while the
# kernel writes `docs/a.txt` when src/lnk is a link into docs/, and it reads
# `link/../a.txt` as `a.txt` while the kernel writes into the link target
# parent. Where the path carries a `..` and resolved, the physical reading is
# the only one consulted, so the verdict follows the filesystem both ways; a
# path that could not be resolved keeps the lexical reading, as before.
case "/$FILE_PATH/" in
  */../*) [[ -n "$CANON" ]] && REL="$REL_PHYS" ;;
esac
# THE ROLE PATH IS NORMALISED, NOT JUST TRIMMED, because a role recorded as ./src or /src never matched src/App.js and the trunk-write rule did nothing.
#
# LOCKSTEP: scripts/trunk-audit.sh and setlist-hook-lib.sh normalise identically.
# Fixing only this file would leave the backstop blind in the same way.
# A ROLE SPELLED IN ANOTHER CASE. On a
# filesystem that folds case, SRC/a.txt IS src/a.txt, and git stores it under the role
# spelling. Whether this filesystem folds case is ASKED, never inferred from the platform:
# a probe file is created under a temporary name beside the role directory, its upper-case
# spelling is tested, and it is removed. A probe that cannot write leaves the predicate
# case-exact and reports nothing. It runs only for a write that matched no role exactly
# and matches one ignoring case, so an ordinary write costs no probe.
# THE PROBE STANDS BESIDE THE ROLE DIRECTORY, NOT AT THE ROOT: a
# repository can span volumes, and a role directory mounted from a volume whose
# case behaviour differs from that of the root would be judged by the root.
# The probe is written in the deepest directory of the role path that exists,
# inside the project, so it measures the filesystem the role files land on;
# its answer is kept per directory for the rest of this call.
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
# THE FOLD IS ASCII-ONLY, AS THE ONE IN THE TRUNK AUDIT IS: the audit reads
# bytes, so a fold here under the
# caller locale would match a non-ASCII capital the audit does not, and the
# two layers would disagree about the same role directory.
# In the shell, not by tr, to save a fork per call: the same ASCII
# fold, the letters named
# one by one so no locale collation can widen a range, the result left in
# SH_LOWERED so no call pays a subshell.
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
    deny SH-TRUNK-WRITE "[SH-TRUNK-WRITE] feature code never lands directly on $SH_TEXT; open a spec or chore branch via /setlist:checkpoint."
  fi
done <<< "$ROLE_PATHS"
# A CHAIN LONGER THAN THE CAP IS REPORTED, NEVER SILENT: the
# resolution stops at sixteen links and judges whatever it reached, so a longer
# chain ending in a role path would otherwise be allowed with nothing said. This
# hook is advisory, so it says what it could not finish and the write proceeds
# either way.
# The same walk, asked in THIS shell: canon_rel runs inside a command
# substitution, so a variable it sets dies with the subshell (the defect this
# project has paid for before, recorded in its own hook library).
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
# The check itself: a path still a link after sixteen links is reported,
# so a longer chain is never judged in silence.
if link_capped "$FILE_PATH"; then
  advise SH-LINK-CAP "[SH-LINK-CAP] this path is still a symbolic link after sixteen links, so the scope gate stopped following it and judged what it had reached; a longer chain ending in a role path is not seen here. Shorten the chain, or write the file the link points at."
fi
# fail-open-ok: the write matched no role path; docs-only trunk writes are
# the allowed case the whole loop exists to distinguish.
exit 0
