#!/usr/bin/env bash
# test/suite/14-status-record-rp1.sh: shard 14 of the hook test suite, SOURCED by test/run-tests.sh
# in this order (spec 0133, the file-order split of the one-file suite). Not a
# program of its own: every helper it calls is defined in the driver or in an
# earlier shard, and the driver's verdict, TMPDIR and exit trap are its own.

# =============================================================================
# RP1: THE STRUCTURED STATUS RECORD (spec 0126, edition v1.12).
#
# The machine reads only records whose grammar it owns. These cases pin three
# properties, in the order a reader should doubt them: a present-and-malformed
# record REFUSES on otherwise CLEAN content at every layer that reads it, the
# commit and the audit, and never falls back; an instance with NO record is
# judged as the generation before the record judged it, run beside those hooks
# (test/fixtures/pre-record-hooks), with a control proving the differential can
# see a difference at all; and a new instance is born with a record its own
# hooks accept.
# =============================================================================

RP1_PRE="$SUITE_ROOT/test/fixtures/pre-record-hooks"

# --- a structured fixture builder --------------------------------------------
# rp1_fixture <dir> -> a stamped-shaped structured instance, spec 0001 active,
# git hooks wired from the CURRENT templates.
rp1_fixture() {
  local d="$1"
  rm -rf "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude" "$d/.githooks"
  git_init "$d"
  printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$d/.claude/sdd.json"
  printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{}}\n' > "$d/.claude/status.json"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n' > "$d/specs/STATUS.md"
  printf '# Spec 0001\n\nStatus: ACTIVE\n\n## Goal\n\nthing\n' > "$d/specs/0001-thing.md"
  cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$d/.githooks/"
  chmod +x "$d/.githooks/pre-commit" "$d/.githooks/pre-merge-commit"
  printf 'seed\n' > "$d/seed.txt"
  git -C "$d" add -A >/dev/null 2>&1
  git -C "$d" -c core.hooksPath=/dev/null commit -qm seed >/dev/null 2>&1
  git -C "$d" config core.hooksPath .githooks
}

# >>> SHARD-BEGIN record-rp1-early-14 tier=fast cost=19
# A prelude block moved into a measured region (spec 0168, item 2): independent both ways, measured.
if shard_region record-rp1-early-14; then
# --- the grammar corpus: malformed REFUSES on CLEAN content ------------------
# The staged content beside the record is an ordinary docs edit, so the refusal
# is attributable to the record and to nothing else. The corpus enumerates the
# GRAMMAR (this is a grammar we own, so the corpus can be complete in kind):
# unparseable, missing version, wrong version type, unknown top-level key,
# unknown lifecycle token, unknown entry field, non-object entry, bad spec key,
# bad chore status, files not an array.
RP1G="$WORK/rp1-grammar"
rp1_fixture "$RP1G"
RP1_GRAMMAR_BAD=""
RP1_GRAMMAR_N=0
while IFS='	' read -r RP1_LABEL RP1_JSON; do
  [[ -n "$RP1_LABEL" ]] || continue
  RP1_GRAMMAR_N=$((RP1_GRAMMAR_N + 1))
  printf '%s\n' "$RP1_JSON" > "$RP1G/.claude/status.json"
  printf 'note %s\n' "$RP1_GRAMMAR_N" > "$RP1G/docs.txt"
  printf '| 0001 | Thing | ACTIVE | wip %s |\n' "$RP1_GRAMMAR_N" >> "$RP1G/specs/STATUS.md"
  git -C "$RP1G" add -A >/dev/null 2>&1
  if git -C "$RP1G" commit -qm "grammar $RP1_LABEL" >"$WORK/rp1-grammar.out" 2>&1; then
    RP1_GRAMMAR_BAD="$RP1_GRAMMAR_BAD $RP1_LABEL:committed"
    git -C "$RP1G" reset -q --hard HEAD~1 2>/dev/null
  elif ! grep -q 'SLH-RECORD-MALFORMED' "$WORK/rp1-grammar.out"; then
    RP1_GRAMMAR_BAD="$RP1_GRAMMAR_BAD $RP1_LABEL:wrong-reason"
    git -C "$RP1G" reset -q --hard HEAD 2>/dev/null
  else
    # The same record past the hooks: the audit refuses it by the same code.
    git -C "$RP1G" -c core.hooksPath=/dev/null commit -qm "grammar $RP1_LABEL past the hooks" >/dev/null 2>&1
    bash "$SCRIPTS/trunk-audit.sh" "$RP1G" >"$WORK/rp1-grammar.out" 2>&1 < /dev/null; RP1_ARC=$?
    [[ "$RP1_ARC" -ne 0 ]] && grep -q '\[SLH-RECORD-MALFORMED\]' "$WORK/rp1-grammar.out" || RP1_GRAMMAR_BAD="$RP1_GRAMMAR_BAD $RP1_LABEL:audited-rc$RP1_ARC"
    git -C "$RP1G" reset -q --hard HEAD~1 2>/dev/null
  fi
done <<'RP1GRAMMAR'
unparseable	not json at all
missing-version	{"specs":{},"chores":{}}
version-string	{"setlist_status":"1","specs":{},"chores":{}}
version-future	{"setlist_status":2,"specs":{},"chores":{}}
unknown-top-key	{"setlist_status":1,"specs":{},"chores":{},"extra":true}
unknown-token	{"setlist_status":1,"specs":{"0001":{"status":"finished"}},"chores":{}}
uppercase-token	{"setlist_status":1,"specs":{"0001":{"status":"CLOSED"}},"chores":{}}
unknown-field	{"setlist_status":1,"specs":{"0001":{"status":"active","note":"x"}},"chores":{}}
entry-not-object	{"setlist_status":1,"specs":{"0001":"active"},"chores":{}}
bad-spec-key	{"setlist_status":1,"specs":{"bogus":{"status":"active"}},"chores":{}}
qa-not-token	{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"3/4"}},"chores":{}}
diagram-not-token	{"setlist_status":1,"specs":{"0001":{"status":"closed","diagram":"none"}},"chores":{}}
chore-bad-status	{"setlist_status":1,"specs":{},"chores":{"CHORE-1":{"status":"finished"}}}
chore-files-not-array	{"setlist_status":1,"specs":{},"chores":{"CHORE-1":{"status":"done","files":"x"}}}
chore-bad-key	{"setlist_status":1,"specs":{},"chores":{"chore-1":{"status":"open"}}}
two-documents	{"setlist_status":1}{"setlist_status":1}
RP1GRAMMAR
if [[ "$RP1_GRAMMAR_N" -lt 16 ]]; then
  bad "record grammar: the corpus enumerates the grammar" \
      "only $RP1_GRAMMAR_N cases ran; the corpus is broken and proves almost nothing"
elif [[ -z "$RP1_GRAMMAR_BAD" ]]; then
  ok "record grammar: all $RP1_GRAMMAR_N malformed shapes REFUSE with SLH-RECORD-MALFORMED at the commit and at the audit, on otherwise clean content, and none falls back"
else
  bad "record grammar: all $RP1_GRAMMAR_N malformed shapes REFUSE with SLH-RECORD-MALFORMED at the commit and at the audit, on otherwise clean content, and none falls back" \
      "failures:$RP1_GRAMMAR_BAD"
fi

# The valid twin: a well-formed record edit with the page staged commits clean,
# so the grammar refuses shapes rather than refusing the feature.
printf '{"setlist_status":1,"specs":{"0001":{"status":"built"}},"chores":{}}\n' > "$RP1G/.claude/status.json"
printf '| 0001 | Thing | BUILT | done on branch |\n' >> "$RP1G/specs/STATUS.md"
git -C "$RP1G" add -A >/dev/null 2>&1
if git -C "$RP1G" commit -qm "valid lifecycle flip" >"$WORK/rp1-valid.out" 2>&1; then
  ok "record grammar twin: a well-formed record flip with the page staged commits clean"
else
  bad "record grammar twin: a well-formed record flip with the page staged commits clean" \
      "$(tr '\n' ' ' < "$WORK/rp1-valid.out")"
fi

# --- the muted reader: the caller refuses what the reader did not say -------
# The one-token convention is the mechanism, so it is asserted the way the
# attestation's was: MUTE the reader (a jq that produces nothing at exit 0)
# over a perfectly VALID record, and watch the caller refuse. A crashed reader
# and a silent reader are the same non-answer, and neither is exactly "ok".
# Driven against the shipped library sourced whole, never a re-implementation.
RP1M="$WORK/rp1-muted"
rp1_fixture "$RP1M"
RP1_MUTED_OUT="$(
  # shellcheck disable=SC1091
  . "$ROOT/templates/git-hooks/setlist-hook-lib.sh"
  jq() { return 0; }
  slh_active_specs "$RP1M" "" 2>&1
  printf 'rc=%s\n' "$?"
)"
if printf '%s' "$RP1_MUTED_OUT" | grep -q 'SLH-RECORD-MALFORMED' && printf '%s' "$RP1_MUTED_OUT" | grep -q 'rc=1'; then
  ok "record muted reader: a reader that says nothing at exit 0 over a VALID record is refused by its caller (one token out, and it was not ok)"
else
  bad "record muted reader: a reader that says nothing at exit 0 over a VALID record is refused by its caller (one token out, and it was not ok)" \
      "got: $(printf '%s' "$RP1_MUTED_OUT" | tr '\n' ' ')"
fi

# --- the lifecycle trigger, re-keyed ------------------------------------------
# Structured: a staged record MODIFICATION without the page is refused; the
# ADOPTION commit (the record's addition) is not a flip and is not refused; and
# the advisory gate mirrors both with its own codes.
RP1L="$WORK/rp1-lifecycle"
rp1_fixture "$RP1L"
printf '{"setlist_status":1,"specs":{"0001":{"status":"built"}},"chores":{}}\n' > "$RP1L/.claude/status.json"
git -C "$RP1L" add -A >/dev/null 2>&1
if git -C "$RP1L" commit -qm "record flip alone" >"$WORK/rp1-lc.out" 2>&1; then
  bad "record lifecycle a: a staged record modification without specs/STATUS.md is refused" \
      "it committed: the record and the page can now drift apart at the write moment checkpoint owns"
else
  if grep -q 'SLH-STATUS-MISSING' "$WORK/rp1-lc.out"; then
    ok "record lifecycle a: a staged record modification without specs/STATUS.md is refused (SLH-STATUS-MISSING, the existing code re-keyed)"
  else
    bad "record lifecycle a: a staged record modification without specs/STATUS.md is refused" \
        "refused for another reason: $(tr '\n' ' ' < "$WORK/rp1-lc.out")"
  fi
fi
git -C "$RP1L" reset -q --hard HEAD 2>/dev/null

# The ADOPTION commit: a legacy instance gains the record; the addition is an
# opt-in, not a lifecycle flip, so no page is demanded and the commit lands.
RP1A="$WORK/rp1-adopt"
rp1_fixture "$RP1A"
git -C "$RP1A" rm -q --cached .claude/status.json >/dev/null 2>&1
rm -f "$RP1A/.claude/status.json"
git -C "$RP1A" commit -qm "legacy instance" >/dev/null 2>&1
printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{}}\n' > "$RP1A/.claude/status.json"
git -C "$RP1A" add -A >/dev/null 2>&1
if git -C "$RP1A" commit -qm "adoption" >"$WORK/rp1-adopt.out" 2>&1; then
  ok "record lifecycle c: the ADOPTION commit (record added, page untouched) lands; an opt-in is not a flip"
else
  bad "record lifecycle c: the ADOPTION commit (record added, page untouched) lands; an opt-in is not a flip" \
      "$(tr '\n' ' ' < "$WORK/rp1-adopt.out")"
fi

# --- the audit's record codes, green direction --------------------------------
# (Each was watched RED against the pre-record bytes before its fix existed;
# the observations are in spec 0126 and its commit. These pin the green.)
RP1B="$WORK/rp1-audit-noclose"
rp1_fixture "$RP1B"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed"}},"chores":{}}\n' > "$RP1B/.claude/status.json"
git -C "$RP1B" add -A >/dev/null 2>&1
git -C "$RP1B" -c core.hooksPath=/dev/null commit -qm "record-only factless close" >/dev/null 2>&1
RP1B_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1B" 2>&1)" || true
if printf '%s' "$RP1B_OUT" | grep -q '\[SLH-RECORD-NO-CLOSE\]'; then
  ok "record audit a: a record flip to closed without close facts is a VIOLATION named SLH-RECORD-NO-CLOSE"
else
  bad "record audit a: a record flip to closed without close facts is a VIOLATION named SLH-RECORD-NO-CLOSE" \
      "audit said: $(printf '%s' "$RP1B_OUT" | tail -2 | tr '\n' ' ')"
fi

# --- the same refusal at the MERGE, which nothing asserted until spec 0143 ----
# The kill watch of spec 0143 turned SLH-RECORD-NO-CLOSE's guard in the hook
# library off and the whole suite stayed GREEN: the refusal was asserted only
# against the trunk audit (above) and, as CG-RECORD-NO-CLOSE, against the close
# gate, which 2.8.0 deletes. So a spec branch whose record closes without its
# facts must be REFUSED at pre-merge-commit, by that code, with nothing landing
# on the trunk; and its twin, the same close WITH the facts, must merge, so the
# case refuses the defect and not the close. Watched red first on a library
# with the guard turned off (spec 0143, Progress): the factless merge landed.
rp1_merge_close() { # rp1_merge_close <dir> <facts: yes|no> -> merge rc in RP1MC_RC, output in <dir>.out
  local d="$1"
  rp1_fixture "$d"
  git -C "$d" checkout -qb spec/0001-thing
  printf 'feature\n' > "$d/src/feature.js"
  printf '# Spec 0001\n\nStatus: CLOSED\n\n## Goal\n\nthing\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$d/specs/0001-thing.md"
  printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n' > "$d/specs/STATUS.md"
  if [[ "$2" == "yes" ]]; then
    printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$d/.claude/status.json"
  else
    printf '{"setlist_status":1,"specs":{"0001":{"status":"closed"}},"chores":{}}\n' > "$d/.claude/status.json"
  fi
  git -C "$d" add -A >/dev/null 2>&1
  git -C "$d" -c core.hooksPath=/dev/null commit -qm "close 0001" >/dev/null 2>&1
  git -C "$d" checkout -q main
  git -C "$d" merge --no-ff -q -m "merge spec/0001-thing" spec/0001-thing > "$d.out" 2>&1
  RP1MC_RC=$?
}
RP1MC="$WORK/rp1-merge-noclose"
rp1_merge_close "$RP1MC" no
if [[ "$RP1MC_RC" -ne 0 ]] && ! git -C "$RP1MC" cat-file -e main:src/feature.js 2>/dev/null && grep -q 'SLH-RECORD-NO-CLOSE' "$RP1MC.out"; then
  ok "record merge a: pre-merge-commit REFUSES a spec whose record closes without its close facts (SLH-RECORD-NO-CLOSE), and nothing lands on the trunk"
else
  bad "record merge a: pre-merge-commit REFUSES a spec whose record closes without its close facts (SLH-RECORD-NO-CLOSE), and nothing lands on the trunk" \
      "rc=$RP1MC_RC landed=$(git -C "$RP1MC" cat-file -e main:src/feature.js 2>/dev/null && echo yes || echo no): $(tr '\n' ' ' < "$RP1MC.out" | cut -c1-200)"
fi
RP1MT="$WORK/rp1-merge-close"
rp1_merge_close "$RP1MT" yes
if [[ "$RP1MC_RC" -eq 0 ]] && git -C "$RP1MT" cat-file -e main:src/feature.js 2>/dev/null; then
  ok "record merge b (twin): the same close WITH its facts merges, so the refusal is the facts and not the close"
else
  bad "record merge b (twin): the same close WITH its facts merges, so the refusal is the facts and not the close" \
      "rc=$RP1MC_RC: $(tr '\n' ' ' < "$RP1MT.out" | cut -c1-200)"
fi

RP1C="$WORK/rp1-audit-nospec"
rp1_fixture "$RP1C"
git -C "$RP1C" checkout -qb spec/0002-other
printf '# Spec 0002\n\nStatus: CLOSED\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1C/specs/0002-other.md"
printf '| 0002 | Other | CLOSED | x |\n' >> "$RP1C/specs/STATUS.md"
printf 'code\n' > "$RP1C/src/f.js"
git -C "$RP1C" add -A >/dev/null 2>&1
git -C "$RP1C" -c core.hooksPath=/dev/null commit -qm "close 0002 without recording it" >/dev/null 2>&1
git -C "$RP1C" checkout -q main
git -C "$RP1C" -c core.hooksPath=/dev/null merge -q --no-ff --no-edit spec/0002-other >/dev/null 2>&1
RP1C_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1C" 2>&1)" || true
if printf '%s' "$RP1C_OUT" | grep -q '\[SLH-RECORD-NO-SPEC\]'; then
  ok "record audit b: a merged spec with NO record entry is a VIOLATION named SLH-RECORD-NO-SPEC, and the message names the one-line way out"
else
  bad "record audit b: a merged spec with NO record entry is a VIOLATION named SLH-RECORD-NO-SPEC, and the message names the one-line way out" \
      "audit said: $(printf '%s' "$RP1C_OUT" | tail -2 | tr '\n' ' ')"
fi

RP1D="$WORK/rp1-audit-malformed"
rp1_fixture "$RP1D"
printf 'not json at all\n' > "$RP1D/.claude/status.json"
printf 'docs\n' > "$RP1D/docs.txt"
git -C "$RP1D" add -A >/dev/null 2>&1
git -C "$RP1D" -c core.hooksPath=/dev/null commit -qm "malformed record" >/dev/null 2>&1
RP1D_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1D" 2>&1)" || true
if printf '%s' "$RP1D_OUT" | grep -q '\[SLH-RECORD-MALFORMED\]'; then
  ok "record audit c: a present-and-malformed record is a VIOLATION named SLH-RECORD-MALFORMED, never a fallback to the page readers"
else
  bad "record audit c: a present-and-malformed record is a VIOLATION named SLH-RECORD-MALFORMED, never a fallback to the page readers" \
      "audit said: $(printf '%s' "$RP1D_OUT" | tail -2 | tr '\n' ' ')"
fi

# The honest structured close, BOTH merge shapes, stays clean: the codes above
# refuse hand edits, not the feature.
RP1E="$WORK/rp1-audit-clean"
rp1_fixture "$RP1E"
git -C "$RP1E" checkout -qb spec/0001-thing
printf '# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1E/specs/0001-thing.md"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1E/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1E/specs/STATUS.md" > "$RP1E/specs/STATUS.md.new" && mv "$RP1E/specs/STATUS.md.new" "$RP1E/specs/STATUS.md"
printf 'code\n' > "$RP1E/src/f.js"
git -C "$RP1E" add -A >/dev/null 2>&1
git -C "$RP1E" -c core.hooksPath=/dev/null commit -qm "compliant recorded close" >/dev/null 2>&1
git -C "$RP1E" checkout -q main
git -C "$RP1E" -c core.hooksPath=/dev/null merge -q --no-ff --no-edit spec/0001-thing >/dev/null 2>&1
RP1E_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1E" 2>&1)" || true
if printf '%s' "$RP1E_OUT" | grep -q ' 0 violations'; then
  ok "record audit d: the honest structured --no-ff close audits clean"
else
  bad "record audit d: the honest structured --no-ff close audits clean" \
      "audit said (whole, spec 0180 E-j): $RP1E_OUT"
fi

RP1F="$WORK/rp1-audit-squash"
rp1_fixture "$RP1F"
git -C "$RP1F" checkout -qb spec/0001-thing
printf '# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1F/specs/0001-thing.md"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1F/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1F/specs/STATUS.md" > "$RP1F/specs/STATUS.md.new" && mv "$RP1F/specs/STATUS.md.new" "$RP1F/specs/STATUS.md"
printf 'code\n' > "$RP1F/src/f.js"
git -C "$RP1F" add -A >/dev/null 2>&1
git -C "$RP1F" -c core.hooksPath=/dev/null commit -qm "compliant recorded close" >/dev/null 2>&1
git -C "$RP1F" checkout -q main
git -C "$RP1F" -c core.hooksPath=/dev/null merge --squash spec/0001-thing >/dev/null 2>&1
git -C "$RP1F" -c core.hooksPath=/dev/null commit -qm "squash close of 0001" >/dev/null 2>&1
RP1F_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1F" 2>&1)" || true
if printf '%s' "$RP1F_OUT" | grep -q ' 0 violations'; then
  ok "record audit e: the honest structured SQUASH close audits clean (F4's honest shape, record-verified)"
else
  bad "record audit e: the honest structured SQUASH close audits clean (F4's honest shape, record-verified)" \
      "audit said: $(printf '%s' "$RP1F_OUT" | tail -2 | tr '\n' ' ')"
fi

# --- feature code without a record flip: the structured SLH-CLOSES-NO-SPEC ----
RP1N="$WORK/rp1-noflip"
rp1_fixture "$RP1N"
git -C "$RP1N" checkout -qb spec/0001-thing
printf 'code\n' > "$RP1N/src/f.js"
git -C "$RP1N" add -A >/dev/null 2>&1
git -C "$RP1N" -c core.hooksPath=/dev/null commit -qm "code, no record flip" >/dev/null 2>&1
git -C "$RP1N" checkout -q main
if git -C "$RP1N" merge --no-ff --no-edit spec/0001-thing >"$WORK/rp1-noflip.out" 2>&1; then
  bad "record closes-no-spec: feature code without a record flip or chore is refused at the merge" \
      "the merge landed; the record path lost the closes-no-spec rule"
else
  if grep -q 'SLH-CLOSES-NO-SPEC' "$WORK/rp1-noflip.out"; then
    ok "record closes-no-spec: feature code without a record flip or chore is refused at the merge, and the message names checkpoint"
  else
    bad "record closes-no-spec: feature code without a record flip or chore is refused at the merge" \
        "refused for another reason: $(tr '\n' ' ' < "$WORK/rp1-noflip.out")"
  fi
fi

# --- the chore route through the record ---------------------------------------
RP1CH="$WORK/rp1-chore"
rp1_fixture "$RP1CH"
git -C "$RP1CH" checkout -qb chore/tidy
printf 'tidied\n' > "$RP1CH/src/tidy.js"
printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{"CHORE-001":{"status":"done"}}}\n' > "$RP1CH/.claude/status.json"
printf '- CHORE-001: DONE 2026-08-30. Tidied.\n' >> "$RP1CH/specs/STATUS.md"
git -C "$RP1CH" add -A >/dev/null 2>&1
git -C "$RP1CH" -c core.hooksPath=/dev/null commit -qm "chore recorded in the record" >/dev/null 2>&1
git -C "$RP1CH" checkout -q main
if git -C "$RP1CH" merge --no-ff --no-edit chore/tidy >"$WORK/rp1-chore.out" 2>&1; then
  ok "record chore: a chore newly done in the record authorises its merge (the record half of Part 5b)"
else
  bad "record chore: a chore newly done in the record authorises its merge (the record half of Part 5b)" \
      "$(tr '\n' ' ' < "$WORK/rp1-chore.out")"
fi
# A new instance is born with the record, and its own hooks accept it: the first commit and a page edit after it.
RP1B="$WORK/rp1-born"; rm -rf "$RP1B"; cp -R "$STAMP_TARGET" "$RP1B"; rm -rf "$RP1B/.git"; git_init "$RP1B" >/dev/null 2>&1
git -C "$RP1B" config core.hooksPath .githooks; git -C "$RP1B" add -A >/dev/null 2>&1
git -C "$RP1B" commit -qm "the stamp" >"$WORK/rp1-born.out" 2>&1 < /dev/null; RP1B_RC=$?
printf '\nA note.\n' >> "$RP1B/specs/STATUS.md"; git -C "$RP1B" add specs/STATUS.md >/dev/null 2>&1
git -C "$RP1B" commit -qm "a page edit" >>"$WORK/rp1-born.out" 2>&1 < /dev/null; RP1B_RC="$RP1B_RC $?"
if [[ "$RP1B_RC" == "0 0" ]] && cmp -s "$ROOT/templates/claude/status.json" "$RP1B/.claude/status.json"; then
  ok "record template: a stamped instance holds the record, and its first commit and a page edit land with the hooks armed"
else
  bad "record template: a stamped instance holds the record, and its first commit and a page edit land with the hooks armed" "rc=$RP1B_RC: $(tr '\n' ' ' < "$WORK/rp1-born.out" | cut -c1-300)"
fi
fi; shard_region_end
# <<< SHARD-END record-rp1-early-14

# >>> SHARD-BEGIN rp1-hidden-text-14 tier=fast cost=9
if shard_region rp1-hidden-text-14; then
if [[ ! -d "$RP1_PRE" ]]; then
  skip "record differential, hidden text: SKIPPED, the pre-record hook blobs are not present in this tree (export copy)"
else
  RP1HD="$WORK/rp1-hidden"; rm -rf "$RP1HD"; mkdir -p "$RP1HD"
  # Text a reader sees as an example is no record: a verdict in a quoted fence, a report in a fence and a
  # CLOSED row in a comment, each merged through the hooks and then audited past them, under both generations.
  RP1_HID_BAD=""
  for RP1_CASE in fenced-verdict fenced-report commented-row; do
    for RP1_GEN in pre now; do
      d="$RP1HD/$RP1_CASE-$RP1_GEN"; rp1_fixture "$d"
      git -C "$d" rm -q --cached .claude/status.json >/dev/null 2>&1; rm -f "$d/.claude/status.json"
      RP1_TA="$SCRIPTS/trunk-audit.sh"
      if [[ "$RP1_GEN" == pre ]]; then cp "$RP1_PRE/pre-commit" "$RP1_PRE/pre-merge-commit" "$RP1_PRE/setlist-hook-lib.sh" "$d/.githooks/"; RP1_TA="$RP1_PRE/trunk-audit.sh"; fi
      git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm "a page instance" >/dev/null 2>&1
      git -C "$d" checkout -qb spec/0001-thing 2>/dev/null
      RP1_QA=$'```qa-pass-1\na: PASS\n```'; RP1_REP=$'## Closing report\n\nArchitecture diagram: no impact\n\n'
      case "$RP1_CASE" in
        fenced-verdict) printf '# Spec 0001\n\nStatus: CLOSED\n\n%s````markdown\n%s\n````\n' "$RP1_REP" "$RP1_QA" ;;
        fenced-report)  printf '# Spec 0001\n\nStatus: CLOSED\n\n````markdown\n%s%s\n````\n' "$RP1_REP" "$RP1_QA" ;;
        commented-row)  printf '# Spec 0001\n\nStatus: CLOSED\n\n%s%s\n' "$RP1_REP" "$RP1_QA" ;;
      esac > "$d/specs/0001-thing.md"
      if [[ "$RP1_CASE" == commented-row ]]; then printf '\n<!-- | 0001 | Thing | CLOSED | done | -->\n' >> "$d/specs/STATUS.md"
      else sed -e 's/| ACTIVE |/| CLOSED |/' "$d/specs/STATUS.md" > "$d/STATUS.new" && mv "$d/STATUS.new" "$d/specs/STATUS.md"; fi
      printf 'code\n' > "$d/src/f.js"
      git -C "$d" add -A >/dev/null 2>&1; git -C "$d" -c core.hooksPath=/dev/null commit -qm close >/dev/null 2>&1
      git -C "$d" checkout -q main 2>/dev/null
      git -C "$d" merge --no-ff --no-edit spec/0001-thing > "$d.merge" 2>&1 < /dev/null; RP1_MRC=$?
      git -C "$d" merge --abort >/dev/null 2>&1
      git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff --no-edit spec/0001-thing >/dev/null 2>&1
      bash "$RP1_TA" "$d" > "$d.audit" 2>&1 < /dev/null; RP1_ARC=$?
      printf 'merge %s %s audit %s\n' "$RP1_MRC" "$(grep -oE 'SLH-[A-Z-]+' "$d.merge" | sort -u | tr '\n' ' ')" "$RP1_ARC" > "$d.said"
      [[ "$RP1_MRC" -ne 0 && "$RP1_ARC" -eq 1 ]] && grep -q 'SLH-' "$d.merge" || RP1_HID_BAD="$RP1_HID_BAD $RP1_CASE/$RP1_GEN=[$(cat "$d.said")]"
    done
    cmp -s "$RP1HD/$RP1_CASE-pre.said" "$RP1HD/$RP1_CASE-now.said" || RP1_HID_BAD="$RP1_HID_BAD $RP1_CASE: pre [$(cat "$RP1HD/$RP1_CASE-pre.said")] now [$(cat "$RP1HD/$RP1_CASE-now.said")]"
  done
  if [[ -z "$RP1_HID_BAD" ]]; then
    ok "record differential, hidden text: a fenced verdict, a fenced report and a commented CLOSED row close nothing, at the merge and at the audit, by the same codes under both generations"
  else
    bad "record differential, hidden text: a fenced verdict, a fenced report and a commented CLOSED row close nothing, at the merge and at the audit, by the same codes under both generations" "$RP1_HID_BAD"
  fi
fi
fi; shard_region_end
# <<< SHARD-END rp1-hidden-text-14

# --- THE ABSENCE DIFFERENTIAL: blob-pinned, both directions -------------------
# >>> SHARD-BEGIN rp1-absence-differential tier=push cost=11
if shard_region rp1-absence-differential; then
# A8: the case count is asserted before the agreement is believed, and a
# DISCRIMINATION control proves the harness can see a difference at all, so a
# green here is never green because nothing ran.
if [[ ! -d "$RP1_PRE" ]]; then
  skip "record differential: SKIPPED, the pre-record hook blobs are not present in this tree (export copy)"
else
  RP1DD="$WORK/rp1-diff"; rm -rf "$RP1DD"; mkdir -p "$RP1DD"
  RP1_DIFF_N=0; RP1_DIFF_BAD=""
  for RP1_CASE in clean lifecycle emdash close-merge audit-close; do
    for RP1_GEN in pre now; do
      d="$RP1DD/$RP1_CASE-$RP1_GEN"
      rm -rf "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude" "$d/.githooks"
      git_init "$d"
      # NO .claude/status.json anywhere: this is the legacy instance, and the
      # claim under test is that it cannot tell the generations apart.
      printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$d/.claude/sdd.json"
      printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n' > "$d/specs/STATUS.md"
      printf '# Spec 0001\n\nStatus: ACTIVE\n\n## Goal\n\nthing\n' > "$d/specs/0001-thing.md"
      if [[ "$RP1_GEN" == "pre" ]]; then
        cp "$RP1_PRE/pre-commit" "$RP1_PRE/pre-merge-commit" "$RP1_PRE/setlist-hook-lib.sh" "$d/.githooks/"
        RP1_TA="$RP1_PRE/trunk-audit.sh"
      else
        cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$d/.githooks/"
        RP1_TA="$SCRIPTS/trunk-audit.sh"
      fi
      chmod +x "$d/.githooks/pre-commit" "$d/.githooks/pre-merge-commit"
      printf 'seed\n' > "$d/seed.txt"
      git -C "$d" add -A >/dev/null 2>&1
      git -C "$d" -c core.hooksPath=/dev/null commit -qm seed >/dev/null 2>&1
      git -C "$d" config core.hooksPath .githooks
      : > "$RP1DD/$RP1_CASE-$RP1_GEN.out"
      case "$RP1_CASE" in
        clean)
          printf 'ordinary work\n' > "$d/docs.txt"
          git -C "$d" add -A >/dev/null 2>&1
          lf_jq git -C "$d" commit -qm "clean" >>"$RP1DD/$RP1_CASE-$RP1_GEN.out" 2>&1
          printf 'exit=%s\n' "$?" >> "$RP1DD/$RP1_CASE-$RP1_GEN.out" ;;
        lifecycle)
          printf '# Spec 0001\n\nStatus: BUILT\n\n## Goal\n\nthing\n' > "$d/specs/0001-thing.md"
          git -C "$d" add -A >/dev/null 2>&1
          lf_jq git -C "$d" commit -qm "flip without page" >>"$RP1DD/$RP1_CASE-$RP1_GEN.out" 2>&1
          printf 'exit=%s\n' "$?" >> "$RP1DD/$RP1_CASE-$RP1_GEN.out" ;;
        emdash)
          printf 'a %s b\n' "$EMDASH" > "$d/src/app.js"
          git -C "$d" add -A >/dev/null 2>&1
          lf_jq git -C "$d" commit -qm "emdash" >>"$RP1DD/$RP1_CASE-$RP1_GEN.out" 2>&1
          printf 'exit=%s\n' "$?" >> "$RP1DD/$RP1_CASE-$RP1_GEN.out" ;;
        close-merge)
          git -C "$d" checkout -qb spec/0001-thing 2>/dev/null
          printf '# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$d/specs/0001-thing.md"
          sed -e 's/| ACTIVE |/| CLOSED |/' "$d/specs/STATUS.md" > "$d/specs/STATUS.md.new" && mv "$d/specs/STATUS.md.new" "$d/specs/STATUS.md"
          printf 'code\n' > "$d/src/f.js"
          git -C "$d" add -A >/dev/null 2>&1
          git -C "$d" -c core.hooksPath=/dev/null commit -qm "close" >/dev/null 2>&1
          git -C "$d" checkout -q main 2>/dev/null
          lf_jq git -C "$d" merge --no-ff --no-edit spec/0001-thing >>"$RP1DD/$RP1_CASE-$RP1_GEN.out" 2>&1
          printf 'exit=%s\n' "$?" >> "$RP1DD/$RP1_CASE-$RP1_GEN.out"
          # The merge subject line embeds nothing generation-specific; strip
          # the object names git prints, which differ per repo by hash.
          sed -e 's/[0-9a-f]\{7,40\}/HASH/g' "$RP1DD/$RP1_CASE-$RP1_GEN.out" > "$RP1DD/$RP1_CASE-$RP1_GEN.out.n" && mv "$RP1DD/$RP1_CASE-$RP1_GEN.out.n" "$RP1DD/$RP1_CASE-$RP1_GEN.out" ;;
        audit-close)
          git -C "$d" checkout -qb spec/0001-thing 2>/dev/null
          printf '# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$d/specs/0001-thing.md"
          sed -e 's/| ACTIVE |/| CLOSED |/' "$d/specs/STATUS.md" > "$d/specs/STATUS.md.new" && mv "$d/specs/STATUS.md.new" "$d/specs/STATUS.md"
          printf 'code\n' > "$d/src/f.js"
          git -C "$d" add -A >/dev/null 2>&1
          git -C "$d" -c core.hooksPath=/dev/null commit -qm "close" >/dev/null 2>&1
          git -C "$d" checkout -q main 2>/dev/null
          git -C "$d" -c core.hooksPath=/dev/null merge -q --no-ff --no-edit spec/0001-thing >/dev/null 2>&1
          lf_jq bash "$RP1_TA" "$d" >>"$RP1DD/$RP1_CASE-$RP1_GEN.out" 2>&1
          printf 'exit=%s\n' "$?" >> "$RP1DD/$RP1_CASE-$RP1_GEN.out"
          # The audit echoes the instance path and commit hashes, which differ
          # per generation BY CONSTRUCTION (two fixture dirs); normalise both,
          # because the claim under comparison is behaviour, not the echo.
          sed -e "s#$d#INSTANCE#g" -e "s#^trunk audit: ${d##*/}\$#trunk audit: INSTANCE#" -e 's/[0-9a-f]\{7,40\}/HASH/g' "$RP1DD/$RP1_CASE-$RP1_GEN.out" > "$RP1DD/$RP1_CASE-$RP1_GEN.out.n" && mv "$RP1DD/$RP1_CASE-$RP1_GEN.out.n" "$RP1DD/$RP1_CASE-$RP1_GEN.out" ;;
      esac
    done
    RP1_DIFF_N=$((RP1_DIFF_N + 1))
    norm_escape_coaching "$RP1DD/$RP1_CASE-pre.out"; norm_escape_coaching "$RP1DD/$RP1_CASE-now.out"
    norm_baseline_frame "$RP1DD/$RP1_CASE-pre.out"; norm_baseline_frame "$RP1DD/$RP1_CASE-now.out"
    norm_audit_codes "$RP1DD/$RP1_CASE-pre.out"; norm_audit_codes "$RP1DD/$RP1_CASE-now.out"
    norm_frozen_sigpipe "$RP1DD/$RP1_CASE-pre.out"   # the frozen generation only (spec 0180, E-l)
    if ! cmp -s "$RP1DD/$RP1_CASE-pre.out" "$RP1DD/$RP1_CASE-now.out"; then
      RP1_DIFF_BAD="$RP1_DIFF_BAD $RP1_CASE"
    fi
  done
  if [[ "$RP1_DIFF_N" -eq 5 && -z "$RP1_DIFF_BAD" ]]; then
    ok "record differential: with NO record present, all 5 cases are byte-identical between the pre-record and current generations, at every layer"
  else
    bad "record differential: with NO record present, all 5 cases are byte-identical between the pre-record and current generations, at every layer" \
        "$RP1_DIFF_N of 5 cases compared, differing:${RP1_DIFF_BAD:- none}; absent must mean today's behaviour exactly"
  fi

  # THE DISCRIMINATION CONTROL: a structured input where the generations MUST
  # diverge, so the identity above is evidence about absence rather than about
  # a harness that compares nothing.
  RP1DC="$RP1DD/disc"; rm -rf "$RP1DC-pre" "$RP1DC-now"
  for RP1_GEN in pre now; do
    d="$RP1DC-$RP1_GEN"
    rm -rf "$d"; mkdir -p "$d/src" "$d/specs" "$d/.claude" "$d/.githooks"
    git_init "$d"
    printf '{"trunk":"main","scaffolded":true,"gate_command":"true","scans":{"emdash":true},"roles":{"src":"src","tests":"tests"}}\n' > "$d/.claude/sdd.json"
    printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{}}\n' > "$d/.claude/status.json"
    printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | ACTIVE | wip |\n' > "$d/specs/STATUS.md"
    if [[ "$RP1_GEN" == "pre" ]]; then
      cp "$RP1_PRE/pre-commit" "$RP1_PRE/pre-merge-commit" "$RP1_PRE/setlist-hook-lib.sh" "$d/.githooks/"
    else
      cp "$ROOT/templates/git-hooks/pre-commit" "$ROOT/templates/git-hooks/pre-merge-commit" "$ROOT/templates/git-hooks/setlist-hook-lib.sh" "$d/.githooks/"
    fi
    chmod +x "$d/.githooks/pre-commit" "$d/.githooks/pre-merge-commit"
    printf 'seed\n' > "$d/seed.txt"
    git -C "$d" add -A >/dev/null 2>&1
    git -C "$d" -c core.hooksPath=/dev/null commit -qm seed >/dev/null 2>&1
    git -C "$d" config core.hooksPath .githooks
    printf '{"setlist_status":1,"specs":{"0001":{"status":"FINISHED"}}}\n' > "$d/.claude/status.json"
    printf 'x\n' >> "$d/specs/STATUS.md"
    git -C "$d" add -A >/dev/null 2>&1
    git -C "$d" commit -qm "malformed record" >"$RP1DD/disc-$RP1_GEN.out" 2>&1
    printf 'exit=%s\n' "$?" >> "$RP1DD/disc-$RP1_GEN.out"
  done
  if cmp -s "$RP1DD/disc-pre.out" "$RP1DD/disc-now.out"; then
    bad "record differential control: a structured input DIVERGES between the generations" \
        "the generations agreed on a malformed record, so the identity cases above may be identical because the harness compares nothing"
  else
    ok "record differential control: a structured input DIVERGES between the generations, so the 5-case identity is evidence about absence"
  fi
fi

fi; shard_region_end
# <<< SHARD-END rp1-absence-differential
# --- OWNERSHIP (design section 8): the declared set and the per-file arm ----
# >>> SHARD-BEGIN rp1-ownership tier=push cost=27
if shard_region rp1-ownership; then
# The compliant DECLARING squash close: files declared, files carried, clean.
RP1O1="$WORK/rp1-owns-honest"
rp1_fixture "$RP1O1"
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/feat.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O1/specs/0001-thing.md"
printf 'declared work\n' > "$RP1O1/src/feat.txt"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O1/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1O1/specs/STATUS.md" > "$RP1O1/specs/STATUS.md.new" && mv "$RP1O1/specs/STATUS.md.new" "$RP1O1/specs/STATUS.md"
git -C "$RP1O1" add -A >/dev/null 2>&1
git -C "$RP1O1" -c core.hooksPath=/dev/null commit -qm "declaring squash-shaped close" >/dev/null 2>&1
RP1O1_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1O1" 2>&1)" || true
if printf '%s' "$RP1O1_OUT" | grep -q ' 0 violations'; then
  ok "owns a: the honest declaring squash close passes on shape (its files were declared during the build)"
else
  bad "owns a: the honest declaring squash close passes on shape (its files were declared during the build)" \
      "audit said: $(printf '%s' "$RP1O1_OUT" | tail -2 | tr '\n' ' ')"
fi

# The refusal names BOTH honest exits, because a false-deny without a way out
# teaches the operator to reach for the skip hatch.
RP1O2="$WORK/rp1-owns-exits"
rp1_fixture "$RP1O2"
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/feat.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O2/specs/0001-thing.md"
printf 'declared\n' > "$RP1O2/src/feat.txt"
printf 'forgotten\n' > "$RP1O2/src/extra.txt"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O2/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1O2/specs/STATUS.md" > "$RP1O2/specs/STATUS.md.new" && mv "$RP1O2/specs/STATUS.md.new" "$RP1O2/specs/STATUS.md"
git -C "$RP1O2" add -A >/dev/null 2>&1
git -C "$RP1O2" -c core.hooksPath=/dev/null commit -qm "undeclared extra" >/dev/null 2>&1
RP1O2_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1O2" 2>&1)" || true
if printf '%s' "$RP1O2_OUT" | grep -q '\[SLH-OWNS-UNDECLARED\] "src/extra.txt"' \
   && printf '%s' "$RP1O2_OUT" | grep -q 'checkpoint' \
   && printf '%s' "$RP1O2_OUT" | grep -q -- '--no-ff'; then
  ok "owns b: an undeclared role file in a declaring close refuses naming BOTH honest exits (declare through checkpoint, or the --no-ff route)"
else
  bad "owns b: an undeclared role file in a declaring close refuses naming BOTH honest exits (declare through checkpoint, or the --no-ff route)" \
      "audit said: $(printf '%s' "$RP1O2_OUT" | tail -3 | tr '\n' ' ')"
fi

# The grammar refusals: a glob, a directory, a below-the-heading line. Each is
# an exemption wearing a declaration, and each refuses AT THE ARM rather than
# being read charitably.
RP1_OWNS_BAD_MISS=""; RP1_OWNS_SQ_MISS=""
while IFS='	' read -r RP1_OLBL RP1_OLINE; do
  [[ -n "$RP1_OLBL" ]] || continue
  RP1O3="$WORK/rp1-owns-$RP1_OLBL"
  rp1_fixture "$RP1O3"
  printf '# Spec 0001\n\nStatus: CLOSED\n%s\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' "$RP1_OLINE" > "$RP1O3/specs/0001-thing.md"
  printf 'work\n' > "$RP1O3/src/feat.txt"
  printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O3/.claude/status.json"
  sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1O3/specs/STATUS.md" > "$RP1O3/specs/STATUS.md.new" && mv "$RP1O3/specs/STATUS.md.new" "$RP1O3/specs/STATUS.md"
  git -C "$RP1O3" add -A >/dev/null 2>&1
  git -C "$RP1O3" -c core.hooksPath=/dev/null commit -qm "owns $RP1_OLBL" >/dev/null 2>&1
  bash "$SCRIPTS/trunk-audit.sh" "$RP1O3" 2>&1 | grep -q '\[SLH-OWNS-MALFORMED\]' || RP1_OWNS_BAD_MISS="$RP1_OWNS_BAD_MISS $RP1_OLBL"
  # The same close as a squash landing, with the hooks armed.
  git -C "$RP1O3" branch owns-close; git -C "$RP1O3" reset -q --hard HEAD~1; git -C "$RP1O3" merge -q --squash owns-close >/dev/null 2>&1
  if git -C "$RP1O3" commit -qm "squash $RP1_OLBL" > "$RP1O3.out" 2>&1 < /dev/null || ! grep -q '\[SLH-OWNS-MALFORMED\]' "$RP1O3.out"; then RP1_OWNS_SQ_MISS="$RP1_OWNS_SQ_MISS $RP1_OLBL"; fi
done <<'RP1OWNSBAD'
glob	Owns: src/*.txt
dir	Owns: src/
nospace	Owns:src/feat.txt
dotdot	Owns: src/../secrets.txt
RP1OWNSBAD
# The out-of-range case separately: the declaration sits BELOW the Closing
# report heading, outside what the attestation signs, so it counts for nothing
# and refuses rather than being silently ignored while a human reads it.
RP1O4="$WORK/rp1-owns-range"
rp1_fixture "$RP1O4"
printf '# Spec 0001\n\nStatus: CLOSED\n\n## Closing report\n\nOwns: src/feat.txt\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O4/specs/0001-thing.md"
printf 'work\n' > "$RP1O4/src/feat.txt"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O4/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1O4/specs/STATUS.md" > "$RP1O4/specs/STATUS.md.new" && mv "$RP1O4/specs/STATUS.md.new" "$RP1O4/specs/STATUS.md"
git -C "$RP1O4" add -A >/dev/null 2>&1
git -C "$RP1O4" -c core.hooksPath=/dev/null commit -qm "owns out of range" >/dev/null 2>&1
bash "$SCRIPTS/trunk-audit.sh" "$RP1O4" 2>&1 | grep -q '\[SLH-OWNS-MALFORMED\]' || RP1_OWNS_BAD_MISS="$RP1_OWNS_BAD_MISS out-of-range"
if [[ -z "$RP1_OWNS_BAD_MISS" ]]; then
  ok "owns c: a glob, a directory, a spaceless label, a dot-dot path and an out-of-range line each refuse SLH-OWNS-MALFORMED at the arm that would consume them"
else
  bad "owns c: a glob, a directory, a spaceless label, a dot-dot path and an out-of-range line each refuse SLH-OWNS-MALFORMED at the arm that would consume them" \
      "not refused:$RP1_OWNS_BAD_MISS"
fi

if [[ -z "$RP1_OWNS_SQ_MISS" ]]; then
  ok "owns c squash: a glob, a directory, a spaceless label and a dot-dot path are refused SLH-OWNS-MALFORMED at the squash landing too"
else
  bad "owns c squash: a glob, a directory, a spaceless label and a dot-dot path are refused SLH-OWNS-MALFORMED at the squash landing too" "not refused:$RP1_OWNS_SQ_MISS"
fi

# THE CHORE HALF (F5-2026): the compliant --squash chore close is accepted at
# the COMMIT layer (the squash landing through the real hooks) and at the PUSH
# layer (the audit), and the widening the 2.3.0 leg warned about does not
# occur: an undeclared file beside the chore flip still refuses per file.
RP1O5="$WORK/rp1-owns-chore"
rp1_fixture "$RP1O5"
git -C "$RP1O5" checkout -qb chore/tidy 2>/dev/null
printf 'tidied\n' > "$RP1O5/src/tidy.js"
printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{"CHORE-002":{"status":"done","files":["src/tidy.js"]}}}\n' > "$RP1O5/.claude/status.json"
printf -- '- CHORE-002: DONE 2026-08-30. Tidied.\n' >> "$RP1O5/specs/STATUS.md"
git -C "$RP1O5" add -A >/dev/null 2>&1
git -C "$RP1O5" -c core.hooksPath=/dev/null commit -qm "chore on branch" >/dev/null 2>&1
git -C "$RP1O5" checkout -q main 2>/dev/null
git -C "$RP1O5" merge --squash chore/tidy >/dev/null 2>&1
if git -C "$RP1O5" commit -qm "squash chore close" >"$WORK/rp1-owns-chore.out" 2>&1; then
  ok "owns d (F5-2026): the compliant --squash CHORE close is accepted at the commit layer"
else
  bad "owns d (F5-2026): the compliant --squash CHORE close is accepted at the commit layer" \
      "$(tr '\n' ' ' < "$WORK/rp1-owns-chore.out")"
fi
RP1O5_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1O5" 2>&1)" || true
if printf '%s' "$RP1O5_OUT" | grep -q ' 0 violations'; then
  ok "owns e (F5-2026): the same chore close is accepted at the push layer, so the two layers stop disagreeing"
else
  bad "owns e (F5-2026): the same chore close is accepted at the push layer, so the two layers stop disagreeing" \
      "audit said: $(printf '%s' "$RP1O5_OUT" | tail -2 | tr '\n' ' ')"
fi
# The non-widening control: the chore route exempts ITS declared files only.
RP1O6="$WORK/rp1-owns-chorewide"
rp1_fixture "$RP1O6"
printf 'tidied\n' > "$RP1O6/src/tidy.js"
printf 'smuggled beside the chore\n' > "$RP1O6/src/extra.js"
printf '{"setlist_status":1,"specs":{"0001":{"status":"active"}},"chores":{"CHORE-002":{"status":"done","files":["src/tidy.js"]}}}\n' > "$RP1O6/.claude/status.json"
printf -- '- CHORE-002: DONE 2026-08-30. Tidied.\n' >> "$RP1O6/specs/STATUS.md"
git -C "$RP1O6" add -A >/dev/null 2>&1
git -C "$RP1O6" -c core.hooksPath=/dev/null commit -qm "chore flip with a rider" >/dev/null 2>&1
RP1O6_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1O6" 2>&1)" || true
if printf '%s' "$RP1O6_OUT" | grep -q '\[SLH-OWNS-UNDECLARED\] "src/extra.js"'; then
  ok "owns f (F5-2026 non-widening): a chore flip exempts nothing but its declared files; the rider refuses by name"
else
  bad "owns f (F5-2026 non-widening): a chore flip exempts nothing but its declared files; the rider refuses by name" \
      "audit said: $(printf '%s' "$RP1O6_OUT" | tail -2 | tr '\n' ' ')"
fi

# THE LIBRARY'S HALF AT THE SQUASH LANDING: the same question, asked at the
# earliest layer that can refuse it, with the first honest exit then taken and
# the landing succeeding.
RP1O7="$WORK/rp1-owns-landing"
rp1_fixture "$RP1O7"
git -C "$RP1O7" checkout -qb spec/0001-thing 2>/dev/null
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/feat.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O7/specs/0001-thing.md"
printf 'declared\n' > "$RP1O7/src/feat.txt"
printf 'smuggled\n' > "$RP1O7/src/wip.txt"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O7/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1O7/specs/STATUS.md" > "$RP1O7/specs/STATUS.md.new" && mv "$RP1O7/specs/STATUS.md.new" "$RP1O7/specs/STATUS.md"
git -C "$RP1O7" add -A >/dev/null 2>&1
git -C "$RP1O7" -c core.hooksPath=/dev/null commit -qm "close with smuggle" >/dev/null 2>&1
git -C "$RP1O7" checkout -q main 2>/dev/null
git -C "$RP1O7" merge --squash spec/0001-thing >/dev/null 2>&1
if git -C "$RP1O7" commit -qm "squash close" >"$WORK/rp1-owns-landing.out" 2>&1; then
  bad "owns g: the squash landing refuses the undeclared file at the commit layer too" \
      "the landing succeeded carrying an undeclared role file"
else
  if grep -q 'SLH-OWNS-UNDECLARED' "$WORK/rp1-owns-landing.out"; then
    ok "owns g: the squash landing refuses the undeclared file at the commit layer too"
  else
    bad "owns g: the squash landing refuses the undeclared file at the commit layer too" \
        "refused for another reason: $(tr '\n' ' ' < "$WORK/rp1-owns-landing.out")"
  fi
fi
# The first honest exit: declare it, and the same landing succeeds.
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/feat.txt\nOwns: src/wip.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O7/specs/0001-thing.md"
git -C "$RP1O7" add specs/0001-thing.md >/dev/null 2>&1
if git -C "$RP1O7" commit -qm "squash close, declared" >"$WORK/rp1-owns-landing2.out" 2>&1; then
  ok "owns h: declaring the file (the first honest exit) lets the same landing succeed"
else
  bad "owns h: declaring the file (the first honest exit) lets the same landing succeed" \
      "$(tr '\n' ' ' < "$WORK/rp1-owns-landing2.out")"
fi

# THE DELETION AXIS (2.4.0 leg F7): a deleted path cannot carry unspecced
# content to the trunk, which is the only question the per-file arm is asked.
# The merge arm's own sibling already filters (--diff-filter=A at the
# provenance check); the single-parent arm must not read a deletion as a file
# the close "does not declare". Two closes: 0001 brings src/old.txt declared,
# 0002 brings src/new.txt declared and DELETES src/old.txt.
RP1O8="$WORK/rp1-owns-delete"
rp1_fixture "$RP1O8"
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/old.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O8/specs/0001-thing.md"
printf 'first\n' > "$RP1O8/src/old.txt"
printf '# Spec 0002\n\nStatus: ACTIVE\n\n## Goal\n\nother\n' > "$RP1O8/specs/0002-other.md"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"active"}},"chores":{}}\n' > "$RP1O8/.claude/status.json"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n| 0002 | Other | ACTIVE | wip |\n' > "$RP1O8/specs/STATUS.md"
git -C "$RP1O8" add -A >/dev/null 2>&1
git -C "$RP1O8" -c core.hooksPath=/dev/null commit -qm "declaring close of 0001" >/dev/null 2>&1
printf '# Spec 0002\n\nStatus: CLOSED\nOwns: src/new.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O8/specs/0002-other.md"
printf 'second\n' > "$RP1O8/src/new.txt"
git -C "$RP1O8" rm -q src/old.txt >/dev/null 2>&1
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O8/.claude/status.json"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n| 0002 | Other | CLOSED | done |\n' > "$RP1O8/specs/STATUS.md"
git -C "$RP1O8" add -A >/dev/null 2>&1
git -C "$RP1O8" -c core.hooksPath=/dev/null commit -qm "declaring close of 0002, retiring src/old.txt" >/dev/null 2>&1
RP1O8_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1O8" 2>&1)" || true
if printf '%s' "$RP1O8_OUT" | grep -q ' 0 violations' \
   && ! printf '%s' "$RP1O8_OUT" | grep -q 'SLH-OWNS-UNDECLARED'; then
  ok "owns i (2.4.0 leg F7): a declaring close that DELETES a role-path file audits clean; stop shipping a file is not smuggling one"
else
  bad "owns i (2.4.0 leg F7): a declaring close that DELETES a role-path file audits clean; stop shipping a file is not smuggling one" \
      "audit said: $(printf '%s' "$RP1O8_OUT" | tail -3 | tr '\n' ' ')"
fi

# The false-negative guard beside it: the deletion filter must not mask an
# undeclared ADDITION riding the same close.
RP1O9="$WORK/rp1-owns-delete-smuggle"
rp1_fixture "$RP1O9"
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/old.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O9/specs/0001-thing.md"
printf 'first\n' > "$RP1O9/src/old.txt"
printf '# Spec 0002\n\nStatus: ACTIVE\n\n## Goal\n\nother\n' > "$RP1O9/specs/0002-other.md"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"active"}},"chores":{}}\n' > "$RP1O9/.claude/status.json"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n| 0002 | Other | ACTIVE | wip |\n' > "$RP1O9/specs/STATUS.md"
git -C "$RP1O9" add -A >/dev/null 2>&1
git -C "$RP1O9" -c core.hooksPath=/dev/null commit -qm "declaring close of 0001" >/dev/null 2>&1
printf '# Spec 0002\n\nStatus: CLOSED\nOwns: src/new.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1O9/specs/0002-other.md"
printf 'second\n' > "$RP1O9/src/new.txt"
printf 'smuggled\n' > "$RP1O9/src/sneak.txt"
git -C "$RP1O9" rm -q src/old.txt >/dev/null 2>&1
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1O9/.claude/status.json"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n| 0002 | Other | CLOSED | done |\n' > "$RP1O9/specs/STATUS.md"
git -C "$RP1O9" add -A >/dev/null 2>&1
git -C "$RP1O9" -c core.hooksPath=/dev/null commit -qm "close of 0002 with a rider" >/dev/null 2>&1
RP1O9_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1O9" 2>&1)" || true
if printf '%s' "$RP1O9_OUT" | grep -q '\[SLH-OWNS-UNDECLARED\] "src/sneak.txt"' \
   && ! printf '%s' "$RP1O9_OUT" | grep -q '\[SLH-OWNS-UNDECLARED\] src/old.txt'; then
  ok "owns j (2.4.0 leg F7 guard): the deletion filter does not mask an undeclared addition riding the same close"
else
  bad "owns j (2.4.0 leg F7 guard): the deletion filter does not mask an undeclared addition riding the same close" \
      "audit said: $(printf '%s' "$RP1O9_OUT" | tail -3 | tr '\n' ' ')"
fi

# The library's half at the squash landing: the same deletion, refused today at
# the earliest layer, must land once declared coverage holds for what ARRIVES.
# A REAL `merge --squash` then commit, because the landing arm keys on the
# squash-completion state and a hand-staged equivalent never enters it.
RP1OA="$WORK/rp1-owns-delete-landing"
rp1_fixture "$RP1OA"
printf '# Spec 0001\n\nStatus: CLOSED\nOwns: src/old.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1OA/specs/0001-thing.md"
printf 'first\n' > "$RP1OA/src/old.txt"
printf '# Spec 0002\n\nStatus: ACTIVE\n\n## Goal\n\nother\n' > "$RP1OA/specs/0002-other.md"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"active"}},"chores":{}}\n' > "$RP1OA/.claude/status.json"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n| 0002 | Other | ACTIVE | wip |\n' > "$RP1OA/specs/STATUS.md"
git -C "$RP1OA" add -A >/dev/null 2>&1
git -C "$RP1OA" -c core.hooksPath=/dev/null commit -qm "declaring close of 0001" >/dev/null 2>&1
git -C "$RP1OA" checkout -qb spec/0002-other 2>/dev/null
printf '# Spec 0002\n\nStatus: CLOSED\nOwns: src/new.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1OA/specs/0002-other.md"
printf 'second\n' > "$RP1OA/src/new.txt"
git -C "$RP1OA" rm -q src/old.txt >/dev/null 2>&1
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"},"0002":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1OA/.claude/status.json"
printf '# inv\n\n| Num | Title | Status | Note |\n| --- | --- | --- | --- |\n| 0001 | Thing | CLOSED | done |\n| 0002 | Other | CLOSED | done |\n' > "$RP1OA/specs/STATUS.md"
git -C "$RP1OA" add -A >/dev/null 2>&1
git -C "$RP1OA" -c core.hooksPath=/dev/null commit -qm "build 0002, retiring src/old.txt" >/dev/null 2>&1
git -C "$RP1OA" checkout -q main 2>/dev/null
git -C "$RP1OA" -c merge.ff=true merge --squash spec/0002-other >/dev/null 2>&1
if git -C "$RP1OA" commit -qm "squash close of 0002, retiring src/old.txt" >"$WORK/rp1-owns-del-landing.out" 2>&1; then
  ok "owns k (2.4.0 leg F7): the squash landing accepts a declaring close whose only extra path is a deletion"
else
  bad "owns k (2.4.0 leg F7): the squash landing accepts a declaring close whose only extra path is a deletion" \
      "$(tr '\n' ' ' < "$WORK/rp1-owns-del-landing.out")"
fi

# THE FENCED-QUOTE LAYOUT (2.4.0 leg F1). Until 2.20.0 a fenced copy of the Closing-report template
# ABOVE the declaration ended the hashed range early and the layout refused; the cut now ends at the
# first Closing report heading OUTSIDE a closed fence, in the hash and in this reader alike, so the
# fenced quote is content and the declaration below it is inside the range: accepted at the audit
# and at the close (a real squash landing, which is where the library reads the declaration). A
# quote OUTSIDE a fence still ends the range, and the refusal names the cut and the one-edit fix.
RP1OB="$WORK/rp1-owns-fenced"
rp1_fixture "$RP1OB"
printf '# Spec 0001\n\nStatus: CLOSED\n\nI will fill this in at the close:\n\n```markdown\n## Closing report\n\nArchitecture diagram: <updated in this commit | no impact>\n```\n\nOwns: src/feat.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1OB/specs/0001-thing.md"
printf 'declared\n' > "$RP1OB/src/feat.txt"
printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$RP1OB/.claude/status.json"
sed -e 's/| ACTIVE |/| CLOSED |/' "$RP1OB/specs/STATUS.md" > "$RP1OB/specs/STATUS.md.new" && mv "$RP1OB/specs/STATUS.md.new" "$RP1OB/specs/STATUS.md"
git -C "$RP1OB" add -A >/dev/null 2>&1
git -C "$RP1OB" -c core.hooksPath=/dev/null commit -qm "close with a fenced template quote above the declaration" >/dev/null 2>&1
RP1OB_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1OB" 2>&1)" || true
if printf '%s' "$RP1OB_OUT" | grep -q ' 0 violations' && ! printf '%s' "$RP1OB_OUT" | grep -q 'SLH-OWNS-MALFORMED'; then
  ok "owns l: a fenced template quote above the declaration is content, and the audit accepts the declaring close"
else
  bad "owns l: a fenced template quote above the declaration is content, and the audit accepts the declaring close" \
      "audit said: $(printf '%s' "$RP1OB_OUT" | tail -3 | tr '\n' ' ')"
fi
RP1OL="$WORK/rp1-owns-fenced-landing"
rp1_fixture "$RP1OL"
git -C "$RP1OL" checkout -qb spec/0001-thing 2>/dev/null
cp "$RP1OB/specs/0001-thing.md" "$RP1OL/specs/0001-thing.md"
printf 'declared\n' > "$RP1OL/src/feat.txt"
cp "$RP1OB/.claude/status.json" "$RP1OL/.claude/status.json"
cp "$RP1OB/specs/STATUS.md" "$RP1OL/specs/STATUS.md"
git -C "$RP1OL" add -A >/dev/null 2>&1
git -C "$RP1OL" -c core.hooksPath=/dev/null commit -qm "build and close 0001, a fenced quote above the declaration" >/dev/null 2>&1
git -C "$RP1OL" checkout -q main 2>/dev/null
git -C "$RP1OL" -c merge.ff=true merge --squash spec/0001-thing >/dev/null 2>&1
if git -C "$RP1OL" commit -qm "squash close of 0001" >"$WORK/rp1-owns-fenced-landing.out" 2>&1; then
  ok "owns l close: the squash landing accepts the declaring close with a fenced template quote above the declaration"
else
  bad "owns l close: the squash landing accepts the declaring close with a fenced template quote above the declaration" \
      "$(tr '\n' ' ' < "$WORK/rp1-owns-fenced-landing.out" | cut -c1-400)"
fi
RP1OU="$WORK/rp1-owns-unfenced"
rp1_fixture "$RP1OU"
printf '# Spec 0001\n\nStatus: CLOSED\n\nI will fill this in at the close:\n\n## Closing report\n\nArchitecture diagram: <updated in this commit | no impact>\n\nOwns: src/feat.txt\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' > "$RP1OU/specs/0001-thing.md"
printf 'declared\n' > "$RP1OU/src/feat.txt"
cp "$RP1OB/.claude/status.json" "$RP1OU/.claude/status.json"
cp "$RP1OB/specs/STATUS.md" "$RP1OU/specs/STATUS.md"
git -C "$RP1OU" add -A >/dev/null 2>&1
git -C "$RP1OU" -c core.hooksPath=/dev/null commit -qm "close with an unfenced template quote above the declaration" >/dev/null 2>&1
RP1OU_OUT="$(bash "$SCRIPTS/trunk-audit.sh" "$RP1OU" 2>&1)" || true
if printf '%s' "$RP1OU_OUT" | grep -q '\[SLH-OWNS-MALFORMED\]' \
   && printf '%s' "$RP1OU_OUT" | grep -q 'outside a fenced block' \
   && printf '%s' "$RP1OU_OUT" | grep -q 'fence the quote' \
   && ! printf '%s' "$RP1OU_OUT" | grep -q 'fences included'; then
  ok "owns l2: a quote OUTSIDE a fence above the declaration still refuses, naming the cut outside fences and the one-edit fix"
else
  bad "owns l2: a quote OUTSIDE a fence above the declaration still refuses, naming the cut outside fences and the one-edit fix" \
      "audit said: $(printf '%s' "$RP1OU_OUT" | grep -A2 'SLH-OWNS-MALFORMED' | tr '\n' ' ' | cut -c1-500)"
fi

# The stamp writes the record in both working modes; the refresh neither creates one nor touches one.
RP1T="$WORK/rp1-stamped-team"; sed -e 's/^working_mode=.*/working_mode=team/' "$WORK/answers.txt" > "$WORK/rp1-answers-team.txt"
bash "$SCRIPTS/stamp.sh" "$WORK/rp1-answers-team.txt" "$RP1T" >"$WORK/rp1-stamped-team.out" 2>&1 < /dev/null; RP1T_RC=$?
if [[ "$RP1T_RC" -eq 0 ]] && cmp -s "$ROOT/templates/claude/status.json" "$RP1T/.claude/status.json" && cmp -s "$ROOT/templates/claude/status.json" "$STAMP_TARGET/.claude/status.json"; then
  ok "record delivery a: stamp.sh writes .claude/status.json in both working modes"
else
  bad "record delivery a: stamp.sh writes .claude/status.json in both working modes" "team rc=$RP1T_RC: $(tail -3 "$WORK/rp1-stamped-team.out" | tr '\n' ' ' | cut -c1-300)"
fi
RP1R_BAD=""
for RP1R_K in without with; do
  RP1R="$WORK/rp1-refresh-$RP1R_K"; instance_fixture "$RP1R" 2.7.0 current; git_init "$RP1R" >/dev/null 2>&1
  [[ "$RP1R_K" == without ]] || printf '{ "setlist_status":1,"specs":{"0009":{"status":"parked"}},   "chores":{}}' > "$RP1R/.claude/status.json"
  cp "$RP1R/.claude/status.json" "$RP1R.before" 2>/dev/null
  run_script bash "$SCRIPTS/refresh-instance.sh" --apply "$RP1R"
  [[ "$SCRIPT_RC" -eq 0 ]] || RP1R_BAD="$RP1R_BAD $RP1R_K:rc$SCRIPT_RC"
  if [[ "$RP1R_K" == without ]]; then [[ ! -e "$RP1R/.claude/status.json" ]] || RP1R_BAD="$RP1R_BAD without:created"
  else cmp -s "$RP1R.before" "$RP1R/.claude/status.json" || RP1R_BAD="$RP1R_BAD with:rewritten"; fi
done
if [[ -z "$RP1R_BAD" ]]; then
  ok "record delivery b: a refresh creates no record where there is none and leaves a record byte for byte"
else
  bad "record delivery b: a refresh creates no record where there is none and leaves a record byte for byte" "$RP1R_BAD"
fi

fi; shard_region_end
# <<< SHARD-END rp1-ownership

# --- A NAME CARRYING A CONTROL CHARACTER IS REFUSED BY NAME (spec 0212, item 4; the external audit of 2.15.0, 6.4) ---
# `grep -qxF` reads a pattern holding a newline as two patterns, so an undeclared
# src/declared.js<LF>x matched the declared line src/declared.js at the audit's linear-arm
# ownership site; the library's site missed the file through git's quoting instead. Both
# layers now refuse such a name before any comparison (SLH-PATH-CONTROL-CHAR), the library at
# every commit (Q4 as ruled). The ownership arm reads the record path only (LIN_STRUCTURED), so
# the page instance's case reads the same commit and asserts what it decides (DE15).
# >>> SHARD-BEGIN path-control-0212 tier=fast cost=14
if shard_region path-control-0212; then
pc_close() { # pc_close <dir> <owns-line> <file>... : a declaring squash-shaped close carrying the files, committed past the hooks
  local d="$1" owns="$2" f; shift 2
  printf '# Spec 0001\n\nStatus: CLOSED\nOwns: %s\n\n## Closing report\n\nArchitecture diagram: no impact\n\n```qa-pass-1\na: PASS\n```\n' "$owns" > "$d/specs/0001-thing.md"
  for f in "$@"; do printf 'work\n' > "$d/$f"; done
  printf '{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact"}},"chores":{}}\n' > "$d/.claude/status.json"
  sed -e 's/| ACTIVE |/| CLOSED |/' "$d/specs/STATUS.md" > "$d/specs/STATUS.md.new" && mv "$d/specs/STATUS.md.new" "$d/specs/STATUS.md"
  git -C "$d" add -A >/dev/null 2>&1
}
PC_NL="$(printf 'src/declared.js\nx')"
# Under MSYS or Cygwin, a, b and c read git for Windows' refusal of the name instead (the x64
# reading on 8bcc7ec0: the index refuses a control character 0x01 to 0x1F, and MSYS maps one on disk
# to a private-use character, so the audit read src/declared.js plus three bytes and no hook a name).
# DEL (0x7F) is the exception: the x64 reading on 40694e8c (the PC, 2026-11-05T23:13Z) read git for
# Windows take it at rc 0 and the byte reach git on disk, so the del arms of a and c run the shared
# expectation there (spec 0220, fix round 10).
case "${OSTYPE:-}" in msys*|cygwin*) PC_WIN=1 ;; *) PC_WIN=0 ;; esac
# a: the audit, the grep -qxF reproduction
if [[ "$PC_WIN" == 1 ]]; then platform_name_case "0212 control a" "$PC_NL"; else
PC="$WORK/pc-audit"; rp1_fixture "$PC"; pc_close "$PC" src/declared.js src/declared.js "$PC_NL"
git -C "$PC" -c core.hooksPath=/dev/null commit -qm "declaring close carrying a newline name" >/dev/null 2>&1
run_script bash "$SCRIPTS/trunk-audit.sh" "$PC"
expect_script "0212 control a: an undeclared role name carrying a newline is refused at the audit's ownership site, before the line-by-line match" 1 "[SLH-PATH-CONTROL-CHAR]"
fi
# a, once per class (spec 0220, fix round 8, the fifth leg's F2): the audit's arm is its own text
# (trunk-audit.sh, `*["$SLH_CTRL_CHARS"]*` in lin_per_file), and with a newline the only name it
# met, an audit narrowed to refuse a newline alone passed the whole suite. These cases run one name
# per class; every byte of the set, 0x01 to 0x1F and 0x7F, is read at both sites by i and j below
# (spec 0220, fix round 11).
for PC_CH in tab cr soh esc del; do
  case "$PC_CH" in
    tab) PC_A="$(printf 'src/declared.js\tx')" ;; cr) PC_A="$(printf 'src/declared.js\rx')" ;;
    soh) PC_A="$(printf 'src/declared.js\001x')" ;; esc) PC_A="$(printf 'src/declared.js\033x')" ;; del) PC_A="$(printf 'src/declared.js\177x')" ;;
  esac
  if [[ "$PC_WIN" == 1 && "$PC_CH" != del ]]; then platform_name_case "0212 control a ($PC_CH)" "$PC_A"; continue; fi
  PCA="$WORK/pc-audit-$PC_CH"; rp1_fixture "$PCA"; pc_close "$PCA" src/declared.js src/declared.js "$PC_A"
  git -C "$PCA" -c core.hooksPath=/dev/null commit -qm "declaring close carrying a name with a $PC_CH" >/dev/null 2>&1
  run_script bash "$SCRIPTS/trunk-audit.sh" "$PCA"
  expect_script "0212 control a ($PC_CH): an undeclared role name carrying a $PC_CH is refused at the audit's ownership site, before the line-by-line match" 1 "[SLH-PATH-CONTROL-CHAR]"
done
# b: the library, the same close staged with the hooks armed
if [[ "$PC_WIN" == 1 ]]; then platform_name_case "0212 control b" "$PC_NL"; else
PCB="$WORK/pc-lib"; rp1_fixture "$PCB"; pc_close "$PCB" src/declared.js src/declared.js "$PC_NL"
PCB_OUT="$(git -C "$PCB" commit -qm "declaring close carrying a newline name" 2>&1)"; PCB_RC=$?
if [[ "$PCB_RC" -ne 0 ]] && grep -qF '[SLH-PATH-CONTROL-CHAR]' <<< "$PCB_OUT"; then
  ok "0212 control b: the same close is refused at commit by name, before the ownership loop compares anything"
else
  bad "0212 control b: the same close is refused at commit by name, before the ownership loop compares anything" "rc=$PCB_RC: $(grep -E 'SLH-' <<< "$PCB_OUT" | head -2 | tr '\n' ' ' | cut -c1-260)"
fi
fi
# c: a tab and a carriage return in an ordinary commit's names (the library asks every commit), and
# 0x01, ESC and DEL (spec 0220, fix round 6, the third leg's F5): with only TAB, CR and LF in the
# corpus, a library refusing those three alone passed the whole suite.
for PC_CH in tab cr soh esc del; do
  case "$PC_CH" in
    tab) PC_F="$(printf 'notes\tx.md')" ;; cr) PC_F="$(printf 'notes\rx.md')" ;;
    soh) PC_F="$(printf 'notes\001x.md')" ;; esc) PC_F="$(printf 'notes\033x.md')" ;; del) PC_F="$(printf 'notes\177x.md')" ;;
  esac
  if [[ "$PC_WIN" == 1 && "$PC_CH" != del ]]; then platform_name_case "0212 control c ($PC_CH)" "$PC_F"; continue; fi
  PCC="$WORK/pc-$PC_CH"; rp1_fixture "$PCC"
  printf 'x\n' > "$PCC/$PC_F"; git -C "$PCC" add -A >/dev/null 2>&1
  PCC_OUT="$(git -C "$PCC" commit -qm "a name with a $PC_CH" 2>&1)"; PCC_RC=$?
  if [[ "$PCC_RC" -ne 0 ]] && grep -qF '[SLH-PATH-CONTROL-CHAR]' <<< "$PCC_OUT"; then
    ok "0212 control c ($PC_CH): an ordinary commit staging a name with a $PC_CH is refused by name"
  else
    bad "0212 control c ($PC_CH): an ordinary commit staging a name with a $PC_CH is refused by name" "rc=$PCC_RC: $(head -2 <<< "$PCC_OUT" | tr '\n' ' ' | cut -c1-260)"
  fi
done
# h: A NAME GIT WOULD READ AS PATHSPEC MAGIC (spec 0220, fix round 6, the third leg's F6). A staged
# binary named ":(bad)x.bin" reached `git ls-files -- <name>` as magic, git exited 128, and every
# commit was refused as SLH-AUDIT-GIT-FAILED. The names the library reads from the index and the
# tree go to git as literal pathspecs now. Windows refuses ":" in a name, so there it is the platform's.
PC_MAGIC=':(bad)x.bin'
if [[ "$PC_WIN" == 1 ]]; then platform_name_case "0220 control h" "$PC_MAGIC"; else
PCH="$WORK/pc-magic"; rp1_fixture "$PCH"
printf 'a\000b' > "$PCH/$PC_MAGIC"; git -C "$PCH" add -A >/dev/null 2>&1
PCH_OUT="$(git -C "$PCH" commit -qm "a binary named as pathspec magic" 2>&1)"; PCH_RC=$?
if [[ "$PCH_RC" -eq 0 ]] && ! grep -qF 'SLH-AUDIT-GIT-FAILED' <<< "$PCH_OUT" && git -C "$PCH" ls-files --error-unmatch -- ":(literal)$PC_MAGIC" >/dev/null 2>&1; then
  ok "0220 control h: a binary whose name is pathspec magic commits; the library reads index names literally"
else
  bad "0220 control h: a binary whose name is pathspec magic commits; the library reads index names literally" "rc=$PCH_RC: $(head -2 <<< "$PCH_OUT" | tr '\n' ' ' | cut -c1-260)"
fi
fi
# d: the controls, a declared non-ASCII name and an ordinary name with a space, clean at both layers
PCD="$WORK/pc-ok"; rp1_fixture "$PCD"; PC_UTF="$(printf 'src/caf\303\251.js')"; pc_close "$PCD" "$PC_UTF" "$PC_UTF"
PCD_OUT="$(git -C "$PCD" commit -qm "declaring close, a non-ASCII name" 2>&1)"; PCD_RC=$?
printf 'x\n' > "$PCD/a b.md"; git -C "$PCD" add -A >/dev/null 2>&1
PCD_OUT2="$(git -C "$PCD" commit -qm "a name with a space" 2>&1)"; PCD_RC2=$?
run_script bash "$SCRIPTS/trunk-audit.sh" "$PCD"
if [[ "$PCD_RC" -eq 0 && "$PCD_RC2" -eq 0 && "$SCRIPT_RC" -eq 0 ]] && ! grep -q 'CONTROL-CHAR' <<< "$PCD_OUT$PCD_OUT2$SCRIPT_OUT"; then
  ok "0212 control d: a declared non-ASCII name and a name with a space commit and audit clean"
else
  bad "0212 control d: a declared non-ASCII name and a name with a space commit and audit clean" "rc=$PCD_RC/$PCD_RC2/$SCRIPT_RC: $(grep -E 'SLH-|violations' <<< "$PCD_OUT$PCD_OUT2$SCRIPT_OUT" | head -3 | tr '\n' ' ' | cut -c1-260)"
fi
# f: a DELETION of a control-character name commits (spec 0220, fix round 3, the leg's F9): it is
# compared with nothing, and a 2.15.0 instance holding such a name clears it with git rm. The deleted
# name never enters the list the callers read. A rename of such a name commits as before; an add
# and a modify still refuse. g: the refusal names each offending file as one entry (the leg's F8).
PC_T1="$(printf 'notes\tdel.md')"; PC_T2="$(printf 'notes\tren.md')"; PC_T3="$(printf 'notes\tmod.md')"
if [[ "$PC_WIN" == 1 ]]; then platform_name_case "0220 control f" "$PC_T1"; else
PCF="$WORK/pc-del"; rp1_fixture "$PCF"
printf 'a\n' > "$PCF/$PC_T1"; printf 'b\n' > "$PCF/$PC_T2"; printf 'c\n' > "$PCF/$PC_T3"
git -C "$PCF" add -A >/dev/null 2>&1; git -C "$PCF" -c core.hooksPath=/dev/null commit -qm "three names with a tab, past the hooks" >/dev/null 2>&1
git -C "$PCF" rm -q -- "$PC_T1" >/dev/null 2>&1
PCF_LIST="$( . "$ROOT/templates/git-hooks/setlist-hook-lib.sh"; SLH_REFUSED=0; slh_staged_files "$PCF" )"; PCF_LRC=$?
PCF_OUT="$(git -C "$PCF" commit -qm "remove a name with a tab" 2>&1)"; PCF_RC=$?
if [[ "$PCF_RC" -eq 0 && "$PCF_LRC" -eq 0 && "$PCF_LIST" != *del.md* ]] && ! git -C "$PCF" ls-files --error-unmatch -- "$PC_T1" >/dev/null 2>&1; then
  ok "0220 control f1: a commit that deletes a control-character name commits, and the deleted name is not in the staged list"
else
  bad "0220 control f1: a commit that deletes a control-character name commits, and the deleted name is not in the staged list" "rc=$PCF_RC list-rc=$PCF_LRC list=[$(printf '%s' "$PCF_LIST" | tr '\n\t' '|?')]: $(head -2 <<< "$PCF_OUT" | tr '\n' ' ' | cut -c1-260)"
fi
git -C "$PCF" reset -q --hard >/dev/null 2>&1 # f1 refused leaves its deletion staged; f2 reads its own commit
git -C "$PCF" mv -- "$PC_T2" notes-ren.md >/dev/null 2>&1
PCF_OUT="$(git -C "$PCF" commit -qm "rename a name with a tab" 2>&1)"; PCF_RC=$?
if [[ "$PCF_RC" -eq 0 ]]; then ok "0220 control f2: a rename of a control-character name to a clean one commits"
else bad "0220 control f2: a rename of a control-character name to a clean one commits" "rc=$PCF_RC: $(head -2 <<< "$PCF_OUT" | tr '\n' ' ' | cut -c1-260)"; fi
printf 'changed\n' >> "$PCF/$PC_T3"; git -C "$PCF" add -A >/dev/null 2>&1
PCF_OUT="$(git -C "$PCF" commit -qm "modify a name with a tab" 2>&1)"; PCF_RC=$?
if [[ "$PCF_RC" -ne 0 ]] && grep -qF '[SLH-PATH-CONTROL-CHAR]' <<< "$PCF_OUT"; then ok "0220 control f3: a modify of a control-character name still refuses by name"
else bad "0220 control f3: a modify of a control-character name still refuses by name" "rc=$PCF_RC: $(head -2 <<< "$PCF_OUT" | tr '\n' ' ' | cut -c1-260)"; fi
git -C "$PCF" reset -q >/dev/null 2>&1
fi
# f4: an ADDITION beside an unrelated deletion (spec 0220, fix round 8, the fifth leg's F3). The
# exemption is the deleted name's own: with f1 to f3 each deleting, renaming or modifying alone, a
# library exempting every control-character name whenever the commit deleted any file passed the
# whole suite. f4a deletes a clean file, f4b a different control-character name; each still refuses,
# naming only the added name.
PC_N4="$(printf 'notes\tnew.md')"; PC_O4="$(printf 'notes\told.md')"
if [[ "$PC_WIN" == 1 ]]; then platform_name_case "0220 control f4" "$PC_N4"; else
for PC_V4 in a b; do
  PCF4="$WORK/pc-del-add-$PC_V4"; rp1_fixture "$PCF4"
  if [[ "$PC_V4" == a ]]; then PC_D4=keep.md; else PC_D4="$PC_O4"; fi
  printf 'k\n' > "$PCF4/$PC_D4"; git -C "$PCF4" add -A >/dev/null 2>&1
  git -C "$PCF4" -c core.hooksPath=/dev/null commit -qm "the file f4$PC_V4 deletes, past the hooks" >/dev/null 2>&1
  git -C "$PCF4" rm -q -- "$PC_D4" >/dev/null 2>&1
  printf 'n\n' > "$PCF4/$PC_N4"; git -C "$PCF4" add -A >/dev/null 2>&1
  PCF4_OUT="$(git -C "$PCF4" commit -qm "delete one file, add a name with a tab" 2>&1)"; PCF4_RC=$?
  PCF4_NAMES="$(grep -F '[SLH-PATH-CONTROL-CHAR]' <<< "$PCF4_OUT" | sed -n 's/.*or 0x7F): \(.*\)\. A line-by-line reader.*/\1/p')"
  if [[ "$PCF4_RC" -ne 0 ]] && grep -qF '"notes?new.md"' <<< "$PCF4_NAMES" && ! grep -qF 'old.md' <<< "$PCF4_NAMES" && ! grep -qF 'keep.md' <<< "$PCF4_NAMES"; then
    ok "0220 control f4$PC_V4: a control-character name added beside the deletion of $( [[ "$PC_V4" == a ]] && echo 'a clean file' || echo 'another such name') refuses, naming only the added name"
  else
    bad "0220 control f4$PC_V4: a control-character name added beside the deletion of $( [[ "$PC_V4" == a ]] && echo 'a clean file' || echo 'another such name') refuses, naming only the added name" "rc=$PCF4_RC names=[$PCF4_NAMES]: $(head -2 <<< "$PCF4_OUT" | tr '\n' ' ' | cut -c1-260)"
  fi
done
fi
PC_G1="$(printf 'a\tb.txt')"; PC_G2="$(printf 'c\nd.txt')"; PC_G3="$(printf 'e\nf.txt')"
if [[ "$PC_WIN" == 1 ]]; then platform_name_case "0220 control g" "$PC_G2"; else
PCG="$WORK/pc-list"; rp1_fixture "$PCG"
printf 1 > "$PCG/$PC_G1"; printf 2 > "$PCG/$PC_G2"; printf 3 > "$PCG/$PC_G3"; printf 4 > "$PCG/ok.txt"
git -C "$PCG" add -A >/dev/null 2>&1
PCG_OUT="$(git -C "$PCG" commit -qm "three names with control characters" 2>&1)"; PCG_RC=$?
PCG_NAMES="$(grep -F '[SLH-PATH-CONTROL-CHAR]' <<< "$PCG_OUT" | sed -n 's/.*or 0x7F): \(.*\)\. A line-by-line reader.*/\1/p')"
if [[ "$PCG_RC" -ne 0 ]] && grep -qF '"a?b.txt"' <<< "$PCG_NAMES" && grep -qF '"c?d.txt"' <<< "$PCG_NAMES" && grep -qF '"e?f.txt"' <<< "$PCG_NAMES" \
   && [[ "$(grep -o '"[^"]*"' <<< "$PCG_NAMES" | grep -c .)" -eq 3 ]] && ! grep -qF 'ok.txt' <<< "$PCG_NAMES"; then
  ok "0220 control g: the refusal names each of three control-character names as one entry, and not the clean one"
else
  bad "0220 control g: the refusal names each of three control-character names as one entry, and not the clean one" "rc=$PCG_RC: [$PCG_NAMES] $(head -2 <<< "$PCG_OUT" | tr '\n' ' ' | cut -c1-200)"
fi
fi
# i and j: EVERY REFUSED BYTE, ONE COMMIT PER SITE (spec 0220, fix round 11, the seventh leg's F3). The
# axes above read six bytes of the 32 the set holds, and a library dropping 0x1F from SLH_CTRL_OCTAL
# passed the whole suite. The axis is LITERAL octal here, 0x01 to 0x1F and 0x7F, never read from
# SLH_CTRL_OCTAL: an axis read from the set it guards drops with the byte a mutant drops. Each name
# carries its byte's hex (c01, ..., c1f, c7f), so every entry is told apart. The must-pass neighbours
# are 0x20 and a two-byte UTF-8 character (0xC3 0xA9); a lone 0x80 cannot be created on APFS, which
# refuses a name that is not valid UTF-8. They sort first (a20, ac3a9), so a neighbour refused would
# displace the list's first entry. Under MSYS or Cygwin the bytes git for Windows refuses in the index
# skip by the guard above, once for the set, and DEL is kept (round 10's reading).
PC_AXIS_OCT="001 002 003 004 005 006 007 010 011 012 013 014 015 016 017 020 021 022 023 024 025 026 027 030 031 032 033 034 035 036 037 177"
PC_NB1="$(printf 'a20 x')"; PC_NB2="$(printf 'ac3a9\303\251x')"
if [[ "$PC_WIN" == 1 ]]; then
  platform_name_case "0220 control i/j (0x01 to 0x1F)" "$(printf 'c1f\037x.md')"
  PC_AXIS_RUN="177"
else
  PC_AXIS_RUN="$PC_AXIS_OCT"
fi
PC_AX_N=0; PC_AX_WANT=""
for PC_O in $PC_AXIS_RUN; do
  PC_AX_N=$((PC_AX_N + 1))
  # shellcheck disable=SC2059  # the format IS the byte, by its literal octal
  PC_AX_WANT="$PC_AX_WANT$(printf 'c%02x' "$((8#$PC_O))")"$'\n'
done
# i: the commit layer, the library at pre-commit; slh_bound names shows 20 entries and counts the rest
PCI="$WORK/pc-axis-lib"; rp1_fixture "$PCI"
for PC_O in $PC_AXIS_RUN; do
  # shellcheck disable=SC2059
  printf 'x\n' > "$PCI/$(printf "c%02x\\$PC_O.md" "$((8#$PC_O))")"
done
printf 'x\n' > "$PCI/$PC_NB1.md"; printf 'x\n' > "$PCI/$PC_NB2.md"
git -C "$PCI" add -A >/dev/null 2>&1
PCI_STAGED="$(git -C "$PCI" diff --cached --name-only -z | tr -cd '\000' | wc -c | tr -d ' ')"
PCI_OUT="$(git -C "$PCI" commit -qm "every refused byte in a name, and two neighbours" 2>&1)"; PCI_RC=$?
PCI_NAMES="$(grep -F '[SLH-PATH-CONTROL-CHAR]' <<< "$PCI_OUT" | sed -n 's/.*or 0x7F): \(.*\)\. A line-by-line reader.*/\1/p')"
PCI_GOT="$(grep -o '"c[0-9a-f][0-9a-f]?\.md"' <<< "$PCI_NAMES" | cut -c2-4)"
PCI_SHOWN=$(( PC_AX_N > 20 ? 20 : PC_AX_N ))
PCI_WANT="$(head -n "$PCI_SHOWN" <<< "$PC_AX_WANT")"
PCI_MORE=""; [[ "$PC_AX_N" -le 20 ]] || PCI_MORE=" and $((PC_AX_N - 20)) more"
if [[ "$PCI_RC" -ne 0 && "$PCI_STAGED" -eq $((PC_AX_N + 2)) && "$PCI_GOT" == "$PCI_WANT" ]] \
   && [[ "$(grep -o '"[^"]*"' <<< "$PCI_NAMES" | grep -c .)" -eq "$PCI_SHOWN" ]] \
   && { [[ -z "$PCI_MORE" ]] || grep -qF -- "$PCI_MORE" <<< "$PCI_NAMES"; } \
   && ! grep -qE '"a20|"ac3a9' <<< "$PCI_NAMES"; then
  ok "0220 control i: one commit staging a name for each of the $PC_AX_N refused bytes is refused, every name counted as one entry and neither neighbour (0x20, U+00E9) named"
else
  bad "0220 control i: one commit staging a name for each of the $PC_AX_N refused bytes is refused, every name counted as one entry and neither neighbour (0x20, U+00E9) named" "rc=$PCI_RC staged=$PCI_STAGED shown=[$(tr '\n' ' ' <<< "$PCI_GOT")] names=[$(cut -c1-300 <<< "$PCI_NAMES")]"
fi
# j: the audit's declaring-close arm, one VIOLATION line per name, none for the neighbours
PCJ="$WORK/pc-axis-audit"; rp1_fixture "$PCJ"
PCJ_FILES=()
for PC_O in $PC_AXIS_RUN; do
  # shellcheck disable=SC2059
  PCJ_FILES+=("src/$(printf "c%02x\\$PC_O.js" "$((8#$PC_O))")")
done
pc_close "$PCJ" src/declared.js src/declared.js "${PCJ_FILES[@]}" "src/$PC_NB1.js" "src/$PC_NB2.js"
git -C "$PCJ" -c core.hooksPath=/dev/null commit -qm "declaring close carrying every refused byte in a name" >/dev/null 2>&1
run_script bash "$SCRIPTS/trunk-audit.sh" "$PCJ"
PCJ_LINES="$(grep -F '[SLH-PATH-CONTROL-CHAR]' <<< "$SCRIPT_OUT")"
PCJ_GOT="$(grep -o '"src/c[0-9a-f][0-9a-f]?\.js"' <<< "$PCJ_LINES" | cut -c6-8 | LC_ALL=C sort)"
if [[ "$SCRIPT_RC" -eq 1 && "$(grep -c . <<< "$PCJ_LINES")" -eq "$PC_AX_N" && "$PCJ_GOT" == "$(printf '%s' "$PC_AX_WANT" | LC_ALL=C sort)" ]] \
   && ! grep -qE '"src/a20|"src/ac3a9' <<< "$PCJ_LINES"; then
  ok "0220 control j: the audit's declaring-close arm refuses each of the $PC_AX_N refused bytes in a name on its own VIOLATION line, and neither neighbour as a control character"
else
  bad "0220 control j: the audit's declaring-close arm refuses each of the $PC_AX_N refused bytes in a name on its own VIOLATION line, and neither neighbour as a control character" "rc=$SCRIPT_RC lines=$(grep -c . <<< "$PCJ_LINES") got=[$(tr '\n' ' ' <<< "$PCJ_GOT")]: $(grep -E 'SLH-' <<< "$SCRIPT_OUT" | head -2 | tr '\n' ' ' | cut -c1-240)"
fi
# e: the page instance (no record). The ownership arm is the record path's (LIN_STRUCTURED); a
# page close is judged by its row flip and compares no file with a declaration, so a newline
# name cannot be mismatched there. Asserted as a decision: the page path decides the newline
# name exactly as it decides an ordinary undeclared name.
for PC_E in nl plain; do
  PCE="$WORK/pc-page-$PC_E"; rp1_fixture "$PCE"; git -C "$PCE" rm -q --cached .claude/status.json >/dev/null 2>&1; rm -f "$PCE/.claude/status.json"
  git -C "$PCE" -c core.hooksPath=/dev/null commit -qm "page instance" >/dev/null 2>&1
  if [[ "$PC_E" == nl ]]; then pc_close "$PCE" src/declared.js src/declared.js "$PC_NL"; else pc_close "$PCE" src/declared.js src/declared.js src/other.js; fi
  rm -f "$PCE/.claude/status.json"; git -C "$PCE" add -A >/dev/null 2>&1
  git -C "$PCE" -c core.hooksPath=/dev/null commit -qm "page close" >/dev/null 2>&1
  bash "$SCRIPTS/trunk-audit.sh" "$PCE" > "$PCE.out" 2>&1; printf '%s' "$?" > "$PCE.rc"
done
if [[ "$(cat "$WORK/pc-page-nl.rc")" == "$(cat "$WORK/pc-page-plain.rc")" ]] \
   && [[ "$(grep -c VIOLATION "$WORK/pc-page-nl.out")" == "$(grep -c VIOLATION "$WORK/pc-page-plain.out")" ]]; then
  ok "0212 control e (page): the page path decides a newline name as it decides an ordinary undeclared name (it compares no file with a declaration)"
else
  bad "0212 control e (page): the page path decides a newline name as it decides an ordinary undeclared name (it compares no file with a declaration)" "nl rc=$(cat "$WORK/pc-page-nl.rc") plain rc=$(cat "$WORK/pc-page-plain.rc")"
fi
fi; shard_region_end
# <<< SHARD-END path-control-0212

# --- THE DRIVER KEY ------------------------------------------------------------
# The record's spec entry admits one optional key more, "driver", a non-empty string the checkpoint
# writes at the opening flip beside the header's Driver: line. No verdict reads its value.
# >>> SHARD-BEGIN driver-key-0207 tier=push cost=5
if shard_region driver-key-0207; then
DK_BAD=""; DK_N=0
DKA="$WORK/dk-shapes"; rp1_fixture "$DKA"
while IFS='	' read -r DK_WANT DK_JSON; do
  [[ -n "$DK_WANT" ]] || continue
  DK_N=$((DK_N + 1)); printf '%s\n' "$DK_JSON" > "$DKA/.claude/status.json"; printf '| 0001 | Thing | ACTIVE | driver %s |\n' "$DK_N" >> "$DKA/specs/STATUS.md"
  git -C "$DKA" add -A >/dev/null 2>&1
  if git -C "$DKA" commit -qm "driver $DK_N" > "$DKA.out" 2>&1 < /dev/null; then DK_GOT=ok; elif grep -q '\[SLH-RECORD-MALFORMED\]' "$DKA.out"; then DK_GOT=malformed; else DK_GOT="refused: $(tr '\n' ' ' < "$DKA.out" | cut -c1-120)"; fi
  git -C "$DKA" reset -q --hard HEAD >/dev/null 2>&1
  [[ "$DK_GOT" == "$DK_WANT" ]] || DK_BAD="$DK_BAD $DK_JSON=$DK_GOT"
done <<'DKCORPUS'
ok	{"setlist_status":1,"specs":{"0001":{"status":"active","driver":"a@example.org"}},"chores":{}}
ok	{"setlist_status":1,"specs":{"0001":{"status":"closed","qa_pass_1":"ok","diagram":"no-impact","driver":"a@example.org"}},"chores":{}}
malformed	{"setlist_status":1,"specs":{"0001":{"status":"active","driver":5}},"chores":{}}
malformed	{"setlist_status":1,"specs":{"0001":{"status":"active","driver":""}},"chores":{}}
malformed	{"setlist_status":1,"specs":{"0001":{"status":"active","driver":{}}},"chores":{}}
malformed	{"setlist_status":1,"specs":{"0001":{"status":"active","driver":["a"]}},"chores":{}}
malformed	{"setlist_status":1,"specs":{"0001":{"status":"active","drivers":"a@example.org"}},"chores":{}}
DKCORPUS
if [[ "$DK_N" -eq 7 && -z "$DK_BAD" ]]; then
  ok "0207 driver a: a commit takes a record whose driver is a non-empty string and refuses any other value or spelling as SLH-RECORD-MALFORMED"
else
  bad "0207 driver a: a commit takes a record whose driver is a non-empty string and refuses any other value or spelling as SLH-RECORD-MALFORMED" "$DK_N of 7 read; got:$DK_BAD"
fi

DKG="$WORK/dk-commit"
rp1_fixture "$DKG"
printf '{"setlist_status":1,"specs":{"0001":{"status":"active","driver":"a@example.org"}},"chores":{}}\n' > "$DKG/.claude/status.json"
printf '| 0001 | Thing | ACTIVE | driver recorded |\n' >> "$DKG/specs/STATUS.md"
printf 'docs\n' > "$DKG/docs.txt"
git -C "$DKG" add -A >/dev/null 2>&1
if git -C "$DKG" commit -qm "the flip writes the driver" >"$WORK/dk-commit.out" 2>&1 \
   && DK_AUD="$(bash "$SCRIPTS/trunk-audit.sh" "$DKG" 2>&1)" && ! printf '%s' "$DK_AUD" | grep -q 'SLH-RECORD-MALFORMED'; then
  ok "0207 driver b: a record carrying driver commits clean through pre-commit and the trunk audit reads it without SLH-RECORD-MALFORMED"
else
  bad "0207 driver b: a record carrying driver commits clean through pre-commit and the trunk audit reads it without SLH-RECORD-MALFORMED" \
      "$(tr '\n' ' ' < "$WORK/dk-commit.out" | cut -c1-300) $(printf '%s' "${DK_AUD:-}" | grep -m1 'SLH-' | cut -c1-300)"
fi

fi; shard_region_end
# <<< SHARD-END driver-key-0207
