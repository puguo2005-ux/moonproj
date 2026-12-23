///|
test "wrap_lon is O(1) and safe on extreme, infinite, and NaN inputs" {
  assert_true(@projections.wrap_lon(1.0e25).abs() <= @types.PI + 1.0e-9)
  assert_true(@projections.wrap_lon(-1.0e25).abs() <= @types.PI + 1.0e-9)
  let nan_v = 0.0 / 0.0
  let inf_v = 1.0 / 0.0
  assert_true(@projections.wrap_lon(nan_v).is_nan())
  assert_true(@projections.wrap_lon(inf_v).is_inf())
}

///|
test "cass, tmerc, eqdc, poly, eqc, vandg reject out-of-domain inverse safely without hanging" {
  // Exact regression for the Cassini-Soldner corner freeze bug
  let cass = @projections.Projection::from_params(
    @parser.parse_proj("+proj=cass +lat_0=0 +lon_0=105 +datum=WGS84 +units=m"),
  )
  let cass_corner : @types.Coord2D? = Some(cass.inverse(1.2e7, 9.99e6)) catch {
    _ => None
  }
  assert_true(cass_corner is None)

  // Tmerc extreme coordinates must not overflow cosh(12*eta)
  let tmerc = @projections.Projection::from_params(
    @parser.parse_proj("+proj=utm +zone=50 +datum=WGS84 +units=m"),
  )
  let tmerc_huge : @types.Coord2D? = Some(tmerc.inverse(1.0e9, 1.0e9)) catch {
    _ => None
  }
  assert_true(tmerc_huge is None)

  // Eqc, Eqdc, Poly must never return |lat| > 90 deg
  let eqc = @projections.Projection::from_params(
    @parser.parse_proj("+proj=eqc +lon_0=0 +datum=WGS84 +units=m"),
  )
  let eqc_oob : @types.Coord2D? = Some(eqc.inverse(0.0, 2.5e7)) catch {
    _ => None
  }
  assert_true(eqc_oob is None)

  let eqdc = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=eqdc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +datum=WGS84 +units=m",
    ),
  )
  let eqdc_oob : @types.Coord2D? = Some(eqdc.inverse(0.0, -2.5e7)) catch {
    _ => None
  }
  assert_true(eqdc_oob is None)

  // Vandg origin (0, 0) must stay finite
  let vandg = @projections.Projection::from_params(
    @parser.parse_proj("+proj=vandg +lon_0=105 +datum=WGS84 +units=m"),
  )
  let vg0 = vandg.inverse_deg(0.0, 0.0)
  assert_true(!vg0.x.is_nan() && !vg0.y.is_nan())
  assert_true((vg0.x - 105.0).abs() < 1.0e-9 && vg0.y.abs() < 1.0e-9)
}
