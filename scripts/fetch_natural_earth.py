import json
import os
import urllib.request

URLS = [
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_110m_admin_0_countries.geojson",
    "https://cdn.jsdelivr.net/gh/nvkelso/natural-earth-vector@master/geojson/ne_110m_admin_0_countries.geojson",
]

def fetch_geojson():
    last_err = None
    proxy_url = os.environ.get("HTTPS_PROXY") or os.environ.get("HTTP_PROXY") or "http://127.0.0.1:7890"
    openers = [
        urllib.request.build_opener(urllib.request.ProxyHandler({"http": proxy_url, "https": proxy_url})),
        urllib.request.build_opener(),
    ]
    for opener in openers:
        for url in URLS:
            try:
                req = urllib.request.Request(url, headers={"User-Agent": "moonproj-builder/1.0"})
                with opener.open(req, timeout=30) as resp:
                    return json.loads(resp.read().decode("utf-8"))
            except Exception as e:
                last_err = e
    raise RuntimeError(f"All Natural Earth sources failed: {last_err}")

def round_ring(ring):
    out = []
    for pt in ring:
        lon = round(float(pt[0]), 2)
        lat = round(float(pt[1]), 2)
        if not out or out[-1][0] != lon or out[-1][1] != lat:
            out.append([lon, lat])
    return out

def main():
    gj = fetch_geojson()
    countries = []
    china_rings = []
    features_meta = []
    total_pts = 0

    china_entry = {
        "code": "CHN",
        "name": "China",
        "zh": "中国",
        "continent": "Asia",
        "rings": [],
    }
    has_china = False

    for feat in gj.get("features", []):
        props = feat.get("properties", {})
        iso2 = props.get("ISO_A2") or ""
        adm3 = props.get("ADM0_A3") or props.get("ISO_A3") or ""
        name = props.get("NAME") or props.get("ADMIN") or "Unknown"
        zh = (props.get("NAME_ZH") or props.get("NAME_ZHT") or name).strip()
        continent = props.get("CONTINENT") or ""
        geom = feat.get("geometry")
        if not geom:
            continue
        gtype = geom.get("type")
        coords = geom.get("coordinates", [])
        polys = [coords] if gtype == "Polygon" else (coords if gtype == "MultiPolygon" else [])

        is_china = iso2 in ("CN", "TW", "HK", "MO") or adm3 in ("CHN", "TWN", "HKG", "MAC") or name in ("China", "Taiwan")
        feat_rings = []
        for poly in polys:
            if not poly:
                continue
            outer = round_ring(poly[0])
            if len(outer) < 4:
                continue
            total_pts += len(outer)
            countries.append(outer)
            feat_rings.append(outer)
            if is_china:
                china_rings.append(outer)

        if not feat_rings:
            continue

        if is_china:
            china_entry["rings"].extend(feat_rings)
            if not has_china:
                features_meta.append(china_entry)
                has_china = True
        else:
            features_meta.append({
                "code": adm3 or iso2 or name[:3].upper(),
                "name": name,
                "zh": zh,
                "continent": continent,
                "rings": feat_rings,
            })

    os.makedirs("web/data", exist_ok=True)
    out_path = "web/data/world_110m.js"
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("// Natural Earth 1:110m Countries (Public Domain / CC0) — pre-rounded to 0.01 deg\n")
        f.write("// Source: https://github.com/nvkelso/natural-earth-vector\n")
        f.write("export const NE_FEATURES = ")
        json.dump(features_meta, f, separators=(",", ":"), ensure_ascii=False)
        f.write(";\nexport const NE_COUNTRIES = NE_FEATURES.flatMap((f) => f.rings);\n")
        f.write("export const NE_CHINA = (NE_FEATURES.find((f) => f.code === \"CHN\") || { rings: [] }).rings;\n")
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"Wrote {out_path}: {len(features_meta)} sovereign entries, {len(countries)} polygons ({len(china_rings)} China), {total_pts} vertices, {size_kb:.1f} KB")

if __name__ == "__main__":
    main()
