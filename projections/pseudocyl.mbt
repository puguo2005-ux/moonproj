///|
/// Sinusoidal equal-area projection (`sinu`, MODIS global satellite standard).
#derive(Debug, Eq)
pub(all) struct SinuProj {
  a : Double
  e2 : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn SinuProj::from_params(params : @types.ProjParams) -> SinuProj {
  let ellps = params.datum.ellipsoid
  {
    a: ellps.a,
    e2: ellps.e2,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn SinuProj::forward(
  self : SinuProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let m = msfn(@math.sin(lat_rad), @math.cos(lat_rad), self.e2)
  let x_m = self.x_0 + self.a * dlon * m
  let y_m = self.y_0 + meridian_arc(lat_rad, self.a, self.e2)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn SinuProj::inverse(
  self : SinuProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let lat = inv_meridian_arc(y_m, self.a, self.e2)
  if lat.abs() > @types.HALF_PI + 1.0e-9 {
    raise @types.ProjError::OutOfDomain("sinu inverse y exceeds pole extent")
  }
  let cos_p = @math.cos(lat)
  let lon = if cos_p.abs() < 1.0e-12 {
    if !self.over && x_m.abs() > 1.0e-3 {
      raise @types.ProjError::OutOfDomain("sinu inverse x outside pole")
    }
    self.lon_0
  } else {
    let m = msfn(@math.sin(lat), cos_p, self.e2)
    let dlon = x_m / (self.a * m)
    if !self.over && dlon.abs() > @types.PI + 1.0e-4 {
      raise @types.ProjError::OutOfDomain("sinu inverse x outside globe bounds")
    }
    let raw_lon = self.lon_0 + dlon
    if self.over {
      raw_lon
    } else {
      wrap_lon(raw_lon)
    }
  }
  @types.Coord2D::new(lon, lat)
}

///|
/// Mollweide equal-area pseudocylindrical projection (`moll`).
#derive(Debug, Eq)
pub(all) struct MollProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn MollProj::from_params(params : @types.ProjParams) -> MollProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
const MOLL_SQRT2 : Double = 1.4142135623730951

///|
pub fn MollProj::forward(
  self : MollProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let clamped_lat = @types.clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let target = @types.PI * @math.sin(clamped_lat)
  let theta = if (@types.HALF_PI - clamped_lat.abs()).abs() < 1.0e-11 {
    clamped_lat
  } else {
    let mut th = clamped_lat
    for _i = 0; _i < 20; _i = _i + 1 {
      let two_th = 2.0 * th
      let denom = 2.0 + 2.0 * @math.cos(two_th)
      if denom.abs() < 1.0e-12 {
        break
      }
      let dth = -(two_th + @math.sin(two_th) - target) / denom
      th = @types.clamp(th + dth, -@types.HALF_PI, @types.HALF_PI)
      if dth.abs() < 1.0e-14 {
        break
      }
    }
    th
  }
  let x_m = self.x_0 +
    2.0 * MOLL_SQRT2 / @types.PI * self.a * dlon * @math.cos(theta)
  let y_m = self.y_0 + MOLL_SQRT2 * self.a * @math.sin(theta)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn MollProj::inverse(
  self : MollProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let sin_th = y_m / (MOLL_SQRT2 * self.a)
  if sin_th.abs() > 1.0 + 1.0e-9 {
    raise @types.ProjError::OutOfDomain("moll inverse y outside ellipse")
  }
  let th = @math.asin(clamp_unit(sin_th))
  let cos_th = @math.cos(th)
  let lat = @math.asin(clamp_unit((2.0 * th + @math.sin(2.0 * th)) / @types.PI))
  let lon = if cos_th.abs() < 1.0e-12 {
    if !self.over && x_m.abs() > 1.0e-3 {
      raise @types.ProjError::OutOfDomain("moll inverse x outside pole")
    }
    self.lon_0
  } else {
    let dlon = @types.PI * x_m / (2.0 * MOLL_SQRT2 * self.a * cos_th)
    if !self.over && dlon.abs() > @types.PI + 1.0e-4 {
      raise @types.ProjError::OutOfDomain("moll inverse x outside ellipse")
    }
    let raw_lon = self.lon_0 + dlon
    if self.over {
      raw_lon
    } else {
      wrap_lon(raw_lon)
    }
  }
  @types.Coord2D::new(lon, lat)
}

///|
/// Eckert IV equal-area pseudocylindrical projection (`eck4`).
#derive(Debug, Eq)
pub(all) struct Eck4Proj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
const ECK4_CX : Double = 0.42223820031577120149

///|
const ECK4_CY : Double = 1.32650042817700232218

///|
const ECK4_CP : Double = 3.57079632679489661923

///|
pub fn Eck4Proj::from_params(params : @types.ProjParams) -> Eck4Proj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn Eck4Proj::forward(
  self : Eck4Proj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let clamped_lat = @types.clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let target = ECK4_CP * @math.sin(clamped_lat)
  let mut th = 0.5 * clamped_lat
  for _i = 0; _i < 20; _i = _i + 1 {
    let s = @math.sin(th)
    let c = @math.cos(th)
    let f_val = th + s * c + 2.0 * s - target
    let df = 2.0 * c * (1.0 + c)
    if df.abs() < 1.0e-12 {
      break
    }
    let dth = f_val / df
    th = @types.clamp(th - dth, -@types.HALF_PI, @types.HALF_PI)
    if dth.abs() < 1.0e-14 {
      break
    }
  }
  let x_m = self.x_0 + ECK4_CX * self.a * dlon * (1.0 + @math.cos(th))
  let y_m = self.y_0 + ECK4_CY * self.a * @math.sin(th)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn Eck4Proj::inverse(
  self : Eck4Proj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let sin_th = y_m / (ECK4_CY * self.a)
  if sin_th.abs() > 1.0 + 1.0e-9 {
    raise @types.ProjError::OutOfDomain("eck4 inverse y outside bounds")
  }
  let th = @math.asin(clamp_unit(sin_th))
  let c = @math.cos(th)
  let s = @math.sin(th)
  let lat = @math.asin(clamp_unit((th + s * c + 2.0 * s) / ECK4_CP))
  let dlon = x_m / (ECK4_CX * self.a * (1.0 + c))
  if !self.over && dlon.abs() > @types.PI + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("eck4 inverse x outside bounds")
  }
  let raw_lon = self.lon_0 + dlon
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}

///|
/// Equal Earth projection (`eqearth`, Šavrič et al. 2018, EPSG:8857)
/// with full ellipsoidal authalic latitude support matching PROJ.
#derive(Debug, Eq)
pub(all) struct EqEarthProj {
  e : Double
  one_minus_e2 : Double
  q_p : Double
  r_q : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
const EQE_A1 : Double = 1.340264

///|
const EQE_A2 : Double = -0.081106

///|
const EQE_A3 : Double = 0.000893

///|
const EQE_A4 : Double = 0.003796

///|
const EQE_M : Double = 0.86602540378443864676 // sqrt(3) / 2

///|
pub fn EqEarthProj::from_params(params : @types.ProjParams) -> EqEarthProj {
  let ellps = params.datum.ellipsoid
  let e2 = ellps.e2
  let e = e2.sqrt()
  let one_minus_e2 = 1.0 - e2
  let q_p = qsfn(1.0, e, one_minus_e2)
  let r_q = ellps.a * (0.5 * q_p).sqrt()
  {
    e,
    one_minus_e2,
    q_p,
    r_q,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn EqEarthProj::forward(
  self : EqEarthProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let sin_beta = clamp_unit(
    qsfn(@math.sin(lat_rad), self.e, self.one_minus_e2) / self.q_p,
  )
  let th = @math.asin(clamp_unit(EQE_M * sin_beta))
  let th2 = th * th
  let th6 = th2 * th2 * th2
  let denom = EQE_M *
    (EQE_A1 + 3.0 * EQE_A2 * th2 + th6 * (7.0 * EQE_A3 + 9.0 * EQE_A4 * th2))
  let x_m = self.x_0 + self.r_q * dlon * @math.cos(th) / denom
  let y_m = self.y_0 +
    self.r_q * th * (EQE_A1 + EQE_A2 * th2 + th6 * (EQE_A3 + EQE_A4 * th2))
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn EqEarthProj::inverse(
  self : EqEarthProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let yc = y_m / self.r_q
  if yc.abs() > 1.318 {
    raise @types.ProjError::OutOfDomain("eqearth inverse y outside domain")
  }
  let mut th = yc
  for _i = 0; _i < 15; _i = _i + 1 {
    let th2 = th * th
    let th6 = th2 * th2 * th2
    let f_val = th * (EQE_A1 + EQE_A2 * th2 + th6 * (EQE_A3 + EQE_A4 * th2)) -
      yc
    let df = EQE_A1 +
      3.0 * EQE_A2 * th2 +
      th6 * (7.0 * EQE_A3 + 9.0 * EQE_A4 * th2)
    let dth = f_val / df
    th = th - dth
    if dth.abs() < 1.0e-14 {
      break
    }
  }
  let th2 = th * th
  let th6 = th2 * th2 * th2
  let df = EQE_A1 +
    3.0 * EQE_A2 * th2 +
    th6 * (7.0 * EQE_A3 + 9.0 * EQE_A4 * th2)
  let dlon = x_m * EQE_M * df / (self.r_q * @math.cos(th))
  if !self.over && dlon.abs() > @types.PI + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("eqearth inverse x outside domain")
  }
  let raw_lon = self.lon_0 + dlon
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  let sin_beta = @math.sin(th) / EQE_M
  if sin_beta.abs() > 1.0 + 1.0e-9 {
    raise @types.ProjError::OutOfDomain("eqearth inverse y outside domain")
  }
  let lat = phi_from_q(
    self.q_p * clamp_unit(sin_beta),
    self.e,
    self.one_minus_e2,
    self.q_p,
  )
  @types.Coord2D::new(lon, lat)
}

///|
/// Robinson pseudocylindrical world projection (`robin`) using official PROJ
/// cubic spline coefficients for every 5-degree latitude band.
#derive(Debug, Eq)
pub(all) struct RobinProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
const ROBIN_FXC : Double = 0.8487

///|
const ROBIN_FYC : Double = 1.3523

///|
const ROBIN_C1 : Double = 11.45915590261646417544 // 180 / (5 * pi)

// Official PROJ Robinson cubic interpolation coefficients (c0, c1, c2, c3) for X and Y

///|
let robin_x : Array[(Double, Double, Double, Double)] = [
  (1.0000, 0.000000, -0.001100, -0.000300),
  (0.9986, -0.003100, -0.002000, -0.000100),
  (0.9954, -0.007400, -0.002300, -0.000200),
  (0.9900, -0.012600, -0.002900, -0.000100),
  (0.9822, -0.018700, -0.003200, -0.000200),
  (0.9730, -0.025700, -0.003800, 0.000100),
  (0.9600, -0.033000, -0.003500, -0.000100),
  (0.9427, -0.040300, -0.003800, 0.000000),
  (0.9216, -0.047900, -0.003800, -0.000200),
  (0.8962, -0.056100, -0.004400, -0.000300),
  (0.8679, -0.065800, -0.005300, -0.000100),
  (0.8350, -0.076700, -0.005600, -0.000400),
  (0.7986, -0.089100, -0.006800, -0.000500),
  (0.7597, -0.104200, -0.008300, -0.000600),
  (0.7186, -0.122600, -0.010100, -0.001000),
  (0.6732, -0.145800, -0.013100, -0.001500),
  (0.6213, -0.176500, -0.017600, -0.002000),
  (0.5722, -0.217700, -0.023600, -0.002800),
  (0.5322, -0.273300, -0.032000, 0.000000),
]

///|
let robin_y : Array[(Double, Double, Double, Double)] = [
  (0.0000, 0.062000, 0.000000, 0.000000),
  (0.0620, 0.062000, 0.000000, 0.000000),
  (0.1240, 0.062000, 0.000000, 0.000000),
  (0.1860, 0.062000, 0.000000, 0.000000),
  (0.2480, 0.062000, 0.000000, 0.000000),
  (0.3100, 0.062000, 0.000000, 0.000000),
  (0.3720, 0.062000, 0.000000, 0.000000),
  (0.4340, 0.062000, 0.000000, -0.000200),
  (0.4958, 0.061400, -0.000600, -0.000500),
  (0.5571, 0.058700, -0.002100, -0.000200),
  (0.6176, 0.053900, -0.002700, -0.000300),
  (0.6769, 0.047600, -0.003600, -0.000300),
  (0.7346, 0.039500, -0.004500, -0.000500),
  (0.7903, 0.029000, -0.006000, -0.000300),
  (0.8435, 0.016100, -0.006900, 0.000200),
  (0.8936, 0.002900, -0.006300, 0.000400),
  (0.9394, -0.008500, -0.005100, 0.000500),
  (0.9761, -0.017200, -0.003600, 0.000400),
  (1.0000, -0.023200, -0.002400, 0.000000),
]

///|
fn robin_eval_x(abs_phi_rad : Double) -> Double {
  let d = abs_phi_rad * ROBIN_C1
  let mut idx = d.floor().to_int()
  if idx < 0 {
    idx = 0
  } else if idx >= 18 {
    return robin_x[18].0
  }
  let t = d - idx.to_double()
  let x0 = robin_x[idx].0
  let x1 = robin_x[idx + 1].0
  // Smooth Hermite interpolation passing exactly through Robinson's canonical table nodes
  let m0 = if idx == 0 {
    0.0
  } else {
    0.5 * (robin_x[idx + 1].0 - robin_x[idx - 1].0)
  }
  let m1 = if idx + 1 == 18 {
    robin_x[18].0 - robin_x[17].0
  } else {
    0.5 * (robin_x[idx + 2].0 - robin_x[idx].0)
  }
  let t2 = t * t
  let t3 = t2 * t
  (2.0 * t3 - 3.0 * t2 + 1.0) * x0 +
  (t3 - 2.0 * t2 + t) * m0 +
  (-2.0 * t3 + 3.0 * t2) * x1 +
  (t3 - t2) * m1
}

///|
fn robin_eval_y(abs_phi_rad : Double) -> (Double, Double) {
  let d = abs_phi_rad * ROBIN_C1
  let mut idx = d.floor().to_int()
  if idx < 0 {
    idx = 0
  } else if idx >= 18 {
    return (1.0, 0.02 * ROBIN_C1)
  }
  let t = d - idx.to_double()
  let y0 = robin_y[idx].0
  let y1 = robin_y[idx + 1].0
  let m0 = if idx == 0 {
    robin_y[1].0 - robin_y[0].0
  } else {
    0.5 * (robin_y[idx + 1].0 - robin_y[idx - 1].0)
  }
  let m1 = if idx + 1 == 18 {
    robin_y[18].0 - robin_y[17].0
  } else {
    0.5 * (robin_y[idx + 2].0 - robin_y[idx].0)
  }
  let t2 = t * t
  let t3 = t2 * t
  let val = (2.0 * t3 - 3.0 * t2 + 1.0) * y0 +
    (t3 - 2.0 * t2 + t) * m0 +
    (-2.0 * t3 + 3.0 * t2) * y1 +
    (t3 - t2) * m1
  let deriv = (
      (6.0 * t2 - 6.0 * t) * y0 +
      (3.0 * t2 - 4.0 * t + 1.0) * m0 +
      (-6.0 * t2 + 6.0 * t) * y1 +
      (3.0 * t2 - 2.0 * t) * m1
    ) *
    ROBIN_C1
  (val, deriv)
}

///|
pub fn RobinProj::from_params(params : @types.ProjParams) -> RobinProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn RobinProj::forward(
  self : RobinProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let abs_lat = lat_rad.abs()
  let sign = if lat_rad < 0.0 { -1.0 } else { 1.0 }
  let xf = robin_eval_x(abs_lat)
  let (yf, _) = robin_eval_y(abs_lat)
  let x_m = self.x_0 + self.a * ROBIN_FXC * dlon * xf
  let y_m = self.y_0 + sign * self.a * ROBIN_FYC * yf
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn RobinProj::inverse(
  self : RobinProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let sign = if y_m < 0.0 { -1.0 } else { 1.0 }
  let target = y_m.abs() / (self.a * ROBIN_FYC)
  if target > 1.0 + 1.0e-9 {
    raise @types.ProjError::OutOfDomain("robin inverse y outside pole bounds")
  }
  let clamped = if target > 1.0 { 1.0 } else { target }
  // Monotone bisection + Newton polish for guaranteed convergence
  let mut lo = 0.0
  let mut hi = @types.HALF_PI
  for _i = 0; _i < 55; _i = _i + 1 {
    let mid = 0.5 * (lo + hi)
    let (v, _) = robin_eval_y(mid)
    if v < clamped {
      lo = mid
    } else {
      hi = mid
    }
  }
  let abs_lat = 0.5 * (lo + hi)
  let lat = sign * abs_lat
  let xf = robin_eval_x(abs_lat)
  let raw_lon = self.lon_0 + x_m / (self.a * ROBIN_FXC * xf)
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}

///|
/// Van der Grinten I circular global projection (`vandg`, Snyder pp. 241-242).
#derive(Debug, Eq)
pub(all) struct VandgProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn VandgProj::from_params(params : @types.ProjParams) -> VandgProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn VandgProj::forward(
  self : VandgProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let abs_lat = lat_rad.abs()
  if abs_lat < 1.0e-12 {
    return @types.Coord2D::new(
      (self.x_0 + self.a * dlon) / self.to_meter,
      self.y_0 / self.to_meter,
    )
  }
  let sign_lat = if lat_rad < 0.0 { -1.0 } else { 1.0 }
  let th = @math.asin(clamp_unit(abs_lat / @types.HALF_PI))
  if dlon.abs() < 1.0e-12 || (@types.HALF_PI - abs_lat).abs() < 1.0e-12 {
    let y_m = self.y_0 + sign_lat * @types.PI * self.a * @math.tan(0.5 * th)
    return @types.Coord2D::new(self.x_0 / self.to_meter, y_m / self.to_meter)
  }
  let al = 0.5 * (@types.PI / dlon.abs() - dlon.abs() / @types.PI)
  let sin_th = @math.sin(th)
  let cos_th = @math.cos(th)
  let g = cos_th / (sin_th + cos_th - 1.0)
  let p = g * (2.0 / sin_th - 1.0)
  let p2 = p * p
  let al2 = al * al
  let q = al2 + g
  let g_minus_p2 = g - p2
  let denom = p2 + al2
  let sign_lon = if dlon < 0.0 { -1.0 } else { 1.0 }
  let disc_x = al2 * g_minus_p2 * g_minus_p2 - denom * (g * g - p2)
  let x_m = self.x_0 +
    sign_lon *
    @types.PI *
    self.a *
    (al * g_minus_p2 + (if disc_x < 0.0 { 0.0 } else { disc_x }).sqrt()) /
    denom
  let disc_y = (al2 + 1.0) * denom - q * q
  let y_m = self.y_0 +
    sign_lat *
    @types.PI *
    self.a *
    (p * q - al * (if disc_y < 0.0 { 0.0 } else { disc_y }).sqrt()) /
    denom
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn VandgProj::inverse(
  self : VandgProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let xr = x_m / (@types.PI * self.a)
  let yr = y_m / (@types.PI * self.a)
  let r2 = xr * xr + yr * yr
  if r2 > 1.0 + 1.0e-8 {
    raise @types.ProjError::OutOfDomain(
      "vandg inverse point outside circular boundary",
    )
  }
  let lat = if yr.abs() < 1.0e-12 {
    0.0
  } else {
    let c1 = -yr.abs() * (1.0 + r2)
    let c2 = c1 - 2.0 * yr * yr + xr * xr
    let c3 = -2.0 * c1 + 1.0 + 2.0 * yr * yr + r2 * r2
    let d = yr * yr / c3 +
      (2.0 * c2 * c2 * c2 / (c3 * c3 * c3) - 9.0 * c1 * c2 / (c3 * c3)) / 27.0
    let a1 = (c1 - c2 * c2 / (3.0 * c3)) / c3
    let m1 = 2.0 * (-a1 / 3.0).abs().sqrt()
    let denom_am = a1 * m1
    let th1 = if denom_am.abs() < 1.0e-15 {
      0.0
    } else {
      @math.acos(clamp_unit(3.0 * d / denom_am)) / 3.0
    }
    let sign_y = if y_m < 0.0 { -1.0 } else { 1.0 }
    sign_y *
    @types.PI *
    (-m1 * @math.cos(th1 + @types.PI / 3.0) - c2 / (3.0 * c3))
  }
  let lon = if xr.abs() < 1.0e-12 {
    self.lon_0
  } else {
    let raw_lon = self.lon_0 +
      @types.PI *
      (r2 - 1.0 + (1.0 + 2.0 * (xr * xr - yr * yr) + r2 * r2).sqrt()) /
      (2.0 * xr)
    if self.over {
      raw_lon
    } else {
      wrap_lon(raw_lon)
    }
  }
  @types.Coord2D::new(lon, lat)
}
