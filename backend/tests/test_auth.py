def test_register_login_me_flow(client):
    r = client.post("/auth/register", json={"email": "A@Example.com", "password": "secret-password-1", "display_name": "Ahmed"})
    assert r.status_code == 201
    assert r.json()["email"] == "a@example.com"
    assert "password" not in r.text

    r = client.post("/auth/login", json={"email": "a@example.com", "password": "secret-password-1"})
    assert r.status_code == 200
    token = r.json()["access_token"]
    assert r.json()["token_type"] == "bearer"

    r = client.get("/auth/me", headers={"Authorization": f"Bearer {token}"})
    assert r.status_code == 200
    assert r.json()["display_name"] == "Ahmed"


def test_register_duplicate_email_conflict(client):
    body = {"email": "dup@example.com", "password": "secret-password-1"}
    assert client.post("/auth/register", json=body).status_code == 201
    assert client.post("/auth/register", json=body).status_code == 409


def test_login_wrong_password_and_unknown_user_same_error(client):
    client.post("/auth/register", json={"email": "u@example.com", "password": "secret-password-1"})
    r1 = client.post("/auth/login", json={"email": "u@example.com", "password": "wrong-password"})
    r2 = client.post("/auth/login", json={"email": "nobody@example.com", "password": "wrong-password"})
    assert r1.status_code == r2.status_code == 401
    assert r1.json() == r2.json()


def test_short_password_rejected(client):
    r = client.post("/auth/register", json={"email": "s@example.com", "password": "short"})
    assert r.status_code == 422


def test_me_requires_token(client):
    assert client.get("/auth/me").status_code == 401
    assert client.get("/auth/me", headers={"Authorization": "Bearer garbage"}).status_code == 401


def test_password_stored_hashed_not_plaintext(client, tmp_path):
    client.post("/auth/register", json={"email": "h@example.com", "password": "secret-password-1"})
    import sqlite3

    conn = sqlite3.connect(tmp_path / "test.db")
    (stored,) = conn.execute("SELECT password_hash FROM users WHERE email='h@example.com'").fetchone()
    assert stored.startswith("pbkdf2_sha256$")
    assert "secret-password-1" not in stored


def test_settings_roundtrip(client, auth_headers):
    r = client.get("/users/me/settings", headers=auth_headers)
    assert r.status_code == 200
    assert r.json()["language"] == "ar"
    r = client.put("/users/me/settings", headers=auth_headers, json={"language": "en", "wifi_only": True})
    assert r.status_code == 200
    assert r.json()["language"] == "en"
    assert r.json()["wifi_only"] is True
    r = client.put("/users/me/settings", headers=auth_headers, json={"language": "fr"})
    assert r.status_code == 422
