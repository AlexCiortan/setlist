# Teams and diagrams

The [README](README.md) covers the loop one developer runs. This page covers what Setlist adds when more than one person builds in a repository, and when a spec draws the change it makes. The discipline holds across a team, and a diagram is a set of claims the close checks. Most items link their boundary in [LIMITATIONS.md](LIMITATIONS.md).

## The team

- **The team round** in session zero and the retrofit asks who builds and how many at once, and how the trunk is protected. It asks who approves a spec, who may flip it ACTIVE and how long a claim may stand untouched, and writes the answers into a Team section of `product.md`.
- **The Driver line** in a spec's header names who holds it. The checkpoint writes it at the ACTIVE flip from the handle you gave session zero, or the one you give when asked, never from git's identity, inside the hashed range, so anyone who reads the trunk sees who is building what. A flip with no one to ask, as in an unattended run, parks and names the one edit that ends it. The driver key carries the same handle in the status record, which the board reads first.
- **The forge check** runs as the status check `setlist forge check` on every pull request. It asks the merge the button would make what the git hooks ask, and names every pull-request edit to the enforcement paths. Require it on the trunk beside one approving review and code-owner review, which the check itself requires under `forge` custody; the forge check alone, which stamps no ownership file, needs the review alone. [Boundary](LIMITATIONS.md#forge-check-required).

## Approval and custody

- **Custody** decides what counts as a spec's approval: a signing key, or the forge's required review. A build whose approval is missing or has drifted is refused.
- **`forge` custody** makes a spec's approval the ACTIVE flip landing on the protected trunk through the required review, with no signing key. [Boundary](LIMITATIONS.md#forge-check-required).
- **A pull request cannot switch its own approval rule off.** Where the base requires approval with a whole `attestation` block, the forge check judges a pull request that changes the block under the base's block, and the change applies from the next pull request. A scan exclusion it adds and a push gate it changes are judged under the base's as well, and signatures are verified against the signers file the base holds (2.21.0).
- **What judges a pull request that takes the trunk audit out, or adds a push gate.** Where a trunk is recorded as the forge check alone and carries more than that, a pull request that takes the trunk audit out is judged with the trunk's own. Where a scaffolded trunk has no push gate, a pull request of `.claude/sdd.json` alone can add one.
- **A revised spec holds its work.** With attestation required, work under the role paths is refused while a spec is REVISED (`SLH-ATTEST-REVISED`), and the Next line at push names the order that passes: the work first, the revision after it (2.21.0).
- **Declaring a file where attestation is off** (the default). The checkpoint writes the `Owns:` line and the new spec hash in one call: it prints each file it declared and the hash before and after, and refuses any other edit to the hashed range. That range ends at the first `## Closing report` heading outside a fenced block, so a quoted template above your `Owns:` lines stays inside it.
- **The CODEOWNERS bridge** names an owner for `.githooks/`, `.claude/`, `specs/attest/` and `.github/`, which makes an edit there a reviewed change where the trunk requires review from Code Owners. It judges a closing spec's `Owns:` lines against the repository's ownership file. [Boundary](LIMITATIONS.md#codeowners-bridge).

## Parallel work

- **Parallel specs** run on two branches with disjoint `Owns:` sets and close in turn. The audit refuses the second of two overlapping closes by name until its branch carries the first close's change. [Boundary](LIMITATIONS.md#declarations-claim).
- **The board.** It reads the trunk and the remote from any clone, with no server. It shows every claim with its driver and branch, every collision it can see, and as stale an ACTIVE spec whose branch has had no commit for `stale_days` (seven by default). It refuses nothing, and it cannot see a claim nobody pushed.
- **The push is the lock.** When two people open one spec, git refuses the second push, and the checkpoint fetches and says who holds it. Each session start names the remote's other spec branches from the last fetch.
- **The overlap report** comes earlier. At each `Owns:` line it appends, the checkpoint names every other ACTIVE spec on the trunk and every spec on a remote branch that declares the same file, with its driver, and refuses nothing.
- **The claims are refused at push.** `pre-push` refuses a spec branch pushed before its ACTIVE flip is on the trunk (`SLH-CLAIM-NOT-ON-TRUNK`; under `forge` custody the forge check asks it), and a spec number the remote already holds under another slug (`SLH-CLAIM-NUMBER-TAKEN`). The first trunk landing keeps the number. [Boundary](LIMITATIONS.md#declarations-claim).
- **The merge-edit report** (git 2.38 and later, for a merge stamped 2.11.0 or later) names the files a two-parent merge changed outside its conflicts, up to 20 of them and a count of the rest, for a reviewer; it never refuses. [Boundary](LIMITATIONS.md#crafted-merges).

## The gates and the session layer

- **The forge check alone.** `/setlist-sdd:retrofit --forge-only` adds the forge check to a repository that wants nothing else: five files, no session layer, no git hook and no spec question. Each pull request gets the content scan, `gates.push`, the Mermaid parse and the forge reports, and no pull request can set it over a base whose `.claude/sdd.json` does not. `/setlist-sdd:retrofit` with the solo answer, on a branch of the trunk, grows it to the solo set in one step. [Boundary](LIMITATIONS.md#forge-check-required).
- **Three gate tiers**, `gates.commit`, `gates.close` and `gates.push` in `.claude/sdd.json`, name what runs at each layer. [Boundary](LIMITATIONS.md#fast-forward).
- **The lite spec tier** keeps the parts the gates read and refuses a lite spec past five files as `SLH-LITE-OVERSIZED`. [Boundary](LIMITATIONS.md#declarations-claim).
- **The bypass deny**, the session layer's one refusal, stops a command that disarms the git hooks for its own run. It reads heredocs and backslash continuations as a person writes them. [Boundary](LIMITATIONS.md#hard-deny-expansion).
- **The scope hook's** advice about a write on the trunk reaches the agent. Its path matching resolves a relative path, a symlinked leaf (up to sixteen links, saying when it stops) and a role spelled in another case. [Boundary](LIMITATIONS.md#advisory-persuades).
- **The Stop hook** refuses once to end a turn with a spec change unstaged, and the Stop hook's reasons lead with the fix. [Boundary](LIMITATIONS.md#stop-hook).
- **Secret files** are named in the stamped deny list (`.env`, `.env.local`, `.env.production` and their kin), for the Read tool and for `cat`.

## Diagrams

- **Three diagram altitudes** (context, containers, components). Each file under `docs/diagrams/` opens with a four-line header, and a close's diagram field may name only files the closing commit touched. [Boundary](LIMITATIONS.md#diagram-checks).
- **Node evidence.** A drawn path missing at the close is refused for the closing spec's own nodes, and inline edge labels are read as labels. [Boundary](LIMITATIONS.md#diagram-checks).
- **A generated view as a lockfile**, opt-in through `diagram_command`, must equal that command's output at every close. [Boundary](LIMITATIONS.md#diagram-checks).
- **Render validation** at the forge parses every Mermaid block under a pinned version and refuses one that does not parse. [Boundary](LIMITATIONS.md#diagram-checks).
- **The `diagrams` skill and the Design sketch** let a spec draw the intended change, which `/setlist-sdd:checkpoint` folds into the living diagrams at the close.
