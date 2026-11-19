"""DB 엔진 설정."""
from sqlalchemy.exc import DBAPIError

from app.core.db import make_engine


def test_engine_hides_sql_parameters_in_errors():
    # 경로 WKT·좌표가 DB 오류 메시지(→ traceback 로그)에 실리지 않아야 한다(SPEC 4).
    engine = make_engine("postgresql+asyncpg://u:p@localhost:1/x")
    assert engine.sync_engine.hide_parameters is True
    err = DBAPIError.instance("SELECT :lat", {"lat": 37.123456}, Exception("boom"), Exception,
                              hide_parameters=engine.sync_engine.hide_parameters)
    assert "37.123456" not in str(err)
