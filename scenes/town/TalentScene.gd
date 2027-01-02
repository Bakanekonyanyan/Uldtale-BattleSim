# res://scenes/town/TalentScene.gd
# Talents screen: the class's three branches, node details with Learn, the
# 6-skill battle loadout, and Respec. Rules live in TalentManager.
extends Control

var player_character: CharacterData
var chrome: ScreenChrome
var branch_index := 0
var selected_key := ""

var branch_buttons: Array[Button] = []
var branch_desc: Label
var node_buttons: Array[Button] = []
var node_keys: Array = []
var details: RichTextLabel
var learn_button: Button
var swap_button: Button
var respec_button: Button
var status_label: Label
var loadout_box: GridContainer
var loadout_label: Label
var arts_box: VBoxContainer   # weapon arts: outside the loadout, listed under it

const MUTED := "#a89cb0"
const ACCENT := "#dfa226"
const GOOD := "#8fd46a"

func _ready():
	if player_character == null:
		player_character = CharacterManager.get_current_character()
	_build_ui()
	_refresh()

func set_player(character: CharacterData) -> void:
	player_character = character
	_attach_tabs()
	if is_node_ready() and chrome:
		_refresh()

# === UI ===

func _build_ui() -> void:
	chrome = ScreenChrome.attach(self, "Talents", _on_back_pressed, "Back")
	_attach_tabs()
	var ui: CanvasLayer = $UI
	for i in 3:
		var b := Button.new()
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 15)
		b.clip_text = true
		ScreenChrome.place(b, Rect2(32 + i * 150, 72, 142, 36))
		b.pressed.connect(func(): _set_branch(i))
		ui.add_child(b)
		branch_buttons.append(b)
	branch_desc = Label.new()
	branch_desc.add_theme_color_override("font_color", Color(MUTED))
	branch_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	ScreenChrome.place(branch_desc, Rect2(32, 112, 440, 40))
	ui.add_child(branch_desc)
	# up to 24 nodes per branch, laid out in rows by _refresh (forks side by side;
	# on v2 trees one row per tier)
	for i in 24:
		var nb := Button.new()
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nb.clip_text = true
		nb.add_theme_font_size_override("font_size", 14)
		nb.pressed.connect(func(): _select(i))
		ui.add_child(nb)
		node_buttons.append(nb)
	
	var panel := Panel.new()
	ScreenChrome.place(panel, Rect2(496, 72, 672, 330))
	ui.add_child(panel)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	ScreenChrome.place(details, Rect2(14, 10, 644, 260))
	panel.add_child(details)
	learn_button = Button.new()
	learn_button.text = "Learn"
	ScreenChrome.place(learn_button, Rect2(14, 276, 160, 42))
	learn_button.pressed.connect(_on_learn)
	panel.add_child(learn_button)
	swap_button = Button.new()
	ScreenChrome.place(swap_button, Rect2(190, 276, 340, 42))
	swap_button.pressed.connect(_on_swap_main)
	swap_button.visible = false
	panel.add_child(swap_button)
	
	var lp := Panel.new()
	ScreenChrome.place(lp, Rect2(496, 412, 672, 212))
	ui.add_child(lp)
	loadout_label = Label.new()
	loadout_label.add_theme_color_override("font_color", Color(ACCENT))
	ScreenChrome.place(loadout_label, Rect2(14, 8, 644, 24))
	lp.add_child(loadout_label)
	# class skills (the 6-slot loadout), then the weapon arts you know, in one scroll
	var lscroll := ScrollContainer.new()
	lscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ScreenChrome.place(lscroll, Rect2(14, 36, 650, 170))
	lp.add_child(lscroll)
	var lcol := VBoxContainer.new()
	lcol.custom_minimum_size = Vector2(630, 0)
	lcol.add_theme_constant_override("separation", 6)
	lscroll.add_child(lcol)
	loadout_box = GridContainer.new()
	loadout_box.columns = 3
	lcol.add_child(loadout_box)
	arts_box = VBoxContainer.new()
	arts_box.add_theme_constant_override("separation", 2)
	lcol.add_child(arts_box)
	
	respec_button = Button.new()
	ScreenChrome.place(respec_button, Rect2(32, 640, 260, 48))
	respec_button.pressed.connect(_on_respec)
	ui.add_child(respec_button)
	var thr := Button.new()
	thr.text = "Attribute passives"
	ScreenChrome.place(thr, Rect2(304, 640, 200, 48))   # beside Respec, clear of Back to Town
	thr.pressed.connect(_on_thresholds)
	ui.add_child(thr)
	status_label = Label.new()
	ScreenChrome.place(status_label, Rect2(520, 648, 420, 32))
	ui.add_child(status_label)

# === REFRESH ===

func _branches() -> Array:
	return TalentManager.branches_for(player_character.character_class)

func _set_branch(i: int) -> void:
	branch_index = i
	selected_key = ""
	_refresh()

func _select(i: int) -> void:
	if i < node_keys.size():
		selected_key = node_keys[i]
		_refresh()

func _refresh() -> void:
	if player_character == null or chrome == null:
		return
	var t: TalentManager = player_character.talents
	chrome.set_info("Talent points: %d   (Level %d)" % [t.available_points(), player_character.level])
	CharacterTabs.refresh(char_tabs, player_character)   # the (n) beside Talents counts down
	var branches = _branches()
	for i in branch_buttons.size():
		var b = branch_buttons[i]
		b.visible = i < branches.size()
		if i < branches.size():
			b.text = "%s (%d)%s" % [branches[i].name, t.spent_in_branch(branches[i].id), _tree_tag(t, branches[i].id)]
			b.set_pressed_no_signal(i == branch_index)
			var shut: bool = t.is_v2() and t.main_branch != "" and t.secondary_branch != "" and not branches[i].id in [t.main_branch, t.secondary_branch]
			b.modulate = Color(0.6, 0.56, 0.6) if shut else Color.WHITE
			b.tooltip_text = "Locked: not your main or secondary tree." if shut else ""
	if branches.is_empty():
		details.text = "[i]No talents for this class yet.[/i]"
		return
	var br = branches[clamp(branch_index, 0, branches.size() - 1)]
	branch_desc.text = br.get("description", "")
	if br.has("start_skill"):
		branch_desc.text += "  Starts with %s." % br.start_skill
	var nodes = TalentManager.nodes_for(player_character.character_class, br.id)
	# rows: each plain node on its own row, each fork's options side by side
	var rows: Array = []
	var fork_rows := {}
	var v2 := t.is_v2()
	if v2:   # one row per tier
		for n in nodes:
			if not fork_rows.has(int(n.tier)):
				fork_rows[int(n.tier)] = []
				rows.append(fork_rows[int(n.tier)])
			fork_rows[int(n.tier)].append(n)
		nodes = []
	for n in nodes:
		if n.has("choice"):
			if not fork_rows.has(n.choice):
				fork_rows[n.choice] = []
				rows.append(fork_rows[n.choice])
			fork_rows[n.choice].append(n)
		else:
			rows.append([n])
	nodes = []
	var rects: Array = []
	var row_h = min(80, int(480 / max(1, rows.size())))
	for ri in range(rows.size()):
		var row: Array = rows[ri]
		var w = int((440 - 6 * (row.size() - 1)) / row.size())
		for ci in range(row.size()):
			nodes.append(row[ci])
			rects.append(Rect2(32 + ci * (w + 6), 156 + ri * row_h, w, row_h - 6))
	node_keys = nodes.map(func(n): return n.key)
	if selected_key == "" and not nodes.is_empty():
		selected_key = nodes[0].key
	for i in node_buttons.size():
		var nb = node_buttons[i]
		nb.visible = i < nodes.size()
		if i >= nodes.size():
			continue
		var n = nodes[i]
		ScreenChrome.place(nb, rects[i])
		var r = t.rank(n.key)
		var kind = _kind(n)
		var locked = t.locked_by(n.key) != ""
		var rank_txt := "locked" if locked else "%d / %d" % [r, int(n.max_rank)]
		if not locked and t.overload_rank(n.key) > 0:
			rank_txt += " +%d" % t.overload_rank(n.key)
		if not locked and t.gear_rank(n.key) > 0:
			rank_txt += " (gear +%d)" % t.gear_rank(n.key)
		if v2:
			nb.text = " %s\n %s" % [n.name, rank_txt if r > 0 or locked else kind.split(" (")[0]]
			nb.tooltip_text = "Tier %d  %s" % [n.tier, kind]
		else:
			nb.text = "  T%d  %s\n  %s   %s" % [n.tier, n.name, kind, rank_txt]
		var color = Color(ACCENT) if r > 0 else (Color("e6dccb") if t.can_learn(n.key) else Color(MUTED))
		if locked:
			color = Color(0.45, 0.4, 0.42)
		nb.add_theme_color_override("font_color", color)
		nb.add_theme_color_override("font_hover_color", color)
		nb.set_pressed_no_signal(false)
		nb.toggle_mode = true
		nb.set_pressed_no_signal(n.key == selected_key)
	_update_details()
	_update_loadout()
	if t.migrated_v2:
		status_label.text = "The talent trees were rebuilt: your points are refunded. Pick a main tree."
	respec_button.text = "Respec (%s)" % Currency.format_copper(t.respec_cost())
	respec_button.disabled = t.spent_points() == 0

## " - Main" / " - Secondary" / " - Locked" on v2 trees.
static func _tree_tag(t: TalentManager, branch: String) -> String:
	if not t.is_v2() or t.main_branch == "":
		return ""
	if branch == t.main_branch:
		return " ★"
	if branch == t.secondary_branch:
		return " · 2nd"
	if t.secondary_branch == "":
		return ""
	return ""   # locked: the tab is greyed out instead (no room for the word)

static func _kind(n: Dictionary) -> String:
	if n.has("requires") or bool(n.get("fork", false)) or String(n.get("choice", "")) in ["mut2", "mut5"]:
		return "Mutation (choose 1)"
	if String(n.get("choice", "")) == "cap7":
		return "Capstone (choose 1)"
	if n.has("choice"):
		return "Passive (choose 1)"
	if n.has("skill"):
		return "Ultimate" if int(n.tier) in [5, 8] else "Skill"   # v1 trees end at tier 5, v2 at 8
	return "Passive"

func _update_details() -> void:
	var t: TalentManager = player_character.talents
	var n = t.node(selected_key)
	if n.is_empty():
		details.text = ""
		learn_button.disabled = true
		return
	var r = t.rank(selected_key)
	var txt = "[b][font_size=20]%s[/font_size][/b]   [color=%s]Tier %d  -  rank %d / %d[/color]\n" % [n.name, MUTED, n.tier, r, int(n.max_rank)]
	txt += "[i]%s[/i]\n\n" % n.get("description", "")
	if n.has("choice"):
		var mates = TalentManager.nodes_for(player_character.character_class, n.branch).filter(func(o): return o.get("choice", "") == n.choice and o.key != n.key).map(func(o): return o.name)
		txt += "[color=%s]A fork: choose this or %s. The other locks until you respec.[/color]\n" % [GOOD, " / ".join(mates)]
	if n.has("skill"):
		var s = SkillManager.get_skill(n.skill)
		if s:
			txt += "[color=%s]Unlocks skill[/color] [b]%s[/b]  (%s)\n" % [ACCENT, s.name, s.category.capitalize() if s.category != "" else "Skill"]
			var bits: Array = []
			if s.power > 0: bits.append("power %d" % s.power)
			bits.append(s.cost_text(player_character))
			if s.cooldown > 0: bits.append("%d turn cooldown" % s.cooldown)
			if s.duration > 0: bits.append("%d turns" % s.duration)
			txt += "[color=%s]%s[/color]\n" % [MUTED, "  -  ".join(bits)]
			if s.weapon_bonus_text() != "":
				txt += "[color=%s]Weapon bonus: %s[/color]\n" % [MUTED, s.weapon_bonus_text()]
	else:
		var now = TalentManager.describe_effects(n, r) if r > 0 else []
		var nxt = TalentManager.describe_effects(n, r + 1) if r < int(n.max_rank) else []
		if not now.is_empty():
			txt += "[b]Now:[/b] %s\n" % "; ".join(now)
		if not nxt.is_empty():
			txt += "[b]Next rank:[/b] [color=%s]%s[/color]\n" % [GOOD, "; ".join(nxt)]
	if t.is_v2() and TalentManager.overloadable(n) and r > 0:
		var ol := t.overload_rank(selected_key)
		var per: Array = TalentManager.describe_effects({"effects": n.get("overload", [])}, 1) if n.has("overload") else (["+5% power"] if n.has("skill") else ["35% of a rank"])
		txt += "[color=%s]Overload (main tree, level %d+, tree full): %s per rank, each worth 85%% of the last.[/color]\n" % [MUTED, int(TalentManager.v2cfg().get("overload_level", 40)), "; ".join(per)]
		if ol > 0:
			txt += "[color=%s]Overloaded +%d (worth %.1f ranks).[/color]\n" % [ACCENT, ol, TalentManager.decay_sum(ol)]
		if t.gear_rank(selected_key) > 0:
			txt += "[color=#ffd479]Gear: +%d rank%s (full value, not overload).[/color]\n" % [t.gear_rank(selected_key), "s" if t.gear_rank(selected_key) > 1 else ""]
	var why = t.why_not(selected_key)
	learn_button.disabled = why != ""
	learn_button.text = "Learn" if r == 0 else ("Overload" if r >= int(n.max_rank) else "Rank up")
	if t.is_v2() and t.main_branch == "" and why == "":
		txt += "\n[color=%s]Your first point makes %s your main tree. The secondary opens at level %d.[/color]" % [GOOD, _branch_name(n.branch), int(TalentManager.v2cfg().get("secondary_level", 20))]
	if why != "" and (r < int(n.max_rank) or t.is_v2()):
		txt += "\n[color=%s]%s[/color]" % [MUTED, why]
	swap_button.visible = t.is_v2() and t.main_branch != "" and n.branch != t.main_branch
	swap_button.text = "Make %s main (%s)" % [_branch_name(n.branch), Currency.format_copper(t.swap_main_cost())]
	details.text = txt

func _branch_name(id: String) -> String:
	for b in _branches():
		if b.id == id:
			return String(b.name)
	return id

func _on_swap_main() -> void:
	var t: TalentManager = player_character.talents
	var n = t.node(selected_key)
	if n.is_empty():
		return
	if t.swap_main(String(n.branch)):
		status_label.text = "%s is your main tree now; every point is refunded." % _branch_name(n.branch)
	else:
		status_label.text = "Changing your main tree costs %s - not enough money." % Currency.format_copper(t.swap_main_cost())
	selected_key = ""
	_refresh()

func _update_loadout() -> void:
	for c in loadout_box.get_children():
		c.queue_free()
	var equipped = player_character.get_loadout_skills()
	loadout_label.text = "BATTLE LOADOUT  %d / %d   (class skills you take into battle)" % [equipped.size(), TalentManager.loadout_size()]
	for sn in player_character.get_class_skills():
		var cb := CheckBox.new()
		cb.text = sn
		cb.button_pressed = sn in equipped
		cb.clip_text = true
		cb.custom_minimum_size = Vector2(210, 26)
		var skill = player_character.get_skill_instance(sn)
		if skill and skill.category == "ULTIMATE":
			cb.add_theme_color_override("font_color", Color(ACCENT))
		cb.toggled.connect(func(on): _toggle_skill(sn, on))
		loadout_box.add_child(cb)
	_update_arts()

## Weapon arts: always at hand in battle (their own tab), so no checkbox.
## Each shows its family and whether what you hold lets you use it.
func _update_arts() -> void:
	for c in arts_box.get_children():
		c.queue_free()
	var arts: Array = player_character.get_art_skills()
	var head := HudStyle.label_in(HudStyle.font("caps"), "WEAPON ARTS  %d   (always at hand; no loadout slot)" % arts.size(), 15, HudStyle.GOLD)
	arts_box.add_child(head)
	if arts.is_empty():
		arts_box.add_child(HudStyle.label_in(HudStyle.F_TYPE, "None yet. Fight with a weapon family to learn its arts.", 14, HudStyle.MUTED))
		return
	var held: Array = WeaponArts.held_families(player_character)
	for sn in arts:
		var fam := WeaponArts.art_family(String(sn))
		var fam_name := String(WeaponArts.cfg().get("families", {}).get(fam, {}).get("name", fam.capitalize()))
		var ready := fam in held
		var row := HudStyle.label_in(HudStyle.F_TYPE, "%s  -  %s%s" % [sn, fam_name, "" if ready else "   (needs %s %s in hand)" % ["an" if fam_name.to_lower().left(1) in ["a", "e", "i", "o", "u"] else "a", fam_name.to_lower()]], 14, HudStyle.TEXT if ready else HudStyle.MUTED)
		arts_box.add_child(row)

func _toggle_skill(skill_name: String, on: bool) -> void:
	var eq: Array = player_character.get_loadout_skills().duplicate()
	if on and not skill_name in eq:
		if eq.size() >= TalentManager.loadout_size():
			status_label.text = "The loadout is full (%d). Untick a skill first." % TalentManager.loadout_size()
			_update_loadout()
			return
		eq.append(skill_name)
	elif not on:
		eq.erase(skill_name)
	player_character.set_equipped_skills(eq)
	status_label.text = ""
	_update_loadout()

# === ACTIONS ===

func _on_learn() -> void:
	var t: TalentManager = player_character.talents
	var n = t.node(selected_key)
	if t.learn(selected_key):
		status_label.text = "Learned %s (rank %d)." % [n.name, t.rank(selected_key)]
		if n.has("skill") and not n.skill in player_character.get_battle_skills():
			status_label.text += " Equip %s in the loadout to use it." % n.skill
	_refresh()

func _on_respec() -> void:
	var t: TalentManager = player_character.talents
	if t.respec():
		status_label.text = "All talent points refunded."
	else:
		status_label.text = "Respec costs %s - not enough money." % Currency.format_copper(t.respec_cost())
	selected_key = ""
	_refresh()

## Attribute thresholds (data/thresholds.json): what's on, and how far to the next.
func _on_thresholds() -> void:
	var t: TalentManager = player_character.talents
	t.refresh_thresholds()
	var txt := "[color=%s]Raw attribute = base + gear (buffs don't count). Passives switch on at the threshold and stay on while you're above it.[/color]\n\n" % MUTED
	var cur := ""
	for p in TalentManager.threshold_passives():
		if String(p.attribute) != cur:
			cur = String(p.attribute)
			txt += "[b]%s[/b]  [color=%s](%d)[/color]\n" % [cur.capitalize(), ACCENT, t.raw_attribute(cur)]
		var on = String(p.id) in t.thresholds_on
		txt += "  [color=%s]%s %d  %s[/color] - %s\n" % [GOOD if on else MUTED, "●" if on else "○", int(p.at), p.name,
			"; ".join(TalentManager.describe_effects(p, 1))]
	UiKit.info(self, "Attribute passives", txt, 760, 520)

func _on_back_pressed() -> void:
	SaveManager.save_game(player_character)
	SceneManager.leave_screen(player_character)

## Status / Equipment / Inventory / Talents tabs in the header.
var char_tabs: HBoxContainer
func _attach_tabs() -> void:
	if chrome != null and char_tabs == null and player_character != null:
		char_tabs = CharacterTabs.attach(chrome, "talents", player_character)
