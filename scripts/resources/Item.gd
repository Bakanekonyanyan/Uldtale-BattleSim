# res://scripts/resources/Item.gd
#  FIXED: Renamed 'name' to 'display_name' to avoid Resource.name conflict

class_name Item
extends Resource

enum ItemType { CONSUMABLE, MATERIAL, TREASURE, INGREDIENT, WEAPON, ARMOR, KEY_ITEM }
enum ConsumableType { DAMAGE, HEAL, BUFF, DEBUFF, RESTORE, CURE, WARP, REVIVE }
enum TargetType { SELF, ALLY, ENEMY, ALL_ALLIES, ALL_ENEMIES }

@export var id: String
@export var display_name: String  #  RENAMED from 'name'
@export var description: String
@export var item_type: ItemType
@export var value: int
@export var stackable: bool = false
## Marked by the player (★): kept out of selling and salvaging. Saved with the item.
@export var favorite: bool = false
@export var max_stack: int = 1

# For consumables
@export var consumable_type: ConsumableType
@export var target_type: TargetType = TargetType.SELF
@export var effect_power: int
@export var effect_duration: int
@export var status_effect: Skill.StatusEffect = Skill.StatusEffect.NONE
@export var buff_type: String = ""
@export var poison_chance: float = 1.0
@export var combat_usable: bool = false
@export var effect_percent: float = 0.0
@export var is_percentage_based: bool = false
## RESTORE items: which pool they refill - "MP", "SP" or "BOTH".
## (Percentage restores used to refill both, so Mana and Stamina potions were identical.)
@export var restore_resource: String = "BOTH"
## Field items (WARP): what they do while exploring - "warp_town" or "warp_camp"
## (MapManager / ExploreScene). They do nothing in battle or from the inventory.
@export var field_use: String = ""

static func create_from_dict(item_id: String, data: Dictionary) -> Item:
	var item = Item.new()
	item.id = item_id
	item.display_name = data.name  #  Load into display_name
	item.description = data.description
	item.item_type = ItemType[data.item_type]
	item.value = data.get("value", 0)
	item.stackable = data.get("stackable", false)
	item.max_stack = data.get("max_stack", 1)
	
	if item.item_type == ItemType.CONSUMABLE:
		item.consumable_type = ConsumableType[data.consumable_type]
		item.combat_usable = data.get("combat_usable", false)
		
		if data.has("target_type"):
			item.target_type = TargetType[data.target_type]
		else:
			item.target_type = TargetType.SELF
		
		item.is_percentage_based = data.get("is_percentage_based", false)
		item.restore_resource = String(data.get("restore_resource", "BOTH")).to_upper()
		
		if item.is_percentage_based:
			item.effect_percent = data.get("effect_percent", 0.0)
			item.effect_power = 0
		else:
			item.effect_power = data.effect_power
			item.effect_percent = 0.0
		
		item.effect_duration = data.effect_duration
		
		if data.has("status_effect"):
			item.status_effect = Skill.StatusEffect[data.status_effect]
		
		item.buff_type = data.get("buff_type", "")
		item.poison_chance = data.get("poison_chance", 1.0)
		item.field_use = String(data.get("field_use", ""))
	
	return item

func use(user: CharacterData, targets: Array) -> String:
	if item_type != ItemType.CONSUMABLE:
		return "This item cannot be used in battle."
	
	var result = ""
	match consumable_type:
		ConsumableType.DAMAGE:
			result = deal_damage(user, targets)
		ConsumableType.HEAL:
			result = heal(user, targets)
		ConsumableType.BUFF:
			result = apply_buff(user, targets)
		ConsumableType.DEBUFF:
			result = apply_debuff(user, targets)
		ConsumableType.RESTORE:
			result = restore(user, targets)
		ConsumableType.CURE:
			result = cure_status(user, targets)
		ConsumableType.WARP:
			result = "%s only works while exploring." % display_name
		ConsumableType.REVIVE:
			result = revive(user, targets)
	
	return result

## REVIVE: bring knocked-out targets back with effect_percent of max HP
## (effect_power HP when not percentage based). Living targets are skipped.
func revive(_user: CharacterData, targets: Array) -> String:
	var raised: Array = []
	for t in targets:
		if t == null or t.current_hp > 0:
			continue
		if t.status_manager:
			t.status_manager.clear_all_effects()
		var hp: int = int(t.max_hp * effect_percent) if is_percentage_based else effect_power
		t.current_hp = clamp(hp, 1, t.max_hp)
		raised.append("%s (%d HP)" % [t.name, t.current_hp])
	if raised.is_empty():
		return "%s glimmers, but no one has fallen." % display_name
	return "%s raises %s!" % [display_name, ", ".join(raised)]

func heal(user: CharacterData, targets: Array) -> String:
	var total_heal = 0
	
	for target in targets:
		var heal_amount = 0
		
		if is_percentage_based:
			heal_amount = int(target.max_hp * effect_percent)
		else:
			heal_amount = effect_power
		
		target.heal(heal_amount)
		total_heal += heal_amount
	
	if is_percentage_based:
		return "%s restored %.0f%% HP (%d HP) to %d target(s)" % [
			display_name, effect_percent * 100, total_heal, targets.size()
		]
	else:
		return "%s healed %d HP to %d target(s)" % [display_name, total_heal, targets.size()]

func restore(user: CharacterData, targets: Array) -> String:
	var total_restore = 0
	
	for target in targets:
		var restore_amount = 0
		
		var do_mp = restore_resource in ["MP", "BOTH"]
		var do_sp = restore_resource in ["SP", "BOTH"]
		if is_percentage_based:
			if do_mp:
				restore_amount += target.restore_mp(int(target.max_mp * effect_percent))
			if do_sp:
				restore_amount += target.restore_sp(int(target.max_sp * effect_percent))
		else:
			if do_mp:
				restore_amount += target.restore_mp(effect_power)
			if do_sp:
				restore_amount += target.restore_sp(effect_power)
		
		total_restore += restore_amount
	
	var pool = "MP/SP" if restore_resource == "BOTH" else restore_resource
	if is_percentage_based:
		return "%s restored %.0f%% %s to %d target(s)" % [
			display_name, effect_percent * 100, pool, targets.size()
		]
	else:
		return "%s restored %d %s to %d target(s)" % [display_name, total_restore, pool, targets.size()]

func deal_damage(user: CharacterData, targets: Array) -> String:
	var total_damage = 0
	
	for target in targets:
		var damage = 0
		
		if is_percentage_based:
			damage = int(target.max_hp * effect_percent)
		else:
			damage = effect_power
		
		target.take_damage(damage)
		total_damage += damage
		
		if status_effect != Skill.StatusEffect.NONE:
			if poison_chance < 1.0:
				if RandomManager.randf() <= poison_chance:
					target.apply_status_effect(status_effect, effect_duration)
					return "%s dealt %d damage and inflicted %s!" % [
						display_name, total_damage, Skill.StatusEffect.keys()[status_effect]
					]
			else:
				target.apply_status_effect(status_effect, effect_duration)
				return "%s dealt %d damage and inflicted %s for %d turns!" % [
					display_name, total_damage, Skill.StatusEffect.keys()[status_effect], effect_duration
				]
	
	return "%s dealt %d damage to %d target(s)" % [display_name, total_damage, targets.size()]

## Item buff_type -> the attribute it raises.
const BUFF_STATS := {
	"ATTACK": Skill.AttributeTarget.STRENGTH, "DODGE": Skill.AttributeTarget.AGILITY,
	"SPEED": Skill.AttributeTarget.AGILITY, "DEFENSE": Skill.AttributeTarget.ENDURANCE,
	"MAGIC": Skill.AttributeTarget.INTELLIGENCE, "FAITH": Skill.AttributeTarget.FAITH,
	"FORTITUDE": Skill.AttributeTarget.FORTITUDE, "ARCANE": Skill.AttributeTarget.ARCANE,
	"PRECISION": Skill.AttributeTarget.DEXTERITY, "VIGOR": Skill.AttributeTarget.VITALITY,
}

func apply_buff(user: CharacterData, targets: Array) -> String:
	Log.debug("item", "[ITEM DEBUG] apply_buff called: %s | buff_type=%s | effect_percent=%.2f | effect_power=%d | duration=%d" % [
		display_name, buff_type, effect_percent, effect_power, effect_duration
	])
	
	var buff_value = 0
	if is_percentage_based:
		buff_value = int(effect_percent * 100)
	else:
		buff_value = effect_power
	
	var stat = BUFF_STATS.get(buff_type, Skill.AttributeTarget.NONE)
	for target in targets:
		if stat != Skill.AttributeTarget.NONE:
			target.apply_buff(stat, buff_value, effect_duration)
			Log.debug("item", "[ITEM DEBUG] Applied %s buff: +%d for %d turns" % [Skill.AttributeTarget.keys()[stat], buff_value, effect_duration])
		else:
			Log.debug("item", "[ITEM DEBUG] WARNING: Unknown buff_type '%s'" % buff_type)
	
	if is_percentage_based:
		return "%s applied %s buff (+%.0f%%) to %d target(s) for %d turns" % [
			display_name, buff_type, effect_percent * 100, targets.size(), effect_duration
		]
	else:
		return "%s applied %s buff (+%d) to %d target(s) for %d turns" % [
			display_name, buff_type, buff_value, targets.size(), effect_duration
		]

func apply_debuff(user: CharacterData, targets: Array) -> String:
	for target in targets:
		if status_effect != Skill.StatusEffect.NONE:
			target.apply_status_effect(status_effect, effect_duration)
	return "%s applied debuff to %d target(s)" % [display_name, targets.size()]

func cure_status(user: CharacterData, targets: Array) -> String:
	Log.debug("item", "[ITEM DEBUG] cure_status called: %s | status_effect=%s | effect_power=%d | is_percentage=%s" % [
		display_name, 
		Skill.StatusEffect.keys()[status_effect] if status_effect != Skill.StatusEffect.NONE else "ALL",
		effect_power,
		is_percentage_based
	])
	
	var heal_amount = 0
	if is_percentage_based and effect_percent > 0:
		heal_amount = int(targets[0].max_hp * effect_percent) if not targets.is_empty() else 0
	elif effect_power > 0:
		heal_amount = effect_power
	
	for target in targets:
		if status_effect != Skill.StatusEffect.NONE:
			if target.status_manager and target.status_manager.active_effects.has(status_effect):
				var msg = target.status_manager.remove_effect(status_effect)
				Log.debug("item", "[ITEM DEBUG] Removed specific effect: %s" % msg)
			else:
				Log.debug("item", "[ITEM DEBUG] Target does not have %s" % Skill.StatusEffect.keys()[status_effect])
		else:
			if target.status_manager:
				target.status_manager.clear_all_effects()
				Log.debug("item", "[ITEM DEBUG] Cleared all status effects")
		
		if heal_amount > 0:
			target.heal(heal_amount)
			Log.debug("item", "[ITEM DEBUG] Healed %d HP" % heal_amount)
	
	var result = ""
	if status_effect != Skill.StatusEffect.NONE:
		result = "%s cured %s" % [display_name, Skill.StatusEffect.keys()[status_effect]]
	else:
		result = "%s cured all status effects" % display_name
	
	if heal_amount > 0:
		if is_percentage_based:
			result += " and healed %.0f%% HP (%d HP)!" % [effect_percent * 100, heal_amount]
		else:
			result += " and healed %d HP!" % heal_amount
	else:
		result += "!"
	
	return result
