///|
/// Real MoonBit GIS Ecosystem Interoperability Bridge:
/// Zero re-implementation of engineering CRS parsing/datum transforms or ellipsoidal geodesics/China offsets!
/// - Delegates EPSG / WKT2 / PROJ parsing, datum transforms & accuracy reports to `wuhaiting321/mooncrs`.
/// - Delegates Karney ellipsoidal geodesics, rhumb lines, polygon areas & WGS84/GCJ-02/BD-09 to `ChrisTu117/moongeodesy`.
/// - Composes them seamlessly with `moonproj`'s 27-projection cartographic, 3-axis rotation, clipping & SVG engine.

///|
#derive(Debug, Eq)
pub(all) struct CrsReportResult {
  x : Double
  y : Double
  operation_code : String
  operation_name : String
  accuracy_text : String
  is_clean : Bool
  warnings : Array[String]
  report_text : String
}

///|
/// Execute an engineering CRS transformation (`EPSG:xxxx`, WKT2, or PROJ string) via `wuhaiting321/mooncrs`
/// and return the transformed coordinate along with its official accuracy & area-of-use `TransformationReport`.
pub fn mooncrs_transform_with_report(
  src_crs_def : String,
  dst_crs_def : String,
  x : Double,
  y : Double,
) -> CrsReportResult raise @types.ProjError {
  try {
    let from = @crs.parse(src_crs_def)
    let to = @crs.parse(dst_crs_def)
    let (ox, oy, report) = @crs.transform_report(from, to, x, y)
    {
      x: ox,
      y: oy,
      operation_code: report.operation.code,
      operation_name: report.operation.name,
      accuracy_text: report.operation.accuracy_text(),
      is_clean: report.is_clean(),
      warnings: report.warnings,
      report_text: report.to_text(),
    }
  } catch {
    e => raise @types.ProjError::InvalidParameter(e.message())
  }
}

///|
/// End-to-end Ecosystem Composition Pipeline:
/// Ingest a coordinate in ANY engineering CRS (`EPSG:4547`, `EPSG:32650`, WKT2, PROJ) via `wuhaiting321/mooncrs`
/// -> normalize to WGS84 (`EPSG:4326`) with transformation audit report -> project into `moonproj`'s
/// thematic / interrupted / 3-axis rotated cartographic projection!
pub fn engineering_to_cartographic(
  src_crs_def : String,
  x : Double,
  y : Double,
  carto_params : @types.ProjParams,
) -> (@types.Coord2D, @types.Coord2D, CrsReportResult) raise @types.ProjError {
  let wgs_report = mooncrs_transform_with_report(src_crs_def, "EPSG:4326", x, y)
  let geo = @types.Coord2D::new(wgs_report.x, wgs_report.y)
  let cproj = @projections.CartoProjection::from_params(carto_params)
  let projected = cproj.forward_deg(geo.x, geo.y)
  (geo, projected, wgs_report)
}

///|
#derive(Debug, Eq)
pub(all) struct RouteAnalysis {
  geodesic_km : Double
  rhumb_km : Double
  saved_km : Double
  saved_pct : Double
  initial_azimuth_deg : Double
  final_azimuth_deg : Double
  rhumb_azimuth_deg : Double
  geodesic_points : Array[@types.Coord2D]
  rhumb_points : Array[@types.Coord2D]
}

///|
/// Compute WGS84 Karney geodesic vs rhumb-line (loxodrome) route comparison and densified path points
/// by directly delegating ellipsoidal math to `ChrisTu117/moongeodesy/geodesic`.
pub fn geodesic_route_analysis(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
  steps~ : Int32 = 96,
) -> RouteAnalysis {
  let n = if steps < 8 { 8 } else { steps }
  let g = @geodesic.Geodesic::wgs84()
  let r = @geodesic.Rhumb::wgs84()

  // Note: ChrisTu117/moongeodesy uses (lat, lon) argument order
  let ginv = g.inverse(lat1, lon1, lat2, lon2)
  let rinv = r.inverse(lat1, lon1, lat2, lon2)
  let gline = g.inverse_line(lat1, lon1, lat2, lon2)
  let rline = r.line(lat1, lon1, rinv.azi12)

  let geo_pts : Array[@types.Coord2D] = []
  let rhumb_pts : Array[@types.Coord2D] = []
  for i = 0; i <= n; i = i + 1 {
    let frac = i.to_double() / n.to_double()
    let gp = gline.position(ginv.s12 * frac)
    geo_pts.push(@types.Coord2D::new(@types.wrap_lon_deg(gp.lon2), gp.lat2))
    let rp = rline.position(rinv.s12 * frac)
    rhumb_pts.push(@types.Coord2D::new(@types.wrap_lon_deg(rp.lon2), rp.lat2))
  }

  let g_km = ginv.s12 / 1000.0
  let r_km = rinv.s12 / 1000.0
  let saved_km = (r_km - g_km).max(0.0)
  let saved_pct = if r_km > 1.0e-9 { saved_km / r_km * 100.0 } else { 0.0 }

  {
    geodesic_km: g_km,
    rhumb_km: r_km,
    saved_km,
    saved_pct,
    initial_azimuth_deg: ginv.azi1,
    final_azimuth_deg: ginv.azi2,
    rhumb_azimuth_deg: rinv.azi12,
    geodesic_points: geo_pts,
    rhumb_points: rhumb_pts,
  }
}

///|
/// Generate a true WGS84 ellipsoidal geodesic range circle (`radius_km`) around `(lon_deg, lat_deg)`
/// via `ChrisTu117/moongeodesy/geodesic`.
pub fn geodesic_circle(
  lon_deg : Double,
  lat_deg : Double,
  radius_km : Double,
  steps~ : Int32 = 72,
) -> Array[@types.Coord2D] {
  let n = if steps < 12 { 12 } else { steps }
  let g = @geodesic.Geodesic::wgs84()
  let radius_m = radius_km * 1000.0
  let out : Array[@types.Coord2D] = []
  for i = 0; i <= n; i = i + 1 {
    let azi = 360.0 * i.to_double() / n.to_double()
    let d = g.direct(lat_deg, lon_deg, azi, radius_m)
    out.push(@types.Coord2D::new(@types.wrap_lon_deg(d.lon2), d.lat2))
  }
  out
}

///|
#derive(Debug, Eq)
pub(all) struct GeodesicAreaResult {
  area_km2 : Double
  perimeter_km : Double
  vertex_count : Int32
}

///|
/// Compute true WGS84 ellipsoidal polygon area (`km^2`) and perimeter (`km`)
/// by delegating directly to `ChrisTu117/moongeodesy/geodesic::polygon_area`.
pub fn geodesic_polygon_area(
  ring : Array[@types.Coord2D],
) -> GeodesicAreaResult {
  let g = @geodesic.Geodesic::wgs84()
  let latlons : Array[(Double, Double)] = []
  let n = ring.length()
  let limit = if n >= 2 &&
    (ring[0].x - ring[n - 1].x).abs() < 1.0e-9 &&
    (ring[0].y - ring[n - 1].y).abs() < 1.0e-9 {
    n - 1
  } else {
    n
  }
  for i = 0; i < limit; i = i + 1 {
    latlons.push((ring[i].y, ring[i].x))
  }
  let res = g.polygon_area(latlons)
  {
    area_km2: res.area.abs() / 1.0e6,
    perimeter_km: res.perimeter / 1000.0,
    vertex_count: limit,
  }
}

///|
/// Delegate China datum conversions (`wgs84_to_gcj02`, `gcj02_to_wgs84`, `wgs84_to_bd09`,
/// `bd09_to_wgs84`, `gcj02_to_bd09`, `bd09_to_gcj02`) directly to `ChrisTu117/moongeodesy/cn`.
pub fn china_convert(
  mode : String,
  lon_deg : Double,
  lat_deg : Double,
) -> @types.Coord2D raise @types.ProjError {
  let p = @cn.LatLon::new(lat_deg, lon_deg)
  let out = match mode {
    "wgs84_to_gcj02" => @cn.wgs84_to_gcj02(p)
    "gcj02_to_wgs84" => @cn.gcj02_to_wgs84(p)
    "wgs84_to_bd09" => @cn.wgs84_to_bd09(p)
    "bd09_to_wgs84" => @cn.bd09_to_wgs84(p)
    "gcj02_to_bd09" => @cn.gcj02_to_bd09(p)
    "bd09_to_gcj02" => @cn.bd09_to_gcj02(p)
    other =>
      raise @types.ProjError::InvalidParameter(
        "unknown china_convert mode: " + other,
      )
  }
  @types.Coord2D::new(out.lon, out.lat)
}
