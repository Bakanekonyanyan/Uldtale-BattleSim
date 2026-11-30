#!/usr/bin/env python3
"""Uldtale balance and test runner: headless Godot runs on a copy of the project.

    python3 tools/balance/balance.py verify
    python3 tools/balance/balance.py duel 1:6:2 5:6:15 --runs 20 --policies attack,simple,smart
    python3 tools/balance/balance.py career --floors 25 --runs 8
    python3 tools/balance/balance.py calibrate-floors --rounds 2 --runs 8
    python3 tools/balance/balance.py calibrate-bosses --rounds 3 --runs 20

Godot: --godot PATH, or the GODOT environment variable, or `godot` on PATH
(Godot 4.4). Work folder: --work PATH or UT_BALANCE_WORK (default: a folder
in your temp directory). The project is copied there (minus .git, docs and
DevTools) so runs never touch your editor's import cache or your saves; on
Linux each copy also gets its own user:// folder.

The calibrate-* commands EDIT data/progression.json in the repo
(enemy_floor_mult / boss_floor_mult) - review the diff before committing.
See tools/balance/README.md.
"""
import argparse, collections, concurrent.futures, json, os, re, shutil, subprocess, sys, tempfile

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PROGRESSION = os.path.join(REPO, "data", "progression.json")
SKIP = {".git", ".godot", "DevTools", "docs", "art_templates", "__pycache__", ".github"}
# floor -> the level a careful solo hero reaches it at (career sim, Nov 2026)
CAREER_LEVELS = {1: 2, 2: 4, 3: 8, 4: 11, 5: 15, 6: 19, 7: 22, 8: 26, 9: 29, 10: 33, 11: 37, 12: 41, 13: 45,
                 14: 49, 15: 53, 16: 58, 17: 62, 18: 67, 19: 71, 20: 75, 21: 79, 22: 83, 23: 87, 24: 91, 25: 95}


# ------------------------------------------------------------------ helpers

def godot_bin(args) -> str:
    g = args.godot or os.environ.get("GODOT") or shutil.which("godot") or shutil.which("godot4")
    if not g:
        sys.exit("Godot not found: pass --godot PATH or set GODOT (Godot 4.4).")
    return g


def work_dir(args) -> str:
    w = args.work or os.environ.get("UT_BALANCE_WORK") or os.path.join(tempfile.gettempdir(), "uldtale_balance")
    os.makedirs(w, exist_ok=True)
    return w


def env_for(dest: str) -> dict:
    env = dict(os.environ)
    if sys.platform.startswith("linux"):   # a private user:// per copy
        u = dest + "_user"
        for k, sub in (("XDG_CONFIG_HOME", "config"), ("XDG_CACHE_HOME", "cache"), ("XDG_DATA_HOME", "data")):
            os.makedirs(os.path.join(u, sub), exist_ok=True)
            env[k] = os.path.join(u, sub)
    return env


def sync(dest: str, only_progression=False) -> None:
    """Copy the project into dest (keeps dest/.godot, the import cache)."""
    os.makedirs(dest, exist_ok=True)
    if only_progression:
        shutil.copy2(PROGRESSION, os.path.join(dest, "data", "progression.json"))
        return
    for name in os.listdir(REPO):
        if name in SKIP or name.startswith("."):
            continue
        src, dst = os.path.join(REPO, name), os.path.join(dest, name)
        if os.path.isdir(src):
            shutil.rmtree(dst, ignore_errors=True)
            shutil.copytree(src, dst, ignore=shutil.ignore_patterns("__pycache__"))
        else:
            shutil.copy2(src, dst)


def godot(g: str, dest: str, scene_args: list, timeout=1800) -> str:
    cmd = [g, "--headless", "--path", dest] + scene_args
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=env_for(dest))
        return r.stdout + r.stderr
    except subprocess.TimeoutExpired as e:
        partial = e.stdout.decode(errors="ignore") if isinstance(e.stdout, bytes) else (e.stdout or "")
        return partial + "\nTIMEOUT"


def import_project(g: str, dest: str, fresh=False) -> None:
    if fresh:
        shutil.rmtree(os.path.join(dest, ".godot"), ignore_errors=True)
    for _ in range(8):   # a headless import now and then stops before its scan finishes
        out = godot(g, dest, ["--import"], timeout=900)
        if "Scan thread aborted" not in out:
            return


def prepare(args, name: str) -> tuple:
    g = godot_bin(args)
    dest = os.path.join(work_dir(args), name)
    sync(dest)
    import_project(g, dest)
    return g, dest


def classes() -> list:
    return list(json.load(open(os.path.join(REPO, "data", "classes.json")))["playable"].keys())


def read_curve(key: str) -> list:
    return list(json.load(open(PROGRESSION, encoding="utf-8"))[key])


def write_curve(key: str, arr: list) -> None:
    s = open(PROGRESSION, encoding="utf-8").read()
    s = re.sub(r'"%s":\s*\[[^\]]*\]' % key, '"%s": [%s]' % (key, ", ".join("%.2f" % x for x in arr)), s)
    open(PROGRESSION, "w", encoding="utf-8").write(s)
    json.loads(s)


def parse_targets(spec: str) -> dict:
    """"1-10:0.60,11-20:0.55,21-25:0.50" -> {floor: target}"""
    out = {}
    for part in spec.split(","):
        rng, val = part.split(":")
        lo, _, hi = rng.partition("-")
        for f in range(int(lo), int(hi or lo) + 1):
            out[f] = float(val)
    return out


# ------------------------------------------------------------------ commands

def cmd_verify(args) -> int:
    g, dest = prepare(args, "verify")
    ok = True
    for attempt in range(3):
        out = godot(g, dest, ["res://tests/load_check.tscn"], timeout=300)
        m = re.search(r"CHECKED (\d+) files, (\d+) failures", out)
        if m and m.group(2) == "0":
            break
        if "LOAD FAILED" not in out:
            break   # a script error, not a missing import: importing again won't help
        print("(import incomplete - importing again)")
        import_project(g, dest, fresh=True)
    print("load check:", m.group(0) if m else "did not finish")
    for line in out.splitlines():
        if line.startswith(("LOAD FAILED", "CANNOT INSTANTIATE")):
            print("  ", line)
    ok &= bool(m and m.group(2) == "0")
    if not ok:
        print("VERIFY FAILED (fix the load errors first; the tests would not compile)")
        return 1
    out = godot(g, dest, ["res://tests/battle_smoke_test.tscn"], timeout=1200)
    for line in out.splitlines():
        if line.startswith("FAIL") or "SMOKE RESULT" in line or "SCRIPT ERROR" in line:
            print("smoke:", line)
    ok &= bool(re.search(r"SMOKE RESULT: \d+ passed, 0 failed", out))
    out = godot(g, dest, ["res://tests/ui_sweep.tscn"], timeout=900)
    done = re.search(r"UI DONE\|(\d+)\|(\d+)", out)
    errs = out.count("SCRIPT ERROR")
    print("ui sweep: %s screens, %s overlap reports, %d script errors" % (done.group(1) if done else "?", done.group(2) if done else "?", errs))
    ok &= bool(done) and errs == 0
    print("VERIFY", "OK" if ok else "FAILED")
    return 0 if ok else 1


def run_duels(g, dest, specs, runs, policies, extra=()) -> list:
    """specs: [(floor, wave, level)] -> [(floor, wave, level, {policy: win%}, line)]"""
    out = []
    for fl, wave, lvl in specs:
        text = godot(g, dest, ["res://tests/balance_sim.tscn", "--", "duel", "--floor=%d" % fl, "--wave=%d" % wave,
                               "--level=%d" % lvl, "--runs=%d" % runs, "--policies=%s" % policies] + list(extra))
        line = next((l for l in text.splitlines() if l.startswith("DUEL TOTAL")), "")
        wins = {m.group(1): int(m.group(2)) for m in re.finditer(r"(\w+): win (\d+)%", line)}
        out.append((fl, wave, lvl, wins, line.replace("DUEL TOTAL|", "")))
    return out


def cmd_duel(args) -> int:
    g, dest = prepare(args, "sim")
    specs = []
    for s in args.specs:
        f, w, *lv = s.split(":")
        specs.append((int(f), int(w), int(lv[0]) if lv else CAREER_LEVELS.get(int(f), int(f) * 4)))
    extra = ["--party=%d" % args.party] + (["--classes=%s" % args.classes] if args.classes else [])
    for r in run_duels(g, dest, specs, args.runs, args.policies, extra):
        print(r[4] or "floor %d wave %d: no result" % (r[0], r[1]))
    return 0


def run_career(g, dest, floors, runs, workers, extra=()) -> dict:
    """{floor: {reached, level, first, attempts}} aggregated over every class."""
    cls = classes()
    groups = [cls[i::workers] for i in range(workers)]
    def one(group):
        return group, godot(g, dest, ["res://tests/balance_sim.tscn", "--", "career", "--classes=%s" % ",".join(group),
                                      "--floors=%d" % floors, "--runs=%d" % runs] + list(extra), timeout=7200)
    agg = collections.defaultdict(lambda: [0.0, 0.0, 0.0, 0.0])
    with concurrent.futures.ThreadPoolExecutor(workers) as ex:
        for group, text in ex.map(one, [g_ for g_ in groups if g_]):
            for m in re.finditer(r"CAREER\|F(\d+)\|reached (\d+)%\|level ([\d.]+)\|first-try (\d+)%\|attempts ([\d.]+)", text):
                f, n = int(m.group(1)), int(m.group(2)) * len(group) * runs / 100.0
                a = agg[f]
                a[0] += n; a[1] += int(m.group(4)) * n / 100; a[2] += float(m.group(3)) * n; a[3] += float(m.group(5)) * n
            if "SCRIPT ERROR" in text:
                print("script error in career run for", group)
    total = len(cls) * runs
    return {f: {"reached": a[0] / total, "level": a[2] / a[0], "first": a[1] / a[0], "attempts": a[3] / a[0]}
            for f, a in sorted(agg.items()) if a[0] > 0}


def print_career(res: dict) -> None:
    for f, r in res.items():
        print("F%-2d reached %3d%%  level %5.1f  first-try %3d%%  attempts %.2f" %
              (f, round(100 * r["reached"]), r["level"], round(100 * r["first"]), r["attempts"]))


def cmd_career(args) -> int:
    g, dest = prepare(args, "sim")
    extra = ["--party=%d" % args.party, "--policy=%s" % args.policy, "--potions=%d" % args.potions]
    print_career(run_career(g, dest, args.floors, args.runs, args.workers, extra))
    return 0


def cmd_calibrate_floors(args) -> int:
    g, dest = prepare(args, "sim")
    targets = parse_targets(args.targets)
    for rnd in range(args.rounds):
        sync(dest, only_progression=True)
        res = run_career(g, dest, args.floors, args.runs, args.workers)
        print("--- round %d" % (rnd + 1)); print_career(res)
        m = read_curve("enemy_floor_mult")
        for f, r in res.items():
            if r["reached"] >= 0.15 and f in targets and f <= len(m):
                m[f - 1] *= 1 + args.k * (r["first"] - targets[f])
        sm = [m[0]] + [(m[i - 1] + 2 * m[i] + m[i + 1]) / 4 for i in range(1, len(m) - 1)] + [m[-1]]
        for i in range(1, len(sm)):
            sm[i] = max(sm[i], sm[i - 1] + 0.01)   # never easier deeper
        write_curve("enemy_floor_mult", sm)
        print("enemy_floor_mult:", " ".join("%.2f" % x for x in sm))
    print("Edited data/progression.json - review the diff. Deep floors are reached only by the strongest\n"
          "careers, which skews their numbers; smoothing them by hand is usually wise.")
    return 0


def cmd_calibrate_bosses(args) -> int:
    g, dest = prepare(args, "sim")
    targets = parse_targets(args.targets)
    sample = [int(x) for x in args.floors.split(",")]
    for rnd in range(args.rounds):
        sync(dest, only_progression=True)
        res = run_duels(g, dest, [(f, 6, CAREER_LEVELS.get(f, f * 4)) for f in sample], args.runs, "smart")
        print("--- round %d" % (rnd + 1))
        adj = {}
        for f, _, lvl, wins, line in res:
            print(line)
            if "smart" in wins and f in targets:
                adj[f] = 1 + args.k * (wins["smart"] / 100.0 - targets[f])
        m = read_curve("boss_floor_mult")
        fs = sorted(adj)
        for f in range(1, len(m) + 1):
            if f <= fs[0]:
                a = adj[fs[0]]
            elif f >= fs[-1]:
                a = adj[fs[-1]]
            else:
                lo = max(x for x in fs if x <= f); hi = min(x for x in fs if x >= f)
                a = adj[lo] if lo == hi else adj[lo] + (adj[hi] - adj[lo]) * (f - lo) / (hi - lo)
            m[f - 1] = max(0.5, m[f - 1] * a)
        write_curve("boss_floor_mult", m)
        print("boss_floor_mult:", " ".join("%.2f" % x for x in m))
    print("Edited data/progression.json - review the diff, then re-check whole floors with `career`.")
    return 0


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--godot"); p.add_argument("--work")
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("verify", help="load check + smoke test + UI sweep")
    d = sub.add_parser("duel", help="single fights from full health: FLOOR:WAVE[:LEVEL] ... (wave 6 = boss)")
    d.add_argument("specs", nargs="+"); d.add_argument("--runs", type=int, default=20)
    d.add_argument("--policies", default="attack,simple,smart"); d.add_argument("--party", type=int, default=0)
    d.add_argument("--classes", default="")
    c = sub.add_parser("career", help="level 1 upward, whole floors, first-try clear rates")
    c.add_argument("--floors", type=int, default=25); c.add_argument("--runs", type=int, default=8)
    c.add_argument("--workers", type=int, default=os.cpu_count() or 4); c.add_argument("--party", type=int, default=0)
    c.add_argument("--policy", default="smart"); c.add_argument("--potions", type=int, default=2)
    cf = sub.add_parser("calibrate-floors", help="tune enemy_floor_mult toward first-try targets")
    cf.add_argument("--floors", type=int, default=25); cf.add_argument("--runs", type=int, default=8)
    cf.add_argument("--rounds", type=int, default=2); cf.add_argument("--k", type=float, default=0.5)
    cf.add_argument("--workers", type=int, default=os.cpu_count() or 4)
    cf.add_argument("--targets", default="1-10:0.60,11-20:0.55,21-25:0.50")
    cb = sub.add_parser("calibrate-bosses", help="tune boss_floor_mult toward boss duel targets")
    cb.add_argument("--floors", default="1,3,5,8,10,12,15,18,20,25"); cb.add_argument("--runs", type=int, default=20)
    cb.add_argument("--rounds", type=int, default=3); cb.add_argument("--k", type=float, default=0.9)
    cb.add_argument("--targets", default="1:0.50,2-5:0.55,6-25:0.65")
    args = p.parse_args()
    return {"verify": cmd_verify, "duel": cmd_duel, "career": cmd_career,
            "calibrate-floors": cmd_calibrate_floors, "calibrate-bosses": cmd_calibrate_bosses}[args.cmd](args)


if __name__ == "__main__":
    sys.exit(main())
