# res://ui/CrafterSellCard.gd
# "Sell materials" at the Alchemist and Blacksmith (CrafterTrade): an info
# card listing what you carry that the crafter uses, with Sell 1 / Sell all.
class_name CrafterSellCard
extends RefCounted

static func open(parent: Node, player: CharacterData, crafter: String, on_sold: Callable) -> InfoCard:
	var who := String(CrafterTrade.NAMES.get(crafter, crafter)).trim_prefix("the ")
	var bonus := int(round(float(CrafterTrade.cfg().get("pay_bonus", 0.25)) * 100))
	var card := InfoCard.open(parent, "Sell to the " + who,
		"They pay %d%% more than the shop for what they use, and turn it into shop stock when the week turns." % bonus, HudStyle.GOLD)
	_fill(card, player, crafter, on_sold)
	return card

static func _fill(card: InfoCard, player: CharacterData, crafter: String, on_sold: Callable) -> void:
	var sheet := card.body
	sheet.clear()
	var offers := CrafterTrade.offers(player, crafter)
	sheet.section("In your pack")
	if offers.is_empty():
		var some: Array = CrafterTrade.wanted(crafter).slice(0, 6).map(func(id): return CrafterTrade._name(String(id)))
		sheet.text("[i]Nothing they use. They buy things like %s.[/i]" % ", ".join(some), 15)
	for o in offers:
		var it: Item = o.item
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_l := HudStyle.label_in(HudStyle.F_TYPE, "%s  x%d" % [it.display_name, int(o.quantity)], 16, HudStyle.TEXT)
		name_l.custom_minimum_size = Vector2(220, 0)
		name_l.clip_text = true
		row.add_child(name_l)
		var price_l := HudStyle.label_in(HudStyle.F_BOLD, Currency.format_short(CrafterTrade.price(player, it)) + " ea", 15, HudStyle.GOLD)
		price_l.custom_minimum_size = Vector2(78, 0)
		row.add_child(price_l)
		for spec in [["Sell 1", 1], ["Sell all", int(o.quantity)]]:
			var b := Button.new()
			b.text = String(spec[0])
			HudStyle.command_button(b, 14)
			b.custom_minimum_size = Vector2(84, 30)
			var key = o.key
			var n := int(spec[1])
			b.pressed.connect(func():
				var r := CrafterTrade.sell(player, crafter, key, n)
				if on_sold.is_valid():
					on_sold.call(String(r.text))
				_fill(card, player, crafter, on_sold)
				card.refit())
			row.add_child(b)
		sheet.add_child(row)
	var waiting := CrafterTrade.waiting(player, crafter)
	if waiting > 0:
		sheet.section("This week", HudStyle.MOSS)
		var what := "brews for the shop" if crafter == "alchemist" else "upgraded gear for the shop"
		sheet.text("You've sold them %d goods this week. They'll turn them into %s when the week turns." % [waiting, what], 15)
