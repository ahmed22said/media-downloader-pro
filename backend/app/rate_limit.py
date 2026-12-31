"""Custom in-memory sliding-window rate limiter middleware.

Per-process only: with multiple uvicorn workers/instances each has its own
counters. For production at scale, replace with a Redis-backed limiter
(e.g. slowapi + Redis storage, or INCR/EXPIRE per key in Redis) — the
middleware interface (429 + Retry-After) stays the same.
"""
import time
from collections import defaultdict, deque

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.responses import JSONResponse


class RateLimitMiddleware(BaseHTTPMiddleware):
    def __init__(self, app, max_requests: int = 120, window_seconds: int = 60):
        super().__init__(app)
        self.max_requests = max_requests
        self.window_seconds = window_seconds
        self._hits: dict[str, deque] = defaultdict(deque)

    async def dispatch(self, request, call_next):
        if request.url.path in ("/health", "/docs", "/openapi.json", "/redoc"):
            return await call_next(request)
        client = request.client.host if request.client else "unknown"
        # Stricter bucket for auth endpoints is handled by same limiter keyed
        # per path group; keep it simple and predictable.
        key = f"{client}:{request.url.path.split('/')[1] if len(request.url.path.split('/')) > 1 else ''}"
        now = time.monotonic()
        bucket = self._hits[key]
        while bucket and bucket[0] <= now - self.window_seconds:
            bucket.popleft()
        if len(bucket) >= self.max_requests:
            retry_after = max(1, int(self.window_seconds - (now - bucket[0])))
            return JSONResponse(
                status_code=429,
                content={"detail": "Rate limit exceeded. Try again later."},
                headers={"Retry-After": str(retry_after)},
            )
        bucket.append(now)
        return await call_next(request)
