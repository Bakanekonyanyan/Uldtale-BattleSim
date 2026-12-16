#!/usr/bin/env python3
"""Hero figure library (ground-up rebuild): anime base templates, body types,
races, eye styles, hair styles and a pose rig. Everything draws to SVG.

Proportions follow the user's base template (female and male mannequins,
~7.5 heads tall). One head height is the unit `U` (px). Body types are
parameter sets derived from the base, races layer parts on top, and poses are
joint angles (forward kinematics), so any pose fits any body type.

Used by tools/art/make_hero_sheets.py. Drafts: every number is meant to be
tuned (see docs/ART_PIPELINE.md, "Hero figures").
"""
import math
import random

U = 100.0                 # one head height in px
W, H = 760, 1080          # canvas
CX, GY = 380.0, 1040.0    # centre line, ground line
INK = "#1c1822"
LINEN = "#e4dccb"


# ------------------------------------------------------------------ colour + svg

def darker(c, k):
    c = c.lstrip("#")
    r, g, b = (int(c[i:i + 2], 16) for i in (0, 2, 4))
    return "#%02x%02x%02x" % (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)))


def mix(a, b, t):
    a, b = a.lstrip("#"), b.lstrip("#")
    ca = [int(a[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b[i:i + 2], 16) for i in (0, 2, 4)]
    return "#%02x%02x%02x" % tuple(int(x + (y - x) * t) for x, y in zip(ca, cb))


LW = 0.6                  # global outline weight (references use thin, even ink)
SHADE_TINT = "#5a4a86"    # cel shadows lean cool/violet instead of plain darker


def shade_of(c, k=0.84):
    return mix(darker(c, k + 0.04), SHADE_TINT, 0.14)


class Svg:
    """SVG builder. Between merge_begin() and merge_end() every shape's outline
    is drawn as a halo behind all the fills, so overlapping parts (limbs and
    torso, hair locks) read as one silhouette with a single thin outline."""

    def __init__(self, w=W, h=H):
        self.parts, self.defs, self.n, self.w, self.h = [], [], 0, w, h
        self.mstack = []
        self.texture = True

    def _id(self):
        self.n += 1
        return "k%d" % self.n

    def _out(self, x):
        if self.mstack:
            self.mstack[-1][2].append(x)
        else:
            self.parts.append(x)

    def merge_begin(self):
        self.mstack.append(([], [], []))

    def merge_end(self):
        halos, fills, overs = self.mstack.pop()
        h = "".join(halos)
        # drawing the outline halo twice, nudged down-right, gives the ink a heavier shadow side
        self._out('<g transform="translate(0.7 0.9)">' + h + '</g>' + h + "".join(fills) + "".join(overs))

    def shape(self, d, fill, sw=2.6, shade=True, off=(-6, -4), shade_col=None, lines=""):
        """Fill + hard cel shade (lit from the upper left) + ink outline."""
        sw *= LW
        if shade:
            cid = self._id()
            self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
            body = ('<g clip-path="url(#%s)"><path d="%s" fill="%s"/><path d="%s" fill="%s" transform="translate(%g %g)"/>%s</g>'
                    % (cid, d, shade_col or shade_of(fill), d, fill, off[0], off[1], lines))
        else:
            body = '<path d="%s" fill="%s"/>' % (d, fill)
        if self.mstack:
            if sw:
                self.mstack[-1][0].append('<path d="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (d, INK, INK, 2 * sw))
            self.mstack[-1][1].append(body)
            return
        self.parts.append(body)
        if sw:
            self.parts.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linejoin="round" transform="translate(0.6 0.8)"/>' % (d, INK, sw * 0.9))
            self.parts.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (d, INK, sw))

    def flat(self, d, fill, sw=2.0, op=1.0):
        sw *= LW
        self._out('<path d="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"%s/>'
                  % (d, fill, INK if sw else "none", sw, (' opacity="%g"' % op) if op < 1 else ""))

    def fill(self, d, fill, op=1.0):
        self._out('<path d="%s" fill="%s"%s/>' % (d, fill, (' opacity="%g"' % op) if op < 1 else ""))

    def line(self, d, sw=2.0, col=INK, op=1.0, dash=None):
        sw *= 0.8
        self._out('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round"%s%s/>'
                  % (d, col, sw, (' opacity="%g"' % op) if op < 1 else "", (' stroke-dasharray="%s"' % dash) if dash else ""))

    def raw(self, x):
        self._out(x)

    def clip_begin(self, d):
        cid = self._id()
        self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
        self._out('<g clip-path="url(#%s)">' % cid)

    def group(self, tf):
        self._out('<g transform="%s">' % tf)

    def end(self):
        self._out("</g>")

    def svg(self, pad=0):
        """pad widens the canvas on every side (for poses that reach past it)."""
        W, H = self.w + 2 * pad, self.h + 2 * pad
        flt, use = "", ""
        if self.texture:   # paper grain + soft watercolour blotching, clipped to the figure
            flt = ('<filter id="paper" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">'
                   '<feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" seed="4" result="g"/>'
                   '<feTurbulence type="fractalNoise" baseFrequency="0.012" numOctaves="3" seed="9" result="b"/>'
                   '<feComposite in="g" in2="b" operator="arithmetic" k1="0" k2="0.5" k3="0.5" k4="0" result="n"/>'
                   '<feColorMatrix in="n" type="matrix" values="0.33 0.33 0.33 0 0  0.33 0.33 0.33 0 0  0.33 0.33 0.33 0 0  0 0 0 0 1" result="m"/>'
                   '<feComponentTransfer in="m" result="t"><feFuncR type="linear" slope="0.22" intercept="0.86"/>'
                   '<feFuncG type="linear" slope="0.22" intercept="0.86"/><feFuncB type="linear" slope="0.22" intercept="0.87"/></feComponentTransfer>'
                   '<feBlend in="SourceGraphic" in2="t" mode="multiply" result="x"/>'
                   '<feComposite in="x" in2="SourceGraphic" operator="in"/></filter>')
            use = ' filter="url(#paper)"'
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs>%s%s</defs><g%s><g transform="translate(%d %d)">%s</g></g></svg>'
                % (W, H, W, H, flt, "".join(self.defs), use, pad, pad, "".join(self.parts)))


# ------------------------------------------------------------------ geometry

def add(a, b, k=1.0):
    return (a[0] + b[0] * k, a[1] + b[1] * k)


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def dist(a, b):
    return math.hypot(b[0] - a[0], b[1] - a[1])


def unit(v):
    L = math.hypot(*v) or 1.0
    return (v[0] / L, v[1] / L)


def perp(v):
    """Right-hand normal: for a downward vector this points to screen right."""
    return (v[1], -v[0])


def dirv(deg):
    """0 = straight down, +90 = screen right, 180 = up."""
    a = math.radians(deg)
    return (math.sin(a), math.cos(a))


def rot(p, c, deg):
    a = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))


def poly(pts):
    return "M" + " L".join("%.1f %.1f" % p for p in pts) + " Z"


def smooth(pts, closed=True, corners=(), t=1.0):
    """Catmull-Rom spline through the points; indices in `corners` stay sharp."""
    pts = list(pts)
    n = len(pts)
    if n < 3:
        return poly(pts)
    d = "M%.1f %.1f" % pts[0]
    for i in range(n if closed else n - 1):
        p0 = pts[(i - 1) % n] if (closed or i > 0) else pts[0]
        p1, p2 = pts[i], pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if (closed or i + 2 < n) else pts[-1]
        k1 = 0 if i in corners else t / 6
        k2 = 0 if ((i + 1) % n) in corners else t / 6
        c1 = (p1[0] + (p2[0] - p0[0]) * k1, p1[1] + (p2[1] - p0[1]) * k1)
        c2 = (p2[0] - (p3[0] - p1[0]) * k2, p2[1] - (p3[1] - p1[1]) * k2)
        d += " C%.1f %.1f %.1f %.1f %.1f %.1f" % (c1 + c2 + p2)
    return d + (" Z" if closed else "")


def curve(pts):
    return smooth(pts, closed=False)


def limb_pts(spine, widths, caps=(True, True), per=5):
    """Outline points around a polyline with per-joint half-widths."""
    # a width may be a pair (right-side, left-side) for asymmetric contours
    widths = [w if isinstance(w, tuple) else (w, w) for w in widths]
    sp, wr_, wl_ = [], [], []
    for i in range(len(spine) - 1):
        for k in range(per):
            t = k / per
            t2 = t * t * (3 - 2 * t)   # ease, so bulges read as curves not facets
            sp.append(lerp(spine[i], spine[i + 1], t))
            wr_.append(widths[i][0] + (widths[i + 1][0] - widths[i][0]) * t2)
            wl_.append(widths[i][1] + (widths[i + 1][1] - widths[i][1]) * t2)
    sp.append(spine[-1])
    wr_.append(widths[-1][0])
    wl_.append(widths[-1][1])
    ws = [(x + y) / 2 for x, y in zip(wr_, wl_)]
    n = len(sp)
    L, R = [], []
    for i in range(n):
        a, b = sp[max(0, i - 2)], sp[min(n - 1, i + 2)]
        nx, ny = perp(unit(sub(b, a)))
        L.append((sp[i][0] - nx * wl_[i], sp[i][1] - ny * wl_[i]))
        R.append((sp[i][0] + nx * wr_[i], sp[i][1] + ny * wr_[i]))

    def cap(c, w, frm, d0):
        # half circle around c from the point `frm`, bulging along d0
        a0 = math.atan2(frm[1] - c[1], frm[0] - c[0])
        ad = math.atan2(d0[1], d0[0])
        sgn = 1 if math.sin(ad - a0) > 0 else -1
        return [(c[0] + math.cos(a0 + sgn * math.pi * k / 4) * w, c[1] + math.sin(a0 + sgn * math.pi * k / 4) * w) for k in range(1, 4)]
    out = list(R)
    if caps[1]:
        out += cap(sp[-1], ws[-1], R[-1], unit(sub(sp[-1], sp[-2])))
    out += L[::-1]
    if caps[0]:
        out += cap(sp[0], ws[0], L[0], unit(sub(sp[0], sp[1])))
    return out


def limb(spine, widths, caps=(True, True)):
    return smooth(limb_pts(spine, widths, caps))


def lock(root, tip, w, bend=0.0, root2=None):
    """A hair lock / tuft / spike: a curved blade from a root to a sharp tip."""
    d = sub(tip, root)
    L = math.hypot(*d) or 1
    n = perp(unit(d))
    a = add(root, n, w / 2) if root2 is None else root
    b = add(root, n, -w / 2) if root2 is None else root2
    m = add(add(root, d, 0.5), n, bend * L * 0.3)
    ca = add(m, n, w * 0.55)
    cb = add(m, n, -w * 0.45)
    return "M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1f Z" % (a + ca + tip + cb + b)


def lock_edge(root, tip, w, bend=0.0, side=1, t0=0.4, t1=0.96):
    """Points along one edge of a lock(), from t0 to near the tip (for strand lines)."""
    d = sub(tip, root)
    L = math.hypot(*d) or 1
    n = perp(unit(d))
    a = add(root, n, side * w / 2)
    m = add(add(root, d, 0.5), n, bend * L * 0.3)
    c = add(m, n, w * (0.55 if side > 0 else -0.45))
    q = lambda t: ((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * c[0] + t * t * tip[0], (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * c[1] + t * t * tip[1])
    return [q(t0 + (t1 - t0) * k / 5) for k in range(6)]


def tufts(a, b, n, depth, out_dir, seed=1):
    """Zig-zag fur edge from a to b, spikes pointing along out_dir."""
    r = random.Random(seed)
    pts = []
    for i in range(2 * n + 1):
        p = lerp(a, b, i / (2 * n))
        if i % 2:
            p = add(p, out_dir, depth * r.uniform(0.6, 1.1))
        pts.append(p)
    return pts


# ------------------------------------------------------------------ body types
# All widths are half-widths in head units. H = height in heads. md = muscle
# definition (0 none .. 4 shredded). Female values measured off the template.

BASE = {
    "f": dict(H=7.45, nw=0.12, shw=0.62, chest=0.52, ww=0.40, hw=0.66, bust=1.0, belly=0.0, thigh=0.30, knee=0.145, calf=0.17, ankle=0.072,
              ua=0.12, fa=0.105, wrist=0.068, md=0, hand=0.6, foot=1.1, ribs=0, traps=0),
    "m": dict(H=7.65, nw=0.17, shw=0.76, chest=0.66, ww=0.52, hw=0.57, bust=0.0, belly=0.0, thigh=0.31, knee=0.165, calf=0.2, ankle=0.088,
              ua=0.15, fa=0.13, wrist=0.085, md=1, hand=0.68, foot=1.2, ribs=0, traps=0),
}
LENGTHS = {   # base segment lengths (head units, before height scaling)
    "f": dict(ua=1.06, fa=0.97, th=1.8, sh=2.0, spine=1.83, neckc=0.82, crotch=0.27, sole=0.44, hipj=0.33),
    "m": dict(ua=1.28, fa=1.03, th=1.75, sh=1.95, spine=2.05, neckc=0.85, crotch=0.30, sole=0.48, hipj=0.30),
}
BODY_TYPES = {
    "f": {
        "classic": {},
        "full_figure": dict(H=7.2, chest=0.6, ww=0.52, hw=0.84, bust=1.45, belly=0.18, thigh=0.39, knee=0.17, calf=0.21, ankle=0.085, ua=0.155, fa=0.125, wrist=0.075),
        "athletic": dict(shw=0.68, chest=0.57, ww=0.44, hw=0.67, bust=0.9, thigh=0.33, calf=0.2, ua=0.14, fa=0.12, md=2, traps=1),
        "tall_thin": dict(H=8.05, shw=0.58, chest=0.46, ww=0.34, hw=0.56, bust=0.75, thigh=0.25, knee=0.125, calf=0.14, ankle=0.062, ua=0.1, fa=0.088, wrist=0.058),
        "petite": dict(H=6.7, shw=0.56, chest=0.47, ww=0.37, hw=0.6, bust=0.8, thigh=0.28, ua=0.11, fa=0.095),
    },
    "m": {
        "very_lean": dict(shw=0.7, chest=0.56, ww=0.43, hw=0.5, thigh=0.25, knee=0.14, calf=0.16, ua=0.11, fa=0.1, wrist=0.075, md=1, ribs=1, nw=0.14),
        "lean": dict(shw=0.72, chest=0.6, ww=0.46, hw=0.52, thigh=0.27, calf=0.17, ua=0.125, fa=0.112, md=1),
        "slim": dict(shw=0.72, chest=0.6, ww=0.5, hw=0.55, thigh=0.28, calf=0.18, ua=0.13, fa=0.115, md=0),
        "toned": dict(shw=0.76, chest=0.65, ww=0.5, md=2),
        "average": {},
        "soft": dict(chest=0.68, ww=0.6, hw=0.62, belly=0.22, thigh=0.33, ua=0.16, md=0),
        "chubby": dict(shw=0.78, chest=0.74, ww=0.72, hw=0.68, belly=0.45, bust=0.4, thigh=0.37, calf=0.22, ua=0.18, fa=0.145, md=0, nw=0.19),
        "heavy": dict(shw=0.84, chest=0.84, ww=0.88, hw=0.78, belly=0.75, bust=0.6, thigh=0.43, knee=0.2, calf=0.26, ankle=0.1, ua=0.21, fa=0.17, wrist=0.1, md=0, nw=0.21),
        "fit": dict(shw=0.8, chest=0.7, ww=0.5, md=2, ua=0.16, fa=0.14),
        "athletic": dict(shw=0.84, chest=0.75, ww=0.52, hw=0.57, md=3, ua=0.175, fa=0.15, thigh=0.34, calf=0.22, traps=1),
        "muscular": dict(shw=0.92, chest=0.84, ww=0.57, hw=0.6, md=3, ua=0.21, fa=0.175, wrist=0.095, thigh=0.38, knee=0.18, calf=0.25, nw=0.21, traps=2),
        "very_muscular": dict(shw=1.02, chest=0.95, ww=0.62, hw=0.64, md=4, ua=0.25, fa=0.2, wrist=0.105, thigh=0.43, knee=0.2, calf=0.28, ankle=0.1, nw=0.25, traps=3),
    },
}


def body_params(sex, btype, race=None):
    B = dict(BASE[sex])
    B.update(BODY_TYPES[sex].get(btype, {}))
    B["sex"] = sex
    if race:
        r = RACES[race]
        wm = r.get("width", {}).get(sex, 1.0)
        for k in ("shw", "chest", "ww", "hw", "thigh", "knee", "calf", "ankle", "ua", "fa", "wrist", "nw"):
            B[k] *= wm
        if sex in r.get("height", {}):    # race base height; the body type still adds its own offset
            B["H"] = r["height"][sex] + (B["H"] - BASE[sex]["H"]) * (r["height"][sex] - 1) / (BASE[sex]["H"] - 1)
    return B


def lengths(B):
    L = dict(LENGTHS[B["sex"]])
    k = (B["H"] - 1.0) / (BASE[B["sex"]]["H"] - 1.0)
    for key in ("ua", "fa", "th", "sh", "spine", "neckc", "crotch"):
        L[key] *= k
    L["sole"] *= k ** 0.5
    L["k"] = k
    return L


# ------------------------------------------------------------------ pose rig (forward kinematics)
# Angles in degrees, absolute: 0 = pointing down, +90 = screen right, 180 = up.
# ts = spine lean (positive leans to screen right), hn = extra head tilt.

def std_pose(B):
    """Relaxed standing template pose with the arms clearing the body."""
    L = lengths(B)
    base_ua = 8.7 if B["sex"] == "f" else 5.0
    need_el = max(B["chest"], B["ww"] * 1.04 + B["belly"] * 0.18) + B["ua"] * 0.9 + 0.03
    ua = max(base_ua, math.degrees(math.asin(max(-1, min(1, (need_el - B["shw"]) / L["ua"])))))
    elx = B["shw"] + math.sin(math.radians(ua)) * L["ua"]
    need_wr = max(B["hw"], B["ww"] + B["belly"] * 0.25) + B["fa"] * 0.95 + 0.05
    fa = max(ua + 1.5, math.degrees(math.atan2(need_wr - elx, L["fa"])))
    return dict(ts=0, hn=0, pel=(0, 0), l_ua=-ua, l_fa=-fa, r_ua=ua, r_fa=fa, l_th=-1, l_sh=1, r_th=1, r_sh=-1,
                l_hand=("relaxed", 0), r_hand=("relaxed", 0), l_foot=("front", -1, -8), r_foot=("front", 1, 8))


def rig(B, pose):
    """Joint positions in px."""
    L = lengths(B)
    P0 = (CX, GY - (L["sole"] + L["sh"] + L["th"]) * U)
    P = add(P0, pose.get("pel", (0, 0)), U)
    up = dirv(180 + pose.get("ts", 0))
    down = (-up[0], -up[1])
    R = perp(down)
    N = add(P, up, L["spine"] * U)
    J = dict(P=P, N=N, up=up, down=down, R=R)
    J["C"] = add(P, down, L["crotch"] * U)
    shw = B["shw"] * U
    for s, sg in (("l", -1), ("r", 1)):
        sh = add(add(N, R, sg * shw), down, 0.05 * U)
        el = add(sh, dirv(pose[s + "_ua"]), L["ua"] * U)
        wr = add(el, dirv(pose[s + "_fa"]), L["fa"] * U)
        hp = add(P, R, sg * L["hipj"] * U)
        kn = add(hp, dirv(pose[s + "_th"]), L["th"] * U)
        an = add(kn, dirv(pose[s + "_sh"]), L["sh"] * U)
        J.update({"sh_" + s: sh, "el_" + s: el, "wr_" + s: wr, "hip_" + s: hp, "kn_" + s: kn, "an_" + s: an})
    head_ang = pose.get("ts", 0) + pose.get("hn", 0)
    J["head_ang"] = head_ang
    J["neck_top"] = add(N, dirv(180 + head_ang), 0.42 * U)
    J["head"] = add(N, dirv(180 + head_ang), L["neckc"] * U)
    if not pose.get("air"):   # plant the lowest foot
        low = max(J["an_l"][1], J["an_r"][1])
        dy = (GY - L["sole"] * U) - low
        for k, v in list(J.items()):
            if isinstance(v, tuple) and len(v) == 2 and k not in ("up", "down", "R"):
                J[k] = (v[0], v[1] + dy)
    J["L"] = L
    return J


def T(J, t, x):
    """Torso frame: t = 0 at the neck base .. 1 at the crotch, x in head units."""
    return add(lerp(J["N"], J["C"], t), J["R"], x * U)


# ------------------------------------------------------------------ bodies

def torso_outline(B, J):
    f = B["sex"] == "f"
    side = []
    if f:
        side = [(0.0, B["nw"]), (0.03, B["nw"] + 0.2 * B["shw"] / 0.62)]
        mid = [(0.16, B["chest"]), (0.25, B["chest"] * 1.01 + B["bust"] * 0.03), (0.34, B["chest"] * 0.92), (0.52, B["ww"]),
               (0.7, (B["ww"] + B["hw"]) / 2 * 1.04), (0.83, B["hw"]), (0.93, B["hw"] * 0.93), (1.0, 0.07)]
    else:
        side = [(0.0, B["nw"]), (0.03, B["nw"] + (B["shw"] - B["nw"]) * (0.42 + 0.06 * B["traps"]))]
        mid = [(0.18, B["chest"]), (0.3, B["chest"] * 0.99), (0.46, (B["chest"] + B["ww"]) / 2), (0.62, B["ww"]),
               (0.82, B["hw"]), (0.93, B["hw"] * 0.96), (1.0, 0.07)]
    if B["belly"]:
        mid = [(t, x + B["belly"] * 0.22 * math.exp(-((t - 0.66) / 0.18) ** 2)) for t, x in mid]
    pts = []
    for sg, s in ((1, "r"), (-1, "l")):
        sh = J["sh_" + s]
        seq = [T(J, t, sg * x) for t, x in side]
        seq += [add(add(sh, J["up"], 0.09 * U), J["R"], -sg * 0.1 * U), add(add(sh, J["R"], sg * 0.02 * U), J["down"], 0.1 * U)]
        seq += [T(J, t, sg * x) for t, x in mid]
        pts.append(seq)
    right, left = pts
    return right + [T(J, 1.03, 0)] + left[::-1]


def _outer_is_right(J, a, b):
    """True if the +perp side of segment a->b faces away from the body's centre line."""
    n = perp(unit(sub(b, a)))
    cx = (J["N"][0] + J["C"][0]) / 2
    return (a[0] - cx) * n[0] >= 0 if abs(a[0] - cx) > 2 else n[0] > 0


def _pairs(ws, outer_right):
    return [(o, i) if outer_right else (i, o) for o, i in ws]


def leg_shape(B, J, s, skin_override=None):
    """Thigh, knee and calf with different outer and inner profiles:
    outer calf peaks high, inner calf low; inner knee bulges above the joint."""
    hp, kn, an = J["hip_" + s], J["kn_" + s], J["an_" + s]
    top = add(hp, unit(sub(hp, kn)), 0.22 * U)
    sp = [top, hp, lerp(hp, kn, 0.45), lerp(hp, kn, 0.82), kn, lerp(kn, an, 0.24), lerp(kn, an, 0.44), lerp(kn, an, 0.78), an]
    th, k, c, a = B["thigh"], B["knee"], B["calf"], B["ankle"]
    ws = [(th * 1.04, th * 1.02), (th * 1.04, th * 0.96), (th * 0.9, th * 0.8), (k * 1.16, k * 1.3), (k * 1.02, k * 0.98),
          (c * 1.12, c * 0.94), (c * 0.94, c * 1.04), (c * 0.62, c * 0.66), (a, a * 1.04)]
    return sp, [(o * U, i * U) for o, i in _pairs(ws, _outer_is_right(J, hp, kn))]


def arm_shape(B, J, s):
    """Deltoid cap and biceps on the upper arm, brachioradialis swell below the elbow."""
    sh, el, wr = J["sh_" + s], J["el_" + s], J["wr_" + s]
    sp = [sh, lerp(sh, el, 0.16), lerp(sh, el, 0.5), lerp(sh, el, 0.86), el, lerp(el, wr, 0.24), lerp(el, wr, 0.68), wr]
    ua, fa, wq, md = B["ua"], B["fa"], B["wrist"], B["md"]
    ws = [(ua * 1.12, ua * 1.0), (ua * (1.16 + 0.04 * md), ua * 0.98), (ua * 0.96, ua * (1.0 + 0.05 * md)), (ua * 0.84, ua * 0.84),
          (ua * 0.8, ua * 0.76), (fa * (1.1 + 0.03 * md), fa * 1.0), (fa * 0.84, fa * 0.78), (wq, wq)]
    return sp, [(o * U, i * U) for o, i in _pairs(ws, _outer_is_right(J, sh, el))]


# hands: x along the hand (wrist -> fingertips), y across; units of hand length

HAND = {
    "relaxed": [(0, -0.12), (0.16, -0.16), (0.42, -0.18), (0.7, -0.14), (0.92, -0.06), (1.0, 0.01), (0.93, 0.08), (0.7, 0.12), (0.46, 0.14), (0.24, 0.14), (0, 0.12)],
    "fist": [(0, -0.15), (0.2, -0.22), (0.46, -0.25), (0.6, -0.2), (0.66, -0.04), (0.64, 0.14), (0.5, 0.24), (0.22, 0.23), (0, 0.15)],
}


def hand(s, wr, ang, kind, Lh, col, thumb=1, claws=None, paw=False):
    """ang: direction the hand points (degrees, 0 = down)."""
    d = dirv(ang)
    n = perp(d)
    Q = lambda x, y: add(add(wr, d, x * Lh), n, y * Lh * thumb)
    sw = 2.4
    if kind == "open":
        for i, (yy, spr, ln) in enumerate(((-0.17, -0.2, 0.52), (-0.06, -0.06, 0.6), (0.05, 0.06, 0.57), (0.15, 0.18, 0.46))):
            a = Q(0.42, yy)
            m = Q(0.42 + ln * 0.5, yy + spr * 0.45)
            t = Q(0.42 + ln, yy + spr)
            s.shape(limb([a, m, t], [0.055 * Lh, 0.048 * Lh, 0.036 * Lh]), col, sw=2.0, off=(-3, -2))
            if claws:
                cd = unit(sub(t, m))
                s.flat(poly([add(t, perp(cd), 0.03 * Lh), add(t, cd, 0.12 * Lh), add(t, perp(cd), -0.03 * Lh)]), claws, 1.4)
        palm = [Q(0, -0.13), Q(0.2, -0.2), Q(0.45, -0.21), Q(0.48, 0.0), Q(0.45, 0.2), Q(0.2, 0.2), Q(0, 0.13)]
        s.shape(smooth(palm), col, sw=sw, off=(-4, -3))
        s.shape(limb([Q(0.1, 0.14), Q(0.3, 0.3), Q(0.44, 0.42)], [0.07 * Lh, 0.058 * Lh, 0.042 * Lh]), col, sw=2.0, off=(-3, -2))
        return
    if kind not in ("fist", "grip"):
        # relaxed: palm, three visible fingers curling a little toward the thumb, thumb
        palm = [Q(0, -0.12), Q(0.2, -0.15), Q(0.5, -0.15), Q(0.56, 0.0), Q(0.5, 0.13), Q(0.2, 0.15), Q(0, 0.12)]
        s.shape(smooth(palm), col, sw=sw, off=(-4, -3))
        fingers = ((-0.1, 0.44), (-0.03, 0.5), (0.045, 0.45), (0.1, 0.36))
        for i, (yy, ln) in enumerate(fingers):
            k0 = Q(0.46, yy)
            m = Q(0.46 + ln * 0.5, yy + 0.03)
            t = Q(0.46 + ln * 0.9, yy + 0.09)
            s.shape(limb([k0, m, t], [0.052 * Lh, 0.046 * Lh, 0.036 * Lh]), col, sw=2.0, off=(-3, -2))
        for yy in (-0.065, 0.008, 0.075):   # gaps between the fingers
            s.line(curve([Q(0.62, yy + 0.01), Q(0.78, yy + 0.04), Q(0.88, yy + 0.08)]), 1.2, INK, 0.75)
        s.shape(limb([Q(0.1, 0.12), Q(0.3, 0.22), Q(0.5, 0.24), Q(0.6, 0.2)], [0.07 * Lh, 0.062 * Lh, 0.05 * Lh, 0.038 * Lh]), col, sw=2.0, off=(-3, -2))
        s.line(curve([Q(0.32, 0.17), Q(0.46, 0.18)]), 1.1, INK, 0.6)
        tips = [Q(0.86, -0.02), Q(0.92, 0.06), Q(0.85, 0.13)]
        if paw:
            for p in tips[:2]:
                s.line(curve([lerp(p, Q(0.5, 0), 0.35), p]), 1.4)
        if claws:
            for p in tips:
                cd = unit(sub(p, Q(0.4, 0)))
                s.flat(poly([add(p, perp(cd), 0.035 * Lh), add(p, cd, 0.13 * Lh), add(p, perp(cd), -0.035 * Lh)]), claws, 1.4)
        return
    pts = HAND["fist"]
    s.shape(smooth([Q(x, y) for x, y in pts]), col, sw=sw, off=(-4, -3))
    if kind in ("fist", "grip"):
        for yy in (-0.12, 0.0, 0.12):
            s.line(curve([Q(0.48, yy), Q(0.62, yy + 0.01)]), 1.6)
        s.line(curve([Q(0.44, -0.2), Q(0.42, 0.0), Q(0.44, 0.2)]), 1.4)
        s.shape(smooth([Q(0.08, 0.14), Q(0.3, 0.27), Q(0.48, 0.25), Q(0.5, 0.16), Q(0.3, 0.12)]), col, sw=2.0, off=(-3, -2))
        tips = [Q(0.64, -0.14), Q(0.66, 0.0), Q(0.64, 0.12)]
    else:
        s.line(curve([Q(0.52, -0.06), Q(0.7, -0.05), Q(0.88, -0.02)]), 1.5)
        s.line(curve([Q(0.54, 0.05), Q(0.7, 0.07), Q(0.86, 0.08)]), 1.5)
        s.shape(smooth([Q(0.14, 0.1), Q(0.3, 0.2), Q(0.48, 0.22), Q(0.55, 0.18), Q(0.44, 0.12), Q(0.26, 0.09)]), col, sw=2.0, off=(-3, -2))
        tips = [Q(0.94, -0.06), Q(1.0, 0.01), Q(0.94, 0.08)]
    if paw:
        for p in tips[:2]:
            s.line(curve([lerp(p, Q(0.5, 0), 0.35), p]), 1.4)
    if claws:
        for p in tips:
            cd = unit(sub(p, Q(0.4, 0)))
            s.flat(poly([add(p, perp(cd), 0.035 * Lh), add(p, cd, 0.13 * Lh), add(p, perp(cd), -0.035 * Lh)]), claws, 1.4)


def foot_front(s, an, B, J, side, col, out_deg=8, paw=False, claws=None):
    """Foot seen from the front, turned out a little; the big toe faces inward."""
    L = J["L"]
    sz = B["foot"] * U
    h = L["sole"] * U
    aw = B["ankle"] * U
    m = 1 if side == "l" else -1          # +x local = toward the body's centre
    pts = [(-aw * 1.0, -0.04 * U), (-aw * 1.2, 0.32 * h), (-aw * 1.05, 0.5 * h), (-0.13 * sz, 0.76 * h), (-0.15 * sz, 0.92 * h),
           (-0.11 * sz, h), (0.03 * sz, h + 1), (0.13 * sz, h), (0.17 * sz, 0.9 * h), (0.14 * sz, 0.72 * h), (aw * 1.25, 0.26 * h), (aw * 1.0, -0.04 * U)]
    tf = lambda p: rot(add(an, (p[0] * m, p[1])), an, -out_deg * 0.5 * m)
    s.shape(smooth([tf(p) for p in pts]), col, sw=2.4, off=(-4, -3))
    if paw:
        for x in (-0.05, 0.05):
            s.line(curve([tf((x * sz, 0.78 * h)), tf((x * sz, 0.98 * h))]), 1.4)
    else:
        for x, y0 in ((0.07, 0.8), (-0.0, 0.86), (-0.06, 0.88)):
            s.line(curve([tf((x * sz, y0 * h)), tf((x * sz + 1, 0.99 * h))]), 1.1, INK, 0.8)
        s.line(curve([tf((aw * 0.7, 0.12 * h)), tf((aw * 1.05, 0.3 * h))]), 1.1, INK, 0.6)   # inner ankle bone
    if claws:
        for x in (-0.07, 0.0, 0.07):
            p = tf((x * sz, h))
            s.flat(poly([add(p, (-3, -2)), add(p, (0, 7)), add(p, (3, -2))]), claws, 1.2)


def foot_side(s, an, B, J, d, col, ang=0.0, paw=False, claws=None):
    """Foot in profile (for posed legs); d = +1 toes to screen right."""
    L = J["L"]
    Lf = B["foot"] * 0.8 * U
    g = L["sole"] * U
    pts = [(-0.2 * Lf, -0.1 * Lf), (-0.27 * Lf, 0.4 * g), (-0.28 * Lf, 0.85 * g), (-0.2 * Lf, g), (0.3 * Lf, g + 1), (0.66 * Lf, g),
           (0.8 * Lf, g - 0.04 * Lf), (0.78 * Lf, g - 0.14 * Lf), (0.56 * Lf, g - 0.2 * Lf), (0.22 * Lf, 0.25 * g), (0.08 * Lf, -0.1 * Lf)]
    w = [rot((an[0] + x * d, an[1] + y), an, ang * d) for x, y in pts]
    s.shape(smooth(w), col, sw=2.4, off=(-4, -3))
    if not paw:
        for k in range(3):
            x = 0.62 + k * 0.05
            p, q = rot((an[0] + x * Lf * d, an[1] + g - 0.14 * Lf + k * 0.03 * Lf), an, ang * d), rot((an[0] + (x + 0.02) * Lf * d, an[1] + g - 0.03 * Lf), an, ang * d)
            s.line(curve([p, q]), 1.3)
    if claws:
        for k in range(3):
            p = rot((an[0] + (0.74 + k * 0.03) * Lf * d, an[1] + g - (0.12 - k * 0.04) * Lf), an, ang * d)
            s.flat(poly([add(p, (0, -3)), add(p, (8 * d, 2)), add(p, (0, 3))]), claws, 1.2)


# ------------------------------------------------------------------ eyes
# Eye-local units: eye width = 1, x from -0.5 (inner corner) to +0.5 (outer),
# y down. Styles are drawn from the user's eye reference sheet.

EYE_STYLES = {
    # Built from the style references (Gachiakuta, Dungeon Meshi): a round iris
    # with a dark ring and a small pupil, one small highlight at most, a heavy
    # tapered upper lid with an outer flick, a thin partial lower lid.
    #   h/hb: upper/lower lid height, ti/to: inner/outer corner y, ir: iris
    #   radius, ix/iy: iris offset, lw: upper lid weight, flick: outer flick,
    #   lower: lower-lid coverage, bags: under-eye line, lid: upper lid cuts the iris
    "shonen":  dict(h=0.36, hb=0.26, ti=0.04, to=-0.04, ir=0.27, ix=0.02, iy=0.02, lw=0.1, flick=0.1, lower=0.55, crease=True, brow="straight"),
    "shoujo":  dict(h=0.44, hb=0.4, ti=0.06, to=0.0, ir=0.3, ix=0.02, iy=0.03, lw=0.1, flick=0.12, lower=0.7, crease=True, brow="arched", lash=2),
    "sharp":   dict(h=0.26, hb=0.2, ti=0.08, to=-0.12, ir=0.23, ix=0.0, iy=0.0, lw=0.12, flick=0.14, lower=0.5, crease=False, brow="angry", lid=0.3),
    "tareme":  dict(h=0.38, hb=0.28, ti=-0.04, to=0.12, ir=0.27, ix=0.02, iy=0.05, lw=0.09, flick=0.06, lower=0.55, crease=True, brow="soft", bags=True),
    "tsurime": dict(h=0.34, hb=0.24, ti=0.1, to=-0.16, ir=0.25, ix=0.02, iy=0.02, lw=0.11, flick=0.14, lower=0.5, crease=True, brow="angled"),
    "sleepy":  dict(h=0.3, hb=0.28, ti=0.04, to=0.02, ir=0.27, ix=0.02, iy=0.1, lw=0.12, flick=0.06, lower=0.6, crease=True, brow="soft", lid=0.45, bags=True),
    "sanpaku": dict(h=0.38, hb=0.32, ti=0.04, to=-0.06, ir=0.17, ix=0.0, iy=-0.04, lw=0.11, flick=0.1, lower=0.75, crease=False, brow="angry", bags=True, hl=0),
    "round":   dict(h=0.5, hb=0.48, ti=0.02, to=0.0, ir=0.26, ix=0.0, iy=0.02, lw=0.09, flick=0.04, lower=0.85, crease=False, brow="thick", hl=1),
    "fox":     dict(h=0.12, hb=0.05, ti=0.1, to=-0.2, ir=0.18, ix=0.0, iy=0.0, lw=0.11, flick=0.14, lower=0.0, crease=False, brow="angled", smile=True),
    "fierce":  dict(h=0.28, hb=0.22, ti=0.1, to=-0.1, ir=0.21, ix=0.0, iy=0.0, lw=0.14, flick=0.12, lower=0.7, crease=True, brow="thick", lid=0.25, bags=True, hl=0),
    "elegant": dict(h=0.3, hb=0.24, ti=0.06, to=-0.08, ir=0.26, ix=0.03, iy=0.06, lw=0.12, flick=0.16, lower=0.55, crease=True, brow="arched", lid=0.35, lash=3),
    "gentle":  dict(h=0.4, hb=0.32, ti=0.0, to=0.04, ir=0.29, ix=0.02, iy=0.04, lw=0.08, flick=0.06, lower=0.6, crease=True, brow="soft"),
}


def _tapered(s, pts, w0, w1, wmid, col=None):
    """A stroke drawn as a filled shape whose weight runs w0 -> wmid -> w1."""
    n = len(pts)
    L, R = [], []
    for i in range(n):
        a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        nx, ny = perp(unit(sub(b, a)))
        t = i / (n - 1)
        w = (w0 + (wmid - w0) * (t / 0.5)) if t < 0.5 else (wmid + (w1 - wmid) * ((t - 0.5) / 0.5))
        L.append((pts[i][0] - nx * w / 2, pts[i][1] - ny * w / 2))
        R.append((pts[i][0] + nx * w / 2, pts[i][1] + ny * w / 2))
    s.fill(smooth(L + R[::-1]), col or INK)


def _bez(pts, k=8):
    """Sample a smooth curve through pts (Catmull-Rom) into k points per span."""
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2 = pts[max(0, i - 1)], pts[i], pts[i + 1]
        p3 = pts[min(len(pts) - 1, i + 2)]
        for j in range(k):
            t = j / k
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[c] + (-p0[c] + p2[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t2 + (-p0[c] + 3 * p1[c] - 3 * p2[c] + p3[c]) * t3) for c in (0, 1)))
    out.append(pts[-1])
    return out


def eye(s, c, w, style, iris, side, slit=False, glow=False, sclera="#f8f5ee"):
    st = EYE_STYLES[style]
    X = lambda x, y: (c[0] + side * x * w, c[1] + y * w)
    h, hb, ti, to = st["h"], st["hb"], st["ti"], st["to"]
    top = [X(-0.5, ti), X(-0.3, -h * 0.8), X(0.02, -h), X(0.32, -h * 0.82 + to * 0.4), X(0.52, to)]
    bot = [X(0.52, to), X(0.3, hb * 0.85 + to * 0.3), X(0.0, hb), X(-0.3, hb * 0.75), X(-0.5, ti)]
    ink = INK
    if st.get("smile"):   # closed, smiling eye
        _tapered(s, _bez([X(-0.5, 0.06), X(-0.1, -0.12), X(0.3, -0.1), X(0.6, 0.0)]), w * 0.03, w * 0.04, w * st["lw"])
        return
    opening = smooth(top + bot[1:-1], corners=(0, len(top) - 1))
    s.fill(opening, iris if glow else sclera)
    if not glow:
        ix, iy = X(st["ix"], st["iy"])
        r = st["ir"] * w
        s.clip_begin(opening)
        s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (ix, iy, r, iris))
        s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-width="%.1f"/>' % (ix, iy, r * 0.82, mix(iris, "#ffffff", 0.25), r * 0.12))
        s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-width="%.1f"/>' % (ix, iy, r, darker(iris, 0.35), max(1.2, r * 0.16)))
        if slit:
            s.raw('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>' % (ix, iy, r * 0.16, r * 0.78, ink))
        else:
            s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (ix, iy, r * 0.38, ink))
        # the upper lid casts a hard shadow over the top of the eye
        s.fill(smooth(top + [X(0.52, to + h * 0.32), X(0.0, -h * 0.62), X(-0.5, ti + h * 0.2)], corners=(0, len(top) - 1)), darker(sclera, 0.62), 0.55)
        if st.get("lid"):
            s.fill(smooth(top + [X(0.52, to + h * st["lid"] * 1.6), X(0.0, -h + h * st["lid"] * 2.2), X(-0.5, ti + h * st["lid"])], corners=(0, len(top) - 1)), mix(darker(iris, 0.4), INK, 0.3), 0.55)
        if st.get("hl", 1):
            s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#ffffff"/>' % (ix + side * r * 0.36, iy - r * 0.36, r * 0.2))
        s.end()
    # upper lid: heavy, tapered, with a flick past the outer corner
    lid = _bez(top[:-1] + [X(0.52 + st["flick"] * 0.6, to - st["flick"] * 0.35)])
    _tapered(s, lid, w * 0.02, w * 0.05, w * st["lw"])
    for k in range(st.get("lash", 0)):   # a few separate lashes at the outer corner
        a = X(0.32 + 0.07 * k, -h * 0.72 + to * 0.5 + 0.05 * k)
        _tapered(s, [a, X(0.42 + 0.1 * k, -h * 0.95 + to * 0.5 + 0.05 * k - 0.06)], w * 0.035, w * 0.005, w * 0.025)
    # lower lid: thin, from the outer corner most of the way in, with a gap
    if st["lower"]:
        lo = _bez([X(0.48, to + 0.03), X(0.3, hb * 0.86 + to * 0.3), X(0.0, hb * 1.02), X(-0.3, hb * 0.78)])
        _tapered(s, lo[:max(3, int(len(lo) * st["lower"]))], w * 0.035, w * 0.012, w * 0.03)
    if st["crease"]:
        s.line(curve([X(-0.2, -h - 0.1), X(0.12, -h - 0.15), X(0.42, -h * 0.8 - 0.08 + to * 0.4)]), max(1.0, w * 0.03), INK, 0.7)
    if st.get("bags"):   # Gachiakuta-style under-eye line
        s.line(curve([X(0.32, hb + 0.14), X(0.0, hb + 0.2), X(-0.28, hb + 0.14)]), max(1.0, w * 0.028), INK, 0.55)


def brow(s, c, w, kind, col, side, lift=0.0):
    X = lambda x, y: (c[0] + side * x * w, c[1] + y * w)
    shapes = {
        "straight": ([X(-0.45, 0.02), X(0.0, -0.06), X(0.5, -0.02)], 0.07),
        "arched": ([X(-0.45, 0.04), X(0.0, -0.1), X(0.5, 0.0)], 0.05),
        "angry": ([X(-0.45, 0.12), X(0.0, -0.02), X(0.5, -0.12)], 0.08),
        "angled": ([X(-0.45, 0.06), X(0.05, -0.06), X(0.5, -0.12)], 0.065),
        "soft": ([X(-0.45, -0.02), X(0.0, -0.08), X(0.5, -0.02)], 0.05),
        "thick": ([X(-0.48, 0.1), X(0.0, -0.04), X(0.52, -0.1)], 0.12),
    }
    pts, th = shapes[kind]
    pts = [(p[0], p[1] - lift * w) for p in pts]
    s.raw('<path d="%s" fill="%s" stroke="%s" stroke-width="1"/>' % (lock(pts[0], pts[2], th * w * 1.6, bend=-0.3), col, INK))


def mouth(s, c, w, kind, fang=False, lip="#b85a5a"):
    x, y = c
    if kind == "smile":
        s.line(curve([(x - 0.5 * w, y - 0.08 * w), (x, y + 0.12 * w), (x + 0.5 * w, y - 0.08 * w)]), 2.0)
    elif kind == "neutral":
        s.line(curve([(x - 0.35 * w, y), (x, y + 0.03 * w), (x + 0.35 * w, y)]), 2.0)
    elif kind == "smirk":
        s.line(curve([(x - 0.4 * w, y + 0.02 * w), (x + 0.1 * w, y + 0.06 * w), (x + 0.5 * w, y - 0.12 * w)]), 2.0)
    elif kind == "grin":
        d = smooth([(x - 0.55 * w, y - 0.1 * w), (x + 0.55 * w, y - 0.1 * w), (x + 0.3 * w, y + 0.3 * w), (x - 0.3 * w, y + 0.3 * w)], corners=(0, 1))
        s.flat(d, "#6a2a32", 1.8)
        s.flat(smooth([(x - 0.5 * w, y - 0.09 * w), (x + 0.5 * w, y - 0.09 * w), (x + 0.4 * w, y + 0.04 * w), (x - 0.4 * w, y + 0.04 * w)], corners=(0, 1)), "#ffffff", 0)
    elif kind == "open":
        s.flat(smooth([(x - 0.25 * w, y), (x, y - 0.06 * w), (x + 0.25 * w, y), (x, y + 0.28 * w)]), "#6a2a32", 1.8)
    elif kind == "frown":
        s.line(curve([(x - 0.4 * w, y + 0.08 * w), (x, y - 0.04 * w), (x + 0.4 * w, y + 0.08 * w)]), 2.0)
    if fang:
        s.flat(poly([(x + 0.12 * w, y + 0.01 * w), (x + 0.2 * w, y + 0.22 * w), (x + 0.28 * w, y)]), "#ffffff", 1.2)


FACES = {   # cheek half-width, jaw half-width, jaw y, chin half-width, chin y
    "oval": (0.41, 0.3, 0.83, 0.08, 1.02), "heart": (0.42, 0.25, 0.8, 0.05, 1.02), "round": (0.44, 0.36, 0.82, 0.13, 0.99),
    "square": (0.43, 0.38, 0.86, 0.15, 1.02), "long": (0.39, 0.29, 0.9, 0.08, 1.07), "sharp": (0.41, 0.24, 0.79, 0.04, 1.03),
}


def human_ears(s, HP, kind, skin):
    for sg in (-1, 1):
        X = lambda x, y: HP(sg * x, y)
        if kind == "elf":
            pts = [X(0.43, 0.48), X(0.62, 0.4), X(0.98, 0.14), X(0.8, 0.4), X(0.58, 0.62), X(0.44, 0.7)]
        elif kind == "pointed":
            pts = [X(0.43, 0.46), X(0.58, 0.36), X(0.62, 0.42), X(0.56, 0.62), X(0.44, 0.7)]
        else:
            pts = [X(0.43, 0.47), X(0.52, 0.44), X(0.56, 0.54), X(0.52, 0.67), X(0.45, 0.72)]
        s.shape(smooth(pts, corners=(2,) if kind != "human" else ()), skin, sw=2.0, off=(-3, -2))
        s.line(curve([X(0.47, 0.52), X(0.51, 0.57), X(0.48, 0.64)]), 1.3)


def animal_ears(s, HP, kind, col, inner, tip=None):
    for sg in (-1, 1):
        X = lambda x, y: HP(sg * x, y)
        if kind == "bear":
            c = X(0.37, 0.04)
            r = 0.15 * U
            s.shape(smooth([(c[0] + math.cos(a) * r, c[1] + math.sin(a) * r) for a in [i * math.pi / 5 for i in range(10)]]), col, sw=2.2)
            s.fill(smooth([(c[0] + math.cos(a) * r * 0.55, c[1] + 3 + math.sin(a) * r * 0.55) for a in [i * math.pi / 5 for i in range(10)]]), inner)
            continue
        base_in, base_out, tp = {"cat": ((0.12, 0.06), (0.43, 0.18), (0.36, -0.3)), "fox": ((0.08, 0.04), (0.46, 0.2), (0.4, -0.48)),
                                 "wolf": ((0.12, 0.02), (0.42, 0.12), (0.33, -0.4))}[kind]
        o = [X(*base_in), X(*tp), X(*base_out)]
        s.shape("M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1f Z" % (o[0] + lerp(o[0], o[1], 0.5) + o[1] + add(lerp(o[1], o[2], 0.5), (sg * 6, 0)) + o[2]), col, sw=2.2)
        ii = [lerp(o[0], o[2], 0.18), lerp(o[1], lerp(o[0], o[2], 0.5), 0.12), lerp(o[0], o[2], 0.8)]
        s.fill(poly([ii[0], ii[1], ii[2], lerp(lerp(o[0], o[2], 0.5), o[1], 0.1)]), inner)
        if tip:
            s.flat(poly([o[1], lerp(o[1], o[0], 0.3), lerp(o[1], o[2], 0.3)]), tip, 1.6)


# ------------------------------------------------------------------ hair
# Head units: x across, y down, 0 = top of the skull, 1 = chin. A style
# returns (back ops, front ops). Back ops draw behind the head and body; front
# ops draw over the face (and over the body for braids and front locks).

def crown(theta, r=1.0):
    a = math.radians(theta)
    return (0.48 * r * math.sin(a), 0.46 - 0.5 * r * math.cos(a))


def _j(r, k):
    return r.uniform(-k, k)


def h_bangs(n, x0, x1, tip, sweep=0.0, w=0.17, jit=0.04, seed=1, bend=0.0, root_y=0.1, grow=0.0):
    r = random.Random(seed)
    ops = []
    for i in range(n):
        t = i / max(1, n - 1)
        x = x0 + (x1 - x0) * t
        root = (x * 0.75, root_y + 0.3 * x * x)
        ty = (tip[0] + (tip[1] - tip[0]) * t if isinstance(tip, tuple) else tip) + _j(r, jit) + grow * t
        ty += _j(r, jit * 1.2)
        ops.append(("lock", root, (x + sweep + _j(r, jit), ty), w * r.uniform(0.65, 1.45), bend + _j(r, 0.25)))
    return ops


def h_spikes(n, a0, a1, L, w=0.26, seed=2, jit=0.06):
    r = random.Random(seed)
    ops = []
    for i in range(n):
        th = a0 + (a1 - a0) * i / max(1, n - 1) + _j(r, 4)
        ll = (L[0] + (L[1] - L[0]) * r.random()) if isinstance(L, tuple) else L
        ops.append(("lock", crown(th, 0.92), crown(th + _j(r, 6) + (8 if th > 0 else -8), 1.0 + ll * 2), w * r.uniform(0.85, 1.15), _j(r, 0.3)))
    return ops


def h_curtain(x0, x1, n, y_root, y_tip, flare=0.2, w=0.22, seed=3, jit=0.08, wave=0.0):
    r = random.Random(seed)
    mass = [crown(-100, 1.04)] + [crown(a, 1.06) for a in range(-80, 81, 20)] + [crown(100, 1.04)]
    mass += [(x1 * (1 + flare), y_tip - 0.1), (x0 * (1 + flare), y_tip - 0.1)]
    ops = [("mass", mass)]
    for i in range(n):
        t = i / max(1, n - 1)
        x = x0 + (x1 - x0) * t
        ops.append(("lock", (x * 0.95, y_root), (x * (1 + flare) + _j(r, 0.07), y_tip + _j(r, jit * 2 + 0.06)), w * r.uniform(0.7, 1.5),
                    (wave * (1 if i % 2 else -1)) + _j(r, 0.3)))
    return ops


def h_sidelocks(y_tip, w=0.17, x=0.43, out=0.05, seed=4, n=2, curl=0.0):
    r = random.Random(seed)
    ops = []
    for sg in (-1, 1):
        for k in range(n):
            root = (sg * (x - 0.06 * k), 0.3 + 0.05 * k)
            ops.append(("lock", root, (sg * (x + out + 0.03 * k) + _j(r, 0.02), y_tip - 0.08 * k + _j(r, 0.04)), w * 1.3, sg * curl + sg * 0.25))
    return ops


def h_cap(hairline=0.2, sides=0.5, width=1.06):
    return ("cap", hairline, sides, width)


def h_tail(root, tip, w, n=5, seed=6, bend=0.2):
    r = random.Random(seed)
    ops = [("lock", root, tip, w * 1.2, bend)]
    for i in range(n):
        ops.append(("lock", add(root, (_j(r, 0.05), 0.05)), add(tip, (_j(r, w * 0.6), _j(r, 0.15))), w * 0.5, bend + _j(r, 0.25)))
    ops.append(("tie", root, w * 0.35))
    return ops


def h_braid(pts, w):
    return [("braid", pts, w)]


def h_curls(cx, cy, n, r_, ring, seed=7, y_from=-0.2):
    r = random.Random(seed)
    ops = []
    for i in range(n):
        a = -128 + 256 * i / max(1, n - 1)   # stay above the jaw
        p = crown(a, ring)
        if p[1] < y_from:
            continue
        ops.append(("curl", p, r_ * r.uniform(0.8, 1.2)))
    return ops


HAIR_STYLES = {
    # ---- masculine-leaning (any look can use any style)
    "messy_short": lambda: (h_spikes(8, -135, -65, (0.08, 0.16), 0.24, 11) + h_spikes(8, 65, 135, (0.08, 0.16), 0.24, 12),
                            [h_cap(0.22)] + h_bangs(7, -0.4, 0.4, (0.44, 0.5), 0.04, 0.2, 0.05, 13)),
    "spiky": lambda: (h_spikes(13, -150, 150, (0.25, 0.5), 0.3, 21),
                      [h_cap(0.22)] + h_bangs(6, -0.38, 0.38, (0.42, 0.5), 0.02, 0.22, 0.08, 22) + h_spikes(3, -25, 25, (0.2, 0.3), 0.26, 23)),
    "side_swept": lambda: (h_spikes(8, -130, -70, 0.1, 0.24, 31) + h_spikes(8, 70, 130, 0.1, 0.24, 32),
                           [h_cap(0.22)] + h_bangs(7, -0.42, 0.3, (0.34, 0.66), 0.2, 0.2, 0.03, 33, bend=0.3)),
    "undercut": lambda: ([("stubble", -110, 110)],
                         [h_cap(0.2, 0.32, 1.02)] + [("lock", (x, 0.18), (x + 0.3, -0.12 - abs(x) * 0.2), 0.2, 0.3) for x in (-0.3, -0.15, 0.0, 0.15)]),
    "buzz": lambda: ([], [("stubble", -110, 110)]),
    "wolf_cut": lambda: (h_curtain(-0.5, 0.5, 9, 0.4, 1.3, 0.25, 0.24, 41) + h_spikes(6, -120, -80, 0.15, 0.24, 42) + h_spikes(6, 80, 120, 0.15, 0.24, 43),
                         [h_cap(0.22)] + h_bangs(8, -0.42, 0.42, (0.5, 0.62), 0.0, 0.18, 0.07, 44)),
    "long_loose": lambda: (h_curtain(-0.52, 0.52, 10, 0.4, 2.3, 0.22, 0.24, 51),
                           [h_cap(0.2)] + [("lock", (sg * 0.02, 0.06), (sg * 0.46, 0.66), 0.3, sg * 0.4) for sg in (-1, 1)] + h_sidelocks(1.5, 0.16, seed=52)),
    "low_tail": lambda: (h_curtain(-0.48, 0.48, 7, 0.4, 0.95, 0.1, 0.22, 61) + h_tail((0.38, 0.95), (0.62, 2.0), 0.22, seed=62),
                         [h_cap(0.22)] + h_bangs(5, -0.36, 0.3, (0.44, 0.56), 0.08, 0.18, 0.05, 63) + h_sidelocks(1.0, 0.14, seed=64)),
    "man_bun": lambda: ([("bun", (0.02, -0.1), 0.15)] + h_spikes(6, -120, -90, 0.06, 0.2, 71) + h_spikes(6, 90, 120, 0.06, 0.2, 72),
                        [h_cap(0.2)] + h_bangs(4, -0.3, 0.2, (0.36, 0.48), 0.14, 0.17, 0.04, 73, bend=0.2) + h_sidelocks(0.8, 0.12, n=1, seed=74)),
    "mohawk": lambda: ([("stubble", -110, 110)], [("lock", (x, 0.14 - abs(x) * 0.2), (x * 1.4, -0.42 + abs(x) * 0.8), 0.18, 0.1) for x in (-0.12, -0.06, 0.0, 0.06, 0.12)]),
    "curly": lambda: (h_curls(0, 0, 16, 0.13, 1.08, 81, -0.3), [h_cap(0.24)] + h_curls(0, 0, 9, 0.12, 0.96, 82, -0.1)),
    "center_part": lambda: (h_spikes(7, -125, -80, 0.1, 0.24, 91) + h_spikes(7, 80, 125, 0.1, 0.24, 92),
                            [h_cap(0.2)] + [("lock", (sg * 0.02, 0.05), (sg * (0.32 + 0.05 * k), 0.56 + 0.05 * k), 0.24, sg * 0.45) for sg in (-1, 1) for k in range(3)]),
    "slicked": lambda: ([("mass", [crown(a, 1.06) for a in range(-110, 111, 20)] + [(0.4, 0.9), (-0.4, 0.9)])],
                        [h_cap(0.28, 0.48), ("comb", 0.28)] + [("lock", (0.1, 0.2), (0.2, 0.5), 0.07, 0.4)]),
    "bowl": lambda: ([("mass", [crown(a, 1.08) for a in range(-110, 111, 20)] + [(0.52, 0.72), (-0.52, 0.72)])],
                     [("blunt", 0.42, 0.72)]),
    "shaggy": lambda: (h_curtain(-0.5, 0.5, 10, 0.4, 1.45, 0.3, 0.22, 101, 0.12),
                       [h_cap(0.22)] + h_bangs(9, -0.44, 0.44, (0.5, 0.66), 0.0, 0.16, 0.1, 102) + h_sidelocks(1.2, 0.15, seed=103)),
    "shaved": lambda: ([], [("stubble", -110, 110)]),
    # ---- feminine-leaning
    "long_straight": lambda: (h_curtain(-0.54, 0.54, 11, 0.38, 3.0, 0.24, 0.22, 201),
                              [h_cap(0.2)] + h_bangs(8, -0.38, 0.38, (0.46, 0.5), 0.0, 0.16, 0.03, 202) + h_sidelocks(1.7, 0.15, seed=203)),
    "hime": lambda: (h_curtain(-0.54, 0.54, 9, 0.38, 3.2, 0.12, 0.26, 211, 0.03),
                     [h_cap(0.2), ("blunt", 0.42, 0.0)] + [("slab", sg) for sg in (-1, 1)]),
    "bob": lambda: (h_curtain(-0.54, 0.54, 9, 0.4, 1.02, 0.12, 0.24, 221, 0.04),
                    [h_cap(0.2)] + h_bangs(8, -0.38, 0.38, (0.44, 0.48), 0.0, 0.16, 0.03, 222) + h_sidelocks(1.0, 0.18, 0.46, -0.04, 223, curl=-0.4)),
    "pixie": lambda: (h_spikes(7, -125, -80, 0.08, 0.22, 231) + h_spikes(7, 80, 125, 0.08, 0.22, 232),
                      [h_cap(0.22)] + h_bangs(6, -0.4, 0.26, (0.32, 0.58), -0.18, 0.18, 0.03, 233, bend=-0.3) + h_sidelocks(0.72, 0.12, n=1, seed=234)),
    "high_tail": lambda: (h_tail((0.02, -0.08), (0.48, 2.3), 0.3, 7, 241, 0.5),
                          [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.44, 0.52), 0.02, 0.17, 0.05, 242) + h_sidelocks(1.1, 0.14, seed=243)),
    "twin_tails": lambda: (h_tail((-0.42, 0.12), (-0.78, 2.6), 0.3, 6, 251, -0.35) + h_tail((0.42, 0.12), (0.78, 2.6), 0.3, 6, 252, 0.35),
                           [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.44, 0.5), 0.0, 0.17, 0.05, 253) + h_sidelocks(1.0, 0.13, seed=254)),
    "odango": lambda: ([("bun", (-0.36, -0.02), 0.17), ("bun", (0.36, -0.02), 0.17)] + h_curtain(-0.46, 0.46, 6, 0.4, 0.8, 0.06, 0.2, 261),
                       [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.44, 0.5), 0.0, 0.16, 0.05, 262) + h_sidelocks(1.2, 0.13, seed=263)),
    "braid": lambda: (h_curtain(-0.48, 0.48, 6, 0.4, 0.8, 0.05, 0.2, 271),
                      [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.44, 0.52), 0.0, 0.17, 0.05, 272) + h_sidelocks(0.95, 0.12, n=1, seed=273)
                      + h_braid([(0.36, 0.78), (0.5, 1.3), (0.48, 1.9), (0.42, 2.5)], 0.13)),
    "side_tail": lambda: (h_curtain(-0.46, 0.46, 6, 0.4, 0.9, 0.06, 0.2, 281) + h_tail((0.44, 0.24), (0.86, 2.2), 0.28, 6, 282, 0.4),
                          [h_cap(0.2)] + h_bangs(7, -0.4, 0.34, (0.4, 0.56), 0.08, 0.17, 0.04, 283) + h_sidelocks(1.0, 0.13, n=1, seed=284)),
    "wavy_long": lambda: (h_curtain(-0.56, 0.56, 11, 0.38, 2.6, 0.32, 0.26, 291, 0.12, wave=0.5),
                          [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.46, 0.56), 0.05, 0.18, 0.06, 292, bend=0.2) + h_sidelocks(1.6, 0.17, seed=293, curl=0.5)),
    "short_messy": lambda: (h_spikes(9, -135, -70, (0.1, 0.2), 0.24, 301) + h_spikes(9, 70, 135, (0.1, 0.2), 0.24, 302),
                            [h_cap(0.22)] + h_bangs(8, -0.42, 0.42, (0.46, 0.56), 0.03, 0.18, 0.07, 303) + h_sidelocks(0.85, 0.13, seed=304)),
    "half_up": lambda: ([("bun", (0.0, -0.06), 0.12)] + h_curtain(-0.54, 0.54, 10, 0.4, 2.4, 0.22, 0.22, 311),
                        [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.46, 0.52), 0.0, 0.16, 0.04, 312) + h_sidelocks(1.6, 0.14, seed=313)),
    "veil_long": lambda: (h_curtain(-0.54, 0.54, 11, 0.38, 2.8, 0.24, 0.22, 321),
                          [h_cap(0.2)] + h_bangs(8, -0.42, 0.34, (0.4, 0.74), 0.16, 0.19, 0.03, 322, bend=0.35) + h_sidelocks(1.8, 0.15, seed=323)),
    "twin_braids": lambda: (h_curtain(-0.46, 0.46, 6, 0.4, 0.85, 0.06, 0.2, 331),
                            [h_cap(0.2)] + h_bangs(7, -0.38, 0.38, (0.44, 0.5), 0.0, 0.17, 0.05, 332)
                            + h_braid([(-0.4, 0.82), (-0.5, 1.4), (-0.46, 2.1)], 0.11) + h_braid([(0.4, 0.82), (0.5, 1.4), (0.46, 2.1)], 0.11)),
    "curly_bob": lambda: (h_curls(0, 0, 18, 0.15, 1.1, 341, -0.3) + [("mass", [crown(a, 1.06) for a in range(-110, 111, 20)] + [(0.56, 1.0), (-0.56, 1.0)])]
                          + [("curl", (sg * 0.52, 0.9), 0.14) for sg in (-1, 1)],
                          [h_cap(0.24)] + h_curls(0, 0, 9, 0.12, 0.96, 342, -0.1)),
    "layered_long": lambda: (h_curtain(-0.54, 0.54, 12, 0.4, 2.2, 0.3, 0.22, 351, 0.25),
                             [h_cap(0.22)] + h_bangs(9, -0.42, 0.42, (0.46, 0.6), 0.0, 0.16, 0.08, 352) + h_sidelocks(1.4, 0.15, seed=353, n=3)),
}
HAIR_M = ["messy_short", "spiky", "side_swept", "undercut", "buzz", "wolf_cut", "long_loose", "low_tail",
          "man_bun", "mohawk", "curly", "center_part", "slicked", "bowl", "shaggy", "shaved"]
HAIR_F = ["long_straight", "hime", "bob", "pixie", "high_tail", "twin_tails", "odango", "braid",
          "side_tail", "wavy_long", "short_messy", "half_up", "veil_long", "twin_braids", "curly_bob", "layered_long"]


def draw_hair(s, HP, ops, col, skin, hu):
    """All ops of one layer merge into one silhouette; thin strand lines then
    split it into clumps (instead of every lock carrying a full outline)."""
    sh = shade_of(col, 0.72)
    strand = mix(darker(col, 0.45), INK, 0.5)
    s.merge_begin()
    n_lock = 0
    for op in ops:
        k = op[0]
        if k == "lock":
            _, r0, t0, w, b = op
            s.shape(lock(HP(*r0), HP(*t0), w * hu, b), col, sw=2.6, off=(-3, -2), shade_col=sh)
            n_lock += 1
            side = 1 if n_lock % 2 else -1
            s.line(curve(lock_edge(HP(*r0), HP(*t0), w * hu, b, side, 0.35 + 0.1 * (n_lock % 3))), 1.4, strand, 0.9)
            if w > 0.12:   # a second flow line inside wider clumps
                mid = [lerp(a_, b_, 0.5) for a_, b_ in zip(lock_edge(HP(*r0), HP(*t0), w * hu, b, 1, 0.2, 0.8), lock_edge(HP(*r0), HP(*t0), w * hu, b, -1, 0.2, 0.8))]
                s.line(curve(mid[1:]), 1.1, strand, 0.6)
        elif k == "mass":
            s.shape(smooth([HP(*p) for p in op[1]]), col, sw=2.2, off=(-7, -8), shade_col=sh)
        elif k == "cap":
            _, hl, sides, wd = op
            outer = [crown(a, wd) for a in range(-104, 105, 13)]
            inner = [(0.47, sides), (0.42, hl + 0.12), (0.24, hl + 0.02), (0.0, hl), (-0.24, hl + 0.02), (-0.42, hl + 0.12), (-0.47, sides)]
            s.shape(smooth([HP(*p) for p in outer + inner]), col, sw=2.2, off=(-4, -3), shade_col=sh)
            for x in (-0.3, -0.16, -0.02, 0.12, 0.26):   # flow lines from the crown
                s.line(curve([HP(x * 0.4, 0.02), HP(x * 0.8, 0.1), HP(x, hl + 0.02)]), 1.2, strand, 0.7)
        elif k == "stubble":
            pts = [crown(a, 1.0) for a in range(op[1], op[2] + 1, 10)] + [(0.46, 0.4), (0.0, 0.2), (-0.46, 0.4)]
            s.fill(smooth([HP(*p) for p in pts]), col, 0.45)
            s.line(curve([HP(-0.46, 0.4), HP(0.0, 0.2), HP(0.46, 0.4)]), 1.2, darker(col, 0.8), 0.6)
        elif k == "tie":
            c = HP(*op[1])
            s.flat(smooth([add(c, (math.cos(a) * op[2] * hu, math.sin(a) * op[2] * hu * 0.6)) for a in [i * math.pi / 4 for i in range(8)]]), "#b3262d", 1.6)
        elif k == "bun":
            c, r = HP(*op[1]), op[2] * hu
            s.shape(smooth([(c[0] + math.cos(a) * r, c[1] + math.sin(a) * r) for a in [i * math.pi / 5 for i in range(10)]]), col, sw=2.2, shade_col=sh)
            s.line("M%.1f %.1f q%.1f %.1f %.1f %.1f q%.1f %.1f %.1f %.1f" % (c[0] - r * 0.6, c[1], r * 0.3, -r * 0.8, r * 1.0, -r * 0.4, r * 0.4, r * 0.4, r * 0.2, r * 0.8), 1.4)
        elif k == "braid":
            pts, w = [HP(*p) for p in op[1]], op[2] * hu
            seq = []
            for i in range(len(pts) - 1):
                for j in range(4):
                    seq.append(lerp(pts[i], pts[i + 1], j / 4))
            seq.append(pts[-1])
            for i, p in enumerate(seq[:-1]):
                q = seq[i + 1]
                d = unit(sub(q, p))
                n = perp(d)
                ww = w * (1 - 0.35 * i / len(seq))
                sg = 1 if i % 2 else -1
                s.shape(lock(add(p, n, sg * ww * 0.4), add(q, n, -sg * ww * 0.2), ww * 1.2, 0.2 * sg), col, sw=1.7, off=(-2, -2), shade_col=sh)
            s.shape(lock(seq[-1], add(seq[-1], unit(sub(seq[-1], seq[-2])), w * 1.6), w * 0.9, 0.2), col, sw=1.7, shade_col=sh)
            c = seq[-1]
            s.flat(smooth([add(c, (math.cos(a) * w * 0.45, math.sin(a) * w * 0.3)) for a in [i * math.pi / 4 for i in range(8)]]), "#b3262d", 1.4)
        elif k == "curl":
            c, r = HP(*op[1]), op[2] * hu
            s.shape(smooth([(c[0] + math.cos(a) * r, c[1] + math.sin(a) * r * 0.9) for a in [i * math.pi / 4 for i in range(8)]]), col, sw=1.8, off=(-3, -2), shade_col=sh)
            s.line("M%.1f %.1f a%.1f %.1f 0 1 1 %.1f %.1f" % (c[0] - r * 0.4, c[1], r * 0.4, r * 0.4, r * 0.5, r * 0.2), 1.2)
        elif k == "blunt":   # blunt-cut fringe: straight bottom edge with small notches
            y, side_y = op[1], op[2]
            outer = [crown(a, 1.08) for a in range(-104, 105, 13)]
            low = [(0.5, side_y or 0.45), (0.38, y), (0.2, y + 0.01), (0.0, y), (-0.2, y + 0.01), (-0.38, y), (-0.5, side_y or 0.45)]
            s.shape(smooth([HP(*p) for p in outer + low], corners=(len(outer) + 1, len(outer) + 5)), col, sw=2.2, shade_col=sh)
            for x in (-0.26, -0.08, 0.1, 0.28):
                s.line(curve([HP(x, y - 0.12), HP(x + 0.01, y)]), 1.3)
        elif k == "slab":    # hime side lock: a straight blunt panel
            sg = op[1]
            pts = [(sg * 0.38, 0.32), (sg * 0.5, 0.36), (sg * 0.52, 1.05), (sg * 0.36, 1.05)]
            s.shape(smooth([HP(*p) for p in pts], corners=(2, 3)), col, sw=2.0, shade_col=sh)
        elif k == "smoke":   # djinn: hair rises as a lick of smoke
            s.shape(lock(HP(-0.12, 0.08), HP(0.22, -1.05), 0.42 * hu, 0.6), col, sw=2.0, shade_col=sh)
            s.shape(lock(HP(0.1, -0.3), HP(-0.12, -0.8), 0.16 * hu, -0.4), mix(col, "#ffffff", 0.3), sw=1.6)
        elif k == "comb":
            for x in (-0.25, -0.1, 0.05, 0.2):
                s.line(curve([HP(x, op[1] + 0.02), HP(x * 1.1, 0.1), HP(x * 1.3, -0.02)]), 1.2, darker(col, 0.6))
    s.merge_end()


# ------------------------------------------------------------------ beast heads (males of the beast races)

def _circle(c, rx, ry=None, n=12):
    ry = rx if ry is None else ry
    return [(c[0] + math.cos(i * 2 * math.pi / n) * rx, c[1] + math.sin(i * 2 * math.pi / n) * ry) for i in range(n)]


def beast_head(s, HP, kind, look, hu):
    fur, muz, iris = look["skin"], look["muzzle"], look["iris"]
    dark = darker(fur, 0.6)
    X = lambda x, y: HP(x, y)
    def tuft(a, b, w, bend=0.2):
        s.shape(lock(X(*a), X(*b), w * hu, bend), fur, sw=2.0, off=(-3, -2))
        s.line(curve(lock_edge(X(*a), X(*b), w * hu, bend, 1, 0.45)), 1.2, INK, 0.7)
    s.merge_begin()   # ears, cheek fluff, skull and muzzle read as one head
    if kind == "bear":
        animal_ears(s, HP, "bear", fur, muz)
        for sg in (-1, 1):
            tuft((sg * 0.44, 0.62), (sg * 0.66, 0.82), 0.2, 0.3 * sg)
        s.shape(smooth(_circle(X(0, 0.53), 0.56 * hu, 0.5 * hu, 16)), fur, sw=2.6)
        s.shape(smooth(_circle(X(0, 0.79), 0.28 * hu, 0.2 * hu, 12)), muz, sw=2.0, off=(-3, -2))
        s.flat(smooth([X(-0.09, 0.66), X(0.09, 0.66), X(0.05, 0.73), X(-0.05, 0.73)]), INK, 1.2)
        s.line(curve([X(0, 0.73), X(0, 0.81)]), 1.8)
        s.line(curve([X(-0.11, 0.84), X(-0.05, 0.86), X(0, 0.81), X(0.05, 0.86), X(0.11, 0.84)]), 1.8)
        ey, ew, est, slit = 0.48, 0.17, "sharp", False
    elif kind == "wolf":
        animal_ears(s, HP, "wolf", fur, muz)
        for sg in (-1, 1):
            tuft((sg * 0.38, 0.55), (sg * 0.68, 0.72), 0.22, 0.2 * sg)
            tuft((sg * 0.34, 0.7), (sg * 0.58, 0.92), 0.2, 0.2 * sg)
        hd = [X(0, 0.02), X(0.3, 0.07), X(0.44, 0.28), X(0.46, 0.52), X(0.36, 0.76), X(0.18, 0.9), X(0, 0.94), X(-0.18, 0.9), X(-0.36, 0.76), X(-0.46, 0.52), X(-0.44, 0.28), X(-0.3, 0.07)]
        s.shape(smooth(hd), fur, sw=2.6)
        s.fill(smooth([X(0, 0.14), X(0.12, 0.36), X(0, 0.5), X(-0.12, 0.36)]), dark, 0.6)
        mz = [X(-0.14, 0.52), X(0.14, 0.52), X(0.17, 0.76), X(0.12, 0.98), X(0, 1.05), X(-0.12, 0.98), X(-0.17, 0.76)]
        s.shape(smooth(mz), muz, sw=2.2, off=(-3, -2))
        s.flat(smooth([X(-0.1, 0.9), X(0.1, 0.9), X(0.06, 0.98), X(-0.06, 0.98)]), INK, 1.2)
        s.line(curve([X(0, 0.98), X(0, 1.03)]), 1.6)
        s.line(curve([X(-0.12, 1.0), X(0, 1.03), X(0.12, 1.0)]), 1.6)
        s.flat(poly([X(0.07, 1.01), X(0.09, 1.08), X(0.11, 1.0)]), "#ffffff", 1.2)
        ey, ew, est, slit = 0.45, 0.19, "sharp", False
    elif kind == "cat":
        animal_ears(s, HP, "cat", fur, "#e8a0a0")
        for sg in (-1, 1):
            tuft((sg * 0.42, 0.6), (sg * 0.66, 0.74), 0.2, 0.2 * sg)
            tuft((sg * 0.38, 0.74), (sg * 0.56, 0.9), 0.18, 0.2 * sg)
        s.shape(smooth(_circle(X(0, 0.52), 0.5 * hu, 0.46 * hu, 16)), fur, sw=2.6)
        for sg in (-1, 1):
            s.shape(smooth(_circle(X(sg * 0.085, 0.79), 0.11 * hu, 0.08 * hu, 10)), muz, sw=1.8, off=(-2, -2))
        s.flat(poly([X(-0.05, 0.7), X(0.05, 0.7), X(0, 0.75)]), "#d87a8a", 1.2)
        s.line(curve([X(0, 0.75), X(0, 0.8)]), 1.4)
        for sg in (-1, 1):
            for k in range(3):
                s.line(curve([X(sg * 0.16, 0.76 + k * 0.035), X(sg * 0.46, 0.72 + k * 0.06)]), 1.2)
        ey, ew, est, slit = 0.5, 0.23, "tsurime", True
    elif kind == "fox":
        animal_ears(s, HP, "fox", fur, "#f4efdc", tip=INK)
        for sg in (-1, 1):
            s.shape(lock(X(sg * 0.36, 0.55), X(sg * 0.7, 0.78), 0.24 * hu, 0.2 * sg), "#f4efdc", sw=2.0, off=(-3, -2))
            s.shape(lock(X(sg * 0.3, 0.7), X(sg * 0.56, 0.96), 0.2 * hu, 0.2 * sg), "#f4efdc", sw=2.0, off=(-3, -2))
        hd = [X(0, 0.04), X(0.3, 0.09), X(0.44, 0.3), X(0.44, 0.55), X(0.3, 0.74), X(0.14, 0.92), X(0, 1.0), X(-0.14, 0.92), X(-0.3, 0.74), X(-0.44, 0.55), X(-0.44, 0.3), X(-0.3, 0.09)]
        s.shape(smooth(hd), fur, sw=2.6)
        s.shape(smooth([X(-0.4, 0.56), X(-0.1, 0.62), X(0, 0.56), X(0.1, 0.62), X(0.4, 0.56), X(0.28, 0.76), X(0.12, 0.94), X(0, 1.0), X(-0.12, 0.94), X(-0.28, 0.76)]), "#f4efdc", sw=0)
        s.flat(smooth([X(-0.06, 0.9), X(0.06, 0.9), X(0, 0.96)]), INK, 1.2)
        s.line(curve([X(-0.08, 0.99), X(0, 0.97), X(0.08, 0.99)]), 1.4)
        ey, ew, est, slit = 0.48, 0.2, "tsurime", True
    elif kind == "dragon":
        horns = look.get("horns", "#e8dfc9")
        for sg in (-1, 1):
            s.shape(limb([X(sg * 0.26, 0.12), X(sg * 0.5, -0.12), X(sg * 0.72, -0.3), X(sg * 0.8, -0.52)], [0.08 * hu, 0.065 * hu, 0.045 * hu, 0.01 * hu]), horns, sw=2.2)
            for k in range(3):
                b = X(sg * (0.42 + k * 0.06), 0.62 + k * 0.09)
                s.shape(lock(b, add(b, (sg * 0.24 * hu, 0.06 * hu)), 0.08 * hu, 0.1), fur, sw=1.8)
        hd = [X(0, 0.0), X(0.3, 0.06), X(0.43, 0.26), X(0.46, 0.46), X(0.38, 0.64), X(0.26, 0.82), X(0.19, 1.0), X(0, 1.07), X(-0.19, 1.0), X(-0.26, 0.82), X(-0.38, 0.64), X(-0.46, 0.46), X(-0.43, 0.26), X(-0.3, 0.06)]
        s.shape(smooth(hd), fur, sw=2.6)
        for (x, y) in ((-0.16, 0.18), (0.0, 0.14), (0.16, 0.18), (-0.08, 0.26), (0.08, 0.26), (-0.24, 0.74), (0.24, 0.74)):
            s.line("M%.1f %.1f a%.1f %.1f 0 0 0 %.1f 0" % (X(x - 0.04, y) + (0.04 * hu, 0.035 * hu, 0.08 * hu)), 1.3, dark)
        s.fill(smooth([X(-0.14, 0.62), X(0.14, 0.62), X(0.15, 0.9), X(0, 1.02), X(-0.15, 0.9)]), look.get("belly", muz), 0.55)
        for sg in (-1, 1):
            s.flat(smooth(_circle(X(sg * 0.07, 0.95), 0.025 * hu, 0.014 * hu, 8)), INK, 0)
            s.flat(poly([X(sg * 0.2, 0.9), X(sg * 0.17, 0.98), X(sg * 0.14, 0.92)]), "#ffffff", 1.2)
        s.line(curve([X(-0.22, 0.88), X(-0.1, 0.94), X(0, 0.96), X(0.1, 0.94), X(0.22, 0.88)]), 1.8)
        ey, ew, est, slit = 0.5, 0.19, "fierce", True
    s.merge_end()
    for sg in (-1, 1):
        eye(s, X(sg * 0.21, ey), ew * hu, est, iris, sg, slit)
        brow(s, X(sg * 0.21, ey - 0.12 - (0.04 if kind == "dragon" else 0)), ew * hu * 1.1, "thick", dark, sg)
    if kind == "dragon":
        for sg in (-1, 1):   # brow ridge
            s.flat(lock(X(sg * 0.06, 0.38), X(sg * 0.44, 0.33), 0.06 * hu, -0.2), fur, 1.6)


# ------------------------------------------------------------------ tails

def tail(s, J, kind, col, tip=None, scale=1.0):
    P, R, dn = J["P"], J["R"], J["down"]
    Q = lambda x, y: add(add(P, R, x * U * scale), dn, y * U * scale)
    if kind == "wolf":
        s.shape(lock(Q(0.2, 0.05), Q(1.05, 1.35), 0.5 * U * scale, 0.5), col, sw=2.4)
        s.shape(lock(Q(0.6, 0.7), Q(1.08, 1.4), 0.22 * U * scale, 0.2), tip or mix(col, "#ffffff", 0.5), sw=2.0)
    elif kind == "cat":
        s.shape(limb([Q(0.2, 0.1), Q(0.75, 0.55), Q(1.0, 0.1), Q(0.9, -0.5), Q(1.05, -0.85)], [0.075 * U * scale] * 4 + [0.05 * U * scale]), col, sw=2.2)
    elif kind == "fox":
        for (x, y, b) in ((-1.05, 0.05, -0.5), (1.05, 0.05, 0.5), (0.95, 1.15, 0.3)):
            s.shape(lock(Q(0, 0.05), Q(x, y), 0.55 * U * scale, b), col, sw=2.4)
            s.shape(lock(Q(x * 0.68, y * 0.68 + 0.02), Q(x, y), 0.24 * U * scale, b * 0.5), tip or "#f4efdc", sw=1.8)
    elif kind == "bear":
        s.shape(smooth(_circle(Q(0.6, 0.3), 0.14 * U * scale, 0.12 * U * scale, 10)), col, sw=2.0)
    elif kind == "dragon":
        sp = [Q(0.2, 0.15), Q(0.8, 0.9), Q(1.3, 1.9), Q(1.8, 2.6), Q(2.2, 2.8)]
        s.shape(limb(sp, [0.26 * U * scale, 0.22 * U * scale, 0.15 * U * scale, 0.07 * U * scale, 0.01 * U]), col, sw=2.4)
        for i in range(1, 4):
            a, b = sp[i - 1], sp[i]
            m = lerp(a, b, 0.5)
            n = perp(unit(sub(b, a)))
            s.flat(poly([add(m, unit(sub(b, a)), -10), add(m, n, -0.2 * U * scale * (1 - i * 0.2)), add(m, unit(sub(b, a)), 10)]), darker(col, 0.75), 1.6)


# ------------------------------------------------------------------ races + appearance records

PAL_SKIN = ["#f5ddd0", "#efcdb6", "#d9ac8e", "#b98466", "#8a5e46", "#5c3e2e"]
PAL_HAIR = ["#2a2226", "#5a3a28", "#8a5a32", "#c9963e", "#e3c77a", "#a83a2a", "#6a6a72", "#f0ece0", "#3a4a8a"]
PAL_IRIS = ["#3a6aa8", "#4a8a4a", "#7a5a32", "#8a8a96", "#6a4aa0", "#2a8a8a"]

RACES = {
    "hume": dict(label="Hume", skins=PAL_SKIN, hairs=PAL_HAIR, irises=PAL_IRIS, ears="human",
                 m=dict(body="average", eyes="shonen", hair="messy_short"), f=dict(body="classic", eyes="shoujo", hair="long_straight")),
    "elvarian": dict(label="Elvarian", skins=["#f4e2cf", "#e6cdb2", "#d7c8a6", "#c2a585", "#8a6a52"], hairs=["#e8dca0", "#f4f0e4", "#9ab87a", "#c94a2a", "#3a2a22", "#b8c8e0"],
                     irises=["#3a9a7a", "#7aa0d0", "#c9a227", "#8a5ab0"], ears="elf", height={"f": 7.85, "m": 8.05}, width={"f": 0.93, "m": 0.92},
                     m=dict(body="slim", eyes="sharp", hair="long_loose"), f=dict(body="tall_thin", eyes="elegant", hair="braid")),
    "ursari": dict(label="Ursari", skins=["#e8c09a", "#c99670", "#a87452"], furs=["#7a5536", "#4a3426", "#b08a5a", "#3a3434", "#ddd6c6"],
                   hairs=["#5a3a24", "#2a2226", "#b08a5a", "#e8e0d0"], irises=["#3a2a1a", "#5a3a1a", "#2a3a5a", "#c9a227"], width={"m": 1.08, "f": 1.04},
                   height={"m": 8.0},
                   m=dict(body="heavy", beast="bear", claws="#2a2226", tail="bear"),
                   f=dict(body="athletic", eyes="gentle", hair="bob", aears="bear", fur_limbs=True, claws="#2a2226", tail="bear")),
    "lycan": dict(label="Lycan", skins=PAL_SKIN[:5], furs=["#8a8c94", "#5a4a3e", "#c9c2b0", "#2e2e34", "#9a6a3a"], hairs=["#8a8c94", "#2e2e34", "#e8e4dc", "#5a4a3e"],
                  irises=["#f2c230", "#94b83a", "#7ab0e0", "#c94a2a"],
                  m=dict(body="muscular", beast="wolf", claws="#e8e0d0", tail="wolf"),
                  f=dict(body="athletic", eyes="tsurime", hair="wolf_cut", aears="wolf", fur_limbs=True, claws="#e8e0d0", tail="wolf")),
    "felis": dict(label="Felis", skins=PAL_SKIN[:5], furs=["#d8913a", "#2a2226", "#e8e0d0", "#8a8c94", "#6a4a2a", "#c9a27a"], hairs=["#d8913a", "#2a2226", "#e8e0d0", "#8a8c94"],
                  irises=["#94b83a", "#f2c230", "#7ab0e0"],
                  m=dict(body="fit", beast="cat", claws="#e8e0d0", tail="cat", slit=True),
                  f=dict(body="classic", eyes="tsurime", hair="short_messy", aears="cat", fur_limbs=True, claws="#e8e0d0", tail="cat", slit=True)),
    "kitsune": dict(label="Kitsune", skins=["#f6dcc4", "#eec3a0", "#d9a47c"], furs=["#d86a2a", "#f0ecdc", "#2a2226", "#b8b8c4", "#c9a227"], hairs=["#d86a2a", "#f0ecdc", "#2a2226", "#b8b8c4"],
                    irises=["#c42a3a", "#f2c230", "#8a5ab0"],
                    m=dict(body="slim", beast="fox", claws="#2a2226", tail="fox", slit=True),
                    f=dict(body="classic", eyes="tsurime", hair="hime", aears="fox", fur_limbs=True, claws="#2a2226", tail="fox", slit=True)),
    "durgar": dict(label="Durgar", skins=["#e0b090", "#c98e6a", "#9a6a4a", "#6a4a36"], hairs=["#9a4a22", "#2a2226", "#c9b28a", "#7a7a7a", "#d86a2a"],
                   irises=["#3a5a8a", "#5a3a22", "#5a7a3a"], ears="human", height={"f": 5.25, "m": 5.45}, width={"f": 1.3, "m": 1.34},
                   m=dict(body="muscular", eyes="fierce", hair="mohawk", beard=True, goggles=True, face="square"),
                   f=dict(body="athletic", eyes="round", hair="twin_braids", goggles=True, face="round")),
    "drakoan": dict(label="Drakoan", skins=PAL_SKIN[:5], furs=["#c8553a", "#3a7a52", "#34343e", "#c99a2a", "#6a3a8a", "#3a5a9a"], hairs=["#2a2226", "#e8dfc9", "#b3262d", "#3a5a9a"],
                    irises=["#f2c230", "#f2803a", "#94b83a"], height={"m": 8.0}, width={"m": 1.05},
                    m=dict(body="muscular", beast="dragon", claws="#e8dfc9", tail="dragon", slit=True, scales=True),
                    f=dict(body="athletic", eyes="fierce", hair="high_tail", horns=True, scale_limbs=True, claws="#e8dfc9", tail="dragon", slit=True)),
    "djinn": dict(label="Djinn", skins=["#5a7fc4", "#c45a5a", "#4aa88a", "#8a5ac4", "#d0903a"], hairs=["#2a2a5a", "#f0ecdc", "#2a2226"],
                  irises=["#f2e26a", "#ffffff", "#7fe0c8"], ears="pointed",
                  m=dict(body="athletic", eyes="sharp", hair="smoke", smoke=True, cuffs=True, glow=True),
                  f=dict(body="classic", eyes="elegant", hair="smoke", smoke=True, cuffs=True, glow=True)),
    "dhampyr": dict(label="Dhampyr", skins=["#ece6f0", "#d8d0dc", "#c8bcc8", "#a898a8"], hairs=["#1e1a24", "#e8e8f0", "#6a1a2a", "#4a3a5a"],
                    irises=["#c42a3a", "#c9a227", "#8a3ab0"], ears="pointed", width={"f": 0.95, "m": 0.94}, height={"f": 7.7, "m": 7.9},
                    m=dict(body="lean", eyes="sharp", hair="center_part", fang=True, shadow=True), f=dict(body="classic", eyes="sleepy", hair="veil_long", fang=True, shadow=True)),
}
HAIR_STYLES["smoke"] = lambda: ([], [h_cap(0.2), ("smoke", 0)])


def default_look(race, sex):
    r = RACES[race]
    d = r[sex]
    look = dict(race=race, sex=sex, body=d.get("body"), height=0.0, face=d.get("face", "oval" if sex == "f" else "square" if race == "durgar" else "oval"),
                eyes=d.get("eyes", "shonen" if sex == "m" else "shoujo"), hair_style=d.get("hair", "messy_short"),
                mouth="smile" if sex == "f" else "neutral")
    if d.get("beast"):
        look["skin"] = r["furs"][0]
    else:
        look["skin"] = r["skins"][0 if race != "hume" else (1 if sex == "f" else 2)]
    look["hair"] = r["hairs"][0]
    look["iris"] = r["irises"][0]
    look["fur"] = r.get("furs", [None])[0]
    return look


def random_look(race, sex, rng):
    r = RACES[race]
    look = default_look(race, sex)
    look["body"] = rng.choice(list(BODY_TYPES[sex]))
    look["height"] = rng.choice([-0.3, 0.0, 0.0, 0.3])
    look["iris"] = rng.choice(r["irises"])
    look["mouth"] = rng.choice(["smile", "neutral", "smirk", "grin"])
    if r[sex].get("beast"):
        look["skin"] = rng.choice(r["furs"])
    else:
        look["skin"] = rng.choice(r["skins"])
        look["hair"] = rng.choice(r["hairs"])
        look["eyes"] = rng.choice(list(k for k in EYE_STYLES if k != "fox"))
        look["face"] = rng.choice(list(FACES))
        if r[sex].get("hair") != "smoke":
            look["hair_style"] = rng.choice(HAIR_M if sex == "m" else HAIR_F)
        if "furs" in r:
            look["fur"] = rng.choice(r["furs"])
            if race in ("felis", "kitsune", "lycan", "ursari"):
                look["hair"] = look["fur"] if rng.random() < 0.6 else look["hair"]
    return look


def resolve(look):
    """Look record -> full drawing options (race parts + palette derivations)."""
    r = RACES[look["race"]]
    o = dict(r[look["sex"]])
    o.update(look)
    o["ears"] = r.get("ears", "human")
    o["muzzle"] = mix(look["skin"], "#ffffff", 0.45)
    o["fur"] = look.get("fur") or look["skin"]
    o["belly"] = mix(o["fur"] if o.get("beast") else look["skin"], "#ffffff", 0.35)
    if look["race"] == "djinn":
        o["smoke_col"] = mix(look["skin"], "#ffffff", 0.45)
    if look["race"] == "drakoan" and not o.get("beast"):
        o["fur"] = look.get("fur") or r["furs"][0]
    return o


# ------------------------------------------------------------------ figure assembly

GUIDE = "#4a86d8"


def _limb_overlay(s, spine, widths, col, up_dir, seed, scaly=False):
    """Fur / scale cover from mid-limb down, with a tufted (or spiky) top edge."""
    s.shape(limb(spine, widths, caps=(False, True)), col, sw=2.4)
    a, b = spine[0], spine[1]
    n = perp(unit(sub(b, a)))
    left, right = add(a, n, -widths[0] * 1.05), add(a, n, widths[0] * 1.05)
    edge = tufts(left, right, 4 if not scaly else 5, (0.11 if not scaly else 0.07) * U, up_dir, seed)
    s.shape(poly(edge + [add(right, unit(sub(b, a)), 8), add(left, unit(sub(b, a)), 8)]), col, sw=1.8, off=(-2, -2))
    if scaly:
        for t in (0.25, 0.45, 0.65, 0.85):
            c = lerp(spine[0], spine[-1], t)
            for k in (-1, 0, 1):
                q = add(c, n, k * widths[0] * 0.45)
                s.line("M%.1f %.1f a5 4 0 0 0 10 0" % add(q, (-5, 0)), 1.2, darker(col, 0.65))


def _prop(s, J, pr):
    kind = pr[0]
    if kind == "sword":
        w = J["wr_" + pr[1]]
        d = dirv(pr[2])
        tip = add(w, d, pr[3] * U)
        n = perp(d)
        s.shape(poly([add(add(w, d, 0.25 * U), n, 0.06 * U), add(tip, n, 0.0), add(add(w, d, 0.25 * U), n, -0.06 * U)]), "#d8dce4", sw=2.0)
        s.flat(poly([add(add(w, d, 0.18 * U), n, 0.22 * U), add(add(w, d, 0.24 * U), n, 0.22 * U), add(add(w, d, 0.24 * U), n, -0.22 * U), add(add(w, d, 0.18 * U), n, -0.22 * U)]), "#c9a227", 1.8)
    elif kind in ("staff", "spear"):
        a, b = J["wr_" + pr[1]], J["wr_" + pr[2]]
        d = unit(sub(b, a))
        p0, p1 = add(a, d, -pr[3] * U), add(b, d, pr[4] * U)
        s.shape(limb([p0, p1], [0.045 * U, 0.045 * U]), "#7a5536", sw=2.0)
        if kind == "spear":
            n = perp(d)
            s.shape(poly([add(p1, n, 0.07 * U), add(p1, d, 0.4 * U), add(p1, n, -0.07 * U)]), "#d8dce4", sw=1.8)
    elif kind == "bow":
        w = J["wr_" + pr[1]]
        d = dirv(pr[2])
        n = perp(d)
        top, bot = add(w, n, -1.2 * U), add(w, n, 1.2 * U)
        s.line("M%.1f %.1f Q%.1f %.1f %.1f %.1f" % (top + add(w, d, 0.6 * U) + bot), 6, "#7a5536")
        s.line("M%.1f %.1f L%.1f %.1f L%.1f %.1f" % (top + J["wr_" + pr[3]] + bot), 1.2, "#e8e0d0")


def figure(look, pose=None, guides=False, bust=False):
    o = resolve(look)
    B = body_params(o["sex"], o["body"], o["race"])
    B["H"] += o.get("height", 0.0)
    if pose is None:
        pose = std_pose(B)
    elif callable(pose):
        pose = pose(B)
    if o.get("smoke"):
        pose = dict(pose, air=True, pel=(pose.get("pel", (0, 0))[0], -0.7))
    J = rig(B, pose)
    s = Svg()
    if bust:
        s.h = int(J["N"][1] + 0.9 * U)
    beast = o.get("beast")
    hu = U * (1.12 if beast in ("bear", "dragon") else 1.05 if beast else 1.0)
    hc = J["head"]
    HP = lambda x, y: (hc[0] + x * hu, hc[1] + (y - 0.5) * hu)
    rot_head = "rotate(%.1f %.1f %.1f)" % (-J["head_ang"], hc[0], hc[1])
    back, front = ([], []) if beast else HAIR_STYLES[o["hair_style"]]()
    skin = o["skin"]
    limbcol = skin
    claws = o.get("claws") if (beast or o.get("fur_limbs") or o.get("scale_limbs")) else None
    paws = bool(beast and beast != "dragon") or bool(o.get("fur_limbs"))

    # 1. behind everything: back hair, tail
    s.group(rot_head)
    draw_hair(s, HP, back, o["hair"], skin, hu)
    s.end()
    if o.get("tail"):
        tail(s, J, o["tail"], o["fur"], None, 1.0 if beast else 0.85)

    # props sit behind the body; hands are drawn over them as a grip
    for pr in pose.get("props", []):
        _prop(s, J, pr)

    if o.get("smoke"):
        s.raw('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#000" opacity="0.22"/>' % (J["P"][0], GY - 4, 0.9 * U, 0.1 * U))
    overlay = bool(o.get("fur_limbs") or o.get("scale_limbs"))
    cxm = (J["N"][0] + J["C"][0]) / 2

    def crosses(sd):   # does this arm pass in front of the torso?
        el, wr = J["el_" + sd], J["wr_" + sd]
        for p in (el, lerp(el, wr, 0.5), wr):
            if J["N"][1] + 0.15 * U < p[1] < J["C"][1] + 0.2 * U and abs(p[0] - cxm) < (max(B["chest"], B["hw"]) + B["fa"] * 0.4) * U:
                return True
        return False
    hand_kind = lambda sd: pose.get(sd + "_hand", ("relaxed", 0))

    def draw_hand(sd):
        el, wr = J["el_" + sd], J["wr_" + sd]
        kind, rel = hand_kind(sd)
        a = math.degrees(math.atan2(wr[0] - el[0], wr[1] - el[1])) + rel
        hand(s, wr, a, kind, B["hand"] * U, o["fur"] if overlay else limbcol, 1 if sd == "l" else -1, claws, paw=paws)

    def draw_arm(sd):
        sp, ws = arm_shape(B, J, sd)
        s.shape(limb(sp, ws), limbcol, sw=2.6)
        sh, el, wr = J["sh_" + sd], J["el_" + sd], J["wr_" + sd]
        n = perp(unit(sub(wr, el)))
        if beast and not overlay:
            sgn = -1 if sd == "l" else 1
            s.shape(lock(add(el, n, sgn * B["ua"] * 0.5 * U), add(add(el, n, sgn * B["ua"] * 1.2 * U), unit(sub(wr, el)), 0.12 * U), 0.12 * U, 0.3), skin, sw=1.8)
        # elbow crease
        s.line(curve([add(el, n, -B["ua"] * 0.3 * U), add(add(el, n, -B["ua"] * 0.05 * U), unit(sub(wr, el)), 0.03 * U)]), 1.3, INK, 0.6)

    def arm_overlay(sd):
        sh, el, wr = J["sh_" + sd], J["el_" + sd], J["wr_" + sd]
        _limb_overlay(s, [lerp(sh, el, 0.8), el, lerp(el, wr, 0.3), lerp(el, wr, 0.75), wr],
                      [B["ua"] * 0.95 * U, B["ua"] * 0.88 * U, B["fa"] * 1.1 * U, B["fa"] * 0.88 * U, B["wrist"] * 1.2 * U],
                      o["fur"], unit(sub(sh, el)), 41 if sd == "l" else 42, bool(o.get("scale_limbs")))

    def draw_foot(sd, col):
        ft = pose.get(sd + "_foot", ("front", -1 if sd == "l" else 1, 8))
        an = J["an_" + sd]
        if ft[0] == "front":
            foot_front(s, an, B, J, sd, col, abs(ft[2]), paw=paws, claws=claws)
        else:
            foot_side(s, an, B, J, ft[1], col, ft[2] if len(ft) > 2 else 0, paw=paws, claws=claws)

    # 2. the body as one silhouette: legs, feet, torso, neck, arms beside it
    N, nt = J["N"], J["neck_top"]
    nw = B["nw"] * U * (1.35 if beast else 1.0)
    nd = unit(sub(nt, N))
    nn = perp(nd)
    s.merge_begin()
    if o.get("smoke"):
        P, R, dn = J["P"], J["R"], J["down"]
        Q = lambda x, y: add(add(P, R, x * U), dn, y * U)
        sm = [T(J, 0.8, B["hw"] * 1.02), Q(B["hw"] * 1.0, 0.9), Q(0.36, 1.9), Q(-0.05, 2.75), Q(0.22, 3.3), Q(-0.3, 2.7), Q(-0.52, 1.8), Q(-B["hw"] * 1.04, 0.9), T(J, 0.8, -B["hw"] * 1.02)]
        s.shape(smooth(sm), o["smoke_col"], sw=2.4)
        for i in range(3):
            s.line(curve([Q(-0.4 + i * 0.25, 0.8 + i * 0.5), Q(-0.1 + i * 0.2, 1.1 + i * 0.5), Q(0.25, 1.0 + i * 0.6)]), 1.6, darker(o["smoke_col"], 0.7))
    else:
        for sd in ("l", "r"):
            sp, ws = leg_shape(B, J, sd)
            s.shape(limb(sp, ws, caps=(True, True)), limbcol, sw=2.6)
            kn, an, hp = J["kn_" + sd], J["an_" + sd], J["hip_" + sd]
            dd = unit(sub(an, kn))
            n = perp(dd)
            kw = B["knee"] * U
            # kneecap: a soft lower edge and an inner dimple, like the references
            s.line(curve([add(add(kn, n, -kw * 0.5), dd, kw * 0.35), add(kn, dd, kw * 0.75), add(add(kn, n, kw * 0.5), dd, kw * 0.35)]), 1.2, INK, 0.5)
            if beast and not overlay:
                for k in (0.3, 0.6):   # calf tufts
                    c = lerp(kn, an, k)
                    sgn = -1 if sd == "l" else 1
                    s.shape(lock(add(c, n, sgn * B["calf"] * U * 0.6), add(add(c, n, sgn * B["calf"] * U * 1.15), dd, 0.08 * U), 0.1 * U, 0.3), limbcol, sw=1.8)
            if not overlay:
                draw_foot(sd, limbcol)
    s.shape(smooth(torso_outline(B, J)), skin, sw=2.8)
    s.shape(smooth([add(add(N, nn, nw * 1.25), nd, -0.1 * U), add(lerp(N, nt, 0.5), nn, nw * 0.98), add(nt, nn, nw * 0.92),
                    add(nt, nn, -nw * 0.92), add(lerp(N, nt, 0.5), nn, -nw * 0.98), add(add(N, nn, -nw * 1.25), nd, -0.1 * U)]),
            skin, sw=2.4, shade_col=shade_of(skin, 0.78), off=(0, 0.16 * U))
    for sg in (-1, 1):   # neck muscles (sternocleidomastoid) to the pit of the neck
        s.line(curve([add(lerp(nt, N, 0.25), nn, sg * nw * 0.72), add(lerp(nt, N, 0.65), nn, sg * nw * 0.4), add(add(N, nn, sg * 0.035 * U), nd, -0.02 * U)]), 1.0, INK, 0.3)
    for sd in ("l", "r"):
        if not crosses(sd):
            draw_arm(sd)
            if not overlay:
                draw_hand(sd)
    md = B["md"] + (1 if beast else 0)
    ink = lambda pts, w=1.6, op=0.85: s.line(curve(pts), w, INK, op)
    if beast:
        bel = [T(J, 0.06, -0.2), T(J, 0.06, 0.2), T(J, 0.3, B["chest"] * 0.55), T(J, 0.6, B["ww"] * 0.6), T(J, 0.84, 0.22), T(J, 0.92, 0), T(J, 0.84, -0.22), T(J, 0.6, -B["ww"] * 0.6), T(J, 0.3, -B["chest"] * 0.55)]
        s.fill(smooth(bel), o["belly"])
        if beast == "dragon":
            for t in (0.36, 0.46, 0.56, 0.66, 0.76):
                ink([T(J, t, -B["ww"] * 0.5), T(J, t + 0.012, 0), T(J, t, B["ww"] * 0.5)], 1.4, 0.7)
    for sg in (-1, 1):   # clavicles
        ink([T(J, 0.06, sg * 0.05), T(J, 0.08, sg * B["shw"] * 0.4), T(J, 0.05, sg * B["shw"] * 0.8)], 1.3, 0.6)
    if o["sex"] == "m" or beast:
        if md >= 1:
            for sg in (-1, 1):
                ink([T(J, 0.27, sg * 0.03), T(J, 0.31, sg * B["chest"] * 0.45), T(J, 0.22, sg * B["chest"] * 0.86)], 1.4 + 0.15 * md, 0.75)
        if md >= 2:
            ink([T(J, 0.36, 0), T(J, 0.72, 0)], 1.2, 0.55)
            rows = (0.44, 0.54) if md == 2 else (0.43, 0.52, 0.61)
            for t in rows:
                for sg in (-1, 1):
                    ink([T(J, t, sg * 0.03), T(J, t + 0.01, sg * 0.12), T(J, t - 0.005, sg * 0.2)], 1.1, 0.55)
            for sg in (-1, 1):
                ink([T(J, 0.74, sg * B["ww"] * 0.9), T(J, 0.86, sg * 0.22), T(J, 0.95, sg * 0.1)], 1.2, 0.6)
        if md >= 4:
            for sg in (-1, 1):
                for k in range(3):
                    ink([T(J, 0.3 + k * 0.05, sg * B["chest"] * 0.84), T(J, 0.32 + k * 0.05, sg * B["chest"] * 0.72)], 1.1, 0.6)
        if B["ribs"]:
            for sg in (-1, 1):
                for k in range(3):
                    ink([T(J, 0.3 + k * 0.05, sg * B["chest"] * 0.92), T(J, 0.33 + k * 0.05, sg * B["chest"] * 0.68)], 1.0, 0.5)
        if B["bust"] > 0:
            for sg in (-1, 1):
                ink([T(J, 0.24, sg * 0.08), T(J, 0.34, sg * B["chest"] * 0.45), T(J, 0.27, sg * B["chest"] * 0.88)], 1.5)
    else:
        if B["md"] >= 2:
            ink([T(J, 0.42, 0), T(J, 0.66, 0)], 1.1, 0.5)
            for sg in (-1, 1):
                ink([T(J, 0.5, sg * 0.04), T(J, 0.51, sg * 0.14)], 1.1, 0.5)
        for sg in (-1, 1):
            ink([T(J, 0.76, sg * B["hw"] * 0.72), T(J, 0.88, sg * 0.24)], 1.1, 0.5)
    if B["belly"] > 0.15:
        ink([T(J, 0.7, -B["ww"] * 0.6), T(J, 0.8, 0), T(J, 0.7, B["ww"] * 0.6)], 1.4, 0.7)
    nv = T(J, 0.6 if o["sex"] == "f" else 0.66, 0)
    s.line("M%.1f %.1f l0 %.1f" % (nv[0], nv[1] - 3, 7), 1.6)
    if beast and beast != "dragon":   # chest fluff: a colour edge only, no outline inside the body
        s.shape(poly(tufts(T(J, 0.0, -0.3), T(J, 0.0, 0.3), 5, 0.22 * U, J["down"], 9) + [T(J, -0.05, 0.2), T(J, -0.05, -0.2)]), o["belly"], sw=1.6, off=(-3, -2))
    if beast == "wolf" or beast == "cat":   # ruff around the neck
        s.shape(poly(tufts(add(N, nn, -nw * 1.7), add(N, nn, nw * 1.7), 6, 0.16 * U, J["down"], 17) + [add(nt, nn, nw), add(nt, nn, -nw)]), skin, sw=1.8)
    s.merge_end()

    # 3. fur / scale overlays from mid-limb down, merged with the paw or foot
    if overlay and not o.get("smoke"):
        for sd in ("l", "r"):
            kn, an, hp = J["kn_" + sd], J["an_" + sd], J["hip_" + sd]
            s.merge_begin()
            _limb_overlay(s, [lerp(hp, kn, 0.8), kn, lerp(kn, an, 0.28), lerp(kn, an, 0.62), an],
                          [B["knee"] * 1.3 * U, B["knee"] * 1.12 * U, B["calf"] * 1.08 * U, B["calf"] * 0.82 * U, B["ankle"] * 1.25 * U],
                          o["fur"], unit(sub(hp, kn)), 31 if sd == "l" else 32, bool(o.get("scale_limbs")))
            draw_foot(sd, o["fur"])
            s.merge_end()
        for sd in ("l", "r"):
            if not crosses(sd):
                s.merge_begin()
                arm_overlay(sd)
                draw_hand(sd)
                s.merge_end()

    # 4. undergarments
    under = o.get("under", LINEN)
    if not o.get("smoke"):
        hw = B["hw"]
        s.merge_begin()
        if o["sex"] == "f":
            br = [T(J, 0.79, -hw * 0.98), T(J, 0.79, hw * 0.98), T(J, 0.9, hw * 0.93), T(J, 0.97, 0.2), T(J, 1.04, 0.07), T(J, 1.04, -0.07), T(J, 0.97, -0.2), T(J, 0.9, -hw * 0.93)]
        else:
            for sd in ("l", "r"):   # short legs of the shorts
                sp, ws = leg_shape(B, J, sd)
                hp, kn = J["hip_" + sd], J["kn_" + sd]
                w0, w1 = sum(ws[0]) / 2, sum(ws[1]) / 2
                s.shape(limb([sp[0], hp, lerp(hp, kn, 0.2)], [w0 * 1.03, w1 * 1.03, w1 * 0.97], caps=(False, False)), under, sw=2.2)
            s.line(curve([T(J, 1.0, 0), lerp(T(J, 1.0, 0), lerp(lerp(J["hip_l"], J["kn_l"], 0.2), lerp(J["hip_r"], J["kn_r"], 0.2), 0.5), 0.9)]), 1.3, INK, 0.8)   # inseam
            br = [T(J, 0.77, -hw * 1.02), T(J, 0.77, hw * 1.02), T(J, 0.95, hw * 1.0), T(J, 1.06, 0.06), T(J, 1.06, -0.06), T(J, 0.95, -hw * 1.0)]
        s.shape(smooth(br, corners=(0, 1)), under, sw=2.2)
        s.line(curve([T(J, 0.82, -hw * 0.97), T(J, 0.825, 0), T(J, 0.82, hw * 0.97)]), 1.2, INK, 0.6)
        s.merge_end()
    else:
        s.shape(limb([T(J, 0.78, -B["hw"] * 1.05), T(J, 0.8, 0), T(J, 0.78, B["hw"] * 1.05)], [0.07 * U] * 3, caps=(False, False)), "#c9a227", sw=2.0)
    if o["sex"] == "f":
        ch, tb = B["chest"], 0.3 + 0.035 * B["bust"]
        top = [T(J, 0.19, -ch * 0.99), T(J, 0.18, -0.1), T(J, 0.2, 0), T(J, 0.18, 0.1), T(J, 0.19, ch * 0.99), T(J, tb, ch * 0.95),
               T(J, tb + 0.03, ch * 0.5), T(J, tb, 0.05), T(J, tb - 0.02, 0), T(J, tb, -0.05), T(J, tb + 0.03, -ch * 0.5), T(J, tb, -ch * 0.95)]
        s.shape(smooth(top, corners=(0, 4, 5, 11)), under, sw=2.2)
        for sg in (-1, 1):
            s.line(curve([T(J, 0.215, sg * 0.03), T(J, tb - 0.04, sg * ch * 0.22), T(J, tb - 0.01, sg * ch * 0.6)]), 1.2, INK, 0.5)

    # 5. arms in front of the torso, each one merged with its hand
    for sd in ("l", "r"):
        if crosses(sd):
            s.merge_begin()
            draw_arm(sd)
            if overlay:
                arm_overlay(sd)
            draw_hand(sd)
            s.merge_end()
    if o.get("cuffs"):
        for sd in ("l", "r"):
            el, wr = J["el_" + sd], J["wr_" + sd]
            s.shape(limb([lerp(el, wr, 0.78), wr], [B["wrist"] * 1.35 * U, B["wrist"] * 1.3 * U], caps=(False, False)), "#c9a227", sw=2.0)

    # 6. head
    s.group(rot_head)
    if beast:
        beast_head(s, HP, beast, o, hu)
    else:
        s.merge_begin()
        human_ears(s, HP, o["ears"], skin)
        cw, jw, jy, chw, cy = FACES[o.get("face", "oval")]
        if o["sex"] == "m":
            jw, chw = jw + 0.03, chw + 0.02
        face = [(0, 0), (0.28, 0.03), (0.42, 0.16), (0.46, 0.34), (0.45, 0.5), (cw, 0.64), (jw, jy), (chw, cy - 0.03), (0, cy)]
        face = face + [(-x, y) for x, y in face[-2:0:-1]]
        s.shape(smooth([HP(*p) for p in face]), skin, sw=2.4, off=(-5, -3))
        s.merge_end()
        face_d = smooth([HP(*p) for p in face])
        # the fringe throws a hard shadow onto the forehead (Gachiakuta look)
        t = Svg()
        t.n = s.n + 5000
        draw_hair(t, lambda x, y: HP(x + 0.025, y + 0.07), front, o["hair"], skin, hu)
        s.n = t.n + 1
        s.defs.extend(t.defs)
        fid = s._id()
        s.defs.append('<filter id="%s"><feFlood flood-color="%s"/><feComposite in2="SourceAlpha" operator="in"/></filter>' % (fid, shade_of(skin, 0.8)))
        s.clip_begin(face_d)
        s.raw('<g filter="url(#%s)">%s</g>' % (fid, "".join(t.parts)))
        s.end()
        ew = (0.215 if o["sex"] == "f" else 0.2) * hu
        if o.get("shadow"):
            for sg in (-1, 1):
                s.fill(smooth(_circle(HP(sg * 0.2, 0.64), ew * 0.62, ew * 0.4, 10)), "#5a3a5a", 0.35)
        if o.get("horns") and not beast:
            for sg in (-1, 1):
                s.flat(smooth(_circle(HP(sg * 0.34, 0.74), 0.03 * hu, 0.02 * hu, 6)), o["fur"], 1.0)
        for sg in (-1, 1):
            eye(s, HP(sg * 0.2, 0.6), ew, o["eyes"], o["iris"], sg, slit=o.get("slit", False), glow=o.get("glow", False))
            brow(s, HP(sg * 0.21, 0.6 - EYE_STYLES[o["eyes"]]["h"] * 0.25 - 0.13), ew * 1.15, EYE_STYLES[o["eyes"]]["brow"], mix(darker(o["hair"], 0.6), INK, 0.3), sg)
        if o.get("blush", o["eyes"] in ("shoujo", "gentle", "round", "tareme")):   # soft round blush, as in Dungeon Meshi
            for sg in (-1, 1):
                s.fill(smooth(_circle(HP(sg * 0.25, 0.75), 0.085 * hu, 0.05 * hu, 10)), "#e47f7f", 0.32)
        # nose: a shadow-side stroke, a nostril tick and a small cast shadow
        s.fill(smooth([HP(0.03, 0.67), HP(0.075, 0.76), HP(0.02, 0.785)]), shade_of(skin, 0.82), 0.8)
        s.line(curve([HP(0.025, 0.66), HP(0.045, 0.745), HP(0.005, 0.775)]), 1.3, INK, 0.8)
        s.line(curve([HP(-0.035, 0.77), HP(-0.015, 0.778)]), 1.1, INK, 0.6)
        mouth(s, HP(0, 0.87), 0.12 * hu, o.get("mouth", "smile"), o.get("fang", False))
        s.line(curve([HP(-0.03, 0.925), HP(0.03, 0.925)]), 1.0, INK, 0.4)   # lower lip shadow
        if o.get("beard"):
            bd = [(-0.46, 0.5), (-0.4, 0.72), (-0.2, 0.86), (-0.08, 0.8), (0.08, 0.8), (0.2, 0.86), (0.4, 0.72), (0.46, 0.5), (0.48, 0.9), (0.3, 1.3), (0.14, 1.25), (0.06, 1.6), (0, 1.5), (-0.06, 1.6), (-0.14, 1.25), (-0.3, 1.3), (-0.48, 0.9)]
            s.shape(smooth([HP(*p) for p in bd]), o["hair"], sw=2.2, shade_col=darker(o["hair"], 0.72))
            s.flat(smooth([HP(-0.16, 0.86), HP(0, 0.82), HP(0.16, 0.86), HP(0.08, 0.92), HP(-0.08, 0.92)]), darker(o["hair"], 0.85), 1.6)
            for x in (-0.14, 0.14):
                s.flat(smooth(_circle(HP(x, 1.22), 0.04 * hu, 0.03 * hu, 8)), "#c9a227", 1.2)
        if o.get("aears"):
            animal_ears(s, HP, o["aears"], o["fur"], "#e8a0a0" if o["aears"] == "cat" else mix(o["fur"], "#ffffff", 0.5), tip=INK if o["aears"] == "fox" else None)
        draw_hair(s, HP, front, o["hair"], skin, hu)
        if o.get("horns"):
            for sg in (-1, 1):
                s.shape(limb([HP(sg * 0.24, 0.12), HP(sg * 0.4, -0.08), HP(sg * 0.58, -0.22), HP(sg * 0.64, -0.42)], [0.06 * hu, 0.05 * hu, 0.035 * hu, 0.008 * hu]), "#e8dfc9", sw=2.0)
        if o.get("goggles"):
            s.line(curve([HP(-0.5, 0.26), HP(0, 0.18), HP(0.5, 0.26)]), 5, "#3a3030")
            for sg in (-1, 1):
                s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#7fb0b8" stroke="#3a3030" stroke-width="4"/>' % (HP(sg * 0.17, 0.2) + (0.1 * hu,)))
                s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#ffffff" opacity="0.6"/>' % (HP(sg * 0.17 - 0.04, 0.17) + (0.025 * hu,)))
    s.end()

    if guides:
        g = lambda d, w=1.6: s.line(d, w, GUIDE, 0.75)
        for k in ("sh_l", "sh_r", "el_l", "el_r", "wr_l", "wr_r", "kn_l", "kn_r", "an_l", "an_r", "hip_l", "hip_r"):
            c = J[k]
            r = (0.1 if k[:2] in ("wr", "an") else 0.13) * U
            s.raw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-width="1.6" opacity="0.75"/>' % (c + (r, GUIDE)))
        s.group(rot_head)
        s.raw('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="none" stroke="%s" stroke-width="1.4" opacity="0.6"/>' % (HP(0, 0.42) + (0.46 * hu, 0.43 * hu, GUIDE)))
        g(curve([HP(0, -0.02), HP(0, 1.0)]), 1.2)
        g(curve([HP(-0.46, 0.55), HP(0, 0.6), HP(0.46, 0.55)]), 1.2)
        s.end()
        g(curve([J["N"], lerp(J["N"], J["C"], 0.5), J["C"]]), 1.2)
    s.J, s.B = J, B
    return s


def ruler(s, top, heads):
    """Head-unit ruler lines across a template sheet."""
    for k in range(int(math.ceil(heads)) + 1):
        y = top + k * U
        s.line("M20 %.1f L%d %.1f" % (y, s.w - 20, y), 1.0, GUIDE, 0.35, "6 6")
        s.raw('<text x="24" y="%.1f" font-family="sans-serif" font-size="18" fill="%s" opacity="0.8">%d</text>' % (y - 4, GUIDE, k))


# ------------------------------------------------------------------ pose library (from the user's pose references)

def _p(B, **kw):
    p = std_pose(B)
    p.update(kw)
    return p


POSES = {
    "idle": lambda B: std_pose(B),
    "hand_on_hip": lambda B: _p(B, ts=-3, hn=6, pel=(0.06, 0), r_ua=48, r_fa=-35, r_hand=("fist", 20), l_th=2, l_sh=0, r_th=12, r_sh=4,
                                r_foot=("front", 1, 18)),
    "guard": lambda B: _p(B, l_ua=-38, l_fa=162, r_ua=36, r_fa=-160, l_hand=("fist", 0), r_hand=("fist", 0),
                          l_th=-24, l_sh=4, r_th=24, r_sh=-4, l_foot=("front", -1, 18), r_foot=("front", 1, 18)),
    "overhead": lambda B: _p(B, hn=-4, l_ua=-150, l_fa=172, r_ua=146, r_fa=-176, l_hand=("grip", 0), r_hand=("grip", 0),
                             l_th=-18, l_sh=-4, r_th=16, r_sh=6, props=[("sword", "r", 186, 2.3)]),
    "lunge": lambda B: _p(B, ts=10, hn=-6, l_th=-48, l_sh=-46, r_th=52, r_sh=4, r_ua=78, r_fa=88, r_hand=("fist", 0), l_ua=-55, l_fa=-95, l_hand=("open", 0),
                          l_foot=("side", -1, 20), r_foot=("side", 1, 0)),
    "crouch": lambda B: _p(B, hn=8, l_th=-72, l_sh=12, r_th=72, r_sh=-12, l_ua=-25, l_fa=40, r_ua=28, r_fa=-36,
                           l_foot=("front", -1, 24), r_foot=("front", 1, 24), l_hand=("open", 0), r_hand=("fist", 0)),
    "jump_kick": lambda B: _p(B, ts=-14, hn=10, air=True, pel=(0, -0.7), l_th=-16, l_sh=80, r_th=84, r_sh=92, l_ua=-110, l_fa=-140,
                              r_ua=30, r_fa=-150, l_hand=("open", 0), r_hand=("fist", 0), l_foot=("side", 1, -20), r_foot=("side", 1, -90)),
    "spear_thrust": lambda B: _p(B, ts=8, r_ua=72, r_fa=92, l_ua=30, l_fa=88, l_hand=("grip", 0), r_hand=("grip", 0), l_th=-22, l_sh=-18, r_th=26, r_sh=2,
                                 props=[("spear", "l", "r", 1.2, 1.3)], l_foot=("side", -1, 10), r_foot=("side", 1, 0)),
    "casting": lambda B: _p(B, hn=-8, l_ua=-148, l_fa=-168, r_ua=150, r_fa=170, l_hand=("open", 0), r_hand=("open", 0), l_th=-6, r_th=6),
    "dash": lambda B: _p(B, ts=18, hn=-10, air=True, pel=(0, -0.25), l_ua=-62, l_fa=-96, r_ua=54, r_fa=128, l_hand=("open", 0), r_hand=("fist", 0),
                         r_th=64, r_sh=-6, l_th=-22, l_sh=-52, r_foot=("side", 1, 30), l_foot=("side", -1, -30)),
    "archer": lambda B: _p(B, hn=-14, l_ua=-87, l_fa=-90, l_hand=("grip", 0), r_ua=82, r_fa=-96, r_hand=("fist", 0), l_th=-10, l_sh=-2, r_th=12, r_sh=2,
                           props=[("bow", "l", -90, "r")]),
    "heroic": lambda B: _p(B, hn=-6, l_ua=-40, l_fa=32, l_hand=("fist", 10), r_ua=158, r_fa=176, r_hand=("fist", 0), l_th=-12, l_sh=-2, r_th=10, r_sh=4,
                           l_foot=("front", -1, 16), r_foot=("front", 1, 16)),
}
