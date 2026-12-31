import pytest

from app.ssrf import SSRFError, parse_and_check_basic, validate_url

PRIVATE_URLS = [
    "http://127.0.0.1/admin",
    "http://127.0.0.1:8000/video.mp4",
    "http://10.0.0.5/video.mp4",
    "http://192.168.1.1/video.mp4",
    "http://172.16.0.1/video.mp4",
    "http://169.254.169.254/latest/meta-data/",  # cloud metadata
    "http://[::1]/video.mp4",
    "http://[::ffff:127.0.0.1]/video.mp4",  # IPv4-mapped loopback
    "http://localhost/video.mp4",
    "http://foo.local/video.mp4",
    "http://service.internal/video.mp4",
]


@pytest.mark.parametrize("url", PRIVATE_URLS)
def test_private_and_loopback_blocked(url):
    with pytest.raises(SSRFError):
        validate_url(url)


@pytest.mark.parametrize("url", ["ftp://example.com/file.mp4", "file:///etc/passwd", "gopher://example.com/"])
def test_non_http_schemes_blocked(url):
    with pytest.raises(SSRFError):
        parse_and_check_basic(url)


def test_credentials_in_url_blocked():
    with pytest.raises(SSRFError):
        parse_and_check_basic("https://user:pass@example.com/video.mp4")


def test_public_literal_ip_allowed_by_basic_check():
    # 8.8.8.8 is globally routable; basic check must not raise (no network).
    assert parse_and_check_basic("https://8.8.8.8/video.mp4") == "8.8.8.8"


def test_analyze_endpoint_blocks_private_ip(client, auth_headers):
    r = client.post("/analyze", headers=auth_headers, json={"url": "http://127.0.0.1:8000/video.mp4"})
    assert r.status_code == 422
    r = client.post("/analyze", headers=auth_headers, json={"url": "http://169.254.169.254/latest/meta-data/"})
    assert r.status_code == 422


def test_create_task_blocks_private_ip(client, auth_headers):
    r = client.post("/download-tasks", headers=auth_headers, json={"url": "http://192.168.0.10/movie.mp4"})
    assert r.status_code == 422
