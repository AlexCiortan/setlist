# Shard 35: the solo tier (spec 0255). Sourced by test/run-tests.sh.
#
# =============================================================================
# ONE KEY DECIDES WHAT A STAMP WRITES AND A REFRESH DELIVERS, NEVER WHAT A HOOK DECIDES. "profile" in
# .claude/sdd.json: absent is the full set on every stamp shape any release left; "solo" leaves out the
# reviewed-paths file (.github/CODEOWNERS). A refresh never grows a solo instance back; --grow takes it to
# the full set, one step, said; an unknown value is refused with nothing written; a newer plugin's value
# meets the backwards refusal first. The forge check's three ownership sentences say what is true where the
# base carries no ownership file, and read as before where it does. Every stamp and refresh here runs under a
# scratch HOME with the session variables unset, by the real scripts of this tree.
# =============================================================================

# Helpers, outside every region so a region skipped by the independence run takes nothing with it.
S35_ANS='project_name=S35\nstack=bash\nworking_mode=solo\nui=no\nplanning_model=\nexecution_model=\ndesign_surface=no\n'
s35_env() { # s35_env <cmd...> : a scratch HOME, no session variables
  mkdir -p "$WORK/s35home"
  env -u CLAUDE_CONFIG_DIR -u CLAUDE_PLUGIN_ROOT HOME="$WORK/s35home" GIT_CONFIG_NOSYSTEM=1 "$@"
}
s35_git() { # s35_git <dir> : an empty repository on main with an identity
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" symbolic-ref HEAD refs/heads/main \
    && git -C "$1" config user.email s35@example.invalid && git -C "$1" config user.name S35 && git -C "$1" config commit.gpgsign false
}
s35_commit() { git -C "$1" add -A >/dev/null && git -C "$1" -c core.hooksPath=/dev/null commit -qm "${2:-step}" >/dev/null 2>&1; }
s35_stamp() { # s35_stamp <target> <answers lines, printf %b> -> S35_RC, S35_OUT; a fresh repository unless one is there
  [[ -d "$1/.git" ]] || s35_git "$1"
  printf "$S35_ANS%b" "$2" > "$1.answers"
  S35_RC=0; S35_OUT="$(s35_env bash "$ROOT/scripts/stamp.sh" "$1.answers" "$1" 2>&1)" || S35_RC=$?
}
s35_refresh() { # s35_refresh <instance> [flags...] -> S35_RC, S35_OUT
  local i="$1"; shift
  S35_RC=0; S35_OUT="$(s35_env bash "$ROOT/scripts/refresh-instance.sh" "$@" "$i" < /dev/null 2>&1)" || S35_RC=$?
}
s35_snap() { # s35_snap <dir> -> every path with its content id, then the clone's config
  ( cd "$1" && find . \( -path ./.git/objects -o -path ./.git/logs \) -prune -o -print | LC_ALL=C sort | while IFS= read -r p; do
      if [[ -d "$p" ]]; then printf 'D %s\n' "$p"; else printf 'F %s %s\n' "$p" "$(git hash-object --no-filters -- "$p" 2>/dev/null)"; fi
    done; cat .git/config 2>/dev/null )
}
s35_files() { ( cd "$1" && find . -path ./.git -prune -o -type f -print | wc -l | tr -d ' ' ); }
s35_tree() { ( cd "$1" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r p; do printf '%s %s\n' "$(git hash-object --no-filters -- "$p")" "$p"; done ); }
s35_jq() { jq -r "$1" "$2/.claude/sdd.json" 2>/dev/null; }
s35_set() { # s35_set <instance> <jq program> : rewrite the config and commit it
  jq "$2" "$1/.claude/sdd.json" > "$1/.claude/sdd.json.s35" && mv "$1/.claude/sdd.json.s35" "$1/.claude/sdd.json" && s35_commit "$1" "config"
}
s35_solo() { s35_stamp "$1" 'profile=solo\n' && s35_commit "$1" stamp; } # a committed solo instance
s35_full() { s35_stamp "$1" '' && s35_commit "$1" stamp; }              # a committed full instance
s35_why() { printf 'rc=%s: %s' "$S35_RC" "$(printf '%s\n' "$S35_OUT" | grep -v '^Next' | tail -n 2 | tr '\n' ' ' | cut -c1-260)"; }

# >>> SHARD-BEGIN solo-stamp-0255 cost=2
if shard_region solo-stamp-0255; then
S35="$WORK/s35s"; mkdir -p "$S35"
# 1. THE DEFAULT IS THE BYTES IT WAS: profile=full and no line stamp the same tree and the same output.
s35_stamp "$S35/def" ''; D_RC=$S35_RC; D_OUT="${S35_OUT//$S35\/def/T}"; D_OUT="${D_OUT//files into def,/files into T,}"
s35_stamp "$S35/ful" 'profile=full\n'; F_OUT="${S35_OUT//$S35\/ful/T}"; F_OUT="${F_OUT//files into ful,/files into T,}"
if [[ "$D_RC" -eq 0 && "$S35_RC" -eq 0 && "$D_OUT" == "$F_OUT" && "$(s35_tree "$S35/def")" == "$(s35_tree "$S35/ful")" \
      && "$(jq -r 'has("profile")' "$S35/ful/.claude/sdd.json")" == false && -f "$S35/ful/.github/CODEOWNERS" ]]; then
  ok "0255 1: a stamp with profile=full writes the tree and the output of a stamp with no profile line, and records no key"
else
  bad "0255 1: a stamp with profile=full writes the tree and the output of a stamp with no profile line, and records no key" "rc=$D_RC/$S35_RC out-equal=$([[ "$D_OUT" == "$F_OUT" ]] && echo yes || echo no) $(diff <(s35_tree "$S35/def") <(s35_tree "$S35/ful") | head -3 | tr '\n' ' ')"
fi
# 2. A SOLO STAMP: one file fewer, the key recorded, the record without the ownership file, the workflow kept.
s35_stamp "$S35/solo" 'profile=solo\n'
if [[ "$S35_RC" -eq 0 && "$(s35_files "$S35/solo")" -eq "$(( $(s35_files "$S35/def") - 1 ))" && ! -e "$S35/solo/.github/CODEOWNERS" \
      && -f "$S35/solo/.github/workflows/setlist-forge-check.yml" && "$(s35_jq .profile "$S35/solo")" == solo \
      && "$(jq -r '.files | has(".github/CODEOWNERS")' "$S35/solo/.claude/stamp-record.json")" == false \
      && "$S35_OUT" == *"profile=solo"* && "$S35_OUT" == *"ARMED"* ]]; then
  ok "0255 2: a solo stamp writes one file fewer (no .github/CODEOWNERS, the workflow kept), records \"profile\": \"solo\" and a record without the ownership file, and arms"
else
  bad "0255 2: a solo stamp writes one file fewer (no .github/CODEOWNERS, the workflow kept), records \"profile\": \"solo\" and a record without the ownership file, and arms" "files $(s35_files "$S35/solo") against $(s35_files "$S35/def"); $(s35_why)"
fi
# 3. EVERY OTHER ANSWER SHAPE IS REFUSED BEFORE ANY WRITE (D3, H5).
S35_BAD=""
for s35a in 'profile=Solo\n' 'profile=team\n' 'profile=\n' 'profile=solo\nprofile=full\n' 'profile=full\nprofile=solo\n' \
            'Profile=solo\n' ' profile=solo\n' 'profile = solo\n' 'profile=so\001lo\n' 'profile=solo\r\n'; do
  rm -rf "$S35/bad"; s35_stamp "$S35/bad" "$s35a"
  if [[ "$S35_RC" -ne 1 || "$S35_OUT" != *"[ST-ANSWER-INVALID]"* || "$(ls -A "$S35/bad")" != ".git" \
        || "$(grep -c '^Next: ' <<< "$S35_OUT")" -ne 1 ]]; then S35_BAD="$S35_BAD [$s35a] $(s35_why);"; fi
  case "$s35a" in *'\001'*|*'\r'*) [[ "$S35_OUT" == *"control character"* ]] || S35_BAD="$S35_BAD [$s35a] does not say a control character;" ;; esac
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 3: a wrong case, an unknown value, an empty value, two profile lines, a near-miss spelling and a control byte are each ST-ANSWER-INVALID with nothing written and one Next line"
else
  bad "0255 3: a wrong case, an unknown value, an empty value, two profile lines, a near-miss spelling and a control byte are each ST-ANSWER-INVALID with nothing written and one Next line" "$S35_BAD"
fi
# 15. U+061C IN AN ANSWER IS A CONTROL CHARACTER (0251-I1): the delivery library's list and the text bound agree.
rm -rf "$S35/alm"; s35_stamp "$S35/alm" "user_email=a$(printf '\330\234')b@example.invalid\n"
if [[ "$S35_RC" -eq 1 && "$S35_OUT" == *"control character"* && "$(ls -A "$S35/alm")" == ".git" ]]; then
  ok "0255 15: an answer carrying U+061C (the Arabic letter mark) is refused as a control character, nothing written"
else
  bad "0255 15: an answer carrying U+061C (the Arabic letter mark) is refused as a control character, nothing written" "$(s35_why)"
fi
# 15b. THE MARK BINDS THE ANSWERS ONLY (C3, the hostile reading's R2): an instance whose role path carries U+061C,
# as every stamp to 2.19.0 wrote one (reproduced here by this tree with the answer test of those releases,
# ctl_bytes, whose list is theirs), is removed by this remove as a plain role is: exit 0, the same tree left,
# the hooks path unset; this stamp still refuses the same answer.
S35_OLD="$WORK/s35-old"; S35_M="$(printf '\330\234')"; S35_BAD=""
mkdir -p "$S35_OLD/scripts" && cp -Rp "$ROOT/templates" "$ROOT/skills" "$ROOT/.claude-plugin" "$ROOT/setlist.md" "$ROOT/setlist-operations.md" "$ROOT/setlist-changelog.md" "$S35_OLD/" \
  && cp -p "$ROOT"/scripts/*.sh "$S35_OLD/scripts/" && sed 's/answer_ctl_bytes/ctl_bytes/g' "$ROOT/scripts/stamp.sh" > "$S35_OLD/scripts/stamp.sh"
for s35r in mark plain; do
  S35_G="$S35/rm$s35r"; s35_git "$S35_G"
  if [[ "$s35r" == mark ]]; then S35_TR="te${S35_M}ts"; else S35_TR="tests"; fi
  printf "$S35_ANS" > "$S35_G.answers"; printf 'tests_role=%s\n' "$S35_TR" >> "$S35_G.answers"
  S35_RC=0; S35_OUT="$(s35_env bash "$S35_OLD/scripts/stamp.sh" "$S35_G.answers" "$S35_G" 2>&1)" || S35_RC=$?
  [[ "$S35_RC" -eq 0 && -e "$S35_G/$S35_TR/.gitkeep" ]] || S35_BAD="$S35_BAD [$s35r older stamp] $(s35_why);"
  s35_commit "$S35_G" stamp
  S35_RC=0; S35_OUT="$(s35_env bash "$ROOT/scripts/unstamp.sh" --yes "$S35_G" < /dev/null 2>&1)" || S35_RC=$?
  [[ "$S35_RC" -eq 0 && "$S35_OUT" != *"ST-PATH-UNSAFE"* && ! -e "$S35_G/$S35_TR" && -z "$(git -C "$S35_G" config --get core.hooksPath)" ]] \
    || S35_BAD="$S35_BAD [$s35r remove] $(s35_why);"
  S35_L="$(cd "$S35_G" && find . -path ./.git -prune -o -print | LC_ALL=C sort | tr '\n' ' ')"
  if [[ "$s35r" == mark ]]; then S35_LEFT_mark="$S35_L"; else S35_LEFT_plain="$S35_L"; fi
done
[[ "$S35_LEFT_mark" == "$S35_LEFT_plain" ]] || S35_BAD="$S35_BAD [left: $S35_LEFT_mark | $S35_LEFT_plain]"
rm -rf "$S35/rmnew"; s35_stamp "$S35/rmnew" "tests_role=te${S35_M}ts\n"
[[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-ANSWER-INVALID]"*"tests_role"* && "$(ls -A "$S35/rmnew")" == ".git" ]] || S35_BAD="$S35_BAD [this stamp] $(s35_why);"
if [[ -z "$S35_BAD" ]]; then
  ok "0255 15b: an instance an older stamp wrote with U+061C in its role path is removed as a plain one is (exit 0, the same tree, the hooks path unset), and this stamp still refuses that answer"
else
  bad "0255 15b: an instance an older stamp wrote with U+061C in its role path is removed as a plain one is (exit 0, the same tree, the hooks path unset), and this stamp still refuses that answer" "$S35_BAD"
fi
# 12. ONE RUN-TIME FILE READS THE KEY: the forge check (since 0256, where "forge" asks no spec question); the hooks,
# the library and the audit never name it. The globs must match the stamped files, so the case cannot pass on none.
S35_RT=("$S35/solo/.githooks/"* "$S35/solo/.claude/hooks/"*); S35_RTN=0; S35_NAMES=""
for f in "${S35_RT[@]}"; do
  [[ -f "$f" ]] || continue; S35_RTN=$((S35_RTN + 1))
  [[ "${f##*/}" == forge-check.sh ]] && continue
  ! grep -q -w profile "$f" || S35_NAMES="$S35_NAMES ${f##*/}"
done
if [[ "$S35_RTN" -ge 9 && -f "$S35/solo/.githooks/setlist-hook-lib.sh" && -f "$S35/solo/.claude/hooks/trunk-audit.sh" && -z "$S35_NAMES" ]] \
   && grep -q -w profile "$S35/solo/.claude/hooks/forge-check.sh"; then
  ok "0255 12: of the $S35_RTN stamped hooks, the library, the audit and the forge check, only the forge check names the key \"profile\""
else
  bad "0255 12: of the stamped hooks, the library, the audit and the forge check, only the forge check names the key \"profile\"" "files $S35_RTN; naming it:$S35_NAMES"
fi
fi; shard_region_end
# <<< SHARD-END solo-stamp-0255

# >>> SHARD-BEGIN solo-refresh-0255 cost=4
if shard_region solo-refresh-0255; then
S35="$WORK/s35r"; mkdir -p "$S35"
# 4. THE REFRESH DOES NOT GROW A SOLO INSTANCE BACK, in report mode or under --apply.
s35_solo "$S35/a"
s35_refresh "$S35/a"; R_OUT="$S35_OUT"; R_RC=$S35_RC
s35_refresh "$S35/a" --apply
if [[ "$R_RC" -eq 0 && "$S35_RC" -eq 0 && ! -e "$S35/a/.github/CODEOWNERS" && "$R_OUT" == *"the profile: solo"* && "$S35_OUT" == *"the profile: solo"* \
      && "$R_OUT$S35_OUT" != *"CODEOWNERS: missing"* && "$(s35_jq .profile "$S35/a")" == solo ]]; then
  ok "0255 4: a refresh of a solo instance, report and --apply, delivers no ownership file, keeps the key and says the profile"
else
  bad "0255 4: a refresh of a solo instance, report and --apply, delivers no ownership file, keeps the key and says the profile" "report rc=$R_RC; $(s35_why)"
fi
# 5. THE GROW: --grow alone reports and writes nothing; --apply --grow removes the key and delivers the
# template's file; a second run says there is nothing to grow and changes nothing.
s35_commit "$S35/a" refreshed
S35_PRE="$(s35_snap "$S35/a")"; s35_refresh "$S35/a" --grow; G1_RC=$S35_RC; G1_OUT="$S35_OUT"; G1_SAME=no
[[ "$(s35_snap "$S35/a")" == "$S35_PRE" ]] && G1_SAME=yes
s35_refresh "$S35/a" --apply --grow; G2_RC=$S35_RC; G2_OUT="$S35_OUT"
S35_MID="$(s35_snap "$S35/a")"; s35_refresh "$S35/a" --apply --grow; G3_OUT="$S35_OUT"; G3_RC=$S35_RC
if [[ "$G1_RC" -eq 0 && "$G1_SAME" == yes && "$G1_OUT" == *"Re-run with --apply --grow to perform"* \
      && "$G2_RC" -eq 0 && "$G2_OUT" == *"the profile is now full"* && "$(jq -r 'has("profile")' "$S35/a/.claude/sdd.json")" == false \
      && -f "$S35/a/.github/CODEOWNERS" ]] && cmp -s "$ROOT/templates/root/github/CODEOWNERS.tmpl" "$S35/a/.github/CODEOWNERS" \
      && [[ "$G3_RC" -eq 0 && "$G3_OUT" == *"nothing to grow"* && "$(s35_snap "$S35/a")" == "$S35_MID" ]]; then
  ok "0255 5: --grow reports and writes nothing; --apply --grow removes the key and delivers the template's ownership file; a second grow says nothing to grow and changes nothing"
else
  bad "0255 5: --grow reports and writes nothing; --apply --grow removes the key and delivers the template's ownership file; a second grow says nothing to grow and changes nothing" "g1 rc=$G1_RC same=$G1_SAME; g2 rc=$G2_RC $(printf '%s' "$G2_OUT" | grep -i profile | head -2 | tr '\n' ' ' | cut -c1-200); g3 rc=$G3_RC $(printf '%s' "$G3_OUT" | grep -i profile | head -1 | cut -c1-120)"
fi
# 6. AN UNKNOWN RECORDED VALUE IS REFUSED, NOTHING WRITTEN (D3); H5: decided inside jq, so a value with a
# trailing newline or two known words joined by a space is unknown.
s35_solo "$S35/u"; S35_BAD=""
for s35v in '"team"' '""' '1' '"solo forge"' '"solo\n"' '"full"' 'null'; do
  s35_set "$S35/u" ".profile = $s35v"; S35_PRE="$(s35_snap "$S35/u")"
  for s35m in "" --apply; do
    s35_refresh "$S35/u" $s35m
    [[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-UNKNOWN]"* && "$(s35_snap "$S35/u")" == "$S35_PRE" \
       && "$(grep -c '^Next: ' <<< "$S35_OUT")" -eq 1 ]] || S35_BAD="$S35_BAD [$s35v ${s35m:-report}] $(s35_why);"
  done
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 6: a recorded profile this plugin does not know (a typo, an empty string, a number, two words, a trailing newline, full, null) is ST-PROFILE-UNKNOWN, nothing written"
else
  bad "0255 6: a recorded profile this plugin does not know (a typo, an empty string, a number, two words, a trailing newline, full, null) is ST-PROFILE-UNKNOWN, nothing written" "$S35_BAD"
fi
# 6b. ONE DOCUMENT, ONE VERDICT (the validator's C2): a config holding two JSON documents, known then unknown and
# absent then known, is refused as an unknown profile in both modes, nothing written.
s35_solo "$S35/w"; S35_BAD=""; S35_ONE="$(jq -c 'del(.profile)' "$S35/w/.claude/sdd.json")"
for s35p in 'solo:{"profile":"forge"}' 'absent:{"profile":"solo"}'; do
  if [[ "${s35p%%:*}" == solo ]]; then jq -c '.profile = "solo"' <<< "$S35_ONE" > "$S35/w/.claude/sdd.json"; else printf '%s\n' "$S35_ONE" > "$S35/w/.claude/sdd.json"; fi
  printf '%s\n' "${s35p#*:}" >> "$S35/w/.claude/sdd.json"; S35_PRE="$(s35_snap "$S35/w")"
  for s35m in "" --apply; do
    s35_refresh "$S35/w" $s35m
    [[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-UNKNOWN]"* && "$(s35_snap "$S35/w")" == "$S35_PRE" \
       && "$(grep -c '^Next: ' <<< "$S35_OUT")" -eq 1 ]] || S35_BAD="$S35_BAD [${s35p%%:*} then ${s35p#*:} ${s35m:-report}] $(s35_why);"
  done
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 6b: a config holding two JSON documents (known then unknown, absent then known) is ST-PROFILE-UNKNOWN in both modes, nothing written"
else
  bad "0255 6b: a config holding two JSON documents (known then unknown, absent then known) is ST-PROFILE-UNKNOWN in both modes, nothing written" "$S35_BAD"
fi
# 6c. ABSENT IS THE FULL SET FOR EVER, A DAMAGED FILE TOO (the validator's C3, the hostile reading's R1): an
# instance with no key, its config one document or two (with and without the newline between, neither carrying
# the key), is refreshed as the full set: the report prints no profile line and exits 0, as the cut's bytes do.
S35_BAD=""
for s35s in one twonl nonl; do
  s35_full "$S35/k$s35s"; S35_C="$(jq -c . "$S35/k$s35s/.claude/sdd.json")"
  case "$s35s" in
    twonl) printf '%s\n{"note":"second"}\n' "$S35_C" > "$S35/k$s35s/.claude/sdd.json" ;;
    nonl) printf '%s{}\n' "$S35_C" > "$S35/k$s35s/.claude/sdd.json" ;;
  esac
  s35_commit "$S35/k$s35s" damaged
  s35_refresh "$S35/k$s35s"
  [[ "$S35_RC" -eq 0 && "$(grep -ci 'profile' <<< "$S35_OUT")" -eq 0 ]] || S35_BAD="$S35_BAD [$s35s report] $(s35_why);"
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 6c: an instance with no profile key, its config one document or two (with and without the newline between), is reported as the full set: no profile line, exit 0"
else
  bad "0255 6c: an instance with no profile key, its config one document or two (with and without the newline between), is reported as the full set: no profile line, exit 0" "$S35_BAD"
fi
# 7. H1: A VALUE A NEWER PLUGIN WROTE MEETS THE BACKWARDS REFUSAL, which says update the plugin.
s35_set "$S35/u" '.profile = "forge" | .plugin.version = "99.0.0"'
s35_refresh "$S35/u"
if [[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-REFRESH-BACKWARDS]"* && "$S35_OUT" != *"ST-PROFILE-UNKNOWN"* ]]; then
  ok "0255 7: an unknown profile under a recorded plugin newer than this one is refused ST-REFRESH-BACKWARDS, not by the profile"
else
  bad "0255 7: an unknown profile under a recorded plugin newer than this one is refused ST-REFRESH-BACKWARDS, not by the profile" "$(s35_why)"
fi
# 8. H2: THE KEY ADDED AFTER A FULL STAMP is said as such: the stamp record names the ownership file.
s35_full "$S35/h"; git -C "$S35/h" rm -q .github/CODEOWNERS; s35_set "$S35/h" '.profile = "solo"'
s35_refresh "$S35/h"
if [[ "$S35_RC" -eq 0 && "$S35_OUT" == *"stamp recorded the full set here"* && "$S35_OUT" != *"CODEOWNERS: missing"* ]]; then
  ok "0255 8: a solo key over a full stamp's record is said: the stamp recorded the full set here and solo was recorded after it; nothing refused"
else
  bad "0255 8: a solo key over a full stamp's record is said: the stamp recorded the full set here and solo was recorded after it; nothing refused" "$(s35_why)"
fi
# 9. E4 AND H5: a solo key beside a present file, unfilled or filled: left byte for byte, said present.
s35_solo "$S35/p"; mkdir -p "$S35/p/.github"; cp "$ROOT/templates/root/github/CODEOWNERS.tmpl" "$S35/p/.github/CODEOWNERS"; s35_commit "$S35/p" unfilled
s35_refresh "$S35/p" --apply; P1_OUT="$S35_OUT"; P1_RC=$S35_RC
printf '* @someone\n' > "$S35/p/.github/CODEOWNERS"; s35_commit "$S35/p" filled
s35_refresh "$S35/p" --apply
if [[ "$P1_RC" -eq 0 && "$P1_OUT" == *"present and left in place"* && "$S35_RC" -eq 0 && "$S35_OUT" == *"present and left in place"* \
      && "$(cat "$S35/p/.github/CODEOWNERS")" == '* @someone' && "$(s35_jq .profile "$S35/p")" == solo ]]; then
  ok "0255 9: under solo an ownership file present, unfilled or filled, is left byte for byte and said present and left in place"
else
  bad "0255 9: under solo an ownership file present, unfilled or filled, is left byte for byte and said present and left in place" "unfilled rc=$P1_RC $(printf '%s' "$P1_OUT" | grep 'the profile' | cut -c1-160); $(s35_why)"
fi
# 9b. HB1: THE LINE IS ABSENT WHERE IT SHOULD BE: a full instance with its ownership file present is not told
# the file is present and left in place, in the report or the apply.
s35_full "$S35/pf"; S35_BAD=""
s35_refresh "$S35/pf"; [[ "$S35_RC" -eq 0 && -n "$S35_OUT" && "$S35_OUT" != *"present and left in place"* ]] || S35_BAD="report $(s35_why);"
s35_refresh "$S35/pf" --apply; [[ "$S35_RC" -eq 0 && -n "$S35_OUT" && "$S35_OUT" != *"present and left in place"* ]] || S35_BAD="$S35_BAD apply $(s35_why)"
if [[ -z "$S35_BAD" && -f "$S35/pf/.github/CODEOWNERS" ]]; then
  ok "0255 9b: a full instance with its ownership file present is not said present and left in place, in the report or the apply"
else
  bad "0255 9b: a full instance with its ownership file present is not said present and left in place, in the report or the apply" "$S35_BAD"
fi
fi; shard_region_end
# <<< SHARD-END solo-refresh-0255

# >>> SHARD-BEGIN solo-retrofit-0255 cost=2
if shard_region solo-retrofit-0255; then
S35="$WORK/s35t"; mkdir -p "$S35"
s35_kept() { # s35_kept <dir> <jq object> : a repository with src/, tests/ and a kept config, committed
  s35_git "$1" && mkdir -p "$1/src" "$1/tests" "$1/.claude" && echo a > "$1/src/a.sh" && echo t > "$1/tests/t.sh" \
    && jq -n "$2" > "$1/.claude/sdd.json" && s35_commit "$1" seed
}
# 10. H3: WITH A KEPT CONFIG THE STAMP READS ITS PROFILE, and refuses before any write whenever the answers differ.
S35_BAD=""
s35_kept "$S35/a" '{trunk:"main",roles:{src:"src",tests:"tests"}}'; S35_PRE="$(s35_snap "$S35/a")"
s35_stamp "$S35/a" 'mode=retrofit\nprofile=solo\n'
[[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-KEPT]"* && "$(s35_snap "$S35/a")" == "$S35_PRE" ]] || S35_BAD="$S35_BAD [solo onto kept full] $(s35_why);"
s35_kept "$S35/b" '{trunk:"main",roles:{src:"src",tests:"tests"},profile:"solo"}'; S35_PRE="$(s35_snap "$S35/b")"
s35_stamp "$S35/b" 'mode=retrofit\n'
[[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-KEPT]"* && "$(s35_snap "$S35/b")" == "$S35_PRE" ]] || S35_BAD="$S35_BAD [full onto kept solo] $(s35_why);"
s35_kept "$S35/c" '{trunk:"main",roles:{src:"src",tests:"tests"},profile:"Solo"}'; S35_PRE="$(s35_snap "$S35/c")"
s35_stamp "$S35/c" 'mode=retrofit\nprofile=solo\n'
[[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-UNKNOWN]"* && "$(s35_snap "$S35/c")" == "$S35_PRE" ]] || S35_BAD="$S35_BAD [kept unknown] $(s35_why);"
s35_kept "$S35/d" '{trunk:"main",roles:{src:"src",tests:"tests"},profile:"solo"}'
s35_stamp "$S35/d" 'mode=retrofit\nprofile=solo\n'
[[ "$S35_RC" -eq 0 && ! -e "$S35/d/.github/CODEOWNERS" && "$(s35_jq .profile "$S35/d")" == solo ]] || S35_BAD="$S35_BAD [solo onto kept solo] $(s35_why);"
if [[ -z "$S35_BAD" ]]; then
  ok "0255 10: a retrofit onto a kept config reads its profile: solo onto full and full onto solo are ST-PROFILE-KEPT, an unknown kept value ST-PROFILE-UNKNOWN, each before any write; solo onto solo stamps without the ownership file"
else
  bad "0255 10: a retrofit onto a kept config reads its profile: solo onto full and full onto solo are ST-PROFILE-KEPT, an unknown kept value ST-PROFILE-UNKNOWN, each before any write; solo onto solo stamps without the ownership file" "$S35_BAD"
fi
# 10b. A KEPT CONFIG THAT DOES NOT READ AS JSON records no profile: the full set stamps over it as before (the
# second reading of this spec found it refused), and an answer of solo, which could not be recorded, is refused.
S35_BAD=""
s35_git "$S35/e" && mkdir -p "$S35/e/src" "$S35/e/tests" "$S35/e/.claude" && echo a > "$S35/e/src/a.sh" && echo t > "$S35/e/tests/t.sh" \
  && printf '{ bad\n' > "$S35/e/.claude/sdd.json" && s35_commit "$S35/e" seed
/bin/cp -Rp "$S35/e" "$S35/f"; S35_PRE="$(s35_snap "$S35/f")"
s35_stamp "$S35/e" 'mode=retrofit\n'
[[ "$S35_RC" -eq 0 && "$S35_OUT" != *"ST-PROFILE"* && "$(cat "$S35/e/.claude/sdd.json")" == "{ bad" ]] || S35_BAD="$S35_BAD [full onto unreadable] $(s35_why);"
s35_stamp "$S35/f" 'mode=retrofit\nprofile=solo\n'
[[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-KEPT]"*"does not read as a JSON object"* && "$(s35_snap "$S35/f")" == "$S35_PRE" ]] || S35_BAD="$S35_BAD [solo onto unreadable] $(s35_why);"
S35_N=0
for s35k in '{"trunk":"main","profile":"solo"}\n{"profile":"forge"}' '{"trunk":"main"}\n{"profile":"solo"}'; do
  for s35a in 'mode=retrofit\n' 'mode=retrofit\nprofile=solo\n'; do
    S35_N=$((S35_N + 1)); S35_G="$S35/g$S35_N"
    s35_git "$S35_G" && mkdir -p "$S35_G/src" "$S35_G/tests" "$S35_G/.claude" && echo a > "$S35_G/src/a.sh" && echo t > "$S35_G/tests/t.sh" \
      && printf "$s35k\n" > "$S35_G/.claude/sdd.json" && s35_commit "$S35_G" seed; S35_PRE="$(s35_snap "$S35_G")"
    s35_stamp "$S35_G" "$s35a"
    [[ "$S35_RC" -eq 1 && "$S35_OUT" == *"[ST-PROFILE-UNKNOWN]"* && "$(s35_snap "$S35_G")" == "$S35_PRE" ]] || S35_BAD="$S35_BAD [two documents, $s35a] $(s35_why);"
  done
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 10b: a retrofit onto a kept config that is not JSON stamps the full set as before, and refuses an answer of solo ST-PROFILE-KEPT before any write; one holding two JSON documents is ST-PROFILE-UNKNOWN either way"
else
  bad "0255 10b: a retrofit onto a kept config that is not JSON stamps the full set as before, and refuses an answer of solo ST-PROFILE-KEPT before any write; one holding two JSON documents is ST-PROFILE-UNKNOWN either way" "$S35_BAD"
fi
# 10c. ABSENT IS THE FULL SET FOR EVER, A DAMAGED FILE TOO (C3, R1): a retrofit onto a kept config with no key,
# one document or two (with and without the newline between), stamps the full set as the cut's bytes do: exit 0,
# no profile line, the config left as it was.
S35_BAD=""
for s35s in one twonl nonl; do
  S35_G="$S35/rk$s35s"
  s35_git "$S35_G" && mkdir -p "$S35_G/src" "$S35_G/tests" "$S35_G/.claude" && echo a > "$S35_G/src/a.sh" && echo t > "$S35_G/tests/t.sh"
  case "$s35s" in
    one) printf '{"trunk":"main"}\n' > "$S35_G/.claude/sdd.json" ;;
    twonl) printf '{"trunk":"main"}\n{"note":"second"}\n' > "$S35_G/.claude/sdd.json" ;;
    nonl) printf '{"trunk":"main"}{}\n' > "$S35_G/.claude/sdd.json" ;;
  esac
  s35_commit "$S35_G" seed; S35_K="$(cat "$S35_G/.claude/sdd.json")"
  s35_stamp "$S35_G" 'mode=retrofit\n'
  [[ "$S35_RC" -eq 0 && "$(grep -ci 'profile' <<< "$S35_OUT")" -eq 0 && "$(cat "$S35_G/.claude/sdd.json")" == "$S35_K" ]] \
    || S35_BAD="$S35_BAD [$s35s retrofit] $(s35_why);"
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 10c: a retrofit onto a kept config with no profile key, one document or two (with and without the newline between), stamps the full set: exit 0, no profile line, the config kept"
else
  bad "0255 10c: a retrofit onto a kept config with no profile key, one document or two (with and without the newline between), stamps the full set: exit 0, no profile line, the config kept" "$S35_BAD"
fi
# 11. UNSTAMP OF A SOLO INSTANCE leaves the kept set and never names the ownership file.
s35_solo "$S35/un"
S35_RC=0; S35_OUT="$(s35_env bash "$ROOT/scripts/unstamp.sh" --yes "$S35/un" < /dev/null 2>&1)" || S35_RC=$?
S35_LEFT="$(cd "$S35/un" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | tr '\n' ' ')"
if [[ "$S35_RC" -eq 0 && "$S35_LEFT" == "./.claude/status.json ./specs/STATUS.md ./specs/TEMPLATE.md " && "$S35_OUT" != *CODEOWNERS* ]] \
   && ! git -C "$S35/un" config --get core.hooksPath >/dev/null; then
  ok "0255 11: unstamp of a solo instance leaves the status record and specs/ only, unsets the hooks path, and never names the ownership file"
else
  bad "0255 11: unstamp of a solo instance leaves the status record and specs/ only, unsets the hooks path, and never names the ownership file" "left: $S35_LEFT; $(s35_why)"
fi
fi; shard_region_end
# <<< SHARD-END solo-retrofit-0255

# >>> SHARD-BEGIN solo-forge-0255 cost=3
if shard_region solo-forge-0255; then
S35="$WORK/s35f"; mkdir -p "$S35"
S35_STUB="$WORK/s35-stub.sh"
cat > "$S35_STUB" <<'STUB'
#!/usr/bin/env bash
chk='{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"setlist forge check"}]}}'
case "$1" in repos/*/rules/*) printf '200\n[{"type":"pull_request","parameters":{"required_approving_review_count":1,"require_code_owner_review":false}},%s]\n' "$chk" ;; repos/*/protection) printf '404\n{"message":"Branch not protected"}\n' ;; *) printf '200\n{"allow_rebase_merge":false}\n' ;; esac
STUB
chmod +x "$S35_STUB"
s35_fc() { # s35_fc <instance> <head> [forge args...] -> S35_RC, S35_ERR
  local i="$1" h="$2"; shift 2
  S35_RC=0; S35_ERR="$(bash "$i/.claude/hooks/forge-check.sh" --instance "$i" --base main --head "$h" "$@" 2>&1 >/dev/null)" || S35_RC=$?
}
s35_line() { printf '%s\n' "$S35_ERR" | grep -F "[$1]" | head -n 1; }
# 13. H4: THE THREE OWNERSHIP SENTENCES READ THE BASE. Where the base carries an ownership file they read as
# before, byte for byte; where it carries none they say so and claim nothing about owners; the pull request
# that deletes the file is read by its base.
S35_BAD=""
for k in full solo; do
  if [[ "$k" == full ]]; then s35_full "$S35/$k"; else s35_solo "$S35/$k"; fi
  git -C "$S35/$k" checkout -q -b edit; s35_set "$S35/$k" '.diagram_command = "make d"'
  s35_fc "$S35/$k" edit --forge none; eval "S35_E_$k=\"\$(s35_line FC-ENFORCEMENT-PATH-TOUCHED)\""
  s35_fc "$S35/$k" edit --forge github --repo owner/repo --forge-query "$S35_STUB"; eval "S35_N_$k=\"\$(s35_line FC-NO-CODE-OWNER-REVIEW)\""
  [[ "$S35_RC" -eq 0 ]] || S35_BAD="$S35_BAD [$k rc=$S35_RC]"
done
[[ "$S35_E_full" == *"over the stamped CODEOWNERS, not this check."* && "$S35_N_full" == *"so the stamped CODEOWNERS names reviewers without requiring them"* ]] \
  || S35_BAD="$S35_BAD [full moved: $S35_E_full | $S35_N_full]"
[[ -n "$S35_E_solo" && "$S35_E_solo" != *"stamped CODEOWNERS"* && "$S35_E_solo" == *"no ownership file"* \
   && -n "$S35_N_solo" && "$S35_N_solo" != *"stamped CODEOWNERS"* && "$S35_N_solo" == *"no ownership file"* && "$S35_N_solo" == *"Require review from Code Owners"* ]] \
  || S35_BAD="$S35_BAD [solo: $S35_E_solo | $S35_N_solo]"
# The deletion is read by its base: a full instance's pull request that deletes the file reads the full sentence.
git -C "$S35/full" checkout -q main; git -C "$S35/full" checkout -q -b drop; git -C "$S35/full" rm -q .github/CODEOWNERS; s35_set "$S35/full" '.diagram_command = "make e"'
s35_fc "$S35/full" drop --forge none
[[ "$(s35_line FC-ENFORCEMENT-PATH-TOUCHED)" == *"over the stamped CODEOWNERS, not this check."* ]] || S35_BAD="$S35_BAD [deletion read by the head: $(s35_line FC-ENFORCEMENT-PATH-TOUCHED)]"
if [[ -z "$S35_BAD" ]]; then
  ok "0255 13: the forge check's ownership sentences read the base: present, as before byte for byte; absent, said absent with both fixes named; a pull request deleting the file is read by its base"
else
  bad "0255 13: the forge check's ownership sentences read the base: present, as before byte for byte; absent, said absent with both fixes named; a pull request deleting the file is read by its base" "$S35_BAD"
fi
# 13b. THE ABSENT FORM CLAIMS NO MORE THAN THE READ KNOWS (C3, the hostile reading's H-1): the check reads the
# base and no forge setting, so neither absent sentence says that no setting makes the edit reviewed.
# The refusal arm (forge custody) is read in the source: no sentence of the check says it.
if [[ -n "$S35_E_solo" && -n "$S35_N_solo" && "$S35_E_solo" != *"no setting"* && "$S35_N_solo" != *"no setting"* \
      && "$S35_E_solo" == *"no review by a named code owner can be required"* \
      && "$(grep -c 'no setting' "$ROOT/scripts/forge-check.sh")" -eq 0 && "$(grep -c 'no review by a named code owner can be required' "$ROOT/scripts/forge-check.sh")" -eq 2 ]]; then
  ok "0255 13b: the absent-base sentences say no review by a named code owner can be required, and never that no setting makes the edit reviewed"
else
  bad "0255 13b: the absent-base sentences say no review by a named code owner can be required, and never that no setting makes the edit reviewed" "[$S35_E_solo | $S35_N_solo]"
fi
# 13c. HB1: THE REFUSAL ARM UNDER FORGE CUSTODY, RUN. A forge-custody fixture (shard 16 prelude) on a trunk whose
# ruleset requires the check and a review but not review from Code Owners: refused FORGE-UNPROTECTED, and the
# sentence and its Next line read whole, once with an ownership file on the base and once without one.
S35_CO_TAIL=' requires this check but not review from Code Owners (the setting is "Require review from Code Owners", beside the required approving review; on a ruleset it is the pull_request rule'"'"'s require_code_owner_review). The check this forge runs is the pull request'"'"'s own copy, and '
S35_CO_PRESENT='the stamped CODEOWNERS makes an edit to it, to the hooks or to the workflow a reviewed change only under that setting, so under forge custody the notary could be rewritten by the pull request it judges.'
S35_CO_ABSENT='the base of this pull request carries no ownership file (.github/CODEOWNERS, CODEOWNERS or docs/CODEOWNERS), so no review by a named code owner can be required for an edit to it, to the hooks or to the workflow, and under forge custody the notary could be rewritten by the pull request it judges.'
S35_CO_NEXT_P='Next: turn on "Require review from Code Owners" for '
S35_CO_NEXT_A='Next: add an ownership file that puts /.githooks/, /.claude/, /specs/attest/ and /.github/ under a reviewer (/setlist:upgrade delivers the stamped one with its owner slot, run as /setlist:upgrade grow where .claude/sdd.json records solo), then turn on "Require review from Code Owners" for '
S35_BAD=""
for k in absent present; do
  fc_forge_fixture "$S35/cust-$k" trunk
  if [[ "$k" == present ]]; then mkdir -p "$S35/cust-$k/.github"; printf '/.githooks/ @team\n/.claude/ @team\n' > "$S35/cust-$k/.github/CODEOWNERS"; s35_commit "$S35/cust-$k" owners; fi
  s35_fc "$S35/cust-$k" spec/0002-other --forge github --repo owner/repo --forge-query "$S35_STUB"
  S35_L="$(printf '%s\n' "$S35_ERR" | grep -F -A1 'setlist forge check [FC-NO-CODE-OWNER-REVIEW]' | tr '\n' '|')"
  if [[ "$k" == present ]]; then S35_W="$S35_CO_TAIL$S35_CO_PRESENT|$S35_CO_NEXT_P"; else S35_W="$S35_CO_TAIL$S35_CO_ABSENT|$S35_CO_NEXT_A"; fi
  [[ "$S35_RC" -eq 1 && "$S35_L" == "setlist forge check [FC-NO-CODE-OWNER-REVIEW]: "*"$S35_W"* ]] || S35_BAD="$S35_BAD [$k rc=$S35_RC: $(printf "%s" "$S35_L" | cut -c400-1400)]"
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 13c: under forge custody the code-owner refusal runs, its sentence and Next line read whole with an ownership file on the base and without one"
else
  bad "0255 13c: under forge custody the code-owner refusal runs, its sentence and Next line read whole with an ownership file on the base and without one" "$S35_BAD"
fi
fi; shard_region_end
# <<< SHARD-END solo-forge-0255

# >>> SHARD-BEGIN solo-roles-0255 cost=1
if shard_region solo-roles-0255; then
S35="$WORK/s35o"; mkdir -p "$S35"
# 14. R15 (0250-I3): A RECORDED ROLE THAT NAMES NO DIRECTORY is named by the refresh, with the Next line of
# the refusal the first commit after the upgrade would meet; a report line, the exit unchanged. Each shape is
# read as the first value of "roles" and as the last: the hooks read every value, the last one included.
s35_full "$S35/r"; S35_BAD=""
for s35v in '""' '"."' '"./"' '"/"'; do
  for s35p in first last; do
    if [[ "$s35p" == first ]]; then s35_set "$S35/r" ".roles = {\"src\": $s35v, \"tests\": \"tests\"}"
    else s35_set "$S35/r" ".roles = {\"tests\": \"tests\", \"src\": $s35v}"; fi
    s35_refresh "$S35/r"
    [[ "$S35_RC" -eq 0 && "$S35_OUT" == *"SLH-ROLES-SHAPE"* && "$S35_OUT" == *"names no directory"* && "$S35_OUT" == *"replace"*"with the directory your code lives in"* ]] \
      || S35_BAD="$S35_BAD [$s35v $s35p] $(s35_why);"
  done
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 14: the refresh report names a recorded role that names no directory (empty, ., ./, /), as the first value of roles and as the last, with the Next line of SLH-ROLES-SHAPE, rc 0"
else
  bad "0255 14: the refresh report names a recorded role that names no directory (empty, ., ./, /), as the first value of roles and as the last, with the Next line of SLH-ROLES-SHAPE, rc 0" "$S35_BAD"
fi
# 14d. ROLES WITH NO STRING VALUE name no role: the hooks read no role path there and refuse nothing by name,
# so the report names none either.
S35_BAD=""
s35_set "$S35/r" '.roles = {"src": 5, "tests": 5}'
s35_refresh "$S35/r"
[[ "$S35_RC" -eq 0 && -n "$S35_OUT" && "$S35_OUT" != *"names no directory"* ]] || S35_BAD="$(s35_why)"
if [[ -z "$S35_BAD" ]]; then
  ok "0255 14d: roles with no string value are not named by the refresh report as a role that names no directory"
else
  bad "0255 14d: roles with no string value are not named by the refresh report as a role that names no directory" "$S35_BAD"
fi
# 14c. HB1: A ROLE THAT NAMES A DIRECTORY is not named: the line is absent for src, src/ and lib/core.
S35_BAD=""
for s35v in '"src"' '"src/"' '"lib/core"'; do
  s35_set "$S35/r" ".roles.src = $s35v"
  s35_refresh "$S35/r"
  [[ "$S35_RC" -eq 0 && -n "$S35_OUT" && "$S35_OUT" != *"SLH-ROLES-SHAPE"* && "$S35_OUT" != *"names no directory"* ]] || S35_BAD="$S35_BAD [$s35v] $(s35_why);"
done
if [[ -z "$S35_BAD" ]]; then
  ok "0255 14c: a recorded role that names a directory (src, src/, lib/core) is not named by the refresh report"
else
  bad "0255 14c: a recorded role that names a directory (src, src/, lib/core) is not named by the refresh report" "$S35_BAD"
fi
# 14b. THE REFRESH READS A ROLE AS THE HOOKS READ IT: its copy, rf_role_norm, against slh_role_norm_v of the hook
# library, on every shape below, so the two readings cannot part.
sed -n '/^rf_role_norm() {/,/^}/p' "$ROOT/scripts/refresh-instance.sh" > "$WORK/s35-rf-role-norm.sh"
S35_LS="$(bash -c '. "$1/templates/git-hooks/setlist-hook-lib.sh" >/dev/null 2>&1 || exit 3
  . "$2"; declare -F rf_role_norm >/dev/null || exit 4
  for r in "./" "" "/" "." "src" "src/" "./src/" ".//" "//" "a//b/" "././x" "/src" "src//" "./." "x/./"; do
    slh_role_norm_v "$r"; rf_role_norm "$r"
    [ "$SLH_ROLE_NORMED" = "$RF_ROLE_NORMED" ] || printf "[%s] hooks [%s] refresh [%s]; " "$r" "$SLH_ROLE_NORMED" "$RF_ROLE_NORMED"
  done' _ "$ROOT" "$WORK/s35-rf-role-norm.sh" 2>&1)"; S35_LRC=$?
if [[ "$S35_LRC" -eq 0 && -z "$S35_LS" ]]; then
  ok "0255 14b: the refresh reads a role path as the commit hooks read it (rf_role_norm equals slh_role_norm_v on fifteen shapes)"
else
  bad "0255 14b: the refresh reads a role path as the commit hooks read it (rf_role_norm equals slh_role_norm_v on fifteen shapes)" "rc=$S35_LRC $S35_LS"
fi
fi; shard_region_end
# <<< SHARD-END solo-roles-0255
