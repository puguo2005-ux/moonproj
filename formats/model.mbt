///|
/// A 2D or 3D vector vertex `(x, y, z?)` used across GPX, KML, and ESRI Shapefile datasets.
#derive(Eq, Debug)
pub(all) struct VecPoint {
  x : Double
  y : Double
  z : Double?
}

///|
pub fn VecPoint::new(x : Double, y : Double, z? : Double) -> VecPoint {
  { x, y, z, }
}

///|
/// Unified geometry enum bridging GPX, KML, ESRI Shapefile, and GeoJSON.
#derive(Eq, Debug)
pub(all) enum VecGeometry {
  Point(VecPoint)
  MultiPoint(Array[VecPoint])
  LineString(Array[VecPoint])
  MultiLineString(Array[Array[VecPoint]])
  Polygon(Array[Array[VecPoint]])
  MultiPolygon(Array[Array[Array[VecPoint]]])
}

///|
/// A named vector feature with format-specific category (`wpt`, `trk`, `rte`, `placemark`, `shp_polygon`, ...).
#derive(Eq, Debug)
pub(all) struct VecFeature {
  name : String
  kind : String
  geometry : VecGeometry
}

///|
/// Unified vector dataset returned by `parse_gpx`, `parse_kml`, and `parse_shapefile`.
#derive(Eq, Debug)
pub(all) struct VectorDataset {
  format : String
  crs_hint : String
  features : Array[VecFeature]
}

///|
/// Geometric, elevation, and WGS84 ellipsoidal summary statistics for a `VectorDataset`.
#derive(Eq, Debug)
pub(all) struct VectorStats {
  feature_count : Int32
  vertex_count : Int32
  min_x : Double
  min_y : Double
  max_x : Double
  max_y : Double
  length_km : Double
  area_km2 : Double
  has_elevation : Bool
  min_ele : Double
  max_ele : Double
  elev_gain_m : Double
}

///|
fn map_point(
  pt : VecPoint,
  f : (Double, Double) -> (Double, Double) raise @types.ProjError,
) -> VecPoint raise @types.ProjError {
  let (nx, ny) = f(pt.x, pt.y)
  { x: nx, y: ny, z: pt.z, }
}

///|
fn map_ring(
  pts : Array[VecPoint],
  f : (Double, Double) -> (Double, Double) raise @types.ProjError,
) -> Array[VecPoint] raise @types.ProjError {
  let out : Array[VecPoint] = []
  for i = 0; i < pts.length(); i = i + 1 {
    out.push(map_point(pts[i], f))
  }
  out
}

///|
fn map_rings(
  rings : Array[Array[VecPoint]],
  f : (Double, Double) -> (Double, Double) raise @types.ProjError,
) -> Array[Array[VecPoint]] raise @types.ProjError {
  let out : Array[Array[VecPoint]] = []
  for i = 0; i < rings.length(); i = i + 1 {
    out.push(map_ring(rings[i], f))
  }
  out
}

///|
fn map_geom(
  g : VecGeometry,
  f : (Double, Double) -> (Double, Double) raise @types.ProjError,
) -> VecGeometry raise @types.ProjError {
  match g {
    Point(p) => Point(map_point(p, f))
    MultiPoint(ps) => MultiPoint(map_ring(ps, f))
    LineString(ps) => LineString(map_ring(ps, f))
    MultiLineString(ls) => MultiLineString(map_rings(ls, f))
    Polygon(rs) => Polygon(map_rings(rs, f))
    MultiPolygon(polys) => {
      let out : Array[Array[Array[VecPoint]]] = []
      for i = 0; i < polys.length(); i = i + 1 {
        out.push(map_rings(polys[i], f))
      }
      MultiPolygon(out)
    }
  }
}

///|
/// Reproject all coordinates in this dataset from `src_crs` into `dst_crs`.
pub fn VectorDataset::transform(
  self : VectorDataset,
  src_crs : String,
  dst_crs : String,
) -> VectorDataset raise @types.ProjError {
  let tf = @moonproj.Transformer::from_str(src_crs, dst_crs)
  let out : Array[VecFeature] = []
  for i = 0; i < self.features.length(); i = i + 1 {
    let feat = self.features[i]
    let g = map_geom(feat.geometry, (x, y) => {
      let p = tf.forward(x, y)
      (p.x, p.y)
    })
    out.push({ name: feat.name, kind: feat.kind, geometry: g, })
  }
  { format: self.format, crs_hint: dst_crs, features: out, }
}

///|
/// Apply China datum offset / de-obfuscation across all geographic coordinates in the dataset.
/// Supported `mode`: `"none"`, `"wgs84_to_gcj02"`, `"gcj02_to_wgs84"`, `"wgs84_to_bd09"`, `"bd09_to_wgs84"`, `"gcj02_to_bd09"`, `"bd09_to_gcj02"`.
pub fn VectorDataset::apply_china_transform(
  self : VectorDataset,
  mode : String,
) -> VectorDataset raise @types.ProjError {
  if mode == "" || mode == "none" {
    return self
  }
  let out : Array[VecFeature] = []
  for i = 0; i < self.features.length(); i = i + 1 {
    let feat = self.features[i]
    let g = map_geom(feat.geometry, (lon, lat) => {
      let p = match mode {
        "wgs84_to_gcj02" => @china.wgs84_to_gcj02(lon, lat)
        "gcj02_to_wgs84" => @china.gcj02_to_wgs84(lon, lat)
        "wgs84_to_bd09" => @china.wgs84_to_bd09(lon, lat)
        "bd09_to_wgs84" => @china.bd09_to_wgs84(lon, lat)
        "gcj02_to_bd09" => @china.gcj02_to_bd09(lon, lat)
        "bd09_to_gcj02" => @china.bd09_to_gcj02(lon, lat)
        other =>
          raise @types.ProjError::InvalidParameter(
            "unknown china transform mode: \{other}",
          )
      }
      (p.x, p.y)
    })
    out.push({ name: feat.name, kind: feat.kind, geometry: g, })
  }
  { format: self.format, crs_hint: "EPSG:4326", features: out, }
}

///|
fn point_to_json(p : VecPoint) -> Json {
  match p.z {
    Some(z) =>
      Json::array([Json::number(p.x), Json::number(p.y), Json::number(z)])
    None => Json::array([Json::number(p.x), Json::number(p.y)])
  }
}

///|
fn ring_to_json(pts : Array[VecPoint]) -> Json {
  let arr : Array[Json] = []
  for i = 0; i < pts.length(); i = i + 1 {
    arr.push(point_to_json(pts[i]))
  }
  Json::array(arr)
}

///|
fn rings_to_json(rings : Array[Array[VecPoint]]) -> Json {
  let arr : Array[Json] = []
  for i = 0; i < rings.length(); i = i + 1 {
    arr.push(ring_to_json(rings[i]))
  }
  Json::array(arr)
}

///|
/// Convert a `VectorDataset` into an RFC 7946 GeoJSON `FeatureCollection` `Json` value.
pub fn VectorDataset::to_geojson(self : VectorDataset) -> Json {
  let feats : Array[Json] = []
  for i = 0; i < self.features.length(); i = i + 1 {
    let f = self.features[i]
    let gm : Map[String, Json] = Map([])
    match f.geometry {
      Point(p) => {
        gm["type"] = Json::string("Point")
        gm["coordinates"] = point_to_json(p)
      }
      MultiPoint(ps) => {
        gm["type"] = Json::string("MultiPoint")
        gm["coordinates"] = ring_to_json(ps)
      }
      LineString(ps) => {
        gm["type"] = Json::string("LineString")
        gm["coordinates"] = ring_to_json(ps)
      }
      MultiLineString(ls) => {
        gm["type"] = Json::string("MultiLineString")
        gm["coordinates"] = rings_to_json(ls)
      }
      Polygon(rs) => {
        gm["type"] = Json::string("Polygon")
        gm["coordinates"] = rings_to_json(rs)
      }
      MultiPolygon(polys) => {
        gm["type"] = Json::string("MultiPolygon")
        let pa : Array[Json] = []
        for k = 0; k < polys.length(); k = k + 1 {
          pa.push(rings_to_json(polys[k]))
        }
        gm["coordinates"] = Json::array(pa)
      }
    }
    let props : Map[String, Json] = Map([])
    props["name"] = Json::string(f.name)
    props["kind"] = Json::string(f.kind)
    let fm : Map[String, Json] = Map([])
    fm["type"] = Json::string("Feature")
    fm["properties"] = Json::object(props)
    fm["geometry"] = Json::object(gm)
    feats.push(Json::object(fm))
  }
  let fc : Map[String, Json] = Map([])
  fc["type"] = Json::string("FeatureCollection")
  fc["features"] = Json::array(feats)
  Json::object(fc)
}

///|
/// Serialize a `VectorDataset` to a pretty-printed RFC 7946 GeoJSON string.
pub fn VectorDataset::to_geojson_string(self : VectorDataset) -> String {
  self.to_geojson().stringify(indent=2)
}

///|
/// Compute dataset statistics. When `is_geographic` is `true`, computes exact WGS84
/// ellipsoidal line lengths (km) and polygon areas (km²).
pub fn VectorDataset::stats(
  self : VectorDataset,
  is_geographic~ : Bool = true,
) -> VectorStats {
  let wgs = @types.Ellipsoid::wgs84()
  let mut vertex_count = 0
  let mut min_x = 1.0e308
  let mut min_y = 1.0e308
  let mut max_x = -1.0e308
  let mut max_y = -1.0e308
  let mut length_m = 0.0
  let mut area_m2 = 0.0
  let mut has_ele = false
  let mut min_ele = 1.0e308
  let mut max_ele = -1.0e308
  let mut elev_gain_m = 0.0

  fn visit_pt(p : VecPoint) -> Unit {
    vertex_count = vertex_count + 1
    if p.x < min_x {
      min_x = p.x
    }
    if p.y < min_y {
      min_y = p.y
    }
    if p.x > max_x {
      max_x = p.x
    }
    if p.y > max_y {
      max_y = p.y
    }
    match p.z {
      Some(z) => {
        has_ele = true
        if z < min_ele {
          min_ele = z
        }
        if z > max_ele {
          max_ele = z
        }
      }
      None => ()
    }
  }

  fn visit_line(pts : Array[VecPoint]) -> Unit {
    for i = 0; i < pts.length(); i = i + 1 {
      visit_pt(pts[i])
      if i > 0 {
        let a = pts[i - 1]
        let b = pts[i]
        if is_geographic {
          length_m = length_m +
            @geodesic.inverse(a.x, a.y, b.x, b.y, wgs).distance_m
        } else {
          let dx = b.x - a.x
          let dy = b.y - a.y
          length_m = length_m + (dx * dx + dy * dy).sqrt()
        }
        match (a.z, b.z) {
          (Some(za), Some(zb)) if zb > za =>
            elev_gain_m = elev_gain_m + (zb - za)
          _ => ()
        }
      }
    }
  }

  fn visit_poly(rings : Array[Array[VecPoint]]) -> Unit {
    for r = 0; r < rings.length(); r = r + 1 {
      let ring = rings[r]
      let coords : Array[@types.Coord2D] = []
      for i = 0; i < ring.length(); i = i + 1 {
        visit_pt(ring[i])
        coords.push(@types.Coord2D::new(ring[i].x, ring[i].y))
      }
      if is_geographic && coords.length() >= 3 {
        let a = @geodesic.polygon_area_m2(coords, wgs)
        if r == 0 {
          area_m2 = area_m2 + a
        } else {
          area_m2 = area_m2 - a
        }
        length_m = length_m + @geodesic.polygon_perimeter_m(coords, wgs)
      }
    }
  }

  for i = 0; i < self.features.length(); i = i + 1 {
    match self.features[i].geometry {
      Point(p) => visit_pt(p)
      MultiPoint(ps) =>
        for j = 0; j < ps.length(); j = j + 1 {
          visit_pt(ps[j])
        }
      LineString(ps) => visit_line(ps)
      MultiLineString(ls) =>
        for j = 0; j < ls.length(); j = j + 1 {
          visit_line(ls[j])
        }
      Polygon(rs) => visit_poly(rs)
      MultiPolygon(polys) =>
        for j = 0; j < polys.length(); j = j + 1 {
          visit_poly(polys[j])
        }
    }
  }

  if vertex_count == 0 {
    min_x = 0.0
    min_y = 0.0
    max_x = 0.0
    max_y = 0.0
  }
  if !has_ele {
    min_ele = 0.0
    max_ele = 0.0
  }
  if area_m2 < 0.0 {
    area_m2 = area_m2.abs()
  }
  {
    feature_count: self.features.length(),
    vertex_count,
    min_x,
    min_y,
    max_x,
    max_y,
    length_km: length_m / 1000.0,
    area_km2: area_m2 / 1.0e6,
    has_elevation: has_ele,
    min_ele,
    max_ele,
    elev_gain_m,
  }
}
