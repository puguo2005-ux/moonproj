import * as moonproj from "./vendor/moonproj.js";
import {
  NE_FEATURES,
  MAJOR_CITIES,
  PROJECTION_CATALOG,
  SAMPLE_GEOJSONS,
  buildGraticule,
  buildOceanOutline,
  preparePolygonsForProjection,
  prepareCustomRingsForProjection,
  findCountryAtLonLat,
} from "./world_data.js";

const GRAT = buildGraticule(30, 30, 3);
const GRAT_REG_JSON = JSON.stringify(GRAT.regular);
const GRAT_EQ_JSON = JSON.stringify(GRAT.equator);
const GRAT_SPEC_JSON = JSON.stringify(GRAT.specials);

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
    landStroke: "rgba(165, 208, 245, 0.52)",
    chinaFill: "rgba(56, 189, 248, 0.32)",
    chinaStroke: "#38bdf8",
    hoverFill: "rgba(250, 204, 21, 0.22)",
    hoverStroke: "#facc15",
    selectFill: "rgba(167, 139, 250, 0.24)",
    selectStroke: "#c4b5fd",
    circleFill: "rgba(167, 139, 250, 0.11)",
    circleStroke: "rgba(196, 181, 253, 0.9)",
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
    landStroke: "#8b9aa8",
    chinaFill: "rgba(245, 158, 11, 0.28)",
    chinaStroke: "#d97706",
    hoverFill: "rgba(14, 165, 233, 0.22)",
    hoverStroke: "#0284c7",
    selectFill: "rgba(124, 58, 237, 0.18)",
    selectStroke: "#7c3aed",
    circleFill: "rgba(124, 58, 237, 0.09)",
    circleStroke: "rgba(109, 40, 217, 0.85)",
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
const parseRes = (s) => JSON.parse(s);

// ==================== CLIPBOARD HELPER ====================
function copyTextWithFeedback(btn, text) {
  const orig = btn.textContent;
  const done = () => {
    btn.textContent = "✓ 已复制";
    setTimeout(() => { btn.textContent = orig; }, 1200);
  };
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text).then(done).catch(() => fallbackCopy(text, done));
  } else {
    fallbackCopy(text, done);
  }
}

function fallbackCopy(text, cb) {
  const ta = document.createElement("textarea");
  ta.value = text;
  ta.style.position = "fixed";
  ta.style.opacity = "0";
  document.body.appendChild(ta);
  ta.select();
  try { document.execCommand("copy"); } catch (_) {}
  document.body.removeChild(ta);
  cb();
}

document.querySelectorAll(".copy-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    const el = $(btn.dataset.copy);
    if (!el) return;
    const txt = "value" in el ? el.value : el.textContent;
    copyTextWithFeedback(btn, txt || "");
  });
});

// ==================== ENGINE STATUS ====================
const statusEl = $("engineStatus");
try {
  const probe = parseRes(moonproj.transform_point_json("EPSG:4326", "EPSG:32650", 116.3974, 39.9093));
  const cat = parseRes(moonproj.search_epsg_json("", 1));
  const totalEpsg = cat.ok ? cat.total_catalog : 450;
  statusEl.textContent = probe.ok ? `MoonBit · 211 Tests ✓` : "Engine Error";
  if ($("epsgCatalogBadge")) $("epsgCatalogBadge").textContent = `${totalEpsg} EPSG Built-in`;
} catch (err) {
  statusEl.textContent = "Load Failed";
  console.error(err);
}

// ==================== TAB NAVIGATION ====================
let activeTab = "studio";
let benchHasRun = false;

function switchTab(target) {
  activeTab = target;
  document.querySelectorAll(".tab-btn").forEach((b) => b.classList.toggle("active", b.dataset.tab === target));
  document.querySelectorAll(".tab-panel").forEach((p) => p.classList.toggle("active", p.id === `tab-${target}`));
  if (target === "studio") renderStudio();
  if (target === "routes") {
    renderRoute();
    runGeoJson();
  }
  if (target === "bench" && !benchHasRun) {
    benchHasRun = true;
    setTimeout(runBrowserBenchmark, 50);
  }
}

document.querySelectorAll(".tab-btn").forEach((btn) => {
  btn.addEventListener("click", () => switchTab(btn.dataset.tab));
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
  return { ctx, w, h, dpr };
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

const defaultChinaFeature = NE_FEATURES.find((f) => f.code === "CHN") || NE_FEATURES[0];
const countryMetricsCache = new Map();

const studioState = {
  projId: "ortho",
  lon0: 105,
  lat0: 32,
  lat1: 25,
  lat2: 47,
  latTs: 30,
  zoom: 1.0,
  panX: 0,
  panY: 0,
  dragMode: "rotate", // "rotate" | "pan"
  theme: "dark",
  probeLon: 116.3974,
  probeLat: 39.9093,
  hoveredFeature: null,
  selectedFeature: defaultChinaFeature,
  autoSpin: false,
  lastViewport: null,
};

function currentProjSpec() {
  const item = PROJECTION_CATALOG.find((p) => p.id === studioState.projId) || PROJECTION_CATALOG[0];
  return {
    item,
    spec: item.build({
      lon0: studioState.lon0,
      lat0: studioState.lat0,
      lat1: studioState.lat1,
      lat2: studioState.lat2,
      latTs: studioState.latTs,
    }),
  };
}

function describeLatTs(v, projId) {
  if (projId !== "cea") return `${v}°`;
  if (Math.abs(v - 0) < 0.3) return `${v}° (Lambert)`;
  if (Math.abs(v - 30) < 0.3) return `${v}° (Behrmann)`;
  if (Math.abs(v - 37.5) < 0.3) return `${v}° (Hobo-Dyer)`;
  if (Math.abs(v - 45) < 0.3) return `${v}° (Gall-Peters)`;
  return `${v}°`;
}

function updateDynamicParamPanels(item) {
  $("lat0Field").style.display = item.paramMode === "globe" ? "block" : "none";
  $("conicFields").style.display = item.paramMode === "conic" ? "block" : "none";
  $("latTsField").style.display = item.paramMode === "lat_ts" ? "block" : "none";
  $("lat1Val").textContent = `${studioState.lat1}°`;
  $("lat2Val").textContent = `${studioState.lat2}°`;
  $("latTsVal").textContent = describeLatTs(studioState.latTs, item.id);
}

function getCountryMetrics(feat) {
  if (!feat) return null;
  if (countryMetricsCache.has(feat.code)) return countryMetricsCache.get(feat.code);
  const res = parseRes(moonproj.polygon_metrics_json(JSON.stringify(feat.rings)));
  if (res.ok) {
    countryMetricsCache.set(feat.code, res);
    return res;
  }
  return null;
}

function updateSelectedCountryBanner() {
  const feat = studioState.selectedFeature;
  if (!feat) {
    $("countryInfoText").innerHTML = `🌊 当前探测点位于海洋 — 点击任意陆地国家可实算 WGS84 椭球国土面积与周长`;
    return;
  }
  const m = getCountryMetrics(feat);
  if (m) {
    const areaStr = Math.round(m.area_km2).toLocaleString();
    const perimStr = Math.round(m.perimeter_km).toLocaleString();
    $("countryInfoText").innerHTML =
      `🏳️ 选中区域：<strong>${feat.zh} (${feat.name} · ${feat.code})</strong> — ` +
      `MoonBit 椭球面积 <strong style="color:var(--emerald)">${areaStr} km²</strong> · ` +
      `1:110m 轮廓周长 <strong>${perimStr} km</strong>`;
  } else {
    $("countryInfoText").innerHTML = `🏳️ 选中区域：<strong>${feat.zh} (${feat.name} · ${feat.code})</strong>`;
  }
}

function updateProbeCard() {
  const { spec } = currentProjSpec();
  const lon = studioState.probeLon;
  const lat = studioState.probeLat;
  const dms = parseRes(moonproj.parse_format_dms_json(String(lon), String(lat)));
  $("mLonLat").textContent = `${lon.toFixed(3)}°, ${lat.toFixed(3)}°`;
  $("mLonLat").title = dms.ok ? `${dms.lon_dms}, ${dms.lat_dms}` : "";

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
  updateSelectedCountryBanner();
}

function renderStudio() {
  const t0 = performance.now();
  const { item, spec } = currentProjSpec();
  const pal = MAP_THEMES[studioState.theme];

  updateDynamicParamPanels(item);
  $("activeProjStr").textContent = spec;
  $("projNote").textContent = item.note;
  const extraHud =
    item.paramMode === "globe" ? ` lat_0=${studioState.lat0}°` :
    item.paramMode === "conic" ? ` lat_1=${studioState.lat1}° lat_2=${studioState.lat2}°` :
    item.paramMode === "lat_ts" ? ` lat_ts=${studioState.latTs}°` : "";
  $("hudProj").textContent = `${item.id} · lon_0=${studioState.lon0}°${extraHud} · ${studioState.zoom.toFixed(1)}×`;
  $("zoomVal").textContent = `${studioState.zoom.toFixed(1)}×`;

  const canvas = $("mapCanvas");
  const { ctx, w, h } = setupCanvas(canvas, 580);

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
  const showGeoCircle = $("chkGeoCircle").checked;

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
  } else if (item.id === "stere") {
    bounds = [-1.3e7, -1.3e7, 1.3e7, 1.3e7];
  } else {
    bounds = computeBounds([oceanOutlineLines, countryLines, gratReg]);
  }

  const [minX, minY, maxX, maxY] = bounds;
  const padX = 24, padTop = 46, padBottom = 20;
  const spanX = Math.max(maxX - minX, 1);
  const spanY = Math.max(maxY - minY, 1);
  const baseScale = Math.min((w - padX * 2) / spanX, (h - padTop - padBottom) / spanY);
  const scale = baseScale * studioState.zoom;
  const cx0 = w * 0.5;
  const cy0 = padTop + (h - padTop - padBottom) * 0.5;
  const cx = cx0 + studioState.panX;
  const cy = cy0 + studioState.panY;
  const midX = 0.5 * (minX + maxX);
  const midY = 0.5 * (minY + maxY);
  const toScreen = (x, y) => [cx + (x - midX) * scale, cy - (y - midY) * scale];
  const fromScreen = (sx, sy) => [midX + (sx - cx) / scale, midY - (sy - cy) / scale];
  studioState.lastViewport = { toScreen, fromScreen, spec, cx0, cy0, item };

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

  // 2. Graticules
  if (showGrat) {
    drawProjectedLines(ctx, gratReg, toScreen, pal.gratReg, 0.85, maxJump);
    ctx.save();
    ctx.setLineDash([5, 4]);
    drawProjectedLines(ctx, gratEq, toScreen, pal.gratEq, 1.1, maxJump);
    ctx.setLineDash([2, 4]);
    drawProjectedLines(ctx, gratSpec, toScreen, pal.gratSpec, 0.9, maxJump);
    ctx.restore();
  }

  // 3. 177-Country Natural Earth Landmasses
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

  // 4. Highlighted China
  if (showChina) {
    drawProjectedPolygons(ctx, chinaLines, toScreen, pal.chinaStroke, pal.chinaFill, 1.65, maxJump);
  }

  // 4b. Selected Country (when different from China or China highlight unchecked) & Hovered Country
  if (studioState.selectedFeature && (!showChina || studioState.selectedFeature.code !== "CHN")) {
    const selRings = prepareCustomRingsForProjection(studioState.selectedFeature.rings, item.id, studioState.lon0, studioState.lat0);
    const selLines = parseRes(moonproj.project_polylines_json(spec, JSON.stringify(selRings))).lines || [];
    drawProjectedPolygons(ctx, selLines, toScreen, pal.selectStroke, pal.selectFill, 1.8, maxJump);
  }
  if (studioState.hoveredFeature && studioState.hoveredFeature !== studioState.selectedFeature) {
    const hovRings = prepareCustomRingsForProjection(studioState.hoveredFeature.rings, item.id, studioState.lon0, studioState.lat0);
    const hovLines = parseRes(moonproj.project_polylines_json(spec, JSON.stringify(hovRings))).lines || [];
    drawProjectedPolygons(ctx, hovLines, toScreen, pal.hoverStroke, pal.hoverFill, 1.5, maxJump);
  }

  // 4c. MoonBit Ellipsoidal Geodesic Equal-Distance Buffer Circle around Probe Point
  if (showGeoCircle) {
    const radKm = Number($("geoCircleRadius").value) || 2500;
    const cRes = parseRes(moonproj.geodesic_circle_json(studioState.probeLon, studioState.probeLat, radKm, 72));
    if (cRes.ok) {
      const clippedCircle = prepareCustomRingsForProjection([cRes.ring], item.id, studioState.lon0, studioState.lat0);
      const circleLines = parseRes(moonproj.project_polylines_json(spec, JSON.stringify(clippedCircle))).lines || [];
      ctx.save();
      ctx.setLineDash([6, 4]);
      drawProjectedPolygons(ctx, circleLines, toScreen, pal.circleStroke, pal.circleFill, 1.75, maxJump);
      ctx.restore();
    }
  }

  // 5. Tissot Indicatrix Ellipses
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

  // 6. Cities with halo labels and collision avoidance
  if (showCities) {
    ctx.font = "600 11px -apple-system, BlinkMacSystemFont, sans-serif";
    const visibleCities = [];
    const placedBoxes = [];
    for (const c of MAJOR_CITIES) {
      const p = parseRes(moonproj.transform_point_json("EPSG:4326", spec, c.lon, c.lat));
      if (!p.ok || !Number.isFinite(p.x) || !Number.isFinite(p.y)) continue;
      const [sx, sy] = toScreen(p.x, p.y);
      if (sx < 10 || sx > w - 10 || sy < 44 || sy > h - 10) continue;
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
        if (box[0] < 6 || box[2] > w - 6 || box[1] < 44 || box[3] > h - 6) continue;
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

  // 7. Active Probe Crosshair Marker
  const pMark = parseRes(moonproj.transform_point_json("EPSG:4326", spec, studioState.probeLon, studioState.probeLat));
  if (pMark.ok) {
    const [px, py] = toScreen(pMark.x, pMark.y);
    ctx.beginPath();
    ctx.arc(px, py, 7, 0, Math.PI * 2);
    ctx.strokeStyle = "#facc15";
    ctx.lineWidth = 2.2;
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(px, py, 2.2, 0, Math.PI * 2);
    ctx.fillStyle = "#facc15";
    ctx.fill();
  }

  const dt = performance.now() - t0;
  $("hudRenderMs").textContent = `177 国 · ${dt.toFixed(1)} ms`;
  updateProbeCard();
}

// Studio Controls Wiring
projSelect.addEventListener("change", () => {
  studioState.projId = projSelect.value;
  studioState.zoom = 1.0;
  studioState.panX = 0;
  studioState.panY = 0;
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

$("lat1Slider").addEventListener("input", (e) => {
  studioState.lat1 = Number(e.target.value);
  renderStudio();
});
$("lat2Slider").addEventListener("input", (e) => {
  studioState.lat2 = Number(e.target.value);
  renderStudio();
});
document.querySelectorAll(".conic-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    studioState.lon0 = Number(btn.dataset.lo);
    studioState.lat1 = Number(btn.dataset.l1);
    studioState.lat2 = Number(btn.dataset.l2);
    studioState.panX = 0;
    studioState.panY = 0;
    $("lon0Slider").value = studioState.lon0;
    $("lon0Val").textContent = `${studioState.lon0}°`;
    $("lat1Slider").value = studioState.lat1;
    $("lat2Slider").value = studioState.lat2;
    renderStudio();
  });
});

$("latTsSlider").addEventListener("input", (e) => {
  studioState.latTs = Number(e.target.value);
  renderStudio();
});
document.querySelectorAll(".latts-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    studioState.latTs = Number(btn.dataset.ts);
    $("latTsSlider").value = studioState.latTs;
    renderStudio();
  });
});

for (const id of ["chkGraticule", "chkTissot", "chkChina", "chkCities", "chkGeoCircle", "geoCircleRadius"]) {
  $(id).addEventListener("change", renderStudio);
}

function setDragMode(mode) {
  studioState.dragMode = mode;
  $("modeRotate").classList.toggle("active", mode === "rotate");
  $("modePan").classList.toggle("active", mode === "pan");
  $("mapCanvas").style.cursor = mode === "pan" ? "move" : "grab";
}
$("modeRotate").addEventListener("click", () => setDragMode("rotate"));
$("modePan").addEventListener("click", () => setDragMode("pan"));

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

function zoomAtScreenPoint(nextZoomRaw, anchorSx, anchorSy) {
  const nextZoom = Math.max(0.7, Math.min(8.0, nextZoomRaw));
  const ratio = nextZoom / studioState.zoom;
  if (studioState.lastViewport && anchorSx !== undefined && anchorSy !== undefined) {
    const { cx0, cy0 } = studioState.lastViewport;
    const oldCx = cx0 + studioState.panX;
    const oldCy = cy0 + studioState.panY;
    studioState.panX = (anchorSx - (anchorSx - oldCx) * ratio) - cx0;
    studioState.panY = (anchorSy - (anchorSy - oldCy) * ratio) - cy0;
  } else {
    studioState.panX *= ratio;
    studioState.panY *= ratio;
  }
  studioState.zoom = nextZoom;
  renderStudio();
}

$("btnZoomIn").addEventListener("click", () => zoomAtScreenPoint(studioState.zoom * 1.28));
$("btnZoomOut").addEventListener("click", () => zoomAtScreenPoint(studioState.zoom / 1.28));
$("btnZoomReset").addEventListener("click", () => {
  studioState.zoom = 1.0;
  studioState.panX = 0;
  studioState.panY = 0;
  renderStudio();
});

function setView(lo, la) {
  studioState.lon0 = lo;
  studioState.lat0 = la;
  studioState.panX = 0;
  studioState.panY = 0;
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
  const hit = findCountryAtLonLat(c.lon, c.lat);
  if (hit) studioState.selectedFeature = hit;
  renderStudio();
});

// High-Res PNG Poster Exporter
$("btnExportPng").addEventListener("click", () => {
  const srcCanvas = $("mapCanvas");
  const { item, spec } = currentProjSpec();
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const footerH = Math.round(54 * dpr);
  const out = document.createElement("canvas");
  out.width = srcCanvas.width;
  out.height = srcCanvas.height + footerH;
  const octx = out.getContext("2d");
  octx.drawImage(srcCanvas, 0, 0);

  octx.fillStyle = studioState.theme === "light" ? "#f8fafc" : "#070d1a";
  octx.fillRect(0, srcCanvas.height, out.width, footerH);
  octx.strokeStyle = studioState.theme === "light" ? "#cbd5e1" : "rgba(56,189,248,0.35)";
  octx.lineWidth = dpr;
  octx.beginPath();
  octx.moveTo(0, srcCanvas.height);
  octx.lineTo(out.width, srcCanvas.height);
  octx.stroke();

  octx.fillStyle = studioState.theme === "light" ? "#0f172a" : "#f1f5f9";
  octx.font = `700 ${Math.round(13 * dpr)}px -apple-system, BlinkMacSystemFont, sans-serif`;
  octx.fillText(`moonproj Studio — ${item.name}`, 16 * dpr, srcCanvas.height + 22 * dpr);
  octx.fillStyle = studioState.theme === "light" ? "#475569" : "#94a3b8";
  octx.font = `${Math.round(11 * dpr)}px ui-monospace, Menlo, Consolas, monospace`;
  octx.fillText(`${spec}   |   Probe: (${studioState.probeLon.toFixed(3)}°, ${studioState.probeLat.toFixed(3)}°)`, 16 * dpr, srcCanvas.height + 41 * dpr);

  const a = document.createElement("a");
  a.href = out.toDataURL("image/png");
  a.download = `moonproj-${item.id}-lon${studioState.lon0}.png`;
  a.click();
});

// Send Probe Point to Tab 2 Workbench
$("btnSendToWorkbench").addEventListener("click", () => {
  const lon = Number(studioState.probeLon.toFixed(6));
  const lat = Number(studioState.probeLat.toFixed(6));
  $("wbSrcPreset").value = "EPSG:4326";
  $("wbInX").value = String(lon);
  $("wbInY").value = String(lat);
  $("gridLon").value = lon;
  $("gridLat").value = lat;
  $("obsLon").value = lon;
  $("obsLat").value = lat;
  const gcj = parseRes(moonproj.china_transform_json("wgs84_to_gcj02", lon, lat));
  if (gcj.ok) {
    $("chinaMode").value = "gcj02_to_wgs84";
    $("chinaLon").value = gcj.lon.toFixed(6);
    $("chinaLat").value = gcj.lat.toFixed(6);
  }
  const recs = parseRes(moonproj.recommend_epsg_json(lon, lat));
  if (recs.ok && recs.results.length > 0) {
    const best = `EPSG:${recs.results[0].code}`;
    $("wbDstCustom").value = best;
    $("crsSpecInput").value = best;
  }
  runWbTransform();
  refreshEpsgList(lon, lat);
  runCrsConvert();
  runGridEncode();
  runChinaTransform();
  runTopocentric();
  switchTab("workbench");
});

// Map Canvas Mouse Drag (Rotate / Pan), Zoom-to-Cursor, Country Hover & Click Probe
const mapCanvas = $("mapCanvas");
let dragging = false, dragMoved = false, dragForcePan = false, lastMx = 0, lastMy = 0;

mapCanvas.addEventListener("wheel", (e) => {
  e.preventDefault();
  const rect = mapCanvas.getBoundingClientRect();
  const factor = e.deltaY < 0 ? 1.16 : 1 / 1.16;
  zoomAtScreenPoint(studioState.zoom * factor, e.clientX - rect.left, e.clientY - rect.top);
}, { passive: false });

mapCanvas.addEventListener("contextmenu", (e) => e.preventDefault());

mapCanvas.addEventListener("mousedown", (e) => {
  dragging = true;
  dragMoved = false;
  dragForcePan = studioState.dragMode === "pan" || e.shiftKey || e.button === 1 || e.button === 2;
  lastMx = e.clientX;
  lastMy = e.clientY;
  studioState.autoSpin = false;
  $("btnAutoSpin").textContent = "▶ 自动旋转";
});

window.addEventListener("mousemove", (e) => {
  if (!dragging) return;
  const dx = e.clientX - lastMx;
  const dy = e.clientY - lastMy;
  if (Math.abs(dx) > 2 || Math.abs(dy) > 2) dragMoved = true;
  lastMx = e.clientX;
  lastMy = e.clientY;

  if (dragForcePan || e.shiftKey) {
    studioState.panX += dx;
    studioState.panY += dy;
    renderStudio();
    return;
  }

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
  } else if (studioState.zoom > 1.08) {
    // On zoomed-in 2D projections without lat_0, vertical drag naturally pans the viewport!
    studioState.panY += dy;
  }
  renderStudio();
});

mapCanvas.addEventListener("mousemove", (e) => {
  if (dragging || !studioState.lastViewport) return;
  const rect = mapCanvas.getBoundingClientRect();
  const [mx, my] = studioState.lastViewport.fromScreen(e.clientX - rect.left, e.clientY - rect.top);
  const inv = parseRes(moonproj.transform_point_json(studioState.lastViewport.spec, "EPSG:4326", mx, my));
  if (inv.ok && Number.isFinite(inv.x) && Number.isFinite(inv.y) && Math.abs(inv.y) <= 90) {
    const ns = inv.y >= 0 ? "N" : "S";
    const ew = inv.x >= 0 ? "E" : "W";
    const hit = findCountryAtLonLat(inv.x, inv.y);
    const labelPrefix = hit ? `🏳️ ${hit.zh} (${hit.code})` : "🌊 海洋";
    $("hudHover").textContent = `${labelPrefix} · ${Math.abs(inv.x).toFixed(2)}°${ew}, ${Math.abs(inv.y).toFixed(2)}°${ns}`;
    if (hit !== studioState.hoveredFeature) {
      studioState.hoveredFeature = hit;
      renderStudio();
    }
  } else {
    $("hudHover").textContent = "拖拽旋转 · Shift/平移模式拖动 · 滚轮对准光标缩放";
    if (studioState.hoveredFeature !== null) {
      studioState.hoveredFeature = null;
      renderStudio();
    }
  }
});

mapCanvas.addEventListener("mouseleave", () => {
  if (studioState.hoveredFeature !== null) {
    studioState.hoveredFeature = null;
    renderStudio();
  }
});

window.addEventListener("mouseup", () => { dragging = false; });

mapCanvas.addEventListener("click", (e) => {
  if (dragMoved || !studioState.lastViewport) return;
  const rect = mapCanvas.getBoundingClientRect();
  const [mx, my] = studioState.lastViewport.fromScreen(e.clientX - rect.left, e.clientY - rect.top);
  const inv = parseRes(moonproj.transform_point_json(studioState.lastViewport.spec, "EPSG:4326", mx, my));
  if (inv.ok && Number.isFinite(inv.x) && Number.isFinite(inv.y) && Math.abs(inv.y) <= 90) {
    studioState.probeLon = inv.x;
    studioState.probeLat = inv.y;
    studioState.selectedFeature = findCountryAtLonLat(inv.x, inv.y);
    renderStudio();
  }
});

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

$("btnWbSwap").addEventListener("click", () => {
  const oldSrc = $("wbSrcPreset").value;
  const oldDst = $("wbDstCustom").value.trim();
  // First forward-compute current point so swapped input starts at the transformed coordinate!
  const curCoord = resolveWbInputXY(oldSrc);
  let nextX = $("wbInX").value, nextY = $("wbInY").value;
  if (curCoord) {
    const fwd = parseRes(moonproj.transform_point_json(oldSrc, oldDst, curCoord.x, curCoord.y));
    if (fwd.ok) {
      const dstIsGeo = oldDst === "EPSG:4326" || oldDst === "EPSG:4490" || oldDst.includes("longlat");
      nextX = dstIsGeo ? fwd.x.toFixed(6) : fwd.x.toFixed(3);
      nextY = dstIsGeo ? fwd.y.toFixed(6) : fwd.y.toFixed(3);
    }
  }
  // Ensure oldDst exists in wbSrcPreset dropdown
  let found = Array.from($("wbSrcPreset").options).some((o) => o.value === oldDst);
  if (!found) {
    const opt = document.createElement("option");
    opt.value = oldDst;
    opt.textContent = oldDst.length > 28 ? `${oldDst.slice(0, 26)}…` : oldDst;
    $("wbSrcPreset").appendChild(opt);
  }
  $("wbSrcPreset").value = oldDst;
  $("wbDstCustom").value = oldSrc;
  $("wbInX").value = nextX;
  $("wbInY").value = nextY;
  runWbTransform();
});

$("btnWbDmsSample").addEventListener("click", () => {
  $("wbSrcPreset").value = "EPSG:4326";
  $("wbInX").value = `116°23'50.64"E`;
  $("wbInY").value = `39°54'33.48"N`;
  runWbTransform();
});

document.querySelectorAll(".wb-city").forEach((btn) => {
  btn.addEventListener("click", () => {
    $("wbSrcPreset").value = "EPSG:4326";
    $("wbInX").value = btn.dataset.lon;
    $("wbInY").value = btn.dataset.lat;
    runWbTransform();
    refreshEpsgList(Number(btn.dataset.lon), Number(btn.dataset.lat));
  });
});

function resolveWbInputXY(srcSpec) {
  const rawX = $("wbInX").value.trim();
  const rawY = $("wbInY").value.trim();
  const numX = Number(rawX);
  const numY = Number(rawY);
  if (Number.isFinite(numX) && Number.isFinite(numY) && rawX !== "" && rawY !== "") {
    const dms = parseRes(moonproj.parse_format_dms_json(rawX, rawY));
    return { x: numX, y: numY, lonDms: dms.ok ? dms.lon_dms : "", latDms: dms.ok ? dms.lat_dms : "" };
  }
  const parsed = parseRes(moonproj.parse_format_dms_json(rawX, rawY));
  if (!parsed.ok) return { error: parsed.error };
  return { x: parsed.x, y: parsed.y, lonDms: parsed.lon_dms, latDms: parsed.lat_dms };
}

function runWbTransform() {
  const src = $("wbSrcPreset").value;
  const dst = $("wbDstCustom").value.trim();
  const coord = resolveWbInputXY(src);
  if (!coord || coord.error) {
    $("wbTransformOut").textContent = `❌ 输入坐标解析失败: ${coord ? coord.error : "invalid"}`;
    return;
  }
  const { x, y, lonDms, latDms } = coord;
  const res = parseRes(moonproj.transform_point_json(src, dst, x, y));
  if (!res.ok) {
    $("wbTransformOut").textContent = `❌ Error: ${res.error}`;
    return;
  }
  const srcIsGeo = src === "EPSG:4326" || src === "EPSG:4490" || src.includes("longlat");
  const dstIsGeo = dst === "EPSG:4326" || dst === "EPSG:4490" || dst.includes("longlat");
  const dstDms = dstIsGeo ? parseRes(moonproj.parse_format_dms_json(String(res.x), String(res.y))) : null;
  const errX = Math.abs(res.back_x - x);
  const errY = Math.abs(res.back_y - y);
  let out = "";
  if (srcIsGeo && lonDms) {
    out += `Input    (${src}): ${x.toFixed(6)}°, ${y.toFixed(6)}°  [${lonDms}, ${latDms}]\n`;
  }
  out += `Forward  (${dst}):\n  X = ${res.x.toFixed(6)}   Y = ${res.y.toFixed(6)}`;
  if (dstDms && dstDms.ok) {
    out += `\n  DMS = ${dstDms.lon_dms}, ${dstDms.lat_dms}`;
  }
  out += `\nInverse Round-Trip (${src}):\n  back_X = ${res.back_x.toFixed(10)} (Δ=${errX.toExponential(2)}) | back_Y = ${res.back_y.toFixed(10)} (Δ=${errY.toExponential(2)})`;
  $("wbTransformOut").textContent = out;
}
$("btnWbTransform").addEventListener("click", runWbTransform);

// 450+ EPSG Live Search & Recommendation List
function renderEpsgItems(items) {
  if (!items || items.length === 0) {
    $("epsgSearchResults").innerHTML = `<div style="padding:10px;color:var(--muted);font-size:12px;">未找到匹配的 EPSG 坐标系</div>`;
    return;
  }
  $("epsgSearchResults").innerHTML = items
    .map(
      (e) => `
      <div class="epsg-item" data-code="EPSG:${e.code}">
        <span class="epsg-code">EPSG:${e.code}</span>
        <span class="epsg-meta" title="${e.name} — ${e.region}">${e.name}<span class="epsg-region">· ${e.region}</span></span>
        <button class="btn-xs epsg-apply-dst" data-code="EPSG:${e.code}">设为目标</button>
      </div>`
    )
    .join("");

  $("epsgSearchResults").querySelectorAll(".epsg-item").forEach((row) => {
    row.addEventListener("click", (ev) => {
      const code = row.dataset.code;
      $("crsSpecInput").value = code;
      runCrsConvert();
      if (ev.target.classList.contains("epsg-apply-dst")) {
        $("wbDstCustom").value = code;
        runWbTransform();
      }
    });
  });
}

function refreshEpsgList(lon = 116.3974, lat = 39.9093) {
  const q = $("epsgSearchInput").value.trim();
  if (q === "") {
    $("epsgRecLabel").textContent = `当前坐标 (${lon.toFixed(1)}°, ${lat.toFixed(1)}°) 智能推荐 ↓`;
    const rec = parseRes(moonproj.recommend_epsg_json(lon, lat));
    const top = parseRes(moonproj.search_epsg_json("", 14));
    const merged = [];
    const seen = new Set();
    for (const list of [rec.results || [], top.results || []]) {
      for (const item of list) {
        if (!seen.has(item.code)) {
          seen.add(item.code);
          merged.push(item);
        }
      }
    }
    renderEpsgItems(merged.slice(0, 16));
  } else {
    const res = parseRes(moonproj.search_epsg_json(q, 30));
    $("epsgRecLabel").textContent = `匹配到 ${(res.results || []).length} 项`;
    renderEpsgItems(res.results || []);
  }
}
$("epsgSearchInput").addEventListener("input", () => refreshEpsgList(studioState.probeLon, studioState.probeLat));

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
  const dms = parseRes(moonproj.parse_format_dms_json(String(lon), String(lat)));
  $("gridEncodeOut").textContent =
    `DMS 度分秒     : ${dms.ok ? `${dms.lon_dms}, ${dms.lat_dms}` : "--"}\n` +
    `MGRS (1m 军用) : ${res.mgrs}\n` +
    `Plus Code (10) : ${res.olc_10}  |  (11): ${res.olc_11}\n` +
    `Geohash (7)    : ${res.geohash}  |  Maidenhead: ${res.maidenhead}\n` +
    `Web Tile XYZ   : z=${res.tile_z}, x=${res.tile_x}, y=${res.tile_y} (Quadkey: ${res.quadkey})\n` +
    `GCJ-02 / BD-09 : (${res.gcj02_lon.toFixed(6)}, ${res.gcj02_lat.toFixed(6)}) / (${res.bd09_lon.toFixed(6)}, ${res.bd09_lat.toFixed(6)})\n` +
    `智能推荐分带   : UTM=EPSG:${res.recommended_utm_epsg} | CGCS2000 3°=EPSG:${res.recommended_cgcs2000_epsg}`;

  const nb = res.geohash_neighbors;
  const order = [nb[7], nb[0], nb[1], nb[6], res.geohash, nb[2], nb[5], nb[4], nb[3]];
  const labels = ["NW ↖", "N ↑", "NE ↗", "W ←", "CENTER", "E →", "SW ↙", "S ↓", "SE ↘"];
  $("geohashGrid").innerHTML = order
    .map((h, i) => `<div class="neighbor-cell${i === 4 ? " center" : ""}" data-gh="${h}" title="点击跳转到 Geohash ${h} 中心">${labels[i]}<br>${h}</div>`)
    .join("");

  $("geohashGrid").querySelectorAll(".neighbor-cell").forEach((cell) => {
    cell.addEventListener("click", () => {
      const gh = cell.dataset.gh;
      const dec = parseRes(moonproj.grid_decode_json("geohash", gh));
      if (dec.ok) {
        $("gridLon").value = dec.lon.toFixed(6);
        $("gridLat").value = dec.lat.toFixed(6);
        $("gridDecodeKind").value = "geohash";
        $("gridDecodeCode").value = gh;
        $("gridDecodeOut").textContent = `→ 已跳转至 ${gh} (${dec.lon.toFixed(5)}°, ${dec.lat.toFixed(5)}°)`;
        runGridEncode();
      }
    });
  });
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

function runChinaTransform() {
  const mode = $("chinaMode").value;
  const lon = Number($("chinaLon").value);
  const lat = Number($("chinaLat").value);
  const res = parseRes(moonproj.china_transform_json(mode, lon, lat));
  if (!res.ok) {
    $("chinaOut").textContent = `❌ ${res.error}`;
    return;
  }
  $("chinaOut").textContent =
    `输出坐标 : (${res.lon.toFixed(7)}, ${res.lat.toFixed(7)})\n` +
    `椭球偏移 : ${res.offset_m.toFixed(2)} 米 (方位角 ${res.offset_azi_deg.toFixed(1)}°)  |  往返反算残差: ${res.roundtrip_err_deg.toExponential(2)}°`;
}
$("btnChinaRun").addEventListener("click", runChinaTransform);
$("chinaMode").addEventListener("change", runChinaTransform);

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
    `地平线可视性 : ${res.above_horizon ? "✅ 地平线以上（电磁波/光学直视通畅）" : "⛔ 地平线以下（受地球椭球曲率遮挡）"}`;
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
  $("pipeOut").textContent = `${inv ? "Inverse" : "Forward"} Output:\n  X = ${res.x.toFixed(6)}   Y = ${res.y.toFixed(6)}   Z = ${res.z.toFixed(6)}`;
}
$("btnPipeFwd").addEventListener("click", () => runPipeline(false));
$("btnPipeInv").addEventListener("click", () => runPipeline(true));

// ==================== TAB 3: GEODESIC ROUTES & GEOJSON ====================
const ROUTE_PRESETS = {
  "bj-ny": { idxA: 0, idxB: 17 },   // 北京 -> 纽约
  "bj-lon": { idxA: 0, idxB: 12 },  // 北京 -> 伦敦
  "sh-la": { a: [121.4737, 31.2304, "上海"], b: [-118.2437, 34.0522, "洛杉矶"] },
  "syd-scl": { a: [151.2093, -33.8688, "悉尼"], b: [-70.6693, -33.4489, "圣地亚哥"] },
};

function populateRouteCitySelects() {
  for (const sel of [$("routeCityA"), $("routeCityB")]) {
    MAJOR_CITIES.forEach((c, idx) => {
      const opt = document.createElement("option");
      opt.value = String(idx);
      opt.textContent = `${c.name} (${c.en})`;
      sel.appendChild(opt);
    });
    const customOpt = document.createElement("option");
    customOpt.value = "custom";
    customOpt.textContent = "📍 自定义选点";
    sel.appendChild(customOpt);
  }
  $("routeCityA").value = "0";  // 北京
  $("routeCityB").value = "17"; // 纽约
}
populateRouteCitySelects();

let routeLabelA = "北京";
let routeLabelB = "纽约";
let routeNextClickTarget = "A";
let lastRouteViewport = null;

$("routeCityA").addEventListener("change", () => {
  const v = $("routeCityA").value;
  if (v !== "custom") {
    const c = MAJOR_CITIES[Number(v)];
    $("routeLonA").value = c.lon;
    $("routeLatA").value = c.lat;
    routeLabelA = c.name;
    renderRoute();
  }
});
$("routeCityB").addEventListener("change", () => {
  const v = $("routeCityB").value;
  if (v !== "custom") {
    const c = MAJOR_CITIES[Number(v)];
    $("routeLonB").value = c.lon;
    $("routeLatB").value = c.lat;
    routeLabelB = c.name;
    renderRoute();
  }
});
for (const [id, side] of [["routeLonA", "A"], ["routeLatA", "A"], ["routeLonB", "B"], ["routeLatB", "B"]]) {
  $(id).addEventListener("input", () => {
    if (side === "A") { $("routeCityA").value = "custom"; routeLabelA = "起点 A"; }
    else { $("routeCityB").value = "custom"; routeLabelB = "终点 B"; }
    renderRoute();
  });
}

$("btnRouteSwap").addEventListener("click", () => {
  const tmpCity = $("routeCityA").value;
  const tmpLon = $("routeLonA").value;
  const tmpLat = $("routeLatA").value;
  const tmpLbl = routeLabelA;
  $("routeCityA").value = $("routeCityB").value;
  $("routeLonA").value = $("routeLonB").value;
  $("routeLatA").value = $("routeLatB").value;
  routeLabelA = routeLabelB;
  $("routeCityB").value = tmpCity;
  $("routeLonB").value = tmpLon;
  $("routeLatB").value = tmpLat;
  routeLabelB = tmpLbl;
  renderRoute();
});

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
  const lonA = Number($("routeLonA").value);
  const latA = Number($("routeLatA").value);
  const lonB = Number($("routeLonB").value);
  const latB = Number($("routeLatB").value);
  if (![lonA, latA, lonB, latB].every(Number.isFinite)) return;

  const routeRes = parseRes(moonproj.geodesic_route_json(lonA, latA, lonB, latB, 80));
  if (!routeRes.ok) return;

  $("rGeoKm").textContent = `${routeRes.geodesic_km.toFixed(2)} km`;
  $("rRhumbKm").textContent = `${routeRes.rhumb_km.toFixed(2)} km`;
  const pct = routeRes.rhumb_km > 1e-6 ? ((routeRes.saved_km / routeRes.rhumb_km) * 100).toFixed(1) : "0.0";
  $("rSavedKm").textContent = `${routeRes.saved_km.toFixed(1)} km (${pct}%)`;
  $("rAzi").textContent = `${routeRes.geodesic_azi1.toFixed(1)}° / ${routeRes.rhumb_azi.toFixed(1)}°`;

  const projMode = $("routeMapProj").value;
  const midIdx = Math.floor(routeRes.geodesic_path.length / 2);
  const midPt = routeRes.geodesic_path[midIdx] || [0, 30];

  let mapSpec, routeProjId, routeLon0 = 0, routeLat0 = 0;
  if (projMode === "laea_north") {
    routeProjId = "laea"; routeLon0 = 0; routeLat0 = 90;
    mapSpec = "+proj=laea +lat_0=90 +lon_0=0 +datum=WGS84 +units=m";
  } else if (projMode === "gnom_mid") {
    routeProjId = "gnom"; routeLon0 = Math.round(midPt[0]); routeLat0 = Math.round(midPt[1]);
    mapSpec = `+proj=gnom +lat_0=${routeLat0} +lon_0=${routeLon0} +datum=WGS84 +units=m`;
  } else if (projMode === "eqearth") {
    routeProjId = "eqearth"; routeLon0 = 0; routeLat0 = 0;
    mapSpec = "+proj=eqearth +lon_0=0 +datum=WGS84 +units=m";
  } else {
    routeProjId = "webmerc"; routeLon0 = 0; routeLat0 = 0;
    mapSpec = "+proj=merc +a=6378137 +b=6378137 +nadgrids=@null +units=m";
  }

  const canvas = $("routeCanvas");
  const { ctx, w, h } = setupCanvas(canvas, 400);
  const bg = ctx.createRadialGradient(w * 0.5, h * 0.5, 20, w * 0.5, h * 0.5, w * 0.65);
  bg.addColorStop(0, "#0f2342");
  bg.addColorStop(1, "#050b16");
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  const routePolys = preparePolygonsForProjection("countries", routeProjId, routeLon0, routeLat0);
  const countryLines = parseRes(moonproj.project_polylines_json(mapSpec, JSON.stringify(routePolys))).lines || [];
  const gratLines = parseRes(moonproj.project_polylines_json(mapSpec, GRAT_REG_JSON)).lines || [];
  const isAzimuthal = routeProjId === "laea" || routeProjId === "gnom";
  const geoSegs = isAzimuthal ? [routeRes.geodesic_path] : splitAntimeridian(routeRes.geodesic_path);
  const rhumbSegs = isAzimuthal ? [routeRes.rhumb_path] : splitAntimeridian(routeRes.rhumb_path);
  const geoLines = parseRes(moonproj.project_polylines_json(mapSpec, JSON.stringify(geoSegs))).lines || [];
  const rhumbLines = parseRes(moonproj.project_polylines_json(mapSpec, JSON.stringify(rhumbSegs))).lines || [];

  const bounds =
    routeProjId === "webmerc" ? [-2.01e7, -1.7e7, 2.01e7, 2.02e7] :
    routeProjId === "gnom" ? [-1.35e7, -9.2e6, 1.35e7, 9.2e6] :
    computeBounds([countryLines, gratLines, geoLines, rhumbLines]);
  const [minX, minY, maxX, maxY] = bounds;
  const padX = 20, padTop = 44, padBottom = 18;
  const scale = Math.min((w - padX * 2) / (maxX - minX), (h - padTop - padBottom) / (maxY - minY));
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const cx = w * 0.5, cy = padTop + (h - padTop - padBottom) * 0.5;
  const toScreen = (x, y) => [cx + (x - midX) * scale, cy - (y - midY) * scale];
  const fromScreen = (sx, sy) => [midX + (sx - cx) / scale, midY - (sy - cy) / scale];
  lastRouteViewport = { fromScreen, mapSpec };
  const maxJump = (maxX - minX) * scale * 0.38;

  if (!isAzimuthal) {
    const outlineJson = JSON.stringify(buildOceanOutline(0, routeProjId === "webmerc" ? 84.5 : 89.5));
    const outline = parseRes(moonproj.project_polylines_json(mapSpec, outlineJson)).lines || [];
    drawProjectedPolygons(ctx, outline, toScreen, "rgba(56,189,248,0.45)", "rgba(10, 28, 54, 0.85)", 1.3, w * 2);
  }

  drawProjectedLines(ctx, gratLines, toScreen, "rgba(148,163,184, 0.14)", 0.8, maxJump);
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
  for (const [lon, lat, lbl] of [[lonA, latA, routeLabelA], [lonB, latB, routeLabelB]]) {
    const p = parseRes(moonproj.transform_point_json("EPSG:4326", mapSpec, lon, lat));
    if (!p.ok || !Number.isFinite(p.x)) continue;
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
    ctx.strokeText(lbl, sx + 8, sy + 4);
    ctx.fillStyle = "#fff";
    ctx.fillText(lbl, sx + 8, sy + 4);
  }

  // Waypoint Scrubber Markers (Geodesic vs Rhumb)
  const prog = Number($("routeProgSlider").value);
  $("routeProgVal").textContent = `${prog}%`;
  const gPath = routeRes.geodesic_path;
  const rPath = routeRes.rhumb_path;
  const idx = Math.min(gPath.length - 1, Math.max(0, Math.round((prog / 100) * (gPath.length - 1))));
  const gWp = gPath[idx];
  const rWp = rPath[Math.min(rPath.length - 1, idx)];

  if (gWp && rWp) {
    const nextIdx = Math.min(gPath.length - 1, idx + 1);
    const prevIdx = Math.max(0, idx - 1);
    const segInv = parseRes(
      moonproj.geodesic_route_json(gPath[prevIdx][0], gPath[prevIdx][1], gPath[nextIdx][0], gPath[nextIdx][1], 2)
    );
    const instAzi = segInv.ok ? segInv.geodesic_azi1 : routeRes.geodesic_azi1;
    $("routeWaypointInfo").textContent =
      `测地航点 (${gWp[0].toFixed(2)}°, ${gWp[1].toFixed(2)}°) 瞬时航向 ${instAzi.toFixed(1)}°  |  ` +
      `恒向航点 (${rWp[0].toFixed(2)}°, ${rWp[1].toFixed(2)}°) 恒定航向 ${routeRes.rhumb_azi.toFixed(1)}°`;

    for (const [wp, color] of [[rWp, "#f59e0b"], [gWp, "#38bdf8"]]) {
      const p = parseRes(moonproj.transform_point_json("EPSG:4326", mapSpec, wp[0], wp[1]));
      if (!p.ok || !Number.isFinite(p.x)) continue;
      const [sx, sy] = toScreen(p.x, p.y);
      ctx.beginPath();
      ctx.arc(sx, sy, 6.2, 0, Math.PI * 2);
      ctx.fillStyle = color;
      ctx.fill();
      ctx.strokeStyle = "#ffffff";
      ctx.lineWidth = 2;
      ctx.stroke();
    }
  }
}

$("routeProgSlider").addEventListener("input", renderRoute);
$("routeMapProj").addEventListener("change", renderRoute);

document.querySelectorAll(".route-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    const p = ROUTE_PRESETS[btn.dataset.r];
    if (p.idxA !== undefined) {
      $("routeCityA").value = String(p.idxA);
      $("routeCityB").value = String(p.idxB);
      const ca = MAJOR_CITIES[p.idxA], cb = MAJOR_CITIES[p.idxB];
      $("routeLonA").value = ca.lon; $("routeLatA").value = ca.lat; routeLabelA = ca.name;
      $("routeLonB").value = cb.lon; $("routeLatB").value = cb.lat; routeLabelB = cb.name;
    } else {
      $("routeCityA").value = "custom";
      $("routeCityB").value = "custom";
      $("routeLonA").value = p.a[0]; $("routeLatA").value = p.a[1]; routeLabelA = p.a[2];
      $("routeLonB").value = p.b[0]; $("routeLatB").value = p.b[1]; routeLabelB = p.b[2];
    }
    renderRoute();
  });
});

$("routeCanvas").addEventListener("click", (e) => {
  if (!lastRouteViewport) return;
  const rect = $("routeCanvas").getBoundingClientRect();
  const [mx, my] = lastRouteViewport.fromScreen(e.clientX - rect.left, e.clientY - rect.top);
  const inv = parseRes(moonproj.transform_point_json(lastRouteViewport.mapSpec, "EPSG:4326", mx, my));
  if (!inv.ok || !Number.isFinite(inv.x) || !Number.isFinite(inv.y) || Math.abs(inv.y) > 90) return;
  const hit = findCountryAtLonLat(inv.x, inv.y);
  if (routeNextClickTarget === "A") {
    $("routeCityA").value = "custom";
    $("routeLonA").value = inv.x.toFixed(4);
    $("routeLatA").value = inv.y.toFixed(4);
    routeLabelA = hit ? `${hit.zh} A` : "起点 A";
    routeNextClickTarget = "B";
    $("routeClickHint").textContent = "🖱️ 已设起点 A · 下次点击地图设 [终点 B]";
  } else {
    $("routeCityB").value = "custom";
    $("routeLonB").value = inv.x.toFixed(4);
    $("routeLatB").value = inv.y.toFixed(4);
    routeLabelB = hit ? `${hit.zh} B` : "终点 B";
    routeNextClickTarget = "A";
    $("routeClickHint").textContent = "🖱️ 已设终点 B · 下次点击地图设 [起点 A]";
  }
  renderRoute();
});

// GeoJSON Reprojector + Area Distortion Auditor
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

  // Update Ellipsoidal vs Planar Area Distortion Audit Tiles
  const ellpsA = res.ellipsoidal_area_km2;
  const planarA = res.planar_area_km2;
  const errPct = res.area_distortion_pct;
  if (typeof ellpsA === "number" && ellpsA > 0) {
    $("gjEllpsArea").textContent = `${Math.round(ellpsA).toLocaleString()} km²`;
    if (typeof planarA === "number") {
      $("gjPlanarArea").textContent = `${Math.round(planarA).toLocaleString()} km²`;
      const sign = errPct >= 0 ? "+" : "";
      const absErr = Math.abs(errPct);
      $("gjAreaErr").textContent = `${sign}${errPct.toFixed(2)}%`;
      $("gjAreaErr").className = "v " + (absErr < 1.0 ? "emerald" : absErr < 15.0 ? "amber" : "rose");
    } else {
      $("gjPlanarArea").textContent = "地理经纬度";
      $("gjAreaErr").textContent = "--";
      $("gjAreaErr").className = "v";
    }
  } else {
    $("gjEllpsArea").textContent = "无多边形要素";
    $("gjPlanarArea").textContent = "--";
    $("gjAreaErr").textContent = "--";
    $("gjAreaErr").className = "v";
  }

  const polygons = [], openLines = [], points = [];
  extractGeoJsonDrawables(res.geojson, polygons, openLines, points);
  const allPts = polygons.concat(openLines, points.map((p) => [p]));
  const bounds = res.bbox || computeBounds([allPts]);

  const canvas = $("geojsonCanvas");
  const { ctx, w, h } = setupCanvas(canvas, 245);
  ctx.clearRect(0, 0, w, h);

  const [minX, minY, maxX, maxY] = bounds;
  const padX = 28, padTop = 44, padBottom = 18;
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
    ["WebMercator 球面圆柱 (EPSG:3857)", "EPSG:3857"],
    ["Equal Earth 现代椭球等面积 (EPSG:8857)", "EPSG:8857"],
    ["Robinson 折衷伪圆柱 (+proj=robin)", "+proj=robin +datum=WGS84 +units=m"],
    ["Europe LAEA 等面积方位 (EPSG:3035)", "EPSG:3035"],
    ["CONUS Albers 双标准纬线圆锥 (EPSG:5070)", "EPSG:5070"],
    ["Karney 六阶级数 UTM 50N (EPSG:32650)", "EPSG:32650"],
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
  $("bUtmPts").textContent = `${(results[5].ptsPerSec / 1e6).toFixed(2)}M pts/s`;
}
$("btnRunBench").addEventListener("click", runBrowserBenchmark);

// ==================== INITIALIZE ALL VIEWS ====================
renderStudio();
runWbTransform();
refreshEpsgList(116.3974, 39.9093);
runCrsConvert();
runGridEncode();
runChinaTransform();
runTopocentric();
runPipeline(false);
window.addEventListener("resize", () => {
  if (activeTab === "studio") renderStudio();
  if (activeTab === "routes") { renderRoute(); runGeoJson(); }
});
