#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# forge-check.sh - the forge check.
# Stamped to .claude/hooks/forge-check.sh
# beside the trunk audit; run by the CI of a pull request as a REQUIRED status check.
#
# Usage:
#   forge-check.sh --base <ref-or-sha> --head <sha> [--instance <dir>]
#                  [--forge github|none] [--repo <owner/name>] [--author <login>]
#                  [--protection-file <path>] [--forge-query <command>]
# stdout: exactly ONE token, the last line
# stderr: every refusal in the register of the hooks, codes bracketed
# exit:   0 on PASS, 1 on any refusal, 2 when the check could not run at all
#
# THE FACT THAT DECIDES EVERYTHING (design section 2): a pull request has no
# trunk history. It has a base, a head, and a merge the forge has not made. The
# trunk audit reads history and the close verification reads an index, so this
# check MAKES the merge it audits, in a scratch clone of the checkout, and asks
# the same questions the git hooks ask of it, in this order, cheapest first:
#
#   1. toolchain and checkout (a shallow clone has no history to read)
#   2. the instance (.claude/sdd.json at the head; the base is the trunk)
#   3. the scratch merge (--no-ff --no-commit, under a fixed identity)
#   4. the close verification over the merge index (the pre-merge-commit predicate)
#   5. the attestation walk over the range (the pre-push predicate), with custody
#      C, its arm answered HERE rather than deferred
#   6. the content scan over the range (the pre-push predicate)
#   7. the third gate tier (`push`) in the merged worktree
#   8. the merge committed, and the trunk audit over it (the pre-push predicate)
#   9. the forge questions (the protection of the trunk read from BOTH endpoints,
#      rulesets and classic protection, as the union the forge enforces;
#      the merge method from the repository flag AND the ruleset
#      allowed_merge_methods; the code-owner review setting from BOTH
#      endpoints as a union; and the CODEOWNERS bridge), read from
#      the answers the workflow wrote with the identity of the job itself
#  10. PASS, once, on stdout, naming the declared custody
#
# THE FORGE PROFILE ("profile": "forge" in .claude/sdd.json on the trunk, the check
# added to a repository alone) asks steps 1 to 3, 3b, 6, 7, 8b and the reports of 9,
# and not 4, 5, 8 or the ownership bridge: no spec question, no trunk audit. Its
# pass line names the profile. Step 2 says how the profile is read.
#
# IT READS THE STAMPED BYTES OF THE CHECKOUT ITSELF, measured against how pre-push
# resolves the audit today (templates/git-hooks/pre-push, the AUDIT and LIB
# loops): $CLAUDE_PLUGIN_ROOT/scripts/trunk-audit.sh, else the stamped
# .claude/hooks/trunk-audit.sh; the library beside the hooks in .githooks/. On a
# runner without the plugin, which is what CI is, that is exactly what pre-push
# runs, so this check verifies what pre-push verifies and nothing more. Nothing
# is fetched: a second copy of the mechanism could disagree with the first, and a network
# fetch is a thing a required check fails on. The suite pins the
# resolution of this file to that of pre-push over the same tree. And on a pull_request event the
# checkout IS the merge of the pull request, so the stamped bytes read here, this
# file among them, are those of the pull request: what makes an edit to them a
# reviewed change is the "Require review from Code Owners" forge setting over
# the stamped CODEOWNERS, which is what that setting is for, why step 9 reads it
# from both endpoints, why custody C refuses without it, and why step 3b names
# such an edit on the pull request. Running the base ref copies
# instead would not help: the workflow definition belongs to the pull request too, so
# base-ref scripts run by it move the question one file up without answering
# it, and two copies of one mechanism is the shape avoided above.
#
# THERE IS NO ESCAPE. SETLIST_SKIP_HOOKS and SETLIST_SKIP_TRUNK_AUDIT are not
# read. A workflow that wants to skip the check edits the workflow, which the
# stamped CODEOWNERS makes a reviewed change under the forge code-owner
# setting. Nothing on stderr names an escape.
#
# NEVER A PASS ON ABSENCE. A forge that does not answer
# refuses under custody C; a check that died prints nothing, which the workflow
# refuses by construction; the one verdict on nothing is a pull request whose
# base is not the recorded trunk, and that is a statement that the predicate has
# no subject, said out loud.
#
# THE FORGE ANSWERS COME FROM A FILE. This check reads no
# credential and makes no network call. The stamped workflow asks the forge, in
# a step before this one, every question this check asks it (through the
# forge action itself and the job token itself) and passes the answers as
# --protection-file <path>: one JSON object keyed by the API path, each value
# {"status": <the HTTP status, or null when the forge did not answer>, "body":
# <the body as the forge gave it>}. A path the file does not carry, a null
# status, or a file that is absent or not JSON is "no answer", which every
# caller below reads as UNVERIFIABLE, never as absence. With neither a file nor
# the seam below, every forge question is unanswered.
#
# --forge-query <command> is the seam of the SUITE and of nothing else: it replaces
# the file with a command that is handed the API path and prints the HTTP
# status on its first line and the body after it. The stamped workflow never
# passes it; a workflow that does is a reviewed edit under the
# same CODEOWNERS that governs skipping the check outright, so it is not a
# second escape, it is the same one, and it is named here rather than hidden.

set -u

# THE PRINTER BEFORE THE ARGUMENTS: the head of the hook library beside this script (the plugin tree, an instance,
# or the plugin root the session names), found with no argument, so a refusal of the command line is bounded as
# every later line is. The whole library is read below from the instance first. With no head here, a refusal
# prints fixed text with its code and its Next line, and no value.
for __fc_lib in \
  "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks/setlist-hook-lib.sh" \
  "$(dirname "${BASH_SOURCE[0]}")/../../.githooks/setlist-hook-lib.sh" \
  "${CLAUDE_PLUGIN_ROOT:-/nonexistent}/templates/git-hooks/setlist-hook-lib.sh" ; do
  [[ -f "$__fc_lib" ]] || continue
  # shellcheck disable=SC2034  # read by the library guard
  SLH_READERS_ONLY=$$
  # shellcheck disable=SC1090  # the library at a computed path
  . "$__fc_lib"; unset SLH_READERS_ONLY; break
done
unset __fc_lib
fc_printer() { [[ "$(type -t slh_say)" == function ]]; }
# fc_ascii <text>: the text cut to printable ASCII (no line break, no control byte, no escape sequence reaches the
# terminal), for a library older than this check, which has no slh_say.
fc_ascii() { printf '%s' "$1" | LC_ALL=C tr -cd ' -~' | cut -c1-600; }
# fc_print <head> <text> [<next>]: THE ONE PATH BY WHICH THIS CHECK PRINTS A LINE OF ITS OWN to stderr. With the
# library printer, the text bounded and the Next text on its own line; with a library older than this check (no
# slh_say: the workflow runs the check and the library from one checkout, so a library a release behind is read here),
# the head as this script writes it, the text and the Next text cut by fc_ascii. An empty Next text prints no Next line.
fc_print() {
  if fc_printer; then slh_say 2 "$1" "%t Next: %t" "$2" "${3:-}"; return 0; fi
  printf '%s: %s\n' "$1" "$(fc_ascii "$2")" >&2
  [[ -z "${3:-}" ]] || printf 'Next: %s\n' "$(fc_ascii "$3")" >&2
}
fc_usage() { # fc_usage <sentence> [<value>]: a refusal of the command line, exit 2
  if fc_printer; then slh_say 2 "setlist forge check [FC-USAGE]" "$1 Next: run the same script with --help as its only argument to see the options it takes." "${2:-}"
  else fc_print "setlist forge check [FC-USAGE]" "the command line is malformed, and the hook library this check loaded is missing or older than the check, so it cannot print the reason." "run the same script with --help as its only argument to see the options it takes."; fi
  exit 2
}

FC_BASE=""; FC_HEAD=""; FC_INSTANCE=""; FC_FORGE="none"; FC_REPO=""; FC_AUTHOR=""
FC_ANSWERS=""; FC_QUERY_CMD=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --base)        FC_BASE="${2:-}"; shift 2 || fc_usage "--base needs a value" ;;
    --head)        FC_HEAD="${2:-}"; shift 2 || fc_usage "--head needs a value" ;;
    --instance)    FC_INSTANCE="${2:-}"; shift 2 || fc_usage "--instance needs a value" ;;
    --forge)       FC_FORGE="${2:-}"; shift 2 || fc_usage "--forge needs a value" ;;
    --repo)        FC_REPO="${2:-}"; shift 2 || fc_usage "--repo needs a value" ;;
    --author)      FC_AUTHOR="${2:-}"; shift 2 || fc_usage "--author needs a value" ;;
    --protection-file) FC_ANSWERS="${2:-}"; shift 2 || fc_usage "--protection-file needs a value" ;;
    --forge-query) FC_QUERY_CMD="${2:-}"; shift 2 || fc_usage "--forge-query needs a value" ;;
    -h|--help)     sed -n '2,12p' "$0"; exit 0 ;;
    *) fc_usage "unknown argument %t" "$1" ;;
  esac
done
[[ -n "$FC_BASE" && -n "$FC_HEAD" ]] || fc_usage "--base and --head are required"
case "$FC_FORGE" in github|none) ;; *) fc_usage "--forge must be github or none" ;; esac
[[ -z "$FC_ANSWERS" || -z "$FC_QUERY_CMD" ]] || fc_usage "give --protection-file or --forge-query, not both"

# --- the two exits that are not verdicts ------------------------------------
#
# could_not_run: exit 2, NOTHING on stdout. A caller that reads one token reads
# none and refuses; the reason is on stderr. This is an exit of the toolchain and the
# checkout, never a verdict about the pull request.
could_not_run() { # could_not_run <reason> <next>: the reason, then the one act that clears it, on its own Next line
  fc_print "setlist forge check: could not run" "$1" "${2:-}"
  fc_cleanup; exit 2; }

FC_TMP=""
fc_cleanup() { [[ -n "$FC_TMP" ]] && rm -rf "$FC_TMP"; FC_TMP=""; return 0; }

# refuse: one token on stdout, exit 1, after every reason has been printed.
# The custody verifier runs inside the command substitution of the library (a
# subshell), so the token it chooses travels through a FILE in the scratch
# directory rather than a variable: fc_set_verdict writes it, fc_verdict reads it.
fc_set_verdict() { [[ -n "$FC_TMP" ]] && printf '%s' "$1" > "$FC_TMP/verdict"; return 0; }
fc_verdict() { cat "$FC_TMP/verdict" 2>/dev/null; return 0; } # fail-open-ok: no verdict file means the default token of the caller, which is the refusal of the step itself
fc_clear_verdict() { rm -f "$FC_TMP/verdict" 2>/dev/null; return 0; }
refuse() { # refuse <token>
  printf '%s\n' "$1"
  fc_cleanup
  exit 1
}
# The code of fc_say is passed BRACKETED, as it prints, and refuse() takes its token
# bare; the identifier extraction of the leg trigger reads both where they are
# emitted, so it sees every code this check can emit.
fc_say() { # fc_say <code> <text> [<next>]: the text bounded, then the Next text, when given, on its own line
  fc_print "setlist forge check $1" "$2" "${3:-}"
}
fc_report() { fc_print "setlist forge check report $1" "$2"; }

REPO="${FC_INSTANCE:-$(git rev-parse --show-toplevel 2>/dev/null || printf '.')}" # fail-open-ok: outside a repository this yields ".", which the git-dir probe below turns into "could not run" (exit 2), never a verdict
REPO="$(cd "$REPO" 2>/dev/null && pwd)" || could_not_run "[FC-INSTANCE-MISSING] the instance directory does not exist: ${FC_INSTANCE:-.}" "point --instance at a git checkout of the repository, as the stamped workflow does, then re-run the check."
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- resolution, the same two candidates pre-push tries, in the same order ---
AUDIT=""
for cand in \
  "${CLAUDE_PLUGIN_ROOT:-}/scripts/trunk-audit.sh" \
  "$REPO/.claude/hooks/trunk-audit.sh" \
  "$HERE/trunk-audit.sh" ; do
  [[ -n "$cand" && -f "$cand" ]] && { AUDIT="$cand"; break; }
done
# A missing audit is decided where the profile is known (step 2): the forge profile runs no audit and
# stamps none, and every other profile refuses there with these words, before the trunk is resolved.
fc_audit_missing() {
  could_not_run "[SLH-AUDIT-MISSING] cannot find trunk-audit.sh (looked in CLAUDE_PLUGIN_ROOT/scripts/, $REPO/.claude/hooks/ and beside this script). A check that cannot find its own tool has not run." "run /setlist:upgrade in the instance to deliver .claude/hooks/trunk-audit.sh, then re-run the check."
}
LIB=""
for cand in \
  "$REPO/.githooks/setlist-hook-lib.sh" \
  "${CLAUDE_PLUGIN_ROOT:-}/templates/git-hooks/setlist-hook-lib.sh" \
  "$HERE/../templates/git-hooks/setlist-hook-lib.sh" ; do
  [[ -n "$cand" && -f "$cand" ]] && { LIB="$cand"; break; }
done
[[ -n "$LIB" ]] || could_not_run "[SLH-LIBRARY-MISSING] cannot find setlist-hook-lib.sh (looked in $REPO/.githooks/ and the plugin tree). Refusing rather than reading the predicates a second way." "run /setlist:upgrade in the instance to deliver .githooks/setlist-hook-lib.sh, then re-run the check."
# shellcheck source=/dev/null
. "$LIB"
# The one fold of the library compares branch names and owner addresses below; a library older than this check has
# none, and a call to it would end in a refusal on a command not found.
[[ "$(type -t slh_fold)" == function ]] || could_not_run "[FC-LIBRARY-OLD] the hook library at $LIB has no slh_fold, which this check needs to compare branch names, so it is older than this check. A check that cannot run its own comparison has not run." "run /setlist:upgrade in the instance to refresh .githooks/setlist-hook-lib.sh, then re-run the check."

# --- 1. toolchain and checkout ----------------------------------------------
slh_require_toolchain || could_not_run "[FC-TOOLCHAIN-REFUSED] the toolchain probe refused (see above); every predicate below needs it" "install or repair the tool the line above names on the runner, then re-run the check."
# An ABSENT jq is named here, before the first read of .claude/sdd.json below.
# The probe of the library covers a jq that is present and broken; its readers name an
# absent one (SLH-NO-JQ) only when they are reached, and this check reads the
# config with jq directly first, so without this line a runner with no jq
# would refuse under the config code and blame a healthy file.
command -v jq >/dev/null 2>&1 || could_not_run "[SLH-NO-JQ] jq is not installed on this runner, and every read of .claude/sdd.json needs it (the hooks refuse the same absence as SLH-NO-JQ). A check that cannot read its configuration has not run." "install jq on the runner, as the stamped workflow does, then re-run the check."
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || could_not_run "[FC-INSTANCE-MISSING] $REPO is not a git repository" "point --instance at a git checkout of the repository, as the stamped workflow does, then re-run the check."
if [[ "$(git -C "$REPO" rev-parse --is-shallow-repository 2>/dev/null)" == "true" ]]; then
  fc_say "[FC-SHALLOW-CHECKOUT]" "the checkout has no history (a shallow clone), so the audit would read nothing. A check that read nothing has not passed." "set fetch-depth: 0 on the workflow's checkout step, then re-run the check."
  refuse SHALLOW-CHECKOUT
fi

# The head must be a commit the checkout can see.
HEAD_SHA="$(git -C "$REPO" rev-parse --verify --quiet "${FC_HEAD}^{commit}" 2>/dev/null)" \
  || could_not_run "[FC-REF-UNRESOLVED] the head $(slh_bound text "$FC_HEAD") does not resolve to a commit in $REPO" "set fetch-depth: 0 on the workflow's checkout step, then re-run the check."
# --- 2. the instance --------------------------------------------------------
#
# WHOSE CONFIG, AND HOW THE TRUNK IS COMPARED.
# Reading the recorded trunk from the config at HEAD, reduced by textual strips and
# string-compared with the base name, would make a mismatch a pass-on-nothing branch: a
# trunk recorded as origin/main (a spelling the git hooks accept and enforce), a
# case or whitespace variant, and a head that rewrote the trunk value in its own
# commit would all print PASS having evaluated nothing. Three rules, none of
# them a new identifier:
#   (a) the trunk is read from the config of the BASE, the tip of the trunk itself, and from
#       that of the head only when the base carries none; a pull request cannot
#       redirect the check by editing the file it is judged under;
#   (b) the recorded trunk and the base are both resolved THROUGH GIT, in the
#       order the pre-push checkout carries them (the branch of the remote, then a
#       local branch, then the name as given), and compared as the refs git
#       returns; a recorded trunk git cannot resolve, or one that differs from
#       the base only in case, REFUSES under the library code
#       SLH-TRUNK-NOT-A-BRANCH and never passes: an unresolvable trunk is
#       absence, and the rule of this file is never a pass on absence;
#   (c) a head whose recorded trunk differs from that of the base is refused under
#       FC-NOT-AN-INSTANCE, the row that already refuses a head with no config.
# The pass-on-nothing branch remains for exactly one case: a base both configs
# agree is not the trunk (a pull request into some other branch).
BASE_NAME=""; BASE_SHA=""
case "$FC_BASE" in
  *[!0-9a-f]*|"") BASE_NAME="${FC_BASE#refs/heads/}"; BASE_NAME="${BASE_NAME#refs/remotes/origin/}"; BASE_NAME="${BASE_NAME#origin/}" ;;
esac
if ! git -C "$REPO" cat-file -e "$HEAD_SHA:.claude/sdd.json" 2>/dev/null; then
  fc_say "[FC-NOT-AN-INSTANCE]" "the head carries no .claude/sdd.json, so this is not a Setlist instance at this commit and the check has nothing it can read; a pull request that REMOVES or REDIRECTS the instance's config is refused rather than waved through." "merge the trunk into this branch, or restore .claude/sdd.json on it, then push it."
  refuse NOT-AN-INSTANCE
fi

# The base, resolved FIRST: its config is the one the trunk is read from. A
# name is looked up as a branch of the remote first, because a CI checkout carries
# the trunk as origin/<name> and rarely as a local branch. A base the checkout
# cannot see is "could not run": there is no config to read the trunk from and
# no commit to merge onto.
case "$FC_BASE" in
  *[!0-9a-f]*|"")
    for cand in "refs/remotes/origin/$BASE_NAME" "refs/heads/$BASE_NAME" "$FC_BASE"; do
      BASE_SHA="$(git -C "$REPO" rev-parse --verify --quiet "${cand}^{commit}" 2>/dev/null)" && break
      BASE_SHA=""
    done
    ;;
  *)
    BASE_SHA="$(git -C "$REPO" rev-parse --verify --quiet "${FC_BASE}^{commit}" 2>/dev/null)" || BASE_SHA=""
    ;;
esac
[[ -n "$BASE_SHA" ]] || could_not_run "[FC-REF-UNRESOLVED] the base $(slh_bound text "$FC_BASE") does not resolve to a commit in $REPO (tried the remote's branch, a local branch, and the value itself)" "set fetch-depth: 0 on the workflow's checkout step, then re-run the check."

# Two helpers (the leg trigger reads them as entry points).
fc_recorded_trunk() { # fc_recorded_trunk <sha> -> the trunk string the config of that commit records ("main" when the key is absent; "" when the file or the value is unusable)
  git -C "$REPO" show "$1:.claude/sdd.json" 2>/dev/null | jq -r 'if (.trunk == null) then "main" elif ((.trunk | type) == "string") then .trunk else "" end' 2>/dev/null
}
fc_resolve_ref() { # fc_resolve_ref <name> -> the full ref git resolves it to, in the pre-push order; "" when it resolves to nothing
  local v="$1" short cand full
  [[ -n "$v" ]] || return 0
  short="${v#refs/heads/}"; short="${short#refs/remotes/origin/}"; short="${short#origin/}"
  for cand in "refs/remotes/origin/$short" "refs/heads/$short" "$v"; do
    full="$(git -C "$REPO" rev-parse --symbolic-full-name --verify --quiet "$cand" 2>/dev/null)" || full=""
    [[ -n "$full" ]] && { printf '%s' "$full"; return 0; }
  done
  return 0
}
# The recorded trunk is text by the pull request author until git resolves it,
# and jq -r prints a newline in it raw into a CI log the forge parses for
# workflow commands (a line beginning "::"), so every sentence below prints it
# through slh_bound in the library.
HEAD_TRUNK_RAW="$(fc_recorded_trunk "$HEAD_SHA")" || HEAD_TRUNK_RAW=""
if git -C "$REPO" cat-file -e "$BASE_SHA:.claude/sdd.json" 2>/dev/null; then
  TRUNK_RAW="$(fc_recorded_trunk "$BASE_SHA")" || TRUNK_RAW=""
  if [[ "$HEAD_TRUNK_RAW" != "$TRUNK_RAW" ]]; then
    fc_say "[FC-NOT-AN-INSTANCE]" "the head records trunk $(slh_bound name "$HEAD_TRUNK_RAW") where the base records $(slh_bound name "$TRUNK_RAW"): a pull request that REDIRECTS the instance's trunk is refused rather than judged under the config it rewrote. The trunk's own tip says which branch is protected; change it there, through a person, not through a pull request the change would exempt." \
"set trunk in .claude/sdd.json on this branch back to $(slh_bound name "$TRUNK_RAW")."
    refuse NOT-AN-INSTANCE
  fi
else
  TRUNK_RAW="$HEAD_TRUNK_RAW"
fi
# THE PROFILE, read as the trunk is: from the config of the BASE, and from that of the head only when the base
# carries none (the pull request that adds the check). Absent is the full set, on every instance any release
# stamped. "forge" asks no spec question: the close verification, the attestation walk, the trunk audit and the
# ownership bridge are not run, and the pass line says so. Every other value, "solo" and one this check does not
# know included, asks every question: a value the check cannot read is never taken for a lighter one. A head that
# asks fewer questions than its base is refused, as a head that redirects the trunk is: a pull request cannot
# lighten the check it is judged by. A head that asks more is judged under its base, and its profile applies from
# the next pull request.
# The values are those the delivery library lists (SETLIST_PROFILES), decided inside jq by exact equality as the
# library decides them, so the refresh, the remove and this check read one verdict from one config.
FC_PROFILES="solo forge"
fc_recorded_profile() { # fc_recorded_profile <sha> -> "full" when the key is absent (in every document), the known value, "?" for a value read
  # that is not a known one, "!" for a config that cannot be read as one JSON object; "" when there is no config
  local v
  git -C "$REPO" cat-file -e "$1:.claude/sdd.json" 2>/dev/null || return 0
  v="$(git -C "$REPO" show "$1:.claude/sdd.json" 2>/dev/null | jq -r --arg known "$FC_PROFILES" 'if (type != "object") or (has("profile") | not) then "A" else .profile as $p
      | if (($p | type) == "string") and any(($known | split(" "))[]; . == $p) then "K" + $p else "U" end end' 2>/dev/null)" || { printf '!'; return 0; }
  case "$v" in
    "") printf '!' ;;
    *$'\n'*) if [[ -n "${v//[A$'\n']/}" ]]; then printf '!'; else printf 'full'; fi ;;
    A) printf 'full' ;;
    K?*) printf '%s' "${v#K}" ;;
    *) printf '?' ;;
  esac
  return 0
}
HEAD_PROFILE="$(fc_recorded_profile "$HEAD_SHA")" || HEAD_PROFILE=""
FC_PROFILE_SHA="$BASE_SHA" # the tree the profile is read from, and the tree the forge set is read in below
if git -C "$REPO" cat-file -e "$BASE_SHA:.claude/sdd.json" 2>/dev/null; then
  FC_PROFILE="$(fc_recorded_profile "$BASE_SHA")" || FC_PROFILE=""
  if [[ "$HEAD_PROFILE" == "forge" && "$FC_PROFILE" != "forge" ]]; then
    case "$FC_PROFILE" in
      solo) FC_BASE_SAYS="solo" ;;
      full) FC_BASE_SAYS="the full set of questions" ;;
      *) FC_BASE_SAYS="a config that asks every question" ;;
    esac
    fc_say "[FC-NOT-AN-INSTANCE]" "the head records profile \"forge\" where the base records $FC_BASE_SAYS: a pull request that LIGHTENS the check it is judged by is refused, as one that redirects the trunk is. The trunk's own tip says which questions are asked; change it there, through a person, not through a pull request the change would exempt." \
"remove \"profile\" from .claude/sdd.json on this branch, or set it back to the base's value."
    refuse NOT-AN-INSTANCE
  fi
else
  FC_PROFILE="$HEAD_PROFILE"; FC_PROFILE_SHA="$HEAD_SHA"
fi
# THE FORGE SET AND NOTHING MORE (setlist_forge_carries_more of the delivery library, read here on the tree the
# profile came from, the base or on an adoption the head, where no git setting can be read): forge is honoured only
# where that tree carries no stamp record of another mode and none of the paths below. Where it does, every question is asked, as for the full set, and a report says so.
FC_FORGE_MORE_PATHS=".githooks/pre-push .claude/hooks/trunk-audit.sh"
fc_base_carries_more() { # fc_base_carries_more -> prints every finding of what the tree of the profile carries beyond the forge set, and 0; 1 when nothing
  local p out=""
  if git -C "$REPO" cat-file -e "$FC_PROFILE_SHA:.claude/stamp-record.json" 2>/dev/null; then
    git -C "$REPO" show "$FC_PROFILE_SHA:.claude/stamp-record.json" 2>/dev/null | jq -e -s 'length == 1 and (.[0] | type == "object") and .[0].mode == "forge"' >/dev/null 2>&1 \
      || out=".claude/stamp-record.json records a stamp that is not the forge check alone"
  fi
  for p in $FC_FORGE_MORE_PATHS; do
    ! git -C "$REPO" cat-file -e "$FC_PROFILE_SHA:$p" 2>/dev/null || out="${out:+$out; }$p is present"
  done
  [[ -n "$out" ]] || return 1
  printf '%s' "$out"
}
FC_LIGHT=0
case "$FC_PROFILE" in
  forge)
    if FC_MORE="$(fc_base_carries_more)"; then
      fc_report "[FC-PROFILE-FORGE-OVER-SET]" ".claude/sdd.json records profile \"forge\", the forge check alone, and the tree that records it carries more than that set ($FC_MORE), so every question is asked, as for the full set."
    else
      FC_LIGHT=1
    fi ;;
  full|solo|'!'|"") ;; # a config that cannot be read records no profile, and the refusals that read it name it
  *) fc_report "[FC-PROFILE-UNKNOWN]" ".claude/sdd.json records a profile this check does not know, so every question is asked, as for the full set." ;;
esac
[[ -n "$AUDIT" || "$FC_LIGHT" -eq 1 ]] || fc_audit_missing
TRUNK_FULL="$(fc_resolve_ref "$TRUNK_RAW")"
if [[ -z "$TRUNK_FULL" ]]; then
  fc_say "[SLH-TRUNK-NOT-A-BRANCH]" ".claude/sdd.json records trunk $(slh_bound name "$TRUNK_RAW"), which does not resolve to a branch in this checkout, so the trunk this project protects cannot be established and this check would otherwise pass on nothing. \
A ref path such as refs/remotes/origin/main, a case variant or stray whitespace is not a branch here." "have a person set trunk in .claude/sdd.json on the trunk to the plain branch name, for example \"main\"."
  refuse NOT-AN-INSTANCE
fi
case "$TRUNK_FULL" in
  refs/heads/*) TRUNK_NAME="${TRUNK_FULL#refs/heads/}" ;;
  refs/remotes/*) TRUNK_NAME="${TRUNK_FULL#refs/remotes/}"; TRUNK_NAME="${TRUNK_NAME#*/}" ;;
  *) TRUNK_NAME="$TRUNK_RAW" ;;
esac
# THE NAME AS PRINTED: one bounded copy, made where the name is read, at every print; the raw
# value stays in every git call, query and comparison. A ref name may carry any byte from 0x80
# up, so a bidi override or a C1 byte in the trunk would otherwise reach the job log raw.
TRUNK_SHOWN="$(slh_bound text "$TRUNK_NAME")"
if [[ -n "$BASE_NAME" ]]; then
  BASE_FULL="$(fc_resolve_ref "$BASE_NAME")"
  if [[ "$BASE_FULL" != "$TRUNK_FULL" ]]; then
    # Both names folded in the shell (the one fold of the library), so a tool that dies mid-read cannot make them equal.
    slh_fold "$BASE_FULL"; FC_BASE_FOLD="$SLH_FOLD"; slh_fold "$TRUNK_FULL"
    if [[ "$FC_BASE_FOLD" == "$SLH_FOLD" ]]; then
      fc_say "[SLH-TRUNK-NOT-A-BRANCH]" ".claude/sdd.json records trunk $(slh_bound name "$TRUNK_RAW") and the pull request's base is $(slh_bound text "$BASE_NAME"): the two differ only in case, and this check does not guess which spelling the forge protects." "have a person set trunk in .claude/sdd.json on the trunk to $(slh_bound text "$BASE_NAME"), spelled as the branch is."
      refuse NOT-AN-INSTANCE
    fi
    # THE ONE PASS-ON-NOTHING, and it is not a pass on absence: the predicate has
    # no subject. Said out loud so a reader of the log knows why it was quick.
    # Both names through the text bound: a base branch is a name the forge accepts
    # with a bidi override or a C1 byte in it, printed into the job log; a plain name prints as it stands.
    fc_print "setlist forge check" "not a trunk pull request (base $(slh_bound text "$BASE_NAME"), recorded trunk $TRUNK_SHOWN); nothing to verify"
    printf 'PASS (not a trunk pull request; nothing to verify)\n'
    exit 0
  fi
fi

# --- 3. the scratch merge ---------------------------------------------------
#
# A private copy rather than a worktree: the trunk branch must exist as a
# LOCAL branch for the reducer of the library and for the audit, and a worktree
# cannot check out a branch the main checkout already has. The copy borrows the
# object store of the checkout (objects/info/alternates, as the shared mode of git writes
# it) and carries the refs a fresh copy of the checkout carries: its branches
# under origin/, its tags, and its own branch or detached commit as HEAD, with
# nothing checked out. It copies no config, so the hooks of the instance itself do not
# run inside it, and the identity is FIXED so nothing about the runner reaches
# the history the audit reads. It is made here rather than by a shared helper
# because this file is stamped alone into an instance.
fc_private_copy() { # fc_private_copy -> the copy at $FC_CLONE, or status 1
  local src refs head tip def objs
  src="$(cd "$REPO" && pwd)" || return 1
  refs="$(git -C "$src" for-each-ref --format='create %(refname) %(objectname)' refs/heads refs/tags)" || return 1
  git init -q "$FC_CLONE" >/dev/null 2>&1 || return 1
  # The object store is named as git itself prints it: the spelling of the shell
  # is /tmp/... under Git Bash, which the native git cannot read as an alternate. A git older than
  # 2.31 does not know --path-format and echoes it back, so anything but one absolute line falls to
  # the spelling of the shell, which every other platform reads.
  objs="$(git -C "$src" rev-parse --path-format=absolute --git-path objects 2>/dev/null)" || objs=""
  case "$objs" in
    *$'\n'*|'') objs="" ;;
    /*|[A-Za-z]:[/\\]*) ;;
    *) objs="" ;;
  esac
  [[ -n "$objs" ]] || objs="$(cd "$src" && cd "$(git rev-parse --git-common-dir)/objects" && pwd)" || return 1
  printf '%s\n' "$objs" > "$FC_CLONE/.git/objects/info/alternates" || return 1
  git -C "$FC_CLONE" config remote.origin.url "$src" || return 1
  git -C "$FC_CLONE" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' || return 1
  if [[ -n "$refs" ]]; then
    printf '%s\n' "$refs" | sed 's#^create refs/heads/#create refs/remotes/origin/#' | git -C "$FC_CLONE" update-ref --stdin || return 1
  fi
  head="$(git -C "$src" symbolic-ref -q HEAD 2>/dev/null)" || head="" # fail-open-ok: no symbolic HEAD is a detached checkout, read on the next lines
  tip="$(git -C "$src" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null)" || tip="" # fail-open-ok: no commit at HEAD leaves HEAD in the copy unborn, as the copy git makes itself leaves it
  if [[ -z "$head" && -n "$tip" ]]; then # detached: the branch at that commit the copy git makes itself chooses, the default branch name first
    def="$(git config init.defaultBranch 2>/dev/null)" || def="master" # fail-open-ok: the fallback name git uses itself
    head="$(git -C "$src" for-each-ref --format='%(objectname) %(refname)' refs/heads | awk -v t="$tip" -v d="refs/heads/$def" '($1 "") == (t "") && $2 == d { print $2; f = 1; exit } ($1 "") == (t "") && first == "" { first = $2 } END { if (!f && first != "") print first }')"
  fi
  if [[ -n "$head" && -n "$tip" ]]; then
    git -C "$FC_CLONE" update-ref "$head" "$tip" || return 1
    git -C "$FC_CLONE" symbolic-ref HEAD "$head" || return 1
    git -C "$FC_CLONE" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/${head#refs/heads/}" || return 1
    git -C "$FC_CLONE" config "branch.${head#refs/heads/}.remote" origin || return 1
    git -C "$FC_CLONE" config "branch.${head#refs/heads/}.merge" "$head" || return 1
  elif [[ -n "$tip" ]]; then
    git -C "$FC_CLONE" update-ref --no-deref HEAD "$tip" || return 1
  elif [[ -n "$head" ]]; then
    git -C "$FC_CLONE" symbolic-ref HEAD "$head" || return 1
  fi
}
FC_TMP="$(mktemp -d "${TMPDIR:-/tmp}/setlist-forge-check.XXXXXX" 2>/dev/null)" || could_not_run "[FC-SCRATCH-FAILED] could not create a scratch directory" "point TMPDIR at a writable directory with free space on the runner, then re-run the check."
FC_CLONE="$FC_TMP/merge"
fc_private_copy >/dev/null 2>&1 || could_not_run "[FC-SCRATCH-FAILED] could not copy the checkout privately into a scratch directory" "point TMPDIR at a writable directory with free space on the runner, then re-run the check."
git -C "$FC_CLONE" config user.email "forge-check@setlist.invalid"
git -C "$FC_CLONE" config user.name "setlist-forge-check"
git -C "$FC_CLONE" config commit.gpgsign false
git -C "$FC_CLONE" config core.hooksPath /dev/null
git -C "$FC_CLONE" config merge.ff false
export GIT_AUTHOR_NAME="setlist-forge-check" GIT_AUTHOR_EMAIL="forge-check@setlist.invalid"
export GIT_COMMITTER_NAME="setlist-forge-check" GIT_COMMITTER_EMAIL="forge-check@setlist.invalid"
git -C "$FC_CLONE" checkout -q -B "$TRUNK_NAME" "$BASE_SHA" >/dev/null 2>&1 || could_not_run "[FC-SCRATCH-FAILED] could not check out the base $BASE_SHA as $TRUNK_SHOWN in the scratch clone" "set fetch-depth: 0 on the workflow's checkout step, then re-run the check."
if ! git -C "$FC_CLONE" merge --no-ff --no-commit "$HEAD_SHA" >/dev/null 2>&1; then
  git -C "$FC_CLONE" merge --abort >/dev/null 2>&1 || true # fail-open-ok: the refusal is decided on the next line regardless; the abort only tidies the scratch clone that is about to be removed
  fc_say "[FC-NOT-MERGEABLE]" "the head does not merge onto $TRUNK_SHOWN without conflicts, so there is no merge to verify." "merge $TRUNK_SHOWN into the branch, resolve the conflicts, and push."
  refuse NOT-MERGEABLE
fi
# From here every library question is asked of the SCRATCH CLONE, where the
# trunk is a local branch at the base and the index holds the merge.
SLH_REFUSED=0
# AN OWNERSHIP FILE IN FORCE IS READ FROM THE BASE, in the order the forge reads the three places, because
# the forge applies the file of the base to the review a pull request needs: the pull request that deletes the
# file is still judged by it. Presence of a file (a blob, as the forge reads it); nothing here reads what it says.
FC_CO_BASE=""
for FC_CO_P in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
  if [[ "$(git -C "$FC_CLONE" cat-file -t "$BASE_SHA:$FC_CO_P" 2>/dev/null)" == blob ]]; then FC_CO_BASE="$FC_CO_P"; break; fi
done

# --- 3b. the enforcement-path report ----------
#
# .claude/sdd.json is listed beside the three directories, because its plugin.version dates every rule the audit and the hooks ask, so a pull request
# that edits the stamp moves what this check enforces as surely as one that edits a hook.
#
# The check that is running is the OWN copy of the pull request (this file, the hook
# library, the audit, the workflow), so a pull request that edits them is judged
# by what it wrote. Nothing here can answer that from inside; the answer is the
# forge setting "Require review from Code Owners" over the stamped CODEOWNERS, which
# step 9 reads. What this step does is SAY it, by name, before any later step
# can refuse, under every custody: a report, never a refusal. The paths are the
# merge index against the base, the diff of the pull request as the forge shows
# it (a base-to-head tree diff would also list what the trunk moved). The list is
# read NUL-separated, so a name is its own bytes rather than the git
# quoting of them; a newline or carriage return inside one is shown as ?, and the
# path set below replaces every other byte outside it.
FC_ENF=""
while IFS= read -r -d '' FC_PATH; do
  [[ "$FC_PATH" =~ ^\.(githooks|claude/hooks|github/workflows)/|^\.claude/sdd\.json$ ]] || continue
  FC_ENF="$FC_ENF${FC_ENF:+$'\n'}${FC_PATH//[$'\n\r']/?}"
done < <(git -C "$FC_CLONE" diff --cached --ignore-submodules=none -z --name-only "$BASE_SHA" 2>/dev/null || true) # fail-open-ok: an unreadable diff yields no paths and no report; this step is a report, and every predicate below still judges the merge
if [[ -n "$FC_ENF" ]]; then
  FC_ENF_N="$(printf '%s\n' "$FC_ENF" | wc -l | tr -d ' ')"
  # THE PATHS ARE TEXT BY THE PULL REQUEST AUTHOR: a filename shaped as
  # prose could close this sentence and have the rest read as the check speaking,
  # in a log a reviewer reads. A path outside
  # the character set a path needs is replaced character by character, and the
  # replacement is said rather than hidden.
  FC_ENF_SAFE="$(printf '%s\n' "$FC_ENF" | LC_ALL=C sed 's/[^A-Za-z0-9._/-]/?/g')"
  FC_ENF_EDITED=0
  [[ "$FC_ENF_SAFE" == "$FC_ENF" ]] || FC_ENF_EDITED=1
  FC_ENF_LIST="$(printf '%s\n' "$FC_ENF_SAFE" | head -n 20 | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }')"
  [[ "$FC_ENF_EDITED" -eq 0 ]] || FC_ENF_LIST="$FC_ENF_LIST (characters outside a path set replaced with ?)"
  [[ "$FC_ENF_N" -gt 20 ]] && FC_ENF_LIST="$FC_ENF_LIST and $((FC_ENF_N - 20)) more"
  if [[ "$FC_LIGHT" -eq 1 ]]; then
    fc_report "[FC-ENFORCEMENT-PATH-TOUCHED]" "this pull request changes the enforcement layer ($FC_ENF_LIST). The check that judged it is the pull request's own copy of the check and the workflow, and the forge profile stamps no ownership file, so what makes this edit a reviewed change is a required approving review on the trunk, not this check. \
Review these paths as the code that judges the pull request."
  elif [[ -n "$FC_CO_BASE" ]]; then
    fc_report "[FC-ENFORCEMENT-PATH-TOUCHED]" "this pull request changes the enforcement layer ($FC_ENF_LIST). The check that judged it is the pull request's own copy of the check, the hooks and the workflow, so what makes this edit a reviewed change is the forge's \"Require review from Code Owners\" setting over the stamped CODEOWNERS, not this check. \
Review these paths as the code that judges the pull request."
  else
    fc_report "[FC-ENFORCEMENT-PATH-TOUCHED]" "this pull request changes the enforcement layer ($FC_ENF_LIST). The check that judged it is the pull request's own copy of the check, the hooks and the workflow, and the base of this pull request carries no ownership file (.github/CODEOWNERS, CODEOWNERS or docs/CODEOWNERS), so no review by a named code owner can be required for this edit: that takes an ownership file naming a reviewer for these paths and the forge's \"Require review from Code Owners\" setting. \
Review these paths as the code that judges the pull request."
  fi
fi

# --- arm of 5, registered before 4 runs: custody C answered here -------------
#
# The DEFERRED-TO-FORGE arm of the library calls this when it is registered (it is
# registered by this check and by nothing else; the git hooks never set it),
# and refuses on anything but VERIFIED. The forge is asked ONCE and the answer
# is cached for the reports of step 9.
FC_RULES_STATE=""     # "", ok, unreachable, forbidden, plan-limited, rate-limited, no-forge
FC_RULES_DETAIL=""
FC_PROTECTED=0; FC_REVIEWS=0; FC_CHECK_REQUIRED=0; FC_REBASE=""; FC_RULESET_REBASE=""; FC_STRICT=0; FC_CODEOWNER=0
FC_HTTP=""; FC_BODY=""

fc_forge_get() { # fc_forge_get <api-path> -> FC_HTTP and FC_BODY assigned; 1 when the forge did not answer at all
  local out
  FC_HTTP=""; FC_BODY=""
  if [[ -n "$FC_QUERY_CMD" ]]; then
    out="$($FC_QUERY_CMD "$1" 2>/dev/null)" || return 1
  elif [[ -n "$FC_ANSWERS" && -f "$FC_ANSWERS" ]]; then
    # The answer of the file for this path, in the shape of the seam: the status, then the
    # body. A path it does not carry, or a null status, prints nothing: no answer.
    out="$(jq -r --arg p "$1" 'if type == "object" and (.[$p] | type) == "object" and (.[$p].status | type) == "number" then "\(.[$p].status)\n\(.[$p].body | tojson)" else empty end' "$FC_ANSWERS" 2>/dev/null)" || return 1
  else
    return 1
  fi
  FC_HTTP="$(printf '%s\n' "$out" | head -n1 | tr -d '[:space:]')"
  FC_BODY="$(printf '%s\n' "$out" | sed '1d')"
  [[ -n "$FC_HTTP" ]] || return 1
  return 0
}

# A 403 HAS THREE CAUSES, AND TWO CODES. Two are a token that may not read the
# rules and a private repository, which contents: read answers. The third is a
# forge that does not OFFER protection on the plan of the repository: it
# answers 403 with a plan message, at the rules endpoint and at the classic one
# alike, and that operator has no permission to grant. That body routes to
# FC-FORGE-PLAN-LIMITED; every other 401/403/404 stays FC-FORGE-FORBIDDEN with
# the two readings above. The two are pinned beside each other so a later edit
# cannot fold one into the other.
fc_forbidden_or_plan() { # fc_forbidden_or_plan <which query> -> sets FC_RULES_STATE to forbidden or plan-limited
  local msg
  msg="$(printf '%s' "$FC_BODY" | jq -r '.message // ""' 2>/dev/null | head -c 160)" # fail-open-ok: an unreadable body yields an empty message, which routes to FORBIDDEN, the refusing state
  case "$FC_HTTP:$msg" in
    403:"Upgrade to GitHub"*) FC_RULES_STATE="plan-limited"; FC_RULES_DETAIL="$1 answered 403: $msg" ;;
    *) FC_RULES_STATE="forbidden"; FC_RULES_DETAIL="$1 answered $FC_HTTP: $msg" ;;
  esac
}

fc_query_rules() { # fills FC_RULES_STATE and the five facts; idempotent
  [[ -z "$FC_RULES_STATE" ]] || return 0
  if [[ "$FC_FORGE" != "github" ]]; then FC_RULES_STATE="no-forge"; return 0; fi
  [[ -n "$FC_REPO" ]] || { FC_RULES_STATE="no-forge"; FC_RULES_DETAIL="no --repo given"; return 0; }
  # The merge methods of the repository first: one query, and it also proves the
  # forge answers at all.
  if ! fc_forge_get "repos/$FC_REPO"; then
    FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="no answer"
    # With no answers file and no seam the forge was never
    # asked, which is a workflow from before 2.13.0, not a forge that failed to answer.
    if [[ -z "$FC_QUERY_CMD" && ( -z "$FC_ANSWERS" || ! -f "$FC_ANSWERS" ) ]]; then
      FC_RULES_DETAIL="no --protection-file was given, so the forge was never asked; the workflow running this check predates 2.13.0 and must be replaced with the template's"
    fi
    return 0
  fi
  case "$FC_HTTP" in
    200) FC_REBASE="$(printf '%s' "$FC_BODY" | jq -r 'if .allow_rebase_merge == true then "1" elif .allow_rebase_merge == false then "0" else "" end' 2>/dev/null || true)" ;; # fail-open-ok: an unreadable answer leaves the rebase fact unknown, and unknown prints no report line; the rebase line is a REPORT under every custody (decision 3), never a verdict
    429) FC_RULES_STATE="rate-limited"; return 0 ;;
    401|403|404) FC_RULES_STATE="forbidden"; FC_RULES_DETAIL="the repository query answered $FC_HTTP"; return 0 ;;
    5*|"") FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="the repository query answered ${FC_HTTP:-nothing}"; return 0 ;;
    *) FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="the repository query answered $FC_HTTP"; return 0 ;;
  esac
  # THE PROTECTION OF THE TRUNK IS READ FROM BOTH ENDPOINTS AND TAKEN AS A UNION.
  # The forge enforces rulesets and
  # classic branch protection together: a repository may require the review
  # in one and the check in the other, and reading the classic endpoint only on
  # an empty ruleset list would refuse that repository on the ruleset alone,
  # since the rules answer never carries classic protection. So: the rules that
  # apply to the trunk (rulesets, readable with contents: read), then the
  # classic endpoint ALWAYS; the trunk is protected when either carries a
  # rule, the review requirement is the higher of the two, the check is
  # required when either requires it, and neither present is UNPROTECTED.
  local rules_n rs_prot=0 rs_reviews=0 rs_checks=0 rs_strict=0 rs_co=0 cl_prot=0 cl_reviews=0 cl_checks=0 cl_strict=0 cl_co=0 rs_enough=0
  if ! fc_forge_get "repos/$FC_REPO/rules/branches/$TRUNK_NAME"; then FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="no answer to the rules query"; return 0; fi
  case "$FC_HTTP" in
    200) ;;
    429) FC_RULES_STATE="rate-limited"; return 0 ;;
    401|403|404) fc_forbidden_or_plan "the rules query"; return 0 ;;
    *) FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="the rules query answered $FC_HTTP"; return 0 ;;
  esac
  rules_n="$(printf '%s' "$FC_BODY" | jq -r 'if type == "array" then length else -1 end' 2>/dev/null || printf -- '-1')" # fail-open-ok: an unreadable answer yields -1, which the next line routes to UNREACHABLE (a refusal under custody C), never to "no rules"
  if [[ "$rules_n" == "-1" ]]; then FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="the rules answer was not a list"; return 0; fi
  if [[ "$rules_n" -gt 0 ]]; then
    # fail-open-ok: both extractions yield 0 when unreadable, and 0 is the REFUSING value for each (no review required, this check not required); an unreadable rule can only refuse here
    rs_reviews="$(printf '%s' "$FC_BODY" | jq -r '[.[] | select(.type == "pull_request") | (.parameters.required_approving_review_count // 0)] | max // 0' 2>/dev/null || printf 0)"
    # A count that is not a whole number is no approving review:
    # bash arithmetic on 0.5 or 1e-9 errors, the test reads false, and the refusal arm was skipped.
    [[ "$rs_reviews" =~ ^[0-9]+$ ]] || rs_reviews=0
    rs_checks="$(printf '%s' "$FC_BODY" | jq -r '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]? | .context] | index("setlist forge check") | if . == null then "0" else "1" end' 2>/dev/null || printf 0)"
    # THE STRICT SETTING: "require branches to be up
    # to date before merging". On a ruleset it is the required_status_checks
    # rule field strict_required_status_checks_policy; on the classic endpoint it is
    # required_status_checks.strict. Read from BOTH and taken as a union, exactly
    # as protection is, and 0 is the refusing value here too, so an
    # unreadable rule can only refuse.
    rs_strict="$(printf '%s' "$FC_BODY" | jq -r '[.[] | select(.type == "required_status_checks") | .parameters.strict_required_status_checks_policy] | if length == 0 then "0" elif any(. == true) then "1" else "0" end' 2>/dev/null || printf 0)" # fail-open-ok: 0 is the REFUSING value (not strict), so an unreadable rule refuses under forge custody rather than passing
    # THE CODE-OWNER REVIEW SETTING: "Require review from Code Owners". On a ruleset it is the
    # pull_request rule field require_code_owner_review; on the classic endpoint it
    # is required_pull_request_reviews.require_code_owner_reviews. Read from
    # BOTH and taken as a union, as the review count is, and 0 is the refusing
    # value, so an unreadable rule can only refuse under forge custody.
    rs_co="$(printf '%s' "$FC_BODY" | jq -r '[.[] | select(.type == "pull_request") | .parameters.require_code_owner_review] | if any(. == true) then "1" else "0" end' 2>/dev/null || printf 0)" # fail-open-ok: 0 is the REFUSING value (not required), so an unreadable rule refuses under forge custody rather than passing
    rs_prot=1
    # THE MERGE METHODS OF THE RULESET ITSELF.
    # A pull_request rule may carry allowed_merge_methods, which the forge
    # intersects with the repository flags: a rebase merge is possible on
    # the trunk only when the repository allows it AND every rule that lists
    # methods lists rebase. "" when no rule states one (the repository flag
    # decides alone), 1 when every stating rule allows rebase, 0 when one
    # forbids it, which SILENCES the report of decision 3; report, never refuse.
    FC_RULESET_REBASE="$(printf '%s' "$FC_BODY" | jq -r '[.[] | select(.type == "pull_request") | .parameters.allowed_merge_methods? | select(. != null)] | if length == 0 then "" elif all(index("rebase") != null) then "1" else "0"
 end' 2>/dev/null || true)" # fail-open-ok: an unreadable rule leaves the ruleset fact unknown, and the repository flag then decides the REPORT line alone, which is the pre-amendment reading and never a verdict
  fi
  # rs_enough: the ruleset ALONE carries every requirement a verdict below reads
  # (a review, this check, branches up to date, review from Code Owners), so a
  # classic answer that could not be read changes no verdict. Naming fewer
  # would let an unread classic answer beside a ruleset without strict or
  # code-owner review read those facts as ABSENT, a verdict on an answer the
  # forge refused.
  rs_enough=0; [[ "$rs_prot" -eq 1 && "${rs_reviews:-0}" -ge 1 && "$rs_checks" == "1" && "$rs_strict" == "1" && "$rs_co" == "1" ]] && rs_enough=1
  # The classic branch protection, always. It needs a permission the default
  # token may lack (a public repository
  # answers 404 "Branch not protected" when there is none; a private one
  # on a plan without protection answers 403 "Upgrade to GitHub Pro"), and
  # this check treats a permission answer as UNVERIFIABLE rather than as
  # absence. "Branch not protected" IS absence, and is read as such by its
  # documented message. An answer that cannot be read decides the state ONLY
  # where the verdict depends on it: the classic layer can add a requirement
  # and never remove one, so a ruleset that already requires all four is not
  # undone by a 403 beside it, while a ruleset that lacks one cannot be read as
  # lacking it when the answer of the other layer was refused.
  if ! fc_forge_get "repos/$FC_REPO/branches/$TRUNK_NAME/protection"; then
    if [[ "$rs_enough" -eq 1 ]]; then FC_RULES_DETAIL="no answer to the protection query; the ruleset already requires all four, so nothing depends on it"
    else FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="no answer to the protection query"; return 0; fi
  else
    case "$FC_HTTP" in
      200)
        # fail-open-ok: as above, 0 is the refusing value for both facts
        cl_reviews="$(printf '%s' "$FC_BODY" | jq -r '.required_pull_request_reviews.required_approving_review_count // 0' 2>/dev/null || printf 0)"
        [[ "$cl_reviews" =~ ^[0-9]+$ ]] || cl_reviews=0
        cl_checks="$(printf '%s' "$FC_BODY" | jq -r '((.required_status_checks.contexts // []) + [(.required_status_checks.checks // [])[] | .context]) | index("setlist forge check") | if . == null then "0" else "1" end' 2>/dev/null || printf 0)"
        cl_strict="$(printf '%s' "$FC_BODY" | jq -r 'if .required_status_checks.strict == true then "1" else "0" end' 2>/dev/null || printf 0)" # fail-open-ok: as above, 0 is the refusing value
        cl_co="$(printf '%s' "$FC_BODY" | jq -r 'if .required_pull_request_reviews.require_code_owner_reviews == true then "1" else "0" end' 2>/dev/null || printf 0)" # fail-open-ok: as above, 0 is the refusing value
        cl_prot=1 ;;
      404)
        if ! printf '%s' "$FC_BODY" | jq -e '.message == "Branch not protected"' >/dev/null 2>&1; then
          if [[ "$rs_enough" -eq 1 ]]; then FC_RULES_DETAIL="the protection query answered 404 without the documented absence message; the ruleset already requires all four, so nothing depends on it"
          else FC_RULES_STATE="forbidden"; FC_RULES_DETAIL="the protection query answered 404: $(printf '%s' "$FC_BODY" | jq -r '.message // ""' 2>/dev/null | head -c 160)"; return 0; fi
        fi ;;
      429)
        if [[ "$rs_enough" -eq 1 ]]; then FC_RULES_DETAIL="the protection query was rate limited; the ruleset already requires all four, so nothing depends on it"
        else FC_RULES_STATE="rate-limited"; return 0; fi ;;
      401|403)
        if [[ "$rs_enough" -eq 1 ]]; then FC_RULES_DETAIL="the protection query answered $FC_HTTP; the ruleset already requires all four, so nothing depends on it"
        else fc_forbidden_or_plan "the protection query"; return 0; fi ;;
      *)
        if [[ "$rs_enough" -eq 1 ]]; then FC_RULES_DETAIL="the protection query answered $FC_HTTP; the ruleset already requires all four, so nothing depends on it"
        else FC_RULES_STATE="unreachable"; FC_RULES_DETAIL="the protection query answered $FC_HTTP"; return 0; fi ;;
    esac
  fi
  # The union.
  if [[ "$rs_prot" -eq 1 || "$cl_prot" -eq 1 ]]; then
    FC_PROTECTED=1
    FC_REVIEWS="${rs_reviews:-0}"; [[ "${cl_reviews:-0}" -gt "$FC_REVIEWS" ]] && FC_REVIEWS="$cl_reviews"
    FC_CHECK_REQUIRED=0; [[ "$rs_checks" == "1" || "$cl_checks" == "1" ]] && FC_CHECK_REQUIRED=1
    FC_STRICT=0; [[ "$rs_strict" == "1" || "$cl_strict" == "1" ]] && FC_STRICT=1
    FC_CODEOWNER=0; [[ "$rs_co" == "1" || "$cl_co" == "1" ]] && FC_CODEOWNER=1
  else
    FC_PROTECTED=0
  fi
  FC_RULES_STATE="ok"; return 0
}

# The sentences of design section 6, one per forge state, printed by the arm
# that refuses on them under custody C and by step 9 as reports otherwise.
fc_forge_state_sentence() { # fc_forge_state_sentence -> prints "<code>|<sentence>|<next>" for a non-ok state, or "" when ok
  case "$FC_RULES_STATE" in
    unreachable)  if [[ "${FC_RULES_DETAIL:-}" == "no --protection-file"* ]]; then printf '[FC-FORGE-UNREACHABLE]|this check could not ask whether %s is protected: %s. A check that could not run has not passed.|replace the workflow running this check with the template\047s, which passes --protection-file.' "$TRUNK_SHOWN" "$FC_RULES_DETAIL"; return 0; fi
                  printf '[FC-FORGE-UNREACHABLE]|the forge did not answer whether %s is protected (%s), so this check cannot establish that the approval reached the trunk through a review. A check that could not run has not passed. Nothing about this pull request is wrong.|re-run the check when the forge answers.' "$TRUNK_SHOWN" "${FC_RULES_DETAIL:-no answer}" ;;
    forbidden)
      # THE CLASSIC protection endpoint needs
      # repository administration read, which no workflow permissions key
      # grants (the documentation of the forge itself), so a refusal there has a cause
      # "contents: read" cannot cure. Named when the protection query is the one
      # refused; a refused repository or rules query keeps the contents: read reading.
      case "${FC_RULES_DETAIL:-}" in
        "the protection query"*)
          printf '[FC-FORGE-FORBIDDEN]|the job\047s identity may not read %s\047s classic branch protection (%s): that endpoint needs repository administration, which a workflow\047s permissions block cannot grant, so the approval cannot be verified from it here. '\
'Expressed as a ruleset (Settings, Rules: a pull request with one approving review and review from Code Owners, the required check "setlist forge check", branches up to date), the protection is read with contents: read, and a job whose token may read branch protection can also run the check.'\
'|move the trunk\047s protection into that ruleset, then re-run the check.' "$TRUNK_SHOWN" "$FC_RULES_DETAIL" ;;
        *)
          printf '[FC-FORGE-FORBIDDEN]|the job\047s identity may not read %s\047s protection rules (%s), so the approval cannot be verified here without contents: read. A job that can read them can also run the check.|grant the workflow contents: read in its permissions block, as the template does.' "$TRUNK_SHOWN" "${FC_RULES_DETAIL:-the forge answered forbidden}" ;;
      esac ;;
    plan-limited) printf '[FC-FORGE-PLAN-LIMITED]|the forge does not offer protection rules for %s on this repository\047s plan (%s), so no review and no check can be required to land on it, and under forge custody there is no notary. '\
'A public repository, or a custody this layer can verify without a forge, also clears this.|move the repository to a plan that offers branch protection, then re-run the check.' "$TRUNK_SHOWN" "${FC_RULES_DETAIL:-the forge answered with a plan limit}" ;;
    rate-limited) printf '[FC-FORGE-RATE-LIMITED]|the forge refused the query for rate limiting. Never retried inside the check: a retry loop inside a required check is a hang with a timer.|re-run the check after the window named in the forge\047s answer.' ;;
    no-forge)     printf '[FC-NO-FORGE]|this instance declares forge custody and the check was run with no forge to ask (%s); a forge the check cannot query cannot be the notary.|run the check from the stamped workflow, which asks the forge.' "${FC_RULES_DETAIL:-run with --forge none}" ;;
    *) printf '' ;;
  esac
}

fc_verify_custody_forge() { # fc_verify_custody_forge <proj> <spec-path> <num> <rev> -> prints ONE token
  local proj="$1" num="$3" rev="$4" flip line code sentence next
  # $2 is the spec path the library hands every verifier; this one keys on the number.
  # 1. The flip is on the trunk: the commit that ADDED the document is an
  #    ancestor of the base. A git question; needs no forge. An empty rev is
  #    the merge INDEX (step 4), whose history is that of the base: a document that
  #    exists only in the index was introduced by this merge and has no flip
  #    commit at all, which is the same refusal.
  flip="$(git -C "$proj" log --no-show-signature --no-color --root --format=%H --diff-filter=A "${rev:-HEAD}" -- "specs/attest/$num.json" 2>/dev/null | tail -n1)"
  if [[ -z "$flip" ]] || ! git -C "$proj" merge-base --is-ancestor "$flip" "$BASE_SHA" 2>/dev/null; then
    fc_say "[FC-FLIP-NOT-ON-TRUNK]" "specs/attest/$num.json was added in this pull request's own history and is not on $TRUNK_SHOWN; under forge custody an approval is a flip the trunk has already accepted through review." "land specs/attest/$num.json on $TRUNK_SHOWN in its own reviewed pull request, then re-run this one."
    fc_set_verdict ATTEST-REFUSED
    printf 'FLIP-NOT-ON-TRUNK'; return 0
  fi
  # 2. The trunk is protected such that a review and this check are required.
  fc_query_rules
  if [[ "$FC_RULES_STATE" != "ok" ]]; then
    line="$(fc_forge_state_sentence)"; code="${line%%|*}"; sentence="${line#*|}"; next="${sentence##*|}"; sentence="${sentence%|*}"
    fc_say "$code" "$sentence" "$next"
    fc_set_verdict FORGE-UNREACHABLE
    printf 'FORGE-UNREACHABLE'; return 0
  fi
  if [[ "$FC_PROTECTED" != "1" ]]; then
    fc_say "[FC-FORGE-UNPROTECTED]" "$TRUNK_SHOWN is not protected on this forge: nothing requires a review or this check to land on it, so under forge custody there is no notary and no approval can be verified. A custody this layer can verify without a forge is the other way out. " \
"protect $TRUNK_SHOWN: require a pull request with one approving review and the check named \"setlist forge check\"."
    fc_set_verdict FORGE-UNPROTECTED
    printf 'FORGE-UNPROTECTED'; return 0
  fi
  if [[ "${FC_REVIEWS:-0}" -lt 1 ]]; then
    fc_say "[FC-NO-REVIEW-REQUIRED]" "$TRUNK_SHOWN requires no approving review, so a flip can land with no second person, which is not the custody this instance declares." "require one approving review to merge into $TRUNK_SHOWN in the forge's branch protection or ruleset."
    fc_set_verdict FORGE-UNPROTECTED
    printf 'FORGE-UNPROTECTED'; return 0
  fi
  if [[ "$FC_CHECK_REQUIRED" != "1" ]]; then
    fc_say "[FC-CHECK-NOT-REQUIRED]" "$TRUNK_SHOWN is protected but does not require the check named \"setlist forge check\", so the merge button does not enforce what this check verifies. A required check that is not required is a report." "add \"setlist forge check\" to the required status checks of $TRUNK_SHOWN."
    fc_set_verdict CHECK-NOT-REQUIRED
    printf 'CHECK-NOT-REQUIRED'; return 0
  fi
  # THE TRUNK MUST REQUIRE BRANCHES TO BE UP TO DATE.
  #
  # ONE REFUSAL PER ROOT CAUSE: this arm sits BELOW the
  # check-required refusal deliberately and is unreachable while that one fires,
  # because a trunk that does not require this check has nothing to be strict
  # ABOUT, and two codes for one cause is two things for an operator to fix when
  # there is one.
  #
  # Why it refuses rather than reports under custody C: this check is the notary,
  # and without the strict setting two pull requests can each be green against a
  # base neither of them merged into. The second one lands on a trunk its check
  # never read. That is precisely the guarantee "forge" custody claims.
  if [[ "$FC_STRICT" != "1" ]]; then
    fc_say "[FC-STRICT-NOT-REQUIRED]" "$TRUNK_SHOWN requires this check but does not require branches to be up to date before merging (the setting is \"Require branches to be up to date before merging\", beside the required status checks; on a ruleset it is the required_status_checks rule's strict policy). \
Without it two pull requests can both be green against a stale base and the second lands on a trunk this check never read, so under forge custody the notary is not one." "turn on \"Require branches to be up to date before merging\" for $TRUNK_SHOWN."
    fc_set_verdict STRICT-NOT-REQUIRED
    printf 'STRICT-NOT-REQUIRED'; return 0
  fi
  # THE TRUNK MUST REQUIRE REVIEW FROM CODE OWNERS. The check the
  # forge runs is the copy carried by the pull request of this file, of the hook library
  # and of the workflow; the stamped CODEOWNERS makes an edit to them a reviewed
  # change only where the trunk requires review from Code Owners. Under custody
  # C this check is the notary, so a trunk without that setting lets the pull
  # request rewrite the notary it is judged by. Last in the order, below strict:
  # a trunk that does not require this check has nothing whose
  # edits need reviewing, and one root cause is reported at a time.
  if [[ "$FC_CODEOWNER" != "1" ]]; then
    if [[ -n "$FC_CO_BASE" ]]; then
      fc_say "[FC-NO-CODE-OWNER-REVIEW]" "$TRUNK_SHOWN requires this check but not review from Code Owners (the setting is \"Require review from Code Owners\", beside the required approving review; on a ruleset it is the pull_request rule's require_code_owner_review). \
The check this forge runs is the pull request's own copy, and the stamped CODEOWNERS makes an edit to it, to the hooks or to the workflow a reviewed change only under that setting, so under forge custody the notary could be rewritten by the pull request it judges." "turn on \"Require review from Code Owners\" for $TRUNK_SHOWN."
    else
      fc_say "[FC-NO-CODE-OWNER-REVIEW]" "$TRUNK_SHOWN requires this check but not review from Code Owners (the setting is \"Require review from Code Owners\", beside the required approving review; on a ruleset it is the pull_request rule's require_code_owner_review). \
The check this forge runs is the pull request's own copy, and the base of this pull request carries no ownership file (.github/CODEOWNERS, CODEOWNERS or docs/CODEOWNERS), so no review by a named code owner can be required for an edit to it, to the hooks or to the workflow, and under forge custody the notary could be rewritten by the pull request it judges." "add an ownership file that puts /.githooks/, /.claude/, /specs/attest/ and /.github/ under a reviewer (/setlist:upgrade delivers the stamped one with its owner slot, run as /setlist:upgrade grow where .claude/sdd.json records solo), then turn on \"Require review from Code Owners\" for $TRUNK_SHOWN."
    fi
    fc_set_verdict FORGE-UNPROTECTED
    printf 'FORGE-UNPROTECTED'; return 0
  fi
  # THE SENTENCE, VERBATIM FROM THE RATIFIED DESIGN (section 5, decision 4).
  printf 'setlist forge check [FC-CUSTODY-VERIFIED] spec %s is covered by an approval under "forge" custody: the trunk %s is protected on this forge (a pull request with at least one approving review and the required check "setlist forge check" are required to land on it), the ACTIVE flip that wrote specs/attest/%s.json is an ancestor of that trunk, and the attestation\047s hash covers the '\
'spec\047s bytes in this merge. This establishes that the approval reached the trunk through the forge\047s review, not that any particular person decided; the forge\047s account security is the custody.\n' "$num" "$TRUNK_SHOWN" "$num" >&2
  printf 'VERIFIED'
}
# shellcheck disable=SC2034  # read by the DEFERRED-TO-FORGE arm of the sourced library
SLH_ATTEST_FORGE_VERIFIER="fc_verify_custody_forge"

# --- 4. the close verification over the merge index ---------------------------
# Steps 4 and 5 are the spec questions. The forge profile does not ask them (step 2).
if [[ "$FC_LIGHT" -eq 0 ]]; then
# shellcheck disable=SC2034  # read by the close verification of the sourced library (a merge, not a single-parent completion)
SLH_CLOSE_SINGLE_PARENT=0
# The CODEOWNERS pass of the close verification itself is the ADVISORY one of the hooks on the
# identity of the merging clone; this check runs the arm itself at step 9 with the
# identity of the forge and REFUSES (ruling 4), so the advisory pass is switched off.
# shellcheck disable=SC2034  # read by the close verification of the sourced library
SLH_CODEOWNERS_MODE=""
# --- 4a. the approval block, read from the base ------------------------------
# A pull request that removes or changes the "attestation" block of .claude/sdd.json would otherwise be judged
# under the block it writes, so one that turns the approval requirement off would pass without an approval.
# The block is read from the BASE, as the trunk is, WHEN IT IS IN FORCE THERE AND WHOLE: the reader of the library
# (slh_attest_load) reads the copy of the base as on, meaning required true, a custody it knows and a verify_with that is a
# string and not empty. Then steps 4 and 5 and the custody named at the end read a private copy of the merged file
# whose "attestation" is that of the base. Every other verdict of that reader on the base (off, a block that is not
# whole, an unknown custody) leaves the merged file read as it stands, so a block a pull request adds, switches on or
# repairs applies to that pull request. The reader is asked in a subshell, its state reset and its own refusal text
# not printed, so its conditions are written once. Only this key is taken from the base.
unset SLH_SDD
FC_MERGED_CONFIG="$FC_CLONE/.claude/sdd.json"
if [[ -f "$FC_MERGED_CONFIG" ]] && git -C "$REPO" cat-file -e "$BASE_SHA:.claude/sdd.json" 2>/dev/null; then
  git -C "$REPO" show "$BASE_SHA:.claude/sdd.json" > "$FC_TMP/base-sdd.json" 2>/dev/null \
    || could_not_run "[FC-APPROVAL-BLOCK-UNREAD] could not read the base's .claude/sdd.json, whose approval block judges this pull request" "run git show $BASE_SHA:.claude/sdd.json in the checkout to see the error, then re-run the check."
  FC_BASE_ATTEST="$(SLH_SDD="$FC_TMP/base-sdd.json"; SLH_ATTEST_STATE=""; slh_attest_load "$FC_CLONE" >/dev/null 2>&1; printf '%s' "$SLH_ATTEST_STATE")"
  FC_BLOCK_SAME="no"
  if [[ "$FC_BASE_ATTEST" == "on" ]]; then
    # One jq: its first line says whether the merged block differs from the base, and the second is the merged
    # file with the block of the base in place.
    FC_JUDGED="$(jq -c --slurpfile b "$FC_TMP/base-sdd.json" '(if .attestation == $b[0].attestation then "same" else "differs" end), (.attestation = $b[0].attestation)' "$FC_MERGED_CONFIG" 2>/dev/null || exit 1; printf x)" \
      || could_not_run "[FC-APPROVAL-BLOCK-UNREAD] jq could not read the approval block of the base or of the pull request in .claude/sdd.json" "run jq . .claude/sdd.json on the base and on the head to find the error, then re-run the check."
    FC_JUDGED="${FC_JUDGED%x}"; FC_BLOCK_SAME="${FC_JUDGED%%$'\n'*}"; FC_BLOCK_SAME="${FC_BLOCK_SAME//\"/}"
  fi
  if [[ "$FC_BLOCK_SAME" == "same" || "$FC_BLOCK_SAME" == "differs" ]]; then
    printf '%s' "${FC_JUDGED#*$'\n'}" > "$FC_TMP/judged-sdd.json" \
      || could_not_run "[FC-SCRATCH-FAILED] could not write the copy of .claude/sdd.json the approval steps read" "check that the temporary directory is writable, then re-run the check."
    if [[ "$FC_BLOCK_SAME" == "differs" ]]; then
      fc_report "[FC-ATTESTATION-FROM-BASE]" "this pull request changes the \"attestation\" block of .claude/sdd.json while its base requires approval with a whole block, and the approval steps judge it under the block of the base, as the trunk is read; the change applies from the next pull request. To change the block, land that edit in its own pull request that touches no role path."
    fi
    # shellcheck disable=SC2034  # read by the approval readers of the sourced library
    SLH_SDD="$FC_TMP/judged-sdd.json"
  fi
fi
fc_clear_verdict
# The close verification re-verifies the approval of the closing spec over its FINAL
# bytes, so under custody C the forge is asked here first; a forge refusal
# inside it carries its own token (FORGE-UNREACHABLE, FORGE-UNPROTECTED,
# CHECK-NOT-REQUIRED, ATTEST-REFUSED) rather than that of the close.
slh_verify_close "$FC_CLONE" "$TRUNK_NAME" "the forge check" || true # fail-open-ok: the refusal is recorded in SLH_REFUSED and decided on the next line, so every reason prints before the one token
FC_T="$(fc_verdict)"; [[ "$SLH_REFUSED" -eq 0 ]] || refuse "${FC_T:-CLOSE-REFUSED}"

# --- 5. the attestation walk over the range -----------------------------------
fc_clear_verdict
slh_attest_walk "$FC_CLONE" "the history this pull request adds to $TRUNK_SHOWN" "$HEAD_SHA" "$BASE_SHA..$HEAD_SHA" || true # fail-open-ok: recorded in SLH_REFUSED and decided on the next line
FC_T="$(fc_verdict)"; [[ "$SLH_REFUSED" -eq 0 ]] || refuse "${FC_T:-ATTEST-REFUSED}"
fi

# --- 6. the content scan over the range ---------------------------------------
slh_scan_walk "$FC_CLONE" "the history this pull request adds to $TRUNK_SHOWN" "$BASE_SHA..$HEAD_SHA" || true # fail-open-ok: recorded in SLH_REFUSED and decided on the next line
[[ "$SLH_REFUSED" -eq 0 ]] || refuse SCAN-REFUSED

# --- 7. the third gate tier, in the merged worktree ---------------------------
if ! slh_run_gate_command "$FC_CLONE" push; then
  refuse GATE-RED
fi
[[ "$SLH_REFUSED" -eq 0 ]] || refuse GATE-RED

# --- 8. the merge committed, and the trunk audit over it ----------------------
if ! git -C "$FC_CLONE" diff --cached --ignore-submodules=none --quiet 2>/dev/null; then
  git -C "$FC_CLONE" commit -q --no-verify -m "setlist forge check: scratch merge of $HEAD_SHA onto $TRUNK_NAME" >/dev/null 2>&1 \
    || could_not_run "[FC-SCRATCH-FAILED] could not commit the scratch merge" "point TMPDIR at a writable directory with free space on the runner, then re-run the check."
fi
MERGE_SHA="$(git -C "$FC_CLONE" rev-parse HEAD 2>/dev/null)" # fail-open-ok: an unreadable HEAD is empty, differs from the base, and the audit then dies on an unresolvable --until (exit 2), never clean
# The forge profile runs no audit (step 2): the merge is committed for the steps below and not audited.
if [[ "$FC_LIGHT" -eq 0 && "$MERGE_SHA" != "$BASE_SHA" ]]; then
  # The report streams to stderr as it runs and is kept, so an exit of 0 or 1
  # with no line counting what was audited reads as an audit that did not finish.
  bash "$AUDIT" "$FC_CLONE" --since "$BASE_SHA" --until "$MERGE_SHA" | tee "$FC_TMP/audit.out" >&2
  AUDIT_RC="${PIPESTATUS[0]}"
  # A CRASH IS NEVER A VERDICT: an exit other than 0, 1 and 2 (a signal, an interpreter that died) is no violation.
  if [[ "$AUDIT_RC" -ge 3 ]]; then
    could_not_run "[SLH-AUDIT-CRASHED] the trunk audit ended at exit $AUDIT_RC without a verdict (a signal or a crash), so it read nothing it could report; a check that could not run has not passed" "run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) in a checkout of the merge to see where it stops, then re-run the check."
  fi
  if [[ "$AUDIT_RC" -le 1 ]] && ! grep -qE '^audited [0-9]+ commits on ' "$FC_TMP/audit.out" 2>/dev/null; then
    could_not_run "[SLH-AUDIT-CRASHED] the trunk audit ended at exit $AUDIT_RC without the line that counts what it audited, so it did not finish reading; a check that could not run has not passed" "run the trunk audit by hand (bash .claude/hooks/trunk-audit.sh) in a checkout of the merge to see where it stops, then re-run the check."
  fi
  if [[ "$AUDIT_RC" -eq 2 ]]; then could_not_run "[FC-AUDIT-COULD-NOT-RUN] the trunk audit could not run (see above); exit 2 is never clean" "do what the trunk audit's own Next line above names, then re-run the check."; fi
  [[ "$AUDIT_RC" -eq 0 ]] || refuse AUDIT-VIOLATION
fi

# --- 8b. RENDER VALIDATION ----------------------------------------------------
#
# The claim this step makes is "every diagram block PARSES under the pinned
# Mermaid version", not "a PNG was produced". mermaid.parse() resolves a valid
# block and throws a real parse error on a broken one, headless, with a DOM
# shim and NO browser, and its verdict agrees with the full renderer
# (mermaid-cli + puppeteer) on every case of a twelve-case corpus covering
# flowchart, sequence, state, class, er and C4, both directions. So the step
# parses, with no browser download, and the boundary bullet states the price
# this step actually pays.
#
# THE RENDERER IS AN EXTERNAL COMMAND ON PATH, and there are exactly two shapes
# this step knows how to call. `setlist-mermaid-parse <file>` is what the stamped
# workflow installs; `mmdc -i <file> -o - -e pdf` is mermaid-cli, accepted so a
# forge that already has it needs nothing new. Anything else is "no renderer".
# mermaid-cli is asked the same question, does the block parse: its output goes to
# standard output and is discarded, so no scratch file is written and no file name
# is chosen, and only its standard error is kept as the words a
# refusal quotes. The format flag names one explicitly, which keeps the "no output
# format specified" notice out of those words; the verdict is the exit status
# whatever the format.
#
# ABSENCE IS A REPORT HERE AND A FAILED JOB IN THE WORKFLOW.
# Inside .github/workflows/setlist-forge-check.yml the install step succeeds or
# fails the job, so this report is reachable only when the stamped script runs
# somewhere else, which is a forge without node rather than a forge that skipped
# the check. "Never a pass on absence" stays true exactly where the check is
# required, and the public bullet says so in those words.
FC_RENDERER=""
if command -v setlist-mermaid-parse >/dev/null 2>&1; then FC_RENDERER="parse"
elif command -v mmdc >/dev/null 2>&1; then FC_RENDERER="mmdc"; fi

if [[ -z "$FC_RENDERER" ]]; then
  fc_report "[FC-DIAGRAM-NO-RENDERER]" "no Mermaid renderer is on PATH (neither setlist-mermaid-parse nor mmdc), so no diagram block was parsed. Inside the stamped workflow the renderer step fails the job rather than reaching this line, so this report means the check is running somewhere that has no node. Put a renderer on the runner's PATH to turn the diagram blocks into a checked claim."
else
  FC_DIAG_FILES="$(git -C "$FC_CLONE" ls-files --cached -- 'docs/diagrams/*.md' 'steering/structure.md' 2>/dev/null || true)" # fail-open-ok: no listed files means no blocks to parse, and the field and node checks in step 4 already ran over the same merge; this step adds a claim, it is not the only reader
  FC_DIAG_BAD=0
  while IFS= read -r fcd; do
    [[ -n "$fcd" ]] || continue
    fcblob="$(git -C "$FC_CLONE" show ":$fcd" 2>/dev/null || true)" # fail-open-ok: an unreadable file yields no blocks; the close verification already refused an unreadable spec surface
    [[ -n "$fcblob" ]] || continue
    # One block at a time, because the refusal has to NAME the block that failed
    # and a whole-file parse can only say the file is bad.
    fccount="$(printf '%s\n' "$fcblob" | awk -v want=0 "$SLH_DIAGRAM_MERMAID_BLOCK_AWK")" # fail-open-ok: an unreadable count yields empty, the loop below runs zero times, and this step adds a claim rather than being the only reader of this merge
    fcn=1
    while [[ "$fcn" -le "${fccount:-0}" ]]; do
      fctmp="$FC_TMP/diagram-$fcn.mmd"
      printf '%s\n' "$fcblob" | awk -v want="$fcn" "$SLH_DIAGRAM_MERMAID_BLOCK_AWK" > "$fctmp"
      if [[ ! -s "$fctmp" ]]; then fcn=$((fcn + 1)); continue; fi
      fcok=0
      if [[ "$FC_RENDERER" == "parse" ]]; then
        fcout="$(setlist-mermaid-parse "$fctmp" 2>&1)" && fcok=1
      else
        fcout="$(mmdc -i "$fctmp" -o - -e pdf 2>&1 >/dev/null)" && fcok=1
      fi
      if [[ "$fcok" -ne 1 ]]; then
        # The file is a name and the words of the renderer are free text: the parser
        # quotes the block by the author, so its control bytes and newlines go and its
        # words and the 300 cap stay.
        fc_say "[FC-DIAGRAM-RENDER]" "$(slh_bound name "$fcd"): Mermaid block $fcn does not parse under the pinned version, so the diagram this repository claims to draw cannot be drawn. The renderer said: $(slh_bound text "$fcout" | head -c 300)" "fix Mermaid block $fcn in $(slh_bound name "$fcd") so it parses, then push."
        FC_DIAG_BAD=1
      fi
      fcn=$((fcn + 1))
    done
  done <<EOF
$FC_DIAG_FILES
EOF
  [[ "$FC_DIAG_BAD" -eq 0 ]] || refuse DIAGRAM-RENDER
fi

# --- 9a. the CODEOWNERS bridge with the forge identity --------------------
#
# The identity is the AUTHOR of the pull request as the forge reports it (--author,
# the workflow passes the login of the event); a plain runner with no author falls
# back to the author email of the head commit, which is what the audit reads. Handles
# match the login; teams and emails are resolved at the forge with the job
# token, and a query the forge does not answer is UNVERIFIABLE (section 6
# rows), never "not a member".
fc_resolve_owner() { # fc_resolve_owner <owner> <login> -> yes | no | unknown; an unanswered query is recorded for the caller
  local owner="$1" login="$2" org team email
  [[ "$FC_FORGE" == "github" && -n "$FC_REPO" ]] || return 0
  case "$owner" in
    @*/*)
      org="${owner#@}"; team="${org#*/}"; org="${org%%/*}"
      if ! fc_forge_get "orgs/$org/teams/$team/memberships/$login"; then printf 'unreachable' > "$FC_TMP/resolve-fail"; printf 'unknown'; return 0; fi
      case "$FC_HTTP" in
        200) if printf '%s' "$FC_BODY" | jq -e '.state == "active"' >/dev/null 2>&1; then printf 'yes'; else printf 'no'; fi ;;
        404) printf 'no' ;;
        429) printf 'rate-limited' > "$FC_TMP/resolve-fail"; printf 'unknown' ;;
        *)   printf 'forbidden:%s' "$FC_HTTP" > "$FC_TMP/resolve-fail"; printf 'unknown' ;;
      esac ;;
    @*) printf 'unknown' ;;
    *)
      if ! fc_forge_get "users/$login"; then printf 'unreachable' > "$FC_TMP/resolve-fail"; printf 'unknown'; return 0; fi
      case "$FC_HTTP" in
        200) email="$(printf '%s' "$FC_BODY" | jq -r '.email // ""' 2>/dev/null)" # fail-open-ok: an unreadable or private email is empty and matches no owner, which reads as "no" below, and "no" REFUSES
             slh_fold "$email"; email="$SLH_FOLD"; slh_fold "$owner"
             if [[ -n "$email" && "$email" == "$SLH_FOLD" ]]; then printf 'yes'; else printf 'no'; fi ;;
        429) printf 'rate-limited' > "$FC_TMP/resolve-fail"; printf 'unknown' ;;
        *)   printf 'forbidden:%s' "$FC_HTTP" > "$FC_TMP/resolve-fail"; printf 'unknown' ;;
      esac ;;
  esac
  return 0
}
if [[ "$FC_LIGHT" -eq 0 && -n "$SLH_OWNS_DECLARED" ]]; then
  SLH_REFUSED=0
  rm -f "$FC_TMP/resolve-fail"
  if ! slh_codeowners_load "$FC_CLONE"; then
    refuse CODEOWNERS-UNREADABLE
  fi
  if [[ "$SLH_CODEOWNERS_STATE" == "ok" ]]; then
    if [[ -n "$FC_AUTHOR" ]]; then
      # shellcheck disable=SC2034  # read by the ownership check of the sourced library
      SLH_CODEOWNERS_RESOLVER="fc_resolve_owner"
      # shellcheck disable=SC2086  # the declared set is space-separated by construction (Owns: forbids spaces)
      slh_owns_codeowners_check "the forge check" refuse login "$FC_AUTHOR" $SLH_OWNS_DECLARED
    else
      # shellcheck disable=SC2086
      slh_owns_codeowners_check "the forge check" refuse email "$(git -C "$FC_CLONE" log --no-show-signature --no-color -1 --format=%ae "$HEAD_SHA" 2>/dev/null)" $SLH_OWNS_DECLARED
    fi
    if [[ -f "$FC_TMP/resolve-fail" ]]; then
      case "$(cat "$FC_TMP/resolve-fail")" in
        rate-limited) fc_say "[FC-FORGE-RATE-LIMITED]" "the forge refused an ownership query for rate limiting. An owner this check could not resolve is not a match and not a mismatch: the check could not run." "re-run the check after the window named in the forge's answer." ;;
        forbidden:*)  fc_say "[FC-FORGE-FORBIDDEN]" "the job's identity may not read a team membership or a user record the ownership file names ($(cat "$FC_TMP/resolve-fail")), so the declared files cannot be checked against their owners here. Granting the workflow the read it needs also clears this." "name these owners in .github/CODEOWNERS as user logins, then re-run the check." ;;
        *)            fc_say "[FC-FORGE-UNREACHABLE]" "the forge did not answer an ownership query, so the declared files cannot be checked against their owners here. A check that could not run has not passed." "re-run the check when the forge answers." ;;
      esac
      refuse FORGE-UNREACHABLE
    fi
    [[ "$SLH_REFUSED" -eq 0 ]] || refuse CODEOWNERS-MISMATCH
  fi
fi

# --- 9. the forge questions that are reports under a custody that is not C ----
FC_CUSTODY="none declared"
[[ "$FC_LIGHT" -eq 1 ]] || slh_attest_load "$FC_CLONE" >/dev/null 2>&1 || true # fail-open-ok: only the custody NAME for the pass line is read here; the refusals of the load itself already decided steps 4 and 5
[[ "$FC_LIGHT" -eq 0 && "$SLH_ATTEST_STATE" == "on" ]] && FC_CUSTODY="$SLH_ATTEST_CUSTODY"
unset SLH_SDD # the custody named is the one the approval steps judged under; nothing after reads the copy
if [[ "$FC_FORGE" == "github" ]]; then
  fc_query_rules
  if [[ "$FC_RULES_STATE" == "ok" ]]; then
    if [[ "$FC_CUSTODY" != "forge" ]]; then
      # REPORT cells, never passes on absence: under a custody that is not C the
      # trunk protection is not part of any claim this instance makes, so the
      # fact is reported and the verdict rests on the predicates above.
      if [[ "$FC_PROTECTED" != "1" ]]; then
        fc_report "[FC-FORGE-UNPROTECTED]" "$TRUNK_SHOWN is not protected on this forge: nothing requires a review or this check to land on it. Under custody \"$FC_CUSTODY\" the verdict above stands; the merge button enforces it only where this check is required."
      else
        [[ "${FC_REVIEWS:-0}" -ge 1 ]] || fc_report "[FC-NO-REVIEW-REQUIRED]" "$TRUNK_SHOWN requires no approving review. Under custody \"$FC_CUSTODY\" the verdict above stands."
        [[ "$FC_CHECK_REQUIRED" == "1" ]] || fc_report "[FC-CHECK-NOT-REQUIRED]" "$TRUNK_SHOWN is protected but does not require the check named \"setlist forge check\", so the merge button does not enforce what this check verifies. Add it to the required status checks; a required check that is not required is a report."
        # The report half of TE4, beside the review count. Same root-cause rule as
        # the refusing arm: silent while the check is not required at all.
        [[ "$FC_CHECK_REQUIRED" != "1" || "$FC_STRICT" == "1" ]] || fc_report "[FC-STRICT-NOT-REQUIRED]" "$TRUNK_SHOWN requires this check but does not require branches to be up to date before merging, so two pull requests can both be green against a stale base. Under custody \"$FC_CUSTODY\" the verdict above stands; turn the setting on where this check is the notary."
      fi
    fi
    # The report half of the code-owner review refusal, under EVERY custody (under
    # custody C it is reached only where no forge verifier ran, because the verifier
    # refuses first). Same root-cause rule as the refusing arm: silent while the
    # check is not required at all.
    # The forge profile stamps no ownership file, so the two reports below, which name it and the audit, are not made.
    if [[ "$FC_LIGHT" -eq 0 && "$FC_PROTECTED" == "1" && "$FC_CHECK_REQUIRED" == "1" && "$FC_CODEOWNER" != "1" ]]; then
      if [[ -n "$FC_CO_BASE" ]]; then
        fc_report "[FC-NO-CODE-OWNER-REVIEW]" "$TRUNK_SHOWN requires this check but not review from Code Owners (\"Require review from Code Owners\"), so the stamped CODEOWNERS names reviewers without requiring them and a pull request can edit the check it is judged by. Under custody \"$FC_CUSTODY\" the verdict above stands; turn the setting on where this check is the notary."
      else
        fc_report "[FC-NO-CODE-OWNER-REVIEW]" "$TRUNK_SHOWN requires this check but not review from Code Owners (\"Require review from Code Owners\"), and the base of this pull request carries no ownership file, so no reviewer is named and a pull request can edit the check it is judged by. Under custody \"$FC_CUSTODY\" the verdict above stands; where this check is the notary, add an ownership file naming a reviewer for the enforcement paths and turn the setting on."
      fi
    fi
    # Amendment 3: the report fires only where a rebase merge is POSSIBLE on
    # the trunk, the repository flag AND the ruleset allowed_merge_methods.
    if [[ "$FC_LIGHT" -eq 0 && "$FC_REBASE" == "1" && "$FC_RULESET_REBASE" != "0" ]]; then
      fc_report "[FC-REBASE-MERGE-ENABLED]" "this repository allows rebase merges; a rebase merge lands every commit of this branch on $TRUNK_SHOWN as direct feature code and the next check will refuse the trunk. Disable rebase merging, or merge with a merge commit."
    fi
  elif [[ "$FC_CUSTODY" != "forge" ]]; then
    fc_print "setlist forge check report" "the forge did not answer the protection query (${FC_RULES_DETAIL:-$FC_RULES_STATE}); under custody \"$FC_CUSTODY\" nothing above depends on it."
  fi
fi

# --- 10. PASS ---------------------------------------------------------------
fc_cleanup
if [[ "$FC_LIGHT" -eq 1 ]]; then printf "PASS (profile: forge; no spec question asked)\n"; exit 0; fi
case "$FC_CUSTODY" in
  forge) printf 'PASS (custody: forge, verified at the forge)\n' ;;
  "none declared") printf 'PASS (custody: none declared)\n' ;;
  *) printf 'PASS (custody: %s)\n' "$FC_CUSTODY" ;;
esac
exit 0
