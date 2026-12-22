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
    python3 tools/gen_product_pages.py --out build/web --site https://kwasman-link.web.app

Requires GOOGLE_APPLICATION_CREDENTIALS (a service account with Firestore read)
or an already-authenticated gcloud session.
"""

from __future__ import annotations

import argparse
import html
import json
import os
import sys
import urllib.request
from pathlib import Path

PROJECT_ID = "kwasman-link"
COLLECTION = "cars"
SITE_NAME = "Kwasman Links Ventures"
BRAND_COLOR = "#F97316"
BG_COLOR = "#0F172A"


def fetch_listings(project_id: str) -> list[dict]:
    """Read every document in the `cars` collection via the REST API.

    Uses the service account's access token so we do not need the
    google-cloud-firestore package on the runner.
    """
    token = os.environ.get("FIREBASE_ACCESS_TOKEN")
    if not token:
        token = _token_from_gcloud()
    if not token:
        raise SystemExit(
            "No access token. Set FIREBASE_ACCESS_TOKEN or authenticate gcloud."
        )

    url = (
        f"https://firestore.googleapis.com/v1/projects/{project_id}"
        f"/databases/(default)/documents/{COLLECTION}?pageSize=300"
    )
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}"})
    with urllib.request.urlopen(req, timeout=60) as resp:
        payload = json.load(resp)

    out = []
    for doc in payload.get("documents", []):
        fields = doc.get("fields", {})
        listing = {k: _decode(v) for k, v in fields.items()}
        listing["id"] = doc["name"].rsplit("/", 1)[-1]
        out.append(listing)
    return out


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
    if price:
        ld["offers"] = {
            "@type": "Offer",
            "price": "".join(ch for ch in str(price) if ch.isdigit() or ch == "."),
            "priceCurrency": "KES",
            "availability": "https://schema.org/InStock",
            "url": canonical,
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
<meta name="twitter:card" content="summary_large_image">
<script type="application/ld+json">{json.dumps(ld)}</script>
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


def sitemap_xml(listings: list[dict], site: str) -> str:
    urls = [f"  <url><loc>{esc(site)}/</loc><changefreq>daily</changefreq></url>"]
    for listing in listings:
        urls.append(
            f"  <url><loc>{esc(site)}/p/{listing['id']}</loc>"
            f"<changefreq>weekly</changefreq></url>"
        )
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        + "\n".join(urls)
        + "\n</urlset>\n"
    )


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="build/web")
    ap.add_argument("--site", default="https://kwasman-link.web.app")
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
    for listing in live:
        (pages / f"{listing['id']}.html").write_text(
            page_html(listing, args.site), encoding="utf-8"
        )

    (out / "sitemap.xml").write_text(sitemap_xml(live, args.site), encoding="utf-8")
    (out / "robots.txt").write_text(
        f"User-agent: *\nAllow: /\nSitemap: {args.site}/sitemap.xml\n",
        encoding="utf-8",
    )

    print(f"Generated {len(live)} product pages, sitemap.xml and robots.txt")
    return 0


if __name__ == "__main__":
    sys.exit(main())
