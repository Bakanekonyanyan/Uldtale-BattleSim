# res://scenes/explore/FirstPersonView.gd
# The first-person view, blocked out with shapes until the art exists
# (docs/ART_PIPELINE.md: backdrop, ground, side scenery and props per depth).
# Props use a PNG from res://assets/Images/explore/props/ when there is one
# (generated placeholders for now: tools/art/), else the blockout shapes.
# Walls, floor and sky use the location's wall.png / ground.png / backdrop.png
# from res://assets/Images/explore/<location>/, mapped in perspective as thin
# strips; without them the view falls back to the theme's flat colours.
# It looks up the tiles 0..view_depth ahead and draws, far to near: the wall
# that ends the view, side walls or side openings, then props on the ground.
# Turning only changes which tiles are looked up.
# An optional canopy.png (transparent) hangs over the top of every wall: it
# pokes above the wall and drapes down over it, shrinking with distance and
# following side walls in perspective (see CANOPY_*).
class_name FirstPersonView
extends Control

## Size of the opening at each depth, as a fraction of the view.
const SCALES := [1.0, 0.62, 0.38, 0.23, 0.14, 0.085]
const PROP_DIR := "res://assets/Images/explore/props/"

static var _tex_cache: Dictionary = {}

## A prop texture by name, or null if that art doesn't exist yet.
static func prop_tex(n: String) -> Texture2D:
	return _load_tex(PROP_DIR + n + ".png")

## A prop as this area draws it: assets/Images/explore/<location>/props/<n>.png
## when the area has its own, else the shared one.
func area_prop(n: String) -> Texture2D:
	var loc := String(floor_data.get("location", ""))
	if loc != "":
		var t := _load_tex("res://assets/Images/explore/%s/props/%s.png" % [loc, n])
		if t:
			return t
	return prop_tex(n)

## A map Elite's art: the hand-drawn shadow version
## (assets/Images/explore/elites/<race>/<battle art file name>) if there is
## one ("shadow": true), else its battle art, which the view darkens, else {}.
static func elite_art(race: String, arch: String) -> Dictionary:
	var battle := BattleVisualManager.class_art_path(race, arch)
	if battle == "":
		return {}
	var shadow := "res://assets/Images/explore/elites/%s/%s" % [race.to_lower(), battle.get_file()]
	if ResourceLoader.exists(shadow):
		return {"path": shadow, "shadow": true, "battle": battle}
	return {"path": battle, "shadow": false, "battle": battle}

## Battle art this tall (px) stands ELITE_H corridor widths tall (taller art,
## taller foe); the shadow version, any size, is drawn at its battle art's height.
const ELITE_REF_H := 215.0
const ELITE_H := 0.62
## Battle art standing in for a missing shadow version is tinted this dark.
const SHADOW_TINT := Color(0.3, 0.36, 0.3)

static func _load_tex(p: String) -> Texture2D:
	if not _tex_cache.has(p):
		_tex_cache[p] = load(p) if ResourceLoader.exists(p) else null
	return _tex_cache[p]

## The location's wall / ground / backdrop art, or null.
func _loc_tex(n: String) -> Texture2D:
	var loc := String(floor_data.get("location", ""))
	return _load_tex("res://assets/Images/explore/%s/%s.png" % [loc, n]) if loc != "" else null

## Strips per tile when mapping art in perspective (more = less warping).
const STRIPS := 6
## canopy.png over a wall, as fractions of the wall's height: how far it pokes
## above the wall's top, and its full height (the rest drapes over the wall).
const CANOPY_ABOVE := 0.2
const CANOPY_H := 0.6

func _init() -> void:
	# anisotropic: side walls squeeze the art sideways far more than up and
	# down, and plain mipmaps then blur it both ways (the smear)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	clip_contents = true   # the canopy over near walls reaches past the top

## Size of the opening at a fractional depth (geometric between SCALES).
func _scale_at(z: float) -> float:
	var i: int = clamp(int(floor(z)), 0, SCALES.size() - 2)
	var t := z - i
	return SCALES[i] * pow(SCALES[i + 1] / SCALES[i], t)

## Screen half-extents of the opening at depth z.
func _half(z: float) -> Vector2:
	var sc := _scale_at(z)
	return Vector2(size.x * sc * 0.5, size.y * sc * 0.5)

## The floor of tile d (from depth d to d+1), textured. lane: 0 your
## corridor, -1 / 1 the side passage to the left / right.
func _floor_art(t: Texture2D, d: int, lane := 0) -> void:
	var cx := size.x * 0.5
	var hz := size.y * 0.5
	for i in range(STRIPS):
		var z0 := d + float(i) / STRIPS
		var z1 := d + float(i + 1) / STRIPS
		var a := _half(z0)
		var b := _half(z1)
		var pts := PackedVector2Array([Vector2(cx + a.x * (2 * lane - 1), hz + a.y), Vector2(cx + a.x * (2 * lane + 1), hz + a.y), Vector2(cx + b.x * (2 * lane + 1), hz + b.y), Vector2(cx + b.x * (2 * lane - 1), hz + b.y)])
		var v0 := 1.0 - float(i) / STRIPS
		var v1 := 1.0 - float(i + 1) / STRIPS
		draw_polygon(pts, PackedColorArray([_fog(Color.WHITE, (z0 + z1) * 0.5)]), PackedVector2Array([Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]), t)

## A side wall along tile d, textured (the art repeats tile to tile).
func _side_art(t: Texture2D, d: int, is_left: bool, k := 1.0) -> void:
	var cx := size.x * 0.5
	var hz := size.y * 0.5
	var sgn := -1.0 if is_left else 1.0
	for i in range(STRIPS):
		var z0 := d + float(i) / STRIPS
		var z1 := d + float(i + 1) / STRIPS
		var a := _half(z0)
		var b := _half(z1)
		var pts := PackedVector2Array([Vector2(cx + sgn * a.x * k, hz - a.y), Vector2(cx + sgn * b.x * k, hz - b.y), Vector2(cx + sgn * b.x * k, hz + b.y), Vector2(cx + sgn * a.x * k, hz + a.y)])
		var u0 := float(i) / STRIPS
		var u1 := float(i + 1) / STRIPS
		var col := _fog(Color.WHITE, (z0 + z1) * 0.5).darkened(0.18)
		draw_polygon(pts, PackedColorArray([col]), PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]), t)

## The canopy over a wall face seen straight on (rect `r`, depth d).
func _canopy_face(r: Rect2, d: float, dark := 0.0) -> void:
	var ct := _loc_tex("canopy")
	if ct == null:
		return
	var h := r.size.y
	draw_texture_rect(ct, Rect2(r.position.x, r.position.y - h * CANOPY_ABOVE, r.size.x, h * CANOPY_H), false, _fog(Color.WHITE, d).darkened(dark))

## A leafy roof: rows of canopy.png from the far distance to overhead, one
## per depth, each at the height of that depth's wall tops and repeated
## across the view (alternate rows shifted half a tile), so no bare sky shows.
func _canopy_ceiling() -> void:
	var ct := _loc_tex("canopy")
	if ct == null:
		return
	var cx := size.x * 0.5
	for d in range(depth + 1, -1, -1):
		var r := _rect(d)
		var w := r.size.x
		var h := r.size.y
		var y := r.position.y - h * CANOPY_ABOVE
		var col := _fog(Color.WHITE, d + 0.5).darkened(0.15)
		var shift := w * 0.5 if d % 2 == 1 else 0.0
		var n := int(ceil(cx / w)) + 1
		for k in range(-n, n + 1):
			var x := cx - w * 0.5 + k * w + shift
			if x > size.x or x + w < 0:
				continue
			draw_texture_rect(ct, Rect2(x, y, w, h * CANOPY_H), false, col)

## The canopy along a side wall of tile d, in perspective like _side_art.
func _canopy_side(d: int, is_left: bool, k := 1.0) -> void:
	var ct := _loc_tex("canopy")
	if ct == null:
		return
	var cx := size.x * 0.5
	var hz := size.y * 0.5
	var sgn := -1.0 if is_left else 1.0
	for i in range(STRIPS):
		var z0 := d + float(i) / STRIPS
		var z1 := d + float(i + 1) / STRIPS
		var a := _half(z0)
		var b := _half(z1)
		var a_top := hz - a.y - 2.0 * a.y * CANOPY_ABOVE
		var b_top := hz - b.y - 2.0 * b.y * CANOPY_ABOVE
		var pts := PackedVector2Array([Vector2(cx + sgn * a.x * k, a_top), Vector2(cx + sgn * b.x * k, b_top), Vector2(cx + sgn * b.x * k, b_top + 2.0 * b.y * CANOPY_H), Vector2(cx + sgn * a.x * k, a_top + 2.0 * a.y * CANOPY_H)])
		var u0 := float(i) / STRIPS
		var u1 := float(i + 1) / STRIPS
		var col := _fog(Color.WHITE, (z0 + z1) * 0.5).darkened(0.18)
		draw_polygon(pts, PackedColorArray([col]), PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]), ct)

## Draw a prop texture standing on `base` (bottom centre), `frac` of the
## corridor's width at that depth (`lane` px). False if there is no art for it.
func _sprite(n: String, base: Vector2, frac: float, lane: float, d: int) -> bool:
	var t := area_prop(n)
	if t == null:
		return false
	var wpx := frac * lane
	var hpx := wpx * t.get_height() / float(t.get_width())
	var rr := Rect2(base.x - wpx * 0.5, base.y - hpx, wpx, hpx)
	draw_texture_rect(t, rr, false, _fog(Color.WHITE, d))
	_eyes(t, rr, d)
	return true

## Things that give off light this frame (ExploreLighting reads it):
## {kind, pos (view px), lane (corridor width there, px), d (depth)}.
var light_spots: Array = []
## Glowing eyes this frame (ExploreLighting draws them above the dark):
## {pos, r (px), color, d}.
var eye_spots: Array = []

## Note the glowing eyes of a texture drawn in `r` (data/lighting.json "eyes").
func _eyes(t: Texture2D, r: Rect2, d: int) -> void:
	var key := t.resource_path.trim_prefix("res://assets/Images/explore/").trim_suffix(".png")
	var e: Dictionary = LightKit.cfg().get("eyes", {}).get(key, {})
	if e.is_empty():
		return
	for a in e.get("at", []):
		eye_spots.append({"pos": r.position + Vector2(float(a[0]) * r.size.x, float(a[1]) * r.size.y),
			"r": float(e.get("size", 0.03)) * r.size.y, "color": Color(String(e.get("color", "#ffffff"))), "d": d})

## Note a light source (kind = a data/lighting.json "props" key).
func _glow(kind: String, at: Vector2, lane: float, d: int) -> void:
	light_spots.append({"kind": kind, "pos": at, "lane": lane, "d": d})

var floor_data: Dictionary = {}
var pos := Vector2i.ZERO
var facing := 0
var depth := 3
var theme_colors: Dictionary = {}
## Questions about tiles, each (tile: Vector2i) -> bool: elite (an Elite
##   stands there), alert (that Elite is chasing), stalker, done (the feature
##   there is used up).
## Questions about edges, each (tile, side 0..3): wall -> bool (does a wall
##   face show there? without it the view uses the floor's real walls), door,
##   shortcut (an uncleared one), hidden (an unfound passage) -> bool, and
##   ledge -> int: the way a one-way ledge there may be crossed, or -1.
var q: Dictionary = {}
var bump_t := 0.0

func show_tile(f: Dictionary, p: Vector2i, face: int, view_depth: int, colors: Dictionary, questions: Dictionary) -> void:
	floor_data = f
	pos = p
	facing = face
	depth = clamp(view_depth, 1, SCALES.size() - 2)
	theme_colors = colors
	q = questions
	queue_redraw()

func _ask(what: String, c: Vector2i) -> bool:
	var fn: Callable = q.get(what, Callable())
	if not fn.is_valid():
		return false
	return bool(fn.call(c))

## Is there a wall (or something that looks like one) on side `dir` of tile `a`?
func _wall(a: Vector2i, dir: int) -> bool:
	var fn: Callable = q.get("wall", Callable())
	if not fn.is_valid():
		return FloorGen.wall_between(floor_data, a, dir)
	return bool(fn.call(a, dir))

func _ask_e(what: String, c: Vector2i, dir: int) -> bool:
	var fn: Callable = q.get(what, Callable())
	return bool(fn.call(c, dir)) if fn.is_valid() else false

func _ask_ei(what: String, c: Vector2i, dir: int) -> int:
	var fn: Callable = q.get(what, Callable())
	return int(fn.call(c, dir)) if fn.is_valid() else -1

func bump() -> void:
	bump_t = 1.0
	var tw := create_tween()
	tw.tween_property(self, "bump_t", 0.0, 0.25)
	tw.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, 0.25)

func _col(k: String, fallback: String) -> Color:
	return Color(String(theme_colors.get(k, fallback)))

func _rect(d: int) -> Rect2:
	var s: float = SCALES[d]
	var w = size.x * s
	var h = size.y * s
	var horizon = size.y * 0.5
	return Rect2((size.x - w) * 0.5, horizon - h * 0.5, w, h)

func _fog(c: Color, d: float) -> Color:
	return c.lerp(_col("fog", "#0c0d12"), clamp(d / float(depth + 1), 0.0, 0.85))

func _draw() -> void:
	light_spots.clear()
	eye_spots.clear()
	if floor_data.is_empty():
		return
	var shake = Vector2(sin(bump_t * 40.0) * 6.0 * bump_t, 0)
	draw_set_transform(shake)
	var full := Rect2(Vector2.ZERO, size)
	var sky := _col("sky", "#2b3a4a")
	var ground := _col("ground", "#3d3326")
	# backdrop: sky and ground bands, darker toward the horizon
	var bands := 8
	var back := _loc_tex("backdrop")
	for i in range(bands):
		var t = float(i) / bands
		draw_rect(Rect2(0, size.y * 0.5 * t, size.x, size.y * 0.5 / bands + 1), sky.lerp(_col("fog", "#0c0d12"), t * 0.6))
		draw_rect(Rect2(0, size.y * 0.5 + size.y * 0.5 * t, size.x, size.y * 0.5 / bands + 1), ground.lerp(_col("fog", "#0c0d12"), (1.0 - t) * 0.6))
	if back:
		draw_texture_rect(back, Rect2(0, 0, size.x, size.y * 0.5 + 2), false)
	_canopy_ceiling()
	var fwd: Vector2i = FloorGen.DIRS[facing]
	# the passages either side, drawn first: through an opening you see down
	# them (their floor, far wall and end) and this corridor's walls cover the rest
	_surround()
	_lane((facing + 3) % 4, true)
	_lane((facing + 1) % 4, false)
	# how far until a wall
	var end := depth + 1
	for d in range(1, depth + 2):
		var c: Vector2i = pos + fwd * d
		if _wall(c - fwd, facing) or _ask_e("door", c - fwd, facing):
			end = d
			break
	# the wall, door (or darkness) that ends the view
	var er := _rect(end)
	var ea: Vector2i = pos + fwd * (end - 1)   # the last tile before it
	if end <= depth:
		if _ask_e("door", ea, facing):
			_door_face(er, end)
		else:
			_wall_face(er, end)
			if _ask_e("shortcut", ea, facing):
				var tt := prop_tex("tangle")
				if tt:
					draw_texture_rect(tt, er, false, _fog(Color.WHITE, end))
				else:
					_tangle(er, end)
			elif _ask_e("hidden", ea, facing) and end <= 2:
				_draft(er, end)
		_canopy_face(er, end)
	else:
		# beyond sight: the scenery fades into the dark
		var wt := _loc_tex("wall")
		if wt:
			draw_texture_rect(wt, er, false, _fog(Color.WHITE, depth + 1).darkened(0.4))
			_canopy_face(er, depth + 1, 0.4)
		else:
			draw_rect(er, _col("fog", "#0c0d12"))
	# tiles, far to near
	for d in range(min(end - 1, depth), -1, -1):
		var c: Vector2i = pos + fwd * d
		var near := _rect(d)
		var far := _rect(d + 1)
		var gt := _loc_tex("ground")
		if gt:
			_floor_art(gt, d)
		_side(c, (facing + 3) % 4, near, far, d, true)
		_side(c, (facing + 1) % 4, near, far, d, false)
		# ground tile edges (a faint grid helps judge distance)
		if gt == null:
			draw_line(Vector2(near.position.x, near.end.y), Vector2(near.end.x, near.end.y), _fog(ground.lightened(0.15), d), 1.0)
		var ow := _ask_ei("ledge", c, facing)
		if ow >= 0:
			# a ledge on the far side of this tile
			_ledge(_rect(d), _rect(d + 1), d, (ow - facing + 4) % 4)
		if d >= 1:
			_prop(c, near, far, d)
			if _ask("elite", c):
				var base := Vector2(size.x * 0.5, (near.end.y + far.end.y) * 0.5)
				var u := 120.0 * (near.size.y + far.size.y) * 0.5 / size.y
				var alert := _ask("alert", c)
				var wide := (near.size.x + far.size.x) * 0.5
				var look: Dictionary = q["elite_look"].call(c) if q.has("elite_look") else {}
				var art := elite_art(String(look.get("race", "")), String(look.get("arch", ""))) if not look.is_empty() else {}
				var et: Texture2D = _load_tex(String(art.path)) if not art.is_empty() else null
				if et and not _ask("stalker", c):
					# the Elite as itself, in shadow; its eyes glow near the top
					var bt := _load_tex(String(art.battle))
					var ref_h: float = float(bt.get_height()) if bt else ELITE_REF_H
					var hpx: float = wide * ELITE_H * ref_h / ELITE_REF_H
					var wpx := hpx * et.get_width() / float(et.get_height())
					var tint := _fog(Color.WHITE if bool(art.shadow) else SHADOW_TINT, d)
					var er2 := Rect2(base.x - wpx * 0.5, base.y - hpx, wpx, hpx)
					draw_texture_rect(et, er2, false, tint)
					_eyes(et, er2, d)
					_glow("elite_alert" if alert else "elite", base - Vector2(0, hpx * 0.86), wide, d)
					continue
				_glow("stalker" if _ask("stalker", c) else ("elite_alert" if alert else "elite"), base - Vector2(0, wide * 0.42), wide, d)
				if _ask("stalker", c):
					if not _sprite("stalker", base, 0.62, (near.size.x + far.size.x) * 0.5, d):
						_figure(base, u * 1.25, Color("#7a3fb0"), d, false)
				elif not _sprite("elite_alert" if alert else "elite", base, 0.5, (near.size.x + far.size.x) * 0.5, d):
					_figure(base, u * 1.1, Color("#e0603c") if alert else Color("#a0302c"), d, false)
	draw_set_transform(Vector2.ZERO)
	draw_rect(full, HudStyle.GOLD_DIM, false, 2.0)

func _wall_face(r: Rect2, d: int) -> void:
	var wt := _loc_tex("wall")
	if wt:
		draw_texture_rect(wt, r, false, _fog(Color.WHITE, d))
		return
	var wall := _fog(_col("wall", "#24402a"), d)
	draw_rect(r, wall)
	var edge := _fog(_col("wall_edge", "#3c6b45"), d)
	# trunk / rock stripes so walls read as scenery, not boxes
	var n := 5
	for i in range(1, n):
		var x = r.position.x + r.size.x * float(i) / n
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), wall.darkened(0.25), max(1.0, r.size.x * 0.012))
	draw_rect(r, edge, false, 2.0)

## What lies past everything drawn: the ground out to both edges of the view
## and a dim wall of scenery right across the edge of sight, so open rooms
## and wide passages never show the bare backdrop bands.
func _surround() -> void:
	var wt := _loc_tex("wall")
	if wt == null:
		return
	var gt := _loc_tex("ground")
	var cx := size.x * 0.5
	if gt:
		for d in range(0, depth + 1):
			var hx := _half(d + 1).x
			var lanes := int(ceil((cx / hx + 1.0) * 0.5))
			for l in range(-lanes, lanes + 1):
				if l != 0:
					_floor_art(gt, d, l)
	var r := _rect(depth + 1)
	var w := r.size.x
	var n := int(ceil(cx / w)) + 1
	for k in range(-n, n + 1):
		var face := Rect2(r.position.x + k * w, r.position.y, w, r.size.y)
		draw_texture_rect(wt, face, false, _fog(Color.WHITE, depth + 1).darkened(0.4))
		_canopy_face(face, depth + 1, 0.4)

## The column of tiles beside this corridor (side `sdir`), as far as the view
## reaches: its floor, its outer wall, and the wall that ends it (or darkness).
## Only what shows through openings survives; the corridor is drawn over it.
func _lane(sdir: int, is_left: bool) -> void:
	var wt := _loc_tex("wall")
	if wt == null:
		return
	var gt := _loc_tex("ground")
	var fwd: Vector2i = FloorGen.DIRS[facing]
	var side: Vector2i = FloorGen.DIRS[sdir]
	var cx := size.x * 0.5
	for e in range(0, depth + 1):
		var lt: Vector2i = pos + side + fwd * e
		if gt:
			_floor_art(gt, e, -1 if is_left else 1)
		if _wall(lt, sdir):
			_side_art(wt, e, is_left, 3.0)
			_canopy_side(e, is_left, 3.0)
		if _wall(lt, facing) or e == depth:
			var r := _rect(e + 1)
			var face := Rect2(cx - r.size.x * 1.5 if is_left else cx + r.size.x * 0.5, r.position.y, r.size.x, r.size.y)
			var dark := 0.08 if e < depth else 0.4
			draw_texture_rect(wt, face, false, _fog(Color.WHITE, e + 1).darkened(dark))
			_canopy_face(face, e + 1, dark)
			return

## The left or right side of tile `c` (side `sdir`): a wall along it, or an
## opening into a side passage (with the wall across that passage, if any).
func _side(c: Vector2i, sdir: int, near: Rect2, far: Rect2, d: int, is_left: bool) -> void:
	var side: Vector2i = c + FloorGen.DIRS[sdir]
	var wall := _fog(_col("wall", "#24402a"), d + 0.5)
	var edge := _fog(_col("wall_edge", "#3c6b45"), d + 0.5)
	var nx = near.position.x if is_left else near.end.x
	var fx = far.position.x if is_left else far.end.x
	var wt := _loc_tex("wall")
	var gt := _loc_tex("ground")
	var walled := _wall(c, sdir)
	if walled and wt:
		_side_art(wt, d, is_left)
		_canopy_side(d, is_left)
		return
	if walled:
		var pts := PackedVector2Array([Vector2(nx, near.position.y), Vector2(fx, far.position.y), Vector2(fx, far.end.y), Vector2(nx, near.end.y)])
		draw_colored_polygon(pts, wall.darkened(0.12))
		# a few stripes along the side wall
		for i in range(1, 4):
			var t = float(i) / 4.0
			var x = lerp(nx, fx, t)
			var top = lerp(near.position.y, far.position.y, t)
			var bot = lerp(near.end.y, far.end.y, t)
			draw_line(Vector2(x, top), Vector2(x, bot), wall.darkened(0.3), 1.5)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3]]), edge, 2.0)
	else:
		# an opening: show the wall across the side passage (if there is one)
		var face := Rect2(min(nx, fx), far.position.y, abs(nx - fx), far.size.y)
		if _wall(side, facing):
			if wt:
				# the whole wall across the side passage, one corridor wide
				var full := Rect2(far.position.x - far.size.x if is_left else far.end.x, far.position.y, far.size.x, far.size.y)
				draw_texture_rect(wt, full, false, _fog(Color.WHITE, d + 1).darkened(0.08))
				_canopy_face(full, d + 1, 0.08)
			else:
				draw_rect(face, _fog(_col("wall", "#24402a"), d + 1).darkened(0.05))
				draw_rect(face, edge, false, 1.5)
		# ground continues into the opening
		if gt:
			_floor_art(gt, d, -1 if is_left else 1)
			return
		draw_colored_polygon(PackedVector2Array([Vector2(nx, near.end.y), Vector2(fx, far.end.y), Vector2(fx, near.end.y)]), _fog(_col("ground", "#3d3326"), d).lightened(0.05))

func _prop(c: Vector2i, near: Rect2, far: Rect2, d: int) -> void:
	var ft: Dictionary = floor_data.features.get(c, {})
	if ft.is_empty():
		return
	var done: bool = _ask("done", c)
	var s := (near.size.y + far.size.y) * 0.5 / size.y     # scale for this depth
	var base := Vector2(size.x * 0.5, (near.end.y + far.end.y) * 0.5)
	var u := 120.0 * s                                    # one "unit" at this depth
	var lane := (near.size.x + far.size.x) * 0.5          # corridor width at this depth
	match String(ft.type):
		"campfire":
			if not done:
				_glow("campfire", base - Vector2(0, lane * 0.12), lane, d)
		"gather":
			if not done:
				_glow("herbs", base - Vector2(0, lane * 0.1), lane, d)
		"stairs":
			if not done:
				_glow("guardian", base - Vector2(0, lane * 0.35), lane, d)
	match String(ft.type):
		"chest":
			var cn := "chest_open" if done else ("chest_secret" if bool(ft.get("secret", false)) else "chest")
			if _sprite(cn, base, 0.34, lane, d):
				return
		"gather":
			if _sprite("herbs_picked" if done else "herbs", base, 0.42, lane, d):
				return
		"campfire":
			if _sprite("campfire_out" if done else "campfire", base, 0.36, lane, d):
				return
		"exit":
			if _sprite("exit", base, 0.55, lane, d):
				return
		"stairs":
			if _sprite("stairs", base + Vector2(0, lane * 0.04), 0.75, lane, d):
				if not done:
					_sprite("guardian", base + Vector2(0, lane * 0.02), 0.37, lane, d)
				return
	match String(ft.type):
		"chest":
			var col := Color("#8a5a2b") if not done else Color("#4a3a2a")
			var r := Rect2(base.x - u * 0.6, base.y - u * 0.7, u * 1.2, u * 0.7)
			draw_rect(r, _fog(col, d))
			draw_rect(Rect2(r.position.x, r.position.y + u * 0.25, r.size.x, u * 0.1), _fog(HudStyle.GOLD, d))
			if done:
				draw_rect(Rect2(r.position.x, r.position.y - u * 0.35, r.size.x, u * 0.12), _fog(col.lightened(0.1), d))
		"gather":
			var leaf := Color("#6fc46a") if not done else Color("#5a6a50")
			for i in range(5):
				var a = -PI * 0.5 + (i - 2) * 0.45
				draw_line(base, base + Vector2(cos(a), sin(a)) * u * 0.8, _fog(leaf, d), max(2.0, u * 0.12))
			if not done:
				draw_circle(base + Vector2(0, -u * 0.9), u * 0.12, _fog(Color("#fff3a0"), d))
		"campfire":
			draw_line(base + Vector2(-u * 0.5, 0), base + Vector2(u * 0.5, -u * 0.15), _fog(Color("#5a3a20"), d), max(2.0, u * 0.14))
			draw_line(base + Vector2(u * 0.5, 0), base + Vector2(-u * 0.5, -u * 0.15), _fog(Color("#5a3a20"), d), max(2.0, u * 0.14))
			var flame := Color("#ff9a3c") if not done else Color("#6a4a3a")
			draw_colored_polygon(PackedVector2Array([base + Vector2(-u * 0.35, -u * 0.1), base + Vector2(0, -u * 1.0), base + Vector2(u * 0.35, -u * 0.1)]), _fog(flame, d))
		"exit":
			var r := Rect2(base.x - u * 0.7, base.y - u * 2.0, u * 1.4, u * 2.0)
			draw_rect(r, _fog(Color("#d8e6c0"), d).darkened(0.2))
			draw_rect(r, _fog(HudStyle.GOLD, d), false, 2.0)
		"stairs":
			for i in range(4):
				var w = u * (1.6 - i * 0.25)
				draw_rect(Rect2(base.x - w * 0.5, base.y - u * 0.18 * (i + 1), w, u * 0.18), _fog(Color("#7d7d86").darkened(i * 0.12), d))
			if not done:
				_figure(base + Vector2(0, -u * 0.7), u * 1.5, Color("#5a2a6a"), d, true)

## A one-way ledge on the tile between `near` and `far`. rel: the way across
## it, relative to where you look (0 away = a drop ahead, 2 toward you = a
## bank you can't climb, 1/3 = it runs across your path).
func _ledge(near: Rect2, far: Rect2, d: int, rel: int) -> void:
	var earth := _fog(_col("ground", "#3d3326").lightened(0.12), d)
	var dark := _fog(_col("ground", "#3d3326").darkened(0.45), d)
	var mark := _fog(Color("#e8d8a0"), d)
	mark.a = 0.8
	var mid_y = (near.end.y + far.end.y) * 0.5
	var lerp_x := func(t: float, left: bool) -> float:
		return lerp(near.position.x if left else near.end.x, far.position.x if left else far.end.x, t)
	match rel:
		0:
			# the ground ends in a lip, then drops away
			var t := 0.55
			var y = lerp(near.end.y, far.end.y, t)
			draw_colored_polygon(PackedVector2Array([Vector2(lerp_x.call(t, true), y), Vector2(lerp_x.call(t, false), y),
				Vector2(far.end.x, far.end.y), Vector2(far.position.x, far.end.y)]), dark)
			draw_line(Vector2(lerp_x.call(t, true), y), Vector2(lerp_x.call(t, false), y), earth.lightened(0.2), max(2.0, near.size.y * 0.012))
			_chevrons(Vector2(size.x * 0.5, (near.end.y + y) * 0.5), near.size.x * 0.06, Vector2(0, -1), mark)
		2:
			# a bank rising in front of the next tile
			var h = far.size.y * 0.32
			var face_r := Rect2(far.position.x, far.end.y - h, far.size.x, h)
			var lt := prop_tex("ledge")
			if lt:
				draw_texture_rect(lt, face_r.grow_side(SIDE_TOP, h * 0.25), false, _fog(Color.WHITE, d))
				return
			draw_rect(face_r, earth.darkened(0.1))
			for i in range(1, 4):
				var yy = face_r.position.y + face_r.size.y * i / 4.0
				draw_line(Vector2(face_r.position.x, yy), Vector2(face_r.end.x, yy), earth.darkened(0.3), 1.0)
			draw_line(face_r.position, Vector2(face_r.end.x, face_r.position.y), earth.lightened(0.25), max(2.0, far.size.y * 0.02))
		_:
			# runs across the path: arrows on the ground
			var dir := Vector2(1, 0) if rel == 1 else Vector2(-1, 0)
			_chevrons(Vector2(size.x * 0.5, mid_y), near.size.x * 0.05, dir, mark)

func _chevrons(ctr: Vector2, s: float, dir: Vector2, col: Color) -> void:
	var side := Vector2(-dir.y, dir.x)
	for i in range(2):
		var tip = ctr + dir * s * (i * 0.9 + 0.4)
		draw_polyline(PackedVector2Array([tip - dir * s * 0.6 + side * s * 0.7, tip, tip - dir * s * 0.6 - side * s * 0.7]), col, max(2.0, s * 0.18))

## A closed door: planks in a frame.
func _door_face(r: Rect2, d: int) -> void:
	_wall_face(r, d)
	var t := prop_tex("door")
	if t:
		var hh := r.size.y * 0.94
		var ww := hh * t.get_width() / float(t.get_height())
		draw_texture_rect(t, Rect2(r.position.x + (r.size.x - ww) * 0.5, r.end.y - hh, ww, hh), false, _fog(Color.WHITE, d))
		return
	var dw := r.size.x * 0.46
	var dr := Rect2(r.position.x + (r.size.x - dw) * 0.5, r.position.y + r.size.y * 0.12, dw, r.size.y * 0.88)
	draw_rect(dr, _fog(Color("#6b4a2b"), d))
	for i in range(1, 4):
		var x = dr.position.x + dr.size.x * i / 4.0
		draw_line(Vector2(x, dr.position.y), Vector2(x, dr.end.y), _fog(Color("#4a321c"), d), 2.0)
	draw_rect(dr, _fog(HudStyle.GOLD_DIM, d), false, 2.0)
	draw_circle(Vector2(dr.end.x - dr.size.x * 0.15, dr.position.y + dr.size.y * 0.55), max(2.0, dr.size.x * 0.03), _fog(HudStyle.GOLD, d))

## An uncleared shortcut: a tangle you could cut through from the other side.
func _tangle(r: Rect2, d: int) -> void:
	var col := _fog(Color("#8a7a4a"), d)
	for i in range(7):
		var y0 = r.position.y + r.size.y * (0.15 + 0.1 * i)
		draw_line(Vector2(r.position.x + r.size.x * 0.1, y0), Vector2(r.end.x - r.size.x * 0.1, y0 + r.size.y * 0.12), col, 2.0)
		draw_line(Vector2(r.position.x + r.size.x * 0.1, y0 + r.size.y * 0.12), Vector2(r.end.x - r.size.x * 0.1, y0), col, 2.0)

## A hidden passage: almost a wall. A faint draft gives it away to sharp eyes.
func _draft(r: Rect2, d: int) -> void:
	var col := _fog(_col("wall_edge", "#3c6b45"), d)
	col.a = 0.5
	var x = r.position.x + r.size.x * 0.5
	draw_line(Vector2(x, r.position.y + r.size.y * 0.3), Vector2(x, r.end.y - r.size.y * 0.05), col, max(1.0, r.size.x * 0.006))
	for i in range(3):
		var y = r.position.y + r.size.y * (0.4 + 0.15 * i)
		draw_line(Vector2(x - r.size.x * 0.05, y), Vector2(x + r.size.x * 0.05, y - r.size.y * 0.02), col, 1.0)

## A blocked-out silhouette for an Elite or the floor boss.
func _figure(feet: Vector2, h: float, col: Color, d: int, horns: bool) -> void:
	var c := _fog(col, d)
	draw_colored_polygon(PackedVector2Array([feet + Vector2(-h * 0.35, 0), feet + Vector2(-h * 0.25, -h * 0.75), feet + Vector2(h * 0.25, -h * 0.75), feet + Vector2(h * 0.35, 0)]), c)
	draw_circle(feet + Vector2(0, -h * 0.9), h * 0.18, c)
	draw_circle(feet + Vector2(-h * 0.07, -h * 0.92), h * 0.035, _fog(Color("#ffd166"), d))
	draw_circle(feet + Vector2(h * 0.07, -h * 0.92), h * 0.035, _fog(Color("#ffd166"), d))
	if horns:
		draw_line(feet + Vector2(-h * 0.12, -h * 1.02), feet + Vector2(-h * 0.25, -h * 1.25), c, 3.0)
		draw_line(feet + Vector2(h * 0.12, -h * 1.02), feet + Vector2(h * 0.25, -h * 1.25), c, 3.0)
