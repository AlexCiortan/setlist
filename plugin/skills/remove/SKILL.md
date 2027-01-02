---
name: remove
description: Take Setlist out of this repository. Shows what the unstamp script would remove and what it keeps, asks first, and only then gives you the one command that removes it.
disable-model-invocation: true
---

You are taking Setlist out of an instance because the engineer asked. What is
removed, what is kept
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
  equal to the bytes this plugin ships, or, where there is no stamp record, the bytes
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

When the dry run exits 1, it refused and nothing has changed. Quote the refusal
and its `Next:` line, which say why and what to do, and stop there. Do not work
round a refusal.

When the dry run exits 4, a file or a setting could not be read, and the
removal would not finish: it is named under "could not be read". Say so, and
that the same command run again once the tool named works finishes it.

When the dry run exits 5, the stamp record does not name every file Setlist
delivered here. Say that the files listed as delivered by Setlist would stay,
and that the engineer reads and deletes those by hand after the removal.

## 2. Ask first

Ask once: "Remove these files from this repository?" Only an explicit yes goes
on. Anything else, or no answer, ends the command with nothing changed.

## 3. The removal runs in a terminal, outside this session

The script refuses to apply inside a Claude Code session in the instance, and
its dry run says so in a `Note:` line: once the bypass deny's file is gone, that
hook blocks every later command of the session. A forge add, which has no such
hook, is refused in a session too. So after the yes:

1. Read the plugin's path with `printf '%s\n' "${CLAUDE_PLUGIN_ROOT}"`, and
   print the command with both paths written out, ready to paste:
   `cd "<the instance>" && bash "<the plugin path>/scripts/unstamp.sh" .`
2. Tell the engineer to end this session first and then run it in a terminal.
   The script prints the same plan again and asks for `yes`, typed there.

Never pass `--yes` and never run the command for the engineer.

## 4. What the script's exit means

Say how to read its exit in the terminal:

- 0: done. Review `git status` and commit the removal.
- 1: refused, and nothing changed. The refusal line, above `Next:`, says why.
- 3: not confirmed, since only `yes` confirms; nothing changed.
- 4: applied, with a step that failed, a file it could not read, or a file that
  changed after the plan was printed and so was left, each named. The record,
  `.claude/stamp-record.json`, is kept, so the same command run again finishes.
- 5: applied, and not complete: files Setlist delivered stay, because the
  record did not name them. The last line counts them. Read each one listed as
  delivered by Setlist and delete those not wanted.

## What it leaves

The plan names each file it keeps, and why. It does not uninstall the plugin
from Claude Code; `claude plugin uninstall setlist-sdd@setlist` does that.

## Gotchas (field-observed)

None observed yet.
