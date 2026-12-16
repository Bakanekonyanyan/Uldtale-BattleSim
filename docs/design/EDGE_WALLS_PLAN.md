# Edge walls: plan (Phases 1-3 built)

Etrian Odyssey's mazes have thin walls drawn on the **edges between tiles**: a
corridor is one tile wide, and a wall costs no floor space. Ours has **tile
walls**: a wall is a whole tile ('w' on your map, `WALL` in `FloorGen`). This is
the plan for moving to edge walls. It touches the generator, movement, the
first-person view, the map, handmade floors and the map trade, so it goes in
phases, and the game stays playable after each one.

## Where we are

- `FloorGen.generate()` carves a maze on odd cells of an odd-sized tile grid, then
  adds loops and 3x3 clearings. Floors are 15 to 31 tiles across.
- Doors, shortcuts, hidden passages and one-way ledges are **tiles**
  (`f.doors`, `f.shortcuts`, `f.secret_doors`, `f.one_ways` keyed by cell).
- Everything asks one question: "is this tile open?" (`FloorGen.is_path`,
  `MapManager.looks_open` / `can_walk` / `can_step`). Call sites: FloorGen about
  40, MapManager 15, ExploreScene 4, FirstPersonView 1 (through its query
  callbacks), MapView 1; tests about 40.
- The map stores walls as paint ('w'/'W') per tile; fog (`seen`) is per tile.
- Handmade floors are rows of characters where `#` is a wall tile, edited on a
  tile grid in the content manager.

## The key idea: edges are a superset

An edge model can hold everything the tile model can: a "solid" tile is a tile
that is not walkable, and the walls you see are the edges between an open tile
and a solid one. So we can switch the *engine* to edges first while every floor
still looks and plays exactly as now, and only then start generating thin-walled
mazes. Nothing has to change at once.

Data: per floor, `f.walls` is a PackedByteArray with one byte per tile holding 4
bits (N, E, S, W). Both sides of an edge are kept in step by the helpers below.
Things on edges use an edge key: the tile and side, normalised to the N or W
side of a tile (`"x,y,N"`), so each edge has one key.

New helpers (FloorGen / MapManager):
- `wall_between(f, a, dir)` and `can_cross(f, a, dir)`: the one movement
  question everything asks. It covers solid tiles, edge walls, closed doors,
  uncleared shortcuts, unfound hidden passages and ledges.
- `edge_key(a, dir)` / `parse_edge(key)`.

## Phases

**Phase 1: one movement question (no visible change).**
Route every "can I go from a to b" and "can I see past here" through
`can_cross`. Tile walls produce edges automatically, so all current floors play
the same. Smoke checks prove it: same reachability, same `reveal` results, same
elite routes, for a sample of seeds. *Size: medium. Risk: low.*

**Phase 2: the first-person view draws edges.**
`FirstPersonView` asks "is there a wall on this side of this tile" instead of
"is the next tile open". A thin wall and a solid tile draw the same face, so
tile floors still look the same. Doors, shortcuts and hidden passages draw on
the edge they sit on. *Size: medium (426 lines, mostly the side/ahead logic).*

**Phase 3: edges on your map.** (built: see Done)
- The map gets an edge layer: `m.edges`, 2 characters per tile (its N and W
  edge): `.` blank, `w` wall, `d` door, `s` shortcut, `o` one-way (with a
  direction), plus `W`/`D` for edges copied from a bought map.
- MapView draws edges as thick lines on tile borders, and doors as gaps with a
  bar. Solid tiles still draw filled.
- New **Wall** brush behaviour: when the pen is near a tile border it lays an
  edge, not a tile (as in EO, where you draw walls on the lines). Line and Box
  lay edges along the tiles' outer borders: a Box is a room with walls round it.
  Right button erases edges the same way.
- Auto-walls draws the edges you have seen, not whole tiles.
- Undo, the eyedropper, the map trade (secrets stay hidden) and completion take
  the edge layer into account.
*Size: medium-large. This phase is where it starts to feel like EO.*

**Phase 4: thin-walled mazes.**
A second generator mode, `"walls": "edge"` per location in
`data/exploration.json`: a backtracker over tiles that removes edges, loops by
removing more edges, clearings by opening every edge inside a block. Floors get
about half as wide for the same walk (a 31-tile maze becomes about 15 tiles).
Doors, shortcuts, hidden passages and one-way ledges become edge objects (a door
in a wall, a ledge you drop over). Feature placement keeps today's rules (dead
ends for chests, distance for the stairs, no feature next to another).
Locations can stay `"tile"`: a forest of thickets may read better with tile
walls, and a built dungeon with edge walls.
*Size: large. Balance: floor sizes, step counts and danger rates need a pass.*

**Phase 5: handmade floors and the content manager.**
A handmade format that can hold edges: rows at double resolution, where wall
characters sit between tiles (`+-+` style), with the old `#` format still read.
The grid editor gets an edge mode: click a border to toggle a wall, and doors,
ledges and shortcuts can be placed on borders. `check_rows` learns edges.
*Size: medium-large.*

**Phase 6: saves and the trade.**
A layout version on each map record. When a floor's layout changes (any
location switched to edge walls in Phase 4), old maps of that floor no longer
fit and are reset, and the Guild's copies of it are dropped. Tile-wall
locations keep their maps. A news line in town can explain the change.
*Size: small.*

## Decided

- **Edge walls everywhere**, with solid tiles kept as an obstacle (thickets,
  boulders, pillars) so a place can still have character.
- **Existing worlds change**: maps of floors whose layout changes are reset
  (Phase 6), with a town news line to explain it.
- **Doors, shortcuts, hidden passages and ledges move onto edges.**
- **The Warchief's Hollow is converted** to edges.
- Walls are drawn with a separate **Edge tool** that snaps to grid lines; Pen,
  Fill and colours keep painting tiles; Box draws a walled room. Auto-path on,
  auto-walls off by default.

## Done

**Phase 1 (built).** `FloorGen.walls(f)` builds the wall bits from the grid
(cached on the floor); `wall_between`, `can_cross` and `open_tile` are the
ground rules. `MapManager.can_pass` / `blocked_by` (you: walls, uncleared
shortcuts, ledges, with the reason for the message) and `sees_wall` (the view:
walls plus what looks like one). Your steps, Elites, the Stalker's pathing and
`reveal` all go through them. Smoke checks compare the edge rules with the old
tile rules on every location (2 worlds, floors 1, 5 and 12, including the
handmade floor).

**Phase 2 (built).** `FirstPersonView` asks `wall(tile, side)` instead of "is
the next tile open". Every exploration screenshot (generated floors, the
handmade floor, a fairy-circle floor) is pixel-identical to before.

**Phase 3 (built).** Your map has an edge layer, `m.edges`: one slot per tile
corner point ((w+1) x (h+1)), 2 characters each (that point's north and west
line), `.` / `w` / `W` (bought). `MapManager.edge_slot / edge_at / set_edge /
has_edge_wall`.
- **Edge tool** (key 2): the side of the tile nearest the mouse lights up; click
  or drag to draw walls on the lines, right button erases. Works on the minimap.
- **Box + Wall paint** walls a room in (the lines round it, tiles untouched);
  right-drag takes them away. Pen, Line and Fill with Wall still paint solid
  tiles (obstacles).
- **Fill** stops at walls on the lines; the **eraser** clears a tile's lines.
- **Auto-walls** draws the walls round the tiles you look along on the lines,
  instead of painting wall tiles.
- Undo, the map trade (sold maps keep your lines, never next to secret tiles;
  bought ones arrive as `W`) and Guild surveys (which now draw lines) carry it.
- Old maps keep the wall tiles they have; new walls go on the lines.
- Tool keys: 1 Pen, 2 Edge, 3 Line, 4 Box, 5 Fill, 6 Note, 7 Pick.

Still tile-based until Phase 4: doors, shortcuts, hidden passages and ledges
are tile objects; `reveal` marks the side tiles seen without checking walls;
the generator and the Guild surveys work on the grid.

## Questions we settled (kept for reference)

1. **Which places get edge walls?** All of them, or built places (caves, ruins)
   on edges and forests on tile walls?
2. **Can existing worlds change?** Switching a location to edge walls changes
   its floors in every world, so maps already drawn of those floors (and the
   Guild's copies) are reset. The alternative is edge walls only for worlds made
   after the change. That is safer, but means two kinds of floor for the same
   place.
3. **Doors and the rest:** move them to edges (EO style: a door is in a wall)
   or keep them as tiles in edge mazes? I suggest edges.
4. **Handmade floors:** convert The Warchief's Hollow to edges, or keep it as tile walls?

## Suggested order

Phases 1 and 2 first, in one go. They change nothing you can see, which makes
them safe to land and check. Then Phase 3 (the map), which works for tile floors too.
Then decide on the questions above before Phase 4.
