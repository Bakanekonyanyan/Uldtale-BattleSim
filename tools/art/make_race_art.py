#!/usr/bin/env python3
"""Race sketches for the playable races in the enemy-sketch style (ink, one
cel-shade tone, angular limbs, big hands and feet), in plain undergarments:
outfits come from the class layer of the paper doll, not from the race.

    python3 tools/art/make_race_art.py OUT_DIR       # writes race_<name>.svg
    node tools/art/render_enemy_art.js OUT_DIR [--scale 2]
    python3 tools/art/make_race_art.py OUT_DIR --sheet   # contact sheet from the PNGs

Every race shares one base pose (weight on one hip, a hand on the other, about
5.5 heads tall) so race parts can be compared; the frame (standard, short,
large) only rescales it. Hero faces differ from the monsters: eye whites,
readable expressions, fewer teeth.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_enemy_art import (Svg, P, INK, CLAW, darker, lerp, local, limb_path, capsule, scratches, bbox, hem,  # noqa: E402
                            seg, arm, leg, hand, wing)
import make_enemy_art as E  # noqa: E402

GROUND = E.GROUND
CX = 300
LINEN = "#d8d0bc"
WRAP = "#bfb59c"
E.W = 700   # wide enough for tails and the large frame (drawing is shifted right 50)

# ------------------------------------------------------------------ base pose (standard frame)
BASE = {
    "head": (300, 165), "neck": (304, 238),
    "torso_m": [(222, 262), (262, 238), (350, 242), (384, 270), (372, 350), (352, 410), (358, 456), (248, 466), (254, 410), (236, 350)],
    "torso_f": [(234, 266), (266, 244), (344, 246), (372, 272), (360, 340), (336, 404), (352, 456), (252, 466), (266, 404), (244, 340)],
    "sh_l": (230, 266), "sh_r": (372, 272),
    "el_l": (196, 372), "wr_l": (206, 470),
    "el_r": (434, 360), "wr_r": (370, 418),
    "hip_l": (264, 460), "kn_l": (226, 596), "an_l": (206, 730),
    "hip_r": (338, 452), "kn_r": (352, 598), "an_r": (344, 732),
}


class Frame:
    def __init__(self, sx=1.0, sy=1.0, limb=1.0):
        self.sx, self.sy, self.limb = sx, sy, limb

    def p(self, pt):
        return (CX + (pt[0] - CX) * self.sx, GROUND - (GROUND - pt[1]) * self.sy)

    def pts(self, pts):
        return [self.p(q) for q in pts]


def foot_hero(s, an, L, skin, d=1, claws=False, wraps=False):
    """A big bare foot: heel, a sloped top, four blunt toes (clawed for beast
    races). Sole sits 0.36*L under the ankle."""
    T = lambda pts: [(an[0] + x * d, an[1] + y) for x, y in pts]
    g = 0.36 * L
    s.shape(P(T([(-0.3 * L, g), (-0.36 * L, 0.14 * L), (-0.2 * L, -0.08 * L), (0.12 * L, -0.08 * L),
                 (0.34 * L, 0.08 * L), (0.6 * L, 0.12 * L), (0.66 * L, g)])), skin)
    for k in range(3, -1, -1):
        x0 = 0.46 * L + k * 0.13 * L
        tw, th = (0.16 - k * 0.012) * L, (0.24 - k * 0.025) * L
        s.shape(P(T([(x0, g), (x0 - 0.02 * L, g - th * 0.6), (x0 + tw * 0.3, g - th), (x0 + tw * 0.9, g - th * 0.85), (x0 + tw * 1.05, g - th * 0.3), (x0 + tw, g)])), skin, sw=4)
        if claws:
            cx = x0 + tw * 1.02
            s.flat(P(T([(cx - 0.02 * L, g - th * 0.55), (cx + 0.09 * L, g - th * 0.05), (cx - 0.01 * L, g - th * 0.05)])), CLAW, 2.5)
    if wraps:
        for i in range(3):
            y = -0.02 * L + i * 0.1 * L
            s.line("M%g %g L%g %g" % (T([(-0.3 * L, y + 0.04 * L)])[0] + T([(0.2 * L, y + 0.02 * L)])[0]), 7, WRAP)
            s.line("M%g %g L%g %g" % (T([(-0.3 * L, y + 0.04 * L)])[0] + T([(0.2 * L, y + 0.02 * L)])[0]), 2.2)


def wraps_on(s, a, b, w, n=4):
    """Bandage/tape wraps around a limb segment (punk detail on undergarments)."""
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    for i in range(n):
        c = lerp(a, b, 0.15 + i * 0.7 / max(1, n - 1))
        p1, p2 = local(c, ang, [(-4, -w), (6, w)])
        s.line(seg(p1, p2), 8, WRAP)
        s.line(seg(p1, p2), 2)


# ------------------------------------------------------------------ heads

def hero_eye(s, x, y, r, iris, slit=False, glow=False, side=1):
    """Almond eye with a white, an iris, a pupil and a heavy upper lid."""
    e = [(x - r, y + r * 0.05), (x - r * 0.4 * side - r * 0.1, y - r * 0.6), (x + r * 0.6, y - r * 0.55), (x + r, y), (x + r * 0.4, y + r * 0.45), (x - r * 0.4, y + r * 0.42)]
    if glow:
        s.flat(P(e), iris, 3)
        s.parts.append('<path d="%s" fill="#ffffff" opacity="0.55" transform="translate(%g %g) scale(0.5) translate(%g %g)"/>' % (P(e), x, y, -x, -y))
    else:
        s.flat(P(e), "#f4efdc", 3)
        s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="2"/>' % (x + r * 0.1 * side, y - r * 0.05, r * 0.45, iris, INK))
        if slit:
            s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (x + r * 0.1 * side, y - r * 0.05, r * 0.1, r * 0.38, INK))
        else:
            s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (x + r * 0.1 * side, y - r * 0.05, r * 0.2, INK))
        s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#ffffff"/>' % (x + r * 0.25 * side, y - r * 0.2, r * 0.1))
    s.line("M%g %g L%g %g L%g %g" % (x - r * 1.05, y + r * 0.1, x - r * 0.2, y - r * 0.62, x + r * 1.05, y - r * 0.1), 4.5)   # upper lid


def ears(s, x, y, k, kind, col, inner=None):
    inner = inner or darker(col, 0.75)
    for sd in (-1, 1):
        if kind == "human":
            s.shape(P([(x + sd * 40 * k, y - 16 * k), (x + sd * 54 * k, y - 22 * k), (x + sd * 58 * k, y + 2 * k), (x + sd * 46 * k, y + 16 * k), (x + sd * 38 * k, y + 10 * k)]), col, sw=4.5)
        elif kind == "elf":
            s.shape(P([(x + sd * 40 * k, y - 14 * k), (x + sd * 84 * k, y - 50 * k), (x + sd * 132 * k, y - 76 * k), (x + sd * 94 * k, y - 20 * k), (x + sd * 48 * k, y + 14 * k)]), col, sw=4.5)
        elif kind in ("cat", "fox", "wolf"):
            h = {"cat": 62, "fox": 92, "wolf": 80}[kind]
            wdt = {"cat": 30, "fox": 32, "wolf": 26}[kind]
            bx = x + sd * {"cat": 30, "fox": 30, "wolf": 30}[kind] * k
            o = [(bx - sd * wdt * k, y - 50 * k), (bx + sd * 6 * k, y - (50 + h) * k), (bx + sd * (wdt + 8) * k, y - 30 * k)]
            s.shape(P(o), col, sw=4.5)
            s.flat(P([lerp(o[0], o[1], 0.2), lerp(o[1], o[0], 0.0), lerp(o[2], o[1], 0.25), lerp(o[0], o[2], 0.55)]), inner, 2.5)
            if kind == "fox":
                s.flat(P([o[1], lerp(o[1], o[0], 0.3), lerp(o[1], o[2], 0.3)]), "#2a1e1e", 2.5)
        elif kind == "bear":
            c = (x + sd * 46 * k, y - 54 * k)
            s.shape(P([(c[0] + 24 * k * math.cos(a), c[1] + 24 * k * math.sin(a)) for a in [i * math.pi / 4 for i in range(8)]]), col, sw=4.5)
            s.flat(P([(c[0] + 12 * k * math.cos(a), c[1] + 3 * k + 12 * k * math.sin(a)) for a in [i * math.pi / 4 for i in range(8)]]), inner, 2.5)


def hair_back(s, c, k, o):
    """Back hair is its own paper-doll layer, drawn behind the body."""
    x, y = c
    s.group("rotate(%g %g %g)" % (o.get("tilt", 0), x, y))
    s.shape(P([(x + a * k, y + b * k) for a, b in o["hair_back"]]), o["hair"], lines=scratches((x - 120 * k, y - 120 * k, x + 120 * k, y + 220 * k), 18, 5, darker(o["hair"], 0.55), 2.2, 18))
    s.end()


def hero_head(s, c, k, o):
    """o: dict of race options (see RACES)."""
    x, y = c
    skin = o["skin"]
    fur = o.get("fur", skin)
    s.group("rotate(%g %g %g)" % (o.get("tilt", 0), x, y))
    if o.get("horns"):
        for sd in (-1, 1):
            s.shape(limb_path([(x + sd * 26 * k, y - 50 * k), (x + sd * 60 * k, y - 84 * k), (x + sd * 110 * k, y - 92 * k), (x + sd * 140 * k, y - 70 * k)], [12 * k, 10 * k, 7 * k, 3 * k], cap_steps=2), o["horns"], sw=4.5,
                    lines=scratches((x - 150 * k, y - 100 * k, x + 150 * k, y - 50 * k), 10, 7, darker(o["horns"], 0.55)))
    ear_kind = o.get("ears", "human")
    if ear_kind in ("cat", "fox", "wolf", "bear"):
        ears(s, x, y, k, ear_kind, fur, o.get("ear_inner"))
    muzzle = o.get("muzzle")
    if muzzle == "bear":
        hd = [(x - 54 * k, y - 30 * k), (x - 34 * k, y - 66 * k), (x, y - 72 * k), (x + 34 * k, y - 66 * k), (x + 54 * k, y - 30 * k), (x + 58 * k, y + 20 * k), (x + 40 * k, y + 56 * k), (x, y + 66 * k), (x - 40 * k, y + 56 * k), (x - 58 * k, y + 20 * k)]
    elif muzzle == "wolf":
        hd = [(x - 46 * k, y - 34 * k), (x - 30 * k, y - 66 * k), (x, y - 70 * k), (x + 30 * k, y - 66 * k), (x + 46 * k, y - 34 * k), (x + 54 * k, y + 6 * k), (x + 30 * k, y + 30 * k), (x, y + 40 * k), (x - 30 * k, y + 30 * k), (x - 54 * k, y + 6 * k)]
    else:
        jw = o.get("jaw", 1.0)
        hd = [(x - 42 * k, y - 32 * k), (x - 30 * k, y - 62 * k), (x, y - 70 * k), (x + 30 * k, y - 62 * k), (x + 42 * k, y - 32 * k), (x + 44 * k * jw, y + 6 * k),
              (x + 30 * k * jw, y + 40 * k), (x + 10 * k, y + 58 * k), (x - 10 * k, y + 58 * k), (x - 30 * k * jw, y + 40 * k), (x - 44 * k * jw, y + 6 * k)]
    if ear_kind in ("human", "elf"):
        ears(s, x, y, k, ear_kind, skin)
    s.shape(P(hd), fur if muzzle else skin, lines=scratches((x - 40 * k, y - 66 * k, x + 40 * k, y - 40 * k), 4 if muzzle else 0, 3, darker(fur, 0.55), 2.2, 10) if muzzle else None)
    if o.get("mane"):
        mn = [(x - 54 * k, y - 10 * k), (x - 76 * k, y + 20 * k), (x - 60 * k, y + 30 * k), (x - 70 * k, y + 60 * k), (x - 36 * k, y + 50 * k), (x - 20 * k, y + 76 * k), (x, y + 56 * k),
              (x + 20 * k, y + 76 * k), (x + 36 * k, y + 50 * k), (x + 70 * k, y + 60 * k), (x + 60 * k, y + 30 * k), (x + 76 * k, y + 20 * k), (x + 54 * k, y - 10 * k), (x + 30 * k, y + 30 * k), (x - 30 * k, y + 30 * k)]
        s.shape(P(mn), darker(fur, 0.9), lines=scratches(bbox(mn), 12, 9, darker(fur, 0.55), 2.2, 12))
    if o.get("scales"):
        for sx_, sy_ in ((-34, 14), (-38, 26), (34, 14), (38, 26), (-24, -50), (24, -50)):
            s.flat(P([(x + sx_ * k - 6 * k, y + sy_ * k), (x + sx_ * k, y + sy_ * k - 8 * k), (x + sx_ * k + 6 * k, y + sy_ * k), (x + sx_ * k, y + sy_ * k + 6 * k)]), o["scales"], 2)
    ey = y - (14 if muzzle else 8) * k
    er = o.get("eye_r", 12) * k
    if o.get("eye_ring"):
        for sd in (-1, 1):
            s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s" opacity="0.55"/>' % (x + sd * 20 * k, ey + 3 * k, er * 1.35, er * 1.05, o["eye_ring"]))
    for sd in (-1, 1):
        hero_eye(s, x + sd * 20 * k, ey, er, o["iris"], o.get("slit", False), o.get("glow", False), sd)
    # brows: angled toward the nose for a hard look, or raised on one side (smirk)
    bc = o.get("brow", darker(o.get("hair", skin), 0.7))
    s.line("M%g %g L%g %g" % (x - 34 * k, ey - 20 * k, x - 8 * k, ey - 13 * k), 7 * k, bc)
    s.line("M%g %g L%g %g" % (x + 8 * k, ey - 16 * k, x + 34 * k, ey - 24 * k), 7 * k, bc)
    if muzzle == "wolf":
        mz = [(x - 22 * k, y + 2 * k), (x + 22 * k, y + 2 * k), (x + 18 * k, y + 52 * k), (x, y + 62 * k), (x - 18 * k, y + 52 * k)]
        s.shape(P(mz), o.get("muzzle_col", fur))
        s.flat(P([(x - 11 * k, y + 40 * k), (x + 11 * k, y + 40 * k), (x, y + 52 * k)]), INK, 2)
        s.line("M%g %g L%g %g L%g %g" % (x - 16 * k, y + 64 * k, x, y + 70 * k, x + 18 * k, y + 60 * k), 3.5)
        s.flat(P([(x + 8 * k, y + 64 * k), (x + 12 * k, y + 76 * k), (x + 15 * k, y + 62 * k)]), "#f4efdc", 2)
    elif muzzle == "bear":
        mz = [(x - 28 * k, y + 8 * k), (x + 28 * k, y + 8 * k), (x + 30 * k, y + 40 * k), (x + 12 * k, y + 56 * k), (x - 12 * k, y + 56 * k), (x - 30 * k, y + 40 * k)]
        s.shape(P(mz), o.get("muzzle_col", fur))
        s.flat(P([(x - 14 * k, y + 14 * k), (x + 14 * k, y + 14 * k), (x + 6 * k, y + 28 * k), (x - 6 * k, y + 28 * k)]), INK, 2)
        s.line("M%g %g L%g %g M%g %g L%g %g L%g %g" % (x, y + 28 * k, x, y + 38 * k, x - 14 * k, y + 44 * k, x, y + 40 * k, x + 16 * k, y + 42 * k), 3.2)
    else:
        s.line("M%g %g L%g %g L%g %g" % (x + 2 * k, y - 4 * k, x + 8 * k, y + 18 * k, x - 4 * k, y + 22 * k), 3.2)   # nose
        mouth = o.get("mouth", "smirk")
        if mouth == "smirk":
            s.line("M%g %g L%g %g L%g %g" % (x - 16 * k, y + 36 * k, x + 4 * k, y + 37 * k, x + 20 * k, y + 30 * k), 3.6)
        elif mouth == "grin":
            s.flat(P([(x - 20 * k, y + 30 * k), (x + 22 * k, y + 28 * k), (x + 14 * k, y + 42 * k), (x - 12 * k, y + 42 * k)]), "#f4efdc", 3)
            s.line("M%g %g L%g %g" % (x - 18 * k, y + 35 * k, x + 18 * k, y + 34 * k), 2)
        elif mouth == "flat":
            s.line("M%g %g L%g %g" % (x - 16 * k, y + 36 * k, x + 16 * k, y + 35 * k), 3.6)
        if o.get("fang"):
            s.flat(P([(x + 6 * k, y + 36 * k), (x + 10 * k, y + 48 * k), (x + 13 * k, y + 35 * k)]), "#f4efdc", 2)
        if o.get("whiskers"):
            for sd in (-1, 1):
                s.line("M%g %g l%g %g M%g %g l%g %g" % (x + sd * 30 * k, y + 20 * k, sd * 20 * k, -4 * k, x + sd * 30 * k, y + 28 * k, sd * 20 * k, 4 * k), 2.4)
        if o.get("scar"):
            s.line("M%g %g L%g %g" % (x - 30 * k, ey - 34 * k, x - 16 * k, ey + 14 * k), 3.2, "#8a3a3a")
        if o.get("stubble"):
            s.parts.append(scratches((x - 30 * k, y + 22 * k, x + 30 * k, y + 54 * k), 16, 4, darker(skin, 0.6), 1.8, 6))
    if o.get("beard"):
        bd = [(x - 46 * k, y + 4 * k), (x - 26 * k, y + 30 * k), (x + 26 * k, y + 30 * k), (x + 46 * k, y + 4 * k), (x + 50 * k, y + 70 * k), (x + 30 * k, y + 120 * k),
              (x + 14 * k, y + 110 * k), (x, y + 150 * k), (x - 14 * k, y + 110 * k), (x - 30 * k, y + 120 * k), (x - 50 * k, y + 70 * k)]
        s.shape(P(bd), o["hair"], lines=scratches(bbox(bd), 22, 11, darker(o["hair"], 0.55), 2.2, 16))
        s.flat(P([(x - 18 * k, y + 32 * k), (x + 18 * k, y + 32 * k), (x + 10 * k, y + 42 * k), (x - 10 * k, y + 42 * k)]), "#3a1d22", 2.5)
        for bx in (-14, 14):
            s.flat(P([(x + bx * k - 6 * k, y + 108 * k), (x + bx * k + 6 * k, y + 108 * k), (x + bx * k + 6 * k, y + 118 * k), (x + bx * k - 6 * k, y + 118 * k)]), "#c9a227", 2.5)
    if o.get("hair_front"):
        s.shape(P([(x + a * k, y + b * k) for a, b in o["hair_front"]]), o["hair"], lines=scratches((x - 70 * k, y - 120 * k, x + 70 * k, y - 20 * k), 12, 6, darker(o["hair"], 0.55), 2.2, 14))
    if o.get("goggles"):
        for sd in (-1, 1):
            s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#7fb0b8" stroke="%s" stroke-width="5"/>' % (x + sd * 20 * k, y - 50 * k, 15 * k, "#3a3030"))
        s.line("M%g %g L%g %g" % (x - 44 * k, y - 46 * k, x + 44 * k, y - 46 * k), 6, "#3a3030")
    if o.get("fox_mask"):
        mx, my = x + 28 * k, y - 66 * k
        m = [(mx - 30 * k, my), (mx - 24 * k, my - 30 * k), (mx - 8 * k, my - 20 * k), (mx + 8 * k, my - 20 * k), (mx + 24 * k, my - 30 * k), (mx + 30 * k, my), (mx + 10 * k, my + 24 * k), (mx - 10 * k, my + 24 * k)]
        s.group("rotate(20 %g %g)" % (mx, my))
        s.shape(P(m), "#f4efdc", sw=4)
        s.line("M%g %g l%g %g M%g %g l%g %g" % (mx - 20 * k, my - 4 * k, 12 * k, 4 * k, mx + 20 * k, my - 4 * k, -12 * k, 4 * k), 4, "#b3262d")
        s.line("M%g %g l0 %g" % (mx, my + 6 * k, 14 * k), 3, "#b3262d")
        s.end()
    if o.get("smoke_knot"):
        sm = [(x - 14 * k, y - 66 * k), (x - 20 * k, y - 100 * k), (x + 10 * k, y - 130 * k), (x - 10 * k, y - 160 * k), (x + 30 * k, y - 190 * k), (x + 20 * k, y - 150 * k), (x + 34 * k, y - 120 * k), (x + 14 * k, y - 96 * k), (x + 16 * k, y - 66 * k)]
        s.shape(P(sm), o["smoke"], sw=4)
    s.end()


# ------------------------------------------------------------------ bodies

def tail(s, F, kind, col, tip=None):
    if kind == "wolf":
        t = F.pts([(330, 440), (420, 470), (476, 540), (470, 600), (430, 560), (440, 610), (400, 560), (370, 500)])
        s.shape(P(t), col, lines=scratches(bbox(t), 14, 21, darker(col, 0.55), 2.2, 14))
    elif kind == "cat":
        pts = F.pts([(340, 440), (420, 470), (452, 400), (430, 330), (460, 300)])
        s.shape(limb_path(pts, [12, 11, 10, 9, 8], cap_steps=4), col)
    elif kind == "fox":
        for i, ang in enumerate((-0.5, -0.05, 0.4)):
            base = F.p((320, 450))
            t = local(base, -1.2 + ang * 1.6, [(0, -14), (60, -40), (150, -50), (210, -20), (230, 10), (190, 30), (110, 34), (0, 14)])
            s.shape(P(t), col, lines=scratches(bbox(t), 10, 31 + i, darker(col, 0.55), 2.2, 14))
            s.flat(P(local(base, -1.2 + ang * 1.6, [(190, -24), (230, 10), (190, 30), (200, 4)])), tip or "#f4efdc", 3)
    elif kind == "dragon":
        pts = F.pts([(330, 450), (410, 520), (470, 620), (540, 700), (590, 720)])
        s.shape(limb_path(pts, [34, 30, 24, 14, 4], cap_steps=2), col, lines=scratches(bbox(pts, 30), 10, 41, darker(col, 0.55)))
        for t in (0.15, 0.35, 0.55, 0.75):
            a, b = pts[int(t * 4)], pts[int(t * 4) + 1]
            m = lerp(a, b, 0.5)
            ang = math.atan2(b[1] - a[1], b[0] - a[0])
            s.flat(P(local(m, ang, [(-12, -22 + t * 10), (0, -44 + t * 20), (12, -22 + t * 10)])), darker(col, 0.75), 3)
    elif kind == "stub":
        t = F.pts([(332, 430), (362, 420), (370, 446), (344, 456)])
        s.shape(P(t), col)


def hero(name, o):
    s = Svg()
    s.group("translate(50 0)")
    F = Frame(*o.get("frame", (1.0, 1.0, 1.0)))
    sk = o["skin"]
    fur = o.get("fur", sk)
    limb_col = o.get("limb_col", sk)
    lw = 30 * F.sx * F.limb
    aw = 19 * F.sx * F.limb
    hr = o.get("hand", 64) * F.sx
    hc = F.p(BASE["head"])
    hc = (hc[0] + o.get("head_dx", 0), hc[1] + o.get("head_dy", 0))
    if o.get("hair_back"):
        hair_back(s, hc, o.get("head_k", 1.15), o)
    if o.get("float"):
        s.parts.insert(0, '<ellipse cx="300" cy="%g" rx="110" ry="14" fill="#000" opacity="0.25"/>' % (GROUND - 6))
    if o.get("tail"):
        tail(s, F, o["tail"], o.get("tail_col", fur), o.get("tail_tip"))
    if o.get("wings"):
        E.wing(s, F.p((280, 300)), -2.3, 260, 130, o["wings"], 3)
    # legs
    if o.get("float"):
        sm = F.pts([(248, 440), (360, 436), (380, 520), (350, 600), (300, 640), (330, 700), (270, 730), (300, 690), (250, 640), (236, 560), (226, 500)])
        s.shape(P(sm), o["smoke"], lines=scratches(bbox(sm), 10, 51, darker(o["smoke"], 0.7), 2.4, 30))
        for i in range(3):
            s.line("M%g %g q%g %g %g %g" % (F.p((250 + i * 30, 520 + i * 50)) + (30, 20, 70, 0)), 3, darker(o["smoke"], 0.6))
    else:
        L = 128 * F.sx
        for side in ("l", "r"):
            hip, kn, an = F.p(BASE["hip_" + side]), F.p(BASE["kn_" + side]), F.p(BASE["an_" + side])
            an = (an[0], GROUND - 0.36 * L)
            leg(s, hip, kn, an, lw, limb_col)
            if o.get("wraps"):
                wraps_on(s, lerp(kn, an, 0.4), an, lw * 0.5, 3)
            foot_hero(s, an, L, limb_col, -1 if side == "l" else 1, claws=o.get("claws", False))
    # torso
    torso = F.pts(BASE["torso_f" if o["sex"] == "f" else "torso_m"])
    s.shape(P(torso), sk, lines=scratches(bbox(torso), 6 if o.get("fur") else 0, 13, darker(fur, 0.55), 2.2, 12) if o.get("fur") else None)
    if o.get("belly"):
        bl = F.pts([(262, 300), (342, 300), (352, 400), (300, 440), (252, 400)])
        s.shape(P(bl), o["belly"])
    if o.get("scales"):
        for i in range(6):
            q = F.p((262 + (i % 2) * 70, 300 + i * 22))
            s.flat(P([(q[0] - 8, q[1]), (q[0], q[1] - 10), (q[0] + 8, q[1]), (q[0], q[1] + 8)]), o["scales"], 2)
    if o["sex"] == "m":
        c = F.p((300, 280))
        w = 40 * F.sx
        s.line("M%g %g l%g %g l%g %g" % (c[0] - w, c[1], w * 0.55, 26 * F.sy, w * 0.45, -2), 3)
        s.line("M%g %g l%g %g l%g %g" % (c[0] + w, c[1], -w * 0.55, 26 * F.sy, -w * 0.45, -2), 3)
        for i in range(2):
            yy = c[1] + (58 + i * 26) * F.sy
            s.line("M%g %g l%g 2 M%g %g l%g -2" % (c[0] - w * 0.4, yy, w * 0.34, c[0] + w * 0.06, yy + 2, w * 0.34), 2.6)
    else:   # chest wrap
        band = F.pts([(244, 286), (360, 290), (358, 340), (300, 350), (246, 340)])
        s.shape(P(band), LINEN, lines=scratches(bbox(band), 10, 17, darker(LINEN, 0.6), 2, 10))
        s.line(seg(F.p((252, 312)), F.p((354, 316))), 2.4)
    # shorts / wrap
    sh = F.pts([(244, 432), (358, 426), (376, 520), (316, 534), (302, 488), (288, 536), (230, 528)])
    if o.get("float"):
        sh = F.pts([(244, 432), (358, 426), (366, 480), (300, 500), (236, 484)])
    s.shape(P(sh), o.get("under", LINEN), lines=scratches(bbox(sh), 14, 19, darker(o.get("under", LINEN), 0.6), 2, 12))
    s.shape(limb_path([F.p((240, 438)), F.p((300, 434)), F.p((362, 430))], [9, 9, 9], cap=False), darker(o.get("under", LINEN), 0.75))
    # neck
    nb = F.p(BASE["neck"])
    nw = 20 * F.sx * o.get("neck", 1.0)
    s.shape(P([(hc[0] - nw * 0.8, hc[1] + 30), (hc[0] + nw * 0.8, hc[1] + 30), (nb[0] + nw * 1.2, nb[1] + 10), (nb[0] - nw * 1.3, nb[1] + 10)]), fur)
    if o.get("choker"):
        s.shape(limb_path([(nb[0] - nw * 1.1, nb[1] - 18), (nb[0], nb[1] - 12), (nb[0] + nw * 1.1, nb[1] - 18)], [6, 6, 6], cap=False), "#2a2226")
        s.flat(P([(nb[0] - 6, nb[1] - 8), (nb[0] + 6, nb[1] - 8), (nb[0], nb[1] + 6)]), "#b3262d", 2.5)
    # arms: left hangs, right fist on the hip
    sl, el, wl = F.p(BASE["sh_l"]), F.p(BASE["el_l"]), F.p(BASE["wr_l"])
    arm(s, sl, el, wl, aw, limb_col, kind=o.get("hand_kind", "fist"), hr=hr / E.HAND_SCALE, side=-1, hand_ang=1.55)
    if o.get("arm_fur"):
        s.parts.append(scratches(bbox([sl, el]), 10, 23, darker(fur, 0.55), 2.2, 12))
    if o.get("wraps"):
        wraps_on(s, lerp(el, wl, 0.3), wl, aw * 0.65, 3)
    if o.get("cuffs"):
        c = lerp(el, wl, 0.85)
        s.shape(limb_path([lerp(el, wl, 0.72), wl], [aw * 0.95, aw * 0.8], cap=False), "#c9a227")
    sr, er_, wr = F.p(BASE["sh_r"]), F.p(BASE["el_r"]), F.p(BASE["wr_r"])
    arm(s, sr, er_, wr, aw, limb_col, kind="fist", hr=hr / E.HAND_SCALE, side=1, hand_ang=2.7)
    if o.get("cuffs"):
        s.shape(limb_path([lerp(er_, wr, 0.72), wr], [aw * 0.95, aw * 0.8], cap=False), "#c9a227")
    if o.get("tattoo"):
        q = lerp(sl, el, 0.4)
        s.line("M%g %g l-8 14 l8 14 l8 -14 Z M%g %g l0 28" % (q[0], q[1] - 14, q[0], q[1] - 14), 3, o["tattoo"])
    if o.get("embers"):
        for q in (lerp(sl, el, 0.5), lerp(er_, wr, 0.4), F.p((300, 380))):
            s.line("M%g %g l6 10 l-4 8 l8 10" % q, 3, "#f2a03a")
    hero_head(s, hc, o.get("head_k", 1.15), o)
    s.end()
    return s


# ------------------------------------------------------------------ the races (my drafts: edit freely)

HAIR_UNDERCUT_F = [(-44, -26), (-40, -62), (-10, -84), (30, -90), (60, -70), (64, -40), (46, -30), (30, -56), (-10, -62), (-30, -40)]
RACES = {
    "hume": dict(sex="m", skin="#d9a77f", hair="#3a2a22", iris="#5a7a3a", hair_front=HAIR_UNDERCUT_F, scar=True, stubble=True, wraps=True, mouth="smirk",
                 tattoo="#2a2a3a", label="Hume"),
    "elvarian": dict(sex="f", skin="#ecd2b6", hair="#d9cf9a", iris="#3a8a6a", ears="elf", mouth="flat", tilt=-4, jaw=0.85,
                     hair_front=[(-40, -30), (-34, -66), (-14, -104), (6, -126), (22, -102), (40, -66), (42, -32), (14, -60), (-14, -60)],
                     hair_back=[(-8, -100), (30, -80), (60, 0), (74, 120), (60, 240), (40, 250), (44, 120), (30, 10), (0, -60)],
                     tattoo="#3a6a3a", label="Elvarian"),
    "ursari": dict(sex="m", skin="#7a5536", fur="#7a5536", muzzle="bear", ears="bear", muzzle_col="#b8916a", ear_inner="#b8916a", iris="#3a2a1a", hair="#5a3e28",
                   frame=(1.32, 1.06, 1.05), head_k=1.3, neck=1.6, claws=True, hand=76, arm_fur=True, belly="#9a7450", tail="stub", label="Ursari"),
    "lycan": dict(sex="m", skin="#8a8c94", fur="#8a8c94", muzzle="wolf", ears="wolf", muzzle_col="#c9c6c0", ear_inner="#5a4a4a", iris="#f2c230", mane=True, hair="#5a5c64",
                  claws=True, hand_kind="claw", arm_fur=True, tail="wolf", tilt=6, head_dx=8, wraps=True, label="Lycan"),
    "felis": dict(sex="f", skin="#e2b48c", fur="#c98a3e", ears="cat", ear_inner="#e8a0a0", iris="#94b83a", slit=True, whiskers=True, hair="#c98a3e", mouth="smirk", tilt=-8,
                  hair_front=[(-44, -20), (-46, -60), (-10, -80), (30, -78), (50, -56), (48, -14), (36, -40), (10, -54), (-20, -50), (-30, -30)],
                  hair_back=[(-48, -40), (48, -40), (56, 30), (40, 40), (-40, 40), (-56, 30)], tail="cat", tail_col="#c98a3e", label="Felis"),
    "kitsune": dict(sex="f", skin="#f0d6bd", fur="#d86a2a", ears="fox", ear_inner="#f4efdc", iris="#b3262d", hair="#d86a2a", mouth="smirk", tilt=8, fox_mask=True,
                    hair_front=[(-44, -24), (-40, -64), (0, -78), (40, -64), (44, -24), (30, -50), (0, -40), (-30, -50)],
                    hair_back=[(-50, -40), (50, -40), (64, 60), (56, 200), (20, 160), (0, 210), (-20, 160), (-56, 200), (-64, 60)],
                    tail="fox", tail_col="#d86a2a", label="Kitsune"),
    "durgar": dict(sex="m", skin="#c98e6a", hair="#9a4a22", iris="#3a5a8a", beard=True, goggles=True, mouth="flat",
                   hair_front=[(-10, -66), (-18, -96), (6, -120), (22, -94), (12, -66)],
                   frame=(1.22, 0.74, 1.25), head_k=1.2, hand=78, neck=1.4, wraps=True, label="Durgar"),
    "drakoan": dict(sex="f", skin="#c8553a", fur="#c8553a", iris="#f2c230", slit=True, horns="#e8dfc9", scales="#8a2a22", hair="#2a2226", tail="dragon", tail_col="#c8553a",
                    claws=True, mouth="smirk", fang=True, embers=True, belly="#e0a070",
                    hair_front=[(-44, -24), (-50, -70), (-20, -66), (-10, -100), (10, -70), (40, -96), (34, -60), (56, -40), (46, -24), (24, -54), (0, -46), (-24, -54)],
                    label="Drakoan"),
    "djinn": dict(sex="m", skin="#5a7fc4", iris="#f2e26a", glow=True, hair="#2a2a5a", float=True, smoke="#9ab8e8", smoke_knot=True, cuffs=True, mouth="grin", tilt=-6,
                  label="Djinn"),
    "dhampyr": dict(sex="f", skin="#dcd6e2", hair="#1e1a24", iris="#b3262d", eye_ring="#5a4a6a", fang=True, mouth="smirk", choker=True, tilt=6, hand_kind="claw", jaw=0.85,
                    hair_front=[(-46, -20), (-44, -66), (0, -82), (44, -66), (46, -10), (34, -30), (24, -52), (12, -26), (0, -54), (-12, -24), (-26, -52), (-34, -28)],
                    hair_back=[(-50, -40), (50, -40), (60, 80), (56, 220), (24, 190), (0, 240), (-24, 190), (-56, 220), (-60, 80)], label="Dhampyr"),
}


def sheet(dirpath):
    from PIL import Image, ImageDraw, ImageFont
    order = list(RACES)
    ims = [Image.open(os.path.join(dirpath, "race_%s.png" % n)) for n in order]
    h = 520
    f = h / max(i.height for i in ims)          # one scale for all, so heights compare
    ims = [i.resize((int(i.width * f), int(i.height * f))) for i in ims]
    cols = 5
    cw = max(i.width for i in ims) + 20
    c = Image.new("RGBA", (cw * cols + 20, (h + 70) * 2 + 20), (26, 21, 32, 255))
    d = ImageDraw.Draw(c)
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    try:
        font = ImageFont.truetype(os.path.join(root, "assets/fonts/MostWasted.ttf"), 34)
    except OSError:
        font = ImageFont.load_default()
    for i, (n, im) in enumerate(zip(order, ims)):
        x = 20 + (i % cols) * cw
        y = 20 + (i // cols) * (h + 70)
        d.rectangle([x - 6, y - 6, x + cw - 14, y + h + 56], fill=(42, 34, 48, 255))
        c.paste(im, (x + (cw - 20 - im.width) // 2, y + h - im.height), im)
        d.text((x + 8, y + h + 8), RACES[n]["label"], font=font, fill=(223, 162, 38, 255))
    out = os.path.join(dirpath, "race_sheet.png")
    c.save(out)
    print("sheet", out)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "art_source/races/sketches"
    os.makedirs(out, exist_ok=True)
    if "--sheet" in sys.argv:
        sheet(out)
        sys.exit(0)
    for name, o in RACES.items():
        with open(os.path.join(out, "race_%s.svg" % name), "w") as f:
            f.write(hero(name, o).svg())
        print("svg", name)
