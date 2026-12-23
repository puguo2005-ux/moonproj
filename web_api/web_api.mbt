///|
fn err_json(msg : String) -> String {
  let m : Map[String, Json] = Map([])
  m["ok"] = Json::boolean(false)
  m["error"] = Json::string(msg)
  Json::object(m).stringify()
}

///|
fn ok_json(m : Map[String, Json]) -> String {
  m["ok"] = Json::boolean(true)
  Json::object(m).stringify()
}

///|
/// Transform a single 2D coordinate between any two CRS specs
/// (EPSG, PROJ, WKT1, WKT2, PROJJSON) and also return the inverse round-trip check.
#export_name("transform_point_json")
pub fn transform_point_json(
  src_crs : String,
  dst_crs : String,
  x : Double,
  y : Double,
) -> String {
  try {
    let tf = @moonproj.Transformer::from_str(src_crs, dst_crs)
    let out = tf.forward(x, y)
    let back = tf.inverse(out.x, out.y)
    let m : Map[String, Json] = Map([])
    m["x"] = Json::number(out.x)
    m["y"] = Json::number(out.y)
    m["back_x"] = Json::number(back.x)
    m["back_y"] = Json::number(back.y)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Convert any CRS spec into WKT1, WKT2 (ISO 19162), and PROJJSON formats simultaneously.
#export_name("convert_crs_json")
pub fn convert_crs_json(spec : String, name : String) -> String {
  try {
    let crs = @moonproj.CRS::from_str(spec)
    let opt_name = if name.trim().to_owned() == "" { None } else { Some(name) }
    let wkt1 = match opt_name {
      Some(n) => crs.to_wkt1(name=n)
      None => crs.to_wkt1()
    }
    let wkt2 = match opt_name {
      Some(n) => crs.to_wkt2(name=n)
      None => crs.to_wkt2()
    }
    let pjson = match opt_name {
      Some(n) => crs.to_projjson(name=n, indent=2)
      None => crs.to_projjson(indent=2)
    }
    let m : Map[String, Json] = Map([])
    m["proj"] = Json::string(crs.proj_name())
    m["datum"] = Json::string(crs.datum().name)
    m["ellipsoid"] = Json::string(crs.datum().ellipsoid.name)
    m["wkt1"] = Json::string(wkt1)
    m["wkt2"] = Json::string(wkt2)
    m["projjson"] = Json::string(pjson)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Project an array of WGS84 polylines (`[[[lon, lat], ...], ...]`) into `dst_crs`.
/// Out-of-domain / back-hemisphere points (e.g. Orthographic globe back side) are encoded as `null`
/// so canvas renderers can seamlessly lift the pen across horizons.
#export_name("project_polylines_json")
pub fn project_polylines_json(
  dst_crs : String,
  polylines_json : String,
) -> String {
  try {
    let tf = @moonproj.Transformer::from_str("EPSG:4326", dst_crs)
    let parsed = @json.parse(polylines_json) catch {
      err => raise @types.ProjError::ParseError("\{err}")
    }
    let out_lines : Array[Json] = []
    match parsed {
      Json::Array(lines) =>
        for i = 0; i < lines.length(); i = i + 1 {
          match lines[i] {
            Json::Array(pts) => {
              let out_pts : Array[Json] = []
              for j = 0; j < pts.length(); j = j + 1 {
                match pts[j] {
                  Json::Array(pair) if pair.length() >= 2 =>
                    match (pair[0], pair[1]) {
                      (Json::Number(lon, ..), Json::Number(lat, ..)) => {
                        let res : @types.Coord2D? = Some(tf.forward(lon, lat)) catch {
                          _ => None
                        }
                        match res {
                          Some(p) =>
                            out_pts.push(
                              Json::array([Json::number(p.x), Json::number(p.y)]),
                            )
                          None => out_pts.push(Json::null())
                        }
                      }
                      _ => out_pts.push(Json::null())
                    }
                  _ => out_pts.push(Json::null())
                }
              }
              out_lines.push(Json::array(out_pts))
            }
            _ => ()
          }
        }
      _ =>
        raise @types.ProjError::ParseError(
          "expected JSON array of polylines [[[lon,lat],...]]",
        )
    }
    let m : Map[String, Json] = Map([])
    m["lines"] = Json::array(out_lines)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
fn json_ring_to_coords(pts : Array[Json]) -> Array[@types.Coord2D] {
  let out : Array[@types.Coord2D] = []
  for i = 0; i < pts.length(); i = i + 1 {
    match pts[i] {
      Json::Array(pair) if pair.length() >= 2 =>
        match (pair[0], pair[1]) {
          (Json::Number(x, ..), Json::Number(y, ..)) =>
            out.push(@types.Coord2D::new(x, y))
          _ => ()
        }
      _ => ()
    }
  }
  out
}

///|
fn planar_ring_area_m2(ring : Array[@types.Coord2D]) -> Double {
  let n = ring.length()
  if n < 3 {
    return 0.0
  }
  let mut sum = 0.0
  for i = 0; i < n; i = i + 1 {
    let a = ring[i]
    let b = ring[(i + 1) % n]
    sum = sum + (a.x * b.y - b.x * a.y)
  }
  0.5 * sum.abs()
}

///|
fn accumulate_geojson_area(
  j : Json,
  is_geo : Bool,
  ellps : @types.Ellipsoid,
) -> Double {
  match j {
    Json::Object(obj) =>
      match obj.get("type") {
        Some(Json::String(t)) =>
          if t == "FeatureCollection" {
            match obj.get("features") {
              Some(Json::Array(fs)) => {
                let mut acc = 0.0
                for i = 0; i < fs.length(); i = i + 1 {
                  acc = acc + accumulate_geojson_area(fs[i], is_geo, ellps)
                }
                acc
              }
              _ => 0.0
            }
          } else if t == "Feature" {
            match obj.get("geometry") {
              Some(g) => accumulate_geojson_area(g, is_geo, ellps)
              None => 0.0
            }
          } else if t == "GeometryCollection" {
            match obj.get("geometries") {
              Some(Json::Array(gs)) => {
                let mut acc = 0.0
                for i = 0; i < gs.length(); i = i + 1 {
                  acc = acc + accumulate_geojson_area(gs[i], is_geo, ellps)
                }
                acc
              }
              _ => 0.0
            }
          } else if t == "Polygon" {
            match obj.get("coordinates") {
              Some(Json::Array(rings)) => {
                let mut poly_a = 0.0
                for r = 0; r < rings.length(); r = r + 1 {
                  match rings[r] {
                    Json::Array(pts) => {
                      let coords = json_ring_to_coords(pts)
                      let a = if is_geo {
                        @geodesic.polygon_area_m2(coords, ellps)
                      } else {
                        planar_ring_area_m2(coords)
                      }
                      poly_a = if r == 0 { poly_a + a } else { poly_a - a }
                    }
                    _ => ()
                  }
                }
                if poly_a > 0.0 {
                  poly_a
                } else {
                  0.0
                }
              }
              _ => 0.0
            }
          } else if t == "MultiPolygon" {
            match obj.get("coordinates") {
              Some(Json::Array(polys)) => {
                let mut total = 0.0
                for p = 0; p < polys.length(); p = p + 1 {
                  match polys[p] {
                    Json::Array(rings) => {
                      let mut poly_a = 0.0
                      for r = 0; r < rings.length(); r = r + 1 {
                        match rings[r] {
                          Json::Array(pts) => {
                            let coords = json_ring_to_coords(pts)
                            let a = if is_geo {
                              @geodesic.polygon_area_m2(coords, ellps)
                            } else {
                              planar_ring_area_m2(coords)
                            }
                            poly_a = if r == 0 {
                              poly_a + a
                            } else {
                              poly_a - a
                            }
                          }
                          _ => ()
                        }
                      }
                      if poly_a > 0.0 {
                        total = total + poly_a
                      }
                    }
                    _ => ()
                  }
                }
                total
              }
              _ => 0.0
            }
          } else {
            0.0
          }
        _ => 0.0
      }
    _ => 0.0
  }
}

///|
/// Reproject any RFC 7946 GeoJSON string with optional edge densification (`max_seg > 0`),
/// and compute exact ellipsoidal vs projected planar polygon area distortion metrics.
#export_name("reproject_geojson_json")
pub fn reproject_geojson_json(
  geojson_str : String,
  src_crs : String,
  dst_crs : String,
  max_seg : Double,
) -> String {
  try {
    let tf = @moonproj.Transformer::from_str(src_crs, dst_crs)
    let parsed = @json.parse(geojson_str) catch {
      err => raise @types.ProjError::ParseError("\{err}")
    }
    let out_j = if max_seg > 0.0 {
      @geojson.reproject_json(parsed, tf, max_segment_len=max_seg)
    } else {
      @geojson.reproject_json(parsed, tf)
    }
    let m : Map[String, Json] = Map([])
    m["geojson"] = out_j
    match @geojson.compute_bbox(out_j) {
      Some(b) =>
        m["bbox"] = Json::array([
          Json::number(b[0]),
          Json::number(b[1]),
          Json::number(b[2]),
          Json::number(b[3]),
        ])
      None => m["bbox"] = Json::null()
    }
    if tf.src.is_geographic() {
      let ellps_a = accumulate_geojson_area(
        parsed,
        true,
        tf.src.datum().ellipsoid,
      )
      m["ellipsoidal_area_km2"] = Json::number(ellps_a / 1.0e6)
      if !tf.dst.is_geographic() && ellps_a > 0.0 {
        let to_m = tf.dst.params.to_meter
        let planar_raw = accumulate_geojson_area(
          out_j,
          false,
          tf.dst.datum().ellipsoid,
        )
        let planar_m2 = planar_raw * to_m * to_m
        m["planar_area_km2"] = Json::number(planar_m2 / 1.0e6)
        m["area_distortion_pct"] = Json::number(
          (planar_m2 - ellps_a) / ellps_a * 100.0,
        )
      }
    }
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Compute Tissot indicatrix distortion factors and meridian convergence at `(lon, lat)`.
#export_name("compute_distortion_json")
pub fn compute_distortion_json(
  crs_spec : String,
  lon : Double,
  lat : Double,
) -> String {
  try {
    let crs = @moonproj.CRS::from_str(crs_spec)
    let f = @distortion.compute_factors(crs.params, lon, lat)
    let m : Map[String, Json] = Map([])
    m["meridional_scale"] = Json::number(f.meridional_scale)
    m["parallel_scale"] = Json::number(f.parallel_scale)
    m["areal_scale"] = Json::number(f.areal_scale)
    m["tissot_a"] = Json::number(f.tissot_a)
    m["tissot_b"] = Json::number(f.tissot_b)
    m["max_angular_distortion_deg"] = Json::number(f.max_angular_distortion_deg)
    m["meridian_convergence_deg"] = Json::number(f.meridian_convergence_deg)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Zero-JSON batch Tissot distortion evaluator for global 225-country heatmap coloring.
/// Accepts flat `[lon0, lat0, ...]` (`FixedArray[Double]`) and returns flat
/// `[areal_scale_0, max_angular_distortion_deg_0, ...]` (`NaN` when out-of-domain).
#export_name("compute_distortion_flat")
pub fn compute_distortion_flat(
  crs_spec : String,
  flat_lonlat : FixedArray[Double],
) -> FixedArray[Double] {
  let n = flat_lonlat.length()
  let nan = 0.0 / 0.0
  let out : FixedArray[Double] = FixedArray::make(n, nan)
  let crs : @moonproj.CRS? = Some(@moonproj.CRS::from_str(crs_spec)) catch {
    _ => None
  }
  match crs {
    None => out
    Some(c) => {
      let mut i = 0
      while i + 1 < n {
        let lon = flat_lonlat[i]
        let lat = flat_lonlat[i + 1]
        if !lon.is_nan() && !lat.is_nan() && lat >= -89.5 && lat <= 89.5 {
          let f : @distortion.DistortionFactors? = Some(
            @distortion.compute_factors(c.params, lon, lat),
          ) catch {
            _ => None
          }
          match f {
            Some(df) if !df.areal_scale.is_nan() &&
              !df.areal_scale.is_inf() &&
              !df.max_angular_distortion_deg.is_nan() &&
              !df.max_angular_distortion_deg.is_inf() => {
              out[i] = df.areal_scale
              out[i + 1] = df.max_angular_distortion_deg
            }
            _ => ()
          }
        }
        i = i + 2
      }
      out
    }
  }
}

///|
/// Sample a global grid of Tissot indicatrix ellipses (every 30 deg lon x 30 deg lat)
/// for direct overlay visualization in the browser Playground.
#export_name("sample_tissot_grid_json")
pub fn sample_tissot_grid_json(crs_spec : String, radius_m : Double) -> String {
  try {
    let crs = @moonproj.CRS::from_str(crs_spec)
    let ellipses : Array[Json] = []
    let lats = [-60.0, -30.0, 0.0, 30.0, 60.0]
    for li = 0; li < lats.length(); li = li + 1 {
      let lat = lats[li]
      let mut lon = -150.0
      while lon <= 150.0 {
        let maybe_ring : (Array[@types.Coord2D], @distortion.DistortionFactors)? = try {
          let f = @distortion.compute_factors(crs.params, lon, lat)
          let r = @distortion.sample_tissot_ellipse(
            crs.params,
            lon,
            lat,
            radius_m,
            24,
          )
          Some((r, f))
        } catch {
          _ => None
        }
        match maybe_ring {
          Some((ring, f)) => {
            let pts : Array[Json] = []
            for k = 0; k < ring.length(); k = k + 1 {
              pts.push(
                Json::array([Json::number(ring[k].x), Json::number(ring[k].y)]),
              )
            }
            let item : Map[String, Json] = Map([])
            item["lon"] = Json::number(lon)
            item["lat"] = Json::number(lat)
            item["areal_scale"] = Json::number(f.areal_scale)
            item["omega_deg"] = Json::number(f.max_angular_distortion_deg)
            item["ring"] = Json::array(pts)
            ellipses.push(Json::object(item))
          }
          None => ()
        }
        lon = lon + 30.0
      }
    }
    let m : Map[String, Json] = Map([])
    m["ellipses"] = Json::array(ellipses)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Compute both ellipsoidal Geodesic and Rhumb Line routes between two cities,
/// including distances, azimuths, distance saved, and interpolated paths.
#export_name("geodesic_route_json")
pub fn geodesic_route_json(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
  segments : Int32,
) -> String {
  try {
    let wgs = @types.Ellipsoid::wgs84()
    let geo = @geodesic.inverse(lon1, lat1, lon2, lat2, wgs)
    let rhumb = @geodesic.rhumb_inverse(lon1, lat1, lon2, lat2, wgs)
    let g_pts = @geodesic.interpolate_geodesic(
      lon1, lat1, lon2, lat2, segments, wgs,
    )
    let r_pts = @geodesic.interpolate_rhumb(
      lon1, lat1, lon2, lat2, segments, wgs,
    )
    let g_json : Array[Json] = []
    for i = 0; i < g_pts.length(); i = i + 1 {
      g_json.push(
        Json::array([Json::number(g_pts[i].x), Json::number(g_pts[i].y)]),
      )
    }
    let r_json : Array[Json] = []
    for i = 0; i < r_pts.length(); i = i + 1 {
      r_json.push(
        Json::array([Json::number(r_pts[i].x), Json::number(r_pts[i].y)]),
      )
    }
    let m : Map[String, Json] = Map([])
    m["geodesic_km"] = Json::number(geo.distance_m / 1000.0)
    m["geodesic_azi1"] = Json::number(geo.azi1_deg)
    m["geodesic_azi2"] = Json::number(geo.azi2_deg)
    m["rhumb_km"] = Json::number(rhumb.distance_m / 1000.0)
    m["rhumb_azi"] = Json::number(rhumb.azi1_deg)
    m["saved_km"] = Json::number((rhumb.distance_m - geo.distance_m) / 1000.0)
    m["geodesic_path"] = Json::array(g_json)
    m["rhumb_path"] = Json::array(r_json)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Encode a WGS84 `(lon, lat)` into all supported spatial grids, Chinese offsets,
/// and recommended UTM / CGCS2000 EPSG codes in a single call.
#export_name("grid_encode_all_json")
pub fn grid_encode_all_json(lon : Double, lat : Double, zoom : Int32) -> String {
  try {
    let m : Map[String, Json] = Map([])
    let mgrs_str = @grid.mgrs_encode(lon, lat, precision=5) catch {
      _ => "N/A (polar)"
    }
    m["mgrs"] = Json::string(mgrs_str)
    m["olc_10"] = Json::string(@grid.olc_encode(lon, lat, code_len=10))
    m["olc_11"] = Json::string(@grid.olc_encode(lon, lat, code_len=11))
    let gh = @grid.geohash_encode(lon, lat, precision=7)
    m["geohash"] = Json::string(gh)
    let nb = @grid.geohash_neighbors(gh)
    let nb_json : Array[Json] = []
    for i = 0; i < nb.length(); i = i + 1 {
      nb_json.push(Json::string(nb[i]))
    }
    m["geohash_neighbors"] = Json::array(nb_json)
    m["maidenhead"] = Json::string(
      @grid.maidenhead_encode(lon, lat, precision=6),
    )
    let tile = @grid.lonlat_to_tile(lon, lat, zoom)
    m["tile_z"] = Json::number(tile.z.to_double())
    m["tile_x"] = Json::number(tile.x.to_double())
    m["tile_y"] = Json::number(tile.y.to_double())
    m["quadkey"] = Json::string(@grid.tile_to_quadkey(tile))

    let gcj = @china.wgs84_to_gcj02(lon, lat)
    let bd = @china.wgs84_to_bd09(lon, lat)
    m["gcj02_lon"] = Json::number(gcj.x)
    m["gcj02_lat"] = Json::number(gcj.y)
    m["bd09_lon"] = Json::number(bd.x)
    m["bd09_lat"] = Json::number(bd.y)

    let utm_epsg = @registry.utm_epsg_for_lonlat(lon, lat) catch { _ => 0 }
    m["recommended_utm_epsg"] = Json::number(utm_epsg.to_double())
    let cgcs_epsg = @registry.cgcs2000_3deg_epsg(lon, true) catch { _ => 0 }
    m["recommended_cgcs2000_epsg"] = Json::number(cgcs_epsg.to_double())
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Decode any supported spatial grid code (`"mgrs"`, `"olc"`, `"geohash"`, `"maidenhead"`, `"quadkey"`).
#export_name("grid_decode_json")
pub fn grid_decode_json(kind : String, code : String) -> String {
  try {
    let m : Map[String, Json] = Map([])
    match kind.to_lower() {
      "mgrs" => {
        let p = @grid.mgrs_decode(code)
        m["lon"] = Json::number(p.x)
        m["lat"] = Json::number(p.y)
      }
      "olc" => {
        let b = @grid.olc_decode(code)
        m["lon"] = Json::number(b.center_lon)
        m["lat"] = Json::number(b.center_lat)
      }
      "geohash" => {
        let b = @grid.geohash_decode(code)
        m["lon"] = Json::number(b.center_lon)
        m["lat"] = Json::number(b.center_lat)
      }
      "maidenhead" => {
        let b = @grid.maidenhead_decode(code)
        m["lon"] = Json::number(b.center_lon)
        m["lat"] = Json::number(b.center_lat)
      }
      "quadkey" => {
        let t = @grid.quadkey_to_tile(code)
        let b = @grid.tile_to_bbox(t)
        m["lon"] = Json::number(b.center_lon)
        m["lat"] = Json::number(b.center_lat)
      }
      other =>
        raise @types.ProjError::InvalidParameter("unknown grid kind: \{other}")
    }
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Transform Chinese offset coordinates (`wgs84_to_gcj02`, `gcj02_to_wgs84`, `wgs84_to_bd09`, `bd09_to_wgs84`, `gcj02_to_bd09`, `bd09_to_gcj02`)
/// and return exact ellipsoidal shift distance (meters), shift azimuth, and round-trip error.
#export_name("china_transform_json")
pub fn china_transform_json(
  mode : String,
  lon : Double,
  lat : Double,
) -> String {
  let key = mode.to_lower()
  let (p, back) = match key {
    "wgs84_to_gcj02" => {
      let f = @china.wgs84_to_gcj02(lon, lat)
      (f, @china.gcj02_to_wgs84(f.x, f.y))
    }
    "gcj02_to_wgs84" => {
      let f = @china.gcj02_to_wgs84(lon, lat)
      (f, @china.wgs84_to_gcj02(f.x, f.y))
    }
    "wgs84_to_bd09" => {
      let f = @china.wgs84_to_bd09(lon, lat)
      (f, @china.bd09_to_wgs84(f.x, f.y))
    }
    "bd09_to_wgs84" => {
      let f = @china.bd09_to_wgs84(lon, lat)
      (f, @china.wgs84_to_bd09(f.x, f.y))
    }
    "gcj02_to_bd09" => {
      let f = @china.gcj02_to_bd09(lon, lat)
      (f, @china.bd09_to_gcj02(f.x, f.y))
    }
    "bd09_to_gcj02" => {
      let f = @china.bd09_to_gcj02(lon, lat)
      (f, @china.gcj02_to_bd09(f.x, f.y))
    }
    other => return err_json("unknown china transform mode: \{other}")
  }
  let inv = @geodesic.inverse_wgs84(lon, lat, p.x, p.y)
  let m : Map[String, Json] = Map([])
  m["lon"] = Json::number(p.x)
  m["lat"] = Json::number(p.y)
  m["offset_m"] = Json::number(inv.distance_m)
  m["offset_azi_deg"] = Json::number(inv.azi1_deg)
  let dx = back.x - lon
  let dy = back.y - lat
  m["roundtrip_err_deg"] = Json::number((dx * dx + dy * dy).sqrt())
  ok_json(m)
}

///|
/// Compute 3D topocentric ENU, NED, AER, and horizon visibility from observer to target.
#export_name("topocentric_json")
pub fn topocentric_json(
  obs_lon : Double,
  obs_lat : Double,
  obs_h : Double,
  tgt_lon : Double,
  tgt_lat : Double,
  tgt_h : Double,
) -> String {
  let obs = @topocentric.Observer::wgs84(obs_lon, obs_lat, obs_h)
  let enu = obs.geodetic_to_enu(tgt_lon, tgt_lat, tgt_h)
  let ned = @topocentric.enu_to_ned(enu)
  let aer = @topocentric.enu_to_aer(enu)
  let m : Map[String, Json] = Map([])
  m["east"] = Json::number(enu.east)
  m["north"] = Json::number(enu.north)
  m["up"] = Json::number(enu.up)
  m["down"] = Json::number(ned.down)
  m["azimuth_deg"] = Json::number(aer.azimuth_deg)
  m["elevation_deg"] = Json::number(aer.elevation_deg)
  m["range_m"] = Json::number(aer.range_m)
  m["above_horizon"] = Json::boolean(enu.up > 0.0)
  ok_json(m)
}

///|
/// Execute a PROJ 6+ `+proj=pipeline +step ...` transformation forward or inverse.
#export_name("run_pipeline_json")
pub fn run_pipeline_json(
  spec : String,
  x : Double,
  y : Double,
  z : Double,
  inv : Bool,
) -> String {
  try {
    let pipe = @pipeline.Pipeline::from_proj(spec)
    let pt = @types.Coord3D::new(x, y, z)
    let out = if inv { pipe.inverse(pt) } else { pipe.forward(pt) }
    let m : Map[String, Json] = Map([])
    m["x"] = Json::number(out.x)
    m["y"] = Json::number(out.y)
    m["z"] = Json::number(out.z)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Tight pure-MoonBit benchmark projecting `count` WGS84 coordinates into `dst_crs`.
/// Returns an accumulated coordinate checksum to prevent dead-code elimination.
#export_name("benchmark_batch")
pub fn benchmark_batch(dst_crs : String, count : Int32) -> Double {
  try {
    let tf = @moonproj.Transformer::from_str("EPSG:4326", dst_crs)
    let mut acc = 0.0
    for i = 0; i < count; i = i + 1 {
      let frac = (i % 1000).to_double() / 1000.0
      let lon = 114.5 + frac * 5.0
      let lat = 30.0 + frac * 15.0
      let p = tf.forward(lon, lat)
      acc = acc + p.x * 1.0e-9 + p.y * 1.0e-9
    }
    acc
  } catch {
    _ => -1.0
  }
}

///|
/// Numeric-only benchmark entry point callable directly from both JS ESM and Wasm-GC
/// without string marshaling (`(i32, i32) -> f64`), ensuring apples-to-apples speed comparison.
#export_name("benchmark_case")
pub fn benchmark_case(case_id : Int32, count : Int32) -> Double {
  let crs = match case_id {
    0 => "EPSG:3857"
    1 => "EPSG:8857"
    2 => "+proj=robin +datum=WGS84 +units=m"
    3 => "EPSG:3035"
    4 => "EPSG:5070"
    5 => "EPSG:32650"
    6 => "EPSG:4527"
    7 => "+proj=ortho +lon_0=105 +lat_0=32 +datum=WGS84 +units=m"
    _ => return -1.0
  }
  benchmark_batch(crs, count)
}

///|
/// Generate a closed WGS84 ellipsoidal geodesic buffer circle around `(lon, lat)`
/// at exact surface distance `radius_km` (kilometers).
#export_name("geodesic_circle_json")
pub fn geodesic_circle_json(
  lon : Double,
  lat : Double,
  radius_km : Double,
  steps : Int32,
) -> String {
  let wgs = @types.Ellipsoid::wgs84()
  let ring = @geodesic.geodesic_circle(lon, lat, radius_km * 1000.0, steps, wgs)
  let pts : Array[Json] = []
  for i = 0; i < ring.length(); i = i + 1 {
    pts.push(Json::array([Json::number(ring[i].x), Json::number(ring[i].y)]))
  }
  let area_m2 = @geodesic.polygon_area_m2(ring, wgs)
  let m : Map[String, Json] = Map([])
  m["ring"] = Json::array(pts)
  m["area_km2"] = Json::number(area_m2 / 1.0e6)
  ok_json(m)
}

///|
/// Compute exact WGS84 ellipsoidal total area (km²) and geodesic perimeter (km)
/// for an array of geographic rings `[[[lon, lat], ...], ...]`.
#export_name("polygon_metrics_json")
pub fn polygon_metrics_json(rings_json : String) -> String {
  try {
    let parsed = @json.parse(rings_json) catch {
      err => raise @types.ProjError::ParseError("\{err}")
    }
    let wgs = @types.Ellipsoid::wgs84()
    let mut area_m2 = 0.0
    let mut perim_m = 0.0
    match parsed {
      Json::Array(rings) =>
        for i = 0; i < rings.length(); i = i + 1 {
          match rings[i] {
            Json::Array(pts) => {
              let coords = json_ring_to_coords(pts)
              area_m2 = area_m2 + @geodesic.polygon_area_m2(coords, wgs)
              perim_m = perim_m + @geodesic.polygon_perimeter_m(coords, wgs)
            }
            _ => ()
          }
        }
      _ => raise @types.ProjError::ParseError("expected JSON array of rings")
    }
    let m : Map[String, Json] = Map([])
    m["area_km2"] = Json::number(area_m2 / 1.0e6)
    m["perimeter_km"] = Json::number(perim_m / 1000.0)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
fn epsg_list_to_json(entries : Array[@registry.EpsgInfo]) -> Array[Json] {
  let out : Array[Json] = []
  for i = 0; i < entries.length(); i = i + 1 {
    let e = entries[i]
    let item : Map[String, Json] = Map([])
    item["code"] = Json::number(e.code.to_double())
    item["name"] = Json::string(e.name)
    item["region"] = Json::string(e.region)
    item["proj_str"] = Json::string(e.proj_str)
    out.push(Json::object(item))
  }
  out
}

///|
/// Search the built-in 450+ EPSG catalog from JavaScript.
#export_name("search_epsg_json")
pub fn search_epsg_json(query : String, limit : Int32) -> String {
  let entries = @registry.search_epsg(query, limit~)
  let m : Map[String, Json] = Map([])
  m["total_catalog"] = Json::number(
    @registry.list_supported_epsg().length().to_double(),
  )
  m["results"] = Json::array(epsg_list_to_json(entries))
  ok_json(m)
}

///|
/// Recommend optimal EPSG CRSs for a given WGS84 `(lon, lat)`.
#export_name("recommend_epsg_json")
pub fn recommend_epsg_json(lon : Double, lat : Double) -> String {
  let entries = @registry.recommend_epsg_for_lonlat(lon, lat)
  let m : Map[String, Json] = Map([])
  m["results"] = Json::array(epsg_list_to_json(entries))
  ok_json(m)
}

///|
/// Parse any decimal or DMS coordinate pair (`"116°23'50.6\"E"`, `"39°54'33.5\"N"`)
/// and return both decimal degrees and canonical formatted DMS strings.
#export_name("parse_format_dms_json")
pub fn parse_format_dms_json(x_str : String, y_str : String) -> String {
  try {
    let x = @parser.parse_dms(x_str)
    let y = @parser.parse_dms(y_str)
    let m : Map[String, Json] = Map([])
    m["x"] = Json::number(x)
    m["y"] = Json::number(y)
    m["lon_dms"] = Json::string(@parser.format_dms(x, false, precision=2))
    m["lat_dms"] = Json::string(@parser.format_dms(y, true, precision=2))
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// High-speed zero-JSON batch projection from WGS84 (`EPSG:4326`) into `dst_crs`.
/// Accepts a native JS flat `[lon0, lat0, lon1, lat1, ...]` (`FixedArray[Double]`)
/// and returns flat `[x0, y0, ...]`, encoding out-of-domain / back-hemisphere points as `(NaN, NaN)`.
#export_name("project_flat_coords")
pub fn project_flat_coords(
  dst_crs : String,
  flat_lonlat : FixedArray[Double],
) -> FixedArray[Double] {
  transform_flat_coords("EPSG:4326", dst_crs, flat_lonlat)
}

///|
/// High-speed zero-JSON batch coordinate transformation between any two CRS specs.
/// Accepts native JS flat `[x0, y0, x1, y1, ...]` (`FixedArray[Double]`)
/// and returns flat `[ox0, oy0, ...]`, using `(NaN, NaN)` for any out-of-domain coordinate.
#export_name("transform_flat_coords")
pub fn transform_flat_coords(
  src_crs : String,
  dst_crs : String,
  flat_xy : FixedArray[Double],
) -> FixedArray[Double] {
  let n = flat_xy.length()
  let nan = 0.0 / 0.0
  let out : FixedArray[Double] = FixedArray::make(n, nan)
  let tf : @moonproj.Transformer? = Some(
    @moonproj.Transformer::from_str(src_crs, dst_crs),
  ) catch {
    _ => None
  }
  match tf {
    None => out
    Some(t) => {
      let mut i = 0
      while i + 1 < n {
        let x = flat_xy[i]
        let y = flat_xy[i + 1]
        if !x.is_nan() && !y.is_nan() && !x.is_inf() && !y.is_inf() {
          let p : @types.Coord2D? = Some(t.forward(x, y)) catch { _ => None }
          match p {
            Some(c) if !c.x.is_nan() &&
              !c.y.is_nan() &&
              !c.x.is_inf() &&
              !c.y.is_inf() => {
              out[i] = c.x
              out[i + 1] = c.y
            }
            _ => ()
          }
        }
        i = i + 2
      }
      out
    }
  }
}

///|
/// Measure a multi-vertex WGS84 polyline/polygon for interactive map distance & area tools.
/// Returns per-segment geodesic distances/azimuths, interpolated great-circle segments,
/// total geodesic length (km), and (for >= 3 vertices) closed ellipsoidal area (km²) and perimeter (km).
#export_name("measure_polyline_json")
pub fn measure_polyline_json(points_json : String) -> String {
  try {
    let parsed = @json.parse(points_json) catch {
      err => raise @types.ProjError::ParseError("\{err}")
    }
    let pts = match parsed {
      Json::Array(arr) => json_ring_to_coords(arr)
      _ => raise @types.ProjError::ParseError("expected [[lon, lat], ...]")
    }
    let wgs = @types.Ellipsoid::wgs84()
    let seg_info : Array[Json] = []
    let seg_paths : Array[Json] = []
    let mut total_m = 0.0
    for i = 0; i + 1 < pts.length(); i = i + 1 {
      let a = pts[i]
      let b = pts[i + 1]
      let inv = @geodesic.inverse(a.x, a.y, b.x, b.y, wgs)
      total_m = total_m + inv.distance_m
      let sm : Map[String, Json] = Map([])
      sm["km"] = Json::number(inv.distance_m / 1000.0)
      sm["azi_deg"] = Json::number(inv.azi1_deg)
      seg_info.push(Json::object(sm))

      let arc = @geodesic.interpolate_geodesic(a.x, a.y, b.x, b.y, 24, wgs)
      let arc_j : Array[Json] = []
      for k = 0; k < arc.length(); k = k + 1 {
        arc_j.push(
          Json::array([Json::number(arc[k].x), Json::number(arc[k].y)]),
        )
      }
      seg_paths.push(Json::array(arc_j))
    }

    let m : Map[String, Json] = Map([])
    m["total_km"] = Json::number(total_m / 1000.0)
    m["segments"] = Json::array(seg_info)
    m["paths"] = Json::array(seg_paths)
    if pts.length() >= 3 {
      let area_m2 = @geodesic.polygon_area_m2(pts, wgs)
      let perim_m = @geodesic.polygon_perimeter_m(pts, wgs)
      m["area_km2"] = Json::number(area_m2 / 1.0e6)
      m["perimeter_km"] = Json::number(perim_m / 1000.0)
      // Also return closing arc from last vertex back to first vertex
      let last = pts[pts.length() - 1]
      let first = pts[0]
      let close_arc = @geodesic.interpolate_geodesic(
        last.x,
        last.y,
        first.x,
        first.y,
        24,
        wgs,
      )
      let cj : Array[Json] = []
      for k = 0; k < close_arc.length(); k = k + 1 {
        cj.push(
          Json::array([
            Json::number(close_arc[k].x),
            Json::number(close_arc[k].y),
          ]),
        )
      }
      m["closing_path"] = Json::array(cj)
    }
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Parse, optionally GCJ-02/BD-09 de-obfuscate, reproject, and export GPX / KML / ESRI Shapefile (`.shp + .prj`).
/// - `format`: `"gpx"`, `"kml"`, `"shp_base64"`, or `"demo_shp_cgcs2000"`.
/// - `out_format`: `"geojson"`, `"gpx"`, `"kml"`, or `"shp_base64"`.
#export_name("convert_vector_json")
pub fn convert_vector_json(
  format : String,
  payload : String,
  prj_wkt : String,
  src_crs : String,
  dst_crs : String,
  china_mode : String,
  out_format : String,
) -> String {
  try {
    let mut demo_shp_bytes_len = 0
    let mut demo_prj_str = ""
    let ds = match format {
      "gpx" => @formats.parse_gpx(payload)
      "kml" => @formats.parse_kml(payload)
      "shp_base64" => {
        let bytes = @formats.decode_base64(payload)
        demo_shp_bytes_len = bytes.length()
        @formats.parse_shapefile(bytes, prj_wkt~)
      }
      "demo_shp_cgcs2000" => {
        let wgs_seed : @formats.VectorDataset = {
          format: "Shapefile",
          crs_hint: "EPSG:4326",
          features: [
            {
              name: "北京中关村测区地块 (CGCS2000 Zone 39)",
              kind: "shp_polygon",
              geometry: @formats.VecGeometry::Polygon([
                [
                  @formats.VecPoint::new(116.295, 39.960),
                  @formats.VecPoint::new(116.365, 39.960),
                  @formats.VecPoint::new(116.365, 40.015),
                  @formats.VecPoint::new(116.295, 40.015),
                  @formats.VecPoint::new(116.295, 39.960),
                ],
              ]),
            },
            {
              name: "奥林匹克森林公园测区 (CGCS2000 Zone 39)",
              kind: "shp_polygon",
              geometry: @formats.VecGeometry::Polygon([
                [
                  @formats.VecPoint::new(116.375, 40.005),
                  @formats.VecPoint::new(116.415, 40.005),
                  @formats.VecPoint::new(116.415, 40.040),
                  @formats.VecPoint::new(116.375, 40.040),
                  @formats.VecPoint::new(116.375, 40.005),
                ],
              ]),
            },
          ],
        }
        let cgcs = wgs_seed.transform("EPSG:4326", "EPSG:4527")
        let raw_shp = cgcs.to_shapefile_bytes()
        demo_shp_bytes_len = raw_shp.length()
        demo_prj_str = @moonproj.CRS::from_str("EPSG:4527").to_wkt1(
          name="CGCS2000_3_Degree_GK_Zone_39",
        )
        @formats.parse_shapefile(raw_shp, prj_wkt=demo_prj_str)
      }
      other =>
        raise @types.ProjError::InvalidParameter(
          "unsupported vector format: \{other}",
        )
    }

    let eff_src = if src_crs.trim().to_owned() == "" ||
      src_crs.trim().to_owned() == "auto" {
      ds.crs_hint
    } else {
      src_crs.trim().to_owned()
    }
    let eff_dst = if dst_crs.trim().to_owned() == "" {
      "EPSG:4326"
    } else {
      dst_crs.trim().to_owned()
    }

    let mut wgs_ds = if eff_src == "EPSG:4326" {
      ds
    } else {
      ds.transform(eff_src, "EPSG:4326")
    }
    if china_mode != "" && china_mode != "none" {
      wgs_ds = wgs_ds.apply_china_transform(china_mode)
    }
    let st = wgs_ds.stats(is_geographic=true)

    let out_ds = if eff_dst == "EPSG:4326" {
      wgs_ds
    } else {
      wgs_ds.transform("EPSG:4326", eff_dst)
    }

    let (out_text, out_prj) = match out_format {
      "gpx" => (wgs_ds.to_gpx_string(), "")
      "kml" => (wgs_ds.to_kml_string(), "")
      "shp_base64" => {
        let bytes = out_ds.to_shapefile_bytes()
        let prj = @moonproj.CRS::from_str(eff_dst).to_wkt1()
        (@formats.encode_base64(bytes), prj)
      }
      _ => (out_ds.to_geojson_string(), "")
    }

    let feat_list : Array[Json] = []
    for i = 0; i < out_ds.features.length(); i = i + 1 {
      let fm : Map[String, Json] = Map([])
      fm["name"] = Json::string(out_ds.features[i].name)
      fm["kind"] = Json::string(out_ds.features[i].kind)
      feat_list.push(Json::object(fm))
    }

    let src_crs_obj = @moonproj.CRS::from_str(eff_src)
    let m : Map[String, Json] = Map([])
    m["format"] = Json::string(ds.format)
    m["detected_crs"] = Json::string(
      "\{src_crs_obj.proj_name()} / \{src_crs_obj.datum().name}",
    )
    m["detected_prj"] = Json::string(
      if demo_prj_str != "" {
        demo_prj_str
      } else {
        prj_wkt
      },
    )
    m["shp_bytes"] = Json::number(demo_shp_bytes_len.to_double())
    m["feature_count"] = Json::number(st.feature_count.to_double())
    m["vertex_count"] = Json::number(st.vertex_count.to_double())
    m["length_km"] = Json::number(st.length_km)
    m["area_km2"] = Json::number(st.area_km2)
    m["has_elevation"] = Json::boolean(st.has_elevation)
    m["min_ele"] = Json::number(st.min_ele)
    m["max_ele"] = Json::number(st.max_ele)
    m["elev_gain_m"] = Json::number(st.elev_gain_m)
    m["bbox"] = Json::array([
      Json::number(st.min_x),
      Json::number(st.min_y),
      Json::number(st.max_x),
      Json::number(st.max_y),
    ])
    m["features"] = Json::array(feat_list)
    m["wgs84_geojson"] = wgs_ds.to_geojson()
    m["output"] = Json::string(out_text)
    m["output_prj"] = Json::string(out_prj)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}
