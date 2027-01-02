# res://scripts/autoload/EncounterManager.gd
# Expedition encounters (data/encounters.json).
#
# SceneManager asks roll() before each wave; a hit is handed to the battle
# (BattleOrchestrator.set_encounter), which calls begin() before the first
# turn. Encounter people are real Guild adventurers (AdventurerManager):
#   helper       - a friend fights beside you (from the start or mid-battle)
#   wounded      - give a potion (rapport up) or refuse (down)
#   rival_theft  - they take part of your banked loot; confront (fight them
#                  right after the wave) or let it go
#   clan_battle  - your clan's rivals (or challengers) bar the way after a
#                  wave: fight or withdraw (Clans.gd). Clan battles happen out
#                  here only - Guild rules and town law forbid them in town.
#   bounty_hunter - while you're Wanted (Outlaw.gd), adventurers come to
#                  collect the bounty on you: fight or surrender
#   outlaw       - an adventurer the Guild has a warrant for (Outlaw.gd):
#                  bring them in (fight), take their bribe, or let them go
#   shadow_job   - your shadow job (Underworld.gd): a rival crew comes to
#                  see if you're worth the next shadow rank: fight or back off
#   saboteur     - an enemy of yours joins the wave mid-battle, or attacks
#                  when you think the wave is won
# finish() applies the consequences when the battle ends.
extends Node

var cfg: Dictionary = {}
var _count: int = 0          # encounters this expedition
var _floor: int = 0          # the floor being rolled for

func _ready():
	var d = DataRegistry.get_data("encounters")
	cfg = d if d is Dictionary else {}
	GameEvents.expedition_started.connect(func(_l, _f): _count = 0)

func _t(type: String) -> Dictionary:
	return cfg.get("types", {}).get(type, {})

func _fmt(text: String, npc: Dictionary, location := "") -> String:
	return text.format({"name": npc.get("name", "Someone"), "location": LocationManager.get_display_name(location) if location != "" else "the wilds"})

func _rangei(v) -> int:
	return RandomManager.randi_range(int(v[0]), int(v[1])) if v is Array and v.size() == 2 else int(v)

func _pick_mode(modes: Dictionary) -> String:
	var total := 0.0
	for k in modes:
		total += float(modes[k])
	var r = RandomManager.randf() * total
	for k in modes:
		r -= float(modes[k])
		if r <= 0.0:
			return k
	return modes.keys()[0] if not modes.is_empty() else "start"

# ------------------------------------------------------------------ rolling

## Who could appear for an encounter type (active, not in your party).
func candidates(player: CharacterData, type: String) -> Array:
	var c = _t(type)
	var out: Array = []
	if type == "clan_battle":
		return Clans.battle_candidates(player)
	if type == "bounty_hunter":
		return Outlaw.hunters(player)
	if type == "outlaw":
		return Outlaw.outlaw_candidates(player)
	if type == "shadow_job":
		return Underworld.job_crew(player, _floor if _floor > 0 else int(DungeonStateManager.current_floor))
	for n in AdventurerManager.active(player):
		if String(n.status) == "party" or PartyManager.is_member(player, int(n.id)):
			continue
		var r = int(n.rapport)
		var rival = "Rival" in AdventurerManager.tags(n)
		match type:
			"helper":
				if r >= int(c.get("min_rapport", 20)) or MemoryManager.owes_you(n):
					out.append(n)
					if MemoryManager.owes_you(n):
						out.append(n)   # a debt makes them twice as likely to turn up
			"wounded":
				out.append(n)
			"rival_theft":
				if rival or r <= int(c.get("max_rapport", 10)) and (AdventurerManager.trait_mult(n, "compete") > 1.0):
					out.append(n)
			"nemesis":
				if n.get("nemesis", false) or int(n.get("rivalry", 0)) >= int(c.get("min_rivalry", 5)):
					out.append(n)
			"saboteur":
				if n.get("nemesis", false) or int(n.get("rivalry", 0)) >= int(_t("nemesis").get("min_rivalry", 5)):
					continue   # nemeses come as nemeses
				var schemer = n.traits.any(func(t): return t in c.get("traits_any", []))
				if (schemer and (r <= int(c.get("max_rapport", -10)) or (c.get("rival_counts", true) and rival))) or not MemoryManager.grudge(n).is_empty():
					out.append(n)
	return out

## Roll an encounter for the wave about to start. {} = nothing happens.
## force_type is for tests and debugging.
func roll(battle_data: Dictionary, force_type := "") -> Dictionary:
	var player: CharacterData = battle_data.get("player_character")
	if player == null:
		return {}
	var st: Dictionary = cfg.get("settings", {})
	var wave = int(battle_data.get("current_wave", 1))
	_floor = int(battle_data.get("current_floor", DungeonStateManager.current_floor))
	# a clan battle that's been set comes at the first chance
	if force_type == "" and not Clans.challenge_pending(player).is_empty() and not Clans.battle_candidates(player).is_empty() \
			and not wave in st.get("skip_waves", [1]) and not battle_data.get("is_boss_fight", false):
		force_type = "clan_battle"
	# so does your shadow job, once you're deep enough
	if force_type == "" and not Underworld.shadow_job(player).is_empty() and not wave in st.get("skip_waves", [1]) \
			and not battle_data.get("is_boss_fight", false) and not Underworld.job_crew(player, _floor).is_empty():
		force_type = "shadow_job"
	if force_type == "":
		if _count >= int(st.get("max_per_expedition", 2)):
			return {}
		if wave in st.get("skip_waves", [1]) or (battle_data.get("is_boss_fight", false) and not st.get("allow_boss_waves", false)):
			return {}
		if RandomManager.randf() >= float(st.get("chance_per_wave", 0.22)):
			return {}
	var weights := {}
	for type in cfg.get("types", {}):
		if force_type != "" and type != force_type:
			continue
		if type == "rival_theft" and _t(type).get("needs_banked_loot", true) and int(MomentumSystem.momentum_loot_accumulated.get("currency", 0)) <= 0:
			continue
		if type == "wounded" and battle_data.get("is_boss_fight", false):
			continue
		if not candidates(player, type).is_empty():
			weights[type] = maxf(float(_t(type).get("weight", 1)), 1.0 if force_type != "" else 0.0)
	if weights.is_empty():
		return {}
	var type = _pick_mode(weights)
	var pool = candidates(player, type)
	# the people you meet are the ones out there: an adventurer on a job in
	# this dungeon is `on_job_weight` times as likely to turn up
	var here := String(DungeonStateManager.current_location)
	for n in pool.duplicate():
		if String(n.get("status", "")) == "job" and String(n.get("job", {}).get("location", "")) == here:
			for i in range(int(st.get("on_job_weight", 3)) - 1):
				pool.append(n)
	var npc: Dictionary = pool[RandomManager.randi() % pool.size()]
	_count += 1
	var enc := {"type": type, "npc_id": int(npc.id), "location": DungeonStateManager.current_location}
	match type:
		"helper", "saboteur", "nemesis":
			enc.mode = _pick_mode(_t(type).get("modes", {"start": 1.0}))
			enc.round = _rangei(_t(type).get("mid_round", [2, 3]))
		"clan_battle", "bounty_hunter", "shadow_job":
			var rest = pool.filter(func(n): return n != npc)
			var others: Array = []
			for n in rest:
				if not int(n.id) in others and others.size() < _rangei(_t(type).get("group", [2, 3])) - 1:
					others.append(int(n.id))
			enc.others = others
			if type == "clan_battle":
				enc.clan = int(Clans.clan_of(player, npc).get("id", -1))
	return enc

# ------------------------------------------------------------------ in battle

## Build the NPC as a combatant. Saboteurs are enemies (scaled down a little).
func build_combatant(player: CharacterData, npc: Dictionary, as_enemy: bool) -> CharacterData:
	var spec = npc.duplicate()
	spec.level = max(int(npc.level), player.level - 1) if not as_enemy else max(1, max(int(npc.level), player.level))
	var c = AutoBattler.build_hero(spec)
	c.set_meta("npc_id", int(npc.id))
	if as_enemy:
		var s = _t("saboteur")
		c.is_player = false
		c.set_meta("hero_side", true)   # fights on your side: the combat rhythm applies
		c.hp_multiplier = float(s.get("hp_mult", 1.0))
		c.damage_multiplier = float(s.get("damage_mult", 0.75))
		c.set_meta("ai_role", {"Cleric": "healer", "Druid": "healer", "Kannagi": "healer", "Elementalist": "caster", "Necromancer": "controller", "Beastmaster": "controller", "Paladin": "tank"}.get(String(npc.cls), "skirmisher"))
		c.calculate_secondary_attributes()
		c.current_hp = c.max_hp
		c.current_mp = c.max_mp
		c.current_sp = c.max_sp
	else:
		c.set_meta("auto", true)   # helpers fight on their own
	return c

## Run the encounter's opening. Returns what the battle should do:
## {log: [lines], allies_now: [], pending: [{side, chars, trigger, round, text}]}
## `parent` hosts the choice dialog.
func begin(enc: Dictionary, player: CharacterData, parent: Node) -> Dictionary:
	var out := {"log": [], "allies_now": [], "pending": []}
	var npc = AdventurerManager.get_npc(player, int(enc.get("npc_id", -1)))
	if npc.is_empty():
		return out
	var c = _t(String(enc.type))
	var loc = String(enc.get("location", ""))
	match String(enc.type):
		"helper":
			var ally = build_combatant(player, npc, false)
			if String(enc.get("mode", "start")) == "start":
				await choice(parent, "A friendly face", _fmt(String(c.get("text_start", "")), npc), [["ok", "Welcome aboard"]])
				out.allies_now.append(ally)
			else:
				out.pending.append({"side": "ally", "chars": [ally], "trigger": "round", "round": int(enc.get("round", 2)), "text": _fmt(String(c.get("text_mid", "")), npc)})
		"wounded":
			var item_id = String(c.get("item", "health_potion"))
			var has = player.inventory.get_quantity(item_id) > 0
			var opts = [["give", "Give a %s" % ItemManager.get_item(item_id).display_name]] if has else []
			opts.append(["refuse", "Sorry, I can't" if has else "I have nothing to give"])
			var pick = await choice(parent, "A wounded adventurer", _fmt(String(c.get("text", "")), npc), opts)
			var day = WorldClock.day(player)
			if pick == "give":
				player.inventory.remove_item(item_id, 1)
				AdventurerManager._set_rapport(player, npc, int(c.get("give_rapport", 10)))
				AdventurerManager._history(npc, day, "%s shared a potion when they were bleeding out." % player.name)
				out.log.append("%s thanks you warmly (+%d rapport)." % [npc.name, int(c.get("give_rapport", 10))])
				MemoryManager.add(npc, "saved_me", "you", day)
				out.log.append_array(BondManager.react(player, "help_wounded"))
			else:
				var d = int(c.get("refuse_rapport", -4)) if has else 0
				AdventurerManager._set_rapport(player, npc, d)
				out.log.append("You leave %s behind.%s" % [npc.name, " (%d rapport)" % d if d != 0 else ""])
				if has:
					out.log.append_array(BondManager.react(player, "refuse_wounded"))
					MemoryManager.add(npc, "abandoned_me", "you", day, null, "", player)
		"rival_theft":
			var banked: Dictionary = MomentumSystem.momentum_loot_accumulated
			var frac = RandomManager.randf_range(float(c.get("steal_fraction", [0.3, 0.5])[0]), float(c.get("steal_fraction", [0.3, 0.5])[1]))
			var stolen = int(int(banked.get("currency", 0)) * frac)
			MemoryManager.add(player, "robbed_me", MemoryManager.key_npc(npc))
			banked.currency = int(banked.get("currency", 0)) - stolen
			var pick = await choice(parent, "Thief!", _fmt(String(c.get("text", "")), npc) + "\n\n(%s of your banked loot is gone.)" % Currency.format_copper(stolen),
				[["confront", "Confront them (fight after this wave)"], ["let_go", "Let it go"]])
			npc.rivalry = int(npc.get("rivalry", 0)) + 1
			if pick == "confront":
				var rival = build_combatant(player, npc, true)
				rival.set_meta("encounter", "rival_theft")
				rival.set_meta("stolen", stolen)
				out.pending.append({"side": "enemy", "chars": [rival], "trigger": "victory", "text": "%s stands their ground, purse in hand. Fight!" % npc.name})
				out.log.append_array(BondManager.react(player, "confront_thief"))
			else:
				AdventurerManager._set_rapport(player, npc, int(c.get("let_go_rapport", -3)))
				WorldClock.add_news(player, _fmt(String(c.get("news", "")), npc, loc), "rival")
				out.log.append("%s saunters off with %s." % [npc.name, Currency.format_copper(stolen)])
				out.log.append_array(BondManager.react(player, "let_thief_go"))
		"nemesis":
			var foe = build_nemesis(player, npc)
			var grudges: Dictionary = c.get("grudges", {})
			var line = String(grudges.get("default", ""))
			for t in npc.get("traits", []):
				if grudges.has(t):
					line = String(grudges[t])
					break
			out.log.append("[color=#ff6b6b][b]Nemesis![/b] %s[/color]" % _fmt(line, npc))
			if foe.get_meta("studied_you", false):
				out.log.append("[color=#ff9f6b]%s has studied how you fight - their armor is made to resist you.[/color]" % npc.name)
			if String(enc.get("mode", "after")) == "after":
				out.pending.append({"side": "enemy", "chars": [foe], "trigger": "victory", "text": _fmt(String(c.get("text_after", "")), npc)})
			else:
				out.pending.append({"side": "enemy", "chars": [foe], "trigger": "round", "round": int(enc.get("round", 2)), "text": _fmt(String(c.get("text_mid", "")), npc)})
		"clan_battle":
			var foe_clan = Clans.get_clan(player, int(enc.get("clan", -1)))
			var group: Array = [npc]
			for id in enc.get("others", []):
				var o = AdventurerManager.get_npc(player, int(id))
				if not o.is_empty():
					group.append(o)
			var names = ", ".join(group.map(func(g): return g.name))
			var text = String(c.get("text", "")).format({"clan": foe_clan.get("name", "A rival clan"), "names": names, "name": npc.name})
			var pick = await choice(parent, "Clan battle!", text, [["fight", "Fight"], ["withdraw", "Withdraw"]])
			if pick != "fight":
				enc.resolved = true
				out.log.append(Clans.on_field_battle(player, int(enc.get("clan", -1)), "withdraw", []))
				return out
			var foes: Array = []
			for g in group:
				var f = build_combatant(player, g, true)
				f.set_meta("encounter", "clan_battle")
				foes.append(f)
			out.pending.append({"side": "enemy", "chars": foes, "trigger": "victory", "text": String(c.get("text_fight", "")).format({"clan": foe_clan.get("name", "")})})
			# a clan-mate out in the field may come to your side
			var mates = Clans.members(player, Clans.player_clan(player)).filter(func(m): return String(m.status) in ["idle", "job"] and not PartyManager.is_member(player, int(m.id)))
			if not mates.is_empty() and RandomManager.randf() < float(Clans._bc().get("ally_chance", 0.5)):
				var mate: Dictionary = mates[RandomManager.randi() % mates.size()]
				out.allies_now.append(build_combatant(player, mate, false))
				out.log.append(_fmt(String(c.get("text_ally", "")), mate))
		"bounty_hunter":
			var group: Array = [npc]
			for id in enc.get("others", []):
				var o = AdventurerManager.get_npc(player, int(id))
				if not o.is_empty():
					group.append(o)
			var text = String(c.get("text", "")).format({"names": ", ".join(group.map(func(g): return g.name)), "name": npc.name})
			var pick = await choice(parent, "Bounty hunters!", text, [["fight", "Fight"], ["surrender", "Surrender"]])
			if pick != "fight":
				enc.resolved = true
				out.log.append(Outlaw.on_hunt(player, "surrender", group))
				return out
			var foes: Array = []
			for g in group:
				var f = build_combatant(player, g, true)
				f.set_meta("encounter", "bounty_hunter")
				foes.append(f)
			out.pending.append({"side": "enemy", "chars": foes, "trigger": "victory", "text": _fmt(String(c.get("text_fight", "")), npc)})
		"shadow_job":
			var group: Array = [npc]
			for id in enc.get("others", []):
				var o = AdventurerManager.get_npc(player, int(id))
				if not o.is_empty():
					group.append(o)
			var text = String(c.get("text", "")).format({"names": ", ".join(group.map(func(g): return g.name)), "name": npc.name})
			var pick = await choice(parent, "Your shadow job", text, [["fight", "Fight"], ["back_off", "Back off"]])
			if pick != "fight":
				enc.resolved = true
				out.log.append(String(c.get("text_back_off", "")))
				return out
			var foes: Array = []
			for g in group:
				var f = build_combatant(player, g, true)
				f.set_meta("encounter", "shadow_job")
				foes.append(f)
			out.pending.append({"side": "enemy", "chars": foes, "trigger": "victory", "text": _fmt(String(c.get("text_fight", "")), npc)})
		"outlaw":
			var w = Outlaw.warrant_for(player, npc)
			var friend = int(npc.rapport) >= 40
			var text = String(c.get("text_friend" if friend else "text", "")).format({"name": npc.name, "reward": Currency.format_copper(int(w.get("reward", 0)))})
			var bribe = Outlaw.bribe_amount(player, npc)
			text += "\n\n" + String(c.get("bribe_line", "")).format({"name": npc.name, "bribe": Currency.format_copper(bribe)})
			var pick = await choice(parent, "A wanted adventurer", text, [["fight", "Bring them in"], ["bribe", "Take the bribe"], ["let_go", "Let them go"]])
			if pick != "fight":
				enc.resolved = true
				out.log.append(Outlaw.let_go(player, npc, pick == "bribe"))
				return out
			var foe = build_combatant(player, npc, true)
			foe.set_meta("encounter", "outlaw")
			out.pending.append({"side": "enemy", "chars": [foe], "trigger": "victory", "text": _fmt(String(c.get("text_fight", "")), npc)})
		"saboteur":
			var foe = build_combatant(player, npc, true)
			foe.set_meta("encounter", "saboteur")
			MemoryManager.add(player, "ambushed_me", MemoryManager.key_npc(npc))
			if RandomManager.randf() < float(c.get("warning_chance", 0.4)):
				out.log.append(_fmt(String(c.get("warning", "")), npc))
			if String(enc.get("mode", "mid")) == "after":
				out.pending.append({"side": "enemy", "chars": [foe], "trigger": "victory", "text": _fmt(String(c.get("text_after", "")), npc)})
			else:
				out.pending.append({"side": "enemy", "chars": [foe], "trigger": "round", "round": int(enc.get("round", 2)), "text": _fmt(String(c.get("text_mid", "")), npc)})
	return out

## A nemesis: a stronger enemy version of the adventurer, carrying the
## signature item they drop when beaten.
func build_nemesis(player: CharacterData, npc: Dictionary) -> CharacterData:
	var c = _t("nemesis")
	var spec = npc.duplicate()
	spec.level = max(int(npc.level), player.level) + int(c.get("level_bonus", 2))
	var foe = build_combatant(player, spec, true)
	foe.set_meta("npc_id", int(npc.id))
	foe.set_meta("encounter", "nemesis")
	foe.name = "%s (Nemesis)" % npc.name
	# a nemesis who has lost to you before has studied your fighting style
	if MemoryManager.losses_to_you(npc) >= int(MemoryManager.cfg().get("memory", {}).get("nemesis_learns_after", 2)):
		var t = DamageTypes.attack_type(player)
		if t >= 0:
			foe.set_meta("affinity_bonus", {DamageTypes.Type.keys()[t]: -float(MemoryManager.cfg().get("memory", {}).get("nemesis_resist", 0.3))})
			foe.set_meta("studied_you", true)
	foe.hp_multiplier = float(c.get("hp_mult", 1.4))
	foe.damage_multiplier = float(c.get("damage_mult", 0.9))
	foe.calculate_secondary_attributes()
	foe.current_hp = foe.max_hp
	return foe

## Their signature item: rare or better gear named after them.
func signature_item(npc: Dictionary, floor: int) -> Equipment:
	var id = ItemManager.get_random_weapon_biased(String(npc.get("cls", ""))) if RandomManager.randf() < 0.6 else ItemManager.get_random_armor()
	var g: Equipment = ItemManager.create_equipment_for_floor(id, max(1, floor), int(_t("nemesis").get("signature_min_rarity", 3)))
	if g:
		g.display_name = "%s's %s" % [String(npc.name).get_slice(" ", 0), g.display_name]
		g.flavor_text = "Taken from your nemesis, %s." % npc.name
	return g

## Consequences when the battle ends. `joined` = encounter combatants that
## actually took part.
func finish(enc: Dictionary, player: CharacterData, won: bool, joined: Array) -> Array:
	var lines: Array = []
	var npc = AdventurerManager.get_npc(player, int(enc.get("npc_id", -1)))
	if npc.is_empty():
		return lines
	var c = _t(String(enc.type))
	var loc = String(enc.get("location", ""))
	var day = WorldClock.day(player)
	match String(enc.type):
		"clan_battle":
			if enc.get("resolved", false) or not joined.any(func(j): return String(j.get_meta("encounter", "")) == "clan_battle"):
				return lines
			var group: Array = [npc]
			for id in enc.get("others", []):
				var o = AdventurerManager.get_npc(player, int(id))
				if not o.is_empty():
					group.append(o)
			for g in group:
				MemoryManager.add(g if won else player, "beat_me", "you" if won else MemoryManager.key_npc(g), day)
			lines.append(Clans.on_field_battle(player, int(enc.get("clan", -1)), "won" if won else "lost", group))
		"bounty_hunter":
			if enc.get("resolved", false) or not joined.any(func(j): return String(j.get_meta("encounter", "")) == "bounty_hunter"):
				return lines
			var group: Array = [npc]
			for id in enc.get("others", []):
				var o = AdventurerManager.get_npc(player, int(id))
				if not o.is_empty():
					group.append(o)
			lines.append(Outlaw.on_hunt(player, "won" if won else "lost", group))
		"shadow_job":
			if enc.get("resolved", false) or not joined.any(func(j): return String(j.get_meta("encounter", "")) == "shadow_job"):
				return lines
			var crew: Array = [npc]
			for id in enc.get("others", []):
				var o = AdventurerManager.get_npc(player, int(id))
				if not o.is_empty():
					crew.append(o)
			for g in crew:
				MemoryManager.add(g if won else player, "beat_me", "you" if won else MemoryManager.key_npc(g), day)
			lines.append(Underworld.on_job(player, won))
		"outlaw":
			if enc.get("resolved", false) or not joined.any(func(j): return String(j.get_meta("encounter", "")) == "outlaw"):
				return lines
			if won:
				lines.append(Outlaw.bring_in(player, npc))
			else:
				lines.append("%s gets away." % npc.name)
		"helper":
			if joined.is_empty():
				return lines
			AdventurerManager._set_rapport(player, npc, int(c.get("rapport_after", 3)))
			MemoryManager.add(npc, "fought_beside", "you", day)
			MemoryManager.add(player, "helped_me", MemoryManager.key_npc(npc), day)
			AdventurerManager._history(npc, day, "Fought beside %s in %s." % [player.name, LocationManager.get_display_name(loc)])
			WorldClock.add_news(player, _fmt(String(c.get("news", "")), npc, loc), "adventurer")
			lines.append("%s salutes and heads off (+%d rapport)." % [npc.name, int(c.get("rapport_after", 3))])
		"nemesis":
			if joined.is_empty():
				return lines
			if won:
				var item = signature_item(npc, DungeonStateManager.current_floor)
				if item:
					MomentumSystem.bank_rewards({"currency": 0, "equipment_instances": [item]})
				MemoryManager.add(npc, "beat_me", "you", day)
				npc.rivalry = 0
				npc.nemesis = false
				npc.nemesis_beaten = int(npc.get("nemesis_beaten", 0)) + 1
				npc.status = "injured"
				npc.job = {}
				npc.injured_until = day + _rangei(c.get("injury_days", [5, 9]))
				AdventurerManager._set_rapport(player, npc, int(c.get("win_rapport", 5)))
				AdventurerManager._history(npc, day, "Was defeated by their nemesis %s." % player.name)
				WorldClock.add_news(player, String(c.get("news_beaten", "")).format({"name": npc.name, "location": LocationManager.get_display_name(loc), "item": item.display_name if item else "weapon"}), "rival")
				lines.append("%s yields. Their %s is yours (banked with your loot)." % [npc.name, item.display_name if item else "gear"])
			else:
				npc.rivalry = int(npc.get("rivalry", 0)) + 1
				MemoryManager.add(player, "beat_me", MemoryManager.key_npc(npc), day)
				AdventurerManager._history(npc, day, "Bested their nemesis %s in %s." % [player.name, LocationManager.get_display_name(loc)])
				WorldClock.add_news(player, _fmt(String(c.get("news_lost", "")), npc, loc), "rival")
		"rival_theft", "saboteur":
			if joined.is_empty():
				return lines
			if won:
				MemoryManager.add(npc, "beat_me", "you", day)
				var sab = _t("saboteur")
				npc.status = "injured"
				npc.job = {}
				npc.injured_until = day + _rangei(sab.get("injury_days", [3, 6]))
				npc.rivalry = int(npc.get("rivalry", 0)) + 1
				if String(enc.type) == "saboteur":
					AdventurerManager._set_rapport(player, npc, int(sab.get("beaten_rapport", -8)))
					AdventurerManager._history(npc, day, "Ambushed %s and was beaten." % player.name)
					WorldClock.add_news(player, _fmt(String(sab.get("news_beaten", "")), npc, loc), "rival")
					lines.append("%s limps away, beaten." % npc.name)
				else:
					var stolen = int(joined[0].get_meta("stolen", 0))
					MomentumSystem.momentum_loot_accumulated.currency = int(MomentumSystem.momentum_loot_accumulated.get("currency", 0)) + stolen
					AdventurerManager._set_rapport(player, npc, int(c.get("confront_win_rapport", -6)))
					AdventurerManager._history(npc, day, "Was made to give back what they stole from %s." % player.name)
					lines.append("You take back your %s." % Currency.format_copper(stolen))
			else:
				npc.nemesis = true   # they'll be back (encounter type nemesis)
				MemoryManager.add(player, "beat_me", MemoryManager.key_npc(npc), day)
				AdventurerManager._history(npc, day, "Got the better of %s in %s." % [player.name, LocationManager.get_display_name(loc)])
				WorldClock.add_news(player, _fmt(String(_t("saboteur").get("news_lost", "")), npc, loc), "rival")
	return lines

# ------------------------------------------------------------------ dialog

## A small choice dialog. options = [[id, label], ...]. Returns the chosen id.
## In headless runs (no rendering) or with auto_choice set it answers at once.
var auto_choice: String = ""
signal _chosen(id: String)

func choice(parent: Node, title: String, text: String, options: Array) -> String:
	if auto_choice != "":
		for o in options:
			if o[0] == auto_choice:
				return auto_choice
		return String(options[0][0])
	var layer = CanvasLayer.new()
	layer.layer = 55
	parent.add_child(layer)
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.size = Vector2(1200, 720)
	layer.add_child(dim)
	var panel = Panel.new()
	panel.position = Vector2(300, 200)
	panel.size = Vector2(600, 300)
	layer.add_child(panel)
	var head = Label.new()
	head.text = title
	head.position = Vector2(24, 16)
	head.add_theme_font_size_override("font_size", 22)
	panel.add_child(head)
	var body = RichTextLabel.new()
	body.bbcode_enabled = true
	body.text = text
	body.position = Vector2(24, 60)
	body.size = Vector2(552, 160)
	panel.add_child(body)
	var row = HBoxContainer.new()
	row.position = Vector2(24, 236)
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	for o in options:
		var b = Button.new()
		b.text = String(o[1])
		b.custom_minimum_size = Vector2(170, 40)
		var id = String(o[0])
		b.pressed.connect(func(): _chosen.emit(id))
		row.add_child(b)
	var picked: String = await _chosen
	layer.queue_free()
	return picked
