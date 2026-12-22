///|
fn main {
  let lon = 116.3974
  let lat = 39.9093
  let h = 50.0
  let ecef = @moonproj.geodetic_to_ecef_wgs84(lon, lat, h)
  let back = @moonproj.ecef_to_geodetic_wgs84(ecef)
  println("moonproj Day-1 Demo (Beijing Tiananmen WGS84 -> ECEF -> WGS84)")
  println("Input : lon=\{lon}, lat=\{lat}, h=\{h}m")
  println("ECEF  : x=\{ecef.x}, y=\{ecef.y}, z=\{ecef.z}")
  println("Back  : lon=\{back.x}, lat=\{back.y}, h=\{back.z}m")

  let wgs84 = @types.Datum::wgs84()
  let cgcs2000 = @types.Datum::cgcs2000()
  let c = @moonproj.transform_datum_deg(lon, lat, h, wgs84, cgcs2000)
  println("CGCS2000: lon=\{c.x}, lat=\{c.y}, h=\{c.z}m")
}
