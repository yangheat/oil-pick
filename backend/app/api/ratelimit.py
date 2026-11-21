"""설치 ID당 분당 호출 제한 (SPEC 7). Redis가 없으므로 프로세스 메모리에 둔다."""
import time
from collections import deque

from app.core.constants import RATE_LIMIT_PER_MIN

WINDOW_S = 60.0


class RateLimiter:
    def __init__(self, limit: int = RATE_LIMIT_PER_MIN, clock=time.monotonic):
        self._limit = limit
        self._clock = clock
        self._hits: dict[str, deque[float]] = {}
        self._last_sweep = clock()

    def allow(self, key: str) -> bool:
        now = self._clock()
        if now - self._last_sweep > WINDOW_S:
            self._sweep(now)
        q = self._hits.setdefault(key, deque())
        while q and now - q[0] >= WINDOW_S:
            q.popleft()
        if len(q) >= self._limit:
            return False
        q.append(now)
        return True

    def _sweep(self, now: float) -> None:
        for k in [k for k, q in self._hits.items() if not q or now - q[-1] >= WINDOW_S]:
            del self._hits[k]
        self._last_sweep = now
