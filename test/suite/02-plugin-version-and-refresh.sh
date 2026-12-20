#!/usr/bin/env bash
# test/suite/02-plugin-version-and-refresh.sh: shard 2 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# Plugin version, refresh direction, and session skew (plugin 1.0.2, item 21)
#
# The failure this whole section exists for: a refresh that compares bytes
# without direction can reinstall older enforcement files over newer ones and
# report success. Every refusal below is asserted to have refused AND to have
# left the instance's bytes alone, because a refusal that copied anyway is the
# same defect wearing a warning label.
# =============================================================================

SCRIPTS="$ROOT/scripts"
SCRIPT_OUT=""
SCRIPT_RC=0

run_script() { # run_script <cmd> [args...]
  SCRIPT_OUT="$("$@" 2>&1)"
  SCRIPT_RC=$?
  # Counted HERE, apart from audit_diff_run (spec 0220, fix round 5, the second leg's F8): the
  # tally compares this count with the differential's, so a run_script that stopped calling it
  # goes red in a shard as in a whole run, instead of reading as a region that ran no audit.
  local __rs
  for __rs in "$@"; do [[ "$__rs" != "$ROOT/scripts/trunk-audit.sh" ]] || { AUDIT_RS_N=$((AUDIT_RS_N + 1)); break; }; done
  audit_diff_run "$SCRIPT_OUT" "$SCRIPT_RC" "$@"
}

# THE 0213 DIFFERENTIAL, HALF A (spec 0213, item 3). Every direct run of the trunk audit
# through run_script is run a second time with the audit as it stood before it sourced the
# hook library (test/fixtures/pre-0213-audit/, its PROVENANCE.md says why and for how long),
# and the merged output and the exit status of the two runs must be the same bytes. The case
# above it still reads the current run alone. One case per process reports the tally, beside
# the suite-wiring case at the driver's end.
AUDIT_VENDORED="$SUITE_ROOT/test/fixtures/pre-0213-audit/trunk-audit.sh"
AUDIT_DIFF_N=0
AUDIT_RS_N=0     # audit runs made through run_script, counted by run_script itself
AUDIT_DIFF_BAD=""
audit_diff_run() { # audit_diff_run <out> <rc> <cmd> [args...]: the same argv, the vendored audit in the current one's place
  local want_out="$1" want_rc="$2" a hit=0 got got_rc
  local args=()
  shift 2
  for a in "$@"; do
    if [[ "$a" == "$ROOT/scripts/trunk-audit.sh" ]]; then args+=("$AUDIT_VENDORED"); hit=1; else args+=("$a"); fi
  done
  [[ "$hit" -eq 1 ]] || return 0
  got="$("${args[@]}" 2>&1)"; got_rc=$?
  # A process that died of exit 139 (a crash of bash itself, the class the guest runner shows) is
  # not a reading of the audit, and neither is a vendored run that exits 0 printing no violation and
  # no audited-commits line (the frozen half's SIGPIPE class, S6.2): the vendored run is taken once
  # more, as the direct-call arm below takes it (spec 0237, the validator's C9), and a second loss is
  # reported. The current run is the case's own, so a loss there is that case's red, never retried here.
  if [[ "$got_rc" -eq 139 || ( "$got_rc" -eq 0 && "$got" != *VIOLATION* && "$got" != *audited* ) ]]; then
    got="$("${args[@]}" 2>&1)"; got_rc=$?
  fi
  # The vendored copy keeps the diagram switch's early return that spec 0220's fix round 0 removed
  # from today's library, so under load it can print bash's Broken-pipe line; that line is dropped
  # from the VENDORED capture only (spec 0180, E-l), and today's side keeps every line it printed.
  got="$(norm_frozen_sigpipe_str "$got")"
  want_out="$(printf '%s\n' "$want_out" | sed -e "$AUDIT_ROW_F_SED")" # the declared delta of spec 0226: the since: line's row
  got="$(norm_next_line_str "$got")"; want_out="$(norm_next_line_str "$want_out")" # the declared delta of the Next line: the remedy moved, no verdict
  AUDIT_DIFF_N=$((AUDIT_DIFF_N + 1))
  if [[ -z "$AUDIT_DIFF_BAD" ]] && [[ "$got" != "$want_out" || "$got_rc" -ne "$want_rc" ]]; then
    # A difference that stands keeps its bytes (C9): both whole captures, in a directory outside $WORK, which
    # the suite removes at its end, named in the detail with each side's byte count.
    local keep vaud=no cb="?" vb="?"
    keep="$(mktemp -d "${TMPDIR:-/tmp}/setlist-0213a-keep.XXXXXX" 2>/dev/null)" || keep="(not kept: mktemp failed)"
    if [[ -d "$keep" ]]; then
      printf '%s' "$want_out" > "$keep/current"; printf '%s' "$got" > "$keep/vendored"
      cb="$(wc -c < "$keep/current" | tr -d ' ')"; vb="$(wc -c < "$keep/vendored" | tr -d ' ')"
    fi
    [[ "$got" != *audited* ]] || vaud=yes
    AUDIT_DIFF_BAD="run $AUDIT_DIFF_N ($(printf '%s ' "${@:2}" | sed "s|$ROOT/||g; s|$WORK/||g" | cut -c1-200)): current rc $want_rc, vendored rc $got_rc; first difference: $(diff <(printf '%s\n' "$want_out") <(printf '%s\n' "$got") | sed -n '2,3p' | tr '\n' ' ' | cut -c1-300); kept in $keep (current $cb bytes, vendored $vb bytes, the vendored capture carries an audited-commits line: $vaud)"
  fi
  return 0
}

# THE RETAKE HIDES NO STANDING DIFFERENCE (spec 0237, the validator's C9): a stub in the vendored copy's place
# that exits 0 printing nothing, every time, is taken twice and still reads as a difference. The tally and the
# first difference are restored after, so the control is no audit run of the differential.
ADF_A_STUB="$WORK/adf-a-stub.sh"; ADF_A_CALLS="$WORK/adf-a-stub.calls"
printf '#!/usr/bin/env bash\nprintf x >> "%s"\nexit 0\n' "$ADF_A_CALLS" > "$ADF_A_STUB"
ADF_A_SAVE=("$AUDIT_VENDORED" "$AUDIT_DIFF_N" "$AUDIT_DIFF_BAD"); AUDIT_VENDORED="$ADF_A_STUB"; AUDIT_DIFF_BAD=""
TMPDIR="$WORK" audit_diff_run "VIOLATION abc1234  [SLH-MERGE-INCOMPLETE] stub" 1 bash "$ROOT/scripts/trunk-audit.sh" "$WORK/adf-a-none"
ADF_A_READ="$AUDIT_DIFF_BAD"; ADF_A_N="$(wc -c < "$ADF_A_CALLS" 2>/dev/null | tr -d ' ')"
AUDIT_VENDORED="${ADF_A_SAVE[0]}"; AUDIT_DIFF_N="${ADF_A_SAVE[1]}"; AUDIT_DIFF_BAD="${ADF_A_SAVE[2]}"
if [[ "$ADF_A_N" == 2 && "$ADF_A_READ" == *"current rc 1, vendored rc 0"* && "$ADF_A_READ" == *"kept in "*"vendored 0 bytes"* ]]; then
  ok "0213 differential half A control: a vendored run lost twice is taken once more and still reads as a difference, its bytes kept"
else bad "0213 differential half A control: a vendored run lost twice is taken once more and still reads as a difference, its bytes kept" "stub calls ${ADF_A_N:-0}; read: ${ADF_A_READ:-no difference}"; fi

# THE 0213 DIFFERENTIAL, THE DIRECT-CALL ARM (spec 0228, E2; S3.23, S5.4.3, S6.2). A case that runs the
# audit itself, outside run_script, calls audit_direct: its own run is the current audit's, untouched (its
# output and status are the case's), and the same argv is then run once more by the current audit and once
# by the vendored one, merged output and status compared as half A compares them. A run is keyed by its
# region and its ordinal there; AUDIT_DC_MOVED names, with the spec that moved it, each run whose verdict
# moved on purpose since the vendored copy. A vendored run that exits 0 printing no violation and no
# audited-commits line is a lost run (the frozen half's SIGPIPE class), taken once more (S6.2).
# The declared-moved list, measured on 0228's bytes, each key with the spec that moved its verdict on purpose:
#   owns-overlap-0174#11, #12   ov-j and ov-k, an overlap through @zzz and a non-ASCII slug, refused (spec 0220, PROVENANCE.md)
#   frame-tip-0212#1 to #4      a baseline at the trunk's tip refused SLH-BASELINE-AT-TIP (spec 0220; spec 0226's row F8)
#   version-down-0212#3 to #15, #17, #19
#                               the version spellings spec 0220 added, whose verdict moves on purpose (PROVENANCE.md), and
#                               #19 the trunk name bounded in the header (spec 0225, S3.27)
#   printer-sites-0225#1        the header's instance path and roles bounded by the printer (spec 0225, sites a and b)
#   merge-tree-0174#10, #12, #13
#                               mt h (untracked, info, attributesfile): from git 2.43 the clean merge reads attributes from
#                               the first parent alone, so an attribute outside the commits no longer reports the hand
#                               resolution (spec 0235, M1 of spec 0233)
AUDIT_DC_MOVED="owns-overlap-0174#11 owns-overlap-0174#12 frame-tip-0212#1 frame-tip-0212#2 frame-tip-0212#3 frame-tip-0212#4
 version-down-0212#3 version-down-0212#4 version-down-0212#5 version-down-0212#6 version-down-0212#7 version-down-0212#8
 version-down-0212#9 version-down-0212#10 version-down-0212#11 version-down-0212#12 version-down-0212#13 version-down-0212#14
 version-down-0212#15 version-down-0212#17 version-down-0212#19 printer-sites-0225#1
 merge-tree-0174#10 merge-tree-0174#12 merge-tree-0174#13"
AUDIT_DC_MOVED="${AUDIT_DC_MOVED//$'\n'/ }"
audit_direct() { # audit_direct <audit-args...>: the current audit run as a direct call runs it, then compared
  local rc cur cur_rc ven ven_rc slot k
  bash "$ROOT/scripts/trunk-audit.sh" "$@"; rc=$?
  # Most calls sit inside $(...), a subshell, so the arm keeps its state in the driver's tally file.
  k="$(grep -c "^[A-Z]* ${SHARD_OPEN:-none}#" "$AUDIT_DC_FILE" 2>/dev/null || true)"; slot="${SHARD_OPEN:-none}#$(( ${k:-0} + 1 ))"
  case " $AUDIT_DC_MOVED " in *" $slot "*) printf 'SKIP %s\n' "$slot" >> "$AUDIT_DC_FILE"; return "$rc" ;; esac
  cur="$(bash "$ROOT/scripts/trunk-audit.sh" "$@" 2>&1)"; cur_rc=$?
  ven="$(bash "$AUDIT_VENDORED" "$@" 2>&1)"; ven_rc=$?
  if [[ "$ven_rc" -eq 139 || ( "$ven_rc" -eq 0 && "$ven" != *VIOLATION* && "$ven" != *audited* ) ]]; then ven="$(bash "$AUDIT_VENDORED" "$@" 2>&1)"; ven_rc=$?; fi
  ven="$(norm_frozen_sigpipe_str "$ven")"
  cur="$(printf '%s\n' "$cur" | sed -e "$AUDIT_ROW_F_SED")"
  cur="$(norm_next_line_str "$cur")"; ven="$(norm_next_line_str "$ven")" # the declared delta of the Next line
  if [[ "$cur" != "$ven" || "$cur_rc" -ne "$ven_rc" ]]; then
    printf 'BAD %s current rc %s, vendored rc %s; %s\n' "$slot" "$cur_rc" "$ven_rc" "$(diff <(printf '%s\n' "$cur") <(printf '%s\n' "$ven") | sed -n '2,3p' | tr '\n' ' ' | cut -c1-220)" >> "$AUDIT_DC_FILE"
  else printf 'OK %s\n' "$slot" >> "$AUDIT_DC_FILE"; fi
  return "$rc"
}

run_script_nojq() { # run_script_nojq <cmd> [args...]
  SCRIPT_OUT="$(PATH="$NOJQ_BIN" "$@" 2>&1)"
  SCRIPT_RC=$?
}

expect_script() { # expect_script <name> <want-rc> [substring...]
  local name="$1" want="$2" s
  shift 2
  if [[ "$SCRIPT_RC" -ne "$want" ]]; then
    bad "$name" "expected rc $want, got $SCRIPT_RC. Output: ${SCRIPT_OUT:-<empty>}"
    return
  fi
  for s in "$@"; do
    case "$SCRIPT_OUT" in
      *"$s"*) ;;
      *) bad "$name" "output does not mention '$s': ${SCRIPT_OUT:-<empty>}"; return ;;
    esac
  done
  ok "$name"
}

assert_true() { # assert_true <name> <message-if-false> <cmd> [args...]
  local name="$1" msg="$2"
  shift 2
  if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name" "$msg"; fi
}

PLUGIN_VERSION="$(bash "$SCRIPTS/plugin-version.sh" "$ROOT" 2>/dev/null || true)"

# Shared with later regions and shards (spec 0168, item 2): defined above the region.
MARKER="# instance marker, must survive every refusal"
instance_fixture() { # instance_fixture <dir> <recorded-version|none|broken> [wiring]
  # wiring: current (default) | stale-matcher | no-timeouts | missing
  local d="$1" rec="$2" wiring="${3:-current}" h
  rm -rf "$d"
  mkdir -p "$d/.claude/hooks"
  for h in scope-hook regrounding-hook stop-hook bypass-deny; do
    cp "$HOOKS/$h.sh" "$d/.claude/hooks/$h.sh"
  done
  printf '%s\n' "$MARKER" >> "$d/.claude/hooks/scope-hook.sh"
  case "$rec" in
    broken) printf '{ "trunk": "main", \n' > "$d/.claude/sdd.json" ;;
    none)   printf '{ "trunk": "main", "gate_command": "", "scaffolded": false }\n' > "$d/.claude/sdd.json" ;;
    *)      printf '{ "trunk": "main", "gate_command": "", "scaffolded": false, "plugin": { "version": "%s" } }\n' \
              "$rec" > "$d/.claude/sdd.json" ;;
  esac
  # The settings wiring is the OTHER half of the enforcement layer, and the
  # refresh checks it without rewriting it (1.0.3). Fixtures default to the
  # current wiring so the direction cases below stay about direction.
  local matcher='Write|Edit|MultiEdit|NotebookEdit' t1='"timeout": 120,' t4='"timeout": 60,' t5='"timeout": 60,' t6='"timeout": 300,'
  case "$wiring" in
    stale-matcher) matcher='Write|Edit' ;;
    no-timeouts)   t1='' ; t4='' ; t5='' ; t6='' ;;
    missing)       return 0 ;;
  esac
  # The command paths must be the REAL ones. The wiring check identifies this
  # plugin's own hook entries by their command pointing into .claude/hooks/,
  # so a fixture using a made-up path is not an instance: it is a settings file
  # with no Setlist hooks in it, and every check would vacuously pass. Found by
  # the 1.0.4 rewrite, and it is the same lesson the upgrade-seam leg exists
  # for: a fixture is only evidence to the extent it matches the real artifact.
  #
  # ALL FOUR hooks are wired, including the SessionStart re-grounding hook. Until
  # 1.0.7 this fixture wired three and omitted SessionStart, so it was not an
  # instance: it was an instance with a hook permanently disarmed, and every case
  # built on it asserted against a shape no scaffold produces. It went unnoticed
  # because nothing yet checked that a stamped hook was wired AT ALL, which is
  # the same blind spot as the defect (B5) that made this check necessary. The
  # fixture and the checker were incomplete in exactly the same place.
  local gates=",
      { \"matcher\": \"Bash|PowerShell\",
        \"hooks\": [ { \"type\": \"command\", $t6 \"command\": \"\\\"\$CLAUDE_PROJECT_DIR\\\"/.claude/hooks/bypass-deny.sh\" } ] }"
  cat > "$d/.claude/settings.json" <<SETTINGS
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "$matcher",
        "hooks": [ { "type": "command", $t1 "command": "\"\$CLAUDE_PROJECT_DIR\"/.claude/hooks/scope-hook.sh" } ] }$gates
    ],
    "SessionStart": [
      { "hooks": [ { "type": "command", $t4 "command": "\"\$CLAUDE_PROJECT_DIR\"/.claude/hooks/regrounding-hook.sh" } ] }
    ],
    "Stop": [
      { "hooks": [ { "type": "command", $t5 "command": "\"\$CLAUDE_PROJECT_DIR\"/.claude/hooks/stop-hook.sh" } ] }
    ]
  }
}
SETTINGS
  jq -e . "$d/.claude/settings.json" >/dev/null 2>&1 || {
    printf 'instance_fixture: produced settings.json that does not parse (wiring=%s)\n' "$wiring" >&2
    return 1
  }
}

marker_intact() { # marker_intact <dir>
  grep -q "^$MARKER\$" "$1/.claude/hooks/scope-hook.sh"
}

# >>> SHARD-BEGIN plugin-version-02 cost=7
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region plugin-version-02; then
if [[ -n "$PLUGIN_VERSION" ]]; then
  ok "version 0: this plugin tree declares a readable version ($PLUGIN_VERSION)"
else
  bad "version 0: this plugin tree declares a readable version" \
      "plugin-version.sh could not read one, so every case in this section would be comparing against nothing"
fi

# The ordering is the whole point of the file; a comparison that answers "same"
# for everything would let every case below pass while proving nothing.
run_script bash "$SCRIPTS/plugin-version.sh" --compare 1.0.2 1.0.1
expect_script "version a: 1.0.2 is newer than 1.0.1" 0 "newer"
run_script bash "$SCRIPTS/plugin-version.sh" --compare 1.0.1 1.0.2
expect_script "version b: 1.0.1 is older than 1.0.2" 0 "older"
run_script bash "$SCRIPTS/plugin-version.sh" --compare 1.0.1 1.0.1
expect_script "version c: equal versions compare same" 0 "same"
run_script bash "$SCRIPTS/plugin-version.sh" --compare 1.2.0 1.10.0
expect_script "version d: components compare numerically, not as text" 0 "older"
run_script bash "$SCRIPTS/plugin-version.sh" --compare "" 1.0.1
expect_script "version e: an unreadable version refuses rather than guessing" 1 "not a version"
# The 2.6.0 leg's F14 (fix round 1, 2026-09-08), watched RED on the candidate
# 2217acea: a leading zero read as OCTAL by [[ -gt ]] printed two arithmetic
# errors and then "same" at exit 0, standing the downgrade guard down.
run_script bash "$SCRIPTS/plugin-version.sh" --compare 2.6.0 2.08.0
expect_script "version f: a leading zero compares in base 10 (2.08.0 is 2.8.0, newer than 2.6.0), never 'same'" 0 "older"
run_script bash "$SCRIPTS/plugin-version.sh" --compare 2.08.0 2.6.0
expect_script "version g: the same pair the other way is newer" 0 "newer"
run_script bash "$SCRIPTS/plugin-version.sh" --compare 2.08.0 2.8.0
expect_script "version h: 2.08.0 and 2.8.0 are the same version" 0 "same"

# --- the stamp records the stamping version ------------------------------------

STAMP_RECORDED="$(jq -r '.plugin.version // empty' "$STAMP_TARGET/.claude/sdd.json" 2>/dev/null || true)"
if [[ "$STAMP_RECORDED" == "$PLUGIN_VERSION" && -n "$PLUGIN_VERSION" ]]; then
  ok "stamp version: the stamped instance records the stamping plugin version ($STAMP_RECORDED)"
else
  bad "stamp version: the stamped instance records the stamping plugin version" \
      "sdd.json records '${STAMP_RECORDED:-<none>}', the manifest declares '${PLUGIN_VERSION:-<none>}'"
fi
if [[ "$STAMP_RECORDED" != *"{{"* ]]; then
  ok "stamp version 2: the recorded version is a real value, not an unsubstituted placeholder"
else
  bad "stamp version 2: the recorded version is a real value, not an unsubstituted placeholder" \
      "sdd.json still carries the template placeholder: $STAMP_RECORDED"
fi

# --- the release block (D1, edition v1.7) ---------------------------------------
#
# The block is a DECLARATION, so what the suite pins is that the stamp ships the
# documented default and that the default is the one the skills are written
# against. An instance stamped with a different default would make checkpoint's
# "an absent block reads as none" rule and validate's check 13 disagree with the
# tree they run on.
STAMP_RELEASE="$(jq -r '.release.model // empty' "$STAMP_TARGET/.claude/sdd.json" 2>/dev/null || true)"
if [[ "$STAMP_RELEASE" == "none" ]]; then
  ok "release block: a stamped instance declares the documented default (model: none)"
else
  bad "release block: a stamped instance declares the documented default (model: none)" \
      "sdd.json records release.model '${STAMP_RELEASE:-<absent>}'"
fi
# Ordering, per the sdd.json shape contract in STAMP-TREE.md: framework blocks
# APPEND after the flat repo facts rather than reordering them, so an instance's
# file grows by addition and every reader can keep treating an absent block as
# "stamped before that block existed".
if jq -e '[to_entries[].key] | index("release") > index("plugin")' "$STAMP_TARGET/.claude/sdd.json" >/dev/null 2>&1; then
  ok "release block: it appends after the plugin block rather than reordering the file"
else
  bad "release block: it appends after the plugin block rather than reordering the file" \
      "key order is $(jq -c '[to_entries[].key]' "$STAMP_TARGET/.claude/sdd.json" 2>/dev/null)"
fi
# The three models the edition names, read from the edition rather than retyped,
# so a model added to Part 6 and not to this list fails here.
for rel_model in none tags version-file; do
  if bash "$SCRIPTS/part.sh" 6 "$ROOT/setlist.md" 2>/dev/null | grep -qF -- "\`$rel_model\`"; then
    ok "release block: Part 6 documents the '$rel_model' model"
  else
    bad "release block: Part 6 documents the '$rel_model' model" "the release rail section does not name it"
  fi
done

# --- refresh fixtures -----------------------------------------------------------

# A minimal instance: the stamped session hooks plus sdd.json. scope-hook.sh
# carries a marker line, so "did the refresh copy anything?" is decidable by
# looking rather than by trusting the exit code.
# (MARKER, instance_fixture and marker_intact are defined above region plugin-version-02.)

# --- refusal: a backwards move --------------------------------------------------

INST="$WORK/inst-downgrade"
instance_fixture "$INST" 9.9.9
assert_true "refresh down0: the fixture really records a version newer than this plugin" \
  "the fixture does not record 9.9.9, so the downgrade case below is not a downgrade" \
  test "$(jq -r '.plugin.version' "$INST/.claude/sdd.json")" = "9.9.9"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh down: a backwards refresh is refused and names both versions" 1 \
  "BACKWARDS" "9.9.9" "$PLUGIN_VERSION"
assert_true "refresh down2: the refused refresh copied nothing" \
  "the instance's scope-hook.sh lost its marker, so the refusal overwrote the file it refused to touch" \
  marker_intact "$INST"

# F4 OF THE SECOND 2.7.0 LEG, fix round 2: ABSENT AND UNREADABLE ARE DIFFERENT.
# The guard read .plugin.version directly, so a .plugin that was present but not an
# object made jq exit nonzero, the substitution captured empty stdout, and empty was
# read as "stamped before the version was recorded". The instance above records a
# NEWER plugin; with the field malformed the same instance was refreshed FORWARD,
# older enforcement files written over newer ones, and report mode printed "forward"
# to the one person who could have caught it. The guard exists to make that
# impossible and it failed open, so both directions are pinned here.
INST="$WORK/inst-plugin-not-object"
instance_fixture "$INST" 9.9.9
python3 - "$INST/.claude/sdd.json" <<'PY' 2>/dev/null ||   sed -i.bak 's/"plugin": *{[^}]*}/"plugin": "9.9.9"/' "$INST/.claude/sdd.json"
import json,sys
p=sys.argv[1]; d=json.load(open(p)); d["plugin"]="9.9.9"; json.dump(d,open(p,"w"))
PY
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh notobj: a .plugin that is not an object REFUSES rather than reading as unrecorded" 1 \
  "not an object"
assert_true "refresh notobj2: the refused refresh copied nothing" \
  "the instance's scope-hook.sh lost its marker, so the refusal overwrote the file it refused to touch" \
  marker_intact "$INST"

# --- the refresh DELIVERS the git-hook boundary (v1.7 dogfood BLOCKER) ----------
#
# Found by the Phase 5 dogfood gate, and it is plugin 1.0.3's defect restated:
# refresh-instance.sh copied what it knew about (the four PreToolUse hooks),
# reported the instance current, recorded plugin 1.1.0, and delivered NO
# .githooks/, NO core.hooksPath and NO merge.ff. So a freshly stamped instance
# had the v1.7 boundary and an UPGRADED one did not, while both claimed the same
# version.
#
# It was worse than 1.0.3's version. v1.7 also DEMOTES the PreToolUse layer to
# advisory and reclassifies its bypasses from BLOCKER to MAJOR, so an upgraded
# instance would have been strictly WEAKER after the upgrade than before it,
# and told it was current.
INST="$WORK/inst-boundary"
instance_fixture "$INST" 1.0.9
# A real instance is a git work tree, and the two config settings can only exist
# in one. The shared fixture is not git-initialised, so this case initialises it
# rather than changing a fixture the other refresh cases depend on.
git_init "$INST"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
for gh in pre-commit pre-merge-commit pre-push setlist-hook-lib.sh; do
  if [[ -f "$INST/.githooks/$gh" ]] && cmp -s "$ROOT/templates/git-hooks/$gh" "$INST/.githooks/$gh"; then
    ok "refresh boundary: .githooks/$gh is delivered byte-identical to the template"
  else
    bad "refresh boundary: .githooks/$gh is delivered byte-identical to the template" \
        "an upgraded instance does not carry the file the edition calls the guarantee"
  fi
done
for gh in pre-commit pre-merge-commit pre-push; do
  if [[ -x "$INST/.githooks/$gh" ]]; then
    ok "refresh boundary: .githooks/$gh is executable"
  else
    bad "refresh boundary: .githooks/$gh is executable" "git skips a non-executable hook SILENTLY, so this is a boundary that stops nothing and says nothing"
  fi
done
# THE HOOK'S OWN TOOL MUST BE DELIVERED WITH IT (v1.7 gate session 4, leg F2).
#
# pre-push resolves trunk-audit.sh from $CLAUDE_PLUGIN_ROOT/scripts/ or from
# .claude/hooks/trunk-audit.sh. Neither the stamp nor the refresh had ever
# installed the second, and the first is unset in any ordinary terminal, so a
# stamped instance refused every push from outside a Claude Code session with
# "cannot find trunk-audit.sh". Delivering a hook without the tool it runs is
# delivering a boundary that only fails.
if [[ -f "$INST/.claude/hooks/trunk-audit.sh" ]]; then
  ok "refresh boundary: trunk-audit.sh is delivered where pre-push looks for it"
else
  bad "refresh boundary: trunk-audit.sh is delivered where pre-push looks for it" \
      "pre-push falls back to .claude/hooks/trunk-audit.sh when CLAUDE_PLUGIN_ROOT is unset, which is every ordinary terminal, and it is not there"
fi

if [[ "$(git -C "$INST" config --get core.hooksPath 2>/dev/null || true)" == ".githooks" ]]; then
  ok "refresh boundary: core.hooksPath points at the tracked directory"
else
  bad "refresh boundary: core.hooksPath points at the tracked directory" \
      "without it git runs .git/hooks and every delivered file above is inert"
fi
if [[ "$(git -C "$INST" config --get merge.ff 2>/dev/null || true)" == "false" ]]; then
  ok "refresh boundary: merge.ff is false after the refresh"
else
  bad "refresh boundary: merge.ff is false after the refresh" \
      "a fast-forward merge fires NO git hook, so without this the boundary has a hole the size of one flag"
fi

# --- refusal: a DELIVERY that could not deliver (F1, verdict leg) ---------------
#
# refresh-instance.sh --apply read neither `git config` write's exit status, so
# an instance whose config write failed still got "delivered the git-hook
# boundary" on stdout, had the new plugin version recorded, and exited 0 with
# core.hooksPath unset and therefore every git hook inert. A positive claim of
# delivery that was never checked is worse than a silent failure: nothing tells
# the operator to look again.
#
# The lock file is how a config write is made to fail without root or a
# read-only filesystem: git takes .git/config.lock before writing and refuses if
# it already exists.
INST="$WORK/inst-cfgfail"
instance_fixture "$INST" 1.0.0
# instance_fixture does NOT create a git repository, and refresh-instance.sh
# only reaches its config writes inside a work tree. Without this the lock file
# below cannot be created and the healthy control never sets core.hooksPath
# either, so every assertion here would report the same result on both trees and
# discriminate nothing. Caught by watching these fail red on BOTH sides.
git_init "$INST"
: > "$INST/.git/config.lock"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh cfgfail: a failed config write refuses instead of claiming delivery" 1 "cannot write this clone's git config"
if printf '%s' "$SCRIPT_OUT" | grep -q "files this plugin delivers here"; then
  bad "refresh cfgfail2: a failed delivery does NOT claim it delivered the boundary" \
      "the summary announced the delivery while core.hooksPath was never configured"
else
  ok "refresh cfgfail2: a failed delivery does NOT claim it delivered the boundary"
fi
REFRESH_REC="$(jq -r '.plugin.version // "none"' "$INST/.claude/sdd.json" 2>/dev/null)" # fail-open-ok: an unreadable file yields "none", which fails the comparison below, and that is the correct answer for an instance whose sdd.json did not survive
if [[ "$REFRESH_REC" == "1.0.0" ]]; then
  ok "refresh cfgfail3: the version is NOT recorded when the boundary was not delivered"
else
  bad "refresh cfgfail3: the version is NOT recorded when the boundary was not delivered" \
      "sdd.json records [$REFRESH_REC]; an instance must never claim a version whose boundary it does not carry"
fi

# THE CONTROL. Without it every assertion above is satisfied by a script that
# refuses every refresh, which is the false-denial direction.
INST="$WORK/inst-cfgok"
instance_fixture "$INST" 1.0.0
git_init "$INST"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
REFRESH_HP="$(git -C "$INST" config --get core.hooksPath 2>/dev/null || printf unset)" # fail-open-ok: an unset value is printed as "unset" and fails the test below, which is the finding rather than a skipped check
if [[ "$REFRESH_HP" == ".githooks" ]]; then
  ok "refresh cfgok: the healthy path still delivers the boundary"
else
  bad "refresh cfgok: the healthy path still delivers the boundary" \
      "core.hooksPath reads [$REFRESH_HP], so the refusal above is not discriminating"
fi

# --- refusal: an undeterminable recorded version --------------------------------

INST="$WORK/inst-unreadable"
instance_fixture "$INST" "banana"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh unreadable: an unreadable recorded version refuses" 1 "cannot read" "banana"
assert_true "refresh unreadable2: the refused refresh copied nothing" \
  "the instance's scope-hook.sh lost its marker despite the refusal" \
  marker_intact "$INST"

INST="$WORK/inst-broken"
instance_fixture "$INST" broken
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh broken: sdd.json that does not parse refuses" 1 "does not parse"
assert_true "refresh broken2: the refused refresh copied nothing" \
  "the instance's scope-hook.sh lost its marker despite the refusal" \
  marker_intact "$INST"

INST="$WORK/inst-nosdd"
instance_fixture "$INST" 1.0.0
rm -f "$INST/.claude/sdd.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh nosdd: an instance with no sdd.json refuses" 1 "no .claude/sdd.json"

# Without jq the recorded version cannot be read at all, which is precisely the
# state in which a downgrade is indistinguishable from an upgrade.
INST="$WORK/inst-nojq"
instance_fixture "$INST" 1.0.0
run_script_nojq bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh nojq: without jq the refresh refuses rather than copying blind" 1 "jq"
assert_true "refresh nojq2: the refused refresh copied nothing" \
  "the instance's scope-hook.sh lost its marker despite the refusal" \
  marker_intact "$INST"

# --- forward moves are performed and recorded ------------------------------------

INST="$WORK/inst-legacy"
instance_fixture "$INST" none
assert_true "refresh legacy0: the fixture really records no plugin version" \
  "the fixture already records one, so this is not the pre-1.0.2 case" \
  test -z "$(jq -r '.plugin.version // empty' "$INST/.claude/sdd.json")"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "refresh legacy: a report-only run names the differing file and changes nothing" 0 \
  "scope-hook.sh" "Re-run with --apply"
assert_true "refresh legacy2: the report-only run copied nothing" \
  "report mode overwrote the instance's scope-hook.sh" \
  marker_intact "$INST"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "refresh legacy3: an instance recording no version is refreshed forward" 0 "forward"
if marker_intact "$INST"; then
  bad "refresh legacy4: --apply restores the hook bytes" \
      "scope-hook.sh still carries the instance marker, so nothing was copied"
elif cmp -s "$HOOKS/scope-hook.sh" "$INST/.claude/hooks/scope-hook.sh"; then
  ok "refresh legacy4: --apply restores the hook bytes byte-verbatim"
else
  bad "refresh legacy4: --apply restores the hook bytes" "scope-hook.sh differs from the template"
fi
if [[ "$(jq -r '.plugin.version // empty' "$INST/.claude/sdd.json")" == "$PLUGIN_VERSION" ]]; then
  ok "refresh legacy5: --apply records the plugin version in the instance"
else
  bad "refresh legacy5: --apply records the plugin version in the instance" \
      "sdd.json records '$(jq -r '.plugin.version // empty' "$INST/.claude/sdd.json")', expected '$PLUGIN_VERSION'"
fi
if [[ "$(jq -r '.trunk // empty' "$INST/.claude/sdd.json")" == "main" ]]; then
  ok "refresh legacy6: recording the version preserves the rest of sdd.json"
else
  bad "refresh legacy6: recording the version preserves the rest of sdd.json" \
      "the trunk field did not survive the rewrite"
fi

# --- session skew ----------------------------------------------------------------

# The cache lays versions of the same plugin out side by side, which is the
# shape the field case had: two trees present, the session bound to the older.
fake_tree() { # fake_tree <dir> <version> [name]
  mkdir -p "$1/.claude-plugin"
  printf '{\n  "name": "%s",\n  "version": "%s"\n}\n' "${3:-setlist}" "$2" > "$1/.claude-plugin/plugin.json"
}

CACHE="$WORK/cache/setlist/setlist"
fake_tree "$CACHE/1.0.1" 1.0.1
fake_tree "$CACHE/1.0.2" 1.0.2
assert_true "skew 0: the fixture cache really holds two trees of the same plugin" \
  "the two-version cache fixture was not built, so the skew cases below prove nothing" \
  test -f "$CACHE/1.0.1/.claude-plugin/plugin.json" -a -f "$CACHE/1.0.2/.claude-plugin/plugin.json"

run_script bash "$SCRIPTS/plugin-skew.sh" "$CACHE/1.0.1"
expect_script "skew a: a session on the older cached tree reports SKEW" 1 "SKEW" "1.0.1" "1.0.2"
run_script bash "$SCRIPTS/plugin-skew.sh" "$CACHE/1.0.2"
expect_script "skew b: a session on the newest cached tree reports no skew" 0 "no session skew"

# A neighbour that is a DIFFERENT plugin is not a newer version of this one.
# Pointed at a working checkout, the first cut of this compared unrelated
# repositories sitting beside it and announced a confident false SKEW.
OTHER="$WORK/cache/other"
fake_tree "$OTHER/setlist-solo" 1.0.3 setlist
fake_tree "$OTHER/unrelated" 9.9.9 some-other-plugin
run_script bash "$SCRIPTS/plugin-skew.sh" "$OTHER/setlist-solo"
expect_script "skew c: a differently named neighbouring plugin is not a newer version" 2 "Unverified, not clean"

# A tree with no manifest cannot be evaluated, and says so instead of passing.
mkdir -p "$WORK/not-a-plugin"
run_script bash "$SCRIPTS/plugin-skew.sh" "$WORK/not-a-plugin"
expect_script "skew d: an unreadable tree reports undeterminable, not clean" 2 "undeterminable"

# --- a stale session must not refresh at all --------------------------------------

# The field case end to end: the plugin tree the session is bound to is real and
# complete, a newer tree sits beside it in the cache, and the instance is
# willing. Refreshing here would install the OLD hook bytes and report an
# upgrade, which is the exact chore that was nearly closed in the field.
STALE="$WORK/cache/stale/setlist/1.0.1"
mkdir -p "$STALE"
cp -R "$ROOT/scripts" "$STALE/scripts"
cp -R "$ROOT/templates" "$STALE/templates"
fake_tree "$STALE" 1.0.1
fake_tree "$WORK/cache/stale/setlist/1.0.2" 1.0.2
assert_true "stale 0: the stale-session fixture really carries a runnable plugin tree" \
  "the copied tree is missing refresh-instance.sh, so the case below is not testing the field shape" \
  test -f "$STALE/scripts/refresh-instance.sh"

INST="$WORK/inst-stale"
instance_fixture "$INST" 1.0.0
run_script bash "$STALE/scripts/refresh-instance.sh" --apply "$INST"
expect_script "stale a: a session bound to a superseded plugin tree refuses to refresh" 1 \
  "SKEW" "Restart the session"
assert_true "stale a2: the refused refresh copied nothing" \
  "the instance's scope-hook.sh lost its marker despite the refusal" \
  marker_intact "$INST"

# The same tree, with no newer neighbour, refreshes normally: the refusal above
# is caused by the skew and not by the fixture being unusable.
SOLO="$WORK/cache/solo/setlist/1.0.1"
mkdir -p "$SOLO"
cp -R "$ROOT/scripts" "$SOLO/scripts"
cp -R "$ROOT/templates" "$SOLO/templates"
fake_tree "$SOLO" 1.0.1
INST="$WORK/inst-solo"
instance_fixture "$INST" 1.0.0
run_script bash "$SOLO/scripts/refresh-instance.sh" --apply "$INST"
expect_script "stale b: the same plugin tree without a newer neighbour refreshes forward" 0 "forward"

# =============================================================================
# hygiene
# =============================================================================

# z. every shell file parses
SYNTAX_BAD=""
for f in "$ROOT"/templates/hooks/*.sh "$ROOT"/scripts/*.sh "$SUITE_ROOT"/test/*.sh; do
  [[ -f "$f" ]] || continue
  bash -n "$f" 2>/dev/null || SYNTAX_BAD="$SYNTAX_BAD ${f#$ROOT/}"
done
if [[ -z "$SYNTAX_BAD" ]]; then
  ok "hygiene z: bash -n passes on every shell file in templates, scripts, and test"
else
  bad "hygiene z: bash -n passes on every shell file in templates, scripts, and test" \
      "syntax errors in:$SYNTAX_BAD"
fi

# aa. no literal em-dash byte anywhere in the shipped surface. Scoped to what
# rule 1 governs forward: the plugin tree, the edition, the READMEs, and this
# suite. Historical editions and journals keep theirs by design and are not
# part of the publishable set. The public README by its source name (spec 0192, item 3): the
# export carries no publish/, and its prose gate refuses an em-dash in the shipped copy.
SURFACE="setlist.md publish/README.public.md .claude-plugin skills templates scripts test .github"
EM_HITS=""
EM_FILES=""
if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  EM_FILES="$(cd "$ROOT" && git ls-files -- $SURFACE 2>/dev/null || true)"
fi
# An export staged into a fresh clone is a git work tree whose files are not
# tracked yet, so ls-files returns nothing and this check would pass having
# scanned zero bytes. Fall back to the filesystem, and treat an empty list as
# a failure: a hygiene check that silently covers nothing is the same defect
# class as a gate that silently allows everything.
if [[ -z "$EM_FILES" ]]; then
  EM_FILES="$(cd "$ROOT" && find $SURFACE -type f 2>/dev/null || true)"
fi
EM_COUNT=0
[[ -n "$EM_FILES" ]] && EM_COUNT="$(printf '%s\n' "$EM_FILES" | grep -c .)"
while IFS= read -r f; do
  [[ -n "$f" && -f "$ROOT/$f" ]] || continue
  # The suite's own fixture builds the character at runtime from an octal
  # escape; the literal byte must appear in no tracked file.
  if LC_ALL=C grep -q "$EMDASH" "$ROOT/$f" 2>/dev/null; then
    EM_HITS="$EM_HITS $f"
  fi
done <<EOF
$EM_FILES
EOF
if [[ "$EM_COUNT" -lt 20 ]]; then
  bad "hygiene aa: no literal em-dash byte in the shipped surface" \
      "only $EM_COUNT files were scanned; the surface is far larger, so this check covered almost nothing"
elif [[ -z "$EM_HITS" ]]; then
  ok "hygiene aa: no literal em-dash byte across $EM_COUNT files in the shipped surface"
else
  bad "hygiene aa: no literal em-dash byte in the shipped surface" "found in:$EM_HITS"
fi

# =============================================================================
# 1.0.3: the refresh checks the settings WIRING it cannot copy. Two of this
# release's fixes live in .claude/settings.json (the write-tool matcher
# set and the per-hook timeouts), and that file holds the instance's own
# permissions and model settings, so the script must not rewrite it. The
# failure to avoid is a refresh that copies hook bytes, records the new
# version, exits 0, and leaves two fixes inert while reporting success.
# =============================================================================

INST="$WORK/inst-wiring-matcher"
instance_fixture "$INST" 1.0.0 stale-matcher
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "wiring a: a report names the stale matcher" 0 "NotebookEdit"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring b: applying over a stale matcher exits INCOMPLETE, not 0" 3 "INCOMPLETE" "NotebookEdit"
# The hooks must still have landed: incomplete is not the same as refused.
if cmp -s "$HOOKS/scope-hook.sh" "$INST/.claude/hooks/scope-hook.sh"; then
  ok "wiring c: an incomplete refresh still refreshed the hook bytes"
else
  bad "wiring c: an incomplete refresh still refreshed the hook bytes" "scope-hook.sh was not copied"
fi
if [[ "$(jq -r '.plugin.version // empty' "$INST/.claude/sdd.json")" == "$PLUGIN_VERSION" ]]; then
  ok "wiring d: an incomplete refresh still recorded the plugin version"
else
  bad "wiring d: an incomplete refresh still recorded the plugin version" "version not recorded"
fi

INST="$WORK/inst-wiring-timeouts"
instance_fixture "$INST" 1.0.0 no-timeouts
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring e: hook entries with no timeout exit INCOMPLETE" 3 "timeout"

INST="$WORK/inst-wiring-missing"
instance_fixture "$INST" 1.0.0 missing
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring f: a missing settings.json exits INCOMPLETE" 3 "missing entirely"

# And current wiring must NOT trip it: a check that fires on everything is a
# check people learn to ignore.
INST="$WORK/inst-wiring-ok"
instance_fixture "$INST" 1.0.0 current
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring g: current wiring refreshes completely and exits 0" 0 "files this plugin delivers here"

# The same current wiring read through a jq that receives its arguments as Git for Windows hands
# them to a native program (spec 0237, part W): an argument that begins with one slash and names
# no existing file or directory arrives as a Windows path under the install root, the prefix the
# guest printed. A real path is passed as it is, since there the conversion keeps the place it
# names. Red on every platform while the wiring check hands jq a slash-led value that is not a path.
MSYS_JQ_DIR="$WORK/msys-jq"; mkdir -p "$MSYS_JQ_DIR"
MSYS_JQ_REAL="$(command -v jq)"
cat > "$MSYS_JQ_DIR/jq" <<SHIM
#!/usr/bin/env bash
a=()
for x in "\$@"; do
  case "\$x" in
    //*) a+=("\$x") ;;
    /*) if [[ -e "\$x" || -e "\$(dirname "\$x")" && "\$(dirname "\$x")" != / ]]; then a+=("\$x"); else a+=("C:/Program Files/Git\$x"); fi ;;
    *) a+=("\$x") ;;
  esac
done
exec "$MSYS_JQ_REAL" "\${a[@]}"
SHIM
chmod +x "$MSYS_JQ_DIR/jq"
INST="$WORK/inst-wiring-msys"
instance_fixture "$INST" 1.0.0 current
run_script env PATH="$MSYS_JQ_DIR:$PATH" bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring g2 (0237 W): current wiring read through a jq that gets slash-led values as Git for Windows passes them still refreshes completely and exits 0" 0 "files this plugin delivers here"
fi; shard_region_end
# <<< SHARD-END plugin-version-02

# =============================================================================
# >>> SHARD-BEGIN refresh-wiring cost=30
if shard_region refresh-wiring; then
# 1.0.4: the wiring check reads STRUCTURE, not text. Both directions, from two
# field reviews of the shipped 1.0.3: it must not fire on hooks the project
# owns, and it must not be defeated by JSON formatting.
# =============================================================================

# A project's own hooks are none of this check's business. A prettier hook with
# no timeout produced a permanent INCOMPLETE in 1.0.3 that no edit to Setlist's
# wiring could clear, because the demanded fix was editing someone else's hook.
INST="$WORK/inst-foreign-hook"
instance_fixture "$INST" 1.0.0 current
jq '.hooks.PostToolUse=[{matcher:"Write",hooks:[{type:"command",command:"npx prettier --write"}]}]' \
  "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring h: a foreign hook with no timeout does NOT make the refresh incomplete" 0 "files this plugin delivers here"

# THE SAME CASE IN ITS REAL SHAPE (1.0.7, F23). The fixture above puts the
# foreign hook's command at `npx prettier --write`, which is not a path into
# .claude/hooks/ at all, so it was excluded by the one condition 1.0.4's
# selector actually tested. A project hook LIVING WHERE PROJECT HOOKS LIVE was
# never tried, and that is the case that still failed: the selector matched the
# directory, so .claude/hooks/prettier.sh counted as Setlist's, and its missing
# timeout produced an exit 3 no edit to Setlist's wiring could clear.
#
# A fixture that cannot express a finding is not evidence against it. This case
# carried the name of the defect for three releases while testing the one
# spelling that already worked.
INST="$WORK/inst-foreign-hook-in-dir"
instance_fixture "$INST" 1.0.0 current
printf '#!/usr/bin/env bash\nexit 0\n' > "$INST/.claude/hooks/prettier.sh"
chmod +x "$INST/.claude/hooks/prettier.sh"
jq '.hooks.PostToolUse=[{matcher:"Write",hooks:[{type:"command",command:"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/prettier.sh"}]}]' \
  "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring h2: a foreign hook INSIDE .claude/hooks/ is still not Setlist's" 0 "files this plugin delivers here"
if printf '%s' "$SCRIPT_OUT" | grep -q prettier; then
  bad "wiring h2: the report must not name a hook the project owns" \
      "prettier.sh was named as a Setlist entry: $SCRIPT_OUT"
else
  ok "wiring h2: the report does not name the project's own hook"
fi

# A SETTINGS FILE THAT TURNS EVERY HOOK OFF (spec 0220, fix round 8, the fifth leg's F5). With
# `"disableAllHooks": true` Claude Code runs none of the file's hooks, and the check certified the
# entries beside it as wired. d1: every stamped hook is named NOT WIRED, the key named, --apply exit 3.
# d2, the control: the key false certifies as before.
for DAH in true false; do
  INST="$WORK/inst-disable-all-$DAH"
  instance_fixture "$INST" 1.0.0 current
  jq --argjson v "$DAH" '.disableAllHooks = $v' "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
  run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
  DAH_LIST="$(printf '%s' "$SCRIPT_OUT" | grep -A1 'NOT WIRED IN A WAY' | tail -n1)"
  if [[ "$DAH" == true ]]; then
    if [[ "$SCRIPT_RC" -eq 3 ]] && printf '%s' "$SCRIPT_OUT" | grep -q 'disableAllHooks' \
       && grep -q 'bypass-deny.sh' <<< "$DAH_LIST" && grep -q 'scope-hook.sh' <<< "$DAH_LIST" && grep -q 'stop-hook.sh' <<< "$DAH_LIST"; then
      ok "wiring d1: a settings file with disableAllHooks true reports every stamped hook NOT WIRED, names the key, and --apply exits 3"
    else
      bad "wiring d1: a settings file with disableAllHooks true reports every stamped hook NOT WIRED, names the key, and --apply exits 3" "rc=$SCRIPT_RC list=[$DAH_LIST]: $(printf '%s' "$SCRIPT_OUT" | grep -iE 'NOT WIRED|disableAll|refreshed' | head -3 | tr '\n' ' ' | cut -c1-260)"
    fi
  else
    expect_script "wiring d2: the same file with disableAllHooks false certifies as before" 0 "files this plugin delivers here"
  fi
done

# THE HOOKS MUST BE WIRED AT ALL (1.0.7, B5/F5): the two-gate case that stood here
# left with the gates in 2.8.0 (spec 0144). The same property for the hook that
# replaced their one deny is region bypass-deny-0143's last wiring case: an entry
# deleted outright is named NOT WIRED under --apply.

# =============================================================================
# 1.0.8 (leg 4, F2): WIRED MEANS THIS INSTANCE'S FILE, NOT A FILE WITH THAT NAME.
#
# The predicate above was tightened on 2026-07-28 from a bare substring match to
# an anchored pattern, and the anchored pattern still asked about SHAPE:
#
#   ^[^ ]*/[.]claude/hooks/<name>[.]sh([^ ]*)?( |$)
#          ^^^^^^                          ^^^^^^^
#          any root                        any suffix
#
# So `close-gate.sh.disabled` was Setlist's close gate, and so was a sibling
# package's copy in a monorepo, and so was one under $HOME or /opt. Renaming a
# hook to `.disabled` is exactly how a person turns a gate off. The instance
# reported zero wiring gaps, --apply exited 0, and printed "the refreshed gates
# bind from the NEXT session onward" about a gate that would never bind.
#
# The 2026-07-28 fix closed the two examples its own comment named (a fork one
# level deeper, a bare mention) and not the class around them. That is the same
# stop-at-the-example error as the heading-depth range in the report checker,
# twice in two days, which is why these cases are written as a LOOP OVER THE SET
# rather than as the two spellings a finding happened to report.
#
# The upgrade path is the one surface a user cannot check by hand, and its whole
# purpose since 1.0.7 is to notice a disarmed instance.
rewire() { # rewire <settings.json> <hook-name> <new-command-string>
  # The spelling reaches the file as typed (spec 0179): MSYS rewrites a path-shaped argument it
  # hands a native jq, so the value goes with the rewrite off and the file on stdin, never as a
  # path operand the rewrite would then have to convert. No effect off MSYS.
  MSYS2_ARG_CONV_EXCL='*' jq --arg h "$2" --arg c "$3" '
    walk(if type == "object" and has("command") and ((.command // "") | test($h))
         then .command = $c else . end)' < "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# Every spelling below names a file that is NOT the one this script stamps at
# $INSTANCE/.claude/hooks/<name>.sh, so every one must report UNWIRED. Run
# against all four stamped hooks, because a predicate that is right for the
# close gate and wrong for the scope hook is the defect one file over.
for h in scope-hook regrounding-hook stop-hook bypass-deny; do
  for spell in \
    'SUFFIX-disabled|"$CLAUDE_PROJECT_DIR"/.claude/hooks/HOOK.sh.disabled' \
    'SUFFIX-orig|"$CLAUDE_PROJECT_DIR"/.claude/hooks/HOOK.sh.orig' \
    'SUFFIX-wrapper|"$CLAUDE_PROJECT_DIR"/.claude/hooks/HOOK.shell-wrapper' \
    'ROOT-sibling|"$CLAUDE_PROJECT_DIR"/packages/api/.claude/hooks/HOOK.sh' \
    'ROOT-home|$HOME/.claude/hooks/HOOK.sh' \
    'ROOT-vendor|/opt/vendor/.claude/hooks/HOOK.sh' \
    'FORK-deeper|"$CLAUDE_PROJECT_DIR"/.claude/hooks/local/HOOK.sh'
  do
    label="${spell%%|*}"; cmd="${spell#*|}"; cmd="${cmd//HOOK/$h}"
    INST="$WORK/inst-disarm-$h-$label"
    instance_fixture "$INST" 1.0.0 current
    rewire "$INST/.claude/settings.json" "$h" "$cmd"
    run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
    expect_script "disarm $h/$label: a command that does not run this instance's $h.sh is UNWIRED" 3 "$h.sh"
  done
done

# The other direction, which is the one that makes the check usable rather than
# merely strict: every spelling this script actually stamps, plus the literal
# absolute path an instance may legitimately be wired with, must stay WIRED. A
# predicate that reports everything unwired would pass every case above and be
# worthless.
for spell in \
  'quoted-var|"$CLAUDE_PROJECT_DIR"/.claude/hooks/HOOK.sh' \
  'braced-var|${CLAUDE_PROJECT_DIR}/.claude/hooks/HOOK.sh' \
  'quoted-braced|"${CLAUDE_PROJECT_DIR}"/.claude/hooks/HOOK.sh' \
  'bare-var|$CLAUDE_PROJECT_DIR/.claude/hooks/HOOK.sh'
do
  label="${spell%%|*}"; tmpl="${spell#*|}"
  INST="$WORK/inst-armed-$label"
  instance_fixture "$INST" 1.0.0 current
  for h in scope-hook regrounding-hook stop-hook bypass-deny; do
    rewire "$INST/.claude/settings.json" "$h" "${tmpl//HOOK/$h}"
  done
  run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
  expect_script "armed $label: a spelling this script stamps stays WIRED" 0 "files this plugin delivers here"
done

# THE ENUMERATED-SET RESTRICTION IS GONE (spec 0173, item 3; KL10 taken; the Known-limitations
# bullet "The wiring check recognises only the command spellings settings.json.tmpl ships" RETIRED
# in the same commit). This pin read, from 2.4.0 (leg F11) until 0173, that `bash <stamped path>`,
# which genuinely runs the gate, was reported NOT WIRED because the set was the template's
# spellings. The predicate is now the identity of the file the command runs, so it reads WIRED;
# and the residual the other way, a spelling that runs the file and throws its verdict away, which
# the first-word test certified, now reads NOT WIRED. Both directions, red first on 691d2b2.
INST="$WORK/inst-bash-prefix"
instance_fixture "$INST" 1.0.0 current
rewire "$INST/.claude/settings.json" "bypass-deny" 'bash "$CLAUDE_PROJECT_DIR"/.claude/hooks/bypass-deny.sh'
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "0173 wiring a: an interpreter-prefixed spelling that runs the stamped file is WIRED (identity, not spelling)" 0 "files this plugin delivers here"
INST="$WORK/inst-sh-prefix"
instance_fixture "$INST" 1.0.0 current
INST_ABS="$(cd "$INST" && pwd)"
rewire "$INST/.claude/settings.json" "bypass-deny" "sh '$INST_ABS/.claude/hooks/bypass-deny.sh'"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "0173 wiring a2: sh with the single-quoted absolute path runs the stamped file and is WIRED" 0 "files this plugin delivers here"
INST="$WORK/inst-redirect"
instance_fixture "$INST" 1.0.0 current
rewire "$INST/.claude/settings.json" "bypass-deny" '"$CLAUDE_PROJECT_DIR"/.claude/hooks/bypass-deny.sh >/dev/null'
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "0173 wiring b: a spelling that runs the stamped file and discards its stdout is NOT WIRED" 3 "bypass-deny.sh"
INST="$WORK/inst-trailing-arg"
instance_fixture "$INST" 1.0.0 current
rewire "$INST/.claude/settings.json" "bypass-deny" '"$CLAUDE_PROJECT_DIR"/.claude/hooks/bypass-deny.sh --quiet'
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "0173 wiring b2: an argument after the stamped file is not the hook speaking for itself, NOT WIRED" 3 "bypass-deny.sh"
# E-e, ruled in with item 3: the comma-joined matcher the harness accepts. The coverage predicate
# already read it (gsub "," to "|"); the wiring predicate read it as one impossible alternative and
# reported the scope hook NOT WIRED. One normalisation, in both predicates now.
INST="$WORK/inst-comma-matcher"
instance_fixture "$INST" 1.0.0 current
jq 'walk(if type == "object" and has("matcher") and (.matcher == "Write|Edit|MultiEdit|NotebookEdit")
         then .matcher = "Write,Edit,MultiEdit,NotebookEdit" else . end)' \
  "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "0173 wiring e: a comma-joined matcher covering the tools is WIRED, as the coverage predicate reads it" 0 "files this plugin delivers here"
# spec 0173: these cases remove their own fixtures (the mutation pool's tmpfs, see shard 10 region chain-0173)
rm -rf "$WORK/inst-sh-prefix" "$WORK/inst-redirect" "$WORK/inst-trailing-arg" "$WORK/inst-comma-matcher"

# The absolute path of the instance itself, which cannot be templated above
# because it is only known at run time.
INST="$WORK/inst-armed-absolute"
instance_fixture "$INST" 1.0.0 current
INST_ABS="$(cd "$INST" && pwd)"
for h in scope-hook regrounding-hook stop-hook bypass-deny; do
  rewire "$INST/.claude/settings.json" "$h" "$INST_ABS/.claude/hooks/$h.sh"
done
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "armed absolute: this instance's own absolute path stays WIRED" 0 "files this plugin delivers here"
# The same entries in the drive spelling settings.json carries on Windows (C:/...), where the
# refresh must certify them too (spec 0179). Driven under MSYS or Cygwin, where the spelling exists.
case "${OSTYPE:-}" in
  msys*|cygwin*)
    INST="$WORK/inst-armed-drive"
    instance_fixture "$INST" 1.0.0 current
    # The LONG drive spelling (-l): under the CI runner's service account, cygpath -m printed the 8.3
    # short form (C:/WINDOWS/SERVIC~1/NETWOR~1/...; spec 0180, E-j, read from this case's diagnostic),
    # a spelling no Setlist writer produces and the wiring reader reads as not one plain file (E-f).
    INST_DRIVE="$(cygpath -m -l "$INST")"
    for h in scope-hook regrounding-hook stop-hook bypass-deny; do
      rewire "$INST/.claude/settings.json" "$h" "$INST_DRIVE/.claude/hooks/$h.sh"
    done
    run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
    # What the refresh's wiring test compares, printed only when the case fails (spec 0180, 0179's
    # E-j: red under the CI runner's service account only, and its whole report named no cause).
    if [[ "$SCRIPT_RC" -ne 0 ]]; then
      ad_f="$INST_DRIVE/.claude/hooks/scope-hook.sh"; ad_t="$INST/.claude/hooks/scope-hook.sh"
      SCRIPT_OUT="$SCRIPT_OUT
    diag: INST=[$INST] drive=[$INST_DRIVE] TMPDIR=[${TMPDIR:-}] TEMP=[${TEMP:-}] pwd -P=[$(cd "$INST" && pwd -P)] cygpath -w=[$(cygpath -w "$INST")]
    diag: -e drive=$([[ -e "$ad_f" ]] && echo yes || echo no) -e posix=$([[ -e "$ad_t" ]] && echo yes || echo no) -ef=$([[ "$ad_f" -ef "$ad_t" ]] && echo yes || echo no) ls drive: $(ls -la "$ad_f" 2>&1 | head -n1)
    diag: the wired command: $(jq -r '.hooks.PreToolUse[]?.hooks[]?.command' "$INST/.claude/settings.json" 2>&1 | head -n2 | tr '\n' '|')"
    fi
    expect_script "armed drive: this instance's own absolute path in the C:/ spelling stays WIRED" 0 "files this plugin delivers here"
    rm -rf "$INST" ;;
  *) skip "armed drive: SKIPPED BY NAME, the C:/ spelling exists only under MSYS or Cygwin (OSTYPE=${OSTYPE:-unset})" ;;
esac

# And an entry that is not a command hook does not run a command however its
# string reads, so it cannot arm a gate.
INST="$WORK/inst-disarm-type"
instance_fixture "$INST" 1.0.0 current
jq 'walk(if type == "object" and has("command") and ((.command // "") | test("bypass-deny"))
         then .type = "output" else . end)' \
  "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "disarm type: an entry whose type is not 'command' does not arm the bypass deny" 3 "bypass-deny.sh"

# grep -c counts LINES. Against a minified settings.json (Claude Code rewrites
# this file when a user toggles config) four entries carrying one timeout read
# as "1 and 1" in 1.0.3, balanced, and the refresh exited 0 over three untimed
# hooks: a check that could not evaluate its predicate passing as clean.
INST="$WORK/inst-minified"
instance_fixture "$INST" 1.0.0 current
jq -c '(.hooks.PreToolUse[1].hooks[]|.timeout) |= null | del(.hooks.PreToolUse[1].hooks[].timeout)' \
  "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
assert_true "wiring i0: the fixture really is minified and really is short a timeout" \
  "the fixture is not one line, or carries every timeout, so case i proves nothing" \
  test "$(wc -l < "$INST/.claude/settings.json")" -le 1
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring i: a minified settings.json short a timeout is still caught" 3 "timeout"
expect_script "wiring i2: and the report NAMES the offending entries" 3 "bypass-deny.sh"

# A foreign hook that merely MENTIONS NotebookEdit must not mask a stale scope
# matcher: 1.0.3 grepped the whole file for the token.
INST="$WORK/inst-masked-matcher"
instance_fixture "$INST" 1.0.0 stale-matcher
jq '.hooks.PostToolUse=[{matcher:"NotebookEdit",hooks:[{type:"command",command:"echo x",timeout:5}]}]' \
  "$INST/.claude/settings.json" > "$INST/t" && mv "$INST/t" "$INST/.claude/settings.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring j: a foreign hook naming NotebookEdit does not mask a stale scope matcher" 3 "Write|Edit"

# THE SCOPE-MATCHER CERTIFICATION, AS COVERAGE (F3 with V19-F5 and V19-F10, and
# F5's three spellings). One block, because they are one function and three
# separate repairs to one predicate is how the second reintroduces the first.
#
# Watched RED first, every subject, on the pre-fix bytes: the substring test
# certified `Write|Edit|MultiEdit|NotebookEditor` and `Write|NotebookEdit` CLEAN,
# `| first` reported a two-entry instance whose union covers everything as
# unwired, and all three match-all spellings were read as covering nothing.
# The comma case "passed" before the fix for the WRONG reason (the substring
# search found the token inside it), which is F3 in one line.
sm_settings() { # sm_settings <matcher-json>... -> a settings.json body
  local entries="" m
  for m in "$@"; do
    [[ -n "$entries" ]] && entries="$entries,"
    entries="$entries{\"matcher\":$m,\"hooks\":[{\"type\":\"command\",\"command\":\"\$CLAUDE_PROJECT_DIR/.claude/hooks/scope-hook.sh\",\"timeout\":10}]}"
  done
  printf '{"hooks":{"PreToolUse":[%s],"SessionStart":[]}}' "$entries"
}
# TWO PREDICATES, READ SEPARATELY (RC3-2026 F7, the 2.4.1 leg; fixed 2026-09-04,
# spec 0130). The classifier below was one line-oriented grep for 'scope hook'
# followed by a gap word, and the UNWIRED block puts the hook NAMES on the line
# AFTER 'NOT WIRED IN A WAY', so no line ever carried both and the comma case
# passed having evaluated nothing: the coverage reader normalises a comma, the
# UNWIRED reader does not (KL10, a documented boundary), and this assertion
# could see only the first. Now each case states BOTH expectations: the
# COVERAGE verdict from the coverage messages, and the WIRED verdict from the
# hook list the UNWIRED block prints. Watched red first by asking the comma
# spelling for WIRED on the shipped bytes, which the old classifier could not
# have refused.
sm_case() { # sm_case <label> <want-coverage: GAP|CLEAN> <want-wired: WIRED|UNWIRED> <matcher-json>...
  local label="$1" want="$2" want_wired="$3"; shift 3
  local inst="$WORK/inst-sm"; rm -rf "$inst"
  instance_fixture "$inst" 1.0.0 current
  sm_settings "$@" > "$inst/.claude/settings.json"
  run_script bash "$SCRIPTS/refresh-instance.sh" "$inst"
  local got got_wired unwired_list
  if printf '%s' "$SCRIPT_OUT" | grep -qiE 'scope hook.*(does not cover|do not cover|not wired|could not be)'; then got=GAP; else got=CLEAN; fi
  # The UNWIRED list is the line after 'NOT WIRED IN A WAY'; scope-hook.sh in it
  # is the fact the old grep could never see.
  unwired_list="$(printf '%s' "$SCRIPT_OUT" | grep -A1 'NOT WIRED IN A WAY' | tail -n1)"
  case "$unwired_list" in *scope-hook.sh*) got_wired=UNWIRED ;; *) got_wired=WIRED ;; esac
  if [[ "$got" == "$want" && "$got_wired" == "$want_wired" ]]; then
    ok "scope coverage [$label]: coverage $got, scope hook $got_wired"
  else
    bad "scope coverage [$label]" \
        "wanted coverage $want and scope hook $want_wired, measured coverage $got and scope hook $got_wired. Coverage is judged over Write/Edit/MultiEdit/NotebookEdit, taking the UNION of every entry that runs the scope hook, with a catch-all treated as match-all and a comma treated as a pipe; WIRED is read from the hook list the UNWIRED block prints."
  fi
}
sm_case "a matcher CONTAINING the token but covering nothing" GAP   WIRED   '"Write|Edit|MultiEdit|NotebookEditor"'
sm_case "a matcher missing Edit and MultiEdit"                GAP   WIRED   '"Write|NotebookEdit"'
sm_case "control: the correct matcher certifies clean"      CLEAN WIRED   '"Write|Edit|MultiEdit|NotebookEdit"'
sm_case "two entries whose UNION covers everything"         CLEAN WIRED   '"Write|Edit"' '"MultiEdit|NotebookEdit"'
sm_case "match-all *"                                       CLEAN WIRED   '"*"'
sm_case "match-all empty"                                   CLEAN WIRED   '""'
sm_case "match-all absent"                                  CLEAN WIRED   'null'
# KL10, pinned in its documented direction until spec 0173: the coverage reader
# normalised the comma and certified coverage while the UNWIRED reader did not and
# reported the scope hook unwired. KL10's fix landed in 0173 (item 3, E-e ruled
# in): both readers normalise the comma, this reads WIRED, and the expectation moved
# with the bullet, which retired in the same commit.
sm_case "the comma spelling"                                CLEAN WIRED   '"Write,Edit,MultiEdit,NotebookEdit"'
sm_case "control: no scope-hook entry at all is a gap"        GAP   UNWIRED

# F10: the advisory backup notice ends its own line. It was printed without a
# trailing newline at two call sites, so the one line telling an operator a
# foreign file was replaced was glued onto the success line.
if grep -qE "printf 'refresh-instance\.sh: %s' " "$SCRIPTS/refresh-instance.sh"; then
  bad "F10: the advisory backup notice ends with a newline" \
      "a call site still prints it without one, so the notice is glued to the next line"
else
  ok "F10: the advisory backup notice ends with a newline"
fi

# Unparseable settings cannot be evaluated, so they are named, never assumed.
INST="$WORK/inst-badjson"
instance_fixture "$INST" 1.0.0 current
printf '{ "hooks": \n' > "$INST/.claude/settings.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "wiring k: settings.json that does not parse is reported, not guessed at" 3 "does not parse"

# --- THE REFRESH RECORDS THE AUDIT'S BASELINE (spec 0157) ---------------------
#
# An instance whose .claude/sdd.json predates its .githooks/ is refused at every
# push, forever, because the audit's default baseline is the stamp and every
# merge between the two was made when no hook existed to record a completion.
# The refresh is the one moment that knows both dates, so it is where the
# baseline is recorded: in the same jq write that records the plugin version, so
# it lands in the migration commit /setlist:upgrade makes.

bl_instance() { # bl_instance <dir> <mode: delivered|fresh> [merges]
  local d="$1" mode="$2" merges="${3:-3}" i
  instance_fixture "$d" 1.0.9 current
  mkdir -p "$d/src" "$d/specs"
  git_init "$d"
  printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$d/specs/STATUS.md"
  git -C "$d" add -A >/dev/null 2>&1
  git -C "$d" -c core.hooksPath=/dev/null commit -qm "stamp" >/dev/null 2>&1
  for ((i = 1; i <= merges; i++)); do
    git -C "$d" checkout -q -b "work/$i" 2>/dev/null
    printf 'feature %s\n' "$i" >> "$d/src/f.js"
    git -C "$d" add -A >/dev/null 2>&1
    git -C "$d" -c core.hooksPath=/dev/null commit -qm "work $i" >/dev/null 2>&1
    git -C "$d" checkout -q main 2>/dev/null
    git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff -m "Merge work/$i" "work/$i" >/dev/null 2>&1
  done
  if [[ "$mode" == "delivered" ]]; then
    mkdir -p "$d/.githooks"
    cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" \
       "$ROOT/templates/git-hooks/pre-push" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$d/.githooks/"
    chmod +x "$d/.githooks/pre-commit" "$d/.githooks/pre-merge-commit" "$d/.githooks/pre-push"
    git -C "$d" add -A >/dev/null 2>&1
    git -C "$d" -c core.hooksPath=/dev/null commit -qm "deliver the git-hooks boundary" >/dev/null 2>&1
    git -C "$d" config core.hooksPath .githooks
    git -C "$d" config merge.ff false
  fi
}
bl_id_of() { jq -r '.audit.baseline // "none"' "$1/.claude/sdd.json"; }
bl_added_pre_push() { git -C "$1" log --root --diff-filter=A --format=%H -- .githooks/pre-push | tail -n1; }

# d0 (spec 0164, fix round 2, F20 of the 2.10.0 leg): NO HEAD FALLBACK. The
# writer used to fall back to HEAD when the recorded trunk did not resolve as a
# local branch and call the result "this trunk's tip": run from a spec branch in
# such a clone it wrote that branch's head, and every later push from the trunk
# was refused by name. Red watched on the pre-fix bytes: "would be recorded as
# <the spec branch's head>, this trunk's tip".
BLX="$WORK/inst-baseline-notrunk"
rm -rf "$BLX"; mkdir -p "$BLX/src" "$BLX/specs" "$BLX/.githooks"
git_init "$BLX"; sdd_json "$BLX"
blx_tmp="$(jq '.trunk = "trunk-renamed"' "$BLX/.claude/sdd.json")" && printf '%s\n' "$blx_tmp" > "$BLX/.claude/sdd.json"
printf '| Num | Title | Status |\n| --- | --- | --- |\n' > "$BLX/specs/STATUS.md"
git -C "$BLX" add -A >/dev/null 2>&1 && git -C "$BLX" commit -qm stamp >/dev/null 2>&1
git -C "$BLX" checkout -q -b spec/0007-up
printf 'work\n' > "$BLX/src/w.js"
git -C "$BLX" add -A >/dev/null 2>&1 && git -C "$BLX" commit -qm work >/dev/null 2>&1
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLX"
if [[ "$(bl_id_of "$BLX")" == "none" ]]; then
  ok "0164 refresh d0a: with the recorded trunk absent from this clone, NO baseline is written"
else
  bad "0164 refresh d0a: with the recorded trunk absent from this clone, NO baseline is written" \
      "recorded '$(bl_id_of "$BLX")' (the branch this refresh ran on), which would refuse every later push from the trunk"
fi
case "$SCRIPT_OUT" in
  *"trunk-renamed"*) ok "0164 refresh d0b: the report names the branch it looked for and could not find" ;;
  *) bad "0164 refresh d0b: the report names the branch it looked for and could not find" "no trunk name in the note: ${SCRIPT_OUT:-<empty>}" ;;
esac

# d0c (spec 0164, fix round 2, F21 of the 2.10.0 leg): THE TWO READERS ASK ONE
# QUESTION, which is the agreement claim this file's reader states in words. The
# audit refuses a PRESENT baseline that is not a string (SLH-BASELINE-MALFORMED,
# pinned in shard 06 as "0164 baseline e2" over false, null, 0 and []), so this
# reader must read that value as PRESENT and leave it alone. Red watched on the
# pre-fix bytes, whose `// empty` read JSON false as "no key": the refresh
# OVERWROTE the declaration with a commit id, writing a second frame beside one
# the audit was refusing.
BLF="$WORK/inst-baseline-nonstring"; bl_instance "$BLF" delivered
blf_tmp="$(jq '.audit = {"baseline": false}' "$BLF/.claude/sdd.json")" && printf '%s\n' "$blf_tmp" > "$BLF/.claude/sdd.json"
git -C "$BLF" add -A >/dev/null 2>&1
git -C "$BLF" -c core.hooksPath=/dev/null commit -qm "declare a non-string baseline" >/dev/null 2>&1
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLF"
if [[ "$(jq -c '.audit' "$BLF/.claude/sdd.json")" == '{"baseline":false}' ]]; then
  ok "0164 refresh d0c: a present non-string baseline reads as PRESENT here as it does in the audit, so no second frame is written"
else
  bad "0164 refresh d0c: a present non-string baseline reads as PRESENT here as it does in the audit, so no second frame is written" \
      "the audit block reads $(jq -c '.audit' "$BLF/.claude/sdd.json"), so this refresh wrote beside a declaration the audit refuses"
fi

# d1: the songbook's shape. The hooks arrived in a commit of their own, long
# after the stamp, and no key has ever been written.
BLI="$WORK/inst-baseline-delivered"; bl_instance "$BLI" delivered
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLI"
if [[ "$(bl_id_of "$BLI")" == "$(bl_added_pre_push "$BLI")" ]]; then
  ok "0157 refresh d1: the refresh records audit.baseline at the commit that ADDED .githooks/pre-push"
else
  bad "0157 refresh d1: the refresh records audit.baseline at the commit that ADDED .githooks/pre-push" \
      "recorded '$(bl_id_of "$BLI")', wanted '$(bl_added_pre_push "$BLI")': ${SCRIPT_OUT:-<empty>}"
fi
case "$SCRIPT_OUT" in
  *"audit.baseline"*) ok "0157 refresh d2: the boundary block REPORTS the key it wrote" ;;
  *) bad "0157 refresh d2: the boundary block REPORTS the key it wrote" "no audit.baseline line: ${SCRIPT_OUT:-<empty>}" ;;
esac
# and the instance the audit refused before now reads clean, which is the whole point
run_script bash "$SCRIPTS/trunk-audit.sh" "$BLI"
expect_script "0157 refresh d3: after the refresh the same instance audits CLEAN, where the default refuses it" 0 "0 violations" "(declared)"

# d4: NEVER OVERWRITTEN. A second refresh leaves the declaration alone, and so
# does a value a person put there by hand.
BL_FIRST="$(bl_id_of "$BLI")"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLI"
if [[ "$(bl_id_of "$BLI")" == "$BL_FIRST" ]]; then
  ok "0157 refresh d4: a second refresh does not rewrite a baseline that is already recorded"
else
  bad "0157 refresh d4: a second refresh does not rewrite a baseline that is already recorded" \
      "the value moved from '$BL_FIRST' to '$(bl_id_of "$BLI")'"
fi
BL_HAND="$(git -C "$BLI" rev-parse main)"
jq --arg b "$BL_HAND" '.audit.baseline = $b' "$BLI/.claude/sdd.json" > "$BLI/t" && mv "$BLI/t" "$BLI/.claude/sdd.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLI"
if [[ "$(bl_id_of "$BLI")" == "$BL_HAND" ]]; then
  ok "0157 refresh d5: a hand-recorded baseline is a declaration the refresh reports and leaves"
else
  bad "0157 refresh d5: a hand-recorded baseline is a declaration the refresh reports and leaves" \
      "the refresh rewrote it to '$(bl_id_of "$BLI")'"
fi

# d6: a FIRST delivery: nothing in history added .githooks/pre-push, so the
# baseline is the trunk's tip, which the migration commit will descend from.
BLF="$WORK/inst-baseline-fresh"; bl_instance "$BLF" fresh
BLF_TIP="$(git -C "$BLF" rev-parse main)"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLF"
if [[ "$(bl_id_of "$BLF")" == "$BLF_TIP" ]]; then
  ok "0157 refresh d6: on a FIRST delivery the baseline recorded is the trunk tip the migration commit will descend from"
else
  bad "0157 refresh d6: on a FIRST delivery the baseline recorded is the trunk tip the migration commit will descend from" \
      "recorded '$(bl_id_of "$BLF")', wanted '$BLF_TIP': ${SCRIPT_OUT:-<empty>}"
fi

# d7: REPORT MODE promises exactly what apply does, and writes nothing.
BLR2="$WORK/inst-baseline-report"; bl_instance "$BLR2" delivered
run_script bash "$SCRIPTS/refresh-instance.sh" "$BLR2"
case "$SCRIPT_OUT" in
  *"audit.baseline"*) ok "0157 refresh d7: report mode names the baseline it would record" ;;
  *) bad "0157 refresh d7: report mode names the baseline it would record" "no audit.baseline line: ${SCRIPT_OUT:-<empty>}" ;;
esac
if [[ "$(bl_id_of "$BLR2")" == "none" ]]; then
  ok "0157 refresh d8: report mode writes nothing"
else
  bad "0157 refresh d8: report mode writes nothing" "it recorded '$(bl_id_of "$BLR2")'"
fi

# d9: a key that FAILS the audit's own tests is reported as a finding, with the
# value the refresh would write, and is still not overwritten: a declaration is
# the declarer's, and this script reports rather than deciding for them.
jq '.audit.baseline = "main"' "$BLR2/.claude/sdd.json" > "$BLR2/t" && mv "$BLR2/t" "$BLR2/.claude/sdd.json"
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLR2"
if [[ "$(bl_id_of "$BLR2")" == "main" ]] \
   && printf '%s' "$SCRIPT_OUT" | grep -q "$(bl_added_pre_push "$BLR2")"; then
  ok "0157 refresh d9: a malformed baseline is reported with the value this refresh would write, and left as the instance declared it"
else
  bad "0157 refresh d9: a malformed baseline is reported with the value this refresh would write, and left as the instance declared it" \
      "key now '$(bl_id_of "$BLR2")': ${SCRIPT_OUT:-<empty>}"
fi

# d10: below the top the hook set arrives (spec 0227, E2), and the baseline follows the delivery (E5): the
# trunk's tip, as at a first delivery in a main worktree; only the settings are skipped.
BLS2="$WORK/inst-baseline-skip"; rm -rf "$BLS2"; mkdir -p "$BLS2"; git_init "$BLS2"
instance_fixture "$BLS2/sub" 1.0.9 current
git -C "$BLS2" add -A >/dev/null 2>&1
git -C "$BLS2" commit -qm "the instance sits below this repository's top" >/dev/null 2>&1
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLS2/sub"
if [[ "$(bl_id_of "$BLS2/sub")" == "$(git -C "$BLS2" rev-parse main)" ]]; then
  ok "0157 refresh d10: an instance below the worktree top gets the hook set and the baseline with it, the trunk's tip"
else
  bad "0157 refresh d10: an instance below the worktree top gets the hook set and the baseline with it, the trunk's tip" \
      "it recorded '$(bl_id_of "$BLS2/sub")', the trunk's tip is $(git -C "$BLS2" rev-parse main)"
fi

# d11: the write is VALIDATED by the same read-back that validates the version.
if grep -q 'audit.baseline' "$SCRIPTS/refresh-instance.sh" \
   && grep -q '\.\[0\]\.audit\.baseline' "$SCRIPTS/refresh-instance.sh"; then
  ok "0157 refresh d11: the rewritten sdd.json is read back for the baseline it claims to record, not only for the version"
else
  bad "0157 refresh d11: the rewritten sdd.json is read back for the baseline it claims to record, not only for the version" \
      "the validation expression does not name .audit.baseline, so a jq that wrote something else would pass"
fi
# d12 (spec 0235, row 45c): the gates read-back in the form the directory reads clean, the same decision in
# other words. The old and the new expression give the same verdict on the inputs the check distinguishes
# (three strings pass; a number in one refuses; a missing key refuses), and the refresh carries the new one.
G45_OLD='([.[0].gates.commit, .[0].gates.close, .[0].gates.push] | map(type == "string") | all)'
G45_NEW='all(.[0].gates.commit, .[0].gates.close, .[0].gates.push; type == "string")'
G45_BAD=""
for G45_CASE in 'true [{"gates":{"commit":"","close":"x","push":"y"}}]' 'false [{"gates":{"commit":"","close":1,"push":"y"}}]' 'false [{"gates":{"commit":"","close":"x"}}]'; do
  G45_WANT="${G45_CASE%% *}"; G45_IN="${G45_CASE#* }"
  G45_O="$(jq -c "$G45_OLD" <<< "$G45_IN" 2>&1)"; G45_N="$(jq -c "$G45_NEW" <<< "$G45_IN" 2>&1)"
  [[ "$G45_O" == "$G45_WANT" && "$G45_N" == "$G45_WANT" ]] || G45_BAD="$G45_BAD [$G45_IN: old $G45_O, new $G45_N, want $G45_WANT]"
done
if [[ -z "$G45_BAD" ]] && grep -qF "$G45_NEW" "$SCRIPTS/refresh-instance.sh" && ! grep -qF "$G45_OLD" "$SCRIPTS/refresh-instance.sh"; then
  ok "0235 refresh d12: the gates read-back gives the old verdicts in the new form (three strings pass, a number or a missing key refuses)"
else
  bad "0235 refresh d12: the gates read-back gives the old verdicts in the new form (three strings pass, a number or a missing key refuses)" \
      "${G45_BAD:-the verdicts agree, but refresh-instance.sh does not carry the new form alone}"
fi

# --- SD12: the CODEOWNERS note tests COVERAGE, not one spelling --------------
#
# The note said a file "does not name the fourth protected path /.github/" by
# grepping one spelling, so a strictly BROADER rule (.github/**) was reported as
# missing and an OWNERLESS /.github/ line silenced it. Both directions are the
# wrong answer: the question is whether a change under .github/ requires an
# owner's review, which is a coverage question about the LAST matching line.
co_note_fires() { # co_note_fires <dir> <codeowners-body> -> 0 when the note fires
  local d="$1" body="$2"
  mkdir -p "$d/.github"
  printf '%s' "$body" > "$d/.github/CODEOWNERS"
  run_script bash "$SCRIPTS/refresh-instance.sh" "$d"
  case "$SCRIPT_OUT" in *"fourth protected path"*) return 0 ;; esac
  return 1
}
BLC2="$WORK/inst-codeowners-0157"; bl_instance "$BLC2" delivered
for COV in '/.github/ @owner' '.github/ @owner' '/.github/** @owner' '.github/** @owner' '/.github @owner' '* @owner'; do
  if co_note_fires "$BLC2" "/.githooks/ @owner
$COV
"; then
    bad "0157 SD12: a CODEOWNERS line covering .github/ with an owner ($COV) suppresses the note" \
        "the note fired on a file that covers the path: ${SCRIPT_OUT:-<empty>}"
  else
    ok "0157 SD12: a CODEOWNERS line covering .github/ with an owner ($COV) suppresses the note"
  fi
done
for UNCOV in '/.github/' '.github/**' '/.github/workflows/ @owner' '# /.github/ @owner' '/docs/ @owner'; do
  if co_note_fires "$BLC2" "/.githooks/ @owner
$UNCOV
"; then
    ok "0157 SD12: a line that does not cover .github/ under an owner ($UNCOV) still gets the note"
  else
    bad "0157 SD12: a line that does not cover .github/ under an owner ($UNCOV) still gets the note" \
        "the note was suppressed by a line that leaves the path unowned: ${SCRIPT_OUT:-<empty>}"
  fi
done
# The LAST matching line wins in CODEOWNERS, so a broad owner followed by an
# ownerless narrow line leaves the path unowned, and the note must say so.
if co_note_fires "$BLC2" "/.githooks/ @owner
* @owner
/.github/
"; then
  ok "0157 SD12: an ownerless line AFTER a broad one leaves .github/ unowned, and the note fires"
else
  bad "0157 SD12: an ownerless line AFTER a broad one leaves .github/ unowned, and the note fires" \
      "the reader took the earlier match: ${SCRIPT_OUT:-<empty>}"
fi

# --- SD2: the foreign-layer refusal names the case it is actually looking at --
#
# The refusal is CORRECT in both cases and only its reason was wrong: the
# ownership test decides by BYTES, deliberately, so a CUSTOMISED Setlist hook
# and a foreign file under a Setlist name are the same thing to it. Telling
# someone who edited pre-push to move their gitleaks checks into .githooks/ is
# an answer to a question they did not ask.
BLE="$WORK/inst-ours-edited"; bl_instance "$BLE" delivered
printf '\n# a local customisation\n' >> "$BLE/.githooks/pre-push"
git -C "$BLE" add -A >/dev/null 2>&1
git -C "$BLE" -c core.hooksPath=/dev/null commit -qm "customise pre-push" >/dev/null 2>&1
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLE"
if [[ "$SCRIPT_RC" -ne 0 ]] \
   && printf '%s' "$SCRIPT_OUT" | grep -q 'pre-push' \
   && printf '%s' "$SCRIPT_OUT" | grep -qi 'customis' \
   && printf '%s' "$SCRIPT_OUT" | grep -q 'Nothing has been changed'; then
  ok "0157 SD2: an ours-but-EDITED layer is refused with the reason that fits it, naming the file"
else
  bad "0157 SD2: an ours-but-EDITED layer is refused with the reason that fits it, naming the file" \
      "rc $SCRIPT_RC: ${SCRIPT_OUT:-<empty>}"
fi
case "$SCRIPT_OUT" in
  *"gitleaks"*) bad "0157 SD2: the ours-edited refusal does not tell the operator to move another tool's checks" \
      "the foreign-layer remedy was printed for a Setlist hook someone edited: ${SCRIPT_OUT:-<empty>}" ;;
  *) ok "0157 SD2: the ours-edited refusal does not tell the operator to move another tool's checks" ;;
esac
# The control, and it is the case the message was written for: ANOTHER TOOL'S
# layer, running from its own directory, which arming Setlist would switch off.
# Today's reason is exactly right there and keeps every byte.
# Since spec 0173 (item 2) a layer the refresh can see is chained; the displacement refusal stands
# for one it cannot, here .husky configured and absent, which fails closed.
BLFO="$WORK/inst-foreign-layer"; bl_instance "$BLFO" fresh
git -C "$BLFO" config core.hooksPath .husky
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$BLFO"
if [[ "$SCRIPT_RC" -ne 0 ]] && printf '%s' "$SCRIPT_OUT" | grep -q 'gitleaks'; then
  ok "0157 SD2 control: a FOREIGN file in the layer still gets the displacement refusal, unchanged"
else
  bad "0157 SD2 control: a FOREIGN file in the layer still gets the displacement refusal, unchanged" \
      "rc $SCRIPT_RC: ${SCRIPT_OUT:-<empty>}"
fi


fi; shard_region_end
# <<< SHARD-END refresh-wiring

# =============================================================================
# >>> SHARD-BEGIN edition-drift-0153 cost=4
if shard_region edition-drift-0153; then
# SKEW PART B (spec 0153): the refresh REPORTS edition and binding drift by
# name, reading the new edition from the committed setlist.md's Edition header
# and the bindings from Part 2's table in the same file.
#
# The class was measured three times before this region existed: an instance
# four editions behind its stamp with nothing surfacing it; an instance whose
# own CLAUDE.md header still named v1.6 after an upgrade to v1.14, because the
# CLAUDE.md rewrite is delta-driven and a stale edition string in phase-2 prose
# is in no delta; and the plugin's own `new` skill telling session zero to run
# `/model opus` on the escalation tier while Part 2 bound that tier to `fable`.
# The third is why the last case here reads the SHIPPED skills tree: a check
# that catches the drift in other people's instances and not in the bytes that
# teach it would be the same defect wearing the fix's name.
# =============================================================================

# The two values the report is not allowed to hold, read here the way a reader
# would read them, so every assertion below compares against the edition rather
# than against a string this file also carries.
ED_NEW="$(grep -oE '^\*\*Edition v[0-9]+\.[0-9]+' "$ROOT/setlist.md" | head -n1 | grep -oE 'v[0-9]+\.[0-9]+')"
ED_ESC="$(awk -F'|' '
  /^\| Tier \| Binding \|/ { f = 1; next }
  f && /^\|[[:space:]]*---/ { next }
  f && /^\|/ { t = $2; gsub(/^[ \t]+|[ \t]+$/, "", t)
               if (tolower(t) == "escalation") { n = split($3, p, "`")
                 for (i = 2; i <= n; i += 2) printf "%s%s", (c++ ? " " : ""), p[i] } }
  f && !/^\|/ { f = 0 }
' "$ROOT/setlist.md")"
if [[ -n "$ED_NEW" && -n "$ED_ESC" ]]; then
  ok "drift a: the edition header and Part 2's escalation binding are both readable ($ED_NEW; $ED_ESC)"
else
  bad "drift a: the edition header and Part 2's escalation binding are both readable" \
      "edition='$ED_NEW' escalation='$ED_ESC'; every case below would compare against nothing"
fi

# THE RED-FIRST FIXTURE. A synthetic instance carrying both drifts at known
# line numbers: an edition string that is not the new edition on line 3 of
# CLAUDE.md, and an escalation sentence naming a foreign alias on line 3 of an
# instance-owned skill.
INST="$WORK/inst-drift"
instance_fixture "$INST" 1.0.0 current
printf '# The Project\n\n' > "$INST/CLAUDE.md"
printf 'This repository follows Setlist edition v1.6 as its protocol.\n' >> "$INST/CLAUDE.md"
mkdir -p "$INST/.claude/skills/house-style"
printf '# House style\n\n' > "$INST/.claude/skills/house-style/SKILL.md"
printf 'Session zero runs on the escalation tier of the model ladder (`/model opus`).\n' \
  >> "$INST/.claude/skills/house-style/SKILL.md"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "drift b: an edition string that is not the new edition is named by file and line" 0 \
  "CLAUDE.md:3" "[SLH-EDITION-DRIFT]" "edition v1.6"
expect_script "drift c: the refusal line names the value the edition holds" 0 "$ED_NEW"
expect_script "drift d: a tier named beside a foreign alias is named by file and line" 0 \
  ".claude/skills/house-style/SKILL.md:3" "[SLH-BINDING-DRIFT]" "escalation"
expect_script "drift e: the binding line names what Part 2 binds that tier to" 0 "$ED_ESC"

# THE REPORT CHANGES NO EXIT STATUS, on the retired-hooks report's precedent in
# the same script: a drift line takes nothing out of force that the hooks
# carry, and removing or rewriting text in someone's repository is their act.
# Asserted on the same run above (rc 0) and again under --apply, because a
# report that is quiet in one mode and loud in the other describes two futures.
run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$INST"
expect_script "drift f: --apply reports the same drift and the drift changes no exit status" 0 \
  "[SLH-EDITION-DRIFT]" "[SLH-BINDING-DRIFT]"
# THE MODEL-ERA HALF IS NAMED, NOT READ (spec 0178, C-67): one line points at
# Claude Code's /doctor prompt-audit, which reads the same files for prompts
# written for older models; this report reads them for what the edition binds.
expect_script "drift f2: the report names /doctor prompt-audit for the model-era half, in one line" 0 \
  "/doctor prompt-audit" "what the edition binds"

# NO BYPASS HINT. Three-cause style says what, why and what to do; it never
# says how to switch the check off. The retired-hooks report is the shape.
DRIFT_BLOCK="$(printf '%s\n' "$SCRIPT_OUT" | awk '/^edition and binding drift/{f=1} f&&/^retired hooks,/{f=0} f')"
if printf '%s' "$DRIFT_BLOCK" | grep -qiE 'SETLIST_[A-Z_]*=|--no-|skip|bypass|disable|silence'; then
  bad "drift g: the drift report offers no way to switch itself off" \
      "the block names one: $DRIFT_BLOCK"
else
  ok "drift g: the drift report offers no way to switch itself off"
fi

# WHAT IT SAYS TO DO, and the sentence that holds the chore open. The upgrade
# skill's step quotes this output; the sentence has to be IN the output or the
# step is quoting a promise the script does not make.
expect_script "drift h: the report says the migration chore does not close while a line stands" 0 \
  "does not close while a listed line stands"

# HISTORY IS EXCLUDED BY RULE, NOT BY JUDGEMENT. A fenced code block and a
# blockquote are not compared, and the count of lines skipped for that reason
# is printed rather than dropped: a check that silently ignores part of its
# input has not checked it.
INST="$WORK/inst-drift-history"
instance_fixture "$INST" 1.0.0 current
# The fixture carries ONE real finding beside the two excluded ones. Since spec
# 0154's fix round 1 the skipped count prints whether or not anything was found
# (case fence d); an instance with nothing but history still draws no drift
# block, which is case k's subject.
{ printf '# The Project\n\n'
  printf 'This repository follows Setlist edition v1.4 as its protocol.\n\n'
  printf '> Relocated 2026-01-01 from the old handbook, verbatim:\n'
  printf '> this project follows Setlist edition v1.2.\n\n'
  printf 'An example of what the old header looked like:\n\n'
  printf '```\n'
  printf 'Setlist edition v1.3\n'
  printf '```\n'
} > "$INST/CLAUDE.md"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "drift i0: the one line outside the history is listed, so the block exists to count into" 0 \
  "CLAUDE.md:3" "edition v1.4"
if printf '%s' "$SCRIPT_OUT" | grep -qE 'edition v1\.(2|3)'; then
  bad "drift i: text inside a blockquote or a code fence is not compared" \
      "one of them was listed: $SCRIPT_OUT"
else
  ok "drift i: text inside a blockquote or a code fence is not compared"
fi
expect_script "drift j: the lines excluded as history are counted in the report, never dropped" 0 \
  "not compared (history is excluded by rule)"

# FENCES ARE READ THE WAY MARKDOWN READS THEM (spec 0154, fix round 1; the 2.9.0
# leg's F5 and F7, ruled by the validator 2026-09-18). The first cut toggled its
# fence state on ANY line starting with three backticks or tildes, so a
# four-backtick block quoting a three-backtick fence left the rest of the file
# inverted (fenced history listed, live prose hidden), an indented fence marker
# toggled it too, and the skip count printed only when drift was found.
INST="$WORK/inst-drift-fences"
instance_fixture "$INST" 1.0.0 current
{ printf '````\n'
  printf 'Historical quote from the old runbook, kept as provenance:\n'
  printf '```\n'
  printf 'This instance runs Edition v1.14 of the protocol.\n'
  printf '````\n'
  printf 'This instance runs Edition v1.15 of the protocol.\n'
  printf '\n~~~\n'
  printf '```\n'
  printf 'quoted: Setlist edition v1.12\n'
  printf '~~~\n'
  printf '\nHouse style: open every example block like this:\n\n'
  printf '    ```sh\n\n'
  printf 'and this project follows Setlist edition v1.13 today.\n'
} > "$INST/CLAUDE.md"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "drift fence a: the live line after a four-backtick block quoting a three-backtick fence is listed" 0 \
  "CLAUDE.md:6" "Edition v1.15"
if printf '%s' "$SCRIPT_OUT" | grep -qE 'v1\.14|v1\.12'; then
  bad "drift fence b: a line inside a longer fence, or inside a tilde fence a backtick line cannot close, is not compared" \
      "a fenced line was listed: $SCRIPT_OUT"
else
  ok "drift fence b: a line inside a longer fence, or inside a tilde fence a backtick line cannot close, is not compared"
fi
expect_script "drift fence c: a fence marker indented four spaces is text, not a delimiter, so the prose after it is still read" 0 \
  "CLAUDE.md:17" "edition v1.13"

# THE SKIP COUNT IS PRINTED WHENEVER LINES WERE SKIPPED, not only beside a
# finding: the run that finds nothing is the one where a reader most needs to
# know what it did not read. An instance with only fenced history draws the
# count and still no drift block (case k's subject).
INST="$WORK/inst-drift-onlyhistory"
instance_fixture "$INST" 1.0.0 current
printf '# The Project\n\n```\nSetlist edition v1.3\n```\n' > "$INST/CLAUDE.md"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "drift fence d: a run that finds nothing still counts the lines it did not compare" 0 \
  "not compared (history is excluded by rule)"
if printf '%s' "$SCRIPT_OUT" | grep -q 'edition and binding drift'; then
  bad "drift fence e: counting the excluded lines draws no drift block when nothing was found" \
      "the block was printed: $SCRIPT_OUT"
else
  ok "drift fence e: counting the excluded lines draws no drift block when nothing was found"
fi

# AN UNCLOSED FENCE IS A GAP, never a clean read: every line after it went
# uncompared, and the report says so by file and line.
INST="$WORK/inst-drift-unclosed"
instance_fixture "$INST" 1.0.0 current
printf '# The Project\n\nText.\n\n```\nThis project follows Setlist edition v1.2.\n' > "$INST/CLAUDE.md"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
expect_script "drift fence f: a fence that never closes is reported as a gap by file and line" 0 \
  "CLAUDE.md:5" "never closes"

# A CLEAN INSTANCE STAYS QUIET. A check that fires on everything is a check
# people learn to ignore, which is this repository's own 2026-08-04 lesson.
INST="$WORK/inst-drift-clean"
instance_fixture "$INST" 1.0.0 current
printf '# The Project\n\nThis repository follows Setlist edition %s as its protocol.\n' "$ED_NEW" \
  > "$INST/CLAUDE.md"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
if printf '%s' "$SCRIPT_OUT" | grep -q 'edition and binding drift'; then
  bad "drift k: an instance naming the new edition and no tier draws no drift block" \
      "the block was printed anyway: $SCRIPT_OUT"
else
  ok "drift k: an instance naming the new edition and no tier draws no drift block"
fi

# ONE VALUE, READ, NEVER COPIED. A check that hardcodes the edition or an alias
# is a second copy of the bindings, which is the drift class itself one layer
# down. Asserted on the bytes: no two-component edition version and no model
# alias is written into the script.
# Read over the CODE, not the comments: the script's history comments cite when
# a layer arrived ("the enforcement boundary as of edition v1.7"), which is
# provenance and not a value anything compares against. The subject is a
# version the code could compare with, so full-line comments are dropped first.
DRIFT_HARDCODE="$(grep -vE '^[[:space:]]*#' "$SCRIPTS/refresh-instance.sh" \
  | sed -E 's/v[0-9]+\.[0-9]+\.[0-9]+/ /g' \
  | grep -oE 'v[0-9]+\.[0-9]+' | sort -u || true)"
if [[ -z "$DRIFT_HARDCODE" ]]; then
  ok "drift l: refresh-instance.sh's code holds no edition version of its own"
else
  bad "drift l: refresh-instance.sh's code holds no edition version of its own" "it names: $DRIFT_HARDCODE"
fi
DRIFT_ALIASES="$(awk -F'|' '
  /^\| Tier \| Binding \|/ { f = 1; next }
  f && /^\|[[:space:]]*---/ { next }
  f && /^\|/ { n = split($3, p, "`"); for (i = 2; i <= n; i += 2) print p[i] }
  f && !/^\|/ { f = 0 }
' "$ROOT/setlist.md" | sort -u)"
DRIFT_HELD=""
for a in $DRIFT_ALIASES; do
  grep -qE "(\"|')$a(\"|')|=$a\b" "$SCRIPTS/refresh-instance.sh" && DRIFT_HELD="$DRIFT_HELD $a"
done
if [[ -z "$DRIFT_HELD" ]]; then
  ok "drift m: refresh-instance.sh holds no model alias of its own ($(printf '%s' "$DRIFT_ALIASES" | tr '\n' ' ')checked)"
else
  bad "drift m: refresh-instance.sh holds no model alias of its own" "it holds:$DRIFT_HELD"
fi

# AND THE PROOF THAT IT IS READ RATHER THAN HELD: ONE FIXTURE, TWO EDITIONS.
# Cases l and m assert the script holds no edition and no alias; this asserts the
# positive form, which is the one that would still pass if the value were read
# from the wrong place. The SAME instance prose is driven twice: once against
# this tree, where it matches and draws nothing, and once against a copy of the
# plugin root whose Edition header and escalation binding are values nobody
# ships. Prose that is clean against one edition and drift against another, with
# no byte of the instance changing, is what "read, never copied" means.
FAKE_ROOT="$WORK/fake-plugin-root"
rm -rf "$FAKE_ROOT"
mkdir -p "$FAKE_ROOT/scripts" "$FAKE_ROOT/templates" "$FAKE_ROOT/.claude-plugin"
cp -R "$SCRIPTS"/. "$FAKE_ROOT/scripts/"
cp -R "$ROOT/templates"/. "$FAKE_ROOT/templates/"
cp "$ROOT/.claude-plugin/plugin.json" "$FAKE_ROOT/.claude-plugin/plugin.json"
sed -e "s/^\*\*Edition v[0-9]*\.[0-9]*.*/**Edition v9.9 (a fixture edition)**/" \
    -e "s/^| Escalation | .*/| Escalation | bound here to the alias \`zzalias\` | fixture |/" \
    "$ROOT/setlist.md" > "$FAKE_ROOT/setlist.md"
INST="$WORK/inst-drift-moved"
instance_fixture "$INST" 1.0.0 current
printf '# The Project\n\nThis repository follows Setlist edition %s as its protocol.\n' "$ED_NEW" \
  > "$INST/CLAUDE.md"
mkdir -p "$INST/.claude/skills/house-style"
printf '# House style\n\nSession zero runs on the escalation tier of the model ladder (`/model opusplan`).\n' \
  > "$INST/.claude/skills/house-style/SKILL.md"
# Against the fake root: the edition moved, so the same prose is drift, and every
# value the report names is the fake root's.
run_script bash "$FAKE_ROOT/scripts/refresh-instance.sh" "$INST"
expect_script "drift p: move the edition header and the report follows it, naming the moved value" 0 \
  "[SLH-EDITION-DRIFT]" "edition $ED_NEW" "moving to is v9.9"
expect_script "drift q: move Part 2's escalation binding and the report follows that too" 0 \
  "[SLH-BINDING-DRIFT]" "zzalias"
if printf '%s' "$SCRIPT_OUT" | grep -q "moving to is $ED_NEW"; then
  bad "drift r: the report names the edition it READ, never this tree's" \
      "it named $ED_NEW as the target while reading a root whose header says v9.9"
else
  ok "drift r: the report names the edition it READ, never this tree's"
fi
# Against THIS tree: the identical instance, unchanged, draws nothing. The
# fixture's skill still names opusplan beside the escalation tier, which is drift
# under any bindings table, so the binding half is asserted rather than the whole
# block: what this half proves is that the EDITION string follows the tree.
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
if printf '%s' "$SCRIPT_OUT" | grep -q 'SLH-EDITION-DRIFT'; then
  bad "drift s: the same prose is clean against the tree whose edition it names" \
      "an edition string equal to this tree's edition was reported as drift: $SCRIPT_OUT"
else
  ok "drift s: the same prose is clean against the tree whose edition it names"
fi

# THE SHIPPED SKILLS TREE, HELD TO THE SAME COMPARISON (spec 0149 section 5,
# requirement 4). This is the case that would have caught CL3's second drift at
# the source: skills/new/SKILL.md told session zero to run `/model opus` on the
# escalation tier while Part 2 bound that tier elsewhere. Zero binding hits
# required; the edition-string arm is NOT asserted here, because every edition
# string in the shipped skills is a provenance citation naming the edition a
# field arrived in, which spec 0153 escalates as E-A rather than narrowing the
# check by judgement.
INST="$WORK/inst-drift-skills"
instance_fixture "$INST" 1.0.0 current
rm -rf "$INST/.claude/skills"
cp -R "$ROOT/skills" "$INST/.claude/skills"
run_script bash "$SCRIPTS/refresh-instance.sh" "$INST"
SKILLS_HITS="$(printf '%s\n' "$SCRIPT_OUT" | grep -c 'SLH-BINDING-DRIFT' || true)"
if [[ "${SKILLS_HITS:-0}" -eq 0 ]]; then
  ok "drift n: the plugin's own skills name no tier beside an alias the edition binds elsewhere"
else
  bad "drift n: the plugin's own skills name no tier beside an alias the edition binds elsewhere" \
      "$SKILLS_HITS line(s): $(printf '%s\n' "$SCRIPT_OUT" | grep 'SLH-BINDING-DRIFT')"
fi

# A SENTENCE THAT NAMES MORE THAN ONE TIER restates Part 2's table rather than
# claiming one tier's binding, so it is not compared; it is PRINTED with its
# file and line, because a reader has to be able to see what the check passed
# over. skills/model-ladder/SKILL.md carries two of them by design.
expect_script "drift o: a multi-tier sentence is named as not compared, never silently skipped" 0 \
  "restate" "model-ladder"

# THE NOTE'S INSTANCE PREFIX IS A LITERAL (spec 0235, row 18, 0228's D6): the multi-tier note names each
# file relative to the instance. An instance path carrying regex characters (a dot, a plus, a bracket)
# is removed as text, so the note reads the relative name and never the instance's own path.
# Under msys and cygwin the case is SKIPPED BY NAME (spec 0237, the validator's C10 and C11): the runtime leaves
# a path argument carrying a square bracket unconverted, so the native jq cannot open the fixture's own
# .claude/sdd.json and the refresh refuses before the note; the next intake's row "a native reader handed a
# POSIX path carrying [ or ]" carries it with the guest's reproduction. The bracket stays on every other host.
case "${OSTYPE:-}" in
  msys*|cygwin*)
    skip "drift t: SKIPPED BY NAME, the MSYS runtime leaves a bracketed path argument unconverted, so the native jq cannot open the fixture's own .claude/sdd.json (OSTYPE=${OSTYPE}; the next intake's row, spec 0237 C10)" ;;
  *)
  DP_INST="$WORK/drift.p+[x]"; rm -rf "$DP_INST"
  instance_fixture "$DP_INST" 1.0.0 current
  rm -rf "$DP_INST/.claude/skills"
  cp -R "$ROOT/skills" "$DP_INST/.claude/skills"
  run_script bash "$SCRIPTS/refresh-instance.sh" "$DP_INST"
  DP_NOTE="$(printf '%s\n' "$SCRIPT_OUT" | grep -A1 'name more than one tier' | tail -n 1)"
  if grep -q '\.claude/skills/model-ladder' <<< "$DP_NOTE" && ! grep -qF "$DP_INST" <<< "$DP_NOTE"; then
    ok "drift t: the multi-tier note removes an instance prefix carrying regex characters as text"
  else
    bad "drift t: the multi-tier note removes an instance prefix carrying regex characters as text" \
        "the note read: $(cut -c1-300 <<< "$DP_NOTE")"
  fi
    ;;
esac

# A BINDING CELL IS READ BY ITS ALIAS WORD (spec 0235, row 28, 0229's reproduction). A backticked token in a
# Binding cell is a tier's alias only where the text before it ends in the word "alias" or "via"; a backticked
# name in the cell's prose about another tier is not the tier's binding. Case u: a root whose Escalation cell
# names `opus` in prose still reports the escalation tier beside /model opus. Case v: the four cells of today read
# the same aliases under the rule as under the old reading of every backticked token.
B28_ROOT="$WORK/fake-root-row28"; rm -rf "$B28_ROOT"
mkdir -p "$B28_ROOT/scripts" "$B28_ROOT/templates" "$B28_ROOT/.claude-plugin"
cp -R "$SCRIPTS"/. "$B28_ROOT/scripts/"; cp -R "$ROOT/templates"/. "$B28_ROOT/templates/"
cp "$ROOT/.claude-plugin/plugin.json" "$B28_ROOT/.claude-plugin/plugin.json"
sed -e '/^| Escalation | /s/the family above Opus/the family above `opus`/' "$ROOT/setlist.md" > "$B28_ROOT/setlist.md"
B28_INST="$WORK/inst-drift-row28"
instance_fixture "$B28_INST" 1.0.0 current
mkdir -p "$B28_INST/.claude/skills/house-style"
printf '# House style\n\nSession zero runs on the escalation tier of the model ladder (`/model opus`).\n' \
  > "$B28_INST/.claude/skills/house-style/SKILL.md"
if ! grep -q '^| Escalation | .*the family above `opus`' "$B28_ROOT/setlist.md"; then
  bad "drift u: a backticked opus in the Escalation cell prose is not read as the tier binding" "the fixture edition carries no backticked opus in the Escalation cell"
else
  run_script bash "$B28_ROOT/scripts/refresh-instance.sh" "$B28_INST"
  expect_script "drift u: a backticked opus in the Escalation cell prose is not read as the tier binding" 0 \
    ".claude/skills/house-style/SKILL.md:3" "[SLH-BINDING-DRIFT]" "escalation"
fi
B28_OLD="$(awk -F'|' '
  /^\| Tier \| Binding \|/ { f = 1; next }
  f && /^\|[[:space:]]*---/ { next }
  f && /^\|/ { t = $2; gsub(/^[ \t]+|[ \t]+$/, "", t); n = split($3, p, "`"); printf "%s:", tolower(t)
               for (i = 2; i <= n; i += 2) printf " %s", p[i]; printf ";" }
  f && !/^\|/ { f = 0 }
' "$ROOT/setlist.md" | sed -e 's/;$//' -e 's/;/; /g')"
run_script bash "$SCRIPTS/refresh-instance.sh" "$B28_INST"
B28_NOW="$(printf '%s\n' "$SCRIPT_OUT" | sed -n 's/.*and Part 2 binds the tiers as: //p' | head -n 1)"
if [[ -n "$B28_OLD" && "$B28_NOW" == "$B28_OLD" ]]; then
  ok "drift v: the four Binding cells read the same aliases by the alias word as by every backticked token ($B28_NOW)"
else
  bad "drift v: the four Binding cells read the same aliases by the alias word as by every backticked token" "old [$B28_OLD] now [$B28_NOW]"
fi

fi; shard_region_end
# <<< SHARD-END edition-drift-0153

# =============================================================================
# >>> SHARD-BEGIN model-probe-0177 cost=2
if shard_region model-probe-0177; then
# THE MODEL BINDING, RE-PROBED (spec 0177, C-65 of the weekly scan of
# 2026-09-28). The bootstrap records `opusplan_verified` as a yes or a no, so a
# managed allowlist changed after the stamp (`availableModelsMatch: "exact"`, or
# `deniedModels`) is invisible to it, and the harness never refuses a blocked
# planning model: it SUBSTITUTES one, the plan phase falling to an older
# permitted Opus or staying on Sonnet. So the refusal has to be the probe's own:
# scripts/model-probe.sh runs both phases of `opusplan` and names a phase served
# off its tier. No case here runs a real claude; a stub first on PATH answers per
# phase from the files below, in the result shape `claude -p --output-format json`
# writes (usage.output_tokens and the modelUsage entries), which is the shape
# the private probe library's E13 cases were recorded from.
# =============================================================================
MP_W="$WORK/model-probe"
mkdir -p "$MP_W/bin"
cat > "$MP_W/bin/claude" <<'STUB'
#!/usr/bin/env bash
# a stub claude: the plan phase when --permission-mode plan is present, else execution
d="$(dirname "$0")/.."
phase=exec
printf '%s\n' "$*" > "$d/args"
for a in "$@"; do [[ "$a" == plan ]] && phase=plan; done
rc=0; [[ -f "$d/$phase.rc" ]] && rc="$(cat "$d/$phase.rc")"
cat "$d/$phase.json"
exit "$rc"
STUB
chmod +x "$MP_W/bin/claude"
mp_result() { # mp_result <file> <served-id> [<aux-id-listed-first>] [is_error]
  local aux="" err="${4:-false}"
  [[ -n "${3:-}" ]] && aux="\"$3\":{\"outputTokens\":7,\"inputTokens\":40},"
  printf '{"type":"result","is_error":%s,"result":"ok","usage":{"output_tokens":5},"modelUsage":{%s"%s":{"outputTokens":5,"inputTokens":9}}}\n' \
    "$err" "$aux" "$2" > "$1"
}
mp_run() { rm -f "$MP_W/plan.rc" "$MP_W/exec.rc"; run_script env -u CLAUDE_PID -u CLAUDE_CODE_EXECPATH PATH="$MP_W/bin:$PATH" bash "$SCRIPTS/model-probe.sh" "$@"; }

mp_result "$MP_W/plan.json" claude-opus-test; mp_result "$MP_W/exec.json" claude-sonnet-test
mp_run
expect_script "model probe a: both phases on tier read rc 0 and print the model each served" 0 \
  "plan: claude-opus-test" "execution: claude-sonnet-test"

mp_result "$MP_W/plan.json" claude-sonnet-test
mp_run
expect_script "model probe b: every Opus excluded (plan mode served Sonnet) is named, never a silent fallback" 1 \
  "[MP-PLAN-OFF-TIER]" "claude-sonnet-test" "availableModels"

mp_result "$MP_W/plan.json" claude-opus-test-older
mp_run
expect_script "model probe c: an older Opus an exact allowlist permits keeps the tier, and the version is printed" 0 \
  "plan: claude-opus-test-older"

mp_result "$MP_W/plan.json" claude-opus-test; mp_result "$MP_W/exec.json" claude-haiku-test
mp_run
expect_script "model probe d: the execution phase served off its tier is named" 1 \
  "[MP-EXEC-OFF-TIER]" "claude-haiku-test"

mp_result "$MP_W/plan.json" claude-opus-test claude-haiku-test; mp_result "$MP_W/exec.json" claude-sonnet-test
mp_run
expect_script "model probe e: an auxiliary Haiku entry listed first is not read as the served model" 0 \
  "plan: claude-opus-test"

mp_result "$MP_W/plan.json" claude-opus-test "" true
mp_run
expect_script "model probe f: a result with is_error is unavailable, never a pass" 2 "[MP-PROBE-UNAVAILABLE]"
mp_result "$MP_W/plan.json" claude-opus-test
rm -f "$MP_W/plan.rc"; printf '1\n' > "$MP_W/plan.rc"
run_script env -u CLAUDE_PID -u CLAUDE_CODE_EXECPATH PATH="$MP_W/bin:$PATH" bash "$SCRIPTS/model-probe.sh"
expect_script "model probe f: a probe that exits non-zero is unavailable, never a pass" 2 "[MP-PROBE-UNAVAILABLE]"

mp_result "$MP_W/plan.json" my-team-deployment
mp_run
expect_script "model probe g: a served id naming no family is unreadable, never a pass" 2 \
  "[MP-FAMILY-UNREADABLE]" "my-team-deployment"

mp_run --claude "$MP_W/no-such-claude"
expect_script "model probe h: a claude binary that is not there is unavailable and named" 2 \
  "[MP-PROBE-UNAVAILABLE]" "no-such-claude"

# --best: one session on the alias best, its served model and family named, exit 0 on any served model,
# 2 with the probe's own unavailable line when the result names none. Red on the bytes before: MP-USAGE.
mp_result "$MP_W/exec.json" claude-opus-test
mp_run --best
expect_script "model probe i: --best names the model best served and the opus family, rc 0" 0 \
  "best: claude-opus-test" "served best claude-opus-test" "the opus family." "one short headless session on the alias best"
if grep -q -- '--model best' "$MP_W/args" && ! grep -q -- '--permission-mode' "$MP_W/args"; then
  ok "model probe i: --best runs one session with --model best and no plan mode"
else
  bad "model probe i: --best runs one session with --model best and no plan mode" "args: $(cat "$MP_W/args" 2>/dev/null)"
fi
mp_result "$MP_W/exec.json" claude-fable-test
mp_run --best
expect_script "model probe j: --best served a Fable model is a reading, named as outside the opus family, rc 0" 0 \
  "best: claude-fable-test" "best served a model outside the opus family."
printf '{"type":"result","is_error":false,"result":"ok","usage":{"output_tokens":5}}\n' > "$MP_W/exec.json"
mp_run --best
expect_script "model probe k: --best with no served model in the result is unavailable, never a pass" 2 \
  "[MP-PROBE-UNAVAILABLE]" "best:"
mp_result "$MP_W/exec.json" claude-opus-test; rm -f "$MP_W/args"
mp_run --best --which
expect_script "model probe l: --best with --which is refused, never an exit 0 with no session" 2 \
  "[MP-USAGE]" "--best and --which do not go together"
if [[ -f "$MP_W/args" ]] && grep -q -- '-p' "$MP_W/args"; then
  bad "model probe l: the refused pair starts no session" "args: $(cat "$MP_W/args")"
else
  ok "model probe l: the refused pair starts no session"
fi

fi; shard_region_end
# <<< SHARD-END model-probe-0177

# >>> SHARD-BEGIN model-probe-caller-0252 cost=2
if shard_region model-probe-caller-0252; then
# THE PROBE RUNS ON THE CALLER'S BINARY, SETTING SOURCES AND PLUGIN TREE (spec 0252, row 0244-a).
# A session started from a binary by path, a limited set of setting sources or a plugin directory
# used to probe with `claude` on PATH, the user's settings and the installed plugins. Each stub
# below records the arguments it was called with and answers --version as Claude Code; no case runs
# a real claude, and every case clears CLAUDE_PID and CLAUDE_CODE_EXECPATH unless it sets them, so a
# suite run inside a session never reaches the session's own binary. The positive reading of the
# CLAUDE_PID route is the run on the built bytes (the spec's record): a script stand-in cannot be the
# executable of its own process, so here that route is read only when it must be passed over.
MPC_W="$WORK/model-probe-caller"
mkdir -p "$MPC_W/a" "$MPC_W/b" "$MPC_W/tree"
for MPC_S in a b; do
  cat > "$MPC_W/$MPC_S/claude" <<STUB
#!/usr/bin/env bash
if [[ "\${1:-}" == --version ]]; then echo "2.1.999 (Claude Code)"; exit 0; fi
printf '%s\n' "$MPC_S \$*" >> "$MPC_W/calls"
printf '{"type":"result","is_error":false,"result":"ok","usage":{"output_tokens":5},"modelUsage":{"%s":{"outputTokens":5,"inputTokens":9}}}\n' \
  "\$(for a in "\$@"; do [[ "\$a" == plan ]] && { echo claude-opus-test; exit; }; done; echo claude-sonnet-test)"
STUB
  chmod +x "$MPC_W/$MPC_S/claude"
done
mpc_run() { rm -f "$MPC_W/calls"; run_script env -u CLAUDE_PID -u CLAUDE_CODE_EXECPATH PATH="$MPC_W/a:$PATH" "$@"; }
mpc_calls() { cat "$MPC_W/calls" 2>/dev/null; }

mpc_run CLAUDE_CODE_EXECPATH="$MPC_W/b/claude" bash "$SCRIPTS/model-probe.sh"
if [[ "$SCRIPT_RC" -eq 0 ]] && [[ "$(mpc_calls | cut -c1-2 | sort -u | tr -d '\n')" == "b " ]]; then
  ok "0252 probe a: the binary the session names is called, never the one first on PATH"
else bad "0252 probe a: the binary the session names is called, never the one first on PATH" "rc $SCRIPT_RC; calls: $(mpc_calls | tr '\n' '|')"; fi

mpc_run bash "$SCRIPTS/model-probe.sh" --plugin-dir "$MPC_W/tree" --setting-sources project,local
MPC_PLAN="$(mpc_calls | grep -e '--permission-mode plan' || true)"
MPC_EXEC="$(mpc_calls | grep -v -e '--permission-mode plan' || true)"
if [[ "$SCRIPT_RC" -eq 0 && "$MPC_PLAN" == *"--plugin-dir $MPC_W/tree"* && "$MPC_PLAN" == *"--setting-sources project,local"* \
      && "$MPC_EXEC" == *"--plugin-dir $MPC_W/tree"* && "$MPC_EXEC" == *"--setting-sources project,local"* ]]; then
  ok "0252 probe b: the plugin tree and the setting sources reach both sessions"
else bad "0252 probe b: the plugin tree and the setting sources reach both sessions" "rc $SCRIPT_RC; calls: $(mpc_calls | tr '\n' '|')"; fi

mpc_run bash "$SCRIPTS/model-probe.sh"
expect_script "0252 probe c: the first line names the binary, the route that chose it and its version" 0 \
  "model-probe: the binary" "(from PATH)" "2.1.999 (Claude Code)"
[[ "$(printf '%s\n' "$SCRIPT_OUT" | head -n 1)" == "model-probe: the binary "* ]] \
  && ok "0252 probe c2: that line is the first" || bad "0252 probe c2: that line is the first" "$(printf '%s\n' "$SCRIPT_OUT" | head -n 1)"

sleep 30 & MPC_STRAY=$!
mpc_run CLAUDE_PID="$MPC_STRAY" bash "$SCRIPTS/model-probe.sh"
kill "$MPC_STRAY" 2>/dev/null; wait "$MPC_STRAY" 2>/dev/null
expect_script "0252 probe d: a CLAUDE_PID that is not a process the probe runs under is passed over and said" 0 \
  "not one this probe runs under, so it was passed over" "(from PATH)"

if [[ "$(ps -o ppid= -p "$$" 2>/dev/null | tr -d ' ')" =~ ^[0-9]+$ ]]; then
  mpc_run CLAUDE_PID="$$" bash "$SCRIPTS/model-probe.sh"
  expect_script "0252 probe e: an ancestor whose executable is not Claude Code is passed over and said" 0 \
    "could not be read as Claude Code, so it was passed over" "(from PATH)"
else
  skip "0252 probe e: SKIPPED BY NAME, ps here reads no parent process (no ps -o, as on Git Bash), so the probe cannot see an ancestor and this branch is not reachable (OSTYPE=${OSTYPE:-unset})"
fi

mpc_run bash "$SCRIPTS/model-probe.sh" --plugin-dir "$MPC_W/no-such-tree"
expect_script "0252 probe f: a plugin directory that is not there is refused before any session" 2 \
  "[MP-USAGE]" "names no directory" "Next:"
[[ -z "$(mpc_calls)" ]] && ok "0252 probe f2: no session ran" || bad "0252 probe f2: no session ran" "$(mpc_calls | tr '\n' '|')"

mpc_run bash "$SCRIPTS/model-probe.sh" --setting-sources user,policy
expect_script "0252 probe g: a setting-sources list outside user, project and local is refused" 2 "[MP-USAGE]" "Next:"

# THE LIST THE CALLING SESSION WAS STARTED WITH, read from its command line and handed on whole.
# The read once kept the last part of the list (",local" for project,local) or nothing, because the
# check of the list ran a match of its own before the list was taken. The calling session here is
# a stand-in: ps, readlink and lsof first on PATH answer for a process number the probe runs under,
# its executable (stub b) and its command line, so the route that reads the list is the one taken.
mkdir -p "$MPC_W/c"
cat > "$MPC_W/c/ps" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *ppid=*) echo 4242 ;;
  *args=*) echo "$MPC_W/b/claude -p --setting-sources \${MPC_LIST:-} --model opus" ;;
esac
STUB
printf '#!/usr/bin/env bash\necho "%s"\n' "$MPC_W/b/claude" > "$MPC_W/c/readlink"
printf '#!/usr/bin/env bash\necho "n%s"\n' "$MPC_W/b/claude" > "$MPC_W/c/lsof"
chmod +x "$MPC_W/c/ps" "$MPC_W/c/readlink" "$MPC_W/c/lsof"
mpc_caller() { # mpc_caller <list>: the probe under a calling session started with --setting-sources <list>
  rm -f "$MPC_W/calls"
  run_script env -u CLAUDE_CODE_EXECPATH PATH="$MPC_W/c:$MPC_W/a:$PATH" CLAUDE_PID=4242 MPC_LIST="$1" bash "$SCRIPTS/model-probe.sh"
}
mpc_whole() { # mpc_whole <label> <list>: both sessions ran on stub b, each given the list whole
  local plan run
  plan="$(mpc_calls | grep -e '--permission-mode plan' || true)"; run="$(mpc_calls | grep -v -e '--permission-mode plan' || true)"
  if [[ "$SCRIPT_RC" -eq 0 && "$SCRIPT_OUT" == *"(from the calling session)"* && "$plan" == "b "*"--setting-sources $2 "* \
        && "$run" == "b "*"--setting-sources $2 "* ]]; then
    ok "$1"
  else bad "$1" "rc $SCRIPT_RC; calls: $(mpc_calls | tr '\n' '|'); first line: $(printf '%s\n' "$SCRIPT_OUT" | head -n 1)"; fi
}
mpc_caller project,local
mpc_whole "0257 probe h: a calling session started with two setting sources hands both on, whole" project,local
mpc_caller user,project,local
mpc_whole "0257 probe i: a calling session started with three setting sources hands all three on, whole" user,project,local
mpc_caller project
mpc_whole "0257 probe j: a calling session started with one setting source hands that source on" project
mpc_caller user,policy
if [[ "$SCRIPT_RC" -eq 0 && "$SCRIPT_OUT" == *"(from the calling session)"* && "$(mpc_calls | grep -c '^b ')" -eq 2 \
      && "$(mpc_calls)" != *"--setting-sources"* ]]; then
  ok "0257 probe k: a calling list with a name outside the three hands nothing on, and the probe still runs"
else bad "0257 probe k: a calling list with a name outside the three hands nothing on, and the probe still runs" "rc $SCRIPT_RC; calls: $(mpc_calls | tr '\n' '|')"; fi
fi; shard_region_end
# <<< SHARD-END model-probe-caller-0252

# >>> SHARD-BEGIN engines-floor-0252 cost=1
if shard_region engines-floor-0252; then
# THE MANIFEST CARRIES NO ENGINES KEY (spec 0252, C3). Claude Code reads the key from 2.1.323 (row
# H26), but the plugin directory validator, read 2026-12-05 on a scratch repository, names it
# LOCAL_CODE_UNKNOWN_KEY, a blocking field outside its allowed list, so the manifest leaves it out.
# Read from ROOT, the plugin root the runner derives, so the case reads the same file here and in
# the export.
EF_KEY="$(jq -r 'has("engines")' "$ROOT/.claude-plugin/plugin.json" 2>/dev/null)"
if [[ "$EF_KEY" == false ]]; then
  ok "0252 engines: the manifest carries no engines key, which the plugin directory blocks (2026-12-05)"
else
  bad "0252 engines: the manifest carries no engines key" "has(engines) read ${EF_KEY:-unread}; the plugin directory validator, read 2026-12-05, names the key a blocking field outside its allowed list (LOCAL_CODE_UNKNOWN_KEY), so it stays out until a reading shows the directory accepts it"
fi
fi; shard_region_end
# <<< SHARD-END engines-floor-0252

# =============================================================================
# THE EDITION IN THREE FILES (spec 0191). The edition is setlist.md (the core),
# setlist-operations.md (Parts 7 to 10, Appendices A to D) and
# setlist-changelog.md (the Changelog). The upgrade skill reads the delta where
# the Changelog now lives and writes all three into an upgrading instance (Q1:
# the skill's replace step is the one writer, not the refresh); validate counts
# the three. Pinned by substring in each skill's own step, so a skill that
# still names the one file reads red by name.
# =============================================================================
# >>> SHARD-BEGIN edition-split-0191 cost=1
if shard_region edition-split-0191; then
ES_UP1="$(awk '/^## 1\. Establish old and new/{f=1; next} /^## 2\./{f=0} f' "$ROOT/skills/upgrade/SKILL.md" | tr -s ' \n' '  ')"
if grep -qF '"${CLAUDE_PLUGIN_ROOT}"/setlist-changelog.md' <<< "$ES_UP1" && grep -qF 'authoritative delta list' <<< "$ES_UP1"; then
  ok "0191 split a: the upgrade skill reads the delta from setlist-changelog.md at the plugin root and says so"
else
  bad "0191 split a: the upgrade skill reads the delta from setlist-changelog.md at the plugin root and says so" \
      "section 1 does not name \"\${CLAUDE_PLUGIN_ROOT}\"/setlist-changelog.md beside the authoritative delta list"
fi
ES_UP2="$(awk '/^## 2\. Run Part 8c as written/{f=1; next} /^## 3\./{f=0} f' "$ROOT/skills/upgrade/SKILL.md" | tr -s ' \n' '  ')"
if grep -qF '`setlist-operations.md`' <<< "$ES_UP2" && grep -qF '`setlist-changelog.md`' <<< "$ES_UP2" && grep -qF '`setlist.md`' <<< "$ES_UP2"; then
  ok "0191 split b: the upgrade skill's replace step writes the edition's three files in the migration commit"
else
  bad "0191 split b: the upgrade skill's replace step writes the edition's three files in the migration commit" \
      "section 2 does not name setlist.md, setlist-operations.md and setlist-changelog.md"
fi
ES_VA="$(awk '/^4\. Required files exist/{f=1} /^5\. /{f=0} f' "$ROOT/skills/validate/SKILL.md" | tr -s ' \n' '  ')"
if grep -qF '`setlist-operations.md`' <<< "$ES_VA" && grep -qF '`setlist-changelog.md`' <<< "$ES_VA" && grep -qF 'alone' <<< "$ES_VA"; then
  ok "0191 split c: validate requires the edition's three files and reads a lone pre-split setlist.md as a finding"
else
  bad "0191 split c: validate requires the edition's three files and reads a lone pre-split setlist.md as a finding" \
      "item 4 does not name the three files, or says nothing of a setlist.md standing alone"
fi
fi; shard_region_end
# <<< SHARD-END edition-split-0191

# =============================================================================
# THE BUILD READING STARTS NO SESSION. `model-probe.sh --which` prints the probe's first line (the
# binary, the route that chose it and its version) by the probe's own route and its own printing, and
# exits 0 with no session started and no scratch directory made: the stub records every call, and
# only --version may reach it. Where no binary is found it answers as the probe answers in that state,
# a code and a Next line through the printer, and exits as the probe does.
# >>> SHARD-BEGIN probe-which-0254 cost=1
if shard_region probe-which-0254; then
PW_W="$WORK/probe-which-0254"
mkdir -p "$PW_W/a" "$PW_W/tmp" "$PW_W/nobin"
cat > "$PW_W/a/claude" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$PW_W/calls"
if [[ "\${1:-}" == --version ]]; then echo "2.1.999 (Claude Code)"; exit 0; fi
exit 1
STUB
chmod +x "$PW_W/a/claude"
ln -s "$(command -v jq)" "$PW_W/nobin/jq"
pw_run() { rm -f "$PW_W/calls"; run_script env -u CLAUDE_PID -u CLAUDE_CODE_EXECPATH TMPDIR="$PW_W/tmp" "$@"; }
pw_calls() { cat "$PW_W/calls" 2>/dev/null; }

pw_run PATH="$PW_W/a:$PATH" bash "$SCRIPTS/model-probe.sh" --which
PW_WHICH="$SCRIPT_OUT"; PW_WHICH_RC="$SCRIPT_RC"
if [[ "$PW_WHICH_RC" -eq 0 && "$(grep -c . <<< "$PW_WHICH")" -eq 1 && "$PW_WHICH" == "model-probe: the binary "*"(from PATH), version 2.1.999 (Claude Code)." ]]; then
  ok "0254 which a: --which prints one line naming the binary, its route and its version, and exits 0"
else bad "0254 which a: --which prints one line naming the binary, its route and its version, and exits 0" "rc $PW_WHICH_RC: $(tr '\n' '|' <<< "$PW_WHICH" | cut -c1-300)"; fi
if [[ "$(pw_calls | sort -u)" == "--version" && -z "$(ls -A "$PW_W/tmp")" ]]; then
  ok "0254 which b: no session starts (the binary is asked --version and nothing else) and no scratch directory is made"
else bad "0254 which b: no session starts (the binary is asked --version and nothing else) and no scratch directory is made" "calls: $(pw_calls | tr '\n' '|'); tmp: $(ls -A "$PW_W/tmp" | tr '\n' ' ')"; fi

pw_run PATH="$PW_W/a:$PATH" bash "$SCRIPTS/model-probe.sh"
if [[ "$(head -n 1 <<< "$SCRIPT_OUT")" == "$PW_WHICH" && -n "$PW_WHICH" ]]; then
  ok "0254 which c: the line --which prints is the probe's own first line, found and printed the same way"
else bad "0254 which c: the line --which prints is the probe's own first line, found and printed the same way" "probe: $(head -n 1 <<< "$SCRIPT_OUT"); which: $PW_WHICH"; fi

pw_run PATH="$PW_W/a:$PATH" bash "$SCRIPTS/model-probe.sh" --which --claude "$PW_W/a/claude"
expect_script "0254 which d: --claude names the binary and its route under --which as well" 0 "(from --claude)" "2.1.999 (Claude Code)"

pw_run PATH="$PW_W/nobin:/usr/bin:/bin" bash "$SCRIPTS/model-probe.sh" --which
PW_NONE="$SCRIPT_OUT"; PW_NONE_RC="$SCRIPT_RC"
pw_run PATH="$PW_W/nobin:/usr/bin:/bin" bash "$SCRIPTS/model-probe.sh"
if [[ "$PW_NONE_RC" -eq 2 && "$SCRIPT_RC" -eq 2 && "$PW_NONE" == "$SCRIPT_OUT" && "$PW_NONE" == *"[MP-PROBE-UNAVAILABLE]"* \
      && "$(grep -c '^Next: ' <<< "$PW_NONE")" -eq 1 && "$PW_NONE" == "model-probe.sh: "* ]]; then
  ok "0254 which e: with no binary found, --which answers as the probe does, its code and one Next line through the printer"
else bad "0254 which e: with no binary found, --which answers as the probe does, its code and one Next line through the printer" "which rc $PW_NONE_RC: $(tr '\n' '|' <<< "$PW_NONE" | cut -c1-240); probe rc $SCRIPT_RC: $(tr '\n' '|' <<< "$SCRIPT_OUT" | cut -c1-240)"; fi
fi; shard_region_end
# <<< SHARD-END probe-which-0254
