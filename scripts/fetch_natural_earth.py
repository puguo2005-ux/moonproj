import json
import math
import os
import urllib.request

URLS = [
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_50m_admin_0_countries.geojson",
    "https://cdn.jsdelivr.net/gh/nvkelso/natural-earth-vector@master/geojson/ne_50m_admin_0_countries.geojson",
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
                req = urllib.request.Request(url, headers={"User-Agent": "moonproj-builder/2.0"})
                with opener.open(req, timeout=45) as resp:
                    return json.loads(resp.read().decode("utf-8"))
            except Exception as e:
                last_err = e
    raise RuntimeError(f"All Natural Earth 50m sources failed: {last_err}")

def perp_dist_sq(p, a, b):
    dx = b[0] - a[0]
    dy = b[1] - a[1]
    if dx == 0.0 and dy == 0.0:
        return (p[0] - a[0]) ** 2 + (p[1] - a[1]) ** 2
    t = ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)
    t = max(0.0, min(1.0, t))
    proj_x = a[0] + t * dx
    proj_y = a[1] + t * dy
    return (p[0] - proj_x) ** 2 + (p[1] - proj_y) ** 2

def dp_simplify(pts, tol):
    if len(pts) <= 4:
        return pts
    tol_sq = tol * tol
    keep = [False] * len(pts)
    keep[0] = True
    keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        lo, hi = stack.pop()
        max_d = -1.0
        idx = -1
        a, b = pts[lo], pts[hi]
        for i in range(lo + 1, hi):
            d = perp_dist_sq(pts[i], a, b)
            if d > max_d:
                max_d = d
                idx = i
        if max_d > tol_sq and idx != -1:
            keep[idx] = True
            stack.append((lo, idx))
            stack.append((idx, hi))
    return [pts[i] for i in range(len(pts)) if keep[i]]

def ring_bbox_area(ring):
    xs = [p[0] for p in ring]
    ys = [p[1] for p in ring]
    return (max(xs) - min(xs)) * (max(ys) - min(ys))

def clean_ring(raw_ring, tol=0.055):
    pts = [[float(p[0]), float(p[1])] for p in raw_ring]
    if len(pts) < 4:
        return []
    # Preserve Antarctica's exact polar stitch & detailed coast
    is_antarctica = any(p[1] < -89.0 for p in pts)
    simp = dp_simplify(pts, tol * 1.4 if is_antarctica else tol)
    out = []
    for p in simp:
        lon = round(p[0], 2)
        lat = round(p[1], 2)
        if not out or out[-1][0] != lon or out[-1][1] != lat:
            out.append([lon, lat])
    if len(out) < 4:
        return []
    if out[0] != out[-1]:
        out.append([out[0][0], out[0][1]])
    return out

def main():
    gj = fetch_geojson()
    features_meta = []
    total_polys = 0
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

        is_china = (
            iso2 in ("CN", "TW", "HK", "MO")
            or adm3 in ("CHN", "TWN", "HKG", "MAC")
            or name in ("China", "Taiwan", "Hong Kong", "Macao")
        )

        # Keep major islands and all sovereign country primary rings; drop microscopic sub-pixel islets (< 0.04 deg^2) except primary ring
        parsed_rings = []
        for poly in polys:
            if not poly or not poly[0]:
                continue
            r = clean_ring(poly[0], tol=0.055)
            if len(r) >= 4:
                parsed_rings.append((ring_bbox_area(r), r))
        if not parsed_rings:
            continue
        parsed_rings.sort(key=lambda item: item[0], reverse=True)

        kept = []
        for idx, (area_deg2, r) in enumerate(parsed_rings):
            if idx == 0 or area_deg2 >= 0.05 or (is_china and area_deg2 >= 0.015):
                kept.append(r)

        if not kept:
            continue

        total_polys += len(kept)
        total_pts += sum(len(r) for r in kept)

        if is_china:
            china_entry["rings"].extend(kept)
            if not has_china:
                features_meta.append(china_entry)
                has_china = True
        else:
            features_meta.append({
                "code": adm3 or iso2 or name[:3].upper(),
                "name": name,
                "zh": zh,
                "continent": continent,
                "rings": kept,
            })

    os.makedirs("web/data", exist_ok=True)
    out_path = "web/data/world_50m.js"
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("// Natural Earth 1:50m Countries (Public Domain / CC0) — Douglas-Peucker 0.055 deg, 0.01 deg precision\n")
        f.write("// Source: https://github.com/nvkelso/natural-earth-vector\n")
        f.write("export const NE_FEATURES = ")
        json.dump(features_meta, f, separators=(",", ":"), ensure_ascii=False)
        f.write(";\nexport const NE_COUNTRIES = NE_FEATURES.flatMap((f) => f.rings);\n")
        f.write("export const NE_CHINA = (NE_FEATURES.find((f) => f.code === \"CHN\") || { rings: [] }).rings;\n")
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"Wrote {out_path}: {len(features_meta)} countries/territories, {total_polys} polygons ({len(china_entry['rings'])} China), {total_pts} vertices, {size_kb:.1f} KB")

if __name__ == "__main__":
    main()
