"""Эталон заданий 2–4: жадная, ε-жадная и UCB1.

Не показывать студентам до сдачи. Интерфейс и подсказки — как в
``practice01/policies.py``.
"""

from __future__ import annotations

import numpy as np


def _estimates(counts, sums):
    return np.where(counts > 0, sums / np.maximum(counts, 1), np.inf)


class Greedy:
    def choose(self, t, counts, sums, rng):
        return np.argmax(_estimates(counts, sums), axis=1)


class EpsilonGreedy:
    def __init__(self, eps: float):
        if not 0.0 <= eps <= 1.0:
            raise ValueError("eps должен лежать в [0, 1]")
        self.eps = float(eps)

    def choose(self, t, counts, sums, rng):
        runs, K = counts.shape
        greedy = np.argmax(_estimates(counts, sums), axis=1)
        random = rng.integers(0, K, size=runs)
        explore = rng.random(runs) < self.eps
        return np.where(explore, random, greedy)


class UCB1:
    def choose(self, t, counts, sums, rng):
        bonus = np.sqrt(2.0 * np.log(max(t - 1, 1)) / np.maximum(counts, 1))
        index = np.where(counts > 0, _estimates(counts, sums) + bonus, np.inf)
        return np.argmax(index, axis=1)
