from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.core.config import get_settings


def make_engine(url: str | None = None) -> AsyncEngine:
    st = get_settings()
    # asyncpg는 ssl 미지정 시 홈 디렉터리 인증서를 읽는다. 한글 사용자명 경로에서 실패하므로 끈다.
    connect_args = {} if st.database_ssl else {"ssl": False}
    return create_async_engine(
        url or st.database_url, pool_pre_ping=True, connect_args=connect_args
    )


def make_session_factory(engine: AsyncEngine) -> async_sessionmaker[AsyncSession]:
    return async_sessionmaker(engine, expire_on_commit=False)
