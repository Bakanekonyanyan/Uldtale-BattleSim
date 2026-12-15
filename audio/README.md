# Audio

- `sfx/` - sound effects, one file per cue (`hit.wav`, `fire.ogg`...). Add
  `hit_2.wav`, `hit_3.wav` for variations: one is picked at random. The current
  files are placeholders from `tools/make_placeholder_sfx.py`; replace any of them
  with a real sound of the same name (.wav or .ogg) and the game uses it.
- `music/` - looping tracks: `town`, `battle`, `boss` (.ogg preferred). Missing
  tracks are silent, so add them whenever they're ready.

Cues and how they're played: `scripts/autoload/Sound.gd`.
