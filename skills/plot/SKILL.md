---
name: plot
description: Write paste-ready code for a data plot in the house style (Okabe-Ito palette, ET Book font, cream background, preset sizes), in the language of the open file (Python/matplotlib, Julia/CairoMakie with an interactive GLMakie window on request, R/ggplot2, Wolfram). Returns code only and never runs it; with -run (Julia) it writes the snippet to plots/_inbox.jl, the one file it may write, so the user's REPL runs it. Use on /plot, e.g. "/plot t,v -line", or when the user asks for plotting code for variables in their workspace.
---

# /plot: code only

Return a short code block that the user pastes into their REPL, looks at and adjusts there. **Do not run the code or make the plot yourself, and do not create or edit any file, except `WS/plots/_inbox.jl` with `-run`.** The reply is the code block plus at most two lines of notes.

`STYLE` below means **the folder this SKILL.md is in** (normally `~/.gemini/config/skills/plot`). Write it into snippets as a full absolute path with forward slashes. The house style lives there, in `style/wp_style.yaml` and the adapters, and is never copied into a snippet.

Read `references/templates.md` and `references/chart_guide.md` once per session before the first snippet. `references/house-style.md` explains the style and how to change it.

## Command

```
/plot [<x>,]<y>[+<y2>...] [-kind] [options] [-- free-text request]
```

| Part | Meaning | Example |
|---|---|---|
| `<x>,<y>` | **First name horizontal (independent), second vertical (dependent)**, as in "t, v". One name only: `y` against its index (for `-hist`, the distribution of `y`). | `t,v` |
| `+` | Several series on the same axes, joined in the second position | `t,v_wild+v_cold` |
| `-line` (default) `-scatter` `-step` `-hist` `-bar` `-heat` `-contour` | Chart type. `-heat`/`-contour` take a matrix: `Z` or `Z,x,y` | `-scatter` |
| `-surface` | 3D surface of a matrix, `Z,x,y` (Julia only) | `-surface` |
| `-gl` | Julia only: show the plot in an interactive GLMakie window (zoom, pan; rotate in 3D). Saving still uses CairoMakie | `-gl` |
| `-run` | Julia only: write the snippet to `WS/plots/_inbox.jl` instead of the chat, so the user's REPL runs it (see *Running in the REPL*) | `-run` |
| `-preset <name>` | `main` (default), `main_tall`, `main_square`, `margin`, `full`, `hero` | `-preset margin` |
| `-logx` `-logy` | Log axes | |
| `-dash` `-marker` | Redundant encodings (use for 3+ series) | |
| `-x "<label>"` `-y "<label>"` | Axis labels with units | `-y "Speed (m/s)"` |
| `-name <slug>` | Name used in the commented-out save line (default `<y>-vs-<x>`) | `-name speed-time` |
| `-- <text>` | Anything else, in words | `-- highlight the cold series` |
| `-help` | Show this table and the notes on language and changing a plot; write no code | `-help` |

The order is x first, then y. If the names suggest the user meant the other order (a time or position variable given second), plot in the order given and say in a note which axis each went on.

If the arguments don't parse, or a name could mean two things, say what you understood and ask. Never guess silently.

To change a plot, the user pastes their current snippet with `/plot -- <change>`. Return the whole revised snippet, changing only what was asked.

## Steps

1. **Language.** Use the active editor file's language: `.py`/`.ipynb` → Python, `.jl` → Julia, `.R`/`.Rmd`/`.qmd` → R, `.wl`/`.wls`/`.nb` → Wolfram. If there's no active file, use the workspace's main language; if that's unclear, ask.
2. **Variables.** Use the user's variable names exactly as they are in the file, assuming they exist in the REPL. **Never invent, simulate or recompute data.** If a name isn't in the file, ask.
3. **Labels.** Take names and units from the code (comments, docstrings, names like `t_s`, unit packages). If the unit is unknown, write the variable name plus ` (units?)` and say so in a note.
4. **Write the snippet** from `references/templates.md`: the setup line, figure, plot calls, labels, a line that shows the plot, and the save call **commented out**, with `STYLE`, the workspace path (`WS`) and a placeholder alt text filled in. Keep it flat (no function), short, and in the template's order, so each line is easy to change.
5. **Reply** with the code block and at most two notes: anything assumed (argument order, a guessed unit) and anything the user must fill in before saving (alt text, `(units?)`).

## Running in the REPL (`-run`, Julia)

You cannot type into the user's REPL. With `-run`, write the snippet to `WS/plots/_inbox.jl`, replacing the whole file, and reply in one line: what you wrote, plus the notes from step 5. The user's REPL runs the file each time it changes, if they have started the inbox with `wp_inbox_start("WS/plots/_inbox.jl")` after the setup line. The first time in a session, **before writing the file**, give that setup line and the `wp_inbox_start` call as a code block (or just `plotlab()`, if the user has added `adapters/julia/startup-snippet.jl` to their Julia startup file), ask the user to run them in the REPL, and wait for them to say it's running: the inbox ignores whatever is already in the file when it starts, so code written before that would never run. Write the file only on `-run`; never run it yourself, and never write any other file. If the user's rules ask you to confirm before writing files, confirm as usual.

## Rules carried into every snippet

- Size is always a preset (`wp.figure("main")`, `wp_figure(:main)`, `preset = "main"`, `WPUse["main"]`).
- Colors only from `series(i)`, `highlight`, `context` and the house colormaps; never a named color.
- No in-plot title: the caption is the title. Direct labels at line ends instead of a legend when they fit.
- One panel unless comparison is the point. Bars start at zero.
- The save line uses the house save helper, which checks the figure and writes `img/<name>.png` and `plots/<name>.json`. It records `script=` as `plots/<name>.<ext>`: in the notes, remind the user to paste the final snippet into that file before saving, so the figure can be regenerated. After saving, they can check it with `python "STYLE/scripts/check_png.py" <workspace> <name>`.
