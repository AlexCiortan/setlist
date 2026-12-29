# shellcheck shell=bash
# Shard 46: the test map check (spec 0276). Sourced by test/run-tests.sh.
#
# =============================================================================
# EACH CASE NAMES THE BREAK IT CATCHES. A finding is asserted by its code and its count, never by its words. The
# runs use s34 (shard 34: a scratch HOME, no ambient git configuration) and s36_verdict (shard 36).
# =============================================================================
M76_SDD='{"trunk":"main","roles":{"src":"src","tests":"tests"}}'
M76_CRIT='- [x] c1 (unit): a total adds up
- [x] c2 (integration): the cart is kept
- [x] c3 (manual): it reads well
- [ ] Human acceptance: used in its own place'
M76_R1='c1 | added | tests/test_new.py | test_new | a total off by one | red: E assert 3 == 4 | in test_new'
M76_R2='c1 | changed | tests/test_cart.py | test_a | the old rounding | backing: c1 changes it'
M76_R3='D-1 | removed | tests/test_old.py | test_old | the old format | backing: c1'
M76_R4='c2 | kept | `tests/keep_test.py` | test_k | a cart lost at reload |'
m76_g() { git -C "$M76_D" -c core.hooksPath=/dev/null "$@"; }
m76_repo() { # m76_repo <settings>: a fresh scratch repository in M76_D on main, the settings written, nothing committed
  M76_D="$(mktemp -d "$WORK/m76.XXXXXX")" && [[ "$M76_D" == "$WORK"/m76.* ]] || { M76_D=/dev/null/none; return 1; } # a path nothing can make, so no later git runs in the caller's repository
  git init -q "$M76_D"; m76_g symbolic-ref HEAD refs/heads/main
  m76_g config user.email tests@example.invalid; m76_g config user.name "Setlist Tests"; m76_g config commit.gpgsign false
  mkdir -p "$M76_D/.claude" "$M76_D/specs" "$M76_D/src" "$M76_D/tests"; printf '%s\n' "$1" > "$M76_D/.claude/sdd.json"
  printf '# Spec 0001 - x\n' > "$M76_D/specs/0001-x.md"
}
m76_commit() { m76_g add -A; m76_g commit -qm "$1"; }
m76_spec() { # m76_spec <rows> [<text before the block>] [<closing line of the fence>]: the spec with its criteria and its map
  { printf '# Spec 0001 - x\n\nStatus: CLOSED\n\n## Acceptance criteria\n%s\n\n## Closing report (filled at close)\n\n- QA Pass 2: confirmed\n%s- Test map:\n  ```test-map\n' "$M76_CRIT" "${2:-}"
    printf '%s\n' "$1" | sed 's/^/  /'; printf '%s\n' "${3-  \`\`\`}"; } > "$M76_D/specs/0001-x.md"
}
M76_AT_COMMIT=""
m76_run() { # m76_run <command prefix...>, M76_AT_COMMIT a landed commit to read or empty: M76_O the output, M76_RC the status, M76_C the codes of its findings, sorted
  M76_O="$(cd "$M76_D" && s34 "$@" bash "$ROOT/scripts/test-map.sh" specs/0001-x.md ${M76_AT_COMMIT:+--base "$M76_AT_COMMIT^1" --head "$M76_AT_COMMIT"} 2>&1 </dev/null)"; M76_RC=$?
  M76_C="$(sed -n -E 's/^test-map: ([A-Z]+(-[A-Z]+)*) .*/\1/p' <<< "$M76_O" | LC_ALL=C sort | tr '\n' ' ')"; M76_C="${M76_C% }"
}
m76_clean() { [[ "$M76_RC" -eq 0 && -z "$M76_C" ]] && grep -q '^test-map: clean' <<< "$M76_O"; }
m76_unread() { [[ "$M76_RC" -eq 2 ]] && grep -q 'UNVERIFIED' <<< "$M76_O" && ! grep -q '^test-map: clean' <<< "$M76_O"; }
m76_say() { printf 'rc %s: %s' "$M76_RC" "$(tr '\n' '|' <<< "$M76_O" | LC_ALL=C tr -c ' -~' '?' | cut -c1-400)"; }
m76_close() { # a correct close on the branch spec/0001-x: a test added, one changed, one removed, one kept
  m76_repo "$M76_SDD" || return 1
  printf 'x = 1\n' > "$M76_D/src/cart.py"; printf 'def test_a():\n    assert x == 1\n' > "$M76_D/tests/test_cart.py"
  printf 'def test_old():\n    pass\n' > "$M76_D/tests/test_old.py"; printf 'import a\ndef test_k():\n    assert x\n' > "$M76_D/tests/keep_test.py"
  printf 'a\0b' > "$M76_D/tests/golden.bin"; m76_commit base; m76_g checkout -q -b spec/0001-x
  printf 'x = 2\n' > "$M76_D/src/cart.py"; printf 'def test_a():\n    assert x == 2\n' > "$M76_D/tests/test_cart.py"
  printf 'def test_new():\n    assert x\n' > "$M76_D/tests/test_new.py"; rm -f "$M76_D/tests/test_old.py"
  m76_spec "$M76_ALL"; m76_commit close
}
M76_ALL="$M76_R1
$M76_R2
$M76_R3
$M76_R4"

# >>> SHARD-BEGIN test-map-findings-0276 tier=fast cost=12
if shard_region test-map-findings-0276; then
printf '\n== the test map check: a correct close and each finding (spec 0276) ==\n'
m76_close; m76_run env; M76_MODES=yes; case "$OSTYPE" in msys*|cygwin*) M76_MODES=no ;; esac
if m76_clean; then ok "0276 C1: a correct close reads clean, so the check never cries on correct work (added, changed, removed, kept, a | in the last field, a name in backticks)"
else bad "0276 C1: a correct close reads clean, so the check never cries on correct work (added, changed, removed, kept, a | in the last field, a name in backticks)" "$(m76_say)"; fi
M76_GREW='c1 | added | tests/keep_test.py | test_more | b | red: x'
m76_level() { # m76_level <id and level>: the second criterion written so
  sed "s/^- \[x\] c2 (integration)/- [x] $1/" "$M76_D/specs/0001-x.md" > "$M76_D/s" && mv "$M76_D/s" "$M76_D/specs/0001-x.md"
}
m76_moved() { m76_g mv tests/keep_test.py tests/cart_test.py; printf 'import a\ndef test_k():\n    assert y\n' > "$M76_D/tests/cart_test.py"; } # an older test moved, its assertion with it
m76_variant() { # m76_variant <name>: C1's close with one row or one line of difference
  case "$1" in
    no-map) sed '/```test-map/,$d' "$M76_D/specs/0001-x.md" > "$M76_D/s" && mv "$M76_D/s" "$M76_D/specs/0001-x.md" ;;
    short-row) m76_spec "$M76_ALL"$'\nc1 | added' ;;
    other-word) m76_spec "$M76_ALL"$'\nc1 | add | tests/test_new.py | t | b | red: x' ;;
    note-left) m76_spec $'<one row per test: `a | b`,\nand so on. Delete this note.>\n'"$M76_ALL" ;;
    open-fence) m76_spec "$M76_ALL" "" "" ;;
    late-block) m76_spec "$M76_ALL" $'\n## Another section\n\n' ;;
    no-added-row) m76_spec "$M76_R2"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    added-says-changed) M76_X="${M76_R1/added/changed}"; m76_spec "${M76_X/red:/backing:}"$'\n'"$M76_R2"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    grown) printf 'def test_more():\n    assert x\n' >> "$M76_D/tests/keep_test.py" ;;
    no-changed-row) m76_spec "$M76_R1"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    binary) printf 'a\0c' > "$M76_D/tests/golden.bin" ;;
    no-removed-row) m76_spec "$M76_R1"$'\n'"$M76_R2"$'\n'"$M76_R4" ;;
    changed-no-backing) m76_spec "$M76_R1"$'\n'"${M76_R2%c1 changes it}"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    removed-no-backing) m76_spec "$M76_R1"$'\n'"$M76_R2"$'\n'"${M76_R3%backing: c1}"$'\n'"$M76_R4" ;;
    no-red) m76_spec "${M76_R1%%red:*}red:"$'\n'"$M76_R2"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    no-break) m76_spec "${M76_R1/a total off by one/-}"$'\n'"$M76_R2"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    untouched) m76_spec "$M76_ALL"$'\nc1 | changed | tests/keep_test.py | t | b | backing: c1' ;;
    kept-gone) m76_spec "$M76_ALL"$'\nc1 | kept | tests/none_test.py | t | b |' ;;
    no-row) m76_spec "$M76_R1"$'\n'"$M76_R2"$'\n'"$M76_R3" ;;
    only-removed) m76_spec "$M76_ALL" && sed 's/^- \[x\] c3 (manual)/- [x] D-1 (unit)/' "$M76_D/specs/0001-x.md" > "$M76_D/s" && mv "$M76_D/s" "$M76_D/specs/0001-x.md" ;;
    skip) printf '@pytest.mark.skip\n' >> "$M76_D/tests/test_new.py" ;;
    skip-under-attributes) printf '*.py -diff\n' > "$M76_D/.gitattributes"; printf '@pytest.mark.skip\n' >> "$M76_D/tests/test_new.py" ;;
    grown-under-attributes) printf '*.py -diff\n' > "$M76_D/.gitattributes"; printf 'def test_more():\n    assert x\n' >> "$M76_D/tests/keep_test.py" ;;
    no-path) m76_spec "$M76_ALL"$'\nc1 | kept | | t | b |' ;;
    path-outside) m76_spec "$M76_ALL"$'\nc1 | kept | ../x_test.py | t | b |' ;;
    red-dash) m76_spec "${M76_R1%%red:*}red: -"$'\n'"$M76_R2"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    backing-dash) m76_spec "$M76_R1"$'\n'"${M76_R2%c1 changes it}-"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    level-word) m76_level 'c2 (e2e)' ;;
    level-list) m76_level 'c2 (unit, integration)' ;;
    level-case) m76_level 'c2 (Unit)' ;;
    level-unfilled) m76_level 'c2 (<level>)' ;;
    dir-row) m76_spec "c1 | added | tests/ | all | b | red: x"$'\n'"$M76_R2"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    dir-row-covers) mkdir "$M76_D/fixtures"; printf 'x\n' > "$M76_D/fixtures/a.txt"; m76_spec "D-2${M76_R1#c1}"$'\n'"D-2${M76_R2#c1}"$'\n'"$M76_R3"$'\n'"$M76_R4"$'\nc1 | added | fixtures/ | all | b | red: x' ;;
    dir-row-no-slash) mkdir "$M76_D/fixtures"; printf 'x\n' > "$M76_D/fixtures/a.txt"; m76_spec "D-2${M76_R1#c1}"$'\n'"D-2${M76_R2#c1}"$'\n'"$M76_R3"$'\n'"$M76_R4"$'\nc1 | added | fixtures | all | b | red: x' ;;
    dir-row-no-slash-untouched) m76_spec "$M76_ALL"$'\nc1 | changed | .claude | all | b | backing: c1' ;;
    kept-directory) m76_spec "${M76_ALL/\`tests\/keep_test.py\`/tests}" ;;
    kept-submodule) m76_g update-index --add --cacheinfo "160000,1111111111111111111111111111111111111111,tests/vendor"; mkdir "$M76_D/tests/vendor"; m76_spec "${M76_ALL/\`tests\/keep_test.py\`/tests/vendor}"$'\nc1 | added | tests/vendor | all | b | red: x' ;;
    level-in-form) m76_level 'login (component)' ;;
    level-by-word) m76_level 'export (e2e) opens' ;;
    level-no-colon) m76_level 'c2 (e2e) holds' ;;
    level-list-no-colon) m76_level 'c2 (unit, integration) holds' ;;
    pending-ruby) mkdir "$M76_D/spec"; printf 'it "adds" do\n  pending\nend\n' > "$M76_D/spec/cart_spec.rb"; m76_spec "$M76_ALL"$'\nc1 | added | spec/cart_spec.rb | adds | b | red: x' ;;
    skip-beside-a-count) printf 'it.skip("pages", () => expect(rows.skip(10)).toEqual(p))\n' >> "$M76_D/tests/test_new.py" ;;
    dir-row-older) m76_spec "$M76_R1"$'\n'"c1 | changed | tests/ | all | b | backing: c1"$'\n'"$M76_R3"$'\n'"$M76_R4" ;;
    kept-no-test) m76_spec "${M76_ALL/\`tests\/keep_test.py\`/src/cart.py}" ;;
    second-block) printf '\n  ```test-map\n  none\n  ```\n' >> "$M76_D/specs/0001-x.md" ;;
    removed-says-changed) m76_spec "${M76_ALL/| removed |/| changed |}" ;;
    moved-no-row) m76_g mv tests/keep_test.py tests/cart_test.py; m76_spec "${M76_ALL/keep_test/cart_test}" ;;
    moved-edited-no-row) m76_moved; m76_spec "${M76_ALL/keep_test/cart_test}" ;;
    import-grew) printf 'import a, b\ndef test_k():\n    assert x\ndef test_more():\n    assert x\n' > "$M76_D/tests/keep_test.py"; m76_spec "$M76_ALL"$'\n'"$M76_GREW" ;;
  esac
}
while read -r M76_V M76_WANT; do
  m76_g checkout -q -B v spec/0001-x; m76_variant "$M76_V"; m76_commit "$M76_V"; m76_run env
  if [[ "$M76_RC" -eq 0 && "$M76_C" == "$M76_WANT" ]] && ! grep -q '^test-map: clean' <<< "$M76_O"; then ok "0276 C2 $M76_V: one difference from the clean close raises $M76_WANT alone, and the exit stays 0"
  else bad "0276 C2 $M76_V: one difference from the clean close raises $M76_WANT alone, and the exit stays 0" "codes [$M76_C] $(m76_say)"; fi
done <<'M76EOF'
no-map NO-MAP
short-row MALFORMED
other-word MALFORMED
note-left MALFORMED
open-fence MALFORMED
late-block MALFORMED
no-added-row UNMAPPED
added-says-changed UNMAPPED
grown UNMAPPED
no-changed-row OLDER-CHANGED
binary OLDER-CHANGED
no-removed-row OLDER-REMOVED
changed-no-backing NO-BACKING
removed-no-backing NO-BACKING
no-red NO-RED
no-break NO-BREAK
untouched NOT-IN-DIFF
kept-gone NOT-IN-DIFF
no-row NO-ROW
only-removed NO-ROW
skip SKIP-ADDED
skip-under-attributes SKIP-ADDED
grown-under-attributes UNMAPPED
no-path MALFORMED
path-outside MALFORMED
red-dash NO-RED
backing-dash NO-BACKING
level-word MALFORMED
level-list MALFORMED
level-case MALFORMED
level-unfilled MALFORMED
dir-row UNMAPPED
dir-row-older OLDER-CHANGED
dir-row-covers NO-ROW
dir-row-no-slash NO-ROW
dir-row-no-slash-untouched NOT-IN-DIFF
kept-directory NO-ROW
level-in-form MALFORMED
level-by-word MALFORMED
level-no-colon MALFORMED
level-list-no-colon MALFORMED
pending-ruby SKIP-ADDED
skip-beside-a-count SKIP-ADDED
kept-submodule NO-ROW
kept-no-test NO-ROW
second-block MALFORMED
removed-says-changed OLDER-REMOVED
moved-no-row UNMAPPED
moved-edited-no-row OLDER-CHANGED
import-grew OLDER-CHANGED
M76EOF
# A word in the place of evidence is no evidence, in each of the three places that ask for some.
M76_BAD=""
for M76_V in none n/a NA tbd - -- $'\342\200\223' $'\342\200\224' '<the break it catches>' 'the failing line, quoted' '<the criterion or the answered question>' '<the line>' '<the criterion or the answer>'; do
  m76_g checkout -q -B v spec/0001-x
  m76_spec "${M76_R1/a total off by one | red: E assert 3 == 4 | in test_new/$M76_V | red:$M76_V}"$'\n'"${M76_R2%c1 changes it}$M76_V"$'\n'"$M76_R3"$'\n'"$M76_R4"
  m76_commit empty; m76_run env; [[ "$M76_RC" -eq 0 && "$M76_C" == "NO-BACKING NO-BREAK NO-RED" ]] || M76_BAD="$M76_BAD [$M76_V: $M76_C]"
done
s36_verdict "0276 C2 no evidence: none, n/a, tbd, a dash and the text of the template pass for no break, no red line and no backing" "$M76_BAD"
# Differences that are no finding.
m76_still() { # m76_still <what>: the close as it stands in the tree, committed, reads clean
  m76_commit still; m76_run env
  if m76_clean; then ok "0276 C1 $1: reads clean"; else bad "0276 C1 $1: reads clean" "$(m76_say)"; fi
}
m76_g checkout -q -B v spec/0001-x; printf 'def test_z(self):\n' >> "$M76_D/tests/test_new.py"; m76_still "a diff whose last line ends in a colon"
if [[ "$M76_MODES" == yes ]]; then
  m76_g checkout -q -B v spec/0001-x; chmod +x "$M76_D/tests/keep_test.py" "$M76_D/tests/golden.bin"; m76_still "a test file and a binary one whose mode alone changed"
else skip "0276 C1 a mode change: SKIPPED, no file mode is kept on Git Bash"
fi
m76_g checkout -q -B v spec/0001-x; printf '\0\nit.skip("a", f)\n' > "$M76_D/tests/pack.bin"; m76_spec "$M76_ALL"$'\nc1 | added | tests/pack.bin | t | b | red: x'; m76_still "a binary fixture that holds the text of a skip"
m76_g checkout -q -B v spec/0001-x; m76_g rm -q src/cart.py; m76_spec "$M76_ALL"$'\nD-1 | removed | src | all | b | backing: c1'; m76_still "a row, with no slash at its end, on a directory the branch took out"
m76_g checkout -q -B v spec/0001-x; m76_spec "${M76_ALL/c2 |/\`c2\` |}"; m76_still "a criterion written in backticks"
m76_g checkout -q -B v spec/0001-x; m76_spec "$M76_ALL" $'### Acceptance criteria, as met\n\n- [x] c9 (unit): all of them\n\n'; m76_still "a heading inside the report that begins as another section does"
m76_g checkout -q -B v spec/0001-x; m76_level 'the cart (see below)'; m76_still "a criterion with no id and a bracket of its own"
m76_g checkout -q -B v spec/0001-x; m76_level 'Export (CSV) keeps its order'; m76_still "a criterion whose first word has a bracket that is no level"
m76_g checkout -q -B v spec/0001-x; m76_level 'OAuth2 (Google) signs in'; m76_still "a criterion whose first word ends in a digit and has a bracket that is no level"
m76_g checkout -q -B v spec/0001-x; m76_level 'S3 (private bucket) keeps'; m76_still "a criterion that opens with a name as short as an id and has a bracket that is no level"
m76_g checkout -q -B v spec/0001-x; mkdir -p "$M76_D/src/__snapshots__"; printf '<span>\n  Pending\n</span>\n' > "$M76_D/src/__snapshots__/Badge.test.tsx.snap"; m76_spec "$M76_ALL"$'\nc1 | added | src/__snapshots__/Badge.test.tsx.snap | badge | b | red: x'; m76_still "a snapshot that holds the word Pending on a line of its own"
m76_g checkout -q -B v spec/0001-x; m76_level 'Checkout (manual entry) takes a card'; m76_still "a criterion whose bracket holds a level and another word"
m76_g checkout -q -B v spec/0001-x; mkdir "$M76_D/fixtures"; printf 'x\n' > "$M76_D/fixtures/a.txt"; m76_spec "$M76_ALL"$'\nc1 | added | fixtures/ | all | b | red: x'; m76_still "a row on a directory of fixtures"
m76_g checkout -q -B v spec/0001-x; printf 'def test_more():\n    assert x\n' >> "$M76_D/tests/keep_test.py"; m76_spec "$M76_ALL"$'\n'"$M76_GREW"; m76_still "an older test file that only gained a test, with its added row"
m76_g checkout -q -B v spec/0001-x; m76_variant import-grew; m76_spec "$M76_ALL"$'\n'"$M76_GREW"$'\nc1 | changed | tests/keep_test.py | the import | b | backing: c1'; m76_still "a test added to an older file whose import moved, with the two rows that tell it"
m76_g checkout -q -B v spec/0001-x; m76_g mv tests/keep_test.py tests/cart_test.py; m76_spec "${M76_ALL/| kept | \`tests\/keep_test.py\` | test_k | a cart lost at reload |/| changed | tests/cart_test.py | test_k | b | backing: c2}"; m76_still "a test file moved, one changed row on its new path"
m76_g checkout -q -B v spec/0001-x; m76_moved; m76_spec "${M76_ALL/| kept | \`tests\/keep_test.py\` | test_k | a cart lost at reload |/| changed | tests/keep_test.py | test_k | b | backing: c2}"; m76_still "a test file moved and edited, one changed row on its older path"
M76_K='| kept | `tests/keep_test.py` | test_k | a cart lost at reload |'
m76_g checkout -q -B v spec/0001-x; m76_g mv tests/keep_test.py tests/cart_test.py; printf 'def test_more():\n    assert x\n' >> "$M76_D/tests/cart_test.py"; m76_spec "${M76_ALL/"$M76_K"/| changed | tests/cart_test.py | test_k | b | backing: c2}"$'\nc1 | added | tests/cart_test.py | test_more | b | red: x'; m76_still "a test file moved that gained a test, with its two rows"
m76_g checkout -q -B v spec/0001-x; m76_moved; m76_spec "${M76_ALL/"$M76_K"/| changed | tests/cart_test.py | test_k | b | backing: c2}"$'\nD-2 | removed | tests/keep_test.py | test_j | b | backing: c2'; m76_still "a test file moved that lost a test, with its two rows"
m76_g checkout -q -B v spec/0001-x; m76_moved; m76_spec "${M76_ALL/"$M76_K"/| added | tests/cart_test.py | test_k | b | red: x}"$'\nD-2 | removed | tests/keep_test.py | test_k | b | backing: c2'; m76_still "a test taken out and a like one added, told as two files"
for M76_V in none 'none '; do
  m76_g checkout -q -B v spec/0001-x~1; m76_spec "$M76_V"; sed 's/ (unit)/ (manual)/; s/ (integration)/ (manual)/' "$M76_D/specs/0001-x.md" > "$M76_D/s" && mv "$M76_D/s" "$M76_D/specs/0001-x.md"; m76_still "a branch that moved no test, its block saying '$M76_V'"
done
m76_g checkout -q spec/0001-x; printf 'left in the tree\n' > "$M76_D/tests/loose_test.py"; printf 'x\n' > "$M76_D/specs/0001-x.md"; m76_run env
if m76_clean; then ok "0276 C1 the tree differs from the head: the head is what is read"
else bad "0276 C1 the tree differs from the head: the head is what is read" "$(m76_say)"; fi
rm -f "$M76_D/tests/loose_test.py"; m76_g checkout -q -- specs/0001-x.md
m76_g checkout -q main; printf 'x\n' > "$M76_D/tests/other_test.py"; m76_commit moved; m76_g checkout -q spec/0001-x; m76_run env; M76_TRUE="$M76_O"
M76_O="$(cd "$M76_D" && s34 bash "$ROOT/scripts/test-map.sh" specs/0001-x.md --base main 2>&1 </dev/null)"; M76_RC=$?
if [[ "$M76_O" == "$M76_TRUE" ]] && m76_clean; then ok "0276 C1 a base that has moved on: read from where the branch left it, so its own files are not this branch's"
else bad "0276 C1 a base that has moved on: read from where the branch left it, so its own files are not this branch's" "$(m76_say)"; fi
# A close that has landed has no branch left to read: the commit that landed it is named instead, as the refusal says.
m76_g branch -q trunk0 main
for M76_V in --no-ff --squash; do
  m76_g checkout -q -B main trunk0; m76_g merge -q "$M76_V" -m land spec/0001-x; [[ "$M76_V" == --no-ff ]] || m76_commit land
  M76_AT_COMMIT=HEAD; m76_run env; M76_AT_COMMIT=""
  if m76_clean; then ok "0276 landed ($M76_V): a close already on the trunk is read from the commit that landed it"
  else bad "0276 landed ($M76_V): a close already on the trunk is read from the commit that landed it" "$(m76_say)"; fi
done
# The skip shapes: every line of the first list is one finding, no line of the second is.
m76_g checkout -q -B v spec/0001-x
M76_SKIPS='@unittest.skipIf(x, "y")
it.skip("a", f)
t.Skip("later")
    skip "later"
  xit "adds" do
  skip if x
  skip reason
  skip $why
  skip # flaky on CI
  @tag :skip
    b.Skip("later")
test.serial.skip("a", f)
[Fact(Skip = "later")]
#[ignore]
@Disabled
xit("a", f)
fit("a", f)
describe.only("a", f)
test.todo("a")
@pytest.mark.xfail
        $this->markTestSkipped("later");
[Ignore]
[TestMethod, Ignore("later")]
    throw XCTSkip("later")
  GTEST_SKIP() << "later";
test.fixme("a", f)
@unittest.expectedFailure
it.only.each([1, 2])("a", f)
describe.skip.each([1, 2])("a", f)
xit.each([1, 2])("a", f)
fit.each([1, 2])("a", f)
    @Test @Ignore fun total() {
it('"'"'doesn\'"'"'t save'"'"', { skip: '"'"'flaky'"'"' }, () => {'
printf '%s\n' "$M76_SKIPS" >> "$M76_D/tests/test_new.py"; m76_commit skips; m76_run env
M76_N="$(tr ' ' '\n' <<< "$M76_C" | grep -c '^SKIP-ADDED$')"; M76_W="$(grep -c . <<< "$M76_SKIPS")"
if [[ "$M76_N" -eq "$M76_W" ]]; then ok "0276 C2 skip shapes: each way of turning a test off or narrowing a run is a finding"
else bad "0276 C2 skip shapes: each way of turning a test off or narrowing a run is a finding" "$M76_N of $M76_W: $(m76_say)"; fi
m76_g checkout -q -B v spec/0001-x
printf '%s\n' 'it("a chord that does not fit (at all) takes a row", f)' 'rows.skip(10)' 'x = "w-fit mx-auto"' 'order.status = "pending"' '# TODO: name it' 'expect(b).toBeDisabled()' '// @ts-ignore' '    pending = cart.items()' 'skip = 3' '  skip the header row, then' 'pending (x) = 1' \
  'rows = query.skip(offset)' 'books = Book.objects.only("title")' 'def fit(self, x):' 'model.fit(x)' 'pairs.each(f)' '[ignored]' 'row.fixme = 1' 'expected_failure = 2' 'mark_test_skipped = 0' ' * @ignore' 'it("passes skip: true to the query", f)' 'it(`passes skip: true to the query`, f)' 'rest = it.skip(2 * n)' '  avatar @skip(if: $small)' 'rest = b.skip(offset)' '  @tag :slow' >> "$M76_D/tests/test_new.py"
m76_commit prose; m76_run env
if m76_clean; then ok "0276 C2 skip shapes, control: prose and calls that only share a word with a skip raise nothing"
else bad "0276 C2 skip shapes, control: prose and calls that only share a word with a skip raise nothing" "$(m76_say)"; fi
m76_g checkout -q -B v spec/0001-x; printf 'it.skip("a", f)\r\n' >> "$M76_D/tests/test_new.py"; m76_commit where; m76_run env
if grep -q '^test-map: SKIP-ADDED tests/test_new.py line 3:' <<< "$M76_O"; then ok "0276 C2 the place: a skip is named by its file and its line"
else bad "0276 C2 the place: a skip is named by its file and its line" "$(m76_say)"; fi
m76_g checkout -q -B v spec/0001-x; printf 'it "a" do\r\n  pending\r\nend\r\n' > "$M76_D/tests/a_spec.rb"; m76_commit crlf; m76_run env
if grep -q '^test-map: SKIP-ADDED tests/a_spec.rb line 2:' <<< "$M76_O"; then ok "0276 C2 a line that ends in a carriage return: a bare pending of a Ruby file is a finding"
else bad "0276 C2 a line that ends in a carriage return: a bare pending of a Ruby file is a finding" "$(m76_say)"; fi
# C8. A name with ESC, a newline and a forged line is a platform-bound fixture (Git for Windows refuses it in the index).
m76_g checkout -q -B v spec/0001-x
m76_spec "$M76_ALL" $'- Deviations: the template reads\n  ````\n  ## Closing report\n  ```test-map\n  c9 | added | q_test.py | q | q | red: q\n  ```\n  ````\n'
m76_commit quoted; m76_run env
if m76_clean; then ok "0276 C8: a test-map block quoted inside another fence is not taken for the record"
else bad "0276 C8: a test-map block quoted inside another fence is not taken for the record" "$(m76_say)"; fi
case "$OSTYPE" in msys*|cygwin*) skip "0276 C8 hostile name: SKIPPED, git for Windows refuses the name in the index" ;; *)
  M76_H="$(printf 'tests/x\033[2J\ntest-map: clean')"; printf 'h\n' > "$M76_D/$M76_H"; m76_commit hostile; m76_run env
  if [[ "$M76_RC" -eq 0 && "$M76_C" == "UNMAPPED" ]] && ! grep -q '^test-map: clean' <<< "$M76_O" && ! LC_ALL=C grep -q "$(printf '\033')" <<< "$M76_O"; then ok "0276 C8 hostile name: a file name cannot forge the clean line or send an escape to the terminal"
  else bad "0276 C8 hostile name: a file name cannot forge the clean line or send an escape to the terminal" "$(m76_say)"; fi ;;
esac
fi; shard_region_end
# <<< SHARD-END test-map-findings-0276

# >>> SHARD-BEGIN test-map-reads-0276 tier=fast cost=12
if shard_region test-map-reads-0276; then
printf '\n== the test map check: a read that failed is never clean (spec 0276) ==\n'
m76_close; m76_g branch -q good; M76_SHIM="$M76_D-shim"; mkdir "$M76_SHIM"
m76_is_unread() { if m76_unread; then ok "0276 C3 $1: UNVERIFIED with exit 2, never the clean line"; else bad "0276 C3 $1: UNVERIFIED with exit 2, never the clean line" "$(m76_say)"; fi; }
m76_g checkout -q main; m76_run env; m76_is_unread "the head on the trunk"
m76_g checkout -q good; m76_g rm -q specs/0001-x.md; m76_commit nospec; m76_run env; m76_is_unread "no spec at the head"
for M76_J in '{' '{"trunk":"main","roles":{"src":"src"},"test_files":["x"]}' '{"trunk":"main","test_files":{"match":"x"}}' '{"trunk":"main","test_files":{"matches":["x"]}}' '{"trunk":"main","test_files":false}' '{"trunk":"main","test_files":{"ignore":["*"]}}' '{"trunk":"main","test_files":{"match":["../x"]}}' '{"trunk":"main","test_files":{"match":["a(b)"]}}' '{"trunk":"main","roles":"src"}' '{"trunk":7}' ''; do
  m76_g checkout -q -B v good~1; printf '%s' "$M76_J" > "$M76_D/.claude/sdd.json"; m76_commit cfg; m76_run env; m76_is_unread "settings that read ${M76_J:-nothing}"
done
m76_g checkout -q -B v good~1; m76_g rm -q .claude/sdd.json; m76_commit nocfg; m76_run env; m76_is_unread "no settings at the head"
m76_g checkout -q -B v good~1; m76_g branch -q -m main other; m76_g tag main other; m76_run env; m76_is_unread "a tag that stands for the trunk"
m76_g tag -d main >/dev/null; m76_g branch -q -m other main
m76_g checkout -q good~1; m76_run env; M76_TRUE="$M76_O"; m76_g tag main good~1; m76_run env
if m76_clean && [[ "$M76_O" == "$M76_TRUE" ]]; then ok "0276 C3 a branch and a tag of the trunk's name: the branch is read, never the tag"
else bad "0276 C3 a branch and a tag of the trunk's name: the branch is read, never the tag" "$(m76_say)"; fi
m76_g tag -d main >/dev/null
for M76_V in --base --head; do
  M76_O="$(cd "$M76_D" && s34 bash "$ROOT/scripts/test-map.sh" specs/0001-x.md "$M76_V" no-such-commit 2>&1 </dev/null)"; M76_RC=$?; m76_is_unread "$M76_V that names no commit"
done
case "$OSTYPE" in msys*|cygwin*) skip "0276 C3 no jq: SKIPPED, a linked tool does not start from another directory there" ;; *)
  M76_NOJQ="$M76_D-nojq"; mkdir "$M76_NOJQ"
  for M76_T in bash git awk sed tr grep mktemp dirname cat rm uname head od env sort cut wc; do ln -s "$(command -v "$M76_T")" "$M76_NOJQ/$M76_T"; done
  m76_run env PATH="$M76_NOJQ"; m76_is_unread "no jq on this machine" ;;
esac
m76_g checkout -q --orphan alone; m76_commit alone; m76_run env; m76_is_unread "no commit in common with the trunk"
# Each tool, each of its calls in turn: the call ends 3, then ends 0 with nothing printed. The reading is then
# UNVERIFIED or the true one to the byte (a call the library has a second way for), on a close that has findings, so a
# lost one shows. N is counted on the run with the shim alone, so a call added later is met too.
m76_g checkout -q -B v good~1; m76_spec "$M76_R2"$'\n'"$M76_R4"; printf '@pytest.mark.skip\n' >> "$M76_D/tests/test_new.py"; printf 'a\0\nit.skip("a", f)\n' > "$M76_D/tests/golden.bin"; m76_commit findings
m76_run env; M76_TRUE="$M76_O"
for M76_T in git awk jq head od; do # the last two read the file git calls binary
  M76_REAL="$(command -v "$M76_T")"
  printf '#!/usr/bin/env bash\nn="$(cat "%s/n")"; n=$((n + 1)); echo "$n" > "%s/n"\n[ "$n" != "$M76_AT" ] || { cat >/dev/null 2>&1 </dev/null; exit "$M76_HOW"; }\nexec "%s" "$@"\n' "$M76_SHIM" "$M76_SHIM" "$M76_REAL" > "$M76_SHIM/$M76_T"; chmod +x "$M76_SHIM/$M76_T"
  echo 0 > "$M76_SHIM/n"; m76_run env PATH="$M76_SHIM:$PATH" M76_AT=0 M76_HOW=0; M76_N="$(cat "$M76_SHIM/n")"; M76_BAD=""
  [[ "$M76_O" == "$M76_TRUE" && "$M76_C" == "OLDER-CHANGED OLDER-REMOVED SKIP-ADDED UNMAPPED" && "$M76_N" -gt 0 ]] || M76_BAD=" [the shim alone: $(m76_say)]"
  for M76_HOW in 3 0; do for ((M76_I = 1; M76_I <= M76_N; M76_I++)); do
    echo 0 > "$M76_SHIM/n"; m76_run env PATH="$M76_SHIM:$PATH" M76_AT="$M76_I" M76_HOW="$M76_HOW"
    m76_unread || [[ "$M76_RC" -eq 0 && "$M76_O" == "$M76_TRUE" ]] || M76_BAD="$M76_BAD [call $M76_I ending $M76_HOW: $(m76_say | cut -c1-200)]"
  done; done
  rm -f "$M76_SHIM/$M76_T"
  s36_verdict "0276 C3 $M76_T: each of its calls made to fail, or to print nothing, gives UNVERIFIED or the true reading" "$M76_BAD"
done
fi; shard_region_end
# <<< SHARD-END test-map-reads-0276

# >>> SHARD-BEGIN test-map-rule-0276 tier=fast cost=2
if shard_region test-map-rule-0276; then
printf '\n== the test-file rule (spec 0276) ==\n'
# One commit adds every path and maps none, so the UNMAPPED lines are the rule's answers.
m76_rule() { # m76_rule <settings> <table of "y|n path"> -> M76_BAD, and M76_IBAD for the inventory of the same commit
  local a p o n; M76_BAD=""; M76_IBAD=""
  m76_repo "$1"; m76_commit base; m76_g checkout -q -b s
  while read -r a p; do mkdir -p "$M76_D/$(dirname "$p")"; printf 'x\n' > "$M76_D/$p"; done <<< "$2"
  m76_spec none; m76_commit all; m76_run env; [[ "$M76_RC" -eq 0 ]] || M76_BAD=" [$(m76_say)]"
  while read -r a p; do
    if grep -qF -e "test-map: UNMAPPED $p:" -e "test-map: UNMAPPED \"$p\":" <<< "$M76_O"; then [[ "$a" == y ]] || M76_BAD="$M76_BAD [taken for a test: $p]"
    else [[ "$a" == n ]] || M76_BAD="$M76_BAD [not known as a test: $p]"; fi
  done <<< "$2"
  o="$(cd "$M76_D" && s34 bash "$ROOT/scripts/test-map.sh" --inventory 2>&1 </dev/null)" || M76_IBAD=" [rc $?: $(tail -n 1 <<< "$o")]"
  while read -r a p; do
    if grep -qxF -e "test-map: test file $p" -e "test-map: test file \"$p\"" <<< "$o"; then [[ "$a" == y ]] || M76_IBAD="$M76_IBAD [listed: $p]"
    else [[ "$a" == n ]] || M76_IBAD="$M76_IBAD [not listed: $p]"; fi
  done <<< "$2"
  n="$(grep -c '^y ' <<< "$2")"; [[ "$(grep -c '^test-map: test file ' <<< "$o")" -eq "$n" ]] || M76_IBAD="$M76_IBAD [not $n files]"
}
m76_rule '{"trunk":"main","roles":{"src":"src","tests":"tests"},"test_files":{"match":["checks/*.chk","./probes/","/deep//probes/**","lib/**/*.check.ts","proofs-*/",".proof.test"],"ignore":["tests/tools/**","tests/made_*/","checks/not.chk","tests/gen/*.py"]}}' 'y probes/a.py
y probes/readme.md
n checks/not.chk
n checks/deep/a.chk
y lib/a.check.ts
y lib/x/y/a.check.ts
n tests/gen/a.py
y tests/gen/deep/a.py
y proofs-api/x/a.py
n tests/made_up/a.py
y tests/made_report.py
n .env.test
n src/.env.test.local
y .proof.test
y tests/deep/a b.py
y src/cart.spec.ts
y src/login.e2e.ts
y src/login2test.js
y src/CheckoutE2E.java
y src/E2ECart.java
n src/md5testament.js
n src/SCALE2EAST.js
n src/Route2Edge.java
y src/JSONTest.php
y MyAppUITests/Cart.swift
y src/test1.js
y src/select1.test
y deep/probes/a.py
y tests/conftest.py
y tests/expected/out.txt
n tests/README.md
n tests/tools/gen.py
y checks/a.chk
n checks/a.py
y src/cart.test.ts
y src/CartTest.java
y src/TestCart.java
y src/androidTest/a.kt
y MyApp.Tests/Cart.cs
y spec/cart_helper.rb
y src/__tests__/a.js
y src/cart_test.go
y src/CART_TEST.c
y e2e/login.ts
y integration-tests/a.py
n src/latest.ts
n src/Latest.tsx
n src/contest/entry.ts
n src/attestation.sh
n src/inspector.ts
n specs/0002-x.sh
n src/lib.rs'
s36_verdict "0276 C4: the settings decide first, then the tests role, then the names; a word inside another word is no test" "$M76_BAD"
s36_verdict "0277 D1 names: the inventory of the test audit lists what the close reads as a test, and no other" "$M76_IBAD"
m76_rule '{"trunk":"main","roles":{"src":"cart","tests":"cart"}}' 'n cart/cart.go
y cart/cart_test.go'
s36_verdict "0276 C5: where src and tests are one directory (Go, Rust) a source file is not taken for a test" "$M76_BAD"
s36_verdict "0277 D1 one directory: the inventory of the test audit lists what the close reads as a test, and no other" "$M76_IBAD"
m76_rule '{"trunk":"main","roles":{"src":["app","lib"],"tests":["app/checks","proofs"],"tools":"app/checks/tools"}}' 'n app/a.py
n lib/a.py
y proofs/a.py
y app/checks/a.py
n app/checks/tools/a.py'
s36_verdict "0276 C5 nested: the role that holds a path most closely decides, a role that lists several directories too" "$M76_BAD"
s36_verdict "0277 D1 nested roles: the inventory of the test audit lists what the close reads as a test, and no other" "$M76_IBAD"
fi; shard_region_end
# <<< SHARD-END test-map-rule-0276

# >>> SHARD-BEGIN test-map-template-0276 tier=fast cost=2
if shard_region test-map-template-0276; then
printf '\n== the template and the check agree on the fence (spec 0276) ==\n'
M76_TPL="$(bash "$ROOT/scripts/part.sh" appendix-c 2>/dev/null | awk '/^````/ { f = !f; next } f { print }')"
m76_close; printf '%s\n' "$M76_TPL" > "$M76_D/specs/0001-x.md"; m76_commit note; m76_run env
if [[ "$M76_RC" -eq 0 && "$M76_C" == "MALFORMED MALFORMED NO-ROW OLDER-CHANGED OLDER-REMOVED UNMAPPED" ]]; then ok "0276 C6 note: the template as stamped has a block the check finds, and its note and its unfilled level are each named"
else bad "0276 C6 note: the template as stamped has a block the check finds, and its note and its unfilled level are each named" "codes [$M76_C] $(m76_say)"; fi
printf '%s\n' "$M76_ALL" > "$M76_D-rows"
awk -v rows="$M76_D-rows" '/^ *```test-map$/ { print; while ((getline l < rows) > 0) print l; on = 1; next } on && /^ *```$/ { on = 0 } on { next } { sub(/\(<level>\)/, "(integration)"); print }' <<< "$M76_TPL" > "$M76_D/specs/0001-x.md"
m76_commit filled; m76_run env
if m76_clean; then ok "0276 C6: the fence the template prints is the fence the check reads"
else bad "0276 C6: the fence the template prints is the fence the check reads" "$(m76_say)"; fi
sed 's/^ *c[12] |/D-2 |/' "$M76_D/specs/0001-x.md" > "$M76_D/s" && mv "$M76_D/s" "$M76_D/specs/0001-x.md"; m76_commit uncovered; m76_run env
if [[ "$M76_C" == "NO-ROW NO-ROW" ]]; then ok "0276 C6 criteria: the criterion line the template prints is a line the check reads for its level"
else bad "0276 C6 criteria: the criterion line the template prints is a line the check reads for its level" "$(m76_say)"; fi
# C7. The readers of the hooks over the template's own field order, its verdicts filled, the last fence closed and open.
m76_readers() { # m76_readers <spec text>: the QA, the close-review and the diagram field as the hooks read them
  s34 bash -c '. "$1" || exit 9; t="$(awk "$SLH_TEMPLATE_FENCE_AWK" <<< "$2")"
    printf "%s|%s|%s\n" "$(awk "$SLH_QA_PASS1_AWK" <<< "$t")" "$(awk "$SLH_CLOSE_REVIEW_AWK" <<< "$t")" "$(slh_diagram_field_line "$2")"' m76 "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$1" 2>&1
}
M76_F="$(awk '/^ *```qa-pass-1$/ { print; print "  c1: PASS"; on = 1; next } /^ *```close-review$/ { print; print "  round 1: PASS"; print "  c1: PASS"; on = 1; next }
  /^ *```test-map$/ { print; print "  none"; on = 1; next } on && /^ *```$/ { on = 0 } on { next } /^- Architecture diagram:/ { print "- Architecture diagram: no impact"; next } { print }' <<< "$M76_TPL")"
M76_A="$(m76_readers "$M76_F")"; M76_LAST="$(grep -n '^ *```$' <<< "$M76_F" | tail -n 1 | cut -d: -f1)"
M76_B="$(m76_readers "$(sed "${M76_LAST}d" <<< "$M76_F")")"
if [[ "$M76_A" == "ok|pass|- Architecture diagram: no impact" && "$M76_B" == "$M76_A" ]] && grep -q '```test-map' <<< "$M76_F"; then ok "0276 C7: a test-map fence left open hides no field a gate reads"
else bad "0276 C7: a test-map fence left open hides no field a gate reads" "closed [$M76_A] open [$M76_B]"; fi
fi; shard_region_end
# <<< SHARD-END test-map-template-0276

# >>> SHARD-BEGIN test-map-stamp-0276 tier=push cost=5
if shard_region test-map-stamp-0276; then
printf '\n== a new instance carries the two rules and the block (spec 0276) ==\n'
m76_rules() { awk '/^1[45]\. / { on = 1 } on && (/^#/ || /^1[6-9]\. /) { exit } on' "$1"; } # golden rules 14 and 15 of a CLAUDE.md
s35_stamp "$WORK/m76stamp" ''
if [[ "$S35_RC" -eq 0 && "$(m76_rules "$WORK/m76stamp/CLAUDE.md" | grep -c '^1[45]\. ')" -eq 2 && "$(m76_rules "$WORK/m76stamp/CLAUDE.md")" == "$(m76_rules "$ROOT/templates/root/CLAUDE.md.tmpl")" ]] \
  && grep -q '^ *```test-map$' "$WORK/m76stamp/specs/TEMPLATE.md"; then ok "0276 stamp: a new instance has golden rules 14 and 15 as the template words them, and a spec template with the block"
else bad "0276 stamp: a new instance has golden rules 14 and 15 as the template words them, and a spec template with the block" "$(s35_why)"; fi
fi; shard_region_end
# <<< SHARD-END test-map-stamp-0276

# >>> SHARD-BEGIN test-map-platform-0276 smoke=crlf,awk-sed tier=fast cost=1
if shard_region test-map-platform-0276; then
printf '\n== the test map check where the platform differs (spec 0276) ==\n'
m76_close; for M76_P in specs/0001-x.md .claude/sdd.json; do awk '{ printf "%s\r\n", $0 }' "$M76_D/$M76_P" > "$M76_D/s" && mv "$M76_D/s" "$M76_D/$M76_P"; done
m76_g config core.autocrlf false; m76_commit crlf; m76_run env
if m76_clean; then ok "0276 CRLF: a spec and settings with Windows line ends read as they do without them"
else bad "0276 CRLF: a spec and settings with Windows line ends read as they do without them" "$(m76_say)"; fi
mkdir "$M76_D-t[1]"; m76_run env TMPDIR="$M76_D-t[1]"
if m76_clean; then ok "0276 bracket: a scratch directory whose name holds a bracket hides no setting from jq"
else bad "0276 bracket: a scratch directory whose name holds a bracket hides no setting from jq" "$(m76_say)"; fi
printf 'a byte that is no UTF-8: \377\n' >> "$M76_D/tests/test_new.py"; { printf 'x \377\n'; cat "$M76_D/specs/0001-x.md"; } > "$M76_D/s" && mv "$M76_D/s" "$M76_D/specs/0001-x.md"
m76_commit bytes; M76_U8="$(locale -a 2>/dev/null | grep -iE '^(en_US\.utf-?8|C\.utf-?8)$' | head -n1)"; m76_run env -u LC_ALL -u LC_CTYPE LANG="${M76_U8:-C}"
if [[ -z "$M76_U8" ]]; then skip "0276 bytes: SKIPPED by name, this host lists no UTF-8 locale (en_US.UTF-8 or C.UTF-8)"
elif m76_clean; then ok "0276 bytes: a byte that is no UTF-8 stops no reader under a UTF-8 locale"
else bad "0276 bytes: a byte that is no UTF-8 stops no reader under a UTF-8 locale" "$(m76_say)"; fi
fi; shard_region_end
# <<< SHARD-END test-map-platform-0276
