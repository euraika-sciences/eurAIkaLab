#!/usr/bin/env python3
"""check_png.py — language-independent checks on finished plots in the house style.

Usage:
    python check_png.py PROJECT_DIR [NAME ...] [--style STYLE.yaml] [--cvd-out DIR]

Checks every img/<name>.png (or the names given) against the house style:
  size      width x height equals a preset x scale
  bg        corner pixels match the page background (#fffff8)
  palette   saturated pixels lie on a palette color, its blend with the
            background (antialiasing), or a house colormap
  sidecar   plots/<name>.json exists with alt text, script and style version
With --cvd-out, also writes <name>.cvd.png (original | deuteranopia |
protanopia | grayscale) to that directory for a visual check. Keep these
out of img/, so they are not mistaken for figures.
Exit code 1 if any check fails.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import yaml
from PIL import Image

HERE = Path(__file__).resolve().parent
DEFAULT_STYLE = HERE.parent / "style" / "wp_style.yaml"

# Machado, Oliveira & Fernandes (2009), severity 1.0, linear RGB.
CVD = {
    "deuteranopia": np.array([[0.367322, 0.860646, -0.227968],
                              [0.280085, 0.672501, 0.047413],
                              [-0.011820, 0.042940, 0.968881]]),
    "protanopia": np.array([[0.152286, 1.052583, -0.204868],
                            [0.114503, 0.786281, 0.099216],
                            [-0.003882, -0.048116, 1.051998]]),
}


def hx(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def to_lin(a):
    a = a / 255.0
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def to_srgb(a):
    a = np.clip(a, 0, 1)
    return np.round(255 * np.where(a <= 0.0031308, 12.92 * a, 1.055 * a ** (1 / 2.4) - 0.055))


def dist_to_segments(px, a, bs):
    """Distance from each pixel color to the nearest segment a→b for b in bs."""
    best = np.full(len(px), np.inf)
    for b in bs:
        d = b - a
        t = np.clip(((px - a) @ d) / max(d @ d, 1e-9), 0, 1)
        proj = a + t[:, None] * d
        best = np.minimum(best, np.linalg.norm(px - proj, axis=1))
    return best


def interp_stops(stops, n=64):
    c = np.array([hx(s) for s in stops])
    x = np.linspace(0, 1, len(c))
    xi = np.linspace(0, 1, n)
    return np.stack([np.interp(xi, x, c[:, k]) for k in range(3)], axis=1)


def check_one(png: Path, proj: Path, S, cvd_out: Path | None):
    fails, notes = [], []
    img = np.asarray(Image.open(png).convert("RGB")).astype(float)
    h, w = img.shape[:2]
    sc = S["output"]["scale"]
    match = [k for k, (pw, ph) in S["sizes"].items() if (pw * sc, ph * sc) == (w, h)]
    if match:
        notes.append(f"preset {match[0]}")
    else:
        fails.append(f"size {w}x{h} px is not a preset x{sc}")

    bg = hx(S["page"]["background"])
    tol = S["checks"]["background_tolerance"]
    corners = np.array([img[0, 0], img[0, -1], img[-1, 0], img[-1, -1]])
    if np.abs(corners - bg).max() > tol:
        fails.append(f"background is not {S['page']['background']} at the corners")

    # Palette: test unique colors only, weighted by pixel count.
    flat = img.reshape(-1, 3)
    cols, counts = np.unique(flat, axis=0, return_counts=True)
    chroma = cols.max(1) - cols.min(1)
    far_from_bg = np.linalg.norm(cols - bg, axis=1) > 25
    sat = (chroma > 40) & far_from_bg
    if sat.any():
        p = S["palette"]
        ref = [hx(c) for c in p["categorical"] + p["fill_only"] + [p["highlight"], p["context"]]]
        for cm in S["colormaps"].values():
            ref += list(interp_stops(cm))
        d_bg = dist_to_segments(cols[sat], bg, ref)
        d_txt = dist_to_segments(cols[sat], hx(S["page"]["text"]), ref)
        d = np.minimum(d_bg, d_txt)
        bad = d > S["checks"]["palette_tolerance"]
        frac = counts[sat][bad].sum() / max(counts[sat].sum(), 1)
        if frac > S["checks"]["off_palette_max"]:
            worst = cols[sat][bad][np.argsort(-counts[sat][bad])][:3]
            ex = ", ".join("#%02x%02x%02x" % tuple(int(v) for v in c) for c in worst)
            fails.append(f"{frac:.1%} of colored pixels are off-palette (e.g. {ex})")
        else:
            notes.append(f"off-palette {frac:.1%}")

    meta = proj / S["output"]["meta_dir"] / f"{png.stem}.json"
    if not meta.exists():
        fails.append(f"no sidecar {meta.relative_to(proj)}")
    else:
        m = json.loads(meta.read_text(encoding="utf-8"))
        if len((m.get("alt") or "").split()) < 5:
            fails.append("sidecar alt text missing or too short")
        sc = m.get("script")
        if not sc:
            notes.append("WARN no script recorded (REPL?): save the final code in plots/ and re-save with script=")
        elif not Path(sc).exists():
            notes.append(f"WARN script {sc} not found here")
        if m.get("style_version") != S["version"]:
            notes.append(f"made with style v{m.get('style_version')}, current v{S['version']}: regenerate?")

    if cvd_out:
        cvd_out.mkdir(parents=True, exist_ok=True)
        lin = to_lin(img)
        panels = [img]
        for M in CVD.values():
            panels.append(to_srgb(lin @ M.T))
        gray = img @ np.array([0.2126, 0.7152, 0.0722])
        panels.append(np.repeat(gray[..., None], 3, axis=2))
        strip = np.concatenate(panels, axis=1).astype(np.uint8)
        im = Image.fromarray(strip)
        im.thumbnail((2400, 2400))
        im.save(cvd_out / f"{png.stem}.cvd.png")
    return fails, notes


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("project")
    ap.add_argument("names", nargs="*")
    ap.add_argument("--style", default=str(DEFAULT_STYLE))
    ap.add_argument("--cvd-out")
    a = ap.parse_args()
    S = yaml.safe_load(Path(a.style).read_text(encoding="utf-8"))
    proj = Path(a.project).resolve()
    imgdir = proj / S["output"]["out_dir"]
    pngs = ([imgdir / f"{n}.png" for n in a.names] if a.names
            else sorted(p for p in imgdir.glob("*.png") if (proj / S["output"]["meta_dir"] / f"{p.stem}.json").exists()))
    if not pngs:
        print(f"no plots found in {imgdir} (only PNGs with a sidecar are checked)")
        sys.exit(2)
    nfail = 0
    for png in pngs:
        if not png.exists():
            print(f"FAIL {png.name}: file not found")
            nfail += 1
            continue
        fails, notes = check_one(png, proj, S, Path(a.cvd_out) if a.cvd_out else None)
        status = "FAIL" if fails else "ok  "
        nfail += bool(fails)
        print(f"{status} {png.name}: " + "; ".join(fails + notes))
    print(f"\n{len(pngs) - nfail}/{len(pngs)} plots pass")
    sys.exit(1 if nfail else 0)


if __name__ == "__main__":
    main()
