"""Model-free demonstration of the same propose->test->adopt loop.
These are hand-authored candidate templates, NOT autonomous LLM invention.
"""
SOURCES = [
('multi_greedy', '''def solve(items, capacity):
    if not items or capacity <= 0:
        return []
    candidates = []
    for mode in range(3):
        if mode == 0:
            order = sorted(range(len(items)), key=lambda i: items[i][1] / items[i][0], reverse=True)
        elif mode == 1:
            order = sorted(range(len(items)), key=lambda i: items[i][1], reverse=True)
        else:
            order = sorted(range(len(items)), key=lambda i: items[i][0])
        chosen = []
        remain = capacity
        for i in order:
            if items[i][0] <= remain:
                chosen.append(i)
                remain -= items[i][0]
        candidates.append(chosen)
    return max(candidates, key=lambda chosen: sum(items[i][1] for i in chosen))
'''),
('dynamic_programming', '''def solve(items, capacity):
    n = len(items)
    if n == 0 or capacity <= 0:
        return []
    dp = [[0] * (capacity + 1) for _ in range(n + 1)]
    for i in range(1, n + 1):
        w, v = items[i - 1]
        for c in range(capacity + 1):
            dp[i][c] = dp[i - 1][c]
            if w <= c and dp[i - 1][c - w] + v > dp[i][c]:
                dp[i][c] = dp[i - 1][c - w] + v
    chosen = []
    c = capacity
    for i in range(n, 0, -1):
        if dp[i][c] != dp[i - 1][c]:
            chosen.append(i - 1)
            c -= items[i - 1][0]
    return chosen
'''),
('sparse_frontier', '''def solve(items, capacity):
    states = {0: (0, ())}
    for i in range(len(items)):
        w, v = items[i]
        additions = {}
        for used, (value, path) in states.items():
            new_w = used + w
            if new_w <= capacity:
                new_v = value + v
                if new_w not in states or new_v > states[new_w][0]:
                    if new_w not in additions or new_v > additions[new_w][0]:
                        additions[new_w] = (new_v, path + (i,))
        for used, pair in additions.items():
            if used not in states or pair[0] > states[used][0]:
                states[used] = pair
    return list(max(states.values(), key=lambda pair: pair[0])[1])
''')
]
