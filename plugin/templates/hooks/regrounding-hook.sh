#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

set -u

export LC_ALL=C

IFS= read -r -d '' INPUT || true
PROJ="$(cd "${CLAUDE_PROJECT_DIR:-.}" && pwd)"

# fail-open-ok: not a gate; outside an instance there is nothing to point at.
[[ -f "$PROJ/.claude/sdd.json" ]] || exit 0

ARMED_WHAT=""; ARMED_NAMES=""; ARMED_UNREADABLE=""
if [[ -d "$PROJ/.githooks" ]] && [[ -e "$PROJ/.git" || -L "$PROJ/.git" ]]; then
  armed_val() { # armed_val <key> -> the value as a report quotes it: one line, bounded, or "unset"
    local v rc
    v="$(env -u GIT_CONFIG_COUNT -u GIT_CONFIG_PARAMETERS git -C "$PROJ" config --get "$1" 2>/dev/null)"; rc=$?
    if [[ "$rc" -gt 1 ]]; then printf 'unreadable'; return 0; fi
    [[ "$rc" -eq 0 ]] || v=""
    v="${v//$'\n'/ }"; v="${v//$'\r'/ }"; v="${v//$'\t'/ }"
    local safe="${v//[^A-Za-z0-9._\/ :+=@-]/?}"
    if [[ -z "$v" ]]; then printf 'unset'
    elif [[ "$safe" != "$v" ]]; then printf '"%s" (characters outside a path set replaced with ?)' "${safe:0:80}"
    else printf '"%s"' "${safe:0:80}"; fi
  }
  armed_from() { # armed_from <key> -> " (set in <the file>)", or nothing when unset
    local o; o="$(env -u GIT_CONFIG_COUNT -u GIT_CONFIG_PARAMETERS git -C "$PROJ" config --show-origin --get "$1" 2>/dev/null)" || return 0
    o="${o%%$'\t'*}"; o="${o//[^A-Za-z0-9._\/ :+=@-]/?}"; printf ' (set in %s)' "${o:0:120}"
  }
  ARMED_HP="$(armed_val core.hooksPath)"; ARMED_FF="$(armed_val merge.ff)"
  [[ "$ARMED_HP" != "unreadable" ]] || ARMED_UNREADABLE="core.hooksPath"
  [[ "$ARMED_FF" != "unreadable" || -n "$ARMED_UNREADABLE" ]] || ARMED_UNREADABLE="merge.ff"
  if (cd "$PROJ" && unset GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS && IFS= read -r -d '' v < <(git config --type=path -z --get core.hooksPath 2>/dev/null) && for h in pre-{commit,merge-commit,push}; do [[ -x $v/$h ]] && cmp -s {"$v",.githooks}/$h || exit 1; done); then ARMED_HP='".githooks"'; fi
  if [[ "$ARMED_HP" != '".githooks"' ]]; then
    ARMED_WHAT="core.hooksPath is $ARMED_HP$(armed_from core.hooksPath)"; ARMED_NAMES="core.hooksPath is not .githooks"
  fi
  if [[ "$ARMED_FF" != '"false"' ]]; then
    ARMED_WHAT="${ARMED_WHAT:+$ARMED_WHAT and }merge.ff is $ARMED_FF$(armed_from merge.ff)"
    ARMED_NAMES="${ARMED_NAMES:+$ARMED_NAMES and }merge.ff is not false"
  fi
fi
ARMED_LINE=""; ARMED_LIT=""
if [[ -n "$ARMED_UNREADABLE" ]]; then
  ARMED_WHAT=""; ARMED_NAMES=""
  ARMED_LINE="[SR-CONFIG-UNREADABLE] this clone's git configuration could not be read (git config --get $ARMED_UNREADABLE failed), so whether the git hooks are armed is unknown here and nothing about them is claimed. Check that git runs and that .git/config is readable. This is a report; nothing here refuses."
  ARMED_LIT="$ARMED_LINE"
elif [[ -n "$ARMED_WHAT" ]]; then
  ARMED_FIX="Run /setlist-sdd:upgrade to restore them."
  ARMED_GD="$(git -C "$PROJ" rev-parse --git-dir 2>/dev/null)" || ARMED_GD=""
  ARMED_CD="$(git -C "$PROJ" rev-parse --git-common-dir 2>/dev/null)" || ARMED_CD=""
  [[ -n "$ARMED_GD" && -n "$ARMED_CD" && "$ARMED_GD" != "$ARMED_CD" ]] && ARMED_FIX="Run /setlist-sdd:upgrade from the main worktree to restore them: this is a linked worktree, and its hooks setting lives in the shared config."
  if [[ "$ARMED_HP" != '".githooks"' ]]; then
    ARMED_TAIL="where Setlist stamps core.hooksPath .githooks and merge.ff false, so this clone's commits, merges and pushes may run no Setlist hook. $ARMED_FIX This is a report; nothing here refuses."
  else
    ARMED_TAIL="where Setlist stamps merge.ff false, so a fast-forward merge in this clone skips pre-merge-commit, the hook that checks a merge; commits and pushes still run theirs. $ARMED_FIX This is a report; nothing here refuses."
  fi
  ARMED_LINE="[SR-HOOKS-NOT-ARMED] the git hooks are not armed: $ARMED_WHAT, $ARMED_TAIL"
  ARMED_LIT="[SR-HOOKS-NOT-ARMED] the git hooks are not armed: $ARMED_NAMES, $ARMED_TAIL"
fi
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
ARMED_JQ=1
if ! command -v jq >/dev/null 2>&1 || [[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" != "x" ]]; then ARMED_JQ=0; fi
if [[ ! -f "$PROJ/specs/STATUS.md" && -n "$ARMED_LINE" ]]; then
  if [[ "$ARMED_JQ" == 1 ]]; then
    printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' "$(printf '%s' "$ARMED_LINE" | jq -Rs .)"
  else
    printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$ARMED_LIT"
  fi
  # fail-open-ok: not a gate; the armed report was delivered and there is no page to point at yet.
  exit 0
fi
# fail-open-ok: not a gate; the pointer target does not exist yet.
[[ -f "$PROJ/specs/STATUS.md" ]] || exit 0

if ! command -v jq >/dev/null 2>&1 || [[ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" != "x" ]]; then
  printf '%s' '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"'
  [[ -n "$ARMED_LIT" ]] && printf '%s\\n\\n' "$ARMED_LIT"
  printf '%s\n' 'Setlist re-grounding (the read budget, framework Part 2): before anything else, read specs/STATUS.md, then the active spec it names. '\
'WARNING: jq is not usable on this machine (it is missing, or it is installed but exits nonzero or prints nothing), so the two PreToolUse hooks are degraded: the scope hook will report its verdict while PERMITTING the writes it governs, and the bypass deny will say nothing and deny nothing; the git hooks are the layer that refuses, and they will refuse the commits and merges they govern until '\
'this is fixed. Run jq --version to see which it is, then install or repair jq (apt-get install jq, brew install jq, or the package manager for this system) before continuing."}}'
  # fail-open-ok: not a pass; the pointer plus the jq warning was delivered.
  exit 0
fi

SOURCE="$(printf '%s' "$INPUT" | jq -r '.source // "startup"' 2>/dev/null || printf 'startup')"

case "$SOURCE" in
  compact)
    MSG="Setlist re-grounding (post-compaction, framework Part 2): the context was just summarized, and a summary of the spec is not the spec. Re-read specs/STATUS.md and the ACTIVE spec it names before continuing."
    ;;
  resume)
    MSG="Setlist re-grounding (resumed session, framework Part 2): re-read specs/STATUS.md and the active spec it names before continuing; the repo may have moved since this conversation last ran."
    ;;
  *)
    MSG="Setlist re-grounding (the read budget, framework Part 2): before anything else, read specs/STATUS.md, then the active spec it names. Load owner docs only as the spec's header directs; everything else is reference material."
    ;;
esac

# behavioural lockstep (scripts/spec-hash.sh, this inline copy, and the verifier
# the live-text program of the git-hook library as a copy, byte for byte, and the suite holds the two equal.
RG_LIVE_TEXT_AWK='{ __l=$0; sub(/\r$/,"",__l); __para=PARA; PARA=0; if (incmt) { if (index(__l, "-->")) incmt = 0; next } if (inhtml) { if (index(tolower(__l), htag)) inhtml = 0; next } if (!fence) { while ((__ci=index(__l, "<!--")) > 0) { __after=substr(__l, __ci+2); __cj=index(__after, "-->"); if (__cj > 0) { __l = substr(__l, 1, __ci-1) substr(__after, __cj+3) } else { __l = substr(__l, 1, __ci-1); incmt = 1; break } } } __t=__l; __d=0; while (1) { __save=__t; sub(/^ ? ? ?/,"",__t); if (__t ~ /^>/) { sub(/^> ?/,"",__t); __d++ } else { __t=__save; break } } if (fence) { if (__d==fbq && !(__t ~ /^(    |\t)/)) { __x=__t; sub(/^[[:space:]]*/,"",__x); __c=substr(__x,1,1); if (__c==fch) { __m=0; while(substr(__x,__m+1,1)==__c) __m++; __raw=substr(__x,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=flen && __r=="") fence=0 } } next } __hx=tolower(__t); sub(/^[[:space:]]*/,"",__hx); if (__hx ~ /^<(script|style|textarea|pre)([ \t>]|$)/) { if (__hx ~ /^<script/) htag="</script>"; else if (__hx ~ /^<style/) htag="</style>"; else if (__hx ~ /^<textarea/) htag="</textarea>"; else htag="</pre>"; if (index(__hx, htag)) { next } inhtml=1; next } __ic=__t; __peeled=0; while (1) { __s2=__ic; sub(/^ ? ? ?/,"",__ic); if (__ic ~ /^([-*+]|[0-9]+[.)])[ \t]/) { sub(/^([-*+]|[0-9]+[.)]) ?/,"",__ic); __peeled=1 } else if (__ic ~ /^>/) { sub(/^> ?/,"",__ic); __peeled=1 } else { __ic=__s2; break } } if (__peeled && __ic ~ /^(    |\t)/) { next } if (__d>0 && __t ~ /^(    |\t)/) { next } if (__d==0 && __t ~ /^(    |\t)/) { if (!__para) next } __o=__t; sub(/^([-*+]|[0-9]+[.)])[[:space:]]+/,"",__o); sub(/^[[:space:]]*/,"",__o); __c=substr(__o,1,1); if (__c=="`" || __c=="~") { __m=0; while(substr(__o,__m+1,1)==__c) __m++; __raw=substr(__o,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=3 && !(__c=="`" && index(__raw,"`"))) { fence=1; fch=__c; flen=__m; fbq=__d; next } } if ((__d>0 || __peeled) && __ic ~ /^[[:space:]]*[|]/) next; print __l; if (__l ~ /^[[:space:]]*$/) { intable=0 } else if (__d==0) { __ps=__t; sub(/^[[:space:]]*/,"",__ps); if (__ps ~ /^\|?[ \t|:-]*-[ \t|:-]*$/ && index(__ps,"|")) { intable=1 } else if (index(__ps,"|") && intable) { } else { intable=0; if (!(__ps ~ /^#+([ \t]|$)/) && !(__ps ~ /^[-=]+[ \t]*$/) && !(__ps ~ /^[*_]+[ \t]*$/)) PARA=1 } } }'
SPEC_NUM="$(awk "$RG_LIVE_TEXT_AWK" "$PROJ/specs/STATUS.md" 2>/dev/null | awk '
  function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x }
  { l = $0; sub(/\r$/, "", l); n = split(l, f, "|"); if (n >= 4 && toupper(trim(f[4])) == "ACTIVE") { print trim(f[2]); exit } }
' 2>/dev/null || true)"

if [[ -n "$SPEC_NUM" ]]; then
  SPEC_FILE="$(ls "$PROJ/specs/${SPEC_NUM}"-*.md 2>/dev/null | head -n1 || true)"
  if [[ -n "$SPEC_FILE" && -f "$SPEC_FILE" ]]; then
    SPEC_SHOWN="${SPEC_FILE##*/}"; SPEC_EDIT=""
    SPEC_SAFE="${SPEC_SHOWN//[^A-Za-z0-9._\/ :+=@-]/?}"
    [[ "$SPEC_SAFE" == "$SPEC_SHOWN" ]] || SPEC_EDIT=" (characters outside a path set replaced with ?)"
    if [[ "${#SPEC_SAFE}" -gt 80 ]]; then SPEC_SAFE="${SPEC_SAFE:0:80}"; SPEC_EDIT="$SPEC_EDIT (cut at 80 characters)"; fi
    SPEC_SHOWN="\"$SPEC_SAFE\"$SPEC_EDIT"
    RECORDED="$(grep -m1 -E '^[-*+[:space:]]*Spec-hash:' "$SPEC_FILE" 2>/dev/null \
      | sed -E 's/^[-*+[:space:]]*Spec-hash:[[:space:]]*//' | tr -d '[:space:]' || true)"
    if [[ -n "$RECORDED" ]]; then
      SPEC_HASHER=""
      if command -v sha256sum >/dev/null 2>&1; then SPEC_HASHER=sha256sum
      elif command -v shasum >/dev/null 2>&1; then SPEC_HASHER=shasum
      fi
      if [[ -z "$SPEC_HASHER" ]]; then
        MSG="$MSG

SPEC INTEGRITY: UNVERIFIED. Neither sha256sum nor shasum is available on this machine, so the active spec's Spec-hash could not be checked and this session cannot tell you whether $SPEC_SHOWN changed after approval. That is not the same as no drift. Install coreutils or perl, then restart the session."
      else
        if [[ "$SPEC_HASHER" == "sha256sum" ]]; then
          ACTUAL="$(awk '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0; if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 } if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } } END { if (!e && o && h) e = h; n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }' "$SPEC_FILE" | awk '!d && /^[-*+[:space:]]*Spec-hash:/ { d = 1; next } 1' | sha256sum | cut -d' ' -f1)"
        else
          ACTUAL="$(awk '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0; if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 } if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } } END { if (!e && o && h) e = h; n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }' "$SPEC_FILE" | awk '!d && /^[-*+[:space:]]*Spec-hash:/ { d = 1; next } 1' | shasum -a 256 | cut -d' ' -f1)"
        fi
        if [[ -z "$ACTUAL" ]]; then
          MSG="$MSG

SPEC INTEGRITY: UNVERIFIED. A sha256 tool is installed but produced no digest on this machine, so the active spec's Spec-hash could not be checked and this session cannot tell you whether $SPEC_SHOWN changed after approval. That is not the same as no drift. Run sha256sum --version (or shasum -a 256 </dev/null) to see the failure."
        elif [[ "$ACTUAL" != "$RECORDED" ]]; then
          MSG="$MSG

SPEC DRIFT: the active spec $SPEC_SHOWN has CHANGED since it was approved. Its recorded Spec-hash does not match its current content above the Closing report. Stop and resolve this before building: either revert the edit, or route the change through Status REVISED with Planner sign-off and let /setlist-sdd:checkpoint rewrite the hash when it returns to ACTIVE. \
Building against text nobody approved is the failure this field exists to catch. (Edits to the Closing report itself are excluded from the hash and never trigger this.) This notice is a WARNING and nothing here verifies an approval: the approval attestation is verified at the git-hook layer, which is the only layer that can refuse, and this advisory does not read it."
        fi
      fi
    fi
  fi
fi

if [[ -e "$PROJ/.git" || -L "$PROJ/.git" ]]; then
  RB_TRUNK="$(jq -r '.trunk // "main" | if . == "" then "main" else . end' "$PROJ/.claude/sdd.json" 2>/dev/null)"
  RB_REMOTE="$(git -C "$PROJ" config --get "branch.${RB_TRUNK:-main}.remote" 2>/dev/null)"
  [[ "$RB_REMOTE" == "." ]] && RB_REMOTE=""
  if [[ -z "$RB_REMOTE" ]] && git -C "$PROJ" remote 2>/dev/null | grep -qx origin; then RB_REMOTE=origin; fi
  if [[ -n "$RB_REMOTE" ]]; then
    if RB_LIST="$(git -C "$PROJ" for-each-ref --format='%(refname)' "refs/remotes/$RB_REMOTE/spec/" 2>/dev/null)"; then
      RB_OWN=""
      [[ -n "${SPEC_FILE:-}" ]] && RB_OWN="spec/$(basename "$SPEC_FILE" .md)"
      RB_SHOWN=""; RB_N=0; RB_REFS=(); RB_NAMES=""
      while IFS= read -r RB_B; do
        [[ -n "$RB_B" ]] || continue
        RB_B="${RB_B#"refs/remotes/$RB_REMOTE/"}"
        [[ -n "$RB_OWN" && "$RB_B" == "$RB_OWN" ]] && continue
        RB_N=$((RB_N + 1))
        RB_REFS+=("refs/remotes/$RB_REMOTE/$RB_B")
        RB_NAMES="${RB_NAMES:+$RB_NAMES
}$RB_B"
        [[ "$RB_N" -le 10 ]] || continue
        RB_SAFE="${RB_B//[^A-Za-z0-9._\/ :+=@-]/?}"
        RB_EDIT=""
        [[ "$RB_SAFE" == "$RB_B" ]] || RB_EDIT=" (characters outside a path set replaced with ?)"
        [[ "${#RB_SAFE}" -le 80 ]] || RB_EDIT="$RB_EDIT (cut at 80 characters)"
        RB_SHOWN="${RB_SHOWN:+$RB_SHOWN, }${RB_SAFE:0:80}$RB_EDIT"
      done <<< "$RB_LIST"
      if [[ "$RB_N" -gt 0 ]]; then
        RB_AGE="of unknown age"; RB_T=""
        RB_URL="$(git -C "$PROJ" config --get "remote.$RB_REMOTE.url" 2>/dev/null)" || RB_URL=""
        while [[ "$RB_URL" == */ ]]; do RB_URL="${RB_URL%/}"; done
        RB_URL="${RB_URL%.git}"
        if [[ "$RB_URL" =~ ^([A-Za-z][A-Za-z0-9+.-]*://)[^/@]*@(.*)$ ]]; then RB_URL="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
        elif [[ "$RB_URL" =~ ^[^/:@]+@([^/:]+:.*)$ ]]; then RB_URL="${BASH_REMATCH[1]}"; fi
        for RB_FH in "$(git -C "$PROJ" rev-parse --git-path FETCH_HEAD 2>/dev/null)" "$(git -C "$PROJ" rev-parse --git-common-dir 2>/dev/null)/FETCH_HEAD"; do
          case "$RB_FH" in ''|/*|[A-Za-z]:[/\\]*) ;; *) RB_FH="$PROJ/$RB_FH" ;; esac
          [[ -f "$RB_FH" ]] || continue
          [[ -n "$RB_URL" ]] || continue
          RB_U="$RB_URL" RB_W="$RB_NAMES" awk '
            BEGIN { n = split(ENVIRON["RB_W"], w, "\n"); for (i = 1; i <= n; i++) need[w[i]] = 1; tail = "'\'' of " ENVIRON["RB_U"] }
            {
              k = index($0, "\tbranch '\''"); if (!k) next
              rest = substr($0, k + 9)
              if (length(rest) <= length(tail) || substr(rest, length(rest) - length(tail) + 1) != tail) next
              got[substr(rest, 1, length(rest) - length(tail))] = 1
            }
            END { if (n == 0) exit 1; for (b in need) if (!(b in got)) exit 1; exit 0 }' "$RB_FH" 2>/dev/null || continue
          RB_M="$(date -r "$RB_FH" +%s 2>/dev/null)" || continue
          [[ "$RB_M" =~ ^[0-9]+$ ]] || continue
          [[ -z "$RB_T" || "$RB_M" -gt "$RB_T" ]] && RB_T="$RB_M"
        done
        if [[ -z "$RB_T" ]]; then
          for RB_R in ${RB_REFS[@]+"${RB_REFS[@]}"}; do
            RB_G="$(git -C "$PROJ" reflog show --no-show-signature --no-color -1 --format=%gd --date=unix "$RB_R" 2>/dev/null)" || RB_G=""
            RB_M="${RB_G##*@\{}"; RB_M="${RB_M%\}}"
            if ! [[ "$RB_M" =~ ^[0-9]+$ ]]; then RB_T=""; break; fi
            [[ -z "$RB_T" || "$RB_M" -lt "$RB_T" ]] && RB_T="$RB_M"
          done
        fi
        if [[ -n "$RB_T" ]]; then
          RB_S=$(( $(date +%s) - RB_T ))
          if [[ "$RB_S" -lt 0 ]]; then RB_AGE="of unknown age"
          elif [[ "$RB_S" -ge 86400 ]]; then RB_AGE="$((RB_S / 86400)) days old"
          elif [[ "$RB_S" -ge 3600 ]]; then RB_AGE="$((RB_S / 3600)) hours old"
          else RB_AGE="under an hour old"; fi
        fi
        [[ "$RB_N" -gt 10 ]] && RB_SHOWN="$RB_SHOWN, and $((RB_N - 10)) more"
        MSG="$MSG

OTHER SPEC BRANCHES ON THE REMOTE, as the last fetch left them ($RB_AGE; this hook makes no network call): $RB_SHOWN. Each is a spec someone else may hold. Before you cut or flip a spec, run /setlist-sdd:board, which reads the remote live and names who holds each spec and what collides."
      fi
    else
      MSG="$MSG

OTHER SPEC BRANCHES ON THE REMOTE: not read (git branch -r failed in this clone); /setlist-sdd:board reads the remote live."
    fi
  fi
fi

[[ -n "$ARMED_LINE" ]] && MSG="$ARMED_LINE

$MSG"
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' \
  "$(printf '%s' "$MSG" | jq -Rs .)"
# fail-open-ok: not a gate; the re-grounding pointer above is the output.
exit 0
