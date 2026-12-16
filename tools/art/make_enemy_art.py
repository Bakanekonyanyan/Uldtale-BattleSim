#!/usr/bin/env python3
"""Inked enemy sprites in the style of the hand-drawn goblins
(assets/Images/enemies/goblin/): thick black outlines, flat colour with one
cel-shade tone (a lower-right crescent on every shape), scratchy texture marks.

    python3 tools/art/make_enemy_art.py OUT_DIR       # writes <race>_<class>.svg
    node tools/art/render_enemy_art.js OUT_DIR        # -> PNGs + contact sheet

Each figure is a posed skeleton (capsule limbs, mitten hands, big feet) plus a
head and props, drawn back to front. Placeholder art in the house style, meant
to be replaced or painted over by hand.
"""
import math
import os
import sys

INK = "#141014"
W, H = 600, 800
GROUND = 770


class Svg:
    def __init__(self):
        self.parts = []
        self.defs = []
        self.n = 0

    def _id(self):
        self.n += 1
        return "c%d" % self.n

    # A filled shape with a cel-shade crescent (lower right) and an ink outline.
    def shape(self, d, fill, shade=None, sw=5.5, light=(-12, -9), lines=None):
        shade = shade or darker(fill, 0.8)
        cid = self._id()
        self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
        inner = '<path d="%s" fill="%s"/>' % (d, shade)
        inner += '<path d="%s" fill="%s" transform="translate(%g %g)"/>' % (d, fill, light[0], light[1])
        if lines:
            inner += lines
        self.parts.append('<g clip-path="url(#%s)">%s</g>' % (cid, inner))
        self.parts.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linejoin="round" stroke-linecap="round"/>' % (d, INK, sw))

    def flat(self, d, fill, sw=5.0):
        self.parts.append('<path d="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (d, fill, INK, sw))

    def line(self, d, sw=3.0, col=INK):
        self.parts.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round"/>' % (d, col, sw))

    def glow(self, x, y, r, col):
        self.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" opacity="0.35"/>' % (x, y, r * 2.2, col))
        self.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="4"/>' % (x, y, r, col, INK))
        self.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#fff8d0"/>' % (x - r * 0.3, y - r * 0.3, r * 0.35))

    def svg(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs>%s</defs>%s</svg>'
                % (W, H, W, H, "".join(self.defs), "".join(self.parts)))


def darker(hexcol, k):
    h = hexcol.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return "#%02x%02x%02x" % (int(r * k), int(g * k), int(b * k))


def P(pts):
    return "M" + " L".join("%g %g" % p for p in pts) + " Z"


def smooth(pts, closed=True):
    """Catmull-Rom through points -> cubic path (soft organic outlines)."""
    n = len(pts)
    d = "M%g %g" % pts[0]
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0 = pts[(i - 1) % n] if closed or i > 0 else pts[i]
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if closed or i + 2 < n else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += " C%g %g %g %g %g %g" % (c1 + c2 + p2)
    return d + (" Z" if closed else "")


def capsule(a, b, wa, wb):
    """A tapered rod with round ends, as a polygon (props: clubs, staffs)."""
    return limb_path([a, b], [wa, wb])


def limb_path(pts, widths, cap=True):
    """One outline around a polyline (shoulder-elbow-hand): the sides are offset by
    the widths at each joint, with rounded ends. A whole arm or leg is one shape,
    like the inked goblins."""
    n = len(pts)
    left, right = [], []
    for i in range(n):
        if i == 0:
            dx, dy = pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]
        elif i == n - 1:
            dx, dy = pts[-1][0] - pts[-2][0], pts[-1][1] - pts[-2][1]
        else:
            dx, dy = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        L = math.hypot(dx, dy) or 1
        nx, ny = -dy / L, dx / L
        w = widths[i]
        left.append((pts[i][0] + nx * w, pts[i][1] + ny * w))
        right.append((pts[i][0] - nx * w, pts[i][1] - ny * w))
    def arc(c, w, a0, steps=6):
        # from angle a0, sweeping clockwise half a turn (around the end of the limb)
        return [(c[0] + math.cos(a0 - math.pi * k / steps) * w, c[1] + math.sin(a0 - math.pi * k / steps) * w) for k in range(1, steps)]
    d_end = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
    d_start = math.atan2(pts[1][1] - pts[0][1], pts[1][0] - pts[0][0])
    poly = left + (arc(pts[-1], widths[-1], d_end + math.pi / 2) if cap else []) + right[::-1] \
        + (arc(pts[0], widths[0], d_start - math.pi / 2) if cap else [])
    return P(poly)


def scratches(box, n, seed, col=INK, sw=2.2, length=14):
    """Short scratchy texture marks inside a box (x0, y0, x1, y1)."""
    import random
    r = random.Random(seed)
    out = ""
    for _ in range(n):
        x = r.uniform(box[0], box[2])
        y = r.uniform(box[1], box[3])
        a = r.uniform(-0.6, 0.6) + math.pi / 2
        l = r.uniform(length * 0.5, length)
        out += '<path d="M%g %g l%g %g" stroke="%s" stroke-width="%g" stroke-linecap="round"/>' % (
            x, y, math.cos(a) * l * 0.4, math.sin(a) * l, col, sw)
    return out


# ------------------------------------------------------------------ body parts

def arm(s, sh, el, ha, w, skin, fist=True, flip=False):
    # bicep bulge between shoulder and elbow, a knobbly elbow, forearm thick near the hand
    mid = ((sh[0] + el[0]) / 2, (sh[1] + el[1]) / 2)
    fore = ((el[0] * 0.4 + ha[0] * 0.6), (el[1] * 0.4 + ha[1] * 0.6))
    s.shape(limb_path([sh, mid, el, fore, ha], [w, w * 1.08, w * 0.72, w * 0.86, w * 0.66]), skin)
    s.line("M%g %g q%g %g %g %g" % (el[0] - w * 0.4, el[1] - w * 0.2, w * 0.3, w * 0.5, w * 0.7, w * 0.2), 2.6)
    hand(s, ha, w * 1.3, skin, flip)


def hand(s, c, r, skin, flip=False):
    """A big knobbly fist: a rounded mitt with knuckle creases and a thumb."""
    x, y = c
    f = -1 if flip else 1
    pts = [(x - r * 0.95 * f, y - r * 0.55), (x - r * 0.2 * f, y - r * 0.95), (x + r * 0.7 * f, y - r * 0.8),
           (x + r * 1.05 * f, y - r * 0.15), (x + r * 1.0 * f, y + r * 0.55), (x + r * 0.45 * f, y + r * 1.0),
           (x - r * 0.45 * f, y + r * 0.9), (x - r * 1.0 * f, y + r * 0.25)]
    s.shape(smooth(pts), skin)
    for k in range(3):
        ky = y - r * 0.3 + k * r * 0.42
        s.line("M%g %g q%g %g %g %g" % (x + r * 0.2 * f, ky, r * 0.45 * f, -r * 0.08, r * 0.82 * f, r * 0.02), 2.8)
    s.shape(smooth([(x - r * 0.75 * f, y - r * 0.2), (x - r * 0.45 * f, y - r * 0.85), (x + r * 0.15 * f, y - r * 1.05),
                    (x + r * 0.35 * f, y - r * 0.7), (x - r * 0.2 * f, y - r * 0.3)]), skin)


def leg(s, hip, kn, an, w, skin):
    thigh = ((hip[0] * 0.5 + kn[0] * 0.5), (hip[1] * 0.5 + kn[1] * 0.5))
    calf = ((kn[0] * 0.55 + an[0] * 0.45), (kn[1] * 0.55 + an[1] * 0.45))
    s.shape(limb_path([hip, thigh, kn, calf, an], [w, w * 1.02, w * 0.72, w * 0.82, w * 0.5]), skin)
    s.line("M%g %g q%g %g %g %g" % (kn[0] - w * 0.4, kn[1] - w * 0.1, w * 0.4, w * 0.35, w * 0.8, 0), 2.6)


def foot(s, an, size, skin, dirx=1):
    """A long bare foot: a rounded sole on the ground line and four knobbly toes."""
    x, y = an
    d = dirx
    sole = [(x - size * 0.5 * d, GROUND), (x - size * 0.58 * d, y + size * 0.05), (x - size * 0.2 * d, y - size * 0.28),
            (x + size * 0.35 * d, y - size * 0.12), (x + size * 0.85 * d, GROUND - size * 0.42),
            (x + size * 1.15 * d, GROUND - size * 0.2), (x + size * 1.1 * d, GROUND)]
    s.shape(smooth(sole), skin)
    for k in range(4):
        tx = x + (size * 0.72 + k * size * 0.15) * d
        tr = size * (0.15 - k * 0.012)
        s.shape(smooth([(tx - tr * d, GROUND), (tx - tr * 0.9 * d, GROUND - tr * 1.2), (tx + tr * 0.4 * d, GROUND - tr * 1.5),
                        (tx + tr * 1.05 * d, GROUND - tr * 0.6), (tx + tr * d, GROUND)]), skin, sw=4)
    s.line("M%g %g q%g %g %g %g" % (x - size * 0.1 * d, y + size * 0.1, size * 0.2 * d, size * 0.15, size * 0.45 * d, size * 0.08), 2.6)


def eye(s, x, y, r, iris, angry=True, lid=0.35):
    s.flat(smooth([(x - r, y), (x - r * 0.3, y - r * 0.75), (x + r, y - r * 0.2), (x + r * 0.6, y + r * 0.55), (x - r * 0.4, y + r * 0.6)]), "#f4efdc", 3.5)
    s.flat("M%g %g a%g %g 0 1 0 0.1 0" % (x + r * 0.1, y - r * 0.42, r * 0.42, r * 0.42), iris, 2.5)
    s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (x + r * 0.15, y, r * 0.17, INK))


def tusk(s, base, tip, w=9):
    s.flat(smooth([(base[0] - w, base[1]), (tip[0], tip[1]), (base[0] + w, base[1] + 2)]), "#efe6c6", 4)


# ------------------------------------------------------------------ props

def club(s, grip, top, w=22, col="#6b4a33", spikes=True):
    s.shape(capsule(grip, top, w * 0.45, w), col, lines=scratches((min(grip[0], top[0]) - w, min(grip[1], top[1]), max(grip[0], top[0]) + w, max(grip[1], top[1])), 26, 3, darker(col, 0.5)))
    if spikes:
        dx, dy = top[0] - grip[0], top[1] - grip[1]
        L = math.hypot(dx, dy)
        ux, uy = dx / L, dy / L
        nx, ny = -uy, ux
        for t, side in ((0.78, 1), (0.88, -1), (0.94, 1), (0.7, -1)):
            bx, by = grip[0] + dx * t + nx * w * 0.85 * side, grip[1] + dy * t + ny * w * 0.85 * side
            s.flat(P([(bx - ux * 7, by - uy * 7), (bx + nx * 18 * side, by + ny * 18 * side), (bx + ux * 7, by + uy * 7)]), "#b9b3a6", 3.5)


def axe(s, grip, top, blade_col="#9c9a94"):
    s.shape(capsule(grip, top, 8, 8), "#5b4030")
    x, y = top
    blade = [(x - 4, y - 10), (x + 52, y - 40), (x + 62, y + 4), (x + 50, y + 48), (x - 4, y + 22)]
    s.shape(smooth(blade[:1] + [(x + 40, y - 30)] + blade[1:4] + [(x + 30, y + 40)] + blade[4:]), blade_col)
    s.line("M%g %g q14 18 0 40" % (x + 50, y - 22), 3, darker(blade_col, 0.55))


def staff(s, grip_lo, top, col="#3d3530", gem=None, gem_col="#f2c230"):
    s.shape(capsule(grip_lo, top, 9, 12), col, lines=scratches((min(grip_lo[0], top[0]) - 15, top[1], max(grip_lo[0], top[0]) + 15, grip_lo[1]), 30, 9, darker(col, 0.55)))
    x, y = top
    knot = [(x - 26, y + 10), (x - 30, y - 30), (x - 6, y - 58), (x + 22, y - 44), (x + 28, y - 6), (x + 10, y + 16)]
    s.shape(smooth(knot), col)
    if gem:
        s.glow(x - 2, y - 22, 11, gem_col)


def shield(s, c, r, col="#6b4a33", rim="#8f8b82"):
    s.shape(smooth([(c[0] + r * math.cos(a), c[1] + r * math.sin(a) * 1.08) for a in [i * math.pi / 5 for i in range(10)]]), rim)
    s.shape(smooth([(c[0] + r * 0.8 * math.cos(a), c[1] + r * 0.86 * math.sin(a)) for a in [i * math.pi / 5 for i in range(10)]]), col,
            lines=scratches((c[0] - r, c[1] - r, c[0] + r, c[1] + r), 24, 11, darker(col, 0.5)))
    s.flat("M%g %g a14 14 0 1 0 0.1 0" % (c[0], c[1] - 14), rim, 4)


def skull(s, c, r=20):
    x, y = c
    s.shape(smooth([(x - r, y), (x - r * 0.9, y - r * 0.9), (x, y - r * 1.15), (x + r * 0.9, y - r * 0.9), (x + r, y), (x + r * 0.5, y + r * 0.9), (x - r * 0.5, y + r * 0.9)]), "#ece3c8")
    for ex in (-0.42, 0.42):
        s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (x + r * ex, y - r * 0.15, r * 0.28, r * 0.33, INK))
    s.line("M%g %g l0 %g M%g %g l0 %g" % (x - r * 0.2, y + r * 0.5, r * 0.35, x + r * 0.2, y + r * 0.5, r * 0.35), 3)


# ------------------------------------------------------------------ races

ORC = {"skin": "#8f7a92", "cloth": "#5c4a3c", "leather": "#6b4a33", "metal": "#8f8b82", "iris": "#e04a2a"}
TROLL = {"skin": "#5f9aa0", "cloth": "#4d5a3a", "leather": "#5e4636", "metal": "#7f8a8a", "iris": "#f2c230", "moss": "#5d7a2e"}


def orc_head(s, c, sc, pal, helm=False, hood=None, warpaint=False, topknot=True, mask=False):
    x, y = c
    k = sc
    skin = pal["skin"]
    # ears (pointed, swept back)
    for side in (-1, 1):
        s.shape(smooth([(x + side * 52 * k, y - 4 * k), (x + side * 100 * k, y - 34 * k), (x + side * 92 * k, y - 10 * k), (x + side * 58 * k, y + 18 * k)]), skin)
    if topknot and not helm and not hood:
        s.shape(smooth([(x - 14 * k, y - 62 * k), (x - 26 * k, y - 104 * k), (x + 8 * k, y - 128 * k), (x + 22 * k, y - 96 * k), (x + 14 * k, y - 60 * k)]), "#2a2226",
                lines=scratches((x - 30 * k, y - 130 * k, x + 30 * k, y - 60 * k), 10, 5, "#4a3e44"))
    # skull: broad, heavy jaw
    head = [(x - 56 * k, y - 20 * k), (x - 44 * k, y - 62 * k), (x, y - 74 * k), (x + 44 * k, y - 62 * k), (x + 58 * k, y - 18 * k),
            (x + 62 * k, y + 30 * k), (x + 40 * k, y + 62 * k), (x, y + 70 * k), (x - 40 * k, y + 62 * k), (x - 62 * k, y + 30 * k)]
    s.shape(smooth(head), skin)
    if warpaint:
        s.parts.append('<path d="M%g %g l%g %g l%g %g Z" fill="#b3262d" opacity="0.85"/>' % (x - 50 * k, y - 8 * k, 100 * k, 0, -50 * k, 26 * k))
    # brow ridge
    s.shape(smooth([(x - 50 * k, y - 22 * k), (x - 20 * k, y - 38 * k), (x, y - 26 * k), (x + 20 * k, y - 38 * k), (x + 50 * k, y - 22 * k), (x + 20 * k, y - 14 * k), (x - 20 * k, y - 14 * k)]), darker(skin, 0.88))
    if not mask:
        eye(s, x - 24 * k, y - 8 * k, 13 * k, pal["iris"])
        eye(s, x + 24 * k, y - 8 * k, 13 * k, pal["iris"])
        # snout nose
        s.shape(smooth([(x - 12 * k, y + 2 * k), (x, y - 8 * k), (x + 12 * k, y + 2 * k), (x + 14 * k, y + 20 * k), (x - 14 * k, y + 20 * k)]), darker(skin, 0.92))
        s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/><ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (
            x - 6 * k, y + 15 * k, 3.5 * k, 2.5 * k, INK, x + 6 * k, y + 15 * k, 3.5 * k, 2.5 * k, INK))
        # underbite mouth + tusks
        s.flat(smooth([(x - 34 * k, y + 36 * k), (x, y + 30 * k), (x + 34 * k, y + 36 * k), (x + 22 * k, y + 50 * k), (x - 22 * k, y + 50 * k)]), "#3a1d22", 4)
        tusk(s, (x - 22 * k, y + 44 * k), (x - 30 * k, y + 8 * k), 8 * k)
        tusk(s, (x + 22 * k, y + 44 * k), (x + 30 * k, y + 8 * k), 8 * k)
    else:
        skull(s, (x, y + 4 * k), 44 * k)
        s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/><circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (
            x - 18 * k, y - 3 * k, 5 * k, pal["iris"], x + 18 * k, y - 3 * k, 5 * k, pal["iris"]))
        tusk(s, (x - 26 * k, y + 50 * k), (x - 36 * k, y + 20 * k), 8 * k)
        tusk(s, (x + 26 * k, y + 50 * k), (x + 36 * k, y + 20 * k), 8 * k)
    if helm:
        s.shape(smooth([(x - 62 * k, y - 18 * k), (x - 52 * k, y - 66 * k), (x, y - 86 * k), (x + 52 * k, y - 66 * k), (x + 62 * k, y - 18 * k), (x, y - 30 * k)]), pal["metal"],
                lines=scratches((x - 60 * k, y - 86 * k, x + 60 * k, y - 20 * k), 14, 7, darker(pal["metal"], 0.55)))
        for hx in (-1, 1):
            s.flat(P([(x + hx * 40 * k, y - 66 * k), (x + hx * 70 * k, y - 112 * k), (x + hx * 54 * k, y - 58 * k)]), "#e8dfc9", 4)
    if hood:
        s.shape(smooth([(x - 78 * k, y + 50 * k), (x - 70 * k, y - 50 * k), (x - 20 * k, y - 104 * k), (x + 30 * k, y - 100 * k), (x + 74 * k, y - 46 * k), (x + 80 * k, y + 52 * k), (x + 50 * k, y - 20 * k), (x, y - 44 * k), (x - 50 * k, y - 20 * k)]), hood,
                lines=scratches((x - 80 * k, y - 100 * k, x + 80 * k, y + 50 * k), 18, 13, darker(hood, 0.55)))


def troll_head(s, c, sc, pal, mask=False, crown=None, hair=True):
    x, y = c
    k = sc
    skin = pal["skin"]
    if hair:
        s.shape(smooth([(x - 60 * k, y - 10 * k), (x - 70 * k, y - 70 * k), (x - 10 * k, y - 110 * k), (x + 50 * k, y - 92 * k), (x + 74 * k, y - 30 * k), (x + 70 * k, y + 40 * k), (x + 40 * k, y - 10 * k), (x - 40 * k, y - 10 * k), (x - 66 * k, y + 50 * k)]), pal["moss"],
                lines=scratches((x - 74 * k, y - 110 * k, x + 74 * k, y + 50 * k), 26, 21, darker(pal["moss"], 0.55)))
    for side in (-1, 1):   # long drooping ears
        s.shape(smooth([(x + side * 46 * k, y - 8 * k), (x + side * 96 * k, y + 6 * k), (x + side * 110 * k, y + 34 * k), (x + side * 56 * k, y + 20 * k)]), skin)
    head = [(x - 46 * k, y - 10 * k), (x - 36 * k, y - 56 * k), (x, y - 64 * k), (x + 36 * k, y - 56 * k), (x + 46 * k, y - 10 * k),
            (x + 54 * k, y + 40 * k), (x + 30 * k, y + 70 * k), (x, y + 74 * k), (x - 30 * k, y + 70 * k), (x - 54 * k, y + 40 * k)]
    s.shape(smooth(head), skin)
    if not mask:
        eye(s, x - 20 * k, y - 16 * k, 11 * k, pal["iris"])
        eye(s, x + 20 * k, y - 16 * k, 11 * k, pal["iris"])
        s.line("M%g %g l%g %g M%g %g l%g %g" % (x - 34 * k, y - 34 * k, 26 * k, 8 * k, x + 34 * k, y - 34 * k, -26 * k, 8 * k), 6)
        # big hooked nose hanging over the mouth
        s.shape(smooth([(x - 10 * k, y - 10 * k), (x + 8 * k, y - 12 * k), (x + 22 * k, y + 22 * k), (x + 26 * k, y + 50 * k), (x + 6 * k, y + 56 * k), (x - 6 * k, y + 36 * k)]), darker(skin, 0.95))
        s.shape(smooth([(x - 40 * k, y + 44 * k), (x - 10 * k, y + 52 * k), (x + 40 * k, y + 46 * k), (x + 28 * k, y + 64 * k), (x - 26 * k, y + 64 * k)]), "#2b1a20", sw=4)
        for tx in (-28, -14, 14, 30):
            s.flat(P([(x + tx * k - 5 * k, y + 50 * k), (x + tx * k, y + 40 * k), (x + tx * k + 5 * k, y + 50 * k)]), "#e6dcbc", 2.5)
    else:
        s.shape(smooth([(x - 44 * k, y - 50 * k), (x, y - 64 * k), (x + 44 * k, y - 50 * k), (x + 40 * k, y + 30 * k), (x, y + 64 * k), (x - 40 * k, y + 30 * k)]), "#e6dcbc",
                lines=scratches((x - 40 * k, y - 60 * k, x + 40 * k, y + 60 * k), 10, 31, "#a89c80"))
        for ex in (-1, 1):
            s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (x + ex * 18 * k, y - 12 * k, 11 * k, 14 * k, INK))
            s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (x + ex * 18 * k, y - 12 * k, 4 * k, pal["iris"]))
        s.line("M%g %g l0 %g M%g %g l0 %g M%g %g l0 %g" % (x - 12 * k, y + 28 * k, 18 * k, x, y + 30 * k, 18 * k, x + 12 * k, y + 28 * k, 18 * k), 3)
        for hx in (-1, 1):   # antler-like horns
            s.shape(smooth([(x + hx * 30 * k, y - 52 * k), (x + hx * 70 * k, y - 110 * k), (x + hx * 92 * k, y - 120 * k), (x + hx * 64 * k, y - 96 * k), (x + hx * 44 * k, y - 46 * k)]), "#d9cfb2")
    if crown:
        s.shape(smooth([(x - 50 * k, y - 46 * k), (x - 30 * k, y - 84 * k), (x, y - 70 * k), (x + 30 * k, y - 88 * k), (x + 52 * k, y - 44 * k), (x, y - 56 * k)]), crown)


# ------------------------------------------------------------------ torsos and clothing

def torso(s, pts, skin, lines=""):
    s.shape(smooth(pts), skin, lines=lines)


def loincloth(s, top_l, top_r, depth, col, seed):
    (x0, y0), (x1, y1) = top_l, top_r
    pts = [(x0, y0), (x1, y1)]
    n = 7
    for i in range(n, -1, -1):
        t = i / n
        jag = depth * (0.75 + 0.25 * ((i * 37 + seed) % 5) / 4)
        pts.append((x0 + (x1 - x0) * t + (6 if i % 2 else -6), y0 + jag + (14 if i % 2 else 0)))
    s.shape(P(pts), col, lines=scratches((x0, y0, x1, y0 + depth), 22, seed, darker(col, 0.5)))
    s.shape(capsule((x0 - 4, y0 + 4), (x1 + 4, y1 + 4), 10, 10), darker(col, 0.8))


def fur_vest(s, pts, col, seed):
    s.shape(smooth(pts), col, lines=scratches((min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts)), 46, seed, darker(col, 0.5), 2.4, 18))


def robe(s, pts, col, seed, trim=None):
    s.shape(smooth(pts), col, lines=scratches((min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts)), 40, seed, darker(col, 0.55), 2.4, 20))
    if trim:
        s.line(smooth(pts[len(pts) // 2 - 2: len(pts) // 2 + 2], closed=False), 7, trim)


def muscle_lines(s, cx, top, w):
    s.line("M%g %g q%g %g %g %g" % (cx - w * 0.45, top + 30, w * 0.2, 26, w * 0.45, 22), 3)
    s.line("M%g %g q%g %g %g %g" % (cx + w * 0.45, top + 30, -w * 0.2, 26, -w * 0.45, 22), 3)
    for i in range(3):
        y = top + 90 + i * 30
        s.line("M%g %g l%g 0 M%g %g l%g 0" % (cx - w * 0.22, y, w * 0.15, cx + w * 0.07, y, w * 0.15), 2.6)
    s.line("M%g %g l0 %g" % (cx, top + 70, 110), 2.6)


# ------------------------------------------------------------------ figures

def orc_brute():
    """Hulking, hunched, dragging a spiked club."""
    s, p = Svg(), ORC
    sk = p["skin"]
    arm(s, (220, 300), (160, 395), (178, 492), 34, sk)                       # back arm hangs
    leg(s, (258, 520), (192, 612), (205, 700), 44, sk)
    foot(s, (205, 705), 74, sk, -1)
    torso(s, [(205, 290), (262, 250), (348, 244), (412, 282), (446, 372), (414, 470), (372, 536), (246, 540), (208, 470), (180, 372)], sk)
    muscle_lines(s, 312, 262, 160)
    s.shape(limb_path([(200, 300), (300, 330), (418, 300)], [11, 11, 11], cap=False), p["leather"])
    s.shape(limb_path([(236, 282), (300, 400), (372, 524)], [9, 9, 9], cap=False), p["leather"])
    loincloth(s, (228, 510), (386, 510), 122, p["cloth"], 4)
    leg(s, (352, 520), (424, 608), (408, 700), 44, sk)
    foot(s, (408, 705), 74, sk, 1)
    orc_head(s, (300, 208), 1.25, p, warpaint=True)
    club(s, (452, 482), (540, 712), 30)                                         # dragged club
    s.shape(smooth([(372, 266), (420, 238), (474, 268), (466, 322), (410, 322)]), p["metal"], lines=scratches((372, 238, 474, 322), 12, 2, darker(p["metal"], 0.5)))
    for sx in (392, 420, 448):   # pauldron spikes
        s.flat(P([(sx - 8, 250 + (sx - 392) * 0.3), (sx + 2, 214), (sx + 10, 252)]), "#d8d2c4", 3.5)
    arm(s, (408, 300), (462, 392), (452, 482), 36, sk, flip=True)
    return s


def orc_minion():
    """A grunt in a leather jerkin and horned helm, shield up, axe ready."""
    s, p = Svg(), ORC
    sk = p["skin"]
    axe(s, (418, 540), (448, 300))
    arm(s, (366, 328), (420, 400), (424, 470), 23, sk, flip=True)            # axe arm behind
    leg(s, (270, 530), (214, 620), (226, 702), 29, sk)
    foot(s, (226, 706), 56, sk, -1)
    torso(s, [(238, 318), (300, 296), (366, 312), (386, 404), (362, 540), (252, 542), (228, 404)], sk)
    s.shape(P([(232, 322), (300, 304), (372, 320), (390, 420), (366, 506), (246, 506), (224, 420)]), p["leather"],
            lines=scratches((224, 304, 390, 506), 34, 17, darker(p["leather"], 0.5)))
    for yy in (366, 410, 454):
        s.line("M%g %g l124 4" % (244, yy), 3, darker(p["leather"], 0.45))
    loincloth(s, (244, 500), (368, 500), 84, p["cloth"], 8)
    leg(s, (338, 530), (392, 618), (378, 702), 29, sk)
    foot(s, (378, 706), 56, sk, 1)
    orc_head(s, (292, 236), 1.02, p, helm=True, topknot=False)
    arm(s, (240, 330), (200, 400), (214, 452), 23, sk)
    shield(s, (206, 452), 66)
    return s


def orc_mage():
    """A war-shaman in a red robe with a bone charm, fire in one hand."""
    s, p = Svg(), ORC
    sk = p["skin"]
    staff(s, (168, 744), (196, 226), gem=True, gem_col="#ff7a2a")
    arm(s, (246, 336), (204, 404), (194, 440), 22, sk)
    robe(s, [(240, 312), (300, 292), (364, 312), (388, 424), (418, 600), (436, 744), (330, 732), (270, 752), (178, 742), (192, 600), (220, 424)], "#6b2a2a", 27, trim="#dfa226")
    s.line("M178 742 l16 -24 l12 22 l18 -28 l14 26 l20 -22 l14 18 l18 -26 l16 24 l22 -20 l14 22", 4)
    s.line("M250 340 q52 28 106 0", 3)
    for i in range(6):   # bone charms on a cord
        s.flat("M%g %g l6 18 l-12 0 Z" % (260 + i * 17, 348 + (2.5 - abs(i - 2.5)) * 5), "#ece3c8", 2.5)
    orc_head(s, (304, 226), 1.07, p, topknot=True)
    s.parts.append('<path d="M262 220 l18 8 M286 202 l0 18 M320 202 l0 18 M346 220 l-18 8" stroke="#f2c230" stroke-width="5" stroke-linecap="round"/>')
    arm(s, (360, 332), (424, 316), (446, 250), 22, sk, flip=True)
    s.flat(smooth([(434, 236), (424, 196), (444, 150), (450, 188), (468, 160), (476, 204), (460, 240)]), "#ff7a2a", 4)
    s.flat(smooth([(442, 232), (440, 206), (452, 182), (460, 210), (454, 232)]), "#f2c230", 3)
    return s


def orc_hexer():
    """Hooded, skull-masked, with a totem of skull and candle."""
    s, p = Svg(), ORC
    sk = p["skin"]
    staff(s, (436, 744), (446, 250), col="#4a3a2a")
    skull(s, (454, 302), 22)
    s.flat("M438 236 l0 -34 l18 0 l0 34 Z", "#e8dfc9", 3.5)
    s.flat(smooth([(447, 200), (440, 184), (448, 166), (455, 184)]), "#94b83a", 3)
    arm(s, (364, 344), (416, 416), (440, 470), 21, sk, flip=True)
    robe(s, [(232, 322), (300, 302), (370, 322), (394, 444), (426, 600), (432, 744), (320, 736), (250, 752), (164, 742), (176, 600), (210, 444)], "#2e2838", 41)
    s.line("M166 742 l14 -22 l12 22 l16 -26 l14 26 l18 -20 l12 20 l16 -24 l14 22 l20 -18 l14 20 l16 -26 l12 24", 4)
    arm(s, (240, 344), (196, 420), (224, 474), 21, sk)
    s.flat(smooth([(216, 478), (226, 430), (246, 468)]), "#6b3a7d", 3)
    orc_head(s, (300, 226), 1.07, p, hood="#3a2148", mask=True, topknot=False)
    return s


def troll_brute():
    """Huge, long-armed, knuckles near the ground, a tree-trunk club."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    arm(s, (204, 300), (124, 430), (132, 572), 38, sk)
    leg(s, (252, 534), (190, 620), (206, 700), 48, sk)
    foot(s, (206, 705), 82, sk, -1)
    torso(s, [(198, 294), (276, 246), (360, 248), (424, 286), (448, 386), (418, 500), (372, 552), (240, 552), (202, 500), (172, 386)], sk,
          lines=scratches((180, 260, 430, 540), 18, 61, darker(sk, 0.6), 2.2, 10))
    s.shape(smooth([(222, 424), (306, 404), (394, 430), (398, 520), (306, 548), (214, 520)]), darker(sk, 1.1))
    loincloth(s, (226, 522), (388, 522), 118, p["leather"], 12)
    leg(s, (358, 534), (430, 620), (410, 700), 48, sk)
    foot(s, (410, 705), 82, sk, 1)
    s.shape(smooth([(156, 304), (186, 252), (252, 246), (266, 302), (212, 334)]), "#8a8a80", lines=scratches((156, 246, 266, 334), 12, 63, "#5e5e56"))
    s.shape(smooth([(166, 272), (198, 248), (252, 244), (242, 264), (198, 272)]), p["moss"])
    troll_head(s, (296, 204), 1.19, p)
    club(s, (462, 560), (548, 250), 36, col="#5b4636", spikes=False)
    s.shape(smooth([(522, 270), (556, 228), (584, 252), (566, 296)]), p["moss"])
    arm(s, (414, 304), (476, 424), (462, 548), 38, sk, flip=True)
    return s


def troll_minion():
    """A lanky young troll hefting a rock."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    arm(s, (252, 324), (196, 424), (202, 528), 22, sk)
    leg(s, (276, 540), (220, 630), (238, 702), 27, sk)
    foot(s, (238, 706), 62, sk, -1)
    torso(s, [(250, 304), (310, 288), (370, 308), (388, 420), (366, 552), (262, 552), (238, 420)], sk,
          lines=scratches((240, 292, 388, 540), 10, 71, darker(sk, 0.6), 2.2, 10))
    s.line("M270 362 q40 16 82 0 M272 394 q38 14 78 0 M276 426 q34 12 70 0", 3)
    loincloth(s, (256, 522), (372, 522), 82, p["cloth"], 14)
    leg(s, (346, 540), (398, 628), (382, 702), 27, sk)
    foot(s, (382, 706), 62, sk, 1)
    troll_head(s, (302, 228), 1, p, hair=True)
    s.shape(smooth([(404, 236), (446, 204), (494, 222), (500, 274), (456, 294), (410, 280)]), "#8a8a80", lines=scratches((404, 204, 500, 294), 14, 73, "#5e5e56"))
    arm(s, (370, 322), (436, 340), (452, 288), 22, sk, flip=True)
    return s


def troll_mage():
    """An old troll sage: moss beard, gold circlet, glowing runes."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    staff(s, (166, 744), (186, 236), col="#4a3a2a", gem=True, gem_col="#7fe0c8")
    s.shape(smooth([(156, 246), (186, 214), (218, 236), (202, 266)]), p["moss"])
    arm(s, (244, 342), (206, 410), (194, 440), 24, sk)
    robe(s, [(236, 320), (300, 296), (368, 320), (392, 432), (420, 600), (434, 744), (330, 732), (270, 752), (174, 742), (186, 600), (212, 432)], "#3d5a4a", 81, trim="#7fe0c8")
    s.line("M176 742 l16 -22 l12 20 l18 -26 l14 24 l20 -20 l14 18 l18 -24 l16 22 l22 -20 l14 20", 4)
    for rx, ry in [(270, 472), (332, 522), (288, 602), (350, 662)]:
        s.parts.append('<path d="M%g %g l8 -16 l8 16 M%g %g l16 0" stroke="#7fe0c8" stroke-width="4" fill="none" stroke-linecap="round"/>' % (rx, ry, rx, ry - 8))
    troll_head(s, (300, 220), 1.07, p, hair=True, crown="#c9a227")
    s.shape(smooth([(262, 290), (300, 304), (342, 290), (336, 364), (302, 416), (268, 364)]), "#cfd6c0", lines=scratches((262, 290, 342, 416), 16, 83, "#8e9a80"))
    arm(s, (366, 342), (424, 404), (424, 466), 24, sk, flip=True)
    s.glow(430, 500, 12, "#7fe0c8")
    return s


def troll_hexer():
    """Bone-masked, antlered, fetishes swinging, a green hex in hand."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    arm(s, (242, 332), (186, 414), (168, 484), 22, sk)
    for i in range(4):
        s.line("M%g %g l0 %g" % (158 + i * 10, 498, 30 + i * 8), 2.5)
        s.flat("M%g %g a6 6 0 1 0 0.1 0" % (158 + i * 10, 534 + i * 8), ["#e6dcbc", "#b3262d", "#94b83a", "#dfa226"][i], 2.5)
    leg(s, (272, 540), (218, 630), (234, 702), 28, sk)
    foot(s, (234, 706), 62, sk, -1)
    torso(s, [(240, 312), (305, 294), (372, 314), (390, 420), (370, 552), (258, 552), (232, 420)], sk)
    fur_vest(s, [(230, 314), (305, 298), (382, 316), (396, 432), (374, 522), (332, 472), (290, 472), (250, 522), (224, 432)], "#4a3a30", 91)
    for i in range(5):
        s.flat("M%g %g l5 16 l-10 0 Z" % (272 + i * 16, 338 - abs(2 - i) * 4), "#e6dcbc", 2.5)
    loincloth(s, (252, 522), (374, 522), 82, p["leather"], 16)
    leg(s, (346, 540), (398, 628), (382, 702), 28, sk)
    foot(s, (382, 706), 62, sk, 1)
    troll_head(s, (304, 224), 1.07, p, mask=True, hair=True)
    arm(s, (372, 332), (428, 384), (444, 328), 22, sk, flip=True)
    s.glow(456, 296, 14, "#94b83a")
    return s


FIGURES = {
    "orc_brute": orc_brute, "orc_minion": orc_minion, "orc_mage": orc_mage, "orc_hexer": orc_hexer,
    "troll_brute": troll_brute, "troll_minion": troll_minion, "troll_mage": troll_mage, "troll_hexer": troll_hexer,
}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "art_source/enemies/svg"
    os.makedirs(out, exist_ok=True)
    for name, fn in FIGURES.items():
        with open(os.path.join(out, name + ".svg"), "w") as f:
            f.write(fn().svg())
        print("svg", name)
