#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -u


json_str() {
  local s="$1"
  s="${s//\\/\\\\}"; s="${s//\"/\\\"}"; s="${s//$'\n'/\\n}"; s="${s//$'\t'/\\t}"
  printf '"%s"' "$s"
}

refuse() { # refuse <code> <reason> [<next>]  -> the block, on stdout, exit 0
  local code="$1" reason="${JQ_NOTE}$2"
  [ -z "${3:-}" ] || reason="$reason"$'\n'"Next: $3"
  ADV_CODE="$code"
  printf '{"decision":"block","reason":%s,"setlistAdvisory":{"gate":"stop","verdict":"block","code":%s,"reason":%s}}\n' \
    "$(json_str "setlist stop hook: $reason")" "$(json_str "$ADV_CODE")" "$(json_str "$reason")"
  # fail-open-ok: this exit 0 delivers a BLOCK, not an allow: the harness reads
  exit 0
}

IFS= read -r -d '' INPUT || true

case "$INPUT" in
  # fail-open-ok: the harness has already marked this turn a continuation of a
  *'"stop_hook_active":true'*|*'"stop_hook_active": true'*) exit 0 ;;
esac

{
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
} 2>/dev/null
PROJ="${CLAUDE_PROJECT_DIR:-}"
if [[ -z "$PROJ" ]]; then
  PROJ="$(printf '%s' "$INPUT" | jq -r '.cwd // empty' 2>/dev/null || true)"
  [[ -n "$PROJ" ]] || PROJ="$(pwd -P)"
fi
# fail-open-ok: no sdd.json on the checked-out branch means this is not a Setlist
[[ -f "$PROJ/.claude/sdd.json" ]] || exit 0

# fail-open-ok: no .git at the root is the state /setlist-sdd:new leaves by design
[[ -e "$PROJ/.git" || -L "$PROJ/.git" ]] || exit 0

payload_model() { # payload_model -> SERVED, the model or ""
  local r="${INPUT%%\"hook_event_name\"*}" gap="" str="" prev="" depth=0 o c LC_ALL=C
  local ob='{' os='[' cb='}' cs=']'
  SERVED=""; [ "${#r}" -lt "${#INPUT}" ] && [ "${#r}" -le 16384 ] || return 0
  r="${r//\\\\/?}"; r="${r//\\\"/?}"
  while [[ "$r" == *\"*\"* ]]; do
    gap="${r%%\"*}"; r="${r#*\"}"; str="${r%%\"*}"; r="${r#*\"}"
    o="${gap//"$ob"/}"; o="${o//"$os"/}"; c="${gap//"$cb"/}"; c="${c//"$cs"/}"; depth=$((depth + ${#c} - ${#o}))
    if [ "$prev" = model ] && [ "$depth" -eq 1 ] && [ "${gap//[[:space:]]/}" = : ]; then SERVED="$str"; break; fi
    prev="$str"
  done
  o="${SERVED//"$os"/}"; o="${o//"$cs"/}"
  case "$o" in *[!A-Za-z0-9._:/@-]*) SERVED="" ;; esac
  [ "${#SERVED}" -le 100 ] || SERVED=""
}
record_model() {
  local d f t
  payload_model; [ -n "$SERVED" ] || return 0
  t="$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null)" && [ -n "$t" ] || return 0
  d="$(git -C "$PROJ" rev-parse --absolute-git-dir 2>/dev/null)" || return 0
  f="$d/setlist-served-model"
  if [ -L "$f" ] || [ -d "$f" ] || [ -L "$f.$$" ] || [ -e "$f.$$" ]; then return 0; fi
  ( set -C; printf '%s %s\n' "$SERVED" "$t" > "$f.$$" ) 2>/dev/null && mv -f "$f.$$" "$f" 2>/dev/null || rm -f "$f.$$" 2>/dev/null
  return 0
}

JQ_NOTE=""
if [[ "$(printf '{"probe":"x"}' 2>/dev/null | jq -r '.probe' 2>/dev/null)" != "x" ]]; then
  JQ_NOTE="[SP-JQ-BROKEN]: jq is broken here; run jq --version. "
fi

bound_paths() { # bound_paths <count> <name> -> the name bounded, quoted, plus how many more
  local n="$1" v="$2" s LC_ALL=C
  s="${v//[^A-Za-z0-9._\/ :+=@-]/?}"
  if [[ "${#s}" -gt 36 ]]; then s="${s:0:16}...${s: -17}"; fi
  printf '"%s"' "$s"
  if [[ "$n" -gt 1000 ]]; then printf ' and 999+ more'
  elif [[ "$n" -gt 1 ]]; then printf ' and %d more' "$((n - 1))"; fi
}
EDITED=' (characters outside a path set replaced with ?)'

if ! git -C "$PROJ" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  PROJ_R="$(bound_paths 1 "$PROJ")"; E=""; case "$PROJ_R" in *'?'*) E="$EDITED" ;; esac
  refuse SP-NO-GIT "[SP-NO-GIT]: git could not read $PROJ_R as a work tree (git missing from PATH, a corrupt .git, or not the instance root), so the spec record cannot be checked.$E" "run git status in the project root to see the failure, repair it, then end the turn."
fi
GIT_TOP="$(git -C "$PROJ" rev-parse --show-toplevel 2>/dev/null)" || GIT_TOP=""
if [[ -z "$GIT_TOP" ]] || ! [[ "$GIT_TOP" -ef "$PROJ" ]]; then
  PROJ_R="$(bound_paths 1 "$PROJ")"; TOP_R="no repository"; [[ -z "$GIT_TOP" ]] || TOP_R="$(bound_paths 1 "$GIT_TOP")"
  E=""; case "$PROJ_R$TOP_R" in *'?'*) E="$EDITED" ;; esac
  refuse SP-NO-GIT "[SP-NO-GIT]: git read $TOP_R in place of $PROJ_R, so the spec record cannot be checked.$E" "run git status in the project root, repair its .git, then end the turn."
fi
record_model

UNSTAGED_STATUS=""; N_SPECS=0; FIRST_SPEC=""; N_UNTRACKED=0; FIRST_UNTRACKED=""; STATUS_RC=""
while IFS= read -r -d '' rec; do
  case "$rec" in '#rc='*) STATUS_RC="${rec#\#rc=}"; continue ;; esac
  [[ -n "$rec" ]] || continue
  x="${rec:0:1}"; y="${rec:1:1}"; path="${rec:3}"
  case "$x" in R|C) IFS= read -r -d '' _ || true ;; esac
  if [[ "$x$y" == "??" ]]; then
    case "$path" in *.md) N_UNTRACKED=$((N_UNTRACKED + 1)); [[ -n "$FIRST_UNTRACKED" ]] || FIRST_UNTRACKED="$path" ;; *) continue ;; esac
  fi
  if [[ "$x$y" == "??" || "$y" != " " ]]; then
    case "$path" in
      specs/STATUS.md) UNSTAGED_STATUS="$path" ;;
      *) N_SPECS=$((N_SPECS + 1)); [[ -n "$FIRST_SPEC" ]] || FIRST_SPEC="$path" ;;
    esac
  fi
done < <(git -C "$PROJ" status --porcelain=v1 -z --untracked-files=all -- specs/ 2>/dev/null; printf '#rc=%s\0' "$?")
if [[ "$STATUS_RC" != "0" ]]; then
  PROJ_R="$(bound_paths 1 "$PROJ")"; E=""; case "$PROJ_R" in *'?'*) E="$EDITED" ;; esac
  refuse SP-NO-GIT "[SP-NO-GIT]: git status -- specs/ failed in $PROJ_R, so the spec record cannot be checked.$E" "run git status -- specs/ in the project root to see the failure, repair it, then end the turn."
fi

SPECS_R=""; [[ "$N_SPECS" -eq 0 ]] || SPECS_R="$(bound_paths "$N_SPECS" "$FIRST_SPEC")"
UNTRACKED_NOTE=""; UNTRACKED_R=""
if [[ "$N_UNTRACKED" -gt 0 ]]; then
  UNTRACKED_R="$(bound_paths "$N_UNTRACKED" "$FIRST_UNTRACKED")"
  UNTRACKED_NOTE=" Untracked: $UNTRACKED_R; git add specs/ or remove it."
fi
EDIT_NOTE=""; case "$SPECS_R$UNTRACKED_R" in *'?'*) EDIT_NOTE="$EDITED" ;; esac
if [[ -n "$UNSTAGED_STATUS" && "$N_SPECS" -gt 0 ]]; then
  refuse SP-UNSTAGED-STATUS "[SP-UNSTAGED-STATUS]: STATUS.md and $SPECS_R are unstaged; the next session reads the committed page.$UNTRACKED_NOTE$EDIT_NOTE Use git restore on what was not meant. Refuses once." "run git add specs/ and commit it, then end the turn."
elif [[ -n "$UNSTAGED_STATUS" ]]; then
  refuse SP-UNSTAGED-STATUS "[SP-UNSTAGED-STATUS]: specs/STATUS.md is unstaged, and the next session re-grounds on the committed page. Use git restore on it if it was not meant. Refuses once." "run git add specs/STATUS.md and commit it with its work, then end the turn."
elif [[ "$N_SPECS" -gt 0 ]]; then
  refuse SP-UNSTAGED-SPEC "[SP-UNSTAGED-SPEC]: the spec record ($SPECS_R) is unstaged; the next session reads the committed page.$UNTRACKED_NOTE$EDIT_NOTE Use git restore on what was not meant. Refuses once." "run git add specs/ and commit it, then end the turn."
fi

# fail-open-ok: every file under specs/ is committed or staged, which is the
exit 0
