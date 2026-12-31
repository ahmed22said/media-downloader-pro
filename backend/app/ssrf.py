"""SSRF protection for URL analysis.

Rules:
- Only http/https.
- Hostname required; credentials in URL rejected.
- localhost / *.local / *.internal names rejected.
- Literal IPs and every DNS-resolved address must be globally routable:
  private, loopback, link-local, multicast, reserved and unspecified
  addresses are blocked (covers cloud metadata 169.254.169.254 etc.).
- Redirects are followed manually (max 3) and each hop is re-validated,
  so a public URL cannot redirect the probe to a private address.

Residual risk (documented): DNS rebinding between validation and connect
(TOCTOU). Mitigate in production with an egress proxy/firewall that blocks
private ranges, or pin the validated IP when connecting.
"""
import ipaddress
import socket
from urllib.parse import urlparse

BLOCKED_SUFFIXES = (".local", ".internal", ".localhost", ".home", ".lan", ".corp")
BLOCKED_NAMES = {"localhost"}


class SSRFError(ValueError):
    pass


def _check_ip(ip_str: str) -> None:
    try:
        ip = ipaddress.ip_address(ip_str)
    except ValueError:
        raise SSRFError(f"Invalid IP address: {ip_str}")
    # Unwrap IPv4-mapped IPv6 so ::ffff:127.0.0.1 cannot slip through.
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped
    if (
        ip.is_private
        or ip.is_loopback
        or ip.is_link_local
        or ip.is_multicast
        or ip.is_reserved
        or ip.is_unspecified
        or not ip.is_global
    ):
        raise SSRFError(f"Blocked non-public IP address: {ip_str}")


def parse_and_check_basic(url: str) -> str:
    """Validate scheme/host/literal-IP without DNS. Returns hostname."""
    parsed = urlparse(url)
    if parsed.scheme not in ("http", "https"):
        raise SSRFError("Only http and https URLs are allowed")
    if parsed.username or parsed.password:
        raise SSRFError("URLs with embedded credentials are not allowed")
    host = (parsed.hostname or "").lower().rstrip(".")
    if not host:
        raise SSRFError("URL must contain a hostname")
    if host in BLOCKED_NAMES or host.endswith(BLOCKED_SUFFIXES):
        raise SSRFError(f"Blocked hostname: {host}")
    # Literal IP? Check it directly (no DNS needed).
    try:
        ipaddress.ip_address(host)
    except ValueError:
        pass
    else:
        _check_ip(host)
    return host


def validate_url(url: str, resolve_dns: bool = True) -> str:
    """Full validation incl. DNS resolution. Returns hostname."""
    host = parse_and_check_basic(url)
    if not resolve_dns:
        return host
    # If host was a literal IP it was already checked above.
    try:
        ipaddress.ip_address(host)
        return host
    except ValueError:
        pass
    try:
        infos = socket.getaddrinfo(host, None)
    except socket.gaierror as exc:
        raise SSRFError(f"Could not resolve hostname: {host}") from exc
    if not infos:
        raise SSRFError(f"Could not resolve hostname: {host}")
    for info in infos:
        _check_ip(info[4][0])
    return host
