///|
fn extract_number(j : Json, ctx : String) -> Double raise @types.ProjError {
  match j {
    Json::Number(v, ..) => v
    _ =>
      raise @types.ProjError::ParseError(
        "expected numeric coordinate in \{ctx}",
      )
  }
}

///|
fn extract_position(
  j : Json,
) -> (Double, Double, Array[Json]) raise @types.ProjError {
  match j {
    Json::Array(arr) => {
      if arr.length() < 2 {
        raise @types.ProjError::ParseError(
          "GeoJSON position must contain at least 2 numbers",
        )
      }
      let x = extract_number(arr[0], "position[0]")
      let y = extract_number(arr[1], "position[1]")
      let extra : Array[Json] = []
      for i = 2; i < arr.length(); i = i + 1 {
        extra.push(arr[i])
      }
      (x, y, extra)
    }
    _ => raise @types.ProjError::ParseError("GeoJSON position must be an array")
  }
}

///|
fn build_position(x : Double, y : Double, extra : Array[Json]) -> Json {
  let out : Array[Json] = [Json::number(x), Json::number(y)]
  for i = 0; i < extra.length(); i = i + 1 {
    out.push(extra[i])
  }
  Json::array(out)
}

///|
fn transform_position_json(
  j : Json,
  tf : @moonproj.Transformer,
) -> Json raise @types.ProjError {
  let (x, y, extra) = extract_position(j)
  let p = tf.forward(x, y)
  build_position(p.x, p.y, extra)
}

///|
fn transform_pos_list(
  j : Json,
  tf : @moonproj.Transformer,
  max_segment_len : Double?,
) -> Json raise @types.ProjError {
  match j {
    Json::Array(arr) => {
      let out : Array[Json] = []
      match max_segment_len {
        Some(max_len) if max_len > 0.0 && arr.length() >= 2 => {
          let (x0, y0, extra0) = extract_position(arr[0])
          let mut prev_x = x0
          let mut prev_y = y0
          let p0 = tf.forward(x0, y0)
          out.push(build_position(p0.x, p0.y, extra0))
          for i = 1; i < arr.length(); i = i + 1 {
            let (nx, ny, next_extra) = extract_position(arr[i])
            let dist = @math.hypot(nx - prev_x, ny - prev_y)
            if dist > max_len {
              let steps = (dist / max_len).ceil().to_int()
              for s = 1; s < steps; s = s + 1 {
                let frac = s.to_double() / steps.to_double()
                let ix = prev_x + (nx - prev_x) * frac
                let iy = prev_y + (ny - prev_y) * frac
                let ip = tf.forward(ix, iy)
                out.push(Json::array([Json::number(ip.x), Json::number(ip.y)]))
              }
            }
            let np = tf.forward(nx, ny)
            out.push(build_position(np.x, np.y, next_extra))
            prev_x = nx
            prev_y = ny
          }
        }
        _ =>
          for i = 0; i < arr.length(); i = i + 1 {
            out.push(transform_position_json(arr[i], tf))
          }
      }
      Json::array(out)
    }
    _ =>
      raise @types.ProjError::ParseError(
        "expected coordinate array in GeoJSON geometry",
      )
  }
}

///|
fn transform_nested_pos_lists(
  j : Json,
  tf : @moonproj.Transformer,
  max_segment_len : Double?,
) -> Json raise @types.ProjError {
  match j {
    Json::Array(arr) => {
      let out : Array[Json] = []
      for i = 0; i < arr.length(); i = i + 1 {
        out.push(transform_pos_list(arr[i], tf, max_segment_len))
      }
      Json::array(out)
    }
    _ =>
      raise @types.ProjError::ParseError(
        "expected nested coordinate arrays in GeoJSON geometry",
      )
  }
}

///|
fn transform_multipolygon_coords(
  j : Json,
  tf : @moonproj.Transformer,
  max_segment_len : Double?,
) -> Json raise @types.ProjError {
  match j {
    Json::Array(arr) => {
      let out : Array[Json] = []
      for i = 0; i < arr.length(); i = i + 1 {
        out.push(transform_nested_pos_lists(arr[i], tf, max_segment_len))
      }
      Json::array(out)
    }
    _ =>
      raise @types.ProjError::ParseError(
        "expected MultiPolygon coordinate array",
      )
  }
}

///|
fn update_bbox_from_pos(pos : Json, bounds : Array[Double]) -> Unit {
  match pos {
    Json::Array(arr) if arr.length() >= 2 =>
      match (arr[0], arr[1]) {
        (Json::Number(x, ..), Json::Number(y, ..)) =>
          if bounds.length() == 0 {
            bounds.push(x)
            bounds.push(y)
            bounds.push(x)
            bounds.push(y)
          } else {
            if x < bounds[0] {
              bounds[0] = x
            }
            if y < bounds[1] {
              bounds[1] = y
            }
            if x > bounds[2] {
              bounds[2] = x
            }
            if y > bounds[3] {
              bounds[3] = y
            }
          }
        _ => ()
      }
    _ => ()
  }
}

///|
fn walk_coords_for_bbox(
  j : Json,
  depth : Int32,
  bounds : Array[Double],
) -> Unit {
  if depth == 0 {
    update_bbox_from_pos(j, bounds)
    return
  }
  match j {
    Json::Array(arr) =>
      for i = 0; i < arr.length(); i = i + 1 {
        walk_coords_for_bbox(arr[i], depth - 1, bounds)
      }
    _ => ()
  }
}

///|
fn walk_geojson_for_bbox(j : Json, bounds : Array[Double]) -> Unit {
  match j {
    Json::Object(obj) =>
      match obj.get("type") {
        Some(Json::String(t)) =>
          match t {
            "Point" =>
              match obj.get("coordinates") {
                Some(c) => walk_coords_for_bbox(c, 0, bounds)
                None => ()
              }
            "MultiPoint" | "LineString" =>
              match obj.get("coordinates") {
                Some(c) => walk_coords_for_bbox(c, 1, bounds)
                None => ()
              }
            "MultiLineString" | "Polygon" =>
              match obj.get("coordinates") {
                Some(c) => walk_coords_for_bbox(c, 2, bounds)
                None => ()
              }
            "MultiPolygon" =>
              match obj.get("coordinates") {
                Some(c) => walk_coords_for_bbox(c, 3, bounds)
                None => ()
              }
            "GeometryCollection" =>
              match obj.get("geometries") {
                Some(Json::Array(geoms)) =>
                  for i = 0; i < geoms.length(); i = i + 1 {
                    walk_geojson_for_bbox(geoms[i], bounds)
                  }
                _ => ()
              }
            "Feature" =>
              match obj.get("geometry") {
                Some(g) => walk_geojson_for_bbox(g, bounds)
                None => ()
              }
            "FeatureCollection" =>
              match obj.get("features") {
                Some(Json::Array(feats)) =>
                  for i = 0; i < feats.length(); i = i + 1 {
                    walk_geojson_for_bbox(feats[i], bounds)
                  }
                _ => ()
              }
            _ => ()
          }
        _ => ()
      }
    _ => ()
  }
}

///|
/// Compute the 2D bounding box `[min_x, min_y, max_x, max_y]` of any GeoJSON object.
pub fn compute_bbox(json : Json) -> Array[Double]? {
  let bounds : Array[Double] = []
  walk_geojson_for_bbox(json, bounds)
  if bounds.length() == 4 {
    Some(bounds)
  } else {
    None
  }
}

///|
fn attach_updated_bbox_if_present(
  src_obj : Map[String, Json],
  dst_obj : Map[String, Json],
) -> Json {
  let result = Json::object(dst_obj)
  if src_obj.contains("bbox") {
    match compute_bbox(result) {
      Some(b) => {
        dst_obj["bbox"] = Json::array([
          Json::number(b[0]),
          Json::number(b[1]),
          Json::number(b[2]),
          Json::number(b[3]),
        ])
        return Json::object(dst_obj)
      }
      None => ()
    }
  }
  result
}

///|
/// Reproject any RFC 7946 GeoJSON `Json` value using `tf`.
/// Supports Point, MultiPoint, LineString, MultiLineString, Polygon, MultiPolygon,
/// GeometryCollection, Feature, and FeatureCollection while preserving `properties`
/// and extra Z/M coordinate dimensions.
/// When `max_segment_len` is provided (in source CRS units), line and polygon edges
/// longer than `max_segment_len` are densified prior to projection.
pub fn reproject_json(
  json : Json,
  tf : @moonproj.Transformer,
  max_segment_len? : Double,
) -> Json raise @types.ProjError {
  match json {
    Json::Null => Json::null()
    Json::Object(obj) => {
      let typ = match obj.get("type") {
        Some(Json::String(t)) => t
        _ =>
          raise @types.ProjError::ParseError(
            "GeoJSON object missing string `type` field",
          )
      }
      let out : Map[String, Json] = Map([])
      obj.each(fn(k, v) { out[k] = v })
      match typ {
        "Point" =>
          match obj.get("coordinates") {
            Some(c) => out["coordinates"] = transform_position_json(c, tf)
            None =>
              raise @types.ProjError::ParseError("Point missing `coordinates`")
          }
        "MultiPoint" =>
          match obj.get("coordinates") {
            Some(c) => out["coordinates"] = transform_pos_list(c, tf, None)
            None =>
              raise @types.ProjError::ParseError(
                "MultiPoint missing `coordinates`",
              )
          }
        "LineString" =>
          match obj.get("coordinates") {
            Some(c) =>
              out["coordinates"] = transform_pos_list(c, tf, max_segment_len)
            None =>
              raise @types.ProjError::ParseError(
                "LineString missing `coordinates`",
              )
          }
        "MultiLineString" | "Polygon" =>
          match obj.get("coordinates") {
            Some(c) =>
              out["coordinates"] = transform_nested_pos_lists(
                c, tf, max_segment_len,
              )
            None =>
              raise @types.ProjError::ParseError("\{typ} missing `coordinates`")
          }
        "MultiPolygon" =>
          match obj.get("coordinates") {
            Some(c) =>
              out["coordinates"] = transform_multipolygon_coords(
                c, tf, max_segment_len,
              )
            None =>
              raise @types.ProjError::ParseError(
                "MultiPolygon missing `coordinates`",
              )
          }
        "GeometryCollection" =>
          match obj.get("geometries") {
            Some(Json::Array(geoms)) => {
              let next_geoms : Array[Json] = []
              for i = 0; i < geoms.length(); i = i + 1 {
                next_geoms.push(reproject_json(geoms[i], tf, max_segment_len?))
              }
              out["geometries"] = Json::array(next_geoms)
            }
            _ =>
              raise @types.ProjError::ParseError(
                "GeometryCollection missing `geometries` array",
              )
          }
        "Feature" =>
          match obj.get("geometry") {
            Some(g) => out["geometry"] = reproject_json(g, tf, max_segment_len?)
            None =>
              raise @types.ProjError::ParseError("Feature missing `geometry`")
          }
        "FeatureCollection" =>
          match obj.get("features") {
            Some(Json::Array(feats)) => {
              let next_feats : Array[Json] = []
              for i = 0; i < feats.length(); i = i + 1 {
                next_feats.push(reproject_json(feats[i], tf, max_segment_len?))
              }
              out["features"] = Json::array(next_feats)
            }
            _ =>
              raise @types.ProjError::ParseError(
                "FeatureCollection missing `features` array",
              )
          }
        other =>
          raise @types.ProjError::ParseError(
            "unsupported GeoJSON type: \{other}",
          )
      }
      attach_updated_bbox_if_present(obj, out)
    }
    _ =>
      raise @types.ProjError::ParseError("GeoJSON root value must be an object")
  }
}

///|
/// Parse and reproject a GeoJSON string using an existing `Transformer`.
pub fn reproject_geojson(
  geojson_str : String,
  tf : @moonproj.Transformer,
  max_segment_len? : Double,
  indent? : Int32,
) -> String raise @types.ProjError {
  let parsed = @json.parse(geojson_str) catch {
    err => raise @types.ProjError::ParseError("invalid JSON: \{err}")
  }
  let reprojected = reproject_json(parsed, tf, max_segment_len?)
  reprojected.stringify(indent?)
}

///|
/// Convenience helper: parse and reproject a GeoJSON string between two EPSG or PROJ CRS strings.
pub fn reproject_geojson_str(
  geojson_str : String,
  src_crs : String,
  dst_crs : String,
  max_segment_len? : Double,
  indent? : Int32,
) -> String raise @types.ProjError {
  let tf = @moonproj.Transformer::from_str(src_crs, dst_crs)
  reproject_geojson(geojson_str, tf, max_segment_len?, indent?)
}
