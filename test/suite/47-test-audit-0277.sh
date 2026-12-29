# shellcheck shell=bash
# Shard 47: the test audit (spec 0277). Sourced by test/run-tests.sh.
#
# =============================================================================
# EACH CASE NAMES THE BREAK IT CATCHES. The text of the skill and of its classes is read by no case, but for the map
# rows and the criteria they print, which the check of shard 46 must read clean. The scratch repositories are shard
# 46's (m76_repo, m76_commit, m76_say); the inventory over the tables of the test-file rule stands there too.
# =============================================================================
m47_inv() { # m47_inv <path, or empty> [<command prefix...>]: M76_O the output, M76_RC the status, M47_L the files listed
  local a="$1"; shift
  M76_O="$(cd "$M76_D" && s34 env ${1+"$@"} bash "$ROOT/scripts/test-map.sh" --inventory ${a:+"$a"} 2>&1 </dev/null)"; M76_RC=$?
  M47_L="$(sed -n 's/^test-map: test file //p' <<< "$M76_O" | tr '\n' ' ')"; M47_L="${M47_L% }"
}
m47_unread() { [[ "$M76_RC" -eq 2 ]] && grep -q '^test-map: UNVERIFIED' <<< "$M76_O" && ! grep -qE '^test-map: (test file|[0-9])' <<< "$M76_O"; }
m47_repo() { # m47_repo <settings>: one commit with tests in two directories, a source file and one whose name only carries the word test
  m76_repo "$1"; mkdir -p "$M76_D/tests/unit"; printf 'x\n' > "$M76_D/src/cart.py"; printf 'x\n' > "$M76_D/src/hitTest.ts"
  printf 'x\n' > "$M76_D/tests/test_a.py"; printf 'x\n' > "$M76_D/tests/unit/test_b.py"; m76_commit base
}
m47_offer() { # m47_offer <what> <offers wanted> <status wanted> [flags...]: one refresh of the instance M47_D, the offers counted by the command they name
  local w="$1" n="$2" r="$3" g; shift 3; s36_refresh "$M47_D" ${1+"$@"}; g="$(grep -c '/setlist-sdd:test-audit' <<< "$S36_OUT")"
  [[ "$g" == "$n" && "$S36_RC" == "$r" ]] || M47_BAD="$M47_BAD [$w: $g offers, rc $S36_RC]"
}
m47_spec() { mkdir -p "$(dirname "$M47_D/specs/$1")"; printf '# Spec 0001 - Test audit\n\nStatus: PARKED\n%s\n' "$2" > "$M47_D/specs/$1"; }
M47_ALL='src/hitTest.ts tests/test_a.py tests/unit/test_b.py'

# >>> SHARD-BEGIN test-audit-inventory-0277 tier=fast cost=14
if shard_region test-audit-inventory-0277; then
printf '\n== the inventory of the test audit (spec 0277) ==\n'
# D2. The command is the one the close runs, as the hooks read it.
while IFS='~' read -r M47_N M47_J M47_W; do
  m47_repo "$M47_J"; m47_inv ""; M47_C="$(sed -n 's/^test-map: test command: //p; s/^test-map: the test command does not print whole.*/not whole/p; s/^test-map: no test command is recorded for the close .*/none recorded/p' <<< "$M76_O")"
  if [[ "$M76_RC" -eq 0 && "$M47_L" == "$M47_ALL" && "$M47_C" == "$M47_W" ]]; then ok "0277 D2 $M47_N: the command named is the one the close runs, and none is made up"
  else bad "0277 D2 $M47_N: the command named is the one the close runs, and none is made up" "[$M47_C] $(m76_say)"; fi
done <<'M47EOF'
the close tier~{"trunk":"main","roles":{"src":"src","tests":"tests"},"gate_command":"old","gates":{"commit":"","close":"pytest -q && echo \"ok\"","push":"p"}}~pytest -q && echo "ok"
no gates block~{"trunk":"main","roles":{"src":"src","tests":"tests"},"gate_command":"make test"}~make test
an empty close~{"trunk":"main","roles":{"src":"src","tests":"tests"},"gate_command":"old","gates":{"commit":"","close":"","push":"p"}}~none recorded
no command~{"trunk":"main","roles":{"src":"src","tests":"tests"}}~none recorded
a command of two lines, not joined into another~{"trunk":"main","roles":{"src":"src","tests":"tests"},"gate_command":"make test\nmake lint"}~not whole
M47EOF
# D4. The commit is read, never the tree.
m47_repo "$M76_SDD"; m47_inv ""; M47_TRUE="$M76_O"
printf 'x\n' > "$M76_D/tests/test_loose.py"; m76_g rm -q tests/test_a.py; printf '{' > "$M76_D/.claude/sdd.json"; m47_inv ""
if [[ "$M76_RC" -eq 0 && "$M76_O" == "$M47_TRUE" ]]; then ok "0277 D4: a test added, one deleted and settings broken, none of it committed, change nothing"
else bad "0277 D4: a test added, one deleted and settings broken, none of it committed, change nothing" "$(m76_say)"; fi
# D6. A path limits the list, and one that is wrong is said, never an empty list.
m47_repo "$M76_SDD"; M47_BAD=""
while IFS='~' read -r M47_P M47_W; do m47_inv "$M47_P"; [[ "$M76_RC" -eq 0 && "$M47_L" == "$M47_W" ]] || M47_BAD="$M47_BAD [$M47_P: $M47_L]"; done <<'M47EOF'
tests~tests/test_a.py tests/unit/test_b.py
./tests/unit/~tests/unit/test_b.py
tests/test_a.py~tests/test_a.py
.~src/hitTest.ts tests/test_a.py tests/unit/test_b.py
M47EOF
for M47_P in tests/none 'tests/*' :/tests / // "$M76_D/tests"; do m47_inv "$M47_P"; m47_unread || M47_BAD="$M47_BAD [$M47_P: $(m76_say)]"; done
for M47_P in "" src --base --head; do # an empty path, a second path, a commit named either way
  M76_O="$(cd "$M76_D" && s34 bash "$ROOT/scripts/test-map.sh" --inventory "$M47_P" main 2>&1 </dev/null)"; M76_RC=$?; m47_unread || M47_BAD="$M47_BAD [given '$M47_P' and another: $(m76_say)]"
done
s36_verdict "0277 D6: a path limits the list, and one the commit does not hold, an empty one or a second one is refused, never read as no test" "$M47_BAD"
# A name that begins with a colon is a path, never a pattern of git's; NTFS holds no such name.
case "$OSTYPE" in msys*|cygwin*) skip "inventory, a colon first: SKIPPED, no such name on NTFS" ;; *)
  m76_g checkout -q -b colon; mkdir "$M76_D/:tests"; printf 'x\n' > "$M76_D/:tests/test_c.py"; m76_commit colon; m47_inv :tests
  if [[ "$M76_RC" -eq 0 && "$M47_L" == '":tests/test_c.py"' ]]; then ok "inventory, a colon first: the directory :tests lists its own tests, never those of tests"
  else bad "inventory, a colon first: the directory :tests lists its own tests, never those of tests" "$(m76_say)"; fi
  m76_g checkout -q main ;;
esac
# A linked worktree is read at its own commit.
m76_g worktree add -q -b linked "$M76_D-linked" main; M47_MAIN="$M76_D"; M76_D="$M76_D-linked"; printf 'x\n' > "$M76_D/tests/test_w.py"; m76_commit linked; m47_inv tests; M76_D="$M47_MAIN"
if [[ "$M76_RC" -eq 0 && "$M47_L" == 'tests/test_a.py tests/test_w.py tests/unit/test_b.py' ]]; then ok "inventory, a linked worktree: the tests of its own commit are listed, never those of the main one"
else bad "inventory, a linked worktree: the tests of its own commit are listed, never those of the main one" "$(m76_say)"; fi
# D15. A file that is no test, named under ignore as the skill asks, leaves the list, and the tests stay.
m76_g checkout -q -b named; jq '.test_files = {ignore: ["src/hitTest.ts"]}' <<< "$M76_SDD" > "$M76_D/.claude/sdd.json"; m76_commit ignore; m47_inv ""
if [[ "$M76_RC" -eq 0 && "$M47_L" == 'tests/test_a.py tests/unit/test_b.py' ]]; then ok "0277 D15: a source file whose name carries the word test, named under ignore, leaves the list and takes no test with it"
else bad "0277 D15: a source file whose name carries the word test, named under ignore, leaves the list and takes no test with it" "$(m76_say)"; fi
# D5. A read that failed is UNVERIFIED with no list, never a short one.
M47_BAD=""
for M47_J in '{' '' '{"trunk":"main","test_files":{"match":"x"}}' '{"trunk":"main","test_files":{"ignore":["*"]}}' '{"trunk":"main","roles":"src"}' '{"trunk":"main","roles":{"src":".","tests":"tests"}}' '{"trunk":"main","gates":"x"}'; do
  m76_g checkout -q -B v main; printf '%s' "$M47_J" > "$M76_D/.claude/sdd.json"; m76_commit cfg; m47_inv ""; m47_unread || M47_BAD="$M47_BAD [settings ${M47_J:-empty}: $(m76_say)]"
done
m76_g checkout -q -B v main; m76_g rm -q .claude/sdd.json; m76_commit nocfg; m47_inv ""; m47_unread || M47_BAD="$M47_BAD [no settings: $(m76_say)]"
s36_verdict "0277 D5 settings: settings that cannot be read give UNVERIFIED and no list" "$M47_BAD"
m76_g checkout -q --orphan unborn; m47_inv ""
if m47_unread; then ok "inventory, no commit yet: UNVERIFIED, never a repository with no test"
else bad "inventory, no commit yet: UNVERIFIED, never a repository with no test" "$(m76_say)"; fi
m76_g checkout -q -f main; m47_inv tests; M47_TRUE="$M76_O"
for M47_T in git jq awk; do
  M47_REAL="$(command -v "$M47_T")"; M47_BAD=""; M47_SHIM="$M76_D-shim-$M47_T"; mkdir "$M47_SHIM"
  printf '#!/usr/bin/env bash\nn="$(cat "%s/n")"; n=$((n + 1)); echo "$n" > "%s/n"\n[ "$n" != "$M76_AT" ] || { cat >/dev/null 2>&1 </dev/null; exit "$M76_HOW"; }\nexec "%s" "$@"\n' "$M47_SHIM" "$M47_SHIM" "$M47_REAL" > "$M47_SHIM/$M47_T"; chmod +x "$M47_SHIM/$M47_T"
  echo 0 > "$M47_SHIM/n"; m47_inv tests PATH="$M47_SHIM:$PATH" M76_AT=0 M76_HOW=0; M47_N="$(cat "$M47_SHIM/n")"
  [[ "$M76_O" == "$M47_TRUE" && "$M76_RC" -eq 0 && "$M47_N" -gt 0 ]] || M47_BAD=" [the shim alone: $(m76_say)]"
  for M47_H in 3 0; do for ((M47_I = 1; M47_I <= M47_N; M47_I++)); do
    echo 0 > "$M47_SHIM/n"; m47_inv tests PATH="$M47_SHIM:$PATH" M76_AT="$M47_I" M76_HOW="$M47_H"
    m47_unread || [[ "$M76_RC" -eq 0 && "$M76_O" == "$M47_TRUE" ]] || M47_BAD="$M47_BAD [call $M47_I ending $M47_H: $(m76_say | cut -c1-200)]"
  done; done
  s36_verdict "0277 D5 $M47_T: each of its calls made to fail, or to print nothing, gives UNVERIFIED or the true list" "$M47_BAD"
done
# D7, D13. A hostile name in the commit, and a hostile path given, print with nothing raw.
m47_inv "nope$S34_H"
if m47_unread && ! s34_raw "$M76_O" && s34_coded "$M76_O"; then ok "0277 D13: a hostile path given to the inventory is printed with nothing raw, a code and a Next line"
else bad "0277 D13: a hostile path given to the inventory is printed with nothing raw, a code and a Next line" "$(m76_say)"; fi
case "$OSTYPE" in msys*|cygwin*) skip "0277 D7 hostile name: SKIPPED, git for Windows refuses the name in the index" ;; *)
  M47_X="$(printf 'tests/x\033[2J\ntest-map: 0 of the 9')"; printf 'h\n' > "$M76_D/$M47_X"; m76_commit hostile; m47_inv ""
  if [[ "$M76_RC" -eq 0 && "$(grep -c '^test-map: test file ' <<< "$M76_O")" -eq 4 ]] && ! grep -q '^test-map: 0 of the 9' <<< "$M76_O" && ! LC_ALL=C grep -q "$(printf '\033')" <<< "$M76_O"; then ok "0277 D7: a file name cannot forge the count line, send an escape to the terminal or drop out of the list"
  else bad "0277 D7: a file name cannot forge the count line, send an escape to the terminal or drop out of the list" "$(m76_say)"; fi
  printf 'h\n' > "$M76_D/$(printf 'tests/c\nd.py')"; m76_commit newline; m47_inv ""
  if [[ "$M76_RC" -eq 0 ]] && grep -q '^test-map: test file .*c?d\.py' <<< "$M76_O"; then ok "0277 D7 newline: a name with a newline is marked with ?, never shown as another path"
  else bad "0277 D7 newline: a name with a newline is marked with ?, never shown as another path" "$(m76_say)"; fi ;;
esac
# D8. The rows the classes file prints and the criteria the skill prints, on a branch that did one replace, one merge
# and one remove, read clean under the check of the close; five near misses are each named.
M47_ROWS="$(awk '/^```/ { on = 0 } /^f1 \| added/ { on = 1 } on' "$ROOT/skills/test-audit/references/classes.md")"
M47_CRIT="$(sed -n 's/^  \(- \[ \] f[0-9]* (.*\)/\1/p' "$ROOT/skills/test-audit/SKILL.md")"
m76_repo "$M76_SDD"; printf 'x\n' > "$M76_D/src/cart.py"
printf 'def test_total_no_crash():\n    try:\n        total([100])\n    except Exception:\n        pass\n\ndef test_keep():\n    assert total([]) == 0\n' > "$M76_D/tests/test_cart.py"
printf 'def test_sum():\n    assert total([1, 2]) == 3\n' > "$M76_D/tests/test_sum.py"; printf 'def test_total_works():\n    assert total([2, 1]) == 3\n' > "$M76_D/tests/test_more.py"
printf 'def test_route_count():\n    assert len(routes) == 14\n' > "$M76_D/tests/test_routes.py"; m76_commit base; m76_g checkout -q -b spec/0001-x
printf 'def test_total_adds_tax():\n    assert total([100], tax=0.08) == 108\n\ndef test_keep():\n    assert total([]) == 0\n' > "$M76_D/tests/test_cart.py"
printf '@pytest.mark.parametrize("items", [[1, 2], [2, 1]])\ndef test_sum(items):\n    assert total(items) == 3\n' > "$M76_D/tests/test_sum.py"; m76_g rm -q tests/test_more.py tests/test_routes.py
m47_built() { # m47_built <what> <sed over the criteria> <sed over the rows>: the audit spec written so, committed and read
  local was="$M76_CRIT"; M76_CRIT="$(sed "$2" <<< "$M47_CRIT")"; m76_spec "$(sed "$3" <<< "$M47_ROWS")"; M76_CRIT="$was"; m76_commit "$1"; m76_run env
}
m47_built built '' ''
if m76_clean && [[ "$(grep -c . <<< "$M47_ROWS")" -eq 5 && "$(grep -c . <<< "$M47_CRIT")" -eq 3 ]]; then ok "0277 D8: the rows and the criteria the audit tells a Builder to write close clean, for a replace, a merge and a remove"
else bad "0277 D8: the rows and the criteria the audit tells a Builder to write close clean, for a replace, a merge and a remove" "rows [$M47_ROWS] criteria [$M47_CRIT] $(m76_say)"; fi
M47_BAD=""
while IFS='~' read -r M47_N M47_W M47_C M47_R; do
  m47_built "$M47_N" "$M47_C" "$M47_R"; [[ "$M76_RC" -eq 0 && "$M76_C" == "$M47_W" ]] || M47_BAD="$M47_BAD [$M47_N: $M76_C]"
done <<'M47EOF'
the level of a remove not manual~NO-ROW~s/f2 (manual)/f2 (unit)/~
none as the break of a remove~NO-BREAK~~s/^\(f2 | removed | [^|]*|[^|]*|\)[^|]*|/\1 none |/
a replace told in one row~OLDER-CHANGED~~/^f1 | removed/d
the test that stays told as kept~OLDER-CHANGED~~s/^f3 | changed/f3 | kept/
an id in another case~NO-ROW~~s/^f1 /F1 /
M47EOF
s36_verdict "0277 D8 near misses: a manual level left out, no break, one row for a replace, a merge told as kept and an id in another case are each named" "$M47_BAD"
# D8 on. Golden files that move with the replaced test take rows of their own; and a row the Builder did not build.
mkdir "$M76_D/tests/golden"; printf '108\n' > "$M76_D/tests/golden/tax.txt"; m47_built "golden, no row" '' ''; M47_BAD=""; [[ "$M76_C" == UNMAPPED ]] || M47_BAD=" [a golden file with no row: $M76_C]"
m47_built "golden" '' '$a\
f1 | added | tests/golden/tax.txt | test_total_adds_tax | the tax is ignored | red: assert 100 == 108'; m76_clean || M47_BAD="$M47_BAD [with its row: $(m76_say)]"
s36_verdict "0277 D8 golden: a golden file that comes with a replacement closes clean with a row of its own path, and is named without one" "$M47_BAD"
m76_g checkout -q main -- tests/test_cart.py; m76_g rm -q -r --cached tests/golden; mv "$M76_D/tests/golden" "$M76_D-golden"
M47_KEPT="$(sed -n 's/^ *\(f1 | kept | .*\)$/\1/p' "$ROOT/skills/test-audit/references/classes.md")"
m47_built "not built, told as removed" '' '/^f1 | added/d'; M47_BAD=""; [[ "$M76_C" == *NO-ROW* ]] || M47_BAD=" [no kept row: $M76_C]"
m47_built "not built" '' "/^f1 | removed/d; s,^f1 | added.*,$M47_KEPT,"; [[ -n "$M47_KEPT" ]] && m76_clean || M47_BAD="$M47_BAD [the kept row '$M47_KEPT': $(m76_say)]"
s36_verdict "0277 D8 not built: a replace the Builder did not build closes clean with the kept row the procedure prints, and not without it" "$M47_BAD"
fi; shard_region_end
# <<< SHARD-END test-audit-inventory-0277

# >>> SHARD-BEGIN test-audit-offer-0277 tier=push cost=19
if shard_region test-audit-offer-0277; then
printf '\n== the refresh offers the test audit and moves no exit status (spec 0277) ==\n'
S47="$WORK/s47"; mkdir -p "$S47"
M47_D="$S47/full"; s36_full "$M47_D"; M47_BAD=""; [[ "$S36_RC" -eq 0 ]] || M47_BAD=" [stamp: $(s36_why)]"
m47_offer "a report" 1 0; m47_offer "an apply" 1 0 --apply; m47_offer "the delta" 0 0 --delta
M47_S="$(cat "$M47_D/.claude/settings.json")"; jq '.hooks = {}' <<< "$M47_S" > "$M47_D/.claude/settings.json"; s36_commit "$M47_D" unwired
m47_offer "a report on a wiring left out" 1 0; m47_offer "an apply it cannot finish" 1 3 --apply
printf '%s\n' "$M47_S" > "$M47_D/.claude/settings.json"; s36_commit "$M47_D" wired
s36_verdict "0277 D9: the offer stands once in a report and an apply and moves no exit status, 0, 0 and 3; the delta prints none" "$M47_BAD"
M47_BAD=""; mkdir "$S47/shim"
printf '#!/usr/bin/env bash\nfor a in "$@"; do [ "$a" != grep ] || exit 128; done\nexec "%s" "$@"\n' "$(command -v git)" > "$S47/shim/git"; chmod +x "$S47/shim/git"
S36_RC=0; S36_OUT="$(s36_env env PATH="$S47/shim:$PATH" bash "$ROOT/scripts/refresh-instance.sh" "$M47_D" </dev/null 2>&1)" || S36_RC=$?
[[ "$S36_RC" -eq 0 && "$(grep -c '/setlist-sdd:test-audit' <<< "$S36_OUT")" -eq 1 ]] || M47_BAD=" [$(s36_why)]"
s36_verdict "0277 D12: a search of the specs that fails prints the offer and ends the refresh as before" "$M47_BAD"
fi; shard_region_end
# <<< SHARD-END test-audit-offer-0277

# >>> SHARD-BEGIN test-audit-record-0277 tier=push cost=16
if shard_region test-audit-record-0277; then
printf '\n== what ends the offer of the test audit, and where none is made (spec 0277) ==\n'
S47="$WORK/s47r"; mkdir -p "$S47"; M47_D="$S47/full"; s36_full "$M47_D"; M47_BAD=""; [[ "$S36_RC" -eq 0 ]] || M47_BAD=" [stamp: $(s36_why)]"
m47_spec 0001-notes.md 'Test audit: what we learned'; m47_spec old/0002-test-audit.md 'Test audit: plugin 2.22.0'; m47_spec 0003-x.md 'Goal: a Test audit: plugin 2.22.0 line'; s36_commit "$M47_D" prose
m47_offer "a sentence that begins so, a file below another directory, a line that only quotes it" 1 0
M47_H="$(sed -n 's/.*`\([^`]*plugin \)<version>`.*/\12.22.0/p' "$ROOT/skills/test-audit/SKILL.md")" # the line the skill writes: the one that names a plugin version
M47_P="$(sed -n "s/.*git grep -n -E '\([^']*plugin[^']*\)' HEAD -- '\([^']*\)'.*/\1/p" "$ROOT/skills/validate/SKILL.md")"; M47_G="$(sed -n "s/.*git grep -n -E '\([^']*plugin[^']*\)' HEAD -- '\([^']*\)'.*/\2/p" "$ROOT/skills/validate/SKILL.md")"
m47_check() { git -C "$M47_D" grep -l -E "${M47_P:-none}" HEAD -- "${M47_G:-none}" 2>/dev/null; } # the search of validate, its pattern and its files taken from its text
[[ -z "$(m47_check)" ]] || M47_BAD="$M47_BAD [validate reads a record in $(m47_check | tr '\n' ' ')]"
m47_spec 0004-test-audit.md "$M47_H"; git -C "$M47_D" add -A; m47_offer "a spec not committed" 1 0
s36_commit "$M47_D" parked; m47_offer "a report after a PARKED one is committed" 0 0; m47_offer "an apply after it" 0 0 --apply
[[ "$(m47_check)" == HEAD:specs/0004-test-audit.md ]] || M47_BAD="$M47_BAD [validate finds '$(m47_check)' for '$M47_H']"
s36_verdict "0277 D10: a committed spec that records an audit ends the offer, a PARKED one too; an uncommitted one, and a line that is no record, do not" "$M47_BAD"
m47_spec 0004-test-audit.md "$M47_H"$'\r'; s36_commit "$M47_D" crlf; M47_BAD=""; m47_offer "a report" 0 0; [[ "$(m47_check)" == HEAD:specs/0004-test-audit.md ]] || M47_BAD="$M47_BAD [validate finds '$(m47_check)']"
s36_verdict "a record line that ends in a carriage return ends the offer, and validate reads it" "$M47_BAD"
M47_D="$S47/forge"; s36_add "$M47_D"; M47_BAD=""; [[ "$S36_RC" -eq 0 ]] || M47_BAD=" [forge add: $(s36_why)]"
m47_offer "a report" 0 0; m47_offer "an apply" 0 0 --apply
s36_verdict "0277 D11: a repository with the forge check alone, which has no specs, is offered none" "$M47_BAD"
M47_D="$S47/plain"; cp -R "$S47/full" "$M47_D"; mv "$M47_D/.git" "$S47/plain-git"; M47_BAD=""; m47_spec 0004-test-audit.md "none"
m47_offer "a report" 0 0
s36_verdict "0277 D11 no repository: a directory that is no git repository, where no audit can be committed, is offered none" "$M47_BAD"
fi; shard_region_end
# <<< SHARD-END test-audit-record-0277
