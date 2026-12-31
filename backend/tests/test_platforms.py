import pytest

from app.platforms import detect_platform, looks_like_direct_media

CASES = [
    ("https://www.tiktok.com/@user/video/123", "tiktok"),
    ("https://vm.tiktok.com/abc/", "tiktok"),
    ("https://www.instagram.com/reel/abc/", "instagram"),
    ("https://www.facebook.com/watch/?v=1", "facebook"),
    ("https://fb.watch/abc/", "facebook"),
    ("https://www.youtube.com/watch?v=abc", "youtube"),
    ("https://youtu.be/abc", "youtube"),
    ("https://x.com/user/status/1", "x_twitter"),
    ("https://twitter.com/user/status/1", "x_twitter"),
    ("https://www.pinterest.com/pin/1/", "pinterest"),
    ("https://www.reddit.com/r/videos/comments/1/", "reddit"),
    ("https://vimeo.com/123", "vimeo"),
    ("https://www.dailymotion.com/video/x1", "dailymotion"),
    ("https://www.twitch.tv/videos/1", "twitch"),
    ("https://soundcloud.com/artist/track", "soundcloud"),
    ("https://t.me/channel/1", "telegram"),
    ("https://www.threads.net/@user/post/1", "threads"),
]


@pytest.mark.parametrize("url,key", CASES)
def test_platform_detection(url, key):
    platform = detect_platform(url)
    assert platform is not None
    assert platform["key"] == key
    assert platform["capability"] == "official_export_only"


def test_lookalike_domain_not_detected():
    assert detect_platform("https://youtube.com.evil.example/watch?v=1") is None
    assert detect_platform("https://notyoutube.com/watch?v=1") is None


def test_direct_media_detection():
    assert looks_like_direct_media("https://example.com/movie.mp4?token=1")
    assert looks_like_direct_media("https://example.com/song.mp3")
    assert not looks_like_direct_media("https://example.com/page.html")


def test_analyze_platform_returns_honest_limitation(client, auth_headers):
    r = client.post("/analyze", headers=auth_headers, json={"url": "https://www.youtube.com/watch?v=abc"})
    assert r.status_code == 200
    body = r.json()
    assert body["platform"] == "youtube"
    assert body["downloadable"] is False
    assert body["capability"] == "official_export_only"
    assert body["guidance"]  # official export guidance present


def test_create_task_for_platform_refused_with_guidance(client, auth_headers):
    r = client.post("/download-tasks", headers=auth_headers, json={"url": "https://www.tiktok.com/@u/video/1"})
    assert r.status_code == 422
    assert "TikTok" in r.json()["detail"]


def test_providers_list(client):
    r = client.get("/platform-providers")
    assert r.status_code == 200
    keys = {p["key"] for p in r.json()}
    assert {"tiktok", "instagram", "facebook", "youtube", "x_twitter", "pinterest",
            "reddit", "vimeo", "dailymotion", "twitch", "soundcloud",
            "telegram", "threads"} <= keys


def test_task_crud_and_history(client, auth_headers):
    r = client.post("/download-tasks", headers=auth_headers,
                    json={"url": "https://cdn.example.com/movie.mp4", "title": "Movie"})
    assert r.status_code == 201, r.text
    task_id = r.json()["id"]
    assert r.json()["status"] == "queued"

    r = client.get("/download-tasks", headers=auth_headers)
    assert [t["id"] for t in r.json()] == [task_id]

    r = client.patch(f"/download-tasks/{task_id}", headers=auth_headers, json={"status": "completed"})
    assert r.status_code == 200
    assert r.json()["status"] == "completed"

    r = client.get("/download-history", headers=auth_headers)
    assert len(r.json()) == 1
    assert r.json()[0]["status"] == "completed"

    assert client.delete(f"/download-tasks/{task_id}", headers=auth_headers).status_code == 204
    assert client.get(f"/download-tasks/{task_id}", headers=auth_headers).status_code == 404
