"""Handmade floor rules (cm/floorgrid.py) and the tile_grid field."""
import json
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from cm import floorgrid  # noqa: E402
from cm.schema import Field  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


class FloorGridTest(unittest.TestCase):
    def test_blank_is_playable(self):
        e, w, s = floorgrid.check(floorgrid.blank(11, 9))
        self.assertEqual(e, [])
        self.assertEqual(w, [])
        self.assertEqual(s["size"], "11 x 9")

    def test_shipped_floors_are_clean(self):
        with open(os.path.join(ROOT, "data", "explore_floors.json"), encoding="utf-8") as f:
            floors = json.load(f)["floors"]
        self.assertTrue(floors)
        for fid, fd in floors.items():
            e, w, _s = floorgrid.check(fd["rows"])
            self.assertEqual((e, w), ([], []), fid)

    def test_rules(self):
        rows = floorgrid.blank(9, 7)
        bad_edge = [rows[0][:3] + "." + rows[0][4:]] + rows[1:]
        self.assertTrue(any("edge" in m for m in floorgrid.check(bad_edge)[0]))
        two_s = [rows[0], rows[1].replace(".", "S", 1)] + rows[2:]
        self.assertTrue(any("entrance" in m for m in floorgrid.check(two_s)[0]))
        ragged = rows[:2] + [rows[2][:-1]] + rows[3:]
        self.assertTrue(any("wide" in m for m in floorgrid.check(ragged)[0]))
        # walling the stairs off is an error
        boxed = ["#########", "###B#####", "#########", "#.......#", "#.......#", "#...S...#", "#########"]
        self.assertTrue(any("stairs" in m for m in floorgrid.check(boxed)[0]))
        # a ledge that traps you: one way into a dead end
        trap = ["#########", "#...B...#", "#.#####.#", "#.#..v..#", "#.###.###", "#...S...#", "#########"]
        e, w, _ = floorgrid.check(trap)
        self.assertTrue(any("no way back" in m for m in e) or any("ledge" in m for m in w))

    def test_resize_keeps_walls(self):
        rows = floorgrid.resize(floorgrid.blank(9, 7), 13, 9)
        self.assertEqual(len(rows), 9)
        self.assertTrue(all(len(r) == 13 for r in rows))
        self.assertEqual(rows[0], "#" * 13)
        self.assertTrue(all(r[0] == "#" and r[-1] == "#" for r in rows))

    def test_field_type(self):
        f = Field({"name": "rows", "type": "tile_grid"})
        self.assertEqual(f.default_value(), [])


if __name__ == "__main__":
    unittest.main()
