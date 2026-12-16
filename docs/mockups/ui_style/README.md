# UI style directions (mockups)

Three looks for the battle screen, same content in each, to pick a direction
before restyling the game. They are HTML/CSS renders, not in-game shots.

| File | Direction | Feel |
|---|---|---|
| `a_crimson_edge.png` | **Crimson Edge** | Black, red and white. Hard skews, slanted slabs, huge condensed type (Anton / Barlow Condensed), offset drop shadows, a big "turn" banner. Loud and fast. |
| `b_gilded_atlas.png` | **Gilded Atlas** | Navy panels with gold double borders and corner brackets, Cinzel capitals, a parchment skill scroll (EB Garamond). Classic dungeon-crawler storybook. |
| `d_punk_edge.png` | **Punk Edge** (chosen) | Crimson Edge's slabs and skews, in dingy soot, bruise purple, acid green, blood red and mustard. Graffiti turn banner (Sedgwick Ave Display), dripping-paint numbers and titles (Rubik Wet Paint), marker names, typewriter intents, tape strips, torn paper, grime. `punk_style.css` + `punk_extra.html`. |
| `c_arcane_neon.png` | **Arcane Neon** | Frosted-glass panels with cut corners, cyan and magenta glow, rune-ring target, Rajdhani type. Magical-tech. |

Fonts are all free (SIL Open Font License) from Google Fonts. `make_mockups.py`
writes the HTML; render with Playwright at 1280x720.
