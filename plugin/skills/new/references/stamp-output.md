# What the stamp emits

Do not regenerate any stamped file by hand. What the stamp leaves for you:

- **`.github/CODEOWNERS`** (the full set only) stands with an `@OWNER` slot. Phase 2
  fills it with the owner the human names for the enforcement layer, a team or a
  handle, asked in the interview and never inferred from the plugin's own metadata
  or its author. With no answer the slot stands, and a standing slot is a validate
  finding.
- **The forge check** binds only where the trunk requires the status check
  `setlist forge check`. That is the user's act at their forge: name it in the
  hand-off.
- **A session hook** is disabled by removing its entry from
  `.claude/settings.json`; tell the user when they ask.
