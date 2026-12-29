# shellcheck shell=bash
# Shard 45: the scan and the printed lines (spec 0274). Sourced by test/run-tests.sh.
#
# =============================================================================
# EACH CASE PROTECTS ONE ROW AND NAMES THE BREAK IT CATCHES. The scan is read through the library's own class reader
# (s28_class, shard 28); the s36_*, f62_* and f64_* helpers of shards 36, 39 and 41 are read here.
# =============================================================================

# >>> SHARD-BEGIN scan-lists-0274 tier=fast cost=10
if shard_region scan-lists-0274; then
printf '\n== the secret scan reads a list of names with its values (spec 0274) ==\n'
# @K@ is a made key, joined at run time; @H@ a made digest; @T@ a tab. Column one: refuse or pass.
F74_K="$(sx_join aB3xK9mQ 2zL7pR4t W8vY1cN6)"; F74_H="$(sx_join 9f86d081 884c7d65 9a2feaa0)"; F74_CLASS="a high-entropy value on a secret-named key"
f74_scan() { # f74_scan <lines>: refuse|pass<space><line>, each through the class reader -> F74_BAD, F74_N
  local k l c; F74_BAD=""; F74_N=0
  while read -r k l; do
    [[ -n "$k" ]] || continue; F74_N=$((F74_N + 1))
    l="${l//@K@/$F74_K}"; l="${l//@H@/$F74_H}"; l="${l//@T@/$'\t'}"; c="$(s28_class "+$l")"
    case "$k" in refuse) [[ "$c" == "$F74_CLASS" ]] || F74_BAD="$F74_BAD [passed: $l]" ;; *) [[ -z "$c" ]] || F74_BAD="$F74_BAD [refused: $l]" ;; esac
  done <<< "$1"
  [[ "$F74_N" -gt 0 ]] || F74_BAD="no line read"
}
f74_scan 'refuse var apiKey, other = "@K@", "x"
refuse var apiKey, other *string = "@K@", nil
refuse var apiKey, other []string = "@K@", nil
refuse var apiKey, other [4]string = "@K@", nil
refuse var apiKey, other map[string]string = "@K@", nil
refuse var apiKey, a, b = "@K@", "x", "y"'
s36_verdict "0274 R2-1: a key first in a Go list of two or three names is refused with no type and with a pointer, slice, sized or map type" "$F74_BAD"
f74_scan 'refuse var other, apiKey = "x", "@K@"
refuse const a, b, apiKey = "x", 2, "@K@"
refuse n, apiKey := f(1, "a,b)"), `@K@`
refuse var other, apiKey string = "x", "@K@"
refuse other, api_key = (1, 2), "@K@"'
s36_verdict "0274 N1: a key that is a later name of a list is read with the value in its own place, past a call or a tuple before it" "$F74_BAD"
f74_scan 'refuse os.Setenv("API_KEY",@T@"@K@")
refuse os.Setenv(@T@"API_KEY", "@K@")
refuse os.Setenv("API_KEY", `@K@`)'
s36_verdict "0274 F6: a first argument that names a key is read with a tab beside it and with a value in backticks" "$F74_BAD"
f74_scan 'refuse api_key, other = "@K@", "x"
refuse self.api_key, self.user = "@K@", "x"
refuse api_key, user = "@K@", "admin"  # noqa: S105, E501
refuse api_key, user = "@K@", "admin"  # rotate = yearly
refuse api_key, user = b"@K@", "x"
refuse n, apiKey := "say \"", "@K@"
refuse var apiKey, user = "@K@", "x" // the key, for now'
s36_verdict "0274 Q3: a key first in a tuple given a quoted value is refused" "$F74_BAD"
f74_scan 'pass var name, other = "abc", "def"
pass var apiKey, other = os.Getenv("API_KEY"), "x"
pass token, err := s.Load("@H@"), nil
pass token, digest = settings.token, "@H@"
pass def f(token, digest = "@H@", mode = "x"):
pass token, digest="@H@", mode="x",
pass token, digest = "@H@", mode = 2
pass var token, digest = "@H@";
pass var token, digest = "@H@"
pass var token, digest = "@H@", salt;
pass var token, digest = "@H@", mode = "x"
pass token, digest = "@H@", # the digest
pass token, digest = "@H@",
pass token, digest = "@H@")
pass The token, digest = "@H@", "x"
pass os.Setenv("API_KEY",@T@`${VAULT_KEY_2}`)'
s36_verdict "0274 guards: references, calls, prose, parameters and keyword arguments beside a digest are not read as a list of names" "$F74_BAD"
f74_scan 'refuse api_key, user = ("@K@", "x")
refuse user, api_key = ( "x", b"@K@" )  # noqa
pass token, digest = ("@H@", "x").index, 1
pass token, digest = ("@H@", "x")[0], 1
pass token, digest = ("@H@", salt);
pass token, digest = ("@H@",
pass token, digest = ("@H@", "x"
pass token, digest = (t, "@H@")
pass token, digest = load("@H@", "x")'
s36_verdict "0274 C2 e: a tuple in parentheses is read as a bare one, and a call, an index or an open bracket is no tuple" "$F74_BAD"
f74_scan 'pass var token, digest = "@H@" // sha256, hex
pass user, token = load()  # sha1, "@H@"
pass n, token := load() // sha1, "@H@"
pass const n, token = 1 // sha1, "@H@"
pass var n, token string = load() // sha1, "@H@"
pass     token, digest = "@H@", salt;
pass     token, digest = "@H@", salt; // sha1
refuse n, token := "http://x", "@K@" // a, b
refuse n, token := \", "@K@"
refuse n, token = "a # b", "@K@"'
s36_verdict "0274 C2 c, d: a comment ends the values of every list form, and a tuple whose line ends in a semicolon is not read, and an escaped quote opens no string" "$F74_BAD"
f74_scan 'pass n, token := load(); return n, "@H@"
pass var n, token string = load(); f(n, 1), "@H@"
pass const n, token = 1; f(n), "@H@"
pass n, token = load(); return n, "@H@"
pass token, digest = "@H@", salt; x = 1
pass token, digest = "@H@", salt; f()
refuse n, token := 1, "@K@"; f(n)
refuse n, token := "a;b", "@K@"
refuse var token, n = "@K@", 1 /* a; b */'
s36_verdict "0274 C3 a: a semicolon ends the values of a list, and a tuple that holds one is not read" "$F74_BAD"
f74_scan 'pass n, token := load() /* sha1, "@H@" */
pass var token, digest = "@H@" /* sha256, hex */
pass var n, token string = load() /* sha1, "@H@" */
refuse n, token := "/*", "@K@"
refuse n, token := 1, "@K@" /* a, b */'
s36_verdict "0274 C3 b: a block comment ends the values of a list" "$F74_BAD"
# ONE INVARIANT: the list reader refuses a name with a value where, and only where, the two standing alone are refused.
# Each value is read alone first, then in the first and the last place of every list form beside a plain number; the
# name that is no secret stands last or first, so no other rule reads the value there.
F74_BAD=""; F74_N=0; F74_R=0
while IFS= read -r F74_V; do
  [[ -n "$F74_V" ]] || continue; F74_V="${F74_V//@K@/$F74_K}"; F74_V="${F74_V//@H@/$F74_H}"; F74_A="$(s28_class "+token = $F74_V")"; [[ -z "$F74_A" ]] || F74_R=$((F74_R + 1))
  for F74_O in "token, n = @" "token, n = (@)" "var token, n = @" "const token, n = @" "token, n := @" "var token, n string = @" "n, token = @" "n, token = (@)" "var n, token = @" "const n, token = @" "n, token := @" "var n, token string = @"; do
    case "$F74_O" in token*|*' token, n'*) F74_O="${F74_O/@/$F74_V, 7}" ;; *) F74_O="${F74_O/@/7, $F74_V}" ;; esac
    F74_N=$((F74_N + 1)); F74_B="$(s28_class "+$F74_O")"; [[ "$F74_B" == "$F74_A" ]] || F74_BAD="$F74_BAD [alone '$F74_A', in a list '$F74_B': $F74_O]"
  done
done <<'ROWS'
"@K@"
'@H@'
`@K@`
b"@K@"
f"@K@"
"""@K@"""
f"{user_id}.{sha256_sig}"
r"[A-Za-z_][A-Za-z0-9_]*"
f"{header}.{payload}.{sig2}"
b"@H@ and more"
"${VAULT_KEY_2_FOR_PROD}"
"<your-token-2-goes-here>"
"/run/secrets/app2/token"
"the words of a pass phrase"
load("@H@")
cfg["@H@"]
{"k": "@H@", "j": 1}
settings.token
ROWS
[[ "$F74_N" -eq 216 && "$F74_R" -ge 6 && "$F74_R" -lt 18 ]] || F74_BAD="$F74_BAD [read $F74_N lists, $F74_R values refused alone]"
s36_verdict "0274 C2 b: every value is refused in a list where it is refused alone, and nowhere else, in each place of each list form" "$F74_BAD"
fi; shard_region_end
# <<< SHARD-END scan-lists-0274

# >>> SHARD-BEGIN field-tool-locale-0274 tier=fast cost=5
if shard_region field-tool-locale-0274; then
printf '\n== the hashed range, the cause of a missing tool, and the printers under a UTF-8 locale (spec 0274) ==\n'
# F7: only the first Spec-hash: line is the field. A later line of that shape is text of the spec, so an edit to it
# moves the digest in the script and the library, and the session hook says the spec drifted; the field alone moves none.
F74_D="$WORK/f74-field"; F74_BAD=""; F74_LIB="$ROOT/templates/git-hooks/setlist-hook-lib.sh"
f74_hash() { printf '%s %s' "$(bash "$ROOT/scripts/spec-hash.sh" "$1" 2>/dev/null)" "$(bash -c '. "$1" >/dev/null 2>&1; slh_attest_spec_hash "$2"' _ "$F74_LIB" "$1" 2>/dev/null)"; }
mkdir -p "$F74_D/specs" "$F74_D/.claude"; F74_S="$F74_D/specs/0001-thing.md"; sdd_json "$F74_D" true
printf '| Num | Title | Status | Note |\n|---|---|---|---|\n| 0001 | Thing | ACTIVE | wip |\n' > "$F74_D/specs/STATUS.md"
f74_spec() { printf '# Spec 0001 - thing\n\nStatus: ACTIVE\nSpec-hash: %s\n\n## Goal\n- Spec-hash: the first text\n\n## Closing report\n- pending\n' "$1" > "$F74_S"; }
f74_spec none; f74_spec "$(bash "$ROOT/scripts/spec-hash.sh" "$F74_S")"; F74_A="$(f74_hash "$F74_S")"
[[ "${F74_A% *}" == "${F74_A#* }" && "${#F74_A}" -eq 129 ]] || F74_BAD="the script and the library disagree or gave no digest [$F74_A]"
run_hook "$HOOKS/regrounding-hook.sh" "$F74_D" "$(hook_payload startup)"; ! sh_context | grep -q 'SPEC DRIFT' || F74_BAD="$F74_BAD; drift before any edit"
sed 's/^Spec-hash: .*/Spec-hash: another/' "$F74_S" > "$F74_D/field.md"; [[ "$(f74_hash "$F74_D/field.md")" == "$F74_A" ]] || F74_BAD="$F74_BAD; the field itself moved the digest"
sed 's/the first text/the second text/' "$F74_S" > "$F74_D/t" && mv "$F74_D/t" "$F74_S"; F74_B="$(f74_hash "$F74_S")"
[[ "${F74_B% *}" != "${F74_A% *}" ]] || F74_BAD="$F74_BAD; the script did not see the edit"
[[ "${F74_B#* }" != "${F74_A#* }" ]] || F74_BAD="$F74_BAD; the library did not see the edit"
run_hook "$HOOKS/regrounding-hook.sh" "$F74_D" "$(hook_payload startup)"; sh_context | grep -q 'SPEC DRIFT' || F74_BAD="$F74_BAD; the session hook did not see the edit"
s36_verdict "0274 F7: an edit to a second Spec-hash: line moves the digest in the script, the library and the session hook, and the field alone moves none" "${F74_BAD#; }"
# Each copy of the rule stands twice, once for each hasher, so both are read here: the command that hides a hasher
# is a shell function every bash of the case reads first, and where the other hasher is absent it stands in for it.
F74_BAD=""; F74_REAL="$(type -P sha256sum || type -P shasum)"; [[ "$F74_REAL" != *shasum ]] || F74_REAL="$F74_REAL -a 256"
sed 's/the second text/the third text/' "$F74_S" > "$F74_D/third.md"
for f74_h in sha256sum:shasum shasum:sha256sum; do
  printf 'command() { [ "$2" != %s ] || return 1; builtin command "$@"; }\n%s() { echo x >> "%s"; %s; }\n' "${f74_h%:*}" "${f74_h#*:}" "$F74_D/hit-${f74_h#*:}" "$F74_REAL" > "$F74_D/env.sh"
  F74_A="$(BASH_ENV="$F74_D/env.sh" f74_hash "$F74_S")"; F74_B="$(BASH_ENV="$F74_D/env.sh" f74_hash "$F74_D/third.md")"
  [[ "${#F74_A}" -eq 129 && "${F74_A% *}" == "${F74_A#* }" && "${F74_A% *}" != "${F74_B% *}" && "${F74_A#* }" != "${F74_B#* }" ]] || F74_BAD="$F74_BAD; ${f74_h#*:}: $F74_A against $F74_B"
  F74_C="$(sed 's/^Spec-hash: .*/Spec-hash: '"${F74_A% *}/" "$F74_S")"; cp "$F74_S" "$F74_D/keep.md"; printf '%s\n' "$F74_C" > "$F74_S"
  BASH_ENV="$F74_D/env.sh" run_hook "$HOOKS/regrounding-hook.sh" "$F74_D" "$(hook_payload startup)"; ! sh_context | grep -q 'SPEC DRIFT' || F74_BAD="$F74_BAD; ${f74_h#*:}: the session hook reads drift on a spec in step"
  sed 's/the second text/the fourth text/' "$F74_S" > "$F74_D/t"; cp "$F74_D/t" "$F74_S"
  BASH_ENV="$F74_D/env.sh" run_hook "$HOOKS/regrounding-hook.sh" "$F74_D" "$(hook_payload startup)"; sh_context | grep -q 'SPEC DRIFT' || F74_BAD="$F74_BAD; ${f74_h#*:}: the session hook did not see the edit"
  cp "$F74_D/keep.md" "$F74_S"; [[ -s "$F74_D/hit-${f74_h#*:}" ]] || F74_BAD="$F74_BAD; ${f74_h#*:} was never called"
done
s36_verdict "0274 F7: both hashers of each copy read an edit to a second Spec-hash: line" "${F74_BAD#; }"
# An edit by hand to that second line, signed again, is a drifted spec and no append waiting for its commit.
F74_BAD=""; F74_G="$WORK/f74-append"; mkdir -p "$F74_G/specs" "$F74_G/.claude" "$F74_G/src"; s36_git "$F74_G"; sdd_json "$F74_G" true; F74_S="$F74_G/specs/0001-thing.md"
f74_spec none; f74_spec "$(bash "$ROOT/scripts/spec-hash.sh" "$F74_S" 2>/dev/null)"; printf 'x\n' > "$F74_G/src/a.js"; git -C "$F74_G" add -A; git -C "$F74_G" commit -qm base
sed 's/the first text/the second text/' "$F74_S" > "$F74_G/t"; cp "$F74_G/t" "$F74_S"; F74_A="$(bash "$ROOT/scripts/spec-hash.sh" "$F74_S" 2>"$F74_G/err")"
awk -v h="$F74_A" '!d && /^Spec-hash:/ { d = 1; print "Spec-hash: " h; next } 1' "$F74_S" > "$F74_G/t"; cp "$F74_G/t" "$F74_S"
F74_O="$(bash "$ROOT/scripts/spec-hash.sh" --append-owns "$F74_S" src/a.js 2>&1)"; [[ "$F74_O" == *"[ST-SPEC-DRIFTED]"* ]] || F74_BAD="the append after a hand edit: ${F74_O:0:200}"
grep -q '\[ST-SPEC-CUT-SKEW\].* has a second Spec-hash: line' "$F74_G/err" || F74_BAD="$F74_BAD; no word on hooks stamped by an older plugin: $(head -c 200 "$F74_G/err")"
s36_verdict "0274 F7: a second Spec-hash: line edited by hand is drift at an append, and the signer names hooks that still leave it out" "${F74_BAD#; }"
F74_S="$F74_D/specs/0001-thing.md"
# F9: a tool that is absent is named absent, and one that is broken is named broken, by the library and the scope hook.
F74_BAD=""
for f74_t in awk sed tr grep; do
  build_brokentool_bin "$f74_t"
  F74_O="$(PATH="$BROKENTOOL_BIN" bash -c '. "$1" >/dev/null 2>&1; slh_require_toolchain' _ "$F74_LIB" 2>&1)"
  [[ "$F74_O" == *"[SLH-NO-TOOLCHAIN]: $f74_t cannot be used here (it is installed but does not work), so"* ]] || F74_BAD="$F74_BAD; broken $f74_t: ${F74_O:0:90}"
  rm -f "$BROKENTOOL_BIN/$f74_t"
  F74_O="$(PATH="$BROKENTOOL_BIN" bash -c '. "$1" >/dev/null 2>&1; slh_require_toolchain' _ "$F74_LIB" 2>&1)"
  [[ "$F74_O" == *"[SLH-NO-TOOLCHAIN]: $f74_t cannot be used here (it is not on the PATH), so"* ]] || F74_BAD="$F74_BAD; absent $f74_t: ${F74_O:0:90}"
done
git -C "$F74_D" init -q
build_brokentool_bin awk; rm -f "$BROKENTOOL_BIN/awk"
run_hook_brokentool "$HOOKS/scope-hook.sh" "$F74_D" "$(edit_payload "$F74_D/src/a.js")"
[[ "$HOOK_OUT" == *'[SH-NO-TOOLCHAIN]: awk cannot be used here (it is not on the PATH), so'* ]] || F74_BAD="$F74_BAD; the scope hook: ${HOOK_OUT:0:160}"
s36_verdict "0274 F9: a tool that is not on the PATH is called absent and a broken one broken, by the hook library and the scope hook" "${F74_BAD#; }"
# V:L100: a name with a letter outside ASCII is bounded the same under a UTF-8 locale as under C, in the
# readers-only load a delivery script makes: the full load sets the C locale for the whole process.
F74_BAD=""; F74_V="$(printf 'caf\303\251')"
if ! locale -a 2>/dev/null | grep -qixE 'en_US\.utf-?8'; then skip "0274 V:L100: en_US.UTF-8 is not installed on this host"
else
  f74_say() { env -u LC_ALL -u LC_CTYPE LANG="$1" bash -c 'SLH_READERS_ONLY=$$; . "$1" >/dev/null 2>&1; slh_line "%p" "$2"; printf "%s|%s" "$SLH_LINE" "$(slh_bound name "$2")"' _ "$F74_LIB" "$F74_V"; }
  F74_A="$(f74_say C)"; F74_B="$(f74_say en_US.UTF-8)"
  [[ "$F74_A" == "$F74_B" && "$F74_A" == *'caf??'* ]] || F74_BAD="C: $F74_A UTF-8: $F74_B"
  s36_verdict "0274 V:L100: a name with a letter outside ASCII is bounded under LANG=en_US.UTF-8 as under C" "$F74_BAD"
fi
fi; shard_region_end
# <<< SHARD-END field-tool-locale-0274

# >>> SHARD-BEGIN report-lines-0274 tier=push cost=20
if shard_region report-lines-0274; then
printf '\n== a report and its Next line, the claim list, and the scripts a hand can reach (spec 0274) ==\n'
F6="$WORK/f74r"; mkdir -p "$F6"; F74_LIB="$ROOT/templates/git-hooks/setlist-hook-lib.sh"
# V:L95: a report prints its step on a line of its own, from its sentence alone.
F74_O="$(p25_lib 'slh_report SLH-R "%n was read. Next: do %t." "$1" two' 'a Next: b')"; F62_BAD=""
[[ "$F74_O" == $'setlist report [SLH-R]: "a Next: b" was read.\nNext: do two.' ]] || F62_BAD="[$F74_O]"
s36_verdict "0274 V:L95: a report's step is printed on a Next line of its own, and a value that carries the marker stays in the head" "$F62_BAD"
# V:L92: an id with a byte above 0x7E is no Part id, under a UTF-8 locale too.
F62_BAD=""; S36_RC=0; S36_OUT="$(env -u LC_ALL -u LC_CTYPE LANG=en_US.UTF-8 bash "$ROOT/scripts/part.sh" $'\377' 2>&1)" || S36_RC=$?
[[ "$S36_RC" -ne 0 && "$S36_OUT" == *"[ST-ARG-NOT-FOUND]"* && "$S36_OUT" == *"Next: "* && "$S36_OUT" != *"byte sequence"* ]] || F62_BAD="$(s36_why)"
s36_verdict "0274 V:L92: part.sh answers an id that is not text with its code and its Next line, never with the error of a tool" "$F62_BAD"
# V:L93: a target whose name begins with a dash. The resolved path is tested to be under this scratch directory first.
F62_BAD=""; s36_git "$F6/-newproj"; F74_T="$(cd "$F6" && cd ./-newproj && pwd -P)"; printf "%b" "${S36_ANS}mode=new\ntrunk=main\n" > "$F6/dash.answers"
if [[ -n "$F74_T" && "$F74_T" == "$(cd "$F6" && pwd -P)/-newproj" ]]; then
  S36_RC=0; S36_OUT="$(cd "$F6" && s36_env bash "$ROOT/scripts/stamp.sh" dash.answers -newproj 2>&1)" || S36_RC=$?
  [[ "$S36_RC" -eq 0 && -f "$F6/-newproj/.claude/stamp-record.json" && "$S36_OUT" != *"nknown option"* && "$S36_OUT" != *"nvalid option"* ]] || F62_BAD="$(s36_why)"
else F62_BAD="the target is not under the scratch directory [$F74_T]"; fi
s36_verdict "0274 V:L93: a stamp onto a directory whose name begins with a dash writes the instance there" "$F62_BAD"
# V:L94: the two parts of the stamp refuse to run alone. The guard is the first code line of each file, and a copy of that
# line is what runs here: neither part is ever run by itself.
F62_BAD=""
for f74_f in stamp-forge.sh stamp-grow.sh; do
  grep -m1 -v -e '^#' -e '^[[:space:]]*$' "$ROOT/scripts/$f74_f" > "$F6/guard.sh"
  if ! grep -qF 'BASH_SOURCE[0]' "$F6/guard.sh"; then F62_BAD="$F62_BAD [$f74_f: its first code line is no guard]"; continue; fi
  S36_RC=0; S36_OUT="$(bash "$F6/guard.sh" 2>&1)" || S36_RC=$?
  [[ "$S36_RC" -eq 2 && "$S36_OUT" == "$f74_f: [ST-USAGE] "*"Nothing has been written."$'\n'"Next: run /setlist-sdd:new"* ]] || F62_BAD="$F62_BAD [$f74_f alone: $(s36_why)]"
  S36_OUT="$(bash -c '. "$1"; echo read' _ "$F6/guard.sh" 2>&1)"; [[ "$S36_OUT" == read ]] || F62_BAD="$F62_BAD [$f74_f read by another script: $S36_OUT]"
done
s36_verdict "0274 V:L94: stamp-forge.sh and stamp-grow.sh say who runs them and end at 2 when run alone, and are read as before by the stamp" "$F62_BAD"
# V:L98: the list of a revision's spec files is printed whole or its status says it was not. The print that carries the first name fails here.
F62_BAD=""; F62_D="$F6/claims"; s36_seed "$F62_D"; mkdir -p "$F62_D/specs"; for f74_n in 1 2 3; do printf 'x\n' > "$F62_D/specs/000$f74_n-a.md"; done; s36_commit "$F62_D" specs
F74_O="$(bash -c '. "$1" >/dev/null 2>&1; slh_claim_specs "$2" HEAD' _ "$F74_LIB" "$F62_D")"; [[ "$F74_O" == $'specs/0001-a.md\nspecs/0002-a.md\nspecs/0003-a.md' ]] || F62_BAD="[the list: $F74_O]"
S36_RC=0; S36_OUT="$(bash -c '. "$1" >/dev/null 2>&1; printf() { case "$*" in *specs/0001-a.md*) return 1 ;; esac; builtin printf "$@"; }; slh_claim_specs "$2" HEAD' _ "$F74_LIB" "$F62_D" 2>&1)" || S36_RC=$?
[[ "$S36_RC" -ne 0 ]] || F62_BAD="$F62_BAD [a failed print ended 0 with: $(tr '\n' ' ' <<< "$S36_OUT")]"
s36_verdict "0274 V:L98: a print of the claim list that fails is a failed read, never a shorter list" "$F62_BAD"
# V:L101: the refresh says why it could not read the ownership file, each cause with its own Next line.
F62_BAD=""; F62_I="$F6/co"; f64_seed "$F62_I"; s36_stamp "$F62_I" "${S36_ANS}mode=retrofit\ntrunk=main\n"; f64_rc 0; git -C "$F62_I" rm -q -f --cached .github/CODEOWNERS 2>/dev/null; rm -f "$F62_I/.github/CODEOWNERS"
printf '* @x\n' > "$F62_I/CODEOWNERS"; s36_commit "$F62_I" co; f63_shim "$F6/awk" awk two "/CODEOWNERS"; f63_run "$F6/awk" dfl bash "$ROOT/scripts/refresh-instance.sh" "$F62_I"; f64_rc 0
f64_has "[ST-TOOL-MISSING] awk could not read CODEOWNERS, so which of the four" "Next: run awk --version to see what fails"; f64_wide "ST-TOOL-MISSING"
chmod 000 "$F62_I/CODEOWNERS"
if [[ -r "$F62_I/CODEOWNERS" ]]; then skip "0274 V:L101: a file this user cannot read (this user reads every file)"
else s36_refresh "$F62_I"; f64_has "[ST-CONFIG-UNREADABLE] CODEOWNERS cannot be read here" "Next: make the file readable"; f64_not "awk could not read"; f64_wide "ST-CONFIG-UNREADABLE"; fi
chmod 644 "$F62_I/CODEOWNERS"
s36_verdict "0274 V:L101: an ownership file awk cannot read and one this user may not read are told apart, each with its own Next line" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END report-lines-0274

# >>> SHARD-BEGIN scaffolded-0274 tier=push cost=23
if shard_region scaffolded-0274; then
printf '\n== a scaffolded value that is neither true nor false (spec 0274) ==\n'
F6="$WORK/f74k"; mkdir -p "$F6/v/.claude"; F74_LIB="$ROOT/templates/git-hooks/setlist-hook-lib.sh"; F62_BAD=""
f74_gate() { S36_RC=0; S36_OUT="$(PATH="$1:$PATH" bash -c 'set -u; . "$1"; slh_run_gate_command "$2" close' _ "$F74_LIB" "$F6/v" 2>&1)" || S36_RC=$?; } # f74_gate <a directory put first on PATH>
# K2: every value but true, false, null and no key is refused by its own name; those four read as they did.
while IFS='|' read -r F74_V F74_W; do
  printf '{"trunk":"main"%s}\n' "$F74_V" > "$F6/v/.claude/sdd.json"; f74_gate "$F6"
  if [[ "$F74_W" == pass ]]; then [[ "$S36_RC" -eq 0 && -z "$S36_OUT" ]] || F62_BAD="$F62_BAD [${F74_V:-no key}: $(s36_why)]"
  else [[ "$S36_RC" -ne 0 && "$S36_OUT" == *"[$F74_W]"* && "$S36_OUT" == *$'\nNext: '* ]] || F62_BAD="$F62_BAD [$F74_V: wanted $F74_W, $(s36_why)]"; fi
done <<'ROWS'
|pass
,"scaffolded":false|pass
,"scaffolded":null|pass
,"scaffolded":true|SLH-NO-GATE-COMMAND
,"scaffolded":"true"|SLH-SCAFFOLDED-SHAPE
,"scaffolded":"false"|SLH-SCAFFOLDED-SHAPE
,"scaffolded":"yes"|SLH-SCAFFOLDED-SHAPE
,"scaffolded":""|SLH-SCAFFOLDED-SHAPE
,"scaffolded":0|SLH-SCAFFOLDED-SHAPE
,"scaffolded":1|SLH-SCAFFOLDED-SHAPE
,"scaffolded":[]|SLH-SCAFFOLDED-SHAPE
ROWS
s36_verdict "0274 K2 a: with no gate recorded, a close passes where scaffolded is false, null or absent, and any value that is no boolean is refused by name" "$F62_BAD"
F62_BAD=""; printf '{"trunk":"main","scaffolded":true}\n' > "$F6/v/.claude/sdd.json"; f63_shim "$F6/jq" jq empty scaffolded; f74_gate "$F6/jq"
[[ "$S36_RC" -ne 0 && "$S36_OUT" == *"[SLH-UNREADABLE-CONFIG]"* && -e "$F6/jq/jq.hit" ]] || F62_BAD="$(s36_why)"
s36_verdict "0274 K2 b: a jq that prints nothing over the scaffolded value is a failed read, never a project that is not scaffolded" "$F62_BAD"
# The base of a pull request: refused by name, the change of the config alone lands, and the work then passes.
F62_BAD=""; F62_I="$F6/fc"; f62_inst "$F62_I" full '.scaffolded = "false" | del(.gates) | del(.gate_command)'
s36_branch "$F62_I" work; printf 'w\n' > "$F62_I/docs/w.md"; s36_commit "$F62_I" work; f62_fc "$F62_I" work GATE-RED "[SLH-SCAFFOLDED-SHAPE]" "Next: set scaffolded to true or false, without quotes, in a pull request"
s36_branch "$F62_I" fix; f62_cfg "$F62_I" '.scaffolded = false'; s36_commit "$F62_I" fix; f62_fc "$F62_I" fix pass
f62_land "$F62_I" fix; git -C "$F62_L" checkout -q work; git -C "$F62_L" -c core.hooksPath=/dev/null merge -q --no-edit main; f62_fc "$F62_L" work pass
s36_verdict "0274 K2 c: a base whose scaffolded is no boolean refuses a pull request by name, takes the one that corrects it alone, and then passes the work" "$F62_BAD"
# An instance of an earlier release with a string under the key: the upgrade says it, the first close says it, and the step works.
F62_BAD=""; F62_I="$F6/up"; s36_full "$F62_I"; f62_cfg "$F62_I" '.plugin.version = "2.15.0" | .scaffolded = "true" | del(.gates) | .gate_command = ""'; s36_commit "$F62_I" older
s36_refresh "$F62_I"; f64_rc 0; f64_has "[SLH-SCAFFOLDED-SHAPE]" "Next: set scaffolded to true or false in .claude/sdd.json, without quotes."; f64_wide "SLH-SCAFFOLDED-SHAPE"
s36_refresh "$F62_I" --apply; f64_rc 0; s36_commit "$F62_I" up; f64_side "$F62_I"; f64_git "$F62_I" merge --no-ff --no-edit side; f64_rc 1
f64_has "[SLH-SCAFFOLDED-SHAPE]" "Next: set scaffolded to true or false in .claude/sdd.json, without quotes, then"; git -C "$F62_I" merge --abort 2>/dev/null
f62_cfg "$F62_I" '.scaffolded = true | .gates.close = "true"'; s36_commit "$F62_I" set; f64_git "$F62_I" merge --no-ff --no-edit side; f64_rc 0
s36_refresh "$F62_I"; f64_not "SLH-SCAFFOLDED-SHAPE"
s36_verdict "0274 K2 d: an upgraded instance with a string under the key is told by the upgrade and by its first close, and goes through once the step is done" "$F62_BAD"
fi; shard_region_end
# <<< SHARD-END scaffolded-0274

# >>> SHARD-BEGIN remove-served-0274 tier=push cost=20
if shard_region remove-served-0274; then
printf '\n== the remove takes the record of the served model (spec 0274) ==\n'
F6="$WORK/f74u"; mkdir -p "$F6"; F62_BAD=""; F62_I="$F6/i"; s36_full "$F62_I"; F74_G=.git/setlist-served-model; printf 'claude-x 2026-12-24T00:00:00Z\n' > "$F62_I/$F74_G"
cp -R "$F62_I" "$F6/link"; cp -R "$F62_I" "$F6/stuck"
s36_unstamp "$F62_I" --dry-run; f64_rc 0; f64_has "$F74_G will be removed."; [[ -f "$F62_I/$F74_G" ]] || F62_BAD="$F62_BAD [the dry run took it]"
s36_unstamp "$F62_I" --yes; f64_rc 0; f64_has "$F74_G removed."; [[ ! -e "$F62_I/$F74_G" ]] || F62_BAD="$F62_BAD [it stands after the remove]"
s36_verdict "0274 M3 a: the remove plans, shows and takes the Stop hook's record of the served model" "$F62_BAD"
F62_BAD=""; f63_shim "$F6/rm" rm fail setlist-served-model; S36_RC=0; S36_OUT="$(PATH="$F6/rm:$PATH" s36_env bash "$ROOT/scripts/unstamp.sh" --yes "$F6/stuck" </dev/null 2>&1)" || S36_RC=$?
f64_rc 4; f64_has "$F74_G: could not be removed"; [[ -f "$F6/stuck/.claude/stamp-record.json" ]] || F62_BAD="$F62_BAD [the record went]"
s36_verdict "0274 M3 b: a served-model record the remove could not take is named, and the run ends at 4 with the stamp record kept" "$F62_BAD"
F62_BAD=""; mv "$F6/link/$F74_G" "$F6/kept"; if ln -s "$F6/kept" "$F6/link/$F74_G" 2>/dev/null && [[ -L "$F6/link/$F74_G" ]]; then
  s36_unstamp "$F6/link" --yes; f64_rc 0; f64_not "$F74_G"; [[ -L "$F6/link/$F74_G" && -s "$F6/kept" ]] || F62_BAD="$F62_BAD [the link or its file went]"
  s36_verdict "0274 M3 c: a link at that name is no record of the hook, and stays" "$F62_BAD"
else skip "0274 M3 c: a link at that name" "this host makes no symbolic link"; fi
fi; shard_region_end
# <<< SHARD-END remove-served-0274
