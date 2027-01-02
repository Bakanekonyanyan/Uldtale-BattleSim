# res://tests/smoke/social_checks.gd
# People: memory, relations, drama, temperament, personalities, town life, bonds.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends "res://tests/smoke/world_checks.gd"

## Memory: what adventurers (and you) remember, fading, gossip, grudges, debts.
func _memory_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	var a = AdventurerManager._add(p, AdventurerManager.generate(p))
	a.status = "idle"
	a.memories = []
	MemoryManager.add(a, "abandoned_me", "you", 1)
	check(MemoryManager.opinion(a, "you") == -30 and not MemoryManager.grudge(a).is_empty(), "leaving someone to die is remembered as a grudge")
	a.rapport = 90
	check(PartyManager.why_not_recruit(p, int(a.id)).contains("won't travel with you"), "a grudge blocks recruiting even at high rapport")
	MemoryManager.add(a, "abandoned_me", "you", 2)
	check(MemoryManager.about_of(a, "you").size() == 1 and int(MemoryManager.opinion(a, "you")) == -60, "the same memory adds up (to its cap) instead of duplicating")
	# fading
	var b = AdventurerManager._add(p, AdventurerManager.generate(p))
	b.memories = []
	b.status = "idle"
	MemoryManager.add(b, "gifted_me", "you", 1)
	MemoryManager.add(b, "killed_my_friend", "npc:9999", 1)
	for i in range(40):
		MemoryManager.daily(p, 2 + i)
	var w_gift = MemoryManager.opinion(b, "you")
	check(w_gift < 5.0 and MemoryManager.opinion(b, "npc:9999") == -60, "ordinary memories fade; core ones never do (%.1f left of a gift)" % w_gift)
	# gossip spreads a strong memory to someone else in town
	for n in AdventurerManager.active(p):
		if n != a:
			n.memories = []
	var spread := 0
	for i in range(120):   # gossip is a roll each day: give it time
		for g in MemoryManager.gossip(p, 50 + i):
			if g.memory.about == "you" and g.teller == a:
				spread += 1
	var heard = AdventurerManager.active(p).filter(func(n): return n != a and MemoryManager.about_of(n, "you").any(func(m): return m.has("heard_from")))
	check(spread > 0 and not heard.is_empty(), "gossip spreads your reputation (%d people heard)" % heard.size())
	# visibility: hints, then full
	b.rapport = 0
	MemoryManager.add(b, "saved_me", "you", 60)
	check(MemoryManager.tavern_text(b, p).contains("gratefully"), "strangers only show a hint")
	b.rapport = 50
	check(MemoryManager.tavern_text(b, p).contains("Remembers about you"), "friends show the full memory list")
	# debts: carried home after a defeat
	check(MemoryManager.owes_you(b), "saving someone puts them in your debt")
	p.currency.copper = 1000
	var summary = DefeatManager.apply_defeat(p, false)
	check(String(summary.get("rescued_by", "")) == String(b.name) and p.currency.copper == 1000 and not MemoryManager.owes_you(b), "a debtor carries you home: no fee, no lost gear, debt repaid")
	# your own memories
	MemoryManager.add(p, "robbed_me", MemoryManager.key_npc(a), 70)
	check(MemoryManager.text(MemoryManager.list(p)[-1], p, true).begins_with(String(a.name) + " robbed you"), "you remember who wronged you (%s)" % MemoryManager.text(MemoryManager.list(p)[-1], p, true))
	check(JournalScreen.build_text(p).contains("People") and JournalScreen.build_text(p).contains("robbed you"), "the Journal lists your people")
	# a nemesis who lost to you twice studies you
	var nem = AdventurerManager._add(p, AdventurerManager.generate(p, [3, 3], true))
	nem.memories = []
	MemoryManager.add(nem, "beat_me", "you", 1)
	MemoryManager.add(nem, "beat_me", "you", 2)
	var sword = ItemManager.create_equipment_for_floor("short_sword", 1) if ItemManager.get_item("short_sword") else ItemManager.create_equipment_for_floor(ItemManager.get_random_weapon("sword"), 1)
	p.equipment["main_hand"] = sword
	var foe = EncounterManager.build_nemesis(p, nem)
	check(MemoryManager.losses_to_you(nem) == 2 and foe.get_meta("studied_you", false) and DamageTypes.multiplier(foe, DamageTypes.attack_type(p)) < 1.0, "a nemesis who lost twice comes back armored against you")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## NPC-to-NPC relationships: chemistry, shared jobs, rescues, ripples.
func _relations_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	var x = AdventurerManager._add(p, AdventurerManager.generate(p))
	var y = AdventurerManager._add(p, AdventurerManager.generate(p))
	var z = AdventurerManager._add(p, AdventurerManager.generate(p))
	x.traits = ["kind", "loyal"]
	y.traits = ["kind", "honorable"]
	z.traits = ["cruel"]
	check(RelationsManager.chemistry(x, y) == 2 and RelationsManager.chemistry(y, z) == -2, "trait chemistry: kindred spirits click, the cruel grate (%d / %d)" % [RelationsManager.chemistry(x, y), RelationsManager.chemistry(y, z)])
	check(RelationsManager.change(p, x, y, 45, 1) == "friends" and RelationsManager.status(p, y, x) == "friends", "affinity crosses into friendship (symmetric)")
	RelationsManager.change(p, x, y, 30, 2)
	check(RelationsManager.status(p, x, y) == "sworn" and x.history.any(func(h): return String(h.text).contains("Swore")), "sworn companions are written into their histories")
	RelationsManager.change(p, y, z, -75, 2)
	check(RelationsManager.status(p, y, z) == "feud", "a feud at -70")
	# cap: weakest relations are forgotten
	var others: Array = []
	for i in range(12):
		var o = AdventurerManager._add(p, AdventurerManager.generate(p))
		others.append(o)
		RelationsManager.change(p, x, o, 5 + i, 3)
	check(RelationsManager.relations_of(p, x).size() <= int(RelationsManager.cfg().max_per_npc) and RelationsManager.status(p, x, y) == "sworn", "each adventurer keeps their strongest %d relations" % int(RelationsManager.cfg().max_per_npc))
	# partners: a sworn companion comes along and the job binds them
	for n in AdventurerManager.active(p):
		if n.status == "job":
			n.status = "idle"
	x.status = "idle"
	y.status = "idle"
	var paired := 0
	for i in range(20):
		if RelationsManager.pick_partner(p, x) == y:
			paired += 1
	check(paired >= 14, "sworn companions go on jobs together (%d / 20)" % paired)
	var solo = AdventurerManager.job_success_chance(x, 3)
	var duo = AdventurerManager.group_success_chance([x, y], 3)
	check(duo > min(solo, AdventurerManager.job_success_chance(y, 3)), "two together do better than the weaker alone (%.2f vs %.2f)" % [duo, solo])
	var before = RelationsManager.affinity(p, x, y)
	RelationsManager.after_group_job(p, [x, y], true, 4)
	check(RelationsManager.affinity(p, x, y) > before and MemoryManager.about_of(x, MemoryManager.key_npc(y)).any(func(m): return m.kind == "fought_beside"), "a shared success brings them closer and is remembered")
	# blame: the cruel blame partners for failures
	var w = AdventurerManager._add(p, AdventurerManager.generate(p))
	w.traits = ["boastful"]
	RelationsManager.after_group_job(p, [w, z], false, 5)
	check(RelationsManager.affinity(p, w, z) < 0, "a failure with a blamer sours things")
	# a full job with a partner, resolved by the sim
	x.status = "idle"
	y.status = "idle"
	AdventurerManager._start_job(x, 10, "job", "the_dungeon" if LocationManager.get_ids().has("the_dungeon") else LocationManager.get_ids()[0], 1)
	x.job["partners"] = [int(y.id)]
	y.status = "job"
	y.job = x.job.duplicate()
	y.job.erase("partners")
	y.job["lead"] = int(x.id)
	var jobs_before = int(y.record.jobs)
	AdventurerManager.simulate_day(p, int(x.job.ends))
	check(int(y.record.jobs) == jobs_before + 1 and y.status != "job", "the partner's job is resolved with the leader's (%d -> %d, %s, leader %s)" % [jobs_before, int(y.record.jobs), y.status, x.status])
	# rescue
	RelationsManager.on_rescue(p, x, y, 12)
	check(MemoryManager.about_of(y, MemoryManager.key_npc(x)).any(func(m): return m.kind == "saved_me"), "being dragged out alive is remembered")
	# ripple: your rapport spreads to friends, the other way to rivals
	y.rapport = 0
	z.rapport = 0
	x.rapport = 0
	AdventurerManager._set_rapport(p, x, 20)
	check(int(y.rapport) > 0, "doing right by someone warms their friends to you (%+d)" % int(y.rapport))
	AdventurerManager._set_rapport(p, y, 20)
	check(int(z.rapport) < 0, "and cools their rivals (%+d)" % int(z.rapport))
	var bonds_txt = RelationsManager.describe(p, y)
	check(bonds_txt.contains("Sworn companion of") and (bonds_txt.contains("Feuding with") or bonds_txt.contains("Rival of")), "the Tavern shows their bonds")
	# promotion resentment
	var amb = AdventurerManager._add(p, AdventurerManager.generate(p))
	amb.traits = ["ambitious"]
	amb.rank = x.rank
	AdventurerManager._promote(p, x, 20)
	check(RelationsManager.affinity(p, amb, x) < 0, "the ambitious resent a peer's promotion")
	# the dead are mourned by their friends
	AdventurerManager._fate(p, y, 30, false, "test", 1)   # may or may not die; force it
	y.status = "dead"
	RelationsManager.prune(p)
	check(RelationsManager.affinity(p, x, y) > 0, "relations to the dead are kept (for grief)")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## Drama: companies, invitations, romance, grief, feuds, jealousy.
func _drama_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	var mk = func(traits: Array) -> Dictionary:
		var n = AdventurerManager._add(p, AdventurerManager.generate(p, [6, 6]))
		n.traits = traits
		n.status = "idle"
		n.rapport = 0
		return n
	var a = mk.call(["loyal"])
	var b = mk.call(["honorable"])
	var c = mk.call(["kind"])
	# companies
	RelationsManager.change(p, a, b, 80, 1)
	DramaManager._form_companies(p, 7)
	var co = DramaManager.company_of(p, a)
	check(not co.is_empty() and DramaManager.company_of(p, b) == co and String(co.name).begins_with("The "), "sworn companions found a company (%s)" % co.get("name", "?"))
	RelationsManager.change(p, b, c, 80, 2)
	RelationsManager.change(p, a, c, 45, 2)
	DramaManager._form_companies(p, 14)
	check(DramaManager.company_members(p, co).size() == 3, "a third sworn friend joins the company")
	check(DramaManager.job_partners(p, a).size() == 2, "a company takes jobs together")
	RelationsManager.change(p, a, c, -100, 15)
	DramaManager._tidy_companies(p, 15)
	check(DramaManager.company_members(p, co).size() == 2 and (DramaManager.company_of(p, a).is_empty() or DramaManager.company_of(p, c).is_empty()), "a falling-out inside splits the company")
	# romance
	var x = mk.call(["kind"])
	var y = mk.call(["kind"])
	var z = mk.call(["aloof"])
	RelationsManager.change(p, x, y, 80, 3)
	RelationsManager.change(p, x, z, 0, 3)
	var w = mk.call(["kind"])
	RelationsManager.change(p, w, z, 80, 3)
	for i in range(40):
		DramaManager._romance_week(p, 21 + i * 7)
	check(int(x.get("partner", -1)) == int(y.id) and int(y.get("partner", -1)) == int(x.id), "sworn companions fall for each other in time")
	check(not w.has("partner") and not z.has("partner"), "one Aloof heart stops it")
	RelationsManager.change(p, x, y, -200, 400)
	DramaManager._romance_week(p, 406)
	check(not x.has("partner"), "partners who fall out split up")
	# death and grief
	RelationsManager.change(p, x, y, 200, 410)
	DramaManager.pair_up(p, x, y, 410)
	y.status = "dead"
	y["died_at"] = {"location": LocationManager.get_ids()[0], "floor": 3}
	DramaManager.on_death(p, y, 411)
	check(DramaManager.is_grieving(x) and x.grief.partner and DramaManager.job_chance_mult(x) < 1.0 and not x.has("partner"), "a partner's death: grief (fewer jobs)")
	check(MemoryManager.about_of(x, MemoryManager.key_npc(y)).any(func(m): return m.kind == "lost_companion" and m.core), "the loss is a core memory")
	var counts := {}
	var coward = AdventurerManager.generate(p)
	coward.traits = ["cowardly", "cautious"]
	var hothead = AdventurerManager.generate(p)
	hothead.traits = ["reckless", "loyal"]
	for i in range(300):
		var oc = "c_" + DramaManager.grief_outcome(coward)
		var oh = "h_" + DramaManager.grief_outcome(hothead)
		counts[oc] = int(counts.get(oc, 0)) + 1
		counts[oh] = int(counts.get(oh, 0)) + 1
	check(int(counts.get("c_withdraws", 0)) > int(counts.get("h_withdraws", 0)) and int(counts.get("h_vengeance", 0)) > int(counts.get("c_vengeance", 0)), "grief paths follow traits (%s)" % counts)
	DramaManager._apply_grief(p, x, "vengeance", y, 430)
	check(x.has("vengeance") and String(x.vengeance.location) == String(y.died_at.location), "vengeance: they swear to kill the boss where their partner fell")
	check(DramaManager.describe(p, x).contains("sworn to slay"), "the Tavern shows it")
	x.rapport = 0
	DramaManager._on_player_floor_cleared(p, String(y.died_at.location), 3)
	check(not x.has("vengeance") and int(x.rapport) >= 25 and MemoryManager.about_of(x, "you").any(func(m): return m.kind == "avenged_me"), "you killing that boss is never forgotten")
	DramaManager._apply_grief(p, x, "hardens", y, 440)
	check(x.traits.any(func(t): return t in ["aloof", "cruel"]), "or grief hardens them")
	# lethal feuds
	var k = mk.call(["cruel"])
	var v = mk.call(["kind"])
	var vf = mk.call(["loyal"])
	k.rank = RankManager.rank_ids()[2]
	RelationsManager.change(p, v, vf, 60, 450)
	RelationsManager.change(p, k, v, -90, 450)
	var res = DramaManager.confront(p, k, v, 451, true)
	var killer: Dictionary = res.winner
	var victim: Dictionary = res.loser
	check(String(victim.status) == "dead" and int(killer.get("demerits", 0)) >= 3, "a lethal feud: a death, and the Guild punishes the killer")
	if victim == v:
		check(RankManager.rank_index(String(killer.rank)) == 1 and MemoryManager.about_of(vf, MemoryManager.key_npc(killer)).any(func(m): return m.kind == "killed_my_friend"), "the killer drops a rank; the victim's friends remember who did it")
	var res2 = DramaManager.confront(p, mk.call(["kind"]), mk.call(["kind"]), 452, false)
	check(String(res2.loser.status) == "injured", "a non-lethal brawl leaves the loser injured")
	# invitations
	var i1 = mk.call(["kind"])
	var i2 = mk.call(["cheerful"])
	RelationsManager.change(p, i1, i2, 80, 460)
	var ic = DramaManager._new_company(p, i1, i2, 460)
	i1.rapport = 50
	p.town_state["party"] = []
	var day = WorldClock.day(p)
	p.town_state["invitation"] = {"company": int(ic.id), "expires": day + 3}
	check(JournalScreen.build_text(p).contains("invited you along"), "the Journal shows an invitation")
	var acc = DramaManager.accept_invitation(p)
	check(acc.ok and PartyManager.members(p).size() == 2 and DramaManager.is_guest(i1), "accepting brings the company along as guests")
	DramaManager.on_expedition_end(p, true)
	check(PartyManager.members(p).is_empty() and String(i1.status) == "idle" and MemoryManager.about_of(i2, "you").any(func(m): return m.kind == "shared_victory"), "after the expedition they go home remembering it")
	for j in range(3):
		p.town_state["invitation"] = {"company": int(ic.id), "expires": day + 3}
		DramaManager.decline_invitation(p)
	check(int(i1.rapport) < 55, "decline them three times and they cool a little")
	# jealousy
	var yan = mk.call(["loyal"])
	yan.personality.archetype = "yandere"
	yan.personality.stage = 1
	yan.rapport = 70
	var fav = mk.call(["kind"])
	fav.rapport = 85
	var did: Array = []
	for j in range(12):
		fav.status = "idle"
		did.append(DramaManager.jealousy_step(p, yan, 470 + j * 7))
	check("gossip" in did and MemoryManager.opinion(yan, MemoryManager.key_npc(fav)) <= -40, "a jealous Yandere resents your favourite, then spreads poison (%s)" % ", ".join(did.slice(0, 6)))
	check(AdventurerManager.active(p).any(func(n): return MemoryManager.about_of(n, MemoryManager.key_npc(fav)).any(func(m): return m.kind == "slandered")), "others heard the gossip")
	yan.rapport = 10
	DramaManager._jealousy_week(p, 560)
	check(yan.get("broken", false) and int(yan.rivalry) >= 5, "let their devotion sour and they break: a nemesis")
	# careers end; clashing traits grate harder than a single point
	var vet = mk.call(["kind"])
	vet.joined_day = 1
	var pm = mk.call(["kind"])
	pm.joined_day = 1
	pm.status = "party"
	for j in range(200):
		AdventurerManager._career_week(p, LedgerManager.days_per_year() * 8 + j * 7)
	check(String(vet.status) == "retired" and String(pm.status) == "party", "veterans retire in time (never from your party)")
	var hon = mk.call(["honorable"])
	check(RelationsManager.meeting(hon, k) < RelationsManager.chemistry(hon, k), "clashes grate harder in town meetings (%d)" % RelationsManager.meeting(hon, k))
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## Temperament: trait scenes in town, growth, voice, battle temperament.
func _temperament_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	for n in AdventurerManager.active(p):
		n.status = "job"   # keep the regulars out of these scenes
		n.job = {"kind": "job", "location": LocationManager.get_ids()[0], "floor": 1, "ends": 99999}
	var mk = func(traits: Array, lvl := 6) -> Dictionary:
		var n = AdventurerManager._add(p, AdventurerManager.generate(p, [lvl, lvl]))
		n.traits = traits
		n.known_traits = []
		n.status = "idle"
		n.memories = []
		return n
	var day = WorldClock.day(p)
	# the kind tend the injured
	var nurse = mk.call(["kind"])
	var hurt = mk.call(["aloof"])
	hurt.status = "injured"
	hurt.injured_until = day + 6
	check(TemperamentManager.play(p, "tend_wounded", nurse, day) and int(hurt.injured_until) < day + 6
		and MemoryManager.about_of(hurt, MemoryManager.key_npc(nurse)).any(func(m): return m.kind == "helped_me"), "the Kind nurse the injured (heals sooner, remembered)")
	hurt.status = "idle"
	# the scholarly teach
	var prof = mk.call(["scholarly"], 12)
	var pupil = mk.call(["cheerful"], 3)
	RelationsManager.change(p, prof, pupil, 10, day)
	var xp0 = int(pupil.xp) + int(pupil.level) * 100000
	TemperamentManager.play(p, "teach", prof, day)
	check(int(pupil.xp) + int(pupil.level) * 100000 > xp0 and MemoryManager.about_of(pupil, MemoryManager.key_npc(prof)).any(func(m): return m.kind == "taught_me"), "the Scholarly teach (XP, remembered)")
	# the cruel bully, and the decent stand up to them
	pupil.level = 2   # the lesson may have levelled them up: keep them the weakest in town
	var brute = mk.call(["cruel"], 14)
	var stood := false
	for i in range(20):
		TemperamentManager.play(p, "bully", brute, day + i)
		if MemoryManager.list(pupil).any(func(m): return m.kind == "stood_up_for_me"):
			stood = true
			break
	check(RelationsManager.affinity(p, pupil, brute) < 0 and MemoryManager.about_of(pupil, MemoryManager.key_npc(brute)).any(func(m): return m.kind == "bullied_me"), "the Cruel pick on the weak")
	check(stood, "and someone decent stands up for them")
	# the honorable mediate
	RelationsManager.change(p, pupil, brute, 200, day)   # leave only one feud to settle
	var judge = mk.call(["honorable"])
	var x = mk.call(["greedy"])
	var y = mk.call(["ambitious"])
	RelationsManager.change(p, x, y, -60, day)
	var before = RelationsManager.affinity(p, x, y)
	check(TemperamentManager.play(p, "mediate", judge, day) and RelationsManager.affinity(p, x, y) > before, "the Honorable make rivals talk it out (%d -> %d)" % [before, RelationsManager.affinity(p, x, y)])
	# the devout hold vigils; mourners grieve less
	var dead = mk.call(["kind"])
	RelationsManager.change(p, dead, x, 50, day)
	dead.status = "dead"
	DramaManager.on_death(p, dead, day)
	var g0 = int(x.grief.until) if x.has("grief") else 0
	var priest = mk.call(["devout"])
	check(TemperamentManager.play(p, "vigil", priest, day + 1) and x.has("grief") and int(x.grief.until) < g0, "the Devout hold a vigil; grief eases")
	# the cheerful celebrate
	TemperamentManager.note_celebration(p, y, day, "promotion")
	var host = mk.call(["cheerful"])
	check(TemperamentManager.play(p, "celebrate", host, day + 1) and RelationsManager.affinity(p, y, host) > 0, "the Cheerful throw a party for a promotion")
	# a few weeks of town life run without trouble
	var played := 0
	for i in range(28):
		played += TemperamentManager.daily(p, day + 10 + i).size()
	check(played > 10, "town scenes play every day (%d in 4 weeks)" % played)
	# growth: a coward who rescues a friend
	var coward = mk.call(["cowardly", "kind"])
	coward.known_traits = ["cowardly"]
	for i in range(12):
		TemperamentManager.tag(p, coward, "rescuer", day)
		if not "cowardly" in coward.traits:
			break
	check(not "cowardly" in coward.traits and "cautious" in coward.traits and "cautious" in coward.known_traits, "a coward who saves a friend becomes Cautious (and you notice)")
	# growth respects exclusives: kindness hardened into aloofness removes cheer
	var soft = mk.call(["kind", "cheerful"])
	TemperamentManager.grow(p, soft, {"id": "heart_hardened", "remove": "kind", "add": "aloof", "news": "{name} changed."}, day)
	check(soft.traits == ["aloof"], "growth respects exclusive traits (%s)" % ", ".join(soft.traits))
	# being wronged counts toward growth
	var w0 = int(nurse.get("experience", {}).get("wronged", 0))
	MemoryManager.add(nurse, "robbed_me", MemoryManager.key_npc(x), day, null, "", p)
	check(int(nurse.get("experience", {}).get("wronged", 0)) == w0 + 1, "being wronged is counted")
	# voice by trait
	var talk = mk.call(["reckless"])
	check(TemperamentManager.trait_line(talk, "greeting") != "", "traits have their own lines")
	# battle temperament
	var ctx = BattleContext.new()
	var me = make_player()
	var ally = AutoBattler.build_hero({"name": "C", "race": "Hume", "cls": "Paladin", "level": 10, "gear_floor": 3, "traits": ["cowardly"]})
	var foe = make_player()
	foe.is_player = false
	ctx.player = me
	ctx.allies = [ally] as Array[CharacterData]
	ctx.enemies = [foe] as Array[CharacterData]
	ally.current_hp = int(ally.max_hp * 0.1)
	var froze := 0
	for i in range(40):
		var act = AutoBattler.hero_policy(ally, ctx)
		if act and act.type == BattleAction.ActionType.DEFEND and ally.has_meta("temperament_bark"):
			froze += 1
			ally.remove_meta("temperament_bark")
	check(froze > 4 and froze < 30, "a cowardly companion sometimes freezes at low HP (%d / 40)" % froze)
	var reck = AutoBattler.build_hero({"name": "R", "race": "Hume", "cls": "Paladin", "level": 10, "gear_floor": 3, "traits": ["reckless"]})
	check(reck.get_meta("traits", []) == ["reckless"], "adventurers carry their temperament into battle")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## Personalities: archetypes, drives, flaws, quirks, voices, arcs, your voice.
func _personality_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var roster = AdventurerManager.active(p)
	check(roster.all(func(n): return n.has("personality") and PersonalityManager.archetypes().has(String(n.personality.archetype))), "every adventurer has an archetype")
	var seen := {}
	for i in range(60):
		seen[String(AdventurerManager.generate(p).personality.archetype)] = true
	check(seen.size() >= 8, "archetypes vary (%d kinds in 60)" % seen.size())
	var lazy = AdventurerManager.generate(p)
	lazy.traits = ["lazy"]
	lazy.personality.archetype = "lazy_genius"
	lazy.personality.drive = "family_name"
	lazy.personality.flaw = "greed"
	check(AdventurerManager.trait_sum(lazy, "success") >= 0.1 and AdventurerManager.trait_sum(lazy, "job_chance") < 0.0, "archetype mods feed the simulation (Lazy Genius: fewer jobs, better odds)")
	var ts = AdventurerManager._add(p, AdventurerManager.generate(p))
	ts.personality.archetype = "tsundere"
	ts.personality.stage = 0
	ts.rapport = 50
	check(PersonalityManager.mood(ts) == "friendly", "a Tsundere seems colder than they are (%s at rapport 50)" % PersonalityManager.mood(ts))
	var l = PersonalityManager.line(ts, "greeting")
	check(l != "" and not l.contains("{"), "voice lines fill in ({you} -> name): %s" % l)
	AdventurerManager._set_rapport(p, ts, 25)
	check(String(PersonalityManager.stage_data(ts).id) == "honest" and PersonalityManager.mood(ts) == "devoted", "rapport moves them along their arc (Tsundere: honest at 70+)")
	ts.chats = 0
	ts.rapport = 0
	check(not PersonalityManager.drive_known(ts) and not PersonalityManager.flaw_known(ts), "drives and flaws start hidden")
	ts.chats = 5
	ts.rapport = 55
	check(PersonalityManager.drive_known(ts) and PersonalityManager.flaw_known(ts) and PersonalityManager.describe(ts).contains("Drive:"), "they reveal with chats and rapport")
	var ph = AdventurerManager.generate(p)
	ph.personality.flaw = "phobia"
	check(PersonalityManager.avoids(ph, String(ph.personality.place)) and not PersonalityManager.avoids(ph, "nowhere"), "a phobia makes them avoid one place")
	var av = AdventurerManager._add(p, AdventurerManager.generate(p))
	av.personality.drive = "avenge"
	av.personality.drive_done = false
	PersonalityManager.on_boss(p, av, String(av.personality.place))
	check(av.personality.drive_done, "an avenger's drive is fulfilled by a boss at that place")
	# your voice drifts with your choices
	p.town_state.erase("voice")
	check(PersonalityManager.player_archetype(p) == "", "your reputation starts neutral")
	for i in range(6):
		PersonalityManager.player_event(p, "help_wounded")
	check(PersonalityManager.player_archetype(p) == "big_sibling" and PersonalityManager.player_reputation(p).contains("Big Sibling"), "helping the wounded makes the Guild see you as a Big Sibling")

## Commissions, rumours and nemesis rivals.
func _town_life_checks() -> void:
	var p = make_player()
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	# --- commissions
	CommissionManager.refresh(p)
	for shop in ["blacksmith", "alchemist", "enchanter"]:
		check(not CommissionManager.active(p, shop).is_empty(), "the %s posts a commission" % shop)
	var a = CommissionManager.active(p, "blacksmith")
	check(not CommissionManager.deliver(p, "blacksmith").ok, "can't deliver without the materials")
	var sword = _make_gear("rare")
	var cost0 = BlacksmithManager.get_upgrade_cost(sword, 0, p).gold
	var gold0 = p.currency.copper
	for i in range(2):
		a = CommissionManager.active(p, "blacksmith")
		_give(p, String(a.item), int(a.qty))
		var r = CommissionManager.deliver(p, "blacksmith")
		if i == 0:
			check(r.ok, "delivering pays (%s)" % r.reason)
	check(p.currency.copper > gold0 and CommissionManager.done(p, "blacksmith") == 2 and CommissionManager.tier_name(p, "blacksmith") == "Known", "two deliveries: Known standing")
	check(BlacksmithManager.get_upgrade_cost(sword, 0, p).gold < cost0 or cost0 <= 10, "standing makes the Blacksmith cheaper (%d -> %d)" % [cost0, BlacksmithManager.get_upgrade_cost(sword, 0, p).gold])
	# --- rumours
	p.town_state.erase("rumours")
	RumorManager.refresh(p, true)
	var rl = RumorManager.list(p)
	check(rl.size() == int(RumorManager.cfg().max_active), "the Tavern has %d rumours" % rl.size())
	var rum = rl[0]
	rum.type = "elite"
	rum.affix = "swift"
	for other in rl.slice(1):   # random rumours could share the floor
		other.type = "cache"
	var got = RumorManager.take_elite(p, String(rum.location), int(rum.floor))
	check(not got.is_empty() and RumorManager.take_elite(p, String(rum.location), int(rum.floor)).is_empty(), "a rumoured elite appears once")
	MomentumSystem.clear_accumulated_loot()
	var line = RumorManager.claim(p, int(rum.id))
	check(line.contains("rumour was true") and int(MomentumSystem.momentum_loot_accumulated.currency) > 0 and RumorManager.list(p).size() == rl.size(), "beating it banks the bonus and ends the rumour")
	var cache = RumorManager.list(p)[0]
	cache.type = "cache"
	var keep_active = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	var before_bank = int(MomentumSystem.momentum_loot_accumulated.currency)
	GameEvents.floor_cleared.emit(p, String(cache.location), int(cache.floor))
	check(int(MomentumSystem.momentum_loot_accumulated.currency) > before_bank and not RumorManager.list(p).has(cache), "clearing a rumoured floor finds the cache")
	DungeonStateManager.active_player = keep_active
	MomentumSystem.clear_accumulated_loot()
	# --- nemesis rivals
	AdventurerManager.state(p)
	var npc = AdventurerManager._add(p, AdventurerManager.generate(p, [2, 2], true))
	npc.status = "idle"
	npc.rivalry = 3
	npc.traits = ["cruel"]
	check(not EncounterManager.candidates(p, "nemesis").has(npc), "a fresh rival (rivalry 3) isn't a nemesis yet")
	npc.rivalry = 5
	check(EncounterManager.candidates(p, "nemesis").has(npc) and not EncounterManager.candidates(p, "saboteur").has(npc), "rivalry 5 makes a nemesis (not a mere saboteur)")
	var foe = EncounterManager.build_nemesis(p, npc)
	check(foe.level >= p.level + 2 and foe.name.contains("Nemesis") and not foe.is_player, "a nemesis returns stronger (level %d)" % foe.level)
	var enc = {"type": "nemesis", "npc_id": int(npc.id), "location": "the_dungeon"}
	var lines = EncounterManager.finish(enc, p, true, [foe])
	var banked: Array = MomentumSystem.momentum_loot_accumulated.equipment_instances
	check(not banked.is_empty() and banked[0].display_name.begins_with(String(npc.name).get_slice(" ", 0)) and int(npc.rivalry) == 0 and not npc.get("nemesis", false),
		"beating a nemesis wins their signature item (%s)" % (banked[0].display_name if not banked.is_empty() else "none"))
	MomentumSystem.clear_accumulated_loot()
	# --- new recipes
	for id in ["field_dressing", "healing_mist", "ironbark_tonic", "sages_draught", "prayer_incense", "hide_ward", "hunters_focus",
			"firestorm_bomb", "shock_net", "tidal_flask", "marking_dye", "stagger_stone", "elixir_of_dawn", "grand_panacea"]:
		check(AlchemyManager.get_recipe(id).has("output") and ItemManager.get_item(String(AlchemyManager.get_recipe(id).output)) != null, "recipe %s makes a real item" % id)
	_give(p, "linen_cloth", 2)
	_give(p, "glowcap_mushroom", 2)
	var cr = AlchemyManager.craft(p, "field_dressing", 1)
	check(cr.ok and p.count_owned("field_dressing") == 2, "Field Dressing: linen + glowcap make two (%s)" % cr.reason)
	var tonic: Item = ItemManager.get_item("ironbark_tonic")
	tonic.use(p, [p])
	check(p.buff_manager.buffs.has(Skill.AttributeTarget.ENDURANCE), "Ironbark Tonic raises Endurance (new buff types)")
	var foe2 = EnemyFactory.create_enemy(1, 1, 1)
	ItemManager.get_item("marking_dye").use(p, [foe2])
	check(foe2.status_manager.has_effect(Skill.StatusEffect.MARKED), "Marking Dye sets up a combo (Marked)")
	check(ItemTips.effect_line(ItemManager.get_item("marking_dye")).begins_with("Inflicts Marked"), "status-only items read 'Inflicts ...'")
	check(not AlchemyManager.is_known(p, "grand_panacea"), "the Grand Panacea needs Valued standing with the Alchemist")
	var ast = CommissionManager._state(p)["alchemist"]
	ast.done = 5
	check(AlchemyManager.is_known(p, "elixir_of_dawn") and AlchemyManager.is_known(p, "grand_panacea"), "Alchemist standing teaches the special recipes")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## Bonds (scenes per rapport tier, duo techs) and companion opinions.
func _bond_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var npc = AdventurerManager._add(p, AdventurerManager.generate(p, [3, 3]))
	npc.traits = ["reckless"]
	npc.cls = "Samurai"
	npc.status = "idle"
	npc.rapport = 10
	check(BondManager.pending(p).is_empty(), "no bond scene below the first tier")
	npc.rapport = 80
	check(BondManager.pending(p).size() == 1, "reaching a tier queues a bond scene")
	var sc1 = BondManager.play_scene(p, npc)
	check(sc1.title.contains("Acquainted") and sc1.text.contains(String(npc.name)) and not sc1.bonded, "the first scene uses the companion's trait lines (%s)" % sc1.title)
	BondManager.play_scene(p, npc)
	var sc3 = BondManager.play_scene(p, npc)
	check(sc3.bonded and BondManager.is_bonded(npc) and sc3.text.contains("Twin Moon Cut"), "the last tier bonds you and unlocks their class's duo tech")
	check(BondManager.play_scene(p, npc).is_empty() and BondManager.pending(p).is_empty(), "each scene plays once")
	var duo = BondManager.duo_skill(npc)
	check(duo != null and duo.category == "ULTIMATE" and duo.mp_cost == 0 and duo.power > 0, "a duo tech is a Link skill with no MP/SP cost")
	var weakest := 999
	for dk in BondManager.cfg().get("duo_techs", {}):
		var dt: Dictionary = BondManager.cfg().duo_techs[dk]
		weakest = mini(weakest, int(dt.power) if String(dt.get("target", "ENEMY")) == "ENEMY" else int(round(float(dt.power) * 120.0 / 85.0)))
	check(weakest >= 120, "duo arts hit at least as hard as a class ultimate for the same Link (weakest %d, single-target scale)" % weakest)
	var bz = CharacterFactory.create_character("ZZ Duo", "Hume", "Berserker", true)
	var fduo = BondManager.duo_skill(npc, bz)
	var fl = BondManager.duo_flavour("Berserker")
	check(fduo.name.begins_with(String(fl.prefix)) and fduo.power == duo.power + int(fl.get("power", 0)) and fduo.has_meta("duo_self_status"), "your class flavours the duo art (%s, power %d)" % [fduo.name, fduo.power])
	var el = CharacterFactory.create_character("ZZ Duo2", "Hume", "Elementalist", true)
	var eduo = BondManager.duo_skill(npc, el)
	check(eduo.name != fduo.name and Skill.ElementType.FIRE in eduo.elements, "a different class, a different twist: an element for an art with none (%s)" % eduo.name)
	# in battle: only with the bonded companion standing beside you
	var partner = AutoBattler.build_hero(npc)
	partner.set_meta("npc_id", int(npc.id))
	check(BondManager.battle_duos(p, [p, partner]).size() == 1, "the duo tech is offered while your Bonded companion fights")
	partner.current_hp = 0
	check(BondManager.battle_duos(p, [p, partner]).is_empty(), "not while they're down")
	# opinions: party members react by trait
	PartyManager.party_ids(p).append(int(npc.id))
	var r0 = int(npc.rapport)
	var lines = BondManager.react(p, "press_on")
	check(int(npc.rapport) == r0 + 2 and lines.size() == 1 and lines[0].contains("approves"), "a Reckless companion approves of pressing on (%s)" % str(lines))
	BondManager.react(p, "omens", 2)
	check(int(npc.rapport) == min(100, r0 + 2 + 4), "reactions scale with how many Omens you take")
	BondManager.react(p, "breather")
	check(int(npc.rapport) == min(100, r0 + 5), "and frowns at a Breather")
	PartyManager.party_ids(p).clear()

## Adventurers' own social moves (SocialLife.gd) and clans (Clans.gd)
func _social_life_checks() -> void:
	var p = make_player()
	AdventurerManager.state(p)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", p)
	for n in AdventurerManager.active(p):
		n.status = "job"
		n.job = {"kind": "job", "location": LocationManager.get_ids()[0], "floor": 1, "ends": 99999}
	var mk = func(traits: Array, rap := 0) -> Dictionary:
		var n = AdventurerManager._add(p, AdventurerManager.generate(p, [6, 6]))
		n.traits = traits
		n.status = "idle"
		n.memories = []
		n.rapport = rap
		return n
	var day = WorldClock.day(p)
	var warm = mk.call(["cheerful"], 40)
	var cold = mk.call(["aloof"], 40)
	check(SocialLife.approach_chance(p, warm) > SocialLife.approach_chance(p, cold) * 2, "the cheerful come over far more than the aloof (%.2f vs %.2f)" % [SocialLife.approach_chance(p, warm), SocialLife.approach_chance(p, cold)])
	# a gift: you get the item, they're pleased, you owe them
	var e = SocialLife.add_approach(p, warm, "gift", day)
	check(SocialLife.pending(p).has(e) and String(e.get("item", "")) != "", "a gift approach waits in the Tavern (%s)" % e.get("item", ""))
	var sc = SocialLife.scene(p, e)
	check(sc.choices.size() == 3 and String(sc.text).contains(warm.name), "the gift scene names them and offers three answers")
	var r0 = int(warm.rapport)
	var items0 = p.inventory.items.size()
	var res = SocialLife.respond(p, e, "give_back")
	check(int(warm.rapport) > r0 and p.inventory.items.size() >= items0 and int(res.gift_to) == int(warm.id) and not SocialLife.pending(p).has(e), "accepting a gift: rapport up, the item is yours, and you can give one back")
	p.inventory.add_item(ItemManager.get_item("health_potion"), 1)
	var key = p.inventory.items.keys().filter(func(k): return not p.equipment.values().has(p.inventory.items[k].item))[0]
	var g = AdventurerManager.gift(p, int(warm.id), key)
	check(g.ok and String(g.reason).contains("returned the favour") and int(warm.owes_you) == 1, "giving back within a week returns the favour, and now they owe you")
	check(SocialLife.pick_kind(p, warm, day) != "", "someone who owes you has something to come over for")
	# a drink: buying the next round costs a round
	var e2 = SocialLife.add_approach(p, cold, "drink", day)
	p.currency.add(AdventurerManager.drink_price(p) * 3)
	var m0 = p.currency.copper
	SocialLife.respond(p, e2, "return")
	check(p.currency.copper == m0 - AdventurerManager.drink_price(p) and int(cold.drank_day) == day, "buying the next round costs one and counts as your drink")
	# NPC acts: a favour owed gets repaid
	var a = mk.call(["kind"])
	var b = mk.call(["loyal"])
	RelationsManager.change(p, a, b, 10, day)
	RelationsManager.set_owes(p, a, b, true)
	check(RelationsManager.owes(p, a, b) and SocialLife._target(p, a, [a, b, warm, cold]) == b, "whoever owes a favour seeks out their creditor")
	for n in AdventurerManager.active(p):
		if not n in [a, b]:
			n.status = "job"
	var before = RelationsManager.affinity(p, a, b)
	for i in range(6):
		SocialLife._npc_acts(p, day)
	check(RelationsManager.affinity(p, a, b) > before and TemperamentManager.talk(p, 30).any(func(l): return String(l.text).contains(TemperamentManager._first(a)) or String(l.text).contains(TemperamentManager._first(b))), "adventurers buy each other rounds (Tavern talk)")
	# clans: a leader and two friends found one
	var lead = mk.call(["honorable"], 50)
	var f1 = mk.call(["loyal"], 30)
	var f2 = mk.call(["kind"], 30)
	RelationsManager.change(p, lead, f1, 50, day)
	RelationsManager.change(p, lead, f2, 50, day)
	for i in range(40):
		if not Clans.clan_of(p, lead).is_empty():
			break
		Clans._found(p, day)
	var c = Clans.clan_of(p, lead)
	check(not c.is_empty() and int(c.leader) == int(lead.id) and Clans.clan_of(p, f1) == c and Clans.clan_of(p, f2) == c, "a leader with friends founds a clan (%s)" % c.get("name", "-"))
	check(Clans.describe(p, f1).contains(String(c.get("name", "?"))) and Clans.overview(p, c).contains(lead.name), "the Tavern shows the clan")
	var fee0 = PartyManager.hire_fee(p, f1)
	Clans.join(p, c)
	check(Clans.same_clan_as_player(p, f1) and PartyManager.hire_fee(p, f1) < fee0, "joining a clan: clan-mates hire cheaper (%d -> %d)" % [fee0, PartyManager.hire_fee(p, f1)])
	var rf = int(f1.rapport)
	Clans.leave(p)
	check(Clans.player_clan(p).is_empty() and int(f1.rapport) < rf, "leaving costs rapport with its members")
	# the leader goes: someone steps up; down to one member, it dissolves
	lead.status = "dead"
	Clans._tidy(p, day)
	check(int(c.leader) in [int(f1.id), int(f2.id)], "a new leader steps up")
	f2.status = "dead"
	Clans._tidy(p, day)
	check(not Clans.all(p).has(c), "a clan of one dissolves")
	_clan_leadership_checks(p, mk, day)
	_favour_checks(p, mk, day)
	_reputation_checks(p, mk, day)
	_clan_hall_checks(p, mk, day)
	_mentoring_checks(p, mk, day)
	_town_standing_checks(p, mk, day)
	_outlaw_checks(p, mk, day)
	_npc_outlaw_checks(p, mk, day)
	_underworld_checks(p, mk, day)
	_morale_checks(p, mk, day)
	_class_bond_checks(p, mk, day)
	_aftermath_checks(p, mk, day)
	_shadow_checks(p, mk, day)
	_bribe_checks(p, mk)
	_town_market_checks()
	_crafter_trade_checks()
	_companion_kit_checks()
	_loadout_arts_checks()
	p.town_state.erase("approaches")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)

## Leader and Sub Leader, your own clan, clan battles in the field (Clans.gd)
func _clan_leadership_checks(p: CharacterData, mk: Callable, day: int) -> void:
	# an NPC clan: the Sub Leader runs things while the leader is away
	var lead = mk.call(["ambitious"], 0)
	var s1 = mk.call(["loyal"], 0)
	var s2 = mk.call(["kind"], 0)
	RelationsManager.change(p, lead, s1, 60, day)
	RelationsManager.change(p, lead, s2, 45, day)
	for i in range(60):
		if not Clans.clan_of(p, lead).is_empty():
			break
		Clans._found(p, day)
	var nc = Clans.clan_of(p, lead)
	check(int(nc.get("sub", -1)) == int(s1.id), "a new clan names a Sub Leader (the leader's closest friend)")
	check(Clans.acting(p, nc) == "leader", "the leader handles clan business when in town")
	lead.status = "job"
	check(Clans.acting(p, nc) == "sub" and Clans.overview(p, nc).contains("handling clan business"), "away on a Guild request: the Sub Leader takes over")
	s1.status = "job"
	check(Clans.acting(p, nc) == "", "both away: clan business waits")
	lead.status = "idle"
	s1.status = "idle"
	# your own clan: rank D or better, a fee, friends to found it with
	p.town_state.erase("clan")
	var f1 = mk.call(["loyal"], 60)
	var f2 = mk.call(["cheerful"], 50)
	check(Clans.why_not_found(p).contains("Rank"), "founding a clan needs rank %s+ (%s)" % [Clans._pc().get("found_min_rank", "D"), Clans.why_not_found(p)])
	RankManager.promote(p, String(Clans._pc().get("found_min_rank", "D")))
	p.currency.add(int(Clans._pc().get("found_cost", 5000)) * 2)
	var money = p.currency.copper
	var r = Clans.found(p, "The Test Lantern", "We test.")
	var pc = Clans.player_clan(p)
	check(r.ok and Clans.you_lead(p) and int(f1.id) in pc.members and int(f2.id) in pc.members and p.currency.copper == money - int(Clans._pc().get("found_cost", 5000)), "you found a clan with your friends and lead it (%s)" % r.reason)
	check(int(pc.sub) == int(f1.id) and Clans.overview(p, pc).contains("(you)"), "your closest friend becomes Sub Leader")
	check(Clans.found(p, "Another", "").ok == false, "one clan at a time")
	# invite: rapport decides
	var guest = mk.call(["loyal"], 60)
	var cold = mk.call(["aloof"], -10)
	check(Clans.invite_chance(guest) > 0.8 and Clans.invite_chance(cold) == 0.0, "a friend will likely join; a stranger won't (%.2f / %.2f)" % [Clans.invite_chance(guest), Clans.invite_chance(cold)])
	for i in range(20):
		if Clans.same_clan_as_player(p, guest):
			break
		guest.erase("clan_asked")
		Clans.invite(p, guest)
	check(Clans.same_clan_as_player(p, guest), "an invited friend joins your clan")
	check(Clans.appoint_sub(p, guest) != "" and int(pc.sub) == int(guest.id), "you appoint the Sub Leader")
	# day-to-day while you're away: the Sub Leader takes in a member's friend
	pc.members = pc.members.filter(func(id): return int(id) in [int(f1.id), int(f2.id), int(guest.id)])   # make room
	var newbie = mk.call(["cheerful"], 10)
	RelationsManager.change(p, f1, newbie, 50, day)
	p.set_meta("away_on_expedition", true)
	for i in range(30):
		if Clans.same_clan_as_player(p, newbie):
			break
		Clans._recruit(p, day)
	p.remove_meta("away_on_expedition")
	check(Clans.same_clan_as_player(p, newbie) and pc.log.any(func(e): return String(e.text).contains("While you were away")), "while you're away, your Sub Leader welcomes new members")
	# in town, a would-be member asks you
	var asker = mk.call(["kind"], 10)
	RelationsManager.change(p, f2, asker, 50, day)
	p.town_state["approaches"] = []
	for i in range(30):
		if p.town_state.approaches.any(func(e): return String(e.kind) == "clan_join"):
			break
		Clans._recruit(p, day)
	var ask = p.town_state.approaches.filter(func(e): return String(e.kind) == "clan_join")
	check(not ask.is_empty() and SocialLife.scene(p, ask[0]).choices.size() == 2, "in town, someone asks you to let them join")
	if not ask.is_empty():
		SocialLife.respond(p, ask[0], "accept")
	check(Clans.same_clan_as_player(p, asker), "welcoming them adds them to the clan")
	# challenge: never in town - it waits for your next expedition
	var cr = Clans.challenge(p, nc)
	check(cr.ok and not Clans.challenge_pending(p).is_empty() and int(pc.rival) == int(nc.id), "you challenge a clan; they become rivals")
	for m in Clans.members(p, nc):
		m.status = "idle"
	var enc = EncounterManager.roll({"player_character": p, "current_wave": 2, "is_boss_fight": false})
	check(String(enc.get("type", "")) == "clan_battle" and int(enc.get("clan", -1)) == int(nc.id), "the set battle comes on the next expedition's first eligible wave")
	var g0 = int(pc.get("glory", 0))
	var foes = Clans.battle_candidates(p).slice(0, 2)
	Clans.on_field_battle(p, int(nc.id), "won", foes)
	check(int(pc.glory) > g0 and foes.all(func(f): return String(f.status) == "injured") and Clans.challenge_pending(p).is_empty(), "winning: glory for your clan, their fighters hurt")
	# NPC clans fight each other in the field
	for f in foes:
		f.status = "idle"
	Clans.hand_over(p)
	check(not Clans.you_lead(p) and int(pc.leader) == int(guest.id) and Clans.same_clan_as_player(p, f1), "handing over: your Sub Leader leads, you stay a member")
	pc.rival = int(nc.id)
	nc.rival = int(pc.id)
	p.town_state.erase("clan")
	var gl = int(pc.glory) + int(nc.glory)
	for i in range(40):
		Clans._battles(p, day)
		if int(pc.glory) + int(nc.glory) != gl:
			break
	check(int(pc.glory) + int(nc.glory) != gl and WorldClock.get_news(p).any(func(n): return String(n.get("text", "")).contains("beyond the reach of town law")), "rival clans clash in the field, never in town")

## Adventurers asking you favours (Favours.gd)
func _favour_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state["favours"] = []
	p.town_state["approaches"] = []
	var stranger = mk.call(["kind"], 0)
	check(not Favours.can_ask(p, stranger), "strangers don't ask you favours")
	# a loan: repaid with interest by an honourable borrower
	var b = mk.call(["honorable"], 30)
	var e = SocialLife.add_approach(p, b, "favour", day, {})
	check(not e.is_empty() and e.has("favour"), "a friend comes asking a favour (%s)" % e.get("favour", "-"))
	p.town_state.approaches.erase(e)
	p.currency.add(100000)
	var le = {"npc": int(b.id), "kind": "favour", "day": day}
	le.merge({"favour": "loan", "due": day + 3, "amount": 300})
	p.town_state.approaches.append(le)
	var sc = SocialLife.scene(p, le)
	check(sc.title.contains("favour") and sc.choices.size() == 2, "the loan scene offers to lend or refuse")
	var m0 = p.currency.copper
	SocialLife.respond(p, le, "accept")
	check(p.currency.copper == m0 - 300 and b.has("loan_owed") and int(b.loan_owed.amount) > 300, "lending: the coin goes, and they owe it back with a little extra")
	b.status = "idle"
	var paid := false
	for i in range(10):
		Favours.daily(p, day + 3 + i * 7)
		if not b.has("loan_owed"):
			paid = true
			break
	check(paid and p.currency.copper > m0 - 300, "an honourable borrower pays you back")
	# pressing a late borrower
	var deb = mk.call(["cowardly"], 30)
	deb["loan_owed"] = {"amount": 400, "due": day, "tries": 0}
	check(Favours.why_not_press(p, deb).contains("late"), "you can't press a borrower before they're late")
	deb.loan_owed.tries = 1
	var gruff = mk.call(["cruel"], 30)
	check(Favours.press_chance(p, deb) > Favours.press_chance(p, gruff) * 2, "the cowardly pay up when pressed far more than the cruel (%.2f / %.2f)" % [Favours.press_chance(p, deb), Favours.press_chance(p, gruff)])
	var m2 = p.currency.copper
	var pr = Favours.press(p, deb)
	check(pr.ok and (p.currency.copper > m2 or int(deb.rapport) < 30), "pressing: they pay (or part of it), or it costs rapport (%s)" % pr.reason)
	check(Favours.why_not_press(p, deb) != "", "and you can't press again right away")
	deb["loan_owed"] = {"amount": 400, "due": day, "tries": 1}
	var rd = int(deb.rapport)
	check(Favours.forgive(p, deb).ok and not deb.has("loan_owed") and int(deb.rapport) > rd, "forgiving a debt makes them grateful")
	var asker = mk.call(["cheerful"], 30)
	var ie = {"npc": int(asker.id), "kind": "favour", "day": day, "favour": "item", "due": day + 5, "item": "health_potion"}
	p.town_state.approaches.append(ie)
	SocialLife.respond(p, ie, "accept")
	check(not Favours.of_npc(p, asker).is_empty() and Favours.describe(p, asker).contains("You promised"), "a promise shows on their Tavern page")
	p.inventory.add_item(ItemManager.get_item("health_potion"), 1)
	var r0 = int(asker.rapport)
	var m1 = p.currency.copper
	var h = Favours.hand_over(p, asker)
	check(h.ok and int(asker.rapport) > r0 and p.currency.copper > m1 and Favours.of_npc(p, asker).is_empty(), "handing it over: rapport, and they pay you back")
	# a broken promise
	var ie2 = {"npc": int(asker.id), "kind": "favour", "day": day, "favour": "item", "due": day + 1, "item": "health_potion"}
	p.town_state.approaches.append(ie2)
	SocialLife.respond(p, ie2, "accept")
	var r1 = int(asker.rapport)
	Favours.daily(p, day + 2)
	check(int(asker.rapport) < r1 and Favours.of_npc(p, asker).is_empty(), "a broken promise costs rapport")
	# search: an expedition to their friend's location finds them
	var friend = mk.call(["loyal"], 0)
	friend.status = "job"
	friend.job = {"kind": "job", "location": LocationManager.get_ids()[0], "floor": 1, "ends": day + 20}
	var worried = mk.call(["kind"], 30)
	RelationsManager.change(p, worried, friend, 60, day)
	var se = SocialLife.add_approach(p, worried, "favour", day, {})
	for i in range(30):
		if String(se.get("favour", "")) == "search":
			break
		p.town_state.approaches.erase(se)
		se = SocialLife.add_approach(p, worried, "favour", day, {})
	check(String(se.get("favour", "")) == "search" and String(se.location) == String(friend.job.location), "a worried friend asks you to look for someone out on a job")
	SocialLife.respond(p, se, "accept")
	var rf = int(friend.rapport)
	var lines = Favours.on_expedition(p, String(friend.job.location))
	check(lines.size() == 1 and int(friend.rapport) > rf and Favours.of_npc(p, worried).is_empty(), "an expedition there finds them: both are grateful")
	# word with a rival
	var x = mk.call(["kind"], 30)
	var y = mk.call(["aloof"], 90)
	RelationsManager.change(p, x, y, -50, day)
	var we = {"npc": int(x.id), "kind": "favour", "day": day, "favour": "word", "due": day + 3, "rival": int(y.id)}
	check(Favours.word_chance(p, we) > 0.7, "a word goes better if the rival likes you (%.2f)" % Favours.word_chance(p, we))
	var a0 = RelationsManager.affinity(p, x, y)
	var yr = int(y.rapport)
	p.town_state.approaches.append(we)
	SocialLife.respond(p, we, "accept")
	check(RelationsManager.affinity(p, x, y) > a0 or int(y.rapport) < yr, "having a word: the feud softens, or the rival resents you")
	p.town_state["favours"] = []
	p.town_state["approaches"] = []

## Your name in town (Reputation.gd)
func _reputation_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state["reputation"] = {}
	check(Reputation.summary(p) == "", "nobody talks about a newcomer")
	var n = mk.call(["kind"], 30)
	var others = AdventurerManager.active(p).filter(func(o): return int(o.id) != int(n.id) and int(o.rapport) < 95)
	var tot := func(): return others.reduce(func(acc, o): return acc + int(o.rapport), 0)
	var r0: int = tot.call()
	for i in range(3):
		Reputation.deed(p, "kept_promise", n)
	check(Reputation.score(p, "word") >= 10 and Reputation.summary(p).contains("keep your word"), "keeping promises: people say you keep your word (%s)" % Reputation.summary(p))
	check(Reputation.hearers(p, n).size() > 0 and int(tot.call()) > r0, "others hear of it and warm to you (%d -> %d)" % [r0, int(tot.call())])
	check(Reputation.favour_weight(p) > 1.0, "someone who keeps their word is asked more favours")
	check(Reputation.first_impression(p) > 0, "newcomers have heard good things (+%d)" % Reputation.first_impression(p))
	var chill = mk.call(["kind"], 30)
	var cr = int(chill.rapport)
	for i in range(4):
		Reputation.deed(p, "hounded", chill)
	check(Reputation.is_hard(p) and Reputation.summary(p).contains("hound debtors"), "hounding debtors gets you a hard name")
	check(Reputation.press_bonus(p) > 0.0 and Reputation.repay_mult(p) > 1.0, "a hard name: debtors pay up more readily")
	for i in range(40):
		Reputation.weekly(p)
	check(Reputation.summary(p) == "", "a name fades if you stop earning it")
	p.town_state["reputation"] = {}

## Clan jobs and clan halls (ClanHall.gd)
func _clan_hall_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state.erase("clan")
	var a = mk.call(["loyal"], 70)
	var b = mk.call(["kind"], 65)
	var x = mk.call(["cheerful"], 60)
	for n in [a, b, x]:
		n.level = 10
	p.currency.add(50000)
	var r = Clans.found(p, "The Hall Testers", "We build.")
	var c = Clans.player_clan(p)
	check(r.ok and Clans.you_lead(p), "a fresh clan to test halls (%s)" % r.reason)
	var keep_ids = [int(a.id), int(b.id), int(x.id)]
	for m in Clans.members(p, c):
		if not int(m.id) in keep_ids:
			Clans._leave(p, c, m, day)
	for n in [a, b, x]:
		if not int(n.id) in c.members:
			Clans._join(p, c, n, day)
		n.status = "idle"
		n["back_day"] = day - 2
	Clans._set_sub(p, c, a, day, false)
	WorldClock.state(p).day = day
	check(ClanHall.why_not_send(p) == "", "the Leader can send a clan team (%s)" % ClanHall.why_not_send(p))
	var loc = String(LocationManager.get_ids()[0])
	var sr = ClanHall.send_team(p, loc)
	var out = ClanHall.on_job(p, c)
	check(sr.ok and out.size() >= 2 and out.all(func(m): return String(m.status) == "job" and int(m.job.clan) == int(c.id)), "a team of 2-3 goes out on a clan job (%s)" % sr.reason)
	check(ClanHall.describe(p, c).contains("Team out"), "the clan page shows the team out")
	check(ClanHall.why_not_send(p) != "", "one team at a time, and a few days between")
	var g0 = int(c.get("glory", 0))
	var cap = out.filter(func(m): return not m.job.has("lead"))[0]
	var mem = AdventurerManager.job_members(p, cap)
	var gl = ClanHall.on_job_done(p, int(c.id), mem, true, 3, "job", "Test")
	check(gl > 0 and int(c.glory) == g0 + gl and int(c.get("treasury", 0)) > 0, "a clan job done: glory and coin for the treasury")
	for m in mem:
		m.status = "idle"
		m.job = {}
	# the Sub Leader sends teams while you're away
	c["last_job"] = -99
	ClanHall._jc()["weekly_chance"] = 1.0
	p.set_meta("away_on_expedition", true)
	for n in [a, b, x]:
		n.status = "idle"
		n["back_day"] = day - 2
	ClanHall.weekly(p, day)
	p.remove_meta("away_on_expedition")
	ClanHall._jc()["weekly_chance"] = 0.6
	check(not ClanHall.on_job(p, c).is_empty() and c.log.any(func(e): return String(e.text).contains("While you were away")), "while you're away, the Sub Leader sends a team")
	for m in ClanHall.on_job(p, c):
		m.status = "idle"
		m.job = {}
	# rank
	c.glory = 70
	check(ClanHall.rank(c).get("name", "") == "Respected" and Clans.hire_discount(p, a) > float(Clans._pc().get("hire_discount", 0.5)), "glory raises the clan's rank; rank perks (cheaper clan-mate hires)")
	# hall: build, stash, board
	check(ClanHall.stash_room(c) == 0 and not ClanHall.deposit(p, "x").ok, "no hall, no stash")
	var hb = ClanHall.build(p)
	check(hb.ok and ClanHall.has_hall(c) and ClanHall.stash_room(c) > 0, "the Leader builds a hall (%s)" % hb.reason)
	p.inventory.add_item(ItemManager.get_item("health_potion"), 2)
	var key = ""
	for k in p.inventory.items:
		if String(p.inventory.items[k].item.id) == "health_potion":
			key = k
	var q0 = p.inventory.get_quantity("health_potion")
	check(ClanHall.deposit(p, key).ok and int(ClanHall.stash(c).get("health_potion", 0)) == 1 and p.inventory.get_quantity("health_potion") == q0 - 1, "leave a potion in the clan stash")
	check(ClanHall.withdraw(p, "health_potion").ok and p.inventory.get_quantity("health_potion") == q0, "and take it back out")
	c.board = [{"by": int(b.id), "item": "health_potion", "due": day + 5, "day": day}]
	var rb = int(b.rapport)
	var gb = int(c.glory)
	var fr = ClanHall.fill(p, c.board[0])
	check(fr.ok and c.board.is_empty() and int(b.rapport) > rb and int(c.glory) > gb, "filling a notice-board request: glory and rapport (%s)" % fr.reason)
	ClanHall._bd()["post_chance"] = 1.0
	ClanHall.daily(p, day)
	ClanHall._bd()["post_chance"] = 0.12
	check(c.board.size() == 1, "members post what they need on the board")
	c.treasury = 500
	var tr = int(c.get("treasury", 0))
	var m0 = p.currency.copper
	check(ClanHall.take_treasury(p).ok and p.currency.copper == m0 + tr and int(c.treasury) == 0, "the Leader draws on the treasury")
	Clans.disband(p)

## Taking an apprentice (Mentoring.gd)
func _mentoring_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state.erase("apprentice")
	var kid = mk.call(["kind"], 30)
	kid.rank = "F"
	kid.cls = p.character_class
	kid.level = 3
	var rk0 = String(RankManager.get_rank(p))
	RankManager.promote(p, "D")
	check(Mentoring.why_not(p, kid).contains("rank"), "you need rank C to take an apprentice (%s)" % Mentoring.why_not(p, kid))
	RankManager.promote(p, "C")
	var r = Mentoring.take(p, kid)
	check(r.ok and Mentoring.is_apprentice(p, kid), "a friend a rank or more below you becomes your apprentice (%s)" % r.reason)
	check(Mentoring.why_not(p, mk.call(["kind"], 30)).contains("already"), "one apprentice at a time")
	var xp0 = int(kid.level) * 100000 + int(kid.xp)
	var lesson = Mentoring.weekly(p, day)
	check(lesson.contains("teaching") and int(kid.level) * 100000 + int(kid.xp) > xp0, "a weekly lesson: they learn from you")
	check(Mentoring.xp_mult(p, kid) > 1.0, "apprentices learn faster on their own jobs")
	if p.talents:
		var br = ""
		for sid in NpcBuilds.styles(String(kid.cls)):
			br = String(NpcBuilds.styles(String(kid.cls))[sid].get("branch", ""))
		p.talents.main_branch = br
	for i in range(3):
		Mentoring.weekly(p, day + 7 * (i + 1))
	check(String(kid.get("style", "")) != "" and String(NpcBuilds.style(kid).get("branch", "")) == String(p.talents.main_branch) if p.talents else true, "a same-class apprentice takes up your way of fighting (%s)" % NpcBuilds.style_name(kid))
	kid.traits = ["ambitious"]
	Mentoring.cfg()["rival_chance"] = 1.0
	var rr = int(kid.rapport)
	for i in range(10):
		if not Mentoring.is_apprentice(p, kid):
			break
		Mentoring.weekly(p, day + 7 * (i + 5))
	Mentoring.cfg()["rival_chance"] = 0.6
	check(Mentoring.is_student(kid) and not Mentoring.is_apprentice(p, kid) and int(kid.rapport) > rr, "after enough lessons they graduate")
	check(MemoryManager.about_of(kid, "you").any(func(m): return m.kind == "taught_me" and m.core), "they never forget who taught them")
	check(kid.get("surpass", false) and Mentoring.describe(p, kid).contains("surpass"), "an ambitious graduate swears to surpass you")
	check(Mentoring.invite_bonus(kid) > 0.0 and Mentoring.sub_bonus(kid) > 0, "former apprentices lean your way (clan invites, Sub Leader)")
	var k2 = mk.call(["kind"], 30)
	k2.rank = "F"
	Mentoring.take(p, k2)
	var r2 = int(k2.rapport)
	check(Mentoring.release(p).ok and not Mentoring.is_apprentice(p, k2) and int(k2.rapport) < r2, "letting an apprentice go hurts")
	GuildManager.state(p)["rank"] = rk0

## Town standing, townsfolk and town law (TownStanding.gd)
func _town_standing_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state.erase("town")
	p.town_state["reputation"] = {}
	var s0 = TownStanding.standing(p)
	var price0 = ShopManager.consumables_for_sale(p)
	Reputation.scores(p).word = 60.0
	Reputation.scores(p).generosity = 60.0
	TownStanding.st(p).help = 20.0
	check(TownStanding.standing(p) > s0 and TownStanding.price_mult(p) < 1.0, "a good name and help raise your standing: cheaper prices (%s, %d)" % [TownStanding.tier_name(p), TownStanding.standing(p)])
	var price1 = ShopManager.consumables_for_sale(p)
	check(price0.is_empty() or int(price1[0].price) < int(price0[0].price) or int(price0[0].price) <= 2, "the shop charges you less")
	check(ShopManager._standing(p, 100, "bazaar") == 100, "the Wandering Bazaar keeps its own prices")
	check(TownStanding.greet(p, "shop").contains(String(TownStanding.keeper("shop").name)), "the shopkeeper greets you by name and standing")
	var tips0 = RumorManager.list(p).size()
	TownStanding.weekly(p, day)
	check(not bool(TownStanding.tier(p).get("tip", false)) or RumorManager.list(p).size() > tips0, "the innkeeper tips off a respected adventurer")
	# requests
	TownStanding.requests(p).clear()
	TownStanding.requests(p).append({"who": "the miller's boy", "item": "health_potion", "qty": 1, "due": day + 5, "line": 0})
	p.inventory.add_item(ItemManager.get_item("health_potion"), 1)
	var h0 = float(TownStanding.st(p).help)
	var m0 = p.currency.copper
	var fr = TownStanding.fill(p, TownStanding.requests(p)[0])
	check(fr.ok and p.currency.copper > m0 and float(TownStanding.st(p).help) > h0 and TownStanding.requests(p).is_empty(), "a town request filled: paid, and the town remembers (%s)" % fr.reason)
	# the law
	Reputation.scores(p).word = 0.0
	Reputation.scores(p).generosity = 0.0
	TownStanding.st(p).help = 0.0
	for i in range(3):
		TownStanding.disturb(p, "hounded")
	check(TownStanding.standing(p) < s0, "trouble in town lowers your standing")
	TownStanding.weekly(p, day)
	var f = TownStanding.fine(p)
	check(not f.is_empty() and int(f.amount) > 0 and WorldClock.get_news(p).any(func(n): return String(n.get("text", "")).contains("fined")), "enough trouble and the Guild clerk fines you")
	var dm = int(GuildManager.state(p).get("demerits", 0))
	TownStanding.weekly(p, int(f.due) + 1)
	WorldClock.state(p).day = int(f.due) + 1
	check(int(GuildManager.state(p).demerits) == dm + 1 and TownStanding.fine_overdue(p), "an unpaid fine: a Guild demerit")
	p.currency.add(int(f.amount))
	check(TownStanding.pay_fine(p).ok and TownStanding.fine(p).is_empty(), "paying the fine clears it")
	GuildManager.state(p).demerits = dm
	WorldClock.state(p).day = day
	p.town_state.erase("town")

## Crime and the law (Outlaw.gd)
func _outlaw_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state.erase("outlaw")
	check(Outlaw.tier_name(p) == "Clean" and not Outlaw.has_criminal_past(p), "a clean record to start")
	var mark = mk.call(["cheerful"], 10)
	var wary = mk.call(["cautious"], 10)
	check(Outlaw.pickpocket_chance(p, mark) > Outlaw.pickpocket_chance(p, wary), "the cautious are harder to rob (%.2f / %.2f)" % [Outlaw.pickpocket_chance(p, mark), Outlaw.pickpocket_chance(p, wary)])
	# force a clean lift
	var k = Outlaw._cr("pickpocket")
	k["base"] = 5.0
	var m0 = p.currency.copper
	var r = Outlaw.pickpocket(p, mark)
	for i in range(5):   # the odds cap at 95%: a caught try, another mark
		if r.ok:
			break
		mark = mk.call(["cheerful"], 10)
		m0 = p.currency.copper
		r = Outlaw.pickpocket(p, mark)
	check(r.ok and p.currency.copper > m0 and Outlaw.has_criminal_past(p), "a clean lift: their coin is yours (%s)" % r.reason)
	check(Outlaw.why_not_pickpocket(p, mark) != "", "not the same mark twice in a row")
	# force a failure
	k["base"] = -5.0
	Outlaw.cfg()["arrest_chance"]["Clean"] = 1.0
	Outlaw.cfg()["arrest_chance"]["Suspected"] = 1.0
	var mark2 = mk.call(["kind"], 10)
	var r0 = int(mark2.rapport)
	var r2 = Outlaw.pickpocket(p, mark2)
	check(int(mark2.rapport) < r0 and Outlaw.notoriety(p) > 0.0 and r2.arrested, "caught red-handed: they hate you, notoriety, and the watch (%s)" % r2.reason)
	k["base"] = 0.5
	Outlaw.cfg()["arrest_chance"]["Clean"] = 0.2
	Outlaw.cfg()["arrest_chance"]["Suspected"] = 0.35
	var a = Outlaw.pending_arrest(p)
	check(int(a.fine) > 0 and int(a.bribe) < int(a.fine) and int(a.days) >= 2, "arrest terms: a fine, a cheaper bribe, or days in the cells")
	p.currency.add(int(a.fine))
	var n0 = Outlaw.notoriety(p)
	var line = Outlaw.resolve_arrest(p, "pay")
	check(line.contains("fine") and Outlaw.notoriety(p) < n0 and Outlaw.pending_arrest(p).is_empty(), "paying the fine eases your record")
	for n in AdventurerManager.active(p):   # earlier fixtures leave a few "on a job" with no job
		if String(n.status) == "job" and not n.get("job", {}).has("ends"):
			n.status = "idle"
	Outlaw.st(p)["arrest"] = Outlaw.arrest_terms(p, "a test")
	var d0 = WorldClock.day(p)
	Outlaw.resolve_arrest(p, "serve")
	check(WorldClock.day(p) > d0, "serving time: the days pass (day %d -> %d)" % [d0, WorldClock.day(p)])
	WorldClock.state(p).day = day
	# witnesses
	var hon = mk.call(["honorable"], 0)
	var cru = mk.call(["cruel"], 0)
	for n in AdventurerManager.active(p):
		if n != hon and n != cru and AdventurerManager.in_town(n):
			n["_was"] = String(n.status)
			n.status = "job"
	var nb = Outlaw.notoriety(p)
	var cr0 = int(cru.rapport)
	Outlaw._witnessed(p, mark, "pickpocket", true)
	check(Outlaw.notoriety(p) > nb and int(cru.rapport) > cr0, "witnesses: the honourable report you, the cruel approve")
	for n in AdventurerManager.active(p):
		if n.has("_was"):
			n.status = n["_was"]
			n.erase("_was")
	# extortion
	var weak = mk.call(["cowardly"], 0)
	weak.rank = "F"
	weak["loan_owed"] = {"amount": 200, "due": day, "tries": 1}
	check(Outlaw.why_not_extort(p, weak) == "" and Outlaw.extort_chance(p, weak) > 0.6, "a cowardly debtor is easy to lean on (%.2f)" % Outlaw.extort_chance(p, weak))
	Outlaw._cr("extort")["base"] = 5.0
	var m1 = p.currency.copper
	var er = Outlaw.extort(p, weak)
	for i in range(5):   # the odds cap at 95%: a failed try, another debtor
		if er.ok:
			break
		weak = mk.call(["cowardly"], 0)
		weak.rank = "F"
		weak["loan_owed"] = {"amount": 200, "due": day, "tries": 1}
		m1 = p.currency.copper
		er = Outlaw.extort(p, weak)
	Outlaw._cr("extort")["base"] = 0.5
	check(er.ok and p.currency.copper >= m1 + 200 and not weak.has("loan_owed") and int(weak.rapport) < 0, "extortion: the debt and more, and they hate you (%s)" % er.reason)
	# shoplifting
	var v = ShopManager.vendor(p, "shop")
	var id = String(v.get("left", {}).keys()[0]) if not v.get("left", {}).is_empty() else ""
	if id != "":
		Outlaw._cr("shoplift")["base"] = 5.0
		var q0 = p.inventory.get_quantity(id)
		var sr = Outlaw.shoplift(p, "shop", id)
		check(sr.ok and p.inventory.get_quantity(id) > q0 and int(Outlaw.st(p).hot.get(id, 0)) > 0, "shoplifting: it's yours, and it's hot (%s)" % sr.reason)
		Outlaw._cr("shoplift")["base"] = -5.0
		var sr2 = Outlaw.shoplift(p, "shop", id)
		Outlaw._cr("shoplift")["base"] = 0.45
		check(Outlaw.banned(p, "shop") and not Outlaw.shoplift(p, "shop", id).ok, "caught shoplifting: banned from the shop (%s)" % sr2.reason)
		Outlaw.st(p).erase("arrest")
		Outlaw.st(p).bans = {}
		var f0 = p.currency.copper
		check(Outlaw.hot_value(p) > 0 and Outlaw.fence_all(p).ok and p.currency.copper > f0 and Outlaw.st(p).hot.is_empty(), "the fence buys your hot goods")
	# notoriety, the fence's favour, and hunters
	Outlaw.st(p).notoriety = 45.0
	check(Outlaw.is_wanted(p) and Outlaw.describe(p).contains("Wanted"), "enough crime and you're Wanted (Guild page)")
	p.currency.add(Outlaw.quiet_cost(p))
	check(Outlaw.quiet(p).ok and Outlaw.notoriety(p) < 45.0, "the fence quiets the watch, for a price")
	var hunter = mk.call(["honorable"], 0)
	hunter.level = p.level + 2
	hunter.status = "idle"
	check(Outlaw.hunters(p).has(hunter), "bounty hunters come for the Wanted")
	var enc = EncounterManager.roll({"player_character": p, "current_wave": 2, "is_boss_fight": false}, "bounty_hunter")
	check(String(enc.get("type", "")) == "bounty_hunter", "a bounty hunter encounter rolls on an expedition")
	p.currency.add(5000)
	var m2 = p.currency.copper
	var nh = Outlaw.notoriety(p)
	Outlaw.on_hunt(p, "surrender", [hunter])
	check(p.currency.copper < m2 and Outlaw.notoriety(p) < nh, "surrendering: the fine is taken, your record eased")
	for i in range(30):
		Outlaw.weekly(p)
	check(Outlaw.tier_name(p) == "Clean", "notoriety fades if you lie low")
	p.town_state.erase("outlaw")

## NPC outlaws and Guild warrants (Outlaw.gd)
func _npc_outlaw_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state.erase("outlaw")
	var crook = mk.call(["greedy"], 0)
	crook["crook"] = true
	var saint = mk.call(["honorable", "greedy"], 0)
	check(Outlaw.is_crook(crook) and not Outlaw.is_crook_type(saint), "the greedy and cruel may turn crook - never the honourable")
	var nc = Outlaw._nc()
	nc["crime_chance"] = 1.0
	nc["notice_chance"] = 1.0
	nc["kinds"] = {"rob_npc": 1}
	for n in AdventurerManager.active(p):
		if n != crook and Outlaw.is_crook(n):
			n["_t"] = n.traits
			n.traits = ["kind"]
	for i in range(4):
		Outlaw.npc_daily(p, day)
	check(not Outlaw.warrant_for(p, crook).is_empty() and WorldClock.get_news(p).any(func(x): return String(x.get("text", "")).contains("warrant for %s" % crook.name)), "noticed crimes: the Guild posts a warrant (%d notoriety)" % int(Outlaw.npc_notoriety(crook)))
	nc["kinds"] = {"rob_you": 1}
	nc["you_notice_base"] = 5.0
	p.currency.add(10000)
	var m0 = p.currency.copper
	Outlaw.npc_daily(p, day)
	check(p.currency.copper < m0 and MemoryManager.about_of(p, MemoryManager.key_npc(crook)).any(func(m): return m.kind == "robbed_me"), "a crook lifts your purse - and you saw who")
	nc["crime_chance"] = 0.03
	nc["notice_chance"] = 0.5
	nc["you_notice_base"] = 0.4
	nc["kinds"] = {"rob_npc": 4, "rob_you": 3, "stash": 1}
	for n in AdventurerManager.active(p):
		if n.has("_t"):
			n.traits = n["_t"]
			n.erase("_t")
	check(Outlaw.describe_npc(p, crook).contains("WANTED") and Outlaw.describe_warrants(p).contains(crook.name), "the warrant shows in the Tavern and the Guild")
	crook.status = "job"
	crook.job = {"kind": "job", "location": "the_dungeon", "floor": 1, "ends": day + 5}
	var enc = EncounterManager.roll({"player_character": p, "current_wave": 2, "is_boss_fight": false}, "outlaw")
	check(String(enc.get("type", "")) == "outlaw", "a wanted adventurer turns up on an expedition")
	var r0 = int(crook.rapport)
	var m1 = p.currency.copper
	Outlaw.let_go(p, crook, true)
	check(p.currency.copper > m1 and Outlaw.notoriety(p) > 0.0, "taking their bribe: coin, and a mark on your own record")
	var m2 = p.currency.copper
	var pts = int(GuildManager.state(p).points)
	var line = Outlaw.bring_in(p, crook)
	check(p.currency.copper > m2 and int(GuildManager.state(p).points) > pts and String(crook.status) == "jailed" and Outlaw.warrant_for(p, crook).is_empty(), "bringing them in: the reward, Guild Points, and the cells (%s)" % line)
	check(not AdventurerManager.in_town(crook) and AdventurerManager.status_text(p, crook).contains("cells"), "jailed adventurers are out of circulation")
	AdventurerManager.simulate_day(p, int(crook.jailed_until))
	check(String(crook.status) == "idle", "they're released when their time is up")
	# turning in a friend
	var pal = mk.call(["cruel"], 60)
	pal["crook"] = true
	pal["outlaw_notoriety"] = 30.0
	Outlaw.warrants(p).append({"npc": int(pal.id), "posted": day, "reward": 500})
	nc["turn_in_base"] = 5.0
	var tr = Outlaw.turn_in(p, pal)
	nc["turn_in_base"] = 0.55
	check(tr.ok and String(pal.status) == "jailed" and int(pal.rapport) < 60 and MemoryManager.about_of(pal, "you").any(func(m): return m.kind == "betrayed_me"), "turning in a friend: they go to the cells, and never forgive you")
	pal.status = "idle"
	# honourable adventurers hunt warrants too
	var rogue = mk.call(["cruel"], 0)
	rogue["outlaw_notoriety"] = 40.0
	rogue.level = 1
	Outlaw.warrants(p).append({"npc": int(rogue.id), "posted": day, "reward": 300})
	var cop = mk.call(["honorable"], 0)
	cop.level = 20
	nc["npc_hunt_chance"] = 1.0
	Outlaw.npc_weekly(p, day)
	nc["npc_hunt_chance"] = 0.25
	check(String(rogue.status) == "jailed", "honourable adventurers bring outlaws in on their own")
	rogue.status = "idle"
	p.town_state.erase("outlaw")

## The underworld: standing, contracts, Guild suspension/expulsion, gangs (Underworld.gd)
func _underworld_checks(p: CharacterData, mk: Callable, day: int) -> void:
	p.town_state.erase("outlaw")
	WorldClock.state(p).day = day
	var k = Outlaw._cr("pickpocket")
	var kb = float(k.get("base", 0.3))
	k["base"] = 5.0
	var r1 = {}
	for i in range(6):   # the odds cap below certain: try a few marks
		var m1 = mk.call(["cheerful"], 10)
		m1.status = "idle"
		r1 = Outlaw.pickpocket(p, m1)
		if Underworld.standing(p) > 0.0:
			break
	check(Underworld.standing(p) > 0.0, "a crime that works earns standing in the back rooms (%.0f: %s)" % [Underworld.standing(p), r1.reason])
	check(not Underworld.board_open(p), "the contracts board stays shut to a nobody")
	Underworld.st(p).standing = 20.0
	check(Underworld.board_open(p) and Underworld.tier_name(p) == "Known", "Known: the back room has work for you")
	Underworld.board(p)
	var took := false
	var r := {}
	var paid := 0
	for i in range(6):   # the odds cap below certain: a caught lift fails the contract, so take another
		var target = mk.call(["cheerful"], 10)
		var lift = {"kind": "lift", "uid": 1 + i * 10, "pay": 500, "target": int(target.id), "title": "Lift %s's purse" % target.name}
		Underworld.st(p).contracts.append(lift)
		Underworld.st(p).active.clear()
		took = Underworld.take(p, lift).ok and Underworld.active(p).size() == 1
		var c0 = p.currency.copper
		r = Outlaw.pickpocket(p, target)
		paid = p.currency.copper - c0
		if String(r.get("reason", "")).contains("Contract done"):
			break
	check(took, "take a contract")
	check(Underworld.active(p).is_empty() and paid >= 500 and String(r.reason).contains("Contract done"), "lift the mark: the contract pays (%s)" % r.reason)
	k["base"] = kb
	var loc = String(LocationManager.get_ids()[0])
	var run = {"kind": "run", "uid": 2, "pay": 300, "place": loc, "title": "Run a package"}
	Underworld.st(p).contracts.append(run)
	var n0 = Outlaw.notoriety(p)
	Underworld.take(p, run)
	check(Outlaw.notoriety(p) > n0, "carrying a package draws the watch's eye")
	GuildManager._on_floor_cleared(p, loc, 1)
	check(Underworld.active(p).is_empty(), "the package is delivered when you clear a floor there")
	var lapse = {"kind": "pocket", "uid": 3, "pay": 100, "title": "Walk something out"}
	Underworld.st(p).contracts.append(lapse)
	Underworld.take(p, lapse)
	var s0 = Underworld.standing(p)
	WorldClock.state(p).day = day + 7
	Underworld.board(p)
	check(Underworld.active(p).is_empty() and Underworld.standing(p) < s0 and Underworld.board(p).size() > 0, "an unfinished contract lapses at the week's end; a fresh board goes up")
	# snitching costs you
	var s1 = Underworld.standing(p)
	Underworld.lose(p, "turned_in")
	check(Underworld.standing(p) < s1, "the back room hates a snitch")
	# the Guild
	WorldClock.state(p).day = day
	Outlaw.st(p).notoriety = 0.0
	Outlaw.add_notoriety(p, 65.0)
	check(Underworld.suspended(p) and Underworld.guild_block(p) != "", "Infamous: the Guild suspends you")
	GuildManager.refresh_board(p)
	var gs = GuildManager.state(p)
	var acc = GuildManager.accept(p, int(gs.board[0].uid)) if not gs.board.is_empty() else {"ok": false, "reason": "suspended"}
	check(not acc.ok and RankManager.start_trial(p).ok == false, "suspended: no bounties, no promotion trial (%s)" % acc.reason)
	Underworld.st(p).suspended_until = day   # it ran out
	Outlaw.add_notoriety(p, 5.0)
	check(Underworld.expelled(p), "a second strike within the season: expelled")
	_redemption_checks(p)
	# gangs
	p.town_state.erase("clan")
	var crook = mk.call(["greedy"], 70)
	var saint = mk.call(["honorable"], 70)
	var other = mk.call(["cheerful"], 65)
	for n in [crook, saint, other]:
		n.level = 10
	p.currency.add(50000)
	Clans.found(p, "The Night Crew", "Quietly.")
	var c = Clans.player_clan(p)
	for m in Clans.members(p, c):
		Clans._leave(p, c, m, day)
	for n in [crook, saint, other]:
		Clans._join(p, c, n, day)
	Underworld.st(p).standing = 0.0
	check(Underworld.why_not_turn(p) != "", "a nobody can't turn a clan to crime")
	Underworld.st(p).standing = 30.0
	var tg = Underworld.turn_gang(p)
	check(Underworld.is_gang(c) and not int(saint.id) in c.members and int(crook.id) in c.members, "a clan turns to crime: the honourable walk out (%s)" % tg)
	check(Underworld.in_gang(p, crook) and Underworld.crime_mult(p, crook) > 1.0, "gang members strike more often")
	check(Clans.overview(p, c).contains("crew"), "the clan page says it's a crew")
	c.hall = true
	check(Underworld.has_hideout(p) and Underworld.fade(p, 0.85) < 0.85, "a gang's hall is a hideout: your notoriety fades faster")
	for n in AdventurerManager.active(p):
		if String(n.status) == "job" and not n.get("job", {}).has("ends"):
			n.status = "idle"
	Outlaw.st(p).notoriety = 40.0
	var d0 = WorldClock.day(p)
	var ll = Underworld.lie_low(p)
	check(WorldClock.day(p) > d0 and Outlaw.notoriety(p) < 40.0 and not Underworld.lying_low(p), "lie low at the hideout: days pass, the heat drops (%s)" % ll)
	Underworld.turn_gang(p)
	check(not Underworld.is_gang(c), "and a crew can go straight")
	Clans.disband(p)
	p.town_state.erase("outlaw")

## Morale, cover and memory lines in battle (BattleBonds.gd)
func _morale_checks(p: CharacterData, mk: Callable, day: int) -> void:
	var pal = mk.call(["loyal"], 80)
	var sour = mk.call(["cheerful"], 20)
	MemoryManager.add(sour, "robbed_me", "you", day, null, "", p)
	var coward = mk.call(["cowardly"], 0)
	for n in [pal, sour, coward]:
		n.level = maxi(1, p.level)
	check(BattleBonds.base_morale(p, pal) > BattleBonds.base_morale(p, sour) and BattleBonds.base_morale(p, sour) < BattleBonds.base_morale(p, mk.call(["cheerful"], 20)), "morale: a friend comes in high; someone you robbed comes in sour (%d / %d)" % [int(BattleBonds.base_morale(p, pal)), int(BattleBonds.base_morale(p, sour))])
	# a Breaking companion rolls to run once a battle, not every turn
	var fctx := BattleContext.new()
	fctx.player = p
	var runner = AutoBattler.build_hero({"name": "Flee Test", "race": "Hume", "cls": "Monk", "level": maxi(1, p.level), "gear_floor": 1, "branch": 0})
	fctx.allies.append(runner)
	fctx.enemies.append(EnemyFactory.create_enemy(1, 1, 1))
	runner.set_meta("bb_morale", 5.0)
	runner.set_meta("bb_tier", "Breaking")
	runner.current_hp = maxi(1, int(runner.max_hp * 0.2))
	var fmc = BattleBonds._mc()
	var fkeep = float(fmc.flee_chance)
	fmc["flee_chance"] = 0.0
	var f1 = BattleBonds.after_turn(fctx)
	fmc["flee_chance"] = 5.0
	var f2 = BattleBonds.after_turn(fctx)
	fmc["flee_chance"] = fkeep
	check(f1.fled.is_empty() and f2.fled.is_empty() and runner.has_meta("bb_flee_rolled"), "morale: a Breaking companion rolls to run once a battle, not every turn")
	BattleBonds.clear(runner)
	check(BattleBonds.base_morale(p, coward, true) < BattleBonds.base_morale(p, coward, false), "a coward's nerve is worse against a boss")
	var ctx := BattleContext.new()
	ctx.player = p
	var heroes := {}
	for n in [pal, sour, coward]:
		var h = AutoBattler.build_hero(n)
		h.set_meta("npc_id", int(n.id))
		ctx.allies.append(h)
		heroes[int(n.id)] = h
	var foe = EnemyFactory.create_enemy(1, 1, 1)
	ctx.enemies.append(foe)
	Summons.bind(ctx)
	BattleBonds.setup(ctx)
	var hp: CharacterData = heroes[int(pal.id)]
	var hs: CharacterData = heroes[int(sour.id)]
	var hc: CharacterData = heroes[int(coward.id)]
	check(String(hp.get_meta("bb_tier", "")) == "Inspired" and BattleBonds.damage_mult(hp, null) > BattleBonds.damage_mult(hs, null), "Inspired companions hit harder (%s %.2f vs %s %.2f)" % [hp.get_meta("bb_tier"), BattleBonds.damage_mult(hp, null), hs.get_meta("bb_tier"), BattleBonds.damage_mult(hs, null)])
	check(BattleBonds.morale_summary(ctx).begins_with("Morale:"), "the log shows everyone's morale (%s)" % BattleBonds.morale_summary(ctx))
	check(BattleBonds.companion_line(p, hs) != "" and BattleBonds.companion_line(p, hp) != "", "companions speak from memory (\"%s\" / \"%s\")" % [BattleBonds.companion_line(p, hs), BattleBonds.companion_line(p, hp)])
	# cover: an Inspired friend steps in; a broken one won't
	var cc = BattleBonds.cfg().cover
	var ch0 = float(cc.chance)
	cc["chance"] = 5.0
	hs.set_meta("bb_covers_player", true)
	hs.set_meta("bb_morale", 10.0)
	hp.remove_meta("bb_covers_player")
	hc.remove_meta("bb_covers_player")
	p.current_hp = 10
	var c1 = BattleBonds.cover(foe, p, 50)
	check(int(c1.damage) == 50, "a companion at the end of their nerve won't throw themself in front of you")
	hp.set_meta("bb_covers_player", true)
	hp.current_hp = hp.max_hp
	var c2 = BattleBonds.cover(foe, p, 50)
	check(int(c2.damage) == 0 and TemperamentManager.talk(p, 10).any(func(l): return String(l.text).contains("took a blow meant for")), "an Inspired friend takes the blow - and the town hears of it")
	cc["chance"] = ch0
	p.current_hp = p.max_hp
	# morale moves as people fall
	var m0 = BattleBonds.morale(hc)
	foe.current_hp = 0
	BattleBonds.after_turn(ctx)
	check(BattleBonds.morale(hc) > m0, "a foe falls: spirits rise")
	var foe2 = EnemyFactory.create_enemy(1, 1, 1)
	ctx.enemies.append(foe2)
	var m1 = BattleBonds.morale(hc)
	hp.current_hp = 0
	BattleBonds.after_turn(ctx)
	check(BattleBonds.morale(hc) < m1, "a companion falls: spirits sink")
	# breaking and running
	var mc = BattleBonds._mc()
	var fc0 = float(mc.flee_chance)
	mc["flee_chance"] = 5.0
	BattleBonds.shift(hc, -100.0)
	hc.current_hp = 1
	var r = BattleBonds.after_turn(ctx)
	mc["flee_chance"] = fc0
	check(r.fled.has(hc) and r.log.any(func(l): return String(l).contains("runs")), "a Breaking companion at low HP may run")
	BattleBonds.finish(ctx)
	check(MemoryManager.about_of(p, MemoryManager.key_npc(coward)).any(func(m): return m.kind == "abandoned_me"), "you remember who ran")
	# foes remember you
	var foe3 = EnemyFactory.create_enemy(1, 1, 1)
	foe3.set_meta("npc_id", int(sour.id))
	check(BattleBonds.foe_line(p, foe3) != "", "an adventurer you robbed has words for you (\"%s\")" % BattleBonds.foe_line(p, foe3))
	Summons.bind(null)

## Slice 2: class bonds, apprentice echo, clan banner (BattleBonds.gd)
func _class_bond_checks(p: CharacterData, mk: Callable, day: int) -> void:
	var ctx := BattleContext.new()
	ctx.player = p
	var mkh = func(cls: String, n: Dictionary) -> CharacterData:
		var h = AutoBattler.build_hero({"name": n.name, "race": "Hume", "cls": cls, "level": maxi(1, p.level), "gear_floor": 1, "branch": 0})
		h.set_meta("npc_id", int(n.id))
		ctx.allies.append(h)
		return h
	var bz_n = mk.call(["loyal"], 80)
	var cl_n = mk.call(["kind"], 80)
	var bz = mkh.call("Berserker", bz_n)
	var cl = mkh.call("Cleric", cl_n)
	ctx.enemies.append(EnemyFactory.create_enemy(1, 1, 1))
	Summons.bind(ctx)
	BattleBonds.setup(ctx)
	for h in [bz, cl]:
		ClassMechanic.start(h)
	check(BattleBonds.bonded(p, bz) and BattleBonds.bonded(cl, p), "a Trusted companion and you are bonded in battle")
	check(BattleBonds.heal_mult(cl, p) > BattleBonds.heal_mult(bz, p) and BattleBonds.heal_mult(cl, p) > 1.1, "a Cleric heals someone they're bonded with more (x%.2f)" % BattleBonds.heal_mult(cl, p))
	var bm = ClassMechanic.of(bz)
	var lust0: int = bm.lust(bz)
	p.current_hp = 0
	var r = BattleBonds.after_turn(ctx)
	p.current_hp = p.max_hp
	check(bm.lust(bz) > lust0 and float(bz.get_meta("bb_vengeance", 0.0)) >= 0.15, "you fall: a bonded Berserker's Bloodlust surges, vengeance in every blow (%s)" % " ".join(r.log))
	var pal = AutoBattler.build_hero({"name": "Vow Test", "race": "Hume", "cls": "Paladin", "level": 1, "gear_floor": 1, "branch": 0})
	pal.set_meta("bb_bonded_player", true)
	ctx.allies.append(pal)
	check(BattleBonds.vow_mult(pal, p) > 1.0 and BattleBonds.vow_mult(cl, p) == 1.0, "a Paladin's vow guards a bonded ward better")
	# two guardians vowed to each other pass a blow on once (no endless ping-pong)
	var pa = AutoBattler.build_hero({"name": "Vow A", "race": "Hume", "cls": "Paladin", "level": 5, "gear_floor": 1, "branch": 0})
	var pb = AutoBattler.build_hero({"name": "Vow B", "race": "Hume", "cls": "Paladin", "level": 5, "gear_floor": 1, "branch": 0})
	for pair in [[pa, pb], [pb, pa]]:
		pair[0].set_meta("vow_turns", 3)
		pair[0].set_meta("vow_target", pair[1])
		pair[1].set_meta("guarded_by", pair[0])
	var hpa = pa.current_hp
	var hpb = pb.current_hp
	pa.take_damage(40, EnemyFactory.create_enemy(1, 1, 1))
	check(pa.current_hp < hpa and pb.current_hp < hpb, "mutual vows: the blow is shared once and the hit ends (A -%d, B -%d)" % [hpa - pa.current_hp, hpb - pb.current_hp])
	# Samurai oath parry
	var sam_n = mk.call(["honorable"], 80)
	var sam = mkh.call("Samurai", sam_n)
	var stranger = AutoBattler.build_hero({"name": "Oath Stranger", "race": "Hume", "cls": "Monk", "level": 1, "gear_floor": 1, "branch": 0})
	ctx.allies.append(stranger)
	BattleBonds.setup(ctx)
	ClassMechanic.start(sam)
	var sm = ClassMechanic.of(sam)
	var brute: CharacterData = ctx.enemies[0]
	var st0 := {}
	var plain = sm.intercept(sam, stranger, brute, st0)
	sm.start(sam)
	var st1 := {}
	var sworn = sm.intercept(sam, p, brute, st1)
	check(sworn < plain and sworn < 1.0, "a Samurai's parry cuts deeper for a bonded friend (x%.2f vs x%.2f)" % [sworn, plain])
	sm._set_drawn(sam, true)
	var st2 := {}
	var d_stranger = sm.intercept(sam, stranger, brute, st2)
	var st3 := {}
	var d_oath = sm.intercept(sam, p, brute, st3)
	var st4 := {}
	var d_again = sm.intercept(sam, p, brute, st4)
	check(d_stranger == 1.0 and d_oath < 1.0 and d_again == 1.0, "Drawn: they break stance for a bonded friend, once a round (%s)" % String(st3.get("message", "")))
	sm.on_turn_start(sam)
	check(sm.intercept(sam, p, brute, {}) < 1.0, "the oath parry comes back next round")
	# apprentice echo
	cl.set_meta("bb_apprentice", true)
	var cb = BattleBonds._cb()
	var ec = float(cb.echo_chance)
	cb["echo_chance"] = 5.0
	var foe: CharacterData = ctx.enemies[0]
	foe.current_hp = foe.max_hp   # the parry checks above may have countered it down
	var hp0 = foe.current_hp
	var line = BattleBonds.apprentice_echo(p, foe)
	cb["echo_chance"] = ec
	check(foe.current_hp < hp0 and line.contains("follows your lead"), "your apprentice follows up your attack (%s)%s" % [line.strip_edges(), "" if line != "" else " [ctx %s, player %s, cl alive %s, foe hp %d]" % [Summons.ctx() != null, Summons.ctx() != null and Summons.ctx().player == p, cl.is_alive(), hp0]])
	check(BattleBonds.apprentice_echo(bz, foe) == "", "only your own attacks are echoed")
	# clan banner
	p.town_state.erase("clan")
	p.currency.add(50000)
	Clans.found(p, "Banner Test", "Together.")
	var c = Clans.player_clan(p)
	for m in Clans.members(p, c):
		Clans._leave(p, c, m, day)
	Clans._join(p, c, bz_n, day)
	BattleBonds.setup(ctx)
	check(bz.has_meta("bb_banner") and p.has_meta("bb_banner") and not cl.has_meta("bb_banner"), "clan-mates fighting together raise the banner")
	check(BattleBonds.damage_mult(bz, foe) > 1.0 and BattleBonds.damage_mult(foe, p) < 1.0, "the banner: they hit harder and guard better")
	Clans.disband(p)
	for h in ctx.get_heroes():
		BattleBonds.clear(h)
	Summons.bind(null)

## Slice 3: spare or shame beaten adventurers; steal in battle (BattleBonds.gd)
func _aftermath_checks(p: CharacterData, mk: Callable, day: int) -> void:
	var ctx := BattleContext.new()
	ctx.player = p
	var hunter = mk.call(["honorable"], -10)
	var proud = mk.call(["boastful"], -10)
	for n in [hunter, proud]:
		var e = EnemyFactory.create_enemy(1, 1, 1)
		e.set_meta("npc_id", int(n.id))
		e.current_hp = 0
		ctx.enemies.append(e)
	Summons.bind(ctx)
	check(BattleBonds.beaten_npcs(ctx, "bounty_hunter").size() == 2 and BattleBonds.beaten_npcs(ctx, "outlaw").is_empty(), "beaten adventurers wait on your choice (not outlaws: they're brought in)")
	check(BattleBonds.aftermath_text([hunter, proud]).contains(" lie beaten"), "the choice names them (%s)" % BattleBonds.aftermath_text([hunter, proud]))
	var r0 = int(hunter.rapport)
	var lines = BattleBonds.aftermath(p, [hunter], "spare")
	check(int(hunter.rapport) > r0 + 10 and MemoryManager.about_of(hunter, "you").any(func(m): return m.kind == "made_peace"), "help them up: an honourable foe warms to you (%s)" % " ".join(lines))
	var c0 = p.currency.copper
	var n0 = Outlaw.notoriety(p)
	var r1 = int(proud.rapport)
	lines = BattleBonds.aftermath(p, [proud], "humiliate")
	check(p.currency.copper > c0 and Outlaw.notoriety(p) > n0 and int(proud.rapport) <= r1 - 30 and MemoryManager.about_of(proud, "you").any(func(m): return m.kind == "shamed_me"), "take their purse: coin, notoriety, and a proud foe never forgets (%s)" % " ".join(lines))
	check(BattleBonds.aftermath(p, [proud], "leave").is_empty(), "or just walk away")
	# steal
	var foe = EnemyFactory.create_enemy(1, 1, 1)
	ctx.enemies.append(foe)
	var sh = AutoBattler.build_hero({"name": "Steal Test", "race": "Hume", "cls": "Shinobi", "level": 1, "gear_floor": 1, "branch": 0})
	var pl = AutoBattler.build_hero({"name": "Steal Test 2", "race": "Hume", "cls": "Paladin", "level": 1, "gear_floor": 1, "branch": 0})
	check(BattleBonds.steal_chance(sh, foe) > BattleBonds.steal_chance(pl, foe), "a Shinobi steals best (%.2f vs %.2f)" % [BattleBonds.steal_chance(sh, foe), BattleBonds.steal_chance(pl, foe)])
	var sc = BattleBonds._sc()
	var b0 = float(sc.base)
	sc["base"] = 5.0
	var c1 = p.currency.copper
	var q0 = 0
	for id in sc.monster_items:
		q0 += p.inventory.get_quantity(String(id))
	var line = BattleBonds.steal(sh, foe)
	for i in range(8):   # the odds top out at 90%
		if not line.contains("nothing"):
			break
		foe = EnemyFactory.create_enemy(1, 1, 1)
		ctx.enemies.append(foe)
		line = BattleBonds.steal(sh, foe)
	var q1 = 0
	for id in sc.monster_items:
		q1 += p.inventory.get_quantity(String(id))
	check(p.currency.copper > c1 or q1 > q0, "a clean steal: coin or an item (%s)" % line)
	check(not BattleBonds.can_steal(sh, foe), "once per foe")
	var adv = mk.call(["cheerful"], 10)
	var af = EnemyFactory.create_enemy(1, 1, 1)
	af.set_meta("npc_id", int(adv.id))
	ctx.enemies.append(af)
	var c2 = p.currency.copper
	line = BattleBonds.steal(sh, af)
	for i in range(8):   # the odds top out at 90%
		if not line.contains("nothing"):
			break
		af = EnemyFactory.create_enemy(1, 1, 1)
		af.set_meta("npc_id", int(adv.id))
		ctx.enemies.append(af)
		line = BattleBonds.steal(sh, af)
	sc["base"] = b0
	check(p.currency.copper > c2 and MemoryManager.about_of(adv, "you").any(func(m): return m.kind == "robbed_me"), "rob an adventurer mid-fight - and they remember (%s)" % line)
	Summons.bind(null)

## Expelled for good - unless you clear your name (Underworld.gd)
func _redemption_checks(p: CharacterData) -> void:
	var lv := p.level
	p.level = 1
	check(Underworld.why_not_redeem(p).contains("Level"), "expelled: the Guild's requests are only for the high-level")
	p.level = int(Underworld._rc().get("min_level", 15))
	var t = Underworld.take_redemption(p)
	var rq = Underworld.redemption_request(p)
	check(t.ok and not rq.is_empty() and RankManager.get_trial(p).is_empty(), "clearing your name: a dangerous request, not a promotion trial (%s)" % t.reason)
	check(RankManager.floor_cap(p) == 0 or RankManager.floor_cap(p) >= int(rq.target.min_floor), "the Guild writes a pass to the request's floor (cap %d)" % RankManager.floor_cap(p))
	Outlaw.add_notoriety(p, 1.0)
	check(Underworld.redemption_request(p).is_empty() and int(Underworld.redemption(p).done) == 0, "a new crime voids it")
	var reason := ""
	for i in range(Underworld._rc().get("requests", []).size()):
		check(Underworld.take_redemption(p).ok, "request %d taken" % (i + 1))
		var b = Underworld.redemption_request(p)
		b.progress = 1
		reason = GuildManager.turn_in(p, int(b.uid)).reason
	check(not Underworld.expelled(p) and Outlaw.notoriety(p) == 0.0 and Underworld.guild_block(p) == "", "all of them done: reinstated, record wiped (%s)" % reason)
	p.level = lv

## Shadow ranks, the shadow job and forged papers (Underworld.gd)
func _shadow_checks(p: CharacterData, mk: Callable, day: int) -> void:
	var u = Underworld.st(p)
	u.marks = 0.0
	u.erase("job")
	u.erase("shadow_rank")
	u.erase("job_retry_day")
	Underworld.gain(p, "contract")
	check(Underworld.marks(p) > 0.0, "every standing gain earns marks (%d)" % int(Underworld.marks(p)))
	check(Underworld.why_not_job(p).contains("marks"), "not enough marks for a shadow rank yet")
	u.marks = 20.0
	var tj = Underworld.take_job(p)
	check(tj.ok and int(Underworld.shadow_job(p).min_floor) >= 1, "a shadow job: a crew will come for you (%s)" % tj.reason)
	for i in range(3):
		mk.call(["greedy"], -5)
	var deep := int(Underworld.shadow_job(p).min_floor)
	check(Underworld.job_crew(p, deep - 1).is_empty() and Underworld.job_crew(p, deep).size() >= 2, "the crew waits until you're deep enough")
	EncounterManager._count = 0
	var enc = EncounterManager.roll({"player_character": p, "current_wave": 2, "current_floor": deep, "is_boss_fight": false})
	check(String(enc.get("type", "")) == "shadow_job" or not Clans.challenge_pending(p).is_empty(), "it comes at the first chance (%s)" % enc.get("type", "none"))
	var line = Underworld.on_job(p, true)
	check(Underworld.shadow_rank(p) == "Cutpurse" and Underworld.shadow_job(p).is_empty(), "beat the crew: a shadow rank (%s)" % line)
	# papers
	check(Underworld.why_not_papers(p) != "" and Underworld.papers_cap(p) < 0, "papers are for those the Guild won't vouch for")
	u.suspended_until = WorldClock.day(p) + 10
	var gcap := int(RankManager.perk(p, "floor_cap", 0))
	u.shadow_rank = 2   # a Blade
	p.currency.add(Underworld.papers_cost(p))
	var bp = Underworld.buy_papers(p)
	var want := int(Underworld._sh().ranks[2].floor_cap)
	check(bp.ok and (gcap == 0 or RankManager.floor_cap(p) == maxi(gcap, want)), "forged papers: suspended, and still going deep (cap %d -> %d)" % [gcap, RankManager.floor_cap(p)])
	var pp = Underworld._pp()
	var keep = pp.check_chance
	pp.check_chance = 1.0
	var n0 = Outlaw.notoriety(p)
	var caught = Underworld.papers_check(p, maxi(gcap, 1) + 1) if gcap > 0 else "no cap"
	pp.check_chance = keep
	check(gcap == 0 or (caught != "" and not Underworld.has_papers(p) and Outlaw.notoriety(p) > n0), "the watch checks papers past your Guild cap (%s)" % caught)
	u.shadow_rank = 0
	u.suspended_until = -1
	u.suspended_on = -999
	Outlaw.st(p).notoriety = 0.0
	u.marks = 100.0
	Underworld.take_job(p)
	Underworld.on_job(p, false)
	check(Underworld.shadow_rank(p) == "Cutpurse" and Underworld.why_not_job(p).contains("chance"), "lose the job's fight: wait before you try again")

## A bought seat at the Ascension Trial (AscensionManager, slice 2 of the shadow ranks)
func _bribe_checks(p: CharacterData, mk: Callable) -> void:
	var u = Underworld.st(p)
	var keep_rank = u.get("shadow_rank", -1)
	var asc = AscensionManager._state(p).duplicate(true)
	var led = LedgerManager._state(p).duplicate(true)
	var lp := "user://zz_bribe_legends.json"
	LegendManager.use_path(lp)   # crowning sets Hall of Fame records
	AscensionManager._state(p).retry_day = 0
	u.shadow_rank = 3
	check(AscensionManager.why_not_bribe(p).contains("Kingpin"), "only the Kingpin can buy a seat (%s)" % AscensionManager.why_not_bribe(p))
	u.shadow_rank = 5
	for i in range(3):
		mk.call(["brave"], 0)
	p.currency.copper = 0
	check(AscensionManager.why_not_bribe(p).contains("costs"), "a seat costs %s" % Currency.format_copper(AscensionManager.bribe_cost(p)))
	p.currency.add(AscensionManager.bribe_cost(p))
	check(AscensionManager.why_not_bribe(p) == "" and AscensionManager.why_not_trial(p) != "", "a Kingpin buys the seat the Guild won't give them")
	var n0 = Outlaw.notoriety(p)
	var bc = AscensionManager._bc()
	var keep_arrest = bc.arrest_chance
	bc.arrest_chance = 1.0
	Outlaw.st(p).erase("arrest")
	AscensionManager.bribed_loss(p, "a duelist")
	bc.arrest_chance = keep_arrest
	check(Outlaw.notoriety(p) > n0 and not Outlaw.pending_arrest(p).is_empty() and AscensionManager.why_not_bribe(p).contains("day"), "lose a bought seat: notoriety, maybe the watch, and a long wait")
	Outlaw.st(p).erase("arrest")
	var g0 = p.currency.copper
	AscensionManager.crown_by_trial(p, "bribe")
	check(AscensionManager.is_crooked_champion(p) and String(LedgerManager.champion(p).get("how", "")) == "bribe" and p.currency.copper == g0, "win a bought seat: a crooked Champion, and the Guild pays nothing")
	check(AscensionManager.challenge_days(p) < int(AscensionManager._c("defense").challenge_days), "challengers come twice as often (%d days)" % AscensionManager.challenge_days(p))
	AscensionManager._pass_title(p, mk.call(["brave"], 0), "challenge")
	check(not AscensionManager.is_champion(p) and not bool(AscensionManager._state(p).get("crooked", false)), "lose the title and the scandal goes with it")
	p.town_state["ascension"] = asc
	p.town_state["ledger"] = led
	DirAccess.remove_absolute(ProjectSettings.globalize_path(lp))
	LegendManager.use_path("user://legends.json")
	u.shadow_rank = keep_rank
	Outlaw.st(p).notoriety = 0.0

## The town market, slice 1 (Market.gd, data/market.json)
func _town_market_checks() -> void:
	var p = make_player()
	check(is_equal_approx(Market.supply(p, "iron_ore"), Market.target("iron_ore")) and is_equal_approx(Market.mult(p, "iron_ore"), 1.0), "market: a new town starts at normal supply and price")
	var iron = ItemManager.get_item("iron_ore")
	var unit0 = ShopManager.sell_price(iron, p)
	var got = ShopManager.sell_total(iron, 30, p)
	check(got < unit0 * 30 and Market.mult(p, "iron_ore") < 1.0 and ShopManager.sell_price(iron, p) < unit0, "market: selling 30 iron floods it (%d copper, not %d; now x%.2f)" % [got, unit0 * 30, Market.mult(p, "iron_ore")])
	var s0 = Market.supply(p, "iron_ore")
	Market.daily(p)
	check(Market.supply(p, "iron_ore") < s0, "market: the town uses its goods day by day")
	var sup: Dictionary = Market.st(p).supply
	sup["glowcap_mushroom"] = 0.0
	sup["bloodvine_fiber"] = 0.0
	check(is_equal_approx(Market.mult(p, "glowcap_mushroom"), float(Market.cfg().max_mult)) and ShopManager.sell_price(ItemManager.get_item("glowcap_mushroom"), p) > int(ItemManager.get_item("glowcap_mushroom").value * 0.5), "market: a good nobody brings in fetches the most")
	var base = int(ShopManager.consumable_inventory.health_potion.price)
	check(Market.recipe_mult(p, "health_potion") > 1.2 and ShopManager.get_consumable_price("health_potion", p) > base, "market: a potion whose ingredients are scarce costs more (%d vs %d)" % [ShopManager.get_consumable_price("health_potion", p), base])
	var news = Market.weekly_news(p)
	check(news.any(func(l): return String(l).contains("scarce")), "market: the shortage makes the weekly news (%s)" % " / ".join(news))
	var before = Market.supply(p, "goblin_ear") + Market.supply(p, "bogblossom_petal") + Market.supply(p, "rousepepper_seeds")
	var h = Market.haul(p, 2, "goblin_forest", 3, false)
	var goblin_goods := ["bogblossom_petal", "rousepepper_seeds", "iron_ore", "rawhide", "linen_cloth", "embershard_fragment", "goblin_ear"]
	check(not h.is_empty() and h.keys().all(func(k): return k in goblin_goods or k in ["mithril_ore", "thick_hide", "silk_cloth"]) and Market.supply(p, "goblin_ear") + Market.supply(p, "bogblossom_petal") + Market.supply(p, "rousepepper_seeds") > before, "market: adventurers back from Goblin Forest sell goblin goods in town (%s)" % str(h))
	var ear0 = Market.supply(p, "goblin_ear")
	p.add_to_pack(ItemManager.get_item("goblin_ear"), 5)
	var tr = GuildManager.sell_trophy(p, "goblin_ear", 5)
	check(tr.ok and Market.supply(p, "goblin_ear") >= ear0 + 5, "market: trophies sold to the Guild go into the town market")
	check(Market.report_text(p).contains("Town market") and Market.report(p)[0].mult >= Market.report(p)[-1].mult, "market: the shop's report lists the scarcest first")
	# --- slice 2: the crafters stock the shop from town supply
	var q = make_player()
	var qs: Dictionary = Market.st(q).supply
	ShopManager.restock(q)
	var usual_hp := ShopManager.stock_left(q, "health_potion")
	var usual_up: int = ShopManager.vendor(q).gear.filter(func(g): return int(g.save.get("upgrade_level", 0)) > 0).size()
	check(usual_hp == 20, "crafters: a town at normal supply stocks the usual 20 Health Potions")
	for id in ["glowcap_mushroom", "bloodvine_fiber", "iron_ore", "rawhide", "linen_cloth"]:
		qs[id] = 0.0
	WorldClock.state(q).news.clear()
	ShopManager.restock(q)
	var thin_hp := ShopManager.stock_left(q, "health_potion")
	var thin_up: int = ShopManager.vendor(q).gear.filter(func(g): return int(g.save.get("upgrade_level", 0)) > 0).size()
	check(thin_hp < usual_hp / 2, "crafters: no herbs in town, few potions (%d, not %d)" % [thin_hp, usual_hp])
	check(thin_up < usual_up, "crafters: no ore, hide or cloth, fewer upgraded pieces (%d, not %d)" % [thin_up, usual_up])
	check(WorldClock.state(q).news.any(func(e): return String(e.text).contains("could only brew")), "crafters: a thin week at the Alchemist makes the news")
	var gsave: Dictionary = ShopManager.vendor(q).gear[0].save
	var piece: Equipment = SaveManager.equipment_from_save(gsave)
	if piece != null:
		piece.set_upgrade_level(1)
		var mats: Dictionary = BlacksmithManager.get_upgrade_cost(piece).get("materials", {})
		for id in mats:
			qs[id] = 0.0
		check(not mats.is_empty() and not Market.smith_make(q, piece), "crafters: the smith can't make a piece whose material is short")
	for id in qs:
		qs[id] = Market.target(id) * 2.0
	var full0 := Market.supply(q, "glowcap_mushroom")
	ShopManager.restock(q)
	check(ShopManager.stock_left(q, "health_potion") > usual_hp and Market.supply(q, "glowcap_mushroom") < full0, "crafters: a glut of herbs means more potions, and brewing uses some (%d)" % ShopManager.stock_left(q, "health_potion"))
	# commissions ask for what's short, pay by scarcity, and feed the town
	for id in qs:
		qs[id] = Market.target(id) * 2.0
	qs["iron_ore"] = 0.0
	var iron_asks := 0
	for i in range(60):
		if Market.pick_commission(q, ["iron_ore", "wood", "linen_cloth", "rawhide"]) == "iron_ore":
			iron_asks += 1
	check(iron_asks > 40, "commissions: the smith mostly asks for the ore the town is out of (%d of 60)" % iron_asks)
	check(Market.commission_mult(q, "iron_ore") > 1.5 and Market.commission_mult(q, "wood") < 1.0, "commissions: a request for a scarce good pays more")
	q.max_floor_unlocked = 1
	var cs: Dictionary = CommissionManager._state(q)["blacksmith"]
	cs.active = {"item": "iron_ore", "qty": 4, "due": WorldClock.day(q) + 5, "reward": 100}
	q.add_to_pack(ItemManager.get_item("iron_ore"), 4)
	check(CommissionManager.deliver(q, "blacksmith").ok and Market.supply(q, "iron_ore") >= 4.0, "commissions: delivered ore goes into town supply")
	_world_events_checks()

## Market slice 3: the gods' week and festivals, the plague, the stampede (WorldEvents.gd)
func _world_events_checks() -> void:
	var p = make_player()
	var prev_active = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	var cal: Dictionary = WorldClock.cfg.calendar
	var gods: Array = cal.get("weekday_gods", [])
	check(WorldClock.days_per_week() == 8 and gods.size() == 8 and not gods.has("Nyxara") and not gods.has("The Ancient Ones"), "calendar: an 8-day week, a day for each god of the regions (not Nyxara or the Ancient Ones)")
	WorldClock.state(p).day = 5
	check(WorldClock.date_text(p).begins_with("Nimsday") and WorldEvents.day_god(5) == "Nimue", "calendar: day 5 is Nimsday, Nimue's day (%s)" % WorldClock.date_text(p))
	var cl: Array = WorldEvents.calendar()
	var fgods := {}
	for f in cl:
		fgods[f.god] = true
	check(cl.size() == 8 and fgods.size() == 8 and cl.all(func(f): return WorldEvents.day_god(int(f.start)) == String(f.god)), "festivals: one for each god, each beginning on that god's day")
	# Elandria's First Breath: herbs arrive, potions are cheaper
	var fb: Dictionary = WorldEvents.festivals().first_breath
	var start := WorldEvents.start_in_year(fb)
	WorldClock.state(p).day = start - 1
	var herbs0 := Market.supply(p, "bogblossom_petal")
	var price0 := ShopManager.get_consumable_price("health_potion", p)
	WorldClock.state(p).news.clear()
	WorldClock.advance(p, 1)
	check(WorldEvents.festival(p).get("id", "") == "first_breath" and WorldClock.date_text(p).contains("First Breath"), "festivals: First Breath shows on the date (%s)" % WorldClock.date_text(p))
	check(Market.supply(p, "bogblossom_petal") > herbs0 + 5 and WorldClock.state(p).news.any(func(e): return String(e.text).contains("garlands")), "festivals: First Breath fills the town with herbs and makes the news")
	check(ShopManager.get_consumable_price("health_potion", p) < price0, "festivals: potions are cheaper during First Breath (%d, not %d)" % [ShopManager.get_consumable_price("health_potion", p), price0])
	# Arathorn's Muster: the town buys up ore
	var mu: Dictionary = WorldEvents.festivals().muster
	WorldClock.state(p).day = WorldEvents.start_in_year(mu)
	check(WorldEvents.demand(p, "iron_ore") > 2.0 and WorldEvents.demand(p, "wood") == 1.0 and WorldClock.modifier(p, "upgrade_fee") < 1.0, "festivals: the Muster wants ore (x%.1f use) and cuts the Blacksmith's fees" % WorldEvents.demand(p, "iron_ore"))
	# Hel's Lantern Night: the fallen are named; it runs past the year's end
	var fallen = AdventurerManager._add(p, AdventurerManager.generate(p, [5, 5]))
	var hl: Dictionary = WorldEvents.festivals().lantern_night
	WorldClock.state(p).day = WorldEvents.start_in_year(hl) - 1
	fallen.status = "dead"
	fallen.died_day = WorldClock.day(p) - 10
	WorldClock.state(p).news.clear()
	WorldClock.advance(p, 1)
	check(WorldClock.state(p).news.any(func(e): return String(e.text).contains(fallen.name) and String(e.text).contains("Lanterns")), "festivals: on Hel's Lantern Night the town lights a lantern for %s" % fallen.name)
	WorldClock.advance(p, 1)
	check(WorldEvents.festival(p).get("id", "") == "lantern_night" and int(WorldEvents.festival(p).day_of) == 2, "festivals: Lantern Night carries on into the new year")
	# the plague
	var q = make_player()
	DungeonStateManager.active_player = q
	WorldClock.state(q).day = 20
	for n in AdventurerManager.active(q):
		n.status = "idle"
		n["back_day"] = -1
	var h0 := 0
	for i in range(10):
		h0 += Market.haul(q, 2, "goblin_forest", 3, false).values().reduce(func(a, b): return a + b, 0)
	CommissionManager.refresh(q)
	var req: Dictionary = CommissionManager.active(q, "blacksmith")
	WorldClock.start_event(q, "plague")
	check(WorldEvents.event_kind(q) == "plague" and ShopManager.get_consumable_price("health_potion", q) > int(ShopManager.consumable_inventory.health_potion.price), "plague: the Grey Cough drives potion prices up")
	var h1 := 0
	for i in range(10):
		h1 += Market.haul(q, 2, "goblin_forest", 3, false).values().reduce(func(a, b): return a + b, 0)
	check(h1 < h0 * 0.6, "plague: adventurers bring back far less (%d vs %d)" % [h1, h0])
	var sp: Dictionary = WorldClock._event_data("plague")
	var sc0 = sp.sick_chance
	sp.sick_chance = 1.0
	sp.death_chance = 0.0
	WorldClock.advance(q, 1)
	var sick := AdventurerManager.all_adventurers(q).filter(func(n): return n.get("sick", false))
	check(not sick.is_empty() and sick.all(func(n): return n.status == "injured"), "plague: adventurers in town fall sick (%d laid up)" % sick.size())
	sp.sick_chance = sc0
	sp.death_chance = 0.08
	if not req.is_empty():
		WorldClock.advance(q, int(req.due) - WorldClock.day(q) + 2)
		check(CommissionManager.active(q, "blacksmith") == req and int(req.due) > WorldClock.day(q) - 1, "plague: the shops hold their requests past the due day")
	WorldClock.advance(q, int(WorldClock.state(q).event.get("ends_day", WorldClock.day(q))) - WorldClock.day(q))
	check(WorldEvents.event_kind(q) == "slump", "plague: when it ends, the market crashes")
	check(WorldClock.modifier(q, "market_price") < 1.0 and Market.mult(q, "iron_ore") < 1.0 / 0.75 * 0.75 + 0.5 and WorldEvents.demand(q, "wood") < 1.0, "slump: every good fetches less and the town buys less")
	# the stampede
	var r = make_player()
	DungeonStateManager.active_player = r
	WorldClock.state(r).day = 20
	for n in AdventurerManager.active(r):
		n.status = "idle"
		n["back_day"] = -1
	var ear0 := Market.supply(r, "goblin_ear") + Market.supply(r, "orc_snout") + Market.supply(r, "troll_fang") + Market.supply(r, "fairy_wing")
	WorldClock.start_event(r, "stampede", "goblin_forest")
	var sb: Array = GuildManager.get_active(r).filter(func(b): return b.get("stampede", false))
	check(sb.size() == 1 and GuildManager.active_count(r) == 0 and String(sb[0].title).contains("Goblin Forest"), "stampede: the Guild posts an urgent bounty that takes no slot (%s)" % (sb[0].title if not sb.is_empty() else "none"))
	check(WorldClock.modifier(r, "enemy_power", "goblin_forest") > 1.0, "stampede: the monsters are fiercer where they came from")
	WorldClock.advance(r, 1)
	var parts := Market.supply(r, "goblin_ear") + Market.supply(r, "orc_snout") + Market.supply(r, "troll_fang") + Market.supply(r, "fairy_wing")
	check(parts > ear0, "stampede: the defenders haul monster parts into the market (%.0f -> %.0f)" % [ear0, parts])
	if not sb.is_empty():
		var b: Dictionary = sb[0]
		b.progress = int(b.count)
		var h_before := float(TownStanding.st(r).get("help", 0.0))
		var res := GuildManager.turn_in(r, int(b.uid))
		check(res.ok and WorldClock.current_event(r).is_empty() and float(TownStanding.st(r).get("help", 0.0)) > h_before and String(res.reason).contains("drove the stampede back"), "stampede: drive it back and it ends, and the town remembers (%s)" % res.reason)
	WorldClock.start_event(r, "stampede", "goblin_forest")
	for i in range(6):   # stop when it ends: a new event may roll in after
		WorldClock.advance(r, 1)
		if WorldClock.current_event(r).is_empty():
			break
	check(GuildManager.get_active(r).filter(func(b): return b.get("stampede", false)).is_empty() and GuildManager.get_demerits(r) == 0, "stampede: left alone, it ends; the urgent bounty goes quietly (bounties %d, demerits %d, event %s)" % [GuildManager.get_active(r).filter(func(b): return b.get("stampede", false)).size(), GuildManager.get_demerits(r), str(WorldClock.current_event(r).get("id", ""))])
	DungeonStateManager.active_player = prev_active

## Selling materials to the crafters (CrafterTrade.gd, market.json crafter_trade)
func _crafter_trade_checks() -> void:
	var p = make_player()
	check(CrafterTrade.wants("alchemist", "glowcap_mushroom") and not CrafterTrade.wants("alchemist", "iron_ore"), "crafters: the Alchemist buys herbs, not ore")
	check(CrafterTrade.wants("blacksmith", "iron_ore") and CrafterTrade.wants("blacksmith", "rawhide") and not CrafterTrade.wants("blacksmith", "glowcap_mushroom"), "crafters: the Blacksmith buys ore and hide, not herbs")
	var iron = ItemManager.get_item("iron_ore")
	check(CrafterTrade.price(p, iron) > ShopManager.sell_price(iron, p), "crafters: the Blacksmith pays more than the shop (%d vs %d)" % [CrafterTrade.price(p, iron), ShopManager.sell_price(iron, p)])
	p.inventory.add_item(iron, 12)
	var key = CrafterTrade.offers(p, "blacksmith")[0].key if not CrafterTrade.offers(p, "blacksmith").is_empty() else ""
	var c0: int = p.currency.copper
	var help0 := float(TownStanding.st(p).get("help", 0.0))
	var s0 := Market.supply(p, "iron_ore")
	var r := CrafterTrade.sell(p, "blacksmith", key, 12)
	check(r.ok and p.currency.copper > c0 and p.count_owned("iron_ore") == 0 and Market.supply(p, "iron_ore") > s0, "crafters: sold 12 iron to the Blacksmith (%s)" % r.text)
	check(float(TownStanding.st(p).get("help", 0.0)) > help0, "crafters: selling to them helps your town standing")
	check(CrafterTrade.smith_extra(p) == 2 and CrafterTrade.waiting(p, "blacksmith") == 0, "crafters: 12 goods make 2 extra upgraded pieces, and the bin empties")
	# the Alchemist brews extra stock from full recipes in her bin
	var rec: Dictionary = Market._recipes().get("health_potion", {})
	var b := CrafterTrade.bin(p, "alchemist")
	for id in rec:
		b[String(id)] = int(rec[id]) * 2
	var left := {"health_potion": 5}
	var notes := CrafterTrade.alchemist_week(p, left)
	check(int(left.health_potion) == 7 and notes.size() == 1, "crafters: a bin with two Health Potion recipes brews 2 extra (%s)" % str(notes))

## Lending gear to companions (CompanionKit.gd, the Companions tab)
func _companion_kit_checks() -> void:
	var p = make_player()
	var n := {"id": 990001, "name": "Kit Test", "race": "Hume", "cls": "Paladin", "level": 5, "gear_floor": 1, "branch": 0}
	var own = AutoBattler.build_hero(n)
	var helm = ItemManager.create_equipment_for_floor("plate_helm", 20) if ItemManager.get_equipment_template("plate_helm").size() > 0 else null
	if helm == null:   # any head piece the Paladin can wear
		for id in ["iron_helm", "leather_cap", "cloth_hood"]:
			if ItemManager.get_equipment_template(id).size() > 0:
				helm = ItemManager.create_equipment_for_floor(id, 20)
				break
	check(helm is Equipment, "companions: a head piece to lend")
	if not (helm is Equipment):
		return
	helm.display_name = "Lent Helm"
	p.inventory.add_item(helm, 1)
	var key = ""
	for k in p.inventory.items:
		if p.inventory.items[k].item == helm:
			key = k
	var r := CompanionKit.give(p, n, key)
	check(r.ok and CompanionKit.kit(n).has("head") and not p.inventory.items.has(key), "companions: give a helm (%s)" % r.text)
	var h = AutoBattler.build_hero(n)
	check(h.equipment.head is Equipment and String(h.equipment.head.display_name) == "Lent Helm", "companions: the lent helm replaces their own when they set out")
	var back := CompanionKit.take_back(p, n, "head")
	var home := false
	for k in p.inventory.items:
		if p.inventory.items[k].item is Equipment and String(p.inventory.items[k].item.display_name) == "Lent Helm":
			home = true
	check(back != "" and not CompanionKit.kit(n).has("head") and home, "companions: take it back into your pack (%s)" % back)
	var k2 = ""
	for k in p.inventory.items:
		if p.inventory.items[k].item is Equipment and String(p.inventory.items[k].item.display_name) == "Lent Helm":
			k2 = k
	var r2 := CompanionKit.give(p, n, k2)
	check(CompanionKit.return_all(p, n).size() == (1 if r2.ok else 0) and CompanionKit.kit(n).is_empty(), "companions: everything comes back when they leave")
	var pot = ItemManager.get_item("health_potion")
	p.inventory.add_item(pot, 1)
	var pk = ""
	for k in p.inventory.items:
		if not (p.inventory.items[k].item is Equipment):
			pk = k
	check(not CompanionKit.give(p, n, pk).ok, "companions: potions aren't given (the pack is shared)")
	check(own.equipment.head == null or String(own.equipment.head.display_name) != "Lent Helm", "companions: their own build is untouched")

## Weapon arts sit outside the 6-skill loadout
func _loadout_arts_checks() -> void:
	var p = make_player()
	var art := ""
	for sn in WeaponArts.art_names():
		if SkillManager.has_method("get_skill") and SkillManager.get_skill(String(sn)) != null:
			art = String(sn)
			break
	if art == "":
		art = String(WeaponArts.art_names().keys()[0])
	check(WeaponArts.is_art(art) and not WeaponArts.is_art(String(p.get_class_skills()[0])), "arts: %s is a weapon art; class skills aren't" % art)
	p.add_skills([art])
	check(art in p.get_battle_skills() and not art in p.get_loadout_skills() and art in p.get_art_skills(), "arts: a known art is in battle but takes no loadout slot")
	p.set_equipped_skills(p.skills)
	check(not art in p.equipped_skills and p.get_loadout_skills().size() <= TalentManager.loadout_size(), "arts: the loadout holds class skills only")

