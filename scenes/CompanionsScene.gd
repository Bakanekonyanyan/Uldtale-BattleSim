# res://scenes/CompanionsScene.gd
# Character screen, Companions tab: lend your party members gear
# (CompanionKit). Left: your companions. Right: the chosen one's sheet and
# slots (yours in gold, with Take back), and the gear in your pack they can
# wear (Give). Items need no giving: the party shares your pack.
extends Control

var current_character: CharacterData
var chrome: ScreenChrome
var char_tabs: HBoxContainer

var roster: ZineList
var sheet: CardSheet
var pack_list: ZineList
var give_button: Button
var status_label: Label

var npcs: Array = []
var sel := -1
var offers: Array = []
var pick := -1

func _ready() -> void:
	if current_character == null:
		current_character = CharacterManager.get_current_character()
	_build_ui()
	_refresh()

func set_player(character: CharacterData) -> void:
	current_character = character
	if chrome != null and char_tabs == null:
		char_tabs = CharacterTabs.attach(chrome, "companions", current_character)
	if is_node_ready():
		_refresh()

func _build_ui() -> void:
	chrome = ScreenChrome.attach(self, "Companions", func(): SceneManager.leave_screen(current_character), "Back")
	if current_character:
		char_tabs = CharacterTabs.attach(chrome, "companions", current_character)
	var ui := CanvasLayer.new()
	add_child(ui)

	ScreenChrome.caption(ui, "YOUR PARTY", Vector2(ScreenChrome.LEFT_X, 78))
	roster = ZineList.new()
	ScreenChrome.place(roster, Rect2(32, 106, 440, 250))
	roster.selected.connect(func(i):
		sel = i
		pick = -1
		_refresh_detail())
	ui.add_child(roster)

	ScreenChrome.caption(ui, "YOUR PACK: GEAR THEY CAN USE", Vector2(ScreenChrome.LEFT_X, 368))
	pack_list = ZineList.new()
	ScreenChrome.place(pack_list, Rect2(32, 396, 440, 228))
	pack_list.selected.connect(func(i):
		pick = i
		give_button.disabled = false)
	ui.add_child(pack_list)

	var panel := PanelContainer.new()
	var sb := HudStyle.panel(HudStyle.PANEL, Color(0, 0, 0, 0), 23)
	sb.shadow_color = HudStyle.PURPLE
	sb.shadow_offset = Vector2(8, 8)
	sb.content_margin_left = 18
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	ScreenChrome.place(panel, ScreenChrome.DETAIL_RECT)
	ui.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	sheet = CardSheet.new()
	sheet.text_width = ScreenChrome.RIGHT_W - 60
	sheet.custom_minimum_size = Vector2(ScreenChrome.RIGHT_W - 44, 0)
	scroll.add_child(sheet)

	give_button = Button.new()
	give_button.text = "Give"
	HudStyle.command_button(give_button, 20)
	ScreenChrome.place(give_button, Rect2(32, ScreenChrome.FOOTER_Y, 200, 48))
	give_button.pressed.connect(_on_give)
	ui.add_child(give_button)
	status_label = HudStyle.label_in(HudStyle.F_TYPE, "", 15, HudStyle.TEXT)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ScreenChrome.place(status_label, Rect2(248, ScreenChrome.FOOTER_Y, 740, 48))
	ui.add_child(status_label)

func _refresh() -> void:
	if current_character == null or roster == null:
		return
	npcs = PartyManager.members(current_character)
	roster.clear()
	for n in npcs:
		var hired := PartyManager.is_hired(n)
		roster.add_row("%s   Lv %d %s" % [n.get("name", "?"), int(n.get("level", 1)), n.get("cls", "")],
			"HIRED" if hired else "TEAM", HudStyle.BRUISE if hired else HudStyle.MOSS)
	if npcs.is_empty():
		sel = -1
	else:
		sel = clampi(sel if sel >= 0 else 0, 0, npcs.size() - 1)
		roster.select(sel)
	_refresh_detail()

func _refresh_detail() -> void:
	sheet.clear()
	pack_list.clear()
	offers = []
	give_button.disabled = true
	if sel < 0 or sel >= npcs.size():
		sheet.heading("No companions yet", "Hire adventurers at the Tavern, or recruit a team from D-Rank.")
		sheet.text("Companions you bring along show up here. Lend them gear from your pack: it replaces what they'd carry, and it stays yours.", 15)
		give_button.visible = false
		return
	give_button.visible = true
	var n: Dictionary = npcs[sel]
	var who: CharacterData = CompanionKit.preview(n)
	sheet.heading(String(n.get("name", "?")), "Level %d %s %s  ·  rapport %d" % [int(n.get("level", 1)), n.get("race", ""), n.get("cls", ""), int(n.get("rapport", 0))])
	sheet.section("As they'd set out")
	sheet.grid([["HP", str(who.max_hp)], ["MP", str(who.max_mp)], ["SP", str(who.max_sp)],
		["Attack", str(int(round(BattleFormulas.physical_offense(who))))], ["Spell", str(int(round(who.spell_power)))],
		["Defense", str(int(round(BattleFormulas.physical_defense(who))))]], 3)
	sheet.section("Gear", HudStyle.GOLD)
	for slot in CompanionKit.SLOTS:
		var mine := CompanionKit.given(n, slot)
		var theirs = who.equipment.get(slot)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var sl := HudStyle.label_in(HudStyle.font("caps"), String(CompanionKit.SLOT_NAMES[slot]).to_upper(), 14, HudStyle.MUTED)
		sl.custom_minimum_size = Vector2(96, 0)
		row.add_child(sl)
		var txt := "-"
		var col := HudStyle.MUTED
		if mine:
			txt = "%s  (yours)" % mine.display_name
			col = HudStyle.GOLD
		elif theirs is Equipment:
			txt = "%s  (their own)" % theirs.display_name
			col = HudStyle.TEXT
		var il := HudStyle.label_in(HudStyle.F_TYPE, txt, 15, col)
		il.custom_minimum_size = Vector2(380, 0)
		il.clip_text = true
		row.add_child(il)
		if mine:
			var b := Button.new()
			b.text = "Take back"
			HudStyle.command_button(b, 14)
			b.custom_minimum_size = Vector2(110, 28)
			var s := String(slot)
			b.pressed.connect(func():
				status_label.text = CompanionKit.take_back(current_character, n, s)
				_save()
				_refresh_detail())
			row.add_child(b)
		sheet.add_child(row)
	sheet.section("Items", HudStyle.MOSS)
	sheet.text("No need to hand out potions: the party shares your pack, and companions use what's in it.", 15)
	offers = CompanionKit.offers(current_character, n, who)
	for o in offers:
		var e: Equipment = o.item
		pack_list.add_row(e.display_name, ScreenChrome.slot_name(String(e.slot)).to_upper(), HudStyle.BRUISE, ScreenChrome.rarity_color(e))
	if offers.is_empty():
		pack_list.add_row("Nothing in your pack they can use.")

func _on_give() -> void:
	if sel < 0 or pick < 0 or pick >= offers.size():
		return
	var r := CompanionKit.give(current_character, npcs[sel], offers[pick].key)
	status_label.text = String(r.text)
	pick = -1
	_save()
	_refresh_detail()

func _save() -> void:
	SaveManager.save_game(current_character)
