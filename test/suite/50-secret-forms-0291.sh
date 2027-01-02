# shellcheck shell=bash
# Shard 50: the secret reader's forms and the small reads (spec 0291). Sourced by test/run-tests.sh.
#
# =============================================================================
# THE TABLE OF FORMS. Each form of a list or a call that can carry a secret is one row, with what the scan does with
# it. A form that is not in the table is not read and its line passes: those rows are here too, so none starts to be
# read, or to be refused, without its row moving. Every line reaches the reader with the "+" git puts before an added
# line. The s36_verdict, t26_* and m76_* helpers of shards 36, 26 and 46 are read here.
# =============================================================================
F91_K="$(sx_join aB3xK9mQ 2zL7pR4t W8vY1cN6)"; F91_H="$(sx_join 9f86d081 884c7d65 9a2feaa0)"
f91_read() { # f91_read: lines on stdin, each an added line without its "+" -> one line each, "refuse" or "pass"
  bash -c '. "$1/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1 || exit 9
    while IFS= read -r l; do c="$(slh_shaped_class "+$l")"; case "$?:$c" in "0:a high-entropy value on a secret-named key") echo refuse ;; 1:) echo pass ;; *) echo "unread [$c]" ;; esac; done' f91 "$ROOT"
}
f91_rows() { # f91_rows <rows: id, refuse or pass, the line; @K@ a made key, @H@ a made digest, @T@ a tab, @R@ a carriage return>: F91_BAD, each row that reads otherwise
  local id want line got lines="" n=0 i; local -a I=() W=() L=(); F91_BAD=""
  while IFS= read -r line; do # split by hand, so that a line keeps the blanks it starts with
    id="${line%% *}"; line="${line#* }"; want="${line%% *}"; line="${line#* }"
    [[ -n "$id" ]] || continue; line="${line//@K@/$F91_K}"; line="${line//@H@/$F91_H}"
    line="${line//@T@/$'\t'}"; line="${line//@R@/$'\r'}"
    I+=("$id"); W+=("$want"); L+=("$line"); lines="$lines$line"$'\n'
  done <<< "$1"
  while IFS= read -r got; do [[ "$got" == "${W[n]:-none}" ]] || F91_BAD="$F91_BAD [${I[n]:-?} $got: ${L[n]:-?}]"; n=$((n + 1)); done < <(printf '%s' "$lines" | f91_read)
  i="${#I[@]}"; [[ "$n" -eq "$i" && "$n" -gt 0 ]] || F91_BAD="$F91_BAD [$n of $i rows read]"
}

# >>> SHARD-BEGIN scan-forms-0291 tier=push cost=8
if shard_region scan-forms-0291; then
printf '\n== the secret scan: the table of list and call forms (spec 0291) ==\n'
f91_rows 'A1 refuse setdefault("API_KEY", "@K@")
A3 refuse os.Setenv(`API_KEY`, "@K@")
A3b refuse os.Setenv("API_KEY", `@K@`)
A3c refuse Set[string](`API_KEY`, "@K@")
A3d refuse os.Setenv (`API_KEY`, "@K@")
A13 refuse setdefault("API_KEY", """@K@""")'
s36_verdict "0291 A1, A3: a call whose first argument is a quoted secret name is read in each of the three quotes" "$F91_BAD"
f91_rows 'A4 refuse setdefault("API_KEY", r"@K@")
A5 refuse setdefault("API_KEY", b"@K@")
A6 refuse setdefault("API_KEY", u"@K@")
A7 refuse setdefault("API_KEY", f"@K@")
A8 refuse setdefault("API_KEY", rb"@K@")
A11 refuse setenv(L"API_KEY", L"@K@")
A12 refuse setdefault(b"API_KEY", b"@K@")
A13b refuse setdefault("API_KEY", r"""@K@""")
A4p pass set("token", r"[A-Za-z_][A-Za-z0-9_]*")
A4q pass s.setdefault("token", u"https://auth.example.com/v2/token")
A4r pass s.setdefault("token", f"/run/secrets/app2/token")
A12p pass db.run(sql`token`, "@H@")
A3p pass const k = ok ? `no token` : "@H@";
A3q pass db.Exec("INSERT INTO sessions (`token`, `oauth2_client_identifier`) VALUES (?, ?)")
A3r pass INSERT INTO sessions(`token`, `oauth2_client_identifier`) VALUES (?, ?);
A3s pass token`, user = "@H@", "x"'
s36_verdict "0291 A4 to A12: one or two letters before the quote of the value or of the name do not hide a call" "$F91_BAD"
f91_rows 'B2 refuse user,password="a","@K@"
B3 refuse user, password= "a", "@K@"
B4 refuse password,user="@K@","a"
B6 refuse user,password=("a","@K@")
B6b refuse user,password="a",b"@K@"'
s36_verdict "0291 B2 to B6: a list with no blank before its = is read" "$F91_BAD"
f91_rows 'B5 refuse (user, password) = ("a", "@K@")
B7 refuse user, password = ["bob", "@K@"]
B7b refuse user, password = ["bob", b"@K@"]
B7c refuse user, password = "a", r"""@K@"""
B7d refuse user, password = "a", b"x\"@K@"
B7e refuse user, password = "a", b"ab"+b"@K@"
B8 refuse [user, password] = ["bob", "@K@"]
B9 refuse const [user, password] = ["bob", "@K@"];
B10 refuse let [user, password] = ["bob", "@K@"]
B18 refuse let (user, password) = ("a", "@K@")
B14 refuse let other, apiKey = "x", "@K@"
B15 refuse local user, password = "a", "@K@"
B5p pass (user, token) => "x", "@H@"
B7p pass token, digest = ["@H@", "x"][0], 1'
s36_verdict "0291 B5 to B18: a bracket round the names or the values, and let or local before them, do not hide a list" "$F91_BAD"
f91_rows 'B11 refuse var other, apiKey = "x", "@K@";
B12 refuse other, api_key = "x", "@K@";
B12b refuse other, api_key = "x", "@K@"; // rotate, monthly
B13 refuse other, api_key = ("x", "@K@");
B23 refuse user, password = "a", "@K@"; x = 1'
s36_verdict "0291 B11 to B23: a semicolon after the values does not hide a list whose last value is a quoted string" "$F91_BAD"
# A LINE CAN END IN A CARRIAGE RETURN, and a tab can stand where a blank does.
f91_rows 'T1 refuse user,password="a","@K@"@R@
T2 refuse other, api_key = "x", "@K@";@R@
T3 refuse setdefault("API_KEY",@T@r"@K@")@R@
T4 refuse (user,@T@password)@T@=@T@("a",@T@"@K@")
T5 refuse @T@let other,@T@apiKey = "x",@T@"@K@"
T6 refuse os.Setenv(`API_KEY`,@T@"@K@")
T7 refuse (user, password) = ("a", "@K@")@R@
T8 refuse const [user,@T@password]@T@= ["bob",@T@"@K@"]@R@
T9 refuse local@T@user, password = "a",@T@"@K@"@R@
T10 refuse setdefault(b"API_KEY"@T@,@T@b"@K@")@R@'
s36_verdict "0291 white space: a carriage return at the end of a line, or tabs in it, do not hide a list or a call" "$F91_BAD"
# WHAT READING THEM COSTS: these two lines hold no secret and are refused. In MySQL a column stands in back quotes.
f91_rows 'M1 refuse SELECT COALESCE(`token`, '\''oauth2_client_identifier'\'')
M2 refuse SELECT JSON_EXTRACT(`token`, '\''$.oauth2.client_id'\'')'
s36_verdict "0291 the cost of A3: a MySQL function over a secret-named column and a random-looking text is refused" "$F91_BAD"
# RULE 3: with a semicolon, no blank before the =, or let, the text can be a declaration or parameters, whose last item is a name.
f91_rows 'G3 pass     token, digest="@H@", salt
G4 pass     token, digest = "@H@", salt;
G5 pass var token, digest = "@H@", salt;
G6 pass let token, digest = "@H@", salt
G7 pass let token, digest = "@H@", salt;
G9 pass token, digest = ("@H@", salt);
G13 pass var token,digest="@H@",salt'
s36_verdict "0291 rule 3: a digest beside a secret name in a declaration or in parameters passes" "$F91_BAD"
# THE OTHER GUARDS, not rule 3. A row marked b is held by one guard alone, the one its neighbour names; the rows beside it are
# lines as they are written, and more than one guard can hold them.
#   G1 a value that is an assignment; G2 a bracket that closes nothing; G14 as many values as names, no comma after the last;
#   G8 the list starts its line; G10 names in back quotes; G11 a call is read at its next argument only; G12 a value in a call
f91_rows 'G1 pass     token, digest="@H@", mode="x",
G1b pass token, digest = "@H@", mode="x"
G2 pass     token, digest="@H@")
G2b pass token, digest = "@H@", "x")
G14b pass token, digest = "@H@", "x",
G14c pass token, digest = "@H@", "x", "y"
G8 pass const { token, digest = "@H@" } = opts;
G8b pass { token, digest = "@H@", "x"
G10 pass - `token`, `digest`: "@H@"
G11 pass check("token", "sha256", "@H@")
G12 pass token, digest=load("@H@"), 1
G12b pass token, digest = load("@H@"), "x"'
s36_verdict "0291 the other guards: a digest in keyword arguments, in a braced pattern, in markdown, in a later argument or in a call passes" "$F91_BAD"
# WHAT RULE 3 GIVES UP: a true secret in such a list whose last value is no quoted string passes. It is a boundary, held here.
# R4 to R7, a var list with no blank before its =, were refused by 2.22.0.
f91_rows 'R1 pass password,user="@K@",name
R2 pass token, user = "@K@", name;
R3 pass const [token, user] = ["@K@", name];
R4 pass var password,port="@K@",5432
R5 pass var apiKey,client="@K@",nil
R6 pass var password,enabled="@K@",true
R7 pass var token,user="@K@",os.Getenv("USER")'
s36_verdict "0291 rule 3, its cost: a list that could be JavaScript and ends in no quoted string is not read, a key in it passes" "$F91_BAD"
f91_rows 'A17 pass ["API_KEY", "@K@"]
A18 pass {"API_KEY", "@K@"},
A24 pass os.Setenv(`API_KEY`, `@K@`)
A16 pass setenv(env, "API_KEY", "@K@")
A9 pass Set("API_KEY", @"@K@")
A10 pass Set("API_KEY", $"@K@")
A22 pass set_var("API_KEY", r#"@K@"#)
A14 pass setdefault("API_KEY", ("@K@"))
A15 pass Set("API_KEY", String("@K@"))
A19 pass [d setObject:@"@K@" forKey:@"API_KEY"]
A20 pass set(API_KEY, "@K@")
A21 pass set("API_KEY", @K@)
B20 pass *user, password = "a", "@K@"
B21 pass c["user"], c["password"] = "a", "@K@"
B22 pass dict(zip(("user", "password"), ("a", "@K@")))
B24 pass user, password = ("a", "@K@",)
B25 pass local user, password = "a", "@K@" -- old, rotate
B25b pass local user, password = "a", "@K@" -- key=old
B26 pass local user, password = ("a", "@K@")
B27 pass const [user, password] = ["bob", "@K@"] as const;
B28 pass (user, password,) = ("a", "@K@")'
s36_verdict "0291 the unknown: a form that is not in the table passes, each by its row" "$F91_BAD"
# ONE INVARIANT, over the new forms and the call: a value is refused there where it is refused alone, and nowhere else.
# The value stands in the place of the name "token"; its neighbour is a quoted word, so rule 3 is met.
F91_IN=""; F91_N=0
while IFS= read -r F91_V; do
  [[ -n "$F91_V" ]] || continue
  for F91_O in 'token = @' 'n,token="x",@' '(n, token) = ("x", @)' 'n, token = ["x", @]' 'const [n, token] = ["x", @]' 'let n, token = "x", @' 'local n, token = "x", @' 'n, token = "x", @;' '[token, n] = [@, "x"];' 'set("token", @)' 'Set[string]("token",@)'; do
    F91_IN="$F91_IN${F91_O/@/$F91_V}"$'\n'; done
  F91_N=$((F91_N + 1))
done <<ROWS
"$F91_K"
'$F91_H'
\`$F91_K\`
b"$F91_K"
rb'$F91_K'
"""$F91_K"""
f"{user_id}.{sha256_sig}"
r"[A-Za-z_][A-Za-z0-9_]*"
"\${VAULT_KEY_2_FOR_PROD}"
"<your-token-2-goes-here>"
"/run/secrets/app2/token"
"the words of a pass phrase"
ROWS
F91_BAD=""; F91_R=0; F91_I=0
while IFS= read -r F91_G; do
  F91_J=$((F91_I % 11)); [[ "$F91_J" -ne 0 ]] || { F91_A="$F91_G"; [[ "$F91_A" != refuse ]] || F91_R=$((F91_R + 1)); }
  [[ "$F91_G" == "$F91_A" ]] || F91_BAD="$F91_BAD [alone $F91_A, here $F91_G: $(sed -n "$((F91_I + 1))p" <<< "$F91_IN")]"; F91_I=$((F91_I + 1))
done < <(printf '%s' "$F91_IN" | f91_read)
[[ "$F91_N" -eq 12 && "$F91_I" -eq 132 && "$F91_R" -ge 6 && "$F91_R" -lt 12 ]] || F91_BAD="$F91_BAD [read $F91_I lines, $F91_R values refused alone]"
s36_verdict "0291 invariant: a value is refused in each new list form and in a call where it is refused alone, and nowhere else" "$F91_BAD"
fi; shard_region_end
# <<< SHARD-END scan-forms-0291

# >>> SHARD-BEGIN scan-caller-0291 tier=push cost=10
if shard_region scan-caller-0291; then
printf '\n== the new forms through the real caller: a diff of added lines, and a commit (spec 0291) ==\n'
# One form a line: the call in back quotes, with letters before the value and before the name; the list with no blank, with a
# bracket round the names, round the values and round both, after let and local, and with a semicolon.
F91_FORMS='os.Setenv(`API_KEY`, "@K@")
setdefault("API_KEY", r"@K@")
setdefault(b"API_KEY", b"@K@")
user,password="a","@K@"
(user, password) = ("a", "@K@")
user, password = ["bob", "@K@"]
const [user, password] = ["bob", "@K@"];
let (user, password) = ("a", "@K@")
user,password=("a","@K@")
[user, password] = ["bob", "@K@"];
let other, apiKey = "x", "@K@"
local user, password = "a", "@K@"
other, api_key = "x", "@K@"; // rotate, monthly'
F91_FORMS="${F91_FORMS//@K@/$F91_K}"
if [[ -d "$T26_BASE" ]] || t26_base "$T26_BASE"; then
  t26_copy caller91; printf 'one = 1\ntwo = 2\n' > "$T26_D/docs/f.txt"; t26_c "$T26_D" "docs: the file"
  # THE DIFF IS THE ONE PRE-COMMIT MAKES, the same command: every added line of a change at once, after its header.
  f91_diff() { git -C "$T26_D" add docs/f.txt; F91_D="$(git -C "$T26_D" diff --cached --ignore-submodules=none --unified=0 --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/)"
    F91_O="$(bash -c '. "$1/templates/git-hooks/setlist-hook-lib.sh" || exit 9; SLH_REFUSED=0; slh_scan_added "$2" "$3" "staged content"; printf "refused=%s\n" "$SLH_REFUSED"' f91 "$ROOT" "$T26_D" "$F91_D" 2>&1)"; }
  F91_BAD=""; F91_N=0
  while IFS= read -r F91_T; do
    printf 'one = 1\nadded = "a word"\n%s\nafter, it = 3, 4\ntwo = 2\n' "$F91_T" > "$T26_D/docs/f.txt"; f91_diff; F91_N=$((F91_N + 1))
    [[ "$F91_D" == *$'\n+added = '* && "$F91_O" == *'[SLH-SECRET]'*'refused=1' ]] || F91_BAD="$F91_BAD [$F91_T: $(tr '\n' '|' <<< "$F91_O" | cut -c1-160)]"
  done <<< "$F91_FORMS"
  printf 'one = 1\nadded = "a word"\nuser, password = "a", "b"\nafter, it = 3, 4\ntwo = 2\n' > "$T26_D/docs/f.txt"; f91_diff
  [[ "$F91_N" -eq 13 && "$F91_O" == 'refused=0' ]] || F91_BAD="$F91_BAD [$F91_N forms; the clean change: $(tr '\n' '|' <<< "$F91_O" | cut -c1-160)]"
  s36_verdict "0291 the real caller: each new form is refused among the added lines of a diff, and the same change without it passes" "$F91_BAD"
  # THROUGH A COMMIT, by git and the stamped hooks: the clean change first, then every form at once, then one call and one list.
  F91_BAD=""; f91_commit() { git -C "$T26_D" add docs/f.txt; F91_H0="$(git -C "$T26_D" rev-parse HEAD)"
    T26_OUT="$(cd "$T26_D" && env -u SETLIST_SKIP_HOOKS CLAUDE_PLUGIN_ROOT="$ROOT" git commit -qm "docs: a change" 2>&1)"; T26_RC=$?; F91_H1="$(git -C "$T26_D" rev-parse HEAD)"; }
  f91_commit; [[ "$T26_RC" -eq 0 && "$F91_H0" != "$F91_H1" ]] || { t26_why; F91_BAD="$F91_BAD [clean: $T26_WHY]"; }
  for F91_T in "$F91_FORMS" "${F91_FORMS%%$'\n'*}" "user,password=\"a\",\"$F91_K\""; do
    printf 'one = 1\n%s\ntwo = 2\n' "$F91_T" > "$T26_D/docs/f.txt"; f91_commit
    [[ "$T26_RC" -ne 0 && "$F91_H0" == "$F91_H1" && "$T26_OUT" == *'[SLH-SECRET]'* ]] || { t26_why; F91_BAD="$F91_BAD [${F91_T%%$'\n'*}: $T26_WHY]"; }
  done
  s36_verdict "0291 the real caller: a commit that adds a new form is refused, and the clean change is committed" "$F91_BAD"
  # THE READER'S OWN SHELL IS KILLED, as a machine out of memory does it: neither yes nor no, so the change was not read.
  # The stand-in grep ends its parent only when it is asked for the provider shapes; the commit runs as the leader of its own group.
  mkdir -p "$WORK/f91-kill"; F91_G="$(command -v grep)"
  printf '#!/bin/sh\ncase " $* " in *github_pat_*) echo x >> "%s"; kill -9 "$PPID"; exit 1 ;; esac\nexec "%s" "$@"\n' "$WORK/f91-killed" "$F91_G" > "$WORK/f91-kill/grep"; chmod +x "$WORK/f91-kill/grep"
  F91_H0="$(git -C "$T26_D" rev-parse HEAD)"
  T26_OUT="$(cd "$T26_D" && env -u SETLIST_SKIP_HOOKS PATH="$WORK/f91-kill:$PATH" CLAUDE_PLUGIN_ROOT="$ROOT" bash -c 'set -m; git commit -qm "docs: a key" & wait $!' 2>&1 </dev/null)"; T26_RC=$?
  if [[ -s "$WORK/f91-killed" && "$T26_RC" -ne 0 && "$T26_OUT" == *'[SLH-SCAN-FILTER-FAILED]'* && "$(git -C "$T26_D" rev-parse HEAD)" == "$F91_H0" ]]; then ok "0291 C2: a class reader that is killed has judged nothing, and the commit is refused by name"
  else t26_why; bad "0291 C2: a class reader that is killed has judged nothing, and the commit is refused by name" "killed=$(cat "$WORK/f91-killed" 2>/dev/null) $T26_WHY"; fi
else bad "0291 the real caller: fixture" "t26_base did not build"; fi
fi; shard_region_end
# <<< SHARD-END scan-caller-0291

# >>> SHARD-BEGIN push-lines-0291 tier=push cost=14
if shard_region push-lines-0291; then
printf '\n== pre-push reads its lines with the shell, and says what a deleted trunk is (spec 0291) ==\n'
F91_Z=0000000000000000000000000000000000000000
f91_push() { # f91_push <PATH> <format> [<value>...]: the stamped pre-push fed these bytes -> F91_O, F91_RC
  local p="$1" f="$2"; shift 2
  # shellcheck disable=SC2059 # the format is the bytes git would send
  F91_O="$(cd "$T26_D" && printf "$f" "$@" | PATH="$p" CLAUDE_PLUGIN_ROOT="$ROOT" "$BASH" .githooks/pre-push origin "$T26_D.git" 2>&1)"; F91_RC=$?
}
f91_bin() { # f91_bin <dir>: the tools a push meets, git included, and no cat
  local t p; mkdir -p "$1"
  for t in bash sh git grep sed awk head tail od tr wc cut sort uniq env dirname basename mkdir rm cp mv ls chmod date mktemp shasum find xargs comm diff tee jq; do
    p="$(command -v "$t" 2>/dev/null || true)"; [[ -z "$p" ]] || setlist_wrap_bin "$p" "$1/$t"; done
}
f91_said() { printf 'rc %s: %s' "$F91_RC" "$(tr '\n' '|' <<< "$F91_O" | cut -c1-400)"; }
if [[ -d "$T26_BASE" ]] || t26_base "$T26_BASE"; then
  t26_copy lines91; git -C "$T26_D" branch spec/0002-clean; git -C "$T26_D" checkout -q -b spec/0001-leak
  printf 'k = %s\n' "$(sx_join AKIA QQQQZZZZ 12345678)" > "$T26_D/leak.txt"; git -C "$T26_D" add -A; git -C "$T26_D" -c core.hooksPath=/dev/null commit -qm leak
  F91_L="$(git -C "$T26_D" rev-parse HEAD)"; F91_C="$(git -C "$T26_D" rev-parse spec/0002-clean)"
  F91_NOCAT="$WORK/f91-nocat"; f91_bin "$F91_NOCAT"; F91_MUTE="$WORK/f91-mute"; f91_bin "$F91_MUTE"; printf '#!/bin/sh\nexit 0\n' > "$F91_MUTE/cat"; chmod +x "$F91_MUTE/cat"
  F91_ONE='refs/heads/spec/0001-leak %s refs/heads/spec/0001-leak %s\n'
  f91_push "$PATH" "$F91_ONE" "$F91_L" "$F91_Z"; F91_WANT="$F91_O"
  if [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-SECRET]'* ]]; then ok "0291 cat control: a push of a key is refused by name with cat on the PATH"
  else bad "0291 cat control: a push of a key is refused by name with cat on the PATH" "$(f91_said)"; fi
  if ! PATH="$F91_NOCAT" "$BASH" -c 'command -v cat' >/dev/null 2>&1; then f91_push "$F91_NOCAT" "$F91_ONE" "$F91_L" "$F91_Z"; else F91_O="the fixture PATH holds a cat"; F91_RC=9; fi
  if [[ "$F91_RC" -eq 1 && "$F91_O" == "$F91_WANT" ]]; then ok "0291 S2-F1: with no cat on the PATH a push of a key ends in the refusal it gets with one"
  else bad "0291 S2-F1: with no cat on the PATH a push of a key ends in the refusal it gets with one" "$(f91_said)"; fi
  f91_push "$F91_MUTE" "$F91_ONE" "$F91_L" "$F91_Z"
  if [[ "$F91_RC" -eq 1 && "$F91_O" == "$F91_WANT" ]]; then ok "0291 S2-F1: with a cat that prints nothing a push of a key ends in the refusal it gets with a working one"
  else bad "0291 S2-F1: with a cat that prints nothing a push of a key ends in the refusal it gets with a working one" "$(f91_said)"; fi
  # EVERY LINE GIT GIVES, the last one too when it has no line end, and a backslash as it is written.
  f91_push "$PATH" 'refs/heads/spec/0002-clean %s refs/heads/spec/0002-clean %s\nrefs/heads/spec/0001-leak %s refs/heads/spec/0001-leak %s' "$F91_C" "$F91_Z" "$F91_L" "$F91_Z"
  if [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-SECRET]'*'adds to spec/0001-leak'* && "$F91_O" == *'spec/0002-clean B'* ]]; then ok "0291 S2-F1: a second and last ref line with no line end is read"
  else bad "0291 S2-F1: a second and last ref line with no line end is read" "$(f91_said)"; fi
  # git takes no backslash in a ref name, so no push gives this line: it is fed to show that the shell changes no byte.
  f91_push "$PATH" 'refs/odd/a\\b %s refs/odd/a\\b %s\n' "$F91_C" "$F91_Z"
  if [[ "$F91_O" == *'a\b'* && "$F91_O" != *'a\\b'* ]]; then ok "0291 S2-F1: a backslash in a ref line is read as it is written"
  else bad "0291 S2-F1: a backslash in a ref line is read as it is written" "$(f91_said)"; fi
  # THE LOCAL SIDE OF A LINE IS WRITTEN AS IT WAS TYPED, so it can hold a blank. Real pushes, by git.
  git -C "$T26_D" checkout -q spec/0001-leak
  t26_push --dry-run origin 'HEAD^{/leak}:refs/heads/spec/0003-typed'; F91_BAD=""
  [[ "$T26_RC" -ne 0 && "$T26_OUT" == *'[SLH-SECRET]'*'adds to spec/0003-typed'* ]] || F91_BAD="$F91_BAD [no blank: rc $T26_RC]"
  git -C "$T26_D" -c core.hooksPath=/dev/null commit -q --allow-empty -m 'one more leak'
  t26_push --dry-run origin 'HEAD^{/one more leak}:refs/heads/spec/0003-typed'
  [[ "$T26_RC" -ne 0 && "$T26_OUT" == *'[SLH-SECRET]'*'adds to spec/0003-typed'* ]] || { t26_why; F91_BAD="$F91_BAD [blanks: $T26_WHY]"; }
  # Onto the trunk, with no key in the range, so that nothing but the audit can refuse it.
  git -C "$T26_D" checkout -q -b spec/0004-direct main; t26_direct
  t26_push --dry-run origin 'HEAD^{/straight onto the trunk}:refs/heads/main'
  [[ "$T26_RC" -ne 0 && "$T26_OUT" != *'[SLH-SECRET]'* && "$T26_OUT" == *'straight onto the trunk'* ]] && t26_rowline D1 || { t26_why; F91_BAD="$F91_BAD [blanks, onto the trunk: $T26_WHY]"; }
  s36_verdict "0291 the typed name: a push whose local side holds blanks is scanned, and audited when it lands on the trunk" "$F91_BAD"
  # A LINE BREAK IN THE TYPED LOCAL SIDE cuts the line in two, and the first half holds no ref: the push is refused by name. By git.
  git -C "$T26_D" checkout -q spec/0001-leak; F91_BAD=""
  for F91_T in $':/one more leak\n:refs/heads/spec/0005-cut' $'HEAD^{/one more leak\n}:refs/heads/spec/0005-cut' $':/one more leak\n:refs/heads/main'; do
    t26_push --dry-run origin "$F91_T"
    [[ "$T26_RC" -ne 0 && "$T26_OUT" == *'[SLH-PUSH-LINE-UNREAD]'* ]] && t26_rowline A9 || { t26_why; F91_BAD="$F91_BAD [$(tr '\n' '~' <<< "$F91_T"): $T26_WHY]"; }
  done
  s36_verdict "0291 C2: a push cut in two by a line break in its local side is refused by name, its first half being no ref line" "$F91_BAD"
  # THE SAME ON STANDARD INPUT. The second half alone is a ref and two ids, counted from the end, and is read as any other.
  git -C "$T26_D" branch notes91 "$F91_C" # no spec branch, so nothing else can refuse it
  F91_BAD=""; f91_push "$PATH" ' %s refs/heads/spec/0001-leak %s\n' "$F91_L" "$F91_Z"
  [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-SECRET]'*'adds to spec/0001-leak'* ]] || F91_BAD="$F91_BAD [three words: $(f91_said)]"
  f91_push "$PATH" '\n  \n%s %s %s %s\n' refs/heads/notes91 "$F91_C" refs/heads/notes91 "$F91_Z"
  [[ "$F91_RC" -eq 0 && "$F91_O" == *'notes91 B'* ]] || F91_BAD="$F91_BAD [empty lines: $(f91_said)]"
  # A first half that itself ends like a ref line, which takes a commit message made for it: the pushed ref is read all the same.
  f91_push "$PATH" 'x %s refs/heads/zz %s\n %s refs/heads/spec/0001-leak %s\n' "$F91_C" "$F91_Z" "$F91_L" "$F91_Z"
  [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-SECRET]'*'adds to spec/0001-leak'* ]] || F91_BAD="$F91_BAD [a made first half: $(f91_said)]"
  s36_verdict "0291 C2: a line of three words is read from its end, and a line with no word on it is passed over" "$F91_BAD"
  # The ids of a sha256 repository have 64 digits: such a line is read, and here, where no object has that id, it ends at B5.
  f91_push "$PATH" 'refs/heads/x %s%s refs/heads/x %s%s\n' "$F91_L" "${F91_L:0:24}" "$F91_Z" "${F91_Z:0:24}"
  if [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-SCAN-UNRESOLVED-TIP]'* && "$F91_O" != *'SLH-PUSH-LINE-UNREAD'* ]]; then ok "0291 C2: a line whose ids have 64 digits is read"
  else bad "0291 C2: a line whose ids have 64 digits is read" "$(f91_said)"; fi
  # EACH WAY A LINE CAN FAIL TO GIVE A REF AND TWO IDS, beside a line that is whole, so that the whole one does not carry it.
  F91_BAD=""
  while IFS= read -r F91_T; do
    f91_push "$PATH" 'refs/heads/notes91 %s refs/heads/notes91 %s\n%s\n' "$F91_C" "$F91_Z" "$F91_T"
    [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-PUSH-LINE-UNREAD]'* ]] || F91_BAD="$F91_BAD [$F91_T: $(f91_said)]"
  done <<ROWS
word
refs/heads/x $F91_L
$F91_L refs/heads/x
refs/heads/x $F91_L refs/heads/x
refs/heads/x $F91_L refs/heads/x ${F91_Z}0
refs/heads/x ${F91_L%?} refs/heads/x $F91_Z
refs/heads/x $F91_L x $F91_Z
refs/heads/x $F91_L refs/heads/x $F91_Z more
ROWS
  s36_verdict "0291 C2: a line that does not end in an id, a ref and an id is refused by name, beside a line that does" "$F91_BAD"
  # A checkout with no configuration, and a line that names no commit: it cannot say that the push is unrelated work.
  git -C "$T26_D" checkout -q --orphan f91-loose; git -C "$T26_D" rm -rqf --cached .claude; mv "$T26_D/.claude/sdd.json" "$T26_D.sdd"
  f91_push "$PATH" 'word\n'; mv "$T26_D.sdd" "$T26_D/.claude/sdd.json"; git -C "$T26_D" checkout -q -f spec/0001-leak
  if [[ "$F91_RC" -eq 1 && "$F91_O" == *'[SLH-PUSH-LINE-UNREAD]'* ]]; then ok "0291 C2: with no configuration in the checkout a line that cannot be read is refused too"
  else bad "0291 C2: with no configuration in the checkout a line that cannot be read is refused too" "$(f91_said)"; fi
  # A PUSH THAT DELETES THE TRUNK BY NAME stays with the remote (B1), and the line no longer says that no pushed ref is the trunk.
  t26_push --dry-run origin :main
  if [[ "$T26_RC" -eq 0 && "$T26_OUT" == *'this push deletes the trunk "main"'* && "$T26_OUT" != *'no pushed ref is the trunk'* ]] && t26_rowline B1; then ok "0291 S1-F2: a push that deletes the trunk passes at B1 and says so"
  else t26_why; bad "0291 S1-F2: a push that deletes the trunk passes at B1 and says so" "$T26_WHY"; fi
  # The trunk under its name on the remote: the local main follows trunk there.
  t26_setpush origin main:trunk; git -C "$T26_D" config branch.main.remote origin; git -C "$T26_D" config branch.main.merge refs/heads/trunk
  t26_push --dry-run origin :trunk
  if [[ "$T26_RC" -eq 0 && "$T26_OUT" == *'this push deletes the trunk "trunk"'* && "$T26_OUT" != *'no pushed ref is the trunk'* ]]; then ok "0291 S1-F2: a push that deletes the trunk by the name it has on the remote says so"
  else t26_why; bad "0291 S1-F2: a push that deletes the trunk by the name it has on the remote says so" "$T26_WHY"; fi
  # With trunk its trunk there, a branch main on that remote is another branch, and an id of zeros is a branch it does not hold.
  F91_BAD=""; git --git-dir="$T26_D.git" symbolic-ref HEAD refs/heads/trunk
  t26_push --dry-run origin :main; [[ "$T26_OUT" != *'deletes the trunk'* && "$T26_RC" -eq 0 ]] || { t26_why; F91_BAD="$F91_BAD [another branch: $T26_WHY]"; }
  git --git-dir="$T26_D.git" symbolic-ref HEAD refs/heads/main; git -C "$T26_D" config branch.main.merge refs/heads/main
  f91_push "$PATH" '(delete) %s refs/heads/main %s\n' "$F91_Z" "$F91_Z"
  [[ "$F91_RC" -eq 0 && "$F91_O" != *'deletes the trunk'* ]] || F91_BAD="$F91_BAD [nothing there: $(f91_said)]"
  s36_verdict "0291 S1-F2 control: a branch that is not the trunk of the remote, or that it does not hold, is not called a deleted trunk" "$F91_BAD"
  t26_setpush origin spec/0002-clean; t26_push --dry-run origin :spec/0002-clean
  if [[ "$T26_RC" -eq 0 && "$T26_OUT" == *'no pushed ref is the trunk "main"'* && "$T26_OUT" != *'deletes the trunk'* ]]; then ok "0291 S1-F2 control: a push that deletes a spec branch says that no pushed ref is the trunk"
  else t26_why; bad "0291 S1-F2 control: a push that deletes a spec branch says that no pushed ref is the trunk" "$T26_WHY"; fi
else bad "0291 push lines: fixture" "t26_base did not build"; fi
fi; shard_region_end
# <<< SHARD-END push-lines-0291

# >>> SHARD-BEGIN small-reads-0291 tier=push cost=6
if shard_region small-reads-0291; then
printf '\n== the test map reads a skip beside any quotes and prints a path as it is; part.sh keeps the named file (spec 0291) ==\n'
f91_map() { # f91_map <file name> <text>: a branch that adds this test file and maps nothing -> M76_O, M76_C
  m76_repo "$M76_SDD" || return 1
  m76_commit base; m76_g checkout -q -b spec/0001-x; printf '%s\n' "$2" > "$M76_D/tests/$1"; m76_spec "$M76_R1"; m76_commit work; m76_run env
}
F91_BAD=""
while IFS= read -r F91_T; do
  M76_C=unread; f91_map a.test.js "$F91_T"; [[ " $M76_C " == *' SKIP-ADDED '* ]] || F91_BAD="$F91_BAD [$M76_C: $F91_T]"
done <<'ROWS'
/* the users' cart */ it.skip('adds', f)
expect(q).toMatch(/'/); it.skip('a', f)
const open = '('; it.skip(') closes the group', f)
it.skip("a real one", () => {});
/* don't run */ it.skip('a real one', () => {});
test("a", f); it.skip("it's off", g);
if (path.includes("\\")) this.skip(); expect(p.split(",")).toEqual(w)
test(`case ${this.skip()}`, f)
if (/[("]/.test(s)) this.skip(); f(")")
""" and "main(" in src and pytest.skip(why) or src.endswith(f"){eol}")
if (g(<p>'tis</p>, '(' in m && this.skip() || (x && y))) return')'
eval("this.skip()")
ROWS
s36_verdict "0291 S2-F2: a test turned off is read wherever the quotes of its line stand" "$F91_BAD"
if [[ "${OSTYPE:-}" == msys* || "${OSTYPE:-}" == cygwin* ]]; then skip "0291 S1-F4: a file name with a line break cannot be made on this disk"
else
  f91_map $'nl\nname.test.js' 'test("a", f)'
  if grep -F UNMAPPED <<< "$M76_O" | grep -qF 'UNMAPPED "tests/nl?name.test.js":'; then ok "0291 S1-F4: a path with a line break is printed quoted with ? in its place, as the inventory prints it"
  else bad "0291 S1-F4: a path with a line break is printed quoted with ? in its place, as the inventory prints it" "$(m76_say)"; fi
fi
F91_E="$WORK/f91 ed.md"; printf '## Part 1 - One\n### Alpha\na\n### Alpha\nb\n' > "$F91_E"
F91_O="$(bash "$ROOT/scripts/part.sh" 1 --section Alpha "$F91_E" 2>&1 </dev/null)"
if [[ "$F91_O" == *'[ST-SECTION-AMBIGUOUS]'*"Next: run part.sh 1 \"$F91_E\" with no --section,"* ]]; then ok "0291 S2-F4: the Next line of an ambiguous title names the edition file that was read"
else bad "0291 S2-F4: the Next line of an ambiguous title names the edition file that was read" "$F91_O"; fi
printf '## Part 2 - Two\nno heading here\n' >> "$F91_E"; F91_O="$(bash "$ROOT/scripts/part.sh" 2 --section Alpha "$F91_E" 2>&1 </dev/null)"
if [[ "$F91_O" == *'[ST-SECTION-NOT-FOUND]'*"Next: run part.sh 2 \"$F91_E\" with no --section to read it."* ]]; then ok "0291 S2-F4: the Next line for a Part with no sections names the edition file that was read"
else bad "0291 S2-F4: the Next line for a Part with no sections names the edition file that was read" "$F91_O"; fi
F91_P="$WORK/f91-plugin"; mkdir -p "$F91_P/scripts" "$F91_P/templates/git-hooks"; cp "$ROOT/scripts/part.sh" "$F91_P/scripts/"; cp "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$F91_P/templates/git-hooks/"
cp "$F91_E" "$F91_P/setlist.md"; for F91_T in setlist-operations.md setlist-changelog.md; do printf '# none\n' > "$F91_P/$F91_T"; done
F91_O="$(bash "$F91_P/scripts/part.sh" 1 --section Alpha 2>&1 </dev/null)"
if [[ "$F91_O" == *'[ST-SECTION-AMBIGUOUS]'*'Next: run part.sh 1 with no --section,'* ]]; then ok "0291 S2-F4 control: with no file given the Next line names none"
else bad "0291 S2-F4 control: with no file given the Next line names none" "$F91_O"; fi
fi; shard_region_end
# <<< SHARD-END small-reads-0291
