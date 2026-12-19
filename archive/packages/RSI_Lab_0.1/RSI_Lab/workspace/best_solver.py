def solve(items, capacity):
    """Baseline: 0/1 knapsack greedy (value-to-weight ratio).

    items: [(weight, value), ...], capacity: int
    returns: a list of item indices
    """
    order = sorted(range(len(items)), key=lambda i: items[i][1] / items[i][0], reverse=True)
    chosen = []
    remaining = capacity
    for i in order:
        weight, value = items[i]
        if weight <= remaining:
            chosen.append(i)
            remaining -= weight
    return chosen
