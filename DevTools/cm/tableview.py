"""Spreadsheet view of a collection section: one row per entry, one column per
simple field (text, numbers, true/false, dropdowns). Nested fields (lists,
maps, effects) stay in the form view.

  click a header       sort (again to reverse); numbers sort as numbers
  double-click a cell  edit it in place: Enter saves, Esc cancels, Tab moves right
  double-click an id   open that entry in the form view
  true/false cells     double-click toggles
  empty optional cell  removes the field from the entry
Every change goes through the same path as the form (undo, review, validate).
"""
from __future__ import annotations

import json
import tkinter as tk
from tkinter import ttk

from . import bulk
from .widgets import _num

SIMPLE = {"str", "text", "int", "float", "bool", "enum", "ref"}


def _show(v) -> str:
    if v is None:
        return ""
    if isinstance(v, bool):
        return "✓" if v else "·"
    if isinstance(v, float):
        return f"{v:g}"
    s = str(v).replace("\n", " ⏎ ")
    return s if len(s) <= 80 else s[:77] + "..."


class TableView(ttk.Frame):
    def __init__(self, tabview, section_index: int):
        super().__init__(tabview.right, style="Panel.TFrame")
        self.tv, self.app, self.p = tabview, tabview.app, tabview.p
        self.si = section_index
        self.sec = self.p.by_tab[tabview.tab].sections[section_index]
        self.fields = [f for f in self.sec.fields if f.type in SIMPLE]
        self.levels = [lvl["name"] for lvl in self.sec.levels]
        self.columns = ["_key"] + [f"_g{i}" for i in range(len(self.levels))] + [f.name for f in self.fields]
        self.sort_col, self.sort_rev = None, False
        self.editor = None
        self.rows: dict = {}          # iid -> EntryRef

        bar = ttk.Frame(self, style="Panel.TFrame", padding=(14, 0, 14, 6))
        bar.pack(fill="x")
        self.info = ttk.Label(bar, text="", style="Sub.TLabel")
        self.info.pack(side="left")
        hidden = [f.label for f in self.sec.fields if f.type not in SIMPLE]
        self.search_entry = ttk.Entry(bar, textvariable=tabview.search, width=28)
        self.search_entry.pack(side="right")
        ttk.Label(bar, text="Search", style="Bar.TLabel").pack(side="right", padx=(0, 6))
        self.bulk_btn = ttk.Button(bar, text="Bulk edit...", command=self.open_bulk)
        self.bulk_btn.pack(side="right", padx=(0, 14))
        if hidden:
            hint = ttk.Frame(self, style="Panel.TFrame", padding=(14, 0, 14, 4))
            hint.pack(fill="x")
            ttk.Label(hint, text="Not shown here (edit in the form view): " + ", ".join(hidden[:6]) + (" ..." if len(hidden) > 6 else ""),
                      style="Muted.TLabel").pack(side="left")

        wrap = ttk.Frame(self, style="Panel.TFrame")
        wrap.pack(fill="both", expand=True, padx=(14, 0))
        self.tree = ttk.Treeview(wrap, columns=self.columns, show="headings", selectmode="extended")
        ys = ttk.Scrollbar(wrap, orient="vertical", command=self.tree.yview)
        xs = ttk.Scrollbar(wrap, orient="horizontal", command=self.tree.xview)
        self.tree.configure(yscrollcommand=ys.set, xscrollcommand=xs.set)
        self.tree.grid(row=0, column=0, sticky="nsew")
        ys.grid(row=0, column=1, sticky="ns")
        xs.grid(row=1, column=0, sticky="ew")
        wrap.rowconfigure(0, weight=1)
        wrap.columnconfigure(0, weight=1)
        heads = [(self.sec.key_label, "_key")] + [(n.capitalize(), f"_g{i}") for i, n in enumerate(self.levels)] + [(f.label, f.name) for f in self.fields]
        for text, col in heads:
            self.tree.heading(col, text=text, command=lambda c=col: self._sort(c))
            f = self._field(col)
            width = 70 if f is not None and f.type in ("int", "float", "bool") else 240 if f is not None and f.type == "text" else 140
            self.tree.column(col, width=max(width, 9 * len(text) + 16), stretch=False, anchor="w")
        self.tree.tag_configure("odd", background=self.app_color("field"))
        self.tree.bind("<Double-1>", self._double)
        self.tree.bind("<Return>", lambda e: self._edit_focused())
        self.tree.bind("<Button-1>", lambda e: self._end_edit(True), add="+")
        self.tree.bind("<Control-a>", lambda e: (self.tree.selection_set(self.tree.get_children()), "break")[1])
        self.tree.bind("<<TreeviewSelect>>", lambda e: self._update_bulk())

    def app_color(self, name):
        from .widgets import COLORS
        return COLORS[name]

    def _field(self, col):
        return next((f for f in self.fields if f.name == col), None)

    # ------------------------------------------------------------ rows

    def refresh(self):
        self._end_edit(False)
        q = self.tv.search.get().strip().lower()
        sel = {self.rows[i] for i in self.tree.selection() if i in self.rows}
        self.tree.delete(*self.tree.get_children())
        self.rows.clear()
        refs = self.p.entries(self.tv.tab, self.si)
        data = []
        for r in refs:
            e = self.p.get(r)
            if not isinstance(e, dict):
                continue
            label = self.p.display_name(r)
            if q and q not in label.lower() and q not in "/".join(map(str, r.groups)).lower():
                continue
            vals = [str(r.key)] + [str(g) for g in r.groups] + [_show(e.get(f.name)) for f in self.fields]
            data.append((r, e, vals))
        if self.sort_col is not None:
            idx = self.columns.index(self.sort_col)

            def key(row):
                r, e, vals = row
                f = self._field(self.sort_col)
                raw = e.get(f.name) if f is not None else vals[idx]
                if isinstance(raw, (int, float)) and not isinstance(raw, bool):
                    return (0, float(raw), "")
                return (1 if raw not in (None, "") else 2, 0.0, str(raw).lower())
            data.sort(key=key, reverse=self.sort_rev)
        for n, (r, e, vals) in enumerate(data):
            iid = self.tree.insert("", "end", values=vals, tags=("odd",) if n % 2 else ())
            self.rows[iid] = r
            if r in sel:
                self.tree.selection_add(iid)
        self.info.configure(text=f"{len(data)} {self.sec.label.lower()}  ·  double-click a cell to edit, a header to sort")
        self._update_bulk()

    def selected_refs(self) -> list:
        return [self.rows[i] for i in self.tree.selection() if i in self.rows]

    def _update_bulk(self):
        n = len(self.tree.selection())
        self.bulk_btn.configure(text=f"Bulk edit {n} selected..." if n > 1 else "Bulk edit...")

    def open_bulk(self):
        refs = self.selected_refs()
        if len(refs) < 2:
            self.app.status("Select two or more rows first (Ctrl/Shift-click, or Ctrl+A for every row shown).")
            return
        BulkDialog(self, refs)

    def select_ref(self, ref):
        for iid, r in self.rows.items():
            if r == ref:
                self.tree.selection_set(iid)
                self.tree.focus(iid)
                self.tree.see(iid)
                return

    def _sort(self, col):
        self.sort_rev = not self.sort_rev if self.sort_col == col else False
        self.sort_col = col
        for c in self.columns:
            t = self.tree.heading(c, "text").rstrip(" ▲▼")
            self.tree.heading(c, text=t + ((" ▼" if self.sort_rev else " ▲") if c == col else ""))
        self.refresh()

    # ------------------------------------------------------------ editing

    def _double(self, e):
        if self.tree.identify_region(e.x, e.y) != "cell":
            return
        iid = self.tree.identify_row(e.y)
        col = self.columns[int(self.tree.identify_column(e.x)[1:]) - 1]
        self._edit(iid, col)

    def _edit_focused(self):
        iid = self.tree.focus()
        if iid:
            first = next((f.name for f in self.fields), None)
            if first:
                self._edit(iid, first)

    def _edit(self, iid, col):
        if iid not in self.rows:
            return
        ref = self.rows[iid]
        if col == "_key" or col.startswith("_g"):
            self.tv.set_mode("form", ref)
            return
        f = self._field(col)
        entry = self.p.get(ref)
        if f.type == "bool":
            self._commit(ref, f, not bool(entry.get(f.name, f.default_value())), True)
            return
        if f.type == "text" and "\n" in str(entry.get(f.name, "")):
            self.app.status("This text has line breaks - edit it in the form view.")
            self.tv.set_mode("form", ref)
            return
        bbox = self.tree.bbox(iid, col)
        if not bbox:                       # scrolled out of view: bring it back
            self.tree.see(iid)
            self.tree.update_idletasks()
            bbox = self.tree.bbox(iid, col)
        if not bbox:
            return
        x, y, w, h = bbox
        cur = entry.get(f.name)
        var = tk.StringVar(value="" if cur is None else (f"{cur:g}" if isinstance(cur, float) else str(cur)))
        if f.type in ("enum", "ref") or (f.type == "str" and (f.options or f.source)):
            choices = list(self.p.choices(f))
            ed = ttk.Combobox(self.tree, textvariable=var, values=([""] if f.optional else []) + choices,
                              state="normal" if f.allow_custom or f.type == "str" else "readonly")
            ed.bind("<<ComboboxSelected>>", lambda e: self._end_edit(True))
        else:
            ed = ttk.Entry(self.tree, textvariable=var)
        ed.place(x=x, y=y, width=max(w, 120), height=h)
        ed.focus_set()
        if isinstance(ed, ttk.Entry) and not isinstance(ed, ttk.Combobox):
            ed.select_range(0, "end")
        ed.bind("<Return>", lambda e: (self._end_edit(True), "break")[1])
        ed.bind("<Escape>", lambda e: (self._end_edit(False), "break")[1])
        ed.bind("<Tab>", lambda e: (self._end_edit(True, move=1), "break")[1])
        ed.bind("<FocusOut>", lambda e: self.after(10, lambda: self._end_edit(True)))
        self.editor = (ed, var, iid, ref, f)

    def _end_edit(self, save: bool, move: int = 0):
        if self.editor is None:
            return
        ed, var, iid, ref, f = self.editor
        self.editor = None
        text = var.get()
        ed.destroy()
        if save:
            ok, value, present = self._parse(f, text)
            if not ok:
                self.app.status(f"{f.label}: '{text}' isn't a valid value - not changed.")
            else:
                cur = self.p.get(ref)
                if (f.name in cur) != present or (present and json.dumps(cur.get(f.name)) != json.dumps(value)):
                    self._commit(ref, f, value, present)
        if move and iid in self.rows:
            names = [x.name for x in self.fields]
            i = names.index(f.name) + move
            if 0 <= i < len(names):
                self.after(20, lambda: self._edit(iid, names[i]))

    def _parse(self, f, text):
        """(ok, value, present) for a typed cell."""
        t = text.strip() if f.type not in ("str", "text") else text
        if t == "" and f.optional:
            return True, None, False
        if f.type in ("int", "float"):
            ok, v = _num(f, t)
            return ok, v, True
        if f.type in ("enum", "ref") and not f.allow_custom and t not in self.p.choices(f):
            return False, None, True
        return True, t, True

    def _commit(self, ref, f, value, present):
        self.app.record(f"edit {ref.key} › {f.name} (table)", [self.tv.tab])
        self.p.set_field(ref, f.name, value, remove=not present)
        self.app.mark_changed(self.tv.tab)
        self.app.status(f"{ref.key} › {f.label} = {_show(value) if present else '(removed)'}   (Ctrl+Z undoes)")
        self.refresh()


class BulkDialog(tk.Toplevel):
    """Pick a column and an operation; see every before -> after; Apply is one undo step."""

    def __init__(self, table: TableView, refs: list):
        super().__init__(table.app)
        self.t, self.refs, self.p = table, refs, table.p
        from .widgets import COLORS
        self.title(f"Bulk edit {len(refs)} {table.sec.label.lower()}")
        self.configure(bg=COLORS["panel"])
        self.transient(table.app)
        self.geometry("860x560")
        body = ttk.Frame(self, style="Form.TFrame", padding=14)
        body.pack(fill="both", expand=True)
        row = ttk.Frame(body, style="Form.TFrame")
        row.pack(fill="x")
        ttk.Label(row, text="Column", style="Field.TLabel").pack(side="left")
        self.col = tk.StringVar(value=table.fields[0].label)
        labels = [f.label for f in table.fields]
        cb = ttk.Combobox(row, textvariable=self.col, values=labels, state="readonly", width=22)
        cb._cm_state = "readonly"
        cb.pack(side="left", padx=(6, 16))
        cb.bind("<<ComboboxSelected>>", lambda e: self._column_changed())
        ttk.Label(row, text="Operation", style="Field.TLabel").pack(side="left")
        self.op = tk.StringVar()
        self.op_box = ttk.Combobox(row, textvariable=self.op, state="readonly", width=22)
        self.op_box._cm_state = "readonly"
        self.op_box.pack(side="left", padx=(6, 0))
        self.op_box.bind("<<ComboboxSelected>>", lambda e: self._op_changed())
        self.vals = ttk.Frame(body, style="Form.TFrame")
        self.vals.pack(fill="x", pady=(10, 4))
        self.a, self.b = tk.StringVar(), tk.StringVar()
        self.a.trace_add("write", lambda *_: self._preview())
        self.b.trace_add("write", lambda *_: self._preview())
        self.summary = ttk.Label(body, text="", style="Sub.TLabel")
        self.summary.pack(anchor="w", pady=(4, 4))
        tf = ttk.Frame(body, style="Form.TFrame")
        tf.pack(fill="both", expand=True)
        self.tree = ttk.Treeview(tf, columns=("entry", "before", "after", "note"), show="headings")
        for c, w, text in (("entry", 220, "Entry"), ("before", 160, "Before"), ("after", 160, "After"), ("note", 220, "")):
            self.tree.heading(c, text=text)
            self.tree.column(c, width=w, stretch=(c == "note"))
        self.tree.tag_configure("skip", foreground="#e07a5f")
        self.tree.tag_configure("same", foreground=COLORS["muted"])
        sb = ttk.Scrollbar(tf, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=sb.set)
        self.tree.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        bar = ttk.Frame(body, style="Form.TFrame")
        bar.pack(fill="x", pady=(10, 0))
        ttk.Button(bar, text="Cancel", command=self.destroy).pack(side="right")
        self.apply_btn = ttk.Button(bar, text="Apply", style="Accent.TButton", command=self.apply)
        self.apply_btn.pack(side="right", padx=6)
        self.bind("<Escape>", lambda e: self.destroy())
        self.plan: list = []
        self._column_changed()
        self.grab_set()

    def field(self):
        return next(f for f in self.t.fields if f.label == self.col.get())

    def _column_changed(self):
        ops = bulk.ops_for(self.field())
        self.op_box.configure(values=[bulk.OPS[o] for o in ops])
        self.op.set(bulk.OPS[ops[0]])
        self._op_changed()

    def _op_key(self):
        return next(k for k, v in bulk.OPS.items() if v == self.op.get())

    def _op_changed(self):
        for w in self.vals.winfo_children():
            w.destroy()
        f, op = self.field(), self._op_key()
        self.a.set("")
        self.b.set("")
        if op == "clear":
            pass
        elif f.type == "bool":
            self.a.set("true")
            for v in ("true", "false"):
                ttk.Radiobutton(self.vals, text=v, value=v, variable=self.a).pack(side="left", padx=(0, 10))
        elif op == "replace":
            ttk.Label(self.vals, text="Find", style="Field.TLabel").pack(side="left")
            ttk.Entry(self.vals, textvariable=self.a, width=26).pack(side="left", padx=(6, 14))
            ttk.Label(self.vals, text="Replace with", style="Field.TLabel").pack(side="left")
            ttk.Entry(self.vals, textvariable=self.b, width=26).pack(side="left", padx=(6, 0))
        elif f.type in ("enum", "ref") or (f.type == "str" and (f.options or f.source)):
            box = ttk.Combobox(self.vals, textvariable=self.a, values=list(self.p.choices(f)),
                               state="normal" if f.allow_custom or f.type == "str" else "readonly", width=30)
            box.pack(side="left")
        else:
            hint = {"set": "New value", "add": "Amount (negative subtracts)", "scale": "Percent (+10 = 10% more, -20 = 20% less)"}[op]
            ttk.Label(self.vals, text=hint, style="Field.TLabel").pack(side="left")
            e = ttk.Entry(self.vals, textvariable=self.a, width=16)
            e.pack(side="left", padx=(6, 0))
            e.focus_set()
            if f.min is not None or f.max is not None:
                ttk.Label(self.vals, text=f"   allowed: {f.min if f.min is not None else ''}..{f.max if f.max is not None else ''}",
                          style="Muted.TLabel").pack(side="left")
        self._preview()

    def _preview(self):
        f, op = self.field(), self._op_key()
        choices = self.p.choices(f) if (f.options or f.source) else None
        self.plan = []
        self.tree.delete(*self.tree.get_children())
        counts = {"change": 0, "same": 0, "skip": 0}
        ready = op == "clear" or f.type == "bool" or self.a.get() != ""
        for r in self.refs:
            e = self.p.get(r) or {}
            present = f.name in e
            cur = e.get(f.name)
            if not ready:
                status, new, keep, note = "same", cur, present, ""
            else:
                status, new, keep, note = bulk.apply_op(f, op, self.a.get(), self.b.get(), cur, present, choices)
            counts[status] += 1
            if status == "change":
                self.plan.append((r, new, keep))
            after = "(removed)" if status == "change" and not keep else (_show(new) if status == "change" else "")
            self.tree.insert("", "end", values=(self.p.display_name(r), _show(cur) if present else "(none)", after,
                                                note or ("unchanged" if status == "same" and ready else "")),
                             tags=(status,) if status != "change" else ())
        self.summary.configure(text=f"{counts['change']} will change" + (f", {counts['same']} unchanged" if counts["same"] else "")
                               + (f", {counts['skip']} skipped (see the notes)" if counts["skip"] else ""))
        self.apply_btn.configure(text=f"Apply to {counts['change']}")
        self.apply_btn.state(["!disabled"] if self.plan else ["disabled"])

    def apply(self):
        if not self.plan:
            return
        f = self.field()
        app = self.t.app
        app.record(f"bulk edit {f.label} on {len(self.plan)} entries", [self.t.tv.tab])
        for r, new, keep in self.plan:
            self.p.set_field(r, f.name, new, remove=not keep)
        app.mark_changed(self.t.tv.tab)
        app.status(f"Bulk edit: {f.label} changed on {len(self.plan)} entries - not saved yet (Ctrl+Z undoes all of it).")
        self.destroy()
        self.t.refresh()
