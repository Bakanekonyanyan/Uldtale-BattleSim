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
E.H = 880   # headroom for tall frames and horns (drawing is shifted down 80)
# Proportions (second pass): bigger anime heads, slightly oversized hands and
# feet; limbs stay angular. Applied in options() so every sketch shares them.
HEAD_SCALE = 1.15
HAND_SIZE = 74      # default hand size (was 64)
FOOT_L = 146        # default foot length (was 128)

# ------------------------------------------------------------------ base pose (standard frame)
BASE = {
    "head": (300, 165), "neck": (304, 238),
    "torso_m": [(222, 262), (262, 238), (350, 242), (384, 270), (372, 350), (352, 410), (358, 456), (248, 466), (254, 410), (236, 350)],
    "torso_f": [(234, 266), (266, 244), (344, 246), (372, 272), (360, 340), (336, 404), (352, 456), (252, 466), (266, 404), (244, 340)],
    "sh_l": (230, 266), "sh_r": (372, 272), "sh_l_f": (240, 270), "sh_r_f": (364, 276),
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

EYE_SHAPES = {"almond": (1.0, 0.0), "round": (1.35, 0.0), "narrow": (0.6, 0.0), "upturned": (0.85, 0.35), "droopy": (0.9, -0.3)}


def hero_eye(s, x, y, r, iris, slit=False, glow=False, side=1, shape="almond"):
    """Eye with a white, an iris, a pupil and a heavy upper lid. shape sets the
    opening height and the tilt of the outer corner (EYE_SHAPES)."""
    ys, tilt = EYE_SHAPES.get(shape, (1.0, 0.0))
    outer = side   # +1: outer corner is on the right
    e = [(x - r, y + r * 0.05 - (tilt * r * 0.4 if outer < 0 else 0)), (x - r * 0.4 * side - r * 0.1, y - r * 0.6 * ys), (x + r * 0.6, y - r * 0.55 * ys),
         (x + r, y - (tilt * r * 0.4 if outer > 0 else 0)), (x + r * 0.4, y + r * 0.45 * ys), (x - r * 0.4, y + r * 0.42 * ys)]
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
    s.line("M%g %g L%g %g L%g %g" % (e[0][0] - r * 0.05, e[0][1], x - r * 0.2, y - r * 0.62 * ys, e[3][0] + r * 0.05, e[3][1] - r * 0.1), 4.5)   # upper lid


def anime_eye(s, x, y, r, iris, side, slit=False, glow=False, shape="almond"):
    """Manga eye: tall iris with a shaded top, a pupil, two highlights, a heavy
    upper lash line with a flick at the outer corner. side: +1 = right eye."""
    ys, tilt = EYE_SHAPES.get(shape, (1.0, 0.0))
    X = lambda dx: x + dx * side          # dx > 0 is toward the outer corner
    t = tilt * r * 0.45
    e = [(X(-0.9 * r), y + 0.15 * r), (X(-0.55 * r), y - 0.72 * r * ys), (X(0.45 * r), y - 0.82 * r * ys - t * 0.5), (X(1.0 * r), y - 0.35 * r - t),
         (X(0.7 * r), y + 0.55 * r * ys), (X(-0.4 * r), y + 0.62 * r * ys)]
    s.flat(P(e), "#f8f4ea", 2.5)
    ix, iy = X(0.06 * r), y + 0.02 * r
    rx, ry = 0.5 * r, 0.74 * r * min(1.15, ys + 0.15)
    if glow:
        s.flat(P(e), iris, 2.5)
    else:
        cid = s._id()
        s.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, P(e)))
        g = '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s" stroke="%s" stroke-width="2.5"/>' % (ix, iy, rx, ry, iris, INK)
        g += '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (ix, iy - ry * 0.45, rx * 0.95, ry * 0.5, darker(iris, 0.55))
        g += '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (ix, iy + ry * 0.05, rx * (0.16 if slit else 0.42), ry * 0.48, INK)
        g += '<circle cx="%g" cy="%g" r="%g" fill="#ffffff"/>' % (ix + 0.18 * r * side, iy - 0.3 * r, 0.2 * r)
        g += '<circle cx="%g" cy="%g" r="%g" fill="#ffffff" opacity="0.85"/>' % (ix - 0.18 * r * side, iy + 0.32 * r, 0.09 * r)
        s.parts.append('<g clip-path="url(#%s)">%s</g>' % (cid, g))
    # lashes: heavy top line with an outer flick, a short lower stroke
    s.line("M%g %g L%g %g L%g %g L%g %g L%g %g" % (e[0] + e[1] + e[2] + e[3] + (X(1.3 * r), y - 0.62 * r - t)), 5.5)
    s.line("M%g %g L%g %g" % (X(0.2 * r), y + 0.64 * r * ys, X(0.75 * r), y + 0.5 * r * ys), 2.4)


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
        jw = o.get("jaw", 1.0)          # face shape: jaw width, cheek width, chin width, face length
        cw = o.get("cheek", 1.0)
        ch = o.get("chin", 10)
        fl = o.get("face_len", 1.0)
        # anime/manga face: a wide skull tapering to a pointed chin
        c2 = ch * 0.6 + 4
        hd = [(x - 46 * k, y - 34 * k), (x - 36 * k, y - 64 * k), (x, y - 72 * k), (x + 36 * k, y - 64 * k), (x + 46 * k, y - 34 * k), (x + 45 * k * cw, y + 2 * k),
              (x + 34 * k * jw, y + 30 * k * fl), (x + c2 * k, y + 50 * k * fl), (x, y + 58 * k * fl), (x - c2 * k, y + 50 * k * fl), (x - 34 * k * jw, y + 30 * k * fl), (x - 45 * k * cw, y + 2 * k)]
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
    ey = y - (14 if muzzle else -4) * k
    er = o.get("eye_r", 12 if muzzle else 17) * k
    if o.get("eye_ring"):
        for sd in (-1, 1):
            s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s" opacity="0.55"/>' % (x + sd * 20 * k, ey + 3 * k, er * 1.35, er * 1.05, o["eye_ring"]))
    bc = o.get("brow", darker(o.get("hair", skin), 0.7))
    if muzzle:
        for sd in (-1, 1):
            hero_eye(s, x + sd * 20 * k, ey, er, o["iris"], o.get("slit", False), o.get("glow", False), sd, o.get("eye_shape", "almond"))
        s.line("M%g %g L%g %g" % (x - 34 * k, ey - 20 * k, x - 8 * k, ey - 13 * k), 7 * k, bc)
        s.line("M%g %g L%g %g" % (x + 8 * k, ey - 16 * k, x + 34 * k, ey - 24 * k), 7 * k, bc)
    else:
        for sd in (-1, 1):
            anime_eye(s, x + sd * 22 * k, ey, er, o["iris"], sd, o.get("slit", False), o.get("glow", False), o.get("eye_shape", "almond"))
        # thin brows set high; angled down toward the nose = determined
        s.line("M%g %g L%g %g" % (x - 38 * k, ey - 26 * k, x - 10 * k, ey - 22 * k), 4.5 * k, bc)
        s.line("M%g %g L%g %g" % (x + 10 * k, ey - 23 * k, x + 38 * k, ey - 28 * k), 4.5 * k, bc)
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
        s.line("M%g %g L%g %g" % (x + 2 * k, y + 20 * k, x + 6 * k, y + 26 * k), 3)   # manga nose: one small tick
        mouth = o.get("mouth", "smirk")
        if mouth == "smirk":
            s.line("M%g %g L%g %g L%g %g" % (x - 10 * k, y + 38 * k, x + 2 * k, y + 39 * k, x + 12 * k, y + 34 * k), 3.2)
        elif mouth == "grin":
            s.flat(P([(x - 14 * k, y + 34 * k), (x + 14 * k, y + 33 * k), (x + 8 * k, y + 44 * k), (x - 6 * k, y + 44 * k)]), "#5a2a2a", 3)
            s.flat(P([(x - 12 * k, y + 34 * k), (x + 12 * k, y + 33 * k), (x + 10 * k, y + 37 * k), (x - 10 * k, y + 38 * k)]), "#f4efdc", 1.5)
        elif mouth == "flat":
            s.line("M%g %g L%g %g" % (x - 9 * k, y + 38 * k, x + 9 * k, y + 38 * k), 3.2)
        if o.get("fang"):
            s.flat(P([(x + 4 * k, y + 38 * k), (x + 7 * k, y + 46 * k), (x + 10 * k, y + 37 * k)]), "#f4efdc", 2)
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
        # anime shine: a broken band of light across the crown
        s.parts.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" stroke-dasharray="%.1f %.1f" stroke-linecap="round" opacity="0.8"/>'
                       % (x - 34 * k, y - 50 * k, x - 4 * k, y - 66 * k, x + 30 * k, y - 54 * k, darker(o["hair"], 1.6) if o["hair"] > "#3" else "#6a6a7a", 5 * k, 16 * k, 7 * k))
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
    s.group("translate(50 80)")
    fr = o.get("frame", (1.0, 1.0, 1.0))
    F = Frame(fr[0] * o.get("build_sx", 1.0), fr[1] * o.get("height", 1.0), fr[2] * o.get("build_limb", 1.0))
    sk = o["skin"]
    fur = o.get("fur", sk)
    limb_col = o.get("limb_col", sk)
    lw = 30 * F.sx * F.limb
    aw = 19 * F.sx * F.limb
    hr = o.get("hand", HAND_SIZE) * F.sx
    hc = F.p(BASE["head"])
    hc = (hc[0] + o.get("head_dx", 0), hc[1] + o.get("head_dy", 0))
    if o.get("hair_back"):
        hair_back(s, hc, o.get("head_k", 1.15), o)
    if o.get("float"):
        s.parts.insert(0, '<ellipse cx="350" cy="%g" rx="110" ry="14" fill="#000" opacity="0.25"/>' % (GROUND + 74))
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
        L = o.get("foot_L", FOOT_L) * F.sx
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
    if o.get("gut"):
        g = F.pts([(250, 360), (300, 344), (356, 360), (372, 420), (346, 456), (256, 460), (236, 420)])
        s.shape(P(g), darker(sk, 1.06))
        s.line(seg(F.p((268, 410)), F.p((330, 414))), 2.6)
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
    s.shape(P([(hc[0] - nw * 0.8, hc[1] + 30), (hc[0] + nw * 0.8, hc[1] + 30), (nb[0] + nw * 1.2, nb[1] + 10), (nb[0] - nw * 1.3, nb[1] + 10)]), fur if o.get("muzzle") else sk)
    if o.get("choker"):
        s.shape(limb_path([(nb[0] - nw * 1.1, nb[1] - 18), (nb[0], nb[1] - 12), (nb[0] + nw * 1.1, nb[1] - 18)], [6, 6, 6], cap=False), "#2a2226")
        s.flat(P([(nb[0] - 6, nb[1] - 8), (nb[0] + 6, nb[1] - 8), (nb[0], nb[1] + 6)]), "#b3262d", 2.5)
    # arms: left hangs, right fist on the hip
    fem = "_f" if o["sex"] == "f" else ""
    sl, el, wl = F.p(BASE["sh_l" + fem]), F.p(BASE["el_l"]), F.p(BASE["wr_l"])
    arm(s, sl, el, wl, aw, limb_col, kind=o.get("hand_kind", "fist"), hr=hr / E.HAND_SCALE, side=-1, hand_ang=1.55)
    if o.get("arm_fur"):
        s.parts.append(scratches(bbox([sl, el]), 10, 23, darker(fur, 0.55), 2.2, 12))
    if o.get("wraps"):
        wraps_on(s, lerp(el, wl, 0.3), wl, aw * 0.65, 3)
    if o.get("cuffs"):
        c = lerp(el, wl, 0.85)
        s.shape(limb_path([lerp(el, wl, 0.72), wl], [aw * 0.95, aw * 0.8], cap=False), "#c9a227")
    sr, er_, wr = F.p(BASE["sh_r" + fem]), F.p(BASE["el_r"]), F.p(BASE["wr_r"])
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


# ------------------------------------------------------------------ appearance parts
# An appearance record = race + sex + one pick from each list below. The same
# records can drive character creation and a random NPC generator.

HAIR = {   # name: (front, back) in head units; back hair is drawn behind the body
    "shaved": (None, None),
    "crop": ([(-44, -30), (-40, -64), (0, -80), (40, -64), (44, -30), (30, -56), (0, -60), (-30, -56)], None),
    "undercut": ([(-44, -26), (-40, -62), (-10, -84), (30, -90), (60, -70), (64, -40), (46, -30), (30, -56), (-10, -62), (-30, -40)], None),
    "spiky": ([(-44, -24), (-60, -60), (-30, -66), (-30, -104), (0, -76), (14, -112), (24, -72), (56, -90), (44, -54), (60, -36), (44, -24), (24, -54), (0, -46), (-24, -54)], None),
    "slick": ([(-44, -26), (-42, -66), (-10, -82), (40, -74), (52, -40), (44, -28), (30, -58), (-20, -62)], [(-48, -40), (48, -40), (52, 24), (-52, 24)]),
    "mohawk": ([(-10, -66), (-14, -110), (0, -134), (14, -112), (12, -66)], None),
    "topknot": ([(-44, -30), (-40, -64), (0, -80), (40, -64), (44, -30), (30, -56), (0, -60), (-30, -56)], [(-12, -66), (-24, -96), (0, -116), (24, -96), (12, -66)]),
    "bob": ([(-44, -20), (-46, -60), (-10, -80), (30, -78), (50, -56), (48, -14), (36, -40), (10, -54), (-20, -50), (-30, -30)], [(-48, -40), (48, -40), (56, 30), (40, 40), (-40, 40), (-56, 30)]),
    "ponytail": ([(-44, -30), (-40, -64), (0, -80), (40, -64), (44, -30), (30, -56), (0, -60), (-30, -56)], [(30, -60), (60, -50), (84, 30), (74, 140), (52, 130), (56, 30), (30, -20)]),
    "long": ([(-46, -20), (-44, -66), (0, -82), (44, -66), (46, -10), (30, -50), (0, -56), (-30, -50)], [(-50, -40), (50, -40), (64, 60), (56, 200), (20, 160), (0, 210), (-20, 160), (-56, 200), (-64, 60)]),
    "bangs_long": ([(-46, -20), (-44, -66), (0, -82), (44, -66), (46, -10), (34, -30), (24, -52), (12, -26), (0, -54), (-12, -24), (-26, -52), (-34, -28)],
                   [(-50, -40), (50, -40), (60, 80), (56, 220), (24, 190), (0, 240), (-24, 190), (-56, 220), (-60, 80)]),
    "braid": ([(-40, -30), (-34, -66), (-14, -104), (6, -126), (22, -102), (40, -66), (42, -32), (14, -60), (-14, -60)],
              [(-8, -100), (30, -80), (60, 0), (74, 120), (60, 240), (40, 250), (44, 120), (30, 10), (0, -60)]),
    "side_braids": ([(-44, -24), (-40, -66), (0, -80), (40, -66), (44, -24), (56, 40), (48, 100), (36, 40), (30, -50), (-30, -50), (-36, 40), (-48, 100), (-56, 40)], None),
}
FACES = {
    "oval": dict(jaw=0.92, cheek=1.0, chin=10),
    "narrow": dict(jaw=0.82, cheek=0.92, chin=7, face_len=1.06),
    "square": dict(jaw=1.14, cheek=1.04, chin=20),
    "round": dict(jaw=1.06, cheek=1.1, chin=16, face_len=0.94),
    "long": dict(jaw=0.9, cheek=0.94, chin=10, face_len=1.14),
    "heart": dict(jaw=0.84, cheek=1.08, chin=5),
}
BUILDS = {   # (width, limb thickness, extras)
    "slim": (0.88, 0.86, {}),
    "average": (1.0, 1.0, {}),
    "athletic": (1.06, 1.14, {}),
    "heavy": (1.16, 1.16, {"gut": True}),
}
HEIGHTS = {"short": 0.94, "average": 1.0, "tall": 1.06}
MOUTHS = ["smirk", "flat", "grin"]

# Per race: the race parts every member has, the sex-specific frame (width,
# height, limb thickness) and defaults, and the palettes a look is picked from.
# Drafts: tune freely.
RACES = {
    "hume": dict(label="Hume", common=dict(ears="human"),
                 m=dict(frame=(1.0, 1.0, 1.0), hair_style="undercut", face="square", scar=True, stubble=True, wraps=True, tattoo="#2a2a3a"),
                 f=dict(frame=(0.94, 0.93, 0.9), hair_style="ponytail", face="oval", wraps=True),
                 skins=["#d9a77f", "#f1cfb0", "#b9804f", "#8a5a3a", "#5e3a26"], hairs=["#3a2a22", "#1e1a18", "#7a4a22", "#c98a3e", "#d9c27a", "#9a3a2a"],
                 irises=["#5a7a3a", "#3a5a8a", "#5a3a22", "#7a7a7a"], styles=["undercut", "crop", "spiky", "slick", "mohawk", "ponytail", "bob", "long", "shaved"]),
    "elvarian": dict(label="Elvarian", common=dict(ears="elf", mouth="flat"),
                     m=dict(frame=(0.88, 1.1, 0.9), hair_style="slick", face="long", tattoo="#3a6a3a"),
                     f=dict(frame=(0.84, 1.05, 0.86), hair_style="braid", face="heart", tattoo="#3a6a3a"),
                     skins=["#ecd2b6", "#d8b896", "#c4c8a4", "#8a6a52"], hairs=["#d9cf9a", "#f0ecdc", "#3a2a22", "#5a7a3a", "#c94a2a"],
                     irises=["#3a8a6a", "#7a9ac4", "#c9a227", "#8a5ab0"], styles=["braid", "slick", "long", "topknot", "mohawk", "bob"]),
    "ursari": dict(label="Ursari", common=dict(muzzle="bear", ears="bear", claws=True, arm_fur=True, tail="stub", neck=1.6),
                   m=dict(frame=(1.4, 1.14, 1.2), head_k=1.32, hand=78),
                   f=dict(frame=(1.28, 1.06, 1.1), head_k=1.26, hand=72),
                   furs=["#7a5536", "#4a3426", "#b08a5a", "#3a3434", "#ddd6c6"], irises=["#3a2a1a", "#5a3a1a", "#2a3a5a"]),
    "lycan": dict(label="Lycan", common=dict(muzzle="wolf", ears="wolf", mane=True, claws=True, hand_kind="claw", arm_fur=True, tail="wolf", tilt=6, head_dx=8, wraps=True),
                  m=dict(frame=(1.06, 1.08, 1.06)), f=dict(frame=(0.96, 1.02, 0.94)),
                  furs=["#8a8c94", "#5a4a3e", "#c9c2b0", "#2e2e34", "#9a6a3a"], irises=["#f2c230", "#94b83a", "#7ab0e0", "#c94a2a"]),
    "felis": dict(label="Felis", common=dict(ears="cat", slit=True, whiskers=True, tail="cat", tilt=-8, eye_shape="upturned"),
                  m=dict(frame=(0.94, 0.97, 0.92), hair_style="spiky", face="oval"),
                  f=dict(frame=(0.88, 0.91, 0.86), hair_style="bob", face="heart"),
                  skins=["#e2b48c", "#f1cfb0", "#b9804f", "#8a5a3a"], hairs=["#c98a3e", "#2a2226", "#e8e0d0", "#8a8c94", "#5a3a22"],
                  irises=["#94b83a", "#f2c230", "#7ab0e0"], styles=["bob", "spiky", "crop", "ponytail", "long", "mohawk"]),
    "kitsune": dict(label="Kitsune", common=dict(ears="fox", tail="fox", fox_mask=True, tilt=8, eye_shape="upturned"),
                    m=dict(frame=(0.92, 0.98, 0.9), hair_style="slick", face="narrow"),
                    f=dict(frame=(0.86, 0.92, 0.84), hair_style="long", face="heart"),
                    skins=["#f0d6bd", "#e2b48c", "#c49a74"], hairs=["#d86a2a", "#f0ecdc", "#2a2226", "#b8b8c4"],
                    irises=["#b3262d", "#f2c230", "#8a5ab0"], styles=["long", "slick", "topknot", "bob", "ponytail"]),
    "durgar": dict(label="Durgar", common=dict(goggles=True, mouth="flat", wraps=True, neck=1.4),
                   m=dict(frame=(1.3, 0.72, 1.3), head_k=1.2, hand=80, beard=True, hair_style="mohawk", face="square"),
                   f=dict(frame=(1.2, 0.68, 1.2), head_k=1.16, hand=72, hair_style="side_braids", face="round"),
                   skins=["#c98e6a", "#e0b090", "#9a6a4a", "#6a4a36"], hairs=["#9a4a22", "#2a2226", "#c9b28a", "#7a7a7a", "#d86a2a"],
                   irises=["#3a5a8a", "#5a3a22", "#5a7a3a"], styles=["mohawk", "crop", "side_braids", "topknot", "shaved"]),
    "drakoan": dict(label="Drakoan", common=dict(slit=True, horns="#e8dfc9", tail="dragon", claws=True, fang=True, embers=True),
                    m=dict(frame=(1.2, 1.16, 1.14), hair_style="spiky", face="square", head_k=1.18),
                    f=dict(frame=(1.06, 1.1, 1.0), hair_style="spiky", face="oval"),
                    skins=["#c8553a", "#3a6a4a", "#34343e", "#b8902a", "#6a3a8a"], hairs=["#2a2226", "#e8dfc9", "#b3262d"],
                    irises=["#f2c230", "#f2803a", "#94b83a"], styles=["spiky", "mohawk", "crop", "long", "slick"]),
    "djinn": dict(label="Djinn", common=dict(glow=True, float=True, smoke_knot=True, cuffs=True, mouth="grin", tilt=-6),
                  m=dict(frame=(1.12, 1.08, 1.06), hair_style="shaved", face="square"),
                  f=dict(frame=(1.0, 1.02, 0.94), hair_style="long", face="oval"),
                  skins=["#5a7fc4", "#c45a5a", "#4aa88a", "#8a5ac4"], hairs=["#2a2a5a", "#f0ecdc", "#2a2226"],
                  irises=["#f2e26a", "#ffffff", "#7fe0c8"], styles=["shaved", "long", "topknot", "ponytail"]),
    "dhampyr": dict(label="Dhampyr", common=dict(eye_ring="#5a4a6a", fang=True, choker=True, tilt=6, hand_kind="claw", mouth="smirk", eye_shape="droopy"),
                    m=dict(frame=(0.92, 1.08, 0.9), hair_style="slick", face="long"),
                    f=dict(frame=(0.86, 1.04, 0.86), hair_style="bangs_long", face="narrow"),
                    skins=["#dcd6e2", "#c8c0d0", "#b8a8b0", "#8a7a86"], hairs=["#1e1a24", "#e8e8f0", "#6a1a2a", "#4a3a5a"],
                    irises=["#b3262d", "#c9a227", "#8a5ab0"], styles=["bangs_long", "slick", "long", "bob", "undercut"]),
}


# Anime render layer: smooth flesh, bowed edges, slender limbs, anime hands
# and feet, finer ink (tools/art/anime_style.py). Enemies keep the blocky style.
import anime_style as A  # noqa: E402
A.install(vars(E))
A.install(globals())
foot_hero = A.foot


def lighter(c, k=1.4):
    return darker(c, k)


def options(race, sex, look=None):
    """Turn race + sex + an appearance record into drawing options."""
    R = RACES[race]
    o = dict(R["common"])
    o.update(R[sex])
    o["sex"] = sex
    look = dict(look or {})
    if "furs" in R:   # beast races: fur is the skin
        fur = look.get("skin", R["furs"][0])
        o.update(skin=fur, fur=fur, muzzle_col=lighter(fur, 1.45), ear_inner=lighter(fur, 1.45), hair=darker(fur, 0.7))
        if race == "ursari":
            o["belly"] = lighter(fur, 1.25)
        o["iris"] = look.get("iris", R["irises"][0])
    else:
        o["skin"] = look.get("skin", R["skins"][0])
        o["hair"] = look.get("hair", R["hairs"][0])
        o["iris"] = look.get("iris", R["irises"][0])
        if race in ("felis", "kitsune"):
            o["fur"] = o["hair"]
            o["tail_col"] = o["hair"]
            o["ear_inner"] = "#e8a0a0" if race == "felis" else "#f4efdc"
        if race == "drakoan":
            o["fur"] = o["skin"]
            o["tail_col"] = o["skin"]
            o["scales"] = darker(o["skin"], 0.65)
            o["belly"] = lighter(o["skin"], 1.35)
        if race == "djinn":
            o["smoke"] = lighter(o["skin"], 1.5)
        style = look.get("hair_style", o.get("hair_style"))
        front, back = HAIR.get(style, (None, None))
        o["hair_front"], o["hair_back"] = front, back
        o.update(FACES[look.get("face", o.get("face", "oval"))])
    if "eye_shape" in look:
        o["eye_shape"] = look["eye_shape"]
    if "mouth" in look:
        o["mouth"] = look["mouth"]
    bsx, blimb, extra = BUILDS[look.get("build", "average")]
    o["build_sx"], o["build_limb"] = bsx, blimb
    o.update(extra)
    o["height"] = HEIGHTS[look.get("height", "average")]
    k0 = o.get("head_k", 1.15)
    o["head_k"] = k0 * HEAD_SCALE
    o["head_dy"] = o.get("head_dy", 0) - 60 * (o["head_k"] - k0)   # keep the chin on the neck
    o["hand"] = o.get("hand", 64) * HAND_SIZE / 64.0
    o["foot_L"] = FOOT_L
    return o


def random_look(race, sex, rng):
    """What an NPC generator would roll."""
    R = RACES[race]
    look = {"build": rng.choice(list(BUILDS)), "height": rng.choice(list(HEIGHTS)), "iris": rng.choice(R["irises"]),
            "eye_shape": rng.choice(list(EYE_SHAPES)), "mouth": rng.choice(MOUTHS)}
    if "furs" in R:
        look["skin"] = rng.choice(R["furs"])
    else:
        look.update(skin=rng.choice(R["skins"]), hair=rng.choice(R["hairs"]), hair_style=rng.choice(R["styles"]), face=rng.choice(list(FACES)))
    return look


# ------------------------------------------------------------------ sheets

def _font(size):
    from PIL import ImageFont
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    try:
        return ImageFont.truetype(os.path.join(root, "assets/fonts/MostWasted.ttf"), size)
    except OSError:
        return ImageFont.load_default()


def grid(dirpath, names, labels, cols, out_name, h=520, groups=1):
    """Paste PNGs at one shared scale (so heights compare), bottoms aligned.
    groups > 1 puts that many figures in one labelled cell (male + female)."""
    from PIL import Image, ImageDraw
    ims = [Image.open(os.path.join(dirpath, n + ".png")) for n in names]
    f = h / max(i.height for i in ims)
    ims = [i.resize((max(1, int(i.width * f)), max(1, int(i.height * f)))) for i in ims]
    cells = [ims[i:i + groups] for i in range(0, len(ims), groups)]
    cw = max(sum(im.width for im in c) + 10 * (len(c) - 1) for c in cells) + 30
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * cols + 20, (h + 70) * rows + 20), (26, 21, 32, 255))
    d = ImageDraw.Draw(sheet)
    font = _font(34)
    for i, c in enumerate(cells):
        x = 20 + (i % cols) * cw
        y = 20 + (i // cols) * (h + 70)
        d.rectangle([x - 6, y - 6, x + cw - 14, y + h + 56], fill=(42, 34, 48, 255))
        total = sum(im.width for im in c) + 10 * (len(c) - 1)
        xx = x + (cw - 20 - total) // 2
        for im in c:
            sheet.paste(im, (xx, y + h - im.height), im)
            xx += im.width + 10
        d.text((x + 8, y + h + 8), labels[i], font=font, fill=(223, 162, 38, 255))
    out = os.path.join(dirpath, out_name)
    sheet.save(out)
    print("sheet", out)


def write(out, name, o):
    with open(os.path.join(out, name + ".svg"), "w") as f:
        f.write(hero(name, o).svg())


if __name__ == "__main__":
    import random
    out = sys.argv[1] if len(sys.argv) > 1 else "art_source/races/sketches"
    os.makedirs(out, exist_ok=True)
    if "--sheet" in sys.argv:
        names = ["race_%s_%s" % (r, sx) for r in RACES for sx in ("m", "f")]
        grid(out, names, [RACES[r]["label"] for r in RACES], 5, "race_sheet.png", h=560, groups=2)
        npcs = sorted(n[:-4] for n in os.listdir(out) if n.startswith("npc_") and n.endswith(".png") and n != "npc_sheet.png")
        if npcs:
            grid(out, npcs, [n.split("_")[1].capitalize() for n in npcs], 8, "npc_sheet.png", h=420)
        sys.exit(0)
    for r in RACES:
        for sx in ("m", "f"):
            write(out, "race_%s_%s" % (r, sx), options(r, sx))
    rng = random.Random(7)   # a few rolled NPCs, to show the generator idea
    for i in range(16):
        r = rng.choice(list(RACES))
        sx = rng.choice(("m", "f"))
        write(out, "npc_%s_%02d" % (r, i), options(r, sx, random_look(r, sx, rng)))
    print("svgs written to", out)
