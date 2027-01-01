# res://scripts/resources/LightKit.gd
# Shared pieces for ExploreLighting and BattleLighting: data/lighting.json
# lookups and the soft round texture every PointLight2D uses.
class_name LightKit
extends RefCounted

const TEX_SIZE := 256

static var _tex: Texture2D

## data/lighting.json
static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("lighting")
	return d if d is Dictionary else {}

static func enabled() -> bool:
	return bool(cfg().get("enabled", true))

## An area's settings in a section ("explore" / "battle"), over "default".
static func area(section: String, location: String) -> Dictionary:
	var s: Dictionary = cfg().get(section, {})
	var out: Dictionary = Dictionary(s.get("default", {})).duplicate()
	out.merge(Dictionary(s.get(location, {})), true)
	return out

static func col(d: Dictionary, key: String, fallback := "#ffffff") -> Color:
	return Color(String(d.get(key, fallback)))

## A soft round light: full at the centre, fading to nothing at the edge.
static func soft() -> Texture2D:
	if _tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = TEX_SIZE
		t.height = TEX_SIZE
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_tex = t
	return _tex

## A PointLight2D using the soft texture, `radius` px across from centre to edge.
static func light(color: Color, energy: float, radius: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = soft()
	l.color = color
	l.energy = energy
	l.texture_scale = radius * 2.0 / TEX_SIZE
	return l
