from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=("../.env", ".env"), extra="ignore")

    database_url: str = "postgresql+asyncpg://oilpick:oilpick@localhost:5432/oilpick"
    database_ssl: bool = False  # 로컬 개발은 끄고, 원격 DB는 true
    opinet_api_key: str = ""
    kakao_rest_api_key: str = ""
    price_source: str = "general"
    ads_enabled: bool = False  # 오피넷 수익화 협의 전에는 꺼둔다(SPEC 2)
    purchase_enabled: bool = False
    run_scheduler: bool = True  # API 프로세스에서 매일 수집 스케줄을 돌린다


def get_settings() -> Settings:
    return Settings()
