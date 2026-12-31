"""URL analysis service: platform detection + direct-media HEAD probe."""
from urllib.parse import urljoin

import httpx

from .platforms import detect_platform, looks_like_direct_media
from .ssrf import SSRFError, parse_and_check_basic, validate_url

MEDIA_CONTENT_PREFIXES = ("video/", "audio/", "image/")
MEDIA_CONTENT_TYPES = {"application/pdf", "application/octet-stream"}


def analyze_url(url: str, timeout_seconds: float, max_content_length: int) -> dict:
    """Raises SSRFError for blocked URLs. Never fakes a downloadable result."""
    url = url.strip()
    parse_and_check_basic(url)  # scheme/host/literal-IP checks, no DNS yet

    platform = detect_platform(url)
    if platform is not None:
        # No server-side fetch of platform pages: no scraping, no extraction.
        return {
            "url": url,
            "platform": platform["key"],
            "platform_name": platform["name"],
            "capability": platform["capability"],
            "downloadable": False,
            "guidance": platform["guidance"],
        }

    # Unknown host: full SSRF validation (DNS) before any request.
    validate_url(url)
    probe = _head_probe(url, timeout_seconds)

    content_type = (probe.get("content_type") or "").split(";")[0].strip().lower() or None
    content_length = probe.get("content_length")
    is_media = (
        (content_type and (content_type.startswith(MEDIA_CONTENT_PREFIXES) or content_type in MEDIA_CONTENT_TYPES))
        or looks_like_direct_media(probe.get("final_url") or url)
    )
    if content_length is not None and content_length > max_content_length:
        return {
            "url": url, "platform": "direct", "platform_name": None,
            "capability": "blocked", "downloadable": False,
            "guidance": f"File is larger than the {max_content_length} byte limit.",
            "content_type": content_type, "content_length": content_length,
            "final_url": probe.get("final_url"),
        }
    if is_media:
        return {
            "url": url, "platform": "direct", "platform_name": None,
            "capability": "direct_download_available", "downloadable": True,
            "guidance": "Direct media URL. Download only content you own or have rights/license to download.",
            "content_type": content_type, "content_length": content_length,
            "final_url": probe.get("final_url"),
        }
    return {
        "url": url, "platform": "unknown", "platform_name": None,
        "capability": "unknown", "downloadable": False,
        "guidance": "This does not look like a direct media file. If it is a web page, "
                    "open it in the originating app and use its official share/export features.",
        "content_type": content_type, "content_length": content_length,
        "final_url": probe.get("final_url"),
    }


def _head_probe(url: str, timeout_seconds: float, max_redirects: int = 3) -> dict:
    """HEAD request, manually following redirects with SSRF re-validation."""
    current = url
    headers = {"User-Agent": "MediaDownloaderPro/1.0 (+url-analysis)"}
    with httpx.Client(timeout=timeout_seconds, follow_redirects=False) as client:
        for _ in range(max_redirects + 1):
            validate_url(current)  # re-validate every hop
            try:
                resp = client.head(current, headers=headers)
                if resp.status_code in (405, 501):  # HEAD unsupported: tiny range GET
                    resp = client.get(current, headers={**headers, "Range": "bytes=0-0"})
            except httpx.HTTPError as exc:
                raise SSRFError(f"Could not reach URL: {exc.__class__.__name__}") from exc
            if resp.status_code in (301, 302, 303, 307, 308) and resp.headers.get("location"):
                current = urljoin(current, resp.headers["location"])
                continue
            length = resp.headers.get("content-length")
            return {
                "status_code": resp.status_code,
                "content_type": resp.headers.get("content-type"),
                "content_length": int(length) if length and length.isdigit() else None,
                "final_url": current,
            }
    raise SSRFError("Too many redirects")
