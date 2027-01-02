# Art pipeline

Style: hand-drawn illustration (Krita). The pixel-art enemies in the project
are placeholders.

## Focus order

1. Rough sketches for everything.
2. **Goblin Forest** first: exploration set pieces, goblin enemies, its boss.
3. Characters (classes, shopkeepers) once the layer conventions below are settled.

## Sizes

| Asset | Canvas | Notes |
|---|---|---|
| Full-screen backgrounds (town, battle, menus) | 2400 x 1440 | the game renders at 1200 x 720 (5:3) |
| Exploration layers (backdrop, ground per depth, side scenery per depth) | 2400 x 1440 each, transparent | same horizon and vanishing point on every piece; side scenery drawn for one side and mirrored |
| Exploration props (chest, skull, campfire, stairs, NPC) | drawn at the near size (~256 px tall) | scaled down for farther depths |
| Enemies | ~512 x 512 (regular), ~1024 x 1024 (bosses) | drawn whole - no layering needed |
| Characters (classes, shopkeepers, NPCs) | **1024 x 2048** per layer | shopkeepers behind a counter may use 2048 x 2048 |
| Item / status icons | 128 x 128 | |
| UI panels and buttons | 9-slice, ~96 x 96 with 32 px borders | |

Export each layer group from Krita as its own PNG **keeping the full canvas**,
so layers line up without manual placement.

**Templates:** `art_templates/` has a layered Krita template (OpenRaster) for
every asset type above, with guides and pre-named layers - see its README.

## UI look: "Punk Edge"

The whole UI follows one direction (mockup: `docs/mockups/ui_style/d_punk_edge.png`):
torn paper slabs with hard offset shadows and tape, tilted cards, graffiti lettering,
in dingy colours.

| Colour | Hex | Used for |
|---|---|---|
| Soot / ink | `#0c0a0d` | backgrounds, outlines, dark text on bright slabs |
| Bruise purple | `#3a2148` / `#6b3a7d` | frames, card tops, hard shadows, MP |
| Acid / moss green | `#94b83a` / `#4d6a1f` | selection, the hovered command, HP, Link, targets |
| Blood red | `#b3262d` / `#5e1218` | the active hero's card, enemy plates, danger |
| Mustard | `#dfa226` | titles, location tape, money, highlights, SP |
| Bone | `#e8dfc9` | body text, speech bubbles, hero chips |

| Font | Role |
|---|---|
| Most Wasted (graffiti tag) | big display text only: screen titles, location tape, the turn header, damage numbers, banners |
| Barlow Condensed ExtraBold | buttons, tabs, dialog titles, names, commands, skill names, tags, small labels (`tag`, `block`, `caps` roles): the graffiti was hard to read at these sizes |
| Barlow Condensed SemiBold | body text (default theme, 18 px), long status lines |
| Special Elite | typewriter: enemy intents, the message box, skill hints |
| Permanent Marker | speech bubbles |

Licences sit beside the files in `assets/fonts/` (Most Wasted: free for personal
and commercial use, the font itself may not be sold; Barlow: SIL OFL; Special
Elite and Permanent Marker: Apache 2.0). The display roles are named in
`HudStyle.FONT_ROLES` (`title`, `tag`, `block`, `caps`, `drip`, `banner`), so a
role can be given another font later by putting its path first in that list.

- **Panels:** `ui/TornStyleBox.gd` draws the zine look (ragged edges, hard shadow,
  left stripe, top band, dashed border, tape strips). Plates, cards, chips, the
  turn slab, the skill menu and the command buttons all use it.
- **Every screen:** the project theme (`tools/build_default_theme.gd`) uses the same
  pieces: torn panels with a purple top band, buttons and tabs in Barlow Condensed ExtraBold that turn
  into acid-green slabs on hover (mustard when pressed or toggled), purple selection
  slabs in lists and trees, blood-red dialog title bands. ScreenChrome titles and the
  exploration header sit on mustard tape (`HudStyle.tape()`); hand-built panels use
  `HudStyle.panel()`. The Grit autoload gives any big label (font size 24+) the title
  font and drops long or two-line buttons to the bold body font so they stay readable.
- **Battle UI layer:** `BattleUIController` is a CanvasLayer, so the HUD stays put
  while the battle camera shakes; BattleFX (layer 20) draws over it.
- Colours and fonts live in `ui/HudStyle.gd`; the project-wide theme is generated
  by `tools/build_default_theme.gd` (re-run it after changing colours).
- **Grit:** `scripts/autoload/Grit.gd` lays `assets/Images/ui/grit.png` (made by
  `tools/art/make_grit.py`) over every screen and tints background pictures
  (`assets/Images/backgrounds/`) a dingy purple-grey. Settings > Look > Grit overlay
  turns both off. Hand-made grime, stickers or tape art can replace the PNG.

## Generated inspiration art (placeholders)

`tools/art/make_inspiration_art.py` writes vector placeholder pieces for the
exploration props and field items. They use the sizes and anchors above (base
on the bottom edge, centred). `node tools/art/render_svgs.js` turns them into
PNGs:

| Source (SVG) | Used by the game (PNG) |
|---|---|
| `art/inspiration/exploration/props/*.svg` | `assets/Images/explore/props/*.png`: chest (closed / open / secret), campfire (lit / out), door, tangle (shortcut), ledge (one-way), stairs, herbs (fresh / picked), elite (calm / alert), guardian, exit |

Hand-drawn so far: door, chest and chest_open (chest_secret uses the closed chest until its own drawing). Full-size originals go in `art_source/explore/props/`.
| `art/inspiration/exploration/items/*.svg` | `assets/Images/explore/items/*.png`: Homeward Thread, Waystone |

They are a starting point for mood and readability, not the final style. To
replace one, drop a hand-drawn PNG with the **same name** into
`assets/Images/explore/...`; the first-person view picks it up and keeps
drawing the blockout shapes for anything that has no PNG. Run
`render_svgs.js --sheet out.png` for a contact sheet of every piece.

### Location art: walls, ground and backdrop

`tools/art/make_location_art.py` writes three pieces per exploration location
(goblin_forest, troll_caves, orc_plains, fairy_circles) into
`art/inspiration/exploration/<location>/`; `render_svgs.js` renders them to
`assets/Images/explore/<location>/`:

| File | Size | Notes |
|---|---|---|
| `wall.png` | 1024x600 | One wall face, seen straight on. Must tile left to right; the view stretches it onto side walls in perspective. |
| `ground.png` | 512x512 | One floor tile seen from above. The bottom edge is the side nearest the player; must tile top to bottom. |
| `backdrop.png` | 1640x470 | Sky or ceiling over the corridor, drawn over the top half of the view. |
| `canopy.png` | 1200x470, transparent | Optional. Hangs over the top of every wall: leaves at the top, vines hanging below, nothing behind them. Drawn at the wall's width and 60% of its height, starting 20% above the wall's top (`CANOPY_ABOVE`, `CANOPY_H` in `FirstPersonView.gd`), so it pokes above the wall and drapes a third of the way down; bent in perspective along side walls. The same art also roofs the corridor: one row per depth, repeated across the view (alternate rows shifted half a tile), so the backdrop only shows through gaps in the leaves. Must tile left to right. |

The view draws each with mipmaps and 16x anisotropic filtering (which keeps side walls sharp where perspective squeezes them sideways) (`mipmaps/generate=true` in the `.import`
file; keep it on for hand-drawn replacements). A location with no PNG falls
back to the flat blockout colours.

Battles in an explored area reuse the same art as their background
(`scenes/battle/visuals/AreaBackdrop.gd`): `backdrop.png` fills the sky above
the horizon (60% down the screen, cropped to cover, never squashed) and
`ground.png` is tiled in perspective below it, with fog at the horizon. If the area has a `wall.png`, it stands along the horizon behind the enemies (62% of the screen tall, repeated, a little hazy), and a `canopy.png` hangs over the top of the screen in two rows. So
`ground.png` must tile left to right too, and `backdrop.png` should keep its
interest in the middle (the sides can be cropped). The Tower keeps
`backgrounds/WaveBackground.png` until it gets its own.

### Area props and Elites in exploration

Props are shared by every area, but an area can have its own version of any
of them: put it at `assets/Images/explore/<location>/props/<name>.png` (same
names as `assets/Images/explore/props/`). The first one is the floor
guardian, `goblin_forest/props/guardian.png`, drawn in the shadow style (dark
fill, black lines, glowing eyes); it stands on the stairs at 37% of the
corridor's width, its feet a little below the top step.

Elites on the map are who they'll be in the fight: each gets a race and class
when the floor starts, and the view shows that class in the shadow style. The file is
`assets/Images/explore/elites/<race>/<file>.png`, named like the battle art:

| Goblin class | File |
|---|---|
| Minion | `elites/goblin/minion.png` |
| Brute, Guard | `elites/goblin/brute.png` |
| Mage | `elites/goblin/mage.png` |
| Hexer, Shaman | `elites/goblin/hexer.png` |

All four goblin Elites are drawn. Any size works: the view stands each
Elite as tall as its battle art would be (the battle Brute's 215 px = about
two-thirds of the corridor's width). Full-size originals are kept in
`art_source/explore/`; the game copies are 640 px tall. A class with no
shadow version yet shows its battle art, darkened.

Eyes glow above the darkness: each drawing's eye positions and colour are in
`data/lighting.json` "eyes", keyed by the file (e.g. `elites/goblin/brute`),
as fractions of the image. A new drawing needs an entry there to glow.

### Light

Godot's 2D lights sit on top of this art (`data/lighting.json`, per area):

- **Exploration** (`scenes/explore/ExploreLighting.gd`): the view is drawn in
  its own SubViewport, so the darkening never reaches the HUD. The area's
  `ambient` colour multiplies the whole view, then a flickering lantern lights
  the floor in front of you. Campfires, herbs, the Guardian and Elites' eyes
  glow (`props`). Fireflies (`motes`) and shafts of light through the canopy
  (`shafts`) are added on top.
- **Battle** (`scenes/battle/visuals/BattleLighting.gd`): the same idea for
  the battle world (the HUD and effects are on their own layers, unlit). A
  soft light falls from above, a boss gets a halo on the scenery behind it,
  and the area's shafts and motes drift behind the enemies.

Lights add colour in proportion to the art's own colour, so dark art takes
light weakly. Draw at normal brightness; the ambient does the darkening.
Turn it all off with `"enabled": false`.

## Characters: the layered ("paper doll") system

Goal: player characters, shopkeepers and **every generated NPC adventurer**
get an illustration built from shared parts - so a new world's Guild is full
of unique-looking people, feeding the living-world feel.

### Layer stack (back to front)

1. Back hair
2. Behind-body race parts (tails, wings)
3. **Body** - one shared pose, per body type and shape (skin)
4. Outfit or armor (per class)
5. Face (eyes)
6. Front race parts (ears, horns, scales, fangs)
7. Front hair
8. Weapon / held items
9. Line art for each part, on top, never recoloured

**Rule:** the head sits at the same position, size and angle in every pose.
Then hairstyles, ears, horns and eyes are drawn once and fit every class and
shopkeeper; only bodies and outfits are drawn per pose.

### Appearance records (character creation and the NPC generator)

A character's look is a small record that the player picks in character
creation and the NPC generator rolls for every adventurer:

| Field | Options | Drawn or recoloured |
|---|---|---|
| Body type | 2 (A and B) | drawn |
| Body shape | 3 (slim, average, heavy) per body type | drawn |
| Skin tone | 5 (per race: fur for Ursari and Lycan, scale tints for Drakoan, smoke tints for Djinn) | recoloured (palette) |
| Hairstyle | 5, each a front and a back layer | drawn |
| Hair colour | 8 | recoloured (palette) |
| Eye shape | 5 | drawn |
| Eye colour | 8 | recoloured (palette) |

That's 2 x 3 x 5 x 5 x 8 x 5 x 8 = **48,000 looks per race**, x 10 playable
races (Hume, Ursari, Lycan, Felis, Kitsune, Elvarian, Durgar, Drakoan, Djinn,
Dhampyr) = 480,000, before class outfits. Skin, hair and eye colours cost no
drawing: they're colour ramps on greyscale art, so a palette can grow later
without touching the files.

Race parts (ears, tails, horns, muzzles, scales, smoke) sit on top and take
the skin or hair colour; every member of a race has them.

**Why the head never moves:** both body types and all three shapes keep the
head at the same position, size and angle. Then the 5 hairstyles and 5 eye
shapes are drawn once and fit every body. Only bodies and outfits multiply.

### Colour

- Recolourable parts (skin, hair, eyes, cloth) are painted in **greyscale with
  full shading**; the game applies a colour ramp (gradient map). Krita's
  Gradient Map filter previews this while drawing.
- Outfits with several colourable parts: one greyscale shading layer plus a
  **mask** in flat colours - red = main cloth, green = secondary
  (cloth/leather), blue = trim/metal. Parts that never change colour (gold,
  gems) go on an uncoloured detail layer.
- Palettes (skin tones, hair, eyes, cloth) live in a data file; more can be
  added without redrawing.

### What to draw (customizer)

| Asset | Files | Notes |
|---|---|---|
| Bodies | 2 types x 3 shapes = **6** | greyscale skin shading + line art; one shared standing pose |
| Hairstyles | 5 styles x front + back = **10** | greyscale; shared by both body types (the head doesn't move) |
| Eyes | **5** shapes | greyscale shading + an iris mask + line art each |
| Race parts | ~10 races x 1-3 parts | Hume needs none; drawn once, fit every body via the fixed head |
| Class outfits | 12 classes x 2 body types = **24** (see shapes below) | greyscale shade + colour mask + line art |
| Shopkeepers | 5 fixed designs (below) | not built from parts |

**Outfits and the three shapes.** Outfits must follow the body's silhouette,
so they multiply with shapes: 12 classes x 6 bodies = 72 outfit sets if every
shape gets its own. Two ways to keep it sane:

1. **Start with the average shape only** (24 outfits), and make slim and
   heavy a horizontal scale of the torso and outfit layers together (about
   -8% / +10%). Cheap, and fine at portrait size.
2. **Draw slim and heavy outfits later**, class by class, replacing the scaled
   version when one is ready (the compositor will prefer a drawn file over the scaled
   one).

Recommended order: the 6 bodies, then 5 hairstyles and 5 eyes (that alone
makes the customizer usable with a plain tunic outfit), then race parts, then
class outfits.

**Body frames by race:** start with the standard frame; Durgar (short and
wide) and Ursari (large) can be a scale of it at first, and get their own
frames later if the scale looks wrong.

### Shopkeepers

| Role | Race |
|---|---|
| Shop | Kitsune (fox demihuman) |
| Blacksmith | Durgar (dwarf) |
| Enchanter | Dhampyr (vampire) |
| Alchemist | Elvarian (elf) |
| Guild staff | Hume (human) or Felis (cat demihuman) |

### File naming

```
assets/characters/bodies/<a|b>/<slim|average|heavy>/shade.png | lines.png
assets/characters/outfits/<class>/<a|b>/<average|slim|heavy>/shade.png | mask.png | lines.png
assets/characters/hair/<style>/front.png | back.png        (front_lines.png / back_lines.png)
assets/characters/eyes/<shape>/shade.png | iris_mask.png | lines.png
assets/characters/races/<race>/ears_front.png | tail_back.png | ...
assets/characters/shopkeepers/<role>/...
```

Canvas: every character file is the same size with the same origin, so the
layers stack with no offsets (suggested 1024 x 1536, feet at the bottom
centre, the head's centre at a fixed point for every body).

## Later: the character compositor (not built yet)

A portrait component that stacks the layers, applies colour ramps and masks,
and reads an appearance record (body type, shape, skin tone, hairstyle, hair
colour, eye shape, eye colour, cloth colours). NPC adventurers would get a random appearance when
they're generated (race and class they already have), so every world's Guild
looks different. Placeholder shapes until the real PNGs land in the folders
above.
