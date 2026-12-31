# res://scenes/town/TavernScene.gd
# Tavern: the Guild's adventurers off duty. See who's in town, chat (learn their
# traits), buy them a drink, give gifts. Rules live in AdventurerManager.
extends Control

enum Tab { ROSTER, DEPARTED, CLANS }
const TAB_NAMES := ["Adventurers", "Fallen & retired", "Clans"]

var player_character: CharacterData
var tab: Tab = Tab.ROSTER
var shown: Array = []
var selected_id := -1

var header_label: Label
var tab_buttons: Array[Button] = []
var npc_list: ItemList
var details: RichTextLabel
var chat_button: Button
var drink_button: Button
var gift_button: Button
var hire_button: Button
var party_button: Button
var invite_button: Button
var involve_button: Button
var stories_button: Button
var involve_menu: PopupMenu
var _involve_acts: Array = []   # Callables, by menu id
var bard_button: Button
var clan_button: Button
var clan_hall_btn: Button
var town_btn: Button
var clan_team_btn: Button
var clan_found_btn: Button
var clan_sub_btn: Button
var clan_challenge_btn: Button
var clan_disband_btn: Button
var shown_clans: Array = []
var selected_clan := 0
var gift_menu: PopupMenu
var status_label: Label

func _ready():
	call_deferred("_town_greet")
	_build_ui()
	if player_character == null:
		player_character = CharacterManager.get_current_character()
	_refresh()
	_play_bond_scenes.call_deferred()

## Bond scenes waiting for this visit (BondManager), one dialog each.
func _play_bond_scenes() -> void:
	if player_character == null:
		return
	for npc in BondManager.pending(player_character):
		var scene = BondManager.play_scene(player_character, npc)
		if scene.is_empty():
			continue
		var d = UiKit.info(self, scene.title, scene.text, 520)
		await d.tree_exited
	await _play_approaches()
	_refresh()

## Adventurers who came looking for you (SocialLife): one dialog each, you answer.
func _play_approaches() -> void:
	for e in SocialLife.pending(player_character):
		var sc = SocialLife.scene(player_character, e)
		if sc.is_empty() or sc.choices.is_empty():
			continue
		var d = UiKit.info(self, sc.title, sc.text, 540)
		var picked := [String(sc.choices[0][0])]
		d.ok_button_text = String(sc.choices[0][1])
		for c in sc.choices.slice(1):
			d.add_button(String(c[1]), true, String(c[0]))
		d.custom_action.connect(func(a):
			picked[0] = String(a)
			d.queue_free())
		await d.tree_exited
		var r = SocialLife.respond(player_character, e, picked[0])
		if String(r.text) != "":
			var d2 = UiKit.info(self, sc.title, String(r.text))
			await d2.tree_exited
		if int(r.gift_to) >= 0:
			tab = Tab.ROSTER
			selected_id = int(r.gift_to)
			_refresh()
			_on_gift_pressed()
			return

func set_player(character: CharacterData) -> void:
	player_character = character
	if is_node_ready():
		_refresh()

func _build_ui() -> void:
	var ui: CanvasLayer = $UI
	header_label = ScreenChrome.attach(self, "Tavern", _on_back_pressed).info_label
	for i in range(TAB_NAMES.size()):
		var b = _button(ui, TAB_NAMES[i], Vector2(32 + i * 152, 72), func(): _set_tab(i), Vector2(148, 36))
		b.toggle_mode = true
		tab_buttons.append(b)
	npc_list = ItemList.new()
	ScreenChrome.place(npc_list, ScreenChrome.LIST_RECT)
	npc_list.item_selected.connect(func(i):
		if tab == Tab.CLANS:
			if i >= 0 and i < shown_clans.size():
				selected_clan = i
				_show_clan(shown_clans[i])
			return
		if i >= 0 and i < shown.size():
			selected_id = int(shown[i].id)
			_update_details())
	ui.add_child(npc_list)
	var panel = Panel.new()
	panel.position = Vector2(496, 72)
	panel.size = Vector2(672, 440)
	ui.add_child(panel)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.position = Vector2(16, 12)
	details.size = Vector2(640, 416)
	panel.add_child(details)
	# Tavern extras along the bottom (the header row belongs to the details panel)
	_button(ui, "Rumours", Vector2(496, 644), _on_rumours, Vector2(120, 40))
	invite_button = _button(ui, "Invitation!", Vector2(622, 644), _on_invitation, Vector2(120, 40))
	bard_button = _button(ui, "Hear the bard", Vector2(748, 644), _on_bard, Vector2(120, 40))
	stories_button = _button(ui, "Stories", Vector2(874, 644), _on_stories, Vector2(120, 40))  # Back to Town starts at 1008
	involve_button = _button(ui, "Get involved...", Vector2(496, 578), _on_involve, Vector2(176, 40))
	involve_button.tooltip_text = "Their drive, and stepping into their business: introductions, making peace, taking sides."
	clan_button = _button(ui, "Leave clan", Vector2(496, 578), _on_clan_button, Vector2(176, 40))
	clan_found_btn = _button(ui, "Found a clan...", Vector2(496, 526), _on_found_clan, Vector2(170, 40))
	clan_sub_btn = _button(ui, "Appoint Sub Leader...", Vector2(672, 526), _on_appoint_sub, Vector2(196, 40))
	clan_challenge_btn = _button(ui, "Challenge", Vector2(874, 526), _on_challenge, Vector2(140, 40))
	clan_disband_btn = _button(ui, "Disband", Vector2(1020, 526), _on_disband, Vector2(148, 40))
	clan_hall_btn = _button(ui, "Clan hall...", Vector2(678, 578), _on_clan_hall, Vector2(176, 40))
	clan_team_btn = _button(ui, "Send a team...", Vector2(860, 578), _on_send_team, Vector2(176, 40))
	town_btn = _button(ui, "Town...", Vector2(678, 578), _on_town, Vector2(140, 40))
	town_btn.tooltip_text = "The townsfolk's requests, and any fine you owe."
	for b in [clan_button, clan_found_btn, clan_sub_btn, clan_challenge_btn, clan_disband_btn, clan_hall_btn, clan_team_btn]:
		b.visible = false
	involve_menu = PopupMenu.new()
	involve_menu.id_pressed.connect(func(id: int):
		if id >= 0 and id < _involve_acts.size():
			_involve_acts[id].call())
	ui.add_child(involve_menu)
	# 496..1168: Hire and Invite get room for their fee and label
	chat_button = _button(ui, "Chat", Vector2(496, 526), _on_chat, Vector2(96, 40))
	drink_button = _button(ui, "Buy a Drink", Vector2(598, 526), _on_drink, Vector2(150, 40))
	gift_button = _button(ui, "Give a Gift...", Vector2(754, 526), _on_gift_pressed, Vector2(130, 40))
	hire_button = _button(ui, "Hire", Vector2(890, 526), _on_hire_pressed, Vector2(130, 40))
	party_button = _button(ui, "Invite to Team", Vector2(1026, 526), _on_party_pressed, Vector2(142, 40))
	gift_menu = PopupMenu.new()
	gift_menu.id_pressed.connect(_on_gift_chosen)
	ui.add_child(gift_menu)
	status_label = Label.new()
	status_label.position = Vector2(32, 632)   # bottom left, under the list: clear of the buttons
	status_label.size = Vector2(440, 76)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.add_theme_font_size_override("font_size", 16)
	ui.add_child(status_label)

func _button(parent: Node, text: String, pos: Vector2, handler: Callable, min_size := Vector2(150, 40)) -> Button:
	var b = Button.new()
	b.text = text
	b.position = pos
	b.custom_minimum_size = min_size
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

func _set_tab(t: int) -> void:
	tab = t as Tab
	selected_id = -1
	status_label.text = ""
	_refresh()

func _refresh() -> void:
	if player_character == null or npc_list == null:
		return
	var p = player_character
	header_label.text = "%s   Party: %d/%d   Money: %s" % [WorldClock.short_date(p), PartyManager.party_ids(p).size(), PartyManager.slots(p), p.currency.get_formatted()]
	invite_button.visible = not DramaManager.invitation(p).is_empty()
	bard_button.visible = not LegendManager.all().is_empty()
	var waiting := StoryManager.pending(p).size()
	stories_button.visible = waiting > 0
	stories_button.text = "Stories (%d)" % waiting
	for i in range(tab_buttons.size()):
		tab_buttons[i].button_pressed = i == tab
	var all = AdventurerManager.all_adventurers(p)
	if tab == Tab.ROSTER:
		shown = all.filter(func(n): return AdventurerManager.is_active(n))
		# in town first, then by rank (highest first), then name
		shown.sort_custom(func(a, b):
			var pa = String(a.status) == "party"
			var pb = String(b.status) == "party"
			if pa != pb:
				return pa   # your party first
			var ta = AdventurerManager.in_town(a)
			var tb = AdventurerManager.in_town(b)
			if ta != tb:
				return ta
			var ra = RankManager.rank_index(String(a.rank))
			var rb = RankManager.rank_index(String(b.rank))
			if ra != rb:
				return ra > rb
			return String(a.name) < String(b.name))
	elif tab == Tab.DEPARTED:
		shown = all.filter(func(n): return not AdventurerManager.is_active(n))
	else:
		_refresh_clans()
		return
	for b in [clan_button, clan_found_btn, clan_sub_btn, clan_challenge_btn, clan_disband_btn, clan_hall_btn, clan_team_btn]:
		b.visible = false
	for b in [chat_button, drink_button, gift_button, party_button, involve_button, town_btn]:
		b.visible = true
	npc_list.clear()
	for n in shown:
		var mark = ""
		var tg = AdventurerManager.tags(n)
		if String(n.status) == "party":
			mark = "◆ "
		elif "Rival" in tg:
			mark = "⚔ "
		elif "Close friend" in tg or "Friend" in tg:
			mark = "♥ "
		var where = "" if AdventurerManager.in_town(n) else ("  (away)" if String(n.status) == "job" else ("  (in the cells)" if String(n.status) == "jailed" else ""))
		if tab == Tab.DEPARTED:
			where = "  (fallen)" if String(n.status) == "dead" else "  (retired)"
		var idx = npc_list.add_item("%s%s  %s-%s%s" % [mark, n.name, n.rank, n.cls, where])
		if not AdventurerManager.in_town(n):
			npc_list.set_item_custom_fg_color(idx, Color(0.6, 0.6, 0.6))
		elif "Rival" in tg:
			npc_list.set_item_custom_fg_color(idx, Color(1.0, 0.65, 0.55))
		elif mark == "♥ ":
			npc_list.set_item_custom_fg_color(idx, Color(0.6, 1.0, 0.6))
	var keep = -1
	for i in range(shown.size()):
		if int(shown[i].id) == selected_id:
			keep = i
	if keep < 0 and not shown.is_empty():
		keep = 0
	if keep >= 0:
		npc_list.select(keep)
		selected_id = int(shown[keep].id)
	else:
		selected_id = -1
	_update_details()

## Clans tab: the Guild's clans in the list, one clan's details on the right,
## and your clan's actions along the bottom.
func _refresh_clans() -> void:
	var p = player_character
	shown = []
	shown_clans = Clans.all(p).duplicate()
	shown_clans.sort_custom(func(a, b): return Clans.renown(p, a) > Clans.renown(p, b))
	npc_list.clear()
	for c in shown_clans:
		var mine = int(p.town_state.get("clan", -1)) == int(c.id)
		var idx = npc_list.add_item("%s%s  (%d)" % ["◆ " if mine else "", c.name, c.members.size() + (1 if mine else 0)])
		if mine:
			npc_list.set_item_custom_fg_color(idx, Color(0.6, 1.0, 0.6))
	for b in [chat_button, drink_button, gift_button, party_button, hire_button, involve_button, town_btn]:
		b.visible = false
	if shown_clans.is_empty():
		details.text = "[i]No clans have formed yet. Friends who trust each other enough band together, given time.[/i]"
		_show_clan({})
		return
	var i := clampi(selected_clan, 0, shown_clans.size() - 1)
	npc_list.select(i)
	_show_clan(shown_clans[i])

func _show_clan(c: Dictionary) -> void:
	var p = player_character
	var pc = Clans.player_clan(p)
	var lead = Clans.you_lead(p)
	var mine = not c.is_empty() and not pc.is_empty() and int(c.id) == int(pc.id)
	if not c.is_empty():
		details.text = Clans.overview(p, c)
	clan_found_btn.visible = pc.is_empty()
	var why = Clans.why_not_found(p)
	clan_found_btn.disabled = why != ""
	clan_found_btn.tooltip_text = why if why != "" else "Charter a clan with your friends (%s). You lead it." % Currency.format_copper(int(Clans._pc().get("found_cost", 5000)))
	clan_sub_btn.visible = lead and mine
	clan_disband_btn.visible = lead and mine
	clan_challenge_btn.visible = lead and not mine and not c.is_empty()
	clan_challenge_btn.disabled = not Clans.challenge_pending(p).is_empty()
	clan_challenge_btn.tooltip_text = "Clan battles never happen in town (Guild rules, town law): they'll meet you on your next expedition."
	clan_button.visible = mine
	clan_hall_btn.visible = mine
	clan_hall_btn.tooltip_text = "The treasury, stash and notice board." if ClanHall.has_hall(pc) else "Your clan has no hall yet."
	clan_team_btn.visible = mine and lead
	var tw := ClanHall.why_not_send(p) if mine else ""
	clan_team_btn.disabled = tw != ""
	clan_team_btn.tooltip_text = tw if tw != "" else "Send 2-3 idle clan-mates on a clan job, a floor harder than usual: glory and coin for the treasury."
	clan_button.text = "Hand over" if lead else "Leave clan"
	clan_button.tooltip_text = "Your Sub Leader leads; you stay a member." if lead else "Your clan-mates won't take it well."

func _on_clan_button() -> void:
	var lead = Clans.you_lead(player_character)
	var d = UiKit.info(self, "Hand over the clan?" if lead else "Leave your clan?", "Your Sub Leader will lead, and you'll stay on as a member." if lead else "Your clan-mates won't take it well.")
	d.ok_button_text = "Hand over" if lead else "Leave"
	d.add_cancel_button("Stay")
	d.confirmed.connect(func():
		status_label.text = Clans.leave(player_character)
		_refresh())

func _menu(items: Array, anchor: Control = null) -> void:
	involve_menu.clear()
	_involve_acts.clear()
	for it in items:
		if it.is_empty():
			involve_menu.add_separator()
			continue
		involve_menu.add_item(String(it[0]), _involve_acts.size())
		var idx := involve_menu.get_item_count() - 1
		if it.size() > 2 and bool(it[2]):
			involve_menu.set_item_disabled(idx, true)
		if it.size() > 3 and String(it[3]) != "":
			involve_menu.set_item_tooltip(idx, String(it[3]))
		_involve_acts.append(it[1])
	if _involve_acts.is_empty():
		return
	_popup_by(anchor)

## Open the shared popup menu just above the button that opened it (below,
## if there's no room), kept on screen.
func _popup_by(anchor: Control, menu: PopupMenu = null) -> void:
	if menu == null:
		menu = involve_menu
	menu.reset_size()
	menu.popup()   # shown first: its real size is only known once it's up
	var sz := Vector2i(menu.size)
	var screen := get_viewport().get_visible_rect().size
	var at := Vector2i(680, 260)
	if anchor and is_instance_valid(anchor):
		var r := anchor.get_global_rect()
		at = Vector2i(int(r.position.x), int(r.position.y) - sz.y - 4)
		if at.y < 8:
			at.y = int(r.end.y) + 4
	at.x = clampi(at.x, 8, maxi(8, int(screen.x) - sz.x - 8))
	at.y = clampi(at.y, 8, maxi(8, int(screen.y) - sz.y - 8))
	menu.position = at

## A crime's result: show it, then the watch if you were arrested.
func _crime_after(r: Dictionary) -> void:
	_after(r)
	if r.get("arrested", false):
		var line = await Outlaw.show_arrest(self, player_character)
		status_label.text = line
		_refresh()

func _on_town() -> void:
	var p = player_character
	var items: Array = []
	if not Outlaw.has_criminal_past(p):   # so it can be found: the back room opens to those who've crossed the line
		items.append(["The back room (nobody there knows you)", func(): pass, true, "The fence, the underworld's contracts and the shadow ranks deal only with those who've broken the law: pick a pocket or lean on someone (Get involved...), or pocket something at the shop."])
	if Outlaw.has_criminal_past(p):
		var hv = Outlaw.hot_value(p)
		items.append(["The back room: fence hot goods (%s)" % Currency.format_short(hv), func(): _after(Outlaw.fence_all(p)), hv <= 0, "" if hv > 0 else "You carry nothing stolen."])
		var qc = Outlaw.quiet_cost(p)
		items.append(["The back room: quiet the watch (%s)" % Currency.format_short(qc), func(): _after(Outlaw.quiet(p)), Outlaw.notoriety(p) <= 0.0 or p.currency.copper < qc, "Notoriety: %s" % Outlaw.tier_name(p)])
		if Underworld.board_open(p):
			for c in Underworld.active(p):
				items.append(["  Your contract: %s" % c.title, func(): status_label.text = "Still to do: %s (pays %s). It lapses at the week's end." % [c.title, Currency.format_short(int(c.pay))], false, ""])
			for c in Underworld.board(p):
				var w = Underworld.why_not_take(p, c)
				items.append(["Contract: %s (%s)" % [c.title, Currency.format_short(int(c.pay))], func(): _after(Underworld.take(p, c)), w != "", w])
		var nx := Underworld.next_shadow(p)
		if Underworld.marks(p) >= 1.0 or Underworld.shadow_index(p) >= 0:
			var jw := Underworld.why_not_job(p)
			items.append(["The back room: move up (%s)" % String(nx.get("name", "Kingpin")) if not nx.is_empty() else "The back room: you're the Kingpin", func(): _after(Underworld.take_job(p)), jw != "", jw])
		if Underworld.shadow_index(p) >= 0:
			var pw := Underworld.why_not_papers(p)
			items.append(["The forger: Guild papers for a week (%s)" % Currency.format_short(Underworld.papers_cost(p)), func(): _after(Underworld.buy_papers(p)), pw != "", pw])
		if Underworld.has_hideout(p):
			items.append(["The hideout: lie low (%d days)" % int(Underworld._gg().get("lie_low_days", 3)), func(): _after({"reason": Underworld.lie_low(p)}), Outlaw.notoriety(p) <= 0.0, "Notoriety: %s" % Outlaw.tier_name(p)])
		items.append([])
	var f = TownStanding.fine(p)
	if not f.is_empty():
		items.append(["Pay your fine (%s)%s" % [Currency.format_short(int(f.amount)), " - overdue" if TownStanding.fine_overdue(p) else ""], func(): _after(TownStanding.pay_fine(p)), p.currency.copper < int(f.amount), ""])
		items.append([])
	for r in TownStanding.requests(p):
		var ok = TownStanding.can_fill(p, r)
		items.append([TownStanding.request_text(r), func(): _after(TownStanding.fill(p, r)), not ok, "" if ok else "You don't have enough."])
	if items.is_empty():
		status_label.text = "%s: nobody in town needs anything from you right now. (Standing: %s)" % [TownStanding.keeper("inn").get("name", "The innkeeper"), TownStanding.tier_name(p)]
		return
	_menu(items, town_btn)

func _on_send_team() -> void:
	var p = player_character
	var items: Array = []
	for loc in LocationManager.get_ids():
		var l := String(loc)
		items.append([LocationManager.get_display_name(l), func(): _after(ClanHall.send_team(p, l))])
	_menu(items, clan_team_btn)

func _on_clan_hall() -> void:
	var p = player_character
	var c = Clans.player_clan(p)
	if c.is_empty():
		return
	var items: Array = []
	var lead = Clans.you_lead(p)
	if not ClanHall.has_hall(c):
		var bw = ClanHall.why_not_build(p)
		items.append(["Build a clan hall (%s)" % Currency.format_short(int(ClanHall.cfg().get("cost", 8000))), func(): _after(ClanHall.build(p)), bw != "", bw])
	if lead:
		items.append(["Take the treasury (%s)" % Currency.format_short(int(c.get("treasury", 0))), func(): _after(ClanHall.take_treasury(p)), int(c.get("treasury", 0)) <= 0, ""])
		var gw = Underworld.why_not_turn(p)
		items.append(["Take the clan straight" if Underworld.is_gang(c) else "Turn the clan to crime", func(): _after({"reason": Underworld.turn_gang(p)}), gw != "", gw if gw != "" else ("" if Underworld.is_gang(c) else "Lawful members walk out; others may.")])
	if ClanHall.has_hall(c):
		items.append([])
		for post in ClanHall.board(c):
			var by = AdventurerManager.get_npc(p, int(post.by))
			items.append(["Fill: %s needs a %s" % [by.get("name", "?"), Favours._item_name(String(post.item))], func(): _after(ClanHall.fill(p, post)), not ClanHall.can_fill(p, post), "" if ClanHall.can_fill(p, post) else "You don't have one."])
		items.append([])
		var full = ClanHall.stash_count(c) >= ClanHall.stash_room(c)
		for k in ClanHall.depositable(p):
			var key := String(k)
			var it: Item = p.inventory.items[key].item
			items.append(["Leave in stash: %s" % it.display_name, func(): _after(ClanHall.deposit(p, key)), full, "The stash is full." if full else ""])
		for id in ClanHall.stash(c).keys():
			var iid := String(id)
			items.append(["Take from stash: %s (x%d)" % [Favours._item_name(iid), int(ClanHall.stash(c)[iid])], func(): _after(ClanHall.withdraw(p, iid))])
	if items.is_empty():
		status_label.text = "Your clan has no hall yet. Its Leader can build one."
		return
	_menu(items, clan_hall_btn)

func _on_disband() -> void:
	var d = UiKit.info(self, "Disband your clan?", "The clan ends. Its members won't be pleased.")
	d.ok_button_text = "Disband"
	d.add_cancel_button("Keep it")
	d.confirmed.connect(func():
		status_label.text = Clans.disband(player_character)
		_refresh())

func _on_challenge() -> void:
	if selected_clan < 0 or selected_clan >= shown_clans.size():
		return
	var c: Dictionary = shown_clans[selected_clan]
	var d = UiKit.info(self, "Challenge %s?" % c.name, "Guild rules and town law forbid clan battles in town. If you challenge them, they'll meet you out in the field on your next expedition, within %d days.\n\nWin and your clan gains glory; withdraw and it loses some." % int(Clans._bc().get("challenge_days", 14)))
	d.ok_button_text = "Send the challenge"
	d.add_cancel_button("Not yet")
	d.confirmed.connect(func():
		_after(Clans.challenge(player_character, c)))

func _on_appoint_sub() -> void:
	var p = player_character
	var pc = Clans.player_clan(p)
	involve_menu.clear()
	_involve_acts.clear()
	for m in Clans.members(p, pc):
		involve_menu.add_item("%s%s  (%s-%s, rapport %d)" % ["☆ " if int(m.id) == int(pc.get("sub", -1)) else "", m.name, m.rank, m.cls, int(m.rapport)], _involve_acts.size())
		_involve_acts.append(func(): _after({"reason": Clans.appoint_sub(p, m)}))
	if _involve_acts.is_empty():
		return
	_popup_by(clan_sub_btn)

## Found a clan: name it (or take a suggestion), a motto, and your friends join.
func _on_found_clan() -> void:
	var p = player_character
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(480, 0)
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(480, 0)
	info.text = "The Guild charter costs %s. Founding with you: %s. You lead; one of them will be your Sub Leader." % [Currency.format_copper(int(Clans._pc().get("found_cost", 5000))), ", ".join(Clans.founding_friends(p).map(func(f): return f.name))]
	box.add_child(info)
	var nl := Label.new()
	nl.text = "Clan name"
	box.add_child(nl)
	var row := HBoxContainer.new()
	var name_edit := LineEdit.new()
	name_edit.text = Clans.gen_name(p)
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_edit)
	var reroll := Button.new()
	reroll.text = "Another"
	reroll.pressed.connect(func(): name_edit.text = Clans.gen_name(p))
	row.add_child(reroll)
	box.add_child(row)
	var ml := Label.new()
	ml.text = "Motto"
	box.add_child(ml)
	var motto_edit := LineEdit.new()
	motto_edit.text = Clans.gen_motto()
	box.add_child(motto_edit)
	var fd = UiKit.confirm(self, "Found a clan", "", "Found it", func():
		var r = Clans.found(p, name_edit.text, motto_edit.text)
		_after(r)
		if r.ok:
			selected_clan = 0
			UiKit.info(self, name_edit.text, r.reason), "Cancel", Callable(), 520, box)
	await get_tree().process_frame
	fd.reset_size()
	fd.popup_centered()

func _selected() -> Dictionary:
	return AdventurerManager.get_npc(player_character, selected_id) if selected_id >= 0 else {}

func _rapport_bar(r: int) -> String:
	var filled = int(round((r + 100) / 20.0))
	var col = "#7bd389" if r >= 20 else ("#e07a5f" if r <= -20 else "#d8d0c0")
	return "[color=%s]%s[/color][color=#555555]%s[/color] %d" % [col, "■".repeat(filled), "■".repeat(10 - filled), r]

func _update_details() -> void:
	var p = player_character
	var n = _selected()
	var day = WorldClock.day(p)
	if n.is_empty():
		details.text = "[i]Nobody here.[/i]" if tab == Tab.ROSTER else "[i]No one has fallen or retired yet.[/i]"
		for b in [chat_button, drink_button, gift_button, party_button, involve_button]:
			b.disabled = true
		return
	var t = "[b][font_size=22]%s[/font_size][/b]\n%s\n" % [n.name, AdventurerManager.title_line(n)]
	t += "[color=gray]%s[/color]\n\n" % AdventurerManager.status_text(p, n)
	var tg = AdventurerManager.tags(n)
	t += "[b]Rapport:[/b] %s%s\n" % [_rapport_bar(int(n.rapport)), ("   " + ", ".join(tg)) if not tg.is_empty() else ""]
	t += PersonalityManager.describe(n)
	if DriveQuests.status(n) == "active":
		t += "[b]Helping them:[/b] [color=#ffd166]%s[/color]\n" % DriveQuests.task_text(p, n)
	elif DriveQuests.can_offer(p, n):
		t += "[color=#ffd166]They want to ask you something (Get involved...).[/color]\n"
	t += MemoryManager.tavern_text(n, p)
	t += RelationsManager.describe(p, n)
	t += DramaManager.describe(p, n)
	t += Clans.describe(p, n)
	t += Favours.describe(p, n)
	t += Mentoring.describe(p, n)
	t += Outlaw.describe_npc(p, n)
	if String(n.get("birthplace", "")) != "":
		t += "[color=gray]From %s%s.[/color]\n" % [Regions.describe(String(n.birthplace)), " - your homeland" if Regions.same_region(p, n) else ""]
	if n.has("heir_of"):
		t += "[color=#ffd166]Heir to the legend of %s.[/color]\n" % n.heir_of
	if AdventurerManager.in_town(n) and tab == Tab.ROSTER:
		var hi = PersonalityManager.say(n, "greeting", p)
		if hi != "":
			t += "[i]%s[/i]\n" % hi
	var bond = BondManager.tier_name(n)
	if bond != "":
		t += "[b]Bond:[/b] [color=#ffd166]%s[/color]%s\n" % [bond, ("   Duo tech: %s" % BondManager.duo_data(n).get("name", "")) if BondManager.is_bonded(n) else ""]
	var known: Array = []
	for tr in n.traits:
		known.append(String(AdventurerManager.trait_data(tr).get("name", tr)) if tr in n.known_traits else "???")
	t += "[b]Traits:[/b] %s\n" % ", ".join(known)
	for tr in n.known_traits:
		t += "   [color=gray]%s: %s[/color]\n" % [AdventurerManager.trait_data(tr).get("name", tr), AdventurerManager.trait_data(tr).get("description", "")]
	t += "[b]Nature:[/b] %s\n" % (AdventurerManager.alignment_label(n) if AdventurerManager.alignment_known(n) else "[color=gray]Talk with them more to find out.[/color]")
	var rec: Dictionary = n.record
	t += "[b]Record:[/b] %d job%s, %d success%s, %d failure%s\n" % [int(rec.jobs), "" if int(rec.jobs) == 1 else "s", int(rec.wins), "" if int(rec.wins) == 1 else "es", int(rec.fails), "" if int(rec.fails) == 1 else "s"]
	if not n.history.is_empty():
		t += "\n[b]Lately[/b]\n"
		var h: Array = n.history.duplicate()
		h.reverse()
		for e in h.slice(0, 6):
			t += "[color=gray]Day %d[/color]  %s\n" % [int(e.day), e.text]
	details.text = t
	var here = AdventurerManager.in_town(n) and tab == Tab.ROSTER
	chat_button.disabled = not here or int(n.chat_day) == day
	drink_button.disabled = not here or int(n.drank_day) == day or p.currency.copper < AdventurerManager.drink_price(p)
	drink_button.text = "Buy a Drink (%s)" % Currency.format_short(AdventurerManager.drink_price(p))
	drink_button.tooltip_text = "A round costs %s." % Currency.format_copper(AdventurerManager.drink_price(p))
	gift_button.disabled = not here or int(n.gift_day) == day
	involve_button.disabled = not here
	var member = PartyManager.is_member(p, int(n.id))
	var hired = PartyManager.is_hired(n)
	party_button.text = ("Let Go" if hired else "Dismiss") if member else "Invite to Team"
	var why = PartyManager.why_not_recruit(p, int(n.id))
	party_button.disabled = tab != Tab.ROSTER or (not member and why != "")
	party_button.tooltip_text = ("They'll go back to work (the fee is theirs)." if hired else "") if member else (why if why != "" else "A permanent place on your team.")
	hire_button.visible = not member
	var hwhy = PartyManager.why_not_hire(p, int(n.id))
	hire_button.text = "Hire %s" % Currency.format_short(PartyManager.hire_fee(p, n))
	hire_button.disabled = tab != Tab.ROSTER or hwhy != ""
	hire_button.tooltip_text = hwhy if hwhy != "" else "Hire %s for one expedition: %s now, and %d%% of the gold." % [n.name, Currency.format_copper(PartyManager.hire_fee(p, n)), int(round(PartyManager.hire_share(n) * 100))]

## Tavern talk: tips about rumoured elites and caches (RumorManager).
func _on_rumours() -> void:
	RumorManager.refresh(player_character, true)
	var day = WorldClock.day(player_character)
	var t := ""
	for r in RumorManager.list(player_character):
		t += "• %s\n   [color=gray]%d day%s left%s[/color]\n\n" % [RumorManager.text(r), max(0, int(r.expires) - day), "" if int(r.expires) - day == 1 else "s", " - already stirred up" if r.get("spawned", false) else ""]
	var talk = TemperamentManager.talk(player_character, 10)
	if not talk.is_empty():
		t += "[b]Tavern talk[/b]\n"
		for l in talk:
			t += "[color=gray]Day %d[/color]  %s\n" % [int(l.day), l.text]
	UiKit.info(self, "Rumours", t if t != "" else "[i]Nobody's talking tonight.[/i]")

## A bard tells one of the Legends of past worlds (LegendManager).
func _on_bard() -> void:
	var song = LegendManager.bard_song()
	if song == "":
		return
	UiKit.info(self, "The Bard", song, 620)

## A company has invited you along (DramaManager): join them, decline, or decide later.
func _on_invitation() -> void:
	var p = player_character
	var inv = DramaManager.invitation(p)
	if inv.is_empty():
		_refresh()
		return
	var c = DramaManager.company(p, int(inv.company))
	var names = DramaManager.company_members(p, c).map(func(m): return "%s (%s %s, Lv %d)" % [m.name, m.rank, m.cls, int(m.level)])
	var d = UiKit.info(self, c.name, "%s invite you along on their next job:\n  %s\n\nThey'd fight beside you on your next expedition (taking their share of the gold), then go back to their own work.\nThe offer stands until day %d." % [c.name, "\n  ".join(names), int(inv.expires)])
	d.ok_button_text = "Join them"
	d.add_button("Decline", true, "decline")
	d.add_cancel_button("Later")
	d.confirmed.connect(func(): _after(DramaManager.accept_invitation(p)))
	d.custom_action.connect(func(_a):
		status_label.text = DramaManager.decline_invitation(p)
		_refresh()
		d.queue_free())

## Their drive (DriveQuests) and your social actions (SocialActions).
func _on_involve() -> void:
	var p = player_character
	var n = _selected()
	if n.is_empty():
		return
	involve_menu.clear()
	_involve_acts.clear()
	var add := func(text: String, act: Callable, disabled: bool, tip: String):
		involve_menu.add_item(text, _involve_acts.size())
		var i := involve_menu.get_item_index(_involve_acts.size())
		involve_menu.set_item_disabled(i, disabled)
		if tip != "":
			involve_menu.set_item_tooltip(i, tip)
		_involve_acts.append(act)
	# their drive
	var st := DriveQuests.status(n)
	if st == "active":
		if DriveQuests.can_deliver(p, n):
			add.call("Hand it over: %s" % DriveQuests.task_text(p, n), func(): _after(DriveQuests.deliver(p, n)), false, "")
		else:
			add.call("Helping: %s" % DriveQuests.task_text(p, n), func(): pass, true, "")
	else:
		var why := DriveQuests.why_not(p, n)
		if why == "":
			add.call("Ask about their drive...", func(): _ask_drive(n), false, "")
		elif why != "-":
			add.call("Their drive", func(): pass, true, why)
	# social actions
	var opts := SocialActions.options(p, n)
	if not opts.is_empty():
		involve_menu.add_separator()
	for id in opts:
		for other in opts[id]:
			var tip := ""
			if id == "peace":
				tip = "About %d%% to work." % int(round(SocialActions.peace_chance(p, n, other) * 100))
			add.call(SocialActions.label(id, other), func(): _after(SocialActions.act(p, n, id, other)), false, tip)
	if Favours.can_hand_over(p, n):
		var fv := Favours.of_npc(p, n)
		add.call("Hand over the %s you promised" % Favours._item_name(String(fv.item)), func(): _after(Favours.hand_over(p, n)), false, "")
	if Mentoring.is_apprentice(p, n):
		add.call("Release your apprentice", func(): _after(Mentoring.release(p)), false, "They'll take it hard.")
	elif not Mentoring.is_student(n) and RankManager.get_rank_index(p) >= RankManager.rank_index(String(Mentoring.cfg().get("min_rank", "C"))):
		var mw := Mentoring.why_not(p, n)
		add.call("Take as apprentice", func(): _after(Mentoring.take(p, n)), mw != "", mw if mw != "" else "Weekly lessons: they learn fast, and may come to fight the way you do.")
	if not Outlaw.warrant_for(p, n).is_empty():
		involve_menu.add_separator()
		add.call("Turn them in to the watch", func(): _after(Outlaw.turn_in(p, n)), not AdventurerManager.in_town(n), "About %d%% the watch catches them; half the warrant is yours.%s" % [int(round(Outlaw.turn_in_chance(p, n) * 100)), " They're your friend." if int(n.rapport) >= 40 else ""])
	involve_menu.add_separator()
	var ppw := Outlaw.why_not_pickpocket(p, n)
	add.call("Pick their pocket", func(): _crime_after(Outlaw.pickpocket(p, n)), ppw != "", ppw if ppw != "" else "About %d%%. Others in town may see." % int(round(Outlaw.pickpocket_chance(p, n) * 100)))
	var exw := Outlaw.why_not_extort(p, n)
	add.call("Lean on them for money", func(): _crime_after(Outlaw.extort(p, n)), exw != "", exw if exw != "" else "About %d%% they pay up. A crime - and they'll hate you." % int(round(Outlaw.extort_chance(p, n) * 100)))
	var pw := Favours.why_not_press(p, n)
	if pw != "-":
		involve_menu.add_separator()
		add.call("Press them for your money", func(): _after(Favours.press(p, n)), pw != "", pw if pw != "" else "About %d%% they'll pay up." % int(round(Favours.press_chance(p, n) * 100)))
		add.call("Forgive the debt (%s)" % Currency.format_short(int(n.loan_owed.amount)), func(): _after(Favours.forgive(p, n)), false, "They'll be grateful.")
	var cw := Clans.why_not_invite(p, n)
	if cw != "-":
		involve_menu.add_separator()
		add.call("Invite to %s" % Clans.player_clan(p).name, func(): _after(Clans.invite(p, n)), cw != "", cw if cw != "" else "About %d%% they'll say yes." % int(round(Clans.invite_chance(n) * 100)))
	var sw := SocialActions.why_not(p, n)
	if opts.is_empty() and sw != "":
		add.call(sw, func(): pass, true, "")
	if _involve_acts.is_empty():
		add.call("Nothing to get involved in right now.", func(): pass, true, "")
	_popup_by(involve_button)

func _ask_drive(n: Dictionary) -> void:
	var p = player_character
	var d = UiKit.info(self, n.name, "%s\n\n[color=gray]%s[/color]" % [DriveQuests.offer_text(p, n), DriveQuests.task_text(p, n)])
	d.ok_button_text = "I'll help"
	d.add_cancel_button("Not now")
	d.confirmed.connect(func(): _after(DriveQuests.accept(p, n)))

## A story beat waiting for your choice (StoryManager).
func _on_stories() -> void:
	var p = player_character
	var waiting := StoryManager.pending(p)
	if waiting.is_empty():
		_refresh()
		return
	var beat: Dictionary = waiting[0]
	var ch := StoryManager.choices(p, beat)
	var d = UiKit.info(self, StoryManager.title(p, beat), StoryManager.text(p, beat), 560)
	if ch.is_empty():
		return
	d.ok_button_text = String(ch[0][1])
	d.confirmed.connect(func(): _story_result(StoryManager.choose(p, beat, String(ch[0][0]))))
	for c in ch.slice(1):
		d.add_button(String(c[1]), true, String(c[0]))
	d.custom_action.connect(func(a):
		d.queue_free()
		_story_result(StoryManager.choose(p, beat, String(a))))

func _story_result(text: String) -> void:
	SaveManager.save_game(player_character)
	_refresh()
	if selected_id >= 0:
		_update_details()
	if text != "":
		UiKit.info(self, "", text)

func _after(r: Dictionary) -> void:
	status_label.text = r.reason
	_refresh()

func _on_hire_pressed() -> void:
	_after(PartyManager.hire(player_character, selected_id))

func _on_party_pressed() -> void:
	var p = player_character
	if PartyManager.is_member(p, selected_id):
		var n = AdventurerManager.get_npc(p, selected_id)
		if PartyManager.is_hired(n):
			PartyManager.release_hire(p, n, "Was let go by %s before setting out." % p.name)
			_after({"ok": true, "reason": "%s goes back to work." % n.name})
			return
		_after(PartyManager.dismiss(p, selected_id))
	else:
		_after(PartyManager.recruit(p, selected_id))

func _on_chat() -> void:
	_after(AdventurerManager.chat(player_character, selected_id))

func _on_drink() -> void:
	_after(AdventurerManager.drink(player_character, selected_id))

var _gift_keys: Array = []

func _on_gift_pressed() -> void:
	gift_menu.clear()
	_gift_keys.clear()
	var p = player_character
	for key in p.inventory.items.keys():
		var e = p.inventory.items[key]
		if e.item == null or p.equipment.values().has(e.item):
			continue
		gift_menu.add_item("%s%s  (%s)" % [e.item.display_name, "" if int(e.quantity) <= 1 else " x%d" % int(e.quantity), Currency.format_copper(int(e.item.value))], _gift_keys.size())
		_gift_keys.append(key)
	if _gift_keys.is_empty():
		status_label.text = "Your pack is empty."
		return
	_popup_by(gift_button, gift_menu)

func _on_gift_chosen(id: int) -> void:
	if id >= 0 and id < _gift_keys.size():
		_after(AdventurerManager.gift(player_character, selected_id, String(_gift_keys[id])))

func _on_back_pressed() -> void:
	SaveManager.save_game(player_character)
	SceneManager.change_to_town(player_character)

## The innkeeper greets you by your town standing (TownStanding).
func _town_greet() -> void:
	if player_character and status_label and status_label.text == "":
		status_label.text = TownStanding.greet(player_character, "inn")
