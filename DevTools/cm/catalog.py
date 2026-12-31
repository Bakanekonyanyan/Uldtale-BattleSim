"""How the content manager groups its sections, and a short guide for each one.

The sidebar shows CATEGORIES in order. A data file is found by its schema file
name (DevTools/schemas/<name>.json). A schema can override both with its own
"category" and "guide" keys; files in no category are listed under "Other".

GUIDES[name] = (what it is in the game, when to edit it).
"""
from __future__ import annotations

CATEGORIES = [
    ("Heroes", "Who the player can be: races, classes, backgrounds and how heroes grow.",
     ["races", "classes", "class_mechanics", "backgrounds", "regions", "talents", "thresholds", "weapon_arts", "armor_training"]),
    ("Combat & Enemies", "Skills, the battle rules and what the player fights.",
     ["skills", "combat", "combos", "status_effects", "damage_types", "enemy_archetypes", "elites", "summons", "spirits"]),
    ("Items & Gear", "Everything that goes in a bag or on a body.",
     ["weapons", "armors", "affixes", "consumables", "materials", "rarities"]),
    ("Town Services", "The shops and crafters in town.",
     ["shop", "packs", "market", "recipes", "blacksmith", "enchanting", "commissions"]),
    ("Expeditions", "Places to explore and what happens on the way down.",
     ["locations", "exploration", "explore_floors", "material_drops", "gear_drops", "encounters", "challenges", "omens", "boons", "rumours", "defeat"]),
    ("Progression & Economy", "Difficulty curves, ranks, gold and the race to the top.",
     ["progression", "ranks", "gold", "bounties", "ledger"]),
    ("Living World", "The calendar, NPC adventurers and how they think, talk and remember.",
     ["world", "adventurers", "personalities", "social", "temperament", "bonds", "chronicle"]),
    ("Game Text", "Lore and help text the player reads.",
     ["creation", "compendium"]),
]

GUIDES = {
    # Heroes
    "races": ("Each race adds to the class's base stats and sets elemental strengths and weaknesses. Shown on the Race page of character creation.",
              "Edit to tune a race's stats or add a new playable race (also add its lore in Creation)."),
    "classes": ("Every class, for heroes and enemies: base stats, growth per level, skills, weapons and armour. Enemies are a race plus a non-playable or boss class.",
                "Edit to add a class, change its skill list or growth, or rebalance a class (check with Balance sim)."),
    "backgrounds": ("Who the hero was before joining the Guild, picked at character creation. Each gives a small starting bonus.",
                    "Edit to add backgrounds or change their starting perks."),
    "regions": ("The map of Nyxarys: the town (Nexus), regions, their gods and towns (birthplaces) and race homelands.",
                "Edit to add birthplaces or regions. Locations point at a region."),
    "talents": ("Talent trees: 3 branches x 5 tiers per class, bought with talent points on level-up.",
                "Edit a class's tree. Every class needs all 3 branches."),
    "thresholds": ("Passives a hero gets while a raw attribute (base + gear) is at or above a value. Shown as hints on the level-up screen.",
                   "Edit to add attribute milestones or change when they kick in."),
    "weapon_arts": ("Weapon families and the arts each one unlocks as the hero's proficiency with that family grows.",
                    "Edit to add arts or change the proficiency level they need."),
    "armor_training": ("How heavy an armour each class is trained in, and whether it can use shields.",
                       "Edit when a new class or armour weight is added."),
    # Combat & Enemies
    "skills": ("Every skill, for heroes and enemies alike: cost, power, targets, statuses, combos. The math is in scenes/battle/BATTLE_MATH.md.",
               "Edit to add or tune skills. A class lists its skills in Classes; heroes learn them at levels 1, 3 and 6."),
    "combat": ("The battle rules: enemy intents and boss charge-ups, Break, the Link gauge, Perfect Guard and the attack/defend rhythm (MP/SP restores, skill cost scaling).",
               "Edit to change how fights feel overall. Run the Balance sim afterwards: small numbers here move every fight."),
    "combos": ("Set-up / payoff pairs: hitting a target that has the set-up status with the payoff deals extra damage.",
               "Edit to add combos or change their multipliers."),
    "status_effects": ("Tuning for each status (Burn, Soaked, Stun...): damage, duration, stacking. The list of statuses is the StatusEffect enum in code.",
                       "Edit to rebalance a status. New statuses need code too."),
    "damage_types": ("Physical damage types (slash / pierce / blunt): which weapon deals which, and each armour type's strengths and weaknesses.",
                     "Edit when adding a weapon or armour type."),
    "enemy_archetypes": ("Role templates for enemies and bosses (Brute, Caster...): which skills they draw, their tactics and stat shape. Also global enemy HP/damage scaling.",
                         "Edit to change how enemies behave or how tough they are overall."),
    "elites": ("Elite enemies and their affixes (Vampiric, Armoured...), which show up on skull tiles and as rumoured foes.",
               "Edit to add affixes or change how often elites appear."),
    "summons": ("Creatures heroes call into battle (Necromancer, Druid): how they act, how long they stay and how their stats follow the caster's.",
                "Edit to add a summon, then give a skill \"special\": {\"kind\": \"summon\", \"id\": ...} to call it."),
    "class_mechanics": ("Each class's signature mechanic: Grace for the Cleric, Arsenal for the Myrmidon, Bloodlust for the Berserker... what builds it, what spends it and its numbers.",
                        "Tune a class's feel: how fast its resource builds, what it pays out, its caps."),
    "spirits": ("Beast spirits a Beastmaster hosts: what each gives, what it costs each turn and its drawback. Kinship (+1 per turn) makes the gifts stronger.",
                "Edit to tune a spirit or add one, then give a skill \"special\": {\"kind\": \"host\", \"spirit\": ...}."),
    # Items & Gear
    "weapons": ("Weapon and off-hand bases: damage, stats, requirements. Rarity and enchantments are rolled on top.",
                "Edit to add weapons. Set its damage type in Damage Types."),
    "armors": ("Armour bases by type (cloth, leather, mail, plate) and slot.",
               "Edit to add armour pieces."),
    "affixes": ("Random affixes on weapons and armour: how many stat bonuses each rarity rolls and how big, crit chance and dodge affixes, the on-hit statuses, and the words and gods that name the item (\"Brilliant Dagger of the Grove\").",
                "Edit to add name words, put a status (like BLEED) into the on-hit pool, tune crit chance / dodge affixes, or change how strong each rarity's affixes are. Untick 'rolls' to take an affix out of the pool. The gods are fixed by the lore (edit only)."),
    "consumables": ("Potions, food and other usable items: what they restore or do, and whether they work in battle.",
                    "Edit to add items. Shop decides which ones are for sale; Recipes decides which can be brewed."),
    "materials": ("Crafting materials from monsters and gathering, used by the Alchemist, Blacksmith and Enchanter.",
                  "Edit to add a material. Material Drops decides where it comes from."),
    "rarities": ("Rarity tiers (Common to Legendary): their stat multiplier and colour.",
                 "Edit rarely - every item uses this."),
    # Town Services
    "shop": ("What the shop sells and the base price in copper. Weekly drift and world events move prices.",
             "Edit to change stock or prices."),
    "recipes": ("Alchemist recipes: ingredients (pack first, then stash), result and the rank needed.",
                "Edit to add recipes."),
    "blacksmith": ("Blacksmith tuning: upgrade costs and chances, reinforcement, tempering and salvage.",
                   "Edit to make gear upgrades cheaper or riskier."),
    "enchanting": ("The Enchanter: raise an item one rarity tier and add an enchantment. The material picks the effect; it can fail.",
                   "Edit to add enchantments or change costs and failure chances."),
    "packs": ("How much you can carry: base pack slots, the backpacks the shop sells, and the Overburdened penalty (Agility, Vitality and Fortitude) for carrying more. Loot over the limit is never lost.",
              "Edit to make packs bigger or cheaper, or the penalty harsher."),
    "market": ("The town market: a supply level for every material and monster part. Adventurers' hauls and your sales fill it, the town uses it up, and prices follow scarcity (what the shop and Guild pay, and potion prices). The blacksmith and alchemist stock the shop from it, and commissions ask for what's short.",
               "Edit to make prices swing more or less, or to retarget a good after adding a location (run tests/market_sim.tscn for suggested targets)."),
    "commissions": ("Shop commissions (bring X materials for a reward) and standing with each shop.",
                    "Edit to add commissions or change their rewards."),
    # Expeditions
    "locations": ("The places you can explore (Tower, Goblin Forest...): which enemies live there, floors, travel days, reward multiplier, background art.",
                  "Edit to add a location. Its enemies come from Races and Classes."),
    "material_drops": ("Which materials drop after waves and bosses, per enemy race and floor.",
                       "Edit when adding a material or a new enemy race."),
    "gear_drops": ("Gear worn by defeated enemies: the chance it drops and how good it is. Bosses always drop something.",
                   "Edit to change how often gear drops."),
    "encounters": ("Events between waves: helpers, wounded adventurers, rival thieves and saboteur ambushes.",
                   "Edit to add encounters or change how often they happen."),
    "challenges": ("Optional per-wave goals (win in 4 turns, no potions...). Met + won = bonus loot banked with the wave.",
                   "Edit to add challenges or change their rewards."),
    "exploration": ("Exploration mode: floor size, loops, chests, gathering spots, Elites and campfires per floor, the danger gauge, map completion weights and the Guild map trade. Floors are generated from each world's seed.",
                    "Edit to make floors bigger or richer, change how often fights happen, or what maps sell for."),
    "explore_floors": ("Exploration floors drawn by hand on a tile grid. Each replaces the generated floor for its location and floor, in every world.",
                       "Edit to make a boss floor or a set-piece floor: paint walls, paths, chests, Elites, doors, shortcuts, ledges and secrets."),
    "omens": ("Optional run modifiers picked when setting out: harder rules for more gold and materials.",
              "Edit to add omens or change their trade-offs."),
    "boons": ("Run boons: pick 1 of 3 after each boss. They last until the expedition ends.",
              "Edit to add boons or change their strength."),
    "rumours": ("Tavern rumours: named elites and hidden caches on specific floors.",
                "Edit to add rumours or change their rewards."),
    "defeat": ("What losing a battle costs: the Guild's rescue fee, injuries, and gear sent to Lost & Found.",
               "Edit to make defeat harsher or kinder."),
    # Progression & Economy
    "progression": ("Difficulty curves: XP per level, enemy and boss strength per floor, when class skills are learned. Calibrated by tools/balance.",
                    "Edit with care. Re-run tools/balance (career, calibrate) after changes."),
    "ranks": ("Adventurer ranks F to S: Guild Points needed, the promotion trial, party size, team slots and perks.",
              "Edit to change how fast players rank up or what each rank unlocks."),
    "gold": ("How gold scales with floor depth. Every gold source follows this curve.",
             "Edit to make the economy richer or tighter (check the economy sim)."),
    "bounties": ("The Guild bounty board: board settings, and templates for bounties (objective, floor, rank, rewards).",
                 "Edit to add bounty types or change deadlines and penalties."),
    "ledger": ("The Guild Ledger: renown and the race to be the top adventurer.",
               "Edit to change how renown is earned."),
    # Living World
    "world": ("The world clock: calendar, how long things take, Inn prices, shop restock and weekly world events.",
              "Edit to change the pace of the world."),
    "adventurers": ("NPC adventurers: roster generation, daily jobs, fates, Tavern social values, hiring and party settings.",
                    "Edit to change how NPCs live, level and hire out."),
    "personalities": ("Archetypes, drives, flaws, quirks and voice lines for every adventurer, and the player's own voice.",
                      "Edit to add personality types or write new lines (keep the {placeholders})."),
    "social": ("The social simulation: memories, gossip, grudges and debts, and NPC-to-NPC relationships.",
               "Edit to change how fast relationships form or fade."),
    "temperament": ("How personality traits play out: daily town scenes between adventurers and companion behaviour in battle.",
                    "Edit to add town scenes or tune trait effects."),
    "bonds": ("Companion bonds, duo techs and opinions.",
              "Edit to add duo techs or change how bonds grow."),
    "chronicle": ("The Chronicle and Legends: what the world remembers, epithets and epitaphs.",
                  "Edit to add chronicle lines or epithets."),
    # Game Text
    "creation": ("Character creation text: race and class pages, plus the short lore drops on each step.",
                 "Edit to write lore. Add a page here when you add a race or class."),
    "compendium": ("The in-game Compendium (help pages). BBCode, with placeholders that pull live numbers from the data files.",
                   "Edit to write help pages. Validate checks the placeholders."),
}

HOW_TO = [
    ("1", "Pick a section", "Choose a section in the sidebar, or type in the filter box above it."),
    ("2", "Pick an entry", "Choose an entry in the list (or New / Duplicate), then edit its form."),
    ("3", "Save", "Press Ctrl+S or Save all. Only changed files are written; a * marks unsaved sections."),
    ("4", "Check", "Validate checks every file instantly. Validate in Godot, Smoke test and Balance sim run the game headless."),
]


def name_of(schema) -> str:
    return (getattr(schema, "filename", "") or "").rsplit(".", 1)[0]


def category_of(schema) -> str:
    cat = schema.spec.get("category") if hasattr(schema, "spec") else None
    if cat:
        return cat
    n = name_of(schema)
    for title, _blurb, names in CATEGORIES:
        if n in names:
            return title
    return "Other"


def guide_of(schema) -> tuple:
    g = schema.spec.get("guide") if hasattr(schema, "spec") else None
    if isinstance(g, list) and len(g) == 2:
        return tuple(g)
    if isinstance(g, str):
        return (g, "")
    return GUIDES.get(name_of(schema), (schema.description or schema.file, ""))


def grouped(schemas) -> list:
    """[(category, blurb, [schema, ...]), ...] in sidebar order. Inside a category,
    schemas follow CATEGORIES' order, then their schema order."""
    out = []
    by_cat: dict = {}
    for s in schemas:
        by_cat.setdefault(category_of(s), []).append(s)
    for title, blurb, names in CATEGORIES:
        items = by_cat.pop(title, [])
        if items:
            items.sort(key=lambda s: (names.index(name_of(s)) if name_of(s) in names else 999, s.order, s.tab))
            out.append((title, blurb, items))
    for title, items in by_cat.items():      # custom or unknown categories
        out.append((title, "", sorted(items, key=lambda s: (s.order, s.tab))))
    return out
