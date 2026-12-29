# comparison: what changes between two options

This is the type for a decision: a spec's Design sketch weighing two shapes, or
an ADR recording which one was taken and why. It has one rule that the other
types do not, and the rule is the whole type: **draw the DIFFERENCE, never two
labeled boxes.** Draw what A adds and what B removes.

## The shape

Two small blocks, same layout, same node names, so the eye lands on what moved:

```mermaid
flowchart LR
  subgraph now["today"]
    c1["src/cli"] -->|"reads .claude/status.json"| r1["src/record"]
    h1[".githooks/pre-push"] -->|"reads .claude/status.json"| r1
  end
```

```mermaid
flowchart LR
  subgraph opt["option: a shared reader"]
    c2["src/cli"] -->|"slh_record_read"| lib2["src/record/lib"]
    h2[".githooks/pre-push"] -->|"slh_record_read"| lib2
    lib2 -->|"reads .claude/status.json"| r2["src/record"]
  end
```

One node added, two arrows re-pointed, nothing else moved.

## The rules that make it a comparison

- **Same node names on both sides.** A node that exists in both keeps its name
  and its drawn path. A renamed node reads as a new node and hides the change.
- **Same direction and same order.** `LR` on both, participants in the same
  sequence. The difference should be the only thing that differs.
- **Label what each arrow carries, on both sides**, so a re-pointed arrow shows
  whether the protocol changed too.
- **Mark what is new and what goes.** A one-word label (`new`, `removed`) is
  enough; a legend is a sign the figure is doing too much.
- **Two options at most.** Three shapes in one comparison is a survey, and a
  survey is prose with a table. If the decision really has three live options,
  compare the two that are close and say in a sentence why the third is out.

## Where it lives

In the spec's `## Design sketch` while the decision is open: it is what the owner
approves. In `DECISIONS.md` once it is taken, inside the ADR's own sketch block.

It does NOT belong in the living diagrams. `docs/diagrams/` holds the system as
it is on the trunk; a comparison holds a choice, including one that was not
taken. Absorbing a comparison into a living diagram at close means keeping the
side that shipped and deleting the other, which is a redraw.

## What goes wrong

- A comparison that omits the current state, so the reader cannot see the cost of
  moving at all. Where a change has a "today", today is one of the two sides.
- Drawing the option you prefer in more detail than the other. Same altitude on
  both sides, or the figure is an argument dressed as a diagram.
