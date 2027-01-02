# res://scenes/explore/ExploreLighting.gd
# Light for the first-person view. The view is moved into its own SubViewport
# so Godot's 2D lights and the CanvasModulate darkening touch only the view,
# never the HUD around it. Inside: the area's ambient darkness, a flickering
# lantern at the bottom of the view (what your hero carries) and a pool of
# lights for things that glow (campfires, herbs, Elites' eyes), placed where
# FirstPersonView reports them (light_spots). The overlay it returns, drawn
# above the view, adds what shouldn't be darkened: drifting motes (fireflies)
# and soft shafts of light through the canopy. Settings: data/lighting.json.
class_name ExploreLighting
extends SubViewportContainer

const POOL := 8

var view: FirstPersonView
var vp: SubViewport
var ambient: CanvasModulate
var lantern: PointLight2D
var pool: Array[PointLight2D] = []
var overlay: Overlay
var settings: Dictionary = {}
var _loc := "?"
var _t := 0.0

## Move `p_view` into the lit viewport at `rect`. Returns the overlay, for the
## caller to add above (it is not a child: it must not be darkened).
func attach(p_view: FirstPersonView, rect: Rect2) -> Control:
	position = rect.position
	size = rect.size
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.size = Vector2i(rect.size)
	vp.handle_input_locally = false
	add_child(vp)
	view = p_view
	view.position = Vector2.ZERO
	view.size = rect.size
	vp.add_child(view)
	ambient = CanvasModulate.new()
	vp.add_child(ambient)
	lantern = LightKit.light(Color.WHITE, 1.0, 100.0)
	vp.add_child(lantern)
	for i in range(POOL):
		var l := LightKit.light(Color.WHITE, 0.0, 50.0)
		l.visible = false
		vp.add_child(l)
		pool.append(l)
	overlay = Overlay.new()
	overlay.rig = self
	overlay.position = rect.position
	overlay.size = rect.size
	overlay.clip_contents = true
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	overlay.material = add
	return overlay

func _process(delta: float) -> void:
	if view == null:
		return
	_t += delta
	var on := LightKit.enabled()
	var loc := String(view.floor_data.get("location", ""))
	if loc != _loc:
		_loc = loc
		settings = LightKit.area("explore", loc)
	ambient.color = LightKit.col(settings, "ambient", "#8c8c8c") if on else Color.WHITE
	lantern.visible = on
	var w := size.x
	var h := size.y
	if on:
		var fl := float(settings.get("flicker", 0.06))
		var wave := sin(_t * 7.3) * 0.6 + sin(_t * 13.1 + 1.7) * 0.4
		lantern.color = LightKit.col(settings, "lantern", "#ffd9a0")
		lantern.energy = float(settings.get("lantern_energy", 0.9)) * (1.0 + fl * wave)
		lantern.texture_scale = h * float(settings.get("lantern_size", 1.5)) * 2.0 / LightKit.TEX_SIZE
		lantern.position = Vector2(w * 0.5, h * 1.02)
	_place_spots(on)
	overlay.queue_redraw()

## One pool light per glowing thing the view drew, nearest first.
func _place_spots(on: bool) -> void:
	var props: Dictionary = LightKit.cfg().get("props", {})
	var spots: Array = view.light_spots.duplicate()
	spots.sort_custom(func(a, b): return int(a.d) < int(b.d))
	for i in range(POOL):
		var l := pool[i]
		if not on or i >= spots.size() or not props.has(String(spots[i].kind)):
			l.visible = false
			continue
		var sp: Dictionary = spots[i]
		var p: Dictionary = props[String(sp.kind)]
		var fade := clampf(1.0 - float(sp.d) / float(view.depth + 2), 0.15, 1.0)
		var flick := 1.0
		if String(sp.kind) == "campfire":
			flick = 1.0 + 0.12 * sin(_t * 9.0 + i) + 0.06 * sin(_t * 21.0)
		l.visible = true
		l.position = sp.pos
		l.color = LightKit.col(p, "color")
		l.energy = float(p.get("energy", 1.0)) * fade * flick
		l.texture_scale = maxf(8.0, float(sp.lane) * float(p.get("size", 0.5))) * 2.0 / LightKit.TEX_SIZE

## Drawn above the view, added (not mixed) onto it: motes and light shafts.
class Overlay extends Control:
	var rig: ExploreLighting

	func _draw() -> void:
		if rig == null or not LightKit.enabled():
			return
		ExploreLighting.draw_atmosphere(self, Rect2(Vector2.ZERO, size), rig.settings, rig._t, hash([rig.view.pos, rig.view.facing]))
		# glowing eyes, pulsing a little, dimmer with distance
		var pulse := 0.9 + 0.1 * sin(rig._t * 2.3)
		for e in rig.view.eye_spots:
			var c: Color = e.color
			var fade := clampf(1.0 - float(e.d) / float(rig.view.depth + 2), 0.25, 1.0) * pulse
			var r := maxf(1.0, float(e.r))
			draw_circle(e.pos, r * 3.2, Color(c.r, c.g, c.b, 0.16 * fade))
			draw_circle(e.pos, r * 1.7, Color(c.r, c.g, c.b, 0.35 * fade))
			draw_circle(e.pos, r * 0.8, Color(c.r, c.g, c.b, 0.9 * fade))

## Shafts of light from above and drifting motes, drawn onto `ci` inside
## `r` (battles use it too). `shaft_seed` fixes where the shafts fall.
static func draw_atmosphere(ci: CanvasItem, r: Rect2, st: Dictionary, t: float, shaft_seed: int, strength := 1.0) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	var n := int(st.get("shafts", 0))
	if n > 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = shaft_seed
		var sc := LightKit.col(st, "shaft_color")
		for i in range(n):
			var x0 := o.x + rng.randf_range(0.12, 0.88) * w
			var bw := rng.randf_range(0.035, 0.075) * w
			var slant := rng.randf_range(-0.1, 0.1) * w
			var bot := o.y + rng.randf_range(0.62, 0.85) * h
			var a := (0.07 + 0.03 * sin(t * 0.5 + i * 2.1)) * rng.randf_range(0.7, 1.0) * strength
			var top_c := Color(sc.r, sc.g, sc.b, a)
			var bot_c := Color(sc.r, sc.g, sc.b, 0.0)
			ci.draw_polygon(PackedVector2Array([Vector2(x0 - bw * 0.5, o.y), Vector2(x0 + bw * 0.5, o.y), Vector2(x0 + slant + bw, bot), Vector2(x0 + slant - bw, bot)]),
				PackedColorArray([top_c, top_c, bot_c, bot_c]))
	var m := int(st.get("motes", 0))
	if m > 0:
		var mc := LightKit.col(st, "mote_color")
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 4242
		for i in range(m):
			var bx := rng2.randf_range(0.05, 0.95) * w
			var by := rng2.randf_range(0.2, 0.8) * h
			var sp := rng2.randf_range(0.2, 0.5)
			var ph := rng2.randf() * TAU
			var p := o + Vector2(bx + sin(t * sp + ph) * w * 0.06, by + cos(t * sp * 1.3 + ph) * h * 0.05)
			var blink := pow(clampf(sin(t * (sp * 3.0) + ph) * 0.5 + 0.5, 0.0, 1.0), 2.0)
			var rad := (1.6 + ((p.y - o.y) / h) * 1.6) * (h / 470.0)   # lower = nearer = bigger
			ci.draw_circle(p, rad * 4.0, Color(mc.r, mc.g, mc.b, 0.12 * blink * strength))
			ci.draw_circle(p, rad, Color(mc.r, mc.g, mc.b, 0.85 * blink * strength))
