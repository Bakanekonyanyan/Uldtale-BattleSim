"""Talents v2 balance pass, round 2 (docs/balance/TALENTS_V2_BALANCE.md).
Each change names the current value and fails if the data has moved on, so
the script is safe to re-read but runs once: python3 tools/balance/tune_round2.py"""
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

# ---------------------------------------------------------------- debuffs the AI won't cast -> damage
skill("Purge", "type", "DEBUFF", "DAMAGE")
skill("Purge", "description", "Strip up to 2 buffs from a foe; earth damage for each removed.", "Earth damage to a foe, stripping up to 2 buffs; more damage for each one removed.")
skill("Briar Cage", "type", "DEBUFF", "DAMAGE")
skill("Briar Cage", "description", "Cage a foe in briars: for 3 turns it takes earth damage each time it acts.", "Earth damage to a foe and a cage of briars: for 3 turns it takes earth damage each time it acts.")
skill("Manticore Sting", "type", "DEBUFF", "DAMAGE")
skill("Spirit Walk", "type", "BUFF", "DAMAGE")
skill("Spirit Walk", "target", "SELF", "ENEMY")
skill("Spirit Walk", "power", 30, 40)
skill("Spirit Walk", "description", "Walk with the spirits: a quickening that steadies the host.", "Walk with the spirits and strike one foe beside them.")
skill("Elemental Overload", "type", "BUFF", "DAMAGE")
skill("Elemental Overload", "target", "SELF", "ENEMY")
skill("Elemental Overload", "power", 0, 45)
skill("Elemental Overload", "description", "Your next damage spell strikes as whichever element the foe resists least, +20%.", "Strike a foe with raw aether, and your next damage spell strikes as whichever element the foe resists least, +20%.")
# ---------------------------------------------------------------- fragile casters
base("Necromancer", "base_vit", 8, 10)
base("Druid", "base_vit", 10, 11)
eff("Necromancer", "gravecaller", "deaths_embrace", "summons", "power", 0.08, 0.1)
# ---------------------------------------------------------------- trims at the top
eff("Berserker", "bloodlust", "thirst", "lifesteal", "fraction", 0.03, 0.02)
eff("Berserker", "war_wolf", "thick_hide", "stats", "stats.max_hp_pct", 0.04, 0.03)
eff("Berserker", "war_wolf", "iron_will", "defense", "reduce", 0.04, 0.03)
skill("Counter Stance", "counter_power", 0.6, 0.5, sub="special")
skill("Kekkai", "reduce", 0.15, 0.1, sub="special")
skill("Raging Tiger", "hit_mult", 0.3, 0.27, sub="special")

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
