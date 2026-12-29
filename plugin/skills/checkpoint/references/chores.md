# Chores: the branch, the archive line and the record

- Chores: small ones commit directly on the trunk like docs-only changes;
  larger ones get `chore/<slug>` and merge `--no-ff`. **A chore branch that
  touches a role path must record its completion in specs/STATUS.md in the SAME
  commit**, in the archive-line form:

      - CHORE-007: DONE 2026-08-02. Renamed the duplicate helper in src/parse.js.

  `DONE` is the first token after the colon. The hooks read this line only where
  there is no status record; with one they read the record (below). The merge is
  refused without the one they read.
- **Chores:** record the chore under `chores.<id>` with its `files` (the
  declared set the audit checks per file) as the chore is worked, and flip
  `status` to `"done"` beside the archive line.
