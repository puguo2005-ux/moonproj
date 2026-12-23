///|
/// Coordinate Reference System combining parsed PROJ parameters and an instantiated projection.
#derive(Debug, Eq)
pub struct CRS {
  params : @parser.ProjParams
  projection : @projections.Projection
}

///|
/// Construct a `CRS` from a PROJ string (e.g. `"+proj=utm +zone=50 +datum=WGS84"`).
pub fn CRS::from_proj(proj_str : String) -> CRS raise @types.ProjError {
  let params = @parser.parse_proj(proj_str)
  let projection = @projections.Projection::from_params(params)
  { params, projection, }
}

///|
/// Construct a `CRS` from a supported EPSG integer code (e.g. `4326`, `3857`, `32650`, `4527`).
pub fn CRS::from_epsg(code : Int32) -> CRS raise @types.ProjError {
  let params = @registry.lookup_epsg(code)
  let projection = @projections.Projection::from_params(params)
  { params, projection, }
}

///|
/// Construct a `CRS` from an OGC WKT1 / ESRI `.prj` string (`GEOGCS[...]` or `PROJCS[...]`).
pub fn CRS::from_wkt1(wkt_str : String) -> CRS raise @types.ProjError {
  let params = @wkt.parse_wkt1(wkt_str)
  let projection = @projections.Projection::from_params(params)
  { params, projection, }
}

///|
/// Serialize this `CRS` into an OGC WKT1 (`.prj`) string.
pub fn CRS::to_wkt1(self : CRS, name? : String) -> String {
  @wkt.to_wkt1(self.params, name?)
}

///|
/// Construct a `CRS` from an ISO 19162:2019 WKT2 string (`GEOGCRS[...]` or `PROJCRS[...]`).
pub fn CRS::from_wkt2(wkt2_str : String) -> CRS raise @types.ProjError {
  let params = @wkt.parse_wkt2(wkt2_str)
  let projection = @projections.Projection::from_params(params)
  { params, projection, }
}

///|
/// Serialize this `CRS` into an ISO 19162:2019 WKT2 string.
pub fn CRS::to_wkt2(self : CRS, name? : String) -> String {
  @wkt.to_wkt2(self.params, name?)
}

///|
/// Construct a `CRS` from an OGC PROJJSON string.
pub fn CRS::from_projjson(json_str : String) -> CRS raise @types.ProjError {
  let params = @wkt.parse_projjson(json_str)
  let projection = @projections.Projection::from_params(params)
  { params, projection, }
}

///|
/// Serialize this `CRS` into an OGC PROJJSON string.
pub fn CRS::to_projjson(self : CRS, name? : String, indent? : Int32) -> String {
  @wkt.to_projjson_string(self.params, name?, indent?)
}

///|
/// Construct a `CRS` from any supported specification format:
/// EPSG (`"EPSG:4326"`, `"4548"`), PROJ (`"+proj=..."`),
/// WKT1 (`"GEOGCS[...]"`, `"PROJCS[...]"`),
/// WKT2 (`"GEOGCRS[...]"`, `"PROJCRS[...]"`), or PROJJSON (`"{...}"`).
pub fn CRS::from_str(spec : String) -> CRS raise @types.ProjError {
  let trimmed = spec.trim().to_owned()
  if trimmed.has_prefix("+") {
    CRS::from_proj(trimmed)
  } else if trimmed.has_prefix("{") {
    CRS::from_projjson(trimmed)
  } else if trimmed.has_prefix("PROJCRS") ||
    trimmed.has_prefix("GEOGCRS") ||
    trimmed.has_prefix("GEODCRS") ||
    trimmed.has_prefix("projcrs") ||
    trimmed.has_prefix("geogcrs") {
    CRS::from_wkt2(trimmed)
  } else if trimmed.has_prefix("PROJCS") ||
    trimmed.has_prefix("GEOGCS") ||
    trimmed.has_prefix("projcs") ||
    trimmed.has_prefix("geogcs") {
    CRS::from_wkt1(trimmed)
  } else {
    let params = @registry.lookup_epsg_str(trimmed)
    let projection = @projections.Projection::from_params(params)
    { params, projection, }
  }
}

///|
pub fn CRS::is_geographic(self : CRS) -> Bool {
  self.projection.is_geographic()
}

///|
pub fn CRS::proj_name(self : CRS) -> String {
  self.params.proj
}

///|
pub fn CRS::datum(self : CRS) -> @types.Datum {
  self.params.datum
}

///|
fn has_null_nadgrids(params : @parser.ProjParams) -> Bool {
  match params.raw.get("nadgrids") {
    Some(v) => v == "@null"
    None => false
  }
}

///|
/// Reusable coordinate transformation pipeline between a source `CRS` and target `CRS`.
#derive(Debug, Eq)
pub struct Transformer {
  src : CRS
  dst : CRS
  need_datum_shift : Bool
}

///|
/// Build a `Transformer` between `src` and `dst`.
/// Respects PROJ `+nadgrids=@null` convention (e.g. EPSG:3857 WebMercator skips ellipsoid shift).
pub fn Transformer::new(src : CRS, dst : CRS) -> Transformer {
  let skip_shift = has_null_nadgrids(src.params) ||
    has_null_nadgrids(dst.params) ||
    src.params.datum == dst.params.datum
  { src, dst, need_datum_shift: !skip_shift, }
}

///|
/// Convenience constructor from two EPSG codes.
pub fn Transformer::from_epsg(
  src_epsg : Int32,
  dst_epsg : Int32,
) -> Transformer raise @types.ProjError {
  Transformer::new(CRS::from_epsg(src_epsg), CRS::from_epsg(dst_epsg))
}

///|
/// Convenience constructor from two EPSG or PROJ strings.
pub fn Transformer::from_str(
  src_spec : String,
  dst_spec : String,
) -> Transformer raise @types.ProjError {
  Transformer::new(CRS::from_str(src_spec), CRS::from_str(dst_spec))
}

///|
/// Transform a single 2D coordinate from `src` CRS to `dst` CRS.
/// Geographic CRSs use `(lon_deg, lat_deg)`; projected CRSs use `(x, y)` in CRS units.
pub fn Transformer::forward(
  self : Transformer,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let geo = self.src.projection.inverse_deg(x, y)
  let shifted = if self.need_datum_shift {
    let g = @datum.transform_datum_deg(
      geo.x,
      geo.y,
      0.0,
      self.src.params.datum,
      self.dst.params.datum,
    )
    @types.Coord2D::new(g.x, g.y)
  } else {
    geo
  }
  self.dst.projection.forward_deg(shifted.x, shifted.y)
}

///|
/// Transform a single 2D coordinate in reverse, from `dst` CRS back to `src` CRS.
pub fn Transformer::inverse(
  self : Transformer,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let geo = self.dst.projection.inverse_deg(x, y)
  let shifted = if self.need_datum_shift {
    let g = @datum.transform_datum_deg(
      geo.x,
      geo.y,
      0.0,
      self.dst.params.datum,
      self.src.params.datum,
    )
    @types.Coord2D::new(g.x, g.y)
  } else {
    geo
  }
  self.src.projection.forward_deg(shifted.x, shifted.y)
}

///|
/// Batch forward transformation across an array of 2D coordinates.
pub fn Transformer::forward_batch(
  self : Transformer,
  coords : Array[@types.Coord2D],
) -> Array[@types.Coord2D] raise @types.ProjError {
  let out : Array[@types.Coord2D] = []
  for i = 0; i < coords.length(); i = i + 1 {
    let p = coords[i]
    out.push(self.forward(p.x, p.y))
  }
  out
}

///|
/// Batch inverse transformation across an array of 2D coordinates.
pub fn Transformer::inverse_batch(
  self : Transformer,
  coords : Array[@types.Coord2D],
) -> Array[@types.Coord2D] raise @types.ProjError {
  let out : Array[@types.Coord2D] = []
  for i = 0; i < coords.length(); i = i + 1 {
    let p = coords[i]
    out.push(self.inverse(p.x, p.y))
  }
  out
}

///|
/// One-shot coordinate transformation between two EPSG or PROJ CRS specifications.
pub fn transform(
  src_spec : String,
  dst_spec : String,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let tf = Transformer::from_str(src_spec, dst_spec)
  tf.forward(x, y)
}

///|
pub fn geodetic_to_ecef_wgs84(
  lon_deg : Double,
  lat_deg : Double,
  h : Double,
) -> @types.Coord3D {
  @datum.geodetic_to_ecef_deg(lon_deg, lat_deg, h, @types.Ellipsoid::wgs84())
}

///|
pub fn ecef_to_geodetic_wgs84(ecef : @types.Coord3D) -> @types.Coord3D {
  @datum.ecef_to_geodetic_deg(ecef, @types.Ellipsoid::wgs84())
}

///|
pub fn transform_datum_deg(
  lon_deg : Double,
  lat_deg : Double,
  h : Double,
  from_datum : @types.Datum,
  to_datum : @types.Datum,
) -> @types.Coord3D {
  @datum.transform_datum_deg(lon_deg, lat_deg, h, from_datum, to_datum)
}

///|
/// Format a decimal degree coordinate into canonical Degrees-Minutes-Seconds (`"39°54'33.48\"N"`).
pub fn format_dms(
  deg : Double,
  is_lat : Bool,
  precision~ : Int32 = 2,
) -> String {
  @parser.format_dms(deg, is_lat, precision~)
}

///|
/// Parse either decimal degrees or a DMS string (`"39°54'33.48\"N"`, `"116d23m50.6sE"`) into decimal degrees.
pub fn parse_dms(raw : String) -> Double raise @types.ProjError {
  @parser.parse_dms(raw)
}

///|
/// Search the built-in 450+ EPSG catalog by code, title, region, or PROJ keyword.
pub fn search_epsg(
  query : String,
  limit~ : Int32 = 25,
) -> Array[@registry.EpsgInfo] {
  @registry.search_epsg(query, limit~)
}

///|
/// Recommend optimal local, regional, and global EPSG CRSs for a given WGS84 `(lon_deg, lat_deg)`.
pub fn recommend_epsg(
  lon_deg : Double,
  lat_deg : Double,
) -> Array[@registry.EpsgInfo] {
  @registry.recommend_epsg_for_lonlat(lon_deg, lat_deg)
}
