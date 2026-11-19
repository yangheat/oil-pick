"""초기 스키마 (SPEC 5.1)

Revision ID: 0001
Revises:
"""
from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("CREATE EXTENSION IF NOT EXISTS postgis")
    op.execute(
        """
        CREATE TABLE stations (
          id text PRIMARY KEY,
          name text NOT NULL,
          brand text NOT NULL,
          address text,
          lon double precision NOT NULL,
          lat double precision NOT NULL,
          geom geometry(Point, 5179) NOT NULL,
          is_self boolean,
          has_carwash boolean,
          is_kpetro boolean,
          detail_fetched_at timestamptz,
          updated_at timestamptz NOT NULL
        )
        """
    )
    op.execute("CREATE INDEX ix_stations_geom ON stations USING gist (geom)")
    op.execute(
        """
        CREATE TABLE prices (
          station_id text NOT NULL REFERENCES stations(id),
          fuel text NOT NULL,
          price integer NOT NULL,
          fetched_at timestamptz NOT NULL,
          PRIMARY KEY (station_id, fuel)
        )
        """
    )
    op.execute(
        "CREATE TABLE api_quota (provider text, day date, count integer NOT NULL, "
        "PRIMARY KEY (provider, day))"
    )
    op.execute(
        "CREATE TABLE events (id bigserial PRIMARY KEY, install_id text, name text, "
        "props jsonb, created_at timestamptz)"
    )


def downgrade() -> None:
    for t in ("events", "api_quota", "prices", "stations"):
        op.execute(f"DROP TABLE IF EXISTS {t}")
