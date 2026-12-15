# res://tests/smoke/smoke_base.gd
# Shared state and helpers for the smoke test: check(), make_player() and item/bounty helpers.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends Node

var failures: Array[String] = []
var passes := 0
var kills_seen := 0  # GameEvents.enemy_killed count

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS: ", label)
	else:
		failures.append(label)
		print("FAIL: ", label)

func make_player(hp_override: int = -1) -> CharacterData:
	var p = CharacterFactory.create_character("Hero", "Hume", "Paladin", true)
	if hp_override == -2:  # strong hero for victory runs
		p.vitality += 200; p.strength += 400; p.dexterity += 100; p.agility += 200
		p.calculate_secondary_attributes()
		hp_override = -1
	p.current_hp = p.max_hp if hp_override < 0 else hp_override
	p.current_mp = p.max_mp
	p.current_sp = p.max_sp
	return p

func _give(p: CharacterData, id: String, qty: int) -> void:
	p.stash.add_item(ItemManager.get_item(id), qty)

func _make_gear(rarity: String, weapon := true) -> Equipment:
	var id = ItemManager.get_random_weapon() if weapon else ItemManager.get_random_armor()
	var e: Equipment = ItemManager.create_equipment_for_floor(id, 1)
	e.rarity = rarity
	e.item_level = 3
	if weapon and e.damage <= 0: e.damage = 12
	if not weapon and e.armor_value <= 0: e.armor_value = 6
	return e

func _bounty(p: CharacterData, tid: String, type: String, target: Dictionary, count: int) -> Dictionary:
	var b = GuildManager._instantiate(tid, p)
	b.type = type; b.target = target; b.count = count; b.progress = 0; b.deadline = 3
	GuildManager.state(p).active.append(b)
	return b

## UiKit: dialogs run their callbacks and free themselves.
func _uikit_checks() -> void:
	var host := Node.new()
	add_child(host)
	# settings: dialog opens; volumes and toggles are saved and read back
	var sd = SettingsDialog.open(host)
	check(sd != null and sd.visible, "Settings dialog opens")
	var old_sfx: float = Sound.volumes.sfx
	var old_shake = Sound.setting("screen_shake", true)
	Sound.set_volume("sfx", 0.35)
	Sound.set_setting("screen_shake", false)
	var cfg := ConfigFile.new()
	cfg.load(Sound.SETTINGS)
	check(is_equal_approx(float(cfg.get_value("audio", "sfx", 0)), 0.35) and cfg.get_value("game", "screen_shake", true) == false, "settings are saved to settings.cfg")
	Sound.set_volume("sfx", old_sfx)
	Sound.set_setting("screen_shake", old_shake)
	sd.queue_free()
	var closed := [false]
	var d = UiKit.info(host, "Test", "[b]Hello[/b]", 300, 0, func(): closed[0] = true)
	d.confirmed.emit()
	await get_tree().process_frame
	check(closed[0] and not is_instance_valid(d), "UiKit.info runs on_close and frees itself")
	var said := [""]
	var c = UiKit.confirm(host, "Sure?", "Really?", "Yes", func(): said[0] = "yes", "No", func(): said[0] = "no")
	c.canceled.emit()
	await get_tree().process_frame
	check(said[0] == "no" and not is_instance_valid(c), "UiKit.confirm runs on_cancel and frees itself")
	var c2 = UiKit.confirm(host, "Sure?", "Really?", "Yes", func(): said[0] = "yes")
	c2.confirmed.emit()
	await get_tree().process_frame
	check(said[0] == "yes" and not is_instance_valid(c2), "UiKit.confirm runs on_ok and frees itself")
	var label = UiKit.text_panel(host, Rect2(0, 0, 200, 100))
	check(label is RichTextLabel and label.get_parent() is Panel and label.bbcode_enabled, "UiKit.text_panel makes a padded BBCode panel")
	host.queue_free()
