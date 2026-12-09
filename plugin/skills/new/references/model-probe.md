# The model probe, item 14

Read on demand from `/setlist:new` (its SKILL.md names when).

- Verify `opusplan` by LIVE PROBE before parking, when item 14 is answered
  run it: run
  `bash "${CLAUDE_PLUGIN_ROOT}/scripts/model-probe.sh" --plugin-dir "${CLAUDE_PLUGIN_ROOT}"` (say first that it
  spends two short headless sessions of the user's quota; it runs them with the
  binary and the setting sources of this session and with this plugin tree, and
  its first line names the binary) and keep its two
  `served planning <id>` and `served execution <id>` lines for the answers
  file. They record the model each phase served, which `/setlist:validate`
  compares with a later run. Only if the probe cannot run, names no model, or
  item 14 says skip it: leave both answers empty, which leaves the model line
  out of settings.json, and park verification in STATUS.md with a named owner.
  Never park without offering the probe.
