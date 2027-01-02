#!/usr/bin/env python3
"""Grey-box blockout of the exploration view, to give an image AI (or yourself) as a
composition guide. Same geometry as art_templates/exploration_view_2400x1440.ora.

    python3 tools/make_exploration_blockout.py
      -> art_templates/ui_mockups/13_exploration_blockout.png          (clean: feed this to the AI)
      -> art_templates/ui_mockups/13_exploration_blockout_labelled.png (for you)
"""
import os
from PIL import Image, ImageDraw, ImageFont

EW, EH = 2400, 1440
HORIZON, VPX = 540, 1200
NEAR, MID, FAR = 1060, 800, 660           # where each depth slot meets the ground
PATH_BOTTOM = (700, 1700)
OUT = os.path.join(os.path.dirname(__file__), "..", "art_templates", "ui_mockups")


def path_x(y, side):
    t = (y - HORIZON) / (EH - HORIZON)
    return VPX + ((PATH_BOTTOM[0] if side == "l" else PATH_BOTTOM[1]) - VPX) * t


def tree(d, ground_y, h, w, side, tone, gap):
    """A trunk standing on ground_y beside the path, `gap` px off the path edge, with a canopy blob."""
    edge = path_x(ground_y, side)
    x0 = edge - gap - w if side == "l" else edge + gap
    d.rectangle([x0, ground_y - h, x0 + w, ground_y], fill=tone)
    # roots flare at the base
    d.polygon([(x0 - w * 0.4, ground_y), (x0, ground_y - h * 0.12), (x0 + w, ground_y - h * 0.12), (x0 + w * 1.4, ground_y)], fill=tone)
    cx = x0 + w / 2
    d.ellipse([cx - w * 1.6, ground_y - h * 1.2, cx + w * 1.6, ground_y - h * 0.65], fill=tone)


def build(labels):
    im = Image.new("RGB", (EW, EH), (246, 246, 244))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, EW, HORIZON], fill=(232, 232, 230))                     # sky
    for i in range(16):                                                         # distant treeline
        cx = (i + 0.5) * EW / 16
        d.ellipse([cx - 120, HORIZON - 110, cx + 120, HORIZON + 20], fill=(214, 214, 212))
    d.rectangle([0, HORIZON, EW, EH], fill=(238, 236, 230))                     # ground
    end = FAR - 30
    d.polygon([(path_x(EH, "l"), EH), (path_x(end, "l"), end), (path_x(end, "r"), end), (path_x(EH, "r"), EH)], fill=(214, 204, 186))
    # back to front so nearer trees overlap farther ones
    for side in "lr":
        tree(d, FAR, 250, 60, side, (196, 196, 194), 60)
    for side in "lr":
        tree(d, MID, 560, 120, side, (150, 150, 148), 90)
    # props: goblin totems (far), chest (mid)
    for side in "lr":
        x = path_x(FAR, side) + (-25 if side == "l" else 15)
        d.rectangle([x, FAR - 150, x + 10, FAR], fill=(120, 110, 100))
        d.rectangle([x - 25, FAR - 140, x + 35, FAR - 130], fill=(120, 110, 100))
    d.rectangle([VPX - 70, MID + 40 - 96, VPX + 70, MID + 40], fill=(130, 110, 80))
    for side in "lr":
        tree(d, NEAR, 1400, 300, side, (90, 90, 88), 160)
    if labels:
        ft = ImageFont.load_default(size=34)
        red = (220, 40, 120)
        d.line([0, HORIZON, EW, HORIZON], fill=red, width=3)
        d.text((20, HORIZON - 44), "HORIZON (37.5%) - vanishing point at centre", font=ft, fill=red)
        for name, y in (("FAR slot (2 steps ahead)", FAR), ("MID slot (1 step ahead)", MID), ("NEAR slot (your tile)", NEAR)):
            d.line([0, y, EW, y], fill=red, width=2)
            d.text((EW / 2 - 200, y + 6), name, font=ft, fill=red)
        d.line([(path_x(EH, "l"), EH), (VPX, HORIZON), (path_x(EH, "r"), EH)], fill=red, width=2)
    return im


if __name__ == "__main__":
    build(False).save(os.path.join(OUT, "13_exploration_blockout.png"))
    build(True).save(os.path.join(OUT, "13_exploration_blockout_labelled.png"))
    print("wrote 13_exploration_blockout(.png, _labelled.png)")
