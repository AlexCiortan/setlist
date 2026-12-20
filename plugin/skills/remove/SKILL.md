---
name: remove
description: Take Setlist out of this repository. Shows what the unstamp script would remove and what it keeps, asks first, and only then gives you the one command that removes it.
disable-model-invocation: true
---

You are taking Setlist out of an instance because the engineer asked. This
command is a thin binding over one script, `scripts/unstamp.sh`, the reverse of
the stamp. It adds no removal logic of its own: what is removed, what is kept
and in what order is the script's. Never remove, move or edit a file yourself,
and never run the script without `--dry-run` from this session.

## 1. Show what would be removed

At the instance's root, the directory that holds `.claude/sdd.json`, run:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/unstamp.sh" --dry-run .
```

Quote its output to the engineer whole, in a code block, as the script wrote
it. Do not summarise, merge or reorder its lists. Then say what the lists mean:

- every file under "Will remove" goes, because it is unchanged since the stamp,
  equal to the bytes this plugin ships, or, where there is no record, the bytes
  a Setlist release delivered at that path;
- every file under a "Will leave" heading stays, for the reason the heading
  gives, and `specs/` and the status record always stay;
- `core.hooksPath` and `merge.ff` go back to what they were before the stamp
  where this clone recorded them, as the plan's settings lines say;
- nothing is committed: the removal is a working-tree change for the engineer
  to review and commit;
- where the forge check's workflow is removed and the trunk requires the status
  check "setlist forge check", the pull request that removes it cannot merge
  until that requirement is taken out of the ruleset, as the plan's forge line
  says.

When the dry run exits 1, it refused and nothing has changed. Quote its last
line, which says why (not a Setlist instance, a path not safely inside the
instance, `jq` missing), and stop there. Do not work round a refusal.

## 2. Ask first

Ask once: "Remove these files from this repository?" Only an explicit yes goes
on. Anything else, or no answer, ends the command with nothing changed.

## 3. The removal runs in a terminal, outside this session

The script refuses to apply inside a Claude Code session in the instance, and
its dry run says so in a `Note:` line. This session's settings still call the
hooks the removal takes away, and once the bypass deny's file is gone, that
hook blocks every later command of the session. A forge add has no session
hooks, and the script refuses in a session all the same. So after the yes:

1. Read the plugin's path with `printf '%s\n' "${CLAUDE_PLUGIN_ROOT}"`, and
   print the command with both paths written out, ready to paste:
   `cd "<the instance>" && bash "<the plugin path>/scripts/unstamp.sh" .`
2. Tell the engineer to end this session first and then run it in a terminal.
   The script prints the same plan again and asks for `yes`, typed there.

Never pass `--yes` and never run the command for the engineer.

## 4. What the script's exit means

Say how to read its exit in the terminal:

- 0: done. Review `git status` and commit the removal.
- 1: refused, and nothing changed. The line above the exit says why.
- 3: not confirmed, since only `yes` confirms; nothing changed.
- 4: applied, with a step that failed and is named. The record,
  `.claude/stamp-record.json`, is kept, so the same command run again finishes.

## What it leaves

It never takes out `specs/`, the status record, a file changed since the stamp,
a file it did not write, a `.setlist-backup` (a numbered one too), or `.claude/stamp-answers.txt`, the
answers the stamp read, which it names for the engineer to delete or keep. An instance stamped before
2.16.0 has no record: a file goes only where its bytes are those a Setlist
release delivered at that path (the plugin ships the list), and every other
file it reads stays, named. A directory goes only when it held a file this
removes, or the record names it, and nothing is left in it; never the top,
`specs/` or the git directory. It does not uninstall the plugin
from Claude Code; `claude plugin uninstall setlist@setlist` does that.

## Gotchas (field-observed)

None recorded yet for this surface. Entries come from dogfood runs and
instance journals; nothing lands here without a real observed occurrence.
