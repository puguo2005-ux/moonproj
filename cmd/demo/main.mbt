///|
fn main {
  println("==================================================================")
  println("  moonproj — Pure MoonBit Zero-FFI Geodesy & CRS Engine CLI Demo")
  println("  Targets: native | js | wasm-gc  |  21 Projections  |  448 EPSG")
  println("==================================================================")

  let lon = 116.3974
  let lat = 39.9093

  // 1. Core Projections & 5-Standard CRS Interop (EPSG / PROJ / WKT1 / WKT2 / PROJJSON)
  println("\n[1/8] Projections & 5-Standard CRS Interop (Beijing Tiananmen)")
  try {
    let m3857 = @moonproj.transform("EPSG:4326", "EPSG:3857", lon, lat)
    let utm = @moonproj.transform("EPSG:4326", "EPSG:32650", lon, lat)
    let gk = @moonproj.transform("EPSG:32650", "EPSG:4527", utm.x, utm.y)
    let eq = @moonproj.transform("EPSG:4326", "EPSG:8857", lon, lat)
    let china_aea = "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +ellps=GRS80 +units=m"
    let aea = @moonproj.transform("EPSG:4326", china_aea, lon, lat)
    println("  WebMercator (EPSG:3857) : (\{m3857.x}, \{m3857.y})")
    println("  UTM 50N     (EPSG:32650): (\{utm.x}, \{utm.y})")
    println("  CGCS2000 3d (EPSG:4527) : (\{gk.x}, \{gk.y})")
    println("  Equal Earth (EPSG:8857) : (\{eq.x}, \{eq.y})")
    println("  China Albers (AEA)      : (\{aea.x}, \{aea.y})")

    let cgcs = @moonproj.CRS::from_str("EPSG:4527")
    let wkt2 = cgcs.to_wkt2()
    let back = @moonproj.Transformer::from_str("EPSG:4326", wkt2).forward(
      lon, lat,
    )
    println(
      "  WKT2 round-trip check   : dx=\{(back.x - gk.x).abs()}, dy=\{(back.y - gk.y).abs()}",
    )
  } catch {
    err => println("  Error: \{err}")
  }

  // 2. DMS Parsing & 448-EPSG Catalog Search / Location Recommender
  println("\n[2/8] DMS Parsing & 448-EPSG Smart Recommendation")
  try {
    let p_lon = @moonproj.parse_dms("116°23'50.64\"E")
    let p_lat = @moonproj.parse_dms("39°54'33.48\"N")
    let fmt_lat = @moonproj.format_dms(p_lat, true, precision=2)
    let recs = @moonproj.recommend_epsg(p_lon, p_lat)
    let hits = @moonproj.search_epsg("CGCS2000")
    println("  Parsed DMS              : (\{p_lon}, \{p_lat}) -> \{fmt_lat}")
    println(
      "  CGCS2000 catalog hits   : \{hits.length()} codes | top recommendation: EPSG:\{recs[0].code} (\{recs[0].name})",
    )
  } catch {
    err => println("  Error: \{err}")
  }

  // 3. Tissot Indicatrix Distortion & Meridian Convergence
  println(
    "\n[3/8] Tissot Distortion Analysis at 60°N (WebMercator vs Equal Earth)",
  )
  try {
    let wm_crs = @moonproj.CRS::from_epsg(3857)
    let eq_crs = @moonproj.CRS::from_epsg(8857)
    let f_wm = @distortion.compute_factors(wm_crs.params, 10.0, 60.0)
    let f_eq = @distortion.compute_factors(eq_crs.params, 10.0, 60.0)
    println(
      "  WebMercator (60°N)      : areal_scale=\{f_wm.areal_scale}x, max_angle=\{f_wm.max_angular_distortion_deg}°",
    )
    println(
      "  Equal Earth (60°N)      : areal_scale=\{f_eq.areal_scale}x, max_angle=\{f_eq.max_angular_distortion_deg}°",
    )
  } catch {
    err => println("  Error: \{err}")
  }

  // 4. PROJ 6+ Reversible Pipeline
  println("\n[4/8] PROJ 6+ Multi-Step Reversible Pipeline")
  try {
    let spec = "+proj=pipeline +step +proj=axisswap +order=2,1 +step +proj=unitconvert +xy_in=deg +xy_out=rad +step +proj=utm +zone=50 +datum=WGS84 +step +proj=affine +xoff=10.5 +yoff=-20.25"
    let pipe = @pipeline.Pipeline::from_proj(spec)
    let out = pipe.forward(@types.Coord3D::new(lat, lon, 50.0))
    let inv = pipe.inverse(out)
    println("  Pipeline forward        : (\{out.x}, \{out.y}, \{out.z})")
    println("  Pipeline inverse        : (\{inv.x}, \{inv.y}, \{inv.z})")
  } catch {
    err => println("  Error: \{err}")
  }

  // 5. WGS84 Ellipsoidal Geodesic vs Rhumb Line & Geodesic Circle Area
  println("\n[5/8] Ellipsoidal Geodesic vs Rhumb Line (Beijing -> New York)")
  let wgs = @types.Ellipsoid::wgs84()
  let geo = @geodesic.inverse_wgs84(lon, lat, -73.9857, 40.7484)
  let rhumb = @geodesic.rhumb_inverse(lon, lat, -73.9857, 40.7484, wgs)
  let saved_km = (rhumb.distance_m - geo.distance_m) / 1000.0
  let ring = @geodesic.geodesic_circle(lon, lat, 2_500_000.0, 72, wgs)
  let ring_area_km2 = @geodesic.polygon_area_m2(ring, wgs) / 1.0e6
  println(
    "  Geodesic: \{geo.distance_m / 1000.0} km | Rhumb: \{rhumb.distance_m / 1000.0} km | Saved: \{saved_km} km",
  )
  println(
    "  2,500 km Geodesic Circle: exact WGS84 area = \{ring_area_km2} km²",
  )

  // 6. 3D Topocentric Observer (ENU / NED / AER & Horizon Visibility)
  println("\n[6/8] 3D Topocentric Observer (Tracking 550 km LEO Satellite)")
  let obs = @topocentric.Observer::wgs84(lon, lat, 50.0)
  let aer = obs.geodetic_to_aer(118.0, 41.0, 550_000.0)
  let vis = obs.is_above_horizon(118.0, 41.0, 550_000.0)
  println(
    "  AER: azi=\{aer.azimuth_deg}°, el=\{aer.elevation_deg}°, range=\{aer.range_m / 1000.0} km | visible=\{vis}",
  )

  // 7. 5 Global Spatial Grids & China GCJ-02 / BD-09 De-Obfuscation
  println("\n[7/8] 5 Spatial Grids & China GCJ-02 / BD-09 Round-Trip")
  try {
    let mgrs = @grid.mgrs_encode(lon, lat, precision=5)
    let olc = @grid.olc_encode(lon, lat, code_len=11)
    let gh = @grid.geohash_encode(lon, lat, precision=7)
    let mh = @grid.maidenhead_encode(lon, lat, precision=6)
    let tile = @grid.lonlat_to_tile(lon, lat, 12)
    let qk = @grid.tile_to_quadkey(tile)
    println("  MGRS: \{mgrs} | OLC: \{olc} | Geohash: \{gh}")
    println(
      "  Maidenhead: \{mh} | Tile z12: (\{tile.x}, \{tile.y}) | Quadkey: \{qk}",
    )
  } catch {
    err => println("  Grid error: \{err}")
  }
  let gcj = @china.wgs84_to_gcj02(lon, lat)
  let bd = @china.wgs84_to_bd09(lon, lat)
  let back = @china.bd09_to_wgs84(bd.x, bd.y)
  println(
    "  GCJ-02: (\{gcj.x}, \{gcj.y}) | BD-09 -> WGS84: (\{back.x}, \{back.y})",
  )

  // 8. Pure MoonBit GPX / KML / Binary ESRI Shapefile (.shp + .prj)
  println("\n[8/8] Pure MoonBit GPX / KML / Binary Shapefile (.shp + .prj)")
  try {
    let gpx_xml =
      #|<?xml version="1.0" encoding="UTF-8"?>
      #|<gpx version="1.1"><trk><name>Beijing Hike</name><trkseg>
      #|  <trkpt lat="39.9924" lon="116.1972"><ele>118</ele></trkpt>
      #|  <trkpt lat="39.9958" lon="116.1856"><ele>557</ele></trkpt>
      #|</trkseg></trk></gpx>
    let gpx_ds = @formats.parse_gpx(gpx_xml).apply_china_transform(
      "gcj02_to_wgs84",
    )
    let gpx_st = gpx_ds.stats()
    println(
      "  GPX (GCJ-02 -> WGS84)   : \{gpx_st.length_km} km, elev gain +\{gpx_st.elev_gain_m} m",
    )

    // Synthesize real binary .shp in CGCS2000 (EPSG:4527) + WKT1 .prj, read back & reproject to WGS84
    let parcel : @formats.VectorDataset = {
      format: "Shapefile",
      crs_hint: "EPSG:4326",
      features: [
        {
          name: "Haidian Survey Parcel",
          kind: "shp_polygon",
          geometry: @formats.VecGeometry::Polygon([
            [
              @formats.VecPoint::new(116.295, 39.96),
              @formats.VecPoint::new(116.365, 39.96),
              @formats.VecPoint::new(116.365, 40.015),
              @formats.VecPoint::new(116.295, 40.015),
              @formats.VecPoint::new(116.295, 39.96),
            ],
          ]),
        },
      ],
    }
    let shp_bytes = parcel
      .transform("EPSG:4326", "EPSG:4527")
      .to_shapefile_bytes()
    let prj_wkt = @moonproj.CRS::from_str("EPSG:4527").to_wkt1(
      name="CGCS2000_3_Degree_GK_Zone_39",
    )
    let parsed_shp = @formats.parse_shapefile(shp_bytes, prj_wkt~)
    let wgs_back = parsed_shp.transform(parsed_shp.crs_hint, "EPSG:4326")
    let shp_st = wgs_back.stats()
    println(
      "  Shapefile (.shp + .prj) : \{shp_bytes.length()} bytes -> auto-reprojected WGS84 area = \{shp_st.area_km2} km²",
    )
  } catch {
    err => println("  Formats error: \{err}")
  }
}
