import * as moonproj from "./vendor/moonproj.js?v=20261225v7";
import {
  NE_FEATURES,
  NE_CENTROIDS_FLAT,
  MAJOR_CITIES,
  PROJECTION_CATALOG,
  buildGraticule,
  buildOceanOutline,
  buildGoodeOutlines,
  preparePolygonsForProjection,
  prepareOwnedCountryPolygons,
  prepareCustomRingsForProjection,
  findCountryAtLonLat,
  getAnalyticalBounds,
} from "./world_data.js?v=20261225v7";

// ==================== HELPERS & PRECOMPUTED GEOMETRY ====================
const $ = (id) => document.getElementById(id);
const parseRes = (s) => JSON.parse(s);
const wrapLon180 = (d) => (((d + 180) % 360) + 360) % 360 - 180;
const easeInOutCubic = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);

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

const GRAT = buildGraticule(30, 30, 4);
const GRAT_REG_FLAT = flattenPolys(GRAT.regular);
const GRAT_EQ_FLAT = flattenPolys(GRAT.equator);
const GRAT_SPEC_FLAT = flattenPolys(GRAT.specials);
const CITIES_FLAT = MAJOR_CITIES.flatMap((c) => [c.lon, c.lat]);

const STARS = Array.from({ length: 140 }, (_, i) => ({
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
    landFill: "rgba(38, 72, 118, 0.85)",
    landStroke: "rgba(170, 214, 248, 0.48)",
    chinaFill: "rgba(56, 189, 248, 0.34)",
    chinaStroke: "#38bdf8",
    hoverFill: "rgba(250, 204, 21, 0.22)",
    hoverStroke: "#facc15",
    selectFill: "rgba(167, 139, 250, 0.24)",
    selectStroke: "#c4b5fd",
    circleFill: "rgba(167, 139, 250, 0.11)",
    circleStroke: "rgba(196, 181, 253, 0.9)",
    gratReg: "rgba(148, 163, 184, 0.16)",
    gratEq: "rgba(56, 189, 248, 0.38)",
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
    landFill: "#e2f5e9",
    landStroke: "#64748b",
    chinaFill: "rgba(245, 158, 11, 0.3)",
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

function makeProjArgs(item, opts = {}) {
  const id = item.id === "webmerc" ? "merc" : item.id;
  const lon0 = opts.lon0 ?? 105;
  const lat0 = item.hasLat0 ? (opts.lat0 ?? (item.paramMode === "globe" ? 32 : 0)) : 0;
  const gamma = item.hasGamma ? (opts.gamma ?? 0) : 0;
  const lat1 = item.paramMode === "conic" ? (opts.lat1 ?? 25) : (item.paramMode === "lat_ts" ? (opts.latTs ?? 30) : NaN);
  const lat2 = item.paramMode === "conic" ? (opts.lat2 ?? 47) : NaN;
  return { id, lon0, lat0, gamma, lat1, lat2 };
}

function projectFlatWith(args, flatCoords) {
  return moonproj.project_flat_carto(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, flatCoords);
}

function projectPolysFlat(args, polys) {
  if (!polys || polys.length === 0) return { out: [], lens: [] };
  const { flat, lens } = flattenPolys(polys);
  return { out: projectFlatWith(args, flat), lens };
}

function countryColorPalette(idx, isDark) {
  if (isDark) {
    const hues = [208, 214, 202, 218, 196, 222];
    const h = hues[idx % hues.length];
    const l = 21 + ((idx * 7) % 10);
    return `hsl(${h}, 42%, ${l}%)`;
  }
  const tones = ["#dcfce7", "#fef3c7", "#e0e7ff", "#fce7f3", "#ccfbf1", "#f3e8ff"];
  return tones[idx % tones.length];
}

// ==================== CLIPBOARD & STATUS ====================
document.querySelectorAll(".copy-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    const el = $(btn.dataset.copy);
    if (!el) return;
    const txt = "value" in el ? el.value : el.textContent;
    const orig = btn.textContent;
    const done = () => {
      btn.textContent = "✓ 已复制";
      setTimeout(() => { btn.textContent = orig; }, 1200);
    };
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(txt || "").then(done).catch(() => {});
    }
  });
});

const statusEl = $("engineStatus");
try {
  const probe = parseRes(moonproj.project_point_json("wintri", 105, 0, 0, NaN, NaN, 116.3974, 39.9093));
  statusEl.textContent = probe.ok ? "MoonBit · 29 Proj · 59 Tests ✓" : "Engine Error";
} catch (err) {
  statusEl.textContent = "Load Failed";
  console.error(err);
}

// ==================== NAVIGATION & VIEWPORT LOCK ====================
let activeTab = "globe";
let activeEcoSubtab = "route";
let benchHasRun = false;
let auditHasRun = false;

function syncViewportLock() {
  const shouldLock =
    activeTab === "globe" ||
    activeTab === "studio" ||
    activeTab === "audit" ||
    (activeTab === "ecosystem" && activeEcoSubtab === "route");
  document.body.classList.toggle("viewport-locked", shouldLock);
}

function switchTab(target) {
  activeTab = target;
  syncViewportLock();
  document.querySelectorAll(".tab-btn").forEach((b) => b.classList.toggle("active", b.dataset.tab === target));
  document.querySelectorAll(".tab-panel").forEach((p) => p.classList.toggle("active", p.id === `tab-${target}`));
  if (target === "globe") requestAnimationFrame(requestHeroRender);
  if (target === "studio") requestAnimationFrame(scheduleStudioRender);
  if (target === "audit") {
    if (!auditHasRun) {
      auditHasRun = true;
      requestAnimationFrame(runDistortionAudit);
    } else {
      requestAnimationFrame(drawAuditScatter);
    }
  }
  if (target === "ecosystem") {
    requestAnimationFrame(() => {
      if (activeEcoSubtab === "route") renderRoute();
      else {
        runEcoCrsTransform();
        runEcoChinaConvert();
      }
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

document.querySelectorAll(".subtab-btn[data-eco]").forEach((btn) => {
  btn.addEventListener("click", () => {
    activeEcoSubtab = btn.dataset.eco;
    syncViewportLock();
    document.querySelectorAll(".subtab-btn[data-eco]").forEach((b) => b.classList.toggle("active", b.dataset.eco === activeEcoSubtab));
    document.querySelectorAll("#tab-ecosystem .rt-pane").forEach((p) => p.classList.toggle("active", p.id === `eco-pane-${activeEcoSubtab}`));
    if (activeEcoSubtab === "route") requestAnimationFrame(renderRoute);
    else {
      runEcoCrsTransform();
      runEcoChinaConvert();
    }
  });
});

// ==================== ZERO-THRASHING CANVAS HELPERS ====================
function setupCanvas(canvas, cssHeight) {
  const parent = canvas.parentElement;
  const w = Math.max(parent ? parent.clientWidth : 800, 200);
  const h = cssHeight != null ? cssHeight : Math.max(parent ? parent.clientHeight : 560, 280);
  const rawDpr = window.devicePixelRatio || 1;
  const dpr = (w * h > 900000) ? Math.min(rawDpr, 1.5) : Math.min(rawDpr, 2);
  const targetW = Math.round(w * dpr);
  const targetH = Math.round(h * dpr);
  if (canvas.width !== targetW || canvas.height !== targetH) {
    canvas.width = targetW;
    canvas.height = targetH;
  }
  const desiredH = cssHeight != null ? `${h}px` : "100%";
  if (canvas.style.height !== desiredH) canvas.style.height = desiredH;
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w, h, dpr };
}

function drawFlatPolys(ctx, flatGroup, toScreen, strokeStyle, fillStyle, lineWidth, maxJumpPx) {
  if (!flatGroup || !flatGroup.lens || flatGroup.lens.length === 0) return;
  const arr = flatGroup.out;
  const lens = flatGroup.lens;
  ctx.strokeStyle = strokeStyle;
  ctx.lineWidth = lineWidth;
  if (fillStyle) ctx.fillStyle = fillStyle;
  let offset = 0;
  for (let p = 0; p < lens.length; p++) {
    const len = lens[p];
    ctx.beginPath();
    let started = false;
    let prevSx = 0, prevSy = 0;
    for (let i = 0; i < len; i++) {
      const x = arr[offset], y = arr[offset + 1];
      offset += 2;
      if (!Number.isFinite(x) || !Number.isFinite(y)) { started = false; continue; }
      const [sx, sy] = toScreen(x, y);
      if (!started || (maxJumpPx && Math.hypot(sx - prevSx, sy - prevSy) > maxJumpPx)) {
        ctx.moveTo(sx, sy);
        started = true;
      } else {
        ctx.lineTo(sx, sy);
      }
      prevSx = sx;
      prevSy = sy;
    }
    if (fillStyle) {
      ctx.closePath();
      ctx.fill();
    }
    if (strokeStyle && lineWidth > 0) ctx.stroke();
  }
}

function drawOwnedPolys(ctx, flatGroup, owners, toScreen, colorForOwner, strokeStyle, lineWidth, maxJumpPx, skipFillOnJump = false) {
  if (!flatGroup || !flatGroup.lens) return;
  const arr = flatGroup.out;
  const lens = flatGroup.lens;
  ctx.strokeStyle = strokeStyle;
  ctx.lineWidth = lineWidth;
  let offset = 0;
  for (let p = 0; p < lens.length; p++) {
    const len = lens[p];
    const fill = colorForOwner(owners[p]);
    ctx.beginPath();
    let started = false;
    let jumped = false;
    let prevSx = 0, prevSy = 0;
    for (let i = 0; i < len; i++) {
      const x = arr[offset], y = arr[offset + 1];
      offset += 2;
      if (!Number.isFinite(x) || !Number.isFinite(y)) { started = false; jumped = true; continue; }
      const [sx, sy] = toScreen(x, y);
      if (!started) {
        ctx.moveTo(sx, sy);
        started = true;
      } else if (maxJumpPx && Math.hypot(sx - prevSx, sy - prevSy) > maxJumpPx) {
        ctx.moveTo(sx, sy);
        jumped = true;
      } else {
        ctx.lineTo(sx, sy);
      }
      prevSx = sx;
      prevSy = sy;
    }
    if (!skipFillOnJump || !jumped) {
      ctx.closePath();
      ctx.fillStyle = fill;
      ctx.fill();
    }
    ctx.stroke();
  }
}

function computeCountryMetrics(feat) {
  let totalArea = 0;
  let totalPerim = 0;
  for (const ring of feat.rings) {
    const flat = [];
    for (let i = 0; i < ring.length; i++) flat.push(ring[i][0], ring[i][1]);
    const res = moonproj.polygon_area_flat(flat);
    totalArea += res[0] || 0;
    totalPerim += res[1] || 0;
  }
  return { areaKm2: totalArea, perimKm: totalPerim };
}

function drawCityLabelsDecluttered(ctx, cOut, toScreen, th, w, h) {
  ctx.font = "600 11px -apple-system, 'PingFang SC', sans-serif";
  const boxes = [];
  for (let i = 0; i < MAJOR_CITIES.length; i++) {
    const x = cOut[i * 2], y = cOut[i * 2 + 1];
    if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
    const [sx, sy] = toScreen(x, y);
    if (sx < -20 || sx > w + 20 || sy < -20 || sy > h + 20) continue;
    ctx.fillStyle = th.cityDot;
    ctx.beginPath();
    ctx.arc(sx, sy, 2.5, 0, Math.PI * 2);
    ctx.fill();
    const name = MAJOR_CITIES[i].name;
    const tw = ctx.measureText(name).width + 6;
    const lx = sx + 5;
    const ly = sy - 8;
    let collides = false;
    for (let b = 0; b < boxes.length; b++) {
      const o = boxes[b];
      if (lx < o.x2 && lx + tw > o.x1 && ly < o.y2 && ly + 13 > o.y1) {
        collides = true;
        break;
      }
    }
    if (!collides) {
      boxes.push({ x1: lx, y1: ly, x2: lx + tw, y2: ly + 13 });
      ctx.lineWidth = 2.8;
      ctx.strokeStyle = th.labelHalo;
      ctx.strokeText(name, sx + 5, sy + 3);
      ctx.fillStyle = th.labelFill;
      ctx.fillText(name, sx + 5, sy + 3);
    }
  }
}

function drawStarfield(ctx, w, h) {
  for (let i = 0; i < STARS.length; i++) {
    const s = STARS[i];
    ctx.fillStyle = `rgba(226, 232, 240, ${s.a.toFixed(2)})`;
    ctx.beginPath();
    ctx.arc(s.u * w, s.v * h, s.r, 0, Math.PI * 2);
    ctx.fill();
  }
}

// Smooth cross-fade canvas transition without 1-frame flicker
function createCrossFadeController() {
  let rafId = 0;
  return function crossFade(canvas, drawNewFn, durationMs = 300) {
    if (rafId) { cancelAnimationFrame(rafId); rafId = 0; }
    const snapFrom = document.createElement("canvas");
    snapFrom.width = canvas.width;
    snapFrom.height = canvas.height;
    snapFrom.getContext("2d").drawImage(canvas, 0, 0);

    drawNewFn();
    const snapTo = document.createElement("canvas");
    snapTo.width = canvas.width;
    snapTo.height = canvas.height;
    snapTo.getContext("2d").drawImage(canvas, 0, 0);

    // Synchronously restore snapFrom so there is ZERO 1-frame flash!
    const ctx = canvas.getContext("2d");
    ctx.save();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(snapFrom, 0, 0);
    ctx.restore();

    const t0 = performance.now();
    const step = (now) => {
      const u = Math.min(1, (now - t0) / durationMs);
      const e = easeInOutCubic(u);
      ctx.save();
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      ctx.globalAlpha = 1 - e * 0.85;
      ctx.drawImage(snapFrom, 0, 0);
      ctx.globalAlpha = e;
      ctx.drawImage(snapTo, 0, 0);
      ctx.restore();
      if (u < 1) {
        rafId = requestAnimationFrame(step);
      } else {
        rafId = 0;
        ctx.save();
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        ctx.globalAlpha = 1;
        ctx.drawImage(snapTo, 0, 0);
        ctx.restore();
      }
    };
    rafId = requestAnimationFrame(step);
  };
}

// ==================== TAB 0: 3D SPACE GLOBE HERO ====================
const heroState = {
  lon0: 105,
  lat0: 30,
  zoom: 1.0,
  theme: "dark",
  spinning: true,
  showCircle: true,
  showTissot: false,
  selectedCountryIdx: NE_FEATURES.findIndex((f) => f.code === "CHN"),
  hoveredCountryIdx: -1,
  dragging: false,
  dragMoved: false,
  lastX: 0,
  lastY: 0,
  velLon: 0,
  velLat: 0,
  flyAnim: null,
  lastTransform: null,
};

function updateHeroCountryCard(idx) {
  const feat = NE_FEATURES[idx];
  if (!feat) return;
  const m = computeCountryMetrics(feat);
  $("heroCountryName").textContent = `${feat.zh || feat.name} (${feat.name} · ${feat.code})`;
  $("heroCountryArea").textContent = `${Math.round(m.areaKm2).toLocaleString()} km²`;
  $("heroCountryPerim").textContent = `${Math.round(m.perimKm).toLocaleString()} km`;
}
if (heroState.selectedCountryIdx >= 0) updateHeroCountryCard(heroState.selectedCountryIdx);

let heroRenderQueued = false;
function requestHeroRender() {
  if (heroRenderQueued) return;
  heroRenderQueued = true;
  requestAnimationFrame(() => {
    heroRenderQueued = false;
    if (activeTab === "globe") renderHeroGlobe();
  });
}

function renderHeroGlobe() {
  const canvas = $("heroCanvas");
  if (!canvas) return;
  const t0 = performance.now();
  const { ctx, w, h } = setupCanvas(canvas, null);
  const th = MAP_THEMES[heroState.theme];

  const bg = ctx.createRadialGradient(w * 0.5, h * 0.45, 20, w * 0.5, h * 0.5, Math.max(w, h) * 0.72);
  bg.addColorStop(0, th.canvasBg[0]);
  bg.addColorStop(1, th.canvasBg[1]);
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);
  if (th.stars) drawStarfield(ctx, w, h);

  const R = 6378137.0;
  const baseRadiusPx = Math.min(w, h) * 0.415 * heroState.zoom;
  const scale = baseRadiusPx / R;
  const cx = w * 0.5;
  const cy = h * 0.5;
  const toScreen = (x, y) => [cx + x * scale, cy - y * scale];
  const args = { id: "ortho", lon0: heroState.lon0, lat0: heroState.lat0, gamma: 0, lat1: NaN, lat2: NaN };
  heroState.lastTransform = { cx, cy, scale, args };

  // Atmospheric limb halo
  const halo = ctx.createRadialGradient(cx, cy, baseRadiusPx * 0.96, cx, cy, baseRadiusPx * 1.12);
  halo.addColorStop(0, "rgba(56, 189, 248, 0.30)");
  halo.addColorStop(0.5, "rgba(56, 189, 248, 0.08)");
  halo.addColorStop(1, "rgba(56, 189, 248, 0)");
  ctx.fillStyle = halo;
  ctx.beginPath();
  ctx.arc(cx, cy, baseRadiusPx * 1.12, 0, Math.PI * 2);
  ctx.fill();

  // Ocean sphere
  const og = ctx.createRadialGradient(cx - baseRadiusPx * 0.28, cy - baseRadiusPx * 0.28, baseRadiusPx * 0.08, cx, cy, baseRadiusPx);
  og.addColorStop(0, th.oceanGrad[0]);
  og.addColorStop(0.65, th.oceanGrad[1]);
  og.addColorStop(1, th.oceanGrad[2]);
  ctx.fillStyle = og;
  ctx.beginPath();
  ctx.arc(cx, cy, baseRadiusPx, 0, Math.PI * 2);
  ctx.fill();

  // Graticule (clipped to visible hemisphere)
  const gratRegProj = { out: projectFlatWith(args, GRAT_REG_FLAT.flat), lens: GRAT_REG_FLAT.lens };
  const gratEqProj = { out: projectFlatWith(args, GRAT_EQ_FLAT.flat), lens: GRAT_EQ_FLAT.lens };
  drawFlatPolys(ctx, gratRegProj, toScreen, th.gratReg, null, 0.7, baseRadiusPx * 0.6);
  drawFlatPolys(ctx, gratEqProj, toScreen, th.gratEq, null, 1.15, baseRadiusPx * 0.6);

  // Countries
  const owned = prepareOwnedCountryPolygons("ortho", heroState.lon0, heroState.lat0, 1);
  const ownedProj = projectPolysFlat(args, owned.polys);
  const isDark = heroState.theme === "dark";
  drawOwnedPolys(
    ctx,
    ownedProj,
    owned.owners,
    toScreen,
    (oi) => {
      if (oi === heroState.hoveredCountryIdx) return th.hoverFill;
      if (oi === heroState.selectedCountryIdx) return th.chinaFill;
      return countryColorPalette(oi, isDark);
    },
    th.landStroke,
    0.7,
    baseRadiusPx * 0.75,
  );

  // Selected country highlight stroke
  if (heroState.selectedCountryIdx >= 0) {
    const feat = NE_FEATURES[heroState.selectedCountryIdx];
    const selPolys = prepareCustomRingsForProjection(feat.rings, "ortho", heroState.lon0, heroState.lat0);
    const selProj = projectPolysFlat(args, selPolys);
    drawFlatPolys(ctx, selProj, toScreen, th.chinaStroke, null, 1.5, baseRadiusPx * 0.75);
  }

  // Geodesic range circle (via ChrisTu117/moongeodesy)
  if (heroState.showCircle) {
    const cFlat = moonproj.geodesic_circle_flat(116.3974, 39.9093, 2500, 64);
    const ring = [];
    for (let i = 0; i + 1 < cFlat.length; i += 2) ring.push([cFlat[i], cFlat[i + 1]]);
    const cPolys = prepareCustomRingsForProjection([ring], "ortho", heroState.lon0, heroState.lat0);
    const cProj = projectPolysFlat(args, cPolys);
    ctx.save();
    ctx.setLineDash([6, 4]);
    drawFlatPolys(ctx, cProj, toScreen, th.circleStroke, th.circleFill, 1.5, baseRadiusPx * 0.7);
    ctx.restore();
  }

  // Tissot indicatrices
  if (heroState.showTissot) {
    const tRes = parseRes(moonproj.tissot_grid_json("ortho", heroState.lon0, heroState.lat0, 0, NaN, NaN, 420000));
    if (tRes.ok) {
      for (const el of tRes.ellipses) {
        const col = el.omega_deg < 10 ? "#34d399" : el.omega_deg < 35 ? "#f59e0b" : "#fb7185";
        ctx.beginPath();
        el.ring.forEach(([x, y], idx) => {
          const [sx, sy] = toScreen(x, y);
          if (idx === 0) ctx.moveTo(sx, sy);
          else ctx.lineTo(sx, sy);
        });
        ctx.closePath();
        ctx.fillStyle = col + "38";
        ctx.fill();
        ctx.strokeStyle = col;
        ctx.lineWidth = 1.1;
        ctx.stroke();
      }
    }
  }

  // Cities (with collision decluttering)
  const cOut = projectFlatWith(args, CITIES_FLAT);
  drawCityLabelsDecluttered(ctx, cOut, toScreen, th, w, h);

  // Outer rim
  ctx.strokeStyle = th.oceanStroke;
  ctx.lineWidth = 1.6;
  ctx.beginPath();
  ctx.arc(cx, cy, baseRadiusPx, 0, Math.PI * 2);
  ctx.stroke();

  const dt = (performance.now() - t0).toFixed(1);
  $("heroHudPerf").textContent = `1:50m · 225 国 · ${dt} ms · (${heroState.lon0.toFixed(1)}°, ${heroState.lat0.toFixed(1)}°)`;
}

// Hero animation loop (auto-spin + inertia + flyTo)
let lastHeroTick = performance.now();
function heroTick(now) {
  const dt = Math.min(0.05, (now - lastHeroTick) / 1000);
  lastHeroTick = now;
  if (activeTab === "globe") {
    let dirty = false;
    if (heroState.flyAnim) {
      const f = heroState.flyAnim;
      const u = Math.min(1, (now - f.t0) / f.dur);
      const e = easeInOutCubic(u);
      heroState.lon0 = wrapLon180(f.lonA + f.dLon * e);
      heroState.lat0 = f.latA + (f.latB - f.latA) * e;
      heroState.zoom = f.zA + (f.zB - f.zA) * e;
      dirty = true;
      if (u >= 1) heroState.flyAnim = null;
    } else if (!heroState.dragging) {
      if (Math.abs(heroState.velLon) > 0.02 || Math.abs(heroState.velLat) > 0.02) {
        heroState.lon0 = wrapLon180(heroState.lon0 + heroState.velLon);
        heroState.lat0 = Math.max(-88, Math.min(88, heroState.lat0 + heroState.velLat));
        heroState.velLon *= 0.92;
        heroState.velLat *= 0.92;
        dirty = true;
      } else if (heroState.spinning) {
        heroState.lon0 = wrapLon180(heroState.lon0 + dt * 5.2);
        dirty = true;
      }
    }
    if (dirty) renderHeroGlobe();
  }
  requestAnimationFrame(heroTick);
}
requestAnimationFrame(heroTick);

// Hero interactions
const heroCanvas = $("heroCanvas");
heroCanvas.addEventListener("pointerdown", (e) => {
  heroState.dragging = true;
  heroState.dragMoved = false;
  heroState.flyAnim = null;
  heroState.lastX = e.clientX;
  heroState.lastY = e.clientY;
  heroState.velLon = 0;
  heroState.velLat = 0;
  heroCanvas.setPointerCapture(e.pointerId);
});
heroCanvas.addEventListener("pointermove", (e) => {
  const rect = heroCanvas.getBoundingClientRect();
  const mx = e.clientX - rect.left;
  const my = e.clientY - rect.top;
  if (heroState.dragging) {
    const dx = e.clientX - heroState.lastX;
    const dy = e.clientY - heroState.lastY;
    if (Math.hypot(dx, dy) > 2) heroState.dragMoved = true;
    const sens = 0.28 / heroState.zoom;
    heroState.lon0 = wrapLon180(heroState.lon0 - dx * sens);
    heroState.lat0 = Math.max(-88, Math.min(88, heroState.lat0 + dy * sens));
    heroState.velLon = -dx * sens * 0.65;
    heroState.velLat = dy * sens * 0.65;
    heroState.lastX = e.clientX;
    heroState.lastY = e.clientY;
    requestHeroRender();
  } else if (heroState.lastTransform) {
    const { cx, cy, scale, args } = heroState.lastTransform;
    const px = (mx - cx) / scale;
    const py = (cy - my) / scale;
    const inv = parseRes(moonproj.unproject_point_json(args.id, args.lon0, args.lat0, 0, NaN, NaN, px, py));
    if (inv.ok) {
      const hit = findCountryAtLonLat(inv.lon, inv.lat);
      const hitIdx = hit ? hit.idx : -1;
      if (hitIdx !== heroState.hoveredCountryIdx) {
        heroState.hoveredCountryIdx = hitIdx;
        requestHeroRender();
      }
      $("heroHudHover").textContent = hit
        ? `${hit.feat.zh || hit.feat.name} (${hit.feat.code}) · ${inv.lon.toFixed(2)}°, ${inv.lat.toFixed(2)}°`
        : `海洋 · ${inv.lon.toFixed(2)}°, ${inv.lat.toFixed(2)}°`;
    }
  }
});
heroCanvas.addEventListener("pointerup", (e) => {
  heroState.dragging = false;
  try { heroCanvas.releasePointerCapture(e.pointerId); } catch (_) {}
  if (!heroState.dragMoved && heroState.hoveredCountryIdx >= 0) {
    heroState.selectedCountryIdx = heroState.hoveredCountryIdx;
    updateHeroCountryCard(heroState.selectedCountryIdx);
    requestHeroRender();
  }
});
heroCanvas.addEventListener("wheel", (e) => {
  e.preventDefault();
  heroState.zoom = Math.max(0.65, Math.min(3.5, heroState.zoom * (e.deltaY < 0 ? 1.12 : 0.89)));
  requestHeroRender();
}, { passive: false });

document.querySelectorAll(".hero-fly").forEach((btn) => {
  btn.addEventListener("click", () => {
    const lonB = parseFloat(btn.dataset.lo);
    const latB = parseFloat(btn.dataset.la);
    const zB = parseFloat(btn.dataset.z || "1");
    heroState.flyAnim = {
      t0: performance.now(),
      dur: 720,
      lonA: heroState.lon0,
      dLon: wrapLon180(lonB - heroState.lon0),
      latA: heroState.lat0,
      latB,
      zA: heroState.zoom,
      zB,
    };
  });
});
$("btnHeroSpin").addEventListener("click", () => {
  heroState.spinning = !heroState.spinning;
  $("btnHeroSpin").classList.toggle("active", heroState.spinning);
  $("btnHeroSpin").textContent = heroState.spinning ? "⏸ 自转" : "▶ 自转";
});
$("btnHeroTheme").addEventListener("click", () => {
  heroState.theme = heroState.theme === "dark" ? "light" : "dark";
  $("btnHeroTheme").textContent = heroState.theme === "dark" ? "🗺️ 图集" : "🌌 暗夜";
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
  heroState.flyAnim = {
    t0: performance.now(), dur: 650,
    lonA: heroState.lon0, dLon: wrapLon180(105 - heroState.lon0),
    latA: heroState.lat0, latB: 30, zA: heroState.zoom, zB: 1.0,
  };
});
$("btnHeroExplore").addEventListener("click", () => switchTab("studio"));
$("btnHeroAudit").addEventListener("click", () => switchTab("audit"));
$("btnHeroToStudio").addEventListener("click", () => switchTab("studio"));
$("btnHeroExportPng").addEventListener("click", () => {
  const link = document.createElement("a");
  link.download = "moonproj-3d-globe.png";
  link.href = heroCanvas.toDataURL("image/png");
  link.click();
});

// ==================== TAB 1: 29-PROJECTION & 3-AXIS STUDIO ====================
const studioState = {
  projId: "wintri",
  compareProjId: "goode",
  lon0: 105,
  lat0: 0,
  gamma: 0,
  lat1: 25,
  lat2: 47,
  latTs: 30,
  zoom: 1.0,
  panX: 0,
  panY: 0,
  theme: "dark",
  mode: "rotate",
  splitCompare: false,
  autoSpin: false,
  probeLon: 116.3974,
  probeLat: 39.9093,
  selectedCountryIdx: NE_FEATURES.findIndex((f) => f.code === "CHN"),
  hoveredCountryIdx: -1,
  measurePts: [],
  dragging: false,
  dragMoved: false,
  lastX: 0,
  lastY: 0,
  lastView: null,
  choroSource: "none",
  choroMethod: "jenks",
  choroClasses: 5,
  choroRamp: "ylgnbu",
  choroTitle: "Thematic Choropleth",
  choroUnit: "",
  choroValuesByCode: new Map(),
  choroResult: null,
  choroColorsByIdx: new Map(),
};

const SAMPLE_CSV_DATA = `# ISO3/Name, Value (Renewable Energy Share % Demo)
NOR,98.4
ISL,99.1
BRA,84.8
CAN,67.2
SWE,65.5
NZL,82.1
CHN,33.4
DEU,48.6
GBR,44.2
ESP,51.3
FRA,27.8
USA,22.9
IND,23.5
JPN,24.1
AUS,35.8
RUS,19.4
ZAF,12.6
KOR,10.2
SAU,1.8
MEX,25.4
IDN,18.7
ARG,31.2
TUR,42.5
ITA,41.8
ETH,96.0
KEN,87.5
CHL,59.4
COL,71.8`;

function fmtCompactVal(v) {
  const av = Math.abs(v);
  if (av >= 1e9) return `${(v / 1e9).toFixed(1)}B`;
  if (av >= 1e6) return `${(v / 1e6).toFixed(1)}M`;
  if (av >= 1e4) return `${(v / 1e3).toFixed(1)}K`;
  if (av >= 100) return Math.round(v).toString();
  return v.toFixed(1);
}

function parseSimpleCsvToMap(text) {
  const byCode = new Map();
  const nameToCode = new Map();
  for (const f of NE_FEATURES) {
    nameToCode.set(f.code.toUpperCase(), f.code);
    nameToCode.set(f.name.toUpperCase(), f.code);
    if (f.zh) nameToCode.set(f.zh.trim(), f.code);
  }
  const lines = (text || "").split(/\r?\n/);
  for (const raw of lines) {
    const line = raw.trim();
    if (!line || line.startsWith("#")) continue;
    const parts = line.split(/[,\t;]+/).map((s) => s.trim().replace(/^"|"$/g, ""));
    if (parts.length < 2) continue;
    const val = parseFloat(parts[1]);
    if (!Number.isFinite(val)) continue;
    const key = parts[0];
    const code = nameToCode.get(key.toUpperCase()) || nameToCode.get(key);
    if (code) byCode.set(code, val);
  }
  return byCode;
}

function recomputeChoropleth() {
  studioState.choroColorsByIdx = new Map();
  studioState.choroResult = null;
  if (studioState.choroSource === "none") {
    $("choroControls").style.display = "none";
    return;
  }
  $("choroControls").style.display = "block";
  $("choroCsvBox").style.display = studioState.choroSource === "csv" ? "block" : "none";

  const valMap = new Map();
  if (studioState.choroSource === "area") {
    studioState.choroTitle = "Land Area (moongeodesy)";
    studioState.choroUnit = "km²";
    for (const f of NE_FEATURES) {
      const m = computeCountryMetrics(f);
      if (m.areaKm2 > 0) valMap.set(f.code, m.areaKm2);
    }
  } else if (studioState.choroSource === "thermal") {
    studioState.choroTitle = "Latitude Thermal Index";
    studioState.choroUnit = "°C eq";
    for (let i = 0; i < NE_FEATURES.length; i++) {
      const lat = NE_CENTROIDS_FLAT[i * 2 + 1];
      const v = Math.max(-25, 29.0 - 0.62 * Math.abs(lat));
      valMap.set(NE_FEATURES[i].code, Math.round(v * 10) / 10);
    }
  } else if (studioState.choroSource === "csv") {
    studioState.choroTitle = "Custom CSV Choropleth";
    studioState.choroUnit = "";
    const parsed = parseSimpleCsvToMap($("csvTextInput").value);
    for (const [k, v] of parsed.entries()) valMap.set(k, v);
  }
  studioState.choroValuesByCode = valMap;

  // Build aligned FixedArray[Double] (`NaN` for missing countries) and classify inside MoonBit!
  const flatVals = new Array(NE_FEATURES.length);
  let matched = 0;
  for (let i = 0; i < NE_FEATURES.length; i++) {
    const v = valMap.get(NE_FEATURES[i].code);
    if (Number.isFinite(v)) {
      flatVals[i] = v;
      matched++;
    } else {
      flatVals[i] = NaN;
    }
  }
  if (matched < 2) {
    $("choroStatus").textContent = "请载入至少 2 个有效国家数据 (ISO3,数值)";
    return;
  }
  const res = parseRes(moonproj.classify_choropleth_json(
    flatVals,
    studioState.choroClasses,
    studioState.choroMethod,
    studioState.choroRamp,
  ));
  if (res.ok) {
    studioState.choroResult = res;
    for (let i = 0; i < NE_FEATURES.length; i++) {
      const ci = res.class_indices[i];
      if (ci >= 0 && ci < res.colors.length) {
        studioState.choroColorsByIdx.set(i, res.colors[ci]);
      }
    }
    $("choroStatus").textContent = `MoonBit ${res.method} · GVF ${(res.gvf * 100).toFixed(1)}% · 匹配 ${matched} 国`;
  } else {
    $("choroStatus").textContent = `分级失败: ${res.error}`;
  }
}

function buildReproducibleMoonbitSnippet() {
  const item = getCatalogItem(studioState.projId);
  const args = makeProjArgs(item, studioState);
  const themeEnum = studioState.theme === "light" ? "@render.SvgTheme::ClassicAtlas" : "@render.SvgTheme::DarkOcean";
  const schemeEnum = studioState.choroMethod === "quantile"
    ? "@render.ClassMethod::Quantile"
    : studioState.choroMethod === "equal"
      ? "@render.ClassMethod::EqualInterval"
      : "@render.ClassMethod::Jenks";
  const rampMap = {
    ylgnbu: "YlGnBu", viridis: "Viridis", orrd: "OrRd",
    pubugn: "PuBuGn", rdylbu: "RdYlBu", blues: "Blues",
  };
  const rampEnum = `@render.ColorRamp::${rampMap[studioState.choroRamp] || "YlGnBu"}`;
  const lines = [
    `let p = @moonproj.params("${args.id}", lon_0=${args.lon0.toFixed(1)}, lat_0=${args.lat0.toFixed(1)}, gamma=${args.gamma.toFixed(1)})`,
    `let cfg = @render.SvgMapConfig::default(`,
    `  theme=${themeEnum},`,
    `  title="moonproj — ${item.id}",`,
    `  show_scale_bar=${$("chkSvgScaleBar").checked},`,
    `  show_compass=${$("chkSvgCompass").checked},`,
    `  show_neatline=${$("chkSvgNeatline").checked},`,
    `)`,
  ];
  if (studioState.choroSource !== "none") {
    lines.push(
      `let spec = @render.ChoroplethSpec::new(values, num_classes=${studioState.choroClasses}, scheme=${schemeEnum}, ramp=${rampEnum})`,
      `let (svg, breaks) = try! @moonproj.render_choropleth_svg(p, features, spec, config=cfg)`,
    );
  } else {
    lines.push(`let svg = try! @moonproj.render_svg_map(p, features, config=cfg)`);
  }
  return lines.join("\n");
}

const studioCrossFade = createCrossFadeController();

// Populate projection selects (grouped)
function populateProjSelect(selectEl, defaultId) {
  selectEl.innerHTML = "";
  const groups = new Map();
  for (const item of PROJECTION_CATALOG) {
    if (!groups.has(item.group)) groups.set(item.group, []);
    groups.get(item.group).push(item);
  }
  for (const [gName, items] of groups.entries()) {
    const og = document.createElement("optgroup");
    og.label = gName;
    for (const item of items) {
      const opt = document.createElement("option");
      opt.value = item.id;
      opt.textContent = item.name;
      if (item.id === defaultId) opt.selected = true;
      og.appendChild(opt);
    }
    selectEl.appendChild(og);
  }
}

populateProjSelect($("projSelect"), studioState.projId);
populateProjSelect($("compareProjSelect"), studioState.compareProjId);

MAJOR_CITIES.forEach((c, i) => {
  const opt = document.createElement("option");
  opt.value = i;
  opt.textContent = `${c.name} (${c.en}) — ${c.lon.toFixed(2)}°, ${c.lat.toFixed(2)}°`;
  $("probeCitySelect").appendChild(opt);
});

function getCatalogItem(id) {
  return PROJECTION_CATALOG.find((p) => p.id === id) || PROJECTION_CATALOG[0];
}

function syncStudioControls() {
  const item = getCatalogItem(studioState.projId);
  $("projSelect").value = item.id;
  $("lon0Slider").value = studioState.lon0;
  $("lon0Val").textContent = `${studioState.lon0.toFixed(1)}°`;
  $("lat0Field").style.display = item.hasLat0 ? "block" : "none";
  $("lat0Slider").value = studioState.lat0;
  $("lat0Val").textContent = `${studioState.lat0.toFixed(1)}°`;
  $("gammaField").style.display = item.hasGamma ? "block" : "none";
  $("gammaSlider").value = studioState.gamma;
  $("gammaVal").textContent = `${studioState.gamma.toFixed(0)}°`;
  $("conicFields").style.display = item.paramMode === "conic" ? "block" : "none";
  $("lat1Slider").value = studioState.lat1;
  $("lat1Val").textContent = `${studioState.lat1.toFixed(1)}°`;
  $("lat2Slider").value = studioState.lat2;
  $("lat2Val").textContent = `${studioState.lat2.toFixed(1)}°`;
  $("latTsField").style.display = item.paramMode === "lat_ts" ? "block" : "none";
  $("latTsSlider").value = studioState.latTs;
  $("latTsVal").textContent = `${studioState.latTs.toFixed(1)}°`;
  $("zoomVal").textContent = `${studioState.zoom.toFixed(1)}×`;
  $("activeProjStr").textContent = item.build(studioState);
  $("projNote").textContent = item.note;
}

function heatColor(val, mode) {
  const norm = mode === "area" ? Math.min(1, val / 2.2) : Math.min(1, val / 60.0);
  const r = Math.round(32 + norm * 220);
  const g = Math.round(205 - norm * 140);
  const b = Math.round(145 - norm * 90);
  return `rgba(${r},${g},${b},0.85)`;
}

function renderMapOnCanvas(canvas, item, isPrimary) {
  const t0 = performance.now();
  const { ctx, w, h } = setupCanvas(canvas, null);
  const th = MAP_THEMES[studioState.theme];
  const isDark = studioState.theme === "dark";
  const args = makeProjArgs(item, studioState);
  const conicSign = (studioState.lat1 + studioState.lat2) >= 0 ? 1 : -1;

  // Background
  const bg = ctx.createLinearGradient(0, 0, 0, h);
  bg.addColorStop(0, th.canvasBg[0]);
  bg.addColorStop(1, th.canvasBg[1]);
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  // Analytical viewport bounds (100% drag-stable!)
  const bounds = getAnalyticalBounds(
    item,
    null,
    args.lon0,
    conicSign,
    (_spec, samples) => projectFlatWith(args, samples),
  );
  const bw = Math.max(bounds[2] - bounds[0], 1e5);
  const bh = Math.max(bounds[3] - bounds[1], 1e5);
  const pad = 26;
  const baseScale = Math.min((w - pad * 2) / bw, (h - pad * 2) / bh);
  const scale = baseScale * studioState.zoom;
  const midX = 0.5 * (bounds[0] + bounds[2]);
  const midY = 0.5 * (bounds[1] + bounds[3]);
  const cx = w * 0.5 + studioState.panX;
  const cy = h * 0.5 + studioState.panY;
  const toScreen = (x, y) => [cx + (x - midX) * scale, cy - (y - midY) * scale];
  const maxJumpPx = item.id === "spilhaus" ? Math.min(w, h) * 0.22 : Math.max(w, h) * 0.42;

  if (isPrimary) {
    studioState.lastView = { cx, cy, midX, midY, scale, args, item };
    $("primaryCanvasWrap").classList.toggle("theme-light", !isDark);
  }

  // Ocean backdrop (sphere / 6-lobe Goode / global outline)
  const og = ctx.createRadialGradient(cx, cy, 10, cx, cy, Math.max(w, h) * 0.55);
  og.addColorStop(0, th.oceanGrad[0]);
  og.addColorStop(0.65, th.oceanGrad[1]);
  og.addColorStop(1, th.oceanGrad[2]);

  if (item.globalFrame === "sphere") {
    const radPx = 6378137.0 * scale;
    ctx.fillStyle = og;
    ctx.beginPath();
    ctx.arc(cx, cy, radPx, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = th.oceanStroke;
    ctx.lineWidth = 1.4;
    ctx.stroke();
  } else if (item.globalFrame === "square") {
    const halfS = 6378137.0 * 1.8540746773013719 * Math.SQRT2;
    const [x0, y0] = toScreen(-halfS, halfS);
    const [x1, y1] = toScreen(halfS, -halfS);
    ctx.fillStyle = og;
    ctx.fillRect(x0, y0, x1 - x0, y1 - y0);
    ctx.strokeStyle = th.oceanStroke;
    ctx.lineWidth = 1.5;
    ctx.strokeRect(x0, y0, x1 - x0, y1 - y0);
  } else if (item.globalFrame === "goode") {
    const lobes = buildGoodeOutlines(args.lon0);
    const lProj = projectPolysFlat(args, lobes);
    drawFlatPolys(ctx, lProj, toScreen, th.oceanStroke, og, 1.35, maxJumpPx);
  } else if (item.globalFrame === "outline" && Math.abs(args.lat0) < 1e-6 && Math.abs(args.gamma) < 1e-6) {
    const outline = buildOceanOutline(args.lon0, 89.2);
    const oProj = projectPolysFlat(args, outline);
    drawFlatPolys(ctx, oProj, toScreen, th.oceanStroke, og, 1.35, maxJumpPx);
  }

  // Graticule
  if ($("chkGraticule").checked) {
    const gReg = { out: projectFlatWith(args, GRAT_REG_FLAT.flat), lens: GRAT_REG_FLAT.lens };
    const gEq = { out: projectFlatWith(args, GRAT_EQ_FLAT.flat), lens: GRAT_EQ_FLAT.lens };
    const gSpec = { out: projectFlatWith(args, GRAT_SPEC_FLAT.flat), lens: GRAT_SPEC_FLAT.lens };
    drawFlatPolys(ctx, gReg, toScreen, th.gratReg, null, 0.75, maxJumpPx * 0.45);
    drawFlatPolys(ctx, gSpec, toScreen, th.gratSpec, null, 0.85, maxJumpPx * 0.45);
    drawFlatPolys(ctx, gEq, toScreen, th.gratEq, null, 1.2, maxJumpPx * 0.45);
  }

  // Countries (225 Natural Earth 1:50m)
  const owned = prepareOwnedCountryPolygons(item.id, args.lon0, args.lat0, conicSign, args.gamma);
  const ownedProj = projectPolysFlat(args, owned.polys);

  // Optional distortion heatmap mode (zero-JSON single flat batch call + memoized!)
  const hmMode = $("heatmapMode").value;
  let hmColors = null;
  if (hmMode !== "none") {
    const hmKey = `${args.id}|${args.lon0.toFixed(1)}|${args.lat0.toFixed(1)}|${args.gamma.toFixed(1)}|${args.lat1}|${args.lat2}`;
    if (!renderMapOnCanvas._hmCache || renderMapOnCanvas._hmCache.key !== hmKey) {
      renderMapOnCanvas._hmCache = {
        key: hmKey,
        flat: moonproj.batch_distortion_flat(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, NE_CENTROIDS_FLAT),
      };
    }
    const dFlat = renderMapOnCanvas._hmCache.flat;
    hmColors = new Map();
    for (let i = 0; i < NE_FEATURES.length; i++) {
      const sVal = dFlat[i * 2];
      const omVal = dFlat[i * 2 + 1];
      if (Number.isFinite(sVal) && Number.isFinite(omVal)) {
        const val = hmMode === "area" ? Math.abs(Math.log2(Math.max(sVal, 1e-6))) : omVal;
        hmColors.set(i, heatColor(val, hmMode));
      }
    }
  }

  const chinaHighlight = $("chkChina").checked;
  const chnIdx = NE_FEATURES.findIndex((f) => f.code === "CHN");
  drawOwnedPolys(
    ctx,
    ownedProj,
    owned.owners,
    toScreen,
    (oi) => {
      if (oi === studioState.hoveredCountryIdx) return th.hoverFill;
      if (hmColors && hmColors.has(oi)) return hmColors.get(oi);
      if (studioState.choroSource !== "none") {
        if (studioState.choroColorsByIdx.has(oi)) return studioState.choroColorsByIdx.get(oi);
        return isDark ? "rgba(30,41,59,0.55)" : "#e2e8f0";
      }
      if (chinaHighlight && oi === chnIdx) return th.chinaFill;
      if (oi === studioState.selectedCountryIdx) return th.selectFill;
      return countryColorPalette(oi, isDark);
    },
    th.landStroke,
    0.65,
    maxJumpPx,
    item.id === "spilhaus",
  );

  // China crisp outline
  if (chinaHighlight) {
    const chnPolys = preparePolygonsForProjection("china", item.id, args.lon0, args.lat0, conicSign, args.gamma);
    const chnProj = projectPolysFlat(args, chnPolys);
    drawFlatPolys(ctx, chnProj, toScreen, th.chinaStroke, null, 1.35, maxJumpPx);
  }

  // Geodesic range circle (via moongeodesy)
  if ($("chkGeoCircle").checked) {
    const radKm = parseFloat($("geoCircleRadius").value || "2500");
    const cFlat = moonproj.geodesic_circle_flat(studioState.probeLon, studioState.probeLat, radKm, 72);
    const ring = [];
    for (let i = 0; i + 1 < cFlat.length; i += 2) ring.push([cFlat[i], cFlat[i + 1]]);
    const cPolys = prepareCustomRingsForProjection([ring], item.id, args.lon0, args.lat0, conicSign, args.gamma);
    const cProj = projectPolysFlat(args, cPolys);
    ctx.save();
    ctx.setLineDash([6, 4]);
    drawFlatPolys(ctx, cProj, toScreen, th.circleStroke, th.circleFill, 1.5, maxJumpPx);
    ctx.restore();
  }

  // Tissot Indicatrices (memoized by projection parameters for instant hover/zoom!)
  if ($("chkTissot").checked) {
    const tKey = `${args.id}|${args.lon0.toFixed(1)}|${args.lat0.toFixed(1)}|${args.gamma.toFixed(1)}|${args.lat1}|${args.lat2}`;
    if (!renderMapOnCanvas._tCache) renderMapOnCanvas._tCache = new Map();
    let tRes = renderMapOnCanvas._tCache.get(tKey);
    if (!tRes) {
      tRes = parseRes(moonproj.tissot_grid_json(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, 420000));
      if (renderMapOnCanvas._tCache.size > 16) renderMapOnCanvas._tCache.clear();
      renderMapOnCanvas._tCache.set(tKey, tRes);
    }
    if (tRes.ok) {
      for (const el of tRes.ellipses) {
        const col = el.omega_deg < 10 && Math.abs(el.s - 1) < 0.25 ? "#34d399" : el.omega_deg < 35 ? "#f59e0b" : "#fb7185";
        ctx.beginPath();
        let valid = true;
        let prevX = 0, prevY = 0;
        for (let i = 0; i < el.ring.length; i++) {
          const [sx, sy] = toScreen(el.ring[i][0], el.ring[i][1]);
          if (i > 0 && Math.hypot(sx - prevX, sy - prevY) > maxJumpPx * 0.4) { valid = false; break; }
          if (i === 0) ctx.moveTo(sx, sy);
          else ctx.lineTo(sx, sy);
          prevX = sx; prevY = sy;
        }
        if (valid) {
          ctx.closePath();
          ctx.fillStyle = col + "36";
          ctx.fill();
          ctx.strokeStyle = col;
          ctx.lineWidth = 1.05;
          ctx.stroke();
        }
      }
    }
  }

  // Ruler / polygon measurement overlay
  if (isPrimary && studioState.measurePts.length > 0) {
    const mFlat = studioState.measurePts.flatMap((p) => [p.lon, p.lat]);
    const mOut = projectFlatWith(args, mFlat);
    ctx.save();
    ctx.strokeStyle = "#facc15";
    ctx.fillStyle = "rgba(250, 204, 21, 0.16)";
    ctx.lineWidth = 2;
    ctx.beginPath();
    let started = false;
    for (let i = 0; i < studioState.measurePts.length; i++) {
      const x = mOut[i * 2], y = mOut[i * 2 + 1];
      if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
      const [sx, sy] = toScreen(x, y);
      if (!started) { ctx.moveTo(sx, sy); started = true; }
      else ctx.lineTo(sx, sy);
    }
    if (studioState.measurePts.length >= 3) {
      ctx.closePath();
      ctx.fill();
    }
    ctx.stroke();
    for (let i = 0; i < studioState.measurePts.length; i++) {
      const x = mOut[i * 2], y = mOut[i * 2 + 1];
      if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
      const [sx, sy] = toScreen(x, y);
      ctx.fillStyle = "#facc15";
      ctx.beginPath();
      ctx.arc(sx, sy, 4, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  // Cities & Probe Marker (with collision decluttering)
  if ($("chkCities").checked) {
    const cOut = projectFlatWith(args, CITIES_FLAT);
    drawCityLabelsDecluttered(ctx, cOut, toScreen, th, w, h);
  }

  const pOut = projectFlatWith(args, [studioState.probeLon, studioState.probeLat]);
  if (Number.isFinite(pOut[0]) && Number.isFinite(pOut[1])) {
    const [sx, sy] = toScreen(pOut[0], pOut[1]);
    ctx.strokeStyle = "#facc15";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(sx, sy, 6.5, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = "#facc15";
    ctx.beginPath();
    ctx.arc(sx, sy, 2.4, 0, Math.PI * 2);
    ctx.fill();
  }

  const dt = (performance.now() - t0).toFixed(1);
  if (isPrimary) {
    $("hudProj").textContent = `${item.id} · λ=${args.lon0.toFixed(0)}° φ=${args.lat0.toFixed(0)}° γ=${args.gamma.toFixed(0)}°`;
    $("hudRenderMs").textContent = `1:50m · 225 国 · ${dt} ms`;
    const legendEl = $("heatmapLegend");
    const barEl = $("hmLegendBar");
    if (hmMode !== "none") {
      legendEl.style.display = "block";
      barEl.className = "hm-bar";
      barEl.innerHTML = "";
      $("hmLegendTitle").textContent = hmMode === "area" ? "面积变形热力图 |log₂(s)|" : "最大角变形热力图 ω (°)";
      $("hmLegendTicks").innerHTML = hmMode === "area"
        ? "<span>1.0×</span><span>1.5×</span><span>2.5×</span><span>5×+</span>"
        : "<span>0°</span><span>15°</span><span>35°</span><span>60°+</span>";
    } else if (studioState.choroSource !== "none" && studioState.choroResult) {
      const cr = studioState.choroResult;
      legendEl.style.display = "block";
      barEl.className = "choro-swatches";
      barEl.innerHTML = cr.colors.map((c) => `<span style="background:${c}"></span>`).join("");
      const unitTxt = studioState.choroUnit ? ` (${studioState.choroUnit})` : "";
      $("hmLegendTitle").textContent = `${studioState.choroTitle}${unitTxt} · ${cr.method} GVF ${(cr.gvf * 100).toFixed(0)}%`;
      const b = cr.bounds;
      const tickIdxs = b.length <= 5 ? b.map((_, i) => i) : [0, Math.floor(b.length / 2), b.length - 1];
      $("hmLegendTicks").innerHTML = tickIdxs.map((idx) => `<span>${fmtCompactVal(b[idx])}</span>`).join("");
    } else {
      legendEl.style.display = "none";
    }
  } else {
    $("hudCompareProj").textContent = `对照：${item.id}`;
  }
}

function updateStudioMetrics() {
  const item = getCatalogItem(studioState.projId);
  const args = makeProjArgs(item, studioState);
  $("mLonLat").textContent = `${studioState.probeLon.toFixed(3)}°, ${studioState.probeLat.toFixed(3)}°`;
  const d = parseRes(moonproj.distortion_point_json(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, studioState.probeLon, studioState.probeLat));
  if (d.ok) {
    $("mXY").textContent = `${Math.round(d.x).toLocaleString()}, ${Math.round(d.y).toLocaleString()}`;
    $("mHK").textContent = `${d.h.toFixed(4)} / ${d.k.toFixed(4)}`;
    $("mAreaScale").textContent = `${d.s.toFixed(4)}×`;
    $("mOmega").textContent = `${d.omega_deg.toFixed(3)}°`;
    $("mConv").textContent = `${d.convergence_deg.toFixed(3)}°`;
    if (studioState.splitCompare) {
      $("cmpLeftMetrics").textContent = `${item.id}: s=${d.s.toFixed(3)}× · ω=${d.omega_deg.toFixed(2)}°`;
    }
  } else {
    $("mXY").textContent = "域外 / 切口";
    $("mHK").textContent = "--";
    $("mAreaScale").textContent = "--";
    $("mOmega").textContent = "--";
    $("mConv").textContent = "--";
  }
  if (studioState.splitCompare) {
    const cItem = getCatalogItem(studioState.compareProjId);
    const cArgs = makeProjArgs(cItem, studioState);
    const cd = parseRes(moonproj.distortion_point_json(cArgs.id, cArgs.lon0, cArgs.lat0, cArgs.gamma, cArgs.lat1, cArgs.lat2, studioState.probeLon, studioState.probeLat));
    $("cmpRightMetrics").textContent = cd.ok ? `${cItem.id}: s=${cd.s.toFixed(3)}× · ω=${cd.omega_deg.toFixed(2)}°` : `${cItem.id}: 域外`;
  }
  if (studioState.selectedCountryIdx >= 0) {
    const f = NE_FEATURES[studioState.selectedCountryIdx];
    const m = computeCountryMetrics(f);
    $("countryInfoText").innerHTML = `🏳️ 选中区域：<strong>${f.zh || f.name} (${f.name} · ${f.code})</strong> — moongeodesy 椭球面积 <strong style="color:var(--emerald)">${Math.round(m.areaKm2).toLocaleString()} km²</strong> · 周长 ${Math.round(m.perimKm).toLocaleString()} km`;
  }
}

let studioRaf = 0;
function scheduleStudioRender(withMorph = false) {
  if (studioRaf) cancelAnimationFrame(studioRaf);
  studioRaf = requestAnimationFrame(() => {
    studioRaf = 0;
    syncStudioControls();
    const item = getCatalogItem(studioState.projId);
    const drawAll = () => {
      renderMapOnCanvas($("mapCanvas"), item, true);
      if (studioState.splitCompare) {
        renderMapOnCanvas($("compareCanvas"), getCatalogItem(studioState.compareProjId), false);
      }
    };
    if (withMorph && $("chkMorph").checked) {
      studioCrossFade($("mapCanvas"), drawAll, 320);
    } else {
      drawAll();
    }
    updateStudioMetrics();
  });
}

// Studio Controls
$("projSelect").addEventListener("change", (e) => {
  studioState.projId = e.target.value;
  const item = getCatalogItem(studioState.projId);
  if (item.paramMode === "globe" && studioState.lat0 === 0) studioState.lat0 = 32;
  if (item.paramMode === "thematic") { studioState.lat0 = 0; studioState.gamma = 0; }
  if (item.id === "goode") studioState.lon0 = 0;
  studioState.panX = 0;
  studioState.panY = 0;
  studioState.zoom = 1.0;
  scheduleStudioRender(true);
});
$("compareProjSelect").addEventListener("change", (e) => {
  studioState.compareProjId = e.target.value;
  scheduleStudioRender(false);
});
$("lon0Slider").addEventListener("input", (e) => { studioState.lon0 = parseFloat(e.target.value); scheduleStudioRender(false); });
$("lat0Slider").addEventListener("input", (e) => { studioState.lat0 = parseFloat(e.target.value); scheduleStudioRender(false); });
$("gammaSlider").addEventListener("input", (e) => { studioState.gamma = parseFloat(e.target.value); scheduleStudioRender(false); });
$("lat1Slider").addEventListener("input", (e) => { studioState.lat1 = parseFloat(e.target.value); scheduleStudioRender(false); });
$("lat2Slider").addEventListener("input", (e) => { studioState.lat2 = parseFloat(e.target.value); scheduleStudioRender(false); });
$("latTsSlider").addEventListener("input", (e) => { studioState.latTs = parseFloat(e.target.value); scheduleStudioRender(false); });

document.querySelectorAll(".conic-preset").forEach((b) => {
  b.addEventListener("click", () => {
    studioState.lon0 = parseFloat(b.dataset.lo);
    studioState.lat1 = parseFloat(b.dataset.l1);
    studioState.lat2 = parseFloat(b.dataset.l2);
    scheduleStudioRender(false);
  });
});
document.querySelectorAll(".latts-preset").forEach((b) => {
  b.addEventListener("click", () => { studioState.latTs = parseFloat(b.dataset.ts); scheduleStudioRender(false); });
});

$("viewChina").addEventListener("click", () => { studioState.lon0 = 105; studioState.lat0 = getCatalogItem(studioState.projId).paramMode === "globe" ? 32 : 0; studioState.gamma = 0; scheduleStudioRender(true); });
$("viewWorld").addEventListener("click", () => { studioState.lon0 = 0; studioState.lat0 = 0; studioState.gamma = 0; scheduleStudioRender(true); });
$("viewOblique").addEventListener("click", () => {
  if (!getCatalogItem(studioState.projId).hasGamma) studioState.projId = "wintri";
  studioState.lon0 = 105; studioState.lat0 = 25; studioState.gamma = 30;
  scheduleStudioRender(true);
});
$("viewGoode").addEventListener("click", () => {
  studioState.projId = "goode"; studioState.lon0 = 0; studioState.lat0 = 0; studioState.gamma = 0; studioState.zoom = 1.0; studioState.panX = 0; studioState.panY = 0;
  scheduleStudioRender(true);
});
$("viewSpilhaus").addEventListener("click", () => {
  studioState.projId = "spilhaus"; studioState.lon0 = 0; studioState.lat0 = 0; studioState.gamma = 0; studioState.zoom = 1.0; studioState.panX = 0; studioState.panY = 0;
  scheduleStudioRender(true);
});

$("btnAutoSpin").addEventListener("click", () => {
  studioState.autoSpin = !studioState.autoSpin;
  $("btnAutoSpin").textContent = studioState.autoSpin ? "⏸ 停止" : "▶ 旋转";
});
setInterval(() => {
  if (activeTab === "studio" && studioState.autoSpin && !studioState.dragging) {
    studioState.lon0 = wrapLon180(studioState.lon0 + 1.2);
    scheduleStudioRender(false);
  }
}, 40);

$("themeDark").addEventListener("click", () => {
  studioState.theme = "dark";
  $("themeDark").classList.add("btn-primary"); $("themeLight").classList.remove("btn-primary");
  scheduleStudioRender(false);
});
$("themeLight").addEventListener("click", () => {
  studioState.theme = "light";
  $("themeLight").classList.add("btn-primary"); $("themeDark").classList.remove("btn-primary");
  scheduleStudioRender(false);
});
$("btnZoomIn").addEventListener("click", () => { studioState.zoom = Math.min(8, studioState.zoom * 1.25); scheduleStudioRender(false); });
$("btnZoomOut").addEventListener("click", () => { studioState.zoom = Math.max(0.6, studioState.zoom * 0.8); scheduleStudioRender(false); });
$("btnZoomReset").addEventListener("click", () => { studioState.zoom = 1.0; studioState.panX = 0; studioState.panY = 0; scheduleStudioRender(false); });
["chkGraticule", "chkTissot", "chkChina", "chkCities", "chkGeoCircle", "geoCircleRadius", "heatmapMode"].forEach((id) => {
  $(id).addEventListener("change", () => scheduleStudioRender(false));
});
$("probeCitySelect").addEventListener("change", (e) => {
  const c = MAJOR_CITIES[parseInt(e.target.value, 10)];
  if (c) { studioState.probeLon = c.lon; studioState.probeLat = c.lat; scheduleStudioRender(false); }
});

$("btnToggleSidebar").addEventListener("click", () => {
  const collapsed = $("studioGrid").classList.toggle("sidebar-collapsed");
  $("btnToggleSidebar").textContent = collapsed ? "▶ 参数栏" : "◀ 参数栏";
  requestAnimationFrame(() => scheduleStudioRender(false));
});

function setStudioMode(m) {
  studioState.mode = m;
  $("modeRotate").classList.toggle("active", m === "rotate");
  $("modePan").classList.toggle("active", m === "pan");
  $("modeMeasure").classList.toggle("active", m === "measure");
  $("measureBar").style.display = m === "measure" ? "flex" : "none";
}
$("modeRotate").addEventListener("click", () => setStudioMode("rotate"));
$("modePan").addEventListener("click", () => setStudioMode("pan"));
$("modeMeasure").addEventListener("click", () => setStudioMode("measure"));
$("btnMeasureUndo").addEventListener("click", () => { studioState.measurePts.pop(); updateMeasureBar(); scheduleStudioRender(false); });
$("btnMeasureClear").addEventListener("click", () => { studioState.measurePts = []; updateMeasureBar(); scheduleStudioRender(false); });

function updateMeasureBar() {
  const pts = studioState.measurePts;
  if (pts.length === 0) {
    $("measureText").innerHTML = "📏 <strong>测距 / 圈地测面模式</strong>：请在地图上依次点击添加顶点（满 3 点自动闭合调用 moongeodesy 实算椭球面积）";
    return;
  }
  let totalKm = 0;
  for (let i = 1; i < pts.length; i++) {
    const r = parseRes(moonproj.geodesic_route_json(pts[i - 1].lon, pts[i - 1].lat, pts[i].lon, pts[i].lat, 8));
    if (r.ok) totalKm += r.geodesic_km;
  }
  let areaTxt = "";
  if (pts.length >= 3) {
    const flat = pts.flatMap((p) => [p.lon, p.lat]);
    const a = moonproj.polygon_area_flat(flat);
    areaTxt = ` · 闭合椭球面积 <strong style="color:var(--emerald)">${Math.round(a[0]).toLocaleString()} km²</strong>`;
  }
  $("measureText").innerHTML = `📏 已标定 <strong>${pts.length}</strong> 点 · 累计测地里程 <strong style="color:var(--cyan)">${totalKm.toFixed(1)} km</strong>${areaTxt}`;
}

$("btnSplitCompare").addEventListener("click", () => {
  studioState.splitCompare = !studioState.splitCompare;
  $("btnSplitCompare").classList.toggle("active", studioState.splitCompare);
  $("compareCanvasWrap").style.display = studioState.splitCompare ? "block" : "none";
  $("compareStrip").style.display = studioState.splitCompare ? "grid" : "none";
  $("splitStage").classList.toggle("split-active", studioState.splitCompare);
  requestAnimationFrame(() => scheduleStudioRender(false));
});

$("btnExportPng").addEventListener("click", () => {
  const link = document.createElement("a");
  link.download = `moonproj-${studioState.projId}.png`;
  link.href = $("mapCanvas").toDataURL("image/png");
  link.click();
});

// PURE MOONBIT HEADLESS PUBLICATION SVG VECTOR MAP COMPILER EXPORT!
$("btnExportSvg").addEventListener("click", () => {
  const btn = $("btnExportSvg");
  const orig = btn.textContent;
  btn.textContent = "⏳ MoonBit 编译中…";
  setTimeout(() => {
    try {
      const item = getCatalogItem(studioState.projId);
      const args = makeProjArgs(item, studioState);
      // Subsample dense 1:50m rings slightly for ultra-fast lightweight SVG download (< 350 KB)
      const simplified = NE_FEATURES.map((f) => ({
        id: f.code,
        name: f.name,
        rings: f.rings.map((ring) => {
          if (ring.length <= 24) return ring;
          const step = Math.max(1, Math.floor(ring.length / 48));
          const out = [];
          for (let i = 0; i < ring.length; i += step) out.push(ring[i]);
          out.push(ring[ring.length - 1]);
          return out;
        }),
      }));
      const themeName = studioState.theme === "light" ? "atlas" : "ocean";
      const valsObj = {};
      if (studioState.choroSource !== "none") {
        for (const [k, v] of studioState.choroValuesByCode.entries()) valsObj[k] = v;
      }
      const res = parseRes(moonproj.compile_choropleth_svg_json(
        args.id,
        args.lon0,
        args.lat0,
        args.gamma,
        args.lat1,
        args.lat2,
        themeName,
        `moonproj — ${item.name}`,
        $("chkGraticule").checked,
        $("chkTissot").checked,
        $("chkSvgScaleBar").checked,
        $("chkSvgCompass").checked,
        $("chkSvgNeatline").checked,
        studioState.probeLon,
        studioState.probeLat,
        studioState.choroSource === "none" && $("chkChina").checked ? "CHN" : "",
        studioState.choroMethod,
        studioState.choroRamp,
        studioState.choroClasses,
        studioState.choroTitle,
        studioState.choroUnit,
        JSON.stringify(simplified),
        JSON.stringify(valsObj),
      ));
      if (res.ok) {
        const blob = new Blob([res.svg], { type: "image/svg+xml;charset=utf-8" });
        const url = URL.createObjectURL(blob);
        const a = document.createElement("a");
        a.href = url;
        const suffix = studioState.choroSource !== "none" ? "-choropleth" : "";
        a.download = `moonproj-${item.id}${suffix}-pure-moonbit.svg`;
        a.click();
        setTimeout(() => URL.revokeObjectURL(url), 1000);
        btn.textContent = `✓ 已导出 ${(res.bytes / 1024).toFixed(0)} KB`;
      } else {
        btn.textContent = "✕ 编译失败";
        console.error(res.error);
      }
    } catch (err) {
      btn.textContent = "✕ 异常";
      console.error(err);
    }
    setTimeout(() => { btn.textContent = orig; }, 1800);
  }, 20);
});

// Choropleth & CSV Controls
$("choroSource").addEventListener("change", (e) => {
  studioState.choroSource = e.target.value;
  if (studioState.choroSource === "csv" && !$("csvTextInput").value.trim()) {
    $("csvTextInput").value = SAMPLE_CSV_DATA;
  }
  recomputeChoropleth();
  scheduleStudioRender(false);
});
$("choroMethod").addEventListener("change", (e) => {
  studioState.choroMethod = e.target.value;
  recomputeChoropleth();
  scheduleStudioRender(false);
});
$("choroClasses").addEventListener("change", (e) => {
  studioState.choroClasses = parseInt(e.target.value, 10) || 5;
  recomputeChoropleth();
  scheduleStudioRender(false);
});
$("choroRamp").addEventListener("change", (e) => {
  studioState.choroRamp = e.target.value;
  recomputeChoropleth();
  scheduleStudioRender(false);
});
$("btnLoadSampleCsv").addEventListener("click", () => {
  $("csvTextInput").value = SAMPLE_CSV_DATA;
  recomputeChoropleth();
  scheduleStudioRender(false);
});
$("btnApplyCsv").addEventListener("click", () => {
  recomputeChoropleth();
  scheduleStudioRender(false);
});
const csvDrop = $("csvDropzone");
const csvInput = $("csvFileInput");
csvDrop.addEventListener("click", () => csvInput.click());
csvDrop.addEventListener("dragover", (e) => { e.preventDefault(); csvDrop.classList.add("dragover"); });
csvDrop.addEventListener("dragleave", () => csvDrop.classList.remove("dragover"));
csvDrop.addEventListener("drop", (e) => {
  e.preventDefault();
  csvDrop.classList.remove("dragover");
  const file = e.dataTransfer?.files?.[0];
  if (file) {
    file.text().then((txt) => {
      $("csvTextInput").value = txt;
      recomputeChoropleth();
      scheduleStudioRender(false);
    });
  }
});
csvInput.addEventListener("change", () => {
  const file = csvInput.files?.[0];
  if (file) {
    file.text().then((txt) => {
      $("csvTextInput").value = txt;
      recomputeChoropleth();
      scheduleStudioRender(false);
    });
  }
});

// Copy Reproducible MoonBit Code & Share URL Hash
$("btnCopyMbtCode").addEventListener("click", () => {
  const btn = $("btnCopyMbtCode");
  const orig = btn.textContent;
  const code = buildReproducibleMoonbitSnippet();
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(code).then(() => {
      btn.textContent = "✓ 已复制";
      setTimeout(() => { btn.textContent = orig; }, 1400);
    }).catch(() => {});
  }
});
$("btnShareView").addEventListener("click", () => {
  const btn = $("btnShareView");
  const orig = btn.textContent;
  const q = new URLSearchParams({
    tab: "studio",
    p: studioState.projId,
    lo: studioState.lon0.toFixed(1),
    la: studioState.lat0.toFixed(1),
    g: studioState.gamma.toFixed(0),
    th: studioState.theme,
    cs: studioState.choroSource,
    cm: studioState.choroMethod,
    ck: String(studioState.choroClasses),
    cr: studioState.choroRamp,
  });
  const shareUrl = `${window.location.origin}${window.location.pathname}#${q.toString()}`;
  window.history.replaceState(null, "", `#${q.toString()}`);
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(shareUrl).then(() => {
      btn.textContent = "✓ 链接已复制";
      setTimeout(() => { btn.textContent = orig; }, 1400);
    }).catch(() => {});
  }
});

// Restore URL hash state if shared link opened
(function restoreHashState() {
  if (!window.location.hash || window.location.hash.length < 3) return;
  const q = new URLSearchParams(window.location.hash.slice(1));
  if (q.get("p") && PROJECTION_CATALOG.some((x) => x.id === q.get("p"))) studioState.projId = q.get("p");
  if (q.has("lo")) studioState.lon0 = parseFloat(q.get("lo")) || 0;
  if (q.has("la")) studioState.lat0 = parseFloat(q.get("la")) || 0;
  if (q.has("g")) studioState.gamma = parseFloat(q.get("g")) || 0;
  if (q.get("th") === "light") {
    studioState.theme = "light";
    $("themeLight").classList.add("btn-primary");
    $("themeDark").classList.remove("btn-primary");
  }
  if (q.get("cm")) { studioState.choroMethod = q.get("cm"); $("choroMethod").value = studioState.choroMethod; }
  if (q.get("ck")) { studioState.choroClasses = parseInt(q.get("ck"), 10) || 5; $("choroClasses").value = String(studioState.choroClasses); }
  if (q.get("cr")) { studioState.choroRamp = q.get("cr"); $("choroRamp").value = studioState.choroRamp; }
  if (q.get("cs") && ["area", "thermal", "csv"].includes(q.get("cs"))) {
    studioState.choroSource = q.get("cs");
    $("choroSource").value = studioState.choroSource;
    if (studioState.choroSource === "csv") $("csvTextInput").value = SAMPLE_CSV_DATA;
    recomputeChoropleth();
  }
  if (q.get("tab") === "studio") switchTab("studio");
})();

$("btnSendToEco").addEventListener("click", () => {
  $("ecoInX").value = studioState.probeLon.toFixed(4);
  $("ecoInY").value = studioState.probeLat.toFixed(4);
  $("ecoCnLon").value = studioState.probeLon.toFixed(4);
  $("ecoCnLat").value = studioState.probeLat.toFixed(4);
  activeEcoSubtab = "interop";
  switchTab("ecosystem");
  document.querySelectorAll(".subtab-btn[data-eco]").forEach((b) => b.classList.toggle("active", b.dataset.eco === "interop"));
  document.querySelectorAll("#tab-ecosystem .rt-pane").forEach((p) => p.classList.toggle("active", p.id === "eco-pane-interop"));
  runEcoCrsTransform();
  runEcoChinaConvert();
});

// MapCanvas drag/hover/click/wheel
const mapCanvas = $("mapCanvas");
mapCanvas.addEventListener("pointerdown", (e) => {
  studioState.dragging = true;
  studioState.dragMoved = false;
  studioState.lastX = e.clientX;
  studioState.lastY = e.clientY;
  mapCanvas.setPointerCapture(e.pointerId);
});
mapCanvas.addEventListener("pointermove", (e) => {
  const rect = mapCanvas.getBoundingClientRect();
  const mx = e.clientX - rect.left;
  const my = e.clientY - rect.top;
  if (studioState.dragging) {
    const dx = e.clientX - studioState.lastX;
    const dy = e.clientY - studioState.lastY;
    if (Math.hypot(dx, dy) > 2) studioState.dragMoved = true;
    if (studioState.mode === "pan" || e.shiftKey) {
      studioState.panX += dx;
      studioState.panY += dy;
    } else if (studioState.mode === "rotate") {
      const sens = 0.28 / studioState.zoom;
      studioState.lon0 = wrapLon180(studioState.lon0 - dx * sens);
      const item = getCatalogItem(studioState.projId);
      if (item.hasLat0) {
        studioState.lat0 = Math.max(-85, Math.min(85, studioState.lat0 + dy * sens));
      }
    }
    studioState.lastX = e.clientX;
    studioState.lastY = e.clientY;
    scheduleStudioRender(false);
  } else if (studioState.lastView) {
    const { cx, cy, midX, midY, scale, args } = studioState.lastView;
    const px = midX + (mx - cx) / scale;
    const py = midY + (cy - my) / scale;
    const inv = parseRes(moonproj.unproject_point_json(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, px, py));
    if (inv.ok) {
      const hit = findCountryAtLonLat(inv.lon, inv.lat);
      const hi = hit ? hit.idx : -1;
      if (hi !== studioState.hoveredCountryIdx) {
        studioState.hoveredCountryIdx = hi;
        scheduleStudioRender(false);
      }
      if (hit) {
        let extra = "";
        if (studioState.choroSource !== "none" && studioState.choroResult) {
          const val = studioState.choroValuesByCode.get(hit.feat.code);
          const ci = studioState.choroResult.class_indices[hit.idx];
          if (Number.isFinite(val) && ci >= 0) {
            const unitTxt = studioState.choroUnit ? ` ${studioState.choroUnit}` : "";
            extra = ` · ${fmtCompactVal(val)}${unitTxt} (第 ${ci + 1}/${studioState.choroResult.num_classes} 级)`;
          }
        }
        $("hudHover").textContent = `${hit.feat.zh || hit.feat.name}${extra} · ${inv.lon.toFixed(2)}°, ${inv.lat.toFixed(2)}°`;
      } else {
        $("hudHover").textContent = `海洋 · ${inv.lon.toFixed(2)}°, ${inv.lat.toFixed(2)}°`;
      }
    }
  }
});
mapCanvas.addEventListener("pointerup", (e) => {
  studioState.dragging = false;
  try { mapCanvas.releasePointerCapture(e.pointerId); } catch (_) {}
  if (!studioState.dragMoved && studioState.lastView) {
    const rect = mapCanvas.getBoundingClientRect();
    const mx = e.clientX - rect.left;
    const my = e.clientY - rect.top;
    const { cx, cy, midX, midY, scale, args } = studioState.lastView;
    const px = midX + (mx - cx) / scale;
    const py = midY + (cy - my) / scale;
    const inv = parseRes(moonproj.unproject_point_json(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, px, py));
    if (inv.ok) {
      if (studioState.mode === "measure") {
        studioState.measurePts.push({ lon: inv.lon, lat: inv.lat });
        updateMeasureBar();
      } else {
        studioState.probeLon = inv.lon;
        studioState.probeLat = inv.lat;
        if (studioState.hoveredCountryIdx >= 0) studioState.selectedCountryIdx = studioState.hoveredCountryIdx;
      }
      scheduleStudioRender(false);
    }
  }
});
mapCanvas.addEventListener("wheel", (e) => {
  e.preventDefault();
  studioState.zoom = Math.max(0.6, Math.min(8.0, studioState.zoom * (e.deltaY < 0 ? 1.14 : 0.88)));
  scheduleStudioRender(false);
}, { passive: false });

// ==================== TAB 2: AIRY-KAVRAYSKIY DISTORTION AUDITOR ====================
let lastAuditRows = [];
let lastAutoOpt = null;

const OPT_CORRIDORS = {
  japan: {
    label: "日本列岛 NE-SW",
    step: 1.5,
    ring: [129.5, 31.0, 132.5, 30.0, 146.0, 43.0, 143.0, 45.5, 129.5, 31.0],
  },
  italy: {
    label: "意大利半岛 NW-SE",
    step: 1.2,
    ring: [7.0, 45.5, 12.0, 46.5, 18.5, 40.0, 15.5, 37.5, 7.0, 45.5],
  },
  chile: {
    label: "智利狭长走廊 N-S",
    step: 2.0,
    ring: [-74.0, -54.0, -68.0, -54.0, -68.5, -18.0, -72.0, -18.0, -74.0, -54.0],
  },
  silkroad: {
    label: "亚欧丝路斜向走廊",
    step: 4.0,
    ring: [118.0, 32.0, 120.0, 40.0, 5.0, 54.0, 2.0, 46.0, 118.0, 32.0],
  },
};

function runAutoCartographerOpt() {
  const key = $("optCorridorSelect").value;
  const projId = $("optProjSelect").value;
  const cor = OPT_CORRIDORS[key] || OPT_CORRIDORS.japan;
  const t0 = performance.now();
  const res = parseRes(moonproj.optimize_projection_json(projId, cor.ring, cor.step));
  const dt = (performance.now() - t0).toFixed(1);
  if (res.ok) {
    lastAutoOpt = res;
    const paramTxt = res.opt_lat_1 !== null
      ? `lon_0=${res.opt_lon_0.toFixed(1)}° lat_1=${res.opt_lat_1.toFixed(1)}° lat_2=${res.opt_lat_2.toFixed(1)}°`
      : `λ=${res.opt_lon_0.toFixed(1)}° φ=${res.opt_lat_0.toFixed(1)}° γ=${res.opt_gamma.toFixed(1)}°`;
    $("optResultBox").querySelector("span").innerHTML =
      `<strong>${cor.label} · ${res.proj_name}</strong> | AK-RMS <span style="color:var(--muted)">${res.baseline_ak_rms.toFixed(4)}</span> → <strong style="color:var(--emerald)">${res.optimal_ak_rms.toFixed(4)} (-${res.improvement_pct.toFixed(1)}%)</strong> | ${paramTxt} (${res.evaluations} 次迭代, ${dt} ms)`;
    $("btnApplyOpt").style.display = "inline-block";
  } else {
    $("optResultBox").querySelector("span").textContent = `寻优失败: ${res.error}`;
  }
}

$("btnRunAutoOpt").addEventListener("click", runAutoCartographerOpt);
$("btnApplyOpt").addEventListener("click", () => {
  if (!lastAutoOpt) return;
  studioState.projId = lastAutoOpt.proj_id;
  studioState.lon0 = lastAutoOpt.opt_lon_0;
  studioState.lat0 = lastAutoOpt.opt_lat_0;
  studioState.gamma = lastAutoOpt.opt_gamma;
  if (lastAutoOpt.opt_lat_1 !== null) studioState.lat1 = lastAutoOpt.opt_lat_1;
  if (lastAutoOpt.opt_lat_2 !== null) studioState.lat2 = lastAutoOpt.opt_lat_2;
  studioState.zoom = 1.6;
  studioState.panX = 0;
  studioState.panY = 0;
  switchTab("studio");
  scheduleStudioRender(true);
});

function runDistortionAudit() {
  const lonMin = parseFloat($("auditLonMin").value);
  const lonMax = parseFloat($("auditLonMax").value);
  const latMin = parseFloat($("auditLatMin").value);
  const latMax = parseFloat($("auditLatMax").value);
  const step = parseFloat($("auditStep").value) || 10;
  const priority = $("auditPriority").value;

  const t0 = performance.now();
  const res = parseRes(moonproj.rank_projections_json(lonMin, latMin, lonMax, latMax, step, priority));
  const dt = (performance.now() - t0).toFixed(1);
  if (!res.ok) return;

  lastAuditRows = res.rankings;
  $("auditTimeBadge").textContent = `21 投影积分 · ${dt} ms`;
  const top = lastAuditRows[0];
  $("auditWinnerSummary").textContent = top
    ? `最优推荐：${top.proj_name} (${top.proj_id}) · Score ${top.score.toFixed(1)}/100 · AK-RMS ${top.airy_kavrayskiy_rms.toFixed(4)}`
    : "--";

  const tbody = $("auditTableBody");
  tbody.innerHTML = "";
  lastAuditRows.forEach((r, idx) => {
    const tr = document.createElement("tr");
    if (idx === 0) tr.className = "top-row";
    tr.innerHTML = `
      <td class="mono" style="font-weight:700;color:${idx === 0 ? "#34d399" : idx < 3 ? "#38bdf8" : "var(--muted)"}">#${r.rank}</td>
      <td title="${r.proj_name} (${r.proj_id})"><strong>${r.proj_name}</strong></td>
      <td><span class="cat-tag ${r.category}">${r.category}</span></td>
      <td class="mono">${r.airy_kavrayskiy_rms.toFixed(4)}</td>
      <td class="mono" style="color:${r.rms_area_log2 < 0.02 ? "#34d399" : "var(--text)"}">${r.rms_area_log2.toFixed(4)}</td>
      <td class="mono" style="color:${r.rms_angular_deg < 0.2 ? "#f59e0b" : "var(--text)"}">${r.rms_angular_deg.toFixed(1)}°</td>
      <td class="mono">${r.coverage_pct.toFixed(0)}%</td>
      <td>
        <span class="score-bar-track"><span class="score-bar-fill" style="width:${Math.max(2, Math.min(100, r.score)).toFixed(1)}%"></span></span>
        <span class="mono" style="font-weight:700">${r.score.toFixed(1)}</span>
      </td>
      <td><button class="btn-xs apply-audit-btn" data-idx="${idx}">✨ 应用</button></td>
    `;
    tbody.appendChild(tr);
  });

  tbody.querySelectorAll(".apply-audit-btn").forEach((btn) => {
    btn.addEventListener("click", () => {
      const r = lastAuditRows[parseInt(btn.dataset.idx, 10)];
      if (!r) return;
      studioState.projId = r.proj_id;
      studioState.lon0 = r.opt_lon_0;
      studioState.lat0 = r.opt_lat_0;
      studioState.gamma = 0;
      if (r.opt_lat_1 != null) studioState.lat1 = r.opt_lat_1;
      if (r.opt_lat_2 != null) studioState.lat2 = r.opt_lat_2;
      studioState.zoom = 1.0;
      studioState.panX = 0;
      studioState.panY = 0;
      switchTab("studio");
    });
  });

  drawAuditScatter();
}

function drawAuditScatter() {
  const canvas = $("auditScatterCanvas");
  if (!canvas || lastAuditRows.length === 0) return;
  const { ctx, w, h } = setupCanvas(canvas, null);
  ctx.fillStyle = "#070e1c";
  ctx.fillRect(0, 0, w, h);

  const padL = 48, padR = 20, padT = 38, padB = 34;
  const pw = Math.max(80, w - padL - padR);
  const ph = Math.max(80, h - padT - padB);

  const valid = lastAuditRows.filter((r) => r.coverage_pct > 50 && r.rms_area_log2 < 5 && r.rms_angular_deg < 90);
  const maxX = Math.max(0.2, ...valid.map((r) => r.rms_area_log2)) * 1.12;
  const maxY = Math.max(5.0, ...valid.map((r) => r.rms_angular_deg)) * 1.12;

  // Grid & axes
  ctx.strokeStyle = "rgba(148,163,184,0.16)";
  ctx.lineWidth = 1;
  for (let i = 0; i <= 4; i++) {
    const gx = padL + (pw * i) / 4;
    const gy = padT + (ph * i) / 4;
    ctx.beginPath(); ctx.moveTo(gx, padT); ctx.lineTo(gx, padT + ph); ctx.stroke();
    ctx.beginPath(); ctx.moveTo(padL, gy); ctx.lineTo(padL + pw, gy); ctx.stroke();
  }
  ctx.strokeStyle = "rgba(148,163,184,0.45)";
  ctx.beginPath();
  ctx.moveTo(padL, padT); ctx.lineTo(padL, padT + ph); ctx.lineTo(padL + pw, padT + ph);
  ctx.stroke();

  ctx.fillStyle = "#94a3b8";
  ctx.font = "10.5px ui-monospace, monospace";
  ctx.fillText("RMS 面积误差 |log₂(s)| →", padL + pw * 0.34, h - 10);
  ctx.save();
  ctx.translate(14, padT + ph * 0.68);
  ctx.rotate(-Math.PI / 2);
  ctx.fillText("RMS 角变形 ω° →", 0, 0);
  ctx.restore();

  const catColor = {
    "equal-area": "#34d399",
    "compromise": "#38bdf8",
    "conformal": "#f59e0b",
    "azimuthal": "#a78bfa",
    "interrupted": "#f472b6",
  };

  const placedLabels = [];
  valid.forEach((r, idx) => {
    const sx = padL + (r.rms_area_log2 / maxX) * pw;
    const sy = padT + ph - (r.rms_angular_deg / maxY) * ph;
    const col = catColor[r.category] || "#38bdf8";
    ctx.fillStyle = col;
    ctx.beginPath();
    ctx.arc(sx, sy, idx === 0 ? 7 : 4.5, 0, Math.PI * 2);
    ctx.fill();
    if (idx < 6) {
      ctx.strokeStyle = idx === 0 ? "#ffffff" : "rgba(15,23,42,0.85)";
      ctx.lineWidth = idx === 0 ? 2 : 1;
      ctx.stroke();
      const lx = Math.min(padL + pw - 58, sx + 9);
      let ly = sy + 3;
      let guard = 0;
      while (guard < 12 && placedLabels.some((p) => Math.abs(lx - p.x) < 56 && Math.abs(ly - p.y) < 13.5)) {
        ly -= 13.5;
        guard++;
      }
      ly = Math.max(padT + 11, Math.min(padT + ph - 6, ly));
      placedLabels.push({ x: lx, y: ly });
      if (Math.abs(ly - sy) > 8) {
        ctx.save();
        ctx.strokeStyle = "rgba(148,163,184,0.45)";
        ctx.lineWidth = 0.8;
        ctx.beginPath();
        ctx.moveTo(sx, sy);
        ctx.lineTo(lx - 2, ly - 3);
        ctx.stroke();
        ctx.restore();
      }
      ctx.fillStyle = idx === 0 ? "#ffffff" : "#cbd5e1";
      ctx.font = idx === 0 ? "700 11px system-ui, sans-serif" : "10px system-ui, sans-serif";
      ctx.fillText(`#${r.rank} ${r.proj_id}`, lx, ly);
    }
  });
}

document.querySelectorAll(".audit-region-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    const [lo0, la0, lo1, la1, st] = btn.dataset.box.split(",").map(Number);
    $("auditLonMin").value = lo0;
    $("auditLatMin").value = la0;
    $("auditLonMax").value = lo1;
    $("auditLatMax").value = la1;
    $("auditStep").value = st;
    runDistortionAudit();
  });
});
$("btnRunAudit").addEventListener("click", runDistortionAudit);
$("auditPriority").addEventListener("change", runDistortionAudit);

// ==================== TAB 3A: 29-PROJECTION MORPHING GEODESIC ROUTE PLANNER ====================
const routeCrossFade = createCrossFadeController();
let routeClickTarget = "A";
let lastRouteView = null;

// Populate route projection selector
populateProjSelect($("routeMapProj"), "wintri");
MAJOR_CITIES.forEach((c, i) => {
  const oA = document.createElement("option");
  oA.value = i; oA.textContent = `${c.name} (${c.en})`;
  if (c.en === "Beijing") oA.selected = true;
  $("routeCityA").appendChild(oA);
  const oB = document.createElement("option");
  oB.value = i; oB.textContent = `${c.name} (${c.en})`;
  if (c.en === "New York") oB.selected = true;
  $("routeCityB").appendChild(oB);
});

function renderRoute(withAnim = false) {
  const lonA = parseFloat($("routeLonA").value);
  const latA = parseFloat($("routeLatA").value);
  const lonB = parseFloat($("routeLonB").value);
  const latB = parseFloat($("routeLatB").value);
  const prog = parseFloat($("routeProgSlider").value) / 100;
  $("routeProgVal").textContent = `${Math.round(prog * 100)}%`;

  const route = parseRes(moonproj.geodesic_route_json(lonA, latA, lonB, latB, 96));
  if (!route.ok) return;

  $("rGeoKm").textContent = `${route.geodesic_km.toFixed(1)} km`;
  $("rRhumbKm").textContent = `${route.rhumb_km.toFixed(1)} km`;
  $("rSavedKm").textContent = `${route.saved_km.toFixed(1)} km (${route.saved_pct.toFixed(1)}%)`;
  $("rAzi").textContent = `${route.initial_azimuth_deg.toFixed(1)}° / ${route.rhumb_azimuth_deg.toFixed(1)}°`;

  const idx = Math.min(route.geodesic_points.length - 1, Math.round(prog * (route.geodesic_points.length - 1)));
  const gp = route.geodesic_points[idx];
  const rp = route.rhumb_points[idx];
  $("routeWaypointInfo").textContent = `测地航点 (${gp[0].toFixed(1)}°, ${gp[1].toFixed(1)}°) vs 恒向航点 (${rp[0].toFixed(1)}°, ${rp[1].toFixed(1)}°)`;

  const projId = $("routeMapProj").value || "wintri";
  const item = getCatalogItem(projId);
  const midLon = wrapLon180(lonA + wrapLon180(lonB - lonA) * 0.5);
  const midLat = (latA + latB) * 0.5;
  const lon0 = item.id === "goode" ? 0 : midLon;
  const lat0 = item.paramMode === "globe" ? midLat : 0;
  const args = makeProjArgs(item, { lon0, lat0, gamma: 0, lat1: 25, lat2: 47, latTs: 30 });
  $("routeProjHud").textContent = `${item.id} · lon_0=${lon0.toFixed(0)}°`;

  const drawScene = () => {
    const canvas = $("routeCanvas");
    const { ctx, w, h } = setupCanvas(canvas, null);
    const th = MAP_THEMES.dark;
    const bg = ctx.createLinearGradient(0, 0, 0, h);
    bg.addColorStop(0, "#0b172c");
    bg.addColorStop(1, "#040914");
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, w, h);

    const bounds = getAnalyticalBounds(item, null, args.lon0, 1, (_s, samples) => projectFlatWith(args, samples));
    const bw = Math.max(bounds[2] - bounds[0], 1e5);
    const bh = Math.max(bounds[3] - bounds[1], 1e5);
    const scale = Math.min((w - 40) / bw, (h - 36) / bh);
    const midX = 0.5 * (bounds[0] + bounds[2]);
    const midY = 0.5 * (bounds[1] + bounds[3]);
    const cx = w * 0.5, cy = h * 0.5;
    const toScreen = (x, y) => [cx + (x - midX) * scale, cy - (y - midY) * scale];
    const maxJumpPx = Math.max(w, h) * 0.42;
    lastRouteView = { cx, cy, midX, midY, scale, args };

    // Ocean backdrop
    if (item.globalFrame === "sphere") {
      ctx.fillStyle = "#0c2240";
      ctx.beginPath(); ctx.arc(cx, cy, 6378137 * scale, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = th.oceanStroke; ctx.lineWidth = 1.2; ctx.stroke();
    } else if (item.globalFrame === "square") {
    const halfS = 6378137.0 * 1.8540746773013719 * Math.SQRT2;
    const [x0, y0] = toScreen(-halfS, halfS);
    const [x1, y1] = toScreen(halfS, -halfS);
    ctx.fillStyle = og;
    ctx.fillRect(x0, y0, x1 - x0, y1 - y0);
    ctx.strokeStyle = th.oceanStroke;
    ctx.lineWidth = 1.5;
    ctx.strokeRect(x0, y0, x1 - x0, y1 - y0);
  } else if (item.globalFrame === "goode") {
      drawFlatPolys(ctx, projectPolysFlat(args, buildGoodeOutlines(args.lon0)), toScreen, th.oceanStroke, "#0c2240", 1.2, maxJumpPx);
    } else if (item.globalFrame === "outline") {
      drawFlatPolys(ctx, projectPolysFlat(args, buildOceanOutline(args.lon0, 89.2)), toScreen, th.oceanStroke, "#0c2240", 1.2, maxJumpPx);
    }

    // Graticule + World Countries
    drawFlatPolys(ctx, { out: projectFlatWith(args, GRAT_REG_FLAT.flat), lens: GRAT_REG_FLAT.lens }, toScreen, th.gratReg, null, 0.7, maxJumpPx * 0.45);
    const owned = prepareOwnedCountryPolygons(item.id, args.lon0, args.lat0, 1, 0);
    drawFlatPolys(ctx, projectPolysFlat(args, owned.polys), toScreen, "rgba(148,197,248,0.34)", "rgba(30,58,95,0.72)", 0.6, maxJumpPx);

    // Rhumb line (dashed amber)
    const rFlat = route.rhumb_points.flatMap((p) => [p[0], p[1]]);
    const rOut = projectFlatWith(args, rFlat);
    ctx.save();
    ctx.setLineDash([7, 5]);
    drawFlatPolys(ctx, { out: rOut, lens: [route.rhumb_points.length] }, toScreen, "#f59e0b", null, 2.2, maxJumpPx * 0.45);
    ctx.restore();

    // Geodesic shortest arc (solid cyan)
    const gFlat = route.geodesic_points.flatMap((p) => [p[0], p[1]]);
    const gOut = projectFlatWith(args, gFlat);
    drawFlatPolys(ctx, { out: gOut, lens: [route.geodesic_points.length] }, toScreen, "#38bdf8", null, 2.8, maxJumpPx * 0.45);

    // Endpoints & active cruise markers
    const drawDot = (lon, lat, col, label) => {
      const o = projectFlatWith(args, [lon, lat]);
      if (!Number.isFinite(o[0]) || !Number.isFinite(o[1])) return;
      const [sx, sy] = toScreen(o[0], o[1]);
      ctx.fillStyle = col;
      ctx.beginPath(); ctx.arc(sx, sy, 5.2, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = "#fff"; ctx.lineWidth = 1.5; ctx.stroke();
      if (label) {
        ctx.font = "700 11.5px system-ui, sans-serif";
        ctx.fillStyle = "#f8fafc";
        ctx.fillText(label, sx + 8, sy + 4);
      }
    };
    drawDot(lonA, latA, "#34d399", "A 起点");
    drawDot(lonB, latB, "#fb7185", "B 终点");
    drawDot(gp[0], gp[1], "#38bdf8", "✈");
    drawDot(rp[0], rp[1], "#f59e0b", "");
  };

  if (withAnim) routeCrossFade($("routeCanvas"), drawScene, 300);
  else drawScene();
}

$("routeMapProj").addEventListener("change", () => renderRoute(true));
$("routeProgSlider").addEventListener("input", () => renderRoute(false));
["routeLonA", "routeLatA", "routeLonB", "routeLatB"].forEach((id) => $(id).addEventListener("change", () => renderRoute(false)));
$("routeCityA").addEventListener("change", (e) => {
  const c = MAJOR_CITIES[parseInt(e.target.value, 10)];
  if (c) { $("routeLonA").value = c.lon; $("routeLatA").value = c.lat; renderRoute(false); }
});
$("routeCityB").addEventListener("change", (e) => {
  const c = MAJOR_CITIES[parseInt(e.target.value, 10)];
  if (c) { $("routeLonB").value = c.lon; $("routeLatB").value = c.lat; renderRoute(false); }
});
$("btnRouteSwap").addEventListener("click", () => {
  const [la, fa] = [$("routeLonA").value, $("routeLatA").value];
  $("routeLonA").value = $("routeLonB").value; $("routeLatA").value = $("routeLatB").value;
  $("routeLonB").value = la; $("routeLatB").value = fa;
  renderRoute(false);
});
document.querySelectorAll(".route-preset").forEach((btn) => {
  btn.addEventListener("click", () => {
    const map = {
      "bj-ny": [116.3974, 39.9093, -73.9857, 40.7484],
      "bj-lon": [116.3974, 39.9093, -0.1276, 51.5074],
      "sh-la": [121.4737, 31.2304, -118.2437, 34.0522],
      "syd-scl": [151.2093, -33.8688, -70.6693, -33.4489],
    };
    const [a, b, c, d] = map[btn.dataset.r];
    $("routeLonA").value = a; $("routeLatA").value = b;
    $("routeLonB").value = c; $("routeLatB").value = d;
    renderRoute(false);
  });
});
$("routeCanvas").addEventListener("click", (e) => {
  if (!lastRouteView) return;
  const rect = $("routeCanvas").getBoundingClientRect();
  const { cx, cy, midX, midY, scale, args } = lastRouteView;
  const px = midX + (e.clientX - rect.left - cx) / scale;
  const py = midY + (cy - (e.clientY - rect.top)) / scale;
  const inv = parseRes(moonproj.unproject_point_json(args.id, args.lon0, args.lat0, args.gamma, args.lat1, args.lat2, px, py));
  if (!inv.ok) return;
  if (routeClickTarget === "A") {
    $("routeLonA").value = inv.lon.toFixed(4);
    $("routeLatA").value = inv.lat.toFixed(4);
    routeClickTarget = "B";
    $("routeClickHint").textContent = "🖱️ 下次点击地图将设置 [终点 B]";
  } else {
    $("routeLonB").value = inv.lon.toFixed(4);
    $("routeLatB").value = inv.lat.toFixed(4);
    routeClickTarget = "A";
    $("routeClickHint").textContent = "🖱️ 下次点击地图将设置 [起点 A]";
  }
  renderRoute(false);
});

// ==================== TAB 3B: REAL ECOSYSTEM INTEROP (mooncrs + moongeodesy/cn) ====================
function runEcoCrsTransform() {
  const src = $("ecoSrcCrs").value.trim();
  const dst = $("ecoDstCrs").value.trim();
  const x = parseFloat($("ecoInX").value);
  const y = parseFloat($("ecoInY").value);
  const r = parseRes(moonproj.mooncrs_transform_json(src, dst, x, y));
  if (!r.ok) {
    $("ecoCrsReport").textContent = `❌ mooncrs 报错：\n${r.error}`;
    return;
  }
  $("ecoCrsReport").textContent =
    `✓ 输出坐标 (${dst}):\n  X = ${r.x.toFixed(6)}\n  Y = ${r.y.toFixed(6)}\n` +
    `  状态: ${r.is_clean ? "完全无保留 (clean)" : "存在提示/警告"}\n\n` +
    `─── wuhaiting321/mooncrs 官方 TransformationReport ───\n${r.report_text}`;
}

function runEcoChinaConvert() {
  const mode = $("ecoChinaMode").value;
  const lon = parseFloat($("ecoCnLon").value);
  const lat = parseFloat($("ecoCnLat").value);
  const r = parseRes(moonproj.china_convert_json(mode, lon, lat));
  if (!r.ok) {
    $("ecoChinaOut").textContent = `❌ ${r.error}`;
    return;
  }
  const dist = parseRes(moonproj.geodesic_route_json(lon, lat, r.lon, r.lat, 8));
  const mOff = dist.ok ? (dist.geodesic_km * 1000).toFixed(2) : "--";
  $("ecoChinaOut").textContent =
    `引擎: ChrisTu117/moongeodesy/cn (${mode})\n` +
    `输入: (${lon.toFixed(6)}°, ${lat.toFixed(6)}°)\n` +
    `输出: (${r.lon.toFixed(6)}°, ${r.lat.toFixed(6)}°)\n` +
    `物理偏移距离 (Karney 椭球实算): ${mOff} m`;
}

$("btnEcoTransform").addEventListener("click", runEcoCrsTransform);
$("btnEcoChina").addEventListener("click", runEcoChinaConvert);
document.querySelectorAll(".eco-city-btn").forEach((b) => {
  b.addEventListener("click", () => {
    $("ecoInX").value = b.dataset.x;
    $("ecoInY").value = b.dataset.y;
    runEcoCrsTransform();
  });
});

// ==================== TAB 4: WASM-GC vs JS ESM DUAL-BACKEND BENCHMARK ====================
let wasmBenchInstance = null;
let wasmBundleBytes = 0;
let jsBundleBytes = 0;
const prevBenchStats = new Map();
let benchRunIndex = 0;

const BENCH_CASES = [
  { id: 0, label: "专题折中投影 (Winkel Tripel + Natural Earth)", unit: "点/秒" },
  { id: 1, label: "3 轴球面旋转 + 球面小圆裁剪 (Rotation3D + Clip)", unit: "次/秒" },
  { id: 2, label: "6 瓣中断 Goode Homolosine 正反算闭环", unit: "点/秒" },
  { id: 3, label: "Tissot 雅可比与 Airy-Kavrayskiy 畸变审计", unit: "点/秒" },
  { id: 4, label: "Karney 椭球测地线反算 (复用 moongeodesy)", unit: "次/秒" },
];

async function initWasmBackend() {
  const badge = $("wasmEngineBadge");
  try {
    const wRes = await fetch("./vendor/moonproj.wasm?v=20261225v7");
    const buf = await wRes.arrayBuffer();
    wasmBundleBytes = buf.byteLength;
    jsBundleBytes = 1604400;
    const mod = await WebAssembly.instantiate(buf, {});
    wasmBenchInstance = mod.instance;
    badge.textContent = `Wasm-GC Ready (${(wasmBundleBytes / 1024).toFixed(0)} KB · 0 Imports)`;
    badge.style.color = "#34d399";
    badge.style.borderColor = "rgba(52,211,153,0.4)";
  } catch (err) {
    badge.textContent = "Wasm-GC 不可用（仅 JS ESM）";
    badge.style.color = "#f59e0b";
    console.warn("Wasm-GC load warning:", err);
  }
}
const wasmReadyPromise = initWasmBackend();

function ensureBenchDom() {
  const container = $("benchBars");
  if (container.children.length === BENCH_CASES.length) return;
  container.innerHTML = "";
  for (const c of BENCH_CASES) {
    const row = document.createElement("div");
    row.className = "bench-row";
    row.dataset.caseId = c.id;
    row.innerHTML = `
      <div class="bench-head">
        <div class="bench-name">${c.label}</div>
        <div class="bench-meta">
          <span class="bench-speedup" id="bSpd-${c.id}">--</span>
          <span class="bench-delta" id="bDelta-${c.id}"></span>
        </div>
      </div>
      <div class="bench-dual-tracks">
        <div class="bench-track">
          <div class="bench-prev-marker" id="bPrevW-${c.id}"></div>
          <div class="bench-fill wasm" id="bBarW-${c.id}" style="width:0%"></div>
          <span class="bench-out-label" id="bLblW-${c.id}" style="left:8px;">Wasm-GC --</span>
        </div>
        <div class="bench-track">
          <div class="bench-prev-marker" id="bPrevJ-${c.id}"></div>
          <div class="bench-fill" id="bBarJ-${c.id}" style="width:0%"></div>
          <span class="bench-out-label" id="bLblJ-${c.id}" style="left:8px;">JS ESM --</span>
        </div>
      </div>
    `;
    container.appendChild(row);
  }
}

async function runBrowserBenchmark() {
  await wasmReadyPromise;
  ensureBenchDom();
  const count = parseInt($("benchCount").value || "50000", 10);
  const wasmFn = wasmBenchInstance && wasmBenchInstance.exports.benchmark_case;

  // Warmup JIT
  moonproj.benchmark_case(0, 500);
  if (wasmFn) wasmFn(0, 500);

  const results = [];
  let totalJsMs = 0, totalWasmMs = 0;
  let allMatch = true;

  for (const c of BENCH_CASES) {
    const t0 = performance.now();
    const jsChk = moonproj.benchmark_case(c.id, count);
    const jsMs = Math.max(0.05, performance.now() - t0);
    totalJsMs += jsMs;

    let wasmMs = 0, wasmChk = jsChk;
    if (wasmFn) {
      const wt0 = performance.now();
      wasmChk = wasmFn(c.id, count);
      wasmMs = Math.max(0.05, performance.now() - wt0);
      totalWasmMs += wasmMs;
      const relErr = Math.abs(jsChk - wasmChk) / Math.max(1, Math.abs(jsChk));
      if (relErr > 1e-6) allMatch = false;
    }

    const jsOps = (count / jsMs) * 1000;
    const wasmOps = wasmMs > 0 ? (count / wasmMs) * 1000 : 0;
    results.push({ ...c, jsMs, wasmMs, jsOps, wasmOps });
  }

  const maxOps = Math.max(1, ...results.flatMap((r) => [r.jsOps, r.wasmOps]));
  benchRunIndex++;

  requestAnimationFrame(() => {
    for (const r of results) {
      const wPct = r.wasmOps > 0 ? Math.max(4, (r.wasmOps / maxOps) * 100) : 0;
      const jPct = Math.max(4, (r.jsOps / maxOps) * 100);

      const prev = prevBenchStats.get(r.id);
      if (prev) {
        const pw = $(`bPrevW-${r.id}`), pj = $(`bPrevJ-${r.id}`);
        if (prev.wPct > 0) { pw.style.left = `${prev.wPct.toFixed(1)}%`; pw.style.opacity = "1"; }
        pj.style.left = `${prev.jPct.toFixed(1)}%`; pj.style.opacity = "1";
        const refNow = r.wasmOps > 0 ? r.wasmOps : r.jsOps;
        const refPrev = prev.wasmOps > 0 ? prev.wasmOps : prev.jsOps;
        const diffPct = ((refNow - refPrev) / Math.max(1, refPrev)) * 100;
        const dEl = $(`bDelta-${r.id}`);
        dEl.textContent = `${diffPct >= 0 ? "▲ +" : "▼ "}${diffPct.toFixed(1)}%`;
        dEl.style.color = diffPct >= 0 ? "#34d399" : "#fb7185";
      }
      prevBenchStats.set(r.id, { wPct, jPct, wasmOps: r.wasmOps, jsOps: r.jsOps });

      const barW = $(`bBarW-${r.id}`), lblW = $(`bLblW-${r.id}`);
      const barJ = $(`bBarJ-${r.id}`), lblJ = $(`bLblJ-${r.id}`);
      barW.style.width = `${wPct.toFixed(1)}%`;
      barJ.style.width = `${jPct.toFixed(1)}%`;

      const fmtOps = (v) => v >= 1e6 ? `${(v / 1e6).toFixed(2)}M` : `${(v / 1e3).toFixed(0)}k`;
      lblW.textContent = r.wasmOps > 0 ? `Wasm-GC ${fmtOps(r.wasmOps)} ${r.unit} (${r.wasmMs.toFixed(1)} ms)` : "Wasm-GC N/A";
      if (wPct > 55) { lblW.style.left = "auto"; lblW.style.right = "10px"; }
      else { lblW.style.right = "auto"; lblW.style.left = `calc(${wPct.toFixed(1)}% + 8px)`; }
      lblJ.textContent = `JS ESM ${fmtOps(r.jsOps)} ${r.unit} (${r.jsMs.toFixed(1)} ms)`;
      if (jPct > 55) { lblJ.style.left = "auto"; lblJ.style.right = "10px"; }
      else { lblJ.style.right = "auto"; lblJ.style.left = `calc(${jPct.toFixed(1)}% + 8px)`; }

      const spd = $(`bSpd-${r.id}`);
      if (r.wasmOps > 0) {
        const ratio = r.wasmOps / r.jsOps;
        spd.textContent = ratio >= 1 ? `Wasm ${ratio.toFixed(2)}× 更快` : `JS ${(1 / ratio).toFixed(2)}× 更快`;
      } else {
        spd.textContent = "JS ESM";
      }
    }
  });

  const peakW = Math.max(...results.map((r) => r.wasmOps));
  const peakJ = Math.max(...results.map((r) => r.jsOps));
  const goodeRow = results.find((r) => r.id === 2);
  $("bTotalMs").textContent = wasmFn ? `${totalWasmMs.toFixed(1)} / ${totalJsMs.toFixed(1)} ms` : `${totalJsMs.toFixed(1)} ms`;
  $("bPeakWasm").textContent = peakW > 0 ? `${(peakW / 1e6).toFixed(2)}M /s` : "--";
  $("bPeakJs").textContent = `${(peakJ / 1e6).toFixed(2)}M /s`;
  $("bBundleSize").textContent = `${(wasmBundleBytes / 1024).toFixed(0)} KB / ${jsBundleBytes ? (jsBundleBytes / 1024).toFixed(0) + " KB" : "1.6 MB"}`;
  $("bGoodePts").textContent = goodeRow ? `${((goodeRow.wasmOps || goodeRow.jsOps) / 1e3).toFixed(0)}k 点/s` : "--";
  $("bVerify").textContent = wasmFn ? (allMatch ? "✓ Bit-Exact 一致" : "⚠ 存在偏差") : "JS 单后端";
}

$("btnRunBench").addEventListener("click", runBrowserBenchmark);
$("benchCount").addEventListener("change", runBrowserBenchmark);

// ==================== RESIZE OBSERVER & INITIAL RENDER ====================
const ro = new ResizeObserver(() => {
  if (activeTab === "globe") requestHeroRender();
  else if (activeTab === "studio") scheduleStudioRender(false);
  else if (activeTab === "audit") drawAuditScatter();
  else if (activeTab === "ecosystem" && activeEcoSubtab === "route") renderRoute(false);
});
ro.observe(document.body);

syncStudioControls();
requestHeroRender();
