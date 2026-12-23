///|
fn pow10_int(p : Int32) -> Double {
  let mut acc = 1.0
  let n = if p < 0 { 0 } else if p > 8 { 8 } else { p }
  for _i = 0; _i < n; _i = _i + 1 {
    acc = acc * 10.0
  }
  acc
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Format a decimal degree value into a canonical DMS string such as
/// `"39°54'33.48\"N"` (`is_lat = true`) or `"116°23'50.64\"E"` (`is_lat = false`).
pub fn format_dms(
  deg : Double,
  is_lat : Bool,
  precision~ : Int32 = 2,
) -> String {
  let prec = if precision < 0 {
    0
  } else if precision > 6 {
    6
  } else {
    precision
  }
  let hemi = if is_lat {
    if deg < 0.0 {
      "S"
    } else {
      "N"
    }
  } else if deg < 0.0 {
    "W"
  } else {
    "E"
  }
  let scale = pow10_int(prec)
  let total_sec_scaled = (deg.abs() * 3600.0 * scale + 0.5).floor()
  let sec_unit = 60.0 * scale
  let deg_unit = 3600.0 * scale
  let d = (total_sec_scaled / deg_unit).floor().to_int()
  let rem_after_d = total_sec_scaled - d.to_double() * deg_unit
  let m = (rem_after_d / sec_unit).floor().to_int()
  let rem_sec_scaled = (rem_after_d - m.to_double() * sec_unit).round().to_int()

  let m_str = pad2(m)
  if prec == 0 {
    let s_str = pad2(rem_sec_scaled)
    "\{d}°\{m_str}'\{s_str}\"\{hemi}"
  } else {
    let scale_i = scale.round().to_int()
    let whole_s = rem_sec_scaled / scale_i
    let frac_s = rem_sec_scaled % scale_i
    let whole_str = pad2(whole_s)
    let raw_frac = "\{frac_s}"
    let pad_zeros = prec - raw_frac.length()
    let buf = StringBuilder()
    buf.write_string("\{d}°\{m_str}'\{whole_str}.")
    for _k = 0; _k < pad_zeros; _k = _k + 1 {
      buf.write_char('0')
    }
    buf.write_string(raw_frac)
    buf.write_char('"')
    buf.write_string(hemi)
    buf.to_string()
  }
}

///|
/// Parse either a decimal degree string (`"116.3974"`, `"-73.9857"`) or a
/// Degrees-Minutes-Seconds / Degrees-Minutes string (`"39°54'33.48\"N"`,
/// `"116d 23m 50.64s E"`, `"-33:52:07.68"`, `"39°54.558'N"`) into decimal degrees.
pub fn parse_dms(raw : String) -> Double raise @types.ProjError {
  let trimmed = raw.trim().to_owned()
  if trimmed == "" {
    raise @types.ProjError::ParseError("empty coordinate string")
  }

  let mut sign = 1.0
  let mut has_hemi_neg = false
  let nums : Array[Double] = []
  let num_buf = StringBuilder()

  let flush_num = () => {
    let s = num_buf.to_string()
    if s != "" {
      let v = @string.parse_double(s) catch {
        _ =>
          raise @types.ProjError::ParseError(
            "invalid numeric token '\{s}' in DMS '\{raw}'",
          )
      }
      nums.push(v)
      num_buf.reset()
    }
  }

  for ch in trimmed {
    if (ch >= '0' && ch <= '9') || ch == '.' || ch == '-' || ch == '+' {
      if (ch == '-' || ch == '+') && num_buf.to_string() != "" {
        flush_num()
      }
      num_buf.write_char(ch)
    } else if ch == 'S' || ch == 's' || ch == 'W' || ch == 'w' {
      // 's'/'S' after a third number may be seconds unit ("50.6sE"), or hemisphere S!
      // Distinguish: if we currently have 2 numbers flushed and digits in num_buf, it's seconds unit 's' unless at end with no E/W/N.
      flush_num()
      if ch == 'W' || ch == 'w' {
        has_hemi_neg = true
      } else if ch == 'S' {
        has_hemi_neg = true
        // lowercase 's': treat as seconds marker if we just completed the 3rd component, else South if < 3
      } else if nums.length() < 3 {
        has_hemi_neg = true
      }
    } else if ch == 'N' || ch == 'n' || ch == 'E' || ch == 'e' {
      // Be careful with scientific notation like "1.5e-3" only when buffer holds digits
      let cur = num_buf.to_string()
      if (ch == 'e' || ch == 'E') &&
        nums.length() == 0 &&
        cur != "" &&
        !trimmed.contains("°") &&
        !trimmed.contains("'") &&
        !trimmed.contains("d") {
        // could be scientific notation or trailing E hemisphere; check next char by trying plain parse first below
        flush_num()
      } else {
        flush_num()
      }
    } else if ch == '°' ||
      ch == '\'' ||
      ch == '"' ||
      ch == '′' ||
      ch == '″' ||
      ch == ':' ||
      ch == 'd' ||
      ch == 'D' ||
      ch == 'm' ||
      ch == 'M' ||
      ch == ' ' ||
      ch == '\t' ||
      ch == ',' {
      flush_num()
    } else {
      raise @types.ProjError::ParseError(
        "unexpected character '\{ch}' in coordinate '\{raw}'",
      )
    }
  }
  flush_num()

  if nums.length() == 0 {
    raise @types.ProjError::ParseError("no numeric value in '\{raw}'")
  }
  if nums.length() > 3 {
    raise @types.ProjError::ParseError(
      "too many DMS components (\{nums.length()}) in '\{raw}'",
    )
  }

  let d0 = nums[0]
  if d0 < 0.0 || trimmed.has_prefix("-") {
    sign = -1.0
  }
  if has_hemi_neg {
    sign = -1.0
  }

  let deg_abs = d0.abs()
  let min_val = if nums.length() >= 2 { nums[1] } else { 0.0 }
  let sec_val = if nums.length() == 3 { nums[2] } else { 0.0 }

  if min_val < 0.0 || min_val >= 60.0 {
    raise @types.ProjError::InvalidParameter(
      "DMS minutes out of [0, 60): \{min_val}",
    )
  }
  if sec_val < 0.0 || sec_val >= 60.0 {
    raise @types.ProjError::InvalidParameter(
      "DMS seconds out of [0, 60): \{sec_val}",
    )
  }

  sign * (deg_abs + min_val / 60.0 + sec_val / 3600.0)
}
