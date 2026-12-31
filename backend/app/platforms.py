"""Platform detection + honest capability reporting.

IMPORTANT POLICY: This backend does NOT scrape or extract media from
platforms in ways that bypass DRM, authentication, paywalls, or private-
account restrictions, and does not circumvent platform terms. For known
platforms it reports the limitation and points to the platform's official
share / save / export features. Authorized downloading is supported only
for direct media URLs the user has the right to download (e.g. their own
files, public-domain / openly-licensed files, or a direct link a service
provides for download).
"""
from urllib.parse import urlparse

# capability values:
#  - "direct_download_available": direct media URL, client may download it
#  - "official_export_only": use the platform's own save/share/export feature
#  - "unknown": not a known platform and not obviously a media file

_PLATFORMS = [
    ("tiktok", "TikTok", ["tiktok.com", "vm.tiktok.com", "vt.tiktok.com"],
     "Use TikTok's in-app Save / Share options where the creator has enabled downloads."),
    ("instagram", "Instagram", ["instagram.com", "instagr.am"],
     "Use Instagram's Save/Share, or download your own content via Accounts Centre > Download your information."),
    ("facebook", "Facebook", ["facebook.com", "fb.watch", "fb.com"],
     "Use Facebook's Save/Share, or Download your information in Settings for your own content."),
    ("youtube", "YouTube", ["youtube.com", "youtu.be", "music.youtube.com"],
     "Use YouTube Premium offline downloads in the official app, or YouTube Studio / Google Takeout for your own videos."),
    ("x_twitter", "X (Twitter)", ["x.com", "twitter.com", "t.co"],
     "Use X's Share / bookmark features, or request your archive in Settings for your own content."),
    ("pinterest", "Pinterest", ["pinterest.com", "pin.it"],
     "Use Pinterest's Save feature; download only content you own or that is openly licensed, from its original source."),
    ("reddit", "Reddit", ["reddit.com", "redd.it"],
     "Use Reddit's Save/Share; for your own posts use Reddit's data request / export."),
    ("vimeo", "Vimeo", ["vimeo.com"],
     "Download is available only where the video owner enabled it on Vimeo (Download button on the video page)."),
    ("dailymotion", "Dailymotion", ["dailymotion.com", "dai.ly"],
     "Use Dailymotion's official app/share features; download only your own uploads via your account."),
    ("twitch", "Twitch", ["twitch.tv"],
     "Channel owners can download their own VODs/clips from the Creator Dashboard; viewers should use Clips/Share."),
    ("soundcloud", "SoundCloud", ["soundcloud.com"],
     "Download is available only where the artist enabled a Download button on SoundCloud."),
    ("telegram", "Telegram", ["t.me", "telegram.org", "telegram.me"],
     "Use Telegram's in-app Save to Saved Messages / download for files shared with you in chats you belong to."),
    ("threads", "Threads", ["threads.net", "threads.com"],
     "Use Threads' Share/Save features, or Download your information via Accounts Centre for your own content."),
]

PLATFORMS = [
    {
        "key": key,
        "name": name,
        "domains": domains,
        "capability": "official_export_only",
        "guidance": guidance,
    }
    for key, name, domains, guidance in _PLATFORMS
]

MEDIA_EXTENSIONS = {
    ".mp4", ".webm", ".mov", ".mkv", ".avi", ".m4v",
    ".mp3", ".m4a", ".wav", ".ogg", ".flac", ".aac",
    ".jpg", ".jpeg", ".png", ".gif", ".webp",
    ".pdf",
}


def detect_platform(url: str) -> dict | None:
    """Return the platform dict if the URL host matches a known platform."""
    host = (urlparse(url).hostname or "").lower().rstrip(".")
    if not host:
        return None
    for platform in PLATFORMS:
        for domain in platform["domains"]:
            if host == domain or host.endswith("." + domain):
                return platform
    return None


def looks_like_direct_media(url: str) -> bool:
    path = urlparse(url).path.lower()
    return any(path.endswith(ext) for ext in MEDIA_EXTENSIONS)
