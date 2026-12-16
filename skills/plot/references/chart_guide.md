# Chart guide

Pick the chart from the question the figure answers, not from the data type.

| Question | Chart | House notes |
|---|---|---|
| How does y change with x (continuous)? | Line | Direct labels at line ends; ≤ 4 series before you consider small multiples |
| Is there a relationship between two measured variables? | Scatter | Add a fit line only if the article discusses the fit; say which fit in the caption |
| What does the distribution look like? | Histogram, or ECDF for comparing distributions | State bin width in the caption; never vary bin width silently |
| How do a few groups compare on one number? | Dot plot, or bar if zero is meaningful | Bars start at zero, always. Sort groups by value unless order has meaning |
| How uncertain is each estimate? | Points with error bars | Caption says whether bars are SD, SE or a 95% CI, and gives n |
| How does a quantity vary over a 2-D domain? | Heatmap or filled contour | `sequential` colormap for magnitudes; `diverging` only when zero (or another midpoint) is meaningful, centered on it |
| Direction and magnitude over a plane | Quiver/streamlines | Data plots only; schematic vector diagrams are not /plot's job |
| Spans orders of magnitude | Log axis | Say "log scale" in the axis label or caption; label ticks as 10^n |
| Model vs data | Data as points, model as a line | Data in series color, model in `context` gray or vice versa: never both bold |

## Avoid

- **Pie and donut charts.** Use a sorted bar or dot plot.
- **Dual y-axes.** Use two stacked panels with a shared x-axis, or normalize.
- **3-D bars or surfaces** for data that is not 3-D. A heatmap reads more accurately.
- **Rainbow / jet colormaps.** They create false boundaries and fail for color-blind readers.
- **Legends when direct labels fit.** The reader shouldn't have to look back and forth.
- **Titles inside the plot.** The caption is the title.

## Multi-panel figures

Use panels only when side-by-side comparison is the point: the same axes under two conditions, or a quantity and its residuals. Then:

- share the axis that is being compared, with the same limits,
- label panels (a), (b) in the top-left,
- prefer stacking vertically for a shared x-axis and placing side by side for a shared y-axis,
- keep to the `main_tall` or `full` preset so text doesn't shrink.

## Redundant encoding

With three or more series, or when the figure might be printed, add `dash=True` (and `marker=True` for sparse data) so the series are distinct in grayscale. The palette alone keeps the first four series apart under simulated red-green color blindness, but not in grayscale.

## Captions

Captions start with what the figure shows. Leave out "Figure N" if your site or document numbers figures itself. Give units only if the axes don't, n, what the error bars are, and the data source if it isn't ours.
