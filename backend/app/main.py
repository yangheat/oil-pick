"""FastAPI 앱. 실행: `python -m uvicorn app.main:app` (backend/에서)."""
import logging
from contextlib import asynccontextmanager
from datetime import UTC, datetime

import httpx
from fastapi import FastAPI

from app.adapters.kakao import KakaoPlaceSearch, KakaoRouteProvider
from app.api.errors import install_error_handlers
from app.api.ratelimit import RateLimiter
from app.api.v1 import health_router, router
from app.core.config import Settings, get_settings
from app.core.db import make_engine, make_session_factory
from app.core.quota import PgQuota
from app.domain.repo import PgStationRepo

log = logging.getLogger(__name__)


class StripQueryFilter(logging.Filter):
    """uvicorn 접근 로그에서 쿼리 문자열(좌표·검색어)과 클라이언트 주소를 지운다(SPEC 4)."""

    def filter(self, record: logging.LogRecord) -> bool:
        args = record.args
        if isinstance(args, tuple) and len(args) == 5:
            _client, method, path, ver, status = args
            record.args = ("-", method, str(path).split("?", 1)[0], ver, status)
        return True


def configure_logging() -> None:
    logging.getLogger("httpx").setLevel(logging.WARNING)  # 요청 URL에 키·좌표가 있다
    access = logging.getLogger("uvicorn.access")
    if not any(isinstance(f, StripQueryFilter) for f in access.filters):
        access.addFilter(StripQueryFilter())


def create_app(
    settings: Settings | None = None,
    *,
    sessions=None,
    repo=None,
    route_provider=None,
    place_provider=None,
    clock=None,
) -> FastAPI:
    """의존성을 넘기지 않으면 lifespan에서 실제 구현을 만든다(테스트는 가짜를 넘긴다)."""
    settings = settings or get_settings()

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        configure_logging()
        engine = client = sched = None
        st = app.state
        if st.sessions is None:
            engine = make_engine()
            st.sessions = make_session_factory(engine)
        if st.repo is None:
            st.repo = PgStationRepo(st.sessions)
        if st.router is None or st.places is None:
            client = httpx.AsyncClient(timeout=5.0)
            quota = PgQuota(st.sessions)
            st.router = st.router or KakaoRouteProvider(settings.kakao_rest_api_key, quota, client)
            st.places = st.places or KakaoPlaceSearch(settings.kakao_rest_api_key, quota, client)
        if settings.run_scheduler and engine is not None:
            from app.adapters.opinet import OpinetPriceSource
            from app.jobs.scheduler import build_scheduler

            source = OpinetPriceSource(settings.opinet_api_key, PgQuota(st.sessions))
            sched = build_scheduler(source, st.sessions)
            sched.start()
        try:
            yield
        finally:
            if sched is not None:
                sched.shutdown(wait=False)
            if client is not None:
                await client.aclose()
            if engine is not None:
                await engine.dispose()

    app = FastAPI(title="OilPick", lifespan=lifespan)
    app.state.settings = settings
    app.state.sessions = sessions
    app.state.repo = repo
    app.state.router = route_provider
    app.state.places = place_provider
    app.state.limiter = RateLimiter()
    app.state.clock = clock or (lambda: datetime.now(UTC))
    install_error_handlers(app)
    app.include_router(router)
    app.include_router(health_router)
    return app


app = create_app()
