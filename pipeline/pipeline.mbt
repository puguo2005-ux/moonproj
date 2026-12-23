///|
/// A single reversible transformation step inside a PROJ `+proj=pipeline`.
#derive(Debug, Eq)
pub(all) enum PipelineStep {
  ProjectionStep(@projections.Projection, Bool)
  CartStep(@types.Ellipsoid, Bool)
  HelmertStep(@types.DatumShift, Bool)
  UnitConvertStep(Double, Double, Bool) // (xy_scale, z_scale, inv)
  AxisSwapStep(Int32, Int32, Int32, Double, Double, Double, Bool) // (i0, i1, i2, s0, s1, s2, inv)
  AffineStep(
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Double,
    Bool,
  ) // (xoff, yoff, zoff, s11, s12, s21, s22, s33, inv)
}

///|
/// Reversible multi-step coordinate transformation pipeline (`+proj=pipeline +step ...`).
#derive(Debug, Eq)
pub struct Pipeline {
  steps : Array[PipelineStep]
}

///|
pub fn Pipeline::new(steps : Array[PipelineStep]) -> Pipeline {
  { steps, }
}

///|
pub fn Pipeline::length(self : Pipeline) -> Int32 {
  self.steps.length()
}

///|
fn split_ws(input : String) -> Array[String] {
  let out : Array[String] = []
  let buf = StringBuilder()
  let mut has = false
  for c in input {
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      if has {
        out.push(buf.to_string())
        buf.reset()
        has = false
      }
    } else {
      buf.write_char(c)
      has = true
    }
  }
  if has {
    out.push(buf.to_string())
  }
  out
}

///|
fn split_comma(s : String) -> Array[String] {
  let out : Array[String] = []
  let buf = StringBuilder()
  for c in s {
    if c == ',' {
      out.push(buf.to_string())
      buf.reset()
    } else {
      buf.write_char(c)
    }
  }
  out.push(buf.to_string())
  out
}

///|
fn parse_opt_double(
  kv : Map[String, String],
  key : String,
  default_val : Double,
) -> Double raise @types.ProjError {
  match kv.get(key) {
    Some(v) =>
      @string.parse_double(v) catch {
        _ =>
          raise @types.ProjError::InvalidParameter(
            "invalid float for +\{key}: \{v}",
          )
      }
    None => default_val
  }
}

///|
fn unit_factor(name : String) -> Double raise @types.ProjError {
  match name.to_lower() {
    "rad" | "radian" | "radians" => 1.0
    "deg" | "degree" | "degrees" => @types.DEG_TO_RAD
    "m" | "meter" | "meters" | "metre" => 1.0
    "km" => 1000.0
    "cm" => 0.01
    "mm" => 0.001
    "ft" => 0.3048
    "us-ft" => 1200.0 / 3937.0
    _ => raise @types.ProjError::InvalidParameter("unknown unit: \{name}")
  }
}

///|
fn parse_axis_spec(
  raw : String,
) -> (Int32, Int32, Int32, Double, Double, Double) raise @types.ProjError {
  let parts = split_comma(raw)
  if parts.length() < 2 || parts.length() > 3 {
    raise @types.ProjError::InvalidParameter(
      "axisswap +order requires 2 or 3 entries, got: \{raw}",
    )
  }
  let idxs : Array[Int32] = [0, 1, 2]
  let signs : Array[Double] = [1.0, 1.0, 1.0]
  for i = 0; i < parts.length(); i = i + 1 {
    let v = @string.parse_int(parts[i].trim().to_owned()) catch {
      _ =>
        raise @types.ProjError::InvalidParameter(
          "invalid axisswap index: \{parts[i]}",
        )
    }
    if v == 0 || v < -3 || v > 3 {
      raise @types.ProjError::InvalidParameter(
        "axisswap index out of range [-3..-1, 1..3]: \{v}",
      )
    }
    if v < 0 {
      idxs[i] = -v - 1
      signs[i] = -1.0
    } else {
      idxs[i] = v - 1
      signs[i] = 1.0
    }
  }
  // Ensure permutation is bijective
  if idxs[0] == idxs[1] || idxs[0] == idxs[2] || idxs[1] == idxs[2] {
    raise @types.ProjError::InvalidParameter(
      "axisswap +order must be a permutation of axes: \{raw}",
    )
  }
  (idxs[0], idxs[1], idxs[2], signs[0], signs[1], signs[2])
}

///|
fn join_tokens(tokens : Array[String]) -> String {
  let buf = StringBuilder()
  for i = 0; i < tokens.length(); i = i + 1 {
    if i > 0 {
      buf.write_char(' ')
    }
    buf.write_string(tokens[i])
  }
  buf.to_string()
}

///|
fn parse_step_tokens(
  tokens : Array[String],
) -> PipelineStep raise @types.ProjError {
  let step_str = join_tokens(tokens)
  let kv = @parser.tokenize_proj(step_str)
  let inv = kv.contains("inv")
  let op = match kv.get("proj") {
    Some(p) => p.to_lower()
    None =>
      raise @types.ProjError::ParseError(
        "pipeline step missing +proj=<operation>: \{step_str}",
      )
  }
  match op {
    "cart" => {
      let params = @parser.parse_proj(step_str)
      PipelineStep::CartStep(params.datum.ellipsoid, inv)
    }
    "helmert" => {
      let dx = parse_opt_double(kv, "x", 0.0)
      let dy = parse_opt_double(kv, "y", 0.0)
      let dz = parse_opt_double(kv, "z", 0.0)
      let mut rx = parse_opt_double(kv, "rx", 0.0)
      let mut ry = parse_opt_double(kv, "ry", 0.0)
      let mut rz = parse_opt_double(kv, "rz", 0.0)
      let ds = parse_opt_double(kv, "s", 0.0)
      match kv.get("convention") {
        Some(c) if c.to_lower() == "coordinate_frame" => {
          rx = -rx
          ry = -ry
          rz = -rz
        }
        _ => ()
      }
      PipelineStep::HelmertStep(
        @types.DatumShift::SevenParam(dx, dy, dz, rx, ry, rz, ds),
        inv,
      )
    }
    "unitconvert" => {
      let xy_in = match kv.get("xy_in") {
        Some(u) => unit_factor(u)
        None => 1.0
      }
      let xy_out = match kv.get("xy_out") {
        Some(u) => unit_factor(u)
        None => 1.0
      }
      let z_in = match kv.get("z_in") {
        Some(u) => unit_factor(u)
        None => 1.0
      }
      let z_out = match kv.get("z_out") {
        Some(u) => unit_factor(u)
        None => 1.0
      }
      PipelineStep::UnitConvertStep(xy_in / xy_out, z_in / z_out, inv)
    }
    "axisswap" => {
      let order_str = match kv.get("order") {
        Some(o) => o
        None =>
          raise @types.ProjError::InvalidParameter(
            "axisswap requires +order=...",
          )
      }
      let (i0, i1, i2, s0, s1, s2) = parse_axis_spec(order_str)
      PipelineStep::AxisSwapStep(i0, i1, i2, s0, s1, s2, inv)
    }
    "affine" => {
      let xoff = parse_opt_double(kv, "xoff", 0.0)
      let yoff = parse_opt_double(kv, "yoff", 0.0)
      let zoff = parse_opt_double(kv, "zoff", 0.0)
      let s11 = parse_opt_double(kv, "s11", 1.0)
      let s12 = parse_opt_double(kv, "s12", 0.0)
      let s21 = parse_opt_double(kv, "s21", 0.0)
      let s22 = parse_opt_double(kv, "s22", 1.0)
      let s33 = parse_opt_double(kv, "s33", 1.0)
      let det = s11 * s22 - s12 * s21
      if det.abs() < 1.0e-15 || s33.abs() < 1.0e-15 {
        raise @types.ProjError::InvalidParameter(
          "affine matrix must be invertible",
        )
      }
      PipelineStep::AffineStep(xoff, yoff, zoff, s11, s12, s21, s22, s33, inv)
    }
    _ => {
      let params = @parser.parse_proj(step_str)
      let proj = @projections.Projection::from_params(params)
      PipelineStep::ProjectionStep(proj, inv)
    }
  }
}

///|
/// Parse a PROJ 6+ `+proj=pipeline +step ...` string into an executable `Pipeline`.
pub fn Pipeline::from_proj(input : String) -> Pipeline raise @types.ProjError {
  let tokens = split_ws(input)
  if tokens.length() == 0 {
    raise @types.ProjError::ParseError("empty pipeline string")
  }
  let mut seen_pipeline = false
  let groups : Array[Array[String]] = []
  let mut cur : Array[String] = []
  let mut in_step = false
  for i = 0; i < tokens.length(); i = i + 1 {
    let tok = tokens[i]
    let lower = tok.to_lower()
    if lower == "+proj=pipeline" {
      seen_pipeline = true
    } else if lower == "+step" {
      if in_step {
        if cur.length() == 0 {
          raise @types.ProjError::ParseError("empty +step in pipeline")
        }
        groups.push(cur)
        cur = []
      }
      in_step = true
    } else if in_step {
      cur.push(tok)
    }
  }
  if in_step {
    if cur.length() == 0 {
      raise @types.ProjError::ParseError("trailing empty +step in pipeline")
    }
    groups.push(cur)
  }
  if !seen_pipeline {
    raise @types.ProjError::ParseError(
      "pipeline string must start with +proj=pipeline",
    )
  }
  if groups.length() == 0 {
    raise @types.ProjError::ParseError(
      "pipeline must contain at least one +step",
    )
  }
  let steps : Array[PipelineStep] = []
  for i = 0; i < groups.length(); i = i + 1 {
    steps.push(parse_step_tokens(groups[i]))
  }
  { steps, }
}

///|
fn apply_step(
  step : PipelineStep,
  p : @types.Coord3D,
  reverse : Bool,
) -> @types.Coord3D raise @types.ProjError {
  match step {
    PipelineStep::ProjectionStep(proj, inv) => {
      let run_inv = inv != reverse
      let out = if run_inv {
        proj.inverse(p.x, p.y)
      } else {
        proj.forward(p.x, p.y)
      }
      @types.Coord3D::new(out.x, out.y, p.z)
    }
    PipelineStep::CartStep(ellps, inv) => {
      let run_inv = inv != reverse
      if run_inv {
        @datum.ecef_to_geodetic(p, ellps)
      } else {
        @datum.geodetic_to_ecef(p.x, p.y, p.z, ellps)
      }
    }
    PipelineStep::HelmertStep(shift, inv) => {
      let run_inv = inv != reverse
      if run_inv {
        @datum.apply_helmert_from_wgs84(p, shift)
      } else {
        @datum.apply_helmert_to_wgs84(p, shift)
      }
    }
    PipelineStep::UnitConvertStep(xy_scale, z_scale, inv) => {
      let run_inv = inv != reverse
      if run_inv {
        @types.Coord3D::new(p.x / xy_scale, p.y / xy_scale, p.z / z_scale)
      } else {
        @types.Coord3D::new(p.x * xy_scale, p.y * xy_scale, p.z * z_scale)
      }
    }
    PipelineStep::AxisSwapStep(i0, i1, i2, s0, s1, s2, inv) => {
      let run_inv = inv != reverse
      let arr = [p.x, p.y, p.z]
      if !run_inv {
        @types.Coord3D::new(arr[i0] * s0, arr[i1] * s1, arr[i2] * s2)
      } else {
        let out = [0.0, 0.0, 0.0]
        out[i0] = arr[0] * s0
        out[i1] = arr[1] * s1
        out[i2] = arr[2] * s2
        @types.Coord3D::new(out[0], out[1], out[2])
      }
    }
    PipelineStep::AffineStep(xoff, yoff, zoff, s11, s12, s21, s22, s33, inv) => {
      let run_inv = inv != reverse
      if !run_inv {
        let x = xoff + s11 * p.x + s12 * p.y
        let y = yoff + s21 * p.x + s22 * p.y
        let z = zoff + s33 * p.z
        @types.Coord3D::new(x, y, z)
      } else {
        let dx = p.x - xoff
        let dy = p.y - yoff
        let dz = p.z - zoff
        let det = s11 * s22 - s12 * s21
        let x = (s22 * dx - s12 * dy) / det
        let y = (-s21 * dx + s11 * dy) / det
        let z = dz / s33
        @types.Coord3D::new(x, y, z)
      }
    }
  }
}

///|
/// Execute the pipeline in the forward direction on a 3D coordinate.
pub fn Pipeline::forward(
  self : Pipeline,
  coord : @types.Coord3D,
) -> @types.Coord3D raise @types.ProjError {
  let mut cur = coord
  for i = 0; i < self.steps.length(); i = i + 1 {
    cur = apply_step(self.steps[i], cur, false)
  }
  cur
}

///|
/// Execute the pipeline in exact reverse order, inverting every step.
pub fn Pipeline::inverse(
  self : Pipeline,
  coord : @types.Coord3D,
) -> @types.Coord3D raise @types.ProjError {
  let mut cur = coord
  let mut i = self.steps.length() - 1
  while i >= 0 {
    cur = apply_step(self.steps[i], cur, true)
    i = i - 1
  }
  cur
}

///|
pub fn Pipeline::forward_2d(
  self : Pipeline,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let out = self.forward(@types.Coord3D::new(x, y, 0.0))
  @types.Coord2D::new(out.x, out.y)
}

///|
pub fn Pipeline::inverse_2d(
  self : Pipeline,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let out = self.inverse(@types.Coord3D::new(x, y, 0.0))
  @types.Coord2D::new(out.x, out.y)
}
