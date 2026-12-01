"""Designs the hidden pictures ("glyphs") used as puzzles and writes data/glyphs.json.

Every glyph (and its mirror image) is checked with a line-logic solver: it is
kept only if pure line logic, with no guessing, solves it to exactly one
solution. Run from the repo root:  python3 tools/make_glyphs.py
"""
import json
from functools import lru_cache

# '#' = filled. Each glyph names a blessing (see data/glyphs.json "blessings").
GLYPHS = {
    4: {
        "heart": ["#..#", "####", "####", ".##."],
        "coin": [".##.", "#..#", "#..#", ".##."],
        "sword": [".#..", ".#..", "###.", ".#.."],
        "shield": ["####", "####", "####", ".##."],
        "bolt": ["..##", ".##.", "##..", "#..."],
        "flame": ["..#.", ".##.", "####", ".##."],
        "eye": [".##.", "#..#", "#.##", ".##."],
        "star": [".#..", "####", ".##.", "#..#"],
        "drop": [".#..", "###.", "####", ".##."],
        "key": ["##..", "##..", ".###", "...#"],
        "cup": ["####", "####", ".##.", "####"],
        "moon": [".##.", "#...", "#...", ".##."],
    },
    5: {
        "heart": [".#.#.", "#####", "#####", ".###.", "..#.."],
        "coin": [".###.", "#...#", "#.#.#", "#...#", ".###."],
        "sword": ["..#..", "..#..", ".###.", "#####", "..#.."],
        "shield": ["#####", "#.#.#", "#####", ".###.", "..#.."],
        "bolt": ["..###", ".##..", "####.", "..##.", ".##.."],
        "flame": ["..#..", ".##..", ".###.", "#####", ".###."],
        "eye": [".....", ".###.", "##.##", ".###.", "....."],
        "star": ["..#..", "#####", ".###.", ".#.#.", "#...#"],
        "drop": ["..#..", ".###.", "#####", "#####", ".###."],
        "key": [".##..", "#..#.", ".##..", "..#..", "..##."],
        "cup": ["#####", "#####", ".###.", "..#..", ".###."],
        "moon": [".###.", "##...", "#....", "##...", ".###."],
        "leaf": ["...##", "..###", ".###.", "###..", "#...."],
        "bell": ["..#..", ".###.", ".###.", "#####", "..#.."],
    },
    6: {
        "heart": [".##.##", "######", "######", ".####.", "..##..", "......"],
        "coin": [".####.", "#....#", "#.##.#", "#.##.#", "#....#", ".####."],
        "sword": ["....##", "...##.", "..##..", "####..", ".##...", "#..#.."],
        "shield": ["######", "##..##", "######", "######", ".####.", "..##.."],
        "bolt": ["...###", "..###.", ".#####", "..###.", ".###..", ".#...."],
        "flame": ["...#..", "..##..", ".####.", ".#####", "######", ".####."],
        "eye": ["......", ".####.", "##..##", "##..##", ".####.", "......"],
        "star": ["..##..", "######", ".####.", ".####.", ".#..#.", "#....#"],
        "drop": ["..#...", ".###..", ".####.", "######", "######", ".####."],
        "key": [".##...", "#..#..", "#..#..", ".####.", "...#.#", "...###"],
        "cup": ["######", "######", "#####.", ".####.", "..##..", ".####."],
        "moon": ["..###.", ".##...", "##....", "##....", ".##...", "..###."],
        "leaf": ["....##", "...###", "..####", ".####.", "####..", "#....."],
        "bell": ["..##..", ".####.", ".####.", ".####.", "######", "..##.."],
        "fish": ["......", "#.###.", "######", "#.####", "..##..", "......"],
        "house": ["..##..", ".####.", "######", ".#..#.", ".#..#.", ".####."],
    },
}

BLESSINGS = {
    "heart": {"name": "Heart", "icon": "heart", "text": "Heal 1 heart.", "effect": "heal", "value": 1},
    "coin": {"name": "Coin", "icon": "coin", "text": "Gain 6 coins.", "effect": "coins", "value": 6},
    "sword": {"name": "Sword", "icon": "sword", "text": "Your next attack deals +40% damage.", "effect": "next_damage", "value": 0.4},
    "shield": {"name": "Shield", "icon": "shield", "text": "+2 free mistakes on your next attack.", "effect": "next_shield", "value": 2},
    "bolt": {"name": "Bolt", "icon": "bolt", "text": "Stuns the enemy: +1 patience.", "effect": "stun", "value": 1},
    "flame": {"name": "Flame", "icon": "flame", "text": "Burns the enemy for 25% of this attack's damage.", "effect": "burn", "value": 0.25},
    "eye": {"name": "Eye", "icon": "eye", "text": "Gain 1 hint.", "effect": "hint", "value": 1},
    "star": {"name": "Star", "icon": "star", "text": "+3 Lumens at the end of the run.", "effect": "lumens", "value": 3},
    "drop": {"name": "Ink Drop", "icon": "drop", "text": "Your next attack starts with 2 free correct cells.", "effect": "next_cells", "value": 2},
    "key": {"name": "Key", "icon": "key", "text": "Opens a cache: gain 8 coins.", "effect": "coins", "value": 8},
    "cup": {"name": "Teacup", "icon": "teacup", "text": "Calm: the enemy's next lash-out is skipped.", "effect": "calm", "value": 1},
    "moon": {"name": "Moon", "icon": "moon", "text": "+15% damage for the rest of this fight.", "effect": "fight_damage", "value": 0.15},
    "leaf": {"name": "Leaf", "icon": "leaf", "text": "Strip one enemy trait for this fight.", "effect": "strip_trait", "value": 1},
    "bell": {"name": "Bell", "icon": "bell", "text": "Your speed multiplier can't drop below x1 next attack.", "effect": "next_floor", "value": 1.0},
    "fish": {"name": "Fish", "icon": "drop", "text": "Gain 10 coins.", "effect": "coins", "value": 10},
    "house": {"name": "House", "icon": "lantern", "text": "Heal 1 heart and gain 1 hint.", "effect": "heal_hint", "value": 1},
}


def clues(line):
    out, n = [], 0
    for v in line:
        if v:
            n += 1
        elif n:
            out.append(n)
            n = 0
    if n:
        out.append(n)
    return tuple(out)


@lru_cache(maxsize=None)
def placements(cl, n):
    """All 0/1 tuples of length n with the given clue."""
    res = []

    def rec(i, k, cur):
        if k == len(cl):
            res.append(tuple(cur + [0] * (n - len(cur))))
            return
        need = sum(cl[k:]) + len(cl) - k - 1
        for start in range(len(cur), n - need + 1):
            nxt = cur + [0] * (start - len(cur)) + [1] * cl[k]
            if k < len(cl) - 1:
                nxt = nxt + [0]
            rec(i, k + 1, nxt)

    rec(0, 0, [])
    return tuple(p for p in res if len(p) == n)


def line_solve(w, h, rows, cols):
    grid = [[-1] * w for _ in range(h)]
    changed = True
    while changed:
        changed = False
        for y in range(h):
            cand = [p for p in placements(rows[y], w) if all(grid[y][x] in (-1, p[x]) for x in range(w))]
            if not cand:
                return None
            for x in range(w):
                vals = {p[x] for p in cand}
                if len(vals) == 1 and grid[y][x] == -1:
                    grid[y][x] = vals.pop()
                    changed = True
        for x in range(w):
            cand = [p for p in placements(cols[x], h) if all(grid[y][x] in (-1, p[y]) for y in range(h))]
            if not cand:
                return None
            for y in range(h):
                vals = {p[y] for p in cand}
                if len(vals) == 1 and grid[y][x] == -1:
                    grid[y][x] = vals.pop()
                    changed = True
    if any(-1 in r for r in grid):
        return None
    return grid


def check(pattern):
    h, w = len(pattern), len(pattern[0])
    sol = [[1 if ch == "#" else 0 for ch in row] for row in pattern]
    rows = [clues(r) for r in sol]
    cols = [clues([sol[y][x] for y in range(h)]) for x in range(w)]
    if not any(any(r) for r in sol):
        return False
    return line_solve(w, h, rows, cols) == sol


def repair(pattern):
    """Smallest edit (1-2 toggled cells) that makes a picture line-solvable."""
    h, w = len(pattern), len(pattern[0])
    grid = [list(r) for r in pattern]
    cells = [(y, x) for y in range(h) for x in range(w)]

    def toggled(edits):
        g = [row[:] for row in grid]
        for y, x in edits:
            g[y][x] = "." if g[y][x] == "#" else "#"
        return ["".join(r) for r in g]

    for a in cells:
        cand = toggled([a])
        if check(cand):
            return cand
    for i, a in enumerate(cells):
        for b in cells[i + 1:]:
            cand = toggled([a, b])
            if check(cand):
                return cand
    return None


def main():
    out = {"_doc": "Hidden pictures used as puzzles. Generated and verified by tools/make_glyphs.py: every entry is line-solvable with a unique solution. A perfect attack on a picture grants its blessing.",
           "blessings": BLESSINGS, "sizes": {}}
    for size, glyphs in GLYPHS.items():
        kept = []
        for gid, pat in glyphs.items():
            assert len(pat) == size and all(len(r) == size for r in pat), (size, gid)
            for variant, p in (("", pat), ("m", [r[::-1] for r in pat])):
                if variant == "m" and p == pat:
                    continue
                ok = check(p)
                note = "OK"
                if not ok:
                    fixed = repair(p)
                    if fixed is not None:
                        p, ok, note = fixed, True, "repaired: " + " ".join(fixed)
                    else:
                        note = "rejected"
                print(f"{size}x{size} {gid:7s}{' (mirror)' if variant else '         '} {note}")
                if ok:
                    kept.append({"id": gid, "rows": p})
        out["sizes"][str(size)] = kept
        print(f"-- {size}x{size}: {len(kept)} usable pictures, {len({k['id'] for k in kept})} distinct")
    with open("data/glyphs.json", "w") as f:
        json.dump(out, f, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main()
