# The trunk table: how the push layer decides

This file is the one statement of every decision `pre-push` and the trunk audit take about a push:
which refs are audited as the trunk, under whose `.claude/sdd.json`, from which commit the walk
starts, which claims are asked, and what is reported. `pre-push` resolves each push to rows of this
table and acts on them, and names the rows it took on one line of its output; the audit names its
row of table F on its `since:` line. The suite reads this file and checks that every combination of
each table's domain falls in exactly one row, and runs a case per row. A decision the hooks take
that no row names is a defect of the hooks or of this file. Known limitations names the boundary
rows a user can act on.

How to read it. Each table opens with a `domain` line: its dimensions, each with every value it can
take, and after the `;` which pushes enter it. A row's second cell is its condition: `key=value`
pairs, several values separated by commas, a key left out meaning any value. The hook cannot tell a
forced push from a plain one (both arrive as the same ref line), so neither table reads it.

## The definitions

- `gov` (A): `CK` the checkout carries `.claude/sdd.json`; `TP` it does not and a pushed tip does
  (the first such tip's file is the push's); `RM` neither, and the remote's tip of a pushed branch,
  held in this clone, carries it; `RU` neither, and the remote's tip of a pushed branch is not held
  here; `RMU` both of the last two; `NO` none of these.
- `own` (B, D): the pushed commit carries `.claude/sdd.json`. `checkout` (D): the checkout does.
- `date` (C): the claim checks are in force from plugin 2.15. `new` the pushed tip stamps 2.15 or
  later; `forge` the same, under `forge` custody; `lowered` the tip stamps under 2.15 while its fork
  point does not; `old` both under 2.15, or no trunk commit held to fork from. The fork point is the
  merge-base of the tip with, in order, the claim trunk's commit when held, the remote's tracking ref
  of that name, the local trunk; with several merge-bases, any that stamps 2.15 or later counts.
- `named` (D): `any` the ref is named the trunk by the checkout's file (or the push's), by the
  pushed tip's own, by the claim trunk (the declared name, or the ref `branch.<trunk>.merge` names
  on this remote) or by the remote's live HEAD; `symref` no reading names it and the remote, read live,
  holds it as a symbolic ref onto a branch one of those readings names (an empty list when the remote
  cannot be read); `alias` neither, and its pushed commit is the local trunk's tip; `none` otherwise.
- `trunkholds` (D): the remote's trunk tip, held here, already contains the pushed commit.
- `remote` (D): `empty` the remote has no branch yet. `reach` (E): `unreachable` the remote could
  not be read.
- `frame` (F): the baseline's verdict. `absent` no `audit.baseline`; `declared` framed at the
  declared commit, which is on the tip's first-parent line; `sideways` framed at a later first-parent
  commit, because the declared one arrived through a merge's second parent below the tip; `attip`
  framed at the tip itself; `bad` a key that is malformed, unresolved or not an ancestor.
- `newref` (F): the push creates the trunk ref on the remote (its remote oid is all zeros); a call by
  hand is `no`.
- `floor` (F): `below` the merge-base of the pushed tip and the remote's tip, held here, is a strict
  ancestor of where the frame would start (for `attip`, the tip). A call by hand has no floor.
- `record` (F): `match` the push passed `--record` (only `pre-push` does) and the clone's record of commits
  audited clean, in the common git directory, carries lines under the current key (the audit's and the library's
  bytes, the tools, the bash and git versions, the trunk, the roles, the rule baseline, the diff and merge settings); `none` otherwise: a call by hand, the forge
  check, refresh, validate, or a record that is absent, unreadable, malformed or of another key. Deleting the file is
  the reset.
- `answer` (S): the answers file's `trunk=`. `head` (S): `branch` HEAD names a branch, born or not, that is
  `main`, `master` or the only local one; `feature` HEAD names another branch and this clone holds more;
  `detached` HEAD names none and a local `main` exists; `lost` HEAD names none and there is no local `main`.

A close made by a merge is judged by the spec rows it closes, so a role file the close's branch
brings without declaring it passes the walk; a close that declares `Owns:` is judged file by file.

## A. The push

domain A  esc=skip,none  gov=CK,TP,RM,RU,RMU,NO  stdin=lines,empty,unread  ; entry: every push

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| A1 | esc=skip | SETLIST_SKIP_HOOKS=1: nothing runs, the skip announced on stderr | - | escape (documented) |
| A2 | esc=none gov=NO stdin=lines,empty | not a framework instance's work: exit 0 in silence (no tip, no checkout and no held remote tip of a pushed branch carries .claude/sdd.json) | - | boundary: checkout-switch |
| A3 | esc=none gov=RM stdin=lines | refuse each such ref: the push takes a branch out of governance | SLH-CONFIG-REMOVED | no |
| A4 | esc=none gov=RU stdin=lines | refuse each such ref until the branch is fetched, --force included | SLH-CONFIG-UNREAD | no |
| A5 | esc=none gov=RMU stdin=lines | both refusals, each ref by its own code | SLH-CONFIG-REMOVED SLH-CONFIG-UNREAD | no |
| A6 | esc=none gov=CK stdin=empty | a call by hand: scan nothing, audit the LOCAL trunk under the checkout's file, frame by F with floor=none; a call that names a remote which cannot be reached is refused as E5 (SLH-REMOTE-UNRESOLVED) | by the audit | no |
| A7 | esc=none gov=CK,TP stdin=lines | per ref: B, C, D; then E. Under TP the push's readers read the first governed tip's file | - | no |
| A8 | esc=none gov=TP,RM,RU,RMU stdin=empty | impossible: TP, RM and RU are read from ref lines | - | - |
| A9 | esc=none stdin=unread | refuse the whole push, before the scan and whatever `gov` is (a missing audit script or hook library is refused first, by its own code): a line with a word on it does not end in an id, a ref and an id, as after most line breaks in the local side the push was given | SLH-PUSH-LINE-UNREAD | no |

## B. Each pushed ref: the content scan and the approval walk

domain B  kind=delete,tag,heads,other  alias=trunk,no  resolves=yes,no  own=yes,no  ; entry: each pushed ref under A7

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| B1 | kind=delete alias=no | nothing scanned or audited; the ref leaves the claim set (CLAIM_DELETED) | - | no |
| B8 | kind=delete alias=trunk | refuse: the remote holds the branch as a symbolic ref onto its trunk, so deleting it deletes the trunk itself | SLH-TRUNK-ALIAS-DELETE | boundary: a remote that cannot be read, or cannot speak protocol 2, lists no symbolic ref, and the deletion reads as B1 |
| B2 | kind=tag resolves=yes | scan the tagged history the remote does not hold (tag --not --remotes=<remote>; the whole history when no remote-tracking ref is held), under the tag commit's own exclusions when it carries the file, else the push's | SLH-SECRET and the scan's codes | no |
| B3 | kind=tag resolves=no | refuse | SLH-TAG-UNSCANNABLE | no |
| B4 | kind=other | report: no scan and no audit for this namespace | SLH-REF-NOT-AUDITED | boundary: review-ref namespace |
| B5 | kind=heads resolves=no | refuse | SLH-SCAN-UNRESOLVED-TIP | no |
| B6 | kind=heads resolves=yes own=yes | scan and approval walk over the pushed range under THE TIP'S OWN exclusions | the scan's and the walk's codes | no |
| B7 | kind=heads resolves=yes own=no | scan and approval walk under the copy of the trunk commit the branch leaves from (the merge base of the tip with the trunk commit the push reads, the first git prints) when that commit carries one, else under the push's file (the checkout's, or under TP the first governed tip's); the skip line names which | the scan's and the walk's codes | boundary: checkout-switch (a tip with no file of its own and no merge base that carries one) |

## C. Each pushed branch: the claim checks

domain C  spec=yes,no  date=new,forge,lowered,old  ; entry: a refs/heads/ ref whose tip resolves (B6 or B7)

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| C1 | spec=no date=new,forge | the number check only: the spec files the branch carries are compared with the numbers the remote and this push hold; the branch names no claim of its own | SLH-CLAIM-NUMBER-TAKEN SLH-CLAIM-UNREADABLE | no |
| C2 | spec=yes date=new | flip and number arms against the claim trunk: the pushed trunk tip when the trunk is in the push, else the remote's ref of the declared name (or branch.<trunk>.merge's), read live | SLH-CLAIM-NOT-ON-TRUNK SLH-CLAIM-NUMBER-TAKEN SLH-CLAIM-UNREADABLE SLH-RECORD-MALFORMED | boundary: a non-atomic push the server splits |
| C3 | spec=yes date=forge | number arm only; the flip is the forge check's (FC-FLIP-NOT-ON-TRUNK) | SLH-CLAIM-NUMBER-TAKEN SLH-CLAIM-UNREADABLE | no |
| C4 | date=lowered | as C1, C2 or C3 by the branch and the custody its fork point records: the tip stamps under 2.15 while the commit where it forks from the trunk stamps 2.15 or later | as C1, C2, C3 | no |
| C5 | date=old | no claim check: the tip and its fork point both stamp under 2.15 (a branch cut before the upgrade), or no trunk commit held to fork from | - | boundary: dated rules |

## D. Each pushed branch: is it audited as the trunk

domain D  named=any,symref,alias,none  own=yes,no  checkout=yes,no  remote=empty,other  trunkholds=yes,no  ; entry: a refs/heads/ ref whose tip resolves (B6 or B7); a tag, a delete and another namespace never enter D

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| D1 | named=any own=yes | audited as the trunk under its own .claude/sdd.json (--config-from the tip), --remote-tip the line's remote oid; F decides the start | by the audit | no |
| D2 | named=any own=no checkout=yes | audited under the checkout's file, the report's config: line saying working tree | by the audit | boundary: checkout-switch |
| D3 | named=any own=no checkout=no | not audited: no configuration of its own and none checked out, never read under a sibling's | SLH-REF-NOT-AUDITED | boundary: checkout-switch |
| D4 | named=alias trunkholds=no | audited as D1, D2 or D3 by own and checkout: no reading names the ref, its pushed oid IS the local trunk's tip (main:staging), and the remote's trunk does not contain it; the walk's remote tip is the alias line's remote oid when the ref exists there, else the remote's trunk tip as the claim-trunk read has it, when held here | by the audit | no |
| D5 | named=none remote=empty | report: the remote is empty, only the declared trunk is audited | SLH-REF-NOT-AUDITED | boundary: empty remote (forge check) |
| D6 | named=none remote=other | not audited, no line of its own (E6 speaks for the push) | - | no |
| D8 | named=symref | audited as D1, D2 or D3 by own and checkout: the remote holds the ref as a symbolic ref onto its trunk, so a push to it moves the trunk; the walk's remote tip is the line's remote oid, which the remote gives as its trunk's (a deletion through it is B8) | by the audit | boundary: a remote that cannot be read lists no symbolic ref, and the row reads as the others do; the remote is asked over protocol 2 whatever the configuration says, the one protocol that lists the symbolic refs of branches, so a server that cannot speak it lists none either, and the push reads as D6 |
| D7 | named=alias trunkholds=yes | not audited: the remote's trunk already contains the pushed commit, so the ref brings nothing the remote's trunk lacks (a release cut from a pushed main) | - | no |

## E. The push closes

domain E  refused=yes,no  skipaudit=yes,no  audits=some,none  emptyunaudited=yes,no  reach=unreachable,other  ; entry: a push under A7, after every ref

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| E1 | refused=yes | refuse the push; the content paragraph only when a content scan refused | the codes above | no |
| E2 | refused=no skipaudit=yes | exit 0: SETLIST_SKIP_TRUNK_AUDIT=1, announced; scan and claims already ran | - | escape (documented) |
| E3 | refused=no skipaudit=no audits=some | run each audit D chose; refuse on a violation (exit 1) or an audit that could not run (exit 2) | by the audit | no |
| E4 | refused=no skipaudit=no audits=none emptyunaudited=yes | exit 0: an empty remote, no declared trunk pushed, each branch named by D5 | - | boundary: empty remote |
| E5 | refused=no skipaudit=no audits=none emptyunaudited=no reach=unreachable | refuse: which branch is the remote's trunk could not be read | SLH-REMOTE-UNRESOLVED | no |
| E6 | refused=no skipaudit=no audits=none emptyunaudited=no reach=other | exit 0 with the line "no pushed ref is the trunk <name>; the trunk audit runs when the trunk is pushed, and on the forge's pull request"; where a B1 line deletes a branch the remote holds under the trunk's upstream name (its recorded name with no upstream there) or as the remote's own trunk, with "this push deletes the trunk <name> on the remote" instead | - | boundary: the audit at the trunk's push and the forge |

## F. Each audit: where the walk starts

domain F  frame=absent,declared,sideways,attip,bad  floor=below,none  newref=yes,no  record=match,none  ; entry: every audit D or A6 starts, read inside the audit

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| F1 | frame=absent record=none | walk from the commit that introduced .claude/sdd.json (the default) | by the walk | no |
| F2 | frame=declared,sideways floor=below record=none | walk from the floor, the merge-base of the tip and the remote's tip, which is a strict ancestor of the frame | by the walk | no |
| F3 | frame=declared floor=none record=none | walk from the declared commit | by the walk | no |
| F4 | frame=sideways floor=none newref=yes record=none | walk from the frame (the first first-parent commit containing the declared one), and report, by code, how many first-parent commits below the frame the declared commit does not contain, when there are any | SLH-BASELINE-UNWALKED (report only) | boundary: deliberate evasion, the frame one commit above the merge |
| F5 | frame=attip floor=below record=none | walk from the floor | by the walk | no |
| F6 | frame=attip floor=none record=none | refuse: the frame would be the tip and walk nothing | SLH-BASELINE-AT-TIP | no |
| F7 | frame=bad record=none | refuse by the verdict's code | SLH-BASELINE-MALFORMED SLH-BASELINE-UNRESOLVED SLH-BASELINE-NOT-ANCESTOR | no |
| F8 | frame=sideways floor=none newref=no record=none | walk from the frame, and report nothing: a call by hand, or a push to a remote whose trunk ref exists, where the commits below the frame are the history the trunk already had (the upgrade's own merged shape) | - | boundary: deliberate evasion |
| F9 | record=match | as the row with record=none and the same frame, floor and newref decides, refusals included; where it walks, a commit the clone's record of commits audited clean names under the current key is counted clean and not judged, every other commit is judged, and a clean one that printed nothing is appended; the since: line adds the count replayed when it is not zero | by the walk | boundary: the record (a file under .git/ the session hooks do not guard) |

## S. The stamp: which trunk `.claude/sdd.json` records

domain S  answer=valid,nobranch,malformed,absent  originhead=yes,no  head=branch,feature,detached,lost,norepo  ; entry: every stamp

| row | when | decision | codes | boundary |
|---|---|---|---|---|
| S1 | answer=valid | record the answered trunk= (a plain name of a local branch, or the unborn HEAD's own branch name); the summary says (answered) | - | no |
| S2 | answer=nobranch | refuse before any write: the answer names no local branch | stamp's die, named | no |
| S3 | answer=malformed | refuse before any write: not a plain branch name (a ref path, a space, a control byte, a leading -) | stamp's die, named | no |
| S4 | answer=absent originhead=yes | record origin/HEAD's branch; the summary says (from origin/HEAD) | - | boundary: git-flow (the retrofit asks) |
| S5 | answer=absent originhead=no head=branch | record the branch HEAD names, born or unborn (`main`, `master` or the only local branch); the summary says (the branch HEAD names) | - | no |
| S6 | answer=absent originhead=no head=detached,norepo | record main (a detached HEAD where a local main exists, or no repository yet); the summary says (default) | - | no |
| S7 | answer=absent originhead=no head=feature,lost | refuse before any write: the branch checked out may be a feature branch, or none is checked out and no local main exists, so the trunk is asked for | stamp's die, named | no |

