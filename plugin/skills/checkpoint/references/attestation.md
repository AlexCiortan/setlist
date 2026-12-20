# Signing the approval, when the project declares one

Read by `/setlist:checkpoint` where `.claude/sdd.json` carries an `attestation` block:
before the ACTIVE flip, before a return from REVISED, after `SLH-ATTEST-STALE`, and
before an `Owns:` append under declared attestation custody. The edition's Part 6 is the
authority; on any conflict it wins.

If `.claude/sdd.json` carries `"attestation": {"required": true}`, the same
ACTIVE flip also writes and SIGNS an approval attestation, in the same commit:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/spec-attest.sh" specs/NNNN-slug.md
```

That writes `specs/attest/NNNN.json` and `specs/attest/NNNN.sig`. Stage both
with the Status change and the `Spec-hash:` field; the git hooks refuse a build
commit whose ACTIVE spec has no valid attestation over its current bytes.

Under `forge` custody the same command writes the document
and SIGNS NOTHING, and says so: there is no key. The approval is that flip
landing on the protected trunk through a pull request with a required review,
verified by the stamped forge check; a document introduced on a branch and
never landed through review is refused at the check (`FC-FLIP-NOT-ON-TRUNK`).
Locally the hooks defer to the check by name while it is in the tree
(`SLH-ATTEST-DEFERRED`, an allow) and refuse as unverifiable when it is not.
So the flip goes to the trunk through the pull request BEFORE the build starts
on the branch, and the close's re-attestation is verified at the check again.

This step belongs to a session where a HUMAN IS PRESENT, and that is the whole
of what it is for. A signature proves only that a key was used; whether a
person decided is a separate fact. If a headless run can reach the signing
key it can produce this
document over a spec edited after approval, and every check will pass while
proving only that the run had the key. So: sign at the moment of approval, in an
interactive session, and never as a step in an automated build.

Never re-sign to clear a refusal. `SLH-ATTEST-STALE` means the spec changed
after it was approved, which is the thing the mechanism exists to make visible.
The route back is the lifecycle: REVISED with Planner sign-off, then ACTIVE
again, and the new attestation is written on that return like the hash is.
While a spec is REVISED, `pre-commit` and `pre-push` refuse content under the
role paths (`SLH-ATTEST-REVISED`), whichever spec the work is for: commit the
revision on its own, and the feature code after the return to ACTIVE. Work
committed before the revision is pushed ahead of it, and the revision after.

If the project declares no attestation block, none of this applies and nothing
changes: undeclared means off, and off behaves exactly as it always has.

If the script exits 3 (no sha256 tool on this machine), say so and leave the
field blank rather than inventing a value; the hook will report the check as
UNVERIFIED, which is the truthful state.

## `Owns:` appends under attestation custody

Under declared attestation custody an `Owns:` append drifts the hash; that is the
mechanism working, and the re-attestation happens at your next invocation, where the
human already is.
