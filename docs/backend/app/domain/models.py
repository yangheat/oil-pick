"""SPEC 5.1 스키마."""
from datetime import date, datetime

from geoalchemy2 import Geometry
from sqlalchemy import (
    BigInteger,
    Boolean,
    Date,
    DateTime,
    Double,
    ForeignKey,
    Index,
    Integer,
    Text,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column


class Base(DeclarativeBase):
    pass


class Station(Base):
    __tablename__ = "stations"

    id: Mapped[str] = mapped_column(Text, primary_key=True)  # 오피넷 UNI_ID
    name: Mapped[str] = mapped_column(Text, nullable=False)
    brand: Mapped[str] = mapped_column(Text, nullable=False)
    address: Mapped[str | None] = mapped_column(Text)
    lon: Mapped[float] = mapped_column(Double, nullable=False)
    lat: Mapped[float] = mapped_column(Double, nullable=False)
    geom = mapped_column(Geometry("POINT", srid=5179, spatial_index=False), nullable=False)
    is_self: Mapped[bool | None] = mapped_column(Boolean)
    has_carwash: Mapped[bool | None] = mapped_column(Boolean)
    is_kpetro: Mapped[bool | None] = mapped_column(Boolean)
    detail_fetched_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)

    __table_args__ = (Index("ix_stations_geom", "geom", postgresql_using="gist"),)


class Price(Base):
    __tablename__ = "prices"

    station_id: Mapped[str] = mapped_column(ForeignKey("stations.id"), primary_key=True)
    fuel: Mapped[str] = mapped_column(Text, primary_key=True)  # gasoline|diesel|premium|lpg
    price: Mapped[int] = mapped_column(Integer, nullable=False)  # 원/L
    fetched_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)


class ApiQuota(Base):
    __tablename__ = "api_quota"

    provider: Mapped[str] = mapped_column(Text, primary_key=True)
    day: Mapped[date] = mapped_column(Date, primary_key=True)
    count: Mapped[int] = mapped_column(Integer, nullable=False)


class Event(Base):
    __tablename__ = "events"

    id: Mapped[int] = mapped_column(BigInteger, primary_key=True, autoincrement=True)
    install_id: Mapped[str | None] = mapped_column(Text)
    name: Mapped[str | None] = mapped_column(Text)
    props = mapped_column(JSONB)
    created_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
