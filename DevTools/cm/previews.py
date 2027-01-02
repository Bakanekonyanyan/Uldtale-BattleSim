"""Preview panels: what the numbers in an entry mean in play.

Each preview reads the live (unsaved) data, so edits show at once. The
formulas mirror the game's (named next to each one); they are simple and
data-driven, so the previews are exact for costs, affix ranges and curves.
Skill damage is shown relative to a basic attack, which is how the game
builds it (BATTLE_MATH.md: hit = offense x 0.75 x (1 + power%) x mitigation).

    build_for(tab, section_label) -> Preview class or None
    Preview(parent_frame).update(project, ref)
"""
from __future__ import annotations

import random
import statistics
import tkinter as tk
from tkinter import ttk

from .formulas import hero_cost, sample_name, secondary_range, stat_range, status_range, xp_to_next
from .project import EntryRef
from .widgets import COLORS

LEVELS = [1, 5, 10, 20, 30]
ILVLS = [1, 5, 10, 15, 20, 25, 30]


class Preview:
    title = "Preview"

    def __init__(self, master):
        self.frame = ttk.Frame(master, style="Guide.TFrame", padding=(12, 8))
        self.head = ttk.Label(self.frame, text="PREVIEW - " + self.title.upper(), style="GuideHead.TLabel")
        self.head.pack(anchor="w")
        self.body = ttk.Frame(self.frame, style="Guide.TFrame")
        self.body.pack(fill="x")

    def clear(self):
        for w in self.body.winfo_children():
            w.destroy()

    def text(self, s: str, muted=False, bold=False):
        st = "GuideHead.TLabel" if bold else "Guide.TLabel"
        lbl = ttk.Label(self.body, text=s, style=st, justify="left", wraplength=900)
        if muted:
            lbl.configure(foreground=COLORS["muted"])
        lbl.pack(anchor="w", pady=1)
        return lbl

    def table(self, header: list, rows: list):
        g = ttk.Frame(self.body, style="Guide.TFrame")
        g.pack(anchor="w", pady=(4, 4))
        for c, h in enumerate(header):
            ttk.Label(g, text=str(h), style="GuideHead.TLabel").grid(row=0, column=c, sticky="w", padx=(0, 16))
        for r, row in enumerate(rows, start=1):
            for c, v in enumerate(row):
                ttk.Label(g, text=str(v), style="Guide.TLabel").grid(row=r, column=c, sticky="w", padx=(0, 16))

    def update(self, project, ref: EntryRef):
        raise NotImplementedError


# ------------------------------------------------------------------ skills

def _rhythm(project) -> dict:
    return project.data.get("Combat", {}).get("rhythm", {}) or {}


class SkillPreview(Preview):
    title = "Skill in play"

    def update(self, project, ref):
        self.clear()
        s = project.get(ref) or {}
        kind, target = str(s.get("type", "")), str(s.get("target", ""))
        power = float(s.get("power", 0) or 0)
        aoe = target.startswith("ALL_")
        statuses = s.get("status_effects") or s.get("status_effect") or []
        statuses = [x for x in (statuses if isinstance(statuses, list) else [statuses]) if x and x != "NONE"]
        lines = []
        if kind in ("DAMAGE", "DRAIN"):
            mult = 1 + power / 100.0
            lines.append(f"Hits for ×{mult:.2f} a basic attack{' on every enemy' if aoe else ''}"
                         + (f" - against 3 enemies, ×{mult * 3:.2f} total" if aoe else "") + ".")
            if kind == "DRAIN":
                eff = float(s.get("drain_efficiency", 0) or 0)
                lines.append(f"Restores {int(eff * 100)}% of the damage dealt as {s.get('drain_restore', 'HP')}.")
            if statuses:
                lines.append(f"{', '.join(statuses)}: 35% chance each per target hit.")
        elif kind == "HEAL":
            lines.append(f"Heals {int(power)} + 50% of spell power{' (every ally)' if aoe else ''}.")
        elif kind in ("BUFF", "DEBUFF"):
            attrs = s.get("attribute_targets") or [s.get("attribute_target", "")]
            attrs = [a for a in attrs if a and a != "NONE"]
            pct = power * 1.5
            dur = int(s.get("duration", 0) or 0)
            sign = "+" if kind == "BUFF" else "−"
            lines.append(f"{sign}{pct:.0f}% of the target's base {', '.join(a.capitalize() for a in attrs) or 'stats'}"
                         f" for {dur} of their turns{' (all targets)' if aoe else ''}.")
            if kind == "DEBUFF":
                lines.append("Also hits each target for 75% of a basic attack.")
        elif kind:
            lines.append(f"{kind.replace('_', ' ').capitalize()} → {target.replace('_', ' ').lower()}.")
        for ln in lines:
            self.text(ln)
        # how it compares with similar skills
        peers = [float(x.get("power", 0) or 0) for k, x in project.data.get("Skills", {}).get("skills", {}).items()
                 if isinstance(x, dict) and k != ref.key and x.get("type") == kind and x.get("target") == target
                 and x.get("category") == s.get("category")]
        if len(peers) >= 3 and kind in ("DAMAGE", "DRAIN", "HEAL", "BUFF", "DEBUFF"):
            med = statistics.median(peers)
            note = "about typical" if abs(power - med) <= 10 else ("stronger than most" if power > med else "weaker than most")
            self.text(f"Similar skills ({s.get('category') or 'no category'} {kind} → {target}, {len(peers)} of them): power {min(peers):.0f}–{max(peers):.0f},"
                      f" median {med:.0f}. This one: {power:.0f} - {note}.", muted=True)
        # costs by hero level (enemies pay the listed cost)
        r = _rhythm(project)
        mp, sp = int(s.get("mp_cost", 0) or 0), int(s.get("sp_cost", 0) or 0)
        if mp or sp:
            rows = []
            if mp:
                rows.append(["MP"] + [hero_cost(mp, L, r) for L in LEVELS])
            if sp:
                rows.append(["SP"] + [hero_cost(sp, L, r) for L in LEVELS])
            self.text("Cost for a hero (enemies pay the listed cost):", bold=True)
            self.table(["", *[f"Lv {L}" for L in LEVELS]], rows)
            restore = float(r.get("attack_restore", 0.12))
            self.text(f"A basic attack restores {int(restore * 100)}% of max MP and SP; a Defend {int(float(r.get('defend_restore', 0.15)) * 100)}%."
                      + (f" Cooldown: {int(s.get('cooldown', 0))} turns." if int(s.get("cooldown", 0) or 0) > 0 else ""), muted=True)


# ------------------------------------------------------------------ affixes


class AffixPreview(Preview):
    title = "Affixes by item level"

    def update(self, project, ref):
        self.clear()
        cfg = project.data.get("Affixes", {})
        rar = [k for k in cfg.get("rarities", {}) if not k.startswith("_")]
        self.text("Each stat bonus (random whole number):", bold=True)
        self.table(["Item level", *ILVLS], [["Stat bonus", *[f"+{a}–{b}" for a, b in (stat_range(cfg, i) for i in ILVLS)]]])
        rows = []
        for r in rar:
            rr = [status_range(cfg, r, i) for i in ILVLS]
            if rr[0] is not None:
                rows.append([f"{r} on-hit", *[f"{a * 100:.0f}–{b * 100:.0f}%" for a, b in rr]])
        for k, v in cfg.get("secondary", {}).items():
            if not k.startswith("_"):
                rows.append([v.get("label", k), *[f"{a * 100:.1f}–{b * 100:.1f}%" for a, b in (secondary_range(v, i) for i in ILVLS)]])
        if rows:
            self.text("Status chance and secondary affixes:", bold=True)
            self.table(["", *ILVLS], rows)
        per = []
        for r in rar:
            x = cfg["rarities"][r]
            per.append([r, x.get("stats", 0), f"{float(x.get('status_roll', 0)) * 100:.0f}%", f"{float(x.get('secondary_chance', 0)) * 100:.0f}%",
                        "yes" if x.get("bonus_damage") else ""])
        self.text("Per rarity:", bold=True)
        self.table(["Rarity", "Stats", "On-hit status", "Crit/dodge affix", "Bonus damage"], per)
        rng = random.Random(7)
        self.text("Sample names (rough sketch of the namer):", bold=True)
        for r in [x for x in ("magic", "rare", "epic", "legendary") if x in rar]:
            self.text(f"{r}:  " + "   ·   ".join(sample_name(cfg, rng, r) for _ in range(3)), muted=True)


# ------------------------------------------------------------------ progression


class ProgressionPreview(Preview):
    title = "Curves"

    def update(self, project, ref):
        self.clear()
        d = project.data.get("Progression", {})
        enemy = [float(x) for x in d.get("enemy_floor_mult", []) if isinstance(x, (int, float))]
        boss = [float(x) for x in d.get("boss_floor_mult", []) if isinstance(x, (int, float))]
        if enemy or boss:
            self.text("Enemy strength per floor (blue) and the boss's extra on top (gold):", bold=True)
            self._chart(enemy, boss)
        xp = d.get("xp", {})
        if isinstance(xp, dict) and xp:
            rows, total = [], 0
            for L in range(1, 31):
                need = xp_to_next(xp, L)
                total += need
                if L in (1, 2, 5, 10, 15, 20, 25, 30):
                    rows.append([L, need, total])
            self.text("XP to level up:", bold=True)
            self.table(["Level", "To next", "Total from 1"], rows)

    def _chart(self, a: list, b: list):
        w, h, pad = 760, 200, 34
        c = tk.Canvas(self.body, width=w, height=h, bg=COLORS["field"], highlightthickness=0)
        c.pack(anchor="w", pady=4)
        vals = a + b + [1.0]
        lo, hi = min(vals + [0.8]), max(vals) * 1.05
        n = max(len(a), len(b), 2)
        X = lambda i: pad + (w - 2 * pad) * i / (n - 1)
        Y = lambda v: h - pad + 6 - (h - pad - 10) * (v - lo) / (hi - lo)
        for v in (1.0, round((lo + hi) / 2, 1), round(hi, 1)):
            c.create_line(pad, Y(v), w - pad, Y(v), fill=COLORS["border"])
            c.create_text(4, Y(v), text=f"×{v:g}", anchor="w", fill=COLORS["muted"], font=("TkDefaultFont", 8))
        for i in range(0, n, 5 if n > 12 else 1):
            c.create_text(X(i), h - 8, text=f"F{i + 1}", fill=COLORS["muted"], font=("TkDefaultFont", 8))
        for series, col in ((a, "#6fa8dc"), (b, COLORS["accent"])):
            pts = [(X(i), Y(v)) for i, v in enumerate(series)]
            if len(pts) > 1:
                c.create_line(*[x for p in pts for x in p], fill=col, width=2)
            for x, y in pts:
                c.create_oval(x - 2, y - 2, x + 2, y + 2, fill=col, outline=col)


PREVIEWS = {
    ("Skills", "Skills"): SkillPreview,
    ("Progression", "Progression"): ProgressionPreview,
}


def build_for(tab: str, section_label: str):
    if tab == "Affixes":
        return AffixPreview
    return PREVIEWS.get((tab, section_label))
