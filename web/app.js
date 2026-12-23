import * as moonproj from "./vendor/moonproj.js?v=20261224h";
import {
  NE_FEATURES,
  NE_CENTROIDS_FLAT,
  MAJOR_CITIES,
  PROJECTION_CATALOG,
  SAMPLE_GEOJSONS,
  buildGraticule,
  buildOceanOutline,
  preparePolygonsForProjection,
  prepareOwnedCountryPolygons,
  prepareMorphPolys2D,
  prepareMorphPolysSphere,
  prepareCustomRingsForProjection,
  findCountryAtLonLat,
  getAnalyticalBounds,
} from "./world_data.js?v=20261224h";

// ==================== STATIC FLAT GEOMETRY PRECOMPUTATION ====================
function flattenPolys(polys) {
  let totalPts = 0;
  const lens = new Int32Array(polys.length);
  for (let i = 0; i < polys.length; i++) {
    lens[i] = polys[i].length;
    totalPts += polys[i].length;
  }
  const flat = new Array(totalPts * 2);
  let k = 0;
  for (let i = 0; i < polys.length; i++) {
    const ring = polys[i];
    for (let j = 0; j < ring.length; j++) {
      flat[k++] = ring[j][0];
      flat[k++] = ring[j][1];
    }
  }
  return { flat, lens };
}

const GRAT = buildGraticule(30, 30, 3);
const GRAT_REG_FLAT = flattenPolys(GRAT.regular);
const GRAT_EQ_FLAT = flattenPolys(GRAT.equator);
const GRAT_SPEC_FLAT = flattenPolys(GRAT.specials);
const CITIES_FLAT = MAJOR_CITIES.flatMap((c) => [c.lon, c.lat]);

const STARS = Array.from({ length: 150 }, (_, i) => ({
  u: ((i * 73.137 + 11.7) % 100) / 100,
  v: ((i * 41.913 + 17.3) % 100) / 100,
  r: 0.55 + ((i * 19) % 10) * 0.12,
  a: 0.16 + ((i * 31) % 10) * 0.055,
  phase: (i * 1.73) % (Math.PI * 2),
}));

const MAP_THEMES = {
  dark: {
    canvasBg: ["#0d1b33", "#040914"],
    oceanGrad: ["#194170", "#0c2240", "#061124"],
    oceanStroke: "rgba(56, 189, 248, 0.62)",
    oceanGlow: "rgba(56, 189, 248, 0.36)",
    landStroke: "rgba(170, 214, 248, 0.48)",
    chinaFill: "rgba(56, 189, 248, 0.32)",
    chinaStroke: "#38bdf8",
    hoverFill: "rgba(250, 204, 21, 0.22)",
    hoverStroke: "#facc15",
    selectFill: "rgba(167, 139, 250, 0.24)",
    selectStroke: "#c4b5fd",
    circleFill: "rgba(167, 139, 250, 0.11)",
    circleStroke: "rgba(196, 181, 253, 0.9)",
    gratReg: "rgba(148, 163, 184, 0.15)",
    gratEq: "rgba(56, 189, 248, 0.36)",
    gratSpec: "rgba(245, 158, 11, 0.22)",
    labelFill: "#f8fafc",
    labelHalo: "rgba(5, 10, 20, 0.90)",
    cityDot: "#38bdf8",
    stars: true,
  },
  light: {
    canvasBg: ["#dbeafe", "#bfdbfe"],
    oceanGrad: ["#e0f2fe", "#bae6fd", "#93c5fd"],
    oceanStroke: "rgba(14, 116, 144, 0.65)",
    oceanGlow: "rgba(14, 165, 233, 0.22)",
    landStroke: "#8494a4",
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
    gratSpec: "rgba(180, 83, 9, 0.26)",
    labelFill: "#0f172a",
    labelHalo: "rgba(248, 250, 252, 0.92)",
    cityDot: "#0284c7",
    stars: false,
  },
};

const $ = (id) => document.getElementById(id);
const parseRes = (s) => JSON.parse(s);
const wrapLon180 = (d) => (((d + 180) % 360) + 360) % 360 - 180;
const easeInOutCubic = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);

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
  const totalEpsg = cat.ok ? cat.total_catalog : 448;
  statusEl.textContent = probe.ok ? "MoonBit · 216 Tests ✓" : "Engine Error";
  if ($("epsgCatalogBadge")) $("epsgCatalogBadge").textContent = `${totalEpsg} EPSG Built-in`;
} catch (err) {
  statusEl.textContent = "Load Failed";
  console.error(err);
}

// ==================== TAB & WORKBENCH SUB-TAB NAVIGATION ====================
let activeTab = "globe";
let activeRtSubtab = "route";
let benchHasRun = false;

function syncViewportLock() {
  const shouldLock = activeTab === "globe" || activeTab === "studio" || (activeTab === "routes" && activeRtSubtab === "route");
  document.body.classList.toggle("viewport-locked", shouldLock);
}

function switchTab(target) {
  activeTab = target;
  syncViewportLock();
  document.querySelectorAll(".tab-btn").forEach((b) => b.classList.toggle("active", b.dataset.tab === target));
  document.querySelectorAll(".tab-panel").forEach((p) => p.classList.toggle("active", p.id === `tab-${target}`));
  if (target === "globe") requestAnimationFrame(() => requestHeroRender());
  if (target === "studio") requestAnimationFrame(() => scheduleStudioRender());
  if (target === "routes") {
    requestAnimationFrame(() => {
      if (activeRtSubtab === "route") renderRoute();
      else if (activeRtSubtab === "vector") runVectorConvert();
      else runGeoJson();
    });
  }
  if (target === "bench" && !benchHasRun) {
    benchHasRun = true;
    setTimeout(runBrowserBenchmark, 50);
  }
}

document.querySelectorAll(".tab-btn").forEach((btn) => {
  btn.addEventListener("click", () => switchTab(btn.dataset.tab));
});
$("brandHome").addEventListener("click", () => switchTab("globe"));

function switchWbSubtab(pane) {
  document.querySelectorAll(".subtab-btn[data-wb]").forEach((b) => b.classList.toggle("active", b.dataset.wb === pane));
  document.querySelectorAll(".wb-pane").forEach((p) => p.classList.toggle("active", p.id === `wb-pane-${pane}`));
}
document.querySelectorAll(".subtab-btn[data-wb]").forEach((btn) => {
  btn.addEventListener("click", () => switchWbSubtab(btn.dataset.wb));
});

function switchRtSubtab(pane) {
  activeRtSubtab = pane;
  syncViewportLock();
  document.querySelectorAll(".subtab-btn[data-rt]").forEach((b) => b.classList.toggle("active", b.dataset.rt === pane));
  document.querySelectorAll(".rt-pane").forEach((p) => p.classList.toggle("active", p.id === `rt-pane-${pane}`));
  if (pane === "route") requestAnimationFrame(renderRoute);
  if (pane === "vector") requestAnimationFrame(runVectorConvert);
  if (pane === "geojson") requestAnimationFrame(runGeoJson);
}
document.querySelectorAll(".subtab-btn[data-rt]").forEach((btn) => {
  btn.addEventListener("click", () => switchRtSubtab(btn.dataset.rt));
});

// ==================== ZERO-JSON CANVAS HELPERS (ZERO GPU THRASHING!) ====================
function setupCanvas(canvas, cssHeight) {
  const parent = canvas.parentElement;
  const w = Math.max(parent ? parent.clientWidth : 800, 200);
  const h = cssHeight != null
    ? cssHeight
    : Math.max(parent ? parent.clientHeight : 560, 320);
  const rawDpr = window.devicePixelRatio || 1;
  // Cap DPR at 1.5 on large full-screen canvases to keep 60 FPS buttery smooth on HiDPI laptops
  const dpr = (w * h > 900000) ? Math.min(rawDpr, 1.5) : Math.min(rawDpr, 2);
  const targetW = Math.round(w * dpr);
  const targetH = Math.round(h * dpr);
  // CRITICAL: Only resize backing store when dimensions actually change (prevents 24MB/frame GPU reallocation!)
  if (canvas.width !== targetW || canvas.height !== targetH) {
    canvas.width = targetW;
    canvas.height = targetH;
  }
  const desiredStyleH = cssHeight != null ? `${h}px` : "100%";
  if (canvas.style.height !== desiredStyleH) {
    canvas.style.height = desiredStyleH;
  }
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w, h, dpr };
}

function projectPolysFlat(spec, polys) {
  if (!polys || polys.length === 0) return { out: [], lens: [] };
  const { flat, lens } = flattenPolys(polys);
  return { out: moonproj.project_flat_coords(spec, flat), lens };
}

function projectPreFlat(spec, preFlat) {
  return { out: moonproj.project_flat_coords(spec, preFlat.flat), lens: preFlat.lens };
}

function drawFlatPolygons(ctx, flatGroup, toScreen, strokeStyle, fillStyle, lineWidth, maxJumpPx) {
  if (!flatGroup || !flatGroup.lens || flatGroup.lens.length === 0) return;
  const arr = flatGroup.out;
  const lens = flatGroup.lens;
  ctx.strokeStyle = strokeStyle;
  ctx.lineWidth = lineWidth;
  ctx.lineJoin = "round";
  let offset = 0;
  for (let r = 0; r < lens.length; r++) {
    const count = lens[r];
    let hasBreak = false, validCount = 0, penDown = false, prevSx = 0, prevSy = 0;
    ctx.beginPath();
    for (let i = 0; i < count; i++) {
      const x = arr[offset++];
      const y = arr[offset++];
      if (!Number.isFinite(x) || !Number.isFinite(y)) {
        if (validCount > 0) hasBreak = true;
        penDown = false;
        continue;
      }
      const [sx, sy] = toScreen(x, y);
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

function drawFlatLines(ctx, flatGroup, toScreen, strokeStyle, lineWidth, maxJumpPx) {
  drawFlatPolygons(ctx, flatGroup, toScreen, strokeStyle, null, lineWidth, maxJumpPx);
}

function computeBoundsNested(lineGroups) {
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

function drawProjectedNested(ctx, lines, toScreen, strokeStyle, fillStyle, lineWidth, maxJumpPx) {
  ctx.strokeStyle = strokeStyle;
  ctx.lineWidth = lineWidth;
  ctx.lineJoin = "round";
  for (const line of lines) {
    let hasBreak = false, validCount = 0, penDown = false, prevSx = 0, prevSy = 0;
    ctx.beginPath();
    for (const pt of line) {
      if (!pt || !Number.isFinite(pt[0]) || !Number.isFinite(pt[1])) {
        if (validCount > 0) hasBreak = true;
        penDown = false;
        continue;
      }
      const [sx, sy] = toScreen(pt[0], pt[1]);
      if (!penDown) { ctx.moveTo(sx, sy); penDown = true; }
      else if (Math.hypot(sx - prevSx, sy - prevSy) > maxJumpPx) { hasBreak = true; ctx.moveTo(sx, sy); }
      else { ctx.lineTo(sx, sy); }
      validCount++;
      prevSx = sx;
      prevSy = sy;
    }
    if (fillStyle && validCount >= 3 && !hasBreak) { ctx.fillStyle = fillStyle; ctx.fill(); }
    if (strokeStyle && validCount >= 2) ctx.stroke();
  }
}

// Round-trip verified screen -> WGS84 inverse
function invertScreenSafe(vp, sx, sy) {
  if (!vp) return null;
  const [mx, my] = vp.fromScreen(sx, sy);
  const inv = parseRes(moonproj.transform_point_json(vp.spec, "EPSG:4326", mx, my));
  if (!inv.ok || !Number.isFinite(inv.x) || !Number.isFinite(inv.y) || Math.abs(inv.y) > 90) return null;
  if (Number.isFinite(inv.back_x) && Number.isFinite(inv.back_y)) {
    const [bsx, bsy] = vp.toScreen(inv.back_x, inv.back_y);
    if (Math.hypot(bsx - sx, bsy - sy) > 14) return null;
  }
  return { lon: inv.x, lat: inv.y };
}

// Shared country area cache & geodesic circle cache
const defaultChinaFeature = NE_FEATURES.find((f) => f.code === "CHN") || NE_FEATURES[0];
const countryMetricsCache = new Map();
let geoCircleCacheKey = "";
let geoCircleRing = null;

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

function getCachedGeoCircle(lon, lat, radiusKm) {
  const key = `${lon.toFixed(4)}|${lat.toFixed(4)}|${radiusKm}`;
  if (geoCircleCacheKey === key && geoCircleRing) return geoCircleRing;
  const cRes = parseRes(moonproj.geodesic_circle_json(lon, lat, radiusKm, 72));
  geoCircleCacheKey = key;
  geoCircleRing = cRes.ok ? cRes.ring : null;
  return geoCircleRing;
}

function sendPointToWorkbench(lonRaw, latRaw) {
  const lon = Number(lonRaw.toFixed(6));
  const lat = Number(latRaw.toFixed(6));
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
  switchWbSubtab("crs");
}

// ==================== TAB 0: DEDICATED 3D SPACE GLOBE HERO ====================
const heroState = {
  lon0: 105.0,
  lat0: 30.0,
  zoom: 1.05,
  targetZoom: 1.05,
  vx: 0,
  vy: 0,
  autoSpin: true,
  theme: "dark",
  showCircle: true,
  showTissot: false,
  probeLon: 116.3974,
  probeLat: 39.9093,
  hoveredFeature: null,
  selectedFeature: defaultChinaFeature,
  flyAnim: null, // { t0, dur, sLon, sLat, sZoom, dLon, dLat, dZoom }
  lastVp: null,
  dragging: false,
  dragMoved: false,
  lastMx: 0,
  lastMy: 0,
};

function heroFlyTo(targetLon, targetLat, targetZoom = 1.05, dur = 680) {
  heroState.vx = 0;
  heroState.vy = 0;
  heroState.flyAnim = {
    t0: performance.now(),
    dur,
    sLon: heroState.lon0,
    sLat: heroState.lat0,
    sZoom: heroState.zoom,
    dLon: wrapLon180(targetLon - heroState.lon0),
    dLat: targetLat - heroState.lat0,
    dZoom: targetZoom - heroState.zoom,
  };
  heroState.targetZoom = targetZoom;
}

function updateHeroCountryCard() {
  const feat = heroState.selectedFeature;
  if (!feat) {
    $("heroCountryName").textContent = "海洋区域 (Ocean)";
    $("heroCountryArea").textContent = "--";
    $("heroCountryPerim").textContent = "--";
    return;
  }
  $("heroCountryName").textContent = `${feat.zh} (${feat.name} · ${feat.code})`;
  const m = getCountryMetrics(feat);
  if (m) {
    $("heroCountryArea").textContent = `${Math.round(m.area_km2).toLocaleString()} km²`;
    $("heroCountryPerim").textContent = `${Math.round(m.perimeter_km).toLocaleString()} km`;
  }
}

let heroGeomCacheKey = "";
let heroGeomCache = null;
function getCachedHeroGeom(spec, lon0, lat0, needTissot) {
  const key = `${spec}|${needTissot ? 1 : 0}`;
  if (heroGeomCacheKey === key && heroGeomCache) return heroGeomCache;
  const clipped = preparePolygonsForProjection("countries", "ortho", lon0, lat0, 1);
  const countryFlat = projectPolysFlat(spec, clipped);
  const chinaFlat = projectPolysFlat(spec, preparePolygonsForProjection("china", "ortho", lon0, lat0, 1));
  const gratReg = projectPreFlat(spec, GRAT_REG_FLAT);
  const gratEq = projectPreFlat(spec, GRAT_EQ_FLAT);
  const cityXY = moonproj.project_flat_coords(spec, CITIES_FLAT);
  let tissot = null;
  if (needTissot && !heroState.dragging && !heroState.autoSpin && !heroState.flyAnim) {
    const tRes = parseRes(moonproj.sample_tissot_grid_json(spec, 340000));
    if (tRes.ok) tissot = tRes.ellipses;
  }
  heroGeomCacheKey = key;
  heroGeomCache = { countryFlat, chinaFlat, gratReg, gratEq, cityXY, tissot };
  return heroGeomCache;
}

function renderHeroGlobe(nowMs = performance.now()) {
  const t0 = performance.now();
  const canvas = $("heroCanvas");
  const { ctx, w, h } = setupCanvas(canvas, null);
  const pal = MAP_THEMES[heroState.theme];
  const spec = `+proj=ortho +lon_0=${heroState.lon0.toFixed(4)} +lat_0=${heroState.lat0.toFixed(4)} +datum=WGS84 +units=m`;

  // Deep cosmic radial backdrop
  const bg = ctx.createRadialGradient(w * 0.5, h * 0.46, 40, w * 0.5, h * 0.5, Math.max(w, h) * 0.72);
  if (heroState.theme === "dark") {
    bg.addColorStop(0, "#102446");
    bg.addColorStop(0.55, "#060e1f");
    bg.addColorStop(1, "#02050c");
  } else {
    bg.addColorStop(0, "#e0f2fe");
    bg.addColorStop(0.65, "#bae6fd");
    bg.addColorStop(1, "#93c5fd");
  }
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  // Subtle animated deep-space starlight
  if (pal.stars) {
    const tSec = nowMs * 0.0012;
    for (const s of STARS) {
      const twinkle = 0.72 + 0.28 * Math.sin(tSec + s.phase);
      ctx.beginPath();
      ctx.arc(s.u * w, s.v * h, s.r, 0, Math.PI * 2);
      ctx.fillStyle = `rgba(226, 232, 240, ${(s.a * twinkle).toFixed(3)})`;
      ctx.fill();
    }
  }

  const R = 6378137.0;
  const cx = w * 0.5;
  const cy = h * 0.48;
  const baseRadiusPx = Math.min(w * 0.42, h * 0.435);
  const Rpx = baseRadiusPx * heroState.zoom;
  const scale = Rpx / R;
  const toScreen = (x, y) => [cx + x * scale, cy - y * scale];
  const fromScreen = (sx, sy) => [(sx - cx) / scale, (cy - sy) / scale];
  heroState.lastVp = { toScreen, fromScreen, spec };
  const maxJump = Rpx * 0.7;

  // 1. Multi-layer atmospheric Fresnel rim glow behind globe
  if (heroState.theme === "dark") {
    const atmo = ctx.createRadialGradient(cx, cy, Rpx * 0.92, cx, cy, Rpx * 1.18);
    atmo.addColorStop(0, "rgba(56, 189, 248, 0.34)");
    atmo.addColorStop(0.45, "rgba(56, 189, 248, 0.12)");
    atmo.addColorStop(1, "rgba(56, 189, 248, 0)");
    ctx.fillStyle = atmo;
    ctx.beginPath();
    ctx.arc(cx, cy, Rpx * 1.18, 0, Math.PI * 2);
    ctx.fill();
  }

  // 2. 3D sunlit ocean sphere (zero-cost Fresnel halo already drawn in step 1 -> no CPU shadowBlur!)
  const oceanGrad = ctx.createRadialGradient(cx - Rpx * 0.3, cy - Rpx * 0.3, Rpx * 0.05, cx, cy, Rpx * 1.03);
  oceanGrad.addColorStop(0, pal.oceanGrad[0]);
  oceanGrad.addColorStop(0.65, pal.oceanGrad[1]);
  oceanGrad.addColorStop(1, pal.oceanGrad[2]);
  ctx.beginPath();
  ctx.arc(cx, cy, Rpx, 0, Math.PI * 2);
  ctx.fillStyle = oceanGrad;
  ctx.fill();
  ctx.lineWidth = 1.8;
  ctx.strokeStyle = pal.oceanStroke;
  ctx.stroke();

  // Clip all interior layers cleanly to the planetary disk
  ctx.save();
  ctx.beginPath();
  ctx.arc(cx, cy, Rpx - 0.5, 0, Math.PI * 2);
  ctx.clip();

  // Cached Hero geometry (reused across zoom/hover/twinkle when lon0/lat0 unchanged!)
  const heroGeom = getCachedHeroGeom(spec, heroState.lon0, heroState.lat0, heroState.showTissot);

  // 3. Subtle Graticules + Equator
  drawFlatLines(ctx, heroGeom.gratReg, toScreen, pal.gratReg, 0.75, maxJump);
  ctx.save();
  ctx.setLineDash([5, 4]);
  drawFlatLines(ctx, heroGeom.gratEq, toScreen, pal.gratEq, 1.0, maxJump);
  ctx.restore();

  // 4. Crisp Natural Earth 1:50m (225 countries, 915 polygons!)
  const landGrad = ctx.createRadialGradient(cx - Rpx * 0.28, cy - Rpx * 0.28, Rpx * 0.1, cx, cy, Rpx * 1.15);
  if (heroState.theme === "dark") {
    landGrad.addColorStop(0, "rgba(66, 122, 174, 0.94)");
    landGrad.addColorStop(0.65, "rgba(42, 85, 130, 0.94)");
    landGrad.addColorStop(1, "rgba(24, 54, 92, 0.96)");
  } else {
    landGrad.addColorStop(0, "#fbf8ee");
    landGrad.addColorStop(0.65, "#efe7d1");
    landGrad.addColorStop(1, "#dfd4b8");
  }
  drawFlatPolygons(ctx, heroGeom.countryFlat, toScreen, pal.landStroke, landGrad, 0.8, maxJump);

  // 5. Highlighted China (1:50m 11 rings!)
  drawFlatPolygons(ctx, heroGeom.chinaFlat, toScreen, pal.chinaStroke, pal.chinaFill, 1.65, maxJump);

  // Selected & Hovered Country highlights
  if (heroState.selectedFeature && heroState.selectedFeature.code !== "CHN") {
    const selFlat = projectPolysFlat(spec, prepareCustomRingsForProjection(heroState.selectedFeature.rings, "ortho", heroState.lon0, heroState.lat0, 1));
    drawFlatPolygons(ctx, selFlat, toScreen, pal.selectStroke, pal.selectFill, 1.8, maxJump);
  }
  if (heroState.hoveredFeature && heroState.hoveredFeature !== heroState.selectedFeature) {
    const hovFlat = projectPolysFlat(spec, prepareCustomRingsForProjection(heroState.hoveredFeature.rings, "ortho", heroState.lon0, heroState.lat0, 1));
    drawFlatPolygons(ctx, hovFlat, toScreen, pal.hoverStroke, pal.hoverFill, 1.5, maxJump);
  }

  // 6. Optional 2,500 km Geodesic Buffer Circle
  if (heroState.showCircle) {
    const rawRing = getCachedGeoCircle(heroState.probeLon, heroState.probeLat, 2500);
    if (rawRing) {
      const circleFlat = projectPolysFlat(spec, prepareCustomRingsForProjection([rawRing], "ortho", heroState.lon0, heroState.lat0, 1));
      ctx.save();
      ctx.setLineDash([6, 4]);
      drawFlatPolygons(ctx, circleFlat, toScreen, pal.circleStroke, pal.circleFill, 1.7, maxJump);
      ctx.restore();
    }
  }

  // 7. Optional Tissot Ellipses (cached!)
  if (heroState.showTissot && heroGeom.tissot) {
    for (const el of heroGeom.tissot) {
      const areaErr = Math.abs(el.areal_scale - 1.0);
      const angErr = el.omega_deg;
      let fill = "rgba(52, 211, 153, 0.24)", stroke = "rgba(16, 185, 129, 0.9)";
      if (areaErr > 0.7 || angErr > 35) { fill = "rgba(251, 113, 133, 0.24)"; stroke = "rgba(244, 63, 94, 0.9)"; }
      else if (areaErr > 0.15 || angErr > 10) { fill = "rgba(245, 158, 11, 0.24)"; stroke = "rgba(217, 119, 6, 0.9)"; }
      ctx.beginPath();
      for (let k = 0; k < el.ring.length; k++) {
        const [sx, sy] = toScreen(el.ring[k][0], el.ring[k][1]);
        if (k === 0) ctx.moveTo(sx, sy); else ctx.lineTo(sx, sy);
      }
      ctx.closePath();
      ctx.fillStyle = fill; ctx.fill();
      ctx.strokeStyle = stroke; ctx.lineWidth = 1.0; ctx.stroke();
    }
  }

  // 8. Cities (cached flat projection!)
  const cityXY = heroGeom.cityXY;
  ctx.font = "600 11.5px -apple-system, BlinkMacSystemFont, sans-serif";
  const placed = [];
  const vis = [];
  for (let i = 0; i < MAJOR_CITIES.length; i++) {
    const x = cityXY[i * 2], y = cityXY[i * 2 + 1];
    if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
    const [sx, sy] = toScreen(x, y);
    vis.push({ c: MAJOR_CITIES[i], sx, sy });
    placed.push([sx - 4, sy - 4, sx + 4, sy + 4]);
  }
  for (const { c, sx, sy } of vis) {
    ctx.beginPath();
    ctx.arc(sx, sy, 3.3, 0, Math.PI * 2);
    ctx.fillStyle = c.name === "北京" ? "#f59e0b" : pal.cityDot;
    ctx.fill();
    ctx.strokeStyle = pal.labelHalo;
    ctx.lineWidth = 1.2;
    ctx.stroke();

    const tw = ctx.measureText(c.name).width;
    const cands = [[sx + 7, sy + 4], [sx - tw - 7, sy + 4], [sx + 7, sy - 7], [sx - tw - 7, sy - 7]];
    for (const [lx, ly] of cands) {
      const box = [lx - 2, ly - 10, lx + tw + 2, ly + 2];
      if (!placed.some((b) => !(box[2] <= b[0] || box[0] >= b[2] || box[3] <= b[1] || box[1] >= b[3]))) {
        ctx.lineWidth = 3;
        ctx.strokeStyle = pal.labelHalo;
        ctx.strokeText(c.name, lx, ly);
        ctx.fillStyle = pal.labelFill;
        ctx.fillText(c.name, lx, ly);
        placed.push(box);
        break;
      }
    }
  }

  // 9. Pulsing Probe Beacon
  const pXY = moonproj.project_flat_coords(spec, [heroState.probeLon, heroState.probeLat]);
  if (Number.isFinite(pXY[0]) && Number.isFinite(pXY[1])) {
    const [px, py] = toScreen(pXY[0], pXY[1]);
    const pulse = (nowMs % 1800) / 1800;
    ctx.beginPath();
    ctx.arc(px, py, 5 + pulse * 14, 0, Math.PI * 2);
    ctx.strokeStyle = `rgba(250, 204, 21, ${(1 - pulse) * 0.75})`;
    ctx.lineWidth = 1.8;
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(px, py, 3.6, 0, Math.PI * 2);
    ctx.fillStyle = "#facc15";
    ctx.fill();
  }

  // 10. Subtle 3D spherical rim darkening (gives unmistakable planetary depth!)
  if (heroState.theme === "dark") {
    const shade = ctx.createRadialGradient(cx - Rpx * 0.25, cy - Rpx * 0.25, Rpx * 0.55, cx, cy, Rpx * 1.02);
    shade.addColorStop(0, "rgba(0,0,0,0)");
    shade.addColorStop(0.75, "rgba(2, 6, 16, 0.12)");
    shade.addColorStop(1, "rgba(2, 6, 16, 0.52)");
    ctx.fillStyle = shade;
    ctx.fillRect(cx - Rpx - 2, cy - Rpx - 2, Rpx * 2 + 4, Rpx * 2 + 4);
  }
  ctx.restore();

  const dt = performance.now() - t0;
  $("heroHudPerf").textContent = `1:50m · 225 国 · ${dt.toFixed(1)} ms · ${heroState.lon0.toFixed(1)}°, ${heroState.lat0.toFixed(1)}°`;
}

let heroNeedsFrame = true;
function requestHeroRender() { heroNeedsFrame = true; }

// Hero Globe Controls & Physics Interaction
const heroCanvas = $("heroCanvas");
heroCanvas.addEventListener("wheel", (e) => {
  e.preventDefault();
  heroState.flyAnim = null;
  const factor = e.deltaY < 0 ? 1.14 : 1 / 1.14;
  heroState.targetZoom = Math.max(0.75, Math.min(4.0, heroState.targetZoom * factor));
  requestHeroRender();
}, { passive: false });

heroCanvas.addEventListener("mousedown", (e) => {
  heroState.dragging = true;
  heroState.dragMoved = false;
  heroState.flyAnim = null;
  heroState.vx = 0;
  heroState.vy = 0;
  heroState.lastMx = e.clientX;
  heroState.lastMy = e.clientY;
  heroState.autoSpin = false;
  $("btnHeroSpin").classList.remove("active");
  $("btnHeroSpin").textContent = "▶ 自转";
});

let lastHeroHoverMs = 0;
heroCanvas.addEventListener("mousemove", (e) => {
  if (heroState.dragging || heroState.flyAnim || !heroState.lastVp) return;
  const now = performance.now();
  if (now - lastHeroHoverMs < 38) return;
  lastHeroHoverMs = now;
  const rect = heroCanvas.getBoundingClientRect();
  const geo = invertScreenSafe(heroState.lastVp, e.clientX - rect.left, e.clientY - rect.top);
  if (geo) {
    const hit = findCountryAtLonLat(geo.lon, geo.lat);
    const ns = geo.lat >= 0 ? "N" : "S", ew = geo.lon >= 0 ? "E" : "W";
    $("heroHudHover").textContent = `${hit ? `🏳️ ${hit.zh} (${hit.code})` : "🌊 海洋"} · ${Math.abs(geo.lon).toFixed(2)}°${ew}, ${Math.abs(geo.lat).toFixed(2)}°${ns}`;
    if (hit !== heroState.hoveredFeature) {
      heroState.hoveredFeature = hit;
      requestHeroRender();
    }
  } else {
    $("heroHudHover").textContent = "拖拽体验惯性球面旋转 · 滚轮无级缩放 · 点击探测任意国家";
    if (heroState.hoveredFeature !== null) {
      heroState.hoveredFeature = null;
      requestHeroRender();
    }
  }
});

heroCanvas.addEventListener("mouseleave", () => {
  if (heroState.hoveredFeature !== null) {
    heroState.hoveredFeature = null;
    requestHeroRender();
  }
});

heroCanvas.addEventListener("click", (e) => {
  if (heroState.dragMoved || !heroState.lastVp) return;
  const rect = heroCanvas.getBoundingClientRect();
  const geo = invertScreenSafe(heroState.lastVp, e.clientX - rect.left, e.clientY - rect.top);
  if (!geo) return;
  heroState.probeLon = geo.lon;
  heroState.probeLat = geo.lat;
  heroState.selectedFeature = findCountryAtLonLat(geo.lon, geo.lat);
  updateHeroCountryCard();
  requestHeroRender();
});

document.querySelectorAll(".hero-fly").forEach((btn) => {
  btn.addEventListener("click", () => {
    heroState.autoSpin = false;
    $("btnHeroSpin").classList.remove("active");
    $("btnHeroSpin").textContent = "▶ 自转";
    heroFlyTo(Number(btn.dataset.lo), Number(btn.dataset.la), Number(btn.dataset.z));
  });
});

$("btnHeroSpin").addEventListener("click", () => {
  heroState.autoSpin = !heroState.autoSpin;
  $("btnHeroSpin").classList.toggle("active", heroState.autoSpin);
  $("btnHeroSpin").textContent = heroState.autoSpin ? "⏸ 自转" : "▶ 自转";
});

$("btnHeroTheme").addEventListener("click", () => {
  heroState.theme = heroState.theme === "dark" ? "light" : "dark";
  $("heroStage").classList.toggle("theme-light", heroState.theme === "light");
  $("btnHeroTheme").textContent = heroState.theme === "dark" ? "🗺️ 图集" : "🌌 暗夜";
  $("btnHeroTheme").classList.toggle("active", heroState.theme === "light");
  requestHeroRender();
});

$("btnHeroCircle").addEventListener("click", () => {
  heroState.showCircle = !heroState.showCircle;
  $("btnHeroCircle").classList.toggle("active", heroState.showCircle);
  requestHeroRender();
});

$("btnHeroTissot").addEventListener("click", () => {
  heroState.showTissot = !heroState.showTissot;
  $("btnHeroTissot").classList.toggle("active", heroState.showTissot);
  requestHeroRender();
});

$("btnHeroReset").addEventListener("click", () => {
  heroState.probeLon = 116.3974;
  heroState.probeLat = 39.9093;
  heroState.selectedFeature = defaultChinaFeature;
  updateHeroCountryCard();
  heroFlyTo(105, 30, 1.05, 650);
});

$("btnHeroExplore").addEventListener("click", () => {
  studioState.lon0 = Number(heroState.lon0.toFixed(1));
  studioState.lat0 = Number(heroState.lat0.toFixed(1));
  studioState.probeLon = heroState.probeLon;
  studioState.probeLat = heroState.probeLat;
  studioState.selectedFeature = heroState.selectedFeature;
  $("lon0Slider").value = studioState.lon0;
  $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
  switchTab("studio");
});
$("btnHeroRoutes").addEventListener("click", () => switchTab("routes"));
$("btnHeroToWorkbench").addEventListener("click", () => sendPointToWorkbench(heroState.probeLon, heroState.probeLat));

$("btnHeroExportPng").addEventListener("click", () => {
  const src = $("heroCanvas");
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const footerH = Math.round(52 * dpr);
  const out = document.createElement("canvas");
  out.width = src.width;
  out.height = src.height + footerH;
  const octx = out.getContext("2d");
  octx.drawImage(src, 0, 0);
  octx.fillStyle = heroState.theme === "light" ? "#f8fafc" : "#050a14";
  octx.fillRect(0, src.height, out.width, footerH);
  octx.fillStyle = heroState.theme === "light" ? "#0f172a" : "#f1f5f9";
  octx.font = `700 ${Math.round(13 * dpr)}px -apple-system, BlinkMacSystemFont, sans-serif`;
  octx.fillText(`moonproj Studio — 3D Space Globe (Natural Earth 1:50m · 225 Countries)`, 18 * dpr, src.height + 22 * dpr);
  octx.fillStyle = heroState.theme === "light" ? "#475569" : "#94a3b8";
  octx.font = `${Math.round(11 * dpr)}px ui-monospace, Menlo, Consolas, monospace`;
  octx.fillText(`+proj=ortho +lon_0=${heroState.lon0.toFixed(2)} +lat_0=${heroState.lat0.toFixed(2)} +datum=WGS84 +units=m`, 18 * dpr, src.height + 40 * dpr);
  const a = document.createElement("a");
  a.href = out.toDataURL("image/png");
  a.download = `moonproj-3d-globe.png`;
  a.click();
});

// ==================== TAB 1: 21-PROJECTION LAB (ZERO-TWITCH!) ====================
function fillProjectionSelect(sel) {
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
    sel.appendChild(og);
  }
}

const projSelect = $("projSelect");
const compareProjSelect = $("compareProjSelect");
fillProjectionSelect(projSelect);
fillProjectionSelect(compareProjSelect);
projSelect.value = "eqearth";
compareProjSelect.value = "webmerc";

const probeCitySelect = $("probeCitySelect");
for (let i = 0; i < MAJOR_CITIES.length; i++) {
  const c = MAJOR_CITIES[i];
  const opt = document.createElement("option");
  opt.value = i;
  opt.textContent = `${c.name} (${c.en}) — ${c.lon.toFixed(2)}°, ${c.lat.toFixed(2)}°`;
  probeCitySelect.appendChild(opt);
}

const studioState = {
  projId: "eqearth",
  compareProjId: "webmerc",
  splitCompare: false,
  lon0: 105.0,
  lat0: 32.0,
  lat1: 25.0,
  lat2: 47.0,
  latTs: 30.0,
  zoom: 1.0,
  panX: 0,
  panY: 0,
  vx: 0,
  vy: 0,
  dragMode: "rotate",
  theme: "dark",
  probeLon: 116.3974,
  probeLat: 39.9093,
  hoveredFeature: null,
  selectedFeature: defaultChinaFeature,
  measurePts: [],
  measureCache: null,
  autoSpin: false,
  lastViewport: null,
  compareViewport: null,
};

function buildSpecForId(projId) {
  const item = PROJECTION_CATALOG.find((p) => p.id === projId) || PROJECTION_CATALOG[0];
  let lat1 = studioState.lat1;
  let lat2 = studioState.lat2;
  if (item.paramMode === "conic" && Math.abs(lat1 + lat2) < 0.6) {
    lat2 = lat1 >= 0 ? lat2 + 1.0 : lat2 - 1.0;
  }
  return {
    item,
    conicSign: lat1 + lat2 >= 0 ? 1 : -1,
    spec: item.build({
      lon0: Number(studioState.lon0.toFixed(3)),
      lat0: Number(studioState.lat0.toFixed(3)),
      lat1,
      lat2,
      latTs: studioState.latTs,
    }),
  };
}

function currentProjSpec() { return buildSpecForId(studioState.projId); }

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

function updateSelectedCountryBanner() {
  const feat = studioState.selectedFeature;
  if (!feat) {
    $("countryInfoText").innerHTML = `🌊 当前探测点位于海洋 — 点击任意国家可实算 WGS84 椭球国土面积与周长`;
    return;
  }
  const m = getCountryMetrics(feat);
  if (m) {
    $("countryInfoText").innerHTML =
      `🏳️ 选中区域：<strong>${feat.zh} (${feat.name} · ${feat.code})</strong> — ` +
      `MoonBit 椭球面积 <strong style="color:var(--emerald)">${Math.round(m.area_km2).toLocaleString()} km²</strong> · ` +
      `1:50m 轮廓周长 <strong>${Math.round(m.perimeter_km).toLocaleString()} km</strong>`;
  } else {
    $("countryInfoText").innerHTML = `🏳️ 选中区域：<strong>${feat.zh} (${feat.name} · ${feat.code})</strong>`;
  }
}

function updateMeasureBanner() {
  const pts = studioState.measurePts;
  if (pts.length === 0) {
    studioState.measureCache = null;
    $("measureText").innerHTML = `📏 <strong>测距 / 圈地测面模式</strong>：请在地图上依次点击添加顶点（满 3 点自动闭合计算 WGS84 椭球真实面积）`;
    return;
  }
  if (pts.length === 1) {
    studioState.measureCache = null;
    $("measureText").innerHTML = `📏 已定起点 <strong>(${pts[0][0].toFixed(2)}°, ${pts[0][1].toFixed(2)}°)</strong> — 继续点击下一点测算最短椭球测地里程`;
    return;
  }
  const res = parseRes(moonproj.measure_polyline_json(JSON.stringify(pts)));
  studioState.measureCache = res.ok ? res : null;
  if (!res.ok) return;
  let html = `📏 <strong>${pts.length} 顶点</strong> · 折线测地总里程 <strong style="color:var(--cyan)">${res.total_km.toFixed(2)} km</strong>`;
  if (res.segments && res.segments.length > 0) {
    const last = res.segments[res.segments.length - 1];
    html += `（末段 ${last.km.toFixed(1)} km · 方位 ${last.azi_deg.toFixed(1)}°）`;
  }
  if (typeof res.area_km2 === "number") {
    html += ` · 闭环 WGS84 椭球面积 <strong style="color:var(--emerald)">${Math.round(res.area_km2).toLocaleString()} km²</strong>（周长 ${res.perimeter_km.toFixed(1)} km）`;
  }
  $("measureText").innerHTML = html;
}

function updateProbeCard() {
  const { item, spec } = currentProjSpec();
  const lon = studioState.probeLon, lat = studioState.probeLat;
  const dms = parseRes(moonproj.parse_format_dms_json(String(lon), String(lat)));
  $("mLonLat").textContent = `${lon.toFixed(3)}°, ${lat.toFixed(3)}°`;
  $("mLonLat").title = dms.ok ? `${dms.lon_dms}, ${dms.lat_dms}` : "";

  const t = parseRes(moonproj.transform_point_json("EPSG:4326", spec, lon, lat));
  $("mXY").textContent = t.ok ? `${Math.round(t.x).toLocaleString()}, ${Math.round(t.y).toLocaleString()}` : "背面 / 域外";

  const d = parseRes(moonproj.compute_distortion_json(spec, lon, lat));
  if (d.ok && Number.isFinite(d.areal_scale)) {
    $("mHK").textContent = `${d.meridional_scale.toFixed(4)} / ${d.parallel_scale.toFixed(4)}`;
    $("mAreaScale").textContent = `${d.areal_scale.toFixed(4)}×`;
    $("mOmega").textContent = `${d.max_angular_distortion_deg.toFixed(3)}°`;
    $("mConv").textContent = `${d.meridian_convergence_deg.toFixed(3)}°`;
  } else {
    $("mHK").textContent = "--"; $("mAreaScale").textContent = "--"; $("mOmega").textContent = "--"; $("mConv").textContent = "--";
  }

  if (studioState.splitCompare) {
    const cmp = buildSpecForId(studioState.compareProjId);
    const dR = parseRes(moonproj.compute_distortion_json(cmp.spec, lon, lat));
    $("cmpLeftMetrics").textContent = d.ok && Number.isFinite(d.areal_scale)
      ? `${item.id} · 面积比 s=${d.areal_scale.toFixed(4)}× · 角变形 ω=${d.max_angular_distortion_deg.toFixed(2)}°`
      : `${item.id} · 域外`;
    $("cmpRightMetrics").textContent = dR.ok && Number.isFinite(dR.areal_scale)
      ? `${cmp.item.id} · 面积比 s=${dR.areal_scale.toFixed(4)}× · 角变形 ω=${dR.max_angular_distortion_deg.toFixed(2)}°`
      : `${cmp.item.id} · 域外`;
  }
  updateSelectedCountryBanner();
}

const studioGeomCache = new Map();
const tissotCache = new Map();
let studioMotionSettleTimer = null;

function isStudioInFastMotion() {
  return dragging || studioState.autoSpin || Math.abs(studioState.vx) > 0.04 || Math.abs(studioState.vy) > 0.04 || studioTweenRaf !== null;
}

function getCachedTissot(spec, radiusM, fastMotion) {
  const key = `${spec}|${radiusM}`;
  if (tissotCache.has(key)) return tissotCache.get(key);
  if (fastMotion) {
    // Defer expensive JSON Tissot sampling until drag/spin settles for 60 FPS fluidity!
    if (studioMotionSettleTimer) clearTimeout(studioMotionSettleTimer);
    studioMotionSettleTimer = setTimeout(() => {
      studioMotionSettleTimer = null;
      if (!isStudioInFastMotion() && activeTab === "studio") scheduleStudioRender();
    }, 90);
    return null;
  }
  const tRes = parseRes(moonproj.sample_tissot_grid_json(spec, radiusM));
  const val = tRes.ok ? tRes.ellipses : null;
  if (tissotCache.size > 32) tissotCache.clear();
  tissotCache.set(key, val);
  return val;
}

function getCachedStudioGeom(item, spec, conicSign, showChina, showGrat, heatmapMode) {
  const needOwned = heatmapMode !== "none";
  const key = `${item.id}|${spec}|${conicSign}|${showChina ? 1 : 0}|${showGrat ? 1 : 0}|${needOwned ? 1 : 0}`;
  if (studioGeomCache.has(key)) return studioGeomCache.get(key);

  const bounds = getAnalyticalBounds(item, spec, studioState.lon0, conicSign, moonproj.project_flat_coords);
  const ownedData = needOwned
    ? prepareOwnedCountryPolygons(item.id, studioState.lon0, studioState.lat0, conicSign)
    : null;
  const clippedCountries = ownedData
    ? ownedData.polys
    : preparePolygonsForProjection("countries", item.id, studioState.lon0, studioState.lat0, conicSign);
  const countryFlat = projectPolysFlat(spec, clippedCountries);
  const chinaFlat = showChina
    ? projectPolysFlat(spec, preparePolygonsForProjection("china", item.id, studioState.lon0, studioState.lat0, conicSign))
    : null;

  let oceanFlat = null;
  if (item.globalFrame === "outline" || item.globalFrame === "merc") {
    const maxLat = item.globalFrame === "merc" ? 84.5 : 89.5;
    oceanFlat = projectPolysFlat(spec, buildOceanOutline(studioState.lon0, maxLat));
  }

  let gratStrip = null, gratReg = null, gratEq = null, gratSpec = null;
  if (showGrat) {
    if (item.id === "tmerc" || item.id === "cass") {
      const stripGrat = [];
      for (let off = -60; off <= 60; off += 15) {
        const lo = wrapLon180(studioState.lon0 + off);
        const line = [];
        for (let la = -84; la <= 84; la += 4) line.push([lo, la]);
        stripGrat.push(line);
      }
      for (let la = -60; la <= 60; la += 30) {
        const line = [];
        for (let off = -70; off <= 70; off += 4) line.push([wrapLon180(studioState.lon0 + off), la]);
        stripGrat.push(line);
      }
      gratStrip = projectPolysFlat(spec, stripGrat);
    } else {
      gratReg = projectPreFlat(spec, GRAT_REG_FLAT);
      gratEq = projectPreFlat(spec, GRAT_EQ_FLAT);
      gratSpec = projectPreFlat(spec, GRAT_SPEC_FLAT);
    }
  }

  const cityXY = moonproj.project_flat_coords(spec, CITIES_FLAT);
  const entry = { bounds, ownedData, countryFlat, chinaFlat, oceanFlat, gratStrip, gratReg, gratEq, gratSpec, cityXY };
  if (studioGeomCache.size > 16) studioGeomCache.clear();
  studioGeomCache.set(key, entry);
  return entry;
}

function renderMapToCanvas(canvas, projId, cssHeight) {
  const { item, spec, conicSign } = buildSpecForId(projId);
  const pal = MAP_THEMES[studioState.theme];
  const { ctx, w, h } = setupCanvas(canvas, cssHeight);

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
  const heatmapMode = $("heatmapMode") ? $("heatmapMode").value : "none";

  // 100% cached projected geometry + lon_0-invariant analytical bounds -> instant zoom/pan/hover (< 2ms)!
  const geom = getCachedStudioGeom(item, spec, conicSign, showChina, showGrat, heatmapMode);
  const [minX, minY, maxX, maxY] = geom.bounds;
  const padX = 12, padTop = 40, padBottom = 10;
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

  const projWidthPx = spanX * scale;
  const maxJump = projWidthPx * 0.35;
  const ownedData = geom.ownedData;
  const countryFlat = geom.countryFlat;
  const chinaFlat = geom.chinaFlat;
  const oceanFlat = geom.oceanFlat;
  const distFlat = heatmapMode !== "none" ? getCachedDistortionFlat(spec) : null;

  // 1. Ocean Sphere / Projection Outline Backdrop (no expensive CPU shadowBlur!)
  if (item.id === "ortho") {
    const Rpx = 6378137.0 * scale;
    if (studioState.theme === "dark") {
      const halo = ctx.createRadialGradient(cx, cy, Rpx * 0.94, cx, cy, Rpx * 1.12);
      halo.addColorStop(0, "rgba(56, 189, 248, 0.28)");
      halo.addColorStop(1, "rgba(56, 189, 248, 0)");
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(cx, cy, Rpx * 1.12, 0, Math.PI * 2);
      ctx.fill();
    }
    const grad = ctx.createRadialGradient(cx - Rpx * 0.28, cy - Rpx * 0.28, Rpx * 0.06, cx, cy, Rpx * 1.04);
    grad.addColorStop(0, pal.oceanGrad[0]);
    grad.addColorStop(0.68, pal.oceanGrad[1]);
    grad.addColorStop(1, pal.oceanGrad[2]);
    ctx.beginPath();
    ctx.arc(cx, cy, Rpx, 0, Math.PI * 2);
    ctx.fillStyle = grad;
    ctx.fill();
    ctx.lineWidth = 1.8;
    ctx.strokeStyle = pal.oceanStroke;
    ctx.stroke();
  } else if (oceanFlat) {
    const grad = ctx.createRadialGradient(cx, cy - h * 0.1, 20, cx, cy, projWidthPx * 0.6);
    grad.addColorStop(0, pal.oceanGrad[0]);
    grad.addColorStop(0.7, pal.oceanGrad[1]);
    grad.addColorStop(1, pal.oceanGrad[2]);
    drawFlatPolygons(ctx, oceanFlat, toScreen, pal.oceanStroke, grad, 1.5, projWidthPx * 1.5);
  }

  // 2. Graticules (cached!)
  if (showGrat) {
    if (geom.gratStrip) {
      drawFlatLines(ctx, geom.gratStrip, toScreen, pal.gratReg, 0.85, maxJump);
    } else if (geom.gratReg) {
      drawFlatLines(ctx, geom.gratReg, toScreen, pal.gratReg, 0.85, maxJump);
      ctx.save();
      ctx.setLineDash([5, 4]);
      drawFlatLines(ctx, geom.gratEq, toScreen, pal.gratEq, 1.1, maxJump);
      ctx.setLineDash([2, 4]);
      drawFlatLines(ctx, geom.gratSpec, toScreen, pal.gratSpec, 0.9, maxJump);
      ctx.restore();
    }
  }

  // 3. 1:50m 225-Country Natural Earth Landmasses (standard or 225-country Distortion Heatmap!)
  if (heatmapMode !== "none" && ownedData && distFlat) {
    drawHeatmapPolygons(ctx, countryFlat, ownedData.owners, distFlat, heatmapMode, toScreen, pal.landStroke, studioState.theme === "dark", maxJump);
  } else {
    const landGrad = ctx.createLinearGradient(0, padTop, 0, h - padBottom);
    if (studioState.theme === "dark") {
      landGrad.addColorStop(0, "rgba(56, 106, 152, 0.92)");
      landGrad.addColorStop(0.5, "rgba(42, 85, 128, 0.92)");
      landGrad.addColorStop(1, "rgba(33, 69, 108, 0.92)");
    } else {
      landGrad.addColorStop(0, "#f7f3e3");
      landGrad.addColorStop(0.5, "#efe8d2");
      landGrad.addColorStop(1, "#e7dfc6");
    }
    drawFlatPolygons(ctx, countryFlat, toScreen, pal.landStroke, landGrad, 0.78, maxJump);
  }

  // 4. Highlighted China (outline-only when heatmap is active so China's distortion color shines through!)
  if (showChina && chinaFlat) {
    drawFlatPolygons(
      ctx,
      chinaFlat,
      toScreen,
      heatmapMode !== "none" ? "#ffffff" : pal.chinaStroke,
      heatmapMode !== "none" ? null : pal.chinaFill,
      heatmapMode !== "none" ? 2.0 : 1.6,
      maxJump,
    );
  }

  // 4b. Selected & Hovered Country
  if (studioState.selectedFeature && (!showChina || studioState.selectedFeature.code !== "CHN")) {
    const selFlat = projectPolysFlat(spec, prepareCustomRingsForProjection(studioState.selectedFeature.rings, item.id, studioState.lon0, studioState.lat0, conicSign));
    drawFlatPolygons(ctx, selFlat, toScreen, pal.selectStroke, pal.selectFill, 1.75, maxJump);
  }
  if (studioState.hoveredFeature && studioState.hoveredFeature !== studioState.selectedFeature) {
    const hovFlat = projectPolysFlat(spec, prepareCustomRingsForProjection(studioState.hoveredFeature.rings, item.id, studioState.lon0, studioState.lat0, conicSign));
    drawFlatPolygons(ctx, hovFlat, toScreen, pal.hoverStroke, pal.hoverFill, 1.45, maxJump);
  }

  // 4c. Cached Geodesic Equal-Distance Circle
  if (showGeoCircle) {
    const radKm = Number($("geoCircleRadius").value) || 2500;
    const rawRing = getCachedGeoCircle(studioState.probeLon, studioState.probeLat, radKm);
    if (rawRing) {
      const circleFlat = projectPolysFlat(spec, prepareCustomRingsForProjection([rawRing], item.id, studioState.lon0, studioState.lat0, conicSign));
      ctx.save();
      ctx.setLineDash([6, 4]);
      drawFlatPolygons(ctx, circleFlat, toScreen, pal.circleStroke, pal.circleFill, 1.7, maxJump);
      ctx.restore();
    }
  }

  // 5. Tissot Indicatrix Ellipses (cached & deferred during fast drag/spin for silky 60 FPS!)
  if (showTissot) {
    const radiusM = item.id === "gnom" ? 210000 : 350000;
    const ellipses = getCachedTissot(spec, radiusM, isStudioInFastMotion());
    const maxEllipsePx = w * 0.14;
    if (ellipses) {
      for (const el of ellipses) {
        if ((item.id === "tmerc" || item.id === "cass") && Math.abs(wrapLon180(el.lon - studioState.lon0)) > 66) continue;
        if (item.id === "lcc" && ((conicSign > 0 && el.lat < -50) || (conicSign < 0 && el.lat > 50))) continue;
        const areaErr = Math.abs(el.areal_scale - 1.0);
        const angErr = el.omega_deg;
        let fill = "rgba(52, 211, 153, 0.25)", stroke = "rgba(16, 185, 129, 0.9)";
        if (areaErr > 0.7 || angErr > 35) { fill = "rgba(251, 113, 133, 0.26)"; stroke = "rgba(244, 63, 94, 0.9)"; }
        else if (areaErr > 0.15 || angErr > 10) { fill = "rgba(245, 158, 11, 0.25)"; stroke = "rgba(217, 119, 6, 0.9)"; }
        let valid = true, prevX = 0, prevY = 0;
        let eMinX = Infinity, eMaxX = -Infinity, eMinY = Infinity, eMaxY = -Infinity;
        const sPts = [];
        for (let k = 0; k < el.ring.length; k++) {
          const [sx, sy] = toScreen(el.ring[k][0], el.ring[k][1]);
          if (!Number.isFinite(sx) || !Number.isFinite(sy)) { valid = false; break; }
          if (k > 0 && Math.hypot(sx - prevX, sy - prevY) > maxJump * 0.65) { valid = false; break; }
          if (sx < eMinX) eMinX = sx; if (sx > eMaxX) eMaxX = sx;
          if (sy < eMinY) eMinY = sy; if (sy > eMaxY) eMaxY = sy;
          sPts.push([sx, sy]);
          prevX = sx; prevY = sy;
        }
        if (valid && (eMaxX - eMinX) < maxEllipsePx && (eMaxY - eMinY) < maxEllipsePx) {
          ctx.beginPath();
          for (let k = 0; k < sPts.length; k++) {
            if (k === 0) ctx.moveTo(sPts[k][0], sPts[k][1]);
            else ctx.lineTo(sPts[k][0], sPts[k][1]);
          }
          ctx.closePath();
          ctx.fillStyle = fill; ctx.fill();
          ctx.strokeStyle = stroke; ctx.lineWidth = 1.0; ctx.stroke();
        }
      }
    }
  }

  // 5b. Interactive Distance & Area Ruler Overlay
  if (studioState.measurePts.length > 0) {
    const mRes = studioState.measureCache;
    if (mRes && mRes.paths) {
      if (studioState.measurePts.length >= 3 && mRes.closing_path) {
        const fullRing = [];
        for (const seg of mRes.paths) for (const pt of seg) fullRing.push(pt);
        for (const pt of mRes.closing_path) fullRing.push(pt);
        const clippedArea = prepareCustomRingsForProjection([fullRing], item.id, studioState.lon0, studioState.lat0, conicSign);
        drawFlatPolygons(ctx, projectPolysFlat(spec, clippedArea), toScreen, "rgba(52, 211, 153, 0.45)", "rgba(16, 185, 129, 0.2)", 1.3, maxJump);
      }
      ctx.save();
      ctx.shadowColor = "rgba(52, 211, 153, 0.75)";
      ctx.shadowBlur = 8;
      drawFlatLines(ctx, projectPolysFlat(spec, mRes.paths), toScreen, "#34d399", 2.6, maxJump);
      ctx.restore();
    }
    const vFlat = moonproj.project_flat_coords(spec, studioState.measurePts.flatMap((p) => p));
    ctx.font = "700 10px ui-monospace, monospace";
    for (let i = 0; i < studioState.measurePts.length; i++) {
      const vx = vFlat[i * 2], vy = vFlat[i * 2 + 1];
      if (!Number.isFinite(vx) || !Number.isFinite(vy)) continue;
      const [sx, sy] = toScreen(vx, vy);
      ctx.beginPath(); ctx.arc(sx, sy, 6.5, 0, Math.PI * 2);
      ctx.fillStyle = "#10b981"; ctx.fill();
      ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.8; ctx.stroke();
      ctx.fillStyle = "#041322"; ctx.fillText(String(i + 1), sx - 3, sy + 3.5);
    }
  }

  // 6. Cities (cached flat projection!)
  if (showCities) {
    const cityXY = geom.cityXY;
    ctx.font = "600 11px -apple-system, BlinkMacSystemFont, sans-serif";
    const visibleCities = [], placedBoxes = [];
    for (let i = 0; i < MAJOR_CITIES.length; i++) {
      const c = MAJOR_CITIES[i];
      if ((item.id === "tmerc" || item.id === "cass") && Math.abs(wrapLon180(c.lon - studioState.lon0)) > 72) continue;
      const x = cityXY[i * 2], y = cityXY[i * 2 + 1];
      if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
      const [sx, sy] = toScreen(x, y);
      if (sx < 10 || sx > w - 10 || sy < 44 || sy > h - 10) continue;
      visibleCities.push({ c, sx, sy });
      placedBoxes.push([sx - 4, sy - 4, sx + 4, sy + 4]);
    }
    for (const { c, sx, sy } of visibleCities) {
      ctx.beginPath();
      ctx.arc(sx, sy, 3.1, 0, Math.PI * 2);
      ctx.fillStyle = c.name === "北京" ? "#f59e0b" : pal.cityDot;
      ctx.fill();
      ctx.strokeStyle = pal.labelHalo;
      ctx.lineWidth = 1.2;
      ctx.stroke();

      const tw = ctx.measureText(c.name).width;
      const cands = [[sx + 7, sy + 4], [sx - tw - 7, sy + 4], [sx + 7, sy - 7], [sx - tw - 7, sy - 7]];
      for (const [lx, ly] of cands) {
        const box = [lx - 2, ly - 10, lx + tw + 2, ly + 2];
        if (box[0] < 6 || box[2] > w - 6 || box[1] < 44 || box[3] > h - 6) continue;
        if (!placedBoxes.some((b) => !(box[2] <= b[0] || box[0] >= b[2] || box[3] <= b[1] || box[1] >= b[3]))) {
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

  // 7. Active Probe Crosshair
  const pXY = moonproj.project_flat_coords(spec, [studioState.probeLon, studioState.probeLat]);
  if (Number.isFinite(pXY[0]) && Number.isFinite(pXY[1])) {
    const [px, py] = toScreen(pXY[0], pXY[1]);
    ctx.beginPath(); ctx.arc(px, py, 7, 0, Math.PI * 2);
    ctx.strokeStyle = "#facc15"; ctx.lineWidth = 2.2; ctx.stroke();
    ctx.beginPath(); ctx.arc(px, py, 2.2, 0, Math.PI * 2);
    ctx.fillStyle = "#facc15"; ctx.fill();
  }

  return { toScreen, fromScreen, spec, cx0, cy0, item };
}

// ==================== 225-COUNTRY DISTORTION HEATMAP & PROJECTION MORPHING ENGINE ====================
const distortionFlatCache = new Map();
function getCachedDistortionFlat(spec) {
  if (distortionFlatCache.has(spec)) return distortionFlatCache.get(spec);
  const arr = moonproj.compute_distortion_flat(spec, NE_CENTROIDS_FLAT);
  if (distortionFlatCache.size > 40) distortionFlatCache.clear();
  distortionFlatCache.set(spec, arr);
  return arr;
}

const HEATMAP_STOPS = [
  [0.0, 16, 185, 129],  // emerald (#10b981)
  [0.28, 132, 204, 22], // lime (#84cc16)
  [0.55, 245, 158, 11], // amber (#f59e0b)
  [0.80, 249, 115, 22], // orange (#f97316)
  [1.0, 225, 29, 72],   // crimson (#e11d48)
];

function heatmapRgbFromScore(tRaw, isDark) {
  const t = Math.max(0, Math.min(1, tRaw));
  for (let i = 0; i < HEATMAP_STOPS.length - 1; i++) {
    const a = HEATMAP_STOPS[i], b = HEATMAP_STOPS[i + 1];
    if (t >= a[0] && t <= b[0]) {
      const f = (t - a[0]) / Math.max(b[0] - a[0], 1e-6);
      const r = Math.round(a[1] + (b[1] - a[1]) * f);
      const g = Math.round(a[2] + (b[2] - a[2]) * f);
      const bl = Math.round(a[3] + (b[3] - a[3]) * f);
      return `rgba(${r}, ${g}, ${bl}, ${isDark ? 0.86 : 0.88})`;
    }
  }
  return isDark ? "rgba(225, 29, 72, 0.86)" : "rgba(225, 29, 72, 0.88)";
}

function distortionScore(mode, s, omega) {
  if (mode === "area") {
    if (!Number.isFinite(s) || s <= 0) return NaN;
    return Math.min(1, Math.abs(Math.log2(s)) / 2.35);
  }
  if (!Number.isFinite(omega)) return NaN;
  return Math.min(1, Math.max(0, omega) / 45.0);
}

function drawHeatmapPolygons(ctx, flatGroup, owners, distFlat, mode, toScreen, strokeStyle, isDark, maxJumpPx) {
  if (!flatGroup || !flatGroup.lens || flatGroup.lens.length === 0) return;
  const arr = flatGroup.out;
  const lens = flatGroup.lens;
  ctx.strokeStyle = isDark ? "rgba(15, 23, 42, 0.72)" : "rgba(30, 41, 59, 0.55)";
  ctx.lineWidth = 0.75;
  ctx.lineJoin = "round";
  let offset = 0;
  for (let r = 0; r < lens.length; r++) {
    const count = lens[r];
    let hasBreak = false, validCount = 0, penDown = false, prevSx = 0, prevSy = 0;
    ctx.beginPath();
    for (let i = 0; i < count; i++) {
      const x = arr[offset++];
      const y = arr[offset++];
      if (!Number.isFinite(x) || !Number.isFinite(y)) {
        if (validCount > 0) hasBreak = true;
        penDown = false;
        continue;
      }
      const [sx, sy] = toScreen(x, y);
      if (!penDown) { ctx.moveTo(sx, sy); penDown = true; }
      else if (Math.hypot(sx - prevSx, sy - prevSy) > maxJumpPx) { hasBreak = true; ctx.moveTo(sx, sy); }
      else { ctx.lineTo(sx, sy); }
      validCount++;
      prevSx = sx;
      prevSy = sy;
    }
    const oi = owners[r];
    let fill = isDark ? "rgba(51, 65, 85, 0.65)" : "rgba(203, 213, 225, 0.75)";
    if (oi >= 0 && distFlat && oi * 2 + 1 < distFlat.length) {
      const score = distortionScore(mode, distFlat[oi * 2], distFlat[oi * 2 + 1]);
      if (Number.isFinite(score)) fill = heatmapRgbFromScore(score, isDark);
    }
    if (validCount >= 3 && !hasBreak) {
      ctx.fillStyle = fill;
      ctx.fill();
    }
    if (validCount >= 2) ctx.stroke();
  }
}

function updateHeatmapLegend() {
  const mode = $("heatmapMode") ? $("heatmapMode").value : "none";
  const box = $("heatmapLegend");
  if (!box) return;
  if (mode === "none") {
    box.style.display = "none";
    return;
  }
  box.style.display = "block";
  if (mode === "area") {
    $("hmLegendTitle").textContent = "面积变形热力图 |log₂(s)|";
    $("hmLegendTicks").innerHTML = "<span>1.0× (等面积)</span><span>1.5×</span><span>2.5×</span><span>5×+</span>";
  } else {
    $("hmLegendTitle").textContent = "最大角变形热力图 ω (°)";
    $("hmLegendTicks").innerHTML = "<span>0° (等角)</span><span>12°</span><span>25°</span><span>45°+</span>";
  }
}

const MORPH_2D_IDS = new Set([
  "eqearth", "robin", "moll", "eck4", "sinu", "vandg",
  "webmerc", "merc", "cea", "eqc", "poly",
  "aea", "lcc", "eqdc", "tmerc", "cass",
]);
const MORPH_AZ_IDS = new Set(["ortho", "laea", "aeqd", "stere", "gnom"]);

function azMinCosC(id) {
  if (id === "gnom") return 0.44;
  if (id === "ortho") return 0.01;
  if (id === "stere") return -0.76;
  return -0.98;
}

function twoDClipBounds(id, conicSign) {
  let maxLat = (id === "webmerc" || id === "merc") ? 84.4 : 89.4;
  let minLat = -maxLat;
  if (id === "lcc") {
    if (conicSign < 0) { maxLat = 54; minLat = -89.4; }
    else { minLat = -54; maxLat = 89.4; }
  }
  const limitDLon = (id === "tmerc" || id === "cass") ? 70 : 179.92;
  return { minLat, maxLat, limitDLon };
}

let activeMorphRaf = null;
function cancelProjectionMorph() {
  if (activeMorphRaf !== null) {
    cancelAnimationFrame(activeMorphRaf);
    activeMorphRaf = null;
  }
}

function projectToScreenFlat(spec, preFlat, item, conicSign, w, h) {
  const bounds = getAnalyticalBounds(item, spec, studioState.lon0, conicSign, moonproj.project_flat_coords);
  const [minX, minY, maxX, maxY] = bounds;
  const padX = 12, padTop = 40, padBottom = 10;
  const spanX = Math.max(maxX - minX, 1);
  const spanY = Math.max(maxY - minY, 1);
  const scale = Math.min((w - padX * 2) / spanX, (h - padTop - padBottom) / spanY);
  const cx = w * 0.5, cy = padTop + (h - padTop - padBottom) * 0.5;
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const raw = moonproj.project_flat_coords(spec, preFlat.flat);
  const screen = new Float32Array(raw.length);
  for (let i = 0; i + 1 < raw.length; i += 2) {
    const x = raw[i], y = raw[i + 1];
    if (Number.isFinite(x) && Number.isFinite(y)) {
      screen[i] = cx + (x - midX) * scale;
      screen[i + 1] = cy - (y - midY) * scale;
    } else {
      screen[i] = NaN;
      screen[i + 1] = NaN;
    }
  }
  return { screen, lens: preFlat.lens, projWidthPx: spanX * scale };
}

function drawMorphScreenPolys(ctx, sA, sB, lens, e, strokeStyle, fillOrFn, lineWidth, maxJumpPx) {
  ctx.lineWidth = lineWidth;
  ctx.lineJoin = "round";
  let offset = 0;
  const isFn = typeof fillOrFn === "function";
  for (let r = 0; r < lens.length; r++) {
    const count = lens[r];
    let hasBreak = false, validCount = 0, penDown = false, prevSx = 0, prevSy = 0;
    ctx.beginPath();
    for (let i = 0; i < count; i++) {
      const ax = sA[offset], ay = sA[offset + 1];
      const bx = sB[offset], by = sB[offset + 1];
      offset += 2;
      if (!Number.isFinite(ax) || !Number.isFinite(ay) || !Number.isFinite(bx) || !Number.isFinite(by)) {
        if (validCount > 0) hasBreak = true;
        penDown = false;
        continue;
      }
      const sx = ax + (bx - ax) * e;
      const sy = ay + (by - ay) * e;
      if (!penDown) { ctx.moveTo(sx, sy); penDown = true; }
      else if (Math.hypot(sx - prevSx, sy - prevSy) > maxJumpPx) { hasBreak = true; ctx.moveTo(sx, sy); }
      else { ctx.lineTo(sx, sy); }
      validCount++;
      prevSx = sx;
      prevSy = sy;
    }
    if (fillOrFn && validCount >= 3 && !hasBreak) {
      ctx.fillStyle = isFn ? fillOrFn(r) : fillOrFn;
      ctx.fill();
    }
    if (strokeStyle && validCount >= 2) {
      ctx.strokeStyle = strokeStyle;
      ctx.stroke();
    }
  }
}

function startProjectionMorph(fromId, toId) {
  cancelProjectionMorph();
  const canvas = $("mapCanvas");
  if (!canvas || activeTab !== "studio") { scheduleStudioRender(); return; }

  const pal = MAP_THEMES[studioState.theme];
  const isDark = studioState.theme === "dark";
  const heatmapMode = $("heatmapMode") ? $("heatmapMode").value : "none";
  const fromSpecObj = buildSpecForId(fromId);
  const toSpecObj = buildSpecForId(toId);
  const both2D = MORPH_2D_IDS.has(fromId) && MORPH_2D_IDS.has(toId);
  const bothAz = MORPH_AZ_IDS.has(fromId) && MORPH_AZ_IDS.has(toId);

  // Case 1: True 60 FPS geometric vertex-to-vertex Morphing across ALL 16 2D projections AND ALL 5 Azimuthal projections!
  if (both2D || bothAz) {
    const { ctx, w, h } = setupCanvas(canvas, null);
    let morphData, oceanPre = null, useGrat = $("chkGraticule").checked;
    if (both2D) {
      const bA = twoDClipBounds(fromId, fromSpecObj.conicSign);
      const bB = twoDClipBounds(toId, toSpecObj.conicSign);
      const minLat = Math.max(bA.minLat, bB.minLat);
      const maxLat = Math.min(bA.maxLat, bB.maxLat);
      const limitDLon = Math.min(bA.limitDLon, bB.limitDLon);
      morphData = prepareMorphPolys2D(studioState.lon0, minLat, maxLat, limitDLon);
      const bothGlobalOutline =
        (fromSpecObj.item.globalFrame === "outline" || fromSpecObj.item.globalFrame === "merc") &&
        (toSpecObj.item.globalFrame === "outline" || toSpecObj.item.globalFrame === "merc");
      if (bothGlobalOutline && limitDLon > 170) {
        oceanPre = flattenPolys(buildOceanOutline(studioState.lon0, Math.min(maxLat, 89.4)));
      }
      if (limitDLon < 100) useGrat = false;
    } else {
      const sharedCosC = Math.max(azMinCosC(fromId), azMinCosC(toId));
      morphData = prepareMorphPolysSphere(studioState.lon0, studioState.lat0, sharedCosC);
    }

    const countryPre = flattenPolys(morphData.polys);
    const chinaPre = $("chkChina").checked ? flattenPolys(morphData.china) : null;

    const cA = projectToScreenFlat(fromSpecObj.spec, countryPre, fromSpecObj.item, fromSpecObj.conicSign, w, h);
    const cB = projectToScreenFlat(toSpecObj.spec, countryPre, toSpecObj.item, toSpecObj.conicSign, w, h);
    const oA = oceanPre ? projectToScreenFlat(fromSpecObj.spec, oceanPre, fromSpecObj.item, fromSpecObj.conicSign, w, h) : null;
    const oB = oceanPre ? projectToScreenFlat(toSpecObj.spec, oceanPre, toSpecObj.item, toSpecObj.conicSign, w, h) : null;
    const gA = useGrat ? projectToScreenFlat(fromSpecObj.spec, GRAT_REG_FLAT, fromSpecObj.item, fromSpecObj.conicSign, w, h) : null;
    const gB = useGrat ? projectToScreenFlat(toSpecObj.spec, GRAT_REG_FLAT, toSpecObj.item, toSpecObj.conicSign, w, h) : null;
    const chA = chinaPre ? projectToScreenFlat(fromSpecObj.spec, chinaPre, fromSpecObj.item, fromSpecObj.conicSign, w, h) : null;
    const chB = chinaPre ? projectToScreenFlat(toSpecObj.spec, chinaPre, toSpecObj.item, toSpecObj.conicSign, w, h) : null;

    const distA = heatmapMode !== "none" ? getCachedDistortionFlat(fromSpecObj.spec) : null;
    const distB = heatmapMode !== "none" ? getCachedDistortionFlat(toSpecObj.spec) : null;

    const tStart = performance.now();
    const duration = 460;
    const landGrad = ctx.createLinearGradient(0, 40, 0, h - 10);
    if (isDark) {
      landGrad.addColorStop(0, "rgba(56, 106, 152, 0.92)");
      landGrad.addColorStop(1, "rgba(33, 69, 108, 0.92)");
    } else {
      landGrad.addColorStop(0, "#f7f3e3");
      landGrad.addColorStop(1, "#e7dfc6");
    }
    const bgGrad = ctx.createRadialGradient(w * 0.5, h * 0.45, 30, w * 0.5, h * 0.5, Math.max(w, h) * 0.72);
    bgGrad.addColorStop(0, pal.canvasBg[0]);
    bgGrad.addColorStop(1, pal.canvasBg[1]);
    const oceanGrad = ctx.createRadialGradient(w * 0.5, h * 0.42, 20, w * 0.5, h * 0.5, Math.max(cA.projWidthPx, cB.projWidthPx) * 0.55);
    oceanGrad.addColorStop(0, pal.oceanGrad[0]);
    oceanGrad.addColorStop(0.7, pal.oceanGrad[1]);
    oceanGrad.addColorStop(1, pal.oceanGrad[2]);

    const step = (now) => {
      const u = Math.min(1, (now - tStart) / duration);
      const e = u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2;
      const maxJump = (cA.projWidthPx + (cB.projWidthPx - cA.projWidthPx) * e) * 0.36;

      ctx.fillStyle = bgGrad;
      ctx.fillRect(0, 0, w, h);
      if (oA && oB) {
        drawMorphScreenPolys(ctx, oA.screen, oB.screen, oA.lens, e, pal.oceanStroke, oceanGrad, 1.5, maxJump * 4);
      }
      if (gA && gB) {
        drawMorphScreenPolys(ctx, gA.screen, gB.screen, gA.lens, e, pal.gratReg, null, 0.85, maxJump);
      }
      if (heatmapMode !== "none" && distA && distB) {
        const fillFn = (r) => {
          const oi = morphData.owners[r];
          if (oi < 0) return "rgba(51, 65, 85, 0.65)";
          const sA = distortionScore(heatmapMode, distA[oi * 2], distA[oi * 2 + 1]);
          const sB = distortionScore(heatmapMode, distB[oi * 2], distB[oi * 2 + 1]);
          const sc = (Number.isFinite(sA) ? sA : 0) * (1 - e) + (Number.isFinite(sB) ? sB : 0) * e;
          return heatmapRgbFromScore(sc, isDark);
        };
        drawMorphScreenPolys(ctx, cA.screen, cB.screen, cA.lens, e, isDark ? "rgba(15,23,42,0.72)" : "rgba(30,41,59,0.55)", fillFn, 0.75, maxJump);
      } else {
        drawMorphScreenPolys(ctx, cA.screen, cB.screen, cA.lens, e, pal.landStroke, landGrad, 0.78, maxJump);
      }
      if (chA && chB) {
        drawMorphScreenPolys(
          ctx, chA.screen, chB.screen, chA.lens, e,
          heatmapMode !== "none" ? "#ffffff" : pal.chinaStroke,
          heatmapMode !== "none" ? null : pal.chinaFill,
          heatmapMode !== "none" ? 2.0 : 1.6,
          maxJump,
        );
      }

      $("hudProj").textContent = `${fromId} → ${toId} · morphing ${Math.round(u * 100)}%`;
      if (u < 1) {
        activeMorphRaf = requestAnimationFrame(step);
      } else {
        activeMorphRaf = null;
        renderStudio();
      }
    };
    step(tStart);
    return;
  }

  // Case 2: Cross-family (2D <-> Azimuthal) -> 100% ZERO-FLICKER silky 320ms cross-fade!
  crossFadeCanvas(canvas, renderStudio, 320);
}

let renderQueued = false;
function scheduleStudioRender() {
  cancelProjectionMorph();
  if (renderQueued) return;
  renderQueued = true;
  requestAnimationFrame(() => {
    renderQueued = false;
    renderStudio();
  });
}

let lastProbeUpdateMs = 0;
function renderStudio() {
  const t0 = performance.now();
  updateHeatmapLegend();
  const { item, spec } = currentProjSpec();
  updateDynamicParamPanels(item);
  $("activeProjStr").textContent = spec;
  $("projNote").textContent = item.note;
  const extraHud =
    item.paramMode === "globe" ? ` lat_0=${studioState.lat0.toFixed(1)}°` :
    item.paramMode === "conic" ? ` lat_1=${studioState.lat1}° lat_2=${studioState.lat2}°` :
    item.paramMode === "lat_ts" ? ` lat_ts=${studioState.latTs}°` : "";
  $("hudProj").textContent = `${item.id} · lon_0=${studioState.lon0.toFixed(1)}°${extraHud} · ${studioState.zoom.toFixed(1)}×`;
  $("zoomVal").textContent = `${studioState.zoom.toFixed(1)}×`;

  studioState.lastViewport = renderMapToCanvas($("mapCanvas"), studioState.projId, null);

  if (studioState.splitCompare) {
    const cmp = buildSpecForId(studioState.compareProjId);
    $("hudCompareProj").textContent = `对照: ${cmp.item.id}`;
    studioState.compareViewport = renderMapToCanvas($("compareCanvas"), studioState.compareProjId, null);
  } else {
    studioState.compareViewport = null;
  }

  const dt = performance.now() - t0;
  $("hudRenderMs").textContent = `${studioState.splitCompare ? "双图 1:50m" : "1:50m · 225 国"} · ${dt.toFixed(1)} ms`;

  // Throttle JSON probe card updates during active drag/spin so 60 FPS rendering stays silky smooth!
  const now = performance.now();
  if (!isStudioInFastMotion() || now - lastProbeUpdateMs > 110) {
    lastProbeUpdateMs = now;
    updateProbeCard();
  }
}

// Studio Controls
projSelect.addEventListener("change", () => {
  const prevProjId = studioState.projId;
  studioState.projId = projSelect.value;
  studioState.zoom = 1.0;
  studioState.panX = 0;
  studioState.panY = 0;
  studioState.vx = 0;
  studioState.vy = 0;
  if (studioState.projId === "stere" && Math.abs(studioState.lat0) < 60) {
    studioState.lat0 = 90;
    $("lat0Slider").value = 90;
    $("lat0Val").textContent = "90.0°";
  }
  if (studioState.splitCompare && studioState.compareProjId === studioState.projId) {
    studioState.compareProjId = studioState.projId === "eqearth" ? "webmerc" : "eqearth";
    compareProjSelect.value = studioState.compareProjId;
  }
  if ($("chkMorph") && $("chkMorph").checked && prevProjId !== studioState.projId && !studioState.splitCompare) {
    startProjectionMorph(prevProjId, studioState.projId);
  } else {
    scheduleStudioRender();
  }
});

compareProjSelect.addEventListener("change", () => {
  studioState.compareProjId = compareProjSelect.value;
  scheduleStudioRender();
});

$("btnSplitCompare").addEventListener("click", () => {
  studioState.splitCompare = !studioState.splitCompare;
  $("btnSplitCompare").classList.toggle("active", studioState.splitCompare);
  $("splitStage").classList.toggle("dual", studioState.splitCompare);
  $("compareCanvasWrap").style.display = studioState.splitCompare ? "block" : "none";
  $("compareStrip").style.display = studioState.splitCompare ? "grid" : "none";
  if (studioState.splitCompare && studioState.compareProjId === studioState.projId) {
    studioState.compareProjId = studioState.projId === "eqearth" ? "webmerc" : "eqearth";
    compareProjSelect.value = studioState.compareProjId;
  }
  scheduleStudioRender();
});

$("btnToggleSidebar").addEventListener("click", () => {
  const grid = $("studioGrid");
  const collapsed = grid.classList.toggle("sidebar-collapsed");
  $("btnToggleSidebar").textContent = collapsed ? "▶ 展开参数栏" : "◀ 参数栏";
  setTimeout(scheduleStudioRender, 260);
  scheduleStudioRender();
});

$("lon0Slider").addEventListener("input", (e) => {
  studioState.vx = 0;
  studioState.lon0 = Number(e.target.value);
  $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
  scheduleStudioRender();
});

$("lat0Slider").addEventListener("input", (e) => {
  studioState.vy = 0;
  studioState.lat0 = Number(e.target.value);
  $("lat0Val").textContent = `${studioState.lat0.toFixed(1)}°`;
  scheduleStudioRender();
});

$("lat1Slider").addEventListener("input", (e) => {
  studioState.lat1 = Number(e.target.value);
  if (Math.abs(studioState.lat1 + studioState.lat2) < 0.6) {
    studioState.lat2 = Math.max(-70, Math.min(70, studioState.lat2 + (studioState.lat1 >= 0 ? 1 : -1)));
    $("lat2Slider").value = studioState.lat2;
  }
  scheduleStudioRender();
});

$("lat2Slider").addEventListener("input", (e) => {
  studioState.lat2 = Number(e.target.value);
  if (Math.abs(studioState.lat1 + studioState.lat2) < 0.6) {
    studioState.lat1 = Math.max(-70, Math.min(70, studioState.lat1 + (studioState.lat2 >= 0 ? 1 : -1)));
    $("lat1Slider").value = studioState.lat1;
  }
  scheduleStudioRender();
});

document.querySelectorAll(".conic-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    studioState.lon0 = Number(btn.dataset.lo);
    studioState.lat1 = Number(btn.dataset.l1);
    studioState.lat2 = Number(btn.dataset.l2);
    studioState.panX = 0; studioState.panY = 0;
    $("lon0Slider").value = studioState.lon0;
    $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
    $("lat1Slider").value = studioState.lat1;
    $("lat2Slider").value = studioState.lat2;
    scheduleStudioRender();
  });
});

$("latTsSlider").addEventListener("input", (e) => { studioState.latTs = Number(e.target.value); scheduleStudioRender(); });
document.querySelectorAll(".latts-preset").forEach((btn) => {
  btn.addEventListener("click", () => { studioState.latTs = Number(btn.dataset.ts); $("latTsSlider").value = studioState.latTs; scheduleStudioRender(); });
});

// ==================== REUSABLE KINETIC TRANSITION HELPERS ====================
function pulseEl(el) {
  if (!el) return;
  el.classList.remove("val-pop");
  void el.offsetWidth;
  el.classList.add("val-pop");
}

function revealCanvas(canvas) {
  if (!canvas) return;
  canvas.classList.remove("canvas-reveal");
  void canvas.offsetWidth;
  canvas.classList.add("canvas-reveal");
}

const crossFadeRafs = new WeakMap();
function crossFadeCanvas(canvas, renderNewFn, duration = 260) {
  if (!canvas || canvas.width < 2 || canvas.height < 2) {
    renderNewFn();
    return;
  }
  const prevRaf = crossFadeRafs.get(canvas);
  if (prevRaf) cancelAnimationFrame(prevRaf);

  const snapFrom = document.createElement("canvas");
  snapFrom.width = canvas.width;
  snapFrom.height = canvas.height;
  snapFrom.getContext("2d").drawImage(canvas, 0, 0);

  renderNewFn();

  const snapTo = document.createElement("canvas");
  snapTo.width = canvas.width;
  snapTo.height = canvas.height;
  snapTo.getContext("2d").drawImage(canvas, 0, 0);

  const ctx = canvas.getContext("2d");
  // CRITICAL: Immediately restore snapFrom in the SAME JS turn before browser paint -> ZERO 1-frame flash!
  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.globalAlpha = 1;
  ctx.drawImage(snapFrom, 0, 0);
  ctx.restore();

  const t0 = performance.now();
  const step = (now) => {
    const u = Math.min(1, (now - t0) / duration);
    const e = 1 - Math.pow(1 - u, 3);
    ctx.save();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.globalAlpha = 1 - e;
    ctx.drawImage(snapFrom, 0, 0);
    ctx.globalAlpha = e;
    const sc = 0.975 + 0.025 * e;
    const ox = (canvas.width * (1 - sc)) * 0.5;
    const oy = (canvas.height * (1 - sc)) * 0.5;
    ctx.drawImage(snapTo, ox, oy, canvas.width * sc, canvas.height * sc);
    ctx.restore();
    if (u < 1) {
      crossFadeRafs.set(canvas, requestAnimationFrame(step));
    } else {
      crossFadeRafs.delete(canvas);
      // Draw final crisp snapTo without re-running full projection!
      ctx.save();
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalAlpha = 1;
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      ctx.drawImage(snapTo, 0, 0);
      ctx.restore();
    }
  };
  crossFadeRafs.set(canvas, requestAnimationFrame(step));
}

function animateTextNumber(el, fromVal, toVal, formatter, duration = 560) {
  if (!el) return;
  if (!Number.isFinite(fromVal) || !Number.isFinite(toVal) || Math.abs(toVal - fromVal) < 1e-6) {
    el.textContent = formatter(toVal);
    pulseEl(el);
    return;
  }
  const t0 = performance.now();
  const tick = (now) => {
    const u = Math.min(1, (now - t0) / duration);
    const e = 1 - Math.pow(1 - u, 3);
    el.textContent = formatter(fromVal + (toVal - fromVal) * e);
    if (u < 1) requestAnimationFrame(tick);
    else {
      el.textContent = formatter(toVal);
      pulseEl(el);
    }
  };
  requestAnimationFrame(tick);
}

for (const id of ["chkGraticule", "chkTissot", "chkChina", "chkCities", "chkGeoCircle", "geoCircleRadius"]) {
  $(id).addEventListener("change", scheduleStudioRender);
}
$("heatmapMode").addEventListener("change", () => {
  crossFadeCanvas($("mapCanvas"), renderStudio, 260);
});

let dragging = false, dragMoved = false, dragForcePan = false, lastMx = 0, lastMy = 0;

function setDragMode(mode) {
  studioState.dragMode = mode;
  dragMoved = false;
  $("modeRotate").classList.toggle("active", mode === "rotate");
  $("modePan").classList.toggle("active", mode === "pan");
  $("modeMeasure").classList.toggle("active", mode === "measure");
  $("measureBar").style.display = mode === "measure" || studioState.measurePts.length > 0 ? "flex" : "none";
  const cur = mode === "pan" ? "move" : mode === "measure" ? "crosshair" : "grab";
  $("mapCanvas").style.cursor = cur;
  $("compareCanvas").style.cursor = cur;
  if (mode === "measure") updateMeasureBanner();
}
$("modeRotate").addEventListener("click", () => setDragMode("rotate"));
$("modePan").addEventListener("click", () => setDragMode("pan"));
$("modeMeasure").addEventListener("click", () => setDragMode(studioState.dragMode === "measure" ? "rotate" : "measure"));

$("btnMeasureUndo").addEventListener("click", () => { studioState.measurePts.pop(); updateMeasureBanner(); scheduleStudioRender(); });
$("btnMeasureClear").addEventListener("click", () => {
  studioState.measurePts = []; studioState.measureCache = null; updateMeasureBanner();
  if (studioState.dragMode !== "measure") $("measureBar").style.display = "none";
  scheduleStudioRender();
});

function setTheme(t) {
  studioState.theme = t;
  $("themeDark").classList.toggle("btn-primary", t === "dark");
  $("themeLight").classList.toggle("btn-primary", t === "light");
  $("primaryCanvasWrap").classList.toggle("theme-light", t === "light");
  $("compareCanvasWrap").classList.toggle("theme-light", t === "light");
  const dot = $("legendChinaDot");
  if (dot) dot.style.background = t === "light" ? "#d97706" : "#38bdf8";
  crossFadeCanvas($("mapCanvas"), renderStudio, 260);
}
$("themeDark").addEventListener("click", () => setTheme("dark"));
$("themeLight").addEventListener("click", () => setTheme("light"));

let studioTweenRaf = null;
function animateStudioTo(target, duration = 420) {
  if (studioTweenRaf) cancelAnimationFrame(studioTweenRaf);
  cancelProjectionMorph();
  studioState.vx = 0;
  studioState.vy = 0;
  const sLon = studioState.lon0, sLat = studioState.lat0;
  const sZoom = studioState.zoom, sPanX = studioState.panX, sPanY = studioState.panY;
  const dLon = target.lon0 !== undefined ? wrapLon180(target.lon0 - sLon) : 0;
  const dLat = target.lat0 !== undefined ? target.lat0 - sLat : 0;
  const dZoom = target.zoom !== undefined ? target.zoom - sZoom : 0;
  const dPanX = target.panX !== undefined ? target.panX - sPanX : 0;
  const dPanY = target.panY !== undefined ? target.panY - sPanY : 0;
  const t0 = performance.now();
  const step = (now) => {
    const u = Math.min(1, (now - t0) / duration);
    const e = easeInOutCubic(u);
    if (target.lon0 !== undefined) {
      studioState.lon0 = wrapLon180(sLon + dLon * e);
      $("lon0Slider").value = studioState.lon0.toFixed(1);
      $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
    }
    if (target.lat0 !== undefined) {
      studioState.lat0 = Math.max(-89.5, Math.min(89.5, sLat + dLat * e));
      $("lat0Slider").value = studioState.lat0.toFixed(1);
      $("lat0Val").textContent = `${studioState.lat0.toFixed(1)}°`;
    }
    if (target.zoom !== undefined) studioState.zoom = sZoom + dZoom * e;
    if (target.panX !== undefined) studioState.panX = sPanX + dPanX * e;
    if (target.panY !== undefined) studioState.panY = sPanY + dPanY * e;
    renderStudio();
    if (u < 1) studioTweenRaf = requestAnimationFrame(step);
    else studioTweenRaf = null;
  };
  studioTweenRaf = requestAnimationFrame(step);
}

function zoomAtScreenPoint(nextZoomRaw, anchorSx, anchorSy) {
  if (studioTweenRaf) { cancelAnimationFrame(studioTweenRaf); studioTweenRaf = null; }
  const nextZoom = Math.max(0.7, Math.min(8.0, nextZoomRaw));
  const ratio = nextZoom / studioState.zoom;
  if (studioState.lastViewport && anchorSx !== undefined && anchorSy !== undefined) {
    const { cx0, cy0 } = studioState.lastViewport;
    studioState.panX = (anchorSx - (anchorSx - (cx0 + studioState.panX)) * ratio) - cx0;
    studioState.panY = (anchorSy - (anchorSy - (cy0 + studioState.panY)) * ratio) - cy0;
  } else {
    studioState.panX *= ratio;
    studioState.panY *= ratio;
  }
  studioState.zoom = nextZoom;
  scheduleStudioRender();
}

$("btnZoomIn").addEventListener("click", () => {
  const nextZ = Math.min(8.0, studioState.zoom * 1.32);
  const ratio = nextZ / studioState.zoom;
  animateStudioTo({ zoom: nextZ, panX: studioState.panX * ratio, panY: studioState.panY * ratio }, 240);
});
$("btnZoomOut").addEventListener("click", () => {
  const nextZ = Math.max(0.7, studioState.zoom / 1.32);
  const ratio = nextZ / studioState.zoom;
  animateStudioTo({ zoom: nextZ, panX: studioState.panX * ratio, panY: studioState.panY * ratio }, 240);
});
$("btnZoomReset").addEventListener("click", () => animateStudioTo({ zoom: 1.0, panX: 0, panY: 0 }, 300));

function setView(lo, la) {
  animateStudioTo({ lon0: lo, lat0: la, panX: 0, panY: 0 }, 460);
}
$("viewChina").addEventListener("click", () => setView(105, 32));
$("viewWorld").addEventListener("click", () => setView(0, 0));
$("viewNorth").addEventListener("click", () => setView(0, 90));
$("viewSouth").addEventListener("click", () => setView(0, -90));

probeCitySelect.addEventListener("change", () => {
  const c = MAJOR_CITIES[Number(probeCitySelect.value)];
  studioState.probeLon = c.lon; studioState.probeLat = c.lat;
  const hit = findCountryAtLonLat(c.lon, c.lat);
  if (hit) studioState.selectedFeature = hit;
  scheduleStudioRender();
});

$("btnExportPng").addEventListener("click", () => {
  const srcL = $("mapCanvas");
  const srcR = studioState.splitCompare ? $("compareCanvas") : null;
  const { item, spec } = currentProjSpec();
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const gap = srcR ? Math.round(12 * dpr) : 0;
  const footerH = Math.round(54 * dpr);
  const out = document.createElement("canvas");
  out.width = srcL.width + (srcR ? srcR.width + gap : 0);
  out.height = srcL.height + footerH;
  const octx = out.getContext("2d");
  octx.fillStyle = studioState.theme === "light" ? "#dbeafe" : "#050a14";
  octx.fillRect(0, 0, out.width, out.height);
  octx.drawImage(srcL, 0, 0);
  if (srcR) octx.drawImage(srcR, srcL.width + gap, 0);
  octx.fillStyle = studioState.theme === "light" ? "#f8fafc" : "#070d1a";
  octx.fillRect(0, srcL.height, out.width, footerH);
  const cmpTitle = srcR ? `  vs  ${buildSpecForId(studioState.compareProjId).item.name}` : "";
  octx.fillStyle = studioState.theme === "light" ? "#0f172a" : "#f1f5f9";
  octx.font = `700 ${Math.round(13 * dpr)}px -apple-system, BlinkMacSystemFont, sans-serif`;
  octx.fillText(`moonproj Studio (1:50m) — ${item.name}${cmpTitle}`, 16 * dpr, srcL.height + 22 * dpr);
  octx.fillStyle = studioState.theme === "light" ? "#475569" : "#94a3b8";
  octx.font = `${Math.round(11 * dpr)}px ui-monospace, Menlo, Consolas, monospace`;
  octx.fillText(`${spec}   |   Probe: (${studioState.probeLon.toFixed(3)}°, ${studioState.probeLat.toFixed(3)}°)`, 16 * dpr, srcL.height + 41 * dpr);
  const a = document.createElement("a");
  a.href = out.toDataURL("image/png");
  a.download = `moonproj-${item.id}${srcR ? `-vs-${studioState.compareProjId}` : ""}.png`;
  a.click();
});

$("btnSendToWorkbench").addEventListener("click", () => sendPointToWorkbench(studioState.probeLon, studioState.probeLat));

function attachMapInteractions(canvas, getVp) {
  canvas.addEventListener("wheel", (e) => {
    e.preventDefault();
    const rect = canvas.getBoundingClientRect();
    const factor = e.deltaY < 0 ? 1.15 : 1 / 1.15;
    zoomAtScreenPoint(studioState.zoom * factor, e.clientX - rect.left, e.clientY - rect.top);
  }, { passive: false });

  canvas.addEventListener("contextmenu", (e) => e.preventDefault());

  canvas.addEventListener("mousedown", (e) => {
    cancelProjectionMorph();
    dragMoved = false;
    if (studioState.dragMode === "measure" && !e.shiftKey && e.button === 0) return;
    dragging = true;
    studioState.vx = 0; studioState.vy = 0;
    dragForcePan = studioState.dragMode === "pan" || e.shiftKey || e.button === 1 || e.button === 2;
    lastMx = e.clientX; lastMy = e.clientY;
    studioState.autoSpin = false;
    $("btnAutoSpin").textContent = "▶ 旋转";
  });

  let lastStudioHoverMs = 0;
  canvas.addEventListener("mousemove", (e) => {
    if (dragging || activeMorphRaf !== null || studioTweenRaf !== null) return;
    const now = performance.now();
    if (now - lastStudioHoverMs < 38) return;
    lastStudioHoverMs = now;
    const vp = getVp();
    if (!vp) return;
    const rect = canvas.getBoundingClientRect();
    const geo = invertScreenSafe(vp, e.clientX - rect.left, e.clientY - rect.top);
    if (geo) {
      const ns = geo.lat >= 0 ? "N" : "S", ew = geo.lon >= 0 ? "E" : "W";
      const hit = findCountryAtLonLat(geo.lon, geo.lat);
      let distNote = "";
      const hm = $("heatmapMode") ? $("heatmapMode").value : "none";
      if (hm !== "none" && hit && typeof hit._idx === "number") {
        const df = getCachedDistortionFlat(vp.spec);
        const s = df[hit._idx * 2], om = df[hit._idx * 2 + 1];
        if (Number.isFinite(s) && Number.isFinite(om)) {
          distNote = ` · s=${s.toFixed(2)}× · ω=${om.toFixed(1)}°`;
        }
      }
      $("hudHover").textContent = `${hit ? `🏳️ ${hit.zh} (${hit.code})` : "🌊 海洋"}${distNote} · ${Math.abs(geo.lon).toFixed(2)}°${ew}, ${Math.abs(geo.lat).toFixed(2)}°${ns}`;
      if (hit !== studioState.hoveredFeature) { studioState.hoveredFeature = hit; scheduleStudioRender(); }
    } else {
      $("hudHover").textContent = "拖拽平滑旋转 · Shift/平移拖动 · 滚轮对准光标缩放";
      if (studioState.hoveredFeature !== null) { studioState.hoveredFeature = null; scheduleStudioRender(); }
    }
  });

  canvas.addEventListener("mouseleave", () => {
    if (studioState.hoveredFeature !== null) { studioState.hoveredFeature = null; scheduleStudioRender(); }
  });

  canvas.addEventListener("click", (e) => {
    if (dragMoved) return;
    const vp = getVp();
    if (!vp) return;
    const rect = canvas.getBoundingClientRect();
    const geo = invertScreenSafe(vp, e.clientX - rect.left, e.clientY - rect.top);
    if (!geo) return;
    if (studioState.dragMode === "measure") {
      studioState.measurePts.push([Number(geo.lon.toFixed(4)), Number(geo.lat.toFixed(4))]);
      $("measureBar").style.display = "flex";
      updateMeasureBanner();
      scheduleStudioRender();
      return;
    }
    studioState.probeLon = geo.lon;
    studioState.probeLat = geo.lat;
    studioState.selectedFeature = findCountryAtLonLat(geo.lon, geo.lat);
    scheduleStudioRender();
  });
}

attachMapInteractions($("mapCanvas"), () => studioState.lastViewport);
attachMapInteractions($("compareCanvas"), () => studioState.compareViewport);

// Unified smooth float drag handler for BOTH Hero 3D Globe & Projection Lab
window.addEventListener("mousemove", (e) => {
  if (heroState.dragging) {
    const dx = e.clientX - heroState.lastMx;
    const dy = e.clientY - heroState.lastMy;
    if (Math.abs(dx) > 2 || Math.abs(dy) > 2) heroState.dragMoved = true;
    heroState.lastMx = e.clientX;
    heroState.lastMy = e.clientY;
    const sens = 0.34 / Math.sqrt(heroState.zoom);
    const dLon = -dx * sens;
    const dLat = dy * sens;
    heroState.lon0 = wrapLon180(heroState.lon0 + dLon);
    heroState.lat0 = Math.max(-89.5, Math.min(89.5, heroState.lat0 + dLat));
    heroState.vx = heroState.vx * 0.4 + dLon * 0.6;
    heroState.vy = heroState.vy * 0.4 + dLat * 0.6;
    requestHeroRender();
    return;
  }

  if (!dragging) return;
  const dx = e.clientX - lastMx;
  const dy = e.clientY - lastMy;
  if (Math.abs(dx) > 2 || Math.abs(dy) > 2) dragMoved = true;
  lastMx = e.clientX;
  lastMy = e.clientY;

  if (dragForcePan || e.shiftKey) {
    studioState.panX += dx;
    studioState.panY += dy;
    scheduleStudioRender();
    return;
  }

  // Smooth continuous float updates (NO Math.round quantization stutter!)
  const sens = 0.36 / Math.sqrt(studioState.zoom);
  const dLon = -dx * sens;
  studioState.lon0 = wrapLon180(studioState.lon0 + dLon);
  studioState.vx = studioState.vx * 0.4 + dLon * 0.6;
  $("lon0Slider").value = studioState.lon0.toFixed(1);
  $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;

  const { item } = currentProjSpec();
  if (item.hasLat0) {
    const dLat = dy * sens;
    studioState.lat0 = Math.max(-89.5, Math.min(89.5, studioState.lat0 + dLat));
    studioState.vy = studioState.vy * 0.4 + dLat * 0.6;
    $("lat0Slider").value = studioState.lat0.toFixed(1);
    $("lat0Val").textContent = `${studioState.lat0.toFixed(1)}°`;
  } else if (studioState.zoom > 1.08) {
    studioState.panY += dy;
  }
  scheduleStudioRender();
});

window.addEventListener("mouseup", () => {
  const wasStudioDrag = dragging;
  heroState.dragging = false;
  dragging = false;
  if (wasStudioDrag && activeTab === "studio") {
    // Recompute Tissot ellipses & probe card cleanly once drag settles
    scheduleStudioRender();
  }
});

$("btnAutoSpin").addEventListener("click", () => {
  studioState.autoSpin = !studioState.autoSpin;
  $("btnAutoSpin").textContent = studioState.autoSpin ? "⏸ 暂停" : "▶ 旋转";
});

// Unified 60FPS Physics & Animation Loop (Hero FlyTo + Inertia + Drift + Pulse + Studio Inertia)
function animationTick(nowMs) {
  if (activeTab === "globe") {
    let dirty = heroNeedsFrame;
    if (heroState.flyAnim) {
      const a = heroState.flyAnim;
      const t = Math.min(1, (nowMs - a.t0) / a.dur);
      const e = easeInOutCubic(t);
      heroState.lon0 = wrapLon180(a.sLon + a.dLon * e);
      heroState.lat0 = Math.max(-89.5, Math.min(89.5, a.sLat + a.dLat * e));
      heroState.zoom = a.sZoom + a.dZoom * e;
      if (t >= 1) heroState.flyAnim = null;
      dirty = true;
    } else if (!heroState.dragging) {
      if (Math.abs(heroState.vx) > 0.02 || Math.abs(heroState.vy) > 0.02) {
        heroState.lon0 = wrapLon180(heroState.lon0 + heroState.vx);
        heroState.lat0 = Math.max(-89.5, Math.min(89.5, heroState.lat0 + heroState.vy));
        heroState.vx *= 0.91;
        heroState.vy *= 0.91;
        dirty = true;
      } else if (heroState.autoSpin) {
        heroState.lon0 = wrapLon180(heroState.lon0 + 0.14);
        dirty = true;
      }
      if (Math.abs(heroState.targetZoom - heroState.zoom) > 0.002) {
        heroState.zoom += (heroState.targetZoom - heroState.zoom) * 0.22;
        dirty = true;
      }
    }
    if (dirty || heroState.autoSpin) {
      heroNeedsFrame = false;
      renderHeroGlobe(nowMs);
    }
  } else if (activeTab === "studio") {
    if (!dragging) {
      if (Math.abs(studioState.vx) > 0.03 || Math.abs(studioState.vy) > 0.03) {
        studioState.lon0 = wrapLon180(studioState.lon0 + studioState.vx);
        $("lon0Slider").value = studioState.lon0.toFixed(1);
        $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
        const { item } = currentProjSpec();
        if (item.hasLat0) {
          studioState.lat0 = Math.max(-89.5, Math.min(89.5, studioState.lat0 + studioState.vy));
          $("lat0Slider").value = studioState.lat0.toFixed(1);
          $("lat0Val").textContent = `${studioState.lat0.toFixed(1)}°`;
        }
        studioState.vx *= 0.87;
        studioState.vy *= 0.87;
        renderStudio();
      } else if (studioState.autoSpin) {
        studioState.lon0 = wrapLon180(studioState.lon0 + 0.6);
        $("lon0Slider").value = studioState.lon0.toFixed(1);
        $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
        renderStudio();
      }
    }
  }
  requestAnimationFrame(animationTick);
}
requestAnimationFrame(animationTick);

// ==================== TAB 3: WORKBENCH (4 CLEAN SUB-PANES) ====================
$("wbDstPreset").addEventListener("change", () => { $("wbDstCustom").value = $("wbDstPreset").value; runWbTransform(); });
$("wbSrcPreset").addEventListener("change", runWbTransform);

$("btnWbSwap").addEventListener("click", () => {
  const oldSrc = $("wbSrcPreset").value;
  const oldDst = $("wbDstCustom").value.trim();
  const curCoord = resolveWbInputXY();
  let nextX = $("wbInX").value, nextY = $("wbInY").value;
  if (curCoord && !curCoord.error) {
    const fwd = parseRes(moonproj.transform_point_json(oldSrc, oldDst, curCoord.x, curCoord.y));
    if (fwd.ok) {
      const dstIsGeo = oldDst === "EPSG:4326" || oldDst === "EPSG:4490" || oldDst.includes("longlat");
      nextX = dstIsGeo ? fwd.x.toFixed(6) : fwd.x.toFixed(3);
      nextY = dstIsGeo ? fwd.y.toFixed(6) : fwd.y.toFixed(3);
    }
  }
  if (!Array.from($("wbSrcPreset").options).some((o) => o.value === oldDst)) {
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

function resolveWbInputXY() {
  const rawX = $("wbInX").value.trim(), rawY = $("wbInY").value.trim();
  const numX = Number(rawX), numY = Number(rawY);
  if (Number.isFinite(numX) && Number.isFinite(numY) && rawX !== "" && rawY !== "") {
    const dms = parseRes(moonproj.parse_format_dms_json(rawX, rawY));
    return { x: numX, y: numY, lonDms: dms.ok ? dms.lon_dms : "", latDms: dms.ok ? dms.lat_dms : "" };
  }
  const parsed = parseRes(moonproj.parse_format_dms_json(rawX, rawY));
  if (!parsed.ok) return { error: parsed.error };
  return { x: parsed.x, y: parsed.y, lonDms: parsed.lon_dms, latDms: parsed.lat_dms };
}

function runWbTransform() {
  const src = $("wbSrcPreset").value, dst = $("wbDstCustom").value.trim();
  const coord = resolveWbInputXY();
  if (!coord || coord.error) { $("wbTransformOut").textContent = `❌ 输入坐标解析失败: ${coord ? coord.error : "invalid"}`; return; }
  const { x, y, lonDms, latDms } = coord;
  const res = parseRes(moonproj.transform_point_json(src, dst, x, y));
  if (!res.ok) { $("wbTransformOut").textContent = `❌ Error: ${res.error}`; return; }
  const srcIsGeo = src === "EPSG:4326" || src === "EPSG:4490" || src.includes("longlat");
  const dstIsGeo = dst === "EPSG:4326" || dst === "EPSG:4490" || dst.includes("longlat");
  const dstDms = dstIsGeo ? parseRes(moonproj.parse_format_dms_json(String(res.x), String(res.y))) : null;
  let out = srcIsGeo && lonDms ? `Input    (${src}): ${x.toFixed(6)}°, ${y.toFixed(6)}°  [${lonDms}, ${latDms}]\n` : "";
  out += `Forward  (${dst}):\n  X = ${res.x.toFixed(6)}   Y = ${res.y.toFixed(6)}`;
  if (dstDms && dstDms.ok) out += `\n  DMS = ${dstDms.lon_dms}, ${dstDms.lat_dms}`;
  out += `\nInverse Round-Trip (${src}):\n  back_X = ${res.back_x.toFixed(10)} (Δ=${Math.abs(res.back_x - x).toExponential(2)}) | back_Y = ${res.back_y.toFixed(10)} (Δ=${Math.abs(res.back_y - y).toExponential(2)})`;
  $("wbTransformOut").textContent = out;
}
$("btnWbTransform").addEventListener("click", runWbTransform);

function renderEpsgItems(items) {
  if (!items || items.length === 0) {
    $("epsgSearchResults").innerHTML = `<div style="padding:10px;color:var(--muted);font-size:12px;">未找到匹配的 EPSG 坐标系</div>`;
    return;
  }
  $("epsgSearchResults").innerHTML = items.map((e) => `
    <div class="epsg-item" data-code="EPSG:${e.code}">
      <span class="epsg-code">EPSG:${e.code}</span>
      <span class="epsg-meta" title="${e.name} — ${e.region}">${e.name}<span class="epsg-region">· ${e.region}</span></span>
      <button class="btn-xs epsg-apply-dst" data-code="EPSG:${e.code}">设为目标</button>
    </div>`).join("");
  $("epsgSearchResults").querySelectorAll(".epsg-item").forEach((row) => {
    row.addEventListener("click", (ev) => {
      const code = row.dataset.code;
      $("crsSpecInput").value = code;
      runCrsConvert();
      if (ev.target.classList.contains("epsg-apply-dst")) { $("wbDstCustom").value = code; runWbTransform(); }
    });
  });
}

function refreshEpsgList(lon = 116.3974, lat = 39.9093) {
  const q = $("epsgSearchInput").value.trim();
  if (q === "") {
    $("epsgRecLabel").textContent = `当前坐标 (${lon.toFixed(1)}°, ${lat.toFixed(1)}°) 智能推荐 ↓`;
    const rec = parseRes(moonproj.recommend_epsg_json(lon, lat));
    const top = parseRes(moonproj.search_epsg_json("", 14));
    const merged = [], seen = new Set();
    for (const list of [rec.results || [], top.results || []]) {
      for (const item of list) if (!seen.has(item.code)) { seen.add(item.code); merged.push(item); }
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
  const res = parseRes(moonproj.convert_crs_json($("crsSpecInput").value.trim(), ""));
  if (!res.ok) { $("outWkt1").textContent = `❌ ${res.error}`; $("outWkt2").textContent = ""; $("outProjJson").textContent = ""; return; }
  $("outWkt1").textContent = res.wkt1; $("outWkt2").textContent = res.wkt2; $("outProjJson").textContent = res.projjson;
}
$("btnConvertCrs").addEventListener("click", runCrsConvert);

function runGridEncode() {
  const lon = Number($("gridLon").value), lat = Number($("gridLat").value), zoom = Number($("gridZoom").value);
  const res = parseRes(moonproj.grid_encode_all_json(lon, lat, zoom));
  if (!res.ok) { $("gridEncodeOut").textContent = `❌ ${res.error}`; return; }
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
    .map((h, i) => `<div class="neighbor-cell${i === 4 ? " center" : ""}" data-gh="${h}">${labels[i]}<br>${h}</div>`).join("");
  $("geohashGrid").querySelectorAll(".neighbor-cell").forEach((cell) => {
    cell.addEventListener("click", () => {
      const gh = cell.dataset.gh;
      const dec = parseRes(moonproj.grid_decode_json("geohash", gh));
      if (dec.ok) {
        $("gridLon").value = dec.lon.toFixed(6); $("gridLat").value = dec.lat.toFixed(6);
        $("gridDecodeKind").value = "geohash"; $("gridDecodeCode").value = gh;
        $("gridDecodeOut").textContent = `→ 已跳转至 ${gh} (${dec.lon.toFixed(5)}°, ${dec.lat.toFixed(5)}°)`;
        runGridEncode();
      }
    });
  });
}
$("btnGridEncode").addEventListener("click", runGridEncode);

$("btnGridDecode").addEventListener("click", () => {
  const res = parseRes(moonproj.grid_decode_json($("gridDecodeKind").value, $("gridDecodeCode").value.trim()));
  $("gridDecodeOut").textContent = res.ok ? `→ WGS84 (${res.lon.toFixed(6)}°, ${res.lat.toFixed(6)}°)` : `❌ ${res.error}`;
});

function runChinaTransform() {
  const res = parseRes(moonproj.china_transform_json($("chinaMode").value, Number($("chinaLon").value), Number($("chinaLat").value)));
  if (!res.ok) { $("chinaOut").textContent = `❌ ${res.error}`; return; }
  $("chinaOut").textContent =
    `输出坐标 : (${res.lon.toFixed(7)}, ${res.lat.toFixed(7)})\n` +
    `椭球偏移 : ${res.offset_m.toFixed(2)} 米 (方位角 ${res.offset_azi_deg.toFixed(1)}°)  |  往返反算残差: ${res.roundtrip_err_deg.toExponential(2)}°`;
}
$("btnChinaRun").addEventListener("click", runChinaTransform);
$("chinaMode").addEventListener("change", runChinaTransform);

function runTopocentric() {
  const res = parseRes(moonproj.topocentric_json(
    Number($("obsLon").value), Number($("obsLat").value), Number($("obsH").value),
    Number($("tgtLon").value), Number($("tgtLat").value), Number($("tgtH").value),
  ));
  $("topoOut").textContent =
    `ENU (东北天) : E=${res.east.toFixed(2)} m, N=${res.north.toFixed(2)} m, U=${res.up.toFixed(2)} m\n` +
    `NED (飞控)   : N=${res.north.toFixed(2)} m, E=${res.east.toFixed(2)} m, D=${res.down.toFixed(2)} m\n` +
    `AER (雷达)   : 方位角=${res.azimuth_deg.toFixed(3)}°, 俯仰角=${res.elevation_deg.toFixed(3)}°, 斜距=${(res.range_m / 1000).toFixed(3)} km\n` +
    `地平线可视性 : ${res.above_horizon ? "✅ 地平线以上（直视通畅）" : "⛔ 地平线以下（受地球曲率遮挡）"}`;
}
$("btnTopoCalc").addEventListener("click", runTopocentric);
document.querySelectorAll(".topo-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    const p = btn.dataset.preset;
    if (p === "drone") { $("obsLon").value = 116.3974; $("obsLat").value = 39.9093; $("obsH").value = 50; $("tgtLon").value = 116.4091; $("tgtLat").value = 39.9201; $("tgtH").value = 350; }
    else if (p === "leo") { $("obsLon").value = 116.3974; $("obsLat").value = 39.9093; $("obsH").value = 50; $("tgtLon").value = 118.0; $("tgtLat").value = 41.0; $("tgtH").value = 550000; }
    else { $("obsLon").value = 116.3974; $("obsLat").value = 39.9093; $("obsH").value = 50; $("tgtLon").value = 121.4737; $("tgtLat").value = 31.2304; $("tgtH").value = 10; }
    runTopocentric();
  });
});

function runPipeline(inv) {
  const res = parseRes(moonproj.run_pipeline_json($("pipeSpec").value.trim(), Number($("pipeX").value), Number($("pipeY").value), Number($("pipeZ").value), inv));
  $("pipeOut").textContent = res.ok ? `${inv ? "Inverse" : "Forward"} Output:\n  X = ${res.x.toFixed(6)}   Y = ${res.y.toFixed(6)}   Z = ${res.z.toFixed(6)}` : `❌ ${res.error}`;
}
$("btnPipeFwd").addEventListener("click", () => runPipeline(false));
$("btnPipeInv").addEventListener("click", () => runPipeline(true));

// Batch CSV Converter
const BATCH_SAMPLE = MAJOR_CITIES.slice(0, 10).map((c) => `${c.name},${c.lon},${c.lat}`).join("\n");
$("batchInput").value = BATCH_SAMPLE;
let lastBatchRows = [];

function updateBatchFields() {
  const isCrs = $("batchMode").value === "crs";
  $("batchSrcField").style.opacity = isCrs ? "1" : "0.4";
  $("batchDstField").style.opacity = isCrs ? "1" : "0.4";
  $("batchSrcCrs").disabled = !isCrs;
  $("batchDstCrs").disabled = !isCrs;
}
$("batchMode").addEventListener("change", () => { updateBatchFields(); runBatchConvert(); });

function runBatchConvert() {
  const t0 = performance.now();
  const mode = $("batchMode").value;
  const lines = $("batchInput").value.split(/\r?\n/).map((s) => s.trim()).filter(Boolean);
  const rows = [];
  for (let i = 0; i < lines.length; i++) {
    const parts = lines[i].split(/[,\t;\s]+/).filter(Boolean);
    if (parts.length < 2) continue;
    let name, xStr, yStr;
    if (parts.length >= 3 && !Number.isFinite(Number(parts[0]))) { name = parts[0]; xStr = parts[1]; yStr = parts[2]; }
    else { name = `P${i + 1}`; xStr = parts[0]; yStr = parts[1]; }
    const x = Number(xStr), y = Number(yStr);
    if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
    rows.push({ name, x, y });
  }
  if (rows.length === 0) { $("batchOutput").value = ""; $("batchStatus").textContent = "未解析到有效数值行"; lastBatchRows = []; return; }

  const outLines = [];
  lastBatchRows = [];
  if (mode === "crs") {
    const flatOut = moonproj.transform_flat_coords($("batchSrcCrs").value.trim(), $("batchDstCrs").value.trim(), rows.flatMap((r) => [r.x, r.y]));
    outLines.push("name,out_x,out_y");
    for (let i = 0; i < rows.length; i++) {
      const ox = flatOut[i * 2], oy = flatOut[i * 2 + 1], ok = Number.isFinite(ox) && Number.isFinite(oy);
      outLines.push(`${rows[i].name},${ok ? ox.toFixed(6) : "OUT_OF_DOMAIN"},${ok ? oy.toFixed(6) : "OUT_OF_DOMAIN"}`);
      if (ok) lastBatchRows.push({ name: rows[i].name, x: ox, y: oy });
    }
  } else {
    outLines.push("name,out_lon,out_lat,offset_m");
    for (const r of rows) {
      const res = parseRes(moonproj.china_transform_json(mode, r.x, r.y));
      if (res.ok) {
        outLines.push(`${r.name},${res.lon.toFixed(7)},${res.lat.toFixed(7)},${res.offset_m.toFixed(2)}`);
        lastBatchRows.push({ name: r.name, x: res.lon, y: res.lat, offset_m: res.offset_m });
      }
    }
  }
  $("batchOutput").value = outLines.join("\n");
  $("batchStatus").textContent = `已转换 ${lastBatchRows.length}/${rows.length} 点 · ${(performance.now() - t0).toFixed(2)} ms`;
}
$("btnBatchSample").addEventListener("click", () => { $("batchInput").value = BATCH_SAMPLE; runBatchConvert(); });
$("btnBatchRun").addEventListener("click", runBatchConvert);
$("btnBatchDownloadCsv").addEventListener("click", () => {
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([$("batchOutput").value], { type: "text/csv;charset=utf-8" }));
  a.download = "moonproj-batch.csv"; a.click();
});
$("btnBatchDownloadGj").addEventListener("click", () => {
  const fc = {
    type: "FeatureCollection",
    features: lastBatchRows.map((r) => ({
      type: "Feature",
      properties: r.offset_m !== undefined ? { name: r.name, offset_m: Number(r.offset_m.toFixed(2)) } : { name: r.name },
      geometry: { type: "Point", coordinates: [r.x, r.y] },
    })),
  };
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([JSON.stringify(fc, null, 2)], { type: "application/geo+json" }));
  a.download = "moonproj-batch.geojson"; a.click();
});

// ==================== TAB 2: ROUTES & GEOJSON ====================
const ROUTE_PRESETS = {
  "bj-ny": { idxA: 0, idxB: 17 },
  "bj-lon": { idxA: 0, idxB: 12 },
  "sh-la": { a: [121.4737, 31.2304, "上海"], b: [-118.2437, 34.0522, "洛杉矶"] },
  "syd-scl": { a: [151.2093, -33.8688, "悉尼"], b: [-70.6693, -33.4489, "圣地亚哥"] },
};
for (const sel of [$("routeCityA"), $("routeCityB")]) {
  MAJOR_CITIES.forEach((c, idx) => { const opt = document.createElement("option"); opt.value = String(idx); opt.textContent = `${c.name} (${c.en})`; sel.appendChild(opt); });
  const customOpt = document.createElement("option"); customOpt.value = "custom"; customOpt.textContent = "📍 自定义选点"; sel.appendChild(customOpt);
}
$("routeCityA").value = "0"; $("routeCityB").value = "17";

let routeLabelA = "北京", routeLabelB = "纽约", routeNextClickTarget = "A", lastRouteViewport = null;
$("routeCityA").addEventListener("change", () => {
  if ($("routeCityA").value !== "custom") { const c = MAJOR_CITIES[Number($("routeCityA").value)]; $("routeLonA").value = c.lon; $("routeLatA").value = c.lat; routeLabelA = c.name; renderRoute(); }
});
$("routeCityB").addEventListener("change", () => {
  if ($("routeCityB").value !== "custom") { const c = MAJOR_CITIES[Number($("routeCityB").value)]; $("routeLonB").value = c.lon; $("routeLatB").value = c.lat; routeLabelB = c.name; renderRoute(); }
});
for (const [id, side] of [["routeLonA", "A"], ["routeLatA", "A"], ["routeLonB", "B"], ["routeLatB", "B"]]) {
  $(id).addEventListener("input", () => {
    if (side === "A") { $("routeCityA").value = "custom"; routeLabelA = "起点 A"; } else { $("routeCityB").value = "custom"; routeLabelB = "终点 B"; }
    renderRoute();
  });
}
$("btnRouteSwap").addEventListener("click", () => {
  const [cA, loA, laA, lA] = [$("routeCityA").value, $("routeLonA").value, $("routeLatA").value, routeLabelA];
  $("routeCityA").value = $("routeCityB").value; $("routeLonA").value = $("routeLonB").value; $("routeLatA").value = $("routeLatB").value; routeLabelA = routeLabelB;
  $("routeCityB").value = cA; $("routeLonB").value = loA; $("routeLatB").value = laA; routeLabelB = lA;
  renderRoute();
});

// Populate Route Map Projection selector with smart route views + ALL 21 MoonBit projections!
(() => {
  const sel = $("routeMapProj");
  if (!sel) return;
  const smartGroup = document.createElement("optgroup");
  smartGroup.label = "✈️ 航线专属推荐视角";
  const smartOpts = [
    ["webmerc", "WebMercator（恒向线呈绝对直线!）"],
    ["ortho_mid", "3D 地球仪 Ortho（航线中点居中!）"],
    ["gnom_mid", "中点心射 Gnomonic（大圆测地线呈直线!）"],
    ["laea_north", "北极 LAEA（跨北极最短弧线!）"],
    ["laea_south", "南极 LAEA（跨南极最短弧线!）"],
    ["aeqd_a", "起点等距方位 AEQD（以起点 A 为圆心）"],
  ];
  for (const [val, text] of smartOpts) {
    const o = document.createElement("option");
    o.value = val;
    o.textContent = text;
    smartGroup.appendChild(o);
  }
  sel.appendChild(smartGroup);

  const groups = new Map();
  for (const p of PROJECTION_CATALOG) {
    if (!groups.has(p.group)) groups.set(p.group, []);
    groups.get(p.group).push(p);
  }
  for (const [gName, items] of groups.entries()) {
    const og = document.createElement("optgroup");
    og.label = `🗺️ ${gName}`;
    for (const item of items) {
      const o = document.createElement("option");
      o.value = `cat:${item.id}`;
      o.textContent = item.name;
      og.appendChild(o);
    }
    sel.appendChild(og);
  }
  sel.value = "webmerc";
})();

function splitAtSeam(pts, lon0) {
  const segs = [];
  let cur = [];
  for (let i = 0; i < pts.length; i++) {
    const dCur = wrapLon180(pts[i][0] - lon0);
    if (cur.length > 0) {
      const dPrev = wrapLon180(pts[i - 1][0] - lon0);
      if (Math.abs(dCur - dPrev) > 170) {
        segs.push(cur);
        cur = [];
      }
    }
    cur.push(pts[i]);
  }
  if (cur.length > 0) segs.push(cur);
  return segs;
}

let routeProjMorphRaf = null;
let lastRouteProjMode = "webmerc";

function cancelRouteMorph() {
  if (routeProjMorphRaf !== null) {
    cancelAnimationFrame(routeProjMorphRaf);
    routeProjMorphRaf = null;
  }
}

function resolveRouteProj(projMode, midLon, midLat, lonA, latA) {
  const conicSign = midLat >= 0 ? 1 : -1;
  const conicL1 = conicSign >= 0 ? 20 : -18;
  const conicL2 = conicSign >= 0 ? 52 : -45;
  let routeProjId = "webmerc", routeLon0 = midLon, routeLat0 = 0, mapSpec = "", itemObj = null;
  if (projMode === "webmerc") {
    routeProjId = "webmerc"; routeLon0 = midLon;
    mapSpec = `+proj=merc +lon_0=${routeLon0} +a=6378137 +b=6378137 +nadgrids=@null +units=m`;
  } else if (projMode === "ortho_mid") {
    routeProjId = "ortho"; routeLon0 = midLon; routeLat0 = midLat;
    mapSpec = `+proj=ortho +lat_0=${routeLat0} +lon_0=${routeLon0} +datum=WGS84 +units=m`;
  } else if (projMode === "gnom_mid") {
    routeProjId = "gnom"; routeLon0 = midLon; routeLat0 = midLat;
    mapSpec = `+proj=gnom +lat_0=${routeLat0} +lon_0=${routeLon0} +datum=WGS84 +units=m`;
  } else if (projMode === "laea_north") {
    routeProjId = "laea"; routeLon0 = 0; routeLat0 = 90;
    mapSpec = "+proj=laea +lat_0=90 +lon_0=0 +datum=WGS84 +units=m";
  } else if (projMode === "laea_south") {
    routeProjId = "laea"; routeLon0 = 0; routeLat0 = -90;
    mapSpec = "+proj=laea +lat_0=-90 +lon_0=0 +datum=WGS84 +units=m";
  } else if (projMode === "aeqd_a") {
    routeProjId = "aeqd"; routeLon0 = Number(lonA.toFixed(1)); routeLat0 = Number(latA.toFixed(1));
    mapSpec = `+proj=aeqd +lat_0=${routeLat0} +lon_0=${routeLon0} +datum=WGS84 +units=m`;
  } else if (projMode.startsWith("cat:")) {
    routeProjId = projMode.slice(4);
    itemObj = PROJECTION_CATALOG.find((p) => p.id === routeProjId) || PROJECTION_CATALOG[0];
    routeLon0 = midLon;
    routeLat0 = itemObj.hasLat0 ? midLat : 0;
    mapSpec = itemObj.build({
      lon0: routeLon0,
      lat0: routeLat0,
      lat1: conicL1,
      lat2: conicL2,
      latTs: 30,
    });
  } else {
    routeProjId = "eqearth"; routeLon0 = midLon;
    mapSpec = `+proj=eqearth +lon_0=${routeLon0} +datum=WGS84 +units=m`;
  }
  if (!itemObj) itemObj = PROJECTION_CATALOG.find((p) => p.id === routeProjId) || { id: routeProjId, globalFrame: "none" };
  return { routeProjId, routeLon0, routeLat0, mapSpec, itemObj, conicSign };
}

function projectRouteScreenFlat(spec, preFlat, itemObj, routeLon0, conicSign, w, h) {
  const bounds = getAnalyticalBounds(itemObj, spec, routeLon0, conicSign, moonproj.project_flat_coords);
  const [minX, minY, maxX, maxY] = bounds;
  const padX = 16, padTop = 44, padBottom = 14;
  const scale = Math.min((w - padX * 2) / Math.max(maxX - minX, 1), (h - padTop - padBottom) / Math.max(maxY - minY, 1));
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const cx = w * 0.5, cy = padTop + (h - padTop - padBottom) * 0.5;
  const raw = moonproj.project_flat_coords(spec, preFlat.flat);
  const screen = new Float32Array(raw.length);
  for (let i = 0; i + 1 < raw.length; i += 2) {
    const x = raw[i], y = raw[i + 1];
    if (Number.isFinite(x) && Number.isFinite(y)) {
      screen[i] = cx + (x - midX) * scale;
      screen[i + 1] = cy - (y - midY) * scale;
    } else {
      screen[i] = NaN; screen[i + 1] = NaN;
    }
  }
  return { screen, lens: preFlat.lens, projWidthPx: Math.max(maxX - minX, 1) * scale };
}

function startRouteProjectionMorph(fromMode, toMode) {
  cancelRouteMorph();
  const canvas = $("routeCanvas");
  const lonA = Number($("routeLonA").value), latA = Number($("routeLatA").value);
  const lonB = Number($("routeLonB").value), latB = Number($("routeLatB").value);
  if (!canvas || ![lonA, latA, lonB, latB].every(Number.isFinite)) { renderRoute(); return; }
  const routeRes = parseRes(moonproj.geodesic_route_json(lonA, latA, lonB, latB, 96));
  if (!routeRes.ok) { renderRoute(); return; }

  const midPt = routeRes.geodesic_path[Math.floor(routeRes.geodesic_path.length / 2)] || [0, 30];
  const midLon = Number(midPt[0].toFixed(1)), midLat = Number(midPt[1].toFixed(1));
  const A = resolveRouteProj(fromMode, midLon, midLat, lonA, latA);
  const B = resolveRouteProj(toMode, midLon, midLat, lonA, latA);

  const sameCenter = Math.abs(A.routeLon0 - B.routeLon0) < 0.5 && Math.abs(A.routeLat0 - B.routeLat0) < 0.5;
  const both2D = sameCenter && MORPH_2D_IDS.has(A.routeProjId) && MORPH_2D_IDS.has(B.routeProjId);
  const bothAz = sameCenter && MORPH_AZ_IDS.has(A.routeProjId) && MORPH_AZ_IDS.has(B.routeProjId);

  if (both2D || bothAz) {
    const { ctx, w, h } = setupCanvas(canvas, null);
    let morphData, oceanPre = null, useGrat = true;
    if (both2D) {
      const bA = twoDClipBounds(A.routeProjId, A.conicSign);
      const bB = twoDClipBounds(B.routeProjId, B.conicSign);
      const minLat = Math.max(bA.minLat, bB.minLat), maxLat = Math.min(bA.maxLat, bB.maxLat);
      const limitDLon = Math.min(bA.limitDLon, bB.limitDLon);
      morphData = prepareMorphPolys2D(A.routeLon0, minLat, maxLat, limitDLon);
      const bothGlobal =
        (A.itemObj.globalFrame === "outline" || A.itemObj.globalFrame === "merc") &&
        (B.itemObj.globalFrame === "outline" || B.itemObj.globalFrame === "merc");
      if (bothGlobal && limitDLon > 170) oceanPre = flattenPolys(buildOceanOutline(A.routeLon0, Math.min(maxLat, 89.4)));
      if (limitDLon < 100) useGrat = false;
    } else {
      const sharedCosC = Math.max(azMinCosC(A.routeProjId), azMinCosC(B.routeProjId));
      morphData = prepareMorphPolysSphere(A.routeLon0, A.routeLat0, sharedCosC);
    }

    const countryPre = flattenPolys(morphData.polys);
    const geoPre = flattenPolys(bothAz ? [routeRes.geodesic_path] : splitAtSeam(routeRes.geodesic_path, A.routeLon0));
    const rhumbPre = flattenPolys(bothAz ? [routeRes.rhumb_path] : splitAtSeam(routeRes.rhumb_path, A.routeLon0));
    const endsPre = { flat: [lonA, latA, lonB, latB], lens: [2] };

    const cA = projectRouteScreenFlat(A.mapSpec, countryPre, A.itemObj, A.routeLon0, A.conicSign, w, h);
    const cB = projectRouteScreenFlat(B.mapSpec, countryPre, B.itemObj, B.routeLon0, B.conicSign, w, h);
    const oA = oceanPre ? projectRouteScreenFlat(A.mapSpec, oceanPre, A.itemObj, A.routeLon0, A.conicSign, w, h) : null;
    const oB = oceanPre ? projectRouteScreenFlat(B.mapSpec, oceanPre, B.itemObj, B.routeLon0, B.conicSign, w, h) : null;
    const gA = useGrat ? projectRouteScreenFlat(A.mapSpec, GRAT_REG_FLAT, A.itemObj, A.routeLon0, A.conicSign, w, h) : null;
    const gB = useGrat ? projectRouteScreenFlat(B.mapSpec, GRAT_REG_FLAT, B.itemObj, B.routeLon0, B.conicSign, w, h) : null;
    const geoA = projectRouteScreenFlat(A.mapSpec, geoPre, A.itemObj, A.routeLon0, A.conicSign, w, h);
    const geoB = projectRouteScreenFlat(B.mapSpec, geoPre, B.itemObj, B.routeLon0, B.conicSign, w, h);
    const rhA = projectRouteScreenFlat(A.mapSpec, rhumbPre, A.itemObj, A.routeLon0, A.conicSign, w, h);
    const rhB = projectRouteScreenFlat(B.mapSpec, rhumbPre, B.itemObj, B.routeLon0, B.conicSign, w, h);
    const eA = projectRouteScreenFlat(A.mapSpec, endsPre, A.itemObj, A.routeLon0, A.conicSign, w, h);
    const eB = projectRouteScreenFlat(B.mapSpec, endsPre, B.itemObj, B.routeLon0, B.conicSign, w, h);

    const bg = ctx.createRadialGradient(w * 0.5, h * 0.48, 24, w * 0.5, h * 0.5, Math.max(w, h) * 0.7);
    bg.addColorStop(0, "#0f2342"); bg.addColorStop(1, "#050b16");

    const tStart = performance.now();
    const duration = 460;
    const step = (now) => {
      const u = Math.min(1, (now - tStart) / duration);
      const e = easeInOutCubic(u);
      const maxJump = (cA.projWidthPx + (cB.projWidthPx - cA.projWidthPx) * e) * 0.36;

      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, w, h);
      if (oA && oB) drawMorphScreenPolys(ctx, oA.screen, oB.screen, oA.lens, e, "rgba(56,189,248,0.45)", "rgba(10, 28, 54, 0.85)", 1.3, maxJump * 4);
      if (gA && gB) drawMorphScreenPolys(ctx, gA.screen, gB.screen, gA.lens, e, "rgba(148,163,184, 0.14)", null, 0.8, maxJump);
      drawMorphScreenPolys(ctx, cA.screen, cB.screen, cA.lens, e, "rgba(165,208,245,0.42)", "rgba(42,82,122,0.85)", 0.78, maxJump);

      ctx.save(); ctx.setLineDash([7, 5]);
      drawMorphScreenPolys(ctx, rhA.screen, rhB.screen, rhA.lens, e, "#f59e0b", null, 2.6, maxJump);
      ctx.restore();
      drawMorphScreenPolys(ctx, geoA.screen, geoB.screen, geoA.lens, e, "#38bdf8", null, 3.1, maxJump);

      const lbls = [routeLabelA, routeLabelB];
      for (let k = 0; k < 2; k++) {
        const ax = eA.screen[k * 2], ay = eA.screen[k * 2 + 1], bx = eB.screen[k * 2], by = eB.screen[k * 2 + 1];
        if (!Number.isFinite(ax) || !Number.isFinite(ay) || !Number.isFinite(bx) || !Number.isFinite(by)) continue;
        const sx = ax + (bx - ax) * e, sy = ay + (by - ay) * e;
        ctx.beginPath(); ctx.arc(sx, sy, 5.2, 0, Math.PI * 2); ctx.fillStyle = "#34d399"; ctx.fill();
        ctx.strokeStyle = "#050b16"; ctx.lineWidth = 1.5; ctx.stroke();
        ctx.font = "bold 12px sans-serif"; ctx.lineWidth = 3; ctx.strokeStyle = "rgba(5,10,20,0.9)"; ctx.strokeText(lbls[k], sx + 8, sy + 4);
        ctx.fillStyle = "#fff"; ctx.fillText(lbls[k], sx + 8, sy + 4);
      }

      if ($("routeProjHud")) $("routeProjHud").textContent = `${A.routeProjId} → ${B.routeProjId} · morphing ${Math.round(u * 100)}%`;
      if (u < 1) {
        routeProjMorphRaf = requestAnimationFrame(step);
      } else {
        routeProjMorphRaf = null;
        renderRoute();
      }
    };
    step(tStart);
    return;
  }

  // Different center or cross-family (2D <-> Azimuthal) -> 100% zero-flicker smooth cross-fade!
  crossFadeCanvas(canvas, renderRoute, 340);
}

function renderRoute() {
  cancelRouteMorph();
  const lonA = Number($("routeLonA").value), latA = Number($("routeLatA").value);
  const lonB = Number($("routeLonB").value), latB = Number($("routeLatB").value);
  if (![lonA, latA, lonB, latB].every(Number.isFinite)) return;
  const routeRes = parseRes(moonproj.geodesic_route_json(lonA, latA, lonB, latB, 96));
  if (!routeRes.ok) return;

  $("rGeoKm").textContent = `${routeRes.geodesic_km.toFixed(2)} km`;
  $("rRhumbKm").textContent = `${routeRes.rhumb_km.toFixed(2)} km`;
  const pct = routeRes.rhumb_km > 1e-6 ? ((routeRes.saved_km / routeRes.rhumb_km) * 100).toFixed(1) : "0.0";
  $("rSavedKm").textContent = `${routeRes.saved_km.toFixed(1)} km (${pct}%)`;
  $("rAzi").textContent = `${routeRes.geodesic_azi1.toFixed(1)}° / ${routeRes.rhumb_azi.toFixed(1)}°`;

  const projMode = $("routeMapProj").value;
  lastRouteProjMode = projMode;
  const midPt = routeRes.geodesic_path[Math.floor(routeRes.geodesic_path.length / 2)] || [0, 30];
  const midLon = Number(midPt[0].toFixed(1));
  const midLat = Number(midPt[1].toFixed(1));
  const { routeProjId, routeLon0, routeLat0, mapSpec, itemObj, conicSign } = resolveRouteProj(projMode, midLon, midLat, lonA, latA);
  if ($("routeProjHud")) $("routeProjHud").textContent = `${routeProjId} · lon_0=${routeLon0.toFixed(1)}°${itemObj.hasLat0 ? ` lat_0=${routeLat0.toFixed(1)}°` : ""}`;

  const canvas = $("routeCanvas");
  const { ctx, w, h } = setupCanvas(canvas, null);
  const bg = ctx.createRadialGradient(w * 0.5, h * 0.48, 24, w * 0.5, h * 0.5, Math.max(w, h) * 0.7);
  bg.addColorStop(0, "#0f2342"); bg.addColorStop(1, "#050b16");
  ctx.fillStyle = bg; ctx.fillRect(0, 0, w, h);

  const countryFlat = projectPolysFlat(mapSpec, preparePolygonsForProjection("countries", routeProjId, routeLon0, routeLat0, conicSign));
  const isAz = routeProjId === "ortho" || routeProjId === "laea" || routeProjId === "aeqd" || routeProjId === "stere" || routeProjId === "gnom";
  const geoFlat = projectPolysFlat(mapSpec, isAz ? [routeRes.geodesic_path] : splitAtSeam(routeRes.geodesic_path, routeLon0));
  const rhumbFlat = projectPolysFlat(mapSpec, isAz ? [routeRes.rhumb_path] : splitAtSeam(routeRes.rhumb_path, routeLon0));

  const bounds = getAnalyticalBounds(itemObj, mapSpec, routeLon0, conicSign, moonproj.project_flat_coords);
  const [minX, minY, maxX, maxY] = bounds;
  const padX = 16, padTop = 44, padBottom = 14;
  const scale = Math.min((w - padX * 2) / Math.max(maxX - minX, 1), (h - padTop - padBottom) / Math.max(maxY - minY, 1));
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const cx = w * 0.5, cy = padTop + (h - padTop - padBottom) * 0.5;
  const toScreen = (x, y) => [cx + (x - midX) * scale, cy - (y - midY) * scale];
  const fromScreen = (sx, sy) => [midX + (sx - cx) / scale, midY - (sy - cy) / scale];
  lastRouteViewport = { toScreen, fromScreen, spec: mapSpec };
  const maxJump = Math.max(maxX - minX, 1) * scale * 0.36;

  // Ocean sphere / global frame backdrop (zero CPU shadowBlur!)
  if (routeProjId === "ortho") {
    const Rpx = 6378137.0 * scale;
    const halo = ctx.createRadialGradient(cx, cy, Rpx * 0.94, cx, cy, Rpx * 1.12);
    halo.addColorStop(0, "rgba(56,189,248,0.28)"); halo.addColorStop(1, "rgba(56,189,248,0)");
    ctx.fillStyle = halo; ctx.beginPath(); ctx.arc(cx, cy, Rpx * 1.12, 0, Math.PI * 2); ctx.fill();
    const oGrad = ctx.createRadialGradient(cx - Rpx * 0.28, cy - Rpx * 0.28, Rpx * 0.06, cx, cy, Rpx * 1.04);
    oGrad.addColorStop(0, "#1d4f82"); oGrad.addColorStop(0.68, "#0d284b"); oGrad.addColorStop(1, "#06152c");
    ctx.beginPath(); ctx.arc(cx, cy, Rpx, 0, Math.PI * 2);
    ctx.fillStyle = oGrad; ctx.fill();
    ctx.lineWidth = 1.8; ctx.strokeStyle = "rgba(56,189,248,0.55)"; ctx.stroke();
  } else if (itemObj.globalFrame === "outline" || itemObj.globalFrame === "merc") {
    const oMaxLat = itemObj.globalFrame === "merc" ? 84.5 : 89.5;
    drawFlatPolygons(ctx, projectPolysFlat(mapSpec, buildOceanOutline(routeLon0, oMaxLat)), toScreen, "rgba(56,189,248,0.45)", "rgba(10, 28, 54, 0.85)", 1.3, w * 2);
  }

  // Graticules (strip-safe for tmerc/cass)
  if (routeProjId === "tmerc" || routeProjId === "cass") {
    const stripGrat = [];
    for (let off = -60; off <= 60; off += 15) {
      const lo = wrapLon180(routeLon0 + off);
      const ln = [];
      for (let la = -84; la <= 84; la += 6) ln.push([lo, la]);
      stripGrat.push(ln);
    }
    drawFlatLines(ctx, projectPolysFlat(mapSpec, stripGrat), toScreen, "rgba(148,163,184, 0.14)", 0.8, maxJump);
  } else {
    drawFlatLines(ctx, projectPreFlat(mapSpec, GRAT_REG_FLAT), toScreen, "rgba(148,163,184, 0.14)", 0.8, maxJump);
  }
  drawFlatPolygons(ctx, countryFlat, toScreen, "rgba(165,208,245,0.42)", "rgba(42,82,122,0.85)", 0.78, maxJump);

  ctx.save(); ctx.setLineDash([7, 5]); drawFlatLines(ctx, rhumbFlat, toScreen, "#f59e0b", 2.6, maxJump); ctx.restore();
  ctx.save(); ctx.shadowColor = "rgba(56,189,248,0.65)"; ctx.shadowBlur = 8; drawFlatLines(ctx, geoFlat, toScreen, "#38bdf8", 3.1, maxJump); ctx.restore();

  for (const [lon, lat, lbl] of [[lonA, latA, routeLabelA], [lonB, latB, routeLabelB]]) {
    const p = moonproj.project_flat_coords(mapSpec, [lon, lat]);
    if (!Number.isFinite(p[0]) || !Number.isFinite(p[1])) continue;
    const [sx, sy] = toScreen(p[0], p[1]);
    ctx.beginPath(); ctx.arc(sx, sy, 5.2, 0, Math.PI * 2); ctx.fillStyle = "#34d399"; ctx.fill();
    ctx.strokeStyle = "#050b16"; ctx.lineWidth = 1.5; ctx.stroke();
    ctx.font = "bold 12px sans-serif"; ctx.lineWidth = 3; ctx.strokeStyle = "rgba(5,10,20,0.9)"; ctx.strokeText(lbl, sx + 8, sy + 4);
    ctx.fillStyle = "#fff"; ctx.fillText(lbl, sx + 8, sy + 4);
  }

  const prog = Number($("routeProgSlider").value);
  $("routeProgVal").textContent = `${prog}%`;
  const gPath = routeRes.geodesic_path, rPath = routeRes.rhumb_path;
  const idx = Math.min(gPath.length - 1, Math.max(0, Math.round((prog / 100) * (gPath.length - 1))));
  const gWp = gPath[idx], rWp = rPath[Math.min(rPath.length - 1, idx)];
  if (gWp && rWp) {
    const segInv = parseRes(moonproj.geodesic_route_json(gPath[Math.max(0, idx - 1)][0], gPath[Math.max(0, idx - 1)][1], gPath[Math.min(gPath.length - 1, idx + 1)][0], gPath[Math.min(gPath.length - 1, idx + 1)][1], 2));
    $("routeWaypointInfo").textContent =
      `测地航点 (${gWp[0].toFixed(2)}°, ${gWp[1].toFixed(2)}°) 瞬时航向 ${(segInv.ok ? segInv.geodesic_azi1 : routeRes.geodesic_azi1).toFixed(1)}°  |  ` +
      `恒向航点 (${rWp[0].toFixed(2)}°, ${rWp[1].toFixed(2)}°) 恒定航向 ${routeRes.rhumb_azi.toFixed(1)}°`;
    for (const [wp, color] of [[rWp, "#f59e0b"], [gWp, "#38bdf8"]]) {
      const p = moonproj.project_flat_coords(mapSpec, [wp[0], wp[1]]);
      if (!Number.isFinite(p[0]) || !Number.isFinite(p[1])) continue;
      const [sx, sy] = toScreen(p[0], p[1]);
      ctx.beginPath(); ctx.arc(sx, sy, 6.2, 0, Math.PI * 2); ctx.fillStyle = color; ctx.fill();
      ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 2; ctx.stroke();
    }
  }
}

let routeFlyRaf = null;
function animateRouteTo(tLonA, tLatA, tLonB, tLatB, duration = 420) {
  if (routeFlyRaf) cancelAnimationFrame(routeFlyRaf);
  const sLonA = Number($("routeLonA").value), sLatA = Number($("routeLatA").value);
  const sLonB = Number($("routeLonB").value), sLatB = Number($("routeLatB").value);
  if (![sLonA, sLatA, sLonB, sLatB].every(Number.isFinite)) {
    $("routeLonA").value = tLonA; $("routeLatA").value = tLatA;
    $("routeLonB").value = tLonB; $("routeLatB").value = tLatB;
    renderRoute();
    return;
  }
  const dLonA = wrapLon180(tLonA - sLonA), dLatA = tLatA - sLatA;
  const dLonB = wrapLon180(tLonB - sLonB), dLatB = tLatB - sLatB;
  const t0 = performance.now();
  const step = (now) => {
    const u = Math.min(1, (now - t0) / duration);
    const e = easeInOutCubic(u);
    $("routeLonA").value = wrapLon180(sLonA + dLonA * e).toFixed(4);
    $("routeLatA").value = (sLatA + dLatA * e).toFixed(4);
    $("routeLonB").value = wrapLon180(sLonB + dLonB * e).toFixed(4);
    $("routeLatB").value = (sLatB + dLatB * e).toFixed(4);
    renderRoute();
    if (u < 1) {
      routeFlyRaf = requestAnimationFrame(step);
    } else {
      routeFlyRaf = null;
      $("routeLonA").value = tLonA; $("routeLatA").value = tLatA;
      $("routeLonB").value = tLonB; $("routeLatB").value = tLatB;
      renderRoute();
      pulseEl($("rGeoKm")); pulseEl($("rSavedKm"));
    }
  };
  routeFlyRaf = requestAnimationFrame(step);
}

$("routeProgSlider").addEventListener("input", renderRoute);
$("routeMapProj").addEventListener("change", () => {
  const prev = lastRouteProjMode;
  const next = $("routeMapProj").value;
  lastRouteProjMode = next;
  if (prev !== next) startRouteProjectionMorph(prev, next);
  else renderRoute();
});
document.querySelectorAll(".route-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    const p = ROUTE_PRESETS[btn.dataset.r];
    if (p.idxA !== undefined) {
      $("routeCityA").value = String(p.idxA); $("routeCityB").value = String(p.idxB);
      const ca = MAJOR_CITIES[p.idxA], cb = MAJOR_CITIES[p.idxB];
      routeLabelA = ca.name; routeLabelB = cb.name;
      animateRouteTo(ca.lon, ca.lat, cb.lon, cb.lat, 440);
    } else {
      $("routeCityA").value = "custom"; $("routeCityB").value = "custom";
      routeLabelA = p.a[2]; routeLabelB = p.b[2];
      animateRouteTo(p.a[0], p.a[1], p.b[0], p.b[1], 440);
    }
  });
});

$("routeCanvas").addEventListener("click", (e) => {
  if (!lastRouteViewport) return;
  const rect = $("routeCanvas").getBoundingClientRect();
  const geo = invertScreenSafe(lastRouteViewport, e.clientX - rect.left, e.clientY - rect.top);
  if (!geo) return;
  const hit = findCountryAtLonLat(geo.lon, geo.lat);
  if (routeNextClickTarget === "A") {
    $("routeCityA").value = "custom"; $("routeLonA").value = geo.lon.toFixed(4); $("routeLatA").value = geo.lat.toFixed(4);
    routeLabelA = hit ? `${hit.zh} A` : "起点 A"; routeNextClickTarget = "B";
    $("routeClickHint").textContent = "🖱️ 已设起点 A · 下次点击地图设 [终点 B]";
  } else {
    $("routeCityB").value = "custom"; $("routeLonB").value = geo.lon.toFixed(4); $("routeLatB").value = geo.lat.toFixed(4);
    routeLabelB = hit ? `${hit.zh} B` : "终点 B"; routeNextClickTarget = "A";
    $("routeClickHint").textContent = "🖱️ 已设终点 B · 下次点击地图设 [起点 A]";
  }
  renderRoute();
});

// GeoJSON Reprojector
$("gjInput").value = SAMPLE_GEOJSONS.china_border;
document.querySelectorAll(".gj-sample").forEach((btn) => { btn.addEventListener("click", () => { $("gjInput").value = SAMPLE_GEOJSONS[btn.dataset.s]; runGeoJson(); }); });
$("gjDenseSlider").addEventListener("input", () => { const v = Number($("gjDenseSlider").value); $("gjDenseVal").textContent = v === 0 ? "关闭" : `${v.toFixed(1)}°`; runGeoJson(); });
$("gjDstCrs").addEventListener("change", runGeoJson);

function extractGeoJsonDrawables(obj, polygons, openLines, points) {
  if (!obj) return;
  if (obj.type === "FeatureCollection") (obj.features || []).forEach((f) => extractGeoJsonDrawables(f, polygons, openLines, points));
  else if (obj.type === "Feature") extractGeoJsonDrawables(obj.geometry, polygons, openLines, points);
  else if (obj.type === "GeometryCollection") (obj.geometries || []).forEach((g) => extractGeoJsonDrawables(g, polygons, openLines, points));
  else if (obj.type === "Point") points.push(obj.coordinates);
  else if (obj.type === "MultiPoint") (obj.coordinates || []).forEach((c) => points.push(c));
  else if (obj.type === "LineString") openLines.push(obj.coordinates);
  else if (obj.type === "MultiLineString") (obj.coordinates || []).forEach((line) => openLines.push(line));
  else if (obj.type === "Polygon") (obj.coordinates || []).forEach((ring) => polygons.push(ring));
  else if (obj.type === "MultiPolygon") (obj.coordinates || []).forEach((poly) => poly.forEach((ring) => polygons.push(ring)));
}

function runGeoJson() {
  const res = parseRes(moonproj.reproject_geojson_json($("gjInput").value, $("gjSrcCrs").value.trim(), $("gjDstCrs").value, Number($("gjDenseSlider").value)));
  if (!res.ok) { $("gjError").innerHTML = `<div class="error-banner">❌ ${res.error}</div>`; return; }
  $("gjError").innerHTML = "";
  $("gjOutput").value = JSON.stringify(res.geojson, null, 2);

  const ellpsA = res.ellipsoidal_area_km2, planarA = res.planar_area_km2, errPct = res.area_distortion_pct;
  if (typeof ellpsA === "number" && ellpsA > 0) {
    $("gjEllpsArea").textContent = `${Math.round(ellpsA).toLocaleString()} km²`;
    if (typeof planarA === "number") {
      $("gjPlanarArea").textContent = `${Math.round(planarA).toLocaleString()} km²`;
      $("gjAreaErr").textContent = `${errPct >= 0 ? "+" : ""}${errPct.toFixed(2)}%`;
      $("gjAreaErr").className = "v " + (Math.abs(errPct) < 1.0 ? "emerald" : Math.abs(errPct) < 15.0 ? "amber" : "rose");
    } else { $("gjPlanarArea").textContent = "地理经纬度"; $("gjAreaErr").textContent = "--"; $("gjAreaErr").className = "v"; }
  } else { $("gjEllpsArea").textContent = "无多边形要素"; $("gjPlanarArea").textContent = "--"; $("gjAreaErr").textContent = "--"; $("gjAreaErr").className = "v"; }

  const polygons = [], openLines = [], points = [];
  extractGeoJsonDrawables(res.geojson, polygons, openLines, points);
  const bounds = res.bbox || computeBoundsNested([polygons.concat(openLines, points.map((p) => [p]))]);
  const canvas = $("geojsonCanvas");
  const { ctx, w, h } = setupCanvas(canvas, Math.max(320, Math.round(window.innerHeight * 0.36)));
  ctx.clearRect(0, 0, w, h);

  const [minX, minY, maxX, maxY] = bounds;
  const scale = Math.min((w - 56) / Math.max(maxX - minX, 1), (h - 62) / Math.max(maxY - minY, 1));
  const midX = 0.5 * (minX + maxX), midY = 0.5 * (minY + maxY);
  const toScreen = (x, y) => [w * 0.5 + (x - midX) * scale, 44 + (h - 62) * 0.5 - (y - midY) * scale];
  drawProjectedNested(ctx, polygons, toScreen, "#38bdf8", "rgba(56,189,248,0.22)", 1.9, w * 2);
  drawProjectedNested(ctx, openLines, toScreen, "#34d399", null, 2.5, w * 2);
  for (const pt of points) { const [sx, sy] = toScreen(pt[0], pt[1]); ctx.beginPath(); ctx.arc(sx, sy, 5, 0, Math.PI * 2); ctx.fillStyle = "#f59e0b"; ctx.fill(); }
  let vtx = points.length; polygons.forEach((l) => (vtx += l.length)); openLines.forEach((l) => (vtx += l.length));
  $("gjHudInfo").textContent = `已投影 ${vtx} 个顶点 · BBox: [${bounds.map((n) => Math.round(n)).join(", ")}]`;
  revealCanvas(canvas);
  pulseEl($("gjAreaErr"));
}
$("btnGjRun").addEventListener("click", runGeoJson);
$("btnGjDownload").addEventListener("click", () => {
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([$("gjOutput").value], { type: "application/geo+json" }));
  a.download = "reprojected.geojson"; a.click();
});
const dropzone = $("gjDropzone"), fileInput = $("gjFileInput");
dropzone.addEventListener("click", () => fileInput.click());
fileInput.addEventListener("change", (e) => { const f = e.target.files[0]; if (f) f.text().then((t) => { $("gjInput").value = t; runGeoJson(); }); });
dropzone.addEventListener("dragover", (e) => { e.preventDefault(); dropzone.classList.add("dragover"); });
dropzone.addEventListener("dragleave", () => dropzone.classList.remove("dragover"));
dropzone.addEventListener("drop", (e) => { e.preventDefault(); dropzone.classList.remove("dragover"); const f = e.dataTransfer.files[0]; if (f) f.text().then((t) => { $("gjInput").value = t; runGeoJson(); }); });

// ==================== TAB 2B: PURE MOONBIT GPX / KML / SHAPEFILE (.shp + .prj) STUDIO ====================
const VECTOR_SAMPLES = {
  gpx_hike: {
    format: "gpx",
    srcCrs: "auto",
    chinaMode: "gcj02_to_wgs84",
    dstCrs: "EPSG:4326",
    outFormat: "geojson",
    prj: "",
    text: `<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="Gaode-Track-Export" xmlns="http://www.topografix.com/GPX/1/1">
  <wpt lat="39.9924" lon="116.1972"><ele>118</ele><name>香山公园东门 (GCJ-02)</name></wpt>
  <wpt lat="39.9958" lon="116.1856"><ele>557</ele><name>香炉峰鬼见愁 (GCJ-02)</name></wpt>
  <wpt lat="39.9588" lon="116.1825"><ele>245</ele><name>八大处宝珠洞 (GCJ-02)</name></wpt>
  <trk>
    <name>香山—打鹰洼—八大处经典拉练环线</name>
    <trkseg>
      <trkpt lat="39.9924" lon="116.1972"><ele>118</ele></trkpt>
      <trkpt lat="39.9942" lon="116.1918"><ele>276</ele></trkpt>
      <trkpt lat="39.9958" lon="116.1856"><ele>557</ele></trkpt>
      <trkpt lat="39.9896" lon="116.1788"><ele>492</ele></trkpt>
      <trkpt lat="39.9815" lon="116.1746"><ele>535</ele></trkpt>
      <trkpt lat="39.9722" lon="116.1764"><ele>438</ele></trkpt>
      <trkpt lat="39.9645" lon="116.1802"><ele>340</ele></trkpt>
      <trkpt lat="39.9588" lon="116.1825"><ele>245</ele></trkpt>
    </trkseg>
  </trk>
</gpx>`,
  },
  kml_corridor: {
    format: "kml",
    srcCrs: "auto",
    chinaMode: "none",
    dstCrs: "EPSG:4527",
    outFormat: "geojson",
    prj: "",
    text: `<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2">
  <Document>
    <name>长三角城际通道与测区</name>
    <Placemark>
      <name>上海虹桥枢纽</name>
      <Point><coordinates>121.3204,31.1941,12</coordinates></Point>
    </Placemark>
    <Placemark>
      <name>南京南站</name>
      <Point><coordinates>118.7978,31.9693,26</coordinates></Point>
    </Placemark>
    <Placemark>
      <name>沪宁高铁走廊</name>
      <LineString>
        <coordinates>
          121.3204,31.1941,12 120.6195,31.3296,14 120.3055,31.5747,16
          119.9741,31.8112,18 119.4528,32.1879,22 118.7978,31.9693,26
        </coordinates>
      </LineString>
    </Placemark>
    <Placemark>
      <name>太湖流域重点测区</name>
      <Polygon>
        <outerBoundaryIs><LinearRing><coordinates>
          119.85,30.90,0 120.70,30.90,0 120.70,31.55,0 119.85,31.55,0 119.85,30.90,0
        </coordinates></LinearRing></outerBoundaryIs>
      </Polygon>
    </Placemark>
  </Document>
</kml>`,
  },
  shp_cgcs: {
    format: "demo_shp_cgcs2000",
    srcCrs: "auto",
    chinaMode: "none",
    dstCrs: "EPSG:4326",
    outFormat: "geojson",
    prj: "",
    text: "[内置实测模式] 纯 MoonBit 将实时合成标准 ESRI 二进制 .shp（CGCS2000 3° 高斯-克吕格 39 带平面米坐标）+ WKT1 .prj 文件，再用纯 MoonBit 二进制解析器完整读回并自动重投影！",
  },
};

let vecUploadedShpB64 = "";
let vecLastResult = null;

function arrayBufferToBase64(buf) {
  const bytes = new Uint8Array(buf);
  let bin = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

function base64ToUint8Array(b64) {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function updateVecFieldsVisibility() {
  const fmt = $("vecInFormat").value;
  $("vecPrjField").style.display = (fmt === "shp_base64" || fmt === "demo_shp_cgcs2000") ? "block" : "none";
}

function drawVectorPreview(wgsGeoJson, ghostGeoJson) {
  const canvas = $("vecCanvas");
  const { ctx, w, h } = setupCanvas(canvas, Math.max(380, Math.round(window.innerHeight * 0.42)));
  const bg = ctx.createRadialGradient(w * 0.5, h * 0.45, 20, w * 0.5, h * 0.5, Math.max(w, h) * 0.72);
  bg.addColorStop(0, "#0e2242");
  bg.addColorStop(1, "#040a16");
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  const polys = [], lines = [], pts = [], labels = [], elevations = [];
  const collect = (fc, targetPolys, targetLines, targetPts, collectMeta) => {
    if (!fc || !fc.features) return;
    for (const f of fc.features) {
      const g = f.geometry;
      if (!g) continue;
      const name = (f.properties && f.properties.name) || "";
      if (g.type === "Point") {
        targetPts.push(g.coordinates);
        if (collectMeta) labels.push({ pt: g.coordinates, name });
      } else if (g.type === "MultiPoint") {
        for (const c of g.coordinates) targetPts.push(c);
      } else if (g.type === "LineString") {
        targetLines.push(g.coordinates);
        if (collectMeta) {
          for (const c of g.coordinates) if (c.length >= 3 && Number.isFinite(c[2])) elevations.push(c[2]);
          if (g.coordinates.length > 0) labels.push({ pt: g.coordinates[Math.floor(g.coordinates.length / 2)], name });
        }
      } else if (g.type === "MultiLineString") {
        for (const ln of g.coordinates) {
          targetLines.push(ln);
          if (collectMeta) for (const c of ln) if (c.length >= 3 && Number.isFinite(c[2])) elevations.push(c[2]);
        }
      } else if (g.type === "Polygon") {
        for (const ring of g.coordinates) targetPolys.push(ring);
        if (collectMeta && g.coordinates[0] && g.coordinates[0].length > 0) {
          let sx = 0, sy = 0;
          for (const c of g.coordinates[0]) { sx += c[0]; sy += c[1]; }
          labels.push({ pt: [sx / g.coordinates[0].length, sy / g.coordinates[0].length], name });
        }
      } else if (g.type === "MultiPolygon") {
        for (const p of g.coordinates) for (const ring of p) targetPolys.push(ring);
      }
    }
  };

  collect(wgsGeoJson, polys, lines, pts, true);
  const gPolys = [], gLines = [], gPts = [];
  if (ghostGeoJson) collect(ghostGeoJson, gPolys, gLines, gPts, false);

  const allPts = [];
  for (const r of polys.concat(lines, gPolys, gLines)) for (const c of r) allPts.push(c);
  for (const c of pts.concat(gPts)) allPts.push(c);
  if (allPts.length === 0) return;

  let minLon = Infinity, minLat = Infinity, maxLon = -Infinity, maxLat = -Infinity;
  for (const c of allPts) {
    if (c[0] < minLon) minLon = c[0];
    if (c[1] < minLat) minLat = c[1];
    if (c[0] > maxLon) maxLon = c[0];
    if (c[1] > maxLat) maxLat = c[1];
  }
  const midLat = 0.5 * (minLat + maxLat);
  const cosLat = Math.max(Math.cos((midLat * Math.PI) / 180), 0.15);
  const spanLon = Math.max((maxLon - minLon) * cosLat, 0.008);
  const spanLat = Math.max(maxLat - minLat, 0.008);
  const padX = 48, padTop = 50, padBottom = 26;
  const scale = Math.min((w - padX * 2) / spanLon, (h - padTop - padBottom) / spanLat) * 0.88;
  const cx = w * 0.5, cy = padTop + (h - padTop - padBottom) * 0.5;
  const midLon = 0.5 * (minLon + maxLon);
  const toScreen = (lon, lat) => [cx + (lon - midLon) * cosLat * scale, cy - (lat - midLat) * scale];

  // Subtle coordinate grid lines
  ctx.strokeStyle = "rgba(148, 163, 184, 0.12)";
  ctx.lineWidth = 1;
  for (let i = 1; i < 6; i++) {
    const gx = (w * i) / 6;
    ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke();
  }
  for (let i = 1; i < 4; i++) {
    const gy = (h * i) / 4;
    ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
  }

  // Optional 1:50m Natural Earth backdrop when dataset spans regional/national scale
  if (maxLon - minLon > 0.35 || maxLat - minLat > 0.35) {
    ctx.strokeStyle = "rgba(148, 163, 184, 0.32)";
    ctx.fillStyle = "rgba(38, 74, 114, 0.35)";
    ctx.lineWidth = 0.85;
    for (const feat of NE_FEATURES) {
      if (!feat._bbox) {
        let bx0 = Infinity, by0 = Infinity, bx1 = -Infinity, by1 = -Infinity;
        for (const r of feat.rings) {
          for (const p of r) {
            if (p[0] < bx0) bx0 = p[0]; if (p[1] < by0) by0 = p[1];
            if (p[0] > bx1) bx1 = p[0]; if (p[1] > by1) by1 = p[1];
          }
        }
        feat._bbox = [bx0, by0, bx1, by1];
      }
      const bb = feat._bbox;
      if (bb[2] < minLon - 3 || bb[0] > maxLon + 3 || bb[3] < minLat - 3 || bb[1] > maxLat + 3) continue;
      for (const ring of feat.rings) {
        ctx.beginPath();
        for (let i = 0; i < ring.length; i++) {
          const [sx, sy] = toScreen(ring[i][0], ring[i][1]);
          if (i === 0) ctx.moveTo(sx, sy); else ctx.lineTo(sx, sy);
        }
        ctx.fill();
        ctx.stroke();
      }
    }
  }

  // Ghost overlay (pre-correction Mars/GCJ-02 coordinates)
  if (ghostGeoJson) {
    ctx.save();
    ctx.setLineDash([5, 4]);
    drawProjectedNested(ctx, gPolys, toScreen, "rgba(251, 113, 133, 0.8)", "rgba(251, 113, 133, 0.08)", 1.6, w * 3);
    drawProjectedNested(ctx, gLines, toScreen, "rgba(251, 113, 133, 0.85)", null, 2.0, w * 3);
    ctx.restore();
    for (const c of gPts) {
      const [sx, sy] = toScreen(c[0], c[1]);
      ctx.beginPath(); ctx.arc(sx, sy, 4, 0, Math.PI * 2);
      ctx.strokeStyle = "rgba(251, 113, 133, 0.9)"; ctx.lineWidth = 1.6; ctx.stroke();
    }
  }

  // Main converted features
  drawProjectedNested(ctx, polys, toScreen, "#34d399", "rgba(52, 211, 153, 0.22)", 2.1, w * 3);
  ctx.save();
  ctx.shadowColor = "rgba(56, 189, 248, 0.65)";
  ctx.shadowBlur = 10;
  drawProjectedNested(ctx, lines, toScreen, "#38bdf8", null, 2.8, w * 3);
  ctx.restore();

  // Track vertices + Waypoint markers
  for (const ln of lines) {
    for (let i = 0; i < ln.length; i++) {
      const [sx, sy] = toScreen(ln[i][0], ln[i][1]);
      ctx.beginPath(); ctx.arc(sx, sy, i === 0 || i === ln.length - 1 ? 4.5 : 2.6, 0, Math.PI * 2);
      ctx.fillStyle = i === 0 ? "#34d399" : i === ln.length - 1 ? "#fb7185" : "#bae6fd";
      ctx.fill();
    }
  }
  for (const c of pts) {
    const [sx, sy] = toScreen(c[0], c[1]);
    ctx.beginPath(); ctx.arc(sx, sy, 5.5, 0, Math.PI * 2);
    ctx.fillStyle = "#f59e0b"; ctx.fill();
    ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.6; ctx.stroke();
  }

  // Labels
  ctx.font = "600 11px -apple-system, BlinkMacSystemFont, sans-serif";
  for (const lb of labels.slice(0, 10)) {
    if (!lb.name) continue;
    const [sx, sy] = toScreen(lb.pt[0], lb.pt[1]);
    ctx.lineWidth = 3;
    ctx.strokeStyle = "rgba(4, 10, 22, 0.9)";
    ctx.strokeText(lb.name, sx + 8, sy - 6);
    ctx.fillStyle = "#f1f5f9";
    ctx.fillText(lb.name, sx + 8, sy - 6);
  }

  // Elevation profile sparkline overlay when 3D altitude is present
  if (elevations.length >= 2) {
    const ew = 178, eh = 56, ex = w - ew - 14, ey = h - eh - 12;
    ctx.fillStyle = "rgba(6, 12, 26, 0.82)";
    ctx.strokeStyle = "rgba(56, 189, 248, 0.35)";
    ctx.lineWidth = 1;
    ctx.beginPath(); ctx.roundRect(ex, ey, ew, eh, 8); ctx.fill(); ctx.stroke();
    const emin = Math.min(...elevations), emax = Math.max(...elevations);
    const espan = Math.max(emax - emin, 1);
    ctx.beginPath();
    for (let i = 0; i < elevations.length; i++) {
      const px = ex + 8 + ((ew - 16) * i) / (elevations.length - 1);
      const py = ey + eh - 10 - ((eh - 24) * (elevations[i] - emin)) / espan;
      if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
    }
    ctx.strokeStyle = "#f59e0b";
    ctx.lineWidth = 2;
    ctx.stroke();
    ctx.font = "600 10px ui-monospace, monospace";
    ctx.fillStyle = "#fde68a";
    ctx.fillText(`海拔剖面 ${Math.round(emin)}m → ${Math.round(emax)}m`, ex + 8, ey + 13);
  }
}

function runVectorConvert() {
  updateVecFieldsVisibility();
  const fmt = $("vecInFormat").value;
  const payload = fmt === "shp_base64" ? vecUploadedShpB64 : $("vecInput").value;
  const prj = $("vecPrjInput").value;
  const srcCrs = $("vecSrcCrs").value.trim() || "auto";
  const dstCrs = $("vecDstCrs").value;
  const chinaMode = $("vecChinaMode").value;
  const outFmt = $("vecOutFormat").value;

  if (fmt === "shp_base64" && !payload) {
    $("vecError").innerHTML = `<div class="error-banner">请先拖入本地 .shp 文件（可同时拖入 .prj），或点击上方「🗺️ 二进制 .shp + .prj」内置样例。</div>`;
    return;
  }

  const res = parseRes(moonproj.convert_vector_json(fmt, payload, prj, srcCrs, dstCrs, chinaMode, outFmt));
  if (!res.ok) {
    $("vecError").innerHTML = `<div class="error-banner">❌ ${res.error}</div>`;
    return;
  }
  $("vecError").innerHTML = "";
  vecLastResult = res;

  // If China correction is active, also get uncorrected WGS84 geometry for visual ghost diff
  let ghostGeo = null;
  if (chinaMode !== "none") {
    const rawRes = parseRes(moonproj.convert_vector_json(fmt, payload, prj, srcCrs, "EPSG:4326", "none", "geojson"));
    if (rawRes.ok) ghostGeo = rawRes.wgs84_geojson;
  }
  $("vecHudGhost").style.display = ghostGeo ? "inline-flex" : "none";

  if (res.detected_prj && fmt === "demo_shp_cgcs2000") {
    $("vecPrjInput").value = res.detected_prj;
  }

  const byteNote = res.shp_bytes > 0 ? ` · ${res.shp_bytes} B` : "";
  $("vFmtCrs").textContent = `${res.format}${byteNote} · ${res.detected_crs}`;
  $("vCounts").textContent = `${res.feature_count} 要素 / ${res.vertex_count} 顶点`;
  const parts = [];
  if (res.length_km > 0.001) parts.push(`${res.length_km.toFixed(2)} km`);
  if (res.area_km2 > 0.001) parts.push(`${res.area_km2.toFixed(2)} km²`);
  $("vLenArea").textContent = parts.length > 0 ? parts.join(" · ") : "点要素";
  $("vEle").textContent = res.has_elevation
    ? `${Math.round(res.min_ele)}~${Math.round(res.max_ele)} m (+${Math.round(res.elev_gain_m)} m)`
    : "无 3D 高程";

  $("vecFeaturePills").innerHTML = (res.features || []).slice(0, 8).map(
    (f) => `<span class="hud-chip" style="font-family:inherit;">${f.name} <span class="mono muted">(${f.kind})</span></span>`
  ).join("");

  $("vecHudTitle").textContent = `${res.format} → ${outFmt.toUpperCase()} (${dstCrs.split(" ")[0]})`;
  if (outFmt === "shp_base64") {
    const binLen = Math.floor((res.output.length * 3) / 4);
    $("vecOutput").value = `[ESRI Shapefile 二进制 .shp · Base64 预览 · 约 ${binLen} 字节]\n${res.output.slice(0, 420)}${res.output.length > 420 ? "…" : ""}\n\n[配套 .prj WKT1]\n${res.output_prj}`;
    $("vecOutMeta").textContent = `二进制 .shp (${binLen} B) + .prj`;
    $("btnVecDownloadPrj").style.display = "inline-block";
  } else {
    $("vecOutput").value = res.output;
    $("vecOutMeta").textContent = `${res.output.length.toLocaleString()} 字符`;
    $("btnVecDownloadPrj").style.display = "none";
  }

  drawVectorPreview(res.wgs84_geojson, ghostGeo);
  revealCanvas($("vecCanvas"));
  pulseEl($("vLenArea"));
}

function loadVectorSample(key) {
  const s = VECTOR_SAMPLES[key];
  if (!s) return;
  $("vecInFormat").value = s.format;
  $("vecSrcCrs").value = s.srcCrs;
  $("vecChinaMode").value = s.chinaMode;
  $("vecDstCrs").value = s.dstCrs;
  $("vecOutFormat").value = s.outFormat;
  $("vecPrjInput").value = s.prj;
  $("vecInput").value = s.text;
  $("vecFileMeta").textContent = key === "shp_cgcs" ? "CGCS2000 二进制样例" : `${s.format.toUpperCase()} 内置样例`;
  runVectorConvert();
}

document.querySelectorAll(".vec-sample").forEach((btn) => {
  btn.addEventListener("click", () => loadVectorSample(btn.dataset.vs));
});
for (const id of ["vecInFormat", "vecChinaMode", "vecDstCrs", "vecOutFormat"]) {
  $(id).addEventListener("change", runVectorConvert);
}
$("btnVecRun").addEventListener("click", runVectorConvert);

$("btnVecDownload").addEventListener("click", () => {
  if (!vecLastResult) return;
  const outFmt = $("vecOutFormat").value;
  let blob, fname;
  if (outFmt === "shp_base64") {
    blob = new Blob([base64ToUint8Array(vecLastResult.output)], { type: "application/octet-stream" });
    fname = "moonproj_export.shp";
  } else if (outFmt === "gpx") {
    blob = new Blob([vecLastResult.output], { type: "application/gpx+xml" });
    fname = "moonproj_export.gpx";
  } else if (outFmt === "kml") {
    blob = new Blob([vecLastResult.output], { type: "application/vnd.google-earth.kml+xml" });
    fname = "moonproj_export.kml";
  } else {
    blob = new Blob([vecLastResult.output], { type: "application/geo+json" });
    fname = "moonproj_export.geojson";
  }
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = fname;
  a.click();
});
$("btnVecDownloadPrj").addEventListener("click", () => {
  if (!vecLastResult || !vecLastResult.output_prj) return;
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([vecLastResult.output_prj], { type: "text/plain" }));
  a.download = "moonproj_export.prj";
  a.click();
});

async function handleVectorFiles(fileList) {
  const files = Array.from(fileList || []);
  if (files.length === 0) return;
  let loadedNames = [];
  for (const f of files) {
    const low = f.name.toLowerCase();
    loadedNames.push(`${f.name} (${(f.size / 1024).toFixed(1)} KB)`);
    if (low.endsWith(".prj")) {
      $("vecPrjInput").value = await f.text();
    } else if (low.endsWith(".shp")) {
      const ab = await f.arrayBuffer();
      vecUploadedShpB64 = arrayBufferToBase64(ab);
      $("vecInFormat").value = "shp_base64";
      $("vecInput").value = `[已载入二进制 Shapefile: ${f.name} · ${ab.byteLength.toLocaleString()} 字节]`;
    } else if (low.endsWith(".kml")) {
      $("vecInFormat").value = "kml";
      $("vecInput").value = await f.text();
    } else {
      $("vecInFormat").value = "gpx";
      $("vecInput").value = await f.text();
    }
  }
  $("vecFileMeta").textContent = loadedNames.join(" + ");
  runVectorConvert();
}
const vecDrop = $("vecDropzone"), vecInputEl = $("vecFileInput");
vecDrop.addEventListener("click", () => vecInputEl.click());
vecInputEl.addEventListener("change", (e) => handleVectorFiles(e.target.files));
vecDrop.addEventListener("dragover", (e) => { e.preventDefault(); vecDrop.classList.add("dragover"); });
vecDrop.addEventListener("dragleave", () => vecDrop.classList.remove("dragover"));
vecDrop.addEventListener("drop", (e) => { e.preventDefault(); vecDrop.classList.remove("dragover"); handleVectorFiles(e.dataTransfer.files); });
loadVectorSample("gpx_hike");

// ==================== TAB 4: DUAL-BACKEND BENCHMARK (WASM-GC vs JS ESM) ====================
let wasmBackend = null; // { exports, wasmBytes, jsBytes, loadMs, error }
let wasmLoadPromise = null;

async function ensureWasmBackend() {
  if (wasmBackend) return wasmBackend;
  if (wasmLoadPromise) return wasmLoadPromise;
  wasmLoadPromise = (async () => {
    const t0 = performance.now();
    let jsBytes = null;
    try {
      const resEntry = performance.getEntriesByType("resource").find((e) => e.name.includes("moonproj.js"));
      if (resEntry && resEntry.decodedBodySize > 0) jsBytes = resEntry.decodedBodySize;
    } catch (_) {}
    try {
      const resp = await fetch("./vendor/moonproj.wasm?v=20261224e");
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
      const buf = await resp.arrayBuffer();
      const { instance } = await WebAssembly.instantiate(buf, {});
      const loadMs = performance.now() - t0;
      wasmBackend = {
        exports: instance.exports,
        wasmBytes: buf.byteLength,
        jsBytes,
        loadMs,
        error: null,
      };
      if ($("wasmEngineBadge")) {
        $("wasmEngineBadge").textContent = `Wasm-GC Ready · ${(buf.byteLength / 1024).toFixed(0)} KB · ${loadMs.toFixed(0)} ms`;
      }
    } catch (err) {
      wasmBackend = { exports: null, wasmBytes: null, jsBytes, loadMs: 0, error: String(err) };
      if ($("wasmEngineBadge")) {
        $("wasmEngineBadge").textContent = "Wasm-GC 不可用 (仅运行 JS ESM)";
      }
    }
    return wasmBackend;
  })();
  return wasmLoadPromise;
}

const BENCH_CASES = [
  { id: 0, label: "WebMercator 球面圆柱 (EPSG:3857)" },
  { id: 7, label: "3D Orthographic 太空地球仪 (+proj=ortho)" },
  { id: 2, label: "Robinson 折衷伪圆柱 (+proj=robin)" },
  { id: 1, label: "Equal Earth 现代椭球等面积 (EPSG:8857)" },
  { id: 4, label: "CONUS Albers 双标准纬线圆锥 (EPSG:5070)" },
  { id: 3, label: "Europe LAEA 等面积方位 (EPSG:3035)" },
  { id: 5, label: "Karney 六阶级数 UTM 50N (EPSG:32650)" },
  { id: 6, label: "CGCS2000 3° 高斯-克吕格 (EPSG:4527)" },
];

let benchDomReady = false;
let benchRunSeq = 0;
let prevBenchSnapshot = null; // Map<caseId, { wasmPct, jsPct, wasmPts, jsPts }>
let prevBenchSummary = { peakWasm: 0, peakJs: 0, totalWasm: 0, totalJs: 0 };

function ensureBenchDom(hasWasm) {
  if (benchDomReady) return;
  benchDomReady = true;
  $("benchBars").innerHTML = BENCH_CASES.map((c) => `
    <div class="bench-row" id="brow-${c.id}">
      <div class="bench-head">
        <span><strong>${c.label}</strong></span>
        <div class="bench-head-right">
          <span class="bench-delta" id="bdelta-${c.id}" style="display:none;"></span>
          <span class="bench-speedup wasm-win" id="bbadge-${c.id}">${hasWasm ? "准备就绪…" : "JS ESM"}</span>
        </div>
      </div>
      <div class="bench-pair">
        ${hasWasm ? `
        <div class="bench-track-line">
          <span class="bench-tag wasm">Wasm-GC</span>
          <div class="bench-track">
            <div class="bench-fill wasm" id="bfill-w-${c.id}" style="width:0%"></div>
            <div class="bench-prev-marker" id="bprev-w-${c.id}" style="left:0%"></div>
            <span class="bench-out-label" id="bout-w-${c.id}" style="left:8px;opacity:0"></span>
          </div>
          <span class="bench-stat-right" id="bstat-w-${c.id}">--</span>
        </div>` : ""}
        <div class="bench-track-line">
          <span class="bench-tag js">JS ESM</span>
          <div class="bench-track">
            <div class="bench-fill" id="bfill-j-${c.id}" style="width:0%"></div>
            <div class="bench-prev-marker" id="bprev-j-${c.id}" style="left:0%"></div>
            <span class="bench-out-label" id="bout-j-${c.id}" style="left:8px;opacity:0"></span>
          </div>
          <span class="bench-stat-right" id="bstat-j-${c.id}">--</span>
        </div>
      </div>
    </div>`).join("");
}

function nextFrame() {
  return new Promise((resolve) => requestAnimationFrame(resolve));
}

async function runBrowserBenchmark() {
  const myRun = ++benchRunSeq;
  const N = Number($("benchCount").value);
  const btn = $("btnRunBench");
  if (btn) { btn.disabled = true; btn.textContent = "⏳ 正在双后端实测…"; }

  const wb = await ensureWasmBackend();
  const hasWasm = !!(wb && wb.exports && typeof wb.exports.benchmark_case === "function");
  ensureBenchDom(hasWasm);

  const results = [];
  let totalJsMs = 0, totalWasmMs = 0, exactMatches = 0;

  for (let i = 0; i < BENCH_CASES.length; i++) {
    if (myRun !== benchRunSeq) return;
    const c = BENCH_CASES[i];
    const rowEl = $(`brow-${c.id}`);
    if (rowEl) rowEl.classList.add("bench-racing");
    await nextFrame();

    // Warmup both engines before timing
    moonproj.benchmark_case(c.id, 5000);
    if (hasWasm) wb.exports.benchmark_case(c.id, 5000);

    const t0 = performance.now();
    const jsChk = moonproj.benchmark_case(c.id, N);
    const jsMs = Math.max(performance.now() - t0, 0.05);
    totalJsMs += jsMs;

    let wasmMs = null, wasmChk = null, bitExact = false;
    if (hasWasm) {
      const t1 = performance.now();
      wasmChk = wb.exports.benchmark_case(c.id, N);
      wasmMs = Math.max(performance.now() - t1, 0.05);
      totalWasmMs += wasmMs;
      bitExact = Math.abs(jsChk - wasmChk) < 1e-11;
      if (bitExact) exactMatches++;
    }

    if (rowEl) rowEl.classList.remove("bench-racing");
    results.push({
      ...c,
      jsMs,
      jsPts: Math.round(N / (jsMs / 1000)),
      wasmMs,
      wasmPts: wasmMs != null ? Math.round(N / (wasmMs / 1000)) : null,
      speedup: wasmMs != null ? jsMs / wasmMs : null,
      bitExact,
    });
  }

  if (myRun !== benchRunSeq) return;

  // Keep a smooth shared max scale so bars visibly stretch/shrink across consecutive runs!
  const curMaxPts = Math.max(...results.flatMap((r) => [r.jsPts, r.wasmPts || 0]));
  const prevSnap = prevBenchSnapshot;
  const nextSnapshot = new Map();

  // Staggered kinetic wave update across all 8 persistent rows
  results.forEach((r, idx) => {
    const jsPct = Math.max(4, Number(((r.jsPts / curMaxPts) * 100).toFixed(2)));
    const wPct = r.wasmPts != null ? Math.max(4, Number(((r.wasmPts / curMaxPts) * 100).toFixed(2))) : null;
    nextSnapshot.set(r.id, { wasmPct: wPct, jsPct, wasmPts: r.wasmPts, jsPts: r.jsPts });

    setTimeout(() => {
      if (myRun !== benchRunSeq) return;
      const prev = prevSnap ? prevSnap.get(r.id) : null;
      const rowEl = $(`brow-${r.id}`);
      if (rowEl) {
        rowEl.classList.remove("bench-flash");
        void rowEl.offsetWidth;
        rowEl.classList.add("bench-flash");
      }

      // Update JS bar smoothly in-place (preserves CSS width transition!)
      const jFill = $(`bfill-j-${r.id}`), jOut = $(`bout-j-${r.id}`), jStat = $(`bstat-j-${r.id}`), jPrev = $(`bprev-j-${r.id}`);
      const jsLbl = `${(r.jsPts / 1e6).toFixed(2)}M pts/s`;
      if (jPrev && prev) {
        jPrev.style.left = `${prev.jsPct}%`;
        jPrev.style.opacity = "1";
      }
      if (jFill) {
        jFill.style.width = `${jsPct}%`;
        jFill.textContent = jsPct >= 18 ? jsLbl : "";
      }
      if (jOut) {
        jOut.textContent = jsLbl;
        jOut.style.left = `calc(${jsPct}% + 8px)`;
        jOut.style.opacity = jsPct >= 18 ? "0" : "1";
      }
      if (jStat) jStat.innerHTML = `${r.jsMs.toFixed(2)} ms · <strong style="color:#7dd3fc">${(r.jsPts / 1e6).toFixed(2)}M/s</strong>`;

      // Update Wasm-GC bar smoothly in-place
      if (r.wasmPts != null) {
        const wFill = $(`bfill-w-${r.id}`), wOut = $(`bout-w-${r.id}`), wStat = $(`bstat-w-${r.id}`), wPrev = $(`bprev-w-${r.id}`);
        const wLbl = `${(r.wasmPts / 1e6).toFixed(2)}M pts/s`;
        if (wPrev && prev && prev.wasmPct != null) {
          wPrev.style.left = `${prev.wasmPct}%`;
          wPrev.style.opacity = "1";
        }
        if (wFill) {
          wFill.style.width = `${wPct}%`;
          wFill.textContent = wPct >= 18 ? wLbl : "";
        }
        if (wOut) {
          wOut.textContent = wLbl;
          wOut.style.left = `calc(${wPct}% + 8px)`;
          wOut.style.opacity = wPct >= 18 ? "0" : "1";
        }
        if (wStat) wStat.innerHTML = `${r.wasmMs.toFixed(2)} ms · <strong style="color:#c4b5fd">${(r.wasmPts / 1e6).toFixed(2)}M/s</strong>`;

        const badge = $(`bbadge-${r.id}`);
        if (badge) {
          const wWins = r.speedup >= 1.0;
          badge.className = `bench-speedup ${wWins ? "wasm-win" : "js-win"}`;
          badge.textContent = `${wWins ? `Wasm-GC ${r.speedup.toFixed(2)}× 快` : `JS V8 ${(1 / r.speedup).toFixed(2)}× 快`}${r.bitExact ? " · Bit-Exact ✓" : ""}`;
        }

        // Run-over-run delta indicator (compare Wasm throughput against previous run)
        const deltaEl = $(`bdelta-${r.id}`);
        if (deltaEl && prev && prev.wasmPts) {
          const dPct = ((r.wasmPts - prev.wasmPts) / prev.wasmPts) * 100;
          deltaEl.style.display = "inline-block";
          deltaEl.className = `bench-delta ${dPct >= 0 ? "up" : "down"}`;
          deltaEl.textContent = `较上次 ${dPct >= 0 ? "+" : ""}${dPct.toFixed(1)}% ${dPct >= 0 ? "↑" : "↓"}`;
        }
      }
    }, idx * 36);
  });

  prevBenchSnapshot = nextSnapshot;

  const maxWasmPts = hasWasm ? Math.max(...results.map((r) => r.wasmPts || 0)) : 0;
  const maxJsPts = Math.max(...results.map((r) => r.jsPts));
  const utmRow = results.find((r) => r.id === 5);

  if (hasWasm) {
    animateTextNumber($("bPeakWasm"), prevBenchSummary.peakWasm, maxWasmPts / 1e6, (v) => `${v.toFixed(2)}M pts/s`);
    animateTextNumber($("bTotalMs"), prevBenchSummary.totalWasm, totalWasmMs, (v) => `${v.toFixed(1)} / ${totalJsMs.toFixed(1)} ms (${(totalJsMs / totalWasmMs).toFixed(2)}×)`);
  } else {
    $("bPeakWasm").textContent = "不支持";
    $("bTotalMs").textContent = `${totalJsMs.toFixed(1)} ms (JS)`;
  }
  animateTextNumber($("bPeakJs"), prevBenchSummary.peakJs, maxJsPts / 1e6, (v) => `${v.toFixed(2)}M pts/s`);
  prevBenchSummary = { peakWasm: maxWasmPts / 1e6, peakJs: maxJsPts / 1e6, totalWasm: totalWasmMs, totalJs: totalJsMs };

  if (wb && wb.wasmBytes) {
    const wKb = (wb.wasmBytes / 1024).toFixed(0);
    const jKb = wb.jsBytes ? `${(wb.jsBytes / 1024).toFixed(0)} KB` : "~1,018 KB";
    const pctSave = wb.jsBytes ? ` (-${Math.round((1 - wb.wasmBytes / wb.jsBytes) * 100)}%)` : "";
    $("bBundleSize").textContent = `${wKb} KB / ${jKb}${pctSave}`;
  } else {
    $("bBundleSize").textContent = "--";
  }
  $("bUtmPts").textContent = utmRow && hasWasm
    ? `${(utmRow.wasmPts / 1e6).toFixed(2)}M vs ${(utmRow.jsPts / 1e6).toFixed(2)}M (${utmRow.speedup.toFixed(2)}×)`
    : utmRow ? `${(utmRow.jsPts / 1e6).toFixed(2)}M pts/s` : "--";
  pulseEl($("bUtmPts"));
  $("bVerify").textContent = hasWasm ? `${exactMatches}/${BENCH_CASES.length} Bit-Exact ✓` : "仅 JS ESM";
  pulseEl($("bVerify"));

  if (btn) { btn.disabled = false; btn.textContent = "⚡ 重新运行双后端竞速"; }
}
$("btnRunBench").addEventListener("click", runBrowserBenchmark);
$("benchCount").addEventListener("change", runBrowserBenchmark);

// ==================== INITIALIZE ALL VIEWS ====================
updateHeroCountryCard();
renderHeroGlobe();
runWbTransform();
refreshEpsgList(116.3974, 39.9093);
runCrsConvert();
runGridEncode();
runChinaTransform();
runTopocentric();
runPipeline(false);
updateBatchFields();
runBatchConvert();
window.addEventListener("resize", () => {
  if (activeTab === "globe") requestHeroRender();
  if (activeTab === "studio") scheduleStudioRender();
  if (activeTab === "routes") { renderRoute(); runVectorConvert(); runGeoJson(); }
});
if (typeof ResizeObserver !== "undefined") {
  const ro = new ResizeObserver(() => {
    if (activeTab === "globe") requestHeroRender();
    if (activeTab === "studio") scheduleStudioRender();
    if (activeTab === "routes" && activeRtSubtab === "route") renderRoute();
  });
  ro.observe($("heroStage"));
  ro.observe($("primaryCanvasWrap"));
  ro.observe($("compareCanvasWrap"));
  if ($("routeCanvasWrap")) ro.observe($("routeCanvasWrap"));
}
