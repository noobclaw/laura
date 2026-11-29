"""Lantern Bay independent rules port + level audit (Claude QA, 2026-11-29).

Written from docs/GAME_DESIGN.md + ECONOMY.md, not from Codex tests.
Usage:  python3 -I qa/claude_tools/bay_sim.py [--runs 300] [--out qa/evidence/claude-level-audit.json]
"""
import json, random, sys, time, os, argparse

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def load(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f:
        return json.load(f)


def adj(a, b):
    return (a % 13 - b % 13) % 13 in (1, 12)


class Round:
    def __init__(self, spec, shape):
        self.field = [int(v) for v in spec["field"]]
        self.covers = [[int(c) for c in cs] for cs in shape["covers"]]
        self.res = [int(v) for v in spec["reserve"]]
        self.ri = 0
        self.top = int(spec["head"][-1]) if spec["head"] else None
        self.gone = 0
        self.bank = 0
        self.run = 0
        self.outcome = 0
        self.n = len(self.field)
        self.wilds = 0
        self.use_wilds = True

    def exposed(self, s):
        if self.gone >> s & 1:
            return False
        return all(self.gone >> c & 1 for c in self.covers[s])

    def legal(self):
        return [s for s in range(self.n) if self.exposed(s) and (self.top is None or adj(self.field[s], self.top))]

    def left(self):
        return self.n - bin(self.gone).count("1")

    def stuck(self):
        wild_ok = self.use_wilds and self.wilds > 0 and any(self.exposed(t) for t in range(self.n))
        return self.ri >= len(self.res) and not self.legal() and not wild_ok

    def play(self, s, wild=False):
        if self.outcome:
            return False
        if wild:
            if not (self.use_wilds and self.wilds > 0 and self.exposed(s) and s not in self.legal()):
                return False
            self.wilds -= 1
        elif s not in self.legal():
            return False
        self.gone |= 1 << s
        self.top = self.field[s]
        self.run += 1
        if self.use_wilds and self.run % 8 == 0 and self.wilds < 2:
            self.wilds += 1
        if self.left() == 0:
            self.bank += self.run * self.run + self.n
            self.outcome = 1
        elif self.stuck():
            self.bank += self.run * self.run
            self.outcome = -1
        return True

    def deal(self):
        if self.outcome or self.ri >= len(self.res):
            return False
        self.bank += self.run * self.run
        self.run = 0
        self.top = self.res[self.ri]
        self.ri += 1
        if self.stuck():
            self.outcome = -1
        return True


def solve(spec, shape, limit=2_000_000):
    """DFS existence proof, independent of Codex's known solution."""
    r = Round(spec, shape)
    covers = r.covers
    n = r.n
    field = r.field
    full = (1 << n) - 1
    seen = set()
    nodes = 0
    sys.setrecursionlimit(10000)

    def exposed(gone, s):
        return not (gone >> s & 1) and all(gone >> c & 1 for c in covers[s])

    def dfs(gone, ri, top, path):
        nonlocal nodes
        nodes += 1
        if nodes > limit:
            raise TimeoutError
        if gone == full:
            return path
        key = (gone, ri, top)
        if key in seen:
            return None
        seen.add(key)
        opts = [s for s in range(n) if exposed(gone, s) and (top is None or adj(field[s], top))]
        for s in opts:
            out = dfs(gone | 1 << s, ri, field[s], path + [s])
            if out is not None:
                return out
        if ri < len(r.res):
            return dfs(gone, ri + 1, r.res[ri], path + [-1])
        return None

    try:
        return dfs(0, 0, r.top, []), nodes
    except TimeoutError:
        return "timeout", nodes


def best_score(spec, shape, limit=3_000_000):
    """Exact max score by DP over (gone, ri, top, run). Bounded; returns None on timeout."""
    r = Round(spec, shape)
    covers, n, field, res = r.covers, r.n, r.field, r.res
    full = (1 << n) - 1
    memo = {}
    count = 0

    def exposed(gone, s):
        return not (gone >> s & 1) and all(gone >> c & 1 for c in covers[s])

    def f(gone, ri, top, run):
        # returns best additional score from here, or -inf if no win reachable
        nonlocal count
        count += 1
        if count > limit:
            raise TimeoutError
        key = (gone, ri, top, run)
        if key in memo:
            return memo[key]
        best = float("-inf")
        for s in range(n):
            if exposed(gone, s) and (top is None or adj(field[s], top)):
                g2 = gone | 1 << s
                if g2 == full:
                    v = (run + 1) ** 2 + n
                else:
                    v = f(g2, ri, field[s], run + 1)
                best = max(best, v)
        if ri < len(res):
            best = max(best, run * run + f(gone, ri + 1, res[ri], 0))
        memo[key] = best
        return best

    try:
        return f(0, 0, r.top, 0)
    except (TimeoutError, RecursionError):
        return None


def bot(spec, shape, rng, policy, wilds=False):
    r = Round(spec, shape)
    r.use_wilds = wilds
    moves = 0
    plays = 0
    while r.outcome == 0:
        opts = r.legal()
        if opts:
            if policy == "random":
                s = rng.choice(opts)
            else:  # greedy: prefer the play that exposes most new cards, then lookahead chain
                def score(s):
                    g = r.gone | 1 << s
                    newly = sum(1 for t in range(r.n) if not g >> t & 1 and all(g >> c & 1 for c in r.covers[t]) and not r.exposed(t))
                    nxt = sum(1 for t in range(r.n) if not g >> t & 1 and all(g >> c & 1 for c in r.covers[t]) and adj(r.field[t], r.field[s]))
                    return (nxt > 0, newly, nxt, rng.random())
                s = max(opts, key=score)
            r.play(s)
            plays += 1
        else:
            if not r.deal():
                exposed = [t for t in range(r.n) if r.exposed(t)]
                if r.use_wilds and r.wilds > 0 and exposed:
                    r.play(rng.choice(exposed), wild=True)
                else:
                    break
        moves += 1
    return r.outcome == 1, r.bank, moves, r.left()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=300)
    ap.add_argument("--out", default="qa/evidence/claude-level-audit.json")
    a = ap.parse_args()
    shapes = load("data/shapes.json")
    journey = load("data/journey.json")
    sols = load("qa/fixtures/journey-solutions.json")
    harbor = load("data/harbor.json")
    csv_rows = [l.strip().split(",") for l in open(os.path.join(ROOT, "docs/LEVELS.csv"), encoding="utf-8")][1:]
    by_stable = {int(r[1]): r for r in csv_rows}
    report = {"generated": time.strftime("%Y-%m-%d %H:%M"), "runs_per_level": a.runs, "levels": [], "problems": []}

    # shape sanity
    for k, sh in enumerate(shapes):
        n = len(sh["points"])
        # cycle check
        state = {}
        def visit(u):
            if state.get(u) == 1:
                return False
            if state.get(u) == 2:
                return True
            state[u] = 1
            ok = all(visit(int(c)) for c in sh["covers"][u])
            state[u] = 2
            return ok
        if not all(visit(u) for u in range(n)):
            report["problems"].append(f"shape {k}: cover cycle")
        for u, cs in enumerate(sh["covers"]):
            for c in cs:
                if not 0 <= int(c) < n or int(c) == u:
                    report["problems"].append(f"shape {k} slot {u}: bad cover {c}")

    for sid, spec in enumerate(journey):
        sh = shapes[int(spec["shape"])]
        pack = spec["field"] + spec["reserve"] + spec["head"]
        row = {"stable_id": sid, "shape": spec["shape"]}
        if sorted(pack) != list(range(52)):
            report["problems"].append(f"id {sid}: deck not 52 unique")
        r0 = Round(spec, sh)
        row["open"] = sum(r0.exposed(s) for s in range(r0.n))
        # replay Codex known solution with my port
        sol = next((x for x in sols if x["seed"] == spec["seed"]), None)
        if sol is None:
            report["problems"].append(f"id {sid}: no fixture solution")
        else:
            r = Round(spec, sh)
            ok = True
            for act in sol["actions"]:
                ok = (r.deal() if act == -1 else r.play(act)) and ok
            row["replay_win"] = r.outcome == 1 and ok
            row["replay_score"] = r.bank
            row["fixture_score"] = sol.get("reference_route_score")
            if not row["replay_win"] or r.bank != sol.get("reference_route_score"):
                report["problems"].append(f"id {sid}: replay win={row['replay_win']} score={r.bank} vs {sol.get('reference_route_score')}")
        # csv cross-check
        c = by_stable.get(sid)
        if c:
            exp = (int(c[4]), int(c[5]), int(c[6]), int(c[9]))
            got = (len(spec["field"]), row["open"], len(spec["reserve"]), row.get("replay_score"))
            if exp != got:
                report["problems"].append(f"id {sid}: csv {exp} != data {got}")
            row["display_stop"] = int(c[0])
        # my own solver
        t = time.time()
        path, nodes = solve(spec, sh)
        row["solver"] = "solvable" if isinstance(path, list) else ("timeout" if path == "timeout" else "UNSOLVABLE")
        row["solver_nodes"] = nodes
        row["max_score"] = best_score(spec, sh)
        # bots
        rng = random.Random(1000 + sid)
        for pol in ("random", "greedy"):
            wins = 0
            scores = []
            lefts = []
            for _ in range(a.runs):
                w, b, m, left = bot(spec, sh, rng, pol)
                wins += w
                scores.append(b)
                lefts.append(left)
            row[f"{pol}_winrate"] = round(wins / a.runs, 3)
            row[f"{pol}_avg_score"] = round(sum(scores) / len(scores), 1)
            row[f"{pol}_avg_left"] = round(sum(lefts) / len(lefts), 2)
        row["secs"] = round(time.time() - t, 2)
        report["levels"].append(row)
        print(sid, row, flush=True)

    route = harbor["chapter_route"]
    order = route + list(range(10, 40))
    report["display_order_winrates"] = [(i + 1, s, next(l for l in report["levels"] if l["stable_id"] == s)["random_winrate"], next(l for l in report["levels"] if l["stable_id"] == s)["greedy_winrate"]) for i, s in enumerate(order)]
    os.makedirs(os.path.dirname(os.path.join(ROOT, a.out)), exist_ok=True)
    with open(os.path.join(ROOT, a.out), "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=1)
    print("PROBLEMS", report["problems"])


if __name__ == "__main__":
    main()
