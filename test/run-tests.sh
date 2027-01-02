#!/usr/bin/env bash
# Setlist hook test suite. Dependency-free beyond bash 3.2+, git, jq, file, and
# coreutils; no bats, no python. Builds every fixture programmatically under
# mktemp, runs the four stamped hooks against simulated PreToolUse and
# SessionStart payloads, and asserts BOTH contracts on every deny: the machine
# contract (stdout parses as JSON, permissionDecision is deny, rc 0) and the
# human contract (the reason names the specific failure).
#
# Usage: bash test/run-tests.sh          (from any cwd)
#
# Why this exists: the hooks previously carried "verified live on Claude Code
# X.Y.Z" comments and nothing else. The hook contract has changed repeatedly;
# without a suite the next change produces a silently dead gate in every
# stamped instance instead of a red run here.

set -u

# THE PREREQUISITES, CHECKED BY NAME BEFORE ANYTHING RUNS (spec 0192, item 2). The header
# above names them; a missing one used to surface as a scatter of failures far from its
# cause. `file` joined them in 0192: a case that must know a fixture's format reads it
# from the bytes, never from a name.
for SUITE_PREREQ in git jq file; do
  command -v "$SUITE_PREREQ" >/dev/null 2>&1 || { printf 'harness error: %s is not installed; the suite needs it\n' "$SUITE_PREREQ" >&2; exit 2; }
done

# TWO ROOTS (spec 0232). SUITE_ROOT is the directory above test/: the suite's own files, the workflows
# and this repository's private paths are read from it. ROOT is the plugin's root, which every case reads
# the plugin through: in this repository the two are the same directory, and in the public repository,
# where the plugin sits under plugin/ beside test/, ROOT is that folder. It is derived from the tree,
# never configured.
SUITE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT="$SUITE_ROOT"
if [[ -f "$SUITE_ROOT/plugin/.claude-plugin/plugin.json" ]]; then
  ROOT="$SUITE_ROOT/plugin"
fi
HOOKS="$ROOT/templates/hooks"
# The suite is a driver plus per-gate shards, sourced in order (spec 0133). Every
# read of "the suite's own text" reads this list, never one file.
SUITE_DIR="$SUITE_ROOT/test/suite"
SUITE_FILES=("$SUITE_ROOT/test/run-tests.sh" "$SUITE_DIR"/*.sh)

# --- sharding (backlog CI1, spec 0127) ---------------------------------------
#
# WHY. This suite is the multiplier behind the whole CI bill. It is the macOS
# leg's critical path (11m00s of a 13m58s job, measured 2026-09-01 on run
# 33529658494), and the private mutation check runs it once per mutation plus a
# control, which is nine serial runs and 20m18s of a 25m43s Linux job. So the
# suite is not the longest single step on Linux and is still the reason that
# leg is long.
#
# THE SHARD VERSION, NOT INTERNAL PARALLELISM, pre-decided by the owner and not
# reopened here: a shared-state audit across 14k lines of fixture-building bash
# is not a trade this repo takes. Shards are separate processes with separate
# TMPDIRs, so they share nothing by construction rather than by audit.
#
# THE PARTITION UNIT IS AN OPT-IN MARKED REGION, and the alternative is worth
# recording because it is the obvious one. Cutting automatically at this file's
# 74 banner sections was tried on paper and refused: helper functions and
# fixture variables are defined throughout the file and used across section
# boundaries, so an automatic cut would drop a definition or a variable and the
# failure would surface as a puzzling assertion rather than as a refusal.
# Marked regions invert that. Everything NOT inside a region runs in EVERY
# shard, so the default is always correct, and a region is only marked once it
# has been MEASURED independent in both directions (run alone, and run
# excluded). Regions are placed by the measured profile rather than by the
# banner structure, because the work is not evenly spread: the 1.0.5 attack
# corpus alone was 228 seconds of a 605-second run.
#
# A REGION THAT DID NOT RUN MUST NOT READ AS A REGION WITH NOTHING TO REPORT.
# That is CI1's named risk and it is answered by the __REGION__ lines below
# plus the aggregator in test/run-shards.sh: every shard announces the regions
# it ran, and the wrapper refuses unless the union is exactly the manifest,
# with nothing claimed twice and nothing claimed by nobody.
SHARD_K=0            # 0 means unsharded: every region runs, in file order
SHARD_N=0
SHARD_IDX=0          # how many regions have been REACHED, sharded or not
SHARD_OPEN=""
SHARD_OPEN_WORK=""   # the $WORK entries present when the open region began (spec 0173)
SHARD_OPEN_PASSED=0
SHARD_OPEN_FAIL=0
SHARD_OPEN_SKIPPED=0
SHARD_SKIP=" "       # space-delimited ids to skip, for the independence measurement
SHARD_OWNED=" "
SMOKE=0              # 1: only the regions whose marker carries a smoke= token (the platform smoke)
SMOKE_SET=" "
LIST_REGIONS=0
# THE TIERS. Every marker names one tier: fast, push or slow. The tiers nest: fast is in push, and push is in
# all, which is every region and the default. --tier and --region narrow the run as --smoke does: a region
# outside the selection is not REACHED, neither counted nor reported.
TIER="all"
REGION_SEL=" "       # space-delimited ids named by --region
SELECT=0             # 1: a --tier other than all, or a --region, narrows the run
SELECT_SET=" "
LIST_TIERS=0
PROVE_TIERS=0

shard_usage() {
  printf 'usage: %s [--tier fast|push|all] [--region ID]... [--shard K/N] [--skip-region ID] [--smoke] [--list-regions] [--list-tiers] [--prove-tiers]\n' "$0" >&2
  printf '  no flag      run everything, every tier, in file order (the default, unchanged)\n' >&2
  printf '  --tier T     run the prelude and the regions of tier T: fast (the quick check before a commit),\n' >&2
  printf '               push (fast and push, what CI runs on every push) or all (every tier)\n' >&2
  printf '  --region ID  run the prelude and this region alone; repeat it for more than one\n' >&2
  printf '  --shard K/N  run only the regions this shard owns, 1 <= K <= N\n' >&2
  printf '  --skip-region ID  run everything EXCEPT this region (the independence measurement)\n' >&2
  printf '  --smoke      run the prelude and only the regions tagged smoke= (the platform smoke)\n' >&2
  printf '  --list-regions  print the region manifest and exit (with --smoke or --tier, that selection)\n' >&2
  printf '  --list-tiers    print every region with its tier and cost, and the count of each tier\n' >&2
  printf '  --prove-tiers   plant each defect the listing check refuses in a copy of the suite, and read it refused\n' >&2
  printf '  Every run prints the same tally line: passed P, failed F, skipped S, total T.\n' >&2
  exit 2
}

# The manifest is read from the SHARD-BEGIN markers in the suite's files rather than
# from a list maintained beside them. A list is a second place to be wrong, and
# the markers are what the guards below actually key on.
# A marker is `# >>> SHARD-BEGIN <id> [smoke=<trait>[,<trait>]] tier=<fast|push|slow> cost=<n>`:
# the id is the fourth word, the tier the word before the last and the cost the last, so the
# optional smoke token between them changes none of the three readings (spec 0168).
# The marker lines of the selection: the smoke, the tier and the named regions, each when asked for.
marker_lines() {
  grep -ho '^# >>> SHARD-BEGIN .*' "${SUITE_FILES[@]}" \
    | awk -v smoke="$SMOKE" -v tier="$TIER" -v regs="$REGION_SEL" '
      smoke == 1 && $0 !~ / smoke=[^ ]/ { next }
      { t = ""; for (i = 5; i <= NF; i++) if ($i ~ /^tier=/) t = substr($i, 6) }
      tier == "fast" && t != "fast" { next }
      tier == "push" && t != "fast" && t != "push" { next }
      regs != " " && index(regs, " " $4 " ") == 0 { next }
      { print }'
}
shard_manifest() {
  marker_lines | awk '{ print $4 }'
}

# THE LISTING CHECK. The whole list of regions is read twice, from two places that do not depend on each
# other: the ids the markers declare, and the ids the code opens with `if shard_region <id>; then`. The check
# refuses, exit 2 with every fault named, when a marker has no tier, two tiers or an unknown one, when its cost
# is not its last word, when an id is declared or opened twice, or when the two lists differ. So the union of
# the tiers is the whole list, and a region added without a tier stops every run, a listing included.
tier_faults() { # prints one line per fault, nothing when the suite is clean
  awk '
    FNR == 1 { f = FILENAME; sub(/.*\//, "", f) }
    /^# >>> SHARD-BEGIN / {
      id = $4; n = 0; t = ""
      for (i = 5; i <= NF; i++) if ($i ~ /^tier=/) { n++; t = substr($i, 6) }
      if (n == 0) print f ": " id ": no tier"
      else if (n > 1) print f ": " id ": " n " tiers"
      else if (t != "fast" && t != "push" && t != "slow") print f ": " id ": the unknown tier " t
      if ($NF !~ /^cost=[0-9]+$/) print f ": " id ": the cost is not the last word of the marker"
      if (decl[id]++) print f ": " id ": declared twice"
      next
    }
    /^[ \t]*if shard_region [^ ;]+; then/ {
      id = $0; sub(/^[ \t]*if shard_region /, "", id); sub(/;.*/, "", id)
      if (open[id]++) print f ": " id ": opened twice"
    }
    END {
      for (id in decl) if (!(id in open)) print "the suite: " id ": declared by a marker and opened by no region"
      for (id in open) if (!(id in decl)) print "the suite: " id ": opened by a region and declared by no marker"
    }' "${SUITE_FILES[@]}"
}
tier_check() {
  local faults
  faults="$(tier_faults)"
  [[ -z "$faults" ]] && return 0
  printf '%s\n' "$faults" | sed 's/^/TIERS REFUSED: /' >&2
  printf 'TIERS REFUSED: every region names exactly one tier (fast, push or slow) on its marker, before cost=\n' >&2
  exit 2
}
list_tiers() {
  grep -ho '^# >>> SHARD-BEGIN .*' "${SUITE_FILES[@]}" | awk '
    { t = ""; for (i = 5; i <= NF; i++) if ($i ~ /^tier=/) t = substr($i, 6)
      c = $NF; sub(/^cost=/, "", c); printf "%s\t%s\t%s\n", $4, t, c; n[t]++; r++ }
    END { printf "tiers: fast %d, push %d, slow %d, total %d of %d regions\n", n["fast"], n["push"], n["slow"], n["fast"] + n["push"] + n["slow"], r }'
}

# THE PROVE MODE OF THE LISTING CHECK. A copy of the runner and the suite files under a scratch directory is
# read clean, then with one defect planted at a time, each read refused with its id named. Any other reading
# is a failure and the mode exits 1.
prove_tiers() {
  local w f id first fails=0 out rc n self
  self="$(basename "${BASH_SOURCE[0]}")"
  w="$(mktemp -d "${TMPDIR:-/tmp}/setlist-prove-tiers.XXXXXX")" || { printf 'prove-tiers: no scratch directory\n' >&2; exit 2; }
  mkdir -p "$w/test/suite" && cp "${BASH_SOURCE[0]}" "$w/test/$self" && cp "$SUITE_DIR"/*.sh "$w/test/suite/" \
    || { printf 'prove-tiers: the copy failed\n' >&2; rm -rf "$w"; exit 2; }
  f="$(grep -l '^# >>> SHARD-BEGIN ' "$w"/test/suite/*.sh | head -n 1)"
  first="$(grep -m 1 '^# >>> SHARD-BEGIN ' "$f")"; id="$(printf '%s\n' "$first" | awk '{ print $4 }')"
  cp "$f" "$w/keep"
  out="$(bash "$w/test/$self" --list-tiers 2>&1 < /dev/null)"; rc=$?
  n="$(list_tiers | tail -n 1)"
  if [[ "$rc" -eq 0 && "$(printf '%s\n' "$out" | tail -n 1)" == "$n" ]]; then printf 'prove-tiers: the copy reads clean (%s)\n' "$n"
  else printf 'prove-tiers FAIL: the copy did not read clean: rc=%s %s\n' "$rc" "$(printf '%s' "$out" | tail -n 2 | tr '\n' ' ')" >&2; fails=$((fails + 1)); fi
  prove_one() { # prove_one <label> <the marker line planted in place of the first one> <the words the refusal names>
    awk -v want="$first" -v put="$2" '!done && $0 == want { print put; done = 1; next } { print }' "$w/keep" > "$f"
    out="$(bash "$w/test/$self" --list-tiers 2>&1 < /dev/null)"; rc=$?
    if [[ "$rc" -eq 2 && "$out" == *"TIERS REFUSED: "*"$id: $3"* ]]; then printf 'prove-tiers: %s is refused, %s named\n' "$1" "$id"
    else printf 'prove-tiers FAIL: %s was not refused by name: rc=%s %s\n' "$1" "$rc" "$(printf '%s' "$out" | head -n 2 | tr '\n' ' ')" >&2; fails=$((fails + 1)); fi
    cp "$w/keep" "$f"
  }
  prove_one "a marker with no tier" "$(printf '%s\n' "$first" | sed 's/ tier=[a-z]*//')" "no tier"
  prove_one "a marker with an unknown tier" "$(printf '%s\n' "$first" | sed 's/ tier=[a-z]*/ tier=nightly/')" "the unknown tier nightly"
  prove_one "a marker with two tiers" "$(printf '%s\n' "$first" | sed 's/ tier=\([a-z]*\)/ tier=\1 tier=slow/')" "2 tiers"
  prove_one "a marker whose region opens under another id" "$(printf '%s\n' "$first" | sed "s/ $id / $id-renamed /")" "opened by a region and declared by no marker"
  rm -rf "$w"
  if [[ "$fails" -ne 0 ]]; then printf 'prove-tiers: %d failure(s)\n' "$fails" >&2; exit 1; fi
  printf 'prove-tiers: clean, every planted defect refused by name\n'
  exit 0
}

# THE PLATFORM SMOKE (spec 0168, item 8; the owner's ruling of 2026-09-23: the
# full Windows suite is a release-gate measurement, never a per-push cost). A
# region is a member when its marker carries smoke=<traits>, so the membership is
# DERIVED from the manifest, like the manifest itself, and is re-derived by every
# run: tagging or untagging a region is the whole act of changing it. The traits
# name what the member exercises on a platform that differs: path spelling,
# CRLF, symlinks, awk and sed differences, mktemp and TMPDIR, the fixture bins,
# POSIX permissions. A smoke that has lost a trait has stopped covering what it
# exists to cover, so every smoke run REFUSES (exit 2, the trait named) unless
# every trait has a member, and an unknown trait is refused as a typo rather
# than counted.
SMOKE_TRAITS="path crlf symlink awk-sed mktemp bins perm"
smoke_check() { # prints the smoke manifest's trait coverage; exits 2 when a trait has no member
  local have bad=0 t
  have=" $(grep -ho '^# >>> SHARD-BEGIN .* smoke=[^ ]*' "${SUITE_FILES[@]}" \
    | sed 's/.* smoke=//' | tr ',' '\n' | LC_ALL=C sort -u | tr '\n' ' ')"
  for t in $have; do
    case " $SMOKE_TRAITS " in *" $t "*) ;; *) printf 'SMOKE REFUSED: a marker names the unknown trait "%s"; the traits are: %s\n' "$t" "$SMOKE_TRAITS" >&2; bad=1 ;; esac
  done
  for t in $SMOKE_TRAITS; do
    case "$have" in *" $t "*) ;; *) printf 'SMOKE REFUSED: no smoke region carries the trait "%s", so the platform smoke no longer covers it\n' "$t" >&2; bad=1 ;; esac
  done
  [[ "$bad" -eq 0 ]] || exit 2
}

# THE COST HINT IS ADVISORY AND CAN ONLY AFFECT BALANCE, NEVER CORRECTNESS.
#
# Assignment was round-robin in the first cut, and round-robin is the wrong
# instrument when one region is 179 of 445 marked seconds: whichever shard drew
# the attack corpus finished long after the others and the run was as slow as
# that shard. The markers therefore carry a MEASURED cost in seconds (profiled
# 2026-09-02 on an arm64 macOS host, spec 0127; every hint re-measured
# 2026-09-23 on the same kind of host, unsharded and alone, spec 0168, when the
# prelude moved into ten new regions) and regions are packed longest-first into
# the least-loaded shard.
#
# If a hint goes stale the packing gets worse and NOTHING ELSE: the coverage
# invariant in test/run-shards.sh is computed from the regions actually claimed,
# not from the hints, so a wrong number costs wall-clock and cannot cost a
# missed assertion. The wrapper prints the wall clock, which is where a stale
# hint shows up. Since spec 0168 each hint is the summed per-case time of the
# region's own cases in one quiet unsharded SETLIST_SUITE_TIMES=1 run (whole
# seconds on bash 3.2, at least 1), read off the __REGION__ line's count; the
# two 0127 approximations (trunk-audit, advisory-flip) are direct readings now.
#
# Both the suite and the wrapper derive the assignment from these same marker
# lines, so they agree by construction rather than by being kept in step.
shard_assignment() { # shard_assignment <k> <n> -> the ids shard k owns
  marker_lines \
    | sed 's/^# >>> SHARD-BEGIN //' \
    | awk -v k="$1" -v n="$2" '
      { m++; id[m]=$1; c=$NF; sub(/^cost=/,"",c); cost[m]=(c==""?1:c+0) }
      END {
        for (b=1; b<=n; b++) load[b]=0
        # longest-processing-time-first: repeatedly place the largest unplaced
        # region into the least-loaded shard. Deterministic, so every process
        # computes the same assignment without talking to any other.
        for (t=1; t<=m; t++) {
          best=0; bestc=-1
          for (i=1; i<=m; i++) if (!done[i] && cost[i]>bestc) { bestc=cost[i]; best=i }
          done[best]=1
          lb=1; for (b=2; b<=n; b++) if (load[b]<load[lb]) lb=b
          load[lb]+=cost[best]
          if (lb==k) print id[best]
        }
      }'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --shard)
      [[ $# -ge 2 ]] || shard_usage
      case "$2" in
        [0-9]*/[0-9]*) SHARD_K="${2%%/*}"; SHARD_N="${2##*/}" ;;
        *) shard_usage ;;
      esac
      [[ "$SHARD_N" -ge 1 ]] || shard_usage
      [[ "$SHARD_K" -ge 1 && "$SHARD_K" -le "$SHARD_N" ]] || shard_usage
      shift 2 ;;
    --list-regions) LIST_REGIONS=1; shift ;;
    --list-tiers) LIST_TIERS=1; shift ;;
    --prove-tiers) PROVE_TIERS=1; shift ;;
    --tier)
      [[ $# -ge 2 ]] || shard_usage
      case "$2" in fast|push|all) TIER="$2" ;; *) shard_usage ;; esac
      shift 2 ;;
    --region)
      [[ $# -ge 2 && -n "$2" ]] || shard_usage
      case "$2" in *[!A-Za-z0-9._-]*) printf 'run-tests: --region %s is not a region id (letters, digits, dot, dash, underscore)\n' "$2" >&2; exit 2 ;; esac
      REGION_SEL="$REGION_SEL$2 "; shift 2 ;;
    --smoke) SMOKE=1; shift ;;
    # --skip-region is the INDEPENDENCE MEASUREMENT's instrument, not a way to
    # run less of the suite. A region is only allowed a SHARD-BEGIN marker once
    # the suite has been run with that region excluded and everything outside it
    # was still green: that is what proves nothing outside the region depends on
    # a fixture, a variable or a function the region builds. Guessing this from
    # reading is how the first cut of the partition went red on three shards.
    --skip-region)
      [[ $# -ge 2 ]] || shard_usage
      SHARD_SKIP="$SHARD_SKIP$2 "; shift 2 ;;
    -h|--help) shard_usage ;;
    *) shard_usage ;;
  esac
done

[[ "$PROVE_TIERS" -eq 0 ]] || prove_tiers
tier_check
if [[ "$LIST_TIERS" -eq 1 ]]; then
  list_tiers; exit 0
fi
ALL_IDS=" $(grep -ho '^# >>> SHARD-BEGIN [^ ]*' "${SUITE_FILES[@]}" | awk '{ print $4 }' | tr '\n' ' ')"
for SEL_ID in $REGION_SEL; do
  case "$ALL_IDS" in *" $SEL_ID "*) ;; *) printf 'run-tests: --region %s names no region of the suite\n' "$SEL_ID" >&2; exit 2 ;; esac
done
if [[ "$TIER" != "all" || "$REGION_SEL" != " " ]]; then
  SELECT=1
  SELECT_SET=" $(shard_manifest | tr '\n' ' ')"
  if [[ "$SELECT_SET" == " " ]]; then
    printf 'run-tests: the selection (--tier %s, --region%s) holds no region, so it would run the prelude alone\n' "$TIER" "${REGION_SEL% }" >&2
    exit 2
  fi
fi
if [[ "$SMOKE" -eq 1 ]]; then
  smoke_check
  SMOKE_SET=" $(shard_manifest | tr '\n' ' ')"
fi
if [[ "$LIST_REGIONS" -eq 1 ]]; then
  shard_manifest; exit 0
fi
if [[ "$SHARD_N" -ne 0 ]]; then
  SHARD_OWNED=" $(shard_assignment "$SHARD_K" "$SHARD_N" | tr '\n' ' ')"
fi

# A CALL TO AN UNDEFINED FUNCTION IS FATAL (1.0.8).
#
# The verdict helpers are defined partway down this file, and a block placed
# above its helper calls a function that does not exist yet. bash prints
# "command not found" to stderr and the command substitution yields the EMPTY
# STRING, which every verdict helper's caller reads as "allow". An assertion
# expecting a deny then fails with a confusing message, and an assertion
# expecting an ALLOW passes while testing nothing at all. The second is the
# dangerous one, and it is the silent-pass shape this suite exists to hunt.
#
# Found by putting a commit-gate block above cg_verdict's definition and
# watching it report a hook defect that did not exist.
#
# bash 3.2 (macOS) has no command_not_found_handle, so this is a Linux and CI
# guard rather than a universal one. It costs nothing where it is unsupported
# and the ordering rule holds on both.
command_not_found_handle() {
  printf 'SUITE ABORTED: "%s" is not defined at this point in the file.\n' "$1" >&2
  printf '  A helper is being called ABOVE its definition. Move the block below the\n' >&2
  printf '  helper: an undefined call returns empty, which reads as ALLOW, and an\n' >&2
  printf '  assertion in the allow direction would pass while testing nothing.\n' >&2
  exit 1
}


PASSED=0
FAIL=0
SKIPPED=0
# Canonicalized deliberately: macOS sets TMPDIR with a trailing slash, which
# produces fixture paths containing `//`. Those belong in explicit test cases
# (see the path-spelling block), not silently in every other fixture's path.
# A mktemp that fails ends the run here: cd of an empty name stays where it is, and the exit trap would remove that.
WORK="$(mktemp -d "${TMPDIR:-/tmp}/setlist-tests.XXXXXX")" && WORK="$(cd "$WORK" && pwd)" && [[ -n "$WORK" ]] || { echo "no scratch directory could be made under ${TMPDIR:-/tmp}" >&2; exit 2; }

# NO AUTOMATIC MAINTENANCE IN THE FIXTURES (spec 0168, item 6). Every commit,
# merge, am and rebase starts `git maintenance run --auto` as a child process
# after it finishes: 2,099 of the 30,828 git processes one suite run starts
# (the git trace2 census, spec 0168), none of which any case asserts, and on
# Windows each is a full process start. One key is ADDED to whatever this host
# configures (GIT_CONFIG_COUNT appends; the caller's own entries keep their
# indexes), rather than a global file replacing the host's, so nothing else a
# fixture inherits moves. A case that sets GIT_CONFIG_COUNT itself for one
# command overrides this for that command only, which changes nothing it tests.
__gcc="${GIT_CONFIG_COUNT:-0}"
case "$__gcc" in ''|*[!0-9]*) __gcc=0 ;; esac
export "GIT_CONFIG_KEY_$__gcc=maintenance.auto" "GIT_CONFIG_VALUE_$__gcc=false"
export GIT_CONFIG_COUNT=$((__gcc + 1))
unset __gcc
# NO CASE READS THIS MACHINE'S OWN CLAUDE SETTINGS (spec 0273). The refresh asks which settings file turns the
# session hooks off, the user's file included, so its configuration directory is an empty one of this run. A case
# that brings a home of its own with files in it unsets this for its command.
mkdir -p "$WORK/claude-config"; export CLAUDE_CONFIG_DIR="$WORK/claude-config"
# The home directory of whoever runs the suite is no part of a verdict: every case runs under a scratch one, which
# holds a git identity and nothing else.
mkdir -p "$WORK/home"; printf '[user]\n\tname = Setlist Suite\n\temail = suite@example.invalid\n' > "$WORK/home/.gitconfig"; export HOME="$WORK/home"

# The verdict is enforced on EXIT, not only by the summary block at the end.
# A case added AFTER that block records its failure into FAIL and then the
# script ends with the status of whatever ran last, so the failure is silent
# and the suite reports success. That is the Phase 0 finding in the review
# methodology, "a suite that reports failures but exits 0 is itself a
# finding", and it was reproduced here by accident while attacking the
# publish gate: a probe appended to the end of this file failed and the suite
# still exited 0. Binding the verdict to EXIT makes the position of a case in
# the file irrelevant.
on_exit() {
  local rc=$?
  rm -rf "$WORK"
  [[ "${FAIL:-0}" -eq 0 ]] || exit 1
  exit "$rc"
}
trap on_exit EXIT

# The em-dash is never typed literally in this repo (rule 1) and never built
# with \x escapes, which are not POSIX and silently produce the literal text
# under dash (C6). Octal only.
EMDASH="$(printf '\342\200\224')"

# --- reporting ---------------------------------------------------------------

ok()   { PASSED=$((PASSED + 1)); printf 'PASS  %s\n' "$1"; suite_time PASS "$1"; }
bad()  { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n       %s\n' "$1" "$2"; suite_time FAIL "$1"; }
# A SKIP IS COUNTED AS A SKIP (spec 0214, item 5). Until 0214 a case that could not measure its
# predicate on this host said SKIPPED BY NAME through ok, so it counted as a pass (49 such sites at
# the cut, and three printf lines counted as nothing). skip prints the case on a line of its own and
# counts it in the summary's skipped figure; it never counts as a pass, and never fails the run.
skip() { SKIPPED=$((SKIPPED + 1)); printf 'SKIP  %s\n' "$1"; suite_time SKIP "$1"; }

# ONE COPY, IN THE LIBRARY (spec 0213). Until spec 0213 the trunk audit carried copies of the
# hook library's readers and the suite asserted each pair byte-identical. The audit now sources
# the library, so each former lockstep case asserts the inverse in its place: the library defines
# each name once, the audit defines none of them (under the name or the name without SLH_), and
# the audit sources the library. A copy that came back would be a second text to drift.
one_copy_in_lib() { # one_copy_in_lib <case-name> <name>...: ok when every name is the library's alone
  local name="$1" n c lib="$ROOT/templates/git-hooks/setlist-hook-lib.sh" aud="$ROOT/scripts/trunk-audit.sh" why=""
  shift
  { grep -q '^SLH_AUDIT_WANTS_INTERFACE=' "$aud" && grep -qF '. "$SLH_AUDIT_LIB"' "$aud"; } || why=" the audit does not source the library"
  for n in "$@"; do
    c="$(grep -cE "^[[:space:]]*($n=|$n\(\) *\{)" "$lib" || true)" # fail-open-ok: grep -c exits 1 at zero, and the count is tested on the next line
    [[ "$c" == "1" ]] || why="$why $n:library-defines-$c"
    c="$(grep -cE "^[[:space:]]*((SLH_)?${n#SLH_}=|$n\(\) *\{)" "$aud" || true)" # fail-open-ok: as above
    [[ "$c" == "0" ]] || why="$why $n:audit-defines-$c"
  done
  if [[ -z "$why" ]]; then ok "$name"; else bad "$name" "not one copy:$why"; fi
}

# THE SHAPED VALUES ARE JOINED WHEN THE SUITE RUNS (spec 0193). The scans must be shown refusing
# values shaped like a credential, and such a value written whole into a shipped file is what the
# scans exist to keep out of a repository. So each is joined from parts at run time, under a name
# with no credential word in it, and pinned by checksum (sx_pinned) in the region that first uses it:
# the scans see the bytes they saw when the values were literals.
sx_join() { local IFS=''; printf '%s' "$*"; }
sx_sum() { printf '%s' "$1" | cksum | awk '{ print $1 "/" $2 }'; }
sx_pinned() { # sx_pinned <name> <value> <cksum/size>: the joined value is the literal it replaced
  if [[ "$(sx_sum "$2")" == "$3" ]]; then
    ok "shaped fixture $1: joined from parts, byte-identical to the literal it replaced (cksum $3)"
  else
    bad "shaped fixture $1: joined from parts, byte-identical to the literal it replaced (cksum $3)" "got $(sx_sum "$2")"
  fi
}

# PER-CASE ELAPSED TIME, OFF UNLESS ASKED FOR (spec 0165, the owner's instruction
# on the Windows measurement). With SETLIST_SUITE_TIMES=1 every case writes
# "TIME <seconds since the previous case> <PASS|FAIL> <name>" to stderr, so a
# platform's slow cases can be named from a log. Pure shell arithmetic, so the
# timer spawns no process of its own: microseconds from EPOCHREALTIME (bash 5),
# whole seconds from SECONDS where that is absent (bash 3.2). Nothing is printed
# when the variable is unset.
suite_now() { # sets SUITE_NOW to the time in microseconds; a variable, not an echo, so no subshell
  if [[ -n "${EPOCHREALTIME:-}" ]]; then SUITE_NOW="${EPOCHREALTIME//[!0-9]/}"; SUITE_NOW=$((10#$SUITE_NOW))
  else SUITE_NOW=$((SECONDS * 1000000)); fi
}
suite_now; SUITE_T0="$SUITE_NOW"
suite_time() {
  suite_hooktime "$1" "$2"
  [[ "${SETLIST_SUITE_TIMES:-}" == "1" ]] || return 0
  local d
  suite_now; d=$((SUITE_NOW - SUITE_T0)); SUITE_T0="$SUITE_NOW"
  printf 'TIME %d.%06d %s %s\n' "$((d / 1000000))" "$((d % 1000000))" "$1" "$2" >&2
}


# THE HOOKS' SHARE OF EACH CASE, OFF UNLESS ASKED FOR (spec 0168, item 7; the
# intake's O-13: 0179 cuts the hooks' own spawns and needs to know how much of a
# case is the hooks rather than the fixture). With SETLIST_SUITE_HOOKTIME=1 git
# writes its trace2 events into a directory of this run's own, where every hook
# git starts is a child_start of class "hook" and its child_exit carries the
# hook's elapsed seconds (t_rel); the session hooks the harness runs itself are
# timed around the run_hook helpers where the shell has EPOCHREALTIME (bash 5;
# bash 3.2 reports them as 0). Every case then writes, to stderr,
#   HOOKTIME <git-hook seconds> <session-hook seconds> <PASS|FAIL> <name>
# and the trace is cleared for the next case. A measurement mode: it spawns an
# awk per case and writes a file per git process, so its own TIME lines are not
# the suite's time; unset, nothing here runs.
SUITE_HOOK_US=0
SUITE_HOOK_T=0
if [[ "${SETLIST_SUITE_HOOKTIME:-}" == "1" ]]; then
  mkdir -p "$WORK/trace2"
  export GIT_TRACE2_EVENT="$WORK/trace2"
fi
suite_hook_start() { [[ "${SETLIST_SUITE_HOOKTIME:-}" == "1" && -n "${EPOCHREALTIME:-}" ]] || return 0; suite_now; SUITE_HOOK_T="$SUITE_NOW"; }
suite_hook_stop() { [[ "${SETLIST_SUITE_HOOKTIME:-}" == "1" && -n "${EPOCHREALTIME:-}" ]] || return 0; suite_now; SUITE_HOOK_US=$((SUITE_HOOK_US + SUITE_NOW - SUITE_HOOK_T)); }
suite_hooktime() {
  [[ "${SETLIST_SUITE_HOOKTIME:-}" == "1" ]] || return 0
  local g=0 f
  for f in "$WORK/trace2"/*; do
    [[ -e "$f" ]] || break
    g="$(awk 'FNR == 1 { split("", h) }
      /"event":"child_start"/ && /"child_class":"hook"/ { if (match($0, /"child_id":[0-9]+/)) h[substr($0, RSTART + 11, RLENGTH - 11)] = 1 }
      /"event":"child_exit"/ { if (match($0, /"child_id":[0-9]+/)) { id = substr($0, RSTART + 11, RLENGTH - 11)
        if ((id in h) && match($0, /"t_rel":[0-9.]+/)) s += substr($0, RSTART + 8, RLENGTH - 8) } }
      END { printf "%.6f", s + 0 }' "$WORK/trace2"/*)"
    rm -f "$WORK/trace2"/*
    break
  done
  printf 'HOOKTIME %s %d.%06d %s %s\n' "$g" "$((SUITE_HOOK_US / 1000000))" "$((SUITE_HOOK_US % 1000000))" "$1" "$2" >&2
  SUITE_HOOK_US=0
}

# --- ER1's normalisation for the generation differentials (2.6.0, spec 0132) -----
#
# Three differentials below prove ABSENCE by running a pinned pre-feature
# generation of the hooks and the current one over a corpus and comparing their
# output byte for byte. Cluster B of 2.6.0 changed refusal TEXT on purpose: the
# escape spellings left every remedy sentence (the reader of a refusal in a
# session is the model, and coaching the bypass lowers its cost, review B1). A
# pinned generation still coaches, so its output differs from today's by exactly
# those clauses and by nothing else. The clauses are deleted from BOTH sides
# before comparing, literally and by enumeration (the eleven sentences that
# carried them), so the differentials keep proving what they proved and any
# OTHER change still goes red. Literal, not regex: a normaliser that matched
# loosely would be a way for a real divergence to hide inside it.
norm_escape_coaching() { # norm_escape_coaching <file>  (rewritten in place)
  awk 'function repl(t, a, b,   i, out) { out = ""; while ((i = index(t, a)) > 0) { out = out substr(t, 1, i - 1) b; t = substr(t, i + length(a)) } return out t }
       BEGIN { RS = "\001" }
       { t = $0
         t = repl(t, " Fix the above, or commit with\nSETLIST_SKIP_HOOKS=1 if this is a deliberate exception you are willing to own.", " Fix the above.")
         t = repl(t, " Fix the above, or merge\nwith SETLIST_SKIP_HOOKS=1 if this is a deliberate exception you are willing to own.", " Fix the above.")
         t = repl(t, ", or commit with SETLIST_SKIP_HOOKS=1 if this is an exception you are willing to own.", ".")
         t = repl(t, ", or merge with SETLIST_SKIP_HOOKS=1 if this is an exception you are willing to own.", ".")
         t = repl(t, ", or push with SETLIST_SKIP_HOOKS=1 if this is an exception you are willing to own.", ".")
         t = repl(t, "Fix the toolchain, or commit with SETLIST_SKIP_HOOKS=1 if this is an exception you are willing to own.", "Fix the toolchain.")
         t = repl(t, " Push with SETLIST_SKIP_HOOKS=1 if you are willing to own the exception.", "")
         t = repl(t, " Use SETLIST_SKIP_HOOKS=1 to skip both.", "")
         t = repl(t, "Fix the content, or push with SETLIST_SKIP_HOOKS=1 if this is a\ndeliberate exception you are willing to own. SETLIST_SKIP_TRUNK_AUDIT=1 does\nNOT skip this scan.", "Fix the content. Skipping the trunk audit does NOT skip this scan.")
         t = repl(t, "Fix connectivity, or push with SETLIST_SKIP_HOOKS=1 if you are willing\nto own the exception.", "Fix connectivity.")
         t = repl(t, "Fix the history, or push with SETLIST_SKIP_TRUNK_AUDIT=1 if\nthis is a deliberate exception you are willing to own.", "Fix the history.")
         # spec 0228 (M16, M15): the em-dash refusal names the switch that turned it on, and the
         # secret refusal names the class that matched; only the words differ, never a verdict
         t = repl(t, " This scan is on because .claude/sdd.json sets scans.emdash to true.", "")
         # spec 0246 (fix round 1): the tails of the hooks end on a Next line in place of the remedy they used to end
         # with; norm_next_line removes the Next line, these remove the old remedy words, so no verdict moves
         t = repl(t, ". Fix the above.", ".")
         t = repl(t, "refusing this push. Fix what the lines above name.", "refusing this push.")
         t = repl(t, "Fix the content. Skipping the trunk audit does NOT skip this scan.", "Skipping the trunk audit does NOT skip this scan.")
         t = repl(t, "refusing this push. Fix what the lines above name; skipping\nthe trunk audit does NOT skip these checks.", "refusing this push. Skipping the trunk audit does NOT skip these checks.")
         t = repl(t, "did not arrive through a\nclosed spec. Fix the history.", "did not arrive through a closed spec.")
         gsub(/secret-shaped string \([^)]*\); move/, "secret-shaped string; move", t)
         # spec 0234 (row 40): a refused git hook run ends with one line naming the refusal index, which
         # no older generation prints; removed from both sides whole, so no verdict or other byte moves.
         # The second form is the line last in a captured string, its newline stripped by the capture.
         t = repl(t, "setlist: every code in brackets above is listed in the refusal index, Appendix D of setlist-operations.md, at this project root from edition v1.26 on and in the Setlist plugin.\n", "")
         t = repl(t, "\nsetlist: every code in brackets above is listed in the refusal index, Appendix D of setlist-operations.md, at this project root from edition v1.26 on and in the Setlist plugin.", "")
         t = repl(t, "setlist: look up a code in brackets above in the refusal index, Appendix D of setlist-operations.md, at this project root or in the Setlist plugin.\n", "")
         t = repl(t, "\nsetlist: look up a code in brackets above in the refusal index, Appendix D of setlist-operations.md, at this project root or in the Setlist plugin.", "")
         printf "%s", t }' "$1" > "$1.norm" && mv "$1.norm" "$1"
  norm_next_line "$1"
}
# THE NEXT LINE MOVED THE REMEDY, NOT A VERDICT. A refusal ends with a line that begins "Next: " and
# carries the remedy its sentence used to end with; an older generation printed that remedy inside the
# sentence, often after a semicolon. Both sides lose every Next line, and each line that carries a bracketed
# code, and each VIOLATION line, is compared up to the end of its first sentence and before its first
# semicolon, its last period dropped: the code, its values and the words that name the fault are still
# compared, so a verdict, an exit status or a code that moved still goes red. Two clauses the Next line
# replaced inside a first sentence are removed by their words: the octopus remedy, and the secret class.
# Since spec 0251 the audit's own refusals that ended the run with a sentence alone carry a code and a Next line,
# which no older generation prints: the declared delta removes exactly those eight codes where they follow the
# audit's own prefix, and two older codes only before the four sentences that gained them, and cuts each such
# line at its first sentence and before its first semicolon, as a coded line is cut below.
# Since spec 0274 a report of the audit is a short head and a Next line. A report refuses nothing; the older words of its
# five sentences are read as the newer ones, each by its own words, and the code, the count and every name are compared.
norm_next_line() { # norm_next_line <file>  (rewritten in place)
  awk '/^Next: / { next }
       /^  \([0-9]+ replayed from this clone.s record\)$/ { next } # a line of its own since spec 0274, the end of the since line before
       /^  since: [0-9a-f]+ \(.*\)( \((default|declared) .*)?$/ { # the subject was cut at 60 characters, and is cut at 40 since spec 0274
         sub(/ \([0-9]+ replayed from this clone.s record\)$/, ""); i = index($0, "("); u = substr($0, i + 1); v = ""
         if (match(u, /\) \((default|declared)[ )].*$/)) { v = substr(u, RSTART + 1); u = substr(u, 1, RSTART - 1) } else sub(/\)$/, "", u)
         $0 = substr($0, 1, i) substr(u, 1, 40) ")" v }
       /^(report|REPORT) .*\[SLH-/ {
         if (match($0, /this merge differs from the clean merge of its parents in [0-9]+ file\(s\) outside the files that conflicted: /)) {
           n = substr($0, RSTART, RLENGTH); sub(/^[^0-9]*/, "", n); sub(/[^0-9].*$/, "", n)
           $0 = substr($0, 1, RSTART - 1) "this merge changes " n " file(s) that had no conflict, against the clean merge of its parents: " substr($0, RSTART + RLENGTH)
         }
         sub(/ was compared with the clean merge of its parents\./, " was compared."); sub(/for the clean merges \(check TMPDIR\), so/, "for the clean merges, so")
         sub(/ whose path does not exist at this commit; /, ", a path not at this commit; "); sub(/, so their existence was NOT verified\./, ": none verified.")
         if (sub(/, which this audit cannot resolve against /, ", not resolved here against ")) sub(/ \(an email\);/, ";")
       }
       /^trunk audit: [^ ]*\/[^ \/]*$/ { sub(/^trunk audit: [^ ]*\//, "trunk audit: ") }
       /^trunk-audit\.sh: / {
         sub(/^trunk-audit\.sh: \[SLH-(AUDIT-LIBRARY|AUDIT-USAGE|NO-JQ|NO-WORKSPACE|NOT-AN-INSTANCE|PUSHED-CONFIG-UNREAD|TRUNK-NOT-A-BRANCH|UNREADABLE-CONFIG)\] /, "trunk-audit.sh: ")
         if ($0 ~ /^trunk-audit\.sh: \[SLH-BASELINE-UNRESOLVED\] (the baseline |cannot find the commit that introduced)/) sub(/\[SLH-BASELINE-UNRESOLVED\] /, "")
         if ($0 ~ /^trunk-audit\.sh: \[SLH-ROLES-SHAPE\] (\.claude\/sdd\.json has a "roles" value that is not an object|no role paths recorded in)/) sub(/\[SLH-ROLES-SHAPE\] /, "")
         if (match($0, /[.?!] [A-Z("]/)) $0 = substr($0, 1, RSTART)
         if ((i = index($0, "; ")) > 0) $0 = substr($0, 1, i - 1)
         sub(/\.$/, "")
       }
       /\[(SLH|SH|SP|SR|CM|FC|MP|ST)-[A-Z0-9-]+\]/ || /^VIOLATION / {
         sub(/, so merge each branch on its own/, "")
         sub(/secret-shaped string \([^)]*\)/, "secret-shaped string")
         if (match($0, /[.?!] [A-Z("]/)) $0 = substr($0, 1, RSTART)
         if ((i = index($0, "; ")) > 0) $0 = substr($0, 1, i - 1)
         sub(/\.$/, "")
       }
       { print }' "$1" > "$1.nl" && mv "$1.nl" "$1"
}
norm_next_line_str() { # norm_next_line_str <text> -> the text, normalised as norm_next_line does
  local f; f="$(mktemp "${TMPDIR:-/tmp}/setlist-nl.XXXXXX")" || { printf '%s' "$1"; return 0; }
  printf '%s\n' "$1" > "$f"; norm_next_line "$f"; cat "$f"; rm -f "$f"
}
# THE FRAME WORD IS NOT A VERDICT (spec 0157). The generation differentials in
# shards 14 and 17 compare the trunk audit's WHOLE report across two generations
# of its own bytes, and since 2.10.0 the header's since: line says whether the
# frame was DECLARED in .claude/sdd.json or is the DEFAULT one, which an older
# generation cannot print. The word is normalised out of BOTH sides so those
# comparisons stay about the walk and its verdicts, which is what they claim;
# every other byte of the report compares as before, the since: line's own
# commit and subject included, and no verdict, count or code is touched here.
# Since spec 0212 the trunk: line ends in "   config: <commit> | working tree",
# which names the configuration the audit read and which an older generation
# cannot print either; it is normalised out of both sides the same way.
# Since spec 0226 the since: line ends in ", row F<n>", the row of the trunk table's table F the walk
# took, which no older generation prints: the declared delta, removed from both sides first (AUDIT_ROW_F_SED).
# Since spec 0233 a push that replays the record of commits audited clean ends that line in "(N replayed from this
# clone's record)", the second declared delta, removed with the row and nothing else.
# Since spec 0237 (fix round 5, the validator C49 item 2c and 2d) the git reads the audit parses pin their rendering
# (--no-renames, --no-show-signature, --no-color, log.diffMerges and the text pins of the page diff), and a refusal
# that quotes a failed read quotes them; no older generation prints them. The third declared delta removes exactly
# those pins from a quoted git argv, in the same expression, and nothing else.
# The fourth declared delta: the first line of the audit names the instance by its directory, where an older
# generation printed its whole path; a header that is one path keeps its last component, on both sides.
AUDIT_ROW_F_SED='s/^\(  since: .*\), row F[0-9][0-9]*\( ([0-9][0-9]* replayed from this clone.s record)\)\{0,1\}$/\1/;s/ -c log[.]diffMerges=first-parent log / log /g;s/ log --no-show-signature --no-color / log /g;s/ -z --no-renames --format=/ -z --format=/g;s/ diff --no-renames -z / diff -z /g;s/ diff --no-color --no-ext-diff --no-textconv --text / diff /g;s/^trunk audit: [^ ]*\/\([^ /]*\)$/trunk audit: \1/'
norm_baseline_frame() { # norm_baseline_frame <file>  (rewritten in place)
  sed -e "$AUDIT_ROW_F_SED" -e 's/^\(  since: .*\) (declared)$/\1/' -e 's/^\(  since: .*\) (default)$/\1/' \
      -e 's/^\(  trunk: .*\)   config: [^ ]*\( tree\)\{0,1\}$/\1/' "$1" > "$1.frame" \
    && mv "$1.frame" "$1"
}
norm_baseline_frame_str() { # norm_baseline_frame_str <string> -> the normalised string on stdout
  printf '%s\n' "$1" | sed -e "$AUDIT_ROW_F_SED" -e 's/^\(  since: .*\) (declared)$/\1/' -e 's/^\(  since: .*\) (default)$/\1/' \
      -e 's/^\(  trunk: .*\)   config: [^ ]*\( tree\)\{0,1\}$/\1/'
}
# THE CODES ARE NOT A VERDICT (spec 0184). Since plugin 2.12.0 every refusal the
# trunk audit prints carries a code, and the nine that printed a sentence alone
# gained one ahead of the sentence, which an older generation cannot print. The
# generation differentials compare the audit's WHOLE report, so these nine codes,
# exactly as spelled and only where they follow a VIOLATION line's commit, are
# removed from BOTH sides; the sentence, the commit, every count and every other
# code compare as before.
AUDIT_CODES_0184_RE='^(VIOLATION [0-9a-f]+  )\[SLH-(PARENTLESS-COMMIT|DIRECT-COMMIT|UNSPECCED-MERGE|SPEC-DUPLICATE|CLOSES-NO-SPEC-FILE|CLOSE-INCOMPLETE|MERGE-INCOMPLETE|CLOSES-NO-SPEC|MERGE-INJECTED-FILE)\] '
norm_audit_codes() { # norm_audit_codes <file>  (rewritten in place)
  sed -E -e "s/$AUDIT_CODES_0184_RE/\\1/" "$1" > "$1.codes" && mv "$1.codes" "$1"
}
norm_audit_codes_str() { # norm_audit_codes_str <string> -> the normalised string on stdout
  printf '%s\n' "$1" | sed -E -e "s/$AUDIT_CODES_0184_RE/\\1/"
}
# THE FROZEN GENERATION'S BROKEN-PIPE LINE (spec 0180, E-l of 0173 as the validator placed it). The
# vendored generations under test/fixtures/pre-*-hooks/ keep h5's printf-into-grep class (0169 and 0173
# removed it from THIS tree), and under load bash prints "<file>: line N: printf: write error: Broken
# pipe" into their 2>&1 capture, so a differential comparing them byte for byte with today's output
# differs by that one line (eight sightings, the last at e1aee07). The fixtures' bytes cannot move, so
# the four differentials drop that diagnostic from the FROZEN side's capture only. Never call these on
# today's side: the class is gone there, and its return must stay red.
FROZEN_SIGPIPE_RE='^.*: line [0-9][0-9]*: [a-z][a-z]*: write error: Broken pipe$'
norm_frozen_sigpipe() { # norm_frozen_sigpipe <file>  (rewritten in place; the frozen side only)
  grep -v -e "$FROZEN_SIGPIPE_RE" "$1" > "$1.sigpipe"; mv "$1.sigpipe" "$1"
}
norm_frozen_sigpipe_str() { # norm_frozen_sigpipe_str <string> -> the string without the line (the frozen side only)
  printf '%s\n' "$1" | grep -v -e "$FROZEN_SIGPIPE_RE"
}
norm_escape_coaching_str() { # norm_escape_coaching_str <string> -> the normalised string on stdout
  local f; f="$(mktemp "${TMPDIR:-/tmp}/setlist-norm.XXXXXX")"
  printf '%s' "$1" > "$f"; norm_escape_coaching "$f"; cat "$f"; rm -f "$f"
}

# --- the shard guards --------------------------------------------------------
#
# shard_region <id>  opens region <id>; true when this shard owns it.
# shard_region_end   closes the open region and reports its own denominator.
#
# Assignment is round-robin over the order regions are REACHED, which needs no
# weights file to keep true. The balance it produces is measured and recorded in
# spec 0127 rather than assumed: a partition whose balance nobody measured is
# how a four-way split turns into a three-way one.
shard_region() { # shard_region <id>
  shard_region_end
  # Under --smoke a region outside the smoke manifest is not REACHED at all: it is
  # neither counted nor reported, exactly as if the manifest did not name it.
  if [[ "$SMOKE" -eq 1 ]]; then case "$SMOKE_SET" in *" $1 "*) ;; *) return 1 ;; esac; fi
  if [[ "$SELECT" -eq 1 ]]; then case "$SELECT_SET" in *" $1 "*) ;; *) return 1 ;; esac; fi
  SHARD_IDX=$((SHARD_IDX + 1))
  case "$SHARD_SKIP" in *" $1 "*) return 1 ;; esac
  if [[ "$SHARD_N" -eq 0 ]] || [[ "$SHARD_OWNED" == *" $1 "* ]]; then
    SHARD_OPEN="$1"; SHARD_OPEN_PASSED="$PASSED"; SHARD_OPEN_FAIL="$FAIL"; SHARD_OPEN_SKIPPED="$SKIPPED"
    SHARD_OPEN_WORK="$(ls -A "$WORK" 2>/dev/null)"
    return 0
  fi
  return 1
}

# The per-region denominator is printed whether or not the region asserted
# anything, and a region that ran and asserted NOTHING is a finding rather than
# a blank: it is the vacuous-comparison shape this file exists to hunt, one
# level up. The aggregator refuses on it.
shard_region_end() {
  [[ -n "$SHARD_OPEN" ]] || return 0
  printf '__REGION__ %s %d %d %d\n' "$SHARD_OPEN" \
    "$((PASSED - SHARD_OPEN_PASSED))" "$((FAIL - SHARD_OPEN_FAIL))" "$((SKIPPED - SHARD_OPEN_SKIPPED))"
  # A CLOSED REGION'S FIXTURES ARE REMOVED (spec 0173). Every entry of $WORK that
  # appeared while the region ran is deleted here. That is safe by the rule that
  # licenses a region at all: nothing outside it may depend on a fixture it builds,
  # which the --skip-region independence run proves. And it is needed: an unsharded
  # suite kept every fixture until it exited (371 MB at its peak), and the mutation
  # check runs nine of them at once on the Linux runner's 3.9 GB /tmp tmpfs, which
  # filled (measured: a 3 GB tmpfs full at its peak, the control failing 263 of 1794
  # on write errors, the same shape CI read at 1968dea, 341ac6a and 8b1f474).
  local __e
  while IFS= read -r __e; do
    [[ -n "$__e" ]] || continue
    rm -rf "${WORK:?}/$__e"
  done <<< "$(awk 'NR == FNR { seen[$0] = 1; next } !($0 in seen)' <(printf '%s\n' "$SHARD_OPEN_WORK") <(ls -A "$WORK" 2>/dev/null))"
  SHARD_OPEN=""; SHARD_OPEN_WORK=""
  return 0
}

# --- fixtures ----------------------------------------------------------------

git_init() { # git_init <dir> [trunk]
  local d="$1" trunk="${2:-main}"
  mkdir -p "$d"
  git -C "$d" init -q
  git -C "$d" symbolic-ref HEAD "refs/heads/$trunk"
  git -C "$d" config user.email "tests@example.invalid"
  git -C "$d" config user.name "Setlist Tests"
  git -C "$d" config commit.gpgsign false
  # An initial commit is mandatory: on an unborn HEAD `git diff --cached`
  # behaves differently and produces false ALLOWs that look like gate bugs.
  printf 'seed\n' > "$d/seed.txt"
  git -C "$d" add seed.txt
  git -C "$d" commit -qm "seed"
}

sdd_json() { # sdd_json <dir> [scaffolded] [trunk] [gate_command]
  local d="$1" scaffolded="${2:-true}" trunk="${3:-main}" gate="${4:-true}"
  mkdir -p "$d/.claude"
  cat > "$d/.claude/sdd.json" <<EOF
{
  "scaffolded": $scaffolded,
  "trunk": "$trunk",
  "gate_command": "$gate",
  "scans": { "emdash": true },
  "roles": { "src": "src", "tests": "tests" }
}
EOF
}

# WHAT A CASE FEEDS A HOOK (spec 0291, gap 6): a case feeds a hook the input its real caller gives it, and one that does
# not says why on the line above it. Claude Code sends every hook its session, its working directory and the name of
# the event; git sends pre-push one line for each ref, with ids it holds; the scan hands its reader added lines, each
# with the "+" of the diff. The builders below give the part a case is about, and hook_full the fields every payload
# carries: what the payload already names stands, and a payload that is no JSON object is handed on as it is. A payload
# from bash_payload or hook_payload names the directory of the suite, since the two hooks it goes to read no cwd.
hook_full() { # hook_full <working directory> <payload> -> HOOK_IN; no tool runs, so a broken toolchain under test cannot reach it
  local d="${1//\\/\\\\}" pre="" ev=Stop; d="${d//\"/\\\"}"; d="${d//$'\n'/\\n}"; HOOK_IN="$2"
  [[ "$2" == "{"*"}" ]] || return 0
  case "$2" in *'"tool_name"'*) ev=PreToolUse ;; *'"source"'*) ev=SessionStart ;; esac
  [[ "$2" == *'"session_id"'* ]] || pre="$pre\"session_id\":\"0291\",\"transcript_path\":\"/tmp/0291.jsonl\","
  [[ "$2" == *'"cwd"'* ]] || pre="$pre\"cwd\":\"$d\","
  [[ "$2" == *'"hook_event_name"'* ]] || pre="$pre\"hook_event_name\":\"$ev\","
  [[ "$2" != "{}" ]] || pre="${pre%,}"
  HOOK_IN="{$pre${2#?}"
}
hook_in() { local p; p="$(cat)"; hook_full "$1" "$p"; printf '%s' "$HOOK_IN"; } # hook_in <working directory>: hook_full on a pipe

# A PreToolUse payload for the Bash matcher. jq builds it so quoting in the
# command survives exactly as the harness would deliver it.
bash_payload() { # bash_payload <command>
  hook_full "$PWD" "$(jq -nc --arg c "$1" '{tool_name:"Bash", tool_input:{command:$c}}')"; printf '%s\n' "$HOOK_IN"
}

edit_payload() { # edit_payload <file_path>
  jq -nc --arg p "$1" '{tool_name:"Edit", tool_input:{file_path:$p}}'
}

write_payload() { # write_payload <file_path> <working directory>
  hook_full "$2" "$(jq -nc --arg p "$1" '{tool_name:"Write", tool_input:{file_path:$p, content:"x"}}')"; printf '%s\n' "$HOOK_IN"
}

hook_payload() { # hook_payload <source>
  hook_full "$PWD" "$(jq -nc --arg s "$1" '{hook_event_name:"SessionStart", source:$s}')"; printf '%s\n' "$HOOK_IN"
}

# --- running hooks -----------------------------------------------------------

HOOK_OUT=""
HOOK_RC=0

# A PERMISSION FIXTURE THAT CANNOT ARM ITSELF MUST NOT REPORT A PASS (V1b).
#
# Three fixtures in this file make a directory unreadable with `chmod 000` or
# `chmod 300` and then assert that the code REFUSES rather than vouching for what
# it cannot see. `chmod` is a no-op against uid 0, which a cold container
# typically runs as, so on those hosts the directory stayed readable, the
# refusal never fired, and the assertion failed for a fixture reason while
# looking like a real defect. A remote session reported exactly that: `808/1` on
# `refresh R9c` in a container, against a tree this host runs green.
#
# The guard asks whether the restriction ACTUALLY BIT rather than asking who we
# are. That is deliberate and it is the stronger question: uid 0 is only the
# common reason chmod does nothing, and a filesystem mounted without permission
# support, an ACL, or a container's user namespace produce the same no-op
# without producing uid 0. Testing the effect covers all of them, and it cannot
# drift from the thing it is a proxy for, because it is not a proxy.
#
# It SKIPS LOUDLY rather than refusing to run the whole suite: these are three
# assertions out of hundreds, the rest are perfectly meaningful as root, and
# refusing outright would make the suite unrunnable in exactly the environment
# CI containers use. The skip names the reason so it can never be read as a pass.
# THE PROBE IS A SHELL BUILTIN, NOT `ls`, AND THAT WAS MEASURED RATHER THAN
# ASSUMED. The first cut asked `ls "$dir" >/dev/null 2>&1`. On this development
# machine `ls` is a replacement that prints "Permission denied ... code: 13" and
# EXITS 0, so the probe concluded the chmod had not bitten, and all three
# assertions would have skipped silently on the one host that can actually run
# them. A guard against a silent pass that introduces a silent pass is worth
# catching, and only running it caught it.
#
# `[ -r ] && [ -x ]` is a bash builtin, so it depends on no external tool, and it
# is the SAME predicate hooks_layer_is_ours uses to decide it cannot vouch for a
# directory. Asking the code's own question is what makes this a precondition
# check rather than a second opinion. As root, access(2) succeeds on both
# regardless of mode, which is exactly the case that must skip.
perm_fixture_bites() { # perm_fixture_bites <path> <label> -> 0 when the chmod really restricts
  if [[ -r "$1" && -x "$1" ]]; then
    skip "$2: SKIPPED, chmod does not restrict this process here (uid $(id -u)), so the fixture cannot arm its own precondition and a pass would be unearned"
    return 1
  fi
  return 0
}

run_hook() { # run_hook <hook-file> <project-dir> <payload>
  suite_hook_start
  hook_full "$2" "$3"
  HOOK_OUT="$(printf '%s' "$HOOK_IN" | CLAUDE_PROJECT_DIR="$2" bash "$1" 2>/dev/null)"
  HOOK_RC=$?
  suite_hook_stop
}

# THE FIXTURE BINS HOLD ONE-LINE WRAPPER SCRIPTS, NOT LINKS (spec 0168, item 9;
# spec 0165's E-8, ruled into 0168). Each entry execs the real tool by its
# absolute path. A symlink cannot carry a tool under Git Bash on Windows: the
# default `ln -s` copies, and a copied or natively linked bash.exe resolves its
# DLLs from the link's directory and exits 127, so the committed harness
# stopped at case 35 there ("harness error: the broken-git stub is not on the
# fixture PATH"). A name that is not a path (a builtin such as printf) makes no
# entry, as the dangling link it used to make was never runnable. On every
# platform the entry is the same tool under the same name, one exec later; the
# broken-tool builder still removes an entry before writing its stub, so no
# write can reach the real binary. What a wrapper cannot do on Windows is stand
# in for the sh that Git for Windows starts a hook through: that residue is
# 0179's (spec 0168, E-f), measured on the probe machine.
#
# A TOOL THE NAME RESOLVES TO MAY ITSELF BE A WRAPPER that runs the next tool of
# its name found on PATH. Inside a closed fixture PATH the only such tool is the
# entry written here, so a plain exec would loop in one process forever. Where
# the resolved target is a script (it opens with a shebang), the entry runs it
# with the PATH in force when the entry was written, so the wrapper finds what it
# would have found; a binary target keeps the plain exec. The wrapper stays in
# the chain: nothing here skips it or resolves past it.
setlist_wrap_bin() { # setlist_wrap_bin <absolute-tool-path> <entry>
  local wb_head wb_path
  case "$1" in
    /*)
      wb_head="$(LC_ALL=C head -c 2 "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')"
      if [ "$wb_head" = 2321 ]; then
        wb_path="$(printf '%s' "$PATH" | sed "s/'/'\\\\''/g")"
        printf '#!/bin/sh\nPATH='"'"'%s'"'"'\nexport PATH\nexec "%s" "$@"\n' "$wb_path" "$1" > "$2" && chmod +x "$2"
      else
        printf '#!/bin/sh\nexec "%s" "$@"\n' "$1" > "$2" && chmod +x "$2"
      fi ;;
    *) return 0 ;;
  esac
}


# FROZEN GENERATIONS READ JQ THE WAY THIS TREE DOES (spec 0179). A native jq on Windows
# ends lines in CRLF, and the generations a differential freezes (v1.14, the pre-record
# hooks) predate the probe that reads it through -b, so on Windows they read "src\r"
# and the differential would compare jq's line ending rather than their logic. Where
# jq writes CRLF, LF_JQ_BIN holds a jq that runs the real one with -b and its arguments
# unconverted, and lf_jq runs one command with it first on PATH; elsewhere lf_jq runs
# the command as it is. Both generations of a differential go through it.
LF_JQ_BIN=""
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in
  *$'\r'*)
    LF_JQ_BIN="$WORK/lf-jq-bin"; mkdir -p "$LF_JQ_BIN"
    printf '#!/usr/bin/env bash\nMSYS2_ARG_CONV_EXCL="*" exec "%s" -b "$@"\n' "$(command -v jq)" > "$LF_JQ_BIN/jq"
    chmod +x "$LF_JQ_BIN/jq" ;;
esac
lf_jq() { if [[ -n "$LF_JQ_BIN" ]]; then PATH="$LF_JQ_BIN:$PATH" "$@"; else "$@"; fi; }

# A PERMISSION FIXTURE MEASURES ITS CONDITION (spec 0179). A case about a file that cannot
# be read, or a directory that cannot be written, is only evidence where the denial holds,
# and root writes through a read-only mode bit. On NTFS a mode bit denies nothing, and an
# ACL deny was measured as no substitute: an administrator's session reads and writes past
# it (MSYS opens files with backup semantics), and for the CI runner's service account the
# same deny on a repository's root also stopped git reading the repository (CI run
# 36659509210: the audit refused "the recorded trunk main does not resolve" and the scope
# hook fell silent), so it cannot isolate the one condition a case is about. perm_deny
# applies chmod; perm_holds probes whether the denial took; a case runs only where it did,
# and says SKIPPED with the reason elsewhere, never a pass it did not measure.
perm_deny() { # perm_deny <path> <W|R>
  if [[ "$2" == W ]]; then chmod a-w "$1" 2>/dev/null; else chmod 000 "$1" 2>/dev/null; fi
  return 0
}
perm_undeny() { return 0; } # perm_undeny <path>: nothing to undo beyond the caller's own chmod
perm_holds() { # perm_holds <path> <W|R> -> rc 0 when the denial really holds for this process
  if [[ "$2" == W ]]; then
    if ( : > "$1/.setlist-perm-probe.$$" ) 2>/dev/null; then rm -f "$1/.setlist-perm-probe.$$"; return 1; fi
    return 0
  fi
  ! cat "$1" >/dev/null 2>&1
}
# THE PUBLIC README IS READ BY ITS SOURCE NAME ONLY (spec 0192, item 3). The shipped tree names
# no path to its own README: a script that names a file which shows an image is, to the
# directory's reading, a script that could reach the image. In this repository the public
# README is publish/README.public.md; in the export publish/ is not carried, and the shipped
# README is that file byte for byte, copied and checked by the export. So a case reading it
# asks public_readme first, which says SKIPPED with the reason where the source is absent:
# a skip is printed and counted as a skip, never as a pass.
PUBLIC_README="$SUITE_ROOT/publish/README.public.md"
public_readme() { # public_readme <case> -> 0 when the source README is here; else SKIPPED, 1
  [[ -f "$PUBLIC_README" ]] && return 0
  skip "$1: SKIPPED, the public README is read by its source name, publish/README.public.md, which this tree, the export, does not carry; the shipped copy is that file byte for byte, which the export makes and checks"
  return 1
}
PERM_WHY="the mode bit does not deny this account here (root, or NTFS, where chmod denies nothing), so the case would measure nothing"
LINK_WHY="this account cannot create a symbolic link here (Windows grants the right to administrators, or under Developer Mode), so the case would measure nothing"

# A FILE-NAME FIXTURE MEASURES ITS NAME (spec 0179). An NTFS name cannot carry \ / : * ? " < > |
# or a control character: MSYS stores most of them as private-use characters, which git.exe
# reads as another name, and \ is a separator there. name_holds says whether a file created
# here under a name reaches git byte for byte; a case built on such a name runs only where
# it does, and says SKIPPED with the reason elsewhere.
name_holds() { # name_holds <file name> -> rc 0 when git records a file of that name as typed
  local d="$WORK/.name-probe.$$" got
  rm -rf "$d"; mkdir -p "$d" && git -C "$d" init -q 2>/dev/null || { rm -rf "$d"; return 1; }
  ( : > "$d/$1" ) 2>/dev/null || { rm -rf "$d"; return 1; }
  git -C "$d" add -A >/dev/null 2>&1
  got="$(git -C "$d" ls-files -z 2>/dev/null | tr -d '\000')"
  rm -rf "$d"
  [[ "$got" == "$1" ]]
}
NAME_WHY="this filesystem cannot hold the name as typed (on NTFS no name carries a backslash, a colon, a quote, < > | * ? or a control character), so git would read another name"

# A NAME GIT FOR WINDOWS REFUSES IS READ AS ITS REFUSAL (spec 0212, the validator's x64 reading on
# 8bcc7ec0). Under MSYS or Cygwin a name carrying a control character or a backslash never reaches
# a hook: through the index git refuses it ("Invalid path", exit 128), and a file made on disk under
# it reaches git as another name (MSYS maps a control character to a private-use character; a
# backslash is a separator), so no byte 0x01 to 0x1F arrives. 0x7F is NOT refused: the x64 reading on
# 40694e8c (the PC, 2026-11-05T23:13Z) read git for Windows take a DEL name into the index at rc 0 and
# the byte reach git on disk, so a DEL name reaches the hooks there as on POSIX and its case runs the
# shared expectation (spec 0220, fix round 10). A case whose predicate needs a name git for Windows
# refuses asserts both readings there, and says the hook predicate SKIPPED with the reason.
platform_name_case() { # platform_name_case <case> <file name>: ok when the index refuses the name and the disk route carries no control byte
  local d="$WORK/.name-refuse.$$" blob out rc nctl
  rm -rf "$d"; mkdir -p "$d" && git -C "$d" init -q 2>/dev/null || { rm -rf "$d"; bad "$1" "the probe repository did not build"; return; }
  blob="$(git -C "$d" hash-object -w --stdin < /dev/null)"
  out="$(git -C "$d" update-index --add --cacheinfo "100644,$blob,$2" 2>&1)"; rc=$?
  mkdir -p "$d/$(dirname -- "$2")" 2>/dev/null; ( : > "$d/$2" ) 2>/dev/null
  git -C "$d" add -A >/dev/null 2>&1
  nctl="$(git -C "$d" diff --cached --name-only -z 2>/dev/null | LC_ALL=C tr -cd '\001-\037\177' | wc -c | tr -d ' ')"
  rm -rf "$d"
  if [[ "$rc" -eq 128 && "$out" == *'Invalid path'* && "$nctl" == 0 ]]; then
    skip "$1: SKIPPED for the hook predicate, git for Windows refuses the name (the index: Invalid path, exit 128; on disk: no control byte reaches git), so no hook can be handed it"
  else
    bad "$1: git for Windows refuses the name (the index: Invalid path, exit 128; on disk: no control byte reaches git)" "index rc=$rc: $(head -n1 <<< "$out" | cut -c1-160); control bytes reaching git on disk: $nctl"
  fi
}

# Same, with jq removed from PATH. A scratch bin holding wrappers for the tools
# the hooks legitimately use is more portable than uninstalling jq.
NOJQ_BIN="$WORK/nojq-bin"
build_nojq_bin() {
  mkdir -p "$NOJQ_BIN"
  local t p
  for t in bash sh git grep sed awk cat head tail od tr wc cut sort uniq \
           printf env dirname basename mkdir rm cp mv ls chmod date mktemp; do
    p="$(command -v "$t" 2>/dev/null || true)"
    [[ -n "$p" ]] && setlist_wrap_bin "$p" "$NOJQ_BIN/$t"
  done
  if [[ -e "$NOJQ_BIN/jq" ]]; then
    printf 'harness error: jq leaked into the no-jq PATH\n' >&2
    exit 2
  fi
}

run_hook_nojq() { # run_hook_nojq <hook-file> <project-dir> <payload>
  suite_hook_start
  hook_full "$2" "$3"
  HOOK_OUT="$(printf '%s' "$HOOK_IN" | PATH="$NOJQ_BIN" CLAUDE_PROJECT_DIR="$2" bash "$1" 2>/dev/null)"
  HOOK_RC=$?
  suite_hook_stop
}

# And the state build_nojq_bin cannot express (leg 4, F1): a jq that is PRESENT
# and does not run. Unlinking jq from PATH tests one failure mode and the guards
# were written against exactly that one, so a jq that exists and exits nonzero
# walked past `command -v jq` and made two governing gates allow in silence.
#
# A fixture that cannot express a failure is not evidence against it, which this
# suite has now written down three times about three different fixtures.
BROKENJQ_BIN="$WORK/brokenjq-bin"
build_brokenjq_bin() {
  mkdir -p "$BROKENJQ_BIN"
  local t p
  for t in bash sh git grep sed awk cat head tail od tr wc cut sort uniq \
           printf env dirname basename mkdir rm cp mv ls chmod date mktemp; do
    p="$(command -v "$t" 2>/dev/null || true)"
    [[ -n "$p" ]] && setlist_wrap_bin "$p" "$BROKENJQ_BIN/$t"
  done
  # The failure a broken dynamic link actually produces: a message on stderr and
  # a nonzero status, with nothing on stdout.
  printf '#!/bin/sh\necho "jq: error while loading shared libraries: libonig.so.5" >&2\nexit 127\n' > "$BROKENJQ_BIN/jq"
  chmod +x "$BROKENJQ_BIN/jq"
  # The fixture proves itself before anything is asserted with it: a stub that
  # accidentally worked would make every case below pass for the wrong reason.
  if PATH="$BROKENJQ_BIN" command -v jq >/dev/null 2>&1; then :; else
    printf 'harness error: the broken-jq stub is not on the fixture PATH\n' >&2
    exit 2
  fi
  if PATH="$BROKENJQ_BIN" jq --version >/dev/null 2>&1; then
    printf 'harness error: the broken-jq stub RUNS, so it does not test a broken jq\n' >&2
    exit 2
  fi
}

run_hook_brokenjq() { # run_hook_brokenjq <hook-file> <project-dir> <payload>
  suite_hook_start
  hook_full "$2" "$3"
  HOOK_OUT="$(printf '%s' "$HOOK_IN" | PATH="$BROKENJQ_BIN" CLAUDE_PROJECT_DIR="$2" bash "$1" 2>/dev/null)"
  HOOK_RC=$?
  suite_hook_stop
}

# THE SAME TRICK, FOR THE REST OF THE TOOLCHAIN (v1.7 gate, adversarial review F2).
#
# jq was the only dependency anyone probed, and close-gate.sh:133-145 states the
# rule in general terms ("A gate whose lexer can fail must not treat lexer
# failure as a clean parse") while implementing it for exactly one tool. Break
# awk, sed, tr or grep instead and both Bash gates ALLOWED in silence, because
# CMD_NORM came back empty and the applicability grep then matched nothing:
# absence read as "nothing to govern", which is the 1.0.8 macOS fail-open exactly.
BROKENTOOL_BIN="$WORK/brokentool-bin"
build_brokentool_bin() { # build_brokentool_bin <tool-to-break>
  local broken="$1" t p
  rm -rf "$BROKENTOOL_BIN"; mkdir -p "$BROKENTOOL_BIN"
  for t in bash sh git jq grep sed awk cat head tail od tr wc cut sort uniq \
           printf env dirname basename mkdir rm cp mv ls chmod date mktemp; do
    p="$(command -v "$t" 2>/dev/null || true)"
    [[ -n "$p" ]] && setlist_wrap_bin "$p" "$BROKENTOOL_BIN/$t"
  done
  # The entry for the tool under test is REMOVED before the stub is written (a
  # wrapper script since spec 0168, a symlink before it). With a symlink, the
  # redirection followed the link and wrote through it to
  # the real binary on the system PATH: the first draft tried to overwrite
  # /usr/bin/awk and was saved by file permissions rather than by design. The
  # self-check below is what surfaced it, by reporting that the stub still ran.
  rm -f "$BROKENTOOL_BIN/$broken"
  printf '#!/bin/sh\necho "%s: error while loading shared libraries: lib.so.1" >&2\nexit 127\n' \
    "$broken" > "$BROKENTOOL_BIN/$broken"
  chmod +x "$BROKENTOOL_BIN/$broken"
  # The fixture proves itself in BOTH directions before anything is asserted with
  # it, because a stub that accidentally worked would make every case below pass
  # for the wrong reason, and a PATH missing the OTHER tools would make them all
  # deny for the wrong reason.
  if ! PATH="$BROKENTOOL_BIN" sh -c "command -v $broken" >/dev/null 2>&1; then
    printf 'harness error: the broken-%s stub is not on the fixture PATH\n' "$broken" >&2; exit 2
  fi
  if PATH="$BROKENTOOL_BIN" sh -c "printf x | $broken --version" >/dev/null 2>&1; then
    printf 'harness error: the broken-%s stub RUNS, so it tests nothing\n' "$broken" >&2; exit 2
  fi
  # ... and every OTHER tool in the shim still works.
  for t in awk sed tr grep jq git; do
    [[ "$t" == "$broken" ]] && continue
    if ! PATH="$BROKENTOOL_BIN" sh -c "command -v $t" >/dev/null 2>&1; then
      printf 'harness error: %s is missing from the shim while breaking %s\n' "$t" "$broken" >&2; exit 2
    fi
  done
}

run_hook_brokentool() { # run_hook_brokentool <hook-file> <project-dir> <payload>
  suite_hook_start
  hook_full "$2" "$3"
  HOOK_OUT="$(printf '%s' "$HOOK_IN" | PATH="$BROKENTOOL_BIN" CLAUDE_PROJECT_DIR="$2" bash "$1" 2>/dev/null)"
  HOOK_RC=$?
  suite_hook_stop
}

# --- assertions --------------------------------------------------------------

expect_deny() { # expect_deny <name> <substring>
  local name="$1" want="$2" decision reason
  if [[ "$HOOK_RC" -ne 0 ]]; then
    bad "$name" "expected rc 0 (deny is delivered in JSON, not an exit code), got $HOOK_RC"
    return
  fi
  if ! printf '%s' "$HOOK_OUT" | jq -e . >/dev/null 2>&1; then
    bad "$name" "stdout is not valid JSON: ${HOOK_OUT:-<empty>}"
    return
  fi
  decision="$(printf '%s' "$HOOK_OUT" | jq -r '.setlistAdvisory.verdict // .hookSpecificOutput.permissionDecision // empty')"
  if [[ "$decision" != "deny" ]]; then
    bad "$name" "expected permissionDecision deny, got '${decision:-<none>}'"
    return
  fi
  reason="$(printf '%s' "$HOOK_OUT" | jq -r '.setlistAdvisory.reason // .hookSpecificOutput.permissionDecisionReason // empty')"
  case "$reason" in
    *"$want"*) ok "$name" ;;
    *) bad "$name" "deny reason does not mention '$want': $reason" ;;
  esac
}

expect_allow() { # expect_allow <name>
  if [[ "$HOOK_RC" -ne 0 ]]; then
    bad "$1" "expected rc 0, got $HOOK_RC"
  elif [[ -n "$HOOK_OUT" ]]; then
    bad "$1" "expected no stdout (allow is silence), got: $HOOK_OUT"
  else
    ok "$1"
  fi
}

expect_context() { # expect_context <name> <substring>
  local name="$1" want="$2" ctx
  if ! printf '%s' "$HOOK_OUT" | jq -e . >/dev/null 2>&1; then
    bad "$name" "stdout is not valid JSON: ${HOOK_OUT:-<empty>}"
    return
  fi
  ctx="$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')"
  case "$ctx" in
    *"$want"*) ok "$name" ;;
    *) bad "$name" "additionalContext does not mention '$want': $ctx" ;;
  esac
}

if [[ "$ROOT" == "$SUITE_ROOT" ]]; then
  printf 'Setlist hook suite\nroot: %s\n\n' "$ROOT"
else
  printf 'Setlist hook suite\nroot: %s\nplugin root: %s\n\n' "$SUITE_ROOT" "$ROOT"
fi
build_nojq_bin
build_brokenjq_bin


# --- the hole ledger, read by name from THIS file (gate 5g, I4) ----------------

# --- THE HOLE LEDGER ---------------------------------------------------------
#
# Docs-tree lockstep, the honest version. Every entry in the public README's
# "Known limitations" appears here EXACTLY ONCE, with one of two dispositions:
#
#   asserted:    a test below pins it, so the day the hole closes the suite
#                fails and tells us the docs are now wrong.
#   unassertable: it cannot be exercised from a bash suite, with the reason
#                and the manual procedure that would check it. These become
#                the human pre-release checklist rather than silently
#                vanishing.
#
# publish-setlist.sh refuses to export when a README bullet is missing from
# this ledger or a ledger line names no README bullet. Counting was the first
# design and it was too crude: it could be satisfied by asserting the easy
# holes twice while an unassertable one went unrecorded.
#
# LEDGER-BEGIN
# hole: The session layer persuades; its one deny is a nudge a crafted command passes. | asserted | merged 2.13.0 (spec 0194) from five rows: four asserted, "The session layer's one hard deny is defeated by ordinary variable expansion, so read it as a nudge and never as a boundary.", "The session layer's one command reader is a frozen text parser, and a short list of spellings reads a command wrongly." (the lexer's digest, the bypass deny region), "The session layer's one deny stops a command that disarms the hooks for its own run; a persistent change to `core.hooksPath` or `merge.ff`, and a fresh clone, are reported at the next session start and refused by nothing." (armed check 1 and its siblings) and "The Bash escape hatch."; and one unassertable, "A timed-out hook is a skipped gate." (harness behaviour, verified live 2026-07-25; since 2.13.0 the bypass deny blocks on failure, its settings key asserted by region onfailure-0194 and measured live 2026-10-14, row H17 of the compatibility table); merged 2.19.0 (spec 0245) with the unassertable row "The scope hook's warning reaches the agent, and the agent may proceed anyway: advisories persuade, hooks refuse.", whose reason stands: a property of the MODEL and the HARNESS, not of these bytes: whether an agent heeds a delivered warning is its judgement. The suite asserts the hook EMITS the reason in additionalContext with its code (shard 11, advisory a; shard 15, 0151 P a); the private advisory-visibility probe measures delivery per release, and NOT-SEEN after 2.9.0 is a regression (spec 0151)
# hole: The push-time hooks read only the branch and tag namespaces, so a push to a review-ref namespace is ungoverned by them. | asserted
# hole: The forge check reads what the forge exposes: it governs the merge button only where the trunk requires it, reads the trunk's protection as it stands now, and runs the pull request's own copy of itself. | asserted | merged 2.11.0 (spec 0178) from three asserted rows: "The forge check governs the merge button only where the trunk requires it.", "The forge check reads the trunk's protection as it stands, not as it stood." and "The forge check runs the pull request's own copy of itself, and what makes an edit to it a reviewed change is the forge's code-owner review setting, which the check now reads." (forge check 0160 co1, co3 and co7 (shard 16, spec 0160): the setting off refuses FC-NO-CODE-OWNER-REVIEW under forge custody and is reported under every other; the enforcement-path report (FC-ENFORCEMENT-PATH-TOUCHED) names a pull request's edits under the enforcement directories)
# hole: The CODEOWNERS bridge reads a subset of the file's grammar, and a pattern is a claim about paths. | asserted
# hole: A session killed from outside fires no Stop, and the Stop hook is a nudge, never a lock. | asserted
# hole: `--no-verify` and `SETLIST_SKIP_HOOKS=1` skip the git hooks, the push-time audit included. | asserted | merged 2.11.0 (spec 0178) from two asserted rows: "`--no-verify` skips git hooks" and "The `SETLIST_SKIP_HOOKS=1` escape skips EVERY git hook, `pre-push`'s trunk audit and content scan included."; both rows' cases kept as they stood
# hole: Git hooks are per-clone, and the tracked directory narrows that without closing it. | asserted
# hole: `git merge --ff-only`, `--ff` and `--squash`: a fast-forward fires no merge hook, and squash needs one flag under the stamped setting. | asserted | merged 2.10.0 (spec 0162) with the squash row: git hooks p and q (shard 10), p2 and p3 (shard 11) pin the fast-forward half; git hooks c3 (shard 08) pins the plain --squash refusal under merge.ff=false, and F4 squash (shard 10) the compliant squash close accepted at push
# hole: A declaration is a claim, not a verified fact: the single-parent close arm is as strong as your `Owns:` lines, and the integrity chain as strong as where your signing key lives. | asserted | merged 2.11.0 (spec 0178) from two asserted rows: "The close audit's single-parent arm is as strong as your declarations, and a declaration is a claim, not a verified fact." and "The headless integrity chain is only as strong as where your signing key lives, and a key your build can reach is not custody."
# hole: The close review is a second model on your own account: it shares the builder's blind spots on taste, not on bytes, so its block is a verdict per criterion and never a grade. | unassertable | a property of the MODEL and the ACCOUNT, not of these bytes: whether a reviewer on the builder's account reads well is its judgement. The mechanical half is asserted: the block's shape, the skip by the role paths, the human's token at the cap and the dating by 0175 cr corpus, cr reason, cr dated and cr squash (shard 08, region close-review-0175), the lockstep by cr lockstep (shard 11) and the forge reading by cr forge a and b (shard 16); new 2.11.0 (spec 0175), rule 9's one new bullet, the boundary of the close review
# hole: The set of tested platforms is a list, not a proof. | unassertable | a statement ABOUT the CI matrix rather than about hook behaviour; the matrix in .github/workflows/test.yml is the evidence, and the honest check is reading which platforms it actually runs. Extended 2026-09-02 (spec 0127, backlog KL8, ratified decision 5): the Linux leg now runs this suite a second time under GNU awk, so the list is Linux/mawk, Linux/gawk and macOS/BWK awk, and the public bullet moved with it. Still unassertable here for the same reason. Windows under Git Bash runs the platform smoke at every push, and the full suite on an x64 PC from time to time, not before every release
# hole: Secret and style scanning is best-effort early warning, not a guarantee. | unassertable | the attribute hole narrowed 2.11.0 (spec 0173, item 5): 0173 text a and b (shard 10, region text-attr-0173) assert a -diff or binary text path is read at commit and push, text c the real-binary control, text d pins the merge-at-push residue; scan cherry a (shard 08) fails the day a cherry-pick is read at commit time, and plus prefix (shard 10) holds that a source line beginning ++ is scanned; the bullet is a statement about a rendering the repository controls and a first-cut pattern set, and each fixed member is asserted by its own case; merged 2.10.0 (spec 0162) with the own-index row, whose cases stay: own index a and b (shard 08, region scan-ref-refusal, spec 0146): a commit through GIT_INDEX_FILE is scanned and refused, and a git -C commit into a nested repository runs that repository's hooks; merged 2.21.0 with the asserted row "The staged-content scans read every staged line unless you scope them.", whose cases stay: kl4-scope-13, kl4-malformed-config and kl4-boundary-traps (shard 13) pin the declared exclusions at both layers, and emdash-switch-0228 (shard 28) pins the em-dash switch
# hole: git allows one `core.hooksPath`, so Setlist runs another hook manager's hooks through its own rather than beside them. | asserted | narrowed 2.11.0 (spec 0173, item 2) from "git allows one `core.hooksPath`, so Setlist cannot coexist with husky, lefthook or pre-commit, and `refresh-instance.sh --apply` now REFUSES rather than displace one silently.": 0173 chain a to h (shard 10, region chain-0173) pin the chain on husky and lefthook layouts; refresh F5, 0157 SD2 control and 0158 stamp g2 pin the refusal kept for a layer the refresh cannot see; armed check 3 (shard 18) pins the session-start report a re-pointed hooksPath gets
# hole: A checkout decides which hooks exist: a branch that does not carry `.githooks/` runs no git hook, and commit and merge time read the checked-out `.claude/sdd.json`. | asserted | narrowed 2.11.0 (spec 0173, item 1) from "A checkout is an enforcement switch: every git hook is inert on a branch without `.claude/sdd.json`.": 0173 switch a (shard 10, region hooks-round11) pins pre-push reading a pushed tip's sdd.json from a checkout without one; 0173 switch d pins the narrowed hole, a checkout of a branch without .githooks/ running no hook; switch c the ungoverned control
# hole: Deliberate evasion: a committer who crafts history to pass the trunk audit can, and the list of known routes is maintained rather than complete. | asserted | merged 2.11.0 (spec 0178) with its routes as sub-items: "Merges crafted to evade the trunk audit can succeed, and the list of known routes is maintained rather than complete." (asserted: chain a (shard 08) and chain d (shard 10) fail the day their route closes; the ordinary-work controls beside them (chain b, c and e) are real and assert that the removed checks stay removed, not that the routes stay open; since 2.11.0 (spec 0173, item 4) the octopus ONTO the trunk, a shape the bullet never named as a route, is refused by name and asserted by 0173 octopus a to f (shard 10, region octopus-0173), and chain d, the octopus INTO a spec branch, still reads its KNOWN HOLE arm); "Sideways routes to the trunk." (asserted: merged 2.10.0 (spec 0162) with three route rows: the pathspec checkout's asserted case, F1-2026 control (shard 09: the injected file without a close is refused); the rebase and reset routes, unassertable since 2.8.0 because their cases drove the close gate deleted in 2.8.0 (spec 0144) and no case drives either route end to end (spec 0146, E-g); the trunk audit refuses all five routes at push); "The trunk audit reports a merge that edits a file outside its conflicts, and cannot tell an edit inside them from conflict resolution." (asserted: narrowed 2.11.0 (spec 0174): the report arm is asserted by 0174 mt a to g (shard 06, region merge-tree-0174), the conflicted-set control by mt b; the residue (an edit inside a conflicted file) is the boundary, and nothing asserts an edit there reads as resolution beyond mt b); the chained route is asserted open by chain a and chain d, the other routes asserted
# hole: The trunk audit's frame is declared in `.claude/sdd.json`, the trunk by name and the baseline by commit, and a declaration is a claim under the same custody as the rest of `.claude/`. | asserted | the name half as before (every hook compares against the recorded trunk); the baseline half, audit.baseline, is pinned by spec 0157's cases in shard 06 (the declared frame read by both readers, the three SLH-BASELINE refusals, a baseline equal to the tip reading clean)
# hole: A diagram check compares a claim to a diff and a lockfile to a command's output; it does not judge whether a drawing is true of the code. | asserted | merged 2.11.0 (spec 0178) with "A drawn name is verified only when it is path-shaped, and everything else is reported rather than checked." (asserted) and "The render check runs where a renderer runs, and the stamped workflow fails its job rather than passing without one." (unassertable: the REFUSAL half is asserted (the forge check refuses a block that does not parse, under a stub parser on PATH); what is unassertable here is the WORKFLOW half, that the stamped renderer step fails its job rather than letting the check pass, because that is a property of a GitHub Actions step and not of these bytes. The stamped workflow's own step verifies its parser in both directions before the check runs, and the release's forge-check run is the evidence); every case of the three rows kept
# hole: One repository is one instance: no gate reads across repositories, and a change that spans them is governed by each repository's own hooks and by a citation no hook verifies. | unassertable | a statement about what no gate reads: every hook, the trunk audit and the forge check read one repository's history, so a one-repository suite cannot drive a cross-repository case; the manual check is a reviewer reading a paired change in both repositories (added 2.14.0, spec 0198, the boundary of the repository split)
# LEDGER-END

# --- the private copy (scripts/private-copy.sh), before the shards ----------
# Every shard that copies a repository on the local disk calls private_copy,
# the plugin's one definition of that copy, rather than spelling it.
# shellcheck source=/dev/null
source "$ROOT/scripts/private-copy.sh"

# --- the shards, in order; the program is their concatenation ---------------
source "$SUITE_DIR/01-session-gates.sh"
source "$SUITE_DIR/02-plugin-version-and-refresh.sh"
source "$SUITE_DIR/03-trunk-rules-and-hook-audits.sh"
source "$SUITE_DIR/06-trunk-audit.sh"
source "$SUITE_DIR/07-pre-push-and-suite-audits.sh"
source "$SUITE_DIR/08-git-hooks.sh"
source "$SUITE_DIR/09-attestation-kl3.sh"
source "$SUITE_DIR/10-delivery-and-ownership.sh"
source "$SUITE_DIR/11-parser-classes-and-advisory.sh"
source "$SUITE_DIR/12-scope-canon-skills-headings.sh"
source "$SUITE_DIR/13-push-scan-kl2-kl4.sh"
source "$SUITE_DIR/14-status-record-rp1.sh"
source "$SUITE_DIR/15-rc2-f10-jq-hardening.sh"
source "$SUITE_DIR/16-team-edition-0132.sh"
source "$SUITE_DIR/17-diagram-edition-0136.sh"
source "$SUITE_DIR/18-bypass-deny-0143.sh"
source "$SUITE_DIR/19-probe-seed-0151.sh"
source "$SUITE_DIR/20-windows-0179.sh"
source "$SUITE_DIR/21-harness-turn-0185.sh"
source "$SUITE_DIR/22-system-spec-0200.sh"
source "$SUITE_DIR/23-board-0201.sh"
source "$SUITE_DIR/24-unstamp-0218.sh"
source "$SUITE_DIR/25-printer-0225.sh"
source "$SUITE_DIR/26-trunk-table-0226.sh"
source "$SUITE_DIR/27-delivery-0227.sh"
source "$SUITE_DIR/28-sweep-0228.sh"
source "$SUITE_DIR/29-audit-cost-0233.sh"
source "$SUITE_DIR/30-first-day-0236.sh"
source "$SUITE_DIR/31-stamp-claims-0242.sh"
source "$SUITE_DIR/32-preflight-0249.sh"
source "$SUITE_DIR/33-push-reads-0250.sh"
source "$SUITE_DIR/34-messages-0251.sh"
source "$SUITE_DIR/35-solo-tier-0255.sh"
source "$SUITE_DIR/36-forge-tier-0256.sh"
source "$SUITE_DIR/37-remove-0260.sh"
source "$SUITE_DIR/38-upgrade-0261.sh"
source "$SUITE_DIR/39-forge-tier-0262.sh"
source "$SUITE_DIR/40-failed-reads-0263.sh"
source "$SUITE_DIR/41-printed-lines-0264.sh"
source "$SUITE_DIR/42-stopped-run-0269.sh"
source "$SUITE_DIR/43-strict-reads-0272.sh"
source "$SUITE_DIR/44-session-layer-0273.sh"
source "$SUITE_DIR/45-scan-and-lines-0274.sh"
source "$SUITE_DIR/46-test-map-0276.sh"
source "$SUITE_DIR/47-test-audit-0277.sh"
source "$SUITE_DIR/48-edition-sections-0282.sh"
source "$SUITE_DIR/49-two-writers-0290.sh"
source "$SUITE_DIR/50-stopped-edit-0293.sh"
source "$SUITE_DIR/50-secret-forms-0291.sh"

# EVERY SHARD FILE ON DISK IS SOURCED ABOVE, asserted rather than remembered
# (spec 0136, 2026-09-10, from the defect that produced it). SUITE_FILES globs
# test/suite/*.sh so the shard MANIFEST sees every file, while the sourcing
# above is a written list; a shard added to the directory and not to the list is
# therefore counted in the manifest's denominator and never reached, and its
# assertions are silently absent from a run that reports green. That is exactly
# what happened to 17-diagram-edition-0136.sh on its first full run: 1366
# assertions passed and not one of them was the new shard's. A suite that can
# quietly not run a file is the failure this whole project keeps rediscovering,
# so the two lists are compared here and disagreement is a FAILED assertion
# rather than a comment asking the next person to remember.
SUITE_ON_DISK="$(cd "$SUITE_DIR" && ls -1 ./*.sh 2>/dev/null | sed 's|^\./||' | sort)"
SUITE_SOURCED="$(grep -oE '^source "\$SUITE_DIR/[^"]+"' "$SUITE_ROOT/test/run-tests.sh" | sed 's|^source "\$SUITE_DIR/||; s|"$||' | sort)"
if [[ "$SUITE_ON_DISK" == "$SUITE_SOURCED" ]]; then
  ok "suite wiring: every shard file in test/suite/ is sourced by the driver ($(printf '%s\n' "$SUITE_ON_DISK" | grep -c .) files)"
else
  bad "suite wiring: every shard file in test/suite/ is sourced by the driver" \
      "on disk but not sourced: [$(comm -23 <(printf '%s\n' "$SUITE_ON_DISK") <(printf '%s\n' "$SUITE_SOURCED") | tr '\n' ' ')]; sourced but not on disk: [$(comm -13 <(printf '%s\n' "$SUITE_ON_DISK") <(printf '%s\n' "$SUITE_SOURCED") | tr '\n' ' ')]"
fi

# --- summary -----------------------------------------------------------------

shard_region_end

printf '\n%s\n' "-----------------------------------------------"
# The shard line is printed BEFORE the totals line and in its own format (A9: the
# surfaces that read the totals line were checked in spec 0127). THE TOTALS LINE
# NAMES THE SKIPS (spec 0214, item 5): passed, failed, skipped, total, the total
# the sum of the three. Every reader that parses it moved in the same commit and
# reads the skipped field as optional, so a log of an older suite still reads.
if [[ "$SHARD_N" -ne 0 ]]; then
  printf 'shard %d/%d, regions reached %d of %d\n' \
    "$SHARD_K" "$SHARD_N" "$SHARD_IDX" "$(shard_manifest | grep -c .)"
fi
printf 'passed %d, failed %d, skipped %d, total %d\n' "$PASSED" "$FAIL" "$SKIPPED" "$((PASSED + FAIL + SKIPPED))"
[[ "$FAIL" -eq 0 ]] || exit 1
