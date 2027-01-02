"""Readable list of what changed in a file since it was loaded (for the
review-before-saving dialog)."""
from __future__ import annotations

import json

MAX_LINES = 2000


def _short(v, n: int = 70) -> str:
    s = json.dumps(v, ensure_ascii=False)
    return s if len(s) <= n else s[: n - 3] + "..."


def _is_scalar(v) -> bool:
    return not isinstance(v, (dict, list))


def changes(old, new, path=()) -> list:
    """[(path tuple, kind, old, new)] with kind in changed / added / removed."""
    out: list = []

    def walk(a, b, p):
        if len(out) >= MAX_LINES:
            return
        if isinstance(a, dict) and isinstance(b, dict):
            for k in a:
                if str(k).startswith("_") and k not in b:
                    continue
                if k not in b:
                    out.append((p + (k,), "removed", a[k], None))
                else:
                    walk(a[k], b[k], p + (k,))
            for k in b:
                if k not in a:
                    out.append((p + (k,), "added", None, b[k]))
        elif isinstance(a, list) and isinstance(b, list) and len(a) == len(b) and not all(map(_is_scalar, a + b)):
            for i, (x, y) in enumerate(zip(a, b)):
                walk(x, y, p + (f"#{i + 1}",))
        elif a != b or type(a) is not type(b):
            out.append((p, "changed", a, b))

    walk(old, new, tuple(path))
    return out


def describe(change) -> tuple:
    """(where, what) strings for one change."""
    p, kind, a, b = change
    where = " › ".join(map(str, p)) or "(whole file)"
    if kind == "added":
        what = "added: " + _short(b)
    elif kind == "removed":
        what = "removed (was " + _short(a) + ")"
    else:
        what = _short(a, 40) + "  →  " + _short(b, 40)
    return where, what
