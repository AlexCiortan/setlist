# shellcheck shell=bash
# Shard 49: two writers in one directory (spec 0290). Sourced by test/run-tests.sh.
#
# =============================================================================
# ONE WRITER AT A TIME. The stamp, the grow, the forge add, the upgrade and the remove take .claude/setlist-run.json
# before they read what they act on. Each case here starts a first writer with shims first on its PATH alone, waits
# until a shim says it is HELD at a named step, runs a second writer to its end, and only then lets the first go: no
# case depends on how long anything takes, and the waits below only bound a run that hangs. Every held writer leads a
# process group of its own, so what ends it reaches nothing of the suite. A note of another process, host or age is
# written by the case itself. The sr_*, us_* and up_* helpers of shards 42, 24 and 38 are read here.
# =============================================================================

tw_bin() { # tw_bin <dir>: mv, rm and ln that hold where the run under test asks them to, and a date fixed to one day
  local d="$1" t; mkdir -p "$d" || return 1
  cat > "$d/hold.sh" <<'TWHOLD'
# held <mark>: says so, then waits to be let go; a wait nobody ends stops after eight minutes, and says that too
held() { local n=0; : > "$TW_H.$1"; while [ ! -e "$TW_H.go" ] && [ "$n" -lt 4800 ]; do sleep 0.1; n=$((n + 1)); done; [ "$n" -lt 4800 ] || : > "$TW_H.expired"; }
TWHOLD
  printf '#!/bin/bash\n. %q\nif [ -n "${TW_MV:-}" ]; then c="$(cat "$TW_H.n" 2>/dev/null || echo 0)"; c=$((c + 1)); echo "$c" > "$TW_H.n"; [ "$c" -ne "$TW_MV" ] || { held held; [ -z "${TW_FAIL:-}" ] || exit 1; }; fi\nexec %q "$@"\n' "$d/hold.sh" "$(command -v mv)" > "$d/mv" # TW_FAIL: the held rename fails once it is let go
  printf '#!/bin/bash\n. %q\nif [ -n "${TW_RM:-}" ] && [ ! -e "$TW_H.held" ]; then case "$*" in *$TW_RM) held held ;; esac; elif [ -n "${TW_OUT_RM:-}" ] && [ ! -e "$TW_H.out2" ]; then case "$*" in *$TW_OUT_RM) held out2 ;; esac; fi\nexec %q "$@"\n' "$d/hold.sh" "$(command -v rm)" > "$d/rm" # TW_OUT_RM: a second hold, on the way out
  # the claim: both runs stand before it, and TW_GO lets both go at once
  printf '#!/bin/bash\nif [ -n "${TW_GO:-}" ] && [ ! -e "$TW_H.ln" ]; then : > "$TW_H.ln"; n=0; while [ ! -e "$TW_GO" ] && [ "$n" -lt 4800 ]; do sleep 0.1; n=$((n + 1)); done; fi\nexec %q "$@"\n' "$(command -v ln)" > "$d/ln"
  printf '#!/bin/bash\nif [ "$#" -eq 1 ] && [ "$1" = +%%F ]; then echo 2026-12-01; exit 0; fi\nexec %q "$@"\n' "$(command -v date)" > "$d/date"
  for t in mv rm ln date; do chmod +x "$d/$t" || return 1; done
}
tw_start() { # tw_start <mark> <VAR=value or -> <command...>: a writer in the background, its output in <mark>.out, its status in <mark>.rc
  local h="$1" v="$2"; shift 2; [[ "$v" != - ]] || v="TW_NONE=1"
  ( PATH="$TW_B:$PATH" up_env env "$v" TW_H="$h" perl -e '$SIG{INT} = $SIG{HUP} = $SIG{TERM} = $SIG{ALRM} = "DEFAULT"; setpgrp(0, 0) or die;
      open(my $f, ">", "$ENV{TW_H}.pg") or die; print $f $$; close($f) or die; alarm(600); exec @ARGV or die' "$@" > "$h.out" 2>&1 </dev/null
    echo "$?" > "$h.rc" ) &
  TW_BG=$!
}
tw_wait() { local n=0; while [[ ! -e "$1" && "$n" -lt 900 ]]; do sleep 0.1; n=$((n + 1)); done; [[ -e "$1" ]]; } # tw_wait <file>
tw_full() { local n=0; while [[ ! -s "$1" && "$n" -lt 900 ]]; do sleep 0.1; n=$((n + 1)); done; [[ -s "$1" ]]; } # tw_full <file>: until it holds something
tw_go() { : > "$1.go"; wait "$2" 2>/dev/null; TW_RC="$(cat "$1.rc" 2>/dev/null)"; [[ ! -e "$1.expired" ]] || TW_RC="$TW_RC, and its hold ran out"; } # tw_go <mark> <job> -> TW_RC, the first writer let go and waited for
tw_kill() { kill -"$2" -- "-$(cat "$1.pg")" 2>/dev/null; } # tw_kill <mark> <signal>: the whole group of a held writer
tw_run() { TW_RC=0; TW_OUT="$(PATH="$TW_B:$PATH" up_env "$@" 2>&1 </dev/null)" || TW_RC=$?; } # tw_run <command...> -> TW_RC, TW_OUT
tw_refused() { # tw_refused <label> [<text>...]: the run just made was refused by the new code, before any write
  local l="$1" t; shift
  [[ "$TW_RC" -eq 1 && "$TW_OUT" == *"[ST-RUN-ALIVE]"* && "$TW_OUT" == *"Nothing has been written."* && "$TW_OUT" == *"Next: wait for that run to end"* ]] || TW_BAD="$TW_BAD [$l: rc $TW_RC, $(head -n 1 <<< "$TW_OUT" | cut -c1-160)]"
  for t in "$@"; do [[ "$TW_OUT" == *"$t"* ]] || TW_BAD="$TW_BAD [$l: does not say: $t]"; done
}
tw_fix() { # tw_fix <dir>: a small project, committed, and the answers beside it
  sr_retro "$1" && sr_answers "$1.a" retrofit 'trunk=main\n' && sr_answers "$1.f" retrofit 'trunk=main\nprofile=forge\n' && sr_answers "$1.s" retrofit 'trunk=main\nprofile=solo\n'
}
tw_dead() { # tw_dead <stopped instance> <copy>: a copy whose note names the directory it stands in now
  cp -R "$1" "$2" && jq --arg w "$(cd "$2" && pwd -P)" '.where = $w' "$1/.claude/setlist-run.json" > "$2.note" && cat "$2.note" > "$2/.claude/setlist-run.json"
}
tw_left() { ( cd "$1" && find . -path ./.git -prune -o \( -name 'setlist-run.json*' -o -name '.setlist-write-probe*' \) -print ); } # tw_left <dir>: the note, its copies and the files of a check
tw_same() { # tw_same <label> <dir> <what it must equal>: the tree, the settings and the exclude line
  local n; n="$(sr_snap "$2")"; [[ "$n" == "$3" ]] || TW_BAD="$TW_BAD [$1: $(diff <(printf '%s\n' "$3") <(printf '%s\n' "$n") | grep '^[<>]' | head -n 4 | tr '\n' ' ')]"
  [[ -z "$(tw_left "$2")" ]] || TW_BAD="$TW_BAD [$1: left $(tw_left "$2" | tr '\n' ' ')]"
}
tw_lib() { # tw_lib <text run with the delivery library loaded> -> TW_RC, TW_OUT
  tw_run bash -c 'SLH_READERS_ONLY=$$; . "$1/templates/git-hooks/setlist-hook-lib.sh"; unset SLH_READERS_ONLY; . "$1/scripts/setlist-delivery-lib.sh"
    case "$(printf "[1,2]" | command jq -r ".[]" 2>/dev/null)" in *$'"'\r'"'*) jq() { command jq -b "$@"; } ;; esac; PLUGIN_VERSION="$(jq -r .version "$1/.claude-plugin/plugin.json")"; eval "$2"' _ "$ROOT" "$1"
}
tw_note() { # tw_note <dir> <pid> <born> <host> <ns> <claim> [<minutes old> [<directories it made>]]: the note a run of that process would have left
  mkdir -p "$1/.claude" && jq -n --argjson m "${8:-0}" --argjson p "$2" --arg b "$3" --arg h "$4" --arg n "$5" --argjson c "$6" --arg w "$(cd "$1" && pwd -P)" --arg v "$(jq -r .version "$ROOT/.claude-plugin/plugin.json")" \
    '{run: 1, command: "retrofit", pid: $p, born: $b, host: $h, ns: $n, pids: "", claim: $c, made: $m, where: $w, plugin_version: $v, key: "", date: "2026-12-01", absent: [], dirs: []}' > "$1/.claude/setlist-run.json" || return 1
  [[ -z "${7:-}" ]] || perl -e 'my $t = time - 60 * $ARGV[1] - 5; utime $t, $t, $ARGV[0] or die' "$1/.claude/setlist-run.json" "$7"
}

# THE PLATFORM READING. Runs on the Windows smoke too: no process is held or signalled here, only read.
# >>> SHARD-BEGIN two-reads-0290 smoke=bins tier=push cost=19
if shard_region two-reads-0290; then
TW="$WORK/two-reads-0290"; TW_B="$TW/bin"; mkdir -p "$TW"
if tw_bin "$TW_B" && tw_fix "$TW/r"; then
  # Catches: a start time that reads otherwise the second time, or under another zone or locale.
  TW_BAD=""; tw_lib 'a="$(setlist_run_born "$$")"; sleep 1; export TZ=Asia/Tokyo LC_ALL=C LANG=C; b="$(setlist_run_born "$$")"; unset LC_ALL; export LANG=en_US.UTF-8 TZ=UTC; c="$(setlist_run_born "$$")"
    [[ -n "$a" ]] && setlist_run_born_same "$a" "$b" && setlist_run_born_same "$a" "$c" && setlist_run_lives "$$" "$a" "$(setlist_run_host)" "$(setlist_run_ns)" && echo "same:$(setlist_run_host)"'
  [[ "$TW_RC" -eq 0 && "$TW_OUT" == same:?* ]] || TW_BAD="[rc $TW_RC: $TW_OUT]"
  up_is "0290 reads a: a live process has one start time, read twice and under three zones and locales, and the host has a name" "$TW_BAD"
  # Catches: a tolerance that takes another boot, or a start three seconds away, for the same process.
  TW_BAD=""; tw_lib 't="$(getconf CLK_TCK 2>/dev/null)" || t=100; setlist_run_born_same "5000 " "$((5000 + t)) " && ! setlist_run_born_same "5000 " "$((5000 + 3 * t)) " && ! setlist_run_born_same "5000 a" "5001 a" && ! setlist_run_born_same "5000 a" "5000 b" && echo right'
  [[ "$TW_OUT" == right ]] || TW_BAD="[rc $TW_RC: $TW_OUT]"
  up_is "0290 reads b: two start times are one within two seconds only where no boot is named" "$TW_BAD"
  # Catches: a claim another run can take over a name that is there, by the link and by the create of the shell.
  TW_BAD=""; for tw_h in link shell; do
    TW_D="$TW/x-$tw_h"; mkdir -p "$TW_D"; tw_s=""; [[ "$tw_h" == link ]] || tw_s='ln() { return 1; }; '
    tw_lib "cd '$TW_D' || exit 9; ${tw_s}echo one > a; echo two > b; setlist_run_excl a n || exit 8; setlist_run_excl b n && exit 7; [[ \"\$(cat n)\" == one ]] && echo kept"
    [[ "$TW_OUT" == kept ]] || TW_BAD="$TW_BAD [$tw_h: rc $TW_RC: $TW_OUT]"
  done
  up_is "0290 reads c: the name of the claim is taken once, by a link and by the create of the shell where there are no links" "$TW_BAD"
  # Catches: the process number alone deciding, the age not read, or read backwards.
  TW_BAD=""; tw_lib 'printf "%s\n%s\n%s\n" "$(setlist_run_born '"$$"')" "$(setlist_run_host)" "$(setlist_run_ns)"'
  { IFS= read -r TW_BORN; IFS= read -r TW_HOST; IFS= read -r TW_NS; } <<< "$TW_OUT"
  [[ -n "$TW_BORN" && -n "$TW_HOST" ]] || TW_BAD="[the suite could not be read as a process: $TW_OUT]"
  TW_W="$(sr_snap "$TW/r")"
  tw_note "$TW/r" "$$" "$TW_BORN" "$TW_HOST" "$TW_NS" true 60; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/r"
  tw_refused "a live run an hour old" "process $$ on host $TW_HOST" "60 minutes old" "that process is alive"
  tw_note "$TW/r" "$$" "$TW_BORN" elsewhere.example "$TW_NS" true 9; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/r"
  tw_refused "another host, nine minutes" "on host elsewhere.example" "9 minutes old" "cannot be read from here" "/setlist-sdd:retrofit run again finishes it"
  rm -f "$TW/r/.claude/setlist-run.json"; rmdir "$TW/r/.claude"; tw_same "what stands after the two refusals" "$TW/r" "$TW_W"
  up_is "0290 reads d: a run whose process is alive is refused at any age, and one of another host while its note is nine minutes old, each naming the process, the host, the age and the way out" "$TW_BAD"
  TW_BAD=""; cp -R "$TW/r" "$TW/lone"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/lone"; TW_W="$(sr_snap "$TW/lone")"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="[the lone run: rc $TW_RC]"
  # another start on this same machine: other ticks of this boot where it has a /proc, another date elsewhere
  TW_O="another start"; [[ ! "$TW_BORN" =~ ^[0-9]+\  ]] || TW_O="1 ${TW_BORN#* }"
  cp -R "$TW/r" "$TW/id"; tw_note "$TW/id" "$$" "$TW_O" "$TW_HOST" "$TW_NS" true; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/id"
  [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [a reused number: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "a reused number" "$TW/id" "$TW_W"
  cp -R "$TW/r" "$TW/old"; tw_note "$TW/old" "$$" "$TW_BORN" elsewhere.example "$TW_NS" true 11; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/old"
  [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [another host, eleven minutes: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "another host, eleven minutes" "$TW/old" "$TW_W"
  up_is "0290 reads e: a process number that belongs to another process now, and a note of another host eleven minutes old, are taken over and the run ends as a lone one" "$TW_BAD"
  # Catches: a process of somebody else, hidden from this one, read as ended; and a machine with no name read as an old note.
  TW_BAD=""; tw_lib 'h="$(setlist_run_host)"; n="$(setlist_run_ns)"; (exit 0) & p=$!; wait "$p"; r=""
    setlist_run_born() { return 1; }; setlist_run_lives "$$" x "$h" "$n"; r="$r$?"; setlist_run_lives "$p" x "$h" "$n"; r="$r$?"
    setlist_run_born() { return 2; }; setlist_run_lives "$$" x "$h" "$n"; r="$r$?"
    setlist_run_born() { return 1; }; kill() { echo "kill: ($2) - Operation not permitted" >&2; return 1; }; setlist_run_lives "$$" x "$h" "$n"; r="$r$?"
    uname() { return 1; }; h="$(setlist_run_host)"; setlist_run_lives "$$" x "$h" "$n"; echo "$r$? $h"'
  [[ "$TW_OUT" == "21122 unknown" ]] || TW_BAD="[$TW_OUT]"
  up_is "0290 reads f: where a start time cannot be read only a process that is not there has ended, and a host with no name is read by the age of the note" "$TW_BAD"
  # Catches: a run on another machine of this name, its disk shared, read as ended since no such process is here.
  TW_BAD=""; tw_lib 'h="$(setlist_run_host)"; n="$(setlist_run_ns)"; (exit 0) & p=$!; wait "$p"; r=""; at() { setlist_run_lives "$1" "$2" "$h" "$n"; r="$r$?"; }
    at "$p" "1 $(setlist_run_boot)"; B=one; setlist_run_boot() { printf %s "$B"; }
    at "$p" "5 one"; at "$p" "5 two"; at "$$" "5 two"; at "$p" "5 "; B=""; at "$p" "5 one"; at "$p" "5 "; at "$p" "Thu Dec 31 10:00:00 2026"; echo "$r"'
  [[ "$TW_OUT" == 11222211 ]] || TW_BAD="[$TW_OUT]"
  # the boot is the one the system names, read here from its own file, and a note of this machine carries it
  if [[ -r /proc/sys/kernel/random/boot_id ]]; then [[ "$TW_BORN" == *" $(cat /proc/sys/kernel/random/boot_id)" && "$TW_BORN" != *" " ]] || TW_BAD="$TW_BAD [the start time names no boot: $TW_BORN]"; fi
  (exit 0) & TW_P=$!; wait "$TW_P"
  cp -R "$TW/r" "$TW/bt"; tw_note "$TW/bt" "$TW_P" "5 another-boot" "$TW_HOST" "$TW_NS" true 9; TW_C="$(us_tree "$TW/bt")"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/bt"
  tw_refused "another boot, nine minutes" "9 minutes old" "cannot be read from here"; [[ "$(us_tree "$TW/bt")" == "$TW_C" ]] || TW_BAD="$TW_BAD [the refused run changed the tree]"
  tw_note "$TW/bt" "$TW_P" "5 another-boot" "$TW_HOST" "$TW_NS" true 11; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/bt"
  [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [another boot, eleven minutes: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "another boot, eleven minutes" "$TW/bt" "$TW_W"
  up_is "0293 reads i: a note of this host name and another boot is read by its age, refused at nine minutes and taken over at eleven, and one of this boot whose process is gone has ended" "$TW_BAD"
  # Catches: a note dated ahead that holds the directory with no way out printed, and advice that does not work.
  TW_BAD=""; cp -R "$TW/r" "$TW/ah"; tw_note "$TW/ah" 1 "1 another start" elsewhere.example "$TW_NS" true -3000; TW_C="$(us_tree "$TW/ah")"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/ah"; tw_refused "dated ahead" "process 1 on host elsewhere.example" "is dated ahead of the clock here" "as the user who owns it (touch -t 200001010000 .claude/setlist-run.json)"
  [[ "$TW_OUT" != *"minutes old"* && "$(us_tree "$TW/ah")" == "$TW_C" ]] || TW_BAD="$TW_BAD [it says an age, or changed the tree]"
  TW_A="${TW_OUT##*owns it (}"; TW_A="${TW_A%%)*}"; [[ "$TW_A" == "touch -t 200001010000 .claude/setlist-run.json" ]] && ( cd "$TW/ah" && touch -t 200001010000 .claude/setlist-run.json ) || TW_BAD="$TW_BAD [the step: $TW_A]"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/ah"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [after the step: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "after the step" "$TW/ah" "$TW_W"
  mkdir -p "$TW/al"; tw_note "$TW/al" "$$" "$TW_BORN" "$TW_HOST" "$TW_NS" true -3000; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/al"
  tw_refused "alive and dated ahead" "is 0 minutes old" "that process is alive"; [[ "$TW_OUT" != *"touch"* ]] || TW_BAD="$TW_BAD [an old date is advised beside a live run]"
  mkdir -p "$TW/sk"; tw_note "$TW/sk" 1 "1 another start" elsewhere.example "$TW_NS" true 0; perl -e 'my $t = time + 40; utime $t, $t, $ARGV[0]' "$TW/sk/.claude/setlist-run.json"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/sk"; tw_refused "a clock seconds ahead" "is 0 minutes old" "until it is 10 minutes old"
  up_is "0293 reads j: a note dated ahead of the clock is refused with a step that works, a live run dated ahead is not to be stepped over, and a clock seconds ahead waits as any other" "$TW_BAD"
  # Catches: a refusal that turns into a go-ahead because its own line could not be printed.
  TW_BAD=""; mkdir -p "$TW/mute"; tw_note "$TW/mute" "$$" "$TW_BORN" "$TW_HOST" "$TW_NS" true
  tw_lib 'slh_say() { return 1; }; setlist_run_read stamp.sh "'"$TW/mute"'" retrofit "" && echo "goes on" || echo refused'; [[ "$TW_OUT" == refused ]] || TW_BAD="[$TW_OUT]"
  up_is "0290 reads g: beside a run that is alive a refusal whose line cannot be printed is a refusal all the same" "$TW_BAD"
  # Catches: a run that takes the note of another for its own, or leaves a name of its own behind.
  TW_BAD=""; mkdir -p "$TW/nm/.claude"; tw_lib 'cd "'"$TW/nm"'" || exit 9; n=.claude/setlist-run.json; r=""
    note() { setlist_run_text . retrofit k "" "" "" "$1" | jq "$2" > "$3"; }; old() { perl -e "my \$t = time - \$ARGV[1]; utime \$t, \$t, \$ARGV[0]" "$1" "${2:-665}"; }
    note true ".host = \"elsewhere\"" "$n"; w="$(cat "$n")"; : > "$n.new.$$"; note true . "$n.new.over"; SETLIST_RUN_WROTE="$(cat "$n.new.over")"
    : > F; printf "setlist-write-probe\nf F\nend\n" > .claude/.setlist-write-probe.1.note; SETLIST_RUN_HELD=claim; setlist_run_drop stamp.sh . >/dev/null 2>&1
    [ "$(cat "$n")" = "$w" ] && [ -e F ] && [ -e .claude/.setlist-write-probe.1.note ] && r="$r drop"; [ -e "$n.new.$$" ] || [ -e "$n.new.over" ] || r="$r own"
    SETLIST_RUN_HELD=claim; setlist_run_put stamp.sh . retrofit k "" "" "" 2>/dev/null || [ "$(cat "$n")" != "$w" ] || r="$r put"
    s="$(setlist_run_done stamp.sh . 2>&1)" && [ "$(cat "$n")" = "$w" ] && case "$s" in *"no longer the note of this run"*) r="$r done" ;; esac
    : > "$n"; setlist_run_read stamp.sh . upgrade "" 2>/dev/null || r="$r empty"; old "$n" 125; setlist_run_read stamp.sh . upgrade "" 2>/dev/null && [ "$SETLIST_RUN_OVER" = 1 ] && setlist_run_past "$n" && r="$r old"; printf "%s\n" "$w" > "$n"
    note true ".made = \"0\n@absent\nREADME.md\"" x.json; setlist_run_parse x.json || r="$r typed"
    note true ".host = \"elsewhere\"" "$n.new.over"; old "$n"; setlist_run_past "$n.new.over" || r="$r age"; setlist_run_past "$n" && r="$r past"; rm -f "$n.new.over"
    note true ".host = \"elsewhere\" | .where = \"/nowhere\"" "$n"; old "$n"; setlist_run_read stamp.sh . upgrade "" 2>/dev/null && [ "$SETLIST_RUN_OVER" = 1 ] && r="$r moved"
    note false ".host = \"elsewhere\"" "$n"; setlist_run_busy() { rm -f "$n"; return 1; }; n="$PWD/$n"
    setlist_run_read stamp.sh "$PWD" upgrade "" 2>/dev/null && [ "$SETLIST_RUN_OURS$SETLIST_RUN_OVER" = 00 ] && r="$r ended"
    SETLIST_RUN_HELD=begun; s="$(setlist_run_done stamp.sh . 2>&1)" && case "$s" in *"the note of this run, is gone"*) r="$r gone" ;; esac
    echo x > x; ln() { return 1; }; note true . o; w="$(cat o)"; set -T; trap "[ ! -e y ] || [ -e sw ] || { : > sw; command cat o > o2; mv -f o2 y; }" DEBUG
    setlist_run_excl x y || [ "$(command cat y)" != "$w" ] || r="$r slow"; trap - DEBUG; set +T; rm -f y
    cat() { return 1; }; setlist_run_excl x y || [ -e y ] || r="$r half"; echo "$r"'
  [[ "$TW_OUT" == " drop own put done empty old typed age past moved ended gone slow half" ]] || TW_BAD="[got:$TW_OUT]"
  up_is "0290 reads h: a run leaves the note and the write check of another alone and says so, takes out each name of its own, judges a file by its own age, an empty one too, and calls no run that ended stopped" "$TW_BAD"
else bad "0290 reads: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END two-reads-0290

# Not on Windows, here and below: a first writer is held, and Git Bash gives a native process no process group or signal
# a case could end it by.
# >>> SHARD-BEGIN two-live-0290 tier=push cost=30
if shard_region two-live-0290; then
TW="$WORK/two-live-0290"; TW_B="$TW/bin"; mkdir -p "$TW"
if tw_bin "$TW_B" && tw_fix "$TW/r"; then
  cp -R "$TW/r" "$TW/lone"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/lone"; TW_W="$(sr_snap "$TW/lone")"; cp -R "$TW/lone" "$TW/st"
  # Catches: a writer that does not ask, and a refused one that touched something of the run beside it.
  TW_BAD=""; tw_start "$TW/h1" TW_MV=8 bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/r"; TW_J=$TW_BG
  tw_wait "$TW/h1.held" || TW_BAD="[the first run was never held]"
  TW_M="$(us_tree "$TW/r")"; TW_P="process $(cat "$TW/h1.pg") on host $(uname -n)"
  for tw_w in "stamp|stamp.sh $TW/r.a" "grow|stamp.sh $TW/r.s" "forge add|stamp.sh $TW/r.f" "upgrade|refresh-instance.sh --apply" "upgrade that grows|refresh-instance.sh --apply --grow" "remove|unstamp.sh --yes" "dry run|unstamp.sh --dry-run"; do
    # shellcheck disable=SC2086  # the words of the command
    set -- ${tw_w#*|}
    # the upgrade and the remove ask for a configuration first, which the held stamp has not written yet
    [[ "$1" == stamp.sh ]] || printf '{}\n' > "$TW/r/.claude/sdd.json"
    TW_C="$(us_tree "$TW/r")"; tw_run bash "$ROOT/scripts/$1" "${@:2}" "$TW/r"; tw_refused "the ${tw_w%%|*}" "$TW_P"
    [[ "$(us_tree "$TW/r")" == "$TW_C" ]] || TW_BAD="$TW_BAD [the ${tw_w%%|*} changed the tree]"
  done
  rm -f "$TW/r/.claude/sdd.json"; [[ "$(us_tree "$TW/r")" == "$TW_M" ]] || TW_BAD="$TW_BAD [the tree is not the one the first run left]"
  up_is "0290 live a: beside a stamp that is alive, a stamp, one with the answers of a grow and of a forge add, an upgrade, one that grows, a remove and its dry run are each refused by name and change nothing" "$TW_BAD"
  TW_BAD=""; tw_go "$TW/h1" "$TW_J"; [[ "$TW_RC" == 0 ]] || TW_BAD="[the first run: rc $TW_RC $(grep -m1 'ST-' "$TW/h1.out")]"; tw_same "the first run" "$TW/r" "$TW_W"
  up_is "0290 live b: the run that was there first ends as a lone one" "$TW_BAD"
  # Catches: an upgrade, or a remove, that takes no claim.
  TW_BAD=""; cp -R "$TW/st" "$TW/u"; jq '.plugin.version = "2.20.0"' "$TW/u/.claude/sdd.json" > "$TW/j" && cat "$TW/j" > "$TW/u/.claude/sdd.json"; mv "$TW/u/.claude/agents/qa-verifier.md" "$TW/q"; cp -R "$TW/u" "$TW/ul"
  tw_run bash "$ROOT/scripts/refresh-instance.sh" --apply "$TW/ul"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="[the lone upgrade: rc $TW_RC]"
  tw_start "$TW/h2" TW_MV=1 bash "$ROOT/scripts/refresh-instance.sh" --apply "$TW/u"; TW_J=$TW_BG; tw_wait "$TW/h2.held" || TW_BAD="$TW_BAD [the upgrade was never held]"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/u"; tw_refused "a stamp beside an upgrade" "/setlist-sdd:upgrade here"
  tw_run bash "$ROOT/scripts/refresh-instance.sh" "$TW/u"; [[ "$TW_RC" -eq 0 && "$TW_OUT" == *"a run of /setlist-sdd:upgrade is under way here"* && "$TW_OUT" != *"dated ahead"* ]] || TW_BAD="$TW_BAD [the report beside it: rc $TW_RC]"
  tw_go "$TW/h2" "$TW_J"; [[ "$TW_RC" == 0 ]] || TW_BAD="$TW_BAD [the upgrade: rc $TW_RC $(grep -m1 'ST-' "$TW/h2.out")]"; tw_same "the upgrade" "$TW/u" "$(sr_snap "$TW/ul")"
  up_is "0290 live c: a stamp beside an upgrade that is alive is refused, the report beside it says so and ends 0, and the upgrade ends as a lone one" "$TW_BAD"
  # Catches: a report that says "may be under way" for as long as a note is dated ahead, with no way out.
  TW_BAD=""; tw_note "$TW/ul" 1 "1 another start" elsewhere.example "" true -3000; tw_run bash "$ROOT/scripts/refresh-instance.sh" "$TW/ul"
  [[ "$TW_RC" -eq 0 && "$TW_OUT" == *"is under way here, or may be"*"its note is dated ahead of the clock here"*"(touch -t 200001010000 .claude/setlist-run.json)"* ]] || TW_BAD="[rc $TW_RC $(grep -m1 -E 'under way|dated' <<< "$TW_OUT")]"
  ( cd "$TW/ul" && touch -t 200001010000 .claude/setlist-run.json ); tw_run bash "$ROOT/scripts/refresh-instance.sh" "$TW/ul"; [[ "$TW_RC" -eq 0 && "$TW_OUT" != *"under way"* && "$TW_OUT" != *"dated ahead"* && -n "$TW_OUT" ]] || TW_BAD="$TW_BAD [after the step: rc $TW_RC $(head -n 2 <<< "$TW_OUT")]"
  up_is "0293 live e: the report beside a note dated ahead of the clock says so and gives a step, after which it no longer says that a run is under way" "$TW_BAD"
  TW_BAD=""; cp -R "$TW/st" "$TW/m"; cp -R "$TW/st" "$TW/ml"; tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/ml"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="[the lone remove: rc $TW_RC]"
  tw_start "$TW/h3" TW_RM=/AGENTS.md bash "$ROOT/scripts/unstamp.sh" --yes "$TW/m"; TW_J=$TW_BG; tw_wait "$TW/h3.held" || TW_BAD="$TW_BAD [the remove was never held]"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/m"; tw_refused "a stamp beside a remove" "/setlist-sdd:remove here"
  tw_go "$TW/h3" "$TW_J"; [[ "$TW_RC" == 0 ]] || TW_BAD="$TW_BAD [the remove: rc $TW_RC $(tail -n 1 "$TW/h3.out")]"; tw_same "the remove" "$TW/m" "$(sr_snap "$TW/ml")"
  up_is "0290 live d: a stamp beside a remove that is alive is refused, and the remove ends as a lone one, its claim and .claude/ gone" "$TW_BAD"
else bad "0290 live: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END two-live-0290

# >>> SHARD-BEGIN two-claim-0290 tier=push cost=21
if shard_region two-claim-0290; then
TW="$WORK/two-claim-0290"; TW_B="$TW/bin"; mkdir -p "$TW"
if tw_bin "$TW_B" && tw_fix "$TW/r"; then
  cp -R "$TW/r" "$TW/lone"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/lone"; TW_W="$(sr_snap "$TW/lone")"
  # a run stopped by KILL after its first writes, its note left
  cp -R "$TW/r" "$TW/dead"; tw_start "$TW/k" TW_MV=8 bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/dead"; tw_wait "$TW/k.held" && tw_kill "$TW/k" KILL; wait "$TW_BG" 2>/dev/null
  # Catches: a claim two runs can both take, on a directory nobody holds and over the note of a stopped run.
  for tw_w in "free|$TW/r|3" "dead|$TW/dead|4"; do
    tw_l="${tw_w%%|*}"; tw_n="${tw_w##*|}"; tw_d="${tw_w#*|}"; tw_d="${tw_d%|*}"; TW_BAD=""; if [[ "$tw_l" == dead ]]; then tw_dead "$tw_d" "$TW/c-dead"; else cp -R "$tw_d" "$TW/c-free"; fi
    # The one that gets it is held again at a rename of its own, so the other meets it alive however late it comes.
    for tw_i in 1 2; do
      tw_start "$TW/$tw_l$tw_i" "TW_GO=$TW/$tw_l.both" env "TW_MV=$tw_n" bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/c-$tw_l"; [[ "$tw_i" -eq 1 ]] && TW_J1=$TW_BG || TW_J2=$TW_BG
    done
    tw_wait "$TW/${tw_l}1.ln" && tw_wait "$TW/${tw_l}2.ln" || TW_BAD="[the two did not both stand at the claim]"; : > "$TW/$tw_l.both"
    tw_n=0; while [[ ! -s "$TW/${tw_l}1.rc" && ! -s "$TW/${tw_l}2.rc" && "$tw_n" -lt 900 ]]; do sleep 0.1; tw_n=$((tw_n + 1)); done
    [[ "$(cat "$TW/${tw_l}1.rc" "$TW/${tw_l}2.rc" 2>/dev/null)" == 1 ]] || TW_BAD="$TW_BAD [while the first holds it: $(cat "$TW/${tw_l}1.rc" "$TW/${tw_l}2.rc" 2>/dev/null | tr '\n' ' ')]"
    tw_go "$TW/${tw_l}1" "$TW_J1"; TW_R="$TW_RC"; tw_go "$TW/${tw_l}2" "$TW_J2"; TW_R="$TW_R $TW_RC"
    [[ "$TW_R" == "0 1" || "$TW_R" == "1 0" ]] || TW_BAD="$TW_BAD [both ends: $TW_R]"
    [[ "$(cat "$TW/${tw_l}1.out" "$TW/${tw_l}2.out" | grep -c 'ST-RUN-ALIVE')" == 1 ]] || TW_BAD="$TW_BAD [not one refusal by the code: $(grep -ho '\[ST-[A-Z-]*\]' "$TW/${tw_l}1.out" "$TW/${tw_l}2.out" | tr '\n' ' ')]"
    tw_same "the end" "$TW/c-$tw_l" "$TW_W"
    [[ "$tw_l" == free ]] && tw_t="on a directory nobody holds" || tw_t="over the note of a stopped run"
    up_is "0290 claim $tw_l: of two runs let go at the claim together, $tw_t, one takes it and ends as a lone run and the other is refused" "$TW_BAD"
  done
  # Catches: a run stopped between a takeover and its first write, the lists of the stopped run lost with it.
  TW_BAD=""; tw_dead "$TW/dead" "$TW/t"; tw_start "$TW/t1" 'TW_RM=/.setlist-write-probe.[0-9]*[0-9]' bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/t"; tw_wait "$TW/t1.held" || TW_BAD="[the second run was never held in its check]"
  tw_kill "$TW/t1" KILL; wait "$TW_BG" 2>/dev/null
  [[ "$(jq -c '[.claim, (.absent | length > 0), (.dirs | length > 0), (.pids | length > 0)]' "$TW/t/.claude/setlist-run.json" 2>/dev/null)" == '[false,true,true,true]' ]] || TW_BAD="$TW_BAD [the note it left: $(jq -c . "$TW/t/.claude/setlist-run.json" 2>&1 | cut -c1-160)]"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/t"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [the third run: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "the third run" "$TW/t" "$TW_W"
  up_is "0290 claim t: a run stopped after it took over a stopped one, before its first write, leaves the lists of both, and the third ends as a lone run" "$TW_BAD"
  # Catches: a run refused before its first write that leaves its own bytes in the note it took over, or dates that note
  # anew, so that the next run waits ten minutes for one of another host that was judged to have ended.
  TW_BAD=""; mkdir -p "$TW/back"; tw_note "$TW/back" 1 "1 another start" another-host "" false 11; TW_C="$(cat "$TW/back/.claude/setlist-run.json"; echo end)"
  for tw_i in 1 2; do
    tw_lib 'setlist_run_claim stamp.sh "'"$TW/back"'" retrofit ""; echo "rc=$? held=$SETLIST_RUN_HELD $(jq -r .pids "'"$TW/back"'/.claude/setlist-run.json")"; setlist_run_drop stamp.sh "'"$TW/back"'"'
    [[ "$TW_OUT" == "rc=0 held=over 1" && "$(cat "$TW/back/.claude/setlist-run.json"; echo end)" == "$TW_C" && "$(ls -A "$TW/back/.claude")" == setlist-run.json ]] || TW_BAD="$TW_BAD [run $tw_i: $TW_OUT; the note: $(jq -c . "$TW/back/.claude/setlist-run.json" 2>&1 | cut -c1-160); $(ls -A "$TW/back/.claude" | tr '\n' ' ')]"
  done
  up_is "0290 claim r: a run refused after it took over a stopped one puts the note back byte for byte, and the next takes it over at once" "$TW_BAD"
  # Catches: the marker of a takeover whose run was killed between its two names, which would hold the note for good.
  TW_BAD=""; tw_dead "$TW/dead" "$TW/o"; cp "$TW/o/.claude/setlist-run.json" "$TW/o/.claude/setlist-run.json.new.over"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/o"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="[rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "the run again" "$TW/o" "$TW_W"
  up_is "0290 claim o: a takeover stopped between its two names holds nobody" "$TW_BAD"
  # Catches: a marker nobody filled, less than a minute old, told as a disk that cannot be written; and a directory the
  # claim made again after another run took it out, counted twice, which reads a target that stood as a new one.
  TW_BAD=""; tw_dead "$TW/dead" "$TW/y"; : > "$TW/y/.claude/setlist-run.json.new.over"; TW_C="$(us_tree "$TW/y")"
  tw_lib 'sleep() { :; }; setlist_run_age() { echo 0; }; SETLIST_RUN_DATE=""; setlist_run_claim stamp.sh "'"$TW/y"'" retrofit "$(git hash-object --no-filters -- "'"$TW/r.a"'")"; echo "rc=$? held=$SETLIST_RUN_HELD"'
  [[ "$TW_OUT" == *"[ST-RUN-STOPPED] .claude/setlist-run.json.new.over still stands"*"rc=1 held=" && "$(us_tree "$TW/y")" == "$TW_C" ]] || TW_BAD="[a young marker: $(head -n 1 <<< "$TW_OUT" | cut -c1-160)]"
  # a marker behind a .claude that is a symlink is not what stopped that run, and is not named: the write check is asked
  mkdir -p "$TW/sy/real"; : > "$TW/sy/real/setlist-run.json.new.over"; ln -s real "$TW/sy/.claude"; tw_lib 'setlist_run_claim stamp.sh "'"$TW/sy"'" retrofit ""; echo "rc=$? held=$SETLIST_RUN_HELD"'; [[ "$TW_OUT" == "rc=0 held=" ]] || TW_BAD="$TW_BAD [a marker behind a symlink: $(head -n 1 <<< "$TW_OUT" | cut -c1-160)]"
  # Between two tries another run ends: it takes out the directory a killed claim had made (gone) or this one had (own),
  # or it leaves a file in it (stays), and then nobody here made the directory.
  for tw_w in gone:1 own:1 stays:0; do
    tw_l="${tw_w%%:*}"; tw_n="${tw_w##*:}"; mkdir -p "$TW/tw-$tw_l"
    [[ "$tw_l" == own ]] || tw_note "$TW/tw-$tw_l" "$$" "1 another start" "$(uname -n)" "" true 11 1
    tw_lib 'how='"$tw_l"'; cd "'"$TW/tw-$tw_l"'" || exit 9; eval "real_$(declare -f setlist_run_excl)"
      setlist_run_excl() { [[ -z "${once:-}" ]] || { real_setlist_run_excl "$@"; return; }; once=1; rm -f .claude/setlist-run.json .claude/setlist-run.json.new.*; if [[ "$how" == stays ]]; then : > .claude/kept; else rmdir .claude; fi; return 1; }
      setlist_run_claim stamp.sh . retrofit ""; echo "rc=$? held=$SETLIST_RUN_HELD made=${#SETLIST_RUN_MADE[@]} up=$(jq .made .claude/setlist-run.json)"'
    [[ "$TW_OUT" == "rc=0 held=claim made=$tw_n up=$tw_n" ]] || TW_BAD="$TW_BAD [the directory, $tw_l: $TW_OUT]"
  done
  up_is "0290 claim y: a marker nobody filled is named for what it is with the way out, and a directory made again is counted once" "$TW_BAD"
  # Catches: a signal that comes while the name is filled, where there are no hard links, and is answered into nowhere.
  mkdir -p "$TW/sg/b"; printf '#!/bin/bash\nkill -USR1 "$PPID"\nexec %q "$@"\n' "$(command -v cat)" > "$TW/sg/b/cat"; chmod +x "$TW/sg/b/cat"
  TW_BAD=""; tw_lib 'cd "'"$TW/sg"'" || exit 9; echo note > x; trap "echo heard >&2" USR1; ln() { return 1; }; PATH="$PWD/b:$PATH"; setlist_run_excl x y; echo "rc=$?"'; [[ "$TW_OUT" == "heard"$'\n'"rc=0" && "$(cat "$TW/sg/y")" == note ]] || TW_BAD="[$TW_OUT]"
  # and a run whose errors are closed makes its claim there all the same
  tw_lib 'cd "'"$TW/sg"'" || exit 9; ln() { return 1; }; if setlist_run_excl x z 2>&-; then echo made; else echo refused; fi'; [[ "$TW_OUT" == made && "$(cat "$TW/sg/z")" == note ]] || TW_BAD="$TW_BAD [with its errors closed: $TW_OUT]"
  up_is "0290 claim s: what a signal makes a run say while it fills its claim is read, the claim holds only the note, and it is made with the errors closed too" "$TW_BAD"
else bad "0290 claim: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END two-claim-0290

# >>> SHARD-BEGIN two-ends-0290 tier=push cost=30
if shard_region two-ends-0290; then
TW="$WORK/two-ends-0290"; TW_B="$TW/bin"; mkdir -p "$TW"
if tw_bin "$TW_B" && tw_fix "$TW/r"; then
  TW_W0="$(sr_snap "$TW/r")"; cp -R "$TW/r" "$TW/lone"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/lone"; TW_W="$(sr_snap "$TW/lone")"; cp -R "$TW/lone" "$TW/st"
  # Catches: a claim, a file of the check or a directory of the claim left by a refusal.
  TW_BAD=""; cp -R "$TW/r" "$TW/ref"; mkdir -p "$TW/ref/x"; ln -s x "$TW/ref/.githooks"; TW_C="$(sr_snap "$TW/ref")"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/ref"; [[ "$TW_RC" -eq 1 && "$TW_OUT" != *"ST-RUN-ALIVE"* ]] || TW_BAD="[the stamp over a link: rc $TW_RC]"; tw_same "the stamp" "$TW/ref" "$TW_C"
  cp -R "$TW/st" "$TW/refu"; mv "$TW/refu/.githooks" "$TW/refu/kept"; ln -s kept "$TW/refu/.githooks"; TW_C="$(sr_snap "$TW/refu")"
  tw_run bash "$ROOT/scripts/refresh-instance.sh" --apply "$TW/refu"; [[ "$TW_RC" -eq 1 ]] || TW_BAD="$TW_BAD [the upgrade over a link: rc $TW_RC]"; tw_same "the upgrade" "$TW/refu" "$TW_C"
  mkdir -p "$TW/abs"; sr_answers "$TW/abs.a" new 'trunk=nosuch\n'; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/abs.a" "$TW/abs/in/deep"
  [[ "$TW_RC" -eq 1 && "$TW_OUT" == *"names no local branch"* && -z "$(ls -A "$TW/abs")" ]] || TW_BAD="$TW_BAD [a target that was not there: rc $TW_RC, left $(find "$TW/abs" -mindepth 1 | tr '\n' ' ')]"
  # the check itself refuses here: a file stands where a directory goes, beside paths it could write
  cp -R "$TW/r" "$TW/chk"; echo f > "$TW/chk/steering"; TW_C="$(sr_snap "$TW/chk")"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/chk"
  [[ "$TW_RC" -eq 1 && "$TW_OUT" == *"[ST-PREFLIGHT-REFUSED]"*steering* ]] || TW_BAD="$TW_BAD [a refusal of the check: rc $TW_RC $(head -n 1 <<< "$TW_OUT" | cut -c1-120)]"; tw_same "the refusal of the check" "$TW/chk" "$TW_C"
  cp -R "$TW/st" "$TW/chu"; mv "$TW/chu/.claude/agents" "$TW/chu.agents"; echo f > "$TW/chu/.claude/agents"; TW_C="$(sr_snap "$TW/chu")"; tw_run bash "$ROOT/scripts/refresh-instance.sh" --apply "$TW/chu"
  [[ "$TW_RC" -eq 1 && "$TW_OUT" == *"[ST-PREFLIGHT-REFUSED]"*agents* ]] || TW_BAD="$TW_BAD [the check of an upgrade: rc $TW_RC $(head -n 1 <<< "$TW_OUT" | cut -c1-120)]"; tw_same "the check of an upgrade" "$TW/chu" "$TW_C"
  # a refusal over the claim a KILL left in a target that run had made takes that target out too
  mkdir -p "$TW/kd"; sr_answers "$TW/kd.a" new ""; tw_start "$TW/kd.h" TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/kd.a" "$TW/kd/in/deep"; tw_wait "$TW/kd.h.held" || TW_BAD="$TW_BAD [a new target: never held]"
  tw_kill "$TW/kd.h" KILL; wait "$TW_BG" 2>/dev/null; [[ -e "$TW/kd/in/deep/.claude/setlist-run.json" ]] || TW_BAD="$TW_BAD [a new target: no claim was left]"
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/abs.a" "$TW/kd/in/deep"; [[ "$TW_RC" -eq 1 && -z "$(ls -A "$TW/kd")" ]] || TW_BAD="$TW_BAD [a refusal over a killed claim: rc $TW_RC, left $(find "$TW/kd" -mindepth 1 | tr '\n' ' ')]"
  up_is "0290 ends a: a stamp and an upgrade that are refused, by the write check too, leave no claim, no file of the check and no directory" "$TW_BAD"
  # Catches: a lone run that reads its own claim: the trunk of a repository around a target that was not there, and the
  # note named as work the person has not committed.
  TW_BAD=""; cp -R "$TW/r" "$TW/par"; git -C "$TW/par" checkout -q -b feature/x; git -C "$TW/par" branch other; sr_answers "$TW/par.a" new ""
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW/par/in"; [[ "$(jq -r .trunk "$TW/par/in/.claude/sdd.json" 2>/dev/null)" == main ]] || TW_BAD="[a target inside another repository: rc $TW_RC, trunk $(jq -r .trunk "$TW/par/in/.claude/sdd.json" 2>/dev/null)]"
  ! grep -q setlist-run "$TW/par/.git/info/exclude" 2>/dev/null || TW_BAD="$TW_BAD [the exclude file of the repository around it was written]"
  # the same after a KILL, the target typed with and without a slash at its end
  for tw_w in in2 in3/ in4//deep/.; do
    TW_D="$TW/par.${tw_w%%/*}"; tw_start "$TW_D" TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW/par/$tw_w"; tw_wait "$TW_D.held" || TW_BAD="$TW_BAD [inside another repository, $tw_w: never held]"; tw_kill "$TW_D" KILL; wait "$TW_BG" 2>/dev/null
    tw_run bash "$ROOT/scripts/stamp.sh" "$TW/abs.a" "$TW/par/$tw_w"; [[ "$TW_RC" -eq 1 && ! -e "$TW/par/${tw_w%%/*}" ]] || TW_BAD="$TW_BAD [$tw_w, a refusal after a KILL: rc $TW_RC, left $(cd "$TW/par" && find "${tw_w%%/*}" 2>/dev/null | tr '\n' ' ')]"
    tw_start "$TW_D.b" TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW/par/$tw_w"; tw_wait "$TW_D.b.held" || TW_BAD="$TW_BAD [$tw_w: not held again]"; tw_kill "$TW_D.b" KILL; wait "$TW_BG" 2>/dev/null
    tw_run bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW/par/$tw_w"; [[ "$(jq -r .trunk "$TW/par/$tw_w/.claude/sdd.json" 2>/dev/null)" == main ]] || TW_BAD="$TW_BAD [$tw_w after a KILL: rc $TW_RC, trunk $(jq -r .trunk "$TW/par/$tw_w/.claude/sdd.json" 2>/dev/null)]"
  done
  ! grep -q setlist-run "$TW/par/.git/info/exclude" 2>/dev/null || TW_BAD="$TW_BAD [the exclude file of the repository around it was written after a KILL]"
  # a repository a person made in that directory before running the stamp again is armed as one that stood
  for tw_w in whole short; do
    TW_D="$TW/gi-$tw_w"; mkdir -p "$TW_D"; tw_start "$TW_D.h" TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW_D/new"; tw_wait "$TW_D.h.held" || TW_BAD="$TW_BAD [before git init: never held]"; tw_kill "$TW_D.h" KILL; wait "$TW_BG" 2>/dev/null
    git init -q -b main "$TW_D/new"; if [[ "$tw_w" == whole ]]; then tw_run bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW_D/new"; else tw_run bash -c 'cd "$1" && exec bash "$2" "$3" new' _ "$TW_D" "$ROOT/scripts/stamp.sh" "$TW/par.a"; fi
    [[ "$TW_RC" -eq 0 && "$(git -C "$TW_D/new" config --local --get core.hooksPath)" == .githooks ]] && grep -q setlist-run "$TW_D/new/.git/info/exclude" || TW_BAD="$TW_BAD [a repository made since, the $tw_w path: rc $TW_RC, hooks path $(git -C "$TW_D/new" config --local --get core.hooksPath), $(grep -m1 'ST-' <<< "$TW_OUT" | cut -c1-120)]"
  done
  # one made in a directory above it, which the claim had made too: the target sits below its top, as any that stood
  # does, however it is typed the second time, and its trunk and exclude file are the ones of that repository
  TW_D="$TW/gi-above"; mkdir -p "$TW_D"; tw_start "$TW_D.h" TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW_D/up/new"; tw_wait "$TW_D.h.held" || TW_BAD="$TW_BAD [before git init above: never held]"; tw_kill "$TW_D.h" KILL; wait "$TW_BG" 2>/dev/null
  git init -q -b dev "$TW_D/up"
  for tw_w in ".|$TW_D-d/up/new" "new|$TW_D-n/up" "$TW_D-w/up/new|$TW"; do
    tw_l="${tw_w%%|*}"; case "$tw_l" in .) TW_C="$TW_D-d" ;; new) TW_C="$TW_D-n" ;; *) TW_C="$TW_D-w" ;; esac; cp -R "$TW_D" "$TW_C"
    tw_run bash -c 'cd "$1" && exec bash "$2" "$3" "$4"' _ "${tw_w#*|}" "$ROOT/scripts/stamp.sh" "$TW/par.a" "$tw_l"
    [[ "$TW_RC" -eq 4 && "$TW_OUT" == *"BELOW the top"* && "$(jq -r .trunk "$TW_C/up/new/.claude/sdd.json" 2>/dev/null)" == dev ]] && grep -q setlist-run "$TW_C/up/.git/info/exclude" || TW_BAD="$TW_BAD [a repository made above it since, typed ${tw_l##*/}: rc $TW_RC, trunk $(jq -r .trunk "$TW_C/up/new/.claude/sdd.json" 2>/dev/null), $(grep -m1 'boundary' <<< "$TW_OUT" | cut -c1-120)]"
  done
  mkdir -p "$TW/dmg/.git"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/par.a" "$TW/dmg/in"; [[ "$TW_RC" -eq 1 && "$TW_OUT" == *"[ST-GIT-FAILED]"* && ! -e "$TW/dmg/in" ]] || TW_BAD="$TW_BAD [inside a repository git does not read: rc $TW_RC $(head -n 1 <<< "$TW_OUT" | cut -c1-120)]"
  cp -R "$TW/st" "$TW/cl"; up_commit "$TW/cl" stamp; : > "$TW/cl/.git/info/exclude"; tw_run bash "$ROOT/scripts/refresh-instance.sh" --apply "$TW/cl"
  [[ "$TW_RC" -eq 0 && "$TW_OUT" != *"uncommitted work"* ]] || TW_BAD="$TW_BAD [an upgrade in a clone whose exclude file does not name the note: rc $TW_RC $(grep -m1 'uncommitted' <<< "$TW_OUT")]"
  up_is "0290 ends f: a lone run reads nothing of its own claim, nor of one a KILL left in the directory it had made" "$TW_BAD"
  # Catches: a forge add that fails after another run took the directory over, and takes out what that one wrote.
  # That one still holds it, or has ended and taken its note up; the copy this run was writing goes either way.
  TW_BAD=""; for tw_h in held ended; do
    TW_D="$TW/fo-$tw_h"; cp -R "$TW/r" "$TW_D"; tw_start "$TW_D.h" TW_MV=3 env TW_FAIL=1 bash "$ROOT/scripts/stamp.sh" "$TW/r.f" "$TW_D"; TW_J=$TW_BG; tw_wait "$TW_D.h.held" || TW_BAD="$TW_BAD [$tw_h: the forge add was never held]"
    TW_C="$(cd "$TW_D" && find .github .claude .githooks -type f ! -name '*setlist-run*' ! -name '*.add.*' ! -name '.setlist-new*' 2>/dev/null)"; [[ -n "$TW_C" ]] || TW_BAD="$TW_BAD [$tw_h: nothing was written yet]"
    [[ -n "$(find "$TW_D/.github" "$TW_D/.claude" "$TW_D/.githooks" \( -name '*.add.*' -o -name '.setlist-new*' \) -print)" ]] || TW_BAD="$TW_BAD [$tw_h: no copy is being written]"
    if [[ "$tw_h" == held ]]; then jq '.host = "elsewhere.example"' "$TW_D/.claude/setlist-run.json" > "$TW/j" && cat "$TW/j" > "$TW_D/.claude/setlist-run.json"; else rm -f "$TW_D/.claude/setlist-run.json"; fi
    tw_go "$TW_D.h" "$TW_J"; [[ "$TW_RC" == 1 && "$(cat "$TW_D.h.out")" == *"another run may have taken this directory over"* ]] || TW_BAD="$TW_BAD [$tw_h: rc $TW_RC $(grep -m1 'ST-' "$TW_D.h.out" | cut -c1-200)]"
    [[ "$tw_h" == ended || "$(jq -r .host "$TW_D/.claude/setlist-run.json" 2>/dev/null)" == elsewhere.example ]] || TW_BAD="$TW_BAD [the note of the other run is gone]"
    while IFS= read -r tw_w; do [[ -e "$TW_D/$tw_w" ]] || TW_BAD="$TW_BAD [$tw_h: $tw_w was taken out]"; done <<< "$TW_C"
    tw_w="$(find "$TW_D/.github" "$TW_D/.claude" "$TW_D/.githooks" \( -name '*.add.*' -o -name '.setlist-new*' \) -print)"; [[ -z "$tw_w" ]] || TW_BAD="$TW_BAD [$tw_h: a copy of its own was left]"
  done
  up_is "0290 ends g: a forge add that fails once another run holds the directory, or has held it and ended, takes out its own copy and nothing else, and says so" "$TW_BAD"
  # Catches: the same after a signal in the write check, and an exit that reads as a success.
  TW_BAD=""; for tw_s in TERM:143 INT:130 HUP:129; do for tw_w in stamp up; do
    TW_D="$TW/s-$tw_w-${tw_s%:*}"; if [[ "$tw_w" == stamp ]]; then cp -R "$TW/r" "$TW_D"; set -- TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW_D"
    else cp -R "$TW/st" "$TW_D"; mv "$TW_D/.claude/agents/qa-verifier.md" "$TW_D.q"; jq '.plugin.version = "2.20.0"' "$TW_D/.claude/sdd.json" > "$TW_D.j"; cat "$TW_D.j" > "$TW_D/.claude/sdd.json"; set -- 'TW_RM=/.setlist-write-probe.[0-9]*[0-9]' bash "$ROOT/scripts/refresh-instance.sh" --apply "$TW_D"; fi
    TW_C="$(sr_snap "$TW_D")"; tw_start "$TW_D.h" "$@"; tw_wait "$TW_D.h.held" || TW_BAD="$TW_BAD [$tw_w ${tw_s%:*}: never held]"
    tw_kill "$TW_D.h" "${tw_s%:*}"; wait "$TW_BG" 2>/dev/null; TW_RC="$(cat "$TW_D.h.rc")"
    [[ "$TW_RC" == "${tw_s#*:}" ]] || TW_BAD="$TW_BAD [$tw_w ${tw_s%:*}: rc $TW_RC]"; tw_same "$tw_w ${tw_s%:*}" "$TW_D" "$TW_C"
  done; done
  up_is "0290 ends b: a stamp and an upgrade stopped by TERM, INT and HUP in the write check end by that signal and leave nothing" "$TW_BAD"
  # Catches: a second signal, as of Ctrl-C pressed twice, that cuts the way out short and leaves the claim. Held where
  # the run has its claim and takes its copy out, and held again at the first removal of the way out.
  TW_BAD=""; for tw_w in "stamp INT:130 INT" "up HUP:129 TERM" "remove TERM:143 HUP"; do
    read -r tw_w tw_s tw_h <<< "$tw_w"; TW_D="$TW/ss-$tw_w"; cp -R "$TW/$([[ "$tw_w" == stamp ]] && echo r || echo st)" "$TW_D"
    case "$tw_w" in stamp) set -- "$ROOT/scripts/stamp.sh" "$TW/r.a" ;; up) set -- "$ROOT/scripts/refresh-instance.sh" --apply ;; *) set -- "$ROOT/scripts/unstamp.sh" --yes ;; esac
    TW_C="$(sr_snap "$TW_D")"; tw_start "$TW_D.h" 'TW_RM=/setlist-run.json.new.[0-9]*' env 'TW_OUT_RM=/setlist-run.json.new.[0-9]*' bash "$@" "$TW_D"
    tw_wait "$TW_D.h.held" || TW_BAD="$TW_BAD [$tw_w: never held]"; [[ "$(jq -r .claim "$TW_D/.claude/setlist-run.json" 2>/dev/null)" == true ]] || TW_BAD="$TW_BAD [$tw_w: no claim stood]"
    tw_kill "$TW_D.h" "${tw_s%:*}"; tw_wait "$TW_D.h.out2" || TW_BAD="$TW_BAD [$tw_w: the way out was never held]"
    tw_kill "$TW_D.h" "$tw_h"; tw_go "$TW_D.h" "$TW_BG"; [[ "$TW_RC" == "${tw_s#*:}" ]] || TW_BAD="$TW_BAD [$tw_w: rc $TW_RC]"; tw_same "$tw_w" "$TW_D" "$TW_C"
  done
  up_is "0290 ends h: a stamp, an upgrade and a remove signalled a second time on their way out finish it, end by the first signal and leave nothing" "$TW_BAD"
  # Catches: a signal left to the shell itself while a claim stands, or a handler that a second one can cut short. The
  # newer bash dies of two HUP at once with no way out run, and one HUP to the group is two where a command substitution
  # of it dies: by chance, so what the run set is read from inside it, by an rm of its own shell, once its claim stands.
  # That rm then ends the run by an error, and the way out, which no signal began, is read the same way.
  TW_BAD=""; for tw_w in stamp up remove; do
    TW_D="$TW/tr-$tw_w"; cp -R "$TW/$([[ "$tw_w" == stamp ]] && echo r || echo st)" "$TW_D"
    case "$tw_w" in stamp) set -- "$ROOT/scripts/stamp.sh" "$TW/r.a" ;; up) set -- "$ROOT/scripts/refresh-instance.sh" --apply ;; *) set -- "$ROOT/scripts/unstamp.sh" --yes ;; esac
    TW_C="$(sr_snap "$TW_D")"; tw_run env TW_TR="$TW_D.tr" perl -e '$SIG{INT} = $SIG{HUP} = $SIG{TERM} = "DEFAULT"; exec @ARGV or die' bash -c 'rm() { case "$BASH_SUBSHELL:$*" in 0:*/setlist-run.json.new.[0-9]*) if [ ! -e "$TW_TR" ]; then trap -p INT TERM HUP > "$TW_TR"; exit 7; elif [ ! -e "$TW_TR.out" ]; then trap -p INT TERM HUP > "$TW_TR.out"; fi ;; esac; command rm "$@"; }; export -f rm; exec bash "$@"' _ "$@" "$TW_D"
    [[ "$TW_RC" -eq 7 && "$(grep -cE "^trap -- '' (SIG)?(INT|TERM|HUP)\$" "$TW_D.tr.out" 2>/dev/null)" == 3 ]] || TW_BAD="$TW_BAD [$tw_w ended by an error: rc $TW_RC, on its way out $(tr '\n' ' ' < "$TW_D.tr.out" 2>/dev/null)]"; tw_same "$tw_w ended by an error" "$TW_D" "$TW_C"
    for tw_s in INT:130 TERM:143 HUP:129; do grep -qE "^trap -- 'trap \"\" INT TERM HUP; .*exit ${tw_s#*:}' (SIG)?${tw_s%:*}\$" "$TW_D.tr" 2>/dev/null || TW_BAD="$TW_BAD [$tw_w: ${tw_s%:*} is $(grep -E "${tw_s%:*}\$" "$TW_D.tr" 2>/dev/null || echo 'not trapped')]"; done
  done
  up_is "0290 ends i: a stamp, an upgrade and a remove each take TERM, INT and HUP themselves while their claim stands, and ignore the next first, as the way out of an error does" "$TW_BAD"
  # Catches: a claim left by KILL that holds a run of another command, which has nothing to finish.
  TW_BAD=""; cp -R "$TW/r" "$TW/k"; tw_start "$TW/k.h" TW_RM=/CLAUDE.md bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/k"; tw_wait "$TW/k.h.held" || TW_BAD="[never held]"
  # Catches as well: the check of a first run that removes the file a second one wrote, which the claim now keeps out.
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/k"; tw_refused "a stamp beside the check" ; [[ ! -s "$TW/k/CLAUDE.md" ]] || TW_BAD="$TW_BAD [the second run wrote CLAUDE.md under the check of the first]"
  tw_kill "$TW/k.h" KILL; wait "$TW_BG" 2>/dev/null; [[ "$(jq -r .claim "$TW/k/.claude/setlist-run.json")" == true ]] || TW_BAD="$TW_BAD [no claim was left]"
  cp -R "$TW/r" "$TW/fl"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.f" "$TW/fl"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.f" "$TW/k"
  [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [another command over it: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "another command over it" "$TW/k" "$(sr_snap "$TW/fl")"
  up_is "0290 ends c: a second run beside the write check of a first writes nothing under it, and the claim a KILL left there is taken over by another command, which ends as a lone run" "$TW_BAD"
  # Catches: a dead process nobody collected, read as alive.
  TW_BAD=""; perl -e 'my $p = fork; if (!$p) { my $k = 0; while (!-e "$ARGV[0].end" && $k++ < 6000) { select undef, undef, undef, 0.05 } exit 0 } open(my $f, ">", "$ARGV[0].pid"); print $f $p; close $f; my $n = 0; while (!-e "$ARGV[0].done" && $n++ < 1200) { select undef, undef, undef, 0.1 }' "$TW/z" </dev/null >/dev/null 2>&1 & TW_Z=$!
  tw_full "$TW/z.pid"; TW_P="$(cat "$TW/z.pid")"; tw_lib 'printf "%s\n%s\n%s\n" "$(setlist_run_born '"$TW_P"')" "$(setlist_run_host)" "$(setlist_run_ns)"'
  { IFS= read -r TW_BORN; IFS= read -r TW_HOST; IFS= read -r TW_NS; } <<< "$TW_OUT"; [[ -n "$TW_BORN" ]] || TW_BAD="[the process could not be read while it lived]"
  cp -R "$TW/r" "$TW/zi"; tw_note "$TW/zi" "$TW_P" "$TW_BORN" "$TW_HOST" "$TW_NS" true; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/zi"; tw_refused "while it lives"
  : > "$TW/z.end"; tw_n=0; while [[ "$(ps -o stat= -p "$TW_P" 2>/dev/null || sed 's/^.*) //' "/proc/$TW_P/stat" 2>/dev/null)" != Z* && "$tw_n" -lt 300 ]]; do sleep 0.1; tw_n=$((tw_n + 1)); done
  tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/zi"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [once it ended: rc $TW_RC $(head -n 1 <<< "$TW_OUT")]"; tw_same "once it ended" "$TW/zi" "$TW_W"; : > "$TW/z.done"; wait "$TW_Z" 2>/dev/null
  up_is "0290 ends d: a process that ended and that nobody has collected yet is not alive, and its note is taken over" "$TW_BAD"
  # Catches: the check removing a file that holds bytes by the time it comes back to it.
  TW_BAD=""; mkdir -p "$TW/w"; tw_lib 'cd "'"$TW/w"'" || exit 9; set -T; trap '"'"'case "$BASH_COMMAND" in *" -s "*) [ -s F ] || [ ! -e F ] || echo bytes > F ;; esac'"'"' DEBUG; setlist_write_probe "$PWD" "" F "$PWD" "$PWD/n"; echo "rc=$?"'
  [[ "$TW_OUT" == "rc=0" && "$(cat "$TW/w/F" 2>/dev/null)" == bytes ]] || TW_BAD="[$TW_OUT; $(ls -A "$TW/w" | tr '\n' ' ')]"
  up_is "0290 ends e: a file that gained bytes while the write check had it stays, and is not a refusal" "$TW_BAD"
else bad "0290 ends: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END two-ends-0290

tw_ask() { # tw_ask <instance> <command run in it while the question waits, or :> -> TW_RC, TW_OUT
  local o="$1.ask" i=0; : > "$o"; TW_RC=0
  { until grep -q 'Type yes' "$o"; do i=$((i + 1)); [[ "$i" -lt 900 ]] || exit 0; sleep 0.1; done; ( cd "$1" && eval "$2" ) >/dev/null 2>&1; echo yes; } \
    | ( PATH="$TW_B:$PATH" up_env bash "$ROOT/scripts/unstamp.sh" "$1" > "$o" 2>&1; exit "$?" ) || TW_RC=$?
  TW_OUT="$(cat "$o")"
}
# >>> SHARD-BEGIN two-remove-0290 tier=push cost=40
if shard_region two-remove-0290; then
TW="$WORK/two-remove-0290"; TW_B="$TW/bin"; mkdir -p "$TW"
if tw_bin "$TW_B" && tw_fix "$TW/r" && tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/r" && [[ "$TW_RC" -eq 0 ]]; then
  cp -R "$TW/r" "$TW/ml"; tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/ml"; TW_W="$(sr_snap "$TW/ml")"
  # Catches: a question that holds the directory while it waits, and a remove that goes on beside a stamp begun since.
  TW_BAD=""; cp -R "$TW/r" "$TW/a"; rm -f "$TW/a/AGENTS.md"; cp -R "$TW/a" "$TW/as"; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/r.a" "$TW/as"
  tw_ask "$TW/a" "( tw_start '$TW/h' TW_MV=1 bash '$ROOT/scripts/stamp.sh' '$TW/r.a' '$TW/a'; wait ) & tw_wait '$TW/h.held'"
  [[ -e "$TW/h.held" ]] || TW_BAD="[the stamp was never held]"; tw_refused "the remove after the yes" "/setlist-sdd:retrofit here"
  : > "$TW/h.go"; tw_full "$TW/h.rc"; [[ "$(cat "$TW/h.rc")" == 0 ]] || TW_BAD="$TW_BAD [the stamp: rc $(cat "$TW/h.rc")]"; tw_same "the stamp" "$TW/a" "$(sr_snap "$TW/as")"
  up_is "0290 remove a: a stamp begun while the question waits runs, the remove is refused after the yes while it is alive, and the stamp ends as a lone one" "$TW_BAD"
  # Catches: a remove that takes by the plan what a stamp ended since had written again.
  TW_BAD=""; cp -R "$TW/r" "$TW/b"; rm -f "$TW/b/AGENTS.md"; tw_ask "$TW/b" "bash '$ROOT/scripts/stamp.sh' '$TW/r.a' '$TW/b' </dev/null"
  [[ "$TW_RC" -eq 4 && "$TW_OUT" == *"AGENTS.md: it came after the plan above was read"* && -e "$TW/b/AGENTS.md" && -e "$TW/b/.claude/stamp-record.json" ]] || TW_BAD="[after a stamp that ended: rc $TW_RC, $(tail -n 1 <<< "$TW_OUT")]"
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/b"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [the run again: rc $TW_RC $(tail -n 1 <<< "$TW_OUT")]"; tw_same "the run again" "$TW/b" "$TW_W"
  up_is "0290 remove b: after a stamp that began and ended while the question waited, the remove leaves the file it wrote, with the record that names it, and ends at 4, and the run again ends as a lone remove" "$TW_BAD"
  # Catches: a delivered file a short record does not name, called not written by the stamp, or an end of 0 beside it.
  TW_BAD=""; cp -R "$TW/r" "$TW/s"; jq 'del(.files[".claude/hooks/scope-hook.sh", ".claude/settings.json", "ROADMAP.md", "AGENTS.md"])' "$TW/s/.claude/stamp-record.json" > "$TW/j" && cat "$TW/j" > "$TW/s/.claude/stamp-record.json"
  echo mine >> "$TW/s/.claude/settings.json"; : > "$TW/s/ROADMAP.md"; TW_C="$(sr_snap "$TW/s")"
  tw_run bash "$ROOT/scripts/unstamp.sh" --dry-run "$TW/s"; [[ "$TW_RC" -eq 5 && "$TW_OUT" == *"files Setlist delivered would stay here"* && "$(sr_snap "$TW/s")" == "$TW_C" ]] || TW_BAD="[the dry run: rc $TW_RC]"
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/s"; TW_C="$(sed -n '/^unstamp.sh: the result/,$p' <<< "$TW_OUT")"
  TW_N="$(rm_section "$TW_C" 'Left, delivered by Setlist and not named' | grep -c .)"
  [[ "$TW_RC" -eq 5 && "$TW_N" -eq 2 && "$(tail -n 1 <<< "$TW_OUT")" == "unstamp.sh: not complete: $TW_N of the files Setlist delivered stay here"*"Next: read each one"* ]] || TW_BAD="$TW_BAD [the remove: rc $TW_RC, $TW_N listed, $(tail -n 1 <<< "$TW_OUT")]"
  rm_section "$TW_C" 'Left, delivered by Setlist and not named' | grep -q '^\.claude/hooks/scope-hook\.sh (the bytes of ' || TW_BAD="$TW_BAD [the hook is not named as delivered]"
  rm_section "$TW_C" 'Left, delivered by Setlist and not named' | grep -q '^AGENTS\.md (the bytes of ' || TW_BAD="$TW_BAD [AGENTS.md is not named as delivered]"
  rm_section "$TW_C" 'Left, not named in the record' | grep -q '^\.claude/settings\.json$' || TW_BAD="$TW_BAD [the settings file, changed since, is not named as one that cannot be told]"
  rm_section "$TW_C" 'Left, not named in the record' | grep -q '^ROADMAP\.md (empty)$' || TW_BAD="$TW_BAD [the empty file is not named as one that cannot be told]"
  ! rm_section "$TW_C" 'Left, not written by the stamp' | grep -q 'scope-hook\|ROADMAP\|AGENTS\|settings' || TW_BAD="$TW_BAD [a file that may be delivered is called not written by the stamp]"
  for tw_w in .claude/hooks/scope-hook.sh .claude/settings.json ROADMAP.md AGENTS.md; do [[ -e "$TW/s/$tw_w" ]] || TW_BAD="$TW_BAD [$tw_w was taken]"; done
  [[ ! -e "$TW/s/CLAUDE.md" && -z "$(tw_left "$TW/s")" ]] || TW_BAD="$TW_BAD [a file the record names stayed, or a claim]"
  up_is "0290 remove c: over a short record the remove takes what it names, leaves and names each other file for what it is, counts the delivered ones, says the next step and ends at 5, the dry run too" "$TW_BAD"
  # Catches: an empty file that belongs to the project and makes a whole record read as short.
  TW_BAD=""; cp -R "$TW/r" "$TW/e"; jq 'del(.files["steering/.gitkeep"])' "$TW/e/.claude/stamp-record.json" > "$TW/j" && cat "$TW/j" > "$TW/e/.claude/stamp-record.json"
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/e"; [[ "$TW_RC" -eq 0 && "$TW_OUT" != *"not complete"* ]] || TW_BAD="[rc $TW_RC]"
  # a file nobody could read is said so there too: a git that does not read that one, since root reads any file
  cp -R "$TW/r" "$TW/un"; jq 'del(.files["AGENTS.md"])' "$TW/un/.claude/stamp-record.json" > "$TW/j" && cat "$TW/j" > "$TW/un/.claude/stamp-record.json"
  mkdir -p "$TW/bin-un"; printf '#!/bin/bash\ncase "$*" in *hash-object*/AGENTS.md) exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$TW/bin-un/git"; chmod +x "$TW/bin-un/git"
  tw_run env "PATH=$TW/bin-un:$TW_B:$PATH" bash "$ROOT/scripts/unstamp.sh" --yes "$TW/un"; [[ "$TW_RC" -eq 0 && "$TW_OUT" == *"AGENTS.md (git could not read its bytes)"* ]] || TW_BAD="$TW_BAD [an unreadable file: rc $TW_RC, $(grep -m1 'AGENTS' <<< "$TW_OUT")]"
  up_is "0290 remove d: an empty file the record does not name never makes the record short, and one that cannot be read is named with that" "$TW_BAD"
  # Catches: a remove that takes the directory of a killed claim for one it made, and then fails on its own plan.
  # The status file, which a remove leaves, is out of both, so that .claude empties and goes.
  TW_BAD=""; cp -R "$TW/r" "$TW/kc"; rm -f "$TW/kc/.claude/status.json"; cp -R "$TW/kc" "$TW/kl"; tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/kl"; [[ "$TW_RC" -eq 0 && ! -e "$TW/kl/.claude" ]] || TW_BAD="[the lone one: rc $TW_RC, or .claude stayed]"
  tw_note "$TW/kc" "$$" "1 another start" "$(uname -n)" "" true 11 1
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/kc"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="$TW_BAD [over a killed claim: rc $TW_RC $(tail -n 1 <<< "$TW_OUT")]"; tw_same "over a killed claim" "$TW/kc" "$(sr_snap "$TW/kl")"
  # and of a remove killed at its very end only the note stands: the refusal says so, and what to delete
  mkdir -p "$TW/le"; tw_note "$TW/le" "$$" "1 another start" "$(uname -n)" "" true 11; TW_C="$(us_tree "$TW/le")"; tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/le"
  [[ "$TW_RC" -eq 1 && "$TW_OUT" == *"[ST-NOT-AN-INSTANCE]"*"only the note of a run"*"only where this directory is the top of its own repository and not a linked worktree, run git config --local --remove-section setlist-stamp"*"wait until that run has ended"* &&"$(us_tree "$TW/le")" == "$TW_C" ]] || TW_BAD="$TW_BAD [the note alone: rc $TW_RC $(head -n 1 <<< "$TW_OUT" | cut -c1-160)]"
  up_is "0290 remove h: over the claim a KILL left a remove ends as a lone one, and where a remove was killed at its very end the refusal names what is left" "$TW_BAD"
  # Catches: the old chain written over a hooks path whose configuration names another one by now (0285-R3-2).
  TW_BAD=""; tw_fix "$TW/ch"; for tw_w in .husky .other; do mkdir -p "$TW/ch/$tw_w"; printf '#!/bin/sh\nexit 0\n' > "$TW/ch/$tw_w/commit-msg"; chmod +x "$TW/ch/$tw_w/commit-msg"; done; up_commit "$TW/ch" hooks
  git -C "$TW/ch" config core.hooksPath .husky; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/ch.a" "$TW/ch"; [[ "$TW_RC" -eq 0 && "$(jq -r .hooks_chain "$TW/ch/.claude/sdd.json")" == .husky ]] || TW_BAD="[the fixture is not chained: rc $TW_RC]"
  printf '\n' >> "$TW/ch/.claude/sdd.json" # a configuration the plan leaves, so its own change stops nothing else
  git -C "$TW/ch" config --remove-section setlist-stamp # as another clone, which recorded no value of its own
  tw_ask "$TW/ch" "sed 's/\\.husky/.other/' .claude/sdd.json > '$TW/j2' && cat '$TW/j2' > .claude/sdd.json"
  grep -q '\.other' "$TW/ch/.claude/sdd.json" || TW_BAD="$TW_BAD [the chain was not changed]"
  [[ "$TW_RC" -eq 4 && "$(git -C "$TW/ch" config --local --get core.hooksPath)" == .githooks && "$TW_OUT" == *"\"hooks_chain\" in .claude/sdd.json changed after the plan"* ]] || TW_BAD="$TW_BAD [rc $TW_RC, hooks path $(git -C "$TW/ch" config --local --get core.hooksPath)]"
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/ch"; [[ "$TW_RC" -eq 0 && "$(git -C "$TW/ch" config --local --get core.hooksPath)" == .other ]] || TW_BAD="$TW_BAD [the run again: rc $TW_RC, hooks path $(git -C "$TW/ch" config --local --get core.hooksPath)]"
  up_is "0290 remove e: a hooks_chain changed while the question waits is read again, the old one is not written, and the run again restores the new one" "$TW_BAD"
  # Catches: a record kept for good beside a configuration that is the last file it names (0285-R1-2a).
  TW_BAD=""; cp -R "$TW/r" "$TW/cf"; tw_ask "$TW/cf" 'printf "\n" >> .claude/sdd.json'; [[ "$TW_RC" -eq 4 && -e "$TW/cf/.claude/stamp-record.json" ]] || TW_BAD="[the first run: rc $TW_RC]"
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/cf"; [[ "$TW_RC" -eq 0 && ! -e "$TW/cf/.claude/stamp-record.json" && -e "$TW/cf/.claude/sdd.json" ]] || TW_BAD="$TW_BAD [the run again: rc $TW_RC, record $(ls "$TW/cf/.claude" | tr '\n' ' ')]"
  up_is "0290 remove f: where only the configuration changed while the question waited, the run again takes the record and leaves the configuration" "$TW_BAD"
  # Catches: a hooks path unset over a hook of the project that came into its directory meanwhile (0285-R3-1).
  # A hook by a name git knows, and a file by a name nobody knows, which only the reading of the directory finds.
  TW_BAD=""; tw_fix "$TW/g"; git -C "$TW/g" config core.hooksPath .githooks; tw_run bash "$ROOT/scripts/stamp.sh" "$TW/g.a" "$TW/g"; [[ "$TW_RC" -eq 0 ]] || TW_BAD="[the fixture: rc $TW_RC]"
  cp -R "$TW/g" "$TW/gn"; tw_ask "$TW/gn" 'echo x > .githooks/own-rules'
  [[ "$TW_RC" -eq 4 && "$TW_OUT" == *".githooks/own-rules: it came after"* && "$(git -C "$TW/gn" config --local --get core.hooksPath)" == .githooks ]] || TW_BAD="$TW_BAD [a file by another name: rc $TW_RC, hooks path $(git -C "$TW/gn" config --local --get core.hooksPath)]"
  tw_ask "$TW/g" 'printf "#!/bin/sh\nexit 0\n" > .githooks/post-merge; chmod +x .githooks/post-merge'
  [[ "$TW_RC" -eq 4 && -e "$TW/g/.githooks/post-merge" && -e "$TW/g/.claude/stamp-record.json" && "$(git -C "$TW/g" config --local --get core.hooksPath)" == .githooks ]] || TW_BAD="$TW_BAD [rc $TW_RC, hooks path $(git -C "$TW/g" config --local --get core.hooksPath), record $(ls "$TW/g/.claude" 2>/dev/null | tr '\n' ' ')]"
  tw_run bash "$ROOT/scripts/unstamp.sh" --yes "$TW/g"; [[ "$TW_RC" -eq 0 && -e "$TW/g/.githooks/post-merge" && ! -e "$TW/g/.githooks/pre-commit" ]] || TW_BAD="$TW_BAD [the run again: rc $TW_RC $(tail -n 1 <<< "$TW_OUT")]"
  up_is "0290 remove g: a hook put into .githooks while the question waits keeps the hooks path and the record, and the run again ends at 0 with the hook kept" "$TW_BAD"
else bad "0290 remove: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END two-remove-0290
