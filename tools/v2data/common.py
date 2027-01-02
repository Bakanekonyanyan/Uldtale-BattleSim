"""Helpers for writing Talents v2 node data (tools/v2_convert.py).
A tree is a list of 11 new nodes in LAYOUT order:
  T2 passive(2), T4 skill, T5 fork A, T5 fork B, T5 passive(2), T6 skill,
  T6 passive(3), T7 capstone A(2), T7 capstone B(2), T7 start fork A, T7 start fork B
Each entry: (name, description, effects) for passives/forks, or
(name, description, skill_dict, extra_effects) for skills."""

def _c(c):
    if "with_" in c:
        c["with"] = c.pop("with_")
    return c
def D(mult, **c):   # deal more damage
    return {"type": "damage", "mult": mult, **_c(c)}
def DEF(reduce, **c):
    return {"type": "defense", "reduce": reduce, **_c(c)}
def ST(**stats):
    w = stats.pop("_with", None)
    e = {"type": "stats", "stats": stats}
    if w: e["with"] = w
    return e
def SK(skill, **m):
    return {"type": "skill", "skill": skill, **m}
def MU(skill, name, **kw):
    return {"type": "mutate", "skill": skill, "name": name, **kw}
def X(t, **kw):
    return {"type": t, **kw}
def MECH(**kw):
    return {"type": "mechanic", **kw}

def skill(name, desc, typ, target, power, ab="PHYSICAL", sp=0, mp=0, cd=3, dur=0, **kw):
    d = {"name": name, "description": desc, "ability_type": ab, "type": typ, "target": target,
         "category": "ADVANCED", "power": power, "duration": dur, "mp_cost": mp, "sp_cost": sp, "cooldown": cd}
    d.update(kw)
    return d
