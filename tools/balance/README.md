# Balance and test tools

`balance.py` runs the game headless on a copy of the project. The copy lives
in a work folder, so runs never touch your editor's import cache or your
saves. It needs Python 3 and Godot 4.4.

```
python3 tools/balance/balance.py --godot /path/to/godot verify
```

Instead of `--godot`, you can set the `GODOT` environment variable, or have
`godot` on your PATH. The work folder defaults to your temp directory; to
put it somewhere else, use `--work` or set `UT_BALANCE_WORK`.

## Commands

| Command | What it does | Time |
|---|---|---|
| `verify` | Load check (every script and scene), smoke test, UI sweep. Prints `VERIFY OK` or `VERIFY FAILED`. | under 1 min |
| `duel F:W[:L] ...` | Single fights from full health on floor F, wave W (6 = the boss), with a hero at level L (default: the level a careful player reaches that floor at). Compares play styles. | ~10 s each |
| `career` | A hero starts at level 1 and climbs whole floors (6 waves, Breathers, retries). Prints the first-try clear rate per floor. Runs one Godot per CPU core. | 1–8 min |
| `calibrate-floors` | Runs `career` and nudges `enemy_floor_mult` toward first-try targets, then smooths the curve. | 5–15 min per round |
| `calibrate-bosses` | Runs boss duels and nudges `boss_floor_mult` toward win-rate targets. | ~5 min per round |

## Play styles (`--policies`)

- `attack`: basic attacks, plus Defend against a telegraphed big hit. No
  skills.
- `simple`: always the strongest affordable damage skill ("skill spam").
- `naive`: focus fire, combos, buffs every fight.
- `smart`: reads intents, guards, builds Breaks, sets up only when it pays.

## Typical loop after a content change

```
python3 tools/balance/balance.py duel 1:6 5:6 10:6 15:6 --policies simple,smart
python3 tools/balance/balance.py career --floors 25 --runs 8
python3 tools/balance/balance.py calibrate-floors --rounds 2
python3 tools/balance/balance.py verify
```

**The two calibrate commands edit `data/progression.json` in the repo.**
Review the diff before you commit. Only the strongest careers reach the deep
floors (18–25), which skews their numbers, so smoothing those by hand is
usually wise.

## Default targets (docs/balance/DIFFICULTY.md)

| | Target | Option |
|---|---|---|
| First-try floor clears, careful solo hero, 2 potions | 60% on floors 1–10, 55% on 11–20, 50% on 21–25 | `--targets 1-10:0.60,11-20:0.55,21-25:0.50` |
| Boss duels, careful solo hero at full HP | 50% on floor 1, 55% on 2–5, 65% from 6 | `--targets 1:0.50,2-5:0.55,6-25:0.65` |

## Talent trees

`res://tests/balance_sim.tscn -- trees` duels every class × main tree at
career levels and prints win rates per checkpoint (`--diag=1` for damage,
Defends, MP and the most-cast skills; `--party=2`, `--guard=off`,
`--classes=`, `--trees=`, `--checkpoints=F:W:L,...`). Results and findings:
docs/balance/TALENTS_V2_BALANCE.md. `tune_round1.py` / `tune_round2.py` are
the number changes made so far (each refuses to run on data that has moved).

## Other simulators

These are Godot scenes you can run yourself, with the copy from `verify` or
on your own project:

- `res://tests/world_sim.tscn -- --years=3 --seed=1`: the living world over
  several years (ranks, deaths, relations, ms per day).
- `res://tests/economy_sim.tscn`: gold and materials in and out over a
  career.
