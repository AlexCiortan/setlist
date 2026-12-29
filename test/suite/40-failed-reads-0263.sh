# shellcheck shell=bash
# Shard 40: a read that fails must not pass (spec 0263). Sourced by test/run-tests.sh.
#
# =============================================================================
# EACH CASE MAKES ONE READ FAIL, END EMPTY OR STOP SHORT, and asks that the script refuse, name it, or keep what it
# could not judge. The read is named by the arguments of the tool call, never by its number, so a call added before
# it moves nothing. The s36_* helpers of shard 36 and the f62_* helpers of shard 39 are read here. A shim stands
# first on the PATH of the one command under test and nowhere else.
# =============================================================================

f63_shim() { # f63_shim <dir> <tool> <fail|two|empty|first|again|once> <text>...: <dir>/<tool> goes wrong where its arguments hold a text (~~ stands for anything between)
  local d="$1" t="$2" m="$3" p="" x q r; shift 3; mkdir -p "$d"; r="$(command -v "$t")"
  for x in "$@"; do
    q="*"; while [[ "$x" == *"~~"* ]]; do q="$q$(printf '%q' "${x%%~~*}")*"; x="${x#*~~}"; done
    p="${p:+$p|}$q$(printf '%q' "$x")*"
  done
  { printf '#!/bin/bash\ncase "$*" in %s)\n: > %q\n' "$p" "$d/$t.hit"
    case "$m" in
      fail) printf 'exit 5' ;;
      two) printf 'exit 2' ;;
      empty) printf 'exit 0' ;;
      first) printf '%q "$@" | head -n 1; exit 0' "$r" ;;
      once) printf 'if [ ! -e %q ]; then : > %q; exit 5; fi' "$d/$t.seen" "$d/$t.seen" ;;
      again) printf 'if [ -e %q ]; then exit 5; fi; : > %q' "$d/$t.seen" "$d/$t.seen" ;;
    esac
    printf ' ;;\nesac\nexec %q "$@"\n' "$r"; } > "$d/$t"; chmod +x "$d/$t"
}
f63_run() { # f63_run <shim dir or -> <dfl|ign> <command...> -> S36_RC, S36_OUT; ign runs it with the pipe signal ignored, as some hosts do
  local s="$1" p="$2"; shift 2; S36_RC=0
  S36_OUT="$( [[ "$s" == - ]] || PATH="$s:$PATH"; [[ "$p" == dfl ]] || trap '' PIPE; s36_env "$@" 2>&1 )" || S36_RC=$?
}
f63_hook() { # f63_hook <instance> <hook> <shim dir or -> [dfl|ign] [stdin]
  f63_run "$3" "${4:-dfl}" bash -c 'cd "$1" && printf "%s" "$3" | bash ".githooks/$2" origin "$1.git"' _ "$1" "$2" "${5:+$5$'\n'}"
}
f63_line() { printf 'refs/heads/main %s refs/heads/main %s' "$(git -C "$1" rev-parse main)" "$2"; } # f63_line <instance> <old id>: the line git gives pre-push
f63_want() { # f63_want <label> <rc> [text wanted...]: adds what is wrong to F62_BAD
  local l="$1" w="$2" t; shift 2
  [[ "$S36_RC" -eq "$w" ]] || F62_BAD="$F62_BAD [$l: wanted rc $w, $(s36_why)]"
  for t in "$@"; do [[ "$S36_OUT" == *"$t"* ]] || F62_BAD="$F62_BAD [$l: missing: $t; $(s36_why)]"; done
}
f63_hit() { [[ -e "$2/$3.hit" ]] || F62_BAD="$F62_BAD [$1: the $3 fault met no call]"; } # f63_hit <label> <shim dir> <tool>: a fault that meets no call proves nothing
f63_fc() { # f63_fc <instance> <branch> <shim dir or -> -> S36_RC, S36_TOK, S36_ERR
  if [[ "$3" == - ]]; then s36_fc "$1" "$2"; else PATH="$3:$PATH" s36_fc "$1" "$2"; fi
}
f63_unread() { # f63_unread <label> <code>: the check stopped, gave no verdict and named the code
  [[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"[$2]"* ]] || F62_BAD="$F62_BAD [$1: $(s36_fwhy)]"
}

# >>> SHARD-BEGIN read-check-0263 tier=push cost=14
if shard_region read-check-0263; then
printf '\n== a read that fails: the forge check (spec 0263) ==\n'
F6="$WORK/f63c"; mkdir -p "$F6"; F62_I="$F6/i"; s36_full "$F62_I" 'profile=full\ntrunk=main\n'
mkdir -p "$F62_I/docs"; printf 'k\n' > "$F62_I/docs/keep.md"; s36_commit "$F62_I" docs
git -C "$F62_I" branch dev; F62_B="$(git -C "$F62_I" rev-parse main)"
s36_branch "$F62_I" key; printf 'aws_key = "%s"\n' "$F62_KEY" > "$F62_I/docs/k.txt"; s36_commit "$F62_I" key
s36_branch "$F62_I" redirect; f62_cfg "$F62_I" '.trunk = "dev"'; printf 'def f(): pass\n' > "$F62_I/src/new.py"; s36_commit "$F62_I" redirect
s36_branch "$F62_I" excluded; f62_cfg "$F62_I" '.scan_exclusions = ["docs/k.txt"]'; printf 'aws_key = "%s"\n' "$F62_KEY" > "$F62_I/docs/k.txt"; s36_commit "$F62_I" excluded
F62_BAD=""
for F62_T in fail empty; do
  f63_shim "$F6/ref-$F62_T" git "$F62_T" "--symbolic-full-name --verify"; f63_fc "$F62_I" key "$F6/ref-$F62_T"; f63_unread "$F62_T" FC-REF-UNRESOLVED
done
git -C "$F62_I" update-ref refs/remotes/origin/main main; f63_shim "$F6/ref-again" git again "--symbolic-full-name --verify --quiet refs/remotes/origin/main"
f63_fc "$F62_I" key "$F6/ref-again"; f63_unread "the second time" FC-REF-UNRESOLVED; git -C "$F62_I" update-ref -d refs/remotes/origin/main
s36_verdict "0263 check a: a git that cannot say which branch a pull request is onto stops the check, and a key is not passed as another trunk's" "$F62_BAD"
F62_BAD=""
for F62_T in fail empty; do
  f63_shim "$F6/cfg-$F62_T" git "$F62_T" "cat-file -e $F62_B:.claude/sdd.json" "$F62_B -- .claude/sdd.json"; f63_fc "$F62_I" redirect "$F6/cfg-$F62_T"; f63_unread "$F62_T" FC-APPROVAL-BLOCK-UNREAD
done
s36_verdict "0263 check b: a base config git cannot read is not a base without one, so the head does not choose the rules" "$F62_BAD"
F62_BAD=""
for F62_T in fail empty; do
  f63_shim "$F6/rules-$F62_T" jq "$F62_T" "--slurpfile b"; f63_fc "$F62_I" excluded "$F6/rules-$F62_T"; f63_unread "$F62_T" FC-APPROVAL-BLOCK-UNREAD
done
s36_verdict "0263 check c: scan keys of the base that jq cannot compare stop the check, and an exclusion of the pull request's own is not taken" "$F62_BAD"
F62_BAD=""; git -C "$F62_I" checkout -q main; f62_gate "$F62_I" 'test ! -e docs/bad'; s36_commit "$F62_I" gate
s36_branch "$F62_I" loosened; f62_gate "$F62_I" true; : > "$F62_I/docs/bad"; s36_commit "$F62_I" loosened
for F62_T in fail empty; do
  f63_shim "$F6/gate-$F62_T" jq "$F62_T" "--arg t push~~base-sdd.json"; f63_fc "$F62_I" loosened "$F6/gate-$F62_T"; f63_unread "$F62_T" FC-APPROVAL-BLOCK-UNREAD
done
s36_verdict "0263 check d: a push gate of the base that jq cannot read stops the check, and the loosened one is not run in its place" "$F62_BAD"
F62_BAD=""; git -C "$F62_I" checkout -q main; f62_gate "$F62_I" 'mkdir -p ro/in && : > ro/in/f && chmod 555 ro/in ro'; s36_commit "$F62_I" ro
s36_branch "$F62_I" plain; printf 'n\n' > "$F62_I/docs/n.md"; s36_commit "$F62_I" plain; mkdir -p "$F6/tmp"
F62_T="${TMPDIR:-}"; export TMPDIR="$F6/tmp"; f63_fc "$F62_I" plain -; if [[ -n "$F62_T" ]]; then export TMPDIR="$F62_T"; else unset TMPDIR; fi
[[ "$S36_RC" -eq 0 && -z "$(ls -A "$F6/tmp")" ]] || F62_BAD="[left: $(ls -A "$F6/tmp" | tr '\n' ' '); $(s36_fwhy)]"; chmod -R u+w "$F6/tmp"
s36_verdict "0263 check e: a gate that leaves a directory no one may write leaves no scratch copy behind" "$F62_BAD"
F62_BAD=""; f63_shim "$F6/merge" git empty "merge --no-ff --no-commit"; f63_fc "$F62_I" plain "$F6/merge"; f63_unread merge FC-SCRATCH-FAILED
s36_verdict "0263 check f: a merge git reports and did not make stops the check, and the base is not judged in its place" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END read-check-0263

# >>> SHARD-BEGIN read-hooks-0263 tier=slow cost=41
if shard_region read-hooks-0263; then
printf '\n== a read that fails: the hooks and the audit (spec 0263) ==\n'
F6="$WORK/f63h"; mkdir -p "$F6"; F62_I="$F6/i"; s36_full "$F62_I" 'profile=full\ntrunk=main\n'
F62_B="$(git -C "$F62_I" rev-parse main)"; git init -q --bare "$F62_I.git"
f63_copy() { F62_D="$F6/$1"; cp -R "$F62_I" "$F62_D"; git init -q --bare "$F62_D.git"; } # f63_copy <name> -> F62_D, a copy with a remote of its own
F62_E="$(printf '\342\200\224')"
f63_copy key; printf 'aws_key = "%s"\n' "$F62_KEY" > "$F62_D/docs/k.txt"; git -C "$F62_D" add -A; F62_BAD=""
for F62_T in fail empty; do f63_shim "$F6/awk-$F62_T" awk "$F62_T" inhunk
  for F62_P in dfl ign; do f63_hook "$F62_D" pre-commit "$F6/awk-$F62_T" "$F62_P"; f63_want "$F62_T $F62_P" 1 "[SLH-SCAN-FILTER-FAILED]" "Next: "; done
done
s36_verdict "0263 hooks a: an awk that fails or prints nothing has not read the change, and the key is refused, pipe signal ignored or not" "$F62_BAD"
F62_BAD=""; f63_shim "$F6/grep" grep two "-e A3T"; f63_hook "$F62_D" pre-commit "$F6/grep"; f63_want secret 1 "[SLH-SCAN-FILTER-FAILED]"
f63_copy dash; f62_cfg "$F62_D" '.scans = {emdash: true}'; s36_commit "$F62_D" on; printf 'a %s b\n' "$F62_E" > "$F62_D/docs/e.md"; git -C "$F62_D" add -A
f63_hook "$F62_D" pre-commit -; f63_want "the dash read" 1 "[SLH-EMDASH]"
f63_shim "$F6/grepd" grep two "$F62_E"; f63_hook "$F62_D" pre-commit "$F6/grepd"; f63_want dash 1 "[SLH-SCAN-FILTER-FAILED]"
s36_verdict "0263 hooks b: a grep that ends above 1 is not a grep that found nothing, for a key and for a dash" "$F62_BAD"
# THE END MARK AGAINST CONTENT: a line that reads as the mark is content, whole or cut short
f63_copy mark; printf '@end@\naws_key = "%s"\n' "$F62_KEY" > "$F62_D/docs/m.txt"; git -C "$F62_D" add -A; F62_BAD=""
f63_shim "$F6/cut" awk first inhunk; f63_hook "$F62_D" pre-commit "$F6/cut"; f63_want "cut at the mark" 1 "[SLH-SCAN-FILTER-FAILED]"
printf 'x@end@\naws_key = "%s"\n' "$F62_KEY" > "$F62_D/docs/m.txt"; git -C "$F62_D" add -A; f63_hook "$F62_D" pre-commit "$F6/cut"; f63_want "cut after the mark" 1 "[SLH-SCAN-FILTER-FAILED]"
printf 'a\n@end@' > "$F62_D/docs/m.txt"; printf '@end@z\n' > "$F62_D/docs/@end@"; git -C "$F62_D" add -A; f63_hook "$F62_D" pre-commit -; f63_want "an ordinary change" 0
[[ "$S36_OUT" != *"[SLH-"* ]] || F62_BAD="$F62_BAD [an ordinary change: $(s36_why)]"
s36_verdict "0263 hooks c: a line equal to the end mark or ending in it is never taken for it, and a file of such lines and such a name commits" "$F62_BAD"
f63_copy gate; f62_cfg "$F62_D" '.scaffolded = true | .gates = {commit: "false", close: "", push: "false"}'; printf 'n\n' > "$F62_D/docs/n.md"; git -C "$F62_D" add -A; F62_BAD=""
for F62_T in fail empty; do f63_shim "$F6/jg-$F62_T" jq "$F62_T" "--arg t commit"; f63_hook "$F62_D" pre-commit "$F6/jg-$F62_T"; f63_want "$F62_T" 1 "[SLH-UNREADABLE-CONFIG]" "Next: "; done
f62_cfg "$F62_D" '.scaffolded = false | del(.gates)'; git -C "$F62_D" add -A; f63_hook "$F62_D" pre-commit -; f63_want "no gate declared" 0
s36_verdict "0263 hooks d: a commit gate jq cannot read is refused and not taken as none declared, and a project that declares none commits" "$F62_BAD"
f63_copy range; printf 'aws_key = "%s"\n' "$F62_KEY" > "$F62_D/docs/k.txt"; s36_commit "$F62_D" key; F62_C="$(git -C "$F62_D" rev-parse main)"; F62_BAD=""
f63_shim "$F6/revs" git empty "rev-list $F62_C" "rev-list $F62_B" "rev-list ^" "rev-list --"; f63_hook "$F62_D" pre-push "$F6/revs" dfl "$(f63_line "$F62_D" "$F62_B")"; f63_want "the range" 1 "[SLH-SCAN-UNREADABLE-RANGE]"
f63_shim "$F6/show" git empty "--unified=0 --cc"; f63_hook "$F62_D" pre-push "$F6/show" dfl "$(f63_line "$F62_D" "$F62_B")"; f63_want "one commit" 1 "[SLH-SCAN-FILTER-FAILED]"
f63_hook "$F62_D" pre-push - dfl "$(f63_line "$F62_D" "$F62_C")"; f63_want "a push of nothing new" 0
s36_verdict "0263 hooks e: a range or a commit git printed nothing for is not a push with nothing to scan, and a push of nothing new passes" "$F62_BAD"
f63_copy bin; printf '*.dat -diff\n' > "$F62_D/.gitattributes"; s36_commit "$F62_D" at; printf 'aws_key = "%s"\n' "$F62_KEY" > "$F62_D/docs/k.dat"; git -C "$F62_D" add -A; F62_BAD=""
f63_shim "$F6/num" git empty "--numstat"; f63_hook "$F62_D" pre-commit "$F6/num"; f63_want "the listing" 1 "[SLH-AUDIT-GIT-FAILED]"
f63_shim "$F6/text" git empty "diff --cached --text~~docs/k.dat"; f63_hook "$F62_D" pre-commit "$F6/text"; f63_want "its text" 1 "[SLH-AUDIT-GIT-FAILED]"
git -C "$F62_D" reset -q --hard; git -C "$F62_D" commit -q --allow-empty -m none >/dev/null 2>&1; f63_hook "$F62_D" pre-commit -; f63_want "an empty commit" 0
s36_verdict "0263 hooks f: a file an attribute hides is read or refused, and a commit of nothing passes" "$F62_BAD"
f63_copy direct; printf 'y = 2\n' >> "$F62_D/src/app.py"; mkdir -p "$F62_D/src"; s36_commit "$F62_D" direct; F62_BAD=""
f63_run - dfl bash "$F62_D/.claude/hooks/trunk-audit.sh" "$F62_D"; [[ "$S36_RC" -eq 1 ]] || F62_BAD="[the clean audit: $(s36_why)]"
f63_shim "$F6/chg" git empty "diff --ignore-submodules=none" "diff-tree"; f63_run "$F6/chg" dfl bash "$F62_D/.claude/hooks/trunk-audit.sh" "$F62_D"
[[ "$S36_RC" -ne 0 && "$S36_OUT" == *"[SLH-AUDIT-GIT-FAILED]"* ]] || F62_BAD="$F62_BAD [$(s36_why)]"
s36_verdict "0263 hooks g: the paths a commit changed, printed as nothing, are a read that failed and not a commit that changed nothing" "$F62_BAD"
f63_copy att; f62_cfg "$F62_D" '.attestation = {required: true, custody: "signer", verify_with: ".claude/approvers.pub"}'; printf 'a@example.invalid ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGJhZGJhZGJhZGJhZGJhZGJhZGJhZGJhZGJhZGJhZGJh\n' > "$F62_D/.claude/approvers.pub"
git -C "$F62_D" rm -q --cached --ignore-unmatch .claude/status.json; [[ ! -f "$F62_D/.claude/status.json" ]] || mv "$F62_D/.claude/status.json" "$F6/status.was"
printf '# Spec 0002 - other\n\nStatus: ACTIVE\n\n## Goal\nOther.\n\n## Closing report\n- pending\n' > "$F62_D/specs/0002-other.md"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0002 | Other | ACTIVE | wip |\n' > "$F62_D/specs/STATUS.md"; s36_commit "$F62_D" spec; F62_C="$(git -C "$F62_D" rev-parse main)"
printf 'z = 1\n' > "$F62_D/src/z.py"; git -C "$F62_D" add -A; F62_BAD=""
f63_hook "$F62_D" pre-commit -; f63_want "the clean refusal" 1 "[SLH-ATTEST"
f63_shim "$F6/roles" jq empty "flatten"; f63_hook "$F62_D" pre-commit "$F6/roles"; f63_want "the roles" 1 "[SLH-UNREADABLE-CONFIG]"; f63_hit "the roles" "$F6/roles" jq
# A PATH UNDER A ROLE IS READ WITH NO PROCESS (leg 1 of 2.21.0, F6): the awk on ENVIRON["SLH_ROLE"] this case once
# failed left the hooks, and slh_role_in reads the staged list in the shell, so no tool fault can meet that read. The
# case asserts the program is gone and that the read answers with no command on the PATH.
! grep -rqF 'ENVIRON["SLH_ROLE"]' "$ROOT/templates" "$ROOT/scripts" || F62_BAD="$F62_BAD [a shipped file holds ENVIRON[\"SLH_ROLE\"] again: aim a shim at that call]"
mkdir -p "$F6/nopath"; f63_run - dfl bash -c '. "$1"; PATH="$2"; slh_role_in "$3" src && ! slh_role_in "$3" sr && ! slh_role_in docs/n.md src && echo in' _ "$F62_D/.githooks/setlist-hook-lib.sh" "$F6/nopath" $'docs/n.md\nsrc/z.py'
[[ "$S36_RC" -eq 0 && "$S36_OUT" == in ]] || F62_BAD="$F62_BAD [a path under a role, read with no command on the PATH: $(s36_why)]"
f63_shim "$F6/live" awk empty "incmt~~PARA"; f63_hook "$F62_D" pre-commit "$F6/live"; f63_want "the live text" 1 "[SLH-NO-TOOLCHAIN]"; f63_hit "the live text" "$F6/live" awk
f63_shim "$F6/act" awk empty 'toupper(st)'; f63_hook "$F62_D" pre-commit "$F6/act"; f63_want "the active specs" 1 "[SLH-NO-TOOLCHAIN]"; f63_hit "the active specs" "$F6/act" awk
f63_shim "$F6/there" git empty "ls-files --cached -z -- specs/STATUS.md" "ls-files --error-unmatch --cached -z -- specs/STATUS.md"; f63_hook "$F62_D" pre-commit "$F6/there"; f63_want "the inventory" 1 "[SLH-AUDIT-GIT-FAILED]"; f63_hit "the inventory" "$F6/there" git
f62_cfg "$F62_D" '.roles = {box: "box", src: "src"}'; git -C "$F62_D" add .claude/sdd.json; f63_shim "$F6/cutroles" jq first "flatten"; f63_hook "$F62_D" pre-commit "$F6/cutroles"; f63_want "the roles cut short" 1 "[SLH-UNREADABLE-CONFIG]"; f63_hit "the roles cut short" "$F6/cutroles" jq
f62_cfg "$F62_D" '.roles = {src: "src", tests: "tests"}'; git -C "$F62_D" add .claude/sdd.json
s36_verdict "0263 hooks h: a role list, an active spec or an inventory that was not read never asks for no approval" "$F62_BAD"
git -C "$F62_D" checkout -q -b spec/0002-other; s36_commit "$F62_D" z; F62_BAD=""; F62_T="refs/heads/spec/0002-other $(git -C "$F62_D" rev-parse HEAD) refs/heads/spec/0002-other 0000000000000000000000000000000000000000"
git -C "$F62_D" -c core.hooksPath=/dev/null push -q "$F62_D.git" main 2>/dev/null; git -C "$F62_D" remote add origin "$F62_D.git"; git -C "$F62_D" fetch -q origin
f63_shim "$F6/rolesf" jq fail "flatten"; f63_hook "$F62_D" pre-push "$F6/rolesf" dfl "$F62_T"; f63_want "the push" 1 "[SLH-UNREADABLE-CONFIG]"
s36_verdict "0263 hooks i: a refusal printed while a push is read refuses the push" "$F62_BAD"
f63_copy chain; mkdir -p "$F62_D/.myhooks"; for F62_T in pre-commit pre-push; do printf '#!/bin/sh\necho "my own guard: refusing"\nexit 1\n' > "$F62_D/.myhooks/$F62_T"; chmod +x "$F62_D/.myhooks/$F62_T"; done
f62_cfg "$F62_D" '.hooks_chain = ".myhooks"'; s36_commit "$F62_D" chain; F62_C="$(git -C "$F62_D" rev-parse main)"; printf 'n\n' > "$F62_D/docs/n.md"; git -C "$F62_D" add -A; F62_BAD=""
f63_shim "$F6/probe" grep two hooks_chain; f63_hook "$F62_D" pre-commit "$F6/probe"; f63_want "the probe" 1 "my own guard: refusing"
f63_shim "$F6/probe2" grep two hooks_chain; f63_shim "$F6/probe2" jq fail 'has("hooks_chain")'; f63_hook "$F62_D" pre-commit "$F6/probe2"; f63_want "the record unread too" 0 "[SLH-CHAIN-UNREACHABLE]"
f63_shim "$F6/top" git again "rev-parse --show-toplevel"; f63_hook "$F62_D" pre-push "$F6/top" dfl "$(f63_line "$F62_D" "$F62_C")"; f63_want "the top at the exit" 1 "my own guard: refusing"
s36_verdict "0263 hooks j: a probe of the chained layer that fails runs the hook it was asked about, and where the record cannot be read either the commit goes in with the line" "$F62_BAD"
f63_copy merge; git -C "$F62_D" checkout -q -b feat; printf 'z = 1\n' > "$F62_D/src/z.py"; s36_commit "$F62_D" feat; git -C "$F62_D" checkout -q main; printf 'o\n' > "$F62_D/docs/o.md"; s36_commit "$F62_D" o
git -C "$F62_D" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit feat >/dev/null 2>&1; F62_BAD=""
f63_hook "$F62_D" pre-commit -; f63_want "the clean refusal" 1
for F62_T in fail empty; do f63_shim "$F6/gd-$F62_T" git "$F62_T" "--absolute-git-dir"; f63_hook "$F62_D" pre-commit "$F6/gd-$F62_T"; f63_want "$F62_T" 1 "[SLH-AUDIT-GIT-FAILED]"; done
s36_verdict "0263 hooks k: a commit that may be completing a merge is refused where git cannot say so" "$F62_BAD"
f63_copy gone; git -C "$F62_D" rm -q .claude/sdd.json; s36_commit "$F62_D" gone; F62_BAD=""
f63_hook "$F62_D" pre-push - dfl "$(f63_line "$F62_D" "$F62_B")"; [[ "$S36_RC" -ne 0 ]] || F62_BAD="[the clean refusal: $(s36_why)]"
for F62_T in fail empty; do f63_shim "$F6/gone-$F62_T" git "$F62_T" "cat-file -e $F62_B:.claude/sdd.json" "ls-tree --name-only $F62_B"; f63_hook "$F62_D" pre-push "$F6/gone-$F62_T" dfl "$(f63_line "$F62_D" "$F62_B")"
  [[ "$S36_RC" -ne 0 && "$S36_OUT" == *"[SLH-"* ]] || [[ "$F62_T" == empty && "$S36_RC" -ne 0 ]] || F62_BAD="$F62_BAD [$F62_T: $(s36_why)]"; done
s36_verdict "0263 hooks l: a push that removes the config is refused where git cannot say the branch carried one" "$F62_BAD"
f63_copy many; F62_C="$(git -C "$F62_D" rev-parse main)"; for ((F62_N = 0; F62_N < 4000; F62_N++)); do printf 'create refs/heads/zz-a-branch-name-long-enough-%05d %s\n' "$F62_N" "$F62_C"; done | git -C "$F62_D" update-ref --stdin
printf 'n\n' > "$F62_D/docs/n.md"; git -C "$F62_D" add -A; F62_BAD=""
for F62_T in 1 2 3; do f63_hook "$F62_D" pre-commit - ign; f63_want "run $F62_T" 0; [[ "$S36_OUT" != *[Bb]roken* && "$S36_OUT" != *"write error"* ]] || F62_BAD="$F62_BAD [run $F62_T: $(s36_why)]"; done
s36_verdict "0263 hooks m: four thousand branches with the pipe signal ignored print no writer error" "$F62_BAD"
F62_BAD="$(bash -c 'set -euo pipefail; . "$1"; slh_git_z "$2" rev-parse --verify no-such-name || [[ "$SLH_Z_RC" == 128 ]] || echo "[status $SLH_Z_RC: $SLH_Z_WHY]"' _ "$F62_D/.githooks/setlist-hook-lib.sh" "$F62_D" 2>&1)"
s36_verdict "0263 hooks n: the status of a git that failed is the one it ended with, under errexit as well" "$F62_BAD"
# WHAT A FINISHED READ SAYS WHEN IT IS EMPTY, OR HAS AN ID BEFORE ITS FIRST RECORD: shapes the first cut of these readers refused or passed wrongly
f63_copy first; printf '*.dat -diff\n' > "$F62_D/.gitattributes"; s36_commit "$F62_D" at; F62_C="$(git -C "$F62_D" rev-parse main)"; printf 'aws_key = "%s"\n' "$F62_KEY" > "$F62_D/docs/a.dat"; s36_commit "$F62_D" key
F62_BAD=""; f63_hook "$F62_D" pre-push - dfl "$(f63_line "$F62_D" "$F62_C")"; f63_want "a hidden file alone in its commit" 1 "[SLH-SECRET]"
f63_copy sub; git -C "$F62_D" update-index --add --cacheinfo "160000,$F62_B,vend"; git -C "$F62_D" -c core.hooksPath=/dev/null commit -qm vend; git -C "$F62_D" config diff.ignoreSubmodules all
git -C "$F62_D" update-index --cacheinfo "160000,$(git -C "$F62_D" rev-parse main),vend"; f63_hook "$F62_D" pre-commit -; f63_want "a moved submodule that is set to be ignored" 0
s36_verdict "0263 hooks o: a hidden file alone in a pushed commit is read, and a moved submodule set to be ignored commits" "$F62_BAD"
f63_copy linked; ln -s ../docs "$F62_D/docs/diagrams" 2>/dev/null; s36_commit "$F62_D" link; printf 'not json\n' > "$F62_D/.claude/sdd.json"; s36_commit "$F62_D" badcfg
F62_BAD="$(bash -c '. "$1"; for r in "$3~1" "$3"; do st=0; slh_diagram_switch_on "$2" "$r" || st=$?; [[ "$st" -eq 1 ]] || echo "[$r: switch $st]"; done' _ "$F62_I/.githooks/setlist-hook-lib.sh" "$F62_D" "$(git -C "$F62_D" rev-parse main)" 2>&1)"
s36_verdict "0263 hooks p: a link where the diagrams would stand, and a config that is no JSON, arm nothing and are no failed read" "$F62_BAD"
f63_copy fold; f62_cfg "$F62_D" '.trunk = "Main"'; s36_commit "$F62_D" Main; git -C "$F62_D" checkout -q -b feat; printf 'z = 1\n' > "$F62_D/src/z.py"; s36_commit "$F62_D" feat; git -C "$F62_D" checkout -q main; printf 'o\n' > "$F62_D/docs/o.md"; s36_commit "$F62_D" o
git -C "$F62_D" -c core.hooksPath=/dev/null merge -q --no-ff --no-commit feat >/dev/null 2>&1; F62_BAD=""; f63_hook "$F62_D" pre-merge-commit -; f63_want "the clean refusal" 1
# On a disk that does not fold case Main is no branch beside main, and the hook refuses that before it compares the two
F62_C=SLH-NO-TOOLCHAIN; [[ -e "$F62_D/.GIT" ]] || F62_C=SLH-TRUNK-NOT-A-BRANCH
for F62_T in fail empty; do f63_shim "$F6/br-$F62_T" awk "$F62_T" SLH_BRANCH; f63_hook "$F62_D" pre-merge-commit "$F6/br-$F62_T"; f63_want "$F62_T" 1 "[$F62_C]"; done
f63_shim "$F6/touch" grep two "^docs/diagrams/"; f63_run "$F6/touch" dfl bash -c '. "$1"; slh_diagram_touched "$2" HEAD HEAD "docs/diagrams/a.md"' _ "$F62_I/.githooks/setlist-hook-lib.sh" "$F62_D"; [[ "$S36_OUT" == docs/diagrams/a.md ]] || F62_BAD="$F62_BAD [a diagram that moved: $(s36_why)]"
mkdir -p "$F62_D/steering"; for F62_T in A B; do printf '# s\n\n```mermaid\nflowchart LR\n  %s --> C\n```\n' "$F62_T" > "$F62_D/steering/structure.md"; git -C "$F62_D" add -A; git -C "$F62_D" -c core.hooksPath=/dev/null commit -qm "$F62_T"; done
for F62_T in - "$F6/mer"; do [[ "$F62_T" == - ]] || f63_shim "$F62_T" awk fail mermaid; f63_run "$F62_T" dfl bash -c '. "$1"; slh_diagram_touched "$2" HEAD~1 HEAD "steering/structure.md"' _ "$F62_I/.githooks/setlist-hook-lib.sh" "$F62_D"
  if [[ "$F62_T" == - ]]; then [[ "$S36_RC" -eq 0 && "$S36_OUT" == steering/structure.md ]]; else [[ "$S36_RC" -eq 2 ]]; fi || F62_BAD="$F62_BAD [the drawing of structure.md, shim $F62_T: $(s36_why)]"; done
s36_verdict "0263 hooks q: a trunk whose case could not be compared is not another branch, and a diagram that moved is told without a tool" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END read-hooks-0263

# >>> SHARD-BEGIN read-stamp-0263 tier=slow cost=58
if shard_region read-stamp-0263; then
printf '\n== a read that fails: the stamp (spec 0263) ==\n'
F6="$WORK/f63s"; mkdir -p "$F6"
f63_seed() { F62_D="$F6/$1"; s36_seed "$F62_D"; mkdir -p "$F62_D/tests"; printf 't = 1\n' > "$F62_D/tests/t.py"; s36_commit "$F62_D" t; } # f63_seed <name> -> F62_D
f63_stamp() { # f63_stamp <shim dir or -> <answers>
  if [[ "$1" == - ]]; then s36_stamp "$F62_D" "$2"; else PATH="$1:$PATH" s36_stamp "$F62_D" "$2"; fi
}
f63_codes() { printf '%s\n' "$S36_OUT" | grep -oE '\[ST-[A-Z-]+\]' | sort | uniq -c | awk '{ printf "%s%s ", $2, $1 }'; } # every code of the output with its count
F62_A="${S36_ANS}mode=retrofit\nprofile=full\ntrunk=main\n"; F62_BAD=""
for F62_T in fail empty; do f63_seed "tmpl-$F62_T"; f63_shim "$F6/ext-$F62_T" awk "$F62_T" 'infence = !infence'; f63_stamp "$F6/ext-$F62_T" "$F62_A"; f63_want "$F62_T" 1 "[ST-EDITION-UNREADABLE]" "Next: "
  [[ ! -e "$F62_D/specs/TEMPLATE.md" ]] || F62_BAD="$F62_BAD [$F62_T: a template was left]"
  f63_stamp - "$F62_A"; f63_want "$F62_T, again" 0; [[ -s "$F62_D/specs/TEMPLATE.md" ]] || F62_BAD="$F62_BAD [$F62_T, again: no template]"; done
s36_verdict "0263 stamp a: a spec template that could not be taken out of the edition is refused and not left empty, and the next run writes it" "$F62_BAD"
f63_seed forge; f63_shim "$F6/ans" grep fail '^profile='; f63_stamp "$F6/ans" 'profile=forge\ntrunk=main\n'; F62_BAD=""
[[ ! -e "$F62_D/.githooks/pre-commit" && ! -e "$F62_D/CLAUDE.md" ]] || F62_BAD="[the full set was written: $(s36_why)]"
f63_seed tpl; f63_shim "$F6/if" grep two '{{IF:'; f63_stamp "$F6/if" "$F62_A"; f63_want "a template" 1 "[ST-TOOL-MISSING]"
F62_N="$(cd "$F62_D" && find . -path ./.git -prune -o -type f -size 0 -print | head -n 3)"; [[ -z "$F62_N" ]] || F62_BAD="$F62_BAD [left empty: $F62_N]"
s36_verdict "0263 stamp b: an answer is read without a tool that can fail, and a template a grep could not filter is not written empty" "$F62_BAD"
# THE WAY OUT SAYS WHAT STOPPED IT: one code for a refusal, the tool's for a tool, the write's for a write, the signal's name for a signal
F62_BAD=""; f63_seed code; f63_stamp - "${S36_ANS}mode=retrofit\nprofile=sideways\ntrunk=main\n"; [[ "$S36_RC" -eq 1 && "$(f63_codes)" == "[ST-ANSWER-INVALID]1 " ]] || F62_BAD="[a refusal: $(f63_codes)$(s36_why)]"
f63_seed write; f63_shim "$F6/mk" mkdir again "-p~~/write/specs"; f63_stamp "$F6/mk" "$F62_A"; [[ "$S36_RC" -ne 0 && "$(f63_codes)" == "[ST-WRITE-FAILED]1 " ]] || F62_BAD="$F62_BAD [a write: $(f63_codes)$(s36_why)]"
f63_seed tool; f63_shim "$F6/date" date fail ""; f63_stamp "$F6/date" "$F62_A"; [[ "$S36_RC" -ne 0 && "$(f63_codes)" == "[ST-TOOL-MISSING]1 " ]] || F62_BAD="$F62_BAD [a tool: $(f63_codes)$(s36_why)]"
f63_seed sig; mkdir -p "$F6/kill"; printf '#!/bin/bash\ncase "$*" in *scope-hook*) kill -TERM "$PPID"; exec sleep 1 ;; esac\nexec %q "$@"\n' "$(command -v cp)" > "$F6/kill/cp"; chmod +x "$F6/kill/cp"
f63_stamp "$F6/kill" "$F62_A"; [[ "$S36_RC" -eq 143 && -z "$(f63_codes)" && "$S36_OUT" == *"stopped by the signal \"TERM\""* ]] || F62_BAD="$F62_BAD [a signal: $(f63_codes)$(s36_why)]"
s36_verdict "0263 stamp c: a stamp that stops names what stopped it once: a refusal, a write, a tool or a signal" "$F62_BAD"
F62_BAD=""; f63_seed dead; f63_shim "$F6/git0" git empty ""; f63_stamp "$F6/git0" "$F62_A"; f63_want "the add" 1 "[ST-TOOL-MISSING]" "git is missing or not working here"
[[ -z "$(git -C "$F62_D" status --porcelain)" ]] || F62_BAD="$F62_BAD [the add wrote]"
s36_verdict "0263 stamp d: a git that prints nothing is named before anything is written" "$F62_BAD"
F62_BAD=""; f63_seed short; mkdir -p "$F6/cp"; printf '#!/bin/bash\nfor a; do l="$a"; done\ncase "$l" in *scope-hook.sh*) [ -e "${0}.seen" ] || { : > "${0}.seen"; for a; do [ -f "$a" ] && { head -c 200 "$a" > "$l"; break; }; done; exit 1; } ;; esac\nexec %q "$@"\n' "$(command -v cp)" > "$F6/cp/cp"; chmod +x "$F6/cp/cp"
f63_stamp "$F6/cp" "$F62_A"; f63_want "cut short" 1 "[ST-WRITE-FAILED]"; [[ ! -e "$F62_D/.claude/hooks/scope-hook.sh" ]] || F62_BAD="$F62_BAD [a piece of the hook stands]"
[[ -z "$(s36_settings "$F62_D")" ]] || F62_BAD="$F62_BAD [a stopped stamp armed: $(s36_settings "$F62_D" | tr '\n' ' ')]"
F62_S="$F6/stopped"; cp -R "$F62_D" "$F62_S"
f63_stamp - "$F62_A"; f63_want again 0; cmp -s "$F62_D/.claude/hooks/scope-hook.sh" "$ROOT/scripts/scope-hook.sh" || cmp -s "$F62_D/.claude/hooks/scope-hook.sh" "$(find "$ROOT/templates" "$ROOT/scripts" -name scope-hook.sh | head -n 1)" || F62_BAD="$F62_BAD [the second run kept the piece]"
F62_N="$(jq -r '.files | keys[]' "$F62_D/.claude/stamp-record.json")"; f63_seed whole; f63_stamp - "$F62_A"; [[ "$F62_N" == "$(jq -r '.files | keys[]' "$F62_D/.claude/stamp-record.json")" ]] || F62_BAD="$F62_BAD [the record of a stopped and finished stamp names other files than a clean one]"
s36_verdict "0263 stamp e: a session hook arrives whole or not at all, and a stamp stopped and run again records what a clean one records" "$F62_BAD"
# THE RECORD OF A STOPPED STAMP: the refresh does not take it for a whole instance, and the remove takes out what it names
F62_BAD=""; F62_N="$(jq -r '.files | length' "$F62_S/.claude/stamp-record.json" 2>/dev/null)"; [[ "${F62_N:-0}" -gt 0 ]] || F62_BAD="[no record of the stop]"
s36_refresh "$F62_S"; [[ "$S36_RC" -ne 0 || "$S36_OUT" == *scope-hook* ]] || F62_BAD="$F62_BAD [the report reads it as whole: $(s36_why)]"
cp -R "$F62_S" "$F62_S.r"; s36_refresh "$F62_S.r" --apply; [[ "$S36_RC" -ne 0 || "$S36_OUT" == *scope-hook* ]] || F62_BAD="$F62_BAD [the refresh reads it as whole: $(s36_why)]"
printf 'mine\n' > "$F62_S/.claude/mine.md"; F62_O="$(git -C "$F62_S" status --porcelain -uall | tr '\n' ' ')"
s36_unstamp "$F62_S" --yes; f63_want "the remove beside the note of the stopped run" 1 "[ST-RUN-STOPPED]"
[[ "$F62_O" == "$(git -C "$F62_S" status --porcelain -uall | tr '\n' ' ')" ]] || F62_BAD="$F62_BAD [the refused remove changed the tree]"
rm -f "$F62_S/.claude/setlist-run.json"; s36_unstamp "$F62_S" --yes; f63_want "the remove" 0
F62_N="$(git -C "$F62_S" status --porcelain -uall | grep -v '^?? specs/' | tr '\n' ' ')"; [[ "$F62_N" == "?? .claude/mine.md ?? .claude/status.json " ]] || F62_BAD="$F62_BAD [after the remove: $F62_N]"
s36_verdict "0263 stamp f: the record a stopped stamp leaves is taken out by the remove once its note is deleted, with nothing else, and is never read as a whole instance in silence" "$F62_BAD"
F62_BAD=""; F62_D="$F6/case"; f62_add "$F62_D"; f62_cfg "$F62_D" '.trunk = "Main"'; s36_commit "$F62_D" Main; F62_O="$(s36_snap "$F62_D")"
# On a disk that does not fold case Main is no branch, so a list that came empty leaves the grow refused for that
for F62_T in fail empty; do F62_C=ST-GIT-FAILED; [[ "$F62_T" == fail || -e "$F62_D/.GIT" ]] || F62_C=ST-GROW-FORGE
  f63_shim "$F6/each-$F62_T" git "$F62_T" for-each-ref; f63_stamp "$F6/each-$F62_T" "${S36_ANS}mode=retrofit\nprofile=solo\n"; f63_want "$F62_T" 1 "[$F62_C]"; done
[[ "$(s36_snap "$F62_D")" == "$F62_O" ]] || F62_BAD="$F62_BAD [something was written]"
s36_verdict "0263 stamp g: branches git could not list leave the spelling of the trunk unknown, and nothing is grown" "$F62_BAD"
F62_BAD=""; f63_seed arm; git -C "$F62_D" config merge.ff only; f63_shim "$F6/ff" git fail "--get merge.ff"; f63_stamp "$F6/ff" "$F62_A"; f63_want "the setting unread" 1 "[ST-GIT-FAILED]" "NOT ARMED"
f63_stamp - "$F62_A"; f63_want again 0; [[ "$(git -C "$F62_D" config --local setlist-stamp.mergeFf)" == only && "$(git -C "$F62_D" config --local merge.ff)" == false ]] || F62_BAD="$F62_BAD [to restore: $(git -C "$F62_D" config --local --get-regexp '^setlist-stamp' | tr '\n' ' ')]"
s36_verdict "0263 stamp h: a setting of yours that git could not read is not recorded as unset, and the next run records it" "$F62_BAD"
F62_BAD=""; f63_seed blob; f63_shim "$F6/hash" git empty "hash-object --no-filters~~/CLAUDE.md"; f63_stamp "$F6/hash" "$F62_A"; f63_want "the blob id" 1 "[ST-WRITE-FAILED]"
s36_verdict "0263 stamp i: a file git named no blob for is not recorded under an empty one" "$F62_BAD"
# A grow whose config jq could not build says the rest is written and not armed, and leaves no half-built file: held before this shard, kept here
F62_BAD=""; F62_I="$F6/grow"; f62_add "$F62_I"
for F62_T in "--arg src src" "-r .roles.tests" "-r .profile"; do
  F62_N="${F62_T//[^a-z]/}"; F62_D="$F6/grow-$F62_N"; cp -R "$F62_I" "$F62_D"; f63_shim "$F6/jq-$F62_N" jq fail "$F62_T"; f63_stamp "$F6/jq-$F62_N" "${S36_ANS}mode=retrofit\nprofile=solo\ntrunk=main\n"
  f63_want "$F62_T" 1 "[ST-WRITE-FAILED]" "written and not armed"; [[ -z "$(ls -A "$F62_D/.claude" | grep grow)" && -z "$(git -C "$F62_D" config --local core.hooksPath)" ]] || F62_BAD="$F62_BAD [$F62_T: $(ls -A "$F62_D/.claude" | tr '\n' ' ')]"
done
s36_verdict "0263 stamp j: a grow whose config could not be built says what is written and not armed, and leaves no piece of it" "$F62_BAD"
# A template that cannot be put in place stops the run there, and a record that is no record is said and left
F62_BAD=""; f63_seed put; f63_shim "$F6/mvs" mv fail "specs/STATUS.md"; f63_stamp "$F6/mvs" "$F62_A"; [[ "$S36_RC" -eq 1 && "$(f63_codes)" == "[ST-WRITE-FAILED]1 " && "$S36_OUT" == *"write specs/STATUS.md"* ]] || F62_BAD="[the stop: $(f63_codes)$(s36_why)]"
[[ -z "$(find "$F62_D" -name '*.stamp*.[0-9]*' -not -path '*/.git/*')" ]] || F62_BAD="$F62_BAD [a piece was left]"
jq -e '(.files | has("CLAUDE.md")) and (.files | has("specs/STATUS.md") | not)' "$F62_D/.claude/stamp-record.json" >/dev/null 2>&1 || F62_BAD="$F62_BAD [the record of the stop does not name what was written]"
s36_verdict "0263 stamp k: a template that could not be put in place stops the stamp there, with one code, no piece and a record" "$F62_BAD"
F62_BAD=""; f63_seed norec; mkdir -p "$F62_D/.claude"; printf '{ "record": 1,\n' > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" rec; f63_stamp - "$F62_A"; f63_want "the run" 0 "[ST-CONFIG-UNREADABLE]"
[[ -z "$(git -C "$F62_D" status --porcelain -- .claude/stamp-record.json)" && "$(git -C "$F62_D" config --local core.hooksPath)" == .githooks ]] || F62_BAD="$F62_BAD [the record moved, or not armed]"
s36_verdict "0263 stamp l: a record that is no JSON is named and left, and the stamp arms as it did" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END read-stamp-0263

# >>> SHARD-BEGIN read-after-0263 tier=slow cost=182
if shard_region read-after-0263; then
printf '\n== a read that fails: the refresh and the remove (spec 0263) ==\n'
F6="$WORK/f63r"; mkdir -p "$F6"; F62_I="$F6/i"; s36_full "$F62_I" 'profile=full\ntrunk=main\n'; printf 'n\n' > "$F62_I/docs/n.md"; s36_commit "$F62_I" later
f63_un() { F62_D="$F6/$1"; cp -R "${2:-$F62_I}" "$F62_D"; PATH="$F6/$1.s:$PATH" s36_unstamp "$F62_D" --yes; } # f63_un <name> [instance]: a remove of a fresh copy under the shim <name>.s
F62_BAD=""
# EACH FAULT MEETS A CALL (leg 1 of 2.21.0, F6). The kind of a path is read from the table in the shell, so the awk on
# $1 == ENVIRON["SLH_P"] runs only where the released list is read, a remove with no record, and no shipped grep names
# specs/STATUS.md. The awk faults run on an instance with no record, the grep fails on every call, and each shim must
# leave its hit: a fault that meets no call fails the case.
F62_O="$F6/norec"; cp -R "$F62_I" "$F62_O"; git -C "$F62_O" rm -q .claude/stamp-record.json; s36_commit "$F62_O" "no record"
mkdir -p "$F6/norec-plain.s"; f63_un norec-plain "$F62_O"; f63_want "the plain remove with no record" 0
F62_L="$(printf '%s\n' "$S36_OUT" | sed -n 's/^  \([^ ]*\) (the bytes Setlist [0-9.]* delivered)$/\1/p' | LC_ALL=C sort -u)"
[[ -n "$F62_L" ]] || F62_BAD="$F62_BAD [the plain remove with no record removed no file by the released list: $(s36_why)]"
for F62_T in fail empty; do
  f63_shim "$F6/row-$F62_T.s" awk "$F62_T" '$1 == ENVIRON["SLH_P"]'; f63_un "row-$F62_T" "$F62_O"
  f63_hit "$F62_T" "$F6/row-$F62_T.s" awk
  for F62_N in specs/STATUS.md specs/TEMPLATE.md .claude/status.json $F62_L; do [[ ! -e "$F62_O/$F62_N" || -e "$F62_D/$F62_N" ]] || F62_BAD="$F62_BAD [$F62_T: $F62_N is gone]"; done
done
! grep -qF -e '-F -- specs/STATUS.md' "$ROOT/scripts/unstamp.sh" || F62_BAD="$F62_BAD [the remove greps specs/STATUS.md by name again: aim a shim at that call]"
f63_shim "$F6/rowg.s" grep two ''; F62_D="$F6/rowg"; cp -R "$F62_I" "$F62_D"; printf '# mine\n' >> "$F62_D/.githooks/pre-commit"; PATH="$F6/rowg.s:$PATH" s36_unstamp "$F62_D" --yes; f63_hit grep "$F6/rowg.s" grep
for F62_N in specs/STATUS.md specs/TEMPLATE.md .claude/status.json; do [[ ! -e "$F62_I/$F62_N" || -e "$F62_D/$F62_N" ]] || F62_BAD="$F62_BAD [grep: $F62_N is gone]"; done
mkdir -p "$F6/plain.s"; f63_un plain; f63_want "the plain remove" 0 "specs/"; [[ -e "$F62_D/specs/STATUS.md" && ! -e "$F62_D/.githooks" && ! -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [the plain remove left: $(f62_left "$F62_D" | cut -c1-200)]"
s36_verdict "0263 after a: the remove keeps the inventory, the template and the status record whatever tool fails, and a plain remove is unchanged" "$F62_BAD"
F62_BAD=""; f63_shim "$F6/one.s" jq empty '--arg p .githooks/pre-push'; f63_un one; f63_want "one entry" 4 "not finished"
[[ -e "$F62_D/.githooks/pre-push" && -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [the record or the file it names is gone]"
mkdir -p "$F6/onceagain.s"; PATH="$F6/onceagain.s:$PATH" s36_unstamp "$F62_D" --yes; f63_want "run again" 0; [[ ! -e "$F62_D/.githooks" && ! -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [run again left: $(f62_left "$F62_D" | cut -c1-200)]"
s36_verdict "0263 after b: an entry of the record jq printed nothing for keeps its file and the record, and the remove run again finishes" "$F62_BAD"
F62_BAD=""; f62_cfg "$F62_I" 'del(.audit)'; s36_commit "$F62_I" "no baseline"; F62_O="$(git -C "$F62_I" rev-parse main)"
for F62_T in "log --no-show-signature" ":./.githooks/pre-push"; do F62_D="$F6/base${#F62_T}"; cp -R "$F62_I" "$F62_D"; f63_shim "$F62_D.s" git empty "$F62_T"; PATH="$F62_D.s:$PATH" s36_refresh "$F62_D" --apply
  f63_want "$F62_T" 1 "[ST-GIT-FAILED]"; [[ "$(jq -r '.audit.baseline // "none"' "$F62_D/.claude/sdd.json")" == none ]] || F62_BAD="$F62_BAD [$F62_T: recorded $(jq -r .audit.baseline "$F62_D/.claude/sdd.json")]"; done
F62_D="$F6/baseok"; cp -R "$F62_I" "$F62_D"; s36_refresh "$F62_D" --apply; f63_want "the plain refresh" 0; [[ "$(jq -r .audit.baseline "$F62_D/.claude/sdd.json")" == "$(git -C "$F62_I" log --format=%H --diff-filter=A -- .githooks/pre-push)" ]] || F62_BAD="$F62_BAD [the plain refresh recorded $(jq -r .audit.baseline "$F62_D/.claude/sdd.json")]"
s36_verdict "0263 after c: a history git printed nothing for is not a first delivery, so the audit is never told to start at the tip" "$F62_BAD"
F62_D="$F6/basemrg"; s36_git "$F62_D"; printf 'a\n' > "$F62_D/a"; s36_commit "$F62_D" a; git -C "$F62_D" checkout -q -b side; printf 's\n' > "$F62_D/s"; s36_commit "$F62_D" s; git -C "$F62_D" checkout -q main; printf 'm\n' > "$F62_D/m"; s36_commit "$F62_D" m
git -C "$F62_D" merge -q --no-ff --no-commit side >/dev/null 2>&1; cp -R "$F62_I/." "$F6/basetree"; mv "$F6/basetree/.git" "$F6/basetree.git"; cp -R "$F6/basetree/." "$F62_D/"; s36_commit "$F62_D" "stamped in the merge"; F62_C="$(git -C "$F62_D" rev-parse main)"; printf 'l\n' > "$F62_D/l"; s36_commit "$F62_D" l
F62_BAD=""; s36_refresh "$F62_D" --apply; f63_want "the refresh" 0; [[ "$(jq -r '.audit.baseline // "none"' "$F62_D/.claude/sdd.json")" == "$F62_C" ]] || F62_BAD="$F62_BAD [recorded $(jq -r '.audit.baseline // "none"' "$F62_D/.claude/sdd.json") and not the merge $F62_C]"
s36_verdict "0263 after h: hooks that first came in a merge commit are found there, and the audit starts at that merge" "$F62_BAD"
# The same log must not walk further than it did: hooks stamped on a branch, squashed to the trunk, and a later branch cut from the first one
F62_D="$F6/basesq"; s36_git "$F62_D"; printf 'a\n' > "$F62_D/a"; s36_commit "$F62_D" a; git -C "$F62_D" checkout -q -b adopt; cp -R "$F6/basetree/." "$F62_D/"; s36_commit "$F62_D" adopt; git -C "$F62_D" checkout -q -b docs; printf 'd\n' > "$F62_D/d"; s36_commit "$F62_D" d
git -C "$F62_D" checkout -q main; git -C "$F62_D" -c core.hooksPath=/dev/null merge -q --squash adopt >/dev/null 2>&1; s36_commit "$F62_D" squashed; F62_C="$(git -C "$F62_D" rev-parse main)"; printf 'y = 2\n' > "$F62_D/src/y.py"; s36_commit "$F62_D" direct
git -C "$F62_D" -c core.hooksPath=/dev/null merge -q --no-ff -m docs docs >/dev/null 2>&1
F62_BAD=""; s36_refresh "$F62_D" --apply; f63_want "the refresh" 0; [[ "$(jq -r '.audit.baseline // "none"' "$F62_D/.claude/sdd.json")" == "$F62_C" ]] || F62_BAD="$F62_BAD [recorded $(jq -r '.audit.baseline // "none"' "$F62_D/.claude/sdd.json") and not the squash $F62_C]"
s36_verdict "0263 after i: the audit starts where the trunk first had the hooks, and not at an older branch that was merged later" "$F62_BAD"
F62_BAD=""; F62_D="$F6/drift"; cp -R "$F62_I" "$F62_D"; printf 'This project runs the Setlist protocol, edition v1.10.\n' >> "$F62_D/CLAUDE.md"; s36_commit "$F62_D" drift
s36_refresh "$F62_D"; f63_want "the plain report" 0 "SLH-EDITION-DRIFT"
for F62_T in fail empty; do f63_shim "$F6/dr-$F62_T" awk "$F62_T" "-v NEWED="; PATH="$F6/dr-$F62_T:$PATH" s36_refresh "$F62_D"; f63_want "$F62_T" 0 "[ST-EDITION-UNREADABLE]" "NOT read"; done
s36_verdict "0263 after d: a drift report that was not read says so, and the run goes on" "$F62_BAD"
F62_BAD=""; f63_shim "$F6/dead.s" git fail ""; f63_un dead; f63_want "the remove" 1 "[ST-TOOL-MISSING]"; [[ -e "$F62_D/.claude/stamp-record.json" && -e "$F62_D/.githooks/pre-push" ]] || F62_BAD="$F62_BAD [the remove took something]"
PATH="$F6/dead.s:$PATH" s36_refresh "$F62_I"; f63_want "the report" 1 "[ST-TOOL-MISSING]"
f63_shim "$F6/hash.s" git empty "hash-object --no-filters~~/.githooks/pre-push"; f63_un hash; f63_want "one file" 4 "not finished"; [[ -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [one file: the record is gone]"
for F62_T in "--get core.hooksPath" "--get setlist-stamp.mergeFfSet" "--show-toplevel"; do f63_shim "$F6/set${#F62_T}.s" git fail "$F62_T"; f63_un "set${#F62_T}"; f63_want "$F62_T" 4 "not finished"; [[ -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [$F62_T: the record is gone]"; done
f63_shim "$F6/word.s" jq fail '. + "|"'; f63_un word; [[ "$S36_RC" -eq 4 && "$S36_OUT" == *"could not be decoded"* && -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [a name unread: $(s36_why)]"
s36_verdict "0263 after e: a remove or a refresh under a dead git says so, and one that could not read a file or a setting keeps its record" "$F62_BAD"
F62_BAD=""; F62_D="$F6/wired"; cp -R "$F62_I" "$F62_D"; jq '(.hooks.PreToolUse[] | select(.matcher == "Bash|PowerShell") | .matcher) = "Bash"' "$F62_D/.claude/settings.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/settings.json"; s36_commit "$F62_D" half
cp -R "$F62_D" "$F62_D.2"; s36_refresh "$F62_D" --apply; f63_want "the plain refresh" 3; f63_shim "$F6/wire" jq empty "--arg tool PowerShell"; PATH="$F6/wire:$PATH" s36_refresh "$F62_D.2" --apply; f63_want "the query empty" 3 "[ST-REFRESH-INCOMPLETE]"
s36_verdict "0263 after f: a deny hook that is not wired for PowerShell is not read as wired when jq prints nothing" "$F62_BAD"
F62_BAD=""; F62_D="$F6/older"; cp -R "$F62_I" "$F62_D"; f62_cfg "$F62_D" '.plugin.version = "2.18.0"'; jq --arg b "$(git hash-object --no-filters "$F62_D/.claude/sdd.json")" '.files[".claude/sdd.json"] = $b' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" older
f63_shim "$F6/none" jq empty '// "none"'; PATH="$F6/none:$PATH" s36_refresh "$F62_D" --apply; f63_want "the record's entry" 1 "[ST-CONFIG-UNREADABLE]"
[[ "$(jq -r '.files[".claude/sdd.json"]' "$F62_D/.claude/stamp-record.json")" == "$(git hash-object --no-filters "$F62_D/.claude/sdd.json")" ]] || F62_BAD="$F62_BAD [the record no longer names the config]"
s36_verdict "0263 after g: a config whose recorded bytes could not be read is not rewritten behind its record" "$F62_BAD"
# A copy cut short at status 0: the hook set of a refresh, and the copy kept of a file it replaces
F62_BAD=""; mkdir -p "$F6/cpcut"; printf '#!/bin/bash\ns=""; for a; do [ -n "$s" ] || [ ! -f "$a" ] || s="$a"; l="$a"; done\ncase "$s" in */"$F63_CUT") head -c 200 "$s" > "$l"; exit 0 ;; esac\nexec %q "$@"\n' "$(command -v cp)" > "$F6/cpcut/cp"; chmod +x "$F6/cpcut/cp"
for F62_T in none templates/git-hooks/pre-push templates/hooks/scope-hook.sh .claude/hooks/scope-hook.sh; do F62_D="$F6/cut-${F62_T//\//-}"; s36_git "$F62_D"; cp -R "$F6/basetree/." "$F62_D/"
  rm -f "$F62_D/.githooks/pre-push"; printf '# a line of my own\n' >> "$F62_D/.claude/hooks/scope-hook.sh"; s36_commit "$F62_D" own; git -C "$F62_D" config core.hooksPath .githooks; git -C "$F62_D" config merge.ff false
  S36_RC=0; S36_OUT="$(F63_CUT="$F62_T" PATH="$F6/cpcut:$PATH" s36_refresh "$F62_D" --apply; printf '%s' "$S36_OUT"; exit "$S36_RC")" || S36_RC=$?
  if [[ "$F62_T" == none ]]; then f63_want "the plain refresh" 0; cmp -s "$ROOT/templates/git-hooks/pre-push" "$F62_D/.githooks/pre-push" || F62_BAD="$F62_BAD [the plain refresh delivered no pre-push]"; else f63_want "$F62_T cut short" 1 "[ST-WRITE-FAILED]"; fi
  for f in .githooks/pre-push .claude/hooks/scope-hook.sh; do [[ ! -e "$F62_D/$f" || "$(wc -c < "$F62_D/$f")" -gt 1000 ]] || F62_BAD="$F62_BAD [$F62_T cut short: $f is left at $(wc -c < "$F62_D/$f" | tr -d ' ') bytes]"; done
  grep -lq 'a line of my own' "$F62_D/.claude/hooks/"scope-hook.sh* || F62_BAD="$F62_BAD [$F62_T cut short: the line of the person is in no file]"
done
F62_D="$F6/cut-chain"; s36_git "$F62_D"; cp -R "$F6/basetree/." "$F62_D/"; mkdir "$F62_D/.husky"; printf '#!/bin/sh\nexit 1\n' > "$F62_D/.husky/commit-msg"; chmod +x "$F62_D/.husky/commit-msg"; s36_commit "$F62_D" chain; git -C "$F62_D" config core.hooksPath .husky
for F62_T in setlist-chain-passthrough none; do S36_RC=0; S36_OUT="$(export F63_CUT="$F62_T"; PATH="$F6/cpcut:$PATH" s36_refresh "$F62_D" --apply; printf '%s' "$S36_OUT"; exit "$S36_RC")" || S36_RC=$?
  if [[ "$F62_T" == none ]]; then f63_want "the chain, run again" 0; cmp -s "$ROOT/templates/git-hooks/setlist-chain-passthrough" "$F62_D/.githooks/commit-msg" || F62_BAD="$F62_BAD [the chain run again delivered no pass-through]"; else f63_want "the chain pass-through cut short" 1 "[ST-WRITE-FAILED]"; [[ ! -e "$F62_D/.githooks/commit-msg" ]] || F62_BAD="$F62_BAD [a piece of the pass-through stands]"; fi; done
s36_verdict "0263 after j: a copy cut short at status 0 is not delivered, and no file is replaced over a copy of it that was cut short" "$F62_BAD"
# The mode of the record, one read of it failed: the record of the forge check alone under a config of the full set
F62_BAD=""; F62_D="$F6/recmode"; cp -R "$F62_I" "$F62_D"; jq '.mode = "forge"' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" "a forge record"; F62_C="$(f62_left "$F62_D")"
for F62_T in - "$F6/mode"; do for f in refresh unstamp; do if [[ "$F62_T" == - ]]; then F62_P=""; F62_C2="[ST-FORGE-RECORD-KEPT]"; else F62_P="$F62_T.$f:"; F62_C2="[ST-CONFIG-UNREADABLE]"; f63_shim "$F62_T.$f" jq fail '.[0].mode == "forge"'; fi
  if [[ "$f" == refresh ]]; then PATH="$F62_P$PATH" s36_refresh "$F62_D" --apply; else PATH="$F62_P$PATH" s36_unstamp "$F62_D" --yes; fi
  f63_want "$f, shim $F62_T" 1 "$F62_C2"; [[ "$(f62_left "$F62_D")" == "$F62_C" ]] || F62_BAD="$F62_BAD [$f, shim $F62_T: $(f62_left "$F62_D" | cut -c1-200)]"; done; done
s36_verdict "0263 after k: a forge record over a larger set is refused though its mode could not be read" "$F62_BAD"
# A forge add that stops where a directory it made holds a file it does not know: the sentence that names what stands is said
F62_BAD=""; F62_D="$F6/undo"; s36_seed "$F62_D"; mkdir -p "$F6/cpstray"; printf '#!/bin/bash\nfor a; do l="$a"; done\ncase "$l" in */.github/workflows/*) : > "${l%%/*}/stray"; exit 1 ;; esac\nexec %q "$@"\n' "$(command -v cp)" > "$F6/cpstray/cp"; chmod +x "$F6/cpstray/cp"
s36_stamp "$F62_D" "$F62_FA" PATH="$F6/cpstray:$PATH"; f63_want "the add" 1 "could not write .github/workflows/setlist-forge-check.yml. What this run had written was taken out again"; [[ "$S36_OUT" != *rmdir* && ! -e "$F62_D/.claude" ]] || F62_BAD="$F62_BAD [$(s36_why)]"
s36_verdict "0263 after l: a forge add that stops says what it could not write, though a directory it made could not be taken out" "$F62_BAD"
# A START THAT IS REFUSED stays refused when the read behind the refusal fails. f63_held <label> <code> <code or - under the fault>
# <tool> <mode> <text> <refresh|unstamp|answers>: F62_D as it stands, run once as it is and once under the fault, nothing moved by either
f63_held() {
  local l="$1" c="$2" u="$3" t="$4" m="$5" x="$6" how="$7" at w; [[ "$u" != - ]] || u="$c"; at="$(f62_left "$F62_D")"; F63_N=$((${F63_N:-0} + 1)); f63_shim "$F6/held$F63_N" "$t" "$m" "$x"
  for w in "$c" "$u"; do
    case "$how" in refresh) s36_refresh "$F62_D" --apply ;; unstamp) s36_unstamp "$F62_D" --yes ;; *) s36_stamp "$F62_D" "$how" ;; esac
    f63_want "$l, $w" 1 "[$w]"; [[ "$(f62_left "$F62_D")" == "$at" ]] || F62_BAD="$F62_BAD [$l, $w: $(f62_left "$F62_D" | cut -c1-200)]"
    local PATH="$F6/held$F63_N:$PATH"
  done
  [[ -e "$F6/held$F63_N/$t.hit" ]] || F62_BAD="$F62_BAD [$l: the fault met no call]"
}
F62_BAD=""; F62_D="$F6/back"; cp -R "$F62_I" "$F62_D"; f62_cfg "$F62_D" '.plugin.version = "9.9.9"'; s36_commit "$F62_D" up
f63_held "a newer plugin recorded" ST-REFRESH-BACKWARDS ST-CONFIG-UNREADABLE jq empty 'plugin-not-object' refresh
F62_D="$F6/scans"; cp -R "$F62_I" "$F62_D"; f62_cfg "$F62_D" 'del(.scans) | .plugin.version = "2.15.0"'; s36_commit "$F62_D" old; F62_C="$(f62_left "$F62_D")"
for F62_T in fail empty; do f63_shim "$F6/scans.$F62_T" jq "$F62_T" 'has("scans")'; PATH="$F6/scans.$F62_T:$PATH" s36_refresh "$F62_D" --apply; f63_want "scans, $F62_T" 1 "[ST-CONFIG-UNREADABLE]"; [[ "$(f62_left "$F62_D")" == "$F62_C" ]] || F62_BAD="$F62_BAD [scans, $F62_T: $(f62_left "$F62_D" | cut -c1-200)]"; done
s36_refresh "$F62_D" --apply; [[ "$(jq -c .scans "$F62_D/.claude/sdd.json")" == '{"emdash":true}' ]] || F62_BAD="$F62_BAD [the ordinary upgrade no longer writes scans: $(s36_why)]"
s36_verdict "0263 after m: a refresh whose read of the recorded version or of the scans came back empty refuses, so no older plugin goes in and no scan goes off unsaid" "$F62_BAD"
F62_BAD=""; f62_add "$F6/fa"; F62_S="${S36_ANS}mode=retrofit\nprofile=solo\nsrc_role=src\ntests_role=tests\n"
f63_grow() { F62_D="$F6/$1"; cp -R "$F6/fa" "$F62_D"; f62_cfg "$F62_D" "$2"; s36_commit "$F62_D" "$1"; } # f63_grow <name> <filter>: a forge add whose config a grow refuses
f63_grow g-back '.plugin.version = "9.9.9"'; f63_held "a newer plugin, empty" ST-REFRESH-BACKWARDS ST-CONFIG-UNREADABLE jq empty '.version // empty' "$F62_S"; f63_held "a newer plugin, failed" ST-REFRESH-BACKWARDS ST-CONFIG-UNREADABLE jq fail '.version // empty' "$F62_S"
f63_grow g-types '.gate_command = 3'; f63_held "a type" ST-GROW-FORGE - jq empty 'is not a string' "$F62_S"
f63_grow g-roles '.roles = {src: "docs", tests: "tests"}'; f63_held "roles, the first read" ST-GROW-FORGE - jq empty 'has("roles")' "$F62_S"; f63_held "roles, the second" ST-GROW-FORGE - jq empty '.roles == {src' "$F62_S"
f63_grow g-rec .; jq '.files["src/app.py"] = "0"' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" rec; f63_held "the record" ST-GROW-FORGE - jq empty '.record == 1' "$F62_S"
s36_verdict "0263 after n: a grow that is refused stays refused when the read behind it comes back empty or fails" "$F62_BAD"
F62_BAD=""; F62_S="${S36_ANS}mode=retrofit\nprofile=full\ntrunk=main\n"; F62_D="$F6/k-prof"; cp -R "$F62_I" "$F62_D"; f62_cfg "$F62_D" '.profile = "zz"'; s36_commit "$F62_D" zz; f63_held "a kept profile" ST-PROFILE-UNKNOWN ST-CONFIG-UNREADABLE jq fail 'type == "object"' "$F62_S"
F62_D="$F6/k-rec"; cp -R "$F62_I" "$F62_D"; jq '.mode = "forge"' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" rec
for F62_T in fail empty; do f63_held "a kept forge record, $F62_T" ST-FORGE-RECORD-KEPT ST-CONFIG-UNREADABLE jq "$F62_T" 'ascii_downcase' "$F62_S"; done
F62_D="$F6/k-trunk"; s36_seed "$F62_D"; f63_held "a trunk that is no branch" ST-ANSWER-INVALID - git empty 'refs/heads/zzz' "${S36_ANS}mode=retrofit\ntrunk=zzz\n"; f63_held "the same, the forge add" ST-ANSWER-INVALID - git empty 'refs/remotes/origin/zzz' 'profile=forge\ntrunk=zzz\n'
F62_D="$F6/k-bad"; cp -R "$F62_I" "$F62_D"; printf '{ "trunk":\n' > "$F62_D/.claude/sdd.json"; s36_commit "$F62_D" bad; s36_stamp "$F62_D" "$F62_S"; [[ "$S36_OUT" != *"could not be read, so what this repository"* ]] || F62_BAD="$F62_BAD [a kept config that is not JSON is read as a failed read: $(s36_why)]"
s36_verdict "0263 after o: a stamp or a forge add that is refused stays refused when the read behind it fails or comes back empty" "$F62_BAD"
F62_BAD=""; F62_D="$F6/norecord"; cp -R "$F62_I" "$F62_D"; printf '[]\n' > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" rec; f63_held "a record that is none" ST-RECORD-MALFORMED - jq empty '.record == 1' unstamp
F62_D="$F6/badbase"; cp -R "$F62_I" "$F62_D"; f62_cfg "$F62_D" '.audit = {baseline: "zz"}'; s36_commit "$F62_D" base; f63_shim "$F6/nobase" jq empty 'baseline-not-string'
for F62_T in - "$F6/nobase"; do f63_run "$F62_T" dfl bash "$F62_D/.claude/hooks/trunk-audit.sh" "$F62_D"; f63_want "the audit, shim $F62_T" 2 "[SLH-BASELINE-MALFORMED]"; done
s36_verdict "0263 after p: a record that is none, and a baseline that is no commit id, stay refused when the read of them comes back empty" "$F62_BAD"
F62_BAD=""; F62_S="${S36_ANS}mode=retrofit\nprofile=solo\nsrc_role=src\ntests_role=tests\n"
F62_D="$F6/g-behind"; cp -R "$F6/fa" "$F62_D"; printf 'u\n' > "$F62_D/docs/u.md"; s36_commit "$F62_D" up; F62_C="$(git -C "$F62_D" rev-parse HEAD)"; git -C "$F62_D" checkout -q -b grow HEAD~1; git -C "$F62_D" branch -f main HEAD; git -C "$F62_D" update-ref refs/remotes/origin/main "$F62_C"
for F62_T in fail empty; do f63_held "a trunk behind origin, the list $F62_T" ST-GROW-FORGE ST-GIT-FAILED git "$F62_T" 'for-each-ref --sort=-refname' "$F62_S"; done; f63_held "a trunk behind origin, the ancestry" ST-GROW-FORGE - git empty 'merge-base' "$F62_S"
F62_D="$F6/s-feat"; s36_seed "$F62_D"; git -C "$F62_D" checkout -q -b feat; for F62_T in fail empty; do f63_held "no trunk answer on a feature branch, $F62_T" ST-ANSWER-INVALID - git "$F62_T" 'for-each-ref --format=%(refname) refs/heads/' "${S36_ANS}mode=retrofit\n"; done
for F62_T in fail empty; do f63_held "no trunk answer, the branch checked out, $F62_T" ST-ANSWER-INVALID ST-GIT-FAILED git "$F62_T" 'symbolic-ref -q HEAD' "${S36_ANS}mode=retrofit\n"; done
F62_D="$F6/s-dev"; s36_seed "$F62_D"; git -C "$F62_D" update-ref refs/remotes/origin/dev HEAD; git -C "$F62_D" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/dev
for F62_T in fail empty; do f63_shim "$F6/dev-$F62_T" git "$F62_T" 'symbolic-ref -q refs/remotes/origin/HEAD'
  for F62_C in full forge; do PATH="$F6/dev-$F62_T:$PATH" s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\nprofile=$F62_C\n"; f63_want "the default branch of origin, $F62_C $F62_T" 1 "[ST-GIT-FAILED]" "Nothing has been written"; done
  [[ -e "$F6/dev-$F62_T/git.hit" ]] || F62_BAD="$F62_BAD [origin/HEAD $F62_T: the fault met no call]"; done
F62_D="$F6/u-noaudit"; cp -R "$F62_I" "$F62_D"; jq '.mode = "forge"' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; git -C "$F62_D" rm -q -f .claude/hooks/trunk-audit.sh; s36_commit "$F62_D" rec; f63_held "a forge record over the hooks" ST-FORGE-RECORD-KEPT - grep two 'setlist pre-push' unstamp
F62_D="$F6/k-two"; cp -R "$F6/k-rec" "$F62_D"; { printf '{}\n'; cat "$F6/k-rec/.claude/stamp-record.json"; } > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" two; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\nprofile=full\ntrunk=main\n"; f63_want "a kept record of two documents, the last forge" 1 "[ST-FORGE-RECORD-KEPT]"
s36_verdict "0263 after q: a grow behind its trunk, a stamp on a feature branch, a remove under a forge record and a kept record of two documents stay refused when the read behind them fails" "$F62_BAD"
# A file that is there and cannot be opened is not a file that is no JSON
F62_BAD=""; F62_D="$F6/k-closed"; cp -R "$F6/k-rec" "$F62_D"; chmod 000 "$F62_D/.claude/stamp-record.json"
if cat "$F62_D/.claude/stamp-record.json" >/dev/null 2>&1; then skip "0263 after r: a kept record that cannot be opened" "this host reads a file of mode 000"
else s36_refresh "$F62_D" --apply; f63_want "the refresh" 1 "[ST-CONFIG-UNREADABLE]"; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\nprofile=full\ntrunk=main\n"; f63_want "the stamp" 1 "[ST-CONFIG-UNREADABLE]" "Nothing has been written"
  s36_verdict "0263 after r: a kept record that cannot be opened refuses the refresh and the stamp before any write" "$F62_BAD"; fi
# A disk that folds case: the list of directories is read though sort gives nothing. Elsewhere Specs/ and specs/ are two directories
F62_BAD=""; F62_D="$F6/s-spell"; s36_seed "$F62_D"; mkdir "$F62_D/Specs" "$F62_D/tests"; printf 's\n' | tee "$F62_D/Specs/a.md" > "$F62_D/tests/t.py"; s36_commit "$F62_D" s
if [[ -d "$F62_D/specs" ]]; then for F62_T in fail empty; do f63_held "Specs/, sort $F62_T" ST-CASE-COLLISION - sort "$F62_T" '-u' "${S36_ANS}mode=retrofit\ntrunk=main\n"; done; s36_verdict "0263 after s: a stamp over Specs/ is refused though sort gave nothing" "$F62_BAD"
else skip "0263 after s: a stamp over Specs/ is refused though sort gave nothing" "this disk does not fold case"; fi
# A directory where the record goes: nothing is left in it, and the stamp does not end as one that recorded
F62_BAD=""; F62_D="$F6/s-dir"; cp -R "$F62_I" "$F62_D"; mv "$F62_D/.claude/stamp-record.json" "$F62_D.rec"; rm -f "$F62_D/specs/TEMPLATE.md"; mkdir "$F62_D/.claude/stamp-record.json"; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\nprofile=full\ntrunk=main\n"
[[ "$S36_RC" -ne 0 && "$S36_OUT" == *"[ST-"* && -z "$(ls -A "$F62_D/.claude/stamp-record.json")" ]] || F62_BAD="$(s36_why)"; s36_verdict "0263 after u: a directory at the path of the record is not written into, and the stamp says so" "$F62_BAD"
# The older bash hands an exit trap status 0 for an unset value: a run that stops there never ends at 0
F62_BAD=""; mkdir -p "$F6/tree"; cp -R "$ROOT/scripts" "$ROOT/templates" "$ROOT/.claude-plugin" "$ROOT"/setlist*.md "$F6/tree/"; F62_D="$F6/unset"; s36_seed "$F62_D"
for f in stamp unstamp; do awk '{ print } /^trap [a-z_]* EXIT/ { print ": \"$F63_NO_SUCH_VALUE\"" }' "$ROOT/scripts/$f.sh" > "$F6/tree/scripts/$f.sh"; done
printf "%b" "${S36_ANS}mode=retrofit\ntrunk=main\n" > "$F62_D.answers"; f63_run - dfl bash "$F6/tree/scripts/stamp.sh" "$F62_D.answers" "$F62_D"; [[ "$S36_RC" -ne 0 && "$S36_OUT" == *F63_NO_SUCH_VALUE* ]] || F62_BAD="$F62_BAD [the stamp: $(s36_why)]"
f63_run - dfl bash "$F6/tree/scripts/unstamp.sh" --yes "$F62_I"; [[ "$S36_RC" -ne 0 && "$S36_OUT" == *F63_NO_SUCH_VALUE* ]] || F62_BAD="$F62_BAD [the remove: $(s36_why)]"
s36_verdict "0263 after t: a stamp or a remove that stops on an unset value does not end at 0" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END read-after-0263

# >>> SHARD-BEGIN remove-reads-table-0271 tier=slow cost=230
if shard_region remove-reads-table-0271; then
printf '\n== the remove: every tool it calls, failing and printing nothing (spec 0271) ==\n'
# ONE ROW PER CALL SITE of the plan and the apply of scripts/unstamp.sh and the library functions it calls: the tool,
# a text its arguments carry there, and the fixture that reaches it. Each row runs twice under --yes, the tool failing
# (status 5) and ending 0 with no output, and each run holds the one invariant of r71_inv (shard 37), never a sentence.
# A fault that meets no call is red by name, so a call that moves or goes leaves a red row, never a silent one.
T71="$WORK/remove-reads-table-0271"; mkdir -p "$T71"
t71_fx() { # t71_fx <name>: the fixture, built once
  local d="$T71/fx-$1"; [[ -d "$d" ]] && return 0
  case "$1" in
    base) r71_base "$d" ;;
    kept) t71_fx base && cp -R "$T71/fx-base" "$d" && printf '\n' >> "$d/.claude/settings.json" && r71_commit "$d" kept ;;
    hook) t71_fx base && cp -R "$T71/fx-base" "$d" && printf '\n# mine\n' >> "$d/.githooks/pre-commit" && r71_commit "$d" hook ;;
    bak) t71_fx base && cp -R "$T71/fx-base" "$d" && printf 'a\n' > "$d/.claude/a.setlist-backup" && printf 'b\n' > "$d/.claude/b.setlist-backup" && r71_commit "$d" bak ;;
    arec) t71_fx base && cp -R "$T71/fx-base" "$d" && mkdir -p "$d/.git/setlist" && printf 'x\n' > "$d/.git/setlist/audit-record" ;;
    rec) t71_fx base && cp -R "$T71/fx-base" "$d" && git -C "$d" config setlist-stamp.hooksPathSet true && git -C "$d" config setlist-stamp.hooksPath .own ;;
    chain) t71_fx base && cp -R "$T71/fx-base" "$d" && git -C "$d" config --remove-section setlist-stamp \
             && jq '.hooks_chain = "$GIT_DIR/hooks"' "$d/.claude/sdd.json" > "$d.j" && cat "$d.j" > "$d/.claude/sdd.json" && r71_commit "$d" chain ;;
    crlf) t71_fx base && git clone -q -c core.autocrlf=true "$T71/fx-base" "$d" 2>/dev/null && git -C "$d" config user.email crlf@x.test && git -C "$d" config user.name crlf ;;
    norec) rm_norec "$d" && r71_commit "$d" norec ;;
    forge) s36_add "$d" ;;
    forgehook) t71_fx forge && cp -R "$T71/fx-forge" "$d" && mkdir -p "$d/.githooks" && printf '#!/bin/sh\nexit 0\n' > "$d/.githooks/pre-push" && r71_commit "$d" own-pre-push ;;
  esac
}
# tool;text;fixture (a text ~or~ a text: either; @nth:K@ the K-th call that carries it, where an earlier site carries
# the same arguments; @ROOT@ the plugin tree): the plan's reads, then the apply's writes and their reads back
T71_ROWS='dirname;unstamp.sh;base
jq;-n 1;base
jq;-r .[];base
git;-t blob --stdin;base
jq;.record == 1;base
jq;.mode == "forge";forge
jq;fromjson~or~.[0].mode == "forge";forge
jq;known;forge
jq;length == 1;forge
git;--get core.hooksPath;forge
grep;setlist pre-push;forgehook
jq;.roles[$k];base
jq;. + "|";base
jq;keys[] | @json;base
jq;.files[$p];base
cut;-f1;base
git;--no-filters;base
git;@nth:1@--no-filters -- @ROOT@/;base
awk;ENVIRON["SLH_P"];norec
awk;NF != 4;norec
git;--show-toplevel;base
git;@nth:1@--show-toplevel;base
git;@nth:2@--show-toplevel;base
git;--show-toplevel;norec
git;--path=;crlf
git;ls-files -s;crlf
find;setlist-backup;bak
sort;-z;bak
tr;\001-\037\177;base
find;! -type d;base
grep;-qF;kept
jq;.dirs | type;base
jq;.dirs[];base
find;-maxdepth 1;base
jq;.plugin.version;norec
head;-n 1;norec
git;--is-inside-work-tree;base
git;--git-dir;base
git;--git-common-dir;base
jq;hooks_chain;chain
git;-z --get;base
grep;setlist-hook-lib.sh;hook
git;--unset-all;base
git;config --local core.hooksPath .own;rec
rm;audit-record;arec
rm;AGENTS.md;base
rmdir;--;base
git;@nth:2@-z --get core.hooksPath;base
git;@nth:2@-z --get merge.ff;base
git;@nth:3@-z --get core.hooksPath;base
git;@nth:3@-z --get merge.ff;base
git;@nth:4@-z --get core.hooksPath;base
git;--remove-section;base
git;--get-regexp;base
lsof;-d cwd;session
sed;s/^n//p;session'
T71_BAD=""; T71_N=0; T71_ROOT="$(cd "$ROOT" && pwd -P)" # the remove resolves its own tree, so a tree behind a link is named as it names it
while IFS=';' read -r T71_T T71_X T71_F; do
  [[ -n "$T71_T" ]] || continue
  T71_X="${T71_X//@ROOT@/$T71_ROOT}" # a call site told from another of the same arguments by the path it reads
  T71_S=""; if [[ "$T71_F" == session ]]; then
    # the session directory is read by lsof only where /proc does not answer for it
    [[ ! -e "/proc/$$/cwd" ]] || { skip "0271 table: $T71_T $T71_X: this host reads the session directory from /proc, so lsof is not called"; continue; }
    T71_F=base; T71_S=1
  fi
  t71_fx "$T71_F" || { T71_BAD="$T71_BAD [fixture $T71_F]"; continue; }
  [[ -f "$T71/plain-$T71_F.list" ]] || { r71_plain "$T71/fx-$T71_F" "$T71/plain-$T71_F"; printf '%s\n' "$R71_PLAIN" > "$T71/plain-$T71_F.list"; }
  T71_PL="$(cat "$T71/plain-$T71_F.list")"
  for T71_M in fail empty; do
    T71_N=$((T71_N + 1)); T71_D="$T71/r$T71_N"
    r71_prep "$T71/fx-$T71_F" "$T71_D"; r71_shim "$T71_D.s" "$T71_T" "$T71_M" "$T71_X"
    if [[ -n "$T71_S" ]]; then R71_RC=0; R71_OUT="$(cd "$T71" && PATH="$T71_D.s:$PATH" env -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT GIT_CONFIG_NOSYSTEM=1 CLAUDECODE=1 CLAUDE_PID=$$ bash "$ROOT/scripts/unstamp.sh" --yes "$T71_D" 2>&1 </dev/null)" || R71_RC=$?
    else r71_run "$T71_D.s" --yes "$T71_D"; fi
    [[ -e "$T71_D.s/$T71_T.hit" ]] || T71_BAD="$T71_BAD [$T71_T $T71_X $T71_M: the fault met no call]"
    R71_BAD=""; r71_inv "$T71_D" "$T71_T $T71_X $T71_M ($T71_F)" "$T71_PL"; T71_BAD="$T71_BAD$R71_BAD"
  done
done <<< "$T71_ROWS"
s36_verdict "0271 table: each tool the remove calls, failing or printing nothing, ends 0 only with every file read and the plan whole, 4 with the record kept, or as it stood ($T71_N runs)" "$T71_BAD"
fi; shard_region_end
# <<< SHARD-END remove-reads-table-0271
