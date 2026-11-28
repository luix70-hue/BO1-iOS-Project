#!/usr/bin/env python3
"""Download curated CC0 assets from the official Poly Haven public API."""
import json, os, re, urllib.request
from pathlib import Path
from urllib.parse import urlparse

API = "https://api.polyhaven.com"
UA = "NightShiftAssetPipeline/1.0 (GitHub Actions)"
ROOT = Path("GameAssets")
RES = os.getenv("POLYHAVEN_RESOLUTION", "2k").lower()
if RES not in ("1k", "2k"):
    raise SystemExit("POLYHAVEN_RESOLUTION must be 1k or 2k")

def request(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=90) as response:
        return response.read()

def json_get(url):
    return json.loads(request(url))

def safe_name(value):
    return re.sub(r"[^A-Za-z0-9._-]+", "_", value).strip("._") or "asset"

def choose_asset(asset_map, terms):
    best, best_score = None, 0
    for slug, info in asset_map.items():
        text = " ".join([slug.replace("_", " "), info.get("name", ""),
                         info.get("description", ""), info.get("category", ""),
                         " ".join(info.get("tags", []))]).lower()
        score = sum((3 if term in slug.replace("_", " ").lower() else 1)
                    for term in terms if term in text)
        if score > best_score:
            best, best_score = (slug, info), score
    if best is None:
        raise RuntimeError("No matching Poly Haven asset: " + ", ".join(terms))
    print("Selected", best[0], "for", terms)
    return best

def records(node, path=()):
    if isinstance(node, dict):
        if isinstance(node.get("url"), str):
            yield path, node
        for key, value in node.items():
            if key not in ("url", "size", "md5"):
                yield from records(value, path + (str(key),))
    elif isinstance(node, list):
        for i, value in enumerate(node):
            yield from records(value, path + (str(i),))

def fetch_asset(slug, kind, destination):
    tree = json_get(f"{API}/files/{slug}")
    found = []
    for path, item in records(tree):
        route = "/".join(path).lower()
        url = item["url"]
        ext = Path(urlparse(url).path).suffix.lower()
        resolution_match = RES in route or any(f"/{r}/" in f"/{route}/" for r in ("1k", "2k"))
        if not resolution_match:
            continue
        if kind == "texture" and ext not in (".jpg", ".jpeg", ".png", ".tif", ".tiff"):
            continue
        if kind == "hdri" and ext not in (".exr", ".hdr"):
            continue
        if kind == "model" and ext not in (".gltf", ".glb", ".bin", ".png", ".jpg", ".jpeg", ".webp"):
            continue
        if any(x in route for x in ("preview", "thumbnail", "thumb")):
            continue
        found.append((path, item, ext))
    if not found:
        raise RuntimeError(f"No {RES} {kind} files found for {slug}")

    if kind == "texture":
        found = found[:10]
    elif kind == "hdri":
        found = found[:2]
    else:
        gltf = next((x for x in found if x[2] in (".gltf", ".glb")), None)
        if gltf:
            prefix = gltf[0][:-1]
            found = [x for x in found if x[0][:len(prefix)] == prefix][:30]
        else:
            found = found[:10]

    destination.mkdir(parents=True, exist_ok=True)
    for path, item, ext in found:
        filename = safe_name(path[-1] if path else slug)
        if not Path(filename).suffix:
            filename += ext
        output = destination / filename
        if not output.exists():
            output.write_bytes(request(item["url"]))
            print("Downloaded", output)
    info = json_get(f"{API}/info/{slug}")
    return {"id": slug, "name": info.get("name", slug), "kind": kind,
            "resolution": RES, "source": f"https://polyhaven.com/a/{slug}",
            "license": "CC0"}

def main():
    texture_assets = json_get(f"{API}/assets?type=textures")
    hdri_assets = json_get(f"{API}/assets?type=hdris")
    model_assets = json_get(f"{API}/assets?type=models")
    selected = []
    for folder, terms in [
        ("brick", ["brick", "wall"]),
        ("weathered_concrete", ["concrete", "weathered"]),
        ("rusted_metal", ["rust", "metal"]),
        ("wood", ["wood", "plank"]),
    ]:
        slug, _ = choose_asset(texture_assets, terms)
        selected.append(fetch_asset(slug, "texture", ROOT / "Textures" / folder))
    slug, _ = choose_asset(hdri_assets, ["overcast", "industrial", "sky"])
    selected.append(fetch_asset(slug, "hdri", ROOT / "Textures" / "Environment"))
    slug, _ = choose_asset(model_assets, ["chair", "furniture", "wood"])
    selected.append(fetch_asset(slug, "model", ROOT / "Models" / "Props"))
    ROOT.mkdir(parents=True, exist_ok=True)
    (ROOT / "polyhaven_manifest.json").write_text(json.dumps({
        "provider": "Poly Haven", "credit": "Powered by Poly Haven",
        "assets": selected
    }, indent=2) + "\n", encoding="utf-8")
    print(f"Downloaded metadata for {len(selected)} CC0 assets.")

if __name__ == "__main__":
    main()
