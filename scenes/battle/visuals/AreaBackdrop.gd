# res://scenes/battle/visuals/AreaBackdrop.gd
# The battle background for an explored area, built from the same art the
# first-person view uses (assets/Images/explore/<location>/): the area's
# backdrop as the sky, its ground tiled in perspective up to the horizon, a
# band of fog where they meet and a vignette so the HUD stays readable.
# With wall.png the area's scenery stands along the horizon behind the foes,
# and with canopy.png leaves hang over the top of the screen (two rows, far
# and near), as in the first-person view.
# Battle.tscn's camera isn't centred on (0, 0), so the backdrop places itself
# on the camera's view, with a margin so screen shake shows no bare edges.
# The Tower keeps Battle.tscn's own painted background.
class_name AreaBackdrop
extends Node2D

const HORIZON := 0.6       # where sky meets ground, as a fraction of the screen height

## Extra art drawn past each screen edge, so camera shake never shows the edge.
const MARGIN := 64.0
## The scenery's height as a fraction of the screen; it stands on the horizon.
const WALL_H := 0.62

var sky: Texture2D
var ground: Texture2D
var wall: Texture2D
var canopy: Texture2D
var fog := Color("0c0d12")

## The backdrop for `location`, or null when the area has no art (the Tower).
static func for_location(location: String) -> AreaBackdrop:
	var base := "res://assets/Images/explore/%s/" % location
	if location == "" or not ResourceLoader.exists(base + "backdrop.png") or not ResourceLoader.exists(base + "ground.png"):
		return null
	var b := AreaBackdrop.new()
	b.light_mask = 1 | BattleLighting.SCENERY_MASK   # boss halos light the scenery
	b.sky = load(base + "backdrop.png")
	b.ground = load(base + "ground.png")
	if ResourceLoader.exists(base + "wall.png"):
		b.wall = load(base + "wall.png")
	if ResourceLoader.exists(base + "canopy.png"):
		b.canopy = load(base + "canopy.png")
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
	var cam := get_viewport().get_camera_2d()
	if cam:
		global_position = cam.get_screen_center_position() - vp * 0.5
	var floor_rect := ColorRect.new()
	floor_rect.position = Vector2(-MARGIN, vp.y * HORIZON)
	floor_rect.size = Vector2(vp.x + MARGIN * 2.0, vp.y * (1.0 - HORIZON) + MARGIN)
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_rect.light_mask = light_mask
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
	ov.light_mask = light_mask
	add_child(ov)
	if wall:
		# in front of the floor and the horizon fog, so the grass at the foot
		# of the trees lies over the ground (behind the floor, only the tips of
		# its outlines showed: the black scribbles)
		var wl := Treeline.new()
		wl.tex = wall
		wl.fog = fog
		wl.light_mask = light_mask
		add_child(wl)
	if canopy:
		var c := Canopy.new()
		c.tex = canopy
		c.fog = fog
		c.light_mask = light_mask
		c.texture_filter = texture_filter
		add_child(c)

## The area's scenery, repeated along the horizon, a little hazy.
class Treeline extends Node2D:
	var tex: Texture2D
	var fog: Color
	func _draw() -> void:
		var vp := get_viewport_rect().size
		var hy := vp.y * AreaBackdrop.HORIZON
		var wh := vp.y * AreaBackdrop.WALL_H
		var ww := wh * tex.get_width() / float(tex.get_height())
		var x := -AreaBackdrop.MARGIN - ww * 0.3
		while x < vp.x + AreaBackdrop.MARGIN:
			draw_texture_rect(tex, Rect2(x, hy + 30.0 - wh, ww, wh), false, Color.WHITE.lerp(fog, 0.25))
			x += ww

## Leaves over the top of the screen: a dim far row, then a near row with
## its vines hanging over the fight. Drawn over the floor and the fog.
class Canopy extends Node2D:
	var tex: Texture2D
	var fog: Color
	func _draw() -> void:
		var vp := get_viewport_rect().size
		var ar := tex.get_height() / float(tex.get_width())
		for row in [[0.55, -0.06, 0.45, 0.5], [0.95, -0.2, 0.15, 0.0]]:
			var w: float = vp.x * float(row[0])
			var h: float = w * ar
			var y: float = vp.y * float(row[1])
			var col := Color.WHITE.lerp(fog, float(row[2]))
			var x: float = -MARGIN_X - w * float(row[3])
			while x < vp.x + MARGIN_X:
				draw_texture_rect(tex, Rect2(x, y, w, h), false, col)
				x += w
	const MARGIN_X := 64.0

## Fog where sky meets ground, darker edges and bottom so the HUD stays readable.
class Overlay extends Node2D:
	var fog: Color
	func _draw() -> void:
		var vp := get_viewport_rect().size
		var hy := vp.y * AreaBackdrop.HORIZON
		var m := AreaBackdrop.MARGIN
		for i in range(12):
			var f := float(i) / 12.0
			var a := (1.0 - f) * 0.5
			var c := Color(fog.r, fog.g, fog.b, a)
			draw_rect(Rect2(-m, hy - 14.0 + f * 40.0, vp.x + 2.0 * m, 4.0), c)
			draw_rect(Rect2(-m, hy - 14.0 - f * 30.0, vp.x + 2.0 * m, 3.0), Color(c.r, c.g, c.b, a * 0.6))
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
	var s := maxf((vp.x + MARGIN * 2.0) / ts.x, (hy + 40.0 + MARGIN) / ts.y)
	var w := ts.x * s
	var h := ts.y * s
	draw_texture_rect(sky, Rect2((vp.x - w) * 0.5, hy + 40.0 - h, w, h), false)

