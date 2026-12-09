# What the stamp emits

Read on demand from `/setlist:new` (its SKILL.md names when).

The stamp emits every framework-fixed file, including the four session hooks
(enabled; each documents its one-line disable in its header), the git hooks,
the trunk audit and the forge check beside it, `.github/workflows/
setlist-forge-check.yml` (the check as a required status check, `setlist forge
check`) and `.github/CODEOWNERS` (the four protected paths under an `@OWNER`
slot that phase 2 fills with the owner the human names for the enforcement
layer, a team or a handle, asked in the interview and never inferred from the
plugin's own metadata or its author; with no answer the slot stands, and a
standing slot is a validate finding; the full set only: a stamp told
`profile=solo` leaves it out, records `"profile": "solo"` in `sdd.json`, and
`/setlist:upgrade grow` delivers it later), the `gates` block in `sdd.json` (three
empty tiers `/scaffold` records beside `gate_command`), `specs/TEMPLATE.md`
extracted from the edition, the committed edition copy, the `verify` skill
(Claude Code asks for it before a commit; it runs `gate_command` and reports,
and refuses nothing), and `AGENTS.md` beside
`CLAUDE.md` (a pointer to it and to the edition for agents that read
`AGENTS.md`, never a second copy of the golden rules). Do not regenerate
any stamped file by hand. Requiring the check on the trunk is the user's act at
their forge; name it in the hand-off rather than assuming it.
