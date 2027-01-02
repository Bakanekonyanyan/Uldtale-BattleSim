# res://scenes/ShopScene.gd - ENHANCED UX/UI
extends Control

enum ItemCategory { ALL, CONSUMABLES, WEAPONS, ARMOR, BUYBACK }

var player_character: CharacterData
var current_category: ItemCategory = ItemCategory.ALL
## "shop" (the Market shop) or "bazaar" (the Wandering Bazaar, ShopManager)
var mode := "shop"
var qty_spin: SpinBox
var qty_label: Label
var status_label: Label
var pack_button: Button
var pocket_button: Button

@onready var item_list = $UI/ItemList
@onready var sell_item_list = $UI/SellItemList
@onready var buy_button = $UI/BuyButton
@onready var sell_button = $UI/SellButton
@onready var sell_all_button = $UI/SellAllButton
@onready var exit_button = $UI/ExitButton
@onready var player_currency_label = $UI/PlayerCurrencyLabel
@onready var item_info_label = $UI/ItemInfoLabel

# Category tabs
var tab_container: HBoxContainer
var all_tab: Button
var consumables_tab: Button
var weapons_tab: Button
var armor_tab: Button
var buyback_tab: Button

func _ready():
	call_deferred("_town_greet")
	Log.debug("shop", "ShopScene: _ready called")
	
	# Enable multi-select
	if item_list:
		item_list.select_mode = TouchUI.multi_mode()
	if sell_item_list:
		sell_item_list.select_mode = TouchUI.multi_mode()
	
	setup_tabs()
	
	if not buy_button.pressed.is_connected(_on_buy_pressed):
		buy_button.pressed.connect(_on_buy_pressed)
	if exit_button:
		exit_button.pressed.connect(_on_exit_pressed)
	if item_list:
		item_list.item_clicked.connect(_on_shop_item_clicked)
	if sell_button:
		sell_button.text = "Sell Selected"
		sell_button.pressed.connect(_on_sell_pressed)
	if sell_all_button:
		sell_all_button.text = "Sell Whole Stacks"
		sell_all_button.pressed.connect(_on_sell_all_pressed)
	if sell_item_list:
		sell_item_list.item_clicked.connect(_on_sell_item_clicked)
	
	player_character = CharacterManager.get_current_character()
	if player_character == null:
		Log.debug("shop", "Error: No character selected")
		SceneManager.change_to_character_selection()
		return
	
	# Update buyback based on current floor
	ShopManager.clear_buyback_on_floor_change(player_character.current_floor)
	
	_apply_chrome()
	refresh_shop_display()
	refresh_sell_items()
	clear_item_info()
	
	Log.debug("shop", "ShopScene: Multi-select enabled")

var chrome: ScreenChrome

func _apply_chrome():
	chrome = ScreenChrome.attach(self, "Shop", _on_exit_pressed)
	exit_button.visible = false
	player_currency_label.visible = false
	ScreenChrome.tab_row(tab_container, Rect2(32, 72, 440, 36))
	var for_sale = $UI/ShopLabel
	for_sale.text = "For Sale"
	ScreenChrome.place(for_sale, Rect2(32, 114, 440, 24))
	for_sale.add_theme_color_override("font_color", ScreenChrome.MUTED)
	ScreenChrome.place(item_list, Rect2(32, 140, 440, 220))
	var pack_label = $UI/InventoryLabel
	pack_label.text = "Your Pack (sells for half value)"
	ScreenChrome.place(pack_label, Rect2(32, 372, 440, 24))
	pack_label.add_theme_color_override("font_color", ScreenChrome.MUTED)
	ScreenChrome.place(sell_item_list, Rect2(32, 398, 440, 226))
	ScreenChrome.place(item_info_label, Rect2(496, 72, 672, 430))
	item_info_label.bbcode_enabled = true
	item_info_label.fit_content = false   # a long description scrolls instead of running under the buttons
	item_info_label.scroll_active = true
	_build_qty_row()
	ScreenChrome.place(buy_button, Rect2(496, 576, 200, 44))
	ScreenChrome.place(sell_button, Rect2(712, 576, 200, 44))
	ScreenChrome.place(sell_all_button, Rect2(928, 576, 240, 44))
	var market := Button.new()   # the town market (Market.gd): what's scarce this week
	market.name = "MarketButton"
	market.text = "Market Report"
	market.tooltip_text = "What materials and monster parts fetch this week: adventurers' hauls and your sales fill the town, and it uses them up day by day."
	$UI.add_child(market)
	ScreenChrome.place(market, Rect2(496, 520, 200, 44))
	market.pressed.connect(func(): UiKit.info(self, "Town Market", Market.report_text(player_character), 520, 560))
	pocket_button = Button.new()
	pocket_button.text = "Pocket it"
	pocket_button.tooltip_text = "Steal one of the selected item. A crime: get caught and you're banned, and the watch may come."
	ScreenChrome.place(pocket_button, Rect2(496, 632, 200, 40))
	pocket_button.pressed.connect(_on_pocket_pressed)
	$UI.add_child(pocket_button)
	pack_button = Button.new()   # backpacks: more pack slots (Packs, data/packs.json)
	ScreenChrome.place(pack_button, Rect2(712, 632, 280, 40))
	pack_button.pressed.connect(_on_pack_pressed)
	$UI.add_child(pack_button)
	_update_pack_button()
	chrome.set_info(ScreenChrome.money_text(player_character))

## Amount to buy of each selected stackable item, with quick buttons.
func _build_qty_row() -> void:
	var ui = $UI
	qty_label = Label.new()
	qty_label.text = "Amount"
	ScreenChrome.place(qty_label, Rect2(496, 520, 70, 40))
	qty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.add_child(qty_label)
	qty_spin = SpinBox.new()
	qty_spin.min_value = 1
	qty_spin.max_value = 99
	qty_spin.value = 1
	ScreenChrome.place(qty_spin, Rect2(570, 520, 110, 40))
	qty_spin.value_changed.connect(func(_v): _show_selected())
	ui.add_child(qty_spin)
	var x := 692
	for q in [1, 5, 10]:
		var b := Button.new()
		b.text = "×%d" % q
		ScreenChrome.place(b, Rect2(x, 520, 64, 40))
		b.pressed.connect(func(): qty_spin.value = min(q, qty_spin.max_value))
		ui.add_child(b)
		x += 72
	var mx := Button.new()
	mx.text = "Max"
	ScreenChrome.place(mx, Rect2(x, 520, 72, 40))
	mx.pressed.connect(func(): qty_spin.value = qty_spin.max_value)
	ui.add_child(mx)
	status_label = Label.new()
	ScreenChrome.place(status_label, Rect2(32, 632, 440, 76))   # bottom left, under the lists: clear of the buttons
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	status_label.add_theme_color_override("font_color", ScreenChrome.MUTED)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_child(status_label)

## SceneManager: open as the Wandering Bazaar.
func set_mode(m: String) -> void:
	mode = m
	if qty_spin:
		qty_spin.value = 1
	if mode == "bazaar":
		if chrome:
			chrome.set_title(String(DataRegistry.get_data("bazaar").get("name", "Wandering Bazaar")))
		consumables_tab.text = "Materials"
		buyback_tab.visible = false
		$UI/ShopLabel.text = "This week only"
	_update_pack_button()
	refresh_shop_display()
	clear_item_info()

func setup_tabs():
	"""Setup category tabs with enhanced visuals"""
	tab_container = HBoxContainer.new()
	tab_container.position = Vector2(32, 8)
	
	all_tab = Button.new()
	all_tab.text = "All"
	all_tab.custom_minimum_size = Vector2(80, 32)
	all_tab.pressed.connect(func(): _on_category_changed(ItemCategory.ALL))
	tab_container.add_child(all_tab)
	
	consumables_tab = Button.new()
	consumables_tab.text = "Consumables"
	consumables_tab.custom_minimum_size = Vector2(100, 32)
	consumables_tab.pressed.connect(func(): _on_category_changed(ItemCategory.CONSUMABLES))
	tab_container.add_child(consumables_tab)
	
	weapons_tab = Button.new()
	weapons_tab.text = "Weapons"
	weapons_tab.custom_minimum_size = Vector2(90, 32)
	weapons_tab.pressed.connect(func(): _on_category_changed(ItemCategory.WEAPONS))
	tab_container.add_child(weapons_tab)
	
	armor_tab = Button.new()
	armor_tab.text = "Armor"
	armor_tab.custom_minimum_size = Vector2(80, 32)
	armor_tab.pressed.connect(func(): _on_category_changed(ItemCategory.ARMOR))
	tab_container.add_child(armor_tab)
	
	buyback_tab = Button.new()
	buyback_tab.text = "Buyback"
	buyback_tab.custom_minimum_size = Vector2(80, 32)
	buyback_tab.pressed.connect(func(): _on_category_changed(ItemCategory.BUYBACK))
	tab_container.add_child(buyback_tab)
	
	add_child(tab_container)
	
	_update_tab_visuals()

func _on_category_changed(category: ItemCategory):
	current_category = category
	_update_tab_visuals()
	refresh_shop_display()
	clear_item_info()

func _update_tab_visuals():
	"""Enhanced tab highlighting with background colors and borders"""
	ScreenChrome.set_active_tab([all_tab, consumables_tab, weapons_tab, armor_tab, buyback_tab], current_category)

func refresh_shop_display():
	"""Refresh shop items with enhanced formatting"""
	if item_list:
		item_list.clear()
		
		var index = 0
		
		# Show buyback items if buyback tab selected
		if current_category == ItemCategory.BUYBACK:
			var buyback_items = ShopManager.get_buyback_list()
			
			if buyback_items.is_empty():
				# Add placeholder message
				item_list.add_item("No items to buyback")
				item_list.set_item_disabled(0, true)
				item_list.set_item_custom_fg_color(0, Color(0.5, 0.5, 0.5))
			else:
				for buyback_data in buyback_items:
					var item = buyback_data["item"]
					var price = buyback_data["price"]
					var quantity = buyback_data["quantity"]
					
					var display_text = _format_shop_item(item, price, quantity)
					item_list.add_item(display_text)
					
					if item is Equipment:
						var rarity_color = ScreenChrome.rarity_color(item)
						item_list.set_item_custom_fg_color(index, rarity_color)
					
					# Store buyback data in metadata
					item_list.set_item_metadata(index, {
						"type": "buyback",
						"key": buyback_data["key"],
						"item": item,
						"price": price,
						"quantity": quantity
					})
					index += 1
			
			# Update button text for buyback
			if buy_button:
				buy_button.text = "Buyback Selected"
		else:
			# Regular shop items
			if buy_button:
				buy_button.text = "Buy Selected"
			
			# Add consumables if showing ALL or CONSUMABLES
			if current_category == ItemCategory.ALL or current_category == ItemCategory.CONSUMABLES:
				for c in ShopManager.consumables_for_sale(player_character, mode):
					var left := int(c.left)
					item_list.add_item("%s   (%s)" % [_format_shop_item(c.item, int(c.price)), "%d left" % left if left > 0 else "sold out"])
					if left <= 0:
						item_list.set_item_custom_fg_color(index, Color(0.5, 0.47, 0.5))
					item_list.set_item_metadata(index, {
						"type": "consumable",
						"id": String(c.id),
						"item": c.item,
						"price": int(c.price),
						"left": left
					})
					index += 1
			
			# Add equipment if showing ALL, WEAPONS, or ARMOR
			if current_category in [ItemCategory.ALL, ItemCategory.WEAPONS, ItemCategory.ARMOR]:
				var equipment_list = ShopManager.gear_for_sale(player_character, mode)
				for equip_data in equipment_list:
					var equipment = equip_data["equipment"]
					var price = equip_data["price"]
					var key = equip_data["index"]
					
					var should_show = false
					if current_category == ItemCategory.ALL:
						should_show = true
					elif current_category == ItemCategory.WEAPONS:
						should_show = equipment.slot in ["main_hand", "off_hand"]
					elif current_category == ItemCategory.ARMOR:
						should_show = equipment.slot in ["head", "chest", "hands", "legs", "feet"]
					
					if should_show:
						var display_text = _format_shop_item(equipment, price)
						item_list.add_item(display_text)
						
						var rarity_color = ScreenChrome.rarity_color(equipment)
						item_list.set_item_custom_fg_color(index, rarity_color)
						
						item_list.set_item_metadata(index, {
							"type": "equipment",
							"key": key,
							"item": equipment,
							"price": price
						})
						index += 1
	
	if player_currency_label and player_character:
		# Enhanced currency display with icon
		var copper = player_character.currency.copper
		var color = "#FFD700"  # Gold
		
		if copper < 100:
			color = "#FF6666"  # Red if low
		elif copper < 500:
			color = "#FFAA44"  # Orange if medium
		
		if chrome:
			chrome.set_info(ScreenChrome.money_text(player_character))
		player_currency_label.text = "[color=%s] Your Gold: %s[/color]" % [
			color,
			player_character.currency.get_formatted()
		]

func _format_shop_item(item: Item, price: int, quantity: int = 1) -> String:
	"""Format shop item display for better readability"""
	return ScreenChrome.item_row(item, quantity, price)

func refresh_sell_items():
	_update_pack_button()   # money changed
	"""Refresh sell items with enhanced formatting"""
	if sell_item_list:
		sell_item_list.clear()
		var index = 0
		
		if player_character.inventory.items.is_empty():
			# Add placeholder message
			sell_item_list.add_item("Your inventory is empty")
			sell_item_list.set_item_disabled(0, true)
			sell_item_list.set_item_custom_fg_color(0, Color(0.5, 0.5, 0.5))
		else:
			for item_id in player_character.inventory.items:
				var item_data = player_character.inventory.items[item_id]
				var item = item_data.item
				
				if item:
					var sell_value = ShopManager.sell_price(item, player_character)
					var display_text = _format_sell_item(item, sell_value, item_data.quantity)
					sell_item_list.add_item(display_text)
					
					if item is Equipment:
						var rarity_color = ScreenChrome.rarity_color(item)
						sell_item_list.set_item_custom_fg_color(index, rarity_color)
					
					index += 1

func _format_sell_item(item: Item, sell_value: int, quantity: int) -> String:
	"""Format sell item display for better readability"""
	return ScreenChrome.item_row(item, quantity, sell_value)

func _on_shop_item_clicked(index: int, _at_position: Vector2, _mouse_button_index: int):
	var metadata = item_list.get_item_metadata(index)
	if not metadata:
		return
	
	_show_selected()
	if _mouse_button_index == MOUSE_BUTTON_RIGHT:
		ItemCard.open(self, metadata["item"], player_character)

## The details panel for the clicked shop row; the amount box follows the
## stock of a single selected stackable item.
func _show_selected() -> void:
	var sel = item_list.get_selected_items()
	if sel.is_empty():
		return
	var metadata = item_list.get_item_metadata(sel[sel.size() - 1])
	if not metadata:
		return
	var stack: bool = metadata["type"] == "consumable"
	if qty_spin:
		qty_spin.editable = stack
		if stack:
			qty_spin.max_value = max(1, int(metadata.get("left", 1)))
	display_item_info(metadata["item"], metadata["price"], true)
	if pocket_button:
		pocket_button.tooltip_text = "Steal one (about %d%%). Caught: banned here, notoriety, and maybe the watch." % int(round(Outlaw.shoplift_chance(player_character, String(metadata["type"]) == "equipment") * 100))
	if stack and item_info_label:
		var q := int(qty_spin.value) if qty_spin else 1
		item_info_label.text += "\n[color=#bfb4c6]In stock this week: %d   ·   %d for %s[/color]" % [int(metadata.get("left", 0)), q, Currency.format_copper(int(metadata["price"]) * q)]

func _on_sell_item_clicked(index: int, _at_position: Vector2, _mouse_button_index: int):
	var item_id = player_character.inventory.items.keys()[index]
	var item = player_character.inventory.items[item_id].item
	
	display_item_info(item, ShopManager.sell_price(item, player_character), false)
	if _mouse_button_index == MOUSE_BUTTON_RIGHT:
		ItemCard.open(self, item, player_character, int(player_character.inventory.items[item_id].quantity))

func display_item_info(item: Item, price: int, is_buying: bool):
	"""Enhanced item info display"""
	if not item_info_label:
		return
	
	var info_text = ""
	
	if item_info_label is RichTextLabel:
		item_info_label.bbcode_enabled = true
		
		if item is Equipment:
			info_text = item.get_full_description()
			info_text += "\n\n"
		else:
			info_text = "[center][b][color=#FFD700]%s[/color][/b][/center]\n" % item.display_name
			info_text += "[color=#CCCCCC]%s[/color]\n\n" % item.description
			
			if item.item_type == Item.ItemType.CONSUMABLE:
				info_text += "[color=#00DDFF][b]EFFECT [/b][/color]\n"
				
				info_text += "[color=#9fe0a0]%s[/color]\n" % ItemTips.effect_line(item)
				info_text += "\n"
		
		# Show price with appropriate color
		if is_buying:
			var can_afford = player_character.currency.copper >= price
			var price_color = "#00FF00" if can_afford else "#FF4444"
			info_text += "[color=%s] Buy Price: %d copper[/color]" % [price_color, price]
		else:
			info_text += "[color=#FFD700] Sell Price: %d copper[/color]" % price
		
		item_info_label.text = info_text
	else:
		info_text = "%s\n\n%s\n\n" % [item.display_name, item.description]
		if is_buying:
			info_text += "Buy Price: %d copper" % price
		else:
			info_text += "Sell Price: %d copper" % price
		item_info_label.text = info_text

func clear_item_info():
	"""Enhanced empty state message"""
	if item_info_label:
		var empty_message = "[center][color=#888888][i]"
		
		match current_category:
			ItemCategory.BUYBACK:
				empty_message += "Select an item to buyback\n\n[color=#FFAA44]Tip: Items you sell are added here[/color]"
			_:
				empty_message += "Select an item to view details and pricing"
		
		empty_message += "[/i][/color][/center]"
		item_info_label.text = empty_message

## Steal one of the selected row (Outlaw.shoplift).
func _on_pocket_pressed() -> void:
	var sel = item_list.get_selected_items()
	if sel.is_empty():
		return
	var md = item_list.get_item_metadata(sel[sel.size() - 1])
	if not md or not String(md["type"]) in ["consumable", "equipment"]:
		status_label.text = "Not that."
		return
	var r = Outlaw.shoplift(player_character, mode, String(md.get("id", "")), int(md["key"]) if String(md["type"]) == "equipment" else -1)
	status_label.text = String(r.reason)
	refresh_shop_display()
	refresh_sell_items()
	clear_item_info()
	if r.get("arrested", false):
		status_label.text = await Outlaw.show_arrest(self, player_character)
	chrome.set_info(ScreenChrome.money_text(player_character))

func _on_buy_pressed():
	"""Buy the selected rows: `Amount` of each stackable item, one of each piece of gear."""
	var selected_items = item_list.get_selected_items()
	if selected_items.is_empty():
		return
	if Outlaw.banned(player_character, mode):
		status_label.text = "\"Out. You're not welcome here.\" (banned after being caught stealing)"
		return
	var q := int(qty_spin.value) if qty_spin else 1
	var rows: Array = []
	var total_cost := 0
	for item_index in selected_items:
		var metadata = item_list.get_item_metadata(item_index)
		if metadata:
			rows.append(metadata)
			if metadata["type"] == "consumable":
				total_cost += int(metadata["price"]) * min(q, max(0, int(metadata.get("left", 0))))
			else:
				total_cost += int(metadata["price"])
	if player_character.currency.copper < total_cost:
		UiKit.info(self, "Cannot Purchase", "[color=#FF4444]Not enough money![/color]\n\nNeed: %s\nHave: %s" % [Currency.format_copper(total_cost), Currency.format_copper(player_character.currency.copper)], 360)
		return
	var said: Array = []
	# gear by index, highest first, so earlier removals don't shift later ones
	var gear_rows: Array = rows.filter(func(r): return r["type"] == "equipment")
	gear_rows.sort_custom(func(a, b): return int(a["key"]) > int(b["key"]))
	rows = rows.filter(func(r): return r["type"] != "equipment") + gear_rows
	for row in rows:
		match row["type"]:
			"consumable":
				var r = ShopManager.buy_consumable(player_character, String(row["id"]), q, mode)
				said.append(String(r.reason))
			"equipment":
				var r = ShopManager.buy_gear(player_character, int(row["key"]), mode)
				said.append(String(r.reason))
			"buyback":
				var result = ShopManager.buyback_item(row["key"], 1)
				if result["success"]:
					player_character.currency.subtract(int(row["price"]))
					player_character.add_to_pack(result["item"], result["quantity"])
					said.append("Bought back %s." % row["item"].display_name)
	if status_label:
		status_label.text = " ".join(said) if said.size() <= 2 else "Bought %d things." % said.size()
	Sound.play("coin")
	if qty_spin:
		qty_spin.value = 1
	refresh_shop_display()
	refresh_sell_items()
	clear_item_info()

func _on_sell_pressed():
	"""Sell selected items (one of each) - FIXED"""
	var selected_items = sell_item_list.get_selected_items()
	if selected_items.is_empty():
		Log.debug("shop", "No items selected")
		return
	
	# Sort indices in DESCENDING order to avoid index shifting
	selected_items.sort()
	selected_items.reverse()
	
	var total_earned = 0
	var kept := 0
	
	for item_index in selected_items:
		# Re-fetch item keys EACH iteration
		var current_keys = player_character.inventory.items.keys()
		
		if item_index >= current_keys.size():
			Log.debug("shop", "Index %d out of range, skipping" % item_index)
			continue
		
		var item_id = current_keys[item_index]
		var item_data = player_character.inventory.items[item_id]
		var item = item_data.item
		if ItemFavorites.is_favorite(item):
			kept += 1
			continue
		var sell_value = ShopManager.sell_total(item, 1, player_character)   # town market: records the sale
		
		# Add to buyback BEFORE removing
		ShopManager.add_to_buyback(item, sell_value, 1)
		
		player_character.inventory.remove_item(item_id, 1)
		player_character.currency.add(sell_value)
		total_earned += sell_value
	
	refresh_sell_items()
	refresh_shop_display()
	clear_item_info()
	if kept > 0 and status_label:
		status_label.text = ItemFavorites.KEPT
	
	Log.debug("shop", "Sold %d items for %d copper" % [selected_items.size(), total_earned])

func _on_sell_all_pressed():
	"""Sell all selected items (full stacks) - FIXED"""
	var selected_items = sell_item_list.get_selected_items()
	if selected_items.is_empty():
		Log.debug("shop", "No items selected")
		return
	
	# Sort indices in DESCENDING order
	selected_items.sort()
	selected_items.reverse()
	
	var total_earned = 0
	var kept := 0
	
	for item_index in selected_items:
		# Re-fetch keys EACH iteration
		var current_keys = player_character.inventory.items.keys()
		
		if item_index >= current_keys.size():
			Log.debug("shop", "Index %d out of range, skipping" % item_index)
			continue
		
		var item_id = current_keys[item_index]
		var item_data = player_character.inventory.items[item_id]
		var item = item_data.item
		if ItemFavorites.is_favorite(item):
			kept += 1
			continue
		var quantity = item_data.quantity
		var stack_value = ShopManager.sell_total(item, quantity, player_character)   # a big stack lowers its own price
		var sell_value = int(ceil(float(stack_value) / max(1, quantity)))
		
		# Add to buyback BEFORE removing
		ShopManager.add_to_buyback(item, sell_value, quantity)
		
		player_character.inventory.remove_item(item_id, quantity)
		player_character.currency.add(stack_value)
		total_earned += stack_value
	
	refresh_sell_items()
	refresh_shop_display()
	clear_item_info()
	if kept > 0 and status_label:
		status_label.text = ItemFavorites.KEPT
	
	Log.debug("shop", "Sold all quantities of %d items for %d copper" % [selected_items.size(), total_earned])

func _on_exit_pressed():
	CharacterManager.save_character(player_character)
	SceneManager.change_to_town(player_character)

## The keeper greets you by your town standing (TownStanding).
func _town_greet() -> void:
	if player_character and status_label and status_label.text == "":
		status_label.text = TownStanding.greet(player_character, "shop")


## The next backpack for sale (Packs): name, slots and price on the button.
func _update_pack_button() -> void:
	if pack_button == null or player_character == null:
		return
	var n := Packs.next(player_character)
	pack_button.visible = mode != "bazaar"
	if n.is_empty():
		pack_button.text = "Pack: %d slots (the best)" % player_character.inventory.capacity
		pack_button.disabled = true
		pack_button.tooltip_text = "You carry the best pack there is."
		return
	pack_button.text = "%s +%d (%s)" % [String(n.get("name", "Backpack")), int(n.get("slots", 0)) - int(Packs.current(player_character).get("slots", 0)), Currency.format_short(int(n.get("price", 0)))]
	var w := Packs.why_not_buy(player_character)
	pack_button.disabled = w != ""
	pack_button.tooltip_text = "%s\nYour pack: %d slots -> %d. Carry more than it holds and you're Overburdened (Agility, Vitality and Fortitude drop).%s" % [
		String(n.get("description", "")), player_character.inventory.capacity, Packs.cfg().get("base_capacity", 50) + int(n.get("slots", 0)), "" if w == "" else "\n" + w]

func _on_pack_pressed() -> void:
	var r := Packs.buy(player_character)
	status_label.text = String(r.reason)
	chrome.set_info(ScreenChrome.money_text(player_character))
	refresh_sell_items()
