import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app


def make_client(tmp_path, **overrides) -> TestClient:
    settings = Settings(
        database_url=f"sqlite:///{tmp_path}/test.db",
        jwt_secret="test-secret-at-least-32-bytes-long!!",
        rate_limit_requests=overrides.pop("rate_limit_requests", 1000),
        rate_limit_window_seconds=60,
        google_play_service_account_json=None,
        google_play_package_name=None,
        redis_url=None,
        **overrides,
    )
    return TestClient(create_app(settings))


@pytest.fixture()
def client(tmp_path):
    return make_client(tmp_path)


@pytest.fixture()
def auth_headers(client):
    r = client.post("/auth/register", json={"email": "ahmed@example.com", "password": "secret-password-1"})
    assert r.status_code == 201, r.text
    r = client.post("/auth/login", json={"email": "ahmed@example.com", "password": "secret-password-1"})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}
