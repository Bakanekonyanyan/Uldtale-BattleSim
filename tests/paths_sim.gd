# res://tests/paths_sim.gd
# Economy by play style: a lawful, a criminal and a mixed player live the same
# 140 days in a real world (the roster, the watch, the Guild, the back rooms),
# using the real crime, law and town functions. Expedition income itself comes
# from tests/economy_sim (constants below) - every path earns it on the days
# it spends out; this measures what each path adds or loses on top of it.
#
#   godot --headless res://tests/paths_sim.tscn -- [--seed=7]
#
# Prints, per path: income by source (copper), costs by source, days lost to
# the cells and the Guild, peak notoriety, standing tiers and reputation.
# Assumptions are constants below - change them to model a different player.
extends Node

const DAYS := 140
const LEVEL := 10
const RANK := "D"
const EXPEDITION_PER_DAY := 3678      # economy_sim, floors 8-14, per expedition day
const TOWN_EVERY := 3                 # one town day in three
const WAVES_PER_DAY := 6
const BOUNTY_GOLD_PER_WEEK := 400     # Guild bounties (0 while suspended or expelled)
const RUNNING_PER_WEEK := 900         # potions and the like, at shop prices (economy_sim F8 running)
const HUNT_WIN := 0.75                # you beat bounty hunters / outlaws this often
const STEALS_PER_DAY := 3             # criminal: waves where you spend a turn stealing

var sim_seed := 7

var paths := [
	{"id": "lawful", "cls": "Paladin"},
	{"id": "criminal", "cls": "Shinobi"},
	{"id": "criminal", "cls": "Paladin"},
	{"id": "mixed", "cls": "Shinobi"},
]

func _ready() -> void:
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		var kv = String(a).trim_prefix("--").split("=", true, 1)
		if kv.size() == 2 and kv[0] == "seed":
			sim_seed = int(kv[1])
	WorldShare.use_dir("user://smoke_worlds/")
	print("PATHS|path|class|expeditions|bounties|town jobs|warrants|crime|fence|contracts|purses|steals|bribes in|INCOME|fines|bribes out|confiscated|running|COSTS|NET|vs lawful|jail days|guild-blocked days|peak notoriety|standing|back rooms|reputation")
	var base := 0
	for i in range(paths.size()):
		var r := await _run(paths[i])
		if i == 0:
			base = int(r.net)
		print("PATHS|%s|%s|%s|%+d|%s" % [r.path, r.cls, "|".join(PackedStringArray(r.cols)), int(r.net) - base, "|".join(PackedStringArray(r.tail))])
	print("PATHS DONE")
	get_tree().quit()

func _run(path: Dictionary) -> Dictionary:
	RandomManager.seed = sim_seed
	seed(sim_seed)
	var p := CharacterFactory.create_character("Sim " + String(path.id).capitalize(), "Hume", String(path.cls), true)
	p.level = LEVEL
	CharacterManager.set_current_character(p)
	AdventurerManager.state(p)
	GuildManager.state(p).rank = RANK
	p.currency.copper = 5000
	var inc := {}
	var cost := {}
	var add := func(d: Dictionary, k: String, v: int) -> void: d[k] = int(d.get(k, 0)) + v
	var jail := 0
	var blocked := 0
	var peak := 0.0
	var mode := String(path.id)
	var day0 := WorldClock.day(p)
	while WorldClock.day(p) - day0 < DAYS:
		var day := WorldClock.day(p)
		AdventurerManager.simulate_day(p, day)
		for e in SocialLife.pending(p):
			var sc = SocialLife.scene(p, e)
			SocialLife.respond(p, e, String(sc.choices[0][0]) if not sc.is_empty() and not sc.choices.is_empty() else "")
		if Underworld.guild_block(p) != "":
			blocked += 1
		if day % WorldClock.days_per_week() == 0:
			if Underworld.guild_block(p) == "":
				add.call(inc, "bounties", BOUNTY_GOLD_PER_WEEK)
			add.call(cost, "running", int(round(RUNNING_PER_WEEK * TownStanding.price_mult(p))))
		if (day - day0) % TOWN_EVERY == TOWN_EVERY - 1:
			_town_day(p, mode, inc, cost, add)
		else:
			_expedition_day(p, mode, inc, cost, add)
		peak = maxf(peak, Outlaw.notoriety(p))
		var before := WorldClock.day(p)
		var pend := Outlaw.pending_arrest(p)
		if not pend.is_empty():
			var c0 := p.currency.copper
			var how := "pay" if mode == "mixed" else ("bribe" if p.currency.copper > int(pend.get("fine", 0)) else "serve")
			Outlaw.resolve_arrest(p, how)
			add.call(cost, "fines" if how == "pay" else "bribes out", maxi(0, c0 - p.currency.copper))
			jail += WorldClock.day(p) - before
		if WorldClock.day(p) == before:
			WorldClock.advance(p, 1, "")
	var income := 0
	for k in inc:
		income += int(inc[k])
	var costs := 0
	for k in cost:
		costs += int(cost[k])
	var cols: Array = []
	for k in ["expeditions", "bounties", "town jobs", "warrants", "crime", "fence", "contracts", "purses", "steals", "bribes in"]:
		cols.append(str(int(inc.get(k, 0))))
	cols.append(str(income))
	for k in ["fines", "bribes out", "confiscated", "running"]:
		cols.append(str(int(cost.get(k, 0))))
	cols.append(str(costs))
	cols.append(str(income - costs))
	var tail := [str(jail), str(blocked), str(int(round(peak))), TownStanding.tier_name(p), Underworld.tier_name(p), Reputation.summary(p).replace("|", "/")]
	if Underworld.expelled(p):
		tail[1] += " (expelled)"
	return {"path": mode, "cls": String(path.cls), "cols": cols, "tail": tail, "net": income - costs}

# ------------------------------------------------------------------ a day out

func _expedition_day(p: CharacterData, mode: String, inc: Dictionary, cost: Dictionary, add: Callable) -> void:
	add.call(inc, "expeditions", EXPEDITION_PER_DAY)
	EncounterManager._count = 0
	for wave in range(1, WAVES_PER_DAY + 1):
		var enc := EncounterManager.roll({"player_character": p, "current_wave": wave, "is_boss_fight": wave == WAVES_PER_DAY})
		match String(enc.get("type", "")):
			"bounty_hunter":
				var group: Array = [AdventurerManager.get_npc(p, int(enc.npc_id))]
				for id in enc.get("others", []):
					group.append(AdventurerManager.get_npc(p, int(id)))
				group = group.filter(func(n): return not n.is_empty())
				if RandomManager.randf() < HUNT_WIN:
					Outlaw.on_hunt(p, "won", group)
					var c0 := p.currency.copper
					BattleBonds.aftermath(p, group, "humiliate" if mode == "criminal" else "spare")
					add.call(inc, "purses", p.currency.copper - c0)
				else:
					var c1 := p.currency.copper
					MomentumSystem.momentum_loot_accumulated["currency"] = EXPEDITION_PER_DAY / 2
					Outlaw.on_hunt(p, "lost", group)
					add.call(cost, "confiscated", maxi(0, c1 - p.currency.copper) + EXPEDITION_PER_DAY / 2 - int(MomentumSystem.momentum_loot_accumulated.get("currency", 0)))
			"outlaw":
				var o := AdventurerManager.get_npc(p, int(enc.npc_id))
				var c2 := p.currency.copper
				if mode == "criminal":
					Outlaw.let_go(p, o, true)
					add.call(inc, "bribes in", p.currency.copper - c2)
				elif RandomManager.randf() < HUNT_WIN:
					Outlaw.bring_in(p, o)
					add.call(inc, "warrants", p.currency.copper - c2)
		if mode != "lawful" and wave <= (STEALS_PER_DAY if mode == "criminal" else 1):
			var ctx := BattleContext.new()
			ctx.player = p
			var foe := EnemyFactory.create_enemy(8, wave, 1)
			ctx.enemies.append(foe)
			Summons.bind(ctx)
			var c3 := p.currency.copper
			BattleBonds.steal(p, foe)
			add.call(inc, "steals", p.currency.copper - c3)
			Summons.bind(null)
	Underworld.on_floor_cleared(p, String(LocationManager.get_ids()[0]))

# ------------------------------------------------------------------ a day in town

func _town_day(p: CharacterData, mode: String, inc: Dictionary, cost: Dictionary, add: Callable) -> void:
	var f := TownStanding.fine(p)
	if not f.is_empty() and p.currency.copper >= int(f.amount):
		var c0 := p.currency.copper
		TownStanding.pay_fine(p)
		add.call(cost, "fines", c0 - p.currency.copper)
	if mode != "criminal":
		for r in TownStanding.requests(p).duplicate():   # buy what's asked at shop prices, deliver it
			var it := ItemManager.get_item(String(r.item))
			if it == null:
				continue
			var buy := int(round(it.value * int(r.qty) * TownStanding.price_mult(p)))
			p.currency.subtract(buy)
			p.inventory.add_item(it, int(r.qty))
			var c1 := p.currency.copper
			TownStanding.fill(p, r)
			add.call(inc, "town jobs", p.currency.copper - c1 - buy)
		for w in Outlaw.warrants(p).duplicate():
			var o := AdventurerManager.get_npc(p, int(w.npc))
			if not o.is_empty() and AdventurerManager.in_town(o):
				var c2 := p.currency.copper
				Outlaw.turn_in(p, o)
				add.call(inc, "warrants", p.currency.copper - c2)
	if mode == "lawful":
		return
	var town := AdventurerManager.active(p).filter(func(n): return AdventurerManager.in_town(n) and String(n.status) != "party")
	town.sort_custom(func(a, b): return Outlaw.pickpocket_chance(p, a) > Outlaw.pickpocket_chance(p, b))
	var lifts := 3 if mode == "criminal" else 1
	for n in town:
		if lifts <= 0 or Outlaw.pending_arrest(p).size() > 0:
			break
		if Outlaw.why_not_pickpocket(p, n) == "":
			var c3 := p.currency.copper
			Outlaw.pickpocket(p, n)
			add.call(inc, "crime", p.currency.copper - c3)
			lifts -= 1
	if mode != "criminal" or Outlaw.pending_arrest(p).size() > 0:
		return
	for n in town:
		if Outlaw.why_not_extort(p, n) == "":
			var c4 := p.currency.copper
			Outlaw.extort(p, n)
			add.call(inc, "crime", p.currency.copper - c4)
			break
	if Outlaw.pending_arrest(p).is_empty() and not Outlaw.banned(p, "shop"):
		var v := ShopManager.vendor(p, "shop")
		for id in v.get("left", {}).keys():
			if int(v.left[id]) > 0:
				Outlaw.shoplift(p, "shop", String(id))
				break
	var c5 := p.currency.copper
	Outlaw.fence_all(p)
	add.call(inc, "fence", p.currency.copper - c5)
	if Outlaw.is_wanted(p) and p.currency.copper > Outlaw.quiet_cost(p) * 3:   # a smart thief keeps under the Guild's radar
		var c6 := p.currency.copper
		Outlaw.quiet(p)
		add.call(cost, "fines", c6 - p.currency.copper)
	var cpay := p.currency.copper
	for c in Underworld.board(p).duplicate():
		if Underworld.why_not_take(p, c) == "":
			Underworld.take(p, c)
	for c in Underworld.active(p).duplicate():
		if String(c.kind) in ["lift", "lean"]:
			var t := AdventurerManager.get_npc(p, int(c.get("target", -1)))
			if not t.is_empty() and AdventurerManager.in_town(t):
				if String(c.kind) == "lift" and Outlaw.why_not_pickpocket(p, t) == "":
					Outlaw.pickpocket(p, t)
				elif String(c.kind) == "lean" and Outlaw.why_not_extort(p, t) == "":
					Outlaw.extort(p, t)
	add.call(inc, "contracts", p.currency.copper - cpay)
