# The release model and cutting a release

## The release model this project declares

Read `release.model` from `.claude/sdd.json`. An ABSENT `release` block reads
as `model: none`: say so, and infer nothing. A model that is not declared is
declared by a person; this skill never picks.

- `none`: there is no release ceremony; users run the trunk. Say so and stop.
- `tags`: an annotated tag on the trunk is the release. Cut it as below.
- `version-file`: the bump rides the close commit as ordinary checkpoint work
  and needs no approval.

## Cutting a release

Only when `release.model` is `tags`.

1. **The trunk is green.** Verify it now, against the files.
2. **State what the release CONTAINS and what it EXCLUDES.** Read the STATUS
   inventory and name every PARKED row: that work is not on the trunk, so it
   is not in this release.
3. **Write the short release notes.**
4. **Create the annotated tag.** A tag is bookkeeping and needs no approval.
5. **Push only with human approval.** Ask, and wait: a push that triggers a
   deploy or a publish cannot be taken back.

Do not report a release as cut until the tag exists AND the push has happened.
