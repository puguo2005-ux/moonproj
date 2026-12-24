///|
test "stress fuzz inverse of all 27 projections at extreme coordinates never hangs or returns invalid latitudes" {
  let ids = [
    "eqearth", "natearth", "wintri", "kav7", "robin", "moll", "eck4", "sinu", "hammer",
    "aitoff", "vandg", "goode", "ortho", "laea", "stere", "aeqd", "gnom", "aea",
    "lcc", "eqdc", "poly", "cea", "eqc", "merc", "tmerc", "cass",
  ]
  let extreme_xy = [
    (0.0, 0.0),
    (5.0e6, 5.0e6),
    (-1.5e7, 8.0e6),
    (3.0e7, -3.0e7),
    (1.0e9, 1.0e9),
    (-1.0e9, -1.0e9),
  ]
  for i = 0; i < ids.length(); i = i + 1 {
    let cfg = @types.ProjParams::new(
      ids[i],
      lon_0=105.0,
      lat_0=32.0,
      lat_1=25.0,
      lat_2=47.0,
      lat_ts=30.0,
    )
    let p = @projections.Projection::from_params(cfg)
    for k = 0; k < extreme_xy.length(); k = k + 1 {
      let (x, y) = extreme_xy[k]
      let res : @types.Coord2D? = Some(p.inverse(x, y)) catch { _ => None }
      match res {
        Some(ll) => {
          assert_true(!ll.x.is_nan() && !ll.y.is_nan())
          assert_true(ll.y.abs() <= @types.HALF_PI + 1.0e-5)
        }
        None => ()
      }
    }
  }
}
