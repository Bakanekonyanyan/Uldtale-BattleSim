# TownScene.gd
extends Node2D

var current_character: CharacterData

@onready var name_label = $UI/NameLabel
@onready var shop_button = $UI/ShopButton
@onready var dungeon_button = $UI/DungeonButton
@onready var equipment_button = $UI/EquipmentButton
@onready var status_button = $UI/StatusButton
@onready var inventory_button = $UI/InventoryButton
@onready var stash_button = $UI/StashButton
@onready var character_select_button = $UI/CharacterSelectButton
@onready var quit_button = $UI/QuitButton
@onready var arena_button = $UI/ArenaButton
@onready var alchemist_button = $UI/AlchemistButton
@onready var blacksmith_button = $UI/BlacksmithButton
@onready var guild_button = $UI/GuildButton


const TOWER := "the_dungeon"   # the Tower of Nexus (location id)

var chrome: ScreenChrome
var news_text: RichTextLabel
var inn_dialog: ConfirmationDialog
var inn_message := ""

func _ready():
	Sound.music("town")
	# Town keeps its art undimmed; the header carries name and money.
	chrome = ScreenChrome.attach(self, Regions.town_name(), Callable(), "", false)
	if name_label:
		name_label.visible = false
	if shop_button:
		shop_button.pressed.connect(_on_shop_pressed)
	if dungeon_button:
		dungeon_button.pressed.connect(_on_dungeon_pressed)
	if equipment_button:
		equipment_button.pressed.connect(_on_equipment_pressed)
	if status_button:
		status_button.pressed.connect(_on_status_pressed)
	if inventory_button:
		inventory_button.pressed.connect(_on_inventory_pressed)
	if stash_button:
		stash_button.pressed.connect(_on_stash_pressed)
	if character_select_button:
		character_select_button.pressed.connect(_on_charselect_pressed)
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)
	if arena_button:
		arena_button.pressed.connect(_on_arena_pressed)
	if alchemist_button:
		alchemist_button.pressed.connect(func(): SceneManager.change_to_alchemist(current_character))
	if blacksmith_button:
		blacksmith_button.pressed.connect(func(): SceneManager.change_to_blacksmith(current_character))
	if guild_button:
		guild_button.pressed.connect(func(): SceneManager.change_to_guild(current_character))
	# Talents (built in code; same size as the other town buttons)
	# The old button grid (scene file) gives way to the districts.
	for child in $UI.get_children():
		if child is Button:
			child.visible = false
	_build_hub()
	# Town news: date, current event, the news ledger
	var news_panel := Panel.new()
	news_panel.position = Vector2(704, 72)
	news_panel.size = Vector2(464, 552)
	$UI.add_child(news_panel)
	_build_barks(news_panel)
	news_text = RichTextLabel.new()
	news_text.bbcode_enabled = true
	news_text.position = Vector2(14, 104)
	news_text.size = Vector2(436, 438)
	news_panel.add_child(news_text)
	# headlines scrolling along the bottom of the screen
	ticker = NewsTicker.new()
	ticker.position = Vector2(0, 694)
	ticker.size = Vector2(1200, 26)
	$UI.add_child(ticker)
	inn_dialog = ConfirmationDialog.new()
	inn_dialog.title = "The Wayfarer's Rest"
	inn_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD
	inn_dialog.confirmed.connect(func(): _rest(1))
	inn_dialog.add_button("Rest 3 nights", true, "three")
	inn_dialog.custom_action.connect(func(action):
		if action == "three":
			inn_dialog.hide()
			_rest(3))
	$UI.add_child(inn_dialog)
		
	update_ui()

func set_player(character: CharacterData):
	current_character = character
	if _needs_world(character):
		# generate before anything reads the world (the first refresh would
		# otherwise build an empty roster and the history would be skipped)
		call_deferred("_maybe_generate_world")
		return
	Log.debug("town", "TownScene: Character set - ", character.name)
	Log.debug("town", "TownScene: Inventory items - ", character.inventory.items)
	update_ui()

# === AROUND TOWN (barks) and the ticker ===

var ticker: NewsTicker
var bark_label: RichTextLabel
var bark_timer: Timer
var _bark_queue: Array = []

## "Around town": every few seconds someone in town says something, in their own voice.
func _build_barks(parent: Control) -> void:
	var card := Button.new()
	card.flat = true
	card.position = Vector2(8, 8)
	card.size = Vector2(448, 88)
	card.tooltip_text = "Adventurers around town. Click to go to the Tavern."
	card.set_meta("still", true)
	card.pressed.connect(func(): if current_character: SceneManager.change_to_tavern(current_character))
	parent.add_child(card)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.09, 0.12, 0.9)
	sb.border_color = Color("#dfa226")
	sb.border_width_left = 4
	sb.set_corner_radius_all(4)
	card.add_theme_stylebox_override("normal", sb)
	card.add_theme_stylebox_override("hover", sb)
	card.add_theme_stylebox_override("pressed", sb)
	bark_label = RichTextLabel.new()
	bark_label.bbcode_enabled = true
	bark_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bark_label.position = Vector2(14, 8)
	bark_label.size = Vector2(426, 76)
	card.add_child(bark_label)
	bark_timer = Timer.new()
	bark_timer.wait_time = 6.0
	bark_timer.timeout.connect(_next_bark)
	add_child(bark_timer)

func _refresh_barks() -> void:
	if bark_label == null or current_character == null:
		return
	var c = current_character
	var present: Array = AdventurerManager.state(c).list.filter(func(n): return AdventurerManager.is_active(n) and AdventurerManager.in_town(n))
	present.shuffle()
	_bark_queue = present.slice(0, 8)
	_next_bark()
	if not _bark_queue.is_empty():
		bark_timer.start()
	if ticker:
		var items: Array = []
		for n in WorldClock.get_news(c, 8):
			items.append(String(n.text))
		ticker.set_items(items)

func _next_bark() -> void:
	if _bark_queue.is_empty():
		bark_label.text = "[color=#a89cb0][i]The streets of Nexus are quiet today.[/i][/color]"
		return
	var n: Dictionary = _bark_queue.pop_front()
	_bark_queue.append(n)
	var line := PersonalityManager.line(n, "chat" if randf() < 0.6 else "greeting", current_character)
	if line == "":
		line = "..."
	var who := "%s  [color=#a89cb0][font_size=13]%s %s · %s[/font_size][/color]" % [String(n.name), String(n.get("race", "")), String(n.get("cls", "")), String(n.get("rank", "?")) + "-Rank"]
	bark_label.text = "[color=#dfa226][font_size=12]AROUND TOWN[/font_size][/color]\n[b]%s[/b]\n[i]“%s”[/i]" % [who, line]
	bark_label.modulate.a = 0.0
	create_tween().tween_property(bark_label, "modulate:a", 1.0, 0.35)

## Date, current world event and recent news (WorldClock).
func _refresh_news() -> void:
	if news_text == null or current_character == null:
		return
	var c = current_character
	var t = "[b][font_size=18]%s[/font_size][/b]\n" % WorldClock.date_text(c)
	var ev = WorldClock.current_event(c)
	if not ev.is_empty():
		var where = " in %s" % LocationManager.get_display_name(String(ev.location)) if String(ev.get("location", "")) != "" else ""
		t += "[color=gold]%s%s[/color] [color=gray](until day %d)[/color]\n" % [ev.get("name", ev.id), where, int(ev.ends_day)]
	t += "[color=#ffd166]%s[/color]  [color=#c9b8ff](Crowning in %d days)[/color]\n" % [LedgerManager.summary(c), LedgerManager.days_to_crowning(c)]
	if inn_message != "":
		t += "[color=lime]%s[/color]\n" % inn_message
	t += "\n[b]Town news[/b]\n"
	var news = WorldClock.get_news(c, 12)
	if news.is_empty():
		t += "[i][color=gray]Nothing of note yet.[/color][/i]"
	for n in news:
		var col = {"event": "#e9c46a", "guild": "#e07a5f", "rank": "#90e0ef", "rival": "#f4a261", "death": "#c77dff", "adventurer": "#b8c0ff"}.get(String(n.get("kind", "")), "#d8d0c0")
		t += "[color=gray]Day %d[/color]  [color=%s]%s[/color]\n" % [int(n.day), col, n.text]
	news_text.text = t
	_refresh_barks()

func _on_inn_pressed() -> void:
	var c = current_character
	if c == null:
		return
	var inj = DefeatManager.get_injuries(c)
	var t = "A warm bed and a hot meal. Resting passes time: injuries heal, the bounty board changes and the shop restocks each week.\n\n"
	t += "One night: %s   Three nights: %s\n" % [Currency.format_copper(WorldClock.inn_price(c, 1)), Currency.format_copper(WorldClock.inn_price(c, 3))]
	if not inj.is_empty():
		t += "Injuries: %s\n" % ", ".join(inj.map(func(x): return "%s (%d day(s))" % [DefeatManager.injury_info(String(x.id)).get("name", x.id), int(x.remaining)]))
	var due = GuildManager.get_active(c).filter(func(b): return not b.get("trial", false) and not GuildManager.is_complete(c, b))
	if not due.is_empty():
		t += "[!] Unfinished bounties keep their deadlines while you rest (soonest: %d day(s))." % due.map(func(b): return int(b.deadline)).min()
	inn_dialog.dialog_text = t
	inn_dialog.ok_button_text = "Rest 1 night"
	inn_dialog.popup_centered(Vector2i(620, 260))

func _rest(nights: int) -> void:
	var r = WorldClock.rest(current_character, nights)
	inn_message = r.reason
	update_ui()

func update_ui():
	_refresh_news()
	_refresh_hub()
	if name_label:
		if current_character:
			name_label.text = "Character: " + current_character.name
			if chrome:
				chrome.set_info("%s  -  Lv %d %s %s  -  %s-Rank    %s" % [current_character.name, current_character.level, current_character.race, current_character.character_class, RankManager.get_rank(current_character), ScreenChrome.money_text(current_character)])
		else:
			name_label.text = "No character loaded"
	else:
		Log.debug("town", current_character.name)
		Log.debug("town", "Warning: CharacterNameLabel not found in TownScene")

func _on_shop_pressed():
	SceneManager.change_to_shop(current_character)

func _on_dungeon_pressed():
	ExpeditionPicker.open(self, current_character)

func _on_equipment_pressed():
	SceneManager.change_to_equipment(current_character)

func _on_status_pressed():
	SceneManager.change_to_status(current_character)

func _on_inventory_pressed():
	SceneManager.change_to_inventory(current_character)

func _on_stash_pressed():
	SceneManager.change_to_stash(current_character)
	
func _on_quit_pressed():
	CharacterManager.save_character(current_character)
	get_tree().quit()

func _on_charselect_pressed():
	SceneManager.change_to_character_selection()

func _on_arena_pressed():
	SceneManager.change_to_arena(current_character)

## A new world: the Guild lives through its history before you arrive
## (WorldGen). Saves that already have a world are left alone.
## A new game whose world hasn't been made yet: world_pending is set at
## creation and on "new game"; saves from before the flag count if they have
## no Guild yet.
func _needs_world(c: CharacterData) -> bool:
	if c == null or c.town_state.get("world_ready", false):
		return false
	if c.town_state.get("world_pending", false):
		return true
	return not c.town_state.has("adventurers") and WorldClock.day(c) <= 1

func _maybe_generate_world() -> void:
	var c = current_character
	if not _needs_world(c):
		update_ui()
		return
	if c.town_state.get("returning", false):
		# an older save: keep everything that's yours, let the old world go
		if not await _welcome_back(c):
			return
		for k in ["party", "memories", "invitation", "prehistory"]:
			c.town_state.erase(k)
		var led: Dictionary = c.town_state.get("ledger", {})
		c.town_state["ledger"] = {"bosses": int(led.get("bosses", 0)), "firsts": int(led.get("firsts", 0)), "crowns": int(led.get("crowns", 0)),
			"last_week": -1, "last": {}, "year": 0, "crownings": [], "champion": ""}
	for k in WorldShare.WORLD_KEYS:
		c.town_state.erase(k)   # anything built before the history is thrown away
	c.town_state.erase("world_pending")
	if WorldGen.days() <= 0:
		WorldGen._finish(c)
		c.town_state.erase("returning")
		WorldShare.found(c)
		c.town_state["world_ready"] = true
		update_ui()
		return
	var layer := CanvasLayer.new()
	layer.layer = 80
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.035, 0.05, 0.96)
	dim.size = Vector2(1200, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var label := Label.new()
	label.position = Vector2(200, 300)
	label.size = Vector2(800, 120)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.add_theme_font_size_override("font_size", 22)
	label.text = "The Guild's history is being written..."
	layer.add_child(label)
	add_child(layer)
	await WorldGen.run(c, get_tree(), func(d, total, date):
		label.text = "The Guild's history is being written...\n%s\n(%d%%)" % [date, int(100.0 * d / total)])
	c.town_state["world_ready"] = true
	c.town_state.erase("returning")
	WorldShare.found(c)   # a world of its own, that other characters can join
	SaveManager.save_game(c)
	layer.queue_free()
	update_ui()

# === THE HUB: districts of Nexus (docs/design/UI_UX.md) ===
# Left: six districts, each with a live status line. A district with several
# places opens its list in the same panel ("<- Nexus" or Esc returns).
# Footer: Character [C], Book [B], Menu. Keys 1-6 open districts.

const DISTRICTS := [
	{"id": "tower", "name": "The Tower", "sub": "The dungeon at the heart of Nexus"},
	{"id": "gate", "name": "The Gate", "sub": "Expeditions across Nyxarys"},
	{"id": "guild", "name": "Guild Hall", "sub": "Bounties, trials, the Ledger, training"},
	{"id": "market", "name": "Market", "sub": "Shop, Blacksmith, Alchemist, Enchanter"},
	{"id": "tavern", "name": "Tavern & Inn", "sub": "Adventurers, rumours, a bed"},
	{"id": "bank", "name": "Bank", "sub": "Your vault"},
]

var hub_panel: Control
var hub_view := ""                  # "" = districts, else the open list
var district_buttons := {}
var footer_buttons := {}

func _build_hub() -> void:
	hub_panel = Control.new()
	hub_panel.name = "Hub"
	hub_panel.position = Vector2(ScreenChrome.LEFT_X, ScreenChrome.CONTENT_TOP)
	hub_panel.size = Vector2(648, 552)
	$UI.add_child(hub_panel)
	var footer := HBoxContainer.new()
	footer.name = "HubFooter"
	footer.position = Vector2(ScreenChrome.LEFT_X, ScreenChrome.FOOTER_Y)
	footer.size = Vector2(648, 48)
	footer.add_theme_constant_override("separation", 12)
	$UI.add_child(footer)
	for f in [["character", "Character  [C]", _open_character], ["book", "Book  [B]", func(): _show_list("book")], ["menu", "Menu", func(): _show_list("menu")]]:
		var b := Button.new()
		b.text = f[1]
		b.custom_minimum_size = Vector2(208, 48)
		b.pressed.connect(f[2])
		footer.add_child(b)
		footer_buttons[f[0]] = b
	_show_districts()

func _clear_hub() -> void:
	district_buttons.clear()
	for ch in hub_panel.get_children():
		hub_panel.remove_child(ch)
		ch.queue_free()

func _show_districts() -> void:
	_clear_hub()
	hub_view = ""
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size = hub_panel.size
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	hub_panel.add_child(grid)
	for i in range(DISTRICTS.size()):
		var d = DISTRICTS[i]
		var b := Button.new()
		b.name = "District_" + d.id
		b.custom_minimum_size = Vector2(316, 172)
		var card := VBoxContainer.new()
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := Label.new()
		title.name = "Title"
		title.text = d.name
		title.theme_type_variation = "ScreenTitle"
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var status := Label.new()
		status.name = "Status"
		status.autowrap_mode = TextServer.AUTOWRAP_WORD
		status.add_theme_color_override("font_color", ScreenChrome.MUTED)
		status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(title)
		card.add_child(status)
		b.add_child(card)
		b.tooltip_text = "%s  [%d]" % [d.sub, i + 1]
		b.pressed.connect(_open_district.bind(d.id))
		grid.add_child(b)
		district_buttons[d.id] = b
	_refresh_hub()

## Districts' live status lines and the footer badges.
func _refresh_hub() -> void:
	var c = current_character
	if c == null or hub_panel == null:
		return
	for d in DISTRICTS:
		var b: Button = district_buttons.get(d.id)
		if b != null:
			var st: Label = b.get_child(0).get_node("Status")
			st.text = _district_status(d.id)
	var pts := CharacterTabs.pending(c)
	if footer_buttons.has("character"):
		footer_buttons.character.text = "Character  [C]" + ("  (%d)" % pts if pts > 0 else "")

func _district_status(id: String) -> String:
	var c = current_character
	match id:
		"tower":
			return "Start from floor %d" % RankManager.start_floor_limit(c, TOWER)
		"gate":
			return "%d places beyond the walls" % (LocationManager.get_ids().size() - 1)
		"guild":
			var active = GuildManager.get_active(c)
			var done = active.filter(func(b): return GuildManager.is_complete(c, b)).size()
			if active.is_empty():
				return "No bounties taken"
			return "%d bounties%s" % [active.size(), ("  -  %d ready to turn in!" % done) if done > 0 else ""]
		"market":
			return "Shop, Smith, Alchemist, Enchanter" + ("  -  the Bazaar is in town!" if ShopManager.bazaar_open(c) else "")
		"tavern":
			var inj = DefeatManager.get_injuries(c)
			if not inj.is_empty():
				return "%d injur%s - rest at the inn" % [inj.size(), "y" if inj.size() == 1 else "ies"]
			var party = PartyManager.members(c).size()
			return "Your party: %d companion%s" % [party, "" if party == 1 else "s"] if party > 0 else "Find companions, rest"
		"bank":
			return "%d item stacks in the vault" % (c.stash.items.size() if c.stash else 0)
	return ""

func _open_district(id: String) -> void:
	match id:
		"tower":
			ExpeditionPicker.open(self, current_character, TOWER)
		"gate":
			ExpeditionPicker.open(self, current_character)
		"bank":
			SceneManager.change_to_stash(current_character)
		_:
			_show_list(id)

func _open_character() -> void:
	SceneManager.change_to_status(current_character)

## The places in a district (or the Book / Menu), as a list in the hub panel.
func _lists() -> Dictionary:
	var c = current_character
	var out := _base_lists()
	if ShopManager.bazaar_open(c):
		out.market[1].append([String(DataRegistry.get_data("bazaar").get("name", "Wandering Bazaar")) + "  (this week only)",
			"Named gear and rare materials from far away", func(): SceneManager.change_to_shop(c, "bazaar")])
	return out

func _base_lists() -> Dictionary:
	var c = current_character
	return {
		"guild": ["Guild Hall", [
			["Guild Desk", "Bounties, rank trials, the Ledger, armour training, retiring", func(): SceneManager.change_to_guild(c)],
			["Commission Board", "Requests from the crafters - finish them for better prices", func(): CommissionBoard.open(self, c)],
		]],
		"market": ["Market", [
			["Shop", "Buy and sell (stock refills each week)", func(): SceneManager.change_to_shop(c)],
			["Blacksmith", "Upgrade, reinforce, salvage", func(): SceneManager.change_to_blacksmith(c)],
			["Alchemist", "Brew potions and tonics", func(): SceneManager.change_to_alchemist(c)],
			["Enchanter", "Add modifiers, raise rarity", func(): SceneManager.change_to_enchanter(c)],
		]],
		"tavern": ["Tavern & Inn", [
			["Tavern", "Talk, drink, invite companions, rumours, the bard", func(): SceneManager.change_to_tavern(c)],
			["Rest at the Inn", "Pass the days: heal injuries, restock the town", _on_inn_pressed],
		]],
		"book": ["The Book", [
			["Journal", "Your story so far, open threads", func(): JournalScreen.open(self, c)],
			["Chronicle", "The history of the Guild: people, places, the fallen, legends", func(): ChronicleScreen.open(self, c)],
			["Compendium", "How things work", func(): CompendiumScreen.open(self)],
			["Bestiary", "Enemy weaknesses you've found", func(): BestiaryGuide.open(self, c)],
			["Combos", "Set-ups and payoffs for your party", _open_combos],
		]],
		"menu": ["Menu", [
			["Settings", "Volume, mute, screen shake", func(): SettingsDialog.open(self)],
			["Character Selection", "Save and switch characters", _on_charselect_pressed],
			["Save and Quit", "Save and close the game", _on_quit_pressed],
		]],
	}

func _show_list(id: String) -> void:
	var spec = _lists().get(id)
	if spec == null:
		return
	_clear_hub()
	hub_view = id
	var box := VBoxContainer.new()
	box.size = hub_panel.size
	box.add_theme_constant_override("separation", 10)
	hub_panel.add_child(box)
	var title := Label.new()
	title.text = spec[0]
	title.theme_type_variation = "ScreenTitle"
	box.add_child(title)
	for e in spec[1]:
		var b := Button.new()
		b.text = "%s\n%s" % [e[0], e[1]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(648, 72)
		b.pressed.connect(e[2])
		box.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var back := Button.new()
	back.text = "<- Nexus  [Esc]"
	back.custom_minimum_size = Vector2(208, 48)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_show_districts)
	box.add_child(back)

func _open_combos() -> void:
	var party: Array = [current_character]
	for n in PartyManager.members(current_character):
		party.append(AutoBattler.build_hero(n))
	ComboGuide.open(self, party)

func _unhandled_input(event: InputEvent) -> void:
	if current_character == null or hub_panel == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		if hub_view != "":
			_show_districts()
		else:
			_show_list("menu")
	elif event.keycode == KEY_C:
		_open_character()
	elif event.keycode == KEY_B:
		_show_list("book")
	elif event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_open_district(DISTRICTS[event.keycode - KEY_1].id)
	else:
		return
	get_viewport().set_input_as_handled()

## A character from an older version comes back: where were they born and
## who were they, if the save predates those choices. Returns false if the
## player backs out to the character list.
func _welcome_back(c: CharacterData) -> bool:
	var need_birth = String(c.town_state.get("birthplace", "")) == ""
	var need_bg = String(c.town_state.get("background", "")) == ""
	var d := ConfirmationDialog.new()
	d.title = "Welcome back, %s" % c.name
	d.ok_button_text = "Return to the Guild"
	d.cancel_button_text = "Not now"
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.text = "The Guild has changed since you were last here. It has a history now - adventurers who rose and fell, feuds, champions - and it will be written before you walk back in. You keep everything that's yours: level, gear, gold, talents, rank and the floors you've reached."
	box.add_child(l)
	var born := OptionButton.new()
	var bg := OptionButton.new()
	if need_birth:
		var cap := Label.new()
		cap.text = "Where were you born?"
		box.add_child(cap)
		var home: Array = Regions.cfg().get("race_homelands", {}).get(c.race, [])
		var picked := false
		for t in Regions.towns():
			born.add_item("%s (%s)" % [t.town, t.region_name])
			born.set_item_metadata(born.item_count - 1, String(t.town))
			if not picked and t.region in home:
				born.select(born.item_count - 1)
				picked = true
		box.add_child(born)
	if need_bg:
		var cap2 := Label.new()
		cap2.text = "Who were you before the Guild?"
		box.add_child(cap2)
		bg.add_item("(leave it untold)")
		bg.set_item_metadata(0, "")
		for id in Backgrounds.cfg():
			bg.add_item(String(Backgrounds.get_bg(id).get("name", id)))
			bg.set_item_metadata(bg.item_count - 1, String(id))
		box.add_child(bg)
	d.add_child(box)
	$UI.add_child(d)
	d.popup_centered()
	var result = [null]
	d.confirmed.connect(func(): result[0] = true)
	d.canceled.connect(func(): result[0] = false)
	while result[0] == null:
		await get_tree().process_frame
	if result[0] and need_birth and born.selected >= 0:
		c.town_state["birthplace"] = String(born.get_item_metadata(born.selected))
	if result[0] and need_bg and bg.selected > 0:
		Backgrounds.apply_creation(c, String(bg.get_item_metadata(bg.selected)))
	d.queue_free()
	if not result[0]:
		SceneManager.change_to_character_selection()
	return result[0]
