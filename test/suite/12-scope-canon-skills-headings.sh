#!/usr/bin/env bash
# test/suite/12-scope-canon-skills-headings.sh: shard 12 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# THE PATH-CANONICALISATION AXIS, scope hook (1.0.7)
#
# The scope hook compared the write path against the role paths as STRINGS,
# after stripping the project prefix and squeezing slashes. Two spellings of
# the same file therefore got two different answers: `src/app.js` denied, and
# `docs/../src/app.js` and `srclink/app.js` (a symlinked directory) both landed
# on the trunk in silence. `..` in a path is what a tool composing paths
# produces, and symlinked source directories are ordinary in real repositories,
# so neither needs an attacker. Same class as the pathspec checkout: a string
# that LOOKS like it is not the governed thing.
# =============================================================================

# >>> SHARD-BEGIN canon-skills-12 cost=2
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region canon-skills-12; then
CANON="$WORK/canonical"
close_fixture "$CANON" no no answered no no true
mkdir -p "$CANON/docs" "$CANON/src"
# The symlink must point at a directory that EXISTS, or it is dangling and the
# case tests nothing. The first cut of this fixture linked to a src/ the
# fixture's trunk does not carry, the physical resolution had nothing to
# resolve, and the case passed for the pre-fix reason.
ln -s src "$CANON/srclink" 2>/dev/null
canon_verdict() { # canon_verdict <path>
  local out
  out="$(printf '%s' "$(jq -nc --arg p "$1" '{tool_name:"Edit", tool_input:{file_path:$p}}')" \
        | CLAUDE_PROJECT_DIR="$CANON" bash "$HOOKS/scope-hook.sh" 2>/dev/null)"
  if [[ "$(printf '%s' "$out" | jq -r '.setlistAdvisory.verdict // .hookSpecificOutput.permissionDecision // empty' 2>/dev/null)" == "deny" ]]; then
    printf 'deny'; else printf 'allow'; fi
}
assert_true "canon0: the fixture is on the trunk" \
  "not on the trunk, so every write would be legitimately allowed and these cases would prove nothing" \
  test "$(git -C "$CANON" branch --show-current)" = "main"
if [[ "$(canon_verdict "$CANON/src/app.js")" == "deny" ]]; then
  ok "canon control: the plain spelling of a role path is denied on the trunk"
else
  bad "canon control: the plain spelling of a role path is denied on the trunk" \
      "the harness cannot observe a deny, so every case below is meaningless"
fi
CANON_FAIL=""
for p in "$CANON/docs/../src/app.js" \
         "docs/../src/app.js" \
         "$CANON/src/../src/app.js" \
         "$CANON/./docs/../src/nested/../app.js"; do
  [[ "$(canon_verdict "$p")" == "deny" ]] || CANON_FAIL="$CANON_FAIL
    $p"
done
# A symlinked role directory only counts if the link really exists: on a
# filesystem or a runner where it does not, asserting it would fail for a
# reason that has nothing to do with the gate.
if [[ -L "$CANON/srclink" ]]; then
  [[ "$(canon_verdict "$CANON/srclink/app.js")" == "deny" ]] || CANON_FAIL="$CANON_FAIL
    $CANON/srclink/app.js (symlinked role directory)"
else
  printf 'NOTE: symlinks unavailable here; the symlinked-role-directory case did not run.\n'
fi
if [[ -z "$CANON_FAIL" ]]; then
  ok "canon: uncanonicalised spellings of a role path are denied like the plain one"
else
  bad "canon: every spelling of a role path must reach the same verdict" \
      "these wrote feature code to the trunk in silence:$CANON_FAIL"
fi
CANON_ALLOW_FAIL=""
for p in "$CANON/docs/notes.md" "docs/notes.md" "$CANON/README.md" "$CANON/src/../docs/notes.md"; do
  [[ "$(canon_verdict "$p")" == "allow" ]] || CANON_ALLOW_FAIL="$CANON_ALLOW_FAIL
    $p"
done
if [[ -z "$CANON_ALLOW_FAIL" ]]; then
  ok "canon: docs-only trunk writes still pass, however they are spelled"
else
  bad "canon: docs-only trunk writes must still pass" \
      "these were denied:$CANON_ALLOW_FAIL"
fi

# =============================================================================
# EVERY SHIPPED SKILL'S FRONTMATTER PARSES (1.0.7)
#
# `design-surface` shipped from 1.0.0 through 1.0.6 with an unquoted
# colon-space inside a plain YAML scalar, so its frontmatter did not parse and
# the skill loaded at runtime with every field silently dropped: no name, no
# description, no model. Nothing caught it for seven releases because the
# publish gate ran `claude plugin validate` against the repo ROOT, where that
# argument validates marketplace.json and nothing else.
#
# So the property is asserted HERE, in the suite, where it does not depend on
# which argument someone passed to an external CLI. Deliberately parsed the
# strict way rather than the forgiving way: this is the one field whose
# breakage is invisible at runtime.
# =============================================================================

SKILL_BAD=""
SKILL_N=0
for sk in "$ROOT"/skills/*/SKILL.md; do
  [[ -f "$sk" ]] || continue
  SKILL_N=$((SKILL_N + 1))
  name="$(basename "$(dirname "$sk")")"
  # Frontmatter is the block between the first two --- lines.
  FM="$(awk 'NR==1 && $0 != "---" { exit } NR>1 { if ($0 == "---") exit; print }' "$sk")"
  if [[ -z "$FM" ]]; then
    SKILL_BAD="$SKILL_BAD
    $name: no YAML frontmatter block at all"
    continue
  fi
  # Every line must be `key: value`, and an unquoted value may not itself
  # contain a colon-space, which is what YAML reads as a nested mapping.
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    case "$line" in
      [[:space:]]*) continue ;;   # continuation lines are the block-scalar form
    esac
    if ! printf '%s' "$line" | grep -qE '^[A-Za-z_-]+:[[:space:]]'; then
      SKILL_BAD="$SKILL_BAD
    $name: frontmatter line is not 'key: value': $line"
      continue
    fi
    val="$(printf '%s' "$line" | sed -E 's/^[A-Za-z_-]+:[[:space:]]*//')"
    case "$val" in
      \"*\"|\'*\'|'>'*|'|'*|'['*|'') continue ;;   # quoted, block scalar, list, empty
    esac
    if printf '%s' "$val" | grep -q ': '; then
      SKILL_BAD="$SKILL_BAD
    $name: unquoted value contains a colon-space, so YAML reads it as a mapping and the whole block is dropped: $line"
    fi
  done <<EOF
$FM
EOF
done
if [[ "$SKILL_N" -lt 5 ]]; then
  bad "skill frontmatter: the scan found the shipped skills" \
      "only $SKILL_N SKILL.md files were read; the tree carries more, so this scan is broken rather than clean"
elif [[ -z "$SKILL_BAD" ]]; then
  ok "skill frontmatter: all $SKILL_N shipped skills carry frontmatter that parses"
else
  bad "skill frontmatter: every shipped skill's frontmatter must parse" \
      "these load with all metadata silently dropped:$SKILL_BAD"
fi

# The scan is only worth anything if it can SEE the defect, so it is run
# against a reconstruction of the exact line that shipped.
FM_FIX="$WORK/fm-fixture"
mkdir -p "$FM_FIX"
printf -- '---\nname: x\ndescription: A surface (Part 5c): the routing test\n---\nbody\n' > "$FM_FIX/SKILL.md"
FM_HIT=""
FM="$(awk 'NR==1 && $0 != "---" { exit } NR>1 { if ($0 == "---") exit; print }' "$FM_FIX/SKILL.md")"
while IFS= read -r line; do
  [[ -n "$line" ]] || continue
  val="$(printf '%s' "$line" | sed -E 's/^[A-Za-z_-]+:[[:space:]]*//')"
  case "$val" in \"*\"|\'*\'|'>'*|'|'*|'['*|'') continue ;; esac
  printf '%s' "$val" | grep -q ': ' && FM_HIT=1
done <<EOF
$FM
EOF
if [[ -n "$FM_HIT" ]]; then
  ok "skill frontmatter control: the scan catches the exact line that shipped in 1.0.0 through 1.0.6"
else
  bad "skill frontmatter control: the scan catches the line that shipped" \
      "it did not flag the design-surface description, so the clean result above means nothing"
fi
fi; shard_region_end
# <<< SHARD-END canon-skills-12

# --- SESSION ZERO SAYS WHERE IT STANDS -----------------------------------------
# The session-zero skill tells the agent to print one line at the end of every
# round: the round, the rounds its mode has left at most, and the counts decided
# and open, with an example for the ordinary mode and one for the deep mode.
# >>> SHARD-BEGIN session-zero-stands cost=1
if shard_region session-zero-stands; then
SZ_SK="$ROOT/skills/new/SKILL.md"; SZ_MISS=""
SZ_TXT="$(tr '\n' ' ' < "$SZ_SK" 2>/dev/null | tr -s ' ')"
for sz_want in 'Say where the session stands at the end of every round of questions' \
               'the rounds its mode has left at most' \
               'Round 1 of 1 (ordinary):' \
               'Round 4 of 9 (deep):' \
               '(`Round 4b`)'; do
  case "$SZ_TXT" in *"$sz_want"*) ;; *) SZ_MISS="$SZ_MISS [$sz_want]" ;; esac
done
if [[ -s "$SZ_SK" && -z "$SZ_MISS" ]]; then
  ok "session zero stands: the new-project skill prints where the session stands, with an ordinary and a deep example"
else
  bad "session zero stands: the new-project skill prints where the session stands, with an ordinary and a deep example" "missing from skills/new/SKILL.md:$SZ_MISS"
fi
fi; shard_region_end
# <<< SHARD-END session-zero-stands

# THE ROUND, PINNED IN THE SKILL. Ordinary mode is one round: the first reply opens with the proof line
# (read with plugin-version.sh), says where it stands as round 1 of 1, asks at most 15 numbered items and
# shows the defaults table, opened by its line, before anything is written; a default phase 2 finds it
# needs and the table did not show stops phase 2. The table is eighteen register lines, each in the
# register's five fields with where it is recorded and how it changes later.
# >>> SHARD-BEGIN first-round-0254 cost=1
if shard_region first-round-0254; then
FR_SK="$ROOT/skills/new/SKILL.md"; FR_MISS=""
FR_TXT="$(tr '\n' ' ' < "$FR_SK" 2>/dev/null | tr -s ' ')"
for fr_want in 'at most 15 numbered items' 'Defaults (each stands unless you name it):' \
               'Every default phase 2 or `/scaffold` writes is shown before anything is written' \
               'No default is taken before it is shown.' 'did not show stops phase 2' \
               '`Round 1 of 1 (ordinary): 0 decided, <n> to answer, <m> defaults shown; next, the stamp.`' \
               '`Setlist <version>, loaded from <directory>.`' \
               '`bash "${CLAUDE_PLUGIN_ROOT}/scripts/plugin-version.sh"` prints' \
               '`Answer the numbered items; a default stands unless you name it.`' \
               'scripts/model-probe.sh" --which`' 'A team answer opens the team round as a second exchange.'; do
  case "$FR_TXT" in *"$fr_want"*) ;; *) FR_MISS="$FR_MISS [$fr_want]" ;; esac
done
if [[ -s "$FR_SK" && -z "$FR_MISS" ]]; then
  ok "0254 round a: the new-project skill asks one round of at most 15 numbered items, the proof line first and every default shown before anything is written"
else
  bad "0254 round a: the new-project skill asks one round of at most 15 numbered items, the proof line first and every default shown before anything is written" "missing from skills/new/SKILL.md:$FR_MISS"
fi
FR_ROWS="$(awk '/^Defaults \(each stands unless you name it\):$/ { t = 1; next } t && /^```/ { exit } t { print }' "$FR_SK")"
FR_N="$(grep -c . <<< "$FR_ROWS")"
FR_SHAPED="$(grep -cE '^A-nn \| [^|]+ \| [^|]+ \| [^|]+ \| recorded in [^|]+; change later by [^|]+$' <<< "$FR_ROWS")"
# The items, a plain list under step 3 and before step 4, so a reply that copies them leaves them outside a fence.
FR_LIST="$(awk '/The numbered items, at most 15 numbered items/ { f = 1; next } /^  4\. The defaults table/ { exit } f { print }' "$FR_SK")"
FR_ITEMS="$(grep -cE '^     [0-9]+\. ' <<< "$FR_LIST")"
FR_LAST="$(grep -oE '^     [0-9]+\.' <<< "$FR_LIST" | tail -n 1 | tr -d ' ')"
[[ "$FR_LIST" != *'```'* ]] || FR_ITEMS=99
if [[ "$FR_N" -eq 18 && "$FR_SHAPED" -eq 18 && "$FR_LAST" == "15." && "$FR_ITEMS" -eq 15 ]]; then
  ok "0254 round b: the skill's defaults table is eighteen register lines, each saying where it is recorded and how it changes later, and its items end at 15"
else
  bad "0254 round b: the skill's defaults table is eighteen register lines, each saying where it is recorded and how it changes later, and its items end at 15" "lines $FR_N, shaped $FR_SHAPED, items $FR_ITEMS, last item [$FR_LAST]"
fi
fi; shard_region_end
# <<< SHARD-END first-round-0254

# THE HANDLE AND THE LICENCE HOLDER ARE ASKED WITH NO VALUE FILLED IN. No skill of session zero, the
# retrofit or the checkpoint reads or offers git's address for the driver handle; Appendix C's Driver
# paragraph and the companion page say the same, and the scaffold template takes the licence holder
# from the answers, never from git config.
# >>> SHARD-BEGIN handle-asked-0254 cost=1
if shard_region handle-asked-0254; then
HA_BAD=""
for ha_f in skills/new/SKILL.md skills/retrofit/SKILL.md skills/checkpoint/SKILL.md; do
  ! grep -qF 'user.email' "$ROOT/$ha_f" || HA_BAD="$HA_BAD [$ha_f reads or offers git's user.email]"
done
grep -qF 'item 13, asked with no value filled in' "$ROOT/skills/new/SKILL.md" || HA_BAD="$HA_BAD [new: the handle is not item 13 asked with no value]"
grep -qF 'the holder asked with no value filled in' "$ROOT/skills/new/SKILL.md" || HA_BAD="$HA_BAD [new: the licence holder]"
tr '\n' ' ' < "$ROOT/skills/retrofit/SKILL.md" | tr -s ' ' | grep -qF 'Ask once, with no value filled in, which handle Setlist writes' || HA_BAD="$HA_BAD [retrofit: the handle]"
for ha_f in skills/new/SKILL.md skills/retrofit/SKILL.md; do
  tr '\n' ' ' < "$ROOT/$ha_f" | tr -s ' ' | grep -qF "Git's identity is never read, offered or written for it." || HA_BAD="$HA_BAD [$ha_f: git never read]"
done
HA_APPC="$(awk '/^One header line names who holds the spec/ { f = 1 } f && /^$/ { exit } f { print }' "$ROOT/setlist-operations.md" | tr '\n' ' ' | tr -s ' ')"
if [[ -z "$HA_APPC" || "$HA_APPC" == *"git's \`user.email\`"* || "$HA_APPC" != *"never reading or offering git's identity"* ]]; then HA_BAD="$HA_BAD [Appendix C's Driver paragraph]"; fi
# The companion page by its source name here, by its exported name in the public repository.
HA_TDF="$SUITE_ROOT/publish/TEAMS-AND-DIAGRAMS.md"; [[ -f "$HA_TDF" ]] || HA_TDF="$SUITE_ROOT/TEAMS-AND-DIAGRAMS.md"
HA_TD="$(grep -F '**The Driver line**' "$HA_TDF" 2>/dev/null)"
if [[ -z "$HA_TD" || "$HA_TD" == *'user.email'* || "$HA_TD" != *"never from git's identity"* ]]; then HA_BAD="$HA_BAD [TEAMS-AND-DIAGRAMS.md's Driver line]"; fi
tr '\n' ' ' < "$ROOT/templates/claude/skills/scaffold/SKILL.md.tmpl" | tr -s ' ' | grep -qF 'A licence file takes its holder from the session zero answers, never from git config' || HA_BAD="$HA_BAD [scaffold template: the licence holder]"
if [[ -z "$HA_BAD" ]]; then
  ok "0254 handle a: the driver handle and the licence holder are asked with no value filled in, and git's address is read for neither, in the skills, Appendix C and the companion page"
else
  bad "0254 handle a: the driver handle and the licence holder are asked with no value filled in, and git's address is read for neither, in the skills, Appendix C and the companion page" "$HA_BAD"
fi
fi; shard_region_end
# <<< SHARD-END handle-asked-0254

# --- THE REMOVE COMMAND WRAPS THE UNSTAMP SCRIPT ---------------------------------
# skills/remove/SKILL.md is a person's command over scripts/unstamp.sh: the model
# never invokes it, it runs the script only with --dry-run, it never hands the
# script --yes as a command line, and it gives the apply to a terminal outside
# the session, where the script asks for yes itself.
# >>> SHARD-BEGIN remove-skill cost=1
if shard_region remove-skill; then
RM_SK="$ROOT/skills/remove/SKILL.md"; RM_BAD=""
if [[ ! -s "$RM_SK" ]]; then
  RM_BAD=" [skills/remove/SKILL.md is absent]"
else
  RM_FM="$(awk 'NR==1 && $0 != "---" { exit } NR>1 { if ($0 == "---") exit; print }' "$RM_SK")"
  grep -qx 'name: remove' <<< "$RM_FM" || RM_BAD="$RM_BAD [name]"
  grep -qx 'disable-model-invocation: true' <<< "$RM_FM" || RM_BAD="$RM_BAD [disable-model-invocation]"
  RM_RUNS="$(grep -E 'unstamp\.sh' "$RM_SK" | grep -E '^[[:space:]]*bash ' || true)"
  [[ "$RM_RUNS" == *'unstamp.sh" --dry-run .'* ]] || RM_BAD="$RM_BAD [no dry-run command line]"
  printf '%s\n' "$RM_RUNS" | grep -v -- '--dry-run' | grep -q . && RM_BAD="$RM_BAD [a command line runs the script without --dry-run]"
  grep -E 'unstamp\.sh[^`]*--yes' "$RM_SK" | grep -q . && RM_BAD="$RM_BAD [a command line passes --yes]"
  RM_TXT="$(tr '\n' ' ' < "$RM_SK" | tr -s ' ')"
  case "$RM_TXT" in *'Never pass `--yes` and never run the command for the engineer.'*) ;; *) RM_BAD="$RM_BAD [the never-run line]" ;; esac
  case "$RM_TXT" in *'end this session first and then run it in a terminal'*) ;; *) RM_BAD="$RM_BAD [the terminal hand-over]" ;; esac
fi
if [[ -z "$RM_BAD" ]]; then
  ok "remove skill: a person's command that runs the unstamp script only as a dry run and hands the apply to a terminal"
else
  bad "remove skill: a person's command that runs the unstamp script only as a dry run and hands the apply to a terminal" "skills/remove/SKILL.md:$RM_BAD"
fi
fi; shard_region_end
# <<< SHARD-END remove-skill

# --- A `..` AFTER A SYMLINKED COMPONENT, JUDGED WHERE THE KERNEL WRITES IT ------
# (spec 0169, L2 F8.) The scope hook collapsed `..` in the TEXT, and bash's
# logical cd did the same before pwd -P ran, so `link/../a.txt` with link ->
# src/sub (the kernel writes src/a.txt, a role path) drew no advisory and
# `src/lnk/../a.txt` with src/lnk -> ../docs/sub (the kernel writes docs/a.txt)
# drew SH-TRUNK-WRITE: both verdicts inverted. Each case below writes the file
# through the same spelling first, so the filesystem is the oracle the verdict
# is compared with, not an expectation typed into the test.
sd_fixture() { # sd_fixture <dir>: an armed instance on the trunk, with the two links of the finding
  local d="$1"
  rm -rf "$d"; mkdir -p "$d/src/sub" "$d/docs/sub" "$d/specs" "$d/.claude"
  git_init "$d"
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$d/.claude/sdd.json"
  printf 'seed\n' > "$d/docs/readme.txt"
  git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm seed >/dev/null 2>&1
  ln -s src/sub "$d/link" 2>/dev/null
  ln -s ../docs/sub "$d/src/lnk" 2>/dev/null
}
sd_verdict() { # sd_verdict <dir> <path-as-given> -> the advisory code, or "silent"
  local o
  # The path reaches the hook as the MSYS shell that writes the file spells it (spec 0179):
  # without MSYS2_ARG_CONV_EXCL, MSYS hands jq.exe /tmp/... as C:/..., and a Win32 path
  # resolves .. lexically, as a Windows program writing it does, while the probe write
  # below goes through MSYS and resolves it physically. No effect off MSYS.
  o="$(MSYS2_ARG_CONV_EXCL='*' jq -nc --arg p "$2" --arg c "$1" '{tool_name:"Write",tool_input:{file_path:$p,content:"x"},cwd:$c}' \
    | CLAUDE_PROJECT_DIR="$1" bash "$HOOKS/scope-hook.sh" 2>/dev/null | jq -r '.setlistAdvisory.code // "silent"' 2>/dev/null)"
  printf '%s' "${o:-silent}"
}
sd_lands() { # sd_lands <dir> <path-as-given> -> the path the kernel wrote, relative to the project, via a probe write
  local d="$1" p="$2" f
  ( cd "$d" && printf 'k\n' > "$p" ) 2>/dev/null || { printf 'unwritable'; return 0; }
  f="$(cd "$d" && find . -name "$(basename "$p")" -newer "$d/.claude/sdd.json" -type f 2>/dev/null | sed 's|^\./||' | head -n1)"
  rm -f "$d/$f" 2>/dev/null
  printf '%s' "$f"
}

# >>> SHARD-BEGIN scope-dotdot-0169 cost=2
if shard_region scope-dotdot-0169; then
SD="$WORK/sd-links"; sd_fixture "$SD"
if [[ -L "$SD/link" && -L "$SD/src/lnk" ]]; then
  sd_i=0
  for sd_case in 'link/../a.txt|src/a.txt|SH-TRUNK-WRITE' 'src/lnk/../b.txt|docs/b.txt|silent' \
                 "$SD/link/../c.txt|src/c.txt|SH-TRUNK-WRITE" "$SD/src/lnk/../d.txt|docs/d.txt|silent"; do
    sd_i=$((sd_i + 1))
    sd_p="${sd_case%%|*}"; sd_rest="${sd_case#*|}"; sd_where="${sd_rest%%|*}"; sd_want="${sd_rest#*|}"
    sd_got_where="$(sd_lands "$SD" "$sd_p")"
    sd_got="$(sd_verdict "$SD" "$sd_p")"
    if [[ "$sd_got_where" != "$sd_where" ]]; then
      bad "scope dotdot $sd_i: [$sd_p] (the oracle)" "the kernel wrote [$sd_got_where], not [$sd_where]; the fixture does not build the finding's shape"
    elif [[ "$sd_got" == "$sd_want" ]]; then
      ok "scope dotdot $sd_i: [$sd_p] lands in $sd_where, and the scope hook says [$sd_got], following the filesystem"
    else
      bad "scope dotdot $sd_i: [$sd_p] lands in $sd_where, and the scope hook follows the filesystem" "wanted [$sd_want], got [$sd_got]"
    fi
  done
  # CONTROLS: a `..` with no link in the way, and a `..` inside a directory the
  # write creates, read as they always did.
  sd_got="$(sd_verdict "$SD" 'docs/../src/e.txt')"
  [[ "$sd_got" == "SH-TRUNK-WRITE" ]] && ok "scope dotdot control 1: docs/../src/e.txt, no link in the way, is a role-path write" \
    || bad "scope dotdot control 1: docs/../src/e.txt, no link in the way, is a role-path write" "got [$sd_got]"
  sd_got="$(sd_verdict "$SD" 'newdir/../src/f.txt')"
  [[ "$sd_got" == "SH-TRUNK-WRITE" ]] && ok "scope dotdot control 2: newdir/../src/f.txt, through a directory the write would create, is a role-path write" \
    || bad "scope dotdot control 2: newdir/../src/f.txt, through a directory the write would create, is a role-path write" "got [$sd_got]"
  sd_got="$(sd_verdict "$SD" 'link/g.txt')"
  [[ "$sd_got" == "SH-TRUNK-WRITE" ]] && ok "scope dotdot control 3: link/g.txt, the symlinked directory without a .., is a role-path write" \
    || bad "scope dotdot control 3: link/g.txt, the symlinked directory without a .., is a role-path write" "got [$sd_got]"
else
  skip "scope dotdot: SKIPPED BY NAME, this host cannot make the two symbolic links the finding needs"
fi
fi; shard_region_end
# <<< SHARD-END scope-dotdot-0169

# =============================================================================
# >>> SHARD-BEGIN heading-markdown cost=11
if shard_region heading-markdown; then
# THE QA READER IS SCOPED, AND THE LAYERS AGREE BY OUTCOME (2.0.0 leg, F8/F3).
#
# The third fence-vs-QA-block collision. The reader matched the FIRST
# ```qa-pass-1 fence anywhere in the file, with no fence depth and no section
# scoping, and it was wrong in BOTH directions at once: a qa-pass-1 block
# NESTED inside a pasted-report fence satisfied the close condition (F8, a
# Closing report answering nothing reached the trunk and the audit called it
# clean), and an illustrative shape-quote in another section poisoned a perfect
# verdict (F3, refused at all three layers with a reason naming the wrong
# block). The trigger is cooperative both times: Appendix C says "pasted
# verbatim", and a verbatim verifier report naturally carries its own fenced
# verdict block.
#
# The byte-identity lockstep above asserts the three layers carry the same
# PROGRAM; F8 proved that is not the same as carrying the same BEHAVIOR worth
# having, because all three were wrong together, by design. So this block
# asserts agreement BY OUTCOME over a corpus: every shape is driven through
# close-gate (advisory), the armed pre-merge-commit (enforcing), and
# trunk-audit (the guarantee), and all three must land the EXPECTED side, not
# merely the same side.
# =============================================================================

qa_scope_spec() { # qa_scope_spec <shape> -> spec text on stdout
  case "$1" in
    good) cat <<'QSPEC'
# Spec 0001

Status: CLOSED

## Closing report

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```

- QA Pass 1 report (pasted verbatim):

criterion 1: PASS

- QA Pass 2 (human): done

- Architecture diagram: no impact
QSPEC
    ;;
    f8nested) cat <<'QSPEC'
# Spec 0001

Status: CLOSED

## Closing report

- What was built: <not written yet>
- QA Pass 1 verdicts: <not run yet>
- QA Pass 1 report (pasted verbatim):

```
qa-verifier v3 report for spec 0001
Architecture diagram: no impact

```qa-pass-1
1: PASS
```
end of report
```

- QA Pass 2 (human): done

- Architecture diagram: no impact
QSPEC
    ;;
    f3illustrative) cat <<'QSPEC'
# Spec 0001

Status: CLOSED

## Acceptance criteria

At close, the verdict block must be written in this shape:

```qa-pass-1
<criterion>: PASS|PARTIAL|FAIL
```

## Closing report

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```

- QA Pass 1 report (pasted verbatim):

criterion 1: PASS

- QA Pass 2 (human): done

- Architecture diagram: no impact
QSPEC
    ;;
    missing) cat <<'QSPEC'
# Spec 0001

Status: CLOSED

## Closing report

- QA Pass 1 report (pasted verbatim):

criterion 1: PASS

- QA Pass 2 (human): done

- Architecture diagram: no impact
QSPEC
    ;;
  esac
}

# The advisory close-gate layer that stood first here left in 2.8.0 (spec 0144);
# the two enforcing layers below carry the corpus.

# Layer 2: the armed pre-merge-commit, enforcing. Outcome is whether the work
# LANDED, never the printed reason.
qa_scope_slh() { # qa_scope_slh <shape> -> allow|deny
  local d="$WORK/qa-scope-slh"
  rm -rf "$d"; gh_fixture "$d" yes
  git -C "$d" checkout -q spec/0001-thing
  qa_scope_spec "$1" > "$d/specs/0001-thing.md"
  ( cd "$d" && SETLIST_SKIP_HOOKS=1 git commit -qam "spec body" ) >/dev/null 2>&1
  git -C "$d" checkout -q main
  ( cd "$d" && GIT_MERGE_AUTOEDIT=no GIT_EDITOR=true git merge --no-ff -m "close 0001" spec/0001-thing ) >/dev/null 2>&1
  if gh_landed "$d"; then printf 'allow'; else printf 'deny'; fi
}

# Layer 3: trunk-audit, THE guarantee. The merge is FORCED in past the hooks,
# which is exactly the route the audit exists to catch.
qa_scope_audit() { # qa_scope_audit <shape> -> allow|deny
  local d="$WORK/qa-scope-audit"
  rm -rf "$d"; gh_fixture "$d" yes
  git -C "$d" checkout -q spec/0001-thing
  qa_scope_spec "$1" > "$d/specs/0001-thing.md"
  ( cd "$d" && SETLIST_SKIP_HOOKS=1 git commit -qam "spec body" ) >/dev/null 2>&1
  git -C "$d" checkout -q main
  ( cd "$d" && SETLIST_SKIP_HOOKS=1 GIT_MERGE_AUTOEDIT=no GIT_EDITOR=true git merge --no-ff -m "close 0001" spec/0001-thing ) >/dev/null 2>&1
  if bash "$ROOT/scripts/trunk-audit.sh" "$d" >/dev/null 2>&1; then printf 'allow'; else printf 'deny'; fi
}

for qa_scope_case in good:allow f8nested:deny f3illustrative:allow missing:deny; do
  qs_shape="${qa_scope_case%%:*}"; qs_want="${qa_scope_case#*:}"
  qs_slh="$(qa_scope_slh "$qs_shape")"
  qs_audit="$(qa_scope_audit "$qs_shape")"
  if [[ "$qs_slh" == "$qs_want" && "$qs_audit" == "$qs_want" ]]; then
    ok "qa scope corpus: [$qs_shape] lands $qs_want at pre-merge-commit and trunk-audit alike"
  else
    bad "qa scope corpus: [$qs_shape] lands $qs_want at pre-merge-commit and trunk-audit alike" \
        "wanted $qs_want everywhere, measured pre-merge-commit=$qs_slh trunk-audit=$qs_audit; a layer that disagrees with the expected side is either the F8 blindness or the F3 false-deny, and a layer that disagrees with its siblings has broken the lockstep by outcome"
  fi
done

# The two directions by NAME, so a regression in either reads as itself rather
# than as a corpus row. F8: the nested block must not satisfy the enforcing
# layer. F3: the illustrative block must not poison the enforcing one either (the
# advisory layer where the leg first measured it left in 2.8.0, spec 0144).
if [[ "$(qa_scope_slh f8nested)" == "deny" ]]; then
  ok "qa scope F8: a qa-pass-1 block nested inside a pasted-report fence does not close a spec"
else
  bad "qa scope F8: a qa-pass-1 block nested inside a pasted-report fence does not close a spec" \
      "the armed merge landed on a Closing report whose verdicts field reads <not run yet>; this is the 2.0.0 leg's guarantee bypass, replayed"
fi
if [[ "$(qa_scope_slh f3illustrative)" == "allow" ]]; then
  ok "qa scope F3: an illustrative shape-quote outside the Closing report does not poison a real verdict"
else
  bad "qa scope F3: an illustrative shape-quote outside the Closing report does not poison a real verdict" \
      "a compliant close is refused because the reader merged every fenced block in the file; this is the 2.0.0 leg's false-deny, replayed"
fi

fi; shard_region_end
# <<< SHARD-END heading-markdown
# >>> SHARD-BEGIN scope-headings-late-12 cost=3
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region scope-headings-late-12; then
# =============================================================================
# A HEADING IS WHAT MARKDOWN SAYS A HEADING IS (second 2.0.0 leg, F1).
#
# The scoped reader's first cut entered its heading branch on `first char is
# '#'` after stripping indentation. An issue reference on its own line
# ('#1234 was the crash this closes.'), a 4-space-indented shell snippet
# ('#!/usr/bin/env bash'), and a pasted verifier banner ('# QA run ...') each
# "closed" the Closing report section, orphaned a perfect verdict block, and a
# compliant close was refused at the gate, the hook and the audit, in lockstep,
# with a reason naming a block that was present. CommonMark: an ATX heading is
# at most 3 spaces of indent, 1 to 6 '#', then space, tab or end of line.
# The corpus below is ORDINARY AUTHOR CONTENT, not attack shapes, because the
# first corpus enumerated only the shapes its author had thought of, which is
# the population error again, in the test this time.
# =============================================================================

qa_atx_run() { # qa_atx_run <spec-text-on-stdin> -> reader state
  awk "$(grep -m1 -E '^[[:space:]]*SLH_QA_PASS1_AWK=' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" | sed -e "s/^[[:space:]]*SLH_QA_PASS1_AWK='//" -e "s/'$//")"
}
QA_ATX_BAD=""
qa_atx_case() { # qa_atx_case <name> <want> <spec text>
  local got
  got="$(printf '%s\n' "$3" | qa_atx_run)"
  [[ "$got" == "$2" ]] || QA_ATX_BAD="$QA_ATX_BAD
    $1: wanted $2, reader said $got"
}
qa_atx_case "issue-ref" ok '# Spec 3

## Closing report

- Architecture diagram: no impact
#1234 was the crash this closes.

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "indented-shebang" ok '# Spec 3

## Closing report

- What was built: the runner, now

    #!/usr/bin/env bash
    exec ./suite

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "indented-pasted-banner" ok '# Spec 3

## Closing report

- QA Pass 1 report (pasted verbatim):

    # QA run 2026-08-14
    ok 1 - thing

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "seven-hashes" ok '# Spec 3

## Closing report

####### not a heading in markdown either

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "no-space-hashes" ok '# Spec 3

## Closing report

##Results were fine, see above.

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
# DIRECTION CONTROLS: real headings must still end the section, or the F3 fix
# is undone. A same-level heading, a shallower one, and a fenced fake.
qa_atx_case "real-h2-ends-section" none '# Spec 3

## Closing report

## Appendix

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "real-h1-ends-section" none '# Spec 3

## Closing report

# Retrospective

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "subsection-stays-open" ok '# Spec 3

## Closing report

### details

- QA Pass 1 verdicts:

```qa-pass-1
1: PASS
```'
qa_atx_case "fenced-heading-inert" none '# Spec 3

```markdown
## Closing report
```

```qa-pass-1
1: PASS
```'
# The cheap adversary's findings 4, 5 and 10: the OPEN branch must be as
# strict as the CLOSE branch (a loose open with a strict close built sections
# nothing could ever leave), and a CRLF empty heading must still scope.
qa_atx_case "nospace-open-inert" none '##Closing report

QA was not run.

##Template example

```qa-pass-1
criterion: PASS
```'
qa_atx_case "prose-hash-open-inert" none '#Closing report is described in Part 6.

#!/usr/bin/env bash

## Template

```qa-pass-1
criterion: PASS
```'
qa_atx_case "crlf-empty-heading-scopes" none '## Closing report

x

##
'"$(printf '\r')"'
```qa-pass-1
criterion: PASS
```'
# DELIBERATE SEMANTICS, PINNED (adversary round 2, finding 5): an INDENTED or
# no-space later "heading" is not a heading per markdown, so the Closing
# report section CONTINUES through it and a verdict block after it counts.
# Every renderer shows the author continuous Closing-report content there, so
# accepting is the honest reading; the old reader's refusal was the
# non-markdown one. Pinned so a future re-tightening is judged, not drifted.
qa_atx_case "indented-later-heading-continues" ok '## Closing report

prose, then what looks like a heading but is a code block:

    ## Appendix

```qa-pass-1
1: PASS
```'
qa_atx_case "nospace-later-heading-continues" ok '## Closing report

##Appendix

```qa-pass-1
1: PASS
```'
# And the NBSP spelling agrees BYTE-WISE at both layers now: the exists-grep
# was locale-sensitive ([[:space:]] matches U+00A0 under UTF-8) while the awk
# never was, so the gate denied naming a block that was present (adversary
# round 2, finding 6). Both now read space-or-tab, so this spec has no
# Closing report section at either layer and the refusal code is the section
# one, honest.
qa_atx_case "nbsp-after-hashes-no-section" none '##'"$(printf '\302\240')"'Closing report

```qa-pass-1
1: PASS
```'
# Adversary round 3, findings 6 and 7: fences obey the same 0-3 space rule as
# headings. A 4-space backtick line is indented CODE, so it neither swallows a
# later section-closing heading (6) nor opens the verdict block early (7); the
# template's own 2-space block under a bullet still parses.
qa_atx_case "indented-fence-not-a-fence" none '## Closing report

prose:

    ```

## Appendix: unrelated

```

```qa-pass-1
x: PASS
```'
qa_atx_case "indented-example-opener-inert" ok '## Closing report

example:

    ```qa-pass-1

```qa-pass-1
login: PASS
```'
qa_atx_case "two-space-bullet-block-parses" ok '## Closing report

- QA Pass 1 verdicts:
  ```qa-pass-1
  1: PASS
  ```'
# DOCUMENTED FLAT CONTRACT, PINNED (round 4, findings 4 and 5). A line reader
# cannot honor both flat-document and list-item indentation semantics: a fence
# at four columns is a REAL fence inside a numbered list item and indented
# CODE flat. The contract is FLAT, stated in the deny text (write blocks at
# the left margin), the template and every shipped producer emit left-margin
# blocks, and both directions of the ambiguity are pinned here so a future
# list-aware widening is a judged decision against the parser-freeze doctrine.
qa_atx_case "flat-contract-nested-quoted-live" ok '## Closing report

QA Pass 1 has not been run yet. Paste a block of this shape:

1.  Run the verifier, then paste below:

    ````markdown
```qa-pass-1
login: PASS
```
    ````

Architecture diagram: n/a'
qa_atx_case "flat-contract-list-indented-block-unread" none '## Closing report

1.  Ran QA Pass 1. Verdict block:

    ```qa-pass-1
    login: PASS
    ```

Architecture diagram: no impact'
# Round 5, findings 7 and 8: the TEMPLATE-FENCE STRIPPER obeys the same
# 0-3-space rule, or an indented fence marker deletes the rest of the spec
# before any reader sees it (a margin block refused as no-section) and an
# indented pseudo-quote deletes a margin heading (an appendix demo accepted).
# These two run the full stripper-then-reader pipeline, unlike the reader-only
# battery above.
QA_STRIP_BAD=""
qa_strip_case() { # qa_strip_case <name> <want> <<'SPEC'
  local name="$1" want="$2" f="$WORK/qa-strip-$1" got
  cat > "$f"
  got="$(awk "$(grep -m1 -E '^[[:space:]]*SLH_TEMPLATE_FENCE_AWK=' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" | sed -e "s/^[[:space:]]*SLH_TEMPLATE_FENCE_AWK='//" -e "s/'$//")" "$f" | qa_atx_run)"
  [[ "$got" == "$want" ]] || QA_STRIP_BAD="$QA_STRIP_BAD
    $name: wanted $want, pipeline said $got"
}
qa_strip_case indented-marker-not-a-fence ok <<'SPEC'
# Spec 0001

## Notes

The verdict block is opened with a line reading:

    ```qa-pass-1

and closed with the same marker.

## Closing report

Architecture diagram: no impact

```qa-pass-1
crit-one: PASS
```
SPEC
qa_strip_case indented-quote-cannot-eat-heading none <<'SPEC'
# Spec 0001

## Closing report

Architecture diagram: no impact

QA Pass 1 was not run; the block is in the appendix.

    ```text
    ## Closing report  (quoted from the template)
## Appendix A
    ```

```qa-pass-1
demo-only: PASS
```
SPEC
qa_strip_case margin-template-quote-still-dropped ok <<'SPEC'
# S

```markdown
## Closing report
template text
```

## Closing report

```qa-pass-1
1: PASS
```
SPEC
# Round 6, finding 4, DOCUMENTED as flat-correct and pinned: a fence whose
# closer is 4-space-indented does not close in ANY renderer (CommonMark:
# closing fences may be indented at most 3), so the tail of such a spec,
# Closing report included, genuinely IS code and refusing it as no-section is
# the honest flat reading. The previous release's acceptance was the wrong
# reading. R6-6 beside it: a formfeed after the hashes is not space-or-tab,
# so the grep and the awk now agree the section is absent.
qa_strip_case unclosed-fence-tail-is-code none <<'SPEC'
# Spec

```text
example
    ```

## Closing report

```qa-pass-1
login: PASS
```
SPEC
printf '## \fClosing report\n\n```qa-pass-1\nlogin: PASS\n```\n' > "$WORK/qa-strip-formfeed"
QA_STRIP_FF="$(awk "$(grep -m1 -E '^[[:space:]]*SLH_TEMPLATE_FENCE_AWK=' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" | sed -e "s/^[[:space:]]*SLH_TEMPLATE_FENCE_AWK='//" -e "s/'$//")" "$WORK/qa-strip-formfeed" | qa_atx_run)"
[[ "$QA_STRIP_FF" == "none" ]] || QA_STRIP_BAD="$QA_STRIP_BAD
    formfeed-heading-no-section: wanted none, pipeline said $QA_STRIP_FF (a REAL formfeed byte, printf-built because a quoted heredoc would have tested the literal string)"
# THE ASSERTION READS ALL FIVE SHAPES (spec 0145, the owner's ruling on 0144's
# escalation E-b): it stood above the unclosed-fence and formfeed cases, which
# wrote to QA_STRIP_BAD after it had already fired, so two of the five shapes it
# names were never asserted. It sits below the last writer now.
if [[ -z "$QA_STRIP_BAD" ]]; then
  ok "qa stripper corpus: the fence stripper obeys the 0-3-space rule, 5 shapes through the full pipeline"
else
  bad "qa stripper corpus: the fence stripper obeys the 0-3-space rule, 5 shapes through the full pipeline" \
      "the stripper and the reader disagree about what a fence is:$QA_STRIP_BAD"
fi
# Round 7, finding 2: a fence is a fence in either CommonMark spelling. The
# edition says "a fenced block whose info string is qa-pass-1"; tilde fences
# and longer backtick runs are exactly that, and a tilde fence is the ordinary
# wrapper for content containing backticks.
qa_atx_case "four-backtick-fence-accepted" ok '## Closing report

````qa-pass-1
c1: PASS
````'
qa_atx_case "tilde-fence-accepted" ok '## Closing report

~~~qa-pass-1
c1: PASS
~~~'
# Round 7, finding 3, DOCUMENTED and pinned: two agreed loose readings, both
# harmless direction, both layers agreeing, kept per the freeze doctrine. A
# prefix section title still contains the section; a spaced info string
# collapsing to qa-pass-1 is generosity toward the author, not a hole.
qa_atx_case "prefix-section-title-pinned" ok '## Closing reports of prior work

```qa-pass-1
c1: PASS
```'
qa_atx_case "spaced-info-string-pinned" ok '## Closing report

``` qa-pass -1
c1: PASS
```'
# Round 10, findings 1 and 2: the reader matched a REFERENCE CommonMark parser
# across the cases a line reader can decide, and fails CLOSED where it cannot.
# R10-2 is F8/F3 re-opened: a line STARTING with an inline code span of three
# or more backticks (```qa-pass-1``` in prose, exactly how Part 6's fence label
# reads) is NOT a fence in CommonMark (an opening backtick fence's info string
# may not contain a backtick), so the reader now rejects it and its depth stays
# synced; a nested block cannot be promoted and a later-section example cannot
# leak. R10-1: the HTML-comment opener obeys the same 0-3-space rule as fences
# and headings, so an indented (code-block) comment marker is content; and an
# UNCLOSED comment REFUSES rather than swallowing to EOF, which closes the
# one case a line reader cannot otherwise resolve (a comment opened inside a
# list item) in the fail-safe direction.
# REORDERED FOR FIRST-BLOCK-WINS (F7-2026, ruled 2026-08-29), not just re-graded.
# These two shapes used a good first block and a bad SECOND one, so under
# last-block-wins the second decided and the case read `malformed`. Under
# first-block-wins a trailing block cannot decide anything, so simply flipping
# the expectation to `ok` would have left the construction under test unable to
# change the answer: a green labelled with the verdict instead of the evidence.
# The construction now comes BEFORE the only real verdict, which is where it can
# still discriminate: read as a fence opener, it would mis-scope and the reader
# would not say `ok`.
qa_atx_case "backtick-info-not-a-fence" ok '## Closing report

```` ```qa-pass-1 ```` is the fence you need.

```qa-pass-1
smoke: PASS
```'
qa_atx_case "backtick-info-nested-not-promoted" none '## Closing report

```qa-pass-1``` is the fence label used below.

````
$ setlist verify
```qa-pass-1
smoke: PASS
```
(verifier exited 0)
````'
qa_atx_case "backtick-info-section-no-leak" none '## Closing report

QA Pass 1 has not been run yet.

```qa-pass-1``` is the fence label required by Part 6.

## Appendix A

```text
(shape)
```

```qa-pass-1
example: PASS
```'
qa_atx_case "indented-comment-is-content" ok '## Closing report

    <!-- reviewer note kept verbatim in a code block

```qa-pass-1
smoke: PASS
```'

# F7-2026's DIRECTION, asserted both ways. A trailing block cannot replace a
# real verdict, and a MALFORMED first block is not rescued by a good second.
qa_atx_case "first-block-wins-example-after" ok '## Closing report

```qa-pass-1
smoke: PASS
```

An illustrative block, which is not a verdict:

```qa-pass-1
this line is prose
```'
qa_atx_case "first-block-wins-bad-first" malformed '## Closing report

```qa-pass-1
this line is prose
```

```qa-pass-1
smoke: PASS
```'
qa_atx_case "unclosed-comment-refuses" unclosed-comment '## Closing report

```qa-pass-1
smoke: PASS
```

- reviewer note

  <!-- internal: do not ship

```qa-pass-1
smoke: regressed
```'
# KNOWN LIMITATION, PINNED (adversary finding 9): setext headings (a line
# underlined with ---- or ====) do not end the section. Markdown calls them
# headings; the reader reads ATX only, the framework's own documents write
# ATX only, and widening the reader is exactly the parser-repair class the
# freeze doctrine prices. Pinned GREEN so a future widening fails here loudly
# and gets judged rather than slipping in.
qa_atx_case "setext-pinned-limitation" ok '## Closing report

No QA was run.

Appendix
--------

```qa-pass-1
criterion: PASS
```'
if [[ -z "$QA_ATX_BAD" ]]; then
  ok "qa heading corpus: ordinary #-prose is content, real headings still scope, 31 shapes"
else
  bad "qa heading corpus: ordinary #-prose is content, real headings still scope, 31 shapes" \
      "the reader and markdown disagree about what a heading is:$QA_ATX_BAD"
fi

# =============================================================================
# THE SCOPE HOOK'S HALF OF SHARD 04's CONFIG AND DENY-CODE AXES, moved here in
# spec 0144 when shard 04 left with close-gate.sh. Each case below stood beside a
# close-gate twin that left with the gate; the scope hook's half is unchanged.
# =============================================================================

# --- the DENY-CODE axis (1.0.8, routine item 4) ------------------------------
# Every deny carries a stable bracketed CODE, so an assertion can test the hook's
# IDENTITY instead of its prose, and a reworded message never breaks a test.
# Asserted STRUCTURALLY: every deny site carries a code, and the codes are unique.
# The close and commit gates were in this set until 2.8.0.
DC_MISSING=""
for hookfile in "$HOOKS"/scope-hook.sh; do
  DC_LINES="$(grep -hE '^\s*deny(_literal)? "' "$hookfile")"
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    printf '%s' "$line" | grep -qE '\[SH-[A-Z0-9-]+\]' || DC_MISSING="$DC_MISSING
    $(basename "$hookfile"): $(printf '%s' "$line" | cut -c1-72)"
  done <<DCEOF
$DC_LINES
DCEOF
done
if [[ -z "$DC_MISSING" ]]; then
  ok "deny codes: every deny site in every stamped hook carries a stable code"
else
  bad "deny codes: a deny without a code cannot be asserted except by its prose" \
      "these carry no [XX-CODE]:$DC_MISSING"
fi
DC_DUPES="$(grep -ohE '\[SH-[A-Z0-9-]+\]' "$HOOKS"/scope-hook.sh | sort | uniq -d)"
if [[ -z "$DC_DUPES" ]]; then
  ok "deny codes: every code is unique across the stamped hooks"
else
  bad "deny codes: two denials sharing a code cannot be told apart" "duplicated: $DC_DUPES"
fi

# --- the SDD-SHAPE axis (1.0.8, F1) -----------------------------------------
# `jq -e .` tests JSON VALIDITY, not SHAPE. A top-level array and TWO documents in
# one file are both valid JSON and both disabled the trunk rule in silence.
for shape in 'array' 'multidoc'; do
  SDDSH="$WORK/inst-shape-$shape"
  close_fixture "$SDDSH" no no answered no no true
  case "$shape" in
    array)    printf '[]' > "$SDDSH/.claude/sdd.json" ;;
    multidoc) printf '{"trunk":"main"}\n{"trunk":"main"}\n' > "$SDDSH/.claude/sdd.json" ;;
  esac
  if [[ "$shape" == "array" ]]; then
    assert_true "sdd-shape $shape 0: the fixture is valid JSON, so validity is not the test" \
      "the fixture is malformed, so this case would pass for the wrong reason" \
      jq -e . "$SDDSH/.claude/sdd.json"
  fi
  OUT="$(jq -nc --arg p "$SDDSH/src/app.js" '{tool_name:"Write",tool_input:{file_path:$p,content:"x"}}' \
        | CLAUDE_PROJECT_DIR="$SDDSH" bash "$HOOKS/scope-hook.sh" 2>/dev/null)"
  if [[ "$(printf '%s' "$OUT" | jq -r '.setlistAdvisory.verdict // .hookSpecificOutput.permissionDecision // empty' 2>/dev/null)" == "deny" ]]; then
    ok "sdd-shape $shape b: the scope hook refuses it too, so the trunk rule is not silently off"
  else
    bad "sdd-shape $shape b: the scope hook must refuse a config it cannot read a trunk from" \
        "a $shape sdd.json disabled the trunk rule and the write reached the trunk"
  fi
done

# A trunk that is PRESENT and not a non-empty string is refused, not read as no
# trunk at all; absent stays defaulted.
for bad_trunk in '""' '[]' '{}'; do
  TRV="$WORK/trunkval"; rm -rf "$TRV"; close_fixture "$TRV" no no answered no no true
  printf '{"scaffolded":true,"trunk":%s,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' "$bad_trunk" > "$TRV/.claude/sdd.json"
  run_hook "$HOOKS/scope-hook.sh" "$TRV" "$(edit_payload "$TRV/src/app.js")"
  expect_deny "scope-hook trunk value: [$bad_trunk] is refused, not read as no trunk at all" "SH-TRUNK-INVALID"
done

# Backlog item 33a: the deny MESSAGE keeps its quote marks (nested double quotes
# once concatenated them away).
TRQ="$WORK/trunkquotes"; close_fixture "$TRQ" no no answered no no true
printf '{"scaffolded":true,"trunk":"","gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$TRQ/.claude/sdd.json"
run_hook "$HOOKS/scope-hook.sh" "$TRQ" "$(edit_payload "$TRQ/src/app.js")"
expect_deny "scope-hook trunk message: the key is quoted where the text declares it" 'declares a "trunk" that is not'
run_hook "$HOOKS/scope-hook.sh" "$TRQ" "$(edit_payload "$TRQ/src/app.js")"
expect_deny "scope-hook trunk message: the key is quoted where the text says to set it" 'Set "trunk" to your trunk branch name'
run_hook "$HOOKS/scope-hook.sh" "$TRQ" "$(edit_payload "$TRQ/src/app.js")"
expect_deny "scope-hook trunk message: the example branch names keep their quotes" '(for example "main" or "master")'

# A ROLES value that is not an object disabled the scope hook entirely: the jq
# extraction errored, ROLE_PATHS came back empty, and the deny loop ran zero times.
for roles_v in '"src"' '[]' '123'; do
  RLS="$WORK/roles-shape"; rm -rf "$RLS"; close_fixture "$RLS" no no answered no no true
  printf '{"scaffolded":true,"trunk":"main","gate_command":"true","roles":%s}\n' "$roles_v" > "$RLS/.claude/sdd.json"
  run_hook "$HOOKS/scope-hook.sh" "$RLS" "$(edit_payload "$RLS/src/app.js")"
  expect_deny "roles shape: [$roles_v] is refused, not read as no roles at all" "SH-ROLES-SHAPE"
done

# THE TRUNK VALUE MUST NAME A LOCAL BRANCH (F1, second 1.0.8 leg): a trunk recorded
# as a ref path still reduces to the branch, and the scope hook still guards it.
TRB="$WORK/trunk-branch"; close_fixture "$TRB" no no answered no no true
git -C "$TRB" update-ref refs/remotes/origin/main "$(git -C "$TRB" rev-parse main)" 2>/dev/null
git -C "$TRB" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main 2>/dev/null
for trunk_spelling in 'refs/remotes/origin/main' 'refs/heads/main' 'heads/main' 'origin/main'; do
  printf '{"scaffolded":true,"trunk":"%s","gate_command":"true","roles":{"src":"src","tests":"tests"}}\n' \
    "$trunk_spelling" > "$TRB/.claude/sdd.json"
  run_hook "$HOOKS/scope-hook.sh" "$TRB" "$(edit_payload "$TRB/src/app.js")"
  expect_deny "trunk spelling: [$trunk_spelling] still guards trunk writes" "SH-"
done
fi; shard_region_end
# <<< SHARD-END scope-headings-late-12
