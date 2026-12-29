# shellcheck shell=bash
# Shard 39: the forge tier, second pass (spec 0262). Sourced by test/run-tests.sh.
#
# =============================================================================
# WHAT THE CHECK READS FROM THE BASE OF A PULL REQUEST, and what the forge add, the grow and the forge
# refresh leave, read and say. The s36_* helpers of shard 36 and the up_* helpers of shard 38 are read
# here. A tool that fails at one call is made by a shim on the PATH that exits 5 when one of its
# arguments holds a given text, and runs the tool itself otherwise.
# =============================================================================

f62_shim() { # f62_shim <dir> <tool> <text>: <dir>/<tool> fails where an argument holds <text>
  mkdir -p "$1"; printf '#!/bin/bash\nfor a in "$@"; do case "$a" in *%q*) exit 5 ;; esac; done\nexec %q "$@"\n' "$3" "$(command -v "$2")" > "$1/$2"; chmod +x "$1/$2"
}
f62_left() { git -C "$1" status --short --untracked-files=all | LC_ALL=C sort | tr '\n' ' '; }
f62_cfg() { jq "$2" "$1/.claude/sdd.json" > "$1.j" && cat "$1.j" > "$1/.claude/sdd.json"; } # f62_cfg <instance> <filter>
f62_has() { [[ "$1" == *"$2"* ]] || F62_BAD="$F62_BAD [missing: $2]"; } # f62_has <text> <wanted>
f62_not() { [[ "$1" != *"$2"* ]] || F62_BAD="$F62_BAD [present: $2]"; }
F62_FA='profile=forge\ntrunk=main\n'
F62_SA="${S36_ANS}mode=retrofit\nprofile=solo\n"
f62_add() { s36_seed "$1" && mkdir -p "$1/tests" && printf 't = 1\n' > "$1/tests/t.py" && printf 'k\n' > "$1/docs/keep.md" && s36_commit "$1" tests && s36_stamp "$1" "$F62_FA" && s36_commit "$1" add; }
F62_KEY="AKIA""QQQQZZZZ12345678"

f62_inst() { # f62_inst <dir> <forge|full> <filter over the config, committed on main>
  if [[ "$2" == forge ]]; then s36_add "$1"; mkdir -p "$1/docs"; else s36_full "$1"; fi
  f62_cfg "$1" "$3"; printf 'k\n' > "$1/docs/keep.md"; s36_commit "$1" rules
}
f62_land() { # f62_land <instance> <branch> -> F62_L, a copy whose trunk has the branch merged
  F62_L="$1-$2"; cp -Rp "$1" "$F62_L"; git -C "$F62_L" checkout -q main; git -C "$F62_L" -c core.hooksPath=/dev/null merge -q --no-ff -m "Merge pull request #7 from $2" "$2"
}
f62_gate() { # f62_gate <instance> <command>: the push gate, in the gates block where the instance has one, else as gate_command; "" takes it out
  jq --arg c "$2" 'if (.gates | type) == "object" then (if $c == "" then del(.gates.push) else .gates.push = $c end) elif $c == "" then del(.gate_command) else .gate_command = $c end | if $c == "" then del(.scaffolded) else . end' "$1/.claude/sdd.json" > "$1.j" && cat "$1.j" > "$1/.claude/sdd.json"
}
f62_fc() { # f62_fc <instance> <branch> <pass|TOKEN> [text wanted in stderr...]
  local i="$1" b="$2" w="$3" t; shift 3; git -C "$i" checkout -q "$b"; s36_fc "$i" "$b"
  if [[ "$w" == pass ]]; then [[ "$S36_RC" -eq 0 && "$S36_TOK" == PASS* && "$S36_TOK" != *"not a trunk"* ]] || F62_BAD="$F62_BAD [$b: $(s36_fwhy)]"
  else [[ "$S36_RC" -eq 1 && "$S36_TOK" == "$w" ]] || F62_BAD="$F62_BAD [$b: wanted $w, $(s36_fwhy)]"; fi
  for t in "$@"; do [[ "$S36_ERR" == *"$t"* ]] || F62_BAD="$F62_BAD [$b: missing: $t]"; done
}

# >>> SHARD-BEGIN forge-add-0262 tier=push cost=11
if shard_region forge-add-0262; then
# AN ADD THAT STOPS LEAVES NOTHING IT MADE (0257-L1-F2), at each of its five writes: no file, no directory, and the
# same command run again completes.
F6="$WORK/f62add"; mkdir -p "$F6"
# each write meets a tool that fails on the text only that write passes: the two copies made beside the place by their
# source, the config and the record by their filter
while IFS='|' read -r F62_N F62_T F62_S; do
  F62_D="$F6/$F62_N"; s36_seed "$F62_D"; F62_BAD=""; f62_shim "$F6/bin-$F62_N" "$F62_T" "$F62_S"
  s36_stamp "$F62_D" "$F62_FA" PATH="$F6/bin-$F62_N:$PATH"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-WRITE-FAILED]"* ]] || F62_BAD="[the add did not stop: $(s36_why)]"
  [[ -z "$(f62_left "$F62_D")" && ! -e "$F62_D/.claude" && ! -e "$F62_D/.githooks" && ! -e "$F62_D/.github" ]] || F62_BAD="$F62_BAD [left: $(f62_left "$F62_D")]"
  f62_has "$S36_OUT" "nothing of the forge check is left here"
  s36_stamp "$F62_D" "$F62_FA"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [the retry: $(s36_why)]"
  s36_verdict "0262 add a: an add stopped at $F62_N takes out what it wrote and the directories it made, says so, and the same command then completes" "$F62_BAD"
done <<'ROWS'
the workflow|cp|templates/root/.github/workflows
the library|cp|templates/git-hooks/setlist-hook-lib.sh
the config|jq|{trunk:
the record|jq|{record: 1
ROWS
# b: a directory and a file that stood before the add are the user's and stay.
F62_D="$F6/own"; s36_seed "$F62_D"; mkdir -p "$F62_D/.github/workflows"; printf 'name: mine\n' > "$F62_D/.github/workflows/mine.yml"; s36_commit "$F62_D" mine; F62_BAD=""
s36_stamp "$F62_D" "$F62_FA" PATH="$F6/bin-the record:$PATH"
[[ "$S36_RC" -eq 1 && -z "$(f62_left "$F62_D")" && -f "$F62_D/.github/workflows/mine.yml" ]] || F62_BAD="[$(s36_why) left: $(f62_left "$F62_D")]"
s36_verdict "0262 add b: an add that stops leaves the repository's own workflow and its directory as they stood" "$F62_BAD"
# c: what an add of an earlier plugin left, a record of no bytes git never held: each reader says it can be deleted.
F62_D="$F6/old"; s36_add "$F62_D"; git -C "$F62_D" rm -q --cached .claude/stamp-record.json; s36_commit_staged() { git -C "$1" -c core.hooksPath=/dev/null commit -qm s; }; s36_commit_staged "$F62_D"; : > "$F62_D/.claude/stamp-record.json"; F62_BAD=""
s36_refresh "$F62_D"; [[ "$S36_RC" -eq 1 ]] || F62_BAD="[refresh $(s36_why)]"; f62_has "$S36_OUT" "where git holds no copy of it, delete it"
s36_unstamp "$F62_D" --dry-run; [[ "$S36_RC" -eq 1 ]] || F62_BAD="$F62_BAD [remove $(s36_why)]"; f62_has "$S36_OUT" "where git holds no copy of it, delete it"
rm -f "$F62_D/.claude/stamp-record.json"; s36_refresh "$F62_D"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [refresh after the step $(s36_why)]"
s36_unstamp "$F62_D" --dry-run; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [remove after the step $(s36_why)]"
s36_verdict "0262 add c: over an empty record git never held, the refresh and the remove say to delete it, and both then run" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-add-0262

# >>> SHARD-BEGIN forge-names-0262 tier=slow cost=30
if shard_region forge-names-0262; then
# A PRINTED COMMAND CARRIES A NAME ONLY WHERE A SHELL READS IT AS ONE WORD (0257-L2-F2). The branch names are ones git
# takes; each line is searched for a command that holds one bare, and for the step in words.
F6="$WORK/f62names"; mkdir -p "$F6"
f62_next() { printf '%s\n' "$1" | grep '^Next: ' | head -1; }
f62_bare() { # f62_bare <line> <name>: a command in brackets that holds the name
  case "$1" in *"(git "*"$2"*) F62_BAD="$F62_BAD [a command holds the name: ${1:0:200}]" ;; esac
  f62_has "$1" "no command is printed"
}
for F62_X in 'a;id' 'x;touch${IFS}PWNED' main2; do
  F62_D="$F6/$RANDOM$RANDOM"; f62_add "$F62_D"; F62_BAD=""
  f62_cfg "$F62_D" ".trunk = \"$(printf '%s' "$F62_X" | sed 's/[$]/\\u0024/g')\""; s36_commit "$F62_D" trunk
  s36_stamp "$F62_D" "$F62_SA"; F62_1="$(f62_next "$S36_OUT")"
  git -C "$F62_D" branch "$F62_X" main; git -C "$F62_D" checkout -q --orphan other; s36_commit "$F62_D" other
  s36_stamp "$F62_D" "$F62_SA"; F62_2="$(f62_next "$S36_OUT")"
  git -C "$F62_D" checkout -q main; printf 'n\n' > "$F62_D/n"; s36_commit "$F62_D" n; git -C "$F62_D" update-ref "refs/remotes/origin/$F62_X" main; git -C "$F62_D" checkout -q -b grow "$F62_X"
  s36_stamp "$F62_D" "$F62_SA"; F62_3="$(f62_next "$S36_OUT")"
  if [[ "$F62_X" == main2 ]]; then
    f62_has "$F62_1" "(git branch --track main2 origin/main2)"; f62_has "$F62_2" "(git switch -c grow main2)"; f62_has "$F62_3" "(git switch main2 && git pull --ff-only)"
  else for F62_L in "$F62_1" "$F62_2" "$F62_3"; do f62_bare "$F62_L" "$F62_X"; done; fi
  s36_full "$F62_D-full"; f62_cfg "$F62_D-full" ".trunk = \"$(printf '%s' "$F62_X" | sed 's/[$]/\\u0024/g')\""; s36_commit "$F62_D-full" trunk; s36_refresh "$F62_D-full" --delta
  if [[ "$F62_X" == main2 ]]; then f62_has "$(f62_next "$S36_OUT")" "(git checkout main2)"; else f62_bare "$(f62_next "$S36_OUT")" "$F62_X"; fi
  s36_verdict "0262 names a: the grow's three Next lines and the refresh's --delta, a trunk named $F62_X: a command where the name is one plain word, else the step in words" "$F62_BAD"
done
# b: the push hook's line for a remote tip this clone does not hold, over a remote branch of such a name.
F62_D="$F6/push"; s36_full "$F62_D"; F62_BAD=""; F62_X='x;touch${IFS}P'
git init -q --bare "$F6/push.git"; git -C "$F62_D" -c core.hooksPath=/dev/null push -q "$F6/push.git" main:main "main:refs/heads/$F62_X"
git clone -q -b main "$F6/push.git" "$F6/other" 2>/dev/null; git -C "$F6/other" config user.email s36@example.invalid; git -C "$F6/other" config user.name S36; printf 'z\n' > "$F6/other/z"; s36_commit "$F6/other" z; git -C "$F6/other" -c core.hooksPath=/dev/null push -q origin "HEAD:refs/heads/$F62_X"
git -C "$F62_D" remote add origin "$F6/push.git"; git -C "$F62_D" checkout -q -b w; git -C "$F62_D" rm -q .claude/sdd.json; s36_commit "$F62_D" noconfig
F62_O="$(cd "$F62_D" && s36_env git push -f origin "w:refs/heads/$F62_X" 2>&1)" && F62_BAD="[the push passed]"
f62_has "$F62_O" "[SLH-CONFIG-UNREAD]"; f62_not "$F62_O" "git fetch origin x;"; f62_has "$F62_O" 'git fetch "origin" "x?touch'
s36_verdict "0262 names b: the push hook's fetch line prints the remote and the branch through the printer that replaces a character a shell acts on" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-names-0262

# >>> SHARD-BEGIN forge-base-rules-0262 tier=slow cost=47
if shard_region forge-base-rules-0262; then
# A CHANGE TO THE RULES LANDS ALONE AND TAKES EFFECT FROM THE NEXT PULL REQUEST (row 91): the scan keys and the push
# gate are read from the base beside the merged file, on the profile that asks no spec question and on the full set.
F6="$WORK/f62base"; mkdir -p "$F6"
for F62_P in forge full; do
  F62_D="$F6/$F62_P"; f62_inst "$F62_D" "$F62_P" '.scans = {emdash: true}'; f62_gate "$F62_D" "bash t.sh"
  printf 'exit 0\n' > "$F62_D/t.sh"; printf 'a\n' > "$F62_D/docs/a.txt"; s36_commit "$F62_D" gate
  # a: an exclusion and the file it hides, in one pull request; then the two pull requests the Next line names
  F62_BAD=""; s36_branch "$F62_D" ex; f62_cfg "$F62_D" '.scan_exclusions = ["vendor/**"]'; mkdir -p "$F62_D/vendor"; printf 'k = "%s"\n' "$F62_KEY" > "$F62_D/vendor/k.py"; s36_commit "$F62_D" ex
  f62_fc "$F62_D" ex SCAN-REFUSED "[SLH-SCAN-EXCLUDED]: only the scan keys of the base refuse the finding above" 'excludes "vendor/**" from the scan' "vendor/k.py" "takes effect from the next pull request" "Next: land the change to .claude/sdd.json first"
  s36_branch "$F62_D" ex1; f62_cfg "$F62_D" '.scan_exclusions = ["vendor/**"]'; s36_commit "$F62_D" ex1; f62_fc "$F62_D" ex1 pass
  f62_land "$F62_D" ex1; s36_branch "$F62_L" ex2; mkdir -p "$F62_L/vendor"; printf 'k = "%s"\n' "$F62_KEY" > "$F62_L/vendor/k.py"; s36_commit "$F62_L" ex2; f62_fc "$F62_L" ex2 pass
  s36_verdict "0262 base a ($F62_P): an exclusion added with what it hides is refused by name with its route, and passes the scan as two pull requests" "$F62_BAD"
  # b: the em-dash scan turned off beside an em-dash
  F62_BAD=""; s36_branch "$F62_D" em; f62_cfg "$F62_D" 'del(.scans)'; printf 'a \342\200\224 b\n' > "$F62_D/docs/e.txt"; s36_commit "$F62_D" em
  f62_fc "$F62_D" em SCAN-REFUSED "turns the em-dash scan off" "[SLH-SCAN-EXCLUDED]"
  s36_verdict "0262 base b ($F62_P): the em-dash scan turned off beside an em-dash is refused under the base's switch" "$F62_BAD"
  # c: the gate replaced beside a broken tool; the config alone passes; the gate taken out is the same
  F62_BAD=""; for F62_G in true ""; do
    s36_branch "$F62_D" ga; f62_gate "$F62_D" "$F62_G"; printf 'exit 3\n' > "$F62_D/t.sh"; s36_commit "$F62_D" ga
    f62_fc "$F62_D" ga GATE-RED "does not pass (exit 3)" "The gate is: bash t.sh" "the command above is the push gate of the base" "Next: land the change of the gate first"
    case "$F62_G" in "") f62_has "$S36_ERR" "This pull request writes none" ;; *) f62_has "$S36_ERR" "The one this pull request writes, \"true\", passed" ;; esac
  done
  s36_branch "$F62_D" ga1; f62_gate "$F62_D" true; s36_commit "$F62_D" ga1; f62_fc "$F62_D" ga1 pass "and no other file, which is how a change to the rules lands"
  s36_verdict "0262 base c ($F62_P): a gate replaced or taken out beside a broken tool is refused, the base's command named beside the merged one, and the config alone passes" "$F62_BAD"
  # d: the renamed gate in two pull requests: a command that takes either name, alone, then the rename
  F62_BAD=""; s36_branch "$F62_D" rn; git -C "$F62_D" mv t.sh u.sh; f62_gate "$F62_D" "bash u.sh"; s36_commit "$F62_D" rn; f62_fc "$F62_D" rn GATE-RED "Next: land the change of the gate first"
  s36_branch "$F62_D" rn1; f62_gate "$F62_D" "if [ -f u.sh ]; then bash u.sh; else bash t.sh; fi"; s36_commit "$F62_D" rn1; f62_fc "$F62_D" rn1 pass
  f62_land "$F62_D" rn1; s36_branch "$F62_L" rn2; git -C "$F62_L" mv t.sh u.sh; f62_gate "$F62_L" "bash u.sh"; s36_commit "$F62_L" rn2; f62_fc "$F62_L" rn2 pass
  s36_verdict "0262 base d ($F62_P): a renamed gate is refused in one pull request and passes the gate in the two its Next line names" "$F62_BAD"
done
# e: an invalid exclusion is still refused as invalid, and a tightened key is judged once, with no line about the base
F62_D="$F6/forge"; F62_BAD=""; s36_branch "$F62_D" bad; f62_cfg "$F62_D" '.scan_exclusions = ["**"]'; s36_commit "$F62_D" bad; s36_fc "$F62_D" bad; [[ "$S36_TOK" == SCAN-REFUSED && "$S36_ERR" == *"SLH-SCAN-EXCLUSION"* && "$S36_ERR" != *"[SLH-SCAN-EXCLUDED]: only"* ]] || F62_BAD="[$(s36_fwhy)]"
F62_L="$F6/forge-ex1"; s36_branch "$F62_L" tight; f62_cfg "$F62_L" 'del(.scan_exclusions)'; printf 'z\n' > "$F62_L/docs/z.txt"; s36_commit "$F62_L" tight; f62_fc "$F62_L" tight pass; f62_not "$S36_ERR" "It changes the scan keys"
s36_verdict "0262 base e: an exclusion the scan does not take is refused in its own words, and a pull request that takes one out passes with no word about the base" "$F62_BAD"
# f: absent and unreadable are told apart: a base with no config, and one whose config object is gone from the checkout
F62_D="$F6/add"; s36_seed "$F62_D"; F62_BAD=""; git -C "$F62_D" checkout -q -b add; s36_stamp "$F62_D" "$F62_FA"; s36_commit "$F62_D" add; f62_fc "$F62_D" add pass
F62_D="$F6/forge"; s36_branch "$F62_D" gone; f62_cfg "$F62_D" '.scan_exclusions = ["vendor/**"]'; printf 'g\n' > "$F62_D/docs/g.txt"; s36_commit "$F62_D" gone
git -C "$F62_D" checkout -q gone
for F62_T in "$(git -C "$F62_D" rev-parse main):.claude/sdd.json" ls-tree; do
  f62_shim "$F6/bin" git "$F62_T"; F62_KPATH="$PATH"; PATH="$F6/bin:$PATH"; s36_fc "$F62_D" gone; PATH="$F62_KPATH"
  [[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"could not read "*".claude/sdd.json"*"Next: set fetch-depth: 0"* ]] || F62_BAD="$F62_BAD [a git that fails at ${F62_T##*:}: $(s36_fwhy)]"
done
s36_verdict "0262 base f: a base with no config is judged as before, and a base whose config cannot be read stops the check and names the fetch" "$F62_BAD"
# g: the report names the ownership file in each of its places and the signers file either config names (row 97)
F62_BAD=""
for F62_T in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS keys/new.pub keys/old.pub; do
  F62_D="$F6/own-${F62_T//\//-}"; s36_add "$F62_D"; mkdir -p "$F62_D/.github" "$F62_D/docs" "$F62_D/keys"; [[ "$F62_T" == keys/new.pub ]] || f62_cfg "$F62_D" '.attestation = {required: false, custody: "signer", verify_with: "keys/old.pub"}'
  printf 'x\n' > "$F62_D/docs/k"; s36_commit "$F62_D" k; s36_branch "$F62_D" o; printf '* @t\n' > "$F62_D/$F62_T"; [[ "$F62_T" != keys/new.pub ]] || f62_cfg "$F62_D" '.attestation = {required: false, custody: "signer", verify_with: "keys/new.pub"}'
  [[ "$F62_T" != keys/old.pub ]] || f62_cfg "$F62_D" 'del(.attestation)'
  s36_commit "$F62_D" o; f62_fc "$F62_D" o pass; [[ "$S36_ERR" =~ changes\ the\ enforcement\ layer\ \([^\)]*"$F62_T" ]] || F62_BAD="$F62_BAD [$F62_T is not named]"
done
s36_verdict "0262 base g: the enforcement-path report names the ownership file in its three places and the signers file the base or the pull request names" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-base-rules-0262

# >>> SHARD-BEGIN forge-signers-0262 tier=slow cost=95
if shard_region forge-signers-0262; then
# THE SIGNATURES OF A PULL REQUEST ARE VERIFIED AGAINST THE SIGNERS FILE ITS BASE HOLDS (row 92), at the close and at
# the walk, where the base's approval block judges and its custody is a key.
F6="$WORK/f62sign"; mkdir -p "$F6"
if ! { ssh-keygen -q -t ed25519 -N '' -C ka -f "$F6/ka" && ssh-keygen -q -t ed25519 -N '' -C kb -f "$F6/kb" && printf 'p\n' > "$F6/p" && ssh-keygen -Y sign -f "$F6/ka" -n setlist-attestation "$F6/p"; } >/dev/null 2>&1; then
  skip "0262 signers: SKIPPED BY NAME, ssh-keygen -Y is unavailable here"
else
F62_PA="a@example.invalid $(cat "$F6/ka.pub")"; F62_PB="b@example.invalid $(cat "$F6/kb.pub")"; F62_VW=.claude/approvers.pub
f62_att() { ( cd "$1" && s36_env bash "$ROOT/scripts/spec-attest.sh" "specs/${4:-0002-other}.md" --key "$F6/$2" --approver "$3@example.invalid" ) >"$1.att" 2>&1 || F62_BAD="$F62_BAD [attest: $(tail -n 1 "$1.att")]"; }
f62_spec() { # f62_spec <dir> <ACTIVE|CLOSED> [goal]
  local rep='- pending'; [[ "$2" == ACTIVE ]] || rep="$(printf -- '- QA Pass 1 verdicts:\n\n```qa-pass-1\n1: PASS\n```\n\n- QA Pass 2 (human): done\n\n- Architecture diagram: no impact\n\n```close-review\nround 1: PASS\n1: PASS\n```')"
  printf '# Spec 0002 - other\n\nStatus: %s\n\n## Goal\n%s\n\n## Closing report\n\n%s\n' "$2" "${3:-Other.}" "$rep" > "$1/specs/0002-other.md"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0002 | Other | %s | n |\n' "$2" > "$1/specs/STATUS.md"
}
f62_sg() { # f62_sg <dir> <custody> [link]: spec 0002 ACTIVE on main, approved by key A, the signers file holding A
  s36_full "$1"; mkdir -p "$1/specs/attest" "$1/src" "$1/keys"; git -C "$1" rm -q --ignore-unmatch .claude/status.json
  f62_cfg "$1" ".scaffolded = true | .gate_command = \"true\" | .gates = {commit: \"\", close: \"true\", push: \"true\"} | .attestation = {required: true, custody: \"$2\", verify_with: \"$F62_VW\"}"
  if [[ -n "${3:-}" ]]; then printf '%s\n' "$F62_PA" > "$1/keys/a.pub"; ln -s ../keys/a.pub "$1/$F62_VW"; else printf '%s\n' "$F62_PA" > "$1/$F62_VW"; fi
  f62_spec "$1" ACTIVE; f62_att "$1" ka a; s36_commit "$1" "0002 active"
}
f62_close() { printf 'w\n' > "$1/src/F.txt"; f62_spec "$1" CLOSED; }
f62_refused() { # f62_refused <instance> <branch>: refused, and the line after the signature says whose file it was read against
  s36_fc "$1" "$2"; [[ "$S36_RC" -eq 1 && -n "$S36_TOK" ]] || F62_BAD="$F62_BAD [$2: $(s36_fwhy)]"
  f62_has "$S36_ERR" "[SLH-ATTEST-UNSIGNED]"; f62_has "$S36_ERR" "[FC-ATTESTATION-FROM-BASE]: approval signatures are verified here against the $F62_VW the base holds"; f62_has "$S36_ERR" "Next: land the change to the signers file first"; f62_not "$S36_ERR" "../base/"
}
for F62_C in signer ci-secret; do
  F62_D="$F6/$F62_C"; F62_BAD=""; f62_sg "$F62_D" "$F62_C"
  s36_branch "$F62_D" ok; f62_close "$F62_D"; f62_att "$F62_D" ka a; s36_commit "$F62_D" ok; f62_fc "$F62_D" ok pass; f62_not "$S36_ERR" "FC-ATTESTATION-FROM-BASE"
  s36_branch "$F62_D" evil; f62_close "$F62_D"; printf '%s\n' "$F62_PB" >> "$F62_D/$F62_VW"; f62_att "$F62_D" kb b; s36_commit "$F62_D" evil; f62_refused "$F62_D" evil
  s36_branch "$F62_D" key; printf '%s\n' "$F62_PB" >> "$F62_D/$F62_VW"; s36_commit "$F62_D" key; f62_fc "$F62_D" key pass "changes the signers file $F62_VW,"
  f62_land "$F62_D" key; s36_branch "$F62_L" then; f62_close "$F62_L"; f62_att "$F62_L" kb b; s36_commit "$F62_L" then; f62_fc "$F62_L" then pass
  s36_verdict "0262 signers a ($F62_C): a close signed by the key its own pull request enrols is refused with its route; the key alone, then the close, both pass" "$F62_BAD"
done
# b: the walk reads the specs ACTIVE at the tip: 0002 closes under key A while 0003 stays ACTIVE, its approval signed again
F62_D="$F6/walk"; F62_BAD=""; f62_sg "$F62_D" signer; F62_ROW='| 0003 | Next | ACTIVE | n |\n'
printf '# Spec 0003 - next\n\nStatus: ACTIVE\n\n## Goal\nNext.\n\n## Closing report\n\n- pending\n' > "$F62_D/specs/0003-next.md"; printf "$F62_ROW" >> "$F62_D/specs/STATUS.md"; f62_att "$F62_D" ka a 0003-next; s36_commit "$F62_D" "0003 active"
for F62_T in walk walkok; do
  s36_branch "$F62_D" "$F62_T"; f62_close "$F62_D"; printf "$F62_ROW" >> "$F62_D/specs/STATUS.md"; f62_att "$F62_D" ka a; printf '%s\n' "$F62_PB" >> "$F62_D/$F62_VW"
  [[ "$F62_T" == walkok ]] || f62_att "$F62_D" kb b 0003-next
  s36_commit "$F62_D" "$F62_T"
done
git -C "$F62_D" checkout -q walk; f62_refused "$F62_D" walk; [[ "$S36_TOK" == ATTEST-REFUSED ]] || F62_BAD="$F62_BAD [token $S36_TOK]"
f62_fc "$F62_D" walkok pass
s36_verdict "0262 signers b: an ACTIVE spec approved again by the key its own pull request enrols is refused at the walk, and passes where the approval is by a key the base lists" "$F62_BAD"
F62_D="$F6/signer"
F62_BAD=""; s36_branch "$F62_D" rot; f62_close "$F62_D"; printf '%s\n' "$F62_PB" > "$F62_D/$F62_VW"; f62_att "$F62_D" ka a; s36_commit "$F62_D" rot; f62_fc "$F62_D" rot pass "the change applies from the next pull request"
s36_verdict "0262 signers c: a pull request that replaces the key, approved by the key the base lists, passes" "$F62_BAD"
# d: the signers file of the base is a link to another file of the tree
F62_D="$F6/link"; F62_BAD=""; f62_sg "$F62_D" signer link
s36_branch "$F62_D" ok; f62_close "$F62_D"; f62_att "$F62_D" ka a; s36_commit "$F62_D" ok; f62_fc "$F62_D" ok pass
s36_branch "$F62_D" evil; f62_close "$F62_D"; printf '%s\n' "$F62_PB" >> "$F62_D/keys/a.pub"; f62_att "$F62_D" kb b; s36_commit "$F62_D" evil; f62_refused "$F62_D" evil
s36_verdict "0262 signers d: where the signers file is a link in the tree, the file it names at the base is the one read, and a key added to it is refused the same" "$F62_BAD"
# f: a second file whose name differs in case alone, which a file system that ignores case puts in the place of the first
F62_D="$F6/signer"; F62_BAD=""; git -C "$F62_D" checkout -q main; s36_branch "$F62_D" other; f62_close "$F62_D"; f62_att "$F62_D" kb b; s36_commit "$F62_D" other
printf '%s\n' "$F62_PB" > "$F6/other.pub"; F62_T="$(git -C "$F62_D" hash-object -w "$F6/other.pub")"
git -C "$F62_D" -c core.ignorecase=false update-index --add --cacheinfo "100644,$F62_T,.claude/Approvers.pub"; git -C "$F62_D" -c core.hooksPath=/dev/null commit -q -m case
[[ "$(git -C "$F62_D" ls-tree -r --name-only HEAD .claude | grep -ci 'approvers.pub')" -eq 2 ]] || F62_BAD="[the fixture holds one name]"
s36_fc "$F62_D" other; [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[SLH-ATTEST-UNSIGNED]"* && "$S36_ERR" != *"../base/"* ]] || F62_BAD="$F62_BAD [$(s36_fwhy)]"; git -C "$F62_D" checkout -q -f main
s36_verdict "0262 signers f: a second signers file whose name differs in case alone signs nothing, on a file system that ignores case as on one that does not" "$F62_BAD"
# g: a signers file kept in the tree through a filter of the runner is read as the checkout decodes it
F62_PWD="$PWD"; F62_D="$F6/filter"; F62_BAD=""; f62_sg "$F62_D" signer; printf '.claude/approvers.pub filter=f62\n' > "$F62_D/.gitattributes"; rm -f "$F62_D/$F62_VW.b"; base64 < "$F62_D/$F62_VW" | tr -d '\n' > "$F62_D/$F62_VW.b"; mv "$F62_D/$F62_VW.b" "$F62_D/$F62_VW"; s36_commit "$F62_D" filter
printf '[filter "f62"]\n\tclean = base64 | tr -d \047\\\\n\047\n\tsmudge = base64 -d\n' > "$F6/filter.gc"
F62_KPATH="${GIT_CONFIG_GLOBAL-}"; export GIT_CONFIG_GLOBAL="$F6/filter.gc"; rm -f "$F62_D/$F62_VW"; git -C "$F62_D" checkout -q -- "$F62_VW"
[[ "$(cat "$F62_D/$F62_VW")" == "$F62_PA" ]] || F62_BAD="[the fixture does not decode]"
s36_branch "$F62_D" ok; f62_close "$F62_D"; f62_att "$F62_D" ka a; s36_commit "$F62_D" ok; f62_fc "$F62_D" ok pass
s36_branch "$F62_D" evil; f62_close "$F62_D"; printf '%s\n' "$F62_PB" >> "$F62_D/$F62_VW"; f62_att "$F62_D" kb b; s36_commit "$F62_D" evil; s36_fc "$F62_D" evil; [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[SLH-ATTEST-UNSIGNED]"* ]] || F62_BAD="$F62_BAD [evil: $(s36_fwhy)]"
F62_T="${TMPDIR-}"; mkdir -p "$F6/rel/t"; cd "$F6/rel" || exit 1; export TMPDIR=t; f62_fc "$F62_D" ok pass; s36_fc "$F62_D" evil; [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[SLH-ATTEST-UNSIGNED]"* ]] || F62_BAD="$F62_BAD [evil, a relative TMPDIR: $(s36_fwhy)]"
cd "$F62_PWD" || exit 1; if [[ -n "$F62_T" ]]; then export TMPDIR="$F62_T"; else unset TMPDIR; fi
s36_branch "$F62_D" add; f62_close "$F62_D"; printf '%s\n' "$F62_PB" >> "$F62_D/$F62_VW"; f62_att "$F62_D" ka a; s36_commit "$F62_D" add; f62_fc "$F62_D" add pass "changes the signers file"
if [[ -n "$F62_KPATH" ]]; then export GIT_CONFIG_GLOBAL="$F62_KPATH"; else unset GIT_CONFIG_GLOBAL; fi
s36_verdict "0262 signers g: a signers file a git filter decodes signs a close as the checkout reads it, and a key added to it signs nothing" "$F62_BAD"
# h: an encoding named by the pull request makes a file that lists a retired key hash to the blob of the base
F62_D="$F6/enc"; F62_BAD=""; f62_sg "$F62_D" signer; printf '# %s\n' "$F62_PB" >> "$F62_D/$F62_VW"; s36_commit "$F62_D" retired
for F62_T in own other; do
  s36_branch "$F62_D" "$F62_T"; f62_close "$F62_D"; f62_att "$F62_D" kb b; mkdir -p "$F62_D/keys"; printf '%s\n#~\n %s\n' "$F62_PA" "$F62_PB" > "$F62_D/keys/y"
  if [[ "$F62_T" == own ]]; then printf '.claude/approvers.pub working-tree-encoding=HZ\n' > "$F62_D/.gitattributes"; rm -f "$F62_D/$F62_VW"; ln -s ../keys/y "$F62_D/$F62_VW"; s36_commit "$F62_D" own
  else s36_commit "$F62_D" other; printf '../keys/y' > "$F6/enc.link"; F62_O="$(git -C "$F62_D" hash-object -w "$F6/enc.link")"; git -C "$F62_D" -c core.ignorecase=false update-index --add --cacheinfo "120000,$F62_O,.claude/Approvers.pub"
    printf '.claude/approvers.pub working-tree-encoding=HZ\n' > "$F62_D/.gitattributes"; git -C "$F62_D" add .gitattributes; git -C "$F62_D" -c core.hooksPath=/dev/null commit -q -m link; fi
  s36_fc "$F62_D" "$F62_T"; [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[SLH-ATTEST-UNSIGNED]"* ]] || F62_BAD="$F62_BAD [$F62_T: $(s36_fwhy)]"; git -C "$F62_D" checkout -q -f main
done
s36_verdict "0262 signers h: no attribute of the pull request chooses the signers file: a retired key behind an encoding signs nothing, by link or by a second name" "$F62_BAD"
# i: a filter of the runner whose command is a script of the tree: the pull request rewrites the script
F62_D="$F6/script"; F62_BAD=""; f62_sg "$F62_D" signer; mkdir -p "$F62_D/tools"; printf 'cat\n' > "$F62_D/tools/dec.sh"; printf '.claude/approvers.pub filter=f62s\n' > "$F62_D/.gitattributes"; s36_commit "$F62_D" script
printf '[filter "f62s"]\n\tclean = cat\n\tsmudge = sh tools/dec.sh\n' > "$F6/script.gc"; F62_KPATH="${GIT_CONFIG_GLOBAL-}"; export GIT_CONFIG_GLOBAL="$F6/script.gc"
s36_branch "$F62_D" ok; f62_close "$F62_D"; f62_att "$F62_D" ka a; s36_commit "$F62_D" ok; f62_fc "$F62_D" ok pass
s36_branch "$F62_D" evil; f62_close "$F62_D"; f62_att "$F62_D" kb b; printf 'cat\nprintf "%%s\\n" "%s"\n' "$F62_PB" > "$F62_D/tools/dec.sh"; s36_commit "$F62_D" evil; s36_fc "$F62_D" evil; [[ "$S36_RC" -eq 1 && "$S36_ERR" == *"[SLH-ATTEST-UNSIGNED]"* ]] || F62_BAD="$F62_BAD [evil: $(s36_fwhy)]"
if [[ -n "$F62_KPATH" ]]; then export GIT_CONFIG_GLOBAL="$F62_KPATH"; else unset GIT_CONFIG_GLOBAL; fi
s36_verdict "0262 signers i: a filter whose command is a script of the tree does not let a pull request write the signers file the close reads" "$F62_BAD"
# e: a base that names a file it lacks is judged as before; one whose file cannot be read stops the check
F62_D="$F6/none"; F62_BAD=""; f62_sg "$F62_D" signer; git -C "$F62_D" rm -q "$F62_VW"; s36_commit "$F62_D" none; mkdir -p "$F62_D/.claude"
s36_branch "$F62_D" first; f62_close "$F62_D"; printf '%s\n' "$F62_PB" > "$F62_D/$F62_VW"; f62_att "$F62_D" kb b; s36_commit "$F62_D" first; f62_fc "$F62_D" first pass
F62_D="$F6/signer"; git -C "$F62_D" checkout -q rot
for F62_T in --follow-symlinks "$(git -C "$F62_D" rev-parse "main:$F62_VW")"; do
  f62_shim "$F6/bin" git "$F62_T"; F62_KPATH="$PATH"; PATH="$F6/bin:$PATH"; s36_fc "$F62_D" rot; PATH="$F62_KPATH"
  [[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"could not read the signers file"*"Next: set fetch-depth: 0"* ]] || F62_BAD="$F62_BAD [a git that fails at $F62_T: $(s36_fwhy)]"
done
s36_verdict "0262 signers e: a base that names a signers file it lacks takes the first one from the pull request, and a signers file that cannot be read stops the check" "$F62_BAD"
fi
fi; shard_region_end
# <<< SHARD-END forge-signers-0262

# >>> SHARD-BEGIN forge-grow-0262 tier=push cost=23
if shard_region forge-grow-0262; then
# THE GROW REFUSES WHAT IT CANNOT MERGE BEFORE ITS FIRST WRITE (rows 105, 107, 172), and its roles line names a step
# that can be taken (row 160). Each refusal leaves the tree as it was, and the step its Next line names completes.
F6="$WORK/f62grow"; mkdir -p "$F6"
f62_grow_refused() { # f62_grow_refused <dir> [text wanted...]: ST-GROW-FORGE, the tree and the clone's config as they were
  local d="$1" b t; shift; b="$(s36_snap "$d")"; s36_stamp "$d" "$F62_SA"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-GROW-FORGE]"*"Nothing has been written"* ]] || F62_BAD="$F62_BAD [$(s36_why)]"
  [[ "$(s36_snap "$d")" == "$b" ]] || F62_BAD="$F62_BAD [the tree moved]"
  for t in "$@"; do f62_has "$S36_OUT" "$t"; done
}
f62_n=0
while IFS='|' read -r F62_X F62_W F62_Y; do
  f62_n=$((f62_n + 1)); F62_D="$F6/t$f62_n"; f62_add "$F62_D"; F62_BAD=""; f62_cfg "$F62_D" "$F62_X"; s36_commit "$F62_D" cfg; git -C "$F62_D" checkout -q -b grow
  f62_grow_refused "$F62_D" "$F62_W" "correct the named keys"
  git -C "$F62_D" checkout -q main; f62_cfg "$F62_D" "$F62_Y"; s36_commit "$F62_D" fixed; git -C "$F62_D" checkout -q -B grow
  s36_stamp "$F62_D" "$F62_SA"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [after the step: $(s36_why)]"
  s36_verdict "0262 grow a: a forge config where $F62_W is refused before the first write, and grows once corrected" "$F62_BAD"
done <<'ROWS'
.gate_command = ["true"]|"gate_command" is not a string|.gate_command = "true"
.plugin = "2.21.0"|"plugin" is not an object|del(.plugin)
.audit = "x"|"audit" is not an object|del(.audit)
.gates = []|"gates" is not an object|del(.gates)
.gates = {close: ["true"]}|a tier of "gates" is not a string|.gates = {close: "true"}
ROWS
# b: a trunk recorded in another case than the branch
F62_D="$F6/twin"; f62_add "$F62_D"; F62_BAD=""; f62_cfg "$F62_D" '.trunk = "Main"'; s36_commit "$F62_D" cfg; git -C "$F62_D" checkout -q -b grow
f62_grow_refused "$F62_D" "records the trunk 'Main', and the branch is spelled 'main'" 'set "trunk" in .claude/sdd.json to the branch as it is spelled'
s36_verdict "0262 grow b: a trunk recorded in another case than the branch is refused before the first write, and the Next line names the key" "$F62_BAD"
# c: recorded roles the tree does not hold, and a list; the step named completes. Roles the tree holds keep both steps.
F62_BAD=""
for F62_X in '{src: "lib", tests: "spec"}' '{src: ["src", "lib"], tests: "tests"}' '{src: "docs", tests: "tests"}'; do
  f62_n=$((f62_n + 1)); F62_D="$F6/t$f62_n"; f62_add "$F62_D"; f62_cfg "$F62_D" ".roles = $F62_X"; s36_commit "$F62_D" cfg; git -C "$F62_D" checkout -q -b grow
  case "$F62_X" in *docs*) f62_grow_refused "$F62_D" "Next: for the roles, answer src_role and tests_role as .claude/sdd.json records them, or remove" ;; *) f62_grow_refused "$F62_D" 'Next: for the roles, remove "roles" from .claude/sdd.json and commit' ;; esac
  git -C "$F62_D" checkout -q main; f62_cfg "$F62_D" 'del(.roles)'; s36_commit "$F62_D" fixed; git -C "$F62_D" checkout -q -B grow; s36_stamp "$F62_D" "$F62_SA"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [after the step: $(s36_why)]"
done
s36_verdict "0262 grow c: where the recorded roles are not in the tree, or are a list, the Next line is to take roles out, and the grow then completes" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-grow-0262

# >>> SHARD-BEGIN forge-grow-base-0262 tier=push cost=16
if shard_region forge-grow-base-0262; then
# THE BASELINE A GROW RECORDS IS THE TRUNK TIP (row 78): a set this repository had and took out is no frame for it.
F6="$WORK/f62gb"; mkdir -p "$F6"; F62_D="$F6/was"; F62_BAD=""
s36_seed "$F62_D"; mkdir -p "$F62_D/tests"; printf 't\n' > "$F62_D/tests/t.py"; printf 'k\n' > "$F62_D/docs/k"; s36_commit "$F62_D" tests
s36_stamp "$F62_D" "${F62_SA}trunk=main\n"; s36_commit "$F62_D" solo; s36_unstamp "$F62_D" --yes; git -C "$F62_D" rm -rq --ignore-unmatch .claude .githooks .github >/dev/null; s36_commit "$F62_D" removed
printf 'y = 2\n' >> "$F62_D/src/app.py"; s36_commit "$F62_D" "between the two"
s36_stamp "$F62_D" "$F62_FA"; s36_commit "$F62_D" add; F62_T="$(git -C "$F62_D" rev-parse main)"
git init -q --bare "$F6/was.git"; git -C "$F62_D" remote add origin "$F6/was.git"; git -C "$F62_D" -c core.hooksPath=/dev/null push -q origin main
git -C "$F62_D" checkout -q -b grow; s36_stamp "$F62_D" "$F62_SA"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="[grow: $(s36_why)]"; f62_has "$S36_OUT" "the tip of refs/heads/main"
[[ "$(jq -r .audit.baseline "$F62_D/.claude/sdd.json")" == "$F62_T" ]] || F62_BAD="$F62_BAD [baseline $(jq -r .audit.baseline "$F62_D/.claude/sdd.json"), the tip is $F62_T]"
s36_commit "$F62_D" grow; git -C "$F62_D" checkout -q main; git -C "$F62_D" -c core.hooksPath=/dev/null merge -q --no-ff -m "Merge pull request #9 from grow" grow
F62_O="$(s36_env git -C "$F62_D" push origin main 2>&1)" || F62_BAD="$F62_BAD [the first push: $(printf '%s\n' "$F62_O" | grep -E 'VIOLATION|SLH-' | head -2 | cut -c1-200)]"
s36_verdict "0262 baseline a: a repository whose earlier set was taken out, then the check added and grown, records the trunk tip, and its first push is clean" "$F62_BAD"
# b: a pre-push that stands is refused, and the Next line serves the hook of an older set and one of the user's own
F62_BAD=""; for F62_T in older own; do
  F62_D="$F6/$F62_T"; f62_add "$F62_D"; if [[ "$F62_T" == older ]]; then cp "$ROOT/templates/git-hooks/pre-push" "$F62_D/.githooks/pre-push"; else printf '#!/bin/sh\nexit 0\n' > "$F62_D/.githooks/pre-push"; fi
  s36_commit "$F62_D" hook; git -C "$F62_D" checkout -q -b grow; s36_stamp "$F62_D" "$F62_SA"; [[ "$S36_RC" -eq 1 ]] || F62_BAD="$F62_BAD [$F62_T: $(s36_why)]"
  f62_has "$S36_OUT" "a file an older Setlist set left there (git rm it and commit). Move a hook of your own, one Setlist did not write, out of .githooks to a directory of its own."
done
s36_verdict "0262 baseline b: a grow over a standing pre-push is refused, and its Next line says what to do with an older set's hook and with the user's own" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-grow-base-0262

# >>> SHARD-BEGIN forge-grow-stop-0262 tier=slow cost=39
if shard_region forge-grow-stop-0262; then
# WHAT A GROW THAT STOPS LEAVES (rows 77, 76). The mv that puts the config in its place fails, the last write of both.
F6="$WORK/f62gs"; mkdir -p "$F6/bin"
printf '#!/bin/bash\ncase "${@: -1}" in */.claude/sdd.json) exit 5 ;; esac\nexec %q "$@"\n' "$(command -v mv)" > "$F6/bin/mv"; chmod +x "$F6/bin/mv"
for F62_T in with without; do
  F62_D="$F6/$F62_T"; f62_add "$F62_D"; F62_BAD=""; [[ "$F62_T" == with ]] || { git -C "$F62_D" rm -q .claude/stamp-record.json; s36_commit "$F62_D" norec; }
  git -C "$F62_D" checkout -q -b grow; s36_stamp "$F62_D" "$F62_SA" PATH="$F6/bin:$PATH"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-WRITE-FAILED] the grow could not move .claude/sdd.json into place"* ]] || F62_BAD="[the grow did not stop: $(s36_why)]"
  [[ -z "$(git -C "$F62_D" status --short -- .claude/sdd.json .claude/stamp-record.json)" && -z "$(find "$F62_D/.claude" -maxdepth 1 -name '*.json.*')" ]] || F62_BAD="$F62_BAD [left: $(git -C "$F62_D" status --short -- .claude)]"
  if [[ "$F62_T" == with ]]; then f62_has "$S36_OUT" "and .claude/sdd.json and .claude/stamp-record.json are as they were before this run"; else f62_has "$S36_OUT" "with no record beside it"; [[ ! -e "$F62_D/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [a record is left]"; fi
  git -C "$F62_D" stash -q -u; s36_stamp "$F62_D" "$F62_SA"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [the retry: $(s36_why)]"
  if [[ "$F62_T" == with ]]; then f62_has "$S36_OUT" "this run wrote and those of the forge add"; else f62_has "$S36_OUT" "this run wrote and the files of the forge check it found"; fi
  s36_verdict "0262 grow stop a ($F62_T an add's record): a grow that stops at the config leaves the config and the record as they stood, says so, and completes after its Next line" "$F62_BAD"
done
# b: the grow to the full set stopped at the same write makes no team file, its Next line names the grow, and the grow again completes
F62_D="$F6/full"; s36_full "$F62_D" 'profile=solo\n'; F62_BAD=""; up_rf() { S36_RC=0; S36_OUT="$(s36_env "$@" 2>&1)" || S36_RC=$?; }
up_rf env PATH="$F6/bin:$PATH" bash "$ROOT/scripts/refresh-instance.sh" --apply --grow "$F62_D"
[[ "$S36_RC" -eq 1 && -z "$(f62_left "$F62_D")" && "$(jq -r .profile "$F62_D/.claude/sdd.json")" == solo ]] || F62_BAD="[$(s36_why) left: $(f62_left "$F62_D")]"
f62_has "$S36_OUT" "then run /setlist-sdd:upgrade grow again"
up_rf bash "$ROOT/scripts/refresh-instance.sh" --apply --grow "$F62_D"; [[ "$S36_RC" -eq 0 && "$(jq -r '.profile // "full"' "$F62_D/.claude/sdd.json")" == full ]] || F62_BAD="$F62_BAD [again: $(s36_why)]"
[[ "$(jq -r '.files[".github/CODEOWNERS"] // "unnamed"' "$F62_D/.claude/stamp-record.json")" == "$(git hash-object --no-filters "$F62_D/.github/CODEOWNERS")" ]] || F62_BAD="$F62_BAD [the record does not name the ownership file]"
s36_verdict "0262 grow stop b: a grow to the full set that stops at the config leaves no ownership file, names the grow in its Next line, and the grow again reaches the full set with the file recorded" "$F62_BAD"
# c: the ownership file an earlier plugin left there, at the template bytes, is named by the record; one that was edited is not
for F62_T in same edited; do
  F62_D="$F6/left-$F62_T"; s36_full "$F62_D" 'profile=solo\n'; F62_BAD=""; mkdir -p "$F62_D/.github"; cp "$ROOT/templates/root/github/CODEOWNERS.tmpl" "$F62_D/.github/CODEOWNERS"; [[ "$F62_T" == same ]] || printf '* @me\n' >> "$F62_D/.github/CODEOWNERS"; F62_O="$(cat "$F62_D/.github/CODEOWNERS")"
  up_rf bash "$ROOT/scripts/refresh-instance.sh" --apply --grow "$F62_D"; [[ "$S36_RC" -eq 0 && "$(cat "$F62_D/.github/CODEOWNERS")" == "$F62_O" ]] || F62_BAD="[$(s36_why)]"
  F62_O="$(jq -r '.files | has(".github/CODEOWNERS")' "$F62_D/.claude/stamp-record.json")"; case "$F62_T:$F62_O" in same:true|edited:false) ;; *) F62_BAD="$F62_BAD [named: $F62_O]" ;; esac
  s36_verdict "0262 grow stop c ($F62_T): an ownership file a stopped grow left is named by the record at the template bytes, and never where somebody edited it" "$F62_BAD"
done
fi; shard_region_end
# <<< SHARD-END forge-grow-stop-0262

# >>> SHARD-BEGIN forge-record-0262 tier=push cost=19
if shard_region forge-record-0262; then
# THE RECORD OF THE ADD, read and no longer taken at its word (rows 88, 101, 86).
F6="$WORK/f62rec"; mkdir -p "$F6"; f62_n=0; F62_BAD=""
for F62_T in forge Forge FORGE 'forge ' ' Forge'; do
  f62_n=$((f62_n + 1)); F62_D="$F6/m$f62_n"; f62_add "$F62_D"; git -C "$F62_D" rm -q .claude/sdd.json; jq --arg m "$F62_T" '.mode = $m' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" mode
  F62_S="$(s36_snap "$F62_D")"; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\n"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-RECORD-KEPT]"* && "$(s36_snap "$F62_D")" == "$F62_S" ]] || F62_BAD="$F62_BAD [mode \"$F62_T\": $(s36_why)]"
done
s36_verdict "0262 record a: a full stamp over a kept forge record is refused with nothing written, however the mode is cased or spaced" "$F62_BAD"
# b: the check edited and its entry in the record edited to match: replaced, its copy kept and named, never called a
# file Setlist delivered.
for F62_T in committed uncommitted; do
  F62_D="$F6/$F62_T"; f62_add "$F62_D"; F62_BAD=""; printf '# mine\n' >> "$F62_D/.claude/hooks/forge-check.sh"; F62_O="$(cat "$F62_D/.claude/hooks/forge-check.sh")"
  jq --arg b "$(git hash-object --no-filters "$F62_D/.claude/hooks/forge-check.sh")" '.files[".claude/hooks/forge-check.sh"] = $b' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"
  [[ "$F62_T" == uncommitted ]] || s36_commit "$F62_D" mine
  s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 0 && "$(cat "$F62_D/.claude/hooks/forge-check.sh.setlist-backup" 2>/dev/null)" == "$F62_O" ]] || F62_BAD="[no copy kept: $(s36_why)]"
  cmp -s "$ROOT/scripts/forge-check.sh" "$F62_D/.claude/hooks/forge-check.sh" || F62_BAD="$F62_BAD [the check is not this plugin's]"
  f62_not "$S36_OUT" "it held bytes Setlist delivered"; f62_has "$S36_OUT" ".claude/hooks/forge-check.sh.setlist-backup is the previous copy this run kept, to compare and delete"
  s36_verdict "0262 record b ($F62_T): a check edited with its record entry is replaced, its previous copy kept and named by the closing line" "$F62_BAD"
done
# c: a directory of the user at the place of the backup (row 86, refuted): it is untouched, and nothing is lost
F62_D="$F6/dir"; f62_add "$F62_D"; F62_BAD=""; F62_T=.githooks/setlist-hook-lib.sh; printf '# mine\n' >> "$F62_D/$F62_T"; F62_O="$(cat "$F62_D/$F62_T")"
mkdir "$F62_D/$F62_T.setlist-backup"; printf 'the file of the user\n' > "$F62_D/$F62_T.setlist-backup/setlist-hook-lib.sh"; s36_commit "$F62_D" mine; s36_refresh "$F62_D" --apply
[[ "$(cat "$F62_D/$F62_T.setlist-backup/setlist-hook-lib.sh")" == "the file of the user" ]] || F62_BAD="[the file of the user moved]"
[[ "$(cat "$F62_D/$F62_T")" == "$F62_O" || "$(cat "$F62_D/$F62_T".[0-9]*.setlist-backup 2>/dev/null)" == "$F62_O" ]] || F62_BAD="$F62_BAD [the edit is nowhere: $(s36_why)]"
s36_verdict "0262 record c: a directory of the user standing where the backup goes keeps its file, and the edited library is not lost" "$F62_BAD"
# d: the same add at the bytes of a release the list names: replaced with no copy, and the remove then leaves nothing
F62_D="$F6/rel"; F62_BAD=""
if up_forge "$F62_D" && rm_tree "$F6/t"; then
  up_old "$F6/t" "$F62_D" .claude/hooks/forge-check.sh; jq --arg b "$(up_blob "$F62_D/.claude/hooks/forge-check.sh")" '.files[".claude/hooks/forge-check.sh"] = $b' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; up_commit "$F62_D" rec
  up_run "$F6/t" --apply "$F62_D"; [[ "$UP_RC" -eq 0 && -z "$(up_backups "$F62_D")" && "$UP_OUT" == *"Commit the changed files."* ]] || F62_BAD="[$(up_why "backups: $(up_backups "$F62_D")")]"
  up_commit "$F62_D" refreshed; s36_unstamp "$F62_D" --yes; [[ "$S36_RC" -eq 0 && ! -e "$F62_D/.claude/sdd.json" && ! -d "$F62_D/.githooks" ]] || F62_BAD="$F62_BAD [remove: $(s36_why)]"
else F62_BAD="[the fixture did not build]"; fi
s36_verdict "0262 record d: a forge add at the bytes of a listed release is refreshed with no copy kept, and removed leaves nothing of the add" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-record-0262

# >>> SHARD-BEGIN forge-reads-0262 tier=push cost=6
if shard_region forge-reads-0262; then
# WHAT THE ADD READS OF THE REPOSITORY (rows 168 with 0257-L2-F6, 82, 188, 28): the hooks path wherever it is set, a
# repository with no commit, and a bare one. Nothing is written by any of them.
F6="$WORK/f62read"; mkdir -p "$F6"; F62_BAD=""; printf '[core]\n\thooksPath = .githooks\n' > "$F6/hp"
for F62_T in include worktree global environment; do
  F62_D="$F6/$F62_T"; s36_seed "$F62_D"; F62_E=SETLIST_SUITE_NONE=1
  case "$F62_T" in
    include) git -C "$F62_D" config include.path "$F6/hp" ;;
    worktree) git -C "$F62_D" config extensions.worktreeConfig true; git -C "$F62_D" config --worktree core.hooksPath .githooks ;;
    global) F62_E="GIT_CONFIG_GLOBAL=$F6/hp" ;;
    environment) F62_E="GIT_CONFIG_PARAMETERS='core.hooksPath'='.githooks'" ;;
  esac
  s36_stamp "$F62_D" "$F62_FA" "$F62_E"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-CARRIES-MORE]"*"set outside the clone"*"git config --show-origin --get core.hooksPath"* && -z "$(f62_left "$F62_D")" ]] || F62_BAD="$F62_BAD [$F62_T: $(s36_why)]"
done
F62_D="$F6/own"; s36_seed "$F62_D"; git -C "$F62_D" config core.hooksPath .hooks; s36_stamp "$F62_D" "$F62_FA" "GIT_CONFIG_GLOBAL=$F6/hp"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [the clone's own value: $(s36_why)]"
s36_unstamp "$F62_D" --dry-run; f62_has "$S36_OUT" "the forge check alone never sets it"; git -C "$F62_D" config --unset core.hooksPath; s36_unstamp "$F62_D" --dry-run; f62_has "$S36_OUT" "is absent from this clone's own config; the forge check alone never sets it"
s36_verdict "0262 reads a: the add is refused where .githooks is the hooks path by an include, the worktree file, the global file or the environment, and goes on where the clone's own value is another, which the remove reads as that clone's" "$F62_BAD"
F62_BAD=""; for F62_T in "$F62_FA" 'profile=forge\n'; do
  F62_D="$F6/empty$RANDOM"; s36_git "$F62_D"; s36_stamp "$F62_D" "$F62_T"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-NOT-A-REPOSITORY]"*"has no commit yet"*"Next: make the first commit"* && -z "$(f62_left "$F62_D")" ]] || F62_BAD="$F62_BAD [$(s36_why)]"
done
git init -q --bare "$F6/bare.git"; s36_stamp "$F6/bare.git" "$F62_FA"; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"is a bare repository"*"Next: clone it"* ]] || F62_BAD="$F62_BAD [bare: $(s36_why)]"
s36_verdict "0262 reads b: a repository with no commit, its trunk answered or not, and a bare one are each refused in words that name the one step" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-reads-0262

# >>> SHARD-BEGIN forge-words-0262 tier=slow cost=44
if shard_region forge-words-0262; then
# PRINTED LINES THAT WERE UNTRUE OF THE SHAPE THAT MET THEM (rows 71, 79, 87, 89, 109, 159, the custody words).
F6="$WORK/f62words"; mkdir -p "$F6"; F62_W=.github/workflows/setlist-forge-check.yml
F62_D="$F6/move"; f62_add "$F62_D"; F62_BAD=""; printf '# older\n' >> "$F62_D/.githooks/setlist-hook-lib.sh"; f62_cfg "$F62_D" '.plugin.version = "2.19.0"'; s36_commit "$F62_D" older
f62_shim "$F6/bin" mv sdd.json.refresh; PATH="$F6/bin:$PATH" s36_refresh "$F62_D" --apply
[[ "$S36_RC" -eq 1 ]] || F62_BAD="[$(s36_why)]"; f62_has "$S36_OUT" "could not move the rewritten config into place"; f62_has "$S36_OUT" "This run had already delivered .githooks/setlist-hook-lib.sh."; f62_not "$S36_OUT" "jq cannot rewrite"
s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 0 && "$(jq -r .plugin.version "$F62_D/.claude/sdd.json")" != 2.19.0 ]] || F62_BAD="$F62_BAD [retry: $(s36_why)]"
s36_verdict "0262 words a: a forge refresh stopped at the move of the config names that step and what it had delivered, and the run again completes" "$F62_BAD"
F62_BAD=""; F62_D="$F6/link"; f62_add "$F62_D"; s36_full "$F6/linkfull"
for F62_T in "$F62_D" "$F6/linkfull"; do
  rm -f "$F62_T/$F62_W"; ln -s nowhere.yml "$F62_T/$F62_W"; s36_commit "$F62_T" link
  s36_refresh "$F62_T"; f62_has "$S36_OUT" "$F62_W: is a link to nothing, so no workflow runs the check"; f62_not "$S36_OUT" "missing, would be delivered"
  s36_refresh "$F62_T" --apply; [[ "$S36_RC" -eq 0 && -L "$F62_T/$F62_W" ]] || F62_BAD="$F62_BAD [apply: $(s36_why)]"
  rm -f "$F62_T/$F62_W"; s36_refresh "$F62_T" --apply; cmp -s "$ROOT/templates/root/$F62_W" "$F62_T/$F62_W" || F62_BAD="$F62_BAD [not delivered once the link is gone: $(s36_why)]"
  [[ "$F62_T" != "$F62_D" ]] || f62_has "$S36_OUT" "delivered the workflow of the check, $F62_W."
done
s36_verdict "0262 words b: a workflow that is a link to nothing is said to be one on both profiles and left, and once it is removed the next refresh delivers the workflow, which the forge closing line names" "$F62_BAD"
F62_BAD=""; F62_D="$F6/over"; s36_full "$F62_D"; git -C "$F62_D" rm -q .claude/hooks/trunk-audit.sh; f62_cfg "$F62_D" '.profile = "forge"'; s36_commit "$F62_D" over
s36_branch "$F62_D" pr; printf 'd\n' > "$F62_D/docs/n.md"; s36_commit "$F62_D" n; s36_fc "$F62_D" pr
[[ "$S36_RC" -eq 2 && -z "$S36_TOK" ]] || F62_BAD="[$(s36_fwhy)]"; f62_has "$S36_ERR" "[SLH-AUDIT-MISSING]"; f62_has "$S36_ERR" 'remove "profile" from .claude/sdd.json'
git -C "$F62_D" config core.hooksPath .githooks; s36_refresh "$F62_D"; f62_has "$S36_OUT" "the record names a set that is not the forge check alone"; f62_not "$S36_OUT" "a later stamp wrote"
f62_cfg "$F62_D" 'del(.profile)'; s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 0 && -f "$F62_D/.claude/hooks/trunk-audit.sh" ]] || F62_BAD="$F62_BAD [the step given does not end it: $(s36_why)]"
s36_verdict "0262 words c: a forge config over a larger set whose audit is missing is given the step the upgrade takes, and the step ends in the audit delivered" "$F62_BAD"
F62_BAD=""; for F62_T in none names; do
  F62_D="$F6/set-$F62_T"; s36_seed "$F62_D"; mkdir -p "$F62_D/.claude" "$F62_D/tests"; printf 't\n' > "$F62_D/tests/t.py"
  if [[ "$F62_T" == none ]]; then printf '{"model":"opus"}\n'; else printf '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":".claude/hooks/stop-hook.sh"}]}]}}\n'; fi > "$F62_D/.claude/settings.json"
  s36_commit "$F62_D" settings; s36_stamp "$F62_D" "${S36_ANS}mode=retrofit\ntrunk=main\n"; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [$(s36_why)]"
  if [[ "$F62_T" == none ]]; then f62_has "$S36_OUT" "the session hooks are NOT WIRED"; else f62_not "$S36_OUT" "NOT WIRED"; fi
done
s36_verdict "0262 words d: a stamp that keeps a settings file naming no session hook says they are not wired, and one that names a hook is not told so" "$F62_BAD"
F62_BAD=""; F62_D="$F6/open"; f62_add "$F62_D"; s36_branch "$F62_D" pr; printf 'd\n' > "$F62_D/docs/n.md"; s36_commit "$F62_D" n
printf '#!/usr/bin/env bash\ncase "$1" in repos/*/rules/*) printf "200\\n[]\\n" ;; repos/*/protection) printf "404\\n{\\"message\\":\\"Branch not protected\\"}\\n" ;; *) printf "200\\n{}\\n" ;; esac\n' > "$F6/stub.sh"; chmod +x "$F6/stub.sh"
s36_fc "$F62_D" pr --forge github --repo owner/repo --forge-query "$F6/stub.sh"; [[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS ("* ]] || F62_BAD="[$(s36_fwhy)]"
f62_has "$S36_ERR" "[FC-FORGE-UNPROTECTED]"; f62_has "$S36_ERR" "land on it. The verdict above stands"; f62_not "$S36_ERR" "none declared"
printf '#!/usr/bin/env bash\nprintf "500\\n{}\\n"\n' > "$F6/stub.sh"; s36_fc "$F62_D" pr --forge github --repo owner/repo --forge-query "$F6/stub.sh"
[[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [no answer: $(s36_fwhy)]"; f62_has "$S36_ERR" "did not answer the protection query"; f62_not "$S36_ERR" "none declared"
s36_verdict "0262 words e: an unprotected trunk, and a forge that does not answer, are reported to the forge check alone without a custody it never asks" "$F62_BAD"
# f: a configured push gate runs, for each way a config names one or none: the gate leaves a mark outside the tree
F62_BAD=""; F62_D="$F6/gate"; f62_add "$F62_D"; cp "$F62_D/.claude/sdd.json" "$F6/plain.json"; f62_n=0
for F62_T in '.|no' '.gates={commit:"",close:$g,push:""}|no' '.gates={commit:"",close:"",push:$g}|yes' '.gate_command=$g|yes'; do
  f62_n=$((f62_n + 1)); s36_branch "$F62_D" "g$f62_n"; jq --arg g "printf ran > '$F6/mark$f62_n'" "${F62_T%|*}" "$F6/plain.json" > "$F62_D/.claude/sdd.json"; printf '%s\n' "$f62_n" > "$F62_D/docs/n.md"; s36_commit "$F62_D" gate; s36_fc "$F62_D" "g$f62_n"
  F62_G=no; [[ ! -e "$F6/mark$f62_n" ]] || F62_G=yes
  [[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS ("* && "$F62_G" == "${F62_T#*|}" ]] || F62_BAD="$F62_BAD [${F62_T%|*}: the gate ran: $F62_G, $(s36_fwhy)]"
done
s36_verdict "0262 words f: the forge check alone runs the push gate that gates.push or gate_command names, and no other" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-words-0262

# >>> SHARD-BEGIN forge-second-0262 tier=slow cost=58
if shard_region forge-second-0262; then
# WHAT THE SECOND READING FOUND IN THE BYTES OF THIS SPEC, each case red on them.
F6="$WORK/f62second"; mkdir -p "$F6/bin" "$F6/mv"; F62_BAD=""
# a: the copy of the record that fails part way is never put back over the record
printf '#!/bin/bash\nfor a in "$@"; do case "$a" in *.before.*) printf partial > "$a"; exit 1 ;; esac; done\nexec %q "$@"\n' "$(command -v cp)" > "$F6/bin/cp"; chmod +x "$F6/bin/cp"
F62_D="$F6/copy"; f62_add "$F62_D"; s36_branch "$F62_D" grow; F62_O="$(git hash-object "$F62_D/.claude/stamp-record.json")"
s36_stamp "$F62_D" "$F62_SA" "PATH=$F6/bin:$PATH"; [[ "$S36_RC" -eq 1 && "$(git hash-object "$F62_D/.claude/stamp-record.json")" == "$F62_O" ]] || F62_BAD="[the record moved: $(s36_why)]"
f62_has "$S36_OUT" "keep a copy of .claude/stamp-record.json"; [[ -z "$(ls -a "$F62_D/.claude" | grep -F .before.)" ]] || F62_BAD="$F62_BAD [a partial copy is left]"
s36_verdict "0262 second a: a grow whose copy of the record fails part way leaves the record as it stood and no copy beside it" "$F62_BAD"
# b: the gate of the base and the merged one each judge the merge as it was made, and not what the other one left
F62_BAD=""; F62_D="$F6/trees"; f62_add "$F62_D"; f62_gate "$F62_D" 'test -f README.md'; s36_commit "$F62_D" gate
s36_branch "$F62_D" heal; git -C "$F62_D" rm -q README.md; f62_gate "$F62_D" 'touch README.md'; s36_commit "$F62_D" heal; f62_fc "$F62_D" heal GATE-RED "is the push gate of the base"
git -C "$F62_D" checkout -q main; f62_gate "$F62_D" 'test ! -e out.d && mkdir out.d'; s36_commit "$F62_D" fresh
s36_branch "$F62_D" both; f62_gate "$F62_D" 'test ! -e out.d && mkdir out.d && true'; printf 'd\n' > "$F62_D/docs/b.md"; s36_commit "$F62_D" both; f62_fc "$F62_D" both pass
# a file renamed onto the config is not the config changed alone
s36_branch "$F62_D" ren; cp "$F62_D/.claude/sdd.json" "$F62_D/docs/big.json"; s36_commit "$F62_D" big; git -C "$F62_D" checkout -q main; git -C "$F62_D" -c core.hooksPath=/dev/null merge -q --no-ff ren -m ren
s36_branch "$F62_D" onto; f62_gate "$F62_D" 'true'; git -C "$F62_D" rm -q docs/big.json; : > "$F62_D/out.d"; s36_commit "$F62_D" onto; f62_fc "$F62_D" onto GATE-RED "is the push gate of the base"
s36_verdict "0262 second b: the push gate of the base runs in a tree the merged gate has not touched, both ways, and a config beside a file taken out is not a config alone" "$F62_BAD"
# c: the stray audit taken out on a branch is judged with the trunk's audit, which the trunk carries (since 0272; before,
# the check could not run and gave the step below); the step itself still ends in a pass
F62_BAD=""; F62_D="$F6/stray"; f62_add "$F62_D"; cp "$ROOT/scripts/trunk-audit.sh" "$F62_D/.claude/hooks/trunk-audit.sh"; s36_commit "$F62_D" stray
s36_branch "$F62_D" out; git -C "$F62_D" rm -q .claude/hooks/trunk-audit.sh; s36_commit "$F62_D" out; s36_fc "$F62_D" out
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS ("* ]] || F62_BAD="[$(s36_fwhy)]"; f62_has "$S36_ERR" "[FC-PROFILE-FORGE-OVER-SET]"; f62_not "$S36_ERR" "SLH-AUDIT-MISSING"
f62_cfg "$F62_D" '.profile = "solo"'; git -C "$F62_D" rm -q --cached .claude/stamp-record.json; mv "$F62_D/.claude/stamp-record.json" "$F6/stray.rec"; s36_refresh "$F62_D" --apply; s36_commit "$F62_D" "the step given"; s36_fc "$F62_D" out
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS ("* ]] || F62_BAD="$F62_BAD [the step given: $(s36_fwhy)]"
s36_verdict "0262 second c: a branch that takes a stray audit out of a forge add is judged with the trunk's audit and passes, and the solo step still ends in a pass" "$F62_BAD"
# d: a record whose mode is spelled another way: the refresh names the spelling and the one letter to mend, and arms nothing
F62_BAD=""; F62_D="$F6/mode"; f62_add "$F62_D"; jq '.mode = "Forge"' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" mode
s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 1 ]] || F62_BAD="[$(s36_why)]"; f62_has "$S36_OUT" "spells its mode another way"; f62_has "$S36_OUT" 'set "mode" to "forge"'; f62_not "$S36_OUT" 'set it to "solo"'
jq '.mode = "forge"' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 0 && -z "$(s36_settings "$F62_D")" ]] || F62_BAD="$F62_BAD [the step given: $(s36_why)]"
s36_verdict "0262 second d: a refresh over a forge record spelled Forge names the spelling, and the step it gives ends in the refresh with nothing armed" "$F62_BAD"
# e: a forge refresh stopped at the config, run again: the record names the bytes on disk
F62_BAD=""; F62_D="$F6/retry"; f62_add "$F62_D"; for F62_T in .githooks/setlist-hook-lib.sh .claude/hooks/forge-check.sh; do
  printf '# older\n' >> "$F62_D/$F62_T"; jq --arg p "$F62_T" --arg b "$(git hash-object --no-filters "$F62_D/$F62_T")" '.files[$p] = $b' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; done
f62_cfg "$F62_D" '.plugin.version = "2.19.0"'; s36_commit "$F62_D" older; f62_shim "$F6/mv" mv sdd.json.refresh; PATH="$F6/mv:$PATH" s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 1 ]] || F62_BAD="[$(s36_why)]"
s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [retry: $(s36_why)]"
for F62_T in .githooks/setlist-hook-lib.sh .claude/hooks/forge-check.sh; do [[ "$(jq -r --arg p "$F62_T" '.files[$p]' "$F62_D/.claude/stamp-record.json")" == "$(git hash-object --no-filters "$F62_D/$F62_T")" ]] || F62_BAD="$F62_BAD [the record names other bytes of $F62_T]"; done
s36_verdict "0262 second e: a forge refresh stopped at the config and run again leaves a record that names the bytes on disk" "$F62_BAD"
# f: a grow to full stopped at any file before the config is finished by the same command run again
F62_BAD=""; f62_n=0; s36_seed "$F6/g"; mkdir -p "$F6/g/tests"; printf 't\n' > "$F6/g/tests/t.py"; s36_commit "$F6/g" t; s36_stamp "$F6/g" "${F62_SA}trunk=main\n"; s36_commit "$F6/g" solo
for F62_T in .claude/hooks/scope-hook.sh .claude/agents/spec-reader.md .githooks/pre-push; do
  f62_n=$((f62_n + 1)); F62_D="$F6/g$f62_n"; cp -R "$F6/g" "$F62_D"; mkdir -p "$F6/s$f62_n"
  # an edited git hook is refused before any write, so that one is met missing
  case "$F62_T" in .githooks/*) git -C "$F62_D" rm -q "$F62_T" ;; *) printf '# older\n' >> "$F62_D/$F62_T" ;; esac; s36_commit "$F62_D" older
  printf '#!/bin/bash\ncase "${@: -1}" in */%s) : > %q; exit 1 ;; esac\nexec %q "$@"\n' "$F62_T" "$F6/s$f62_n/hit" "$(command -v mv)" > "$F6/s$f62_n/mv"; chmod +x "$F6/s$f62_n/mv"
  PATH="$F6/s$f62_n:$PATH" s36_refresh "$F62_D" --apply --grow; [[ "$S36_RC" -ne 0 && -e "$F6/s$f62_n/hit" && "$(jq -r .profile "$F62_D/.claude/sdd.json")" == solo ]] || F62_BAD="$F62_BAD [$F62_T: $(s36_why)]"
  s36_refresh "$F62_D" --apply --grow; [[ "$S36_RC" -eq 0 && "$(jq -r '.profile // "full"' "$F62_D/.claude/sdd.json")" == full && -f "$F62_D/$F62_T" ]] && ! grep -q '^# older$' "$F62_D/$F62_T" || F62_BAD="$F62_BAD [$F62_T, run again: $(s36_why)]"
done
s36_verdict "0262 second f: a grow to the full set stopped at a session hook, a stamped file or a git hook is finished by the grow run again" "$F62_BAD"
# h: the copy the gate of the base runs in answers git as the clone does
F62_D="$F6/stat"; f62_add "$F62_D"; F62_BAD=""
for F62_T in 'git diff-files --quiet' 'git diff-index --quiet MERGE_HEAD'; do
  git -C "$F62_D" checkout -q main; f62_gate "$F62_D" "$F62_T"; s36_commit "$F62_D" "$F62_T"; s36_branch "$F62_D" "st${#F62_T}"; f62_gate "$F62_D" "$F62_T && true"; printf 'n\n' > "$F62_D/docs/n.md"; s36_commit "$F62_D" st; f62_fc "$F62_D" "st${#F62_T}" pass
done
s36_verdict "0262 second h: a gate of the base that asks git whether a file changed passes on a sound merge" "$F62_BAD"
# i: a forge refresh stopped at the record, run again: the record names all four files, and the copy kept is named
F62_BAD=""; F62_D="$F6/atrec"; f62_add "$F62_D"; printf '# mine\n' >> "$F62_D/.claude/hooks/forge-check.sh"; f62_cfg "$F62_D" '.plugin.version = "2.19.0"'
jq --arg b "$(git hash-object --no-filters "$F62_D/.claude/sdd.json")" '.files[".claude/sdd.json"] = $b' "$F62_D/.claude/stamp-record.json" > "$F62_D.j"; cat "$F62_D.j" > "$F62_D/.claude/stamp-record.json"; s36_commit "$F62_D" older
F62_O="$(git hash-object "$F62_D/.claude/sdd.json")"; f62_shim "$F6/mvr" mv stamp-record.json.refresh; PATH="$F6/mvr:$PATH" s36_refresh "$F62_D" --apply
[[ "$S36_RC" -eq 1 && "$(git hash-object "$F62_D/.claude/sdd.json")" == "$F62_O" && -z "$(ls -a "$F62_D/.claude" | grep -F .before.)" ]] || F62_BAD="[the stop: $(s36_why)]"; f62_has "$S36_OUT" "it and .claude/sdd.json are as they were before this run"
s36_refresh "$F62_D" --apply; [[ "$S36_RC" -eq 0 ]] || F62_BAD="$F62_BAD [retry: $(s36_why)]"; f62_has "$S36_OUT" "forge-check.sh.setlist-backup stood before this run"
for F62_T in .claude/sdd.json .githooks/setlist-hook-lib.sh .claude/hooks/forge-check.sh .github/workflows/setlist-forge-check.yml; do [[ "$(jq -r --arg p "$F62_T" '.files[$p]' "$F62_D/.claude/stamp-record.json")" == "$(git hash-object --no-filters "$F62_D/$F62_T")" ]] || F62_BAD="$F62_BAD [the record names other bytes of $F62_T]"; done
s36_verdict "0262 second i: a forge refresh stopped at the record puts the config back, and run again records all four files and names the copy the first run kept" "$F62_BAD"
# j: a file renamed out of the enforcement layer is reported
F62_BAD=""; F62_D="$F6/away"; f62_add "$F62_D"; s36_branch "$F62_D" aw; git -C "$F62_D" mv .github/workflows/setlist-forge-check.yml docs/wf.yml; s36_commit "$F62_D" aw; f62_fc "$F62_D" aw pass "changes the enforcement layer (.github/workflows/setlist-forge-check.yml)"
s36_verdict "0262 second j: the workflow renamed to another place is named by the enforcement report" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END forge-second-0262
