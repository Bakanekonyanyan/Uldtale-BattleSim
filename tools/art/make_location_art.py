#!/usr/bin/env python3
"""Generated wall, ground and backdrop art for each exploration location.

    python3 tools/art/make_location_art.py      # write the SVGs
    node tools/art/render_svgs.js                # SVG -> PNG

Per location (art/inspiration/exploration/<location>/ -> assets/Images/explore/<location>/):
  wall.png      1024 x 600   a wall face; tiles LEFT-RIGHT (side walls repeat it per tile)
  ground.png     512 x 512   one floor tile seen from above; tiles TOP-BOTTOM
                             (bottom edge = nearest to you)
  backdrop.png  1640 x 470   what is above the walls (sky, canopy, cave roof);
                             fills the top half of the view
The first-person view (scenes/explore/FirstPersonView.gd) maps them in
perspective. Placeholders to set the mood; replace a PNG with real art of the
same size and the game picks it up.
"""
import math
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "art", "inspiration", "exploration")
INK = "#0e0b08"

WALL = (1024, 600)
GROUND = (512, 512)
BACK = (1640, 470)


def svg(w, h, body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">'
            f'<defs>{defs}</defs>{body}</svg>\n')


def lin(id_, stops, x1=0, y1=0, x2=0, y2=1):
    s = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<linearGradient id="{id_}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{s}</linearGradient>'


def rad(id_, stops):
    s = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<radialGradient id="{id_}">{s}</radialGradient>'


def blur(id_, sd):
    return f'<filter id="{id_}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="{sd}"/></filter>'


def wrap_x(body, w):
    """Draw `body` three times side by side so it tiles left-right."""
    return f'<g>{body}</g><g transform="translate({w},0)">{body}</g><g transform="translate({-w},0)">{body}</g>'


def wrap_y(body, h):
    return f'<g>{body}</g><g transform="translate(0,{h})">{body}</g><g transform="translate(0,{-h})">{body}</g>'


def blob(cx, cy, r, n, rng, fill, op=1.0, stroke=None):
    """A lumpy cluster of circles (foliage, moss, clouds)."""
    out = []
    for i in range(n):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(0, r * 0.7)
        rr = rng.uniform(r * 0.35, r * 0.6)
        st = f' stroke="{stroke}" stroke-width="2"' if stroke else ""
        out.append(f'<circle cx="{cx + math.cos(a) * d:.0f}" cy="{cy + math.sin(a) * d * 0.7:.0f}" r="{rr:.0f}" fill="{fill}" opacity="{op}"{st}/>')
    return "".join(out)


# === GOBLIN FOREST: thicket ==================================================

def forest_wall():
    rng = random.Random(101)
    w, h = WALL
    defs = lin("bg", [(0, "#16301c", 1), (0.6, "#10261a", 1), (1, "#0a160e", 1)]) + \
        lin("bark", [(0, "#3e3220", 1), (0.5, "#5a4a32", 1), (1, "#2a2014", 1)], 0, 0, 1, 0) + \
        lin("bark_far", [(0, "#1e2a1c", 1), (1, "#16201a", 1)], 0, 0, 1, 0) + blur("b3", 3) + blur("b8", 8)
    body = []
    # far trunks, soft
    for i in range(14):
        x = rng.uniform(0, w)
        tw = rng.uniform(14, 30)
        body.append(f'<rect x="{x:.0f}" y="0" width="{tw:.0f}" height="{h}" fill="url(#bark_far)" filter="url(#b3)"/>')
    # dark foliage mass
    for i in range(26):
        body.append(blob(rng.uniform(0, w), rng.uniform(40, 420), rng.uniform(60, 110), 7, rng, rng.choice(["#1c3a22", "#21442a", "#183420"])))
    # near trunks with bark lines and root flare
    for i in range(6):
        x = (i + rng.uniform(0.1, 0.6)) * w / 6
        tw = rng.uniform(50, 80)
        body.append(f'<path d="M{x - tw * 0.9:.0f} {h} Q{x - tw * 0.55:.0f} {h - 60} {x - tw / 2:.0f} {h - 140} L{x - tw / 2:.0f} 0 L{x + tw / 2:.0f} 0 L{x + tw / 2:.0f} {h - 140} Q{x + tw * 0.55:.0f} {h - 60} {x + tw * 0.9:.0f} {h} Z" fill="url(#bark)" stroke="{INK}" stroke-width="4"/>')
        for k in range(9):
            y0 = rng.uniform(0, h - 120)
            xx = x + rng.uniform(-tw * 0.35, tw * 0.35)
            body.append(f'<path d="M{xx:.0f} {y0:.0f} q{rng.uniform(-6, 6):.0f} {rng.uniform(30, 70):.0f} {rng.uniform(-4, 4):.0f} {rng.uniform(70, 130):.0f}" stroke="#20180e" stroke-width="3" fill="none" opacity="0.7"/>')
        body.append(f'<rect x="{x + tw * 0.18:.0f}" y="0" width="{tw * 0.12:.0f}" height="{h - 150}" fill="#8a7a5a" opacity="0.18"/>')
        # moss patch
        body.append(blob(x - tw * 0.2, rng.uniform(150, 380), 22, 4, rng, "#4a7a3a", 0.8))
    # front leaves hanging from the top
    for i in range(30):
        body.append(blob(rng.uniform(0, w), rng.uniform(-10, 70), rng.uniform(30, 55), 5, rng, rng.choice(["#2e5a30", "#356a36", "#24482a"])))
    # undergrowth: ferns along the bottom
    for i in range(40):
        bx = rng.uniform(0, w)
        for k in range(5):
            a = -math.pi / 2 + (k - 2) * 0.45 + rng.uniform(-0.15, 0.15)
            L = rng.uniform(60, 120)
            body.append(f'<path d="M{bx:.0f} {h} Q{bx + math.cos(a) * L * 0.5:.0f} {h + math.sin(a) * L * 0.8:.0f} {bx + math.cos(a) * L:.0f} {h + math.sin(a) * L:.0f}" stroke="{rng.choice(["#3a7a3a", "#2e6a30", "#4a8a40"])}" stroke-width="{rng.uniform(5, 9):.0f}" fill="none" stroke-linecap="round"/>')
    # bright leaf flecks
    for i in range(80):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h - 60):.0f}" rx="{rng.uniform(3, 7):.0f}" ry="{rng.uniform(2, 4):.0f}" fill="#7ab05a" opacity="{rng.uniform(0.3, 0.7):.2f}" transform="rotate({rng.uniform(0, 180):.0f})"/>')
    shade = f'<rect width="{w}" height="{h}" fill="url(#vshade)"/>'
    defs += lin("vshade", [(0, "#000", 0), (0.75, "#000", 0), (1, "#000", 0.45)])
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="url(#bg)"/>' + wrap_x("".join(body), w) + shade, defs)


def forest_ground():
    rng = random.Random(102)
    w, h = GROUND
    defs = lin("dirt", [(0, "#4a3a26", 1), (0.5, "#56442c", 1), (1, "#4a3a26", 1)], 0, 0, 1, 0) + blur("b2", 2)
    body = []
    # soil mottling
    for i in range(60):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(20, 60):.0f}" ry="{rng.uniform(10, 30):.0f}" fill="{rng.choice(["#3e3020", "#5e4a30", "#463624"])}" opacity="0.6" filter="url(#b2)"/>')
    # worn path in the middle (lighter)
    for i in range(20):
        body.append(f'<ellipse cx="{w / 2 + rng.uniform(-80, 80):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(40, 90):.0f}" ry="{rng.uniform(20, 40):.0f}" fill="#6a563a" opacity="0.35" filter="url(#b2)"/>')
    # leaves
    for i in range(90):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        col = rng.choice(["#8a5a24", "#a06a28", "#6a7a30", "#7a4a1e", "#b08a3a"])
        body.append(f'<path d="M{x:.0f} {y:.0f} q6 -7 14 0 q-6 7 -14 0 Z" fill="{col}" stroke="#2a1c10" stroke-width="1" transform="rotate({rng.uniform(0, 360):.0f} {x:.0f} {y:.0f}) scale(1)"/>')
    # pebbles and twigs
    for i in range(30):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(4, 9):.0f}" ry="{rng.uniform(3, 6):.0f}" fill="#7a7468" stroke="#2a241c" stroke-width="1.5"/>')
    for i in range(14):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        body.append(f'<line x1="{x:.0f}" y1="{y:.0f}" x2="{x + rng.uniform(-40, 40):.0f}" y2="{y + rng.uniform(-12, 12):.0f}" stroke="#3a2a18" stroke-width="3" stroke-linecap="round"/>')
    # grass along both edges (where the floor meets the thicket)
    for side in (0, 1):
        for i in range(70):
            x = rng.uniform(0, 70) if side == 0 else rng.uniform(w - 70, w)
            y = rng.uniform(0, h)
            body.append(f'<path d="M{x:.0f} {y:.0f} l{rng.uniform(-8, 8):.0f} {-rng.uniform(10, 24):.0f}" stroke="{rng.choice(["#3a6a2a", "#4a7a34", "#2e5a24"])}" stroke-width="3" stroke-linecap="round"/>')
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="url(#dirt)"/>' + wrap_y("".join(body), h), defs)


def forest_backdrop():
    rng = random.Random(103)
    w, h = BACK
    defs = lin("sky", [(0, "#0e1a1c", 1), (0.7, "#1e3436", 1), (1, "#2c4644", 1)]) + blur("b6", 6) + blur("b20", 20) + \
        lin("ray", [(0, "#f0f0c0", 0.22), (1, "#f0f0c0", 0)])
    body = [f'<rect width="{w}" height="{h}" fill="url(#sky)"/>']
    # glimpses of light through the canopy
    for i in range(10):
        body.append(f'<circle cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(60, 220):.0f}" r="{rng.uniform(20, 50):.0f}" fill="#8ab8a0" opacity="0.25" filter="url(#b20)"/>')
    # light shafts
    for i in range(7):
        x = rng.uniform(0, w)
        body.append(f'<path d="M{x:.0f} 0 L{x + 60:.0f} 0 L{x + 260:.0f} {h} L{x + 140:.0f} {h} Z" fill="url(#ray)" filter="url(#b6)"/>')
    # distant trunks fading into the haze at the bottom
    for i in range(30):
        x = rng.uniform(0, w)
        body.append(f'<rect x="{x:.0f}" y="{rng.uniform(140, 260):.0f}" width="{rng.uniform(8, 20):.0f}" height="{h}" fill="#162622" opacity="0.8" filter="url(#b6)"/>')
    # canopy hanging from the top
    canopy = []
    for i in range(70):
        canopy.append(blob(rng.uniform(0, w), rng.uniform(-30, 120), rng.uniform(50, 110), 6, rng, rng.choice(["#0c1a12", "#10221a", "#142a1e"])))
    for i in range(40):
        canopy.append(blob(rng.uniform(0, w), rng.uniform(0, 90), rng.uniform(20, 40), 4, rng, "#1e3a26", 0.8))
    # hanging vines
    for i in range(24):
        x = rng.uniform(0, w)
        L = rng.uniform(80, 260)
        canopy.append(f'<path d="M{x:.0f} 40 q{rng.uniform(-20, 20):.0f} {L / 2:.0f} {rng.uniform(-10, 10):.0f} {L:.0f}" stroke="#1a3220" stroke-width="4" fill="none"/>')
    body.append(wrap_x("".join(canopy), w))
    return svg(w, h, "".join(body), defs)


# === TROLL CAVES: ice wall ===================================================

def caves_wall():
    rng = random.Random(201)
    w, h = WALL
    defs = lin("bg", [(0, "#2a3442", 1), (1, "#161c26", 1)]) + blur("b4", 4)
    body = []
    # rock blocks
    for i in range(40):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        pts = []
        for k in range(6):
            a = k * math.tau / 6 + rng.uniform(-0.3, 0.3)
            r = rng.uniform(40, 90)
            pts.append(f"{x + math.cos(a) * r:.0f},{y + math.sin(a) * r * 0.8:.0f}")
        body.append(f'<polygon points="{" ".join(pts)}" fill="{rng.choice(["#3a4656", "#455468", "#323c4a"])}" stroke="#141a22" stroke-width="3"/>')
    # ice crystals: tall facets with a bright edge
    for i in range(16):
        x = rng.uniform(0, w)
        top = rng.uniform(40, 300)
        wid = rng.uniform(40, 90)
        body.append(f'<polygon points="{x - wid / 2:.0f},{h} {x - wid * 0.3:.0f},{top + 40:.0f} {x:.0f},{top:.0f} {x + wid * 0.35:.0f},{top + 50:.0f} {x + wid / 2:.0f},{h}" fill="#8fc4e0" opacity="0.55" stroke="#d8f0ff" stroke-width="2"/>')
        body.append(f'<polygon points="{x:.0f},{top:.0f} {x + wid * 0.35:.0f},{top + 50:.0f} {x + wid / 2:.0f},{h} {x:.0f},{h}" fill="#5a8aa8" opacity="0.45"/>')
        body.append(f'<line x1="{x:.0f}" y1="{top:.0f}" x2="{x - wid * 0.05:.0f}" y2="{h}" stroke="#eaf8ff" stroke-width="2" opacity="0.6"/>')
    # frost sparkle
    for i in range(120):
        body.append(f'<circle cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" r="{rng.uniform(1, 2.5):.1f}" fill="#e8f8ff" opacity="{rng.uniform(0.3, 0.9):.2f}"/>')
    # cracks
    for i in range(14):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        d = f"M{x:.0f} {y:.0f}"
        for k in range(4):
            x += rng.uniform(-30, 30)
            y += rng.uniform(10, 40)
            d += f" L{x:.0f} {y:.0f}"
        body.append(f'<path d="{d}" stroke="#0e141c" stroke-width="2" fill="none"/>')
    defs += lin("frost", [(0, "#d8f0ff", 0), (0.8, "#d8f0ff", 0), (1, "#d8f0ff", 0.35)])
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="url(#bg)"/>' + wrap_x("".join(body), w) + f'<rect width="{w}" height="{h}" fill="url(#frost)"/>', defs)


def caves_ground():
    rng = random.Random(202)
    w, h = GROUND
    defs = blur("b3", 3)
    body = []
    # flagstones in an irregular grid
    rows = 5
    for r in range(rows):
        y = r * h / rows
        x = rng.uniform(-60, 0)
        while x < w:
            sw = rng.uniform(80, 150)
            body.append(f'<rect x="{x + 3:.0f}" y="{y + 3:.0f}" width="{sw - 6:.0f}" height="{h / rows - 6:.0f}" rx="10" fill="{rng.choice(["#3e4654", "#465062", "#384050"])}" stroke="#1a1e26" stroke-width="3"/>')
            x += sw
    # frost and puddles
    for i in range(10):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(30, 70):.0f}" ry="{rng.uniform(12, 26):.0f}" fill="#9ccbe6" opacity="0.35" filter="url(#b3)"/>')
    for i in range(160):
        body.append(f'<circle cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" r="{rng.uniform(0.8, 2):.1f}" fill="#dff4ff" opacity="{rng.uniform(0.3, 0.8):.2f}"/>')
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="#1e232c"/>' + wrap_y("".join(body), h), defs)


def caves_backdrop():
    rng = random.Random(203)
    w, h = BACK
    defs = lin("roof", [(0, "#07090e", 1), (0.7, "#121a26", 1), (1, "#1c2838", 1)]) + blur("b10", 10) + \
        lin("ice", [(0, "#cfeaff", 0.9), (1, "#6a9ac0", 0.6)])
    body = [f'<rect width="{w}" height="{h}" fill="url(#roof)"/>']
    for i in range(8):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(250, 420):.0f}" rx="{rng.uniform(120, 260):.0f}" ry="{rng.uniform(30, 70):.0f}" fill="#4a7aa0" opacity="0.18" filter="url(#b10)"/>')
    roof = []
    for i in range(60):
        x = rng.uniform(0, w)
        roof.append(f'<ellipse cx="{x:.0f}" cy="{rng.uniform(-20, 40):.0f}" rx="{rng.uniform(60, 140):.0f}" ry="{rng.uniform(30, 70):.0f}" fill="{rng.choice(["#0c1016", "#121822"])}"/>')
    for i in range(70):
        x = rng.uniform(0, w)
        L = rng.uniform(30, 180)
        wid = rng.uniform(6, 18)
        roof.append(f'<polygon points="{x - wid:.0f},{rng.uniform(10, 40):.0f} {x + wid:.0f},{rng.uniform(10, 40):.0f} {x:.0f},{40 + L:.0f}" fill="url(#ice)" stroke="#dff4ff" stroke-width="1"/>')
    body.append(wrap_x("".join(roof), w))
    return svg(w, h, "".join(body), defs)


# === ORC PLAINS: rock ridge ==================================================

def plains_wall():
    rng = random.Random(301)
    w, h = WALL
    defs = lin("bg", [(0, "#7a5a34", 1), (1, "#4a3420", 1)])
    body = []
    # strata: wavy bands
    y = 0
    cols = ["#8a6a3e", "#7a5a32", "#9a7a48", "#6a4c2a", "#a2804c", "#7e5e36"]
    i = 0
    while y < h:
        bh = rng.uniform(40, 90)
        c = cols[i % len(cols)]
        amp = rng.uniform(4, 12)
        ph = rng.uniform(0, math.tau)
        top = " ".join(f"{x},{y + amp * math.sin(x / w * math.tau * 2 + ph):.0f}" for x in range(0, w + 1, 32))
        bot = " ".join(f"{x},{y + bh + amp * math.sin(x / w * math.tau * 2 + ph + 0.5):.0f}" for x in range(w, -1, -32))
        body.append(f'<polygon points="{top} {bot}" fill="{c}" stroke="#3a2814" stroke-width="2"/>')
        y += bh
        i += 1
    # vertical cracks and shadowed ledges
    for k in range(18):
        x = rng.uniform(0, w)
        y0 = rng.uniform(0, h * 0.7)
        d = f"M{x:.0f} {y0:.0f}"
        for j in range(5):
            x += rng.uniform(-10, 10)
            y0 += rng.uniform(15, 40)
            d += f" L{x:.0f} {y0:.0f}"
        body.append(f'<path d="{d}" stroke="#2e2010" stroke-width="3" fill="none"/>')
    for k in range(30):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(10, 30):.0f}" ry="{rng.uniform(4, 8):.0f}" fill="#2e2010" opacity="0.35"/>')
    # dry grass at the top lip and the foot
    for k in range(70):
        x = rng.uniform(0, w)
        body.append(f'<path d="M{x:.0f} 14 l{rng.uniform(-8, 8):.0f} {-rng.uniform(14, 30):.0f}" stroke="#b0a050" stroke-width="3" stroke-linecap="round"/>')
        body.append(f'<path d="M{x:.0f} {h} l{rng.uniform(-10, 10):.0f} {-rng.uniform(16, 40):.0f}" stroke="{rng.choice(["#a09040", "#8a7a34", "#b8a85a"])}" stroke-width="3" stroke-linecap="round"/>')
    for k in range(6):
        x = rng.uniform(0, w)
        body.append(f'<ellipse cx="{x:.0f}" cy="{h - 20:.0f}" rx="{rng.uniform(30, 60):.0f}" ry="{rng.uniform(18, 30):.0f}" fill="#8a7a6a" stroke="#2e2010" stroke-width="3"/>')
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="url(#bg)"/>' + wrap_x("".join(body), w), defs)


def plains_ground():
    rng = random.Random(302)
    w, h = GROUND
    defs = blur("b2", 2)
    body = []
    for i in range(50):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(20, 60):.0f}" ry="{rng.uniform(10, 30):.0f}" fill="{rng.choice(["#6e5e36", "#806e40", "#5e4e2c"])}" opacity="0.6" filter="url(#b2)"/>')
    # cracked earth
    for i in range(26):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        d = f"M{x:.0f} {y:.0f}"
        for j in range(3):
            x += rng.uniform(-30, 30)
            y += rng.uniform(-30, 30)
            d += f" L{x:.0f} {y:.0f}"
        body.append(f'<path d="{d}" stroke="#3a2e18" stroke-width="2" fill="none" opacity="0.7"/>')
    for i in range(80):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        body.append(f'<path d="M{x:.0f} {y:.0f} l{rng.uniform(-6, 6):.0f} {-rng.uniform(8, 18):.0f}" stroke="{rng.choice(["#a89848", "#8a7a34", "#c0b060"])}" stroke-width="2.5" stroke-linecap="round"/>')
    for i in range(30):
        body.append(f'<ellipse cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" rx="{rng.uniform(4, 10):.0f}" ry="{rng.uniform(3, 6):.0f}" fill="#9a9080" stroke="#3a3020" stroke-width="1.5"/>')
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="#74643a"/>' + wrap_y("".join(body), h), defs)


def plains_backdrop():
    rng = random.Random(303)
    w, h = BACK
    defs = lin("sky", [(0, "#3a4a66", 1), (0.6, "#7a8aa0", 1), (1, "#d8a870", 1)]) + blur("b6", 6)
    body = [f'<rect width="{w}" height="{h}" fill="url(#sky)"/>']
    clouds = []
    for i in range(18):
        clouds.append(f'<g filter="url(#b6)">' + blob(rng.uniform(0, w), rng.uniform(40, 220), rng.uniform(50, 110), 8, rng, "#e8e0d0", 0.22) + '</g>')
    # distant mesas
    x = 0
    pts = [f"0,{h}"]
    while x < w:
        top = rng.uniform(330, 400)
        wid = rng.uniform(120, 300)
        pts += [f"{x:.0f},{h - 40:.0f}", f"{x + 30:.0f},{top:.0f}", f"{x + wid - 30:.0f},{top:.0f}", f"{x + wid:.0f},{h - 40:.0f}"]
        x += wid + rng.uniform(40, 160)
    pts.append(f"{w},{h}")
    clouds.append(f'<polygon points="{" ".join(pts)}" fill="#6a5a6a" opacity="0.7"/>')
    body.append(wrap_x("".join(clouds), w))
    return svg(w, h, "".join(body), defs)


# === FAIRY CIRCLES: mushroom ring ============================================

def fairy_wall():
    rng = random.Random(401)
    w, h = WALL
    defs = lin("bg", [(0, "#241a3a", 1), (1, "#120c1e", 1)]) + blur("b6", 6) + blur("b14", 14) + \
        lin("stem", [(0, "#cfc0e8", 1), (0.5, "#e8e0f4", 1), (1, "#9a88c0", 1)], 0, 0, 1, 0) + \
        lin("cap", [(0, "#c878e8", 1), (1, "#6a3a9a", 1)])
    body = []
    for i in range(30):
        body.append(blob(rng.uniform(0, w), rng.uniform(300, 600), rng.uniform(50, 90), 6, rng, rng.choice(["#2a2a44", "#2e2244", "#22203a"])))
    for i in range(7):
        x = (i + rng.uniform(0.1, 0.7)) * w / 7
        sw = rng.uniform(40, 70)
        cap_y = rng.uniform(40, 200)
        cw = sw * rng.uniform(2.6, 3.4)
        body.append(f'<circle cx="{x:.0f}" cy="{cap_y:.0f}" r="{cw * 0.8:.0f}" fill="#d090ff" opacity="0.25" filter="url(#b14)"/>')
        body.append(f'<path d="M{x - sw / 2:.0f} {h} C{x - sw / 2:.0f} {h - 200} {x - sw * 0.35:.0f} {cap_y + 80:.0f} {x - sw * 0.3:.0f} {cap_y + 20:.0f} L{x + sw * 0.3:.0f} {cap_y + 20:.0f} C{x + sw * 0.35:.0f} {cap_y + 80:.0f} {x + sw / 2:.0f} {h - 200} {x + sw / 2:.0f} {h} Z" fill="url(#stem)" stroke="{INK}" stroke-width="4"/>')
        body.append(f'<path d="M{x - cw / 2:.0f} {cap_y + 30:.0f} Q{x - cw / 2:.0f} {cap_y - cw * 0.45:.0f} {x:.0f} {cap_y - cw * 0.45:.0f} Q{x + cw / 2:.0f} {cap_y - cw * 0.45:.0f} {x + cw / 2:.0f} {cap_y + 30:.0f} Q{x:.0f} {cap_y + 10:.0f} {x - cw / 2:.0f} {cap_y + 30:.0f} Z" fill="url(#cap)" stroke="{INK}" stroke-width="4"/>')
        for k in range(6):
            body.append(f'<circle cx="{x + rng.uniform(-cw * 0.35, cw * 0.35):.0f}" cy="{cap_y - rng.uniform(0, cw * 0.3):.0f}" r="{rng.uniform(4, 9):.0f}" fill="#f4e0ff" opacity="0.85"/>')
        for k in range(5):
            yy = rng.uniform(cap_y + 60, h - 40)
            body.append(f'<path d="M{x - sw * 0.4:.0f} {yy:.0f} q{sw * 0.4:.0f} 6 {sw * 0.8:.0f} 0" stroke="#8a78b0" stroke-width="2" fill="none" opacity="0.6"/>')
    # small glowing mushrooms and motes
    for i in range(30):
        x = rng.uniform(0, w)
        y = rng.uniform(h - 60, h)
        body.append(f'<rect x="{x - 2:.0f}" y="{y - 14:.0f}" width="4" height="14" fill="#c8b8e0"/>')
        body.append(f'<ellipse cx="{x:.0f}" cy="{y - 14:.0f}" rx="8" ry="5" fill="#7ae0d0"/>')
        body.append(f'<circle cx="{x:.0f}" cy="{y - 14:.0f}" r="14" fill="#7ae0d0" opacity="0.3" filter="url(#b6)"/>')
    for i in range(60):
        body.append(f'<circle cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h):.0f}" r="{rng.uniform(1.5, 3):.1f}" fill="#fff0a0" opacity="{rng.uniform(0.3, 0.9):.2f}"/>')
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="url(#bg)"/>' + wrap_x("".join(body), w), defs)


def fairy_ground():
    rng = random.Random(402)
    w, h = GROUND
    defs = blur("b3", 3) + blur("b6", 6)
    body = []
    for i in range(60):
        body.append(blob(rng.uniform(0, w), rng.uniform(0, h), rng.uniform(20, 45), 4, rng, rng.choice(["#2a3a26", "#324830", "#26341f"]), 0.9))
    for i in range(40):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        for k in range(3):
            a = k * math.tau / 3 + rng.uniform(0, 1)
            body.append(f'<circle cx="{x + math.cos(a) * 6:.0f}" cy="{y + math.sin(a) * 6:.0f}" r="5" fill="#4a7a40" stroke="#1a2a16" stroke-width="1"/>')
    for i in range(20):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        body.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="12" fill="#7ae0d0" opacity="0.25" filter="url(#b6)"/>')
        body.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="3" fill="#bff8ee"/>')
    for i in range(10):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        body.append(f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="7" ry="5" fill="#c878e8" stroke="#2a1a3a" stroke-width="1.5"/>')
    return svg(w, h, f'<rect width="{w}" height="{h}" fill="#1e2a1c"/>' + wrap_y("".join(body), h), defs)


def fairy_backdrop():
    rng = random.Random(403)
    w, h = BACK
    defs = lin("sky", [(0, "#0e0a20", 1), (0.6, "#2a1e4a", 1), (1, "#4a3270", 1)]) + blur("b12", 12) + \
        lin("aur", [(0, "#7ae0d0", 0), (0.5, "#7ae0d0", 0.35), (1, "#c878e8", 0)], 0, 0, 1, 0)
    body = [f'<rect width="{w}" height="{h}" fill="url(#sky)"/>']
    sky = []
    for i in range(4):
        y = rng.uniform(60, 200)
        sky.append(f'<path d="M0 {y:.0f} C{w * 0.3:.0f} {y - 60:.0f} {w * 0.6:.0f} {y + 60:.0f} {w} {y:.0f}" stroke="url(#aur)" stroke-width="{rng.uniform(30, 60):.0f}" fill="none" filter="url(#b12)"/>')
    for i in range(160):
        sky.append(f'<circle cx="{rng.uniform(0, w):.0f}" cy="{rng.uniform(0, h * 0.8):.0f}" r="{rng.uniform(0.8, 2.2):.1f}" fill="#fff8e0" opacity="{rng.uniform(0.3, 1):.2f}"/>')
    for i in range(30):
        sky.append(blob(rng.uniform(0, w), rng.uniform(380, 500), rng.uniform(60, 120), 6, rng, "#1a1430", 0.9))
    body.append(wrap_x("".join(sky), w))
    return svg(w, h, "".join(body), defs)


PIECES = {
    "goblin_forest": (forest_wall, forest_ground, forest_backdrop),
    "troll_caves": (caves_wall, caves_ground, caves_backdrop),
    "orc_plains": (plains_wall, plains_ground, plains_backdrop),
    "fairy_circles": (fairy_wall, fairy_ground, fairy_backdrop),
}


def main():
    for loc, fns in PIECES.items():
        for name, fn in zip(("wall", "ground", "backdrop"), fns):
            path = os.path.join(OUT, loc, name + ".svg")
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w") as f:
                f.write(fn())
            print("wrote", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
