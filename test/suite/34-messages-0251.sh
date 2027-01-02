# Shard 34: one printer, with a lint (spec 0251). Sourced by test/run-tests.sh.
#
# =============================================================================
# EVERY REFUSAL OF A SHIPPED SCRIPT CARRIES A CODE AND ENDS IN A NEXT LINE, AND NO VALUE FROM OUTSIDE REACHES A
# TERMINAL RAW. The whole-tree case reads every shipped shell file for a refusing call or a block of stderr prints
# that ends the run, and refuses one with no code or no Next line unless it is on the closed list of footers. The
# lint refuses a raw print of a value that is not a known bound unless its group is on an allow-list that may only
# shrink. The hostile values run through each script's own entry: an escape sequence, a control byte, a newline
# that would forge a Next line, C1 and directional controls, U+061C and a long value.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S34_HOME="$WORK/s34-home"; mkdir -p "$S34_HOME"
printf '[user]\n\tname = S34\n\temail = s34@example.invalid\n[commit]\n\tgpgsign = false\n[init]\n\tdefaultBranch = main\n' > "$S34_HOME/.gitconfig"
s34() { # s34 <cmd...>: the command under the scratch HOME, no system or ambient git config, no plugin root
  env -u GIT_CONFIG_GLOBAL -u GIT_CONFIG_PARAMETERS -u GIT_CONFIG_COUNT -u XDG_CONFIG_HOME -u SETLIST_SKIP_HOOKS \
    -u SETLIST_SKIP_TRUNK_AUDIT -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$S34_HOME" GIT_CONFIG_NOSYSTEM=1 "$@"
}
# The hostile value: ESC with an erase sequence, BEL, CR, a newline that would start a forged Next line, U+009B,
# U+202E and U+061C.
S34_H="$(printf 'x\033[2J\a\r\nNext: FORGED-0251 \302\233y\342\200\256z\330\234w')"
s34_raw() { # s34_raw <text> -> rc 0 when it carries a raw control byte, C1, a directional control or a forged line
  LC_ALL=C grep -q "$(printf '[\001-\010\013-\037\177]')" <<< "$1" && return 0
  LC_ALL=C grep -qF "$(printf '\302\233')" <<< "$1" && return 0
  LC_ALL=C grep -qF "$(printf '\342\200\256')" <<< "$1" && return 0
  LC_ALL=C grep -qF "$(printf '\330\234')" <<< "$1" && return 0
  grep -q '^Next: FORGED-0251' <<< "$1"
}
s34_coded() { # s34_coded <text>: rc 0 when a line carries a bracketed code and a later line starts with Next:
  printf '%s\n' "$1" | awk '/\[(SLH|SH|SP|SR|CM|FC|MP|ST)-[A-Z0-9]+(-[A-Z0-9]+)*\]/ { c = 1 } c && /^Next: ./ { n = 1 } END { exit !(c && n) }'
}
S34_FILES_CMD='ls scripts/*.sh templates/git-hooks/pre-commit templates/git-hooks/pre-merge-commit templates/git-hooks/pre-push templates/git-hooks/setlist-hook-lib.sh templates/git-hooks/setlist-chain-passthrough'
s34_files() { (cd "$1" && eval "$S34_FILES_CMD" 2>/dev/null | sort); }
# The raw-print lint reads the session hooks as well; the whole-tree refusal reader keeps its own list.
s34_lint_files() { (cd "$1" && eval "$S34_FILES_CMD templates/hooks/*.sh" 2>/dev/null | sort); }

# THE WHOLE-TREE READER. Every call of a refusing printer (die in the scripts that define it, refuse in spec-hash.sh,
# cant in board.sh, could_not_run in forge-check.sh) and every block of stderr prints (printf, echo, cat, or an
# slh_say on fd 2) that ends the run with a non-zero exit or return, judged for a bracketed code and a Next line. A
# Next line is a second argument that is a non-empty literal or a variable, or the words "Next: " in the text. A
# printer body forwards its caller and is not read; comments and here-document bodies are not code.
S34_RC_AWK="$WORK/s34-rc.awk"
cat > "$S34_RC_AWK" <<'S34RCEOF'
function scanq(s, i,   c) { i++
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "\"") return i + 1
    if (c == "$" && substr(s, i + 1, 1) == "(") { i = scanp(s, i + 1); if (i < 0) return -1; continue }
    i++ }
  return -1 }
function scanp(s, i,   c, d) { d = 0
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "'") { i = index(substr(s, i + 1), "'") + i + 1; continue }
    if (c == "\"") { i = scanq(s, i); if (i < 0) return -1; continue }
    if (c == "(") d++
    if (c == ")") { d--; if (d == 0) return i + 1 }
    i++ }
  return -1 }
function judge(t, nx,   c, n) { c = (t ~ CODE); n = (t ~ /Next: [^ ]/ || nx)
  return c && n ? "ok" : (!c && !n ? "no-code-no-next" : (!c ? "no-code" : "no-next")) }
function flush(how) { if (bn > 0) print F ":" bl "\traw:" how "\t" judge(bt, 0) "\t" substr(bt, 1, 300); bn = 0; bt = "" }
function isexit(s) { return s ~ /(^|[;{&|[:space:]])(exit|return)[ \t]+("?\$[A-Za-z_{(]|[1-9])/ && s !~ /(exit|return)[ \t]+"?\$\{?(rc|RC|st|status)?:?-?0\}?"?[ \t]*($|;)/ }
function exitword(s) { return s ~ /(^|[;{&|[:space:]])return[ \t]/ ? "return" : "exit" }
BEGIN { CODE = "\\[(SLH|SH|SP|SR|CM|FC|MP|ST)-[A-Z0-9]+(-[A-Z0-9]+)*\\]"
  PRINTERS = "^(die|die_list|refuse|could_not_run|cant|fc_usage|slh_line|slh_line_next|slh_refuse|slh_report|slh_items|slh_say|slh_say_items|fc_say|fc_print|fc_report|pp_say|audit_violation|audit_violation_line|audit_subject|audit_git|audit_git_z|audit_git_refuse|setlist_shown|setlist_json_shown)$" }
FNR == 1 { if (NR > 1) flush("exit"); grp = 0; F = FILENAME; sub(/^.*\/(templates|scripts)\//, "&", F); sub(/^\.\//, "", F); cont = ""; hd = ""; skip = 0; bn = 0; bt = ""; look = 0
  isdie = (F ~ /(stamp|refresh-instance|unstamp|part|plugin-version|trunk-audit|spec-attest|model-probe|plugin-skew|board)\.sh$/); isref = (F ~ /spec-hash\.sh$/); iscnr = (F ~ /forge-check\.sh$/); iscant = (F ~ /board\.sh$/) }
{
  if (hd != "") { t = $0; sub(/^\t+/, "", t); if (t == hd) hd = ""; next }
  if (cont != "") { line = cont " " $0 } else { line = $0; start = FNR }
  if (line ~ /\\$/) { cont = substr(line, 1, length(line) - 1); next }
  cont = ""
  if (line ~ /^[ \t]*#/) next
  if (match(line, /<<-?[ \t]*['"]?[A-Za-z_][A-Za-z0-9_]*/) && substr(line, RSTART, 3) != "<<<") { hd = substr(line, RSTART, RLENGTH); sub(/^<<-?[ \t]*['"]?/, "", hd) }
  if (match(line, /^[a-z_]+\(\) *\{/)) { fn = substr(line, 1, index(line, "(") - 1)
    if (fn ~ PRINTERS) { skip = (line !~ /\}[ \t]*(#.*)?$/); flush("exit"); next } }
  if (skip) { if (line ~ /^\}/) skip = 0; next }
  # THE FORGE CHECK'S STATE SENTENCES, written as code|sentence|next and printed by fc_say: each literal is a site,
  # with its code at the head and a Next text after its last bar.
  if (iscnr && match(line, /printf '\[[A-Z]+-[A-Z0-9-]+\]\|/)) {
    r = substr(line, RSTART + 8); t = ""
    while ((j = index(r, "'")) > 0) { t = t substr(r, 1, j - 1); r = substr(r, j + 1); if (r !~ /^[ \t]*'/) break; sub(/^[ \t]*'/, "", r) }
    nx = (t ~ /\|[^|]*[A-Za-z][^|]*$/ && gsub(/\|/, "|", t) >= 2)
    print F ":" start "\tstate:fc_say\t" judge(t, nx) "\t" substr(t, 1, 300) }
  s = line
  while (match(s, /(^|[^A-Za-z0-9_$"\/.-])(die|refuse|could_not_run|cant|fc_say)[ \t]/)) {
    pr = substr(s, RSTART, RLENGTH); gsub(/[^a-z_]/, "", pr); r = substr(s, RSTART + RLENGTH); s = r
    if (pr == "fc_say" && !iscnr) continue
    if (pr == "fc_say") { # fc_say <code> <text> [<next>]: the code is its first argument and the Next text its third
      sub(/^[ \t]+/, "", r); if (substr(r, 1, 1) != "\"") { print F ":" start "\tcall:fc_say\tnot-a-literal\t" substr(r, 1, 200); continue }
      e = scanq(r, 1); c1 = substr(r, 2, e - 3); r = substr(r, e); sub(/^[ \t]+/, "", r)
      if (substr(r, 1, 1) != "\"") { print F ":" start "\tcall:fc_say\tnot-a-literal\t" substr(r, 1, 200); continue }
      e = scanq(r, 1); lit = c1 " " substr(r, 2, e - 3); nx = (substr(r, e) ~ /^[ \t]+("[^"]|'[^']|"?\$)/)
      # a code handed on in a variable is the state sentence's: its literals are judged where they are written (below)
      if (c1 ~ /^\$[A-Za-z_]+$/ && nx) { print F ":" start "\tcall:fc_say\tok\tforwards a state sentence, judged at its literals"; continue }
      print F ":" start "\tcall:fc_say\t" judge(lit, nx) "\t" substr(lit, 1, 300); continue }
    if (pr == "die" && !isdie) continue
    if (pr == "refuse" && !isref) continue
    if (pr == "could_not_run" && !iscnr) continue
    if (pr == "cant" && !iscant) continue
    sub(/^[ \t]+/, "", r)
    if (substr(r, 1, 1) != "\"") { print F ":" start "\tcall:" pr "\tnot-a-literal\t" substr(r, 1, 200); continue }
    e = scanq(r, 1); lit = substr(r, 2, e - 3); after = substr(r, e); nx = (after ~ /^[ \t]+("[^"]|'[^']|"?\$)/)
    print F ":" start "\tcall:" pr "\t" judge(lit, nx) "\t" substr(lit, 1, 300)
  }
  if (line ~ /(^|[;{&|[:space:]])shift[ \t]+[0-9]+[ \t]*\|\|[ \t]*exit[ \t]+[1-9]/) print F ":" start "\traw:exit\tno-code-no-next\ta silent exit: " substr(line, 1, 200)
  # A BRACES BLOCK ON LINES OF ITS OWN: its prints are held until its close says where they went, } >&2 to stderr.
  if (line ~ /^[ \t]*\{[ \t]*$/) { grp = 1; gn = 0; gt = ""; next }
  if (grp && line ~ /^[ \t]*\}/) { grp = 0; if (line ~ /^[ \t]*\}[ \t]*>&2/ && gn > 0) { if (bn == 0) bl = gs; bn += gn; bt = bt gt; look = 4; if (isexit(line)) flush(exitword(line)) }; next }
  # a print that names fd 2 itself is judged on its own line below, whatever the close says
  if (grp && line ~ /(^|[;{&|[:space:]])(printf|echo|cat)[ \t]/ && line !~ />&2/) { if (gn == 0) gs = start; gn++; t = line; gsub(/[ \t]+/, " ", t); gt = gt " " t; next }
  raw = ((line ~ /(^|[;{&|[:space:]])(printf|echo|cat)[ \t][^|]*>&2/ && line !~ /^[^"']*\$\(/) || line ~ /(^|[;{&|[:space:]])slh_say(_items)? 2 / || (bn > 0 && line ~ /\|[ \t]*sed[ \t].*>&2[ \t]*$/))
  if (raw) {
    if (bn == 0) bl = start
    bn++; t = line; gsub(/[ \t]+/, " ", t); bt = bt " " t; look = 4
    if (isexit(line)) flush(exitword(line))
    next
  }
  if (bn > 0) {
    if (isexit(line)) { flush(exitword(line)); next }
    if (line ~ /^\}/ && fn ~ /refusal$/) { flush("return"); fn = ""; next }
    if (look > 0 && line ~ /^[ \t]*(fi|else|\}|done|;;|rm |\[\[|\[ |fc_cleanup|unset|trap|cd |setlist_unstage)/) { look--; next }
    if (fn ~ /refusal$/) next
    bn = 0; bt = ""
  }
}
END { flush("exit") }
S34RCEOF
s34_rc() { # s34_rc <root>: every site of the reader whose verdict is not ok and that is not a listed footer
  (cd "$1" && s34_files . | tr '\n' '\0' | xargs -0 awk -f "$S34_RC_AWK") | awk -F'\t' '$3 != "ok"' | s34_unfooter
}
# THE FOOTERS, a closed list: a block printed only after coded refusals above it, each naming those refusals. A
# footer carries no code and ends in its Next line. Keyed by file and a fixed fragment of its text, so a line that
# moves keeps its entry and a new footer is refused until it is listed here.
S34_FOOTERS='scripts/refresh-instance.sh|core.hooksPath reads|the PARTIAL APPLICATION note after a delivery refusal: ST-WRITE-FAILED, ST-PATH-UNSAFE
scripts/spec-attest.sh|could not compute the spec hash|after spec-hash.sh: ST-TOOL-MISSING and ST-ARG-NOT-FOUND
templates/git-hooks/pre-commit|refusing this commit.|after every SLH- refusal of the commit
templates/git-hooks/pre-merge-commit|refusing this merge onto|after every SLH- refusal of the merge
templates/git-hooks/pre-push|refusing this push.|after every SLH- refusal of the push (the table E close)
templates/git-hooks/pre-push|the push-time scan cannot run (see above)|after the library toolchain probe: SLH-JQ-BROKEN and the probe codes
templates/git-hooks/pre-push|could not be reduced to a local branch (see above)|after SLH-TRUNK-NOT-A-BRANCH or SLH-TRUNK-INVALID
templates/git-hooks/pre-push|carries content the commit-time|after the push-time scan refusals (SLH-EMDASH, SLH-SECRET and the other scan codes)
templates/git-hooks/pre-push|did not arrive through a closed spec|after the audit VIOLATION lines'
s34_unfooter() { S34_L="$S34_FOOTERS" awk -F'\t' 'BEGIN { n = split(ENVIRON["S34_L"], a, "\n"); for (i = 1; i <= n; i++) { split(a[i], b, "|"); if (b[1] != "") { FF[i] = b[1]; FX[i] = b[2] } } }
  { f = $1; sub(/:[0-9]+$/, "", f); hit = 0; for (i in FF) if (f == FF[i] && index($4, FX[i]) && $3 == "no-code") hit = 1; if (!hit) print }'; }

# THE RAW-PRINT LINT. A printf, echo or cat that reaches a terminal (not inside a command substitution, not into a
# file, not a function read through a substitution), outside a printer body, whose arguments keep an expansion once
# the known bounds are read away: the printers' own lines, the library's bounds, the shown values, arithmetic. Each
# such print is counted by file, function and stream.
S34_RAW_AWK="$WORK/s34-raw.awk"
cat > "$S34_RAW_AWK" <<'S34RAWEOF'
function depth_at(s, pos,   i, d) { d = 0; for (i = 1; i < pos; i++) { if (substr(s, i, 2) == "$(") { d++; i++ } else if (substr(s, i, 1) == ")" && d > 0) d-- } return d }
function scanq(s, i,   c) { i++
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "\"") return i + 1
    if (c == "$" && substr(s, i + 1, 1) == "(") { i = scanp(s, i + 1); if (i < 0) return -1; continue }
    if (c == "$" && substr(s, i + 1, 1) == "{") { i = scanb(s, i + 1); if (i < 0) return -1; continue }
    i++ }
  return -1 }
function scanp(s, i,   c, d) { d = 0
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "'") { i = index(substr(s, i + 1), "'") + i + 1; continue }
    if (c == "\"") { i = scanq(s, i); if (i < 0) return -1; continue }
    if (c == "(") d++
    if (c == ")") { d--; if (d == 0) return i + 1 }
    i++ }
  return -1 }
function scanb(s, i,   c, d) { d = 0 # from the { of a ${ } to the index after its matching }
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "\"") { i = scanq(s, i); if (i < 0) return -1; continue }
    if (c == "{") d++
    if (c == "}") { d--; if (d == 0) return i + 1 }
    i++ }
  return -1 }
function firstop(s,   i, c, j) { # sets OPPOS and OPTYPE: the first ; & && | || outside quotes, $( ) and ${ }
  OPPOS = 0; OPTYPE = ""; i = 1
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "'") { j = index(substr(s, i + 1), "'"); if (j == 0) return; i += j + 1; continue }
    if (c == "\"") { i = scanq(s, i); if (i < 0) return; continue }
    if (c == "$" && substr(s, i + 1, 1) == "(") { i = scanp(s, i + 1); if (i < 0) return; continue }
    if (c == "$" && substr(s, i + 1, 1) == "{") { i = scanb(s, i + 1); if (i < 0) return; continue }
    if (c == ";") { OPPOS = i; OPTYPE = ";"; return }
    if (c == "&" && substr(s, i - 1, 1) != ">" && substr(s, i + 1, 1) !~ /[0-9>]/) { OPPOS = i; OPTYPE = (substr(s, i + 1, 1) == "&") ? "&&" : "&"; return }
    if (c == "|") { OPPOS = i; OPTYPE = (substr(s, i + 1, 1) == "|") ? "||" : "|"; return }
    i++ }
}
function unq(s,   i, c, j, out) { # the text with every quoted span read away, so a redirect is read only where it is code
  out = ""; i = 1
  while (i <= length(s)) { c = substr(s, i, 1)
    if (c == "\\") { out = out substr(s, i, 2); i += 2; continue }
    if (c == "'") { j = index(substr(s, i + 1), "'"); if (j == 0) return out; i += j + 1; out = out "Q"; continue }
    if (c == "\"") { j = scanq(s, i); if (j < 0) return out; i = j; out = out "Q"; continue }
    out = out c; i++ }
  return out }
function unbound(s,   i, j, w, out) { # the text with every known bound read away
  out = ""
  while ((i = index(s, "$(")) > 0) {
    out = out substr(s, 1, i - 1); w = substr(s, i + 2)
    sub(/^[ \t]*(LC_ALL=C;?[ \t]*)?/, "", w)
    j = scanp(s, i + 1); if (j < 0) { out = out substr(s, i); s = ""; break }
    if (substr(s, i + 2, 1) == "(" || w ~ BOUNDFN) out = out "{bound}"; else out = out substr(s, i, j - i)
    s = substr(s, j)
  }
  out = out s
  gsub(/\$\{?(SLH_LINE|SLH_NEXT|SH_TEXT|[A-Z_]*_SHOWN|[A-Z_]*_SAFE)\}?/, "{bound}", out)
  gsub(/\$[?#$!]|\$\{#[A-Za-z_]+\}/, "{n}", out)
  return out
}
BEGIN { split("slh_line slh_line_next slh_refuse slh_report slh_items slh_say slh_say_items slh_bound slh_bound_text die die_list refuse fc_say fc_report fc_usage could_not_run audit_violation_line audit_violation audit_subject audit_git_refuse cant pp_say safe setlist_shown setlist_json_shown setlist_foreign_names_shown shown shown_path json_str deny_hard advise advise_literal sa_text sh_text obs_text cfg_shown bound_paths", P, " "); for (k in P) PR[P[k]] = 1
  BOUNDFN = "^(slh_bound|slh_bound_text|setlist_shown|setlist_json_shown|setlist_foreign_names_shown|shown|shown_path|safe|sa_text|sh_text|obs_text|cfg_shown|bound_paths|json_str)[ \t]" }
FNR == 1 { infn = ""; cur = "(top)"; cont = ""; hd = 0; F = FILENAME; sub(/^\.\//, "", F) }
{
  if (hd) { if ($0 ~ ("^[ \t]*" hdtag "$")) hd = 0; next }
  if (cont != "") { line = cont $0 } else { line = $0; start = FNR }
  if (line ~ /\\$/) { cont = substr(line, 1, length(line) - 1); next }
  cont = ""
  if (line ~ /^[ \t]*#/) next
  # A BRACES BLOCK ON LINES OF ITS OWN takes its stream from its close: its prints are held until then.
  if (FNR == 1) { lg = 0; lgn = 0 }
  if (line ~ /^[ \t]*\{[ \t]*$/) { lg = 1; lgn = 0; next }
  if (lg && line ~ /^[ \t]*\}/) { st = (line ~ /^[ \t]*\}[ \t]*>&2/); for (i = 1; i <= lgn; i++) { x = LGB[i]; if (st) sub(/\tstdout\t/, "\tstderr\t", x); print x }; lg = 0; lgn = 0; next }
  endcur = 0
  if (match(line, /^[ \t]*(function[ \t]+)?[A-Za-z_][A-Za-z0-9_]*[ \t]*\(\)[ \t]*\{/)) { n = line; sub(/^[ \t]*(function[ \t]+)?/, "", n); sub(/[ \t]*\(.*/, "", n); cur = n; if (n in PR) { infn = n; if (line ~ /\}[ \t]*(#.*)?$/) infn = "" } ; if (line ~ /\}[ \t]*(#.*)?$/) endcur = 1 }
  else if (line ~ /^\}/) { infn = ""; cur = "(top)"; next }
  if (infn != "") next
  s = line; off = 0
  while (match(s, /(^|[;&|{()]|then|else|do)[ \t]*([0-9]?>&2[ \t]+)?(printf|echo|cat[ \t]*<<)/)) {
    pre2 = (substr(s, RSTART, RLENGTH) ~ />&2/)
    pos = off + RSTART + RLENGTH; s2 = substr(line, pos)
    s = substr(s, RSTART + RLENGTH); off = pos - 1
    if (depth_at(line, pos) > 0) continue
    firstop(s2); seg = (OPPOS > 0) ? substr(s2, 1, OPPOS - 1) : s2; useg = unq(seg)
    ptail = (OPTYPE == "|" && unq(substr(s2, OPPOS)) ~ /^[^;]*>&2/)
    if (OPTYPE == "|" && useg !~ />&2/ && !ptail) continue
    if (useg ~ /[^&0-9]>>?[ \t]*[Q$\/A-Za-z]/ && useg !~ />[ \t]*\/dev\/(stderr|tty)/) continue
    if (useg ~ /2>&1 >\/dev\/null|>\/dev\/null/) continue
    if (seg ~ /^[ \t]+-v[ \t]/) continue
    if (line ~ /cat[ \t]*<</ && match(line, /<<-?[ \t]*'?"?[A-Za-z_]+/)) { hdtag = substr(line, RSTART, RLENGTH); gsub(/[<'"\- \t]/, "", hdtag); hd = 1; continue }
    stream = (pre2 || ptail || useg ~ />&2/ || useg ~ />[ \t]*\/dev\/stderr/ || (substr(line, 1, pos) ~ /\{[^}]*$/ && substr(line, pos) ~ /\}[ \t]*>&2/)) ? "stderr" : "stdout"
    u = unbound(seg)
    if (u !~ /\$/) continue
    row = sprintf("%s\t%s\t%s\t%s:%d\t%s", F, cur, stream, F, start, substr(u, 1, 160))
    if (lg) LGB[++lgn] = row; else print row
  }
  if (endcur) cur = "(top)"
}
S34RAWEOF
s34_raw_prints() { # s34_raw_prints <root>: file, function, stream, site, text of every unbounded terminal print
  local r="$1" subst
  subst="$(cd "$r" && s34_lint_files . | tr '\n' '\0' | xargs -0 cat | grep -oE '\$\([[:space:]]*[A-Za-z_][A-Za-z0-9_]*' | sed -E 's/^\$\([[:space:]]*//' | sort -u | tr '\n' ' ')"
  (cd "$r" && s34_lint_files . | tr '\n' '\0' | xargs -0 awk -f "$S34_RAW_AWK") | awk -F'\t' -v S=" $subst" 'index(S, " " $2 " ") == 0 || $3 == "stderr"'
}
# THE ALLOW-LIST: file|function|stream|count|reason. A group holds no more raw prints than its entry says, an entry
# no print matches is stale, and an entry gives its reason. The forge's own message text is never allowed raw,
# whatever the list says.
S34_ALLOW='scripts/board.sh|(top)|stdout|9|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer
scripts/board.sh|age_words|stdout|3|an age phrase from arithmetic and a fixed suffix
scripts/forge-check.sh|(top)|stdout|1|a stdout line a caller parses (a token, a version, a digest, a document or an extracted Part), not moved
scripts/forge-check.sh|fc_print|stderr|2|the one degraded path, run only on a hook library older than the check (no slh_say): the head a literal of this script, the text and the Next text cut by fc_ascii
scripts/forge-check.sh|fc_verify_custody_forge|stderr|1|the custody line: the spec number, digits from the attestation walk, and the trunk as shown
scripts/model-probe.sh|probe_phase|stdout|7|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer
scripts/part.sh|(top)|stdout|4|a stdout line a caller parses (a token, a version, a digest, a document or an extracted Part), not moved
scripts/part.sh|section_awk|stdout|2|the Part and heading lines of the edition with their id, a list a caller parses (spec 0282)
scripts/plugin-skew.sh|(top)|stdout|10|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer; three of them print the note on a former name (spec 0284), whose versions the version tool has validated and whose path is of the kind printed beside it
scripts/plugin-version.sh|(top)|stdout|1|a stdout line a caller parses (a token, a version, a digest, a document or an extracted Part), not moved
scripts/refresh-instance.sh|(top)|stdout|55|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer; one is the line of an old command name (spec 0284), its file through the printer, its number and its two names of letters, a dash and a star from the reader itself
scripts/refresh-instance.sh|obs_range_line|stdout|1|a value a function hands back to its caller, not a terminal line
scripts/refresh-instance.sh|set_failed|stderr|1|the hook-set names of this plugin, fixed file names
scripts/refresh-instance.sh|verdict_delta|stdout|7|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer
scripts/setlist-delivery-lib.sh|__pr_read|stdout|4|a value a function hands back to its caller, not a terminal line
scripts/setlist-delivery-lib.sh|setlist_active_hooks_dir|stdout|1|a value a function hands back to its caller, not a terminal line
scripts/setlist-delivery-lib.sh|setlist_deliver_hook_set|stdout|1|a value a function hands back to its caller, not a terminal line
scripts/setlist-delivery-lib.sh|setlist_preflight_refusal|stderr|4|the script name and a fixed sentence
scripts/spec-attest.sh|(top)|stdout|4|a stdout line a caller parses (a token, a version, a digest, a document or an extracted Part), not moved
scripts/spec-hash.sh|(top)|stdout|2|a stdout line a caller parses (a token, a version, a digest, a document or an extracted Part), not moved
scripts/stamp.sh|(top)|stdout|9|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer
scripts/trunk-audit.sh|(top)|stdout|1|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer
scripts/trunk-audit.sh|audit_said|stdout|1|a report line the audit prints through its own one-line wrapper, the format and the values given by its caller
scripts/trunk-audit.sh|tool_died|stderr|1|the coded toolchain refusal: the name of a tool of the audit toolchain and the probe this script composes for it
scripts/unstamp.sh|(top)|stdout|5|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer; the fifth prints one of three fixed texts, the tool to look at, and no value read (spec 0285)
scripts/unstamp.sh|short_end|stdout|1|a count this script made, a word of its own and the fixed name of the record (spec 0290)
scripts/unstamp.sh|section|stdout|2|a report a skill or a person reads; this spec moves refusals only, so it stays listed until its values move to the printer
templates/git-hooks/setlist-hook-lib.sh|slh_attest_say|stdout|1|a value a function hands back to its caller, not a terminal line
templates/git-hooks/setlist-hook-lib.sh|slh_git_z|stdout|1|the reader sentinel written into its own process substitution
templates/git-hooks/setlist-hook-lib.sh|slh_sdd|stdout|1|a value a function hands back to its caller, not a terminal line
templates/hooks/regrounding-hook.sh|(top)|stdout|1|the JSON answer of the hook on stdout, which the harness reads; its context text is bounded where it is composed
templates/hooks/scope-hook.sh|(top)|stdout|1|a value composed inside a command substitution opened on the line above, not a terminal line'
s34_lint() { # s34_lint <root> [<allow-list>]: one finding a line; nothing when clean
  local r="$1" al="${2-$S34_ALLOW}"
  s34_raw_prints "$r" | S34_AL="$al" awk -F'\t' '
    BEGIN { n = split(ENVIRON["S34_AL"], a, "\n"); for (i = 1; i <= n; i++) { if (a[i] == "") continue; split(a[i], b, "|"); k = b[1] "\t" b[2] "\t" b[3]; W[k] = b[4] + 0; R[k] = b[5] } }
    $5 ~ /FC_RULES_DETAIL|FC_BODY|FC_HTTP/ { print "the forge text printed raw at " $4; next }
    { k = $1 "\t" $2 "\t" $3; C[k]++; S[k] = $4 }
    END { for (k in C) { if (!(k in W)) print "not on the allow-list: " k " (" C[k] ", first at " S[k] ")"; else if (C[k] > W[k]) print "count " C[k] " against the entry " W[k] ": " k }
          for (k in W) { if (!(k in C)) print "stale entry: " k; if (R[k] == "") print "an entry with no reason: " k } }'
}
s34_plant() { # s34_plant <file> <line>: S34_P, a fresh copy of the shipped shell with the line appended to <file>
  S34_P="$(mktemp -d "$WORK/s34-plant.XXXXXX")"; mkdir -p "$S34_P/scripts" "$S34_P/templates/git-hooks" "$S34_P/templates/hooks"
  cp "$ROOT"/scripts/*.sh "$S34_P/scripts/"; cp "$ROOT"/templates/git-hooks/* "$S34_P/templates/git-hooks/"; cp "$ROOT"/templates/hooks/*.sh "$S34_P/templates/hooks/"
  [[ -z "$1" ]] || printf '%s\n' "$2" >> "$S34_P/$1"
}

# >>> SHARD-BEGIN refusal-coded-0251 tier=push cost=3
if shard_region refusal-coded-0251; then
# THE WHOLE-TREE CASE (the validator's acceptance): no refusal of a shipped script without a code or a Next line.
# Red first on 0bfeb7e5 with 230 sites (this reader, these footers); zero on the final bytes.
S34_RC_OUT="$(s34_rc "$ROOT")"
if [[ -z "$S34_RC_OUT" ]]; then ok "0251 whole tree: every refusal of a shipped script carries a code and ends in a Next line, the footers a closed list"
else bad "0251 whole tree: every refusal of a shipped script carries a code and ends in a Next line" "$(printf '%s\n' "$S34_RC_OUT" | grep -c .) sites: $(printf '%s' "$S34_RC_OUT" | head -4 | cut -c1-160 | tr '\n' '|')"; fi
s34_rc_plant() { # s34_rc_plant <label> <file> <line> <expected fragment>
  s34_plant "$2" "$3"; local o; o="$(s34_rc "$S34_P")"
  if [[ "$o" == *"$2:"*"$4"* ]]; then ok "0251 whole tree plant $1: refused by file, line and verdict"
  else bad "0251 whole tree plant $1: refused by file, line and verdict" "[$(printf '%s' "$o" | head -3 | cut -c1-200 | tr '\n' '|')]"; fi
}
s34_rc_plant "a (a die with no code)" scripts/part.sh 'die "a refusal with no code" "run it again."' "no-code"
s34_rc_plant "b (a raw refusal)" scripts/spec-attest.sh "printf 'spec-attest.sh: a raw refusal\n' >&2; exit 1" "no-code-no-next"
s34_rc_plant "c (an empty Next text)" scripts/stamp.sh 'die "[ST-USAGE] a refusal with an empty Next text" ""' "no-next"
s34_rc_plant "d (a footer not on the list)" templates/git-hooks/pre-push "printf 'setlist pre-push: a new footer.\nNext: do what the refusals above name.\n' >&2; exit 1" "no-code"
s34_rc_plant "e (a silent exit)" scripts/model-probe.sh 'shift 2 || exit 1' "a silent exit"
s34_rc_plant "f (a braces block to fd 2 on lines of its own)" scripts/spec-attest.sh $'{\n  printf \'spec-attest.sh: a grouped refusal\\n\'\n} >&2\nexit 1' "no-code-no-next"
s34_rc_plant "f2 (a braces block whose prints name fd 2 themselves)" scripts/spec-attest.sh $'{\n  printf \'spec-attest.sh: a grouped refusal\\n\' >&2\n}\nexit 1' "no-code-no-next"
s34_rc_plant "g (a forge refusal with no Next text)" scripts/forge-check.sh 'fc_say "[FC-USAGE]" "a refusal with no Next text"' "no-next"
s34_rc_plant "h (a state sentence with no Next field)" scripts/forge-check.sh "    x) printf '[FC-NO-FORGE]|a state sentence with no Next field|' ;;" "no-next"
fi; shard_region_end
# <<< SHARD-END refusal-coded-0251

# >>> SHARD-BEGIN raw-print-0251 tier=push cost=5
if shard_region raw-print-0251; then
# THE LINT: no raw terminal print of a value that is not a known bound, outside its allow-list, which only shrinks.
S34_L_OUT="$(s34_lint "$ROOT")"
if [[ -z "$S34_L_OUT" ]]; then ok "0251 lint: every raw terminal print of an expansion is a known bound or on the allow-list"
else bad "0251 lint: every raw terminal print of an expansion is a known bound or on the allow-list" "$(printf '%s' "$S34_L_OUT" | head -4 | cut -c1-200 | tr '\n' '|')"; fi
s34_lint_case() { # s34_lint_case <label> <expected fragment> <output>
  if [[ "$3" == *"$2"* ]]; then ok "0251 lint plant $1: refused, named"
  else bad "0251 lint plant $1: refused, named" "[$(printf '%s' "$3" | head -3 | cut -c1-200 | tr '\n' '|')]"; fi
}
s34_plant scripts/forge-check.sh "printf 'value %s\n' \"\$1\" >&2"
s34_lint_case "a (a raw value)" "not on the allow-list: scripts/forge-check.sh" "$(s34_lint "$S34_P")"
s34_plant scripts/forge-check.sh "printf '%s\n' \"\$FC_RULES_DETAIL\" >&2"
s34_lint_case "b (the forge text raw)" "the forge text printed raw" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh $'p0251() {\n  printf \'value %s\\n\' "$1" >&2\n}\nP0251="$(p0251 x)"'
s34_lint_case "g (fd 2 inside a function read through a substitution)" "not on the allow-list: scripts/part.sh	p0251	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh $'p0252() {\n  { printf \'value %s\\n\' "$1"; } >&2\n}\nP0252="$(p0252 x)"'
s34_lint_case "h (a braces block to fd 2 inside such a function)" "not on the allow-list: scripts/part.sh	p0252	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh $'p0253() {\n  {\n    printf \'value %s\\n\' "$1"\n  } >&2\n}\nP0253="$(p0253 x)"'
s34_lint_case "h2 (a braces block to fd 2 on lines of its own, inside such a function)" "not on the allow-list: scripts/part.sh	p0253	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh $'p0254() { printf \'value %s\\n\' "$1" >&2; }'
s34_lint_case "j (a function written on one line keeps its name)" "not on the allow-list: scripts/part.sh	p0254	stderr" "$(s34_lint "$S34_P")"
s34_plant templates/hooks/scope-hook.sh "printf 'value %s\n' \"\$1\" >&2"
s34_lint_case "k (a session hook is read)" "not on the allow-list: templates/hooks/scope-hook.sh	(top)	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh $'printf \'a first half, \'\\\n\'then a second; with a value %s\\n\' "$1" >&2'
s34_lint_case "l (a print continued after a quote seam, a semicolon inside its text)" "not on the allow-list: scripts/part.sh	(top)	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh ">&2 printf 'value %s\n' \"\$1\""
s34_lint_case "m (a redirect written before the command)" "not on the allow-list: scripts/part.sh	(top)	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh $'p0255() {\n  printf \'value %s\\n\' "$1" > /dev/stderr\n}\nP0255="$(p0255 x)"'
s34_lint_case "n (a write to /dev/stderr inside a function read through a substitution)" "not on the allow-list: scripts/part.sh	p0255	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh "printf '%s\n' \"\$1\" | sed 's/a/b/' >&2"
s34_lint_case "o (a print piped into a filter that writes to fd 2)" "not on the allow-list: scripts/part.sh	(top)	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh 'echo "value $1 | piped > file" >&2'
s34_lint_case "p (a quoted redirect inside the message)" "not on the allow-list: scripts/part.sh	(top)	stderr" "$(s34_lint "$S34_P")"
s34_plant scripts/part.sh "printf 'value %s\n' \"\$1\""
s34_lint_case "c (one more raw print in a group the list names)" "against the entry 4: scripts/part.sh	(top)	stdout" "$(s34_lint "$S34_P")"
s34_plant "" ""
s34_lint_case "d (a stale entry)" "stale entry: scripts/part.sh" "$(s34_lint "$S34_P" "$S34_ALLOW"$'\n'"scripts/part.sh|nowhere|stderr|1|a plant")"
fi; shard_region_end
# <<< SHARD-END raw-print-0251

# >>> SHARD-BEGIN hostile-0251 tier=fast cost=9
if shard_region hostile-0251; then
# THE HOSTILE VALUE THROUGH EACH SCRIPT'S OWN ENTRY: the refusal is coded, ends in a Next line, carries no raw control
# byte, the forged Next line stays inside its line, and the exit status is the one 0bfeb7e5 gives (read there).
S34_W="$(mktemp -d "$WORK/s34-hostile.XXXXXX")"
s34_run() { # s34_run <label> <rc> <script> <args...>
  local label="$1" want="$2" s="$3" o rc why=""; shift 3
  o="$(cd "$S34_W" && s34 bash "$ROOT/scripts/$s" "$@" 2>&1 </dev/null)"; rc=$?
  [[ "$rc" == "$want" ]] || why="$why rc $rc, wanted $want;"
  s34_raw "$o" && why="$why a raw byte or a forged line: $(p25_od "$o");"
  s34_coded "$o" || why="$why no code and Next line;"
  if [[ -z "$why" ]]; then ok "0251 hostile $label: coded, a Next line, nothing raw, the exit status kept ($want)"
  else bad "0251 hostile $label: coded, a Next line, nothing raw, the exit status kept ($want)" "$why $(printf '%s' "$o" | head -2 | LC_ALL=C tr -c '\n -~' '?' | tr '\n' '|' | cut -c1-200)"; fi
}
s34_run "spec-hash.sh, a spec path" 1 spec-hash.sh "$S34_W/a$S34_H.md"
s34_run "spec-attest.sh, an option" 1 spec-attest.sh "--a$S34_H"
s34_run "forge-check.sh, an argument" 2 forge-check.sh "--a$S34_H"
s34_run "forge-check.sh, the instance" 2 forge-check.sh --instance "$S34_W/no$S34_H" --base a --head b --forge none
s34_run "test-map.sh, an option" 2 test-map.sh "--a$S34_H"
s34_run "model-probe.sh, an argument" 2 model-probe.sh "--a$S34_H"
s34_run "plugin-skew.sh, a tree" 2 plugin-skew.sh "/nope$S34_H"
s34_run "session-hooks.sh, an instance" 2 session-hooks.sh "/nope$S34_H"
s34_run "plugin-version.sh, a version" 1 plugin-version.sh --compare "1.0$S34_H" 1.0.0
s34_run "part.sh, an edition" 1 part.sh 2 "$S34_W/ed$S34_H"
s34_run "board.sh, an argument" 2 board.sh "--a$S34_H"
s34_run "stamp.sh, an answers file" 1 stamp.sh "$S34_W/ans$S34_H" "$S34_W/tgt"
s34_run "refresh-instance.sh, an instance" 1 refresh-instance.sh "$S34_W/no$S34_H"
s34_run "unstamp.sh, an instance" 1 unstamp.sh --dry-run "$S34_W/no$S34_H"
s34_run "trunk-audit.sh, an instance" 2 trunk-audit.sh "$S34_W/no$S34_H"
# A bare --claude looped for ever on 0bfeb7e5 (read there, under an alarm): now a refusal, under the same alarm.
S34_O="$(cd "$S34_W" && s34 perl -e 'alarm 20; exec @ARGV' bash "$ROOT/scripts/model-probe.sh" --claude 2>&1)"; S34_RC=$?
if [[ "$S34_RC" -eq 2 ]] && [[ "$S34_O" == *"[MP-USAGE]"* ]] && s34_coded "$S34_O"; then ok "0251 model probe: a bare --claude refuses MP-USAGE with exit 2 at once (it looped for ever)"
else bad "0251 model probe: a bare --claude refuses MP-USAGE with exit 2 at once" "rc $S34_RC: $(printf '%s' "$S34_O" | head -2 | tr '\n' '|')"; fi
# The forge's own text: a 403 message, a plan answer and a 404 message carrying the hostile value, and a status line
# with ESC.
S34_STUB="$WORK/s34-forge-stub.sh"
cat > "$S34_STUB" <<'S34STUB'
#!/usr/bin/env bash
m="$(printf 'no\033[2J\a\r\nNext: FORGED-0251 \302\233y\342\200\256z')"
case "$S34_MODE:$1" in
  m403:*) printf '403\n%s\n' "$(jq -nc --arg m "$m" '{message: $m}')" ;;
  plan:*) printf '403\n%s\n' "$(jq -nc --arg m "Upgrade to GitHub Pro$(printf '\033[2J')$m" '{message: $m}')" ;;
  m404:repos/*/rules/*) printf '200\n[]\n' ;;
  m404:repos/*/protection) printf '404\n%s\n' "$(jq -nc --arg m "$m" '{message: $m}')" ;;
  m404:*) printf '200\n{"allow_rebase_merge":false}\n' ;;
  status:*) printf '40\033[2J3\n{}\n' ;;
esac
S34STUB
chmod +x "$S34_STUB"
S34_FC="$WORK/s34-fc"; fc_forge_fixture "$S34_FC" trunk
for S34_M in m403 plan m404 status; do
  S34_O="$(cd "$S34_FC" && s34 env S34_MODE="$S34_M" bash "$S34_FC/.claude/hooks/forge-check.sh" --instance "$S34_FC" --base main --head spec/0002-other --forge github --repo o/r --forge-query "$S34_STUB" 2>&1)"; S34_RC=$?
  if [[ "$S34_RC" -eq 1 ]] && ! s34_raw "$S34_O" && s34_coded "$S34_O"; then ok "0251 forge text $S34_M: the forge answer is printed bounded, coded with its Next line, the verdict kept (exit 1)"
  else bad "0251 forge text $S34_M: the forge answer is printed bounded, coded with its Next line, the verdict kept (exit 1)" "rc $S34_RC $(p25_od "$S34_O") $(printf '%s' "$S34_O" | LC_ALL=C tr -c '\n -~' '?' | grep -E 'FC-|FORGED' | head -3 | cut -c1-200 | tr '\n' '|')"; fi
done
# The scope hook's trunk: a branch git takes, named with U+202E and U+009B, at both sites that print it.
S34_T="$(printf 'ma\342\200\256in\302\233x')"; S34_SC="$WORK/s34-scope"
mkdir -p "$S34_SC/.claude" "$S34_SC/src" && s34 git -C "$S34_SC" init -q && s34 git -C "$S34_SC" commit -q --allow-empty -m seed && s34 git -C "$S34_SC" branch -m "$S34_T"
jq -nc --arg t "$S34_T" '{scaffolded: true, trunk: $t, gate_command: "true", roles: {src: "src", tests: "tests"}}' > "$S34_SC/.claude/sdd.json"
# SH-NO-PATH is reached only by a tool input with no path, which the client does not send: the text of that answer is the case.
for S34_P2 in "SH-NO-PATH|{\"tool_name\":\"Write\",\"tool_input\":{}}" "SH-TRUNK-WRITE|$(edit_payload "$S34_SC/src/a.js")"; do
  run_hook "$HOOKS/scope-hook.sh" "$S34_SC" "${S34_P2#*|}"
  S34_C="$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null)"
  if [[ "$HOOK_RC" -eq 0 && "$S34_C" == *"${S34_P2%%|*}"* ]] && ! s34_raw "$S34_C" && [[ "$S34_C" == *"main"* ]]; then
    ok "0251 scope hook ${S34_P2%%|*}: a trunk named with U+202E and U+009B reaches the advisory bounded as text"
  else bad "0251 scope hook ${S34_P2%%|*}: a trunk named with U+202E and U+009B reaches the advisory bounded as text" "rc $HOOK_RC $(p25_od "$S34_C") $(printf '%s' "$S34_C" | cut -c1-160)"; fi
done
# The two other session hooks row 27 names: the regrounding hook quotes a configured core.hooksPath through its own
# path-set filter, and the bypass deny prints fixed text only. Both are green on the old bytes too: records cases.
S34_RG="$S34_W/regrounding"; mkdir -p "$S34_RG/.claude" "$S34_RG/.githooks" && s34 git -C "$S34_RG" init -q && printf '{}\n' > "$S34_RG/.claude/sdd.json"
s34 git -C "$S34_RG" config core.hooksPath "x$(printf '\033[2J\342\200\256\302\233')y"
run_hook "$HOOKS/regrounding-hook.sh" "$S34_RG" "$(hook_payload startup)"
S34_C="$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null)"
if [[ "$HOOK_RC" -eq 0 && "$S34_C" == *"SR-HOOKS-NOT-ARMED"* ]] && ! s34_raw "$S34_C"; then
  ok "0251 regrounding hook: a core.hooksPath carrying ESC, U+202E and U+009B reaches the session line replaced, never raw"
else bad "0251 regrounding hook: a core.hooksPath carrying ESC, U+202E and U+009B reaches the session line replaced, never raw" "rc $HOOK_RC $(p25_od "$S34_C") $(printf '%s' "$S34_C" | cut -c1-160)"; fi
run_hook "$HOOKS/bypass-deny.sh" "$S34_RG" "$(bash_payload "git commit --no-verify -m \"$(printf '\033[2J\342\200\256')\"")"
S34_C="$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null)"
if [[ "$S34_C" == *"CM-BYPASS-SPELLED"* ]] && ! s34_raw "$S34_C"; then
  ok "0251 bypass deny: a denied command carrying ESC and U+202E is not echoed in the reason"
else bad "0251 bypass deny: a denied command carrying ESC and U+202E is not echoed in the reason" "rc $HOOK_RC $(p25_od "$S34_C") $(printf '%s' "$S34_C" | cut -c1-160)"; fi
fi; shard_region_end
# <<< SHARD-END hostile-0251

# >>> SHARD-BEGIN printer-pins-0251 tier=push cost=1
if shard_region printer-pins-0251; then
# ONE TRUNK NAME CARRYING EVERY CONTROL A BRANCH NAME CAN HOLD (C1 at both ends and inside, the directional marks,
# the line and paragraph separators): the scope hook prints the plain name, the audit a mark for each byte, and neither one of them raw.
S34_CT=""; for S34_K in 302\\200 302\\205 302\\237 342\\200\\216 342\\200\\217 342\\200\\250 342\\200\\251 342\\200\\252 342\\200\\256 342\\201\\246 342\\201\\251 330\\234; do S34_CT="$S34_CT $S34_K"; done
S34_T="ma$(for S34_K in $S34_CT; do printf "\\$S34_K"; done)in"; S34_SC="$WORK/s34-every"; S34_WHY=""
mkdir -p "$S34_SC/.claude" "$S34_SC/src" && s34 git -C "$S34_SC" init -q && s34 git -C "$S34_SC" commit -q --allow-empty -m seed && s34 git -C "$S34_SC" branch -m "$S34_T"
jq -nc --arg t "$S34_T" '{scaffolded: true, trunk: $t, gate_command: "true", roles: {src: "src", tests: "tests"}}' > "$S34_SC/.claude/sdd.json"
run_hook "$HOOKS/scope-hook.sh" "$S34_SC" "$(edit_payload "$S34_SC/src/a.js")"
S34_H1="$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null)"; [[ "$S34_H1" == *"[SH-TRUNK-WRITE]"*"main;"* ]] || S34_WHY="$S34_WHY the hook names no plain trunk;"
jq --arg t "${S34_T}x" '.trunk = $t' "$S34_SC/.claude/sdd.json" > "$S34_SC/sdd" && mv "$S34_SC/sdd" "$S34_SC/.claude/sdd.json"
S34_H2="$(s34 bash "$SCRIPTS/trunk-audit.sh" "$S34_SC" 2>&1)"; [[ "$S34_H2" == *"[SLH-TRUNK-NOT-A-BRANCH]"*'"ma?'*'?inx"'* ]] || S34_WHY="$S34_WHY the audit names no trunk;"
for S34_K in $S34_CT; do
  ! LC_ALL=C grep -qF "$(printf "\\$S34_K")" <<< "$S34_H1" || S34_WHY="$S34_WHY the hook prints $S34_K;"
  ! LC_ALL=C grep -qF "$(printf "\\$S34_K")" <<< "$S34_H2" || S34_WHY="$S34_WHY the audit prints $S34_K;"
done
if [[ -z "$S34_WHY" ]]; then ok "0251 text bound: a trunk name carrying every control a branch can hold reaches neither the scope hook's advisory nor the audit's refusal raw"
else bad "0251 text bound: a trunk name carrying every control a branch can hold reaches neither the scope hook's advisory nor the audit's refusal raw" "$S34_WHY $(printf '%s' "$S34_H1$S34_H2" | LC_ALL=C tr -c '\n -~' '?' | cut -c1-240)"; fi
# A value carrying a Next line through slh_say starts no line, and an empty Next text prints no Next line.
S34_O="$(p25_lib 'slh_say 2 t.sh "%t Next: %t" "[ST-X] a $1" "go." ; slh_say 2 t.sh "%t Next: %t" "[ST-X] b" ""' "$(printf 'v\nNext: FORGED-0251')")"
if [[ "$(printf '%s\n' "$S34_O" | grep -c '^Next: ')" == 1 && "$S34_O" == *"Next: go."* ]] && ! grep -q '^Next: FORGED' <<< "$S34_O"; then
  ok "0251 printer: a value carrying a Next line starts no line, and an empty Next text prints none"
else bad "0251 printer: a value carrying a Next line starts no line, and an empty Next text prints none" "$(printf '%s' "$S34_O" | tr '\n' '|')"; fi
# Body 2 of 0245-b: with jq absent, "required": false does not clear the refusal (so the old offer was false).
[[ -d "$NOJQ_BIN" ]] || build_nojq_bin
S34_J="$WORK/s34-nojq"; mkdir -p "$S34_J/.claude"; printf '{"trunk":"main","attestation":{"required":false}}\n' > "$S34_J/.claude/sdd.json"
S34_O="$(PATH="$NOJQ_BIN" "$NOJQ_BIN/bash" -c '. "$1"; slh_attest_load "$2"; echo "rc=$?"' s34 "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$S34_J" 2>&1)"
if [[ "$S34_O" == *"SLH-ATTEST-UNVERIFIABLE"*"rc=1"* && "$S34_O" == *'not cleared by setting'* ]]; then ok "0251 body 2: with jq absent a block saying required false is still refused, and the refusal says so"
else bad "0251 body 2: with jq absent a block saying required false is still refused, and the refusal says so" "$(printf '%s' "$S34_O" | tail -3 | cut -c1-200 | tr '\n' '|')"; fi
fi; shard_region_end
# <<< SHARD-END printer-pins-0251

# >>> SHARD-BEGIN bodies-0251 tier=push cost=15
if shard_region bodies-0251; then
# THE TWO SWITCH SENTENCES, READ AT BOTH LAYERS (the validator's C1, Q6): a commit and a forge check, so the bodies of
# SLH-ATTEST-MISSING and of SLH-ATTEST-UNVERIFIABLE (required with no custody) say what each layer does.
# The hook: required false clears the commit at once, for both.
s34_hook_body() { # s34_hook_body <label> <block jq> <code>: refused under the block, then committed once required is false
  local o rc o2 rc2
  s33_copy "b34-$1"; s33_sdd "$S33_D" "$2"; : > "$S33_D/.claude/approvers.pub"; s33_c "$S33_D" block
  s33_active_unapproved "spec/0001-$1"; echo z > "$S33_D/src/b.js"; s33 git -C "$S33_D" add -A
  o="$(s33 git -C "$S33_D" commit -qm "build on $1" 2>&1)"; rc=$?
  s33_sdd "$S33_D" '.attestation.required = false'; s33 git -C "$S33_D" add -A
  o2="$(s33 git -C "$S33_D" commit -qm "build on $1, required false" 2>&1)"; rc2=$?
  [[ -z "${S34_QUOTE:-}" ]] || printf '== body %s, the commit (rc %s):\n%s\n== body %s, the commit with required false (rc %s):\n%s\n' "$1" "$rc" "$o" "$1" "$rc2" "$o2" >> "$S34_QUOTE"
  if [[ "$rc" -ne 0 && "$o" == *"[$3]"* && "$rc2" -eq 0 && "$o2" != *"[$3]"* ]]; then
    ok "0251 body $1 at the hook: refused as $3, and the commit that sets required false passes at once"
  else bad "0251 body $1 at the hook: refused as $3, and the commit that sets required false passes at once" "rc $rc then $rc2: $(printf '%s' "$o$o2" | grep -E 'SLH-|Next' | head -4 | cut -c1-200 | tr '\n' '|')"; fi
}
s34_hook_body 5 '.attestation = {"required": true, "custody": "signer", "verify_with": ".claude/approvers.pub"}' SLH-ATTEST-MISSING
s34_hook_body 4 '.attestation = {"required": true}' SLH-ATTEST-UNVERIFIABLE
# The forge, body 5: a base whose block is whole judges the pull request that sets required false by the base's
# block, so the switch applies from the pull request after the one that carries it.
s34_fc() { S33_OUT="$(cd "$1" && s33 env FC_STUB_MODE=ok bash "$1/.claude/hooks/forge-check.sh" --instance "$1" --base main --head "$2" --forge github --repo o/r --forge-query "$FC_STUB" 2>&1)"; S33_RC=$?; }
s34_close() { # s34_close <dir> <num> <branch> [<jq>]: spec <num> ACTIVE unapproved on main, then its close with src code on <branch>
  printf '# Spec %s - b\n\nStatus: ACTIVE\n\n## Goal\nB.\n\n## Closing report\n- pending\n' "$2" > "$1/specs/$2-b.md"
  printf '| %s | B | ACTIVE | wip |\n' "$2" >> "$1/specs/STATUS.md"; s33_c "$1" "$2 active, no approval"
  s33 git -C "$1" checkout -q -b "$3" main; mkdir -p "$1/src"; printf '%s\n' "$2" > "$1/src/$2.txt"
  fc_closed_spec "$2" b > "$1/specs/$2-b.md"; [[ -z "${4:-}" ]] || s33_sdd "$1" "$4"
  sed "s/^| $2 | B | ACTIVE | wip |\$/| $2 | B | CLOSED | shipped |/" "$1/specs/STATUS.md" > "$1/specs/STATUS.new" && mv "$1/specs/STATUS.new" "$1/specs/STATUS.md"
  s33_c "$1" "close $2"; s33 git -C "$1" checkout -q main
}
S34_B="$WORK/s34-body5"; fc_forge_fixture "$S34_B" trunk
s34_close "$S34_B" 0003 spec/0003-off '.attestation.required = false'
s34_fc "$S34_B" spec/0003-off; S34_R1="$S33_RC"; S34_O1="$S33_OUT"
s33 git -C "$S34_B" -c core.hooksPath=/dev/null merge -q --no-ff -m "merge 0003" spec/0003-off >/dev/null 2>&1
s34_close "$S34_B" 0004 spec/0004-next
s34_fc "$S34_B" spec/0004-next; S34_R2="$S33_RC"; S34_O2="$S33_OUT"
[[ -z "${S34_QUOTE:-}" ]] || printf '== body 5, the forge check of the pull request that sets required false (rc %s):\n%s\n== body 5, the forge check of the next pull request (rc %s):\n%s\n' "$S34_R1" "$S34_O1" "$S34_R2" "$S34_O2" >> "$S34_QUOTE"
if [[ "$S34_R1" -eq 1 && "$S34_O1" == *"SLH-ATTEST-MISSING"* && "$S34_O1" == *"[FC-ATTESTATION-FROM-BASE]"* \
      && "$S34_R2" -eq 0 && "$S34_O2" != *"SLH-ATTEST-MISSING"* ]]; then
  ok "0251 body 5 at the forge: the pull request that sets required false is refused under the base's block, and the next one passes"
else bad "0251 body 5 at the forge: the pull request that sets required false is refused under the base's block, and the next one passes" "rc $S34_R1 then $S34_R2: $(printf '%s' "$S34_O1$S34_O2" | grep -E 'SLH-|FC-|PASS' | head -4 | cut -c1-200 | tr '\n' '|')"; fi
# The forge, body 4: a base whose block is not whole (required with no custody) reads the merged file, so the pull
# request that sets required false passes at once.
S34_B="$WORK/s34-body4"; fc_forge_fixture "$S34_B" trunk
s33_sdd "$S34_B" '.attestation = {"required": true}'; s33_c "$S34_B" "a block with no custody"
s34_close "$S34_B" 0003 spec/0003-off '.attestation.required = false'
s34_fc "$S34_B" spec/0003-off
[[ -z "${S34_QUOTE:-}" ]] || printf '== body 4, the forge check under a base whose block is not whole (rc %s):\n%s\n' "$S33_RC" "$S33_OUT" >> "$S34_QUOTE"
if [[ "$S33_RC" -eq 0 && "$S33_OUT" != *"SLH-ATTEST-"* ]]; then
  ok "0251 body 4 at the forge: under a base whose block is not whole, the pull request that sets required false passes at once"
else bad "0251 body 4 at the forge: under a base whose block is not whole, the pull request that sets required false passes at once" "$(s33_why)"; fi
fi; shard_region_end
# <<< SHARD-END bodies-0251

# >>> SHARD-BEGIN older-library-0251 tier=push cost=7
if shard_region older-library-0251; then
# A LIBRARY A RELEASE BEHIND THE CHECK. The forge check runs with the library of the checkout it judges, so the
# library may predate the printer. Three shapes made from the current library by cutting functions out: whole, one
# with slh_line and no slh_say (the shape of the libraries from 2.19.0), one with slh_bound and neither (the shape
# of v2.15.0). Each through the four ways the check prints a line of its own (fc_usage, could_not_run, fc_say and
# fc_report): the code, the Next line where the printer takes one, the exit status, the stdout token, and no
# "command not found" from the check. On the last shape the trunk audit itself stops at its header for want of
# slh_line, as the audit of the release before did on the same library: that is the check of the library at load,
# out of this case, and only the forge check's own lines are read there.
s34_cut() { # s34_cut <out> "<fn> ...": the current library with the named multi-line functions removed
  awk -v cut=" $2 " '{ if (!f && match($0, /^[a-z_]+\(\) \{/)) { n = substr($0, 1, index($0, "(") - 1); if (index(cut, " " n " ")) f = 1 }
    if (f) { if ($0 ~ /^\}/) f = 0; next } print }' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" > "$1"
}
S34_OL="$(mktemp -d "$WORK/s34-older.XXXXXX")"
s34_cut "$S34_OL/whole.sh" ""; s34_cut "$S34_OL/no-say.sh" "slh_say slh_say_items"
s34_cut "$S34_OL/bound-only.sh" "slh_say slh_say_items slh_line slh_line_next"
S34_SHAPES="$(for s in whole no-say bound-only; do printf '%s:%s:%s ' "$s" "$(bash -c '. "$1" >/dev/null 2>&1; type -t slh_say' x "$S34_OL/$s.sh")" "$(bash -c '. "$1" >/dev/null 2>&1; type -t slh_line' x "$S34_OL/$s.sh")"; done)"
[[ "$S34_SHAPES" == "whole:function:function no-say::function bound-only:: " ]] || bad "0251 older library fixture: the three shapes carry the printers they are named for" "$S34_SHAPES"
for S34_S in whole no-say bound-only; do
  S34_D="$S34_OL/i-$S34_S"; mkdir -p "$S34_D/src" "$S34_D/specs" "$S34_D/.claude/hooks" "$S34_D/.githooks"
  s34 git -C "$S34_D" init -q
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","roles":{"src":"src","tests":"tests"}}\n' > "$S34_D/.claude/sdd.json"
  cp "$S34_OL/$S34_S.sh" "$S34_D/.githooks/setlist-hook-lib.sh"; cp "$ROOT/scripts/trunk-audit.sh" "$ROOT/scripts/forge-check.sh" "$S34_D/.claude/hooks/"
  printf '# Spec 0001 - thing\n\nStatus: ACTIVE\n\n## Goal\nx\n\n## Closing report\n- pending\n' > "$S34_D/specs/0001-thing.md"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n' > "$S34_D/specs/STATUS.md"
  s34 git -C "$S34_D" add -A && s34 git -C "$S34_D" -c core.hooksPath=/dev/null commit -qm seed
  s34 git -C "$S34_D" checkout -qb nosdd && s34 git -C "$S34_D" rm -q .claude/sdd.json && s34 git -C "$S34_D" -c core.hooksPath=/dev/null commit -qm nosdd && s34 git -C "$S34_D" checkout -q main
  s34 git -C "$S34_D" checkout -qb cfg && printf '{"trunk":"main","scaffolded":true,"gate_command":"true","roles":{"src":"src","tests":"tests"},"x":1}\n' > "$S34_D/.claude/sdd.json"
  s34 git -C "$S34_D" -c core.hooksPath=/dev/null commit -qam cfg && s34 git -C "$S34_D" checkout -q main
  # case|arguments|exit|stdout's last line|code|Next line expected (1) or not (0)
  for S34_C in "fc_usage|--bogus-0251|2||FC-USAGE|1" \
               "could_not_run|--instance $S34_D --base no-such-0251 --head main --forge none|2||FC-REF-UNRESOLVED|1" \
               "fc_say|--instance $S34_D --base main --head nosdd --forge none|1|NOT-AN-INSTANCE|FC-NOT-AN-INSTANCE|1" \
               "fc_report|--instance $S34_D --base main --head cfg --forge none|0|PASS (custody: none declared)|FC-ENFORCEMENT-PATH-TOUCHED|0"; do
    IFS='|' read -r S34_K S34_A S34_X S34_T S34_CODE S34_NX <<< "$S34_C"
    [[ "$S34_S" == bound-only && "$S34_K" == fc_report ]] && { S34_X=2; S34_T=""; }
    # shellcheck disable=SC2086  # the arguments are one case's words, split as written
    S34_OUT="$(cd "$S34_D" && s34 bash .claude/hooks/forge-check.sh $S34_A 2>"$S34_OL/err")"; S34_RC=$?
    S34_E="$(cat "$S34_OL/err")"; S34_WHY=""
    [[ "$S34_RC" -eq "$S34_X" ]] || S34_WHY="exit $S34_RC, not $S34_X;"
    [[ "$(printf '%s\n' "$S34_OUT" | tail -n1)" == "$S34_T" ]] || S34_WHY="$S34_WHY stdout ended [$(printf '%s' "$S34_OUT" | tail -n1)];"
    grep -qF "setlist forge check" <<< "$(grep -F "[$S34_CODE]" <<< "$S34_E")" || S34_WHY="$S34_WHY no line of the check carries [$S34_CODE];"
    if [[ "$S34_NX" == 1 ]]; then awk -v c="[$S34_CODE]" 'index($0, c) { f = 1; next } f { exit !/^Next: ./ } END { if (!f) exit 1 }' <<< "$S34_E" || S34_WHY="$S34_WHY no Next line under it;"; fi
    if [[ "$S34_S" == bound-only && "$S34_K" == fc_report ]]; then
      ! grep -q 'forge-check\.sh: line [0-9]*: .*command not found' <<< "$S34_E" || S34_WHY="$S34_WHY the check says command not found;"
    else grep -q 'command not found' <<< "$S34_E$S34_OUT" && S34_WHY="$S34_WHY command not found;"; fi
    if [[ -z "$S34_WHY" ]]; then ok "0251 older library $S34_S, $S34_K: the code, the Next line, exit $S34_X, the token, nothing not found"
    else bad "0251 older library $S34_S, $S34_K: the code, the Next line, exit $S34_X, the token, nothing not found" "$S34_WHY $(printf '%s' "$S34_E" | head -3 | cut -c1-160 | tr '\n' '|')"; fi
  done
done
fi; shard_region_end
# <<< SHARD-END older-library-0251

# >>> SHARD-BEGIN no-library-0251 tier=push cost=2
if shard_region no-library-0251; then
# A PLUGIN TREE WITHOUT templates/git-hooks/. Each of the scripts that load the printer from there runs on one
# input; the exit status is the one the scripts of the release before gave on the same tree (read there, written
# here), stdout equals the same command on the whole tree, and a refusal prints a code and a Next line. A
# substitution that fails under set -e used to end three of them silently, part.sh with the Part unprinted.
S34_NL="$(mktemp -d "$WORK/s34-nolib.XXXXXX")"; mkdir -p "$S34_NL/tree/templates" "$S34_NL/repo"
cp -R "$ROOT/scripts" "$S34_NL/tree/"; cp "$ROOT/setlist.md" "$S34_NL/tree/"
for S34_F in "$ROOT"/templates/*; do [[ "$(basename "$S34_F")" == git-hooks ]] || cp -R "$S34_F" "$S34_NL/tree/templates/"; done
s34 git -C "$S34_NL/repo" init -q
for S34_C in "board.sh|2|" "model-probe.sh|2|--bogus-0251" "part.sh|0|1 SETLIST" "part.sh|1|99 SETLIST" "plugin-skew.sh|2|/nonexistent-0251" \
             "plugin-version.sh|0|--compare 1.0.0 1.0.1" "refresh-instance.sh|1|$S34_NL/none" "spec-attest.sh|1|--bogus-0251" "session-hooks.sh|2|/nonexistent-0251" \
             "spec-hash.sh|1|$S34_NL/none.md" "stamp.sh|1|$S34_NL/none.ans $S34_NL/tgt" "test-map.sh|2|specs/none.md" "unstamp.sh|1|$S34_NL/none"; do
  IFS='|' read -r S34_K S34_X S34_A <<< "$S34_C"
  # shellcheck disable=SC2086  # the arguments are one case's words, split as written
  S34_OUT="$(cd "$S34_NL/repo" && s34 bash "$S34_NL/tree/scripts/$S34_K" ${S34_A//SETLIST/$S34_NL/tree/setlist.md} 2>"$S34_NL/err" </dev/null)"; S34_RC=$?
  # shellcheck disable=SC2086
  S34_WHOLE="$(cd "$S34_NL/repo" && s34 bash "$ROOT/scripts/$S34_K" ${S34_A//SETLIST/$ROOT/setlist.md} 2>/dev/null </dev/null)"
  S34_E="$(cat "$S34_NL/err")"; S34_WHY=""
  [[ "$S34_RC" -eq "$S34_X" ]] || S34_WHY="exit $S34_RC, not $S34_X;"
  [[ "$S34_OUT" == "$S34_WHOLE" ]] || S34_WHY="$S34_WHY stdout differs from the whole tree (${#S34_OUT} against ${#S34_WHOLE} bytes);"
  if [[ "$S34_X" -ne 0 ]]; then s34_coded "$S34_E" || S34_WHY="$S34_WHY no code and Next line on stderr;"; fi
  ! grep -q 'command not found' <<< "$S34_E" || S34_WHY="$S34_WHY command not found;"
  if [[ -z "$S34_WHY" ]]; then ok "0251 no library $S34_K ${S34_A##*/}: exit $S34_X as before, stdout as the whole tree, a refusal coded"
  else bad "0251 no library $S34_K ${S34_A##*/}: exit $S34_X as before, stdout as the whole tree, a refusal coded" "$S34_WHY $(printf '%s' "$S34_E" | head -2 | cut -c1-160 | tr '\n' '|')"; fi
done
fi; shard_region_end
# <<< SHARD-END no-library-0251

# EACH REFUSAL BY ITS CODE AND ITS EXIT, one row a code of five scripts whose codes no other case names. The row says
# the code, never the sentence. The two controls run first: the board and the approval work on the unbroken instance,
# so a red row below is its fault and not the fixture.
# >>> SHARD-BEGIN refusal-codes-each tier=fast cost=4
if shard_region refusal-codes-each; then
S34_CD="$WORK/s34-codes"; mkdir -p "$S34_CD/bin" "$S34_CD/tools" "$S34_CD/none" "$S34_CD/tree/.claude-plugin"
s34_inst() { # s34_inst <name> <sdd.json text>: a repository with that configuration and one spec, committed
  local d="$S34_CD/$1"; mkdir -p "$d/.claude" "$d/specs"; printf '%s\n' "$2" > "$d/.claude/sdd.json"
  printf '{"specs":{}}\n' > "$d/.claude/status.json"; printf '# Spec\n\nStatus: DRAFT\n\n## Goal\ntext\n' > "$d/specs/0001-x.md"; printf '# notes\n' > "$d/specs/notes.md"
  s34 git -C "$d" init -q && s34 git -C "$d" symbolic-ref HEAD refs/heads/main && s34 git -C "$d" add -A && s34 git -C "$d" -c core.hooksPath=/dev/null commit -qm one
}
S34_OKC='{"trunk":"main","role_paths":{"src":["src"]},"attestation":{"required":true,"custody":"forge"}}'
s34_inst ok "$S34_OKC"; s34_inst bare '{"trunk":"main"}'; s34_inst broken '{"trunk":'; s34_inst signer "${S34_OKC/forge/signer}"; s34_inst damaged "$S34_OKC"
s34_inst plain "$S34_OKC"; rm -f "$S34_CD/plain/.claude/sdd.json"
# The tree of specs/ taken out of the object store: git cannot list what the trunk holds there.
S34_T="$(s34 git -C "$S34_CD/damaged" rev-parse main:specs)" && mv "$S34_CD/damaged/.git/objects/${S34_T:0:2}/${S34_T:2}" "$S34_CD/taken-out"
printf '{"name":"x"}\n' > "$S34_CD/tree/.claude-plugin/plugin.json"
printf '#!/bin/sh\nexit 1\n' > "$S34_CD/bin/jq"; chmod +x "$S34_CD/bin/jq"
# Every tool the approval runs, ssh-keygen left out: the PATH of one command below.
for S34_T in bash sh env git jq awk sed tr cat dirname basename shasum sha256sum openssl perl head tail cut grep date mkdir mktemp mv rm sort od wc uname ls; do
  S34_P="$(command -v "$S34_T" 2>/dev/null)" && [[ "$S34_P" == /* ]] && ln -s "$S34_P" "$S34_CD/tools/$S34_T"
done
s34_code() { # s34_code <code> <exit> <what> <dir> <cmd...>: run in <dir>, refused with that code at that exit
  local code="$1" x="$2" what="$3" d="$4" o rc; shift 4
  o="$(cd "$d" && s34 "$@" 2>&1 </dev/null)"; rc=$?
  if [[ "$rc" -eq "$x" && "$o" == *"[$code]"* ]]; then ok "code $code: $what, exit $x"
  else bad "code $code: $what, exit $x" "rc $rc: $(printf '%s' "$o" | tr '\n' '|' | cut -c1-240)"; fi
}
S34_BD="$ROOT/scripts/board.sh"; S34_AT="$ROOT/scripts/spec-attest.sh"; S34_PV="$ROOT/scripts/plugin-version.sh"; S34_I="$S34_CD/ok"
S34_OUT="$(cd "$S34_I" && s34 bash "$S34_BD" --offline 2>&1 </dev/null)"; S34_RC=$?
S34_E="$(cd "$S34_I" && s34 PATH="$S34_CD/tools" "$S34_CD/tools/bash" "$S34_AT" specs/0001-x.md 2>&1 </dev/null)"; S34_X=$?
if [[ "$S34_RC" -eq 0 && "$S34_X" -eq 0 && -f "$S34_I/specs/attest/0001.json" ]]; then ok "codes, control: the board and the forge approval run on the unbroken instance, the approval with ssh-keygen off the PATH"
else bad "codes, control: the board and the forge approval run on the unbroken instance, the approval with ssh-keygen off the PATH" "board $S34_RC, approval $S34_X: $(printf '%s' "$S34_OUT$S34_E" | tr '\n' '|' | cut -c1-300)"; fi
s34_code ST-NOT-A-REPO 2 "the board outside a repository" "$S34_I" GIT_CEILING_DIRECTORIES="$S34_CD" bash "$S34_BD" --offline --dir "$S34_CD/none"
s34_code ST-NOT-AN-INSTANCE 2 "the board in a repository with no configuration" "$S34_CD/plain" bash "$S34_BD" --offline
s34_code ST-CONFIG-UNREADABLE 2 "the board on a configuration that does not parse" "$S34_CD/broken" bash "$S34_BD" --offline
s34_code ST-NO-TMPDIR 2 "the board with no temporary directory" "$S34_I" TMPDIR="$S34_CD/no-such-dir" bash "$S34_BD" --offline
s34_code ST-GIT-FAILED 2 "the board on a trunk whose specs/ git cannot list" "$S34_CD/damaged" bash "$S34_BD" --offline
s34_code ST-NO-JQ 2 "the board with a jq that does not run" "$S34_I" PATH="$S34_CD/bin:$PATH" bash "$S34_BD" --offline
s34_code ST-USAGE 2 "the board given an option it does not take" "$S34_I" bash "$S34_BD" --bogus
s34_code ST-USAGE 1 "the part reader given no id" "$S34_I" bash "$ROOT/scripts/part.sh"
s34_code ST-ARG-NOT-FOUND 2 "the skew check given a directory that is not there" "$S34_I" bash "$ROOT/scripts/plugin-skew.sh" "$S34_CD/no-such-dir"
s34_code ST-VERSION-UNREADABLE 1 "a plugin tree whose manifest has no version" "$S34_I" bash "$S34_PV" "$S34_CD/tree"
s34_code ST-USAGE 1 "a comparison given one version" "$S34_I" bash "$S34_PV" --compare 1.0.0
s34_code ST-ARG-NOT-FOUND 1 "the version of a directory that is not there" "$S34_I" bash "$S34_PV" "$S34_CD/no-such-dir"
s34_code ST-ATTEST-UNDECLARED 1 "an approval where no custody is declared" "$S34_CD/bare" bash "$S34_AT" specs/0001-x.md
s34_code ST-NO-APPROVER 1 "an approval with no identity" "$S34_I" HOME="$S34_CD/none" bash "$S34_AT" specs/0001-x.md
s34_code ST-SIGN-FAILED 1 "an approval signed with a key that is not there" "$S34_CD/signer" bash "$S34_AT" --key "$S34_CD/no-such-file" specs/0001-x.md
s34_code ST-TOOL-MISSING 3 "a signed approval with no ssh-keygen" "$S34_CD/signer" PATH="$S34_CD/tools" "$S34_CD/tools/bash" "$S34_AT" specs/0001-x.md
[[ ! -e "$S34_CD/signer/specs/attest/0001.json" ]] || bad "codes: a refused signature leaves no attestation" "$(/bin/ls "$S34_CD/signer/specs/attest")"
s34_code ST-NO-JQ 1 "an approval with a jq that does not run" "$S34_I" PATH="$S34_CD/bin:$PATH" bash "$S34_AT" specs/0001-x.md
s34_code ST-USAGE 1 "an approval of a file with no spec number" "$S34_I" bash "$S34_AT" specs/notes.md
s34_code ST-ARG-NOT-FOUND 1 "an approval of a spec that is not there" "$S34_I" bash "$S34_AT" specs/0009-none.md
fi; shard_region_end
# <<< SHARD-END refusal-codes-each
