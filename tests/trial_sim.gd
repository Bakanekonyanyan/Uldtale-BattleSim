extends Node
## Ascension Trial sim: whole Trials in order (3 Vanguard duels, then the
## Guardian), with attrition, half rest and potions, for every class and
## talent branch. Use it to tune data/ascension.json trial (solo_handicap!).
##   godot --headless res://tests/trial_sim.tscn -- runs=8 seed=11
## Overrides: hp= dm= (duel mults), ghp= gdm= (Guardian), rest=, lvl=, fl=.
## Defaults come from the data. FOCUS=Necro (env) limits the failure list.
const CLASSES := ["Paladin","Samurai","Berserker","Monk","Myrmidon","Shinobi","Druid","Cleric","Kannagi","Elementalist","Beastmaster","Necromancer"]
const TRAITS := ["ambitious","brave","cautious","reckless","calm","proud","cruel","kind"]
func _ready():
	await get_tree().process_frame
	var tc: Dictionary = AscensionManager.cfg().trial
	var o := {"hp": float(tc.duel_hp_mult), "dm": float(tc.duel_damage_mult), "ghp": float(tc.guardian_hp_mult), "gdm": float(tc.guardian_damage_mult),
		"rest": float(tc.rest_restore), "lvl": 100.0, "fl": 23.0, "runs": 4.0, "seed": 11.0}
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=")
		if kv.size() == 2 and o.has(kv[0]):
			o[kv[0]] = float(kv[1])
	RandomManager.seed = int(o.seed)
	var lvl := int(o.lvl)
	var fl := int(o.fl)
	AscensionManager.cfg().trial.guardian_hp_mult = o.ghp
	AscensionManager.cfg().trial.guardian_damage_mult = o.gdm
	var t := {"duel_hp_mult": o.hp, "duel_damage_mult": o.dm, "guardian_hp_mult": o.ghp, "guardian_damage_mult": o.gdm}
	var reached := [0, 0, 0, 0, 0]   # trials that reached round i
	var passed := 0
	var n := 0
	var per_class := {}
	var fails := {}
	var hp_left := 0.0
	for r in range(int(o.runs)):
		for ci in range(12):
			for b in range(3):
				var cls: String = CLASSES[ci]
				var hero = AutoBattler.build_hero({"name": "Hero", "race": "Hume", "cls": cls, "level": lvl, "gear_floor": fl - 1, "branch": b})
				hero.remove_meta("npc_hero")
				hero.unlock_floor("the_dungeon", fl + 1)
				n += 1
				reached[0] += 1
				var alive := true
				var won := false
				for k in range(3):
					var oc: String = CLASSES[RandomManager.randi() % 12]
					var npc = {"id": 900 + k, "name": "V%d" % k, "race": "Hume", "cls": oc, "level": lvl - 2 + RandomManager.randi() % 5, "gear_floor": fl - 1,
						"traits": [TRAITS[RandomManager.randi() % TRAITS.size()]], "rank": "S", "branch": RandomManager.randi() % 3}
					var foe = AscensionManager.build_duelist(hero, npc, t)
					var res = AutoBattler.fight(hero, [foe] as Array[CharacterData], fl, true, [] as Array[CharacterData], {"potions": true})
					if not res.won:
						alive = false
						var fk := "%s r%d" % [cls.substr(0, 5), k + 1]
						fails[fk] = fails.get(fk, []) + ["%s mp%d%% t%d" % [oc.substr(0, 4), int(100.0 * hero.current_mp / max(1, hero.max_mp)), int(res.get("turns", 0))]]
						break
					reached[k + 1] += 1
					AscensionManager._rest(hero, o.rest)
				if alive:
					var boss = AscensionManager.build_guardian(hero, "the_dungeon", fl)
					var res2 = AutoBattler.fight(hero, [boss] as Array[CharacterData], fl, true, [] as Array[CharacterData], {"potions": true})
					if not res2.won:
						var fk2 := "%s G" % cls.substr(0, 5)
						fails[fk2] = fails.get(fk2, []) + ["mp%d%% t%d bosshp%d%%" % [int(100.0 * hero.current_mp / max(1, hero.max_mp)), int(res2.get("turns", 0)), int(100.0 * boss.current_hp / boss.max_hp)]]
					if res2.won:
						won = true
						passed += 1
						reached[4] += 1
						hp_left += float(hero.current_hp) / hero.max_hp
				var e: Array = per_class.get(cls, [0, 0])
				e[0] += 1 if won else 0
				e[1] += 1
				per_class[cls] = e
	var cls_txt := ""
	for c in CLASSES:
		cls_txt += "%s %d/%d  " % [c.substr(0, 5), per_class[c][0], per_class[c][1]]
	print("TRIALRUN %s" % JSON.stringify(o))
	print("TRIALRUN rounds: duel1 %.0f%%  duel2 %.0f%%  duel3 %.0f%%  guardian %.0f%%  | FULL PASS %d/%d (%.0f%%), hp left %.0f%%" % [
		100.0 * reached[1] / reached[0], 100.0 * reached[2] / max(1, reached[1]), 100.0 * reached[3] / max(1, reached[2]), 100.0 * reached[4] / max(1, reached[3]),
		passed, n, 100.0 * passed / n, 100.0 * hp_left / max(1, passed)])
	print("TRIALRUN by class ", cls_txt)
	for k in fails:
		if k.begins_with(OS.get_environment("FOCUS")) or OS.get_environment("FOCUS") == "":
			print("FAIL ", k, " ", fails[k])
	get_tree().quit()
