# res://scripts/resources/CrafterTrade.gd
# Selling materials straight to the crafters (data/market.json "crafter_trade").
#
#   - the Alchemist buys what goes into potions (herbs, monster parts...)
#     except the smith's goods (smith_only: ore, cloth, hide),
#     the Blacksmith what goes into smithing (ore, hide, cloth, forge trophies)
#   - they pay the shop's price x (1 + pay_bonus): it's their trade
#   - the goods go into town supply (so prices fall as you sell, as at the
#     shop) and are noted in the crafter's bin. At the week's restock they work
#     the bin: the Alchemist brews extra stock for the shop (each brew needs its
#     full recipe from the bin), the Blacksmith makes an extra upgraded piece
#     per smith_per_piece goods (up to smith_max_extra). What they use comes
#     out of town supply; the rest of the bin stays in supply. The news says so.
#   - every unit sold adds help_per_unit to your town standing
# State: player.town_state.crafter_trade = {bins: {alchemist: {id: n}, blacksmith: {id: n}}, sold: {crafter: n}}
class_name CrafterTrade
extends RefCounted

const CRAFTERS := ["alchemist", "blacksmith"]
const NAMES := {"alchemist": "the Alchemist", "blacksmith": "the Blacksmith"}

static var _wanted := {}

static func cfg() -> Dictionary:
	return Market.cfg().get("crafter_trade", {})

static func enabled() -> bool:
	return Market.enabled() and bool(cfg().get("enabled", true))

static func st(player: CharacterData) -> Dictionary:
	if not player.town_state.has("crafter_trade"):
		player.town_state["crafter_trade"] = {"bins": {"alchemist": {}, "blacksmith": {}}, "sold": {}}
	return player.town_state.crafter_trade

static func bin(player: CharacterData, crafter: String) -> Dictionary:
	var b: Dictionary = st(player).bins
	if not b.has(crafter):
		b[crafter] = {}
	return b[crafter]

## The goods a crafter buys: the Alchemist's recipe ingredients; every market
## good named anywhere in blacksmith.json (ores, hides, cloth, forge trophies).
static func wanted(crafter: String) -> Array:
	if _wanted.has(crafter):
		return _wanted[crafter]
	var goods := Market.goods()
	var out: Array = []
	if crafter == "alchemist":
		var r: Dictionary = Market._recipes()
		for k in r:
			for id in r[k]:
				if String(id) in goods and not String(id) in out and not String(id) in cfg().get("smith_only", []):
					out.append(String(id))
	elif crafter == "blacksmith":
		_collect(DataRegistry.get_data("blacksmith"), goods, out)
		for id in Market._cc().get("smith_staples", []):
			if String(id) in goods and not String(id) in out:
				out.append(String(id))
	_wanted[crafter] = out
	return out

static func _collect(v: Variant, goods: Array, out: Array) -> void:
	if v is Dictionary:
		for k in v:
			if String(k) in goods and not String(k) in out:
				out.append(String(k))
			_collect(v[k], goods, out)
	elif v is Array:
		for x in v:
			_collect(x, goods, out)
	elif v is String and String(v) in goods and not String(v) in out:
		out.append(String(v))

static func wants(crafter: String, id: String) -> bool:
	return enabled() and id in wanted(crafter)

## What you carry that `crafter` buys: [{key, item, quantity}].
static func offers(player: CharacterData, crafter: String) -> Array:
	var out: Array = []
	if player == null:
		return out
	for key in player.inventory.items:
		var row: Dictionary = player.inventory.items[key]
		var it = row.get("item")
		if it is Item and not (it is Equipment) and not it.favorite and wants(crafter, String(it.id)):
			out.append({"key": key, "item": it, "quantity": int(row.get("quantity", 1))})
	out.sort_custom(func(a, b): return String(a.item.display_name) < String(b.item.display_name))
	return out

static func _base(player: CharacterData, it: Item) -> float:
	var f: Dictionary = DataRegistry.get_data("shop").get("sell_fraction", {})
	return it.value * float(f.get("other", 0.5)) * Backgrounds.sell_mult(player) * (1.0 + float(cfg().get("pay_bonus", 0.25)))

## The crafter's price for one, at today's supply.
static func price(player: CharacterData, it: Item) -> int:
	return Market.quote(player, String(it.id), _base(player, it), 1)

## Sell `qty` of the stack at inventory `key` to `crafter`. Returns
## {ok, copper, text}. Priced like the shop (each unit at the supply it
## meets), x the crafter's bonus; the goods go into the crafter's bin.
static func sell(player: CharacterData, crafter: String, key: Variant, qty: int) -> Dictionary:
	if not player.inventory.items.has(key):
		return {"ok": false, "copper": 0, "text": "You don't have that."}
	var row: Dictionary = player.inventory.items[key]
	var it: Item = row.item
	var id := String(it.id)
	if not wants(crafter, id):
		return {"ok": false, "copper": 0, "text": "%s has no use for %s." % [String(NAMES.get(crafter, crafter)).capitalize(), it.display_name]}
	qty = clampi(qty, 1, int(row.get("quantity", 1)))
	var copper := Market.sell(player, id, _base(player, it), qty)   # into town supply, unit by unit
	player.inventory.remove_item(key, qty)
	player.currency.add(copper)
	var b := bin(player, crafter)
	b[id] = int(b.get(id, 0)) + qty
	var sold: Dictionary = st(player).sold
	sold[crafter] = int(sold.get(crafter, 0)) + qty
	var town := TownStanding.st(player)
	town["help"] = float(town.get("help", 0.0)) + float(cfg().get("help_per_unit", 0.05)) * qty
	return {"ok": true, "copper": copper, "text": "Sold %d %s to %s for %s." % [qty, it.display_name, NAMES.get(crafter, crafter), Currency.format_copper(copper)]}

## Goods waiting in a crafter's bin.
static func waiting(player: CharacterData, crafter: String) -> int:
	var n := 0
	var b := bin(player, crafter)
	for id in b:
		n += int(b[id])
	return n

# ------------------------------------------------------------------ the week

## The Alchemist works the bin into extra brews for the shop: adds to `left`
## ({brew id: stock}). Leftovers go into town supply. Returns news lines.
static func alchemist_week(player: CharacterData, left: Dictionary) -> Array:
	var notes: Array = []
	if player == null or not enabled():
		return notes
	var b := bin(player, "alchemist")
	if b.is_empty():
		return notes
	var r: Dictionary = Market._recipes()
	var made := {}
	var cap := int(cfg().get("brew_max_extra", 6))
	var progress := true
	while progress:   # one brew at a time, round the shelf, so the extras spread out
		progress = false
		for brew in left:
			var ing: Dictionary = r.get(String(brew), {})
			if ing.is_empty() or int(made.get(brew, 0)) >= cap:
				continue
			var ok := true
			for id in ing:
				if int(b.get(String(id), 0)) < int(ing[id]):
					ok = false
					break
			if not ok:
				continue
			for id in ing:
				b[String(id)] = int(b[String(id)]) - int(ing[id])
				Market.add(player, String(id), -float(ing[id]))
			made[brew] = int(made.get(brew, 0)) + 1
			left[brew] = int(left[brew]) + 1
			progress = true
	_spill(player, b)
	if not made.is_empty():
		var bits: Array = []
		for brew in made:
			bits.append("%d %s" % [made[brew], _name(String(brew))])
		notes.append(String(cfg().get("news_brew", "From the goods you sold, the Alchemist brewed {list} for the shop.")).replace("{list}", ", ".join(bits)))
	return notes

## The Blacksmith's extra upgraded pieces this week, from the bin.
static func smith_extra(player: CharacterData) -> int:
	if player == null or not enabled():
		return 0
	var b := bin(player, "blacksmith")
	var n := waiting(player, "blacksmith")
	var per := maxi(1, int(cfg().get("smith_per_piece", 6)))
	var extra := mini(int(cfg().get("smith_max_extra", 3)), n / per)
	# use the goods: per piece, from the biggest piles first
	var need := extra * per
	while need > 0:
		var top := ""
		for id in b:
			if int(b[id]) > 0 and (top == "" or int(b[id]) > int(b[top])):
				top = String(id)
		if top == "":
			break
		b[top] = int(b[top]) - 1
		Market.add(player, top, -1.0)
		need -= 1
	_spill(player, b)
	return extra

static func smith_note(extra: int) -> String:
	if extra <= 0:
		return ""
	return String(cfg().get("news_smith", "From the goods you sold, the Blacksmith made {n} more upgraded piece(s) for the shop.")).replace("{n}", str(extra))

## What a crafter didn't use is already in town supply: clear the bin.
static func _spill(_player: CharacterData, b: Dictionary) -> void:
	b.clear()

static func _name(id: String) -> String:
	var it = ItemManager.get_item(id)
	return String(it.display_name) if it else id.capitalize()
