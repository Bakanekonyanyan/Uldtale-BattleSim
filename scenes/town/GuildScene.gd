# res://scenes/town/GuildScene.gd
# Guild screen: bounty board, active bounties, turn-in.
# All rules live in GuildManager; this script only builds and updates the UI.
# Uses the shop background until dedicated art exists.
extends Control

enum Tab { BOARD, ACTIVE, TURN_IN, LOST_FOUND, INFIRMARY, RANK, TROPHIES }
const TAB_NAMES := ["Board", "Active", "Turn In", "Lost Gear", "Infirmary", "Rank", "Trophies"]
var lost_index := -1
var trophy_index := 0
var rank_index := -1

var player_character: CharacterData
var tab: Tab = Tab.BOARD
var shown: Array = []          # bounties listed for the current tab
var selected_uid: int = -1

# UI (built in code)
var header_label: Label
var tab_buttons: Array[Button] = []
var bounty_list: ItemList
var details: RichTextLabel
var primary_button: Button      # Accept / Abandon / Turn In
var reroll_button: Button
var status_label: Label
var abandon_dialog: ConfirmationDialog

func _ready():
	call_deferred("_town_greet")
	_build_ui()
	if player_character == null:
		player_character = CharacterManager.get_current_character()
	_refresh()

## Called by SceneManager when navigating here.
func set_player(character: CharacterData) -> void:
	player_character = character
	if is_node_ready():
		_refresh()

# === UI CONSTRUCTION ===

func _build_ui() -> void:
	var ui: CanvasLayer = $UI
	header_label = ScreenChrome.attach(self, "Adventurers' Guild", _on_back_pressed).info_label

	for i in range(TAB_NAMES.size()):
		# two rows (4 + 3) under the list's width, so the labels stay readable
		var row := 0 if i < 4 else 1
		var per := 4 if row == 0 else 3
		var w := (440.0 - (per - 1) * 4.0) / per
		var col := i if row == 0 else i - 4
		var b = _button(ui, TAB_NAMES[i], Vector2(32 + col * (w + 4), 72 + row * 38), func(): _set_tab(i), Vector2(w, 34))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 16)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var sb: StyleBox = b.get_theme_stylebox(st)
			if sb == null:
				continue
			var tight: StyleBox = sb.duplicate()
			tight.content_margin_left = 3
			tight.content_margin_right = 3
			b.add_theme_stylebox_override(st, tight)
		tab_buttons.append(b)

	bounty_list = ItemList.new()
	ScreenChrome.place(bounty_list, Rect2(32, 154, 440, 470))   # under the two tab rows
	bounty_list.item_selected.connect(_on_bounty_selected)
	ui.add_child(bounty_list)

	var panel = Panel.new()
	panel.position = Vector2(496, 72)
	panel.size = Vector2(672, 440)
	ui.add_child(panel)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.position = Vector2(16, 12)
	details.size = Vector2(640, 416)
	panel.add_child(details)

	# Guild services under the details panel (the header row belongs to the panel)
	_button(ui, "Ledger", Vector2(496, 580), func(): LedgerBoard.open(self, player_character), Vector2(148, 36))
	_button(ui, "Training", Vector2(652, 580), _on_training, Vector2(148, 36))
	_button(ui, "Retire...", Vector2(808, 580), _on_retire, Vector2(148, 36))
	_button(ui, "Maps", Vector2(964, 580), func(): MapTradeBoard.open(self, player_character), Vector2(148, 36))
	primary_button = _button(ui, "Accept", Vector2(496, 526), _on_primary_pressed)
	reroll_button = _button(ui, "Reroll Board", Vector2(660, 526), _on_reroll_pressed, Vector2(220, 40))

	status_label = _label(ui, "", Vector2(496, 624), 16)
	status_label.size = Vector2(500, 50)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD

	abandon_dialog = ConfirmationDialog.new()
	abandon_dialog.title = "Abandon Bounty"
	abandon_dialog.confirmed.connect(func(): _do_abandon(true))
	abandon_dialog.add_button("Take the demerit", true, "demerit")
	abandon_dialog.custom_action.connect(func(action):
		if action == "demerit":
			abandon_dialog.hide()
			_do_abandon(false))
	ui.add_child(abandon_dialog)

func _label(parent: Node, text: String, pos: Vector2, font_size: int) -> Label:
	var l = Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, pos: Vector2, handler: Callable, min_size := Vector2(150, 40)) -> Button:
	var b = Button.new()
	b.text = text
	b.position = pos
	b.custom_minimum_size = min_size
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

# === REFRESH ===

func _set_tab(new_tab: int) -> void:
	tab = new_tab as Tab
	selected_uid = -1
	status_label.text = ""
	_refresh()

func _refresh() -> void:
	if player_character == null or bounty_list == null:
		return
	var p = player_character
	header_label.text = "%s   Guild Points: %d   Demerits: %d   Money: %s" % [
		RankManager.display(RankManager.get_rank(p)), GuildManager.get_points(p), GuildManager.get_demerits(p), p.currency.get_formatted()]
	for i in range(tab_buttons.size()):
		tab_buttons[i].button_pressed = i == tab

	if tab == Tab.LOST_FOUND or tab == Tab.INFIRMARY:
		shown = []
		_refresh_recovery()
		return
	if tab == Tab.RANK:
		shown = []
		_refresh_rank()
		return
	if tab == Tab.TROPHIES:
		shown = []
		_refresh_trophies()
		return
	match tab:
		Tab.BOARD:
			shown = GuildManager.get_board(p)
		Tab.ACTIVE:
			shown = GuildManager.get_active(p)
		Tab.TURN_IN:
			shown = GuildManager.get_active(p).filter(func(b): return GuildManager.is_complete(p, b))

	bounty_list.clear()
	for b in shown:
		var text = b.title
		if b.get("trial", false):
			text = "★ " + text
		if b.get("urgent", false):
			text = "! " + text
		if tab == Tab.ACTIVE:
			text += "  [%s]" % ("ready!" if GuildManager.is_complete(p, b) else ("trial" if b.get("trial", false) else ("urgent: %d/%d" % [int(b.progress), int(b.count)] if b.get("urgent", false) else "%d day%s left" % [int(b.deadline), "" if int(b.deadline) == 1 else "s"])))
		var idx = bounty_list.add_item(text)
		if tab != Tab.BOARD and GuildManager.is_complete(p, b):
			bounty_list.set_item_custom_fg_color(idx, Color(0.6, 1.0, 0.6))

	var keep = -1
	for i in range(shown.size()):
		if int(shown[i].uid) == selected_uid:
			keep = i
	if keep < 0 and not shown.is_empty():
		keep = 0
	if keep >= 0:
		bounty_list.select(keep)
		selected_uid = int(shown[keep].uid)
	else:
		selected_uid = -1
	_update_details()

# === RANK (RankManager) ===

func _refresh_rank() -> void:
	var p = player_character
	var ids = RankManager.rank_ids()
	var current = RankManager.get_rank_index(p)
	bounty_list.clear()
	reroll_button.visible = false
	for i in range(ids.size()):
		var label = RankManager.display(ids[i])
		if i == current:
			label += "  (you)"
		elif i == current + 1:
			label += "  (next)"
		var idx = bounty_list.add_item(label)
		if i < current:
			bounty_list.set_item_custom_fg_color(idx, Color(0.6, 0.6, 0.6))
		elif i == current:
			bounty_list.set_item_custom_fg_color(idx, Color(0.6, 1.0, 0.6))
	if rank_index < 0 or rank_index >= ids.size():
		rank_index = min(current + 1, ids.size() - 1)
	bounty_list.select(rank_index)
	var rid: String = ids[rank_index]
	var r = RankManager.info(rid)
	var st = RankManager.promotion_status(p)
	var t = "[b][font_size=22]%s[/font_size][/b]\n[i]%s[/i]\n\n" % [RankManager.display(rid), r.get("description", "")]
	t = Reputation.describe(p) + TownStanding.describe(p) + Outlaw.describe(p) + Underworld.describe(p) + Outlaw.describe_warrants(p) + t   # your name and standing, whichever rank you look at
	t += "[b]Perks[/b]\n"
	for line in RankManager.describe_perks(rid):
		t += "  • %s\n" % line
	primary_button.text = "Take Trial"
	primary_button.disabled = true
	if rank_index <= current:
		t += "\n[color=lime]%s[/color]" % ("Your current rank." if rank_index == current else "Already achieved.")
		if st.trial_state == "top" and rank_index == current:
			t += "\n[color=gold]You stand at the top of the Guild.[/color]"
	elif rank_index == current + 1:
		var trial: Dictionary = r.get("trial", {})
		t += "\n[b]Promotion requirements[/b]\n"
		t += "  %s Guild Points: %d / %d\n" % ["[color=lime]✔[/color]" if int(st.points) >= int(st.points_needed) else "[color=orange]✘[/color]", int(st.points), int(st.points_needed)]
		t += "  %s Demerits: %d (must be below %d)\n" % ["[color=orange]✘[/color]" if st.blocked_by_demerits else "[color=lime]✔[/color]", int(st.demerits), RankManager.demerit_block()]
		t += "  Trial: [b]%s[/b] - %s\n" % [trial.get("title", "?"), trial.get("description", "")]
		if int(trial.get("gold", 0)) > 0:
			t += "  [color=gray]Trial reward: %s[/color]\n" % Currency.format_copper(int(trial.gold))
		match st.trial_state:
			"available":
				t += "\n[color=lime]The Guild Master will see you. Take the trial when you're ready (no deadline, no penalty).[/color]"
				primary_button.disabled = false
			"active":
				t += "\n[color=yellow]Trial in progress. It's in your Active bounties.[/color]"
			"ready":
				t += "\n[color=lime][b]Trial complete! Report to the Guild Master.[/b][/color]"
				primary_button.text = "Get Promoted"
				primary_button.disabled = false
			"demerits":
				t += "\n[color=orange]Too many demerits. Each completed bounty works one off.[/color]"
			"need_points":
				t += "\n[color=gray]Earn Guild Points from bounties to qualify.[/color]"
	if Underworld.expelled(p):
		var rc: Dictionary = Underworld._rc()
		var rq := Underworld.redemption_request(p)
		var why := Underworld.why_not_redeem(p)
		t += "\n\n[color=#ff6b6b][b]Expelled, for good[/b] - unless you clear your name: %d dangerous Guild requests, one at a time, from level %d. Any new crime voids them all.[/color]" % [rc.get("requests", []).size(), int(rc.get("min_level", 15))]
		t += "\nDone: %d of %d." % [int(Underworld.redemption(p).get("done", 0)), rc.get("requests", []).size()]
		if not rq.is_empty():
			t += "\n[color=yellow]Open: %s. It's in your Active bounties.[/color]" % rq.title
		elif why != "":
			t += "\n[color=gray]%s[/color]" % why
		primary_button.text = "Clear your name"
		primary_button.disabled = why != ""
	else:
		t += "\n[color=gray]Requires %d Guild Points and the %s.[/color]" % [int(r.get("points", 0)), r.get("trial", {}).get("title", "trial")]
	details.text = t

func _on_rank_primary() -> void:
	var p = player_character
	var st = RankManager.promotion_status(p)
	if Underworld.expelled(p):
		status_label.text = Underworld.take_redemption(p).reason
	elif st.trial_state == "ready":
		status_label.text = GuildManager.turn_in(p, int(RankManager.get_trial(p).uid)).reason
		rank_index = -1
	else:
		status_label.text = RankManager.start_trial(p).reason
	_refresh()

# === TROPHIES (GuildManager.sell_trophy) ===

func _refresh_trophies() -> void:
	var p = player_character
	bounty_list.clear()
	reroll_button.visible = false
	primary_button.text = "Sell them"
	var offer: Array = GuildManager.trophy_offer(p)
	for o in offer:
		bounty_list.add_item("%s  ×%d" % [o.name, int(o.count)])
	var t = "[b][font_size=22]Trophies[/font_size][/b]\n\n"
	t += "The Guild pays for proof of kills: goblin ears, orc snouts, troll fangs, fairy wings. Crafters use them too (the Alchemist, the Blacksmith's Forge).\n\n"
	t += "[b]Guild Points from trophies left this week:[/b] %d\n\n" % GuildManager.trophy_points_left(p)
	if offer.is_empty():
		details.text = t + "[i]You have no trophies. Enemies drop them when you defeat them.[/i]"
		primary_button.disabled = true
		return
	trophy_index = clamp(trophy_index, 0, offer.size() - 1)
	bounty_list.select(trophy_index)
	var o: Dictionary = offer[trophy_index]
	t += "[b]%s[/b]  ×%d\n  Each: %s and %s Guild Points\n  All of them: [color=lime]%s[/color] and up to %d Guild Points" % [
		o.name, int(o.count), Currency.format_copper(int(o.copper)), str(snappedf(float(o.points), 0.01)),
		Currency.format_copper(int(o.copper) * int(o.count)), int(floor(float(o.points) * int(o.count)))]
	details.text = t
	primary_button.disabled = false

# === LOST & FOUND / INFIRMARY (DefeatManager) ===

func _refresh_recovery() -> void:
	var p = player_character
	bounty_list.clear()
	reroll_button.visible = false
	if tab == Tab.LOST_FOUND:
		var lf = DefeatManager.get_lost_found(p)
		for e in lf:
			var name = String(e.item.get("name", "?"))
			var idx = bounty_list.add_item("%s  -  %s" % [name, Currency.format_copper(int(e.price))])
			bounty_list.set_item_custom_fg_color(idx, ScreenChrome.rarity_color(SaveManager.equipment_from_save(e.item)))
		lost_index = clamp(lost_index, 0, lf.size() - 1) if not lf.is_empty() else -1
		if lost_index >= 0:
			bounty_list.select(lost_index)
		primary_button.text = "Buy back"
		if lf.is_empty():
			details.text = "[i]Nothing in Lost & Found. Gear you lose in a defeat ends up here.[/i]"
			primary_button.disabled = true
			return
		var e = lf[lost_index]
		var item = SaveManager.equipment_from_save(e.item)
		var t = item.get_full_description() if item else String(e.item.get("name", ""))
		t += "\n[b]Buy back:[/b] %s   [color=gray](price scales with rarity, item level and upgrades)[/color]\n" % Currency.format_copper(int(e.price))
		t += "[color=orange]Sold off in %d day(s).[/color]" % int(e.expires_in)
		details.text = t
		primary_button.disabled = p.currency.copper < int(e.price)
	else:
		var inj = DefeatManager.get_injuries(p)
		for x in inj:
			var info = DefeatManager.injury_info(String(x.id))
			bounty_list.add_item("%s  (%d day(s) left)" % [info.get("name", x.id), int(x.remaining)])
		primary_button.text = "Treat all"
		if inj.is_empty():
			details.text = "[i]You're in good health.[/i]"
			primary_button.disabled = true
			return
		var t = "[b][font_size=22]Infirmary[/font_size][/b]\n\n"
		for x in inj:
			var info = DefeatManager.injury_info(String(x.id))
			var bits: Array = []
			for k in info.get("stats", {}):
				var v = float(info.stats[k])
				bits.append(("%d%% " % int(round(v * 100)) if abs(v) < 1.0 else "%d " % int(v)) + String(k).replace("_pct", "").replace("_", " "))
			t += "[b]%s[/b]: %s  [color=gray](%s; heals in %d day(s))[/color]\n" % [info.get("name", x.id), info.get("description", ""), ", ".join(bits), int(x.remaining)]
		t += "\n[b]Treatment:[/b] %s" % Currency.format_copper(DefeatManager.treatment_cost(p))
		details.text = t
		primary_button.disabled = p.currency.copper < DefeatManager.treatment_cost(p)

func _selected() -> Dictionary:
	for b in shown:
		if int(b.uid) == selected_uid:
			return b
	return {}

func _update_details() -> void:
	var p = player_character
	var b = _selected()
	reroll_button.visible = tab == Tab.BOARD
	reroll_button.text = "Reroll Board (%s)" % Currency.format_copper(GuildManager.get_reroll_fee(p))
	primary_button.text = ["Accept", "Abandon", "Turn In"][tab]
	if tab == Tab.ACTIVE and b.get("trial", false):
		primary_button.text = "Set Aside"

	if b.is_empty():
		details.text = ["[i]The board is empty. It refreshes whenever time passes (an expedition or a night at the Inn).[/i]",
			"[i]No active bounties. Accept some from the Board (up to %d at your rank).[/i]" % GuildManager.max_active(p),
			"[i]Nothing ready to turn in yet.[/i]"][tab]
		primary_button.disabled = true
		return

	var done = GuildManager.is_complete(p, b)
	var t = "[b][font_size=22]%s[/font_size][/b]\n\n" % b.title
	if b.get("trial", false):
		t += "[color=gold]Promotion trial[/color] - %s\n\n" % b.get("description", "")
	t += "[b]Objective:[/b] %s\n" % GuildManager.describe_objective(p, b)
	if b.get("trial", false) and not done:
		t += "[b]Deadline:[/b] none\n"
	elif tab == Tab.BOARD:
		t += "[b]Deadline:[/b] %d days after accepting\n" % GuildManager.deadline_days()
	elif not done:
		t += "[b]Deadline:[/b] %d day%s left\n" % [int(b.deadline), "" if int(b.deadline) == 1 else "s"]
	else:
		t += "[color=lime][b]Complete - turn it in for your reward![/b][/color]\n"
	t += "\n[b]Reward:[/b] %s\n" % GuildManager.describe_rewards(b)
	if tab != Tab.TURN_IN and not b.get("trial", false):
		t += "\n[color=gray]Missing the deadline or abandoning costs %d Guild Points and a demerit (or pay %s to abandon without one).[/color]" % [
			GuildManager.get_point_penalty(b), Currency.format_copper(GuildManager.get_abandon_fee(b))]
	details.text = t

	match tab:
		Tab.BOARD:
			primary_button.disabled = GuildManager.active_count(p) >= GuildManager.max_active(p)
		Tab.ACTIVE:
			primary_button.disabled = false
		Tab.TURN_IN:
			primary_button.disabled = not done

# === ACTIONS ===

func _on_bounty_selected(index: int) -> void:
	if tab == Tab.LOST_FOUND:
		lost_index = index
		_refresh_recovery()
		return
	if tab == Tab.INFIRMARY:
		return                      # injuries are treated together; nothing to pick
	if tab == Tab.TROPHIES:
		trophy_index = index
		_refresh_trophies()
		return
	if tab == Tab.RANK:
		rank_index = index
		_refresh_rank()
		return
	if index >= 0 and index < shown.size():
		selected_uid = int(shown[index].uid)
		_update_details()

func _on_primary_pressed() -> void:
	if tab == Tab.LOST_FOUND:
		status_label.text = DefeatManager.buy_back(player_character, lost_index).reason
		_refresh()
		return
	if tab == Tab.INFIRMARY:
		status_label.text = DefeatManager.treat(player_character).reason
		_refresh()
		return
	if tab == Tab.TROPHIES:
		var offer: Array = GuildManager.trophy_offer(player_character)
		if trophy_index < offer.size():
			var r = GuildManager.sell_trophy(player_character, String(offer[trophy_index].id))
			status_label.text = r.reason
			if r.ok:
				Sound.play("coin")
		_refresh()
		return
	if tab == Tab.RANK:
		_on_rank_primary()
		return
	var b = _selected()
	if b.is_empty():
		return
	match tab:
		Tab.BOARD:
			status_label.text = GuildManager.accept(player_character, selected_uid).reason
		Tab.ACTIVE:
			if b.get("trial", false):
				status_label.text = GuildManager.abandon(player_character, selected_uid, false).reason
				selected_uid = -1
				_refresh()
				return
			abandon_dialog.dialog_text = "Abandon \"%s\"?\n\nPay %s to leave cleanly, or take a demerit (-%d Guild Points)." % [
				b.title, Currency.format_copper(GuildManager.get_abandon_fee(b)), GuildManager.get_point_penalty(b)]
			abandon_dialog.ok_button_text = "Pay %s" % Currency.format_copper(GuildManager.get_abandon_fee(b))
			abandon_dialog.popup_centered()
			return
		Tab.TURN_IN:
			status_label.text = GuildManager.turn_in(player_character, selected_uid).reason
	selected_uid = -1
	_refresh()

func _do_abandon(pay_fee: bool) -> void:
	status_label.text = GuildManager.abandon(player_character, selected_uid, pay_fee).reason
	selected_uid = -1
	_refresh()

func _on_reroll_pressed() -> void:
	status_label.text = GuildManager.reroll_board(player_character).reason
	selected_uid = -1
	_refresh()

func _on_back_pressed() -> void:
	SaveManager.save_game(player_character)
	SceneManager.change_to_town(player_character)

## Armour training (ArmorTraining): what you're trained in, penalties worn,
## and promotions' training points to spend.
func _on_training() -> void:
	var p = player_character
	var pen = ArmorTraining.penalties(p)
	var t := "Trained in armour up to [b]%s[/b]%s.\n" % [ArmorTraining.trained_weight(p).capitalize(), " and [b]shields[/b]" if ArmorTraining.shield_trained(p) else ""]
	t += "[color=gray]You can wear anything, but untrained armour costs accuracy, dodge and extra SP per piece.[/color]\n"
	if int(pen.pieces) > 0 or pen.shield:
		t += "[color=#ff9f6b]Wearing %d untrained piece%s%s: %+d%% accuracy, %+d%% dodge, +%d%% SP costs.[/color]\n" % [int(pen.pieces), "" if int(pen.pieces) == 1 else "s", " and an untrained shield" if pen.shield else "",
			int(round(float(pen.accuracy) * 100)), int(round(float(pen.dodge) * 100)), int(round(float(pen.sp_cost) * 100))]
	t += "\nTraining points: [b]%d[/b] (one per promotion)." % ArmorTraining.points(p)
	var d = UiKit.info(self, "Guild Training", t)
	if ArmorTraining.points(p) > 0:
		for o in ArmorTraining.options(p):
			d.add_button("Train: %s" % o.text, false, String(o.id))
	d.custom_action.connect(func(id):
		var msg = ArmorTraining.train(p, String(id))
		if msg != "":
			status_label.text = msg
			SaveManager.save_game(p)
		d.queue_free())

## Retire: end this character's story and write their Legend (LegendManager).
func _on_retire() -> void:
	UiKit.confirm(self, "Retire?", "Retire %s from adventuring?\n\nYour Chronicle will be written as a Legend - told by bards, kept in the Hall of Legends, and remembered in every world you play after.\nThis character's story ends here." % player_character.name,
		"Write my Legend", func():
			var leg = LegendManager.retire(player_character)
			SaveManager.save_game(player_character)
			UiKit.info(self, "Your Legend", LegendManager.legend_text(leg), 700, 480, func(): SceneManager.change_to_main_menu()))

## The keeper greets you by your town standing (TownStanding).
func _town_greet() -> void:
	if player_character and status_label and status_label.text == "":
		status_label.text = TownStanding.greet(player_character, "guild")
