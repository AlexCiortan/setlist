#!/usr/bin/env bash
# Setlist phase-1 mechanical stamp. Copies the templates/ tree into a new framework
# instance with placeholder substitution, per the contract in
# templates/STAMP-TREE.md. Deterministic, zero model tokens, re-runnable onto an
# empty directory. The invoking command writes the answers file from the
# interview; nothing here asks anything.
#
# Usage: stamp.sh <answers-file> <target-dir>
#
# Answers file: NAME=VALUE lines (blank lines and # comments ignored).
#   Required: project_name, stack, working_mode,
#             ui=yes|no, design_surface=yes|no, and the served models:
#             planning_model=<id or empty>, execution_model=<id or empty>
#             (the "served" lines of scripts/model-probe.sh), or,
#             in an older answers file, the legacy opusplan_verified=yes|no
#   Optional: src_role (default src), tests_role (default tests),
#             trunk=<the local branch this project merges onto> (absent,
#             the stamp reads origin/HEAD, then the branch HEAD names),
#             mode=new|retrofit (default new), and system_spec=<path or URL>
#             (the system spec of a system of repositories,
#             recorded in .claude/sdd.json as given; absent or empty writes
#             no key), and emdash_scan=yes|no (default no: the
#             em-dash scan, written to .claude/sdd.json as scans.emdash either way), and
#             user_email=<handle> (the driver handle the interview asked for, written as
#             identity.user_email; absent or empty writes no key)
#
# Substitution runs ONLY on templates named *.tmpl (suffix stripped at the
# destination). Everything else, notably templates/hooks/ and templates/git-hooks/,
# is copied byte-verbatim: the git-hook library builds its em-dash pattern from an
# escape sequence that must survive untouched.
#
# Collisions: in mode=new any existing destination file aborts the whole stamp
# before anything is written. In mode=retrofit existing files are skipped and
# reported (the repo already has a README; phase 2 merges by hand).
#
# Exit codes: 0 stamped (armed, or NOT-ARMED-no-repository, the ordinary
# /setlist:new state); 1 a refusal, nothing written; 4 stamped but the
# boundary was NOT armed because the target sits below its worktree top or is
# a linked worktree, so arming would be inert or displace the parent
# repository layer.

set -euo pipefail
# Answers are substituted LITERALLY: every placeholder is filled in one pass and a value is never read for
# placeholders of its own, so an answer that carries
# "{{STACK}}" is stamped with those bytes. bash 5.2 turns patsub_replacement on by default, and under it an
# unquoted & in the replacement of ${content//pat/$VAR} means the matched
# text, so "R&D Tracker" was stamped as "R{{PROJECT_NAME}}D Tracker". Off here,
# a no-op on bash 3.2 and 4.x, which have no such option.
shopt -u patsub_replacement 2>/dev/null || true # fail-open-ok: bash 3.2 and 4.x have no such option and refuse the name, which is the state this line wants anyway

die() { printf '%s\n' "stamp.sh: $*" >&2; exit 1; }

[[ $# -eq 2 ]] || die "usage: stamp.sh <answers-file> <target-dir>"
ANSWERS="$1"
TARGET="$2"

SCRIPT_DIR="$(cd "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TPL="$ROOT/templates"
[[ -d "$TPL" ]] || die "templates/ not found at the plugin root ($ROOT)"

# THE DELIVERY LIBRARY, loaded before the answers are read: the control
# test (ctl_bytes) lives there with the hook-layer ownership rule below. Loading writes nothing, and a
# library that did not load is a refusal, never a stamp without its guards.
[[ -f "$SCRIPT_DIR/setlist-delivery-lib.sh" ]] \
  || die "scripts/setlist-delivery-lib.sh is missing, so the hook-layer ownership rule cannot be loaded and a foreign core.hooksPath could be displaced silently. Refusing to stamp."
# shellcheck source=/dev/null
source "$SCRIPT_DIR/setlist-delivery-lib.sh"
declare -f ctl_bytes >/dev/null \
  || die "setlist-delivery-lib.sh loaded but ctl_bytes is not defined; refusing to stamp with the control-character test absent."
# The answers path and the target as printed: the path kind of the library,
# so a plain path prints as it stands and one carrying a control byte prints quoted with the byte replaced.
[[ -f "$ANSWERS" ]] || die "answers file not found: $(setlist_shown path "$ANSWERS")"
TARGET_SHOWN="$(setlist_shown path "$TARGET")"

# The bundled edition: the stable setlist.md at the plugin root (same rule as
# part.sh). The edition version lives inside the file, never in the filename.
# The edition is three files, read in this order: setlist.md
# (the core, Parts 1 to 6), setlist-operations.md (Parts 7 to 10 and Appendices
# A to D, so the spec template and the refusal index) and setlist-changelog.md (the Changelog). All
# three are copied into the instance; a missing one is fatal before any write.
# EDITION_FILE stays the opening file, the name templates substitute.
EDITION_FILE="setlist.md"
EDITION_FILES=(setlist.md setlist-operations.md setlist-changelog.md)
for __ef in "${EDITION_FILES[@]}"; do
  [[ -f "$ROOT/$__ef" ]] || die "$__ef not found at the plugin root ($ROOT); the edition is three files"
done

# The stamping plugin version, read live from the manifest of this tree and recorded
# in the instance sdd.json. Never a hardcoded string: a stamp that names the
# wrong version is worse than one that names none, because the refresh
# downgrade refusal trusts what it finds there. Undeterminable is fatal for the
# same reason.
PLUGIN_VERSION="$(bash "$SCRIPT_DIR/plugin-version.sh" "$ROOT")" \
  || die "cannot determine this plugin's version, so the instance would be stamped without one; see the message above"

# --- answers -----------------------------------------------------------------

get() { # get <key> [default]
  local line
  # fail-open-ok: an absent answer is legitimate; callers below decide
  # whether a missing value is fatal, and the required ones are validated.
  line="$(grep -E "^$1=" "$ANSWERS" | tail -n1 || true)"
  if [[ -n "$line" ]]; then printf '%s' "${line#*=}"; else printf '%s' "${2-}"; fi
}

PROJECT_NAME="$(get project_name)"
STACK="$(get stack)"
WORKING_MODE="$(get working_mode)"
UI="$(get ui)"
# THE SERVED MODEL PER PHASE. The bootstrap probe
# (scripts/model-probe.sh) reads the model each phase of opusplan served, and the
# answers carry those ids as planning_model and execution_model, recorded in
# .claude/sdd.json as "models", so the /setlist:validate re-probe can name a change
# against what was served at the stamp. An older answers file carries a yes or
# a no (opusplan_verified), which names no version; it is still read
# when neither new key is present, and the summary line says so.
PLANNING_MODEL="$(get planning_model)"
EXECUTION_MODEL="$(get execution_model)"
MODELS_LEGACY=0
if grep -qE '^(planning_model|execution_model)=' "$ANSWERS"; then
  MODEL_ID_RE='^[][A-Za-z0-9._:@/-]*$'
  for pair in "planning_model=$PLANNING_MODEL" "execution_model=$EXECUTION_MODEL"; do
    [[ "${pair#*=}" =~ $MODEL_ID_RE ]] \
      || die "answers: ${pair%%=*} is not a model id (letters, digits and . _ : @ / [ ] - only); write the id the probe printed, or leave it empty when the probe could not read that phase"
  done
  model_family() { case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in *opus*) printf opus ;; *sonnet*) printf sonnet ;; esac; }
  if [[ "$(model_family "$PLANNING_MODEL")" == "opus" && "$(model_family "$EXECUTION_MODEL")" == "sonnet" ]]; then
    OPUSPLAN="yes"
  else
    OPUSPLAN="no"
  fi
else
  OPUSPLAN="$(get opusplan_verified)"
  MODELS_LEGACY=1
fi
DESIGN_SURFACE="$(get design_surface)"
EMDASH_SCAN="$(get emdash_scan no)"
SRC_ROLE="$(get src_role src)"
TESTS_ROLE="$(get tests_role tests)"
MODE="$(get mode new)"
# THE SYSTEM SPEC. A system of repositories has one
# system spec (Part 4), and each repository bootstrap-plan step stamps with
# its path or URL, recorded in .claude/sdd.json as "system_spec" by --arg and
# read back with the other values. It is a record: no hook reads it, the stamp
# refuses nothing for it, and /setlist:validate reports whether it resolves.
# Absent or empty, no key is written and the file is what it was before.
SYSTEM_SPEC="$(get system_spec)"
# THE BRANCH THE PROJECT MERGES ONTO: answered by the retrofit and new skills in
# the upgrade skill order, validated below with the other trunk reads (rows S1 to S6 of
# scripts/trunk-table.md). Absent, the stamp reads the trunk from the repository.
TRUNK_ANSWER="$(get trunk)"
# THE DRIVER HANDLE, when the interview asked for one: written as identity.user_email by --arg, the
# handle the checkpoint writes into the Driver: line of each spec and the status record, both tracked.
# Absent or empty, nothing is written and the checkpoint reads the user.email git holds, as before.
USER_EMAIL="$(get user_email)"
STAMP_DATE="$(date +%F)"

[[ -n "$PROJECT_NAME" ]] || die "answers: project_name is required"
[[ -n "$STACK" ]] || die "answers: stack is required"
[[ -n "$WORKING_MODE" ]] || die "answers: working_mode is required"
for pair in "ui=$UI" "$([[ "$MODELS_LEGACY" -eq 1 ]] && printf 'opusplan_verified' || printf 'the probe answer')=$OPUSPLAN" "design_surface=$DESIGN_SURFACE" "emdash_scan=$EMDASH_SCAN"; do
  case "${pair#*=}" in
    yes|no) ;;
    *) die "answers: ${pair%%=*} must be yes or no (got '$(setlist_shown text "${pair#*=}")')" ;;
  esac
done
case "$MODE" in new|retrofit) ;; *) die "answers: mode must be new or retrofit" ;; esac
if [[ -n "$USER_EMAIL" ]]; then
  ! ctl_bytes "$USER_EMAIL" || die "answers: user_email carries a control character; write the handle as plain text, or leave the line out. Nothing has been written."
  [[ "${#USER_EMAIL}" -le 200 ]] || die "answers: user_email is longer than 200 characters; write one handle, or leave the line out. Nothing has been written."
fi

# THE ROLE ANSWERS ARE CLEAN RELATIVE PATHS, OR THE STAMP REFUSES BY NAME
#. A role is written into
# .claude/sdd.json, which every hook reads, and becomes a directory below the
# target. Unchecked, src_role=src","evil":"1 injected a key, src_role=src\app
# left the file unparseable, and tests_role=../../etc created a directory two
# levels ABOVE the target. Checked here, with the other answers, so a refusal
# precedes every probe and every write.
role_unclean() { # role_unclean <value> -> prints why it is not clean, or nothing
  local v="$1" seg segs
  [[ -n "$v" ]] || { printf 'it is empty'; return 0; }
  [[ "$v" != /* ]] || { printf 'it begins with /'; return 0; }
  # A ROLE IS NEVER AN OPTION: -rf reached dirname, which
  # read it as its own option and died on a usage error, the refusal unsaid.
  [[ "$v" != -* ]] || { printf 'it begins with -'; return 0; }
  case "$v" in *\"*|*\'*) printf 'it contains a quote'; return 0 ;; esac
  case "$v" in *\\*) printf 'it contains a backslash'; return 0 ;; esac
  ! ctl_bytes "$v" || { printf 'it contains a control character'; return 0; } # bytes, whatever the locale (spec 0237, part W)
  # A GLOB, A TRAILING SLASH AND A./ PREFIX: the hooks read this
  # value four ways, and these three spellings would make the readers disagree (a glob expanded against the working
  # directory in one layer and matched literally in another; "src/" and "./src"
  # matched nothing in the attestation trigger). The hooks refuse a glob at read
  # time now and normalise the other two, and this refuses them where the value
  # is written, so an instance never carries a spelling that means two things.
  case "$v" in *'*'*|*'?'*|*'['*) printf 'it carries a glob character (* ? [), and a role path is a directory, not a pattern'; return 0 ;; esac
  [[ "$v" != */ ]] || { printf 'it ends with /'; return 0; }
  [[ "$v" != ./* ]] || { printf 'it begins with ./'; return 0; }
  case "$v" in *//*) printf 'it has an empty path segment (//)'; return 0 ;; esac
  # NOT A VARIABLE, NOT PATHSPEC MAGIC, NOT A DIRECTORY THE STAMP OR GIT OWNS: the
  # value is read literally by every hook, so $HOME names a directory called $HOME, a leading : is the git
  # pathspec magic, and a role over .claude, .githooks, specs or .git would make the role boundary govern
  # the files of the framework itself.
  case "$v" in *'$'*) printf 'it contains a $, and a role path is read literally, never expanded'; return 0 ;; esac
  case "$v" in :*) printf 'it begins with :, which git reads as pathspec magic'; return 0 ;; esac
  # The first segment is compared in one case, because a checkout on a filesystem that folds case makes
  # .CLAUDE the .claude directory itself.
  case "$(setlist_name_canon "${v%%/*}")" in
    .claude|.githooks|specs|.git)
      if [[ "$(setlist_name_canon "${v%%/*}")" == "${v%%/*}" ]]; then printf 'it names %s, a directory the stamp or git owns' "${v%%/*}"
      else printf 'it names %s, which is %s in another case, a directory the stamp or git owns' "${v%%/*}" "$(setlist_name_canon "${v%%/*}")"; fi
      return 0 ;;
  esac
  IFS=/ read -r -a segs <<< "$v"
  for seg in "${segs[@]}"; do
    [[ "$seg" != ".." ]] || { printf 'it has a .. segment'; return 0; }
    # A. SEGMENT: app/. stamped, and the record it
    # wrote made unstamp refuse for good, since unstamp refuses an empty, . or .. segment. One grammar.
    [[ "$seg" != "." ]] || { printf 'it has a . segment'; return 0; }
  done
}
for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
  ROLE_WHY="$(role_unclean "${pair#*=}")"
  [[ -z "$ROLE_WHY" ]] || die "answers: ${pair%%=*} must be a clean relative path (non-empty, no .. \
segment, no leading /, no quote, no backslash, no control character); got $(LC_ALL=C; v="${pair#*=}"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"), and ${ROLE_WHY}. Nothing has been written."
done

# THE JQ LINE ENDING. A native jq on Windows ends every line in CRLF,
# and Git Bash drops a CR only at the very end of a command substitution, so
# every line of a jq list but the last kept one ("src\r") and each verdict read
# from a list failed open. jq -b (jq 1.7 and later) writes LF there. The probe
# reads a two-line list, so a jq that ends lines in CR is found on any platform;
# one that also refuses -b fails the output probe of this file and is refused by name.
case "$(printf '["x","y"]' | command jq -r '.[]' 2>/dev/null)" in *$'\r'*) jq() { command jq -b "$@"; } ;; esac
# jq, PROBED BY OUTPUT. .claude/sdd.json is built by jq below,
# every value entering by --arg, so a working jq is a precondition of a
# correct stamp; the git hooks this stamp delivers refuse every commit without
# one anyway (SLH-NO-JQ), so refusing here moves that moment to the one where
# it can be fixed. By output, the way the hooks probe it: a jq that exists and
# prints nothing is as absent as a missing one.
JQ_PROBE="$(jq -n 1 2>/dev/null || true)" # fail-open-ok: a jq that fails prints nothing, which fails the comparison below and refuses
[[ "$JQ_PROBE" == "1" ]] \
  || die "jq is missing or not working here (jq -n 1 did not print 1). The stamp builds .claude/sdd.json with jq, and the git hooks it delivers refuse every commit without it. Install jq and re-run. Nothing has been written."

# --- the file plan (mirrors templates/STAMP-TREE.md) ---------------------------

# Each entry: <source-relative-to-templates>TAB<dest-relative-to-target>
# .tmpl sources are templated; all others copy byte-verbatim.
PLAN=()
add() { PLAN+=("$1	$2"); }

add root/CLAUDE.md.tmpl        CLAUDE.md
# AGENTS.md BESIDE IT: a POINTER for any agent that reads
# AGENTS.md (pi, Codex, OpenCode; Claude Code where a project has no CLAUDE.md),
# never a second copy of the golden rules, which would drift the way the upgrade
# drift report exists to catch. Byte-verbatim: nothing in it is per-project.
add root/AGENTS.md             AGENTS.md
add root/README.md.tmpl        README.md
add root/ROADMAP.md.tmpl       ROADMAP.md
add root/DECISIONS.md.tmpl     DECISIONS.md
add root/gitignore             .gitignore
add root/env.example           .env.example
add specs/STATUS.md.tmpl       specs/STATUS.md
add claude/settings.json.tmpl  .claude/settings.json
add claude/sdd.json.tmpl       .claude/sdd.json
# The structured status record: stamped instances are
# structured FROM BIRTH, in both modes. Upgrades never receive this file (the
# BL-005 rule: mention the field, migrate NOTHING); an upgraded instance opts
# in through the human-confirmed checkpoint transcription, so the one path that
# creates the record unattended is a birth, where there is nothing to
# transcribe and therefore nothing to launder.
add claude/status.json         .claude/status.json
add claude/agents/qa-verifier.md .claude/agents/qa-verifier.md
add claude/agents/close-reviewer.md .claude/agents/close-reviewer.md
# THE SPEC READER: the pre-build reading at spec
# approval, a read-only agent on the delegated tier. Advisory: no gate reads it.
add claude/agents/spec-reader.md .claude/agents/spec-reader.md
# THE VERIFY SKILL: Claude Code asks for a skill named
# verify before a commit, so every instance carries one that runs gate_command
# and reports. It persuades; the git hooks refuse. Byte-verbatim, both modes.
add claude/skills/verify/SKILL.md .claude/skills/verify/SKILL.md
add hooks/scope-hook.sh        .claude/hooks/scope-hook.sh
add hooks/regrounding-hook.sh  .claude/hooks/regrounding-hook.sh
add hooks/stop-hook.sh         .claude/hooks/stop-hook.sh
add hooks/bypass-deny.sh       .claude/hooks/bypass-deny.sh
# The GIT hooks, into a TRACKED directory (.githooks/), not .git/hooks. The
# whole point of core.hooksPath is that .git/hooks is not cloned, so a hook that
# lives there protects exactly one working copy and a fresh clone is bare. A
# tracked directory is cloned, reviewed in diffs, and versioned with the code it
# governs. What is still per-clone is the CONFIG POINTING at it, which is the
# residual gap and is stated as such in the Known limitations of the edition rather
# than glossed.
add git-hooks/pre-commit           .githooks/pre-commit
add git-hooks/pre-merge-commit     .githooks/pre-merge-commit
add git-hooks/pre-push             .githooks/pre-push
add git-hooks/setlist-hook-lib.sh  .githooks/setlist-hook-lib.sh
# THE FORGE CHECK WIRING: the workflow
# that runs the stamped check as a required status check on every pull
# request. Stamped "always", byte-verbatim (ratification decision 6): a
# repository not on a forge carries one inert file, and an instance that is on
# one has the check from birth. It carries NO mechanism byte; the check it runs
# is .claude/hooks/forge-check.sh, delivered beside the audit below.
add root/.github/workflows/setlist-forge-check.yml  .github/workflows/setlist-forge-check.yml
# THE OWNERSHIP FILE: four protected paths under a
# phase-2 @OWNER slot. A required check whose bytes any pull request can edit
# protects nothing; with .githooks/, .claude/, specs/attest/ and .github/ owned
# (the fourth for the check workflow,
# this file and the issue form), the check, the config, the approvals and the
# wiring that runs the check are reviewed changes wherever the forge enforces
# the file, and the audit reads the same file for the T1 verdicts.
# A PROJECT OWNERSHIP FILE AT THE ROOT OR IN docs/ IS THE OWNERSHIP FILE:
# GitHub reads .github/CODEOWNERS, then CODEOWNERS, then docs/CODEOWNERS, and only the first,
# so a delivered .github/CODEOWNERS would replace the file of the project on the forge and in the audit with nothing
# said. Nothing is delivered then; the file found is named and the four lines to add are printed below.
CO_PROJECT=""
if [[ ! -e "$TARGET/.github/CODEOWNERS" && ! -L "$TARGET/.github/CODEOWNERS" ]]; then
  for __co in CODEOWNERS docs/CODEOWNERS; do if [[ -e "$TARGET/$__co" || -L "$TARGET/$__co" ]]; then CO_PROJECT="$__co"; break; fi; done
fi
[[ -z "$CO_PROJECT" ]] && add root/github/CODEOWNERS.tmpl  .github/CODEOWNERS
[[ "$MODE" == "new" ]] && add claude/skills/scaffold/SKILL.md.tmpl .claude/skills/scaffold/SKILL.md
[[ "$UI" == "yes" ]] && add claude/skills/browser-qa/SKILL.md .claude/skills/browser-qa/SKILL.md
[[ "$DESIGN_SURFACE" == "yes" ]] && add docs-design/INDEX.md docs/design/INDEX.md

for entry in "${PLAN[@]}"; do
  src="${entry%%	*}"
  [[ -f "$TPL/$src" ]] || die "template missing: templates/$src (STAMP-TREE.md and the tree disagree)"
done

# A ROLE IS NEVER A FILE THE STAMP WRITES, NOR BELOW ONE. role_unclean reads a role
# spelling, and the collision pre-flight reads the tree against the plan, never a role against the
# plan: tests_role=CLAUDE.md would pass both, every document and hook would be written, and the role
# mkdir would then die on "File exists" with no record written, against "1 a refusal, nothing
# written". Checked here, once the plan is known and before the first write.
# Compared in one case, because on a filesystem that folds case claude.md is CLAUDE.md; and a role that
# HOLDS a file the stamp writes is refused too, since the role boundary would then govern that file.
STAMP_DESTS=("${PLAN[@]#*	}" .claude/stamp-record.json specs/TEMPLATE.md "${EDITION_FILES[@]}" \
  .claude/hooks/trunk-audit.sh .claude/hooks/forge-check.sh steering/.gitkeep journal/.gitkeep)
STAMP_DESTS_C=()
while IFS= read -r __dc; do STAMP_DESTS_C+=("$__dc"); done < <(printf '%s\n' "${STAMP_DESTS[@]}" | LC_ALL=C tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
  ROLE_V="${pair#*=}"
  ROLE_C="$(setlist_name_canon "$ROLE_V")"
  __i=0
  for dest in "${STAMP_DESTS[@]}"; do
    __dc="${STAMP_DESTS_C[$__i]}"; __i=$((__i + 1))
    ROLE_REL=""
    if [[ "$ROLE_C" == "$__dc" ]]; then ROLE_REL="is"
    elif [[ "$ROLE_C" == "$__dc"/* ]]; then ROLE_REL="lies below"
    elif [[ "$__dc" == "$ROLE_C"/* ]]; then ROLE_REL="holds"
    fi
    if [[ -n "$ROLE_REL" ]]; then
      [[ "$ROLE_V" == "$dest" || "$ROLE_V" == "$dest"/* || "$dest" == "$ROLE_V"/* ]] || ROLE_REL="$ROLE_REL, in another case,"
      die "answers: ${pair%%=*} is $(LC_ALL=C; v="$ROLE_V"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"), which $ROLE_REL $dest, a file this stamp writes; a role path is \
a directory of your code, never a file the stamp writes, a path below one, nor a directory holding one. Answer with the directory your code (or your tests) lives in. Nothing has been written."
    fi
  done
done

# --- trunk detection -----------------------------------------------------------

# The trunk branch name is resolved from the target repo at stamp time and
# recorded in sdd.json; the scope and close hooks read it instead of assuming
# main. An answered trunk= is recorded when it names a local
# branch, or the branch an unborn HEAD names, and refused otherwise, before any
# write (S1 to S3). Unanswered, the order is origin/HEAD, the branch HEAD names,
# main (S4 to S6); a mode=new target that is not yet a git repo gets main, which
# matches the branch the /scaffold git init creates later. The summary names which.
TRUNK=""; TRUNK_FROM="default"
_head="$(git -C "$TARGET" symbolic-ref --quiet --short HEAD 2>/dev/null || true)" # fail-open-ok: a detached HEAD, or no repository, names no branch; an unborn HEAD names its own
if [[ -n "$TRUNK_ANSWER" ]]; then
  TA_SHOWN="$(LC_ALL=C; v="$TRUNK_ANSWER"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e")"
  # The control test reads bytes whatever the locale (ctl_bytes).
  TA_PLAIN=1; ! ctl_bytes "$TRUNK_ANSWER" || TA_PLAIN=0
  case "$TRUNK_ANSWER" in -*|refs/*|*[[:space:]]*) TA_PLAIN=0 ;; esac
  [[ "$TA_PLAIN" -eq 1 ]] || die "answers: trunk is $TA_SHOWN, which is not a plain branch name (no refs/ path, no leading -, no space or control character). Answer with the branch this project merges onto, as git branch lists it. Nothing has been written."
  git check-ref-format --branch "$TRUNK_ANSWER" >/dev/null 2>&1 \
    || die "answers: trunk is $TA_SHOWN, which git does not accept as a branch name. Answer with the branch this project merges onto, as git branch lists it. Nothing has been written."
  git -C "$TARGET" show-ref --verify --quiet "refs/heads/$TRUNK_ANSWER" 2>/dev/null || [[ "$_head" == "$TRUNK_ANSWER" ]] \
    || die "answers: trunk is $TA_SHOWN, which names no local branch in this repository. Answer with the branch this project merges onto (check it out or fetch it first), or leave the line out for the stamp to read origin/HEAD. Nothing has been written."
  TRUNK="$TRUNK_ANSWER"; TRUNK_FROM="answered"
  # THE BRANCH IS RECORDED AS GIT SPELLS IT: on a filesystem that folds case a loose ref answers
  # for trunk=Master where the branch is master, and once the refs are packed every trunk commit would be
  # refused. An answer that names no branch exactly but one branch in another case records that branch.
  # The listing is the full ref name with refs/heads/ stripped: beside a tag of the same name the
  # short name reads heads/master, and the case twin would be recorded instead.
  _ts="$(git -C "$TARGET" for-each-ref --format='%(refname)' refs/heads/ 2>/dev/null \
    | TS_ANSWER="$TRUNK_ANSWER" awk '{ sub(/^refs\/heads\//, ""); a = ENVIRON["TS_ANSWER"] } $0 == a { e = 1 } tolower($0) == tolower(a) { m[++n] = $0 } END { if (!e && n == 1) print m[1] }')" || _ts="" # fail-open-ok: an unread listing keeps the answer, which the check above found
  [[ -z "$_ts" ]] || { TRUNK="$_ts"; TRUNK_FROM="answered as $TA_SHOWN, recorded as the branch is spelled"; }
elif git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # fail-open-ok: no origin/HEAD is the normal case for a fresh repo; the branch HEAD names, then "main", follow.
  TRUNK="$(git -C "$TARGET" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##' || true)"
  if [[ -n "$TRUNK" ]]; then TRUNK_FROM="from origin/HEAD"
  # An UNBORN HEAD names its branch too (git init -b master reads master); only a detached HEAD names none.
  # Same swap as the gates: branch --show-current needs git 2.22.
  elif [[ -n "$_head" ]]; then TRUNK="$_head"; TRUNK_FROM="the branch HEAD names"
  fi
fi
[[ -n "$TRUNK" ]] || TRUNK="main"

# --- foreign hooks layer: refuse BEFORE the first write ------
#
# Without this guard, a retrofit onto a repository whose core.hooksPath points
# at husky would move that value to .githooks with no warning and no refusal,
# switching off the hook layer of the project itself, and what runs there is
# frequently itself a control (gitleaks, detect-secrets, commit-msg validation).
# refresh-instance.sh carries the same guard.
#
# ONE RULE, ONE DEFINITION. The ownership test lives in setlist-delivery-lib.sh
# and is sourced, not copied: a second copy would drift apart. Sourcing fails
# closed, because a guard that fails to load has not degraded, it has vanished.
#
# BEFORE ANY WRITE: a refusal that fired after the copy loop would print
# "Nothing has been changed" while it was false. This guard runs before the collision
# pre-flight mkdir, so a refused stamp leaves the target byte-untouched.
# The library itself is loaded near the top of this script, since the control
# test reads with it; it is checked here, where the rule it carries is first needed.
declare -f hooks_layer_is_ours >/dev/null \
  || die "setlist-delivery-lib.sh loaded but hooks_layer_is_ours is not defined; refusing to stamp with the displacement guard absent."
# THE ROLE PATHS OF A RETROFIT ARE READ FROM THE TREE, NEVER DEFAULTED. The
# answers default to src and tests, so creating the role directories in both modes
# would stamp an empty src/ and tests/ on a retrofit laid out otherwise, and every
# layer would judge role paths that hold none of the real code while the boundary
# read armed. In retrofit mode a role path must already exist in the
# target; the directories are created in new mode only, below. Checked here, after the delivery library
# loads, so the name prints through its slh_bound (nothing is written before this point).
if [[ "$MODE" == "retrofit" ]]; then
  for pair in "src_role=$SRC_ROLE" "tests_role=$TESTS_ROLE"; do
    [[ -e "$TARGET/${pair#*=}" ]] \
      || die "answers: ${pair%%=*} is $(slh_bound name "${pair#*=}"), which does not exist in this repository, and a retrofit governs the code the repository already has, so its role paths come from the tree, never from the default. \
The retrofit skill's inventory scan (git ls-files grouped by top-level directory) names the real ones: answer with the directory or file your code lives in, and where it lives in more than one, stamp with one and list the rest in .claude/sdd.json's \"roles\", which takes a list. A repository with no tests yet creates the directory its tests will live in first. Nothing has been written."
  done
fi
# shellcheck disable=SC2034  # read by hooks_layer_is_ours in the sourced library, which is the contract the header of that file states
GITHOOKS_SRC="$TPL/git-hooks"
# ONE ARMING DECISION, COMPUTED BEFORE THE FIRST WRITE AND NEVER RE-DERIVED.
# Testing is-inside-work-tree twice, once against $TARGET and once in the arming
# block after the mkdir, would let a mode=new target that did not exist yet fail
# the first test (guards skipped), be created by the mkdir INSIDE a monorepo, and pass
# the second: core.hooksPath would land in the monorepo config, the monorepo
# pre-commit would stop running, and .githooks would sit where git never looks. So the
# decision is made ONCE, here, probing the nearest EXISTING ancestor of the
# target, and the arming block reads the decision instead of re-testing.
#
#   ARM_DECISION=arm          the target is (or will be) its own worktree top
#   ARM_DECISION=skip-norepo  no repository here: stamp, say NOT ARMED loudly
#   ARM_DECISION=skip-subdir  inside a worktree but below its top: stamp the
#                             files, NEVER touch config, say NOT ARMED loudly
#                             with the reason (git resolves hooks at the top,
#                             so arming here is either inert or a displacement
#                             of the parent repository layer)
ARM_PROBE="$TARGET"
while [[ ! -d "$ARM_PROBE" && "$ARM_PROBE" != "/" && -n "$ARM_PROBE" ]]; do
  ARM_PROBE="$(dirname -- "$ARM_PROBE")"
done
BOUNDARY_UNSAFE="$(setlist_boundary_dir_unsafe "$TARGET" 2>/dev/null)"
[[ -z "$BOUNDARY_UNSAFE" ]] || die "refusing to stamp: $(printf '%s' "$BOUNDARY_UNSAFE" | tr '\n\r\t' '   ' | tr -d '\000-\037\177') Nothing has been written."
if git -C "$ARM_PROBE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TARGET_TOP="$(git -C "$ARM_PROBE" rev-parse --show-toplevel 2>/dev/null || true)" # fail-open-ok: an empty top mismatches below and the arm is skipped, never performed blind
  GIT_DIR_HERE="$(git -C "$ARM_PROBE" rev-parse --git-dir 2>/dev/null || true)"       # fail-open-ok: both empty compares equal; the top test still governs
  GIT_COMMON_HERE="$(git -C "$ARM_PROBE" rev-parse --git-common-dir 2>/dev/null || true)" # fail-open-ok: same
  # Compared as DIRECTORIES (-ef), never as strings, for the reason the refresh twin
  # test gives: a target typed in another case on a filesystem that
  # folds case is the same directory as the git top. A target that does not exist yet
  # cannot be the top.
  if [[ -z "$TARGET_TOP" ]] || ! [[ -d "$TARGET" && "$TARGET_TOP" -ef "$TARGET" ]]; then
    ARM_DECISION=skip-subdir
  elif [[ -n "$GIT_DIR_HERE" && -n "$GIT_COMMON_HERE" && "$GIT_DIR_HERE" != "$GIT_COMMON_HERE" ]]; then
    # A LINKED worktree shares its config with the main
    # worktree, so arming from here repoints the MAIN worktree hooks while
    # the guard, anchored at the linked top, sees nothing to displace. Its
    # own decision value, because the below-top message would tell a linked-worktree
    # operator to go to the top they are already at.
    ARM_DECISION=skip-linked
  else
    ARM_DECISION=arm
    CHAIN_MODE=0; CHAIN_VALUE=""; CHAIN_DIR=""; CHAIN_NAMES=""
    FOREIGN_HOOKSPATH="$(foreign_hookspath "$TARGET")"
    # core.hooksPath is REPOSITORY TEXT: git stores
    # whatever `git config` was given, a newline included, and a message that printed it whole
    # would let a value put a line of its own choosing on stderr. The value is printed through the
    # bound of the stamp itself (the path set, 80 characters), computed once here and used by
    # every message; the LOGIC keeps reading FOREIGN_HOOKSPATH. The stamp and the refresh carry the same
    # expression, and the suite pins the pair.
    FOREIGN_HOOKSPATH_SHOWN="$(LC_ALL=C; slh_bound name "$FOREIGN_HOOKSPATH")"
    if [[ -n "$FOREIGN_HOOKSPATH" && "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
      FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")" 2>/dev/null | tr '\n' ' ')"
      # The printed form beside it: read NUL-delimited, each name bounded.
      FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")" 2>/dev/null || true)" # fail-open-ok: display only
      # WHICH OF THE TWO SHAPES THIS IS. The ownership test decides by BYTES,
      # deliberately, so a CUSTOMISED Setlist hook and a foreign file under a
      # Setlist name are one thing to it, and refusing is right for both. The
      # reason differs: when git already runs the .githooks of Setlist itself and every
      # objected-to file carries a stamped hook name, the displacement story
      # (move the checks of another tool) answers a question nobody asked. The shape
      # test and the second reason are those of the refresh (scripts/refresh-instance.sh),
      # with two words of the stamp itself, and the suite holds them equal.
      SD2_OURS_EDITED=0
      if [[ "$FOREIGN_HOOKSPATH" == ".githooks" ]] \
         && slh_git_z "$TARGET" config -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == ".githooks" ]] \
         && [[ -n "${FOREIGN_HOOK_NAMES// /}" ]]; then
        SD2_OURS_EDITED=1
        for _fh in $FOREIGN_HOOK_NAMES; do
          case "$_fh" in
            pre-commit|pre-merge-commit|pre-push) ;;
            *) SD2_OURS_EDITED=0 ;;
          esac
        done
      fi
      if [[ "$SD2_OURS_EDITED" -eq 1 ]]; then
        die "refusing to arm: the hook layer git already runs from, $FOREIGN_HOOKSPATH_SHOWN, is Setlist's own directory, and these file(s) in it do not match any Setlist release byte for byte: $FOREIGN_HOOK_NAMES_SHOWN. \
That is what a customised stamped hook looks like (the edition's Part 8c calls it a fork to surface), and it is also what a foreign file under a Setlist name looks like: this check decides by BYTES, deliberately, and cannot tell the two apart. Stamping would replace them either way. Nothing has been written. \
If you edited them, re-run with SETLIST_ADOPT_HOOKSPATH=1 to take this plugin's versions (the previous file is kept as .setlist-backup), or move your changes into a hook of your own; if they are another tool's, move those checks out of .githooks/ first."
      fi
      # CHAIN RATHER THAN REFUSE, so another hook manager keeps running,
      # the refresh rule through the shared helpers: a layer this stamp can see is
      # chained (recorded as "hooks_chain" in .claude/sdd.json, pass-throughs under the
      # other hook names it carries); a layer it cannot see still refuses.
      # The arming target is asked first (the refresh says why): a
      # .githooks holding a file that is not from Setlist is not chained, and the refusal
      # below names it.
      CHAIN_DIR="$(setlist_refusal_dir "$TARGET" "$FOREIGN_HOOKSPATH")"
      if [[ -n "$(setlist_arming_target_foreign "$TARGET")" ]]; then
        FOREIGN_HOOKSPATH_SHOWN='".githooks"'
        FOREIGN_HOOK_NAMES="$(hooks_layer_foreign_entries "$(setlist_refusal_dir "$TARGET" .githooks)" 2>/dev/null | tr '\n' ' ')" # fail-open-ok: an empty list prints "unresolvable" in the refusal, which still refuses
        FOREIGN_HOOK_NAMES_SHOWN="$(setlist_foreign_names_shown "$(setlist_refusal_dir "$TARGET" .githooks)" 2>/dev/null || true)" # fail-open-ok: display only
        CHAIN_DIR=""
      fi
      if [[ -n "$CHAIN_DIR" ]] && setlist_chainable "$TARGET" "$CHAIN_DIR"; then
        CHAIN_MODE=1
        CHAIN_VALUE="$(setlist_chain_value "$TARGET")"
        CHAIN_NAMES="$(setlist_chain_passthrough_names "$CHAIN_DIR" | tr '\n' ' ')"
      else
        # The list as the refusal printed it, a blank after the last name, or unresolvable when there is none.
        FOREIGN_HOOK_NAMES_DIE="unresolvable"; [[ -z "$FOREIGN_HOOK_NAMES" ]] || FOREIGN_HOOK_NAMES_DIE="$FOREIGN_HOOK_NAMES_SHOWN "
        die "refusing to arm: a hook layer that is not Setlist's already runs from, or would be switched on at, $FOREIGN_HOOKSPATH_SHOWN (foreign: $FOREIGN_HOOK_NAMES_DIE), and git runs one layer: arming Setlist (core.hooksPath=.githooks) would switch it off, silently taking whatever runs from $FOREIGN_HOOKSPATH_SHOWN with it (gitleaks, detect-secrets and commit-msg validation are \
commonly wired this way, and pre-commit and lefthook wire into .git/hooks with hooksPath unset). Nothing has been written. Move those checks into .githooks/, or re-run with SETLIST_ADOPT_HOOKSPATH=1 to displace $FOREIGN_HOOKSPATH_SHOWN on purpose."
      fi
    fi
  fi
else
  ARM_DECISION=skip-norepo
fi
# THE SET OR NOTHING WHERE NOTHING IS ARMED: below the top and in a linked
# worktree the six arrive as at the top, the settings never; a .githooks/ there holding a hook under a
# delivered name that is not from Setlist (a live per-worktree layer) gets none of
# them, named, unless SETLIST_ADOPT_HOOKSPATH=1.
SET_FOREIGN=""
if [[ "$ARM_DECISION" == skip-subdir || "$ARM_DECISION" == skip-linked ]] && [[ "${SETLIST_ADOPT_HOOKSPATH:-0}" != "1" ]]; then
  SET_FOREIGN="$(hooks_layer_foreign_entries "$TARGET/.githooks" 2>/dev/null | grep -xE 'pre-commit|pre-merge-commit|pre-push|\(directory unreadable\)' | tr '\n' ' ' || true)" # fail-open-ok: grep finds no foreign hook name, the ordinary case, and the set is delivered
fi

# --- the record scripts/unstamp.sh reads ----------------------------
#
# The stamp writes .claude/stamp-record.json as its last write: every path it
# wrote with its git blob id, the directories it created, and the backups it
# kept. Without it the files of a retrofit itself cannot be told from those of the stamp (the
# skip rule below leaves them), and a templated file can never be read as
# unchanged. The directories are probed HERE, before the first write, because
# a directory the stamp creates cannot be told from one that was there after.
REC_PATH=".claude/stamp-record.json"
REC_DIR_CANDS=""
rec_add_dirs() { # rec_add_dirs <relative dir>: it and its ancestors below the target
  local d="$1"
  while [[ -n "$d" && "$d" != "." && "$d" != "/" ]]; do
    REC_DIR_CANDS="$REC_DIR_CANDS$d"$'\n'
    d="$(dirname -- "$d")"
  done
}
for entry in "${PLAN[@]}"; do rec_add_dirs "$(dirname -- "${entry#*	}")"; done
rec_add_dirs specs; rec_add_dirs .claude/hooks; rec_add_dirs steering; rec_add_dirs journal
if [[ "$MODE" == "new" ]]; then rec_add_dirs "$SRC_ROLE"; rec_add_dirs "$TESTS_ROLE"; fi
STAMP_NEW_DIRS=""
while IFS= read -r __d; do
  [[ -n "$__d" ]] || continue
  [[ -e "$TARGET/$__d" || -L "$TARGET/$__d" ]] || STAMP_NEW_DIRS="$STAMP_NEW_DIRS$__d"$'\n'
done < <(printf '%s' "$REC_DIR_CANDS" | LC_ALL=C sort -u)
WRITTEN=()

# --- spelling pre-flight -------------------------------------------------------

# EVERY DIRECTORY THE STAMP WRITES INTO IS SPELLED ON DISK AS THE HOOKS READ IT. On a filesystem that
# folds case, a tracked Specs/ answers for specs/, so specs/STATUS.md would land in Specs/ and git would
# record it as Specs/STATUS.md, where every hook reads specs/ case-exactly: the instance would read armed
# while its spec checks read nothing. Each directory of each path written is read against the entries
# of its parent directory before the first write.
SPELL_DIRS=()
for __sd in "${STAMP_DESTS[@]}"; do
  [[ "$__sd" == */* ]] && SPELL_DIRS+=("${__sd%/*}")
done
if [[ -d "$TARGET" ]]; then
  while IFS= read -r __sd; do
    SPELL_HIT="$(setlist_spelled_otherwise "$TARGET" "$__sd")"
    [[ -n "$SPELL_HIT" ]] || continue
    SPELL_WANT="$(setlist_shown path "${SPELL_HIT%|*}")"
    SPELL_DISK="${SPELL_HIT%|*}"; SPELL_DISK="${SPELL_DISK%/*}"; [[ "$SPELL_DISK" == "${SPELL_HIT%|*}" ]] && SPELL_DISK="" || SPELL_DISK="$SPELL_DISK/"
    SPELL_DISK="$(setlist_shown path "$SPELL_DISK${SPELL_HIT#*|}")"
    die "refusing to stamp: this repository has $SPELL_DISK, and on this filesystem $SPELL_WANT is the same directory, so what the stamp writes there would be recorded as $SPELL_DISK, where no Setlist hook reads it, and the instance would read armed while its spec checks read nothing. \
If $SPELL_DISK is this project's $SPELL_WANT, rename it in two steps (a rename that changes only the case needs two here): git mv $SPELL_DISK $SPELL_WANT.tmp && git mv $SPELL_WANT.tmp $SPELL_WANT. If it is something else, rename it to a name of your own (git mv $SPELL_DISK <name>) and re-run. Nothing has been written."
  done < <(printf '%s\n' "${SPELL_DIRS[@]}" | LC_ALL=C sort -u)
fi

# --- write pre-flight ----------------------------------------------------------

# THE STAMP CAN WRITE WHAT IT IS ABOUT TO WRITE, OR WRITES NOTHING. A write refused part way, by a
# sandbox, a read-only mount or a mode bit, left eight files, no record and nothing armed: an instance
# unstamp cannot read and a re-run refuses. So the last check before the first write creates and removes
# one probe file where the first protected write lands (.claude/settings.json when it is written, and
# .claude/hooks/), and, where the stamp will arm, writes, reads back and removes one entry of the git
# config of this clone. Every directory the probe makes is removed again by its exact name, and only when empty.
WP_BASE="$ARM_PROBE"; WP_REL="${TARGET#"$ARM_PROBE"}"; WP_REL="${WP_REL#/}"; WP_REL="${WP_REL:+$WP_REL/}"
WP_HIT=""
if [[ -e "$TARGET/.claude/settings.json" || -L "$TARGET/.claude/settings.json" ]]; then :
else WP_HIT="$(setlist_write_probe "$WP_BASE" "${WP_REL}.claude" settings.json)"; fi
[[ -n "$WP_HIT" ]] || WP_HIT="$(setlist_write_probe "$WP_BASE" "${WP_REL}.claude/hooks" ".setlist-write-probe.$$")"
WP_WHAT=""
if [[ -n "$WP_HIT" ]]; then WP_WHAT="$(setlist_shown path "${WP_HIT%%|*}") (${WP_HIT#*|})"
elif [[ "$ARM_DECISION" == arm ]]; then
  WP_ERR="$(setlist_config_probe "$TARGET")"
  [[ -z "$WP_ERR" ]] || WP_WHAT="this clone's git config, .git/config ($(setlist_shown text "$WP_ERR"))"
fi
[[ -z "$WP_WHAT" ]] || die "cannot write $WP_WHAT here; nothing has been written. Claude Code's Bash sandbox is documented to protect the .claude/ settings and hooks and .git/config; if this session runs under it, run the stamp from a terminal, or approve the unsandboxed retry when Claude Code asks."

# --- collision pre-flight ------------------------------------------------------

mkdir -p "$TARGET"
COLLISIONS=()
for entry in "${PLAN[@]}"; do
  dest="${entry#*	}"
  [[ -e "$TARGET/$dest" ]] && COLLISIONS+=("$dest")
done
[[ -e "$TARGET/$REC_PATH" || -L "$TARGET/$REC_PATH" ]] && COLLISIONS+=("$REC_PATH")
[[ -e "$TARGET/specs/TEMPLATE.md" ]] && COLLISIONS+=("specs/TEMPLATE.md")
for __ef in "${EDITION_FILES[@]}"; do
  [[ -e "$TARGET/$__ef" ]] && COLLISIONS+=("$__ef")
done

if [[ "$MODE" == "new" && ${#COLLISIONS[@]} -gt 0 ]]; then
  printf 'stamp.sh: refusing to overwrite existing files (mode=new stamps onto an empty directory):\n' >&2
  printf '  %s\n' "${COLLISIONS[@]}" >&2
  exit 1
fi

skip() { # skip <dest> -> 0 if this dest collided in retrofit mode
  local d
  for d in ${COLLISIONS[@]+"${COLLISIONS[@]}"}; do
    [[ "$d" == "$1" ]] && return 0
  done
  return 1
}

# NO WRITE GOES THROUGH A LINK. The
# collision rule above is `-e`, and `-e` is FALSE for a dangling symlink: a
# dangling link at any planned destination is not a collision in either mode,
# so cp and the stamp_tmpl redirect would resolve it and create our file at whatever
# path the link names, possibly outside the target entirely. Every
# destination this stamp will actually write is checked BEFORE the first write,
# through the same rule refresh-instance.sh uses. Destinations the retrofit
# skip rule keeps are exempt because they are not written; .githooks/* is
# exempt because the boundary branch below carries its own
# discipline (backup, link removal with a note) and its job is to deliver.
DEST_UNSAFE_LIST=()
for entry in "${PLAN[@]}"; do
  dest="${entry#*	}"
  case "$dest" in .githooks/*) continue ;; esac
  skip "$dest" && continue
  DEST_REASON="$(setlist_deliver_dest_unsafe "$TARGET" "$dest" 2>/dev/null)"
  [[ -z "$DEST_REASON" ]] || DEST_UNSAFE_LIST+=("$DEST_REASON")
done
for dest in "specs/TEMPLATE.md" "${EDITION_FILES[@]}" "$REC_PATH"; do
  skip "$dest" && continue
  DEST_REASON="$(setlist_deliver_dest_unsafe "$TARGET" "$dest" 2>/dev/null)"
  [[ -z "$DEST_REASON" ]] || DEST_UNSAFE_LIST+=("$DEST_REASON")
done
# The tracked hook set is delivered whatever the skip rule says, so its destinations are always
# checked: a live symlink at the audit destination is a collision by -e and would otherwise be exempted.
[[ -n "$SET_FOREIGN" ]] || DEST_REASON="$(setlist_hook_set_unsafe "$TARGET")"
[[ -n "$SET_FOREIGN" || -z "$DEST_REASON" ]] || DEST_UNSAFE_LIST+=("$DEST_REASON")
if [[ ${#DEST_UNSAFE_LIST[@]} -gt 0 ]]; then
  printf 'stamp.sh: refusing to stamp, nothing has been written:\n' >&2
  for __u in "${DEST_UNSAFE_LIST[@]}"; do printf '  %s\n' "$(printf '%s' "$__u" | tr '\n\r\t' '   ' | tr -d '\000-\037\177')" >&2; done
  exit 1
fi

# THE FILE THIS RETROFIT SHADOWS, SAID BEFORE THE FIRST WRITE.
# Claude Code reads AGENTS.md where a project has no CLAUDE.md, and CLAUDE.md
# where both exist, so writing CLAUDE.md into a repository that governs its agents
# through AGENTS.md alone silently demotes the instructions of the project itself. The
# stamp cannot merge them (phase 2 does, by hand); it says so, and the retrofit
# skip rule leaves AGENTS.md byte-unchanged. With a CLAUDE.md already present the
# stamp shadows nothing new, and says nothing.
if [[ "$MODE" == "retrofit" && -e "$TARGET/AGENTS.md" && ! -e "$TARGET/CLAUDE.md" ]]; then
  printf 'stamp.sh: NOTICE: this repository carries AGENTS.md and no CLAUDE.md. The retrofit writes CLAUDE.md, and Claude Code reads CLAUDE.md where both exist, so your AGENTS.md will be shadowed: it stops being what Claude Code loads (agents that read only AGENTS.md still read it). AGENTS.md is left byte-unchanged (skipped below); merge what it says into CLAUDE.md in phase 2.\n'
fi

# --- stamping ------------------------------------------------------------------

stamp_tmpl() { # stamp_tmpl <abs-src> <abs-dest>
  local content
  content="$(<"$1")"
  # Conditional lines first: keep (marker stripped) or drop whole lines.
  if [[ "$OPUSPLAN" == "yes" ]]; then
    content="$(printf '%s\n' "$content" | sed 's/^{{IF:OPUSPLAN}}//')"
  else
    # fail-open-ok: grep exits 1 when every line is filtered out, which is a
    # legitimate result here (a template that is entirely conditional).
    content="$(printf '%s\n' "$content" | grep -v '^{{IF:OPUSPLAN}}' || true)"
  fi
  # The em-dash switch picks one of two golden-rule lines; the other is dropped whole.
  local em_keep=EMDASH em_drop=NOEMDASH
  [[ "$EMDASH_SCAN" == yes ]] || { em_keep=NOEMDASH; em_drop=EMDASH; }
  # fail-open-ok: grep exits 1 when every line is filtered out, a legitimate result for a template
  content="$(printf '%s\n' "$content" | grep -v "^{{IF:$em_drop}}" | sed "s/^{{IF:$em_keep}}//" || true)"
  # Placeholders, ONE PASS, a value never rescanned. The
  # nine placeholders were replaced one after another with ${content//pat/$VAR}, so a value that
  # itself carried a later placeholder was expanded again: project_name "Evil {{STACK}} end" was
  # stamped "Evil node end". The scan takes the text before the next "{{" into the output, then either
  # the value of one placeholder or the two characters "{{" themselves, and never reads the output again.
  # Parameter expansion only: no regex, no external process, the same on bash 3.2, 5 and Git Bash.
  local out="" rest="$content" head
  while [[ "$rest" == *'{{'* ]]; do
    head="${rest%%'{{'*}"
    out="$out$head"
    rest="${rest#"$head"}"
    case "$rest" in
      '{{PROJECT_NAME}}'*)   out="$out$PROJECT_NAME";   rest="${rest#'{{PROJECT_NAME}}'}" ;;
      '{{STACK}}'*)          out="$out$STACK";          rest="${rest#'{{STACK}}'}" ;;
      '{{WORKING_MODE}}'*)   out="$out$WORKING_MODE";   rest="${rest#'{{WORKING_MODE}}'}" ;;
      '{{SRC_ROLE}}'*)       out="$out$SRC_ROLE";       rest="${rest#'{{SRC_ROLE}}'}" ;;
      '{{TESTS_ROLE}}'*)     out="$out$TESTS_ROLE";     rest="${rest#'{{TESTS_ROLE}}'}" ;;
      '{{TRUNK}}'*)          out="$out$TRUNK";          rest="${rest#'{{TRUNK}}'}" ;;
      '{{STAMP_DATE}}'*)     out="$out$STAMP_DATE";     rest="${rest#'{{STAMP_DATE}}'}" ;;
      '{{EDITION_FILE}}'*)   out="$out$EDITION_FILE";   rest="${rest#'{{EDITION_FILE}}'}" ;;
      '{{PLUGIN_VERSION}}'*) out="$out$PLUGIN_VERSION"; rest="${rest#'{{PLUGIN_VERSION}}'}" ;;
      *)                     out="$out{{";              rest="${rest#'{{'}" ;;
    esac
  done
  content="$out$rest"
  printf '%s\n' "$content" > "$2"
}

#.claude/sdd.json IS BUILT, NOT SUBSTITUTED. The template parses as JSON as it stands, each placeholder
# being a JSON string, so jq reads it and sets the four values that land in the
# file, each by --arg: a value is data to jq and can never become syntax. The
# template stays the one copy of the file shape (jq -n would be a second).
# Then read back, as the refresh reads back its own jq write: a jq that exits
# 0 with other bytes refuses too. The plugin version is left out here and written only once the hook
# set is delivered and every one of the six carries the bytes of this plugin (below the chain record).
stamp_sdd_json() { # stamp_sdd_json <abs-src> <abs-dest>
  local field want got
  jq --arg src "$SRC_ROLE" --arg tests "$TESTS_ROLE" --arg trunk "$TRUNK" \
    --arg pm "$PLANNING_MODEL" --arg em "$EXECUTION_MODEL" --arg ss "$SYSTEM_SPEC" --arg ed "$EMDASH_SCAN" --arg ue "$USER_EMAIL" \
    '.roles.src = $src | .roles.tests = $tests | .trunk = $trunk | del(.plugin.version) | .scans = {emdash: ($ed == "yes")}
     | ({planning: $pm, execution: $em} | with_entries(select(.value != ""))) as $m
     | if ($m | length) > 0 then .models = $m else . end
     | if $ss != "" then .system_spec = $ss else . end
     | if $ue != "" then .identity = ((.identity // {}) + {user_email: $ue}) else . end' \
    "$1" > "$2" \
    || die "could not build .claude/sdd.json from templates/claude/sdd.json.tmpl with jq; the files listed above this line may already be stamped, and this instance has no usable config."
  for field in roles.src roles.tests trunk plugin.version scans.emdash $([[ -n "$SYSTEM_SPEC" ]] && printf 'system_spec') $([[ -n "$USER_EMAIL" ]] && printf 'identity.user_email'); do
    case "$field" in
      roles.src) want="$SRC_ROLE" ;;
      roles.tests) want="$TESTS_ROLE" ;;
      trunk) want="$TRUNK" ;;
      plugin.version) want="null" ;;
      scans.emdash) want="$([[ "$EMDASH_SCAN" == yes ]] && printf true || printf false)" ;;
      system_spec) want="$SYSTEM_SPEC" ;;
      identity.user_email) want="$USER_EMAIL" ;;
    esac
    got="$(jq -r ".$field" "$2" 2>/dev/null || true)" # fail-open-ok: an unreadable file reads empty and differs, which refuses below
    [[ "$got" == "$want" ]] \
      || die ".claude/sdd.json was written but does not read back: .$field is $(LC_ALL=C; slh_bound name "$got"), the stamp wrote $(LC_ALL=C; slh_bound name "$want"). Every hook reads this file; do not use this instance until it is re-stamped."
  done
}

STAMPED=0
SKIPPED=()
for entry in "${PLAN[@]}"; do
  src="${entry%%	*}"
  dest="${entry#*	}"
  # THE BOUNDARY FILES ARE NEVER SILENTLY KEPT: the retrofit skip rule is right
  # for READMEs and wrong for .githooks/, so the four are delivered after this loop with the audit and
  # the forge check, by the one function of the delivery library, which replaces a differing
  # file with a named backup exactly as the refresh does.
  case "$dest" in
    .githooks/*)
      [[ -z "$SET_FOREIGN" ]] || SKIPPED+=("$dest (not delivered, as the note on the hook set says)")
      continue
      ;;
    *)
      if skip "$dest"; then SKIPPED+=("$dest"); continue; fi
      ;;
  esac
  mkdir -p "$TARGET/$(dirname -- "$dest")"
  if [[ "$dest" == ".claude/sdd.json" ]]; then
    stamp_sdd_json "$TPL/$src" "$TARGET/$dest"
  elif [[ "$src" == *.tmpl ]]; then
    stamp_tmpl "$TPL/$src" "$TARGET/$dest"
  else
    cp "$TPL/$src" "$TARGET/$dest"
  fi
  WRITTEN+=("$dest")
  STAMPED=$((STAMPED + 1))
done
# fail-open-ok: cosmetic, as in refresh-instance.sh; the hooks run via bash.
chmod +x "$TARGET/.claude/hooks/"*.sh 2>/dev/null || true
# NOT cosmetic: git refuses to run a hook that is not executable, and it does so
# SILENTLY. A non-executable pre-merge-commit is a boundary that reports nothing
# and stops nothing, which is the fail-open shape this whole mechanism exists to
# remove, so this one is checked rather than shrugged off.
# THE SET: the four in .githooks/ with the audit and the forge check, all six, through the
# one function of the delivery library, wherever the stamp writes, or none, named in the summary family
# the refresh prints. A file belongs to the stamp for the record when it was absent or replaced (backed up).
if [[ -n "$SET_FOREIGN" ]]; then
  printf 'stamp.sh: NONE of the hook set (the three git hooks, the library, the trunk audit and the forge check) is delivered here: .githooks/ holds %s under a delivered hook name, which is not this plugin'"'"'s (a customised hook, or another tool'"'"'s);' "${SET_FOREIGN% }"
  printf ' SETLIST_ADOPT_HOOKSPATH=1 delivers them, the previous files kept as .setlist-backup. The stamped workflow calls .claude/hooks/forge-check.sh, which is not here.\n'
else
  setlist_hook_set_state "$ROOT" "$TARGET"
  setlist_deliver_hook_set "$ROOT" "$TARGET" stamp.sh \
    || die "the tracked hook set was not delivered (named above); the files listed before it may already be stamped."
  for __e in "${SETLIST_STATE[@]}"; do
    if [[ "${__e%% *}" != same || "${__e#* }" == .githooks/* ]]; then WRITTEN+=("${__e#* }"); fi
  done
fi
if [[ -d "$TARGET/.githooks" && "${ARM_DECISION:-}" != "skip-subdir" && "${ARM_DECISION:-}" != "skip-linked" ]]; then
  # The chain: the pass-through under each other hook name the
  # displaced layer carries, and the layer location recorded in .claude/sdd.json.
  if [[ "${CHAIN_MODE:-0}" -eq 1 ]]; then
    for h in $CHAIN_NAMES; do
      if [[ -e "$TARGET/.githooks/$h" || -L "$TARGET/.githooks/$h" ]]; then
        cmp -s "$GITHOOKS_SRC/setlist-chain-passthrough" "$TARGET/.githooks/$h" \
          || printf 'stamp.sh: .githooks/%s already exists and is not the chain pass-through; it was left as is, so the chained layer%ss %s hook runs only if that file runs it.\n' "$h" "'" "$h"
        continue
      fi
      cp "$GITHOOKS_SRC/setlist-chain-passthrough" "$TARGET/.githooks/$h" \
        || die "could not write the chain pass-through .githooks/$h; the chained layer's $h hook would stop running in silence."
      chmod +x "$TARGET/.githooks/$h" 2>/dev/null || true # fail-open-ok: the test on the next line dies unless the file is executable
      [[ -x "$TARGET/.githooks/$h" ]] || die ".githooks/$h (the chain pass-through) is not executable; git would skip it silently"
      WRITTEN+=(".githooks/$h")
    done
    CHAIN_TMP="$TARGET/.claude/sdd.json.stamp.$$"
    { jq --arg hc "$CHAIN_VALUE" '.hooks_chain = $hc' "$TARGET/.claude/sdd.json" > "$CHAIN_TMP" \
      && jq -e --arg hc "$CHAIN_VALUE" '.hooks_chain == $hc' "$CHAIN_TMP" >/dev/null 2>&1 \
      && mv "$CHAIN_TMP" "$TARGET/.claude/sdd.json"; } \
      || { rm -f "$CHAIN_TMP"; die "could not record \"hooks_chain\" in .claude/sdd.json, so the hook layer this stamp chains would stop running; the boundary is not armed. Nothing further was changed."; }
    printf 'stamp.sh: CHAINED the hook layer that ran from %s (foreign: %s): recorded as "hooks_chain" in .claude/sdd.json; each Setlist git hook runs its hook of the same name after its own verdict%s.\n' "$FOREIGN_HOOKSPATH_SHOWN" "$FOREIGN_HOOK_NAMES_SHOWN" "${CHAIN_NAMES:+ (pass-throughs written for: ${CHAIN_NAMES% })}"
  fi
  fi

# THE VERSION IS RECORDED ONLY OVER THE SIX OF THIS PLUGIN, read at the target after the delivery through
# the reader the refresh uses, so a recorded version never claims a hook set this stamp withheld or
# failed to deliver. Otherwise .claude/sdd.json records none, and the line below names the files.
V_NOT=""; V_RECORDED=0
if ! skip ".claude/sdd.json"; then
  V_NOT="$(setlist_hook_set_not_this "$ROOT" "$TARGET")"
  if [[ -z "$V_NOT" ]]; then
    V_TMP="$TARGET/.claude/sdd.json.stamp.$$"
    { jq --arg v "$PLUGIN_VERSION" '.plugin = ((.plugin // {}) + {version: $v})' "$TARGET/.claude/sdd.json" > "$V_TMP" \
      && jq -e --arg v "$PLUGIN_VERSION" '.plugin.version == $v' "$V_TMP" >/dev/null 2>&1 \
      && mv "$V_TMP" "$TARGET/.claude/sdd.json"; } \
      || { rm -f "$V_TMP"; die "could not record plugin.version in .claude/sdd.json after the hook set was delivered; the files above are stamped, and this instance records no version until a refresh records it."; }
    V_RECORDED=1
  else
    __ls="${LC_ALL+1}" __lv="${LC_ALL-}"; LC_ALL=C
    slh_line ".claude/sdd.json records no plugin version: %N, not this plugin's bytes here, and an instance records only a version whose hooks, library, audit and forge check it carries. Deliver them (the refresh does, and records the version), then commit." "$V_NOT"
    if [[ -n "$__ls" ]]; then LC_ALL="$__lv"; else unset LC_ALL; fi
    printf 'stamp.sh: NOTICE: %s\n' "$SLH_LINE"
  fi
fi

# Point git at the tracked hooks directory, and stop fast-forward merges.
#
# BOTH settings, and the second is not a style preference:
# a fast-forward merge fires NO git hook whatsoever, so `git merge spec/0001-x`
# walks unreviewed work onto the trunk past an otherwise airtight boundary. With
# merge.ff=false every merge creates a merge commit, which is what fires
# pre-merge-commit. The protocol of the framework itself already merges spec branches
# with --no-ff, so this makes the config agree with the practice.
#
# These are per-clone settings written to .git/config, which is NOT cloned. That
# is the residual hole core.hooksPath narrows rather than closes, and the
# Known limitations of the edition say so in those words.
# ARM, OR SAY SO. NEVER SKIP IN SILENCE.
#
# /setlist:new runs in an EMPTY directory, so a target that is not yet a work tree
# is the ordinary case, not the edge one. Skipping the two settings there in
# silence would ship every new project with .githooks/ present, core.hooksPath
# unset, and therefore NO enforcement at all, while the README says /scaffold
# arms the hooks.
#
# A delivery that could not deliver has not delivered, which is the same rule
# refresh-instance.sh already follows. When the repository exists the settings
# are written and read back; when it does not, the operator is told exactly what
# is not armed and what to run, because /scaffold creates the repository later
# and arming it there is the supported path.
if [[ ! -d "$TARGET/.githooks" && "${ARM_DECISION:-}" != "skip-subdir" && "${ARM_DECISION:-}" != "skip-linked" ]]; then
  printf 'stamp.sh: no .githooks/ was stamped, so there is no git-hook boundary to arm.\n' >&2
  exit 1
fi
if [[ "$ARM_DECISION" == "skip-linked" ]]; then
  GH_ARMED=0
  printf '\nstamp.sh: git-hook boundary NOT ARMED. %s is a LINKED worktree: core.hooksPath\n' "$TARGET_SHOWN" >&2
  printf 'lives in the config SHARED with the main worktree, so arming from here would\n' >&2
  printf 'repoint the main worktree'"'"'s hooks while this guard cannot see that layer.\n' >&2
  printf 'The hook files were delivered here (or none, as the note on the hook set says); the two\nsettings were not. Arm from the main worktree.\n' >&2
elif [[ "$ARM_DECISION" == "skip-subdir" ]]; then
  GH_ARMED=0
  printf '\nstamp.sh: git-hook boundary NOT ARMED. %s sits BELOW the top of its git\n' "$TARGET_SHOWN" >&2
  printf 'working tree (%s), and git resolves core.hooksPath at the top, so arming here\n' "$(setlist_shown path "${TARGET_TOP:-unknown}")" >&2
  printf 'would either be inert or displace the parent repository'"'"'s own hook layer.\n' >&2
  printf 'The hook files were delivered here and stay inert; the two settings were not. To get an\n' >&2
  printf 'armed boundary, make this instance its own repository, or run Setlist from\n' >&2
  printf 'the worktree top.\n' >&2
elif [[ "$ARM_DECISION" == "arm" ]]; then
  # THE TWO SETTINGS AS THEY STOOD BEFORE THIS STAMP, recorded in this
  # config of the clone itself, where the settings live, for scripts/unstamp.sh. Once only:
  # a re-run finds the keys and keeps the first reading, which is the one from
  # before any stamp. A clone without the keys is one unstamp cannot restore.
  if ! git -C "$TARGET" config --local --get setlist-stamp.hooksPathSet >/dev/null 2>&1; then
    for __pair in "core.hooksPath hooksPath" "merge.ff mergeFf"; do
      # The value read whole through the reader family: $(...) dropped a trailing newline.
      if slh_git_z "$TARGET" config --local -z --get "${__pair% *}" && __val="${SLH_Z[0]-}"; then
        git -C "$TARGET" config --local "setlist-stamp.${__pair#* }Set" true \
          && git -C "$TARGET" config --local "setlist-stamp.${__pair#* }" "$__val"
      else
        git -C "$TARGET" config --local "setlist-stamp.${__pair#* }Set" false
      fi || die "could not record the pre-stamp ${__pair% *} in $TARGET_SHOWN's config; nothing was armed."
    done
  fi
  git -C "$TARGET" config core.hooksPath .githooks \
    || die "could not set core.hooksPath in $TARGET_SHOWN; the hooks are stamped but INERT."
  git -C "$TARGET" config merge.ff false \
    || die "could not set merge.ff in $TARGET_SHOWN; a fast-forward merge would bypass pre-merge-commit."
  # Read back rather than trusting the writes: a config that reports success and
  # does not hold the value delivers the same inert boundary.
  { slh_git_z "$TARGET" config -z --get core.hooksPath && [[ "${SLH_Z[0]-}" == ".githooks" ]]; } \
    || die "core.hooksPath was written without error but does not read back as .githooks, so the hooks would be inert."
  GH_ARMED=1
else
  GH_ARMED=0
  printf '\nstamp.sh: NOT ARMED. %s is not a git repository yet, so core.hooksPath and\n' "$TARGET_SHOWN" >&2
  printf 'merge.ff could NOT be set. The hooks are stamped into .githooks/ and are INERT\n' >&2
  printf 'until both are set. This is the ordinary state right after /setlist:new, and\n' >&2
  printf '/scaffold arms them when it creates the repository. If you are not running\n' >&2
  printf '/scaffold next, arm them by hand from inside the repository:\n' >&2
  printf '    git config core.hooksPath .githooks\n' >&2
  printf '    git config merge.ff false\n' >&2
fi

# specs/TEMPLATE.md: Appendix C extracted from the bundled edition at stamp
# time, unfenced (the template body between the ````markdown fences).
#
# FOUR BACKTICKS, and the toggle below counts them. The template itself now
# contains a fenced qa-pass-1 block (the structured QA verdict of Part 6), and this
# extractor is a plain TOGGLE: with a three-backtick outer fence the inner
# block opener would flip it off and the stamped template would be truncated
# mid-field, silently, in every instance created after that change. Widening
# the outer delimiter keeps the reader trivial instead of teaching it CommonMark
# nesting, which is the repair this repository has already paid for five times
# in its own report checker.
if skip "specs/TEMPLATE.md"; then
  SKIPPED+=("specs/TEMPLATE.md")
else
  mkdir -p "$TARGET/specs"
  "$SCRIPT_DIR/part.sh" appendix-c "$ROOT/setlist-operations.md" \
    | awk '/^````/ { infence = !infence; next } infence { print }' \
    > "$TARGET/specs/TEMPLATE.md"
  [[ -s "$TARGET/specs/TEMPLATE.md" ]] || die "Appendix C extraction produced an empty specs/TEMPLATE.md"
  WRITTEN+=("specs/TEMPLATE.md")
  STAMPED=$((STAMPED + 1))
fi

# The edition copy: the audit-trail rule (Part 8 Step 3), all three files.
for __ef in "${EDITION_FILES[@]}"; do
  if skip "$__ef"; then
    SKIPPED+=("$__ef")
  else
    cp "$ROOT/$__ef" "$TARGET/$__ef"
    WRITTEN+=("$__ef")
    STAMPED=$((STAMPED + 1))
  fi
done

# The role directories. .gitkeep only where the directory is (still) empty. The
# two role paths are created for a NEW project only: in a retrofit they
# already exist, refused above otherwise, and one may be a file.
STAMP_DIRS=(steering journal)
[[ "$MODE" == "new" ]] && STAMP_DIRS+=("$SRC_ROLE" "$TESTS_ROLE")
for d in "${STAMP_DIRS[@]}"; do
  mkdir -p "$TARGET/$d"
  if [[ -z "$(ls -A "$TARGET/$d")" ]]; then touch "$TARGET/$d/.gitkeep"; WRITTEN+=("$d/.gitkeep"); fi
done

# The record, the last write of the stamp. Every value enters jq by
# --arg, and the file is read back before it is moved into place. A retrofit
# onto an instance that already carries one keeps it (the skip rule): it
# describes the stamp that wrote those files.
if skip "$REC_PATH"; then
  SKIPPED+=("$REC_PATH (an earlier stamp's record, kept)")
else
  REC_FILES=""; REC_BACKUPS=""
  for __p in ${WRITTEN[@]+"${WRITTEN[@]}"}; do
    __b="$(git hash-object --no-filters -- "$TARGET/$__p")" \
      || die "could not read the blob id of $__p for $REC_PATH; the files above are stamped, and scripts/unstamp.sh will read this instance as stamped without a record."
    REC_FILES="$REC_FILES$__p"$'\t'"$__b"$'\n'
    [[ -f "$TARGET/$__p.setlist-backup" ]] && REC_BACKUPS="$REC_BACKUPS$__p.setlist-backup"$'\n'
  done
  REC_TMP="$TARGET/$REC_PATH.stamp.$$"
  { jq -n --arg v "$PLUGIN_VERSION" --arg mode "$MODE" --arg arm "$ARM_DECISION" \
      --arg files "$REC_FILES" --arg dirs "$STAMP_NEW_DIRS" --arg backups "$REC_BACKUPS" \
      '{record: 1, plugin_version: $v, mode: $mode, arm: $arm,
        files: ([$files | split("\n")[] | select(. != "") | split("\t") | {(.[0]): .[1]}] | add // {}),
        dirs: [$dirs | split("\n")[] | select(. != "")],
        backups: [$backups | split("\n")[] | select(. != "")]}' > "$REC_TMP" \
    && jq -e --argjson n "${#WRITTEN[@]}" '.record == 1 and (.files | length) == $n' "$REC_TMP" >/dev/null 2>&1 \
    && mv "$REC_TMP" "$TARGET/$REC_PATH"; } \
    || { rm -f "$REC_TMP"; die "could not write $REC_PATH; the files above are stamped, and scripts/unstamp.sh will read this instance as stamped without a record."; }
fi

# --- report --------------------------------------------------------------------

# ONE COUNT, AND THE TRUNK BOUNDED. The summary
# counted the files copied from templates (STAMPED) while the last line counted the files the record names,
# so one run said 30 and then 36; both read the record set now, and the summary says so. The trunk
# name is repository text: a byte outside the path set (a bidi override git accepts in a branch name)
# is replaced with ?, as the hooks and the audit header print it, and an ordinary name keeps its bytes.
TRUNK_SHOWN="$(LC_ALL=C; v="$TRUNK"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; if [ "$b" = "$v" ] && [ "${#v}" -le 80 ]; then printf '%s' "$v"; else e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 80 ] || { b="${b:0:80}"; e="$e (cut at 80 characters)"; }; printf '"%s"%s' "$b" "$e"; fi)"
if skip "$REC_PATH"; then
  echo "stamp.sh: stamped ${#WRITTEN[@]} files into $TARGET_SHOWN (mode=$MODE, ui=$UI, opusplan=$OPUSPLAN, design_surface=$DESIGN_SURFACE, emdash_scan=$EMDASH_SCAN, trunk=$TRUNK_SHOWN ($TRUNK_FROM), plugin=$PLUGIN_VERSION$([[ "$V_RECORDED" -eq 1 ]] || skip .claude/sdd.json || printf ', version not recorded'))"
else
  echo "stamp.sh: stamped ${#WRITTEN[@]} files, each named in $REC_PATH, into $TARGET_SHOWN (mode=$MODE, ui=$UI, opusplan=$OPUSPLAN, design_surface=$DESIGN_SURFACE, emdash_scan=$EMDASH_SCAN, trunk=$TRUNK_SHOWN ($TRUNK_FROM), plugin=$PLUGIN_VERSION$([[ "$V_RECORDED" -eq 1 ]] || skip .claude/sdd.json || printf ', version not recorded'))"
fi
if [[ "$MODELS_LEGACY" -eq 1 ]]; then
  echo "stamp.sh: NOTICE: the answers carry opusplan_verified, a yes or a no that names no model; it is read for this release only. Record the probe's ids as planning_model and execution_model (scripts/model-probe.sh prints them), so .claude/sdd.json records what each phase served."
else
  echo "stamp.sh: recorded the served models in .claude/sdd.json: planning=${PLANNING_MODEL:-not read}, execution=${EXECUTION_MODEL:-not read}"
fi
if [[ -n "$SYSTEM_SPEC" ]]; then
  echo "stamp.sh: recorded the system spec in .claude/sdd.json: system_spec=$(LC_ALL=C; v="$SYSTEM_SPEC"; b="${v//[^A-Za-z0-9._\/ :+=@-]/?}"; e=""; [ "$b" = "$v" ] || e=" (characters outside a path set replaced with ?)"; [ "${#b}" -le 200 ] || { b="${b:0:200}"; e="$e (cut at 200 characters)"; }; printf '"%s"%s' "$b" "$e")"
fi
if [[ ${#SKIPPED[@]} -gt 0 ]]; then
  echo "stamp.sh: skipped existing files (retrofit; phase 2 merges by hand):"
  printf '  %s\n' "${SKIPPED[@]}"
fi
if [[ -n "$CO_PROJECT" ]]; then
  echo "stamp.sh: .github/CODEOWNERS NOT delivered: the ownership file of this project is $CO_PROJECT, and GitHub reads only the first of .github/CODEOWNERS, CODEOWNERS and docs/CODEOWNERS, so a new one in .github/ would replace it. Add these four lines to $CO_PROJECT under the owner of the team:"
  grep -v -e '^#' -e '^[[:space:]]*$' "$ROOT/templates/root/github/CODEOWNERS.tmpl" | sed 's/^/  /'
fi
skip "$REC_PATH" || echo "stamp.sh: recorded the ${#WRITTEN[@]} files it wrote in $REC_PATH, which scripts/unstamp.sh reads to take them out again."
echo "stamp.sh: phase 2 (tailored generation) still owes every [PHASE 2 SLOT] marker."
# The arming state is repeated at the END as well as at the moment it happens,
# because the stamp prints a lot and the one line that decides whether this
# instance has an enforcement boundary should not scroll away.
if [[ "${GH_ARMED:-0}" -eq 1 ]]; then
  echo "stamp.sh: git-hook boundary ARMED (core.hooksPath=.githooks, merge.ff=false)."
else
  if [[ "${ARM_DECISION:-}" == "skip-subdir" || "${ARM_DECISION:-}" == "skip-linked" ]]; then
    echo "stamp.sh: git-hook boundary NOT ARMED: the target sits below its worktree top or is a linked worktree, so arming would be inert or would displace the parent repository's layer (see the note above). Exit 4 states this for callers."
  else
    echo "stamp.sh: git-hook boundary NOT ARMED (no repository yet). The hooks are INERT until core.hooksPath and merge.ff are configured; /scaffold does this when it creates the repository."
  fi
if [[ "${ARM_DECISION:-}" == "skip-subdir" || "${ARM_DECISION:-}" == "skip-linked" ]]; then
  exit 4
fi
fi
