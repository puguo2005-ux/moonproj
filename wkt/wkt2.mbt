///|
fn map_wkt2_method_name(raw : String) -> (String, Bool) raise @types.ProjError {
  let norm = normalize_name(raw)
  match norm {
    "transverse_mercator" | "gauss_kruger" | "gauss_krueger" => ("tmerc", false)
    "popular_visualisation_pseudo_mercator"
    | "pseudo_mercator"
    | "mercator_auxiliary_sphere" => ("merc", true)
    "mercator_(variant_a)"
    | "mercator_(variant_b)"
    | "mercator_1sp"
    | "mercator_2sp"
    | "mercator" => ("merc", false)
    "lambert_conic_conformal_(2sp)"
    | "lambert_conic_conformal_(1sp)"
    | "lambert_conformal_conic_2sp"
    | "lambert_conformal_conic_1sp"
    | "lambert_conformal_conic" => ("lcc", false)
    "albers_equal_area" | "albers_conic_equal_area" | "albers" => ("aea", false)
    "lambert_azimuthal_equal_area" => ("laea", false)
    "polar_stereographic_(variant_a)"
    | "polar_stereographic_(variant_b)"
    | "polar_stereographic"
    | "oblique_stereographic"
    | "stereographic" => ("stere", false)
    "azimuthal_equidistant" => ("aeqd", false)
    "orthographic" => ("ortho", false)
    "gnomonic" => ("gnom", false)
    "equidistant_cylindrical" | "equirectangular" | "plate_carree" =>
      ("eqc", false)
    "cylindrical_equal_area" | "lambert_cylindrical_equal_area" =>
      ("cea", false)
    "cassini_soldner" | "cassini-soldner" => ("cass", false)
    "equidistant_conic" => ("eqdc", false)
    "american_polyconic" | "polyconic" => ("poly", false)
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
fn parse_wkt2_datum(geogcrs : WktNode) -> @types.Datum raise @types.ProjError {
  let holder = match find_child(geogcrs, "DATUM") {
    Some(d) => d
    None =>
      match find_child(geogcrs, "ENSEMBLE") {
        Some(e) => e
        None =>
          raise @types.ProjError::ParseError(
            "WKT2 GEOGCRS/BASEGEOGCRS missing DATUM or ENSEMBLE",
          )
      }
  }
  let datum_name = match first_str(holder) {
    Some(n) => n
    None => "Unknown"
  }
  let ellipsoid = match find_child(holder, "ELLIPSOID") {
    Some(WktNode::Node(_, args)) if args.length() >= 3 => {
      let ename = match args[0] {
        WktNode::Str(s) => s
        _ => "Custom"
      }
      let a = match args[1] {
        WktNode::Num(v) => v
        _ =>
          raise @types.ProjError::ParseError(
            "WKT2 ELLIPSOID semi-major axis must be numeric",
          )
      }
      let rf = match args[2] {
        WktNode::Num(v) => v
        _ =>
          raise @types.ProjError::ParseError(
            "WKT2 ELLIPSOID inverse flattening must be numeric",
          )
      }
      @types.Ellipsoid::from_a_rf(ename, a, rf)
    }
    _ =>
      raise @types.ProjError::ParseError(
        "WKT2 DATUM/ENSEMBLE missing ELLIPSOID[name, a, rf]",
      )
  }
  { name: datum_name, ellipsoid, shift: @types.DatumShift::Identity, }
}

///|
fn extract_length_unit_factor(node : WktNode) -> Double {
  match find_child(node, "LENGTHUNIT") {
    Some(WktNode::Node(_, args)) if args.length() >= 2 =>
      match args[1] {
        WktNode::Num(v) if v > 0.0 => v
        _ => 1.0
      }
    _ =>
      match find_child(node, "UNIT") {
        Some(WktNode::Node(_, args)) if args.length() >= 2 =>
          match args[1] {
            WktNode::Num(v) if v > 0.0 => v
            _ => 1.0
          }
        _ => 1.0
      }
  }
}

///|
fn find_projcrs_to_meter(projcrs : WktNode) -> Double {
  let top = extract_length_unit_factor(projcrs)
  if top != 1.0 {
    return top
  }
  match find_child(projcrs, "CS") {
    Some(_) => {
      let axes = find_children(projcrs, "AXIS")
      for i = 0; i < axes.length(); i = i + 1 {
        let f = extract_length_unit_factor(axes[i])
        if f != 1.0 {
          return f
        }
      }
      1.0
    }
    None => 1.0
  }
}

///|
fn apply_wkt2_param(
  proj : String,
  pname : String,
  pval : Double,
  param_unit_m : Double,
  lon_0 : Ref[Double],
  lat_0 : Ref[Double],
  lat_1 : Ref[Double?],
  lat_2 : Ref[Double?],
  lat_ts : Ref[Double?],
  k_0 : Ref[Double],
  x_0 : Ref[Double],
  y_0 : Ref[Double],
) -> Unit {
  match normalize_name(pname) {
    "longitude_of_natural_origin"
    | "longitude_of_false_origin"
    | "longitude_of_projection_centre"
    | "longitude_of_origin"
    | "central_meridian" => lon_0.val = pval
    "latitude_of_natural_origin"
    | "latitude_of_false_origin"
    | "latitude_of_projection_centre"
    | "latitude_of_origin" => lat_0.val = pval
    "latitude_of_1st_standard_parallel" | "standard_parallel_1" => {
      lat_1.val = Some(pval)
      if proj == "merc" || proj == "stere" || proj == "eqc" || proj == "cea" {
        lat_ts.val = Some(pval)
      }
    }
    "latitude_of_2nd_standard_parallel" | "standard_parallel_2" =>
      lat_2.val = Some(pval)
    "latitude_of_standard_parallel" => lat_ts.val = Some(pval)
    "scale_factor_at_natural_origin"
    | "scale_factor_on_initial_line"
    | "scale_factor" => k_0.val = pval
    "false_easting"
    | "easting_at_false_origin"
    | "easting_at_projection_centre" => x_0.val = pval * param_unit_m
    "false_northing"
    | "northing_at_false_origin"
    | "northing_at_projection_centre" => y_0.val = pval * param_unit_m
    _ => ()
  }
}

///|
/// Parse an ISO 19162:2019 WKT2 string (`GEOGCRS[...]` or `PROJCRS[...]`) into `ProjParams`.
pub fn parse_wkt2(input : String) -> @parser.ProjParams raise @types.ProjError {
  let root = parse_wkt_ast(input)
  match root {
    WktNode::Node("GEOGCRS" | "GEODCRS", _) => {
      let datum = parse_wkt2_datum(root)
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
    WktNode::Node("PROJCRS", _) => {
      let base = match find_child(root, "BASEGEOGCRS") {
        Some(b) => b
        None =>
          match find_child(root, "BASEGEODCRS") {
            Some(b) => b
            None =>
              raise @types.ProjError::ParseError(
                "WKT2 PROJCRS missing BASEGEOGCRS",
              )
          }
      }
      let mut datum = parse_wkt2_datum(base)
      let conv = match find_child(root, "CONVERSION") {
        Some(c) => c
        None =>
          raise @types.ProjError::ParseError("WKT2 PROJCRS missing CONVERSION")
      }
      let method_node = match find_child(conv, "METHOD") {
        Some(m) => m
        None =>
          raise @types.ProjError::ParseError("WKT2 CONVERSION missing METHOD")
      }
      let method_name = match first_str(method_node) {
        Some(s) => s
        None =>
          raise @types.ProjError::ParseError("WKT2 METHOD missing method name")
      }
      let (proj, is_pseudo_merc) = map_wkt2_method_name(method_name)
      let to_meter = find_projcrs_to_meter(root)

      let lon_0 : Ref[Double] = { val: 0.0, }
      let lat_0 : Ref[Double] = { val: 0.0, }
      let lat_1 : Ref[Double?] = { val: None, }
      let lat_2 : Ref[Double?] = { val: None, }
      let lat_ts : Ref[Double?] = { val: None, }
      let k_0 : Ref[Double] = { val: 1.0, }
      let x_0 : Ref[Double] = { val: 0.0, }
      let y_0 : Ref[Double] = { val: 0.0, }

      let params = find_children(conv, "PARAMETER")
      for i = 0; i < params.length(); i = i + 1 {
        match params[i] {
          WktNode::Node(_, args) if args.length() >= 2 =>
            match (args[0], args[1]) {
              (WktNode::Str(pname), WktNode::Num(pval)) => {
                let p_unit = extract_length_unit_factor(params[i])
                let eff_unit = if p_unit != 1.0 { p_unit } else { to_meter }
                apply_wkt2_param(
                  proj, pname, pval, eff_unit, lon_0, lat_0, lat_1, lat_2, lat_ts,
                  k_0, x_0, y_0,
                )
              }
              _ => ()
            }
          _ => ()
        }
      }

      if proj == "stere" && normalize_name(method_name).contains("polar") {
        if lat_0.val == 0.0 {
          match lat_ts.val {
            Some(ts) => lat_0.val = if ts < 0.0 { -90.0 } else { 90.0 }
            None => lat_0.val = 90.0
          }
        }
      }

      let raw : Map[String, String] = Map([])
      raw["proj"] = proj
      if is_pseudo_merc {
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
        lon_0: lon_0.val,
        lat_0: lat_0.val,
        lat_1: lat_1.val,
        lat_2: lat_2.val,
        lat_ts: lat_ts.val,
        k_0: k_0.val,
        x_0: x_0.val,
        y_0: y_0.val,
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
      raise @types.ProjError::ParseError("WKT2 root must be GEOGCRS or PROJCRS")
  }
}

///|
fn proj_to_wkt2_method_name(proj : String, is_webmerc : Bool) -> String {
  if is_webmerc {
    return "Popular Visualisation Pseudo Mercator"
  }
  match proj {
    "tmerc" | "utm" => "Transverse Mercator"
    "merc" | "webmerc" => "Mercator (variant A)"
    "lcc" => "Lambert Conic Conformal (2SP)"
    "aea" => "Albers Equal Area"
    "laea" => "Lambert Azimuthal Equal Area"
    "stere" => "Oblique Stereographic"
    "aeqd" => "Azimuthal Equidistant"
    "ortho" => "Orthographic"
    "gnom" => "Gnomonic"
    "eqc" => "Equidistant Cylindrical"
    "cea" => "Cylindrical Equal Area"
    "cass" => "Cassini-Soldner"
    "eqdc" => "Equidistant Conic"
    "poly" => "American Polyconic"
    "sinu" => "Sinusoidal"
    "moll" => "Mollweide"
    "eck4" => "Eckert IV"
    "eqearth" => "Equal Earth"
    "robin" => "Robinson"
    "vandg" => "VanDerGrinten"
    other => other
  }
}

///|
/// Serialize `ProjParams` to an ISO 19162:2019 WKT2 string (`GEOGCRS[...]` or `PROJCRS[...]`).
pub fn to_wkt2(params : @parser.ProjParams, name? : String) -> String {
  let e = params.datum.ellipsoid
  let base_datum = "DATUM[\"\{params.datum.name}\",ELLIPSOID[\"\{e.name}\",\{e.a},\{e.rf},LENGTHUNIT[\"metre\",1]]]"
  if params.proj == "longlat" || params.proj == "latlong" {
    let crs_name = match name {
      Some(n) => n
      None => params.datum.name
    }
    return "GEOGCRS[\"\{crs_name}\",\{base_datum},CS[ellipsoidal,2],AXIS[\"geodetic latitude (Lat)\",north,ORDER[1],ANGLEUNIT[\"degree\",0.0174532925199433]],AXIS[\"geodetic longitude (Lon)\",east,ORDER[2],ANGLEUNIT[\"degree\",0.0174532925199433]]]"
  }
  let is_webmerc = params.proj == "merc" &&
    params.datum.ellipsoid.e2 == 0.0 &&
    params.raw.get("nadgrids") == Some("@null")
  let crs_name = match name {
    Some(n) => n
    None => "\{params.datum.name} / \{params.proj}"
  }
  let method_name = proj_to_wkt2_method_name(params.proj, is_webmerc)
  let buf = StringBuilder()
  buf.write_string(
    "PROJCRS[\"\{crs_name}\",BASEGEOGCRS[\"\{params.datum.name}\",\{base_datum}],CONVERSION[\"\{crs_name}\",METHOD[\"\{method_name}\"]",
  )
  buf.write_string(
    ",PARAMETER[\"Latitude of natural origin\",\{params.lat_0},ANGLEUNIT[\"degree\",0.0174532925199433]]",
  )
  buf.write_string(
    ",PARAMETER[\"Longitude of natural origin\",\{params.lon_0},ANGLEUNIT[\"degree\",0.0174532925199433]]",
  )
  match params.lat_1 {
    Some(v) =>
      buf.write_string(
        ",PARAMETER[\"Latitude of 1st standard parallel\",\{v},ANGLEUNIT[\"degree\",0.0174532925199433]]",
      )
    None => ()
  }
  match params.lat_2 {
    Some(v) =>
      buf.write_string(
        ",PARAMETER[\"Latitude of 2nd standard parallel\",\{v},ANGLEUNIT[\"degree\",0.0174532925199433]]",
      )
    None => ()
  }
  match params.lat_ts {
    Some(v) =>
      match params.lat_1 {
        None =>
          buf.write_string(
            ",PARAMETER[\"Latitude of standard parallel\",\{v},ANGLEUNIT[\"degree\",0.0174532925199433]]",
          )
        Some(_) => ()
      }
    None => ()
  }
  buf.write_string(
    ",PARAMETER[\"Scale factor at natural origin\",\{params.k_0},SCALEUNIT[\"unity\",1]]",
  )
  buf.write_string(
    ",PARAMETER[\"False easting\",\{params.x_0 / params.to_meter},LENGTHUNIT[\"metre\",\{params.to_meter}]]",
  )
  buf.write_string(
    ",PARAMETER[\"False northing\",\{params.y_0 / params.to_meter},LENGTHUNIT[\"metre\",\{params.to_meter}]]",
  )
  buf.write_string(
    "],CS[Cartesian,2],AXIS[\"easting (X)\",east,ORDER[1],LENGTHUNIT[\"metre\",\{params.to_meter}]],AXIS[\"northing (Y)\",north,ORDER[2],LENGTHUNIT[\"metre\",\{params.to_meter}]]]",
  )
  buf.to_string()
}
