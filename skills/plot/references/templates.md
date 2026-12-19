# Snippet templates

Fill in `STYLE` (the absolute path of the folder holding the plot skill's SKILL.md, with forward slashes), the variable names, plot lines, labels, preset, `NAME` and the workspace path (`WS`, the folder that will hold `img/`). The first line loads the house style; re-running it in the same session is harmless.

The save line records `script=` as `WS/plots/NAME.<ext>`. Before saving, the user pastes the final snippet into that file, so the figure can be regenerated later.

## Python (matplotlib)

```python
import sys; sys.path.insert(0, r"STYLE/adapters/python"); import wp_plot as wp, matplotlib.pyplot as plt
fig, ax = wp.figure("main")
ax.plot(t, v, **wp.series(0))
ax.set(xlabel="Time (s)", ylabel="Speed (m/s)")
plt.show()
# wp.save(fig, "NAME", alt="<what is plotted against what, and the main pattern>", project=r"WS", script=r"WS/plots/NAME.py")
```

- Several series: `ln, = ax.plot(x, y, **wp.series(i, dash=True)); wp.direct_label(ax, ln, "label")` for each `i`.
- Scatter: `ax.scatter(x, y, s=36, **wp.series(0))`.
- Histogram: `ax.hist(y, bins=30, color=wp.series(0)["color"])`.
- Heatmap: `im = ax.imshow(Z, cmap=wp.cmap("sequential"), origin="lower", extent=[x0, x1, y0, y1]); fig.colorbar(im, ax=ax, label="… (unit)")`.
- Log axis: `ax.set_yscale("log")`.
- In Jupyter, `plt.show()` can be replaced by `fig`.

## Julia (CairoMakie)

```julia
isdefined(Main, :WPPlot) || include("STYLE/adapters/julia/WPPlot.jl"); using .WPPlot, CairoMakie
fig, ax = wp_figure(:main)
lines!(ax, t, v; wp_series(1)...)
ax.xlabel = "Time (s)"; ax.ylabel = "Speed (m/s)"
display(fig)
# wp_save(fig, "NAME"; alt = "<what is plotted against what, and the main pattern>", project = raw"WS", script = raw"WS/plots/NAME.jl")
```

- Several series: `lines!(ax, x, y; wp_series(i; dash = true)...); wp_direct_label!(ax, x, y, "label"; i)` for each `i` (1-based).
- Scatter: `scatter!(ax, x, y; wp_series(1)...)`.
- Histogram: `hist!(ax, y; bins = 30, color = wp_series(1).color)`.
- Heatmap: `hm = heatmap!(ax, x, y, Z; colormap = wp_cmap(:sequential)); Colorbar(fig[1, 2], hm; label = "… (unit)")`.
- Log axis: `ax.yscale = log10`.
- **Interactive window (`-gl`):** add `using GLMakie; GLMakie.activate!(inline = false)` after the setup line. `display(fig)` then opens a window: scroll to zoom, right-drag to pan, Ctrl+left-click to reset (2D only; in 3D, left-drag rotates). GLMakie reuses one window, so a second `display` replaces the first plot; for a separate window use `display(GLMakie.Screen(), fig)`. `wp_save` still writes the file with CairoMakie. `CairoMakie.activate!()` switches back to the plot pane.
- **Run in the REPL (`-run`):** once per session the user runs the setup line, then `wp_inbox_start(raw"WS/plots/_inbox.jl")`. After that, write each snippet (without the setup line) to `WS/plots/_inbox.jl`; the REPL runs it within about a second, with the user's variables. `wp_inbox_stop()` stops it.
- 3D surface (`-surface`): `fig, ax = wp_figure(:main_square; three_d = true); surface!(ax, x, y, Z; colormap = wp_cmap(:sequential))`, with `ax.xlabel`, `ax.ylabel` and `ax.zlabel`. Suggest `-gl` with it, since 3D is easier to read when it can be rotated.

## R (ggplot2)

```r
if (!exists("theme_wp")) source("STYLE/adapters/r/wp_plot.R")
p <- ggplot(data.frame(t = t, v = v), aes(t, v)) +
  geom_line(colour = WP$palette$categorical[1]) +
  labs(x = "Time (s)", y = "Speed (m/s)")
print(p)
# wp_save(p, "NAME", alt = "<what is plotted against what, and the main pattern>", preset = "main", project = "WS", script = "WS/plots/NAME.R")
```

- Several series: a long data frame with a factor column (main series first in `levels`), `aes(colour = series)`, `+ scale_colour_wp() + wp_direct_labels(df, x, y, series)`.
- Scatter: `geom_point(colour = WP$palette$categorical[1])`.
- Histogram: `ggplot(data.frame(v = v), aes(v)) + geom_histogram(bins = 30, fill = WP$palette$categorical[1])`.
- Heatmap: `geom_raster(aes(fill = z)) + scale_fill_wp_c("sequential")`.
- Log axis: `+ scale_y_log10()`.
- The preset is chosen at save time (`preset =`); the on-screen preview takes the window size.

## Wolfram

```wolfram
If[!MemberQ[$Packages, "WPPlot`"], Get["STYLE/adapters/wolfram/WPPlot.wl"]]; WPUse["main"];
p = ListLinePlot[Transpose[{t, v}], FrameLabel -> {"Time (s)", "Speed (m/s)"}]
(* WPSave[p, "NAME", "alt" -> "<what is plotted against what, and the main pattern>", "preset" -> "main", "project" -> "WS", "script" -> "WS/plots/NAME.wl"] *)
```

- Several series: `ListLinePlot[{Transpose[{x, y1}], Transpose[{x, y2}]}, PlotLabels -> {"a", "b"}, …]` (the house `PlotStyle` cycles the palette).
- Scatter: `ListPlot`. Histogram: `Histogram[v, 30]`.
- Heatmap: `ListDensityPlot[Z, ColorFunction -> WPColorFunction["sequential"]]`.
- Log axis: `ListLogPlot`.
