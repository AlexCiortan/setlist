# Shard 30: the first day (spec 0236). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE FIRST DAY (spec 0236). Observe mode's last line names the command that adopts and the refusal
# index (row 41), and the checkpoint names the issue form after the instance's first close, reading
# the address from the manifest and writing none into the skill (row 42).
# =============================================================================

# >>> SHARD-BEGIN first-day-0236 cost=1
if shard_region first-day-0236; then
S30="$WORK/s30"; mkdir -p "$S30/repo/src"
# (a) OBSERVE'S LAST LINE (row 41, ruled Q4): the exact sentence, last, on a completed read.
S30_LAST='This is a report: nothing above was refused, and exit 0 says the read completed. To adopt, run /setlist:retrofit here: it installs the hooks that would refuse these. Each code is listed in the refusal index, Appendix D of setlist-operations.md in the Setlist plugin.'
git -C "$S30/repo" init -q && git -C "$S30/repo" symbolic-ref HEAD refs/heads/main \
  && git -C "$S30/repo" config user.email s30@example.invalid && git -C "$S30/repo" config user.name S30 \
  && git -C "$S30/repo" config commit.gpgsign false
echo one > "$S30/repo/src/a"; git -C "$S30/repo" add -A && git -C "$S30/repo" -c core.hooksPath=/dev/null commit -qm root
echo two > "$S30/repo/src/a"; git -C "$S30/repo" -c core.hooksPath=/dev/null commit -qam second
bash "$ROOT/scripts/refresh-instance.sh" --observe --role src "$S30/repo" > "$S30/obs.out" 2>&1; S30_RC=$?
S30_TAIL="$(tail -n 1 "$S30/obs.out")"
if [[ "$S30_RC" -eq 0 && "$S30_TAIL" == "$S30_LAST" ]]; then
  ok "0236 observe last line: a completed read ends by naming /setlist:retrofit and the refusal index, Appendix D"
else bad "0236 observe last line: a completed read ends by naming /setlist:retrofit and the refusal index, Appendix D" "rc=$S30_RC last: $(printf '%s' "$S30_TAIL" | cut -c1-200)"; fi
# (b) THE FIRST-CLOSE POINTER (row 42, ruled Q5): the checkpoint names the form by its title and reads
# the address from the manifest (supportUrl); no skill carries a network address.
S30_CP="$ROOT/skills/checkpoint/SKILL.md"
S30_HTTP="$(grep -rl 'http' "$ROOT/skills" 2>/dev/null | tr '\n' ' ')"
if grep -q 'A refusal I did not expect' "$S30_CP" && grep -q 'supportUrl' "$S30_CP" && grep -q 'First close done' "$S30_CP" && [[ -z "$S30_HTTP" ]]; then
  ok "0236 first close: the checkpoint names the form and reads supportUrl from the manifest, and no skill carries an address"
else bad "0236 first close: the checkpoint names the form and reads supportUrl from the manifest, and no skill carries an address" "form $(grep -c 'A refusal I did not expect' "$S30_CP"), supportUrl $(grep -c supportUrl "$S30_CP"), http in [$S30_HTTP]"; fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 29 does
# <<< SHARD-END first-day-0236
