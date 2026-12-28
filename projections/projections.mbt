///|
/// Unified cartographic projection enum dispatching forward and inverse transformations
/// across 27 projections (Global Thematic, Compromise, Interrupted, Azimuthal, Conic & Cylindrical).
#derive(Debug, Eq)
pub(all) enum Projection {
  LongLat(LongLatProj)
  Mercator(MercatorProj)
  Equirectangular(EquirectangularProj)
  TransverseMercator(TmercProj)
  LambertConformalConic(LccProj)
  AlbersEqualArea(AeaProj)
  LambertAzimuthalEqualArea(LaeaProj)
  Stereographic(StereProj)
  AzimuthalEquidistant(AeqdProj)
  Orthographic(OrthoProj)
  Gnomonic(GnomProj)
  CylindricalEqualArea(CeaProj)
  CassiniSoldner(CassProj)
  EquidistantConic(EqdcProj)
  Polyconic(PolyProj)
  Sinusoidal(SinuProj)
  Mollweide(MollProj)
  Eckert4(Eck4Proj)
  EqualEarth(EqEarthProj)
  Robinson(RobinProj)
  VanDerGrinten(VandgProj)
  NaturalEarth(NaturalEarthProj)
  WinkelTripel(WinkelTripelProj)
  Kavrayskiy7(Kavrayskiy7Proj)
  Hammer(HammerProj)
  Aitoff(AitoffProj)
  GoodeHomolosine(GoodeHomolosineProj)
  NaturalEarth2(NaturalEarth2Proj)
  Spilhaus(SpilhausProj)
}

///|
/// Instantiate a `Projection` from strongly-typed `@types.ProjParams`.
pub fn Projection::from_params(
  params : @types.ProjParams,
) -> Projection raise @types.ProjError {
  if params.to_meter <= 0.0 ||
    params.to_meter.is_nan() ||
    params.to_meter.is_inf() {
    raise @types.ProjError::InvalidParameter(
      "to_meter must be a positive finite number",
    )
  }
  if params.lon_0.is_nan() ||
    params.lon_0.is_inf() ||
    params.lat_0.is_nan() ||
    params.lat_0.is_inf() ||
    params.gamma.is_nan() ||
    params.gamma.is_inf() ||
    params.k_0 <= 0.0 ||
    params.k_0.is_nan() ||
    params.k_0.is_inf() {
    raise @types.ProjError::InvalidParameter(
      "projection parameters (lon_0, lat_0, gamma, k_0) must be finite with k_0 > 0",
    )
  }
  match params.proj {
    "longlat" | "latlong" =>
      Projection::LongLat(LongLatProj::from_params(params))
    "merc" | "webmerc" =>
      Projection::Mercator(MercatorProj::from_params(params))
    "eqc" =>
      Projection::Equirectangular(EquirectangularProj::from_params(params))
    "tmerc" | "utm" =>
      Projection::TransverseMercator(TmercProj::from_params(params))
    "lcc" => Projection::LambertConformalConic(LccProj::from_params(params))
    "aea" => Projection::AlbersEqualArea(AeaProj::from_params(params))
    "laea" =>
      Projection::LambertAzimuthalEqualArea(LaeaProj::from_params(params))
    "stere" => Projection::Stereographic(StereProj::from_params(params))
    "aeqd" => Projection::AzimuthalEquidistant(AeqdProj::from_params(params))
    "ortho" => Projection::Orthographic(OrthoProj::from_params(params))
    "gnom" => Projection::Gnomonic(GnomProj::from_params(params))
    "cea" => Projection::CylindricalEqualArea(CeaProj::from_params(params))
    "cass" => Projection::CassiniSoldner(CassProj::from_params(params))
    "eqdc" => Projection::EquidistantConic(EqdcProj::from_params(params))
    "poly" => Projection::Polyconic(PolyProj::from_params(params))
    "sinu" => Projection::Sinusoidal(SinuProj::from_params(params))
    "moll" => Projection::Mollweide(MollProj::from_params(params))
    "eck4" => Projection::Eckert4(Eck4Proj::from_params(params))
    "eqearth" => Projection::EqualEarth(EqEarthProj::from_params(params))
    "robin" => Projection::Robinson(RobinProj::from_params(params))
    "vandg" => Projection::VanDerGrinten(VandgProj::from_params(params))
    "natearth" =>
      Projection::NaturalEarth(NaturalEarthProj::from_params(params))
    "wintri" => Projection::WinkelTripel(WinkelTripelProj::from_params(params))
    "kav7" => Projection::Kavrayskiy7(Kavrayskiy7Proj::from_params(params))
    "hammer" => Projection::Hammer(HammerProj::from_params(params))
    "aitoff" => Projection::Aitoff(AitoffProj::from_params(params))
    "goode" =>
      Projection::GoodeHomolosine(GoodeHomolosineProj::from_params(params))
    "natearth2" =>
      Projection::NaturalEarth2(NaturalEarth2Proj::from_params(params))
    "spilhaus" => Projection::Spilhaus(SpilhausProj::from_params(params))
    other => raise @types.ProjError::UnsupportedProjection(other)
  }
}

///|
pub fn Projection::is_geographic(self : Projection) -> Bool {
  match self {
    Projection::LongLat(_) => true
    _ => false
  }
}

///|
/// Forward project `(lon_rad, lat_rad)` into projection coordinates (meters/units).
pub fn Projection::forward(
  self : Projection,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  if lon_rad.is_nan() ||
    lat_rad.is_nan() ||
    lon_rad.is_inf() ||
    lat_rad.is_inf() {
    raise @types.ProjError::InvalidParameter("non-finite geographic coordinate")
  }
  match self {
    Projection::LongLat(p) => p.forward(lon_rad, lat_rad)
    Projection::Mercator(p) => p.forward(lon_rad, lat_rad)
    Projection::Equirectangular(p) => p.forward(lon_rad, lat_rad)
    Projection::TransverseMercator(p) => p.forward(lon_rad, lat_rad)
    Projection::LambertConformalConic(p) => p.forward(lon_rad, lat_rad)
    Projection::AlbersEqualArea(p) => p.forward(lon_rad, lat_rad)
    Projection::LambertAzimuthalEqualArea(p) => p.forward(lon_rad, lat_rad)
    Projection::Stereographic(p) => p.forward(lon_rad, lat_rad)
    Projection::AzimuthalEquidistant(p) => p.forward(lon_rad, lat_rad)
    Projection::Orthographic(p) => p.forward(lon_rad, lat_rad)
    Projection::Gnomonic(p) => p.forward(lon_rad, lat_rad)
    Projection::CylindricalEqualArea(p) => p.forward(lon_rad, lat_rad)
    Projection::CassiniSoldner(p) => p.forward(lon_rad, lat_rad)
    Projection::EquidistantConic(p) => p.forward(lon_rad, lat_rad)
    Projection::Polyconic(p) => p.forward(lon_rad, lat_rad)
    Projection::Sinusoidal(p) => p.forward(lon_rad, lat_rad)
    Projection::Mollweide(p) => p.forward(lon_rad, lat_rad)
    Projection::Eckert4(p) => p.forward(lon_rad, lat_rad)
    Projection::EqualEarth(p) => p.forward(lon_rad, lat_rad)
    Projection::Robinson(p) => p.forward(lon_rad, lat_rad)
    Projection::VanDerGrinten(p) => p.forward(lon_rad, lat_rad)
    Projection::NaturalEarth(p) => p.forward(lon_rad, lat_rad)
    Projection::WinkelTripel(p) => p.forward(lon_rad, lat_rad)
    Projection::Kavrayskiy7(p) => p.forward(lon_rad, lat_rad)
    Projection::Hammer(p) => p.forward(lon_rad, lat_rad)
    Projection::Aitoff(p) => p.forward(lon_rad, lat_rad)
    Projection::GoodeHomolosine(p) => p.forward(lon_rad, lat_rad)
    Projection::NaturalEarth2(p) => p.forward(lon_rad, lat_rad)
    Projection::Spilhaus(p) => p.forward(lon_rad, lat_rad)
  }
}

///|
/// Inverse project `(x, y)` back into geographic `(lon_rad, lat_rad)`.
pub fn Projection::inverse(
  self : Projection,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  if x.is_nan() || y.is_nan() || x.is_inf() || y.is_inf() {
    raise @types.ProjError::InvalidParameter("non-finite projected coordinate")
  }
  match self {
    Projection::LongLat(p) => p.inverse(x, y)
    Projection::Mercator(p) => p.inverse(x, y)
    Projection::Equirectangular(p) => p.inverse(x, y)
    Projection::TransverseMercator(p) => p.inverse(x, y)
    Projection::LambertConformalConic(p) => p.inverse(x, y)
    Projection::AlbersEqualArea(p) => p.inverse(x, y)
    Projection::LambertAzimuthalEqualArea(p) => p.inverse(x, y)
    Projection::Stereographic(p) => p.inverse(x, y)
    Projection::AzimuthalEquidistant(p) => p.inverse(x, y)
    Projection::Orthographic(p) => p.inverse(x, y)
    Projection::Gnomonic(p) => p.inverse(x, y)
    Projection::CylindricalEqualArea(p) => p.inverse(x, y)
    Projection::CassiniSoldner(p) => p.inverse(x, y)
    Projection::EquidistantConic(p) => p.inverse(x, y)
    Projection::Polyconic(p) => p.inverse(x, y)
    Projection::Sinusoidal(p) => p.inverse(x, y)
    Projection::Mollweide(p) => p.inverse(x, y)
    Projection::Eckert4(p) => p.inverse(x, y)
    Projection::EqualEarth(p) => p.inverse(x, y)
    Projection::Robinson(p) => p.inverse(x, y)
    Projection::VanDerGrinten(p) => p.inverse(x, y)
    Projection::NaturalEarth(p) => p.inverse(x, y)
    Projection::WinkelTripel(p) => p.inverse(x, y)
    Projection::Kavrayskiy7(p) => p.inverse(x, y)
    Projection::Hammer(p) => p.inverse(x, y)
    Projection::Aitoff(p) => p.inverse(x, y)
    Projection::GoodeHomolosine(p) => p.inverse(x, y)
    Projection::NaturalEarth2(p) => p.inverse(x, y)
    Projection::Spilhaus(p) => p.inverse(x, y)
  }
}
