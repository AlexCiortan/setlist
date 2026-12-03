# flowchart: the pieces and which talk to which

Invent no topology, keep exact names, label every arrow, one figure one claim, no
line ranges as evidence, no rendered image as source; and hold the skill's four
ceilings: twelve edges, 45 characters a label, 400 characters of label text, no
subgraph as an endpoint, with any clause moved into the prose under the figure.

This is the type for L2 containers and L3 components, and for the two questions
that look like their own types and are not: the WORKFLOW question (approval
chains, CI stages, runbook steps) and the DATA-FLOW question (pipelines,
lineage). Both are labeled flowcharts; what makes them truthful is the label and
the `Encodes:` line, not a different renderer.

## The shape

```mermaid
flowchart LR
  cli["src/cli"] -->|"POST /specs, sync"| api["src/api"]
  api -->|"reads .claude/sdd.json"| cfg["src/config"]
  api -->|"append-only, one row per close"| store["src/store"]
  hooks[".githooks"] -->|"pre-push, refuses"| store
```

Read the four rules off that block:

- **A node's drawn name is the path it draws**, inside the brackets, quoted. The
  close resolves that text against the tree, so `api["src/api"]` is checkable and
  `api["The API"]` is not: the second one is reported as not path-shaped rather
  than verified, which tells you the diagram is making a claim nobody can check.
- **A name is path-shaped when it contains a slash and no whitespace.** A module
  identifier with a dot and no slash (`app.services.auth`) is not path-shaped;
  either draw the directory it lives in, or accept the printed skip knowingly.
  A path outside the repository (`web["../app"]` for a sibling repository, or an
  absolute path) is printed as unverified too, because this tree cannot say
  whether another repository has it.
- **Every arrow carries what it carries**: the protocol, the command, the API
  path, or the event, exactly as the code spells it. `-->|"POST /specs, sync"|`
  is a claim you can grep for. An unlabeled arrow is allowed only when both
  endpoints already say the protocol, the action, the direction, whether the call
  is synchronous, and any boundary crossed.
- **A node a spec introduces carries its spec** on a line of its own directly
  above the node, because Mermaid reads a `%%` comment only on a line of its own
  (a marker after a node on the same line does not parse):

  ```
  %% spec 0142
  worker["src/worker"]
  ```

  The marker attributes the next line that is not blank, every declaration on
  it, and nothing after it. That is how a stale node is attributed
  later, and it is what makes the difference between a refusal (your own spec's
  node is wrong now) and a report (an older spec's node has rotted).

## Direction and grouping

`LR` for a request path or a pipeline, `TD` for a hierarchy or a stage sequence.
Subgraphs draw a boundary the code actually draws (a process, a deployable, a
trust boundary), never a category you invented to tidy the picture:

```mermaid
flowchart TD
  subgraph runner["ci runner"]
    check["scripts/forge-check.sh"]
  end
  subgraph local[".githooks"]
    push["pre-push"]
  end
  check -->|"same audit, same refusals"| audit["scripts/trunk-audit.sh"]
  push -->|"same audit, same refusals"| audit
```

If a subgraph has one member, it is a label pretending to be a boundary. Drop it.

An arrow never starts or ends on a subgraph. Mermaid permits `session --> sdd`
where `session` is a box, and the rendered arrow lands on the box's border with no
node under it, so the reader cannot tell which member makes the call. Draw the
arrow from the member that does; if every member does, the arrow belongs on the
module they share (a library they all source), or in the prose.

A subgraph's id and its title are both drawn names, resolved exactly as a
node's label is. So a boundary that IS a directory should spell it as the id
(`subgraph templates/git-hooks["the hook layer"]`), and it is then checked; a
boundary that is a process or a trust boundary has no path to spell, and both its
id and its title come back printed as not path-shaped, which is the report doing
its job rather than a complaint. The one thing neither may be is a stale path: a
path-shaped subgraph id your own spec drew and the tree does not have refuses the
close like any other drawn name.

## Altitude

L2 draws containers, the deployables and the stores, not the files inside them,
and it lives in the document a reader of this system actually opens: the bottom
of `steering/structure.md` for an ordinary application, the project's own README
for a library or a tool whose readers are not its maintainers. One L2 view
exists, in one place. L3 lives at `docs/diagrams/components/<role-path>.md`, one
file per role path, and draws inside one container. Twelve primary nodes is the
bound at both altitudes; over twelve, split into `components/<parent>/<child>.md`
and let the parent node stand for the child diagram. Validate reports the count
and refuses nothing, so a thirteenth node is your decision to make.
**Where there is no child to split into**, which is every
diagram drawn inline in a README or an ADR, that escape is unavailable and the
bound is hard: cut a node, and say in the prose that it is not drawn.

The container view is where the label ceilings bite, because it is the view
that mixes senses and so the one tempted to explain itself on the arrows. At most
twelve edges, no label over 45 characters, at most 400 characters of label text in
the figure. A label that grows a second clause (`reads it first; with no instance
every hook exits 0`) keeps its verb on the arrow (`reads the trunk and the role
paths`) and moves the clause into the sentences under the figure that say what it
encodes, which is where a reader looks for a condition anyway.

## The data-flow variant

A pipeline is a flowchart whose arrows carry the data and whose header's
`Encodes:` line states the rule the arrows assert, so that a reader can tell a
lineage claim from a drawing:

```mermaid
flowchart LR
  raw["data/raw"] -->|"daily, parquet"| clean["src/etl/clean.py"]
  clean -->|"one row per event, deduped"| marts["data/marts"]
```

`Encodes: nothing writes to data/marts except src/etl.` That sentence is the
claim; the arrows are how you see it. Without it the picture is decoration.

## What goes wrong

- Drawing the org chart instead of the mechanism. If a box is a team, it is not a
  container.
- A node named for what the component MEANS rather than where it lives, which
  reads well and cannot be checked.
- Arrows that mean "depends on" in three different senses in one figure with
  nothing to tell them apart. The rule is **one sense per ARROW, named in the
  label**, not one sense per figure: the block at the top of this file mixes an
  invocation with a read, as any truthful container view does, and it is legible
  because each arrow says which it is. An arrow whose sense the reader has to
  guess is the defect; a figure with two named senses is not.
