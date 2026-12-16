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
const NOTE := Color("#e5c34a")

const FOG := Color("#0b0c10")
const BLANK := Color("#1b2838")
const GRID := Color("#2a3c50")
const PATH := Color("#d9c79a")
const WALL := Color("#5a4630")
const ICON_COLORS := {"exit": Color("#7fd18a"), "stairs": Color("#c8c8d4"), "campfire": Color("#ff9a3c"),
	"chest": Color("#e5c34a"), "gather": Color("#6fc46a"), "elite": Color("#e0503c"), "door": Color("#b08050"), "shortcut": Color("#d8c060"), "oneway": Color("#9fd3c7"), "mark": Color("#f1e9dc"),
	"danger": Color("#ff5a4a"), "star": Color("#7fc8ff")}
## Floor colours you can paint with (index 0 is the plain path colour).
const TINT_COLORS := [Color("#d9c79a"), Color("#e08a7a"), Color("#86b6e8"), Color("#9ad08a"), Color("#c3a0e8"), Color("#a8a49c")]
const UNDO_MAX := 60
const FILL_MAX := 2000

var player: CharacterData
var location_id := ""
var floor_num := 1
var pos := Vector2i.ZERO
var facing := 0
var editable := false
var show_player := true
## pen, line, box, fill, note or icon
var tool := "pen"
## What pen/line/box/fill lay down: "f" floor, "w" wall, "erase"
var brush := "f"
## Floor colour for "f" (0..MapManager.TINTS-1)
var tint := 0
## The icon the icon tool places
var icon := "mark"
var _drag_from := Vector2i(-1, -1)
var _drag_erase := false
var _undo: Array = []
var _redo: Array = []
var hover := Vector2i(-1, -1)
var _painting := 0     # 0 none, 1 paint, 2 erase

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
	return floor(min(size.x / int(f.w), size.y / int(f.h)))

func _origin() -> Vector2:
	var f = _layout()
	var c = _cell()
	return ((size - Vector2(int(f.w), int(f.h)) * c) * 0.5).floor()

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
	# icons you placed
	for k in m.icons:
		var cell := MapManager.parse_ck(String(k))
		var dir := 0
		if String(m.icons[k]) == "oneway" and MapManager.is_seen(m, f, cell):
			dir = max(0, int(f.get("one_ways", {}).get(cell, 0)))   # the arrow shows the real way down once you've seen it
		_icon(String(m.icons[k]), o + (Vector2(cell) + Vector2(0.5, 0.5)) * c, c, dir)
	# your notes: a folded corner in the tile's top-right
	for k in m.get("notes", {}):
		var nc := MapManager.parse_ck(String(k))
		var tr: Vector2 = o + (Vector2(nc) + Vector2(1, 0)) * c
		var ns: float = maxf(3.0, c * 0.38)
		draw_colored_polygon(PackedVector2Array([tr, tr + Vector2(0, ns), tr - Vector2(ns, 0)]), NOTE)
	# The floor boss and the Elites roaming where you have looked (a warning, like FOEs)
	if show_player:
		for cell in f.features:
			if String(f.features[cell].type) == "stairs" and MapManager.is_seen(m, f, cell) and not MapManager.is_done(player, location_id, floor_num, cell):
				_diamond(o + (Vector2(cell) + Vector2(0.5, 0.5)) * c, c, Color("#b061d0"))
		if String(MapManager.run.get("location", "")) == location_id and int(MapManager.run.get("floor", 0)) == floor_num:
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
	if not show_player:
		draw_rect(Rect2(Vector2.ZERO, size), HudStyle.GOLD_DIM, false, 2.0)
		return
	var p = o + (Vector2(pos) + Vector2(0.5, 0.5)) * c
	var d = Vector2(FloorGen.DIRS[facing])
	var side = Vector2(-d.y, d.x)
	var s = c * 0.42
	draw_colored_polygon(PackedVector2Array([p + d * s, p - d * s * 0.7 + side * s * 0.75, p - d * s * 0.7 - side * s * 0.75]), HudStyle.ACCENT)
	draw_polyline(PackedVector2Array([p + d * s, p - d * s * 0.7 + side * s * 0.75, p - d * s * 0.7 - side * s * 0.75, p + d * s]), Color.WHITE, 1.0)
	if editable and MapManager.in_bounds(f, hover):
		draw_rect(Rect2(o + Vector2(hover) * c, Vector2(c, c)), HudStyle.GOLD, false, 2.0)
	# line / box preview while dragging
	if editable and _drag_from.x >= 0 and tool in ["line", "box"]:
		var pc := Color("#ff6a5a") if _drag_erase else HudStyle.GOLD
		for cell in shape_cells(tool, _drag_from, hover):
			if MapManager.in_bounds(f, cell):
				draw_rect(Rect2(o + Vector2(cell) * c, Vector2(c, c)).grow(-2), Color(pc, 0.55))
	draw_rect(Rect2(Vector2.ZERO, size), HudStyle.GOLD_DIM, false, 2.0)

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
			ci.draw_rect(Rect2(ctr - Vector2(r * 0.6, r), Vector2(r * 1.2, r * 2)), col)
			ci.draw_circle(ctr + Vector2(r * 0.3, 0), max(1.0, r * 0.15), FOG)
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
#  line - drag from one tile to another, release to draw a straight line
#  box  - drag a rectangle, release to draw its outline (a room)
#  fill - flood a run of same-looking tiles with the brush
#  note - click a tile to write on it (right-click removes the note)
#  icon - click a tile to place / remove the chosen icon
# Every stroke is one step on the undo list.

func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	if event is InputEventMouseMotion:
		var was := hover
		hover = cell_at(event.position)
		if hover != was:
			hovered.emit(hover)
			if _painting != 0 and tool == "pen":
				_apply(hover, _painting == 2, false)
			queue_redraw()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var erase: bool = event.button_index == MOUSE_BUTTON_RIGHT
			var cell := cell_at(event.position)
			_painting = 2 if erase else 1
			if tool in ["line", "box"]:
				if MapManager.in_bounds(_layout(), cell):
					_drag_from = cell
					_drag_erase = erase
					hover = cell
			else:
				if tool in ["pen", "fill", "icon"] or (tool == "note" and erase):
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

## Draw a line or box between two tiles (call snapshot() first for undo).
func shape(kind: String, a: Vector2i, b: Vector2i, erase := false) -> void:
	var f = _layout()
	if f.is_empty():
		return
	var m = MapManager.state(player, location_id, floor_num)
	for cell in shape_cells(kind, a, b):
		_lay(m, f, cell, erase)
	changed.emit()
	queue_redraw()

## Flood the tiles that look like the clicked one (same paint and colour) with
## the brush. It never spreads into fog you haven't seen and left blank.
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
		for d in FloorGen.DIRS:
			var n: Vector2i = c + Vector2i(d)
			if seen.has(n) or not MapManager.in_bounds(f, n):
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
		"icon":
			if not click:
				return   # icons go one at a time
			if erase:
				MapManager.set_icon(m, cell, "")
			else:
				var k = MapManager.ck(cell)
				MapManager.set_icon(m, cell, "" if String(m.icons.get(k, "")) == icon else icon)
				if MapManager.paint_at(m, f, cell) in [MapManager.PAINT_BLANK, "w", "W"]:
					MapManager.set_paint(m, f, cell, "f")
		"line", "box":
			shape(tool, cell, cell, erase)
			return
		_:
			_lay(m, f, cell, erase)
	changed.emit()
	queue_redraw()

# === UNDO ===

func _state_copy() -> Dictionary:
	var m = MapManager.state(player, location_id, floor_num)
	return {"paint": String(m.paint), "tint": String(m.get("tint", "")),
		"icons": m.icons.duplicate(true), "notes": m.get("notes", {}).duplicate(true)}

func _restore(s: Dictionary) -> void:
	var m = MapManager.state(player, location_id, floor_num)
	m["paint"] = s.paint
	m["tint"] = s.tint
	m["icons"] = s.icons.duplicate(true)
	m["notes"] = s.notes.duplicate(true)
	changed.emit()
	queue_redraw()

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
	_redo.append(_state_copy())
	_restore(_undo.pop_back())

func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(_state_copy())
	_restore(_redo.pop_back())

func clear_history() -> void:
	_undo.clear()
	_redo.clear()
