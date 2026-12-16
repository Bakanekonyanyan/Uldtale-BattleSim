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
| Most Wasted (graffiti tag) | every display role: titles, location tape, names, commands, skill names, tags, damage numbers, banners |
| Barlow Condensed SemiBold / ExtraBold | body text (default theme), long status lines |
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
  pieces: torn panels with a purple top band, buttons and tabs in Most Wasted that turn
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

The view draws each with mipmaps (`mipmaps/generate=true` in the `.import`
file; keep it on for hand-drawn replacements). A location with no PNG falls
back to the flat blockout colours.

## Characters: the layered ("paper doll") system

Goal: player characters, shopkeepers and **every generated NPC adventurer**
get an illustration built from shared parts - so a new world's Guild is full
of unique-looking people, feeding the living-world feel.

### Layer stack (back to front)

1. Back hair
2. Behind-body race parts (tails, wings)
3. **Body** - base pose per class / shopkeeper, per gender (skin)
4. Outfit or armor
5. Face (eyes)
6. Front race parts (ears, horns, scales, fangs)
7. Front hair
8. Weapon / held items
9. Line art for each part, on top, never recoloured

**Rule:** the head sits at the same position, size and angle in every pose.
Then hairstyles, ears, horns and eyes are drawn once and fit every class and
shopkeeper; only bodies and outfits are drawn per pose.

### Appearance records (character creation and the NPC generator)

A character's look is a small record: race, sex, build, height, face shape,
eye shape, mouth, hairstyle, and skin / hair / eye colours. Players pick these
in character creation; an NPC generator rolls them. The race sketch tool
(`tools/art/make_race_art.py`) already works this way and is the reference
for the parts lists:

| Field | Options (drafts) |
|---|---|
| Race frame | per race and sex: width, height, limb thickness (Durgar short and wide, Ursari huge, Elvarian and Dhampyr tall and thin, Felis and Kitsune small) |
| Build | slim, average, athletic, heavy |
| Height | short, average, tall (on top of the race frame) |
| Face shape | oval, narrow, square, round, long, heart (not for muzzled races) |
| Eye shape | almond, round, narrow, upturned, droopy |
| Hairstyle | shaved, crop, undercut, spiky, slick, mohawk, topknot, bob, ponytail, long, bangs + long, braid, side braids (front + back layers) |
| Colours | per-race lists of skin (or fur), hair and eye colours |

Beast races (Ursari, Lycan) use fur colour instead of skin and hair. Each race
keeps fixed race parts (ears, tails, horns, muzzle, scales, smoke) that every
member has. Sketches: `art_source/races/sketches/` (`race_sheet.png` shows
male and female of each race; `npc_sheet.png` shows 16 randomly rolled NPCs).

### Class outfits and poses (anime/manga direction)

Hero art uses an anime/manga face: big glossy eyes with two highlights, thin
high brows, a small nose tick, a small mouth and a pointed chin. Muzzled races
(Ursari, Lycan) keep their animal heads. Second-pass proportions, set in
`make_race_art.py` (`HEAD_SCALE`, `HAND_SIZE`, `FOOT_L`): heads about 15%
bigger, hands and feet slightly oversized. Limbs stay angular and the race
frames still vary height and bulk.

Hero line art goes through `tools/art/anime_style.py`; the enemy sketches keep
their blocky, straight-sided style. The layer gives smooth curved flesh
(Catmull-Rom outlines), slender tapered limbs with soft elbows and knees, anime
hands (separate fingers, or a rounded fist with crease lines) and smooth feet.
Cloth, hair and armour keep their sharp tips but their edges bow gently. Ink is
about two thirds the enemy weight, the cel shade is tighter, hatching is
sparse, and the hair has a shine band.

References:
- **Armour:** Dungeon Meshi and Goblin Slayer for practical layering
  (quilted gambeson, then mail, then plate, with straps, belts, pouches,
  bedrolls and mismatched scavenged pieces). Etrian Odyssey and Log Horizon
  for the bigger, cleaner class silhouettes (large pauldrons, capes, coats).
- **Poses:** Gachiakuta, My Hero Academia, Bleach and Naruto. Each pose has a
  clear line of action, weight thrown onto one leg, a foreshortened hand
  toward the viewer, and cloth and hair trailing the motion. Effect shapes do
  the staging: slash arcs, speed lines, impact bursts, rune circles.

Each class has one signature pose (a skeleton in the 600x800 base space that
the race frame rescales) and an outfit built from layered pieces. Because both
sit on the race skeleton, any class fits any race and sex. The race shown for
each class is only an example.

| Class | Pose | Armour / outfit | Weapon |
|---|---|---|---|
| Paladin | shield-first charge, sword cocked back | full plate over a padded coat, mail skirt, plate skirt, sun breastplate, cape | sword + kite shield |
| Samurai | lunge follow-through after the cut | laced lamellar chest + skirt, sode, haori trailing | katana, scabbard pulled back |
| Berserker | arched wind-up, axe overhead, roaring | mail scrap, harness, spiked pauldron on straps, fur, bandages | great axe |
| Monk | straight punch at the viewer (huge fist) | sleeveless gi, forearm guards, knee pads, beads | fists |
| Shinobi | the ninja run, arms trailing | padded vest with pouches, plated forehead guard, holster, shin guards, scarf | kunai |
| Myrmidon | greatsword planted, hands on the guard | gambeson, mail, strapped breastplate, plate skirt, pouches, bedroll, iron gauntlet | greatsword, spear on the back |
| Druid | staff out, hand thrown up in a leaf whirl | leaf tunic, laced bark bodice, bark pauldron, leaf cape | leafy staff |
| Cleric | relic raised in light, mace low | quilted sleeves, mail hauberk, sun surcoat, gilded pauldrons, chained prayer book | mace + relic |
| Kannagi | kagura dance turn, leg lifted | white haori with wide sleeves, chest guard, red hakama, bell cord | gohei + talismans |
| Elementalist | casting at the viewer through a rune circle | patched long coat, goggles, satchel | the four elements |
| Beastmaster | javelin throw, free hand sighting | hide, bone-strip chest piece, skull pauldron, pelt cape, charms | spear |
| Necromancer | calm, palm-up flame, tome on a chain | dark long coat with silver trim, spiked pauldron | tome + flame |

Sketches: `art_source/classes/sketches` (generator:
`tools/art/make_class_art.py`). They are paint-over bases, not game art.

### Hero figures (rebuilt base, supersedes the race and class sketches)

`tools/art/anime_hero.py` draws every player figure from one anime mannequin,
built on the uploaded base template (about 7.5 heads for women, 7.7 for men,
chin at 1 head, shoulders at 1.35, crotch at 3.5 to 3.7, knees at 5.1).
`tools/art/make_hero_sheets.py` writes the sheets into `art_source/heroes/`:

| Folder | What is in it |
|---|---|
| `template/` | Female and male base, with construction guides (joint circles, head cross, spine) and clean |
| `bodies/` | Body types derived from the base. Female: classic, full figure, athletic, tall and thin, petite. Male: very lean through very muscular (12, from the reference chart) |
| `races/` | Male and female of all 10 races |
| `eyes/` | 12 eye styles: shonen, shoujo, sharp, tareme, tsurime, sleepy, sanpaku, round, fox, fierce, elegant, gentle |
| `hair/` | 16 female and 16 male hair styles |
| `npcs/` | Random appearance records, the way an NPC generator would roll them |
| `poses/` | The pose library on the mannequin, with guides |

Beast races split by sex (Ursari, Lycan, Felis, Kitsune, Drakoan):

- **Male:** the animal is dominant. Full animal head, fur or scales over the
  whole body, a lighter belly patch, paws and claws, and a tail.
- **Female:** a human anime face with animal ears, animal eyes and a tail. Fur
  or scales cover only the arm from mid upper arm to the hand and the leg from
  mid thigh to the foot, with a tufted edge where the fur starts.

How it works:

- A body type is a set of half-widths (neck, shoulders, chest, waist, hips,
  thigh, calf, arms, hands, feet) in head units, plus height in heads.
  Races scale widths and height on top of the body type.
- Poses are forward kinematics: each limb is an absolute angle (0 is straight
  down). A pose is a small dict, so adding one is a line in `POSES`.
- Rendering follows the style references (Gachiakuta, Dungeon Meshi): thin,
  even ink; parts of one mass (legs, torso, neck and arms at the sides; the
  locks of one hair layer; a beast head) merge into one silhouette with a
  single outline, and thin interior lines (strands, kneecaps, elbows, neck
  muscles, finger gaps) do the rest. Shadows lean cool violet, and a faint
  paper grain with soft watercolour blotching sits over the fills. Limbs have
  different inner and outer contours (deltoid, biceps, forearm swell, inner
  knee, high outer calf and low inner calf).
- Faces follow the references too: a fully round iris with a dark ring, a
  small pupil and one small highlight; a heavy tapered upper lid with an
  outer flick and a thin partial lower lid; Gachiakuta-style under-eye lines
  on the tired and fierce styles; a shadow-side nose stroke; a small mouth
  with a lower-lip tick; soft round Dungeon Meshi blush on the gentle styles;
  and a hard shadow cast by the fringe onto the forehead. Outlines are drawn
  twice with a small down-right nudge so the ink is heavier on the shadow side.
- Faces are built from a face shape, eye style, brow, mouth and ears.
  Hair is a list of drawing ops (locks, masses, tails, buns, braids, curls).
- Regenerate:

  ```bash
  python3 tools/art/make_hero_sheets.py OUT
  ```

  then render each folder with `node tools/art/render_enemy_art.js OUT/<set> --scale 2`,
  then build the contact sheets with `python3 tools/art/make_hero_sheets.py OUT --sheet`.

These are paint-over bases for Krita, not game art. The older
`art_source/races/` and `art_source/classes/` sketches use the previous body
and are kept only for reference; class outfits will be redrawn on this body.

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

### What to draw

| Asset | Count |
|---|---|
| Class bodies + outfits | 12 classes x 2 genders = 24 (shade + mask + line art each) |
| Shopkeepers | 5 fixed designs (below) |
| Race parts | ~10 races x 1-3 parts (Hume needs none) |
| Hairstyles | 3-4 per gender, front + back |
| Eyes | 1-2 shapes |

**Body frames:** start with the standard frame; add a short frame (Durgar)
and a large frame (Ursari) later rather than drawing per race.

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
assets/characters/poses/<class or shopkeeper>/<gender>/body.png | outfit_shade.png | outfit_mask.png | lines.png
assets/characters/races/<race>/ears_front.png | tail_back.png | ...
assets/characters/hair/<style>/<gender>/front.png | back.png
assets/characters/eyes/<shape>.png
```

## Later: the character compositor (not built yet)

A portrait component that stacks the layers, applies colour ramps and masks,
and reads an appearance record (gender, body frame, hairstyle, skin / hair /
eye / cloth colours). NPC adventurers would get a random appearance when
they're generated (race and class they already have), so every world's Guild
looks different. Placeholder shapes until the real PNGs land in the folders
above.
