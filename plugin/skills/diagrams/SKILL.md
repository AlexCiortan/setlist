---
name: diagrams
description: Use when drawing, changing or checking a diagram of a Setlist project's own architecture, flows, states, data model or design options, or when a spec's close must bring one up to date.
---

For a
retrofit's first diagrams of an existing codebase, read the edition's Part:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/part.sh" 8b`. On any conflict the edition
wins. Type references load on demand, only when you are drawing that type:
`${CLAUDE_PLUGIN_ROOT}/skills/diagrams/references/flowchart.md`,
`${CLAUDE_PLUGIN_ROOT}/skills/diagrams/references/sequence.md`,
`${CLAUDE_PLUGIN_ROOT}/skills/diagrams/references/state.md`,
`${CLAUDE_PLUGIN_ROOT}/skills/diagrams/references/er-and-class.md`,
`${CLAUDE_PLUGIN_ROOT}/skills/diagrams/references/comparison.md`.

The switch, first. The close checks in "At close" run once the trunk, as it
stands before the close, has a file under `docs/diagrams/` with a `Synced by:`
line, or a `diagram_command` in `.claude/sdd.json`; an empty directory arms
nothing, and the close that adds the first such file answers
`updated in this commit`. Opting in is a chore of its
own, never a side effect of an upgrade.

- **When to draw.** A diagram earns its place when a cold reader sees a
  mechanism they would otherwise assemble from prose. If a sentence says it
  faster, write the sentence.
- **What to draw.** The MECHANISM, not its name: the path a request takes, the
  boundary crossed, the hop added, the data that moves. As much as the decision
  turns on and no more. Comparing options: draw the DIFFERENCE, side by side,
  never two labeled boxes. One figure, one claim; a second claim is a second
  figure.
- **What a diagram may not do.** A diagram is a set of claims about the tree on
  the trunk, held to the standard a Closing report is held to. Never invent
  topology: no box for a component that does not exist, no arrow for a call
  that is not made, no boundary the code does not draw. Keep exact names: a
  node is named by the path or module it draws, an arrow by the protocol,
  command, API path or event it carries, exactly as the code spells it, never a
  paraphrase. Label every arrow, and drop a label only when both endpoints
  already state everything the label would (the protocol, the action, the
  direction, whether the call is synchronous, and any boundary crossed). **One
  sense per arrow, named in its label**, not one sense per figure. Line
  ranges are not evidence: they are true at one commit and false at the next. A
  rendered image is never source. After the baseline, no wholesale re-scan
  replaces a diagram: diagrams are edited in closing commits.
- **Artifact first, twelve nodes.** Draw the candidate before reading any
  rendering detail: one main path, at most twelve primary nodes. Over twelve,
  split into a child under a directory named for the parent node. **Where there
  is no child to split into** (a diagram inline in a README or an ADR), cut the
  node whose absence costs the reader least, and say in the prose that it is
  not drawn. Validate reports the count and refuses nothing.
- **Edge labels use the pipe form: `-->|"text"|`.** The node reader
  also reads the inline form (`a -- text --> b`, and its dotted and thick
  spellings) as an edge label; keep to the pipe form.
- **Legible, not only true: four ceilings beside the twelve nodes.** At most
  **twelve edges**. No arrow label over **45 characters**, counting the text
  between the quotes. At most **400 characters** of arrow-label text across the
  whole figure. **No subgraph as an edge endpoint**: an arrow starts and ends on
  a node, never on a box, or it lands on the box's border with nothing under it.
  And **a label that needs a clause belongs in the prose under the figure**: the
  arrow carries its verb and its object (the command, the read, the event), and
  a condition, a consequence or an exception after it goes in the sentences that
  say what the figure encodes. Nothing mechanical reads
  these ceilings; the drawer holds them.

## The routing test

| The question the reader has | The type | Where it lives |
|---|---|---|
| What are the pieces and which talk to which, including approval chains, CI and runbooks (the workflow question) and pipelines and lineage (the data-flow question, with `Encodes:` naming the rule the arrows assert) | `flowchart` | L2 in the document a reader opens (usually `steering/structure.md`), L3 under `docs/diagrams/components/` |
| What happens, in order, when X | `sequenceDiagram` | `docs/diagrams/flows/`, born in the spec's Design sketch |
| What states can this thing be in, with its retries and terminal outcomes (the lifecycle question) | `stateDiagram-v2` | beside the component it belongs to |
| What is the shape of the data | `erDiagram` or `classDiagram` | `structure.md`'s core-model section |
| What changes between two options | two small diagrams showing the DIFFERENCE | the spec's Design sketch, or an ADR |

## Altitudes and layout

L1 context (`docs/diagrams/context.md`), L2 containers (below), L3 components
(`docs/diagrams/components/<role-path>.md`, one file per role path or module,
named by the path it draws), L4 never hand-drawn
(`docs/diagrams/generated/`, from `diagram_command` where declared). Flows
promoted from specs live at `docs/diagrams/flows/<NNNN>-<slug>.md`. Diagrams are
Mermaid blocks inline in Markdown, one file per view, so each renders and diffs
on its own. **Every file under `docs/diagrams/` opens with the four-line
header** in `${CLAUDE_PLUGIN_ROOT}/templates/root/DIAGRAM-HEADER.md`:
`Shows:` one sentence, `Altitude:` L1, L2 or L3, `Synced by:` the spec that last
changed it, `Encodes:` the constraints the picture asserts.

L2's home is the document a reader of this system actually opens: the bottom of
`steering/structure.md` for an ordinary application, or the README of a
library or a tool whose readers are not its maintainers. One
container view exists, in one place; every other document links to it.

A diagram inline in a document that is not a diagram file folds the four
header lines into the prose around the block: before it, what it shows and at
what altitude; after it, what it encodes; `Synced by:` is carried by the
Closing report's diagram field. Folding the header is allowed. Dropping it is
not.

## Node evidence

A node's drawn name is the path or module it draws (`auth["src/auth"]`), and the
close resolves it against the tree. **What is resolved is a declaration's own
label**: the bracket or parenthesis pair attached directly to a node id, quotes
and shape punctuation stripped; write the path in the label, not only in the
node id. A sequence diagram's participants carry no such label, so nothing
resolves their names.
Three drawn names exist and each is named as what it is in every message: a
`node`, a `subgraph id`, a `subgraph title`. Text between the pipes of an edge
label and text after `%%` are never a node, however they are spelled.

When a project draws the software it STAMPS or generates rather than the
software it runs, the nodes are the paths of a stamped instance, and the
evidence behind them is the stamp contract, never `git ls-tree` of the tree
that carries the drawing: where the checks are not armed, nothing mechanical
catches a wrong node there, and where they are, a path this tree lacks is
reported, or refused when it carries the closing spec's mark.

A name counts as a path when it contains a slash and no whitespace: anything else
is not resolved, and every unresolved name is printed rather than silently
skipped (`SLH-DIAGRAM-NODE-SKIPPED`, up to ten listed with a count beyond that),
so a label you meant as a path and spelled as prose comes back to you. A node a
spec introduces carries `%% spec NNNN` on a line of its own directly above it
(Mermaid reads a `%%` comment only on a line of its own), which is what decides
whose node a stale one is. Files under `docs/diagrams/generated/` are not scanned for
nodes.

Three spellings are not read: the rhombus and hexagon
(`{...}`), the asymmetric (`>...]`), and a label separated from its id by a space
(`a ["src/a"]`). Use the shapes the type references show, with the bracket
against the id.

## At creation

The spec's optional `## Design sketch` section holds the intended change in the
routed type, under every rule above. It is what the owner approves and what the
Builder builds to; a build that departs from it is a scope deviation and is
recorded as one. An ADR gets the same block for the difference between two
options.

## At close

`/setlist-sdd:checkpoint` drafts the sync edit for the living diagrams the sketch
touches and writes the diagram field with the files NAMED; the sync edit rides
the closing commit, never a separate commit on the trunk. What the close
refuses, by code, and the exits are in
`${CLAUDE_PLUGIN_ROOT}/skills/checkpoint/references/diagram-close.md`. At the
forge, armed or not, `FC-DIAGRAM-RENDER` refuses a block in `docs/diagrams/` or
`steering/structure.md` that does not parse under the pinned
Mermaid version. Local hooks never render.

A flow worth keeping is promoted to `docs/diagrams/flows/` with `Synced by:` filled in;
a sketch that was only the change's scaffolding stays in the closed spec.

## Gotchas (field-observed)

None observed yet.
