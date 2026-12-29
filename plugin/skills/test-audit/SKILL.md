---
name: test-audit
description: Reads the tests a project already has against the edition's test discipline and writes one numbered spec proposing what stays, merges, is replaced or goes. Changes no test itself.
disable-model-invocation: true
argument-hint: "[a file or directory, to audit one part of the suite]"
---

You read the tests this project already has, hold each against the edition's
test discipline, and write ONE numbered spec that proposes what stays, merges,
is replaced or goes. You may write this and nothing else: the spec file; and,
through `/setlist-sdd:checkpoint`, which cuts it, the spec's row in
`specs/STATUS.md`, its entry in `.claude/status.json` where that file exists,
the commit that carries them, and the journal line checkpoint owes for a
delegated run. You never edit, skip, move or delete a test, a fixture, a source
file or `.claude/sdd.json`. A test moves later, when the spec is approved and a
Builder builds it.

The discipline is in Part 5 of the edition
(`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 5 --section 'The test discipline'`) and in
Appendix B (`part.sh appendix-b`, "One assertion per defect"). On any conflict
the edition wins. Nothing waits on an audit: no hook or gate reads it. The
upgrade and `/setlist-sdd:validate` look for its header line and only report.

Run this in a Builder session, since it runs the suite. Judging a test is
deciding: it is not handed to the delegated tier.

Where `.claude/sdd.json` records `"profile": "forge"`, this repository keeps no
specs, so there is nowhere to write one: say so and stop, before anything below.

## Declining, or nothing to do

Declining is an answer too, and it ends the notice the refresh prints. It needs
no green suite and no inventory: run no test and read none. Write the spec of
step 5 with the header line, an empty table and no criteria, its Status PARKED,
and in its row the person's reason and a revisit trigger. Then cut it as step 5
says, on the trunk.

Write the same PARKED record, with that as its reason, in two more cases: no
file the inventory of the whole repository lists holds a test case, whatever its
count (a new instance lists `tests/.gitkeep`), and the person confirms that the
project has no test, or only tests inside source files (step 2); or tests were
read and no row is a replace, a merge or a remove (its table then holds them).

It has two costs, and you say both: every release cut names the row among the
work it leaves out, and there is no branch to resume, so taking it up again is a
new audit.

## 1. The trunk, and a clean tree

`git branch --show-current` must name the `trunk` that `.claude/sdd.json`
records: a spec is cut there, and on a branch the audit would go unseen.
Elsewhere, name both and stop.

`git status --short --untracked-files=all` must print nothing. The inventory
reads the last commit and the test command runs in the tree, so on a tree with
changes the two describe different suites. Name what it printed and stop.

## 2. The inventory

From the top of the repository, with the path the person gave, or none:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/test-map.sh" --inventory [<path>]
```

It lists each file the close would read as a test, by the same rule, then a
count, then the test command `.claude/sdd.json` records for the close. Quote the
count and the command. On `UNVERIFIED`, quote what it says and stop. An instance that
is not at the top of its repository reads so, since `.claude/sdd.json` is looked
for at the top: say that this audit cannot read it, and that declining still works.

Tell the person, in plain words:

- under the tests role a golden file or a helper is listed too. Left out are
  pages (`.md`, `.rst`, `.adoc`), paths under `ignore`, and paths another role
  holds as closely, unless their name says test. A file with no test case in it gets no row;
- a test written inside a source file is not listed, and this audit does not
  see it;
- a name printed with ? in it is found with `git ls-files`;
- a source file whose name only carries the word test is listed too. Ask the
  person to look down the list for files that are no tests, and to name each
  under `ignore` in `.claude/sdd.json`, for example
  `"test_files": {"ignore": ["src/editor/hitTest.ts"]}`, and commit that before
  going on. The close then asks nothing about such a file either, so a golden
  file or a helper of a test is not named there;
- a test the rule does not know is missing, and the close misses it too. Ask
  whether a test file is not on the list, a count of none above all, and have
  the person name it under `match` in the same block, for example
  `"test_files": {"match": ["checks/**"]}`. A source file that holds tests is
  never named there: each close would then ask for a row for every change to it.

You do not write those settings. Once they are committed, start again from step 1.

A part is about 100 tests. Count the tests with a search for the words the
project's runner uses, opening no test, and print the number of parts you
expect, one included, and the directory of each. Where directories do not divide
the suite, a part is a named list of files from the inventory already printed,
and only those are read. Each part is a run and a spec of its own.

Stop here and wait for the person: whether the list is right, which part to
read, and whether the command may run (step 3). Read no test before the answer.

## 3. The suite, once

Show the recorded command and say that it is what the close runs, so on some
projects it installs, builds or calls a paid service before it tests. Run it
only on the person's yes, once, as it stands. Where none is recorded, or it does
not print whole, ask the person for the command that runs the whole suite and
write the answer in the spec, never in `.claude/sdd.json`.

Start it in the background, or with the longest time limit your tool allows, and
wait for its exit status. A run your own tool cut off is no result and no red:
run it again, on the person's yes, in a way the tool does not cut off.

Quote the exit status and the lines that show tests ran. Green is exit status 0
with output that shows it: a count of tests, or a pass line per package or task.
Where it ends 0 and shows neither, or ran no test because it runs only what
changed or was already built, ask the person for a command or an option that
does, and write it in the spec. A red suite, one its own time limit ended, and
one where that command shows no test either are not audited: say what you saw,
and stop. A failing test is a defect, and a defect is a spec of its own.

Then run the `git status` of step 1 again. Where the command changed a tracked
file, name it and stop: the tree is no longer the commit the inventory read. The
person commits or restores it and starts again, and where the command does so
each time, gives you one that runs the tests and changes nothing, which you write
in the spec. Where it left untracked files, name them, remove none and commit
none, and say that the person deletes or ignores them before the next part, which
stops at step 1 while they stand.

## 4. Class each test

Read `${CLAUDE_PLUGIN_ROOT}/skills/test-audit/references/classes.md` first: it
holds the six classes, the question that decides each, their order where two
fit, and the procedure the spec carries. Read each listed file whole. Each test
case (a function, a block, a table row the runner reports by its own name) gets
one class, the break it catches, and the line that decided it, as `path:line`. A
test you cannot judge from its bytes is written `unjudged` with the reason, never
guessed.

Then one proposal for each:

- **keep**: behaviour, and a defect pin that reads what the code did, on one
  input too.
- **replace**: wording or internals, mock-only and cannot fail, where the test
  guards something that still matters, and a crash-only test where not crashing is
  no promise. A defect pin whose assertion is class 3 or 4 is a replace that keeps
  its defect. A table takes the place of a
  sound pin only where the row names a sibling input no test guards, and it
  carries the pin's input and the reference to the defect as one of its cases.
  Name the test that comes and the break it must be seen failing against. Look
  first for a kept test, or one already proposed, that catches the same break:
  where there is one, the proposal is a remove, and a pin's reference to its
  defect moves to the test that stays.
- **merge**: a duplicate, the same break, with an input the other test lacks.
  Name the test that stays and the input it takes.
- **remove**: a duplicate with the same input, or with one that adds nothing; or
  a test that guards nothing that matters. Say why no break is lost.

No proposal raises a count or a coverage figure, and none removes a test for
being slow alone.

## 5. The spec

The number comes from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --next`,
or, where the board cannot read, it is one past the highest in `specs/`. Copy
`specs/TEMPLATE.md` (where it is missing, the template `part.sh appendix-c`
prints) to `specs/NNNN-test-audit.md`, or `specs/NNNN-test-audit-<part>.md`, and
fill it:

- In the header, at column 0: `Test audit: plugin <version>`, the version from
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/plugin-version.sh"`. This line records
  the audit. The refresh and `/setlist-sdd:validate` look for it in the committed
  specs and nowhere else, so one part audited ends the offer for the whole suite.
- Goal: the part this spec covers, what is left, the test command, and the run
  you quoted.
- Scope: the table, one row per test, then a count per class and per proposal:
  `| row | path | test | class | the break it catches | path:line | proposal |`.
  A bar inside a name or a break is written as the word or.
  Out of scope: every keep and unjudged row, any source change, any new test
  that replaces nothing.
- Acceptance criteria: one for each test file with a row to replace, merge or
  remove, in the form the close reads, a checkbox, an id, the level in round
  brackets. The level is manual where every such row of the file is a remove,
  and otherwise the level of the test that stays or comes. Where the rows of one
  file have two levels, write one criterion per level, each with its own id. A
  remove in a file that also has a replace or a merge asks that its planted
  breaks were run and noted and, where the old test went red, another did too:

  ```text
  - [ ] f1 (unit): tests/test_cart.py: rows 3 and 7 are built, the break of each replaced or merged row turning a test red and no break of a removed row caught by the old test alone, or each one not built is told under Deviations with what its test did
  - [ ] f2 (manual): tests/test_routes.py: rows 9 to 11 are gone and the developer agrees no break is lost, or each one not built is told under Deviations with what its test did
  - [ ] f3 (unit): tests/test_more.py: row 8 is merged into tests/test_sum.py, the break it names turning the test that stays red, or it is told under Deviations with what its test did
  ```

- Notes for the implementer: "The replacement procedure" of the classes file,
  copied whole.

Leave the Status QUEUED. Before anything is committed, show the person the count
per class and per proposal and the three rows you are least sure of, and why, and
ask whether to cut the spec. On the yes, hand it to `/setlist-sdd:checkpoint` for the
cut and name to it the paths of this cut and no others: the spec file, and the
row and entry checkpoint writes for it.

## 6. The report

Tell the person how many tests were read, what is left unjudged or unread, the
spec's path, and that no test was changed. The spec is the Planner's and the
owner's to approve.
