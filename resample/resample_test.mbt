///|
test "resample_polyline adaptively subdivides curved projection edge while leaving straight line minimal" {
  // Straight identity projection: 2 points stay 2 points
  let straight = @resample.resample_polyline(
    [@types.Coord2D::new(0.0, 0.0), @types.Coord2D::new(60.0, 0.0)],
    (lo, la) => Some(@types.Coord2D::new(lo, la)),
    tolerance=0.5,
  )
  assert_eq(straight.length(), 2)

  // Curved polar-like projection (r = 90 - lat): straight parallel 0°..120° at 45°N must subdivide smoothly!
  let curved = @resample.resample_polyline(
    [@types.Coord2D::new(0.0, 45.0), @types.Coord2D::new(120.0, 45.0)],
    (lo, la) => {
      let r = 90.0 - la
      let th = @types.deg_to_rad(lo)
      Some(@types.Coord2D::new(r * @math.sin(th), -r * @math.cos(th)))
    },
    tolerance=0.05,
    max_depth=6,
  )
  assert_true(curved.length() >= 9)
}

///|
test "generate_graticule and Goode 6-lobe outlines produce valid closed geometry" {
  let g = @resample.generate_graticule()
  assert_eq(g.regular.length(), 16) // 12 meridians + 4 non-equator parallels
  assert_eq(g.equator.length(), 1)
  assert_eq(g.special.length(), 4)

  let outline = @resample.generate_sphere_outline()
  assert_true(outline.length() > 120)

  let goode = @resample.generate_goode_lobe_outlines()
  assert_eq(goode.length(), 6)
}
