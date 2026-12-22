///|
fn main {
  let lon = 116.3974
  let lat = 39.9093
  println("=== moonproj CLI Demo (Beijing Tiananmen) ===")
  println("Input WGS84 (EPSG:4326): (\{lon}, \{lat})")

  try {
    let tf_3857 = @moonproj.Transformer::from_epsg(4326, 3857)
    let m3857 = tf_3857.forward(lon, lat)
    println("WebMercator (EPSG:3857): x=\{m3857.x}, y=\{m3857.y}")

    let tf_utm = @moonproj.Transformer::from_epsg(4326, 32650)
    let utm = tf_utm.forward(lon, lat)
    println("UTM 50N    (EPSG:32650): x=\{utm.x}, y=\{utm.y}")

    let tf_gk = @moonproj.Transformer::from_str("EPSG:32650", "EPSG:4527")
    let gk = tf_gk.forward(utm.x, utm.y)
    println("CGCS2000 3d(EPSG:4527) : x=\{gk.x}, y=\{gk.y}")

    let china_aea = "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +ellps=GRS80 +units=m"
    let aea = @moonproj.transform("EPSG:4326", china_aea, lon, lat)
    println("China Albers (AEA)     : x=\{aea.x}, y=\{aea.y}")
  } catch {
    err => println("Projection error: \{err}")
  }

  let gcj = @china.wgs84_to_gcj02(lon, lat)
  let bd = @china.wgs84_to_bd09(lon, lat)
  let back = @china.bd09_to_wgs84(bd.x, bd.y)
  println("GCJ-02                 : (\{gcj.x}, \{gcj.y})")
  println("BD-09                  : (\{bd.x}, \{bd.y})")
  println("BD-09 -> WGS84 roundtrip: (\{back.x}, \{back.y})")
}
