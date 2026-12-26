"""Bulk edit: one operation applied to one field of many entries (table view).

    ops_for(field)                                -> the operations that make sense for it
    apply_op(field, op, a, b, current, present, choices) -> (status, new_value, keep_present, note)

status: "change", "same" (nothing to do) or "skip" (the result would break the
field's rules - out of range, not a known value...; note says why).
"""
from __future__ import annotations

OPS = {
    "set": "Set to",
    "add": "Add",
    "scale": "Scale by %",
    "replace": "Find & replace",
    "clear": "Clear (remove the field)",
}


def ops_for(f) -> list:
    if f.type in ("int", "float"):
        ops = ["set", "add", "scale"]
    elif f.type in ("str", "text") and not (f.options or f.source):
        ops = ["set", "replace"]
    else:
        ops = ["set"]
    if f.optional:
        ops.append("clear")
    return ops


def _num(f, text):
    try:
        v = float(str(text).strip())
    except ValueError:
        return None
    return v


def _finish_number(f, v):
    """Round ints, keep whole floats tidy, check min/max."""
    if f.type == "int":
        v = int(round(v))
    else:
        v = round(v, 4)
        if float(v).is_integer() and abs(v) < 1e9:
            v = float(v)
    if f.min is not None and v < f.min:
        return None, f"below the minimum {f.min}"
    if f.max is not None and v > f.max:
        return None, f"above the maximum {f.max}"
    return v, ""


def apply_op(f, op: str, a, b, current, present: bool, choices=None):
    if op == "clear":
        return ("change", None, False, "") if present else ("same", None, False, "")
    if f.type in ("int", "float"):
        x = _num(f, a)
        if x is None:
            return "skip", current, present, f"'{a}' isn't a number"
        if op == "set":
            v = x
        else:
            if not present or not isinstance(current, (int, float)) or isinstance(current, bool):
                return "skip", current, present, "no value to change"
            v = current + x if op == "add" else current * (1 + x / 100.0)
        v, why = _finish_number(f, v)
        if v is None:
            return "skip", current, present, why
        if present and isinstance(current, (int, float)) and v == current and type(v) is type(current):
            return "same", current, present, ""
        if present and isinstance(current, int) and not isinstance(current, bool) and f.type == "float" and float(v).is_integer():
            v = int(v)          # keep whole numbers as written
            if v == current:
                return "same", current, present, ""
        return "change", v, True, ""
    if f.type == "bool":
        v = str(a).strip().lower() in ("1", "true", "yes", "on", "✓")
        return ("same", current, present, "") if present and current == v else ("change", v, True, "")
    if op == "replace":
        if not present or not isinstance(current, str):
            return "same", current, present, ""
        if not a:
            return "skip", current, present, "nothing to find"
        v = current.replace(str(a), str(b))
        return ("same", current, present, "") if v == current else ("change", v, True, "")
    # set text / dropdown
    v = str(a)
    if choices is not None and (f.options or f.source) and not f.allow_custom and f.type != "str" and v not in choices:
        return "skip", current, present, f"'{v}' isn't a known value"
    return ("same", current, present, "") if present and current == v else ("change", v, True, "")
