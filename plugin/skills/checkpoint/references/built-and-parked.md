# BUILT and PARKED transitions

Both are recorded in STATUS.md in the same commit as the state change.

Refuse to write a PARKED row without both its reason AND its revisit trigger.

Resuming a PARKED spec re-validates the branch against the trunk as it exists
NOW, before it may continue toward close. Rebase it, or re-run the gate
command against it and say so.

When closing anything, remember that a PARKED spec's work is NOT on the trunk.
Do not describe it as done in STATUS.md's current state, and name it in the
exclusions of any release cut.
