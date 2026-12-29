# Gotchas (field-observed)

- A session may run a
  checkpoint duty inline (a Builder opening its spec branch, a close merging
  once the close checklist in SKILL.md passes) provided it executes the same checklist.
- Stage first, then commit as its own command, so what is staged is seen
  before it is committed.
- Pasted tool output is new content, and a QA report pasted verbatim can carry
  an em-dash the scan refuses. Fix the paste before staging, or, for a file that
  must hold the text as it was, list its path in `scan_exclusions` in
  `.claude/sdd.json`: the em-dash and secret scans exempt those paths alone.
- "The push succeeded" is not "CI is green"; only reading the run is.
- Do not invent a branch per environment. The deployment is gated by the
  TRIGGER (a tag, a dispatch,
  an approval), not by which branch the code sits on. If an instance really
  needs one, that is a decision for an ADR.
- If this repository EXPORTS its own `.github/` (a template, plugin, or
  starter repo), a `runs-on:` change goes through whatever
  repository-conditional
  expression the workflow already uses, never a hardcoded self-hosted label,
  or the published copy's jobs queue forever.
- Never accept temporary broad write access to live infrastructure "just to get
  unblocked": anything pasted into a transcript is compromised whatever is
  revoked afterwards. Ask for a read-only scoped
  token and write a local script the developer runs themselves.
- Do not print a generated secret to check it. Pipe it into the write-only
  store, and verify by reading back the STORE, never the value.
- Sessions misreport hook denials: a command the session's bypass deny stops ran
  none of its parts; one a git hook refuses ran every part before the refusal.
  After any deny, re-read `git status` and the current branch
  before acting on your own account of what happened.
