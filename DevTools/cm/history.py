"""Undo / redo for the content manager.

Before every change the app calls record(label, tabs): a snapshot of those
tabs' data goes on the undo stack. Typing into one field is a burst of
changes; consecutive records with the same `group` within a few seconds
share one snapshot, so one undo takes the whole burst back.
"""
from __future__ import annotations

import json
import time

MAX_STEPS = 200
BURST_SECONDS = 2.0


class History:
    def __init__(self, project):
        self.p = project
        self.undo_stack: list = []     # (label, {tab: json text})
        self.redo_stack: list = []
        self._last_group = None
        self._last_time = 0.0

    def _snap(self, tabs) -> dict:
        return {t: json.dumps(self.p.data.get(t), ensure_ascii=False) for t in tabs}

    def record(self, label: str, tabs, group=None) -> None:
        """Call BEFORE changing `tabs`."""
        tabs = list(dict.fromkeys(tabs))
        now = time.monotonic()
        if group is not None and group == self._last_group and now - self._last_time < BURST_SECONDS:
            self._last_time = now
            return
        self.undo_stack.append((label, self._snap(tabs)))
        del self.undo_stack[:-MAX_STEPS]
        self.redo_stack.clear()
        self._last_group = group
        self._last_time = now

    def _swap(self, src: list, dst: list):
        if not src:
            return None
        label, snap = src.pop()
        dst.append((label, self._snap(snap.keys())))
        for t, text in snap.items():
            self.p.data[t] = json.loads(text)
        self._last_group = None
        return label, list(snap.keys())

    def undo(self):
        """Returns (label, tabs) of what was undone, or None."""
        return self._swap(self.undo_stack, self.redo_stack)

    def redo(self):
        return self._swap(self.redo_stack, self.undo_stack)

    def clear(self) -> None:
        self.undo_stack.clear()
        self.redo_stack.clear()
        self._last_group = None

    def next_undo(self) -> str:
        return self.undo_stack[-1][0] if self.undo_stack else ""

    def next_redo(self) -> str:
        return self.redo_stack[-1][0] if self.redo_stack else ""
