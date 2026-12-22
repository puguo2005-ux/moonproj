///|
/// High-level facade for `moonproj`.
/// Day 1 exposes ellipsoid & datum transformation entry points;
/// Day 2-7 will add `CRS`, `Transformer`, `projections`, `parser`, `registry`, `china`, and `geojson`.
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
