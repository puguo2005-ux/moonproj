import json
import os
import urllib.request

URLS = [
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_110m_admin_0_countries.geojson",
    "https://cdn.jsdelivr.net/gh/nvkelso/natural-earth-vector@master/geojson/ne_110m_admin_0_countries.geojson",
]

def fetch_geojson():
    last_err = None
    for url in URLS:
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "moonproj-builder/1.0"})
            with urllib.request.urlopen(req, timeout=30) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as e:
            last_err = e
            print(f"Failed {url}: {e}")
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
    total_pts = 0

    for feat in gj.get("features", []):
        props = feat.get("properties", {})
        iso = props.get("ISO_A2") or props.get("ADM0_A3") or ""
        name = props.get("NAME") or props.get("ADMIN") or ""
        geom = feat.get("geometry")
        if not geom:
            continue
        gtype = geom.get("type")
        coords = geom.get("coordinates", [])
        polys = []
        if gtype == "Polygon":
            polys = [coords]
        elif gtype == "MultiPolygon":
            polys = coords
        is_china = iso in ("CN", "TW", "HK", "MO") or name in ("China", "Taiwan")
        for poly in polys:
            if not poly:
                continue
            outer = round_ring(poly[0])
            if len(outer) < 4:
                continue
            total_pts += len(outer)
            countries.append(outer)
            if is_china:
                china_rings.append(outer)

    os.makedirs("web/data", exist_ok=True)
    out_path = "web/data/world_110m.js"
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("// Natural Earth 1:110m Countries (Public Domain / CC0) — pre-rounded to 0.01 deg\n")
        f.write("// Source: https://github.com/nvkelso/natural-earth-vector\n")
        f.write("export const NE_COUNTRIES = ")
        json.dump(countries, f, separators=(",", ":"))
        f.write(";\nexport const NE_CHINA = ")
        json.dump(china_rings, f, separators=(",", ":"))
        f.write(";\n")
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"Wrote {out_path}: {len(countries)} polygons ({len(china_rings)} China), {total_pts} vertices, {size_kb:.1f} KB")

if __name__ == "__main__":
    main()
