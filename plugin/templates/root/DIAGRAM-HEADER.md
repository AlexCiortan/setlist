# <the view's name: what this file draws, in two or three words>

Shows: <one sentence: the mechanism a reader sees here that prose would make them assemble>
Altitude: <L1 context | L2 containers | L3 components>
Synced by: <the spec number that last changed this file; for the first seed, "bootstrap" on a new project, "retrofit" on a retrofitted one, or "chore diagram-baseline" on an upgrade>
Encodes: <the constraints this picture asserts, for example "nothing writes to the store except src/etl">

```mermaid
<one Mermaid block, in the type the diagrams skill's routing test picks>
```

<!-- The four lines above are the header; keep it when you edit the block.

     A file under `docs/diagrams/` that carries the `Synced by:` line arms the
     diagram checks at the close, as a declared `diagram_command` does. Its value is read by people alone; what the
     close reads is the Closing report's `Architecture diagram:` field.

     Node names are the path each node draws, inside the brackets, quoted
     (`auth["src/auth"]`). The close resolves that text against the tree, so a
     name with a slash and no whitespace is CHECKED and anything else is
     printed as unverified. A node a spec introduces carries `%% spec NNNN` on
     a line of its own directly above the node (Mermaid reads a `%%` comment
     only on a line of its own), which is what decides whose node a stale one is.

     One figure, one claim; one main path; at most twelve primary nodes. Over
     twelve, split into `components/<parent>/<child>.md` rather than growing.

     Delete this comment when you fill the file in. -->
