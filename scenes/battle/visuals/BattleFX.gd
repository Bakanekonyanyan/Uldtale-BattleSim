# res://scenes/battle/visuals/BattleFX.gd
# Combat feedback drawn above the battle UI: floating numbers, particle bursts,
# hero panel shakes, hit-stop and sound. It doesn't need to know how damage was
# dealt - it compares every combatant before and after (snapshot / report), so
# AoE, drains, reflection, damage over time and confusion all show correctly.
#
#   var snap = fx.snapshot()
#   ... the action happens ...
#   fx.report(snap, action, result, rule_lines)
class_name BattleFX
extends CanvasLayer

const ELEMENT_COLORS := {
	"FIRE": Color(1.0, 0.45, 0.15), "ICE": Color(0.55, 0.85, 1.0), "LIGHTNING": Color(1.0, 0.95, 0.35),
	"HOLY": Color(1.0, 0.92, 0.6), "DARK": Color(0.65, 0.35, 0.9), "EARTH": Color(0.72, 0.55, 0.3),
	"WIND": Color(0.7, 1.0, 0.75), "WATER": Color(0.35, 0.6, 1.0), "PHYSICAL": Color(1, 1, 1), "NONE": Color(1, 1, 1),
}
const STATUS_ELEMENTS := {"BURN": "FIRE", "FREEZE": "ICE", "SHOCK": "LIGHTNING", "POISON": "EARTH",
	"BLEED": "WIND", "SOAKED": "WATER", "CONFUSED": "HOLY", "BLIND": "DARK", "SLEEP": "DARK"}

var context: BattleContext
var visual: BattleVisualManager
var ui: BattleUIController
var enabled := true
var _stopping := false

func setup(p_context: BattleContext, p_visual: BattleVisualManager, p_ui: BattleUIController) -> void:
	context = p_context
	visual = p_visual
	ui = p_ui
	layer = 20
	add_to_group("battle_fx")

func _everyone() -> Array:
	var out: Array = []
	if context:
		out.append_array(context.get_heroes())
		out.append_array(context.enemies)
	return out

# ------------------------------------------------------------------ before / after

func snapshot() -> Dictionary:
	var snap := {}
	for c in _everyone():
		if c:
			snap[c] = {"hp": c.current_hp, "broken": bool(c.get_meta("broken", false)), "status": c.status_effects.keys(), "alive": c.is_alive()}
	return snap

## Show what changed since `snap`. `action` / `result` may be null (status ticks).
## `multi`: targets struck several times (their strikes were shown one by
## one; this shows the TOTAL).
func report(snap: Dictionary, action: BattleAction = null, result: ActionResult = null, lines: Array = [], multi: Dictionary = {}) -> void:
	if not enabled or snap.is_empty():
		return
	var element := _element_of(action)
	var crit := result != null and result.is_critical
	var big := false
	var hurt_any := false
	var healed_any := false
	if result != null and (result.was_dodged or result.was_missed) and action:
		for t in action.targets:
			if t:
				popup(t, "Dodge" if result.was_dodged else "Miss", Color(0.8, 0.85, 0.95), 22)
		Sound.play("miss")
	for c in snap:
		if c == null or not is_instance_valid(c):
			continue
		var before: Dictionary = snap[c]
		var delta: int = c.current_hp - int(before.hp)
		if delta < 0:
			hurt_any = true
			var is_target: bool = action != null and c in action.targets
			var shown := str(-delta)
			if multi.has(c):
				popup(c, shown, Color(1.0, 0.92, 0.6), 38, "TOTAL")
			elif crit and is_target:
				popup(c, shown + "!", Color(1.0, 0.78, 0.2), 40, "CRITICAL")
			else:
				popup(c, shown, Color(1, 1, 1) if not context.is_hero(c) else Color(1.0, 0.55, 0.5), 30)
			burst(c, ELEMENT_COLORS.get(element, Color.WHITE), 14 if not crit else 26)
			if context.is_hero(c):
				_shake_hero(c)
			elif visual:
				visual.recoil(c, 14.0 if crit else 8.0)
			big = big or -delta >= c.max_hp * 0.25
		elif delta > 0:
			healed_any = true
			popup(c, "+" + str(delta), Color(0.45, 1.0, 0.55), 28)
			burst(c, Color(0.5, 1.0, 0.6), 12, true)
		# Break
		if bool(c.get_meta("broken", false)) and not before.broken:
			popup(c, "BREAK!", Color(1.0, 0.55, 0.15), 44)
			Sound.play("break")
			big = true
		# new statuses
		var now: Array = c.status_effects.keys()
		for s in now:
			if s not in before.status:
				var sname: String = Skill.StatusEffect.keys()[int(s)] if typeof(s) == TYPE_INT else str(s)
				popup(c, sname.capitalize(), ELEMENT_COLORS.get(STATUS_ELEMENTS.get(sname, "DARK"), Color(0.8, 0.6, 1)), 20, "", 0.5)
		# down
		if before.alive and not c.is_alive():
			Sound.play("hero_down" if context.is_hero(c) else "enemy_down")
			big = true
	for line in lines:
		var l := String(line).to_lower()
		if "weak" in l and action and action.primary_target:
			popup(action.primary_target, "Weak!", Color(1.0, 0.85, 0.3), 24, "", 0.35)
		if "perfect guard" in l:
			Sound.play("perfect_guard")
			if action and action.primary_target:
				popup(action.primary_target, "Perfect Guard!", Color(0.6, 0.9, 1.0), 26)
	# sound for the action itself
	if action:
		match action.type:
			BattleAction.ActionType.DEFEND:
				Sound.play("block")
			BattleAction.ActionType.UNISON:
				Sound.play("ultimate")
		if hurt_any:
			Sound.play("crit" if crit else ("hit_heavy" if big else "hit"))
			if element not in ["", "NONE", "PHYSICAL"]:
				Sound.play(element.to_lower(), -3.0)
		elif healed_any:
			Sound.play("heal")
		elif result and (not result.buffs.is_empty()):
			Sound.play("buff")
		elif result and (not result.debuffs.is_empty() or not result.status_effects.is_empty()):
			Sound.play("debuff")
	elif hurt_any:
		Sound.play("status")
	if crit or big:
		hit_stop(0.09 if crit else 0.06)

func _element_of(action: BattleAction) -> String:
	if action == null:
		return ""
	if action.type == BattleAction.ActionType.SKILL and action.skill_data:
		var s: Skill = action.skill_data
		if s.elements is Array and not s.elements.is_empty():
			var e = s.elements[0]
			return str(e) if typeof(e) == TYPE_STRING else Skill.ElementType.keys()[int(e)]
		if s.element != Skill.ElementType.NONE:
			return Skill.ElementType.keys()[s.element]
	return "PHYSICAL"

# ------------------------------------------------------------------ pieces

## Where a character is on screen (enemy sprite, or the hero's panel / party row).
func anchor(c: CharacterData) -> Vector2:
	if visual and visual.enemy_sprites.has(c):
		var spr: Node2D = visual.enemy_sprites[c]
		if is_instance_valid(spr):
			return spr.get_global_transform_with_canvas().origin + Vector2(0, -40)
	var ctrl := _hero_control(c)
	if ctrl:
		var r := ctrl.get_global_rect()
		return Vector2(r.position.x + min(r.size.x, 260) * 0.75, r.position.y + r.size.y * 0.5)
	return Vector2(240, 200)

func _hero_control(c: CharacterData) -> Control:
	if ui == null:
		return null
	if ui.get("hud") and ui.hud and ui.hud.card_control(c):
		return ui.hud.card_control(c)
	var strip = ui.get("party_strip")
	if strip and is_instance_valid(strip):
		for row in strip.get_children():
			if row.get_meta("hero", null) == c:
				return row
	if ui.player_info and (c == ui.player or (context and context.get_heroes().size() <= 1)):
		return ui.player_info
	return null

## Floating text that pops, rises and fades. `tag` is a small word above it (e.g. CRITICAL).
func popup(c: CharacterData, text: String, color: Color, size: int = 28, tag: String = "", delay: float = 0.0) -> void:
	if not enabled:
		return
	var at := anchor(c) + Vector2(randf_range(-14, 14), randf_range(-6, 6))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	if tag != "":
		box.add_child(_label(tag, color.lightened(0.3), 18, HudStyle.font("tag")))
	box.add_child(_label(text, color, size + 4, HudStyle.font("drip") if size >= 24 else HudStyle.F_BOLD))
	add_child(box)
	box.reset_size()
	box.pivot_offset = box.size * 0.5
	box.position = at - box.size * 0.5
	box.modulate.a = 0.0
	box.scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.tween_property(box, "modulate:a", 1.0, 0.08)
	tw.tween_property(box, "scale", Vector2(1.15, 1.15), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(box, "scale", Vector2.ONE, 0.08)
	tw.set_parallel(true)
	tw.tween_property(box, "position:y", box.position.y - 46, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.1)
	tw.tween_property(box, "modulate:a", 0.0, 0.35).set_delay(0.75)
	tw.chain().tween_callback(box.queue_free)

func _label(text: String, color: Color, size: int, font: Font = null) -> Label:
	var l := Label.new()
	if font:
		l.add_theme_font_override("font", font)
		l.add_theme_color_override("font_shadow_color", Color(HudStyle.PURPLE, 0.9))
		l.add_theme_constant_override("shadow_offset_x", maxi(2, size / 14))
		l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 14))
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", max(4, size / 5))
	return l

## A burst of sparks at a character. `rise` floats them upward (heals).
func burst(c: CharacterData, color: Color, amount: int = 14, rise: bool = false) -> void:
	if not enabled:
		return
	var p := CPUParticles2D.new()
	p.position = anchor(c) + Vector2(0, 20)
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.6
	p.explosiveness = 0.95
	p.direction = Vector2(0, -1)
	p.spread = 70.0 if rise else 180.0
	p.initial_velocity_min = 60.0 if rise else 90.0
	p.initial_velocity_max = 120.0 if rise else 220.0
	p.gravity = Vector2(0, -60) if rise else Vector2(0, 320)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.5
	p.color = color
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color, 1.0))
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func _shake_hero(c: CharacterData) -> void:
	var ctrl := _hero_control(c)
	if ctrl == null:
		return
	var home: Vector2 = ctrl.get_meta("fx_home", ctrl.position)
	ctrl.set_meta("fx_home", home)
	var tw := create_tween()
	for dx in [-7.0, 6.0, -4.0, 2.0, 0.0]:
		tw.tween_property(ctrl, "position", home + Vector2(dx, 0), 0.04)
	var flash := create_tween()
	ctrl.modulate = Color(1.6, 0.6, 0.6)
	flash.tween_property(ctrl, "modulate", Color.WHITE, 0.35)

## Freeze the action for a moment on big hits (real time, ignores time scale).
func hit_stop(seconds: float) -> void:
	if not enabled or _stopping or DisplayServer.get_name() == "headless" or not Sound.setting("hit_pause", true):
		return
	_stopping = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false

## A big centred banner (VICTORY, LEVEL UP...) that swoops in and fades.
func banner(title: String, color: Color, sub: String = "") -> void:
	if not enabled:
		return
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := _label(title, color, 96, HudStyle.font("banner"))
	t.rotation = -0.06
	box.add_child(t)
	if sub != "":
		box.add_child(_label(sub, HudStyle.TEXT, 28, HudStyle.font("tag")))
	add_child(box)
	box.reset_size()
	var vp := get_viewport().get_visible_rect().size
	box.pivot_offset = box.size * 0.5
	box.position = Vector2(vp.x * 0.5, vp.y * 0.36) - box.size * 0.5
	box.scale = Vector2(1.6, 1.6)
	box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.2)
	tw.chain().tween_interval(1.1)
	tw.chain().tween_property(box, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(box.queue_free)

## A speech bubble beside a character for a few seconds.
func bubble(c: CharacterData, line: String) -> void:
	if not enabled:
		return
	for old in get_children():
		if old.has_meta("bubble_for") and old.get_meta("bubble_for") == c:
			old.queue_free()
	var panel := PanelContainer.new()
	panel.set_meta("bubble_for", c)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HudStyle.TEXT, 0.96)
	sb.set_corner_radius_all(0)
	sb.skew = Vector2(0.08, 0)
	HudStyle.hard_shadow(sb, HudStyle.PURPLE, Vector2(4, 4))
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = line
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(min(260, 16 + line.length() * 7), 0)
	l.add_theme_font_override("font", HudStyle.F_MARKER)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", HudStyle.INK)
	panel.add_child(l)
	add_child(panel)
	panel.reset_size()
	var ctrl := _hero_control(c)
	var at: Vector2
	if ctrl:
		var r := ctrl.get_global_rect()
		at = Vector2(r.position.x + 12, r.position.y - panel.size.y - 8)
	else:
		at = anchor(c) + Vector2(-panel.size.x * 0.5, -panel.size.y - 30)
	panel.position = at
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.6 + line.length() * 0.02)
	tw.tween_property(panel, "modulate:a", 0.0, 0.4)
	tw.tween_callback(panel.queue_free)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
