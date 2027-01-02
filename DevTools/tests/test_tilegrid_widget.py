"""The tile_grid paint editor (needs Tk and a display; skipped otherwise)."""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
try:
    import tkinter as tk
    _root = tk.Tk()
    _root.withdraw()
except Exception:  # no Tk or no display
    _root = None


class _E:
    def __init__(self, x, y):
        self.x, self.y = x, y


@unittest.skipIf(_root is None, "needs Tk and a display")
class TileGridWidgetTest(unittest.TestCase):
    def test_paint_stroke(self):
        from cm import floorgrid
        from cm.schema import Field
        from cm.widgets import TileGridEditor
        calls = []
        ed = TileGridEditor(_root, Field({"name": "rows", "type": "tile_grid"}), lambda f: [], lambda: calls.append(1))
        ed.set_value(floorgrid.blank(9, 7))
        n = ed.CELL
        ed.brush.set("C")
        for x in (2, 3, 4):
            ed._paint(_E(x * n + 3, 3 * n + 3), None, x == 2)
        ed._end_stroke()
        ok, rows = ed.value()
        self.assertTrue(ok)
        self.assertEqual(rows[3][2:5], "CCC")
        self.assertEqual(len(calls), 1, "one stroke = one change")
        ed._paint(_E(3, 3), None, True)          # the edge stays wall
        ed._end_stroke()
        self.assertEqual(ed.value()[1][0][0], "#")
        ed.brush.set("S")                          # one entrance: it moves
        ed._paint(_E(1 * n + 3, 1 * n + 3), None, True)
        ed._end_stroke()
        self.assertEqual("".join(ed.value()[1]).count("S"), 1)
        ed._paint(_E(5 * n + 3, 2 * n + 3), "#", True)   # right-click paints wall
        ed._end_stroke()
        self.assertEqual(ed.value()[1][2][5], "#")

    def test_edge_paint(self):
        from cm import floorgrid
        from cm.schema import Field
        from cm.widgets import TileGridEditor
        calls = []
        ed = TileGridEditor(_root, Field({"name": "rows", "type": "tile_grid"}), lambda f: [], lambda: calls.append(1))
        ed.set_value(floorgrid.blank_edges(5, 4))
        n = ed.ECELL
        ed.brush.set("line:wall")
        ed._paint(_E(1 * n + n - 2, 1 * n + n // 2), None, True)   # near tile (1,1)'s east side
        ed._end_stroke()
        rows = ed.value()[1]
        self.assertEqual(floorgrid.line_at(rows, 1, 1, 1), "|")
        ed._paint(_E(1 * n + n - 2, 1 * n + n // 2), "#", True)    # right button clears it
        ed._end_stroke()
        self.assertEqual(floorgrid.line_at(ed.value()[1], 1, 1, 1), " ")
        ed.brush.set("C")
        ed._paint(_E(3 * n + n // 2, 2 * n + n // 2), None, True)
        ed._end_stroke()
        self.assertEqual(floorgrid.tile_at(ed.value()[1], 3, 2), "C")
        self.assertEqual(len(calls), 3)
        # converting an old floor
        ed.set_value(floorgrid.blank(9, 7))
        ed._convert()
        self.assertTrue(floorgrid.is_edge(ed.value()[1]))


if __name__ == "__main__":
    unittest.main()
