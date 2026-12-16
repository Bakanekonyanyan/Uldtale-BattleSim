#!/usr/bin/env python3
"""Hero figure sheets from tools/art/anime_hero.py (paint-over bases, not game art).

    python3 tools/art/make_hero_sheets.py [OUT]           # writes SVGs into OUT/<set>/
    node tools/art/render_enemy_art.js OUT/<set> --scale 2  # for each set
    python3 tools/art/make_hero_sheets.py [OUT] --sheet   # contact sheets

Sets: template (base mannequins with construction guides), bodies (body
types), races (male/female per race), eyes, hair, npcs (random appearance
records, what an NPC generator would roll), poses (pose library on the base).
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anime_hero as A  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SETS = ["template", "bodies", "races", "eyes", "hair", "npcs", "poses"]


def write(out, sub, name, svg):
    d = os.path.join(out, sub)
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, name + ".svg"), "w") as f:
        f.write(svg)


def build(out):
    # template: the user's base mannequins, with and without guides
    for sx in ("f", "m"):
        look = A.default_look("hume", sx)
        look.update(hair_style="slicked" if sx == "m" else "high_tail", mouth="neutral")
        write(out, "template", "base_%s_guides" % sx, A.figure(look, guides=True).svg())
        write(out, "template", "base_%s" % sx, A.figure(look).svg())
    # body types
    hc = ["#2a2226", "#5a3a28", "#c9963e", "#a83a2a", "#6a6a72", "#3a4a8a"]
    for sx in ("f", "m"):
        for i, bt in enumerate(A.BODY_TYPES[sx]):
            look = A.default_look("hume", sx)
            look.update(body=bt, hair=hc[i % len(hc)], skin=A.PAL_SKIN[(i + 1) % 6],
                        hair_style=(A.HAIR_F if sx == "f" else A.HAIR_M)[i * 3 % 16] if bt != "average" and bt != "classic" else look["hair_style"])
            write(out, "bodies", "body_%s_%02d_%s" % (sx, i, bt), A.figure(look).svg())
    # races
    for r in A.RACES:
        for sx in ("m", "f"):
            write(out, "races", "race_%s_%s" % (r, sx), A.figure(A.default_look(r, sx)).svg())
    # eyes: one bust per style, hairline kept high so brows show
    for i, st in enumerate(A.EYE_STYLES):
        sx = "f" if i % 2 == 0 else "m"
        look = A.default_look("hume", sx)
        look.update(eyes=st, hair_style="slicked", iris=A.PAL_IRIS[i % 6], hair=hc[i % 6], mouth="neutral")
        write(out, "eyes", "eye_%02d_%s" % (i, st), A.figure(look, bust=True).svg())
    # hair
    for sx, styles in (("f", A.HAIR_F), ("m", A.HAIR_M)):
        for i, st in enumerate(styles):
            look = A.default_look("hume", sx)
            look.update(hair_style=st, hair=A.PAL_HAIR[i % 9], skin=A.PAL_SKIN[i % 4], iris=A.PAL_IRIS[i % 6])
            write(out, "hair", "hair_%s_%02d_%s" % (sx, i, st), A.figure(look, bust=True).svg())
    # npcs
    rng = random.Random(11)
    for i in range(24):
        r = rng.choice(list(A.RACES))
        sx = rng.choice("mf")
        write(out, "npcs", "npc_%02d_%s_%s" % (i, r, sx), A.figure(A.random_look(r, sx, rng)).svg())
    # poses on the base mannequins
    for i, (name, fn) in enumerate(A.POSES.items()):
        sx = "f" if i % 2 == 0 else "m"
        look = A.default_look("hume", sx)
        look.update(hair_style="high_tail" if sx == "f" else "messy_short")
        write(out, "poses", "pose_%02d_%s" % (i, name), A.figure(look, fn, guides=True).svg(pad=260))


def _font(size):
    from PIL import ImageFont
    try:
        return ImageFont.truetype(os.path.join(ROOT, "assets/fonts/MostWasted.ttf"), size)
    except OSError:
        return ImageFont.load_default()


def grid(d, names, labels, cols, out_name, h=520, groups=1, bg=(232, 230, 224), crop=1.0):
    from PIL import Image, ImageDraw
    ims = [Image.open(os.path.join(d, n + ".png")) for n in names]
    if crop < 1.0:   # keep the top part only (faces)
        ims = [i.crop((0, 0, i.width, int(i.height * crop))) for i in ims]
    f = h / max(i.height for i in ims)
    ims = [i.resize((max(1, int(i.width * f)), max(1, int(i.height * f)))) for i in ims]
    cells = [ims[i:i + groups] for i in range(0, len(ims), groups)]
    cw = max(sum(im.width for im in c) + 10 * (len(c) - 1) for c in cells) + 30
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * cols + 20, (h + 70) * rows + 20), (26, 21, 32, 255))
    dr = ImageDraw.Draw(sheet)
    font = _font(32)
    for i, c in enumerate(cells):
        x = 20 + (i % cols) * cw
        y = 20 + (i // cols) * (h + 70)
        dr.rectangle([x - 6, y - 6, x + cw - 14, y + h + 56], fill=bg + (255,))
        total = sum(im.width for im in c) + 10 * (len(c) - 1)
        xx = x + (cw - 20 - total) // 2
        for im in c:
            sheet.paste(im, (xx, y + h - im.height), im)
            xx += im.width + 10
        dr.text((x + 8, y + h + 8), labels[i], font=font, fill=(150, 30, 60, 255))
    sheet.save(os.path.join(d, out_name))
    print("sheet", os.path.join(d, out_name))


def sheets(out):
    p = lambda sub: os.path.join(out, sub)
    ls = lambda sub, pre: sorted(n[:-4] for n in os.listdir(p(sub)) if n.startswith(pre) and n.endswith(".svg"))
    lab = lambda n: n.split("_", 3)[-1].replace("_", " ")
    grid(p("template"), ["base_f_guides", "base_m_guides", "base_f", "base_m"], ["base female", "base male", "female", "male"], 4, "template_sheet.png", 760)
    for sx, cols in (("f", 5), ("m", 6)):
        n = ls("bodies", "body_%s_" % sx)
        grid(p("bodies"), n, [lab(x) for x in n], cols, "bodies_%s.png" % ("female" if sx == "f" else "male"), 560)
    n = ["race_%s_%s" % (r, sx) for r in A.RACES for sx in ("m", "f")]
    grid(p("races"), n, [A.RACES[r]["label"] for r in A.RACES], 5, "races_sheet.png", 600, groups=2)
    n = ls("eyes", "eye_")
    grid(p("eyes"), n, [x.split("_", 2)[-1] for x in n], 4, "eyes_sheet.png", 300, crop=0.5)
    for sx in ("f", "m"):
        n = ls("hair", "hair_%s_" % sx)
        grid(p("hair"), n, [lab(x) for x in n], 8, "hair_%s.png" % ("female" if sx == "f" else "male"), 300)
    n = ls("npcs", "npc_")
    grid(p("npcs"), n, [x.split("_")[2] for x in n], 8, "npc_sheet.png", 480)
    n = ls("poses", "pose_")
    grid(p("poses"), n, [x.split("_", 2)[-1].replace("_", " ") for x in n], 6, "poses_sheet.png", 520)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = args[0] if args else os.path.join(ROOT, "art_source/heroes")
    if "--sheet" in sys.argv:
        sheets(out)
    else:
        build(out)
        print("svgs written under", out)
