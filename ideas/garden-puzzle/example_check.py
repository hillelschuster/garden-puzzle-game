"""Brute-force check that the README's example puzzle has exactly one solution."""
import itertools

coords = {"A1": (0, 0), "A2": (0, 1), "A3": (0, 2), "B1": (1, 0), "B2": (1, 1), "B3": (1, 2)}
TREE, HIVE = "A1", "B3"
free = ["A2", "A3", "B1", "B2"]


def adj(a, b):
    (r1, c1), (r2, c2) = coords[a], coords[b]
    return abs(r1 - r2) + abs(c1 - c2) == 1


people = ["Dana", "Yossi", "Miriam", "Avi"]
solutions = []
for perm in itertools.permutations(free):
    s = dict(zip(people, perm))
    if (not adj(s["Dana"], TREE)                 # Dana needs full sun
            and not adj(s["Yossi"], HIVE)        # Yossi avoids the hive
            and not adj(s["Yossi"], s["Miriam"])  # mint spreads; Yossi hates mint
            and adj(s["Avi"], s["Dana"])):       # Avi wants to be next to Dana
        solutions.append(s)

print(f"{len(solutions)} solution(s)")
for s in solutions:
    print(s)
