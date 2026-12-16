# res://ui/TornStyleBox.gd
# A zine-cutout panel for the Punk Edge look: a slab with ragged (torn) top and
# bottom edges, a hard offset shadow, an optional thick left stripe, an optional
# dashed border and optional strips of tape. The rag pattern comes from `seed`,
# so a panel keeps the same edge from frame to frame.
#   var sb := TornStyleBox.make(HudStyle.INK, HudStyle.ACCENT)
#   sb.tape = 1                     # tape on the top-left corner
@tool
class_name TornStyleBox
extends StyleBox

@export var bg_color := Color(0.05, 0.04, 0.06, 0.96)
@export var border_color := Color(0, 0, 0, 0)
@export var border_width := 0.0
@export var dashed := false
@export var stripe_color := Color(0, 0, 0, 0)  # thick left edge
@export var stripe_width := 0.0
@export var cap_color := Color(0, 0, 0, 0)     # band along the top edge
@export var cap_width := 0.0
@export var shadow_color := Color(0, 0, 0, 0.6)
@export var shadow_offset := Vector2(5, 5)
@export var rag := 3.0                          # how far the torn edges bite in (px)
@export var rag_step := 13.0                    # spacing of the tears
@export var skew := 0.0                         # slant, like StyleBoxFlat.skew.x
@export var seed := 1
@export var tape := 0                           # 0 none, 1 top-left, 2 top-right, 3 both
@export var tape_color := Color(0.87, 0.82, 0.68, 0.72)

static func make(bg: Color, stripe: Color = Color(0, 0, 0, 0), p_seed: int = 1) -> TornStyleBox:
	var sb := TornStyleBox.new()
	sb.bg_color = bg
	sb.stripe_color = stripe
	sb.stripe_width = 6.0 if stripe.a > 0 else 0.0
	sb.seed = p_seed
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _outline(rect: Rect2) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var steps := maxi(2, int(rect.size.x / rag_step))
	var lean := rect.size.y * skew * 0.5
	# top edge, left to right
	for i in range(steps + 1):
		var x := rect.position.x + rect.size.x * i / steps
		var y := rect.position.y + (rng.randf() * rag if i > 0 and i < steps else 0.0)
		pts.append(Vector2(x + lean, y))
	# bottom edge, right to left
	for i in range(steps, -1, -1):
		var x := rect.position.x + rect.size.x * i / steps
		var y := rect.end.y - (rng.randf() * rag if i > 0 and i < steps else 0.0)
		pts.append(Vector2(x - lean, y))
	return pts

func _draw(ci: RID, rect: Rect2) -> void:
	var pts := _outline(rect)
	if shadow_color.a > 0 and shadow_offset != Vector2.ZERO:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + shadow_offset)
		RenderingServer.canvas_item_add_polygon(ci, sh, [shadow_color])
	RenderingServer.canvas_item_add_polygon(ci, pts, [bg_color])
	if stripe_width > 0 and stripe_color.a > 0:
		var lean := rect.size.y * skew * 0.5
		var a := rect.position
		var quad := PackedVector2Array([a + Vector2(lean, 0), a + Vector2(lean + stripe_width, 0),
			Vector2(a.x - lean + stripe_width, rect.end.y), Vector2(a.x - lean, rect.end.y)])
		RenderingServer.canvas_item_add_polygon(ci, quad, [stripe_color])
	if cap_width > 0 and cap_color.a > 0:
		var n := pts.size() / 2
		var band := PackedVector2Array()
		for i in range(n):
			band.append(pts[i])
		for i in range(n - 1, -1, -1):
			band.append(pts[i] + Vector2(-rect.size.y * skew * cap_width / maxf(1.0, rect.size.y), cap_width))
		RenderingServer.canvas_item_add_polygon(ci, band, [cap_color])
	if border_width > 0 and border_color.a > 0:
		var ring := pts.duplicate()
		ring.append(pts[0])
		if dashed:
			_dashes(ci, ring)
		else:
			RenderingServer.canvas_item_add_polyline(ci, ring, [border_color], border_width, true)
	if tape & 1:
		_tape(ci, rect.position + Vector2(-8, -6), -0.45)
	if tape & 2:
		_tape(ci, Vector2(rect.end.x - 34, rect.position.y - 8), 0.4)

func _dashes(ci: RID, ring: PackedVector2Array) -> void:
	var on := true
	var left := 7.0
	for i in range(ring.size() - 1):
		var a := ring[i]
		var b := ring[i + 1]
		var seg := a.distance_to(b)
		var t := 0.0
		while t < seg:
			var n := minf(left, seg - t)
			if on:
				RenderingServer.canvas_item_add_line(ci, a.lerp(b, t / seg), a.lerp(b, (t + n) / seg), border_color, border_width)
			t += n
			left -= n
			if left <= 0.0:
				on = not on
				left = 7.0 if on else 5.0

func _tape(ci: RID, at: Vector2, angle: float) -> void:
	var xf := Transform2D(angle, at)
	var w := 46.0
	var h := 14.0
	var quad := PackedVector2Array([xf * Vector2(0, 0), xf * Vector2(w, 0), xf * Vector2(w, h), xf * Vector2(0, h)])
	RenderingServer.canvas_item_add_polygon(ci, quad, [tape_color])
