# shellcheck shell=bash
# Shard 41: printed output a person can read (spec 0264). Sourced by test/run-tests.sh.
#
# =============================================================================
# EACH CASE READS A LINE THE WAY ITS READER MEETS IT: the shape is made, the line is read, and where it gives a step
# the step is run. A line is at most 160 columns with ordinary values in it, a command is whole, and a path of this
# machine is in no line but the ones whose answer it is. The s36_*, f62_* and f63_* helpers of shards 36, 39 and 40
# are read here.
# =============================================================================

f64_git() { S36_RC=0; S36_OUT="$(s36_env git -C "$@" 2>&1)" || S36_RC=$?; } # f64_git <instance> <git args...>: the stamped hooks run
f64_has() { local t; for t in "$@"; do [[ "$S36_OUT" == *"$t"* ]] || F62_BAD="$F62_BAD [missing: $t; $(s36_why)]"; done; }
f64_not() { local t; for t in "$@"; do [[ "$S36_OUT" != *"$t"* ]] || F62_BAD="$F62_BAD [printed: $t]"; done; }
f64_rc() { [[ "$S36_RC" -eq "$1" ]] || F62_BAD="$F62_BAD [wanted rc $1, $(s36_why)]"; }
f64_wide() { # f64_wide <text of a line, or nothing for all>: no such line passes 160 columns
  local w; w="$(grep -F -- "${1:-}" <<< "$S36_OUT" | awk 'length($0) > 160' | head -1)"; [[ -z "$w" ]] || F62_BAD="$F62_BAD [${#w} columns: $(cut -c1-120 <<< "$w")]"
}
f64_spec() { # f64_spec <dir>: a committed repository with one ACTIVE spec signed by the writer (shard 36 keeps its own inside a region)
  s36_seed "$1" && mkdir -p "$1/specs" && printf '# Spec\n\nStatus: ACTIVE\nSpec-hash: X\n\n## Body\ntext\n\n## Closing report\n' > "$1/specs/0001-x.md" \
    && F64_H="$(s36_env bash "$ROOT/scripts/spec-hash.sh" "$1/specs/0001-x.md")" && sed "s/Spec-hash: X/Spec-hash: $F64_H/" "$1/specs/0001-x.md" > "$1/spec.t" && cat "$1/spec.t" > "$1/specs/0001-x.md" && rm -f "$1/spec.t" && s36_commit "$1" spec
}
f64_own() { local d="$1"; shift; S36_RC=0; S36_OUT="$(cd "$d" && s36_env bash "$ROOT/scripts/spec-hash.sh" --append-owns specs/0001-x.md "$@" 2>&1)" || S36_RC=$?; }
f64_seed() { s36_seed "$1" && mkdir -p "$1/tests" && printf 't\n' > "$1/tests/t.py" && s36_commit "$1" tests; } # f64_seed <dir>: the seed with a tests directory, so a retrofit reads its roles
f64_side() { # f64_side <instance>: a branch that adds a file, and main checked out
  git -C "$1" checkout -q main; git -C "$1" checkout -q -B side; printf 's\n' > "$1/docs/s.md"; s36_commit "$1" "docs: side"; git -C "$1" checkout -q main
}
f64_gate() { jq --arg c "$2" '.gates.close = $c' "$1/.claude/sdd.json" > "$1.j" && cat "$1.j" > "$1/.claude/sdd.json"; s36_commit "$1" gate; } # f64_gate <instance> <command>

# >>> SHARD-BEGIN printed-hooks-0264 tier=push cost=22
if shard_region printed-hooks-0264; then
printf '\n== printed lines: the hooks and the library (spec 0264) ==\n'
F6="$WORK/f64h"; mkdir -p "$F6"; F62_I="$F6/i"; s36_full "$F62_I" 'profile=full\ntrunk=main\n'; mkdir -p "$F62_I/docs"; printf 'k\n' > "$F62_I/docs/k.md"; s36_commit "$F62_I" docs; f64_side "$F62_I"
F62_BAD=""; F62_C='false # "two words" | grep -c '\''x y'\'' > /dev/null && printf "%s %n Next: a value\n" "and enough text to pass eighty characters"'
f64_gate "$F62_I" "$F62_C"; f64_git "$F62_I" merge --no-ff --no-edit side; f64_rc 1
f64_has "[SLH-GATE-COMMAND-FAILED]: the project gate command does not pass (exit 1)"
[[ "$(sed -n 's/^Next: run the gate from the repository root, fix what fails, then try again\. The gate is: //p' <<< "$S36_OUT")" == "$F62_C" ]] || F62_BAD="$F62_BAD [the command is not whole: $(grep 'The gate is' <<< "$S36_OUT" | cut -c1-260)]"
git -C "$F62_I" merge --abort; f64_gate "$F62_I" 'no-such-command-0264 --x "y z"'; f64_git "$F62_I" merge --no-ff --no-edit side; f64_rc 1; f64_has "(exit 127, a command was not found)" 'then try again. The gate is: no-such-command-0264 --x "y z"'
s36_verdict "0264 hooks a: a gate that fails, or is not found, is refused with its command whole, as it stands in the config" "$F62_BAD"
F62_BAD=""
for F62_C in $'false # \033[31mhidden' $'false # caf\303\251 hidden' $'true hidden\nfalse'; do
  git -C "$F62_I" merge --abort 2>/dev/null; f64_gate "$F62_I" "$F62_C"; f64_git "$F62_I" merge --no-ff --no-edit side; f64_rc 1
  f64_has "The gate is: gates.close or gate_command in .claude/sdd.json, not printable here"; f64_not hidden; f64_wide "The gate is"
done
s36_verdict "0264 hooks b: a gate with an escape byte, a byte above 0x7E or a line break shows the name of its key and no byte of itself" "$F62_BAD"
F62_BAD=""; f64_has "Next: run git merge --abort, do what the Next line of each refusal above names, then merge again."; printf 'kept\n' > "$F62_I/notes"
git -C "$F62_I" merge --abort || F62_BAD="$F62_BAD [the abort failed]"; [[ "$(cat "$F62_I/notes" 2>/dev/null)" == kept ]] || F62_BAD="$F62_BAD [the abort took a file of the user]"
mv "$F62_I/notes" "$F6/notes.kept"; f64_gate "$F62_I" true; f64_git "$F62_I" merge --no-ff --no-edit side; f64_rc 0
s36_verdict "0264 hooks c: the Next line of a refused merge is followed as printed, and the merge goes through" "$F62_BAD"
F62_BAD=""; F62_D="$F6/nolib"; cp -R "$F62_I" "$F62_D"; git -C "$F62_D" reset -q --hard HEAD~1; mv "$F62_D/.githooks/setlist-hook-lib.sh" "$F62_D.lib"
f64_git "$F62_D" merge --no-ff --no-edit side; f64_rc 1; f64_has "[SLH-LIBRARY-MISSING]" "Next: run git merge --abort, then /setlist-sdd:upgrade in this worktree, which delivers the hook library, then merge again."; f64_wide "Next: "
git -C "$F62_D" merge --abort || F62_BAD="$F62_BAD [the abort failed]"; s36_refresh "$F62_D" --apply; f64_rc 0; f64_git "$F62_D" merge --no-ff --no-edit side; f64_rc 0
s36_verdict "0264 hooks d: a merge refused for a missing library goes through once its Next line is followed" "$F62_BAD"
F62_BAD=""; F62_D="$F6/conflict"; cp -R "$F62_I" "$F62_D"; f64_git "$F62_D" checkout -q -B other HEAD~1; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [branch: $(s36_why); $(git -C "$F62_D" status --short | head -3 | tr '\n' ' ')]"; printf 'a\n' > "$F62_D/docs/k.md"; s36_commit "$F62_D" a
git -C "$F62_D" checkout -q main; printf 'b\n' > "$F62_D/docs/k.md"; f64_gate "$F62_D" false; f64_git "$F62_D" merge --no-ff --no-edit other
[[ -e "$F62_D/.git/MERGE_HEAD" ]] || F62_BAD="$F62_BAD [no merge in progress: $(s36_why)]"; printf 'by hand\n' > "$F62_D/docs/k.md"; git -C "$F62_D" add -A
for F62_C in commit merge; do if [[ "$F62_C" == commit ]]; then f64_git "$F62_D" commit --no-edit; else f64_git "$F62_D" -c core.editor=true merge --continue; fi
  f64_rc 1; f64_has "[SLH-GATE-COMMAND-FAILED]" "names, then commit again."; f64_not "merge --abort" "merge again"; done
s36_verdict "0264 hooks e: a merge whose conflicts were resolved by hand is never told to abort, by the commit or by merge --continue" "$F62_BAD"
F62_BAD=""; git init -q --bare -b main "$F62_I.git"; git -C "$F62_I" remote add origin "$F62_I.git"; git -C "$F62_I" -c core.hooksPath=/dev/null push -q origin main 2>/dev/null
F62_D="$F6/gone"; cp -R "$F62_I" "$F62_D"; git -C "$F62_D" rm -q .claude/sdd.json; s36_commit "$F62_D" gone; f64_git "$F62_D" push origin main; f64_rc 1
f64_has "[SLH-CONFIG-REMOVED]" "run /setlist-sdd:remove and follow the plan it prints." "(named in scripts/trunk-table.md of the Setlist plugin: github.com/AlexCiortan/setlist)"
f64_not "runs no hook"; f64_wide "pre-push: rows"; f64_has "setlist: look up a code in brackets above in the refusal index, Appendix D of setlist-operations.md, at this project root or in the Setlist plugin."; f64_wide "refusal index"
s36_verdict "0264 hooks f: a push that removes the config is sent to the plan of the remove, the rows line says where its table is, and the index line fits" "$F62_BAD"
F62_BAD=""; f63_shim "$F6/tr" tr fail "-d"; S36_OUT="$(PATH="$F6/tr:$PATH" bash -c 'set -u; . "$1"; slh_bound_text "$2"' _ "$ROOT/templates/git-hooks/setlist-hook-lib.sh" $'a\nb\033[31mc\001d\302\233e' 2>/dev/null)"
[[ "$S36_OUT" == "a b[31mcde" && -e "$F6/tr/tr.hit" ]] || F62_BAD="[$(printf '%s' "$S36_OUT" | od -An -c | head -2)]"
s36_verdict "0264 hooks g: a value with control bytes is printed, and bounded the same, where tr does not run" "$F62_BAD"
F62_BAD=""; f62_cfg "$F62_I" '.gates.close = "true" | .diagram_command = "exit 4"'; mkdir -p "$F62_I/docs/diagrams/generated"; printf 'x\n' > "$F62_I/docs/diagrams/generated/a.md"; s36_commit "$F62_I" dg
git -C "$F62_I" checkout -q -B side2; printf 'z\n' > "$F62_I/docs/z.md"; s36_commit "$F62_I" z; git -C "$F62_I" checkout -q main; f64_git "$F62_I" merge --no-ff --no-edit side2; f64_rc 1
f64_has "[SLH-DIAGRAM-SHAPE]" "Next: run the value of diagram_command in .claude/sdd.json from the repository root, fix what fails, then try again."
s36_verdict "0264 hooks h: a diagram command that fails is named by its key" "$F62_BAD"
F62_BAD=""; S36_OUT="$(cd "$F62_I" && s36_env bash .claude/hooks/trunk-audit.sh 2>&1)"; [[ "$(head -1 <<< "$S36_OUT")" == "trunk audit: i" ]] || F62_BAD="[$(head -1 <<< "$S36_OUT")]"; f64_not "$WORK"
s36_verdict "0264 hooks i: the audit names the instance by its directory, and no path of this machine" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END printed-hooks-0264

# >>> SHARD-BEGIN printed-delivery-0264 tier=slow cost=70
if shard_region printed-delivery-0264; then
printf '\n== printed lines: the stamp, the refresh and the remove (spec 0264) ==\n'
F6="$WORK/f64d"; mkdir -p "$F6"
for F62_C in full solo; do
  F62_BAD=""; F62_D="$F6/$F62_C"; f64_seed "$F62_D"; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\nprofile=$F62_C\ntrunk=main\n"; f64_rc 0; f64_wide; f64_not "$WORK"
  F62_N="$(git -C "$F62_D" ls-files --others --exclude-standard | LC_ALL=C sort)"; [[ "$F62_N" == *.claude/stamp-record.json* ]] || F62_BAD="$F62_BAD [no record]"
  F62_N="$(comm -23 <(printf '%s\n' "$F62_N") <(jq -r '(.files | keys[]), ".claude/stamp-record.json"' "$F62_D/.claude/stamp-record.json" | LC_ALL=C sort))"
  [[ -z "$F62_N" ]] || F62_BAD="$F62_BAD [written and not in the record: $(tr '\n' ' ' <<< "$F62_N")]"
  s36_verdict "0264 delivery a: the record of a $F62_C stamp names every file it wrote, and every line fits with no path of this machine" "$F62_BAD"; s36_commit "$F62_D" stamp
done
# The documented route stamps the directory it stands in, given as .
F62_BAD=""; F62_D="$F6/dot"; f64_seed "$F62_D"; printf "%b" "${S36_ANS}mode=retrofit\ntrunk=main\n" > "$F62_D.answers"
S36_RC=0; S36_OUT="$(cd "$F62_D" && s36_env bash "$ROOT/scripts/stamp.sh" ../dot.answers . 2>&1)" || S36_RC=$?; f64_rc 0
[[ -f "$F62_D/.claude/sdd.json" && -f "$F62_D/.claude/stamp-record.json" && -f "$F62_D/.githooks/pre-push" ]] || F62_BAD="$F62_BAD [the instance is not there: $(ls -a "$F62_D" | tr '\n' ' ')]"
s36_verdict "0264 delivery a: a stamp of the directory it stands in, given as ., writes the instance there" "$F62_BAD"
F62_BAD=""; F62_D="$F6/forge"; f64_seed "$F62_D"; s36_stamp "$F62_D" 'profile=forge\ntrunk=main\n'; f64_rc 0; f64_wide; f64_not "$WORK"; s36_commit "$F62_D" add
git -C "$F62_D" checkout -q -b grow; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\nprofile=solo\ntrunk=main\n"; f64_rc 0; f64_wide; f64_not "$WORK"
s36_verdict "0264 delivery b: the forge add and the grow over it print no path of this machine, and no line passes 160 columns" "$F62_BAD"
F62_BAD=""; F62_I="$F6/full"; f62_cfg "$F62_I" 'del(.audit)'; printf '# older\n' >> "$F62_I/.claude/hooks/scope-hook.sh"; printf '# older\n' >> "$F62_I/.claude/hooks/stop-hook.sh"; s36_commit "$F62_I" older
s36_refresh "$F62_I"; f64_rc 0; f64_wide "audit.baseline"; f64_wide "prompt-audit"; f64_wide "older models"
s36_refresh "$F62_I" --apply; f64_rc 0; for F62_T in "audit.baseline" "wrote:" "files this plugin" "core.hooksPath" "recorded in" "stamp-record"; do f64_wide "$F62_T"; done
f64_has $'\n  .claude/hooks/scope-hook.sh\n' $'\n  .claude/hooks/stop-hook.sh\n'; for F62_T in scope-hook stop-hook; do cmp -s "$ROOT/templates/hooks/$F62_T.sh" "$F62_I/.claude/hooks/$F62_T.sh" || F62_BAD="$F62_BAD [$F62_T not written]"; done
S36_OUT="$(grep -v ', from ' <<< "$S36_OUT")"; f64_not "$WORK"; s36_commit "$F62_I" up; F62_N="$(s36_snap "$F62_I")"; s36_refresh "$F62_I" --apply; f64_rc 0; [[ "$(s36_snap "$F62_I")" == "$F62_N" ]] || F62_BAD="$F62_BAD [a second apply changed: $(diff <(printf '%s\n' "$F62_N") <(s36_snap "$F62_I") | head -5 | tr '\n' ' ')]"
s36_refresh "$F6/solo"; f64_rc 0; f64_wide "the profile:"; f64_has "/setlist-sdd:upgrade grow (refresh-instance.sh --apply --grow) takes this instance to the full set."
s36_verdict "0264 delivery c: the refresh prints the path of each hook it wrote and none of this machine, on lines that fit, and a second apply changes no byte" "$F62_BAD"
F62_BAD=""; F62_D="$F6/link"; cp -R "$F62_I" "$F62_D"; mv "$F62_D/.githooks" "$F62_D/gh2"; ln -s gh2 "$F62_D/.githooks"; s36_refresh "$F62_D" --apply
if [[ -L "$F62_D/.githooks" ]]; then f64_rc 1; f64_has "[ST-PATH-UNSAFE] refusing to refresh: the boundary directory .githooks is a SYMLINK (to gh2)"; f64_not "refusing to arm" ".githooks/.githooks" "outside the repository"
  s36_verdict "0264 delivery d: a boundary that is a link refuses the refresh as a refresh, its directory named once" "$F62_BAD"
else skip "0264 delivery d: a boundary that is a link" "this host makes no symbolic link"; fi
F62_BAD=""; F62_D="$F6/gatelist"; cp -R "$F62_I" "$F62_D"; f62_cfg "$F62_D" 'del(.gates) | .gate_command = ["true"] | .plugin.version = "2.19.0"'; s36_commit "$F62_D" g; s36_refresh "$F62_D" --apply; f64_rc 1; f64_has "[ST-WRITE-FAILED]" "Next: make gate_command in .claude/sdd.json one string where it is not"
s36_verdict "0264 delivery e: a gate_command that is a list is named as what stopped the refresh" "$F62_BAD"
# The hooks came on a branch, went, and came back inside a merge: git read it all and names no commit that first brought them
F62_BAD=""; F62_D="$F6/trial"; f64_seed "$F62_D"; f64_put() { (cd "$F62_I" && tar -cf - .githooks .claude) | (cd "$F62_D" && tar -xf -); }
git -C "$F62_D" checkout -q -b t1; f64_put; s36_commit "$F62_D" add; git -C "$F62_D" rm -rqf .githooks .claude; s36_commit "$F62_D" out; git -C "$F62_D" checkout -q main; printf 'm\n' > "$F62_D/m"; s36_commit "$F62_D" m
git -C "$F62_D" merge -q --no-ff -m m1 t1; git -C "$F62_D" checkout -q -b s; printf 's\n' > "$F62_D/s"; s36_commit "$F62_D" s; git -C "$F62_D" checkout -q main; printf 'n\n' > "$F62_D/n"; s36_commit "$F62_D" n
git -C "$F62_D" merge -q --no-ff --no-commit s >/dev/null 2>&1; f64_put; f62_cfg "$F62_D" 'del(.audit)'; s36_commit "$F62_D" back; F62_T="$(git -C "$F62_D" rev-parse HEAD)"
s36_refresh "$F62_D"; f64_rc 0; f64_has "git names no commit that first brought .githooks/pre-push to this trunk" "git did not answer these reads, which decide what the apply writes" "  which commit first brought .githooks/pre-push to this trunk" "  run git fsck; if it finds"; f64_wide "NOT known"; f64_wide "came back inside a merge"; s36_refresh "$F62_D" --apply; f64_rc 1
f64_has "[ST-GIT-FAILED] refusing to refresh: git did not answer these reads" "  which commit first brought .githooks/pre-push to this trunk" "Next: run git fsck; if it finds nothing damaged, set .claude/sdd.json audit.baseline to the merge that added the hooks, then run"; f64_wide "ST-GIT-FAILED"; f64_wide "Next: run git fsck"; f64_not "could not read the history"
f62_cfg "$F62_D" ".audit.baseline = \"$F62_T\""; s36_commit "$F62_D" baseline; s36_refresh "$F62_D" --apply; f64_rc 0
s36_verdict "0264 delivery f: a history git read and that names no first commit is said as that, and the refresh runs once the Next line is followed" "$F62_BAD"
# A report that could not read what it reports names the code and goes on
F62_BAD=""; f63_shim "$F6/ls" git fail "ls-files -z -- src"; f63_run "$F6/ls" dfl bash "$ROOT/scripts/refresh-instance.sh" "$F62_I"; f64_rc 0; f64_has "[ST-GIT-FAILED] git could not list the files under the role path"
[[ -e "$F6/ls/git.hit" ]] || F62_BAD="$F62_BAD [the listing: the fault met no call]"
F62_D="$F6/co"; cp -R "$F62_I" "$F62_D"; git -C "$F62_D" rm -q .github/CODEOWNERS; printf '* @x\n' > "$F62_D/CODEOWNERS"; s36_commit "$F62_D" co; f63_shim "$F6/awk" awk two "/CODEOWNERS"; f63_run "$F6/awk" dfl bash "$ROOT/scripts/refresh-instance.sh" "$F62_D"; f64_rc 0
f64_has "[ST-TOOL-MISSING] awk could not read CODEOWNERS, so which of the four protected paths it covers is not known"; [[ -e "$F6/awk/awk.hit" ]] || F62_BAD="$F62_BAD [the ownership file: the fault met no call]"
f62_cfg "$F62_D" '.profile = "solo"'; s36_commit "$F62_D" solo; f63_run "$F6/awk" dfl bash "$ROOT/scripts/refresh-instance.sh" "$F62_D"; f64_rc 0
f64_not "awk could not read"; f64_has "this project keeps its own ownership file, CODEOWNERS, left as it is;"; f64_wide "the profile:"; f64_wide "ownership file"
F62_D="$F6/obs"; s36_seed "$F62_D"; mkdir -p "$F62_D/tests"; printf 'a\n' > "$F62_D/src/b.py"; s36_commit "$F62_D" "feat: a subject"; f63_shim "$F6/log" git fail "log --no-show-signature --no-color -1 --format=%s"
f63_run "$F6/log" dfl bash "$ROOT/scripts/refresh-instance.sh" --observe --role src "$F62_D"; f64_rc 0; if [[ -e "$F6/log/git.hit" ]]; then f64_has "(git could not read its subject)"; else F62_BAD="$F62_BAD [the subject: the fault met no call]"; fi
s36_verdict "0264 delivery g: a report that could not list a role, read the ownership file or read a subject says so and ends as it did" "$F62_BAD"
F62_BAD=""; F62_D="$F6/$(printf 'p%.0s' 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0)/$(printf 'q%.0s' 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0)"; mkdir -p "${F62_D%/*}"; cp -R "$F62_I" "$F62_D"
git -C "$F62_D" config --unset merge.ff; F62_N="$(s36_snap "$F62_D")"; s36_unstamp "$F62_D" --dry-run; f64_rc 0; [[ "$(head -1 <<< "$S36_OUT")" == *"/${F62_D##*/}"* ]] || F62_BAD="$F62_BAD [header: $(head -1 <<< "$S36_OUT")]"; [[ "$(s36_snap "$F62_D")" == "$F62_N" ]] || F62_BAD="$F62_BAD [the plan changed the instance]"
s36_verdict "0264 delivery h: the plan of the remove names an instance under a long path whole, and changes no file and no setting" "$F62_BAD"
F62_BAD=""; chmod 000 "$F62_D/AGENTS.md"
if cat "$F62_D/AGENTS.md" >/dev/null 2>&1; then skip "0264 delivery i: the plan beside a file it cannot read" "this host reads a file of mode 000"
else s36_unstamp "$F62_D" --dry-run; f64_rc 4; [[ "$(tail -1 <<< "$S36_OUT")" == *"A file or a setting above could not be read, so the remove would not finish." ]] || F62_BAD="$F62_BAD [last: $(tail -1 <<< "$S36_OUT")]"
  s36_verdict "0264 delivery i: the last line of the plan says the remove would not finish beside a file it could not read, and its status is 4" "$F62_BAD"; fi
# Q2: a target that begins with a dash is never handed to cd, which reads it as an option (-- goes to HOME, - to OLDPWD)
F62_BAD=""; F64_H="$F6/dash-home"; s36_full "$F64_H"; F64_O="$F6/dash-old"; s36_full "$F64_O"; s36_full "$F6/-new"; for F62_T in -r -p - --; do mkdir -p "$F6/$F62_T"; done
F64_U() { S36_RC=0; S36_OUT="$(cd "$1" && env -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$F64_H" OLDPWD="$F64_O" GIT_CONFIG_NOSYSTEM=1 bash "$ROOT/scripts/unstamp.sh" "${@:2}" < /dev/null 2>&1)" || S36_RC=$?; }
F64_S="$(find "$F64_H" "$F64_O" -path '*/.git' -prune -o -print | LC_ALL=C sort)"
for F62_T in -r -p - -- -new; do for F62_C in --dry-run --yes; do
  F64_U "$F6" "$F62_C" "$F62_T"; f64_rc 1; f64_has "[ST-USAGE]" "Next: run the same unstamp.sh command again with the directory given as \"./$F62_T\""; f64_not "the plan for"
done; done
[[ "$(find "$F64_H" "$F64_O" -path '*/.git' -prune -o -print | LC_ALL=C sort)" == "$F64_S" ]] || F62_BAD="$F62_BAD [the home or the last directory lost a file]"
F64_U "$F6" --yes ./-new; f64_rc 0; [[ ! -e "$F6/-new/.claude/sdd.json" ]] || F62_BAD="$F62_BAD [./-new was not removed: $(s36_why)]"
s36_verdict "0264 delivery j: the remove refuses a target that begins with a dash before cd reads it, its Next giving it as "./name", quoted, and ./name removes" "$F62_BAD"
chmod 644 "$F62_D/AGENTS.md"
fi; shard_region_end
# <<< SHARD-END printed-delivery-0264

# >>> SHARD-BEGIN printed-helpers-0264 tier=push cost=7
if shard_region printed-helpers-0264; then
printf '\n== printed lines: the check and the helpers (spec 0264) ==\n'
F6="$WORK/f64c"; mkdir -p "$F6"; F62_BAD=""; F62_I="$F6/i"; s36_add "$F62_I"; printf 'one\n' > "$F62_I/docs/both"; s36_commit "$F62_I" both
s36_branch "$F62_I" side; printf 'two\n' > "$F62_I/docs/both"; s36_commit "$F62_I" side; git -C "$F62_I" checkout -q main; printf 'three\n' > "$F62_I/docs/both"; s36_commit "$F62_I" main
s36_fc "$F62_I" side; [[ "$S36_RC" -eq 1 && "$S36_TOK" == NOT-MERGEABLE && "$S36_ERR" == *"resolve the conflicts"* ]] || F62_BAD="$F62_BAD [a conflict: $(s36_fwhy)]"
F62_T="$(git -C "$F62_I" rev-parse main:docs/both)"; mv "$F62_I/.git/objects/${F62_T:0:2}/${F62_T:2}" "$F6/gone"
s36_fc "$F62_I" side; [[ "$S36_RC" -eq 1 && "$S36_TOK" == NOT-MERGEABLE && "$S36_ERR" == *"[FC-NOT-MERGEABLE]: git stopped (exit "*"this is not a conflict"* && "$S36_ERR" != *"resolve the conflicts"* ]] || F62_BAD="$F62_BAD [an object gone: $(s36_fwhy)]"
s36_verdict "0264 helpers a: a merge git stopped for an object that is gone is not called a conflict, its token and status as they were" "$F62_BAD"
F62_BAD=""; F62_D="$F6/sh"; f64_spec "$F62_D" >/dev/null 2>&1 || F62_BAD="$F62_BAD [the spec did not build]"; printf 'b\n' > "$F62_D/src/b.py"; F62_S="$F62_D/specs/0001-x.md"; cp "$F62_S" "$F6/spec"
sed 's/^Spec-hash: .*/Spec-hash: 12ab/' "$F6/spec" > "$F62_S"; f64_own "$F62_D" src/b.py; f64_rc 1; f64_has "[ST-SPEC-DRIFTED] the working copy of" "was edited by hand" "Next: run git restore on the spec to drop the edit"; f64_not "the committed spec already reads drifted"
git -C "$F62_D" restore specs; f64_own "$F62_D" src/b.py; f64_rc 0; git -C "$F62_D" restore specs
sed 's/^text$/another text/' "$F6/spec" > "$F62_S"; s36_commit "$F62_D" drift; f64_own "$F62_D" src/b.py; f64_rc 1; f64_has "[ST-SPEC-DRIFTED]"; f64_not "edited by hand"
s36_verdict "0264 helpers b: a spec edited by hand is sent to git restore, which clears it, and a committed drift keeps its own line" "$F62_BAD"
F62_BAD=""; mkdir -p "$F6/cl"; printf '#!/bin/sh\nprintf "broken \\033[31m\\302\\233 here\\n" >&2\nexit 3\n' > "$F6/cl/claude"; chmod +x "$F6/cl/claude"; S36_RC=0; S36_OUT="$(cd "$F6" && s36_env bash "$ROOT/scripts/model-probe.sh" --claude "$F6/cl/claude" 2>&1)" || S36_RC=$?
f64_rc 2; f64_has "[MP-PROBE-UNAVAILABLE] plan: the probe exited 3: broken" "Next: fix what the error names, then re-run this probe."; f64_not $'\033' $'\302\233'
s36_verdict "0264 helpers c: what a probe prints as it fails reaches the terminal bounded" "$F62_BAD"
F62_BAD=""; S36_RC=0; S36_OUT="$(s36_env bash "$ROOT/scripts/part.sh" 99 2>&1)" || S36_RC=$?; f64_rc 1; f64_has "no Part matches id \"99\" in setlist.md setlist-operations.md setlist-changelog.md; available ids:"; f64_not "$ROOT/"
mkdir -p "$F6/ed"; printf '## Part 1 - One\n\ntext\n' > "$F6/ed/x.md"; S36_RC=0; S36_OUT="$(cd "$F6" && s36_env bash "$ROOT/scripts/part.sh" 99 ed/x.md 2>&1)" || S36_RC=$?; f64_rc 1; f64_has "no Part matches id \"99\" in ed/x.md;"
s36_verdict "0264 helpers d: an id no Part has is answered with the names of the files, not their paths, and a file the person gave as given" "$F62_BAD"
# Q1: an id that holds a line break is no id a Part has; an edition awk could not read is still said as that
F62_BAD=""; F64_P() { S36_RC=0; S36_OUT="$(cd "$F6" && s36_env bash "$ROOT/scripts/part.sh" "$@" 2>&1)" || S36_RC=$?; }
for F62_T in $'x\ny' $'\n1'; do F64_P "$F62_T"; f64_rc 1; f64_has "[ST-ARG-NOT-FOUND]" "Next: "; f64_not "[ST-EDITION-UNREADABLE]"; done
F64_P $'1\n'; f64_rc 0; F64_P 1; f64_rc 0
f63_shim "$F6/pawk" awk fail "mode=extract"; f63_run "$F6/pawk" dfl bash "$ROOT/scripts/part.sh" 1; f64_rc 1; f64_has "[ST-EDITION-UNREADABLE]"; [[ -e "$F6/pawk/awk.hit" ]] || F62_BAD="$F62_BAD [the edition: the fault met no call]"
s36_verdict "0264 helpers e: an id with a line break is answered as no Part id, status 1, and an edition awk could not read keeps its own code" "$F62_BAD"
# The text bound runs tr under the C locale whatever the caller exports, and uses its answer whole or not at all; with no tr
# the control bytes still go. Under a UTF-8 locale the tr of macOS stops at a byte that is not UTF-8 (red there first).
F62_BAD=""; F64_E="$F6/bound.err"
f64_bound() { # f64_bound <lib|twin> <PATH or nothing> <value>: the bound, under LANG=en_US.UTF-8 with LC_ALL and LC_CTYPE unset
  env -u LC_ALL -u LC_CTYPE LANG=en_US.UTF-8 bash -c 'if [ "$1" = lib ]; then SLH_READERS_ONLY=$$; . "$2/templates/git-hooks/setlist-hook-lib.sh"; else eval "$(sed -n "/^slh_bound_text()/,/^}/p" "$2/templates/hooks/scope-hook.sh")"; fi
    [ -z "$3" ] || PATH="$3"; slh_bound_text "$4"; printf "|"' _ "$1" "$ROOT" "$2" "$3" 2> "$F64_E"
}
for F62_T in lib twin; do
  for F62_C in $'caf\351 menu' $'x\377y\001z'; do
    F64_O="$(f64_bound "$F62_T" "" "$F62_C")"; [[ "$F64_O" == "${F62_C//$'\001'/}|" && ! -s "$F64_E" ]] \
      || F62_BAD="$F62_BAD [$F62_T: $(printf '%s' "$F64_O" | od -An -c | tr -s ' ' | tr -d '\n'); stderr: $(head -c 80 "$F64_E")]"
  done
  F64_O="$(f64_bound "$F62_T" /nonexistent $'a\033[31mb\001c')"; [[ "$F64_O" == "a[31mbc|" ]] || F62_BAD="$F62_BAD [$F62_T with no tr: $(printf '%s' "$F64_O" | od -An -c | tr -s ' ' | tr -d '\n')]"
done
s36_verdict "0264 helpers f: the text bound, the library loaded readers only and its twin, gives the bytes it gave at the cut under a UTF-8 locale, and with no tr still drops the control bytes" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END printed-helpers-0264

# >>> SHARD-BEGIN missing-tools-0285 tier=push cost=20
if shard_region missing-tools-0285; then
printf '\n== a missing tool is named, and is not a broken plugin (spec 0285) ==\n'
F6="$WORK/f85"; mkdir -p "$F6"
f85_path() { # f85_path <dir> <tool left out>...: a PATH directory of links to every tool these scripts run but those
  local d="$1" t p; shift; mkdir -p "$d"
  for t in bash sh sed awk grep tr head tail cut dirname basename cat sort uniq date mktemp rm mv cp mkdir ls wc env find readlink ps sleep kill diff cmp tee od expr id uname true false test ln chmod touch shasum sha256sum comm paste rmdir git jq stat; do
    [[ " $* " != *" $t "* ]] || continue; p="$(type -P "$t")" || continue; ln -s "$p" "$d/$t" 2>/dev/null
  done
}
f85_run() { S36_RC=0; S36_OUT="$(PATH="$1" s36_env "${@:2}" 2>&1 </dev/null)" || S36_RC=$?; } # f85_run <PATH> <command...>
f85_path "$F6/all"
if [[ -L "$F6/all/bash" ]]; then
  # Catches: a tool that is not there read as a bad manifest, and the person sent to reinstall the plugin (F7).
  F62_BAD=""; f85_path "$F6/no-gs" grep sed head dirname
  f85_run "$F6/no-gs" bash "$ROOT/scripts/plugin-version.sh" "$ROOT"; [[ "$S36_RC" -eq 0 && "$S36_OUT" == "$PLUGIN_VERSION" ]] || F62_BAD="[with no grep, sed or head: $(s36_why)]"
  f85_run "$F6/no-gs" bash "$ROOT/scripts/plugin-version.sh"; [[ "$S36_RC" -eq 0 && "$S36_OUT" == "$PLUGIN_VERSION" ]] || F62_BAD="$F62_BAD [with no tree named: $(s36_why)]"
  f85_run "$F6/no-gs" bash "$ROOT/scripts/plugin-version.sh" --name "$ROOT"; [[ "$S36_RC" -eq 0 && "$S36_OUT" == setlist-sdd ]] || F62_BAD="$F62_BAD [the name with no grep, sed or head: $(s36_why)]"
  mkdir -p "$F6/bad/.claude-plugin"
  for F62_T in 'v2.1.0' '2.1' '2.1.0 beta' '1.2.x'; do
    printf '{\n  "name": "x",\n  "version": "%s"\n}\n' "$F62_T" > "$F6/bad/.claude-plugin/plugin.json"
    f85_run "$F6/all" bash "$ROOT/scripts/plugin-version.sh" "$F6/bad"; f64_rc 1; f64_has "[ST-VERSION-UNREADABLE]" "declares an unreadable version" "reinstall"
  done
  printf '{\n  "name": "x"\n}\n' > "$F6/bad/.claude-plugin/plugin.json"; f85_run "$F6/all" bash "$ROOT/scripts/plugin-version.sh" "$F6/bad"; f64_rc 1; f64_has "declares no version field"
  for F62_T in 2.1.0 2.1.0-rc.1 2.1.0+b7; do
    printf '{\r\n  "name": "x",\r\n  "version" : "%s",\r\n  "z": 1\r\n}' "$F62_T" > "$F6/bad/.claude-plugin/plugin.json"
    f85_run "$F6/all" bash "$ROOT/scripts/plugin-version.sh" "$F6/bad"; [[ "$S36_RC" -eq 0 && "$S36_OUT" == "$F62_T" ]] || F62_BAD="$F62_BAD [$F62_T: $(s36_why)]"
  done
  # Catches: a recorded version whose suffix holds a line break refused, which stops the upgrade that reads it.
  f85_run "$F6/no-gs" bash "$ROOT/scripts/plugin-version.sh" --compare 2.1.0 $'2.0.0+a\nb'; [[ "$S36_RC" -eq 0 && "$S36_OUT" == newer ]] || F62_BAD="$F62_BAD [a line break in a suffix: $(s36_why)]"
  s36_verdict "0285 tools a: with no grep, sed or head the plugin's version is still read, and a manifest with none or a bad one is still refused" "$F62_BAD"
  # Catches: a part reader stopped by a tool, answered by the stamp as awk (F8).
  F62_BAD=""; f85_path "$F6/no-tr" tr; s36_seed "$F6/r"; mkdir -p "$F6/r/tests"; printf 't = 1\n' > "$F6/r/tests/t.py"; s36_commit "$F6/r" t
  f85_run "$F6/no-tr" bash "$ROOT/scripts/part.sh" 8c; f64_rc 1; f64_has "[ST-TOOL-MISSING] tr is missing or failed" "Next: run echo A | tr A a"; f64_not "awk"
  printf "${S36_ANS}mode=retrofit\nprofile=full\ntrunk=main\n" > "$F6/r.answers"
  f85_run "$F6/no-tr" bash "$ROOT/scripts/stamp.sh" "$F6/r.answers" "$F6/r"; f64_rc 1; f64_has "[ST-TOOL-MISSING] tr is missing or failed" "specs/TEMPLATE.md could not be taken out"; f64_not "echo x | awk 1"
  [[ ! -e "$F6/r/specs/TEMPLATE.md" ]] || F62_BAD="$F62_BAD [a template was left]"
  f85_run "$F6/all" bash "$ROOT/scripts/stamp.sh" "$F6/r.answers" "$F6/r"; f64_rc 0; [[ -s "$F6/r/specs/TEMPLATE.md" ]] || F62_BAD="$F62_BAD [the run again wrote no template]"
  s36_verdict "0285 tools b: with no tr the part reader and the stamp name tr and not awk, no template is left, and the run again finishes" "$F62_BAD"
else skip "0285 tools: a PATH with a tool left out (this host makes no links)" 2; fi
fi; shard_region_end
# <<< SHARD-END missing-tools-0285
