#!/usr/bin/env python3
"""Gez app icon (owner's pick E, 3 Dec 2026): a red wax seal pressed with a
Cinzel "G", two blue silk ribbons, on parchment.

Drawn entirely in code (no outside art): the wax and the ribbons are height
fields lit like a painting (soft light from the top left, glossy wax).

Writes, under godot/assets/icon/:
  gez_icon.png   1024 x 1024 (project and macOS icon)
  gez_icon.ico   16..256 px (Windows)
Run:  python3 tools/uiart/app_icon.py
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CINZEL = os.path.join(ROOT, "godot/assets/fonts/Cinzel.ttf")
OUT = os.path.join(ROOT, "godot/assets/icon")

SS = 2            # supersampling
N = 1024 * SS
rng = np.random.default_rng(1453)


def fbm(size, octaves, base, seed):
    r = np.random.default_rng(seed)
    out = np.zeros((size, size))
    amp, total = 1.0, 0.0
    cell = base
    for _ in range(octaves):
        g = max(2, size // cell)
        small = r.random((g, g))
        layer = np.asarray(Image.fromarray((small * 255).astype("uint8")).resize((size, size), Image.BICUBIC), float) / 255
        out += amp * layer
        total += amp
        amp *= 0.5
        cell = max(2, cell // 2)
    return out / total


def mask_from(draw_fn):
    im = Image.new("L", (N, N), 0)
    draw_fn(ImageDraw.Draw(im))
    return np.asarray(im, float) / 255


def shade(height, strength, light=(-0.55, -0.65, 0.52)):
    gy, gx = np.gradient(height * strength)
    nx, ny, nz = -gx, -gy, np.ones_like(gx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    l = np.array(light, float)
    l /= np.linalg.norm(l)
    diff = np.clip(nx * l[0] + ny * l[1] + nz * l[2], 0, 1)
    h = l + np.array([0, 0, 1.0])
    h /= np.linalg.norm(h)
    spec = np.clip(nx * h[0] + ny * h[1] + nz * h[2], 0, 1)
    return diff, spec


def parchment():
    n = 0.55 * fbm(N, 6, 256, 3) + 0.45 * fbm(N, 3, 32, 4)
    c1 = np.array([236, 214, 168.0])
    c2 = np.array([196, 160, 104.0])
    col = c1 * (1 - n[..., None]) + c2 * n[..., None]
    fibres = fbm(N, 2, 4, 5)
    col *= (0.96 + 0.06 * fibres)[..., None]
    yy, xx = np.mgrid[0:N, 0:N]
    d = np.hypot(xx - N / 2, yy - N / 2) / (N / 2)
    col *= (1.0 - 0.38 * np.clip(d - 0.35, 0, 1) ** 1.4)[..., None]   # aged, darker edges
    # a couple of faint stains
    for cx, cy, r in [(0.22, 0.78, 0.16), (0.80, 0.20, 0.12)]:
        s = np.exp(-(((xx / N - cx) ** 2 + (yy / N - cy) ** 2) / (2 * r * r)))
        col *= (1 - 0.10 * s)[..., None]
    return col


def ribbons():
    """Two blue silk ribbon tails hanging from under the seal."""
    c = N / 2
    k = SS
    tails = [
        [(c - 150 * k, c + 120 * k), (c - 40 * k, c + 120 * k), (c - 95 * k, c + 445 * k), (c - 150 * k, c + 392 * k), (c - 212 * k, c + 440 * k)],
        [(c + 40 * k, c + 120 * k), (c + 150 * k, c + 120 * k), (c + 212 * k, c + 440 * k), (c + 150 * k, c + 392 * k), (c + 95 * k, c + 445 * k)],
    ]
    m = mask_from(lambda d: [d.polygon(t, fill=255) for t in tails])
    yy, xx = np.mgrid[0:N, 0:N]
    # folds run along the ribbon: ripples across its width
    folds = 0.5 + 0.5 * np.sin((xx * 0.9 + yy * 0.25) / (9.0 * k)) * np.sin(yy / (60.0 * k))
    h = ndimage.gaussian_filter(m, 3 * k) * (0.6 + 0.4 * folds)
    diff, spec = shade(h, 40.0)
    base = np.array([28, 52, 118.0])
    col = base * (0.35 + 0.9 * diff)[..., None] + (spec ** 40 * 170)[..., None] * np.array([0.8, 0.85, 1.0])
    return m, col


def seal():
    c = N / 2
    cy = c - 40 * SS
    k = SS
    # irregular wax outline
    pts = []
    r0 = np.random.default_rng(7)
    lumps = r0.normal(0, 1, 9)
    for i in range(240):
        a = i / 240 * 2 * math.pi
        r = 345 + 16 * sum(lumps[j] * math.sin((j + 3) * a + j) for j in range(9)) / 3 + r0.normal(0, 2.5)
        pts.append((c + math.cos(a) * r * k, cy + math.sin(a) * r * k))
    blob = mask_from(lambda d: d.polygon(pts, fill=255))
    blob = ndimage.gaussian_filter(blob, 2.5 * k) > 0.5
    dist = ndimage.distance_transform_edt(blob)
    dome = np.clip(dist / (70 * k), 0, 1)
    dome = np.sin(dome * math.pi / 2) ** 0.8                     # rounded edge, flat top
    yy, xx = np.mgrid[0:N, 0:N]
    rr = np.hypot(xx - c, yy - cy) / k
    h = dome * 1.0
    # the stamp pressed in: recessed disc with a raised beaded rim
    press = np.clip((262 - rr) / 6, 0, 1)
    h -= 0.30 * press
    rim = np.exp(-((rr - 270) ** 2) / (2 * 7.0 ** 2))
    h += 0.16 * rim
    inner_ring = np.exp(-((rr - 236) ** 2) / (2 * 3.0 ** 2))
    h += 0.07 * inner_ring
    beads = (np.cos(np.arctan2(yy - cy, xx - c) * 72) > 0.55) * np.exp(-((rr - 250) ** 2) / (2 * 4.0 ** 2))
    h += 0.07 * beads
    # the G, raised from the floor of the stamp
    gim = Image.new("L", (N, N), 0)
    f = ImageFont.truetype(CINZEL, 300 * k)
    ImageDraw.Draw(gim).text((c, cy + 12 * k), "G", font=f, anchor="mm", fill=255)
    g = ndimage.gaussian_filter(np.asarray(gim, float) / 255, 2.2 * k)
    h += 0.42 * g * press
    # wax surface: slight lumps and pores
    h += 0.035 * (fbm(N, 4, 128, 11) - 0.5) * blob
    h = ndimage.gaussian_filter(h, 1.0 * k)
    diff, spec = shade(h, 60.0 * k)
    # wax colour: deep red, darker in the recess (occlusion), warmer on top
    occl = 1.0 - 0.22 * press + 0.10 * rim + 0.18 * g * press
    wax = np.array([150, 20, 22.0])
    deep = np.array([70, 6, 10.0])
    t = np.clip(0.25 + 0.85 * diff, 0, 1.3)
    col = deep * (1 - np.clip(t, 0, 1))[..., None] + wax * t[..., None]
    col *= occl[..., None]
    col += (spec ** 60 * 230)[..., None] * np.array([1.0, 0.85, 0.80])   # glossy highlights
    col += (spec ** 8 * 25)[..., None] * np.array([1.0, 0.5, 0.4])
    return blob.astype(float), col, cy


def drop_shadow(m, dx, dy, blur, strength):
    s = ndimage.shift(m, (dy, dx), order=1)
    s = ndimage.gaussian_filter(s, blur)
    return 1 - strength * s


def build():
    col = parchment()
    rm, rcol = ribbons()
    sm, scol, _ = seal()
    col *= drop_shadow(rm, 10 * SS, 14 * SS, 10 * SS, 0.45)[..., None]
    col = col * (1 - rm[..., None]) + rcol * rm[..., None]
    col *= drop_shadow(sm, 14 * SS, 22 * SS, 18 * SS, 0.55)[..., None]
    a = ndimage.gaussian_filter(sm, 0.8 * SS)
    col = col * (1 - a[..., None]) + scol * a[..., None]
    img = Image.fromarray(np.clip(col, 0, 255).astype("uint8"), "RGB")

    # rounded-square tile with a thin gilt edge
    margin, radius = 56 * SS, 210 * SS
    tile = Image.new("L", (N, N), 0)
    ImageDraw.Draw(tile).rounded_rectangle([margin, margin, N - margin, N - margin], radius, fill=255)
    edge = Image.new("L", (N, N), 0)
    ImageDraw.Draw(edge).rounded_rectangle([margin, margin, N - margin, N - margin], radius, outline=255, width=12 * SS)
    yy = np.linspace(0, 1, N)[:, None] * np.ones((1, N))
    t = 0.5 + 0.5 * np.sin(yy * math.pi * 2.0 + 0.8)
    gold = np.array([128, 88, 28.0]) * (1 - t[..., None]) + np.array([248, 218, 136.0]) * t[..., None]
    img.paste(Image.fromarray(gold.astype("uint8")), (0, 0), edge)
    out = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    out.paste(img, (0, 0), tile.filter(ImageFilter.GaussianBlur(0.8 * SS)))
    return out.resize((1024, 1024), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    icon = build()
    icon.save(os.path.join(OUT, "gez_icon.png"))
    icon.save(os.path.join(OUT, "gez_icon.ico"), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("wrote", OUT)


if __name__ == "__main__":
    main()
