"""Anime/manga render layer for the hero sketches (races, classes, NPCs).

The enemy sketches keep their blocky, straight-sided goblin style; heroes swap
in these primitives instead:

- bowed():  polygons keep their sharp corners (hair tips, chins, cloth hems,
            armour points) but every edge curves gently outward.
- smooth(): closed Catmull-Rom curves for flesh (limbs, hands, feet).
- slender tapered limbs with soft elbows and knees, anime hands (separate
  fingers, or a rounded fist with crease lines) and smooth feet.
- thinner ink, a cleaner cel shade, and fewer, lighter texture strokes.

install(namespace) swaps these into a module that imported the enemy
primitives by name. make_race_art and make_class_art call it on import.
"""
import math

import make_enemy_art as E

INK = E.INK
CLAW = E.CLAW
LINE = 0.66          # ink weight relative to the enemy sketches
_orig_P = E.P
_orig_scratches = E.scratches


# ------------------------------------------------------------------ paths

def _area(pts):
    return sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))


def bowed(pts, bulge=0.07, cap=12.0):
    """Closed path: sharp corners, edges bowed outward."""
    pts = list(pts)
    n = len(pts)
    if n < 3:
        return _orig_P(pts)
    sgn = 1 if _area(pts) > 0 else -1
    d = "M%.1f %.1f" % pts[0]
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        if L < 8:
            d += " L%.1f %.1f" % b
            continue
        k = min(cap, bulge * L) * sgn
        mx, my = (a[0] + b[0]) / 2 + dy / L * k, (a[1] + b[1]) / 2 - dx / L * k
        d += " Q%.1f %.1f %.1f %.1f" % (mx, my, b[0], b[1])
    return d + " Z"


def smooth(pts, closed=True, t=1.0):
    """Catmull-Rom spline through the points as cubic Beziers."""
    pts = list(pts)
    n = len(pts)
    if n < 3:
        return _orig_P(pts)
    d = "M%.1f %.1f" % pts[0]
    last = n if closed else n - 1
    for i in range(last):
        p0 = pts[(i - 1) % n] if (closed or i > 0) else pts[0]
        p1, p2 = pts[i], pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if (closed or i + 2 < n) else pts[-1]
        c1 = (p1[0] + (p2[0] - p0[0]) * t / 6, p1[1] + (p2[1] - p0[1]) * t / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) * t / 6, p2[1] - (p3[1] - p1[1]) * t / 6)
        d += " C%.1f %.1f %.1f %.1f %.1f %.1f" % (c1 + c2 + p2)
    return d + (" Z" if closed else "")


def _dense(pts, widths, per=4):
    out, ws = [], []
    for i in range(len(pts) - 1):
        for k in range(per):
            t = k / per
            out.append(E.lerp(pts[i], pts[i + 1], t))
            ws.append(widths[i] + (widths[i + 1] - widths[i]) * t)
    out.append(pts[-1])
    ws.append(widths[-1])
    return out, ws


def limb(pts, widths, cap=True, cap_steps=3):
    """Smooth tapered outline around a polyline (joints come out rounded)."""
    pts, widths = _dense(pts, widths)
    n = len(pts)
    left, right = [], []
    for i in range(n):
        a, b = pts[max(0, i - 2)], pts[min(n - 1, i + 2)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1
        nx, ny = -dy / L, dx / L
        left.append((pts[i][0] + nx * widths[i], pts[i][1] + ny * widths[i]))
        right.append((pts[i][0] - nx * widths[i], pts[i][1] - ny * widths[i]))
    if not cap:
        return smooth(left + right[::-1])
    def arc(c, w, a0):
        return [(c[0] + math.cos(a0 - math.pi * k / 4) * w, c[1] + math.sin(a0 - math.pi * k / 4) * w) for k in range(1, 4)]
    de = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
    ds = math.atan2(pts[1][1] - pts[0][1], pts[1][0] - pts[0][0])
    return smooth(left + arc(pts[-1], widths[-1], de + math.pi / 2) + right[::-1] + arc(pts[0], widths[0], ds - math.pi / 2))


def capsule(a, b, wa, wb):
    return limb([a, b], [wa, wb])


def scratches(box, n, seed, col=INK, sw=2.2, length=14):
    """Fewer, finer marks: cloth folds rather than punk grit."""
    s = _orig_scratches(box, max(0, int(n * 0.3)), seed, col, sw * 0.6, length * 1.3)
    return '<g opacity="0.55">%s</g>' % s if s else ""


# ------------------------------------------------------------------ ink

class AnimeSvg(E.Svg):
    def shape(self, d, fill, shade=None, sw=5.5, light=(-12, -9), lines=None):
        super().shape(d, fill, shade, max(1.6, sw * LINE), (light[0] * 0.6, light[1] * 0.6), lines)

    def flat(self, d, fill, sw=5.0):
        super().flat(d, fill, max(1.4, sw * LINE))

    def line(self, d, sw=3.0, col=INK):
        super().line(d, max(1.2, sw * LINE) if col == INK else sw * 0.85, col)


# ------------------------------------------------------------------ body parts

def hand(s, wr, ang, r, skin, kind="fist", side=1, claws=False):
    """kind: 'claw' / 'open' (spread fingers), 'fist', 'grip' (closed on a
    haft). r is the old blocky hand size; the drawn hand is a bit smaller."""
    r *= 0.92
    L = lambda pts: E.local(wr, ang, pts, side)
    if kind in ("claw", "open"):
        fingers = [(-0.28, -0.34, 0.6), (-0.1, -0.1, 0.68), (0.08, 0.1, 0.64), (0.25, 0.32, 0.5)]
        for yy, spread, ln in fingers:
            base = (0.42 * r, yy * r)
            midp = (0.42 * r + 0.34 * r * ln / 0.6, (yy + spread * 0.3) * r)
            tip = (0.42 * r + 0.62 * r * ln / 0.6, (yy + spread * 0.55) * r + 0.06 * r)
            p = L([base, midp, tip])
            s.shape(limb(p, [0.085 * r, 0.075 * r, 0.055 * r]), skin, sw=3.6)
            if claws or kind == "claw":
                a = math.atan2(p[2][1] - p[1][1], p[2][0] - p[1][0])
                s.flat(bowed(E.local(p[2], a, [(0, -0.05 * r), (0.16 * r, 0.03 * r), (0, 0.055 * r)])), CLAW, 2.5)
        palm = [(-0.08 * r, -0.27 * r), (0.2 * r, -0.36 * r), (0.48 * r, -0.33 * r), (0.5 * r, 0.3 * r), (0.2 * r, 0.36 * r), (-0.08 * r, 0.26 * r)]
        s.shape(smooth(L(palm)), skin, sw=4)
        th = L([(0.02 * r, 0.24 * r), (0.24 * r, 0.48 * r), (0.46 * r, 0.6 * r)])
        s.shape(limb(th, [0.1 * r, 0.085 * r, 0.06 * r]), skin, sw=3.6)
        return
    # fist / grip: one rounded mass, finger creases, thumb wrapped over
    fist = [(-0.1 * r, -0.3 * r), (0.3 * r, -0.4 * r), (0.62 * r, -0.36 * r), (0.76 * r, -0.12 * r), (0.76 * r, 0.14 * r),
            (0.64 * r, 0.36 * r), (0.3 * r, 0.4 * r), (-0.1 * r, 0.3 * r)]
    s.shape(smooth(L(fist)), skin, sw=4)
    for yy in (-0.2, -0.02, 0.16):
        a, b = L([(0.56 * r, yy * r), (0.74 * r, (yy + 0.02) * r)])
        s.line("M%.1f %.1f L%.1f %.1f" % (a + b), 2.4)
    k = L([(0.5 * r, -0.32 * r), (0.46 * r, 0.0), (0.5 * r, 0.3 * r)])
    s.line("M%.1f %.1f Q%.1f %.1f %.1f %.1f" % (k[0] + k[1] + k[2]), 2.2)
    th = L([(0.08 * r, 0.28 * r), (0.34 * r, 0.42 * r), (0.58 * r, 0.3 * r)])
    s.shape(limb(th, [0.11 * r, 0.1 * r, 0.075 * r]), skin, sw=3.6)


def arm(s, sh, el, wr, w, skin, kind="fist", hr=None, side=1, hand_ang=None):
    """Slender arm: rounded shoulder, slim upper arm, soft elbow, a forearm
    that swells a little and narrows to the wrist."""
    w *= 0.9
    pts = [sh, E.lerp(sh, el, 0.3), el, E.lerp(el, wr, 0.3), wr]
    s.shape(limb(pts, [w * 1.0, w * 0.82, w * 0.6, w * 0.74, w * 0.46]), skin)
    a = math.atan2(el[1] - sh[1], el[0] - sh[0])
    c = E.local(el, a, [(-w * 0.2, -w * 0.05), (w * 0.1, w * 0.25)])
    s.line("M%.1f %.1f L%.1f %.1f" % (c[0] + c[1]), 2)
    fore = E.lerp(el, wr, 0.5)
    ang = hand_ang if hand_ang is not None else math.atan2(wr[1] - fore[1], wr[0] - fore[0])
    hand(s, wr, ang, (hr or w * 2.3) * E.HAND_SCALE, skin, kind, side)


def leg(s, hip, kn, an, w, skin):
    """Long anime leg: full thigh, small knee, a calf curve, a slim ankle."""
    pts = [hip, E.lerp(hip, kn, 0.45), kn, E.lerp(kn, an, 0.3), E.lerp(kn, an, 0.75), an]
    s.shape(limb(pts, [w * 1.0, w * 0.84, w * 0.58, w * 0.7, w * 0.48, w * 0.4]), skin)
    a = math.atan2(kn[1] - hip[1], kn[0] - hip[0])
    c = E.local(kn, a, [(-w * 0.25, -w * 0.2), (w * 0.05, -w * 0.05)])
    s.line("M%.1f %.1f L%.1f %.1f" % (c[0] + c[1]), 2)


def foot(s, an, L, skin, d=1, claws=False, wraps=False):
    """Smooth bare foot in profile; the sole sits 0.36*L below the ankle."""
    g = 0.36 * L
    T = lambda pts: [(an[0] + x * d, an[1] + y) for x, y in pts]
    body = [(-0.2 * L, -0.12 * L), (-0.28 * L, 0.12 * L), (-0.3 * L, g - 0.06 * L), (-0.2 * L, g), (0.3 * L, g + 0.01 * L), (0.66 * L, g),
            (0.8 * L, g - 0.04 * L), (0.78 * L, g - 0.14 * L), (0.56 * L, g - 0.2 * L), (0.22 * L, 0.02 * L), (0.08 * L, -0.12 * L)]
    s.shape(smooth(T(body)), skin, sw=4.4)
    for k in range(3):
        x = 0.6 * L + k * 0.06 * L
        p = T([(x, g - 0.16 * L + k * 0.03 * L), (x + 0.02 * L, g - 0.04 * L)])
        s.line("M%.1f %.1f L%.1f %.1f" % (p[0] + p[1]), 2)
    s.line("M%.1f %.1f Q%.1f %.1f %.1f %.1f" % (T([(-0.14 * L, 0.04 * L)])[0] + T([(-0.06 * L, 0.12 * L)])[0] + T([(0.02 * L, 0.08 * L)])[0]), 2)
    if claws:
        for k in range(3):
            x = 0.66 * L + k * 0.06 * L
            s.flat(bowed(T([(x, g - 0.1 * L), (x + 0.12 * L, g - 0.02 * L), (x + 0.02 * L, g - 0.01 * L)])), CLAW, 2.2)
    if wraps:
        for i in range(3):
            y = -0.02 * L + i * 0.1 * L
            p = T([(-0.28 * L, y + 0.04 * L), (0.2 * L, y + 0.02 * L)])
            s.line("M%.1f %.1f L%.1f %.1f" % (p[0] + p[1]), 6, "#bfb59c")


def install(ns):
    """Swap the anime primitives into a module namespace (a globals() dict)."""
    swaps = {"P": bowed, "limb_path": limb, "capsule": capsule, "scratches": scratches, "hand": hand, "arm": arm, "leg": leg, "Svg": AnimeSvg}
    for k, v in swaps.items():
        if k in ns:
            ns[k] = v
