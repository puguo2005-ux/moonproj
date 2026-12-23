///|
fn normalize_name(raw : String) -> String {
  let buf = StringBuilder()
  for c in raw.to_lower() {
    if c == ' ' || c == '-' || c == '/' {
      buf.write_char('_')
    } else {
      buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn map_wkt1_projection_name(
  raw : String,
) -> (String, Bool) raise @types.ProjError {
  // Returns (proj_name, is_web_mercator_aux_sphere)
  match normalize_name(raw) {
    "transverse_mercator" | "gauss_kruger" | "gauss_krueger" => ("tmerc", false)
    "mercator_1sp" | "mercator_2sp" | "mercator" => ("merc", false)
    "mercator_auxiliary_sphere"
    | "popular_visualisation_pseudo_mercator"
    | "pseudo_mercator" => ("merc", true)
    "lambert_conformal_conic_2sp"
    | "lambert_conformal_conic_1sp"
    | "lambert_conformal_conic" => ("lcc", false)
    "albers_conic_equal_area" | "albers_equal_area" | "albers" => ("aea", false)
    "lambert_azimuthal_equal_area" => ("laea", false)
    "polar_stereographic"
    | "stereographic"
    | "oblique_stereographic"
    | "polar_stereographic_variant_b" => ("stere", false)
    "azimuthal_equidistant" => ("aeqd", false)
    "orthographic" => ("ortho", false)
    "gnomonic" => ("gnom", false)
    "equirectangular" | "equidistant_cylindrical" | "plate_carree" =>
      ("eqc", false)
    "cylindrical_equal_area" => ("cea", false)
    "cassini_soldner" => ("cass", false)
    "equidistant_conic" => ("eqdc", false)
    "polyconic" => ("poly", false)
    "sinusoidal" => ("sinu", false)
    "mollweide" => ("moll", false)
    "eckert_iv" => ("eck4", false)
    "equal_earth" => ("eqearth", false)
    "robinson" => ("robin", false)
    "vandergrinten" | "van_der_grinten" => ("vandg", false)
    _ => raise @types.ProjError::UnsupportedProjection(raw)
  }
}

///|
fn parse_wkt1_datum(geogcs : WktNode) -> @types.Datum raise @types.ProjError {
  let datum_node = match find_child(geogcs, "DATUM") {
    Some(d) => d
    None =>
      raise @types.ProjError::ParseError("WKT1 GEOGCS missing DATUM element")
  }
  let datum_name = match first_str(datum_node) {
    Some(n) => n
    None => "Unknown"
  }
  let ellipsoid = match find_child(datum_node, "SPHEROID") {
    Some(WktNode::Node(_, args)) if args.length() >= 3 => {
      let ename = match args[0] {
        WktNode::Str(s) => s
        _ => "Custom"
      }
      let a = match args[1] {
        WktNode::Num(v) => v
        _ =>
          raise @types.ProjError::ParseError(
            "WKT1 SPHEROID semi-major axis must be numeric",
          )
      }
      let rf = match args[2] {
        WktNode::Num(v) => v
        _ =>
          raise @types.ProjError::ParseError(
            "WKT1 SPHEROID inverse flattening must be numeric",
          )
      }
      @types.Ellipsoid::from_a_rf(ename, a, rf)
    }
    _ =>
      raise @types.ProjError::ParseError(
        "WKT1 DATUM missing valid SPHEROID[name, a, rf]",
      )
  }
  let shift = match find_child(datum_node, "TOWGS84") {
    Some(WktNode::Node(_, args)) => {
      let nums : Array[Double] = []
      for i = 0; i < args.length(); i = i + 1 {
        match args[i] {
          WktNode::Num(v) => nums.push(v)
          _ => ()
        }
      }
      if nums.length() == 3 {
        if nums[0] == 0.0 && nums[1] == 0.0 && nums[2] == 0.0 {
          @types.DatumShift::Identity
        } else {
          @types.DatumShift::ThreeParam(nums[0], nums[1], nums[2])
        }
      } else if nums.length() == 7 {
        if nums[0] == 0.0 &&
          nums[1] == 0.0 &&
          nums[2] == 0.0 &&
          nums[3] == 0.0 &&
          nums[4] == 0.0 &&
          nums[5] == 0.0 &&
          nums[6] == 0.0 {
          @types.DatumShift::Identity
        } else {
          @types.DatumShift::SevenParam(
            nums[0],
            nums[1],
            nums[2],
            nums[3],
            nums[4],
            nums[5],
            nums[6],
          )
        }
      } else {
        @types.DatumShift::Identity
      }
    }
    _ => @types.DatumShift::Identity
  }
  { name: datum_name, ellipsoid, shift, }
}

///|
fn parse_wkt1_unit(node : WktNode) -> Double {
  match find_child(node, "UNIT") {
    Some(WktNode::Node(_, args)) if args.length() >= 2 =>
      match args[1] {
        WktNode::Num(v) if v > 0.0 => v
        _ => 1.0
      }
    _ => 1.0
  }
}

///|
/// Parse an OGC WKT1 / ESRI `.prj` string (`GEOGCS[...]` or `PROJCS[...]`) into `ProjParams`.
pub fn parse_wkt1(input : String) -> @parser.ProjParams raise @types.ProjError {
  let root = parse_wkt_ast(input)
  match root {
    WktNode::Node("GEOGCS", _) => {
      let datum = parse_wkt1_datum(root)
      let raw : Map[String, String] = Map([])
      raw["proj"] = "longlat"
      {
        proj: "longlat",
        datum,
        lon_0: 0.0,
        lat_0: 0.0,
        lat_1: None,
        lat_2: None,
        lat_ts: None,
        k_0: 1.0,
        x_0: 0.0,
        y_0: 0.0,
        to_meter: 1.0,
        zone: None,
        south: false,
        over: false,
        no_defs: true,
        axis: "enu",
        raw,
      }
    }
    WktNode::Node("PROJCS", _) => {
      let geogcs = match find_child(root, "GEOGCS") {
        Some(g) => g
        None =>
          raise @types.ProjError::ParseError(
            "WKT1 PROJCS missing nested GEOGCS",
          )
      }
      let mut datum = parse_wkt1_datum(geogcs)
      let proj_node = match find_child(root, "PROJECTION") {
        Some(p) => p
        None =>
          raise @types.ProjError::ParseError(
            "WKT1 PROJCS missing PROJECTION element",
          )
      }
      let proj_name_raw = match first_str(proj_node) {
        Some(s) => s
        None =>
          raise @types.ProjError::ParseError(
            "WKT1 PROJECTION missing projection name string",
          )
      }
      let (proj, is_aux_sphere) = map_wkt1_projection_name(proj_name_raw)
      let to_meter = parse_wkt1_unit(root)

      let mut lon_0 = 0.0
      let mut lat_0 = 0.0
      let mut lat_1 : Double? = None
      let mut lat_2 : Double? = None
      let mut lat_ts : Double? = None
      let mut k_0 = 1.0
      let mut x_0 = 0.0
      let mut y_0 = 0.0
      let mut aux_sphere_type : Double? = None

      let param_nodes = find_children(root, "PARAMETER")
      for i = 0; i < param_nodes.length(); i = i + 1 {
        match param_nodes[i] {
          WktNode::Node(_, args) if args.length() >= 2 =>
            match (args[0], args[1]) {
              (WktNode::Str(pname), WktNode::Num(pval)) =>
                match normalize_name(pname) {
                  "central_meridian"
                  | "longitude_of_center"
                  | "longitude_of_origin" => lon_0 = pval
                  "latitude_of_origin" | "latitude_of_center" => lat_0 = pval
                  "standard_parallel_1" => {
                    lat_1 = Some(pval)
                    if proj == "merc" ||
                      proj == "stere" ||
                      proj == "eqc" ||
                      proj == "cea" {
                      lat_ts = Some(pval)
                    }
                  }
                  "standard_parallel_2" => lat_2 = Some(pval)
                  "pseudo_standard_parallel_1" => lat_ts = Some(pval)
                  "scale_factor" => k_0 = pval
                  "false_easting" => x_0 = pval * to_meter
                  "false_northing" => y_0 = pval * to_meter
                  "auxiliary_sphere_type" => aux_sphere_type = Some(pval)
                  _ => ()
                }
              _ => ()
            }
          _ => ()
        }
      }

      // Polar Stereographic in WKT1 often sets standard_parallel_1 instead of lat_0 = +/-90
      if proj == "stere" && normalize_name(proj_name_raw).contains("polar") {
        if lat_0 == 0.0 {
          match lat_ts {
            Some(ts) => lat_0 = if ts < 0.0 { -90.0 } else { 90.0 }
            None => lat_0 = 90.0
          }
        }
      }

      let raw : Map[String, String] = Map([])
      raw["proj"] = proj
      if is_aux_sphere || aux_sphere_type != None {
        let a = datum.ellipsoid.a
        datum = {
          name: datum.name,
          ellipsoid: @types.Ellipsoid::sphere(a),
          shift: @types.DatumShift::Identity,
        }
        raw["nadgrids"] = "@null"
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
        zone: None,
        south: false,
        over: false,
        no_defs: true,
        axis: "enu",
        raw,
      }
    }
    _ =>
      raise @types.ProjError::ParseError("WKT1 root must be GEOGCS or PROJCS")
  }
}

///|
fn proj_to_wkt1_name(proj : String, is_webmerc : Bool) -> String {
  if is_webmerc {
    return "Mercator_Auxiliary_Sphere"
  }
  match proj {
    "tmerc" | "utm" => "Transverse_Mercator"
    "merc" | "webmerc" => "Mercator_1SP"
    "lcc" => "Lambert_Conformal_Conic_2SP"
    "aea" => "Albers_Conic_Equal_Area"
    "laea" => "Lambert_Azimuthal_Equal_Area"
    "stere" => "Stereographic"
    "aeqd" => "Azimuthal_Equidistant"
    "ortho" => "Orthographic"
    "gnom" => "Gnomonic"
    "eqc" => "Equirectangular"
    "cea" => "Cylindrical_Equal_Area"
    "cass" => "Cassini_Soldner"
    "eqdc" => "Equidistant_Conic"
    "poly" => "Polyconic"
    "sinu" => "Sinusoidal"
    "moll" => "Mollweide"
    "eck4" => "Eckert_IV"
    "eqearth" => "Equal_Earth"
    "robin" => "Robinson"
    "vandg" => "VanDerGrinten"
    other => other
  }
}

///|
fn format_geogcs_wkt1(datum : @types.Datum) -> String {
  let e = datum.ellipsoid
  let towgs = match datum.shift {
    @types.DatumShift::Identity => ""
    @types.DatumShift::ThreeParam(dx, dy, dz) =>
      ",TOWGS84[\{dx},\{dy},\{dz},0,0,0,0]"
    @types.DatumShift::SevenParam(dx, dy, dz, rx, ry, rz, ds) =>
      ",TOWGS84[\{dx},\{dy},\{dz},\{rx},\{ry},\{rz},\{ds}]"
  }
  "GEOGCS[\"\{datum.name}\",DATUM[\"D_\{datum.name}\",SPHEROID[\"\{e.name}\",\{e.a},\{e.rf}]\{towgs}],PRIMEM[\"Greenwich\",0],UNIT[\"degree\",0.0174532925199433]]"
}

///|
/// Serialize `ProjParams` to an OGC WKT1 (`.prj`) string.
pub fn to_wkt1(params : @parser.ProjParams, name? : String) -> String {
  let geogcs = format_geogcs_wkt1(params.datum)
  if params.proj == "longlat" || params.proj == "latlong" {
    return geogcs
  }
  let is_webmerc = params.proj == "merc" &&
    params.datum.ellipsoid.e2 == 0.0 &&
    params.raw.get("nadgrids") == Some("@null")
  let crs_name = match name {
    Some(n) => n
    None => "\{params.datum.name} / \{params.proj}"
  }
  let wkt_proj = proj_to_wkt1_name(params.proj, is_webmerc)
  let buf = StringBuilder()
  buf.write_string(
    "PROJCS[\"\{crs_name}\",\{geogcs},PROJECTION[\"\{wkt_proj}\"]",
  )
  buf.write_string(",PARAMETER[\"latitude_of_origin\",\{params.lat_0}]")
  buf.write_string(",PARAMETER[\"central_meridian\",\{params.lon_0}]")
  match params.lat_1 {
    Some(v) => buf.write_string(",PARAMETER[\"standard_parallel_1\",\{v}]")
    None => ()
  }
  match params.lat_2 {
    Some(v) => buf.write_string(",PARAMETER[\"standard_parallel_2\",\{v}]")
    None => ()
  }
  match params.lat_ts {
    Some(v) =>
      match params.lat_1 {
        None => buf.write_string(",PARAMETER[\"standard_parallel_1\",\{v}]")
        Some(_) => ()
      }
    None => ()
  }
  buf.write_string(",PARAMETER[\"scale_factor\",\{params.k_0}]")
  buf.write_string(
    ",PARAMETER[\"false_easting\",\{params.x_0 / params.to_meter}]",
  )
  buf.write_string(
    ",PARAMETER[\"false_northing\",\{params.y_0 / params.to_meter}]",
  )
  buf.write_string(",UNIT[\"metre\",\{params.to_meter}]]")
  buf.to_string()
}
