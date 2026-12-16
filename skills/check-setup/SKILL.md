---
name: check-setup
description: Read-only report of which eurAIkaLab components are installed, missing or broken (Julia, Python, R, Octave, Wolfram, Lean, the Julia-Wolfram and Wolfram-Lean links, Antigravity extensions), from one fixed script. Use on /check-setup, or when the user asks whether their setup works. Never installs or changes anything.
---

# /check-setup: report only

Runs one fixed, read-only PowerShell script and reports what it prints. **Never install, update, configure or delete anything, and never run any command other than the script below.** Suggest fixes as text for the user to run.

Every component is optional. NOT INSTALLED is not an error; it only matters for parts the user wants.

## Command

```
/check-setup [-deep] [-lean <path to Lean project>] [-ext <Antigravity extensions folder>]
```

| Option | Passed to the script as | Effect |
|---|---|---|
| `-deep` | `-Deep` | Also tests Julia -> Wolfram live through MathLink.jl (starts a Wolfram kernel; slower) |
| `-lean <path>` | `-LeanProject "<path>"` | Checks that the Lean project depends on Paperproof and reports its toolchain |
| `-ext <path>` | `-ExtensionsDir "<path>"` | Antigravity's extensions folder, if the automatic search does not find it |

## Steps

1. **Run** the script, adding the options the user gave:
   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\check-setup\scripts\check_setup.ps1"
   ```
   (`-ExecutionPolicy Bypass` applies to this one process only.) Do not edit the script or write a substitute. If it fails to start, report the error and stop.
2. **Report** the table exactly as printed. Do not add, drop or reinterpret rows, and do not state any version from memory.
3. **Notes**, at most one line per row that is BROKEN, or NOT INSTALLED for a part the user said they want:
   - NOT INSTALLED: the usual install step as text, for example the installer's web page, `] add MathLink`, `pip install sympy`, `PacletInstall["Wolfram/LeanLink"]`, `elan toolchain install stable`, or the extension name to search for.
   - BROKEN: the likely cause from the Detail column (licence prompt, no default Lean toolchain, not on PATH). If unclear, say so.
   - SKIP: what is needed to check it (both ends of a link installed, or an option to pass).
4. End with one line: how many rows are INSTALLED, and the single fix that matters most for what the user wants to do.

## Known limits

- Windows only.
- It checks one Python (the first working `python`, else `py -3`) and the default Julia environment; other environments are not seen.
- It does not check Antigravity settings, Claude, or whether the Wolfram licence allows a second kernel (the free Wolfram Engine licence allows two at a time, so Wolfbook and MathLink.jl can compete for them).
- The extension folder patterns and the MathLink.jl `-deep` test were checked on one Windows 11 machine (Antigravity IDE 2.10, MathLink.jl 0.6.6, Wolfram 15.0). Other versions may name folders differently, so a NOT INSTALLED or BROKEN on those rows may be the script's fault rather than the setup's.
- LeanLink is reported as installed if its paclet is present; it is not tested live.
