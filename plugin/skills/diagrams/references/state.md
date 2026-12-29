# stateDiagram-v2: what states can this thing be in

This is the type for a lifecycle: the states a record, a job or a branch can
hold, the events that move between them, the retries, and the terminal outcomes.
It lives beside the component it belongs to, which usually means the L3 file for
that role path.

## The shape

```mermaid
stateDiagram-v2
  [*] --> draft: spec created
  draft --> queued: approved by the owner
  queued --> active: checkpoint writes Spec-hash
  active --> built: gates pass, not merged
  active --> parked: work stops, nothing on the trunk
  built --> closed: merge --no-ff
  parked --> active: resumed
  closed --> [*]
```

- **A state is spelled exactly as the code spells it.** If the record admits
  `"closed"`, the state is `closed`, not `Complete`. No check reads a state's
  name, so the only thing keeping it true is that you used the real token.
  Bracketed text attached to a word, `f(src/a)`, is resolved as a path.
- **Every transition carries its event**, and the event is the thing that
  actually causes it: a command, a hook firing, a field being written. "moves to
  active" is not an event; "checkpoint writes Spec-hash" is.
- **Terminal states are drawn as terminal.** `--> [*]` says the lifecycle ends
  there. A state with no outgoing arrow that is not terminal is a bug in the
  diagram or in the code, and finding out which is the point of drawing it.

## Retries and bounds

Put the bound on the arrow:

```mermaid
stateDiagram-v2
  [*] --> pending
  pending --> running: worker claims the job
  running --> failed: handler raises
  failed --> pending: retry, up to 3, 2s backoff
  failed --> dead: attempts exhausted
  running --> done: handler returns
  done --> [*]
  dead --> [*]
```

Two terminal states, both drawn.

## Composite states

Nest only when the inner states are real and the outer name is real too:

```mermaid
stateDiagram-v2
  state review {
    [*] --> awaiting
    awaiting --> changes_requested: reviewer requests
    changes_requested --> awaiting: pushed
    awaiting --> [*]: approved
  }
  open --> review: pull request opened
  review --> merged: required checks green
```

If the outer name is a phase you invented to group three states, do not nest;
grouping for tidiness is how a diagram acquires a boundary the code does not
draw.

## Where the twelve-node rule bites

States count as nodes. A lifecycle over twelve states is almost always two
lifecycles that share a name (an entity's own states, and its review or delivery
states), and splitting them is a better figure as well as a smaller one. Validate
reports the count; the split is your call.

## What goes wrong

- Drawing the states a designer intended rather than the ones the enum holds.
  Read the enum.
