---
name: board
description: Use before a spec goes ACTIVE, or when asked who is working on which spec, what is claimed, in flight or stale, whether two specs collide, or which spec number is free next.
argument-hint: "[--offline]"
---

On any conflict the edition wins.

Run it:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh"            # live: git ls-remote, then a fetch of tips not here
bash "${CLAUDE_PLUGIN_ROOT}/scripts/board.sh" --offline  # the last fetch alone, with its age
```

Then tell the engineer what it printed, in this order: where it read from (live,
the last fetch and its age, or no remote), every collision it named, the stale
claims, and the next number. Quote each collision line as the script wrote it;
do not soften or merge them.

It reads the trunk and each `spec/` branch of the remote (the trunk's upstream,
else `origin`). The live
read fetches remote-tracking refs and changes no working tree and no local
branch, so it needs no ask. A stale claim is an ACTIVE spec whose branch has
had no commit for `stale_days` (`.claude/sdd.json`, default 7); with no branch,
the last trunk commit of its spec file counts. The count of
ACTIVE specs per driver is a count and never a limit.

It REFUSES NOTHING: the guarantee on two specs that declare one file is the close-time refusal
(`SLH-OWNS-OVERLAP`). It cannot see a claim nobody pushed, so a clean
board means nothing pushed collides, not that nothing collides. If the engineer
wants a collision resolved, that is the checkpoint's work (renumber the later cut
before it merges, merge the trunk into a branch, park a stale claim with a reason
and a trigger) and it is done only on their word.

Exit 2 means the script could not read and says why (no repository, no
`.claude/sdd.json`, no usable `jq`, a git read that failed); report that line
as it stands.

## Gotchas (field-observed)

None observed yet.
