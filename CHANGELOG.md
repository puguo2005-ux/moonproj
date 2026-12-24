# Changelog

All notable changes to `puguo2005-ux/moonproj` are documented in this file.

## [0.2.0] - 2026-12-24 — Zero-Overlap Pure MoonBit Cartography Pivot & Ecosystem Synergy

### Breaking / Architectural Refocus (Zero Ecosystem Duplication)
- **Removed overlapping engineering-CRS / geodesy / format modules** (`parser`, `registry`, `wkt`, `datum`, `pipeline`, `geodesic`, `topocentric`, `grid`, `china`, `geojson`, `formats`) and replaced them with **real `moon.mod` dependencies** on:
  - `wuhaiting321/mooncrs@0.1.0` (EPSG/WKT/PROJ parsing, datum transforms & `TransformationReport`)
  - `ChrisTu117/moongeodesy@0.2.5` (Karney ellipsoidal geodesics, rhumb lines, polygon areas & China `cn` offsets)
- Focused `moonproj` 100% on the previously missing **MoonBit Cartographic Projection, Spherical Topology Clipping, Distortion Auditing & Headless SVG Rendering** layer.

### Added
- **6 New Global Thematic, Compromise & Interrupted Projections (`projections/thematic.mbt`)**:
  - `wintri` (Winkel Tripel), `natearth` (Natural Earth), `goode` (6-lobe Interrupted Goode Homolosine), `kav7` (Kavrayskiy VII), `hammer` (Hammer Equal-Area), and `aitoff` (Aitoff) — bringing the catalog to **27 projections**.
- **3-Axis Spherical Euler Rotation (`rotation/`)**: `Rotation3D` supporting arbitrary yaw ($\lambda$), pitch ($\varphi$), and roll ($\gamma$) rotation on both `(lon, lat)` and unit-sphere `Vec3`, powering oblique/transverse aspects across thematic projections via `CartoProjection`.
- **Spherical, Antimeridian & 6-Lobe Topology Clipping (`clip/`)**: 3D half-space small-circle horizon clipping with limb-arc stitching, antimeridian $\pm 180^\circ$ splitting with Antarctica polar-cap closure, Goode 6-lobe interruption cutting, and 2D viewport clipping.
- **Adaptive Great-Circle Curve Resampling & Graticules (`resample/`)**: recursive spherical midpoint subdivision (`resample_polyline`, `resample_polygon`) plus parametric graticule, ocean outline, and 6-lobe outline generators.
- **Airy-Kavrayskiy Regional Distortion Auditor & Auto-Selector (`distortion/`)**: $\cos\varphi$ area-weighted numerical integration (`audit_region`, `rank_projections_for_region`) scoring 21 candidate projections across balanced, equal-area, and conformal priorities with Snyder 1/6–5/6 optimal standard parallels.
- **Headless Pure-MoonBit SVG Vector Map Compiler (`render/`)**: zero-DOM compilation of standalone `.svg` maps with `DarkOcean`, `ClassicAtlas`, and `Blueprint` themes, ocean/lobe outlines, graticules, highlights, and Tissot ellipses, plus cubic-eased flat coordinate morphing.
- **Real Ecosystem Interop Bridge (`interop/`)**: seamless composition of `wuhaiting321/mooncrs` accuracy-audited CRS ingestion and `ChrisTu117/moongeodesy` Karney routes/areas/China offsets into `moonproj`'s cartographic pipeline.
- **Upgraded 5-Tab Full-Viewport WebGIS Cartography Studio (`web/`)**:
  - Added 6 new projections, 3-axis `gamma` roll slider, one-click `🍊 六瓣 Goode` & `🌀 斜轴 25°` presets, and **`📐 纯MoonBit SVG` headless download** in Tab 1;
  - Replaced duplicated format panel with the new **📊 Airy-Kavrayskiy 畸变审计选型** tab (live 21-projection leaderboard + Pareto scatter chart + one-click apply);
  - Upgraded Tab 3 to **✈️ 27 投影测地航线 & 生态协同** showcasing real `mooncrs` `TransformationReport` & `moongeodesy/cn`;
  - Updated Tab 4 **Wasm-GC vs JS ESM** dual-backend race with 5 cartographic & ecosystem benchmark kernels and bit-exact IEEE-754 verification.

### Verification
- `moon check --target all` (`native`, `js`, `wasm-gc`): **0 warnings, 0 errors**.
- `moon test --target js` & `moon test --target wasm-gc`: **35/35 tests passing** on both targets (including NaN/Inf guards, 3-axis orthogonality, Goode ocean-cut rejection, XML escaping, and zero-JSON `batch_distortion_flat`).
- Browser QA on all 5 tabs: **0 console errors, 0 failed network requests**, verified 6-lobe Goode, 3-axis oblique Winkel Tripel, 227 KB pure-MoonBit SVG export, 15.8 ms zero-JSON 225-country heatmap, collision-free city labels, full-width Airy-Kavrayskiy leaderboard, `mooncrs`/`moongeodesy` interop, and Wasm-GC vs JS ESM bit-exact benchmark.

## [0.1.0] - 2026-12-22 — Initial Prototype
- Initial prototype repository with 21 projections, Tissot indicatrix, 3D Space Globe Playground, and multi-target CI / GitHub Pages deployment.
