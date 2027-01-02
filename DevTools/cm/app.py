"""Main window: one tab per data file (from DevTools/schemas), an entry list on
the left and a form on the right. Edits go straight into the in-memory data;
Save writes only the files that changed (minimal diffs, see cm/splice.py)."""
from __future__ import annotations

import json
import os
import tkinter as tk
from tkinter import filedialog, messagebox, ttk

from . import catalog, diff, previews, usages, widgets
from .history import History
from .tableview import SIMPLE, TableView
from .config import Config, is_project_root
from .project import EntryRef, Project
from .panels import ProblemsPanel
from .testpanel import TestRunner
from .validate import validate
from .widgets import COLORS, Form, JsonEditor

APP_TITLE = "Uldtale Content Manager"


def apply_theme(root: tk.Tk, dark: bool) -> None:
    widgets.set_palette("dark" if dark else "light")
    c = COLORS
    st = ttk.Style(root)
    st.theme_use("clam")
    root.configure(bg=c["bg"])
    st.configure(".", background=c["bg"], foreground=c["fg"], fieldbackground=c["field"],
                 bordercolor=c["border"], lightcolor=c["panel"], darkcolor=c["bg"],
                 troughcolor=c["panel"], selectbackground=c["select"], selectforeground=c["fg"],
                 insertcolor=c["fg"], font=("TkDefaultFont", 10))
    st.configure("TFrame", background=c["bg"])
    st.configure("Form.TFrame", background=c["panel"])
    st.configure("Panel.TFrame", background=c["panel"])
    st.configure("TLabel", background=c["bg"], foreground=c["fg"])
    for name, fg, font in [("Field", c["fg"], ("TkDefaultFont", 10, "bold")),
                           ("Help", c["muted"], ("TkDefaultFont", 9)),
                           ("Muted", c["muted"], ("TkDefaultFont", 9)),
                           ("Error", "#e07a5f", ("TkDefaultFont", 9)),
                           ("Section", c["accent"], ("TkDefaultFont", 10, "bold"))]:
        st.configure(f"{name}.TLabel", background=c["panel"], foreground=fg, font=font)
    st.configure("Title.TLabel", background=c["panel"], foreground=c["accent"], font=("TkDefaultFont", 15, "bold"))
    st.configure("Sub.TLabel", background=c["panel"], foreground=c["muted"])
    st.configure("Bar.TLabel", background=c["bg"], foreground=c["muted"])
    st.configure("TButton", background=c["field"], foreground=c["fg"], padding=(8, 3), bordercolor=c["border"])
    st.map("TButton", background=[("active", c["select"]), ("disabled", c["bg"])],
           foreground=[("disabled", c["muted"])])
    st.configure("Accent.TButton", background=c["accent"], foreground="#111111")
    st.map("Accent.TButton", background=[("active", c["accent"])])
    st.configure("TCheckbutton", background=c["panel"], foreground=c["fg"])
    st.configure("Bar.TCheckbutton", background=c["bg"], foreground=c["fg"])
    st.map("TCheckbutton", background=[("active", c["panel"])])
    st.configure("TEntry", fieldbackground=c["field"], foreground=c["fg"])
    st.configure("Bad.TEntry", fieldbackground=c["error"], foreground=c["fg"])
    st.configure("TCombobox", fieldbackground=c["field"], foreground=c["fg"], background=c["field"])
    st.map("TCombobox", fieldbackground=[("readonly", c["field"]), ("disabled", c["bg"])],
           foreground=[("disabled", c["muted"])])
    root.option_add("*TCombobox*Listbox.background", c["field"])
    root.option_add("*TCombobox*Listbox.foreground", c["fg"])
    root.option_add("*TCombobox*Listbox.selectBackground", c["select"])
    st.configure("Treeview", background=c["panel"], fieldbackground=c["panel"], foreground=c["fg"], rowheight=22)
    st.map("Treeview", background=[("selected", c["select"])], foreground=[("selected", c["fg"])])
    st.configure("Treeview.Heading", background=c["bg"], foreground=c["muted"])
    st.configure("TNotebook", background=c["bg"], borderwidth=0)
    st.configure("TNotebook.Tab", background=c["bg"], foreground=c["muted"], padding=(8, 4), font=("TkDefaultFont", 10))
    st.map("TNotebook.Tab", background=[("selected", c["panel"])], foreground=[("selected", c["accent"])])
    st.configure("TPanedwindow", background=c["bg"])
    # sidebar, start page and guide box
    st.configure("Side.TFrame", background=c["bg"])
    st.configure("Nav.Treeview", background=c["bg"], fieldbackground=c["bg"], foreground=c["fg"],
                 rowheight=26, font=("TkDefaultFont", 10), borderwidth=0)
    st.map("Nav.Treeview", background=[("selected", c["select"])], foreground=[("selected", c["accent"])])
    st.configure("Crumb.TLabel", background=c["panel"], foreground=c["muted"], font=("TkDefaultFont", 9))
    st.configure("Section.TLabel", background=c["panel"], foreground=c["accent"], font=("TkDefaultFont", 10, "bold"))
    st.configure("Entry.TLabel", background=c["panel"], foreground=c["fg"], font=("TkDefaultFont", 13, "bold"))
    st.configure("Guide.TFrame", background=c["field"])
    st.configure("GuideHead.TLabel", background=c["field"], foreground=c["accent"], font=("TkDefaultFont", 9, "bold"))
    st.configure("Guide.TLabel", background=c["field"], foreground=c["fg"], font=("TkDefaultFont", 10))
    st.configure("Card.TFrame", background=c["field"], bordercolor=c["border"], relief="solid", borderwidth=1)
    st.configure("CardTitle.TLabel", background=c["field"], foreground=c["accent"], font=("TkDefaultFont", 11, "bold"))
    st.configure("Card.TLabel", background=c["field"], foreground=c["fg"], font=("TkDefaultFont", 9))
    st.configure("CardMuted.TLabel", background=c["field"], foreground=c["muted"], font=("TkDefaultFont", 9))
    st.configure("Step.TLabel", background=c["field"], foreground=c["accent"], font=("TkDefaultFont", 18, "bold"))
    st.configure("Cat.TLabel", background=c["panel"], foreground=c["accent"], font=("TkDefaultFont", 13, "bold"))
    st.configure("Big.TLabel", background=c["panel"], foreground=c["accent"], font=("TkDefaultFont", 20, "bold"))
    st.configure("Item.TFrame", background=c["panel"], bordercolor=c["border"], relief="solid", borderwidth=1)
    st.configure("Flat.TButton", background=c["panel"], foreground=c["muted"], padding=(6, 1), borderwidth=0)
    st.map("Flat.TButton", background=[("active", c["field"])], foreground=[("active", c["accent"])])


class ScrollFrame(ttk.Frame):
    """A vertically scrollable frame (canvas + inner frame)."""

    def __init__(self, master):
        super().__init__(master, style="Panel.TFrame")
        self.canvas = tk.Canvas(self, bg=COLORS["panel"], highlightthickness=0)
        sb = ttk.Scrollbar(self, orient="vertical", command=self.canvas.yview)
        self.inner = ttk.Frame(self.canvas, style="Form.TFrame", padding=(14, 10))
        self.inner.bind("<Configure>", lambda e: self.canvas.configure(scrollregion=self.canvas.bbox("all")))
        self._win = self.canvas.create_window((0, 0), window=self.inner, anchor="nw")
        self.canvas.bind("<Configure>", lambda e: self.canvas.itemconfigure(self._win, width=e.width))
        self.canvas.configure(yscrollcommand=sb.set)
        self.canvas.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        for w in (self.canvas, self.inner):
            w.bind("<Enter>", lambda e: self._wheel(True))
            w.bind("<Leave>", lambda e: self._wheel(False))

    def _wheel(self, on):
        if on:
            self.bind_all("<MouseWheel>", lambda e: self.canvas.yview_scroll(int(-e.delta / 120), "units"))
            self.bind_all("<Button-4>", lambda e: self.canvas.yview_scroll(-3, "units"))
            self.bind_all("<Button-5>", lambda e: self.canvas.yview_scroll(3, "units"))
        else:
            self.unbind_all("<MouseWheel>")
            self.unbind_all("<Button-4>")
            self.unbind_all("<Button-5>")

    def to_top(self):
        self.canvas.yview_moveto(0)


class NewEntryDialog(tk.Toplevel):
    """Ask for group (levels), display name and id for a new entry."""

    def __init__(self, app, tab: str, section_index: int, copy_from: EntryRef | None = None):
        super().__init__(app)
        self.app, self.tab, self.si, self.copy_from = app, tab, section_index, copy_from
        self.p = app.project
        self.section = self.p.by_tab[tab].sections[section_index]
        self.result: EntryRef | None = None
        self.title(("Duplicate " if copy_from else "New ") + self.section.label.rstrip("s").lower())
        self.configure(bg=COLORS["panel"])
        self.transient(app)
        body = ttk.Frame(self, style="Form.TFrame", padding=16)
        body.pack(fill="both", expand=True)
        row = 0
        self.group_vars = []
        for li, lvl in enumerate(self.section.levels):
            ttk.Label(body, text=lvl["name"].capitalize(), style="Field.TLabel").grid(row=row, column=0, sticky="w", pady=4)
            v = tk.StringVar(value=(copy_from.groups[li] if copy_from else ""))
            cb = ttk.Combobox(body, textvariable=v, width=28)
            cb.grid(row=row, column=1, sticky="w", pady=4)
            cb.bind("<Button-1>", lambda e, i=li, box=cb: box.configure(values=self._group_opts(i)))
            cb.configure(values=self._group_opts(li))
            if not v.get() and cb.cget("values"):
                v.set(cb.cget("values")[0])
            if lvl.get("help"):
                ttk.Label(body, text=lvl["help"], style="Help.TLabel").grid(row=row + 1, column=1, sticky="w")
                row += 1
            self.group_vars.append(v)
            row += 1
        has_name = "name" in self.section.field_map
        self.name_var = tk.StringVar()
        if has_name:
            ttk.Label(body, text="Name", style="Field.TLabel").grid(row=row, column=0, sticky="w", pady=4)
            e = ttk.Entry(body, textvariable=self.name_var, width=32)
            e.grid(row=row, column=1, sticky="w", pady=4)
            e.focus_set()
            row += 1
        ttk.Label(body, text=self.section.key_label, style="Field.TLabel").grid(row=row, column=0, sticky="w", pady=4)
        self.key_var = tk.StringVar()
        ke = ttk.Entry(body, textvariable=self.key_var, width=32)
        ke.grid(row=row, column=1, sticky="w", pady=4)
        if not has_name:
            ke.focus_set()
        row += 1
        if self.section.key_help:
            ttk.Label(body, text=self.section.key_help, style="Help.TLabel", wraplength=360).grid(row=row, column=1, sticky="w")
            row += 1
        self._auto_key = True
        self.name_var.trace_add("write", self._name_changed)
        self.key_var.trace_add("write", lambda *_: self._key_edited())
        if copy_from:
            src = self.p.get(copy_from) or {}
            nm = src.get("name", "") if isinstance(src, dict) else ""
            self.name_var.set(f"{nm} Copy" if nm else "")
            if not has_name:
                self.key_var.set(f"{copy_from.key}_copy")
        self.err = ttk.Label(body, text="", style="Error.TLabel")
        self.err.grid(row=row, column=0, columnspan=2, sticky="w", pady=(6, 0))
        row += 1
        btns = ttk.Frame(body, style="Form.TFrame")
        btns.grid(row=row, column=0, columnspan=2, sticky="e", pady=(10, 0))
        ttk.Button(btns, text="Cancel", command=self.destroy).pack(side="right")
        ttk.Button(btns, text="Create", style="Accent.TButton", command=self._ok).pack(side="right", padx=6)
        self.bind("<Return>", lambda e: self._ok())
        self.bind("<Escape>", lambda e: self.destroy())
        self.grab_set()

    def _group_opts(self, level):
        parents = tuple(v.get() for v in self.group_vars[:level])
        return self.p.group_options(self.tab, self.si, level, parents)

    def _name_changed(self, *_):
        if self._auto_key:
            self._setting = True
            self.key_var.set(self.p.suggest_key(self.section, self.name_var.get()))
            self._setting = False

    def _key_edited(self):
        if not getattr(self, "_setting", False):
            self._auto_key = False

    def _ok(self):
        key = self.key_var.get().strip()
        groups = tuple(v.get().strip() for v in self.group_vars)
        if any(not g for g in groups):
            self.err.configure(text="Pick a value for every group.")
            return
        problem = self.p.key_problem(self.section, key)
        if problem:
            self.err.configure(text=problem)
            return
        if key in [r.key for r in self.p.entries(self.tab, self.si) if r.groups == groups]:
            self.err.configure(text=f"'{key}' already exists here.")
            return
        if self.copy_from:
            entry = json.loads(json.dumps(self.p.get(self.copy_from)))
        else:
            entry = self.p.template_for(self.section)
            # fill group-mirroring fields like an armor's type/slot
            for lvl, g in zip(self.section.levels, groups):
                for fname in lvl.get("sets", []):
                    entry[fname] = g
        if "name" in self.section.field_map and self.name_var.get().strip():
            entry["name"] = self.name_var.get().strip()
        self.app.record(f"create {key}", [self.tab])
        self.result = self.p.add_entry(self.tab, self.si, groups, key, entry)
        self.destroy()


class TabView(ttk.Frame):
    """One data file: entry tree on the left, form on the right."""

    def __init__(self, app, tab: str):
        super().__init__(app.content)
        self.app, self.tab = app, tab
        self.p: Project = app.project
        self.schema = self.p.by_tab[tab]
        self.current: EntryRef | None = None
        self.iid_to_ref: dict = {}
        self.forms: dict = {}

        pw = ttk.PanedWindow(self, orient="horizontal")
        pw.pack(fill="both", expand=True)
        left = ttk.Frame(pw, padding=(6, 6, 2, 6))
        right = ttk.Frame(pw, style="Panel.TFrame")
        self.right = right
        self.pw, self.left = pw, left
        self.mode = "form"
        self.tables: dict = {}            # section index -> TableView
        pw.add(left, weight=0)
        pw.add(right, weight=1)
        self._sash_set = False

        def place_sash(_e=None):
            if not self._sash_set and pw.winfo_width() > 400:
                pw.sashpos(0, 330)
                self._sash_set = True
        pw.bind("<Configure>", place_sash, add="+")

        bar = ttk.Frame(left)
        bar.pack(fill="x")
        self.entry_buttons = []
        for i, (text, cmd) in enumerate([("New", self.new), ("Duplicate", self.duplicate), ("Rename", self.rename), ("Delete", self.delete)]):
            b = ttk.Button(bar, text=text, command=cmd, width=1, padding=(2, 3))
            b.grid(row=0, column=i, sticky="ew", padx=(0, 3))
            self.entry_buttons.append(b)
            bar.columnconfigure(i, weight=1, uniform="btn")
        srow = ttk.Frame(left)
        srow.pack(fill="x", pady=6)
        ttk.Label(srow, text="Search", style="Bar.TLabel").pack(side="left", padx=(0, 6))
        self.search = tk.StringVar()
        se = ttk.Entry(srow, textvariable=self.search)
        se.pack(side="left", fill="x", expand=True)
        self.search.trace_add("write", lambda *_: self._search_changed())
        self.search_entry = se
        tf = ttk.Frame(left)
        tf.pack(fill="both", expand=True)
        self.tree = ttk.Treeview(tf, show="tree", selectmode="browse")
        sb = ttk.Scrollbar(tf, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=sb.set)
        self.tree.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        self.tree.bind("<<TreeviewSelect>>", self._selected)
        self.tree.tag_configure("group", foreground=COLORS["muted"])
        self.tree.tag_configure("section", foreground=COLORS["accent"])

        head = ttk.Frame(right, style="Panel.TFrame", padding=(14, 10, 14, 4))
        head.pack(fill="x")
        top = ttk.Frame(head, style="Panel.TFrame")
        top.pack(fill="x")
        ttk.Label(top, text=tab, style="Title.TLabel").pack(side="left")
        ttk.Label(top, text="   %s  ·  %s" % (catalog.category_of(self.schema), self.schema.file),
                  style="Crumb.TLabel").pack(side="left", anchor="s", pady=(0, 3))
        self.guide_btn = ttk.Button(top, style="Flat.TButton", command=app.toggle_guides)
        self.guide_btn.pack(side="right")
        self.used_btn = ttk.Button(top, style="Flat.TButton", command=self.show_usages)
        self.used_btn.pack(side="right", padx=(0, 8))
        self.preview_btn = ttk.Button(top, style="Flat.TButton", command=app.toggle_previews)
        self.table_sections = [i for i, sec in enumerate(self.schema.sections)
                               if sec.kind == "collection" and sum(f.type in SIMPLE for f in sec.fields) >= 2]
        self.mode_btn = ttk.Button(top, text="▦ Table view", style="Flat.TButton",
                                   command=lambda: self.set_mode("form" if self.mode == "table" else "table"))
        if self.table_sections:
            self.mode_btn.pack(side="right", padx=(0, 8))
        self.previews: dict = {}          # section index -> Preview
        self._preview_job = None
        what, when = catalog.guide_of(self.schema)
        self.guide = ttk.Frame(head, style="Guide.TFrame", padding=(12, 8))
        for i, (h, t) in enumerate([("WHAT IT IS", what), ("EDIT THIS TO", when)]):
            if not t:
                continue
            ttk.Label(self.guide, text=h, style="GuideHead.TLabel", width=14).grid(row=i, column=0, sticky="nw", pady=2)
            lbl = ttk.Label(self.guide, text=t, style="Guide.TLabel", justify="left", wraplength=700)
            lbl.grid(row=i, column=1, sticky="w", pady=2)
            self._wrap(lbl, 160)
        self.guide.columnconfigure(1, weight=1)
        self.title_lbl = ttk.Label(head, text="", style="Entry.TLabel")
        self.title_lbl.pack(anchor="w", pady=(8, 0))
        self.sub_lbl = ttk.Label(head, text="", style="Sub.TLabel", wraplength=760, justify="left")
        self.sub_lbl.pack(anchor="w")
        self._wrap(self.sub_lbl, 40)
        self.show_guide(app.cfg.get("show_guides", True))
        self.scroll = ScrollFrame(right)
        self.scroll.pack(fill="both", expand=True)
        self.other_frame = None
        self.refresh_tree()

    def _wrap(self, label, margin):
        """Re-wrap a label's text when the section is resized (the entry list takes ~300 px)."""
        self.bind("<Configure>", lambda e, l=label: l.configure(wraplength=max(240, e.width - 340 - margin)), add="+")

    def show_guide(self, on: bool):
        if on:
            self.guide.pack(fill="x", pady=(8, 0), before=self.title_lbl)
        else:
            self.guide.pack_forget()
        self.guide_btn.configure(text="Hide guide" if on else "Show guide")

    # ------------------------------------------------------------- tree

    def refresh_tree(self, select: EntryRef | None = None):
        q = self.search.get().strip().lower()
        self.tree.delete(*self.tree.get_children())
        self.iid_to_ref.clear()
        multi = len(self.schema.sections) > 1
        first = None
        for si, sec in enumerate(self.schema.sections):
            parent = ""
            if multi:
                parent = self.tree.insert("", "end", text=sec.label, open=True, tags=("section",))
                if sec.kind == "settings":
                    ref = EntryRef(self.tab, si)
                    self.iid_to_ref[parent] = ref
                    first = first or parent
                    continue
            if sec.kind == "settings":
                iid = self.tree.insert(parent, "end", text=sec.label)
                self.iid_to_ref[iid] = EntryRef(self.tab, si)
                first = first or iid
                continue
            groups = {}
            for ref in self.p.entries(self.tab, si):
                label = self.p.display_name(ref)
                if q and q not in label.lower() and q not in "/".join(map(str, ref.groups)).lower():
                    continue
                gparent = parent
                for depth in range(len(ref.groups)):
                    gk = ref.groups[: depth + 1]
                    if gk not in groups:
                        groups[gk] = self.tree.insert(gparent, "end", text=str(gk[-1]), open=bool(q) or depth == 0, tags=("group",))
                    gparent = groups[gk]
                iid = self.tree.insert(gparent, "end", text=label)
                self.iid_to_ref[iid] = ref
                first = first or iid
                if select is not None and ref == select:
                    self.tree.see(iid)
                    self.tree.selection_set(iid)
        if select is None and self.current is not None:
            for iid, r in self.iid_to_ref.items():
                if r == self.current:
                    self.tree.selection_set(iid)
                    self.tree.see(iid)
                    return
        if select is None and self.current is None and first:
            self.tree.selection_set(first)

    def _selected(self, _e=None):
        sel = self.tree.selection()
        if not sel or sel[0] not in self.iid_to_ref:
            return
        self.show(self.iid_to_ref[sel[0]])

    # ------------------------------------------------------------- form

    def _form_for(self, si: int) -> Form:
        if si not in self.forms:
            sec = self.schema.sections[si]
            frame = ttk.Frame(self.scroll.inner, style="Form.TFrame")
            form = Form(frame, sec.fields, self.p.choices, lambda: None, self._field_changed)
            form.pack(fill="x")
            self.forms[si] = (frame, form)
        return self.forms[si]

    def _show_preview(self, ref, before):
        for pv in self.previews.values():
            pv.frame.pack_forget()
        cls = previews.build_for(self.tab, self.p.section(ref).label)
        if cls is None:
            self.preview_btn.pack_forget()
            return
        on = self.app.cfg.get("show_previews", True)
        self.preview_btn.configure(text="Hide preview" if on else "Show preview")
        if not self.preview_btn.winfo_ismapped():
            self.preview_btn.pack(side="right", padx=(0, 8), before=self.used_btn)
        if not on:
            return
        if ref.section not in self.previews:
            self.previews[ref.section] = cls(self.scroll.inner)
        pv = self.previews[ref.section]
        try:
            pv.update(self.p, ref)
        except Exception as e:          # a half-typed value must never break the form
            pv.clear()
            pv.text(f"(preview unavailable: {e})", muted=True)
        pv.frame.pack(fill="x", pady=(0, 10), before=before)

    def _refresh_preview_soon(self):
        if self._preview_job is not None:
            self.after_cancel(self._preview_job)
        def run():
            self._preview_job = None
            if self.current is not None and self.current.section in self.previews:
                self._show_preview(self.current, self.forms[self.current.section][0])
        self._preview_job = self.after(250, run)

    def _update_used(self, ref):
        if not usages.owned_sources(self.p, ref) or ref.key is None:
            self.used_btn.configure(text="")
            self.used_btn.state(["disabled"])
            return
        n = len(usages.find(self.p, ref))
        self.used_btn.state(["!disabled"])
        self.used_btn.configure(text=f"Used in {n} place{'s' if n != 1 else ''}" if n else "Not used anywhere")

    def show_usages(self):
        if self.current is not None:
            self.app.where_used.show_for(self.current)

    def _locked(self) -> str:
        """Why the current section's entries can't be added/renamed/deleted ("" if they can)."""
        if self.current is None:
            return ""
        return self.p.section(self.current).locked

    def _refuse_locked(self) -> bool:
        why = self._locked()
        if why:
            self.app.status(why)
        return bool(why)

    def _search_changed(self):
        self.refresh_tree()
        if self.mode == "table":
            for t in self.tables.values():
                if t.winfo_ismapped():
                    t.refresh()

    def set_mode(self, mode: str, ref: EntryRef | None = None):
        """Switch between the form (one entry) and the table (every entry of a section)."""
        if mode == "table":
            cur = ref or self.current
            si = cur.section if cur is not None and cur.section in self.table_sections else (self.table_sections[0] if self.table_sections else None)
            if si is None:
                return
            self.mode = "table"
            if str(self.left) in self.pw.panes():
                self.pw.forget(self.left)          # the table has every id: give it the room
            self.scroll.pack_forget()
            self.title_lbl.pack_forget()
            self.sub_lbl.pack_forget()
            for i, t in self.tables.items():
                if i != si:
                    t.pack_forget()
            if si not in self.tables:
                self.tables[si] = TableView(self, si)
            t = self.tables[si]
            if not t.winfo_ismapped():
                t.pack(fill="both", expand=True, pady=(4, 0))
            t.refresh()
            if cur is not None and cur.section == si:
                t.select_ref(cur)
            self.mode_btn.configure(text="☰ Form view")
            return
        self.mode = "form"
        if str(self.left) not in self.pw.panes():
            self.pw.insert(0, self.left, weight=0)
            self.after(20, lambda: self.pw.sashpos(0, 330))
        for t in self.tables.values():
            t.pack_forget()
        self.title_lbl.pack(anchor="w", pady=(8, 0))
        self.sub_lbl.pack(anchor="w")
        self.scroll.pack(fill="both", expand=True)
        self.mode_btn.configure(text="▦ Table view")
        target = ref or self.current
        if target is not None and self.p.get(target) is not None:
            self.refresh_tree(select=target)
            self.show(target)

    def show(self, ref: EntryRef, focus_field: str | None = None):
        self.current = ref
        sec = self.p.section(ref)
        if self.mode == "table":
            if ref.section in self.table_sections:
                for b in self.entry_buttons:
                    b.state(["disabled"] if sec.locked else ["!disabled"])
                self._update_used(ref)
                self.set_mode("table", ref)
                return
            self.set_mode("form")
        for b in self.entry_buttons:
            b.state(["disabled"] if sec.locked else ["!disabled"])
        self._update_used(ref)
        data = self.p.get(ref)
        for si, (frame, _f) in self.forms.items():
            frame.pack_forget()
        for attr in ("other_frame", "notes_frame"):
            if getattr(self, attr, None) is not None:
                getattr(self, attr).destroy()
                setattr(self, attr, None)
        if not isinstance(data, dict):
            self.title_lbl.configure(text=f"{ref.label()} (missing)")
            return
        frame, form = self._form_for(ref.section)
        form.load(data)
        frame.pack(fill="x")
        self._show_preview(ref, frame)
        title = ref.key if ref.key is not None else sec.label
        self.title_lbl.configure(text=str(title))
        sub = " / ".join(map(str, ref.groups))
        if sec.name_field and data.get(sec.name_field) and data.get(sec.name_field) != ref.key:
            sub = (sub + "   " if sub else "") + str(data.get(sec.name_field))
        if sec.summary:
            try:
                sub = (sub + "   " if sub else "") + sec.summary.format(**{k: v for k, v in data.items()})
            except (KeyError, IndexError, ValueError):
                pass
        self.sub_lbl.configure(text=sub or (self.schema.description or self.schema.file))
        all_others = [k for k in self.p.other_fields(ref)]
        notes = [str(data[k]) for k in all_others if k.startswith("_") and isinstance(data[k], str)]
        others = [k for k in all_others if not k.startswith("_")]
        if notes:
            self.notes_frame = ttk.Frame(self.scroll.inner, style="Form.TFrame")
            self.notes_frame.pack(fill="x", pady=(0, 8), before=frame)
            box = ttk.Frame(self.notes_frame, style="Guide.TFrame", padding=(10, 6))
            box.pack(fill="x")
            ttk.Label(box, text="NOTES IN THE FILE", style="GuideHead.TLabel").pack(anchor="w")
            for n in notes:
                ttk.Label(box, text=n, style="Guide.TLabel", wraplength=900, justify="left").pack(anchor="w")
        if others:
            self.other_frame = ttk.Frame(self.scroll.inner, style="Form.TFrame")
            self.other_frame.pack(fill="x", pady=(16, 0))
            ttk.Label(self.other_frame, text="Other fields (not in the schema, kept as-is)", style="Section.TLabel").pack(anchor="w")
            for k in others:
                row = ttk.Frame(self.other_frame, style="Form.TFrame")
                row.pack(fill="x", pady=3)
                ttk.Label(row, text=k, style="Field.TLabel", width=22).pack(side="left", anchor="n")
                from .schema import Field
                ed = JsonEditor(row, Field({"name": k, "type": "json"}), self.p.choices,
                                lambda name=k, e=None: None, height=2)
                ed.on_change = lambda name=k, editor=ed: self._other_changed(name, editor)
                ed.set_value(data[k])
                ed.pack(side="left", fill="x", expand=True)
        self.scroll.to_top()
        if focus_field and focus_field in form.rows:
            w = form.rows[focus_field]["editor"]
            self.after(50, lambda: self._reveal(w))

    def _reveal(self, widget):
        try:
            y = widget.winfo_rooty() - self.scroll.inner.winfo_rooty()
            h = max(1, self.scroll.inner.winfo_height())
            self.scroll.canvas.yview_moveto(max(0.0, (y - 40) / h))
            widget.focus_set()
        except tk.TclError:
            pass

    def _field_changed(self, name, ok, value, present):
        if self.current is None:
            return
        if not ok:
            self.app.status(f"{name}: invalid value - not applied yet")
            return
        self.app.record(f"edit {self.current.key or self.tab} › {name}", [self.tab], group=(self.tab, self.current, name))
        self.p.set_field(self.current, name, value, remove=not present)
        self.app.mark_changed(self.tab)
        self._refresh_preview_soon()
        if name == self.p.section(self.current).name_field:
            self._relabel()

    def _other_changed(self, name, editor):
        ok, v = editor.value()
        if ok and self.current is not None:
            self.app.record(f"edit {self.current.key or self.tab} › {name}", [self.tab], group=(self.tab, self.current, name))
            self.p.set_field(self.current, name, v)
            self.app.mark_changed(self.tab)

    def _relabel(self):
        for iid, r in self.iid_to_ref.items():
            if r == self.current:
                self.tree.item(iid, text=self.p.display_name(r))

    # ------------------------------------------------------------- actions

    def _collection_index(self) -> int | None:
        if self.current is not None and self.p.section(self.current).kind == "collection":
            return self.current.section
        cols = [i for i, s in enumerate(self.schema.sections) if s.kind == "collection"]
        return cols[0] if len(cols) == 1 else (cols[0] if cols else None)

    def new(self):
        if self._refuse_locked():
            return
        si = self._collection_index()
        if si is None:
            return
        d = NewEntryDialog(self.app, self.tab, si)
        self.wait_window(d)
        self._after_add(d.result)

    def duplicate(self):
        if self._refuse_locked():
            return
        if self.current is None or self.current.key is None:
            return
        d = NewEntryDialog(self.app, self.tab, self.current.section, copy_from=self.current)
        self.wait_window(d)
        self._after_add(d.result)

    def _after_add(self, ref):
        if ref is None:
            return
        self.search.set("")
        self.current = ref
        self.refresh_tree(select=ref)
        self.show(ref)
        self.app.mark_changed(self.tab)
        self.app.status(f"Created {ref.label()} - not saved yet")

    def rename(self):
        if self._refuse_locked():
            return
        ref = self.current
        if ref is None or ref.key is None:
            return
        sec = self.p.section(ref)
        new = _ask_string(self.app, "Rename", f"New {sec.key_label.lower()} for '{ref.key}':", ref.key)
        if not new or new == ref.key:
            return
        problem = self.p.key_problem(sec, new)
        if problem:
            messagebox.showerror("Rename", problem, parent=self.app)
            return
        found = usages.find(self.p, ref)
        update = False
        if found:
            files = sorted({u.tab for u in found})
            ans = messagebox.askyesnocancel(
                "Rename", f"'{ref.key}' is used in {len(found)} place{'s' if len(found) != 1 else ''} ({', '.join(files)}).\n\n"
                f"Update those to '{new}' too?\n\nYes = rename everywhere   No = rename only this entry", parent=self.app)
            if ans is None:
                return
            update = bool(ans)
        tabs = [self.tab] + ([u.tab for u in found] if update else [])
        self.app.record(f"rename {ref.key} → {new}", tabs)
        try:
            ref2 = self.p.rename_entry(ref, new)
        except KeyError as e:
            self.app.history.undo_stack.pop()
            messagebox.showerror("Rename", str(e), parent=self.app)
            return
        if update:
            usages.rename_everywhere(self.p, found, new)
        self.current = ref2
        self.app.refresh_views(tabs)
        self.refresh_tree(select=ref2)
        self.show(ref2)
        self.app.mark_changed(self.tab)
        if update:
            self.app.status(f"Renamed to {new}, and updated {len(found)} reference{'s' if len(found) != 1 else ''} - not saved yet (Ctrl+Z undoes).")
        elif found:
            self.app.status(f"Renamed to {new}. {len(found)} reference{'s' if len(found) != 1 else ''} still point at '{ref.key}' - Validate lists them.")
        else:
            self.app.status(f"Renamed to {new} - not saved yet.")

    def delete(self):
        if self._refuse_locked():
            return
        ref = self.current
        if ref is None or ref.key is None:
            return
        found = usages.find(self.p, ref)
        warn = ""
        if found:
            lines = [f"  • {u.tab}: {u.label()} › {u.where}" for u in found[:8]]
            more = f"\n  ... and {len(found) - 8} more" if len(found) > 8 else ""
            warn = f"\n\nIt's still used in {len(found)} place{'s' if len(found) != 1 else ''}:\n" + "\n".join(lines) + more + "\n\nThose references will point at nothing (Validate lists them)."
        if not messagebox.askyesno("Delete", f"Delete '{ref.label()}'?{warn}\n\nCtrl+Z undoes.", parent=self.app):
            return
        self.app.record(f"delete {ref.key}", [self.tab])
        self.p.delete_entry(ref)
        self.current = None
        self.refresh_tree()
        self._selected()
        self.app.mark_changed(self.tab)
        self.app.status(f"Deleted {ref.label()} - not saved yet")


def _ask_string(parent, title, prompt, initial=""):
    from tkinter import simpledialog
    return simpledialog.askstring(title, prompt, initialvalue=initial, parent=parent)


class WhereUsedPanel(ttk.Frame):
    """Dock page listing every reference to an entry (double-click to open it)."""

    def __init__(self, master, app):
        super().__init__(master, padding=4)
        self.app = app
        self.summary = ttk.Label(self, text="Select an entry and click 'Used in ...' at the top of its form.", style="Bar.TLabel")
        self.summary.pack(fill="x")
        tf = ttk.Frame(self)
        tf.pack(fill="both", expand=True, pady=(4, 0))
        cols = ("file", "entry", "field")
        self.tree = ttk.Treeview(tf, columns=cols, show="headings", height=7)
        for c, w, text in [("file", 140, "File"), ("entry", 320, "Entry"), ("field", 420, "Field")]:
            self.tree.heading(c, text=text)
            self.tree.column(c, width=w, stretch=(c == "field"))
        sb = ttk.Scrollbar(tf, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=sb.set)
        self.tree.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        self.tree.bind("<Double-1>", self._open)
        self.tree.bind("<Return>", self._open)
        self._rows: dict = {}

    def show_for(self, ref):
        found = usages.find(self.app.project, ref)
        self.tree.delete(*self.tree.get_children())
        self._rows.clear()
        for u in found:
            iid = self.tree.insert("", "end", values=(u.tab, u.label(), u.where))
            self._rows[iid] = u
        files = sorted({u.tab for u in found})
        self.summary.configure(text=(f"'{ref.key}' is used in {len(found)} place{'s' if len(found) != 1 else ''}"
                                     f" ({', '.join(files)}). Double-click a row to open it.") if found
                               else f"'{ref.key}' isn't used anywhere in the data (code may still use it).")
        self.app.show_dock(self)

    def _open(self, _e=None):
        sel = self.tree.selection()
        if sel and sel[0] in self._rows:
            u = self._rows[sel[0]]
            self.app.go_to(u.tab, u.ref, u.where.split("[")[0].split(".")[0] if not u.where.startswith("(") else None)


class ReviewDialog(tk.Toplevel):
    """Every value about to change on disk, per file; Save or Cancel."""

    def __init__(self, app, tabs):
        super().__init__(app)
        self.app, self.ok = app, False
        self.title("Review changes before saving")
        self.configure(bg=COLORS["panel"])
        self.transient(app)
        self.geometry("980x560")
        body = ttk.Frame(self, style="Form.TFrame", padding=14)
        body.pack(fill="both", expand=True)
        rows = []
        p = app.project
        for t in tabs:
            old = json.loads(p._original.get(t, "null"))
            for c in diff.changes(old, p.data.get(t)):
                rows.append((t,) + diff.describe(c) + (c[1],))
        files = sorted({r[0] for r in rows})
        ttk.Label(body, text=f"{len(rows)} change{'s' if len(rows) != 1 else ''} in {len(files)} file{'s' if len(files) != 1 else ''}",
                  style="Title.TLabel").pack(anchor="w")
        ttk.Label(body, text="Only these values are written; everything else in the files stays exactly as it is.",
                  style="Sub.TLabel").pack(anchor="w", pady=(0, 8))
        tf = ttk.Frame(body, style="Form.TFrame")
        tf.pack(fill="both", expand=True)
        tree = ttk.Treeview(tf, columns=("where", "what"), show="tree headings")
        tree.heading("#0", text="File")
        tree.heading("where", text="Where")
        tree.heading("what", text="Change")
        tree.column("#0", width=150, stretch=False)
        tree.column("where", width=380)
        tree.column("what", width=400)
        tree.tag_configure("added", foreground="#81b29a")
        tree.tag_configure("removed", foreground="#e07a5f")
        sb = ttk.Scrollbar(tf, orient="vertical", command=tree.yview)
        tree.configure(yscrollcommand=sb.set)
        tree.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        parents = {}
        for t, where, what, kind in rows:
            if t not in parents:
                n = sum(1 for r in rows if r[0] == t)
                parents[t] = tree.insert("", "end", text=f"{t}  ({n})", open=True)
            tree.insert(parents[t], "end", text="", values=(where, what), tags=(kind,))
        if not rows:
            tree.insert("", "end", text="(only formatting)", values=("", "no value changes"))
        bar = ttk.Frame(body, style="Form.TFrame")
        bar.pack(fill="x", pady=(10, 0))
        self.always = tk.BooleanVar(value=app.cfg.get("review_before_save", True))
        ttk.Checkbutton(bar, text="Review changes before every save", variable=self.always).pack(side="left")
        ttk.Button(bar, text="Cancel", command=self._close).pack(side="right")
        ttk.Button(bar, text="Save", style="Accent.TButton", command=self._save).pack(side="right", padx=6)
        self.bind("<Escape>", lambda e: self._close())
        self.bind("<Return>", lambda e: self._save())
        self.grab_set()

    def _remember(self):
        if bool(self.always.get()) != self.app.cfg.get("review_before_save", True):
            self.app.cfg["review_before_save"] = bool(self.always.get())
            self.app.cfg.save()

    def _save(self):
        self._remember()
        self.ok = True
        self.destroy()

    def _close(self):
        self._remember()
        self.destroy()


class HomeView(ttk.Frame):
    """The start page: how to use the tool, and every section by category."""

    def __init__(self, app):
        super().__init__(app.content, style="Panel.TFrame")
        self.app = app
        sf = ScrollFrame(self)
        sf.pack(fill="both", expand=True)
        body = sf.inner
        body.configure(padding=(28, 20))
        ttk.Label(body, text="Uldtale Content Manager", style="Big.TLabel").pack(anchor="w")
        ttk.Label(body, text="Edit the game's data files without touching JSON. Every section on the left is one "
                  "data file; pick one here or in the sidebar.", style="Sub.TLabel").pack(anchor="w", pady=(2, 14))
        steps = ttk.Frame(body, style="Panel.TFrame")
        steps.pack(fill="x")
        for i, (n, head, text) in enumerate(catalog.HOW_TO):
            card = ttk.Frame(steps, style="Card.TFrame", padding=(12, 10))
            card.grid(row=0, column=i, sticky="nsew", padx=(0 if i == 0 else 8, 0))
            steps.columnconfigure(i, weight=1, uniform="step")
            ttk.Label(card, text=n, style="Step.TLabel").grid(row=0, column=0, rowspan=2, sticky="n", padx=(0, 10))
            ttk.Label(card, text=head, style="CardTitle.TLabel").grid(row=0, column=1, sticky="w")
            ttk.Label(card, text=text, style="Card.TLabel", wraplength=200, justify="left").grid(row=1, column=1, sticky="w")
        self.cards = []
        for title, blurb, schemas in catalog.grouped(app.project.schemas):
            ttk.Label(body, text=title, style="Cat.TLabel").pack(anchor="w", pady=(22, 0))
            if blurb:
                ttk.Label(body, text=blurb, style="Sub.TLabel").pack(anchor="w", pady=(0, 6))
            grid = ttk.Frame(body, style="Panel.TFrame")
            grid.pack(fill="x")
            cols = 3
            for i, sch in enumerate(schemas):
                card = ttk.Frame(grid, style="Card.TFrame", padding=(12, 8))
                card.grid(row=i // cols, column=i % cols, sticky="nsew", padx=(0, 8), pady=(0, 8))
                t = ttk.Label(card, text=sch.tab, style="CardTitle.TLabel", cursor="hand2")
                t.pack(anchor="w")
                what = catalog.guide_of(sch)[0]
                d = ttk.Label(card, text=what, style="Card.TLabel", wraplength=300, justify="left", cursor="hand2")
                d.pack(anchor="w", pady=(2, 0))
                for w in (card, t, d):
                    w.bind("<Button-1>", lambda e, tab=sch.tab: app.open_tab(tab))
                self.cards.append(d)
            for c in range(cols):
                grid.columnconfigure(c, weight=1, uniform="card")
        self.bind("<Configure>", self._rewrap)

    def _rewrap(self, e):
        w = max(220, (e.width - 56) // 3 - 40)
        for d in self.cards:
            d.configure(wraplength=w)


class App(tk.Tk):
    def __init__(self, config: Config | None = None):
        super().__init__()
        self.cfg = config or Config()
        apply_theme(self, self.cfg.get("dark_mode", True))
        self.title(APP_TITLE)
        self.geometry("1280x820")
        self.minsize(900, 600)
        self.project = Project(self.cfg.root)
        self.history = History(self.project)
        self.views: dict = {}
        self._build()
        self.protocol("WM_DELETE_WINDOW", self.on_close)
        self.bind_all("<Control-s>", lambda e: self.save_all())
        self.bind_all("<Control-z>", lambda e: self._key_undo(e, self.undo))
        self.bind_all("<Control-y>", lambda e: self._key_undo(e, self.redo))
        self.bind_all("<Control-Z>", lambda e: self._key_undo(e, self.redo))
        self.bind_all("<Control-f>", lambda e: self._focus_search())
        if self.project.load_errors:
            messagebox.showwarning(APP_TITLE, "Some files could not be read:\n\n" + "\n".join(
                f"{t}: {e}" for t, e in self.project.load_errors.items()), parent=self)

    # ------------------------------------------------------------- layout

    def _build(self):
        self.toolbar = ttk.Frame(self, padding=(8, 6))
        self.toolbar.pack(fill="x")
        self.save_btn = ttk.Button(self.toolbar, text="Save all", style="Accent.TButton", command=self.save_all)
        self.save_btn.pack(side="left")
        ttk.Button(self.toolbar, text="Reload", command=self.reload).pack(side="left", padx=4)
        self.undo_btn = ttk.Button(self.toolbar, text="Undo", command=self.undo, width=6)
        self.undo_btn.pack(side="left", padx=(8, 0))
        self.redo_btn = ttk.Button(self.toolbar, text="Redo", command=self.redo, width=6)
        self.redo_btn.pack(side="left", padx=(4, 0))
        self.tools = ttk.Frame(self.toolbar)       # Validate / tests go here
        self.tools.pack(side="left", padx=12)
        self.dark_var = tk.BooleanVar(value=self.cfg.get("dark_mode", True))
        ttk.Checkbutton(self.toolbar, text="Dark", variable=self.dark_var, style="Bar.TCheckbutton",
                        command=self._toggle_dark).pack(side="right")
        ttk.Button(self.toolbar, text="Change...", command=self.change_root).pack(side="right", padx=6)
        shown = self.project.root if len(self.project.root) <= 48 else "..." + self.project.root[-45:]
        self.root_lbl = ttk.Label(self.toolbar, text=shown, style="Bar.TLabel")
        self.root_lbl.pack(side="right")

        self.vpane = ttk.PanedWindow(self, orient="vertical")
        self.vpane.pack(fill="both", expand=True)
        main = ttk.Frame(self.vpane)
        self.vpane.add(main, weight=5)
        side = self._build_sidebar(main)
        side.configure(width=230)
        side.pack_propagate(False)
        side.pack(side="left", fill="y")
        self.content = ttk.Frame(main, style="Panel.TFrame")
        self.content.pack(side="left", fill="both", expand=True)
        self._shown = None
        self.home = HomeView(self)
        self.open_tab(None)
        self.after(10, self._undo_buttons)
        self.dock = ttk.Notebook(self.vpane)       # Problems / Godot output / sim history
        self._dock_shown = False
        self.problems = ProblemsPanel(self.dock, self)
        self.dock.add(self.problems, text="Problems")
        self.where_used = WhereUsedPanel(self.dock, self)
        self.dock.add(self.where_used, text="Where used")
        ttk.Button(self.tools, text="Validate", command=self.run_validate).pack(side="left")
        self.tests = TestRunner(self)

        self.status_var = tk.StringVar(value="Ready. Ctrl+S saves all changed files; Ctrl+F searches the current tab.")
        ttk.Label(self, textvariable=self.status_var, style="Bar.TLabel", padding=(8, 3)).pack(fill="x", side="bottom")

    def _build_sidebar(self, master):
        side = ttk.Frame(master, style="Side.TFrame", padding=(6, 6, 0, 6))
        frow = ttk.Frame(side, style="Side.TFrame")
        frow.pack(fill="x", pady=(0, 6))
        ttk.Label(frow, text="Filter", style="Bar.TLabel").pack(side="left", padx=(2, 6))
        self.nav_filter = tk.StringVar()
        self.nav_filter.trace_add("write", lambda *_: self._fill_nav())
        ttk.Entry(frow, textvariable=self.nav_filter).pack(side="left", fill="x", expand=True)
        tf = ttk.Frame(side, style="Side.TFrame")
        tf.pack(fill="both", expand=True)
        self.nav = ttk.Treeview(tf, show="tree", selectmode="browse", style="Nav.Treeview")
        sb = ttk.Scrollbar(tf, orient="vertical", command=self.nav.yview)
        self.nav.configure(yscrollcommand=sb.set)
        self.nav.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        self.nav.tag_configure("cat", foreground=COLORS["accent"], font=("TkDefaultFont", 10, "bold"))
        self.nav.tag_configure("home", foreground=COLORS["accent"], font=("TkDefaultFont", 10, "bold"))
        self.nav.tag_configure("dirty", foreground="#e07a5f")
        self.nav.bind("<<TreeviewSelect>>", self._nav_selected)
        self._nav_iids: dict = {}
        self._fill_nav()
        return side

    def _fill_nav(self):
        q = self.nav_filter.get().strip().lower()
        dirty = set(self.project.dirty_tabs())
        self.nav.delete(*self.nav.get_children())
        self._nav_iids = {}
        if not q:
            self._nav_iids[None] = self.nav.insert("", "end", text="  Start here", tags=("home",))
        for title, _blurb, schemas in catalog.grouped(self.project.schemas):
            hits = [s for s in schemas if not q or q in s.tab.lower() or q in title.lower()
                    or q in catalog.guide_of(s)[0].lower()]
            if not hits:
                continue
            cat = self.nav.insert("", "end", text=title.upper(), open=True, tags=("cat",))
            for s in hits:
                star = " *" if s.tab in dirty else ""
                self._nav_iids[s.tab] = self.nav.insert(cat, "end", text="   " + s.tab + star,
                                                        tags=("dirty",) if star else ())
        cur = getattr(self, "_shown", None)
        if cur in self._nav_iids:
            self._nav_quiet = True
            self.nav.selection_set(self._nav_iids[cur])
            self.nav.see(self._nav_iids[cur])
            self._nav_quiet = False

    def _nav_selected(self, _e=None):
        if getattr(self, "_nav_quiet", False):
            return
        sel = self.nav.selection()
        if not sel:
            return
        for tab, iid in self._nav_iids.items():
            if iid == sel[0]:
                self.open_tab(tab)
                return
        # a category row: open its first section
        kids = self.nav.get_children(sel[0])
        if kids:
            self.nav.selection_set(kids[0])

    def view(self, tab: str) -> "TabView":
        """The section's view, built the first time it is opened."""
        if tab not in self.views:
            self.views[tab] = TabView(self, tab)
        return self.views[tab]

    def open_tab(self, tab: str | None):
        """Show a section (None = the start page)."""
        frame = self.home if tab is None else self.view(tab)
        for child in self.content.winfo_children():
            if child is not frame:
                child.pack_forget()
        frame.pack(fill="both", expand=True)
        self._shown = tab
        if tab in self._nav_iids and self.nav.selection() != (self._nav_iids[tab],):
            self._nav_quiet = True
            self.nav.selection_set(self._nav_iids[tab])
            self.nav.see(self._nav_iids[tab])
            self._nav_quiet = False

    def toggle_previews(self):
        self.cfg["show_previews"] = not self.cfg.get("show_previews", True)
        self.cfg.save()
        for v in self.views.values():
            if v.current is not None and v.current.section in v.forms:
                v._show_preview(v.current, v.forms[v.current.section][0])

    def toggle_guides(self):
        on = not self.cfg.get("show_guides", True)
        self.cfg["show_guides"] = on
        self.cfg.save()
        for v in self.views.values():
            v.show_guide(on)

    def _focus_search(self):
        v = self.current_view()
        if v is None:
            return
        if v.mode == "table":
            t = next((t for t in v.tables.values() if t.winfo_ismapped()), None)
            if t is not None:
                t.search_entry.focus_set()
                return
        v.search_entry.focus_set()

    # ------------------------------------------------------------ undo / redo

    def record(self, label: str, tabs, group=None):
        """Call before changing `tabs` so the change can be undone."""
        self.history.record(label, tabs, group)
        self._undo_buttons()

    def _undo_buttons(self):
        u, r = self.history.next_undo(), self.history.next_redo()
        self.undo_btn.state(["!disabled"] if u else ["disabled"])
        self.redo_btn.state(["!disabled"] if r else ["disabled"])

    def _key_undo(self, event, action):
        # text boxes keep their own Ctrl+Z (undo typing inside the box)
        if isinstance(event.widget, tk.Text):
            return None
        action()
        return "break"

    def undo(self):
        done = self.history.undo()
        if done:
            self.refresh_views(done[1])
            self.status(f"Undid: {done[0]}   (Ctrl+Y redoes)")
        else:
            self.status("Nothing to undo.")
        self._undo_buttons()

    def redo(self):
        done = self.history.redo()
        if done:
            self.refresh_views(done[1])
            self.status(f"Redid: {done[0]}")
        else:
            self.status("Nothing to redo.")
        self._undo_buttons()

    def refresh_views(self, tabs):
        """Re-read entry lists and forms of these tabs after their data was replaced."""
        for t in tabs:
            v = self.views.get(t)
            if v is None:
                continue
            cur = v.current
            if cur is not None and self.project.get(cur) is None:
                v.current = None
            v.refresh_tree()
            if v.current is not None:
                v.show(v.current)
            else:
                v._selected()
        self.mark_changed()

    def show_dock(self, page=None):
        if not self._dock_shown:
            self.vpane.add(self.dock, weight=2)
            self._dock_shown = True
        if page is not None:
            self.dock.select(page)

    def current_view(self) -> TabView | None:
        return self.views.get(self._shown) if self._shown else None

    def go_to(self, tab: str, ref: EntryRef | None, field: str | None = None):
        if tab not in self.project.by_tab:
            return
        self.open_tab(tab)
        view = self.view(tab)
        if ref is not None and view.p.get(ref) is not None:
            view.search.set("")
            view.current = ref
            view.refresh_tree(select=ref)
            view.show(ref, focus_field=field)

    # ------------------------------------------------------------ status

    def status(self, text: str):
        self.status_var.set(text)

    def mark_changed(self, tab: str | None = None):
        dirty = self.project.dirty_tabs()
        self._fill_nav()
        self.save_btn.configure(text=f"Save all ({len(dirty)})" if dirty else "Save all")
        self.title(APP_TITLE + (" *" if dirty else ""))

    # ------------------------------------------------------------ actions

    def run_validate(self, quiet: bool = False):
        """Python-side checks over every file (instant). Godot-side checks run
        from the Tests buttons and are merged into the same list."""
        report = validate(self.project)
        godot = [i for i in self.problems.issues if i.source == "godot"]
        self.problems.set_issues(report.issues, "Checked all files: " + report.summary())
        if godot:
            self.problems.add_issues(godot)
        if not quiet or report.count("error"):
            self.show_dock(self.problems)
        return report

    def save_all(self, confirm: bool = True) -> list:
        dirty = self.project.dirty_tabs()
        if confirm and dirty and self.cfg.get("review_before_save", True):
            d = ReviewDialog(self, dirty)
            self.wait_window(d)
            if not d.ok:
                self.status("Not saved.")
                return []
        try:
            saved = self.project.save_all()
        except OSError as e:
            messagebox.showerror("Save", str(e), parent=self)
            return []
        self.mark_changed()
        msg = ("Saved: " + ", ".join(saved)) if saved else "Nothing to save."
        if saved:
            report = self.run_validate(quiet=True)
            msg += "   |   " + report.summary() + ("" if not report.count("error") else " - see Problems")
        self.status(msg)
        return saved

    def reload(self):
        if self.project.dirty_tabs() and not messagebox.askyesno(
                "Reload", "Discard unsaved changes and reload all files from disk?", parent=self):
            return
        self.project.load()
        self.history.clear()
        self._undo_buttons()
        for v in self.views.values():
            v.current = None
            v.refresh_tree()
            v._selected()
        self.mark_changed()
        self.status("Reloaded from disk.")

    def change_root(self):
        d = filedialog.askdirectory(title="Select the Uldtale-BattleSim folder (contains project.godot)", parent=self)
        if not d:
            return
        if not is_project_root(d):
            messagebox.showerror("Project folder", "That folder has no project.godot and data/ folder.", parent=self)
            return
        self.cfg["root_directory"] = d
        self.cfg.save()
        messagebox.showinfo("Project folder", "Restart the content manager to load the new folder.", parent=self)

    def _toggle_dark(self):
        self.cfg["dark_mode"] = bool(self.dark_var.get())
        self.cfg.save()
        apply_theme(self, self.cfg["dark_mode"])
        self.status("Theme changed - restart to recolour every text box.")

    def on_close(self):
        if getattr(self, "tests", None) and self.tests.job is not None:
            if not messagebox.askyesno(APP_TITLE, "Godot is still running. Stop it and close?", parent=self):
                return
            self.tests.stop()
        dirty = self.project.dirty_tabs()
        if dirty:
            ans = messagebox.askyesnocancel(APP_TITLE, "Save changes to " + ", ".join(dirty) + " before closing?", parent=self)
            if ans is None:
                return
            if ans:
                self.save_all(confirm=False)
        self.destroy()


def main():
    app = App()
    app.mainloop()
