"""Generate data/daily.json: one solvable deal per UTC day (Claude, 2026-11-29).

Each deal is proven solvable by an exhaustive search and kept only when a random
player clears it 30-70% of the time, so the daily stays fair but not trivial.
Usage: python3 -I tools/gen_daily.py --start 2026-12-01 --days 365
"""
import argparse, datetime, json, os, random, sys
from multiprocessing import Pool

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(APP, "qa", "claude_tools"))
import bay_sim as sim  # noqa: E402

SHAPES = sim.load("data/shapes.json")
RUNS = 120
LOW, HIGH = 0.30, 0.70


def deal_for(seed, shape):
    rng = random.Random(seed)
    pack = list(range(52))
    rng.shuffle(pack)
    n = len(SHAPES[shape]["points"])
    return {"shape": shape, "field": pack[:n], "head": [pack[n]], "reserve": pack[n + 1:], "empty": False, "seed": seed}


def make(day_index_and_date):
    i, date = day_index_and_date
    shape = i % 4
    base = int(date.replace("-", "")) * 1000
    for attempt in range(200):
        seed = base + attempt
        spec = deal_for(seed, shape)
        path, _ = sim.solve(spec, SHAPES[shape], limit=400_000)
        if not isinstance(path, list):
            continue
        rng = random.Random(seed)
        wins = sum(sim.bot(spec, SHAPES[shape], rng, "random")[0] for _ in range(RUNS))
        rate = wins / RUNS
        if LOW <= rate <= HIGH:
            spec["date"] = date
            spec["random_winrate"] = round(rate, 3)
            spec["solution_length"] = len(path)
            return spec
    raise RuntimeError(f"no deal for {date}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--start", default="2026-12-01")
    ap.add_argument("--days", type=int, default=365)
    ap.add_argument("--out", default=os.path.join(APP, "data", "daily.json"))
    a = ap.parse_args()
    start = datetime.date.fromisoformat(a.start)
    jobs = [(i, (start + datetime.timedelta(days=i)).isoformat()) for i in range(a.days)]
    with Pool() as pool:
        deals = pool.map(make, jobs, chunksize=4)
    for d in deals:
        assert sorted(d["field"] + d["head"] + d["reserve"]) == list(range(52))
    out = {"schema": 1, "first": a.start, "days": a.days, "clock": "UTC",
           "rule": f"solvable (exhaustive search) and random-player win rate {LOW:.0%}-{HIGH:.0%} over {RUNS} runs",
           "deals": [{k: d[k] for k in ("date", "shape", "field", "head", "reserve", "seed", "random_winrate")} for d in deals]}
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(out, f, separators=(",", ":"))
    rates = [d["random_winrate"] for d in deals]
    print(json.dumps({"days": len(deals), "min": min(rates), "max": max(rates), "mean": round(sum(rates) / len(rates), 3),
                      "shapes": [sum(1 for d in deals if d["shape"] == s) for s in range(4)], "bytes": os.path.getsize(a.out)}))


if __name__ == "__main__":
    main()
