extends Node
## Party balance sim: how much do bonds stack in a party fight?
## The same parties (you + 2 roster companions) clear the same floors (paired
## seeds) under five set-ups, through the real headless battle (AutoBattler)
## with BattleBonds live: morale, cover, vengeance, friends, class bonds,
## apprentice echo, clan banner and duo arts.
##   godot --headless res://tests/party_sim.tscn -- runs=40 floors=4,10,16 seed=7 [lvl=N]
##   setups=none,cold,trusted,bonded,max  classes=Paladin,Shinobi,...
## Set-ups:
##   none    - hired strangers: no roster record, no bonds (the old party sim)
##   cold    - rapport -50 and a grudge: Shaken, they may run
##   trusted - rapport 60: they cover you, bonded class hooks, vengeance
##   bonded  - rapport 100 and Loyal: Inspired, duo arts
##   max     - bonded + sworn to each other + your clan (top rank, banner) +
##             one is your apprentice: everything at once
const CLASSES := ["Paladin", "Samurai", "Berserker", "Monk", "Myrmidon", "Shinobi", "Druid", "Cleric", "Kannagi", "Elementalist", "Beastmaster", "Necromancer"]
const PARTNERS := ["Cleric", "Berserker", "Elementalist", "Samurai", "Druid", "Shinobi", "Paladin", "Monk", "Kannagi", "Necromancer", "Myrmidon", "Beastmaster"]

var o := {"runs": "40", "floors": "4,10,16", "seed": "7", "setups": "none,cold,trusted,bonded,max", "classes": ",".join(CLASSES)}

func _ready():
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		var kv = String(a).trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	var setups := Array(String(o.setups).split(",", false))
	var floors := Array(String(o.floors).split(",", false)).map(func(x): return int(x))
	var classes := Array(String(o.classes).split(",", false))
	var runs := int(o.runs)
	print("PARTY SIM | runs %d per class and floor | floors %s | %d classes" % [runs, str(floors), classes.size()])
	for fl in floors:
		var lvl: int = int(o.lvl) if o.has("lvl") else _career_level(fl)
		var res := {}
		for su in setups:
			res[su] = {"clear": 0, "n": 0, "turns": 0.0, "waves": 0, "hp": 0.0, "fled": 0, "duos": 0, "dmg": 0.0, "acts": 0, "covers": 0, "won": 0}
		var per_class := {}
		for cls in classes:
			per_class[cls] = {}
			for su in setups:
				var c := 0
				for i in range(runs):
					var sd: int = int(o.seed) * 1000003 + fl * 7919 + i * 104729 + hash(cls) % 9973
					var r := _run(cls, fl, lvl, su, sd, i)
					var t: Dictionary = res[su]
					t.n += 1
					if r.cleared:
						t.clear += 1
						c += 1
					t.turns += r.turns
					t.waves += r.waves
					t.hp += r.hp
					t.fled += r.fled
					t.duos += r.duos
					t.dmg += r.dmg
					t.acts += r.acts
					t.covers += r.covers
					t.won += r.won
				per_class[cls][su] = int(round(100.0 * c / runs))
		print("\n== Floor %d, level %d ==" % [fl, lvl])
		print("%-8s %6s %6s %8s %9s %8s %6s %6s %7s" % ["setup", "clear", "waves", "turns/w", "dmg/act", "HP left", "fled", "duos", "covers"])
		var base_dpa := 0.0
		for su in setups:
			var t: Dictionary = res[su]
			var dpa: float = t.dmg / maxf(1.0, t.acts)
			if su == setups[0]:
				base_dpa = dpa
			print("%-8s %5d%% %6.2f %8.1f %9.1f %7d%% %6.2f %6.2f %7.2f   dmg x%.2f" % [su, int(round(100.0 * t.clear / t.n)), float(t.won) / t.n, t.turns / maxf(1.0, t.waves), dpa,
				int(round(100.0 * t.hp / t.n)), float(t.fled) / t.n, float(t.duos) / t.n, float(t.covers) / t.n, dpa / maxf(1.0, base_dpa)])
		var line := "%-13s" % "class"
		for su in setups:
			line += "%8s" % su
		print(line)
		for cls in classes:
			line = "%-13s" % cls
			for su in setups:
				line += "%7d%%" % per_class[cls][su]
			print(line)
	print("PARTY SIM DONE")
	get_tree().quit()

## The level a player has on floor `fl`: the balance tooling's reference career
## (balance_sim trees_report checkpoints: floor 3 -> 8, 5 -> 15, 10 -> 33,
## 15 -> 53, 20 -> 75, 24 -> 91), interpolated.
const CAREER := [[1, 1], [3, 8], [5, 15], [10, 33], [15, 53], [20, 75], [24, 91]]
func _career_level(fl: int) -> int:
	for k in range(1, CAREER.size()):
		if fl <= CAREER[k][0]:
			var a: Array = CAREER[k - 1]
			var b: Array = CAREER[k]
			return int(round(lerpf(a[1], b[1], float(fl - a[0]) / float(b[0] - a[0]))))
	return int(CAREER[-1][1])

func _reseed(s: int) -> void:
	RandomManager.seed = s
	seed(s)

## One floor (6 waves, boss last) with Breathers below 50% HP (80% before the boss).
func _run(cls: String, fl: int, lvl: int, setup: String, sd: int, i: int) -> Dictionary:
	_reseed(sd)
	var p := AutoBattler.build_hero({"name": "Hero", "race": "Hume", "cls": cls, "level": lvl, "gear_floor": max(1, fl - 1), "branch": i % 3})
	p.town_state["adventurers"] = {"list": [], "next_id": 1, "personalities": true}   # just the party: no full roster
	p.add_to_pack(ItemManager.get_item("health_potion"), 2)
	p.add_to_pack(ItemManager.get_item("mana_potion"), 2)
	var classes := [PARTNERS[(i * 5 + hash(cls)) % PARTNERS.size()], PARTNERS[(i * 7 + 3 + hash(cls)) % PARTNERS.size()]]
	var npcs: Array = []
	var allies: Array[CharacterData] = []
	for k in 2:
		var n: Dictionary = AdventurerManager._add(p, AdventurerManager.generate(p, [lvl, lvl]))
		n.cls = classes[k]
		n.level = lvl
		n.traits = ["steady"]
		n.memories = []
		n.status = "party"
		n.rapport = 0
		npcs.append(n)
		var a := AutoBattler.build_hero({"name": "Ally %d" % (k + 1), "race": "Hume", "cls": classes[k], "level": lvl, "gear_floor": max(1, fl - 1), "branch": (i + k) % 3})
		a.inventory = p.inventory
		if setup != "none":
			a.set_meta("npc_id", int(n.id))
		allies.append(a)
	_apply_setup(p, npcs, setup)
	var out := {"cleared": false, "turns": 0, "waves": 0, "hp": 0.0, "fled": 0, "duos": 0, "dmg": 0.0, "acts": 0, "covers": 0, "won": 0}
	MomentumSystem.reset_momentum()
	for wave in range(1, 7):
		_reseed(sd + wave * 31)
		EnemyFactory.set_location("the_dungeon")
		var g := EnemyGroup.new()
		g.ally_count = 2
		g.initialize(fl, wave, wave == 6)
		var duos: Array = BondManager.battle_duos(p, [p] + allies) if setup in ["bonded", "max"] else []
		var st := {}
		var r := AutoBattler.fight(p, g.enemies, fl, wave == 6, allies, {"potions": true, "setup": true, "duos": duos, "stats": st})
		out.turns += r.turns
		out.waves += 1
		out.fled += int(st.get("fled", 0))
		out.dmg += float(st.get("hero_dmg", 0.0)) + float(st.get("side_dmg", 0.0))
		out.acts += int(st.get("hero_acts", 0)) + int(st.get("side_acts", 0))
		for d in duos:
			out.duos += int(st.get("skills", {}).get(d.skill.name, 0))
		for h in [p] + allies:
			if h.has_meta("bb_covered"):
				out.covers += 1
		if not r.won:
			break
		out.won += 1
		for a in [p] + allies:
			if not a.is_alive():
				a.current_hp = max(1, int(a.max_hp * 0.1))
		if wave == 6:
			out.cleared = true
			break
		if p.current_hp < p.max_hp * (0.8 if wave == 5 else 0.5):
			MomentumSystem.reset_momentum()
			for a in [p] + allies:
				a.current_hp = a.max_hp
				a.current_mp = a.max_mp
				a.current_sp = a.max_sp
				a.status_manager.clear_all_effects()
		else:
			MomentumSystem.gain_momentum()
	out.hp = float(max(0, p.current_hp)) / max(1, p.max_hp)
	_cleanup(p, npcs)
	return out

func _apply_setup(p: CharacterData, npcs: Array, setup: String) -> void:
	match setup:
		"cold":
			for n in npcs:
				n.rapport = -50
				MemoryManager.add(n, "robbed_me", "you", WorldClock.day(p))
		"trusted":
			for n in npcs:
				n.rapport = 60
		"bonded", "max":
			for n in npcs:
				n.rapport = 100
				n.traits = ["loyal"]
				n.bond_seen = BondManager.tiers().size()   # every bond scene played: duo arts
	if setup != "max":
		return
	RelationsManager.change(p, npcs[0], npcs[1], 100, WorldClock.day(p))
	p.town_state["apprentice"] = {"id": int(npcs[1].id)}
	p.town_state.erase("clan")
	var c := {"id": 900000 + int(npcs[0].id), "name": "Sim Banner", "members": [], "player_led": true, "glory": 0}
	Clans.all(p).append(c)
	var ranks: Array = ClanHall.cfg().get("ranks", [])
	c["glory"] = int(ranks[-1].get("glory", 0)) if not ranks.is_empty() else 0
	for n in npcs:
		if not int(n.id) in c.members:
			c.members.append(int(n.id))
	p.town_state["clan"] = int(c.id)

func _cleanup(p: CharacterData, npcs: Array) -> void:
	p.town_state.erase("clan")
	p.town_state.erase("apprentice")
