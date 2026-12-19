#!/usr/bin/env python3
"""Krita templates (.ora) for single exploration pieces - one per piece size.

    python3 tools/make_exploration_piece_templates.py   # writes art_templates/exploration_pieces/*.ora

Two kinds:
  * STANDING pieces (trees, bushes, props, NPCs): drawn once at NEAR size,
    base on the bottom edge, centred. The game scales them per slot
    (near 100%, mid 50%, far ~23%) and mirrors trees for the right side.
    Scale: 1 metre = 385 px (the path is ~1.5 m = ~580 px wide at the near line).
  * FULL-CANVAS pieces (backdrop, ground tiles): drawn in place at 2400x1440,
    on the same horizon / vanishing point as exploration_view_2400x1440.ora.
    Ground tiles: near y 1060-1440, mid 800-1060, far 660-800. Everything
    beyond the far tile (y 540-660) is part of the backdrop.
  * A standing piece in a tile stands on that tile's BACK line:
    near tile -> y 1060 (100%), mid -> y 800 (50%), far -> y 660 (~23%).

Assemble and preview pieces in art_templates/exploration_view_2400x1440.ora.
"""
import os
from PIL import ImageDraw
from make_art_templates import (EW, EH, HORIZON, DEPTH_Y, GUIDE, GUIDE2, blank, label, L, G,
                                write_ora, exploration_guides, opening_guides, path_x)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_templates", "exploration_pieces")
PX_PER_M = 385
GRID = (0, 200, 255, 70)
REF = (255, 170, 0, 200)

# name, canvas w, h, target size (w, h) in metres or None, notes
STANDING = [
    ("tree_near_1024x1536", 1024, 1536, (0.8, None),
     "TREE (left of the path). Trunk ~0.8 m wide, roots flare at the base.\nCanopy may run off the top. The path is to the RIGHT -> lean/branch toward it."),
    ("tree_full_2048x4096", 2048, 4096, (0.8, None),
     "FULL TREE, roots to crown (left of the path). Trunk ~0.8 m wide; up to ~10.5 m tall.\nThe path is to the RIGHT -> lean/branch toward it. Near and mid tiles crop the top."),
    ("tree_small_1024x1024", 1024, 1024, (0.4, None),
     "SMALL TREE / SAPLING (left of the path). Trunk ~0.4 m."),
    ("bush_768x512", 768, 512, (1.5, 1.0),
     "BUSH / FERNS / BRAMBLE CLUMP. ~1.5 m wide, ~1 m tall."),
    ("chest_384x320", 384, 320, (0.8, 0.6),
     "TREASURE CHEST, front view,\neye level. 0.8 x 0.6 m."),
    ("totem_384x896", 384, 896, (0.6, 2.0),
     "GOBLIN TOTEM\n(Elite / skull tile marker)\n~2 m tall."),
    ("campfire_512x768", 512, 768, (1.0, 0.6),
     "CAMPFIRE. ~1 m wide.\nThe space above is for flames + smoke."),
    ("npc_sitting_512x512", 512, 512, (0.9, 1.0),
     "WOUNDED ADVENTURER,\nsitting against a rock. ~1 m tall."),
    ("npc_standing_384x768", 384, 768, (0.5, 1.7),
     "STANDING NPC.\n~1.7 m tall."),
]


def standing_guides(w, h, target, note):
    img = blank(w, h)
    d = ImageDraw.Draw(img)
    # metre grid, measured up from the base and out from the centre
    cx = w // 2
    for i in range(1, h // PX_PER_M + 1):
        y = h - i * PX_PER_M
        d.line([(0, y), (w, y)], fill=GRID, width=2)
        label(d, (6, y + 4), "%d m" % i, 22, GUIDE)
    for i in range(0, w // (2 * PX_PER_M) + 2):
        for x in (cx - i * PX_PER_M, cx + i * PX_PER_M):
            d.line([(x, 0), (x, h)], fill=GRID, width=2)
    # half-metre ticks along the base
    for k in range(-w // (PX_PER_M // 2), w // (PX_PER_M // 2) + 1):
        x = cx + k * PX_PER_M // 2
        d.line([(x, h - 24), (x, h)], fill=GUIDE, width=2)
    # anchor: base line + centre line
    d.line([(0, h - 2), (w, h - 2)], fill=GUIDE2, width=4)
    d.line([(cx, 0), (cx, h)], fill=GUIDE2, width=2)
    d.ellipse([cx - 10, h - 12, cx + 10, h + 8], outline=GUIDE2, width=4)
    fs = 20 if w >= 700 else 14
    label(d, (cx + 14, h - 30 - fs), "ANCHOR: base, centred" if w < 700 else "ANCHOR: base on the bottom edge, centred", fs, GUIDE2)
    # the target size box
    tw, th = target
    bw = tw * PX_PER_M
    bh = (th * PX_PER_M) if th else h - 40
    d.rectangle([cx - bw / 2, h - 2 - bh, cx + bw / 2, h - 2], outline=REF, width=3)
    size_txt = "%.1f m wide%s" % (tw, " x %.1f m" % th if th else "")
    if th:
        label(d, (cx - bw / 2 + 6, h - 2 - bh + 6), size_txt, fs, REF)
    else:
        label(d, (cx - bw / 2 + 6, h - 2 - bh * 0.5), size_txt, fs, REF)
    label(d, (10, 8), note + "\n1 m = %d px\nIn game: near 100%%, mid 50%%, far ~23%%" % PX_PER_M, fs, GUIDE)
    return img


def human_ref(w, h):
    """A 1.7 m figure for scale, beside the centre line."""
    img = blank(w, h)
    d = ImageDraw.Draw(img)
    s = PX_PER_M
    x = min(w - 0.5 * s, w // 2 + 0.6 * s)
    top = h - 1.7 * s
    head = 0.23 * s
    d.ellipse([x - head / 2, top, x + head / 2, top + head], outline=REF, width=3)
    d.rectangle([x - 0.22 * s, top + head, x + 0.22 * s, h - 0.85 * s], outline=REF, width=3)
    d.line([(x - 0.1 * s, h - 0.85 * s), (x - 0.12 * s, h - 2)], fill=REF, width=3)
    d.line([(x + 0.1 * s, h - 0.85 * s), (x + 0.12 * s, h - 2)], fill=REF, width=3)
    label(d, (x - 50, top - 28), "1.7 m person", 20, REF)
    return img


def standing_stack(w, h, target, note):
    return [
        G("GUIDES - hide before export", [
            L("metre grid + anchor + size", standing_guides(w, h, target, note), 0.9),
            L("1.7 m person (scale check)", human_ref(w, h), 0.8, False),
        ]),
        L("lines", blank(w, h)),
        L("shading", blank(w, h)),
        L("flats", blank(w, h)),
        L("sketch (not exported)", blank(w, h), 0.6),
        L("paper (not exported)", blank(w, h, (255, 255, 255, 255))),
    ]


def band_mask(y0, y1, note):
    """Dims everything outside rows y0..y1 so the active band stands out."""
    img = blank(EW, EH)
    d = ImageDraw.Draw(img)
    dim = (40, 40, 60, 60)
    if y0 > 0:
        d.rectangle([0, 0, EW, y0], fill=dim)
    if y1 < EH:
        d.rectangle([0, y1, EW, EH], fill=dim)
    d.rectangle([0, y0, EW - 1, y1], outline=GUIDE2, width=6)
    label(d, (40, y0 + 12 if y0 > 0 else 70), note, 28, GUIDE2)
    return img


def ground_stack(band, y0, y1, note):
    w, h = EW, EH
    return [
        G("GUIDES - hide before export", [
            L("this band", band_mask(y0, y1, note), 1.0),
            L("perspective + depth bands", exploration_guides(), 0.8),
            L("side openings", opening_guides(), 0.8, False),
        ]),
        G("variants - export each one on its own (others hidden)", [
            L("%s_dead_end (brambles / logs across the path)" % band, blank(w, h), 1.0, False),
            L("%s_opening_left (opening right = mirrored)" % band, blank(w, h), 1.0, False),
            L("%s_straight" % band, blank(w, h)),
        ]),
        L("sketch (not exported)", blank(w, h), 0.6),
        L("paper (not exported)", blank(w, h, (255, 255, 255, 255))),
    ]


def backdrop_stack():
    w, h = EW, EH
    far = DEPTH_Y["far"]
    return [
        G("GUIDES - hide before export", [
            L("this area", band_mask(0, far + 40, "BACKDROP: sky, distant treeline and the ground out to the far tile.\nFill down to y %d so the far ground piece overlaps it." % (far + 40)), 1.0),
            L("perspective + depth bands", exploration_guides(), 0.8),
        ]),
        L("distant treeline + ground beyond the far tile", blank(w, h)),
        L("sky", blank(w, h)),
        L("paper (not exported)", blank(w, h, (255, 255, 255, 255))),
    ]


def main():
    os.makedirs(OUT, exist_ok=True)
    made = []
    for name, w, h, target, note in STANDING:
        write_ora(os.path.join(OUT, name + ".ora"), w, h, standing_stack(w, h, target, note))
        made.append(name)
    write_ora(os.path.join(OUT, "backdrop_2400x1440.ora"), EW, EH, backdrop_stack())
    made.append("backdrop_2400x1440")
    near, mid, far = DEPTH_Y["near"], DEPTH_Y["mid"], DEPTH_Y["far"]
    for band, y0, y1 in (("ground_far", far, mid), ("ground_mid", mid, near), ("ground_near", near, EH)):
        note = "%s: draw only in y %d-%d (straight lines to the vanishing point)" % (band.upper(), y0, y1)
        write_ora(os.path.join(OUT, band + "_2400x1440.ora"), EW, EH, ground_stack(band, y0, y1, note))
        made.append(band + "_2400x1440")
    open(os.path.join(OUT, ".gdignore"), "w").close()
    print("wrote", ", ".join(made))


if __name__ == "__main__":
    main()
