"""Tk editors for each schema field type.

Every editor is a ttk.Frame with:
    set_value(value)   show a value from the data
    value()            -> (ok, value); ok=False while the input is invalid
and calls `on_change()` whenever the user changes something.
"""
from __future__ import annotations

import json
import tkinter as tk
from tkinter import ttk

from .schema import Field

PALETTE = {
    "dark": {"bg": "#1d1c21", "panel": "#26242b", "field": "#2f2c35", "fg": "#e6dccb", "muted": "#a99f90",
             "accent": "#e5c34a", "error": "#6b2a2a", "select": "#4a3f1a", "border": "#3d3944"},
    "light": {"bg": "#f3f1ec", "panel": "#ffffff", "field": "#ffffff", "fg": "#1d1c21", "muted": "#6b645a",
              "accent": "#9a7a12", "error": "#f3c6c6", "select": "#efe2b0", "border": "#c9c3b8"},
}
COLORS = dict(PALETTE["dark"])


def set_palette(name: str) -> None:
    COLORS.clear()
    COLORS.update(PALETTE[name])


def _num(field: Field, text: str):
    text = text.strip()
    if text == "":
        return False, None
    try:
        # a float field keeps whole numbers as written ("1" stays 1), so saving
        # an untouched entry never rewrites 1 as 1.0
        v = int(text) if field.type == "int" or text.lstrip("-").isdigit() else float(text)
    except ValueError:
        return False, None
    if field.type == "int" and isinstance(v, float):
        return False, None
    if field.min is not None and v < field.min:
        return False, None
    if field.max is not None and v > field.max:
        return False, None
    return True, v


class Editor(ttk.Frame):
    def __init__(self, master, field: Field, choices, on_change):
        super().__init__(master, style="Form.TFrame")
        self.field = field
        self.choices = choices          # callable(field) -> list
        self.on_change = on_change
        self._loading = False

    def changed(self, *_):
        if not self._loading:
            self.on_change()

    def set_error(self, widget, bad: bool):
        try:
            widget.configure(style="Bad.TEntry" if bad else "TEntry")
        except tk.TclError:
            pass


class ScalarEditor(Editor):
    """str / int / float in a one-line entry."""

    def __init__(self, master, field, choices, on_change, width=18):
        super().__init__(master, field, choices, on_change)
        self.var = tk.StringVar()
        wide = field.type == "str" and width >= 18      # compact cells (map keys, table columns) stay small
        self.entry = ttk.Entry(self, textvariable=self.var, width=48 if wide else width)
        self.entry.pack(side="left", fill="x", expand=wide)
        self.var.trace_add("write", self._edited)
        if field.type in ("int", "float") and (field.min is not None or field.max is not None):
            rng = f"{'' if field.min is None else field.min} .. {'' if field.max is None else field.max}"
            ttk.Label(self, text=rng, style="Muted.TLabel").pack(side="left", padx=6)

    def _edited(self, *_):
        ok, _v = self.value()
        self.set_error(self.entry, not ok)
        self.changed()

    def set_value(self, value):
        self._loading = True
        self.var.set("" if value is None else (json.dumps(value) if isinstance(value, bool) else str(value)))
        self._loading = False
        self.set_error(self.entry, not self.value()[0])

    def value(self):
        if self.field.type == "str":
            return True, self.var.get()
        return _num(self.field, self.var.get())


class TextEditor(Editor):
    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.text = tk.Text(self, height=3, width=60, wrap="word", undo=True, relief="flat",
                            bg=COLORS["field"], fg=COLORS["fg"], insertbackground=COLORS["fg"],
                            highlightthickness=1, highlightbackground=COLORS["border"])
        self.text.pack(fill="x", expand=True)
        self.text.bind("<<Modified>>", self._modified)

    def _modified(self, _e=None):
        if self.text.edit_modified():
            self.text.edit_modified(False)
            self.changed()

    def set_value(self, value):
        self._loading = True
        self.text.delete("1.0", "end")
        self.text.insert("1.0", "" if value is None else str(value))
        self.text.edit_modified(False)
        self._loading = False

    def value(self):
        return True, self.text.get("1.0", "end-1c")


class BoolEditor(Editor):
    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.var = tk.BooleanVar()
        ttk.Checkbutton(self, variable=self.var, command=self.changed).pack(side="left")

    def set_value(self, value):
        self.var.set(bool(value))

    def value(self):
        return True, bool(self.var.get())


class EnumEditor(Editor):
    """One value from a list (combobox). Unknown current values are kept and flagged."""

    def __init__(self, master, field, choices, on_change, width=26):
        super().__init__(master, field, choices, on_change)
        self.var = tk.StringVar()
        self.box = ttk.Combobox(self, textvariable=self.var, width=width,
                                state="normal" if field.allow_custom or field.type == "str" else "readonly")
        self.box._cm_state = self.box.cget("state")
        self.box.pack(side="left")
        self.box.bind("<<ComboboxSelected>>", self.changed)
        self.var.trace_add("write", lambda *_: self._check())
        self.note = ttk.Label(self, text="", style="Error.TLabel")
        self.note.pack(side="left", padx=6)

    def _values(self):
        vals = list(self.choices(self.field))
        cur = self.var.get()
        if cur and cur not in vals:
            vals.append(cur)
        return vals

    def _check(self):
        cur = self.var.get()
        known = cur == "" or cur in self.choices(self.field)
        self.note.configure(text="" if known or self.field.allow_custom else "not a known value")
        if self.box.cget("state") == "normal":
            self.changed()

    def set_value(self, value):
        self._loading = True
        self.var.set("" if value is None else str(value))
        self.box.configure(values=self._values())
        self._loading = False
        self._check()

    def value(self):
        return True, self.var.get()


class ListEditor(Editor):
    """A list of values picked from a combobox (enum_list / ref_list / enum_multi)."""

    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.items: list = []
        self.shape_str = False          # enum_multi: data was a single string
        top = ttk.Frame(self, style="Form.TFrame")
        top.pack(fill="x")
        self.lb = tk.Listbox(top, height=4, width=34, activestyle="none", relief="flat",
                             bg=COLORS["field"], fg=COLORS["fg"], selectbackground=COLORS["select"],
                             highlightthickness=1, highlightbackground=COLORS["border"], exportselection=False)
        self.lb.pack(side="left")
        btns = ttk.Frame(top, style="Form.TFrame")
        btns.pack(side="left", padx=4, fill="y")
        ttk.Button(btns, text="Remove", width=8, command=self._remove).pack(fill="x")
        ttk.Button(btns, text="Up", width=8, command=lambda: self._move(-1)).pack(fill="x", pady=2)
        ttk.Button(btns, text="Down", width=8, command=lambda: self._move(1)).pack(fill="x")
        add = ttk.Frame(self, style="Form.TFrame")
        add.pack(fill="x", pady=(3, 0))
        self.pick = tk.StringVar()
        self.box = ttk.Combobox(add, textvariable=self.pick, width=30,
                                state="normal" if field.allow_custom else "readonly")
        self.box._cm_state = self.box.cget("state")
        self.box.pack(side="left")
        self.box.bind("<Return>", lambda e: self._add())
        self.box.bind("<<ComboboxSelected>>", lambda e: self._add())
        ttk.Button(add, text="Add", command=self._add).pack(side="left", padx=4)
        self.note = ttk.Label(add, text="", style="Error.TLabel")
        self.note.pack(side="left", padx=4)

    def _refresh(self):
        self.lb.delete(0, "end")
        known = set(self.choices(self.field))
        for it in self.items:
            self.lb.insert("end", it if it in known or self.field.allow_custom else f"{it}   (unknown)")
        self.lb.configure(height=max(2, min(8, len(self.items))))
        self.box.configure(values=[c for c in self.choices(self.field) if c not in self.items])
        unknown = [i for i in self.items if i not in known] if not self.field.allow_custom else []
        self.note.configure(text=f"unknown: {', '.join(map(str, unknown))}" if unknown else "")

    def _add(self):
        v = self.pick.get().strip()
        if v and v not in self.items:
            self.items.append(v)
            self.pick.set("")
            self._refresh()
            self.changed()

    def _remove(self):
        for i in reversed(self.lb.curselection()):
            del self.items[i]
        self._refresh()
        self.changed()

    def _move(self, d):
        sel = self.lb.curselection()
        if not sel:
            return
        i = sel[0]
        j = i + d
        if 0 <= j < len(self.items):
            self.items[i], self.items[j] = self.items[j], self.items[i]
            self._refresh()
            self.lb.selection_set(j)
            self.changed()

    def set_value(self, value):
        self.shape_str = isinstance(value, str)
        if value is None or value == "":
            self.items = []
        elif isinstance(value, list):
            self.items = list(value)
        else:
            self.items = [value]
        if self.field.type == "enum_multi" and self.items in (["NONE"],):
            self.items = []
            self._none_marker = True
        else:
            self._none_marker = False
        self._refresh()

    def value(self):
        if self.field.type != "enum_multi":
            return True, list(self.items)
        if not self.items:
            return True, ("NONE" if self._none_marker or "NONE" in self.choices(self.field) else "") if self.shape_str else []
        if self.shape_str and len(self.items) == 1:
            return True, self.items[0]
        return True, list(self.items)


class JsonEditor(Editor):
    def __init__(self, master, field, choices, on_change, height=5):
        super().__init__(master, field, choices, on_change)
        self.compact = height == 1
        self.text = tk.Text(self, height=height, width=22 if self.compact else 70, wrap="none", undo=True, relief="flat",
                            font=("TkFixedFont", 10), bg=COLORS["field"], fg=COLORS["fg"],
                            insertbackground=COLORS["fg"], highlightthickness=1,
                            highlightbackground=COLORS["border"])
        self.text.pack(fill="x", expand=True)
        self.note = ttk.Label(self, text="", style="Error.TLabel")
        self.note.pack(anchor="w")
        self.text.bind("<<Modified>>", self._modified)

    def _modified(self, _e=None):
        if self.text.edit_modified():
            self.text.edit_modified(False)
            ok, _ = self.value()
            self.text.configure(bg=COLORS["field"] if ok else COLORS["error"])
            self.note.configure(text="" if ok else "not valid JSON yet")
            self.changed()

    def set_value(self, value):
        self._loading = True
        self.text.delete("1.0", "end")
        txt = json.dumps(value, indent=2, ensure_ascii=False)
        self.text.insert("1.0", txt)
        self.text.configure(height=1 if self.compact and "\n" not in txt else max(2, min(14, txt.count("\n") + 1)))
        self.text.edit_modified(False)
        self._loading = False

    def value(self):
        try:
            return True, json.loads(self.text.get("1.0", "end-1c"))
        except ValueError:
            return False, None


class RowsEditor(Editor):
    """Base for map (key -> value) and table (list of rows)."""

    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.rows: list = []
        self.body = ttk.Frame(self, style="Form.TFrame")
        self.body.pack(fill="x")
        bar = ttk.Frame(self, style="Form.TFrame")
        bar.pack(fill="x", pady=(2, 0))
        ttk.Button(bar, text="+ Add row", command=self._add_row).pack(side="left")

    def _cell(self, parent, spec: Field, value):
        ed = make_editor(parent, spec, self.choices, self.changed, compact=True)
        ed.set_value(value)
        return ed

    def _remove_row(self, row):
        row["frame"].destroy()
        self.rows.remove(row)
        self.changed()


class MapEditor(RowsEditor):
    def _add_row(self, key="", value=None, notify=True):
        f = ttk.Frame(self.body, style="Form.TFrame")
        f.pack(fill="x", pady=1)
        k = self._cell(f, self.field.key, key)
        k.pack(side="left")
        ttk.Label(f, text="  ->  ", style="Muted.TLabel").pack(side="left")
        v = self._cell(f, self.field.value, self.field.value.default_value() if value is None else value)
        v.pack(side="left")
        row = {"frame": f, "key": k, "value": v}
        ttk.Button(f, text="x", width=2, command=lambda: self._remove_row(row)).pack(side="left", padx=4)
        self.rows.append(row)
        if notify:
            self.changed()

    def set_value(self, value):
        self._loading = True
        for r in self.rows:
            r["frame"].destroy()
        self.rows = []
        for k, v in (value or {}).items():
            self._add_row(k, v, notify=False)
        self._loading = False

    def value(self):
        out = {}
        for r in self.rows:
            okk, k = r["key"].value()
            okv, v = r["value"].value()
            if not okk or not okv:
                return False, None
            if k == "":
                continue
            if k in out:
                return False, None
            out[k] = v
        return True, out


class TableEditor(RowsEditor):
    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        head = ttk.Frame(self, style="Form.TFrame")
        head.pack(before=self.body, fill="x")
        for c in field.columns:
            ttk.Label(head, text=c.label, style="Muted.TLabel", width=22).pack(side="left")

    def _add_row(self, value=None, notify=True):
        value = value or {c.name: c.default_value() for c in self.field.columns}
        f = ttk.Frame(self.body, style="Form.TFrame")
        f.pack(fill="x", pady=1)
        cells = {}
        for c in self.field.columns:
            ed = self._cell(f, c, value.get(c.name, c.default_value()))
            ed.pack(side="left", padx=(0, 6))
            cells[c.name] = ed
        row = {"frame": f, "cells": cells, "extra": {k: v for k, v in value.items() if k not in cells}}
        ttk.Button(f, text="x", width=2, command=lambda: self._remove_row(row)).pack(side="left")
        self.rows.append(row)
        if notify:
            self.changed()

    def set_value(self, value):
        self._loading = True
        for r in self.rows:
            r["frame"].destroy()
        self.rows = []
        for v in value or []:
            self._add_row(v if isinstance(v, dict) else {}, notify=False)
        self._loading = False

    def value(self):
        out = []
        for r in self.rows:
            d = {}
            for name, ed in r["cells"].items():
                ok, v = ed.value()
                if not ok:
                    return False, None
                d[name] = v
            d.update(r["extra"])
            out.append(d)
        return True, out


class ObjectEditor(Editor):
    """Nested dict with its own fields (e.g. a recipe's unlock rule)."""

    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.form = Form(self, field.fields, choices, self.changed)
        self.form.pack(fill="x")
        self.extra: dict = {}

    def set_value(self, value):
        value = value if isinstance(value, dict) else {}
        self.extra = {k: v for k, v in value.items() if k not in {f.name for f in self.field.fields}}
        self.form.load(value)

    def value(self):
        ok, d = self.form.collect()
        if not ok:
            return False, None
        d.update(self.extra)
        return True, d


class ValueListEditor(Editor):
    """An ordered list of single values (`list`): numbers, words or lines of text.
    Long numeric lists are laid out in a grid (`columns`)."""

    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.cells: list = []
        self.allow_single = bool(field.spec.get("allow_single"))   # a single value is fine too (kept as one)
        self.was_single = False
        self.labels = list(field.spec.get("labels", []))       # e.g. ["min", "max"]: a fixed-size list
        self.fixed = bool(self.labels)
        self.cols = len(self.labels) if self.fixed else max(1, field.grid_columns)
        self.body = ttk.Frame(self, style="Form.TFrame")
        self.body.pack(fill="x")
        self.count = None
        if not self.fixed:
            bar = ttk.Frame(self, style="Form.TFrame")
            bar.pack(fill="x", pady=(2, 0))
            ttk.Button(bar, text="+ Add", command=self._add).pack(side="left")
            self.count = ttk.Label(bar, text="", style="Muted.TLabel")
            self.count.pack(side="left", padx=8)

    def _layout(self):
        for w in self.body.winfo_children():
            w.destroy()
        rows = self.cells
        self.cells = []
        for i, val in enumerate(rows):
            self._make_cell(i, val)
        if self.count is not None:
            self.count.configure(text=f"{len(self.cells)} item{'s' if len(self.cells) != 1 else ''}")

    def _make_cell(self, i, val):
        f = ttk.Frame(self.body, style="Form.TFrame")
        f.grid(row=i // self.cols, column=i % self.cols, sticky="w", padx=(0, 12), pady=1)
        tag = self.labels[i] if i < len(self.labels) else f"{i + 1}."
        ttk.Label(f, text=tag, style="Muted.TLabel", width=max(3, len(tag) + 1), anchor="e").pack(side="left")
        ed = make_editor(f, self.field.item, self.choices, self.changed, compact=True)
        ed.set_value(val)
        ed.pack(side="left", padx=(2, 4))
        if self.fixed:
            self.cells.append(ed)
            return
        if self.cols == 1:
            ttk.Button(f, text="↑", width=2, command=lambda: self._move(i, -1)).pack(side="left")
            ttk.Button(f, text="↓", width=2, command=lambda: self._move(i, 1)).pack(side="left")
        ttk.Button(f, text="x", width=2, command=lambda: self._remove(i)).pack(side="left", padx=(2, 0))
        self.cells.append(ed)

    def _values(self):
        out = []
        for ed in self.cells:
            ok, v = ed.value() if not isinstance(ed, (int, float, str)) else (True, ed)
            out.append(v if ok else None)
        return out

    def _add(self):
        vals = self._values()
        vals.append(vals[-1] if vals and self.field.item.type in ("int", "float") else self.field.item.default_value())
        self.cells = vals
        self._layout()
        self.changed()

    def _remove(self, i):
        vals = self._values()
        del vals[i]
        self.cells = vals
        self._layout()
        self.changed()

    def _move(self, i, d):
        vals = self._values()
        j = i + d
        if 0 <= j < len(vals):
            vals[i], vals[j] = vals[j], vals[i]
            self.cells = vals
            self._layout()
            self.changed()

    def set_value(self, value):
        self._loading = True
        self.was_single = self.allow_single and value is not None and not isinstance(value, list)
        self.cells = list(value) if isinstance(value, list) else ([value] if self.was_single else [])
        if self.fixed:
            while len(self.cells) < len(self.labels):
                self.cells.append(self.field.item.default_value())
        self._layout()
        self._loading = False

    def value(self):
        out = []
        for ed in self.cells:
            ok, v = ed.value()
            if not ok:
                return False, None
            out.append(v)
        if self.allow_single and len(out) == 1 and (self.was_single or self.field.spec.get("prefer_single")):
            return True, out[0]
        return True, out


class ObjectListEditor(Editor):
    """A list of small forms (`object_list`), e.g. a talent's effects. With
    variants, each item's fields follow its type; changing the type swaps them."""

    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        self.items: list = []        # {"frame", "form", "kind", "extra"}
        self.body = ttk.Frame(self, style="Form.TFrame")
        self.body.pack(fill="x")
        bar = ttk.Frame(self, style="Form.TFrame")
        bar.pack(fill="x", pady=(2, 0))
        if field.variants:
            self.new_kind = tk.StringVar(value=next(iter(field.variants)))
            box = ttk.Combobox(bar, textvariable=self.new_kind, values=list(field.variants), state="readonly", width=16)
            box._cm_state = "readonly"
            box.pack(side="left", padx=(0, 4))
        ttk.Button(bar, text="+ Add " + field.spec.get("item_label", "item"), command=self._add).pack(side="left")

    def _build(self, data: dict):
        f = self.field
        box = ttk.Frame(self.body, style="Item.TFrame", padding=(8, 4))
        box.pack(fill="x", pady=(0, 4))
        head = ttk.Frame(box, style="Form.TFrame")
        head.pack(fill="x")
        item = {"frame": box, "data": dict(data)}
        ttk.Label(head, text=f"#{len(self.items) + 1}", style="Section.TLabel").pack(side="left")
        if f.variant_key:
            kv = tk.StringVar(value=str(data.get(f.variant_key, "")))
            kb = ttk.Combobox(head, textvariable=kv, values=list(f.variants), state="readonly", width=16)
            kb._cm_state = "readonly"
            kb.pack(side="left", padx=8)
            kb.bind("<<ComboboxSelected>>", lambda e: self._retype(item, kv.get()))
            hint = f.spec.get("variant_help", {}).get(kv.get(), "")
            item["hint"] = ttk.Label(head, text=hint, style="Help.TLabel")
            item["hint"].pack(side="left")
        for text, cmd in (("x", lambda: self._remove(item)), ("↓", lambda: self._move(item, 1)), ("↑", lambda: self._move(item, -1))):
            ttk.Button(head, text=text, width=2, command=cmd).pack(side="right", padx=(2, 0))
        fields = f.fields_for(data)
        form = Form(box, fields, self.choices, self.changed)
        form.pack(fill="x")
        form.load(data)
        item["form"] = form
        names = {x.name for x in fields} | ({f.variant_key} if f.variant_key else set())
        item["extra"] = {k: v for k, v in data.items() if k not in names}
        self.items.append(item)
        return item

    def _collect(self, item):
        ok, d = item["form"].collect()
        if not ok:
            return False, None
        out = {}
        if self.field.variant_key:
            out[self.field.variant_key] = item["data"].get(self.field.variant_key, "")
        out.update(d)
        out.update(item["extra"])
        return True, out

    def _rebuild(self, datas):
        for it in self.items:
            it["frame"].destroy()
        self.items = []
        for d in datas:
            self._build(d)

    def _datas(self):
        out = []
        for it in self.items:
            ok, d = self._collect(it)
            out.append(d if ok else it["data"])
        return out

    def _retype(self, item, kind):
        datas = self._datas()
        i = self.items.index(item)
        common = {x.name for x in self.field.fields}
        new = {self.field.variant_key: kind}
        new.update({k: v for k, v in datas[i].items() if k in common})
        for x in self.field.variants.get(kind, []):
            if not x.optional:
                new[x.name] = x.default_value()
        datas[i] = new
        self._rebuild(datas)
        self.changed()

    def _add(self):
        datas = self._datas()
        new = {}
        if self.field.variant_key:
            new[self.field.variant_key] = self.new_kind.get()
        for x in self.field.fields_for(new):
            if not x.optional:
                new[x.name] = x.default_value()
        datas.append(new)
        self._rebuild(datas)
        self.changed()

    def _remove(self, item):
        datas = self._datas()
        del datas[self.items.index(item)]
        self._rebuild(datas)
        self.changed()

    def _move(self, item, d):
        datas = self._datas()
        i = self.items.index(item)
        j = i + d
        if 0 <= j < len(datas):
            datas[i], datas[j] = datas[j], datas[i]
            self._rebuild(datas)
            self.changed()

    def set_value(self, value):
        self._loading = True
        self._rebuild([v if isinstance(v, dict) else {} for v in (value or [])])
        self._loading = False

    def value(self):
        out = []
        for it in self.items:
            ok, d = self._collect(it)
            if not ok:
                return False, None
            out.append(d)
        return True, out


class TileGridEditor(Editor):
    """`tile_grid`: a floor drawn as rows of characters (data/explore_floors.json).
    Two formats (cm/floorgrid.py): edge walls (walls on the lines between
    tiles) and the old tile walls. Pick a brush in the palette and paint with
    the left button; one stroke is one undo step. Edge floors: a tile brush
    paints the tile under the mouse, a line brush paints the side of the tile
    nearest the mouse; the right button paints ground (tile brush) or clears
    the line (line brush). Tile floors: the right button paints wall.
    Problems show underneath."""

    CELL = 22
    ECELL = 28

    def __init__(self, master, field, choices, on_change):
        super().__init__(master, field, choices, on_change)
        from . import floorgrid
        self.fg = floorgrid
        self.rows: list[str] = []
        self.brush = tk.StringVar(value=".")
        self._stroke = False
        top = ttk.Frame(self, style="Form.TFrame")
        top.pack(fill="x")
        self.pal_tile = ttk.Frame(top, style="Form.TFrame")
        self.pal_edge = ttk.Frame(top, style="Form.TFrame")
        self._palette(self.pal_tile, floorgrid.LEGEND.items(), "")
        tiles = ttk.Frame(self.pal_edge, style="Form.TFrame")
        tiles.pack(side="left", anchor="n")
        ttk.Label(tiles, text="Tiles", style="Muted.TLabel").grid(row=0, column=0, sticky="w")
        self._palette(tiles, floorgrid.EDGE_TILES.items(), "", row0=1)
        lines = ttk.Frame(self.pal_edge, style="Form.TFrame")
        lines.pack(side="left", anchor="n", padx=(12, 0))
        ttk.Label(lines, text="Lines (click near a tile's side)", style="Muted.TLabel").grid(row=0, column=0, sticky="w")
        self._palette(lines, floorgrid.EDGE_LINES.items(), "line:", row0=1)
        self.pal_edge.pack(side="left", anchor="n")
        size = ttk.Frame(top, style="Form.TFrame")
        size.pack(side="right", anchor="n", padx=(16, 0))
        self.size_frame = size
        ttk.Label(size, text="Width").grid(row=0, column=0, sticky="e")
        ttk.Label(size, text="Height").grid(row=1, column=0, sticky="e")
        self.w_var = tk.IntVar(value=11)
        self.h_var = tk.IntVar(value=9)
        ttk.Spinbox(size, from_=3, to=41, width=4, textvariable=self.w_var).grid(row=0, column=1, padx=4)
        ttk.Spinbox(size, from_=3, to=41, width=4, textvariable=self.h_var).grid(row=1, column=1, padx=4)
        ttk.Button(size, text="Resize", command=self._resize).grid(row=2, column=0, columnspan=2, sticky="we", pady=(4, 0))
        self.edge_new = tk.BooleanVar(value=True)
        ttk.Checkbutton(size, text="Edge walls", variable=self.edge_new).grid(row=3, column=0, columnspan=2, sticky="w", pady=(4, 0))
        ttk.Button(size, text="New blank floor", command=self._blank).grid(row=4, column=0, columnspan=2, sticky="we", pady=(4, 0))
        self.convert_btn = ttk.Button(size, text="Convert to edge walls", command=self._convert)
        self.convert_btn.grid(row=5, column=0, columnspan=2, sticky="we", pady=(4, 0))
        self.hover = ttk.Label(size, text="", style="Muted.TLabel", wraplength=180)
        self.hover.grid(row=6, column=0, columnspan=2, sticky="w", pady=(8, 0))
        self.canvas = tk.Canvas(self, bg=COLORS["field"], highlightthickness=1, highlightbackground=COLORS["border"])
        self.canvas.pack(anchor="w", pady=(8, 4))
        self.canvas.bind("<Button-1>", lambda e: self._paint(e, None, True))
        self.canvas.bind("<B1-Motion>", lambda e: self._paint(e, None, False))
        self.canvas.bind("<Button-3>", lambda e: self._paint(e, "#", True))
        self.canvas.bind("<B3-Motion>", lambda e: self._paint(e, "#", False))
        self.canvas.bind("<ButtonRelease-1>", self._end_stroke)
        self.canvas.bind("<ButtonRelease-3>", self._end_stroke)
        self.canvas.bind("<Motion>", self._hover)
        self.status = ttk.Label(self, text="", style="Muted.TLabel", justify="left", wraplength=640)
        self.status.pack(anchor="w")

    def _palette(self, frame, items, prefix, row0=0):
        for i, (ch, (label, col)) in enumerate(items):
            cell = tk.Frame(frame, bg=COLORS["panel"])
            cell.grid(row=row0 + i % 10, column=i // 10, sticky="w", padx=(0, 10))
            glyph = ch if len(ch) == 1 else ""
            sw = tk.Label(cell, text=glyph, width=2, bg=col, fg="#ddd" if ch in ("#", "wall") else "#111", font=("TkFixedFont", 10, "bold"))
            sw.pack(side="left")
            ttk.Radiobutton(cell, text=label, value=prefix + ch, variable=self.brush).pack(side="left", padx=(4, 0))

    # --- format
    def edge(self) -> bool:
        return self.fg.is_edge(self.rows)

    def _show_palette(self):
        want_edge = self.edge() or not self.rows
        self.pal_tile.pack_forget()
        self.pal_edge.pack_forget()
        (self.pal_edge if want_edge else self.pal_tile).pack(side="left", anchor="n")
        if self.rows and not self.edge():
            self.convert_btn.grid()
        else:
            self.convert_btn.grid_remove()
        b = self.brush.get()
        if want_edge and not (b.startswith("line:") or b in self.fg.EDGE_TILES):
            self.brush.set(".")
        if not want_edge and b not in self.fg.LEGEND:
            self.brush.set(".")

    # --- where the mouse is
    def _cell_at(self, e):
        n = self.ECELL if self.edge() else self.CELL
        w, h = self.fg.size_of(self.rows) if self.rows else (0, 0)
        x, y = e.x // n, e.y // n
        if 0 <= y < h and 0 <= x < w:
            return x, y
        return None

    def _side_at(self, e, c):
        """The side of tile c nearest the mouse (0 N, 1 E, 2 S, 3 W)."""
        n = self.ECELL
        fx, fy = e.x - c[0] * n, e.y - c[1] * n
        dists = [fy, n - fx, n - fy, fx]
        return dists.index(min(dists))

    def _hover(self, e):
        c = self._cell_at(e)
        if not c:
            return
        if self.edge():
            ch = self.fg.tile_at(self.rows, *c)
            d = self._side_at(e, c)
            line = self.fg.line_at(self.rows, c[0], c[1], d)
            names = self.fg.ACROSS if d in (0, 2) else self.fg.UPDOWN
            side = ("north", "east", "south", "west")[d]
            self.hover.configure(text=f"tile {c[0] + 1}, {c[1] + 1}: {self.fg.EDGE_TILES.get(ch, ('?',))[0]}; {side} side: {names.get(line, '?')}")
        else:
            ch = self.rows[c[1]][c[0]]
            self.hover.configure(text=f"row {c[1] + 1}, col {c[0] + 1}: {self.fg.LEGEND.get(ch, ('?',))[0]}")

    # --- painting
    def _paint(self, e, forced, first):
        c = self._cell_at(e)
        if c is None:
            return
        if self.edge():
            self._paint_edge(e, c, forced is not None)
            return
        x, y = c
        ch = forced or self.brush.get()
        if y in (0, len(self.rows) - 1) or x in (0, len(self.rows[0]) - 1):
            ch = "#"   # the edge is always wall
        if self.rows[y][x] == ch:
            return
        if ch in "SB":
            # only one entrance / one stairs: move it
            self.rows = [r.replace(ch, ".") for r in self.rows]
        r = self.rows[y]
        self.rows[y] = r[:x] + ch + r[x + 1:]
        self._stroke = True
        self._draw()

    def _paint_edge(self, e, c, right):
        x, y = c
        b = self.brush.get()
        before = list(self.rows)
        if b.startswith("line:"):
            self.fg.set_line(self.rows, x, y, self._side_at(e, c), "open" if right else b[5:])
        else:
            ch = "." if right else b
            if ch in "SB":
                w, h = self.fg.size_of(self.rows)
                for yy in range(h):
                    for xx in range(w):
                        if self.fg.tile_at(self.rows, xx, yy) == ch:
                            self.fg.set_tile(self.rows, xx, yy, ".")
            self.fg.set_tile(self.rows, x, y, ch)
        if self.rows != before:
            self._stroke = True
            self._draw()

    def _end_stroke(self, _e=None):
        if self._stroke:
            self._stroke = False
            self.changed()

    def _resize(self):
        try:
            w, h = max(3, int(self.w_var.get())), max(3, int(self.h_var.get()))
        except (tk.TclError, ValueError):
            return
        if self.edge():
            self.rows = self.fg.resize_edges(self.rows, w, h)
        else:
            w, h = max(5, w), max(5, h)
            self.rows = self.fg.resize(self.rows or self.fg.blank(w, h), w, h)
        self._draw()
        self.changed()

    def _blank(self):
        try:
            w, h = max(3, int(self.w_var.get())), max(3, int(self.h_var.get()))
        except (tk.TclError, ValueError):
            return
        self.rows = self.fg.blank_edges(w, h) if self.edge_new.get() else self.fg.blank(max(5, w), max(5, h))
        self._draw()
        self.changed()

    def _convert(self):
        if self.rows and not self.edge():
            self.rows = self.fg.tiles_to_edges(self.rows)
            self._draw()
            self.changed()

    # --- drawing
    def _draw(self):
        cv = self.canvas
        cv.delete("all")
        self._show_palette()
        if not self.rows:
            cv.configure(width=200, height=40)
            cv.create_text(8, 20, anchor="w", text="Empty: set a size and press New blank floor.", fill=COLORS["muted"])
            self.status.configure(text="")
            return
        w, h = self.fg.size_of(self.rows)
        if self.edge():
            self._draw_edges(w, h)
        else:
            n = self.CELL
            cv.configure(width=w * n + 1, height=h * n + 1)
            for y, r in enumerate(self.rows):
                for x, ch in enumerate(r):
                    label, col = self.fg.LEGEND.get(ch, ("?", "#ff00ff"))
                    cv.create_rectangle(x * n, y * n, x * n + n, y * n + n, fill=col, outline="#2a2620")
                    if ch not in "#.":
                        cv.create_text(x * n + n / 2, y * n + n / 2, text=ch, fill="#111", font=("TkFixedFont", 11, "bold"))
        errors, warnings, stats = self.fg.check(self.rows)
        lines = [self.fg.summary(stats)] if stats else []
        lines += ["Error: " + m for m in errors[:4]] + ["Warning: " + m for m in warnings[:4]]
        if not errors and not warnings:
            lines.append("No problems: the game will use this floor.")
        if not self.edge():
            lines.append("Old tile-wall format. Convert to edge walls to draw walls on the lines between tiles.")
        self.status.configure(text="\n".join(lines))
        self.w_var.set(w)
        self.h_var.set(h)

    def _draw_edges(self, w, h):
        cv = self.canvas
        n = self.ECELL
        fg = self.fg
        cv.configure(width=w * n + 3, height=h * n + 3)
        o = 1
        for y in range(h):
            for x in range(w):
                ch = fg.tile_at(self.rows, x, y)
                label, col = fg.EDGE_TILES.get(ch if ch != " " else ".", ("?", "#ff00ff"))
                cv.create_rectangle(o + x * n, o + y * n, o + x * n + n, o + y * n + n, fill=col, outline="#bfae86")
                if ch not in "#. ":
                    cv.create_text(o + x * n + n / 2, o + y * n + n / 2, text=ch, fill="#111", font=("TkFixedFont", 12, "bold"))
        line_cols = {"D": "#b08050", "T": "#d8c060", "H": "#5aa89a"}
        for y in range(h):
            for x in range(w):
                for d in (0, 3) + ((1,) if x == w - 1 else ()) + ((2,) if y == h - 1 else ()):
                    ch = fg.line_at(self.rows, x, y, d)
                    x0, y0 = o + x * n, o + y * n
                    seg = {0: (x0, y0, x0 + n, y0), 1: (x0 + n, y0, x0 + n, y0 + n), 2: (x0, y0 + n, x0 + n, y0 + n), 3: (x0, y0, x0, y0 + n)}[d]
                    if ch in "-|":
                        cv.create_line(*seg, fill=fg.EDGE_LINES["wall"][1], width=4)
                    elif ch in line_cols:
                        cv.create_line(*seg, fill=line_cols[ch], width=6)
                        cv.create_text((seg[0] + seg[2]) / 2, (seg[1] + seg[3]) / 2, text=ch, fill="#111", font=("TkFixedFont", 8, "bold"))
                    elif ch in fg.LEDGE_DIR:
                        cv.create_line(*seg, fill="#9fd3c7", width=4, dash=(3, 2))
                        mx, my = (seg[0] + seg[2]) / 2, (seg[1] + seg[3]) / 2
                        dx, dy = fg.DIRS[fg.LEDGE_DIR[ch]]
                        cv.create_line(mx - dx * 7, my - dy * 7, mx + dx * 7, my + dy * 7, fill="#2a6a60", width=2, arrow="last")

    def set_value(self, value):
        self._loading = True
        self.rows = [str(r) for r in value] if isinstance(value, list) else []
        self._draw()
        self._loading = False

    def value(self):
        return True, list(self.rows)


def make_editor(master, field: Field, choices, on_change, compact=False) -> Editor:
    t = field.type
    if t == "tile_grid":
        return TileGridEditor(master, field, choices, on_change)
    if t in ("str",) and (field.options or field.source):
        return EnumEditor(master, field, choices, on_change)
    if t in ("str", "int", "float"):
        return ScalarEditor(master, field, choices, on_change, width=10 if compact else 18)
    if t == "text":
        return TextEditor(master, field, choices, on_change)
    if t == "bool":
        return BoolEditor(master, field, choices, on_change)
    if t in ("enum", "ref"):
        return EnumEditor(master, field, choices, on_change, width=22 if compact else 28)
    if t in ("enum_list", "ref_list", "enum_multi"):
        return ListEditor(master, field, choices, on_change)
    if t == "map":
        return MapEditor(master, field, choices, on_change)
    if t == "table":
        return TableEditor(master, field, choices, on_change)
    if t == "object":
        return ObjectEditor(master, field, choices, on_change)
    if t == "list":
        return ValueListEditor(master, field, choices, on_change)
    if t == "object_list":
        return ObjectListEditor(master, field, choices, on_change)
    if compact:
        return JsonEditor(master, field, choices, on_change, height=1)
    return JsonEditor(master, field, choices, on_change)


class Form(ttk.Frame):
    """Label + editor rows for a list of fields. Optional fields get an
    'include' checkbox; unticking removes the key from the data."""

    def __init__(self, master, fields, choices, on_change, on_field_change=None):
        super().__init__(master, style="Form.TFrame")
        self.fields = fields
        self.choices = choices
        self.on_change = on_change
        self.on_field_change = on_field_change     # (name, ok, value, present) for live writes
        self.rows: dict = {}
        self.columnconfigure(1, weight=1)
        for i, f in enumerate(fields):
            self._row(i, f)

    def _row(self, i, f: Field):
        lab = ttk.Frame(self, style="Form.TFrame")
        lab.grid(row=i * 2, column=0, sticky="nw", padx=(0, 10), pady=(6, 0))
        present = tk.BooleanVar(value=True)
        if f.optional:
            ttk.Checkbutton(lab, variable=present, command=lambda n=f.name: self._toggle(n)).pack(side="left")
        ttk.Label(lab, text=f.label, style="Field.TLabel").pack(side="left")
        ed = make_editor(self, f, self.choices, lambda n=f.name: self._edited(n))
        ed.grid(row=i * 2, column=1, sticky="w", pady=(6, 0))
        if f.help:
            ttk.Label(self, text=f.help, style="Help.TLabel", wraplength=560, justify="left").grid(
                row=i * 2 + 1, column=1, sticky="w")
        self.rows[f.name] = {"field": f, "editor": ed, "present": present}

    def _set_enabled(self, widget, enabled):
        for child in widget.winfo_children():
            try:
                if enabled:
                    child.configure(state=getattr(child, "_cm_state", "normal"))
                else:
                    child.configure(state="disabled")
            except tk.TclError:
                pass
            self._set_enabled(child, enabled)

    def _toggle(self, name):
        row = self.rows[name]
        on = row["present"].get()
        self._set_enabled(row["editor"], on)
        if on:
            ok, v = row["editor"].value()
            if not ok or v in (None, "", [], {}):
                row["editor"].set_value(row["field"].default_value())
        self._edited(name)

    def _edited(self, name):
        if self.on_field_change:
            row = self.rows[name]
            ok, v = row["editor"].value()
            self.on_field_change(name, ok, v, row["present"].get())
        self.on_change()

    def load(self, data: dict):
        for name, row in self.rows.items():
            f = row["field"]
            has = name in data
            row["present"].set(has or not f.optional)
            # enable first: Tk ignores inserts into disabled Listbox/Text widgets
            self._set_enabled(row["editor"], True)
            row["editor"].set_value(data[name] if has else f.default_value())
            if not (has or not f.optional):
                self._set_enabled(row["editor"], False)

    def collect(self):
        out = {}
        for name, row in self.rows.items():
            if not row["present"].get():
                continue
            ok, v = row["editor"].value()
            if not ok:
                return False, None
            out[name] = v
        return True, out
