"""Эталон задания 1: среда-бандит с наградами Бернулли.

Не показывать студентам до сдачи. Файл совпадает с ``practice01/bandit.py``,
кроме реализации ``pull``.
"""

from __future__ import annotations

import numpy as np


class BernoulliBandit:
    def __init__(self, means, seed: int = 0):
        self.means = np.asarray(means, dtype=float)
        if self.means.ndim != 1 or self.means.size < 2:
            raise ValueError("means должен быть одномерным массивом длины K >= 2")
        if np.any((self.means <= 0.0) | (self.means >= 1.0)):
            raise ValueError("все средние должны лежать строго в (0, 1)")
        self.K = int(self.means.size)
        self.mu_star = float(self.means.max())
        self.rng = np.random.default_rng(seed)

    def pull(self, actions):
        actions = np.asarray(actions, dtype=int)
        return (self.rng.random(actions.shape) < self.means[actions]).astype(float)
