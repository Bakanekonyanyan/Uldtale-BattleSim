# res://scenes/town/ExpeditionPicker.gd
# Setting out on an expedition: pick a location (The Gate) or go straight to
# the Tower's floors, then a starting floor, then optional Omens. Frees itself
# when you set out or back out.
#   ExpeditionPicker.open(parent, player)            # The Gate: every location but the Tower
#   ExpeditionPicker.open(parent, player, "the_dungeon")  # The Tower: floors first
class_name ExpeditionPicker
extends Node

const TOWER := "the_dungeon"   # the Tower of Nexus (location id)

var player: CharacterData

static func open(parent: Node, p: CharacterData, location_id := "") -> ExpeditionPicker:
	var picker := ExpeditionPicker.new()
	picker.player = p
	parent.add_child(picker)
	p.current_floor = 1
	if location_id != "":
		p.last_location = location_id
		picker.show_floor_selection_dialog(location_id)
	else:
		picker.show_location_selection_dialog()
	return picker

## Step 1 (The Gate): choose a location beyond Nexus. The Tower has its own district.
func show_location_selection_dialog():
	var dialog = ConfirmationDialog.new()
	dialog.title = "Choose Expedition"
	dialog.ok_button_text = "Next: Choose Floor"
	dialog.cancel_button_text = "Cancel"
	
	var vbox = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(460, 320)
	
	var ids: Array = LocationManager.get_ids().filter(func(i): return i != TOWER)
	var selected = [player.last_location if ids.has(player.last_location) else ids[0]]
	var buttons: Array[Button] = []
	
	var description = RichTextLabel.new()
	description.bbcode_enabled = true
	description.fit_content = true
	description.custom_minimum_size = Vector2(440, 90)
	
	var update_description = func():
		var loc = LocationManager.get_location(selected[0])
		var races = LocationManager.get_races(selected[0], EnemyFactory.races["non_playable"].keys())
		description.text = "[b]%s[/b]\n%s\n[color=#e5c34a]%s[/color]\n[color=gray]Enemies: %s  |  Highest floor unlocked: %d[/color]" % [
			loc.get("name", selected[0]),
			loc.get("description", ""),
			LocationManager.where_text(selected[0]),
			"Mixed (" + ", ".join(races) + ")" if LocationManager.is_mixed(selected[0]) else ", ".join(races),
			RankManager.start_floor_limit(player, selected[0])
		]
	
	for location_id in ids:
		var btn = Button.new()
		btn.text = "%s  (Floor %d)" % [LocationManager.get_display_name(location_id), RankManager.start_floor_limit(player, location_id)]
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(440, 36)
		btn.button_pressed = location_id == selected[0]
		buttons.append(btn)
		btn.pressed.connect(func():
			selected[0] = location_id
			for other in buttons:
				other.button_pressed = other == btn
			update_description.call()
		)
		vbox.add_child(btn)
	
	vbox.add_child(description)
	update_description.call()
	
	dialog.add_child(vbox)
	add_child(dialog)
	dialog.popup_centered()
	
	dialog.confirmed.connect(func():
		player.last_location = selected[0]
		dialog.queue_free()
		show_floor_selection_dialog(selected[0])
	)
	dialog.canceled.connect(func():
		dialog.queue_free()
		queue_free())

## Step 2: choose a starting floor. Progress is tracked per location.
func show_floor_selection_dialog(location_id: String = TOWER):
	var max_selectable = RankManager.start_floor_limit(player, location_id)
	Log.debug("town", "Expedition: Floor selection for %s - max unlocked floor %d" % [location_id, max_selectable])
	
	var dialog = ConfirmationDialog.new()
	dialog.title = "%s - Select Starting Floor" % LocationManager.get_display_name(location_id)
	dialog.ok_button_text = "Start Expedition"
	dialog.cancel_button_text = "Back"
	
	var vbox = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(300, 200)
	
	var info_label = Label.new()
	info_label.text = "Choose which floor to start from:"
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(info_label)
	
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer)
	
	var grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	
	var floor_buttons: Array[Button] = []
	player.current_floor = 1
	
	for floor_num in range(1, DungeonStateManager.max_floor + 1):
		var btn = Button.new()
		btn.text = str(floor_num)
		btn.custom_minimum_size = Vector2(50, 40)
		btn.toggle_mode = true
		btn.disabled = floor_num > max_selectable
		btn.button_pressed = floor_num == 1
		floor_buttons.append(btn)
		btn.pressed.connect(func():
			for other in floor_buttons:
				other.button_pressed = other == btn
			player.current_floor = floor_num
		)
		grid.add_child(btn)
	
	vbox.add_child(grid)
	
	var progress_label = Label.new()
	progress_label.text = "\nYou can start from floors 1-%d here." % max_selectable
	if RankManager.floor_cap(player) > 0:
		progress_label.text += "\n%s: floors up to %d. Get promoted at the Guild to go deeper." % [
			RankManager.display(RankManager.get_rank(player)), RankManager.floor_cap(player)]
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(progress_label)
	
	dialog.add_child(vbox)
	add_child(dialog)
	dialog.popup_centered()
	
	dialog.confirmed.connect(func():
		var final_floor = player.current_floor
		dialog.queue_free()
		show_omen_dialog(location_id, final_floor)
	)
	
	# "Back" returns to the location picker (the Tower has none)
	dialog.canceled.connect(func():
		dialog.queue_free()
		if location_id != TOWER:
			show_location_selection_dialog()
		else:
			queue_free()
	)

## Step 3: optional Omens - harder rules for more loot (RunState, data/omens.json).
func show_omen_dialog(location_id: String, start_floor: int) -> void:
	var omens = RunState.all_omens()
	var cap = int(RunState.omen_data().get("max_omens", 3))
	var dialog = ConfirmationDialog.new()
	dialog.title = "Omens - tempt fate for better loot"
	dialog.ok_button_text = "Set Out"
	dialog.cancel_button_text = "Back"
	var vbox = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(520, 0)
	var info = Label.new()
	info.text = "Pick up to %d Omens. Each makes the expedition harder and adds to its gold and materials." % cap
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(520, 0)
	vbox.add_child(info)
	var total = Label.new()
	var boxes: Array = []
	var refresh = func():
		var picked = boxes.filter(func(b): return b.button_pressed)
		for b in boxes:
			b.disabled = not b.button_pressed and picked.size() >= cap
		var bonus := 0.0
		for b in picked:
			bonus += float(omens[b.get_meta("id")].get("reward", 0.0))
		total.text = "Loot bonus: +%d%%" % int(round(bonus * 100)) if not picked.is_empty() else "No Omens: a normal expedition."
	for id in omens:
		var o: Dictionary = omens[id]
		var cb = CheckBox.new()
		cb.text = "%s  (+%d%%)  -  %s" % [o.get("name", id), int(round(float(o.get("reward", 0)) * 100)), o.get("description", "")]
		cb.set_meta("id", id)
		cb.toggled.connect(func(_on): refresh.call())
		boxes.append(cb)
		vbox.add_child(cb)
	total.add_theme_color_override("font_color", Color("ffd166"))
	vbox.add_child(total)
	refresh.call()
	dialog.add_child(vbox)
	add_child(dialog)
	dialog.popup_centered()
	dialog.confirmed.connect(func():
		RunState.clear()
		RunState.set_omens(boxes.filter(func(b): return b.button_pressed).map(func(b): return b.get_meta("id")))
		BondManager.react_to_news(player, "omens", RunState.omens.size())
		Log.debug("town", "Expedition: Starting %s at floor %d, omens %s" % [location_id, start_floor, str(RunState.omens)])
		SceneManager.start_dungeon_from_floor(player, start_floor, location_id)
		dialog.queue_free()
		queue_free())
	dialog.canceled.connect(func():
		dialog.queue_free()
		show_floor_selection_dialog(location_id))
