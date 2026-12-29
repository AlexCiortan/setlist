---
name: browser-qa
description: QA Pass 1 binding for web UIs. Playwright driving Chromium against the production build; emits the machine-readable qa-pass-1 verdict block plus the evidence report for the Closing report.
disable-model-invocation: true
---

Run QA Pass 1 for the active spec against the real production build. Reads and
reports; never edits source files and never closes a spec.

0. Preflight the tooling before anything else: the project's own Playwright
   resolves (`npx --no-install playwright --version`, which never downloads)
   and its Chromium browser is installed
   (`npx --no-install playwright install --dry-run chromium` reports it present, or a
   trivial launch succeeds). If either is missing, STOP and report the exact
   install command (`npm i -D playwright` / `npx playwright install chromium`)
   as a finding; never install software yourself.
1. Build and serve the PRODUCTION bundle. Never test the dev server.
2. Write a throwaway per-spec driver script from the spec's acceptance criteria,
   taken verbatim. Run it at the spec's declared viewports.
3. One fresh browser context per scenario: a fresh context is a true first-run
   profile with its own empty storage. Never rely on clearing storage by hand.
4. Screenshot key states and actually look at the screenshots. A blank or broken
   frame is a FAIL even when the DOM assertions pass. When the spec carries a
   `Design contract:`, read the committed redline and its artboard export under
   `docs/design/` and report each value a screenshot contradicts by the
   redline's decision id.
5. Emit one PASS / PARTIAL / FAIL line per criterion with one line of evidence.
   Truthful PARTIALs: anything headless cannot exercise (disabled storage, native
   file dialogs) is a PARTIAL with the reason, leaning on unit coverage, never a
   claimed PASS.
6. Print the finished output for pasting into the spec's Closing report, in two
   parts. First the machine-readable verdict block, which the gates parse where
   the instance keeps no `.claude/status.json`:

   ```qa-pass-1
   1: PASS
   2: PARTIAL
   ```

   one `<criterion>: PASS|PARTIAL|FAIL` line each, criterion a bare identifier
   with no spaces, and nothing else inside the fence: where the gates parse it, a
   non-verdict line is refused rather than skipped. Then the per-criterion report with evidence,
   pasted verbatim below it, inside a four-backtick fence, for the human.

## Gotchas (field-observed)

- Stale service workers on PWA previews serve the PREVIOUS build, so a fixed
  bug can still reproduce and a broken build can still pass. Hard-reload with
  the service worker unregistered before believing a result.
- "The selector matched" proves the element exists, not that the criterion
  holds. State what the check would have to see to
  be WRONG, and check that instead.
