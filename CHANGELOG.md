# Changelog

All notable changes to `moonproj` are documented in this file.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased] — v0.1.0-rc

### Added
- **Pure MoonBit Multi-Format Vector Engine (`formats/`)**:
  - Zero-dependency **GPX 1.0/1.1** XML parser & serializer (`<wpt>`, `<trk>/<trkseg>/<trkpt>`, `<rte>`, 3D `<ele>`).
  - Zero-dependency **OGC KML 2.2** parser & serializer (`<Placemark>`, `<Point>`, `<LineString>`, `<Polygon>` with holes, `<MultiGeometry>`).
  - Zero-dependency **ESRI Shapefile binary `.shp` reader & writer** (Big-Endian `9994` header validation, Little-Endian IEEE-754 vertices, multi-part `parts[]`, Point/PolyLine/Polygon/MultiPoint including Z/M variants) with automatic **`.prj` (WKT1)** CRS detection via `@moonproj.CRS::from_str`.
  - Unified `VectorDataset` API supporting cross-CRS reprojection, batch China `GCJ-02/BD-09` de-obfuscation, RFC 7946 GeoJSON export, and WGS84 ellipsoidal length/area/elevation-gain stats.
- **Wasm-GC vs JS ESM Dual-Backend Live Browser Benchmark**:
  - Added numeric `benchmark_case(case_id, count)` export in `web_api` compiled to zero-import `moonproj.wasm` (`277 KB`, `-73%` vs JS ESM) and `moonproj.js`.
  - Upgraded Tab 4 Benchmark Lab with live 8-projection dual bars, persistent DOM smooth width transitions, previous-run reference markers, run-over-run delta badges, and `8/8 Bit-Exact` IEEE-754 checksum verification (`1.59×` overall Wasm-GC speedup in Chrome).
- **Global 225-Country Distortion Heatmap & 60 FPS Projection Morphing**:
  - Added zero-JSON `compute_distortion_flat` batch Tissot evaluator in `web_api`.
  - Added Area (`|log2(s)|`) and Angular (`omega`) 225-country heatmap coloring with glass colorbar legend and dual Split-Compare support.
  - Implemented 60 FPS vertex-to-vertex projection morphing across all 16 2D/conic/transverse projections and all 5 azimuthal projections in both 21-Projection Lab and Route Planner (including geodesic/rhumb arcs), plus zero-flicker cross-fade across families.
- **Natural Earth 1:50m Map & Dedicated 3D Space Globe Showcase**:
  - Upgraded world vector dataset from 1:110m (177 countries) to **Natural Earth 1:50m (225 countries/territories, 915 polygons, 26,284 vertices)**.
  - Added dedicated full-bleed 3D Space Globe Hero tab with Fresnel atmosphere, inertial rotation, cubic-eased `flyTo` presets, and real-time country ellipsoidal area readout.
  - Added Split Compare (`⚖️ 双图`), interactive Geodesic Distance & Area Ruler (`📏 测距`), collapsible sidebar, full-viewport responsive layout across all 5 tabs, 27-projection Route Planner, and zero-JSON Batch CSV Converter.
- **Full-Suite 8-Module CLI Demo (`cmd/demo`)**:
  - Upgraded `cmd/demo/main.mbt` to demonstrate CRS/WKT2 interop, DMS/448-EPSG recommendation, Tissot distortion, PROJ Pipeline, geodesic/rhumb lines, 3D topocentric satellite visibility, 5 spatial grids + GCJ-02/BD-09, and GPX/Shapefile binary round-trips.

### Performance & Reliability
- **Zero-JSON Flat Batch API (`project_flat_coords`, `transform_flat_coords`)**: Direct `FixedArray[Double]` interop delivering up to `12.7×` speedup over JSON polyline marshaling.
- **O(1) Angle Wrapping & Inverse Domain Guards**: Eliminated floating-point `while` wrap loops across `projections`, `geodesic`, `grid`, and `topocentric` (fixing Cassini-Soldner freeze near extreme canvas corners) and added `projections/stress_test.mbt`.
- **Zero-Twitch Analytical Viewport Bounds**: Added `lon_0`-invariant `getAnalyticalBounds` eliminating zoom-pumping/twitching during drag across all 21 projections.
- **60 FPS Canvas Pipeline Optimization**: Eliminated per-frame GPU texture reallocation (`canvas.width` thrashing), removed expensive CPU `shadowBlur` passes, added full projected-geometry & Tissot caching, throttled hover/probe queries (`2.5–3.4 ms` cached frames, `5.8 ms` 3D globe), and fixed 1-frame cross-fade flicker.

## [0.0.1] — Initial Core Engine Milestones

### Added
- Core types (`types/`), 3/7-parameter Helmert datum transforms (`datum/`), PROJ string + DMS parser (`parser/`).
- 21 map projections across Azimuthal, Pseudocylindrical, Conic, and Cylindrical families (`projections/`), including Karney (2011) 6th-order Transverse Mercator.
- 448 built-in EPSG definitions with catalog search & location recommender (`registry/`).
- Recursive-descent WKT1 (`.prj`), ISO 19162 WKT2, and OGC PROJJSON bidirectional converters (`wkt/`).
- PROJ 6+ reversible `+proj=pipeline` executor (`pipeline/`), Tissot indicatrix analyzer (`distortion/`), Vincenty geodesic & rhumb line engine (`geodesic/`), 3D topocentric `ENU/NED/AER` (`topocentric/`), 5 spatial grids (`grid/`), China `GCJ-02/BD-09` transforms (`china/`), RFC 7946 GeoJSON reprojector (`geojson/`), and 207+ golden accuracy regression tests (`golden/`).
- GitHub Actions multi-target CI (`native`, `js`, `wasm-gc`) and automated GitHub Pages WebGIS Studio deployment.
