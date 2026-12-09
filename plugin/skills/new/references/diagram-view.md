# The generated diagram view

Read on demand from `/setlist:new` (its SKILL.md names when).

- The generated diagram view is a default line, none. A user who names it is
  asked: "Is there a command that prints this project's structure as one
  Mermaid block (an import graph, a schema dump)?" A yes records it in
  `.claude/sdd.json` beside `gate_command`, and its committed output under
  `docs/diagrams/generated/` is then required to equal what it prints at every
  close. A no records nothing, which is the right default: the framework ships
  no extractor, and a declared command that does not run refuses the close
  rather than degrading.
