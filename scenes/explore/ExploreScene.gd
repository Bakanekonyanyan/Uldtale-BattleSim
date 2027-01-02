# res://scenes/explore/ExploreScene.gd
# Exploration mode (Etrian Odyssey style): walk a floor tile by tile in first
# person, draw your own map as you go, and find what the floor hides.
#   Move: W/S or Up/Down (step), A/D or Left/Right (turn), Q/E (strafe)
#   M: the map (drawing tools, completion)   Space/Enter: act on this tile
#   The minimap is a drawing board too (like the bottom screen in Etrian
#   Odyssey): 1-7 pick a tool, R turns an icon, Ctrl+Z / Ctrl+Y undo and redo.
# One-way ledges let you slide down but not climb back. Items: warp items
# (Homeward Thread, Waystone) work from here; the rest opens the inventory.
# Fights: random encounters (the danger gauge), Elites that block corridors,
# and the floor boss guarding the stairs down. What you find is carried until
# you rest at a campfire or leave by the exit; you lose it if you fall.
extends Control

const VIEW_RECT := Rect2(16, 56, 820, 470)
const MINIMAP_RECT := Rect2(852, 56, 332, 332)

var player: CharacterData
var loc := ""
var fl := 1
var f: Dictionary = {}
var busy := false
var _steps_since_save := 0

var view: FirstPersonView
var lighting: ExploreLighting
var minimap: MapView
var message: RichTextLabel
var header: Label
var stats: RichTextLabel
var danger_bar: ProgressBar
var carry_label: Label
var action_button: Button
var party_box: HBoxContainer
var flash: ColorRect
var map_overlay: Control
var big_map: MapView
var map_stats: RichTextLabel
var tool_buttons: Array[Button] = []
var brush_buttons: Array[Button] = []
var icon_buttons: Array[Button] = []
var icon_glyphs: Array[Control] = []
var undo_button: Button
var redo_button: Button
var map_title: Label
var floor_prev: Button
var floor_next: Button
const MAP_TOOLS := [["pen", "Pen"], ["edge", "Edge"], ["line", "Line"], ["box", "Box"], ["fill", "Fill"], ["note", "Note"], ["pick", "Pick"]]
const BRUSH_NAMES := ["Plain floor", "Red floor", "Blue floor", "Green floor", "Violet floor", "Grey floor"]
var note_panel: PanelContainer
var note_edit: LineEdit
var note_cell := Vector2i(-1, -1)
var hover_note: RichTextLabel
var spoils_panel: PanelContainer

func _ready() -> void:
	Sound.music("explore")

func set_player(c: CharacterData) -> void:
	player = c
	loc = DungeonStateManager.current_location
	fl = DungeonStateManager.current_floor
	if MapManager.run.is_empty() or String(MapManager.run.get("location", "")) != loc or int(MapManager.run.get("floor", 0)) != fl:
		MapManager.start_run(player, loc, fl)
	f = MapManager.layout(player, loc, fl)
	if view == null:
		_build()
	if minimap.location_id != loc or minimap.floor_num != fl:
		minimap.clear_history()
	_refresh()
	_refresh_map_tools()
	var m = MapManager.state(player, loc, fl)
	if m.icons.is_empty() and String(m.paint).count("f") <= 1:
		_say("A blank map. Draw it as you go: press [b]M[/b] for the map and its tools. Walked tiles are drawn for you.")
	else:
		_describe_tile()
	if String(f.get("intro", "")) != "" and not bool(MapManager.run.get("intro_shown", false)):
		MapManager.run["intro_shown"] = true
		_say("[color=#dfa226][b]%s.[/b][/color] %s" % [String(f.get("name", "")), String(f.intro)])
	if String(MapManager.run.get("tip", "")) != "":
		_say(message.text + "\n[color=#9fd18b]%s[/color]" % String(MapManager.run.tip))
		MapManager.run["tip"] = ""
	if RewardsManager.last_spoils.has("rewards"):
		_show_spoils(RewardsManager.last_spoils)
	RewardsManager.last_spoils = {}

## After a won fight: what it paid (carried until you rest), XP and level-ups.
func _show_spoils(sp: Dictionary) -> void:
	if spoils_panel:
		spoils_panel.queue_free()
	spoils_panel = PanelContainer.new()
	var sb := HudStyle.panel(HudStyle.PANEL, HudStyle.ACCENT, 9)
	sb.tape = 3
	spoils_panel.add_theme_stylebox_override("panel", sb)
	spoils_panel.custom_minimum_size = Vector2(400, 0)
	add_child(spoils_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	spoils_panel.add_child(v)
	var sheet := CardSheet.new()   # the battle cards' taped heading
	sheet.heading("Spoils")
	v.add_child(sheet)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.custom_minimum_size = Vector2(380, 0)
	t.add_theme_font_size_override("normal_font_size", 16)
	var r: Dictionary = sp.get("rewards", {})
	var lines: Array = []
	if int(r.get("currency", 0)) > 0:
		lines.append("[color=#ffd700]%s[/color]" % Currency.format_copper(int(r.currency)))
	for k in r:
		if k in ["currency", "equipment_instances", "xp"]:
			continue
		var it = ItemManager.get_item(String(k))
		lines.append("%s x%d" % [it.display_name if it else String(k).capitalize(), int(r[k])])
	for e in r.get("equipment_instances", []):
		if e:
			lines.append("[color=%s]%s[/color]" % [e.get_rarity_color() if e.has_method("get_rarity_color") else "#ffffff", e.display_name])
	if lines.is_empty():
		lines.append("[color=#a89cb0]Nothing worth carrying.[/color]")
	if int(sp.get("xp", 0)) > 0:
		lines.append("[color=#88ff88]+%d XP[/color]" % int(sp.xp))
	if int(sp.get("level", 0)) > 0:
		lines.append("[color=#9fd18b][b]You reached level %d.[/b][/color]" % int(sp.level))
	for l in sp.get("allies", []):
		lines.append("[color=#9fd18b]%s[/color]" % l)
	lines.append("[color=#a89cb0]Carried until you rest at a campfire or leave. Lost if you fall.[/color]")
	t.text = "\n".join(lines)
	v.add_child(t)
	var ok := Button.new()
	ok.text = "Continue (Enter)"
	ok.focus_mode = Control.FOCUS_NONE
	HudStyle.command_button(ok, 20)
	ok.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ok.custom_minimum_size = Vector2(200, 34)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(_close_spoils)
	v.add_child(ok)
	spoils_panel.reset_size()
	spoils_panel.position = VIEW_RECT.position + (VIEW_RECT.size - spoils_panel.get_combined_minimum_size()) / 2.0
	_refresh()

func _close_spoils() -> void:
	if spoils_panel:
		spoils_panel.queue_free()
		spoils_panel = null

# === BUILD ===

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = HudStyle.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", HudStyle.tape())
	plate.rotation = -0.02
	plate.position = Vector2(16, 8)
	plate.size = Vector2(560, 40)
	add_child(plate)
	header = HudStyle.label_in(HudStyle.font("title"), "", 24, HudStyle.INK)
	header.position = Vector2(34, 12)
	add_child(header)

	view = FirstPersonView.new()
	# lit in its own viewport (ExploreLighting); motes and shafts above it
	lighting = ExploreLighting.new()
	var glow := lighting.attach(view, VIEW_RECT)
	add_child(lighting)
	add_child(glow)

	flash = ColorRect.new()
	flash.color = Color(0.9, 0.1, 0.1, 0.0)
	flash.position = VIEW_RECT.position
	flash.size = VIEW_RECT.size
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)

	var msg_panel := Panel.new()
	msg_panel.add_theme_stylebox_override("panel", HudStyle.panel(HudStyle.PANEL, HudStyle.ACCENT, 9))
	msg_panel.position = Vector2(16, 532)
	msg_panel.size = Vector2(820, 44)
	add_child(msg_panel)
	message = RichTextLabel.new()
	message.bbcode_enabled = true
	message.scroll_active = false
	message.position = Vector2(28, 535)
	message.size = Vector2(800, 36)
	add_child(message)

	# the minimap: draw on it as you walk (it shares tools and undo with the map screen)
	minimap = MapView.new()
	minimap.position = MINIMAP_RECT.position
	minimap.size = MINIMAP_RECT.size
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.editable = true
	minimap.zoomable = true
	minimap.follow = true
	minimap.changed.connect(func():
		stats.text = _stats_text()
		_refresh_map_tools())
	minimap.picked.connect(func(): _sync_tools(minimap))
	minimap.note_requested.connect(func(cell):
		_open_map()
		_edit_note(cell))
	minimap.tooltip_text = "Draw here as you walk: left button paints, right erases, Alt+click picks.\nKeys 1-7 pick a tool, R turns an icon, wheel zooms. M opens the full map."
	add_child(minimap)

	var stat_panel := Panel.new()
	stat_panel.add_theme_stylebox_override("panel", HudStyle.panel(HudStyle.PANEL, Color(0, 0, 0, 0), 4))
	stat_panel.position = Vector2(852, 396)
	stat_panel.size = Vector2(332, 112)
	add_child(stat_panel)
	stats = RichTextLabel.new()
	stats.bbcode_enabled = true
	stats.scroll_active = false
	stats.position = Vector2(864, 402)
	stats.size = Vector2(312, 104)
	stats.add_theme_font_size_override("normal_font_size", 13)
	stats.add_theme_font_size_override("bold_font_size", 14)
	add_child(stats)

	var dl := HudStyle.label("Danger", 13, HudStyle.MUTED)
	dl.position = Vector2(852, 514)
	add_child(dl)
	danger_bar = HudStyle.bar(268, 12, HudStyle.HP)
	danger_bar.position = Vector2(916, 518)
	danger_bar.tooltip_text = "Fills as you walk. When it peaks, monsters find you."
	add_child(danger_bar)
	carry_label = HudStyle.label("", 13, HudStyle.TEXT)
	carry_label.position = Vector2(852, 536)
	carry_label.size = Vector2(332, 40)
	carry_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(carry_label)

	party_box = HBoxContainer.new()
	party_box.position = Vector2(16, 588)
	party_box.add_theme_constant_override("separation", 10)
	add_child(party_box)

	# movement pad (mouse) and commands
	var pad := [["Turn L", Vector2(620, 588), func(): _turn(-1)], ["Step", Vector2(708, 588), func(): _move(0)],
		["Turn R", Vector2(796, 588), func(): _turn(1)], ["Strafe L", Vector2(620, 634), func(): _move(3)],
		["Back", Vector2(708, 634), func(): _move(2)], ["Strafe R", Vector2(796, 634), func(): _move(1)]]
	for p in pad:
		var b := Button.new()
		b.text = String(p[0])
		b.position = p[1]
		b.size = Vector2(84, 40)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(p[2])
		add_child(b)
	action_button = Button.new()
	action_button.position = Vector2(892, 588)
	action_button.size = Vector2(292, 40)
	action_button.focus_mode = Control.FOCUS_NONE
	action_button.pressed.connect(_act)
	add_child(action_button)
	var map_b := Button.new()
	map_b.text = "Map (M)"
	map_b.position = Vector2(892, 634)
	map_b.size = Vector2(142, 40)
	map_b.focus_mode = Control.FOCUS_NONE
	map_b.pressed.connect(_open_map)
	add_child(map_b)
	var items_b := Button.new()
	items_b.text = "Items"
	items_b.position = Vector2(1042, 634)
	items_b.size = Vector2(142, 40)
	items_b.focus_mode = Control.FOCUS_NONE
	items_b.pressed.connect(func(): _open_items(items_b))
	add_child(items_b)
	var hint := HudStyle.label("W/S step  ·  A/D turn  ·  Q/E strafe  ·  M map  ·  Space act  ·  1-7 draw tools", 12, HudStyle.MUTED)
	hint.position = Vector2(620, 684)
	add_child(hint)

# === REFRESH ===

func _refresh() -> void:
	var pos: Vector2i = MapManager.run.pos
	var face := int(MapManager.run.facing)
	header.text = "%s  ·  Floor %d" % [LocationManager.get_display_name(loc), fl]
	if String(f.get("name", "")) != "":
		header.text += "  ·  " + String(f.name)
	var s = FloorGen.settings(loc)
	view.show_tile(f, pos, face, int(s.get("view_depth", 3)), s.get("theme", {}), {
		"wall": func(c, dir): return MapManager.sees_wall(player, loc, fl, c, dir),
		"door": func(c, dir): return MapManager.is_door(player, loc, fl, c, dir),
		"shortcut": func(c, dir): return MapManager.is_shortcut(player, loc, fl, c, dir),
		"hidden": func(c, dir): return MapManager.is_hidden(player, loc, fl, c, dir),
		"elite": func(c): return MapManager.elite_at(c) != "",
		"elite_look": func(c): return MapManager.elite_look_at(c),
		"ledge": func(c, dir): return MapManager.ledge_dir(player, loc, fl, c, dir),
		"stalker": func(c): return MapManager.elite_at(c) == MapManager.STALKER,
		"alert": func(c): return MapManager.elite_at(c) != "" and bool(MapManager.run.elites[MapManager.elite_at(c)].get("alert", false)),
		"done": func(c): return MapManager.is_done(player, loc, fl, c)})
	minimap.setup(player, loc, fl)
	minimap.set_player_pos(pos, face)
	stats.text = _stats_text()
	var r = MapManager.danger_ratio()
	HudStyle.set_bar(danger_bar, r, 1.0, Color("#4f8df0").lerp(Color("#e0503c"), r) if r < 0.6 else Color("#e8b84a").lerp(Color("#e0503c"), (r - 0.6) / 0.4))
	var bank: Dictionary = MomentumSystem.momentum_loot_accumulated
	var n_items := 0
	for k in bank.get("items", {}):
		n_items += int(bank.items[k])
	n_items += bank.get("equipment_instances", []).size()
	carry_label.text = "Carrying %s, %d item%s  ·  Momentum %d" % [Currency.format_copper(int(bank.get("currency", 0))), n_items, "" if n_items == 1 else "s", MomentumSystem.get_momentum()]
	var sd := MapManager.stalker_distance(player, pos)
	if MapManager.has_stalker():
		carry_label.text += "\n%s: %s" % [MapManager.stalker_name(loc).capitalize(), ("%d steps away" % sd) if sd >= 0 else "can't reach you"]
		carry_label.add_theme_color_override("font_color", Color("#c77dff") if sd >= 0 and sd <= 8 else HudStyle.TEXT)
	else:
		carry_label.remove_theme_color_override("font_color")
	_refresh_party()
	_refresh_action()

func _stats_text() -> String:
	var c = MapManager.completion(player, loc, fl)
	var weights: Dictionary = MapManager.cfg().get("completion", {})
	var t = "[b][color=#dfa226]Map %d%%[/color][/b]\n" % int(round(float(c.total) * 100))
	var parts: Array = []
	for cat in MapManager.CATEGORIES:
		parts.append("%s [b]%d%%[/b]" % [String(weights.get(cat, {}).get("label", cat)), int(round(float(c[cat]) * 100))])
	t += "  ".join(parts.slice(0, 3)) + "\n" + "  ".join(parts.slice(3))
	return t

func _refresh_party() -> void:
	for ch in party_box.get_children():
		ch.queue_free()
	var crew: Array = [player]
	crew.append_array(PartyManager.battle_allies())
	for c in crew:
		var card := Panel.new()
		card.custom_minimum_size = Vector2(188, 104)
		var csb := HudStyle.panel(HudStyle.ACCENT.darkened(0.12) if c == player else HudStyle.PANEL, Color(0, 0, 0, 0), 20 + crew.find(c) * 5)
		csb.cap_color = HudStyle.GOLD if c == player else HudStyle.PURPLE
		if c == player:
			csb.shadow_color = HudStyle.PURPLE
		card.add_theme_stylebox_override("panel", csb)
		var nm := HudStyle.label_in(HudStyle.font("tag"), String(c.name), 19, HudStyle.GOLD if c == player else HudStyle.TEXT, 3)
		nm.position = Vector2(10, 6)
		card.add_child(nm)
		var rows := [["HP", c.current_hp, c.max_hp, HudStyle.HP], ["MP", c.current_mp, c.max_mp, HudStyle.MP], ["SP", c.current_sp, c.max_sp, HudStyle.SP]]
		for i in range(rows.size()):
			var r: Array = rows[i]
			var l := HudStyle.label("%s %d/%d" % [r[0], int(r[1]), int(r[2])], 13, HudStyle.MUTED)
			l.position = Vector2(10, 30 + i * 23)
			card.add_child(l)
			var bar := HudStyle.bar(80, 8, r[3])
			bar.position = Vector2(98, 36 + i * 23)
			HudStyle.set_bar(bar, float(r[1]), float(max(1, int(r[2]))), HudStyle.HP_LOW if r[0] == "HP" and float(r[1]) < float(r[2]) * 0.3 else r[3])
			card.add_child(bar)
		var st := FieldStatus.short(c)
		var sl := HudStyle.label(st if st != "" else "No status effects", 11, Color("#c7a6ff") if st != "" else HudStyle.MUTED)
		sl.position = Vector2(10, 84)
		sl.size = Vector2(170, 16)
		sl.clip_text = true
		card.add_child(sl)
		# tap the card: statuses with steps left, and what each does
		var open := Button.new()
		open.flat = true
		open.focus_mode = Control.FOCUS_NONE
		open.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		open.tooltip_text = "%s: status effects" % c.name
		open.set_anchors_preset(Control.PRESET_FULL_RECT)
		var who: CharacterData = c
		open.pressed.connect(func(): FieldStatus.open(self, who))
		card.add_child(open)
		party_box.add_child(card)

func _refresh_action() -> void:
	var a = _action_here()
	action_button.text = String(a.get("text", "Nothing here"))
	action_button.disabled = String(a.get("id", "")) == ""

## What you can do on this tile: {id, text}
func _action_here() -> Dictionary:
	var pos: Vector2i = MapManager.run.pos
	var ft = MapManager.feature_at(player, loc, fl, pos)
	if MapManager.shortcut_ahead(player, loc, fl, pos, int(MapManager.run.facing)).x >= 0:
		return {"id": "shortcut", "text": "Clear the Shortcut"}
	var asker := DriveQuests.find_here(player, loc, fl, pos)
	if not asker.is_empty():
		return {"id": "quest", "text": "Search here (%s's request)" % String(asker.name)}
	if ft.is_empty():
		return {}
	var done = MapManager.is_done(player, loc, fl, pos)
	var s = FloorGen.settings(loc)
	match String(ft.type):
		"exit": return {"id": "exit", "text": "Return to Town"}
		"stairs": return {"id": "descend", "text": "Descend to Floor %d" % (fl + 1)} if done else {}
		"campfire":
			var camper := CampfireMeet.at(player, pos)
			if not camper.is_empty():
				return {"id": "meet", "text": "Talk to %s" % String(camper.name)}
			return {} if done else {"id": "rest", "text": "Rest at the Campfire"}
		"chest": return {} if done else {"id": "chest", "text": "Open the Chest"}
		"gather": return {"text": "Picked clean today"} if done else {"id": "gather", "text": "Gather (%s)" % String(s.get("gather_name", "Gathering spot"))}
	return {}

func _say(t: String) -> void:
	message.text = t

## A line about this tile, or what lies just ahead, plus your note here if any.
func _describe_tile() -> void:
	_describe_ground()
	var n := MapManager.note_at(MapManager.state(player, loc, fl), MapManager.run.pos)
	if n != "":
		var line := "[color=#dfa226]Your note:[/color] [i]%s[/i]" % _bb_safe(n)
		message.text = line if message.text.strip_edges() == "" else message.text + "   " + line

## Player text shown in a RichTextLabel: no BBCode tags.
static func _bb_safe(t: String) -> String:
	return t.replace("[", "[lb]")

func _describe_ground() -> void:
	var pos: Vector2i = MapManager.run.pos
	var face := int(MapManager.run.facing)
	var here = MapManager.feature_at(player, loc, fl, pos)
	var s = FloorGen.settings(loc)
	if not here.is_empty():
		var done = MapManager.is_done(player, loc, fl, pos)
		match String(here.type):
			"exit": _say("The way back to town. [color=#a89cb0]Leaving pays out what you carry.[/color]")
			"stairs": _say("Stairs lead down. The guardian is gone." if done else "")
			"campfire": _say("A campfire. [color=#a89cb0]Rest to heal and bank what you carry.[/color]" if not done else "The fire has burned low.")
			"chest": _say(("[color=#9fd3c7]A hidden chest![/color]" if bool(here.get("secret", false)) else "A chest.") if not done else "An empty chest.")
			"gather": _say("%s.%s" % [String(s.get("gather_name", "A gathering spot")), "" if not done else " [color=#a89cb0]Picked clean for today.[/color]"])
		return
	var ahead: Vector2i = pos + FloorGen.DIRS[face]
	var clear := not MapManager.sees_wall(player, loc, fl, pos, face)
	if clear and MapManager.elite_at(ahead) != "":
		_say("[color=#f0956f]Something big blocks the path ahead.[/color] Step forward to fight it.")
		return
	var cut = MapManager.shortcut_ahead(player, loc, fl, pos, face)
	if cut.x >= 0:
		_say("Tangled branches, loose enough to clear from this side. [color=#a89cb0]A shortcut?[/color]")
		return
	if cut.x == -2:
		_say("[color=#a89cb0]Tangled branches. They look loose from the other side.[/color]")
		return
	if MapManager.is_hidden(player, loc, fl, pos, face) and RandomManager.randf() < 0.35:
		_say("[color=#9fd3c7]You feel a faint draft through the %s ahead.[/color]" % String(s.get("wall_name", "wall")))
		return
	if MapManager.is_door(player, loc, fl, pos, face):
		_say("A door.")
		return
	var ow := MapManager.ledge_dir(player, loc, fl, pos, face)
	if ow == face:
		_say("The ground drops away ahead: a %s. [color=#a89cb0]You can slide down, but not climb back.[/color]" % _ledge_name())
		return
	if ow == (face + 2) % 4:
		_say("[color=#a89cb0]A %s rises ahead, too steep to climb from this side.[/color]" % _ledge_name())
		return
	var ft = MapManager.feature_at(player, loc, fl, ahead) if clear and not MapManager.is_door(player, loc, fl, pos, face) else {}
	if not ft.is_empty() and not MapManager.is_done(player, loc, fl, ahead):
		match String(ft.type):
			"stairs": _say("[color=#c77dff]The floor's guardian waits by the stairs down.[/color]")
			"chest": _say("A chest lies ahead.")
			"campfire": _say("Firelight ahead.")
			_: _say("")
		return
	if MapManager.sees_wall(player, loc, fl, pos, face):
		_say("[color=#a89cb0]A %s blocks the way.[/color]" % String(s.get("wall_name", "wall")))
	elif _stalker_line() != "":
		_say(_stalker_line())
	elif MapManager.elites_near(pos, 3) > 0:
		_say("[color=#f0956f]Heavy footsteps, close by...[/color]")
	else:
		_say("")

# === MOVING ===

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo and event.keycode in [KEY_M, KEY_SPACE, KEY_ENTER]:
		return
	if spoils_panel:   # the spoils card first: any confirm or move key closes it
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_E, KEY_W, KEY_UP]:
			_close_spoils()
		get_viewport().set_input_as_handled()
		return
	if map_overlay and map_overlay.visible:
		if note_panel and note_panel.visible:
			if event.keycode == KEY_ESCAPE:
				_close_note()
				get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_M, KEY_ESCAPE]:
			_close_map()
			get_viewport().set_input_as_handled()
		elif _drawing_key(event):
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_PAGEUP or event.keycode == KEY_PAGEDOWN:
			_view_floor(1 if event.keycode == KEY_PAGEDOWN else -1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_0:
			big_map.reset_view()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_C:
			_center_big_map()
			get_viewport().set_input_as_handled()
		return
	if _drawing_key(event):
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_W, KEY_UP: _move(0)
		KEY_S, KEY_DOWN: _move(2)
		KEY_A, KEY_LEFT: _turn(-1)
		KEY_D, KEY_RIGHT: _turn(1)
		KEY_Q: _move(3)
		KEY_E: _move(1)
		KEY_M: _open_map()
		KEY_SPACE, KEY_ENTER: _act()
		_: return
	get_viewport().set_input_as_handled()

## Keys that work on the map screen and on the minimap alike: undo/redo,
## 1-7 for the tools, R to turn the icon you are placing.
func _drawing_key(event: InputEventKey) -> bool:
	if event.ctrl_pressed and event.keycode == KEY_Z:
		_map_undo(event.shift_pressed)
	elif event.ctrl_pressed and event.keycode == KEY_Y:
		_map_undo(true)
	elif event.keycode >= KEY_1 and event.keycode < KEY_1 + MAP_TOOLS.size() and not event.ctrl_pressed:
		_pick_tool(MAP_TOOLS[event.keycode - KEY_1][0])
	elif event.keycode == KEY_R and not event.ctrl_pressed:
		_turn_icon()
	else:
		return false
	return true

func _turn(dir: int) -> void:
	if busy or player == null:
		return
	MapManager.run["facing"] = (int(MapManager.run.facing) + dir + 4) % 4
	MapManager.reveal(player, loc, fl, MapManager.run.pos, int(MapManager.run.facing), MapManager.auto_path(player), MapManager.auto_walls(player))
	_refresh()
	_describe_tile()

## Step relative to facing: 0 forward, 1 right, 2 back, 3 left.
func _move(rel: int) -> void:
	if busy or player == null:
		return
	var pos: Vector2i = MapManager.run.pos
	var face := int(MapManager.run.facing)
	var dir := (face + rel) % 4
	var to: Vector2i = pos + FloorGen.DIRS[dir]
	var why := MapManager.blocked_by(player, loc, fl, pos, dir)
	if why != "":
		view.bump()
		Sound.play("ui_error", -8.0)
		match why:
			"shortcut":
				_say("[color=#a89cb0]Tangled branches. Face them and look for a way to clear them.[/color]")
			"ledge":
				_say("[color=#a89cb0]A %s, too steep to climb from here. Find another way round.[/color]" % _ledge_name())
			_:
				_say("[color=#a89cb0]A %s blocks the way.[/color]" % String(FloorGen.settings(loc).get("wall_name", "wall")))
		return
	var slid := MapManager.ledge_dir(player, loc, fl, pos, dir) >= 0
	var elite_key := MapManager.elite_at(to)
	if elite_key == MapManager.STALKER:
		_fight("stalker", Vector2i(-1, -1), "[color=#c77dff][b]You walk straight into %s![/b][/color]" % MapManager.stalker_name(loc))
		return
	if elite_key != "":
		_fight("elite", MapManager.parse_ck(elite_key), "[color=#f0956f]An Elite bars the way![/color]")
		return
	var found_secret := false
	if MapManager.is_hidden(player, loc, fl, pos, dir):
		MapManager.find_secret(player, loc, fl, pos, dir)
		found_secret = true
	var ft = MapManager.feature_at(player, loc, fl, to)
	if not ft.is_empty() and not MapManager.is_done(player, loc, fl, to):
		if String(ft.type) == "stairs":
			UiKit.confirm(self, "Floor Guardian", "The floor's guardian stands before the stairs down.\nBeat it to open the way to floor %d." % (fl + 1), "Fight", func(): _fight("boss", to, "[color=#c77dff]The guardian attacks![/color]"))
			return
	MapManager.run["pos"] = to
	MapManager.reveal(player, loc, fl, to, face, MapManager.auto_path(player), MapManager.auto_walls(player))
	# poison, burn, bleed... tick with each step (FieldStatus)
	var crew: Array = [player]
	crew.append_array(PartyManager.battle_allies())
	for line in FieldStatus.step(crew):
		_say("[color=#c7a6ff]%s[/color]" % line)
	Sound.play("ui_hover", -14.0, 0.8 + RandomManager.randf() * 0.2)
	_steps_since_save += 1
	if _steps_since_save >= 15:
		_steps_since_save = 0
		SaveManager.save_game(player)
	# the Elites move when you do
	var caught := MapManager.move_elites(player, to)
	if caught == MapManager.STALKER:
		_refresh()
		_fight("stalker", Vector2i(-1, -1), "[color=#c77dff][b]%s catches you![/b][/color]" % MapManager.stalker_name(loc).capitalize())
		return
	if caught != "":
		_refresh()
		_fight("elite", MapManager.parse_ck(caught), "[color=#f0956f]An Elite catches up with you![/color]")
		return
	var here_ft: Dictionary = MapManager.feature_at(player, loc, fl, to)
	var safe = not here_ft.is_empty() and String(here_ft.type) != "elite"
	if not safe and MapManager.step_danger(loc):
		_refresh()
		_fight("random", Vector2i(-1, -1), "[color=#e0503c][b]Enemies![/b][/color]")
		return
	_refresh()
	_describe_tile()
	if MapManager.run.get("stalker_arrived", false):
		MapManager.run.erase("stalker_arrived")
		Sound.play("turn")
		_say("[color=#c77dff][b]You feel watched.[/b] %s has followed you in, and it is hunting you.[/color] [color=#a89cb0]It can't reach you on a safe tile.[/color]" % MapManager.stalker_name(loc).capitalize())
	if slid and not found_secret:
		_say("You slide down the %s. [color=#a89cb0]No climbing back up this way.[/color]" % _ledge_name())
	if found_secret:
		Sound.play("link")
		_say("[color=#9fd3c7][b]The %s gives way: a hidden path![/b][/color] [color=#a89cb0]Secrets never show on maps the Guild sells.[/color]" % String(FloorGen.settings(loc).get("wall_name", "wall")))

## A warning while the Stalker is near ("" when it isn't close).
func _stalker_line() -> String:
	var d := MapManager.stalker_distance(player, MapManager.run.pos)
	if d < 0 or d > 8:
		return ""
	if d <= 3:
		return "[color=#c77dff][b]%s is almost on you.[/b][/color]" % MapManager.stalker_name(loc).capitalize()
	return "[color=#c77dff]Something is following you.[/color]"

func _ledge_name() -> String:
	return String(FloorGen.settings(loc).get("ledge_name", "steep bank"))

func _fight(kind: String, tile: Vector2i, line: String) -> void:
	busy = true
	_say(line)
	Sound.play("turn")
	flash.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.45, 0.12)
	tw.tween_property(flash, "color:a", 0.0, 0.3)
	await get_tree().create_timer(0.55).timeout
	SaveManager.save_game(player)
	SceneManager.start_explore_battle(kind, tile)

# === ACTIONS ===

func _act() -> void:
	if busy or player == null:
		return
	var a = _action_here()
	var pos: Vector2i = MapManager.run.pos
	match String(a.get("id", "")):
		"exit":
			busy = true
			SaveManager.save_game(player)
			if _carrying():
				SceneManager.explore_rest()
			else:
				SceneManager.change_to_town(player)
		"descend":
			if not SceneManager.explore_descend(player):
				_say("[color=#a89cb0]You can't go deeper yet (your Adventurer rank, or the last floor).[/color]")
		"rest":
			busy = true
			MapManager.run.camps[MapManager.ck(pos)] = true
			SaveManager.save_game(player)
			SceneManager.explore_rest()
		"meet":
			var npc := CampfireMeet.at(player, pos)
			if npc.is_empty():
				return
			busy = true
			var pick: String = await EncounterManager.choice(self, String(npc.name), CampfireMeet.greeting(player, npc), CampfireMeet.options(player, npc))
			_say(CampfireMeet.resolve(player, npc, pick, loc, fl))
			busy = false
			SaveManager.save_game(player)
			_refresh()
		"quest":
			var asker := DriveQuests.find_here(player, loc, fl, pos)
			if asker.is_empty():
				return
			Sound.play("loot")
			_say("[color=#ffd166]%s[/color]" % DriveQuests.search(player, asker))
			SaveManager.save_game(player)
			_refresh()
		"shortcut":
			var cut := MapManager.shortcut_ahead(player, loc, fl, pos, int(MapManager.run.facing))
			MapManager.open_shortcut(player, loc, fl, cut)
			MapManager.reveal(player, loc, fl, pos, int(MapManager.run.facing), MapManager.auto_path(player), MapManager.auto_walls(player))
			Sound.play("hit_heavy")
			_say("[color=#d8c060]You hack through the tangle. A shortcut, and it stays open.[/color]")
			SaveManager.save_game(player)
			_refresh()
		"chest":
			var loot = MapManager.open_chest(player, loc, fl, pos)
			Sound.play("loot")
			_say("Inside: %s [color=#a89cb0](carried until you rest)[/color]" % _loot_text(loot))
			SaveManager.save_game(player)
			_refresh()
		"gather":
			var got = MapManager.gather(player, loc, fl, pos)
			Sound.play("coin")
			_say("Gathered: %s [color=#a89cb0](carried until you rest)[/color]" % (_loot_text(got) if not got.is_empty() else "nothing useful"))
			SaveManager.save_game(player)
			_refresh()

# === ITEMS (warps and restoratives) ===

## The Items button: warp items, then restoratives (potions etc.), then the inventory.
func _open_items(anchor: Control) -> void:
	if busy or player == null:
		return
	var items := MapManager.field_items(player)
	var meds := MapManager.field_consumables(player)
	if items.is_empty() and meds.is_empty():
		_open_inventory()
		return
	var pm := PopupMenu.new()
	pm.add_theme_font_size_override("font_size", 16)
	pm.add_theme_constant_override("icon_max_width", 32)
	for i in range(items.size()):
		var it: Dictionary = items[i]
		var icon_path := "res://assets/Images/explore/items/%s.png" % String(it.id)
		if ResourceLoader.exists(icon_path):
			pm.add_icon_item(load(icon_path), "Use %s (x%d)" % [String(it.name), int(it.count)], i)
		else:
			pm.add_item("Use %s (x%d)" % [String(it.name), int(it.count)], i)
		pm.set_item_tooltip(pm.get_item_index(i), ItemTips.effect_line(ItemManager.get_item(String(it.id))))
	if not meds.is_empty():
		if not items.is_empty():
			pm.add_separator()
		for j in range(meds.size()):
			var m: Dictionary = meds[j]
			pm.add_item("%s (x%d)%s" % [String(m.name), int(m.count), "  - whole party" if m.all else ""], 500 + j)
			pm.set_item_tooltip(pm.get_item_index(500 + j), ItemTips.effect_line(ItemManager.get_item(String(m.id))))
	pm.add_separator()
	pm.add_item("Inventory...", 999)
	pm.id_pressed.connect(func(id: int):
		if id == 999:
			_open_inventory()
		elif id >= 500 and id - 500 < meds.size():
			_use_med(meds[id - 500])
		elif id < items.size():
			use_field_item(String(items[id].id)))
	pm.popup_hide.connect(pm.queue_free)
	add_child(pm)
	pm.reset_size()
	pm.popup(Rect2i(Vector2i(anchor.global_position) - Vector2i(0, pm.size.y + 4), Vector2i(int(anchor.size.x), 0)))

func _crew() -> Array:
	var crew: Array = [player]
	crew.append_array(PartyManager.battle_allies())
	return crew

## A restorative: party-wide ones apply at once, single-target ones ask who
## (straight away when you're on your own).
func _use_med(m: Dictionary) -> void:
	var crew := _crew()
	if m.all or crew.size() == 1:
		use_consumable(String(m.id), 0)
		return
	var it = ItemManager.get_item(String(m.id))
	var pm := PopupMenu.new()
	pm.add_theme_font_size_override("font_size", 16)
	for i in range(crew.size()):
		var c: CharacterData = crew[i]
		pm.add_item("%s   HP %d/%d  MP %d/%d  SP %d/%d" % [c.name, c.current_hp, c.max_hp, c.current_mp, c.max_mp, c.current_sp, c.max_sp], i)
		pm.set_item_disabled(i, not MapManager.item_helps(it, c))
	pm.id_pressed.connect(func(id: int): use_consumable(String(m.id), id))
	pm.popup_hide.connect(pm.queue_free)
	add_child(pm)
	pm.reset_size()
	pm.popup(Rect2i(Vector2i(16, 588) - Vector2i(0, pm.size.y + 4), Vector2i(0, 0)))

## Use a potion or other restorative on crew[target] (or everyone).
func use_consumable(item_id: String, target := 0) -> bool:
	if busy or player == null:
		return false
	var r := MapManager.use_consumable(player, _crew(), item_id, target)
	if r.ok:
		Sound.play("heal")
		_say("[color=#9fe0a0]%s[/color]" % String(r.reason))
		SaveManager.save_game(player)
		_refresh()
	else:
		_say("[color=#a89cb0]%s[/color]" % String(r.reason))
	return bool(r.ok)

func _open_inventory() -> void:
	SaveManager.save_game(player)
	SceneManager.change_to_inventory(player)

## Use a warp item. Returns false (and keeps the item) if it can't work here,
## or when it first needs you to pick a campfire.
func use_field_item(item_id: String, camp_index := -1) -> bool:
	if busy or player == null:
		return false
	var it = ItemManager.get_item(item_id)
	if it == null or player.inventory.get_quantity(item_id) <= 0:
		return false
	match String(it.field_use):
		"warp_town":
			MapManager.spend_field_item(player, item_id)
			busy = true
			Sound.play("link")
			_say("[color=#9fd3c7]You pull the %s. It reels you home.[/color]" % it.display_name)
			SaveManager.save_game(player)
			if _carrying():
				SceneManager.explore_rest()
			else:
				SceneManager.change_to_town(player)
			return true
		"warp_camp":
			var camps := MapManager.warp_camps(player, loc, fl)
			if camps.is_empty():
				_say("[color=#a89cb0]The %s stays cold: your map marks no campfire on this floor. Mark one with the Campfire icon.[/color]" % it.display_name)
				return false
			if camp_index < 0 and camps.size() > 1:
				_pick_camp(item_id, camps)
				return false
			var to: Vector2i = camps[clamp(camp_index, 0, camps.size() - 1)]
			MapManager.spend_field_item(player, item_id)
			MapManager.warp_to(player, to)
			Sound.play("link")
			flash.color = Color(0.6, 0.9, 1.0, 0.0)
			var tw := create_tween()
			tw.tween_property(flash, "color:a", 0.5, 0.1)
			tw.tween_property(flash, "color:a", 0.0, 0.35)
			tw.tween_callback(func(): flash.color = Color(0.9, 0.1, 0.1, 0.0))
			_refresh()
			_say("[color=#9fd3c7]The %s flares. You stand by the campfire.[/color]" % it.display_name)
			SaveManager.save_game(player)
			return true
	return false

## Several marked campfires: pick one (named by where it lies from you).
func _pick_camp(item_id: String, camps: Array) -> void:
	var pm := PopupMenu.new()
	pm.add_theme_font_size_override("font_size", 14)
	var here: Vector2i = MapManager.run.pos
	for i in range(camps.size()):
		var c: Vector2i = camps[i]
		pm.add_item("Campfire to the %s (%d tiles)" % [_compass(c - here), abs(c.x - here.x) + abs(c.y - here.y)], i)
	pm.id_pressed.connect(func(id: int): use_field_item(item_id, id))
	pm.popup_hide.connect(pm.queue_free)
	add_child(pm)
	pm.reset_size()
	pm.popup(Rect2i(Vector2i(892, 400), Vector2i(292, 0)))

## "north-east", "south", ... for an offset on the map (north is up).
static func _compass(v: Vector2i) -> String:
	var ns := "north" if v.y < 0 else ("south" if v.y > 0 else "")
	var ew := "west" if v.x < 0 else ("east" if v.x > 0 else "")
	if abs(v.y) > abs(v.x) * 2:
		ew = ""
	elif abs(v.x) > abs(v.y) * 2:
		ns = ""
	if ns != "" and ew != "":
		return ns + "-" + ew
	return ns + ew if ns + ew != "" else "here"

func _carrying() -> bool:
	var bank: Dictionary = MomentumSystem.momentum_loot_accumulated
	return int(bank.get("currency", 0)) > 0 or not bank.get("items", {}).is_empty() or not bank.get("equipment_instances", []).is_empty()

func _loot_text(loot: Dictionary) -> String:
	var parts: Array = []
	if int(loot.get("currency", 0)) > 0:
		parts.append(Currency.format_copper(int(loot.currency)))
	for k in loot:
		if k in ["currency", "equipment_instances", "xp"]:
			continue
		var it = ItemManager.get_item(String(k))
		parts.append("%s x%d" % [it.display_name if it else String(k).capitalize(), int(loot[k])])
	for e in loot.get("equipment_instances", []):
		parts.append(String(e.display_name) if e else "gear")
	return ", ".join(parts) if not parts.is_empty() else "nothing"

# === THE MAP ===

func _open_map() -> void:
	if busy or player == null:
		return
	if map_overlay == null:
		_build_map()
	big_map.set_player_pos(MapManager.run.pos, int(MapManager.run.facing))
	_show_floor(fl)
	map_overlay.visible = true
	Sound.play("ui_open")

func _close_map() -> void:
	_close_note()
	map_overlay.visible = false
	SaveManager.save_game(player)
	Sound.play("ui_close")
	_refresh()

func _build_map() -> void:
	map_overlay = Control.new()
	map_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(map_overlay)
	var dim := ColorRect.new()
	dim.color = HudStyle.INK   # solid: the walk screen's buttons mustn't show through
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_overlay.add_child(dim)
	var title_tape := PanelContainer.new()   # the map's name on mustard tape, like every screen title
	title_tape.add_theme_stylebox_override("panel", HudStyle.tape(11))
	title_tape.position = Vector2(14, 4)
	title_tape.rotation = -0.01
	title_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_overlay.add_child(title_tape)
	map_title = HudStyle.label_in(HudStyle.font("title"), "", 24, HudStyle.INK)
	title_tape.add_child(map_title)

	big_map = MapView.new()
	big_map.editable = true
	big_map.zoomable = true
	big_map.share_history(minimap)
	big_map.picked.connect(func(): _sync_tools(big_map))
	big_map.position = Vector2(300, 44)
	big_map.size = Vector2(640, 640)
	big_map.changed.connect(func():
		map_stats.text = _map_stats_text()
		_refresh_map_tools())
	big_map.note_requested.connect(_edit_note)
	big_map.hovered.connect(_show_hover_note)
	map_overlay.add_child(big_map)
	hover_note = RichTextLabel.new()
	hover_note.bbcode_enabled = true
	hover_note.fit_content = true
	hover_note.scroll_active = false
	hover_note.position = Vector2(300, 690)
	hover_note.size = Vector2(640, 26)
	hover_note.add_theme_font_size_override("normal_font_size", 13)
	hover_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_overlay.add_child(hover_note)

	var lp := Panel.new()
	lp.add_theme_stylebox_override("panel", HudStyle.panel(HudStyle.PANEL, Color(0, 0, 0, 0), 6))
	lp.position = Vector2(16, 44)
	lp.size = Vector2(270, 640)
	map_overlay.add_child(lp)
	var y := 52
	var head := func(text: String, at_y: int) -> void:
		var l := HudStyle.label(text, 14, HudStyle.GOLD)
		l.position = Vector2(28, at_y)
		map_overlay.add_child(l)
	# tools (keys 1-7)
	head.call("Tools  (keys 1-7)", y)
	y += 24
	for i in range(MAP_TOOLS.size()):
		var e: Array = MAP_TOOLS[i]
		var b := _map_button(String(e[1]), Vector2(28 + (i % 4) * 62, y + (i / 4) * 36), Vector2(60, 32))
		b.set_meta("tool", e[0])
		b.tooltip_text = String(MAP_TOOL_TIPS.get(e[0], ""))
		b.pressed.connect(func(): _pick_tool(String(e[0])))
		tool_buttons.append(b)
	y += 80
	# brush: six floor colours, wall, erase
	head.call("Paint", y)
	y += 24
	for i in range(MapManager.TINTS + 2):
		var key := "t%d" % i if i < MapManager.TINTS else ("wall" if i == MapManager.TINTS else "erase")
		var b := _map_button("" if i < MapManager.TINTS + 1 else "X", Vector2(28 + i * 31, y), Vector2(29, 29))
		var col: Color = MapView.TINT_COLORS[i] if i < MapManager.TINTS else (MapView.WALL if key == "wall" else MapView.BLANK)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, HudStyle.frame(col, Color.WHITE if st.ends_with("pressed") else HudStyle.GOLD_DIM, 3 if st.ends_with("pressed") else 1, 0.0, 3))
		b.set_meta("brush", key)
		b.tooltip_text = BRUSH_NAMES[i] if i < MapManager.TINTS else ("Wall" if key == "wall" else "Erase (or right-click with any tool)")
		b.pressed.connect(func(): _pick_brush(key))
		brush_buttons.append(b)
	y += 38
	# icons: pick one, then click tiles
	head.call("Icons  (R turns arrows and doors)", y)
	y += 24
	var per_row := 6
	for i in range(MapManager.ICONS.size()):
		var ic: String = MapManager.ICONS[i]
		var b := _map_button("", Vector2(28 + (i % per_row) * 41, y + (i / per_row) * 41), Vector2(39, 39))
		b.set_meta("icon", ic)
		b.tooltip_text = String(MapManager.ICON_NAMES.get(ic, ic))
		var glyph := Control.new()
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
		glyph.draw.connect(func(): MapView.draw_icon(glyph, ic, glyph.size * 0.5, 30.0, minimap.icon_dir if ic in MapManager.DIR_ICONS else 1))
		b.add_child(glyph)
		icon_glyphs.append(glyph)
		b.pressed.connect(func(): _pick_tool(ic))
		icon_buttons.append(b)
	y += ((MapManager.ICONS.size() + per_row - 1) / per_row) * 41 + 8
	# undo / redo
	undo_button = _map_button("Undo (Ctrl+Z)", Vector2(28, y), Vector2(122, 32))
	undo_button.pressed.connect(func(): _map_undo(false))
	redo_button = _map_button("Redo (Ctrl+Y)", Vector2(152, y), Vector2(122, 32))
	redo_button.pressed.connect(func(): _map_undo(true))
	for b in [undo_button, redo_button]:
		b.toggle_mode = false
	y += 38
	# view: zoom with the wheel, drag with the middle button
	var fit := _map_button("Whole floor (0)", Vector2(28, y), Vector2(122, 30))
	fit.toggle_mode = false
	fit.tooltip_text = "Zoom out to the whole floor. Mouse wheel zooms in; drag with the middle button."
	fit.pressed.connect(func(): big_map.reset_view())
	var ctr := _map_button("Find me (C)", Vector2(152, y), Vector2(122, 30))
	ctr.toggle_mode = false
	ctr.tooltip_text = "Scroll the zoomed map to where you stand."
	ctr.pressed.connect(_center_big_map)
	y += 40
	for opt in [["auto_path", "Auto-path: draw tiles you walk"], ["auto_walls", "Auto-walls: draw walls you see"]]:
		var cb := CheckBox.new()
		cb.text = String(opt[1])
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = MapManager.auto_path(player) if opt[0] == "auto_path" else MapManager.auto_walls(player)
		cb.position = Vector2(28, y)
		cb.add_theme_font_size_override("font_size", 13)
		cb.toggled.connect(func(on): MapManager.set_setting(player, String(opt[0]), on))
		map_overlay.add_child(cb)
		y += 28
	var tip := HudStyle.label("Left button paints, right button erases.\nEdge: walls on the lines between tiles.\nLine and Box: drag, then let go. Box with\nWall paint draws a walled room.\nFill stops at walls. Pick (or Alt+click)\ntakes a tile's paint or icon. Wheel zooms.", 12, HudStyle.MUTED)
	tip.position = Vector2(28, y + 6)
	map_overlay.add_child(tip)
	_sync_tools(minimap)

	var sp := Panel.new()
	sp.add_theme_stylebox_override("panel", HudStyle.panel(HudStyle.PANEL, Color(0, 0, 0, 0), 7))
	sp.position = Vector2(956, 44)
	sp.size = Vector2(228, 548)
	map_overlay.add_child(sp)
	map_stats = RichTextLabel.new()
	map_stats.bbcode_enabled = true
	map_stats.position = Vector2(968, 52)
	map_stats.size = Vector2(208, 532)
	map_stats.add_theme_font_size_override("normal_font_size", 13)
	map_overlay.add_child(map_stats)
	# other floors of this place you have maps of (PgUp / PgDn)
	floor_prev = _map_button("Prev floor", Vector2(956, 600), Vector2(112, 32))
	floor_next = _map_button("Next floor", Vector2(1072, 600), Vector2(112, 32))
	for spec in [[floor_prev, -1], [floor_next, 1]]:
		var fb: Button = spec[0]
		fb.toggle_mode = false
		fb.tooltip_text = "Look at (and draw on) your map of another floor here. PgUp / PgDn."
		fb.pressed.connect(func(): _view_floor(int(spec[1])))
	var close := Button.new()
	close.text = "Close (M)"
	close.focus_mode = Control.FOCUS_NONE
	close.position = Vector2(956, 640)
	close.size = Vector2(228, 44)
	close.pressed.connect(_close_map)
	map_overlay.add_child(close)

# === NOTES ===

## The Note tool clicked a tile: write or edit the note there.
func _edit_note(cell: Vector2i) -> void:
	if note_panel == null:
		_build_note_panel()
	note_cell = cell
	note_edit.text = MapManager.note_at(MapManager.state(player, loc, big_map.floor_num), cell)
	note_panel.visible = true
	note_edit.grab_focus()
	note_edit.caret_column = note_edit.text.length()

func _build_note_panel() -> void:
	note_panel = PanelContainer.new()
	var nsb := HudStyle.panel(HudStyle.PANEL, Color(0, 0, 0, 0), 8)
	nsb.tape = 3
	note_panel.add_theme_stylebox_override("panel", nsb)
	note_panel.position = Vector2(330, 300)
	note_panel.custom_minimum_size = Vector2(580, 0)
	map_overlay.add_child(note_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	note_panel.add_child(v)
	v.add_child(HudStyle.label("Note on this tile", 15, HudStyle.GOLD))
	note_edit = LineEdit.new()
	note_edit.max_length = MapManager.NOTE_MAX
	note_edit.placeholder_text = "e.g. Elite patrols here. Door opens from the east."
	note_edit.add_theme_font_size_override("font_size", 14)
	note_edit.text_submitted.connect(func(_t): _save_note())
	v.add_child(note_edit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	for spec in [["Delete", _delete_note], ["Cancel", _close_note], ["Save (Enter)", _save_note]]:
		var b := Button.new()
		b.text = String(spec[0])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110, 32)
		b.pressed.connect(spec[1])
		row.add_child(b)
	note_panel.visible = false

func _save_note() -> void:
	if note_cell.x < 0:
		return
	var m = MapManager.state(player, loc, big_map.floor_num)
	if MapManager.note_at(m, note_cell) != note_edit.text.strip_edges():
		big_map.snapshot()
	MapManager.set_note(m, note_cell, note_edit.text)
	_refresh_map_tools()
	big_map.queue_redraw()
	minimap.queue_redraw()
	_show_hover_note(note_cell)
	_close_note()

func _delete_note() -> void:
	note_edit.text = ""
	_save_note()

func _close_note() -> void:
	if note_panel:
		note_panel.visible = false
		note_edit.release_focus()
	note_cell = Vector2i(-1, -1)

## The bar under the map: the tile under the mouse, its icon and its note.
func _show_hover_note(cell: Vector2i) -> void:
	hover_note.text = _hover_text(cell)

func _hover_text(cell: Vector2i) -> String:
	var hf := MapManager.layout(player, loc, big_map.floor_num)
	if not MapManager.in_bounds(hf, cell):
		return ""
	var m = MapManager.state(player, loc, big_map.floor_num)
	var t := "[color=#a89cb0]Tile %d, %d[/color]" % [cell.x, cell.y]
	var ic := String(m.icons.get(MapManager.ck(cell), ""))
	if ic != "":
		t += "  ·  " + String(MapManager.ICON_NAMES.get(ic, ic))
		if ic in MapManager.DIR_ICONS:
			t += " (" + ["north", "east", "south", "west"][MapView.shown_dir(m, hf, cell, ic)] + ")"
	if big_map.on_floor() and cell == MapManager.run.pos:
		t += "  ·  [color=#dfa226]you are here[/color]"
	var n := MapManager.note_at(m, cell)
	if n != "":
		t += "  ·  [color=#dfa226]Note:[/color] " + _bb_safe(n)
	return t

const MAP_TOOL_TIPS := {"pen": "Pen: paint tiles as you drag.", "edge": "Edge: draw walls on the lines between tiles. The side nearest the mouse lights up; drag along to draw, right button erases.", "line": "Line: drag from one tile to another.",
	"box": "Box: drag a rectangle to draw a room's outline. With the Wall paint, a walled room.", "fill": "Fill: flood an area of matching tiles (it stops at walls on the lines).",
	"note": "Note: click a tile to write on it.", "pick": "Pick: click a tile to take its paint or icon (Alt+click does it with any tool)."}

func _map_button(text: String, at: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = at
	b.size = sz
	b.add_theme_font_size_override("font_size", 12)
	map_overlay.add_child(b)
	return b

## Choose a tool. Also takes the old names: "path"/"wall"/"erase" (the pen with
## that brush) and any icon id (the icon tool with that icon).
## The minimap holds the tool settings; the map screen copies them.
func _pick_tool(t: String) -> void:
	if t in ["path", "wall", "erase"]:
		minimap.tool = "pen"
		_pick_brush({"path": "t%d" % minimap.tint, "wall": "wall", "erase": "erase"}[t])
		return
	elif t in MapManager.ICONS:
		minimap.tool = "icon"
		minimap.icon = t
	else:
		minimap.tool = t
	_sync_tools(minimap)

## Choose what the pen/line/box/fill lay: "t0".."t5" (floor colours), "wall", "erase".
func _pick_brush(k: String) -> void:
	if k.begins_with("t"):
		minimap.brush = "f"
		minimap.tint = int(k.substr(1))
	else:
		minimap.brush = "w" if k == "wall" else "erase"
	if minimap.tool in ["icon", "note", "pick", "edge"]:
		minimap.tool = "pen"
	_sync_tools(minimap)

## R: turn the one-way or door you are about to place a quarter turn.
func _turn_icon() -> void:
	minimap.icon_dir = (minimap.icon_dir + 1) % 4
	if minimap.icon not in MapManager.DIR_ICONS or minimap.tool != "icon":
		minimap.tool = "icon"
		if minimap.icon not in MapManager.DIR_ICONS:
			minimap.icon = "oneway"
	_sync_tools(minimap)

## Copy the tool settings from one view to the other, then light the buttons.
func _sync_tools(from: MapView) -> void:
	for v in [minimap, big_map]:
		if v == null or v == from:
			continue
		v.brush = from.brush
		v.tint = from.tint
		v.icon = from.icon
		v.icon_dir = from.icon_dir
		v._prev_tool = from._prev_tool
		v.tool = from.tool
	_refresh_map_tools()

func _tool_badge() -> String:
	var t := minimap.tool
	if t == "icon":
		var nm := String(MapManager.ICON_NAMES.get(minimap.icon, minimap.icon))
		if minimap.icon in MapManager.DIR_ICONS:
			nm += " " + ["N", "E", "S", "W"][minimap.icon_dir]
		return "Icon: " + nm
	var tn := String(MAP_TOOL_TIPS.get(t, t)).get_slice(":", 0)
	if t in ["note", "pick"]:
		return tn
	if t == "edge":
		return "Edge: Wall"
	var b: String = BRUSH_NAMES[minimap.tint] if minimap.brush == "f" else ("Wall" if minimap.brush == "w" else "Erase")
	return "%s: %s" % [tn, b]

func _refresh_map_tools() -> void:
	if minimap == null:
		return
	minimap.badge = _tool_badge()
	minimap.queue_redraw()
	if big_map == null:
		return
	var v := minimap
	for b in tool_buttons:
		b.button_pressed = String(b.get_meta("tool")) == v.tool
	var bk: String = ("t%d" % v.tint) if v.brush == "f" else ("wall" if v.brush == "w" else "erase")
	for b in brush_buttons:
		b.button_pressed = String(b.get_meta("brush")) == bk and v.tool not in ["icon", "note", "pick", "edge"]
	for b in icon_buttons:
		b.button_pressed = v.tool == "icon" and String(b.get_meta("icon")) == v.icon
	for g in icon_glyphs:
		g.queue_redraw()
	if undo_button:
		undo_button.disabled = not v.can_undo()
		redo_button.disabled = not v.can_redo()
	if floor_prev:
		var fls := _viewable_floors()
		var at := fls.find(big_map.floor_num)
		floor_prev.disabled = at <= 0
		floor_next.disabled = at < 0 or at >= fls.size() - 1

func _map_undo(redo: bool) -> void:
	if redo:
		minimap.redo()
	else:
		minimap.undo()
	minimap.queue_redraw()
	if big_map:
		big_map.queue_redraw()
		if map_overlay.visible:
			map_stats.text = _map_stats_text()
	stats.text = _stats_text()
	_refresh_map_tools()

# --- other floors and the view ---

## Floors of this place you can look at on the map screen: the ones you have
## a map of, and the one you are on.
func _viewable_floors() -> Array:
	var fls: Array = MapManager.mapped_floors(player, loc)
	if not fls.has(fl):
		fls.append(fl)
		fls.sort()
	return fls

## Show your map of floor `n` on the map screen.
func _show_floor(n: int) -> void:
	big_map.setup(player, loc, n)
	big_map.reset_view()
	map_title.text = "%s  ·  Floor %d  ·  Your Map%s" % [LocationManager.get_display_name(loc), n, "" if n == fl else "  (you are on floor %d)" % fl]
	map_stats.text = _map_stats_text()
	hover_note.text = ""
	_refresh_map_tools()

## Step to the previous (-1) or next (+1) floor you have a map of.
func _view_floor(step: int) -> void:
	if big_map == null:
		return
	var fls := _viewable_floors()
	var at := fls.find(big_map.floor_num)
	var to := clampi(at + step, 0, fls.size() - 1)
	if at >= 0 and to != at:
		_close_note()
		_show_floor(int(fls[to]))
		Sound.play("ui_open")

func _center_big_map() -> void:
	if big_map.floor_num != fl:
		_show_floor(fl)
	if big_map.zoom <= 1.0:
		big_map.zoom = 2.0
	big_map.center_on(MapManager.run.pos)

func _map_stats_text() -> String:
	var vf := big_map.floor_num if big_map else fl
	var c = MapManager.completion(player, loc, vf)
	var weights: Dictionary = MapManager.cfg().get("completion", {})
	var t = "[b][color=#dfa226][font_size=22]%d%%[/font_size][/color][/b]\n[color=#a89cb0]map completion[/color]\n\n" % int(round(float(c.total) * 100))
	for cat in MapManager.CATEGORIES:
		var w: Dictionary = weights.get(cat, {})
		t += "[b]%s  %d%%[/b]\n[color=#a89cb0]%s[/color]\n\n" % [String(w.get("label", cat)), int(round(float(c[cat]) * 100)), String(w.get("tip", ""))]
	var q = MapManager.sell_quote(player, loc, vf)
	t += "[color=#dfa226]Guild pays: %s[/color]" % (Currency.format_copper(int(q.pay)) if q.ok else "-")
	if not q.ok:
		t += "\n[color=#a89cb0]%s[/color]" % String(q.reason)
	return t
