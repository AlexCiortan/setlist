# flowchart: the pieces and which talk to which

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
    wf[".github/workflows/setlist-forge-check.yml"] -->|"runs"| check["scripts/forge-check.sh"]
  end
  subgraph local[".githooks"]
    push["pre-push"] -->|"sources"| lib["setlist-hook-lib.sh"]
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
id and its title come back printed as not path-shaped. The one thing neither may be is a stale path: a
path-shaped subgraph id your own spec drew and the tree does not have refuses the
close like any other drawn name.

## Altitude

L2 draws containers, the deployables and the stores, not the files inside them.
L3 lives at `docs/diagrams/components/<role-path>.md`, one
file per role path, and draws inside one container; over twelve nodes, split
into `components/<parent>/<child>.md`
and let the parent node stand for the child diagram.

The container view is where the label ceilings bite. A label that grows a
second clause (`reads it first; with no instance
every hook exits 0`) keeps its verb on the arrow (`reads the trunk and the role
paths`) and moves the clause into the sentences under the figure.

## The data-flow variant

A pipeline is a flowchart whose arrows carry the data and whose header's
`Encodes:` line states the rule the arrows assert, so that a reader can tell a
lineage claim from a drawing:

```mermaid
flowchart LR
  raw["data/raw"] -->|"daily, parquet"| clean["src/etl/clean.py"]
  clean -->|"one row per event, deduped"| marts["data/marts"]
```

`Encodes: nothing writes to data/marts except src/etl.`

## What goes wrong

- Drawing the org chart instead of the mechanism. If a box is a team, it is not a
  container.
- An arrow whose sense the reader has to guess. A figure with two named senses
  is legible.
