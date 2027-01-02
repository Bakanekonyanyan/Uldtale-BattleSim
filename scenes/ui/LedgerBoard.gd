# res://scenes/ui/LedgerBoard.gd
# The Guild Ledger standings (LedgerManager): rank, renown and deeds for the
# top adventurers and you, with weekly movement. Click a row for details.
class_name LedgerBoard
extends CanvasLayer

var player: CharacterData
var rows: Array = []
var list: Tree
var details: RichTextLabel

static func open(parent: Node, p: CharacterData) -> LedgerBoard:
	var b = LedgerBoard.new()
	b.player = p
	parent.add_child(b)
	return b

func _ready() -> void:
	(func(): HudStyle.dress_modal(self)).call_deferred()   # zine look (HudStyle)
	layer = 60
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(1200, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel = Panel.new()
	panel.position = Vector2(60, 40)
	panel.size = Vector2(1080, 640)
	add_child(panel)
	var title = Label.new()
	title.text = "Guild Ledger"
	title.position = Vector2(24, 12)
	title.add_theme_font_size_override("font_size", 24)
	panel.add_child(title)
	var sub = Label.new()
	sub.text = LedgerManager.summary(player)
	sub.position = Vector2(220, 8)
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color("ffd166"))
	panel.add_child(sub)
	var crown = Label.new()
	var ch = LedgerManager.champion(player)
	crown.text = ("Reigning Champion: %s (Year %d)" % [("you" if ch.is_player else String(ch.name)), int(ch.year)] if not ch.is_empty() else "No Champion crowned yet") \
		+ "   -   The Crowning in %d day%s" % [LedgerManager.days_to_crowning(player), "" if LedgerManager.days_to_crowning(player) == 1 else "s"]
	crown.position = Vector2(220, 30)
	crown.add_theme_font_size_override("font_size", 13)
	crown.add_theme_color_override("font_color", Color("c9b8ff"))
	panel.add_child(crown)
	list = Tree.new()
	list.position = Vector2(20, 60)
	list.size = Vector2(620, 506)
	list.columns = 7
	list.column_titles_visible = true
	list.hide_root = true
	list.select_mode = Tree.SELECT_ROW
	var titles = ["#", "Adventurer", "Rank", "Renown", "Deepest", "Bosses", "Week"]
	var widths = [40, 230, 50, 80, 70, 64, 56]
	for c in range(7):
		list.set_column_title(c, titles[c])
		list.set_column_custom_minimum_width(c, widths[c])
		list.set_column_expand(c, c == 1)
	list.item_selected.connect(func(): _show(int(list.get_selected().get_metadata(0))))
	panel.add_child(list)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.position = Vector2(660, 76)
	details.size = Vector2(400, 490)
	panel.add_child(details)
	var hint = Label.new()
	hint.text = "Renown: rank, Guild points, deepest floor, bosses, level, World Firsts, crowns and title defences. Reach S-rank and #1 to face the Ascension Trial."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.clip_text = true
	hint.position = Vector2(20, 574)
	hint.custom_minimum_size = Vector2(350, 0)
	hint.size = Vector2(350, 48)
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(0.75, 0.72, 0.65)
	panel.add_child(hint)
	var close = Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(150, 40)
	close.position = Vector2(910, 584)
	close.pressed.connect(queue_free)
	panel.add_child(close)
	var firsts_btn = Button.new()
	firsts_btn.text = "World Firsts"
	firsts_btn.custom_minimum_size = Vector2(150, 40)
	firsts_btn.position = Vector2(540, 584)
	var hall_btn = Button.new()
	hall_btn.text = "Hall of Fame"
	hall_btn.custom_minimum_size = Vector2(150, 40)
	hall_btn.position = Vector2(380, 584)
	hall_btn.pressed.connect(func(): details.text = LegendManager.hall_text())
	panel.add_child(hall_btn)
	firsts_btn.pressed.connect(_show_firsts)
	panel.add_child(firsts_btn)
	# the endgame: the Ascension Trial, or answering a title challenge
	var end_btn = Button.new()
	end_btn.custom_minimum_size = Vector2(200, 40)
	end_btn.position = Vector2(700, 584)
	if AscensionManager.is_champion(player):
		var why = AscensionManager.why_not_answer(player)
		end_btn.text = "Answer the challenge" if why == "" else "You are Champion"
		end_btn.disabled = why != ""
		end_btn.tooltip_text = why if why != "" else "Fight %s for the title." % AdventurerManager.get_npc(player, int(AscensionManager.challenge(player).npc_id)).get("name", "")
		end_btn.pressed.connect(_answer)
	elif AscensionManager.why_not_trial(player) != "" and Underworld.shadow_index(player) >= 0:   # the back way in
		var why = AscensionManager.why_not_bribe(player)
		end_btn.text = "Buy a seat (%s)" % Currency.format_short(AscensionManager.bribe_cost(player))
		end_btn.disabled = why != ""
		end_btn.tooltip_text = why if why != "" else "Bribe your way into the Ascension Trial."
		end_btn.pressed.connect(_bribed_trial)
	else:
		var why = AscensionManager.why_not_trial(player)
		end_btn.text = "Ascension Trial"
		end_btn.disabled = why != ""
		end_btn.tooltip_text = why if why != "" else "Duel the Vanguard, then the Ascension Guardian."
		end_btn.pressed.connect(_trial)
	panel.add_child(end_btn)
	_fill()

func _confirm(title_text: String, body: String, ok_text: String, on_ok: Callable) -> void:
	var d = ConfirmationDialog.new()
	d.title = title_text
	d.dialog_text = body
	d.dialog_autowrap = true
	d.min_size = Vector2i(520, 0)
	d.ok_button_text = ok_text
	d.confirmed.connect(on_ok)
	add_child(d)
	d.popup_centered()

func _trial() -> void:
	var lines: Array = []
	var i := 1
	for n in AscensionManager.vanguard(player):
		lines.append("%d. %s - %s" % [i, n.name, AdventurerManager.title_line(n)])
		i += 1
	var site = AscensionManager.guardian_site(player)
	lines.append("%d. The Ascension Guardian of %s, floor %d" % [i, LocationManager.get_display_name(String(site.location)), int(site.floor)])
	_confirm("The Ascension Trial", String(AscensionManager.cfg().get("text", {}).get("trial_open", "")) + "\n\n" + "\n".join(lines)
		+ "\n\nYou fight alone. Between fights you recover half of what you lost. If you fall, you yield: no injury or fee, but you must wait to try again.",
		"Begin the Trial", func():
			var err = AscensionManager.start_trial(player)
			if err == "":
				queue_free())

func _bribed_trial() -> void:
	var lines: Array = []
	var i := 1
	for n in AscensionManager.vanguard(player):
		lines.append("%d. %s - %s" % [i, n.name, AdventurerManager.title_line(n)])
		i += 1
	var site = AscensionManager.guardian_site(player)
	lines.append("%d. The Ascension Guardian of %s, floor %d" % [i, LocationManager.get_display_name(String(site.location)), int(site.floor)])
	var bc: Dictionary = AscensionManager._bc()
	_confirm("A bought seat", String(AscensionManager.cfg().get("text", {}).get("bribe_open", "")) + "\n\n" + "\n".join(lines)
		+ "\n\nIt costs %s. You fight alone, and the crowd is against you: between fights you recover only %d%% of what you lost. Lose and the money is gone, your notoriety rises, and the watch may come for you. Win and you are Champion: the Guild pays nothing, and challengers come twice as often." % [Currency.format_copper(AscensionManager.bribe_cost(player)), int(round(float(bc.get("rest_restore", 0.25)) * 100))],
		"Pay and fight", func():
			var err = AscensionManager.start_bribed_trial(player)
			if err == "":
				queue_free())

func _answer() -> void:
	var npc = AdventurerManager.get_npc(player, int(AscensionManager.challenge(player).npc_id))
	_confirm("Title challenge", "%s challenges you for the title of Champion.\n%s\n\nA solo duel. Win and you keep the title; lose and it is theirs." % [npc.get("name", ""), AdventurerManager.title_line(npc)],
		"Fight", func():
			var err = AscensionManager.answer_challenge(player)
			if err == "":
				queue_free())

## The World Firsts: every key floor, who claimed it, or still open.
func _show_firsts() -> void:
	var t = "[b][font_size=20]World Firsts[/font_size][/b]\n[color=gray]The first to clear these floors claims them: renown, news, and a Guild purse for you.[/color]\n\n"
	var last_loc = ""
	for f in AscensionManager.firsts_list(player):
		if f.location != last_loc:
			t += "[b]%s[/b]\n" % LocationManager.get_display_name(f.location)
			last_loc = f.location
		var rec := LegendManager.record("first:%s:%d" % [f.location, int(f.floor)])
		var rec_t: String = "" if rec.is_empty() else "  [color=#8a7f99]record: %s, day %d[/color]" % [rec.name, int(rec.day)]
		if f.by == "":
			t += "  Floor %d: [color=gray]open[/color]%s\n" % [f.floor, rec_t]
		else:
			t += "  Floor %d: [color=%s]%s[/color] [color=gray](%s)[/color]" % [f.floor, "#ffd166" if f.you else "#e6dccb", "you" if f.you else f.by, "Year %d, day %d" % [LedgerManager.year_of(int(f.day)), (int(f.day) - 1) % LedgerManager.days_per_year() + 1]] + (rec_t if f.you else "") + "\n"
	details.text = t

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()

func _fill() -> void:
	list.clear()
	var root = list.create_item()
	var st = LedgerManager.standings(player)
	var top = int(LedgerManager.cfg().get("show_top", 15))
	rows = st.slice(0, top)
	var me = st.filter(func(p): return p.is_player)
	if not me.is_empty() and int(me[0].pos) > top:
		rows.append(me[0])
	var mine: TreeItem = null
	for i in range(rows.size()):
		var p: Dictionary = rows[i]
		var it = list.create_item(root)
		var mv = "▲%d" % p.move if p.move > 0 else ("▼%d" % -p.move if p.move < 0 else "-")
		var crowned = "♛ " if String(LedgerManager.champion(player).get("key", "")) == String(p.key) else ""
		var cells = [str(p.pos), crowned + p.name + (" (you)" if p.is_player else (" (your character)" if p.get("is_pc", false) else "")), String(p.rank), str(p.renown), str(p.deepest), str(p.bosses), mv]
		var col = Color("e6dccb")
		if p.is_player:
			col = Color("ffd166")
			mine = it
		elif not p.npc.is_empty() and (p.npc.get("rival", false) or p.npc.get("nemesis", false)):
			col = Color("ff8c69")
		elif p.get("is_pc", false):
			col = Color("c9b8ff")
		elif p.move > 0:
			col = Color("9fe0a0")
		for c in range(7):
			it.set_text(c, cells[c])
			it.set_custom_color(c, col)
			if c != 1:
				it.set_text_alignment(c, HORIZONTAL_ALIGNMENT_CENTER)
		it.set_metadata(0, i)
	if mine:
		mine.select(0)
		list.scroll_to_item.call_deferred(mine)
		_show(int(mine.get_metadata(0)))

func _show(i: int) -> void:
	if i < 0 or i >= rows.size():
		return
	var p: Dictionary = rows[i]
	var t = "[b][font_size=20]#%d  %s[/font_size][/b]\n" % [p.pos, p.name]
	t += "%s   Level %d\n\n" % [RankManager.display(String(p.rank)), int(p.level)]
	t += "[b]Renown:[/b] [color=#ffd166]%d[/color]\n" % int(p.renown)
	t += "Guild points: %d\nDeepest floor cleared: %d\nBosses slain: %d\nWorld Firsts: %d\nCrowns: %d\n" % [int(p.points), int(p.deepest), int(p.bosses), int(p.firsts), int(p.get("crowns", 0))]
	if p.get("is_pc", false):
		var e: Dictionary = WorldShare.others(player).get(p.name, {})
		t += "\n[color=#c9b8ff]Another adventurer of this world - one of your other characters.[/color]\n%s %s, last seen on day %d.\n" % [e.get("race", ""), e.get("cls", ""), int(e.get("day", 1))]
	elif not p.is_player:
		var n: Dictionary = p.npc
		t += "\n%s\n" % AdventurerManager.title_line(n)
		t += "[color=gray]%s[/color]\n" % AdventurerManager.status_text(player, n)
		var tg = AdventurerManager.tags(n)
		if not tg.is_empty():
			t += "[color=#ff8c69]%s[/color]\n" % ", ".join(tg)
		var me = LedgerManager.profile_player(player)
		var gap = int(p.renown) - int(me.renown)
		t += "\n" + ("[color=salmon]%d renown ahead of you.[/color]" % gap if gap > 0 else "[color=lime]%d renown behind you.[/color]" % -gap)
	details.text = t
