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

    def test_edge_blank_and_rules(self):
        rows = floorgrid.blank_edges(5, 4)
        self.assertTrue(floorgrid.is_edge(rows))
        self.assertEqual(floorgrid.size_of(rows), (5, 4))
        self.assertEqual(floorgrid.check(rows)[:2], ([], []))
        # a hole in the rim is an error
        bad = list(rows)
        bad[0] = bad[0][:3] + " " + bad[0][4:]
        self.assertTrue(any("rim" in m for m in floorgrid.check(bad)[0]))
        # wall the stairs in: an error
        boxed = list(rows)
        for d in range(4):
            floorgrid.set_line(boxed, 2, 0, d, "wall")
        self.assertTrue(any("stairs" in m for m in floorgrid.check(boxed)[0]))
        # a ledge you can't climb back over a dead end: no way back
        trap = floorgrid.blank_edges(3, 3)
        for y in range(3):
            for x in range(3):
                for d in (1, 2):
                    if x + floorgrid.DIRS[d][0] < 3 and y + floorgrid.DIRS[d][1] < 3:
                        floorgrid.set_line(trap, x, y, d, "wall")
        floorgrid.set_line(trap, 1, 2, 0, "open")     # S up to the middle
        floorgrid.set_line(trap, 1, 1, 0, "open")     # middle up to B
        floorgrid.set_line(trap, 1, 1, 1, "ledge+")   # drop east into a dead end
        e, _w, _s = floorgrid.check(trap)
        self.assertTrue(any("no way back" in m for m in e), e)

    def test_edge_lines(self):
        rows = floorgrid.blank_edges(4, 3)
        floorgrid.set_line(rows, 1, 1, 1, "D")
        self.assertEqual(floorgrid.line_at(rows, 2, 1, 3), "D", "both tiles share the line")
        floorgrid.set_line(rows, 1, 1, 2, "ledge+")
        self.assertEqual(floorgrid.line_at(rows, 1, 1, 2), "v")
        floorgrid.set_line(rows, 1, 1, 3, "ledge-")
        self.assertEqual(floorgrid.line_at(rows, 1, 1, 3), "<")
        floorgrid.set_line(rows, 0, 0, 0, "open")
        self.assertEqual(floorgrid.line_at(rows, 0, 0, 0), "-", "the rim stays wall")

    def test_convert_and_resize(self):
        old = ["#########", "#...B...#", "#.##D##.#", "#.#...#.#", "#...S...#", "#########"]
        self.assertEqual(floorgrid.check(old)[0], [])
        new = floorgrid.tiles_to_edges(old)
        self.assertEqual(floorgrid.size_of(new), (9, 6))
        self.assertEqual(floorgrid.check(new)[0], [])
        self.assertIn("D", "".join(new))
        big = floorgrid.resize_edges(new, 11, 7)
        self.assertEqual(floorgrid.size_of(big), (11, 7))
        self.assertEqual(floorgrid.check(big)[0], [])

    def test_field_type(self):
        f = Field({"name": "rows", "type": "tile_grid"})
        self.assertEqual(f.default_value(), [])


if __name__ == "__main__":
    unittest.main()
