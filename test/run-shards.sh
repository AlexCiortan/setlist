#!/usr/bin/env bash
#
# run-shards.sh - run test/run-tests.sh as N parallel shards and aggregate.
#
# Usage: bash test/run-shards.sh [--shards N] [--verify] [--smoke] [--retry-dead] [--whole-failures] [--skip-region ID]...
#        (N defaults to the host's core count)
# Exit:  0  every shard green and every invariant held
#        1  a shard was red, or the aggregation refused
#        2  usage error, or a precondition that makes the answer meaningless
#
# ============================================================================
# WHY THIS EXISTS (backlog CI1, spec 0127).
#
# The suite is the multiplier behind the CI bill. Measured 2026-09-01 on the
# real runners: it is 11m00s of the macOS leg's 13m58s, and
# the private mutation check runs it once per mutation plus a control, which is
# nine serial runs and 20m18s of the Linux leg's 25m43s. Sharding it is worth
# more through the mutation check than through the suite step, which is the
# fact CI1 was filed without.
#
# SEPARATE PROCESSES, SEPARATE TMPDIRS. The owner pre-decided the shard version
# over backgrounding cases inside the suite, and the TMPDIR split is what makes
# that decision real: the suite builds a fixture git repository per case under
# ${TMPDIR}, so two shards sharing one TMPDIR would be the shared state the
# decision exists to avoid.
#
# THE AGGREGATION REFUSES RATHER THAN REPORTS, which is the whole reason this
# file is longer than a for-loop. CI1 names the risk by name: a shard that
# silently did not run must not read as a shard with nothing to report. So a
# missing shard, a missing totals line, a region claimed by nobody, a region
# claimed twice, a region that ran and asserted nothing, and a region reported
# that is not in the manifest are each a refusal that NAMES the region. A
# parallel harness whose failure mode is a smaller number is worse than no
# parallel harness, because the number still looks like a result.
#
# THE MANIFEST IS READ FROM THE SUITE, not carried here. `--list-regions` reads
# the SHARD-BEGIN markers that the guards themselves key on, so there is one
# statement of what the regions are and this file cannot disagree with it.
#
# Private only in the sense that nothing else is: test/ is exported, so this
# file ships. It depends on nothing outside test/.
# ============================================================================

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUITE="$SCRIPT_DIR/run-tests.sh"
# ONE SHARD PER CORE by default (spec 0168, item 2). The default was 4 while the
# prelude ran in every shard and more shards only repeated it: on the reference
# Mac 8 and 10 shards read 215 and 245 s against 243 s at 4. With the prelude in
# measured regions the same host reads 171, 125, 109 and 106 s at 4, 6, 8 and 10,
# so the host's own core count is the default and --shards still overrides it.
SHARDS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
case "$SHARDS" in ''|*[!0-9]*|0) SHARDS=4 ;; esac
VERIFY=0
SMOKE_ARG=""   # --smoke: the platform smoke's regions only (spec 0168, item 8)
RETRY_DEAD=0   # --retry-dead: one retry of a shard that died before its first case (spec 0180)
WHOLE_FAIL=0   # --whole-failures: every detail line of a red shard's failures (spec 0180, E-j)
SKIP_ARGS=()   # --skip-region ID, repeatable: the independence run in one command (spec 0235, row 7)

while [[ $# -gt 0 ]]; do
  case "$1" in
    --shards) SHARDS="${2:-}"; shift 2 || exit 2 ;;
    --verify) VERIFY=1; shift ;;
    --smoke) SMOKE_ARG="--smoke"; shift ;;
    --retry-dead) RETRY_DEAD=1; shift ;;
    --whole-failures) WHOLE_FAIL=1; shift ;;
    --skip-region) [[ -n "${2:-}" ]] || exit 2; SKIP_ARGS+=(--skip-region "$2"); shift 2 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) printf 'usage: %s [--shards N] [--verify] [--smoke] [--retry-dead] [--whole-failures] [--skip-region ID]...\n' "$0" >&2; exit 2 ;;
  esac
done

case "$SHARDS" in
  ''|*[!0-9]*) printf 'run-shards: --shards wants a positive integer, got "%s"\n' "$SHARDS" >&2; exit 2 ;;
esac
[[ "$SHARDS" -ge 1 ]] || { printf 'run-shards: --shards must be at least 1\n' >&2; exit 2; }
[[ -f "$SUITE" ]] || { printf 'run-shards: no suite at %s\n' "$SUITE" >&2; exit 2; }

W="$(mktemp -d "${TMPDIR:-/tmp}/setlist-shards.XXXXXX")" || {
  printf 'run-shards: could not create a work directory under %s. Refusing rather than\n' "${TMPDIR:-/tmp}" >&2
  printf '            running the shards somewhere they would collide.\n' >&2
  exit 2
}
trap '[[ -z "${HB_PID:-}" ]] || kill "$HB_PID" 2>/dev/null; rm -rf "$W"' EXIT
# A DEAD SHARD'S LOG OUTLIVES THE SCRATCH (spec 0179, 0168's E-i as ruled). A shard
# that recorded no exit status or no totals line is the one whose log matters, and
# the trap above deletes it with the scratch, so a shard that died on the Windows
# guest in run 35955750662 left nothing to diagnose. The log is copied beside the
# scratch, under the same TMPDIR, and its path is printed with the refusal.
keep_dead_log() { # keep_dead_log <k>
  local keep
  [[ -f "$W/log$1" ]] || { printf '                    It left no log at all.\n' >&2; return 0; }
  keep="$(mktemp "${TMPDIR:-/tmp}/setlist-dead-shard-$1of$SHARDS.XXXXXX")" && cp "$W/log$1" "$keep" \
    && printf '                    Its whole log is kept at %s\n' "$keep" >&2
}

# --- the manifest, fail closed ----------------------------------------------
bash "$SUITE" --list-regions $SMOKE_ARG > "$W/manifest" 2>"$W/manifest.err" || {
  cat "$W/manifest.err" >&2
  printf 'run-shards: the suite refused --list-regions, so the region set is unknown.\n' >&2
  exit 2
}
MANIFEST_N="$(grep -c . < "$W/manifest" | tr -d ' ')"
if [[ "$MANIFEST_N" -eq 0 ]]; then
  printf 'run-shards: the suite declares NO shard regions, so every shard would run the\n' >&2
  printf '            same thing and the coverage invariant below would compare nothing\n' >&2
  printf '            against nothing. Refusing rather than reporting a clean parallel run.\n' >&2
  exit 2
fi
if [[ "$(LC_ALL=C sort -u "$W/manifest" | grep -c .)" -ne "$MANIFEST_N" ]]; then
  printf 'run-shards: the region manifest has duplicate ids, so a region cannot be\n' >&2
  printf '            attributed to one shard. Refusing.\n' >&2
  LC_ALL=C sort "$W/manifest" | uniq -d | sed 's/^/            duplicated: /' >&2
  exit 2
fi

# A SKIPPED REGION LEAVES THE MANIFEST (spec 0235, row 7): each id must be a region of the manifest, or the
# run refuses by name; the ids left are the ones the coverage invariant below expects every shard to claim once.
i=1
while [[ "$i" -lt "${#SKIP_ARGS[@]}" ]]; do
  id="${SKIP_ARGS[$i]}"
  grep -qxF -- "$id" "$W/manifest" || { printf 'run-shards: --skip-region %s names no region of the manifest. Refusing.\n' "$id" >&2; exit 2; }
  grep -vxF -- "$id" "$W/manifest" > "$W/manifest.kept"; mv "$W/manifest.kept" "$W/manifest"
  i=$((i + 2))
done
MANIFEST_N="$(grep -c . < "$W/manifest" | tr -d ' ')"
SKIPPED_SAID=""; [[ "${#SKIP_ARGS[@]}" -eq 0 ]] || SKIPPED_SAID=", skipping $((${#SKIP_ARGS[@]} / 2)) region(s) for the independence run"
printf 'run-shards: %s regions, %s shards, one TMPDIR each%s%s\n\n' "$MANIFEST_N" "$SHARDS" "${SMOKE_ARG:+ (the platform smoke)}" "$SKIPPED_SAID"

# --- run ---------------------------------------------------------------------
START="$(date +%s)"
run_shard() { # run_shard <k>: one shard, its log, exit status and end time under $W
  TMPDIR="$W/tmp$1" bash "$SUITE" --shard "$1/$SHARDS" $SMOKE_ARG ${SKIP_ARGS[@]+"${SKIP_ARGS[@]}"} > "$W/log$1" 2>&1
  printf '%d\n' "$?" > "$W/rc$1"
  date +%s > "$W/end$1"
}
# THE HEARTBEAT (spec 0239, intake row 39): the runner printed only when a shard ended, so a watchdog reading the
# output read a healthy run as idle and killed it (CI 45122669015, 0237's C43 item 5). One line every
# SETLIST_HEARTBEAT seconds (default 300; 0 turns it off) while any shard runs: the elapsed time, the shards finished,
# and the cases each running shard has read. The wait is many sleeps of 5 seconds and never one sleep of the
# interval, since a long sleep in an argv on the macOS runner fails its watchdog's self-test (the validator's C1 A1).
heartbeat() { # heartbeat <interval>: until killed
  local iv="$1" last now j n run
  last="$(date +%s)"
  while :; do
    sleep 5
    now="$(date +%s)"; [[ $((now - last)) -ge "$iv" ]] || continue
    last="$now"; n=0; run=""
    j=1
    while [[ "$j" -le "$SHARDS" ]]; do
      if [[ -f "$W/rc$j" ]]; then n=$((n + 1))
      else run="$run $j:$(grep -cE '^(PASS|FAIL|SKIP)  ' "$W/log$j" 2>/dev/null || true)"; fi
      j=$((j + 1))
    done
    printf 'heartbeat: %ds, shards finished %d/%d, cases read by the running shards (shard:cases):%s\n' "$((now - START))" "$n" "$SHARDS" "$run"
  done
}
SHARD_PIDS=""
k=1
while [[ "$k" -le "$SHARDS" ]]; do
  mkdir -p "$W/tmp$k"
  run_shard "$k" &
  SHARD_PIDS="$SHARD_PIDS $!"
  k=$((k + 1))
done
HB_PID=""
HB_IV="${SETLIST_HEARTBEAT:-300}"
if [[ "$HB_IV" =~ ^[0-9]+$ && "$HB_IV" -gt 0 ]]; then heartbeat "$HB_IV" & HB_PID=$!; fi
for p in $SHARD_PIDS; do wait "$p"; done
if [[ -n "$HB_PID" ]]; then kill "$HB_PID" 2>/dev/null; wait "$HB_PID" 2>/dev/null; fi

# ONE RETRY OF A SHARD THAT DIED BEFORE ITS FIRST CASE (spec 0180; the validator's ruling at 0179's
# close). On the Windows guest a shard's own bash has died about 26 s in, before any case, under the
# runner's service account on the emulated machine (the E-h class of 0179 reaching a shard process):
# its log held the header and the root line and nothing else (254a928, e1aee07), and the same bytes
# read green on the next run. With --retry-dead, and only then, such a shard is run ONCE more in a
# fresh TMPDIR, and its first log is printed whole into this output first, with a DEAD-SHARD: line per
# death so every sighting is counted. A shard that died after a case line is never retried, and a
# second death is refused exactly as the first would have been: the retry adds a run, it never removes
# a refusal. The Windows jobs pass the flag; every other caller reads the wrapper as it was.
# THE TOTALS LINE, IN EITHER SHAPE (spec 0214, item 5): since 0214 the suite prints passed, failed,
# skipped, total; a log of an older suite prints no skipped field, and both read here.
TOTALS_ERE='^passed [0-9]+, failed [0-9]+, (skipped [0-9]+, )?total [0-9]+$'
shard_dead() { [[ ! -f "$W/rc$1" ]] || ! grep -qE "$TOTALS_ERE" "$W/log$1" 2>/dev/null; }
shard_casefree() { ! grep -qE '^(PASS|FAIL|SKIP) ' "$W/log$1" 2>/dev/null; }
print_dead_log() { # print_dead_log <k> <label>
  printf 'DEAD-SHARD: shard %d/%d %s; its whole log (%s lines):\n' "$1" "$SHARDS" "$2" "$( (cat "$W/log$1" 2>/dev/null || true) | wc -l | tr -d ' ')" >&2
  if [[ -f "$W/log$1" ]]; then sed 's/^/    | /' "$W/log$1" >&2; else printf '    | (no log)\n' >&2; fi
}
if [[ "$RETRY_DEAD" -eq 1 ]]; then
  k=1
  while [[ "$k" -le "$SHARDS" ]]; do
    if shard_dead "$k"; then
      if shard_casefree "$k"; then
        print_dead_log "$k" "died before its first case, retried once"
        keep_dead_log "$k"
        rm -rf "$W/tmp$k" "$W/rc$k" "$W/end$k"; mkdir -p "$W/tmp$k"
        run_shard "$k"
        if shard_dead "$k"; then
          print_dead_log "$k" "died AGAIN on its one retry, so it is refused below, by name"
        else
          printf 'DEAD-SHARD: shard %d/%d completed on its one retry.\n' "$k" "$SHARDS" >&2
        fi
      else
        print_dead_log "$k" "died after a case line, which is never retried"
      fi
    fi
    k=$((k + 1))
  done
  # AN EXIT 139 INSIDE A CASE IS A SIGHTING TOO (spec 0188, 2.12.0's item 15). A child of a case
  # (the stamp, the audit, a hook) can die of a segmentation fault while the shard runs on, and
  # the case then reads red with "got 139" or "exited 139" and nothing else: the workflow's count
  # of `DEAD-SHARD: ... died` lines read 0 beside two such cases in 0181's release-gate attempt 1.
  # One line per case whose failure detail names an exit 139, spelled for that same count. It
  # reads only; it changes no verdict, and a case red for any other status writes nothing here.
  k=1
  while [[ "$k" -le "$SHARDS" ]]; do
    [[ -f "$W/log$k" ]] && awk -v k="$k" -v n="$SHARDS" '
      /^FAIL  / { name = substr($0, 7); on = 1; seen = 0; next }
      on && (/^PASS  / || /^SKIP  / || /^__REGION__ / || /^__SHARD__ / || /^__AUDITDIFF__ / || /^__AUDITDC__ / || /^TIME / || /^HOOKTIME / || /^passed [0-9]+, failed [0-9]+, (skipped [0-9]+, )?total [0-9]+/) { on = 0 }
      on && !seen && /(got |exited |rc=|rc )139([^0-9]|$)/ {
        printf "DEAD-SHARD: shard %d/%d: a process died of exit 139 inside case \"%s\"; the case is red and the shard ran on\n", k, n, name
        seen = 1
      }' "$W/log$k" >&2
    k=$((k + 1))
  done
fi
END="$(date +%s)"

shard_fail_lines() { # shard_fail_lines <k>: each FAIL line of shard k and the line after it, or what stood in its place
  awk '/^FAIL  / { if (pend) print "       (no detail line)"; print; pend = 1; next }
       pend { pend = 0; if ($0 ~ /^       ./ && $0 !~ /^       [[:space:]]*$/) print; else print "       (the detail line is empty)" }
       END { if (pend) print "       (no detail line)" }' "$W/log$1" 2>/dev/null
}

# --- aggregate ---------------------------------------------------------------
fails=0
sum_passed=0
sum_fail=0
sum_skip=0
sum_dc=0; sum_dc_skip=0   # the direct-call arm's compared and declared-moved calls, summed (spec 0239, row 25)
sum_auditdiff=0   # the 0213 differential's compared runs, summed over the shards (spec 0220, fix round 5)
: > "$W/claimed"
: > "$W/preludes"

k=1
while [[ "$k" -le "$SHARDS" ]]; do
  if [[ ! -f "$W/rc$k" ]]; then
    printf 'run-shards REFUSED: shard %d/%d never recorded an exit status. It did not run to\n' "$k" "$SHARDS" >&2
    printf '                    completion, and a missing shard is not an empty shard.\n' >&2
    keep_dead_log "$k"
    fails=$((fails + 1)); k=$((k + 1)); continue
  fi
  rc="$(cat "$W/rc$k")"

  # The totals line is the shard's own denominator. Its ABSENCE is the missing
  # shard case CI1 names: the process may have exited 0 having died before it
  # asserted anything.
  tot="$(grep -E "$TOTALS_ERE" "$W/log$k" | tail -n 1)"
  ad="$(sed -n -E 's/^__AUDITDIFF__ ([0-9]+) [0-9]+$/\1/p' "$W/log$k" | tail -n 1)"
  sum_auditdiff=$((sum_auditdiff + ${ad:-0}))
  dc="$(sed -n -E 's/^__AUDITDC__ ([0-9]+) ([0-9]+)$/\1 \2/p' "$W/log$k" | tail -n 1)"
  dc="${dc:-0 0}"; sum_dc=$((sum_dc + ${dc%% *})); sum_dc_skip=$((sum_dc_skip + ${dc##* }))
  if [[ -z "$tot" ]]; then
    printf 'run-shards REFUSED: shard %d/%d produced no totals line, so it reported no\n' "$k" "$SHARDS" >&2
    printf '                    denominator at all. Last lines of its log:\n' >&2
    tail -n 5 "$W/log$k" | sed 's/^/                    /' >&2
    keep_dead_log "$k"
    fails=$((fails + 1)); k=$((k + 1)); continue
  fi
  p="$(printf '%s' "$tot" | sed -E 's/^passed ([0-9]+), failed ([0-9]+).*/\1/')"
  f="$(printf '%s' "$tot" | sed -E 's/^passed ([0-9]+), failed ([0-9]+).*/\2/')"
  sk="$(printf '%s' "$tot" | sed -n -E 's/^passed [0-9]+, failed [0-9]+, skipped ([0-9]+),.*/\1/p')"; sk="${sk:-0}"

  # THE PRELUDE IS COUNTED ONCE, NOT N TIMES, and getting this wrong is what a
  # first cut of this file did. Everything OUTSIDE a marked region runs in every
  # shard by design, so summing the shards' own totals counts that work N times
  # and the sum can never equal an unsharded run. The shard's total minus its
  # region assertions IS the prelude, so it is derived rather than declared, and
  # every shard must agree on it: a disagreement means the always-run part of
  # the suite behaved differently in different shards, which is a finding in
  # itself and not something to average away.
  # A region line carries a third number, its skips, since spec 0214; an older line has none.
  rp="$(awk '/^__REGION__ /{p+=$3; f+=$4; s+=$5} END{printf "%d %d %d", p+0, f+0, s+0}' "$W/log$k")"
  reg_passed="${rp%% *}"; reg_skip="${rp##* }"; reg_fail="${rp#* }"; reg_fail="${reg_fail%% *}"
  sum_passed=$((sum_passed + reg_passed))
  sum_fail=$((sum_fail + reg_fail))
  sum_skip=$((sum_skip + reg_skip))
  printf '%d %d %d\n' "$((p - reg_passed))" "$((f - reg_fail))" "$((sk - reg_skip))" >> "$W/preludes"

  nreg="$(grep -c '^__REGION__ ' "$W/log$k" | tr -d ' ')"
  printf 'shard %d/%d: rc=%s, %s regions, passed %s, failed %s, skipped %s (regions %s, prelude %s)\n' \
    "$k" "$SHARDS" "$rc" "$nreg" "$p" "$f" "$sk" "$reg_passed" "$((p - reg_passed))"
  # EACH SKIPPED CASE BY NAME (spec 0228, E3, S3.30): the shard logs are deleted below, and a skip
  # counted but never named could not be read back from the run's own output.
  grep '^SKIP  ' "$W/log$k" 2>/dev/null | sed "s|^SKIP  |  shard $k/$SHARDS skipped: |" || true

  if [[ "$rc" -ne 0 ]]; then
    printf '  shard %d/%d is RED. Its failures:\n' "$k" "$SHARDS" >&2
    if [[ "$WHOLE_FAIL" -eq 1 ]]; then
      # Every line of each failure, up to the next case, region or timing line (spec 0180, E-j:
      # one detail line per failure named no cause for the runner account's five cases). Each
      # terminator is the suite's own spelling of that line, the case lines' two spaces included
      # (spec 0180, fix round 2, the 2.11.0 leg's F14): a detail line that merely BEGAN with one
      # of the words, "PASS 2 of a captured sub-run", ended the failure and dropped the cause.
      awk '/^FAIL  /{on=1; print; next} on && (/^PASS  / || /^SKIP  / || /^__REGION__ [^ ]+ [0-9]+ [0-9]+/ || /^__SHARD__ [0-9]+\/[0-9]+ / || /^__AUDITDIFF__ [0-9]+ [0-9]+$/ || /^__AUDITDC__ [0-9]+ [0-9]+$/ || /^TIME [0-9]+\.[0-9][0-9][0-9][0-9][0-9][0-9] / || /^HOOKTIME [^ ]+ [0-9]+\.[0-9][0-9][0-9][0-9][0-9][0-9] / || /^passed [0-9]+, failed [0-9]+, (skipped [0-9]+, )?total [0-9]+/){on=0} on' "$W/log$k" | sed 's/^/    /' >&2
    else
      # THE LINE AFTER EACH FAIL (spec 0239, intake row 40): the case and the first line saying why, read as the
      # suite writes them (the detail line under the case); a case whose detail line is empty, or that has none,
      # says so, so a red never reaches the summary without its why.
      shard_fail_lines "$k" | sed 's/^/    /' >&2
    fi
    fails=$((fails + 1))
  fi

  # A region that ran and asserted NOTHING is the vacuous-comparison shape one
  # level up: it reads as coverage and is not. A region whose cases each said
  # SKIPPED BY NAME is not that shape (spec 0214): every case is named with why.
  while IFS=' ' read -r _ id rp rf rs; do
    printf '%s\n' "$id" >> "$W/claimed"
    if [[ "$((rp + rf + ${rs:-0}))" -eq 0 ]]; then
      printf 'run-shards REFUSED: region %s ran in shard %d/%d and asserted NOTHING. A region\n' "$id" "$k" "$SHARDS" >&2
      printf '                    with an empty denominator reads as covered and is not.\n' >&2
      fails=$((fails + 1))
    fi
  done < <(grep '^__REGION__ ' "$W/log$k")

  k=$((k + 1))
done

# --- the 0213 differential, summed (spec 0220, fix round 5, the second leg's F8) ---
# A whole suite runs the audit through run_script, so its shards' compared runs summing to zero
# means the differential is not wired, whatever each shard said of its own regions. The smoke
# subset may run none.
printf 'direct-call arm: %d compared, %d declared moved, over the shards\n' "$sum_dc" "$sum_dc_skip"
# THE DIRECT-CALL ARM, SUMMED (spec 0239, intake row 25; 0237's L1-F1, found by four legs). A whole sharded suite (no
# --smoke, no --skip-region) makes direct audit calls through audit_direct: 51 compared and 25 declared moved on this
# Mac, 43 and 25 under bash 5 on Linux (the validator's C1 A2, read before this refusal was built). Every process
# compared none and skipped none by name means the arm is not wired, whatever each process said of its own regions.
if [[ -z "$SMOKE_ARG" && "${#SKIP_ARGS[@]}" -eq 0 && $((sum_dc + sum_dc_skip)) -eq 0 ]]; then
  printf 'run-shards REFUSED: the 0213 differential'"'"'s direct-call arm compared no audit call and skipped none by name in\n' >&2
  printf '                    any shard of a whole suite, which makes direct calls, so it is not wired.\n' >&2
  fails=$((fails + 1))
fi
if [[ -z "$SMOKE_ARG" && "$sum_auditdiff" -eq 0 ]]; then
  printf 'run-shards REFUSED: the 0213 differential compared no audit run in any shard, and the\n' >&2
  printf '                    whole suite runs the audit through run_script, so it is not wired.\n' >&2
  fails=$((fails + 1))
fi

# --- the smoke's traits, read from outcomes (spec 0228, E8, S3.4) ------------
# run-tests.sh refuses a smoke whose markers leave a trait with no member; a member whose every case
# skips on this platform still covers that trait by marker. So the smoke also asks the outcomes: a
# trait is covered only when one of its member regions passed at least one case here.
if [[ -n "$SMOKE_ARG" ]]; then
  smoke_uncovered="$(cat "$W"/log* 2>/dev/null | awk -v suite="$SCRIPT_DIR/suite" '
    BEGIN { cmd = "grep -ho \"^# >>> SHARD-BEGIN .* smoke=[^ ]*\" \"" suite "\"/*.sh"
            while ((cmd | getline l) > 0) { split(l, w, " "); id = w[4]; t = l; sub(/.* smoke=/, "", t)
              n = split(t, tt, ","); for (i = 1; i <= n; i++) { trait[tt[i]] = 1; member[tt[i]] = member[tt[i]] " " id " " } }
            close(cmd) }
    /^__REGION__ / { if ($3 + 0 > 0) passed[$2] = 1 }
    END { for (t in trait) { ok = 0; m = member[t]; for (r in passed) if (index(m, " " r " ")) ok = 1; if (!ok) print t } }' | LC_ALL=C sort)"
  if [[ -n "$smoke_uncovered" ]]; then
    printf 'run-shards REFUSED: the platform smoke passed no case for the trait(s) %s: every member region skipped or did not run here.\n' "$(printf '%s' "$smoke_uncovered" | tr '\n' ' ')" >&2
    fails=$((fails + 1))
  fi
fi

# --- the prelude invariant ---------------------------------------------------
if [[ "$(LC_ALL=C sort -u "$W/preludes" | grep -c .)" -gt 1 ]]; then
  printf 'run-shards REFUSED: the shards disagree about the always-run part of the suite.\n' >&2
  printf '                    Every shard runs everything outside a marked region, so these\n' >&2
  printf '                    numbers must be identical. Observed (passed failed skipped):\n' >&2
  LC_ALL=C sort -u "$W/preludes" | sed 's/^/                    /' >&2
  fails=$((fails + 1))
fi
prelude_passed="$(head -n 1 "$W/preludes" | cut -d' ' -f1)"
prelude_fail="$(head -n 1 "$W/preludes" | cut -d' ' -f2)"
prelude_skip="$(head -n 1 "$W/preludes" | cut -d' ' -f3)"
sum_passed=$((sum_passed + prelude_passed))
sum_fail=$((sum_fail + prelude_fail))
sum_skip=$((sum_skip + ${prelude_skip:-0}))

# --- the coverage invariant --------------------------------------------------
LC_ALL=C sort "$W/claimed" > "$W/claimed_sorted"
LC_ALL=C sort "$W/manifest" > "$W/manifest_sorted"
# UNIQUE for the set comparisons, the full list for the duplicate detection.
# Without this split, `comm` reads the second copy of a duplicated region as a
# region that is not in the manifest, and the run refuses TWICE for one fault
# with one of the two messages stating something false. Watched: a region
# claimed by all four shards printed three "not in the manifest" lines about a
# region that is in the manifest, beside the correct duplicate refusal.
LC_ALL=C sort -u "$W/claimed" > "$W/claimed_uniq"

if LC_ALL=C comm -23 "$W/manifest_sorted" "$W/claimed_uniq" > "$W/unclaimed" && [[ -s "$W/unclaimed" ]]; then
  while IFS= read -r id; do
    printf 'run-shards REFUSED: region %s was claimed by NO shard, so it did not run in this\n' "$id" >&2
    printf '                    parallel run at all and the total below would be short by it.\n' >&2
  done < "$W/unclaimed"
  # The shard that should have run them is one that claimed NO region although the
  # manifest gave it some: it printed its totals, so the refusal above kept no log.
  # Its log is the one that says why (spec 0179: shard 5 of 8 did this once on the
  # Windows guest, the platform smoke at b85d71b, and left nothing to read).
  k=1
  while [[ "$k" -le "$SHARDS" ]]; do
    if [[ -f "$W/log$k" ]] && ! grep -q '^__REGION__ ' "$W/log$k"; then
      printf 'run-shards: shard %d/%d claimed no region.\n' "$k" "$SHARDS" >&2
      keep_dead_log "$k"
    fi
    k=$((k + 1))
  done
  fails=$((fails + 1))
fi
if LC_ALL=C comm -13 "$W/manifest_sorted" "$W/claimed_uniq" > "$W/unknown" && [[ -s "$W/unknown" ]]; then
  while IFS= read -r id; do
    printf 'run-shards REFUSED: shard output names region %s, which is not in the manifest.\n' "$id" >&2
  done < "$W/unknown"
  fails=$((fails + 1))
fi
if LC_ALL=C uniq -d "$W/claimed_sorted" > "$W/twice" && [[ -s "$W/twice" ]]; then
  while IFS= read -r id; do
    printf 'run-shards REFUSED: region %s was claimed by more than one shard, so its\n' "$id" >&2
    printf '                    assertions are counted twice in the total below.\n' >&2
  done < "$W/twice"
  fails=$((fails + 1))
fi

# --- the optional same-host comparison ---------------------------------------
#
# Deliberately NOT the default. Running the suite unsharded on every sharded run
# would spend exactly what the sharding saves. It is the measurement a session
# takes when it CHANGES the partition, and it compares against a run on THIS
# host in THIS session rather than against a pinned number, because the suite's
# total legitimately differs by host (a case guarded on ssh-keygen, among
# others), and a pinned total would turn a host difference into a false red.
if [[ "$VERIFY" -eq 1 ]]; then
  printf '\nrun-shards --verify: running the suite unsharded on this host to compare.\n'
  mkdir -p "$W/tmpfull"
  TMPDIR="$W/tmpfull" bash "$SUITE" $SMOKE_ARG ${SKIP_ARGS[@]+"${SKIP_ARGS[@]}"} > "$W/logfull" 2>&1
  fullrc=$?
  fulltot="$(grep -E "$TOTALS_ERE" "$W/logfull" | tail -n 1)"
  fullp="$(printf '%s' "$fulltot" | sed -E 's/^passed ([0-9]+),.*/\1/')"
  fullf="$(printf '%s' "$fulltot" | sed -E 's/^passed [0-9]+, failed ([0-9]+).*/\1/')"
  fulls="$(printf '%s' "$fulltot" | sed -n -E 's/^passed [0-9]+, failed [0-9]+, skipped ([0-9]+),.*/\1/p')"; fulls="${fulls:-0}"
  printf 'unsharded: rc=%d, %s\n' "$fullrc" "$fulltot"
  # FIELD BY FIELD, AND THE UNSHARDED EXIT READ (spec 0220, fix round 16, the eleventh leg's F5). The
  # sum alone was compared, so an unsharded run that failed a case the shards passed read "agree" at
  # exit 0: a verdict the partition changed is what this arm exists to catch. Each REFUSED line names
  # what differs; agreement is every field equal and an unsharded run that exited 0.
  vfails=0
  if [[ "$fullrc" -ne 0 ]]; then
    printf 'run-shards REFUSED: the unsharded run exited %d on this same host, so it does not agree with the shards.\n' "$fullrc" >&2
    vfails=$((vfails + 1))
  fi
  if [[ -z "$fulltot" ]]; then
    printf 'run-shards REFUSED: the unsharded run printed no totals line, so nothing can be compared.\n' >&2
    vfails=$((vfails + 1))
  else
    for vf in "passed $sum_passed $fullp" "failed $sum_fail $fullf" "skipped $sum_skip $fulls"; do
      read -r vname vshard vfull <<< "$vf"
      if [[ "$vshard" != "$vfull" ]]; then
        printf 'run-shards REFUSED: %s differs: the shards %s, the unsharded run %s on this same host.\n' "$vname" "$vshard" "$vfull" >&2
        vfails=$((vfails + 1))
      fi
    done
    if [[ "$((sum_passed + sum_fail + sum_skip))" -ne "$((fullp + fullf + fulls))" ]]; then
      printf 'run-shards REFUSED: the shards total %d cases and the unsharded suite totals\n' "$((sum_passed + sum_fail + sum_skip))" >&2
      printf '                    %d on this same host. The partition is losing or repeating work.\n' "$((fullp + fullf + fulls))" >&2
      vfails=$((vfails + 1))
    fi
  fi
  if [[ "$vfails" -ne 0 ]]; then
    fails=$((fails + vfails))
  else
    printf 'verify: sharded and unsharded agree at %d assertions on this host, field by field.\n' "$((sum_passed + sum_fail + sum_skip))"
  fi
fi

# PER-SHARD ELAPSED, and with SETLIST_SUITE_TIMES=1 every case's TIME line
# (spec 0165, the owner's instruction on the Windows measurement): the wall
# clock alone cannot say which shard, or which case, carries a platform's gap.
# Printed before the totals line, which stays the last line its callers read.
printf '\n'
k=1
while [[ "$k" -le "$SHARDS" ]]; do
  if [[ -f "$W/end$k" ]]; then
    printf 'shard %d/%d: elapsed %ds\n' "$k" "$SHARDS" "$(( $(cat "$W/end$k") - START ))"
  fi
  k=$((k + 1))
done
if [[ "${SETLIST_SUITE_TIMES:-}" == "1" || "${SETLIST_SUITE_HOOKTIME:-}" == "1" ]]; then
  # HOOKTIME lines too (spec 0168, item 7): the hooks' share measured per shard would
  # otherwise stay in the shard logs this wrapper deletes.
  k=1
  while [[ "$k" -le "$SHARDS" ]]; do
    grep -E '^(TIME|HOOKTIME) ' "$W/log$k" 2>/dev/null | sed "s|^|shard $k/$SHARDS |"
    k=$((k + 1))
  done
fi

# THE FAILURES AGAIN, LAST (spec 0239, intake row 40): with the TIME lines above, a shard's red section can sit
# hundreds of lines up; each FAIL is repeated here with the line after it, just above the totals line.
if [[ "$sum_fail" -ne 0 ]]; then
  printf '\nfailures, each with the line after it:\n'
  k=1
  while [[ "$k" -le "$SHARDS" ]]; do shard_fail_lines "$k" | sed "s|^|  shard $k/$SHARDS |"; k=$((k + 1)); done
fi
printf '\n%s\n' "-----------------------------------------------"
printf 'shards %d, regions %d, wall-clock %ds\n' "$SHARDS" "$MANIFEST_N" "$((END - START))"
printf 'passed %d, failed %d, skipped %d, total %d\n' "$sum_passed" "$sum_fail" "$sum_skip" "$((sum_passed + sum_fail + sum_skip))"

if [[ "$fails" -ne 0 ]] || [[ "$sum_fail" -ne 0 ]]; then
  exit 1
fi
exit 0
