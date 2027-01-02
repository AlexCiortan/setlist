# shellcheck shell=bash
# Shard 50: what a person wrote after a run was stopped (spec 0293). Sourced by test/run-tests.sh.
#
# =============================================================================
# A PATH IN THE NOTE IS NOT PROOF OF WHO WROTE IT. The note of a stopped run names the paths that were not there when it
# began. Here a run is ended by KILL at a named rename, a person makes or changes a file at one of those paths, and the
# same command is run again: their bytes stand, the output names the file, and the record does not claim it. Where the
# run is refused, the step its Next line names is then done, and the run must end as one that was never stopped. The
# sr_*, us_*, up_* helpers of shards 42, 24 and 38 are read here.
# =============================================================================

se_bin() { # se_bin <dir>: an mv and a cp that do what the SE_ variables ask of the run under test, and nothing without them
  local d="$1"; mkdir -p "$d" || return 1
  # SE_STOP, a destination: the whole group of the run ends just before its rename, or just after with SE_WHEN=after.
  # SE_FAIL, a destination: SE_DO runs, then that rename answers 1.
  { printf '#!/bin/bash\nfor l in "$@"; do :; done\n'
    printf 'if [ -n "${SE_STOP:-}" ]; then case "$l" in *"$SE_STOP") [ "$SE_WHEN" = before ] || %q "$@"; kill -KILL -- "-$(cat "$SE_PG")"; exit 1 ;; esac; fi\n' "$(command -v mv)"
    printf 'if [ -n "${SE_FAIL:-}" ]; then case "$l" in *"$SE_FAIL") [ -z "${SE_DO:-}" ] || bash "$SE_DO"; exit 1 ;; esac; fi\nexec %q "$@"\n' "$(command -v mv)"; } > "$d/mv"
  # SE_LATE, a source: the copy is made, and then SE_DO runs, which is after every reading but the last. SE_NOCP, a
  # destination: that copy answers 1.
  printf '#!/bin/bash\nif [ -n "${SE_NOCP:-}" ]; then case "$*" in *"$SE_NOCP") exit 1 ;; esac; fi\n%q "$@" || exit\nif [ -n "${SE_LATE:-}" ]; then case "$*" in *"$SE_LATE"*) bash "$SE_DO" ;; esac; fi\n' "$(command -v cp)" > "$d/cp"
  printf '#!/bin/bash\nif [ "$#" -eq 1 ] && [ "$1" = +%%F ]; then echo 2026-12-01; exit 0; fi\nexec %q "$@"\n' "$(command -v date)" > "$d/date"
  chmod +x "$d/mv" "$d/cp" "$d/date"
}
se_run() { SE_RC=0; SE_OUT="$(PATH="$SE_B:$PATH" up_env "$@" 2>&1 </dev/null)" || SE_RC=$?; } # se_run [VAR=value...] <command...> -> SE_RC, SE_OUT
se_stop() { # se_stop <before|after> <destination> <command...>: the run ended there by KILL, as the leader of its own group
  local w="$1" p="$2"; shift 2; : > "$SE/pg"
  se_run env SE_STOP="$p" SE_WHEN="$w" SE_PG="$SE/pg" perl -e 'setpgrp(0, 0) or die; open(my $f, ">", $ENV{SE_PG}) or die; print $f $$; close($f) or die; alarm(300); exec @ARGV or die' "$@"
  [[ "$SE_RC" -eq 137 ]] || SE_BAD="$SE_BAD [the stop at $p: rc $SE_RC]"
}
se_forge() { se_run "${@:2}" bash "$ROOT/scripts/stamp.sh" "$SE/r.f" "$1"; } # se_forge <dir> [VAR=value...]: the forge add
se_forge_stop() { cp -R "$SE/r" "$1"; se_stop "$2" "$3" bash "$ROOT/scripts/stamp.sh" "$SE/r.f" "$1"; } # se_forge_stop <dir> <before|after> <destination>
se_says() { local t; for t in "${@:2}"; do [[ "$SE_OUT" == *"$t"* ]] || SE_BAD="$SE_BAD [$1 does not say: $t]"; done; } # se_says <label> <text>...
se_ends() { # se_ends <label> <dir>: the run just made ended at 0 as a run that was never stopped
  local n; n="$(sr_snap "$2")"; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [$1: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-160)]"
  [[ "$n" == "$SE_W" ]] || SE_BAD="$SE_BAD [$1: $(diff <(printf '%s\n' "$SE_W") <(printf '%s\n' "$n") | grep '^[<>]' | head -n 4 | tr '\n' ' ')]"
}
se_refused() { # se_refused <label> <dir> <tree before>: refused by the code, with one Next line at the end, and not a byte moved
  [[ "$SE_RC" -eq 1 && "$SE_OUT" == *"[ST-RUN-STOPPED]"*"Nothing has been written."* && "$(grep -c '^Next: ' <<< "$SE_OUT")" -eq 1 && "$(tail -n 1 <<< "$SE_OUT")" == "Next: "*"then run the stamp again"* ]] \
    || SE_BAD="$SE_BAD [$1: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-200)]"
  [[ "$(us_tree "$2")" == "$3" ]] || SE_BAD="$SE_BAD [$1: something moved: $(diff <(printf '%s\n' "$3") <(us_tree "$2") | grep '^[<>]' | head -n 3 | tr '\n' ' ')]"
}
se_rec() { jq -e --arg p "$2" '.files | has($p)' "$1/.claude/stamp-record.json" >/dev/null 2>&1; } # se_rec <dir> <path>: the record names it
se_husky() { # se_husky <dir>: a hook layer with a hook under a name this plugin does not stamp, and git running it
  mkdir -p "$1/.husky" && printf '#!/bin/sh\nexit 0\n' > "$1/.husky/commit-msg" && chmod +x "$1/.husky/commit-msg" && up_commit "$1" husky && git -C "$1" config core.hooksPath .husky
}
SE_FW=.github/workflows/setlist-forge-check.yml; SE_FC=.claude/hooks/forge-check.sh; SE_FL=.githooks/setlist-hook-lib.sh; SE_FJ=.claude/sdd.json; SE_FR=.claude/stamp-record.json
se_fixture() { # se_fixture <dir>: the project, the answers of the forge add, and what a run never stopped leaves (SE_W)
  SE="$1"; SE_B="$SE/bin"; mkdir -p "$SE" && se_bin "$SE_B" && sr_retro "$SE/r" && sr_answers "$SE/r.f" retrofit 'trunk=main\nprofile=forge\n' && sr_answers "$SE/r.a" retrofit 'trunk=main\n' \
    && cp -R "$SE/r" "$SE/lone" && se_forge "$SE/lone" && [[ "$SE_RC" -eq 0 ]] && SE_W="$(sr_snap "$SE/lone")"
}

# >>> SHARD-BEGIN stopped-edit-forge-0293 tier=push cost=16
if shard_region stopped-edit-forge-0293; then
if se_fixture "$WORK/stopped-edit-forge-0293"; then
  # Catches: a noted path read as written by this run whatever it holds, for each of the four and for one only noted yet.
  SE_N=0
  for se_c in "after|$SE_FW" "after|$SE_FC" "after|$SE_FL" "after|$SE_FR" "before|$SE_FC"; do
    SE_N=$((SE_N + 1)); SE_BAD=""; SE_D="$SE/e$SE_N"; se_p="${se_c#*|}"; se_forge_stop "$SE_D" "${se_c%%|*}" "$se_p"
    mkdir -p "$(dirname "$SE_D/$se_p")"; echo '# a line of the person' >> "$SE_D/$se_p"; SE_T="$(us_tree "$SE_D")"; cp "$SE_D/$se_p" "$SE_D.mine"
    se_forge "$SE_D"; se_refused "the run again" "$SE_D" "$SE_T"; se_says "the refusal" "other bytes than this run writes there: $se_p. They were written or changed since the stopped run" "Next: move $se_p aside"
    # the step of the Next line, then the command again
    mv "$SE_D/$se_p" "$SE_D.aside"; cmp -s "$SE_D.aside" "$SE_D.mine" || SE_BAD="$SE_BAD [the bytes of the person are not the ones that stood]"
    se_forge "$SE_D"; se_ends "after the step it names" "$SE_D"
    [[ "${se_c%%|*}" == after ]] && se_t="changed after the stop" || se_t="made by the person after the stop"
    up_is "0293 forge a: $se_p, $se_t, is refused by name with nothing written, and moved aside the same command ends as a lone run" "$SE_BAD"
  done
  # Catches: a refusal that names the first path alone, so the person meets one after the other.
  SE_BAD=""; SE_D="$SE/two"; se_forge_stop "$SE_D" after "$SE_FL"; echo x >> "$SE_D/$SE_FW"; echo x >> "$SE_D/$SE_FL"; printf '{,\n' > "$SE_D/$SE_FJ"; SE_T="$(us_tree "$SE_D")"
  se_forge "$SE_D"; se_refused "the run again" "$SE_D" "$SE_T"; se_says "the refusal" "writes there: $SE_FW $SE_FL." "$SE_FJ is not one JSON object" "Next: move $SE_FW $SE_FL aside" "make $SE_FJ one JSON object"
  mv "$SE_D/$SE_FW" "$SE_D.a"; mv "$SE_D/$SE_FL" "$SE_D.b"; echo '{}' > "$SE_D/$SE_FJ"; se_forge "$SE_D"; se_ends "after the steps it names" "$SE_D"
  up_is "0293 forge b: two changed files and a configuration that does not parse are named together, and the steps of the one Next line lead to the end of a lone run" "$SE_BAD"
  # Catches: a finish across two releases, where the bytes of the stopped run are not the ones of this one.
  SE_BAD=""; SE_D="$SE/ver"; se_forge_stop "$SE_D" after "$SE_FW"; echo x >> "$SE_D/$SE_FW"; jq '.plugin_version = "2.22.0"' "$SE_D/.claude/setlist-run.json" > "$SE/j" && cat "$SE/j" > "$SE_D/.claude/setlist-run.json"; SE_T="$(us_tree "$SE_D")"
  se_forge "$SE_D"; [[ "$SE_RC" -eq 1 && "$SE_OUT" == *"[ST-RUN-STOPPED]"*"of plugin 2.22.0"* && "$(us_tree "$SE_D")" == "$SE_T" ]] || SE_BAD="$SE_BAD [rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-160)]"
  up_is "0293 forge c: the note of another plugin version beside a changed file is refused, and nothing moves" "$SE_BAD"
else bad "0293 forge: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-forge-0293

# >>> SHARD-BEGIN stopped-edit-config-0293 tier=push cost=18
if shard_region stopped-edit-config-0293; then
if se_fixture "$WORK/stopped-edit-config-0293"; then
  se_cfg() { # se_cfg <label>: the finish ended at 0, and but for the configuration the tree is that of a lone run, its record included
    [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [$1: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-200)]"
    [[ "$(sr_snap "$SE_D" | grep -v "^\./$SE_FJ ")" == "$(grep -v "^\./$SE_FJ " <<< "$SE_W")" ]] || SE_BAD="$SE_BAD [$1: more than the configuration differs from a lone run]"
    [[ "$(jq -c '[.trunk, .profile, .plugin.version]' "$SE_D/$SE_FJ" 2>/dev/null)" == "$(jq -c '[.trunk, .profile, .plugin.version]' "$SE/lone/$SE_FJ")" ]] || SE_BAD="$SE_BAD [$1: the keys of the add are $(jq -c . "$SE_D/$SE_FJ" 2>&1 | cut -c1-160)]"
  }
  # Catches: the configuration written over, refused, or rewritten where nothing in it had to move.
  SE_BAD=""; SE_D="$SE/key"; se_forge_stop "$SE_D" after "$SE_FJ"; printf '{"scan_exclusions": ["tests/fixtures"],\n  %s\n' "$(tail -n +2 "$SE_D/$SE_FJ")" > "$SE/j"; cat "$SE/j" > "$SE_D/$SE_FJ"
  se_forge "$SE_D"; se_cfg "a key added"; cmp -s "$SE/j" "$SE_D/$SE_FJ" || SE_BAD="$SE_BAD [the file the person left was rewritten]"; se_says "the finish" "$SE_FJ holds other bytes than this add writes there, with the keys of the add as they should be, so it is left as it is" "wrote 4 files" "  $SE_FJ"
  # the record names the bytes of the add, so the remove leaves a configuration that holds more, as after a lone run
  se_run bash "$ROOT/scripts/unstamp.sh" --yes "$SE_D"; cmp -s "$SE/j" "$SE_D/$SE_FJ" && [[ ! -e "$SE_D/$SE_FC" ]] || SE_BAD="$SE_BAD [the remove took the key, or took nothing: rc $SE_RC]"
  up_is "0293 config a: a key added to the configuration after the stop is there after the finish, byte for byte, the run ends as a lone run, and a remove leaves it" "$SE_BAD"
  # Catches: a configuration made before the add wrote its own, its keys dropped or those of the add not set, or what the run built left behind.
  SE_BAD=""; SE_D="$SE/made"; se_forge_stop "$SE_D" before "$SE_FJ"; printf '{\r\n  "mine": 1,\r\n  "plugin": {"note": "kept"}\r\n}\r\n' > "$SE_D/$SE_FJ"
  mkdir -p "$SE/tmp"; se_forge "$SE_D" TMPDIR="$SE/tmp"; se_cfg "made by the person"; [[ -z "$(ls -A "$SE/tmp")" ]] || SE_BAD="$SE_BAD [left in the temporary directory: $(find "$SE/tmp" -mindepth 1 | tr '\n' ' ')]"
  [[ "$(jq -c '[.mine, .plugin.note]' "$SE_D/$SE_FJ")" == '[1,"kept"]' ]] || SE_BAD="$SE_BAD [the keys of the person: $(jq -c . "$SE_D/$SE_FJ")]"
  [[ "$(tr -cd '\r' < "$SE_D/$SE_FJ" | wc -c)" -eq "$(tr -cd '\n' < "$SE_D/$SE_FJ" | wc -c)" ]] || SE_BAD="$SE_BAD [the line ends of the file changed]"
  up_is "0293 config b: a configuration the person made after the stop keeps its keys and its line ends and gains those of the forge add" "$SE_BAD"
  # Catches: a key of the add that the person had moved, set back without a word.
  SE_BAD=""; SE_D="$SE/moved"; se_forge_stop "$SE_D" after "$SE_FJ"; jq '.trunk = "release" | .mine = 2' "$SE_D/$SE_FJ" > "$SE/j" && cat "$SE/j" > "$SE_D/$SE_FJ"
  se_forge "$SE_D"; se_cfg "a key of the add moved"; [[ "$(jq -c .mine "$SE_D/$SE_FJ")" == 2 ]] || SE_BAD="$SE_BAD [the key of the person is gone]"; se_says "the finish" 'trunk to "main" (it held "release")'
  # and a value under a key of the add that cannot hold the one the add sets there
  SE_D="$SE/odd"; se_forge_stop "$SE_D" after "$SE_FJ"; jq '.plugin = "mine"' "$SE_D/$SE_FJ" > "$SE/j" && cat "$SE/j" > "$SE_D/$SE_FJ"; se_forge "$SE_D"; se_cfg "a plugin that is a text"; se_says "the finish" 'this run sets plugin to {"version":' '(it held "mine")'
  SE_D="$SE/false"; se_forge_stop "$SE_D" after "$SE_FJ"; echo '{"plugin": false}' > "$SE_D/$SE_FJ"; se_forge "$SE_D"; se_cfg "a plugin that is false"; se_says "the finish" '(it held false)'
  up_is "0293 config c: a trunk or a plugin the person had changed is set to the one of the add again and the value it held is named" "$SE_BAD"
  # Catches: a configuration that cannot be merged, written over, or refused with the advice to delete it.
  SE_BAD=""; SE_N=0
  for se_t in '{,' '[]' '' '{} {}'; do
    SE_N=$((SE_N + 1)); SE_D="$SE/bad$SE_N"; se_forge_stop "$SE_D" after "$SE_FJ"; printf '%s' "$se_t" > "$SE_D/$SE_FJ"; SE_T="$(us_tree "$SE_D")"
    se_forge "$SE_D"; se_refused "[$se_t]" "$SE_D" "$SE_T"; se_says "[$se_t]" "Next: make $SE_FJ one JSON object"; [[ "$SE_OUT" != *delete* ]] || SE_BAD="$SE_BAD [$se_t: it says to delete it]"
    echo '{}' > "$SE_D/$SE_FJ"; se_forge "$SE_D"; se_ends "[$se_t] mended" "$SE_D"
  done
  # and one that cannot be copied is not said to be no JSON
  SE_D="$SE/nocp"; se_forge_stop "$SE_D" before "$SE_FJ"; echo '{"mine": 1}' > "$SE_D/$SE_FJ"; SE_T="$(us_tree "$SE_D")"; se_forge "$SE_D" SE_NOCP=/sdd.theirs.json
  [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$SE_T" && "$SE_OUT" != *"not one JSON object"* ]] || SE_BAD="$SE_BAD [a copy that fails: rc $SE_RC]"; se_says "a copy that fails" "[ST-WRITE-FAILED] could not copy $SE_FJ to read it. Nothing has been written."
  up_is "0293 config d: a configuration that is not one JSON object is refused with nothing written and no word of deleting it, and mended as the Next line says the run ends as a lone one" "$SE_BAD"
else bad "0293 config: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-config-0293

# >>> SHARD-BEGIN stopped-edit-late-0293 tier=push cost=22
if shard_region stopped-edit-late-0293; then
if se_fixture "$WORK/stopped-edit-late-0293"; then
  se_do() { printf '%s\n' "$1" > "$SE/do.sh"; } # se_do <commands>: what the person does while the run is at that step
  # Catches: a file that arrives after the readings and before the rename, in a run that was never stopped too.
  SE_BAD=""; SE_D="$SE/late"; cp -R "$SE/r" "$SE_D"; se_do "echo mine > '$SE_D/$SE_FC'"
  se_forge "$SE_D" SE_LATE=/scripts/forge-check.sh SE_DO="$SE/do.sh"
  [[ "$SE_RC" -eq 1 && "$(cat "$SE_D/$SE_FC" 2>/dev/null)" == mine ]] || SE_BAD="$SE_BAD [rc $SE_RC, the file now holds: $(head -n 1 "$SE_D/$SE_FC" 2>/dev/null | cut -c1-60)]"
  se_says "the stop" "[ST-WRITE-FAILED] $SE_FC was written, changed or deleted while this ran" "Next: see what else works in this directory, move $SE_FC aside, then run the stamp again"; [[ ! -e "$SE_D/$SE_FW" && -e "$SE_D/.claude/setlist-run.json" ]] || SE_BAD="$SE_BAD [the workflow stayed, or the note went]"
  [[ -z "$(find "$SE_D" -name '.setlist-new*' -print)" ]] || SE_BAD="$SE_BAD [a copy was left]"
  mv "$SE_D/$SE_FC" "$SE_D.aside"; se_forge "$SE_D"; se_ends "after the step it names" "$SE_D"
  # and the configuration, which a finish merges
  SE_D="$SE/latec"; se_forge_stop "$SE_D" before "$SE_FJ"; echo '{"mine": 1}' > "$SE_D/$SE_FJ"; se_do "echo '{\"mine\": 1, \"more\": 2}' > '$SE_D/$SE_FJ'"
  se_forge "$SE_D" SE_LATE=/sdd.merged.json SE_DO="$SE/do.sh"; [[ "$SE_RC" -eq 1 && "$(jq -c . "$SE_D/$SE_FJ")" == '{"mine":1,"more":2}' ]] || SE_BAD="$SE_BAD [the configuration: rc $SE_RC $(jq -c . "$SE_D/$SE_FJ")]"
  se_says "the stop" "[ST-WRITE-FAILED] $SE_FJ was written, changed or deleted while this ran" "Next: see what else works in this directory, then run the stamp again"; [[ "$SE_OUT" != *"move $SE_FJ aside"* ]] || SE_BAD="$SE_BAD [it says to move the configuration]"
  se_forge "$SE_D"; [[ "$SE_RC" -eq 0 && "$(jq -c '[.mine, .more, .trunk]' "$SE_D/$SE_FJ")" == '[1,2,"main"]' ]] || SE_BAD="$SE_BAD [the run again: rc $SE_RC $(jq -c . "$SE_D/$SE_FJ")]"
  up_is "0293 late a: a file, and a configuration, saved between the readings and the rename stand and are named, and the step of the Next line ends the run" "$SE_BAD"
  # Catches: an undo that deletes by name what the person changed since this run wrote it.
  SE_BAD=""; SE_D="$SE/undo"; cp -R "$SE/r" "$SE_D"; se_do "echo '# mine' >> '$SE_D/$SE_FW'"
  se_forge "$SE_D" SE_FAIL="$SE_FJ" SE_DO="$SE/do.sh"
  [[ "$SE_RC" -eq 1 && "$(tail -n 1 "$SE_D/$SE_FW" 2>/dev/null)" == '# mine' && ! -e "$SE_D/$SE_FC" && ! -e "$SE_D/$SE_FL" && -e "$SE_D/.claude/setlist-run.json" ]] || SE_BAD="$SE_BAD [rc $SE_RC, stands: $(cd "$SE_D" && find .github .claude .githooks -type f 2>/dev/null | tr '\n' ' ')]"
  se_says "the failure" "[ST-WRITE-FAILED]" "$SE_FW did not hold what the add writes there and was left" "Next: check" ", move $SE_FW aside, then run the stamp again"; [[ "$SE_OUT" != *"nothing of the forge check is left here"* ]] || SE_BAD="$SE_BAD [it says that nothing is left]"
  SE_T="$(us_tree "$SE_D")"; se_forge "$SE_D"; se_refused "the run again" "$SE_D" "$SE_T"; mv "$SE_D/$SE_FW" "$SE_D.aside"; se_forge "$SE_D"; se_ends "moved aside" "$SE_D"
  up_is "0293 late b: an add that fails after the person changed a file it had written takes out the rest, leaves and names that one, and is finished by the same command" "$SE_BAD"
  # Catches: a merged configuration taken out, or left with no note, which the next add would tell the person to delete.
  # The finish fails after the configuration, at it, and before it.
  SE_BAD=""; SE_N=0
  for se_p in "$SE_FR" "$SE_FJ" "$SE_FL"; do
    SE_N=$((SE_N + 1)); SE_D="$SE/undoc$SE_N"; se_forge_stop "$SE_D" before "$SE_FL"; echo '{"mine": 1}' > "$SE_D/$SE_FJ"
    se_forge "$SE_D" SE_FAIL="$se_p"; [[ "$SE_RC" -eq 1 && "$(jq -c .mine "$SE_D/$SE_FJ" 2>/dev/null)" == 1 && -e "$SE_D/.claude/setlist-run.json" && ! -e "$SE_D/$SE_FW" ]] || SE_BAD="$SE_BAD [failed at $se_p: rc $SE_RC, the configuration: $(jq -c . "$SE_D/$SE_FJ" 2>&1 | cut -c1-120), or the note went]"
    se_says "failed at $se_p" "but $SE_FJ"; [[ "$SE_OUT" != *"nothing of the forge check is left here"* && "$SE_OUT" != *"delete"* ]] || SE_BAD="$SE_BAD [failed at $se_p: it says that nothing is left, or to delete]"
    [[ "$(cat "$SE_D/$SE_FJ")" == '{"mine": 1}' ]] || SE_BAD="$SE_BAD [failed at $se_p: the configuration is not as the person left it: $(jq -c . "$SE_D/$SE_FJ")]"
    se_forge "$SE_D"; [[ "$SE_RC" -eq 0 && "$(jq -c '[.mine, .trunk]' "$SE_D/$SE_FJ")" == '[1,"main"]' ]] || SE_BAD="$SE_BAD [failed at $se_p, the run again: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-160)]"
  done
  # and one whose merge is the very bytes the add writes, which an undo would take for its own
  SE_D="$SE/undot"; se_forge_stop "$SE_D" after "$SE_FJ"; jq '.trunk = "release"' "$SE_D/$SE_FJ" > "$SE/j" && cat "$SE/j" > "$SE_D/$SE_FJ"; se_forge "$SE_D" SE_FAIL="$SE_FR"
  [[ "$SE_RC" -eq 1 && -e "$SE_D/.claude/setlist-run.json" ]] && cmp -s "$SE/j" "$SE_D/$SE_FJ" || SE_BAD="$SE_BAD [a trunk alone moved: rc $SE_RC, the configuration: $(jq -c . "$SE_D/$SE_FJ" 2>&1 | cut -c1-120)]"
  se_forge "$SE_D"; se_ends "a trunk alone moved, the run again" "$SE_D"; se_says "a trunk alone moved, the run again" 'trunk to "main" (it held "release")'
  # and a finish that is stopped after its merge has named what it set back, which the next run can no longer tell
  SE_D="$SE/undok"; se_forge_stop "$SE_D" after "$SE_FJ"; cat "$SE/j" > "$SE_D/$SE_FJ"; se_stop after "$SE_FJ" bash "$ROOT/scripts/stamp.sh" "$SE/r.f" "$SE_D"; se_says "the finish that was stopped" 'trunk to "main" (it held "release")'
  se_forge "$SE_D"; se_ends "stopped after the merge, the run again" "$SE_D"
  up_is "0293 late c: a finish that fails at the record, at the configuration or before it leaves the configuration as the person left it, and the note, and the run again ends whole" "$SE_BAD"
  # Catches: an undo that knows only the files of its own run, and leaves those of the stopped one with no note.
  SE_BAD=""; SE_D="$SE/both"; se_forge_stop "$SE_D" after "$SE_FL"; mv "$SE_D/$SE_FC" "$SE_D.gone"; se_forge "$SE_D" SE_FAIL="$SE_FC"
  [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$(us_tree "$SE/r")" ]] || SE_BAD="$SE_BAD [rc $SE_RC, left: $(diff <(us_tree "$SE/r") <(us_tree "$SE_D") | grep '^[<>]' | tr '\n' ' ')]"
  se_says "the failure" "nothing of the forge check is left here"; se_forge "$SE_D"; se_ends "the run again" "$SE_D"
  up_is "0293 late f: a finish that fails takes out the files the stopped run had written as well as its own, and the add then starts again" "$SE_BAD"
  # Catches: a Next line that sends a person on over the files of a run that took this one over. The step it names is done.
  SE_BAD=""; SE_D="$SE/taken"; cp -R "$SE/r" "$SE_D"; se_do "mv '$SE_D/.claude/setlist-run.json' '$SE_D.note'"; se_forge "$SE_D" SE_FAIL="$SE_FJ" SE_DO="$SE/do.sh"
  [[ "$SE_RC" -eq 1 && -e "$SE_D/$SE_FW" ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; se_says "the failure" "another run may have taken this directory over" ", wait until any other run here has ended, stop here if the forge check stands whole, move its files aside if it does not, then run the stamp again"
  mkdir "$SE_D.aside"; for se_p in "$SE_FW" "$SE_FC" "$SE_FL"; do mv "$SE_D/$se_p" "$SE_D.aside/"; done
  se_forge "$SE_D"; [[ "$SE_RC" -eq 0 && -e "$SE_D/$SE_FR" && ! -e "$SE_D/.claude/setlist-run.json" ]] || SE_BAD="$SE_BAD [the run again: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-160)]"
  # and under the note of another run, which was stopped with keys of the person in the configuration: that file is not named
  SE_D="$SE/taken2"; se_forge_stop "$SE_D" before "$SE_FL"; echo '{"mine": 1}' > "$SE_D/$SE_FJ"; se_do "jq '.pid = 1' '$SE_D/.claude/setlist-run.json' > '$SE_D.note' && cat '$SE_D.note' > '$SE_D/.claude/setlist-run.json'"
  se_forge "$SE_D" SE_FAIL="$SE_FR" SE_DO="$SE/do.sh"; se_says "under another note" "another run may have taken this directory over" ", move its files other than $SE_FJ aside if it does not, then"
  mkdir "$SE_D.aside"; for se_p in "$SE_FW" "$SE_FC" "$SE_FL"; do mv "$SE_D/$se_p" "$SE_D.aside/"; done; jq '.pid = 99999999 | .host = ""' "$SE_D.note" > "$SE_D/.claude/setlist-run.json"
  se_forge "$SE_D"; [[ "$SE_RC" -eq 0 && "$(jq -c '[.mine, .trunk]' "$SE_D/$SE_FJ")" == '[1,"main"]' && -e "$SE_D/$SE_FR" ]] || SE_BAD="$SE_BAD [under another note, the run again: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-160)]"
  up_is "0293 late g: an add that fails after another run took its note over leaves the files, says when to stop, and its other step ends the run" "$SE_BAD"
  # Catches: a Next line that keeps quiet about a file the undo could not take out. A user whom no mode holds cannot make that state.
  SE_BAD=""; SE_D="$SE/held"; mkdir "$SE/ro" && chmod 555 "$SE/ro"
  if ( : > "$SE/ro/x" ) 2>/dev/null; then skip "0293 late h: chmod does not restrict this process here (uid $(id -u)), so no file can be held"
  else
    cp -R "$SE/r" "$SE_D"; se_do "chmod 555 '$SE_D/.github/workflows'"; se_forge "$SE_D" SE_FAIL="$SE_FJ" SE_DO="$SE/do.sh"; chmod 755 "$SE_D/.github/workflows"
    [[ "$SE_RC" -eq 1 && -e "$SE_D/$SE_FW" ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; se_says "the failure" "Next: check" ", delete $SE_FW, then run the stamp again"
    mv "$SE_D/$SE_FW" "$SE_D.gone"; se_forge "$SE_D"; [[ "$SE_RC" -eq 0 && -e "$SE_D/$SE_FR" && ! -e "$SE_D/.claude/setlist-run.json" ]] || SE_BAD="$SE_BAD [the run again: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-160)]"
    up_is "0293 late h: the Next line of an add that fails names a file the undo could not take out, and that step ends the run" "$SE_BAD"
  fi
  # Catches: an add that fails at the record with nothing changed by anybody, and leaves something of its own.
  SE_BAD=""; SE_D="$SE/clean"; cp -R "$SE/r" "$SE_D"; SE_T="$(us_tree "$SE_D")"; se_forge "$SE_D" SE_FAIL="$SE_FR"; [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$SE_T" ]] || SE_BAD="$SE_BAD [rc $SE_RC, left: $(diff <(printf '%s\n' "$SE_T") <(us_tree "$SE_D") | grep '^>' | tr '\n' ' ')]"
  se_says "the failure" "nothing of the forge check is left here"; se_forge "$SE_D"; se_ends "the run again" "$SE_D"
  up_is "0293 late d: an add that fails at its last rename takes out all it wrote, the configuration too, and the same command then ends as a lone run" "$SE_BAD"
  # Catches: a file that stands as this run writes it, written again.
  SE_BAD=""; SE_D="$SE/same"; se_forge_stop "$SE_D" after "$SE_FL"; SE_T="$(ls -i "$SE_D/$SE_FW" "$SE_D/$SE_FC" "$SE_D/$SE_FL")"; se_forge "$SE_D"; se_ends "the finish" "$SE_D"; [[ "$(ls -i "$SE_D/$SE_FW" "$SE_D/$SE_FC" "$SE_D/$SE_FL")" == "$SE_T" ]] || SE_BAD="$SE_BAD [a file was replaced]"
  up_is "0293 late e: a finish leaves in place each file that already holds what it writes" "$SE_BAD"
else bad "0293 late: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-late-0293

# >>> SHARD-BEGIN stopped-edit-chain-0293 tier=push cost=77
if shard_region stopped-edit-chain-0293; then
if se_fixture "$WORK/stopped-edit-chain-0293" && cp -R "$SE/r" "$SE/h" && se_husky "$SE/h" && se_run bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE/r" && [[ "$SE_RC" -eq 0 ]] && up_commit "$SE/r" stamp && se_husky "$SE/r"; then
  # Catches: the pass-through of a chain written over a hook of the person, and recorded; by the stamp and by the upgrade.
  # The person's file is not executable, since git runs one that is and the run then stops before it reads the note. It
  # has no first line that names a shell, which Git Bash reads as executable whatever its mode is.
  SE_H=.githooks/commit-msg
  for se_c in "stamp before" "stamp after" "stamp late" "upgrade before" "upgrade after" "upgrade late"; do
    read -r se_w se_t <<< "$se_c"; SE_BAD=""; SE_D="$SE/$se_w-$se_t"
    if [[ "$se_w" == stamp ]]; then cp -R "$SE/h" "$SE_D"; set -- bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; else cp -R "$SE/r" "$SE_D"; set -- bash "$ROOT/scripts/refresh-instance.sh" --apply "$SE_D"; fi
    echo 'echo mine' > "$SE/mine"
    if [[ "$se_t" == late ]]; then printf 'cat %q > %q\n' "$SE/mine" "$SE_D/$SE_H" > "$SE/do.sh"; se_run SE_LATE=/setlist-chain-passthrough SE_DO="$SE/do.sh" "$@"
    else
      se_stop "$se_t" "$SE_H" "$@"; jq -e --arg p "$SE_H" '.absent | index($p) != null' "$SE_D/.claude/setlist-run.json" >/dev/null 2>&1 || SE_BAD="$SE_BAD [the note does not name the hook]"
      [[ "$se_t" == before ]] || chmod -x "$SE_D/$SE_H"; cat "$SE/mine" > "$SE_D/$SE_H"
      # the finish is stopped as well: its note no longer counts the hook among what this run writes
      if [[ "$se_t" == before ]]; then
        se_stop before "/$SE_FJ" "$@"; jq -e --arg p "$SE_H" '.claim == false and (.absent | index($p) == null)' "$SE_D/.claude/setlist-run.json" >/dev/null 2>&1 || SE_BAD="$SE_BAD [the note of the finish claims the hook]"
      fi
      se_run "$@"
    fi
    [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [rc $SE_RC $(grep -m1 'ST-' <<< "$SE_OUT" | cut -c1-160)]"
    cmp -s "$SE/mine" "$SE_D/$SE_H" || SE_BAD="$SE_BAD [the hook of the person was written over]"; se_says "the run" "$SE_H already exists and is not the chain pass-through; it was left as is"
    ! se_rec "$SE_D" "$SE_H" || SE_BAD="$SE_BAD [the record names it]"; se_rec "$SE_D" .githooks/pre-commit || SE_BAD="$SE_BAD [the record names no hook at all]"
    se_run bash "$ROOT/scripts/unstamp.sh" --yes "$SE_D"; cmp -s "$SE/mine" "$SE_D/$SE_H" && [[ ! -e "$SE_D/.githooks/pre-commit" ]] || SE_BAD="$SE_BAD [a remove took it, or took nothing: rc $SE_RC]"
    case "$se_t" in before) se_t="made after the stop" ;; after) se_t="changed after the stop" ;; *) se_t="made while it ran" ;; esac
    up_is "0293 chain $se_w: a hook at the name of a pass-through, $se_t, is left as it is and named, is not in the record, and a remove leaves it" "$SE_BAD"
  done
  # Catches: an empty file that keeps a directory, given text by the person, recorded and then deleted by a remove.
  SE_BAD=""; SE_D="$SE/keep"; cp -R "$SE/h" "$SE_D"; se_stop before "/$SE_FR" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; echo 'notes of the person' > "$SE_D/steering/.gitkeep"
  se_run bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; ! se_rec "$SE_D" steering/.gitkeep || SE_BAD="$SE_BAD [the record names it]"; se_rec "$SE_D" journal/.gitkeep || SE_BAD="$SE_BAD [the record lost the empty one beside it]"
  se_run bash "$ROOT/scripts/unstamp.sh" --yes "$SE_D"; [[ "$(cat "$SE_D/steering/.gitkeep" 2>/dev/null)" == 'notes of the person' && ! -e "$SE_D/.githooks/pre-commit" ]] || SE_BAD="$SE_BAD [a remove took it, or took nothing: rc $SE_RC]"
  up_is "0293 keep: text put into steering/.gitkeep after the stop is not recorded as written by the stamp, and a remove leaves it" "$SE_BAD"
  # Catches: a sentence that says the stopped run wrote a file the person may have made.
  SE_BAD=""; SE_D="$SE/doc"; cp -R "$SE/h" "$SE_D"; se_stop before "/ROADMAP.md" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; echo mine > "$SE_D/ROADMAP.md"
  se_run bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; [[ "$SE_RC" -eq 1 && "$(cat "$SE_D/ROADMAP.md")" == mine ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; se_says "the refusal" "[ST-RUN-STOPPED] refusing to finish the stopped stamp. These hold other bytes than this run writes there: ROADMAP.md."
  up_is "0293 document: a document the person made after the stop is kept, and the refusal does not say that the stopped run wrote it" "$SE_BAD"
else bad "0293 chain: the fixture" "could not be built"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-chain-0293

se_gbin() { # se_gbin <dir>: a git that does what it is asked, and with SE_GSTOP ends the whole group after the command that ends in that text
  printf '#!/bin/bash\n%q "$@" || exit\nif [ -n "${SE_GSTOP:-}" ]; then case "$*" in *"$SE_GSTOP") kill -KILL -- "-$(cat "$SE_PG")"; exit 1 ;; esac; fi\n' "$(command -v git)" > "$1/git" && chmod +x "$1/git"
}
se_full() { se_run "${@:2}" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$1"; } # se_full <dir> [VAR=value...]: the full stamp
se_armed() { cp -R "$SE/h" "$1"; se_stop after /none env SE_GSTOP='core.hooksPath .githooks' "${@:2}" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$1"; } # se_armed <dir> [VAR=value...]: stopped once git runs .githooks
se_chained() { # se_chained <label> <dir> [<value>]: the key is there, .husky or the value, and the hook of the other tool runs through the pass-through
  [[ "$(jq -r .hooks_chain "$2/$SE_FJ" 2>/dev/null)" == "${3:-.husky}" ]] || SE_BAD="$SE_BAD [$1: hooks_chain is $(jq -c .hooks_chain "$2/$SE_FJ" 2>&1)]"
  : > "$SE/ran"; echo m > "$SE/msg"; ( cd "$2" && SE_RAN="$SE/ran" up_env HOME="$SE/home" bash .githooks/commit-msg "$SE/msg" ) >/dev/null 2>&1; [[ -s "$SE/ran" ]] || SE_BAD="$SE_BAD [$1: the hook of the other tool does not run]"
}
se_aside() { local p d="$1"; shift; mkdir -p "$d.aside"; for p in "$@"; do mv "$d/$p" "$d.aside/$(tr / _ <<< "$p")"; done; } # se_aside <dir> <path>...
se_layers() { # se_layers <dir>: the fixture, a project with a layer of another tool (h), and its lone full stamp (full, SE_W)
  se_fixture "$1" && se_gbin "$SE_B" && cp -R "$SE/r" "$SE/h" && se_husky "$SE/h" \
    && printf '#!/bin/sh\necho ran >> "${SE_RAN:-/dev/null}"\n' > "$SE/h/.husky/commit-msg" && up_commit "$SE/h" ran \
    && cp -R "$SE/h" "$SE/full" && se_full "$SE/full" && [[ "$SE_RC" -eq 0 ]] && SE_W="$(sr_snap "$SE/full")"
}

# >>> SHARD-BEGIN stopped-edit-stamp-0293 tier=push cost=70
if shard_region stopped-edit-stamp-0293; then
if se_layers "$WORK/stopped-edit-stamp-0293"; then
  # Catches: a refusal after the first writes, which left a configuration with no chain key for the run after it to finish.
  SE_BAD=""; se_chained "the lone run" "$SE/full"; SE_D="$SE/three"; se_armed "$SE_D"; echo '# mine' >> "$SE_D/setlist-changelog.md"; SE_T="$(us_tree "$SE_D")"
  se_full "$SE_D"; se_refused "the second run" "$SE_D" "$SE_T"; se_aside "$SE_D" setlist-changelog.md; se_full "$SE_D"; se_ends "the third run" "$SE_D"; se_chained "the third run" "$SE_D"
  up_is "0293 stamp a: stopped once armed, refused for a changed file and run a third time, a stamp ends as a lone run, and the hook of the other tool still runs" "$SE_BAD"
  # Catches: the same key lost where the second run is stopped just after it put the configuration down.
  SE_BAD=""; SE_D="$SE/kill"; se_armed "$SE_D"; se_stop after "/$SE_FJ" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; se_full "$SE_D"; se_ends "the third run" "$SE_D"; se_chained "the third run" "$SE_D"
  up_is "0293 stamp b: stopped once armed, and stopped again just after its configuration, a stamp ends as a lone run with the chain" "$SE_BAD"
  # Catches: a refusal that names one file of several, or that has written before it.
  SE_BAD=""; SE_D="$SE/names"; cp -R "$SE/h" "$SE_D"; se_stop before "/$SE_FR" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"
  echo '# mine' | tee -a "$SE_D/ROADMAP.md" "$SE_D/setlist.md" >> "$SE_D/specs/TEMPLATE.md"; SE_T="$(us_tree "$SE_D")"; mkdir -p "$SE/tmp"
  se_full "$SE_D" TMPDIR="$SE/tmp"; se_refused "the run again" "$SE_D" "$SE_T"; se_says "the refusal" "These hold other bytes than this run writes there: ROADMAP.md specs/TEMPLATE.md setlist.md." "Next: move ROADMAP.md specs/TEMPLATE.md setlist.md aside, then run the stamp again"
  [[ -z "$(ls -A "$SE/tmp")" ]] || SE_BAD="$SE_BAD [left in the temporary directory: $(find "$SE/tmp" -mindepth 1 | tr '\n' ' ')]"
  se_aside "$SE_D" ROADMAP.md specs/TEMPLATE.md setlist.md; se_full "$SE_D"; se_ends "after the step it names" "$SE_D"
  up_is "0293 stamp c: three changed files are named in one refusal with every file as it was, and moved aside the stamp ends as a lone run" "$SE_BAD"
  # Catches: a configuration of the person written over, and one moved aside that takes the chain with it.
  SE_BAD=""
  for se_c in "stop armed" "stop early"; do
    SE_D="$SE/${se_c// /-}"; if [[ "$se_c" == "stop armed" ]]; then se_armed "$SE_D"; else cp -R "$SE/h" "$SE_D"; se_stop before "/$SE_FR" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; fi
    jq '.mine = 1' "$SE_D/$SE_FJ" > "$SE/j" && cat "$SE/j" > "$SE_D/$SE_FJ"; SE_T="$(us_tree "$SE_D")"; se_full "$SE_D"; se_refused "$se_c" "$SE_D" "$SE_T"; se_says "$se_c" "writes there: $SE_FJ. They" "Next: move $SE_FJ aside"
    se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D"; se_ends "$se_c, moved aside" "$SE_D"; se_chained "$se_c, moved aside" "$SE_D"
  done
  up_is "0293 stamp d: a configuration with a key of the person is refused by a full stamp, and moved aside the stamp ends as a lone run with the chain" "$SE_BAD"
  # Catches: a layer the owner had displaced on purpose, chained again because its place is still recorded.
  SE_BAD=""; SE_D="$SE/adopt"; se_armed "$SE_D" SETLIST_ADOPT_HOOKSPATH=1; se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D" SETLIST_ADOPT_HOOKSPATH=1
  [[ "$SE_RC" -eq 0 && "$(jq -c .hooks_chain "$SE_D/$SE_FJ")" == null ]] || SE_BAD="$SE_BAD [rc $SE_RC, hooks_chain $(jq -c .hooks_chain "$SE_D/$SE_FJ" 2>&1)]"
  up_is "0293 stamp e: a layer displaced by the word of the owner is not chained by the run that finishes the stamp" "$SE_BAD"
  # Catches: a hook layer that stood in the directory of git itself, which no setting named.
  SE_BAD=""; SE_D="$SE/default"; cp -R "$SE/r" "$SE_D"; cp "$SE/h/.husky/commit-msg" "$SE_D/.git/hooks/commit-msg"; chmod +x "$SE_D/.git/hooks/commit-msg"
  cp -R "$SE_D" "$SE_D-2"; se_stop after /none env SE_GSTOP='core.hooksPath .githooks' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D-2"; se_full "$SE_D-2"; se_says "nothing edited" 'ran from ".git/hooks"'
  [[ "$SE_RC" -eq 0 && "$(jq -r .hooks_chain "$SE_D-2/$SE_FJ")" == '$GIT_DIR/hooks' ]] || SE_BAD="$SE_BAD [nothing edited: rc $SE_RC, hooks_chain $(jq -c .hooks_chain "$SE_D-2/$SE_FJ" 2>&1)]"
  se_stop after /none env SE_GSTOP='core.hooksPath .githooks' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; cp "$SE_D/$SE_FJ" "$SE/j"; se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D"
  [[ "$SE_RC" -eq 0 ]] && cmp -s "$SE/j" "$SE_D/$SE_FJ" && [[ "$(jq -r .hooks_chain "$SE/j")" == '$GIT_DIR/hooks' ]] || SE_BAD="$SE_BAD [rc $SE_RC, hooks_chain $(jq -c .hooks_chain "$SE_D/$SE_FJ" 2>&1)]"
  up_is "0293 stamp f: the hooks of .git/hooks are chained again by the run that finishes a stamp, with nothing edited and with the configuration moved aside" "$SE_BAD"
  # Catches: a cause that accuses the person where the branch the project merges onto is what changed.
  SE_BAD=""; SE_D="$SE/trunk"; sr_answers "$SE/r.t" retrofit; cp -R "$SE/h" "$SE_D"; se_stop before "/$SE_FR" bash "$ROOT/scripts/stamp.sh" "$SE/r.t" "$SE_D"; git -C "$SE_D" branch -m other; SE_T="$(us_tree "$SE_D")"
  se_run bash "$ROOT/scripts/stamp.sh" "$SE/r.t" "$SE_D"; se_refused "another trunk" "$SE_D" "$SE_T"; se_says "another trunk" "$SE_FJ" "They were written or changed since the stopped run, or the trunk or the directories it reads were."
  up_is "0293 stamp g: a trunk that is another one now is refused with nothing written, and the cause named covers it" "$SE_BAD"
  # Catches: a record a stopped run wrote on its way out, which has the remove take a file that was changed after it.
  SE_BAD=""; SE_D="$SE/term"; cp -R "$SE/h" "$SE_D"
  printf 'kill -TERM -- "-$(cat %q)"; sleep 1\n' "$SE/pg" > "$SE/do.sh"; se_stop before /none env SE_LATE=/setlist-operations.md SE_DO="$SE/do.sh" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; [[ "$SE_RC" -eq 143 ]] && SE_BAD="" || SE_BAD="[the stop by TERM: rc $SE_RC]"
  se_rec "$SE_D" .githooks/commit-msg && se_rec "$SE_D" ROADMAP.md || SE_BAD="$SE_BAD [the record of the stopped run names neither]"
  chmod -x "$SE_D/.githooks/commit-msg"; echo 'echo mine' > "$SE_D/.githooks/commit-msg"; echo '# mine' >> "$SE_D/ROADMAP.md"; SE_T="$(us_tree "$SE_D")"; se_full "$SE_D"; se_refused "after the TERM" "$SE_D" "$SE_T"; se_says "after the TERM" "writes there: ROADMAP.md. They"
  se_aside "$SE_D" ROADMAP.md; se_full "$SE_D"; [[ "$SE_RC" -eq 0 && "$(cat "$SE_D/.githooks/commit-msg")" == 'echo mine' ]] || SE_BAD="$SE_BAD [the finish: rc $SE_RC, or the hook of the person is gone]"
  se_run bash "$ROOT/scripts/unstamp.sh" --yes "$SE_D"; [[ "$(cat "$SE_D/.githooks/commit-msg" 2>/dev/null)" == 'echo mine' && ! -e "$SE_D/ROADMAP.md" ]] || SE_BAD="$SE_BAD [the remove took the hook of the person, or left the document: rc $SE_RC]"
  up_is "0293 stamp h: after a stop by TERM, whose record names a hook the person then changed, the finish and the remove both leave that hook" "$SE_BAD"
  # Catches: the last reading before a rename dropped, since the first one had passed.
  SE_BAD=""; SE_D="$SE/while"; cp -R "$SE/h" "$SE_D"; se_stop before "/$SE_FR" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; printf 'echo "# mine" >> %q\n' "$SE_D/setlist.md" > "$SE/do.sh"
  se_full "$SE_D" SE_LATE=/setlist.md.stamp. SE_DO="$SE/do.sh"; [[ "$SE_RC" -eq 1 && "$(tail -n 1 "$SE_D/setlist.md")" == '# mine' ]] || SE_BAD="$SE_BAD [rc $SE_RC, or the line of the person is gone]"; se_says "the stop" "[ST-RUN-STOPPED] setlist.md was written or changed while this ran" "Next: move setlist.md aside, then run the stamp again"
  se_aside "$SE_D" setlist.md; se_full "$SE_D"; se_ends "after the step it names" "$SE_D"; se_chained "after the step it names" "$SE_D"
  up_is "0293 stamp i: a file saved while the finish was writing is kept and named, and moved aside the stamp ends as a lone run" "$SE_BAD"
else bad "0293 stamp: the fixture" "could not be built: rc $SE_RC $(head -n 2 <<< "$SE_OUT" | tr '\n' ' ' | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-stamp-0293

# >>> SHARD-BEGIN stopped-edit-layer-0293 tier=push cost=42
if shard_region stopped-edit-layer-0293; then
if se_layers "$WORK/stopped-edit-layer-0293"; then
  # Catches: a link, or a file that cannot be read, taken for one this run wrote and replaced. The forge add first.
  SE_BAD=""; SE_W="$(sr_snap "$SE/lone")"; SE_D="$SE/link"; se_forge_stop "$SE_D" after "$SE_FC"; cp "$SE_D/$SE_FC" "$SE/mine"; se_aside "$SE_D" "$SE_FC"; ln -s "$SE/mine" "$SE_D/$SE_FC"; SE_T="$(us_tree "$SE_D")"
  se_forge "$SE_D"; [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$SE_T" && "$SE_OUT" == *"$SE_FC"*"Next: "* ]] || SE_BAD="$SE_BAD [a link: rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-200)]"
  mv "$SE_D/$SE_FC" "$SE_D.link"; se_forge "$SE_D"; se_ends "the link moved aside" "$SE_D"
  up_is "0293 stamp j: a link at a path of the forge add is refused by name with nothing written, and moved aside the add ends as a lone run" "$SE_BAD"
  SE_BAD=""; : > "$SE/shut"; chmod 000 "$SE/shut"
  if ( cat "$SE/shut" ) >/dev/null 2>&1; then skip "0293 stamp k: chmod does not restrict this process here (uid $(id -u)), so every file can be read"
  else
    for se_p in "$SE_FC" "$SE_FJ"; do
      SE_D="$SE/shut-${se_p##*/}"; se_forge_stop "$SE_D" after "$SE_FJ"; chmod 000 "$SE_D/$se_p"; se_t="$(ls -l "$SE_D/$se_p")"; se_forge "$SE_D"
      [[ "$SE_RC" -eq 1 && "$(ls -l "$SE_D/$se_p")" == "$se_t" && ! -e "$SE_D/$SE_FR" ]] || SE_BAD="$SE_BAD [$se_p: rc $SE_RC, or it was replaced]"; se_says "$se_p" "$se_p" "Nothing has been written."
      chmod 644 "$SE_D/$se_p"; se_forge "$SE_D"; se_ends "$se_p, readable again" "$SE_D"
    done
    up_is "0293 stamp k: a file of the forge add, or its configuration, that cannot be read is refused by name and left, and readable again the add ends as a lone run" "$SE_BAD"
  fi
  # Catches: the mode of a configuration changed by the merge, one that is read-only, and a sentence that says all of it was kept.
  SE_BAD=""
  for se_p in 664 444; do
    SE_D="$SE/mode-$se_p"; se_forge_stop "$SE_D" after "$SE_FJ"; printf '{"mine": 1}' > "$SE_D/$SE_FJ"; chmod "$se_p" "$SE_D/$SE_FJ"; se_t="$(ls -l "$SE_D/$SE_FJ" | cut -c1-10)"
    se_run bash -c 'umask 022; exec "$@"' x bash "$ROOT/scripts/stamp.sh" "$SE/r.f" "$SE_D"
    [[ "$SE_RC" -eq 0 && "$(ls -l "$SE_D/$SE_FJ" | cut -c1-10)" == "$se_t" ]] || SE_BAD="$SE_BAD [rc $SE_RC, the mode was $se_t and is $(ls -l "$SE_D/$SE_FJ" | cut -c1-10)]"; se_says "the finish" "and keeps your other keys and values."
  done
  up_is "0293 stamp l: a configuration merged by the forge add keeps its mode, a read-only one too, and the line says what is kept" "$SE_BAD"
  # Catches: a recorded layer whose place this script could not find again, dropped with nothing said.
  mkdir -p "$SE/home/hooks" && cp "$SE/h/.husky/commit-msg" "$SE/home/hooks/commit-msg"
  SE_BAD=""; SE_D="$SE/tilde"; se_t='~'; cp -R "$SE/r" "$SE_D"; git -C "$SE_D" config core.hooksPath "$se_t/hooks"
  se_stop after /none env HOME="$SE/home" SE_GSTOP='core.hooksPath .githooks' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; se_full "$SE_D" HOME="$SE/home"; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; se_chained "a tilde" "$SE_D" "$se_t/hooks"
  up_is "0293 stamp m: a layer named with a tilde is chained again by the run that finishes the stamp" "$SE_BAD"
  SE_BAD=""; SE_D="$SE/gone"; se_armed "$SE_D-2"; mv "$SE_D-2/.husky" "$SE_D-2.husky"; se_armed "$SE_D"; mv "$SE_D/.husky" "$SE_D.husky"; SE_T="$(us_tree "$SE_D")"; se_full "$SE_D"
  [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$SE_T" ]] || SE_BAD="$SE_BAD [the layer gone: rc $SE_RC, or something moved]"; se_says "the layer gone" '[ST-RUN-STOPPED]' 'it chained the hook layer at ".husky"' 'Next: put ".husky" back and run the stamp again.'
  mv "$SE_D.husky" "$SE_D/.husky"; se_full "$SE_D"; SE_W2="$SE_W"; SE_W="$(sr_snap "$SE/full")"; se_ends "the layer back" "$SE_D"; SE_W="$SE_W2"; se_chained "the layer back" "$SE_D"
  se_full "$SE_D-2" SETLIST_ADOPT_HOOKSPATH=1; [[ "$SE_RC" -eq 0 && "$(jq -c .hooks_chain "$SE_D-2/$SE_FJ")" == null ]] || SE_BAD="$SE_BAD [the word of the owner: rc $SE_RC, hooks_chain $(jq -c .hooks_chain "$SE_D-2/$SE_FJ" 2>&1)]"
  up_is "0293 stamp n: where the chained layer is gone the finish is refused with nothing written, and each of the two steps it names ends the stamp" "$SE_BAD"
  # Catches: the way out of another refusal, for an edited hook of this plugin, that switched the chained layer off.
  SE_BAD=""; SE_D="$SE/edited"; se_armed "$SE_D"; echo '# mine' >> "$SE_D/.githooks/pre-commit"; se_full "$SE_D"; [[ "$SE_RC" -eq 1 ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; se_says "an edited hook" '[ST-HOOKSPATH-FOREIGN]' 'SETLIST_ADOPT_HOOKSPATH=1'
  se_full "$SE_D" SETLIST_ADOPT_HOOKSPATH=1; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [the step it names: rc $SE_RC]"; se_chained "the step it names" "$SE_D"
  up_is "0293 stamp o: an edited hook of this plugin replaced by the word of the owner leaves the chained layer running" "$SE_BAD"
  # Catches: a layer a setting of the user names, read as the default directory once the configuration was moved aside.
  SE_BAD=""; SE_D="$SE/global"; cp -R "$SE/r" "$SE_D"; HOME="$SE/home" git config --global core.hooksPath "$SE/home/hooks"
  se_stop after /none env HOME="$SE/home" SE_GSTOP='core.hooksPath .githooks' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D" HOME="$SE/home"; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [rc $SE_RC]"; se_chained "a setting of the user" "$SE_D" "$SE/home/hooks"
  HOME="$SE/home" git config --global --unset core.hooksPath
  up_is "0293 stamp p: a layer named by a setting of the user is chained again where the configuration was moved aside" "$SE_BAD"
  # Catches: a comparison that cannot write its own copy a second time, where the files of the plugin are read-only. The project has
  # a CLAUDE.md of its own, so the first file compared is a plain copy and not one built here.
  SE_BAD=""; SE_D="$SE/ro"; mkdir "$SE/plugin"; cp -R "$ROOT/.claude-plugin" "$ROOT/scripts" "$ROOT/templates" "$ROOT"/setlist*.md "$SE/plugin"; find "$SE/plugin" -type f -exec chmod a-w {} +
  cp -R "$SE/h" "$SE_D"; echo '# mine' > "$SE_D/CLAUDE.md"; se_stop before "/$SE_FR" bash "$SE/plugin/scripts/stamp.sh" "$SE/r.a" "$SE_D"; se_run bash "$SE/plugin/scripts/stamp.sh" "$SE/r.a" "$SE_D"; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [rc $SE_RC $(head -n 1 <<< "$SE_OUT" | cut -c1-200)]"
  up_is "0293 stamp q: a stamp from a plugin whose files are read-only is finished as well" "$SE_BAD"
else bad "0293 stamp: the fixture" "could not be built: rc $SE_RC $(head -n 2 <<< "$SE_OUT" | tr '\n' ' ' | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-layer-0293

# >>> SHARD-BEGIN stopped-edit-key-0293 tier=push cost=60
if shard_region stopped-edit-key-0293; then
if se_layers "$WORK/stopped-edit-key-0293"; then
  # Catches: the chain dropped where SETLIST_ADOPT_HOOKSPATH=1 and a configuration moved aside meet, each named by a refusal of its own.
  SE_BAD=""; SE_D="$SE/both"; se_armed "$SE_D"; echo '# mine' >> "$SE_D/.githooks/pre-commit"; jq '.mine = 1' "$SE_D/$SE_FJ" > "$SE/j" && cat "$SE/j" > "$SE_D/$SE_FJ"; se_full "$SE_D"; se_says "both edited" 'SETLIST_ADOPT_HOOKSPATH=1'
  se_full "$SE_D" SETLIST_ADOPT_HOOKSPATH=1; [[ "$SE_RC" -eq 1 ]] || SE_BAD="$SE_BAD [the configuration: rc $SE_RC]"; se_says "the configuration" "$SE_FJ" 'aside'; se_aside "$SE_D" "$SE_FJ"
  se_full "$SE_D" SETLIST_ADOPT_HOOKSPATH=1; [[ "$SE_RC" -eq 0 ]] || SE_BAD="$SE_BAD [the end: rc $SE_RC]"; se_chained "the end" "$SE_D"
  [[ -z "$(git -C "$SE_D" config --local --get setlist-stamp.hooksChain)" ]] || SE_BAD="$SE_BAD [the note of the chain is still in the settings of the clone]"
  up_is "0293 stamp r: an edited hook and an edited configuration, each refusal followed as it says, leave the chained layer running" "$SE_BAD"
  # Catches: a chained layer that is gone read as none, where the configuration was moved aside; and no layer read as one.
  SE_BAD=""; SE_D="$SE/gone-aside"; se_armed "$SE_D"; se_aside "$SE_D" "$SE_FJ"; mv "$SE_D/.husky" "$SE_D.husky"; SE_T="$(us_tree "$SE_D")"; se_full "$SE_D"
  [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$SE_T" ]] || SE_BAD="$SE_BAD [the layer gone: rc $SE_RC, or something moved]"; se_says "the layer gone" '[ST-RUN-STOPPED]' 'it chained the hook layer at ".husky"'
  mv "$SE_D.husky" "$SE_D/.husky"; se_full "$SE_D"; se_chained "the layer back" "$SE_D"
  SE_D="$SE/none"; cp -R "$SE/r" "$SE_D"; se_stop after /none env SE_GSTOP='core.hooksPath .githooks' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D"
  [[ "$SE_RC" -eq 0 && "$(jq -c .hooks_chain "$SE_D/$SE_FJ")" == null ]] || SE_BAD="$SE_BAD [no other layer: rc $SE_RC, hooks_chain $(jq -c .hooks_chain "$SE_D/$SE_FJ" 2>&1)]"
  up_is "0293 stamp s: with the configuration moved aside, a chained layer that is gone is refused as well, and a project that had none gets no chain" "$SE_BAD"
  # Catches: the key of the chained layer taken by a stamp of another worktree, hidden by an edit, or kept against the owner.
  SE_BAD=""; SE_D="$SE/wt"; se_armed "$SE_D"; git -C "$SE_D" worktree add -q "$SE/wt-2" -b other >/dev/null 2>&1; se_full "$SE/wt-2"; [[ "$SE_RC" -eq 4 ]] || SE_BAD="$SE_BAD [the linked worktree: rc $SE_RC]"
  se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D"; se_chained "after a stamp of a linked worktree" "$SE_D"
  SE_D="$SE/no-key"; se_armed "$SE_D"; jq 'del(.hooks_chain)' "$SE_D/$SE_FJ" > "$SE/j" && cat "$SE/j" > "$SE_D/$SE_FJ"; se_full "$SE_D"; se_chained "hooks_chain deleted by hand" "$SE_D"
  SE_D="$SE/late-word"; cp -R "$SE/h" "$SE_D"; se_stop after /none env SE_GSTOP='setlist-stamp.hooksChain .husky' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"
  se_stop after /none env SETLIST_ADOPT_HOOKSPATH=1 SE_GSTOP='core.hooksPath .githooks' bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; se_aside "$SE_D" "$SE_FJ"; se_full "$SE_D"
  [[ "$SE_RC" -eq 0 && "$(jq -c .hooks_chain "$SE_D/$SE_FJ")" == null ]] || SE_BAD="$SE_BAD [displaced later by the owner: rc $SE_RC, hooks_chain $(jq -c .hooks_chain "$SE_D/$SE_FJ" 2>&1)]"
  up_is "0293 stamp t: the chained layer is known after a stamp of a linked worktree and after hooks_chain was deleted, and is gone where the owner displaced it later" "$SE_BAD"
  # Catches: a key an earlier stamp left, read by the finish of a later one that chained nothing. The way out of the first is
  # to take out what it wrote and its note; the other tool is gone in one project and still there in the other.
  SE_BAD=""; SE_W2="$SE_W"
  for se_c in gone there; do
    for SE_D in "$SE/left-$se_c-lone" "$SE/left-$se_c"; do
      se_armed "$SE_D"; [[ "$(git -C "$SE_D" config --local --get setlist-stamp.hooksChain)" == .husky ]] || SE_BAD="$SE_BAD [$se_c: the first stamp left no key]"
      git -C "$SE_D" stash -q -u >/dev/null 2>&1; [[ ! -e "$SE_D/.claude" && ! -e "$SE_D/.githooks" ]] || { mkdir -p "$SE_D.out"; for se_p in .claude .githooks; do [[ ! -e "$SE_D/$se_p" ]] || mv "$SE_D/$se_p" "$SE_D.out/"; done; }
      [[ "$se_c" == there ]] || { git -C "$SE_D" rm -rq .husky && up_commit "$SE_D" "no husky"; }
    done
    se_full "$SE/left-$se_c-lone"; [[ "$SE_RC" -eq 0 && "$(jq -c .hooks_chain "$SE/left-$se_c-lone/$SE_FJ")" == null ]] || SE_BAD="$SE_BAD [$se_c, a lone run: rc $SE_RC]"; SE_W="$(sr_snap "$SE/left-$se_c-lone")"
    se_stop before "/$SE_FR" bash "$ROOT/scripts/stamp.sh" "$SE/r.a" "$SE_D"; [[ -e "$SE_D/.claude/setlist-run.json" ]] || SE_BAD="$SE_BAD [$se_c: the second stamp was not stopped]"
    se_full "$SE_D"; se_ends "the other tool $se_c" "$SE_D"; [[ "$(jq -c .hooks_chain "$SE_D/$SE_FJ")" == null ]] || SE_BAD="$SE_BAD [$se_c: hooks_chain is $(jq -c .hooks_chain "$SE_D/$SE_FJ" 2>&1)]"
  done; SE_W="$SE_W2"
  up_is "0293 stamp u: a key an earlier stamp left is not read by the finish of a later one that chained nothing, which ends as a lone run" "$SE_BAD"
  # Catches: a recorded layer whose name git cannot expand, ending the run before the refusal that names it.
  SE_BAD=""; SE_D="$SE/no-account"; se_t='~'; se_armed "$SE_D"; git -C "$SE_D" config --local setlist-stamp.hooksChain "${se_t}setlist-no-such-account/hooks"; SE_T="$(us_tree "$SE_D")"; se_full "$SE_D"
  [[ "$SE_RC" -eq 1 && "$(us_tree "$SE_D")" == "$SE_T" ]] || SE_BAD="$SE_BAD [rc $SE_RC, or something moved: $(head -n 1 <<< "$SE_OUT" | cut -c1-200)]"; se_says "the finish" '[ST-RUN-STOPPED]' 'it chained the hook layer at "?setlist-no-such-account/hooks" (characters outside a path set replaced with ?)' 'Nothing has been written.'
  up_is "0293 stamp v: a chained layer named with a tilde for an account that is not there is refused by name with nothing written" "$SE_BAD"
else bad "0293 stamp: the fixture" "could not be built: rc $SE_RC $(head -n 2 <<< "$SE_OUT" | tr '\n' ' ' | cut -c1-200)"; fi
fi; shard_region_end
# <<< SHARD-END stopped-edit-key-0293
