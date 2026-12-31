import json
import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import select
from starlette.exceptions import HTTPException as StarletteHTTPException

from .config import Settings, get_settings
from .database import Database
from .models import ErrorLog, PlatformProvider
from .platforms import PLATFORMS
from .queue import TaskQueue
from .rate_limit import RateLimitMiddleware
from .routers import analysis, auth, downloads, health, providers, subscriptions, users

logger = logging.getLogger("media_downloader_pro")


def _seed_providers(db: Database) -> None:
    session = db.session()
    try:
        existing = {row.key for row in session.scalars(select(PlatformProvider)).all()}
        for p in PLATFORMS:
            if p["key"] not in existing:
                session.add(PlatformProvider(
                    key=p["key"], name=p["name"], domains_json=json.dumps(p["domains"]),
                    capability=p["capability"], guidance=p["guidance"],
                ))
        session.commit()
    finally:
        session.close()


def _log_error(app: FastAPI, request: Request, status_code: int, message: str) -> None:
    try:
        session = app.state.db.session()
        try:
            session.add(ErrorLog(endpoint=request.url.path, method=request.method,
                                 status_code=status_code, message=message[:2000]))
            session.commit()
        finally:
            session.close()
    except Exception:  # error logging must never break the response
        logger.exception("Failed to write error_logs row")


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    app = FastAPI(
        title="Media Downloader Pro API",
        version="1.0.0",
        description="Backend for Media Downloader Pro. Downloads are supported only for "
                    "authorized direct media URLs; known platforms return official "
                    "share/export guidance (no DRM/auth/paywall bypass).",
    )
    app.state.settings = settings
    app.state.db = Database(settings.database_url)
    app.state.queue = TaskQueue(settings.redis_url)
    app.state.db.create_all()
    _seed_providers(app.state.db)

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.add_middleware(
        RateLimitMiddleware,
        max_requests=settings.rate_limit_requests,
        window_seconds=settings.rate_limit_window_seconds,
    )

    @app.exception_handler(StarletteHTTPException)
    async def http_exception_handler(request: Request, exc: StarletteHTTPException):
        if exc.status_code >= 400:
            _log_error(app, request, exc.status_code, str(exc.detail))
        return JSONResponse(status_code=exc.status_code, content={"detail": exc.detail})

    @app.exception_handler(RequestValidationError)
    async def validation_handler(request: Request, exc: RequestValidationError):
        _log_error(app, request, 422, str(exc.errors())[:2000])
        return JSONResponse(status_code=422, content={"detail": exc.errors()})

    @app.exception_handler(Exception)
    async def unhandled_handler(request: Request, exc: Exception):
        logger.exception("Unhandled error")
        _log_error(app, request, 500, f"{exc.__class__.__name__}: {exc}")
        return JSONResponse(status_code=500, content={"detail": "Internal server error"})

    for router in (health.router, auth.router, users.router, downloads.router,
                   analysis.router, providers.router, subscriptions.router):
        app.include_router(router)

    @app.get("/", tags=["health"])
    def root():
        return {"service": "Media Downloader Pro API", "docs": "/docs", "health": "/health"}

    return app


app = create_app()

if __name__ == "__main__":
    import uvicorn

    uvicorn.run("app.main:app", host="0.0.0.0", port=8000)
