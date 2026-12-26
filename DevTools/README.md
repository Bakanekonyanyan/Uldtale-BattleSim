# Uldtale content manager

A desktop editor for the game's data files (`data/**/*.json`): forms with dropdowns
instead of raw JSON, plus (Phase 2/3) validation and buttons that run the Godot tests.

```bash
python DevTools/content_manager.py
```

Needs Python 3.9+ with Tkinter (the python.org Windows installer includes it). It opens
the project it lives in; **Change...** points it at another checkout.

## Using it
- The sidebar lists every data file ("section"), grouped by what it's for: Heroes,
  Combat & Enemies, Items & Gear, Town Services, Expeditions, Progression & Economy,
  Living World and Game Text. Type in **Filter** to find one. **Start here** opens an
  overview of every section.
- Each section starts with a short guide (**What it is** / **Edit this to**); **Hide
  guide** turns the guides off everywhere.
- Pick an entry in the list, edit on the right; edits apply immediately in memory and
  the section gets a `*` in the sidebar.
- **Save all** (Ctrl+S) writes only the files you changed, and only the lines you
  changed (hand formatting is kept). The previous version goes to `DevTools/backups/`.
- **New** asks for the group (e.g. armor type and slot), a name and an id; the entry
  starts from the schema defaults. **Duplicate** starts from the selected entry.
- Dropdown values come from the game itself: GDScript enums (skill types, status
  effects, damage types...) and ids from the other files (skills, materials, classes...).
  A value that isn't known is kept and flagged, never silently dropped.
- Optional fields have a checkbox; unticking removes the key from the entry.
- Fields the schema doesn't know about are shown under "Other fields" and kept as-is.
- **Rename** changes only the id; other files that refer to it are not updated
  (Validate lists them).

## Validate
**Validate** checks every file at once and lists problems at the bottom; double-click
one to jump to the entry and field. It also runs automatically after each save.
- **Errors**: the game will misbehave. Unknown ids (a recipe ingredient that isn't a
  material, a class skill that doesn't exist), wrong types, out-of-range numbers,
  duplicate item ids, armor filed under the wrong slot, Blacksmith tables missing a
  rarity, and so on.
- **Warnings**: probably a mistake (missing keys the game defaults, a weapon with no
  damage type).
- **Notes** (hidden unless "Show notes" is ticked): content nothing uses yet.

`tests/validate_content.tscn` does the same from inside Godot: it builds every item,
skill, class, enemy group, recipe and bounty board through the real game code.
Run it from the Tests buttons, or `godot --headless res://tests/validate_content.tscn`.

## Running the game's tests
The toolbar buttons run headless Godot in the background. Output streams into the
**Godot output** tab and **Stop** cancels. Unsaved edits are saved first, so the tests
always see what's on screen.

| Button | Runs | Shows |
|---|---|---|
| Validate in Godot | `tests/validate_content.tscn` | errors added to Problems (marked "godot") |
| Smoke test | `tests/battle_smoke_test.tscn` | "N passed, M failed" and the failing checks |
| Balance sim... | `tests/balance_sim.tscn -- tool ...` | per-class floor clear rates in the **Balance sim** tab |

- **Finding Godot:** the first run looks for Godot 4 automatically: the `GODOT`
  environment variable, PATH, Program Files / AppData / Downloads / Desktop, Steam,
  Scoop (Windows); /Applications (macOS). If it can't find it, it asks once and
  remembers. **Godot...** changes it. On Windows pick the `*_console.exe` build if
  you have it.
- **Fresh checkout:** on a fresh checkout it first runs a one-time import
  (`--editor --quit`).
- **Balance sim options:** classes, location, play style (set-up, damage-only, or
  the best of both), potions carried, runs per class and floor. Each run is saved in
  `DevTools/sim_history/`, which stays on this computer and is git-ignored.
- **Comparing sim runs:** after a run, the tab selects it next to the previous run
  with the same options. Select any two runs to compare them. Changes smaller than
  the noise band are grey. The band is about 141/sqrt(runs) points: ±12 at 150 runs,
  ±6 at 500. Raise **Runs per class** to see smaller effects.
- **From the command line**, `tests/balance_sim.tscn -- tool` also takes
  `--archetype=Brute` (every regular enemy uses that archetype) and `--deaths=1`
  (prints `SIM DEATHS|class|style|{wave: count}`, where runs died), which help when
  tuning the **Enemy Archetypes** tab.

## Adding or changing fields
Each data file has a schema in `DevTools/schemas/<name>.json`; the format is documented at
the top of `DevTools/cm/schema.py`. A new data file only needs a new schema file. A new
GDScript enum used for dropdowns is registered in `GD_ENUMS` in `DevTools/cm/enums.py`.

## Where used, undo, review before saving
- **Where used:** the top of an entry's form says how often it's used ("Used in 14
  places"); click it for the list (Where used tab at the bottom), double-click a row
  to open that entry. Covers every file the content manager knows (not GDScript).
- **Rename** offers to update every reference too; **Delete** warns while an entry is
  still used.
- **Undo / Redo** (toolbar, Ctrl+Z / Ctrl+Y): every edit, create, rename and delete.
  Typing in one field is a single step. Text boxes keep their own Ctrl+Z.
- **Save all** first lists every value that will change, per file (Save / Cancel).
  Untick "Review changes before every save" to skip it.

## Table view
Sections with a list of entries (Skills, Weapons, Armors, Materials, Consumables...)
have **▦ Table view** at the top: one row per entry, one column per simple field.
- Click a header to sort (again to reverse); numbers sort as numbers.
- Double-click a cell to edit it: Enter saves, Esc cancels, Tab moves to the next
  column. Dropdown columns only take known values; numbers keep their min/max.
- True/false cells toggle on double-click; clearing an optional cell removes it.
- Double-click an id to open that entry in the form; **☰ Form view** goes back.
- Lists, maps and effects stay in the form view (the table says which).
- **Bulk edit:** select rows (Ctrl/Shift-click, Ctrl+A for every row shown - use
  Search to narrow first), then **Bulk edit N selected...**: pick a column and an
  operation - numbers: set, add, scale by %; text: set, find & replace; dropdowns
  and true/false: set; optional fields: clear. Every before -> after is listed
  first; results that break a field's rules (above max, unknown value) are skipped
  and say why. Applying is one undo step.
Every edit is undoable (Ctrl+Z) and shows in the review before saving.

## Previews
Some sections show what their numbers mean in play, above the form (they follow your
unsaved edits; **Hide preview** turns them off):
- **Skills:** strength vs a basic attack (and for AoE, against 3 enemies), status
  chances, heal / buff sizes, how its power compares with similar skills, and its
  MP/SP cost for a hero at levels 1-30 (Combat > rhythm).
- **Affixes:** stat bonus, on-hit chance and crit/dodge ranges by item level, what
  each rarity rolls, and sample item names.
- **Progression:** the enemy and boss floor curves as a chart, and the XP table.

The formulas live in `DevTools/cm/formulas.py` (each names the GDScript it mirrors).

## Editors for nested data
Nothing in the data files needs hand-written JSON any more. Beyond the plain fields,
a form can show:
- **Maps** (key -> value rows, e.g. a background's attribute bonuses) with **+ Add row**.
- **Lists** (numbers, words or lines of text) with **+ Add**, reorder and remove;
  long number lists (floor curves) are laid out in a grid, and `[min, max]` pairs
  show as two labelled boxes. Some lists also take a single value (a weapon's
  attribute bonus, a bounty's count): one item saves back as a plain number.
- **Effect lists** (talents, thresholds): pick the effect type, and the form shows
  that type's fields; add, reorder, remove or switch an effect's type.
- **Nested groups as their own sections**: things like personality archetypes,
  drives and flaws, duo techs, commission shops, rumour types, weapon families and
  memory kinds are listed in the entry list, so New / Duplicate / Rename / Delete
  work on them.
- **Optional settings you tick on** (personality mods, omen and boon effects).
  Multipliers start at 1.0 (no change) when ticked.
- `_doc` / `_comment` notes in a file show as read-only **Notes in the file**.

Field types are documented at the top of `DevTools/cm/schema.py`; the shared effect
definitions are in `DevTools/schemas/shared/effects.json`.

## Gear affixes
**Items & Gear > Affixes** (`data/affixes.json`) holds what used to be hard-coded in
`RarityGenerator.gd` and `EquipmentNamer.gd`: how many stat bonuses each rarity rolls
and how big, the on-hit status pool, the name words, and the gods behind the
"of ..." suffixes. Stat affixes must be one of the 10 attributes; status affixes any
StatusEffect (weapons inflict it on hit). Secondary affixes (crit chance, dodge; also
allowed: accuracy, spell_ward, toughness, armor_penetration) are small fractions; each
rarity's secondary_chance decides how often one rolls. The gods are fixed by the lore:
their section is edit-only (a section's "locked" setting turns off New / Duplicate /
Rename / Delete). `res://tests/affix_check.tscn` prints a
fixed, seeded set of generated gear - run it before and after a change to compare.

## Handmade floors
**Expeditions > Handmade Floors** (`data/explore_floors.json`) draws exploration floors
by hand. Each one replaces the generated floor for its location and floor, in every
world (good for boss floors and set pieces).
- Floors have **edge walls** (Etrian style: walls on the lines between tiles). The palette
  has **Tiles** (ground, solid obstacle, entrance, stairs, chests, Elites...) and **Lines**
  (wall, open, door, shortcut, hidden passage, ledge). A tile brush paints the tile under
  the mouse; a line brush paints the side of the tile nearest the mouse (the hover text
  says which). Right-click clears: ground for a tile brush, no wall for a line brush.
  One brush stroke is one undo step. Painting a second entrance (S) or stairs (B) moves
  it. The rim always stays wall.
- **Width / Height** + **Resize** grows or shrinks the floor (new tiles are open ground);
  **New blank floor** starts over with an open walled room (untick **Edge walls** for
  the old format).
- Old floors drawn with wall tiles (`#`) still work and edit as before; **Convert to edge
  walls** turns one into the edge format tile for tile (wall tiles become solid tiles;
  doors, shortcuts, hidden passages and ledges move onto a side of their tile).
- Under the grid: size, walkable tiles, how far the stairs are, chests, Elites and how
  many steps each shortcut saves, then any problems. Errors (no way back past a ledge,
  stairs out of reach, ragged rows...) make the game generate that floor instead;
  warnings flag likely mistakes (a secret tile next to an open path, a ledge across a
  corridor). Validate runs the same checks (`cm/floorgrid.py`, mirrored in
  `FloorGen.check_rows`).
- Optional: **intro** (shown on arrival), **guardian_name** (the boss fight's name),
  **disabled** (keep it in the file, generate the floor instead).

Edge format (in the file): a floor of W x H tiles is 2H+1 rows of 2W+1 characters,
`+` on every corner, lines between corners, tiles in between:

```
+-+-+-+    line across:  - wall, space open, D door, T shortcut, H hidden passage, ^ v ledge
|S  |B|    line up/down: | wall, space open, D, T, H, > < ledge
+ +-+ +    tile: . ground, # solid, S B C F G, h secret ground, $ hidden chest, E P W X Elites
|. .D.|
+-+-+-+
```

A shortcut is cleared from its deeper side; a ledge's character is the way you may cross it.

Old format tiles: `#` wall, `.` path, `S` entrance, `B` stairs + guardian, `C` chest, `F` campfire,
`G` gathering spot, `D` door, `T` shortcut (a wall cleared from the deeper side),
`H` hidden passage, `h` secret path, `$` hidden chest, `E`/`P`/`W`/`X` Elite that stands
guard / patrols / wanders / chases, `^ > v <` one-way ledge (the way you may cross it).

## Sidebar groups and guides
The groups and guide text live in `DevTools/cm/catalog.py` (`CATEGORIES`, `GUIDES`). A
new data file shows up under **Other** until you add it there. A schema can also set
its own `"category"` and `"guide"` (`["what it is", "edit this to"]`).

## Tests
```bash
python -m unittest discover -s DevTools/tests -v
```
