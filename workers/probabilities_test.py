"""Oráculo matemático da Etapa 01: distribuição hipergeométrica por enumeração e cálculo exato."""
import unittest
from fractions import Fraction
from itertools import combinations
from math import comb

import probabilities as P


class HypergeometricOracle(unittest.TestCase):
    def test_lotofacil_jackpot_and_total(self):
        self.assertEqual(P.combinations_total(25, 15), 3_268_760)
        self.assertEqual(P.hits_probability(25, 15, 15, 15), Fraction(1, 3_268_760))

    def test_normalization_and_mean(self):
        for pool, k, b in [(25, 15, 15), (60, 6, 6), (80, 5, 5), (25, 15, 17), (60, 6, 9)]:
            pmf = [P.hits_probability(pool, k, b, h) for h in range(0, min(k, b) + 1)]
            self.assertEqual(sum(pmf), 1)
            self.assertEqual(sum(h * p for h, p in enumerate(pmf)), Fraction(k * b, pool))

    def test_lotofacil_mean_is_nine(self):
        pmf = [P.hits_probability(25, 15, 15, h) for h in range(0, 16)]
        self.assertEqual(sum(h * p for h, p in enumerate(pmf)), 9)

    def test_matches_brute_force_enumeration_small_universe(self):
        pool, k, b = 10, 4, 5
        bet = set(range(b))
        counts: dict[int, int] = {}
        for draw in combinations(range(pool), k):
            h = len(bet & set(draw))
            counts[h] = counts.get(h, 0) + 1
        total = comb(pool, k)
        for h in range(0, min(k, b) + 1):
            self.assertEqual(P.hits_probability(pool, k, b, h), Fraction(counts.get(h, 0), total))

    def test_multiple_distinct_tickets_jackpot(self):
        self.assertEqual(P.jackpot_with_tickets(25, 15, 10), Fraction(10, 3_268_760))

    def test_roi_example_from_spec(self):
        cost, prize = 40, 42
        self.assertEqual(prize - cost, 2)
        self.assertEqual(Fraction(prize - cost, cost), Fraction(1, 20))  # 5%


if __name__ == "__main__":
    unittest.main()
