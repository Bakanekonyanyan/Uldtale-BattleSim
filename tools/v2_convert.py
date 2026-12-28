"""Talents v2 conversion: rebuilds the 11 non-Paladin classes on the 8-tier
layout (docs/design/TALENTS_V2_CLASSES.md). Node data lives in tools/v2data.
Idempotent: a class already converted (its branch has start_skill) is skipped.
Run from the repo root: python3 tools/v2_convert.py"""
import json, re, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "v2data"))
import part1, part2, part3

DATA = {**part1.DATA, **part2.DATA, **part3.DATA}

START = {
 "Samurai": {"iai": "Iaido", "bushido": "Bushido", "kenjutsu": "Mystic Transfusion"},
 "Berserker": {"carnage": "Cleave", "bloodlust": "Blood Feast", "war_wolf": "Wolf's Frenzy"},
 "Monk": {"tiger": "Tiger Claw", "crane": "Crane Stance", "verdant_heart": "Mantis Strike"},
 "Myrmidon": {"arms_master": "Gauntlet Strike", "skirmisher": "Backstab", "mercenary": "Evasion"},
 "Shinobi": {"kage": "Smoke Bomb", "ninjutsu": "Water Dragon Jutsu", "tools": "Lightning Kunai"},
 "Druid": {"grove": "Thorn Lash", "alraune": "Wild Protection", "purifier": "Cleansing Rain"},
 "Cleric": {"battle_priest": "Bless", "restoration": "Healing Light", "inquisitor": "Smite"},
 "Kannagi": {"barrier_arts": "Spirit Barrier", "ancestral_spirits": "Ancestral Mending", "kotodama": "Wrath of the Ancients"},
 "Elementalist": {"conflux": "Blazing Ice Spear", "stormcalling": "Volcanic Thunder Storm", "fifth_element": "Arcane Clarity"},
 "Beastmaster": {"predator": "Host: Fenrisulfr", "behemoth": "Host: Behemoth", "rites": "Manticore Sting"},
 "Necromancer": {"curses": "Curse of Weakness", "binder": "Dark Bolt", "gravecaller": "Raise Dead"},
}
REUSE = {"Life Tap", "Hunter's Mark"}   # existing skills the new nodes grant

# (tier, max_rank, choice, kind) per LAYOUT slot
LAYOUT = [(2, 2, None, "p"), (4, 1, None, "s"), (5, 1, "mut4", "f4"), (5, 1, "mut4", "f4"), (5, 2, None, "p"),
          (6, 1, None, "s"), (6, 3, None, "p"), (7, 2, "cap7", "p"), (7, 2, "cap7", "p"), (7, 1, "mutS", "fS"), (7, 1, "mutS", "fS")]

def nid(name):
    return re.sub(r"[^a-z0-9]+", "_", name.lower().replace("'", "")).strip("_")

def convert(t, skills):
    added = []
    for cls, trees in DATA.items():
        for br, new in trees.items():
            b = t["branches"][cls][br]
            if b.get("start_skill"):
                continue
            b["start_skill"] = START[cls][br]
            old = t["nodes"][cls][br]
            out = {}
            for k, n in old.items():
                n = dict(n)
                ch = n.get("choice")
                if ch == "mut2":
                    n["fork"] = True
                    n["tier"] = 3
                elif ch == "mut5":
                    n["choice"] = "mut8"; n["fork"] = True; n["tier"] = 8
                elif int(n["tier"]) == 5:
                    n["tier"] = 8
                out[k] = n
            t4skill = None
            ids = set(k for c in t["nodes"][cls].values() for k in c)
            for (tier, mr, ch, kind), entry in zip(LAYOUT, new):
                name, desc = entry[0], entry[1]
                k = nid(name)
                if k in ids or k in out:
                    k = k + "_" + br
                assert k not in out and k not in ids, (cls, k)
                n = {"name": name, "tier": tier, "max_rank": mr, "description": desc}
                if ch: n["choice"] = ch
                if kind == "s":
                    sd, extra = entry[2], entry[3]
                    n["skill"] = name
                    if extra: n["effects"] = extra
                    if sd is not None:
                        assert name not in skills, ("skill clash", name)
                        skills[name] = sd
                        added.append(name)
                    else:
                        assert name in REUSE and name in skills, name
                    if tier == 4: t4skill = k
                else:
                    n["effects"] = entry[2]
                if kind == "f4":
                    n["requires"] = t4skill; n["fork"] = True
                if kind == "fS":
                    n["fork"] = True
                out[k] = n
            # tier order: base node, then forks
            t["nodes"][cls][br] = dict(sorted(out.items(), key=lambda kv: (int(kv[1]["tier"]), 1 if kv[1].get("requires") else 0)))
        v2 = t["settings"]["v2"]["classes"]
        if cls not in v2: v2.append(cls)
    rs = t["settings"].get("retired_skills", {})
    for cls, names in list(rs.items()):
        rs[cls] = [x for x in names if x not in REUSE]
    return added

if __name__ == "__main__":
    tp, sp = "data/talents.json", "data/skills.json"
    t = json.load(open(tp)); s = json.load(open(sp))
    added = convert(t, s["skills"])
    open(tp, "w").write(json.dumps(t, indent="\t", ensure_ascii=False) + "\n")
    open(sp, "w").write(json.dumps(s, indent="\t", ensure_ascii=False) + "\n")
    print("converted; new skills:", len(added))
