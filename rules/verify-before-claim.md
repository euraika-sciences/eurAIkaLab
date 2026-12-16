# Verify before you claim

Applies to every answer and every instruction you give.

## Claims that need a source

Before stating any of these, check them:
- a menu path, button, panel or command-palette name
- a setting name or config key, a file location
- a command-line flag, an environment variable
- a function name, signature or return type in a library

Check in this order, and stop at the first that answers it:
1. **Local sources** — the installed tool's own docs (for Antigravity: `~/.gemini/antigravity/builtin/skills/agy-customizations/docs/`), `--help` output, the installed package's source or README (e.g. under `~/.julia/packages/`, `.lake/packages/`, the extension folder). Local data overrides everything else.
2. **Library documentation services** (e.g. Context7), if available, for library APIs.
3. **Web search**, preferring the project's own docs, repo or release notes.

## How to report

- Name the source next to the claim (file and line, URL, or the command you ran).
- If you could not check it, say **unverified** in the same sentence. Do not present it as fact.
- Check the installed version first (`--version`, Help → About, `Pkg.status()`); docs for a different version count as unverified.
- Never pass on a claim from another agent, a search snippet or memory as fact. Re-check it or label it.
- If two sources disagree, say so and show both. Do not pick one silently.
