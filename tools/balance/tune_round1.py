"""Talents v2 balance pass, round 1 (docs/balance/TALENTS_V2_BALANCE.md).
Each change names the current value and fails if the data has moved on, so
the script is safe to re-read but runs once: python3 tools/balance/tune_round1.py"""
import json, sys

T, SK, CL = "data/talents.json", "data/skills.json", "data/classes.json"
t, s, c = json.load(open(T)), json.load(open(SK)), json.load(open(CL))
log = []

def eff(cls, br, node, typ, key, old, new, i=0):
    """Effect `i` of type `typ` on a node: key old -> new (key 'stats.x' for stats)."""
    es = [e for e in t["nodes"][cls][br][node]["effects"] if e["type"] == typ]
    e = es[i]
    if key.startswith("stats."):
        d, k = e["stats"], key[6:]
    else:
        d, k = e, key
    assert d.get(k) == old, (cls, br, node, key, d.get(k), old)
    d[k] = new
    log.append("%s/%s/%s %s %s: %s -> %s" % (cls, br, node, typ, key, old, new))

def skill(name, key, old, new, sub=None):
    d = s["skills"][name][sub] if sub else s["skills"][name]
    assert d.get(key) == old, (name, key, d.get(key), old)
    d[key] = new
    log.append("skill %s %s%s: %s -> %s" % (name, sub + "." if sub else "", key, old, new))

base_edits = []
def base(cls, key, old, new):
    d = c["playable"][cls]
    assert d[key] == old, (cls, key, d[key], old)
    d[key] = new
    base_edits.append((cls, key, old, new))
    log.append("class %s %s: %s -> %s" % (cls, key, old, new))

# ---------------------------------------------------------------- Elementalist
base("Elementalist", "base_vit", 8, 10)                     # dies in ~15 actor turns
eff("Elementalist", "fifth_element", "aether_sense", "damage", "mult", 0.015, 0.04)
eff("Elementalist", "fifth_element", "aether_form", "damage", "mult", 0.06, 0.1)
eff("Elementalist", "fifth_element", "aether_form", "damage", "user_mp_above", 0.99, 0.5)
eff("Elementalist", "fifth_element", "infinite_well", "stats", "stats.mind", 1, 3)
eff("Elementalist", "fifth_element", "spell_echo", "echo", "chance", 0.04, 0.06)
eff("Elementalist", "conflux", "heat_shield", "defense", "reduce", 0.01, 0.02)
skill("Flash Freeze", "power", 35, 45)
skill("Cinder Storm", "power", 35, 45)
skill("Glacial Prison", "power", 20, 30)
skill("Thunderhead", "power", 20, 30)
eff("Elementalist", "stormcalling", "downpour", "damage", "mult", 0.013, 0.03)
# ---------------------------------------------------------------- Druid
skill("Thorn Lash", "power", 30, 40)
skill("Bramble Lash", "power", 35, 40)
skill("Purge", "power", 20, 35)
skill("Briar Cage", "power", 25, 40)
eff("Druid", "purifier", "pure_spring", "status_resist", "chance", 0.013, 0.03)
eff("Druid", "purifier", "withering_rain", "overheal", "damage", 0.3, 0.6)
skill("Blossom Shield", "power", 20, 30)
skill("Alraune's Kiss", "power", 40, 45)
eff("Druid", "alraune", "photosynthesis", "regen", "mp", 0.01, 0.02)
eff("Druid", "alraune", "green_thumb", "heal_bonus", "mult", 0.01, 0.03)
# ---------------------------------------------------------------- Necromancer
skill("Dark Bolt", "power", 40, 45)
skill("Bone Spear", "power", 40, 45)
skill("Corpse Explosion", "power", 40, 50)
skill("Doom", "power", 60, 70)
eff("Necromancer", "gravecaller", "bone_harvest", "summons", "power", 0.03, 0.06)
eff("Necromancer", "gravecaller", "death_commands", "summons", "power", 0.05, 0.08)
eff("Necromancer", "gravecaller", "army_of_the_dead", "damage", "mult", 0.01, 0.025)
eff("Necromancer", "binder", "binding_mastery", "summons", "power", 0.017, 0.03)
eff("Necromancer", "curses", "wither", "defense", "reduce", 0.02, 0.03)
# ---------------------------------------------------------------- Beastmaster (Rites)
skill("Manticore Sting", "power", 20, 30)
skill("Spirit Walk", "power", 20, 30)
skill("Spirit Totem", "heal", 0.03, 0.05, sub="special")
eff("Beastmaster", "rites", "ancestral_hunt", "aura", "damage", 0.007, 0.02)
eff("Beastmaster", "rites", "spirit_council", "aura", "damage", 0.015, 0.03)
eff("Beastmaster", "rites", "spirit_council", "aura", "reduce", 0.01, 0.02)
eff("Beastmaster", "rites", "sacred_sting", "status_power", "mult", 0.1, 0.15)
# ---------------------------------------------------------------- Paladin (Crusader) / Cleric / Shinobi
skill("Dawnfall", "power", 45, 55)
eff("Paladin", "crusader", "zealots_charge", "damage", "mult", 0.06, 0.04)
del t["nodes"]["Paladin"]["crusader"]["zealots_charge"]["effects"][0]["with"]       # no longer two-handers only
log.append("Paladin/crusader/zealots_charge: +6% with a two-hander -> +4% with any weapon")
eff("Paladin", "crusader", "holy_fervor", "stats", "stats.critical_hit_rate", 0.03, 0.02)
del t["nodes"]["Paladin"]["crusader"]["holy_fervor"]["effects"][0]["with"]
log.append("Paladin/crusader/holy_fervor: +3% crit with a two-hander -> +2% with any weapon")
eff("Cleric", "inquisitor", "inquisition", "damage", "mult", 0.01, 0.025)
eff("Cleric", "inquisitor", "hunt_the_heretic", "damage", "mult", 0.025, 0.04, 0)
eff("Cleric", "inquisitor", "hunt_the_heretic", "damage", "mult", 0.025, 0.04, 1)
eff("Shinobi", "ninjutsu", "chakra_reserve", "stats", "stats.mind", 1, 3)
eff("Shinobi", "ninjutsu", "elemental_chain", "damage", "mult", 0.02, 0.03)
skill("Chain Lightning Jutsu", "power", 35, 42)
# ---------------------------------------------------------------- trims at the top
base("Berserker", "base_end", 12, 10)
eff("Berserker", "war_wolf", "blood_for_blood", "counter", "chance", 0.075, 0.05)
eff("Berserker", "war_wolf", "thick_skull", "stats", "stats.max_hp_pct", 0.03, 0.02)
eff("Samurai", "kenjutsu", "sword_reading", "stats", "stats.dodge", 0.015, 0.01)
eff("Samurai", "kenjutsu", "odachi_training", "damage", "mult", 0.013, 0.01)
eff("Samurai", "kenjutsu", "parry", "stats", "stats.dodge", 0.03, 0.02)
eff("Kannagi", "barrier_arts", "unbreakable_seal", "barrier", "reform", 0.25, 0.15)
eff("Monk", "crane", "untouchable", "on_dodge", "counter", 0.1, 0.06)
eff("Monk", "tiger", "killer_instinct", "damage", "mult", 0.03, 0.02)

if "--dry" not in sys.argv:
    for path, d in ((T, t), (SK, s)):
        open(path, "w").write(json.dumps(d, indent="\t", ensure_ascii=False) + "\n")
    txt = open(CL).read()   # hand-formatted: edit in place
    for cls, key, old, new in base_edits:
        at = txt.index('"%s": {' % cls)
        k = txt.index('"%s": %s,' % (key, old), at)
        assert k < txt.index("}", at), (cls, key)
        txt = txt[:k] + '"%s": %s,' % (key, new) + txt[k + len('"%s": %s,' % (key, old)):]
    open(CL, "w").write(txt)
print("\n".join(log))
print(len(log), "changes")
