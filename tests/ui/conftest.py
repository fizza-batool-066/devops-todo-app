import os

import pytest

BASE_URL = os.environ.get("BASE_URL", "http://frontend:8080")
USER = os.environ["APP_USER"]
PASSWORD = os.environ["APP_PASSWORD"]
SHOTS = os.environ.get("SHOTS", "/results")


@pytest.fixture(scope="session")
def app_url():
    return BASE_URL
