#!/usr/bin/env bash
# spec-attest.sh - write and sign the approval attestation of a spec.
#
# WHAT THIS IS FOR, and the rest of this file follows from the sentence:
# a signature proves a KEY WAS USED, it does not prove a PERSON DECIDED. This
# script exists to be run in an INTERACTIVE session where a human is present,
# because that is the only moment at which the two coincide. A headless run
# that can reach the key can produce everything below and prove nothing about
# approval; the framework cannot stop that, so it makes the instance DECLARE
# where its key lives and prints that declaration at every verification.
#
# WHAT IT WRITES:
#   specs/attest/NNNN.json   the document, fixed schema, verdict APPROVED
#   specs/attest/NNNN.sig    a detached ssh signature over those exact bytes
#
# WHY NOT INSIDE THE SPEC FILE. The signature would live inside the bytes it
# signs, and making that work needs a second exclusion in the hashed range
# beside the `Spec-hash:` one. The existing exclusion needed a paragraph of
# justification in spec-hash.sh for exactly this reason, and two interacting
# exclusions in a hashed range is a place defects live.
#
# WHY NOT specs/NNNN-<slug>.<ext>. That namespace has produced two identity
# defects already (a sort-order defect, and the SLH-SPEC-DUPLICATE
# family). Introducing a third file family into it is asking for the third.
#
# THE HASH IS the one in scripts/spec-hash.sh, called rather than reimplemented. The
# recipe has three implementations in deliberate lockstep and the suite pins
# that count; a fourth here would be a fourth thing that can drift, for no gain
# in a script that can always reach the plugin tree.
#
# Usage: spec-attest.sh <spec-file> [--key <path>] [--approver <identity>]
# Exit:  0 written and signed; 1 on a usage or input error; 3 when a required
#        tool is absent (reported, never silently skipped, per BL-001).

set -u

# THE ONE PRINTER: the head of the hook library in the plugin tree this script ships in. When it is absent
# the refusal prints fixed text with its code and its Next line, and no value.
__say_lib="$(cd "$(dirname "${BASH_SOURCE[0]}")/../templates/git-hooks" 2>/dev/null && pwd || :)/setlist-hook-lib.sh" # fail-open-ok: a plugin tree without templates/git-hooks leaves this path unresolved, and the test below falls back to the fixed refusal
# shellcheck disable=SC2034  # read by the library guard
SLH_READERS_ONLY=$$
# shellcheck disable=SC1090  # the library at a computed path
[ -f "$__say_lib" ] && . "$__say_lib"; unset SLH_READERS_ONLY __say_lib
die() { # die <message> [<next>]: the message, then the Next text, when given, on its own line
  if [ "$(type -t slh_say)" = function ]; then slh_say 2 "spec-attest.sh" "%t Next: %t" "$1" "${2:-}"
  else printf '%s\n' "spec-attest.sh: [ST-PLUGIN-TREE-INCOMPLETE] the hook library of the plugin tree did not load, so this refusal is not printed." "Next: reinstall the Setlist plugin the way it was installed (the README's Install section has the commands), then run the command again." >&2; fi
  exit 1
}

SPEC=""; SIGNING_FILE=""; APPROVER=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --key)      [ "$#" -ge 2 ] || die "[ST-USAGE] --key needs the path of the private signing key after it." "run /setlist:checkpoint again with only --key <path> and --approver <identity> beside the spec file."
                SIGNING_FILE="$2"; shift 2 ;;
    --approver) [ "$#" -ge 2 ] || die "[ST-USAGE] --approver needs an identity after it." "run /setlist:checkpoint again with only --key <path> and --approver <identity> beside the spec file."
                APPROVER="$2"; shift 2 ;;
    -h|--help)  sed -n '2,32p' "$0"; exit 0 ;;
    -*)         die "[ST-USAGE] unknown option $1" "run /setlist:checkpoint again with only --key <path> and --approver <identity> beside the spec file." ;;
    *)          SPEC="$1"; shift ;;
  esac
done

if [ -z "$SPEC" ] || [ ! -f "$SPEC" ]; then
  die "[ST-ARG-NOT-FOUND] no such spec file: ${SPEC:-<none>}" "run /setlist:checkpoint again with the path of the spec file, for example specs/0012-name.md."
fi

# EVERY VALUE THIS SCRIPT QUOTES GOES THROUGH THE PRINTER: the
# file name and path of the spec, the approver (a git config value) and the custody (a value of .claude/sdd.json) are
# text the repository controls. The text bound of the hook library of this plugin tree; an ordinary value prints as
# it stands. Without the library every byte outside the path set prints as ?.
SA_LIB="$(cd "$(dirname "$0")/.." && pwd)/templates/git-hooks/setlist-hook-lib.sh"
if [ -f "$SA_LIB" ]; then
  # shellcheck source=/dev/null
  . "$SA_LIB"
  sa_text() { slh_bound text "$1"; }
else
  sa_text() { printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9._/ :;+=@,()-' '?'; }
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJ="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

# THE NUMBER COMES FROM THE FILENAME, and it is checked rather than assumed:
# a spec file that does not carry a number in the shape the hooks look for
# would produce an attestation the verifier can never find, which is a silent
# no-op wearing a success message.
BASE="${SPEC##*/}"
NUM="${BASE%%-*}"
case "$NUM" in
  [0-9][0-9][0-9][0-9]*) ;;
  *) die "[ST-USAGE] $BASE does not begin with a spec number, so no attestation path can be derived" "run /setlist:checkpoint again on the spec file whose name begins with its number, for example specs/0012-name.md." ;;
esac

# The custody declaration is READ rather than assumed, and a project that has
# not declared one is told so instead of getting a document nothing will accept.
CUSTODY=""
# JQ IS PROBED BEFORE THE CUSTODY IS READ, so a missing jq is named as itself and never reads as an undeclared custody.
if [ -f "$PROJ/.claude/sdd.json" ]; then
  { command -v jq >/dev/null 2>&1 && [ "$(printf '{"probe":"x"}' | jq -r '.probe' 2>/dev/null)" = "x" ]; } \
    || die "[ST-NO-JQ] jq is missing or does not run, so the attestation custody in .claude/sdd.json cannot be read." "install or reinstall jq (jq --version names the failure), then approve the spec again with /setlist:checkpoint."
fi
if [ -f "$PROJ/.claude/sdd.json" ] && command -v jq >/dev/null 2>&1; then
  CUSTODY="$(jq -r '.attestation.custody // ""' "$PROJ/.claude/sdd.json" 2>/dev/null || printf '')"
fi
if [ -z "$CUSTODY" ]; then
  die "[ST-ATTEST-UNDECLARED] .claude/sdd.json declares no attestation custody. Refusing rather than writing a document nothing will accept." 'declare it in .claude/sdd.json as "attestation": {"required": true, "custody": "signer", "verify_with": ".claude/approvers.pub"}, then approve the spec again with /setlist:checkpoint.'
fi
# CUSTODY C HAS NO KEY BY DESIGN: under "forge" this writes the DOCUMENT and
# signs nothing. The document is a claim the forge check verifies when the flip
# reaches the protected trunk through a pull request; it is not an approval
# until it lands, and the output below says so rather than letting a written
# file read as one.
FORGE_ARM=0
[ "$CUSTODY" = "forge" ] && FORGE_ARM=1

HASH="$(bash "$ROOT/scripts/spec-hash.sh" "$SPEC")" || HASH=""
if [ -z "$HASH" ]; then
  printf 'spec-attest.sh: could not compute the spec hash, so there is nothing to bind an approval to.\n' >&2
  printf '  A missing sha256 tool reports here rather than producing an attestation over an empty digest.\n' >&2
  printf 'Next: do what the Next line of the message above names, then approve the spec again with /setlist:checkpoint.\n' >&2
  exit 3
fi

if [ "$FORGE_ARM" -eq 0 ] && ! command -v ssh-keygen >/dev/null 2>&1; then
  if [ "$(type -t slh_say)" = function ]; then
    slh_say 2 "spec-attest.sh" "[ST-TOOL-MISSING] ssh-keygen is required to sign and is not installed. Next: install OpenSSH 8.0 or later, which carries ssh-keygen -Y sign, then approve the spec again with /setlist:checkpoint."
  else
    printf '%s\n' "spec-attest.sh: [ST-TOOL-MISSING] ssh-keygen is required to sign and is not installed." "Next: install OpenSSH 8.0 or later, which carries ssh-keygen -Y sign, then approve the spec again with /setlist:checkpoint." >&2
  fi
  exit 3
fi

# The identity written into the document is the identity the verifier looks up
# in the allowed-signers file, so it defaults to the committer email: the two
# are the same person and a mismatch is the commonest first-run failure.
[ -n "$APPROVER" ] || APPROVER="$(git config --get user.email 2>/dev/null || printf '')"
if [ -z "$APPROVER" ]; then
  die "[ST-NO-APPROVER] no approver identity." "set git user.email here (git config user.email <your address>), then approve the spec again with /setlist:checkpoint."
fi

PLUGIN_VERSION="$(jq -r '.version // ""' "$ROOT/.claude-plugin/plugin.json" 2>/dev/null || printf '')"

mkdir -p "$PROJ/specs/attest"
DOC="$PROJ/specs/attest/${NUM}.json"
SIG="$PROJ/specs/attest/${NUM}.sig"

# The `spec` field is repo-relative, because that is what the verifier compares
# it against. An absolute path here would be a SUBJECT-MISMATCH on every
# machine but this one.
REL="${SPEC#"$PROJ"/}"
REL="${REL#./}"

cat > "$DOC" <<JSONEOF
{
  "setlist_attestation": 1,
  "spec": "$REL",
  "spec_number": "$NUM",
  "spec_hash": "$HASH",
  "verdict": "APPROVED",
  "approver": "$APPROVER",
  "custody": "$CUSTODY",
  "tool": "setlist/checkpoint",
  "tool_version": "$PLUGIN_VERSION",
  "at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "notes": ""
}
JSONEOF

if [ "$FORGE_ARM" -eq 1 ]; then
  printf 'spec-attest.sh: wrote %s (forge custody: no signature, by design)\n' "specs/attest/${NUM}.json"
  printf '  spec:     %s\n' "$(sa_text "$REL")"
  printf '  hash:     %s\n' "$HASH"
  printf '  approver: %s (a label; the forge'"'"'s review is the custody)\n' "$(sa_text "$APPROVER")"
  printf '  custody:  forge\n'
  printf '  This document is a CLAIM the forge check verifies, not an approval until the\n'
  printf '  ACTIVE flip that carries it reaches the protected trunk through a reviewed\n'
  printf '  pull request. Locally the hooks verify its bytes and defer the approval to\n'
  printf '  the check by name. Stage it in the SAME commit as the ACTIVE flip and the\n'
  printf '  Spec-hash, and land that commit through a pull request.\n'
  exit 0
fi

# THE SIGNATURE IS NAMESPACED. A signature made with the same key for some
# other purpose must not verify as an approval, and the namespace is what makes
# that true rather than hoped.
if [ -n "$SIGNING_FILE" ]; then
  set -- -f "$SIGNING_FILE"
else
  set --
fi
if ! ssh-keygen -Y sign "$@" -n setlist-attestation "$DOC" >/dev/null 2>&1; then
  rm -f "$DOC"
  die "[ST-SIGN-FAILED] ssh-keygen -Y sign failed, so no attestation was written. Nothing partial is left behind: an unsigned document reads as an absent one to the verifier, which would be a refusal nobody could explain." "load your signing key into ssh-agent (ssh-add <path-to-private-key>), then approve the spec again with /setlist:checkpoint."
fi
mv "$DOC.sig" "$SIG"

printf 'spec-attest.sh: wrote %s and %s\n' "specs/attest/${NUM}.json" "specs/attest/${NUM}.sig"
printf '  spec:     %s\n' "$(sa_text "$REL")"
printf '  hash:     %s\n' "$HASH"
printf '  approver: %s\n' "$(sa_text "$APPROVER")"
printf '  custody:  %s\n' "$(sa_text "$CUSTODY")"
if [ "$CUSTODY" = "ci-secret" ]; then
  printf '  NOTE: ci-secret custody means a key the build process can reach. This\n' >&2
  printf '  establishes that a run had the key, NOT that a person approved. The\n' >&2
  printf '  verifier says so on every verification, including the ones that pass.\n' >&2
fi
printf '  Stage both files in the SAME commit as the ACTIVE flip and the Spec-hash.\n'
exit 0
