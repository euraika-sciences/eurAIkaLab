#!/usr/bin/env python3
"""gen_adapters.py — turn wp_style.yaml into native style files.

Usage:
    python gen_adapters.py STYLE.yaml [--out ADAPTERS_DIR]

Writes (default out = ../adapters next to this script):
    python/wildpeaches.mplstyle   matplotlib rcParams
    python/wp_style_gen.py        constants for wp_plot.py
    julia/wp_style_gen.jl         constants for WPPlot.jl
    r/wp_style_gen.R              constants for wp_plot.R
    wolfram/WPStyleGen.wl         constants for WPPlot.wl

Also validates the YAML: hex colors, sizes, and whether the categorical
palette stays distinguishable under simulated deuteranopia and protanopia.
Exit code 1 if validation finds an error.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

import yaml

HERE = Path(__file__).resolve().parent
HEX = re.compile(r"^#[0-9A-Fa-f]{6}$")

# Marker names per language, keyed by the YAML vocabulary.
MARKERS = {
    #               matplotlib  Makie         ggplot2  Wolfram
    "circle":        ("o",  ":circle",    16, "\"\\[FilledCircle]\""),
    "square":        ("s",  ":rect",      15, "\"\\[FilledSquare]\""),
    "triangle_up":   ("^",  ":utriangle", 17, "\"\\[FilledUpTriangle]\""),
    "diamond":       ("D",  ":diamond",   18, "\"\\[FilledDiamond]\""),
    "triangle_down": ("v",  ":dtriangle", 6,  "\"\\[FilledDownTriangle]\""),
    "plus":          ("P",  ":cross",     3,  "\"+\""),
    "x":             ("X",  ":xcross",    4,  "\"\\[Times]\""),
}
DASHES = {
    #            matplotlib  Makie       ggplot2     Wolfram
    "solid":   ("-",  ":solid",   "solid",   "None"),
    "dashed":  ("--", ":dash",    "dashed",  "Dashed"),
    "dotted":  (":",  ":dot",     "dotted",  "Dotted"),
    "dashdot": ("-.", ":dashdot", "dotdash", "DotDashed"),
}


# ------------------------------------------------------------ validation
def srgb_to_lin(c):
    c = c / 255.0
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def lin_to_lab(rgb):
    r, g, b = rgb
    x = 0.4124 * r + 0.3576 * g + 0.1805 * b
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = 0.0193 * r + 0.1192 * g + 0.9505 * b
    xn, yn, zn = 0.95047, 1.0, 1.08883

    def f(t):
        return t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116
    fx, fy, fz = f(x / xn), f(y / yn), f(z / zn)
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))


# Machado, Oliveira & Fernandes (2009), severity 1.0, linear RGB.
CVD = {
    "protanopia": [[0.152286, 1.052583, -0.204868],
                   [0.114503, 0.786281, 0.099216],
                   [-0.003882, -0.048116, 1.051998]],
    "deuteranopia": [[0.367322, 0.860646, -0.227968],
                     [0.280085, 0.672501, 0.047413],
                     [-0.011820, 0.042940, 0.968881]],
}


def hex_rgb(h):
    h = h.lstrip("#")
    import numpy as np
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def delta_e(h1, h2, m=None):
    import numpy as np
    a, b = srgb_to_lin(hex_rgb(h1)), srgb_to_lin(hex_rgb(h2))
    if m is not None:
        M = np.array(m)
        a = np.clip(M @ np.array(a), 0, 1)
        b = np.clip(M @ np.array(b), 0, 1)
    la, lb = lin_to_lab(list(a)), lin_to_lab(list(b))
    return sum((p - q) ** 2 for p, q in zip(la, lb)) ** 0.5


def validate(s):
    errors, warns = [], []
    colors = [s["page"][k] for k in ("background", "text", "muted", "grid")]
    colors += s["palette"]["categorical"] + s["palette"]["fill_only"]
    colors += [s["palette"]["highlight"], s["palette"]["context"]]
    for cm in s["colormaps"].values():
        colors += cm
    for c in colors:
        if not HEX.match(str(c)):
            errors.append(f"not a #RRGGBB color: {c}")
    if errors:
        return errors, warns
    for name, (w, h) in s["sizes"].items():
        if w <= 0 or h <= 0:
            errors.append(f"size {name} must be positive")
    for m in s["markers"]:
        if m not in MARKERS:
            errors.append(f"unknown marker `{m}`; known: {', '.join(MARKERS)}")
    for d in s["dashes"]:
        if d not in DASHES:
            errors.append(f"unknown dash `{d}`; known: {', '.join(DASHES)}")
    bg = s["page"]["background"]
    cat = s["palette"]["categorical"]
    for c in cat:
        if delta_e(c, bg) < 30:
            warns.append(f"{c} has low contrast with background {bg} (ΔE {delta_e(c, bg):.0f})")
    # The first four series are the ones that matter most in practice.
    for cond, M in CVD.items():
        for i in range(min(4, len(cat))):
            for j in range(i + 1, min(4, len(cat))):
                d = delta_e(cat[i], cat[j], M)
                if d < 20:
                    warns.append(f"{cat[i]} vs {cat[j]} hard to tell apart under {cond} (ΔE {d:.0f})")
    return errors, warns


# ------------------------------------------------------------ writers
def q(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def write_mplstyle(s, out):
    p, f, a, ln = s["page"], s["fonts"], s["axes"], s["lines"]
    hexes = ", ".join(f"'{c.lstrip('#')}'" for c in s["palette"]["categorical"])
    lines = [
        f"# generated from wp_style.yaml v{s['version']} — do not edit; edit the YAML",
        f"figure.facecolor: {p['background'].lstrip('#')}",
        f"axes.facecolor: {p['background'].lstrip('#')}",
        f"savefig.facecolor: {p['background'].lstrip('#')}",
        f"savefig.edgecolor: {p['background'].lstrip('#')}",
        "figure.dpi: 72",
        f"savefig.dpi: {72 * s['output']['scale']}",
        "savefig.bbox: standard",
        "figure.constrained_layout.use: True",
        "font.family: serif",
        "font.serif: " + ", ".join(f["family"]),
        f"mathtext.fontset: {f['math']}",
        f"text.color: {p['text'].lstrip('#')}",
        f"axes.labelcolor: {p['text'].lstrip('#')}",
        f"axes.edgecolor: {p['text'].lstrip('#')}",
        f"axes.labelsize: {f['size']['label']}",
        f"axes.titlesize: {f['size']['label']}",
        f"xtick.labelsize: {f['size']['tick']}",
        f"ytick.labelsize: {f['size']['tick']}",
        f"xtick.labelcolor: {p['muted'].lstrip('#')}",
        f"ytick.labelcolor: {p['muted'].lstrip('#')}",
        f"xtick.color: {p['text'].lstrip('#')}",
        f"ytick.color: {p['text'].lstrip('#')}",
        f"legend.fontsize: {f['size']['legend']}",
        f"legend.frameon: {s['legend']['frame']}",
        f"axes.linewidth: {a['spine_width']}",
        f"axes.spines.top: {'top' in a['spines']}",
        f"axes.spines.right: {'right' in a['spines']}",
        f"axes.spines.left: {'left' in a['spines']}",
        f"axes.spines.bottom: {'bottom' in a['spines']}",
        f"axes.grid: {a['grid']}",
        f"grid.color: {p['grid'].lstrip('#')}",
        f"axes.xmargin: {a['margins']}",
        f"axes.ymargin: {a['margins']}",
        f"xtick.direction: {a['tick_direction']}",
        f"ytick.direction: {a['tick_direction']}",
        f"xtick.major.size: {a['tick_length']}",
        f"ytick.major.size: {a['tick_length']}",
        f"xtick.major.width: {a['tick_width']}",
        f"ytick.major.width: {a['tick_width']}",
        f"lines.linewidth: {ln['width']}",
        f"lines.markersize: {ln['marker_size']}",
        f"lines.markeredgewidth: {ln['marker_edge']}",
        f"errorbar.capsize: {ln['errorbar_cap']}",
        f"axes.prop_cycle: cycler('color', [{hexes}])",
        "image.cmap: viridis",
        "axes.unicode_minus: False  # ET Book has no U+2212 minus glyph",
    ]
    (out / "python" / "wildpeaches.mplstyle").write_text("\n".join(lines) + "\n", encoding="utf-8")


def write_python(s, out):
    body = [
        f"# generated from wp_style.yaml v{s['version']} — do not edit; edit the YAML",
        f"STYLE = {s!r}",
        f"MARKERS = {[MARKERS[m][0] for m in s['markers']]!r}",
        f"DASHES = {[DASHES[d][0] for d in s['dashes']]!r}",
    ]
    (out / "python" / "wp_style_gen.py").write_text("\n".join(body) + "\n", encoding="utf-8")


def jl(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return q(v)
    if isinstance(v, list):
        return "[" + ", ".join(jl(x) for x in v) + "]"
    if isinstance(v, dict):
        return "(; " + ", ".join(f"{k} = {jl(x)}" for k, x in v.items()) + ")"
    raise TypeError(v)


def write_julia(s, out):
    body = [
        f"# generated from wp_style.yaml v{s['version']} — do not edit; edit the YAML",
        f"const WP = {jl(s)}",
        "const WP_MARKERS = [" + ", ".join(MARKERS[m][1] for m in s["markers"]) + "]",
        "const WP_DASHES = [" + ", ".join(DASHES[d][1] for d in s["dashes"]) + "]",
    ]
    (out / "julia" / "wp_style_gen.jl").write_text("\n".join(body) + "\n", encoding="utf-8")


def r(v):
    if isinstance(v, bool):
        return "TRUE" if v else "FALSE"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return q(v)
    if isinstance(v, list):
        if all(not isinstance(x, (list, dict)) for x in v):
            return "c(" + ", ".join(r(x) for x in v) + ")"
        return "list(" + ", ".join(r(x) for x in v) + ")"
    if isinstance(v, dict):
        return "list(" + ", ".join(f"{k} = {r(x)}" for k, x in v.items()) + ")"
    raise TypeError(v)


def write_r(s, out):
    body = [
        f"# generated from wp_style.yaml v{s['version']} — do not edit; edit the YAML",
        f"WP <- {r(s)}",
        "WP_SHAPES <- c(" + ", ".join(str(MARKERS[m][2]) for m in s["markers"]) + ")",
        "WP_LINETYPES <- c(" + ", ".join(q(DASHES[d][2]) for d in s["dashes"]) + ")",
    ]
    (out / "r" / "wp_style_gen.R").write_text("\n".join(body) + "\n", encoding="utf-8")


def wl(v):
    if isinstance(v, bool):
        return "True" if v else "False"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return q(v)
    if isinstance(v, list):
        return "{" + ", ".join(wl(x) for x in v) + "}"
    if isinstance(v, dict):
        return "<|" + ", ".join(f"{q(k)} -> {wl(x)}" for k, x in v.items()) + "|>"
    raise TypeError(v)


def write_wolfram(s, out):
    body = [
        f"(* generated from wp_style.yaml v{s['version']} - do not edit; edit the YAML *)",
        f"WPStyle = {wl(s)};",
        "WPMarkers = {" + ", ".join(MARKERS[m][3] for m in s["markers"]) + "};",
        "WPDashes = {" + ", ".join(DASHES[d][3] for d in s["dashes"]) + "};",
    ]
    (out / "wolfram" / "WPStyleGen.wl").write_text("\n".join(body) + "\n", encoding="utf-8")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("style")
    ap.add_argument("--out", default=str(HERE.parent / "adapters"))
    a = ap.parse_args()
    s = yaml.safe_load(Path(a.style).read_text(encoding="utf-8"))
    errors, warns = validate(s)
    for w in warns:
        print("WARN ", w)
    for e in errors:
        print("ERROR", e)
    if errors:
        sys.exit(1)
    out = Path(a.out)
    for d in ("python", "julia", "r", "wolfram"):
        (out / d).mkdir(parents=True, exist_ok=True)
    write_mplstyle(s, out)
    write_python(s, out)
    write_julia(s, out)
    write_r(s, out)
    write_wolfram(s, out)
    print(f"style v{s['version']}: adapters written to {out}")


if __name__ == "__main__":
    main()
