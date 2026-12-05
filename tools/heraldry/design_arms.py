#!/usr/bin/env python3
"""Design arms for countries with no historical flag or coat of arms on
Wikimedia Commons (owner, 5 Dec 2026: "historical where found, our own
design otherwise").

Each design comes from the country's own map colour and faith, in the
manner of its region:
  - Muslim realms: a banner with crescents, stars or a sword (Zulfiqar for Shia)
  - Christian realms: a heater shield with a cross
  - Hindu realms: a swallow-tailed pennant with a sun, a lotus or a parasol
  - Buddhist realms: a pennant or banner with a wheel or a lotus
  - Japanese houses (Shinto): a round crest (mon) on a white field
  - Chinese (Confucian, Mahayana): a red-bordered banner with a round emblem
  - Steppe, Siberian, African and highland peoples: banners with geometric
    marks (tamga-like signs, chevrons, spears, suns)
The tag picks the variant, so neighbours with the same faith still differ.

Usage: python3 tools/heraldry/design_arms.py [TAG ...]
Without tags it designs every country that has neither a choice in
choices.txt nor a file in designed/. Writes data/heraldry/designed/<TAG>.svg;
the Heraldry CI job turns them into PNGs.
"""
import hashlib
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data/heraldry/designed"

GOLD = "#d9a93b"
SILVER = "#efe8d6"
INK = "#2a2018"


def countries():
    rows = {}
    for line in (ROOT / "data/map/countries.txt").read_text().splitlines():
        if "|" not in line or line.startswith("#"):
            continue
        f = [x.strip() for x in line.split("|")]
        rows[f[0]] = {"name": f[1], "rgb": tuple(int(v) for v in f[2].split()), "faith": f[4] if len(f) > 4 else ""}
    return rows


def missing(rows):
    chosen = set()
    for line in (ROOT / "data/heraldry/choices.txt").read_text().splitlines():
        if "|" in line and not line.startswith("#"):
            chosen.add(line.split("|")[0].strip())
    designed = {p.stem for p in OUT.glob("*.svg")}
    return [t for t in rows if t not in chosen and t not in designed]


def pick(tag, n, salt=""):
    h = hashlib.sha256((tag + salt).encode()).digest()
    return h[0] % n


def hexc(rgb):
    return "#%02x%02x%02x" % rgb


def deepen(rgb, f=0.8):
    """A heraldic version of the map colour: a little darker and richer."""
    r, g, b = (v / 255 for v in rgb)
    mx, mn = max(r, g, b), min(r, g, b)
    # push saturation up
    r, g, b = [(v - mn) * 1.25 + mn if mx > mn else v for v in (r, g, b)]
    return tuple(max(0, min(255, int(v * 255 * f))) for v in (r, g, b))


def metal_for(rgb):
    lum = 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]
    return SILVER if lum < 120 else INK


# ---------------------------------------------------------------- shapes
SHAPES = {
    "banner": "M0,0 H140 V100 H0 Z",
    "swallow": "M0,0 H140 L110,50 L140,100 H0 Z",
    "pennant": "M0,0 L140,50 L0,100 Z",
    "shield": "M0,0 H140 V48 Q140,92 70,104 Q0,92 0,48 Z",
    "square": "M20,0 H120 V100 H20 Z",
}


def svg(shape, body, view="-2 -2 144 108"):
    d = SHAPES[shape]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}" width="288" height="216">\n'
            f'<defs><clipPath id="c"><path d="{d}"/></clipPath></defs>\n'
            f'<g clip-path="url(#c)">{body}</g>\n'
            f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="2.5"/>\n</svg>\n')


# ---------------------------------------------------------------- charges
def crescent(cx, cy, r, col, field, turn=0):
    return (f'<g transform="rotate({turn} {cx} {cy})"><circle cx="{cx}" cy="{cy}" r="{r}" fill="{col}"/>'
            f'<circle cx="{cx + r * 0.38:.1f}" cy="{cy}" r="{r * 0.82:.1f}" fill="{field}"/></g>')


def star(cx, cy, r, col, points=5, inner=0.42):
    pts = []
    for i in range(points * 2):
        a = math.pi / points * i - math.pi / 2
        rr = r if i % 2 == 0 else r * inner
        pts.append(f"{cx + rr * math.cos(a):.1f},{cy + rr * math.sin(a):.1f}")
    return f'<polygon points="{" ".join(pts)}" fill="{col}"/>'


def sun(cx, cy, r, col, rays=12):
    out = [f'<circle cx="{cx}" cy="{cy}" r="{r * 0.55:.1f}" fill="{col}"/>']
    for i in range(rays):
        a = 2 * math.pi * i / rays
        x1, y1 = cx + r * 0.68 * math.cos(a), cy + r * 0.68 * math.sin(a)
        x2, y2 = cx + r * math.cos(a), cy + r * math.sin(a)
        out.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{col}" stroke-width="{r * 0.12:.1f}" stroke-linecap="round"/>')
    return "".join(out)


def lotus(cx, cy, r, col):
    out = []
    for a in (-60, -30, 0, 30, 60):
        out.append(f'<ellipse cx="{cx}" cy="{cy - r * 0.45:.1f}" rx="{r * 0.2:.1f}" ry="{r * 0.55:.1f}" fill="{col}" transform="rotate({a} {cx} {cy + r * 0.1:.1f})"/>')
    out.append(f'<rect x="{cx - r * 0.6:.1f}" y="{cy + r * 0.12:.1f}" width="{r * 1.2:.1f}" height="{r * 0.16:.1f}" rx="2" fill="{col}"/>')
    return "".join(out)


def wheel(cx, cy, r, col, spokes=8):
    out = [f'<circle cx="{cx}" cy="{cy}" r="{r:.1f}" fill="none" stroke="{col}" stroke-width="{r * 0.16:.1f}"/>',
           f'<circle cx="{cx}" cy="{cy}" r="{r * 0.2:.1f}" fill="{col}"/>']
    for i in range(spokes):
        a = 2 * math.pi * i / spokes
        out.append(f'<line x1="{cx}" y1="{cy}" x2="{cx + r * math.cos(a):.1f}" y2="{cy + r * math.sin(a):.1f}" stroke="{col}" stroke-width="{r * 0.1:.1f}"/>')
    return "".join(out)


def parasol(cx, cy, r, col):
    return (f'<path d="M{cx - r},{cy - r * 0.1} Q{cx},{cy - r * 1.1} {cx + r},{cy - r * 0.1} Z" fill="{col}"/>'
            f'<rect x="{cx - r * 0.05:.1f}" y="{cy - r * 0.1:.1f}" width="{r * 0.1:.1f}" height="{r * 1.1:.1f}" fill="{col}"/>')


def sword(cx, cy, r, col, forked=False):
    blade = (f'<path d="M{cx - r * 0.07:.1f},{cy - r} H{cx + r * 0.07:.1f} V{cy + r * 0.45:.1f} H{cx - r * 0.07:.1f} Z" fill="{col}"/>')
    if forked:  # Zulfiqar: the split tip
        blade = (f'<path d="M{cx - r * 0.14:.1f},{cy - r} L{cx - r * 0.03:.1f},{cy - r * 0.7:.1f} L{cx + r * 0.03:.1f},{cy - r * 0.7:.1f} '
                 f'L{cx + r * 0.14:.1f},{cy - r} L{cx + r * 0.1:.1f},{cy + r * 0.45:.1f} H{cx - r * 0.1:.1f} Z" fill="{col}"/>')
    guard = f'<rect x="{cx - r * 0.35:.1f}" y="{cy + r * 0.45:.1f}" width="{r * 0.7:.1f}" height="{r * 0.1:.1f}" fill="{col}"/>'
    hilt = f'<rect x="{cx - r * 0.06:.1f}" y="{cy + r * 0.55:.1f}" width="{r * 0.12:.1f}" height="{r * 0.35:.1f}" fill="{col}"/>'
    return blade + guard + hilt


def cross(cx, cy, r, col, kind):
    w = r * 0.32
    if kind == 0:  # plain
        return f'<rect x="{cx - w / 2:.1f}" y="{cy - r:.1f}" width="{w:.1f}" height="{2 * r:.1f}" fill="{col}"/><rect x="{cx - r:.1f}" y="{cy - w / 2:.1f}" width="{2 * r:.1f}" height="{w:.1f}" fill="{col}"/>'
    if kind == 1:  # patriarchal (Orthodox)
        return (f'<rect x="{cx - w / 2:.1f}" y="{cy - r:.1f}" width="{w:.1f}" height="{2 * r:.1f}" fill="{col}"/>'
                f'<rect x="{cx - r * 0.55:.1f}" y="{cy - r * 0.55:.1f}" width="{r * 1.1:.1f}" height="{w * 0.8:.1f}" fill="{col}"/>'
                f'<rect x="{cx - r * 0.85:.1f}" y="{cy - r * 0.05:.1f}" width="{r * 1.7:.1f}" height="{w * 0.8:.1f}" fill="{col}"/>')
    # cross pattée
    return (f'<path d="M{cx - w / 2:.1f},{cy - w / 2:.1f} L{cx - r * 0.5:.1f},{cy - r} H{cx + r * 0.5:.1f} L{cx + w / 2:.1f},{cy - w / 2:.1f} '
            f'L{cx + r},{cy - r * 0.5:.1f} V{cy + r * 0.5:.1f} L{cx + w / 2:.1f},{cy + w / 2:.1f} L{cx + r * 0.5:.1f},{cy + r} '
            f'H{cx - r * 0.5:.1f} L{cx - w / 2:.1f},{cy + w / 2:.1f} L{cx - r},{cy + r * 0.5:.1f} V{cy - r * 0.5:.1f} Z" fill="{col}"/>')


def tamga(cx, cy, r, col, kind):
    s = f'stroke="{col}" stroke-width="{r * 0.18:.1f}" fill="none" stroke-linecap="round"'
    shapes = [
        f'<path d="M{cx - r * 0.6},{cy - r * 0.6} V{cy} Q{cx - r * 0.6},{cy + r * 0.5} {cx},{cy + r * 0.5} Q{cx + r * 0.6},{cy + r * 0.5} {cx + r * 0.6},{cy} V{cy - r * 0.6} M{cx},{cy + r * 0.5} V{cy - r * 0.2}" {s}/><circle cx="{cx}" cy="{cy - r * 0.62:.1f}" r="{r * 0.13:.1f}" fill="{col}"/>',
        f'<path d="M{cx},{cy - r * 0.8} V{cy + r * 0.8} M{cx - r * 0.6},{cy - r * 0.3} Q{cx},{cy + r * 0.3} {cx + r * 0.6},{cy - r * 0.3}" {s}/>',
        f'<circle cx="{cx}" cy="{cy}" r="{r * 0.55:.1f}" {s}/><path d="M{cx},{cy + r * 0.55} V{cy + r * 0.95}" {s}/>',
        f'<path d="M{cx - r * 0.6},{cy - r * 0.6} L{cx + r * 0.6},{cy + r * 0.6} M{cx + r * 0.6},{cy - r * 0.6} L{cx - r * 0.6},{cy + r * 0.6} M{cx},{cy - r * 0.8} V{cy + r * 0.8}" {s}/>',
        f'<path d="M{cx - r * 0.7},{cy} Q{cx - r * 0.35},{cy - r * 0.6} {cx},{cy} T{cx + r * 0.7},{cy} M{cx},{cy - r * 0.8} V{cy + r * 0.8}" {s}/>',
    ]
    return shapes[kind % len(shapes)]


def spear(cx, cy, r, col):
    return (f'<path d="M{cx},{cy - r} L{cx + r * 0.18:.1f},{cy - r * 0.55:.1f} L{cx},{cy - r * 0.35:.1f} L{cx - r * 0.18:.1f},{cy - r * 0.55:.1f} Z" fill="{col}"/>'
            f'<rect x="{cx - r * 0.04:.1f}" y="{cy - r * 0.4:.1f}" width="{r * 0.08:.1f}" height="{r * 1.4:.1f}" fill="{col}"/>')


def chevrons(col, field_w=140):
    return "".join(f'<path d="M0,{70 + 18 * i} L{field_w / 2},{40 + 18 * i} L{field_w},{70 + 18 * i}" stroke="{col}" stroke-width="7" fill="none"/>' for i in range(2))


def mon(cx, cy, r, col, kind):
    """Simple round Japanese crests."""
    ring = f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{col}" stroke-width="{r * 0.14:.1f}"/>'
    inner = [
        f'<rect x="{cx - r * 0.6:.1f}" y="{cy - r * 0.42:.1f}" width="{r * 1.2:.1f}" height="{r * 0.2:.1f}" fill="{col}"/><rect x="{cx - r * 0.6:.1f}" y="{cy + r * 0.2:.1f}" width="{r * 1.2:.1f}" height="{r * 0.2:.1f}" fill="{col}"/>',  # two bars
        "".join(f'<circle cx="{cx + r * 0.45 * math.cos(a):.1f}" cy="{cy + r * 0.45 * math.sin(a):.1f}" r="{r * 0.22:.1f}" fill="{col}"/>' for a in [i * 2 * math.pi / 3 - math.pi / 2 for i in range(3)]),  # three circles
        f'<rect x="{cx - r * 0.42:.1f}" y="{cy - r * 0.42:.1f}" width="{r * 0.84:.1f}" height="{r * 0.84:.1f}" fill="{col}" transform="rotate(45 {cx} {cy})"/>',  # diamond
        "".join(f'<ellipse cx="{cx}" cy="{cy - r * 0.38:.1f}" rx="{r * 0.18:.1f}" ry="{r * 0.4:.1f}" fill="{col}" transform="rotate({a} {cx} {cy})"/>' for a in range(0, 360, 72)),  # flower
        f'<path d="M{cx - r * 0.55},{cy + r * 0.4} L{cx},{cy - r * 0.55} L{cx + r * 0.55},{cy + r * 0.4} Z" fill="{col}"/>',  # mountain
        f'<circle cx="{cx}" cy="{cy}" r="{r * 0.35:.1f}" fill="{col}"/>' + "".join(f'<rect x="{cx - r * 0.06:.1f}" y="{cy - r * 0.78:.1f}" width="{r * 0.12:.1f}" height="{r * 0.25:.1f}" fill="{col}" transform="rotate({a} {cx} {cy})"/>' for a in range(0, 360, 45)),  # sun mon
    ]
    return ring + inner[kind % len(inner)]


# ---------------------------------------------------------------- designs
def design(tag, info):
    faith = info["faith"]
    base = deepen(info["rgb"])
    field = hexc(base)
    metal = metal_for(base)
    v = pick(tag, 6)
    if faith in ("sunni", "twelver", "zaydi", "ibadi", "shia"):
        shape = "banner" if v % 2 == 0 else "swallow"
        body = f'<rect width="140" height="104" fill="{field}"/>'
        if v in (2, 3):
            body += f'<rect y="0" width="140" height="14" fill="{metal}"/><rect y="86" width="140" height="18" fill="{metal}"/>'
        if faith in ("twelver", "zaydi", "shia") and v % 3 == 0:
            body += sword(58, 50, 36, metal, forked=True)
        elif v in (0, 3):
            body += crescent(54, 50, 26, metal, field, turn=-20)
        elif v in (1, 4):
            body += crescent(48, 50, 24, metal, field, turn=-20) + star(78, 50, 10, metal)
        else:
            body += "".join(crescent(30 + 30 * i, 50, 12, metal, field, turn=-20) for i in range(3))
        return svg(shape, body)
    if faith in ("catholic", "orthodox", "coptic", "nestorian", "oriental"):
        body = f'<rect width="140" height="108" fill="{field}"/>' + cross(70, 48, 34, metal, 1 if faith == "orthodox" else v % 3 if v % 3 != 1 else 0)
        return svg("shield", body)
    if faith in ("hindu", "jain"):
        shape = "swallow" if v % 2 == 0 else "pennant"
        cx = 52 if shape == "swallow" else 42
        body = f'<rect width="140" height="104" fill="{field}"/>'
        if v in (1, 4):
            body += f'<rect y="0" width="140" height="10" fill="{GOLD}"/><rect y="90" width="140" height="14" fill="{GOLD}"/>'
        charge = [sun, lotus, parasol][v % 3]
        body += charge(cx, 52, 26 if shape == "swallow" else 22, metal if charge is not sun else GOLD)
        return svg(shape, body)
    if faith in ("theravada", "mahayana", "tibetan", "vajrayana"):
        shape = "swallow" if faith == "theravada" else "banner"
        body = f'<rect width="140" height="104" fill="{field}"/>'
        if faith == "tibetan":
            body += f'<rect y="0" width="140" height="16" fill="{GOLD}"/>'
        body += (wheel if v % 2 == 0 else lotus)(56 if shape == "swallow" else 70, 54, 26, GOLD)
        return svg(shape, body)
    if faith == "shinto":
        body = f'<rect width="140" height="104" fill="{SILVER}"/>' + mon(70, 50, 34, field if sum(base) < 600 else INK, v)
        return svg("banner", body)
    if faith in ("confucian", "daoist"):
        body = (f'<rect width="140" height="104" fill="{field}"/><rect x="6" y="6" width="128" height="92" fill="none" stroke="{GOLD}" stroke-width="5"/>'
                + (sun(70, 52, 30, GOLD, 16) if v % 2 == 0 else wheel(70, 52, 28, GOLD, 12)))
        return svg("banner", body)
    if faith in ("tengri", "siberian", "shamanist"):
        body = f'<rect width="140" height="104" fill="{field}"/>' + tamga(60, 52, 32, metal, v)
        if faith == "tengri":
            body += f'<rect x="0" y="0" width="12" height="104" fill="{GOLD}"/>'
        return svg("swallow" if v % 2 else "banner", body)
    if faith in ("bantu", "west_african", "east_african", "folk", "highland", "austronesian", "animist"):
        body = f'<rect width="140" height="104" fill="{field}"/>'
        if v in (0, 1):
            body += chevrons(metal)
            body += spear(70, 40, 26, metal) if v == 0 else sun(70, 30, 14, GOLD, 10)
        elif v in (2, 3):
            body += f'<rect x="0" y="34" width="140" height="36" fill="{metal}"/>' + tamga(70, 52, 16, field, v)
        else:
            body += spear(50, 52, 40, metal) + spear(90, 52, 40, metal)
        return svg("banner" if v % 2 == 0 else "swallow", body)
    # anything else: a plain field with a gold star
    return svg("shield", f'<rect width="140" height="108" fill="{field}"/>' + star(70, 48, 30, GOLD))


def main():
    rows = countries()
    tags = sys.argv[1:] or missing(rows)
    OUT.mkdir(parents=True, exist_ok=True)
    for t in tags:
        (OUT / f"{t}.svg").write_text(design(t, rows[t]))
    print(f"designed {len(tags)}: {' '.join(tags)}")


if __name__ == "__main__":
    main()
