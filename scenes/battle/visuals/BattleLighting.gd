# res://scenes/battle/visuals/BattleLighting.gd
# Light for the battle world (the HUD and BattleFX sit on CanvasLayers, so
# they stay unlit). The area's ambient darkens the scene (CanvasModulate), a
# broad key light falls from above (through the canopy, off the cave roof), a
# boss gets a halo on the scenery behind it, and the area's light shafts and
# motes drift behind the foes. Settings: data/lighting.json "battle" (and the
# area's "explore" entry for the shafts and motes).
class_name BattleLighting
extends Node2D

## light_mask bit the scenery carries so a boss halo lights it, not the foes.
const SCENERY_MASK := 2

var location := ""
var visual: BattleVisualManager
var settings: Dictionary = {}
var ambient: CanvasModulate
var key: PointLight2D
var halos: Dictionary = {}    # enemy CharacterData -> PointLight2D
var _view := Rect2()
var atmosphere: Atmosphere

static func create(p_location: String, p_visual: BattleVisualManager) -> BattleLighting:
	var l := BattleLighting.new()
	l.location = p_location
	l.visual = p_visual
	return l

func _ready() -> void:
	add_to_group("battle_lighting")
	settings = LightKit.area("battle", location)
	var vp := get_viewport_rect().size
	var cam := get_viewport().get_camera_2d()
	var centre := cam.get_screen_center_position() if cam else vp * 0.5
	_view = Rect2(centre - vp * 0.5, vp)
	ambient = CanvasModulate.new()
	add_child(ambient)
	key = LightKit.light(LightKit.col(settings, "key", "#fff2d8"), float(settings.get("key_energy", 0.4)), vp.y * 0.75)
	key.position = Vector2(centre.x, _view.position.y + vp.y * 0.05)
	key.scale = Vector2(1.9, 1.0)   # a broad wash from above, not a spotlight
	add_child(key)
	# light shafts and motes, behind the foes (the area's explore settings)
	atmosphere = Atmosphere.new()
	atmosphere.rig = self
	atmosphere.settings = LightKit.area("explore", location) if location != "" else {}
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	atmosphere.material = add
	_apply_enabled()

## Put the shafts and motes in the world just behind the foes' sprites.
func place_atmosphere(world: Node, before: Node) -> void:
	if atmosphere.get_parent():
		return
	world.add_child(atmosphere)
	world.move_child(atmosphere, before.get_index())

func _apply_enabled() -> void:
	var on := LightKit.enabled()
	ambient.visible = on
	key.visible = on

func _process(_delta: float) -> void:
	if not LightKit.enabled():
		return
	ambient.color = LightKit.col(settings, "ambient", "#d0d0d0")
	_sync_halos()
	if atmosphere:
		atmosphere.queue_redraw()

## A halo behind each living boss, following its sprite.
func _sync_halos() -> void:
	if visual == null:
		return
	for e in halos.keys():
		if not is_instance_valid(e) or not e.is_alive() or not visual.enemy_sprites.has(e):
			halos[e].queue_free()
			halos.erase(e)
	for e in visual.enemy_sprites:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		if not String(e.character_class).begins_with("King"):
			continue
		var spr: Node2D = visual.enemy_sprites[e]
		if not is_instance_valid(spr):
			continue
		if not halos.has(e):
			var h := LightKit.light(LightKit.col(settings, "boss_halo", "#ff7040"), float(settings.get("boss_halo_energy", 1.0)), 270.0)
			h.range_item_cull_mask = SCENERY_MASK
			add_child(h)
			halos[e] = h
		var lh: PointLight2D = halos[e]
		lh.global_position = spr.global_position + Vector2(0, -110)
		lh.energy = float(settings.get("boss_halo_energy", 1.0)) * (0.9 + 0.1 * sin(Time.get_ticks_msec() * 0.002))

class Atmosphere extends Node2D:
	var rig: BattleLighting
	var settings: Dictionary = {}
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta

	func _draw() -> void:
		if rig == null or settings.is_empty() or not LightKit.enabled():
			return
		# shafts fall from the top of the view to the ground line; motes
		# drift in the band where the foes stand. Brighter than in the
		# corridor: the scene's ambient darkens these too.
		var r := rig._view
		var st := settings.duplicate()
		st["motes"] = int(int(st.get("motes", 0)) * 2)          # a wider view than the corridor
		st["shafts"] = int(st.get("shafts", 0)) + (1 if int(st.get("shafts", 0)) > 0 else 0)
		ExploreLighting.draw_atmosphere(self, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.78)), st, _t, 777, 2.6)
