"""Download-task queue abstraction (Redis-optional).

Design:
- If REDIS_URL is set and the `redis` package is installed, task ids are
  pushed to a Redis list (`media_downloader:tasks`) for a separate worker
  process to consume (BRPOP). This is the production path: API instances
  stay stateless and workers scale independently.
- Otherwise an in-process queue.Queue fallback is used. It is suitable for
  local dev / single-instance deployments only: queued work is lost on
  restart and not shared between instances.

Note: the backend coordinates/records tasks; the Android client performs
the actual download of an authorized direct-media URL on-device (saves
bandwidth and keeps files where the user wants them). A worker, if added,
should only probe metadata — it must apply the same SSRF rules (app.ssrf).
"""
import queue as queue_module


class TaskQueue:
    def __init__(self, redis_url: str | None = None):
        self._redis = None
        self.backend = "in-process"
        self._local: queue_module.Queue = queue_module.Queue()
        if redis_url:
            try:
                import redis  # optional dependency

                self._redis = redis.Redis.from_url(redis_url, socket_connect_timeout=2)
                self._redis.ping()
                self.backend = "redis"
            except Exception:
                # Fall back rather than crash; health endpoint reports backend.
                self._redis = None
                self.backend = "in-process (redis unavailable)"

    def enqueue(self, task_id: str) -> str:
        if self._redis is not None:
            self._redis.rpush("media_downloader:tasks", task_id)
        else:
            self._local.put(task_id)
        return self.backend

    def size(self) -> int:
        if self._redis is not None:
            try:
                return int(self._redis.llen("media_downloader:tasks"))
            except Exception:
                return -1
        return self._local.qsize()
