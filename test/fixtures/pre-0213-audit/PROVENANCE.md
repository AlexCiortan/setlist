# The trunk audit before it sourced the hook library

`trunk-audit.sh` here is `scripts/trunk-audit.sh` exactly as it stood at commit `f0f54274`
(2026-10-30, spec 0212's close), blob `8723868af834de27ba4d3345745b7c8da9d60e6a`, 207,648 bytes:
the last bytes before spec 0213 made the audit source `setlist-hook-lib.sh` instead of carrying
its own copy of the library's units, and split the audit's walk into functions.

**What it proves.** Spec 0213 moves no verdict of the audit, and the proof is a differential:
the suite runs this copy and the current audit over the same fixture and requires the same
output, byte for byte, and the same exit status. Two halves read it. Half A is in
`run_script` (`test/suite/02-plugin-version-and-refresh.sh`): every audit run made through
`run_script` is run a second time with this copy, and each shard reports one case with the count.
A run that calls `bash "$SCRIPTS/trunk-audit.sh"` itself, outside `run_script`, is not compared
(spec 0220, fix round 3, the leg's F2): the merge-tree arm first (the region `merge-tree-0174` in
`test/suite/06-trunk-audit.sh`), then such calls in shards 06, 08, 09, 10, 11, 12, 13, 14, 15, 16,
17 and 20, and the version spellings spec 0220 added to `version-down-0212`, whose verdict moves on
purpose. Each of those cases asserts the current audit's own output.
Half B is the region `audit-differential-0213` in `test/suite/06-trunk-audit.sh`: standard output
and standard error compared apart, over the baseline frame's shapes, spec 0212's shapes, a run
through `pre-push` and a run through the forge check.

**What moved, and what the differential does not see** (spec 0220, fix round 18, the twelfth leg's
F8). Spec 0220's fix rounds changed what the audit decides on purpose, and some of those verdicts
differ between this copy and the shipped audit: `ov-j` and `ov-k` in `owns-overlap-0174` (an
overlap read through a file named `@zzz` and through a spec file with a non-ASCII slug: the shipped
audit refuses, rc 1; this copy reads rc 2 and rc 0), `dg-audit-utf8-declared` and
`dg-audit-utf8-undeclared` (a non-ASCII diagram path), and `f10-octopus` and `or-octopus-nostamp`
(one `SLH-UNSPECCED-MERGE` fewer, an octopus counted once). Neither half sees them: each of those
cases calls the audit directly, outside `run_script` (Half A), and none is in Half B's corpus. Each
asserts the current audit's own output; the 2.16.0 changelog names the verdicts.

**The direct-call arm (spec 0228, E2).** Since 0228 a third reader compares the audit calls a case makes
itself, outside `run_script`: those cases call `audit_direct` (`test/suite/02-plugin-version-and-refresh.sh`),
which leaves the case's own run untouched and then runs the same argv once more with today's audit and once
with this copy, merged output and exit status compared as half A compares them. It reads suite 06's direct
calls and shard 25's sites a and b; site e runs a copy of the audit that refuses before any library loads,
which this copy, needing no library, has no counterpart for, so it is not compared. Each run is keyed by its
region and its ordinal there, and the verdicts moved on purpose since this copy are named, key by key with
the spec that moved them, in `AUDIT_DC_MOVED` beside the helper: `ov-j` and `ov-k` above among them. A
vendored run that exits 0 printing no violation and no audited-commits line is a lost run and is taken once
more. One case per process reports the arm's tally at the driver's end.

**Why it is vendored rather than read out of git.** The same reason as
`test/fixtures/pre-diagram-hooks/`: the mutation check copies the tree somewhere without the
repository's history, and a differential that reads `git show` there compares against nothing.
This copy runs alone, as the audit did before spec 0213, so it needs no library beside it.

**Its life.** It lives through spec 0213's close and the walk of 2.16.0. This file said the first
later commit that changed what the audit decides on purpose would remove it; spec 0220's rounds
made such changes and kept it, because the differential still guards every audit run made through
`run_script` against a verdict moved by accident, and the cases above name the verdicts moved on
purpose. Its removal is a later release's decision, made with the differential's last green
reading quoted. It is never re-vendored to follow a later audit.
