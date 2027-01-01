#!/usr/bin/env python3
"""Generate crawlable static product pages for the Kwasman Links web build.

Flutter web renders listings onto a canvas, so Googlebot sees an empty shell:
no per-product URL, no title, no description, no structured data. This script
reads the public `cars` collection from Firestore and writes one plain HTML
page per listing into build/web/p/, plus a sitemap.xml and robots.txt.

Each page is a real, indexable document with schema.org Product JSON-LD and
Open Graph tags, and links back into the Flutter app. The app itself is
untouched — these pages exist purely so search engines have something to rank.

Usage:
    python3 tools/gen_product_pages.py --out build/web --site https://kwasmanlink.web.app

Requires GOOGLE_APPLICATION_CREDENTIALS (a service account with Firestore read)
or an already-authenticated gcloud session.
"""

from __future__ import annotations

import argparse
import html
import json
import os
import sys
import urllib.parse
import urllib.request
from pathlib import Path

PROJECT_ID = "kwasmanlink"
COLLECTION = "cars"
SITE_NAME = "Kwasman Links Ventures"
BRAND_COLOR = "#F97316"
BG_COLOR = "#0F172A"
# The shop prices in Ghanaian cedis (Car.formatPriceMinor emits "GHS ...").
# This was KES, which told Google every listing was priced in Kenyan shillings.
CURRENCY = "GHS"


def fetch_listings(project_id: str) -> list[dict]:
    """Read every document in the `cars` collection via the REST API.

    Uses the service account's access token so we do not need the
    google-cloud-firestore package on the runner.
    """
    token = os.environ.get("FIREBASE_ACCESS_TOKEN")
    if not token:
        token = _token_from_service_account()
    if not token:
        token = _token_from_gcloud()
    if not token:
        raise SystemExit(
            "No access token. Set FIREBASE_ACCESS_TOKEN, point "
            "GOOGLE_APPLICATION_CREDENTIALS at a service-account key, or "
            "authenticate gcloud."
        )

    # Page through the whole collection. A single pageSize=300 request silently
    # truncates once the shop passes 300 listings, and the missing products
    # simply never get a page — no error, just invisible inventory.
    out: list[dict] = []
    page_token: str | None = None
    while True:
        url = (
            f"https://firestore.googleapis.com/v1/projects/{project_id}"
            f"/databases/(default)/documents/{COLLECTION}?pageSize=300"
        )
        if page_token:
            url += "&pageToken=" + urllib.parse.quote(page_token)
        req = urllib.request.Request(
            url, headers={"Authorization": f"Bearer {token}"}
        )
        with urllib.request.urlopen(req, timeout=60) as resp:
            payload = json.load(resp)

        for doc in payload.get("documents", []):
            fields = doc.get("fields", {})
            listing = {k: _decode(v) for k, v in fields.items()}
            listing["id"] = doc["name"].rsplit("/", 1)[-1]
            out.append(listing)

        page_token = payload.get("nextPageToken")
        if not page_token:
            break
    return out


def _token_from_service_account() -> str | None:
    """Mint an OAuth2 access token from GOOGLE_APPLICATION_CREDENTIALS.

    `gcloud auth print-access-token` only reads gcloud's own credential store,
    which is empty on a fresh CI runner — it ignores
    GOOGLE_APPLICATION_CREDENTIALS entirely. So we do the JWT-bearer exchange
    ourselves: sign a claim with the service account's private key, trade it
    for an access token. No google-auth package needed on the runner.
    """
    path = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
    if not path or not os.path.exists(path):
        return None

    try:
        import base64
        import time

        with open(path, "r", encoding="utf-8") as fh:
            creds = json.load(fh)

        client_email = creds.get("client_email")
        private_key = creds.get("private_key")
        token_uri = creds.get("token_uri") or "https://oauth2.googleapis.com/token"
        if not client_email or not private_key:
            return None

        now = int(time.time())
        header = {"alg": "RS256", "typ": "JWT"}
        claim = {
            "iss": client_email,
            "scope": "https://www.googleapis.com/auth/datastore",
            "aud": token_uri,
            "iat": now,
            "exp": now + 3600,
        }

        def _b64(raw: bytes) -> str:
            return base64.urlsafe_b64encode(raw).rstrip(b"=").decode("ascii")

        signing_input = (
            _b64(json.dumps(header, separators=(",", ":")).encode())
            + "."
            + _b64(json.dumps(claim, separators=(",", ":")).encode())
        )

        # Sign with the service account's RSA key. `cryptography` is present on
        # GitHub runners; fall back to openssl if it is not.
        try:
            from cryptography.hazmat.primitives import hashes, serialization
            from cryptography.hazmat.primitives.asymmetric import padding

            key = serialization.load_pem_private_key(
                private_key.encode(), password=None
            )
            signature = key.sign(
                signing_input.encode(), padding.PKCS1v15(), hashes.SHA256()
            )
        except ImportError:
            import subprocess
            import tempfile

            with tempfile.NamedTemporaryFile("w", suffix=".pem", delete=False) as kf:
                kf.write(private_key)
                key_path = kf.name
            try:
                signature = subprocess.check_output(
                    ["openssl", "dgst", "-sha256", "-sign", key_path],
                    input=signing_input.encode(),
                    timeout=60,
                )
            finally:
                os.unlink(key_path)

        assertion = signing_input + "." + _b64(signature)

        body = urllib.parse.urlencode(
            {
                "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                "assertion": assertion,
            }
        ).encode()
        req = urllib.request.Request(
            token_uri,
            data=body,
            headers={"Content-Type": "application/x-www-form-urlencoded"},
        )
        with urllib.request.urlopen(req, timeout=60) as resp:
            return json.load(resp).get("access_token")
    except Exception as exc:  # noqa: BLE001 - fall through to other methods
        print(f"Service-account token exchange failed: {exc}", file=sys.stderr)
        return None


def _token_from_gcloud() -> str | None:
    import subprocess

    try:
        return subprocess.check_output(
            ["gcloud", "auth", "print-access-token"], text=True, timeout=60
        ).strip()
    except Exception:
        return None


def _decode(value: dict):
    """Unwrap a Firestore REST value into a plain Python value."""
    if "stringValue" in value:
        return value["stringValue"]
    if "integerValue" in value:
        return int(value["integerValue"])
    if "doubleValue" in value:
        return float(value["doubleValue"])
    if "booleanValue" in value:
        return value["booleanValue"]
    if "arrayValue" in value:
        return [_decode(v) for v in value["arrayValue"].get("values", [])]
    if "mapValue" in value:
        return {k: _decode(v) for k, v in value["mapValue"].get("fields", {}).items()}
    if "nullValue" in value:
        return None
    return None


def esc(text) -> str:
    return html.escape(str(text or ""), quote=True)


def page_html(listing: dict, site: str) -> str:
    name = listing.get("name") or "Listing"
    price = listing.get("price") or ""
    category = listing.get("category") or "Cars / Spare Parts"
    description = listing.get("description") or ""
    condition = listing.get("condition") or "Used"
    images = [listing.get("imageAsset") or ""] + list(listing.get("imageAssets") or [])
    images = [i for i in images if i]
    image = images[0] if images else ""

    # Build a search-friendly summary from whatever attributes exist.
    bits = [category, condition]
    for key in ("year", "make", "model", "mileage", "bodyType", "transmission", "fuel"):
        if listing.get(key):
            bits.append(str(listing[key]))
    summary = description or f"{name} — {', '.join(b for b in bits if b)}"

    title = f"{name} — {price}" if price else name
    # firebase.json sets cleanUrls:true, so Hosting serves /p/<id>.html at
    # /p/<id> and 301-redirects the .html form. Canonical must be the clean
    # URL or every page advertises a redirect.
    canonical = f"{site}/p/{listing['id']}"

    ld = {
        "@context": "https://schema.org",
        "@type": "Product",
        "name": name,
        "description": summary,
        "category": category,
        "itemCondition": "https://schema.org/UsedCondition"
        if condition.lower() == "used"
        else "https://schema.org/NewCondition",
        "url": canonical,
    }
    if image:
        ld["image"] = image
    # Prefer the numeric twin the app writes: `price` is a display string that
    # an admin may have edited out of sync, and stripping non-digits from
    # "GHS 120,000" would yield 120000 rather than 12000000 minor units.
    minor = listing.get("priceMinor")
    amount = None
    if isinstance(minor, (int, float)) and minor > 0:
        amount = f"{minor / 100:.2f}"
    elif price:
        digits = "".join(ch for ch in str(price) if ch.isdigit() or ch == ".")
        amount = digits or None
    if amount:
        ld["offers"] = {
            "@type": "Offer",
            "price": amount,
            "priceCurrency": CURRENCY,
            "availability": "https://schema.org/InStock",
            "url": canonical,
        }

    # BreadcrumbList gives Google a trail to show in results instead of a bare
    # URL, and ties the product page back to the storefront.
    ld["@context"] = "https://schema.org"
    crumbs = {
        "@context": "https://schema.org",
        "@type": "BreadcrumbList",
        "itemListElement": [
            {
                "@type": "ListItem",
                "position": 1,
                "name": SITE_NAME,
                "item": f"{site}/",
            },
            {
                "@type": "ListItem",
                "position": 2,
                "name": category,
                "item": f"{site}/?category={urllib.parse.quote(str(category))}",
            },
            {
                "@type": "ListItem",
                "position": 3,
                "name": name,
                "item": canonical,
            },
        ],
    }

    gallery = "".join(
        f'<img src="{esc(i)}" alt="{esc(name)}" loading="lazy">' for i in images[:6]
    )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>{esc(title)} | {esc(SITE_NAME)}</title>
<meta name="description" content="{esc(summary)}">
<link rel="canonical" href="{esc(canonical)}">
<meta property="og:type" content="product">
<meta property="og:title" content="{esc(title)}">
<meta property="og:description" content="{esc(summary)}">
<meta property="og:url" content="{esc(canonical)}">
<meta property="og:site_name" content="{esc(SITE_NAME)}">
{f'<meta property="og:image" content="{esc(image)}">' if image else ''}
{f'<meta property="og:image:alt" content="{esc(name)}">' if image else ''}
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{esc(title)}">
<meta name="twitter:description" content="{esc(summary)}">
{f'<meta name="twitter:image" content="{esc(image)}">' if image else ''}
<script type="application/ld+json">{json.dumps(ld)}</script>
<script type="application/ld+json">{json.dumps(crumbs)}</script>
<style>
  body {{ margin:0; background:{BG_COLOR}; color:#F8FAFC;
    font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif; }}
  .wrap {{ max-width:720px; margin:0 auto; padding:24px 18px 48px; }}
  .brand {{ font-size:13px; letter-spacing:.16em; text-transform:uppercase;
    color:{BRAND_COLOR}; font-weight:700; text-decoration:none; }}
  h1 {{ font-size:26px; line-height:1.25; margin:18px 0 8px; }}
  .price {{ font-size:22px; font-weight:700; color:{BRAND_COLOR}; margin:0 0 16px; }}
  .meta {{ color:rgba(248,250,252,.6); font-size:14px; margin:0 0 18px; }}
  .gallery {{ display:grid; gap:10px; grid-template-columns:1fr 1fr; margin:18px 0; }}
  .gallery img {{ width:100%; border-radius:12px; display:block; }}
  .desc {{ font-size:15px; line-height:1.6; color:rgba(248,250,252,.85); }}
  .cta {{ display:inline-block; margin-top:26px; padding:14px 26px; border-radius:999px;
    background:{BRAND_COLOR}; color:#0B1120; font-weight:700; text-decoration:none; }}
  footer {{ margin-top:40px; font-size:12px; color:rgba(248,250,252,.4); }}
</style>
</head>
<body>
<div class="wrap">
  <a class="brand" href="{esc(site)}/">{esc(SITE_NAME)}</a>
  <h1>{esc(name)}</h1>
  {f'<p class="price">{esc(price)}</p>' if price else ''}
  <p class="meta">{esc(category)} &middot; {esc(condition)}</p>
  {f'<div class="gallery">{gallery}</div>' if gallery else ''}
  <p class="desc">{esc(summary)}</p>
  <a class="cta" href="{esc(site)}/?car={esc(listing['id'])}">View in app</a>
  <footer>Rent &middot; Buy &middot; Sell &middot; Swap &mdash; {esc(SITE_NAME)}</footer>
</div>
</body>
</html>
"""


def _lastmod(listing: dict) -> str:
    """Best-effort W3C datetime for a listing, or "" if unknown.

    Firestore timestamps decode to ISO-8601 strings, which is already the
    format sitemaps want. Anything unparseable is dropped rather than
    emitting a malformed <lastmod> that makes Google reject the whole file.
    """
    for key in ("updatedAt", "createdAt"):
        value = listing.get(key)
        if isinstance(value, str) and len(value) >= 10:
            return value[:10]
    return ""


def _image_urls(listing: dict) -> list[str]:
    """Absolute photo URLs for a listing, cover first.

    The image sitemap extension lets Google index the photos themselves,
    which is what people actually search for ("Toyota Corolla Accra").
    Only absolute http(s) URLs are emitted; anything else is dropped so a
    malformed entry cannot invalidate the whole sitemap.
    """
    urls: list[str] = []
    for key in ("imageAsset", "imageUrl", "image"):
        value = listing.get(key)
        if isinstance(value, str) and value.startswith(("http://", "https://")):
            urls.append(value)
    gallery = listing.get("imageAssets")
    if isinstance(gallery, list):
        for value in gallery:
            if isinstance(value, str) and value.startswith(("http://", "https://")):
                urls.append(value)
    # Dedupe while preserving order.
    seen: set[str] = set()
    out: list[str] = []
    for url in urls:
        if url not in seen:
            seen.add(url)
            out.append(url)
    return out


def sitemap_xml(listings: list[dict], site: str) -> str:
    urls = [
        f"  <url><loc>{esc(site)}/</loc>"
        "<changefreq>daily</changefreq><priority>1.0</priority></url>"
    ]
    for listing in listings:
        lastmod = _lastmod(listing)
        images = "".join(
            f"<image:image><image:loc>{esc(url)}</image:loc></image:image>"
            for url in _image_urls(listing)
        )
        urls.append(
            f"  <url><loc>{esc(site)}/p/{listing['id']}</loc>"
            + (f"<lastmod>{esc(lastmod)}</lastmod>" if lastmod else "")
            + "<changefreq>weekly</changefreq><priority>0.8</priority>"
            + images
            + "</url>"
        )
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"\n'
        '        xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">\n'
        + "\n".join(urls)
        + "\n</urlset>\n"
    )


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="build/web")
    ap.add_argument("--site", default="https://kwasmanlink.web.app")
    ap.add_argument("--project", default=PROJECT_ID)
    args = ap.parse_args()

    out = Path(args.out)
    if not out.is_dir():
        raise SystemExit(f"Output directory {out} does not exist — build first.")

    listings = fetch_listings(args.project)
    # Sold listings stay in Firestore but should not be advertised to search.
    live = [l for l in listings if not l.get("sold")]

    pages = out / "p"
    pages.mkdir(parents=True, exist_ok=True)

    # Remove pages for listings that are gone or sold. Without this a sold
    # product keeps its old HTML forever and search keeps advertising it.
    keep = {f"{l['id']}.html" for l in live}
    removed = 0
    for stale in pages.glob("*.html"):
        if stale.name not in keep:
            stale.unlink()
            removed += 1

    for listing in live:
        (pages / f"{listing['id']}.html").write_text(
            page_html(listing, args.site), encoding="utf-8"
        )

    (out / "sitemap.xml").write_text(sitemap_xml(live, args.site), encoding="utf-8")
    (out / "robots.txt").write_text(
        "User-agent: *\n"
        "Allow: /\n"
        "\n"
        "# Build artefacts and the service worker are not content; keeping\n"
        "# crawlers out of them preserves crawl budget for the product pages.\n"
        "Disallow: /flutter_service_worker.js\n"
        "Disallow: /canvaskit/\n"
        "Disallow: /assets/\n"
        "\n"
        f"Sitemap: {args.site}/sitemap.xml\n",
        encoding="utf-8",
    )

    print(
        f"Generated {len(live)} product pages, sitemap.xml and robots.txt"
        + (f" (removed {removed} stale)" if removed else "")
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
