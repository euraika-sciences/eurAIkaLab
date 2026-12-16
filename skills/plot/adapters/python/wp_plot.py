"""wp_plot.py — Wild Peaches house style for matplotlib.

    import wp_plot as wp
    fig, ax = wp.figure("main")
    ax.plot(t, y, **wp.series(0))
    ax.set(xlabel="Time (h)", ylabel="Area (cm$^2$)")
    wp.direct_label(ax, ax.lines[0], "wild type")
    wp.save(fig, "slime-area-vs-time", alt="...", data=["data/area.csv"], seed=1)

`save` refuses to write a figure that breaks the house rules (missing axis
labels, a title, an off-palette color, a non-preset size) and writes:
    <project>/img/<name>.png        the figure, at 2x
    <project>/plots/<name>.json     sidecar: alt text, script, data hashes,
                                    seed, style and package versions
"""
from __future__ import annotations

import datetime as _dt
import hashlib
import inspect
import json
import platform
import sys
import warnings
from pathlib import Path

import matplotlib as mpl
import matplotlib.pyplot as plt
from matplotlib import font_manager
from matplotlib.colors import LinearSegmentedColormap, to_hex

from wp_style_gen import STYLE, MARKERS, DASHES

HERE = Path(__file__).resolve().parent
S = STYLE


class StyleError(ValueError):
    """A figure breaks a house rule; the message says which."""


# ------------------------------------------------------------------ setup
def _register_fonts():
    """Use bundled ET Book (line figures) if it is not installed."""
    for d in (HERE.parent.parent / "fonts", HERE / "fonts"):
        for f in d.glob("et-book-*line-figures.ttf"):
            font_manager.fontManager.addfont(str(f))
        for f in d.glob("et-book-display-italic*.ttf"):
            font_manager.fontManager.addfont(str(f))


def use():
    """Apply the house style globally."""
    _register_fonts()
    plt.style.use(str(HERE / "wildpeaches.mplstyle"))


def resolved_font() -> str:
    """The font family matplotlib actually found (for the report)."""
    return Path(font_manager.findfont(font_manager.FontProperties(family="serif"))).name


def figure(preset: str = "main", nrows: int = 1, ncols: int = 1, **kw):
    """New figure at a preset size. Panels only when comparison is the point."""
    use()
    if preset not in S["sizes"]:
        raise StyleError(f"unknown preset `{preset}`; use one of {list(S['sizes'])}")
    w, h = S["sizes"][preset]
    if nrows * ncols > 1:
        warnings.warn("multi-panel figure: keep it only if side-by-side comparison "
                      "is the point; label panels with wp.panel_labels()", stacklevel=2)
    fig, ax = plt.subplots(nrows, ncols, figsize=(w / 72, h / 72), dpi=72, **kw)
    fig._wp_preset = preset
    return fig, ax


# ------------------------------------------------------------------ styling
def series(i: int, marker: bool = False, dash: bool = False) -> dict:
    """Style for the i-th series. Add marker/dash for redundant encoding."""
    cat = S["palette"]["categorical"]
    d = {"color": cat[i % len(cat)]}
    if marker:
        d["marker"] = MARKERS[i % len(MARKERS)]
    if dash:
        d["linestyle"] = DASHES[i % len(DASHES)]
    return d


def highlight() -> dict:
    return {"color": S["palette"]["highlight"], "zorder": 3}


def context() -> dict:
    """Gray, thinner: for series that give context, not the story."""
    return {"color": S["palette"]["context"], "linewidth": S["lines"]["width"] * 0.6,
            "zorder": 1}


def cmap(kind: str = "sequential") -> LinearSegmentedColormap:
    """House colormap: sequential (viridis), sequential_alt (cividis), diverging."""
    return LinearSegmentedColormap.from_list(f"wp_{kind}", S["colormaps"][kind])


def direct_label(ax, line, text: str, dx: float = 6, **kw):
    """Label a line at its last point, in the line's color (replaces a legend)."""
    x, y = line.get_xdata()[-1], line.get_ydata()[-1]
    ax.annotate(text, (x, y), xytext=(dx, 0), textcoords="offset points",
                va="center", color=line.get_color(),
                fontsize=S["fonts"]["size"]["annotation"], annotation_clip=False, **kw)


def panel_labels(axes, start: str = "a"):
    """(a), (b), … at the top-left of each panel."""
    for k, ax in enumerate(getattr(axes, "flat", axes)):
        ax.text(-0.02, 1.02, f"({chr(ord(start) + k)})", transform=ax.transAxes,
                ha="right", va="bottom", fontsize=S["fonts"]["size"]["panel_label"])


# ------------------------------------------------------------------ checks
def _allowed_colors():
    p = S["palette"]
    ok = set(c.lower() for c in p["categorical"] + p["fill_only"]
             + [p["highlight"], p["context"]])
    ok |= {S["page"][k].lower() for k in ("background", "text", "muted", "grid")}
    ok |= {"#000000", "#ffffff"}
    return ok


def _colors_in(ax):
    """Explicit colors of lines, markers and bars (not colormapped artists)."""
    out = []
    for ln in ax.get_lines():
        out.append(("line", to_hex(ln.get_color())))
    for pc in ax.collections:
        if pc.get_array() is not None:        # colormapped: checked via cmap name
            continue
        for c in pc.get_facecolors():
            if c[3] > 0:
                out.append(("collection", to_hex(c[:3])))
    for pt in ax.patches:
        fc = pt.get_facecolor()
        if fc[3] > 0:
            out.append(("patch", to_hex(fc[:3])))
    return out


def check(fig) -> list[str]:
    """Return a list of rule violations (empty list = clean)."""
    problems = []
    preset = getattr(fig, "_wp_preset", None)
    w, h = fig.get_size_inches() * 72
    sizes = {k: tuple(v) for k, v in S["sizes"].items()}
    if preset is None and (round(w), round(h)) not in sizes.values():
        problems.append(f"size {w:.0f}x{h:.0f} px is not a preset; use wp.figure(preset)")
    ok = _allowed_colors()
    for ax in fig.axes:
        if not ax.axison or ax.get_label() == "<colorbar>":
            continue
        if not ax.get_xlabel().strip():
            problems.append("an axis has no x label")
        if not ax.get_ylabel().strip():
            problems.append("an axis has no y label")
        if ax.get_title().strip() and not S["axes"]["title"]:
            problems.append(f"title `{ax.get_title()}`: put it in the caption instead")
        for kind, c in _colors_in(ax):
            if c.lower() not in ok:
                problems.append(f"{kind} color {c} is not in the palette")
        for im in ax.images + [c for c in ax.collections if c.get_array() is not None]:
            name = im.get_cmap().name
            if not name.startswith("wp_") and name not in ("viridis", "cividis"):
                problems.append(f"colormap `{name}`: use wp.cmap()")
    if fig._suptitle is not None and fig._suptitle.get_text().strip():
        problems.append("figure suptitle: put it in the caption instead")
    return sorted(set(problems))


# ------------------------------------------------------------------ save
def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _caller_script():
    for fr in inspect.stack()[2:]:
        if fr.filename and not fr.filename.startswith("<") and Path(fr.filename).resolve() != Path(__file__).resolve():
            return str(Path(fr.filename).resolve())
    return None


def save(fig, name: str, *, alt: str, data=(), seed=None, project=".",
         note: str = "", strict: bool = True, script=None) -> Path:
    """Check the figure, then write img/<name>.png and plots/<name>.json.
    `script`: file holding the plotting code; defaults to the calling script
    (None from a REPL, so pass the file the snippet was saved to)."""
    if not alt or len(alt.split()) < 5:
        raise StyleError("alt text is required (at least a full sentence): "
                         "say what is plotted against what, and the main pattern")
    problems = check(fig)
    if problems and strict:
        raise StyleError("figure breaks house rules:\n  - " + "\n  - ".join(problems))
    for p in problems:
        warnings.warn(p, stacklevel=2)

    proj = Path(project).resolve()
    out = proj / S["output"]["out_dir"] / f"{name}.{S['output']['format']}"
    meta = proj / S["output"]["meta_dir"] / f"{name}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    meta.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out, dpi=72 * S["output"]["scale"], facecolor=S["page"]["background"])

    w, h = (fig.get_size_inches() * 72).round().astype(int).tolist()
    side = {
        "name": name,
        "image": str(out.relative_to(proj)),
        "alt": alt,
        "note": note,
        "preset": getattr(fig, "_wp_preset", None),
        "size_css_px": [w, h],
        "scale": S["output"]["scale"],
        "script": str(Path(script).resolve()) if script else _caller_script(),
        "data": [{"path": str(d), "sha256": _sha256(Path(d))} for d in data],
        "seed": seed,
        "style_version": S["version"],
        "language": f"Python {platform.python_version()}",
        "packages": {"matplotlib": mpl.__version__,
                     **{m: sys.modules[m].__version__ for m in ("numpy", "pandas", "scipy")
                        if m in sys.modules and hasattr(sys.modules[m], "__version__")}},
        "font": resolved_font(),
        "created": _dt.datetime.now().isoformat(timespec="seconds"),
    }
    meta.write_text(json.dumps(side, indent=2), encoding="utf-8")
    return out
