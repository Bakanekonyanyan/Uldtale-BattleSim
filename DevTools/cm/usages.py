"""Where-used: every place in the data that refers to an entry, and renaming
those references along with the entry.

An entry "owns" one or more dropdown sources (a skill owns "skills", a material
owns "materials" and "items"...). A reference is any value of a field whose
source is one of those - a skill list, a map key, a column, an effect's
"skill" - plus entries of sections whose ids must come from that source
(key_source, e.g. Affixes > Status affixes keyed by status name).
"""
from __future__ import annotations

from dataclasses import dataclass, field as dc_field
from typing import Callable

from .project import EntryRef, Project
from .schema import Field

# (tab, section label) -> the sources its entry ids feed
OWNERS = {
    ("Skills", "Skills"): {"skills"},
    ("Weapons", "Weapons"): {"weapons", "equipment", "items"},
    ("Armors", "Armors"): {"armors", "equipment", "items"},
    ("Consumables", "Consumables"): {"consumables", "items"},
    ("Materials", "Materials"): {"materials", "items"},
    ("Classes", "Classes"): {"classes", "playable_classes", "enemy_classes"},
    ("Races", "Races"): {"races", "playable_races", "enemy_races"},
    ("Combos", "Combos"): {"combos"},
    ("Summons", "Summons"): {"summons"},
    ("Spirits", "Spirits"): {"spirits"},
    ("Adventurers", "Traits"): {"traits"},
    ("Personalities", "Archetypes"): {"archetypes"},
    ("Regions", "Region"): {"regions"},
    ("Affixes", "Gods"): {"gods"},
    ("Rarities", "Rarities"): {"rarities", "rarities_lower"},
    ("Status Effects", "Status effects"): {"gd:StatusEffect", "status_effects"},
    ("Ranks", "Ranks"): {"ranks"},
    ("Locations", "Locations"): {"locations"},
    ("Recipes", "Recipes"): {"recipes"},
}


@dataclass
class Usage:
    tab: str                 # file (tab) that holds the reference
    ref: EntryRef            # entry that holds it
    where: str               # field path inside the entry, e.g. "effects[2].skill"
    replace: Callable[[str], None] = dc_field(repr=False)   # point the reference at a new id

    def label(self) -> str:
        return self.ref.label() if self.ref.key is not None else self.ref.tab


def owned_sources(project: Project, ref: EntryRef) -> set:
    sec = project.section(ref)
    return set(OWNERS.get((ref.tab, sec.label), set()))


def _matches(f: Field, value, key: str) -> bool:
    if not isinstance(value, str):
        return False
    if f.case in ("lower", "upper"):
        return value.lower() == key.lower()
    return value == key


def _cased(f: Field, new: str) -> str:
    return new.lower() if f.case == "lower" else new.upper() if f.case == "upper" else new


def find(project: Project, ref: EntryRef) -> list[Usage]:
    """Every reference to `ref` in every file (not counting the entry itself)."""
    if ref.key is None:
        return []
    sources = owned_sources(project, ref)
    if not sources:
        return []
    key = str(ref.key)
    out: list[Usage] = []

    def walk(f: Field, value, path: str, holder, slot, tab, entry_ref):
        if value is None:
            return
        t = f.type
        if f.source in sources:
            if t in ("enum", "ref", "str", "text") and _matches(f, value, key):
                out.append(Usage(tab, entry_ref, path, lambda new, h=holder, s=slot, fl=f: h.__setitem__(s, _cased(fl, new))))
                return
            if t in ("enum_list", "ref_list", "enum_multi"):
                if isinstance(value, list):
                    for i, x in enumerate(value):
                        if _matches(f, x, key):
                            out.append(Usage(tab, entry_ref, f"{path}[{i + 1}]", lambda new, h=value, s=i, fl=f: h.__setitem__(s, _cased(fl, new))))
                elif _matches(f, value, key):
                    out.append(Usage(tab, entry_ref, path, lambda new, h=holder, s=slot, fl=f: h.__setitem__(s, _cased(fl, new))))
                return
        if t == "map" and isinstance(value, dict):
            for k in list(value.keys()):
                if f.key is not None and f.key.source in sources and _matches(f.key, k, key):
                    out.append(Usage(tab, entry_ref, f"{path}[{k}]", lambda new, d=value, old=k, fl=f.key: _rename_key(d, old, _cased(fl, new))))
                if f.value is not None:
                    walk(f.value, value[k], f"{path}[{k}]", value, k, tab, entry_ref)
        elif t == "table" and isinstance(value, list):
            for i, row in enumerate(value):
                if isinstance(row, dict):
                    for c in f.columns:
                        if c.name in row:
                            walk(c, row[c.name], f"{path}[{i + 1}].{c.name}", row, c.name, tab, entry_ref)
        elif t == "object" and isinstance(value, dict):
            for sub in f.fields:
                if sub.name in value:
                    walk(sub, value[sub.name], f"{path}.{sub.name}", value, sub.name, tab, entry_ref)
        elif t == "object_list" and isinstance(value, list):
            for i, item in enumerate(value):
                if isinstance(item, dict):
                    for sub in f.fields_for(item):
                        if sub.name in item:
                            walk(sub, item[sub.name], f"{path}[{i + 1}].{sub.name}", item, sub.name, tab, entry_ref)
        elif t == "list" and isinstance(value, list) and f.item is not None:
            for i, x in enumerate(value):
                walk(f.item, x, f"{path}[{i + 1}]", value, i, tab, entry_ref)
        elif t == "list" and f.item is not None and f.spec.get("allow_single"):
            walk(f.item, value, path, holder, slot, tab, entry_ref)

    for s in project.schemas:
        for si, sec in enumerate(s.sections):
            keyed = sec.key_source in sources
            for r in project.entries(s.tab, si):
                if r == ref:
                    continue
                entry = project.get(r)
                if not isinstance(entry, dict):
                    continue
                if keyed and r.key is not None and str(r.key).lower() == key.lower():
                    out.append(Usage(s.tab, r, "(its id)", lambda new, rr=r, sc=sec: _rename_entry_key(project, rr, new, sc)))
                for f in sec.fields:
                    if f.name in entry:
                        walk(f, entry[f.name], f.name, entry, f.name, s.tab, r)
    return out


def _rename_key(d: dict, old, new) -> None:
    """Rename a dict key in place, keeping its position."""
    if old not in d or new in d:
        return
    items = list(d.items())
    d.clear()
    for k, v in items:
        d[new if k == old else k] = v


def _rename_entry_key(project: Project, ref: EntryRef, new: str, sec) -> None:
    """A section keyed by the source (e.g. Status affixes > BURN): rename that entry too."""
    if sec.key_source.endswith("_lower") or sec.key_style == "snake":
        new = new.lower()
    elif sec.key_style == "upper":
        new = new.upper()
    project.rename_entry(ref, new)


def rename_everywhere(project: Project, usages: list[Usage], new_key: str) -> list[str]:
    """Point every usage at `new_key`. Returns the tabs that changed."""
    tabs = []
    for u in usages:
        u.replace(new_key)
        if u.tab not in tabs:
            tabs.append(u.tab)
    return tabs
