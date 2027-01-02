"""Handmade exploration floors (data/explore_floors.json): the legends and the
rules a hand-drawn floor must follow, in the old tile format ('#' walls are
tiles) and the edge format (walls on the lines between tiles; see EDGE FORMAT
below). Mirrors FloorGen.check_rows / FloorGen.build_handmade in
scripts/exploration/FloorGen.gd.

    errors, warnings, stats = check(rows)
"""
from __future__ import annotations

# char -> (label, colour in the editor)
LEGEND = {
    "#": ("Wall", "#3a3326"),
    ".": ("Path", "#d9c79a"),
    "S": ("Entrance", "#7fd18a"),
    "B": ("Stairs + guardian", "#b061d0"),
    "C": ("Chest", "#e5c34a"),
    "F": ("Campfire", "#ff9a3c"),
    "G": ("Gathering spot", "#6fc46a"),
    "D": ("Door", "#b08050"),
    "T": ("Shortcut (wall)", "#8a7a3a"),
    "H": ("Hidden passage", "#5aa89a"),
    "h": ("Secret path", "#9fd3c7"),
    "$": ("Hidden chest", "#e8d27a"),
    "E": ("Elite: stands guard", "#e0503c"),
    "P": ("Elite: patrols", "#e0703c"),
    "W": ("Elite: wanders", "#d06a5a"),
    "X": ("Elite: chases", "#ff4a2c"),
    "^": ("Ledge: cross north", "#9fd3c7"),
    ">": ("Ledge: cross east", "#9fd3c7"),
    "v": ("Ledge: cross south", "#9fd3c7"),
    "<": ("Ledge: cross west", "#9fd3c7"),
}
LEDGES = {"^": 0, ">": 1, "v": 2, "<": 3}
DIRS = [(0, -1), (1, 0), (0, 1), (-1, 0)]
SECRET = set("Hh$")


def blank(w: int, h: int) -> list[str]:
    """A walled box with an entrance at the bottom and stairs at the top."""
    rows = []
    for y in range(h):
        if y in (0, h - 1):
            rows.append("#" * w)
        else:
            rows.append("#" + "." * (w - 2) + "#")
    mid = w // 2
    rows[h - 2] = rows[h - 2][:mid] + "S" + rows[h - 2][mid + 1:]
    rows[1] = rows[1][:mid] + "B" + rows[1][mid + 1:]
    return rows


def resize(rows: list[str], w: int, h: int) -> list[str]:
    """Grow or shrink, keeping the top-left; new space is wall, edges stay wall."""
    out = []
    for y in range(h):
        r = rows[y] if y < len(rows) else ""
        r = (r + "#" * w)[:w]
        if y in (0, h - 1):
            r = "#" * w
        else:
            r = "#" + r[1:w - 1] + "#"
        out.append(r)
    return out


def _walk(ch: str) -> bool:
    return ch not in "#T"


def check(rows) -> tuple[list[str], list[str], dict]:
    """(errors, warnings, stats). Errors stop the game using the floor (it falls
    back to a generated one); warnings are probably mistakes."""
    errors: list[str] = []
    warnings: list[str] = []
    stats: dict = {}
    if not isinstance(rows, list) or not all(isinstance(r, str) for r in rows):
        return ["should be a list of rows (text)"], [], {}
    if is_edge(rows):
        return check_edges(rows)
    if len(rows) < 3:
        return ["needs at least 3 rows"], [], {}
    h, w = len(rows), len(rows[0])
    for y, r in enumerate(rows):
        if len(r) != w:
            errors.append(f"row {y + 1} is {len(r)} wide, row 1 is {w}")
    if errors:
        return errors, warnings, stats
    counts: dict = {}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch not in LEGEND:
                errors.append(f"row {y + 1}, column {x + 1}: unknown tile '{ch}'")
            counts[ch] = counts.get(ch, 0) + 1
            if (y in (0, h - 1) or x in (0, w - 1)) and ch != "#":
                errors.append(f"row {y + 1}, column {x + 1}: the edge must be wall (#)")
    if counts.get("S", 0) != 1:
        errors.append(f"needs exactly one entrance (S), has {counts.get('S', 0)}")
    if counts.get("B", 0) != 1:
        errors.append(f"needs exactly one stairs + guardian (B), has {counts.get('B', 0)}")
    if errors:
        return errors, warnings, stats

    def at(x, y):
        return rows[y][x] if 0 <= x < w and 0 <= y < h else "#"

    def step_ok(a, b):
        k = DIRS.index((b[0] - a[0], b[1] - a[1]))
        for c in (a, b):
            ch = at(*c)
            if ch in LEDGES and (k + 2) % 4 == LEDGES[ch]:
                return False
        return True

    def bfs(src, back=False, secrets=True):
        seen = {src: 0}
        queue = [src]
        while queue:
            c = queue.pop(0)
            for d in DIRS:
                n = (c[0] + d[0], c[1] + d[1])
                ch = at(*n)
                if n in seen or not _walk(ch) or (not secrets and ch in SECRET):
                    continue
                if not (step_ok(n, c) if back else step_ok(c, n)):
                    continue
                seen[n] = seen[c] + 1
                queue.append(n)
        return seen

    start = next((x, y) for y in range(h) for x in range(w) if rows[y][x] == "S")
    stairs = next((x, y) for y in range(h) for x in range(w) if rows[y][x] == "B")
    fw, bw = bfs(start), bfs(start, back=True)
    paths = [(x, y) for y in range(h) for x in range(w) if _walk(rows[y][x])]
    cut_off = [p for p in paths if p not in fw]
    no_way_back = [p for p in paths if p in fw and p not in bw]
    if stairs not in fw:
        errors.append("the stairs (B) can't be reached from the entrance")
    if cut_off:
        x, y = cut_off[0]
        warnings.append(f"{len(cut_off)} tile(s) can't be reached, e.g. row {y + 1}, column {x + 1}")
    if no_way_back:
        x, y = no_way_back[0]
        errors.append(f"{len(no_way_back)} tile(s) have no way back to the entrance (ledges), e.g. row {y + 1}, column {x + 1}")
    if not any(_walk(at(start[0] + d[0], start[1] + d[1])) for d in DIRS):
        errors.append("the entrance has no open side")
    # secret areas: only through a hidden passage
    plain = bfs(start, secrets=False)
    for y in range(h):
        for x in range(w):
            ch = rows[y][x]
            if ch in "h$" and (x, y) in fw and not any(at(x + d[0], y + d[1]) == "H" or at(x + d[0], y + d[1]) in "h$" for d in DIRS):
                warnings.append(f"row {y + 1}, column {x + 1}: a secret tile that isn't behind a hidden passage (H)")
            if ch in "h$" and any(_walk(at(x + d[0], y + d[1])) and at(x + d[0], y + d[1]) not in SECRET for d in DIRS):
                warnings.append(f"row {y + 1}, column {x + 1}: a secret tile next to an open path (it isn't hidden)")
            if ch == "T":
                pairs = [((x - 1, y), (x + 1, y)), ((x, y - 1), (x, y + 1))]
                good = [(a, b) for a, b in pairs if a in plain and b in plain]
                if not good:
                    warnings.append(f"row {y + 1}, column {x + 1}: a shortcut needs reachable path on two opposite sides")
                else:
                    a, b = good[0]
                    stats.setdefault("shortcuts", []).append(abs(plain[a] - plain[b]) - 2)
            if ch in LEDGES:
                dx, dy = DIRS[LEDGES[ch]]
                if not (_walk(at(x + dx, y + dy)) and _walk(at(x - dx, y - dy))):
                    warnings.append(f"row {y + 1}, column {x + 1}: a ledge should sit on a corridor running the way it points")
    stats["size"] = f"{w} x {h}"
    stats["walkable"] = len([p for p in paths if at(*p) not in SECRET])
    stats["stairs_steps"] = fw.get(stairs, -1)
    stats["chests"] = counts.get("C", 0) + counts.get("$", 0)
    stats["elites"] = sum(counts.get(c, 0) for c in "EPWX")
    return errors, warnings, stats


def summary(stats: dict) -> str:
    if not stats:
        return ""
    parts = [stats.get("size", ""), f"{stats.get('walkable', 0)} walkable tiles",
             f"stairs {stats.get('stairs_steps', -1)} steps from the entrance",
             f"{stats.get('chests', 0)} chests", f"{stats.get('elites', 0)} Elites"]
    if stats.get("shortcuts"):
        parts.append("shortcut saves " + ", ".join(str(s) for s in stats["shortcuts"]) + " steps")
    return "  ·  ".join(parts)


# === EDGE FORMAT ===
# Walls on the lines between tiles (FloorGen "HANDMADE FLOORS WITH EDGE
# WALLS"). A floor of W x H tiles is 2H+1 rows of 2W+1 characters: "+" on the
# corners, lines between them, tiles in the middle.
#
#     +-+-+      line across:     - wall, " " open, D T H, ^ v ledge
#     |S  |      line up/down:    | wall, " " open, D T H, > < ledge
#     +-+-+      tile:            . ground, # solid, S B C F G h $ E P W X

EDGE_TILES = {k: v for k, v in LEGEND.items() if k in ".#SBCFGh$EPWX"}
EDGE_TILES["."] = ("Ground", LEGEND["."][1])
EDGE_TILES["#"] = ("Solid (obstacle)", LEGEND["#"][1])
EDGE_TILES["h"] = ("Secret ground", LEGEND["h"][1])
# line brushes: (label, colour); the ledge brush picks ^/v or </> by the line
EDGE_LINES = {
    "wall": ("Wall", "#2b2116"),
    "open": ("Open (no wall)", "#d9c79a"),
    "D": ("Door", "#b08050"),
    "T": ("Shortcut", "#d8c060"),
    "H": ("Hidden passage", "#5aa89a"),
    "ledge+": ("Ledge: cross east / south", "#9fd3c7"),
    "ledge-": ("Ledge: cross west / north", "#9fd3c7"),
}
ACROSS = {"-": "wall", " ": "open", "D": "door", "T": "shortcut", "H": "hidden passage", "^": "ledge (cross north)", "v": "ledge (cross south)"}
UPDOWN = {"|": "wall", " ": "open", "D": "door", "T": "shortcut", "H": "hidden passage", ">": "ledge (cross east)", "<": "ledge (cross west)"}
LEDGE_DIR = {"^": 0, ">": 1, "v": 2, "<": 3}


def is_edge(rows) -> bool:
    return bool(rows) and isinstance(rows[0], str) and rows[0].startswith("+")


def size_of(rows) -> tuple[int, int]:
    """Tiles across and down, for either format."""
    if is_edge(rows):
        return (len(rows[0]) - 1) // 2, (len(rows) - 1) // 2
    return (len(rows[0]) if rows else 0), len(rows)


def edge_pos(x: int, y: int, d: int) -> tuple[int, int]:
    """(column, row) of side d (0 N, 1 E, 2 S, 3 W) of tile (x, y) in edge rows."""
    return 2 * x + 1 + (0, 1, 0, -1)[d], 2 * y + 1 + (-1, 0, 1, 0)[d]


def tile_at(rows, x, y) -> str:
    return rows[2 * y + 1][2 * x + 1]


def line_at(rows, x, y, d) -> str:
    cx, cy = edge_pos(x, y, d)
    return rows[cy][cx]


def _set(rows: list[str], cx: int, cy: int, ch: str) -> None:
    r = rows[cy]
    rows[cy] = r[:cx] + ch + r[cx + 1:]


def set_tile(rows: list[str], x: int, y: int, ch: str) -> None:
    _set(rows, 2 * x + 1, 2 * y + 1, ch)


def set_line(rows: list[str], x: int, y: int, d: int, brush: str) -> None:
    """Paint side d of tile (x, y) with a line brush (EDGE_LINES key); the rim
    stays wall."""
    w, h = size_of(rows)
    nx, ny = x + DIRS[d][0], y + DIRS[d][1]
    across = d in (0, 2)
    if not (0 <= nx < w and 0 <= ny < h):
        brush = "wall"
    if brush == "wall":
        ch = "-" if across else "|"
    elif brush == "open":
        ch = " "
    elif brush in ("ledge+", "ledge-"):
        ch = ("v" if brush == "ledge+" else "^") if across else (">" if brush == "ledge+" else "<")
    else:
        ch = brush
    cx, cy = edge_pos(x, y, d)
    _set(rows, cx, cy, ch)


def blank_edges(w: int, h: int) -> list[str]:
    """An open room with an entrance at the bottom and stairs at the top."""
    rows = []
    for y in range(2 * h + 1):
        if y % 2 == 0:
            rows.append("+" + ("-+" if y in (0, 2 * h) else " +") * w)
        else:
            rows.append("|" + " ".join("." * w) + "|")
    set_tile(rows, w // 2, h - 1, "S")
    set_tile(rows, w // 2, 0, "B")
    return rows


def resize_edges(rows: list[str], w: int, h: int) -> list[str]:
    """Grow or shrink, keeping the top-left; new tiles are open ground, the rim is walled."""
    ow, oh = size_of(rows)
    out = blank_edges(w, h)
    out = [r.replace("S", ".").replace("B", ".") for r in out]
    for cy in range(min(len(rows), 2 * h + 1)):
        for cx in range(min(len(rows[0]), 2 * w + 1)):
            _set(out, cx, cy, rows[cy][cx])
    # re-wall the rim
    for x in range(w):
        _set(out, 2 * x + 1, 0, "-")
        _set(out, 2 * x + 1, 2 * h, "-")
    for y in range(h):
        _set(out, 0, 2 * y + 1, "|")
        _set(out, 2 * w, 2 * y + 1, "|")
    return out


def tiles_to_edges(rows: list[str]) -> list[str]:
    """An old '#' floor in the edge format, tile for tile: wall tiles become
    solid tiles, and doors, shortcuts, hidden passages and ledges move onto a
    side of their tile (the same rules as the game's FloorGen._tile_to_edges)."""
    h, w = len(rows), len(rows[0])
    walk = lambda x, y: 0 <= x < w and 0 <= y < h and rows[y][x] != "#"
    # distances from the entrance, for the deeper side of doors
    start = next(((x, y) for y in range(h) for x in range(w) if rows[y][x] == "S"), (1, 1))
    dist = {start: 0}
    q = [start]
    while q:
        c = q.pop(0)
        for d in DIRS:
            n = (c[0] + d[0], c[1] + d[1])
            if n not in dist and walk(*n) and rows[n[1]][n[0]] != "T":
                dist[n] = dist[c] + 1
                q.append(n)
    out = blank_edges(w, h)
    for y in range(h):
        for x in range(w):
            ch = rows[y][x]
            tile = {"D": ".", "T": ".", "H": "h", "^": ".", ">": ".", "v": ".", "<": "."}.get(ch, ch)
            set_tile(out, x, y, tile)
    for y in range(h):
        for x in range(w):
            for d in (1, 2):
                nx, ny = x + DIRS[d][0], y + DIRS[d][1]
                if not (walk(x, y) and walk(nx, ny)):
                    set_line(out, x, y, d, "wall")
    for y in range(h):
        for x in range(w):
            ch = rows[y][x]
            nbs = [d for d in range(4) if walk(x + DIRS[d][0], y + DIRS[d][1])]
            if ch == "D" and nbs:
                d = max(nbs, key=lambda d: dist.get((x + DIRS[d][0], y + DIRS[d][1]), -1))
                set_line(out, x, y, d, "D")
            elif ch == "T":
                # the shortcut sits on the side toward the nearer path
                ends = [d for d in nbs if (x + DIRS[d][0], y + DIRS[d][1]) in dist]
                if ends:
                    d = min(ends, key=lambda d: dist[(x + DIRS[d][0], y + DIRS[d][1])])
                    set_line(out, x, y, d, "T")
            elif ch == "H":
                # one side into the open floor is the passage; the other open sides are walled
                first = True
                for d in nbs:
                    if rows[y + DIRS[d][1]][x + DIRS[d][0]] not in SECRET:
                        set_line(out, x, y, d, "H" if first else "wall")
                        first = False
            elif ch in LEDGES:
                d = LEDGES[ch]
                if walk(x + DIRS[d][0], y + DIRS[d][1]):
                    set_line(out, x, y, d, "ledge+" if d in (1, 2) else "ledge-")
    return out


def check_edges(rows) -> tuple[list[str], list[str], dict]:
    """check() for the edge format."""
    errors: list[str] = []
    warnings: list[str] = []
    stats: dict = {}
    rh, rw = len(rows), len(rows[0])
    if rh < 5 or rh % 2 == 0 or rw < 5 or rw % 2 == 0:
        return ["an edge floor needs an odd number of rows and columns, at least 5 (2 x tiles + 1)"], [], {}
    for y, r in enumerate(rows):
        if len(r) != rw:
            errors.append(f"row {y + 1} is {len(r)} wide, row 1 is {rw}")
    if errors:
        return errors, warnings, stats
    counts: dict = {}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            rim = y in (0, rh - 1) or x in (0, rw - 1)
            if y % 2 == 0 and x % 2 == 0:
                if ch != "+":
                    errors.append(f"row {y + 1}, column {x + 1}: corners are +")
            elif y % 2 == 0:
                if ch not in ACROSS:
                    errors.append(f"row {y + 1}, column {x + 1}: unknown line '{ch}'")
                elif rim and ch != "-":
                    errors.append(f"row {y + 1}, column {x + 1}: the rim must be wall (-)")
            elif x % 2 == 0:
                if ch not in UPDOWN:
                    errors.append(f"row {y + 1}, column {x + 1}: unknown line '{ch}'")
                elif rim and ch != "|":
                    errors.append(f"row {y + 1}, column {x + 1}: the rim must be wall (|)")
            else:
                if ch not in EDGE_TILES and ch != " ":
                    errors.append(f"row {y + 1}, column {x + 1}: unknown tile '{ch}'")
                counts[ch] = counts.get(ch, 0) + 1
    if counts.get("S", 0) != 1:
        errors.append(f"needs exactly one entrance (S), has {counts.get('S', 0)}")
    if counts.get("B", 0) != 1:
        errors.append(f"needs exactly one stairs + guardian (B), has {counts.get('B', 0)}")
    if errors:
        return errors, warnings, stats
    w, h = size_of(rows)

    def ground(x, y):
        return 0 <= x < w and 0 <= y < h and tile_at(rows, x, y) != "#"

    def can(x, y, d, back=False, cuts=False, secrets=True):
        nx, ny = x + DIRS[d][0], y + DIRS[d][1]
        if not ground(x, y) or not ground(nx, ny):
            return False
        ch = line_at(rows, x, y, d)
        if ch in "-|" or (ch == "T" and not cuts) or (ch == "H" and not secrets):
            return False
        if ch in LEDGE_DIR:
            want = (d + 2) % 4 if back else d
            return LEDGE_DIR[ch] == want
        return True

    def bfs(src, back=False, secrets=True):
        seen = {src: 0}
        q = [src]
        while q:
            c = q.pop(0)
            for d in range(4):
                n = (c[0] + DIRS[d][0], c[1] + DIRS[d][1])
                if n not in seen and can(c[0], c[1], d, back, secrets=secrets):
                    if secrets or tile_at(rows, *n) not in "h$":
                        seen[n] = seen[c] + 1
                        q.append(n)
        return seen

    tiles = [(x, y) for y in range(h) for x in range(w) if ground(x, y)]
    start = next(t for t in tiles if tile_at(rows, *t) == "S")
    stairs = next(t for t in tiles if tile_at(rows, *t) == "B")
    fw, bw = bfs(start), bfs(start, back=True)
    cut_off = [t for t in tiles if t not in fw]
    no_way_back = [t for t in tiles if t in fw and t not in bw]
    if stairs not in fw:
        errors.append("the stairs (B) can't be reached from the entrance")
    if cut_off:
        x, y = cut_off[0]
        warnings.append(f"{len(cut_off)} tile(s) can't be reached, e.g. tile {x + 1}, {y + 1}")
    if no_way_back:
        x, y = no_way_back[0]
        errors.append(f"{len(no_way_back)} tile(s) have no way back to the entrance (ledges), e.g. tile {x + 1}, {y + 1}")
    if not any(can(start[0], start[1], d) for d in range(4)):
        errors.append("the entrance has no open side")
    plain = bfs(start, secrets=False)
    for (x, y) in tiles:
        ch = tile_at(rows, x, y)
        for d in range(4):
            nx, ny = x + DIRS[d][0], y + DIRS[d][1]
            if not ground(nx, ny):
                continue
            line = line_at(rows, x, y, d)
            if ch in "h$" and tile_at(rows, nx, ny) not in "h$" and line not in "-|H":
                warnings.append(f"tile {x + 1}, {y + 1}: a secret tile open to the floor (it isn't hidden)")
            if line == "H" and (ch in "h$") == (tile_at(rows, nx, ny) in "h$"):
                warnings.append(f"tile {x + 1}, {y + 1}: a hidden passage should lead from the open floor into secret ground (h or $)")
            if line == "T" and d in (1, 2):
                a, b = (x, y), (nx, ny)
                if a in plain and b in plain:
                    stats.setdefault("shortcuts", []).append(abs(plain[a] - plain[b]) - 1)
                else:
                    warnings.append(f"tile {x + 1}, {y + 1}: a shortcut needs reachable ground on both sides")
    stats["size"] = f"{w} x {h} tiles"
    stats["walkable"] = len([t for t in tiles if tile_at(rows, *t) not in "h$"])
    stats["stairs_steps"] = fw.get(stairs, -1)
    stats["chests"] = counts.get("C", 0) + counts.get("$", 0)
    stats["elites"] = sum(counts.get(c, 0) for c in "EPWX")
    return errors, warnings, stats
