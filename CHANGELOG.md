# Changelog

All notable changes to `puguo2005-ux/moonproj` are documented in this file.

## [0.2.0] - 2026-12-24 — Zero-Overlap Pure MoonBit Cartography Pivot & Ecosystem Synergy

### Breaking / Architectural Refocus (Zero Ecosystem Duplication)
- **Removed overlapping engineering-CRS / geodesy / format modules** (`parser`, `registry`, `wkt`, `datum`, `pipeline`, `geodesic`, `topocentric`, `grid`, `china`, `geojson`, `formats`) and replaced them with **real `moon.mod` dependencies** on:
  - `wuhaiting321/mooncrs@0.1.0` (EPSG/WKT/PROJ parsing, datum transforms & `TransformationReport`)
  - `ChrisTu117/moongeodesy@0.2.5` (Karney ellipsoidal geodesics, rhumb lines, polygon areas & China `cn` offsets)
- Focused `moonproj` 100% on the previously missing **MoonBit Cartographic Projection, Spherical Topology Clipping, Distortion Auditing & Headless SVG Rendering** layer.

### Added
- **8 New Global Ocean, Thematic, Compromise & Interrupted Projections (`projections/thematic.mbt`, `projections/spilhaus.mbt`)**:
  - `spilhaus` (**Spilhaus World Ocean Projection** via complex Carlson elliptic integral $R_F(1+iz^2, 1-iz^2, 1)$ + Spilhaus 1942 Southern Ocean pole — strictly conformal $\omega < 0.002^\circ$ on sphere, connecting all 5 oceans!), `natearth2` (Natural Earth II, sub-nanometer match `9.3e-10 m` vs `d3-geo-projection@4.0.1`), `wintri` (Winkel Tripel), `natearth` (Natural Earth), `goode` (6-lobe Interrupted Goode Homolosine), `kav7` (Kavrayskiy VII), `hammer` (Hammer Equal-Area), and `aitoff` (Aitoff) — bringing the catalog to **29 projections**.
- **3-Axis Spherical Euler Rotation (`rotation/`)**: `Rotation3D` supporting arbitrary yaw ($\lambda$), pitch ($\varphi$), and roll ($\gamma$) rotation on both `(lon, lat)` and unit-sphere `Vec3`, powering oblique/transverse aspects across thematic projections via `CartoProjection`.
- **Spherical, Holed-Polygon, Antimeridian & 6-Lobe Topology Clipping (`clip/`)**: 3D half-space small-circle horizon clipping with limb-arc stitching, **exact spherical excess area (`spherical_ring_area_sr`) + automatic CCW/CW winding normalization + holed polygon clipping (`SphericalPolygon` in `clip/spherical_holes.mbt`)**, antimeridian $\pm 180^\circ$ splitting with Antarctica polar-cap closure, Goode 6-lobe interruption cutting, and 2D viewport clipping.
- **Adaptive Great-Circle Curve Resampling & Graticules (`resample/`)**: recursive spherical midpoint subdivision (`resample_polyline`, `resample_polygon`) plus parametric graticule, ocean outline, and 6-lobe outline generators.
- **Airy-Kavrayskiy Regional Distortion Auditor & Auto-Cartographer Polygon-Masked Oblique Optimizer (`distortion/`)**: $\cos\varphi$ area-weighted numerical integration (`audit_region`, `rank_projections_for_region`) scoring 21 candidate projections with Snyder 1/6–5/6 optimal standard parallels, plus **`optimize_projection_for_polygon`** (`distortion/optimizer.mbt`) combining polygon-masked integration, weighted PCA principal bearing, and coordinate pattern search to automatically optimize oblique `(lon_0, lat_0, gamma)` (slashing Mercator AK-RMS on slanted Japan by **-99.0%** from `0.2398` to `0.0024`).
- **Pure-MoonBit Choropleth Thematic Classification Engine (`render/choropleth.mbt`)**: exact Fisher-Jenks Natural Breaks dynamic programming ($O(k \cdot n^2)$ with shifted prefix sums and Goodness of Variance Fit `GVF`), Quantile, Equal-Interval, and Custom break classification paired with ColorBrewer (Apache-2.0) & Viridis (CC0) cartographic ramps (`YlGnBu`, `OrRd`, `PuBuGn`, `Blues`, `RdYlBu`, `Viridis`).
- **Publication-Grade Headless Pure-MoonBit SVG Vector Map Compiler (`render/svg.mbt`)**: zero-DOM compilation of standalone `.svg` maps with `DarkOcean`, `ClassicAtlas`, and `Blueprint` themes, ocean/lobe outlines, graticules, Tissot ellipses, **dynamic ground-true scale bar** (computed via local Tissot scale), **true-north compass rose rotated by exact meridian convergence angle `γ`**, **graticule coordinate neatline ticks**, and **stepped choropleth legend with GVF readout**, plus cubic-eased flat coordinate morphing.
- **Real Ecosystem Interop Bridge (`interop/`)**: seamless composition of `wuhaiting321/mooncrs` accuracy-audited CRS ingestion and `ChrisTu117/moongeodesy` Karney routes/areas/China offsets into `moonproj`'s cartographic pipeline.
- **Upgraded 5-Tab Full-Viewport WebGIS Cartography Studio (`web/`)**:
  - Added 6 new projections, 3-axis `gamma` roll slider, one-click `🍊 六瓣 Goode` & `🌀 斜轴 25°` presets, **CSV drag/drop & built-in thematic choropleth studio (powered by pure-MoonBit Fisher-Jenks DP)**, **`📐 纯MoonBit SVG` publication-grade export (scale bar + `γ` compass + neatline + stepped legend)**, and **one-click reproducible MoonBit code copy & URL hash sharing** in Tab 1;
  - Replaced duplicated format panel with the new **📊 Airy-Kavrayskiy 畸变审计选型** tab (live 21-projection leaderboard + Pareto scatter chart + one-click apply);
  - Upgraded Tab 3 to **✈️ 29 投影测地航线 & 生态协同** showcasing real `mooncrs` `TransformationReport` & `moongeodesy/cn`;
  - Updated Tab 4 **Wasm-GC vs JS ESM** dual-backend race with 5 cartographic & ecosystem benchmark kernels and bit-exact IEEE-754 verification.

### Verification & External Baseline Differential Testing
- **External Golden Differential Suite (`d3-geo@3.1.2`, `d3-geo-projection@4.0.1`, USGS Snyder Bulletin 1395)**:
  - Verified `wintri`, `natearth`, `goode` (all 6 lobes), `kav7`, `hammer`, `aitoff`, `moll`, `ortho`, spherical `sinu`/`eqearth`, and 3-axis `Rotation3D` (incl. oblique `wintri` with `gamma = 20°`) against upstream `d3-geo@3.1.2` & `d3-geo-projection@4.0.1` to **sub-nanometer / nanometer precision (`< 9.2e-9 m` on `R = 6,378,137 m`)** (`projections/golden_d3_snyder_test.mbt`, `rotation/golden_d3_test.mbt`).
  - Verified USGS Snyder Professional Paper 1395 & `d3-geo@3.1.2` spherical azimuthal/pseudocylindrical numerical examples (Orthographic p. 311, Lambert Azimuthal Equal-Area p. 332, Sinusoidal p. 365, plus `aeqd` and `gnom`) to `1e-12` (`< 1e-7` for 10-digit analytical `sinu`).
  - Added real-world Natural Earth 1:50m difficult country topology & headless SVG regressions covering **Fiji (±180° antimeridian)**, **Greenland (Goode `-40°` northern cut)**, and **Antarctica (South Polar cap)** (`render/golden_topology_svg_test.mbt`).
- **Real Bug Caught & Fixed via Golden Regression**:
  - The Greenland Goode `-40°` regression test uncovered a seam-boundary jump bug where vertices clipped to exact `lon = -40.0°` on the NW lobe evaluated `lon < -40.0 == false` and fell into the NE lobe (`cm = +30°`). Fixed with a `1e-5°` internal seam inset in `render/morph.mbt`, `resample/resample.mbt`, and `web/world_data.js`.
  - Verified Fisher-Jenks Natural Breaks DP (`render/choropleth_test.mbt`) against exact brute-force optimal breaks & GVF (`< 1e-12`), large-offset (`1e12`) numerical stability, NaN/Inf filtering, and publication SVG layout elements (`scale-bar`, `γ`-rotated `compass`, `neatline`, `choropleth-legend`).
  - Verified `natearth2` (`9.3e-10 m` vs `d3-geo-projection@4.0.1`), `spilhaus` (both hemispheres roundtrip `< 1e-6°` & spherical conformality `< 0.002°`), holed spherical excess area (`π/2 sr < 1e-12`) & South Africa/Lesotho clipping, and Auto-Cartographer oblique optimization (`-99.0%` AK-RMS on Japan).
  - Added reproducible cross-engine benchmark suite (`scripts/bench_vs_d3.mjs` & `docs/BENCHMARKS.md`): `moonproj` JS ESM achieves `1.04×–1.11×` throughput vs `d3-geo@3.1.2` / `d3-geo-projection@4.0.1` across all 5 100k-point thematic/oblique workloads (`6.97–34.20M pts/s`), and zero-import Wasm-GC achieves `1.58×` speedup over JS ESM on cross-library `mooncrs` + `moongeodesy` workloads with bit-exact parity.
- **Engine Hardening & Performance Optimization Pass**:
  - Hoisted `CartoProjection` construction out of distortion hot loops via `compute_factors_with` & `sample_tissot_ellipse_with` (applied across `audit_region`, `audit_sample_points`, `batch_distortion_flat`, `tissot_grid_json`, `render_svg_map`, and `benchmark_case(3)`).
  - Added exact monotonic branch-and-bound pruning to Fisher-Jenks DP (`render/choropleth.mbt`) and quadratic convergence early-exit to Spilhaus complex Carlson $R_F$ (`projections/spilhaus.mbt`).
  - Hardened `Projection::from_params` / `forward` / `inverse` against `NaN`/`Inf` and non-positive `to_meter`/`k_0`, added outer-globe `x` `OutOfDomain` bounds & polar Newton guards in `sinu`/`moll`/`eck4`/`eqearth`, and added `<clipPath id="neatline-clip">`, `<title>`/`<desc>` accessibility tags, and `-0` sanitization in `render/svg.mbt`.
- `moon check --target all` (`native`, `js`, `wasm-gc`): **0 warnings, 0 errors**.
- `moon test --target js` & `moon test --target wasm-gc`: **62/62 tests passing** on both targets.
- Browser QA on all 5 tabs: **0 console errors, 0 failed network requests**, verified 6-lobe Goode, 3-axis oblique Winkel Tripel, 227 KB pure-MoonBit SVG export, 15.8 ms zero-JSON 225-country heatmap, collision-free city labels, full-width Airy-Kavrayskiy leaderboard, `mooncrs`/`moongeodesy` interop, and Wasm-GC vs JS ESM bit-exact benchmark.

## [0.1.0] - 2026-12-22 — Initial Prototype
- Initial prototype repository with 21 projections, Tissot indicatrix, 3D Space Globe Playground, and multi-target CI / GitHub Pages deployment.
