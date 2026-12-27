"""Talents v2 draft generator: docs/design/talents_v2/<Class>.md + README.md.

Kept nodes come from data/talents.json, placed in the 8-tier layout; new nodes
are the hand-written drafts in tools/talents_v2_spec.py. Run from the repo root:
    python3 tools/talents_v2_draft.py
"""
import json, os, re, sys, collections
sys.path.insert(0, os.path.dirname(__file__))
from talents_v2_spec import CLASSES, NEW_EFFECTS, B

T = json.load(open("data/talents.json"))
SK = json.load(open("data/skills.json")); SK = SK.get("skills", SK)
OUT = "docs/design/talents_v2"
os.makedirs(OUT, exist_ok=True)

def pct(v): return "%g%%" % round(v * 100, 1)

def cond(e):
    c = []
    if "with" in e: c.append("with a " + e["with"].replace("_", " "))
    if "element" in e: c.append(e["element"].capitalize())
    if "elements" in e: c.append("/".join(x.capitalize() for x in e["elements"]))
    if "damage_type" in e: c.append(e["damage_type"].capitalize() + " hits")
    if "ability" in e: c.append(e["ability"].lower() + " attacks")
    if "skill" in e and e.get("type") != "skill": c.append(e["skill"])
    if "target_status" in e: c.append("vs " + e["target_status"].capitalize())
    if "user_hp_below" in e: c.append("below %s HP" % pct(e["user_hp_below"]))
    if "target_hp_below" in e: c.append("vs foes below %s HP" % pct(e["target_hp_below"]))
    if e.get("weak_spot"): c.append("on weak spots")
    if e.get("guarding"): c.append("while shielding an ally")
    return (" (" + ", ".join(c) + ")") if c else ""

def describe(n):
    out = []
    for e in n.get("effects", []):
        t = e.get("type")
        if t == "stats":
            out.append(", ".join(("+%s " % pct(v) if abs(v) < 1 else "+%g " % v) + k.replace("_", " ") for k, v in e["stats"].items()))
        elif t == "damage": out.append("+%s damage%s" % (pct(e["mult"]), cond(e)))
        elif t == "defense": out.append("−%s damage taken%s" % (pct(e["reduce"]), cond(e)))
        elif t == "heal_bonus": out.append("+%s healing" % pct(e["mult"]))
        elif t == "lifesteal": out.append("lifesteal %s%s" % (pct(e["fraction"]), cond(e)))
        elif t == "status_chance": out.append("+%s status chance" % pct(e["chance"]))
        elif t == "combo": out.append("%s combo +%g×" % (e["combo"].replace("_", " ").title(), e["bonus"]))
        elif t == "regen": out.append("regen " + ", ".join("%s %s" % (pct(e[p]), p.upper()) for p in ("hp", "mp", "sp") if e.get(p)) + "/turn")
        elif t == "mechanic": out.append(e.get("text", "class mechanic"))
        elif t == "skill":
            bits = ["%+d %s" % (e[f], f.replace("_", " ")) for f in ("power", "cooldown", "duration", "mp_cost", "sp_cost") if f in e]
            out.append("%s: %s" % (e["skill"], ", ".join(bits)))
        elif t == "summons":
            out.append(", ".join("summons %s %s" % (k.replace("_", " "), e[k]) for k in e if k != "type"))
        elif t == "spirit":
            out.append(", ".join("%s %s" % (k.replace("_", " "), e[k]) for k in e if k != "type"))
        elif t == "mutate":
            b = []
            if "target" in e: b.append({"ALL_ENEMIES": "hits every foe", "ALL_ALLIES": "reaches every ally", "ENEMY": "one foe", "ALLY": "one ally"}.get(e["target"], e["target"]))
            if e.get("power_mult", 1) != 1: b.append("%s power" % pct(e["power_mult"]))
            if e.get("add_status"): b.append("adds " + "/".join(s.capitalize() for s in e["add_status"]))
            if e.get("set_status"): b.append("inflicts " + "/".join(s.capitalize() for s in e["set_status"]))
            if e.get("add_element"): b.append("becomes " + e["add_element"].capitalize())
            if e.get("turn_delay"): b.append("knocks back %+d" % e["turn_delay"])
            if e.get("hp_cost"): b.append("costs %s HP" % pct(e["hp_cost"]))
            for k, v in e.get("after_use", {}).items(): b.append("after use: %s %s" % (k.replace("_", " "), v))
            for k, v in e.get("special", {}).items(): b.append("%s %s" % (k, v))
            out.append("%s: %s" % (e["skill"], ", ".join(b)))
        else: out.append(t)
    return "; ".join(out)

def skill_line(name):
    s = SK.get(name, {})
    cost = " / ".join(x for x in ["%s MP" % s["mp_cost"] if s.get("mp_cost") else "", "%s SP" % s["sp_cost"] if s.get("sp_cost") else ""] if x)
    return "%s%s" % (s.get("description", ""), (" (%s, cooldown %s)" % (cost, s.get("cooldown", 0))) if cost else "")

def esc(s): return s.replace("|", "/")

LAYOUT = [  # (tier, label, ranks) for the 11 new nodes, in spec order
    (2, "passive", 2), (4, "**skill**", 1), (5, "*fork*", 1), (5, "*fork*", 1), (5, "passive", 2),
    (6, "**skill**", 1), (6, "passive", 3), (7, "*capstone*", 2), (7, "*capstone*", 2), (7, "*fork* (start)", 1), (7, "*fork* (start)", 1)]

tag_use = collections.defaultdict(list)
for cls, cd in CLASSES.items():
    lines = ["# %s: talents v2 (DRAFT)" % cls, "",
             "Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.", ""]
    if cd.get("notes"):
        lines += ["**Notes:** " + cd["notes"], ""]
    for br, bd in cd["trees"].items():
        binfo = T["branches"][cls][br]
        nodes = T["nodes"][cls][br]
        lines += ["## %s: \"%s\"" % (binfo["name"], binfo["description"]), "",
                  "| Tier | Node | Ranks | Effect | Tags |", "|---|---|---|---|---|"]
        rows = []
        st = bd["start"]
        rows.append((0, "start", "**%s** (skill)%s" % (st, "" if st in SK else " [new]"), "—", esc(skill_line(st) if st in SK else bd.get("start_text", "")), ""))
        for k, n in nodes.items():
            old = n["tier"]; ch = n.get("choice", "")
            if n.get("skill"):
                tier = 8 if old == 5 else old
                rows.append((tier, "skill", "**%s** (%s) [kept]" % (n["name"], "ultimate" if old == 5 else "skill"), "1", esc(skill_line(n["skill"])), ""))
            else:
                tier = {"mut5": 8}.get(ch, old)
                lab = {"mut2": "*fork* ", "t4": "*choice* ", "mut5": "*fork* "}.get(ch, "")
                rows.append((tier, "p", "%s%s [kept]" % (lab, n["name"]), str(n.get("max_rank", 1)), esc(describe(n)), ""))
        assert len(bd["new"]) == 11, (cls, br, len(bd["new"]))
        for (tier, lab, rk), (name, text, tags) in zip(LAYOUT, bd["new"]):
            for t in tags:
                if t.startswith("NEW:"): tag_use[t[4:]].append("%s: %s" % (cls, name))
            if lab == "**skill**":
                node = "**%s** (skill) [new]" % name
                text = text.replace("**Skill.** ", "")
            else:
                node = "%s%s [new]" % ("" if lab == "passive" else lab + " ", name)
            rows.append((tier, "n", node, str(rk), esc(text), ", ".join("`%s`" % t.replace("NEW:", "fx:") for t in tags)))
        rows.sort(key=lambda r: (r[0], 0 if "(skill)" in r[2] or "(ultimate)" in r[2] else 1))
        for r in rows:
            lines.append("| %s | %s | %s | %s | %s |" % ("start" if r[0] == 0 else r[0], r[2], r[3], r[4], r[5]))
        lines.append("")
    open(os.path.join(OUT, "%s.md" % cls), "w").write("\n".join(lines) + "\n")

# README: the roll-up of new effect types
r = ["# Talents v2: all classes (DRAFT)", "",
     "Rules and the Paladin: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). One file per class here. Generated by `tools/talents_v2_draft.py` from `data/talents.json` (kept nodes) and `tools/talents_v2_spec.py` (new nodes): edit the spec and re-run.", "",
     "**Overload rule (all classes):** an overload rank on a passive is worth **35% of a normal rank** (rounded to taste); on a skill node, **+5% power** (or healing / ward / duration power). The 85% diminishing return applies on top. Individual nodes can override this later during balancing.", "",
     "## Classes", ""]
for cls in ["Paladin"] + list(CLASSES):
    r.append("- [%s](%s)" % (cls, "../TALENTS_V2_PALADIN.md" if cls == "Paladin" else "%s.md" % cls))
r += ["", "## New effect types the drafts need", "",
      "Grouped by how they'd be built. **Built** = already exists (from the Paladin pass). Count = how many draft nodes use it.", "",
      "| Effect | What it does | Status | Count | Used by (examples) |", "|---|---|---|---|---|"]
for key, (what, status) in sorted(NEW_EFFECTS.items(), key=lambda kv: (kv[1][1] != B, -len(tag_use.get(kv[0], [])))):
    uses = tag_use.get(key, [])
    r.append("| `%s` | %s | %s | %d | %s |" % (key, what, status, len(uses), "; ".join(uses[:4]) + (" …" if len(uses) > 4 else "")))
missing = sorted(set(tag_use) - set(NEW_EFFECTS))
if missing:
    r += ["", "Unlisted tags: " + ", ".join(missing)]
r += ["", "## Built: core effect data keys", "",
      "Talent effects (`data/talents.json`, per rank; full list in the `TalentManager.gd` header):", "",
      "- `on_crit` {hp, mp, sp, party_sp}; `on_dodge` {hp, mp, sp, counter}; `counter` {chance, power}; `extra_hit` {chance, mult}; `next_crit` (first hit of a battle)",
      "- `on_kill` also takes `extra_action: true` (act again, once a round) and `cooldown: {skill, cut, by}` (cut 99 = reset)",
      "- `status_power` {status/statuses, mult, leech}; `status_duration` {statuses, turns}; `dot_spread` {statuses}: statuses remember who applied them",
      "- `save` with `self: true`; `heal_bonus` with `target_hp_below`",
      "- conditions: `user_hp_above`, `user_mp_above`, `user_sp_above`, `area`, `first_action`, `first_hit`, `target_not_acted`",
      "- scaling on damage/defense: `per_round`, `focus` (hits in a row on one foe), `per_status`, each with `max`", "",
      "Skill specials (`special` in `data/skills.json` or a mutation; full list in the `SkillSpecials.gd` header):", "",
      "- `hits` + `hit_mult`; `extra_targets` + `extra_mult`; `bounce` + `falloff`",
      "- `act_first`; `counter_turns` + `counter_power`; `dodge_counter_turns`; `next_crit`; `no_dodge` (for `duration` turns)", ""]
mech = collections.Counter()
for cls, cd in CLASSES.items():
    for br, bd in cd["trees"].items():
        for name, text, tags in bd["new"]:
            if "mech" in tags: mech[cls] += 1
r += ["", "## Class-mechanic code", "", "Nodes tagged `mech` need new keys in that class's mechanic script (or, for classes without one, its system):", "",
      ", ".join("%s %d" % kv for kv in mech.most_common()), ""]
open(os.path.join(OUT, "README.md"), "w").write("\n".join(r) + "\n")
print("wrote", len(CLASSES), "classes;", sum(len(v) for v in tag_use.values()), "NEW-tag uses;", len(tag_use), "types")
