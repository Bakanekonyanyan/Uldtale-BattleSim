"""Game formulas the previews use, kept free of Tk so they can be tested
anywhere. Each mirrors a GDScript function (named in its docstring)."""
from __future__ import annotations

import math
import random


def hero_cost(base: int, level: int, rhythm: dict) -> int:
    """BattleFormulas.skill_cost: heroes pay skill_cost_mult x listed, rising per level."""
    if base <= 0:
        return base
    return int(math.ceil(base * float(rhythm.get("skill_cost_mult", 1.0)) * (1.0 + float(rhythm.get("cost_per_level", 0.0)) * max(0, level - 1))))


def stat_range(cfg, ilvl):
    """RarityGenerator._roll_stat_modifiers: min..max of one stat bonus."""
    sv = cfg.get("stat_value", {})
    mb, xb = int(sv.get("min_base", 1)), int(sv.get("max_base", 3))
    lo = max(mb, int(mb + ilvl * float(sv.get("min_per_ilvl", 0.15))))
    hi = max(xb, int(xb + ilvl * float(sv.get("max_per_ilvl", 0.25))))
    return lo, hi


def status_range(cfg, rarity, ilvl):
    """RarityGenerator._calculate_status_chance: on-hit chance range, or None."""
    r = cfg.get("rarities", {}).get(rarity, {})
    b = r.get("status_bonus", [])
    if len(b) < 2:
        return None
    base = float(cfg.get("status_base", 0.1)) + ilvl * float(cfg.get("status_per_ilvl", 0.005))
    cap = float(r.get("status_cap", 1.0))
    return min(cap, base + float(b[0])), min(cap, base + float(b[1]))


def secondary_range(entry, ilvl):
    """RarityGenerator._roll_secondary: crit/dodge affix range."""
    v = entry.get("value", {})
    lo = float(v.get("min_base", 0.01)) + ilvl * float(v.get("min_per_ilvl", 0))
    hi = max(lo, float(v.get("max_base", 0.03)) + ilvl * float(v.get("max_per_ilvl", 0)))
    if "cap" in v:
        hi = min(hi, float(v["cap"]))
        lo = min(lo, hi)
    return lo, hi


def sample_name(cfg, rng: random.Random, rarity: str, base: str = "Longsword") -> str:
    """Rough sketch of EquipmentNamer: [status word] [bonus word] [stat word] [2nd stat word] base [of ...]."""
    r = cfg.get("rarities", {}).get(rarity, {})
    stats = [k for k, v in cfg.get("stats", {}).items() if not k.startswith("_") and v.get("rolls", True)]
    statuses = [k for k, v in cfg.get("statuses", {}).items() if not k.startswith("_") and v.get("rolls", True)]
    secs = [k for k, v in cfg.get("secondary", {}).items() if not k.startswith("_") and v.get("rolls", True)]
    gods = [k for k in cfg.get("gods", {}) if not k.startswith("_")]
    words, god = [], rng.choice(gods) if gods else ""
    sr = float(r.get("status_roll", 0))
    if statuses and (sr >= 1 or rng.random() < sr):
        st = rng.choice(statuses)
        words.append(rng.choice(cfg["statuses"][st].get("words", ["?"]) or ["?"]))
        god = cfg["statuses"][st].get("god") or god
    if secs and rng.random() < float(r.get("secondary_chance", 0)):
        words.append(rng.choice(cfg["secondary"][rng.choice(secs)].get("words", ["?"]) or ["?"]))
    picked = rng.sample(stats, min(len(stats), 2)) if stats and int(r.get("stats", 0)) > 0 else []
    if picked:
        words.append(rng.choice(cfg["stats"][picked[0]].get("prefixes", ["?"]) or ["?"]))
    if len(picked) > 1 and r.get("second_prefix"):
        words.append(rng.choice(cfg["stats"][picked[1]].get("second_prefixes", ["?"]) or ["?"]))
    name = " ".join(words + [base])
    verbs = cfg.get("gods", {}).get(god, {}).get("verbs", [])
    if r.get("suffix") and verbs:
        name += " of " + rng.choice(verbs)
    return name


def xp_to_next(xp: dict, level: int) -> int:
    """LevelSystem.calculate_xp_for_level."""
    n = level - 1
    return int(xp.get("base", 100) + xp.get("per_level", 0) * n + xp.get("per_level_sq", 0) * n * n)
