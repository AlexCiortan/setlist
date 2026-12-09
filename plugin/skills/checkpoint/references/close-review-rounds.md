# The close review after a failing round 1

Read on demand from `/setlist:checkpoint` (its SKILL.md names when).

4. **Round 1 reads FAIL, or carries findings at MAJOR or above:** the block
   alone holds them: round 1's lines are in the `close-review` block, one line
   per finding as the block writes them, and its report sits below the block in
   a four-backtick fence. Fix them in commits; re-run the gate command; run the
   agent again as round 2 on the new diff, rewritten to
   `.git/setlist-close-review.diff` the same way; add its round to the SAME
   block beneath round 1, and its report in a second four-backtick fence below
   the first. No new heading is written, and nothing is written above the
   Closing report heading: the signed range is the approved spec, and an edit
   there drifts the hash (with attestation on, the next commit is refused
   `SLH-ATTEST-STALE`).
5. **Round 2 still reads FAIL: stop, and put the findings in front of the
   human.** There is no third round under any label. The human decides: merge
   past them, recorded as the block's last line
   `verdict: ACCEPTED-BY-HUMAN F2 F3` (every round-2 finding at MAJOR or
   above named, nothing round 2 does not carry), or revise the spec, or park
   it. Write that line only on the human's word, never on your own.
