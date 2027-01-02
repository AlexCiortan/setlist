# Shard 36: the forge check alone (spec 0256). Sourced by test/run-tests.sh.
#
# =============================================================================
# A THIRD READING OF THE ONE KEY. "profile": "forge" in .claude/sdd.json is a repository that added the forge
# check alone: five files (the workflow, the check, the hook library the check sources, the config, the stamp
# record), no git setting, no local hook, no spec asked of history. The check reads the key from the BASE and asks
# no spec question under it, refuses a pull request that sets it over a base that does not, and honours it only
# where the base carries nothing beyond the forge set. The add writes the five through the stamp's pre-flight and
# arms nothing; the refresh refreshes the two files of the forge hook set and arms nothing; the remove reads the
# shape. Every stamp, refresh and remove here runs under a scratch HOME with the session variables unset.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S36_ANS='project_name=S36\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\n'
s36_env() { mkdir -p "$WORK/s36home"; env -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$WORK/s36home" GIT_CONFIG_NOSYSTEM=1 "$@"; }
s36_git() { # s36_git <dir> : an empty repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" symbolic-ref HEAD refs/heads/main \
    && git -C "$1" config user.email s36@example.invalid && git -C "$1" config user.name S36 && git -C "$1" config commit.gpgsign false
}
s36_commit() { git -C "$1" add -A >/dev/null && git -C "$1" -c core.hooksPath=/dev/null commit -qm "${2:-step}" >/dev/null 2>&1; }
s36_seed() { s36_git "$1" && mkdir -p "$1/src" "$1/docs" && printf 'x = 1\n' > "$1/src/app.py" && printf '# r\n' > "$1/README.md" && s36_commit "$1" seed; }
s36_snap() { # every path with its content id, then the clone's config
  ( cd "$1" && find . \( -path ./.git/objects -o -path ./.git/logs \) -prune -o -print | LC_ALL=C sort | while IFS= read -r p; do
      if [[ -d "$p" && ! -L "$p" ]]; then printf 'D %s\n' "$p"; elif [[ -L "$p" ]]; then printf 'L %s\n' "$p"; else printf 'F %s %s\n' "$p" "$(git hash-object --no-filters -- "$p" 2>/dev/null)"; fi
    done; cat .git/config 2>/dev/null )
}
s36_stamp() { # s36_stamp <target> <answers, printf %b> [env...] -> S36_RC, S36_OUT; the answers file beside the target
  local t="$1" a="$2"; shift 2
  printf "%b" "$a" > "$t.answers"
  S36_RC=0; S36_OUT="$(s36_env "$@" bash "$ROOT/scripts/stamp.sh" "$t.answers" "$t" 2>&1)" || S36_RC=$?
}
s36_refresh() { local i="$1"; shift; S36_RC=0; S36_OUT="$(s36_env bash "$ROOT/scripts/refresh-instance.sh" "$@" "$i" < /dev/null 2>&1)" || S36_RC=$?; }
s36_unstamp() { local i="$1"; shift; S36_RC=0; S36_OUT="$(s36_env bash "$ROOT/scripts/unstamp.sh" "$@" "$i" < /dev/null 2>&1)" || S36_RC=$?; }
s36_why() { printf 'rc=%s: %s' "$S36_RC" "$(printf '%s\n' "$S36_OUT" | tail -n 3 | tr '\n' ' ' | cut -c1-300)"; }
s36_settings() { git -C "$1" config --local --get-regexp '^(core\.hookspath|merge\.ff)$' 2>/dev/null; return 0; }
s36_verdict() { if [[ -z "$2" ]]; then ok "$1"; else bad "$1" "$2"; fi; }
# s36_forge_files <dir> [profile]: the five files of the forge set as the add writes them, by hand (independent of the add)
s36_forge_files() {
  local d="$1" p="${2:-forge}"
  mkdir -p "$d/.github/workflows" "$d/.claude/hooks" "$d/.githooks"
  cp "$ROOT/templates/root/.github/workflows/setlist-forge-check.yml" "$d/.github/workflows/setlist-forge-check.yml"
  cp "$ROOT/scripts/forge-check.sh" "$d/.claude/hooks/forge-check.sh"; chmod +x "$d/.claude/hooks/forge-check.sh"
  cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$d/.githooks/setlist-hook-lib.sh"
  jq -n --arg p "$p" '{trunk: "main", profile: $p}' > "$d/.claude/sdd.json"
}
s36_forge_repo() { s36_seed "$1" && s36_forge_files "$1" "${2:-forge}" && s36_commit "$1" "add the forge check"; } # a forge base on main
s36_add() { s36_seed "$1" && s36_stamp "$1" 'profile=forge\ntrunk=main\n' && s36_commit "$1" add; } # a committed forge add
s36_fc() { # s36_fc <instance> <head> [args...] -> S36_RC, S36_TOK (stdout), S36_ERR (stderr); base main unless --base is given first
  local i="$1" h="$2" b=main; shift 2
  if [[ "${1:-}" == --base ]]; then b="$2"; shift 2; fi
  local e; e="$(mktemp "$WORK/s36fc.XXXXXX")"
  S36_RC=0; S36_TOK="$(s36_env bash "$i/.claude/hooks/forge-check.sh" --instance "$i" --base "$b" --head "$h" --forge none "$@" 2>"$e")" || S36_RC=$?
  S36_ERR="$(cat "$e")"
}
s36_fwhy() { printf 'rc=%s tok=[%s] %s' "$S36_RC" "$S36_TOK" "$(printf '%s\n' "$S36_ERR" | tail -n 3 | tr '\n' ' ' | cut -c1-300)"; }
s36_branch() { git -C "$1" checkout -q main && git -C "$1" checkout -q -B "$2"; } # a fresh branch from main
s36_full() { # a committed full (or solo) stamp into an empty repository, with a docs/ directory for the pull requests
  [[ -d "$1/.git" ]] || s36_git "$1"; s36_stamp "$1" "$S36_ANS${2:-}" && mkdir -p "$1/docs" && s36_commit "$1" stamp
}
S36_STUB="$WORK/s36-stub.sh"
s36_stub() { # a forge answering: protected by a ruleset requiring the check and one review, not code-owner review
  cat > "$S36_STUB" <<'STUB'
#!/usr/bin/env bash
chk='{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"setlist forge check"}]}}'
case "$1" in repos/*/rules/*) printf '200\n[{"type":"pull_request","parameters":{"required_approving_review_count":1,"require_code_owner_review":false}},%s]\n' "$chk" ;; repos/*/protection) printf '404\n{"message":"Branch not protected"}\n' ;; *) printf '200\n{"allow_rebase_merge":true}\n' ;; esac
STUB
  chmod +x "$S36_STUB"
}

# >>> SHARD-BEGIN forge-check-0256 tier=slow cost=96
if shard_region forge-check-0256; then
S36="$WORK/s36c"; mkdir -p "$S36"
# A1. UNDER FORGE THE CHECK ASKS NO SPEC QUESTION. The adoption pull request (the base has no config), a change
# under src/ with no spec, a docs change: each passes and the pass line names the profile; a secret and a red gate
# are still refused; the head that deletes the config is refused; an edit of the check is reported in forge words.
S36_BAD=""
s36_seed "$S36/a"; s36_branch "$S36/a" adopt; s36_forge_files "$S36/a"; s36_commit "$S36/a" adopt
s36_fc "$S36/a" adopt
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" ]] || S36_BAD="$S36_BAD [S0 adoption $(s36_fwhy)]"
git -C "$S36/a" checkout -q main; git -C "$S36/a" -c core.hooksPath=/dev/null merge -q --no-ff adopt -m "merge adopt" >/dev/null 2>&1
s36_branch "$S36/a" feat; printf 'y = 2\n' >> "$S36/a/src/app.py"; s36_commit "$S36/a" feat; s36_fc "$S36/a" feat
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" ]] || S36_BAD="$S36_BAD [S2 src $(s36_fwhy)]"
s36_branch "$S36/a" docs; printf 'd\n' > "$S36/a/docs/x.md"; s36_commit "$S36/a" docs; s36_fc "$S36/a" docs
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" ]] || S36_BAD="$S36_BAD [S1 docs $(s36_fwhy)]"
s36_branch "$S36/a" sec; printf 'k = "%s%s"\n' AKIA QQQQZZZZ12345678 > "$S36/a/src/k.py"; s36_commit "$S36/a" sec; s36_fc "$S36/a" sec
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "SCAN-REFUSED" ]] || S36_BAD="$S36_BAD [S3 secret $(s36_fwhy)]"
s36_branch "$S36/a" del; git -C "$S36/a" rm -q .claude/sdd.json; s36_commit "$S36/a" del; s36_fc "$S36/a" del
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [S7 config deleted $(s36_fwhy)]"
s36_branch "$S36/a" chk; printf '# edited\n' >> "$S36/a/.claude/hooks/forge-check.sh"; s36_commit "$S36/a" chk; s36_fc "$S36/a" chk
[[ "$S36_RC" -eq 0 && "$S36_ERR" == *"[FC-ENFORCEMENT-PATH-TOUCHED]"*"the forge profile stamps no ownership file"* && "$S36_ERR" != *"stamped CODEOWNERS"* ]] || S36_BAD="$S36_BAD [S10 check edited $(s36_fwhy)]"
git -C "$S36/a" checkout -q main; jq '.gates = {push: "false"}' "$S36/a/.claude/sdd.json" > "$S36/a/sdd.t" && mv "$S36/a/sdd.t" "$S36/a/.claude/sdd.json"; s36_commit "$S36/a" gate
s36_branch "$S36/a" gfeat; printf 'z = 3\n' >> "$S36/a/src/app.py"; s36_commit "$S36/a" gfeat; s36_fc "$S36/a" gfeat
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "GATE-RED" ]] || S36_BAD="$S36_BAD [S12 gate $(s36_fwhy)]"
s36_verdict "0256 A1: under profile forge the check asks no spec question (the adoption, a src change with no spec and a docs change pass, the pass line naming the profile), still refuses a secret, a red gate and a deleted config, and reports an edit of the check in forge words" "$S36_BAD"
# A2. NO PULL REQUEST LIGHTENS THE CHECK IT IS JUDGED BY: a full or solo base and a head that records forge, alone or
# with a src change, into the trunk or into another branch, is refused; a value the check does not know asks every
# question with a report; a near spelling of forge on the head is read as unknown, never as forge.
S36_BAD=""
for k in full solo; do
  if [[ "$k" == full ]]; then s36_full "$S36/$k"; else s36_full "$S36/$k" 'profile=solo\n'; fi
  s36_branch "$S36/$k" light; jq '.profile = "forge"' "$S36/$k/.claude/sdd.json" > "$S36/$k/sdd.t" && mv "$S36/$k/sdd.t" "$S36/$k/.claude/sdd.json"; s36_commit "$S36/$k" light
  s36_fc "$S36/$k" light
  [[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" && "$S36_ERR" == *"LIGHTENS"* && "$(grep -c '^Next: ' <<< "$S36_ERR")" -eq 1 ]] || S36_BAD="$S36_BAD [L1 $k $(s36_fwhy)]"
  if [[ "$k" == solo ]]; then [[ "$S36_ERR" == *"base records solo"* ]] || S36_BAD="$S36_BAD [L1 solo names the base: $(s36_fwhy)]"; fi
  printf 'w = 1\n' > "$S36/$k/src/w.py"; s36_commit "$S36/$k" light2; s36_fc "$S36/$k" light
  [[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [L2 $k $(s36_fwhy)]"
done
git -C "$S36/full" branch -q stack main; s36_fc "$S36/full" light --base stack
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [G12 into a branch that is not the trunk $(s36_fwhy)]"
s36_branch "$S36/full" near; jq '.profile = " forge"' "$S36/full/.claude/sdd.json" > "$S36/full/sdd.t" && mv "$S36/full/sdd.t" "$S36/full/.claude/sdd.json"; printf 'n = 1\n' > "$S36/full/src/n.py"; s36_commit "$S36/full" near
s36_fc "$S36/full" near
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "CLOSE-REFUSED" ]] || S36_BAD="$S36_BAD [T1 a near spelling $(s36_fwhy)]"
s36_full "$S36/unk"; jq '.profile = "team"' "$S36/unk/.claude/sdd.json" > "$S36/unk/sdd.t" && mv "$S36/unk/sdd.t" "$S36/unk/.claude/sdd.json"; s36_commit "$S36/unk" team
s36_branch "$S36/unk" f; printf 'u = 1\n' > "$S36/unk/src/u.py"; s36_commit "$S36/unk" f; s36_fc "$S36/unk" f
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "CLOSE-REFUSED" && "$S36_ERR" == *"[FC-PROFILE-UNKNOWN]"* ]] || S36_BAD="$S36_BAD [unknown base $(s36_fwhy)]"
s36_forge_repo "$S36/f2" forge2; s36_branch "$S36/f2" f; printf 'u = 1\n' > "$S36/f2/src/u.py"; s36_commit "$S36/f2" f; s36_fc "$S36/f2" f
[[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"[FC-PROFILE-UNKNOWN]"* && "$S36_ERR" == *"[SLH-AUDIT-MISSING]"* ]] || S36_BAD="$S36_BAD [T10 forge2 with no audit $(s36_fwhy)]"
s36_verdict "0256 A2: a full or solo base whose head records forge is refused NOT-AN-INSTANCE on any base, a near spelling reads as unknown, and an unknown value asks every question with FC-PROFILE-UNKNOWN (could-not-run where no audit stands)" "$S36_BAD"
# A3. A2, FORGE ONLY OVER THE FORGE SET: forge on a base that carries more (a stamped audit beside the key, a pre-push
# hook, a record of another mode) asks every question with a report; with no audit there it cannot run (exit 2).
S36_BAD=""
s36_full "$S36/over"; jq '.profile = "forge"' "$S36/over/.claude/sdd.json" > "$S36/over/sdd.t" && mv "$S36/over/sdd.t" "$S36/over/.claude/sdd.json"; s36_commit "$S36/over" "forge on the trunk"
s36_branch "$S36/over" f; printf 'o = 1\n' > "$S36/over/src/o.py"; s36_commit "$S36/over" f; s36_fc "$S36/over" f
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "CLOSE-REFUSED" && "$S36_ERR" == *"[FC-PROFILE-FORGE-OVER-SET]"* ]] || S36_BAD="$S36_BAD [full set with the key $(s36_fwhy)]"
for extra in pre-push record; do
  s36_forge_repo "$S36/x-$extra"
  case "$extra" in
    pre-push) cp "$ROOT/templates/git-hooks/pre-push" "$S36/x-$extra/.githooks/pre-push" ;;
    record) printf '{"record":1,"mode":"retrofit","files":{}}\n' > "$S36/x-$extra/.claude/stamp-record.json" ;;
  esac
  s36_commit "$S36/x-$extra" extra; s36_branch "$S36/x-$extra" f; printf 'o = 1\n' > "$S36/x-$extra/src/o.py"; s36_commit "$S36/x-$extra" f; s36_fc "$S36/x-$extra" f
  [[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"[FC-PROFILE-FORGE-OVER-SET]"* ]] || S36_BAD="$S36_BAD [$extra $(s36_fwhy)]"
done
s36_forge_repo "$S36/x-ok"; printf '{"record":1,"mode":"forge","files":{}}\n' > "$S36/x-ok/.claude/stamp-record.json"; s36_commit "$S36/x-ok" rec
s36_branch "$S36/x-ok" f; printf 'o = 1\n' > "$S36/x-ok/src/o.py"; s36_commit "$S36/x-ok" f; s36_fc "$S36/x-ok" f
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" && "$S36_ERR" != *"FORGE-OVER-SET"* ]] || S36_BAD="$S36_BAD [a forge record $(s36_fwhy)]"
s36_verdict "0256 A3: forge is honoured only where the base carries nothing beyond the forge set: a stamped audit beside the key asks every question, a pre-push hook or another record with no audit cannot run (exit 2), each with FC-PROFILE-FORGE-OVER-SET; a forge record passes" "$S36_BAD"
# A4. THE FORGE REPORTS. Under forge the code-owner report and the rebase report, which name the stamped ownership
# file and the audit, are not made; the protection reports still are.
s36_stub; S36_BAD=""
s36_forge_repo "$S36/a4"; s36_branch "$S36/a4" feat; printf 'q = 1\n' >> "$S36/a4/src/app.py"; s36_commit "$S36/a4" feat
s36_full "$S36/a4f"; s36_branch "$S36/a4f" chore; printf 'c\n' > "$S36/a4f/docs/c.md"; s36_commit "$S36/a4f" chore
s36_fc "$S36/a4" feat --forge github --repo owner/repo --forge-query "$S36_STUB"
[[ "$S36_RC" -eq 0 && "$S36_ERR" != *"FC-NO-CODE-OWNER-REVIEW"* && "$S36_ERR" != *"FC-REBASE-MERGE-ENABLED"* ]] || S36_BAD="$S36_BAD [forge $(s36_fwhy)]"
s36_fc "$S36/a4f" chore --forge github --repo owner/repo --forge-query "$S36_STUB"
[[ "$S36_RC" -eq 0 && "$S36_ERR" == *"FC-REBASE-MERGE-ENABLED"* ]] || S36_BAD="$S36_BAD [control: the full set still reports rebase $(s36_fwhy)]"
s36_verdict "0256 A4: under forge the check makes neither the code-owner report nor the rebase report, which a full instance still makes" "$S36_BAD"
# A5. R1: THE FOLD IS GUARDED. Beside a hook library without slh_fold, a pull request into a branch that is not the
# trunk ends could-not-run (exit 2, no token), never a refusal on a command not found.
s36_full "$S36/r1"; git -C "$S36/r1" branch -q release main; s36_branch "$S36/r1" chore; printf 'c\n' > "$S36/r1/docs/c.md"; s36_commit "$S36/r1" chore
git -C "$S36/r1" checkout -q main; printf '\nunset -f slh_fold\n' >> "$S36/r1/.githooks/setlist-hook-lib.sh"
s36_fc "$S36/r1" chore --base release
if [[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"could not run"* && "$S36_ERR" == *"slh_fold"* && "$S36_ERR" != *"command not found"* ]]; then
  ok "0256 A5: beside a hook library without slh_fold the check says it could not run (exit 2), not a refusal"
else
  bad "0256 A5: beside a hook library without slh_fold the check says it could not run (exit 2), not a refusal" "$(s36_fwhy)"
fi
# A7. H3: ON THE ADOPTION THE CARRIES-MORE READING IS OF THE HEAD, the tree the profile came from: a full stamp that
# says forge, adopted with a src change and no spec, is refused as before the tier.
s36_seed "$S36/h3"; mkdir -p "$S36/h3/tests"; printf 't\n' > "$S36/h3/tests/t.py"; s36_commit "$S36/h3" tests; s36_branch "$S36/h3" adopt; s36_stamp "$S36/h3" "${S36_ANS}mode=retrofit\ntrunk=main\n"
git -C "$S36/h3" config --unset core.hooksPath; git -C "$S36/h3" config --unset merge.ff
jq '.profile = "forge"' "$S36/h3/.claude/sdd.json" > "$S36/h3/sdd.t" && mv "$S36/h3/sdd.t" "$S36/h3/.claude/sdd.json"; printf 'h = 1\n' > "$S36/h3/src/h.py"; s36_commit "$S36/h3" adopt
s36_fc "$S36/h3" adopt
if [[ "$S36_RC" -eq 1 && "$S36_TOK" == "CLOSE-REFUSED" && "$S36_ERR" == *"[FC-PROFILE-FORGE-OVER-SET]"* ]]; then
  ok "0256 A7: an adoption whose head is a full stamp recording forge is read by the head tree, asks every question and is refused"
else
  bad "0256 A7: an adoption whose head is a full stamp recording forge is read by the head tree, asks every question and is refused" "$(s36_fwhy)"
fi
# A8. R3: A CONFIG THAT CANNOT BE READ RECORDS NO PROFILE: an empty config, a broken one, a BOM before the object and
# null make no profile line.
S36_BAD=""; s36_full "$S36/r3"
for c in '' '{"trunk":"main"' '\357\273\277{"trunk":"main"}' 'null'; do
  s36_branch "$S36/r3" "dmg"; printf '%b' "$c" > "$S36/r3/.claude/sdd.json"; s36_commit "$S36/r3" dmg
  s36_branch "$S36/r3" "dpr"; git -C "$S36/r3" checkout -q dmg; git -C "$S36/r3" checkout -q -B dpr; printf 'd\n' > "$S36/r3/docs/d.md"; s36_commit "$S36/r3" dpr
  git -C "$S36/r3" checkout -q main; s36_fc "$S36/r3" dpr --base dmg
  [[ "$S36_ERR" != *"FC-PROFILE"* ]] || S36_BAD="$S36_BAD [$c $(s36_fwhy)]"
done
s36_verdict "0256 A8: a config that is empty, broken, BOM-led or null makes no profile line" "$S36_BAD"
# A9. R1 ruled: a pull request that only deletes the audit still reads could-not-run, SLH-AUDIT-MISSING, exit 2.
s36_full "$S36/r1b"; s36_branch "$S36/r1b" noaudit; git -C "$S36/r1b" rm -q .claude/hooks/trunk-audit.sh; s36_commit "$S36/r1b" noaudit
S36_RC=0; S36_TOK="$(cd "$S36/r1b" && s36_env bash .claude/hooks/forge-check.sh --instance "$S36/r1b" --base main --head noaudit --forge none 2>"$WORK/s36-r1b.err")" || S36_RC=$?; S36_ERR="$(cat "$WORK/s36-r1b.err")"
if [[ "$S36_RC" -eq 2 && -z "$S36_TOK" && "$S36_ERR" == *"[SLH-AUDIT-MISSING]"* ]]; then
  ok "0256 A9: a pull request that only deletes the audit still ends could-not-run with SLH-AUDIT-MISSING"
else
  bad "0256 A9: a pull request that only deletes the audit still ends could-not-run with SLH-AUDIT-MISSING" "$(s36_fwhy)"
fi
# A6. G3: ONE CONFIG, ONE PROFILE. Each config shape, on the base of a pull request that changes src/ with no spec,
# is a forge profile to the check exactly where the refresh of the same tree plans the forge set, and a value the
# check does not know is one the refresh refuses. The two lists the check restates equal the library's.
S36_BAD=""; s36_forge_repo "$S36/g3"
S36_SHAPES=('{"profile":"forge"}' '{"profile":"solo"}' '{}' '{"trunk":"main"}' '{"profile":"Forge"}' '{"profile":" forge"}'
  '{"profile":"forge "}' '{"profile":"forge\\n"}' '{"profile":"forge\\n\\n"}' '{"profile":"forge\\u0000"}' '{"profile":"solo forge"}'
  '{"profile":""}' '{"profile":null}' '{"profile":1}' '{"profile":false}' '{"profile":["forge"]}' '{"profile":{"v":"forge"}}'
  '{"profile":"full"}' '{"profile":"team"}' '{"profile":"solo","profile":"forge"}' '{"profile":"forge","profile":"solo"}' '["forge"]'
  '"forge"' '' '{"profile":"forge"}\n{"x":1}' '{"x":1}\n{"y":2}' '{"profile":"forge"}\r\n' '\357\273\277{"profile":"forge"}'
  '{"profile":"forge",}' '{"Profile":"forge"}' '{"a":{"profile":"forge"}}' '{"profile":"for\\u200bge"}' '{"profile":"FORGE"}'
  '{"profile":"forge\\t"}' '{"profile":"forge\\r"}' '{"profile":"forge"}{}')
S36_FCP="$(sed -n 's/^FC_PROFILES="\(.*\)"$/\1/p' "$ROOT/scripts/forge-check.sh")"
S36_IS=() # what the check reads each shape as, kept for the remove below
for s in "${S36_SHAPES[@]}"; do
  git -C "$S36/g3" checkout -q main; printf '%b' "$s" > "$S36/g3/.claude/sdd.json"; s36_commit "$S36/g3" shape
  s36_branch "$S36/g3" pr; printf 'w = 1\n' >> "$S36/g3/src/app.py"; s36_commit "$S36/g3" pr; s36_fc "$S36/g3" pr; C=other; S36_RC_C="$S36_RC"
  if [[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS ("* ]]; then C=forge; elif [[ "$S36_ERR" == *"[FC-PROFILE-UNKNOWN]"* ]]; then C=unknown; fi
  git -C "$S36/g3" checkout -q main; s36_refresh "$S36/g3"; L=other
  if [[ "$S36_OUT" == *"[ST-PROFILE-UNKNOWN]"* ]]; then L=unknown; elif [[ "$S36_RC" -eq 0 && "$S36_OUT" != *"pre-commit"* ]]; then L=forge; fi
  # two documents, one of them forge, are no one config to the check: it refuses, where the refresh names the value
  case "$s" in '{"profile":"forge"}'*'{'*) [[ "$C" != other || "$S36_RC_C" -eq 0 ]] || C=unknown ;; esac
  S36_IS+=("$C"); [[ "$L" == "$C" ]] || S36_BAD="$S36_BAD [$s] refresh=$L check=$C;"
done
[[ "${S36_IS[0]} ${S36_IS[1]} ${S36_IS[4]}" == "forge other unknown" ]] || S36_BAD="$S36_BAD [the plain shapes read ${S36_IS[0]}, ${S36_IS[1]}, ${S36_IS[4]}]"
[[ -n "$S36_FCP" && "$S36_FCP" == "$(sed -n 's/^SETLIST_PROFILES="\(.*\)"$/\1/p' "$ROOT/scripts/setlist-delivery-lib.sh")" ]] || S36_BAD="$S36_BAD [the known values differ: check '$S36_FCP']"
S36_MP="$(sed -n 's/^FC_FORGE_MORE_PATHS="\(.*\)"$/\1/p' "$ROOT/scripts/forge-check.sh")"
[[ -n "$S36_MP" && "$S36_MP" == "$(sed -n 's/^SETLIST_FORGE_MORE_PATHS="\(.*\)"$/\1/p' "$ROOT/scripts/setlist-delivery-lib.sh")" ]] || S36_BAD="$S36_BAD [the more-than-forge paths differ: check '$S36_MP']"
s36_verdict "0256 A6: the check and the refresh read one profile in each of ${#S36_SHAPES[@]} config shapes (a trailing newline, a NUL, two values, two documents among them), and the check's two restated lists equal the library's" "$S36_BAD"
# C11 A1. THE BASE GOVERNS, the shapes of the design's table a case did not yet hold. On a forge base: the head that
# removes the key (S4), grows to solo (S5), grows to solo and changes src/ (S6) or writes "Forge" (S9) passes under
# the base's forge, the config edit reported; a head whose config is a link (S8a) or not JSON (S8b) is not an
# instance; an unprotected trunk is reported under forge (S13). On a full base: a duplicate key on the head (T2), and
# the two steps "Forge" then forge (T3).
S36_BAD=""; s36_forge_repo "$S36/s4"
for S36_K in s4 s5 s6 s9; do
  s36_branch "$S36/s4" "$S36_K"
  case "$S36_K" in
    s4) jq 'del(.profile)' "$S36/s4/.claude/sdd.json" > "$S36/s4.t" ;;
    s9) jq '.profile = "Forge"' "$S36/s4/.claude/sdd.json" > "$S36/s4.t" ;;
    *) jq '.profile = "solo"' "$S36/s4/.claude/sdd.json" > "$S36/s4.t" ;;
  esac
  mv "$S36/s4.t" "$S36/s4/.claude/sdd.json"; [[ "$S36_K" != s6 ]] || printf 'w = 6\n' >> "$S36/s4/src/app.py"
  s36_commit "$S36/s4" "$S36_K"; s36_fc "$S36/s4" "$S36_K"
  [[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" && "$S36_ERR" == *"[FC-ENFORCEMENT-PATH-TOUCHED]"*".claude/sdd.json"* ]] || S36_BAD="$S36_BAD [$S36_K $(s36_fwhy)]"
done
s36_branch "$S36/s4" s8a; cp "$S36/s4/.claude/sdd.json" "$S36/s4/docs/cfg.json"; rm -f "$S36/s4/.claude/sdd.json"; ln -s ../docs/cfg.json "$S36/s4/.claude/sdd.json"; s36_commit "$S36/s4" s8a; s36_fc "$S36/s4" s8a
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [s8a $(s36_fwhy)]"
s36_branch "$S36/s4" s8b; printf '{"trunk": "main",\n' > "$S36/s4/.claude/sdd.json"; s36_commit "$S36/s4" s8b; s36_fc "$S36/s4" s8b
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [s8b $(s36_fwhy)]"
cat > "$WORK/s36-stub-open.sh" <<'STUB'
#!/usr/bin/env bash
case "$1" in repos/*/rules/*) printf '200\n[]\n' ;; repos/*/protection) printf '404\n{"message":"Branch not protected"}\n' ;; *) printf '200\n{"allow_rebase_merge":true}\n' ;; esac
STUB
chmod +x "$WORK/s36-stub-open.sh"
s36_branch "$S36/s4" s13; printf 'd\n' > "$S36/s4/docs/s13.md"; s36_commit "$S36/s4" s13; s36_fc "$S36/s4" s13 --forge github --repo owner/repo --forge-query "$WORK/s36-stub-open.sh"
[[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" && "$S36_ERR" == *"[FC-FORGE-UNPROTECTED]"* ]] || S36_BAD="$S36_BAD [s13 $(s36_fwhy)]"
s36_full "$S36/t2"; s36_branch "$S36/t2" t2; printf '{"trunk":"main","profile":"solo","profile":"forge"}\n' > "$S36/t2/.claude/sdd.json"; mkdir -p "$S36/t2/src"; printf 'v = 2\n' > "$S36/t2/src/t2.py"
s36_commit "$S36/t2" t2; s36_fc "$S36/t2" t2
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [t2 $(s36_fwhy)]"
s36_full "$S36/t3"; s36_branch "$S36/t3" t3a; jq '.profile = "Forge"' "$S36/t3/.claude/sdd.json" > "$S36/t3.t" && mv "$S36/t3.t" "$S36/t3/.claude/sdd.json"; s36_commit "$S36/t3" t3a; s36_fc "$S36/t3" t3a
[[ "$S36_RC" -eq 0 && "$S36_TOK" == PASS* ]] || S36_BAD="$S36_BAD [t3 first step $(s36_fwhy)]"
git -C "$S36/t3" checkout -q main; git -C "$S36/t3" -c core.hooksPath=/dev/null merge -q --no-ff t3a -m "merge t3a" >/dev/null 2>&1
s36_branch "$S36/t3" t3b; jq '.profile = "forge"' "$S36/t3/.claude/sdd.json" > "$S36/t3.t" && mv "$S36/t3.t" "$S36/t3/.claude/sdd.json"; mkdir -p "$S36/t3/src"; printf 'v = 3\n' > "$S36/t3/src/t3.py"; s36_commit "$S36/t3" t3b; s36_fc "$S36/t3" t3b
[[ "$S36_RC" -eq 1 && "$S36_TOK" == "NOT-AN-INSTANCE" ]] || S36_BAD="$S36_BAD [t3 second step $(s36_fwhy)]"
s36_verdict "0256 C11 A1: S4, S5, S6, S9 pass under the forge base with the config edit reported; S8a and S8b are not an instance; S13 reports the unprotected trunk under forge; T2 and T3's second step are refused, T3's first passes" "$S36_BAD"
# C14 item 3 (criterion 2, the remove by name). The same shapes met by the remove, with no record: merge.ff, which the
# forge check never sets and a stamp does, stays exactly where the check reads forge.
S36_BAD=""; s36_add "$S36/c14r"; rm -f "$S36/c14r/.claude/stamp-record.json"
for S36_K in "${!S36_SHAPES[@]}"; do
  cp -R "$S36/c14r" "$S36/c14-$S36_K"; printf '%b' "${S36_SHAPES[S36_K]}" > "$S36/c14-$S36_K/.claude/sdd.json"
  git -C "$S36/c14-$S36_K" config merge.ff false; git -C "$S36/c14-$S36_K" config setlist-stamp.mergeFfSet false
  s36_unstamp "$S36/c14-$S36_K" --yes; R=other
  if [[ "$S36_RC" -eq 0 && "$(git -C "$S36/c14-$S36_K" config --local merge.ff)" == false ]]; then R=forge; fi
  if [[ "$R" == forge ]]; then [[ "${S36_IS[S36_K]}" == forge ]]; else [[ "${S36_IS[S36_K]}" != forge ]]; fi || S36_BAD="$S36_BAD [${S36_SHAPES[S36_K]}] check ${S36_IS[S36_K]}, remove $R ($(s36_why));"
done
s36_verdict "0256 C14 item 3: with no record the remove leaves merge.ff alone on exactly the ${#S36_SHAPES[@]} shapes the check reads as forge" "$S36_BAD"
fi; shard_region_end
# <<< SHARD-END forge-check-0256

# >>> SHARD-BEGIN forge-add-0256 tier=push cost=25
if shard_region forge-add-0256; then
S36="$WORK/s36a"; mkdir -p "$S36"
S36_V="$(jq -r .version "$ROOT/.claude-plugin/plugin.json")"
# B1. THE ADD: five files into an existing repository, the three copied equal to the plugin's, the config and the record,
# nothing armed, a foreign hooks path kept; the summary counts what it wrote, the record included.
S36_BAD=""
s36_seed "$S36/add"; git -C "$S36/add" config core.hooksPath .husky
s36_stamp "$S36/add" 'profile=forge\ntrunk=main\n'
S36_FILES="$(cd "$S36/add" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | tr '\n' ' ')"
[[ "$S36_RC" -eq 0 ]] || S36_BAD="$S36_BAD [$(s36_why)]"
[[ "$S36_FILES" == "./.claude/hooks/forge-check.sh ./.claude/sdd.json ./.claude/stamp-record.json ./.githooks/setlist-hook-lib.sh ./.github/workflows/setlist-forge-check.yml ./README.md ./src/app.py " ]] || S36_BAD="$S36_BAD [files: $S36_FILES]"
cmp -s "$ROOT/scripts/forge-check.sh" "$S36/add/.claude/hooks/forge-check.sh" && cmp -s "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$S36/add/.githooks/setlist-hook-lib.sh" \
  && cmp -s "$ROOT/templates/root/.github/workflows/setlist-forge-check.yml" "$S36/add/.github/workflows/setlist-forge-check.yml" || S36_BAD="$S36_BAD [a copied file differs from the plugin's]"
[[ -x "$S36/add/.claude/hooks/forge-check.sh" ]] || S36_BAD="$S36_BAD [the check is not executable]"
[[ "$(jq -c . "$S36/add/.claude/sdd.json" 2>/dev/null)" == "{\"trunk\":\"main\",\"profile\":\"forge\",\"plugin\":{\"version\":\"$S36_V\"}}" ]] || S36_BAD="$S36_BAD [config: $(cat "$S36/add/.claude/sdd.json" 2>/dev/null)]"
[[ "$(jq -r '[.mode, .arm, (.files | keys | length)] | @tsv' "$S36/add/.claude/stamp-record.json" 2>/dev/null)" == "forge	none	4" ]] || S36_BAD="$S36_BAD [record]"
[[ "$(s36_settings "$S36/add")" == "core.hookspath .husky" ]] || S36_BAD="$S36_BAD [settings: $(s36_settings "$S36/add")]"
[[ "$S36_OUT" == *"wrote 4 files and the record that names them"* && "$S36_OUT" == *"nothing was armed"* && "$S36_OUT" != *"/setlist-sdd:upgrade grow"* ]] || S36_BAD="$S36_BAD [summary: $(s36_why)]"
s36_verdict "0256 B1: profile=forge adds five files (the workflow, the check and the library equal to the plugin's, the config recording forge and the version, a forge record), arms nothing, keeps a foreign hooks path, and its summary counts the four its record names and names no grow the refresh refuses" "$S36_BAD"
# B2. G13: THE PROFILE ANSWER IS READ WHOLE BEFORE THE ADD: two profile lines, a near spelling beside forge and a
# blank-led second line are each refused with nothing written. Q3: a line the add does not read is not refused.
S36_BAD=""
for a in 'profile=solo\nprofile=forge\ntrunk=main\n' 'Profile=solo\nprofile=forge\ntrunk=main\n' 'profile=forge\n profile=solo\ntrunk=main\n'; do
  rm -rf "$S36/g13"; s36_seed "$S36/g13"; S36_B="$(s36_snap "$S36/g13")"
  s36_stamp "$S36/g13" "$a"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-ANSWER-INVALID]"* && "$(s36_snap "$S36/g13")" == "$S36_B" ]] || S36_BAD="$S36_BAD [$a] $(s36_why);"
done
rm -rf "$S36/q3"; s36_seed "$S36/q3"; s36_stamp "$S36/q3" 'profile=forge\ntrunk=main\nplanning_model=not a model id!\nui=maybe\n'
[[ "$S36_RC" -eq 0 && -f "$S36/q3/.claude/sdd.json" ]] || S36_BAD="$S36_BAD [an ignored line refused: $(s36_why)]"
s36_verdict "0256 B2: two profile lines, a near spelling beside forge and a blank-led line are each refused ST-ANSWER-INVALID before the add writes anything; a line the add does not read is not refused" "$S36_BAD"
# B3. G1, G2 AND THE JQ PROBE: a link out of the repository on the way to the workflow, a file where a directory goes,
# and a jq that does not work are each refused with nothing written inside or outside and no directory left.
S36_BAD=""
for shape in wflink ghlink ghfile hooksfile nojq; do
  rm -rf "$S36/p-$shape" "$S36/out-$shape"; s36_seed "$S36/p-$shape"; mkdir -p "$S36/out-$shape"
  case "$shape" in
    wflink) mkdir -p "$S36/p-$shape/.github"; ln -s "$S36/out-$shape" "$S36/p-$shape/.github/workflows" ;;
    ghlink) ln -s "$S36/out-$shape" "$S36/p-$shape/.github" ;;
    ghfile) printf 'x\n' > "$S36/p-$shape/.github" ;;
    hooksfile) printf 'x\n' > "$S36/p-$shape/.githooks" ;;
  esac
  S36_B="$(s36_snap "$S36/p-$shape")"
  if [[ "$shape" == nojq ]]; then
    mkdir -p "$WORK/s36-nojq"; printf '#!/bin/sh\nexit 1\n' > "$WORK/s36-nojq/jq"; chmod +x "$WORK/s36-nojq/jq"
    s36_stamp "$S36/p-$shape" 'profile=forge\ntrunk=main\n' PATH="$WORK/s36-nojq:$PATH"
    [[ "$S36_OUT" == *"[ST-NO-JQ]"* ]] || S36_BAD="$S36_BAD [nojq code: $(s36_why)]"
  else
    s36_stamp "$S36/p-$shape" 'profile=forge\ntrunk=main\n'
    [[ "$S36_OUT" == *"[ST-PREFLIGHT-REFUSED]"* && "$(grep -c '^Next: ' <<< "$S36_OUT")" -eq 1 ]] || S36_BAD="$S36_BAD [$shape code: $(s36_why)]"
  fi
  [[ "$S36_RC" -eq 1 && "$(s36_snap "$S36/p-$shape")" == "$S36_B" && -z "$(ls -A "$S36/out-$shape")" ]] || S36_BAD="$S36_BAD [$shape wrote: $(s36_why)]"
done
s36_verdict "0256 B3: a linked .github or .github/workflows, a file at .github or .githooks, and a jq that does not work are each refused before the add writes anything, inside or outside the repository, no directory left" "$S36_BAD"
# B6. H1: A REPOSITORY WHOSE OWN HOOKS LIVE IN .githooks under core.hooksPath (its own pre-push, or its own pre-commit
# alone) is refused before any write with its own code; the sentence names what was found and the Next line neither
# says the repository carries the full set nor leads to arming it.
S36_BAD=""
for h in pre-push pre-commit; do
  rm -rf "$S36/h1-$h"; s36_seed "$S36/h1-$h"; mkdir -p "$S36/h1-$h/.githooks"; printf '#!/bin/sh\nexit 0\n' > "$S36/h1-$h/.githooks/$h"; chmod +x "$S36/h1-$h/.githooks/$h"
  git -C "$S36/h1-$h" config core.hooksPath .githooks; s36_commit "$S36/h1-$h" own; S36_B="$(s36_snap "$S36/h1-$h")"
  s36_stamp "$S36/h1-$h" 'profile=forge\ntrunk=main\n'; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-CARRIES-MORE]"* && "$S36_OUT" == *"core.hooksPath"* && "$(s36_snap "$S36/h1-$h")" == "$S36_B" \
     && -n "$S36_NX" && "$S36_NX" != *"full set"* && "$S36_NX" != *"/setlist-sdd:upgrade"* ]] || S36_BAD="$S36_BAD [$h: $(s36_why)]"
done
s36_verdict "0256 B6: the add refuses a repository whose own hooks are armed from .githooks (its own pre-push, or its own pre-commit alone) with ST-FORGE-CARRIES-MORE, nothing written, the Next line true for its own hooks" "$S36_BAD"
# B7. H2: A STAMP OVER A KEPT FORGE RECORD never leaves that record over a larger set: a retrofit over a forge add whose
# key was set to solo by hand is refused before any write.
rm -rf "$S36/h2"; s36_seed "$S36/h2"; s36_stamp "$S36/h2" 'profile=forge\ntrunk=main\n'; s36_commit "$S36/h2" add
jq '.profile = "solo"' "$S36/h2/.claude/sdd.json" > "$S36/h2/sdd.t" && mv "$S36/h2/sdd.t" "$S36/h2/.claude/sdd.json"; mkdir -p "$S36/h2/tests"; printf 't\n' > "$S36/h2/tests/t.py"; s36_commit "$S36/h2" solo
S36_B="$(s36_snap "$S36/h2")"; s36_stamp "$S36/h2" "${S36_ANS}mode=retrofit\nprofile=solo\ntrunk=main\n"
if [[ "$S36_RC" -eq 1 && "$(s36_snap "$S36/h2")" == "$S36_B" && "$(jq -r .mode "$S36/h2/.claude/stamp-record.json")" == forge ]]; then
  ok "0256 B7: a retrofit over a kept forge record is refused before any write, so no forge record is left over a larger set"
else
  bad "0256 B7: a retrofit over a kept forge record is refused before any write, so no forge record is left over a larger set" "$(s36_why)"
fi
# B4. THE COLLISIONS: the add run twice, over a full stamp, over the config the remove leaves (G8: the sentence says so
# and names the two pull requests), in a subdirectory, with a trunk git does not take.
S36_BAD=""
s36_stamp "$S36/add" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-TARGET-NOT-EMPTY]"* ]] || S36_BAD="$S36_BAD [twice: $(s36_why)]"
s36_full "$S36/fullc"; S36_B="$(s36_snap "$S36/fullc")"; s36_stamp "$S36/fullc" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-TARGET-NOT-EMPTY]"* && "$S36_OUT" == *"an instance is not stamped down"* && "$(s36_snap "$S36/fullc")" == "$S36_B" ]] || S36_BAD="$S36_BAD [over a full stamp: $(s36_why)]"
s36_seed "$S36/left"; mkdir -p "$S36/left/.claude"; printf '{"trunk":"main"}\n' > "$S36/left/.claude/sdd.json"; s36_commit "$S36/left" left
s36_stamp "$S36/left" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"/setlist-sdd:remove leaves"* && "$S36_OUT" == *"pull request"* ]] || S36_BAD="$S36_BAD [the remove's residue (G8): $(s36_why)]"
mkdir -p "$S36/add/sub"; s36_stamp "$S36/add/sub" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-NOT-A-REPOSITORY]"* && ! -e "$S36/add/sub/.claude" ]] || S36_BAD="$S36_BAD [subdirectory: $(s36_why)]"
s36_seed "$S36/badt"; s36_stamp "$S36/badt" 'profile=forge\ntrunk=ma..in\n'
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-ANSWER-INVALID]"* && ! -e "$S36/badt/.claude" ]] || S36_BAD="$S36_BAD [bad trunk: $(s36_why)]"
s36_verdict "0256 B4: the add refuses a second run, a full stamp (no down move), the config the remove leaves with the two pull requests named, a subdirectory and a trunk git does not take, each with nothing written" "$S36_BAD"
# B5. B2, THE TRUNK: with no answer the add records the remote's default branch; with no remote it takes the branch
# HEAD names only when that is the only local branch; an answer that is neither a local branch nor the remote's branch
# of that name is refused (G10). Each refusal says which answer to give.
S36_BAD=""
s36_seed "$S36/t-only"; s36_stamp "$S36/t-only" 'profile=forge\n'
[[ "$S36_RC" -eq 0 && "$(jq -r .trunk "$S36/t-only/.claude/sdd.json" 2>/dev/null)" == main ]] || S36_BAD="$S36_BAD [one local branch: $(s36_why)]"
s36_seed "$S36/t-feat"; git -C "$S36/t-feat" checkout -q -b adopt; S36_B="$(s36_snap "$S36/t-feat")"; s36_stamp "$S36/t-feat" 'profile=forge\n'
[[ "$S36_RC" -eq 1 && "$(grep '^Next: ' <<< "$S36_OUT")" == *"set trunk"* && "$(s36_snap "$S36/t-feat")" == "$S36_B" ]] || S36_BAD="$S36_BAD [a feature branch, no remote: $(s36_why)]"
s36_seed "$S36/t-orig"; git -C "$S36/t-orig" clone -q --bare "$S36/t-orig" "$S36/t-orig.git" 2>/dev/null; git -C "$S36/t-orig" remote add origin "$S36/t-orig.git"
git -C "$S36/t-orig" fetch -q origin; git -C "$S36/t-orig" remote set-head origin main >/dev/null 2>&1; git -C "$S36/t-orig" checkout -q -b adopt
s36_stamp "$S36/t-orig" 'profile=forge\n'
[[ "$S36_RC" -eq 0 && "$(jq -r .trunk "$S36/t-orig/.claude/sdd.json" 2>/dev/null)" == main ]] || S36_BAD="$S36_BAD [the remote's default from a branch: $(s36_why)]"
s36_seed "$S36/t-mast"; git -C "$S36/t-mast" branch -q -m main master; S36_B="$(s36_snap "$S36/t-mast")"; s36_stamp "$S36/t-mast" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 1 && "$(grep '^Next: ' <<< "$S36_OUT")" == *"set trunk"* && "$(s36_snap "$S36/t-mast")" == "$S36_B" ]] || S36_BAD="$S36_BAD [an answer that is no branch here (G10): $(s36_why)]"
s36_verdict "0256 B5: the add takes the remote's default or the one local branch, and refuses a feature branch with no remote and an answered trunk that is no branch here, naming the trunk answer" "$S36_BAD"
# B6. THE TRUNK AS GIT SPELLS IT. trunk=Main on a repository whose branch is main: on a disk that folds case the loose ref
# answers for Main, and a check recording Main reads every pull request into main as not a trunk pull request and
# passes it unread. Wherever the disk folds case or not, Main is never what .claude/sdd.json records; where the add
# runs, the check it stamped, run offline in a fresh clone as the workflow runs it, refuses a secret in a pull request
# into main and never prints the not-a-trunk line. Two branches that differ from the answer only in case refuse it.
S36_BAD=""
s36_seed "$S36/t-case"; s36_stamp "$S36/t-case" 'profile=forge\ntrunk=Main\n'
S36_REC="$(jq -r .trunk "$S36/t-case/.claude/sdd.json" 2>/dev/null)"
[[ "$S36_REC" != Main ]] || S36_BAD="$S36_BAD [the answer Main was recorded: $(s36_why)]"
if [[ "$S36_RC" -eq 0 ]]; then
  [[ "$S36_REC" == main ]] || S36_BAD="$S36_BAD [recorded '$S36_REC', not main]"
  s36_commit "$S36/t-case" add; s36_branch "$S36/t-case" sec
  printf 'k = "%s%s"\n' AKIA QQQQZZZZ12345678 > "$S36/t-case/src/k.py"; s36_commit "$S36/t-case" sec; git -C "$S36/t-case" checkout -q main
  s36_git "$S36/t-case-run" && git -C "$S36/t-case-run" fetch -q --update-head-ok "$S36/t-case" main:main sec:sec \
    && git -C "$S36/t-case-run" checkout -q sec && s36_fc "$S36/t-case-run" sec
  [[ "$S36_RC" -eq 1 && "$S36_TOK" == "SCAN-REFUSED" ]] || S36_BAD="$S36_BAD [the stamped check did not refuse the secret: $(s36_fwhy)]"
  [[ "$S36_TOK$S36_ERR" != *"not a trunk pull request"* ]] || S36_BAD="$S36_BAD [the check read main as not the trunk]"
fi
s36_seed "$S36/t-twins"; git -C "$S36/t-twins" update-ref refs/remotes/origin/MAIN HEAD; S36_B="$(s36_snap "$S36/t-twins")"
s36_stamp "$S36/t-twins" 'profile=forge\ntrunk=Main\n'
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *ST-ANSWER-INVALID* && "$(s36_snap "$S36/t-twins")" == "$S36_B" ]] || S36_BAD="$S36_BAD [two case twins: $(s36_why)]"
s36_verdict "0257 B6: the forge add records the trunk as git spells it (trunk=Main where the branch is main is never recorded as Main; where the add runs, its check refuses a secret in a pull request into main), and two branches differing from the answer only in case refuse it" "$S36_BAD"
fi; shard_region_end
# <<< SHARD-END forge-add-0256
# >>> SHARD-BEGIN forge-refresh-0256 tier=slow cost=40
if shard_region forge-refresh-0256; then
S36="$WORK/s36r"; mkdir -p "$S36"
S36_V="$(jq -r .version "$ROOT/.claude-plugin/plugin.json")"
# C1. THE REFRESH OF A FORGE ADD refreshes the check and the library, delivers the workflow where it is missing,
# delivers no local hook, writes no git setting and says so; a stale library is replaced and the version recorded
# over the two.
S36_BAD=""
s36_add "$S36/c1"; s36_refresh "$S36/c1"
[[ "$S36_RC" -eq 0 && "$S36_OUT" == *"the profile: forge"* && "$(grep -c ': current$' <<< "$S36_OUT")" -eq 3 ]] || S36_BAD="$S36_BAD [report: $(s36_why)]"
s36_refresh "$S36/c1" --apply
[[ "$S36_RC" -eq 0 && "$S36_OUT" == *"nothing was armed"* && -z "$(git -C "$S36/c1" status --porcelain)" && -z "$(s36_settings "$S36/c1")" ]] || S36_BAD="$S36_BAD [apply current: $(s36_why) $(git -C "$S36/c1" status --porcelain | tr '\n' ' ')]"
printf '# stale\n' >> "$S36/c1/.githooks/setlist-hook-lib.sh"; jq '.plugin.version = "2.18.0"' "$S36/c1/.claude/sdd.json" > "$S36/c1/sdd.t" && mv "$S36/c1/sdd.t" "$S36/c1/.claude/sdd.json"; s36_commit "$S36/c1" stale
s36_refresh "$S36/c1"
[[ "$S36_OUT" == *".githooks/setlist-hook-lib.sh: differs from this plugin, would be refreshed"* ]] || S36_BAD="$S36_BAD [stale report: $(s36_why)]"
s36_refresh "$S36/c1" --apply
[[ "$S36_RC" -eq 0 && "$(jq -r .plugin.version "$S36/c1/.claude/sdd.json")" == "$S36_V" && "$(jq -r .profile "$S36/c1/.claude/sdd.json")" == forge ]] \
  && cmp -s "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$S36/c1/.githooks/setlist-hook-lib.sh" && [[ -z "$(s36_settings "$S36/c1")" && ! -e "$S36/c1/.githooks/pre-push" && ! -e "$S36/c1/.claude/hooks/trunk-audit.sh" ]] \
  || S36_BAD="$S36_BAD [stale apply: $(s36_why)]"
s36_verdict "0256 C1: the refresh of a forge add reports the forge set, refreshes the check and the library (the workflow delivered only where missing), records the version over them, and arms nothing" "$S36_BAD"
# C2. THE REFUSALS: --grow on forge, a newer recorded version, and (G5) a forge key on an instance carrying more than
# the forge set, before any report line, nothing written; (G6) an unknown value names every known one.
S36_BAD=""
s36_add "$S36/c2"; S36_B="$(s36_snap "$S36/c2")"
s36_refresh "$S36/c2" --apply --grow
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-GROW-FORGE]"* && "$(s36_snap "$S36/c2")" == "$S36_B" ]] || S36_BAD="$S36_BAD [grow: $(s36_why)]"
jq '.plugin.version = "99.0.0"' "$S36/c2/.claude/sdd.json" > "$S36/c2/sdd.t" && mv "$S36/c2/sdd.t" "$S36/c2/.claude/sdd.json"; s36_commit "$S36/c2" newer
s36_refresh "$S36/c2" --apply
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-REFRESH-BACKWARDS]"* ]] || S36_BAD="$S36_BAD [newer: $(s36_why)]"
for g5 in full hookspath audit prepush record unreadable; do
  case "$g5" in
    full) s36_full "$S36/g5-$g5"; jq '.profile = "forge"' "$S36/g5-$g5/.claude/sdd.json" > "$S36/g5-$g5/sdd.t" && mv "$S36/g5-$g5/sdd.t" "$S36/g5-$g5/.claude/sdd.json" ;;
    *) s36_add "$S36/g5-$g5" ;;
  esac
  case "$g5" in
    hookspath) git -C "$S36/g5-$g5" config core.hooksPath .githooks ;;
    audit) cp "$ROOT/scripts/trunk-audit.sh" "$S36/g5-$g5/.claude/hooks/trunk-audit.sh" ;;
    prepush) cp "$ROOT/templates/git-hooks/pre-push" "$S36/g5-$g5/.githooks/pre-push" ;;
    record) jq '.mode = "retrofit"' "$S36/g5-$g5/.claude/stamp-record.json" > "$S36/g5-$g5/r.t" && mv "$S36/g5-$g5/r.t" "$S36/g5-$g5/.claude/stamp-record.json" ;;
    unreadable) printf 'not json\n' > "$S36/g5-$g5/.claude/stamp-record.json" ;;
  esac
  s36_commit "$S36/g5-$g5" g5; S36_B="$(s36_snap "$S36/g5-$g5")"
  for m in "" --apply; do
    s36_refresh "$S36/g5-$g5" $m
    [[ "$S36_RC" -eq 1 && "$(printf '%s\n' "$S36_OUT" | grep -v '^Next: ' | head -n 1)" == *"[ST-PROFILE-FORGE-OVER-SET]"* && "$(s36_snap "$S36/g5-$g5")" == "$S36_B" \
       && "$(grep -c '^Next: ' <<< "$S36_OUT")" -eq 1 ]] || S36_BAD="$S36_BAD [G5 $g5 ${m:-report}: $(s36_why)]"
    if [[ "$g5" == unreadable ]]; then
      [[ "$S36_OUT" == *"could not be read"* && "$(grep '^Next: ' <<< "$S36_OUT")" != *'remove "profile"'* ]] || S36_BAD="$S36_BAD [G5 unreadable sentence: $(s36_why)]"
    fi
  done
done
s36_add "$S36/g6"; jq '.profile = "Forge"' "$S36/g6/.claude/sdd.json" > "$S36/g6/sdd.t" && mv "$S36/g6/sdd.t" "$S36/g6/.claude/sdd.json"; s36_commit "$S36/g6" typo
s36_refresh "$S36/g6"; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-PROFILE-UNKNOWN]"* && "$S36_NX" == *'"forge"'* && "$S36_NX" == *'"solo"'* && "$S36_NX" == *"git log -p -- .claude/sdd.json"* && "$S36_NX" == *"arms"* ]] || S36_BAD="$S36_BAD [G6: $(s36_why)]"
s36_verdict "0256 C2: the refresh refuses --grow on forge, a newer recorded version, a forge key over more than the forge set (six shapes, before any report line, nothing written, an unreadable record said so), and names every known value on an unknown one" "$S36_BAD"
# C5. H4, THE REFRESH READS BEFORE IT WRITES: .githooks, .github or .github/workflows a link out of the repository is
# refused before the first write, nothing made or written outside (the outside directory byte for byte as it was).
S36_BAD=""
for l in githooks github workflows; do
  s36_add "$S36/c5-$l"; mkdir -p "$S36/out5-$l"
  case "$l" in
    githooks) cp "$S36/c5-$l/.githooks/setlist-hook-lib.sh" "$S36/out5-$l/setlist-hook-lib.sh"; printf '# old\n' >> "$S36/out5-$l/setlist-hook-lib.sh"
              rm -rf "$S36/c5-$l/.githooks"; ln -s "$S36/out5-$l" "$S36/c5-$l/.githooks" ;;
    github) rm -rf "$S36/c5-$l/.github"; ln -s "$S36/out5-$l" "$S36/c5-$l/.github" ;;
    workflows) rm -rf "$S36/c5-$l/.github/workflows"; ln -s "$S36/out5-$l" "$S36/c5-$l/.github/workflows" ;;
  esac
  s36_commit "$S36/c5-$l" link; S36_O="$(s36_snap "$S36/out5-$l")"
  s36_refresh "$S36/c5-$l" --apply
  [[ "$S36_RC" -eq 1 && "$(s36_snap "$S36/out5-$l")" == "$S36_O" && "$(grep -c '^Next: ' <<< "$S36_OUT")" -eq 1 ]] || S36_BAD="$S36_BAD [$l: $(s36_why)]"
done
s36_verdict "0256 C5: the forge refresh refuses a linked .githooks, .github or .github/workflows before its first write, the outside directory as it was" "$S36_BAD"
# C6. H2, THE ROUTE THE NEXT LINES NAME, WALKED: from a forge add, the grow refusal of the refresh names the one
# step, the retrofit with the solo answer on a branch of the trunk; taken, it grows the add to a solo instance, and
# the remove then leaves what it leaves after a plain solo retrofit, and the user files stand.
S36_BAD=""
s36_add "$S36/c6"; mkdir -p "$S36/c6/tests"; printf 't\n' > "$S36/c6/tests/t.py"; s36_commit "$S36/c6" tests
s36_refresh "$S36/c6" --apply --grow; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_OUT" == *"[ST-GROW-FORGE]"* && "$S36_NX" == *"/setlist-sdd:retrofit with profile=solo on a branch of the trunk"* && "$S36_NX" != *"aside"* ]] || S36_BAD="$S36_BAD [the Next line: $(s36_why)]"
git -C "$S36/c6" checkout -q -b grow main
s36_stamp "$S36/c6" "${S36_ANS}mode=retrofit\nprofile=solo\n"
[[ "$S36_RC" -eq 0 && "$S36_OUT" == *"grew the forge check to the solo profile"* ]] || S36_BAD="$S36_BAD [the retrofit: $(s36_why)]"
[[ "$(jq -r .profile "$S36/c6/.claude/sdd.json")" == solo && "$(jq -r '.files | has(".claude/hooks/forge-check.sh")' "$S36/c6/.claude/stamp-record.json")" == true ]] || S36_BAD="$S36_BAD [the merge]"
s36_commit "$S36/c6" grow
s36_seed "$S36/c6c"; mkdir -p "$S36/c6c/tests"; printf 't\n' > "$S36/c6c/tests/t.py"; s36_commit "$S36/c6c" tests
s36_stamp "$S36/c6c" "${S36_ANS}mode=retrofit\nprofile=solo\ntrunk=main\n"; s36_commit "$S36/c6c" solo
for d in c6 c6c; do s36_unstamp "$S36/$d" --yes; [[ "$S36_RC" -eq 0 ]] || S36_BAD="$S36_BAD [remove $d: $(s36_why)]"; done
S36_L1="$(cd "$S36/c6" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | tr '\n' ' ')"
S36_L0="$(cd "$S36/c6c" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | tr '\n' ' ')"
[[ "$S36_L1" == "$S36_L0" ]] || S36_BAD="$S36_BAD [left after the grow: $S36_L1 | after a plain solo retrofit: $S36_L0]"
[[ -f "$S36/c6/src/app.py" && -f "$S36/c6/tests/t.py" && -f "$S36/c6/README.md" && ! -e "$S36/c6/.claude/hooks/forge-check.sh" && ! -e "$S36/c6/.github/workflows/setlist-forge-check.yml" ]] || S36_BAD="$S36_BAD [user files or forge files]"
s36_verdict "0256 C6: the route the grow refusal names, the retrofit with the solo answer, walked from a forge add, ends in a solo instance whose remove leaves what a plain solo retrofit leaves" "$S36_BAD"
# C3. HB2: A REPEATED FLAG IS A USAGE ERROR.
S36_BAD=""
for f in "--apply --apply" "--grow --grow" "--apply --grow --apply"; do
  # shellcheck disable=SC2086  # the flags are split on purpose
  s36_refresh "$S36/c1" $f
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-USAGE]"* ]] || S36_BAD="$S36_BAD [$f: $(s36_why)]"
done
s36_verdict "0256 C3: the refresh refuses --apply or --grow given twice with the usage code" "$S36_BAD"
fi; shard_region_end
# <<< SHARD-END forge-refresh-0256
# >>> SHARD-BEGIN forge-remove-0256 tier=push cost=11
if shard_region forge-remove-0256; then
S36="$WORK/s36u"; mkdir -p "$S36"
# D1. THE REMOVE OF A FORGE ADD, with and without the record: the four files and the record go, the user's files stay,
# and a merge.ff or a hooks path the user set stays as it is; a full stamp whose key was set to forge by hand, its
# record removed, is not read as the forge shape (G5): what the stamp wrote and set beyond that shape goes too.
S36_BAD=""
for S36_K in u1 u2 u4; do
  s36_seed "$S36/$S36_K"; s36_stamp "$S36/$S36_K" 'profile=forge\ntrunk=main\n'; [[ "$S36_K" != u2 ]] || rm -f "$S36/u2/.claude/stamp-record.json"
  s36_commit "$S36/$S36_K" add; git -C "$S36/$S36_K" config merge.ff false; [[ "$S36_K" != u4 ]] || git -C "$S36/u4" config core.hooksPath .githooks
  S36_B="$(s36_settings "$S36/$S36_K")"; s36_unstamp "$S36/$S36_K" --yes
  [[ "$S36_RC" -eq 0 && ! -e "$S36/$S36_K/.claude/hooks/forge-check.sh" && ( "$S36_K" == u2 || ! -e "$S36/$S36_K/.claude/sdd.json" ) && ! -e "$S36/$S36_K/.claude/stamp-record.json" \
     && ! -e "$S36/$S36_K/.github/workflows/setlist-forge-check.yml" && -f "$S36/$S36_K/README.md" && -f "$S36/$S36_K/src/app.py" ]] || S36_BAD="$S36_BAD [$S36_K: $(s36_why)]"
  [[ "$(s36_settings "$S36/$S36_K")" == "$S36_B" ]] || S36_BAD="$S36_BAD [$S36_K: the settings were $(tr '\n' ' ' <<< "$S36_B"), are $(s36_settings "$S36/$S36_K" | tr '\n' ' ')]"
done
s36_full "$S36/u3"; jq '.profile = "forge"' "$S36/u3/.claude/sdd.json" > "$S36/u3/sdd.t" && mv "$S36/u3/sdd.t" "$S36/u3/.claude/sdd.json"
rm -f "$S36/u3/.claude/stamp-record.json"; s36_commit "$S36/u3" hand; [[ -e "$S36/u3/.githooks/pre-push" ]] || S36_BAD="$S36_BAD [fixture: the full stamp has no pre-push]"
s36_unstamp "$S36/u3" --yes
[[ "$S36_RC" -eq 0 && ! -e "$S36/u3/.githooks/pre-push" && ! -e "$S36/u3/.claude/hooks/trunk-audit.sh" && -z "$(s36_settings "$S36/u3")" ]] || S36_BAD="$S36_BAD [G5 full set: $(s36_why)]"
s36_verdict "0256 D1: the remove of a forge add, with and without its record, takes the four files and the record and leaves a merge.ff and a hooks path the user set; a full stamp with a hand-set forge key and no record is not read as the forge shape" "$S36_BAD"
fi; shard_region_end
# <<< SHARD-END forge-remove-0256
# >>> SHARD-BEGIN owns-writer-0256 tier=push cost=3
if shard_region owns-writer-0256; then
S36="$WORK/s36o"; mkdir -p "$S36"
s36_spec() { # a committed repository with one ACTIVE spec signed by the writer
  s36_seed "$1" && mkdir -p "$1/specs" && printf '# Spec\n\nStatus: ACTIVE\nSpec-hash: X\n\n## Body\ntext\n\n## Closing report\n' > "$1/specs/0001-x.md" \
    && h="$(s36_env bash "$ROOT/scripts/spec-hash.sh" "$1/specs/0001-x.md")" && sed -i.s36 "s/Spec-hash: X/Spec-hash: $h/" "$1/specs/0001-x.md" && rm -f "$1/specs/0001-x.md.s36" && s36_commit "$1" spec
}
s36_own() { local d="$1"; shift; S36_RC=0; S36_OUT="$(cd "$d" && s36_env bash "$ROOT/scripts/spec-hash.sh" --append-owns specs/0001-x.md "$@" 2>&1)" || S36_RC=$?; }
# O1. A DECLARATION NAMES A FILE: a path that names an existing directory is refused with nothing written.
s36_spec "$S36/o1"; mkdir -p "$S36/o1/src/d"; printf 'a\n' > "$S36/o1/src/d/a.py"; S36_B="$(git -C "$S36/o1" hash-object specs/0001-x.md)"
s36_own "$S36/o1" src/d
if [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-OWNS-SHAPE]"* && "$S36_OUT" == *"directory"* && "$(git -C "$S36/o1" hash-object specs/0001-x.md)" == "$S36_B" \
      && "$(grep '^Next: ' <<< "$S36_OUT")" == *"file"* ]]; then
  ok "0256 O1: --append-owns refuses a path that names an existing directory with ST-OWNS-SHAPE, nothing written, the Next line naming the files"
else
  bad "0256 O1: --append-owns refuses a path that names an existing directory with ST-OWNS-SHAPE, nothing written, the Next line naming the files" "$(s36_why)"
fi
# O2. A SECOND APPEND BEFORE THE FIRST IS COMMITTED: the committed spec is in step with its own hash and only the
# working copy differs, so the writer says that, and its Next line says to commit or restore the working copy.
s36_spec "$S36/o2"; printf 'a\n' > "$S36/o2/src/a.py"; printf 'b\n' > "$S36/o2/src/b.py"
s36_own "$S36/o2" src/a.py; S36_B="$(git -C "$S36/o2" hash-object specs/0001-x.md)"
s36_own "$S36/o2" src/b.py; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
if [[ "$S36_RC" -eq 1 && "$S36_OUT" != *"the committed spec already reads drifted"* && "$S36_OUT" == *"working copy"* && "$S36_NX" == *"commit"* && "$S36_NX" != *"REVISED"* \
      && "$(git -C "$S36/o2" hash-object specs/0001-x.md)" == "$S36_B" ]]; then
  ok "0256 O2: a second append before the first is committed says the working copy carries an uncommitted change and sends the user to commit or restore it, not to REVISED; nothing written"
else
  bad "0256 O2: a second append before the first is committed says the working copy carries an uncommitted change and sends the user to commit or restore it, not to REVISED; nothing written" "$(s36_why)"
fi
# A5. THE GRAMMAR ANSWERS FIRST: an empty argument and a parent path are outside the grammar, not a directory.
s36_spec "$S36/a5"; S36_B=""
for S36_A in "" ".." "src/.."; do
  s36_own "$S36/a5" "$S36_A"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"outside the ownership grammar"* && "$S36_OUT" != *"names a directory"* ]] || S36_B="$S36_B [$S36_A: $(s36_why)]"
done
s36_verdict "0256 A5: an empty argument and a parent path are told they are outside the grammar, not that they name a directory" "$S36_B"
# A6. A HAND EDIT IS NOT AN APPEND: a working copy whose body and Spec-hash were both edited by hand meets the
# drifted refusal, not the uncommitted-append one.
s36_spec "$S36/a6"; printf 'a\n' > "$S36/a6/src/a.py"; S36_B=""
sed -i.s36 's/^text$/text edited by hand/' "$S36/a6/specs/0001-x.md" && rm -f "$S36/a6/specs/0001-x.md.s36"
S36_H="$(s36_env bash "$ROOT/scripts/spec-hash.sh" "$S36/a6/specs/0001-x.md" 2>/dev/null)"
sed -i.s36 "s/^Spec-hash: .*/Spec-hash: $S36_H/" "$S36/a6/specs/0001-x.md" && rm -f "$S36/a6/specs/0001-x.md.s36"
s36_own "$S36/a6" src/a.py
[[ "$S36_RC" -eq 1 && -n "$S36_H" && "$S36_OUT" == *"[ST-SPEC-DRIFTED]"* && "$S36_OUT" != *"[ST-SPEC-UNCOMMITTED]"* ]] || S36_B="$(s36_why)"
s36_verdict "0256 A6: a working copy whose body and Spec-hash were edited by hand meets the drifted refusal, not the uncommitted-append one" "$S36_B"
fi; shard_region_end
# <<< SHARD-END owns-writer-0256

# >>> SHARD-BEGIN forge-more-0256 tier=slow cost=78
if shard_region forge-more-0256; then
S36="$WORK/s36m"; mkdir -p "$S36"
# N1. THE HOOKS PATH IS A DIRECTORY, NOT A SPELLING: each spelling git arms as .githooks is refused by the add, and
# a hooks path elsewhere is not.
S36_B=""; S36_I=0
for S36_V in ".githooks/" "./.githooks" "ABS" ".githooks/."; do
  S36_I=$((S36_I + 1)); s36_seed "$S36/n1-$S36_I"; mkdir -p "$S36/n1-$S36_I/.githooks"; printf 'x\n' > "$S36/n1-$S36_I/.githooks/README"; s36_commit "$S36/n1-$S36_I" hooksdir
  [[ "$S36_V" != ABS ]] || S36_V="$S36/n1-$S36_I/.githooks"
  git -C "$S36/n1-$S36_I" config core.hooksPath "$S36_V"; S36_S0="$(s36_snap "$S36/n1-$S36_I")"
  s36_stamp "$S36/n1-$S36_I" 'profile=forge\ntrunk=main\n'
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-CARRIES-MORE]"* && "$S36_OUT" == *"core.hooksPath is set to .githooks"* && "$(s36_snap "$S36/n1-$S36_I")" == "$S36_S0" ]] || S36_B="$S36_B [$S36_V $(s36_why)]"
done
s36_seed "$S36/n1c"; mkdir -p "$S36/n1c/.hooks-own"; git -C "$S36/n1c" config core.hooksPath .hooks-own; s36_stamp "$S36/n1c" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [control .hooks-own $(s36_why)]"
s36_verdict "0256 N1: the add reads the hooks path as the directory git runs hooks from: .githooks/, ./.githooks, its absolute path and .githooks/. are refused, another directory is not" "$S36_B"
# N2. THE ADD NAMES THE THREE READINGS, AND EACH NEXT LINE LEADS ELSEWHERE: a pre-push hook moved out and the hooks
# path pointed after it, or a hooks path unset over an empty .githooks, then the add succeeds.
S36_B=""
s36_seed "$S36/n2a"; mkdir -p "$S36/n2a/.githooks"; printf '#!/bin/sh\nexit 0\n' > "$S36/n2a/.githooks/pre-push"; s36_commit "$S36/n2a" hooks
s36_stamp "$S36/n2a" 'profile=forge\ntrunk=main\n'; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"core.hooksPath is not .githooks, .githooks holds no pre-push hook and .claude/hooks holds no trunk audit"* && "$S36_NX" == *"move .githooks/pre-push"* ]] || S36_B="$S36_B [pre-push $(s36_why)]"
mkdir -p "$S36/n2a/.hooks-own"; git -C "$S36/n2a" mv .githooks/pre-push .hooks-own/pre-push; s36_commit "$S36/n2a" moved; git -C "$S36/n2a" config core.hooksPath .hooks-own
s36_stamp "$S36/n2a" 'profile=forge\ntrunk=main\n'; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [after the move $(s36_why)]"
s36_seed "$S36/n2b"; git -C "$S36/n2b" config core.hooksPath .githooks
s36_stamp "$S36/n2b" 'profile=forge\ntrunk=main\n'; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_NX" == *"git config --unset core.hooksPath"* && "$S36_NX" != *"move .githooks/pre-push"* ]] || S36_B="$S36_B [hooks path $(s36_why)]"
git -C "$S36/n2b" config --unset core.hooksPath; s36_stamp "$S36/n2b" 'profile=forge\ntrunk=main\n'; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [after the unset $(s36_why)]"
s36_seed "$S36/n2c"; mkdir -p "$S36/n2c/.claude/hooks"; printf 'x\n' > "$S36/n2c/.claude/hooks/trunk-audit.sh"; s36_commit "$S36/n2c" audit
s36_stamp "$S36/n2c" 'profile=forge\ntrunk=main\n'; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_NX" == *"/setlist-sdd:upgrade"* && "$S36_NX" != *"move .githooks/pre-push"* ]] || S36_B="$S36_B [audit $(s36_why)]"
s36_verdict "0256 N2: the add's refusal names the three readings, and its Next line answers the reading found, so following it ends in the add" "$S36_B"
# N4. A RETROFIT OF ANOTHER PLUGIN OVER A FORGE ADD (the record of a full stamp, the config still forge, armed): the
# refresh names every finding at once, its Next line ends clean when followed, and the remove reads the instance.
S36_B=""
s36_add "$S36/n4"; mkdir -p "$S36/n4/tests"; printf 't\n' > "$S36/n4/tests/t.py"; s36_commit "$S36/n4" tests
cp "$S36/n4/.claude/sdd.json" "$S36/n4.forge.json"; rm -f "$S36/n4/.claude/sdd.json" "$S36/n4/.claude/stamp-record.json"
s36_stamp "$S36/n4" "${S36_ANS}mode=retrofit\ntrunk=main\n"; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [the full retrofit $(s36_why)]"
jq -s '.[0] + {profile: "forge"}' "$S36/n4/.claude/sdd.json" > "$S36/n4.cfg" && mv "$S36/n4.cfg" "$S36/n4/.claude/sdd.json"; s36_commit "$S36/n4" "older retrofit"
s36_refresh "$S36/n4"; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"records a stamp that is not the forge check alone; core.hooksPath is set to .githooks; .githooks/pre-push is present; .claude/hooks/trunk-audit.sh is present"* \
   && "$S36_NX" == *'remove "profile"'* && "$S36_NX" != *"git log"* ]] || S36_B="$S36_B [refresh $(s36_why)]"
jq 'del(.profile)' "$S36/n4/.claude/sdd.json" > "$S36/n4.cfg" && mv "$S36/n4.cfg" "$S36/n4/.claude/sdd.json"; s36_commit "$S36/n4" "the full set"
s36_refresh "$S36/n4" --apply; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [after the Next line $(s36_why)]"
# 5: the record of the add was taken out above, so the two files only the add wrote are named as left (spec 0290)
s36_unstamp "$S36/n4" --dry-run; [[ "$S36_RC" -eq 5 && "$S36_OUT" == *"forge-check.sh"* && "$S36_OUT" == *"not complete: 2 of the files Setlist delivered"* ]] || S36_B="$S36_B [remove dry run $(s36_why)]"
s36_verdict "0256 N4: over a forge add a retrofit of another set left, the refresh names every finding, its Next line followed ends in a refresh at rc 0, and the remove reads the instance" "$S36_B"
# H-1 (the second reading). A FORGE RECORD BESIDE MORE THAN THE FORGE SET, armed, is refused by the remove with
# nothing changed, and never read as "the forge check alone never sets it"; a plain forge add stays the forge shape.
S36_B=""
s36_add "$S36/h1"; cp "$ROOT/templates/git-hooks/pre-push" "$S36/h1/.githooks/pre-push"; chmod +x "$S36/h1/.githooks/pre-push"; s36_commit "$S36/h1" hooks
git -C "$S36/h1" config core.hooksPath .githooks; git -C "$S36/h1" config merge.ff false
S36_S0="$(s36_snap "$S36/h1")"; s36_unstamp "$S36/h1" --yes
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-RECORD-KEPT]"* && "$S36_OUT" == *"this instance no longer reads as the forge check alone"* && "$S36_OUT" != *"a later stamp"* \
   && "$S36_OUT" != *"the forge check alone never sets it"* && "$(s36_snap "$S36/h1")" == "$S36_S0" ]] || S36_B="$(s36_why)"
s36_add "$S36/h1c"; s36_unstamp "$S36/h1c" --dry-run
[[ "$S36_RC" -eq 0 && "$S36_OUT" == *"the forge check alone never sets it"* ]] || S36_B="$S36_B [control $(s36_why)]"
s36_verdict "0256 H-1: the remove refuses a forge record beside a .githooks pre-push and both settings, nothing changed; a plain forge add stays the forge shape" "$S36_B"
# H1 (C7). AN OLDER RETROFIT THAT KEPT THE FORGE RECORD: the record of the forge add over the full set, the config
# still forge, the clone armed. s36_kept builds it; s36_left reads what a remove left against what it printed.
s36_kept() { # s36_kept <dir>
  s36_add "$1"; mkdir -p "$1/tests"; printf 't\n' > "$1/tests/t.py"; s36_commit "$1" tests
  cp "$1/.claude/stamp-record.json" "$1.rec"; rm -f "$1/.claude/sdd.json" "$1/.claude/stamp-record.json"
  s36_stamp "$1" "${S36_ANS}mode=retrofit\ntrunk=main\n"
  cp "$1.rec" "$1/.claude/stamp-record.json"; jq '. + {profile: "forge"}' "$1/.claude/sdd.json" > "$1.cfg" && mv "$1.cfg" "$1/.claude/sdd.json"
  s36_commit "$1" "older retrofit"
}
s36_left() { # s36_left <dir>: each path left outside the seed that the remove output names neither whole nor by its
  # top directory on a line of its own (specs/, kept whole)
  local f
  while IFS= read -r f; do f="${f#./}"
    case "$f" in src/*|tests/*|docs/*|README.md) continue ;; esac
    [[ "$S36_OUT" == *"$f"* || ( "$f" == */* && "$S36_OUT" == *$'\n'"  ${f%%/*}/"$'\n'* ) ]] || printf '%s ' "$f"
  done < <(cd "$1" && find . -path ./.git -prune -o -type f -print)
}
for S36_W in full solo; do
  S36_B=""; S36_D="$S36/kept-$S36_W"; s36_kept "$S36_D"
  s36_refresh "$S36_D"; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
  [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-PROFILE-FORGE-OVER-SET]"* && "$S36_NX" == *"git rm .claude/stamp-record.json"* ]] || S36_B="$S36_B [refusal $(s36_why)]"
  if [[ "$S36_W" == full ]]; then jq 'del(.profile)' "$S36_D/.claude/sdd.json" > "$S36_D.cfg"; else jq '.profile = "solo"' "$S36_D/.claude/sdd.json" > "$S36_D.cfg"; fi
  mv "$S36_D.cfg" "$S36_D/.claude/sdd.json"; git -C "$S36_D" rm -q .claude/stamp-record.json; s36_commit "$S36_D" "the Next line, $S36_W"
  s36_refresh "$S36_D" --apply; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [refresh $(s36_why)]"
  s36_commit "$S36_D" refreshed
  s36_unstamp "$S36_D" --yes; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [remove $(s36_why)]"
  [[ -z "$(s36_settings "$S36_D")" ]] || S36_B="$S36_B [settings left: $(s36_settings "$S36_D" | tr '\n' ' ')]"
  S36_L="$(s36_left "$S36_D")"; [[ -z "$S36_L" ]] || S36_B="$S36_B [left unnamed: $S36_L]"
  s36_verdict "0256 C7 H1 ($S36_W): an older retrofit that kept the forge record, the refresh's Next line followed word for word, the refresh, then the remove: both settings unset and every file left named" "$S36_B"
done
# The record kept, before any refresh: the remove and the full refresh refuse with nothing changed, the same step.
S36_B=""; s36_kept "$S36/kept-rm"; S36_S0="$(s36_snap "$S36/kept-rm")"
s36_unstamp "$S36/kept-rm" --yes; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-RECORD-KEPT]"* && "$S36_NX" == *"git rm .claude/stamp-record.json"* && "$(s36_snap "$S36/kept-rm")" == "$S36_S0" ]] || S36_B="$S36_B [remove $(s36_why)]"
jq 'del(.profile)' "$S36/kept-rm/.claude/sdd.json" > "$S36/kept-rm.cfg" && mv "$S36/kept-rm.cfg" "$S36/kept-rm/.claude/sdd.json"; s36_commit "$S36/kept-rm" "the key alone"
S36_S0="$(s36_snap "$S36/kept-rm")"; s36_refresh "$S36/kept-rm" --apply; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-RECORD-KEPT]"* && "$S36_NX" == *"git rm .claude/stamp-record.json"* && "$(s36_snap "$S36/kept-rm")" == "$S36_S0" ]] || S36_B="$S36_B [refresh under the full config $(s36_why)]"
s36_unstamp "$S36/kept-rm" --yes; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-RECORD-KEPT]"* ]] || S36_B="$S36_B [remove under the full config $(s36_why)]"
git -C "$S36/kept-rm" rm -q .claude/stamp-record.json; s36_commit "$S36/kept-rm" "the Next line"
s36_unstamp "$S36/kept-rm" --yes; [[ "$S36_RC" -eq 0 && -z "$(s36_settings "$S36/kept-rm")" ]] || S36_B="$S36_B [the Next line followed $(s36_why)]"
S36_L="$(s36_left "$S36/kept-rm")"; [[ -z "$S36_L" ]] || S36_B="$S36_B [left unnamed: $S36_L]"
s36_verdict "0256 C7 H1 (remove first): the remove and the refresh refuse a kept forge record with nothing changed, and the Next line followed ends in a remove that unsets both settings and names every file left" "$S36_B"
# F5 (C6). A BRANCH FORKED BEFORE THE ADOPTION carries no config: its pull request is refused as not an instance, and
# the merge of the trunk into the branch, the step Part 8b gives, clears it.
S36_B=""
s36_add "$S36/f5"; git -C "$S36/f5" checkout -q -b old main~1; printf 'y = 2\n' >> "$S36/f5/src/app.py"; s36_commit "$S36/f5" old; git -C "$S36/f5" checkout -q main
s36_fc "$S36/f5" old; [[ "$S36_RC" -eq 1 && "$S36_TOK" == *NOT-AN-INSTANCE* ]] || S36_B="[before: $(s36_fwhy)]"
git -C "$S36/f5" checkout -q old; git -C "$S36/f5" -c core.hooksPath=/dev/null merge -q --no-ff main -m "merge the trunk" >/dev/null 2>&1; git -C "$S36/f5" checkout -q main
s36_fc "$S36/f5" old; [[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS ("* ]] || S36_B="$S36_B [after the merge: $(s36_fwhy)]"
s36_verdict "0256 F5: a branch forked before a forge add is refused as not an instance, and passes once the trunk is merged into it" "$S36_B"
# R1 (C7, and row 101 of spec 0262). A FORGE ADD OF A VERSION ONLY ITS RECORD VOUCHES FOR, REFRESHED, THEN REMOVED: the
# refresh replaces the check, keeps and names the previous copy, and moves the record with the config, so once that
# copy is deleted the remove leaves no file of the add (the empty .claude/ that held the record is every forge
# remove's). The version the released list names, which keeps no copy, is driven in shard 39.
S36_B=""; s36_add "$S36/r1"
printf '# an older check\n' >> "$S36/r1/.claude/hooks/forge-check.sh"
jq '.plugin.version = "2.19.0"' "$S36/r1/.claude/sdd.json" > "$S36/r1.cfg" && mv "$S36/r1.cfg" "$S36/r1/.claude/sdd.json"
jq --arg c "$(git hash-object --no-filters -- "$S36/r1/.claude/hooks/forge-check.sh")" --arg s "$(git hash-object --no-filters -- "$S36/r1/.claude/sdd.json")" \
  '.plugin_version = "2.19.0" | .files[".claude/hooks/forge-check.sh"] = $c | .files[".claude/sdd.json"] = $s' "$S36/r1/.claude/stamp-record.json" > "$S36/r1.rec" \
  && mv "$S36/r1.rec" "$S36/r1/.claude/stamp-record.json"; s36_commit "$S36/r1" "an add of 2.19.0"
s36_refresh "$S36/r1" --apply; [[ "$S36_RC" -eq 0 && "$S36_OUT" == *".claude/hooks/forge-check.sh.setlist-backup is the previous copy this run kept, to compare and delete"* ]] || S36_B="$S36_B [refresh $(s36_why)]"
rm -f "$S36/r1/.claude/hooks/forge-check.sh.setlist-backup"; s36_commit "$S36/r1" refreshed
s36_unstamp "$S36/r1" --yes; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [remove $(s36_why)]"
S36_L="$(cd "$S36/r1" && find . -path ./.git -prune -o -type f -print | grep -v -E '^\./(src|tests|docs|README\.md)' | tr '\n' ' ')"
[[ -z "$S36_L" && ! -d "$S36/r1/.githooks" && "$S36_OUT" == *"Removed, unchanged since the stamp:"*".claude/sdd.json"* ]] || S36_B="$S36_B [left: $S36_L]"
s36_verdict "0256 C7 R1: a forge add of a version only its record vouches for keeps and names the previous check at the refresh, and then removed leaves nothing of the add and no config" "$S36_B"
# C9 item 2. A FORGE ADD WHOSE CONFIG LOST ITS KEY OR DOES NOT PARSE, carrying no more than the forge set, is removed
# in one run: the check, the library, the workflow and the record taken, the config left and named, and no line about
# a hooks path the add never set.
for S36_K in noprofile badjson; do
  S36_B=""; s36_add "$S36/c9-$S36_K"
  if [[ "$S36_K" == noprofile ]]; then jq 'del(.profile)' "$S36/c9-$S36_K/.claude/sdd.json" > "$S36/c9.t" && mv "$S36/c9.t" "$S36/c9-$S36_K/.claude/sdd.json"
  else printf '{"profile": "forge", "trunk": "main",\n' > "$S36/c9-$S36_K/.claude/sdd.json"; fi
  s36_commit "$S36/c9-$S36_K" "$S36_K"; s36_unstamp "$S36/c9-$S36_K" --yes
  [[ "$S36_RC" -eq 0 && ! -e "$S36/c9-$S36_K/.claude/hooks/forge-check.sh" && ! -e "$S36/c9-$S36_K/.githooks/setlist-hook-lib.sh" && ! -e "$S36/c9-$S36_K/.github/workflows/setlist-forge-check.yml" \
     && ! -e "$S36/c9-$S36_K/.claude/stamp-record.json" && "$S36_OUT" == *".claude/sdd.json"* && "$S36_OUT" != *"not the stamped"* ]] || S36_B="$(s36_why)"
  s36_verdict "0256 C9 item 2 ($S36_K): a forge add whose config lost its key or does not parse is removed in one run, the config named" "$S36_B"
done
# C9 item 3. A HOOK THE REPOSITORY OWNS: a pre-push of its own in .githooks, the hooks path pointed there after the add.
# The remove takes the add in one run and leaves that hook, named; a Setlist pre-push there refuses (case H-1).
S36_B=""; s36_add "$S36/c9own"; printf '#!/bin/sh\necho own checks\nexit 0\n' > "$S36/c9own/.githooks/pre-push"; chmod +x "$S36/c9own/.githooks/pre-push"
git -C "$S36/c9own" config core.hooksPath .githooks; s36_commit "$S36/c9own" own; s36_unstamp "$S36/c9own" --yes
[[ "$S36_RC" -eq 0 && -f "$S36/c9own/.githooks/pre-push" && ! -e "$S36/c9own/.claude/hooks/forge-check.sh" && ! -e "$S36/c9own/.githooks/setlist-hook-lib.sh" \
   && "$S36_OUT" == *"not written by the stamp:"*".githooks/pre-push"* ]] || S36_B="$(s36_why)"
s36_verdict "0256 C9 item 3: a forge add beside a pre-push of the repository, armed, is removed in one run and the hook is left, named" "$S36_B"
# C9 item 4. THE OWN LIST IS NEVER READ FROM THE SHELL: a full instance whose trunk audit was edited, refreshed with the
# list exported naming it, keeps the backup with the edit.
S36_B=""; s36_full "$S36/c9env"; printf '# my edit\n' >> "$S36/c9env/.claude/hooks/trunk-audit.sh"; s36_commit "$S36/c9env" edit
SETLIST_DELIVER_OWN=.claude/hooks/trunk-audit.sh s36_refresh "$S36/c9env" --apply
[[ "$S36_RC" -eq 0 && -f "$S36/c9env/.claude/hooks/trunk-audit.sh.setlist-backup" && "$(tail -n 1 "$S36/c9env/.claude/hooks/trunk-audit.sh.setlist-backup")" == "# my edit" \
   && "$S36_OUT" != *"as the stamp wrote them, so no backup is kept"* ]] || S36_B="$(s36_why)"
s36_verdict "0256 C9 item 4: SETLIST_DELIVER_OWN in the shell is not read; an edited trunk audit keeps its backup" "$S36_B"
# C11 B. THE HOOKS PATH AT .githooks WITH HOOKS OF THE REPOSITORY THERE, no pre-push: the add refuses, and its Next
# line, followed word for word (the hooks moved to a directory of their own, the path pointed at it), ends in the add.
S36_B=""; s36_seed "$S36/c11b"; mkdir -p "$S36/c11b/.githooks"; printf '#!/bin/sh\nexit 0\n' > "$S36/c11b/.githooks/pre-commit"; chmod +x "$S36/c11b/.githooks/pre-commit"
s36_commit "$S36/c11b" own; git -C "$S36/c11b" config core.hooksPath .githooks
s36_stamp "$S36/c11b" 'profile=forge\ntrunk=main\n'; S36_NX="$(grep '^Next: ' <<< "$S36_OUT")"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-CARRIES-MORE]"* && "$S36_NX" == *"move the hooks this repository keeps in .githooks to a directory of their own and point core.hooksPath at it"* ]] || S36_B="$S36_B [refusal $(s36_why)]"
git -C "$S36/c11b" mv .githooks .ownhooks; s36_commit "$S36/c11b" moved; git -C "$S36/c11b" config core.hooksPath .ownhooks
s36_stamp "$S36/c11b" 'profile=forge\ntrunk=main\n'
[[ "$S36_RC" -eq 0 && -f "$S36/c11b/.claude/hooks/forge-check.sh" && "$(git -C "$S36/c11b" config core.hooksPath)" == .ownhooks ]] || S36_B="$S36_B [after the route $(s36_why)]"
s36_verdict "0256 C11 B: a hooks path at .githooks holding hooks of the repository is refused, and the Next line followed ends in the add" "$S36_B"
# C14 item 1. THE WORKFLOW REMOVED WITH ITS DIRECTORIES (git rm), or with .github kept by another file: the refresh
# reports it missing and its apply delivers it, equal to the plugin's, at exit 0.
for S36_K in gone kept; do
  S36_B=""; s36_add "$S36/c14w-$S36_K"; git -C "$S36/c14w-$S36_K" rm -q .github/workflows/setlist-forge-check.yml
  [[ "$S36_K" == gone ]] || { printf 'x\n' > "$S36/c14w-$S36_K/.github/other.txt"; }
  s36_commit "$S36/c14w-$S36_K" "the workflow removed"
  s36_refresh "$S36/c14w-$S36_K" --apply
  [[ "$S36_RC" -eq 0 ]] && cmp -s "$ROOT/templates/root/.github/workflows/setlist-forge-check.yml" "$S36/c14w-$S36_K/.github/workflows/setlist-forge-check.yml" || S36_B="$(s36_why)"
  s36_verdict "0256 C14 item 1 ($S36_K): a forge add whose workflow was removed, its directory $S36_K, is refreshed with the workflow delivered at exit 0" "$S36_B"
done
# C14 item 2 (ruling C7, the profile arm). A KEPT FORGE RECORD UNDER A FULL CONFIG, the clone NOT armed, a Setlist
# pre-push and the trunk audit present: the remove refuses and takes nothing.
S36_B=""; s36_kept "$S36/c14k"; git -C "$S36/c14k" config --unset core.hooksPath; git -C "$S36/c14k" config --unset merge.ff
jq 'del(.profile)' "$S36/c14k/.claude/sdd.json" > "$S36/c14k.t" && mv "$S36/c14k.t" "$S36/c14k/.claude/sdd.json"; s36_commit "$S36/c14k" full
S36_S0="$(s36_snap "$S36/c14k")"; s36_unstamp "$S36/c14k" --yes
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-FORGE-RECORD-KEPT]"* && "$(s36_snap "$S36/c14k")" == "$S36_S0" ]] || S36_B="$(s36_why)"
s36_verdict "0256 C14 item 2: a kept forge record under a full config, unarmed, beside a Setlist pre-push and the trunk audit, is refused by the remove with nothing taken" "$S36_B"
fi; shard_region_end
# <<< SHARD-END forge-more-0256

# >>> SHARD-BEGIN forge-grow-0256 tier=slow cost=141
if shard_region forge-grow-0256; then
# THE GROW FROM THE FORGE CHECK ALONE, one step: a solo retrofit on a branch of the trunk over a forge add. The
# template is a forge-era repository built by the add itself: two direct commits, a bare remote, the add merged as
# pull request 1, three pull requests through the added check merged without a local hook. Each case works on its
# own copy. The cases are the prototype's, on these bytes, with a3 asserted as the named boundary.
S36G="$WORK/s36g"; mkdir -p "$S36G"
S36G_SOLO="${S36_ANS}mode=retrofit\nprofile=solo\n"
s36g_fmerge() { git -C "$1" checkout -q main && git -C "$1" -c core.hooksPath=/dev/null merge -q --no-ff "$2" -m "Merge pull request #$3 from $2" >/dev/null 2>&1; }
s36g_fpush() { git -C "$1" -c core.hooksPath=/dev/null push -q origin main >/dev/null 2>&1; }
s36g_tpl() {
  local w="$S36G/tpl/w" n f
  s36_git "$w" || return 1
  mkdir -p "$w/src" "$w/tests" "$w/docs"; printf 'x = 1\n' > "$w/src/app.py"; printf '# r\n' > "$w/README.md"; s36_commit "$w" src
  printf 't = 1\n' > "$w/tests/t.py"; s36_commit "$w" tests
  git init -q --bare "$S36G/tpl/remote.git"; git -C "$S36G/tpl/remote.git" symbolic-ref HEAD refs/heads/main
  git -C "$w" remote add origin "$S36G/tpl/remote.git"; s36g_fpush "$w"; git -C "$w" fetch -q origin; git -C "$w" remote set-head origin main >/dev/null 2>&1
  git -C "$w" checkout -q -b adopt main; s36_stamp "$w" 'profile=forge\ntrunk=main\n'; [[ "$S36_RC" -eq 0 ]] || return 1
  s36_commit "$w" "add the forge check"; s36g_fmerge "$w" adopt 1; s36g_fpush "$w"
  n=2; for f in feat2 feat3 feat4; do git -C "$w" checkout -q -b "$f" main
    case "$f" in feat2) printf 'y = 2\n' >> "$w/src/app.py" ;; feat3) printf 'u = 3\n' >> "$w/tests/t.py" ;; feat4) printf 'd\n' > "$w/docs/d.md" ;; esac
    s36_commit "$w" "$f"; s36g_fmerge "$w" "$f" "$n"; s36g_fpush "$w"; n=$((n + 1)); done
  git -C "$w" fetch -q origin
}
s36g_mk() { # s36g_mk <name> -> S36W, a fresh copy of the template with its own remote
  cp -Rp "$S36G/tpl" "$S36G/$1" && git -C "$S36G/$1/w" remote set-url origin "$S36G/$1/remote.git"; S36W="$S36G/$1/w"
}
s36g_grow() { s36_stamp "$S36W" "${1:-$S36G_SOLO}"; }
s36g_push() { S36_RC=0; S36_OUT="$(s36_env git -C "$S36W" push origin main 2>&1)" || S36_RC=$?; }
s36g_aud() { printf '%s\n' "$S36_OUT" | grep -m1 'audited' | sed 's/^.*audited/audited/'; }
s36g_code() { printf '%s\n' "$S36_OUT" | grep -m1 -oE '\[(ST|SLH|FC)-[A-Z0-9-]+\]'; }
s36g_lmerge() { git -C "$S36W" checkout -q main; S36_RC=0; S36_OUT="$(s36_env git -C "$S36W" merge --no-ff "$1" -m "Merge pull request #$2 from $1" 2>&1)" || S36_RC=$?; }
s36g_lcommit() { git -C "$S36W" add -A; S36_RC=0; S36_OUT="$(s36_env git -C "$S36W" commit -qm "$1" 2>&1)" || S36_RC=$?; }
s36g_audit() { S36_RC=0; S36_OUT="$(s36_env bash "$S36W/.claude/hooks/trunk-audit.sh" "$S36W" 2>&1)" || S36_RC=$?; }
s36g_jq() { jq -r "$1" "$S36W/$2" 2>/dev/null; }
s36g_set() { jq "$1" "$S36W/$2" > "$S36W/$2.s36" && mv "$S36W/$2.s36" "$S36W/$2"; }
if ! s36g_tpl; then
  bad "0256 E: the forge-era template" "the add or a merge failed: $(s36_why)"
else
# a. The scenario: grow on a branch, the pull request under forge, merged, two pushes and the bare audit clean.
s36g_mk a; git -C "$S36W" checkout -q -b grow main; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 0 && "$S36_OUT" == *"grew the forge check to the solo profile"* ]] || S36_B="grow $(s36_why);"
S36_GROWOUT="$S36_OUT"
S36_N="$(printf '%s\n' "$S36_OUT" | sed -n 's/^stamp.sh: recorded \([0-9]*\) files in .*/\1/p')"
[[ -n "$S36_N" && "$S36_GROWOUT" == *".claude/stamp-record.json names $S36_N files"* && "$S36_N" == "$(s36g_jq '.files | length' .claude/stamp-record.json)" ]] || S36_B="$S36_B one figure: stamp [$S36_N] record [$(s36g_jq '.files | length' .claude/stamp-record.json)];"
s36g_lcommit "grow to solo"; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B commit $(s36_why);"
s36_fc "$S36W" grow; [[ "$S36_RC" -eq 0 && "$S36_TOK" == "PASS (profile: forge; no spec question asked; no push gate named)" ]] || S36_B="$S36_B check $(s36_fwhy);"
s36g_lmerge grow 5; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B merge $(s36_why);"
s36g_push; [[ "$S36_RC" -eq 0 && "$(s36g_aud)" == "audited 1 commits on main: 1 clean"*", 0 violations" ]] || S36_B="$S36_B push1 $(s36_why);"
git -C "$S36W" checkout -q -b docs2 main; printf 'e\n' > "$S36W/docs/e.md"; s36g_lcommit "docs e"; s36g_lmerge docs2 6
s36g_push; [[ "$S36_RC" -eq 0 && "$(s36g_aud)" == "audited 2 commits on main: 2 clean"*", 0 violations" ]] || S36_B="$S36_B push2 $(s36_why);"
s36g_audit; [[ "$S36_RC" -eq 0 && "$(s36g_aud)" == *", 0 violations" ]] || S36_B="$S36_B bare audit $(s36_why);"
s36_verdict "0256 E a: the grow on a branch, its pull request PASS under forge, merged, two pushes and the bare audit with 0 violations, one record figure" "$S36_B"
S36G_GROWN="$S36G/a"
# a2. The grow merged by the forge, the armed clone fast-forwarded, then a push.
s36g_mk a2; git -C "$S36W" checkout -q -b grow main; s36g_grow; s36_commit "$S36W" grow; git -C "$S36W" -c core.hooksPath=/dev/null push -q origin grow 2>/dev/null
git clone -q "$S36G/a2/remote.git" "$S36G/a2/forge" 2>/dev/null; git -C "$S36G/a2/forge" -c core.hooksPath=/dev/null -c user.email=f@e.invalid -c user.name=f merge -q --no-ff origin/grow -m "Merge pull request #5 from grow" && s36g_fpush "$S36G/a2/forge"
git -C "$S36W" checkout -q main; git -C "$S36W" fetch -q origin; git -C "$S36W" merge -q --ff-only origin/main
printf 'f\n' > "$S36W/docs/f.md"; s36g_lcommit "docs f"; s36g_push; S36_B=""
[[ "$S36_RC" -eq 0 && "$(s36g_aud)" == *", 0 violations" ]] || S36_B="push $(s36_why)"
s36_verdict "0256 E a2: the grow merged by the forge, then a push from the armed clone, 0 violations" "$S36_B"
# a3, a3r. THE NAMED BOUNDARY: a pull request merged on the trunk after the grow branch is cut and before the grow
# merges is named at the first push; one commit setting audit.baseline to that merge clears it.
s36g_mk a3; git -C "$S36W" checkout -q -b grow main; s36g_grow; S36_GO="$S36_OUT"; s36_commit "$S36W" grow; git -C "$S36W" -c core.hooksPath=/dev/null push -q origin grow 2>/dev/null
S36_F="$S36G/a3/forge"; git clone -q "$S36G/a3/remote.git" "$S36_F" 2>/dev/null; git -C "$S36_F" config user.email f@e.invalid; git -C "$S36_F" config user.name f
git -C "$S36_F" checkout -q -b feat6 origin/main; printf 'z = 6\n' >> "$S36_F/src/app.py"; s36_commit "$S36_F" feat6; s36g_fmerge "$S36_F" feat6 6
git -C "$S36_F" -c core.hooksPath=/dev/null merge -q --no-ff origin/grow -m "Merge pull request #5 from grow" >/dev/null 2>&1; s36g_fpush "$S36_F"
git -C "$S36W" checkout -q main; git -C "$S36W" fetch -q origin; git -C "$S36W" merge -q --ff-only origin/main
printf 'g\n' > "$S36W/docs/g.md"; s36g_lcommit "docs g"; s36g_push; S36_B=""
[[ "$S36_RC" -ne 0 && "$S36_OUT" == *"SLH-UNSPECCED-MERGE"* && "$S36_GO" == *"Merge it before any other pull request"* ]] || S36_B="boundary not as named: $(s36_why)"
s36_verdict "0256 E a3: the boundary, a pull request merged between the grow cut and the grow merge, is named at the first push, and the grow report says to merge the grow first" "$S36_B"
S36_M6="$(git -C "$S36W" log --merges --format='%H %s' main | grep -m1 'pull request #6' | cut -d' ' -f1)"
s36g_set ".audit.baseline = \"$S36_M6\"" .claude/sdd.json; s36g_lcommit "chore: audit.baseline to merge 6"; S36_B=""
[[ "$S36_RC" -eq 0 ]] || S36_B="commit $(s36_why);"
s36g_push; [[ "$S36_RC" -eq 0 && "$(s36g_aud)" == *", 0 violations" ]] || S36_B="$S36_B push $(s36_why)"
s36_verdict "0256 E a3r: one commit setting audit.baseline to that merge clears it" "$S36_B"
# b. The merge keeps every key the forge config carried, and profile reads solo.
s36g_mk b; s36g_set '.gates = {push: "true"} | .scan_exclusions = ["docs/k.txt"] | .zz_unknown = {keep: [1,2]} | .plugin.extra = "x" | .scans = {emdash: true}' .claude/sdd.json; s36_commit "$S36W" edit
S36_FC="$(jq -c . "$S36W/.claude/sdd.json")"; git -C "$S36W" checkout -q -b grow main; s36g_grow; S36_B=""
jq -e -n --argjson f "$S36_FC" --slurpfile m "$S36W/.claude/sdd.json" '$m[0] as $m | $m.profile == "solo" and all($f | paths(type != "object"); . as $p | $p == ["profile"] or $p == ["plugin","version"] or ($m | getpath($p)) == ($f | getpath($p)))' >/dev/null 2>&1 \
  && [[ "$S36_RC" -eq 0 ]] || S36_B="$(s36_why) merged $(jq -c . "$S36W/.claude/sdd.json" 2>&1 | cut -c1-300)"
s36_verdict "0256 E b: the merged config keeps every key the forge config carried, profile solo" "$S36_B"
# c1 to c4. The baseline is the local trunk tip; a local trunk behind its remote and a branch without the tip refuse.
S36_B=""; [[ "$(jq -r .audit.baseline "$S36G_GROWN/w/.claude/sdd.json" 2>/dev/null)" == "$(git -C "$S36G/tpl/w" rev-parse main)" ]] || S36_B="baseline $(jq -r .audit.baseline "$S36G_GROWN/w/.claude/sdd.json" 2>&1)"
s36_verdict "0256 E c1: audit.baseline is the tip of refs/heads/main at the grow" "$S36_B"
s36g_mk c2; S36_F="$S36G/c2/forge"; git clone -q "$S36G/c2/remote.git" "$S36_F" 2>/dev/null; git -C "$S36_F" config user.email f@e.invalid; git -C "$S36_F" config user.name f
git -C "$S36_F" checkout -q -b feat7; printf 'q\n' > "$S36_F/docs/q.md"; s36_commit "$S36_F" feat7; s36g_fmerge "$S36_F" feat7 7; s36g_fpush "$S36_F"
git -C "$S36W" fetch -q origin; git -C "$S36W" checkout -q -b grow main; S36_S0="$(s36_snap "$S36W")"; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"is not contained in the local main"* && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$(s36_why)"
s36_verdict "0256 E c2: a local trunk behind origin/main refuses before any write" "$S36_B"
git -C "$S36W" checkout -q main; git -C "$S36W" merge -q --ff-only origin/main; git -C "$S36W" checkout -q -b grow2 main; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 0 && "$(s36g_jq .audit.baseline .claude/sdd.json)" == "$(git -C "$S36W" rev-parse origin/main)" ]] || S36_B="$(s36_why)"
s36_verdict "0256 E c3: brought up to the remote, a fresh grow branch grows and records the remote tip" "$S36_B"
s36g_mk c4; git -C "$S36W" checkout -q -b grow main~1; S36_S0="$(s36_snap "$S36W")"; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"does not contain the tip of main"* && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$(s36_why)"
s36_verdict "0256 E c4: a grow branch that does not contain the trunk tip refuses before any write" "$S36_B"
# d1, d2. One record names the forge files and the new ones; the remove takes both and nothing of the user.
S36W="$S36G_GROWN/w"; S36_B=""
for S36_P in .claude/hooks/forge-check.sh .github/workflows/setlist-forge-check.yml .githooks/setlist-hook-lib.sh .claude/sdd.json .githooks/pre-push .claude/hooks/trunk-audit.sh CLAUDE.md; do
  jq -e --arg f "$S36_P" '.files | has($f)' "$S36W/.claude/stamp-record.json" >/dev/null 2>&1 || S36_B="$S36_B [$S36_P not in the record]"
done
[[ "$(s36g_jq .mode .claude/stamp-record.json)" == retrofit ]] || S36_B="$S36_B mode $(s36g_jq .mode .claude/stamp-record.json)"
s36_verdict "0256 E d1: the record names the forge files and the files the grow wrote" "$S36_B"
cp -Rp "$S36G_GROWN" "$S36G/d2"; S36W="$S36G/d2/w"; s36_unstamp "$S36W" --yes; S36_B=""
S36_LEFT="$(cd "$S36W" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | tr '\n' ' ')"
[[ "$S36_RC" -eq 0 && "$S36_LEFT" != *forge-check* && "$S36_LEFT" != *setlist-hook-lib* && "$S36_LEFT" != *CLAUDE.md* && "$S36_LEFT" != *setlist-forge-check.yml* && "$S36_LEFT" == *src/app.py* && -z "$(s36_settings "$S36W")" ]] || S36_B="$(s36_why) left: $S36_LEFT"
s36_verdict "0256 E d2: the remove of a grown instance takes the forge files and the solo set, leaves the user files, and the two settings" "$S36_B"
# e. Every other kept config beside the forge record, and the full answer over a forge add: refused, nothing written.
S36_B=""
for S36_E in notprofile solo team fullanswer; do
  s36g_mk "e-$S36_E"; git -C "$S36W" checkout -q -b grow main
  case "$S36_E" in notprofile) jq -n '{trunk: "main"}' > "$S36W/.claude/sdd.json" ;; solo) s36g_set '.profile = "solo"' .claude/sdd.json ;; team) s36g_set '.profile = "team"' .claude/sdd.json ;; esac
  s36_commit "$S36W" "edit $S36_E"; S36_S0="$(s36_snap "$S36W")"
  if [[ "$S36_E" == fullanswer ]]; then s36g_grow "${S36_ANS}mode=retrofit\n"; else s36g_grow; fi
  [[ "$S36_RC" -eq 1 && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$S36_B [$S36_E $(s36_why)]"
done
s36_verdict "0256 E e: a solo answer over a kept config that does not record forge, and the full answer over a forge add, refuse before any write" "$S36_B"
# f. The retrofit around the grow: a missing role, a dirty tree, a foreign hooks path, and a fault in the finish.
s36g_mk f1; git -C "$S36W" checkout -q -b grow main; git -C "$S36W" rm -q -r tests; s36_commit "$S36W" "no tests"; S36_S0="$(s36_snap "$S36W")"; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 1 && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$(s36_why)"
s36_verdict "0256 E f1: a tests role that does not exist refuses before any write" "$S36_B"
s36g_mk f2; git -C "$S36W" checkout -q -b grow main; printf 'dirty\n' >> "$S36W/src/app.py"; printf 'u\n' > "$S36W/untracked.txt"; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 0 && "$(s36g_jq '.files | (has("src/app.py") or has("untracked.txt"))' .claude/stamp-record.json)" == false ]] || S36_B="$(s36_why)"
s36_verdict "0256 E f2: on a dirty tree the grow records none of the user files" "$S36_B"
s36g_mk f4; git -C "$S36W" config core.hooksPath .nothere; git -C "$S36W" checkout -q -b grow main; S36_S0="$(s36_snap "$S36W")"; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"ST-HOOKSPATH-FOREIGN"* && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$(s36_why)"
s36_verdict "0256 E f4: a foreign hooks path that does not exist refuses before any write" "$S36_B"
mkdir -p "$S36G/fakebin"; printf '#!/bin/bash\nfor a in "$@"; do case "$a" in *%s*) exit 1 ;; esac; done\nexec %q "$@"\n' "'all(\$o.files | keys[]'" "$(command -v jq)" > "$S36G/fakebin/jq"; chmod +x "$S36G/fakebin/jq"
s36g_mk f5; git -C "$S36W" checkout -q -b grow main; s36_stamp "$S36W" "$S36G_SOLO" PATH="$S36G/fakebin:$PATH"; S36_B=""
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-WRITE-FAILED] the grow could not"* && "$(s36g_jq .profile .claude/sdd.json)" == forge && "$(s36g_jq .mode .claude/stamp-record.json)" == forge && -z "$(s36_settings "$S36W")" ]] || S36_B="fault $(s36_why);"
# G14, the second face: the state the fault left is named by the refresh, nothing written; the grow run again beside
# the note of its run finishes it; with no note (an older release stopped it) the grow run again names it and writes
# nothing, and after git stash -u the grow finishes.
S36_S0="$(s36_snap "$S36W")"; [[ -f "$S36W/.claude/setlist-run.json" ]] || S36_B="$S36_B no note of the failed grow;"
cp -R "$S36W" "$S36W.nonote"; rm -f "$S36W.nonote/.claude/setlist-run.json"
s36_refresh "$S36W"; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"grow from the forge check that did not finish"* && "$S36_OUT" == *"git stash -u"* ]] || S36_B="$S36_B refresh $(s36_why);"
[[ "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$S36_B the refresh wrote;"
s36g_grow; [[ "$S36_RC" -eq 0 && "$(s36g_jq .profile .claude/sdd.json)" == solo && -n "$(s36_settings "$S36W")" && ! -e "$S36W/.claude/setlist-run.json" ]] || S36_B="$S36_B grow again beside the note $(s36_why);"
S36_SV="$S36W"; S36W="$S36W.nonote"; S36_S0="$(s36_snap "$S36W")"
s36g_grow; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"as a grow that did not finish leaves it"* && "$S36_OUT" == *"git stash -u"* ]] || S36_B="$S36_B grow again with no note $(s36_why);"
[[ "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$S36_B something written;"
git -C "$S36W" stash -q -u; s36g_grow; [[ "$S36_RC" -eq 0 && "$(s36g_jq .profile .claude/sdd.json)" == solo ]] || S36_B="$S36_B after stash $(s36_why)"
S36W="$S36_SV"
s36_verdict "0256 E f5 and G14: a fault in the finish leaves the forge files, the note of the run and nothing armed; the refresh names a grow that did not finish and writes nothing; the grow run again finishes it beside the note, and with no note names it, writes nothing, and finishes after git stash -u" "$S36_B"
# G14, the first face: with no forge record, the forge files present and equal are named in the new record.
s36g_mk g14; git -C "$S36W" rm -q .claude/stamp-record.json; s36_commit "$S36W" "no record"; git -C "$S36W" checkout -q -b grow main; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 0 ]] || S36_B="grow $(s36_why);"
for S36_P in .claude/hooks/forge-check.sh .github/workflows/setlist-forge-check.yml .githooks/setlist-hook-lib.sh; do
  jq -e --arg f "$S36_P" '.files | has($f)' "$S36W/.claude/stamp-record.json" >/dev/null 2>&1 || S36_B="$S36_B [$S36_P not in the record]"
done
s36_commit "$S36W" grow; s36_unstamp "$S36W" --yes
[[ ! -e "$S36W/.claude/hooks/forge-check.sh" && ! -e "$S36W/.github/workflows/setlist-forge-check.yml" ]] || S36_B="$S36_B remove left the forge files"
s36_verdict "0256 E G14: a grow with no forge record names the forge files present and equal in the new record, and the remove takes them" "$S36_B"
# g. The grow run again on the grown instance is the solo retrofit over a solo instance: nothing written.
cp -Rp "$S36G_GROWN" "$S36G/g"; S36W="$S36G/g/w"; git -C "$S36W" checkout -q -b grow3 main; S36_S0="$(s36_snap "$S36W")"; s36g_grow; S36_B=""
[[ "$S36_RC" -eq 0 && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$(s36_why) moved: $(diff <(printf '%s\n' "$S36_S0") <(s36_snap "$S36W") | tr '\n' ' ' | cut -c1-300)"
s36_verdict "0256 E g: the grow run again over the grown instance exits 0 and writes nothing" "$S36_B"
# h. Hostile shapes, each refused before any write.
S36_B=""
s36g_h() { # s36g_h <name> <code> : grow on a branch, refused by that code, nothing written
  git -C "$S36W" checkout -q -b grow main; S36_S0="$(s36_snap "$S36W")"; s36g_grow "${S36G_ANSX:-$S36G_SOLO}"
  [[ "$S36_RC" -eq 1 && "$(s36g_code)" == "[$2]" && "$(s36_snap "$S36W")" == "$S36_S0" ]] || S36_B="$S36_B [$1 $(s36g_code) $(s36_why)]"
}
s36g_mk h3; printf '{"trunk":"main","profile":"solo","profile":"forge"}\n' > "$S36W/.claude/sdd.json"; s36_commit "$S36W" twice; s36g_h h3 ST-GROW-FORGE
s36g_mk h4; s36g_set '.files["../outside.txt"] = "0000"' .claude/stamp-record.json; s36_commit "$S36W" rec; s36g_h h4 ST-GROW-FORGE
s36g_mk h5; s36g_set '.mode = "retrofit"' .claude/stamp-record.json; s36_commit "$S36W" rec; s36g_h h5 ST-GROW-FORGE
s36g_mk h6; s36g_set '.roles = {src: "../../outside", tests: "tests"}' .claude/sdd.json; s36_commit "$S36W" roles; s36g_h h6 ST-GROW-FORGE
s36g_mk h7; git -C "$S36W" branch -q other main; S36G_ANSX="${S36G_SOLO}trunk=other\n" s36g_h h7 ST-GROW-FORGE
s36g_mk h8; s36g_set '.audit = {baseline: "deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"}' .claude/sdd.json; s36_commit "$S36W" base; s36g_h h8 ST-GROW-FORGE
s36g_mk h1; mv "$S36W/.claude/sdd.json" "$S36G/h1/outside.json"; ln -s "$S36G/h1/outside.json" "$S36W/.claude/sdd.json"; s36_commit "$S36W" link
S36_O="$(cksum < "$S36G/h1/outside.json")"; s36g_h h1 ST-FORGE-RECORD-KEPT; [[ "$(cksum < "$S36G/h1/outside.json")" == "$S36_O" ]] || S36_B="$S36_B [h1 outside moved]"
s36g_mk hv; s36g_set '.plugin.version = "99.0.0"' .claude/sdd.json; s36g_set '.plugin_version = "99.0.0"' .claude/stamp-record.json; s36_commit "$S36W" newer
s36g_h hv ST-REFRESH-BACKWARDS
# C9 item 5. A recorded version that is not one: a string and a bare number each refuse before any write.
s36g_mk h10; s36g_set '.plugin.version = "v2.21.0"' .claude/sdd.json; s36_commit "$S36W" vv; s36g_h h10 ST-VERSION-UNREADABLE
s36g_mk h11; s36g_set '.plugin.version = 2.21' .claude/sdd.json; s36_commit "$S36W" vn; s36g_h h11 ST-VERSION-UNREADABLE
# C7 H2, and rows 76 and 77 of spec 0262. A FAULT BETWEEN THE TWO MOVES (a mv that refuses the config's): the record is
# put back, and the sentence says both files are as they were before the run.
s36g_mk h2; git -C "$S36W" checkout -q -b grow main; mkdir -p "$S36G/h2shim"
printf '#!/bin/bash\ncase "${@: -1}" in */.claude/sdd.json) exit 1 ;; esac\nexec /bin/mv "$@"\n' > "$S36G/h2shim/mv"; chmod +x "$S36G/h2shim/mv"
s36_stamp "$S36W" "$S36G_SOLO" PATH="$S36G/h2shim:$PATH"
[[ "$S36_RC" -eq 1 && "$S36_OUT" == *"could not move .claude/sdd.json into place"*".claude/sdd.json and .claude/stamp-record.json are as they were before this run"* \
   && "$(s36g_jq .mode .claude/stamp-record.json)" == forge && "$(s36g_jq .profile .claude/sdd.json)" == forge ]] || S36_B="$S36_B [h2 $(s36_why)]"
s36_verdict "0256 E h: a profile named twice, a record not the add's, a record of another mode, foreign roles, another trunk, a bad declared baseline, a linked config, (C7 H3) a newer recorded plugin and (C9) a version that is not one each refuse before any write, and (C7 H2) a fault between the two moves leaves the config and the record as they were and says so" "$S36_B"
# C8 N-H1. A FORGE CONFIG WITH gate_command AND NO gates BLOCK has a push gate; the grown config decides the same,
# its close and push tiers the command. Red: refused at each step. The control: a passing command passes at each.
for S36_GC in false true; do
  S36_B=""; s36g_mk "gc-$S36_GC"; git -C "$S36W" checkout -q main
  jq --arg c "$S36_GC" '.gate_command = $c | del(.gates)' "$S36W/.claude/sdd.json" > "$S36W/g.json" && mv "$S36W/g.json" "$S36W/.claude/sdd.json"
  s36_commit "$S36W" "the gate command"
  if [[ "$S36_GC" == false ]]; then S36_WANT=GATE-RED; else S36_WANT="PASS (profile: forge; no spec question asked; the push gate ran)"; fi
  git -C "$S36W" checkout -q -b d1 main; printf 'x\n' > "$S36W/docs/x.md"; s36_commit "$S36W" d1; s36_fc "$S36W" d1
  [[ "$S36_TOK" == "$S36_WANT" ]] || S36_B="$S36_B [docs before $(s36_fwhy)]"
  git -C "$S36W" checkout -q -b grow main; s36g_grow; [[ "$S36_RC" -eq 0 && "$S36_OUT" == *"had no gates block, so the grow wrote"* ]] || S36_B="$S36_B [grow $(s36_why)]"
  s36_commit "$S36W" grow; s36_fc "$S36W" grow; [[ "$S36_TOK" == "$S36_WANT" ]] || S36_B="$S36_B [grow pr $(s36_fwhy)]"
  [[ "$(s36g_jq '.gates.close + "|" + .gates.push + "|" + .gates.commit' .claude/sdd.json)" == "$S36_GC|$S36_GC|" ]] || S36_B="$S36_B [tiers $(jq -c .gates "$S36W/.claude/sdd.json")]"
  s36g_fmerge "$S36W" grow 5
  git -C "$S36W" checkout -q -b d2 main; printf 'y\n' > "$S36W/docs/y.md"; s36_commit "$S36W" d2; s36_fc "$S36W" d2
  if [[ "$S36_GC" == false ]]; then [[ "$S36_TOK" == GATE-RED ]] || S36_B="$S36_B [docs after $(s36_fwhy)]"
  else [[ "$S36_RC" -eq 0 && "$S36_TOK" == PASS* ]] || S36_B="$S36_B [docs after $(s36_fwhy)]"; fi
  s36_verdict "0256 C8 N-H1 (gate_command $S36_GC, no gates block): a docs pull request, the grow and its pull request, and a docs pull request under the grown base decide alike, the grown close and push tiers the command" "$S36_B"
done
# C12. A GATES BLOCK OF null, spelled once or as the last of two keys, is read as no block: the grow writes the block
# the gate_command is read as, and the check decides alike before and after.
for S36_K in null dup; do
  S36_B=""; s36g_mk "gn-$S36_K"; git -C "$S36W" checkout -q main
  if [[ "$S36_K" == null ]]; then jq '.gate_command = "false" | .gates = null' "$S36W/.claude/sdd.json" > "$S36W/g.json"
  else jq -c '.gate_command = "false" | del(.gates)' "$S36W/.claude/sdd.json" | sed 's/}$/,"gates":{"commit":"","close":"true","push":""},"gates":null}/' > "$S36W/g.json"; fi
  mv "$S36W/g.json" "$S36W/.claude/sdd.json"; s36_commit "$S36W" "gates $S36_K"
  git -C "$S36W" checkout -q -b d1 main; printf 'x\n' > "$S36W/docs/x.md"; s36_commit "$S36W" d1; s36_fc "$S36W" d1
  [[ "$S36_TOK" == GATE-RED ]] || S36_B="$S36_B [docs before $(s36_fwhy)]"
  git -C "$S36W" checkout -q -b grow main; s36g_grow; [[ "$S36_RC" -eq 0 && "$S36_OUT" == *"had no gates block, so the grow wrote"* ]] || S36_B="$S36_B [grow $(s36_why)]"
  [[ "$(s36g_jq '.gates.close + "|" + .gates.push' .claude/sdd.json)" == "false|false" ]] || S36_B="$S36_B [tiers $(jq -c .gates "$S36W/.claude/sdd.json")]"
  s36_commit "$S36W" grow; s36_fc "$S36W" grow; [[ "$S36_TOK" == GATE-RED ]] || S36_B="$S36_B [grow pr $(s36_fwhy)]"
  s36_verdict "0256 C12 (gates $S36_K): a gates block of null is read as no block; the grow exits 0 with close and push the gate_command, and the check refuses alike before and after" "$S36_B"
done
# The kept block: a forge config whose gates block names close alone grows with that block unchanged.
S36_B=""; s36g_mk gc-kept; git -C "$S36W" checkout -q main
jq '.gate_command = "false" | .gates = {commit: "", close: "true", push: ""}' "$S36W/.claude/sdd.json" > "$S36W/k.json" && mv "$S36W/k.json" "$S36W/.claude/sdd.json"; s36_commit "$S36W" kept
git -C "$S36W" checkout -q -b grow main; s36g_grow
[[ "$S36_RC" -eq 0 && "$S36_OUT" != *"had no gates block"* && "$(jq -c .gates "$S36W/.claude/sdd.json")" == '{"commit":"","close":"true","push":""}' ]] || S36_B="$(s36_why) [$(jq -c .gates "$S36W/.claude/sdd.json")]"
s36_verdict "0256 C8 N-H1 (kept): a gates block the forge config carries, close alone, is grown unchanged" "$S36_B"
# C11 A2, the placed prototype's f3, h2 and h9 (their directories pf3, ph2 and ph9, since this region's own h2 is the mv
# shim case). f3: a .husky hooks path with a readable hook is chained, grown and
# armed. h2: .claude/ a link to a directory outside is refused by the stamp's pre-flight, the outside untouched. h9: a
# forge config spelling every relaxable default grows to the config a plain solo retrofit writes, less audit and plugin.
S36_B=""; s36g_mk pf3; mkdir -p "$S36W/.husky"; printf '#!/bin/sh\nexit 0\n' > "$S36W/.husky/pre-commit"; chmod +x "$S36W/.husky/pre-commit"; s36_commit "$S36W" husky
git -C "$S36W" config core.hooksPath .husky; git -C "$S36W" checkout -q -b grow main; s36g_grow
[[ "$S36_RC" -eq 0 && -n "$(s36g_jq '.hooks_chain // empty' .claude/sdd.json)" && "$(git -C "$S36W" config core.hooksPath)" == .githooks ]] || S36_B="$S36_B [f3 $(s36_why)]"
s36g_mk ph2; mkdir -p "$S36G/ph2out"; mv "$S36W/.claude" "$S36G/ph2out/claude"; ln -s "$S36G/ph2out/claude" "$S36W/.claude"; s36_commit "$S36W" link
S36_O="$(cd "$S36G/ph2out" && find . -type f -print | LC_ALL=C sort | xargs cksum)"; s36g_h h2 ST-PREFLIGHT-REFUSED
[[ "$(cd "$S36G/ph2out" && find . -type f -print | LC_ALL=C sort | xargs cksum)" == "$S36_O" ]] || S36_B="$S36_B [h2 outside moved]"
s36g_mk ph9; git -C "$S36W" checkout -q main
jq '.attestation = {required: false} | .gates = {commit: "", close: "", push: ""} | .scans = {emdash: false}' "$S36W/.claude/sdd.json" > "$S36W/r.json" && mv "$S36W/r.json" "$S36W/.claude/sdd.json"; s36_commit "$S36W" relaxed
git -C "$S36W" checkout -q -b grow main; s36g_grow; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [h9 grow $(s36_why)]"
s36_seed "$S36G/ph9plain"; mkdir -p "$S36G/ph9plain/tests"; printf 't = 1\n' > "$S36G/ph9plain/tests/t.py"; s36_commit "$S36G/ph9plain" tests
s36_stamp "$S36G/ph9plain" "${S36G_SOLO}trunk=main\n"; [[ "$S36_RC" -eq 0 ]] || S36_B="$S36_B [h9 plain $(s36_why)]"
S36_G="$(jq -S 'del(.audit, .plugin)' "$S36W/.claude/sdd.json")"; S36_P="$(jq -S 'del(.audit, .plugin)' "$S36G/ph9plain/.claude/sdd.json")"
[[ -n "$S36_G" && "$S36_G" == "$S36_P" ]] || S36_B="$S36_B [h9 configs differ: $(diff <(printf '%s\n' "$S36_P") <(printf '%s\n' "$S36_G") | tr '\n' ' ' | cut -c1-300)]"
s36_verdict "0256 C11 A2: the prototype's f3 (a .husky hooks path chained and armed), h2 (.claude/ a link outside, refused) and h9 (every relaxable default grows to a plain solo config)" "$S36_B"
# C11 A3 (criterion 33). A SOLO INSTANCE WHOSE KEY READS FORGE is refused by the refresh; with the key back at solo
# the refresh runs, and no ownership file comes with it.
S36_B=""; s36_full "$S36G/a3s" 'profile=solo\n'; jq '.profile = "forge"' "$S36G/a3s/.claude/sdd.json" > "$S36G/a3s.t" && mv "$S36G/a3s.t" "$S36G/a3s/.claude/sdd.json"; s36_commit "$S36G/a3s" forge
s36_refresh "$S36G/a3s"; [[ "$S36_RC" -eq 1 && "$S36_OUT" == *"[ST-PROFILE-FORGE-OVER-SET]"* ]] || S36_B="[forge: $(s36_why)]"
jq '.profile = "solo"' "$S36G/a3s/.claude/sdd.json" > "$S36G/a3s.t" && mv "$S36G/a3s.t" "$S36G/a3s/.claude/sdd.json"; s36_commit "$S36G/a3s" solo
s36_refresh "$S36G/a3s" --apply; [[ "$S36_RC" -eq 0 && ! -e "$S36G/a3s/.github/CODEOWNERS" ]] || S36_B="$S36_B [solo again: $(s36_why)]"
s36_verdict "0256 C11 A3: a solo instance whose key reads forge is refused by the refresh, and with the key back at solo is refreshed with no ownership file" "$S36_B"
fi
fi; shard_region_end
# <<< SHARD-END forge-grow-0256
