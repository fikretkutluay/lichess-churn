"""Application settings, read from environment variables or a local .env file."""

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_prefix="LICHESS_CHURN_",
        env_file=".env",
        extra="ignore",
    )

    gcp_project: str
    gcp_region: str = "us-central1"
    # Share of players kept by the deterministic sampler, in whole percent.
    sample_percent: int = Field(default=1, ge=1, le=100)
