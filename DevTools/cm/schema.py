"""Schemas: one JSON file per data file in DevTools/schemas/.

A schema has one or more sections:

  collection  a dict of entries at `path`, optionally grouped by `levels`
              (e.g. armors.json is type -> slot -> id, so levels = [type, slot])
  settings    a single dict at `path` edited as one form (e.g. blacksmith.json)

Each section lists its `fields`. Field types:

  str, text, int, float, bool
  enum         one value from `options` / `source`
  enum_list    list of values
  enum_multi   one value or a list; keeps whichever shape the data already has
  ref, ref_list   like enum / enum_list but the values are ids from other files
  map          dict: `key` spec -> `value` spec (e.g. ingredients: material -> count)
  table        list of dicts with `columns`, one row each (short rows)
  list         ordered list of single values: `item` is the value spec
               (e.g. {"type": "float"}); `columns` > 1 lays long lists out in a grid;
               `labels` makes a fixed-size list (["min", "max"]); `allow_single`
               also accepts one bare value and saves one item back as a bare value
  object       nested dict with its own `fields`
  object_list  list of dicts, each edited as a small form with `fields`. With
               `variant_key` + `variants` ({value: [fields]}) the fields depend on
               that key (e.g. an effect's "type"). `use` loads a shared spec from
               schemas/shared/<name>.json (e.g. "use": "effects").
  tile_grid    list of equal-length strings: a floor painted on a grid, with
               walls on the lines between tiles (edge format) or as tiles (old
               format); handmade floors, legends in cm/floorgrid.py
  json         anything else, edited as raw JSON

Common field options: label, help, default, optional (key may be absent),
min, max, options, source ("gd:<Enum>" or a data source, see project.SOURCES),
case ("lower"/"upper"), exclude, allow_custom.
"""
from __future__ import annotations

import json
import os

SCHEMA_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "schemas")

FIELD_TYPES = {"str", "text", "int", "float", "bool", "enum", "enum_list", "enum_multi",
               "ref", "ref_list", "map", "table", "object", "json", "list", "object_list", "tile_grid"}

SHARED_DIR = os.path.join(SCHEMA_DIR, "shared")
_shared_cache: dict = {}


def _shared(name: str) -> dict:
    if name not in _shared_cache:
        path = os.path.join(SHARED_DIR, name + ".json")
        try:
            with open(path, "r", encoding="utf-8") as f:
                _shared_cache[name] = json.load(f)
        except (OSError, ValueError) as e:
            raise SchemaError(f"shared spec '{name}': {e}") from e
    return _shared_cache[name]


class SchemaError(Exception):
    pass


class Field:
    def __init__(self, spec: dict, where: str = ""):
        if "name" not in spec and where != "sub":
            raise SchemaError(f"{where}: field without a name: {spec}")
        if "use" in spec:
            spec = {**_shared(spec["use"]), **{k: v for k, v in spec.items() if k != "use"}}
        self.spec = spec
        self.name: str = spec.get("name", "")
        self.type: str = spec.get("type", "str")
        if self.type not in FIELD_TYPES:
            raise SchemaError(f"{where}: field '{self.name}' has unknown type '{self.type}'")
        self.label: str = spec.get("label", self.name.replace("_", " ").capitalize())
        self.help: str = spec.get("help", "")
        self.optional: bool = bool(spec.get("optional", False))
        self.min = spec.get("min")
        self.max = spec.get("max")
        self.options: list = list(spec.get("options", []))
        self.source: str = spec.get("source", "")
        self.case: str = spec.get("case", "")
        self.exclude: list = list(spec.get("exclude", []))
        self.allow_custom: bool = bool(spec.get("allow_custom", False))
        self.required: bool = bool(spec.get("required", not self.optional))
        self.key = Field(spec["key"], "sub") if "key" in spec else None
        self.value = Field(spec["value"], "sub") if "value" in spec else None
        cols = spec.get("columns", [])
        self.columns = [Field(c, f"{where}.{self.name}") for c in cols] if isinstance(cols, list) else []
        self.fields = [Field(c, f"{where}.{self.name}") for c in spec.get("fields", [])]
        self.item = Field(spec["item"], "sub") if "item" in spec else None
        self.grid_columns: int = int(spec.get("columns", 1)) if isinstance(spec.get("columns", 1), int) else 1
        self.variant_key: str = spec.get("variant_key", "")
        self.variants = {k: [Field(c, f"{where}.{self.name}.{k}") for c in v]
                         for k, v in spec.get("variants", {}).items()}
        if self.type == "list" and self.item is None:
            raise SchemaError(f"{where}: list field '{self.name}' needs 'item'")
        if self.type == "table" and isinstance(spec.get("columns"), int):
            raise SchemaError(f"{where}: table field '{self.name}' needs a list of columns")
        if self.type == "map" and (self.key is None or self.value is None):
            raise SchemaError(f"{where}: map field '{self.name}' needs 'key' and 'value'")

    @property
    def has_choices(self) -> bool:
        return self.type in ("enum", "enum_list", "enum_multi", "ref", "ref_list")

    def fields_for(self, item: dict) -> list:
        """object_list: the fields for one item (common fields + its variant's)."""
        if not self.variant_key:
            return list(self.fields)
        return list(self.fields) + list(self.variants.get(str(item.get(self.variant_key, "")), []))

    def default_value(self):
        if "default" in self.spec:
            return json.loads(json.dumps(self.spec["default"]))
        return {
            "str": "", "text": "", "int": 0, "float": 0.0, "bool": False, "enum": "",
            "enum_list": [], "enum_multi": "", "ref": "", "ref_list": [], "map": {},
            "table": [], "object": {}, "json": None, "list": [], "object_list": [], "tile_grid": [],
        }[self.type]


class Section:
    def __init__(self, spec: dict, tab: str, index: int):
        self.spec = spec
        self.tab = tab
        self.index = index
        self.kind: str = spec.get("kind", "collection")
        if self.kind not in ("collection", "settings"):
            raise SchemaError(f"{tab}: section kind must be collection or settings")
        self.label: str = spec.get("label", tab)
        self.path: list = list(spec.get("path", []))
        self.levels: list[dict] = list(spec.get("levels", []))
        self.key_label: str = spec.get("key_label", "Id")
        self.key_help: str = spec.get("key_help", "")
        self.key_style: str = spec.get("key_style", "snake")   # snake | title | upper | any
        self.key_source: str = spec.get("key_source", "")       # ids must be one of these (a data/gd: source)
        self.locked: str = spec.get("locked", "")               # reason entries can't be added/renamed/deleted (edit only)
        self.name_field: str = spec.get("name_field", "")      # shown next to the key in lists
        self.summary: str = spec.get("summary", "")            # format string for the summary line
        self.fields = [Field(f, f"{tab}/{self.label}") for f in spec.get("fields", [])]
        self.field_map = {f.name: f for f in self.fields}
        self.ignore: list = list(spec.get("ignore", []))       # keys that are not entries (e.g. _comment)


class Schema:
    def __init__(self, spec: dict, filename: str = ""):
        self.spec = spec
        self.filename = filename
        self.tab: str = spec["tab"]
        self.file: str = spec["file"]
        self.order: int = int(spec.get("order", 100))
        self.description: str = spec.get("description", "")
        self.sections = [Section(s, self.tab, i) for i, s in enumerate(spec.get("sections", []))]
        if not self.sections:
            raise SchemaError(f"{self.tab}: no sections")


def load_schemas(directory: str = SCHEMA_DIR) -> list[Schema]:
    out = []
    for name in sorted(os.listdir(directory)):
        if not name.endswith(".json"):
            continue
        with open(os.path.join(directory, name), "r", encoding="utf-8") as f:
            try:
                spec = json.load(f)
            except ValueError as e:
                raise SchemaError(f"{name}: invalid JSON: {e}") from e
        out.append(Schema(spec, name))
    out.sort(key=lambda s: (s.order, s.tab))
    return out
