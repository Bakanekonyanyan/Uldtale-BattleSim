#!/usr/bin/env python3
"""Pose and design sketches for orc, troll and fairy enemies, in the style of the
hand-drawn goblins (art_source/enemies/goblin/): thick ink outlines, flat colour
with one cel-shade tone, scratchy hatching.

    python3 tools/art/make_enemy_art.py OUT_DIR       # writes <race>_<class>.svg
    node tools/art/render_enemy_art.js OUT_DIR --sheet OUT_DIR/sheet.png

These are starting points to paint over by hand, not final art. What they copy
from the goblins:
  * a strong, asymmetric line of action: leaning, crouching, sprawling, one leg up
  * the head pushed forward and low, at or below the shoulder line
  * angular limbs: straight segments, sharp elbows and knees, forearms and shins
    thicker than the upper arm and thigh
  * hands about the size of the head (blocky knuckles or long clawed fingers)
  * long, flat, splayed feet with clawed toes
  * open silhouettes (space between the limbs) and ragged edges
"""
import math
import os
import random
import sys

INK = "#141014"
W, H = 800, 800
GROUND = 772
CLAW = "#2a2228"
HAND_SCALE = 1.3   # goblin hands are about head-sized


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
        self.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" opacity="0.3"/>' % (x, y, r * 2.4, col))
        self.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="4"/>' % (x, y, r, col, INK))
        self.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#fff8d0"/>' % (x - r * 0.3, y - r * 0.3, r * 0.35))

    def group(self, tf):
        self.parts.append('<g transform="%s">' % tf)

    def end(self):
        self.parts.append('</g>')

    def svg(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs>%s</defs>%s</svg>'
                % (W, H, W, H, "".join(self.defs), "".join(self.parts)))


def darker(hexcol, k):
    h = hexcol.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return "#%02x%02x%02x" % (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)))


def P(pts):
    return "M" + " L".join("%g %g" % p for p in pts) + " Z"


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def local(o, ang, pts, mirror=1):
    """Local (x along ang, y across) -> world points around origin o."""
    c, s_ = math.cos(ang), math.sin(ang)
    return [(o[0] + x * c - y * mirror * s_, o[1] + x * s_ + y * mirror * c) for x, y in pts]


def limb_path(pts, widths, cap=True, cap_steps=3):
    """One straight-sided outline around a polyline, mitred at the joints, so
    elbows and knees come out as corners. Faceted end caps."""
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

    def arc(c, w, a0):
        return [(c[0] + math.cos(a0 - math.pi * k / cap_steps) * w, c[1] + math.sin(a0 - math.pi * k / cap_steps) * w) for k in range(1, cap_steps)]
    d_end = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
    d_start = math.atan2(pts[1][1] - pts[0][1], pts[1][0] - pts[0][0])
    poly = left + (arc(pts[-1], widths[-1], d_end + math.pi / 2) if cap else []) + right[::-1] \
        + (arc(pts[0], widths[0], d_start - math.pi / 2) if cap else [])
    return P(poly)


def capsule(a, b, wa, wb):
    return limb_path([a, b], [wa, wb], cap_steps=5)


def scratches(box, n, seed, col=INK, sw=2.2, length=14):
    """Short scratchy texture marks inside a box (x0, y0, x1, y1)."""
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


def bbox(pts, pad=0):
    return (min(p[0] for p in pts) - pad, min(p[1] for p in pts) - pad, max(p[0] for p in pts) + pad, max(p[1] for p in pts) + pad)


def hem(x_right, x_left, y, depth, seed, n=9):
    """Ragged bottom edge from right to left (torn cloth)."""
    r = random.Random(seed)
    pts = []
    for i in range(n + 1):
        t = i / n
        x = x_right + (x_left - x_right) * t
        pts.append((x + r.uniform(-6, 6), y + (depth * r.uniform(0.55, 1.0) if i % 2 == 0 else r.uniform(-6, 10))))
    return pts


def seg(a, b):
    return "M%g %gL%g %g" % (a + b)


# ------------------------------------------------------------------ body parts

def hand(s, wr, ang, r, skin, kind="fist", side=1):
    """Hands about head-sized. kind: 'fist' (blocky knuckles), 'claw' (long
    jointed fingers with claws), 'grip' (a fist closed round a haft).
    ang is the forearm direction; side flips which edge the thumb is on."""
    L = lambda pts: local(wr, ang, pts, side)
    palm = [(-0.15 * r, -0.36 * r), (0.5 * r, -0.5 * r), (0.62 * r, 0.46 * r), (-0.15 * r, 0.36 * r)]
    if kind == "claw":
        s.shape(P(L(palm)), skin)
        for yy, spread, ln in [(-0.36, -0.42, 1.0), (-0.12, -0.12, 1.12), (0.12, 0.14, 1.06), (0.36, 0.44, 0.86)]:
            base = (0.5 * r, yy * r)
            mid = (0.5 * r + 0.42 * r * ln, (yy + spread * 0.45) * r)
            tip = (0.5 * r + 0.8 * r * ln, (yy + spread * 0.75) * r + 0.12 * r)
            pts = L([base, mid, tip])
            s.shape(limb_path(pts, [0.13 * r, 0.11 * r, 0.08 * r], cap_steps=2), skin, sw=4.5)
            a = math.atan2(pts[2][1] - pts[1][1], pts[2][0] - pts[1][0])
            s.flat(P(local(pts[2], a, [(0, -0.07 * r), (0.24 * r, 0.06 * r), (0, 0.08 * r)])), CLAW, 3)
        thumb = [(0.05 * r, 0.3 * r), (0.35 * r, 0.62 * r), (0.62 * r, 0.78 * r), (0.6 * r, 0.62 * r), (0.32 * r, 0.32 * r)]
        s.shape(P(L(thumb)), skin, sw=4.5)
        return
    # fist / grip: palm + four squared knuckle blocks + thumb across them
    s.shape(P(L(palm)), skin)
    rr = random.Random(int(r * 7 + ang * 100))
    for k in range(4):
        y0 = (-0.5 + k * 0.25) * r
        y1 = y0 + 0.25 * r
        j = rr.uniform(-0.04, 0.06) * r
        blk = [(0.44 * r, y0), (0.86 * r + j, y0 + 0.02 * r), (0.98 * r + j, y0 + 0.07 * r), (0.98 * r + j, y1 - 0.04 * r), (0.86 * r + j, y1), (0.44 * r, y1)]
        s.shape(P(L(blk)), skin, sw=4.5)
        s.line(seg(L([(0.72 * r + j, y0 + 0.06 * r)])[0], L([(0.72 * r + j, y1 - 0.05 * r)])[0]), 2.6)
    thumb = [(0.0, 0.34 * r), (0.38 * r, 0.6 * r), (0.72 * r, 0.56 * r), (0.76 * r, 0.36 * r), (0.4 * r, 0.24 * r)]
    s.shape(P(L(thumb)), skin, sw=4.5)
    s.line(seg(L([(0.12 * r, -0.2 * r)])[0], L([(0.3 * r, -0.05 * r)])[0]), 2.6)


def arm(s, sh, el, wr, w, skin, kind="fist", hr=None, side=1, hand_ang=None):
    """Upper arm narrower than the forearm, a sharp elbow corner, a thick wrist."""
    fore = lerp(el, wr, 0.45)
    s.shape(limb_path([sh, lerp(sh, el, 0.5), el, fore, wr], [w, w * 0.8, w * 0.6, w * 1.08, w * 0.62]), skin,
            lines=scratches(bbox([sh, el, wr]), 6, int(sh[0] + el[1]), darker(skin, 0.55), 2.4, 16))
    a = math.atan2(el[1] - sh[1], el[0] - sh[0])
    c = local(el, a, [(-w * 0.5, -w * 0.15), (0, w * 0.1), (-w * 0.3, w * 0.45)])
    s.line("M%g %gL%g %gL%g %g" % (c[0] + c[1] + c[2]), 2.8)
    ang = hand_ang if hand_ang is not None else math.atan2(wr[1] - fore[1], wr[0] - fore[0])
    hand(s, wr, ang, (hr or w * 2.3) * HAND_SCALE, skin, kind, side)


def leg(s, hip, kn, an, w, skin):
    """Thigh, a hard knee corner, a thick shin tapering to a bony ankle."""
    calf = lerp(kn, an, 0.35)
    s.shape(limb_path([hip, lerp(hip, kn, 0.5), kn, calf, an], [w, w * 0.88, w * 0.62, w * 0.9, w * 0.48]), skin,
            lines=scratches(bbox([hip, kn, an]), 6, int(hip[0] + kn[1]), darker(skin, 0.55), 2.4, 16))
    a = math.atan2(kn[1] - hip[1], kn[0] - hip[0])
    c = local(kn, a, [(-w * 0.45, -w * 0.3), (0, 0), (-w * 0.2, w * 0.4)])
    s.line("M%g %gL%g %gL%g %g" % (c[0] + c[1] + c[2]), 2.8)


def foot(s, an, Lf, skin, d=1, ang=0.0):
    """A long flat foot: heel behind the ankle, the top sloping to a row of
    splayed, clawed toes. With ang=0 the sole sits 0.36*Lf below the ankle."""
    T = lambda pts: local(an, ang * d, [(x * d, y) for x, y in pts])
    g = 0.36 * Lf
    body = [(-0.3 * Lf, g), (-0.38 * Lf, 0.14 * Lf), (-0.22 * Lf, -0.08 * Lf), (0.1 * Lf, -0.1 * Lf),
            (0.3 * Lf, 0.06 * Lf), (0.56 * Lf, 0.1 * Lf), (0.62 * Lf, g)]
    s.shape(P(T(body)), skin)
    rr = random.Random(int(Lf + an[0]))
    for k in range(3, -1, -1):
        x0 = 0.42 * Lf + k * 0.15 * Lf
        tw = (0.2 - k * 0.015) * Lf
        th = (0.3 - k * 0.03) * Lf
        splay = (k - 1) * 0.04 * Lf
        toe = [(x0, g), (x0 - 0.03 * Lf, g - th * 0.6), (x0 + tw * 0.25, g - th), (x0 + tw * 0.8 + splay, g - th * 0.9),
               (x0 + tw * 1.1 + splay, g - th * 0.35), (x0 + tw * 1.05 + splay, g)]
        s.shape(P(T(toe)), skin, sw=4.5)
        s.line(seg(T([(x0 + tw * 0.35, g - th * 0.55)])[0], T([(x0 + tw * 0.7, g - th * 0.5)])[0]), 2.4)
        cx = x0 + tw * 1.08 + splay
        s.flat(P(T([(cx - 0.03 * Lf, g - th * 0.6), (cx + 0.1 * Lf + rr.uniform(0, 0.03) * Lf, g - th * 0.05), (cx - 0.01 * Lf, g - th * 0.05)])), CLAW, 3)
    s.line(seg(T([(-0.05 * Lf, 0.1 * Lf)])[0], T([(0.25 * Lf, 0.2 * Lf)])[0]), 2.6)


def eye(s, x, y, r, iris):
    s.flat(P([(x - r, y - r * 0.05), (x - r * 0.35, y - r * 0.8), (x + r * 0.7, y - r * 0.55), (x + r, y + r * 0.1),
              (x + r * 0.5, y + r * 0.6), (x - r * 0.5, y + r * 0.55)]), "#f4efdc", 3.5)
    s.flat("M%g %g a%g %g 0 1 0 0.1 0" % (x + r * 0.05, y - r * 0.3, r * 0.36, r * 0.36), iris, 2.5)
    s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (x + r * 0.08, y + r * 0.05, r * 0.14, INK))


def grin(s, x, y, w, h, teeth=9, seed=1, gum="#3a1d22", tooth="#efe6c6"):
    """A wide jagged grin packed with uneven teeth (top and bottom)."""
    mouth = [(x - w / 2, y - h * 0.2), (x - w * 0.25, y - h * 0.05), (x, y), (x + w * 0.25, y - h * 0.05), (x + w / 2, y - h * 0.25),
             (x + w * 0.38, y + h * 0.6), (x, y + h), (x - w * 0.38, y + h * 0.6)]
    s.flat(P(mouth), gum, 4.5)
    r = random.Random(seed)
    for i in range(teeth):
        t = (i + 0.5) / teeth
        tx = x - w / 2 + w * t
        top = y - h * 0.2 + (abs(t - 0.5) * -0.1 + 0.18) * h
        tl = h * r.uniform(0.35, 0.6)
        s.flat(P([(tx - w / teeth * 0.5, top), (tx + r.uniform(-3, 3), top + tl), (tx + w / teeth * 0.5, top)]), tooth, 2.2)
    for i in range(teeth - 2):
        t = (i + 1.5) / teeth
        tx = x - w / 2 + w * t
        bot = y + h * (0.95 - abs(t - 0.5) * 0.8)
        tl = h * r.uniform(0.3, 0.5)
        s.flat(P([(tx - w / teeth * 0.45, bot), (tx + r.uniform(-3, 3), bot - tl), (tx + w / teeth * 0.45, bot)]), tooth, 2.2)


def tusk(s, base, tip, w=9):
    s.flat(P([(base[0] - w, base[1]), lerp(base, tip, 0.6), tip, (base[0] + w, base[1] + 2)]), "#efe6c6", 4)


# ------------------------------------------------------------------ props

def club(s, grip, top, w=22, col="#6b4a33", spikes=True):
    s.shape(capsule(grip, top, w * 0.45, w), col, lines=scratches(bbox([grip, top], w), 26, 3, darker(col, 0.5)))
    if spikes:
        dx, dy = top[0] - grip[0], top[1] - grip[1]
        L = math.hypot(dx, dy)
        ux, uy = dx / L, dy / L
        nx, ny = -uy, ux
        for t, side in ((0.78, 1), (0.88, -1), (0.94, 1), (0.7, -1), (1.02, 1)):
            bx, by = grip[0] + dx * t + nx * w * 0.85 * side, grip[1] + dy * t + ny * w * 0.85 * side
            s.flat(P([(bx - ux * 7, by - uy * 7), (bx + nx * 20 * side, by + ny * 20 * side), (bx + ux * 7, by + uy * 7)]), "#b9b3a6", 3.5)


def axe(s, grip, top, blade_col="#9c9a94", d=1):
    s.shape(capsule(grip, top, 8, 9), "#5b4030", lines=scratches(bbox([grip, top], 9), 12, 5, "#3a2a20"))
    a = math.atan2(top[1] - grip[1], top[0] - grip[0])
    blade = local(top, a, [(-12, 6 * d), (-66, -12 * d), (-104, -96 * d), (20, -92 * d), (12, -6 * d)])
    s.shape(P(blade), blade_col, lines=scratches(bbox(blade), 8, 9, darker(blade_col, 0.6)))


def staff(s, lo, top, col="#3d3530", gem=None, gem_col="#f2c230", knot=True):
    s.shape(capsule(lo, top, 9, 12), col, lines=scratches(bbox([lo, top], 14), 30, 9, darker(col, 0.55)))
    if knot:
        x, y = top
        k = [(x - 24, y + 14), (x - 32, y - 22), (x - 12, y - 56), (x + 16, y - 50), (x + 30, y - 14), (x + 12, y + 18)]
        s.shape(P(k), col, lines=scratches(bbox(k), 10, 19, darker(col, 0.55)))
        if gem:
            s.glow(x - 2, y - 20, 11, gem_col)


def shield(s, c, r, col="#6b4a33", rim="#8f8b82"):
    s.shape(P([(c[0] + r * math.cos(a), c[1] + r * math.sin(a) * 1.08) for a in [i * math.pi / 7 for i in range(14)]]), rim)
    s.shape(P([(c[0] + r * 0.8 * math.cos(a), c[1] + r * 0.86 * math.sin(a)) for a in [i * math.pi / 7 for i in range(14)]]), col,
            lines=scratches((c[0] - r, c[1] - r, c[0] + r, c[1] + r), 24, 11, darker(col, 0.5)))
    s.flat("M%g %g a14 14 0 1 0 0.1 0" % (c[0], c[1] - 14), rim, 4)
    for a in (0.6, 2.2, 3.9, 5.3):
        s.parts.append('<circle cx="%g" cy="%g" r="4" fill="%s"/>' % (c[0] + r * 0.9 * math.cos(a), c[1] + r * 0.97 * math.sin(a), INK))


def skull(s, c, r=20):
    x, y = c
    s.shape(P([(x - r, y), (x - r * 0.9, y - r * 0.9), (x, y - r * 1.15), (x + r * 0.9, y - r * 0.9), (x + r, y), (x + r * 0.5, y + r * 0.9), (x - r * 0.5, y + r * 0.9)]), "#ece3c8")
    for ex in (-0.42, 0.42):
        s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"/>' % (x + r * ex, y - r * 0.15, r * 0.28, r * 0.33, INK))
    s.line("M%g %g l0 %g M%g %g l0 %g" % (x - r * 0.2, y + r * 0.5, r * 0.35, x + r * 0.2, y + r * 0.5, r * 0.35), 3)


# ------------------------------------------------------------------ races

ORC = {"skin": "#8f7a92", "cloth": "#5c4a3c", "leather": "#6b4a33", "metal": "#8f8b82", "iris": "#e04a2a"}
TROLL = {"skin": "#5f9aa0", "cloth": "#4d5a3a", "leather": "#5e4636", "metal": "#7f8a8a", "iris": "#f2c230", "moss": "#5d7a2e"}


def orc_head(s, c, k, pal, tilt=0, helm=False, hood=None, warpaint=False, topknot=True, mask=False):
    """Broad skull, heavy brow pressed down over mean eyes, a wide toothy grin
    and tusks. tilt in degrees."""
    x, y = c
    skin = pal["skin"]
    s.group("rotate(%g %g %g)" % (tilt, x, y))
    if hood:
        s.shape(P([(x - 84 * k, y + 60 * k), (x - 80 * k, y - 40 * k), (x - 30 * k, y - 104 * k), (x + 34 * k, y - 106 * k), (x + 84 * k, y - 40 * k), (x + 90 * k, y + 60 * k)]), darker(hood, 0.7))
    for side in (-1, 1):   # long ears swept out and back
        s.shape(P([(x + side * 50 * k, y - 10 * k), (x + side * 92 * k, y - 34 * k), (x + side * 128 * k, y - 50 * k), (x + side * 104 * k, y - 14 * k), (x + side * 56 * k, y + 20 * k)]), skin)
    if topknot and not helm and not hood:
        s.shape(P([(x - 14 * k, y - 60 * k), (x - 30 * k, y - 100 * k), (x - 4 * k, y - 136 * k), (x + 24 * k, y - 104 * k), (x + 16 * k, y - 58 * k)]), "#2a2226",
                lines=scratches((x - 30 * k, y - 136 * k, x + 30 * k, y - 60 * k), 10, 5, "#4a3e44"))
    head = [(x - 54 * k, y - 22 * k), (x - 40 * k, y - 62 * k), (x, y - 72 * k), (x + 42 * k, y - 60 * k), (x + 58 * k, y - 20 * k),
            (x + 66 * k, y + 26 * k), (x + 46 * k, y + 64 * k), (x, y + 74 * k), (x - 46 * k, y + 64 * k), (x - 66 * k, y + 26 * k)]
    s.shape(P(head), skin, lines=scratches((x - 50 * k, y - 70 * k, x + 50 * k, y - 34 * k), 5, 41, darker(skin, 0.55), 2.4, 12))
    if warpaint:
        s.parts.append('<path d="M%g %g L%g %g L%g %g L%g %g Z" fill="#b3262d" opacity="0.85"/>' % (x - 58 * k, y - 18 * k, x + 58 * k, y - 18 * k, x + 34 * k, y + 8 * k, x - 34 * k, y + 8 * k))
    if not mask:
        eye(s, x - 25 * k, y - 10 * k, 16 * k, pal["iris"])
        eye(s, x + 25 * k, y - 10 * k, 16 * k, pal["iris"])
    else:
        skull(s, (x, y - 2 * k), 46 * k)
        s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/><circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (
            x - 19 * k, y - 9 * k, 6 * k, pal["iris"], x + 19 * k, y - 9 * k, 6 * k, pal["iris"]))
    if not mask:   # heavy brow, pressed down towards the nose (the scowl)
        s.shape(P([(x - 56 * k, y - 34 * k), (x - 30 * k, y - 40 * k), (x - 4 * k, y - 16 * k), (x + 4 * k, y - 16 * k), (x + 30 * k, y - 40 * k),
                   (x + 58 * k, y - 34 * k), (x + 40 * k, y - 22 * k), (x + 6 * k, y - 6 * k), (x - 6 * k, y - 6 * k), (x - 40 * k, y - 22 * k)]), darker(skin, 0.9))
        s.shape(P([(x - 8 * k, y - 8 * k), (x + 8 * k, y - 8 * k), (x + 18 * k, y + 16 * k), (x + 6 * k, y + 22 * k), (x - 6 * k, y + 22 * k), (x - 18 * k, y + 16 * k)]), darker(skin, 0.95))
        grin(s, x, y + 32 * k, 104 * k, 30 * k, 10, int(k * 50))
        tusk(s, (x - 34 * k, y + 50 * k), (x - 44 * k, y + 10 * k), 8 * k)
        tusk(s, (x + 34 * k, y + 50 * k), (x + 44 * k, y + 10 * k), 8 * k)
    else:
        tusk(s, (x - 28 * k, y + 54 * k), (x - 40 * k, y + 22 * k), 8 * k)
        tusk(s, (x + 28 * k, y + 54 * k), (x + 40 * k, y + 22 * k), 8 * k)
    if helm:
        s.shape(P([(x - 64 * k, y - 26 * k), (x - 54 * k, y - 66 * k), (x, y - 88 * k), (x + 54 * k, y - 66 * k), (x + 64 * k, y - 26 * k), (x, y - 40 * k)]), pal["metal"],
                lines=scratches((x - 60 * k, y - 86 * k, x + 60 * k, y - 26 * k), 14, 7, darker(pal["metal"], 0.55)))
        s.shape(P([(x - 6 * k, y - 44 * k), (x + 6 * k, y - 44 * k), (x + 6 * k, y + 4 * k), (x, y + 10 * k), (x - 6 * k, y + 4 * k)]), pal["metal"], sw=4)
        for hx in (-1, 1):
            s.flat(P([(x + hx * 40 * k, y - 64 * k), (x + hx * 64 * k, y - 96 * k), (x + hx * 92 * k, y - 120 * k), (x + hx * 70 * k, y - 82 * k), (x + hx * 56 * k, y - 50 * k)]), "#e8dfc9", 4)
    if hood:
        hp = [(x - 84 * k, y + 60 * k), (x - 80 * k, y - 40 * k), (x - 30 * k, y - 104 * k), (x + 34 * k, y - 106 * k), (x + 84 * k, y - 40 * k), (x + 90 * k, y + 60 * k),
              (x + 62 * k, y + 70 * k), (x + 60 * k, y - 30 * k), (x, y - 62 * k), (x - 60 * k, y - 30 * k), (x - 60 * k, y + 70 * k)]
        s.shape(P(hp), hood, lines=scratches(bbox(hp), 18, 14, darker(hood, 0.55)))
    s.end()


def troll_head(s, c, k, pal, tilt=0, mask=False, crown=None, hair=True, beard=False):
    """Long face, droopy ears, a hooked nose hanging over a crooked grin."""
    x, y = c
    skin = pal["skin"]
    s.group("rotate(%g %g %g)" % (tilt, x, y))
    if hair:
        hp = [(x - 60 * k, y - 4 * k), (x - 80 * k, y - 60 * k), (x - 40 * k, y - 104 * k), (x + 10 * k, y - 118 * k), (x + 60 * k, y - 96 * k), (x + 84 * k, y - 40 * k),
              (x + 76 * k, y + 50 * k), (x + 50 * k, y + 4 * k), (x + 40 * k, y - 30 * k), (x - 40 * k, y - 30 * k), (x - 50 * k, y + 4 * k), (x - 76 * k, y + 56 * k)]
        s.shape(P(hp), pal["moss"], lines=scratches(bbox(hp), 26, 21, darker(pal["moss"], 0.55)))
    for side in (-1, 1):   # long drooping ears
        s.shape(P([(x + side * 44 * k, y - 12 * k), (x + side * 92 * k, y - 4 * k), (x + side * 136 * k, y + 30 * k), (x + side * 96 * k, y + 28 * k), (x + side * 52 * k, y + 22 * k)]), skin)
    head = [(x - 46 * k, y - 16 * k), (x - 36 * k, y - 58 * k), (x, y - 66 * k), (x + 38 * k, y - 56 * k), (x + 48 * k, y - 14 * k),
            (x + 58 * k, y + 44 * k), (x + 34 * k, y + 78 * k), (x, y + 84 * k), (x - 34 * k, y + 78 * k), (x - 58 * k, y + 44 * k)]
    s.shape(P(head), skin, lines=scratches((x - 40 * k, y - 60 * k, x + 40 * k, y - 34 * k), 5, 43, darker(skin, 0.55), 2.4, 12))
    if not mask:
        eye(s, x - 21 * k, y - 18 * k, 14 * k, pal["iris"])
        eye(s, x + 21 * k, y - 18 * k, 14 * k, pal["iris"])
        s.shape(P([(x - 46 * k, y - 38 * k), (x - 24 * k, y - 42 * k), (x - 2 * k, y - 22 * k), (x + 2 * k, y - 22 * k), (x + 24 * k, y - 42 * k), (x + 46 * k, y - 38 * k),
                   (x + 30 * k, y - 28 * k), (x + 4 * k, y - 12 * k), (x - 4 * k, y - 12 * k), (x - 30 * k, y - 28 * k)]), darker(skin, 0.88))
        if beard:
            bp = [(x - 50 * k, y + 60 * k), (x, y + 78 * k), (x + 50 * k, y + 60 * k), (x + 40 * k, y + 130 * k), (x + 14 * k, y + 120 * k), (x, y + 170 * k), (x - 16 * k, y + 120 * k), (x - 40 * k, y + 136 * k)]
            s.shape(P(bp), pal["moss"], lines=scratches(bbox(bp), 16, 83, darker(pal["moss"], 0.55)))
        grin(s, x, y + 46 * k, 96 * k, 30 * k, 8, int(k * 70), tooth="#e6dcbc")
        # big hooked nose hanging over the mouth
        s.shape(P([(x - 10 * k, y - 14 * k), (x + 8 * k, y - 14 * k), (x + 22 * k, y + 22 * k), (x + 28 * k, y + 50 * k), (x + 8 * k, y + 58 * k), (x - 8 * k, y + 40 * k)]), darker(skin, 0.95))
    else:
        mp = [(x - 46 * k, y - 52 * k), (x, y - 68 * k), (x + 46 * k, y - 52 * k), (x + 42 * k, y + 30 * k), (x + 14 * k, y + 70 * k), (x - 14 * k, y + 70 * k), (x - 42 * k, y + 30 * k)]
        s.shape(P(mp), "#e6dcbc", lines=scratches(bbox(mp), 10, 31, "#a89c80"))
        for ex in (-1, 1):
            s.flat(P([(x + ex * 6 * k, y - 4 * k), (x + ex * 30 * k, y - 26 * k), (x + ex * 34 * k, y - 4 * k), (x + ex * 18 * k, y + 4 * k)]), INK, 2)
            s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (x + ex * 22 * k, y - 10 * k, 4.5 * k, pal["iris"]))
        for tx in range(-3, 4):
            s.line("M%g %g l0 %g" % (x + tx * 7 * k, y + 34 * k, 18 * k), 3)
        for hx in (-1, 1):   # antlers
            base = (x + hx * 30 * k, y - 56 * k)
            s.shape(limb_path([base, (x + hx * 62 * k, y - 110 * k), (x + hx * 104 * k, y - 140 * k)], [9 * k, 7 * k, 4 * k], cap_steps=2), "#d9cfb2", sw=4.5)
            s.shape(limb_path([(x + hx * 56 * k, y - 100 * k), (x + hx * 50 * k, y - 140 * k)], [5 * k, 3 * k], cap_steps=2), "#d9cfb2", sw=4)
            s.shape(limb_path([(x + hx * 78 * k, y - 122 * k), (x + hx * 112 * k, y - 112 * k)], [5 * k, 3 * k], cap_steps=2), "#d9cfb2", sw=4)
    if crown:
        s.shape(P([(x - 50 * k, y - 46 * k), (x - 38 * k, y - 86 * k), (x - 20 * k, y - 62 * k), (x, y - 92 * k), (x + 20 * k, y - 62 * k), (x + 38 * k, y - 88 * k), (x + 52 * k, y - 44 * k), (x, y - 56 * k)]), crown)
    s.end()


# ------------------------------------------------------------------ torsos and clothing

def body(s, pts, skin, seed=0, hatch=8):
    s.shape(P(pts), skin, lines=scratches(bbox(pts), hatch, seed, darker(skin, 0.55), 2.4, 16))


def loincloth(s, top_l, top_r, depth, col, seed, belt=None):
    (x0, y0), (x1, y1) = top_l, top_r
    pts = [(x0, y0), (x1, y1)] + hem(x1 + 10, x0 - 10, max(y0, y1) + depth * 0.6, depth * 0.5, seed)
    s.shape(P(pts), col, lines=scratches(bbox(pts), 26, seed, darker(col, 0.5)))
    s.shape(limb_path([(x0 - 6, y0 + 4), lerp(top_l, top_r, 0.5), (x1 + 6, y1 + 4)], [11, 12, 11], cap=False), belt or darker(col, 0.8))


def rag(s, pts, col, seed, n=40, trim=None):
    """Torn cloth (tunic, cloak, vest): a polygon with scratch texture."""
    s.shape(P(pts), col, lines=scratches(bbox(pts), n, seed, darker(col, 0.5), 2.4, 18))
    if trim:
        s.line("M" + " L".join("%g %g" % p for p in trim[1]), 7, trim[0])


def ribs(s, cx, y, w, n=3):
    for i in range(n):
        yy = y + i * 26
        s.line("M%g %g l%g %g l%g %g" % (cx - w, yy, w * 0.6, 8, w * 0.4, -4), 2.8)
        s.line("M%g %g l%g %g l%g %g" % (cx + w, yy, -w * 0.6, 8, -w * 0.4, -4), 2.8)


def pecs(s, cx, y, w):
    s.line("M%g %g l%g %g l%g %g" % (cx - w, y, w * 0.55, 30, w * 0.45, -4), 3.2)
    s.line("M%g %g l%g %g l%g %g" % (cx + w, y, -w * 0.55, 30, -w * 0.45, -4), 3.2)
    s.line("M%g %g l0 %g" % (cx, y + 30, 90), 2.8)
    for i in range(3):
        yy = y + 52 + i * 26
        s.line("M%g %g l%g 3 M%g %g l%g -3" % (cx - w * 0.4, yy, w * 0.34, cx + w * 0.06, yy + 3, w * 0.34), 2.6)


def bones(s, pts, r=7):
    for x, y in pts:
        s.flat(P([(x - r * 0.6, y), (x, y + r * 2.2), (x + r * 0.6, y)]), "#ece3c8", 2.5)


# ------------------------------------------------------------------ figures
# Coordinates are hand-placed on an 800x800 canvas, ground line at GROUND.
# A foot with ang=0 needs its ankle at GROUND - 0.36 * length.

def orc_brute():
    """Squatting bow-legged under a massive hunched back, head sunk between the
    shoulders, knuckles at knee height, a spiked club dragging on the ground."""
    s, p = Svg(), ORC
    sk = p["skin"]
    arm(s, (262, 290), (170, 420), (196, 556), 40, sk, hr=86, side=-1)       # back arm hangs
    leg(s, (338, 470), (232, 590), (258, 708), 50, sk)
    foot(s, (258, 708), 176, sk, -1)
    leg(s, (468, 470), (580, 588), (556, 708), 50, sk)
    foot(s, (556, 708), 176, sk, 1)
    trunk = [(232, 316), (258, 236), (330, 196), (430, 190), (530, 216), (590, 290), (560, 380), (488, 474), (318, 478), (262, 392)]
    body(s, trunk, sk, 3, 10)
    pecs(s, 410, 268, 92)
    s.shape(limb_path([(262, 250), (390, 360), (500, 470)], [10, 10, 10], cap=False), p["leather"])
    loincloth(s, (316, 462), (494, 460), 150, p["cloth"], 4)
    pd = [(486, 232), (546, 196), (616, 230), (612, 300), (540, 300)]
    s.shape(P(pd), p["metal"], lines=scratches(bbox(pd), 12, 2, darker(p["metal"], 0.5)))
    for sx, sy in ((520, 212), (556, 198), (592, 214)):
        s.flat(P([(sx - 10, sy + 6), (sx + 6, sy - 40), (sx + 12, sy + 8)]), "#d8d2c4", 3.5)
    orc_head(s, (404, 226), 1.18, p, tilt=6, warpaint=True)
    club(s, (650, 560), (768, 752), 34)
    arm(s, (560, 286), (668, 410), (650, 548), 42, sk, kind="grip", hr=84, hand_ang=1.9)
    return s


def orc_minion():
    """Lunging forward behind a raised shield, axe cocked back over the head."""
    s, p = Svg(), ORC
    sk = p["skin"]
    axe(s, (300, 176), (232, 34), d=-1)
    arm(s, (420, 286), (322, 258), (300, 176), 27, sk, kind="grip", hr=60, hand_ang=-1.9, side=-1)
    leg(s, (372, 470), (270, 576), (176, 702), 34, sk)
    foot(s, (176, 702), 140, sk, -1)
    trunk = [(340, 470), (360, 352), (414, 272), (500, 242), (580, 272), (586, 352), (520, 446), (452, 486)]
    body(s, trunk, sk, 17, 6)
    jk = [(348, 440), (366, 346), (418, 280), (500, 254), (574, 282), (578, 350), (516, 436), (450, 470)]
    rag(s, jk, p["leather"], 17, 30)
    for t in (0.3, 0.55, 0.8):
        s.line(seg(lerp((370, 330), (350, 440), t), lerp((560, 280), (520, 440), t)), 3, darker(p["leather"], 0.45))
    loincloth(s, (360, 456), (500, 470), 96, p["cloth"], 8)
    leg(s, (468, 470), (566, 556), (560, 702), 36, sk)
    foot(s, (560, 702), 146, sk, 1)
    orc_head(s, (566, 254), 0.98, p, tilt=12, helm=True, topknot=False)
    arm(s, (540, 300), (604, 392), (664, 372), 28, sk, hr=60)
    shield(s, (676, 400), 88)
    return s


def orc_mage():
    """Hunched over a gnarled staff, the other arm flung out with fire in a
    clawed hand. Short ragged robe so the legs and feet show."""
    s, p = Svg(), ORC
    sk = p["skin"]
    staff(s, (168, 760), (150, 150), gem=True, gem_col="#ff7a2a")
    leg(s, (338, 500), (262, 600), (258, 718), 34, sk)
    foot(s, (258, 718), 150, sk, -1)
    leg(s, (440, 500), (526, 590), (530, 718), 34, sk)
    foot(s, (530, 718), 150, sk, 1)
    trunk = [(300, 330), (346, 266), (430, 254), (488, 290), (478, 400), (452, 512), (330, 512), (300, 420)]
    body(s, trunk, sk, 27, 4)
    robe = [(290, 300), (350, 250), (440, 244), (500, 284), (498, 400), (486, 520)] + hem(500, 300, 574, 60, 27, 10) + [(296, 420)]
    rag(s, robe, "#6b2a2a", 27, 40, trim=("#dfa226", [(350, 250), (392, 330), (440, 244)]))
    s.line("M392 330 L388 560", 3)
    bones(s, [(360, 300), (376, 316), (394, 324), (412, 316), (428, 302)])
    arm(s, (316, 300), (236, 372), (168, 318), 26, sk, kind="grip", hr=58, hand_ang=-1.57, side=-1)
    orc_head(s, (384, 226), 1.02, p, tilt=-10, topknot=True)
    s.parts.append('<path d="M346 206 l14 14 M372 186 l0 18 M400 186 l0 18 M424 204 l-14 14" stroke="#f2c230" stroke-width="5" stroke-linecap="round"/>')
    arm(s, (470, 300), (576, 336), (654, 286), 26, sk, kind="claw", hr=60, hand_ang=-0.6)
    fire = [(668, 236), (650, 190), (676, 120), (686, 166), (712, 100), (730, 168), (722, 236)]
    s.flat(P(fire), "#ff7a2a", 4)
    s.flat(P([(678, 232), (676, 196), (694, 150), (706, 196), (702, 232)]), "#f2c230", 3)
    return s


def orc_hexer():
    """Hunched on one leg, the other knee drawn up, a clawed hand reaching out,
    a skull totem in the other. Hooded, skull-masked."""
    s, p = Svg(), ORC
    sk = p["skin"]
    staff(s, (520, 620), (620, 150), col="#4a3a2a", knot=False)
    skull(s, (624, 160), 30)
    s.flat("M612 116 l0 -40 l20 0 l0 40 Z", "#e8dfc9", 3.5)
    s.flat(P([(622, 74), (612, 54), (622, 30), (632, 54)]), "#94b83a", 3)
    for i in range(3):
        s.line("M%g %g l%g %g" % (600 + i * 12, 188, -6 + i * 6, 40), 2.5)
        s.flat("M%g %g a6 6 0 1 0 0.1 0" % (594 + i * 12, 232), ["#b3262d", "#94b83a", "#dfa226"][i], 2.5)
    leg(s, (420, 480), (444, 596), (410, 718), 34, sk)                       # standing leg
    foot(s, (410, 718), 150, sk, 1)
    cloak = [(300, 300), (380, 250), (476, 262), (520, 330), (500, 450)] + hem(500, 280, 520, 70, 41, 9) + [(276, 420)]
    rag(s, cloak, "#2e2838", 41, 40)
    trunk = [(318, 320), (370, 270), (456, 272), (490, 330), (466, 420), (446, 492), (350, 492), (330, 420)]
    body(s, trunk, sk, 43, 5)
    ribs(s, 404, 360, 46)
    bones(s, [(360, 320), (380, 334), (402, 340), (424, 334), (444, 320)])
    loincloth(s, (346, 470), (452, 476), 80, p["cloth"], 44)
    leg(s, (364, 486), (262, 506), (282, 624), 34, sk)                       # raised leg
    foot(s, (282, 624), 140, sk, -1, ang=0.35)
    arm(s, (470, 310), (556, 400), (572, 330), 26, sk, kind="grip", hr=58, hand_ang=-1.1)
    orc_head(s, (396, 240), 1.04, p, tilt=-14, hood="#3a2148", mask=True, topknot=False)
    arm(s, (338, 320), (250, 396), (200, 470), 26, sk, kind="claw", hr=64, hand_ang=2.0, side=-1)
    s.parts.append('<circle cx="160" cy="560" r="34" fill="#6b3a7d" opacity="0.35"/>')
    return s


def troll_brute():
    """Gorilla stance: knuckles of one huge arm planted on the ground, a tree
    trunk swung up over the other shoulder, head hanging under the hump."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    club(s, (566, 266), (348, 44), 44, col="#5b4636", spikes=False)
    s.shape(P([(330, 68), (360, 20), (410, 30), (400, 80)]), p["moss"])
    leg(s, (338, 500), (262, 596), (290, 707), 50, sk)
    foot(s, (290, 707), 180, sk, -1)
    leg(s, (464, 500), (546, 592), (520, 707), 50, sk)
    foot(s, (520, 707), 180, sk, 1)
    trunk = [(238, 290), (290, 196), (400, 168), (520, 190), (580, 266), (566, 380), (520, 470), (470, 520), (330, 520), (286, 460), (262, 380)]
    body(s, trunk, sk, 61, 14)
    gut = [(300, 400), (400, 380), (500, 404), (506, 486), (452, 528), (344, 528), (296, 484)]
    s.shape(P(gut), darker(sk, 1.12))
    s.line("M330 430 l60 10 l70 -12", 3)
    loincloth(s, (318, 500), (488, 500), 120, p["leather"], 12)
    rock = [(250, 210), (290, 170), (356, 178), (352, 232), (290, 250)]
    s.shape(P(rock), "#8a8a80", lines=scratches(bbox(rock), 12, 63, "#5e5e56"))
    s.shape(P([(262, 200), (296, 172), (352, 176), (330, 196), (292, 204)]), p["moss"])
    troll_head(s, (418, 244), 1.12, p, tilt=8)
    arm(s, (540, 250), (652, 352), (590, 252), 44, sk, kind="grip", hr=84, hand_ang=-2.3)
    arm(s, (268, 262), (150, 440), (150, 640), 44, sk, hr=96, hand_ang=1.57, side=-1)
    return s


def troll_minion():
    """Long and lanky, sprawled in a wide crouch, a rock wound up overhead, the
    free claw dangling near the ground."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    rock = [(520, 60), (580, 30), (644, 54), (650, 118), (592, 140), (528, 116)]
    s.shape(P(rock), "#8a8a80", lines=scratches(bbox(rock), 14, 73, "#5e5e56"))
    arm(s, (470, 290), (564, 230), (584, 140), 26, sk, kind="grip", hr=58, hand_ang=-1.4)
    leg(s, (352, 470), (226, 506), (136, 718), 28, sk)
    foot(s, (136, 718), 150, sk, -1)
    leg(s, (444, 470), (576, 500), (660, 718), 28, sk)
    foot(s, (660, 718), 150, sk, 1)
    trunk = [(340, 470), (330, 380), (350, 300), (420, 262), (490, 280), (486, 380), (458, 474)]
    body(s, trunk, sk, 71, 5)
    ribs(s, 412, 320, 44, 4)
    loincloth(s, (338, 458), (462, 462), 110, p["cloth"], 14)
    troll_head(s, (444, 236), 1.0, p, tilt=14, hair=True)
    arm(s, (350, 300), (284, 440), (316, 560), 26, sk, kind="claw", hr=62, hand_ang=1.7, side=-1)
    return s


def troll_mage():
    """An old, hump-backed sage leaning on a twisted staff, knees bent, one
    hand out with a glow cupped in its claws. Moss beard, gold circlet."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    staff(s, (612, 760), (632, 150), col="#4a3a2a", gem=True, gem_col="#7fe0c8")
    s.shape(P([(600, 160), (630, 128), (668, 150), (650, 180)]), p["moss"])
    leg(s, (360, 520), (300, 610), (262, 716), 34, sk)
    foot(s, (262, 716), 156, sk, -1)
    leg(s, (450, 520), (500, 616), (494, 716), 34, sk)
    foot(s, (494, 716), 156, sk, 1)
    robe = [(300, 290), (380, 230), (470, 236), (536, 300), (520, 420), (510, 540)] + hem(520, 310, 590, 60, 81, 10) + [(290, 420)]
    rag(s, robe, "#3d5a4a", 81, 40, trim=("#7fe0c8", [(380, 236), (420, 320), (470, 238)]))
    for rx, ry in [(350, 420), (452, 470), (372, 540), (470, 560)]:
        s.parts.append('<path d="M%g %g l8 -16 l8 16 M%g %g l16 0" stroke="#7fe0c8" stroke-width="4" fill="none" stroke-linecap="round"/>' % (rx, ry, rx, ry - 8))
    s.shape(P([(300, 300), (330, 230), (390, 214), (400, 250), (330, 320)]), "#3d5a4a")   # hump
    arm(s, (500, 290), (586, 360), (626, 300), 26, sk, kind="grip", hr=58, hand_ang=-1.2)
    troll_head(s, (410, 236), 1.02, p, tilt=-6, hair=True, crown="#c9a227", beard=True)
    s.glow(214, 410, 18, "#7fe0c8")
    arm(s, (324, 300), (262, 390), (238, 450), 26, sk, kind="claw", hr=60, hand_ang=-2.3, side=1)
    return s


def troll_hexer():
    """Deep crouch, arms flung wide with claws spread, a hex glowing in one
    hand. Bone mask with antlers, fur vest, fetishes."""
    s, p = Svg(), TROLL
    sk = p["skin"]
    leg(s, (344, 500), (226, 560), (250, 716), 32, sk)
    foot(s, (250, 716), 156, sk, -1)
    leg(s, (456, 500), (580, 556), (556, 716), 32, sk)
    foot(s, (556, 716), 156, sk, 1)
    trunk = [(320, 330), (360, 272), (440, 262), (498, 300), (488, 410), (460, 510), (340, 510), (312, 420)]
    body(s, trunk, sk, 91, 5)
    vest = [(310, 320), (362, 262), (440, 254), (508, 296), (500, 430), (470, 470), (430, 420), (370, 420), (330, 470), (302, 430)]
    rag(s, vest, "#4a3a30", 91, 50)
    bones(s, [(372, 296), (390, 308), (410, 312), (430, 306), (448, 294)])
    loincloth(s, (338, 494), (462, 494), 84, p["leather"], 16)
    for i in range(4):
        s.line("M%g %g l0 %g" % (350 + i * 30, 506, 36 + i * 8), 2.5)
        s.flat("M%g %g a7 7 0 1 0 0.1 0" % (350 + i * 30, 548 + i * 8), ["#e6dcbc", "#b3262d", "#94b83a", "#dfa226"][i], 2.5)
    troll_head(s, (404, 236), 1.0, p, tilt=-8, mask=True, hair=True)
    arm(s, (326, 310), (200, 348), (122, 262), 26, sk, kind="claw", hr=62, hand_ang=-2.2, side=-1)
    s.glow(676, 250, 20, "#94b83a")
    arm(s, (488, 310), (608, 372), (652, 300), 26, sk, kind="claw", hr=62, hand_ang=-1.1)
    return s


# ------------------------------------------------------------------ fairies
# Feral fae rather than storybook sprites: thin, long-limbed, hovering on torn
# insect wings, huge black eyes, needle teeth, long clawed hands and feet.

FAIRY = {"skin": "#d9cbb4", "iris": "#b8f05a", "leaf": "#4f6b2e", "bark": "#5b4636"}


def wing(s, root, ang, length, width, col, seed, veins=4):
    """A torn moth/dragonfly wing from the shoulder blade, translucent."""
    r = random.Random(seed)
    pts = [(0, 0)]
    n = 9
    for i in range(1, n + 1):           # leading edge
        t = i / n
        pts.append((length * t, -width * math.sin(t * math.pi) * 0.55 - width * 0.1 * t))
    for i in range(n, 0, -1):            # trailing edge, with torn notches
        t = i / n
        y = width * math.sin(t * math.pi) * 0.45
        if i % 3 == 1 and 0.2 < t < 0.95:
            pts.append((length * t + 8, y * r.uniform(0.2, 0.5)))
        pts.append((length * t, y))
    d = P(local(root, ang, pts))
    s.parts.append('<path d="%s" fill="%s" fill-opacity="0.55" stroke="%s" stroke-width="4.5" stroke-linejoin="round"/>' % (d, col, INK))
    for k in range(veins):
        t = (k + 1) / (veins + 1)
        a, b = local(root, ang, [(0, 0), (length * (0.55 + 0.4 * t), (t - 0.5) * width * 0.7)])
        m = local(root, ang, [(length * 0.35, (t - 0.5) * width * 0.4)])[0]
        s.line("M%g %g Q%g %g %g %g" % (a + m + b), 2.2, darker(col, 0.5))
    spot = local(root, ang, [(length * 0.62, -width * 0.12)])[0]
    s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="3"/>' % (spot[0], spot[1], width * 0.1, darker(col, 0.55), INK))


def fae_eye(s, x, y, r, iris, tilt=1):
    """Big black almond eye slanted up at the outer corner, a ring of colour."""
    e = [(x - r * tilt, y + r * 0.2), (x - r * 0.3 * tilt, y - r * 0.45), (x + r * 0.9 * tilt, y - r * 0.75), (x + r * 0.7 * tilt, y + r * 0.15), (x, y + r * 0.5)]
    s.flat(P(e), INK, 3.5)
    s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width="%g"/>' % (x + r * 0.15 * tilt, y - r * 0.05, r * 0.32, iris, r * 0.14))
    s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#ffffff"/>' % (x + r * 0.32 * tilt, y - r * 0.22, r * 0.1))


def fairy_head(s, c, k, pal, tilt=0, hair="#c94a8a", hair_shape="wild", hat=None, antlers=False):
    """Narrow pointed chin, high cheekbones, ears swept up and back, a needle-
    toothed grin."""
    x, y = c
    skin = pal["skin"]
    s.group("rotate(%g %g %g)" % (tilt, x, y))
    if hair_shape == "stream":   # long hair streaming back (left)
        hp = [(x - 40 * k, y - 50 * k), (x + 10 * k, y - 80 * k), (x + 50 * k, y - 50 * k), (x + 30 * k, y + 10 * k), (x - 60 * k, y + 40 * k),
              (x - 150 * k, y + 70 * k), (x - 120 * k, y + 30 * k), (x - 190 * k, y + 10 * k), (x - 120 * k, y - 10 * k), (x - 170 * k, y - 50 * k)]
        s.shape(P(hp), hair, lines=scratches(bbox(hp), 20, 51, darker(hair, 0.55), 2.2, 18))
    for side in (-1, 1):   # ears swept up and back
        s.shape(P([(x + side * 34 * k, y - 6 * k), (x + side * 70 * k, y - 40 * k), (x + side * 118 * k, y - 96 * k), (x + side * 84 * k, y - 26 * k), (x + side * 40 * k, y + 18 * k)]), skin)
    head = [(x - 40 * k, y - 30 * k), (x - 28 * k, y - 60 * k), (x, y - 66 * k), (x + 30 * k, y - 60 * k), (x + 42 * k, y - 28 * k),
            (x + 40 * k, y + 8 * k), (x + 18 * k, y + 44 * k), (x, y + 64 * k), (x - 18 * k, y + 44 * k), (x - 40 * k, y + 8 * k)]
    s.shape(P(head), skin)
    s.line("M%g %g l%g %g M%g %g l%g %g" % (x - 34 * k, y + 8 * k, 14 * k, 16 * k, x + 34 * k, y + 8 * k, -14 * k, 16 * k), 2.6)   # cheekbones
    fae_eye(s, x - 20 * k, y - 18 * k, 18 * k, pal["iris"], -1)
    fae_eye(s, x + 20 * k, y - 18 * k, 18 * k, pal["iris"], 1)
    s.line("M%g %g l%g %g l%g %g" % (x - 3 * k, y - 4 * k, 5 * k, 14 * k, -6 * k, 2 * k), 2.6)   # small sharp nose
    gw = 52 * k
    mouth = [(x - gw / 2, y + 18 * k), (x, y + 26 * k), (x + gw / 2, y + 16 * k), (x + gw * 0.3, y + 34 * k), (x, y + 40 * k), (x - gw * 0.3, y + 34 * k)]
    s.flat(P(mouth), "#3a1d2a", 3.5)
    for i in range(9):   # needle teeth
        t = (i + 0.5) / 9
        tx = x - gw / 2 + gw * t
        s.flat(P([(tx - gw / 22, y + 21 * k), (tx, y + 31 * k), (tx + gw / 22, y + 21 * k)]), "#f4efdc", 1.6)
    if hair_shape == "wild":
        hp = [(x - 46 * k, y - 20 * k), (x - 70 * k, y - 60 * k), (x - 50 * k, y - 70 * k), (x - 60 * k, y - 110 * k), (x - 20 * k, y - 84 * k), (x - 10 * k, y - 130 * k),
              (x + 16 * k, y - 88 * k), (x + 50 * k, y - 120 * k), (x + 44 * k, y - 76 * k), (x + 80 * k, y - 70 * k), (x + 46 * k, y - 22 * k), (x + 24 * k, y - 50 * k), (x - 24 * k, y - 50 * k)]
        s.shape(P(hp), hair, lines=scratches(bbox(hp), 16, 53, darker(hair, 0.55), 2.2, 16))
    elif hair_shape == "stream":
        s.shape(P([(x - 44 * k, y - 22 * k), (x - 34 * k, y - 62 * k), (x + 6 * k, y - 76 * k), (x + 46 * k, y - 56 * k), (x + 44 * k, y - 26 * k), (x + 20 * k, y - 50 * k), (x - 24 * k, y - 48 * k)]), hair)
    if antlers:
        for hx in (-1, 1):
            base = (x + hx * 20 * k, y - 58 * k)
            s.shape(limb_path([base, (x + hx * 40 * k, y - 120 * k), (x + hx * 30 * k, y - 180 * k)], [8 * k, 6 * k, 3 * k], cap_steps=2), pal["bark"], sw=4.5)
            s.shape(limb_path([(x + hx * 36 * k, y - 108 * k), (x + hx * 86 * k, y - 140 * k)], [5 * k, 3 * k], cap_steps=2), pal["bark"], sw=4)
            s.shape(limb_path([(x + hx * 34 * k, y - 150 * k), (x + hx * 64 * k, y - 186 * k)], [4 * k, 2.5 * k], cap_steps=2), pal["bark"], sw=4)
            s.shape(P([(x + hx * 80 * k, y - 140 * k), (x + hx * 104 * k, y - 160 * k), (x + hx * 96 * k, y - 132 * k)]), pal["leaf"], sw=3.5)
    if hat:   # toadstool cap
        cap = [(x - 110 * k, y - 34 * k), (x - 80 * k, y - 96 * k), (x - 20 * k, y - 128 * k), (x + 40 * k, y - 124 * k), (x + 96 * k, y - 86 * k), (x + 118 * k, y - 30 * k),
               (x + 60 * k, y - 46 * k), (x, y - 50 * k), (x - 60 * k, y - 44 * k)]
        s.shape(P(cap), hat)
        for sx, sy, sr in ((-60, -76, 12), (-10, -100, 15), (44, -90, 11), (82, -56, 8), (-86, -46, 7)):
            s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#f4efdc" stroke="%s" stroke-width="2.5"/>' % (x + sx * k, y + sy * k, sr * k, INK))
    s.end()


def hover_shadow(s, cx, w):
    s.parts.insert(0, '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="#000000" opacity="0.25"/>' % (cx, GROUND - 6, w, w * 0.12))


def thorn_blade(s, grip, tip):
    a = math.atan2(tip[1] - grip[1], tip[0] - grip[0])
    L = math.hypot(tip[0] - grip[0], tip[1] - grip[1])
    s.shape(P(local(grip, a, [(-10, -6), (0, -12), (L * 0.6, -8), (L, 0), (L * 0.6, 8), (0, 12), (-10, 6)])), "#7a5a3a",
            lines=scratches(bbox([grip, tip], 10), 8, 61, "#4a3424"))
    for t in (0.3, 0.55):
        s.flat(P(local(grip, a, [(L * t, -9), (L * t + 14, -24), (L * t + 12, -8)])), "#7a5a3a", 3)


def fairy_minion():
    """A feral pixie pouncing mid-air: low and forward, claws out, a thorn
    knife, legs kicked back."""
    s, p = Svg(), FAIRY
    sk = p["skin"]
    hover_shadow(s, 420, 150)
    wing(s, (400, 330), -2.3, 250, 120, "#b8f05a", 1)
    wing(s, (390, 350), -2.9, 200, 90, "#b8f05a", 2)
    thorn_blade(s, (452, 480), (540, 560))
    arm(s, (420, 336), (370, 420), (448, 474), 17, sk, kind="grip", hr=44, hand_ang=0.6)
    leg(s, (360, 470), (262, 500), (186, 590), 20, sk)                       # back leg kicked out
    foot(s, (186, 590), 120, sk, -1, ang=-0.5)
    trunk = [(350, 472), (360, 400), (408, 322), (470, 306), (500, 340), (462, 420), (404, 482)]
    body(s, trunk, sk, 63, 4)
    ribs(s, 440, 360, 26, 3)
    rag(s, [(344, 440), (410, 452), (420, 520), (400, 500), (384, 546), (366, 506), (340, 520)], p["leaf"], 64, 14)
    leg(s, (392, 470), (480, 548), (430, 640), 22, sk)                       # front leg tucked
    foot(s, (430, 640), 124, sk, 1, ang=0.50)
    fairy_head(s, (540, 276), 1.31, p, tilt=18, hair="#c94a8a")
    arm(s, (470, 330), (560, 410), (640, 380), 18, sk, kind="claw", hr=50, hand_ang=-0.3)
    return s


def fairy_mage():
    """Floating, leaning back, both clawed hands raised around a storm of wind
    and water, hair streaming."""
    s, p = Svg(), FAIRY
    sk = p["skin"]
    hover_shadow(s, 410, 130)
    wing(s, (400, 330), -2.5, 300, 150, "#7fe0c8", 11)
    wing(s, (420, 330), -0.6, 300, 150, "#7fe0c8", 12)
    wing(s, (396, 356), -3.0, 220, 100, "#7fe0c8", 13)
    wing(s, (424, 356), -0.15, 220, 100, "#7fe0c8", 14)
    for k, rr in enumerate((96, 70, 46)):   # the spell: a swirl with a glowing core
        s.line("M%g %g a%g %g 0 1 1 %g %g" % (410 - rr, 120, rr, rr * 0.6, rr * 1.7, rr * 0.4), 5 - k, ["#7fe0c8", "#b8f0ff", "#ffffff"][k])
    s.glow(410, 120, 24, "#7fe0c8")
    leg(s, (420, 480), (506, 556), (470, 640), 22, sk)                       # back leg bent
    foot(s, (470, 640), 128, sk, 1, ang=0.61)
    trunk = [(368, 470), (360, 400), (370, 330), (420, 308), (470, 330), (462, 410), (446, 476)]
    body(s, trunk, sk, 65, 4)
    dress = [(358, 420), (420, 400), (470, 420), (496, 520)] + hem(500, 330, 560, 50, 66, 9) + [(334, 520)]
    rag(s, dress, "#2f6b74", 66, 30)
    leg(s, (384, 490), (344, 592), (378, 676), 22, sk)                       # front leg dangling
    foot(s, (378, 676), 128, sk, 1, ang=0.72)
    fairy_head(s, (414, 248), 1.25, p, tilt=-12, hair="#2f6b74", hair_shape="stream")
    arm(s, (378, 326), (300, 250), (340, 166), 17, sk, kind="claw", hr=48, hand_ang=-1.2, side=-1)
    arm(s, (456, 326), (528, 246), (486, 166), 17, sk, kind="claw", hr=48, hand_ang=-1.9)
    return s


def fairy_hexer():
    """Hunched in the air under a toadstool cap, knees drawn up, a long finger
    pointing a curse, a stitched doll dangling from the other claw."""
    s, p = Svg(), FAIRY
    sk = p["skin"]
    hover_shadow(s, 420, 120)
    wing(s, (380, 340), -2.6, 230, 130, "#9a6bb8", 21)                      # drooping moth wings
    wing(s, (440, 340), -0.5, 230, 130, "#9a6bb8", 22)
    wing(s, (380, 370), 2.6, 170, 90, "#9a6bb8", 23)
    wing(s, (440, 370), 0.55, 170, 90, "#9a6bb8", 24)
    leg(s, (380, 480), (300, 520), (330, 630), 22, sk)
    foot(s, (330, 630), 124, sk, -1, ang=0.50)
    trunk = [(372, 480), (356, 400), (380, 330), (440, 312), (490, 340), (476, 420), (452, 484)]
    body(s, trunk, sk, 67, 4)
    ribs(s, 424, 372, 30, 3)
    rag(s, [(350, 330), (420, 300), (500, 330), (480, 380), (440, 370), (420, 410), (400, 370), (360, 390)], "#4a3a30", 68, 20)
    rag(s, [(362, 462), (460, 466), (470, 520), (440, 506), (420, 550), (398, 510), (360, 530)], p["leaf"], 69, 14)
    leg(s, (440, 480), (520, 530), (486, 630), 22, sk)
    foot(s, (486, 630), 124, sk, 1, ang=0.55)
    fairy_head(s, (420, 262), 1.25, p, tilt=10, hair="#6b3a7d", hat="#b3262d")
    s.line("M318 560 L318 620", 2.5)                                         # dangling doll
    s.shape(P([(300, 620), (336, 620), (342, 660), (330, 700), (306, 700), (294, 660)]), "#c9b28a")
    s.line("M304 650 l28 0 M310 670 l6 10 M326 670 l-6 10 M318 620 l0 80", 2.4)
    s.parts.append('<circle cx="310" cy="634" r="3" fill="%s"/><circle cx="326" cy="634" r="3" fill="%s"/>' % (INK, INK))
    arm(s, (380, 340), (300, 410), (318, 500), 17, sk, kind="claw", hr=46, hand_ang=1.7, side=-1)
    arm(s, (476, 344), (560, 404), (620, 352), 18, sk, kind="claw", hr=50, hand_ang=-0.5)   # pointing a curse
    s.glow(690, 300, 14, "#b05ad8")
    return s


def fairy_shaman():
    """A tall grove-keeper: twig antlers, a leaf cloak, one knee drawn up as it
    floats, a staff crowned with a glowing bloom, motes falling from its palm."""
    s, p = Svg(), FAIRY
    sk = p["skin"]
    hover_shadow(s, 420, 130)
    wing(s, (400, 320), -2.2, 260, 110, "#f2c230", 31)
    wing(s, (440, 320), -0.9, 260, 110, "#f2c230", 32)
    staff(s, (560, 740), (588, 140), col=p["bark"], knot=False)
    for a in range(6):   # bloom
        s.shape(P(local((588, 120), a * math.pi / 3, [(0, 0), (26, -14), (46, 0), (26, 14)])), "#e86aa0", sw=3.5)
    s.glow(588, 120, 12, "#f2c230")
    cloak = [(350, 320), (420, 290), (496, 320), (520, 440), (530, 560)] + hem(530, 320, 600, 70, 71, 10) + [(320, 440)]
    rag(s, cloak, p["leaf"], 71, 40)
    for lx, ly in ((360, 420), (440, 380), (480, 500), (380, 540), (450, 590)):
        s.line("M%g %g l14 -10 l14 10" % (lx, ly), 3, "#7a9a3e")
    leg(s, (430, 520), (410, 620), (436, 700), 22, sk)                       # hanging leg
    foot(s, (436, 700), 128, sk, 1, ang=0.66)
    leg(s, (400, 520), (320, 540), (340, 640), 22, sk)                       # knee drawn up
    foot(s, (340, 640), 124, sk, -1, ang=0.50)
    trunk = [(380, 330), (440, 312), (476, 340), (462, 430), (446, 520), (392, 520), (374, 430)]
    body(s, trunk, sk, 73, 3)
    bones(s, [(396, 338), (412, 346), (428, 348), (444, 342)], 6)
    fairy_head(s, (420, 248), 1.25, p, tilt=-6, hair="#dfa226", antlers=True)
    arm(s, (464, 336), (530, 400), (578, 340), 18, sk, kind="grip", hr=44, hand_ang=-1.4)
    arm(s, (384, 340), (300, 380), (232, 360), 18, sk, kind="claw", hr=48, hand_ang=2.6, side=-1)
    for mx, my, mr in ((200, 430, 6), (226, 470, 5), (188, 500, 4), (214, 540, 6), (196, 580, 4)):
        s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="#f2c230" stroke="%s" stroke-width="2"/>' % (mx, my, mr, INK))
    return s


FIGURES = {
    "orc_brute": orc_brute, "orc_minion": orc_minion, "orc_mage": orc_mage, "orc_hexer": orc_hexer,
    "troll_brute": troll_brute, "troll_minion": troll_minion, "troll_mage": troll_mage, "troll_hexer": troll_hexer,
    "fairy_minion": fairy_minion, "fairy_mage": fairy_mage, "fairy_hexer": fairy_hexer, "fairy_shaman": fairy_shaman,
}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "art_source/enemies/svg"
    os.makedirs(out, exist_ok=True)
    for name, fn in FIGURES.items():
        with open(os.path.join(out, name + ".svg"), "w") as f:
            f.write(fn().svg())
        print("svg", name)
