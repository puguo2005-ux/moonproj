///|
/// Parsed PROJ parameter structure covering standard PROJ4/PROJ string keys.
#derive(Debug, Eq)
pub(all) struct ProjParams {
  proj : String
  datum : @types.Datum
  lon_0 : Double
  lat_0 : Double
  lat_1 : Double?
  lat_2 : Double?
  lat_ts : Double?
  k_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  zone : Int32?
  south : Bool
  over : Bool
  no_defs : Bool
  axis : String
  raw : Map[String, String]
}

///|
fn split_whitespace(input : String) -> Array[String] {
  let tokens : Array[String] = []
  let buf = StringBuilder()
  let mut has_char = false
  for c in input {
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      if has_char {
        tokens.push(buf.to_string())
        buf.reset()
        has_char = false
      }
    } else {
      buf.write_char(c)
      has_char = true
    }
  }
  if has_char {
    tokens.push(buf.to_string())
  }
  tokens
}

///|
fn split_char(input : String, sep : Char) -> Array[String] {
  let parts : Array[String] = []
  let buf = StringBuilder()
  for c in input {
    if c == sep {
      parts.push(buf.to_string())
      buf.reset()
    } else {
      buf.write_char(c)
    }
  }
  parts.push(buf.to_string())
  parts
}

///|
fn split_first_eq(token : String) -> (String, String?) {
  let key_buf = StringBuilder()
  let val_buf = StringBuilder()
  let mut seen_eq = false
  for c in token {
    if !seen_eq && c == '=' {
      seen_eq = true
    } else if seen_eq {
      val_buf.write_char(c)
    } else {
      key_buf.write_char(c)
    }
  }
  if seen_eq {
    (key_buf.to_string(), Some(val_buf.to_string()))
  } else {
    (key_buf.to_string(), None)
  }
}

///|
fn ascii_lower(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    let code = c.to_int()
    if code >= 65 && code <= 90 {
      buf.write_char(Int32::unsafe_to_char(code + 32))
    } else {
      buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn strip_leading_plus(token : String) -> String raise @types.ProjError {
  let mut first = true
  let buf = StringBuilder()
  for c in token {
    if first {
      if c != '+' {
        raise @types.ProjError::ParseError(
          "expected PROJ token starting with '+': \{token}",
        )
      }
      first = false
    } else {
      buf.write_char(c)
    }
  }
  let rest = buf.to_string()
  if rest == "" {
    raise @types.ProjError::ParseError("empty PROJ parameter '+'")
  }
  rest
}

///|
/// Tokenize a PROJ string (e.g. `+proj=utm +zone=50 +datum=WGS84 +no_defs`) into lowercase key-value pairs.
pub fn tokenize_proj(
  input : String,
) -> Map[String, String] raise @types.ProjError {
  let tokens = split_whitespace(input)
  if tokens.length() == 0 {
    raise @types.ProjError::ParseError("empty PROJ string")
  }
  let kv : Map[String, String] = Map([])
  for i = 0; i < tokens.length(); i = i + 1 {
    let body = strip_leading_plus(tokens[i])
    let (raw_key, opt_val) = split_first_eq(body)
    let key = ascii_lower(raw_key)
    if key == "" {
      raise @types.ProjError::ParseError("missing key in token: \{tokens[i]}")
    }
    match opt_val {
      Some(v) => kv[key] = v
      None => kv[key] = "true"
    }
  }
  kv
}

///|
fn parse_double_param(
  key : String,
  raw : String,
) -> Double raise @types.ProjError {
  @string.parse_double(raw) catch {
    _ =>
      raise @types.ProjError::InvalidParameter(
        "invalid floating-point value for +\{key}: \{raw}",
      )
  }
}

///|
fn parse_int_param(key : String, raw : String) -> Int32 raise @types.ProjError {
  @string.parse_int(raw) catch {
    _ =>
      raise @types.ProjError::InvalidParameter(
        "invalid integer value for +\{key}: \{raw}",
      )
  }
}

///|
fn parse_towgs84(raw : String) -> @types.DatumShift raise @types.ProjError {
  let parts = split_char(raw, ',')
  if parts.length() == 3 {
    let dx = parse_double_param("towgs84[0]", parts[0])
    let dy = parse_double_param("towgs84[1]", parts[1])
    let dz = parse_double_param("towgs84[2]", parts[2])
    if dx == 0.0 && dy == 0.0 && dz == 0.0 {
      return @types.DatumShift::Identity
    }
    return @types.DatumShift::ThreeParam(dx, dy, dz)
  }
  if parts.length() == 7 {
    let dx = parse_double_param("towgs84[0]", parts[0])
    let dy = parse_double_param("towgs84[1]", parts[1])
    let dz = parse_double_param("towgs84[2]", parts[2])
    let rx = parse_double_param("towgs84[3]", parts[3])
    let ry = parse_double_param("towgs84[4]", parts[4])
    let rz = parse_double_param("towgs84[5]", parts[5])
    let ds = parse_double_param("towgs84[6]", parts[6])
    if dx == 0.0 &&
      dy == 0.0 &&
      dz == 0.0 &&
      rx == 0.0 &&
      ry == 0.0 &&
      rz == 0.0 &&
      ds == 0.0 {
      return @types.DatumShift::Identity
    }
    return @types.DatumShift::SevenParam(dx, dy, dz, rx, ry, rz, ds)
  }
  raise @types.ProjError::InvalidParameter(
    "+towgs84 requires 3 or 7 comma-separated values, got \{parts.length()}",
  )
}

///|
fn lookup_ellipsoid_by_name(
  name : String,
) -> @types.Ellipsoid raise @types.ProjError {
  match ascii_lower(name) {
    "wgs84" => @types.Ellipsoid::wgs84()
    "grs80" => @types.Ellipsoid::grs80()
    "cgcs2000" => @types.Ellipsoid::cgcs2000()
    "krass" | "krassovsky" => @types.Ellipsoid::krassovsky()
    "iag75" | "xian80" => @types.Ellipsoid::iag75()
    "sphere" => @types.Ellipsoid::sphere(6370997.0)
    "bessel" => @types.Ellipsoid::from_a_rf("Bessel", 6377397.155, 299.1528128)
    "clrk66" => @types.Ellipsoid::from_a_b("Clarke1866", 6378206.4, 6356583.8)
    "intl" => @types.Ellipsoid::from_a_rf("International", 6378388.0, 297.0)
    "airy" => @types.Ellipsoid::from_a_b("Airy", 6377563.396, 6356256.909)
    _ => raise @types.ProjError::InvalidParameter("unknown ellipsoid: \{name}")
  }
}

///|
fn resolve_ellipsoid(
  kv : Map[String, String],
) -> @types.Ellipsoid raise @types.ProjError {
  match kv.get("r") {
    Some(r_str) => {
      let r = parse_double_param("R", r_str)
      if r <= 0.0 {
        raise @types.ProjError::InvalidParameter("+R must be positive")
      }
      return @types.Ellipsoid::sphere(r)
    }
    None => ()
  }
  match kv.get("a") {
    Some(a_str) => {
      let a = parse_double_param("a", a_str)
      match kv.get("b") {
        Some(b_str) => {
          let b = parse_double_param("b", b_str)
          return @types.Ellipsoid::from_a_b("Custom", a, b)
        }
        None => ()
      }
      match kv.get("rf") {
        Some(rf_str) => {
          let rf = parse_double_param("rf", rf_str)
          return @types.Ellipsoid::from_a_rf("Custom", a, rf)
        }
        None => ()
      }
      match kv.get("f") {
        Some(f_str) => {
          let f = parse_double_param("f", f_str)
          if f == 0.0 {
            return @types.Ellipsoid::sphere(a)
          }
          return @types.Ellipsoid::from_a_rf("Custom", a, 1.0 / f)
        }
        None => ()
      }
      return @types.Ellipsoid::sphere(a)
    }
    None => ()
  }
  match kv.get("ellps") {
    Some(name) => return lookup_ellipsoid_by_name(name)
    None => ()
  }
  match kv.get("datum") {
    Some(dname) =>
      match ascii_lower(dname) {
        "wgs84" => @types.Ellipsoid::wgs84()
        "nad83" | "grs80" => @types.Ellipsoid::grs80()
        "cgcs2000" => @types.Ellipsoid::cgcs2000()
        "beijing54" | "krass" => @types.Ellipsoid::krassovsky()
        "xian80" | "iag75" => @types.Ellipsoid::iag75()
        "osgb36" => @types.Ellipsoid::from_a_b("Airy", 6377563.396, 6356256.909)
        "nad27" =>
          @types.Ellipsoid::from_a_b("Clarke1866", 6378206.4, 6356583.8)
        _ => raise @types.ProjError::InvalidParameter("unknown datum: \{dname}")
      }
    None => @types.Ellipsoid::wgs84()
  }
}

///|
fn resolve_datum(
  kv : Map[String, String],
) -> @types.Datum raise @types.ProjError {
  let ellps = resolve_ellipsoid(kv)
  let name = match kv.get("datum") {
    Some(d) => d
    None => ellps.name
  }
  let shift = match kv.get("nadgrids") {
    Some(ng) if ng == "@null" => @types.DatumShift::Identity
    _ =>
      match kv.get("towgs84") {
        Some(raw) => parse_towgs84(raw)
        None =>
          match kv.get("datum") {
            Some(d) =>
              match ascii_lower(d) {
                "osgb36" =>
                  @types.DatumShift::SevenParam(
                    446.448, -125.157, 542.060, 0.1502, 0.2470, 0.8421, -20.4894,
                  )
                _ => @types.DatumShift::Identity
              }
            None => @types.DatumShift::Identity
          }
      }
  }
  { name, ellipsoid: ellps, shift, }
}

///|
fn resolve_to_meter(kv : Map[String, String]) -> Double raise @types.ProjError {
  match kv.get("to_meter") {
    Some(v) => {
      let factor = parse_double_param("to_meter", v)
      if factor <= 0.0 {
        raise @types.ProjError::InvalidParameter("+to_meter must be positive")
      }
      return factor
    }
    None => ()
  }
  match kv.get("units") {
    Some(u) =>
      match ascii_lower(u) {
        "m" | "meter" | "meters" | "metre" | "metres" => 1.0
        "km" => 1000.0
        "cm" => 0.01
        "mm" => 0.001
        "ft" => 0.3048
        "us-ft" => 1200.0 / 3937.0
        "yd" => 0.9144
        "kmi" => 1852.0
        _ => raise @types.ProjError::InvalidParameter("unknown unit: \{u}")
      }
    None => 1.0
  }
}

///|
fn get_opt_double(
  kv : Map[String, String],
  key : String,
) -> Double? raise @types.ProjError {
  match kv.get(key) {
    Some(raw) => Some(parse_double_param(key, raw))
    None => None
  }
}

///|
/// Parse a PROJ string into strongly typed `ProjParams`.
pub fn parse_proj(input : String) -> ProjParams raise @types.ProjError {
  let kv = tokenize_proj(input)
  let proj = match kv.get("proj") {
    Some(p) => ascii_lower(p)
    None =>
      raise @types.ProjError::ParseError("missing required +proj parameter")
  }
  let datum = resolve_datum(kv)
  let to_meter = resolve_to_meter(kv)
  let south = kv.contains("south")
  let over = kv.contains("over")
  let no_defs = kv.contains("no_defs")
  let axis = match kv.get("axis") {
    Some(a) => ascii_lower(a)
    None => "enu"
  }
  let zone = match kv.get("zone") {
    Some(z_str) => {
      let z = parse_int_param("zone", z_str)
      if z < 1 || z > 60 {
        raise @types.ProjError::InvalidParameter(
          "+zone must be between 1 and 60, got \{z}",
        )
      }
      Some(z)
    }
    None => None
  }
  let mut lon_0 = match get_opt_double(kv, "lon_0") {
    Some(v) => v
    None => 0.0
  }
  let lat_0 = match get_opt_double(kv, "lat_0") {
    Some(v) => v
    None => 0.0
  }
  let lat_1 = get_opt_double(kv, "lat_1")
  let lat_2 = get_opt_double(kv, "lat_2")
  let lat_ts = get_opt_double(kv, "lat_ts")
  let mut k_0 = match get_opt_double(kv, "k_0") {
    Some(v) => v
    None =>
      match get_opt_double(kv, "k") {
        Some(v) => v
        None => 1.0
      }
  }
  let mut x_0 = match get_opt_double(kv, "x_0") {
    Some(v) => v
    None => 0.0
  }
  let mut y_0 = match get_opt_double(kv, "y_0") {
    Some(v) => v
    None => 0.0
  }
  if proj == "utm" {
    match zone {
      Some(z) => {
        if !kv.contains("lon_0") {
          lon_0 = (z - 1).to_double() * 6.0 - 180.0 + 3.0
        }
        if !kv.contains("k_0") && !kv.contains("k") {
          k_0 = 0.9996
        }
        if !kv.contains("x_0") {
          x_0 = 500000.0
        }
        if !kv.contains("y_0") {
          y_0 = if south { 10000000.0 } else { 0.0 }
        }
      }
      None =>
        raise @types.ProjError::InvalidParameter(
          "+proj=utm requires +zone=1..60",
        )
    }
  }
  if k_0 <= 0.0 {
    raise @types.ProjError::InvalidParameter(
      "scale factor +k_0 must be positive",
    )
  }
  {
    proj,
    datum,
    lon_0,
    lat_0,
    lat_1,
    lat_2,
    lat_ts,
    k_0,
    x_0,
    y_0,
    to_meter,
    zone,
    south,
    over,
    no_defs,
    axis,
    raw: kv,
  }
}
