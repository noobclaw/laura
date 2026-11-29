"""Retune chapter 3-4 boards to a difficulty curve (Claude, 2026-11-29; user approved). Bots use wild cards (game rule since b8b8f5a).

Only stable stage ids listed in TARGETS change. Layout (shape) is kept; a new deal is searched until
an exhaustive search proves it solvable and a random player wins within +-TOL of the target over RUNS games.
Chapter 1 (ids 0-9) is locked by tests and the tutorial order, and is never touched.
Writes data/journey.json, qa/fixtures/journey-solutions.json, docs/LEVELS.csv and docs/LEVELS.json.
Usage: python3 -I tools/tune_levels.py
"""
import csv, io, json, os, random, sys
from multiprocessing import Pool

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(APP, "qa", "claude_tools"))
import bay_sim as sim  # noqa: E402

RUNS, TOL = 300, 0.04
# Chapter 3 (Valley, display 21-30): smooth ramp, breather at 25, challenge at 30.
# Chapter 4: only boards whose random-player win rate was below the 20% floor.
TARGETS = {20: .62, 21: .56, 22: .50, 23: .46, 24: .58, 25: .42, 26: .38, 27: .34, 28: .30, 29: .24,
           31: .32, 32: .30, 33: .28, 35: .27, 37: .24, 38: .28}
SHAPES = sim.load("data/shapes.json")


def rate(spec, shape, seed):
    rng = random.Random(seed)
    return sum(sim.bot(spec, SHAPES[shape], rng, "random")[0] for _ in range(RUNS)) / RUNS


def search(job):
    stage, shape, target = job
    for attempt in range(4000):
        seed = 9000000 + stage * 10000 + attempt
        rng = random.Random(seed)
        pack = list(range(52))
        rng.shuffle(pack)
        n = len(SHAPES[shape]["points"])
        spec = {"seed": seed, "shape": shape, "field": pack[:n], "reserve": pack[n + 1:], "head": [pack[n]], "empty": False}
        quick = rate(spec, shape, seed)
        if abs(quick - target) > TOL:
            continue
        path, _ = sim.solve(spec, SHAPES[shape], limit=600_000)
        if not isinstance(path, list):
            continue
        r = sim.Round(spec, SHAPES[shape])
        for a in path:
            r.deal() if a == -1 else r.play(a)
        assert r.outcome == 1
        return stage, spec, {"stage": stage + 1, "seed": seed, "actions": path, "reference_route_score": r.bank, "draws": path.count(-1)}, quick
    raise RuntimeError(f"no deal for stage {stage}")


def main():
    journey = sim.load("data/journey.json")
    sols = sim.load("qa/fixtures/journey-solutions.json")
    jobs = [(s, int(journey[s]["shape"]), t) for s, t in TARGETS.items()]
    with Pool() as pool:
        found = pool.map(search, jobs)
    report = []
    for stage, spec, sol, quick in found:
        old_seed = journey[stage]["seed"]
        journey[stage] = spec
        idx = next(i for i, x in enumerate(sols) if x["seed"] == old_seed)
        sols[idx] = sol
        report.append({"stage": stage, "display": stage + 1, "target": TARGETS[stage], "random_winrate": round(quick, 3), "seed": sol["seed"], "score": sol["reference_route_score"]})
    with open(os.path.join(APP, "data/journey.json"), "w", encoding="utf-8") as f:
        f.write(json.dumps(journey, ensure_ascii=False))
    with open(os.path.join(APP, "qa/fixtures/journey-solutions.json"), "w", encoding="utf-8") as f:
        json.dump(sols, f, ensure_ascii=False, indent=2); f.write("\n")
    # LEVELS.csv / LEVELS.json rows keyed by stable_stage_id
    rows = list(csv.DictReader(open(os.path.join(APP, "docs/LEVELS.csv"), encoding="utf-8")))
    for row in rows:
        s = int(row["stable_stage_id"])
        if s in TARGETS:
            sol = next(x for x in sols if x["stage"] == s + 1)
            row["seed"] = str(sol["seed"]); row["known_solution_actions"] = str(len(sol["actions"]))
            row["known_solution_draws"] = str(sol["draws"]); row["known_solution_score"] = str(sol["reference_route_score"])
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=list(rows[0].keys()), lineterminator="\n")
    w.writeheader(); w.writerows(rows)
    open(os.path.join(APP, "docs/LEVELS.csv"), "w", encoding="utf-8").write(buf.getvalue())
    as_json = [{k: (int(v) if v.lstrip("-").isdigit() else v) for k, v in r.items()} for r in rows]
    with open(os.path.join(APP, "docs/LEVELS.json"), "w", encoding="utf-8") as f:
        json.dump(as_json, f, ensure_ascii=False, indent=2); f.write("\n")
    print(json.dumps(sorted(report, key=lambda x: x["stage"]), ensure_ascii=False))


if __name__ == "__main__":
    main()
