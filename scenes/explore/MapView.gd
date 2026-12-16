# res://scenes/explore/MapView.gd
# Draws your map of a floor: fog where you haven't looked, blank parchment
# where you have, and whatever you drew on it (paths, walls, icons). Elite foes
# you have seen show as red diamonds, as a warning. With `editable` on, it is
# the drawing board (see "DRAWING" below for the tools).
class_name MapView
extends Control

signal changed
## The Note tool was clicked on a tile (the scene opens the note editor).
signal note_requested(cell: Vector2i)
## The hovered tile changed (for showing its note).
signal hovered(cell: Vector2i)
## The eyedropper took a paint or an icon (the scene lights up the right button).
signal picked
const NOTE := Color("#dfa226")

const FOG := Color("#0b0c10")
const BLANK := Color("#1b2838")
const GRID := Color("#2a3c50")
const PATH := Color("#d9c79a")
const WALL := Color("#5a4630")
## Walls drawn on the lines between tiles
const EDGE := Color("#f4ead2")
const ICON_COLORS := {"exit": Color("#7fd18a"), "stairs": Color("#c8c8d4"), "campfire": Color("#ff9a3c"),
	"chest": Color("#dfa226"), "gather": Color("#6fc46a"), "elite": Color("#e0503c"), "door": Color("#b08050"), "shortcut": Color("#d8c060"), "oneway": Color("#9fd3c7"), "mark": Color("#e8dfc9"),
	"danger": Color("#ff5a4a"), "star": Color("#7fc8ff"),
	"arrow": Color("#f2e6c8"), "trap": Color("#e07a3c"), "warp": Color("#5ad1e8"), "key": Color("#f0d060"), "event": Color("#e8dfc9"), "skull": Color("#d8d0c0")}
## Floor colours you can paint with (index 0 is the plain path colour).
const TINT_COLORS := [Color("#d9c79a"), Color("#e08a7a"), Color("#86b6e8"), Color("#9ad08a"), Color("#c3a0e8"), Color("#a8a49c")]
const UNDO_MAX := 60
const FILL_MAX := 2000
const ZOOM_MAX := 4.0

var player: CharacterData
var location_id := ""
var floor_num := 1
var pos := Vector2i.ZERO
var facing := 0
var editable := false
var show_player := true
## pen, edge, line, box, fill, note, pick (eyedropper) or icon
var tool := "pen":
	set(v):
		if tool != "pick":
			_prev_tool = tool
		tool = v
var _prev_tool := "pen"
## What pen/line/box/fill lay down: "f" floor, "w" wall, "erase"
var brush := "f"
## Floor colour for "f" (0..MapManager.TINTS-1)
var tint := 0
## The icon the icon tool places
var icon := "mark"
## Which way a turnable icon (one-way, door) is placed: 0 north, 1 east, 2 south, 3 west
var icon_dir := 0
## Mouse wheel zooms; middle button drags the map around (unless `follow`).
var zoomable := false
var zoom := 1.0
var pan := Vector2.ZERO
## Keep the party in the middle when zoomed in (the minimap).
var follow := false
## A short line of text in the bottom-left corner (the minimap names the tool).
var badge := ""
var _panning := false
var _drag_from := Vector2i(-1, -1)
var _drag_erase := false
var _undo: Array = []
var _redo: Array = []
var hover := Vector2i(-1, -1)
## With the Edge tool: the side of `hover` nearest the mouse (0 N .. 3 W), else -1
var hover_dir := -1
var _painting := 0     # 0 none, 1 paint, 2 erase

func _init() -> void:
	clip_contents = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and hover != Vector2i(-1, -1):
		hover = Vector2i(-1, -1)
		_painting = 0
		queue_redraw()

func setup(p: CharacterData, loc: String, fl: int) -> void:
	player = p
	location_id = loc
	floor_num = fl
	queue_redraw()

func set_player_pos(p: Vector2i, face: int) -> void:
	pos = p
	facing = face
	queue_redraw()

func _layout() -> Dictionary:
	return MapManager.layout(player, location_id, floor_num) if player else {}

func _cell() -> float:
	var f = _layout()
	if f.is_empty():
		return 8.0
	return maxf(2.0, floor(floor(min(size.x / int(f.w), size.y / int(f.h))) * zoom))

func _origin() -> Vector2:
	var f = _layout()
	if f.is_empty():
		return Vector2.ZERO
	var c := _cell()
	var dims := Vector2(int(f.w), int(f.h)) * c
	var o: Vector2 = (size - dims) * 0.5
	if follow and zoom > 1.0:
		o = size * 0.5 - (Vector2(pos) + Vector2(0.5, 0.5)) * c
	elif not follow:
		o += pan
	# a zoomed map can't be dragged off the board (a margin of two tiles)
	for ax in [0, 1]:
		if dims[ax] > size[ax]:
			o[ax] = clampf(o[ax], size[ax] - dims[ax] - c * 2, c * 2)
		else:
			o[ax] = (size[ax] - dims[ax]) * 0.5
	return o.floor()

## Zoom by `factor` keeping the tile under `at` (a local point) where it is.
func zoom_at(at: Vector2, factor: float) -> void:
	var f = _layout()
	if f.is_empty():
		return
	var c0 := _cell()
	var q := (at - _origin()) / c0
	zoom = clampf(zoom * factor, 1.0, ZOOM_MAX)
	var c1 := _cell()
	var centred := (size - Vector2(int(f.w), int(f.h)) * c1) * 0.5
	pan = (at - q * c1) - centred
	pan = _origin() - centred   # keep what the clamp allowed
	queue_redraw()

## Back to the whole floor.
func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	queue_redraw()

## Scroll so this tile is in the middle (when zoomed in).
func center_on(cell: Vector2i) -> void:
	var f = _layout()
	if f.is_empty():
		return
	var c := _cell()
	var centred := (size - Vector2(int(f.w), int(f.h)) * c) * 0.5
	pan = size * 0.5 - (Vector2(cell) + Vector2(0.5, 0.5)) * c - centred
	queue_redraw()

## Is this the floor the party is standing on right now?
func on_floor() -> bool:
	return String(MapManager.run.get("location", "")) == location_id and int(MapManager.run.get("floor", 0)) == floor_num

## Which way a turnable icon on the map points: the way you set it; else, for a
## one-way ledge you have seen, the real way down; else north.
static func shown_dir(m: Dictionary, f: Dictionary, cell: Vector2i, ic: String) -> int:
	var d := MapManager.icon_dir_at(m, cell)
	if d >= 0:
		return d
	if ic == "oneway" and MapManager.is_seen(m, f, cell):
		return max(0, int(f.get("one_ways", {}).get(cell, 0)))
	return 0

func cell_at(local: Vector2) -> Vector2i:
	var c = _cell()
	var o = _origin()
	return Vector2i(floor((local.x - o.x) / c), floor((local.y - o.y) / c))

func _draw() -> void:
	var f = _layout()
	if f.is_empty():
		return
	var m = MapManager.state(player, location_id, floor_num)
	var c = _cell()
	var o = _origin()
	var w = int(f.w)
	var h = int(f.h)
	draw_rect(Rect2(Vector2.ZERO, size), FOG)
	var paint: String = m.paint
	var seen: String = m.seen
	for y in range(h):
		for x in range(w):
			var i = y * w + x
			var r := Rect2(o + Vector2(x, y) * c, Vector2(c, c))
			var ch := paint[i]
			if seen[i] == "1" or ch != MapManager.PAINT_BLANK:
				draw_rect(r, BLANK)
				draw_rect(r, GRID, false, 1.0)
			match ch:
				"f": draw_rect(r.grow(-1), TINT_COLORS[MapManager.tint_at(m, f, Vector2i(x, y))])
				"F": draw_rect(r.grow(-1), TINT_COLORS[MapManager.tint_at(m, f, Vector2i(x, y))].darkened(0.3))
				"w": draw_rect(r, WALL)
				"W": draw_rect(r, WALL.darkened(0.3))
	# walls on the lines between tiles
	var ew: float = maxf(2.0, c * 0.16)
	var edges := String(m.get("edges", ""))
	for i in range(edges.length()):
		var ech := edges[i]
		if ech == MapManager.PAINT_BLANK:
			continue
		var se: Array = MapManager.slot_edge(f, i)
		_edge_line(o, c, se[0], int(se[1]), EDGE if ech == "w" else EDGE.darkened(0.35), ew)
	# icons you placed
	for k in m.icons:
		var cell := MapManager.parse_ck(String(k))
		_icon(String(m.icons[k]), o + (Vector2(cell) + Vector2(0.5, 0.5)) * c, c, shown_dir(m, f, cell, String(m.icons[k])))
	# your notes: a folded corner in the tile's top-right
	for k in m.get("notes", {}):
		var nc := MapManager.parse_ck(String(k))
		var tr: Vector2 = o + (Vector2(nc) + Vector2(1, 0)) * c
		var ns: float = maxf(3.0, c * 0.38)
		draw_colored_polygon(PackedVector2Array([tr, tr + Vector2(0, ns), tr - Vector2(ns, 0)]), NOTE)
	# The floor boss and the Elites roaming where you have looked (a warning, like FOEs)
	var here := show_player and on_floor()
	if here:
		for cell in f.features:
			if String(f.features[cell].type) == "stairs" and MapManager.is_seen(m, f, cell) and not MapManager.is_done(player, location_id, floor_num, cell):
				_diamond(o + (Vector2(cell) + Vector2(0.5, 0.5)) * c, c, Color("#b061d0"))
		for k in MapManager.run.get("elites", {}):
			var e: Dictionary = MapManager.run.elites[k]
			var at: Vector2i = e.pos
			if String(k) == MapManager.STALKER:
				# the Stalker always shows: you can feel where it is
				var sc: Vector2 = o + (Vector2(at) + Vector2(0.5, 0.5)) * c
				draw_circle(sc, c * 0.42, Color("#c77dff", 0.35))
				_diamond(sc, c, Color("#c77dff"))
				continue
			if MapManager.is_seen(m, f, at):
				_diamond(o + (Vector2(at) + Vector2(0.5, 0.5)) * c, c, Color("#ff8a3c") if bool(e.get("alert", false)) else Color("#e0503c"))
	# you
	if here:
		var p = o + (Vector2(pos) + Vector2(0.5, 0.5)) * c
		var d = Vector2(FloorGen.DIRS[facing])
		var side = Vector2(-d.y, d.x)
		var s = c * 0.42
		draw_colored_polygon(PackedVector2Array([p + d * s, p - d * s * 0.7 + side * s * 0.75, p - d * s * 0.7 - side * s * 0.75]), HudStyle.ACCENT)
		draw_polyline(PackedVector2Array([p + d * s, p - d * s * 0.7 + side * s * 0.75, p - d * s * 0.7 - side * s * 0.75, p + d * s]), Color.WHITE, 1.0)
	if editable and MapManager.in_bounds(f, hover):
		if tool == "edge" and hover_dir >= 0:
			_edge_line(o, c, hover, hover_dir, Color("#ff6a5a") if _painting == 2 else HudStyle.GOLD, ew + 2.0)
		else:
			draw_rect(Rect2(o + Vector2(hover) * c, Vector2(c, c)), HudStyle.GOLD, false, 2.0)
	# line / box preview while dragging
	if editable and _drag_from.x >= 0 and tool in ["line", "box"]:
		var pc := Color("#ff6a5a") if _drag_erase else HudStyle.GOLD
		if tool == "box" and brush == "w":
			for e in room_edges(_drag_from, _clamp_cell(f, hover)):
				_edge_line(o, c, e[0], int(e[1]), Color(pc, 0.8), ew + 1.0)
		for cell in ([] if tool == "box" and brush == "w" else shape_cells(tool, _drag_from, hover)):
			if MapManager.in_bounds(f, cell):
				draw_rect(Rect2(o + Vector2(cell) * c, Vector2(c, c)).grow(-2), Color(pc, 0.55))
	if badge != "":
		var fnt := ThemeDB.fallback_font
		var bw := fnt.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_rect(Rect2(Vector2(4, size.y - 22), Vector2(bw + 12, 18)), Color(FOG, 0.85))
		draw_string(fnt, Vector2(10, size.y - 8), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HudStyle.GOLD)
	draw_rect(Rect2(Vector2.ZERO, size), HudStyle.GOLD_DIM, false, 2.0)

## A thick line along side `dir` of tile `cell`.
func _edge_line(o: Vector2, c: float, cell: Vector2i, dir: int, col: Color, wd: float) -> void:
	var tl: Vector2 = o + Vector2(cell) * c
	var pts := [[tl, tl + Vector2(c, 0)], [tl + Vector2(c, 0), tl + Vector2(c, c)], [tl + Vector2(0, c), tl + Vector2(c, c)], [tl, tl + Vector2(0, c)]]
	draw_line(pts[dir][0], pts[dir][1], col, wd, true)

func _clamp_cell(f: Dictionary, cell: Vector2i) -> Vector2i:
	return Vector2i(clampi(cell.x, 0, int(f.w) - 1), clampi(cell.y, 0, int(f.h) - 1))

## The side of the tile under `local` nearest the mouse: 0 N, 1 E, 2 S, 3 W.
func edge_dir_at(local: Vector2) -> int:
	var c := _cell()
	var fr: Vector2 = (local - _origin()) / c - Vector2(cell_at(local))
	var d := [fr.y, 1.0 - fr.x, 1.0 - fr.y, fr.x]
	var best := 0
	for i in range(1, 4):
		if d[i] < d[best]:
			best = i
	return best

## The edges round a rectangle of tiles (a walled room): [[tile, side], ...]
static func room_edges(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	for x in range(x0, x1 + 1):
		out.append([Vector2i(x, y0), 0])
		out.append([Vector2i(x, y1), 2])
	for y in range(y0, y1 + 1):
		out.append([Vector2i(x0, y), 3])
		out.append([Vector2i(x1, y), 1])
	return out

func _diamond(ctr: Vector2, c: float, col: Color) -> void:
	var rr = c * 0.32
	draw_colored_polygon(PackedVector2Array([ctr + Vector2(0, -rr), ctr + Vector2(rr, 0), ctr + Vector2(0, rr), ctr + Vector2(-rr, 0)]), col)

func _icon(ic: String, ctr: Vector2, c: float, dir := 0) -> void:
	draw_icon(self, ic, ctr, c, dir)

## Draws a map icon on any CanvasItem (the map, and the icon buttons in the map screen).
static func draw_icon(ci: CanvasItem, icon: String, ctr: Vector2, c: float, dir := 0) -> void:
	var col: Color = ICON_COLORS.get(icon, Color.WHITE)
	var r = c * 0.34
	match icon:
		"exit":
			ci.draw_rect(Rect2(ctr - Vector2(r, r), Vector2(r, r) * 2), col)
			ci.draw_line(ctr + Vector2(0, r * 0.7), ctr + Vector2(0, -r * 0.7), FOG, 2.0)
			ci.draw_line(ctr + Vector2(-r * 0.5, -r * 0.1), ctr + Vector2(0, -r * 0.7), FOG, 2.0)
			ci.draw_line(ctr + Vector2(r * 0.5, -r * 0.1), ctr + Vector2(0, -r * 0.7), FOG, 2.0)
		"stairs":
			ci.draw_rect(Rect2(ctr - Vector2(r, r), Vector2(r, r) * 2), col)
			for i in range(3):
				ci.draw_line(ctr + Vector2(-r, -r + r * 0.6 * (i + 0.6)), ctr + Vector2(r, -r + r * 0.6 * (i + 0.6)), FOG, 1.5)
		"campfire":
			ci.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-r, r), ctr + Vector2(0, -r), ctr + Vector2(r, r)]), col)
		"chest":
			ci.draw_rect(Rect2(ctr - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), col)
			ci.draw_line(ctr + Vector2(-r, -r * 0.1), ctr + Vector2(r, -r * 0.1), FOG, 1.5)
		"gather":
			ci.draw_circle(ctr, r, col)
			ci.draw_line(ctr + Vector2(0, r * 0.6), ctr + Vector2(0, -r * 0.6), FOG, 1.5)
		"elite":
			ci.draw_polyline(PackedVector2Array([ctr + Vector2(0, -r), ctr + Vector2(r, 0), ctr + Vector2(0, r), ctr + Vector2(-r, 0), ctr + Vector2(0, -r)]), col, 2.0)
		"door":
			# a door slab turned to face `dir`, with a notch on that side
			var v := Vector2(FloorGen.DIRS[dir])
			var sd := Vector2(-v.y, v.x)
			ci.draw_colored_polygon(PackedVector2Array([ctr + v * r + sd * r * 0.6, ctr + v * r - sd * r * 0.6,
				ctr - v * r - sd * r * 0.6, ctr - v * r + sd * r * 0.6]), col)
			ci.draw_colored_polygon(PackedVector2Array([ctr + v * r * 0.85, ctr + v * r * 0.35 + sd * r * 0.35, ctr + v * r * 0.35 - sd * r * 0.35]), FOG)
			ci.draw_circle(ctr + sd * r * 0.3 - v * r * 0.15, max(1.0, r * 0.15), FOG)
		"shortcut":
			ci.draw_line(ctr + Vector2(-r, -r), ctr + Vector2(r, r), col, 2.5)
			ci.draw_line(ctr + Vector2(-r, r), ctr + Vector2(r, -r), col, 2.5)
		"oneway":
			var v := Vector2(FloorGen.DIRS[dir])
			var sd := Vector2(-v.y, v.x)
			ci.draw_colored_polygon(PackedVector2Array([ctr + v * r, ctr - v * r * 0.2 + sd * r * 0.8, ctr - v * r * 0.2 - sd * r * 0.8]), col)
			ci.draw_line(ctr - v * r, ctr - v * r * 0.1, col, max(2.0, r * 0.3))
		"mark":
			ci.draw_circle(ctr, r, col)
			ci.draw_line(ctr + Vector2(0, -r * 0.6), ctr + Vector2(0, r * 0.15), FOG, 2.0)
			ci.draw_circle(ctr + Vector2(0, r * 0.5), max(1.0, r * 0.12), FOG)
		"danger":
			var tri := PackedVector2Array([ctr + Vector2(0, -r * 1.05), ctr + Vector2(r, r * 0.8), ctr + Vector2(-r, r * 0.8)])
			ci.draw_colored_polygon(tri, col)
			ci.draw_line(ctr + Vector2(0, -r * 0.45), ctr + Vector2(0, r * 0.2), FOG, max(1.5, r * 0.22))
			ci.draw_circle(ctr + Vector2(0, r * 0.52), max(1.0, r * 0.12), FOG)
		"arrow":
			# a plain route arrow: a long shaft and an open head
			var v := Vector2(FloorGen.DIRS[dir])
			var sd := Vector2(-v.y, v.x)
			var wd: float = maxf(1.5, r * 0.22)
			ci.draw_line(ctr - v * r, ctr + v * r * 0.9, col, wd)
			ci.draw_line(ctr + v * r, ctr + v * r * 0.25 + sd * r * 0.6, col, wd)
			ci.draw_line(ctr + v * r, ctr + v * r * 0.25 - sd * r * 0.6, col, wd)
		"trap":
			# a row of spikes on a base
			ci.draw_rect(Rect2(ctr + Vector2(-r, r * 0.55), Vector2(r * 2, r * 0.4)), col)
			for i in range(3):
				var x0: float = -r + i * r * 2.0 / 3.0
				ci.draw_colored_polygon(PackedVector2Array([ctr + Vector2(x0, r * 0.6), ctr + Vector2(x0 + r / 3.0, -r), ctr + Vector2(x0 + r * 2.0 / 3.0, r * 0.6)]), col)
		"warp":
			ci.draw_arc(ctr, r, 0, TAU, 20, col, maxf(1.5, r * 0.22))
			ci.draw_arc(ctr, r * 0.5, 0, TAU, 14, col, maxf(1.0, r * 0.18))
			ci.draw_circle(ctr, maxf(1.0, r * 0.14), col)
		"key":
			var bow := ctr + Vector2(-r * 0.5, 0)
			ci.draw_circle(bow, r * 0.45, col)
			ci.draw_circle(bow, maxf(1.0, r * 0.18), FOG)
			var wk: float = maxf(1.5, r * 0.25)
			ci.draw_line(bow + Vector2(r * 0.4, 0), ctr + Vector2(r, 0), col, wk)
			ci.draw_line(ctr + Vector2(r * 0.85, 0), ctr + Vector2(r * 0.85, r * 0.45), col, wk)
			ci.draw_line(ctr + Vector2(r * 0.5, 0), ctr + Vector2(r * 0.5, r * 0.35), col, wk)
		"event":
			# a speech bubble with three dots
			ci.draw_rect(Rect2(ctr + Vector2(-r, -r * 0.8), Vector2(r * 2, r * 1.3)), col)
			ci.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-r * 0.5, r * 0.45), ctr + Vector2(-r * 0.6, r), ctr + Vector2(0, r * 0.45)]), col)
			for i in range(3):
				ci.draw_circle(ctr + Vector2((i - 1) * r * 0.55, -r * 0.15), maxf(1.0, r * 0.14), FOG)
		"skull":
			ci.draw_circle(ctr + Vector2(0, -r * 0.15), r * 0.8, col)
			ci.draw_rect(Rect2(ctr + Vector2(-r * 0.45, r * 0.35), Vector2(r * 0.9, r * 0.55)), col)
			ci.draw_circle(ctr + Vector2(-r * 0.32, -r * 0.15), maxf(1.0, r * 0.22), FOG)
			ci.draw_circle(ctr + Vector2(r * 0.32, -r * 0.15), maxf(1.0, r * 0.22), FOG)
			ci.draw_line(ctr + Vector2(0, r * 0.45), ctr + Vector2(0, r * 0.9), FOG, 1.0)
		"star":
			var pts := PackedVector2Array()
			for i in range(10):
				var a := -PI / 2 + i * PI / 5
				var rad: float = r * (1.05 if i % 2 == 0 else 0.45)
				pts.append(ctr + Vector2(cos(a), sin(a)) * rad)
			ci.draw_colored_polygon(pts, col)

## Hovering a noted tile shows the note.
func _get_tooltip(at_position: Vector2) -> String:
	if player:
		var n := MapManager.note_at(MapManager.state(player, location_id, floor_num), cell_at(at_position))
		if n != "":
			return "Note: " + n
	return tooltip_text


# === DRAWING ===
# Etrian-style tools. Left button lays the brush, right button erases.
#  pen  - paint tiles as you drag
#  edge - draw walls on the lines between tiles: the side of the tile nearest
#         the mouse lights up; drag along to draw, right button erases
#  line - drag from one tile to another, release to draw a straight line
#  box  - drag a rectangle, release to draw its outline; with the Wall
#         paint it draws a walled room (walls on the lines round it)
#  fill - flood a run of same-looking tiles with the brush
#  note - click a tile to write on it (right-click removes the note)
#  pick - the eyedropper: click a tile to take its paint (or its icon)
#         and go back to the tool you had; Alt+click does it with any tool
#  icon - click a tile to place / remove the chosen icon; click a one-way
#         or door again to turn it (R turns the one you are about to place)
# Mouse wheel zooms, middle button drags the zoomed map.
# Every stroke is one step on the undo list.

func _gui_input(event: InputEvent) -> void:
	if zoomable and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(event.position, 1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
		accept_event()
		return
	if zoomable and not follow and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = event.pressed
		accept_event()
		return
	if _panning and event is InputEventMouseMotion:
		pan += event.relative
		pan = _origin() - ((size - Vector2(int(_layout().w), int(_layout().h)) * _cell()) * 0.5)
		queue_redraw()
		return
	if not editable:
		return
	if event is InputEventMouseMotion:
		var was := hover
		var was_dir := hover_dir
		hover = cell_at(event.position)
		hover_dir = edge_dir_at(event.position) if tool == "edge" else -1
		if hover != was or hover_dir != was_dir:
			if hover != was:
				hovered.emit(hover)
			if _painting != 0 and tool in ["pen", "edge"]:
				_apply(hover, _painting == 2, false)
			queue_redraw()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var erase: bool = event.button_index == MOUSE_BUTTON_RIGHT
			var cell := cell_at(event.position)
			hover_dir = edge_dir_at(event.position) if tool == "edge" else -1
			if event.alt_pressed and not erase:
				pick(cell)   # Alt+click: the eyedropper, with any tool
				accept_event()
				return
			_painting = 2 if erase else 1
			if tool in ["line", "box"]:
				if MapManager.in_bounds(_layout(), cell):
					_drag_from = cell
					_drag_erase = erase
					hover = cell
			else:
				if tool in ["pen", "edge", "fill", "icon"] or (tool == "note" and erase):
					snapshot()
				_apply(cell, erase, true)
			accept_event()
			queue_redraw()
		elif not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if _drag_from.x >= 0:
				snapshot()
				shape(tool, _drag_from, cell_at(event.position), _drag_erase)
			_drag_from = Vector2i(-1, -1)
			_painting = 0
			queue_redraw()

## The tiles a line (Bresenham) or box outline covers between two corners.
static func shape_cells(kind: String, a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	if kind == "box":
		var x0 := mini(a.x, b.x)
		var x1 := maxi(a.x, b.x)
		var y0 := mini(a.y, b.y)
		var y1 := maxi(a.y, b.y)
		for x in range(x0, x1 + 1):
			out.append(Vector2i(x, y0))
			if y1 != y0:
				out.append(Vector2i(x, y1))
		for y in range(y0 + 1, y1):
			out.append(Vector2i(x0, y))
			if x1 != x0:
				out.append(Vector2i(x1, y))
		return out
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var p := a
	for _i in range(512):
		out.append(p)
		if p == b:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
	return out

## Lay the brush (or erase) on one tile.
func _lay(m: Dictionary, f: Dictionary, cell: Vector2i, erase: bool) -> void:
	if not MapManager.in_bounds(f, cell):
		return
	var b := "erase" if erase else brush
	match b:
		"f":
			MapManager.set_paint(m, f, cell, "f")
			MapManager.set_tint(m, f, cell, tint)
		"w":
			MapManager.set_paint(m, f, cell, "w")
			MapManager.set_tint(m, f, cell, 0)
			MapManager.set_icon(m, cell, "")
		_:
			MapManager.set_paint(m, f, cell, MapManager.PAINT_BLANK)
			MapManager.set_tint(m, f, cell, 0)
			MapManager.set_icon(m, cell, "")
			for i in range(4):
				MapManager.set_edge(m, f, cell, i, MapManager.PAINT_BLANK)

## Draw a line or box between two tiles (call snapshot() first for undo).
func shape(kind: String, a: Vector2i, b: Vector2i, erase := false) -> void:
	var f = _layout()
	if f.is_empty():
		return
	var m = MapManager.state(player, location_id, floor_num)
	if kind == "box" and brush == "w":
		room(a, b, erase)
		return
	for cell in shape_cells(kind, a, b):
		_lay(m, f, cell, erase)
	changed.emit()
	queue_redraw()

## Wall a rectangle of tiles in (or, with `erase`, take its walls away).
func room(a: Vector2i, b: Vector2i, erase := false) -> void:
	var f = _layout()
	if f.is_empty():
		return
	var m = MapManager.state(player, location_id, floor_num)
	for e in room_edges(_clamp_cell(f, a), _clamp_cell(f, b)):
		MapManager.set_edge(m, f, e[0], int(e[1]), MapManager.PAINT_BLANK if erase else "w")
	changed.emit()
	queue_redraw()

## Draw (or erase) the wall on side `dir` of tile `cell`.
func lay_edge(cell: Vector2i, dir: int, erase := false) -> void:
	var f = _layout()
	if not MapManager.in_bounds(f, cell) or dir < 0:
		return
	MapManager.set_edge(MapManager.state(player, location_id, floor_num), f, cell, dir, MapManager.PAINT_BLANK if erase else "w")
	changed.emit()
	queue_redraw()

## Flood the tiles that look like the clicked one (same paint and colour) with
## the brush. It never spreads into fog you haven't seen and left blank, and
## stops at walls you drew on the lines between tiles.
func fill(start: Vector2i, erase := false) -> int:
	var f = _layout()
	if not MapManager.in_bounds(f, start):
		return 0
	var m = MapManager.state(player, location_id, floor_num)
	var paint_key := func(c: Vector2i) -> String:
		return MapManager.paint_at(m, f, c).to_lower() + str(MapManager.tint_at(m, f, c))
	var want: String = paint_key.call(start)
	var blank_start: bool = MapManager.paint_at(m, f, start) == MapManager.PAINT_BLANK
	if blank_start and not MapManager.is_seen(m, f, start):
		return 0
	var todo: Array = [start]
	var seen := {start: true}
	var cells: Array = []
	while not todo.is_empty() and cells.size() < FILL_MAX:
		var c: Vector2i = todo.pop_back()
		cells.append(c)
		for di in range(4):
			var n: Vector2i = c + FloorGen.DIRS[di]
			if seen.has(n) or not MapManager.in_bounds(f, n) or MapManager.has_edge_wall(m, f, c, di):
				continue
			seen[n] = true
			if paint_key.call(n) != want:
				continue
			if blank_start and not MapManager.is_seen(m, f, n):
				continue
			todo.append(n)
	for c in cells:
		_lay(m, f, c, erase)
	changed.emit()
	queue_redraw()
	return cells.size()

## One click or drag step with the current tool.
func _apply(cell: Vector2i, erase: bool, click: bool) -> void:
	var f = _layout()
	if not MapManager.in_bounds(f, cell):
		return
	var m = MapManager.state(player, location_id, floor_num)
	match tool:
		"note":
			if not click:
				return
			if erase:
				MapManager.set_note(m, cell, "")
				changed.emit()
				queue_redraw()
			else:
				note_requested.emit(cell)
			return
		"fill":
			if click:
				fill(cell, erase)
			return
		"pick":
			if click and not erase:
				pick(cell)
			return
		"edge":
			lay_edge(cell, hover_dir, erase)
			return
		"icon":
			if not click:
				return   # icons go one at a time
			if erase:
				MapManager.set_icon(m, cell, "")
			else:
				var cur := String(m.icons.get(MapManager.ck(cell), ""))
				if cur == icon and icon in MapManager.DIR_ICONS:
					MapManager.set_icon(m, cell, icon, (shown_dir(m, f, cell, icon) + 1) % 4)   # click again: turn it
				elif cur == icon:
					MapManager.set_icon(m, cell, "")
				else:
					MapManager.set_icon(m, cell, icon, icon_dir)
				if MapManager.paint_at(m, f, cell) in [MapManager.PAINT_BLANK, "w", "W"]:
					MapManager.set_paint(m, f, cell, "f")
		"line", "box":
			shape(tool, cell, cell, erase)
			return
		_:
			_lay(m, f, cell, erase)
	changed.emit()
	queue_redraw()

## The eyedropper: take the paint under `cell` (floor colour, wall or blank)
## and go back to the drawing tool you had, or take its icon (and the way it
## faces) and arm the icon tool.
func pick(cell: Vector2i) -> bool:
	var f = _layout()
	if not MapManager.in_bounds(f, cell):
		return false
	var m = MapManager.state(player, location_id, floor_num)
	var back := _prev_tool if tool == "pick" else tool
	var ic := String(m.icons.get(MapManager.ck(cell), ""))
	if ic != "":
		icon = ic
		if ic in MapManager.DIR_ICONS:
			icon_dir = shown_dir(m, f, cell, ic)
		tool = "icon"
	else:
		var ch := MapManager.paint_at(m, f, cell).to_lower()
		brush = "f" if ch == "f" else ("w" if ch == "w" else "erase")
		if brush == "f":
			tint = MapManager.tint_at(m, f, cell)
		tool = back if back in ["pen", "line", "box", "fill"] else "pen"
	picked.emit()
	queue_redraw()
	return true

# === UNDO ===
# Each step remembers which floor it was on, so one list can serve the
# minimap and the map screen, and the map screen can flip between floors.

func _state_copy(fl := -1) -> Dictionary:
	var at := floor_num if fl < 0 else fl
	var m = MapManager.state(player, location_id, at)
	return {"fl": at, "paint": String(m.paint), "tint": String(m.get("tint", "")), "edges": String(m.get("edges", "")),
		"icons": m.icons.duplicate(true), "icon_dirs": m.get("icon_dirs", {}).duplicate(true), "notes": m.get("notes", {}).duplicate(true)}

func _restore(s: Dictionary) -> void:
	var m = MapManager.state(player, location_id, int(s.get("fl", floor_num)))
	m["paint"] = s.paint
	m["tint"] = s.tint
	if s.has("edges"):
		m["edges"] = s.edges
	m["icons"] = s.icons.duplicate(true)
	m["icon_dirs"] = s.get("icon_dirs", {}).duplicate(true)
	m["notes"] = s.notes.duplicate(true)
	changed.emit()
	queue_redraw()

## Use another view's undo list (the minimap and the map screen share one).
func share_history(other: MapView) -> void:
	_undo = other._undo
	_redo = other._redo

## Remember the map as it is now, before a change (one undo step).
func snapshot() -> void:
	if player == null:
		return
	_undo.append(_state_copy())
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()
	_redo.clear()

func can_undo() -> bool:
	return not _undo.is_empty()

func can_redo() -> bool:
	return not _redo.is_empty()

func undo() -> void:
	if _undo.is_empty():
		return
	var s: Dictionary = _undo.pop_back()
	_redo.append(_state_copy(int(s.get("fl", floor_num))))
	_restore(s)

func redo() -> void:
	if _redo.is_empty():
		return
	var s: Dictionary = _redo.pop_back()
	_undo.append(_state_copy(int(s.get("fl", floor_num))))
	_restore(s)

func clear_history() -> void:
	_undo.clear()
	_redo.clear()
