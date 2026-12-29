# Shard 42: a stopped run is seen by the next run (spec 0269). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE STOP AT EVERY STEP. Each writer of an instance (the stamp, the forge add, the grow, the refresh) is run once
# with a shim first on PATH that counts each rename (mv) and each git config write; then, for each step, the same
# fixture is stopped at that step by KILL and by TERM (and by INT and HUP at the first, the middle and the last step),
# the same command is run again, and the tree, every blob in it, the clone's settings and its exclude line are
# compared with the run that was never stopped. A remove's plan after the run again and after the control must take
# the same files. One fixture per writer is restored in place by git between states, so a region holds one instance.
# The shims are put on PATH inside the one command that runs the writer. Every run has a scratch HOME, closed input,
# and the date of the day fixed by a date shim, so a run across midnight reads as one day.
# =============================================================================

sr_bin() { # sr_bin <dir>: <dir>/step holds mv and git that count and stop; <dir>/day holds date
  local d="$1" mvp gitp datep
  mvp="$(command -v mv)"; gitp="$(command -v git)"; datep="$(command -v date)"
  mkdir -p "$d/step" "$d/day" || return 1
  cat > "$d/step/stop.sh" <<'SRSTOP'
c="$(cat "$SR_CNT" 2>/dev/null || echo 0)"; c=$((c + 1)); echo "$c" > "$SR_CNT"
printf '%s\t%s\n' "$c" "$*" >> "$SR_LOG"
if [ "$c" -eq "${SR_AT:-0}" ]; then
  # every ancestor that is the writer or a subshell of it, the innermost first, then this step is not taken
  p="$PPID"; chain=""
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    a="$(ps -o args= -p "$p" 2>/dev/null)"; [ -n "$a" ] || a="$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null)"
    case "$a" in *scripts/stamp.sh*|*scripts/refresh-instance.sh*) chain="$chain $p" ;; *) break ;; esac
    q="$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')"; [ -n "$q" ] || q="$(sed 's/^.*) //' "/proc/$p/stat" 2>/dev/null | cut -d ' ' -f 2)"; p="$q"
  done
  for q in $chain; do kill -"${SR_SIG:-TERM}" "$q" 2>/dev/null; done
  # this step dies of the same signal, as under a Ctrl-C to the whole group: a shell waiting on it then stops too
  kill -"${SR_SIG:-TERM}" $$ 2>/dev/null
  exit 1
fi
SRSTOP
  printf '#!/bin/bash\n. %q mv "$@"\nexec %q "$@"\n' "$d/step/stop.sh" "$mvp" > "$d/step/mv"
  printf '#!/bin/bash\nw=0; r=0\nfor a in "$@"; do case "$a" in config) w=1 ;; --get|--get-all|--get-regexp|--list|-l|--show-origin|--name-only|--get-urlmatch|--get-color|--get-colorbool) r=1 ;; esac; done\nif [ "$w" -eq 1 ] && [ "$r" -eq 0 ]; then . %q git "$@"; fi\nexec %q "$@"\n' "$d/step/stop.sh" "$gitp" > "$d/step/git"
  printf '#!/bin/bash\nif [ "$#" -eq 1 ] && [ "$1" = +%%F ]; then printf "%%s\\n" "${SR_DAY:-2026-12-01}"; exit 0; fi\nexec %q "$@"\n' "$datep" > "$d/day/date"
  chmod +x "$d/step/mv" "$d/step/git" "$d/day/date"
}
# sr_go <dir> [<step> <signal>] -> SR_RC: SR_CMD with <dir> last; with a step, the writer is stopped there (its output
# in <dir>.out1, its steps counted in <dir>.cnt); without, the same command run again (its output in <dir>.out2). A
# stopped writer that hangs is ended by an alarm after SR_ALARM seconds (300) and reads rc 142, and whatever is left of
# its group is ended once it returns: the group is its own, so no watchdog of the suite reaches it.
sr_go() {
  local d="$1"; SR_RC=0
  if [[ -n "${2:-}" ]]; then
    : > "$d.cnt"; : > "$d.steps"
    # a job started in the background of a shell, or under nohup, ignores INT or HUP, and a signal ignored on entry
    # cannot be trapped: the writer starts with both at their defaults, so a stop by either is a real one. It starts
    # as the leader of a process group of its own: on bash 5 a command substitution that dies of HUP sends HUP to its
    # jobs, which without job control carry the group of the shell, so in the group of the suite that HUP would end
    # the suite, its watchdog and whatever started them
    : > "$d.pgid"
    SR_CNT="$d.cnt" SR_LOG="$d.steps" SR_AT="$2" SR_SIG="${3:-TERM}" SR_PGID="$d.pgid" SR_ALARM="${SR_ALARM:-300}" PATH="$SR_B/step:$SR_B/day:$PATH" \
      up_env perl -e '$SIG{INT} = $SIG{HUP} = $SIG{ALRM} = "DEFAULT"; setpgrp(0, 0) or die;
        open(my $f, ">", $ENV{SR_PGID}) or die; print $f $$; close($f) or die; alarm($ENV{SR_ALARM}); exec @ARGV or die' "${SR_CMD[@]}" "$d" > "$d.out1" 2>&1 </dev/null || SR_RC=$?
    [[ ! -s "$d.pgid" ]] || kill -KILL -- "-$(cat "$d.pgid")" 2>/dev/null || :
  else
    PATH="$SR_B/day:$PATH" up_env "${SR_CMD[@]}" "$d" > "$d.out2" 2>&1 </dev/null || SR_RC=$?
  fi
}
sr_excl() { # sr_excl <dir>: the path of the exclude file of the clone
  local p; p="$(git -C "$1" rev-parse --git-path info/exclude)"; case "$p" in /*) ;; *) p="$1/$p" ;; esac; printf '%s' "$p"
}
sr_snap() { # sr_snap <dir>: every path and blob, the settings a writer moves, and the exclude lines that name the note
  us_tree "$1"; us_config "$1"
  local n; n="$(grep -c 'setlist-run\.json' "$(sr_excl "$1")" 2>/dev/null)"; echo "${n:-0}"
}
sr_plan() { # sr_plan <dir>: what a remove would take and what it would leave
  local p; p="$(us_run --dry-run "$1" 2>&1 </dev/null)"
  rm_section "$p" "Will remove"; echo "--"; rm_section "$p" "Will leave"
}
sr_keep() { # sr_keep <dir>: the fixture as it stands, kept beside it to restore from
  cp -R "$1" "$1.base" && { cat "$(sr_excl "$1")" 2>/dev/null || :; } > "$1.exclude"
}
sr_restore() { # sr_restore <dir>: the fixture back to what sr_keep kept, by git
  git -C "$1" clean -fdxq && { [[ -z "$(git -C "$1" rev-parse -q --verify HEAD 2>/dev/null)" ]] || git -C "$1" checkout -q -- .; } \
    && cp "$1.base/.git/config" "$1/.git/config" && mkdir -p "$(dirname "$(sr_excl "$1")")" && cp "$1.exclude" "$(sr_excl "$1")" \
    && [[ "$(git -C "$1" status --porcelain --ignored)" == "$(git -C "$1.base" status --porcelain --ignored)" ]]
}
# sr_matrix <label> <dir> [<part> <parts> [<edges>]]: the control once, then each state of that part of the steps; SR_BAD
# and SR_RBAD name the states that missed. <edges> is all (the default), only (the KILL at the first, the middle and the
# last step, no other state) or skip (every state but those three), so an edges region and the matrix regions of one
# writer run each state once between them. With SR_STATES set, each state is appended to that file as label, step, signal.
sr_matrix() {
  local w="$1" d="$2" part="${3:-1}" parts="${4:-1}" edges="${5:-all}" n k mid sig lo hi e
  SR_BAD=""; SR_RBAD=""; SR_N=0; SR_SPAN="no"
  SR_BY="by KILL and TERM, and by INT and HUP where the first, the middle or the last is among them"
  sr_keep "$d" || { SR_BAD="the fixture could not be kept"; return 1; }
  sr_go "$d" 0; SR_N="$(cat "$d.cnt" 2>/dev/null)"; n="${SR_N:-0}" # the control, stopped nowhere
  cp "$d.steps" "$d.ctl.steps" 2>/dev/null
  [[ "$SR_RC" -eq 0 && "$n" -gt 0 ]] || { SR_BAD="the control: rc=$SR_RC, $n steps: $(tail -n 2 "$d.out1" | tr '\n' ' ' | cut -c1-200)"; return 1; }
  sr_snap "$d" > "$d.ctl.snap"; sr_plan "$d" > "$d.ctl.plan"
  mid=$(( (n + 1) / 2 )); lo=$(( (part - 1) * n / parts + 1 )); hi=$(( part * n / parts )); SR_SPAN="$lo to $hi of its $n steps"
  case "$edges" in
    only) SR_SPAN="1, $mid and $n of its $n steps"; SR_BY="by KILL" ;;
    skip) SR_SPAN="$SR_SPAN (the KILL at the first, the middle and the last step run in the edges region)" ;;
  esac
  for ((k = lo; k <= hi; k++)); do
    for sig in KILL TERM INT HUP; do
      case "$sig" in INT|HUP) [[ "$k" -eq 1 || "$k" -eq "$mid" || "$k" -eq "$n" ]] || continue ;; esac
      e=0; [[ "$sig" == KILL ]] && [[ "$k" -eq 1 || "$k" -eq "$mid" || "$k" -eq "$n" ]] && e=1
      case "$edges" in only) [[ "$e" -eq 1 ]] || continue ;; skip) [[ "$e" -eq 0 ]] || continue ;; esac
      [[ -z "${SR_STATES:-}" ]] || printf '%s\t%s\t%s\n' "$w" "$k" "$sig" >> "$SR_STATES"
      sr_restore "$d" || { SR_BAD="$SR_BAD [$k $sig: not restored]"; continue; }
      sr_go "$d" "$k" "$sig"
      [[ "$SR_RC" -eq "$(( 128 + $(kill -l "$sig") ))" ]] || SR_BAD="$SR_BAD [$k $sig: the stopped run ended rc=$SR_RC, not by the signal$([[ "$SR_RC" -ne 142 ]] || printf '; hung: ended by the alarm')]"
      sr_go "$d"
      if [[ "$SR_RC" -ne 0 ]]; then SR_BAD="$SR_BAD [$k $sig: again rc=$SR_RC $(grep -o '\[[A-Z][A-Z0-9-]*\]' "$d.out2" | head -n 1)]"
      elif ! sr_snap "$d" | cmp -s - "$d.ctl.snap"; then
        SR_BAD="$SR_BAD [$k $sig: $(sr_snap "$d" | diff "$d.ctl.snap" - | grep '^[<>]' | sed 's/ [0-9a-f]\{40,64\}$//' | tr '\n' ' ' | cut -c1-160)]"
      fi
      [[ "$sig" != KILL ]] || sr_plan "$d" | cmp -s - "$d.ctl.plan" || SR_RBAD="$SR_RBAD $k"
    done
  done
}
sr_report() { # sr_report <label>: the two assertions of a matrix
  up_is "0269 stopped $1: stopped at steps $SR_SPAN $SR_BY, the same command run again ends as the run never stopped, the record, the settings and the exclude line included" "$SR_BAD"
  up_is "0269 stopped $1: after each KILL at steps $SR_SPAN and the run again, a remove would take and leave what it would after the run never stopped" "${SR_RBAD:+states$SR_RBAD}"
}
sr_answers() { # sr_answers <file> <mode> [<lines>]
  us_answers "$1" "$2" && printf '%b' "${3:-}" >> "$1"
}
sr_retro() { # sr_retro <dir>: a small project, committed
  us_repo "$1" && mkdir -p "$1/src" "$1/tests" && echo r > "$1/README.md" && echo x > "$1/src/a.sh" && echo x > "$1/tests/t.sh" && up_commit "$1" r
}
sr_stamp() { # sr_stamp <answers> <dir>: the real stamp, outside any session, its output beside the dir
  up_env bash "$ROOT/scripts/stamp.sh" "$1" "$2" > "$2.first.log" 2>&1 </dev/null
}
sr_upgrade() { # sr_upgrade <tree> <dir>: a stamped instance made one an older release left: the version fields older,
  # and three files holding bytes the tree's list names as a release's
  jq '.plugin.version = "2.20.0"' "$2/.claude/sdd.json" > "$2.sdd" && cat "$2.sdd" > "$2/.claude/sdd.json" \
    && up_commit "$2" older-config && rm_tree "$1" \
    && up_old "$1" "$2" .claude/hooks/scope-hook.sh .githooks/pre-commit .claude/agents/spec-reader.md
}

# A writer that hangs instead of ending by its stop: the alarm ends it, by the status of an alarm, and nothing of its
# group is left. It breaks if the alarm or the sweep of the group goes, and a hang would then hold the whole suite.
# >>> SHARD-BEGIN stopped-hung-0275 tier=push cost=4
if shard_region stopped-hung-0275; then
SR="$WORK/stopped-hung-0275"; SR_B="$SR/bin"; mkdir -p "$SR/i"
if sr_bin "$SR_B"; then
  # shellcheck disable=SC2016  # the writer's own program
  SR_CMD=(bash -c 'sleep 25 & sleep 25; wait'); SR_ALARM=2; SR_T0="$SECONDS"; sr_go "$SR/i" 1 TERM; SR_T1=$((SECONDS - SR_T0)); unset SR_ALARM
  SR_G="$(cat "$SR/i.pgid")"; for sr_w in 1 2 3 4 5; do kill -0 -- "-$SR_G" 2>/dev/null || break; sleep 1; done
  SR_LEFT="none"; [[ -n "$SR_G" ]] && ! kill -0 -- "-$SR_G" 2>/dev/null || SR_LEFT="a process of the group ${SR_G:-(unread)}"
  if [[ "$SR_RC" -eq 142 && "$SR_T1" -lt 20 && "$SR_LEFT" == none ]]; then ok "0275 hung: a stopped writer that hangs is ended by its alarm, and no process of its group is left"
  else bad "0275 hung: a stopped writer that hangs is ended by its alarm, and no process of its group is left" "rc=$SR_RC after ${SR_T1}s; left: $SR_LEFT"; fi
else bad "0275 hung: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-hung-0275

# >>> SHARD-BEGIN stopped-new-edges-0269 tier=fast cost=31
if shard_region stopped-new-edges-0269; then
SR="$WORK/stopped-new-edges-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && us_repo "$SR/i" && sr_answers "$SR/i.a" new; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix new "$SR/i" 1 1 only; sr_report "new stamp"
else bad "0269 stopped new stamp edges: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-new-edges-0269

# >>> SHARD-BEGIN stopped-forge-edges-0269 tier=fast cost=9
if shard_region stopped-forge-edges-0269; then
SR="$WORK/stopped-forge-edges-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && us_repo "$SR/i" && echo r > "$SR/i/README.md" && up_commit "$SR/i" r && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=forge\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix forge "$SR/i" 1 1 only; sr_report "forge add"
else bad "0269 stopped forge add edges: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-forge-edges-0269

# >>> SHARD-BEGIN stopped-grow-edges-0269 tier=fast cost=31
if shard_region stopped-grow-edges-0269; then
SR="$WORK/stopped-grow-edges-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.f" retrofit 'trunk=main\nprofile=forge\n' && sr_stamp "$SR/i.f" "$SR/i" \
  && up_commit "$SR/i" forge && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=solo\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix grow "$SR/i" 1 1 only; sr_report "grow"
else bad "0269 stopped grow edges: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-grow-edges-0269

# >>> SHARD-BEGIN stopped-refresh-edges-0269 tier=fast cost=51
if shard_region stopped-refresh-edges-0269; then
SR="$WORK/stopped-refresh-edges-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.a" retrofit 'trunk=main\n' && sr_stamp "$SR/i.a" "$SR/i" \
  && up_commit "$SR/i" stamp && sr_upgrade "$SR/t" "$SR/i"; then
  SR_CMD=(bash "$SR/t/scripts/refresh-instance.sh" --apply); sr_matrix upgrade "$SR/i" 1 1 only; sr_report "upgrade"
else bad "0269 stopped upgrade edges: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-refresh-edges-0269

# >>> SHARD-BEGIN stopped-retrofit-1-0269 tier=slow cost=235
if shard_region stopped-retrofit-1-0269; then
SR="$WORK/stopped-retrofit-1-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.a" retrofit 'trunk=main\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix retrofit "$SR/i" 1 2; sr_report "retrofit"
else bad "0269 stopped retrofit: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-retrofit-1-0269

# >>> SHARD-BEGIN stopped-retrofit-2-0269 tier=slow cost=272
if shard_region stopped-retrofit-2-0269; then
SR="$WORK/stopped-retrofit-2-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.a" retrofit 'trunk=main\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix retrofit "$SR/i" 2 2; sr_report "retrofit"
else bad "0269 stopped retrofit: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-retrofit-2-0269

# >>> SHARD-BEGIN stopped-new-1-0269 tier=slow cost=266
if shard_region stopped-new-1-0269; then
SR="$WORK/stopped-new-1-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && us_repo "$SR/i" && sr_answers "$SR/i.a" new; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix new "$SR/i" 1 2 skip; sr_report "new stamp"
else bad "0269 stopped new stamp: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-new-1-0269

# >>> SHARD-BEGIN stopped-new-2-0269 tier=slow cost=275
if shard_region stopped-new-2-0269; then
SR="$WORK/stopped-new-2-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && us_repo "$SR/i" && sr_answers "$SR/i.a" new; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix new "$SR/i" 2 2 skip; sr_report "new stamp"
else bad "0269 stopped new stamp: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-new-2-0269

# >>> SHARD-BEGIN stopped-forge-0269 tier=push cost=28
if shard_region stopped-forge-0269; then
SR="$WORK/stopped-forge-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && us_repo "$SR/i" && echo r > "$SR/i/README.md" && up_commit "$SR/i" r && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=forge\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix forge "$SR/i" 1 1 skip; sr_report "forge add"
else bad "0269 stopped forge add: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-forge-0269

# >>> SHARD-BEGIN stopped-grow-1-0269 tier=slow cost=173
if shard_region stopped-grow-1-0269; then
SR="$WORK/stopped-grow-1-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.f" retrofit 'trunk=main\nprofile=forge\n' && sr_stamp "$SR/i.f" "$SR/i" \
  && up_commit "$SR/i" forge && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=solo\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix grow "$SR/i" 1 2 skip; sr_report "grow"
else bad "0269 stopped grow: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-grow-1-0269

# >>> SHARD-BEGIN stopped-grow-2-0269 tier=slow cost=244
if shard_region stopped-grow-2-0269; then
SR="$WORK/stopped-grow-2-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.f" retrofit 'trunk=main\nprofile=forge\n' && sr_stamp "$SR/i.f" "$SR/i" \
  && up_commit "$SR/i" forge && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=solo\n'; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SR/i.a"); sr_matrix grow "$SR/i" 2 2 skip; sr_report "grow"
else bad "0269 stopped grow: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-grow-2-0269

# >>> SHARD-BEGIN stopped-refresh-0269 tier=slow cost=196
if shard_region stopped-refresh-0269; then
SR="$WORK/stopped-refresh-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.a" retrofit 'trunk=main\n' && sr_stamp "$SR/i.a" "$SR/i" \
  && up_commit "$SR/i" stamp && sr_upgrade "$SR/t" "$SR/i"; then
  SR_CMD=(bash "$SR/t/scripts/refresh-instance.sh" --apply); sr_matrix upgrade "$SR/i" 1 1 skip; sr_report "upgrade"
else bad "0269 stopped upgrade: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-refresh-0269

# >>> SHARD-BEGIN stopped-forge-refresh-0269 tier=slow cost=54
if shard_region stopped-forge-refresh-0269; then
SR="$WORK/stopped-forge-refresh-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && us_repo "$SR/i" && echo r > "$SR/i/README.md" && up_commit "$SR/i" r && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=forge\n' \
  && sr_stamp "$SR/i.a" "$SR/i" && up_commit "$SR/i" add \
  && jq '.plugin.version = "2.20.0"' "$SR/i/.claude/sdd.json" > "$SR/i.sdd" && cat "$SR/i.sdd" > "$SR/i/.claude/sdd.json" && up_commit "$SR/i" older \
  && rm_tree "$SR/t" && up_old "$SR/t" "$SR/i" .claude/hooks/forge-check.sh .github/workflows/setlist-forge-check.yml; then
  SR_CMD=(bash "$SR/t/scripts/refresh-instance.sh" --apply); sr_matrix "forge upgrade" "$SR/i"; sr_report "upgrade of a forge add"
else bad "0269 stopped upgrade of a forge add: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-forge-refresh-0269

# >>> SHARD-BEGIN stopped-grow-refresh-0269 tier=slow cost=209
if shard_region stopped-grow-refresh-0269; then
SR="$WORK/stopped-grow-refresh-0269"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_bin "$SR_B" && sr_retro "$SR/i" && sr_answers "$SR/i.a" retrofit 'trunk=main\nprofile=solo\n' && sr_stamp "$SR/i.a" "$SR/i" && up_commit "$SR/i" solo; then
  SR_CMD=(bash "$ROOT/scripts/refresh-instance.sh" --apply --grow); sr_matrix "upgrade grow" "$SR/i"; sr_report "upgrade grow"
else bad "0269 stopped upgrade grow: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-grow-refresh-0269

# =============================================================================
# THE NOTE ITSELF: never committed by accident, a note of another run or another clone refused by name and never
# finished from, one that does not parse refused, the remove refusing while one stands, the new stamp finished, and
# the day of the stopped run kept.
# =============================================================================
sr_stop() { # sr_stop <dir> <step> <signal> [<day>]: SR_CMD stopped once
  SR_DAY="${4:-2026-12-01}" sr_go "$1" "$2" "$3"
}
sr_same() { # sr_same <dir> <snap file>: nothing moved since the snapshot
  sr_snap "$1" | cmp -s - "$2"
}
sr_note() { jq -r ".$2 // empty" "$1/.claude/setlist-run.json" 2>/dev/null; } # sr_note <dir> <field>

# >>> SHARD-BEGIN stopped-note-0269 tier=slow cost=30
if shard_region stopped-note-0269; then
SN="$WORK/stopped-note-0269"; SR_B="$SN/bin"; mkdir -p "$SN"
if sr_bin "$SR_B" && sr_retro "$SN/i" && sr_answers "$SN/i.a" retrofit 'trunk=main\n' && sr_keep "$SN/i"; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SN/i.a")
  # a: a commit of everything during a stopped run takes no note
  sr_stop "$SN/i" 12 KILL; SN_B=""
  [[ -f "$SN/i/.claude/setlist-run.json" ]] || SN_B="[no note after the stop: $(tail -n 1 "$SN/i.out1")]"
  git -C "$SN/i" add -A && git -C "$SN/i" diff --cached --name-only | grep -q 'setlist-run' && SN_B="$SN_B [git add -A staged the note]"
  git -C "$SN/i" reset -q
  up_is "0269 note a: a run stopped part way leaves its note, and git add -A stages everything else and not the note (the exclude file of the clone names it)" "$SN_B"

  # b: a note of another clone or machine is refused by name, and nothing moves
  jq '.where = "another-host:/elsewhere"' "$SN/i/.claude/setlist-run.json" > "$SN/note" && cat "$SN/note" > "$SN/i/.claude/setlist-run.json"
  sr_snap "$SN/i" > "$SN/before"; sr_go "$SN/i"; SN_B=""
  [[ "$SR_RC" -ne 0 ]] && grep -q 'ST-RUN-STOPPED.*written for another directory' "$SN/i.out2" || SN_B="[rc=$SR_RC $(tail -n 2 "$SN/i.out2" | tr '\n' ' ' | cut -c1-200)]"
  sr_same "$SN/i" "$SN/before" || SN_B="$SN_B [it wrote]"
  up_is "0269 note b: a note written for another directory is refused by ST-RUN-STOPPED, and nothing is written" "$SN_B"

  # c: a note a checkout brought (tracked by git) is refused the same way
  sr_restore "$SN/i"; sr_stop "$SN/i" 12 KILL; git -C "$SN/i" add -f .claude/setlist-run.json && git -C "$SN/i" -c core.hooksPath=/dev/null commit -qm note
  sr_snap "$SN/i" > "$SN/before"; sr_go "$SN/i"; SN_B=""
  [[ "$SR_RC" -ne 0 ]] && grep -q 'ST-RUN-STOPPED.*came in with a checkout' "$SN/i.out2" || SN_B="[rc=$SR_RC $(tail -n 2 "$SN/i.out2" | tr '\n' ' ' | cut -c1-200)]"
  sr_same "$SN/i" "$SN/before" || SN_B="$SN_B [it wrote]"
  up_is "0269 note c: a note git tracks, as one a checkout brings, is refused by ST-RUN-STOPPED, and nothing is written" "$SN_B"
  git -C "$SN/i" reset -q --hard HEAD~1

  # d: a note that does not parse, or parses to less than a note, is refused, never read as absent
  SN_B=""
  for SN_T in '{' '{}' '[]' 'null'; do
    sr_restore "$SN/i"; sr_stop "$SN/i" 12 KILL; printf '%s\n' "$SN_T" > "$SN/i/.claude/setlist-run.json"
    sr_snap "$SN/i" > "$SN/before"; sr_go "$SN/i"
    [[ "$SR_RC" -ne 0 ]] && grep -q 'ST-RUN-STOPPED.*could not be read' "$SN/i.out2" || SN_B="$SN_B [$SN_T: rc=$SR_RC $(tail -n 1 "$SN/i.out2" | cut -c1-160)]"
    sr_same "$SN/i" "$SN/before" || SN_B="$SN_B [$SN_T: it wrote]"
  done
  up_is "0269 note d: a note that is not JSON, or is JSON and no note, is refused by ST-RUN-STOPPED as unreadable, and nothing is written" "$SN_B"

  # e: other answers, and another command, are refused and name the command to run again
  sr_restore "$SN/i"; sr_stop "$SN/i" 12 KILL; sr_snap "$SN/i" > "$SN/before"; SN_B=""
  sr_answers "$SN/o.a" retrofit 'trunk=main\nproject_name=Other\n'; SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SN/o.a"); sr_go "$SN/i"
  [[ "$SR_RC" -ne 0 ]] && grep -q 'ST-RUN-STOPPED.*left by a stopped /setlist-sdd:retrofit' "$SN/i.out2" || SN_B="[answers: rc=$SR_RC $(tail -n 1 "$SN/i.out2" | cut -c1-160)]"
  SR_CMD=(bash "$ROOT/scripts/refresh-instance.sh" --apply); sr_go "$SN/i"
  [[ "$SR_RC" -ne 0 ]] && grep -q 'ST-RUN-STOPPED.*left by a stopped /setlist-sdd:retrofit' "$SN/i.out2" && grep -q 'Next: run /setlist-sdd:retrofit again' "$SN/i.out2" || SN_B="$SN_B [upgrade: rc=$SR_RC $(tail -n 1 "$SN/i.out2" | cut -c1-160)]"
  sr_same "$SN/i" "$SN/before" || SN_B="$SN_B [it wrote]"
  up_is "0269 note e: a stopped retrofit's note refuses a retrofit with other answers and an upgrade, each naming the command to run again, and nothing is written" "$SN_B"

  # f: the remove refuses while a note stands, and takes nothing
  SN_P="$(us_run --yes "$SN/i" 2>&1 </dev/null)"; SN_R=$?; SN_B=""
  [[ "$SN_R" -ne 0 ]] && grep -q 'ST-RUN-STOPPED' <<< "$SN_P" || SN_B="[rc=$SN_R $(tail -n 1 <<< "$SN_P" | cut -c1-160)]"
  sr_same "$SN/i" "$SN/before" || SN_B="$SN_B [it removed]"
  up_is "0269 note f: /setlist-sdd:remove refuses by ST-RUN-STOPPED while a stopped run's note stands, and removes nothing" "$SN_B"

  # g: the same command run again on another day records the day the stopped run began
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SN/i.a"); sr_restore "$SN/i"; sr_go "$SN/i" 0; sr_snap "$SN/i" > "$SN/ctl"
  sr_restore "$SN/i"; sr_stop "$SN/i" 20 KILL; SR_DAY=2026-12-02 sr_go "$SN/i"; SN_B=""
  [[ "$SR_RC" -eq 0 ]] && sr_same "$SN/i" "$SN/ctl" || SN_B="[rc=$SR_RC $(sr_snap "$SN/i" | diff "$SN/ctl" - | grep '^[<>]' | head -n 4 | tr '\n' ' ' | cut -c1-200)]"
  grep -q 'finished what a /setlist-sdd:retrofit that was stopped had begun' "$SN/i.out2" || SN_B="$SN_B [not said]"
  up_is "0269 note g: a retrofit stopped one day and run again the next ends as the run of the first day, and says it finished what the stopped run began" "$SN_B"
else bad "0269 note: the fixture" "could not be built"; fi

# h: a new stamp stopped by TERM is finished by the same command; a non-empty target with no note is refused as before
if us_repo "$SN/n" && sr_answers "$SN/n.a" new && sr_keep "$SN/n"; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SN/n.a"); sr_stop "$SN/n" 15 TERM; SN_B=""
  grep -q 'run the same command again' "$SN/n.out1" || SN_B="[the stop did not say so: $(tail -n 1 "$SN/n.out1" | cut -c1-160)]"
  sr_go "$SN/n"; [[ "$SR_RC" -eq 0 ]] && grep -q 'finished what a /setlist-sdd:new that was stopped had begun' "$SN/n.out2" || SN_B="$SN_B [again rc=$SR_RC $(tail -n 1 "$SN/n.out2" | cut -c1-160)]"
  [[ ! -e "$SN/n/.claude/setlist-run.json" ]] || SN_B="$SN_B [the note stayed]"
  up_is "0269 note h: a new stamp stopped by TERM says to run the same command again, and that run finishes it" "$SN_B"
  sr_restore "$SN/n"; sr_stop "$SN/n" 15 TERM; mv "$SN/n/.claude/setlist-run.json" "$SN/n.note"; sr_snap "$SN/n" > "$SN/before"; sr_go "$SN/n"; SN_B=""
  [[ "$SR_RC" -ne 0 ]] && grep -q 'ST-TARGET-NOT-EMPTY' "$SN/n.out2" || SN_B="[rc=$SR_RC $(tail -n 1 "$SN/n.out2" | cut -c1-160)]"
  sr_same "$SN/n" "$SN/before" || SN_B="$SN_B [it wrote]"
  up_is "0269 note h: a new stamp into a target that holds files and no note of a stopped run is refused by ST-TARGET-NOT-EMPTY, as before" "$SN_B"
else bad "0269 note h: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-note-0269

# =============================================================================
# THE WRITE CHECK STOPPED (0285). Before the note of the run, each writer makes one empty file in each directory it will
# write in, and removes it. The same matrix, with the step moved there: the run is stopped as it removes such a file.
# =============================================================================
sr_probe_bin() { # sr_probe_bin <dir>: as sr_bin, with one step, the rm of an empty file
  local rmp; rmp="$(command -v rm)"; sr_bin "$1" || return 1
  "$rmp" -f -- "$1/step/mv" "$1/step/git"
  printf '#!/bin/bash\nfor a in "$@"; do :; done\nif [ -f "$a" ] && [ ! -s "$a" ]; then . %q rm "$@"; fi\nexec %q "$@"\n' "$1/step/stop.sh" "$rmp" > "$1/step/rm"
  chmod +x "$1/step/rm"
}
sr_probe_report() { # sr_probe_report <label>
  up_is "0285 write check $1: stopped at steps $SR_SPAN $SR_BY, each with an empty file of the check standing, the same command run again ends as the run never stopped, with no empty file and no file of the check left" "$SR_BAD${SR_RBAD:+ [a remove after it differs: states$SR_RBAD]}"
}
sr_probe_left() { ( cd "$1" && find . -path ./.git -prune -o -name '.setlist-write-probe*' -print ); } # sr_probe_left <dir>
sr_probe_stamp() { # sr_probe_stamp <dir>: a retrofit about to be stamped, SR_CMD set
  sr_retro "$1" && sr_answers "$1.a" retrofit 'trunk=main\n' && SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$1.a")
}
sr_probe_grow() { # sr_probe_grow <dir>: a forge check about to grow, SR_CMD set
  sr_retro "$1" && sr_answers "$1.f" retrofit 'trunk=main\nprofile=forge\n' && sr_stamp "$1.f" "$1" \
    && up_commit "$1" forge && sr_answers "$1.a" retrofit 'trunk=main\nprofile=solo\n' && SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$1.a")
}
sr_probe_up() { # sr_probe_up <dir>: an older instance with no CODEOWNERS, about to be upgraded, SR_CMD set
  sr_retro "$1" && sr_answers "$1.a" retrofit 'trunk=main\n' && sr_stamp "$1.a" "$1" && rm -f "$1/.github/CODEOWNERS" \
    && up_commit "$1" stamp && sr_upgrade "$1.t" "$1" && SR_CMD=(bash "$1.t/scripts/refresh-instance.sh" --apply)
}

# Catches: an empty file of the check taken for one of the user, and kept, by the run again (a first stamp, a grow, an upgrade).
# >>> SHARD-BEGIN write-check-edges-0285 tier=fast cost=60
if shard_region write-check-edges-0285; then
SR="$WORK/write-check-edges-0285"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_probe_bin "$SR_B"; then
  for sr_w in stamp grow up; do
    if "sr_probe_$sr_w" "$SR/$sr_w"; then sr_matrix "check-$sr_w" "$SR/$sr_w" 1 1 only; sr_probe_report "$sr_w"
    else bad "0285 write check $sr_w: the fixture" "could not be built"; fi
  done
else bad "0285 write check: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END write-check-edges-0285

# Catches: the same at every directory the check asks, and by TERM, INT and HUP.
# >>> SHARD-BEGIN write-check-stops-0285 tier=slow cost=200
if shard_region write-check-stops-0285; then
SR="$WORK/write-check-stops-0285"; SR_B="$SR/bin"; mkdir -p "$SR"
if sr_probe_bin "$SR_B"; then
  for sr_w in stamp grow up; do
    if "sr_probe_$sr_w" "$SR/$sr_w"; then sr_matrix "check-$sr_w" "$SR/$sr_w" 1 1 skip; sr_probe_report "$sr_w, every directory"
    else bad "0285 write check $sr_w, every directory: the fixture" "could not be built"; fi
  done
else bad "0285 write check, every directory: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END write-check-stops-0285

# >>> SHARD-BEGIN write-check-own-0285 tier=fast cost=40
if shard_region write-check-own-0285; then
SR="$WORK/write-check-own-0285"; SR_B="$SR/bin"; mkdir -p "$SR"
# Catches: an empty file the user had taken out by the run after a stopped check.
SW_B=""
if sr_probe_bin "$SR_B" && sr_probe_stamp "$SR/u"; then
  mkdir -p "$SR/u/specs"; : > "$SR/u/CLAUDE.md"; : > "$SR/u/specs/STATUS.md"; up_commit "$SR/u" own
  for sr_w in 1 2 3; do sr_go "$SR/u" "$sr_w" KILL; [[ "$SR_RC" -eq 137 ]] || SW_B="$SW_B [stop $sr_w: rc=$SR_RC]"; done
  sr_go "$SR/u"; [[ "$SR_RC" -eq 0 ]] || SW_B="$SW_B [again: rc=$SR_RC]"
  for sr_w in CLAUDE.md specs/STATUS.md; do [[ -f "$SR/u/$sr_w" && ! -s "$SR/u/$sr_w" ]] || SW_B="$SW_B [$sr_w is not the empty file the user had]"; done
  [[ -z "$(sr_probe_left "$SR/u")" ]] || SW_B="$SW_B [left: $(sr_probe_left "$SR/u" | tr '\n' ' ')]"
else SW_B="[the fixture could not be built]"; fi
up_is "0285 write check own a: the empty files a user had stand after three stopped checks and the run again" "$SW_B"
# Catches: a file of the check that somebody has written in since, removed or written over by the run again.
SW_B=""
if sr_probe_stamp "$SR/w"; then
  sr_go "$SR/w" 1 KILL; SR_N="$(cat "$SR/w"/.setlist-write-probe.*.note "$SR/w"/.claude/.setlist-write-probe.*.note 2>/dev/null | sed -n 's/^f //p')"
  if [[ -n "$SR_N" && -f "$SR/w/$SR_N" && ! -s "$SR/w/$SR_N" ]]; then
    printf '{}\n' > "$SR/w/$SR_N"; sr_go "$SR/w"
    [[ "$SR_RC" -eq 0 && "$(cat "$SR/w/$SR_N")" == '{}' ]] || SW_B="$SW_B [rc=$SR_RC, $SR_N now holds: $(head -c 80 "$SR/w/$SR_N" | tr '\n' ' ')]"
    grep -qF "left $SR_N as it is" "$SR/w.out2" || SW_B="$SW_B [not named: $(head -n 2 "$SR/w.out2" | tr '\n' ' ' | cut -c1-200)]"
    [[ -z "$(sr_probe_left "$SR/w")" ]] || SW_B="$SW_B [left: $(sr_probe_left "$SR/w" | tr '\n' ' ')]"
  else SW_B="[the stopped check left no note naming its empty file: '$SR_N']"; fi
else SW_B="[the fixture could not be built]"; fi
up_is "0285 write check own b: a file of a stopped check that holds bytes now is left as it is and named" "$SW_B"
# Catches: the file a stopped check of an older plugin left, read by no run; and a report that removes something.
SW_B=""
if sr_probe_up "$SR/s"; then
  : > "$SR/s/.claude/hooks/.setlist-write-probe.4242"; echo mine > "$SR/s/.githooks/.setlist-write-probe.4343"
  sr_go "$SR/s" 1 KILL; sr_snap "$SR/s" > "$SR/s.before"
  up_env bash "$SR/s.t/scripts/refresh-instance.sh" "$SR/s" > "$SR/s.rep" 2>&1 </dev/null
  sr_same "$SR/s" "$SR/s.before" || SW_B="$SW_B [the report moved something]"
  grep -q 'would be removed.*\.setlist-write-probe\.4242' "$SR/s.rep" || SW_B="$SW_B [the report does not name the older one]"
  sr_go "$SR/s"; [[ "$SR_RC" -eq 0 ]] || SW_B="$SW_B [again: rc=$SR_RC]"
  [[ "$(sr_probe_left "$SR/s")" == ./.githooks/.setlist-write-probe.4343 && "$(cat "$SR/s/.githooks/.setlist-write-probe.4343")" == mine ]] || SW_B="$SW_B [left: $(sr_probe_left "$SR/s" | tr '\n' ' ')]"
  grep -q 'left for you to read and delete.*\.setlist-write-probe\.4343' "$SR/s.out2" || SW_B="$SW_B [the one with bytes is not named]"
else SW_B="[the fixture could not be built]"; fi
up_is "0285 write check own c: an upgrade removes the empty file a check of an older plugin left, names one that holds bytes, and its report removes nothing" "$SW_B"
# Catches: a note that names a path outside the target, or one behind a link, followed.
SW_B=""
if sr_probe_stamp "$SR/x"; then
  mkdir -p "$SR/out" "$SR/x/real"; : > "$SR/out/empty"; : > "$SR/x/real/empty"; ln -s real "$SR/x/link"; : > "$SR/x/cut"
  printf 'setlist-write-probe\nf ../out/empty\nend\n' > "$SR/x/.setlist-write-probe.11.note"
  printf 'setlist-write-probe\nf link/empty\nend\n' > "$SR/x/.setlist-write-probe.12.note"
  printf 'setlist-write-probe\nf cut' > "$SR/x/.setlist-write-probe.13.note"
  sr_go "$SR/x"; [[ "$SR_RC" -eq 0 ]] || SW_B="$SW_B [rc=$SR_RC]"
  for sr_w in "$SR/out/empty" "$SR/x/real/empty" "$SR/x/cut"; do [[ -f "$sr_w" ]] || SW_B="$SW_B [${sr_w#"$SR"/} is gone]"; done
  [[ -z "$(sr_probe_left "$SR/x")" ]] || SW_B="$SW_B [left: $(sr_probe_left "$SR/x" | tr '\n' ' ')]"
else SW_B="[the fixture could not be built]"; fi
up_is "0285 write check own d: a note that names a path outside the target or behind a link, or one cut short, removes no file" "$SW_B"
fi; shard_region_end
# <<< SHARD-END write-check-own-0285

# =============================================================================
# THE ROWS, each in its own shape: the late record asked before any write, the copies of the forge path named, the
# workflow delivered as new and recorded, a save made while the upgrade runs, a kept record with an empty mode, the
# stamp ending on an unset value, and a config whose recorded blob only a refresh moved.
# =============================================================================
sr_up_fixture() { # sr_up_fixture <dir> <tree>: a retrofit committed, then made one an older release left
  sr_retro "$1" && sr_answers "$1.a" retrofit 'trunk=main\n' && sr_stamp "$1.a" "$1" && up_commit "$1" stamp && sr_upgrade "$2" "$1"
}
sr_save_cp() { # sr_save_cp <dir>: a cp that, staging the source named SR_SAVE, adds a line to the file it will replace
  local cpp; cpp="$(command -v cp)"; mkdir -p "$1"
  printf '#!/bin/bash\nfor a in "$@"; do :; done; s="${@:$#-1:1}"\ncase "$a" in */.setlist-new.*) [ "${s##*/}" != "$SR_SAVE" ] || printf "# a line saved while the upgrade ran\\n" >> "${a%%/.setlist-new.*}/$SR_SAVE" ;; esac\nexec %q "$@"\n' "$cpp" > "$1/cp"
  chmod +x "$1/cp"
}

# >>> SHARD-BEGIN stopped-rows-0269 tier=slow cost=164
if shard_region stopped-rows-0269; then
SW="$WORK/stopped-rows-0269"; SR_B="$SW/bin"; mkdir -p "$SW"
sr_bin "$SR_B"

# R2-4: an upgrade stopped at its last step, the record then locked: the run again refuses before any write
if sr_retro "$SW/r" && sr_answers "$SW/r.a" retrofit 'trunk=main\n' && sr_stamp "$SW/r.a" "$SW/r" && up_commit "$SW/r" stamp \
  && rm_tree "$SW/t" && up_old "$SW/t" "$SW/r" .claude/hooks/scope-hook.sh .claude/agents/spec-reader.md && sr_keep "$SW/r"; then
  SR_CMD=(bash "$SW/t/scripts/refresh-instance.sh" --apply); sr_go "$SW/r" 0; SW_N="$(cat "$SW/r.cnt")"; sr_restore "$SW/r"
  sr_stop "$SW/r" "$SW_N" KILL
  if chflags uchg "$SW/r/.claude/stamp-record.json" 2>/dev/null && ! touch -c -r "$SW/r/.claude/stamp-record.json" "$SW/r/.claude/stamp-record.json" 2>/dev/null; then
    sr_snap "$SW/r" > "$SW/before"; sr_go "$SW/r"; chflags nouchg "$SW/r/.claude/stamp-record.json"; SW_B=""
    [[ "$SR_RC" -eq 1 ]] && grep -q 'ST-PREFLIGHT-REFUSED' "$SW/r.out2" && grep -q 'stamp-record.json.* cannot be changed or replaced' "$SW/r.out2" || SW_B="[rc=$SR_RC $(tail -n 3 "$SW/r.out2" | tr '\n' ' ' | cut -c1-240)]"
    sr_same "$SW/r" "$SW/before" || SW_B="$SW_B [it wrote]"
    up_is "0269 R2-4: an upgrade stopped before its record moved, run again with the record locked, refuses in its pre-flight naming the record, and writes nothing" "$SW_B"
  else chflags nouchg "$SW/r/.claude/stamp-record.json" 2>/dev/null; skip "0269 R2-4: this file system offers no user immutable flag"; fi
else bad "0269 R2-4: the fixture" "could not be built"; fi

# R2-5: the forge path's copy of the config, kept by cp, is removed by the run again and named
if us_repo "$SW/f" && echo r > "$SW/f/README.md" && up_commit "$SW/f" r && sr_answers "$SW/f.a" retrofit 'trunk=main\nprofile=forge\n' \
  && sr_stamp "$SW/f.a" "$SW/f" && up_commit "$SW/f" add \
  && jq '.plugin.version = "2.20.0"' "$SW/f/.claude/sdd.json" > "$SW/f.sdd" && cat "$SW/f.sdd" > "$SW/f/.claude/sdd.json" && up_commit "$SW/f" older; then
  SR_CMD=(bash "$ROOT/scripts/refresh-instance.sh" --apply); SW_K=""
  sr_keep "$SW/f"; sr_go "$SW/f" 0; SW_K="$(awk -F'\t' '$2 ~ /\.claude\/sdd\.json$/ { print $1; exit }' "$SW/f.steps")"; sr_restore "$SW/f"
  sr_stop "$SW/f" "${SW_K:-0}" KILL; SW_B=""
  SW_C="$(cd "$SW/f" && find .claude -name 'sdd.json.before.*' | head -n 1)"
  [[ -n "$SW_C" ]] || SW_B="[no copy at step ${SW_K:-none}]"
  sr_go "$SW/f"; [[ "$SR_RC" -eq 0 ]] && grep -qF "removed $SW_C, a temporary copy the run that was stopped left" "$SW/f.out2" || SW_B="$SW_B [rc=$SR_RC, not named: $(grep -c removed "$SW/f.out2")]"
  [[ -z "$SW_C" || ! -e "$SW/f/$SW_C" ]] || SW_B="$SW_B [the copy stayed]"
  up_is "0269 R2-5: an upgrade of a forge add stopped at the config's rename leaves the copy of the config, and the run again removes it and names it" "$SW_B"
else bad "0269 R2-5: the fixture" "could not be built"; fi

# R2-7: the workflow delivered as new is recorded by the run again after a stop past it; the one-line mutant of the
# loop that records it does not, so the case reads that loop
if sr_retro "$SW/w" && sr_answers "$SW/w.a" retrofit 'trunk=main\n' && sr_stamp "$SW/w.a" "$SW/w" \
  && jq 'del(.files[".github/workflows/setlist-forge-check.yml"])' "$SW/w/.claude/stamp-record.json" > "$SW/w.rec" \
  && cat "$SW/w.rec" > "$SW/w/.claude/stamp-record.json" && mv "$SW/w/.github/workflows/setlist-forge-check.yml" "$SW/w.yml" \
  && up_commit "$SW/w" stamp && rm_tree "$SW/m" \
  && sed 's#^  for __p in .github/CODEOWNERS .github/workflows/setlist-forge-check.yml; do$#  for __p in .github/CODEOWNERS; do#' "$ROOT/scripts/refresh-instance.sh" > "$SW/m/scripts/refresh-instance.sh" \
  && ! cmp -s "$ROOT/scripts/refresh-instance.sh" "$SW/m/scripts/refresh-instance.sh" && sr_keep "$SW/w"; then
  SR_CMD=(bash "$ROOT/scripts/refresh-instance.sh" --apply); sr_go "$SW/w" 0; SW_N="$(cat "$SW/w.cnt")"
  SW_K="$(awk -F'\t' '$2 ~ /setlist-forge-check\.yml$/ { print $1; exit }' "$SW/w.steps")"; SW_B=""; SW_M=""
  for ((SW_I = ${SW_K:-1} + 1; SW_I <= SW_N; SW_I++)); do
    SR_CMD=(bash "$ROOT/scripts/refresh-instance.sh" --apply); sr_restore "$SW/w"; sr_stop "$SW/w" "$SW_I" KILL; sr_go "$SW/w"
    [[ "$SR_RC" -eq 0 && "$(up_rec "$SW/w" .github/workflows/setlist-forge-check.yml)" == "$(up_blob "$SW/w/.github/workflows/setlist-forge-check.yml")" ]] || SW_B="$SW_B [$SW_I: rc=$SR_RC]"
    SR_CMD=(bash "$SW/m/scripts/refresh-instance.sh" --apply); sr_restore "$SW/w"; sr_stop "$SW/w" "$SW_I" KILL; sr_go "$SW/w"
    [[ "$(up_rec "$SW/w" .github/workflows/setlist-forge-check.yml)" != none ]] || SW_M="$SW_M $SW_I"
  done
  [[ -n "$SW_K" ]] || SW_B="[the workflow was not delivered]"
  [[ -n "$SW_M" ]] || SW_B="$SW_B [the mutant that leaves the workflow out of the loop recorded it too]"
  up_is "0269 R2-7: an upgrade that delivers the workflow as new, stopped at each step after it, records the workflow when run again; the mutant of that loop does not" "$SW_B"
else bad "0269 R2-7: the fixture" "could not be built"; fi

# V:L24: a save made after the upgrade decided and before its rename is kept, in a file and in the git hook set
for SW_S in scope-hook.sh:.claude/hooks pre-commit:.githooks; do
  SW_F="${SW_S#*:}/${SW_S%%:*}"; SW_D="$SW/s.${SW_S%%:*}"
  if sr_up_fixture "$SW_D" "$SW_D.t" && sr_save_cp "$SW_D.bin"; then
    SW_R=0; SW_O="$(SR_SAVE="${SW_S%%:*}" PATH="$SW_D.bin:$PATH" up_env bash "$SW_D.t/scripts/refresh-instance.sh" --apply "$SW_D" 2>&1 </dev/null)" || SW_R=$?; SW_B=""
    grep -q '^# a line saved while the upgrade ran$' "$SW_D/$SW_F" || SW_B="[the saved line is gone: rc=$SW_R]"
    [[ "$SW_R" -ne 0 ]] && grep -q "${SW_S%%:*} changed while this ran, so it was not replaced" <<< "$SW_O" || SW_B="$SW_B [rc=$SW_R $(tail -n 2 <<< "$SW_O" | tr '\n' ' ' | cut -c1-200)]"
    up_is "0269 V:L24: a line saved in $SW_F after the upgrade read it and before the rename is kept, and the upgrade says so and stops" "$SW_B"
  else bad "0269 V:L24: the fixture of $SW_F" "could not be built"; fi
done

# V:L77: a kept record whose mode is empty or blank is read as one with no mode
if sr_retro "$SW/e" && sr_answers "$SW/e.a" retrofit 'trunk=main\n' && sr_stamp "$SW/e.a" "$SW/e" && up_commit "$SW/e" stamp; then
  SW_B=""
  for SW_V in '""' '" "'; do
    jq ".mode = $SW_V" "$SW/e/.claude/stamp-record.json" > "$SW/e.rec" && cat "$SW/e.rec" > "$SW/e/.claude/stamp-record.json" && up_commit "$SW/e" "mode $SW_V"
    SW_O="$(up_env bash "$ROOT/scripts/stamp.sh" "$SW/e.a" "$SW/e" 2>&1 </dev/null)"; SW_R=$?
    ! grep -q 'ST-CONFIG-UNREADABLE' <<< "$SW_O" || SW_B="$SW_B [$SW_V: rc=$SW_R $(grep -m 1 'ST-CONFIG-UNREADABLE' <<< "$SW_O" | cut -c1-160)]"
    git -C "$SW/e" checkout -q -- . && git -C "$SW/e" clean -fdxq
  done
  up_is "0269 V:L77: a retrofit over a kept record whose mode is empty or blank reads it as no mode, not as a record it could not read" "$SW_B"
else bad "0269 V:L77: the fixture" "could not be built"; fi

# V:L97: the stamp ending on an unset value after its summary exits 1 with its stop line, never 0
if rm_tree "$SW/u" && awk '{ print } /^echo "stamp.sh: phase 2 \(tailored generation\) still owes/ { print ": \"$SETLIST_NOT_SET_0269\"" }' "$ROOT/scripts/stamp.sh" > "$SW/u/scripts/stamp.sh" \
  && grep -q 'SETLIST_NOT_SET_0269' "$SW/u/scripts/stamp.sh" && us_repo "$SW/ui" && sr_answers "$SW/ui.a" new; then
  SW_R=0; SW_O="$(up_env bash "$SW/u/scripts/stamp.sh" "$SW/ui.a" "$SW/ui" 2>&1 </dev/null)" || SW_R=$?
  if [[ "$SW_R" -eq 1 ]] && grep -q '^stamp.sh: \[' <<< "$SW_O"; then ok "0269 V:L97: the stamp ending on an unset value after its summary exits 1 and prints its stop line"
  else bad "0269 V:L97: the stamp ending on an unset value after its summary exits 1 and prints its stop line" "rc=$SW_R $(tail -n 2 <<< "$SW_O" | tr '\n' ' ' | cut -c1-200)"; fi
else bad "0269 V:L97: the fixture" "could not be built"; fi

# 0260-R: a config that differs from its recorded blob only in the fields a refresh writes has its entry moved, and
# a remove takes it; a config changed in another field keeps its entry, and a remove leaves it
SW_B=""
for SW_X in version other gates; do
  if sr_retro "$SW/c.$SW_X" && sr_answers "$SW/c.$SW_X.a" retrofit 'trunk=main\n' && sr_stamp "$SW/c.$SW_X.a" "$SW/c.$SW_X" && up_commit "$SW/c.$SW_X" stamp; then
    SW_J='.plugin.version = "2.20.0"'
    case "$SW_X" in other) SW_J="$SW_J | .scan_exclusions = [\"vendor/\"]" ;; gates) SW_J="$SW_J | .gates = {commit: \"true\", close: \"\", push: \"\"}" ;; esac
    jq "$SW_J" "$SW/c.$SW_X/.claude/sdd.json" > "$SW/c.$SW_X.sdd" && cat "$SW/c.$SW_X.sdd" > "$SW/c.$SW_X/.claude/sdd.json" && up_commit "$SW/c.$SW_X" older
    up_run "$ROOT" --apply "$SW/c.$SW_X"; up_commit "$SW/c.$SW_X" upgraded
    SW_P="$(rm_section "$(us_run --dry-run "$SW/c.$SW_X" 2>&1 </dev/null)" "Will remove")"
    if [[ "$SW_X" == version ]]; then
      [[ "$UP_RC" -eq 0 && "$(up_rec "$SW/c.$SW_X" .claude/sdd.json)" == "$(up_blob "$SW/c.$SW_X/.claude/sdd.json")" ]] || SW_B="$SW_B [version: rc=$UP_RC, the entry not moved]"
      grep -qx '\.claude/sdd\.json' <<< "$SW_P" || SW_B="$SW_B [version: the remove leaves the config]"
    else
      [[ "$UP_RC" -eq 0 && "$(up_rec "$SW/c.$SW_X" .claude/sdd.json)" != "$(up_blob "$SW/c.$SW_X/.claude/sdd.json")" ]] || SW_B="$SW_B [$SW_X: rc=$UP_RC, the entry moved]"
      ! grep -qx '\.claude/sdd\.json' <<< "$SW_P" || SW_B="$SW_B [$SW_X: the remove takes a config a person changed]"
    fi
  else SW_B="$SW_B [$SW_X: the fixture could not be built]"; fi
done
up_is "0260-R: an upgrade moves the config's entry where the config differs from its recorded blob only in the fields an upgrade writes, so a remove takes it; a config changed and committed in another field, or given gates, keeps its entry and is left" "$SW_B"

# The chain: a pass-through a stopped retrofit or upgrade wrote is recorded by the run again
sr_chain() { # sr_chain <dir>: a small project whose hooks ran from a husky layer with a commit-msg hook
  sr_retro "$1" && mkdir -p "$1/.husky/_" \
    && printf '#!/bin/sh\nexit 0\n' > "$1/.husky/_/pre-commit" && printf '#!/bin/sh\nexit 0\n' > "$1/.husky/_/commit-msg" \
    && chmod +x "$1/.husky/_/pre-commit" "$1/.husky/_/commit-msg" && up_commit "$1" husky && git -C "$1" config core.hooksPath .husky/_
}
SW_B=""
if sr_chain "$SW/h" && sr_answers "$SW/h.a" retrofit 'trunk=main\n' && sr_keep "$SW/h"; then
  SR_CMD=(bash "$ROOT/scripts/stamp.sh" "$SW/h.a"); sr_go "$SW/h" 0; sr_snap "$SW/h" > "$SW/h.ctl"
  SW_K="$(awk -F'\t' '$2 ~ /\.githooks\/commit-msg$/ { print $1; exit }' "$SW/h.steps")"; SW_N="$(cat "$SW/h.cnt")"
  [[ -n "$SW_K" && "$(up_rec "$SW/h" .githooks/commit-msg)" != none ]] || SW_B="[the control wrote no recorded pass-through: step ${SW_K:-none}]"
  SW_V="$(awk -F'\t' '$2 ~ / setlist-stamp\.hooksPath / { print $1; exit }' "$SW/h.steps")" # the layer recorded as there before
  [[ -n "$SW_V" ]] || SW_B="$SW_B [the control recorded no layer from before]"
  for SW_I in $(( ${SW_K:-1} + 1 )) ${SW_V:+"$SW_V"} $(( SW_N - 1 )) "$SW_N"; do
    sr_restore "$SW/h"; sr_stop "$SW/h" "$SW_I" KILL; sr_go "$SW/h"
    [[ "$SR_RC" -eq 0 ]] && sr_same "$SW/h" "$SW/h.ctl" || SW_B="$SW_B [retrofit $SW_I: rc=$SR_RC $(sr_snap "$SW/h" | diff "$SW/h.ctl" - | grep '^[<>]' | head -n 3 | tr '\n' ' ' | cut -c1-160)]"
  done
  # the upgrade: a stamped instance that a husky layer joins after the stamp, so the upgrade chains it
  if sr_retro "$SW/hu" && sr_answers "$SW/hu.a" retrofit 'trunk=main\n' && sr_stamp "$SW/hu.a" "$SW/hu" && mkdir -p "$SW/hu/.husky/_" \
    && printf '#!/bin/sh\nexit 0\n' > "$SW/hu/.husky/_/commit-msg" && chmod +x "$SW/hu/.husky/_/commit-msg" && up_commit "$SW/hu" stamp \
    && git -C "$SW/hu" config core.hooksPath .husky/_ && sr_keep "$SW/hu"; then
    SR_CMD=(bash "$ROOT/scripts/refresh-instance.sh" --apply); sr_go "$SW/hu" 0; sr_snap "$SW/hu" > "$SW/hu.ctl"
    SW_K="$(awk -F'\t' '$2 ~ /\.githooks\/commit-msg$/ { print $1; exit }' "$SW/hu.steps")"; SW_N="$(cat "$SW/hu.cnt")"
    [[ "$SR_RC" -eq 0 && -n "$SW_K" && "$(up_rec "$SW/hu" .githooks/commit-msg)" != none ]] || SW_B="$SW_B [the upgrade's control recorded no pass-through: rc=$SR_RC step ${SW_K:-none}]"
    [[ "$(up_rec "$SW/hu" .claude/sdd.json)" == "$(up_blob "$SW/hu/.claude/sdd.json")" ]] || SW_B="$SW_B [the upgrade's control records another config than it leaves]"
    SW_V="$(awk -F'\t' '$2 ~ / core\.hooksPath \.githooks$/ { print $1 + 1; exit }' "$SW/hu.steps")" # git points away from the layer
    [[ -n "$SW_V" ]] || SW_B="$SW_B [the upgrade's control did not arm]"
    for SW_I in $(( ${SW_K:-1} + 1 )) ${SW_V:+"$SW_V"} $(( SW_N - 1 )) "$SW_N"; do
      sr_restore "$SW/hu"; sr_stop "$SW/hu" "$SW_I" KILL; sr_go "$SW/hu"
      [[ "$SR_RC" -eq 0 ]] && sr_same "$SW/hu" "$SW/hu.ctl" || SW_B="$SW_B [upgrade $SW_I: rc=$SR_RC $(sr_snap "$SW/hu" | diff "$SW/hu.ctl" - | grep '^[<>]' | head -n 3 | tr '\n' ' ' | cut -c1-160)]"
    done
  else SW_B="$SW_B [the upgrade's fixture could not be built]"; fi
else SW_B="[the fixture could not be built]"; fi
up_is "0269 chain: a retrofit and an upgrade that chain a hook layer, stopped after writing a pass-through, are run again to the run never stopped, the pass-through recorded" "$SW_B"
fi; shard_region_end # the last region of the last shard file closes itself, as shard 41 does
# <<< SHARD-END stopped-rows-0269
