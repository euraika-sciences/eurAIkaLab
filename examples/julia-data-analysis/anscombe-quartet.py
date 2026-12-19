"""Figure 4 of the eurAIkaLab article: Anscombe's quartet in the house style
(four panels, shared least-squares line).

Run from anywhere:
    python examples/julia-data-analysis/anscombe-quartet.py [path/to/plot/adapters/python]

The adapter path defaults to the copy of the plot skill in this repository.
The figure is written to img/ next to this script.
"""
import sys, csv
from pathlib import Path

HERE = Path(__file__).resolve().parent
ADAPTERS = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parents[1] / "skills" / "plot" / "adapters" / "python"
sys.path.insert(0, str(ADAPTERS))

import numpy as np, matplotlib
matplotlib.use("Agg")
import wp_plot as wp

DATA = HERE / "data" / "anscombe.csv"
with open(DATA, newline="") as f:
    rows = list(csv.DictReader(f))

fig, axes = wp.figure("main_tall", 2, 2, sharex=True, sharey=True)
axes = axes.ravel()
xfit = np.array([3.0, 20.0])
for ax, s in zip(axes, ["I", "II", "III", "IV"]):
    x = np.array([float(r["x"]) for r in rows if r["set"] == s])
    y = np.array([float(r["y"]) for r in rows if r["set"] == s])
    b, a = np.polyfit(x, y, 1)
    ax.plot(xfit, a + b * xfit, **wp.context())
    ax.scatter(x, y, s=30, zorder=3, **wp.series(0))
    ax.set(xlabel="x", ylabel="y", xlim=(3, 20), ylim=(2, 14), xticks=[5, 10, 15, 20])
wp.panel_labels(axes)
wp.save(fig, "anscombe-quartet",
        alt="Anscombe's quartet: four scatter plots with the same least-squares line y = 3 + 0.5x; "
            "set I is a noisy line, II a curve, III a line with one outlier, IV a vertical stack with one far point.",
        data=[str(DATA)], project=str(HERE),
        script=str(Path(__file__).resolve()))
