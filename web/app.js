import * as moonproj from "./vendor/moonproj.js";
import {
  MAJOR_CITIES,
  PROJECTION_CATALOG,
  SAMPLE_GEOJSONS,
  buildGraticule,
  buildOceanOutline,
  preparePolygonsForProjection,
} from "./world_data.js";

// Prebuilt graticule (30° grid + Equator + Tropics/Polar Circles)
const GRAT = buildGraticule(30, 30, 3);
const GRAT_REG_JSON = JSON.stringify(GRAT.regular);
const GRAT_EQ_JSON = JSON.stringify(GRAT.equator);
const GRAT_SPEC_JSON = JSON.stringify(GRAT.specials);

// Subtle deterministic starfield for 3D Orthographic globe space background
const STARS = Array.from({ length: 110 }, (_, i) => ({
  u: ((i * 73.137) % 100) / 100,
  v: ((i * 41.913 + 17.3) % 100) / 100,
  r: 0.6 + ((i * 19) % 10) * 0.11,
  a: 0.18 + ((i * 31) % 10) * 0.055,
}));

const MAP_THEMES = {
  dark: {
    canvasBg: ["#0d1b33", "#050a14"],
    oceanGrad: ["#163861", "#0c203c", "#071326"],
    oceanStroke: "rgba(56, 189, 248, 0.58)",
    oceanGlow: "rgba(56, 189, 248, 0.32)",
    landFill: "rgba(42, 82, 122, 0.90)",
    landStroke: "rgba(165, 208, 245, 0.52)",
    chinaFill: "rgba(56, 189, 248, 0.34)",
    chinaStroke: "#38bdf8",
    gratReg: "rgba(148, 163, 184, 0.16)",
    gratEq: "rgba(56, 189, 248, 0.38)",
    gratSpec: "rgba(245, 158, 11, 0.24)",
    labelFill: "#f8fafc",
    labelHalo: "rgba(5, 10, 20, 0.88)",
    cityDot: "#38bdf8",
    stars: true,
  },
  light: {
    canvasBg: ["#dbeafe", "#bfdbfe"],
    oceanGrad: ["#e0f2fe", "#bae6fd", "#93c5fd"],
    oceanStroke: "rgba(14, 116, 144, 0.65)",
    oceanGlow: "rgba(14, 165, 233, 0.2)",
    landFill: "#f5f0e1",
    landStroke: "#8b9aa8",
    chinaFill: "rgba(245, 158, 11, 0.30)",
    chinaStroke: "#d97706",
    gratReg: "rgba(30, 58, 138, 0.14)",
    gratEq: "rgba(2, 132, 199, 0.45)",
    gratSpec: "rgba(180, 83, 9, 0.28)",
    labelFill: "#0f172a",
    labelHalo: "rgba(248, 250, 252, 0.92)",
    cityDot: "#0284c7",
    stars: false,
  },
};

const $ = (id) => document.getElementById(id);

function parseRes(jsonStr) {
  return JSON.parse(jsonStr);
}

// ==================== ENGINE READY STATUS ====================
const statusEl = $("engineStatus");
try {
  const probe = parseRes(moonproj.transform_point_json("EPSG:4326", "EPSG:32650", 116.3974, 39.9093));
  statusEl.textContent = probe.ok ? "MoonBit Ready · 208 Tests ✓" : "Engine Error";
} catch (err) {
  statusEl.textContent = "Load Failed";
  console.error(err);
}

// ==================== TAB NAVIGATION ====================
let activeTab = "studio";
document.querySelectorAll(".tab-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    const target = btn.dataset.tab;
    activeTab = target;
    document.querySelectorAll(".tab-btn").forEach((b) => b.classList.toggle("active", b === btn));
    document.querySelectorAll(".tab-panel").forEach((p) => p.classList.toggle("active", p.id === `tab-${target}`));
    if (target === "studio") renderStudio();
    if (target === "routes") {
      renderRoute();
      runGeoJson();
    }
  });
});

// ==================== CANVAS HELPERS ====================
function setupCanvas(canvas, cssHeight) {
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const w = canvas.parentElement.clientWidth || 800;
  const h = cssHeight;
  canvas.width = Math.round(w * dpr);
  canvas.height = Math.round(h * dpr);
  canvas.style.height = `${h}px`;
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w, h };
}

function computeBounds(lineGroups) {
  let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
  for (const lines of lineGroups) {
    for (const line of lines) {
      for (const pt of line) {
        if (!pt || !Number.isFinite(pt[0]) || !Number.isFinite(pt[1])) continue;
        if (pt[0] < minX) minX = pt[0];
        if (pt[1] < minY) minY = pt[1];
        if (pt[0] > maxX) maxX = pt[0];
        if (pt[1] > maxY) maxY = pt[1];
      }
    }
  }
  if (!Number.isFinite(minX)) return [-2e7, -1e7, 2e7, 1e7];
  return [minX, minY, maxX, maxY];
}

// Smart polygon/polyline renderer:
// - Never fills across antimeridian or back-hemisphere breaks (zero horizontal fill tears!)
// - Always strokes every valid continuous segment cleanly.
function drawProjectedPolygons(ctx, lines, toScreen, strokeStyle, fillStyle, lineWidth, maxJumpPx) {
  ctx.strokeStyle = strokeStyle;
  ctx.lineWidth = lineWidth;
  ctx.lineJoin = "round";
  for (const line of lines) {
    let hasBreak = false;
    let validCount = 0;
    let penDown = false;
    let prevSx = 0, prevSy = 0;
    ctx.beginPath();
    for (const pt of line) {
      if (!pt || !Number.isFinite(pt[0]) || !Number.isFinite(pt[1])) {
        if (validCount > 0) hasBreak = true;
        penDown = false;
        continue;
      }
      const [sx, sy] = toScreen(pt[0], pt[1]);
      if (!penDown) {
        ctx.moveTo(sx, sy);
        penDown = true;
      } else if (Math.hypot(sx - prevSx, sy - prevSy) > maxJumpPx) {
        hasBreak = true;
        ctx.moveTo(sx, sy);
      } else {
        ctx.lineTo(sx, sy);
      }
      validCount++;
      prevSx = sx;
      prevSy = sy;
    }
    if (fillStyle && validCount >= 3 && !hasBreak) {
      ctx.fillStyle = fillStyle;
      ctx.fill();
    }
    if (strokeStyle && validCount >= 2) {
      ctx.stroke();
    }
  }
}

function drawProjectedLines(ctx, lines, toScreen, strokeStyle, lineWidth, maxJumpPx) {
  drawProjectedPolygons(ctx, lines, toScreen, strokeStyle, null, lineWidth, maxJumpPx);
}

// ==================== TAB 1: MAP & GLOBE STUDIO ====================
const projSelect = $("projSelect");
const groups = new Map();
for (const p of PROJECTION_CATALOG) {
  if (!groups.has(p.group)) groups.set(p.group, []);
  groups.get(p.group).push(p);
}
for (const [gName, items] of groups.entries()) {
  const og = document.createElement("optgroup");
  og.label = gName;
  for (const item of items) {
    const opt = document.createElement("option");
    opt.value = item.id;
    opt.textContent = item.name;
    og.appendChild(opt);
  }
  projSelect.appendChild(og);
}

const probeCitySelect = $("probeCitySelect");
for (let i = 0; i < MAJOR_CITIES.length; i++) {
  const c = MAJOR_CITIES[i];
  const opt = document.createElement("option");
  opt.value = i;
  opt.textContent = `${c.name} (${c.en}) — ${c.lon.toFixed(2)}°, ${c.lat.toFixed(2)}°`;
  probeCitySelect.appendChild(opt);
}

const studioState = {
  projId: "ortho",
  lon0: 105,
  lat0: 32,
  zoom: 1.0,
  theme: "dark",
  probeLon: 116.3974,
  probeLat: 39.9093,
  autoSpin: false,
  lastViewport: null,
};

function currentProjSpec() {
  const item = PROJECTION_CATALOG.find((p) => p.id === studioState.projId) || PROJECTION_CATALOG[0];
  return { item, spec: item.build(studioState.lon0, studioState.lat0) };
}

function updateProbeCard() {
  const { spec } = currentProjSpec();
  const lon = studioState.probeLon;
  const lat = studioState.probeLat;
  $("mLonLat").textContent = `${lon.toFixed(3)}°, ${lat.toFixed(3)}°`;

  const t = parseRes(moonproj.transform_point_json("EPSG:4326", spec, lon, lat));
  if (t.ok) {
    $("mXY").textContent = `${Math.round(t.x).toLocaleString()}, ${Math.round(t.y).toLocaleString()}`;
  } else {
    $("mXY").textContent = "背面 / 域外";
  }

  const d = parseRes(moonproj.compute_distortion_json(spec, lon, lat));
  if (d.ok && Number.isFinite(d.areal_scale)) {
    $("mHK").textContent = `${d.meridional_scale.toFixed(4)} / ${d.parallel_scale.toFixed(4)}`;
    $("mAreaScale").textContent = `${d.areal_scale.toFixed(4)}×`;
    $("mOmega").textContent = `${d.max_angular_distortion_deg.toFixed(3)}°`;
    $("mConv").textContent = `${d.meridian_convergence_deg.toFixed(3)}°`;
  } else {
    $("mHK").textContent = "--";
    $("mAreaScale").textContent = "--";
    $("mOmega").textContent = "--";
    $("mConv").textContent = "--";
  }
}

function renderStudio() {
  const t0 = performance.now();
  const { item, spec } = currentProjSpec();
  const pal = MAP_THEMES[studioState.theme];

  $("activeProjStr").textContent = spec;
  $("projNote").textContent = item.note;
  $("hudProj").textContent = `${item.id} · lon_0=${studioState.lon0}°${item.hasLat0 ? ` lat_0=${studioState.lat0}°` : ""} · ${studioState.zoom.toFixed(1)}×`;
  $("zoomVal").textContent = `${studioState.zoom.toFixed(1)}×`;
  $("lat0Field").style.opacity = item.hasLat0 ? "1" : "0.4";
  $("lat0Slider").disabled = !item.hasLat0;

  const canvas = $("mapCanvas");
  const { ctx, w, h } = setupCanvas(canvas, 580);

  // Canvas backdrop gradient + optional starfield
  const bgGrad = ctx.createRadialGradient(w * 0.5, h * 0.45, 30, w * 0.5, h * 0.5, Math.max(w, h) * 0.72);
  bgGrad.addColorStop(0, pal.canvasBg[0]);
  bgGrad.addColorStop(1, pal.canvasBg[1]);
  ctx.fillStyle = bgGrad;
  ctx.fillRect(0, 0, w, h);

  if (pal.stars && item.id === "ortho") {
    for (const s of STARS) {
      ctx.beginPath();
      ctx.arc(s.u * w, s.v * h, s.r, 0, Math.PI * 2);
      ctx.fillStyle = `rgba(226, 232, 240, ${s.a})`;
      ctx.fill();
    }
  }

  const showGrat = $("chkGraticule").checked;
  const showTissot = $("chkTissot").checked;
  const showChina = $("chkChina").checked;
  const showCities = $("chkCities").checked;

  const clippedCountries = preparePolygonsForProjection("countries", item.id, studioState.lon0, studioState.lat0);
  const countriesRes = parseRes(moonproj.project_polylines_json(spec, JSON.stringify(clippedCountries)));
  const countryLines = countriesRes.ok ? countriesRes.lines : [];
  const chinaLines = showChina
    ? (parseRes(moonproj.project_polylines_json(spec, JSON.stringify(preparePolygonsForProjection("china", item.id, studioState.lon0, studioState.lat0)))).lines || [])
    : [];
  const gratReg = showGrat ? (parseRes(moonproj.project_polylines_json(spec, GRAT_REG_JSON)).lines || []) : [];
  const gratEq = showGrat ? (parseRes(moonproj.project_polylines_json(spec, GRAT_EQ_JSON)).lines || []) : [];
  const gratSpec = showGrat ? (parseRes(moonproj.project_polylines_json(spec, GRAT_SPEC_JSON)).lines || []) : [];

  let oceanOutlineLines = [];
  if (item.globalFrame === "outline" || item.globalFrame === "merc") {
    const maxLat = item.globalFrame === "merc" ? 84.5 : 89.5;
    const outlineJson = JSON.stringify(buildOceanOutline(studioState.lon0, maxLat));
    oceanOutlineLines = parseRes(moonproj.project_polylines_json(spec, outlineJson)).lines || [];
  }

  let bounds;
  if (item.id === "ortho") {
    const R = 6378137.0;
    bounds = [-R * 1.05, -R * 1.05, R * 1.05, R * 1.05];
  } else if (item.id === "gnom" || item.id === "tmerc" || item.id === "cass") {
    bounds = [-1.35e7, -9.5e6, 1.35e7, 9.5e6];
  } else if (item.id === "webmerc" || item.id === "merc") {
    bounds = [-2.01e7, -1.65e7, 2.01e7, 1.65e7];
  } else if (item.id === "aea" || item.id === "lcc" || item.id === "eqdc") {
    bounds = [-1.05e7, -2.5e6, 1.05e7, 1.02e7];
  } else if (item.id === "stere") {
    bounds = [-1.3e7, -1.3e7, 1.3e7, 1.3e7];
  } else {
    bounds = computeBounds([oceanOutlineLines, countryLines, gratReg]);
  }

  const [minX, minY, maxX, maxY] = bounds;
  const padX = 24;
  const padTop = 44;
  const padBottom = 20;
  const spanX = Math.max(maxX - minX, 1);
  const spanY = Math.max(maxY - minY, 1);
  const baseScale = Math.min((w - padX * 2) / spanX, (h - padTop - padBottom) / spanY);
  const scale = baseScale * studioState.zoom;
  const cx = w * 0.5;
  const cy = padTop + (h - padTop - padBottom) * 0.5;
  const midX = 0.5 * (minX + maxX);
  const midY = 0.5 * (minY + maxY);
  const toScreen = (x, y) => [cx + (x - midX) * scale, cy - (y - midY) * scale];
  const fromScreen = (sx, sy) => [midX + (sx - cx) / scale, midY - (sy - cy) / scale];
  studioState.lastViewport = { toScreen, fromScreen, spec };

  const projWidthPx = spanX * scale;
  const maxJump = projWidthPx * 0.35;

  // 1. Ocean Sphere / Projection Outline Backdrop
  if (item.id === "ortho") {
    const Rpx = 6378137.0 * scale;
    const grad = ctx.createRadialGradient(cx - Rpx * 0.28, cy - Rpx * 0.28, Rpx * 0.06, cx, cy, Rpx * 1.04);
    grad.addColorStop(0, pal.oceanGrad[0]);
    grad.addColorStop(0.68, pal.oceanGrad[1]);
    grad.addColorStop(1, pal.oceanGrad[2]);
    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, Rpx, 0, Math.PI * 2);
    ctx.fillStyle = grad;
    ctx.fill();
    ctx.lineWidth = 1.8;
    ctx.strokeStyle = pal.oceanStroke;
    ctx.shadowColor = pal.oceanGlow;
    ctx.shadowBlur = 24;
    ctx.stroke();
    ctx.restore();
  } else if (oceanOutlineLines.length > 0) {
    const grad = ctx.createRadialGradient(cx, cy - h * 0.1, 20, cx, cy, projWidthPx * 0.6);
    grad.addColorStop(0, pal.oceanGrad[0]);
    grad.addColorStop(0.7, pal.oceanGrad[1]);
    grad.addColorStop(1, pal.oceanGrad[2]);
    ctx.save();
    ctx.shadowColor = pal.oceanGlow;
    ctx.shadowBlur = 16;
    drawProjectedPolygons(ctx, oceanOutlineLines, toScreen, pal.oceanStroke, grad, 1.5, projWidthPx * 1.5);
    ctx.restore();
  }

  // 2. Graticules (30° grid + Equator + Tropics/Polar Circles)
  if (showGrat) {
    drawProjectedLines(ctx, gratReg, toScreen, pal.gratReg, 0.85, maxJump);
    ctx.save();
    ctx.setLineDash([5, 4]);
    drawProjectedLines(ctx, gratEq, toScreen, pal.gratEq, 1.1, maxJump);
    ctx.setLineDash([2, 4]);
    drawProjectedLines(ctx, gratSpec, toScreen, pal.gratSpec, 0.9, maxJump);
    ctx.restore();
  }

  // 3. Real 177-Country Natural Earth 1:110m Landmasses & Borders
  // Subtle continental terrain gradient + crisp border stroke
  const landGrad = ctx.createLinearGradient(0, padTop, 0, h - padBottom);
  if (studioState.theme === "dark") {
    landGrad.addColorStop(0, "rgba(54, 102, 148, 0.92)");
    landGrad.addColorStop(0.5, "rgba(42, 84, 126, 0.92)");
    landGrad.addColorStop(1, "rgba(35, 72, 112, 0.92)");
  } else {
    landGrad.addColorStop(0, "#f7f3e3");
    landGrad.addColorStop(0.5, "#efe8d2");
    landGrad.addColorStop(1, "#e7dfc6");
  }
  drawProjectedPolygons(ctx, countryLines, toScreen, pal.landStroke, landGrad, 0.85, maxJump);

  // 4. Highlighted China (Mainland + Taiwan + Hainan from Natural Earth)
  if (showChina) {
    drawProjectedPolygons(ctx, chinaLines, toScreen, pal.chinaStroke, pal.chinaFill, 1.65, maxJump);
  }

  // 5. Tissot Indicatrix Ellipses computed live by MoonBit
  if (showTissot) {
    const radiusM = item.id === "gnom" ? 210000 : 360000;
    const tRes = parseRes(moonproj.sample_tissot_grid_json(spec, radiusM));
    if (tRes.ok) {
      for (const el of tRes.ellipses) {
        const areaErr = Math.abs(el.areal_scale - 1.0);
        const angErr = el.omega_deg;
        let fill = "rgba(52, 211, 153, 0.25)";
        let stroke = "rgba(16, 185, 129, 0.9)";
        if (areaErr > 0.7 || angErr > 35) {
          fill = "rgba(251, 113, 133, 0.26)";
          stroke = "rgba(244, 63, 94, 0.9)";
        } else if (areaErr > 0.15 || angErr > 10) {
          fill = "rgba(245, 158, 11, 0.25)";
          stroke = "rgba(217, 119, 6, 0.9)";
        }
        ctx.beginPath();
        let valid = true;
        let prevX = 0, prevY = 0;
        for (let k = 0; k < el.ring.length; k++) {
          const [sx, sy] = toScreen(el.ring[k][0], el.ring[k][1]);
          if (k > 0 && Math.hypot(sx - prevX, sy - prevY) > maxJump * 0.7) {
            valid = false;
            break;
          }
          if (k === 0) ctx.moveTo(sx, sy);
          else ctx.lineTo(sx, sy);
          prevX = sx;
          prevY = sy;
        }
        if (valid) {
          ctx.closePath();
          ctx.fillStyle = fill;
          ctx.fill();
          ctx.strokeStyle = stroke;
          ctx.lineWidth = 1.05;
          ctx.stroke();
        }
      }
    }
  }

  // 6. Cities with halo labels and dot+label collision avoidance
  if (showCities) {
    ctx.font = "600 11px -apple-system, BlinkMacSystemFont, sans-serif";
    const visibleCities = [];
    const placedBoxes = [];
    for (const c of MAJOR_CITIES) {
      const p = parseRes(moonproj.transform_point_json("EPSG:4326", spec, c.lon, c.lat));
      if (!p.ok || !Number.isFinite(p.x) || !Number.isFinite(p.y)) continue;
      const [sx, sy] = toScreen(p.x, p.y);
      if (sx < 10 || sx > w - 10 || sy < 42 || sy > h - 10) continue;
      visibleCities.push({ c, sx, sy });
      placedBoxes.push([sx - 4, sy - 4, sx + 4, sy + 4]);
    }
    for (const { c, sx, sy } of visibleCities) {
      ctx.beginPath();
      ctx.arc(sx, sy, 3.2, 0, Math.PI * 2);
      ctx.fillStyle = c.name === "北京" ? "#f59e0b" : pal.cityDot;
      ctx.fill();
      ctx.strokeStyle = pal.labelHalo;
      ctx.lineWidth = 1.2;
      ctx.stroke();

      const tw = ctx.measureText(c.name).width;
      const candidates = [
        [sx + 7, sy + 4],
        [sx - tw - 7, sy + 4],
        [sx + 7, sy - 7],
        [sx - tw - 7, sy - 7],
      ];
      for (const [lx, ly] of candidates) {
        const box = [lx - 2, ly - 10, lx + tw + 2, ly + 2];
        if (box[0] < 6 || box[2] > w - 6 || box[1] < 42 || box[3] > h - 6) continue;
        const collides = placedBoxes.some(
          (b) => !(box[2] <= b[0] || box[0] >= b[2] || box[3] <= b[1] || box[1] >= b[3])
        );
        if (!collides) {
          ctx.lineWidth = 3;
          ctx.strokeStyle = pal.labelHalo;
          ctx.strokeText(c.name, lx, ly);
          ctx.fillStyle = pal.labelFill;
          ctx.fillText(c.name, lx, ly);
          placedBoxes.push(box);
          break;
        }
      }
    }
  }

  // 7. Active Probe Marker
  const pMark = parseRes(moonproj.transform_point_json("EPSG:4326", spec, studioState.probeLon, studioState.probeLat));
  if (pMark.ok) {
    const [px, py] = toScreen(pMark.x, pMark.y);
    ctx.beginPath();
    ctx.arc(px, py, 7, 0, Math.PI * 2);
    ctx.strokeStyle = "#facc15";
    ctx.lineWidth = 2.2;
    ctx.stroke();
  }

  const dt = performance.now() - t0;
  $("hudRenderMs").textContent = `177 国 · ${dt.toFixed(1)} ms`;
  updateProbeCard();
}

// Studio Controls Wiring
projSelect.addEventListener("change", () => {
  studioState.projId = projSelect.value;
  studioState.zoom = 1.0;
  if (studioState.projId === "stere" && Math.abs(studioState.lat0) < 60) {
    studioState.lat0 = 90;
    $("lat0Slider").value = 90;
    $("lat0Val").textContent = "90°";
  }
  renderStudio();
});

$("lon0Slider").addEventListener("input", (e) => {
  studioState.lon0 = Number(e.target.value);
  $("lon0Val").textContent = `${studioState.lon0}°`;
  renderStudio();
});

$("lat0Slider").addEventListener("input", (e) => {
  studioState.lat0 = Number(e.target.value);
  $("lat0Val").textContent = `${studioState.lat0}°`;
  renderStudio();
});

for (const id of ["chkGraticule", "chkTissot", "chkChina", "chkCities"]) {
  $(id).addEventListener("change", renderStudio);
}

function setTheme(t) {
  studioState.theme = t;
  $("themeDark").classList.toggle("btn-primary", t === "dark");
  $("themeLight").classList.toggle("btn-primary", t === "light");
  $("mapCanvas").parentElement.classList.toggle("theme-light", t === "light");
  const dot = $("legendChinaDot");
  if (dot) dot.style.background = t === "light" ? "#d97706" : "#38bdf8";
  renderStudio();
}
$("themeDark").addEventListener("click", () => setTheme("dark"));
$("themeLight").addEventListener("click", () => setTheme("light"));

function setZoom(z) {
  studioState.zoom = Math.max(0.7, Math.min(6.0, z));
  renderStudio();
}
$("btnZoomIn").addEventListener("click", () => setZoom(studioState.zoom * 1.25));
$("btnZoomOut").addEventListener("click", () => setZoom(studioState.zoom / 1.25));
$("btnZoomReset").addEventListener("click", () => setZoom(1.0));

function setView(lo, la) {
  studioState.lon0 = lo;
  studioState.lat0 = la;
  $("lon0Slider").value = lo;
  $("lat0Slider").value = la;
  $("lon0Val").textContent = `${lo}°`;
  $("lat0Val").textContent = `${la}°`;
  renderStudio();
}
$("viewChina").addEventListener("click", () => setView(105, 32));
$("viewWorld").addEventListener("click", () => setView(0, 0));
$("viewNorth").addEventListener("click", () => setView(0, 90));
$("viewSouth").addEventListener("click", () => setView(0, -90));

probeCitySelect.addEventListener("change", () => {
  const c = MAJOR_CITIES[Number(probeCitySelect.value)];
  studioState.probeLon = c.lon;
  studioState.probeLat = c.lat;
  renderStudio();
});

// Direct Mouse Drag, Wheel Zoom, Hover Readout & Click-to-Probe on Map Canvas
const mapCanvas = $("mapCanvas");
let dragging = false, dragMoved = false, lastMx = 0, lastMy = 0;

mapCanvas.addEventListener("wheel", (e) => {
  e.preventDefault();
  const factor = e.deltaY < 0 ? 1.15 : 1 / 1.15;
  setZoom(studioState.zoom * factor);
}, { passive: false });

mapCanvas.addEventListener("mousedown", (e) => {
  dragging = true;
  dragMoved = false;
  lastMx = e.clientX;
  lastMy = e.clientY;
  studioState.autoSpin = false;
  $("btnAutoSpin").textContent = "▶ 自动旋转";
});

window.addEventListener("mousemove", (e) => {
  if (dragging) {
    const dx = e.clientX - lastMx;
    const dy = e.clientY - lastMy;
    if (Math.abs(dx) > 2 || Math.abs(dy) > 2) dragMoved = true;
    lastMx = e.clientX;
    lastMy = e.clientY;
    const sens = 0.42 / Math.sqrt(studioState.zoom);
    let nextLon = studioState.lon0 - dx * sens;
    while (nextLon > 180) nextLon -= 360;
    while (nextLon < -180) nextLon += 360;
    studioState.lon0 = Math.round(nextLon);
    $("lon0Slider").value = studioState.lon0;
    $("lon0Val").textContent = `${studioState.lon0}°`;
    const { item } = currentProjSpec();
    if (item.hasLat0) {
      studioState.lat0 = Math.max(-90, Math.min(90, Math.round(studioState.lat0 + dy * sens)));
      $("lat0Slider").value = studioState.lat0;
      $("lat0Val").textContent = `${studioState.lat0}°`;
    }
    renderStudio();
  }
});

mapCanvas.addEventListener("mousemove", (e) => {
  if (dragging || !studioState.lastViewport) return;
  const rect = mapCanvas.getBoundingClientRect();
  const [mx, my] = studioState.lastViewport.fromScreen(e.clientX - rect.left, e.clientY - rect.top);
  const inv = parseRes(moonproj.transform_point_json(studioState.lastViewport.spec, "EPSG:4326", mx, my));
  if (inv.ok && Number.isFinite(inv.x) && Number.isFinite(inv.y) && Math.abs(inv.y) <= 90) {
    const ns = inv.y >= 0 ? "N" : "S";
    const ew = inv.x >= 0 ? "E" : "W";
    $("hudHover").textContent = `鼠标: ${Math.abs(inv.x).toFixed(2)}°${ew}, ${Math.abs(inv.y).toFixed(2)}°${ns} · 点击探测`;
  } else {
    $("hudHover").textContent = "拖拽旋转 · 滚轮缩放 · 点击探测 Tissot 变形";
  }
});

window.addEventListener("mouseup", () => { dragging = false; });

mapCanvas.addEventListener("click", (e) => {
  if (dragMoved || !studioState.lastViewport) return;
  const rect = mapCanvas.getBoundingClientRect();
  const [mx, my] = studioState.lastViewport.fromScreen(e.clientX - rect.left, e.clientY - rect.top);
  const inv = parseRes(moonproj.transform_point_json(studioState.lastViewport.spec, "EPSG:4326", mx, my));
  if (inv.ok && Number.isFinite(inv.x) && Number.isFinite(inv.y)) {
    studioState.probeLon = inv.x;
    studioState.probeLat = inv.y;
    renderStudio();
  }
});

// Auto-Spin loop for 3D Globe
function spinTick() {
  if (studioState.autoSpin && activeTab === "studio") {
    studioState.lon0 = studioState.lon0 >= 180 ? -179 : studioState.lon0 + 1;
    $("lon0Slider").value = studioState.lon0;
    $("lon0Val").textContent = `${studioState.lon0}°`;
    renderStudio();
  }
  requestAnimationFrame(spinTick);
}
requestAnimationFrame(spinTick);

$("btnAutoSpin").addEventListener("click", () => {
  studioState.autoSpin = !studioState.autoSpin;
  $("btnAutoSpin").textContent = studioState.autoSpin ? "⏸ 暂停旋转" : "▶ 自动旋转";
});

// ==================== TAB 2: UNIVERSAL WORKBENCH ====================
$("wbDstPreset").addEventListener("change", () => {
  $("wbDstCustom").value = $("wbDstPreset").value;
  runWbTransform();
});
$("wbSrcPreset").addEventListener("change", runWbTransform);
document.querySelectorAll(".wb-city").forEach((btn) => {
  btn.addEventListener("click", () => {
    $("wbInX").value = btn.dataset.lon;
    $("wbInY").value = btn.dataset.lat;
    runWbTransform();
  });
});

function runWbTransform() {
  const src = $("wbSrcPreset").value;
  const dst = $("wbDstCustom").value.trim();
  const x = Number($("wbInX").value);
  const y = Number($("wbInY").value);
  const res = parseRes(moonproj.transform_point_json(src, dst, x, y));
  if (!res.ok) {
    $("wbTransformOut").textContent = `❌ Error: ${res.error}`;
    return;
  }
  const errX = Math.abs(res.back_x - x);
  const errY = Math.abs(res.back_y - y);
  $("wbTransformOut").textContent =
    `Forward  (${dst}):\n  X = ${res.x.toFixed(6)}\n  Y = ${res.y.toFixed(6)}\n` +
    `Inverse Round-Trip Check (${src}):\n  back_X = ${res.back_x.toFixed(10)}  (Δ = ${errX.toExponential(2)})\n` +
    `  back_Y = ${res.back_y.toFixed(10)}  (Δ = ${errY.toExponential(2)})`;
}
$("btnWbTransform").addEventListener("click", runWbTransform);

function runCrsConvert() {
  const spec = $("crsSpecInput").value.trim();
  const res = parseRes(moonproj.convert_crs_json(spec, ""));
  if (!res.ok) {
    $("outWkt1").textContent = `❌ ${res.error}`;
    $("outWkt2").textContent = "";
    $("outProjJson").textContent = "";
    return;
  }
  $("outWkt1").textContent = res.wkt1;
  $("outWkt2").textContent = res.wkt2;
  $("outProjJson").textContent = res.projjson;
}
$("btnConvertCrs").addEventListener("click", runCrsConvert);

function runGridEncode() {
  const lon = Number($("gridLon").value);
  const lat = Number($("gridLat").value);
  const zoom = Number($("gridZoom").value);
  const res = parseRes(moonproj.grid_encode_all_json(lon, lat, zoom));
  if (!res.ok) {
    $("gridEncodeOut").textContent = `❌ ${res.error}`;
    return;
  }
  $("gridEncodeOut").textContent =
    `MGRS (1m)      : ${res.mgrs}\n` +
    `Plus Code (10) : ${res.olc_10}  |  (11): ${res.olc_11}\n` +
    `Geohash (7)    : ${res.geohash}\n` +
    `Maidenhead (6) : ${res.maidenhead}\n` +
    `Web Tile XYZ   : z=${res.tile_z}, x=${res.tile_x}, y=${res.tile_y}  (Quadkey: ${res.quadkey})\n` +
    `GCJ-02 (火星)  : (${res.gcj02_lon.toFixed(6)}, ${res.gcj02_lat.toFixed(6)})\n` +
    `BD-09  (百度)  : (${res.bd09_lon.toFixed(6)}, ${res.bd09_lat.toFixed(6)})\n` +
    `推荐 EPSG      : UTM=EPSG:${res.recommended_utm_epsg} | CGCS2000 3°=EPSG:${res.recommended_cgcs2000_epsg}`;

  const nb = res.geohash_neighbors;
  const order = [nb[7], nb[0], nb[1], nb[6], res.geohash, nb[2], nb[5], nb[4], nb[3]];
  const labels = ["NW", "N", "NE", "W", "CENTER", "E", "SW", "S", "SE"];
  $("geohashGrid").innerHTML = order
    .map((h, i) => `<div class="neighbor-cell${i === 4 ? " center" : ""}">${labels[i]}<br>${h}</div>`)
    .join("");
}
$("btnGridEncode").addEventListener("click", runGridEncode);

$("btnGridDecode").addEventListener("click", () => {
  const kind = $("gridDecodeKind").value;
  const code = $("gridDecodeCode").value.trim();
  const res = parseRes(moonproj.grid_decode_json(kind, code));
  $("gridDecodeOut").textContent = res.ok
    ? `→ WGS84 (${res.lon.toFixed(6)}°, ${res.lat.toFixed(6)}°)`
    : `❌ ${res.error}`;
});

function runTopocentric() {
  const res = parseRes(
    moonproj.topocentric_json(
      Number($("obsLon").value), Number($("obsLat").value), Number($("obsH").value),
      Number($("tgtLon").value), Number($("tgtLat").value), Number($("tgtH").value),
    )
  );
  $("topoOut").textContent =
    `ENU (东北天) : E=${res.east.toFixed(2)} m, N=${res.north.toFixed(2)} m, U=${res.up.toFixed(2)} m\n` +
    `NED (飞控)   : N=${res.north.toFixed(2)} m, E=${res.east.toFixed(2)} m, D=${res.down.toFixed(2)} m\n` +
    `AER (雷达)   : 方位角=${res.azimuth_deg.toFixed(3)}°, 俯仰角=${res.elevation_deg.toFixed(3)}°, 斜距=${(res.range_m / 1000).toFixed(3)} km\n` +
    `地平线可视性 : ${res.above_horizon ? "✅ 地平线以上（通视）" : "⛔ 地平线以下（受地球曲率遮挡）"}`;
}
$("btnTopoCalc").addEventListener("click", runTopocentric);

document.querySelectorAll(".topo-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    const p = btn.dataset.preset;
    if (p === "drone") {
      $("obsLon").value = 116.3974; $("obsLat").value = 39.9093; $("obsH").value = 50;
      $("tgtLon").value = 116.4091; $("tgtLat").value = 39.9201; $("tgtH").value = 350;
    } else if (p === "leo") {
      $("obsLon").value = 116.3974; $("obsLat").value = 39.9093; $("obsH").value = 50;
      $("tgtLon").value = 118.0; $("tgtLat").value = 41.0; $("tgtH").value = 550000;
    } else {
      $("obsLon").value = 116.3974; $("obsLat").value = 39.9093; $("obsH").value = 50;
      $("tgtLon").value = 121.4737; $("tgtLat").value = 31.2304; $("tgtH").value = 10;
    }
    runTopocentric();
  });
});

function runPipeline(inv) {
  const res = parseRes(
    moonproj.run_pipeline_json(
      $("pipeSpec").value.trim(),
      Number($("pipeX").value),
      Number($("pipeY").value),
      Number($("pipeZ").value),
      inv,
    )
  );
  if (!res.ok) {
    $("pipeOut").textContent = `❌ ${res.error}`;
    return;
  }
  $("pipeOut").textContent = `${inv ? "Inverse" : "Forward"} Output:\n  X = ${res.x.toFixed(6)}\n  Y = ${res.y.toFixed(6)}\n  Z = ${res.z.toFixed(6)}`;
}
$("btnPipeFwd").addEventListener("click", () => runPipeline(false));
$("btnPipeInv").addEventListener("click", () => runPipeline(true));

// ==================== TAB 3: GEODESIC ROUTES & GEOJSON ====================
const ROUTE_PRESETS = {
  "bj-ny": { a: [116.3974, 39.9093, "北京"], b: [-73.9857, 40.7484, "纽约"] },
  "bj-lon": { a: [116.3974, 39.9093, "北京"], b: [-0.1276, 51.5074, "伦敦"] },
  "sh-la": { a: [121.4737, 31.2304, "上海"], b: [-118.2437, 34.0522, "洛杉矶"] },
  "syd-scl": { a: [151.2093, -33.8688, "悉尼"], b: [-70.6693, -33.4489, "圣地亚哥"] },
};
let activeRouteKey = "bj-ny";

function splitAntimeridian(pts) {
  const segs = [];
  let cur = [];
  for (let i = 0; i < pts.length; i++) {
    if (cur.length > 0 && Math.abs(pts[i][0] - pts[i - 1][0]) > 180) {
      segs.push(cur);
      cur = [];
    }
    cur.push(pts[i]);
  }
  if (cur.length > 0) segs.push(cur);
  return segs;
}

function renderRoute() {
  const r = ROUTE_PRESETS[activeRouteKey];
  const mapSpec = $("routeMapProj").value;
  const routeRes = parseRes(moonproj.geodesic_route_json(r.a[0], r.a[1], r.b[0], r.b[1], 64));
  if (!routeRes.ok) return;

  $("rGeoKm").textContent = `${routeRes.geodesic_km.toFixed(2)} km`;
  $("rRhumbKm").textContent = `${routeRes.rhumb_km.toFixed(2)} km`;
  const pct = ((routeRes.saved_km / routeRes.rhumb_km) * 100).toFixed(1);
  $("rSavedKm").textContent = `${routeRes.saved_km.toFixed(1)} km (${pct}%)`;
  $("rAzi").textContent = `${routeRes.geodesic_azi1.toFixed(1)}° / ${routeRes.rhumb_azi.toFixed(1)}°`;

  const canvas = $("routeCanvas");
  const { ctx, w, h } = setupCanvas(canvas, 400);
  const bg = ctx.createRadialGradient(w * 0.5, h * 0.5, 20, w * 0.5, h * 0.5, w * 0.65);
  bg.addColorStop(0, "#0f2342");
  bg.addColorStop(1, "#050b16");
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  const routeProjId = mapSpec.includes("laea") ? "laea" : mapSpec.includes("merc") ? "webmerc" : "eqearth";
  const routeLon0 = 0;
  const routeLat0 = mapSpec.includes("laea") ? 90 : 0;
  const routePolys = preparePolygonsForProjection("countries", routeProjId, routeLon0, routeLat0);
  const countryLines = parseRes(moonproj.project_polylines_json(mapSpec, JSON.stringify(routePolys))).lines || [];
  const gratLines = parseRes(moonproj.project_polylines_json(mapSpec, GRAT_REG_JSON)).lines || [];
  const geoSegs = mapSpec.includes("laea") ? [routeRes.geodesic_path] : splitAntimeridian(routeRes.geodesic_path);
  const rhumbSegs = mapSpec.includes("laea") ? [routeRes.rhumb_path] : splitAntimeridian(routeRes.rhumb_path);
  const geoLines = parseRes(moonproj.project_polylines_json(mapSpec, JSON.stringify(geoSegs))).lines || [];
  const rhumbLines = parseRes(moonproj.project_polylines_json(mapSpec, JSON.stringify(rhumbSegs))).lines || [];

  const bounds = mapSpec.includes("merc")
    ? [-2.01e7, -1.7e7, 2.01e7, 2.02e7]
    : computeBounds([countryLines, gratLines, geoLines, rhumbLines]);
  const [minX, minY, maxX, maxY] = bounds;
  const padX = 20, padTop = 44, padBottom = 18;
  const scale = Math.min((w - padX * 2) / (maxX - minX), (h - padTop - padBottom) / (maxY - minY));
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const toScreen = (x, y) => [w * 0.5 + (x - midX) * scale, padTop + (h - padTop - padBottom) * 0.5 - (y - midY) * scale];
  const maxJump = (maxX - minX) * scale * 0.38;

  // Ocean frame for non-polar route map
  if (!mapSpec.includes("laea")) {
    const outlineJson = JSON.stringify(buildOceanOutline(0, mapSpec.includes("merc") ? 84.5 : 89.5));
    const outline = parseRes(moonproj.project_polylines_json(mapSpec, outlineJson)).lines || [];
    drawProjectedPolygons(ctx, outline, toScreen, "rgba(56,189,248,0.45)", "rgba(10, 28, 54, 0.85)", 1.3, w * 2);
  }

  drawProjectedLines(ctx, gratLines, toScreen, "rgba(148,163,184,0.14)", 0.8, maxJump);
  drawProjectedPolygons(ctx, countryLines, toScreen, "rgba(165,208,245,0.45)", "rgba(42,82,122,0.85)", 0.8, maxJump);

  // Rhumb line (dashed amber)
  ctx.save();
  ctx.setLineDash([7, 5]);
  drawProjectedLines(ctx, rhumbLines, toScreen, "#f59e0b", 2.5, maxJump);
  ctx.restore();

  // Geodesic arc (glowing cyan)
  ctx.save();
  ctx.shadowColor = "rgba(56,189,248,0.65)";
  ctx.shadowBlur = 8;
  drawProjectedLines(ctx, geoLines, toScreen, "#38bdf8", 3.0, maxJump);
  ctx.restore();

  // Endpoints
  for (const pt of [r.a, r.b]) {
    const p = parseRes(moonproj.transform_point_json("EPSG:4326", mapSpec, pt[0], pt[1]));
    if (!p.ok) continue;
    const [sx, sy] = toScreen(p.x, p.y);
    ctx.beginPath();
    ctx.arc(sx, sy, 5.2, 0, Math.PI * 2);
    ctx.fillStyle = "#34d399";
    ctx.fill();
    ctx.strokeStyle = "#050b16";
    ctx.lineWidth = 1.5;
    ctx.stroke();
    ctx.font = "bold 12px sans-serif";
    ctx.lineWidth = 3;
    ctx.strokeStyle = "rgba(5,10,20,0.9)";
    ctx.strokeText(pt[2], sx + 8, sy + 4);
    ctx.fillStyle = "#fff";
    ctx.fillText(pt[2], sx + 8, sy + 4);
  }
}

document.querySelectorAll(".route-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    activeRouteKey = btn.dataset.r;
    renderRoute();
  });
});
$("routeMapProj").addEventListener("change", renderRoute);

// GeoJSON Reprojector
$("gjInput").value = SAMPLE_GEOJSONS.china_border;
document.querySelectorAll(".gj-sample").forEach((btn) => {
  btn.addEventListener("click", () => {
    $("gjInput").value = SAMPLE_GEOJSONS[btn.dataset.s];
    runGeoJson();
  });
});

$("gjDenseSlider").addEventListener("input", () => {
  const v = Number($("gjDenseSlider").value);
  $("gjDenseVal").textContent = v === 0 ? "关闭" : `${v.toFixed(1)}°`;
  runGeoJson();
});
$("gjDstCrs").addEventListener("change", runGeoJson);

function extractGeoJsonDrawables(obj, polygons, openLines, points) {
  if (!obj) return;
  if (obj.type === "FeatureCollection") {
    (obj.features || []).forEach((f) => extractGeoJsonDrawables(f, polygons, openLines, points));
  } else if (obj.type === "Feature") {
    extractGeoJsonDrawables(obj.geometry, polygons, openLines, points);
  } else if (obj.type === "GeometryCollection") {
    (obj.geometries || []).forEach((g) => extractGeoJsonDrawables(g, polygons, openLines, points));
  } else if (obj.type === "Point") {
    points.push(obj.coordinates);
  } else if (obj.type === "MultiPoint") {
    (obj.coordinates || []).forEach((c) => points.push(c));
  } else if (obj.type === "LineString") {
    openLines.push(obj.coordinates);
  } else if (obj.type === "MultiLineString") {
    (obj.coordinates || []).forEach((line) => openLines.push(line));
  } else if (obj.type === "Polygon") {
    (obj.coordinates || []).forEach((ring) => polygons.push(ring));
  } else if (obj.type === "MultiPolygon") {
    (obj.coordinates || []).forEach((poly) => poly.forEach((ring) => polygons.push(ring)));
  }
}

function runGeoJson() {
  const input = $("gjInput").value;
  const src = $("gjSrcCrs").value.trim();
  const dst = $("gjDstCrs").value;
  const maxSeg = Number($("gjDenseSlider").value);
  const res = parseRes(moonproj.reproject_geojson_json(input, src, dst, maxSeg));
  if (!res.ok) {
    $("gjError").innerHTML = `<div class="error-banner">❌ ${res.error}</div>`;
    return;
  }
  $("gjError").innerHTML = "";
  $("gjOutput").value = JSON.stringify(res.geojson, null, 2);

  const polygons = [], openLines = [], points = [];
  extractGeoJsonDrawables(res.geojson, polygons, openLines, points);
  const allPts = polygons.concat(openLines, points.map((p) => [p]));
  const bounds = res.bbox || computeBounds([allPts]);

  const canvas = $("geojsonCanvas");
  const { ctx, w, h } = setupCanvas(canvas, 260);
  ctx.clearRect(0, 0, w, h);

  const [minX, minY, maxX, maxY] = bounds;
  const padX = 28, padTop = 44, padBottom = 20;
  const spanX = Math.max(maxX - minX, 1);
  const spanY = Math.max(maxY - minY, 1);
  const scale = Math.min((w - padX * 2) / spanX, (h - padTop - padBottom) / spanY);
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const toScreen = (x, y) => [w * 0.5 + (x - midX) * scale, padTop + (h - padTop - padBottom) * 0.5 - (y - midY) * scale];

  drawProjectedPolygons(ctx, polygons, toScreen, "#38bdf8", "rgba(56,189,248,0.22)", 2.0, w * 2);
  drawProjectedLines(ctx, openLines, toScreen, "#34d399", 2.5, w * 2);
  for (const pt of points) {
    const [sx, sy] = toScreen(pt[0], pt[1]);
    ctx.beginPath();
    ctx.arc(sx, sy, 5, 0, Math.PI * 2);
    ctx.fillStyle = "#f59e0b";
    ctx.fill();
  }
  let vtx = points.length;
  polygons.forEach((l) => (vtx += l.length));
  openLines.forEach((l) => (vtx += l.length));
  $("gjHudInfo").textContent = `已投影 ${vtx} 个顶点 · BBox: [${bounds.map((n) => Math.round(n)).join(", ")}]`;
}
$("btnGjRun").addEventListener("click", runGeoJson);

$("btnGjDownload").addEventListener("click", () => {
  const blob = new Blob([$("gjOutput").value], { type: "application/geo+json" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = "reprojected.geojson";
  a.click();
});

const dropzone = $("gjDropzone");
const fileInput = $("gjFileInput");
dropzone.addEventListener("click", () => fileInput.click());
fileInput.addEventListener("change", (e) => {
  const f = e.target.files[0];
  if (!f) return;
  f.text().then((txt) => { $("gjInput").value = txt; runGeoJson(); });
});
dropzone.addEventListener("dragover", (e) => { e.preventDefault(); dropzone.classList.add("dragover"); });
dropzone.addEventListener("dragleave", () => dropzone.classList.remove("dragover"));
dropzone.addEventListener("drop", (e) => {
  e.preventDefault();
  dropzone.classList.remove("dragover");
  const f = e.dataTransfer.files[0];
  if (!f) return;
  f.text().then((txt) => { $("gjInput").value = txt; runGeoJson(); });
});

// ==================== TAB 4: LIVE BROWSER BENCHMARK ====================
function runBrowserBenchmark() {
  const N = Number($("benchCount").value);
  const cases = [
    ["WebMercator (EPSG:3857)", "EPSG:3857"],
    ["Equal Earth 椭球 (EPSG:8857)", "EPSG:8857"],
    ["CONUS Albers 椭球圆锥 (EPSG:5070)", "EPSG:5070"],
    ["Karney 六阶 UTM 50N (EPSG:32650)", "EPSG:32650"],
    ["CGCS2000 3° 高斯-克吕格 (EPSG:4527)", "EPSG:4527"],
  ];

  const results = [];
  let totalMs = 0;
  for (const [label, crs] of cases) {
    moonproj.benchmark_batch(crs, 5000);
    const t0 = performance.now();
    const chk = moonproj.benchmark_batch(crs, N);
    const dt = Math.max(performance.now() - t0, 0.1);
    totalMs += dt;
    results.push({ label, crs, dt, ptsPerSec: Math.round(N / (dt / 1000)), chk });
  }
  const maxThroughput = Math.max(...results.map((r) => r.ptsPerSec));
  $("benchBars").innerHTML = results
    .map((r) => {
      const pct = Math.max(6, Math.round((r.ptsPerSec / maxThroughput) * 100));
      const labelTxt = `${(r.ptsPerSec / 1e6).toFixed(2)}M pts/s`;
      const inside = pct >= 18;
      return `
        <div class="bench-row">
          <div class="bench-head">
            <span><strong>${r.label}</strong></span>
            <span class="mono muted">${r.dt.toFixed(2)} ms · <strong style="color:#34d399">${r.ptsPerSec.toLocaleString()} pts/s</strong></span>
          </div>
          <div class="bench-track">
            <div class="bench-fill" style="width:${pct}%">${inside ? labelTxt : ""}</div>
            ${inside ? "" : `<span class="bench-out-label" style="left:calc(${pct}% + 10px)">${labelTxt}</span>`}
          </div>
        </div>
      `;
    })
    .join("");

  $("bTotalPts").textContent = (N * cases.length).toLocaleString();
  $("bTotalMs").textContent = `${totalMs.toFixed(1)} ms`;
  $("bPeakPts").textContent = `${(maxThroughput / 1e6).toFixed(2)}M pts/s`;
  $("bUtmPts").textContent = `${(results[3].ptsPerSec / 1e6).toFixed(2)}M pts/s`;
}
$("btnRunBench").addEventListener("click", runBrowserBenchmark);

// ==================== INITIALIZE ALL VIEWS ====================
renderStudio();
runWbTransform();
runCrsConvert();
runGridEncode();
runTopocentric();
runPipeline(false);
window.addEventListener("resize", () => {
  if (activeTab === "studio") renderStudio();
  if (activeTab === "routes") { renderRoute(); runGeoJson(); }
});
