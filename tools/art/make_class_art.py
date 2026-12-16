#!/usr/bin/env python3
"""Class outfit + pose sketches: each class gets one signature pose and an
outfit, drawn over the race bodies (tools/art/make_race_art.py) with the
anime/manga faces, in the same ink style.

    python3 tools/art/make_class_art.py OUT_DIR            # writes class_<name>.svg
    node tools/art/render_enemy_art.js OUT_DIR [--scale 2]
    python3 tools/art/make_class_art.py OUT_DIR --sheet    # contact sheet

A pose is a skeleton (head, shoulders, elbows, wrists, hips, knees, ankles) in
the 600x800 base space; the race frame rescales it, so the same class pose and
outfit fit any race. Races and sexes per class are only for the sketch.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_enemy_art as E  # noqa: E402
from make_enemy_art import P, INK, darker, lerp, local, limb_path, capsule, scratches, bbox, hem, seg, leg, hand  # noqa: E402
import make_race_art as R  # noqa: E402
import anime_style as A  # noqa: E402
A.install(globals())

GROUND = E.GROUND
E.W, E.H = 800, 960      # drawing is shifted (100, 130) for weapons, capes and effects
STEEL, IRON, BRASS, GOLD = "#b8bcc4", "#7a7e86", "#b08a3a", "#c9a227"
METALS = {STEEL, IRON, BRASS, GOLD, "#8f8b82", "#6a6a72"}      # drawing is shifted (80, 110) for weapons and capes


def J_of(pose, F):
    return {k: (F.p(v) if isinstance(v, tuple) and len(v) == 2 and isinstance(v[0], (int, float)) else v) for k, v in pose.items()}


def rig(o, F, **pose):
    """A pose skeleton in base space -> frame space; the head is lifted by the
    race's head_dy so the bigger anime head keeps its chin on the neck."""
    J = J_of(pose, F)
    J["head"] = add(J["head"], o.get("head_dx", 0) * 0, o.get("head_dy", 0))
    return J


# ------------------------------------------------------------------ armour textures (clipped inside shapes)

def tex_rings(box, step=11, col="#4a4e56"):
    """Mail: rows of little half-rings."""
    out, y, row = "", box[1], 0
    while y < box[3]:
        x = box[0] + (step / 2 if row % 2 else 0)
        while x < box[2]:
            out += '<path d="M%g %g a%g %g 0 0 0 %g 0" fill="none" stroke="%s" stroke-width="1.7"/>' % (x, y, step * 0.45, step * 0.42, step * 0.9, col)
            x += step
        y += step * 0.62
        row += 1
    return out


def tex_quilt(box, step=24, col="#6a5a44"):
    """Gambeson: diamond quilting in dashed stitches."""
    out = ""
    w, h = box[2] - box[0], box[3] - box[1]
    n = int((w + h) / step) + 2
    for i in range(n):
        x = box[0] - h + i * step
        out += '<path d="M%g %g l%g %g M%g %g l%g %g" stroke="%s" stroke-width="1.8" stroke-dasharray="5 4"/>' % (x, box[1], h, h, x + h, box[1], -h, h, col)
    return out


def tex_lames(box, step=18, col="#555"):
    """Plate lames / lacquered lamellar: horizontal bands with rivets."""
    out, y = "", box[1] + step
    while y < box[3]:
        out += '<path d="M%g %g L%g %g" stroke="%s" stroke-width="2.4"/>' % (box[0], y, box[2], y, col)
        for x in range(int(box[0]) + 10, int(box[2]), 26):
            out += '<circle cx="%g" cy="%g" r="2.2" fill="%s"/>' % (x, y - step * 0.45, col)
        y += step
    return out


def tex_lacing(box, step=16, col="#d8c9a0", lace="#b3262d"):
    """Samurai lamellar: small scales with coloured lacing every row."""
    out, y = "", box[1] + step
    while y < box[3]:
        out += '<path d="M%g %g L%g %g" stroke="%s" stroke-width="4"/>' % (box[0], y, box[2], y, lace)
        for x in range(int(box[0]), int(box[2]), 12):
            out += '<path d="M%g %g l0 %g" stroke="%s" stroke-width="1.6"/>' % (x, y - step + 3, step - 6, col)
        y += step
    return out


def mid(a, b):
    return lerp(a, b, 0.5)


def add(p, dx, dy):
    return (p[0] + dx, p[1] + dy)


# ------------------------------------------------------------------ body pieces

def torso_pts(J, sex):
    sl, sr, hl, hr = J["sh_l"], J["sh_r"], J["hip_l"], J["hip_r"]
    nk = add(mid(sl, sr), 0, -16)
    ins = 18 if sex == "f" else 10
    wl = lerp(sl, hl, 0.62)
    wr = lerp(sr, hr, 0.62)
    c = mid(wl, wr)
    wl = lerp(wl, c, ins / max(1, abs(wr[0] - wl[0])))
    wr = lerp(wr, c, ins / max(1, abs(wr[0] - wl[0])))
    return [add(sl, -12, 4), add(nk, -26, 4), add(nk, 26, 4), add(sr, 12, 4), wr, add(hr, 10, 4), add(hl, -10, 4), wl]


def foot_at(s, an, L, col, d, ang, claws=False, boot=None):
    s.group("rotate(%g %g %g)" % (math.degrees(ang) * d, an[0], an[1]))
    if boot and boot in METALS:   # sabaton: lames over the instep
        g = 0.36 * L
        bp = [(-0.32 * L, g), (-0.38 * L, 0.12 * L), (-0.24 * L, -0.12 * L), (0.14 * L, -0.12 * L), (0.42 * L, 0.06 * L), (0.82 * L, 0.12 * L), (1.04 * L, 0.24 * L), (0.98 * L, g)]
        s.shape(P([(an[0] + x * d, an[1] + y) for x, y in bp]), boot)
        for t in (0.1, 0.3, 0.5):
            s.line("M%g %g L%g %g" % (an[0] + (t * L) * d, an[1] - 0.08 * L + t * 0.3 * L, an[0] + (t * L + 0.06 * L) * d, an[1] + g - 0.04 * L), 2.4, darker(boot, 0.55))
        s.end()
        return
    if boot:
        g = 0.36 * L
        bp = [(-0.32 * L, g), (-0.38 * L, 0.12 * L), (-0.24 * L, -0.12 * L), (0.14 * L, -0.12 * L), (0.42 * L, 0.06 * L), (0.82 * L, 0.12 * L), (1.0 * L, 0.24 * L), (0.94 * L, g)]
        s.shape(P([(an[0] + x * d, an[1] + y) for x, y in bp]), boot)
        s.line("M%g %g L%g %g" % (an[0] - 0.34 * L * d, an[1] + 0.3 * L, an[0] + 0.96 * L * d, an[1] + 0.3 * L), 3, darker(boot, 0.5))
    else:
        R.foot_hero(s, an, L, col, d, claws=claws)
    s.end()


def legs(s, J, o, F, pants=None, boots=None, boot_h=0.5, flare=1.0, cut=0.86, wraps=False, greaves=None, sides=("l", "r")):
    lw = 30 * F.sx * F.limb * o.get("build_limb", 1.0)
    L = o.get("foot_L", R.FOOT_L) * F.sx
    col = o.get("limb_col", o["skin"])
    for side in sides:
        hip, kn, an = J["hip_" + side], J["kn_" + side], J["an_" + side]
        d = J.get("fd_" + side, -1 if side == "l" else 1)
        ang = J.get("fa_" + side, 0.0)
        if ang == 0.0 and abs(an[1] - (GROUND - 0.36 * L)) < 30:
            an = (an[0], GROUND - 0.36 * L)
        leg(s, hip, kn, an, lw, col)
        if pants:
            s.shape(limb_path([hip, kn, lerp(kn, an, cut)], [lw * 1.22, lw * 1.0 * flare, lw * 0.95 * flare * (1.25 if flare > 1.2 else 1)], cap=False), pants,
                    lines=scratches(bbox([hip, kn, an]), 10, int(hip[0]), darker(pants, 0.55), 2.2, 18))
        if boots:
            s.shape(limb_path([lerp(kn, an, 1 - boot_h), an], [lw * 0.92, lw * 0.72], cap=False), boots)
            s.line(seg(*local(lerp(kn, an, 1 - boot_h), math.atan2(an[1] - kn[1], an[0] - kn[0]), [(0, -lw * 0.95), (0, lw * 0.95)])), 6, darker(boots, 0.6))
        if wraps:
            R.wraps_on(s, lerp(kn, an, 0.45), an, lw * 0.5, 3)
        g = greaves.get(side) if isinstance(greaves, dict) else greaves
        if g:
            la = math.atan2(an[1] - kn[1], an[0] - kn[0])
            s.shape(limb_path([lerp(kn, an, 0.12), lerp(kn, an, 0.5), lerp(kn, an, 0.92)], [lw * 0.95, lw * 1.05, lw * 0.78], cap=False), g,
                    lines=tex_lames(bbox([kn, an], lw), 999, darker(g, 0.6)))
            s.line(seg(*local(lerp(kn, an, 0.5), la, [(-lw * 0.3, 0), (lw * 0.9, 0)])), 2.4, darker(g, 0.55))
            knee_cop(s, kn, math.atan2(kn[1] - hip[1], kn[0] - hip[0]), lw, g, d)
        foot_at(s, an, L, col, d, ang, o.get("claws", False), boots)


def arm_side(s, J, o, F, side, kind="fist", hand_ang=None, hr=None, col=None):
    aw = 19 * F.sx * F.limb * o.get("build_limb", 1.0)
    sh, el, wr = J["sh_" + side], J["el_" + side], J["wr_" + side]
    hr = (hr or o.get("hand", 64)) * F.sx / E.HAND_SCALE
    E.arm(s, sh, el, wr, aw, col or o.get("limb_col", o["skin"]), kind=kind, hr=hr, side=-1 if side == "l" else 1,
          hand_ang=J.get("ha_" + side, hand_ang))
    return aw


def neck_and_head(s, J, o, F):
    hc = J["head"]
    nb = add(mid(J["sh_l"], J["sh_r"]), 0, -14)
    nw = 20 * F.sx * o.get("neck", 1.0)
    s.shape(P([(hc[0] - nw * 0.8, hc[1] + 30), (hc[0] + nw * 0.8, hc[1] + 30), (nb[0] + nw * 1.2, nb[1] + 10), (nb[0] - nw * 1.3, nb[1] + 10)]), o.get("fur", o["skin"]) if o.get("muzzle") else o["skin"])


def head(s, J, o):
    R.hero_head(s, J["head"], o.get("head_k", 1.15), o)


def back_hair_and_tail(s, J, o, F):
    if o.get("hair_back"):
        R.hair_back(s, J["head"], o.get("head_k", 1.15), o)
    if o.get("tail"):
        R.tail(s, F, o["tail"], o.get("tail_col", o.get("fur", o["skin"])), o.get("tail_tip"))


# ------------------------------------------------------------------ clothing pieces

def top(s, J, o, col, below=0.0, seed=1, vneck=True, ragged=True, trim=None, tex=None):
    """A shirt / tunic / gi over the torso; below > 0 extends it past the hips."""
    t = torso_pts(J, o["sex"])
    if below > 0:
        hl, hr = t[6], t[5]
        ext = hem(hr[0] + 12, hl[0] - 12, max(hl[1], hr[1]) + below * 0.7, below * 0.4, seed, 8) if ragged else \
            [(hr[0] + 12, hr[1] + below), (hl[0] - 12, hl[1] + below)]
        t = t[:5] + [add(hr, 12, 0)] + ext + [add(hl, -12, 0)] + t[7:]
    s.shape(P(t), col, lines=tex(bbox(t)) if tex else scratches(bbox(t), 18, seed, darker(col, 0.55), 2.2, 16))
    if vneck:
        nk = add(mid(J["sh_l"], J["sh_r"]), 0, -12)
        v = [add(nk, -24, 0), add(nk, 0, 60), add(nk, 24, 0)]
        s.flat(P(v), o.get("fur", o["skin"]), 3)
        if trim:
            s.line("M%g %g L%g %g L%g %g" % (v[0] + v[1] + v[2]), 7, trim)
    return t


def sleeve(s, J, side, w, col, to=0.45, seed=3, cuff=None):
    sh, el, wr = J["sh_" + side], J["el_" + side], J["wr_" + side]
    end = lerp(el, wr, to) if to > 0 else lerp(sh, el, 0.8)
    pts = [sh, el, end] if to > 0 else [sh, end]
    ws = [w * 1.35, w * 1.05, w * 1.12] if to > 0 else [w * 1.35, w * 1.15]
    s.shape(limb_path(pts, ws, cap=False), col, lines=scratches(bbox(pts, w), 6, seed, darker(col, 0.55), 2.2, 14))
    if cuff:
        a = math.atan2(end[1] - pts[-2][1], end[0] - pts[-2][0])
        s.line(seg(*local(end, a, [(0, -ws[-1]), (0, ws[-1])])), 7, cuff)


def wide_sleeve(s, J, side, col, drop=120, seed=5, trim=None):
    sh, el, wr = J["sh_" + side], J["el_" + side], J["wr_" + side]
    a = lerp(el, wr, 0.55)
    pts = [add(sh, 0, -16), add(el, 0, -14), add(a, 0, -16), add(a, 0, drop * 0.8), add(lerp(sh, a, 0.4), 0, drop), add(sh, 0, 30)]
    s.shape(P(pts), col, lines=scratches(bbox(pts), 8, seed, darker(col, 0.6), 2.2, 16))
    if trim:
        s.line(seg(add(a, 0, -16), add(a, 0, drop * 0.8)), 6, trim)


def sash(s, J, col, w=12, tails=True, dy=-6):
    hl, hr = add(J["hip_l"], -14, dy), add(J["hip_r"], 14, dy)
    s.shape(limb_path([hl, mid(hl, hr), hr], [w, w * 1.1, w], cap=False), col)
    if tails:
        k = add(lerp(hl, hr, 0.25), 0, 6)
        s.shape(P([k, add(k, 16, 4), add(k, 4, 70), add(k, -14, 76), add(k, -10, 10)]), col, sw=4)


def belt(s, J, col="#3a2a22", buckle="#c9a227", dy=-8):
    hl, hr = add(J["hip_l"], -14, dy), add(J["hip_r"], 14, dy)
    s.shape(limb_path([hl, mid(hl, hr), hr], [9, 9, 9], cap=False), col)
    c = mid(hl, hr)
    s.flat(P([add(c, -10, -9), add(c, 10, -9), add(c, 10, 9), add(c, -10, 9)]), buckle, 3)


def pauldron(s, J, side, col, r=34, spikes=0, layers=2):
    sh = J["sh_" + side]
    other = J["sh_" + ("r" if side == "l" else "l")]
    a = math.atan2(sh[1] - other[1], sh[0] - other[0])     # outward
    for i in range(layers):
        c = local(sh, a, [(6 + i * 4, -6 + i * 14)])[0]
        rr = r * (1 - i * 0.12)
        pts = local(c, a, [(-rr * 0.9, -rr * 0.3), (-rr * 0.4, -rr * 0.85), (rr * 0.5, -rr * 0.8), (rr * 1.05, -rr * 0.1), (rr * 0.9, rr * 0.5), (-rr * 0.6, rr * 0.4)])
        s.shape(P(pts), col, lines=scratches(bbox(pts), 6, 7 + i, darker(col, 0.55), 2, 10))
    for k in range(spikes):
        b = local(sh, a, [(4 + k * 14, -r * 0.75)])[0]
        s.flat(P([add(b, -7, 4), add(b, 2, -30), add(b, 9, 6)]), "#d8d2c4", 3)


def chestplate(s, J, o, col, emblem=None, low=0.62):
    sl, sr, hl, hr = J["sh_l"], J["sh_r"], J["hip_l"], J["hip_r"]
    nk = add(mid(sl, sr), 0, -6)
    wl, wr = lerp(sl, hl, low), lerp(sr, hr, low)
    pts = [add(sl, 4, 8), add(nk, -22, 6), add(nk, 0, 18), add(nk, 22, 6), add(sr, -4, 8), add(wr, -4, 0), add(mid(wl, wr), 0, 16), add(wl, 4, 0)]
    s.shape(P(pts), col, lines=scratches(bbox(pts), 8, 11, darker(col, 0.55), 2, 12))
    s.line(seg(add(nk, 0, 18), add(mid(wl, wr), 0, 16)), 2.6, darker(col, 0.5))
    if emblem:
        c = lerp(add(nk, 0, 18), mid(wl, wr), 0.4)
        sun(s, c, 16, emblem)


def sun(s, c, r, col):
    pts = []
    for i in range(16):
        a = i * math.pi / 8
        rr = r if i % 2 == 0 else r * 0.55
        pts.append((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr))
    s.flat(P(pts), col, 2.5)


def tabard(s, J, col, length=170, emblem=None, seed=13, w=0.5):
    sl, sr, hl, hr = J["sh_l"], J["sh_r"], J["hip_l"], J["hip_r"]
    c = mid(sl, sr)
    hw = abs(sr[0] - sl[0]) * w / 2
    top_y = c[1] + 20
    hc = mid(hl, hr)
    pts = [(c[0] - hw, top_y), (c[0] + hw, top_y), (hc[0] + hw * 0.9, hc[1])] + hem(hc[0] + hw * 0.9, hc[0] - hw * 0.9, hc[1] + length * 0.55, length * 0.4, seed, 5) + [(hc[0] - hw * 0.9, hc[1])]
    s.shape(P(pts), col, lines=scratches(bbox(pts), 14, seed, darker(col, 0.6), 2, 14))
    if emblem:
        sun(s, (c[0], top_y + 70), 18, emblem)


def cape(s, J, col, flow=1, length=760, seed=17, inner=None):
    sl, sr = J["sh_l"], J["sh_r"]
    pts = [add(sl, -10, -6), add(sr, 10, -6), add(sr, 60 * flow + 40, 200), (sr[0] + 90 * flow + 30, length)] + \
        hem(sr[0] + 90 * flow + 30, sl[0] + 40 * flow - 60, length + 10, 50, seed, 8) + [add(sl, 40 * flow - 70, 220)]
    s.shape(P(pts), col, lines=scratches(bbox(pts), 30, seed, darker(col, 0.55), 2.4, 22))
    if inner:
        s.line("M%g %g L%g %g" % (add(sl, -10, -6) + add(sl, 40 * flow - 70, 220)), 8, inner)


def scarf(s, J, col, flow=-1, seed=19):
    nk = add(mid(J["sh_l"], J["sh_r"]), 0, -10)
    s.shape(limb_path([add(nk, -34, 2), add(nk, 0, 14), add(nk, 34, 2)], [14, 16, 14], cap_steps=2), col)
    b = add(nk, -20 * flow, 6)
    t1 = [b, add(b, 120 * flow, -10), add(b, 230 * flow, 30), add(b, 200 * flow, 50), add(b, 110 * flow, 22), add(b, 10 * flow, 26)]
    t2 = [add(b, 0, 10), add(b, 100 * flow, 40), add(b, 180 * flow, 100), add(b, 150 * flow, 110), add(b, 80 * flow, 60), add(b, 4 * flow, 30)]
    s.shape(P(t1), col, lines=scratches(bbox(t1), 8, seed, darker(col, 0.55)))
    s.shape(P(t2), darker(col, 0.9), lines=scratches(bbox(t2), 8, seed + 1, darker(col, 0.55)))


def bracer(s, J, side, col, w=None, studs=True):
    el, wr = J["el_" + side], J["wr_" + side]
    w = w or 20
    a, b = lerp(el, wr, 0.35), lerp(el, wr, 0.88)
    s.shape(limb_path([a, b], [w * 1.25, w * 0.95], cap=False), col, lines=scratches(bbox([a, b], w), 5, int(a[0]), darker(col, 0.55), 2, 10))
    if studs:
        for t in (0.25, 0.55, 0.85):
            p = lerp(a, b, t)
            s.parts.append('<circle cx="%g" cy="%g" r="3.5" fill="#d8d2c4" stroke="%s" stroke-width="1.5"/>' % (p[0], p[1], INK))


def robe(s, J, col, hem_y=740, flare=80, split=True, seed=23, trim=None, collar=None):
    """A long coat or robe from the shoulders to hem_y, open in front."""
    sl, sr, hl, hr = J["sh_l"], J["sh_r"], J["hip_l"], J["hip_r"]
    c = mid(hl, hr)
    if split:
        for side, sh_, hp in (("l", sl, hl), ("r", sr, hr)):
            sg = -1 if side == "l" else 1
            pts = [add(sh_, -12 * sg * -1, -4), add(mid(sl, sr), 8 * sg, -10), add(c, 14 * sg, -60), add(c, 26 * sg, hem_y - c[1] - 40)] + \
                hem(c[0] + 26 * sg, hp[0] + flare * sg, hem_y, 40, seed + (1 if side == "r" else 0), 4) + [add(hp, flare * 0.4 * sg, 0)]
            s.shape(P(pts), col, lines=scratches(bbox(pts), 20, seed + 3, darker(col, 0.55), 2.4, 20))
            if trim:
                s.line("M%g %g L%g %g L%g %g" % (pts[1] + pts[2] + pts[3]), 7, trim)
    else:
        pts = [add(sl, -12, -4), add(sr, 12, -4), add(hr, flare * 0.4, 0)] + hem(hr[0] + flare, hl[0] - flare, hem_y, 40, seed, 9) + [add(hl, -flare * 0.4, 0)]
        s.shape(P(pts), col, lines=scratches(bbox(pts), 30, seed, darker(col, 0.55), 2.4, 20))
    if collar:
        nk = add(mid(sl, sr), 0, -14)
        for sg in (-1, 1):
            s.shape(P([add(nk, 10 * sg, 10), add(nk, 46 * sg, -6), add(nk, 70 * sg, -80), add(nk, 30 * sg, -50)]), collar)


def kilt(s, J, col, depth=110, seed=29, studs=False):
    hl, hr = add(J["hip_l"], -16, -8), add(J["hip_r"], 16, -8)
    pts = [hl, hr] + hem(hr[0] + 14, hl[0] - 14, max(hl[1], hr[1]) + depth * 0.7, depth * 0.35, seed, 7)
    s.shape(P(pts), col, lines=scratches(bbox(pts), 16, seed, darker(col, 0.55), 2.2, 16))
    if studs:
        for t in (0.15, 0.4, 0.65, 0.9):
            p = add(lerp(hl, hr, t), 0, 40)
            s.parts.append('<circle cx="%g" cy="%g" r="4" fill="#d8d2c4" stroke="%s" stroke-width="1.5"/>' % (p[0], p[1], INK))


def fur_mantle(s, J, col, seed=31):
    sl, sr = J["sh_l"], J["sh_r"]
    nk = add(mid(sl, sr), 0, -10)
    pts = [add(sl, -46, 20), add(sl, -30, -24), add(nk, -20, -22), add(nk, 20, -22), add(sr, 30, -24), add(sr, 46, 20)]
    # ragged lower edge
    for i in range(9):
        t = i / 8
        p = lerp(add(sr, 40, 30), add(sl, -40, 30), t)
        pts.append(add(p, 0, 34 if i % 2 == 0 else 6))
    s.shape(P(pts), col, lines=scratches(bbox(pts), 30, seed, darker(col, 0.55), 2.2, 14))


def beads(s, J, col="#8a5a3a", n=9, r=6, drop=60):
    sl, sr = J["sh_l"], J["sh_r"]
    a, b = add(sl, 24, 0), add(sr, -24, 0)
    for i in range(n):
        t = i / (n - 1)
        p = lerp(a, b, t)
        p = add(p, 0, math.sin(t * math.pi) * drop)
        s.parts.append('<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="2"/>' % (p[0], p[1], r * (1.6 if i == n // 2 else 1), col, INK))


def mask(s, J, o, col):
    """Cloth mask over the lower face (shinobi)."""
    x, y = J["head"]
    k = o.get("head_k", 1.15)
    s.group("rotate(%g %g %g)" % (o.get("tilt", 0), x, y))
    pts = [(x - 46 * k, y + 14 * k), (x + 46 * k, y + 12 * k), (x + 36 * k, y + 34 * k), (x, y + 60 * k), (x - 36 * k, y + 34 * k)]
    s.shape(P(pts), col, sw=4.5)
    s.end()


def headband(s, J, o, col, tails=True):
    x, y = J["head"]
    k = o.get("head_k", 1.15)
    s.group("rotate(%g %g %g)" % (o.get("tilt", 0), x, y))
    s.shape(limb_path([(x - 48 * k, y - 36 * k), (x, y - 44 * k), (x + 48 * k, y - 38 * k)], [8 * k, 8 * k, 8 * k], cap=False), col)
    if tails:
        b = (x + 46 * k, y - 38 * k)
        s.shape(P([b, add(b, 60, 10), add(b, 90, 40), add(b, 50, 26), add(b, 70, 54), add(b, 30, 26), add(b, 0, 12)]), col, sw=4)
    s.end()


# ------------------------------------------------------------------ armour pieces (Dungeon Meshi / Goblin Slayer layering:
# padding under mail under plate, belts and pouches; Etrian / Log Horizon for the
# cleaner, bigger silhouette pieces)

def knee_cop(s, kn, a, lw, col, d=1):
    pts = local(kn, a, [(-lw * 0.6, -lw * 0.75), (lw * 0.4, -lw * 0.9), (lw * 0.75, 0), (lw * 0.4, lw * 0.95), (-lw * 0.6, lw * 0.8)])
    s.shape(P(pts), col, sw=4)
    wing_ = local(kn, a, [(-lw * 0.2, lw * 0.8 * d), (lw * 0.3, lw * 1.5 * d), (lw * 0.6, lw * 0.8 * d)])
    s.shape(P(wing_), darker(col, 0.9), sw=3.5)


def couter(s, J, side, col, w=20):
    sh, el, wr = J["sh_" + side], J["el_" + side], J["wr_" + side]
    a = math.atan2(wr[1] - el[1], wr[0] - el[0])
    s.shape(P(local(el, a, [(-w * 1.0, -w * 0.9), (w * 0.2, -w * 1.1), (w * 0.9, 0), (w * 0.2, w * 1.1), (-w * 1.0, w * 0.9)])), col, sw=4)


def plate_arm(s, J, side, col, w=20, gauntlet=True):
    """Rerebrace + couter + vambrace over an arm drawn in `col`."""
    sh, el, wr = J["sh_" + side], J["el_" + side], J["wr_" + side]
    for a_, b_ in ((lerp(sh, el, 0.25), lerp(sh, el, 0.85)), (lerp(el, wr, 0.2), lerp(el, wr, 0.82))):
        s.shape(limb_path([a_, b_], [w * 1.12, w * 1.0], cap=False), col, lines=tex_lames(bbox([a_, b_], w), 14, darker(col, 0.6)))
    couter(s, J, side, col, w)
    if gauntlet:
        c = lerp(el, wr, 0.9)
        aa = math.atan2(wr[1] - el[1], wr[0] - el[0])
        s.shape(P(local(c, aa, [(-w * 0.5, -w * 1.35), (w * 0.4, -w * 1.2), (w * 0.4, w * 1.2), (-w * 0.5, w * 1.35)])), col, sw=4)


def gorget(s, J, col):
    nk = add(mid(J["sh_l"], J["sh_r"]), 0, -14)
    s.shape(P([add(nk, -40, 6), add(nk, -26, -14), add(nk, 26, -14), add(nk, 40, 6), add(nk, 30, 26), add(nk, -30, 26)]), col,
            lines=tex_lames((nk[0] - 44, nk[1] - 14, nk[0] + 44, nk[1] + 26), 12, darker(col, 0.6)))


def tassets(s, J, col, depth=96, w=46, lames=3):
    """Plate skirt pieces hanging from the belt over each thigh."""
    for side, sg in (("l", -1), ("r", 1)):
        base = add(J["hip_" + side], 6 * sg, -8)
        a = math.pi / 2 - sg * 0.18
        for i in range(lames - 1, -1, -1):
            x0, x1 = i * depth / lames, (i + 1) * depth / lames + 8
            ww = w / 2 + i * 3
            s.shape(P(local(base, a, [(x0, -ww), (x1, -ww - 2), (x1 + 6, 0), (x1, ww + 2), (x0, ww)])), col, sw=4)


def mail_skirt(s, J, col=IRON, depth=120, seed=201):
    hl, hr = add(J["hip_l"], -20, -8), add(J["hip_r"], 20, -8)
    pts = [hl, hr] + hem(hr[0] + 16, hl[0] - 16, max(hl[1], hr[1]) + depth * 0.8, depth * 0.2, seed, 10)
    s.shape(P(pts), col, lines=tex_rings(bbox(pts), 11, darker(col, 0.55)))


def pouch(s, p, col="#6b4a33", w=26, h=30):
    s.shape(P([add(p, -w / 2, 0), add(p, w / 2, 0), add(p, w / 2 + 2, h), add(p, -w / 2 - 2, h)]), col, sw=4)
    s.flat(P([add(p, -w / 2 - 3, -4), add(p, w / 2 + 3, -4), add(p, w / 2, h * 0.45), add(p, 0, h * 0.55), add(p, -w / 2, h * 0.45)]), darker(col, 0.8), 3.5)


def strap(s, a, b, col="#3a2a22", w=8, buckle=None):
    s.shape(limb_path([a, b], [w, w], cap=False), col, sw=3.5)
    if buckle:
        c = lerp(a, b, 0.5)
        s.flat(P([add(c, -7, -7), add(c, 7, -7), add(c, 7, 7), add(c, -7, 7)]), buckle, 2.5)


def bedroll(s, a, b, col="#7a6a4a"):
    s.shape(capsule(a, b, 22, 22), col, lines=scratches(bbox([a, b], 22), 10, 211, darker(col, 0.6)))
    for t in (0.25, 0.75):
        p = lerp(a, b, t)
        s.line(seg(add(p, -4, -24), add(p, 4, 24)), 6, "#3a2a22")


def plate_pauldron(s, J, side, col, r=40, lames=3, spikes=0, trim=None):
    """Big rounded pauldron built from overlapping lames (top lame last)."""
    sh = J["sh_" + side]
    other = J["sh_" + ("r" if side == "l" else "l")]
    a = math.atan2(sh[1] - other[1], sh[0] - other[0])
    for i in range(lames - 1, -1, -1):
        c = local(sh, a, [(8, -10 + i * 14)])[0]
        rr = r * (1 - i * 0.08)
        pts = local(c, a, [(-rr * 0.95, -rr * 0.2), (-rr * 0.55, -rr * 0.82), (rr * 0.35, -rr * 0.9), (rr * 1.05, -rr * 0.3), (rr * 1.12, rr * 0.38), (-rr * 0.8, rr * 0.3)])
        s.shape(P(pts), col, sw=4.5)
        if trim and i == 0:
            s.line("M%g %g L%g %g L%g %g" % (pts[3] + pts[4] + pts[5]), 5, trim)
    for k in range(spikes):
        b = local(sh, a, [(k * 18 - 6, -r * 0.85)])[0]
        s.flat(P([add(b, -7, 4), add(b, 2 + k * 4, -34), add(b, 9, 6)]), "#d8d2c4", 3)


def sode(s, J, side, col, lace="#b3262d", w=64, h=74):
    """Samurai shoulder guard: a hanging rectangular plate of laced rows."""
    sh = J["sh_" + side]
    sg = -1 if side == "l" else 1
    pts = [add(sh, -w / 2 + sg * 14, -12), add(sh, w / 2 + sg * 14, -12), add(sh, w / 2 + sg * 26, h), add(sh, -w / 2 + sg * 26, h)]
    s.shape(P(pts), col, lines=tex_lacing(bbox(pts), 15, darker(col, 0.7), lace))


# ------------------------------------------------------------------ effects (manga staging)

def speed_lines(s, box, ang, n, seed, col=INK, sw=2.4, lo=60, hi=150):
    import random
    r = random.Random(seed)
    for _ in range(n):
        x, y = r.uniform(box[0], box[2]), r.uniform(box[1], box[3])
        L = r.uniform(lo, hi)
        s.line("M%g %g l%g %g" % (x, y, math.cos(ang) * L, math.sin(ang) * L), sw * r.uniform(0.6, 1.2), col)


def radial_lines(s, c, r0, r1, n, seed, col=INK, sw=2.6):
    import random
    r = random.Random(seed)
    for i in range(n):
        a = i * 2 * math.pi / n + r.uniform(-0.1, 0.1)
        a0, a1 = r0 * r.uniform(0.9, 1.2), r1 * r.uniform(0.7, 1.1)
        s.line("M%g %g L%g %g" % (c[0] + math.cos(a) * a0, c[1] + math.sin(a) * a0, c[0] + math.cos(a) * a1, c[1] + math.sin(a) * a1), sw, col)


def slash_arc(s, c, r, a0, a1, w, col="#f8f4ea", edge="#7fe0ff", n=24):
    outer = [(c[0] + math.cos(a0 + (a1 - a0) * i / n) * r, c[1] + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]
    inner = []
    for i in range(n, -1, -1):
        t = i / n
        rr = r - w * math.sin(t * math.pi) ** 0.8
        a = a0 + (a1 - a0) * t
        inner.append((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr))
    s.parts.append('<path d="%s" fill="%s" opacity="0.35"/>' % (P(outer + inner), edge))
    s.flat(P(outer + inner), col, 3)


def burst(s, c, r0, r1, n, col="#f2e26a", seed=5):
    import random
    rnd = random.Random(seed)
    pts = []
    for i in range(n * 2):
        a = i * math.pi / n
        rr = (r1 * rnd.uniform(0.8, 1.15)) if i % 2 == 0 else r0
        pts.append((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr))
    s.flat(P(pts), col, 3.5)


def magic_circle(s, c, rx, ry, col="#7fe0c8", ang=0.0, runes=12):
    s.group("rotate(%g %g %g)" % (math.degrees(ang), c[0], c[1]))
    s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s" opacity="0.18"/>' % (c[0], c[1], rx, ry, col))
    for k, w in ((1.0, 5), (0.82, 3), (0.5, 3)):
        s.parts.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="none" stroke="%s" stroke-width="%g"/>' % (c[0], c[1], rx * k, ry * k, col, w))
    for i in range(runes):
        a = i * 2 * math.pi / runes
        p = (c[0] + math.cos(a) * rx * 0.91, c[1] + math.sin(a) * ry * 0.91)
        s.line("M%g %g l%g %g" % (p[0], p[1], math.cos(a + 1.2) * 8, math.sin(a + 1.2) * 8), 3, col)
    tri = [(c[0] + math.cos(a) * rx * 0.5, c[1] + math.sin(a) * ry * 0.5) for a in (-math.pi / 2, math.pi / 6, 5 * math.pi / 6)]
    s.line(P(tri), 2.5, col)
    s.end()


# ------------------------------------------------------------------ weapons

def sword(s, grip, tip, w=13, blade="#c9ccd0", guard="#c9a227", grip_col="#3a2a22"):
    a = math.atan2(tip[1] - grip[1], tip[0] - grip[0])
    L = math.hypot(tip[0] - grip[0], tip[1] - grip[1])
    s.shape(P(local(grip, a, [(30, -w), (L - 40, -w * 0.9), (L, 0), (L - 40, w * 0.9), (30, w)])), blade, lines=None)
    s.line(seg(*local(grip, a, [(34, 0), (L - 46, 0)])), 2.4, darker(blade, 0.6))
    s.shape(P(local(grip, a, [(22, -w * 2.6), (32, -w * 2.6), (32, w * 2.6), (22, w * 2.6)])), guard, sw=4)
    s.shape(P(local(grip, a, [(-34, -6), (22, -7), (22, 7), (-34, 6)])), grip_col, sw=4)
    s.flat(P(local(grip, a, [(-44, 0), (-34, -9), (-26, 0), (-34, 9)])), guard, 3)


def katana(s, grip, tip, sheath=None, blade="#d8dce0"):
    a = math.atan2(tip[1] - grip[1], tip[0] - grip[0])
    L = math.hypot(tip[0] - grip[0], tip[1] - grip[1])
    if sheath:
        sa = math.atan2(sheath[1] - grip[1], sheath[0] - grip[0])
        SL = math.hypot(sheath[0] - grip[0], sheath[1] - grip[1])
        s.shape(P(local(grip, sa, [(14, -9), (SL * 0.5, -10 - 6), (SL, -8), (SL + 6, 0), (SL, 8), (SL * 0.5, 10 - 6), (14, 9)])), "#1e1a24")
        s.line(seg(*local(grip, sa, [(40, -10), (40, 10)])), 4, "#b3262d")
    else:
        s.shape(P(local(grip, a, [(18, -9), (L * 0.5, -13), (L, -2), (L - 26, 8), (L * 0.5, 6), (18, 9)])), blade)
        s.line(seg(*local(grip, a, [(24, -4), (L - 30, -4)])), 2, darker(blade, 0.6))
    s.shape(P([(grip[0] + 13 * math.cos(t), grip[1] + 13 * math.sin(t)) for t in [i * math.pi / 4 for i in range(8)]]), "#2a2226", sw=3.5)
    s.shape(P(local(grip, a, [(-60, -6), (8, -7), (8, 7), (-60, 6)])), "#e8dfc9", sw=4)
    for t in range(-52, 4, 12):
        s.line(seg(*local(grip, a, [(t, -6), (t + 8, 6)])), 2.4, "#1e1a24")


def great_axe(s, a, b, blade="#b8bcc0"):
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    s.shape(capsule(a, b, 9, 10), "#5b4030", lines=scratches(bbox([a, b], 10), 16, 5, "#3a2a20"))
    for sg in (-1, 1):
        bl = local(b, ang, [(-30, 6 * sg), (-60, 40 * sg), (-40, 110 * sg), (10, 70 * sg), (30, 90 * sg), (24, 10 * sg)])
        s.shape(P(bl), blade, lines=scratches(bbox(bl), 6, 9, darker(blade, 0.6)))
    s.flat(P(local(b, ang, [(-10, -12), (20, -12), (20, 12), (-10, 12)])), "#5b4030", 3)


def spear(s, butt, tip, head="#c9ccd0", tassel="#b3262d"):
    a = math.atan2(tip[1] - butt[1], tip[0] - butt[0])
    s.shape(capsule(butt, tip, 6, 7), "#5b4030", lines=scratches(bbox([butt, tip], 8), 12, 7, "#3a2a20"))
    s.shape(P(local(tip, a, [(-6, -9), (30, -16), (76, 0), (30, 16), (-6, 9)])), head)
    b = local(tip, a, [(-14, 0)])[0]
    s.shape(P([b, add(b, -16, 30), add(b, -2, 60), add(b, 8, 26)]), tassel, sw=3.5)


def mace(s, grip, top, col="#c9a227"):
    a = math.atan2(top[1] - grip[1], top[0] - grip[0])
    s.shape(capsule(grip, top, 7, 7), "#5b4030")
    for k in range(6):
        fl = local(top, a + k * math.pi / 3, [(0, -6), (28, -10), (30, 10), (0, 6)])
        s.shape(P(fl), col, sw=4)
    s.flat("M%g %g a12 12 0 1 0 0.1 0" % (top[0], top[1] - 12), darker(col, 0.8), 3)


def kite_shield(s, c, w, h, col="#e8e0cc", rim="#c9a227", emblem="#c9a227", ang=0.0):
    pts = local(c, ang, [(-w, -h * 0.55), (w, -h * 0.55), (w * 0.95, h * 0.05), (0, h * 0.62), (-w * 0.95, h * 0.05)])
    s.shape(P(pts), rim)
    inner = local(c, ang, [(-w * 0.82, -h * 0.46), (w * 0.82, -h * 0.46), (w * 0.78, h * 0.03), (0, h * 0.5), (-w * 0.78, h * 0.03)])
    s.shape(P(inner), col, lines=scratches(bbox(inner), 12, 37, darker(col, 0.7)))
    sun(s, local(c, ang, [(0, -h * 0.08)])[0], w * 0.38, emblem)


def tome(s, c, ang=0.0, col="#4a2a3a", page="#e8dfc9", glyph="#94b83a"):
    cover = local(c, ang, [(-62, -40), (62, -40), (66, 40), (-66, 40)])
    s.shape(P(cover), col)
    for sg in (-1, 1):
        pg = local(c, ang, [(0, -34), (56 * sg, -38), (58 * sg, 32), (0, 36)])
        s.shape(P(pg), page, sw=3.5, lines=scratches(bbox(pg), 10, 41 + sg, darker(page, 0.6), 1.6, 8))
    s.line("M%g %g l10 -14 l10 14 l-10 14 Z" % local(c, ang, [(18, 0)])[0], 3, glyph)


def talisman(s, c, ang, col="#f4efdc", ink="#b3262d"):
    pts = local(c, ang, [(-14, -34), (14, -34), (14, 34), (-14, 34)])
    s.shape(P(pts), col, sw=3.5)
    a, b = local(c, ang, [(0, -24), (0, 22)])
    s.line(seg(a, b), 3, ink)
    for t in (0.25, 0.55):
        p = lerp(a, b, t)
        s.line(seg(*local(p, ang, [(-8, 0), (8, 6)])), 3, ink)


def gohei(s, lo, top):
    """A shrine staff with zigzag paper streamers."""
    s.shape(capsule(lo, top, 7, 7), "#e8dfc9", lines=scratches(bbox([lo, top], 8), 8, 47, "#b8a888"))
    for sg in (-1, 1):
        z = [top]
        for i in range(1, 5):
            z.append(add(top, sg * (14 if i % 2 else 2), i * 24))
        z += [add(top, sg * 22, 100), add(top, sg * 30, 92)]
        s.flat(P(z + [add(top, sg * 16, 8)]), "#f8f4ea", 3)


def dagger(s, grip, tip, col="#c9ccd0"):
    a = math.atan2(tip[1] - grip[1], tip[0] - grip[0])
    L = math.hypot(tip[0] - grip[0], tip[1] - grip[1])
    s.shape(P(local(grip, a, [(10, -9), (L, 0), (10, 9)])), col)
    s.shape(P(local(grip, a, [(4, -14), (12, -14), (12, 14), (4, 14)])), "#3a3030", sw=3.5)
    s.shape(P(local(grip, a, [(-34, -6), (4, -6), (4, 6), (-34, 6)])), "#2a2226", sw=3.5)
    s.flat("M%g %g a7 7 0 1 0 0.1 0" % local(grip, a, [(-40, -7)])[0], "#2a2226", 3)


def leafy_staff(s, lo, top, col="#5b4636", leaf="#5d7a2e"):
    E.staff(s, lo, top, col=col, knot=True)
    for i, (dx, dy, a) in enumerate(((-30, -30, -2.4), (24, -40, -0.8), (-20, 10, 2.6), (30, 0, 0.4), (0, -70, -1.6))):
        c = add(top, dx, dy)
        s.shape(P(local(c, a, [(0, 0), (22, -12), (42, 0), (22, 12)])), leaf, sw=3.5)


# ------------------------------------------------------------------ the classes (drafts: edit freely)
# Poses lean on manga staging: a clear line of action, weight thrown onto one
# leg, a foreshortened hand toward the viewer (hr), cloth and hair that trail
# the motion, and effect shapes (slash arcs, speed lines, bursts, circles).

def make(name):
    fn, race, sex, look = CLASSES[name]
    o = R.options(race, sex, look)
    fr = o.get("frame", (1, 1, 1))
    F = R.Frame(fr[0] * o.get("build_sx", 1.0), fr[1] * o.get("height", 1.0), fr[2] * o.get("build_limb", 1.0))
    s = E.Svg()
    s.group("translate(100 130)")
    fn(s, o, F)
    s.end()
    return s


def H(o, k=1.0):
    return o.get("hand", R.HAND_SIZE) * k


def paladin(s, o, F):
    """Shield-first charge (the Etrian Protector): big kite shield driven
    forward, sword cocked back over the head, cape whipping behind. Full plate
    over a padded arming coat."""
    J = rig(o, F, head=(326, 180), sh_l=(252, 290), sh_r=(372, 298), el_l=(204, 222), wr_l=(250, 150), el_r=(426, 366), wr_r=(476, 340),
            hip_l=(262, 474), hip_r=(340, 470), kn_l=(194, 604), an_l=(116, 722), kn_r=(420, 590), an_r=(456, 722), ha_l=-2.6, ha_r=0.0)
    o["tilt"] = -6
    cape(s, J, "#b3262d", flow=-1, length=700, inner=GOLD)
    sword(s, J["wr_l"], add(J["wr_l"], -230, -40), w=15)
    back_hair_and_tail(s, J, o, F)
    speed_lines(s, (-80, 420, 120, 700), math.pi, 9, 301)
    legs(s, J, o, F, pants="#3a3448", boots=STEEL, greaves=STEEL)
    top(s, J, o, "#d8c9a0", below=40, seed=303, vneck=False, ragged=False, tex=lambda b: tex_quilt(b, 22, "#8a7a5a"))
    mail_skirt(s, J, IRON, 90)
    tassets(s, J, STEEL, 92)
    chestplate(s, J, o, STEEL, emblem=GOLD, low=0.7)
    belt(s, J, "#3a2a22", GOLD)
    gorget(s, J, STEEL)
    arm_side(s, J, o, F, "l", "grip", col=STEEL)
    plate_arm(s, J, "l", STEEL)
    plate_pauldron(s, J, "l", STEEL, 44, 3, trim=GOLD)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    plate_pauldron(s, J, "r", STEEL, 44, 3, trim=GOLD)
    arm_side(s, J, o, F, "r", "fist", col=STEEL)
    plate_arm(s, J, "r", STEEL)
    kite_shield(s, add(J["wr_r"], 34, 20), 96, 230, ang=-0.12)


def samurai(s, o, F):
    """Bleach-style follow-through: one cut already made, deep lunge, blade
    out at full extension, scabbard pulled back, haori flaring. Lacquered,
    laced lamellar over the gi; big sode on the shoulders."""
    J = rig(o, F, head=(334, 228), sh_l=(254, 326), sh_r=(378, 318), el_l=(220, 414), wr_l=(286, 474), el_r=(462, 300), wr_r=(548, 278),
            hip_l=(282, 504), hip_r=(358, 498), kn_l=(196, 626), an_l=(96, 722), kn_r=(448, 598), an_r=(494, 722), ha_l=2.7, ha_r=-0.55)
    o["tilt"] = 10
    slash_arc(s, (360, 360), 330, 3.35, 5.75, 46)
    cape(s, J, "#2a2a3a", flow=-1, length=650, inner="#b3262d")   # haori trailing the cut
    back_hair_and_tail(s, J, o, F)
    s.shape(capsule(add(J["wr_l"], -6, 8), (70, 556), 12, 10), "#1e1a24")   # saya pulled back
    legs(s, J, o, F, pants="#2e3a5a", flare=2.0, cut=0.97)
    top(s, J, o, "#e8e0cc", below=20, seed=311, vneck=True, ragged=False, trim="#1e1a24")
    chestplate(s, J, o, "#6a2226", low=0.66)
    t = torso_pts(J, o["sex"])
    s.parts.append('<g clip-path="url(#%s)">%s</g>' % (s._id(), ""))
    lam = [add(lerp(J["sh_l"], J["hip_l"], 0.18), 8, 0), add(lerp(J["sh_r"], J["hip_r"], 0.18), -8, 0), add(lerp(J["sh_r"], J["hip_r"], 0.66), -6, 0), add(lerp(J["sh_l"], J["hip_l"], 0.66), 6, 0)]
    s.shape(P(lam), "#6a2226", lines=tex_lacing(bbox(lam), 15, "#3a1214", GOLD))
    kusazuri = [add(J["hip_l"], -24, -10), add(J["hip_r"], 24, -10), add(J["hip_r"], 34, 70), add(J["hip_l"], -34, 70)]
    s.shape(P(kusazuri), "#6a2226", lines=tex_lacing(bbox(kusazuri), 15, "#3a1214", GOLD))
    sash(s, J, "#b3262d", tails=False, dy=-14)
    sode(s, J, "l", "#6a2226", GOLD)
    sleeve(s, J, "l", 20, "#1e1a24", to=0.75, cuff=GOLD)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    headband(s, J, o, "#b3262d")
    arm_side(s, J, o, F, "l", "grip")
    katana(s, J["wr_r"], (690, 40))
    sode(s, J, "r", "#6a2226", GOLD)
    sleeve(s, J, "r", 20, "#1e1a24", to=0.5, cuff=GOLD)
    arm_side(s, J, o, F, "r", "grip")


def berserker(s, o, F):
    """Gachiakuta-style wind-up: arched back, axe hauled overhead for the
    slam, roaring. Scavenged gear (Goblin Slayer): a torn mail scrap, one
    spiked pauldron on straps, a harness, bandages, a fur over one shoulder."""
    J = rig(o, F, head=(296, 214), sh_l=(226, 298), sh_r=(368, 290), el_l=(164, 220), wr_l=(222, 132), el_r=(436, 214), wr_r=(338, 112),
            hip_l=(268, 486), hip_r=(346, 480), kn_l=(176, 606), an_l=(116, 722), kn_r=(432, 596), an_r=(488, 722), ha_l=-0.9, ha_r=-2.6)
    o["tilt"] = -6
    o["mouth"] = "grin"
    d = (J["wr_r"][0] - J["wr_l"][0], J["wr_r"][1] - J["wr_l"][1])
    a_ = (J["wr_l"][0] - d[0] * 1.0, J["wr_l"][1] - d[1] * 1.0)
    b_ = (J["wr_r"][0] + d[0] * 1.7, J["wr_r"][1] + d[1] * 1.7)
    radial_lines(s, b_, 90, 200, 16, 321)
    great_axe(s, a_, b_)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#4a3a30", wraps=True, cut=0.62, greaves={"l": IRON})
    s.shape(P(torso_pts(J, o["sex"])), o["skin"], lines=scratches(bbox(torso_pts(J, o["sex"])), 8, 323, darker(o["skin"], 0.55)))
    scrap = [lerp(J["sh_l"], J["hip_l"], 0.45), lerp(J["sh_r"], J["hip_r"], 0.55), add(J["hip_r"], 6, -6)] + hem(J["hip_r"][0] + 6, J["hip_l"][0] - 10, J["hip_l"][1] + 6, 30, 325, 6)
    s.shape(P(scrap), IRON, lines=tex_rings(bbox(scrap), 11, darker(IRON, 0.5)))
    for i in range(3):   # war paint
        a = lerp(J["sh_l"], J["hip_r"], 0.12 + i * 0.08)
        s.line("M%g %g l64 -16" % a, 9, "#b3262d")
    strap(s, add(J["sh_l"], 20, 6), add(J["hip_r"], -4, -20), "#2a2226", 10, IRON)
    strap(s, add(J["sh_r"], -20, 6), add(J["hip_l"], 4, -20), "#2a2226", 10)
    kilt(s, J, "#5a4636", 120, studs=True)
    belt(s, J, "#2a2226", "#d8d2c4")
    pouch(s, add(J["hip_l"], 4, -2), "#5b4030")
    fur_mantle(s, J, "#6a5a4a")
    plate_pauldron(s, J, "l", IRON, 42, 2, spikes=3)
    strap(s, add(J["sh_l"], -30, 30), add(J["sh_l"], 40, 40), "#2a2226", 7, "#d8d2c4")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "l", "grip")
    arm_side(s, J, o, F, "r", "grip")
    bracer(s, J, "l", "#3a2a22")
    bracer(s, J, "r", "#3a2a22")
    R.wraps_on(s, lerp(J["sh_r"], J["el_r"], 0.3), lerp(J["sh_r"], J["el_r"], 0.8), 14, 3)


def monk(s, o, F):
    """My Hero Academia-style straight punch at the viewer: the fist is drawn
    huge (foreshortened), the other fist chambered, impact burst and speed
    lines behind. Sleeveless gi, leather forearm guards, knee pads."""
    J = rig(o, F, head=(312, 178), sh_l=(246, 284), sh_r=(366, 290), el_l=(192, 382), wr_l=(256, 428), el_r=(414, 316), wr_r=(446, 312),
            hip_l=(268, 472), hip_r=(342, 466), kn_l=(198, 602), an_l=(134, 722), kn_r=(402, 594), an_r=(450, 722), ha_l=2.9, ha_r=-0.3)
    o["tilt"] = -8
    o["mouth"] = "grin"
    fist = add(J["wr_r"], 34, -6)
    burst(s, fist, 70, 160, 14, "#f2e26a", 331)
    radial_lines(s, fist, 120, 330, 28, 333)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#e8dfc9", flare=1.35, cut=0.72, wraps=True)
    for side in ("l", "r"):   # knee pads
        kn = J["kn_" + side]
        s.shape(P([add(kn, -20, -20), add(kn, 18, -24), add(kn, 24, 14), add(kn, -18, 18)]), "#6b4a33", sw=4)
    top(s, J, o, "#d86a2a", below=40, seed=335, vneck=True, ragged=True, trim=GOLD)
    sash(s, J, "#2a2226")
    beads(s, J)
    arm_side(s, J, o, F, "l", "fist")
    bracer(s, J, "l", "#6b4a33", studs=False)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "fist", hr=H(o, 2.0))
    R.wraps_on(s, lerp(J["el_r"], J["wr_r"], 0.0), J["wr_r"], 16, 2)


def shinobi(s, o, F):
    """The ninja run: body pitched forward, arms trailing straight back, one
    leg kicked up behind, scarf streaming. Light gear: a padded vest with
    scroll pouches, a plated forehead guard, a thigh holster, shin guards."""
    J = rig(o, F, head=(478, 270), sh_l=(352, 350), sh_r=(420, 332), el_l=(270, 400), wr_l=(176, 420), el_r=(330, 350), wr_r=(236, 372),
            hip_l=(264, 504), hip_r=(324, 494), kn_l=(204, 604), an_l=(100, 566), kn_r=(436, 566), an_r=(452, 722), fa_l=0.9, fd_l=-1, ha_l=3.3, ha_r=3.15)
    o["tilt"] = 18
    speed_lines(s, (-90, 220, 260, 680), math.pi, 18, 341)
    scarf(s, J, "#b3262d", flow=-1)
    back_hair_and_tail(s, J, o, F)
    arm_side(s, J, o, F, "l", "fist")
    sleeve(s, J, "l", 19, "#2a2a36", to=0.0)
    bracer(s, J, "l", "#5a5a66", studs=False)
    legs(s, J, o, F, pants="#22222c", boots="#3a3a46", boot_h=0.42, cut=0.9, greaves="#5a5a66")
    top(s, J, o, "#2a2a36", below=10, seed=343, vneck=False)
    vest = [add(J["sh_l"], 6, 6), add(J["sh_r"], -4, 4), add(lerp(J["sh_r"], J["hip_r"], 0.7), -4, 0), add(lerp(J["sh_l"], J["hip_l"], 0.7), 4, 0)]
    s.shape(P(vest), "#4a5a4a", lines=tex_quilt(bbox(vest), 18, "#2e3a2e"))
    for t in (0.35, 0.6):
        pouch(s, add(lerp(J["sh_l"], J["hip_l"], t), 30, 0), "#3e4a3e", 22, 24)
    sash(s, J, "#b3262d", tails=True)
    th = lerp(J["hip_r"], J["kn_r"], 0.45)
    s.shape(P([add(th, -18, -14), add(th, 18, -14), add(th, 16, 22), add(th, -16, 22)]), "#3a3a46", sw=4)   # holster
    dagger(s, add(th, 0, -6), add(th, 0, -60))
    neck_and_head(s, J, o, F)
    head(s, J, o)
    mask(s, J, o, "#2a2a36")
    x, y = J["head"]
    k = o.get("head_k", 1.15)
    s.group("rotate(%g %g %g)" % (o["tilt"], x, y))
    s.shape(limb_path([(x - 52 * k, y - 40 * k), (x, y - 50 * k), (x + 52 * k, y - 42 * k)], [9 * k, 9 * k, 9 * k], cap=False), "#2a2a36")
    s.shape(P([(x - 26 * k, y - 60 * k), (x + 26 * k, y - 62 * k), (x + 26 * k, y - 36 * k), (x - 26 * k, y - 34 * k)]), STEEL, sw=4)
    s.line("M%g %g l10 -8 l10 8 M%g %g l6 0" % (x - 10 * k, y - 44 * k, x - 4 * k, y - 50 * k), 3)
    s.end()
    arm_side(s, J, o, F, "r", "fist")
    sleeve(s, J, "r", 19, "#2a2a36", to=0.0)
    bracer(s, J, "r", "#5a5a66", studs=False)


def myrmidon(s, o, F):
    """Sellsword at rest, Bleach-cool: greatsword planted point-down, both
    hands on the guard, head tipped to look down at you. Full kit layered the
    Dungeon Meshi way: quilted gambeson, mail, a steel breastplate on straps,
    pouches, a bedroll and a spear on the back, mismatched pauldrons and the
    one iron gauntlet."""
    J = rig(o, F, head=(300, 180), sh_l=(230, 284), sh_r=(372, 288), el_l=(206, 370), wr_l=(282, 394), el_r=(398, 366), wr_r=(318, 384),
            hip_l=(262, 472), hip_r=(340, 468), kn_l=(212, 602), an_l=(176, 722), kn_r=(384, 600), an_r=(418, 722), ha_l=1.4, ha_r=1.75)
    o["tilt"] = 7
    spear(s, (120, 700), (500, 20))
    bedroll(s, add(J["sh_l"], -30, -40), add(J["sh_r"], 30, -46))
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#4a3e36", boots="#3a2a22", boot_h=0.55, greaves={"l": IRON})
    top(s, J, o, "#b8a47a", below=50, seed=351, vneck=False, ragged=False, tex=lambda b: tex_quilt(b, 22, "#7a6a4a"))
    mail_skirt(s, J, IRON, 100)
    chestplate(s, J, o, STEEL, low=0.6)
    strap(s, add(J["sh_l"], 20, 10), add(lerp(J["sh_l"], J["hip_l"], 0.55), 14, 0), "#3a2a22", 8, IRON)
    strap(s, add(J["sh_r"], -20, 10), add(lerp(J["sh_r"], J["hip_r"], 0.55), -14, 0), "#3a2a22", 8, IRON)
    tassets(s, J, IRON, 80, 40, 2)
    belt(s, J, "#2a2226", IRON)
    for dx in (-40, 46):
        pouch(s, add(mid(J["hip_l"], J["hip_r"]), dx, 0), "#6b4a33")
    gorget(s, J, IRON)
    sword(s, (300, 372), (300, 772), w=22, blade=STEEL, guard=IRON)
    plate_pauldron(s, J, "l", IRON, 46, 3, spikes=2)
    s.shape(P([add(J["sh_r"], -20, -18), add(J["sh_r"], 30, -20), add(J["sh_r"], 40, 30), add(J["sh_r"], -10, 34)]), "#6b4a33", sw=4.5)   # leather spaulder
    neck_and_head(s, J, o, F)
    head(s, J, o)
    sleeve(s, J, "r", 21, "#b8a47a", to=0.55)
    arm_side(s, J, o, F, "r", "grip")
    bracer(s, J, "r", "#6b4a33", studs=False)
    arm_side(s, J, o, F, "l", "fist", col=IRON, hr=H(o, 1.25))
    plate_arm(s, J, "l", IRON, w=24)


def druid(s, o, F):
    """Log Horizon-style caster: staff driven out on a diagonal, the other
    hand thrown high calling a whirl of leaves. Leaf tunic, laced bark bodice
    and a bark pauldron, a leaf cape caught in the wind."""
    J = rig(o, F, head=(292, 178), sh_l=(236, 284), sh_r=(356, 290), el_l=(176, 214), wr_l=(150, 126), el_r=(420, 342), wr_r=(476, 302),
            hip_l=(262, 472), hip_r=(334, 466), kn_l=(240, 602), an_l=(226, 722), kn_r=(386, 590), an_r=(424, 722), ha_l=-1.7, ha_r=-0.9)
    o["tilt"] = -6
    cape(s, J, "#4d5a3a", flow=1, length=700)
    back_hair_and_tail(s, J, o, F)
    leafy_staff(s, (340, 664), (566, 86))
    legs(s, J, o, F, wraps=True)
    for side in ("l", "r"):   # vine wraps
        R.wraps_on(s, lerp(J["kn_" + side], J["an_" + side], 0.1), lerp(J["kn_" + side], J["an_" + side], 0.6), 14, 3)
    top(s, J, o, "#5d7a2e", below=110, seed=361, vneck=True, ragged=True, trim=GOLD)
    bod = [lerp(J["sh_l"], J["hip_l"], 0.4), lerp(J["sh_r"], J["hip_r"], 0.4), add(J["hip_r"], 0, -6), add(J["hip_l"], 0, -6)]
    s.shape(P(bod), "#6b4a33", lines=scratches(bbox(bod), 10, 363, "#3a2a1a", 2, 18))
    for t in (0.2, 0.45, 0.7):
        s.line(seg(lerp(bod[0], bod[3], t), lerp(bod[1], bod[2], t)), 2.6, "#e8dfc9")
    belt(s, J, "#5b4636", "#7fe0c8")
    pouch(s, add(J["hip_r"], 6, -2), "#5b4636", 22, 26)
    for i in range(7):   # leaf mantle
        c = lerp(add(J["sh_l"], -14, 2), add(J["sh_r"], 14, 2), i / 6)
        s.shape(P(local(c, 1.57 + (i - 3) * 0.22, [(0, 0), (24, -12), (50, 0), (24, 12)])), "#7a9a3e", sw=3.5)
    plate_pauldron(s, J, "r", "#6b4a33", 34, 2)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip")
    bracer(s, J, "r", "#5b4636", studs=False)
    wl = J["wr_l"]
    for i in range(9):   # leaf whirl
        a = i * 0.8
        r = 40 + i * 14
        c = (wl[0] + math.cos(a) * r, wl[1] - 60 + math.sin(a) * r * 0.6)
        s.shape(P(local(c, a + 1.2, [(0, 0), (14, -8), (28, 0), (14, 8)])), "#94b83a", sw=3)
    s.parts.append('<path d="M%g %g q60 -60 120 0 t-40 80" fill="none" stroke="#94b83a" stroke-width="4" opacity="0.7"/>' % (wl[0] - 60, wl[1] - 40))
    s.glow(wl[0], wl[1] - 70, 18, "#94b83a")
    arm_side(s, J, o, F, "l", "claw")


def cleric(s, o, F):
    """Holding the relic high in a burst of light, mace low and ready, a step
    forward. Practical temple kit: quilted sleeves, a mail hauberk to the
    knees, a sun surcoat, gilded pauldrons, a prayer book chained to the belt."""
    J = rig(o, F, head=(306, 182), sh_l=(236, 284), sh_r=(368, 290), el_l=(186, 200), wr_l=(220, 118), el_r=(430, 380), wr_r=(452, 456),
            hip_l=(266, 472), hip_r=(340, 468), kn_l=(214, 602), an_l=(184, 722), kn_r=(386, 598), an_r=(422, 722), ha_l=-1.6, ha_r=-0.5)
    o["tilt"] = -10
    relic = add(J["wr_l"], 4, -70)
    radial_lines(s, relic, 50, 220, 22, 371, "#c9a227", 3)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#4a4450", boots="#5b4030", boot_h=0.5)
    top(s, J, o, IRON, below=110, seed=373, vneck=False, ragged=True, tex=lambda b: tex_rings(b, 11, darker(IRON, 0.5)))
    tabard(s, J, "#f4efdc", 200, emblem=GOLD, w=0.66)
    belt(s, J, "#3a2a22", GOLD)
    book = add(J["hip_l"], -10, 30)
    s.line("M%g %g q-6 20 0 34" % add(J["hip_l"], -6, -6), 3, IRON)
    tome(s, add(book, 0, 30), 0.2, "#6a2226", "#e8dfc9", GOLD)
    pouch(s, add(J["hip_r"], 4, -2), "#6b4a33")
    gorget(s, J, IRON)
    plate_pauldron(s, J, "l", GOLD, 34, 2)
    plate_pauldron(s, J, "r", GOLD, 34, 2)
    mace(s, J["wr_r"], add(J["wr_r"], 150, -60))
    sleeve(s, J, "r", 21, "#d8c9a0", to=0.5, cuff=IRON)
    arm_side(s, J, o, F, "r", "grip")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    sleeve(s, J, "l", 21, "#d8c9a0", to=0.5, cuff=IRON)
    arm_side(s, J, o, F, "l", "grip")
    burst(s, relic, 30, 64, 10, "#f2e26a", 375)
    sun(s, relic, 22, GOLD)


def kannagi(s, o, F):
    """Kagura dance mid-turn: gohei swept overhead, one leg lifted behind,
    sleeves flying, talismans peeling off the other hand in a spiral. A small
    lacquered chest guard over the white haori."""
    J = rig(o, F, head=(300, 182), sh_l=(240, 286), sh_r=(360, 292), el_l=(170, 302), wr_l=(100, 270), el_r=(422, 212), wr_r=(396, 132),
            hip_l=(264, 472), hip_r=(336, 468), kn_l=(252, 602), an_l=(244, 722), kn_r=(384, 562), an_r=(474, 604), fa_r=-0.4, fd_r=1, ha_l=3.0, ha_r=-1.9)
    o["tilt"] = 10
    back_hair_and_tail(s, J, o, F)
    gohei(s, (352, 330), (444, -30))
    legs(s, J, o, F, pants="#b3262d", flare=1.9, cut=0.96)
    top(s, J, o, "#f4efdc", below=10, seed=381, vneck=True, ragged=False, trim="#b3262d")
    mg = [add(J["sh_l"], 26, 30), add(J["sh_r"], -26, 30), add(lerp(J["sh_r"], J["hip_r"], 0.45), -18, 0), add(lerp(J["sh_l"], J["hip_l"], 0.45), 18, 0)]
    s.shape(P(mg), "#1e1a24", sw=4)
    s.line(seg(add(mg[0], 8, 10), add(mg[1], -8, 10)), 2.4, GOLD)
    sash(s, J, "#b3262d", tails=False)
    s.line("M%g %g q-20 40 -10 90" % add(J["hip_l"], 0, -6), 5, "#e8dfc9")   # cord
    s.parts.append('<circle cx="%g" cy="%g" r="9" fill="%s" stroke="%s" stroke-width="2.5"/>' % (add(J["hip_l"], -10, 86) + (GOLD, INK)))
    wide_sleeve(s, J, "r", "#f4efdc", 140, trim="#b3262d")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip")
    wide_sleeve(s, J, "l", "#f4efdc", 130, trim="#b3262d")
    arm_side(s, J, o, F, "l", "claw")
    wl = J["wr_l"]
    for i in range(6):
        a = math.pi * 0.85 + i * 0.42
        r = 70 + i * 26
        c = (wl[0] + 30 + math.cos(a) * r, wl[1] + math.sin(a) * r * 0.8)
        s.glow(c[0], c[1], 5, "#7fe0c8")
        talisman(s, c, a - 1.2)


def elementalist(s, o, F):
    """Casting straight at the viewer: one hand thrust out huge through a
    rune circle, the other flung back with fire. Over-long patched coat,
    goggles, a satchel of notes, the elements in orbit."""
    J = rig(o, F, head=(294, 178), sh_l=(236, 284), sh_r=(362, 288), el_l=(164, 324), wr_l=(104, 282), el_r=(404, 310), wr_r=(438, 300),
            hip_l=(264, 462), hip_r=(338, 458), kn_l=(232, 598), an_l=(210, 722), kn_r=(360, 598), an_r=(356, 722), ha_l=-2.2, ha_r=-0.2)
    o["tilt"] = -8
    o["mouth"] = "grin"
    o["goggles"] = True
    back_hair_and_tail(s, J, o, F)
    if o.get("float"):
        sm = F.pts([(248, 440), (360, 436), (380, 520), (350, 600), (300, 640), (330, 700), (270, 730), (300, 690), (250, 640), (236, 560), (226, 500)])
        s.shape(P(sm), o["smoke"])
    else:
        legs(s, J, o, F, pants="#4a3e36", boots="#5b4030")
    s.shape(P(torso_pts(J, o["sex"])), "#e8dfc9")
    robe(s, J, "#2f6b74", hem_y=660, flare=90, split=True, seed=391, trim=GOLD, collar="#2f6b74")
    for p, c in ((lerp(J["sh_l"], J["hip_l"], 0.6), "#b3262d"), (add(lerp(J["sh_r"], J["hip_r"], 0.8), 30, 60), GOLD)):   # patches
        s.flat(P([add(p, -14, -12), add(p, 14, -14), add(p, 16, 12), add(p, -12, 14)]), c, 3)
        s.line("M%g %g l8 8 M%g %g l8 -8" % (add(p, -10, -6) + add(p, 2, 6)), 2)
    strap(s, add(J["sh_r"], -14, 0), add(J["hip_l"], -20, 20), "#5b4030", 9, BRASS)
    pouch(s, add(J["hip_l"], -30, 20), "#5b4030", 44, 40)
    sleeve(s, J, "l", 20, "#2f6b74", to=0.5, cuff=GOLD)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "l", "claw")
    wl = J["wr_l"]
    s.glow(wl[0] - 40, wl[1] - 60, 22, "#ff7a2a")
    s.flat(P([add(wl, -60, -60), add(wl, -40, -120), add(wl, -30, -80), add(wl, -10, -130), add(wl, -4, -70)]), "#ffb03a", 3)
    sleeve(s, J, "r", 20, "#2f6b74", to=0.5, cuff=GOLD)
    magic_circle(s, add(J["wr_r"], 44, -4), 92, 118, "#7fe0c8", 0.1)
    arm_side(s, J, o, F, "r", "claw", hr=H(o, 1.8))
    s.flat(P([(560, 120), (576, 170), (560, 220), (544, 170)]), "#b8f0ff", 3)   # ice
    s.line("M590 260 l-24 36 l20 4 l-26 40", 6, "#f2e26a")                      # lightning
    s.flat(P([(40, 40), (74, 20), (96, 52), (64, 74)]), "#8a6a4a", 3)            # stone


def beastmaster(s, o, F):
    """Javelin throw: weight thrown forward, spear cocked back over the
    shoulder, the free hand sighting the prey. Hide and bone: a bone-strip
    chest piece, a skull on one shoulder, a pelt cape, charms."""
    J = rig(o, F, head=(320, 210), sh_l=(250, 302), sh_r=(374, 298), el_l=(172, 262), wr_l=(146, 180), el_r=(452, 300), wr_r=(524, 288),
            hip_l=(272, 492), hip_r=(346, 488), kn_l=(184, 612), an_l=(124, 722), kn_r=(432, 598), an_r=(472, 722), ha_l=-0.15, ha_r=-0.1)
    o["tilt"] = 6
    cape(s, J, "#6a5a4a", flow=-1, length=680)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#5e4636", wraps=True, cut=0.55)
    top(s, J, o, "#6b4a33", below=20, seed=401, vneck=True, ragged=True)
    for i in range(7):   # bone strips
        t = 0.2 + i * 0.1
        a = lerp(lerp(J["sh_l"], J["hip_l"], 0.25), lerp(J["sh_r"], J["hip_r"], 0.25), t)
        b = lerp(lerp(J["sh_l"], J["hip_l"], 0.62), lerp(J["sh_r"], J["hip_r"], 0.62), t)
        s.shape(capsule(a, b, 6, 6), "#ece3c8", sw=3)
    kilt(s, J, "#5a4636", 100)
    belt(s, J, "#2a2226", "#e8dfc9")
    pouch(s, add(J["hip_r"], 6, -2), "#5a4636")
    for i in range(5):
        p = lerp(add(J["sh_l"], 30, 34), add(J["sh_r"], -30, 34), i / 4)
        p = add(p, 0, math.sin(i / 4 * math.pi) * 30)
        s.flat(P([add(p, -5, 0), add(p, 0, 18), add(p, 5, 0)]), "#ece3c8", 2.5)
    fur_mantle(s, J, "#8a7a6a", 403)
    E.skull(s, add(J["sh_r"], 16, -10), 24)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    spear(s, (-60, 214), (600, 104))
    arm_side(s, J, o, F, "l", "grip")
    bracer(s, J, "l", "#3a2a22")
    arm_side(s, J, o, F, "r", "claw", hr=H(o, 1.15))
    bracer(s, J, "r", "#3a2a22")


def necromancer(s, o, F):
    """Aizen-calm: weight on one hip, one hand resting on the belt, the other
    lifted palm-up with a green flame; the tome floats open beside him on a
    chain and the coat lifts in a wind only he feels. Dark long coat with
    silver trim, one ornate pauldron with bone spikes."""
    J = rig(o, F, head=(300, 176), sh_l=(236, 284), sh_r=(366, 288), el_l=(210, 384), wr_l=(266, 430), el_r=(444, 282), wr_r=(472, 204),
            hip_l=(268, 470), hip_r=(340, 464), kn_l=(252, 602), an_l=(236, 722), kn_r=(356, 600), an_r=(398, 722), ha_l=0.3, ha_r=-1.5)
    o["tilt"] = 8
    for c, r in (((100, 120), 18), ((560, 420), 16)):
        s.parts.append('<path d="M%g %g q30 40 -10 90 t20 80" fill="none" stroke="#94b83a" stroke-width="6" opacity="0.4"/>' % c)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#1e1a24", boots="#2a2226", boot_h=0.6)
    s.shape(P(torso_pts(J, o["sex"])), "#3a2a3a")
    robe(s, J, "#1e1a24", hem_y=730, flare=130, split=True, seed=411, trim="#c8c8d4", collar="#1e1a24")
    belt(s, J, "#2a2226", "#94b83a")
    tb = (110, 340)
    s.line("M%g %g Q%g %g %g %g" % (add(J["hip_l"], -10, -6) + (160, 520) + tb), 4, "#8a8c94")
    s.parts.append('<path d="M%g %g Q%g %g %g %g" fill="none" stroke="%s" stroke-width="2" stroke-dasharray="6 4"/>' % (add(J["hip_l"], -10, -6) + (160, 520) + tb + (INK,)))
    s.glow(tb[0], tb[1] - 10, 30, "#94b83a")
    tome(s, tb, -0.25)
    plate_pauldron(s, J, "l", "#3a3440", 38, 3, spikes=3, trim="#c8c8d4")
    sleeve(s, J, "l", 20, "#1e1a24", to=0.6, cuff="#c8c8d4")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "l", "fist", col="#2a2226")
    sleeve(s, J, "r", 20, "#1e1a24", to=0.6, cuff="#c8c8d4")
    arm_side(s, J, o, F, "r", "claw")
    w = J["wr_r"]
    fl = [add(w, 0, -40), add(w, -24, -96), add(w, 6, -160), add(w, 14, -116), add(w, 40, -184), add(w, 44, -96), add(w, 26, -40)]
    s.flat(P(fl), "#4a8a3a", 4)
    s.flat(P([add(w, 6, -46), add(w, 4, -96), add(w, 20, -128), add(w, 26, -86), add(w, 22, -46)]), "#b8f05a", 3)
    for c in ((100, 120), (560, 420)):
        E.skull(s, c, 20)


CLASSES = {   # name: (pose + outfit, race, sex, look) - the race/sex is only for this sketch
    "paladin": (paladin, "hume", "f", {"hair_style": "ponytail", "hair": "#c98a3e"}),
    "samurai": (samurai, "hume", "m", {"hair_style": "topknot", "hair": "#1e1a18", "skin": "#e8c09a"}),
    "berserker": (berserker, "lycan", "m", {"build": "athletic"}),
    "monk": (monk, "felis", "f", {"hair_style": "bob", "hair": "#2a2226"}),
    "shinobi": (shinobi, "elvarian", "m", {"hair_style": "spiky", "hair": "#e8e8f0", "skin": "#d8b896"}),
    "myrmidon": (myrmidon, "drakoan", "m", {"hair_style": "spiky", "skin": "#3a6a4a"}),
    "druid": (druid, "elvarian", "f", {"hair_style": "braid", "hair": "#c94a2a"}),
    "cleric": (cleric, "durgar", "f", {"hair_style": "side_braids", "hair": "#c9b28a"}),
    "kannagi": (kannagi, "kitsune", "f", {"hair_style": "long", "hair": "#f0ecdc"}),
    "elementalist": (elementalist, "djinn", "f", {"hair_style": "long", "skin": "#8a5ac4"}),
    "beastmaster": (beastmaster, "ursari", "f", {"skin": "#b08a5a"}),
    "necromancer": (necromancer, "dhampyr", "m", {"hair_style": "slick"}),
}


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "art_source/classes/sketches"
    os.makedirs(out, exist_ok=True)
    if "--sheet" in sys.argv:
        names = ["class_" + n for n in CLASSES]
        R.grid(out, names, [n.capitalize() for n in CLASSES], 6, "class_sheet.png", h=600)
        sys.exit(0)
    for n in CLASSES:
        with open(os.path.join(out, "class_%s.svg" % n), "w") as f:
            f.write(make(n).svg())
    print("svgs written to", out)
