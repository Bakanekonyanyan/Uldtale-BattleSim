#!/usr/bin/env python3
"""Exploration mode mockups (Goblin Forest), Krita-ready layered .ora + PNG previews.

    python3 tools/make_exploration_mockups.py     # writes art_templates/ui_mockups/11_*.ora, 12_*.ora

Same layers as the UI mockups (SKETCH / NOTES / SAFE AREA / WIREFRAME / BACKGROUND).
The first-person view uses the exact geometry of art_templates/exploration_view_2400x1440.ora
(horizon, vanishing point, depth bands, path edges) at 60% scale, so pieces drawn on
the template line up with this layout. Design: docs/design/GAME_ROADMAP.md section 8.
"""
from PIL import ImageDraw
from make_ui_mockups import blank, Canvas, top_bar, save, f, W, H, LINE, FILL, FILL2, ART, TEXT, DIM, ACCENT, BADGE, NOTE

# --- the exploration template's geometry (2400x1440), see make_art_templates.py
EW, EH = 2400, 1440
HORIZON = 540
VPX = 1200
DEPTH_Y = {"near": 1060, "mid": 800, "far": 660}
PATH_BOTTOM = (700, 1700)

SKY = (38, 44, 46, 255)
CANOPY = (34, 52, 40, 255)
GROUND = (46, 50, 40, 255)
PATH = (70, 64, 52, 255)
TRUNK = (58, 48, 40, 255)
LEAF = (44, 70, 50, 255)
GOLD = ACCENT
SKULL = (200, 80, 80, 255)
FIRE = (240, 150, 60, 255)
CYAN = (90, 200, 230, 255)


class View:
    """Maps template coordinates into a rectangle on the mockup."""

    def __init__(self, x, y, scale):
        self.x, self.y, self.s = x, y, scale

    def p(self, tx, ty):
        return (self.x + tx * self.s, self.y + ty * self.s)

    def path_x(self, ty, side):
        t = (ty - HORIZON) / (EH - HORIZON)
        x0 = PATH_BOTTOM[0] if side == "left" else PATH_BOTTOM[1]
        return VPX + (x0 - VPX) * t


def draw_view(c: Canvas, v: View, **kw):
    """Draws the view clipped to its own rectangle (canopies run off the top edge)."""
    old = (c.wire, c.w)
    c.wire = blank(W, H)
    c.w = ImageDraw.Draw(c.wire)
    _draw_view(c, v, **kw)
    rect = tuple(int(round(n)) for n in (v.x, v.y, v.x + EW * v.s, v.y + EH * v.s))
    region = c.wire.crop(rect)
    c.wire, c.w = old
    c.wire.alpha_composite(region, dest=rect[:2])


def _draw_view(c: Canvas, v: View, opening_left=True, chest=True, skull=True, labels=True, dead_end=False):
    d = c.w
    W_, H_ = EW * v.s, EH * v.s
    # backdrop: sky, distant canopy band, ground
    d.rectangle([v.x, v.y, v.x + W_, v.y + HORIZON * v.s], fill=SKY)
    for i in range(14):   # a ragged far treeline
        cx = v.x + (i + 0.5) * W_ / 14
        d.ellipse([cx - 70 * v.s * 2, v.p(0, HORIZON - 150)[1], cx + 70 * v.s * 2, v.p(0, HORIZON + 30)[1]], fill=CANOPY)
    d.rectangle([v.x, v.p(0, HORIZON)[1], v.x + W_, v.y + H_], fill=GROUND)
    # the path to the vanishing point (ends at the far band, or a dead end)
    end_y = DEPTH_Y["far"] - 40 if not dead_end else DEPTH_Y["mid"]
    poly = [v.p(v.path_x(EH, "left"), EH), v.p(v.path_x(end_y, "left"), end_y),
            v.p(v.path_x(end_y, "right"), end_y), v.p(v.path_x(EH, "right"), EH)]
    d.polygon(poly, fill=PATH)
    if dead_end:   # a wall of brambles across the path
        y0 = DEPTH_Y["mid"]
        d.rectangle([v.p(v.path_x(y0, "left") - 120, y0 - 260), v.p(v.path_x(y0, "right") + 120, y0 + 10)], fill=LEAF, outline=LINE)
    # a side path opening to the left in the mid band
    if opening_left:
        ya, yb = DEPTH_Y["mid"], DEPTH_Y["near"] - 40
        d.polygon([v.p(v.path_x(yb, "left"), yb), v.p(v.path_x(ya, "left"), ya), v.p(0, ya - 30), v.p(0, yb + 60)], fill=PATH)
    # depth band guides
    for name, ty in DEPTH_Y.items():
        a, b = v.p(0, ty), v.p(EW, ty)
        d.line([a, b], fill=(90, 90, 96, 255), width=1)
        if labels:
            c.text(a[0] + 6, a[1] - 22, name.upper() + " band", 15, DIM)
    d.line([v.p(0, HORIZON), v.p(EW, HORIZON)], fill=(110, 110, 120, 255), width=1)
    # side scenery: trees at each depth, both sides (right = mirrored art)
    for name, ty, h, w in (("far", DEPTH_Y["far"], 260, 70), ("mid", DEPTH_Y["mid"], 520, 130), ("near", DEPTH_Y["near"], 980, 240)):
        for side in ("left", "right"):
            if side == "left" and opening_left and name == "mid":
                continue   # the opening: no trees on the left in the mid band
            px = v.path_x(ty, side)
            tx = px - w * 2.2 if side == "left" else px + w * 1.2
            trunk = [v.p(tx, ty - h), v.p(tx + w, ty)]
            d.rectangle(trunk, fill=TRUNK, outline=LINE)
            cx = tx + w / 2
            d.ellipse([v.p(cx - w * 1.7, ty - h * 1.2), v.p(cx + w * 1.7, ty - h * 0.6)], fill=LEAF, outline=LINE)
    # props scaled by depth
    if chest:
        _prop_chest(c, v, DEPTH_Y["mid"] + 40, 0.5)
    if skull:
        _prop_skull(c, v, DEPTH_Y["far"] + 20, 0.23)
    if labels:
        c.text(v.p(VPX, HORIZON)[0] + 8, v.p(VPX, HORIZON)[1] - 22, "vanishing point", 14, DIM)


def _prop_chest(c, v, ty, scale):
    w, h = 220 * scale, 160 * scale
    x0 = VPX - w / 2
    c.w.rectangle([v.p(x0, ty - h), v.p(x0 + w, ty)], fill=(120, 90, 50, 255), outline=GOLD, width=2)
    c.w.line([v.p(x0, ty - h * 0.55), v.p(x0 + w, ty - h * 0.55)], fill=GOLD, width=2)


def _prop_skull(c, v, ty, scale):
    r = 120 * scale
    cx = VPX + 160
    c.w.ellipse([v.p(cx - r, ty - 2 * r), v.p(cx + r, ty)], fill=SKULL, outline=(255, 255, 255, 255), width=2)
    c.text(v.p(cx, ty - 1.4 * r)[0] - 6, v.p(cx, ty - 1.4 * r)[1] - 9, "!", 16, (255, 255, 255, 255), True)


# --- the minimap and the floor map

FLOOR = [   # a Goblin Forest floor, top-down (row 0 = north)
    "##########.##",
    "#S...#....T.#",
    "#.##.#.##.#.#",
    "#..C.....#..#",
    "####.###.#.##",
    "#R...#.....!#",
    "#.#.##.###.##",
    "#.#....F#...#",
    "#.####.##.#.#",
    "#....C....#>#",
    "#############",
]
LEGEND = [("S", "start", (255, 255, 255, 255)), ("C", "chest", GOLD), ("!", "skull: Elite / fixed fight", SKULL),
          ("F", "campfire: rest, momentum ends", FIRE), (">", "stairs down (boss on the last floor)", CYAN),
          ("R", "rumour: a cache or a rumoured foe", (200, 150, 255, 255)), ("T", "gathering spot", (120, 200, 120, 255))]


def draw_map(c: Canvas, x, y, cell, reveal_rows=None, player=None, facing="E", fog=False):
    d = c.w
    rows = FLOOR
    for r, row in enumerate(rows):
        for k, ch in enumerate(row):
            seen = reveal_rows is None or (r, k) in reveal_rows
            bx, by = x + k * cell, y + r * cell
            if ch == "#":
                fill = (30, 30, 34, 255)
            else:
                fill = (88, 82, 66, 255) if seen else ((55, 55, 60, 255) if fog else (88, 82, 66, 255))
            d.rectangle([bx, by, bx + cell - 1, by + cell - 1], fill=fill, outline=(60, 60, 66, 255))
            if ch not in "#." and (seen or not fog):
                col = next((l[2] for l in LEGEND if l[0] == ch), TEXT)
                tw = d.textlength(ch, font=f(int(cell * 0.6), True))
                d.text((bx + (cell - tw) / 2, by + cell * 0.12), ch, font=f(int(cell * 0.6), True), fill=col)
    if player:
        pr, pk = player
        cx, cy = x + pk * cell + cell / 2, y + pr * cell + cell / 2
        s = cell * 0.38
        pts = {"E": [(cx + s, cy), (cx - s, cy - s), (cx - s, cy + s)], "N": [(cx, cy - s), (cx - s, cy + s), (cx + s, cy + s)],
               "W": [(cx - s, cy), (cx + s, cy - s), (cx + s, cy + s)], "S": [(cx, cy + s), (cx - s, cy - s), (cx + s, cy - s)]}[facing]
        d.polygon(pts, fill=(90, 220, 255, 255))


def _near(rc, rad=2):
    r0, k0 = rc
    out = set()
    for r in range(len(FLOOR)):
        for k in range(len(FLOOR[0])):
            if abs(r - r0) + abs(k - k0) <= rad:
                out.add((r, k))
    return out


# ================================================================ screens

def exploration_screen():
    c = Canvas()
    top_bar(c, "GOBLIN FOREST")
    # the first-person view (exactly the template, at 60%)
    vx, vy, s = 40, 112, 0.6
    v = View(vx, vy, s)
    draw_view(c, v)
    c.w.rectangle([vx, vy, vx + EW * s, vy + EH * s], outline=LINE, width=2)
    # in-view prompts
    c.box(vx + 380, vy + 20, 680, 54, "Something glints on the path ahead.  (2 steps)", (30, 30, 34, 230), 20)
    c.box(vx + 20, vy + 20, 300, 54, "N  ·  facing EAST", (30, 30, 34, 230), 20, True)
    c.box(vx + EW * s - 330, vy + 20, 310, 54, "Floor 3 / 7  ·  Bramblewood", (30, 30, 34, 230), 18)
    # encounter meter (random fights by step count)
    c.text(vx + 24, vy + EH * s - 74, "RUSTLING IN THE BRUSH", 16, DIM, True)
    c.bar(vx + 24, vy + EH * s - 48, 300, 18, 0.65, (200, 120, 60, 255))
    c.text(vx + 334, vy + EH * s - 52, "encounter soon", 16, (220, 150, 90, 255))
    # right panel: minimap, floor info, controls, log
    px = 1500
    c.box(px, 112, 380, 404, "", (30, 30, 34, 255))
    c.text(px + 14, 120, "MAP  [M]", 18, ACCENT, True)
    seen = _near((5, 4), 3) | _near((3, 3), 2) | _near((1, 2), 2)
    draw_map(c, px + 25, 150, 26, reveal_rows=seen, player=(5, 4), facing="E", fog=True)
    c.box(px, 528, 380, 150, "", (30, 30, 34, 255))
    for i, (k, vtxt) in enumerate([("Momentum", "x2  (+10% damage)"), ("Unopened", "loot from 2 fights"), ("Omens", "Blood Moon"), ("Party", "rested 2 camps ago")]):
        c.text(px + 14, 540 + i * 32, k, 17, DIM)
        c.text(px + 140, 540 + i * 32, vtxt, 17, TEXT)
    # movement: full grid, turning
    bx, by = px + 50, 692
    c.box(bx, by, 90, 64, "↶\n[Q]", FILL2, 18)
    c.box(bx + 100, by, 90, 64, "▲\n[W]", FILL2, 18, True)
    c.box(bx + 200, by, 90, 64, "↷\n[E]", FILL2, 18)
    c.box(bx + 100, by + 72, 90, 64, "▼\n[S]", FILL2, 18)
    c.box(bx, by + 72, 90, 64, "Items\n[I]", FILL2, 16)
    c.box(bx + 200, by + 72, 90, 64, "Inspect\n[F]", FILL2, 16)
    c.box(px, 846, 380, 216, "", (30, 30, 34, 255))
    c.text(px + 14, 854, "LOG", 16, ACCENT, True)
    for i, line in enumerate(["Turned east.", "Kara: \"Hear that? Goblins.\"", "Found: Glowcap Mushroom x2", "A side path opens to the north.", "Dao marks the trail."]):
        c.text(px + 14, 884 + i * 32, "• " + line, 16, TEXT)
    # party along the bottom
    for i, (n, hp, mp) in enumerate([("Mira (you)", 0.82, 0.6), ("Kara · Cleric", 0.7, 0.4), ("Dao · Berserker", 0.45, 0.8)]):
        x = 40 + i * 484
        c.box(x, 992, 470, 74, "", (36, 36, 42, 255))
        c.art(x + 8, 998, 62, 62, "")
        c.text(x + 82, 998, n, 18, TEXT, True)
        c.bar(x + 82, 1026, 170, 12, hp, (180, 60, 60, 255))
        c.bar(x + 262, 1026, 170, 12, mp, (70, 110, 200, 255))
        c.text(x + 82, 1042, "HP", 13, DIM); c.text(x + 262, 1042, "MP / SP", 13, DIM)
    # notes
    c.note(60, 600, "The view = layered set pieces at 3 depths\n(see 12_exploration_set_pieces). Turning only\nchanges which tiles are looked up.", 20)
    c.note(1020, 300, "Props scale by depth:\nchest (mid, 50%)\nskull (far, ~23%) = Elite tile", 18)
    c.note(1180, 812, "Full-grid movement: step / back,\nturn left / right on any tile", 18)
    c.note(1520, 470, "Visited tiles revealed;\nneighbours dimmed", 16)
    c.note(420, 880, "Random fights come from a step counter (the rustle meter).\nSkull tiles are fixed fights.", 18)
    save("11_exploration_goblin_forest", c, "exploration screen")


def set_piece_sheet():
    c = Canvas()
    c.box(0, 0, W, 76, "EXPLORATION SET PIECES - how a view is built (Goblin Forest)", (36, 36, 42, 255), 28, True)
    # 1. the stack
    c.text(40, 92, "1  THE STACK (back to front) - each piece is its own 2400x1440 transparent layer, same horizon + vanishing point", 20, ACCENT, True)
    steps = [("Backdrop", dict(opening_left=False, chest=False, skull=False)), ("+ far band", None), ("+ mid band", None), ("+ near band", None), ("+ props", None)]
    tw, th = 340, 204
    for i, (name, _) in enumerate(steps):
        x, y = 40 + i * 372, 124
        v = View(x, y, tw / EW)
        draw_view(c, v, opening_left=i >= 2, chest=i >= 4, skull=i >= 4, labels=False)
        # grey out what isn't added yet
        if i < 4:
            from_y = {0: HORIZON, 1: DEPTH_Y["far"], 2: DEPTH_Y["mid"], 3: DEPTH_Y["near"]}[i]
            c.w.rectangle([v.p(0, from_y), v.p(EW, EH)], fill=(20, 20, 24, 200))
        c.w.rectangle([x, y, x + tw, y + th], outline=LINE, width=2)
        c.text(x, y + th + 6, name, 18, TEXT, True)
    # 2. ground variants per band
    c.text(40, 372, "2  GROUND per band - 4 variants x 3 bands (near / mid / far)", 20, ACCENT, True)
    variants = [("straight", dict(opening_left=False)), ("opening left", dict(opening_left=True)),
                ("opening right (= left, mirrored)", dict(opening_left=False)), ("dead end", dict(opening_left=False, dead_end=True))]
    for i, (name, kw) in enumerate(variants):
        x, y = 40 + i * 300, 404
        v = View(x, y, 280 / EW)
        draw_view(c, v, chest=False, skull=False, labels=False, **kw)
        if "right" in name:   # show the mirror visually
            c.w.polygon([v.p(v.path_x(DEPTH_Y["near"] - 40, "right"), DEPTH_Y["near"] - 40), v.p(v.path_x(DEPTH_Y["mid"], "right"), DEPTH_Y["mid"]),
                         v.p(EW, DEPTH_Y["mid"] - 30), v.p(EW, DEPTH_Y["near"] + 20)], fill=PATH)
        c.w.rectangle([x, y, x + 280, y + 168], outline=LINE, width=2)
        c.text(x, y + 174, name, 16, TEXT)
    c.note(40, 610, "Draw one band at a time on the template (its GROUND BANDS guide). The game picks the variant\nfrom the tile in that slot - so a crossroads is 'opening left' + 'opening right' together.", 17)
    # 3. side scenery and props
    c.text(1260, 372, "3  SIDE SCENERY per band", 20, ACCENT, True)
    for i, (name, h) in enumerate([("near", 120), ("mid", 75), ("far", 42)]):
        x = 1260 + i * 210
        c.w.rectangle([x, 404, x + 190, 580], fill=ART, outline=LINE)
        tw_ = h * 0.25
        c.w.rectangle([x + 95 - tw_ / 2, 570 - h, x + 95 + tw_ / 2, 570], fill=TRUNK)
        c.w.ellipse([x + 95 - h * 0.5, 570 - h * 1.25, x + 95 + h * 0.5, 570 - h * 0.55], fill=LEAF)
        c.text(x, 586, name + " (left; right = mirror)", 15, TEXT)
    c.text(40, 668, "4  PROPS - drawn once at the near size (~385 px per metre), scaled per band", 20, ACCENT, True)
    for i, (name, col) in enumerate([("chest", GOLD), ("skull (Elite)", SKULL), ("campfire", FIRE), ("stairs", CYAN), ("NPC / wounded", TEXT)]):
        x = 40 + i * 236
        for j, sc in enumerate((1.0, 0.5, 0.23)):
            sz = 90 * sc
            bx = x + j * 72
            c.w.rectangle([bx, 800 - sz, bx + sz * 0.8, 800], fill=ART, outline=col, width=2)
        c.text(x, 806, name, 16, TEXT)
        c.text(x, 830, "100%  50%  23%", 14, DIM)
    # 5. a floor, top-down
    c.text(1260, 668, "5  A FLOOR (top-down) + map icons", 20, ACCENT, True)
    draw_map(c, 1260, 700, 26, player=(1, 1), facing="E")
    for i, (ch, label, col) in enumerate(LEGEND):
        y = 700 + i * 34
        c.text(1612, y, ch, 20, col, True)
        c.text(1640, y + 2, label, 15, TEXT)
    c.note(40, 880, "Floors are GENERATED from rules per location (size, branching, chests, fights); boss floors can be handmade in the Content Manager.\n"
                    "Goblin Forest: 7 floors, tight winding paths, brambles as dead ends, goblin camps (skull tiles) near chests.\n"
                    "Per location: ~15-20 pieces (backdrop, ground x4 variants x3 bands, scenery x3 bands, props)\n- line art placeholders until the real art lands.", 18)
    save("12_exploration_set_pieces", c, "set piece sheet")


if __name__ == "__main__":
    exploration_screen()
    set_piece_sheet()
