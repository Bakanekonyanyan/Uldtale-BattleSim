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

GROUND = E.GROUND
E.W, E.H = 760, 920      # drawing is shifted (80, 110) for weapons and capes


def J_of(pose, F):
    return {k: (F.p(v) if isinstance(v, tuple) and len(v) == 2 and isinstance(v[0], (int, float)) else v) for k, v in pose.items()}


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
    if boot:
        g = 0.36 * L
        bp = [(-0.32 * L, g), (-0.38 * L, 0.12 * L), (-0.24 * L, -0.12 * L), (0.14 * L, -0.12 * L), (0.42 * L, 0.06 * L), (0.82 * L, 0.12 * L), (1.0 * L, 0.24 * L), (0.94 * L, g)]
        s.shape(P([(an[0] + x * d, an[1] + y) for x, y in bp]), boot)
        s.line("M%g %g L%g %g" % (an[0] - 0.34 * L * d, an[1] + 0.3 * L, an[0] + 0.96 * L * d, an[1] + 0.3 * L), 3, darker(boot, 0.5))
    else:
        R.foot_hero(s, an, L, col, d, claws=claws)
    s.end()


def legs(s, J, o, F, pants=None, boots=None, boot_h=0.5, flare=1.0, cut=0.86, wraps=False):
    lw = 30 * F.sx * F.limb * o.get("build_limb", 1.0)
    L = 128 * F.sx
    col = o.get("limb_col", o["skin"])
    for side in ("l", "r"):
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
    s.shape(P([(hc[0] - nw * 0.8, hc[1] + 30), (hc[0] + nw * 0.8, hc[1] + 30), (nb[0] + nw * 1.2, nb[1] + 10), (nb[0] - nw * 1.3, nb[1] + 10)]), o.get("fur", o["skin"]))


def head(s, J, o):
    R.hero_head(s, J["head"], o.get("head_k", 1.15), o)


def back_hair_and_tail(s, J, o, F):
    if o.get("hair_back"):
        R.hair_back(s, J["head"], o.get("head_k", 1.15), o)
    if o.get("tail"):
        R.tail(s, F, o["tail"], o.get("tail_col", o.get("fur", o["skin"])), o.get("tail_tip"))


# ------------------------------------------------------------------ clothing pieces

def top(s, J, o, col, below=0.0, seed=1, vneck=True, ragged=True, trim=None):
    """A shirt / tunic / gi over the torso; below > 0 extends it past the hips."""
    t = torso_pts(J, o["sex"])
    if below > 0:
        hl, hr = t[6], t[5]
        ext = hem(hr[0] + 12, hl[0] - 12, max(hl[1], hr[1]) + below * 0.7, below * 0.4, seed, 8) if ragged else \
            [(hr[0] + 12, hr[1] + below), (hl[0] - 12, hl[1] + below)]
        t = t[:5] + [add(hr, 12, 0)] + ext + [add(hl, -12, 0)] + t[7:]
    s.shape(P(t), col, lines=scratches(bbox(t), 18, seed, darker(col, 0.55), 2.2, 16))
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
        s.shape(P(local(grip, a, [(18, -7), (L * 0.5, -10), (L, -2), (L - 20, 6), (L * 0.5, 4), (18, 7)])), blade)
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

def make(name):
    fn, race, sex, look = CLASSES[name]
    o = R.options(race, sex, look)
    fr = o.get("frame", (1, 1, 1))
    F = R.Frame(fr[0] * o.get("build_sx", 1.0), fr[1] * o.get("height", 1.0), fr[2] * o.get("build_limb", 1.0))
    s = E.Svg()
    s.group("translate(80 110)")
    fn(s, o, F)
    s.end()
    return s


def paladin(s, o, F):
    """Guard stance: kite shield forward, sword raised over the head."""
    J = J_of(dict(head=(300, 170), sh_l=(240, 274), sh_r=(364, 280), el_l=(196, 356), wr_l=(240, 404), el_r=(446, 252), wr_r=(424, 168),
                  hip_l=(262, 462), hip_r=(338, 456), kn_l=(210, 592), an_l=(180, 726), kn_r=(374, 600), an_r=(396, 726), ha_r=-1.9, ha_l=0.3), F)
    o["tilt"] = -4
    cape(s, J, "#b3262d", flow=1, inner="#c9a227")
    back_hair_and_tail(s, J, o, F)
    sword(s, J["wr_r"], add(J["wr_r"], 90, -250))
    legs(s, J, o, F, pants="#3a3448", boots="#8f8b82", boot_h=0.62)
    s.shape(P(torso_pts(J, o["sex"])), "#3a3448")
    tabard(s, J, "#e8e0cc", 190, None)
    chestplate(s, J, o, "#b8bcc0", emblem="#c9a227")
    belt(s, J)
    pauldron(s, J, "l", "#b8bcc0", 36)
    pauldron(s, J, "r", "#b8bcc0", 36)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip", col="#b8bcc0")
    bracer(s, J, "r", "#8f8b82", studs=False)
    arm_side(s, J, o, F, "l", "fist", col="#b8bcc0")
    kite_shield(s, add(J["wr_l"], 10, 0), 78, 190, ang=0.08)


def samurai(s, o, F):
    """Iai stance: low and wide, hand on the hilt, ready to draw."""
    J = J_of(dict(head=(304, 196), sh_l=(236, 296), sh_r=(362, 292), el_l=(206, 392), wr_l=(262, 450), el_r=(300, 380), wr_r=(222, 424),
                  hip_l=(270, 480), hip_r=(350, 476), kn_l=(186, 584), an_l=(140, 726), kn_r=(430, 600), an_r=(462, 726), ha_r=2.9, ha_l=0.2), F)
    o["tilt"] = 8
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#2e3a5a", flare=1.9, cut=0.96)
    top(s, J, o, "#e8e0cc", below=20, seed=51, vneck=True, ragged=False, trim="#1e1a24")
    s.shape(P([add(J["sh_l"], -10, 0), add(J["sh_l"], 40, -10), add(J["hip_l"], 30, 0), add(J["hip_l"], -10, 0)]), "#2a2a3a")   # dark haori panel
    sash(s, J, "#b3262d", tails=False)
    katana(s, add(J["wr_r"], 8, 0), add(J["wr_r"], 300, 80), sheath=add(J["wr_r"], 290, 70))
    pauldron(s, J, "l", "#5a3a3a", 34, layers=3)
    sleeve(s, J, "l", 20, "#e8e0cc", to=0.3)
    sleeve(s, J, "r", 20, "#e8e0cc", to=0.3)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    headband(s, J, o, "#b3262d")
    arm_side(s, J, o, F, "l", "grip")
    arm_side(s, J, o, F, "r", "grip")


def berserker(s, o, F):
    """Great axe hoisted overhead in both hands, wide stance, roaring."""
    J = J_of(dict(head=(300, 196), sh_l=(228, 284), sh_r=(372, 284), el_l=(160, 210), wr_l=(222, 134), el_r=(440, 210), wr_r=(380, 130),
                  hip_l=(262, 470), hip_r=(340, 470), kn_l=(186, 600), an_l=(160, 726), kn_r=(420, 600), an_r=(440, 726), ha_l=-1.2, ha_r=-1.9), F)
    o["tilt"] = 0
    o["mouth"] = "grin"
    great_axe(s, add(J["wr_l"], -90, 10), add(J["wr_r"], 150, -26))
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#4a3a30", wraps=True, cut=0.6)
    s.shape(P(torso_pts(J, o["sex"])), o["skin"])
    for i in range(3):   # war paint
        a = lerp(J["sh_l"], J["hip_r"], 0.2 + i * 0.1)
        s.line("M%g %g l60 -14" % a, 9, "#b3262d")
    kilt(s, J, "#5a4636", 120, studs=True)
    belt(s, J, "#2a2226", "#d8d2c4")
    fur_mantle(s, J, "#6a5a4a")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "l", "grip")
    arm_side(s, J, o, F, "r", "grip")
    bracer(s, J, "l", "#3a2a22")
    bracer(s, J, "r", "#3a2a22")


def monk(s, o, F):
    """Crane stance: one knee up, an open palm thrust out, fist chambered."""
    J = J_of(dict(head=(304, 170), sh_l=(242, 274), sh_r=(364, 280), el_l=(170, 282), wr_l=(100, 262), el_r=(424, 372), wr_r=(368, 404),
                  hip_l=(272, 462), hip_r=(340, 456), kn_l=(206, 502), an_l=(240, 612), kn_r=(348, 600), an_r=(338, 726), fa_l=0.9, ha_l=3.3, ha_r=2.8), F)
    o["tilt"] = -6
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#e8dfc9", flare=1.3, cut=0.72, wraps=True)
    top(s, J, o, "#d86a2a", below=40, seed=61, vneck=True, ragged=True, trim="#c9a227")
    sash(s, J, "#2a2226")
    beads(s, J)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "fist")
    R.wraps_on(s, lerp(J["el_r"], J["wr_r"], 0.3), J["wr_r"], 12, 3)
    arm_side(s, J, o, F, "l", "claw")
    R.wraps_on(s, lerp(J["el_l"], J["wr_l"], 0.3), J["wr_l"], 12, 3)


def shinobi(s, o, F):
    """Low crouch, reverse-grip blade forward, scarf trailing."""
    J = J_of(dict(head=(340, 330), sh_l=(270, 420), sh_r=(392, 410), el_l=(206, 470), wr_l=(150, 420), el_r=(476, 452), wr_r=(530, 420),
                  hip_l=(296, 566), hip_r=(370, 560), kn_l=(238, 712), an_l=(130, 700), kn_r=(474, 586), an_r=(462, 726), fa_l=-1.3, fd_l=1, ha_r=-0.3, ha_l=3.6), F)
    o["tilt"] = 10
    scarf(s, J, "#b3262d", flow=-1)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#22222c", boots="#3a3a46", boot_h=0.4, cut=0.9)
    top(s, J, o, "#2a2a36", below=10, seed=71, vneck=False)
    s.shape(limb_path([add(J["sh_l"], 10, 10), add(J["hip_r"], 0, -30)], [8, 8], cap=False), "#4a4a5a")
    sash(s, J, "#b3262d", tails=True)
    sleeve(s, J, "l", 19, "#2a2a36", to=0.0)
    sleeve(s, J, "r", 19, "#2a2a36", to=0.0)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    mask(s, J, o, "#2a2a36")
    dagger(s, add(J["wr_r"], 0, 10), add(J["wr_r"], 10, 120))
    arm_side(s, J, o, F, "r", "grip")
    bracer(s, J, "r", "#4a4a5a", studs=False)
    dagger(s, J["wr_l"], add(J["wr_l"], -90, -40))
    arm_side(s, J, o, F, "l", "grip")
    bracer(s, J, "l", "#4a4a5a", studs=False)


def myrmidon(s, o, F):
    """Mercenary swagger: greatsword over the shoulder, a spear on the back,
    one huge iron gauntlet (the Iron Gauntlet guild)."""
    J = J_of(dict(head=(300, 166), sh_l=(232, 270), sh_r=(372, 276), el_l=(192, 372), wr_l=(204, 470), el_r=(446, 344), wr_r=(392, 280),
                  hip_l=(264, 460), hip_r=(338, 452), kn_l=(226, 596), an_l=(206, 726), kn_r=(352, 598), an_r=(344, 726), ha_l=1.55, ha_r=-2.2), F)
    o["tilt"] = 4
    spear(s, (150, 700), (470, 40))
    back_hair_and_tail(s, J, o, F)
    sword(s, J["wr_r"], (160, 60), w=20, blade="#b8bcc0", guard="#5a5a5a")
    legs(s, J, o, F, pants="#4a3e36", boots="#3a2a22", boot_h=0.55)
    top(s, J, o, "#6a4a33", below=34, seed=81, vneck=False, ragged=False)
    for t in (0.2, 0.4, 0.6, 0.8):
        for u in (0.25, 0.5, 0.75):
            p = lerp(lerp(J["sh_l"], J["sh_r"], u), lerp(J["hip_l"], J["hip_r"], u), t)
            s.parts.append('<circle cx="%g" cy="%g" r="3.5" fill="#c9c2b0" stroke="%s" stroke-width="1.5"/>' % (p[0], p[1], INK))
    s.shape(limb_path([add(J["sh_r"], -6, 6), add(J["hip_l"], 6, -10)], [9, 9], cap=False), "#2a2226")
    belt(s, J, "#2a2226", "#8f8b82")
    pauldron(s, J, "l", "#6a6a72", 40, spikes=2, layers=3)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip")
    arm_side(s, J, o, F, "l", "fist", col="#6a6a72", hr=82)
    bracer(s, J, "l", "#5a5a62", w=26)


def druid(s, o, F):
    """Calling the grove: leafy staff planted, one hand raised with a glow."""
    J = J_of(dict(head=(300, 168), sh_l=(240, 272), sh_r=(364, 278), el_l=(178, 300), wr_l=(162, 216), el_r=(424, 350), wr_r=(414, 296),
                  hip_l=(264, 460), hip_r=(338, 454), kn_l=(232, 596), an_l=(210, 726), kn_r=(360, 598), an_r=(356, 726), ha_l=-1.6, ha_r=-1.6), F)
    o["tilt"] = -4
    cape(s, J, "#4d5a3a", flow=-1)
    back_hair_and_tail(s, J, o, F)
    leafy_staff(s, (420, 770), (404, 70))
    legs(s, J, o, F, wraps=True)
    top(s, J, o, "#5d7a2e", below=110, seed=91, vneck=True, ragged=True, trim="#c9a227")
    belt(s, J, "#5b4636", "#7fe0c8")
    for i in range(6):   # leaf mantle
        c = lerp(add(J["sh_l"], -10, 4), add(J["sh_r"], 10, 4), i / 5)
        s.shape(P(local(c, 1.57 + (i - 2.5) * 0.2, [(0, 0), (22, -12), (46, 0), (22, 12)])), "#7a9a3e", sw=3.5)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip")
    s.glow(J["wr_l"][0] - 6, J["wr_l"][1] - 90, 18, "#94b83a")
    arm_side(s, J, o, F, "l", "claw")


def cleric(s, o, F):
    """Mace raised to smite, a glowing relic held out in the other hand."""
    J = J_of(dict(head=(300, 168), sh_l=(236, 272), sh_r=(368, 278), el_l=(196, 364), wr_l=(250, 384), el_r=(440, 232), wr_r=(404, 150),
                  hip_l=(264, 460), hip_r=(338, 454), kn_l=(220, 594), an_l=(196, 726), kn_r=(364, 598), an_r=(372, 726), ha_r=-2.0, ha_l=0.2), F)
    o["tilt"] = -3
    back_hair_and_tail(s, J, o, F)
    mace(s, J["wr_r"], add(J["wr_r"], 30, -170))
    legs(s, J, o, F, pants="#4a4450", boots="#5b4030", boot_h=0.5)
    t = top(s, J, o, "#8f8b82", below=80, seed=101, vneck=False, ragged=False)
    s.parts.append(scratches(bbox(t), 70, 103, "#5a5a62", 2, 6))   # mail rings
    tabard(s, J, "#f4efdc", 200, emblem="#c9a227", w=0.62)
    belt(s, J)
    pauldron(s, J, "l", "#c9a227", 28, layers=1)
    pauldron(s, J, "r", "#c9a227", 28, layers=1)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip")
    arm_side(s, J, o, F, "l", "grip")
    s.glow(J["wr_l"][0] + 30, J["wr_l"][1] - 20, 16, "#f2e26a")
    sun(s, (J["wr_l"][0] + 30, J["wr_l"][1] - 20), 12, "#c9a227")


def kannagi(s, o, F):
    """Shrine medium: gohei staff upright, talismans fanned out from the other
    hand, wide sleeves."""
    J = J_of(dict(head=(300, 168), sh_l=(240, 272), sh_r=(364, 278), el_l=(180, 302), wr_l=(118, 284), el_r=(424, 352), wr_r=(412, 304),
                  hip_l=(264, 460), hip_r=(338, 454), kn_l=(236, 596), an_l=(216, 726), kn_r=(360, 598), an_r=(356, 726), ha_l=3.0, ha_r=-1.6), F)
    o["tilt"] = 6
    back_hair_and_tail(s, J, o, F)
    gohei(s, (418, 770), (408, 90))
    legs(s, J, o, F, pants="#b3262d", flare=1.9, cut=0.96)
    top(s, J, o, "#f4efdc", below=10, seed=111, vneck=True, ragged=False, trim="#b3262d")
    sash(s, J, "#b3262d", tails=False)
    wide_sleeve(s, J, "r", "#f4efdc", 130, trim="#b3262d")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "r", "grip")
    wide_sleeve(s, J, "l", "#f4efdc", 120, trim="#b3262d")
    arm_side(s, J, o, F, "l", "claw")
    for i, (dx, dy, a) in enumerate(((-70, -70, -0.4), (-96, 0, -0.1), (-70, 70, 0.3))):
        c = add(J["wr_l"], dx, dy)
        s.glow(c[0], c[1], 6, "#7fe0c8")
        talisman(s, c, a)


def elementalist(s, o, F):
    """Gleeful mad scholar mid-cast, arms flung wide, the four elements
    orbiting; oversized patched coat, goggles."""
    J = J_of(dict(head=(300, 166), sh_l=(236, 272), sh_r=(366, 276), el_l=(168, 244), wr_l=(108, 180), el_r=(434, 244), wr_r=(494, 180),
                  hip_l=(264, 456), hip_r=(338, 452), kn_l=(232, 596), an_l=(210, 726), kn_r=(360, 598), an_r=(356, 726), ha_l=-2.2, ha_r=-0.9), F)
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
    robe(s, J, "#2f6b74", hem_y=640, flare=70, split=True, seed=121, trim="#c9a227")
    for p, c in ((lerp(J["sh_l"], J["hip_l"], 0.6), "#b3262d"), (add(lerp(J["sh_r"], J["hip_r"], 0.8), 30, 60), "#c9a227")):   # patches
        s.flat(P([add(p, -14, -12), add(p, 14, -14), add(p, 16, 12), add(p, -12, 14)]), c, 3)
        s.line("M%g %g l8 8 M%g %g l8 -8" % (add(p, -10, -6) + add(p, 2, 6)), 2)
    sleeve(s, J, "l", 20, "#2f6b74", to=0.5, cuff="#c9a227")
    sleeve(s, J, "r", 20, "#2f6b74", to=0.5, cuff="#c9a227")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    arm_side(s, J, o, F, "l", "claw")
    arm_side(s, J, o, F, "r", "claw")
    s.glow(J["wr_l"][0] - 40, J["wr_l"][1] - 70, 18, "#ff7a2a")   # fire
    s.flat(P([add(J["wr_r"], 40, -100), add(J["wr_r"], 54, -60), add(J["wr_r"], 40, -20), add(J["wr_r"], 26, -60)]), "#b8f0ff", 3)   # ice
    s.line("M%g %g l-20 30 l18 4 l-22 34" % add(J["head"], 120, -70), 6, "#f2e26a")   # lightning
    s.flat(P([add(J["head"], -150, -40), add(J["head"], -120, -60), add(J["head"], -100, -30), add(J["head"], -130, -10)]), "#8a6a4a", 3)   # stone


def beastmaster(s, o, F):
    """Hunting crouch behind a lowered spear; pelt cloak, bone charms."""
    J = J_of(dict(head=(312, 222), sh_l=(240, 318), sh_r=(372, 316), el_l=(214, 414), wr_l=(300, 432), el_r=(440, 400), wr_r=(430, 368),
                  hip_l=(272, 500), hip_r=(350, 500), kn_l=(190, 616), an_l=(166, 726), kn_r=(444, 610), an_r=(456, 726), ha_l=-0.35, ha_r=-0.35), F)
    o["tilt"] = 6
    cape(s, J, "#6a5a4a", flow=-1, length=700)
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#5e4636", wraps=True, cut=0.55)
    top(s, J, o, "#6b4a33", below=20, seed=131, vneck=True, ragged=True)
    kilt(s, J, "#5a4636", 100)
    belt(s, J, "#2a2226", "#e8dfc9")
    for i in range(5):
        p = lerp(add(J["sh_l"], 30, 30), add(J["sh_r"], -30, 30), i / 4)
        p = add(p, 0, math.sin(i / 4 * math.pi) * 30)
        s.flat(P([add(p, -5, 0), add(p, 0, 18), add(p, 5, 0)]), "#ece3c8", 2.5)
    fur_mantle(s, J, "#8a7a6a", 133)
    neck_and_head(s, J, o, F)
    head(s, J, o)
    spear(s, add(J["wr_l"], -170, 60), add(J["wr_r"], 170, -60))
    arm_side(s, J, o, F, "l", "grip")
    arm_side(s, J, o, F, "r", "grip")


def necromancer(s, o, F):
    """Tall and gaunt: an open tome in one hand, a dark flame in the other,
    high-collared coat to the ankles."""
    J = J_of(dict(head=(302, 168), sh_l=(236, 272), sh_r=(368, 278), el_l=(196, 372), wr_l=(250, 392), el_r=(448, 300), wr_r=(476, 216),
                  hip_l=(266, 460), hip_r=(340, 454), kn_l=(240, 598), an_l=(222, 726), kn_r=(360, 598), an_r=(366, 726), ha_l=0.2, ha_r=-1.4), F)
    o["tilt"] = 8
    back_hair_and_tail(s, J, o, F)
    legs(s, J, o, F, pants="#1e1a24", boots="#2a2226", boot_h=0.6)
    s.shape(P(torso_pts(J, o["sex"])), "#3a2a3a")
    robe(s, J, "#1e1a24", hem_y=740, flare=90, split=True, seed=141, trim="#6a3a7d", collar="#1e1a24")
    belt(s, J, "#2a2226", "#94b83a")
    sleeve(s, J, "l", 20, "#1e1a24", to=0.6, cuff="#6a3a7d")
    sleeve(s, J, "r", 20, "#1e1a24", to=0.6, cuff="#6a3a7d")
    neck_and_head(s, J, o, F)
    head(s, J, o)
    tome(s, add(J["wr_l"], 40, -14), -0.2)
    arm_side(s, J, o, F, "l", "claw")
    arm_side(s, J, o, F, "r", "claw")
    fl = [add(J["wr_r"], 0, -40), add(J["wr_r"], -20, -90), add(J["wr_r"], 6, -150), add(J["wr_r"], 14, -110), add(J["wr_r"], 34, -170), add(J["wr_r"], 40, -90), add(J["wr_r"], 26, -40)]
    s.flat(P(fl), "#4a8a3a", 4)
    s.flat(P([add(J["wr_r"], 6, -46), add(J["wr_r"], 4, -90), add(J["wr_r"], 20, -120), add(J["wr_r"], 26, -80), add(J["wr_r"], 22, -46)]), "#b8f05a", 3)
    for dx, dy in ((-170, -140), (190, 100)):
        E.skull(s, add(J["head"], dx, dy), 18)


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
        R.grid(out, names, [n.capitalize() for n in CLASSES], 6, "class_sheet.png", h=560)
        sys.exit(0)
    for n in CLASSES:
        with open(os.path.join(out, "class_%s.svg" % n), "w") as f:
            f.write(make(n).svg())
    print("svgs written to", out)
