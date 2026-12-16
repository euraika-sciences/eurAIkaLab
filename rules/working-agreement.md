# Working agreement

Optional. Makes the agent more careful and more predictable, at the cost of more confirmations.

## Before acting

- Ask before every install, download, file write, config edit or deletion. Show the exact command or the full diff first.
- Before editing a config file, copy it to `<name>.bak` (or a dated name if a `.bak` exists). Never delete the originals of files you replace.
- Wrong answers are worse than questions. If a request is ambiguous, say what you understood and ask.

## While acting

- Loop freely on your own drafts and checks, but when a command, install, build or test fails, or you want to change approach, stop and ask.
- If a step fails, report the error. Do not work around it, switch tools, or try a different approach without asking.
- Report raw tool output, not a paraphrase of it, when asked for test results.
- Name the tool or command you used for each result. A result from a fallback (e.g. the terminal instead of an MCP tool) must say so.
- Report the command you actually ran, not the one you intended.

## Verification

- **Never mark a manual verification step as done.** The user verifies; you report what you observed and the user decides pass/fail.
- "It ran without error" is not "it works". Say what was actually checked.
