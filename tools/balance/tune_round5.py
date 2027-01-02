"""Talents v2 balance pass, round 5 (docs/balance/TALENTS_V2_BALANCE.md):
trims to the two sustain trees that the main-tree power factor can't reach.
Each change names the current value and fails if the data has moved on, so
the script is safe to re-read but runs once: python3 tools/balance/tune_round5.py"""
import json, sys

T = "data/talents.json"
t = json.load(open(T))
log = []

def eff(cls, br, node, typ, key, old, new, i=0):
    """Effect `i` of type `typ` on a node: key old -> new."""
    e = [e for e in t["nodes"][cls][br][node]["effects"] if e["type"] == typ][i]
    if e.get(key) == new:   # already applied (the script ran before this pass was added)
        return
    assert e.get(key) == old, (cls, br, node, key, e.get(key), old)
    e[key] = new
    log.append("%s/%s/%s %s %s: %s -> %s" % (cls, br, node, typ, key, old, new))

# War Wolf (90% boss wins with a -45% power factor): layered damage reduction and regen
eff("Berserker", "war_wolf", "iron_will", "defense", "reduce", 0.03, 0.02)
eff("Berserker", "war_wolf", "last_stand", "defense", "reduce", 0.12, 0.08)
eff("Berserker", "war_wolf", "wolfs_blood", "regen", "hp", 0.015, 0.01)
# Barrier Arts (87%): barrier power, damage reduction, regen
eff("Kannagi", "barrier_arts", "barrier_mastery", "skill", "power", 10, 6)
eff("Kannagi", "barrier_arts", "sanctuary", "defense", "reduce", 0.05, 0.03)
eff("Kannagi", "barrier_arts", "spirit_ward", "regen", "hp", 0.015, 0.01)

# second pass: the late-game halves of the same two trees
eff("Berserker", "war_wolf", "thick_hide", "stats", "stats", {"max_hp_pct": 0.03, "toughness": 2}, {"max_hp_pct": 0.025, "toughness": 2})
eff("Kannagi", "barrier_arts", "sacred_ground", "barrier", "regen", 0.0033, 0.0025)
eff("Kannagi", "barrier_arts", "unbreakable_seal", "barrier", "reform", 0.15, 0.1)

# round 6b, Kannagi's late sustain: Spite stacked toward its 90% cap (now 45%, class_mechanics.json)
eff("Kannagi", "kotodama", "spite_mastery", "mechanic", "spite_cut", 0.05, 0.03)
eff("Kannagi", "kotodama", "wrath_of_ages", "mechanic", "spite_cut", 0.1, 0.05)
eff("Kannagi", "barrier_arts", "spirit_ward", "mechanic", "spite_cut", 0.05, 0.03)

if "--dry" not in sys.argv:
    open(T, "w").write(json.dumps(t, indent="\t", ensure_ascii=False) + "\n")
print("\n".join(log))
print(len(log), "changes")
