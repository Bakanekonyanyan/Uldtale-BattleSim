"""Handmade exploration floors (data/explore_floors.json): the tile legend and
the rules a hand-drawn floor must follow. Mirrors FloorGen.check_rows /
FloorGen.build_handmade in scripts/exploration/FloorGen.gd.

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
