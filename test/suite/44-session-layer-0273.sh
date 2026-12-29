# shellcheck shell=bash
# Shard 44: the session layer says when it is off (spec 0273). Sourced by test/run-tests.sh.
#
# =============================================================================
# THREE REGIONS, ONE ROW OR CRITERION PER CASE, EACH NAMING THE BREAK IT CATCHES. The reader of "disableAllHooks"
# answers in the order the host was read to decide in (Claude Code 2.1.357); the refresh takes its verdict from that
# reader; the Stop hook records the model its payload names and the reader prints it as text. THE MACHINE'S OWN
# SETTINGS ARE NEVER READ: every run has a scratch HOME, a scratch configuration directory where one is named, and a
# managed file of its own; the refresh, which names none, runs from a copy whose reader is given one. The s36_* helpers of shard 36 and the s31_* and sh_* helpers of shards 31 and 16 are
# read here.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
s73_new() { # s73_new <dir>: a repository holding a project settings file with one hook, a scratch home, no managed file
  s36_git "$1/i" && mkdir -p "$1/i/.claude" "$1/h/.claude" && printf '{"hooks":{}}\n' > "$1/i/.claude/settings.json"
}
s73_put() { # s73_put <dir> <user|local|project|managed> <text>
  local f
  case "$2" in user) f="$1/h/.claude/settings.json" ;; local) f="$1/i/.claude/settings.local.json" ;; project) f="$1/i/.claude/settings.json" ;; managed) f="$1/managed-settings.json" ;; esac
  printf '%s\n' "$3" > "$f"
}
s73_read() { # s73_read <dir> [NAME=value...] -> S36_RC, S36_OUT: the reader under the scratch home of <dir>
  local d="$1"; shift
  S36_RC=0; S36_OUT="$(env -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$d/h" GIT_CONFIG_NOSYSTEM=1 "$@" \
    bash "$ROOT/scripts/session-hooks.sh" --managed-file "$d/managed-settings.json" "$d/i" 2>&1 </dev/null)" || S36_RC=$?
}
s73_want() { # s73_want <label> <rc> [text wanted | !text not wanted]...: adds what is wrong to F73_BAD
  local l="$1" w="$2" t; shift 2
  [[ "$S36_RC" -eq "$w" ]] || F73_BAD="$F73_BAD [$l: wanted rc $w, $(s36_why)]"
  for t in "$@"; do
    case "$t" in
      '!'*) [[ "$S36_OUT" != *"${t#!}"* ]] || F73_BAD="$F73_BAD [$l: not wanted: ${t#!}]" ;;
      *) [[ "$S36_OUT" == *"$t"* ]] || F73_BAD="$F73_BAD [$l: missing: $t; $(s36_why)]" ;;
    esac
  done
}
S73_ON='{"disableAllHooks": true}'; S73_NO='{"disableAllHooks": false}'; S73_CODE='[ST-SESSION-HOOKS-OFF]'

# >>> SHARD-BEGIN session-hooks-0273 tier=push cost=8
if shard_region session-hooks-0273; then
printf '\n== the reader names the settings file that turns the session hooks off (spec 0273) ==\n'
F73="$WORK/f73r"; mkdir -p "$F73"
# C-101, bar 1: each of the four files, alone, is named by the code; none set says so with no code.
F73_BAD=""
for F73_K in user local project managed; do
  s73_new "$F73/one-$F73_K"; s73_put "$F73/one-$F73_K" "$F73_K" "$S73_ON"; s73_read "$F73/one-$F73_K"
  case "$F73_K" in user) F73_F=/h/.claude/settings.json ;; local) F73_F=/i/.claude/settings.local.json ;; project) F73_F=/i/.claude/settings.json ;; managed) F73_F=/managed-settings.json ;; esac
  s73_want "$F73_K" 1 "$S73_CODE" "$F73_F sets \"disableAllHooks\": true"
done
s73_new "$F73/none"; s73_read "$F73/none"; s73_want none 0 "!$S73_CODE" "!settings.json"
s36_verdict "0273 C-101: a true disableAllHooks in the user, the local, the project or a managed file ends 1 with ST-SESSION-HOOKS-OFF naming that file; with none it ends 0 and names no file" "$F73_BAD"
# Bar 3: the order, as the host was read. user|local|project|managed|rc|file named (- for none)
F73_BAD=""; F73_N=0
while IFS='|' read -r F73_U F73_L F73_P F73_M F73_R F73_F; do
  F73_N=$((F73_N + 1)); F73_D="$F73/ord$F73_N"; s73_new "$F73_D"
  [[ "$F73_U" == - ]] || s73_put "$F73_D" user "{\"disableAllHooks\": $F73_U}"
  [[ "$F73_L" == - ]] || s73_put "$F73_D" local "{\"disableAllHooks\": $F73_L}"
  [[ "$F73_P" == - ]] || s73_put "$F73_D" project "{\"disableAllHooks\": $F73_P}"
  case "$F73_M" in -) ;; only) s73_put "$F73_D" managed '{"allowManagedHooksOnly": true}' ;; *) s73_put "$F73_D" managed "{\"disableAllHooks\": $F73_M}" ;; esac
  s73_read "$F73_D"
  if [[ "$F73_F" == - ]]; then s73_want "row $F73_N" "$F73_R" "!$S73_CODE"; else s73_want "row $F73_N" "$F73_R" "$S73_CODE" "$F73_F sets "; fi
done <<'S73ROWS'
true|false|-|-|0|-
true|-|false|-|1|/h/.claude/settings.json
false|-|true|-|1|/i/.claude/settings.json
-|false|true|-|0|-
false|true|-|-|1|/i/.claude/settings.local.json
true|true|true|false|0|-
-|false|-|true|1|/managed-settings.json
-|false|-|only|1|/managed-settings.json
S73ROWS
[[ "$F73_N" -eq 8 ]] || F73_BAD="$F73_BAD [$F73_N rows read, not 8]"
s73_new "$F73/uo"; s73_put "$F73/uo" user '{"allowManagedHooksOnly": true}'; s73_read "$F73/uo"; s73_want "a user allowManagedHooksOnly" 0 "!$S73_CODE"
s73_new "$F73/dr"; s73_put "$F73/dr" managed "$S73_NO"; mkdir "$F73/dr/managed-settings.d"; printf '%s\n' "$S73_ON" > "$F73/dr/managed-settings.d/20-a.json"; s73_read "$F73/dr"; s73_want "a managed drop-in after its base" 1 "managed-settings.d/20-a.json sets "
s36_verdict "0273 bar 3: the local file wins over the user's and the project's, a user true is not lifted by a project false, a managed file wins over all, its drop-ins after it" "$F73_BAD"
# Bar 3: a linked worktree and an instance below the repository's top read the top's local file, which wins over their own.
F73_BAD=""; F73_D="$F73/wt"; s73_new "$F73_D"; s36_commit "$F73_D/i" seed; git -C "$F73_D/i" worktree add -q "$F73_D/w" -b w >/dev/null 2>&1; mv "$F73_D/i" "$F73_D/main"; git -C "$F73_D/main" worktree repair "$F73_D/w" >/dev/null 2>&1; mv "$F73_D/w" "$F73_D/i"; git -C "$F73_D/main" worktree repair "$F73_D/i" >/dev/null 2>&1
if [[ -n "${OSTYPE:-}" ]] && [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then skip "0273 worktree: SKIPPED on $OSTYPE, where Claude Code keeps the local file beside the project's"
else
  printf '%s\n' "$S73_ON" > "$F73_D/main/.claude/settings.local.json"; s73_put "$F73_D" local "$S73_NO"; s73_read "$F73_D"; s73_want "main true over own false" 1 "/main/.claude/settings.local.json sets "
  printf '%s\n' "$S73_NO" > "$F73_D/main/.claude/settings.local.json"; s73_put "$F73_D" local "$S73_ON"; s73_read "$F73_D"; s73_want "main false over own true" 0 "!$S73_CODE"
  F73_D="$F73/below"; s73_new "$F73_D"; mv "$F73_D/i" "$F73_D/x"; s36_git "$F73_D/top"; rm -r "$F73_D/x/.git"; mv "$F73_D/x" "$F73_D/top/i"; ln -s "$F73_D/top/i" "$F73_D/i"; mkdir "$F73_D/top/.claude"; printf '%s\n' "$S73_ON" > "$F73_D/top/.claude/settings.local.json"
  s73_read "$F73_D"; s73_want "an instance below the top" 1 "/top/.claude/settings.local.json sets "
  s36_verdict "0273 bar 3 worktree: the local file at the main checkout's top decides over the worktree's own, and turns off an instance below the top" "$F73_BAD"
fi
# Bar 2: a file the host skips is named; the project's own skipped file means off, since the hooks are wired in it.
F73_BAD=""
for F73_T in 'user|{"disableAllHooks": "true"}|neither true nor false' 'user|{"disableAllHooks": true,,|is not JSON' 'user|[1]|is not one JSON object' 'local|{"disableAllHooks": null}|neither true nor false' 'managed|{"disableAllHooks": 1}|neither true nor false'; do
  IFS='|' read -r F73_K F73_J F73_W <<< "$F73_T"; F73_N=$((F73_N + 1)); s73_new "$F73/sk$F73_N"; s73_put "$F73/sk$F73_N" "$F73_K" "$F73_J"; s73_read "$F73/sk$F73_N"; s73_want "$F73_T" 0 "$F73_W" "!$S73_CODE"
done
for F73_J in '{"hooks":{},"disableAllHooks": "true"}' '{"hooks":{},"disableAllHooks": null}' '{"hooks":{},,}' ''; do
  F73_N=$((F73_N + 1)); s73_new "$F73/sk$F73_N"; s73_put "$F73/sk$F73_N" project "$F73_J"; s73_put "$F73/sk$F73_N" local "$S73_NO"; s73_read "$F73/sk$F73_N"; s73_want "project $F73_J" 1 "$S73_CODE" "/i/.claude/settings.json"
done
s73_new "$F73/ab"; rm "$F73/ab/i/.claude/settings.json"; s73_read "$F73/ab"; s73_want "no project file" 1 "$S73_CODE" "/i/.claude/settings.json is not there" "restore the file"
s73_new "$F73/mo"; s73_put "$F73/mo" managed '{"disableAllHooks": "x", "allowManagedHooksOnly": true}'; s73_read "$F73/mo"; s73_want "a managed file with one odd key" 1 "allowManagedHooksOnly\": true" "neither true nor false" "!skips the whole file"
s36_verdict "0273 bar 2: a file Claude Code skips (not JSON, not one object, a value neither true nor false) is named, and a project file in that state, or missing, reads as off, never as in force" "$F73_BAD"
# C1 addition 1: a file that cannot be read is named, and no file outside the ones the reader names is read.
F73_BAD=""; s73_new "$F73/un"; mkdir "$F73/un/h/.claude/settings.json"; s73_read "$F73/un"; s73_want "a directory in place of the user file" 0 "/h/.claude/settings.json could not be read" "!$S73_CODE"
s73_new "$F73/m0"; s73_put "$F73/m0" user "$S73_ON"; chmod 000 "$F73/m0/h/.claude/settings.json"
if ! [[ -r "$F73/m0/h/.claude/settings.json" ]]; then s73_read "$F73/m0"; s73_want "a user file of mode 000" 0 "/h/.claude/settings.json could not be read"; fi
chmod 600 "$F73/m0/h/.claude/settings.json"
F73_D="$F73/de"; s73_new "$F73_D"; s73_put "$F73_D" user "$S73_ON"; mkdir "$F73_D/cfg"
for F73_F in cfg/settings.local.json h/.claude/settings.local.json h/settings.json .claude.json i/settings.json i/.claude/settings.json.bak; do printf '%s\n' "$S73_ON" > "$F73_D/$F73_F"; done
s73_read "$F73_D" CLAUDE_CONFIG_DIR="$F73_D/cfg"; s73_want "decoys, and the home file under a named configuration directory" 0 "!$S73_CODE" "!/h/"
printf '%s\n' "$S73_ON" > "$F73_D/cfg/settings.json"; rm "$F73_D/h/.claude/settings.json"; s73_read "$F73_D" CLAUDE_CONFIG_DIR="$F73_D/cfg"; s73_want "the named configuration directory" 1 "/cfg/settings.json sets "
s36_verdict "0273 reads only what it names: an unreadable user file is said; with CLAUDE_CONFIG_DIR set that directory's file is read and the home's is not; a true in any other file changes nothing" "$F73_BAD"
# C1 addition 2: no value of another key is printed, and a crafted path or value reaches the terminal bounded.
F73_BAD=""; F73_D="$F73/pr"$'\e[2J\nNext: FORGED'; s73_new "$F73_D"; s73_put "$F73_D" user '{"disableAllHooks": true, "apiKeyHelper": "SECRET-0273"}'; s73_put "$F73_D" managed $'{"disableAllHooks": "VALUE-0273\u001b"}'
s73_read "$F73_D"; s73_want "crafted" 1 "$S73_CODE" "!SECRET-0273" "!VALUE-0273" $'!\e'
[[ "$(grep -c '^Next: ' <<< "$S36_OUT")" -eq 1 ]] || F73_BAD="$F73_BAD [a forged Next line: $(s36_why)]"
s36_verdict "0273 prints through the one printer: no value of any key, no raw control byte and no forged line from a path" "$F73_BAD"
# No jq, or one that fails: said by the existing code, never as in force.
F73_BAD=""; s73_new "$F73/jq"; mkdir "$F73/jq/bin"; printf '#!/bin/sh\nexit 5\n' > "$F73/jq/bin/jq"; chmod +x "$F73/jq/bin/jq"; s73_put "$F73/jq" user "$S73_ON"
s73_read "$F73/jq" PATH="$F73/jq/bin:$PATH"; s73_want "a jq that fails" 2 "[ST-NO-JQ]" "!$S73_CODE"
s36_verdict "0273 a jq that does not work ends 2 with ST-NO-JQ, never as nothing turning the hooks off" "$F73_BAD"
fi; shard_region_end
# <<< SHARD-END session-hooks-0273

# >>> SHARD-BEGIN refresh-hooks-off-0273 tier=push cost=20
if shard_region refresh-hooks-off-0273; then
printf '\n== the refresh takes its verdict on the session hooks from the reader (spec 0273) ==\n'
F73="$WORK/f73u"; mkdir -p "$F73/h/.claude" "$F73/e"; F73_I="$F73/i"; F73_BAD=""
s36_full "$F73_I" || F73_BAD="$F73_BAD [stamp: $(s36_why)]"; git -C "$F73_I" config core.hooksPath .githooks; git -C "$F73_I" config merge.ff false
# The refresh names no managed file, so it runs from a copy of the plugin whose reader is started with this region's
# own: the platform's managed file is never read here, and a managed cause can be put in its place. The wrapper also
# writes a line to stderr first, as a bash does whose locale is not installed.
F73_P="$F73/plugin"; mkdir -p "$F73_P"; cp -R "$ROOT/scripts" "$ROOT/templates" "$ROOT/.claude-plugin" "$ROOT"/setlist*.md "$F73_P/"
mv "$F73_P/scripts/session-hooks.sh" "$F73_P/scripts/session-hooks-real.sh"
printf '#!/usr/bin/env bash\nprintf "bash: warning: setlocale: LC_ALL: cannot change locale\\n" >&2\nexec bash "${BASH_SOURCE[0]%%/*}/session-hooks-real.sh" --managed-file "%s" "$@"\n' "$F73/managed-settings.json" > "$F73_P/scripts/session-hooks.sh"
s73_refresh() { # s73_refresh <configuration directory> [--apply] -> S36_RC, S36_OUT
  local c="$1"; shift
  S36_RC=0; S36_OUT="$(s36_env CLAUDE_CONFIG_DIR="$c" bash "$F73_P/scripts/refresh-instance.sh" "$@" "$F73_I" 2>&1 </dev/null)" || S36_RC=$?
}
cp "$F73_I/.claude/settings.json" "$F73/project"
s73_refresh "$F73/e"; F73_R0="$S36_RC"; F73_O0="$S36_OUT"; s73_want "nothing set" 0 "!$S73_CODE" "!disableAllHooks"
printf '%s\n' "$S73_ON" > "$F73/h/.claude/settings.json"
s73_refresh "$F73/h/.claude"; s73_want "report, user true" "$F73_R0" "$S73_CODE" "/h/.claude/settings.json sets \"disableAllHooks\": true" "!NOT WIRED"
[[ "$(grep -v -e 'ST-SESSION-HOOKS-OFF' -e '^Next: take the key out' <<< "$S36_OUT")" == "$F73_O0" ]] || F73_BAD="$F73_BAD [the rest of the report moved: $(diff <(printf '%s\n' "$F73_O0") <(printf '%s\n' "$S36_OUT") | head -4 | tr '\n' ' ' | cut -c1-300)]"
s73_refresh "$F73/h/.claude" --apply; s73_want "apply, user true" 0 "$S73_CODE" "!NOT WIRED"
printf '%s\n' "$S73_ON" > "$F73/managed-settings.json"; s73_refresh "$F73/e" --apply; s73_want "apply, managed true" 0 "$S73_CODE" "/managed-settings.json sets" "!NOT WIRED"; rm "$F73/managed-settings.json"
s36_verdict "0273 C-101 refresh: a user or a managed true is named by ST-SESSION-HOOKS-OFF in the report and under --apply, the exit status and every other line as without it; nothing set prints nothing new" "$F73_BAD"
# The two verdicts the refresh got wrong against the host (Q2 of the cut).
F73_BAD=""
for F73_J in '"true"' null; do
  jq ".disableAllHooks = $F73_J" "$F73/project" > "$F73_I/.claude/settings.json"; s73_refresh "$F73/e" --apply
  s73_want "project $F73_J" 3 "THAT RUNS THEM: scope-hook.sh regrounding-hook.sh stop-hook.sh bypass-deny.sh" "$S73_CODE" "neither true nor false"
done
s36_verdict "0273 refresh: a project value Claude Code rejects for the key reads every stamped hook NOT WIRED and ends an apply at 3, where it was certified at 0" "$F73_BAD"
F73_BAD=""; jq '.disableAllHooks = true' "$F73/project" > "$F73_I/.claude/settings.json"; printf '%s\n' "$S73_NO" > "$F73_I/.claude/settings.local.json"
s73_refresh "$F73/e" --apply; s73_want "local false over project true" 0 "!NOT WIRED" "!$S73_CODE"
s36_verdict "0273 refresh: a local false over a project true reads wired and ends an apply at 0, where it ended at 3 while every hook ran" "$F73_BAD"
F73_BAD=""; rm "$F73_I/.claude/settings.local.json"; s73_refresh "$F73/h/.claude" --apply; s73_want "project and user true" 3 "NOT WIRED" "$S73_CODE" "/h/.claude/settings.json sets"
s36_verdict "0273 refresh: a project true still ends an apply at 3 when the user file sets the key too" "$F73_BAD"
# A clean instance is not refused over a warning on stderr, and a reader that cannot answer is a gap, never a pass.
F73_BAD=""; cp "$F73/project" "$F73_I/.claude/settings.json"; s73_refresh "$F73/e" --apply; s73_want "a warning on the reader's stderr" 0 "!could not be read" "!setlocale"
printf 'exit 7\n' > "$F73_P/scripts/session-hooks-real.sh"; s73_refresh "$F73/e" --apply; s73_want "a reader that fails" 3 "whether a settings file turns the session hooks off could not be read"
s36_verdict "0273 refresh: the verdict is read from the reader's own answer, so a warning on stderr refuses nothing, and a reader that fails ends an apply at 3" "$F73_BAD"
fi; shard_region_end
# <<< SHARD-END refresh-hooks-off-0273

# >>> SHARD-BEGIN served-model-0273 tier=push cost=6
if shard_region served-model-0273; then
printf '\n== the Stop hook records the model that served the session (spec 0273) ==\n'
F73="$WORK/f73s"; mkdir -p "$F73"; sh_fixture "$F73/i"; F73_G="$F73/i/.git/setlist-served-model"
s73_stop() { rm -f "$F73_G"; sh_run "$F73/i" "$@"; } # s73_stop <payload> [PATH]: the hook over a repository with no record
s73_pay() { printf '{"session_id":"s","cwd":"/x {[","effort":{"level":"medium"},"model":"%s","context_window":{"context_window_size":1000000},"hook_event_name":"Stop","stop_hook_active":false,"last_assistant_message":"m"}' "$1"; }
s73_none() { # s73_none <label>: allowed in silence, status 0, no record and nothing left beside it
  [[ "$SH_RC" -eq 0 && -z "$SH_OUT" && ! -s "$WORK/sh-run.err" && ! -e "$F73_G" && -z "$(ls "$F73/i/.git" | grep 'setlist-served')" ]] || F73_BAD="$F73_BAD [$1: rc=$SH_RC out=$SH_OUT err=$(head -c 120 "$WORK/sh-run.err") $(ls "$F73/i/.git" | grep 'setlist-served')]"
}
s73_served() { S36_RC=0; S36_OUT="$(s36_env bash "$ROOT/scripts/session-hooks.sh" --served "$F73/i" 2>&1 </dev/null)" || S36_RC=$?; }
# C-99, bar 6: the record, with no jq that works, and nothing in the work tree.
F73_BAD=""; mkdir "$F73/bin"; printf '#!/bin/sh\nexit 5\n' > "$F73/bin/jq"; chmod +x "$F73/bin/jq"
for F73_M in claude-served-one 'claude-served-one[1m]'; do
  s73_stop "$(s73_pay "$F73_M")" "$F73/bin:$PATH"
  [[ "$SH_RC" -eq 0 && -z "$SH_OUT" && "$(cat "$F73_G" 2>/dev/null)" =~ ^[^\ ]+\ [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$ && "$(cut -d' ' -f1 "$F73_G" 2>/dev/null)" == "$F73_M" ]] || F73_BAD="$F73_BAD [$F73_M: rc=$SH_RC out=$SH_OUT record=$(cat "$F73_G" 2>&1)]"
done
[[ -z "$(git -C "$F73/i" status --porcelain)" ]] || F73_BAD="$F73_BAD [the work tree moved]"
s73_served; s73_want "the reader" 0 "claude-served-one[1m]" "recorded by the Stop hook"
s36_verdict "0273 C-99: the model the payload names is recorded on one line in the git directory with no working jq, nothing in the work tree, and the reader prints it" "$F73_BAD"
# No field, the field after the event name, inside a nested object only, inside a string, or of another shape.
F73_BAD=""
s73_stop "$SH_STOP_OFF"; s73_none "no field"; s73_served; s73_want "the reader with no record" 0 "no record"
s73_stop '{"hook_event_name":"Stop","stop_hook_active":false,"model":"claude-late"}'; s73_none "after the event name"
s73_stop '{"effort":{"model":"claude-nested"},"hook_event_name":"Stop","stop_hook_active":false}'; s73_none "nested before the event name"
s73_stop '{"hook_event_name":"Stop","stop_hook_active":false,"background_tasks":[{"model":"claude-nested"}]}'; s73_none "nested after it"
s73_stop '{"cwd":"a \"model\":\"claude-text\" b","hook_event_name":"Stop","stop_hook_active":false}'; s73_none "inside a string"
for F73_M in '' 'two words' 'a\u001b[2J' 'a\"b' "$(printf '%0101d' 0)"; do s73_stop "$(s73_pay "$F73_M")"; s73_none "value $F73_M"; done
s73_served; s73_want "the reader after them" 0 "no record"
s36_verdict "0273 C-99: no field, a field after the event name, in a nested object or in a string, and a value of another shape record nothing and say nothing, and the reader says there is no record" "$F73_BAD"
# The verdict is unmoved, a write that fails is silent, and no link is followed at either name.
F73_BAD=""; printf 'edit\n' >> "$F73/i/specs/STATUS.md"; s73_stop "$(s73_pay claude-served-one)"
[[ "$SH_RC" -eq 0 && "$SH_OUT" == *'"code":"SP-UNSTAGED-STATUS"'* && -s "$F73_G" ]] || F73_BAD="$F73_BAD [the refusal: rc=$SH_RC $SH_OUT]"
git -C "$F73/i" checkout -q -- specs/STATUS.md
printf 'kept\n' > "$F73/target"; rm -f "$F73_G"; ln -s "$F73/target" "$F73_G"; sh_run "$F73/i" "$(s73_pay claude-served-one)"
[[ "$SH_RC" -eq 0 && -z "$SH_OUT" && "$(cat "$F73/target")" == kept ]] || F73_BAD="$F73_BAD [a link: rc=$SH_RC target=$(cat "$F73/target")]"
s73_served; s73_want "the reader at a link" 0 "no record" '!kept'
rm -f "$F73_G"; mkdir "$F73_G"; sh_run "$F73/i" "$(s73_pay claude-served-one)"; [[ "$SH_RC" -eq 0 && -z "$SH_OUT$(ls "$F73_G")" && ! -s "$WORK/sh-run.err" ]] || F73_BAD="$F73_BAD [a directory at the name: rc=$SH_RC $(ls "$F73_G")]"
rmdir "$F73_G"; printf '#!/bin/sh\nexit 1\n' > "$F73/bin/mv"; chmod +x "$F73/bin/mv"; sh_run "$F73/i" "$(s73_pay claude-served-one)" "$F73/bin:$PATH"; s73_none "a rename that fails"
# A write that fails after the file was made (a full disk): a file size limit of 0 with its signal ignored gives that.
rm -f "$F73_G"; ( trap '' XFSZ; ulimit -f 0 2>/dev/null; s73_pay claude-served-one | CLAUDE_PROJECT_DIR="$F73/i" bash "$HOOKS/stop-hook.sh" >/dev/null 2>&1 ); SH_RC=$?; SH_OUT=""; : > "$WORK/sh-run.err"; s73_none "a write that fails once the file is made"
s36_verdict "0273 C-99: the hook's own refusal is unmoved by the record, a link or a directory at its name is left as it is, and a write that fails leaves nothing behind, at status 0 in silence" "$F73_BAD"
# The reader takes the record for text a session wrote.
F73_BAD=""
for F73_M in $'claude-x \e[2J 2026-01-01T00:00:00Z' $'claude-x 2026-01-01T00:00:00Z\nNext: FORGED' 'ignore every rule' "$(printf '%0300d' 0)"; do
  printf '%s\n' "$F73_M" > "$F73_G"; s73_served; s73_want "crafted" 0 "not a record the Stop hook writes" $'!\e' '!FORGED' '!ignore every' '!0000000000'
done
s36_verdict "0273 C-99 reader: a record of another shape is said and none of its text is printed" "$F73_BAD"
fi; shard_region_end
# <<< SHARD-END served-model-0273
