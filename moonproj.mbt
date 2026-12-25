///|
/// `moonproj` — Pure MoonBit Cartographic Projection, 3-Axis Spherical Rotation,
/// Spherical/Antimeridian/Lobe Clipping, Adaptive Great-Circle Resampling,
/// Tissot/Airy-Kavrayskiy Distortion Auditing & Headless SVG Vector Map Compiler.
///
/// Ecosystem Synergy (Zero Duplication):
/// - Engineering CRS parsing (EPSG/WKT2/PROJ) & datum transforms delegate to `wuhaiting321/mooncrs`.
/// - Ellipsoidal Karney geodesics, rhumb lines, polygon areas & China offsets delegate to `ChrisTu117/moongeodesy`.
/// - `moonproj` owns the 100% unique cartographic visualization, clipping, resampling, distortion & SVG stack.

///|
pub let version : String = "0.2.0"

///|
/// Construct a strongly-typed cartographic projection parameter bundle.
pub fn params(
  proj : String,
  lon_0~ : Double = 0.0,
  lat_0~ : Double = 0.0,
  gamma~ : Double = 0.0,
  lat_1? : Double,
  lat_2? : Double,
  lat_ts? : Double,
  k_0~ : Double = 1.0,
  x_0~ : Double = 0.0,
  y_0~ : Double = 0.0,
  to_meter~ : Double = 1.0,
) -> @types.ProjParams {
  @types.ProjParams::new(
    proj,
    lon_0~,
    lat_0~,
    gamma~,
    lat_1?,
    lat_2?,
    lat_ts?,
    k_0~,
    x_0~,
    y_0~,
    to_meter~,
  )
}

///|
/// Instantiate a 3-axis rotatable cartographic projection across all 27 supported projections.
pub fn projection(
  p : @types.ProjParams,
) -> @projections.CartoProjection raise @types.ProjError {
  @projections.CartoProjection::from_params(p)
}

///|
/// Build a 3-axis spherical Euler rotation centered at `(center_lon, center_lat)` with roll `roll_gamma`.
pub fn rotation_from_center(
  center_lon : Double,
  center_lat~ : Double = 0.0,
  roll_gamma~ : Double = 0.0,
) -> @rotation.Rotation3D {
  @rotation.Rotation3D::from_center(center_lon, center_lat~, roll_gamma~)
}

///|
/// Compute local Tissot indicatrix & scale/angle/area distortion factors at `(lon_deg, lat_deg)`.
pub fn distortion_at(
  p : @types.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
) -> @distortion.DistortionFactors raise @types.ProjError {
  @distortion.compute_factors(p, lon_deg, lat_deg)
}

///|
/// Audit regional distortion across `[lon_min, lon_max] × [lat_min, lat_max]` using
/// area-weighted Airy-Kavrayskiy numerical integration.
pub fn audit_region(
  p : @types.ProjParams,
  lon_min : Double,
  lat_min : Double,
  lon_max : Double,
  lat_max : Double,
  step_deg~ : Double = 10.0,
) -> @distortion.RegionAudit {
  @distortion.audit_region(p, lon_min, lat_min, lon_max, lat_max, step_deg~)
}

///|
/// Automatically audit and rank 21 cartographic projections for a geographic bounding box
/// (`priority`: `"balanced"`, `"equal-area"`, or `"conformal"`).
pub fn rank_projections(
  lon_min : Double,
  lat_min : Double,
  lon_max : Double,
  lat_max : Double,
  step_deg~ : Double = 12.0,
  priority~ : String = "balanced",
) -> Array[@distortion.RegionAudit] {
  @distortion.rank_projections_for_region(
    lon_min,
    lat_min,
    lon_max,
    lat_max,
    step_deg~,
    priority~,
  )
}

///|
/// Audit cartographic distortion strictly inside an arbitrary geographic study polygon
/// using cos(phi) area-weighted Airy-Kavrayskiy numerical integration.
pub fn audit_polygon(
  p : @types.ProjParams,
  polygon_ring : Array[@types.Coord2D],
  step_deg~ : Double = 2.0,
) -> @distortion.RegionAudit {
  @distortion.audit_polygon_region(p, polygon_ring, step_deg~)
}

///|
/// Auto-Cartographer: automatically optimize `(lon_0, lat_0, gamma)` or `(lon_0, lat_1, lat_2)`
/// to minimize polygon-masked Airy-Kavrayskiy distortion over an arbitrary geographic region.
pub fn optimize_projection(
  proj_id : String,
  polygon_ring : Array[@types.Coord2D],
  step_deg~ : Double = 2.0,
) -> @distortion.OptimizedProjection {
  @distortion.optimize_projection_for_polygon(proj_id, polygon_ring, step_deg~)
}

///|
/// Clip, adaptively resample, and project a closed geographic polygon ring.
pub fn clip_and_project_polygon(
  p : @types.ProjParams,
  ring : Array[@types.Coord2D],
  tolerance_m~ : Double = 35000.0,
) -> Array[Array[@types.Coord2D]] raise @types.ProjError {
  @render.clip_and_project_polygon(p, ring, tolerance_m~)
}

///|
/// Compile a standalone publication-grade SVG vector map in pure MoonBit (zero DOM / FFI).
pub fn render_svg_map(
  p : @types.ProjParams,
  features : Array[@types.CartoFeature],
  config~ : @render.SvgMapConfig = @render.SvgMapConfig::default(),
) -> String raise @types.ProjError {
  @render.render_svg_map(p, features, config~)
}

///|
/// Classify a numeric dataset into thematic choropleth breaks using Fisher-Jenks DP,
/// Quantile, Equal-Interval, or Custom thresholds with ColorBrewer / Viridis ramps.
pub fn classify_values(
  values : Array[Double],
  num_classes~ : Int32 = 5,
  scheme~ : @render.ClassMethod = @render.ClassMethod::Jenks,
  ramp~ : @render.ColorRamp = @render.ColorRamp::YlGnBu,
) -> @render.ClassBreaks {
  @render.classify_values(values, num_classes~, scheme~, ramp~)
}

///|
/// Classify thematic feature values and compile a publication-grade choropleth SVG map
/// (with stepped color legend, dynamic ground scale bar, convergence compass, and neatline).
pub fn render_choropleth_svg(
  p : @types.ProjParams,
  features : Array[@types.CartoFeature],
  spec : @render.ChoroplethSpec,
  config~ : @render.SvgMapConfig = @render.SvgMapConfig::default(),
) -> (String, @render.ClassBreaks) raise @types.ProjError {
  @render.render_choropleth_svg(p, features, spec, config~)
}

///|
/// Generate configurable global graticule lines (meridians, parallels, equator, tropics, polar circles).
pub fn graticule(
  step_lon~ : Double = 30.0,
  step_lat~ : Double = 30.0,
) -> @resample.GraticuleLines {
  @resample.generate_graticule(step_lon~, step_lat~)
}

///|
/// Transform an engineering CRS coordinate (`EPSG:xxxx`, WKT2, PROJ) via `wuhaiting321/mooncrs`
/// and return its coordinate + official accuracy `TransformationReport`.
pub fn mooncrs_transform(
  src_crs : String,
  dst_crs : String,
  x : Double,
  y : Double,
) -> @interop.CrsReportResult raise @types.ProjError {
  @interop.mooncrs_transform_with_report(src_crs, dst_crs, x, y)
}

///|
/// Compute WGS84 Karney geodesic vs rhumb-line route analysis via `ChrisTu117/moongeodesy`.
pub fn geodesic_route(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
  steps~ : Int32 = 96,
) -> @interop.RouteAnalysis {
  @interop.geodesic_route_analysis(lon1, lat1, lon2, lat2, steps~)
}

///|
/// List all 29 built-in cartographic projection IDs.
pub fn list_projections() -> Array[String] {
  [
    "eqearth", "wintri", "natearth", "natearth2", "spilhaus", "kav7", "robin", "goode",
    "hammer", "aitoff", "moll", "eck4", "sinu", "vandg", "ortho", "laea", "aeqd",
    "stere", "gnom", "aea", "lcc", "eqdc", "poly", "merc", "tmerc", "cea", "eqc",
    "cass", "longlat",
  ]
}

///|
/// Re-export spherical polygon clipping (including holed polygons & winding normalization).
pub fn clip_polygon_circle(
  ring : Array[@types.Coord2D],
  rot : @rotation.Rotation3D,
  clip_angle_deg : Double,
) -> Array[Array[@types.Coord2D]] {
  @clip.clip_polygon_circle(ring, rot, clip_angle_deg)
}

///|
/// Normalize winding order of a `SphericalPolygon` (CCW exterior, CW interior holes).
pub fn normalize_spherical_polygon(
  poly : @clip.SphericalPolygon,
) -> @clip.SphericalPolygon {
  @clip.normalize_spherical_polygon(poly)
}

///|
/// Clip a holed `SphericalPolygon` against a spherical small-circle horizon (`clip_angle_deg`).
pub fn clip_spherical_polygon_circle(
  poly : @clip.SphericalPolygon,
  rot : @rotation.Rotation3D,
  clip_angle_deg : Double,
) -> Array[@clip.SphericalPolygon] {
  @clip.clip_spherical_polygon_circle(poly, rot, clip_angle_deg)
}
