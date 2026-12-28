///|
/// Pure MoonBit Cartographic Choropleth Classification Engine:
/// - Exact Fisher-Jenks Natural Breaks dynamic programming (`O(k * n^2)`) with
///   numerically stable shifted prefix sums and Goodness of Variance Fit (GVF).
/// - Quantile, Equal-Interval, and Custom break classification.
/// - Built-in ColorBrewer (Apache-2.0, Cynthia Brewer) and Viridis cartographic
///   ramps (3 to 7 classes), intentionally scoped to thematic map rendering.

///|
#derive(Debug, Eq)
pub(all) enum ClassMethod {
  Jenks
  Quantile
  EqualInterval
  Custom(Array[Double])
}

///|
#derive(Debug, Eq)
pub(all) enum ColorRamp {
  YlGnBu
  OrRd
  PuBuGn
  Blues
  RdYlBu
  Viridis
  CustomRamp(Array[String])
}

///|
/// Thematic classification result including class boundaries, Goodness of Variance
/// Fit (`gvf` in `[0, 1]`), class counts, and assigned hex colors.
#derive(Debug, Eq)
pub(all) struct ClassBreaks {
  scheme : ClassMethod
  num_classes : Int32
  min_val : Double
  max_val : Double
  bounds : Array[Double] // length = num_classes + 1
  gvf : Double
  colors : Array[String] // length = num_classes
  counts : Array[Int32] // length = num_classes
}

///|
/// High-level specification for mapping feature IDs to thematic choropleth fills.
#derive(Debug, Eq)
pub(all) struct ChoroplethSpec {
  values : Map[String, Double]
  num_classes : Int32
  scheme : ClassMethod
  ramp : ColorRamp
  legend_title : String
  unit : String
  no_data_color : String
}

///|
pub fn ChoroplethSpec::new(
  values : Map[String, Double],
  num_classes~ : Int32 = 5,
  scheme~ : ClassMethod = ClassMethod::Jenks,
  ramp~ : ColorRamp = ColorRamp::YlGnBu,
  legend_title~ : String = "Thematic Value",
  unit~ : String = "",
  no_data_color~ : String = "",
) -> ChoroplethSpec {
  { values, num_classes, scheme, ramp, legend_title, unit, no_data_color, }
}

///|
/// Parse a classification method string (`"jenks"`, `"quantile"`, `"equal"`).
pub fn parse_class_method(name : String) -> ClassMethod {
  match name {
    "quantile" => ClassMethod::Quantile
    "equal" | "equal_interval" | "equal-interval" => ClassMethod::EqualInterval
    _ => ClassMethod::Jenks
  }
}

///|
/// Parse a built-in cartographic color ramp ID (`"ylgnbu"`, `"orrd"`, `"pubugn"`, `"blues"`, `"rdylbu"`, `"viridis"`).
pub fn parse_color_ramp(name : String) -> ColorRamp {
  match name {
    "orrd" | "OrRd" => ColorRamp::OrRd
    "pubugn" | "PuBuGn" => ColorRamp::PuBuGn
    "blues" | "Blues" => ColorRamp::Blues
    "rdylbu" | "RdYlBu" => ColorRamp::RdYlBu
    "viridis" | "Viridis" => ColorRamp::Viridis
    _ => ColorRamp::YlGnBu
  }
}

///|
pub fn class_method_label(m : ClassMethod) -> String {
  match m {
    ClassMethod::Jenks => "Fisher-Jenks"
    ClassMethod::Quantile => "Quantile"
    ClassMethod::EqualInterval => "Equal Interval"
    ClassMethod::Custom(_) => "Custom"
  }
}

///|
/// Return `k` cartographic colors from a built-in ColorBrewer (Apache-2.0) or Viridis ramp.
pub fn palette_colors(ramp : ColorRamp, num_classes : Int32) -> Array[String] {
  let k = if num_classes < 1 { 1 } else { num_classes }
  match ramp {
    ColorRamp::CustomRamp(cols) =>
      if cols.length() == 0 {
        palette_colors(ColorRamp::YlGnBu, k)
      } else {
        let out : Array[String] = []
        for i = 0; i < k; i = i + 1 {
          let idx = if k == 1 {
            cols.length() / 2
          } else {
            i * (cols.length() - 1) / (k - 1)
          }
          out.push(cols[idx])
        }
        out
      }
    ColorRamp::YlGnBu =>
      match k {
        1 => ["#2c7fb8"]
        2 => ["#edf8b1", "#2c7fb8"]
        3 => ["#edf8b1", "#7fcdbb", "#2c7fb8"]
        4 => ["#ffffcc", "#a1dab4", "#41b6c4", "#225ea8"]
        5 => ["#ffffcc", "#a1dab4", "#41b6c4", "#2c7fb8", "#253494"]
        6 => ["#ffffcc", "#c7e9b4", "#7fcdbb", "#41b6c4", "#2c7fb8", "#253494"]
        7 =>
          [
            "#ffffcc", "#c7e9b4", "#7fcdbb", "#41b6c4", "#1d91c0", "#225ea8", "#0c2c84",
          ]
        _ =>
          resample_hex_list(
            [
              "#ffffcc", "#c7e9b4", "#7fcdbb", "#41b6c4", "#1d91c0", "#225ea8", "#0c2c84",
            ],
            k,
          )
      }
    ColorRamp::OrRd =>
      match k {
        1 => ["#e34a33"]
        2 => ["#fee8c8", "#e34a33"]
        3 => ["#fee8c8", "#fdbb84", "#e34a33"]
        4 => ["#fef0d9", "#fdcc8a", "#fc8d59", "#d7301f"]
        5 => ["#fef0d9", "#fdcc8a", "#fc8d59", "#e34a33", "#b30000"]
        6 => ["#fef0d9", "#fdd49e", "#fdbb84", "#fc8d59", "#e34a33", "#b30000"]
        7 =>
          [
            "#fef0d9", "#fdd49e", "#fdbb84", "#fc8d59", "#ef6548", "#d7301f", "#990000",
          ]
        _ =>
          resample_hex_list(
            [
              "#fef0d9", "#fdd49e", "#fdbb84", "#fc8d59", "#ef6548", "#d7301f", "#990000",
            ],
            k,
          )
      }
    ColorRamp::PuBuGn =>
      match k {
        1 => ["#1c9099"]
        2 => ["#ece2f0", "#1c9099"]
        3 => ["#ece2f0", "#a6bddb", "#1c9099"]
        4 => ["#f6eff7", "#bdc9e1", "#67a9cf", "#02818a"]
        5 => ["#f6eff7", "#bdc9e1", "#67a9cf", "#1c9099", "#016c59"]
        6 => ["#f6eff7", "#d0d1e6", "#a6bddb", "#67a9cf", "#1c9099", "#016c59"]
        7 =>
          [
            "#f6eff7", "#d0d1e6", "#a6bddb", "#67a9cf", "#3690c0", "#02818a", "#016450",
          ]
        _ =>
          resample_hex_list(
            [
              "#f6eff7", "#d0d1e6", "#a6bddb", "#67a9cf", "#3690c0", "#02818a", "#016450",
            ],
            k,
          )
      }
    ColorRamp::Blues =>
      match k {
        1 => ["#3182bd"]
        2 => ["#deebf7", "#3182bd"]
        3 => ["#deebf7", "#9ecae1", "#3182bd"]
        4 => ["#eff3ff", "#bdd7e7", "#6baed6", "#2171b5"]
        5 => ["#eff3ff", "#bdd7e7", "#6baed6", "#3182bd", "#08519c"]
        6 => ["#eff3ff", "#c6dbef", "#9ecae1", "#6baed6", "#3182bd", "#08519c"]
        7 =>
          [
            "#eff3ff", "#c6dbef", "#9ecae1", "#6baed6", "#4292c6", "#2171b5", "#084594",
          ]
        _ =>
          resample_hex_list(
            [
              "#eff3ff", "#c6dbef", "#9ecae1", "#6baed6", "#4292c6", "#2171b5", "#084594",
            ],
            k,
          )
      }
    ColorRamp::RdYlBu =>
      match k {
        1 => ["#ffffbf"]
        2 => ["#fc8d59", "#91bfdb"]
        3 => ["#fc8d59", "#ffffbf", "#91bfdb"]
        4 => ["#d7191c", "#fdae61", "#abd9e9", "#2c7bb6"]
        5 => ["#d7191c", "#fdae61", "#ffffbf", "#abd9e9", "#2c7bb6"]
        6 => ["#d73027", "#fc8d59", "#fee090", "#e0f3f8", "#91bfdb", "#4575b4"]
        7 =>
          [
            "#d73027", "#fc8d59", "#fee090", "#ffffbf", "#e0f3f8", "#91bfdb", "#4575b4",
          ]
        _ =>
          resample_hex_list(
            [
              "#d73027", "#fc8d59", "#fee090", "#ffffbf", "#e0f3f8", "#91bfdb", "#4575b4",
            ],
            k,
          )
      }
    ColorRamp::Viridis =>
      match k {
        1 => ["#21918c"]
        2 => ["#440154", "#fde725"]
        3 => ["#440154", "#21918c", "#fde725"]
        4 => ["#440154", "#31688e", "#35b779", "#fde725"]
        5 => ["#440154", "#3b528b", "#21918c", "#5ec962", "#fde725"]
        6 => ["#440154", "#414487", "#2a788e", "#22a884", "#7ad151", "#fde725"]
        7 =>
          [
            "#440154", "#443983", "#31688e", "#21918c", "#35b779", "#90d743", "#fde725",
          ]
        _ =>
          resample_hex_list(
            [
              "#440154", "#443983", "#31688e", "#21918c", "#35b779", "#90d743", "#fde725",
            ],
            k,
          )
      }
  }
}

///|
fn resample_hex_list(base : Array[String], k : Int32) -> Array[String] {
  let out : Array[String] = []
  for i = 0; i < k; i = i + 1 {
    let idx = if k <= 1 { 0 } else { i * (base.length() - 1) / (k - 1) }
    out.push(base[idx])
  }
  out
}

///|
fn sort_doubles(arr : Array[Double]) -> Unit {
  arr.sort_by(fn(a, b) { if a < b { -1 } else if a > b { 1 } else { 0 } })
}

///|
/// Sum of squared deviations from the mean for sorted slice `sorted[lo..=hi]`
/// using shifted prefix sums for numerical stability.
fn slice_ssd(
  prefix_sum : Array[Double],
  prefix_sq : Array[Double],
  lo : Int32,
  hi : Int32,
) -> Double {
  let cnt = (hi - lo + 1).to_double()
  if cnt <= 1.0 {
    return 0.0
  }
  let s = prefix_sum[hi + 1] - prefix_sum[lo]
  let sq = prefix_sq[hi + 1] - prefix_sq[lo]
  let ssd = sq - s * s / cnt
  if ssd < 0.0 {
    0.0
  } else {
    ssd
  }
}

///|
/// Exact Fisher-Jenks Natural Breaks dynamic programming on a sorted non-empty array.
/// Returns `(bounds, gvf)` where `bounds.length() == k + 1` and `gvf` is the
/// Goodness of Variance Fit (`1 - SDCM / SDAM`).
fn fisher_jenks_dp(
  sorted : Array[Double],
  requested_k : Int32,
) -> (Array[Double], Double) {
  let n = sorted.length()
  let k = if requested_k < 1 {
    1
  } else if requested_k > n {
    n
  } else {
    requested_k
  }
  let min_v = sorted[0]
  let max_v = sorted[n - 1]

  // Shift by `min_v` to avoid catastrophic cancellation on large magnitudes (e.g. 1e12).
  let p_sum : Array[Double] = Array::make(n + 1, 0.0)
  let p_sq : Array[Double] = Array::make(n + 1, 0.0)
  for i = 0; i < n; i = i + 1 {
    let d = sorted[i] - min_v
    p_sum[i + 1] = p_sum[i] + d
    p_sq[i + 1] = p_sq[i] + d * d
  }
  let sdam = slice_ssd(p_sum, p_sq, 0, n - 1)
  if k == 1 || sdam <= 1.0e-15 {
    let bounds : Array[Double] = Array::make(k + 1, min_v)
    for j = 0; j <= k; j = j + 1 {
      bounds[j] = min_v + (max_v - min_v) * j.to_double() / k.to_double()
    }
    return (bounds, 1.0)
  }

  // DP tables: `dp[c * n + i]` = min SSD partitioning `sorted[0..=i]` into `c + 1` classes.
  // `split[c * n + i]` = start index of the `(c + 1)`-th class.
  let inf = 1.0e300
  let dp : Array[Double] = Array::make(k * n, inf)
  let split : Array[Int32] = Array::make(k * n, 0)

  // Base case: 1 class (c = 0)
  for i = 0; i < n; i = i + 1 {
    dp[i] = slice_ssd(p_sum, p_sq, 0, i)
    split[i] = 0
  }

  // Transition: c = 1 .. k - 1 (number of classes = c + 1)
  // Scan `m` downward from `i` to `c`: `slice_ssd(m, i)` grows monotonically as `m` decreases,
  // enabling exact branch-and-bound early exit while preserving bit-identical optimal breaks!
  for c = 1; c < k; c = c + 1 {
    let row = c * n
    let prev_row = (c - 1) * n
    for i = c; i < n; i = i + 1 {
      let mut best_cost = inf
      let mut best_m = i
      let mut m = i
      while m >= c {
        let w_ssd = slice_ssd(p_sum, p_sq, m, i)
        if w_ssd >= best_cost {
          break
        }
        let cost = dp[prev_row + m - 1] + w_ssd
        if cost < best_cost {
          best_cost = cost
          best_m = m
        }
        m = m - 1
      }
      dp[row + i] = best_cost
      split[row + i] = best_m
    }
  }

  // Backtrack class start indices
  let starts : Array[Int32] = Array::make(k, 0)
  let mut cur = n - 1
  for c = k - 1; c >= 1; c = c - 1 {
    let m = split[c * n + cur]
    starts[c] = m
    cur = m - 1
  }
  starts[0] = 0

  // Construct break bounds `[min, upper_0, upper_1, ..., max]`
  // Each internal boundary is the upper bound of the lower class (`sorted[starts[c] - 1]`),
  // matching standard Jenks / GeoDa / simple-statistics convention so `v <= bounds[c+1]`
  // preserves exact class membership.
  let bounds : Array[Double] = Array::make(k + 1, 0.0)
  bounds[0] = min_v
  for c = 1; c < k; c = c + 1 {
    let idx = starts[c] - 1
    bounds[c] = sorted[if idx < 0 { 0 } else { idx }]
  }
  bounds[k] = max_v

  let sdcm = dp[(k - 1) * n + (n - 1)]
  let raw_gvf = 1.0 - sdcm / sdam
  let gvf = if raw_gvf < 0.0 {
    0.0
  } else if raw_gvf > 1.0 {
    1.0
  } else {
    raw_gvf
  }
  (bounds, gvf)
}

///|
/// Compute Goodness of Variance Fit (GVF) for any arbitrary set of break bounds on a sorted array.
fn compute_gvf_for_bounds(
  sorted : Array[Double],
  bounds : Array[Double],
) -> (Double, Array[Int32]) {
  let n = sorted.length()
  let k = (bounds.length() - 1).max(1)
  let counts : Array[Int32] = Array::make(k, 0)
  if n == 0 {
    return (1.0, counts)
  }
  let min_v = sorted[0]
  let mut sum_all = 0.0
  let mut sq_all = 0.0
  let c_sum : Array[Double] = Array::make(k, 0.0)
  let c_sq : Array[Double] = Array::make(k, 0.0)
  for i = 0; i < n; i = i + 1 {
    let v = sorted[i]
    let d = v - min_v
    sum_all = sum_all + d
    sq_all = sq_all + d * d
    let idx = find_class_index(bounds, v)
    counts[idx] = counts[idx] + 1
    c_sum[idx] = c_sum[idx] + d
    c_sq[idx] = c_sq[idx] + d * d
  }
  let sdam = (sq_all - sum_all * sum_all / n.to_double()).max(0.0)
  if sdam <= 1.0e-15 {
    return (1.0, counts)
  }
  let mut sdcm = 0.0
  for c = 0; c < k; c = c + 1 {
    if counts[c] > 1 {
      let cnt = counts[c].to_double()
      sdcm = sdcm + (c_sq[c] - c_sum[c] * c_sum[c] / cnt).max(0.0)
    }
  }
  let gvf = (1.0 - sdcm / sdam).max(0.0).min(1.0)
  (gvf, counts)
}

///|
fn find_class_index(bounds : Array[Double], value : Double) -> Int32 {
  let k = bounds.length() - 1
  if k <= 1 {
    return 0
  }
  for c = 0; c < k - 1; c = c + 1 {
    if value <= bounds[c + 1] {
      return c
    }
  }
  k - 1
}

///|
/// Return the 0-based thematic class index for `value`, or `None` if `NaN/Inf`.
pub fn ClassBreaks::class_index(self : ClassBreaks, value : Double) -> Int32? {
  if value.is_nan() || value.is_inf() || self.num_classes <= 0 {
    return None
  }
  Some(find_class_index(self.bounds, value))
}

///|
/// Return the hex color string assigned to `value`, or `None` if `NaN/Inf`.
pub fn ClassBreaks::color_for(self : ClassBreaks, value : Double) -> String? {
  match self.class_index(value) {
    Some(idx) =>
      if idx >= 0 && idx < self.colors.length() {
        Some(self.colors[idx])
      } else {
        None
      }
    None => None
  }
}

///|
/// Classify a numeric dataset into thematic choropleth breaks using Fisher-Jenks DP,
/// Quantile, Equal-Interval, or Custom thresholds.
pub fn classify_values(
  values : Array[Double],
  num_classes~ : Int32 = 5,
  scheme~ : ClassMethod = ClassMethod::Jenks,
  ramp~ : ColorRamp = ColorRamp::YlGnBu,
) -> ClassBreaks {
  let valid : Array[Double] = []
  for i = 0; i < values.length(); i = i + 1 {
    let v = values[i]
    if !v.is_nan() && !v.is_inf() {
      valid.push(v)
    }
  }
  let req_k = if num_classes < 2 {
    2
  } else if num_classes > 9 {
    9
  } else {
    num_classes
  }
  if valid.length() == 0 {
    let bounds : Array[Double] = Array::make(req_k + 1, 0.0)
    return {
      scheme,
      num_classes: req_k,
      min_val: 0.0,
      max_val: 0.0,
      bounds,
      gvf: 1.0,
      colors: palette_colors(ramp, req_k),
      counts: Array::make(req_k, 0),
    }
  }
  sort_doubles(valid)
  let n = valid.length()
  let min_val = valid[0]
  let max_val = valid[n - 1]

  // Count unique values so we never emit degenerate classes beyond distinct values
  let mut unique_cnt = 1
  for i = 1; i < n; i = i + 1 {
    if (valid[i] - valid[i - 1]).abs() > 1.0e-12 {
      unique_cnt = unique_cnt + 1
    }
  }
  let eff_k = match scheme {
    ClassMethod::Custom(cb) => (cb.length() - 1).max(1)
    _ => if unique_cnt < req_k { unique_cnt } else { req_k }
  }

  let bounds : Array[Double] = match scheme {
    ClassMethod::Jenks => {
      let (b, _) = fisher_jenks_dp(valid, eff_k)
      b
    }
    ClassMethod::Quantile => {
      let b : Array[Double] = Array::make(eff_k + 1, 0.0)
      b[0] = min_val
      for c = 1; c < eff_k; c = c + 1 {
        let pos = c.to_double() * (n - 1).to_double() / eff_k.to_double()
        let lo = pos.floor().to_int()
        let hi = (lo + 1).min(n - 1)
        let frac = pos - lo.to_double()
        b[c] = valid[lo] + frac * (valid[hi] - valid[lo])
      }
      b[eff_k] = max_val
      b
    }
    ClassMethod::EqualInterval => {
      let b : Array[Double] = Array::make(eff_k + 1, 0.0)
      let span = max_val - min_val
      for c = 0; c <= eff_k; c = c + 1 {
        b[c] = min_val + span * c.to_double() / eff_k.to_double()
      }
      b
    }
    ClassMethod::Custom(cb) =>
      if cb.length() >= 2 {
        let cp = cb.copy()
        sort_doubles(cp)
        cp
      } else {
        [min_val, max_val]
      }
  }
  let final_k = (bounds.length() - 1).max(1)
  let (gvf, counts) = compute_gvf_for_bounds(valid, bounds)
  {
    scheme,
    num_classes: final_k,
    min_val,
    max_val,
    bounds,
    gvf,
    colors: palette_colors(ramp, final_k),
    counts,
  }
}

///|
/// Apply a `ChoroplethSpec` to an array of `CartoFeature`s, returning themed features
/// with `fill_override` populated plus the computed `ClassBreaks` summary.
pub fn apply_choropleth(
  features : Array[@types.CartoFeature],
  spec : ChoroplethSpec,
) -> (Array[@types.CartoFeature], ClassBreaks) {
  let matched_vals : Array[Double] = []
  for i = 0; i < features.length(); i = i + 1 {
    match spec.values.get(features[i].id) {
      Some(v) => if !v.is_nan() && !v.is_inf() { matched_vals.push(v) }
      None => ()
    }
  }
  let breaks = classify_values(
    matched_vals,
    num_classes=spec.num_classes,
    scheme=spec.scheme,
    ramp=spec.ramp,
  )
  let out : Array[@types.CartoFeature] = []
  for i = 0; i < features.length(); i = i + 1 {
    let f = features[i]
    let fill_ov : String? = match spec.values.get(f.id) {
      Some(v) => breaks.color_for(v)
      None =>
        if spec.no_data_color.length() > 0 {
          Some(spec.no_data_color)
        } else {
          f.fill_override
        }
    }
    out.push({ id: f.id, name: f.name, rings: f.rings, fill_override: fill_ov, })
  }
  (out, breaks)
}
