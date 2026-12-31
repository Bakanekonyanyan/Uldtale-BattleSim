# res://scenes/battle/visuals/AreaBackdrop.gd
# The battle background for an explored area, built from the same art the
# first-person view uses (assets/Images/explore/<location>/): the area's
# backdrop as the sky, its ground tiled in perspective up to the horizon, a
# band of fog where they meet and a vignette so the HUD stays readable.
# The Tower keeps Battle.tscn's own painted background.
class_name AreaBackdrop
extends Node2D

const HORIZON := 0.6       # where sky meets ground, as a fraction of the screen height

var sky: Texture2D
var ground: Texture2D
var fog := Color("0c0d12")

## The backdrop for `location`, or null when the area has no art (the Tower).
static func for_location(location: String) -> AreaBackdrop:
	var base := "res://assets/Images/explore/%s/" % location
	if location == "" or not ResourceLoader.exists(base + "backdrop.png") or not ResourceLoader.exists(base + "ground.png"):
		return null
	var b := AreaBackdrop.new()
	b.sky = load(base + "backdrop.png")
	b.ground = load(base + "ground.png")
	b.z_index = -10
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return b

const GROUND_SHADER := """
shader_type canvas_item;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform vec4 fog : source_color;
void fragment() {
	float y = UV.y;                       // 0 at the horizon, 1 at the bottom
	float z = 1.0 / (y + 0.09);           // distance: far rows repeat the tile more
	vec2 g = vec2((UV.x - 0.5) * z * 1.6, z * 0.55);
	vec4 c = texture(tex, g);
	COLOR = vec4(mix(c.rgb, fog.rgb, clamp(1.0 - y * 1.5, 0.0, 1.0) * 0.75), 1.0);
}
"""

func _ready() -> void:
	var vp := get_viewport_rect().size
	var floor_rect := ColorRect.new()
	floor_rect.position = Vector2(0, vp.y * HORIZON)
	floor_rect.size = Vector2(vp.x, vp.y * (1.0 - HORIZON))
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", ground)
	m.set_shader_parameter("fog", fog)
	floor_rect.material = m
	add_child(floor_rect)
	var ov := Overlay.new()
	ov.fog = fog
	add_child(ov)

## Fog where sky meets ground, darker edges and bottom so the HUD stays readable.
class Overlay extends Node2D:
	var fog: Color
	func _draw() -> void:
		var vp := get_viewport_rect().size
		var hy := vp.y * AreaBackdrop.HORIZON
		for i in range(12):
			var f := float(i) / 12.0
			var a := (1.0 - f) * 0.5
			var c := Color(fog.r, fog.g, fog.b, a)
			draw_rect(Rect2(0, hy - 14.0 + f * 40.0, vp.x, 4.0), c)
			draw_rect(Rect2(0, hy - 14.0 - f * 30.0, vp.x, 3.0), Color(c.r, c.g, c.b, a * 0.6))
		for i in range(10):
			var f := float(i) / 10.0
			draw_rect(Rect2(0, vp.y - 220.0 + f * 220.0, vp.x, 23.0), Color(0, 0, 0, f * 0.05))
			draw_rect(Rect2(f * 90.0, 0, 9.0, vp.y), Color(0, 0, 0, (1.0 - f) * 0.05))
			draw_rect(Rect2(vp.x - f * 90.0 - 9.0, 0, 9.0, vp.y), Color(0, 0, 0, (1.0 - f) * 0.05))

func _draw() -> void:
	var vp := get_viewport_rect().size
	var hy := vp.y * HORIZON
	# sky: the backdrop, covering everything above the horizon (cropped, not squashed)
	var ts := sky.get_size()
	var s := maxf(vp.x / ts.x, (hy + 40.0) / ts.y)
	var w := ts.x * s
	var h := ts.y * s
	draw_texture_rect(sky, Rect2((vp.x - w) * 0.5, hy + 40.0 - h, w, h), false)
