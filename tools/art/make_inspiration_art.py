#!/usr/bin/env python3
"""Inspiration art for exploration props and field items.

Generated vector pieces (SVG) in the sizes and anchors of the Krita templates
(docs/ART_PIPELINE.md): standing props are drawn at near size, base on the
bottom edge, centred. They are placeholders and a starting point for the real
hand-drawn art, not the final look.

    python3 tools/art/make_inspiration_art.py          # write the SVGs
    node tools/art/render_svgs.js                       # SVG -> PNG (Chromium)

SVGs go to art/inspiration/exploration/, PNGs to assets/Images/explore/
(props/ and items/). The game uses a PNG when it exists and falls back to the
blocked-out shapes otherwise, so replacing a PNG with the real art is enough.
"""
import math
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "art", "inspiration", "exploration")

INK = "#17110c"          # line colour
LINE = 6                 # line width at near size


def svg(w, h, body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">'
            f'<defs>{defs}</defs>{body}</svg>\n')


def lin(id_, stops, x1=0, y1=0, x2=0, y2=1):
    s = "".join(f'<stop offset="{o}" stop-color="{c}"{f" stop-opacity=\"{a}\"" if a is not None else ""}/>' for o, c, a in stops)
    return f'<linearGradient id="{id_}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{s}</linearGradient>'


def rad(id_, stops, cx=0.5, cy=0.5, r=0.5):
    s = "".join(f'<stop offset="{o}" stop-color="{c}"{f" stop-opacity=\"{a}\"" if a is not None else ""}/>' for o, c, a in stops)
    return f'<radialGradient id="{id_}" cx="{cx}" cy="{cy}" r="{r}">{s}</radialGradient>'


def blur(id_, sd):
    return f'<filter id="{id_}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="{sd}"/></filter>'


def shadow(cx, cy, rx, ry, op=0.45):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#000" opacity="{op}" filter="url(#soft)"/>'


def grain(x, y, w, h, n, col, rng, op=0.35, horiz=True):
    """Wood grain strokes inside a box."""
    out = []
    for i in range(n):
        if horiz:
            yy = y + h * (i + 0.5) / n + rng.uniform(-2, 2)
            x0 = x + rng.uniform(0, w * 0.3)
            x1 = x0 + rng.uniform(w * 0.25, w * 0.6)
            out.append(f'<path d="M{x0:.1f} {yy:.1f} Q{(x0 + x1) / 2:.1f} {yy + rng.uniform(-4, 4):.1f} {min(x1, x + w):.1f} {yy:.1f}" stroke="{col}" stroke-width="2" fill="none" opacity="{op}" stroke-linecap="round"/>')
        else:
            xx = x + w * (i + 0.5) / n + rng.uniform(-2, 2)
            y0 = y + rng.uniform(0, h * 0.3)
            y1 = y0 + rng.uniform(h * 0.25, h * 0.6)
            out.append(f'<path d="M{xx:.1f} {y0:.1f} Q{xx + rng.uniform(-4, 4):.1f} {(y0 + y1) / 2:.1f} {xx:.1f} {min(y1, y + h):.1f}" stroke="{col}" stroke-width="2" fill="none" opacity="{op}" stroke-linecap="round"/>')
    return "".join(out)


COMMON_DEFS = blur("soft", 8) + blur("glow", 14) + blur("glow_s", 5)


# === CHESTS =================================================================

def chest(kind="closed"):
    """384 x 320: a banded wooden chest. kind: closed, open, secret."""
    rng = random.Random(7)
    w, h = 384, 320
    secret = kind == "secret"
    wood_a, wood_b = ("#3b5a5a", "#1f3436") if secret else ("#8a5a2b", "#5a3818")
    band = "#d8b04a" if secret else "#6b6f78"
    band_dark = "#8a6a1c" if secret else "#3c3f46"
    defs = COMMON_DEFS + lin("wood", [(0, wood_a, None), (1, wood_b, None)]) + \
        lin("lid", [(0, wood_a, None), (1, wood_b, None)], 0, 0, 0, 1) + \
        rad("inner", [(0, "#ffe9a0", None), (0.5, "#e0a43a", 0.6), (1, "#e0a43a", 0)]) + \
        rad("rune", [(0, "#c8fff4", None), (1, "#5ad0c0", 0)])
    x0, x1 = 52, 332
    body_top, base = 168, 296
    out = [shadow(192, 300, 160, 18)]
    # body
    out.append(f'<rect x="{x0}" y="{body_top}" width="{x1 - x0}" height="{base - body_top}" rx="10" fill="url(#wood)" stroke="{INK}" stroke-width="{LINE}"/>')
    out.append(grain(x0 + 10, body_top + 10, x1 - x0 - 20, base - body_top - 20, 5, "#2a1a0a", rng))
    # bands
    for bx in (x0 + 30, x1 - 58):
        out.append(f'<rect x="{bx}" y="{body_top - 2}" width="28" height="{base - body_top + 2}" fill="{band}" stroke="{INK}" stroke-width="4"/>')
        for ry in (body_top + 18, base - 18):
            out.append(f'<circle cx="{bx + 14}" cy="{ry}" r="4" fill="{band_dark}"/>')
    if kind == "open":
        # lid tipped back, glow inside
        out.append(f'<ellipse cx="192" cy="{body_top + 4}" rx="128" ry="22" fill="#1a0f06" stroke="{INK}" stroke-width="4"/>')
        out.append(f'<ellipse cx="192" cy="{body_top - 10}" rx="110" ry="40" fill="url(#inner)" filter="url(#glow_s)" opacity="0.5"/>')
        out.append(f'<path d="M{x0 + 6} {body_top} L{x0 - 10} {body_top - 92} Q192 {body_top - 140} {x1 + 10} {body_top - 92} L{x1 - 6} {body_top} Z" fill="url(#lid)" stroke="{INK}" stroke-width="{LINE}" stroke-linejoin="round"/>')
        out.append(f'<path d="M{x0 + 22} {body_top - 6} L{x0 + 10} {body_top - 80} Q192 {body_top - 118} {x1 - 10} {body_top - 80} L{x1 - 22} {body_top - 6}" fill="none" stroke="#1a0f06" stroke-width="3" opacity="0.6"/>')
    else:
        # domed lid
        out.append(f'<path d="M{x0} {body_top + 6} L{x0} {body_top - 30} Q192 {body_top - 112} {x1} {body_top - 30} L{x1} {body_top + 6} Z" fill="url(#lid)" stroke="{INK}" stroke-width="{LINE}" stroke-linejoin="round"/>')
        out.append(grain(x0 + 14, body_top - 70, x1 - x0 - 28, 64, 3, "#2a1a0a", rng, 0.3))
        for bx in (x0 + 30, x1 - 58):
            out.append(f'<path d="M{bx} {body_top + 4} L{bx} {body_top - 52 if bx < 192 else body_top - 52} Q{bx + 14} {body_top - 70} {bx + 28} {body_top - 54} L{bx + 28} {body_top + 4}" fill="{band}" stroke="{INK}" stroke-width="4"/>')
        out.append(f'<line x1="{x0}" y1="{body_top + 6}" x2="{x1}" y2="{body_top + 6}" stroke="{INK}" stroke-width="5"/>')
        # lock
        out.append(f'<rect x="174" y="{body_top - 6}" width="36" height="42" rx="6" fill="{band}" stroke="{INK}" stroke-width="4"/>')
        out.append(f'<path d="M192 {body_top + 10} l0 12" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>')
        out.append(f'<circle cx="192" cy="{body_top + 8}" r="5" fill="{INK}"/>')
        # highlight along the dome
        out.append(f'<path d="M{x0 + 16} {body_top - 34} Q192 {body_top - 100} {x1 - 16} {body_top - 34}" stroke="#fff" stroke-width="4" fill="none" opacity="0.18"/>')
    if secret:
        # runes glowing on the body, motes
        for i, rx in enumerate((120, 192, 264)):
            out.append(f'<circle cx="{rx}" cy="{base - 52}" r="26" fill="url(#rune)" filter="url(#glow_s)" opacity="0.8"/>')
            out.append(f'<path d="M{rx - 9} {base - 64} L{rx} {base - 40} L{rx + 9} {base - 64} M{rx - 10} {base - 52} L{rx + 10} {base - 52}" stroke="#e6fffb" stroke-width="3" fill="none" stroke-linecap="round"/>')
        for i in range(9):
            mx, my = rng.uniform(40, 344), rng.uniform(20, 150)
            out.append(f'<circle cx="{mx:.0f}" cy="{my:.0f}" r="{rng.uniform(2, 5):.1f}" fill="#bff7ee" opacity="{rng.uniform(0.4, 0.9):.2f}"/>')
    return svg(w, h, "".join(out), defs)


# === CAMPFIRE ===============================================================

def campfire(lit=True):
    """512 x 768: a ring of stones, crossed logs, a tall flame (lit) or smoke."""
    rng = random.Random(3)
    w, h = 512, 768
    defs = COMMON_DEFS + lin("flame", [(0, "#fff3b0", None), (0.35, "#ffb03c", None), (1, "#d2401e", None)], 0, 1, 0, 0) + \
        rad("halo", [(0, "#ffb050", 0.55), (1, "#ffb050", 0)]) + \
        lin("log", [(0, "#7a4a24", None), (1, "#3e2410", None)]) + \
        lin("stone", [(0, "#9a9aa4", None), (1, "#55565e", None)]) + \
        lin("smoke", [(0, "#b8b8c0", 0.0), (0.4, "#9a9aa4", 0.35), (1, "#9a9aa4", 0.0)], 0, 1, 0, 0)
    base = 740
    out = [shadow(256, base, 210, 26, 0.5)]
    if lit:
        out.append(f'<circle cx="256" cy="{base - 200}" r="250" fill="url(#halo)"/>')
    # back stones
    for i in range(6):
        a = math.pi + i * math.pi / 5
        sx, sy = 256 + math.cos(a) * 170, base - 30 + math.sin(a) * 26
        out.append(f'<ellipse cx="{sx:.0f}" cy="{sy:.0f}" rx="{rng.uniform(30, 40):.0f}" ry="{rng.uniform(20, 26):.0f}" fill="url(#stone)" stroke="{INK}" stroke-width="4"/>')
    # logs
    for x0, y0, x1, y1 in ((110, base - 10, 390, base - 110), (402, base - 12, 120, base - 104), (200, base, 330, base - 150)):
        out.append(f'<line x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}" stroke="{INK}" stroke-width="44" stroke-linecap="round"/>')
        out.append(f'<line x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}" stroke="url(#log)" stroke-width="34" stroke-linecap="round"/>')
        out.append(f'<circle cx="{x1}" cy="{y1}" r="15" fill="#c89a62" stroke="{INK}" stroke-width="4"/>')
        if lit:
            out.append(f'<circle cx="{x1}" cy="{y1}" r="7" fill="#ff8a3c" opacity="0.7"/>')
    if lit:
        # flames: three tongues
        tongues = [(256, 520, 120), (210, 420, 70), (306, 440, 76)]
        for cx, top_y, wid in tongues:
            bot = base - 70
            out.append(f'<path d="M{cx - wid} {bot} C{cx - wid} {bot - 120} {cx - 20} {top_y + 120} {cx} {base - top_y - 200 if False else top_y} C{cx + 30} {top_y + 140} {cx + wid} {bot - 110} {cx + wid} {bot} Z" fill="url(#flame)" stroke="#8a2a10" stroke-width="3" opacity="0.95"/>')
        out.append(f'<path d="M226 {base - 70} C226 {base - 150} 250 {base - 230} 256 {base - 290} C268 {base - 220} 290 {base - 150} 288 {base - 70} Z" fill="#fff6c8" opacity="0.85"/>')
        for i in range(10):
            ex, ey = 256 + rng.uniform(-120, 120), rng.uniform(140, 420)
            out.append(f'<circle cx="{ex:.0f}" cy="{ey:.0f}" r="{rng.uniform(2, 4.5):.1f}" fill="#ffd27a" opacity="{rng.uniform(0.5, 1):.2f}"/>')
    else:
        # embers and a wisp of smoke
        out.append(f'<ellipse cx="256" cy="{base - 60}" rx="90" ry="22" fill="#2a1a12" stroke="{INK}" stroke-width="3"/>')
        for i in range(14):
            out.append(f'<circle cx="{256 + rng.uniform(-70, 70):.0f}" cy="{base - 60 + rng.uniform(-10, 10):.0f}" r="{rng.uniform(2, 5):.1f}" fill="#ff7a3c" opacity="{rng.uniform(0.3, 0.8):.2f}"/>')
        out.append(f'<path d="M256 {base - 80} C200 {base - 200} 320 {base - 300} 250 {base - 420} C200 {base - 500} 290 {base - 560} 270 {base - 640}" stroke="url(#smoke)" stroke-width="40" fill="none" stroke-linecap="round" filter="url(#glow_s)"/>')
    # front stones
    for i in range(5):
        a = i * math.pi / 4
        sx, sy = 256 + math.cos(a) * 180, base - 24 + math.sin(a) * 22
        out.append(f'<ellipse cx="{sx:.0f}" cy="{sy:.0f}" rx="{rng.uniform(34, 44):.0f}" ry="{rng.uniform(22, 28):.0f}" fill="url(#stone)" stroke="{INK}" stroke-width="4"/>')
        out.append(f'<path d="M{sx - 18:.0f} {sy - 12:.0f} q14 -8 30 -2" stroke="#fff" stroke-width="3" fill="none" opacity="0.25"/>')
    return svg(w, h, "".join(out), defs)


# === DOOR ===================================================================

def door():
    """512 x 896: a plank door set into a frame of living roots (drawn over
    the wall that ends the view)."""
    rng = random.Random(11)
    w, h = 512, 896
    defs = COMMON_DEFS + lin("plank", [(0, "#7a5230", None), (1, "#4a2f18", None)], 0, 0, 1, 0) + \
        lin("root", [(0, "#4a3a28", None), (1, "#2a2016", None)], 0, 0, 1, 0) + \
        rad("lamp", [(0, "#ffd889", 0.9), (1, "#ffb050", 0)])
    out = []
    # arch of roots
    out.append(f'<path d="M40 896 L40 260 Q40 40 256 40 Q472 40 472 260 L472 896 Z" fill="url(#root)" stroke="{INK}" stroke-width="{LINE}"/>')
    for i in range(7):
        x = 50 + i * 68 + rng.uniform(-10, 10)
        out.append(f'<path d="M{x:.0f} 896 C{x + rng.uniform(-30, 30):.0f} 600 {x + rng.uniform(-40, 40):.0f} 300 {256 + (x - 256) * 0.4:.0f} 60" stroke="#1a140c" stroke-width="{rng.uniform(3, 6):.1f}" fill="none" opacity="0.6"/>')
    # door leaf
    out.append(f'<path d="M96 896 L96 300 Q96 112 256 112 Q416 112 416 300 L416 896 Z" fill="url(#plank)" stroke="{INK}" stroke-width="{LINE}"/>')
    for i in range(1, 5):
        x = 96 + 64 * i
        out.append(f'<line x1="{x}" y1="{140 if i in (2, 3) else 170}" x2="{x}" y2="896" stroke="#2e1c0c" stroke-width="4"/>')
    out.append(grain(104, 160, 304, 720, 12, "#2a1808", rng, 0.35, horiz=False))
    # iron straps and studs
    for y in (330, 720):
        out.append(f'<rect x="96" y="{y}" width="320" height="30" fill="#4a4c54" stroke="{INK}" stroke-width="4"/>')
        for x in range(116, 410, 44):
            out.append(f'<circle cx="{x}" cy="{y + 15}" r="5" fill="#2a2c32"/>')
    # ring handle
    out.append(f'<circle cx="360" cy="560" r="24" fill="none" stroke="#c8a24a" stroke-width="8"/>')
    out.append(f'<circle cx="360" cy="536" r="9" fill="#8a6a1c" stroke="{INK}" stroke-width="3"/>')
    # little lantern hanging from the arch
    out.append(f'<line x1="256" y1="40" x2="256" y2="78" stroke="{INK}" stroke-width="4"/>')
    out.append(f'<circle cx="256" cy="96" r="60" fill="url(#lamp)" filter="url(#glow_s)"/>')
    out.append(f'<rect x="240" y="78" width="32" height="38" rx="6" fill="#ffcf6a" stroke="{INK}" stroke-width="4"/>')
    return svg(w, h, "".join(out), defs)


# === TANGLE (shortcut) ======================================================

def tangle(cut=False):
    """768 x 640: a bramble wall. Uncut: dense, with one loose-looking knot
    marked by a faded guild ribbon. Cut: hacked open, stubs on either side."""
    rng = random.Random(5 if not cut else 6)
    w, h = 768, 640
    defs = COMMON_DEFS + lin("vine", [(0, "#5a6a30", None), (1, "#2e3a18", None)]) + \
        lin("rib", [(0, "#e8c24a", None), (1, "#b08a1a", None)])
    out = [shadow(384, 630, 340, 20, 0.4)]
    def vine(x0, y0, x1, y1, wid, col="url(#vine)"):
        mx, my = (x0 + x1) / 2 + rng.uniform(-80, 80), (y0 + y1) / 2 + rng.uniform(-80, 80)
        d = f"M{x0:.0f} {y0:.0f} Q{mx:.0f} {my:.0f} {x1:.0f} {y1:.0f}"
        s = f'<path d="{d}" stroke="{INK}" stroke-width="{wid + 5:.0f}" fill="none" stroke-linecap="round"/>'
        s += f'<path d="{d}" stroke="{col}" stroke-width="{wid:.0f}" fill="none" stroke-linecap="round"/>'
        # thorns
        for t in (0.2, 0.45, 0.7, 0.9):
            px = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1
            py = (1 - t) ** 2 * y0 + 2 * (1 - t) * t * my + t * t * y1
            a = rng.uniform(0, math.tau)
            s += f'<path d="M{px:.0f} {py:.0f} l{math.cos(a) * 16:.0f} {math.sin(a) * 16:.0f}" stroke="#c8c090" stroke-width="4" stroke-linecap="round"/>'
        return s
    if not cut:
        for i in range(26):
            x0 = rng.uniform(0, 768)
            out.append(vine(x0, 640, rng.uniform(0, 768), rng.uniform(40, 360), rng.uniform(10, 20)))
        for i in range(14):
            out.append(vine(rng.uniform(0, 300), rng.uniform(100, 600), rng.uniform(468, 768), rng.uniform(100, 600), rng.uniform(8, 14)))
        # the loose knot + ribbon
        out.append(f'<circle cx="384" cy="330" r="70" fill="#2a3416" stroke="{INK}" stroke-width="5"/>')
        out.append(f'<path d="M340 300 C370 360 400 280 430 340" stroke="#6a7a3a" stroke-width="10" fill="none"/>')
        out.append(f'<path d="M384 300 l-60 120 l24 -6 l12 24 l40 -110 Z" fill="url(#rib)" stroke="{INK}" stroke-width="4" opacity="0.9"/>')
        out.append(f'<path d="M384 300 l50 110 l-22 -2 l-14 22 l-30 -104 Z" fill="url(#rib)" stroke="{INK}" stroke-width="4" opacity="0.8"/>')
        out.append(f'<circle cx="384" cy="300" r="14" fill="#d8b04a" stroke="{INK}" stroke-width="4"/>')
    else:
        for side in (0, 1):
            for i in range(12):
                x0 = rng.uniform(0, 220) if side == 0 else rng.uniform(548, 768)
                x1 = rng.uniform(140, 290) if side == 0 else rng.uniform(478, 628)
                out.append(vine(x0, 640, x1, rng.uniform(80, 520), rng.uniform(10, 18)))
        for i in range(10):
            sx, sy = rng.uniform(300, 468), rng.uniform(520, 630)
            out.append(f'<rect x="{sx:.0f}" y="{sy:.0f}" width="{rng.uniform(30, 60):.0f}" height="12" rx="5" transform="rotate({rng.uniform(-40, 40):.0f} {sx:.0f} {sy:.0f})" fill="#5a6a30" stroke="{INK}" stroke-width="3"/>')
    return svg(w, h, "".join(out), defs)


# === STAIRS DOWN ============================================================

def stairs():
    """768 x 512: rough stone steps dropping into a root-framed hollow."""
    w, h = 768, 512
    defs = COMMON_DEFS + rad("pit", [(0, "#000", None), (0.7, "#0b0a10", None), (1, "#1a1820", None)]) + \
        lin("step", [(0, "#8c8c96", None), (1, "#4a4a54", None)]) + \
        lin("lip", [(0, "#5a4a30", None), (1, "#2a2016", None)])
    out = [shadow(384, 500, 360, 22, 0.4)]
    out.append(f'<ellipse cx="384" cy="330" rx="350" ry="170" fill="url(#lip)" stroke="{INK}" stroke-width="{LINE}"/>')
    out.append(f'<ellipse cx="384" cy="330" rx="300" ry="138" fill="url(#pit)"/>')
    for i in range(5):
        wid = 520 - i * 80
        y = 410 - i * 42
        out.append(f'<path d="M{384 - wid / 2} {y} L{384 + wid / 2} {y} L{384 + wid / 2 - 14} {y + 34} L{384 - wid / 2 + 14} {y + 34} Z" fill="url(#step)" stroke="{INK}" stroke-width="4" opacity="{1 - i * 0.16:.2f}"/>')
        out.append(f'<line x1="{384 - wid / 2 + 8}" y1="{y + 3}" x2="{384 + wid / 2 - 8}" y2="{y + 3}" stroke="#fff" stroke-width="2" opacity="{0.3 - i * 0.05:.2f}"/>')
    # roots over the lip
    rng = random.Random(9)
    for i in range(9):
        a = rng.uniform(math.pi * 1.05, math.pi * 1.95)
        x, y = 384 + math.cos(a) * 330, 330 + math.sin(a) * 158
        out.append(f'<path d="M{x:.0f} {y:.0f} q{rng.uniform(-20, 20):.0f} {rng.uniform(40, 90):.0f} {rng.uniform(-10, 10):.0f} {rng.uniform(90, 140):.0f}" stroke="#3a2c1c" stroke-width="{rng.uniform(6, 12):.0f}" fill="none" stroke-linecap="round"/>')
    return svg(w, h, "".join(out), defs)


# === GATHERING SPOT =========================================================

def herbs(picked=False):
    """512 x 384: an herb patch - broad leaves and pale glowing blooms."""
    rng = random.Random(13)
    w, h = 512, 384
    defs = COMMON_DEFS + lin("leaf", [(0, "#7fd06a", None), (1, "#2e6a2a", None)]) + \
        lin("leaf_d", [(0, "#6a7a5a", None), (1, "#3a4432", None)]) + \
        rad("bloom", [(0, "#fffbd0", None), (0.6, "#f0e070", 0.8), (1, "#f0e070", 0)])
    out = [shadow(256, 372, 220, 16, 0.4)]
    for i in range(16):
        a = -math.pi / 2 + rng.uniform(-1.25, 1.25)
        L = rng.uniform(150, 290)
        bx = 256 + rng.uniform(-90, 90)
        tx, ty = bx + math.cos(a) * L, 372 + math.sin(a) * L
        wid = rng.uniform(26, 40)
        nx, ny = -math.sin(a) * wid, math.cos(a) * wid
        mx, my = (bx + tx) / 2, (372 + ty) / 2
        fill = "url(#leaf_d)" if picked else "url(#leaf)"
        if picked and i % 2:
            continue
        out.append(f'<path d="M{bx:.0f} 372 Q{mx + nx:.0f} {my + ny:.0f} {tx:.0f} {ty:.0f} Q{mx - nx:.0f} {my - ny:.0f} {bx:.0f} 372 Z" fill="{fill}" stroke="{INK}" stroke-width="4"/>')
        out.append(f'<path d="M{bx:.0f} 372 Q{mx:.0f} {my:.0f} {tx:.0f} {ty:.0f}" stroke="#1e3a1a" stroke-width="2" fill="none" opacity="0.6"/>')
    if not picked:
        for i in range(5):
            fx, fy = 256 + rng.uniform(-150, 150), rng.uniform(70, 200)
            out.append(f'<line x1="{fx:.0f}" y1="{fy:.0f}" x2="{256 + (fx - 256) * 0.5:.0f}" y2="372" stroke="#3a6a2a" stroke-width="5"/>')
            out.append(f'<circle cx="{fx:.0f}" cy="{fy:.0f}" r="34" fill="url(#bloom)" filter="url(#glow_s)"/>')
            for k in range(5):
                a = k * math.tau / 5
                out.append(f'<ellipse cx="{fx + math.cos(a) * 11:.0f}" cy="{fy + math.sin(a) * 11:.0f}" rx="9" ry="6" transform="rotate({math.degrees(a):.0f} {fx + math.cos(a) * 11:.0f} {fy + math.sin(a) * 11:.0f})" fill="#fff6c0" stroke="{INK}" stroke-width="2"/>')
            out.append(f'<circle cx="{fx:.0f}" cy="{fy:.0f}" r="5" fill="#e0a030"/>')
    return svg(w, h, "".join(out), defs)


# === ELITE / GUARDIAN =======================================================

def brute(horned=False, alert=False):
    """640 x 896: a hulking forest brute in silhouette - bark-armoured
    shoulders, a root club, glowing eyes. horned = the floor's guardian."""
    w, h = 640, 896
    body = "#3a1c1a" if not horned else "#2e1a3a"
    rim = "#c0503c" if not horned else "#a060d0"
    eye = "#ffd166" if not alert else "#ff7a3c"
    defs = COMMON_DEFS + lin("bod", [(0, body, None), (1, "#0e0808", None)]) + \
        rad("eyeg", [(0, eye, None), (1, eye, 0)]) + \
        rad("aura", [(0, rim, 0.35), (1, rim, 0)])
    out = [shadow(320, 880, 230, 24, 0.55)]
    if alert or horned:
        out.append(f'<ellipse cx="320" cy="520" rx="320" ry="420" fill="url(#aura)"/>')
    # legs
    out.append(f'<path d="M200 880 L220 640 L300 640 L290 880 Z M350 880 L340 640 L420 640 L440 880 Z" fill="url(#bod)" stroke="{INK}" stroke-width="{LINE}" stroke-linejoin="round"/>')
    # torso: wide, hunched
    out.append(f'<path d="M150 660 C120 520 130 380 210 300 C260 250 380 250 430 300 C510 380 520 520 490 660 Z" fill="url(#bod)" stroke="{INK}" stroke-width="{LINE}"/>')
    # bark plates on shoulders
    for sx in (190, 450):
        out.append(f'<path d="M{sx - 70} 360 Q{sx} 270 {sx + 70} 360 Q{sx} 330 {sx - 70} 360 Z" fill="#4a3a2a" stroke="{INK}" stroke-width="5"/>')
        out.append(f'<path d="M{sx - 50} 352 l20 -30 M{sx} 340 l0 -36 M{sx + 50} 352 l-20 -30" stroke="#2a1e14" stroke-width="4"/>')
    # arms; right arm holds a club
    out.append(f'<path d="M150 380 C90 450 80 560 110 660 L160 650 C150 560 170 480 210 420 Z" fill="url(#bod)" stroke="{INK}" stroke-width="{LINE}"/>')
    out.append(f'<path d="M490 380 C550 440 570 520 560 600 L510 600 C512 530 490 470 440 430 Z" fill="url(#bod)" stroke="{INK}" stroke-width="{LINE}"/>')
    out.append(f'<path d="M520 620 L600 120 C610 80 650 90 640 140 L560 630 Z" fill="#4a3220" stroke="{INK}" stroke-width="{LINE}"/>')
    for ky in (220, 300, 380):
        out.append(f'<path d="M{602 - (ky - 120) * 0.15:.0f} {ky} l-28 -10" stroke="#c8c090" stroke-width="6" stroke-linecap="round"/>')
    # head: low between the shoulders
    out.append(f'<path d="M250 300 C240 210 400 210 390 300 C380 340 260 340 250 300 Z" fill="url(#bod)" stroke="{INK}" stroke-width="{LINE}"/>')
    if horned:
        out.append(f'<path d="M262 250 C220 200 210 140 240 100 C250 160 270 200 290 236 Z M378 250 C420 200 430 140 400 100 C390 160 370 200 350 236 Z" fill="#c8b8a0" stroke="{INK}" stroke-width="5"/>')
    # eyes
    for ex in (292, 348):
        out.append(f'<circle cx="{ex}" cy="282" r="26" fill="url(#eyeg)" filter="url(#glow_s)"/>')
        out.append(f'<ellipse cx="{ex}" cy="282" rx="11" ry="7" fill="{eye}"/>')
    # rim light
    out.append(f'<path d="M150 660 C120 520 130 380 210 300" stroke="{rim}" stroke-width="5" fill="none" opacity="0.7"/>')
    out.append(f'<path d="M430 300 C510 380 520 520 490 660" stroke="{rim}" stroke-width="5" fill="none" opacity="0.5"/>')
    return svg(w, h, "".join(out), defs)


def stalker():
    """640 x 896: the Stalker - a gaunt, long-limbed hunter wrapped in smoke,
    low head pushed forward, a cluster of eyes. Purple, so it never reads as
    an ordinary Elite."""
    w, h = 640, 896
    defs = COMMON_DEFS + lin("sbod", [(0, "#2a1838", None), (1, "#07040c", None)]) + \
        rad("saura", [(0, "#a050e0", 0.4), (0.5, "#5a2090", 0.12), (1, "#5a2090", 0)]) + \
        rad("seye", [(0, "#f0c0ff", None), (1, "#c77dff", 0)]) + blur("smoke", 18)
    out = [shadow(320, 880, 250, 26, 0.6),
           '<ellipse cx="320" cy="520" rx="300" ry="380" fill="url(#saura)"/>']
    # smoke trailing behind and around the legs
    rng = random.Random(7)
    for i in range(14):
        cx, cy = rng.uniform(120, 520), rng.uniform(560, 860)
        out.append(f'<circle cx="{cx:.0f}" cy="{cy:.0f}" r="{rng.uniform(40, 90):.0f}" fill="#1a0f26" opacity="0.55" filter="url(#smoke)"/>')
    # four long legs, jointed backwards
    for x0, x1, x2 in ((170, 120, 150), (250, 230, 260), (390, 410, 380), (470, 520, 490)):
        out.append(f'<path d="M{x0} 520 L{x1} 700 L{x2} 878" stroke="{INK}" stroke-width="30" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
        out.append(f'<path d="M{x0} 520 L{x1} 700 L{x2} 878" stroke="url(#sbod)" stroke-width="20" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
        out.append(f'<path d="M{x2 - 22} 878 l-14 10 M{x2} 880 l0 14 M{x2 + 22} 878 l14 10" stroke="#d8c8e8" stroke-width="5" stroke-linecap="round"/>')
    # body: a hunched, ribbed barrel
    out.append(f'<path d="M130 560 C120 440 200 360 320 350 C440 360 520 440 510 560 C470 600 170 600 130 560 Z" fill="url(#sbod)" stroke="{INK}" stroke-width="{LINE}"/>')
    for i in range(5):
        x = 210 + i * 55
        out.append(f'<path d="M{x} 400 Q{x + 20} 480 {x} 570" stroke="#4a3060" stroke-width="6" fill="none" opacity="0.8"/>')
    # neck and low head pushed forward
    out.append(f'<path d="M260 380 C250 300 270 240 320 230 C370 240 390 300 380 380 Z" fill="url(#sbod)" stroke="{INK}" stroke-width="{LINE}"/>')
    out.append(f'<path d="M220 250 C220 170 420 170 420 250 C420 320 380 350 320 350 C260 350 220 320 220 250 Z" fill="url(#sbod)" stroke="{INK}" stroke-width="{LINE}"/>')
    # jaw and teeth
    out.append(f'<path d="M250 300 Q320 360 390 300" stroke="{INK}" stroke-width="5" fill="#0a0510"/>')
    for i in range(7):
        x = 262 + i * 19
        out.append(f'<path d="M{x} 306 l7 {16 if i % 2 else 22} l7 -{16 if i % 2 else 22}" fill="#e8e0f0" stroke="{INK}" stroke-width="2"/>')
    # the eyes: a cluster
    for ex, ey, r in ((280, 232, 16), (360, 232, 16), (300, 200, 10), (340, 200, 10), (320, 252, 8), (252, 256, 8), (388, 256, 8)):
        out.append(f'<circle cx="{ex}" cy="{ey}" r="{r * 2.2:.0f}" fill="url(#seye)" filter="url(#glow_s)"/>')
        out.append(f'<circle cx="{ex}" cy="{ey}" r="{r * 0.6:.0f}" fill="#fff"/>')
    # rim light
    out.append('<path d="M130 560 C120 440 200 360 320 350" stroke="#c77dff" stroke-width="5" fill="none" opacity="0.75"/>')
    out.append('<path d="M220 250 C220 170 420 170 420 250" stroke="#c77dff" stroke-width="4" fill="none" opacity="0.6"/>')
    return svg(w, h, "".join(out), defs)


# === EXIT ===================================================================

def exit_gate():
    """640 x 896: daylight through a gap in the trees, a Guild signpost."""
    w, h = 640, 896
    defs = COMMON_DEFS + lin("day", [(0, "#fff6d8", None), (1, "#cfe6b0", None)]) + \
        rad("sun", [(0, "#fffbe8", 0.95), (1, "#fff0b0", 0)]) + \
        lin("trunk", [(0, "#4a3a28", None), (1, "#231a10", None)], 0, 0, 1, 0)
    out = []
    out.append(f'<path d="M140 896 C150 600 180 300 320 200 C460 300 490 600 500 896 Z" fill="url(#day)"/>')
    out.append(f'<ellipse cx="320" cy="420" rx="260" ry="360" fill="url(#sun)"/>')
    for i in range(6):
        out.append(f'<path d="M320 220 L{180 + i * 56} 896" stroke="#fff" stroke-width="{10 - i}" opacity="0.18"/>')
    # framing trunks
    out.append(f'<path d="M0 896 L0 0 L160 0 C140 200 150 500 170 896 Z" fill="url(#trunk)" stroke="{INK}" stroke-width="{LINE}"/>')
    out.append(f'<path d="M640 896 L640 0 L480 0 C500 200 490 500 470 896 Z" fill="url(#trunk)" stroke="{INK}" stroke-width="{LINE}"/>')
    # signpost
    out.append(f'<rect x="420" y="560" width="22" height="336" fill="#6a4a2a" stroke="{INK}" stroke-width="5"/>')
    out.append(f'<path d="M330 580 L520 580 L550 614 L520 648 L330 648 Z" fill="#a8804a" stroke="{INK}" stroke-width="5"/>')
    out.append(f'<path d="M360 614 L500 614 M470 596 L500 614 L470 632" stroke="{INK}" stroke-width="7" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
    out.append(f'<circle cx="372" cy="600" r="9" fill="#d8b04a" stroke="{INK}" stroke-width="3"/>')
    return svg(w, h, "".join(out), defs)


# === LEDGE (one-way) ========================================================

def ledge():
    """768 x 384: a steep earth bank seen from below - grass lip, layered
    soil, hanging roots, a trail of scuffs where people slid down."""
    rng = random.Random(21)
    w, h = 768, 384
    defs = COMMON_DEFS + lin("soil", [(0, "#6a4e30", None), (0.5, "#4e3820", None), (1, "#2e2012", None)]) + \
        lin("grass", [(0, "#7aa04a", None), (1, "#3e5a24", None)])
    out = [shadow(384, 380, 370, 12, 0.35)]
    out.append(f'<path d="M0 384 L0 70 Q200 40 384 60 Q560 80 768 56 L768 384 Z" fill="url(#soil)" stroke="{INK}" stroke-width="{LINE}"/>')
    for i, y in enumerate((140, 210, 280, 340)):
        out.append(f'<path d="M0 {y} Q192 {y - 14 + rng.uniform(-8, 8):.0f} 384 {y + rng.uniform(-6, 6):.0f} T768 {y - 6}" stroke="#2a1c10" stroke-width="3" fill="none" opacity="0.5"/>')
    for i in range(22):
        x, y = rng.uniform(10, 758), rng.uniform(100, 370)
        out.append(f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{rng.uniform(6, 16):.0f}" ry="{rng.uniform(4, 9):.0f}" fill="#7a7068" stroke="{INK}" stroke-width="2" opacity="0.8"/>')
    for i in range(12):
        x = rng.uniform(20, 748)
        out.append(f'<path d="M{x:.0f} 70 q{rng.uniform(-14, 14):.0f} {rng.uniform(40, 80):.0f} {rng.uniform(-6, 6):.0f} {rng.uniform(90, 160):.0f}" stroke="#3a2c1c" stroke-width="{rng.uniform(3, 7):.0f}" fill="none" stroke-linecap="round"/>')
    # slide scuffs down the middle
    for i in range(5):
        x = 330 + i * 24
        out.append(f'<path d="M{x} 80 C{x - 6} 160 {x + 6} 260 {x} 360" stroke="#8a6a44" stroke-width="5" fill="none" opacity="0.55" stroke-linecap="round"/>')
    out.append(f'<path d="M0 70 Q200 40 384 60 Q560 80 768 56 L768 96 Q560 112 384 96 Q200 80 0 106 Z" fill="url(#grass)" stroke="{INK}" stroke-width="4"/>')
    for i in range(60):
        x = rng.uniform(0, 768)
        y = 62 - 8 * math.sin(x / 768 * math.pi)
        out.append(f'<path d="M{x:.0f} {y + 26:.0f} l{rng.uniform(-6, 6):.0f} {-rng.uniform(14, 30):.0f}" stroke="#9ac05a" stroke-width="3" stroke-linecap="round"/>')
    return svg(w, h, "".join(out), defs)


# === ITEM ICONS (128 x 128) =================================================

def homeward_thread():
    w = h = 128
    defs = COMMON_DEFS.replace('stdDeviation="8"', 'stdDeviation="3"') + \
        lin("spool", [(0, "#b0804a", None), (1, "#6a4420", None)], 0, 0, 1, 0) + \
        lin("yarn", [(0, "#ffe6a0", None), (1, "#d89a3a", None)]) + \
        rad("glow2", [(0, "#ffeaa0", 0.9), (1, "#ffeaa0", 0)])
    out = [f'<circle cx="64" cy="64" r="58" fill="url(#glow2)" opacity="0.5"/>']
    out.append(f'<rect x="30" y="22" width="56" height="12" rx="4" fill="url(#spool)" stroke="{INK}" stroke-width="3"/>')
    out.append(f'<rect x="30" y="92" width="56" height="12" rx="4" fill="url(#spool)" stroke="{INK}" stroke-width="3"/>')
    out.append(f'<rect x="36" y="34" width="44" height="58" fill="url(#yarn)" stroke="{INK}" stroke-width="3"/>')
    for y in range(40, 92, 7):
        out.append(f'<path d="M37 {y} Q58 {y + 4} 79 {y - 1}" stroke="#b07a2a" stroke-width="1.6" fill="none"/>')
    out.append(f'<path d="M80 60 C100 58 98 80 110 86 C118 90 118 104 106 110" stroke="#fff3c0" stroke-width="3" fill="none" stroke-linecap="round"/>')
    out.append(f'<circle cx="106" cy="110" r="5" fill="#fffbe0"/>')
    return svg(w, h, "".join(out), defs)


def waystone():
    w = h = 128
    defs = lin("rock", [(0, "#8a8c98", None), (1, "#3e4048", None)], 0, 0, 1, 1) + \
        rad("ember", [(0, "#fff0b0", None), (0.5, "#ff9a3c", 0.8), (1, "#ff9a3c", 0)]) + blur("gl", 4)
    out = [f'<ellipse cx="64" cy="116" rx="40" ry="7" fill="#000" opacity="0.35"/>']
    out.append(f'<path d="M34 112 L26 60 L46 20 L84 16 L102 52 L96 112 Z" fill="url(#rock)" stroke="{INK}" stroke-width="3.5" stroke-linejoin="round"/>')
    out.append(f'<path d="M46 20 L56 60 L26 60 M56 60 L84 16 M56 60 L96 112" stroke="#2a2c32" stroke-width="2" fill="none" opacity="0.6"/>')
    out.append(f'<circle cx="64" cy="70" r="26" fill="url(#ember)" filter="url(#gl)"/>')
    # rune: a little flame in a ring
    out.append(f'<circle cx="64" cy="70" r="15" fill="none" stroke="#ffe2a0" stroke-width="3"/>')
    out.append(f'<path d="M64 60 C58 68 58 76 64 80 C70 76 70 68 64 60 Z" fill="#fff3c8"/>')
    return svg(w, h, "".join(out), defs)


PIECES = {
    # props (assets/Images/explore/props)
    "props/chest": lambda: chest("closed"),
    "props/chest_open": lambda: chest("open"),
    "props/chest_secret": lambda: chest("secret"),
    "props/campfire": lambda: campfire(True),
    "props/campfire_out": lambda: campfire(False),
    "props/door": door,
    "props/tangle": lambda: tangle(False),
    "props/tangle_cut": lambda: tangle(True),
    "props/stairs": stairs,
    "props/herbs": lambda: herbs(False),
    "props/herbs_picked": lambda: herbs(True),
    "props/elite": lambda: brute(False, False),
    "props/elite_alert": lambda: brute(False, True),
    "props/guardian": lambda: brute(True, False),
    "props/stalker": stalker,
    "props/exit": exit_gate,
    "props/ledge": ledge,
    # item icons (assets/Images/explore/items)
    "items/homeward_thread": homeward_thread,
    "items/waystone": waystone,
}


def main():
    for name, fn in PIECES.items():
        path = os.path.join(OUT, name + ".svg")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(fn())
        print("wrote", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
