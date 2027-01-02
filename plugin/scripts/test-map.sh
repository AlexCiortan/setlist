#!/usr/bin/env bash

set -u

TM_LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: an unresolved path fails the test on the next line, which refuses
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$TM_LIB" ] && . "$TM_LIB"
if [ "$(type -t slh_changed)" != function ]; then
  printf '%s\n' "test-map: UNVERIFIED"
  printf '%s\n' "test-map.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library is not beside this script, so nothing was read." \
    "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the test map check again." >&2
  exit 2
fi

TM_INV="" # set for the inventory
tm_stop() { printf '%s\n' "test-map: UNVERIFIED"; exit 2; }
tm_usage() {
  [ -z "$TM_INV" ] || { slh_say 2 "test-map.sh" "[ST-USAGE] %t. Next: run test-map.sh --inventory [<path>] from the project, the path a file or a directory named from the top of the repository, for example tests/cart." "$1"; tm_stop; }
  slh_say 2 "test-map.sh" "[ST-USAGE] %t. Next: run test-map.sh <spec-file> [--base <commit>] [--head <commit>] from the project, the spec named from the top of the repository, for example specs/0012-name.md." "$1"
  tm_stop
}
tm_unverified() { # tm_unverified <what could not be read>
  [ -z "$TM_INV" ] || { slh_say 2 "test-map.sh" "[ST-TEST-MAP-UNVERIFIED] %t, so the test files were not listed. Next: mend what this names, then run /setlist-sdd:test-audit again; no test was read." "$1"; tm_stop; }
  slh_say 2 "test-map.sh" "[ST-TEST-MAP-UNVERIFIED] %t, so the test map was not compared with the tests. Next: mend what this names, then run /setlist-sdd:checkpoint again; until then read the test files of the branch by hand." "$1"
  tm_stop
}

TM_MATCH=(); TM_IGNORE=(); TM_TESTS=(); TM_OTHER=()
tm_glob_v() { # tm_glob_v <entry>: TM_GLOB, the entry as a regex; 2 where it could match nothing or everything
  local ds=// s1=/ wild="[*?/]" g="$1" re="" last dir=0
  while [ "${g#*//}" != "$g" ]; do g="${g//$ds/$s1}"; done
  g="${g#/}"; while [ "${g#./}" != "$g" ]; do g="${g#./}"; done
  case "$g" in */) g="${g%/}"; dir=1 ;; esac
  case "$g" in *$SLH_SCAN_GLOB_BAD*) return 2 ;; esac
  case "/$g/" in *//*|*/./*|*/../*) return 2 ;; esac
  [ -n "${g//$wild/}" ] || return 2
  last="${g##*/}"; case "$last" in *[*?]*) ;; *) [ "$dir" = 1 ] || dir=2 ;; esac
  while [ -n "$g" ]; do
    case "$g" in
      '**/'*) re="$re(.*/)?"; g="${g#???}" ;;
      '**'*) re="$re.*"; g="${g#??}" ;;
      '*'*) re="${re}[^/]*"; g="${g#?}" ;;
      '?'*) re="${re}[^/]"; g="${g#?}" ;;
      .*) re="${re}[.]"; g="${g#?}" ;;
      *) re="$re${g%"${g#?}"}"; g="${g#?}" ;;
    esac
  done
  case "$dir" in 1) re="$re/.*" ;; 2) re="$re(/.*)?" ;; esac
  TM_GLOB="^$re\$"
}
tm_rule_load() { # tm_rule_load <settings file>: 2 when a setting cannot be read
  local raw line
  raw="$(jq -r '
    def strs: [.] | flatten | map(select(type == "string"));
    def globs: if . == null then [] elif type == "array" and all(.[]; type == "string" and length > 0 and (test("[\n\r]") | not)) then . else error("shape") end;
    (if .test_files == null then {} else .test_files end) as $t
    | if ($t | type) != "object" or ($t | keys - ["ignore", "match"] | length) > 0 then error("shape") else . end
    | (if ((.roles // {}) | length) == 0 then {src: "src", tests: "tests"} else .roles end) as $r
    | ($t.match | globs | .[] | "m" + .), ($t.ignore | globs | .[] | "i" + .),
      ($r.tests | strs | .[] | "t" + .), ($r | del(.tests) | .[] | strs | .[] | "o" + .), "@end@"' < "$1" 2>/dev/null)" || return 2
  [ "${raw##*$'\n'}" = "@end@" ] || return 2
  while [ "$raw" != "@end@" ]; do
    line="${raw%%$'\n'*}"; raw="${raw#*$'\n'}"
    case "$line" in
      m*) tm_glob_v "${line#m}" || return 2; TM_MATCH+=("$TM_GLOB") ;;
      i*) tm_glob_v "${line#i}" || return 2; TM_IGNORE+=("$TM_GLOB") ;;
      t*) slh_role_norm_v "${line#t}"; TM_TESTS+=("$SLH_ROLE_NORMED") ;;
      o*) slh_role_norm_v "${line#o}"; TM_OTHER+=("$SLH_ROLE_NORMED") ;;
    esac
  done
}
tm_word() { # tm_word <name> <lower> <Capital> <UPPER>: 0 when the name carries the word on its own
  local re="(^|[._ 0-9-])$2(\$|[._ A-Z0-9-])|(^|[A-Za-z0-9._ -])$3(\$|[._ A-Z0-9-])|(^|[._ -])$4(\$|[._ 0-9-])"
  [[ "$1" =~ $re ]]
}
tm_is_test() { # tm_is_test <path>: 0 a test file, 1 not
  local p="$1" g near=0 other=0 rest part
  local LC_ALL=C # a name that is no UTF-8 is read byte by byte
  for g in ${TM_IGNORE[@]+"${TM_IGNORE[@]}"}; do [[ "$p" =~ $g ]] && return 1; done
  for g in ${TM_MATCH[@]+"${TM_MATCH[@]}"}; do [[ "$p" =~ $g ]] && return 0; done
  case "$p" in *.md|*.rst|*.adoc) return 1 ;; esac
  for g in ${TM_TESTS[@]+"${TM_TESTS[@]}"}; do case "$p" in "$g"|"$g"/*) [ "${#g}" -le "$near" ] || near="${#g}" ;; esac; done
  for g in ${TM_OTHER[@]+"${TM_OTHER[@]}"}; do case "$p" in "$g"|"$g"/*) [ "${#g}" -le "$other" ] || other="${#g}" ;; esac; done
  [ "$near" -le "$other" ] || return 0
  rest="$p"
  while [ "${rest#*/}" != "$rest" ]; do
    part="${rest%%/*}"; rest="${rest#*/}"
    case "$part" in spec|testing|e2e|__snapshots__) return 0 ;; esac
    if tm_word "$part" 'tests?' 'Tests?' 'TESTS?'; then return 0; fi
  done
  case "$rest" in .*) return 1 ;; *.test|*.tests) return 0 ;; ?*.*) rest="${rest%.*}" ;; esac
  tm_word "$rest" '(tests?|spec|e2e)' '(Tests?|Spec)' '(TESTS?|SPEC)' || [[ "$rest" =~ (^|[a-z0-9._ -])E2E($|[._ A-Z0-9-]) ]]
}

# shellcheck disable=SC2016
TM_SPEC_AWK='
{ sub(/\r$/, ""); l = $0; sub(/^[ \t]+/, "", l)
  if (cmt) { if (index(l, "-->")) cmt = 0; next }
  if (!fence && l ~ /^<!--/) { if (!index(l, "-->")) cmt = 1; next }
  c = substr(l, 1, 1); n = 0
  if (c == "`" || c == "~") while (substr(l, n + 1, 1) == c) n++
  if (n >= 3) {
    info = substr(l, n + 1); gsub(/^[ \t]+|[ \t]+$/, "", info)
    if (fence) { if (c == fc && n >= fn && info == "") { fence = 0; if (inb) { inb = 0; state = "ok" }; next } }
    else if (!(c == "`" && index(info, "`"))) {
      fence = 1; fc = c; fn = n
      if (info == "test-map" && state == "ok" && sec == "report") print "x"
      if (info == "test-map" && state == "") { if (sec == "report") { inb = 1; state = "open" } else if (ended) state = "late" }
      next } }
  if (inb && !note && !rows && l ~ /^</) { note = 1; print "n" }
  if (inb && note) { if (l ~ />[ \t]*$/) { note = 0; rows = 1 }; next }
  if (inb) { sub(/[ \t]+$/, "", l); if (l != "") { rows = 1; print "r " l }; next }
  if (fence) next
  if (l ~ /^#+[ \t]/ && $0 !~ /^(    |\t)/) { match(l, /^#+/); d = RLENGTH; if (sec == "report" && d > sd) next
    h = substr(l, d + 1); gsub(/^[ \t]+|[ \t#]+$/, "", h)
    if (h ~ /^Closing report([ \t]+\(.*\))?$/) { sec = "report"; sd = d } else if (h ~ /^Acceptance criteria/) { sec = "criteria"; sd = d }
    else if (sec != "" && d <= sd) { if (sec == "report") ended = 1; sec = "" }
    next }
  if (sec == "criteria" && match(l, /^([-*+]|[0-9]+[.)])[ \t]+\[[ xX]\][ \t]+/)) { t = substr(l, RLENGTH + 1)
    u = t; sub(/^[*`]+/, "", u)
    if (match(u, /^[A-Za-z0-9_.-]+/)) { id = substr(u, 1, RLENGTH); u = substr(u, RLENGTH + 1); sub(/^[*`]+/, "", u)
      if (match(u, /^ \((unit|integration|end-to-end|manual)\)/)) print "c " id " " substr(u, 3, RLENGTH - 3)
      else if (u ~ /^[ \t]*\([^)]*\)+[*`]*:/ || tolower(u) ~ /^[ \t]*\([ \t]*(unit|integration|end[- ]?to[- ]?end|e2e|manual)( tests?)?([ \t]*(,|\/|and|or)[ \t]*(unit|integration|end[- ]?to[- ]?end|e2e|manual)( tests?)?)*[ \t]*\)/) print "l " t } }
}
END { print "b " (state == "" ? "none" : state) }'

# shellcheck disable=SC2016
TM_SKIP_AWK='
function off(l,   m) { # m: the line with what its quotes hold taken out
  gsub(/@skip\([ \t]*if[ \t]*:/, "", l) # a directive of GraphQL
  gsub(/\.skip\([0-9][^"\047`,)]*\)/, "", l); m = l; gsub(/\\./, "", m); gsub(/"[^"]*"|\047[^\047]*\047|`[^`]*`/, "\"\"", m)
  if (l ~ /(^|[^a-z0-9_])(it|test|describe|context|suite|specify|bench|concurrent|test\.serial|t|tb|t\(\)|pytest|unittest|mark)\.(skip|only|todo|fixme)(if|unless|now|f|test)?([^a-z0-9_]|$)/) return 1
  if (l ~ /(^|[^a-z0-9_])(this\.skip\(\)|self\.skiptest\(|(mark|pytest)\.xfail([^a-z0-9_]|$))/) return 1
  if ($0 ~ /(^|[^A-Za-z0-9_])b\.Skip(Now|f)?\(/ || l ~ /@(module|describe)?tag[ \t]+(:skip|skip:)([^a-z0-9_]|$)/) return 1
  if (l ~ /@[a-z0-9_.]*(skip(if|unless|test)?|expectedfailure)([ \t(]|$)/ || l ~ /(^|[ \t])@disabled([ \t(]|$)/ || l ~ /^[ \t]*(@[a-z0-9_.]+(\([^)]*\))?[ \t]+)*@ignore([ \t(]|$)/) return 1
  if (l ~ /#\[ignore/ || l ~ /^[ \t]*\[([a-z]+(\(.*\))?, *)*ignore(\]|\(|,)/ || l ~ /\[[a-z]+\(.*skip *= *["\047]/) return 1
  if (l ~ /(^|[^a-z0-9_.])(x|f)(it|test|describe|context|specify)(\.each)?\([ \t]*["\047`]/ || l ~ /^[ \t]*(x|f)(it|describe|context|specify)[ \t]+["\047]/ || l ~ /(^|[^a-z0-9_.])(x|f)(it|test|describe)\.each[ \t]*[(`]/ || l ~ /^[ \t]*(x(it|test|describe|context)|fdescribe)\([ \t]*$/) return 1
  if (ruby && l ~ /^[ \t]*(skip|pending)[ \t]*$/) return 1
  if (l ~ /(\|\||&&|;)[ \t]*(skip|pending)[ \t]*$/ || l ~ /(^|\|\||&&|;)[ \t]*(skip|pending)(\([ \t]*[)"\047]|[ \t]+(["\047$#]|(if|unless) |[a-z_]+[ \t]*$))/) return 1
  if (m ~ /(^|[^a-z0-9_.])(it|test|describe|context|specify|example)[ (].*([, ]:skip([^a-z0-9_]|$)|[, {]skip: *(true|["\047]))/) return 1
  return l ~ /(^|[^a-z0-9_])(marktestskipped|marktestincomplete|xctskip(if|unless)?|gtest_skip)\(/
}
/^@@/ { split($3, a, ","); ln = substr(a[1], 2) + 0; body = 1; next }
body && /^-/ { lost++ }
!body || !/^\+/ { next }
{ new++; l = tolower(substr($0, 2)); sub(/\r$/, "", l); if (off(l)) print ln " " substr($0, 2); ln++ }
END { print "= " new + 0 " " lost + 0 }'

SPEC=""; BASE=""; HEAD_REV="HEAD"
TM_WHAT="spec file"; [ "${1-}" != --inventory ] || { TM_INV=1; TM_WHAT=path; shift; }
while [ $# -gt 0 ]; do
  case "$1" in
    --base|--head) [ -z "$TM_INV" ] || tm_usage "the inventory reads HEAD and takes no $1"; [ $# -ge 2 ] && [ -n "$2" ] || tm_usage "$1 needs a commit"; if [ "$1" = --base ]; then BASE="$2"; else HEAD_REV="$2"; fi; shift 2 ;;
    -*) tm_usage "there is no option $1" ;;
    *) [ -z "$SPEC" ] || tm_usage "one ${TM_WHAT} is read at a time"; [ -z "$TM_INV" ] || case "$1" in "") tm_usage "the path given is empty" ;; /*) tm_usage "$1 is a path from the top of the disk" ;; esac; SPEC="$1"; shift ;;
  esac
done
[ -n "$SPEC$TM_INV" ] || tm_usage "no spec file was named"
SPEC="${SPEC#./}"
slh_require_toolchain || tm_stop
command -v jq >/dev/null 2>&1 || tm_unverified "jq is not installed and .claude/sdd.json is read with it"
PROJ="$(git rev-parse --show-toplevel 2>/dev/null)" && [ -n "$PROJ" ] || tm_unverified "this directory is not in a git repository"
HEAD_ID="$(git -C "$PROJ" rev-parse -q --verify --end-of-options "$HEAD_REV^{commit}" 2>/dev/null)" || tm_unverified "the head names no commit"
TM_W="$(mktemp -d "${TMPDIR:-/tmp}/setlist-test-map.XXXXXX")" || tm_unverified "no scratch directory could be made"
trap 'rm -rf "$TM_W"' EXIT
tm_blob() { # tm_blob <path>: TM_TEXT, the file at the head
  slh_there "$PROJ" "$HEAD_ID" "$1"
  case $? in 0) ;; 1) slh_line "%p is not in the commit read" "$1"; tm_unverified "$SLH_LINE" ;; *) slh_line "git could not read %p" "$1"; tm_unverified "$SLH_LINE" ;; esac
  TM_TEXT="$(git -C "$PROJ" cat-file blob "$HEAD_ID:$1" 2>/dev/null)" || { slh_line "git could not read %p" "$1"; tm_unverified "$SLH_LINE"; }
  [ -n "$TM_TEXT" ] || { slh_line "%p reads empty" "$1"; tm_unverified "$SLH_LINE"; }
}
tm_blob .claude/sdd.json
printf '%s\n' "$TM_TEXT" > "$TM_W/sdd.json" || tm_unverified "the settings could not be copied to a scratch file"
# shellcheck disable=SC2034
SLH_SDD="sdd.json"
(cd "$TM_W" && slh_role_paths "$PROJ" > /dev/null) || tm_stop
tm_rule_load "$TM_W/sdd.json" || tm_unverified "test_files or roles in .claude/sdd.json has a shape this does not read (test_files holds match and ignore, each a list of paths with * and ?, for example checks/**)"

if [ -n "$TM_INV" ]; then
  SPEC="${SPEC%/}"; [ "$SPEC" != . ] || SPEC=""
  if [ -n "$SPEC" ]; then
    slh_there "$PROJ" "$HEAD_ID" "$SPEC"
    case $? in 0) ;; 1) slh_line "%p is not in the commit read" "$SPEC"; tm_unverified "$SLH_LINE" ;; *) slh_line "git could not read %p" "$SPEC"; tm_unverified "$SLH_LINE" ;; esac
  fi
  slh_git_z "$PROJ" --literal-pathspecs ls-tree -r -z --name-only "$HEAD_ID" ${SPEC:+-- "$SPEC"} && [ "${#SLH_Z[@]}" -gt 0 ] || tm_unverified "git could not list the files of the commit"
  TM_CMD="$(cd "$TM_W" && slh_gate_command_for "$PROJ" close)" || tm_stop
  i=0; NTEST=0
  while [ "$i" -lt "${#SLH_Z[@]}" ]; do
    p="${SLH_Z[$i]}"; i=$((i + 1)); tm_is_test "$p" || continue
    NTEST=$((NTEST + 1)); slh_say 1 "test-map" "test file %p" "${p//$'\n'/?}"
  done
  slh_say 1 "test-map" "%t of the %t tracked files read are test files, at %t" "$NTEST" "$i" "${HEAD_ID:0:9}"
  if [ -z "$TM_CMD" ]; then slh_say 1 "test-map" "no test command is recorded for the close in .claude/sdd.json"
  elif slh_line "%t" "$TM_CMD"; [ "$SLH_LINE" = "$TM_CMD" ]; then slh_say 1 "test-map" "test command: %t" "$TM_CMD"
  else slh_say 1 "test-map" "the test command does not print whole on one line: read it in .claude/sdd.json, at gates.close, or at gate_command where there is no gates block"; fi
  exit 0
fi

if [ -n "$BASE" ]; then
  BASE="$(git -C "$PROJ" rev-parse -q --verify --end-of-options "$BASE^{commit}" 2>/dev/null)" && [ -n "$BASE" ] || tm_unverified "the base names no commit"
else
  TRUNK="$(cd "$TM_W" && slh_trunk "$PROJ")" || tm_stop
  BASE="refs/heads/$TRUNK"
fi
BASE_ID="$(git -C "$PROJ" merge-base "$BASE" "$HEAD_ID" 2>/dev/null)" && [ -n "$BASE_ID" ] || tm_unverified "the base and the head share no commit here"
[ "$BASE_ID" != "$HEAD_ID" ] || tm_unverified "the head is already on the trunk and leaves no branch to read (for a close that has landed, name the commit that landed it: --base <commit>^1 --head <commit>)"

tm_blob "$SPEC"
slh_filter "$TM_SPEC_AWK" "$TM_TEXT" || tm_unverified "awk did not reach the end of the spec"
TM_FACTS="$SLH_FILTERED"

slh_git_z "$PROJ" diff-tree -r -z --no-renames --ignore-submodules=none --name-status "$BASE_ID" "$HEAD_ID" || tm_unverified "git could not list what changed"
D_ST=(); D_PATH=(); D_LOST=(); D_NEW=(); i=0
while [ "$i" -lt "${#SLH_Z[@]}" ]; do D_ST+=("${SLH_Z[$i]}"); D_PATH+=("${SLH_Z[$((i + 1))]}"); i=$((i + 2)); done
slh_git_z "$PROJ" diff-tree -r -z --no-renames --ignore-submodules=none --numstat "$BASE_ID" "$HEAD_ID" || tm_unverified "git could not count what changed"
[ "${#SLH_Z[@]}" -eq "${#D_PATH[@]}" ] || tm_unverified "git gave two lists of what changed that do not agree"
i=0
while [ "$i" -lt "${#D_PATH[@]}" ]; do
  r="${SLH_Z[$i]#*$'\t'}"; [ "${r#*$'\t'}" = "${D_PATH[$i]}" ] || tm_unverified "git gave two lists of what changed that do not agree"
  D_LOST+=("${r%%$'\t'*}"); D_NEW+=("${SLH_Z[$i]%%$'\t'*}"); i=$((i + 1))
done
slh_git_z "$PROJ" diff-tree -r -z -M --ignore-submodules=none --raw "$BASE_ID" "$HEAD_ID" || tm_unverified "git could not list what moved"
P_OLD=(); P_NEW=(); i=0; k=0
while [ "$i" -lt "${#SLH_Z[@]}" ]; do
  case "${SLH_Z[$i]##* }" in
    R*) if tm_is_test "${SLH_Z[$((i + 1))]}" && tm_is_test "${SLH_Z[$((i + 2))]}"; then P_OLD+=("${SLH_Z[$((i + 1))]}"); P_NEW+=("${SLH_Z[$((i + 2))]}"); fi; i=$((i + 3)); k=$((k + 2)) ;;
    *) i=$((i + 2)); k=$((k + 1)) ;;
  esac
done
[ "$k" -eq "${#D_PATH[@]}" ] || tm_unverified "git gave two lists of what changed that do not agree"

FOUND=0
tm_find() { # tm_find <sentence> [<value>...]: a line break in a value is printed as ?, as the inventory prints it
  local a; FOUND=$((FOUND + 1)); for a; do shift; set -- "$@" "${a//$'\n'/?}"; done; slh_say 1 "test-map" "$@"
}
tm_trim() { TM_F="$1"; while case "$TM_F" in [\ $'\t']*) : ;; *) false ;; esac; do TM_F="${TM_F#?}"; done; while case "$TM_F" in *[\ $'\t']) : ;; *) false ;; esac; do TM_F="${TM_F%?}"; done; }
tm_has() { # tm_has <path> <status>...: 0 when a row with one of these states names this very path. A row on a
  local p="$1" k=0 s; shift
  while [ "$k" -lt "${#R_PATH[@]}" ]; do
    if [ "$p" = "${R_PATH[$k]}" ]; then for s; do [ "$s" != "${R_ST[$k]}" ] || return 0; done; fi
    k=$((k + 1))
  done
  return 1
}
tm_pair() { # tm_pair <old path or empty> <new path or empty>: 0 with TM_OLD and TM_NEW where git paired it and the
  local k=0
  while [ "$k" -lt "${#P_OLD[@]}" ]; do
    TM_OLD="${P_OLD[$k]}"; TM_NEW="${P_NEW[$k]}"; k=$((k + 1))
    [ "$1" = "$TM_OLD" ] || [ "$2" = "$TM_NEW" ] || continue
    tm_has "$TM_OLD" changed || tm_has "$TM_NEW" changed || ! tm_has "$TM_OLD" removed || ! tm_has "$TM_NEW" added
    return
  done
  return 1
}
tm_file() { # tm_file <path>: 0 when the head has a file of this name, 1 when it has a directory or nothing
  local t; slh_git_z "$PROJ" --literal-pathspecs ls-tree -z "$HEAD_ID" -- "$1" || tm_unverified "git could not look up a file a row names"
  t="${SLH_Z[0]-}"; case "${t%%$'\t'*}" in "") ;; *" blob "*) return 0 ;; *) return 1 ;; esac
  slh_there "$PROJ" "$HEAD_ID" "$1"; case $? in 1) return 1 ;; esac
  tm_unverified "git could not look up a file a row names"
}
tm_no_evidence() { # tm_no_evidence <text>: 0 when it says nothing, or is the text of the template
  local v r=1
  tm_trim "$1"; v="$TM_F"; v="${v#<}"; v="${v%>}"; v="${v#red: }"; v="${v%.}"
  shopt -s nocasematch
  case "$v" in ""|-|--|$'\342\200\223'|$'\342\200\224'|none|n/a|na|tbd|"the break it catches"|"the failing line, quoted"|"the criterion or the answered question"|"the line"|"the criterion or the answer") r=0 ;; esac
  shopt -u nocasematch
  return "$r"
}

R_ST=(); R_PATH=(); COVERED=$'\n'; LEVELS=(); BAD_LEVELS=(); BLOCK=""; rest="$TM_FACTS"
while [ -n "$rest" ]; do
  line="${rest%%$'\n'*}"; case "$rest" in *$'\n'*) rest="${rest#*$'\n'}" ;; *) rest="" ;; esac
  case "$line" in
    "b "*) BLOCK="${line#b }" ;;
    "c "*) LEVELS+=("${line#c }") ;;
    "l "*) BAD_LEVELS+=("${line#l }") ;;
    x) tm_find "MALFORMED a second test-map block stands in the Closing report, and only the first is read: put every row in one" ;;
    "r none"|"r None") ;;
    n) tm_find "MALFORMED the note of the template still stands in the test-map block" ;;
    "r "*)
      row="${line#r }"; f=(); t="$row"
      while [ "${#f[@]}" -lt 5 ] && [ "${t#*|}" != "$t" ]; do tm_trim "${t%%|*}"; f+=("$TM_F"); t="${t#*|}"; done
      tm_trim "$t"; ev="$TM_F"
      if [ "${#f[@]}" -lt 5 ]; then tm_find "MALFORMED a row holds six fields parted by |, and this one does not: %t" "$row"; continue; fi
      path="${f[2]#\`}"; path="${path%\`}"; path="${path#./}"
      case "$path" in ""|.|..|/*|../*|*/../*|*/..) tm_find "MALFORMED the third field is the path of a test from the top of the repository, and here it is %t: %t" "${f[2]:-empty}" "$row"; continue ;; esac
      case "${f[1]}" in
        added|changed|removed|kept) ;;
        *) tm_find "MALFORMED the second field is added, changed, removed or kept, and here it is %t: %t" "${f[1]:-empty}" "$row"; continue ;;
      esac
      case "$path" in */) ;; *) for t in "$HEAD_ID" "$BASE_ID"; do
        slh_git_z "$PROJ" --literal-pathspecs ls-tree -z "$t" -- "$path" || tm_unverified "git could not look up a file a row names"
        case "${SLH_Z[0]-}" in "") ;; "040000 tree "*) path="$path/"; break ;; *) break ;; esac
      done ;; esac
      R_ST+=("${f[1]}"); R_PATH+=("$path")
      case "${f[1]}:$path" in removed:*|*/) t="" ;; kept:*) t=""; if tm_is_test "$path" && tm_file "$path"; then t="${f[0]},"; fi ;; *) t="${f[0]}," ;; esac
      while [ -n "$t" ]; do tm_trim "${t%%,*}"; TM_F="${TM_F#\`}"; TM_F="${TM_F%\`}"; COVERED="$COVERED$TM_F"$'\n'; t="${t#*,}"; done
      if tm_no_evidence "${f[4]}"; then tm_find "NO-BREAK %p: the row of %t names no break the test catches" "$path" "${f[0]}"; fi
      case "$ev" in red:*|backing:*) if tm_no_evidence "${ev#*:}"; then ev=""; fi ;; esac
      case "${f[1]}:$ev" in
        added:red:*[!\ ]*|changed:backing:*[!\ ]*|removed:backing:*[!\ ]*|kept:*) ;;
        added:*) tm_find "NO-RED %p: the row of %t adds a test and quotes no failing line (red: <the line>)" "$path" "${f[0]}" ;;
        *) tm_find "NO-BACKING %p: the row of %t moves an older test and names nothing that asked for it (backing: <the criterion or the answer>)" "$path" "${f[0]}" ;;
      esac ;;
  esac
done
HAS_MAP=1
case "$BLOCK" in
  ok) ;;
  none) tm_find "NO-MAP the Closing report carries no test-map block"; HAS_MAP=0 ;;
  open) tm_find "MALFORMED the fence of the test-map block is not closed" ;;
  late) tm_find "MALFORMED the test-map block stands after a heading that ended the Closing report"; HAS_MAP=0 ;;
  *) tm_unverified "the spec could not be read to its end" ;;
esac

tm_binary() { # tm_binary <path>: 0 when the file at the head has a NUL in its first 8,000 bytes, the text test of git
  local r st
  r="$(git -C "$PROJ" cat-file blob "$HEAD_ID:$1" 2>/dev/null | head -c 8000 | od -An -c; printf '=%s' "${PIPESTATUS[*]}")"
  st="${r##*=}"; r="${r%=*}"
  case "$st" in "0 0 0"|"141 0 0") ;; *) tm_unverified "a test file git calls binary could not be read" ;; esac
  [ -n "$r" ] || [ "$(git -C "$PROJ" cat-file -s "$HEAD_ID:$1" 2>/dev/null)" = 0 ] || tm_unverified "a test file git calls binary read as nothing"
  case "$r" in *'\0'*) return 0 ;; esac
  return 1
}

i=0; NTEST=0; DIFFED=$'\n'
while [ "$i" -lt "${#D_PATH[@]}" ]; do
  p="${D_PATH[$i]}"; s="${D_ST[$i]}"; lost="${D_LOST[$i]}"; new="${D_NEW[$i]}"; i=$((i + 1))
  k=0; while [ "$k" -lt "${#R_PATH[@]}" ]; do case "$p" in "${R_PATH[$k]}") DIFFED="$DIFFED$k"$'\n' ;; *) case "${R_PATH[$k]}" in */) case "$p" in "${R_PATH[$k]}"*) DIFFED="$DIFFED$k"$'\n' ;; esac ;; esac ;; esac; k=$((k + 1)); done
  tm_is_test "$p" || continue
  NTEST=$((NTEST + 1)); from=""
  case "$s" in
    D) if tm_pair "$p" ""; then NTEST=$((NTEST - 1)); continue; fi ;; # it moved: its new path is read
    A) if tm_pair "" "$p"; then from="$TM_OLD"; s=R; new=-; lost=-; fi ;;
  esac
  t=""
  if [ "$s" != D ]; then
    { patch="$(git -C "$PROJ" --literal-pathspecs diff-tree -r -p -U0 --text --no-ext-diff --no-textconv --no-color --no-renames ${from:+-M} "$BASE_ID" "$HEAD_ID" -- "$p" ${from:+"$from"} 2>/dev/null)"; } 2>/dev/null || tm_unverified "git could not read the diff of a test file"
    [ -n "$patch" ] || case "$new" in 0) ;; *) tm_unverified "git counted lines added to a test file and then showed none" ;; esac
    if [ "$new" = - ] && tm_binary "$p"; then
      case "$patch" in *$'\n@@ '*) ;; *) new=0; lost=0 ;; esac # no hunk: the mode alone changed
    else
      ruby=""; case "$p" in *.rb) ruby=1 ;; esac
      slh_filter "$TM_SKIP_AWK" "$patch" -v ruby="$ruby" || tm_unverified "awk did not reach the end of a diff"
      t="$SLH_FILTERED"; k="${t##*$'\n'}"; t="${t%"$k"}"
      if [ "$new" = - ]; then new="${k#= }"; lost="${new#* }"; new="${new% *}"; fi
    fi
  fi
  if [ "$HAS_MAP" = 1 ]; then
    case "$s:$lost" in
      A:*) tm_has "$p" added || tm_find "UNMAPPED %p: a test file this branch added, and no row marks it added" "$p" ;;
      D:*) tm_has "$p" removed || tm_find "OLDER-REMOVED %p: a test file older than this branch is gone, and no row marks it removed" "$p" ;;
      R:0) tm_has "$p" changed || tm_has "$from" changed || tm_find "UNMAPPED %p: a test file this branch moved from %p, and no row marks it changed" "$p" "$from" ;;
      R:*) tm_has "$p" changed || tm_has "$from" changed || tm_find "OLDER-CHANGED %p: a test file this branch moved from %p with lines changed or taken out, and no row marks it changed" "$p" "$from" ;;
      M:0) [ "$new" = 0 ] || tm_has "$p" added changed || tm_find "UNMAPPED %p: a test file this branch added lines to, and no row marks it added or changed" "$p" ;;
      *) tm_has "$p" changed removed || tm_find "OLDER-CHANGED %p: a test file older than this branch had lines changed or taken out, and no row marks it changed or removed (a test added to it keeps its added row; a second row, changed with its backing, tells what else moved)" "$p" ;;
    esac
  fi
  while [ -n "$t" ]; do
    line="${t%%$'\n'*}"; t="${t#*$'\n'}"
    tm_find "SKIP-ADDED %p line %t: an added line that reads as a test turned off, or a run narrowed to one: %t" "$p" "${line%% *}" "${line#* }"
  done
done

k=0
while [ "$k" -lt "${#R_PATH[@]}" ]; do
  p="${R_PATH[$k]}"
  if [ "${R_ST[$k]}" = kept ]; then
    slh_there "$PROJ" "$HEAD_ID" "${p%/}"; case $? in 0) ;; 1) tm_find "NOT-IN-DIFF %p: its row says kept, and the commit read does not carry it" "$p" ;; *) tm_unverified "git could not look up a file a row names" ;; esac
  else
    case "$DIFFED" in *$'\n'"$k"$'\n'*) ;; *) tm_find "NOT-IN-DIFF %p: its row says %t, and this branch did not touch it" "$p" "${R_ST[$k]}" ;; esac
  fi
  k=$((k + 1))
done
if [ "$HAS_MAP" = 1 ]; then
  for t in ${BAD_LEVELS[@]+"${BAD_LEVELS[@]}"}; do tm_find "MALFORMED the level of a criterion is one of unit, integration, end-to-end and manual, as in c1 (unit), and here it is not: %t" "$t"; done
  for t in ${LEVELS[@]+"${LEVELS[@]}"}; do
    [ "${t#* }" != manual ] || continue
    case "$COVERED" in *$'\n'"${t%% *}"$'\n'*) ;; *) tm_find "NO-ROW %t (%t): the criterion names a test level, and no row names a test for it" "${t%% *}" "${t#* }" ;; esac
  done
fi

slh_say 1 "test-map" "read %t rows and %t test files, %t to %t" "${#R_PATH[@]}" "$NTEST" "${BASE_ID:0:9}" "${HEAD_ID:0:9}"
if [ "$FOUND" -eq 0 ]; then slh_say 1 "test-map" "clean: each test file this branch moved has its row, and each row its evidence"
else slh_say 1 "test-map" "findings: %t. This is a report, and it refuses nothing." "$FOUND"; fi
exit 0
