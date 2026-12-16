---
name: help
description: Open the right documentation page for Julia, Makie, Python, R, Lean, Mathlib, Wolfram Language, Wolfbook or Paperproof in the default browser, optionally for a specific function or symbol. Use on /help, e.g. "/help -wolfram Integrate" or "/help -lean".
---

# /help: open documentation in the default browser

Opens one documentation page in the default browser. **Only open pages; do not summarize them, answer the question, or edit files** unless the user asks next.

## Command

```
/help -<topic> [<name>]
```

With no `<name>`, open the topic's home page. With a `<name>`, open the page for that function, symbol or theorem using the pattern below. With no topic at all, list the topics in one line and ask.

| Topic | Home page | Page for `<name>` |
|---|---|---|
| `-julia` | https://docs.julialang.org/en/v1/ | https://docs.julialang.org/en/v1/search/?q=<name> |
| `-makie` | https://docs.makie.org/stable/ | https://docs.makie.org/stable/search?q=<name> |
| `-lean` | https://lean-lang.org/documentation/ | https://lean-lang.org/theorem_proving_in_lean4/ (no per-name page; open the book) |
| `-mathlib` | https://leanprover-community.github.io/mathlib4_docs/ | https://loogle.lean-lang.org/?q=<name> |
| `-wolfram` | https://reference.wolfram.com/language/ | https://reference.wolfram.com/language/ref/<Name>.html |
| `-wolfbook` | https://github.com/vanbaalon/wolfbook | https://github.com/vanbaalon/wolfbook/tree/main/docs |
| `-paperproof` | https://github.com/Paper-Proof/paperproof | (no per-name page; open home) |
| `-python` | https://docs.python.org/3/ | https://docs.python.org/3/search.html?q=<name> |
| `-r` | https://cran.r-project.org/manuals.html | https://search.r-project.org/?P=<name> |
| `-symbolics` | https://docs.sciml.ai/Symbolics/stable/ | (no per-name page; open home) |
| `-sympy` | https://docs.sympy.org/latest/ | https://docs.sympy.org/latest/search.html?q=<name> |

## Steps

1. Parse the topic and name. Wolfram names are capitalized as Wolfram writes them (`integrate` → `Integrate`); keep other names as given and URL-encode them.
2. Open the URL in the default browser with exactly this command, and nothing else:
   `Start-Process "<url>"`
   Do **not** use the browser subagent or any browser automation: it needs Chrome remote debugging, which exposes your main browser profile to automation.
3. Reply with one line: the URL opened, as a clickable link. If the user says the page was a 404 or an empty search, give the topic's home page instead and say which URL failed, so the table can be fixed.

## Known limits

- Only the Wolfram `ref/<Name>.html` pattern is known to be stable. The search URLs for the other topics are unverified until first use; step 3 catches failures. Add your own topics as rows in the table.
