# Shard 30: the first day (spec 0236). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE FIRST DAY (spec 0236). Observe mode's last line names the command that adopts and the refusal
# index (row 41), and the checkpoint names the issue form after the instance's first close, reading
# the address from the manifest and writing none into the skill (row 42).
# =============================================================================

# >>> SHARD-BEGIN first-day-0236 tier=push cost=1
if shard_region first-day-0236; then
S30="$WORK/s30"; mkdir -p "$S30/repo/src"
# (a) OBSERVE READS AND WRITES NOTHING: exit 0 on a completed read, the last line names the command that adopts, and
# the repository, its index and its configuration are as they were.
git -C "$S30/repo" init -q && git -C "$S30/repo" symbolic-ref HEAD refs/heads/main \
  && git -C "$S30/repo" config user.email s30@example.invalid && git -C "$S30/repo" config user.name S30 \
  && git -C "$S30/repo" config commit.gpgsign false
echo one > "$S30/repo/src/a"; git -C "$S30/repo" add -A && git -C "$S30/repo" -c core.hooksPath=/dev/null commit -qm root
echo two > "$S30/repo/src/a"; git -C "$S30/repo" -c core.hooksPath=/dev/null commit -qam second
s30_all() { ( cd "$S30/repo" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done ); } # s30_all: every file, .git included
S30_WAS="$(s30_all)"
bash "$ROOT/scripts/refresh-instance.sh" --observe --role src "$S30/repo" > "$S30/obs.out" 2>&1; S30_RC=$?
S30_TAIL="$(tail -n 1 "$S30/obs.out")"; S30_IS="$(s30_all)"
if [[ "$S30_RC" -eq 0 && "$S30_TAIL" == *"/setlist-sdd:retrofit"* && "$S30_IS" == "$S30_WAS" ]]; then
  ok "0236 observe: a completed read exits 0, names /setlist-sdd:retrofit last, and leaves every file of the repository as it was"
else bad "0236 observe: a completed read exits 0, names /setlist-sdd:retrofit last, and leaves every file of the repository as it was" "rc=$S30_RC last: $(printf '%s' "$S30_TAIL" | cut -c1-200) moved: $(diff <(printf '%s\n' "$S30_WAS") <(printf '%s\n' "$S30_IS") | head -3 | tr '\n' '|')"; fi
# (b) THE FIRST-CLOSE POINTER (row 42, ruled Q5): the checkpoint names the form by its title and reads
# the address from the manifest (supportUrl); no skill carries a network address.
S30_CP="$ROOT/skills/checkpoint/SKILL.md"
S30_HTTP="$(grep -rl 'http' "$ROOT/skills" 2>/dev/null | tr '\n' ' ')"
if grep -q 'A refusal I did not expect' "$S30_CP" && grep -q 'supportUrl' "$S30_CP" && grep -q 'First close done' "$S30_CP" && [[ -z "$S30_HTTP" ]]; then
  ok "0236 first close: the checkpoint names the form and reads supportUrl from the manifest, and no skill carries an address"
else bad "0236 first close: the checkpoint names the form and reads supportUrl from the manifest, and no skill carries an address" "form $(grep -c 'A refusal I did not expect' "$S30_CP"), supportUrl $(grep -c supportUrl "$S30_CP"), http in [$S30_HTTP]"; fi
fi; shard_region_end
# <<< SHARD-END first-day-0236

# THE HANDLE AT THE FLIP. The checkpoint reads identity.user_email; where none is declared it asks,
# offering no value, and never reads git's address. It does not write the config itself: it names the
# hand edit. An unattended flip with no handle parks with a line naming the one edit that ends it.
# >>> SHARD-BEGIN handle-flip-0254 tier=push cost=3
if shard_region handle-flip-0254; then
HF_CP="$ROOT/skills/checkpoint/SKILL.md"
HF_TXT="$(tr '\n' ' ' < "$HF_CP" | tr -s ' ')"
HF_PARK='`Driver handle not declared, so this flip is parked. Next: add "identity": {"user_email": "<your handle>"} to .claude/sdd.json, then run the flip again.`'
HF_BAD=""
! grep -qF 'user.email' "$HF_CP" || HF_BAD="$HF_BAD [reads or offers git's user.email]"
[[ "$HF_TXT" == *'ask the human for the handle, offering no value, and write only what you are told'* ]] || HF_BAD="$HF_BAD [asks offering no value]"
[[ "$HF_TXT" == *'Do not record it in `.claude/sdd.json` yourself: name the hand edit'* ]] || HF_BAD="$HF_BAD [names the hand edit]"
grep -qxF "$HF_PARK" "$HF_CP" || HF_BAD="$HF_BAD [the park line, on a line of its own]"
HF_UP="$(tr '\n' ' ' < "$ROOT/skills/upgrade/references/deltas.md" | tr -s ' ')"
[[ "$HF_UP" == *'When `identity.user_email` is absent, ask for the Driver handle, offering no value'* ]] || HF_BAD="$HF_BAD [the upgrade asks for the handle when the key is absent]"
if [[ -z "$HF_BAD" ]]; then
  ok "0254 handle b: the checkpoint asks for an undeclared handle offering no value, names the hand edit, and parks an unattended flip with the one edit that ends it; the upgrade asks for it when the key is absent"
else bad "0254 handle b: the checkpoint asks for an undeclared handle offering no value, names the hand edit, and parks an unattended flip with the one edit that ends it" "$HF_BAD"; fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 29 does
# <<< SHARD-END handle-flip-0254

# A NEW USER'S FIRST DAY, END TO END. The real stamp and the real git hooks: commit, push, open a spec, build it, close it,
# merge it, push again, and every step goes through. The one step that must not is the merge before the close: it is
# what a run with no hooks at all would let pass.
# >>> SHARD-BEGIN new-user-path tier=fast cost=10
if shard_region new-user-path; then
NU="$WORK/new-user"; NU_I="$NU/inst"; mkdir -p "$NU/home" "$NU_I"
printf '[user]\n\tname = New User\n\temail = new@example.invalid\n[commit]\n\tgpgsign = false\n' > "$NU/home/.gitconfig"
nu() { env -u GIT_CONFIG_GLOBAL -u GIT_CONFIG_PARAMETERS -u GIT_CONFIG_COUNT -u XDG_CONFIG_HOME -u SETLIST_SKIP_HOOKS -u SETLIST_SKIP_TRUNK_AUDIT \
  -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$NU/home" GIT_CONFIG_NOSYSTEM=1 "$@"; } # nu <cmd...>: under the new user's own home
nu_step() { # nu_step <what> <cmd...>: one step of the day, which must go through -> NU_BAD
  local w="$1" o; shift; [[ -z "$NU_BAD" ]] || return 0; o="$(nu "$@" 2>&1 </dev/null)" || NU_BAD="$w: $(printf '%s' "$o" | tr '\n' '|' | cut -c1-300)"
}
nu_put() { # nu_put <file> <awk or jq program> [jq]: the file rewritten by the program, which must change it
  if [[ "${3:-}" == jq ]]; then jq "$2" "$1" > "$NU/new"; else awk "$2" "$1" > "$NU/new"; fi
  ! cmp -s "$1" "$NU/new" || NU_BAD="${NU_BAD:-the edit of ${1##*/} changed nothing}"; cat "$NU/new" > "$1"
}
nu_say() { if [[ -z "$NU_BAD" ]]; then ok "$1"; else bad "$1" "$NU_BAD"; fi; } # nu_say <case>
NU_BAD=""; nu git init -q --bare "$NU/remote.git"; nu git -C "$NU_I" init -q; nu git -C "$NU_I" symbolic-ref HEAD refs/heads/main; nu git -C "$NU_I" remote add origin "$NU/remote.git"
printf 'project_name=tallykeeper\nstack=POSIX shell\nworking_mode=review only\nui=no\nopusplan_verified=yes\ndesign_surface=no\n' > "$NU/answers"
nu_step "the stamp" bash "$ROOT/scripts/stamp.sh" "$NU/answers" "$NU_I"
mkdir -p "$NU_I/tests" "$NU_I/src" "$NU_I/specs"; printf '[ ! -f src/double.sh ] || [ "$(sh src/double.sh 4)" = 8 ]\n' > "$NU_I/tests/run.sh"
nu_put "$NU_I/.claude/sdd.json" '.gate_command = "sh tests/run.sh"' jq
nu git -C "$NU_I" add -A; nu_step "the first commit" git -C "$NU_I" commit -qm "Stamp the instance"; nu_step "the first push" git -C "$NU_I" push -q -u origin main
nu_say "new user a: a fresh stamp, its first commit and its first push go through"
nu git -C "$NU_I" checkout -q -b spec/0001-doubling
cat > "$NU_I/specs/0001-doubling.md" <<'NUSPEC'
# Spec 0001 - doubling

Status: ACTIVE
Depends on: none
Owner docs: none
Strictness: review-only: strict and exhaustive
QA binding: CLI run
Design contract: none (functional)

## Goal
Add a doubling helper.

## Scope
One function.

### Out of scope for this spec
- Any other arithmetic.

## Acceptance criteria
- [ ] `sh src/double.sh 4` prints 8.

## Gates
- [ ] FULL test suite passes (not just this spec's tests)

## Notes for the implementer
Keep it POSIX.
NUSPEC
nu_put "$NU_I/specs/STATUS.md" '{ sub(/^- Active spec: none/, "- Active spec: 0001-doubling"); print } /^\| Spec \| Title/ { t = 1 } t && /^\|---/ { print "| 0001 | doubling | ACTIVE | opened |"; t = 0 }'
nu_put "$NU_I/.claude/status.json" '.specs["0001"] = {"status": "active"}' jq
nu git -C "$NU_I" add -A; nu_step "opening the spec" git -C "$NU_I" commit -qm "Open spec 0001: doubling"
printf 'echo $(( $1 * 2 ))\n' > "$NU_I/src/double.sh"; nu git -C "$NU_I" add -A; nu_step "the build" git -C "$NU_I" commit -qm "Build spec 0001: doubling"
nu_say "new user b: a spec is opened and built on its branch"
NU_WAS="$NU_BAD"; nu git -C "$NU_I" checkout -q main; NU_H="$(nu git -C "$NU_I" rev-parse HEAD)"
NU_O="$(nu git -C "$NU_I" merge --no-ff -q -m "Merge spec/0001-doubling" spec/0001-doubling 2>&1 </dev/null)"; NU_RC=$?
if [[ -z "$NU_WAS" && "$NU_RC" -ne 0 && "$NU_O" == *"[SLH-"* && "$(nu git -C "$NU_I" rev-parse HEAD)" == "$NU_H" ]]; then
  ok "new user c: the merge before the close is refused by a coded refusal, main where it was"
else bad "new user c: the merge before the close is refused by a coded refusal, main where it was" "rc $NU_RC ${NU_WAS:+after $NU_WAS }$(printf '%s' "$NU_O" | tr '\n' '|' | cut -c1-240)"; fi
nu git -C "$NU_I" merge --abort >/dev/null 2>&1; nu git -C "$NU_I" reset -q --hard "$NU_H"; nu git -C "$NU_I" checkout -q spec/0001-doubling
cat >> "$NU_I/specs/0001-doubling.md" <<'NUCLOSE'

## Closing report (completed at close; checkpoint gates on this section)
- What was built: a doubling helper and its test.
- Deviations from the spec (and whether each was ratified): none.
- Open verifications parked: none
- Verification environment: container-verified
- Test counts (before -> after): 0 -> 1
- QA Pass 1 verdicts:

  ```qa-pass-1
  1: PASS
  ```
- QA Pass 1 report (pasted verbatim):

  | Criterion | Verdict | Evidence |
  |---|---|---|
  | 1. `sh src/double.sh 4` prints 8 | PASS | ran it, printed 8 |

- Close review:

  ```close-review
  round 1: PASS
  1: PASS
  ```

- QA Pass 2: confirmed by developer on 2026-08-02; spot-checked criterion: 1
- Open mandatory criterion: none
- Migrations: none
- Design QA: n/a (functional)
- Architecture diagram: no impact
- Follow-ups filed: none
NUCLOSE
nu_put "$NU_I/specs/0001-doubling.md" '{ sub(/^Status: ACTIVE$/, "Status: CLOSED"); print }'
nu_put "$NU_I/specs/STATUS.md" '{ sub(/^- Active spec: 0001-doubling/, "- Active spec: none"); sub(/doubling \| ACTIVE \| opened/, "doubling | CLOSED | closed"); print }'
nu_put "$NU_I/.claude/status.json" '.specs["0001"] = {"status": "closed", "qa_pass_1": "ok", "diagram": "no-impact"}' jq
nu git -C "$NU_I" add -A; nu_step "the close" git -C "$NU_I" commit -qm "Close spec 0001: doubling"; nu git -C "$NU_I" checkout -q main
nu_step "the merge of the closed spec" git -C "$NU_I" merge --no-ff -q -m "Merge spec/0001-doubling" spec/0001-doubling; nu_step "the second push" git -C "$NU_I" push -q origin main
[[ -n "$NU_BAD" || "$(nu git --git-dir="$NU/remote.git" rev-parse main)" == "$(nu git -C "$NU_I" rev-parse HEAD)" ]] || NU_BAD="the remote does not hold the merge"
nu_say "new user d: the close, its merge and the second push go through, and the remote holds the merge"
fi; shard_region_end
# <<< SHARD-END new-user-path
