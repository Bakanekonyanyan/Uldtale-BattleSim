# res://ui/SettingsDialog.gd
# Settings: master / effects / music volume, mute, and comfort toggles
# (screen shake, hit pause). Saved to user://settings.cfg straight away.
#   SettingsDialog.open(self)
class_name SettingsDialog
extends RefCounted

static func open(parent: Node) -> AcceptDialog:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 0)
	box.add_theme_constant_override("separation", 10)
	_heading(box, "Sound")
	for row in [["master", "Master"], ["sfx", "Effects"], ["music", "Music"]]:
		_slider(box, row[0], row[1])
	var mute := CheckBox.new()
	mute.text = "Mute everything"
	mute.button_pressed = Sound.muted
	mute.toggled.connect(func(on): Sound.set_muted(on))
	box.add_child(mute)
	_heading(box, "Comfort")
	_toggle(box, "screen_shake", "Screen shake", "The screen shakes on heavy hits.")
	_toggle(box, "hit_pause", "Hit pause", "A split-second freeze on crits and Breaks.")
	_heading(box, "Look")
	_toggle(box, "grit", "Grit overlay", "A grimy grain over the screen. Turn off for a cleaner look.")
	var d := UiKit.info(parent, "Settings", "", 460)
	for c in d.get_children():
		if c is RichTextLabel:
			c.queue_free()
	d.add_child(box)
	d.reset_size()
	return d

static func _heading(box: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", HudStyle.GOLD)
	box.add_child(l)

static func _slider(box: VBoxContainer, bus: String, label: String) -> void:
	var row := HBoxContainer.new()
	var name := Label.new()
	name.text = label
	name.custom_minimum_size = Vector2(90, 0)
	row.add_child(name)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = round(float(Sound.volumes.get(bus, 1.0)) * 100)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(260, 24)
	row.add_child(s)
	var pct := Label.new()
	pct.text = "%d%%" % int(s.value)
	pct.custom_minimum_size = Vector2(50, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(pct)
	s.value_changed.connect(func(v):
		pct.text = "%d%%" % int(v)
		Sound.set_volume(bus, v / 100.0))
	# a sample on release so you can hear the level
	s.drag_ended.connect(func(_changed): Sound.play("hit" if bus != "music" else "ui_open"))
	box.add_child(row)

static func _toggle(box: VBoxContainer, key: String, label: String, tip: String) -> void:
	var c := CheckBox.new()
	c.text = label
	c.tooltip_text = tip
	c.button_pressed = Sound.setting(key, true)
	c.toggled.connect(func(on):
		Sound.set_setting(key, on)
		if key == "grit":
			Grit.refresh())
	box.add_child(c)
