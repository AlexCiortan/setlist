# shellcheck shell=bash
# Shard 48: one section of the edition, what a skill tells a session to print, and messages that say what is so (spec 0282). Sourced by test/run-tests.sh.
#
# A command that prints more than 30,000 characters reaches the session as a preview of 2 KB and a file path (read on
# Claude Code 2.1.358, BASH_MAX_OUTPUT_LENGTH unset), so the second region runs every command a skill gives for reading
# the edition and holds what it prints to that size, and a section it names to 24,000.

# >>> SHARD-BEGIN edition-sections-0282 tier=push cost=4
if shard_region edition-sections-0282; then
printf '\n== one section of the edition (spec 0282) ==\n'
S48="$WORK/s48"; mkdir -p "$S48"
cat > "$S48/ed.md" <<'S48EOF'
# An edition

## Part 1 - One

The opening.

### Alpha

alpha text

```bash
### Fenced
## Part 9 - Fenced
```

#### Alpha child

child text

````markdown
```
### Fenced twice
```
### Fenced after an inner fence
````

### Beta (`x/`)

beta text

#### Twice

first

### Gamma

#### Twice

second

## Part 2 - Two

### Alpha

the other alpha

## Appendix Z - Last

no section here
S48EOF
s48() { S48_RC=0; S48_O="$(s36_env bash "$ROOT/scripts/part.sh" "$@" 2>"$S48/err" </dev/null)" || S48_RC=$?; S48_E="$(cat "$S48/err")"; }
s48_is() { [[ "$S48_RC" -eq "$1" && "$S48_O" == "$2" ]] || S48_BAD="$S48_BAD [$3: rc $S48_RC, printed '$S48_O' $S48_E]"; }
s48_no() { # s48_no <code> <what>...: refused at 1 with the code, a Next line and the texts, nothing on stdout
  local c="$1" t; shift
  [[ "$S48_RC" -eq 1 && -z "$S48_O" && "$S48_E" == *"[$c]"* && "$S48_E" == *$'\n'"Next: "* ]] || S48_BAD="$S48_BAD [not $c: rc $S48_RC, out '$S48_O' $S48_E]"
  for t in "$@"; do [[ "$S48_E" == *"$t"* ]] || S48_BAD="$S48_BAD [no '$t' in: $S48_E]"; done
}
S48_CHILD=$'#### Alpha child\n\nchild text\n\n````markdown\n```\n### Fenced twice\n```\n### Fenced after an inner fence\n````'
S48_ALPHA=$'### Alpha\n\nalpha text\n\n```bash\n### Fenced\n## Part 9 - Fenced\n```\n\n'"$S48_CHILD"
S48_BAD=""; s48 1 --section 'Alpha' "$S48/ed.md"; s48_is 0 "$S48_ALPHA" "a third-level section, its child and its fences"
s48 1 --section 'Alpha child' "$S48/ed.md"; s48_is 0 "$S48_CHILD" "a fourth-level section, to the next heading above it"
s48 1 --section 'Gamma' "$S48/ed.md"; s48_is 0 $'### Gamma\n\n#### Twice\n\nsecond' "the last section, to the end of its Part"
s48 2 --section 'Alpha' "$S48/ed.md"; s48_is 0 $'### Alpha\n\nthe other alpha' "the same title in another Part"
s36_verdict "0282 section a: one section is printed, from its heading to the next of the same or a higher level, what a fence holds read as text" "$S48_BAD"
S48_BAD=""; s48 1 --section 'aLPHA CHILD' "$S48/ed.md"; s48_is 0 "$S48_CHILD" "another case"
s48 1 --section 'Beta (`x/`)' "$S48/ed.md"; s48_is 0 $'### Beta (`x/`)\n\nbeta text\n\n#### Twice\n\nfirst' "a title with backquotes"
s48 1 --section 'Alph' "$S48/ed.md"; s48_no ST-SECTION-NOT-FOUND 'Alph' 'Alpha child' 'Beta (`x/`)'
[[ "$S48_E" != *Fenced* && "$S48_E" != *"the other alpha"* ]] || S48_BAD="$S48_BAD [the list holds what is no section of the Part: $S48_E]"
for S48_T in 'Fenced' 'Fenced twice' 'Fenced after an inner fence' 'Part 2 - Two' $'Alpha\nBeta'; do s48 1 --section "$S48_T" "$S48/ed.md"; s48_no ST-SECTION-NOT-FOUND; done
s36_verdict "0282 section b: the title is read whole and without its case; the beginning of one, a heading inside a fence and a Part's own heading are no section, and the refusal lists the Part's" "$S48_BAD"
S48_BAD=""; s48 1 --section 'Twice' "$S48/ed.md"; s48_no ST-SECTION-AMBIGUOUS 'Twice'
s48 appendix-z --section 'Alpha' "$S48/ed.md"; s48_no ST-SECTION-NOT-FOUND 'has no sections'
s48 7 --section 'Alpha' "$S48/ed.md"; s48_no ST-ARG-NOT-FOUND
s48 1 --section; s48_no ST-USAGE '--section'; s48 1 --section '' "$S48/ed.md"; s48_no ST-USAGE '--section'
s48 1 --section Alpha child "$S48/ed.md"; s48_no ST-USAGE 'the whole title quoted'; s48 1 --section Alpha child; s48_no ST-USAGE 'the whole title quoted'
s48 1 "$S48/ed.md" --section Alpha; s48_no ST-USAGE 'right after the id'; s48 --list --section Alpha "$S48/ed.md"; s48_no ST-USAGE 'the id of a Part'
s48 lifecycle-states --section Alpha "$S48/ed.md"; s48_no ST-USAGE 'the id of a Part'; s48 1 --section Alpha "$S48/none.md"; s48_no ST-USAGE 'the path of an existing edition file'
s36_verdict "0282 section c: a title two sections carry, a Part with none, a Part that is not there, no title, a title without quotes and the option out of its place are each refused by name" "$S48_BAD"
S48_BAD=""; s48 --list "$S48/ed.md"
s48_is 0 $'1\t## Part 1 - One\n1\t### Alpha\n1\t#### Alpha child\n1\t### Beta (`x/`)\n1\t#### Twice\n1\t### Gamma\n1\t#### Twice\n2\t## Part 2 - Two\n2\t### Alpha\nappendix-z\t## Appendix Z - Last' "the list"
s48 99 "$S48/ed.md"; s48_no ST-ARG-NOT-FOUND '## Part 1 - One'; [[ "$S48_E" != *'###'* ]] || S48_BAD="$S48_BAD [the refusal of an id lists sections: $S48_E]"
s48 --list; [[ "$S48_RC" -eq 0 && "$S48_O" == $'1\t## Part 1 '* && "$S48_O" == *$'\nappendix-d\t## Appendix D '* && "$S48_O" != *$'\n\n'* ]] || S48_BAD="$S48_BAD [the plugin's own edition: rc $S48_RC ${S48_O:0:200}]"
bash "$ROOT/scripts/part.sh" --list 2>/dev/null </dev/null > "$S48/own.txt" || true; ! grep -q '^$' "$S48/own.txt" || S48_BAD="$S48_BAD [the plugin's own list holds a blank line]"
printf 'no Part here\n' > "$S48/bare.md"; s48 --list "$S48/bare.md"; s48_no ST-EDITION-UNREADABLE 'no Part was read'
mkdir -p "$S48/cut/scripts" "$S48/cut/templates/git-hooks"; cp "$ROOT/scripts/part.sh" "$S48/cut/scripts/"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$S48/cut/templates/git-hooks/"; cp "$ROOT/setlist-operations.md" "$ROOT/setlist-changelog.md" "$S48/cut/"; printf '# The core, cut short\n' > "$S48/cut/setlist.md"
S48_RC=0; S48_O="$(s36_env bash "$S48/cut/scripts/part.sh" --list 2>"$S48/err" </dev/null)" || S48_RC=$?; S48_E="$(cat "$S48/err")"; s48_no ST-EDITION-UNREADABLE 'no Part was read in' '/setlist.md'
s36_verdict "0282 section d: --list names each Part and under it its sections, an edition with no Part is refused, and the refusal of an unknown id lists the Parts alone" "$S48_BAD"
S48_BAD=""; f63_shim "$S48/sawk" awk fail "in_part"; S48_RC=0; S48_E="$(s36_env env PATH="$S48/sawk:$PATH" bash "$ROOT/scripts/part.sh" 1 --section Alpha "$S48/ed.md" 2>&1 </dev/null)" || S48_RC=$?
[[ "$S48_RC" -eq 1 && "$S48_E" == *"[ST-EDITION-UNREADABLE]"* && -e "$S48/sawk/awk.hit" ]] || S48_BAD=" [rc $S48_RC $S48_E]"
S48_RC=0; S48_E="$(s36_env env PATH="$S48/sawk:$PATH" bash "$ROOT/scripts/part.sh" --list "$S48/ed.md" 2>&1 </dev/null)" || S48_RC=$?
[[ "$S48_RC" -eq 1 && "$S48_E" == *"[ST-EDITION-UNREADABLE]"* ]] || S48_BAD="$S48_BAD [the list: rc $S48_RC $S48_E]"
s36_verdict "0282 section e: an awk that fails on the sections is refused as that, for a section and for the list, never answered as a title that is not there" "$S48_BAD"
# A list longer than a pipe holds, into a reader that is gone before the first line.
S48_BAD=""; { printf '## Part 1 - One\n'; awk 'BEGIN { for (i = 0; i < 4000; i++) print "\n### A section with a title that takes some room " i }'; } > "$S48/long.md"
{ s36_env bash "$ROOT/scripts/part.sh" --list "$S48/long.md" 2>"$S48/err" </dev/null || true; } | true
! grep -q 'ST-EDITION-UNREADABLE' "$S48/err" || S48_BAD=" [$(head -c 200 "$S48/err")]"
s48 --list "$S48/long.md"; [[ "$S48_RC" -eq 0 && "$(grep -c . <<< "$S48_O")" -eq 4001 ]] || S48_BAD="$S48_BAD [read to its end: rc $S48_RC, $(grep -c . <<< "$S48_O") lines]"
s36_verdict "0282 section f: a list whose reader stops early is never called an edition that cannot be read" "$S48_BAD"
fi; shard_region_end
# <<< SHARD-END edition-sections-0282

# >>> SHARD-BEGIN skill-reads-0282 tier=push cost=6
if shard_region skill-reads-0282; then
printf '\n== what a skill tells a session to print (spec 0282) ==\n'
# s48_reads <skills dir>: every part.sh command written in a skill, one line each, "file<TAB>arguments"; a command may
# be wrapped over two lines, so a file is read as one. A title that holds a backquote ends the command here and reads
# as a form this case cannot read. The text is parsed, never run as shell.
s48_reads() {
  local f
  find "$1" -name '*.md' | LC_ALL=C sort | while IFS= read -r f; do
    tr -s ' \n' '  ' < "$f" | grep -oE 'part\.sh"? [^`]+`' | sed -E 's/^part\.sh"? //; s/`$//' | sed "s|^|${f#"$1"/}	|"
  done
}
# s48_judge <skills dir> <edition root>: names each command that refuses or prints too much; sets S48_BAD and S48_N, the commands run
s48_judge() {
  local f a id t n lim r; S48_BAD=""; S48_N=0
  while IFS=$'\t' read -r f a; do
    t=""; id="${a%% *}"; lim=30000
    case "$a" in
      *" --section '<title>'"|"<"*) continue ;; # a form shown with a placeholder: the list it reads from is run below
      *" --section '"*"'") t="${a#* --section \'}"; t="${t%\'}"; lim=24000 ;;
      *" "*) S48_BAD="$S48_BAD [$f: a command this case cannot read: $a]"; continue ;;
    esac
    S48_N=$((S48_N + 1)); r=0
    if [[ -n "$t" ]]; then n="$(bash "$2/scripts/part.sh" "$id" --section "$t" 2>/dev/null </dev/null)" || r=$?
    else n="$(bash "$2/scripts/part.sh" "$id" 2>/dev/null </dev/null)" || r=$?; fi
    [[ "$r" -eq 0 && -n "$n" ]] || S48_BAD="$S48_BAD [$f: part.sh $a exits $r]"
    [[ "${#n}" -lt "$lim" ]] || S48_BAD="$S48_BAD [$f: part.sh $a prints ${#n} characters, $lim is the most]"
  done < <(s48_reads "$1")
}
s48_judge "$ROOT/skills" "$ROOT"; [[ "$S48_N" -ge 12 ]] || S48_BAD="$S48_BAD [only $S48_N commands were read out of the skills]"
# Every place that names the script with an argument is one of the commands read, so none is passed over unread.
S48_M="$(find "$ROOT/skills" -name '*.md' | while IFS= read -r f; do tr -s ' \n' '  ' < "$f"; done | grep -oE 'part\.sh"? [^ ]' | wc -l | tr -d ' ')"; S48_R="$(s48_reads "$ROOT/skills" | wc -l | tr -d ' ')"
[[ "$S48_M" -eq "$S48_R" ]] || S48_BAD="$S48_BAD [the skills name part.sh with an argument $S48_M times and $S48_R were read]"
s36_verdict "0282 reads a: each command a skill gives for reading the edition answers, a Part in under 30,000 characters and a section in under 24,000" "$S48_BAD"
S48="$WORK/s48r"; mkdir -p "$S48/x"
printf 'Read `bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh"\n6`, or `part.sh 2 --section '"'The host builds'"'`, or `part.sh 2 whole`,\nor `part.sh 6 --section '"'<title>'"'`, or `part.sh 7`.\n' > "$S48/x/SKILL.md"
mkdir -p "$S48/ed/scripts"; cp "$ROOT/scripts/part.sh" "$S48/ed/scripts/"; printf '# The changelog\n' > "$S48/ed/setlist-changelog.md"
printf '## Part 2 - Two\n\n### Another\n\ntext\n\n## Part 6 - Six\n\n%030000d\n' 0 > "$S48/ed/setlist.md"; printf '## Part 7 - Seven\n\ntext\n' > "$S48/ed/setlist-operations.md"
s48_judge "$S48/x" "$S48/ed"
[[ "$S48_N" -eq 3 && "$S48_BAD" == *"part.sh 6 prints "* && "$S48_BAD" == *"'The host builds' exits 1"* && "$S48_BAD" == *"cannot read: 2 whole"* && "$S48_BAD" != *"part.sh 7"* ]] && S48_BAD="" || S48_BAD=" [read $S48_N:$S48_BAD]"
s36_verdict "0282 reads b: a Part over the size, a title no section has and a form the case cannot read are each named, and a Part that fits is not" "$S48_BAD"
# The changelog is printed one edition a command. The program is read out of the skill and given to awk, with the number in its place.
S48_BAD=""; S48_P="$(tr -s ' \n' '  ' < "$ROOT/skills/upgrade/SKILL.md" | sed -n "s/.*\`awk '\([^']*NN[^']*\)' \"\${CLAUDE_PLUGIN_ROOT}\/setlist-changelog.md\"\`.*/\1/p")"
[[ -n "$S48_P" ]] || S48_BAD=" [the upgrade skill gives no such command]"
S48_L="$(sed -n 's/^- \*\*v1\.\([0-9]*\)[ .].*/\1/p' "$ROOT/setlist-changelog.md")"; [[ "$(wc -l <<< "$S48_L")" -ge 31 ]] || S48_BAD="$S48_BAD [too few entries read]"
if [[ -n "$S48_P" ]]; then
  for S48_V in $S48_L; do
    S48_O="$(awk "${S48_P//NN/$S48_V}" "$ROOT/setlist-changelog.md")"; S48_H="$(grep -cE '^- \*\*' <<< "$S48_O")"
    S48_W=1; ! grep -q "^- \*\*The v1\.$S48_V delta" "$ROOT/setlist-changelog.md" || S48_W=2
    [[ "$S48_O" == "- **v1.$S48_V"[\ .]* && "$S48_H" -eq "$S48_W" && "${#S48_O}" -lt 24000 ]] || S48_BAD="$S48_BAD [v1.$S48_V: ${#S48_O} characters, $S48_H entries of $S48_W]"
  done
fi
s36_verdict "0282 reads c: the upgrade's command prints one edition's entry, with its upgrade delta where it has one, for every edition and in under 24,000 characters" "$S48_BAD"
fi; shard_region_end
# <<< SHARD-END skill-reads-0282

# >>> SHARD-BEGIN message-truth-0282 tier=push cost=5
if shard_region message-truth-0282; then
printf '\n== a message says what is so (spec 0282) ==\n'
# A broken tool was refused on every commit with words about the close of a spec; a check that refuses said its checks
# would silently pass; and the scope hook, which permits, said it refused to proceed.
S48="$WORK/s48m"; mkdir -p "$S48/p/src"; git_init "$S48/p"; S48_LIB="$ROOT/templates/git-hooks/setlist-hook-lib.sh"
S48_BAD=""
for S48_T in awk sed tr grep; do
  build_brokentool_bin "$S48_T"
  S48_O="$(PATH="$BROKENTOOL_BIN" bash -c '. "$1" >/dev/null 2>&1; slh_require_toolchain' _ "$S48_LIB" 2>&1 </dev/null)"; S48_RC=$?
  [[ "$S48_RC" -eq 1 && "$S48_O" == *"[SLH-NO-TOOLCHAIN]: $S48_T cannot be used here ("*"), so nothing was checked."* && "$S48_O" == *"Next: run echo x | $S48_T "* && "$S48_O" != *"close verification"* ]] || S48_BAD="$S48_BAD [$S48_T: ${S48_O:0:200}]"
done
s36_verdict "0282 words a: a tool that cannot be used is refused with what follows from it, that nothing was checked, and no word on a close" "$S48_BAD"
S48_BAD=""
mkdir -p "$S48/p/.claude"
for S48_T in ':SLH-TRUNK-INVALID' 'nosuch:SLH-TRUNK-NOT-A-BRANCH'; do
  printf '{"scaffolded":true,"trunk":"%s"}\n' "${S48_T%%:*}" > "$S48/p/.claude/sdd.json" # the helper reads an empty trunk as main
  S48_O="$(bash -c '. "$1" >/dev/null 2>&1; slh_trunk "$2"' _ "$S48_LIB" "$S48/p" 2>&1 </dev/null)"; S48_RC=$?
  [[ "$S48_RC" -eq 1 && "$S48_O" == *"[${S48_T#*:}]"*"Next: set "* && "$S48_O" != *"silently pass"* ]] || S48_BAD="$S48_BAD [${S48_T#*:}: ${S48_O:0:300}]"
done
s36_verdict "0282 words b: a trunk value that names no branch is refused, and the refusal does not say that a check would pass" "$S48_BAD"
S48_BAD=""; f63_shim "$S48/jq" jq empty ".scaffolded == null"
s48_scope() { # s48_scope <code>: the write is let through with that code, the answer says what the hook cannot do, and claims no refusal
  [[ "$HOOK_RC" -eq 0 && "$(jq -r '.setlistAdvisory.code // empty, (.hookSpecificOutput.permissionDecision // empty)' <<< "$HOOK_OUT" 2>/dev/null)" == "$1" && "$HOOK_OUT" == *"[$1]"*"this hook cannot check the write."* && "$HOOK_OUT" != *"silently pass"* && "$HOOK_OUT" != *"Refusing to proceed"* ]] || S48_BAD="$S48_BAD [$1: ${HOOK_OUT:0:300}]"
}
sdd_json "$S48/p" true main; S48_O="$(edit_payload "$S48/p/src/a.js")"
PATH="$S48/jq:$PATH" run_hook "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_scope SH-SCAFFOLDED-UNREADABLE
printf '{"scaffolded":true,"trunk":""}\n' > "$S48/p/.claude/sdd.json"; run_hook "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_scope SH-TRUNK-INVALID
sdd_json "$S48/p" true nosuch; run_hook "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_scope SH-TRUNK-NOT-A-BRANCH
printf '{"scaffolded":true,"trunk":"main","roles":"src"}\n' > "$S48/p/.claude/sdd.json"; run_hook "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_scope SH-ROLES-SHAPE
s36_verdict "0282 words c: the scope hook, which permits, says that it cannot check the write, and never that it refuses or that a check would pass" "$S48_BAD"
S48_BAD=""
s48_after() { # s48_after <code>: the answer carries that code, says that the hook permits, and nowhere that it would otherwise have let the write through
  [[ "$HOOK_RC" -eq 0 && "$HOOK_OUT" == *"[$1]"*"PERMIT"* && "$HOOK_OUT" != *otherwise* && "$HOOK_OUT" != *unchallenged* ]] || S48_BAD="$S48_BAD [$1: ${HOOK_OUT:0:400}]"
}
sdd_json "$S48/p" true main
run_hook_nojq "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_after SH-NO-JQ
build_brokentool_bin awk; run_hook_brokentool "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_after SH-NO-TOOLCHAIN
build_brokentool_bin git; run_hook_brokentool "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_after SH-NO-GIT
printf '[]\n' > "$S48/p/.claude/sdd.json"; run_hook "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_after SH-SDD-SHAPE
printf '{"scaffolded":"yes","trunk":"main"}\n' > "$S48/p/.claude/sdd.json"; run_hook "$HOOKS/scope-hook.sh" "$S48/p" "$S48_O"; s48_after SH-SCAFFOLDED-SHAPE
s36_verdict "0282 words d: the scope hook, which lets every write through, does not say that it would otherwise have let this one through" "$S48_BAD"
fi; shard_region_end
# <<< SHARD-END message-truth-0282
