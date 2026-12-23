///|
test "PROJ pipeline: axisswap (lat/lon) -> deg2rad -> UTM 50N -> affine calibration" {
  let spec = "+proj=pipeline +step +proj=axisswap +order=2,1 +step +proj=unitconvert +xy_in=deg +xy_out=rad +step +proj=utm +zone=50 +datum=WGS84 +step +proj=affine +xoff=10.5 +yoff=-20.25 +s11=1 +s12=0 +s21=0 +s22=1"
  let pipe = @pipeline.Pipeline::from_proj(spec)
  assert_eq(pipe.length(), 4)

  // Input in EPSG:4326 official axis order (lat, lon) for Beijing
  let out = pipe.forward_2d(39.9093, 116.3974)
  assert_true((out.x - (448494.083908 + 10.5)).abs() < 1.0e-4)
  assert_true((out.y - (4417864.260680 - 20.25)).abs() < 1.0e-4)

  // Exact full-pipeline inverse returns (lat, lon)
  let back = pipe.inverse_2d(out.x, out.y)
  assert_true((back.x - 39.9093).abs() < 1.0e-10)
  assert_true((back.y - 116.3974).abs() < 1.0e-10)
}

///|
test "PROJ 3D geocentric pipeline: UTM -> cart -> Helmert -> inv cart -> Gauss-Kruger" {
  let spec = "+proj=pipeline +step +inv +proj=utm +zone=50 +ellps=WGS84 +step +proj=cart +ellps=WGS84 +step +proj=helmert +x=15.8 +y=-154.4 +z=-82.3 +rx=0.1 +ry=-0.2 +rz=0.3 +s=1.2 +step +inv +proj=cart +ellps=krass +step +proj=tmerc +lat_0=0 +lon_0=117 +k=1 +x_0=500000 +y_0=0 +ellps=krass"
  let pipe = @pipeline.Pipeline::from_proj(spec)
  assert_eq(pipe.length(), 5)

  let utm_pt = @types.Coord3D::new(448494.083908, 4417864.260680, 50.0)
  let gk_pt = pipe.forward(utm_pt)
  let back = pipe.inverse(gk_pt)
  assert_true((back.x - utm_pt.x).abs() < 1.0e-5)
  assert_true((back.y - utm_pt.y).abs() < 1.0e-5)
  assert_true((back.z - utm_pt.z).abs() < 1.0e-5)
}

///|
test "Pipeline affine rotation + scaling and coordinate_frame convention" {
  let spec = "+proj=pipeline +step +proj=affine +xoff=100 +yoff=200 +zoff=5 +s11=2 +s12=1 +s21=-1 +s22=3 +s33=0.5"
  let pipe = @pipeline.Pipeline::from_proj(spec)
  let p = @types.Coord3D::new(10.0, 20.0, 30.0)
  let q = pipe.forward(p)
  assert_true((q.x - 140.0).abs() < 1.0e-12)
  assert_true((q.y - 250.0).abs() < 1.0e-12)
  assert_true((q.z - 20.0).abs() < 1.0e-12)

  let back = pipe.inverse(q)
  assert_true((back.x - 10.0).abs() < 1.0e-12)
  assert_true((back.y - 20.0).abs() < 1.0e-12)
  assert_true((back.z - 30.0).abs() < 1.0e-12)
}

///|
test "Pipeline rejects missing +proj=pipeline or empty steps" {
  let bad1 = try {
    let _ = @pipeline.Pipeline::from_proj("+step +proj=utm +zone=50")
    false
  } catch {
    @types.ProjError::ParseError(_) => true
    _ => false
  }
  assert_true(bad1)

  let bad2 = try {
    let _ = @pipeline.Pipeline::from_proj("+proj=pipeline")
    false
  } catch {
    @types.ProjError::ParseError(_) => true
    _ => false
  }
  assert_true(bad2)
}
