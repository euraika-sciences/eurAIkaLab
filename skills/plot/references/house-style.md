# The house style

The plot skill ships with the Wild Peaches house style: a cream page background, ET Book text, KaTeX-style math and one colorblind-safe palette, the same in every language. To use your own style, edit `style/wp_style.yaml` (see "Changing the style" below). Exact matching across languages isn't the goal; a reader should see one consistent style.

Scope: **data plots only**. Schematics, geometric diagrams and illustrations are outside this skill.

## Where things live

```
plot/
  SKILL.md                   the /plot command (Antigravity)
  style/wp_style.yaml        ← the one file you edit
  scripts/gen_adapters.py    YAML → native style files (+ palette validation)
  scripts/check_png.py       language-independent checks on finished PNGs
  adapters/python/  wp_plot.py, wildpeaches.mplstyle, wp_style_gen.py
  adapters/julia/   WPPlot.jl, wp_style_gen.jl          (CairoMakie)
  adapters/r/       wp_plot.R, wp_style_gen.R           (ggplot2, ragg)
  adapters/wolfram/ WPPlot.wl, WPStyleGen.wl
  fonts/            ET Book TTFs + MIT license
  references/       templates.md, chart_guide.md, this file
```

Each project that saves figures gets:

```
<project>/plots/<name>.<py|jl|R|wl>   the script for one figure
<project>/plots/<name>.json           sidecar written by the save helper (alt text, script, style version)
<project>/img/<name>.png              the figure
```

## House rules (enforced where a script can enforce them)

| Rule | Enforced by |
|---|---|
| Size is a preset: `main` 720×450, `main_tall` 720×600, `main_square` 600×600, `margin` 300×240, `full` 1100×550, `hero` 1200×630 (CSS px), exported at 2× | save helper, check_png |
| Background `#fffff8` | style, check_png |
| Colors from the palette or a house colormap only | save helper (Python, Julia, R), check_png |
| Every axis has a label, with units in parentheses where the quantity has units | save helper (labels); units: review |
| No title in the plot: the caption is the title | save helper |
| Alt text of at least one sentence: what is plotted against what, and the main pattern | save helper |
| One panel unless comparison is the point; panels labeled (a), (b) | save helper warns; review |
| Direct labels at line ends instead of a legend when they fit | review |
| Bars start at zero; log axes are said to be log | review |
| Error bars are defined (SD, SE or CI) and n is stated in the caption | review |

## Style details

- **Fonts:** ET Book (internal family name `ETBembo`), the *line-figures* cut so tick numbers align; math in Computer Modern to match KaTeX. ET Book has no U+2212 minus sign, so the adapters use a plain hyphen for negative ticks.
- **Palette:** Okabe & Ito (2008), reordered so the first four series stay furthest apart under simulated deuteranopia and protanopia (Machado et al. 2009). Yellow is for fills only, because it has too little contrast with the cream background. `highlight` is for the one series the text is about; `context` gray is for series that only give context.
- **Colormaps:** `sequential` (viridis), `sequential_alt` (cividis), `diverging` (ColorBrewer RdBu, for data with a meaningful midpoint), stored as explicit stops so every language draws the same gradient.
- **Sizes:** 1 CSS px = 1 pt at 72 dpi in every adapter, so a 15 px label renders at about the size of body text.

## Fonts

Python registers the bundled ET Book automatically. R and Wolfram need it installed on the system: on Windows, right-click each `*-line-figures.ttf` in `fonts/` → Install. **Install only the line-figures cuts**: the old-style italic shares the family name `ETBembo` and could be picked instead. If ET Book is missing, the adapters fall back to the next family listed in `wp_style.yaml` (Palatino, Book Antiqua, Georgia, ...).

## Changing the style

1. Edit `style/wp_style.yaml` and bump `version`.
2. Run `python scripts/gen_adapters.py style/wp_style.yaml` (needs Python with PyYAML). It validates colors, sizes, contrast with the background and color-blind separation, then rewrites the generated style files for all four languages. Don't edit the `*_gen.*` files or the `.mplstyle` by hand.
3. `check_png.py` notes any figure made with an older style version, so it can be regenerated.

## Checking a figure

```
python scripts/check_png.py <project> <name> --cvd-out <temp folder>
```

checks the size, background, palette and sidecar. `--cvd-out` writes a strip (original | deuteranopia | protanopia | grayscale) for a visual check; keep that folder outside `img/`. It needs Python with numpy, Pillow and PyYAML.

## Language status

| Language | Library | Status |
|---|---|---|
| Python | matplotlib | Tested |
| R | ggplot2 (+ ragg) | Tested. Colors follow factor-level order, so put the main series first in `levels`. |
| Julia | CairoMakie; GLMakie for interactive windows | Tested for scatter plots and saving (CairoMakie 0.15, Julia 1.12), including a figure viewed in GLMakie and saved through CairoMakie; 3D surfaces display and rotate in GLMakie; `-run` (agent writes `plots/_inbox.jl`, the REPL runs it) tested end to end. Lines, heatmaps and direct labels not yet exercised. Math via `L"..."` (MathTeXEngine). |
| Wolfram | built-in | Not yet tested end to end. Ticks stay inward (no global option for that). The free option is the Wolfram Engine. |

## Known limits

- check_png can't see titles or labels in pixels. Those checks happen in the save helpers, so a figure saved without the helper skips them.
- Color-blindness simulation is a model (Machado 2009, full severity). It flags likely problems; it doesn't prove readability.
