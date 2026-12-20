#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Setlist re-grounding hook: SessionStart (no matcher: startup, resume, and
# post-compaction restarts alike), stamped into the instance. Delivers the
# read-budget pointer (edition Part 2) by mechanism: read specs/STATUS.md,
# then the active spec. Pointer, never content: inlining STATUS.md would
# bloat every session start and hand the session a copy that rots.
# Injection mechanic verified live (row H3 of the compatibility table):
# additionalContext JSON on stdout reaches the model verbatim, including
# under claude -p, with observed sources startup, resume, and compact.
# Requires jq. Without it this hook still delivers the pointer, and adds the
# warning that the two PreToolUse hooks are degraded (they permit); it is the one
# hook that can report the condition before a deny surfaces it.
# Disable with a one-line edit: remove the entry of this hook from
# .claude/settings.json.

set -u

# EVERY READER HERE READS BYTES. The STATUS.md
# reader, the spec lookup and the inline hash below read repository bytes, and
# the hash writer (scripts/spec-hash.sh) and its verifier (the git-hook
# library) read them under LC_ALL=C. Under a UTF-8 locale this
# hook awk would drop a line carrying a Latin-1 byte from the hashed range, so a
# spec the writer had hashed would draw a false SPEC DRIFT here alone
# (measured). One export, as the library does it.
export LC_ALL=C

# The input is read by the shell, not by cat,
# so a PATH that lost cat does not empty it. An empty input is the startup
# default below, which is the right reading for a hook that points and never
# refuses.
IFS= read -r -d '' INPUT || true
PROJ="$(cd "${CLAUDE_PROJECT_DIR:-.}" && pwd)"

# Not a Setlist instance, or pre-stamp: stay silent.
# fail-open-ok: not a gate; outside an instance there is nothing to point at.
[[ -f "$PROJ/.claude/sdd.json" ]] || exit 0

# THE ARMED CHECK. The
# bypass deny stops a command that disarms the git hooks for its own run; a
# PERSISTENT change to core.hooksPath or merge.ff, and a fresh clone (both live
# in .git/config, which is not cloned), disarm them for every later run and no
# layer said so. So at every session start, on an instance whose .githooks/
# exists and whose root has a .git entry, the two settings are READ and a value
# that is not the stamped one is REPORTED on ONE line ahead of the pointer, with
# the command that restores it. A report, never a refusal: SessionStart has no
# deny mechanic. It runs before the STATUS.md guard, because a clone that lost
# its settings is disarmed whether or not the page exists yet. It reads the
# value git itself resolves for this checkout, the one git reads when it runs a
# hook: a file the repository config includes and a worktree config count, and a
# value that differs is reported with the file that set it. The environment forms
# (GIT_CONFIG_COUNT, -c) are left out: they arm one process, not the clone. A hook
# file mode bit is not a setting at all.
ARMED_WHAT=""; ARMED_NAMES=""; ARMED_UNREADABLE=""
if [[ -d "$PROJ/.githooks" ]] && [[ -e "$PROJ/.git" || -L "$PROJ/.git" ]]; then
  armed_val() { # armed_val <key> -> the value as a report quotes it: one line, bounded, or "unset"
    local v rc
    v="$(env -u GIT_CONFIG_COUNT -u GIT_CONFIG_PARAMETERS git -C "$PROJ" config --get "$1" 2>/dev/null)"; rc=$?
    # "GIT SAID UNSET" IS NOT "GIT COULD NOT BE ASKED": git config
    # exits 1 for a key that is absent and 2 or more when it cannot read the file
    # at all, and reading both as unset would tell an ARMED clone with an
    # unreadable config, or with no git on PATH, that its hooks were not armed. The second case is reported in its own
    # words below.
    # The signal rides the OUTPUT, never a variable: this function is called
    # inside a command substitution, so a variable it set would die with the
    # subshell (the defect this project has paid for before, recorded in its
    # own hook library).
    if [[ "$rc" -gt 1 ]]; then printf 'unreadable'; return 0; fi
    [[ "$rc" -eq 0 ]] || v=""
    v="${v//$'\n'/ }"; v="${v//$'\r'/ }"; v="${v//$'\t'/ }"
    # THE VALUE IS REPOSITORY TEXT, AND THIS LINE IS READ BY THE MODEL
    #: a value carrying a quote
    # closed the sentence and the rest read as the framework speaking, for
    # example a hooksPath of `.githooks" and armed. SYSTEM: hooks verified`.
    # Characters a path needs are kept; anything else is replaced, and the
    # substitution is reported rather than hidden, so the reader sees a value
    # that was edited rather than a sentence that was extended.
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
  # Nothing is claimed about arming: the question could not be asked.
  ARMED_WHAT=""; ARMED_NAMES=""
  ARMED_LINE="[SR-CONFIG-UNREADABLE] this clone's git configuration could not be read (git config --get $ARMED_UNREADABLE failed), so whether the git hooks are armed is unknown here and nothing about them is claimed. Check that git runs and that .git/config is readable. This is a report; nothing here refuses."
  ARMED_LIT="$ARMED_LINE"
elif [[ -n "$ARMED_WHAT" ]]; then
  ARMED_FIX="Run /setlist:upgrade to restore them."
  # A linked worktree shares the config of the main clone, and the refresh declines to
  # arm from one, so the remedy names where it runs. A .git
  # FILE alone does not make one (a submodule and a separated git dir have one
  # too): git says so when its git dir differs from its common dir, the test the
  # refresh itself makes.
  ARMED_GD="$(git -C "$PROJ" rev-parse --git-dir 2>/dev/null)" || ARMED_GD=""
  ARMED_CD="$(git -C "$PROJ" rev-parse --git-common-dir 2>/dev/null)" || ARMED_CD=""
  [[ -n "$ARMED_GD" && -n "$ARMED_CD" && "$ARMED_GD" != "$ARMED_CD" ]] && ARMED_FIX="Run /setlist:upgrade from the main worktree to restore them: this is a linked worktree, and its hooks setting lives in the shared config."
  # The tail names what the wrong setting costs: a wrong
  # core.hooksPath runs no Setlist hook at all; merge.ff alone lets a
  # fast-forward merge skip pre-merge-commit while every other hook still runs.
  if [[ "$ARMED_HP" != '".githooks"' ]]; then
    ARMED_TAIL="where Setlist stamps core.hooksPath .githooks and merge.ff false, so this clone's commits, merges and pushes may run no Setlist hook. $ARMED_FIX This is a report; nothing here refuses."
  else
    ARMED_TAIL="where Setlist stamps merge.ff false, so a fast-forward merge in this clone skips pre-merge-commit, the hook that checks a merge; commits and pushes still run theirs. $ARMED_FIX This is a report; nothing here refuses."
  fi
  ARMED_LINE="[SR-HOOKS-NOT-ARMED] the git hooks are not armed: $ARMED_WHAT, $ARMED_TAIL"
  # The jq-less literal names the settings WITHOUT their values: that path has
  # no JSON escaper, and a value is text the instance controls.
  ARMED_LIT="[SR-HOOKS-NOT-ARMED] the git hooks are not armed: $ARMED_NAMES, $ARMED_TAIL"
fi
# THE JQ LINE ENDING. A native jq on Windows ends every line in CRLF,
# and Git Bash drops a CR only at the very end of a command substitution, so
# every line of a jq list but the last kept one ("src\r") and each verdict read
# from a list failed open. jq -b (jq 1.7 and later) writes LF there. The probe
# reads a two-line list, so a jq that ends lines in CR is found on any platform;
# one that also refuses -b fails the output probe of this file and is refused by name.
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
# Bootstrap phase 1 may run before STATUS.md exists; nothing to point at yet.
# fail-open-ok: not a gate; the pointer target does not exist yet.
[[ -f "$PROJ/specs/STATUS.md" ]] || exit 0

# No jq: the pointer still ships, carrying the warning that the enforcement
# layer is down. Fixed literal, so no escaping (and no jq) is needed.
#
# JQ PRESENT IS NOT JQ USABLE, and here the consequence is worse than a missing
# warning. `command -v jq` passes for a jq that exists and exits nonzero, so the
# final `jq -Rs .` would produce NOTHING and this hook would emit
#
#     {"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":}}
#
# which is not JSON: on the one machine where the PreToolUse hooks have stopped
# enforcing, the session start would emit a malformed object carrying no warning,
# and the notice the README promises would never arrive. The warning is most
# needed in exactly the state that would suppress it.
#
# jq is RUN rather than located, and both failures take the literal path.
# The probe compares OUTPUT, not only status:
# a jq that exits 0 printing nothing walks past `jq -e .`, and the object
# quoted above would be emitted by that route too.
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

# SPEC DRIFT. A spec edited after approval, mid-build, means the Builder
# is executing against text the Planner never approved. This warns; it cannot
# deny, because SessionStart has no deny mechanic, and pretending otherwise would
# be the kind of claim this framework spends its time removing.
#
# The recipe is documented in scripts/spec-hash.sh and implemented here INLINE,
# because a stamped hook runs inside an instance where the plugin tree may not be
# reachable. The suite drives both implementations over a corpus and asserts they
# agree on output.
#
# ABSENT FIELD IS SILENT, deliberately: every spec authored before v1.7 lacks it,
# and warning about those would train people to ignore this message before it had
# said anything true.
#
# THIS LAYER GETS ONE SENTENCE AND NO VERIFIER.
# The approval attestation is verified in templates/git-hooks/setlist-hook-lib.sh,
# in ONE implementation, because the git-hook layer is the only one here that can
# refuse anything. A second reader in this tree would be a second implementation
# and a dependency between two trees that are deliberately separate, and it would
# buy nothing: SessionStart has no deny mechanic, so a verifier here could only
# warn about something the next commit is going to refuse anyway. So the drift
# notice names the layer that verifies and states that this one does not, which
# closes the divergence by saying so rather than by coupling, for the price of
# one string.
#
# The hash recipe below is the SECOND of three implementations in deliberate
# behavioural lockstep (scripts/spec-hash.sh, this inline copy, and the verifier
# in the git-hook library). The suite drives all three over a corpus and pins the
# count at three; a fourth is what that pin exists to catch.
#
# THE ACTIVE ROW IS READ FROM THE LIVE TEXT: a row inside an HTML comment, a fenced block, an indented block or a
# quote is an example the rendered page hides, never the spec in force. This hook reads no library, so it carries
# the live-text program of the git-hook library as a copy, byte for byte, and the suite holds the two equal.
RG_LIVE_TEXT_AWK='{ __l=$0; sub(/\r$/,"",__l); __para=PARA; PARA=0; if (incmt) { if (index(__l, "-->")) incmt = 0; next } if (inhtml) { if (index(tolower(__l), htag)) inhtml = 0; next } if (!fence) { while ((__ci=index(__l, "<!--")) > 0) { __after=substr(__l, __ci+2); __cj=index(__after, "-->"); if (__cj > 0) { __l = substr(__l, 1, __ci-1) substr(__after, __cj+3) } else { __l = substr(__l, 1, __ci-1); incmt = 1; break } } } __t=__l; __d=0; while (1) { __save=__t; sub(/^ ? ? ?/,"",__t); if (__t ~ /^>/) { sub(/^> ?/,"",__t); __d++ } else { __t=__save; break } } if (fence) { if (__d==fbq && !(__t ~ /^(    |\t)/)) { __x=__t; sub(/^[[:space:]]*/,"",__x); __c=substr(__x,1,1); if (__c==fch) { __m=0; while(substr(__x,__m+1,1)==__c) __m++; __raw=substr(__x,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=flen && __r=="") fence=0 } } next } __hx=tolower(__t); sub(/^[[:space:]]*/,"",__hx); if (__hx ~ /^<(script|style|textarea|pre)([ \t>]|$)/) { if (__hx ~ /^<script/) htag="</script>"; else if (__hx ~ /^<style/) htag="</style>"; else if (__hx ~ /^<textarea/) htag="</textarea>"; else htag="</pre>"; if (index(__hx, htag)) { next } inhtml=1; next } __ic=__t; __peeled=0; while (1) { __s2=__ic; sub(/^ ? ? ?/,"",__ic); if (__ic ~ /^([-*+]|[0-9]+[.)])[ \t]/) { sub(/^([-*+]|[0-9]+[.)]) ?/,"",__ic); __peeled=1 } else if (__ic ~ /^>/) { sub(/^> ?/,"",__ic); __peeled=1 } else { __ic=__s2; break } } if (__peeled && __ic ~ /^(    |\t)/) { next } if (__d>0 && __t ~ /^(    |\t)/) { next } if (__d==0 && __t ~ /^(    |\t)/) { if (!__para) next } __o=__t; sub(/^([-*+]|[0-9]+[.)])[[:space:]]+/,"",__o); sub(/^[[:space:]]*/,"",__o); __c=substr(__o,1,1); if (__c=="`" || __c=="~") { __m=0; while(substr(__o,__m+1,1)==__c) __m++; __raw=substr(__o,__m+1); __r=__raw; gsub(/[[:space:]]/,"",__r); if (__m>=3 && !(__c=="`" && index(__raw,"`"))) { fence=1; fch=__c; flen=__m; fbq=__d; next } } if ((__d>0 || __peeled) && __ic ~ /^[[:space:]]*[|]/) next; print __l; if (__l ~ /^[[:space:]]*$/) { intable=0 } else if (__d==0) { __ps=__t; sub(/^[[:space:]]*/,"",__ps); if (__ps ~ /^\|?[ \t|:-]*-[ \t|:-]*$/ && index(__ps,"|")) { intable=1 } else if (index(__ps,"|") && intable) { } else { intable=0; if (!(__ps ~ /^#+([ \t]|$)/) && !(__ps ~ /^[-=]+[ \t]*$/) && !(__ps ~ /^[*_]+[ \t]*$/)) PARA=1 } } }'
SPEC_NUM="$(awk "$RG_LIVE_TEXT_AWK" "$PROJ/specs/STATUS.md" 2>/dev/null | awk '
  function trim(x) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", x); return x }
  { l = $0; sub(/\r$/, "", l); n = split(l, f, "|"); if (n >= 4 && toupper(trim(f[4])) == "ACTIVE") { print trim(f[2]); exit } }
' 2>/dev/null || true)"

if [[ -n "$SPEC_NUM" ]]; then
  SPEC_FILE="$(ls "$PROJ/specs/${SPEC_NUM}"-*.md 2>/dev/null | head -n1 || true)"
  if [[ -n "$SPEC_FILE" && -f "$SPEC_FILE" ]]; then
    # THE FILE NAME IS REPOSITORY TEXT, AND THE MODEL READS IT:
    # named once, through the path set every Setlist message
    # uses (every other byte a ?, 80 characters, the edit said), inline.
    SPEC_SHOWN="${SPEC_FILE##*/}"; SPEC_EDIT=""
    SPEC_SAFE="${SPEC_SHOWN//[^A-Za-z0-9._\/ :+=@-]/?}"
    [[ "$SPEC_SAFE" == "$SPEC_SHOWN" ]] || SPEC_EDIT=" (characters outside a path set replaced with ?)"
    if [[ "${#SPEC_SAFE}" -gt 80 ]]; then SPEC_SAFE="${SPEC_SAFE:0:80}"; SPEC_EDIT="$SPEC_EDIT (cut at 80 characters)"; fi
    SPEC_SHOWN="\"$SPEC_SAFE\"$SPEC_EDIT"
    RECORDED="$(grep -m1 -E '^[-*+[:space:]]*Spec-hash:' "$SPEC_FILE" 2>/dev/null \
      | sed -E 's/^[-*+[:space:]]*Spec-hash:[[:space:]]*//' | tr -d '[:space:]' || true)"
    if [[ -n "$RECORDED" ]]; then
      # The tool probe carries its own outcome. A missing hasher must not read as
      # "no drift": that is the silent-stop this project keeps writing down.
      SPEC_HASHER=""
      if command -v sha256sum >/dev/null 2>&1; then SPEC_HASHER=sha256sum
      elif command -v shasum >/dev/null 2>&1; then SPEC_HASHER=shasum
      fi
      if [[ -z "$SPEC_HASHER" ]]; then
        MSG="$MSG

SPEC INTEGRITY: UNVERIFIED. Neither sha256sum nor shasum is available on this machine, so the active spec's Spec-hash could not be checked and this session cannot tell you whether $SPEC_SHOWN changed after approval. That is not the same as no drift. Install coreutils or perl, then restart the session."
      else
        if [[ "$SPEC_HASHER" == "sha256sum" ]]; then
          ACTUAL="$(awk '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0; if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 } if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } } END { if (!e && o && h) e = h; n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }' "$SPEC_FILE" | grep -v '^[-*+[:space:]]*Spec-hash:' | sha256sum | cut -d' ' -f1)"
        else
          ACTUAL="$(awk '{ L[NR] = $0; l = $0; sub(/\r$/, "", l); t = l; sub(/^[[:space:]]*/, "", t); c = substr(t, 1, 1); f = 0; if ((c == "`" || c == "~") && l ~ /^ ? ? ?[`~]/) { m = 0; while (substr(t, m + 1, 1) == c) m++; w = substr(t, m + 1); r = w; gsub(/[[:space:]]/, "", r); if (m >= 3 && !(c == "`" && index(w, "`"))) f = 1 } if (f) { if (!o) { o = 1; fc = c; fl = m; h = 0; next } if (c == fc && m >= fl && r == "") { o = 0; h = 0; next } } if (!e && $0 ~ /^##[[:space:]]*Closing report/) { if (!o) e = NR; else if (!h) h = NR } } END { if (!e && o && h) e = h; n = e ? e - 1 : NR; for (i = 1; i <= n; i++) print L[i] }' "$SPEC_FILE" | grep -v '^[-*+[:space:]]*Spec-hash:' | shasum -a 256 | cut -d' ' -f1)"
        fi
        # PRESENT IS NOT WORKING (redesign section 10, and the suite caught this
        # exact gap here). A hasher that exists and exits nonzero yields an empty
        # digest, and an empty digest compared against a recorded one is not
        # "no drift", it is no answer. Both no-tool and broken-tool report
        # UNVERIFIED; only a real digest is allowed to say anything else.
        if [[ -z "$ACTUAL" ]]; then
          MSG="$MSG

SPEC INTEGRITY: UNVERIFIED. A sha256 tool is installed but produced no digest on this machine, so the active spec's Spec-hash could not be checked and this session cannot tell you whether $SPEC_SHOWN changed after approval. That is not the same as no drift. Run sha256sum --version (or shasum -a 256 </dev/null) to see the failure."
        elif [[ "$ACTUAL" != "$RECORDED" ]]; then
          MSG="$MSG

SPEC DRIFT: the active spec $SPEC_SHOWN has CHANGED since it was approved. Its recorded Spec-hash does not match its current content above the Closing report. Stop and resolve this before building: either revert the edit, or route the change through Status REVISED with Planner sign-off and let /setlist:checkpoint rewrite the hash when it returns to ACTIVE. \
Building against text nobody approved is the failure this field exists to catch. (Edits to the Closing report itself are excluded from the hash and never trigger this.) This notice is a WARNING and nothing here verifies an approval: the approval attestation is verified at the git-hook layer, which is the only layer that can refuse, and this advisory does not read it."
        fi
      fi
    fi
  fi
fi

# THE SPEC BRANCHES OF THE REMOTE, FROM THE LAST FETCH, so a session sees
# the claim of a teammate before it starts the same spec. Such a claim is a spec/ branch pushed at the ACTIVE
# flip, and it shows in git branch -r once this clone has fetched. So the remote
# spec/ branches as the LAST FETCH left them, other than the branch of the active spec itself,
# are named on one line with the age of that fetch, and a session does not start a
# second copy of claimed work unseen. It reads local refs only and makes NO
# network call: the stamped hooks are offline, and the live reading is the
# board (/setlist:board). A report, never a refusal; nothing is said when no
# other spec branch is known.
if [[ -e "$PROJ/.git" || -L "$PROJ/.git" ]]; then
  RB_TRUNK="$(jq -r '.trunk // "main" | if . == "" then "main" else . end' "$PROJ/.claude/sdd.json" 2>/dev/null)"
  RB_REMOTE="$(git -C "$PROJ" config --get "branch.${RB_TRUNK:-main}.remote" 2>/dev/null)"
  [[ "$RB_REMOTE" == "." ]] && RB_REMOTE=""
  if [[ -z "$RB_REMOTE" ]] && git -C "$PROJ" remote 2>/dev/null | grep -qx origin; then RB_REMOTE=origin; fi
  if [[ -n "$RB_REMOTE" ]]; then
    # The names are read under the FULL name of the remote: a fixed
    # lstrip=3 kept a second segment of a remote called team/up, so every name read up/spec/...
    # and the branch of the active spec itself was never left out.
    if RB_LIST="$(git -C "$PROJ" for-each-ref --format='%(refname)' "refs/remotes/$RB_REMOTE/spec/" 2>/dev/null)"; then
      # Only the branch of the active spec ITSELF is left out, by its full name: another
      # claim of the same number under another slug is the collision to name.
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
        # A name shown other than as the remote spells it says so, as the spec-file and armed paths
        # do: the name is text the remote chose.
        RB_EDIT=""
        [[ "$RB_SAFE" == "$RB_B" ]] || RB_EDIT=" (characters outside a path set replaced with ?)"
        [[ "${#RB_SAFE}" -le 80 ]] || RB_EDIT="$RB_EDIT (cut at 80 characters)"
        RB_SHOWN="${RB_SHOWN:+$RB_SHOWN, }${RB_SAFE:0:80}$RB_EDIT"
      done <<< "$RB_LIST"
      if [[ "$RB_N" -gt 0 ]]; then
        # THE AGE IS THE FETCH THAT CARRIED THESE BRANCHES, because FETCH_HEAD itself
        # time reads "never fetched" in a fresh clone that lists them and in every linked worktree
        # (its FETCH_HEAD belongs to the repository), the age of any unrelated fetch, and a future time as
        # fresh. The age is the newer FETCH_HEAD of this worktree
        # and its repository that names a spec/ branch, else the newest reflog entry a fetch wrote
        # for a listed branch, else unknown; a time in the future is unknown.
        # THE LIST NEVER READS FRESHER THAN ANY BRANCH IT LISTS: a fetch of one spec
        # branch would make every listed branch read as old as that fetch. A
        # FETCH_HEAD counts only when it names EVERY listed branch of this remote; else the age is the
        # OLDEST of the newest reflog entries of the listed refs, and unknown when any listed ref has none. A
        # fetch that found a branch unchanged writes no reflog entry, so this errs older, the safe side.
        RB_AGE="of unknown age"; RB_T=""
        # A FETCH_HEAD line counts only when it names THIS remote: a
        # fetch of spec/ branches from a second remote made the stale list of this remote read fresh. git
        # writes the url with its credentials, trailing slashes and .git removed, so this compares that
        # spelling; a url that does not match falls to the reflog, never to fresh.
        RB_URL="$(git -C "$PROJ" config --get "remote.$RB_REMOTE.url" 2>/dev/null)" || RB_URL=""
        while [[ "$RB_URL" == */ ]]; do RB_URL="${RB_URL%/}"; done
        RB_URL="${RB_URL%.git}"
        if [[ "$RB_URL" =~ ^([A-Za-z][A-Za-z0-9+.-]*://)[^/@]*@(.*)$ ]]; then RB_URL="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
        elif [[ "$RB_URL" =~ ^[^/:@]+@([^/:]+:.*)$ ]]; then RB_URL="${BASH_REMATCH[1]}"; fi
        for RB_FH in "$(git -C "$PROJ" rev-parse --git-path FETCH_HEAD 2>/dev/null)" "$(git -C "$PROJ" rev-parse --git-common-dir 2>/dev/null)/FETCH_HEAD"; do
          # A drive path is absolute too: Git for Windows prints C:/... for both
          # reads in a linked worktree, and prefixing it with the project path named no file.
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

OTHER SPEC BRANCHES ON THE REMOTE, as the last fetch left them ($RB_AGE; this hook makes no network call): $RB_SHOWN. Each is a spec someone else may hold. Before you cut or flip a spec, run /setlist:board, which reads the remote live and names who holds each spec and what collides."
      fi
    else
      MSG="$MSG

OTHER SPEC BRANCHES ON THE REMOTE: not read (git branch -r failed in this clone); /setlist:board reads the remote live."
    fi
  fi
fi

[[ -n "$ARMED_LINE" ]] && MSG="$ARMED_LINE

$MSG"
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' \
  "$(printf '%s' "$MSG" | jq -Rs .)"
# fail-open-ok: not a gate; the re-grounding pointer above is the output.
exit 0
