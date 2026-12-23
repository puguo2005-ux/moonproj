///|
fn json_str_field(obj : Map[String, Json], key : String) -> String? {
  match obj.get(key) {
    Some(Json::String(s)) => Some(s)
    _ => None
  }
}

///|
fn json_num_field(obj : Map[String, Json], key : String) -> Double? {
  match obj.get(key) {
    Some(Json::Number(v, ..)) => Some(v)
    _ => None
  }
}

///|
fn parse_projjson_datum(
  obj : Map[String, Json],
) -> @types.Datum raise @types.ProjError {
  let holder = match obj.get("datum") {
    Some(Json::Object(d)) => d
    _ =>
      match obj.get("datum_ensemble") {
        Some(Json::Object(e)) => e
        _ =>
          raise @types.ProjError::ParseError(
            "PROJJSON GeographicCRS missing `datum` or `datum_ensemble`",
          )
      }
  }
  let name = match json_str_field(holder, "name") {
    Some(n) => n
    None => "Unknown"
  }
  let ellipsoid = match holder.get("ellipsoid") {
    Some(Json::Object(eobj)) => {
      let ename = match json_str_field(eobj, "name") {
        Some(n) => n
        None => "Custom"
      }
      match json_num_field(eobj, "radius") {
        Some(r) => @types.Ellipsoid::sphere(r)
        None => {
          let a = match json_num_field(eobj, "semi_major_axis") {
            Some(v) => v
            None =>
              raise @types.ProjError::ParseError(
                "PROJJSON ellipsoid missing `semi_major_axis`",
              )
          }
          match json_num_field(eobj, "inverse_flattening") {
            Some(rf) => @types.Ellipsoid::from_a_rf(ename, a, rf)
            None =>
              match json_num_field(eobj, "semi_minor_axis") {
                Some(b) => @types.Ellipsoid::from_a_b(ename, a, b)
                None => @types.Ellipsoid::sphere(a)
              }
          }
        }
      }
    }
    _ =>
      raise @types.ProjError::ParseError(
        "PROJJSON datum missing `ellipsoid` object",
      )
  }
  { name, ellipsoid, shift: @types.DatumShift::Identity, }
}

///|
fn projjson_unit_to_meter(unit_val : Json?) -> Double {
  match unit_val {
    Some(Json::Object(u)) =>
      match json_num_field(u, "conversion_factor") {
        Some(f) if f > 0.0 => f
        _ => 1.0
      }
    Some(Json::String(s)) =>
      match s.to_lower() {
        "kilometre" | "kilometer" | "km" => 1000.0
        "foot" | "ft" => 0.3048
        "us survey foot" | "us-ft" => 1200.0 / 3937.0
        _ => 1.0
      }
    _ => 1.0
  }
}

///|
/// Parse an OGC PROJJSON string (`GeographicCRS` or `ProjectedCRS`) into `ProjParams`.
pub fn parse_projjson(
  input : String,
) -> @parser.ProjParams raise @types.ProjError {
  let root = @json.parse(input) catch {
    err => raise @types.ProjError::ParseError("invalid PROJJSON: \{err}")
  }
  match root {
    Json::Object(obj) =>
      match json_str_field(obj, "type") {
        Some("GeographicCRS") => {
          let datum = parse_projjson_datum(obj)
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
        Some("ProjectedCRS") => {
          let base = match obj.get("base_crs") {
            Some(Json::Object(b)) => b
            _ =>
              raise @types.ProjError::ParseError(
                "PROJJSON ProjectedCRS missing `base_crs`",
              )
          }
          let mut datum = parse_projjson_datum(base)
          let conv = match obj.get("conversion") {
            Some(Json::Object(c)) => c
            _ =>
              raise @types.ProjError::ParseError(
                "PROJJSON ProjectedCRS missing `conversion`",
              )
          }
          let method_name = match conv.get("method") {
            Some(Json::Object(m)) =>
              match json_str_field(m, "name") {
                Some(n) => n
                None =>
                  raise @types.ProjError::ParseError(
                    "PROJJSON conversion.method missing `name`",
                  )
              }
            _ =>
              raise @types.ProjError::ParseError(
                "PROJJSON conversion missing `method`",
              )
          }
          let (proj, is_pseudo_merc) = map_wkt2_method_name(method_name)
          let mut to_meter = 1.0
          match obj.get("coordinate_system") {
            Some(Json::Object(cs)) =>
              match cs.get("axis") {
                Some(Json::Array(axes)) if axes.length() > 0 =>
                  match axes[0] {
                    Json::Object(a0) =>
                      to_meter = projjson_unit_to_meter(a0.get("unit"))
                    _ => ()
                  }
                _ => ()
              }
            _ => ()
          }

          let lon_0 : Ref[Double] = { val: 0.0, }
          let lat_0 : Ref[Double] = { val: 0.0, }
          let lat_1 : Ref[Double?] = { val: None, }
          let lat_2 : Ref[Double?] = { val: None, }
          let lat_ts : Ref[Double?] = { val: None, }
          let k_0 : Ref[Double] = { val: 1.0, }
          let x_0 : Ref[Double] = { val: 0.0, }
          let y_0 : Ref[Double] = { val: 0.0, }

          match conv.get("parameters") {
            Some(Json::Array(arr)) =>
              for i = 0; i < arr.length(); i = i + 1 {
                match arr[i] {
                  Json::Object(pobj) =>
                    match
                      (
                        json_str_field(pobj, "name"),
                        json_num_field(pobj, "value"),
                      ) {
                      (Some(pname), Some(pval)) => {
                        let p_unit = projjson_unit_to_meter(pobj.get("unit"))
                        let eff_unit = if p_unit != 1.0 {
                          p_unit
                        } else {
                          to_meter
                        }
                        apply_wkt2_param(
                          proj, pname, pval, eff_unit, lon_0, lat_0, lat_1, lat_2,
                          lat_ts, k_0, x_0, y_0,
                        )
                      }
                      _ => ()
                    }
                  _ => ()
                }
              }
            _ => ()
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
          raise @types.ProjError::ParseError(
            "PROJJSON `type` must be GeographicCRS or ProjectedCRS",
          )
      }
    _ => raise @types.ProjError::ParseError("PROJJSON root must be an object")
  }
}

///|
fn make_projjson_param(name : String, value : Double, unit : String) -> Json {
  let m : Map[String, Json] = Map([])
  m["name"] = Json::string(name)
  m["value"] = Json::number(value)
  m["unit"] = Json::string(unit)
  Json::object(m)
}

///|
/// Serialize `ProjParams` to an OGC PROJJSON `Json` value.
pub fn to_projjson(params : @parser.ProjParams, name? : String) -> Json {
  let e = params.datum.ellipsoid
  let ellps_obj : Map[String, Json] = Map([])
  ellps_obj["name"] = Json::string(e.name)
  ellps_obj["semi_major_axis"] = Json::number(e.a)
  ellps_obj["inverse_flattening"] = Json::number(e.rf)

  let datum_obj : Map[String, Json] = Map([])
  datum_obj["type"] = Json::string("GeodeticReferenceFrame")
  datum_obj["name"] = Json::string(params.datum.name)
  datum_obj["ellipsoid"] = Json::object(ellps_obj)

  let geog_obj : Map[String, Json] = Map([])
  geog_obj["type"] = Json::string("GeographicCRS")
  geog_obj["name"] = Json::string(params.datum.name)
  geog_obj["datum"] = Json::object(datum_obj)

  if params.proj == "longlat" || params.proj == "latlong" {
    match name {
      Some(n) => geog_obj["name"] = Json::string(n)
      None => ()
    }
    return Json::object(geog_obj)
  }

  let is_webmerc = params.proj == "merc" &&
    params.datum.ellipsoid.e2 == 0.0 &&
    params.raw.get("nadgrids") == Some("@null")
  let crs_name = match name {
    Some(n) => n
    None => "\{params.datum.name} / \{params.proj}"
  }
  let method_obj : Map[String, Json] = Map([])
  method_obj["name"] = Json::string(
    proj_to_wkt2_method_name(params.proj, is_webmerc),
  )

  let plist : Array[Json] = [
    make_projjson_param("Latitude of natural origin", params.lat_0, "degree"),
    make_projjson_param("Longitude of natural origin", params.lon_0, "degree"),
  ]
  match params.lat_1 {
    Some(v) =>
      plist.push(
        make_projjson_param("Latitude of 1st standard parallel", v, "degree"),
      )
    None => ()
  }
  match params.lat_2 {
    Some(v) =>
      plist.push(
        make_projjson_param("Latitude of 2nd standard parallel", v, "degree"),
      )
    None => ()
  }
  match params.lat_ts {
    Some(v) =>
      match params.lat_1 {
        None =>
          plist.push(
            make_projjson_param("Latitude of standard parallel", v, "degree"),
          )
        Some(_) => ()
      }
    None => ()
  }
  plist.push(
    make_projjson_param("Scale factor at natural origin", params.k_0, "unity"),
  )
  plist.push(
    make_projjson_param("False easting", params.x_0 / params.to_meter, "metre"),
  )
  plist.push(
    make_projjson_param("False northing", params.y_0 / params.to_meter, "metre"),
  )

  let conv_obj : Map[String, Json] = Map([])
  conv_obj["name"] = Json::string(crs_name)
  conv_obj["method"] = Json::object(method_obj)
  conv_obj["parameters"] = Json::array(plist)

  let root : Map[String, Json] = Map([])
  root["type"] = Json::string("ProjectedCRS")
  root["name"] = Json::string(crs_name)
  root["base_crs"] = Json::object(geog_obj)
  root["conversion"] = Json::object(conv_obj)
  Json::object(root)
}

///|
/// Serialize `ProjParams` to a PROJJSON string.
pub fn to_projjson_string(
  params : @parser.ProjParams,
  name? : String,
  indent? : Int32,
) -> String {
  to_projjson(params, name?).stringify(indent?)
}
