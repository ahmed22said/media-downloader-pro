from conftest import make_client


def test_rate_limit_returns_429(tmp_path):
    client = make_client(tmp_path, rate_limit_requests=3)
    statuses = [
        client.post("/auth/login", json={"email": "x@example.com", "password": "whatever-123"}).status_code
        for _ in range(5)
    ]
    assert statuses[:3] == [401, 401, 401]
    assert 429 in statuses[3:]


def test_health_not_rate_limited_and_ok(client):
    for _ in range(5):
        r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"
    assert r.json()["queue_backend"].startswith("in-process")


def test_subscription_verify_not_configured_returns_501(client, auth_headers):
    r = client.post(
        "/subscriptions/verify",
        headers=auth_headers,
        json={"product_id": "premium_monthly", "purchase_token": "fake-token"},
    )
    assert r.status_code == 501
    assert "not configured" in r.json()["detail"]
    # And no fake subscription was created.
    r = client.get("/subscriptions/me", headers=auth_headers)
    assert r.status_code == 200
    assert r.json() == []


def test_subscription_verify_requires_auth(client):
    r = client.post("/subscriptions/verify", json={"product_id": "p", "purchase_token": "t"})
    assert r.status_code == 401
