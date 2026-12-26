import pytest
from pydantic import ValidationError

from lichess_churn.config import Settings


@pytest.fixture(autouse=True)
def clean_env(monkeypatch, tmp_path):
    """Isolate tests from the developer's own environment and .env file."""
    for name in ("GCP_PROJECT", "GCP_REGION", "SAMPLE_PERCENT"):
        monkeypatch.delenv(f"LICHESS_CHURN_{name}", raising=False)
    monkeypatch.chdir(tmp_path)


def test_reads_values_from_environment(monkeypatch):
    monkeypatch.setenv("LICHESS_CHURN_GCP_PROJECT", "test-project")
    monkeypatch.setenv("LICHESS_CHURN_SAMPLE_PERCENT", "5")

    settings = Settings()

    assert settings.gcp_project == "test-project"
    assert settings.gcp_region == "us-central1"
    assert settings.sample_percent == 5


def test_project_is_required():
    with pytest.raises(ValidationError):
        Settings()


@pytest.mark.parametrize("percent", [0, 101])
def test_rejects_sample_percent_out_of_range(percent):
    with pytest.raises(ValidationError):
        Settings(gcp_project="test-project", sample_percent=percent)
