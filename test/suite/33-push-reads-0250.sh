# Shard 33: what a push reads, second pass (spec 0250). Sourced by test/run-tests.sh.
#
# =============================================================================
# A CRASH IS NEVER A VERDICT, AND NO TOOL THAT DIES MID-READ IS AN EMPTY ANSWER. An audit that dies is named a
# crash; a role that names no directory is refused; a fold of case or of slashes is done in the shell and a
# text tool that dies refuses by name; the forge check judges the approval block under the base that carries
# it; a branch the remote holds as a symbolic ref onto its trunk is audited as the trunk; a branch without its
# own configuration is scanned under the trunk commit it leaves from; a submodule setting hides no gitlink;
# a tilde hooks path is expanded as git expands it; the retired-hooks edit leaves a fork; a commented row is
# not the active spec; an empty driver field stays empty; two ids compare as strings. Every case runs
# through the hook's or the script's own entry, in a scratch repository under $WORK, under a scratch HOME.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S33_HOME="$WORK/s33-home"; mkdir -p "$S33_HOME"
printf '[user]\n\tname = S33\n\temail = s33@example.invalid\n[commit]\n\tgpgsign = false\n[init]\n\tdefaultBranch = main\n' > "$S33_HOME/.gitconfig"
S33_SHAPED="const api_key = \"$(sx_join EXAMPLE_NOT_A_REAL _SEC RET_ 0123456789)\";"
S33_TR="$(command -v tr)"; S33_AWK="$(command -v awk)"
s33() { # s33 <cmd...>: the command under the scratch HOME, no system or ambient git config, no skip variable
  env -u GIT_CONFIG_GLOBAL -u GIT_CONFIG_PARAMETERS -u GIT_CONFIG_COUNT -u XDG_CONFIG_HOME -u SETLIST_SKIP_HOOKS \
    -u SETLIST_SKIP_TRUNK_AUDIT -u CLAUDE_CONFIG_DIR HOME="${S33_H:-$S33_HOME}" GIT_CONFIG_NOSYSTEM=1 "$@"
}
s33_c() { s33 git -C "$1" add -A >/dev/null 2>&1; s33 git -C "$1" -c core.hooksPath=/dev/null commit -q --allow-empty -m "$2" >/dev/null 2>&1; }
s33_sdd() { local d="$1"; shift; jq "$@" "$d/.claude/sdd.json" > "$d/.claude/sdd.new" && mv "$d/.claude/sdd.new" "$d/.claude/sdd.json"; }
S33_BASE="$WORK/s33-base"
s33_base() { # s33_base: one stamped instance on main with a bare remote, built once
  [[ -d "$S33_BASE/.git" ]] && return 0
  mkdir -p "$S33_BASE" && s33 git -C "$S33_BASE" init -q -b main || return 1
  printf 'project_name=S33\nstack=bash\nworking_mode=solo\nui=no\ndesign_surface=no\nplanning_model=\nexecution_model=\ntrunk=main\n' > "$S33_BASE.ans"
  s33 bash "$ROOT/scripts/stamp.sh" "$S33_BASE.ans" "$S33_BASE" > "$S33_BASE.stamp.log" 2>&1 || return 1
  s33_c "$S33_BASE" stamp || return 1
  s33 git init -q --bare -b main "$S33_BASE.git" && s33 git -C "$S33_BASE" remote add origin "$S33_BASE.git" \
    && s33 git -C "$S33_BASE" -c core.hooksPath=/dev/null push -q origin main >/dev/null 2>&1
}
s33_copy() { # s33_copy <name>: S33_D, a copy of the base and of its remote
  S33_D="$WORK/s33-$1"
  s33_base && cp -R "$S33_BASE" "$S33_D" && cp -R "$S33_BASE.git" "$S33_D.git" && s33 git -C "$S33_D" remote set-url origin "$S33_D.git"
}
s33_push() { S33_OUT="$(cd "$S33_D" && s33 env CLAUDE_PLUGIN_ROOT="${S33_PLUGIN:-$ROOT}" ${S33_PATH:+PATH="$S33_PATH"} git push "$@" 2>&1)"; S33_RC=$?; }
s33_has() { grep -qF -- "$1" <<< "$S33_OUT"; }
s33_why() { printf 'rc=%s: %s' "$S33_RC" "$(printf '%s' "$S33_OUT" | grep -E 'SLH-|FC-|setlist|rows|audited|Next|PASS|could not' | head -6 | tr '\n' '|' | cut -c1-500)"; }
s33_next_after() { # s33_next_after <code>: 0 when the line after the first line naming <code> is a Next line
  printf '%s\n' "$S33_OUT" | awk -v c="$1" 'f { exit ($0 ~ /^Next: /) ? 0 : 1 } index($0, c) { f = 1 } END { if (!f) exit 1 }'
}
s33_shim() { # s33_shim <dir> <tool> <word>: a <tool> first on PATH that dies (exit 137) when an argument contains <word>
  local real; real="$(command -v "$2")"; mkdir -p "$1"
  printf '#!/usr/bin/env bash\nfor x in "$@"; do case "$x" in *%s*) exit 137 ;; esac; done\nexec "%s" "$@"\n' "$3" "$real" > "$1/$2"; chmod +x "$1/$2"
}
s33_attest_on() { # s33_attest_on: S33_D requires approval (custody signer), committed and pushed
  s33_sdd "$S33_D" '.attestation = {"required": true, "custody": "signer", "verify_with": ".claude/approvers.pub"}'
  : > "$S33_D/.claude/approvers.pub"; s33_c "$S33_D" attest; s33 git -C "$S33_D" -c core.hooksPath=/dev/null push -q origin main >/dev/null 2>&1
}
s33_active_unapproved() { # s33_active_unapproved <branch>: on a new branch, spec 0001 ACTIVE with no approval, then src code
  s33 git -C "$S33_D" checkout -q -b "$1" main
  [[ -f "$S33_D/.claude/status.json" ]] && s33 git -C "$S33_D" rm -q .claude/status.json
  printf '# Spec 0001\nStatus: ACTIVE\n\nbody\n' > "$S33_D/specs/0001-x.md"
  printf '\n| Spec | Title | Status | Note |\n|---|---|---|---|\n| 0001 | X | ACTIVE | x |\n' >> "$S33_D/specs/STATUS.md"
  s33_c "$S33_D" "spec 0001 active"; mkdir -p "$S33_D/src"; echo y > "$S33_D/src/a.js"; s33_c "$S33_D" build
}
# The audit stand-in for the crash cases: a plugin root holding only scripts/trunk-audit.sh.
s33_fake_audit() { mkdir -p "$WORK/s33-fake/scripts"; printf '#!/usr/bin/env bash\n%s\n' "$1" > "$WORK/s33-fake/scripts/trunk-audit.sh"; }

# >>> SHARD-BEGIN crash-0250 tier=fast cost=7
if shard_region crash-0250; then
# F4. An audit that ends at exit 3 or more (a signal, an interpreter crash) printed the history-violation
# sentence and a Next line pointing at violations never printed; the forge check printed AUDIT-VIOLATION.
if s33_copy crash; then
  echo d > "$S33_D/d.md"; s33_c "$S33_D" docs
  for S33_BODY in 'exit 139' 'kill -9 $$'; do
    s33_fake_audit "$S33_BODY"; S33_PLUGIN="$WORK/s33-fake" s33_push --dry-run origin main
    if [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-AUDIT-CRASHED]' && s33_has 'without a verdict' && ! s33_has 'did not arrive through a closed spec' && s33_next_after 'SLH-AUDIT-CRASHED'; then
      ok "0250 F4: an audit that dies ($S33_BODY) is refused at push as a crash (SLH-AUDIT-CRASHED, its Next line), never as a history violation"
    else bad "0250 F4: an audit that dies ($S33_BODY) is refused at push as a crash" "$(s33_why)"; fi
  done
  s33_fake_audit 'echo "trunk audit: started"; exit 1'; S33_PLUGIN="$WORK/s33-fake" s33_push --dry-run origin main
  if [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-AUDIT-CRASHED]' && s33_has 'without the line that counts' && s33_next_after 'SLH-AUDIT-CRASHED'; then
    ok "0250 F4: an audit that ends at exit 1 without its tally line is refused by code (SLH-AUDIT-CRASHED) with its Next line"
  else bad "0250 F4: an audit that ends at exit 1 without its tally line is refused by code" "$(s33_why)"; fi
  s33_fake_audit 'echo "audited 1 commits on main: 0 clean, 0 chore merges (unverifiable), 1 violations"; exit 1'; S33_PLUGIN="$WORK/s33-fake" s33_push --dry-run origin main
  if [[ "$S33_RC" -ne 0 ]] && s33_has 'did not arrive through a closed spec' && ! s33_has 'SLH-AUDIT-CRASHED'; then
    ok "0250 F4 control: an audit that reports a violation (exit 1, its tally printed) still reads as a history violation"
  else bad "0250 F4 control: an audit that reports a violation still reads as a history violation" "$(s33_why)"; fi
  s33_fake_audit 'echo "setlist [SLH-X]: own refusal" >&2; echo "Next: fix it" >&2; exit 2'; S33_PLUGIN="$WORK/s33-fake" s33_push --dry-run origin main
  if [[ "$S33_RC" -ne 0 ]] && ! s33_has 'did not arrive through a closed spec' && ! s33_has 'SLH-AUDIT-CRASHED'; then
    ok "0250 F4 control: an audit that refuses by itself (exit 2) adds no crash line and no history sentence"
  else bad "0250 F4 control: an audit that refuses by itself (exit 2) adds no crash line and no history sentence" "$(s33_why)"; fi
  s33 git -C "$S33_D" checkout -q -b spec/0001-x main; echo e > "$S33_D/e.md"; s33_c "$S33_D" e
  s33_fake_audit 'exit 139'
  S33_FC_ERR="$WORK/s33-fc.err"
  S33_OUT="$(cd "$S33_D" && s33 env CLAUDE_PLUGIN_ROOT="$WORK/s33-fake" bash "$ROOT/scripts/forge-check.sh" --base main --head spec/0001-x --forge none 2>"$S33_FC_ERR")"; S33_RC=$?
  if [[ "$S33_RC" -eq 2 && -z "$S33_OUT" ]] && grep -qF '[SLH-AUDIT-CRASHED]' "$S33_FC_ERR" && grep -q '^Next: ' "$S33_FC_ERR"; then
    ok "0250 F4: the forge check reads an audit that dies as could not run (exit 2, no token, SLH-AUDIT-CRASHED and its Next line), never AUDIT-VIOLATION"
  else bad "0250 F4: the forge check reads an audit that dies as could not run" "rc=$S33_RC stdout=[$S33_OUT] $(head -c 300 "$S33_FC_ERR" | tr '\n' '|')"; fi
else bad "0250 F4: fixture" "the stamped base was not built"; fi
fi; shard_region_end
# <<< SHARD-END crash-0250

# >>> SHARD-BEGIN roles-empty-0250 tier=fast cost=13
if shard_region roles-empty-0250; then
# F5. A role that names no directory guarded nothing: "./", "/", "//" and "././" audited clean, "" beside
# another role was skipped, and the library dropped "." in silence.
for S33_ROLE in './' '/' '//' '././' '' '.'; do
  S33_N="${S33_ROLE//\//s}"; S33_N="${S33_N//./d}"; s33_copy "role-x$S33_N" || { bad "0250 F5: fixture" "no base"; break; }
  s33_sdd "$S33_D" --arg r "$S33_ROLE" '.roles = {"src": "src", "extra": $r}'; s33_c "$S33_D" "roles"
  S33_OUT="$(s33 bash "$ROOT/scripts/trunk-audit.sh" "$S33_D" 2>&1)"; S33_RC=$?
  if [[ "$S33_RC" -eq 2 ]] && s33_has '[SLH-ROLES-SHAPE]' && s33_has 'names no directory' && s33_has 'remove that entry'; then
    ok "0250 F5: the audit refuses the role \"$S33_ROLE\" (SLH-ROLES-SHAPE: it names no directory)"
  else bad "0250 F5: the audit refuses the role \"$S33_ROLE\"" "$(s33_why)"; fi
  mkdir -p "$S33_D/src"; echo y > "$S33_D/src/a.js"; s33 git -C "$S33_D" add src
  S33_OUT="$(cd "$S33_D" && s33 env CLAUDE_PLUGIN_ROOT="$ROOT" git commit -qm feature 2>&1)"; S33_RC=$?
  if [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-ROLES-SHAPE]' && s33_has '.claude/sdd.json' && s33_has '"roles"' && s33_next_after 'SLH-ROLES-SHAPE'; then
    ok "0250 F5: a commit under the role \"$S33_ROLE\" is refused, the Next line naming the file, the key and the role"
  else bad "0250 F5: a commit under the role \"$S33_ROLE\" is refused with its Next line" "$(s33_why)"; fi
  s33 git -C "$S33_D" reset -q
done
# The way out: the corrected file staged with the bad one at HEAD is committed through the hooks, and the
# audit reads clean once it lands.
if s33_copy role-fix; then
  s33_sdd "$S33_D" '.roles = {"src": "src", "extra": "./"}'; s33_c "$S33_D" "a role that names nothing"
  s33_sdd "$S33_D" '.roles = {"src": "src", "tests": "tests"}'; s33 git -C "$S33_D" add .claude/sdd.json
  S33_OUT="$(cd "$S33_D" && s33 env CLAUDE_PLUGIN_ROOT="$ROOT" git commit -qm "name the directory" 2>&1)"; S33_RC=$?
  S33_A="$(s33 bash "$ROOT/scripts/trunk-audit.sh" "$S33_D" 2>&1)"; S33_ARC=$?
  if [[ "$S33_RC" -eq 0 && "$S33_ARC" -eq 0 ]] && grep -q ' 0 violations' <<< "$S33_A"; then
    ok "0250 F5: the commit that corrects the role is accepted (the bad file at HEAD, the corrected one staged) and the audit reads clean after it"
  else bad "0250 F5: the commit that corrects the role is accepted and the audit reads clean after it" "commit $(s33_why); audit rc=$S33_ARC $(printf '%s' "$S33_A" | tail -2 | tr '\n' '|')"; fi
fi
# Controls: a role spelled with a slash or a leading ./ still names its directory.
for S33_ROLE in 'src/' './src'; do
  s33_copy "role-ok${S33_ROLE//[\/.]/x}" || break
  s33_sdd "$S33_D" --arg r "$S33_ROLE" '.roles = {"src": $r}'; s33_c "$S33_D" roles
  mkdir -p "$S33_D/src"; echo y > "$S33_D/src/a.js"; s33_c "$S33_D" "direct feature"
  S33_OUT="$(s33 bash "$ROOT/scripts/trunk-audit.sh" "$S33_D" 2>&1)"; S33_RC=$?
  if [[ "$S33_RC" -eq 1 ]] && s33_has 'SLH-DIRECT-COMMIT'; then ok "0250 F5 control: the role \"$S33_ROLE\" is accepted and a direct commit under it is refused"
  else bad "0250 F5 control: the role \"$S33_ROLE\" is accepted and a direct commit under it is refused" "$(s33_why)"; fi
done
fi; shard_region_end
# <<< SHARD-END roles-empty-0250

# >>> SHARD-BEGIN fold-0250 tier=fast cost=11
if shard_region fold-0250; then
# 0241-a. A text tool that dies mid-read turned a role, an owner or the live page into an empty answer.
S33_SH="$WORK/s33-shims"; s33_shim "$S33_SH/s" tr '-s'; s33_shim "$S33_SH/u" tr '[:upper:]'; s33_shim "$S33_SH/live" awk '__para'
if s33_copy fold-walk; then
  s33_attest_on; s33_active_unapproved work
  for S33_K in s u; do
    S33_PATH="$S33_SH/$S33_K:$PATH" s33_push --dry-run origin work
    if [[ "$S33_RC" -ne 0 ]] && s33_has 'SLH-ATTEST-MISSING'; then ok "0250 0241-a: the approval walk still refuses an unapproved build with a tr that dies ($S33_K)"
    else bad "0250 0241-a: the approval walk still refuses an unapproved build with a tr that dies ($S33_K)" "$(s33_why)"; fi
  done
fi
if s33_copy fold-page; then
  s33_attest_on; s33_active_unapproved work
  S33_PATH="$S33_SH/live:$PATH" s33_push --dry-run origin work
  if [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-NO-TOOLCHAIN]' && s33_has 'live text of specs/STATUS.md'; then
    ok "0250 0241-a: an awk that dies reading the live page refuses by name (SLH-NO-TOOLCHAIN), never as no spec active"
  else bad "0250 0241-a: an awk that dies reading the live page refuses by name" "$(s33_why)"; fi
fi
S33_OWN="$( PATH="$S33_SH/u:$PATH"; . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1
  SLH_CODEOWNERS_STATE=ok; SLH_CODEOWNERS_PATH=.github/CODEOWNERS; SLH_CODEOWNERS_TEXT='src/a.js alice@example.invalid'; SLH_REFUSED=0
  slh_owns_codeowners_check "the close" refuse email "mallory@example.invalid" src/a.js >/dev/null 2>&1; printf '%s' "$SLH_REFUSED" )"
if [[ "$S33_OWN" == 1 ]]; then ok "0250 0241-a: the library's owner fold refuses a closer who is not the owner with a tr that dies on [:upper:]"
else bad "0250 0241-a: the library's owner fold refuses a closer who is not the owner with a tr that dies" "SLH_REFUSED=$S33_OWN"; fi
if s33_copy fold-forge; then
  s33 git -C "$S33_D" checkout -q -b develop main; s33 git -C "$S33_D" checkout -q -b feature develop; echo f > "$S33_D/f.md"; s33_c "$S33_D" f
  S33_OUT="$(cd "$S33_D" && s33 env PATH="$S33_SH/u:$PATH" bash "$ROOT/scripts/forge-check.sh" --base develop --head feature --forge none 2>&1)"; S33_RC=$?
  if [[ "$S33_RC" -eq 0 ]] && s33_has 'not a trunk pull request' && ! s33_has 'SLH-TRUNK-NOT-A-BRANCH'; then
    ok "0250 0241-a: the forge check reads a base that is not the trunk as such with a tr that dies on [:upper:]"
  else bad "0250 0241-a: the forge check reads a base that is not the trunk as such with a tr that dies" "$(s33_why)"; fi
fi
# The remote's branches are read in the shell: the push of a spec branch to a remote holding main is D6.
if s33_copy fold-heads; then
  s33 git -C "$S33_D" checkout -q -b spec/0007-x main; echo n > "$S33_D/n.md"; s33_c "$S33_D" docs
  s33_shim "$S33_SH/heads" awk '/^ref'; S33_PATH="$S33_SH/heads:$PATH" s33_push --dry-run origin spec/0007-x
  if grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'D6' && ! s33_has 'is empty'; then
    ok "0250 0241-a: the remote's branches are read in the shell, so an awk that dies leaves a remote that holds main read as one (D6, not D5)"
  else bad "0250 0241-a: the remote's branches are read in the shell" "$(s33_why)"; fi
fi
# The commit and the merge, under the same dying tr: role code while the active spec has no approval, and role
# code landing on the trunk with no spec closed, are refused by their own codes.
if s33_copy fold-land; then
  S33_LAND=""; s33 git -C "$S33_D" checkout -q -b land; mkdir -p "$S33_D/src"; echo y > "$S33_D/src/a.js"; s33_c "$S33_D" "role code"
  s33 git -C "$S33_D" checkout -q main
  for S33_K in s u; do
    S33_OUT="$(cd "$S33_D" && s33 env PATH="$S33_SH/$S33_K:$PATH" git merge --no-ff -m "land" land 2>&1)"; S33_RC=$?
    [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-CLOSES-NO-SPEC]' || S33_LAND="$S33_LAND merge $S33_K: $(s33_why);"
    s33 git -C "$S33_D" merge --abort >/dev/null 2>&1; s33 git -C "$S33_D" reset -q --hard origin/main
  done
  s33_attest_on; s33_active_unapproved work; echo z > "$S33_D/src/a.js"; s33 git -C "$S33_D" add src/a.js
  for S33_K in s u; do
    S33_OUT="$(cd "$S33_D" && s33 env PATH="$S33_SH/$S33_K:$PATH" git commit -m "role code" 2>&1)"; S33_RC=$?
    [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-ATTEST-MISSING]' || S33_LAND="$S33_LAND commit $S33_K: $(s33_why);"
  done
  if [[ -z "$S33_LAND" ]]; then ok "0250 0241-a: a merge of role code with no spec closed, and a commit of it with no approval, are refused by their own codes with a tr that dies"
  else bad "0250 0241-a: a merge of role code with no spec closed, and a commit of it with no approval, are refused by their own codes with a tr that dies" "$S33_LAND"; fi
fi
fi; shard_region_end
# <<< SHARD-END fold-0250

# >>> SHARD-BEGIN base-block-0250 tier=slow cost=54
if shard_region base-block-0250; then
# 0241-b. A pull request that deletes the approval block was judged under the block it wrote.
s33_fc() { # s33_fc <dir> <head>: the whole forge check under custody forge, the stub answering ok
  S33_OUT="$(cd "$1" && s33 env FC_STUB_MODE=ok bash "$1/.claude/hooks/forge-check.sh" --instance "$1" --base main --head "$2" --forge github --repo o/r --forge-query "$FC_STUB" 2>&1)"; S33_RC=$?; }
s33_noblock() { jq 'del(.attestation)' "$1/.claude/sdd.json" > "$1/.claude/sdd.new" && mv "$1/.claude/sdd.new" "$1/.claude/sdd.json"; }
s33_status3() { printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n| 0002 | Other | ACTIVE | wip |\n| 0003 | Bare | %s | %s |\n' "$2" "$3" > "$1/specs/STATUS.md"; }
S33_F="$WORK/s33-fcb"; fc_forge_fixture "$S33_F" trunk
printf '# Spec 0003 - bare\n\nStatus: ACTIVE\n\n## Goal\nBare.\n\n## Closing report\n- pending\n' > "$S33_F/specs/0003-bare.md"; s33_status3 "$S33_F" ACTIVE wip
s33_c "$S33_F" "0003 active, no approval"
for S33_V in keep free nulled off; do
  s33 git -C "$S33_F" checkout -q -b "spec/0003-$S33_V" main; mkdir -p "$S33_F/src"; printf 'w\n' > "$S33_F/src/G.txt"
  fc_closed_spec 0003 bare > "$S33_F/specs/0003-bare.md"; s33_status3 "$S33_F" CLOSED shipped
  [[ "$S33_V" == free ]] && s33_noblock "$S33_F"
  [[ "$S33_V" == nulled ]] && s33_sdd "$S33_F" '.attestation = null'
  [[ "$S33_V" == off ]] && s33_sdd "$S33_F" '.attestation.required = false'
  s33_c "$S33_F" "close 0003 ($S33_V)"; s33 git -C "$S33_F" checkout -q main
done
s33 git -C "$S33_F" checkout -q -b chore/docs-free main; s33_noblock "$S33_F"; s33_c "$S33_F" "approval off alone"; s33 git -C "$S33_F" checkout -q main
s33_fc "$S33_F" spec/0003-free
if [[ "$S33_RC" -eq 1 ]] && s33_has 'SLH-ATTEST-MISSING' && s33_has '[FC-ATTESTATION-FROM-BASE]'; then
  ok "0250 0241-b: an unapproved close that deletes the approval block is judged under the base's block and refused (SLH-ATTEST-MISSING, the report said)"
else bad "0250 0241-b: an unapproved close that deletes the approval block is refused" "$(s33_why)"; fi
# A jq that dies while the base block is read: the check could not run (exit 2), never the merged file read instead.
s33_shim "$WORK/s33-jqdie" jq 'differs'
S33_OUT="$(cd "$S33_F" && s33 env PATH="$WORK/s33-jqdie:$PATH" FC_STUB_MODE=ok bash "$S33_F/.claude/hooks/forge-check.sh" --instance "$S33_F" --base main --head spec/0003-free --forge github --repo o/r --forge-query "$FC_STUB" 2>&1)"; S33_RC=$?
if [[ "$S33_RC" -eq 2 ]] && s33_has 'could not run: [FC-APPROVAL-BLOCK-UNREAD] jq could not read the approval block' && ! s33_has 'PASS'; then
  ok "0250 0241-b: a jq that dies while the base block is read leaves the check could not run (exit 2), never the merged block read"
else bad "0250 0241-b: a jq that dies while the base block is read leaves the check could not run" "$(s33_why)"; fi
for S33_V in nulled off; do
  s33_fc "$S33_F" "spec/0003-$S33_V"
  if [[ "$S33_RC" -eq 1 ]] && s33_has 'SLH-ATTEST-MISSING' && s33_has '[FC-ATTESTATION-FROM-BASE]'; then
    ok "0250 0241-b: an unapproved close that sets the block $S33_V is judged under the base's block and refused, the report said"
  else bad "0250 0241-b: an unapproved close that sets the block $S33_V is refused under the base's block" "$(s33_why)"; fi
done
s33_fc "$S33_F" spec/0003-keep
if [[ "$S33_RC" -eq 1 ]] && s33_has 'SLH-ATTEST-MISSING' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then ok "0250 0241-b control: the same close keeping the block is refused as before, no report"
else bad "0250 0241-b control: the same close keeping the block is refused as before" "$(s33_why)"; fi
s33_fc "$S33_F" chore/docs-free
if [[ "$S33_RC" -eq 0 ]] && s33_has '[FC-ATTESTATION-FROM-BASE]' && s33_has 'PASS (custody: forge, verified at the forge)'; then
  ok "0250 0241-b: the deletion alone (no role path) passes with the report, the PASS line naming the base's custody"
else bad "0250 0241-b: the deletion alone passes with the report, the PASS line naming the base's custody" "$(s33_why)"; fi
# The control the validator asked for: a base WITHOUT the block, the head adding it with an unapproved and
# an approved close. A block a pull request adds applies to that pull request, as before.
# A base where the block is not in force (absent, null, an empty object, required false): the merged file is read as
# v2.15.0 reads it, so a block the pull request adds or switches on applies to that pull request.
s33_offbase() { # s33_offbase <label> <jq for the base, or empty>
  S33_G="$WORK/s33-fcadd-$1"; fc_fixture "$S33_G" off
  [[ -z "$2" ]] || s33_sdd "$S33_G" "$2"
  mkdir -p "$S33_G/specs/attest"; fc_doc 0001-thing 0001 "$S33_G/specs/0001-thing.md" > "$S33_G/specs/attest/0001.json"
  printf '# Spec 0002 - other\n\nStatus: ACTIVE\n\n## Goal\nOther.\n\n## Closing report\n- pending\n' > "$S33_G/specs/0002-other.md"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n| 0002 | Other | ACTIVE | wip |\n' > "$S33_G/specs/STATUS.md"
  fc_doc 0002-other 0002 "$S33_G/specs/0002-other.md" > "$S33_G/specs/attest/0002.json"; s33_c "$S33_G" "0001 and 0002 approved, no block"
  s33_addblock() { jq '.attestation = {"required":true,"custody":"forge","verify_with":".claude/approvers.pub"}' "$1/.claude/sdd.json" > "$1/.claude/sdd.new" && mv "$1/.claude/sdd.new" "$1/.claude/sdd.json"; }
  s33 git -C "$S33_G" checkout -q -b spec/0002-adds main; mkdir -p "$S33_G/src"; printf 'w\n' > "$S33_G/src/F.txt"
  fc_closed_spec 0002 other > "$S33_G/specs/0002-other.md"; fc_doc 0002-other 0002 "$S33_G/specs/0002-other.md" > "$S33_G/specs/attest/0002.json"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n| 0002 | Other | CLOSED | shipped |\n' > "$S33_G/specs/STATUS.md"
  s33_addblock "$S33_G"; s33_c "$S33_G" "close 0002, add the block"; s33 git -C "$S33_G" checkout -q main
  s33_fc "$S33_G" spec/0002-adds
  if [[ "$S33_RC" -eq 0 ]] && s33_has 'PASS (custody: forge, verified at the forge)' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
    ok "0250 0241-b control: a base whose block is $1, the head switching it on with an approved close: PASS under the block it adds, no report"
  else bad "0250 0241-b control: a base whose block is $1, the head switching it on with an approved close passes" "$(s33_why)"; fi
  printf '# Spec 0003 - bare\n\nStatus: ACTIVE\n\n## Goal\nBare.\n\n## Closing report\n- pending\n' > "$S33_G/specs/0003-bare.md"; s33_status3 "$S33_G" ACTIVE wip
  s33_c "$S33_G" "0003 active, no approval"
  s33 git -C "$S33_G" checkout -q -b spec/0003-adds main; mkdir -p "$S33_G/src"; printf 'w\n' > "$S33_G/src/G.txt"
  fc_closed_spec 0003 bare > "$S33_G/specs/0003-bare.md"; s33_status3 "$S33_G" CLOSED shipped; s33_addblock "$S33_G"
  s33_c "$S33_G" "close 0003, add the block"; s33 git -C "$S33_G" checkout -q main
  s33_fc "$S33_G" spec/0003-adds
  if [[ "$S33_RC" -eq 1 ]] && s33_has 'SLH-ATTEST-MISSING' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
    ok "0250 0241-b: a base whose block is $1, the head switching it on with an unapproved close: refused under the block it adds, as v2.15.0 refuses it"
  else bad "0250 0241-b: a base whose block is $1, the head switching it on with an unapproved close, is refused" "$(s33_why)"; fi
}
# A base whose block requires approval but is not whole (incomplete, an unknown custody, a custody that is not a
# string): the reader of the library does not read it as on, so the merged file is read as v2.15.0 reads it, and a
# pull request can repair the block or switch it off. A base whose file does not parse is refused by the trunk check
# before the approval block is read, on every tree, and keeps one case for that.
s33_good() { printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"},"attestation":{"required":%s,"custody":"forge","verify_with":".claude/approvers.pub"}}\n' "$2" > "$1/.claude/sdd.json"; }
s33_badbase() { # s33_badbase <label> <jq for the base, or the word unparsed>
  S33_B="$WORK/s33-fcbad-$1"; fc_fixture "$S33_B" off
  mkdir -p "$S33_B/specs/attest"; fc_doc 0001-thing 0001 "$S33_B/specs/0001-thing.md" > "$S33_B/specs/attest/0001.json"
  printf '# Spec 0002 - other\n\nStatus: ACTIVE\n\n## Goal\nOther.\n\n## Closing report\n- pending\n' > "$S33_B/specs/0002-other.md"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n| 0002 | Other | ACTIVE | wip |\n' > "$S33_B/specs/STATUS.md"
  fc_doc 0002-other 0002 "$S33_B/specs/0002-other.md" > "$S33_B/specs/attest/0002.json"
  if [[ "$2" == unparsed ]]; then printf '{"trunk":"main", "attestation": {"required": true,\n' > "$S33_B/.claude/sdd.json"; else s33_sdd "$S33_B" "$2"; fi
  s33_c "$S33_B" "a base whose block is $1"
  s33 git -C "$S33_B" checkout -q -b chore/repair main; s33_good "$S33_B" true; s33_c "$S33_B" "repair the block"; s33 git -C "$S33_B" checkout -q main
  if [[ "$2" == unparsed ]]; then
    s33_fc "$S33_B" chore/repair
    if [[ "$S33_RC" -eq 1 ]] && s33_has 'FC-NOT-AN-INSTANCE' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
      ok "0250 0241-b: a base whose file does not parse, the head repairing it alone: the trunk check refuses (FC-NOT-AN-INSTANCE) before the approval block is read, as on v2.15.0"
    else bad "0250 0241-b: a base whose file does not parse, the head repairing it alone: the trunk check refuses before the approval block is read" "$(s33_why)"; fi
    return 0
  fi
  s33 git -C "$S33_B" checkout -q -b chore/switch-off main; s33_good "$S33_B" false; s33_c "$S33_B" "switch the block off"; s33 git -C "$S33_B" checkout -q main
  s33 git -C "$S33_B" checkout -q -b spec/0002-repair main; mkdir -p "$S33_B/src"; printf 'w\n' > "$S33_B/src/F.txt"
  fc_closed_spec 0002 other > "$S33_B/specs/0002-other.md"; fc_doc 0002-other 0002 "$S33_B/specs/0002-other.md" > "$S33_B/specs/attest/0002.json"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n| 0002 | Other | CLOSED | shipped |\n' > "$S33_B/specs/STATUS.md"
  s33_good "$S33_B" true; s33_c "$S33_B" "close 0002 approved, repair the block"; s33 git -C "$S33_B" checkout -q main
  s33_fc "$S33_B" chore/repair
  if [[ "$S33_RC" -eq 0 ]] && s33_has 'PASS (custody: forge' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
    ok "0250 0241-b: a base whose block is $1, the head repairing it alone: PASS under the repaired block, as v2.15.0 reads it"
  else bad "0250 0241-b: a base whose block is $1, the head repairing it alone, passes" "$(s33_why)"; fi
  s33_fc "$S33_B" spec/0002-repair
  if [[ "$S33_RC" -eq 0 ]] && s33_has 'PASS (custody: forge' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
    ok "0250 0241-b: a base whose block is $1, the head repairing it beside an approved close: PASS, as v2.15.0 reads it"
  else bad "0250 0241-b: a base whose block is $1, the head repairing it beside an approved close, passes" "$(s33_why)"; fi
  s33_fc "$S33_B" chore/switch-off
  if [[ "$S33_RC" -eq 0 ]] && s33_has 'PASS (custody: none declared)' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
    ok "0250 0241-b: a base whose block is $1, the head setting required false alone: PASS, as v2.15.0 reads it"
  else bad "0250 0241-b: a base whose block is $1, the head setting required false alone, passes" "$(s33_why)"; fi
  printf '# Spec 0003 - bare\n\nStatus: ACTIVE\n\n## Goal\nBare.\n\n## Closing report\n- pending\n' > "$S33_B/specs/0003-bare.md"; s33_status3 "$S33_B" ACTIVE wip
  s33_c "$S33_B" "0003 active, no approval"
  s33 git -C "$S33_B" checkout -q -b spec/0003-repair main; mkdir -p "$S33_B/src"; printf 'w\n' > "$S33_B/src/G.txt"
  fc_closed_spec 0003 bare > "$S33_B/specs/0003-bare.md"; s33_status3 "$S33_B" CLOSED shipped
  s33_good "$S33_B" true; s33_c "$S33_B" "close 0003 unapproved, repair the block"; s33 git -C "$S33_B" checkout -q main
  s33_fc "$S33_B" spec/0003-repair
  if [[ "$S33_RC" -eq 1 ]] && s33_has 'SLH-ATTEST-MISSING' && ! s33_has 'FC-ATTESTATION-FROM-BASE'; then
    ok "0250 0241-b: a base whose block is $1, the head repairing it beside an unapproved close: refused under the repaired block, as v2.15.0 refuses it"
  else bad "0250 0241-b: a base whose block is $1, the head repairing it beside an unapproved close, is refused" "$(s33_why)"; fi
}
s33_badbase incomplete '.attestation = {"required": true}'
s33_badbase unknown '.attestation = {"required": true, "custody": "bogus", "verify_with": "x"}'
s33_badbase numbered '.attestation = {"required": true, "custody": 7, "verify_with": ".claude/approvers.pub"}'
s33_badbase unparsed unparsed
s33_offbase absent ''
s33_offbase null '.attestation = null'
s33_offbase empty '.attestation = {}'
s33_offbase off '.attestation = {"required": false, "custody": "forge", "verify_with": ".claude/approvers.pub"}'
fi; shard_region_end
# <<< SHARD-END base-block-0250

# >>> SHARD-BEGIN symref-0250 tier=fast cost=10
if shard_region symref-0250; then
# Row 5. A branch the remote holds as a symbolic ref onto its trunk: a push to it moves the trunk.
if s33_copy symref; then
  s33 git --git-dir="$S33_D.git" symbolic-ref refs/heads/master refs/heads/main
  s33 git -C "$S33_D" checkout -q -b sneak main; mkdir -p "$S33_D/src"; echo x > "$S33_D/src/x.js"; s33_c "$S33_D" unspecced
  s33_push origin sneak:master
  if [[ "$S33_RC" -ne 0 ]] && s33_has 'SLH-DIRECT-COMMIT' && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'D8' \
     && [[ "$(s33 git --git-dir="$S33_D.git" rev-parse main)" == "$(s33 git -C "$S33_D" rev-parse main)" ]]; then
    ok "0250 row 5: an unspecced commit pushed through the remote's symbolic ref onto main is audited as the trunk (D8) and refused; the remote's main is unmoved"
  else bad "0250 row 5: a push through the remote's symbolic ref onto main is audited as the trunk" "$(s33_why)"; fi
  # The same push under protocol 0, in the clone and in the global file: the hook asks for protocol 2 itself.
  S33_HP="$WORK/s33-home-p0"; mkdir -p "$S33_HP"; cp "$S33_HOME/.gitconfig" "$S33_HP/.gitconfig"; printf '[protocol]\n\tversion = 0\n' >> "$S33_HP/.gitconfig"
  s33 git -C "$S33_D" config protocol.version 1
  S33_H="$S33_HP" s33_push origin sneak:master
  if [[ "$S33_RC" -ne 0 ]] && s33_has 'SLH-DIRECT-COMMIT' && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'D8' \
     && [[ "$(s33 git --git-dir="$S33_D.git" rev-parse main)" == "$(s33 git -C "$S33_D" rev-parse main)" ]]; then
    ok "0250 row 5: under protocol 0 in the global file and 1 in the clone the alias is still read (D8) and the push refused"
  else bad "0250 row 5: under protocol 0 and 1 the alias is still read (D8)" "$(s33_why)"; fi
  s33 git -C "$S33_D" config --unset protocol.version
  s33 git -C "$S33_D" checkout -q -b notes main; echo n > "$S33_D/n.md"; s33_c "$S33_D" notes
  s33_push --dry-run origin notes:master
  if [[ "$S33_RC" -eq 0 ]] && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'D8' && s33_has 'audited'; then
    ok "0250 row 5 control: a docs commit through the alias is audited as the trunk and passes"
  else bad "0250 row 5 control: a docs commit through the alias is audited and passes" "$(s33_why)"; fi
  s33 git -C "$S33_D" -c core.hooksPath=/dev/null push -q origin main:other >/dev/null 2>&1; s33 git --git-dir="$S33_D.git" symbolic-ref refs/heads/side refs/heads/other
  s33_push --dry-run origin notes:side
  if [[ "$S33_RC" -eq 0 ]] && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'D6'; then ok "0250 row 5 control: a symbolic ref onto a branch that is not the trunk stays D6"
  else bad "0250 row 5 control: a symbolic ref onto another branch stays D6" "$(s33_why)"; fi
  s33 git -C "$S33_D" checkout -q main; echo a > "$S33_D/a.md"; s33_c "$S33_D" a; s33 git -C "$S33_D" -c core.hooksPath=/dev/null push -q origin main >/dev/null 2>&1
  s33_push --force --dry-run origin main~1:master
  if [[ "$S33_RC" -eq 0 ]] && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'D8' && s33_has 'audited'; then
    ok "0250 row 5: a forced rewrite through the alias is audited as a forced rewrite of the trunk by name is"
  else bad "0250 row 5: a forced rewrite through the alias is audited as the trunk" "$(s33_why)"; fi
  # A deletion through the alias deletes the trunk itself on the remote (intake row 38): refused as B8, the remote's main kept.
  s33_push origin :master
  if [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-TRUNK-ALIAS-DELETE]' && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'master B8' \
     && s33 git --git-dir="$S33_D.git" rev-parse -q --verify refs/heads/main >/dev/null; then
    ok "0250 row 38: a deletion through the remote's symbolic ref onto main is refused (B8) and the remote's main is kept"
  else bad "0250 row 38: a deletion through the alias onto the trunk is refused as B8" "$(s33_why)"; fi
  s33_push --dry-run origin :side
  if [[ "$S33_RC" -eq 0 ]] && grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'side B1' && ! s33_has 'SLH-TRUNK-ALIAS-DELETE'; then
    ok "0250 row 38 control: a deletion of a symbolic ref onto a branch that is not the trunk stays B1"
  else bad "0250 row 38 control: a deletion of an alias onto another branch stays B1" "$(s33_why)"; fi
  s33_push --dry-run origin :main
  if grep -E 'setlist pre-push: rows ' <<< "$S33_OUT" | grep -q 'main B1' && ! s33_has 'SLH-TRUNK-ALIAS-DELETE'; then
    ok "0250 row 38 control: a deletion of the trunk by name stays B1, left to the remote"
  else bad "0250 row 38 control: a deletion of the trunk by name stays B1" "$(s33_why)"; fi
fi
fi; shard_region_end
# <<< SHARD-END symref-0250

# >>> SHARD-BEGIN fork-config-0250 tier=fast cost=7
if shard_region fork-config-0250; then
# Row 54. A branch that drops .claude/sdd.json was scanned under the checkout's uncommitted copy.
if s33_copy drop; then
  s33 git -C "$S33_D" checkout -q -b drop main; s33 git -C "$S33_D" rm -q --cached .claude/sdd.json
  mkdir -p "$S33_D/docs"; printf '%s\n' "$S33_SHAPED" > "$S33_D/docs/z.js"; s33 git -C "$S33_D" add docs; s33 git -C "$S33_D" -c core.hooksPath=/dev/null commit -qm "drop the config, add z" >/dev/null 2>&1
  s33_sdd "$S33_D" '.scan_exclusions = ["docs/z.js"]'
  s33_push --dry-run origin drop
  if [[ "$S33_RC" -ne 0 ]] && s33_has '[SLH-SECRET]' && ! s33_has 'SLH-SCAN-EXCLUDED'; then
    ok "0250 row 54: a branch that drops its .claude/sdd.json is scanned under the trunk commit it leaves from, so an uncommitted exclusion in the checkout scopes nothing"
  else bad "0250 row 54: a branch that drops its .claude/sdd.json is scanned under the trunk commit it leaves from" "$(s33_why)"; fi
fi
if s33_copy orphan; then
  s33 git -C "$S33_D" checkout -q --orphan loose; s33 git -C "$S33_D" rm -rq --cached .; rm -f "$S33_D/.claude/sdd.json.tmp"
  mkdir -p "$S33_D/docs"; printf '%s\n' "$S33_SHAPED" > "$S33_D/docs/z.js"; s33 git -C "$S33_D" add docs/z.js; s33 git -C "$S33_D" -c core.hooksPath=/dev/null commit -qm loose >/dev/null 2>&1
  s33 git -C "$S33_D" checkout -q -f main; s33_sdd "$S33_D" '.scan_exclusions = ["docs/z.js"]'
  s33_push --dry-run origin loose
  if [[ "$S33_RC" -eq 0 ]] && s33_has "in this checkout's .claude/sdd.json scan_exclusions"; then
    ok "0250 row 54 control: a branch with no merge base that carries a .claude/sdd.json is still read under the checkout's, and the skip says so"
  else bad "0250 row 54 control: a branch with no merge base is read under the checkout's" "$(s33_why)"; fi
fi
if s33_copy drop-attest; then
  s33_attest_on; s33 git -C "$S33_D" checkout -q -b bare main; s33 git -C "$S33_D" rm -q --cached .claude/sdd.json
  [[ -f "$S33_D/.claude/status.json" ]] && s33 git -C "$S33_D" rm -q .claude/status.json
  printf '# Spec 0001\nStatus: ACTIVE\n\nbody\n' > "$S33_D/specs/0001-x.md"
  printf '\n| Spec | Title | Status | Note |\n|---|---|---|---|\n| 0001 | X | ACTIVE | x |\n' >> "$S33_D/specs/STATUS.md"
  mkdir -p "$S33_D/src"; echo y > "$S33_D/src/a.js"; s33 git -C "$S33_D" add specs src; s33 git -C "$S33_D" -c core.hooksPath=/dev/null commit -qm "drop the config, build" >/dev/null 2>&1
  s33_sdd "$S33_D" 'del(.attestation)'
  s33_push --dry-run origin bare
  if [[ "$S33_RC" -ne 0 ]] && s33_has 'SLH-ATTEST-MISSING'; then
    ok "0250 row 54: the approval walk of a branch that drops its .claude/sdd.json reads the requirement of the trunk commit it leaves from, not the checkout's uncommitted edit"
  else bad "0250 row 54: the approval walk reads the requirement of the trunk commit the branch leaves from" "$(s33_why)"; fi
fi
fi; shard_region_end
# <<< SHARD-END fork-config-0250

# >>> SHARD-BEGIN gitlink-0250 tier=fast cost=7
if shard_region gitlink-0250; then
# Row 11. A submodule setting hid a gitlink bump under a role from every name list.
s33_gl() { # s33_gl <dir>: an instance whose src/lib is a gitlink, then a direct bump of it on main
  local i="$1"; mkdir -p "$i/.claude"; s33 git init -q -b main "$i"
  printf '{"trunk":"main","roles":{"src":"src","tests":"tests"},"plugin":{"version":"2.18.0"}}\n' > "$i/.claude/sdd.json"
  printf '[submodule "src/lib"]\n\tpath = src/lib\n\turl = ../lib\n' > "$i/.gitmodules"
  s33 git -C "$i" add .claude .gitmodules; s33 git -C "$i" update-index --add --cacheinfo 160000,1111111111111111111111111111111111111111,src/lib
  s33 git -C "$i" -c core.hooksPath=/dev/null commit -qm adopt >/dev/null 2>&1
  s33 git -C "$i" update-index --cacheinfo 160000,2222222222222222222222222222222222222222,src/lib
  s33 git -C "$i" -c core.hooksPath=/dev/null commit -qm "bump the library" >/dev/null 2>&1
}
s33_au() { S33_OUT="$(s33 bash "$ROOT/scripts/trunk-audit.sh" "$1" --until main "${@:2}" 2>&1)"; S33_RC=$?; }
S33_I="$WORK/s33-gl"; s33_gl "$S33_I"
s33 git -C "$S33_I" config submodule.src/lib.ignore all; s33_au "$S33_I" --record
S33_A1="$S33_RC"; s33_has 'SLH-DIRECT-COMMIT' && S33_A1="$S33_A1+code"
s33 git -C "$S33_I" config --unset submodule.src/lib.ignore; s33_au "$S33_I" --record
S33_A2="$S33_RC"; s33_has 'SLH-DIRECT-COMMIT' && S33_A2="$S33_A2+code"
s33 git -C "$S33_I" config -f "$S33_I/.gitmodules" submodule.src/lib.ignore all; s33_au "$S33_I"
S33_A3="$S33_RC"; s33_has 'SLH-DIRECT-COMMIT' && S33_A3="$S33_A3+code"
S33_HG="$WORK/s33-home-ign"; mkdir -p "$S33_HG"; cp "$S33_HOME/.gitconfig" "$S33_HG/.gitconfig"; printf '[diff]\n\tignoreSubmodules = all\n' >> "$S33_HG/.gitconfig"
S33_IG="$WORK/s33-gl2"; S33_H="$S33_HG" s33_gl "$S33_IG"; S33_OUT="$(S33_H="$S33_HG" s33 bash "$ROOT/scripts/trunk-audit.sh" "$S33_IG" --until main 2>&1)"; S33_RC=$?
S33_A4="$S33_RC"; s33_has 'SLH-DIRECT-COMMIT' && S33_A4="$S33_A4+code"
if [[ "$S33_A1" == "1+code" && "$S33_A2" == "1+code" && "$S33_A3" == "1+code" && "$S33_A4" == "1+code" ]]; then
  ok "0250 row 11: a direct gitlink bump under a role is refused whatever hides submodules (config, the record after the setting goes, the uncommitted .gitmodules, a global diff.ignoreSubmodules)"
else bad "0250 row 11: a direct gitlink bump under a role is refused whatever hides submodules" "config=$S33_A1 record=$S33_A2 gitmodules=$S33_A3 global=$S33_A4"; fi
# At commit and in the approval walk, under the global setting: the staged list and the commit's files name the gitlink.
S33_SL="$( export HOME="$S33_HG" GIT_CONFIG_NOSYSTEM=1; . "$ROOT/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1
  s33 git -C "$S33_IG" update-index --cacheinfo 160000,3333333333333333333333333333333333333333,src/lib
  slh_staged_files "$S33_IG" 2>/dev/null | tr '\n' ' ' )"
if [[ "$S33_SL" == *src/lib* ]]; then ok "0250 row 11: the staged list names a staged gitlink bump under a global diff.ignoreSubmodules = all"
else bad "0250 row 11: the staged list names a staged gitlink bump under a global diff.ignoreSubmodules" "staged: [$S33_SL]"; fi
s33 git -C "$S33_IG" reset -q 2>/dev/null
if s33_copy gl-attest; then
  s33_attest_on; s33 git -C "$S33_D" checkout -q -b work main
  [[ -f "$S33_D/.claude/status.json" ]] && s33 git -C "$S33_D" rm -q .claude/status.json
  printf '# Spec 0001\nStatus: ACTIVE\n\nbody\n' > "$S33_D/specs/0001-x.md"; printf '\n| Spec | Title | Status | Note |\n|---|---|---|---|\n| 0001 | X | ACTIVE | x |\n' >> "$S33_D/specs/STATUS.md"
  s33_c "$S33_D" "spec 0001 active"; s33 git -C "$S33_D" update-index --add --cacheinfo 160000,1111111111111111111111111111111111111111,src/lib
  s33 git -C "$S33_D" -c core.hooksPath=/dev/null commit -qm "a gitlink under src" >/dev/null 2>&1
  S33_H="$S33_HG" s33_push --dry-run origin work
  if [[ "$S33_RC" -ne 0 ]] && s33_has 'SLH-ATTEST-MISSING'; then ok "0250 row 11: the approval walk reads a gitlink under a role as role code under a global diff.ignoreSubmodules = all"
  else bad "0250 row 11: the approval walk reads a gitlink under a role under a global diff.ignoreSubmodules" "$(s33_why)"; fi
fi
fi; shard_region_end
# <<< SHARD-END gitlink-0250

# >>> SHARD-BEGIN tilde-0250 tier=push cost=5
if shard_region tilde-0250; then
# Row 6. A hooks path spelled ~user/ was joined to the repository root, so the chained layer never ran.
if s33_copy tilde; then
  S33_X="$(cd "$WORK" && pwd -P)/s33-mgr"; mkdir -p "$S33_X"; printf '#!/bin/sh\necho FOREIGN-REFUSES >&2\nexit 1\n' > "$S33_X/pre-commit"; chmod +x "$S33_X/pre-commit"
  S33_U="$(id -un)"; S33_UH="$(eval "printf %s ~$S33_U")"; S33_UHP="$(cd "$S33_UH" && pwd -P)"
  S33_REL=""; S33_P="$S33_UHP"; while [[ "${S33_X#"$S33_P"/}" == "$S33_X" ]]; do S33_P="${S33_P%/*}"; S33_REL="$S33_REL../"; done; S33_REL="$S33_REL${S33_X#"$S33_P"/}"
  s33_sdd "$S33_D" --arg v "~$S33_U/$S33_REL" '.hooks_chain = $v'; s33_c "$S33_D" chain
  s33 git -C "$S33_D" checkout -q -b spec/0001-x main; echo n > "$S33_D/note.txt"; s33 git -C "$S33_D" add note.txt
  S33_OUT="$(cd "$S33_D" && s33 env CLAUDE_PLUGIN_ROOT="$ROOT" git commit -qm note 2>&1)"; S33_RC=$?
  if [[ "$S33_RC" -ne 0 ]] && s33_has 'FOREIGN-REFUSES'; then ok "0250 row 6: a chained layer recorded as ~user/ runs, and its refusal holds"
  else bad "0250 row 6: a chained layer recorded as ~user/ runs" "$(s33_why)"; fi
  s33_sdd "$S33_D" '.hooks_chain = "~setlist-no-such-user-0250/hooks"'; s33 git -C "$S33_D" add .claude/sdd.json
  S33_OUT="$(cd "$S33_D" && s33 env CLAUDE_PLUGIN_ROOT="$ROOT" git commit -qm note 2>&1)"; S33_RC=$?
  if s33_has '[SLH-CHAIN-UNREACHABLE]'; then ok "0250 row 6: a user git cannot expand reads as unreachable (SLH-CHAIN-UNREACHABLE)"
  else bad "0250 row 6: a user git cannot expand reads as unreachable" "$(s33_why)"; fi
  s33 git -C "$S33_D" reset -q --hard
  s33_sdd "$S33_D" '.hooks_chain = "~/hooks-0250"'; s33 git -C "$S33_D" add .claude/sdd.json
  S33_OUT="$(cd "$S33_D" && env -u HOME -u GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM=1 CLAUDE_PLUGIN_ROOT="$ROOT" git -c user.name=S33 -c user.email=s33@example.invalid -c commit.gpgsign=false commit -qm note 2>&1)"; S33_RC=$?
  if s33_has '[SLH-CHAIN-UNREACHABLE]'; then ok "0250 row 6: with no HOME a ~/ hooks path reads as unreachable (SLH-CHAIN-UNREACHABLE)"
  else bad "0250 row 6: with no HOME a ~/ hooks path reads as unreachable" "$(s33_why)"; fi
fi
fi; shard_region_end
# <<< SHARD-END tilde-0250

# >>> SHARD-BEGIN retired-fork-0250 tier=push cost=7
if shard_region retired-fork-0250; then
# Row 21. The printed retired-hooks edit removed a fork entry the report said it leaves alone.
if s33_copy retired; then
  touch "$S33_D/.claude/hooks/close-gate.sh"
  jq '.hooks.PreToolUse += [{matcher:"Bash",hooks:[{type:"command",command:"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/close-gate.sh",timeout:10}]},{matcher:"Bash",hooks:[{type:"command",command:"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/close-gate.sh && \"$CLAUDE_PROJECT_DIR\"/scripts/secret-scan.sh",timeout:10}]}]' \
    "$S33_D/.claude/settings.json" > "$WORK/s33-settings" && cp "$WORK/s33-settings" "$S33_D/.claude/settings.json"
  s33 bash "$ROOT/scripts/refresh-instance.sh" "$S33_D" > "$WORK/s33-retired.rep" 2>&1
  awk '/--- the edit, verbatim ---/{f=1;next} /--- end of the edit ---/{f=0} f' "$WORK/s33-retired.rep" > "$WORK/s33-retired.sh"
  (cd "$S33_D" && s33 bash "$WORK/s33-retired.sh") >/dev/null 2>&1
  S33_CMDS="$(jq -r '.hooks.PreToolUse[]?.hooks[]?.command' "$S33_D/.claude/settings.json")"
  if grep -q 'secret-scan' <<< "$S33_CMDS" && ! grep -qx '"$CLAUDE_PROJECT_DIR"/.claude/hooks/close-gate.sh' <<< "$S33_CMDS" && grep -q 'leaves it alone' "$WORK/s33-retired.rep"; then
    ok "0250 row 21: the printed retired-hooks edit removes the retired entry and keeps the fork the report names"
  else bad "0250 row 21: the printed retired-hooks edit keeps the fork" "$(printf '%s' "$S33_CMDS" | tr '\n' '|' | cut -c1-300)"; fi
fi
fi; shard_region_end
# <<< SHARD-END retired-fork-0250

# >>> SHARD-BEGIN status-active-0250 tier=push cost=9
if shard_region status-active-0250; then
# Row 14. A commented or fenced example row above the real one was read as the active spec.
S33_R="$WORK/s33-reground"; mkdir -p "$S33_R/.claude" "$S33_R/specs"; printf '{"trunk":"main"}\n' > "$S33_R/.claude/sdd.json"
printf '# Spec 0002\nStatus: ACTIVE\nSpec-hash: %064d\n\nbody\n' 0 > "$S33_R/specs/0002-two.md"
S33_ROW='| Spec | Title | Status | Note |\n|---|---|---|---|\n| 0002 | Two | ACTIVE | x |\n'
for S33_PRE in '<!-- | 0000 | Example | ACTIVE | x | -->\n' '<!--\n| 0000 | Example | ACTIVE | x |\n-->\n\n' '```\n| 0000 | Example | ACTIVE | x |\n```\n\n' '~~~~\n| 0000 | Example | ACTIVE | x |\n~~~~\n\n'; do
  printf '%b%b' "$S33_PRE" "$S33_ROW" > "$S33_R/specs/STATUS.md"
  S33_OUT="$(printf '{"source":"startup"}' | CLAUDE_PROJECT_DIR="$S33_R" s33 bash "$ROOT/templates/hooks/regrounding-hook.sh" 2>&1)"
  if s33_has 'SPEC DRIFT'; then ok "0250 row 14: an example row hidden from the rendered page ($(printf '%b' "$S33_PRE" | head -1 | cut -c1-12)) is not the active spec; the drift notice names the real one"
  else bad "0250 row 14: an example row hidden from the rendered page is not the active spec" "$(printf '%s' "$S33_OUT" | head -c 200)"; fi
done
# PARITY: the hook reads no library, so its reading of live text is held to the library's by the same pages.
# The hook carries the library's live-text program as a copy (intake row 40): the two are held byte-equal, and the
# hook's row reader runs over that copy's output, as the library's ACTIVE reader runs over its own.
S33_HOOK_LIVE="$(grep -m1 "^RG_LIVE_TEXT_AWK='" "$ROOT/templates/hooks/regrounding-hook.sh" | sed -e "s/^RG_LIVE_TEXT_AWK='//" -e "s/'\$//")"
S33_LIB_LIVE="$(grep -m1 "^SLH_LIVE_TEXT_AWK='" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" | sed -e "s/^SLH_LIVE_TEXT_AWK='//" -e "s/'\$//")"
if [[ -n "$S33_HOOK_LIVE" && "$S33_HOOK_LIVE" == "$S33_LIB_LIVE" ]]; then ok "0259 row 40: the session start's copy of the live-text program is byte-equal to the library's"
else bad "0259 row 40: the session start's copy of the live-text program is byte-equal to the library's" "hook ${#S33_HOOK_LIVE} bytes, library ${#S33_LIB_LIVE} bytes"; fi
# ONE PAGE, ONE ACTIVE SPEC: on each page the session start names the spec whose recorded hash drifted, and the
# commit of role code is refused for want of that spec's approval; where the page shows none, neither names one.
s33_first() { grep -oE 'specs?/?"?000[012]-[a-z]+|000[012]-[a-z]+' <<< "$1" | grep -oE '000[012]' | head -n 1; }
S33_PAR_BAD=""; S33_PAR_N=0
if s33_copy pages; then
  s33_attest_on; s33 git -C "$S33_D" checkout -q -b work main; s33 git -C "$S33_D" rm -q .claude/status.json
  for S33_S in 0000-zero 0001-one 0002-two; do printf '# Spec %s\nStatus: ACTIVE\nSpec-hash: %064d\n\nbody\n' "${S33_S%%-*}" 0 > "$S33_D/specs/$S33_S.md"; done
  mkdir -p "$S33_D/src"; echo seed > "$S33_D/src/a.js"
  while IFS='^' read -r S33_WANT S33_PRE S33_ROWS; do
    S33_PAR_N=$((S33_PAR_N + 1)); [[ "$S33_ROWS" == row ]] && S33_ROWS="\n$S33_ROW"
    printf '%b%b' "$S33_PRE" "$S33_ROWS" > "$S33_D/specs/STATUS.md"; s33_c "$S33_D" "page $S33_PAR_N"
    S33_H1="$(s33_first "$(printf '{"source":"startup"}' | CLAUDE_PROJECT_DIR="$S33_D" s33 bash "$ROOT/templates/hooks/regrounding-hook.sh" 2>&1 | jq -r '.hookSpecificOutput.additionalContext' | grep 'SPEC DRIFT')")"
    echo "$S33_PAR_N" > "$S33_D/src/a.js"; s33 git -C "$S33_D" add src/a.js
    S33_OUT="$(cd "$S33_D" && s33 git commit -qm "role code" 2>&1)"; S33_L1="$(s33_first "$(grep 'SLH-ATTEST-MISSING' <<< "$S33_OUT")")"
    [[ "${S33_H1:-none}" == "$S33_WANT" && "${S33_L1:-none}" == "$S33_WANT" ]] || S33_PAR_BAD="$S33_PAR_BAD [page $S33_PAR_N, $S33_WANT: session ${S33_H1:-none}, commit ${S33_L1:-none}]"
  done <<'PAGES'
0002^^row
0002^<!-- | 0000 | E | ACTIVE | x | -->\n^row
0002^<!--\n| 0000 | E | ACTIVE | x |\n-->\n^row
0002^text <!-- open\n| 0000 | E | ACTIVE | x |\nstill -->\n^row
0002^```\n| 0000 | E | ACTIVE | x |\n```\n^row
0002^~~~\n| 0000 | E | ACTIVE | x |\n~~~\n^row
0002^````\n```\n| 0000 | E | ACTIVE | x |\n````\n^row
none^```\n| 0000 | E | ACTIVE | x |\n^row
0001^| 0001 | First | ACTIVE | x |\n^row
0002^# Status\n\nThe fence opener on its own, indented as code:\n\n    ```\n^row
0002^# Status\n\n- an example of a fence:\n\n      ```sh\n^row
none^```\n| 0000 | E | ACTIVE | x |\n    ```\n^row
0002^\t```\n^row
none^- an item\n\n    ```\n    | 0002 | Two | ACTIVE | x |\n^
none^> ```\n> quoted\n\n    ```\n| 0002 | Two | ACTIVE | x |\n^
none^a paragraph\n    ```\n| 0002 | Two | ACTIVE | x |\n^
PAGES
else S33_PAR_BAD=" the stamped base was not built"; fi
if [[ "$S33_PAR_N" -eq 16 && -z "$S33_PAR_BAD" ]]; then ok "0250 row 14 parity: the session start and the commit take the same spec as active on sixteen pages"
else bad "0250 row 14 parity: the session start and the commit take the same spec as active on sixteen pages" "$S33_PAR_N pages;$S33_PAR_BAD"; fi
fi; shard_region_end
# <<< SHARD-END status-active-0250

# >>> SHARD-BEGIN owns-driver-0250 tier=fast cost=1
if shard_region owns-driver-0250; then
# Row 15. An empty driver field merged with its neighbour, so the next field was printed as the driver.
S33_B="$WORK/s33-board"; mkdir -p "$S33_B/.claude" "$S33_B/specs"; s33 git -C "$S33_B" init -q -b main
printf '{"trunk":"main","roles":{"src":"src"}}\n' > "$S33_B/.claude/sdd.json"
printf '# Spec 0001\nStatus: ACTIVE\nOwns: src/a.js\n\n## x\n' > "$S33_B/specs/0001-one.md"
printf '# Spec 0002\nStatus: ACTIVE\nDriver: pat\nOwns: src/b.js\n\n## x\n' > "$S33_B/specs/0002-two.md"
s33_c "$S33_B" base; s33 git init -q --bare "$S33_B.remote"; s33 git -C "$S33_B" remote add origin "$S33_B.remote"
s33 git -C "$S33_B" -c core.hooksPath=/dev/null push -q origin main main:spec/0002-two >/dev/null 2>&1
S33_OUT="$(s33 bash "$ROOT/scripts/board.sh" --dir "$S33_B" --owns src/a.js --spec 0002 2>&1)"
S33_O2="$(s33 bash "$ROOT/scripts/board.sh" --dir "$S33_B" --owns src/b.js --spec 0001 2>&1)"
if s33_has 'spec 0001-one (active), driver unknown, no branch on the remote' && grep -q 'driver pat, branch spec/0002-two' <<< "$S33_O2"; then
  ok "0250 row 15: board --owns keeps an empty driver field empty (driver unknown), and a set one as it is"
else bad "0250 row 15: board --owns keeps an empty driver field empty" "$(grep -- '- spec' <<< "$S33_OUT$S33_O2" | tr '\n' '|')"; fi
fi; shard_region_end
# <<< SHARD-END owns-driver-0250

# >>> SHARD-BEGIN strnum-0250 tier=push cost=6
if shard_region strnum-0250; then
# Rows 31 and 32. awk compares two numeric strings as numbers, and two different 40-digit ids read as equal.
S33_K1=1111111111111111111111111111111111111111; S33_K2=1111111111111111111111111111111111111112
S33_N="$WORK/s33-num"; mkdir -p "$S33_N/bin"
printf '#!/bin/sh\ncase " $* " in\n  *" hash-object --stdin "*) cat >/dev/null; echo %s ;;\n  *) exec "%s" "$@" ;;\nesac\n' "$S33_K1" "$(command -v git)" > "$S33_N/bin/git"; chmod +x "$S33_N/bin/git"
# The audit's record, with a git that answers a key of digits alone: a direct commit named clean under a key one
# digit away is refused, and under the key itself the line is believed.
ac_hist "$S33_N/t" 1; printf 'x\n' > "$S33_N/t/src/direct.js"; ac_commit "$S33_N/t" "feature straight on the trunk"
S33_BAD=""; mkdir -p "$S33_N/t/.git/setlist"
for S33_K in "$S33_K1" "$S33_K2"; do
  printf '%s %s c\n' "$S33_K" "$(git -C "$S33_N/t" rev-parse main)" > "$(ar_rec "$S33_N/t")"; PATH="$S33_N/bin:$PATH" ar_run "$S33_N/t" --record
  if [[ "$S33_K" == "$S33_K1" ]]; then [[ "$AR_RC" -eq 0 ]] || bad "0250 row 31 fixture: a line under the key itself is believed" "$(ac_detail "$AR_OUT")"
  elif [[ "$AR_RC" -ne 1 ]] || ! grep -q 'SLH-DIRECT-COMMIT' <<< "$AR_OUT"; then S33_BAD="rc $AR_RC: $(ac_detail "$AR_OUT")"; fi
done
if [[ -z "$S33_BAD" ]]; then ok "0250 row 31: a record line under a key of digits one away from the audit's own hides no direct commit"
else bad "0250 row 31: a record line under a key of digits one away from the audit's own hides no direct commit" "$S33_BAD"; fi
# The forge check's private copy of a detached checkout, its two branches at commits one digit apart: the branch it
# puts HEAD on is the one at the checkout's own commit, read from the refs it writes.
printf '#!/bin/sh\ncase " $* " in\n  *"rev-parse -q --verify HEAD^{commit} "*) echo %s ;;\n  *"--format=%%(objectname) %%(refname) refs/heads "*) printf "%s refs/heads/main\\n%s refs/heads/topic\\n" ;;\n  *" update-ref refs/heads/"*) printf "%%s\\n" "$*" >> "%s"; exit 1 ;;\n  *) exec "%s" "$@" ;;\nesac\n' \
  "$S33_K1" "$S33_K2" "$S33_K1" "$S33_N/refs" "$(command -v git)" > "$S33_N/bin/git"
git -C "$S33_N/t" branch topic; git -C "$S33_N/t" checkout -q --detach
(cd "$S33_N/t" && PATH="$S33_N/bin:$PATH" bash "$ROOT/scripts/forge-check.sh" --instance "$S33_N/t" --base main --head topic --forge none >/dev/null 2>&1)
if grep -q "update-ref refs/heads/topic $S33_K1\$" "$S33_N/refs" 2>/dev/null; then ok "0250 row 32: the forge check's private copy takes the branch at the checkout's own commit, not one whose id is one digit away"
else bad "0250 row 32: the forge check's private copy takes the branch at the checkout's own commit, not one whose id is one digit away" "$(cat "$S33_N/refs" 2>&1 | head -2 | cut -c1-240)"; fi
fi; shard_region_end
# <<< SHARD-END strnum-0250
