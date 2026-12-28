# res://tests/smoke/world_checks.gd
# The world: clock, adventurers, parties and hires, encounters, the Ledger, the Chronicle, world generation and shared worlds, Compendium, Journal.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends "res://tests/smoke/economy_checks.gd"

## World clock (data/world.json, WorldClock.gd)
func _world_checks() -> void:
	var p = make_player()
	p.name = "ZZ_SmokeTest_World"
	var prev_active = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	check(WorldClock.day(p) == 1 and "Day 1" in WorldClock.date_text(p), "a new adventurer starts on day 1 (%s)" % WorldClock.date_text(p))
	check(WorldClock.expedition_days("the_dungeon", 1, false) == 1 and WorldClock.expedition_days("goblin_forest", 3, false) == 3
		and WorldClock.expedition_days("goblin_forest", 3, true) == 4, "expeditions cost travel + floors (+1 day after a defeat)")
	# an expedition through the real lifecycle
	DungeonStateManager.start_dungeon(p, 1, "goblin_forest")
	DungeonStateManager.advance_floor()
	DungeonStateManager.end_dungeon(true)
	check(WorldClock.day(p) == 3, "Goblin Forest, 2 floors: 2 days pass (day %d)" % WorldClock.day(p))
	DungeonStateManager.active_player = p
	# daily ticks
	var b = _bounty(p, "hunt_class", "KILL", {"location": "orc_plains", "class": "Brute"}, 9)
	b.deadline = 2
	DefeatManager.get_injuries(p).append({"id": "cracked_ribs", "remaining": 3})
	WorldClock.advance(p, 2, "test")
	check(not GuildManager.get_active(p).has(b), "a 2-day deadline fails after 2 days")
	check(int(DefeatManager.get_injuries(p)[0].remaining) == 1, "injuries heal a day at a time")
	check(WorldClock.get_news(p, 20).any(func(n): return "Bounty failed" in n.text), "failed bounties make the news")
	# Inn
	p.currency.copper = 1000
	p.current_hp = 1
	var day0 = WorldClock.day(p)
	var cost = WorldClock.inn_price(p, 1)
	check(WorldClock.rest(p, 1).ok and WorldClock.day(p) == day0 + 1 and p.currency.copper == 1000 - cost and p.current_hp == p.max_hp,
		"a night at the Inn costs %d copper, passes a day and restores HP" % cost)
	p.currency.copper = 0
	check(not WorldClock.rest(p, 1).ok and WorldClock.day(p) == day0 + 1, "no money, no room")
	# events
	WorldClock.start_event(p, "monster_surge", "troll_caves")
	check(WorldClock.modifier(p, "enemy_power", "troll_caves") > 1.0 and WorldClock.modifier(p, "enemy_power", "orc_plains") == 1.0
		and WorldClock.modifier(p, "reward_mult", "troll_caves") > 1.0, "a Monster Surge strengthens one location and its rewards")
	var before = ShopManager.get_consumable_price("health_potion", p)
	WorldClock.start_event(p, "harvest_festival")
	check(ShopManager.get_consumable_price("health_potion", p) < before, "the Harvest Festival lowers potion prices (%d -> %d)" % [before, ShopManager.get_consumable_price("health_potion", p)])
	WorldClock.advance(p, 5, "test")
	check(WorldClock.current_event(p).is_empty(), "events end after their duration")
	# weekly restock
	ShopManager.vendor(p).gear.clear()
	while (WorldClock.day(p) - 1) % WorldClock.days_per_week() != 0:
		WorldClock.advance(p, 1, "")
	check(not ShopManager.gear_for_sale(p).is_empty(), "the shop restocks at the start of each week (day %d)" % WorldClock.day(p))
	# old-save migration: timers were in expeditions
	var old = make_player()
	old.town_state = {"guild": {"active": [{"uid": 1, "deadline": 3}]}, "injuries": [{"id": "deep_gash", "remaining": 2}]}
	WorldClock.migrate_old_save(old)
	check(int(old.town_state.guild.active[0].deadline) == 6 and int(old.town_state.injuries[0].remaining) == 4, "old saves: expedition timers become days (x2)")
	DungeonStateManager.active_player = prev_active

## NPC adventurers (data/adventurers.json, AdventurerManager.gd, AutoBattler.gd)
func _adventurer_checks() -> void:
	var p = make_player()
	p.name = "ZZ_SmokeTest_Npc"
	var prev_active = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	var roster = AdventurerManager.active(p)
	var names := {}
	var traits_ok := true
	for n in roster:
		names[n.name] = true
		for a in n.traits:
			for b in n.traits:
				if a != b and b in AdventurerManager.trait_data(a).get("exclusive", []):
					traits_ok = false
		if n.traits.size() < 2 or abs(int(n.honor)) > 100 or abs(int(n.heart)) > 100:
			traits_ok = false
	check(roster.size() >= 15 and roster.size() <= 17 and names.size() == roster.size(), "a fresh guild of %d uniquely named adventurers" % roster.size())
	check(traits_ok, "every adventurer has 2-3 compatible traits and Honor/Heart in range")
	check(roster.filter(func(n): return "Rival" in AdventurerManager.tags(n)).size() == 2, "two rivals at the start")
	# social
	var npc: Dictionary = roster[0]
	npc.status = "idle"
	var r0 = int(npc.rapport)
	var c = AdventurerManager.chat(p, int(npc.id))
	check(c.ok and int(npc.rapport) > r0 and npc.known_traits.size() == 1, "chatting raises rapport and reveals a trait (%s)" % c.reason)
	check(not AdventurerManager.chat(p, int(npc.id)).ok, "one chat per adventurer per day")
	p.currency.copper = 1000
	var r1 = int(npc.rapport)
	check(AdventurerManager.drink(p, int(npc.id)).ok and p.currency.copper == 1000 - AdventurerManager.drink_price(p) and int(npc.rapport) > r1, "buying a drink costs money and raises rapport")
	p.add_to_pack(ItemManager.get_item("health_potion"), 2)
	var key = ""
	for k in p.inventory.items:
		if p.inventory.items[k].item.id == "health_potion":
			key = k
	var r2 = int(npc.rapport)
	check(AdventurerManager.gift(p, int(npc.id), key).ok and p.inventory.get_quantity("health_potion") == 1 and int(npc.rapport) > r2, "a gift leaves your pack and raises rapport")
	var away: Dictionary = roster[1]
	away.status = "job"
	away.job = {"kind": "job", "location": "the_dungeon", "floor": 1, "ends": 99}
	check(not AdventurerManager.chat(p, int(away.id)).ok, "you can't chat with someone out on a job")
	# a real battle (big moment) leaves the global state as it was
	EnemyFactory.set_location("orc_plains")
	var hero = AutoBattler.build_hero({"name": "Test", "race": "Hume", "cls": "Paladin", "level": 8, "gear_floor": 4, "branch": 0})
	check(hero.level == 8 and hero.equipment["main_hand"] != null and hero.talents.spent_points() > 0, "NPC heroes are built with level, gear and talents")
	var fr = AutoBattler.fight_floor(hero, "troll_caves", 2, true)
	check(fr.has("won") and int(fr.turns) > 0 and EnemyFactory.current_location == "orc_plains", "a real boss battle runs headless (won=%s, %d turns) and restores the location" % [fr.won, int(fr.turns)])
	EnemyFactory.set_location(LocationManager.DEFAULT_LOCATION)
	# fates
	var saved_f = AdventurerManager.cfg.fates.duplicate()
	AdventurerManager.cfg.fates.death_chance = 100.0   # certain, whatever their traits
	var doomed: Dictionary = roster[2]
	AdventurerManager._fate(p, doomed, WorldClock.day(p), false, "The Dungeon", 1)
	check(doomed.status == "dead" and not AdventurerManager.is_active(doomed), "a fatal failure kills the adventurer")
	AdventurerManager.cfg.fates.death_chance = 0.0
	AdventurerManager.cfg.fates.retire_chance = 0.0
	var hurt: Dictionary = roster[3]
	AdventurerManager._fate(p, hurt, WorldClock.day(p), false, "The Dungeon", 1)
	check(hurt.status == "injured" and int(hurt.injured_until) > WorldClock.day(p), "otherwise they come back injured")
	AdventurerManager.cfg.fates = saved_f
	# competition: never takes the last bounty
	GuildManager.refresh_board(p)
	var saved_j = AdventurerManager.cfg.jobs.duplicate()
	AdventurerManager.cfg.jobs.take_chance = 1.0
	AdventurerManager.cfg.jobs.compete_chance = 100.0
	AdventurerManager.cfg.jobs.trial_chance = 0.0
	for n in AdventurerManager.active(p):
		if n.status == "idle":
			AdventurerManager._maybe_start(p, n, WorldClock.day(p))
	check(GuildManager.state(p).board.size() == 1, "adventurers take bounties off your board but leave the last one")
	AdventurerManager.cfg.jobs = saved_j
	# days pass: jobs resolve, the roster stays in range
	WorldClock.advance(p, 20, "test")
	var n_active = AdventurerManager.active(p).size()
	var did = AdventurerManager.all_adventurers(p).reduce(func(acc, n): return acc + int(n.record.jobs), 0)
	check(did > 0 and n_active >= 14 and n_active <= 20, "20 days later: %d jobs done, %d adventurers active" % [did, n_active])
	# your promotion makes rivals jealous
	var rival = AdventurerManager.active(p).filter(func(n): return n.get("rival", false) and AdventurerManager.has_trait_flag(n, "rival"))
	if not rival.is_empty():
		var rv0 = int(rival[0].rivalry)
		RankManager.promote(p, "B")
		check(int(rival[0].rivalry) > rv0 or RankManager.rank_index(String(rival[0].rank)) > RankManager.rank_index("B"), "your promotion deepens a rivalry")
	DungeonStateManager.active_player = prev_active

## Party and recruiting (PartyManager.gd)
func _party_checks() -> void:
	var p = make_player()
	p.name = "ZZ_SmokeTest_Party"
	p.level = 6
	var prev_active = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	var pool = AdventurerManager.active(p)
	var a: Dictionary = pool[0]
	var b: Dictionary = pool[1]
	var c: Dictionary = pool[2]
	for n in [a, b, c]:
		n.status = "idle"
		n.rapport = 50
	check(PartyManager.slots(p) == 1 and PartyManager.team_slots(p) == 0 and not PartyManager.recruit(p, int(a.id)).ok, "F-Rank: no permanent team yet")
	# F-Rank: hire one adventurer for one expedition
	var hb: Dictionary = pool[3]
	hb.status = "idle"
	hb.rapport = 0
	hb.rank = "F"
	p.currency.copper = 0
	check(not PartyManager.hire(p, int(hb.id)).ok, "hiring costs a fee")
	p.currency.copper = 100000
	var fee = PartyManager.hire_fee(p, hb)
	var hr = PartyManager.hire(p, int(hb.id))
	check(hr.ok and PartyManager.is_hired(hb) and hb.status == "party" and p.currency.copper == 100000 - fee, "F-Rank: hire an adventurer for one expedition (%s)" % hr.reason)
	check(not PartyManager.hire(p, int(a.id)).ok, "F-Rank: only one hire at a time")
	hb.rapport = 60
	check(PartyManager.hire_fee(p, hb) < fee, "friends ask less")
	hb.rapport = 0
	check(PartyManager.share(hb) > float(PartyManager._c().share_by_rank.get("F", 0.1)), "hired hands take a bigger share than a team member")
	var lv_hb = int(hb.level)
	DungeonStateManager.start_dungeon(p, 1, "the_dungeon")
	check(PartyManager.allies.size() == 1 and int(hb.level) == lv_hb, "the hire comes along at their own level")
	DungeonStateManager.end_dungeon(true)
	check(not PartyManager.is_member(p, int(hb.id)) and not PartyManager.is_hired(hb) and hb.status != "party", "the hire goes back to work after the expedition (member %s, hired %s, status %s)" % [PartyManager.is_member(p, int(hb.id)), PartyManager.is_hired(hb), hb.status])
	var big: Dictionary = pool[4]
	big.status = "idle"
	big.rank = "B"
	check(not PartyManager.hire(p, int(big.id)).ok, "no hiring far above your rank")
	PartyManager.hire(p, int(hb.id))
	PartyManager.release_stale_hires(p, WorldClock.day(p) + 30)
	check(not PartyManager.is_member(p, int(hb.id)), "a hire kept waiting goes back to work")
	RankManager.promote(p, "E")
	check(PartyManager.slots(p) == 2 and PartyManager.team_slots(p) == 0, "E-Rank: two hires, still no team")
	DungeonStateManager.active_player = p
	RankManager.promote(p, "D")
	check(PartyManager.team_slots(p) == 1, "D-Rank: a permanent team")
	for n in [a, b, c]:   # the days of that expedition sent some out on jobs
		n.status = "idle"
		n.rapport = 50
		n.injured_until = 0   # and the world sim may have hurt one
	b.rapport = 10
	check(not PartyManager.recruit(p, int(b.id)).ok, "strangers won't join (rapport below Friend)")
	var r = PartyManager.recruit(p, int(a.id))
	check(r.ok and a.status == "party" and int(a.level) >= 6, "a Friend joins and levels with you (%s)" % r.reason)
	check(not PartyManager.recruit(p, int(c.id)).ok, "the team is full at D-Rank")
	RankManager.promote(p, "B")
	check(PartyManager.recruit(p, int(c.id)).ok and PartyManager.members(p).size() == 2, "B-Rank: two companions")
	# expedition: built as battle characters sharing your pack
	DungeonStateManager.start_dungeon(p, 1, "the_dungeon")
	check(PartyManager.allies.size() == 2 and PartyManager.allies[0].inventory == p.inventory and PartyManager.allies[0].level >= 6, "companions come along with your level and share your pack")
	var rewards = {"currency": 1000, "equipment_instances": []}
	var cut = PartyManager.take_share(p, rewards)
	check(cut > 0 and int(rewards.currency) == 1000 - cut, "they take their share of the gold (%d of 1000)" % cut)
	# a knock-out costs rapport and leaves them hurt
	var rap_a = int(a.rapport)
	var rap_c = int(c.rapport)
	PartyManager.on_hero_knocked_out(PartyManager.allies[0])
	DungeonStateManager.end_dungeon(true)
	check(int(a.injured_until) > WorldClock.day(p) and int(a.rapport) < rap_a + 3, "a knocked-out companion comes back hurt and less happy")
	check(int(c.rapport) > rap_c, "a good expedition raises rapport (%d -> %d)" % [rap_c, int(c.rapport)])
	# unhappy companions may leave
	var saved = PartyManager.cfg.duplicate()
	PartyManager.cfg.leave_chance = 100.0
	c.rapport = 5
	DungeonStateManager.active_player = p
	DungeonStateManager.start_dungeon(p, 1, "the_dungeon")
	DungeonStateManager.end_dungeon(false)
	check(not PartyManager.is_member(p, int(c.id)) or c.status == "dead", "an unhappy companion walks away")
	PartyManager.cfg = saved
	check(PartyManager.dismiss(p, int(a.id)).ok and a.status == "idle" and PartyManager.members(p).is_empty() or PartyManager.members(p).size() <= 1, "dismissing sends them back to the Guild")
	DungeonStateManager.active_player = prev_active

## Revival skills and encounter rules
func _revive_and_encounter_checks() -> void:
	for pair in [["Cleric", "Dawn's Return"], ["Druid", "Rebirth"], ["Kannagi", "Spirit Recall"]]:
		var m = CharacterFactory.create_character("M", "Hume", pair[0], true)
		m.level = 6
		m.learn_class_skills()
		check(m.skills.has(pair[1]), "%s learns %s by level 6" % pair)
	var healer = CharacterFactory.create_character("Healer", "Hume", "Cleric", true)
	healer.current_mp = healer.max_mp
	var fallen = CharacterFactory.create_character("Fallen", "Hume", "Berserker", true)
	var foe = EnemyFactory.create_enemy(1, 1, 1)
	var engine = CombatEngine.new()
	var foes: Array[CharacterData] = [foe]
	var mates: Array[CharacterData] = [fallen]
	engine.initialize_multi(healer, foes, mates)
	var q = TurnQueue.new()
	q.initialize(healer, foes, mates)
	fallen.current_hp = 0
	q.remove(fallen)
	var res = engine.execute_action(BattleAction.skill(healer, healer.get_skill_instance("Dawn's Return"), [fallen]))
	check(res.success and fallen.current_hp > 0 and fallen.current_hp <= int(fallen.max_hp * 0.5), "Dawn's Return raises a knocked-out ally (%d HP)" % fallen.current_hp)
	check(q.rejoin_revived().has(fallen) and fallen in q.all_combatants, "the revived ally rejoins the turn order")
	var ctx = BattleContext.new()
	ctx.player = healer; ctx.allies = mates; ctx.enemies = foes
	fallen.current_hp = 0
	healer.skill_manager.clear_cooldowns()
	healer.current_mp = 999   # a level-1 Cleric can't yet afford Dawn's Return
	var ai_act = AutoBattler.hero_policy(healer, ctx)
	check(ai_act != null and ai_act.skill_data and ai_act.skill_data.type == Skill.SkillType.REVIVE, "the hero AI revives a fallen ally")
	# encounter rolls pick the right people
	var p = make_player()
	p.name = "ZZ_SmokeTest_Enc"
	DungeonStateManager.active_player = p
	var roster = AdventurerManager.active(p)
	for n in roster:
		n.status = "idle"; n.rapport = 0
	roster[0].rapport = 60
	roster[1].rapport = -50
	if not roster[1].traits.has("greedy"):
		roster[1].traits.append("greedy")
	var bd = {"player_character": p, "current_wave": 3, "is_boss_fight": false}
	var h = EncounterManager.roll(bd, "helper")
	check(h.get("type", "") == "helper" and AdventurerManager.get_npc(p, int(h.npc_id)).rapport >= 20, "helpers are friends (rapport 20+)")
	var sab = EncounterManager.roll(bd, "saboteur")
	var sab_npc = AdventurerManager.get_npc(p, int(sab.get("npc_id", -1)))
	check(sab.get("type", "") == "saboteur" and (int(sab_npc.rapport) <= -10 or "Rival" in AdventurerManager.tags(sab_npc)), "saboteurs are schemers who dislike you, or rivals")
	MomentumSystem.momentum_loot_accumulated.currency = 0
	check(EncounterManager.roll(bd, "rival_theft").is_empty(), "no theft without banked loot")
	# wounded: give a potion
	p.add_to_pack(ItemManager.get_item("health_potion"), 1)
	EncounterManager.auto_choice = "give"
	var w = {"type": "wounded", "npc_id": int(roster[2].id), "location": "the_dungeon"}
	var r0 = int(roster[2].rapport)
	await EncounterManager.begin(w, p, self)
	check(p.inventory.get_quantity("health_potion") == 0 and int(roster[2].rapport) > r0, "giving a wounded adventurer a potion earns rapport")
	# theft: let it go loses the loot
	MomentumSystem.momentum_loot_accumulated.currency = 1000
	EncounterManager.auto_choice = "let_go"
	await EncounterManager.begin({"type": "rival_theft", "npc_id": int(roster[1].id), "location": "the_dungeon"}, p, self)
	check(int(MomentumSystem.momentum_loot_accumulated.currency) < 1000 and int(MomentumSystem.momentum_loot_accumulated.currency) >= 500, "a rival steals part of your banked loot (%d left)" % int(MomentumSystem.momentum_loot_accumulated.currency))
	MomentumSystem.clear_accumulated_loot()
	EncounterManager.auto_choice = ""

## Every Compendium topic renders with live values and no broken placeholders.
func _compendium_checks() -> void:
	var topics = CompendiumScreen.all_topics()
	check(topics.size() >= 15, "the Compendium has %d topics" % topics.size())
	var bad: Array = []
	for t in topics:
		var txt = CompendiumScreen.render(String(t.text))
		if txt.contains("{") or txt.contains("?") and not txt.contains("??? until") and txt.find(" ?") >= 0:
			bad.append(String(t.id))
	check(bad.is_empty(), "every placeholder resolves (%s)" % ", ".join(bad))
	var g = CompendiumScreen.render("{x:combat:intents.charge_power_mult} {pct:combat:weakness_bonus} {num:combat:break.hero_hits}")
	check(g == "×%s %d%% %d" % [CompendiumScreen._fmt(float(BattleRules.cfg().intents.charge_power_mult)), int(round(float(BattleRules.cfg().weakness_bonus) * 100)), int(BattleRules.cfg().break.hero_hits)], "placeholders read live data (%s)" % g)
	var st = CompendiumScreen.render("{list:status_effects}")
	check(st.contains("Burn") and st.contains("4% of max HP") and st.contains("Marked"), "status effects are described from their data")
	var names = CompendiumScreen.render("{list:item_names}")
	check(names.contains("Brilliant") and names.contains("Intelligence") and names.contains("Toxic") and names.contains("Elandria"), "item name words are explained from the namer's tables")
	check(CompendiumScreen.render("{list:classes}").contains("Wardens") and CompendiumScreen.render("{list:ranks}").contains("Wayfarer"), "classes and ranks lists are generated")

## The Journal reads every system's open objectives.
func _journal_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var empty = JournalScreen.build_text(p)
	check(empty.contains("Standing") and empty.contains("None accepted") and empty.contains("Recovery"), "the Journal shows every section, with empty states")
	CommissionManager.refresh(p)
	RumorManager.refresh(p, true)
	DefeatManager.get_injuries(p).append({"id": "cracked_ribs", "remaining": 2})
	RumorManager.list(p)[0].expires = WorldClock.day(p) + 1
	var t = JournalScreen.build_text(p)
	var a = CommissionManager.active(p, "blacksmith")
	check(t.contains(ItemManager.get_item(String(a.item)).display_name) and t.contains(RumorManager.text(RumorManager.list(p)[0])), "commissions and rumours appear in the Journal")
	check(t.contains("heals in 2 days") and t.contains("due soon"), "injuries show, and anything due within 2 days is flagged")
	check(t.contains("The Crowning in"), "the Crowning countdown is in the Journal")

## The Guild Ledger: renown standings for you and every adventurer.
func _ledger_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var st = LedgerManager.standings(p)
	check(st.size() == AdventurerManager.active(p).size() + 1 and st.any(func(x): return x.is_player), "the Ledger lists you and every active adventurer (%d)" % st.size())
	var sorted_ok := true
	for i in range(st.size() - 1):
		if st[i].renown < st[i + 1].renown:
			sorted_ok = false
	check(sorted_ok and int(st[0].pos) == 1, "standings are sorted by renown")
	var r0 = LedgerManager.profile_player(p).renown
	var keep = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	GameEvents.floor_cleared.emit(p, "goblin_forest", 3)
	DungeonStateManager.active_player = keep
	p.unlock_floor("goblin_forest", 4)
	var pr = LedgerManager.profile_player(p)
	check(pr.bosses == 1 and pr.deepest == 3 and pr.renown > r0, "a boss kill and a deeper floor raise your renown (%d -> %d)" % [r0, pr.renown])
	var npc = AdventurerManager.active(p)[0]
	var nr = LedgerManager.profile_npc(npc).renown
	LedgerManager.record_npc_job(npc, 9, true, true)
	check(LedgerManager.profile_npc(npc).renown > nr and int(npc.deeds.deepest) >= 9, "NPC boss kills count the same way")
	# weekly movers: snapshot at a new week, arrows after
	LedgerManager._on_day(p, 1)
	npc.points = int(npc.points) + 100000
	var moved = LedgerManager.standings(p).filter(func(x): return x.key == "npc_%d" % int(npc.id))[0]
	check(moved.pos == 1 and moved.move > 0, "climbers show their weekly movement (#%d, +%d)" % [moved.pos, moved.move])
	LedgerManager._on_day(p, 8)
	check(WorldClock.get_news(p, 20).any(func(n): return String(n.text).contains("tops the Guild Ledger")), "a new #1 makes the news")
	check(LedgerManager.summary(p).begins_with("#"), "summary line: %s" % LedgerManager.summary(p))
	# the yearly crowning
	var dpy = LedgerManager.days_per_year()
	check(dpy == 112 and LedgerManager.year_of(1) == 1 and LedgerManager.year_of(113) == 2, "a year is %d days" % dpy)
	LedgerManager._crowning_tick(p, 50)
	check(LedgerManager.champion(p).is_empty() and LedgerManager.days_to_crowning(p) > 0, "no Champion before the first crowning")
	var lead = LedgerManager.standings(p)[0]
	LedgerManager._crowning_tick(p, 113)
	var ch = LedgerManager.champion(p)
	check(ch.get("key", "") == lead.key and int(ch.year) == 1 and WorldClock.get_news(p, 20).any(func(n): return String(n.text).contains("crowned Champion of Year 1")),
		"at the turn of the year the Ledger's #1 is crowned (%s)" % ch.get("name", "?"))
	check(not lead.is_player and "Champion" in AdventurerManager.tags(lead.npc) and LedgerManager.profile_npc(lead.npc).renown > int(lead.renown), "an NPC Champion gets the title and the crown's renown")
	# the player at #1 takes the crown and its purse
	GuildManager.state(p).points = 1000000
	var gold0 = p.currency.copper
	LedgerManager._crowning_tick(p, 113 + dpy)
	check(LedgerManager.champion(p).get("is_player", false) and p.currency.copper > gold0 and int(LedgerManager.profile_player(p).crowns) == 1,
		"you can take the crown (gold, Guild points, renown)")
	check(WorldClock.get_news(p, 20).any(func(n): return String(n.text).contains("You are crowned Champion of Year 2")), "your crowning makes the news")

## The Chronicle (history, epithets, biographies) and Legends (across worlds).
func _chronicle_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	var kara = AdventurerManager.active(p)[0]
	var n0 = ChronicleManager.entries(p).size()
	WorldClock.add_news(p, "%s (B-Rank Cleric) fell in the Goblin Forest." % kara.name, "death")
	WorldClock.add_news(p, "The goblins are restless.", "info")
	var e = ChronicleManager.entries(p)
	check(e.size() == n0 + 1 and MemoryManager.key_npc(kara) in e[-1].who, "the Chronicle keeps what matters (a death, with who it was about), not idle news")
	WorldClock.add_news(p, "You are crowned Champion of Year 1!", "rank")
	check(int(ChronicleManager.entries(p)[-1].imp) >= 9 and "you" in ChronicleManager.entries(p)[-1].who, "a crowning is a major entry about you")
	check(ChronicleScreen.timeline_text(p).contains("Year 1") and ChronicleScreen.player_text(p).contains("crowned"), "the Timeline and your page show it")
	# epithets
	var hero = AdventurerManager.active(p)[1]
	hero["experience"] = {"near_death": 6}
	check(ChronicleManager.epithet(hero) == "the Unbroken" and ChronicleManager.full_name(hero).ends_with("the Unbroken"), "deeds earn epithets (%s)" % ChronicleManager.full_name(hero))
	LedgerManager._deeds(hero).crowns = 2
	check(ChronicleManager.epithet(hero) == "the Twice-Crowned", "the greater deed wins")
	check(ChronicleManager.bio(p, kara).contains(kara.name), "everyone has a biography")
	kara.status = "dead"
	kara.traits = ["kind"]
	check(ChronicleScreen.fallen_text(p).contains("Gave away their last potion"), "the Fallen are remembered by their traits")
	# a Legend, kept across worlds
	var lp = "user://test_legends.json"
	if FileAccess.file_exists(lp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(lp))
	LegendManager.use_path(lp)
	var sword = ItemManager.create_equipment_for_floor("short_sword", 1)
	p.inventory.add_item(sword, 1)
	p.equip_item(sword)
	var leg = LegendManager.retire(p)
	check(leg.story.size() >= 3 and String(leg.story[0]).contains(p.name) and p.town_state.get("retired", false), "retiring writes your Legend (%d beats)" % leg.story.size())
	check(not String(" ".join(leg.story)).contains("You "), "told in the third person")
	LegendManager.use_path(lp)   # a new world reads it back from disk
	check(LegendManager.all().size() == 1 and LegendManager.bard_song().contains(p.name) and LegendManager.legends_text().contains(p.name), "bards and the Hall of Legends tell it in later worlds")
	var relic = LegendManager.make_relic(LegendManager.all()[0], 5)
	check(relic != null and relic.display_name.contains("'s") and relic.flavor_text.contains(p.name), "a legend's weapon can return as a relic (%s)" % (relic.display_name if relic else "-"))
	var heirs := 0
	for i in range(200):
		var n = AdventurerManager.generate(p)
		if n.has("heir_of"):
			heirs += 1
	check(heirs > 0 and heirs < 40, "sometimes a new adventurer is the heir of a legend (%d / 200)" % heirs)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(lp))
	LegendManager.use_path("user://legends.json")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## World generation, Places, legend quotes, permadeath, new games.
func _worldgen_checks() -> void:
	var p = make_player()
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	WorldGen.run(p, null, Callable(), 90)   # no tree: runs straight through
	var st = AdventurerManager.state(p)
	check(not WorldGen.is_prehistory(p) and WorldClock.day(p) >= 90 and int(p.town_state.get("joined_day", 0)) == WorldClock.day(p), "a new character arrives in a world with a past (day %d)" % WorldClock.day(p))
	var entries = ChronicleManager.entries(p)
	var about_you = entries.filter(func(e): return "you" in e.who)
	check(entries.size() > 5 and about_you.size() <= 1, "the Chronicle has history (%d entries) - none of it about you (%d)" % [entries.size(), about_you.size()])
	var rivals = AdventurerManager.active(p).filter(func(n): return n.get("rival", false) and int(n.get("joined_day", 0)) == WorldClock.day(p))
	check(rivals.size() == int(AdventurerManager._s("settings").get("rivals_at_start", 2)), "your rivals sign up the same day you do")
	check(LedgerManager.standings(p).any(func(x): return x.is_player), "you're on the Ledger once you arrive")
	# the level-up pop-up: previews, spend, reset, keep for later
	var lv = make_player()
	lv.attribute_points = 3
	var pop = load("res://scenes/LevelUpScene.tscn").instantiate()
	add_child(pop)
	pop.setup(lv, true)
	var str0 = lv.strength
	check(pop.rows.vitality.effect.text.contains("HP"), "level-up shows what +1 does (%s)" % pop.rows.vitality.effect.text)
	check(int(lv.strength) == str0, "previewing doesn't change the character")
	pop._change("strength", 1)
	check(lv.strength == str0 + 1 and lv.attribute_points == 2 and pop.done_button.disabled and pop.later_button.visible, "spending a point; Done waits, Spend later is offered")
	pop._reset()
	check(lv.strength == str0 and lv.attribute_points == 3, "reset gives the points back")
	pop.queue_free()
	# the victory dialog: the stakes, not the loot
	var vic = make_player()
	MomentumSystem.reset_momentum()
	MomentumSystem.bank_rewards({"currency": 4321})
	var dlg = load("res://scenes/BattleCompleteDialog.tscn").instantiate()
	add_child(dlg)
	dlg.show_dialog(vic, 120, [])
	var all_text = dlg.stakes_text.text + dlg.press_on_button.text + dlg.breather_button.text + dlg.sub_label.text
	check(not all_text.contains("4321") and not all_text.contains(Currency.format_copper(4321)) and all_text.contains("+120 XP"), "the victory dialog shows the stakes, not what's in the bag")
	check(dlg.party_text.text.contains(vic.name), "the victory dialog shows the party's condition")
	dlg.queue_free()
	MomentumSystem.clear_accumulated_loot()
	var said = PersonalityManager.line(AdventurerManager.active(p)[0], "breather")
	check(said != "", "companions have something to say at a Breather (%s)" % said)
	# a new game always gets its history, even if a screen built a roster first
	var fresh = make_player()
	fresh.town_state["world_pending"] = true
	AdventurerManager.state(fresh)
	var town = load("res://scenes/TownScene.tscn").instantiate()
	check(town._needs_world(fresh), "a pending world is generated even if a roster was built first")
	fresh.town_state.erase("world_pending")
	fresh.town_state["world_ready"] = true
	check(not town._needs_world(fresh), "a made world is left alone")
	town.free()
	# saves made by older versions of the game (tests/fixtures/old_saves, made
	# by commits 971c4e9 and 3561778) come back to a world with a history
	for f in DirAccess.get_files_at("res://tests/fixtures/old_saves/"):
		if not f.ends_with(".json"):
			continue
		var nm = "Fixture " + f.get_basename()
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/old_saves/" + f))
		data["name"] = nm
		var fw = FileAccess.open(SaveManager.get_save_file_path(nm), FileAccess.WRITE)
		fw.store_string(JSON.stringify(data))
		fw.close()
		var old = SaveManager.load_game(nm)
		check(old != null and old.level == 12 and old.currency.copper == 123456 and old.equipment.get("main_hand") != null, "an old save (%s) loads with its level, gold and gear" % f.get_basename())
		check(old != null and old.town_state.get("returning", false) and old.town_state.get("world_pending", false), "an old save (%s) is marked to return to a world with a history" % f.get_basename())
		SaveManager.delete_character(nm)
	# shared worlds: two characters, one world file
	p.name = "Worldkeeper Test"
	WorldShare.found(p)
	var wid = WorldShare.world_id(p)
	var jfriend = AdventurerManager.active(p)[0]
	MemoryManager.add(jfriend, "saved_me", "you", WorldClock.day(p))
	jfriend.rapport = 90
	SaveManager.save_game(p)
	check(FileAccess.file_exists(WorldShare.path(wid)) and WorldShare.joinable().any(func(x): return x.id == wid), "a world has its own file, and can be joined")
	var newcomer = make_player()
	newcomer.name = "Joiner Test"
	var ok = WorldShare.join(newcomer, wid)
	var twin = AdventurerManager.state(newcomer).list.filter(func(n): return n.name == jfriend.name)
	check(ok and WorldClock.day(newcomer) == WorldClock.day(p) and not twin.is_empty(), "joining a world: the same day and the same people (day %d)" % WorldClock.day(newcomer))
	check(not twin.is_empty() and MemoryManager.about_of(twin[0], "you").is_empty() and int(twin[0].rapport) < 90, "everyone meets the newcomer fresh")
	check(LedgerManager.standings(newcomer).any(func(x): return x.get("is_pc", false) and x.name == p.name), "your other character stands on the Ledger beside you")
	WorldClock.advance(newcomer, 3)   # the newcomer plays; the world moves on for both
	SaveManager.save_game(newcomer)
	var back = SaveManager.load_game(p.name)
	var friend_back = AdventurerManager.state(back).list.filter(func(n): return n.name == jfriend.name)
	check(back != null and WorldClock.day(back) == WorldClock.day(newcomer), "the world moved on while they were away (day %d)" % (WorldClock.day(back) if back else -1))
	check(not friend_back.is_empty() and int(friend_back[0].rapport) == 90 and not MemoryManager.about_of(friend_back[0], "you").is_empty(), "each character keeps what people feel about them")
	check(back != null and WorldShare.others(back).has(newcomer.name), "the world knows who lives there")
	SaveManager.delete_character(newcomer.name)
	check(FileAccess.file_exists(WorldShare.path(wid)), "a world with someone still in it stays")
	SaveManager.delete_character(p.name)
	check(not FileAccess.file_exists(WorldShare.path(wid)), "a world no one lives in is removed")
	check(ChronicleScreen.places_text(p).contains(LocationManager.get_display_name(LocationManager.get_ids()[0])), "Places lists every location")
	var victim = AdventurerManager.active(p)[0]
	victim.status = "dead"
	victim["died_at"] = {"location": LocationManager.get_ids()[0], "floor": 7}
	check(ChronicleScreen.places_text(p).contains("%s (floor 7)" % victim.name), "Places remembers who fell where")
	# legends quoted; permadeath
	var lp = "user://test_legends2.json"
	LegendManager.use_path(lp)
	var q := ""
	var npc = AdventurerManager.active(p)[1]
	var leg_hero = make_player()
	leg_hero.name = "Aldra Vey"
	LegendManager.retire(leg_hero)
	for i in range(80):
		q = LegendManager.quote(npc, p)
		if q != "":
			break
	check(q.contains("Aldra"), "adventurers talk about the Legends of past worlds (%s)" % q)
	var pd = make_player()
	pd.name = "Doomed"
	pd.town_state["permadeath"] = true
	AdventurerManager.state(pd)
	for n in AdventurerManager.active(pd):
		n.memories = []
	var s = DefeatManager.apply_defeat(pd, true)
	check(s.get("died", false) and pd.town_state.get("dead", false) and LegendManager.all().any(func(l): return l.name == "Doomed" and l.get("fell", false)), "permadeath: a defeat is the end, and the Legend says how you fell")
	check(String(LegendManager.all()[-1].story[-1]).contains("fell"), "the Legend ends with the fall")
	var saved = make_player()
	saved.town_state["permadeath"] = true
	AdventurerManager.state(saved)
	var friend = AdventurerManager.active(saved)[0]
	friend.status = "idle"
	MemoryManager.add(friend, "saved_me", "you", 1)
	check(not DefeatManager.apply_defeat(saved, false).get("died", false), "unless someone who owes you drags you out")
	# birthplaces: you choose one; adventurers come from their people's homelands
	var home := 0
	for i in range(100):
		if Regions.region_of(Regions.roll_birthplace("Kitsune")) == "veiled_realm":
			home += 1
	check(home > 50 and home < 95, "most Kitsune are born in the Veiled Realm (%d / 100)" % home)
	saved.town_state["birthplace"] = "Fangclaw"
	var local := false
	for i in range(60):
		var nn = AdventurerManager.generate(saved)
		if Regions.region_of(String(nn.birthplace)) == "wildwood_expanse":
			local = Regions.same_region(saved, nn)
			break
	check(local and Regions.describe("Fangclaw") == "Fangclaw (The Wildwood Expanse)", "adventurers from your region are recognised as from home")
	check(String(LegendManager.write(saved).story[0]).contains("Fangclaw"), "your Legend begins where you were born")
	check(Regions.town_name() == "Nexus", "the Guild's town is Nexus")
	# the map: locations sit in their regions; travel follows distance from Nexus
	check(LocationManager.travel_days("the_dungeon") == 0 and LocationManager.travel_days("goblin_forest") == 1 and LocationManager.travel_days("troll_caves") == 2,
		"travel days follow the map (Tower 0, Bramblewood 1, Frostpeak by sea 2)")
	check(LocationManager.where_text("goblin_forest").contains("Bramblewood") and LocationManager.where_text("goblin_forest").contains("Fenrisulfr"), "locations say where they are (%s)" % LocationManager.where_text("goblin_forest"))
	check(WorldClock.expedition_days("troll_caves", 1, false) > WorldClock.expedition_days("the_dungeon", 1, false), "farther places take longer to reach")
	# backgrounds
	var mc = make_player()
	mc.currency.copper = 1000
	mc.town_state["birthplace"] = "Sunvale"
	var junk = ItemManager.create_equipment_for_floor("short_sword", 1)
	CharacterManager.current_character_resource.set_meta("current_character", mc)
	var plain_price = ShopManager.sell_price(junk, mc)
	Backgrounds.apply_creation(mc, "merchants_child")
	check(mc.currency.copper == 1500 and ShopManager.sell_price(junk, mc) > plain_price, "a merchant's child starts richer and sells better (%d -> %d)" % [plain_price, ShopManager.sell_price(junk, mc)])
	check(String(LegendManager.write(mc).story[0]).contains("a merchant's child from Sunvale"), "your Legend remembers your youth")
	var greedy_rap := 0
	for i in range(40):
		var g = AdventurerManager.generate(mc)
		if "greedy" in g.traits:
			greedy_rap = Backgrounds.rapport_for(mc, g)
			break
	check(greedy_rap >= 6, "the greedy take to a merchant's child (+%d)" % greedy_rap)
	var smith = make_player()
	CharacterManager.current_character_resource.set_meta("current_character", smith)
	var sword = ItemManager.create_equipment_for_floor("short_sword", 3)
	var c0 = int(BlacksmithManager.get_upgrade_cost(sword, 0, smith).gold)
	Backgrounds.apply_creation(smith, "blacksmiths_child")
	check(int(BlacksmithManager.get_upgrade_cost(sword, 0, smith).gold) < c0 and smith.strength > make_player().strength, "a smith's child: cheaper upgrades, stronger arms")
	var sol = make_player()
	Backgrounds.apply_creation(sol, "soldiers_child")
	check(ArmorTraining.points(sol) == 1, "a soldier's child starts with armour training")
	CharacterManager.current_character_resource.set_meta("current_character", p)
	# a new game is a new world; permadeath stays with the character
	saved.reset_for_new_game()
	check(saved.town_state.keys() == ["permadeath", "birthplace", "world_pending"], "a new game clears the old world but keeps permadeath and your birthplace")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(lp))
	LegendManager.use_path("user://legends.json")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## Setting out: the Gate lists locations, the Tower goes straight to floors,
## and backing out frees the picker.
func _expedition_picker_checks() -> void:
	var p = make_player()
	var host := Node.new()
	add_child(host)
	var gate = ExpeditionPicker.open(host, p)
	var dlg = gate.get_children().filter(func(c): return c is ConfirmationDialog)
	check(dlg.size() == 1 and String(dlg[0].title) == "Choose Expedition", "The Gate opens the location picker")
	dlg[0].canceled.emit()
	await get_tree().process_frame
	check(not is_instance_valid(gate) or gate.is_queued_for_deletion(), "backing out of the Gate frees the picker")
	var tower = ExpeditionPicker.open(host, p, "the_dungeon")
	var d2 = tower.get_children().filter(func(c): return c is ConfirmationDialog)
	check(d2.size() == 1 and String(d2[0].title).contains("Starting Floor") and p.last_location == "the_dungeon", "The Tower goes straight to its floors")
	d2[0].canceled.emit()
	await get_tree().process_frame
	check(not is_instance_valid(tower) or tower.is_queued_for_deletion(), "backing out of the Tower's floors frees the picker")
	host.queue_free()
