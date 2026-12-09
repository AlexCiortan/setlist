# A system of repositories: walk the bootstrap plan

Read on demand from `/setlist:new` (its SKILL.md names when).

Part 8 Step 3 defines the plan. Write
`system.md` first, with its `## Bootstrap plan`: one numbered step per
repository, each with its directory, role paths, gate command and
`system_spec`. The system repository is not stamped as an instance unless the
user asks for it; say so where its role paths would otherwise be proposed. A
default you take while writing is still a register line: show it with its id
and its question, and get the answer, before you write it. Check each contract
file you wrote against its own format (an OpenAPI linter, a JSON Schema
validator, at the least a parse) and fix what fails before the first stamp.
Then, step by step:
write that repository's answers file, run the stamp with that directory as the
target and print its exit code on a line of its own (`bash ... stamp.sh
<answers> <dir>; echo "stamp exit $?"`), write its phase 2 (section 5)
and its spec 0001 with the `Cites:` line, and report one progress line
(`plan step 2 of 3, api: stamped (exit 0), phase 2 written, spec 0001 cites
../shop-system/system.md`). This session writes each repository's phase 2 itself, one after
another, never as a fork: a fork spends this session's model on a copy of its context
(golden rule 13). A stamp exit other than 0, or a step you cannot
write, stops the plan there: name the step and the stamp's message, list the
steps left, and wait for the user. Mark each step done in `system.md` as it
lands, the system repository's own commit included.

Where the repository split named two or more repositories, write the system
spec first: `system.md` in the system repository, with the bootstrap
plan (section 4), `contracts/` and the system's founding ADRs. Then each
repository's phase 2 follows in the plan's order, and its spec 0001 carries a
`Cites:` line naming `system.md`.
