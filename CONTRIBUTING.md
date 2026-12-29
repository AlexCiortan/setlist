# Contributing

Field reports are the most useful contribution. Every edition so far was distilled from
real projects run end to end, so an issue saying what held and what fought you is a finding
either way. A refusal you did not expect has its own form, "A refusal I did not expect",
which asks for what a reproduction needs.

## Before a pull request

- **Open an issue first.** This repository is exported from the framework's source, where
  the change is made, specced and reviewed. So a pull request here is read as a proposal,
  and it is not merged as it stands. The points below make a proposal quick to take over.
- **The edition is the protocol.** `setlist.md`, `setlist-operations.md` and
  `setlist-changelog.md` in `plugin/` are the one copy of the protocol, and the
  plugin's skills, templates and hooks are bindings of it. A change to one without the other
  is a drift, and it fixes nothing.
- **Run the suite.** `bash test/run-shards.sh` runs it. The runner takes a tier: `--tier fast` is the quick check
  before a commit, and with no option it runs all of it. A change that moves what a hook
  decides comes with a case that fails on the old bytes. Every code a hook or
  script prints is listed in Appendix D of `setlist-operations.md`, which the maintainer regenerates.
- **Printed messages.** A printed message says what was found, with the value, and then what to do
  next, as one command or one act. It does not argue for the rule. Each sentence is true at every
  place that prints it. A caution the reader can act on stays.
- **Style.** No em-dashes in anything you write: use commas, colons, parentheses or separate
  sentences. Leave out the words `honest`, `honestly`, `honesty`, `genuine`, `genuinely`,
  `load-bearing`, `straightforward`, `straightforwardly` and `quietly`, and keep sentences short: a
  median of 22 words or fewer, with nine in ten at 40 or fewer.
- **Comments.** The shell under `plugin/` is generated from a commented source: the export takes out its
  whole-line comments, which makes the shipped shell about a third smaller. A pull request is read against that
  source, and a comment there says what the code does; its history is in the commit and the spec.

## Security

A problem that should not be public before it is fixed goes through [SECURITY.md](SECURITY.md).

## Licence

Code contributions are under Apache-2.0 and text contributions to the edition's three files
(`setlist.md`, `setlist-operations.md`, `setlist-changelog.md`) under CC BY 4.0, as the
[LICENSE](LICENSE) file says.
