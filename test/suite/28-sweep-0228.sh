# Shard 28: the sweep (spec 0228). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE SWEEP (spec 0228). The secret scan's key shapes and its corpus (M15), the em-dash switch
# (M16), the bypass deny on the PowerShell tool (M23), and the smaller lines the sweep placed here,
# each region one row of the spec's table. Every instance here is built from the real stamp under
# $WORK.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S28_ANS='project_name=S28\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=new\n'
s28_git() { # s28_git <dir> : a repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" symbolic-ref HEAD refs/heads/main \
    && git -C "$1" config user.email s28@example.invalid && git -C "$1" config user.name S28 && git -C "$1" config commit.gpgsign false
}
s28_inst() { # s28_inst <dir> [extra answer line] : a stamped, armed, committed instance at <dir>
  printf "$S28_ANS" > "$1.ans"; [[ -z "${2:-}" ]] || printf '%s\n' "$2" >> "$1.ans"
  bash "$ROOT/scripts/stamp.sh" "$1.ans" "$1" > "$1.stamp.log" 2>&1 || return 1
  s28_git "$1" && git -C "$1" config core.hooksPath .githooks && git -C "$1" add -A \
    && git -C "$1" -c core.hooksPath=/dev/null commit -qm "stamp" >/dev/null 2>&1
}
s28_class() { # s28_class <line> : the class the library's secret scan names for one added line, or nothing. Each line of it
  # is given the "+" of an added line, because the scan hands its reader the lines of a diff and never a bare one.
  bash -c '. "$1/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1 || exit 9; slh_shaped_class "$2"' s28 "$ROOT" "+${1//$'\n'/$'\n+'}"
}

# >>> SHARD-BEGIN secret-scan-0228 tier=slow cost=29
if shard_region secret-scan-0228; then
S28="$WORK/s28"; mkdir -p "$S28"
# THE CORPUS, BOTH WAYS (spec 0228, M15 and m3). One data file, one loop: every "pass" line draws no
# class, every "refuse" line draws exactly the class it names. The marker the file splits lines with
# is removed here and asserted gone, so a line the loop reads is the line the file means.
S28_P_BAD=""; S28_R_BAD=""; S28_NP=0; S28_NR=0; S28_NC=0
while IFS=$'\t' read -r S28_K S28_A S28_B S28_D; do
  case "$S28_K" in pass|refuse|crlf) ;; *) continue ;; esac
  # A "crlf" line is read with a carriage return before its end, as a CRLF file's added line arrives (spec 0248).
  if [[ "$S28_K" == crlf ]]; then S28_NC=$((S28_NC + 1))
    if [[ "$S28_A" == pass ]]; then S28_L="${S28_B//~~/}"; S28_L="${S28_L//@NL@/$'\r\n'}"; S28_C="$(s28_class "$S28_L"$'\r')"
      [[ -z "$S28_C" && "$S28_L" != *~~* ]] || S28_P_BAD="$S28_P_BAD [crlf, $S28_C] $S28_B;"
    else S28_L="${S28_D//~~/}"; S28_L="${S28_L//@NL@/$'\r\n'}"; S28_C="$(s28_class "$S28_L"$'\r')"
      [[ "$S28_C" == "$S28_B" && "$S28_L" != *~~* ]] || S28_R_BAD="$S28_R_BAD [crlf, want $S28_B, got $S28_C] $S28_D;"; fi
  elif [[ "$S28_K" == pass ]]; then S28_L="${S28_A//~~/}"; S28_L="${S28_L//@NL@/$'\n'}"; S28_NP=$((S28_NP + 1))
    S28_C="$(s28_class "$S28_L")"; [[ -z "$S28_C" && "$S28_L" != *~~* ]] || S28_P_BAD="$S28_P_BAD [$S28_C] $S28_L;"
  else S28_L="${S28_B//~~/}"; S28_L="${S28_L//@NL@/$'\n'}"; S28_NR=$((S28_NR + 1))
    S28_C="$(s28_class "$S28_L")"; [[ "$S28_C" == "$S28_A" && "$S28_L" != *~~* ]] || S28_R_BAD="$S28_R_BAD [want $S28_A, got $S28_C] $S28_B;"
  fi
done < "$SUITE_ROOT/test/fixtures/scan-corpus-0228.txt"
if [[ "$S28_NP" -ge 40 && -z "$S28_P_BAD" ]]; then
  ok "0228 M15 corpus, pass half: $S28_NP ordinary lines (references, placeholders, lookups, a publishable key) draw no secret class"
else bad "0228 M15 corpus, pass half: every ordinary line draws no secret class" "$S28_NP lines read; refused:$S28_P_BAD"; fi
if [[ "$S28_NR" -ge 30 && -z "$S28_R_BAD" ]]; then
  ok "0228 M15 corpus, refuse half: $S28_NR key-shaped lines each draw the class they name"
else bad "0228 M15 corpus, refuse half: every key-shaped line draws the class it names" "$S28_NR lines read; wrong:$S28_R_BAD"; fi
# A KEYED LINE CONTINUED BY A BACKSLASH (intake row 170): the value on the next line is read with it, once. The value
# is joined at run time so this file carries no key-shaped literal. A continued line naming no secret, and a value
# two continuations below, are not read together.
S28_CV="$(sx_join Xk9 vQ2mLp7 RtZ4wNb8c)"
S28_C1="$(s28_class "api_key = \\"$'\n'"    \"$S28_CV\"")"; S28_C2="$(s28_class "region = \\"$'\n'"    \"$S28_CV\"")"
if [[ "$S28_C1" == "a high-entropy value on a secret-named key" && -z "$S28_C2" ]]; then
  ok "0259 row 170: a secret-named key continued by a backslash is read with the value on the next line; a continued line naming no secret is not"
else bad "0259 row 170: a continued keyed line is read with its next line" "keyed=[$S28_C1] unkeyed=[$S28_C2]"; fi
[[ "$S28_NC" -ge 1 ]] || bad "0228 M15 corpus: the lines with a carriage return" "none read, so the two halves above say nothing of a CRLF file"
# THE URL CLASS AGAINST v2.15.0 (spec 0237, fix round 6, leg 7 F3 and F4, the validator's C54 item 3, 6a): the
# corpus's fixed "v215" list, read by v2.15.0's own URL pattern (quoted from its setlist-hook-lib.sh, the
# SLH_SHAPED_VALUE_RE half after the "|") and by the export. v2.15.0 refuses every line; the export refuses every
# "refuse" line and passes the one "trade" line, the declared difference.
S28_V215='[a-z][a-z0-9+.-]*://[^/@[:space:]]+:[^@[:space:]]+@'; S28_V_BAD=""; S28_NV=0
while IFS=$'\t' read -r S28_K S28_A S28_B; do
  [[ "$S28_K" == v215 ]] || continue
  S28_L="${S28_B//~~/}"; S28_NV=$((S28_NV + 1)); S28_C="$(s28_class "$S28_L")"
  LC_ALL=C grep -qiE "$S28_V215" <<< "$S28_L" || S28_V_BAD="$S28_V_BAD [v2.15.0 passes it] $S28_B;"
  case "$S28_A" in
    refuse) [[ "$S28_C" == "a URL carrying a password" ]] || S28_V_BAD="$S28_V_BAD [want refused, got $S28_C] $S28_B;" ;;
    trade) [[ -z "$S28_C" ]] || S28_V_BAD="$S28_V_BAD [the declared trade, want passed, got $S28_C] $S28_B;" ;;
    *) S28_V_BAD="$S28_V_BAD [unknown kind $S28_A] $S28_B;" ;;
  esac
done < "$SUITE_ROOT/test/fixtures/scan-corpus-0228.txt"
if [[ "$S28_NV" -eq 10 && -z "$S28_V_BAD" ]]; then
  ok "0237 r6 F3/F4 v2.15.0 list: a digit password and then each of ? # : ; ! \$ % & = before the @ is refused as v2.15.0 refuses it; the / shape is the one declared difference"
else bad "0237 r6 F3/F4 v2.15.0 list: the export refuses what v2.15.0 refuses, the / shape the one declared difference" "$S28_NV lines read; wrong:$S28_V_BAD"; fi
# THE KEYED RULE AGAINST v2.15.0: the corpus's "v215p" list, read by v2.15.0's keyed pattern (quoted from its
# setlist-hook-lib.sh, the SLH_SHAPED_VALUE_RE half before the "|", as its scan ran it, case-blind) and by this scan.
# Each line is a value starting with a slash, or a dotted value, with a part that reads as a literal; v2.15.0 refuses
# every one, and so must this scan.
S28_V215K='(api[_-]?key|secret|passw(or)?d|token)["'"'"']?[[:space:]]*[=:][[:space:]]*["'"'"']?[A-Za-z0-9_/+.-]{16,}'; S28_K_BAD=""; S28_NK=0
while IFS=$'\t' read -r S28_K S28_A S28_B; do
  [[ "$S28_K" == v215p ]] || continue
  S28_L="${S28_B//~~/}"; S28_NK=$((S28_NK + 1)); S28_C="$(s28_class "$S28_L")"
  LC_ALL=C grep -qiE "$S28_V215K" <<< "$S28_L" || S28_K_BAD="$S28_K_BAD [v2.15.0 passes it] $S28_B;"
  [[ "$S28_C" == "a high-entropy value on a secret-named key" ]] || S28_K_BAD="$S28_K_BAD [want refused, got $S28_C] $S28_B;"
done < "$SUITE_ROOT/test/fixtures/scan-corpus-0228.txt"
if [[ "$S28_NK" -eq 7 && -z "$S28_K_BAD" ]]; then
  ok "0241 rows 20 and 103: a path or dotted value with a part that reads as a literal is refused, as v2.15.0 refuses it ($S28_NK lines)"
else bad "0241 rows 20 and 103: a path or dotted value with a part that reads as a literal is refused, as v2.15.0 refuses it" "$S28_NK lines read; wrong:$S28_K_BAD"; fi
# THE REFERENCE SENTENCE BOTH WAYS: the "refname" list, a reference whose parts read as names passes and one with a
# part that reads as a literal is refused as a literal.
S28_N_BAD=""; S28_NN=0
while IFS=$'\t' read -r S28_K S28_A S28_B; do
  [[ "$S28_K" == refname ]] || continue
  S28_L="${S28_B//~~/}"; S28_NN=$((S28_NN + 1)); S28_C="$(s28_class "$S28_L")"
  case "$S28_A" in
    pass) [[ -z "$S28_C" ]] || S28_N_BAD="$S28_N_BAD [want passed, got $S28_C] $S28_B;" ;;
    refuse) [[ "$S28_C" == "a high-entropy value on a secret-named key" ]] || S28_N_BAD="$S28_N_BAD [want refused, got $S28_C] $S28_B;" ;;
    *) S28_N_BAD="$S28_N_BAD [unknown kind $S28_A] $S28_B;" ;;
  esac
done < "$SUITE_ROOT/test/fixtures/scan-corpus-0228.txt"
if [[ "$S28_NN" -eq 6 && -z "$S28_N_BAD" ]]; then
  ok "0241 the reference rule: a reference whose parts read as names passes, one with a part that reads as a literal is refused ($S28_NN lines)"
else bad "0241 the reference rule: a reference whose parts read as names passes, one with a part that reads as a literal is refused" "$S28_NN lines read; wrong:$S28_N_BAD"; fi
# THROUGH THE HOOK: the refusal names the class and never the value, at commit, with the allow control
# (a reference to a secret commits).
S28_I="$S28/i"
if s28_inst "$S28_I"; then
  mkdir -p "$S28_I/src"
  printf 'const t = process.env.%s;\n' "$(sx_join GITHUB _TOK EN)" > "$S28_I/src/ok.js"; git -C "$S28_I" add src/ok.js
  if git -C "$S28_I" commit -qm "a reference" > "$S28/ok.out" 2>&1; then
    printf 'const k = "%s%s";\n' "AKIA" "QQQQZZZZ12345678" > "$S28_I/src/k.js"; git -C "$S28_I" add src/k.js
    git -C "$S28_I" commit -qm "a key" > "$S28/k.out" 2>&1; S28_RC=$?
    if [[ "$S28_RC" -ne 0 ]] && grep -q 'SLH-SECRET' "$S28/k.out" && grep -q 'an AWS access key id' "$S28/k.out" && ! grep -q 'QQQQZZZZ' "$S28/k.out"; then
      ok "0228 M15 hook: a reference to a secret commits; an AWS key id is refused SLH-SECRET naming its class and not its value"
    else bad "0228 M15 hook: a reference commits and a key id is refused naming its class" "rc=$S28_RC $(tr '\n' ' ' < "$S28/k.out" | cut -c1-300)"; fi
  else bad "0228 M15 hook: a reference to a secret commits" "$(tr '\n' ' ' < "$S28/ok.out" | cut -c1-300)"; fi
else bad "0228 M15 hook: fixture" "the stamp did not build: $(tail -3 "$S28_I.stamp.log" | tr '\n' ' ')"; fi
# A SECOND URL ON THE LINE, THROUGH THE HOOK (spec 0237, fix round 1, the leg's F1): a port-and-path
# URL before a URL carrying a password, on one line with no blank (minified JSON), is refused at
# commit; the twin without the later password commits, as does the 2.18.0 dev-server URL alone.
S28_U="$S28/u"; S28_UP="$(sx_join Xq7v R2mN 9pL4)"
if s28_inst "$S28_U"; then
  mkdir -p "$S28_U/src"
  printf 'const u = "http://localhost:5173/@vite/client";\n' > "$S28_U/src/dev.js"
  printf '{"dev":"http://localhost:5173/","db":"postgres://db.example/app"}\n' > "$S28_U/src/twin.json"
  git -C "$S28_U" add src >/dev/null 2>&1
  if git -C "$S28_U" commit -qm "allow twins" > "$S28/u-ok.out" 2>&1; then
    ok "0237 F1 hook control: a port-and-path URL with @ in its path, and a second URL with no password after a port, commit"
  else bad "0237 F1 hook control: a port-and-path URL with @ in its path, and a second URL with no password after a port, commit" "$(tr '\n' ' ' < "$S28/u-ok.out" | cut -c1-300)"; fi
  printf '{"dev":"http://localhost:5173/","db":"postgres://app:%s@db.example/app"}\n' "$S28_UP" > "$S28_U/src/both.json"
  git -C "$S28_U" add src/both.json >/dev/null 2>&1
  git -C "$S28_U" commit -qm "both" > "$S28/u-both.out" 2>&1; S28_RC=$?
  if [[ "$S28_RC" -ne 0 ]] && grep -q 'SLH-SECRET' "$S28/u-both.out" && grep -q 'a URL carrying a password' "$S28/u-both.out"; then
    ok "0237 F1 hook: a URL carrying a password after a port-and-path URL on the same line is refused SLH-SECRET at commit"
  else bad "0237 F1 hook: a URL carrying a password after a port-and-path URL on the same line is refused SLH-SECRET at commit" "rc=$S28_RC $(tr '\n' ' ' < "$S28/u-both.out" | cut -c1-300)"; fi
else bad "0237 F1 hook: fixture" "the stamp did not build: $(tail -3 "$S28_U.stamp.log" | tr '\n' ' ')"; fi
# A DIGIT PASSWORD AND THEN ? OR #, THROUGH THE HOOKS (spec 0237, fix round 6, leg 7 F3 and F4, C54 6a): each of
# F3's two payloads and F4's "?" and "#" spellings is refused SLH-SECRET at commit, and again at push when the commit
# went in with the hooks skipped (a feature branch, so the trunk audit is not what refuses); the dev-server URL and a port with a "/?" query or a "/#" fragment commit and push.
S28_W="$WORK/s28w"
if s28_inst "$S28_W" && git init -q --bare "$S28_W.git"; then
  git -C "$S28_W" remote add origin "$S28_W.git"; git -C "$S28_W" push -q --no-verify origin main >/dev/null 2>&1
  git -C "$S28_W" checkout -q -b feat/r6
  mkdir -p "$S28_W/src"
  printf 'a = "http://localhost:5173/@vite/client"\nb = "http://localhost:5173/?x=1"\nc = "http://localhost:5173/#top"\n' > "$S28_W/src/ok.txt"
  git -C "$S28_W" add src/ok.txt >/dev/null 2>&1; S28_WC=0; S28_WP=0
  git -C "$S28_W" commit -qm "dev urls" > "$S28/w-ok.out" 2>&1 || S28_WC=$?
  git -C "$S28_W" push -q origin feat/r6 >> "$S28/w-ok.out" 2>&1 || S28_WP=$?
  if [[ "$S28_WC" -eq 0 && "$S28_WP" -eq 0 ]]; then
    ok "0237 r6 F3/F4 hook control: the dev-server URL and a port with a /? query or a /# fragment commit and push"
  else bad "0237 r6 F3/F4 hook control: the dev-server URL and a port with a /? query or a /# fragment commit and push" "commit rc=$S28_WC push rc=$S28_WP $(tr '\n' ' ' < "$S28/w-ok.out" | cut -c1-300)"; fi
  S28_WN=0
  for S28_WU in "postgres://admin:$(sx_join 2024 '#Summ' 'er!x')@db.internal/app" "postgres://admin:$(sx_join '9?Kq8v' T2mLx)@db.internal/app" \
                "postgres://app:$(sx_join '2024#Xk9q' Lm2Pz)@db.internal:5432/app" "mysql://root:$(sx_join '9?Lm2x' Qw8Rt)@db.internal:3306/app"; do
    S28_WN=$((S28_WN + 1)); printf 'u = "%s"\n' "$S28_WU" > "$S28_W/src/u$S28_WN.txt"; git -C "$S28_W" add "src/u$S28_WN.txt" >/dev/null 2>&1
    S28_WC=0; git -C "$S28_W" commit -qm "u$S28_WN" > "$S28/w-c$S28_WN.out" 2>&1 || S28_WC=$?
    if [[ "$S28_WC" -ne 0 ]] && grep -q 'SLH-SECRET' "$S28/w-c$S28_WN.out" && grep -q 'a URL carrying a password' "$S28/w-c$S28_WN.out"; then
      ok "0237 r6 F3/F4 hook: payload $S28_WN (a digit password and then ? or #) is refused SLH-SECRET at commit"
    else bad "0237 r6 F3/F4 hook: payload $S28_WN (a digit password and then ? or #) is refused SLH-SECRET at commit" "rc=$S28_WC $(tr '\n' ' ' < "$S28/w-c$S28_WN.out" | cut -c1-300)"; fi
    git -C "$S28_W" add "src/u$S28_WN.txt" >/dev/null 2>&1; git -C "$S28_W" -c core.hooksPath=/dev/null commit -qm "u$S28_WN" >/dev/null 2>&1
    S28_WP=0; git -C "$S28_W" push -q origin feat/r6 > "$S28/w-p$S28_WN.out" 2>&1 || S28_WP=$?
    if [[ "$S28_WP" -ne 0 ]] && grep -q 'SLH-SECRET' "$S28/w-p$S28_WN.out"; then
      ok "0237 r6 F3/F4 hook: payload $S28_WN, committed with the hooks skipped, is refused SLH-SECRET at push"
    else bad "0237 r6 F3/F4 hook: payload $S28_WN, committed with the hooks skipped, is refused SLH-SECRET at push" "rc=$S28_WP $(tr '\n' ' ' < "$S28/w-p$S28_WN.out" | cut -c1-300)"; fi
    git -C "$S28_W" reset -q --hard origin/feat/r6 >/dev/null 2>&1
  done
else bad "0237 r6 F3/F4 hook: fixture" "the stamp or the remote did not build: $(tail -3 "$S28_W.stamp.log" | tr '\n' ' ')"; fi
fi
# <<< SHARD-END secret-scan-0228

# >>> SHARD-BEGIN secret-scan-comma-0266 tier=push cost=1
if shard_region secret-scan-comma-0266; then
# A TAB between a quoted name and its comma, which the corpus cannot carry in its tab-separated lines: refused as the
# unspaced call is, and a call naming a secret word with a short value passes.
S28_V='Zq8xK2mP''9vL4nR7tW3yB'; S28_B=""
S28_C="$(s28_class "set('api_key'"$'\t'", '$S28_V')")"; [[ "$S28_C" == "a high-entropy value on a secret-named key" ]] || S28_B="$S28_B [tab: got $S28_C]"
S28_C="$(s28_class "set(\"api_key\""$'\t'" , \"$S28_V\")")"; [[ "$S28_C" == "a high-entropy value on a secret-named key" ]] || S28_B="$S28_B [tab and blank: got $S28_C]"
S28_C="$(s28_class "set('api_key'"$'\t'", 'yes')")"; [[ -z "$S28_C" ]] || S28_B="$S28_B [short value: got $S28_C]"
if [[ -z "$S28_B" ]]; then ok "0266 scan comma: a tab between a quoted secret name and its comma is read as the unspaced call is, and a short value passes"
else bad "0266 scan comma: a tab between a quoted secret name and its comma is read as the unspaced call is" "$S28_B"; fi
fi; shard_region_end
# <<< SHARD-END secret-scan-comma-0266

# >>> SHARD-BEGIN secret-scan-shapes-0266-r2 tier=push cost=5
if shard_region secret-scan-shapes-0266-r2; then
# THE SHAPES AS THE HOOK HANDS THEM OVER: each added line reaches the class reader with the "+" git gives it, so a
# reading that holds only at the start of a bare line is read here the way a commit reads it. The four shapes of the
# second fix round, each with its guard.
S28_V='aB3xK9mQ''2zL7pR4tW8vY1cN6'; S28_W="T0123456""7/B01234567/$S28_V"; S28_K="a high-entropy value on a secret-named key"
S28_H="a Slack webhook address"; S28_B=""
for S28_T in "$S28_H|{\"url\": \"https:\\/\\/hooks.sl""ack.com\\/services\\/${S28_W//\//\\/}\"}" \
  "$S28_H|url = \"https://HOOKS.SL""ACK.COM/services/$S28_W\"" "$S28_H|url = \"https://hooks.sl""ack.com:443/services/$S28_W\"" \
  "$S28_K|tokenProd = \"$S28_V\"" "$S28_K|const apiKeyProd = \"$S28_V\";" "$S28_K|password [32] = \"$S28_V\"" \
  "$S28_K|char token [32] = \"$S28_V\";" "$S28_K|password[ 32 ] = \"$S28_V\"" "$S28_K|apiKey, other := \"$S28_V\", \"x\"" \
  "$S28_K|    apiKey, other := \"$S28_V\", \"x\"" "$S28_K|const apiKey, other = \"$S28_V\", \"x\"" \
  "|apiKey, err := os.LookupEnv(\"API_KEY\")" "|tokenizer = \"$S28_V\"x" "|token [link]: \"see the notes\"" \
  "|see https://hooks.sl""ack.com/services/YOUR/WEBHOOK/URL"; do
  S28_C="$(s28_class "${S28_T#*|}")"; [[ "$S28_C" == "${S28_T%%|*}" ]] || S28_B="$S28_B [${S28_T#*|}: want ${S28_T%%|*}, got $S28_C]"
done
if [[ -z "$S28_B" ]]; then ok "0266 scan shapes: each new shape is read with the diff marker before it, as the hook hands it over, and each guard passes"
else bad "0266 scan shapes: each new shape is read with the diff marker before it, as the hook hands it over" "$S28_B"; fi
fi; shard_region_end
# <<< SHARD-END secret-scan-shapes-0266-r2

# >>> SHARD-BEGIN secret-scan-commit-0266-r3 tier=slow cost=100
if shard_region secret-scan-commit-0266-r3; then
# EVERY CORPUS SHAPE THROUGH A REAL COMMIT. The corpus loop above hands each line to the class reader as bare text; a
# commit hands the reader the added lines as git gives them, each with its "+", and a line that the reader reads only
# bare passes the commit. So each corpus line is also committed alone through the stamped pre-commit of a scratch
# instance, and refused or passed is compared with the corpus's own expectation (a "crlf" line with CR LF ends,
# "@NL@" a line break). Each line that reads differently through the commit than through the reader is named.
S28X="$WORK/s28x"; mkdir -p "$S28X"; S28X_BAD=""; S28X_N=0; S28X_NB=0
if s28_inst "$S28X/i"; then
  git -C "$S28X/i" config core.autocrlf false
  while IFS=$'\t' read -r S28_K S28_A S28_B S28_D; do
    case "$S28_K" in pass) S28X_W=PASS; S28X_L="${S28_A//~~/}"; S28X_L="${S28X_L//@NL@/$'\n'}"$'\n' ;;
      refuse) S28X_W=REFUSE; S28X_L="${S28_B//~~/}"; S28X_L="${S28X_L//@NL@/$'\n'}"$'\n' ;;
      crlf) if [[ "$S28_A" == pass ]]; then S28X_W=PASS; S28X_L="${S28_B//~~/}"; else S28X_W=REFUSE; S28X_L="${S28_D//~~/}"; fi
        S28X_L="${S28X_L//@NL@/$'\r\n'}"$'\r\n' ;;
      *) continue ;; esac
    S28X_N=$((S28X_N + 1)); printf '%s' "$S28X_L" > "$S28X/i/c.txt"; git -C "$S28X/i" add c.txt >/dev/null 2>&1
    S28X_O="$(git -C "$S28X/i" commit -qm "docs: s28x $S28X_N" 2>&1)" && S28X_G=PASS || S28X_G=REFUSE
    [[ "$S28X_G" == PASS || "$S28X_O" == *SLH-SECRET* ]] || S28X_G="OTHER $(printf '%s' "$S28X_O" | grep -o '\[SLH-[A-Z-]*\]' | head -n 1)"
    [[ "$S28X_G" == PASS ]] || git -C "$S28X/i" reset -q HEAD -- c.txt >/dev/null 2>&1
    if [[ "$S28X_G" != "$S28X_W" ]]; then S28X_NB=$((S28X_NB + 1))
      S28X_BAD="$S28X_BAD [$S28_K, want $S28X_W, the commit $S28X_G, the reader '$(s28_class "${S28X_L%$'\n'}")'] ${S28X_L//[$'\r\n']/|};"; fi
  done < "$SUITE_ROOT/test/fixtures/scan-corpus-0228.txt"
  if [[ "$S28X_N" -ge 250 && -z "$S28X_BAD" ]]; then ok "0266 scan through a commit: all $S28X_N corpus lines are refused or passed by a real commit as the corpus expects"
  else bad "0266 scan through a commit: every corpus line is refused or passed by a real commit as the corpus expects" "$S28X_N lines committed, $S28X_NB differing:$S28X_BAD"; fi
else bad "0266 scan through a commit: fixture" "the stamp did not build: $(tail -3 "$S28X/i.stamp.log" | tr '\n' ' ')"; fi
fi; shard_region_end
# <<< SHARD-END secret-scan-commit-0266-r3

# >>> SHARD-BEGIN emdash-switch-0228 tier=slow cost=35
if shard_region emdash-switch-0228; then
# M16 (spec 0228): the em-dash scan is a switch, scans.emdash in .claude/sdd.json, read with the exclusion
# set from the same copy. On it refuses and names the key; off and absent it commits; a value that is not a
# boolean is refused SLH-SCAN-SWITCH-SHAPE; an unknown key under scans switches no scan off.
S28E="$WORK/s28e"; mkdir -p "$S28E"; S28E_D="$(printf 'x \342\200\224 y')"
s28e_try() { # s28e_try <tag> <jq edit of sdd.json> <file text> : prints the commit's rc and its output
  local i="$S28E/$1"
  s28_inst "$i" || { printf 'nofixture'; return; }
  jq "$2" "$i/.claude/sdd.json" > "$i.s" && mv "$i.s" "$i/.claude/sdd.json"
  git -C "$i" add .claude/sdd.json && git -C "$i" -c core.hooksPath=/dev/null commit -qm cfg >/dev/null 2>&1
  mkdir -p "$i/src"; printf '%s\n' "$3" > "$i/src/a.txt"; git -C "$i" add src/a.txt
  git -C "$i" commit -qm t > "$i.out" 2>&1; printf '%s ' "$?"; tr '\n' ' ' < "$i.out"
}
S28E_ON="$(s28e_try on '.scans = {emdash: true}' "$S28E_D")"
S28E_OFF="$(s28e_try off '.scans = {emdash: false}' "$S28E_D")"
S28E_AB="$(s28e_try absent 'del(.scans)' "$S28E_D")"
S28E_SH="$(s28e_try shape '.scans = {emdash: "yes"}' "$S28E_D")"
S28E_SCN="$(s28e_try secret '.scans = {secret: false}' "const k = \"AKIA$(printf 'QQQQZZZZ')12345678\";")"
if [[ "$S28E_ON" != 0\ * && "$S28E_ON" == *SLH-EMDASH*"scans.emdash to true"* ]]; then ok "0228 M16 on: scans.emdash true refuses an em-dash and names the key"
else bad "0228 M16 on: scans.emdash true refuses an em-dash and names the key" "$(printf '%s' "$S28E_ON" | cut -c1-240)"; fi
if [[ "$S28E_OFF" == 0\ * && "$S28E_AB" == 0\ * ]]; then ok "0228 M16 off and absent: an em-dash commits with scans.emdash false and with no scans key"
else bad "0228 M16 off and absent: an em-dash commits" "off [$(printf '%s' "$S28E_OFF" | cut -c1-160)] absent [$(printf '%s' "$S28E_AB" | cut -c1-160)]"; fi
if [[ "$S28E_SH" != 0\ * && "$S28E_SH" == *SLH-SCAN-SWITCH-SHAPE* ]]; then ok "0228 M16 shape: a scans.emdash that is not a boolean is refused SLH-SCAN-SWITCH-SHAPE"
else bad "0228 M16 shape: a non-boolean switch is refused SLH-SCAN-SWITCH-SHAPE" "$(printf '%s' "$S28E_SH" | cut -c1-240)"; fi
if [[ "$S28E_SCN" != 0\ * && "$S28E_SCN" == *SLH-SECRET* ]]; then ok "0228 M16 secret: \"scans\": {\"secret\": false} switches nothing off, a key is still refused"
else bad "0228 M16 secret: an unknown scans key switches nothing off" "$(printf '%s' "$S28E_SCN" | cut -c1-240)"; fi
# THE STAMP'S ANSWER: written either way, the golden rule's line following it.
s28_inst "$S28E/yes" "emdash_scan=yes" && s28_inst "$S28E/no"
if [[ "$(jq -c .scans "$S28E/yes/.claude/sdd.json")" == '{"emdash":true}' && "$(jq -c .scans "$S28E/no/.claude/sdd.json")" == '{"emdash":false}' ]] \
   && grep -q '^1\. No em-dashes in files you write here' "$S28E/yes/CLAUDE.md" && grep -q '^1\. Punctuation follows' "$S28E/no/CLAUDE.md" \
   && ! grep -q '{{IF:' "$S28E/yes/CLAUDE.md" "$S28E/no/CLAUDE.md"; then
  ok "0228 M16 stamp: emdash_scan=yes and its absence write scans.emdash true and false, and stamp the golden rule that matches"
else bad "0228 M16 stamp: the answer writes scans.emdash both ways with the matching golden rule" "yes $(jq -c .scans "$S28E/yes/.claude/sdd.json" 2>&1) no $(jq -c .scans "$S28E/no/.claude/sdd.json" 2>&1)"; fi
# THE UPGRADE (Q2 (ii)): an instance recorded below 2.17.0 with no scans key is told, then written true, and
# once the key is committed the scan refuses there as it did before the upgrade.
S28E_U="$S28E/up"
if s28_inst "$S28E_U"; then
  jq 'del(.scans) | .plugin.version = "2.16.0"' "$S28E_U/.claude/sdd.json" > "$S28E_U.s" && mv "$S28E_U.s" "$S28E_U/.claude/sdd.json"
  git -C "$S28E_U" add -A && git -C "$S28E_U" -c core.hooksPath=/dev/null commit -qm old >/dev/null 2>&1
  S28E_R1="$(bash "$ROOT/scripts/refresh-instance.sh" "$S28E_U" 2>&1)"
  bash "$ROOT/scripts/refresh-instance.sh" --apply "$S28E_U" > "$S28E_U.ref" 2>&1
  git -C "$S28E_U" add -A && git -C "$S28E_U" -c core.hooksPath=/dev/null commit -qm migrate >/dev/null 2>&1
  mkdir -p "$S28E_U/src"; printf '%s\n' "$S28E_D" > "$S28E_U/src/d.txt"; git -C "$S28E_U" add src/d.txt
  S28E_RC=0; git -C "$S28E_U" commit -qm d > "$S28E_U.out" 2>&1 || S28E_RC=$?
  if [[ "$S28E_R1" == *'--apply writes "scans": {"emdash": true}'* && "$(jq -c .scans "$S28E_U/.claude/sdd.json")" == '{"emdash":true}' ]] \
     && grep -q 'wrote "scans"' "$S28E_U.ref" && [[ "$S28E_RC" -ne 0 ]] && grep -q SLH-EMDASH "$S28E_U.out"; then
    ok "0228 M16 upgrade: the report names the pending write, --apply writes scans.emdash true, and the committed key keeps the scan refusing"
  else bad "0228 M16 upgrade: named, written, and refusing after the commit" "report [$(grep -c 'apply writes "scans"' <<< "$S28E_R1")] key [$(jq -c .scans "$S28E_U/.claude/sdd.json")] rc=$S28E_RC"; fi
else bad "0228 M16 upgrade: fixture" "the stamp did not build"; fi
fi
# <<< SHARD-END emdash-switch-0228

# >>> SHARD-BEGIN powershell-0228 tier=push cost=1
if shard_region powershell-0228; then
# M23 (spec 0228): the stamped settings run the bypass deny on the host's PowerShell tool as on Bash. The
# matcher test reads a new instance's settings as the harness reads an alternation; each spelled-bypass class, fed as a
# PowerShell payload, draws the Bash answer, and a plain chain draws nothing. What a real PowerShell call does
# on Windows is the PC's reading, not this case's.
S28P_M="$(jq -r '[.hooks.PreToolUse[] | select(any(.hooks[]; .command | test("bypass-deny"))) | .matcher] | .[0] // ""' "$STAMP_TARGET/.claude/settings.json" 2>/dev/null)"
if printf 'PowerShell\nBash\n' | awk -v m="$S28P_M" 'BEGIN { n = split(m, a, "|"); for (i = 1; i <= n; i++) w[a[i]] = 1 } !($0 in w) { bad = 1 } END { exit bad }'; then
  ok "0228 M23 matcher: the stamped bypass deny's matcher ($S28P_M) names both Bash and PowerShell"
else bad "0228 M23 matcher: the stamped bypass deny's matcher names both Bash and PowerShell" "matcher [$S28P_M]"; fi
s28p_code() { # s28p_code <command> : the bypass deny's code for a PowerShell payload, or allow
  jq -nc --arg c "$1" '{tool_name: "PowerShell", hook_event_name: "PreToolUse", tool_input: {command: $c}}' \
    | hook_in "$PWD" | bash "$ROOT/templates/hooks/bypass-deny.sh" 2>/dev/null | jq -r '.setlistAdvisory.code // "allow"' 2>/dev/null || printf 'allow'
}
S28P_BAD=""
for S28P_P in "CM-BYPASS-SPELLED|git commit --no-verify -m x" "CM-BYPASS-SPELLED|git commit -n -m x" \
              "CM-HOOKSPATH-MOVED|git -c core.hooksPath=/dev/null commit -m x" "CM-BYPASS-SPELLED|SETLIST_SKIP_HOOKS=1 git push" \
              "allow|Set-Location src; git commit -m x; git push"; do
  S28P_G="$(s28p_code "${S28P_P#*|}")"; [[ "${S28P_G:-allow}" == "${S28P_P%%|*}" ]] || S28P_BAD="$S28P_BAD [${S28P_P#*|}: ${S28P_G:-allow}]"
done
if [[ -z "$S28P_BAD" ]]; then ok "0228 M23 classes: each spelled bypass fed as a PowerShell payload draws the Bash answer, and the plain chain draws nothing"
else bad "0228 M23 classes: each spelled bypass on a PowerShell payload draws the Bash answer" "$S28P_BAD"; fi
fi
# <<< SHARD-END powershell-0228

# >>> SHARD-BEGIN audit-interface-0228 tier=push cost=3
if shard_region audit-interface-0228; then
# A4, S3.3 (spec 0228): the audit's interface is the one the library it read declares, never one the caller
# exported. A library copy that declares none, read with SLH_LIB_INTERFACE=4 in the environment, is refused
# SLH-AUDIT-LIBRARY at exit 2; the real library with the same variable exported is not.
S28A="$WORK/s28a"; mkdir -p "$S28A/p"
cp -R "$ROOT/scripts" "$ROOT/templates" "$S28A/p/"
grep -v '^SLH_LIB_INTERFACE=' "$ROOT/templates/git-hooks/setlist-hook-lib.sh" > "$S28A/p/templates/git-hooks/setlist-hook-lib.sh"
if s28_inst "$S28A/i"; then
  S28A_RC=0; SLH_LIB_INTERFACE=4 bash "$S28A/p/scripts/trunk-audit.sh" "$S28A/i" > "$S28A/bad.out" 2>&1 || S28A_RC=$?
  S28A_RC2=0; SLH_LIB_INTERFACE=4 bash "$ROOT/scripts/trunk-audit.sh" "$S28A/i" > "$S28A/ok.out" 2>&1 || S28A_RC2=$?
  if [[ "$S28A_RC" -eq 2 ]] && grep -q 'SLH-AUDIT-LIBRARY' "$S28A/bad.out" && ! grep -q 'SLH-AUDIT-LIBRARY' "$S28A/ok.out"; then
    ok "0228 S3.3: an exported SLH_LIB_INTERFACE does not stand in for a library that declares none; the real library reads as before"
  else bad "0228 S3.3: an exported SLH_LIB_INTERFACE does not stand in for a library that declares none" "planted rc=$S28A_RC $(head -c 200 "$S28A/bad.out" | tr '\n' ' ') | control rc=$S28A_RC2 $(grep -c SLH-AUDIT-LIBRARY "$S28A/ok.out")"; fi
else bad "0228 S3.3: fixture" "the stamp did not build"; fi
fi
# <<< SHARD-END audit-interface-0228

# >>> SHARD-BEGIN role-lint-0228 tier=push cost=4
if shard_region role-lint-0228; then
# A5, S3.18 and S3.28 (spec 0228): the stamp refuses a role over a directory it or git owns, pathspec magic
# and an unexpanded variable, each by name with nothing written; a nested role stamps as before.
S28L="$WORK/s28l"; mkdir -p "$S28L"; S28L_BAD=""; S28L_N=0
for S28L_R in .githooks .git/hooks specs .claude/x ':(top)x' '$HOME'; do
  S28L_N=$((S28L_N + 1)); printf "$S28_ANS" > "$S28L/a$S28L_N"; printf 'src_role=%s\n' "$S28L_R" >> "$S28L/a$S28L_N"
  S28L_RC=0; bash "$ROOT/scripts/stamp.sh" "$S28L/a$S28L_N" "$S28L/t$S28L_N" > "$S28L/o$S28L_N" 2>&1 || S28L_RC=$?
  [[ "$S28L_RC" -ne 0 && ! -e "$S28L/t$S28L_N/.claude" ]] && grep -q 'Nothing has been written' "$S28L/o$S28L_N" || S28L_BAD="$S28L_BAD [$S28L_R rc=$S28L_RC]"
done
printf "$S28_ANS" > "$S28L/ok"; printf 'src_role=src/app\n' >> "$S28L/ok"
S28L_RC=0; bash "$ROOT/scripts/stamp.sh" "$S28L/ok" "$S28L/tok" > "$S28L/ook" 2>&1 || S28L_RC=$?
if [[ -z "$S28L_BAD" && -f "$S28L/tok/.claude/sdd.json" && "$(jq -r '.roles.src' "$S28L/tok/.claude/sdd.json")" == src/app ]]; then
  ok "0228 role lint: six roles the hooks would misread are refused by name with nothing written; src/app stamps"
else bad "0228 role lint: six misread roles refused, src/app stamped" "accepted or unnamed:$S28L_BAD; control rc=$S28L_RC"; fi
fi
# <<< SHARD-END role-lint-0228

# >>> SHARD-BEGIN board-names-0228 tier=push cost=3
if shard_region board-names-0228; then
# D4 (spec 0228): the board reads the trunk's spec list NUL-separated, so a spec whose name git quotes (here a
# double quote) is listed, beside a plain one. A double quote cannot be a Windows file name, so the case is
# bound to a platform that can hold it.
case "${OSTYPE:-}" in
  msys*|cygwin*) skip "0228 D4 board: SKIPPED BY NAME on $OSTYPE, where a file name cannot carry a double quote" ;;
  *)
    S28B="$WORK/s28b"
    if s28_inst "$S28B"; then
      printf 'Status: ACTIVE\n' > "$S28B/specs/0007-say-\"hi\".md"; printf 'Status: ACTIVE\n' > "$S28B/specs/0008-plain.md"
      git -C "$S28B" add -A && git -C "$S28B" -c core.hooksPath=/dev/null commit -qm specs >/dev/null 2>&1
      S28B_OUT="$(bash "$ROOT/scripts/board.sh" --offline --dir "$S28B" 2>&1)"
      if [[ "$S28B_OUT" == *"0007-say-"* && "$S28B_OUT" == *"0008-plain"* ]]; then
        ok "0228 D4 board: a spec whose name git quotes is listed beside a plain one"
      else bad "0228 D4 board: a spec whose name git quotes is listed beside a plain one" "$(grep -E '000[78]' <<< "$S28B_OUT" | tr '\n' ' ' | cut -c1-200)"; fi
    else bad "0228 D4 board: fixture" "the stamp did not build"; fi
    ;;
esac
fi
# <<< SHARD-END board-names-0228

# >>> SHARD-BEGIN version-down-words-0228 tier=push cost=8
if shard_region version-down-words-0228; then
# D9, S3.14 (spec 0228): the merge-time SLH-VERSION-DOWN report names a stamp out of the one grammar as what it
# is, as the audit does, and keeps "lower than" for a readable stamp that compares lower.
S28V="$WORK/s28v"; mkdir -p "$S28V"
s28v_merge() { # s28v_merge <tag> <version written on the side branch> : the merge's output
  local i="$S28V/$1"
  s28_inst "$i" || { printf 'nofixture'; return; }
  git -C "$i" checkout -q -b side
  jq --arg v "$2" '.plugin.version = $v' "$i/.claude/sdd.json" > "$i.s" && mv "$i.s" "$i/.claude/sdd.json"
  git -C "$i" add .claude/sdd.json && git -C "$i" -c core.hooksPath=/dev/null commit -qm side >/dev/null 2>&1
  git -C "$i" checkout -q main && git -C "$i" merge --no-ff -m m side 2>&1
}
S28V_BAD="$(s28v_merge bad abc)"; S28V_LOW="$(s28v_merge low 1.0)"
if [[ "$S28V_BAD" == *SLH-VERSION-DOWN*"which is not two or three plain numbers, under"* && "$S28V_BAD" != *"lower than"* && "$S28V_LOW" == *SLH-VERSION-DOWN*"lower than"* ]]; then
  ok "0228 S3.14: a merge writing a stamp out of the grammar is named so, and a lower readable stamp still reads lower than"
else bad "0228 S3.14: an out-of-grammar stamp named as such, a lower one as lower than" "bad [$(grep -o 'SLH-VERSION-DOWN.\{0,140\}' <<< "$S28V_BAD" | head -1)] low [$(grep -o 'SLH-VERSION-DOWN.\{0,120\}' <<< "$S28V_LOW" | head -1)]"; fi
fi
# <<< SHARD-END version-down-words-0228

# >>> SHARD-BEGIN diagram-names-0228 tier=push cost=3
if shard_region diagram-names-0228; then
# D5 (spec 0228): the audit hands slh_diagram_touched one name a line with a newline inside a name shown as ?,
# so a "no impact" close that touched a diagram named across a newline names it whole in diagram-undeclared,
# where it was named by its first line. Shard 17's fixture helpers; a newline in an index path is refused
# by Git for Windows, so the case is bound to a platform that can hold it.
case "${OSTYPE:-}" in
  msys*|cygwin*) skip "0228 D5: SKIPPED BY NAME on $OSTYPE, Git for Windows refuses a newline in an index path" ;;
  *)
S28G="$WORK/s28g"; dg_fixture "$S28G"; dg_arm "$S28G"
printf 'x\n' >> "$S28G/src/auth/main.txt"
{ printf 'Shows: x\nAltitude: L2\nSynced by: spec 0001\nEncodes: y\n\n```mermaid\nflowchart TB\n'
  printf '  a["src/auth"] %%%%%% spec 0001\n```\n'; } > "$S28G/docs/diagrams/components/la"$'\n'"yers.md"
dg_stage_close "$S28G" 'Architecture diagram: no impact'
git -C "$S28G" -c core.hooksPath=/dev/null commit -qm "close 0001, no impact, a diagram named across a newline" >/dev/null 2>&1
S28G_OUT="$(bash "$ROOT/scripts/trunk-audit.sh" "$S28G" 2>&1)"
if [[ "$S28G_OUT" == *'diagram-undeclared("docs/diagrams/components/la?yers.md")'* ]]; then
  ok "0228 D5: a no-impact close touching a diagram named across a newline names it whole in diagram-undeclared"
else bad "0228 D5: a diagram named across a newline is named whole in diagram-undeclared" "$(grep -o 'diagram-undeclared[^ ]*' <<< "$S28G_OUT" | head -2 | tr '\n' ' ')"; fi
  ;;
esac
fi
# <<< SHARD-END diagram-names-0228

# >>> SHARD-BEGIN plugin-root-skew-0228 tier=push cost=8
if shard_region plugin-root-skew-0228; then
# E10, S6.9 (spec 0228): the boundary LIMITATIONS.md's escape bullet names, exercised. pre-push finds the
# trunk audit through CLAUDE_PLUGIN_ROOT before the instance's own copy, so a shell that sets it to a
# directory holding its own scripts/trunk-audit.sh runs that script; with it unset the stamped copy runs.
S28K="$WORK/s28k"; mkdir -p "$S28K/plant/scripts"
printf '#!/usr/bin/env bash\necho S28-PLANTED-AUDIT >&2\nexit 0\n' > "$S28K/plant/scripts/trunk-audit.sh"
if s28_inst "$S28K/i" && git init -q --bare "$S28K/r.git"; then
  git -C "$S28K/i" remote add origin "$S28K/r.git"
  S28K_A="$(CLAUDE_PLUGIN_ROOT="$S28K/plant" git -C "$S28K/i" push -q origin main 2>&1)"
  git -C "$S28K/i" -c core.hooksPath=/dev/null commit -q --allow-empty -m again >/dev/null 2>&1
  S28K_B="$(env -u CLAUDE_PLUGIN_ROOT git -C "$S28K/i" push -q origin main 2>&1)"
  if [[ "$S28K_A" == *S28-PLANTED-AUDIT* && "$S28K_B" != *S28-PLANTED-AUDIT* ]]; then
    ok "0228 E10: pre-push runs the audit CLAUDE_PLUGIN_ROOT names, as documented, and the stamped copy when it is unset"
  else bad "0228 E10: the CLAUDE_PLUGIN_ROOT skew reads as documented" "set [$(printf '%s' "$S28K_A" | tail -2 | tr '\n' ' ' | cut -c1-160)] unset [$(printf '%s' "$S28K_B" | tail -2 | tr '\n' ' ' | cut -c1-160)]"; fi
else bad "0228 E10: fixture" "the instance or the remote did not build"; fi
fi
# <<< SHARD-END plugin-root-skew-0228

# >>> SHARD-BEGIN refresh-lines-0228 tier=push cost=4
if shard_region refresh-lines-0228; then
S28R="$WORK/s28r"; mkdir -p "$S28R"
# V2 (spec 0228): a recorded version refresh cannot read is the instance's text, so the refusal prints it
# through the printer family: no ESC and no bidi control reaches the terminal, and the refusal stands.
S28R_I="$S28R/v2"
if s28_inst "$S28R_I"; then
  jq --arg v "$(printf '2.15.0\033[31m\342\200\256X')" '.plugin.version = $v' "$S28R_I/.claude/sdd.json" > "$S28R/v2.s" && mv "$S28R/v2.s" "$S28R_I/.claude/sdd.json"
  bash "$ROOT/scripts/refresh-instance.sh" "$S28R_I" > "$S28R/v2.out" 2>&1; S28R_RC=$?
  if [[ "$S28R_RC" -ne 0 ]] && grep -q 'cannot read' "$S28R/v2.out" && ! LC_ALL=C grep -q "$(printf '\033')" "$S28R/v2.out" && ! LC_ALL=C grep -q "$(printf '\342\200\256')" "$S28R/v2.out"; then
    ok "0228 V2: refresh refuses an unreadable recorded version and prints it with no escape or bidi control"
  else bad "0228 V2: refresh refuses an unreadable recorded version and prints it with no escape or bidi control" "rc=$S28R_RC $(od -c "$S28R/v2.out" | grep -c '033\|342') raw bytes"; fi
else bad "0228 V2: fixture" "the stamp did not build"; fi
fi
# <<< SHARD-END refresh-lines-0228

# >>> SHARD-BEGIN stamp-a5-0228 tier=push cost=6
if shard_region stamp-a5-0228; then
S28R="$WORK/s28r5"; mkdir -p "$S28R"
# V3 AND V4 (spec 0228): a retrofit stamp into a linked worktree whose .githooks/ holds a foreign hook under a
# delivered name delivers none of the six, says so, and records no version, since an instance records only a
# version whose six it carries; the refresh there, over the version a stamp of 2.15.0 to 2.18.0 recorded in
# that shape (written here by hand), keeps it, and with the two versions equal its sentence draws no contrast.
S28R_O="$S28R/o"
if s28_git "$S28R_O"; then
  mkdir -p "$S28R_O/.githooks" "$S28R_O/src"; printf '#!/bin/sh\necho SCANNER >&2\nexit 1\n' > "$S28R_O/.githooks/pre-commit"; chmod +x "$S28R_O/.githooks/pre-commit"
  echo x > "$S28R_O/src/a"; git -C "$S28R_O" add -A && git -C "$S28R_O" -c core.hooksPath=/dev/null commit -qm o && git -C "$S28R_O" config core.hooksPath .githooks
  git -C "$S28R_O" worktree add -q "$S28R/wt" -b wt >/dev/null 2>&1
  printf 'project_name=S28\nstack=bash\nworking_mode=review-only\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\nmode=retrofit\nsrc_role=src\ntests_role=src\ntrunk=main\n' > "$S28R/wt.ans"
  bash "$ROOT/scripts/stamp.sh" "$S28R/wt.ans" "$S28R/wt" > "$S28R/wt.stamp" 2>&1
  S28R_V="$(jq -r '.plugin.version // "none"' "$S28R/wt/.claude/sdd.json" 2>/dev/null)"
  S28R_PV="$(bash "$SCRIPTS/plugin-version.sh" "$ROOT" 2>/dev/null)"
  if grep -q 'NONE of the hook set' "$S28R/wt.stamp" && grep -q SCANNER "$S28R/wt/.githooks/pre-commit" && [[ ! -e "$S28R/wt/.githooks/setlist-hook-lib.sh" && "$S28R_V" == none ]]; then
    ok "0228 V3: a retrofit stamp into a linked worktree over a foreign hook delivers none of the six, names it, and records no version"
  else bad "0228 V3: a retrofit stamp into a linked worktree over a foreign hook delivers none of the six, names it, and records no version" "version [$S28R_V] $(grep -c 'NONE of the hook set' "$S28R/wt.stamp") note(s)"; fi
  jq --arg v "$S28R_PV" '.plugin.version = $v' "$S28R/wt/.claude/sdd.json" > "$S28R/wt.sdd" && mv "$S28R/wt.sdd" "$S28R/wt/.claude/sdd.json"
  bash "$ROOT/scripts/refresh-instance.sh" --apply "$S28R/wt" > "$S28R/wt.ref" 2>&1; S28R_RC=$?
  S28R_L="$(grep 'SLH-VERSION-UNRECORDED' "$S28R/wt.ref")"
  if [[ "$S28R_RC" -eq 3 && "$S28R_L" == *"KEPT the version it records (\"$S28R_PV\"): "* && "$S28R_L" != *"not plugin"* ]]; then
    ok "0228 V4: with the recorded and the plugin's version equal, SLH-VERSION-UNRECORDED names the files without a contrast"
  else bad "0228 V4: with equal versions SLH-VERSION-UNRECORDED names the files without a contrast" "rc=$S28R_RC $(printf '%s' "$S28R_L" | cut -c1-200)"; fi
else bad "0228 V3 and V4: fixture" "the repository did not build"; fi
fi; shard_region_end # the last region of the last shard file closes itself, as shard 27's does
# <<< SHARD-END stamp-a5-0228
# >>> SHARD-BEGIN secret-parts-0246 tier=fast cost=8
if shard_region secret-parts-0246; then
# A PART READS AS IT WOULD READ ALONE. A part of a path or of a dotted value reads as a literal when the scan refuses it
# standing alone as the value of the same key, so a literal behind "/", "./", "~/" or a dotted name is refused as the
# bare literal is; a reference whose parts read as names still passes. Through the stamped pre-commit, one docs commit
# per line. Each literal is joined from parts, so this file carries none whole.
S46="$WORK/s46"; mkdir -p "$S46"
S46_A="$(sx_join kQxZ pLmNbVcRtYw HsJd9)"; S46_B="$(sx_join 1HCFFSng18XTEaq RBSLFslFSpyfx bAbTuMjAisB)"
s46_commit() { # s46_commit <instance> <n> <line> -> S46_RC, S46_OUT: one docs commit adding <line>
  mkdir -p "$1/docs"; printf '%s\n' "$3" > "$1/docs/s46-$2.env"; git -C "$1" add -A >/dev/null 2>&1
  S46_OUT="$(git -C "$1" commit -qm "docs: s46 $2" 2>&1)"; S46_RC=$?
  [[ "$S46_RC" -eq 0 ]] || git -C "$1" reset -q --hard HEAD >/dev/null 2>&1
}
if s28_inst "$S46/i"; then
  S46_N=0
  for S46_L in "DB_PASSWORD=$S46_A" "DB_PASSWORD=$S46_B"; do S46_N=$((S46_N + 1)); s46_commit "$S46/i" "$S46_N" "$S46_L"
    if [[ "$S46_RC" -ne 0 && "$S46_OUT" == *SLH-SECRET* ]]; then ok "0246 round 2 control: the bare literal is refused SLH-SECRET (line $S46_N)"
    else bad "0246 round 2 control: the bare literal is refused SLH-SECRET (line $S46_N)" "rc $S46_RC"; fi; done
  for S46_L in "DB_PASSWORD=/$S46_A" "DB_PASSWORD=./$S46_A" "DB_PASSWORD=~/$S46_A" "api_key = cfg.$S46_A" "DB_PASSWORD=/$S46_B"; do
    S46_N=$((S46_N + 1)); s46_commit "$S46/i" "$S46_N" "$S46_L"
    if [[ "$S46_RC" -ne 0 && "$S46_OUT" == *SLH-SECRET* ]]; then ok "0246 round 2: a literal behind a path or a dotted name is refused SLH-SECRET as the bare one is (line $S46_N)"
    else bad "0246 round 2: a literal behind a path or a dotted name is refused SLH-SECRET as the bare one is (line $S46_N)" "rc $S46_RC: $(printf '%s' "$S46_OUT" | tail -2 | tr '\n' '|' | cut -c1-200)"; fi; done
  for S46_L in 'password: /etc/app/db-pass-2024.txt' 'DB_PASSWORD=/run/secrets/db2_password' 'token = config.auth.token_v2_value' 'password_file: /run/secrets/db_password_1'; do
    S46_N=$((S46_N + 1)); s46_commit "$S46/i" "$S46_N" "$S46_L"
    if [[ "$S46_RC" -eq 0 ]]; then ok "0246 round 2 control: a reference whose parts read as names commits ($S46_L)"
    else bad "0246 round 2 control: a reference whose parts read as names commits ($S46_L)" "rc $S46_RC: $(printf '%s' "$S46_OUT" | grep -o '\[SLH-[A-Z-]*\]' | head -1)"; fi; done
else bad "0246 round 2: fixture" "the stamp did not build: $(tail -3 "$S46/i.stamp.log" | tr '\n' ' ')"; fi
# THE PARITY: for each part of sixteen characters or more, the bare value and its "/", "./", "~/" and dotted forms
# draw the same answer from the scan.
S46_P_BAD=""; S46_NP=0
for S46_P in "$S46_A" "$S46_B" "$(sx_join client_tok en_v2x)" "$(sx_join oauth2_client_sec ret_value)" abcdefghijklmnopqrst DJANGO_SECRET_KEY_VALUE; do
  S46_W="$(s28_class "DB_PASSWORD=$S46_P")"
  for S46_F in "/$S46_P" "./$S46_P" "~/$S46_P" "cfg.$S46_P"; do S46_NP=$((S46_NP + 1))
    S46_G="$(s28_class "DB_PASSWORD=$S46_F")"; [[ "$S46_G" == "$S46_W" ]] || S46_P_BAD="$S46_P_BAD [$S46_F: '$S46_G', bare '$S46_W'];"; done
done
if [[ "$S46_NP" -eq 24 && -z "$S46_P_BAD" ]]; then ok "0246 round 2 parity: a part of sixteen characters or more reads the same bare and behind /, ./, ~/ and a dotted name ($S46_NP forms)"
else bad "0246 round 2 parity: a part reads the same bare and behind a path or a dotted name" "$S46_NP forms; differing:$S46_P_BAD"; fi
fi; shard_region_end
# <<< SHARD-END secret-parts-0246
