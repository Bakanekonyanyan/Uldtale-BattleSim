# res://scenes/explore/MapView.gd
# Draws your map of a floor: fog where you haven't looked, blank parchment
# where you have, and whatever you drew on it (paths, walls, icons). Elite foes
# you have seen show as red diamonds, as a warning. With `editable` on, it is
# the drawing board: left-drag paints with the current tool, right-drag erases.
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
	"chest": Color("#e5c34a"), "gather": Color("#6fc46a"), "elite": Color("#e0503c"), "door": Color("#b08050"), "shortcut": Color("#d8c060"), "oneway": Color("#9fd3c7"), "mark": Color("#f1e9dc")}

var player: CharacterData
var location_id := ""
var floor_num := 1
var pos := Vector2i.ZERO
var facing := 0
var editable := false
var show_player := true
var tool := "path"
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
				"f": draw_rect(r.grow(-1), PATH)
				"F": draw_rect(r.grow(-1), PATH.darkened(0.3))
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
	draw_rect(Rect2(Vector2.ZERO, size), HudStyle.GOLD_DIM, false, 2.0)

func _diamond(ctr: Vector2, c: float, col: Color) -> void:
	var rr = c * 0.32
	draw_colored_polygon(PackedVector2Array([ctr + Vector2(0, -rr), ctr + Vector2(rr, 0), ctr + Vector2(0, rr), ctr + Vector2(-rr, 0)]), col)

func _icon(icon: String, ctr: Vector2, c: float, dir := 0) -> void:
	var col: Color = ICON_COLORS.get(icon, Color.WHITE)
	var r = c * 0.34
	match icon:
		"exit":
			draw_rect(Rect2(ctr - Vector2(r, r), Vector2(r, r) * 2), col)
			draw_line(ctr + Vector2(0, r * 0.7), ctr + Vector2(0, -r * 0.7), FOG, 2.0)
			draw_line(ctr + Vector2(-r * 0.5, -r * 0.1), ctr + Vector2(0, -r * 0.7), FOG, 2.0)
			draw_line(ctr + Vector2(r * 0.5, -r * 0.1), ctr + Vector2(0, -r * 0.7), FOG, 2.0)
		"stairs":
			draw_rect(Rect2(ctr - Vector2(r, r), Vector2(r, r) * 2), col)
			for i in range(3):
				draw_line(ctr + Vector2(-r, -r + r * 0.6 * (i + 0.6)), ctr + Vector2(r, -r + r * 0.6 * (i + 0.6)), FOG, 1.5)
		"campfire":
			draw_colored_polygon(PackedVector2Array([ctr + Vector2(-r, r), ctr + Vector2(0, -r), ctr + Vector2(r, r)]), col)
		"chest":
			draw_rect(Rect2(ctr - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), col)
			draw_line(ctr + Vector2(-r, -r * 0.1), ctr + Vector2(r, -r * 0.1), FOG, 1.5)
		"gather":
			draw_circle(ctr, r, col)
			draw_line(ctr + Vector2(0, r * 0.6), ctr + Vector2(0, -r * 0.6), FOG, 1.5)
		"elite":
			draw_polyline(PackedVector2Array([ctr + Vector2(0, -r), ctr + Vector2(r, 0), ctr + Vector2(0, r), ctr + Vector2(-r, 0), ctr + Vector2(0, -r)]), col, 2.0)
		"door":
			draw_rect(Rect2(ctr - Vector2(r * 0.6, r), Vector2(r * 1.2, r * 2)), col)
			draw_circle(ctr + Vector2(r * 0.3, 0), max(1.0, r * 0.15), FOG)
		"shortcut":
			draw_line(ctr + Vector2(-r, -r), ctr + Vector2(r, r), col, 2.5)
			draw_line(ctr + Vector2(-r, r), ctr + Vector2(r, -r), col, 2.5)
		"oneway":
			var v := Vector2(FloorGen.DIRS[dir])
			var sd := Vector2(-v.y, v.x)
			draw_colored_polygon(PackedVector2Array([ctr + v * r, ctr - v * r * 0.2 + sd * r * 0.8, ctr - v * r * 0.2 - sd * r * 0.8]), col)
			draw_line(ctr - v * r, ctr - v * r * 0.1, col, max(2.0, r * 0.3))
		"mark":
			draw_circle(ctr, r, col)
			draw_line(ctr + Vector2(0, -r * 0.6), ctr + Vector2(0, r * 0.15), FOG, 2.0)
			draw_circle(ctr + Vector2(0, r * 0.5), max(1.0, r * 0.12), FOG)

## Hovering a noted tile shows the note.
func _get_tooltip(at_position: Vector2) -> String:
	if player:
		var n := MapManager.note_at(MapManager.state(player, location_id, floor_num), cell_at(at_position))
		if n != "":
			return "Note: " + n
	return tooltip_text

# === DRAWING ===

func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	if event is InputEventMouseMotion:
		var was := hover
		hover = cell_at(event.position)
		if hover != was:
			hovered.emit(hover)
		if _painting != 0:
			_apply(hover, _painting == 2, false)
		queue_redraw()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_painting = 2 if event.button_index == MOUSE_BUTTON_RIGHT else 1
			_apply(cell_at(event.position), _painting == 2, true)
			accept_event()
		elif not event.pressed:
			_painting = 0

## Paint one cell with the current tool (or erase it).
func _apply(cell: Vector2i, erase: bool, click: bool) -> void:
	var f = _layout()
	if not MapManager.in_bounds(f, cell):
		return
	var m = MapManager.state(player, location_id, floor_num)
	if tool == "note":
		if not click:
			return
		if erase:
			MapManager.set_note(m, cell, "")
			changed.emit()
			queue_redraw()
		else:
			note_requested.emit(cell)
		return
	var t := "erase" if erase else tool
	match t:
		"path": MapManager.set_paint(m, f, cell, "f")
		"wall":
			MapManager.set_paint(m, f, cell, "w")
			MapManager.set_icon(m, cell, "")
		"erase":
			MapManager.set_paint(m, f, cell, MapManager.PAINT_BLANK)
			MapManager.set_icon(m, cell, "")
		_:
			if not click:
				return   # icons go one at a time
			var k = MapManager.ck(cell)
			MapManager.set_icon(m, cell, "" if String(m.icons.get(k, "")) == t else t)
			if MapManager.paint_at(m, f, cell) in [MapManager.PAINT_BLANK, "w", "W"]:
				MapManager.set_paint(m, f, cell, "f")
	changed.emit()
	queue_redraw()
