# res://tests/market_sim.gd
# Town market sim (Market.gd, data/market.json): the Guild lives on its own
# while you stay in town; adventurers' hauls are the only supply. Reports per
# good the supply over time (after a warm-up), the price it fetches with the
# current targets, and a suggested target (the mean supply), so prices sit
# near normal when nobody interferes.
#
#   godot --headless res://tests/market_sim.tscn -- [--days=224] [--warmup=56] [--seed=1]
#   [--dump=60] sell 60 of the most common good on day 112 and watch it recover
extends Node

func _ready() -> void:
	var days := 224
	var warm := 56
	var dump := 0
	for a in OS.get_cmdline_user_args():
		var kv = String(a).trim_prefix("--").split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"days": days = int(kv[1])
			"warmup": warm = int(kv[1])
			"seed": RandomManager._init_rng(int(kv[1]))
			"dump": dump = int(kv[1])
	var p = CharacterFactory.create_character("Hero", "Hume", "Paladin", true)
	CharacterManager.current_character_resource.set_meta("current_character", p)
	AdventurerManager.state(p)
	var seen := {}   # id -> [sum, n, min, max, mult_min, mult_max]
	var news: Array = []
	var dump_id := ""
	var dump_trace: Array = []
	for d in range(1, days + 1):
		WorldClock.advance(p, 1)
		for e in WorldClock.state(p).news:
			if String(e.get("kind", "")) == "shop" and (String(e.text).contains("scarce") or String(e.text).contains("flooded") or String(e.text).contains("ingredients")):
				news.append("day %d: %s" % [d, e.text])
		WorldClock.state(p).news.clear()
		if d == 112 and dump > 0:
			var best := ""
			for id in Market.goods():
				if best == "" or Market.supply(p, id) > Market.supply(p, best):
					best = id
			dump_id = best
			var got := Market.sell(p, best, 10.0, dump)
			print("MARKET DUMP|day %d: sold %d %s for %d copper at base 10 (x%.2f after)" % [d, dump, best, got, Market.mult(p, best)])
		if dump_id != "" and d >= 112 and d <= 140:
			dump_trace.append("%d:x%.2f" % [d, Market.mult(p, dump_id)])
		if d < warm:
			continue
		for id in Market.goods():
			var s := Market.supply(p, id)
			var m := Market.mult(p, id)
			if not seen.has(id):
				seen[id] = [0.0, 0, s, s, m, m]
			var r: Array = seen[id]
			r[0] += s
			r[1] += 1
			r[2] = minf(r[2], s)
			r[3] = maxf(r[3], s)
			r[4] = minf(r[4], m)
			r[5] = maxf(r[5], m)
	print("MARKET|good|mean supply|min|max|price now (min..max)|suggested target")
	var sugg := {}
	var ids: Array = seen.keys()
	ids.sort_custom(func(a, b): return seen[a][0] / seen[a][1] > seen[b][0] / seen[b][1])
	for id in ids:
		var r: Array = seen[id]
		var mean: float = r[0] / r[1]
		sugg[id] = maxi(1, int(round(mean)))
		print("MARKET|%s|%.1f|%.1f|%.1f|x%.2f..x%.2f|%d" % [id, mean, r[2], r[3], r[4], r[5], sugg[id]])
	print("MARKET TARGETS|", JSON.stringify(sugg))
	for l in news.slice(0, 12):
		print("MARKET NEWS|", l)
	print("MARKET NEWS COUNT|", news.size())
	if not dump_trace.is_empty():
		print("MARKET RECOVERY|", dump_id, " ", " ".join(dump_trace))
	print("MARKET DONE")
	get_tree().quit()
