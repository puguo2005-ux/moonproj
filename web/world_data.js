import { NE_COUNTRIES, NE_CHINA } from "./data/world_110m.js";

export { NE_COUNTRIES, NE_CHINA };

export const MAJOR_CITIES = [
  { name: "北京", en: "Beijing", lon: 116.3974, lat: 39.9093 },
  { name: "上海", en: "Shanghai", lon: 121.4737, lat: 31.2304 },
  { name: "广州", en: "Guangzhou", lon: 113.2644, lat: 23.1291 },
  { name: "成都", en: "Chengdu", lon: 104.0668, lat: 30.5728 },
  { name: "乌鲁木齐", en: "Urumqi", lon: 87.6168, lat: 43.8256 },
  { name: "拉萨", en: "Lhasa", lon: 91.1721, lat: 29.6525 },
  { name: "哈尔滨", en: "Harbin", lon: 126.535, lat: 45.8038 },
  { name: "香港", en: "Hong Kong", lon: 114.1694, lat: 22.3193 },
  { name: "台北", en: "Taipei", lon: 121.5654, lat: 25.033 },
  { name: "东京", en: "Tokyo", lon: 139.6917, lat: 35.6895 },
  { name: "新加坡", en: "Singapore", lon: 103.8198, lat: 1.3521 },
  { name: "悉尼", en: "Sydney", lon: 151.2093, lat: -33.8688 },
  { name: "伦敦", en: "London", lon: -0.1276, lat: 51.5074 },
  { name: "巴黎", en: "Paris", lon: 2.3522, lat: 48.8566 },
  { name: "莫斯科", en: "Moscow", lon: 37.6173, lat: 55.7558 },
  { name: "开罗", en: "Cairo", lon: 31.2357, lat: 30.0444 },
  { name: "开普敦", en: "Cape Town", lon: 18.4241, lat: -33.9249 },
  { name: "纽约", en: "New York", lon: -73.9857, lat: 40.7484 },
  { name: "旧金山", en: "San Francisco", lon: -122.4194, lat: 37.7749 },
  { name: "圣保罗", en: "Sao Paulo", lon: -46.6333, lat: -23.5505 },
  { name: "布宜诺斯艾利斯", en: "Buenos Aires", lon: -58.3816, lat: -34.6037 },
  { name: "努克", en: "Nuuk", lon: -51.7216, lat: 64.1814 },
];

export const PROJECTION_CATALOG = [
  // Azimuthal & Globe
  { id: "ortho", group: "方位与 3D 地球仪", name: "Orthographic (3D 可拖拽地球仪)", hasLat0: true, globalFrame: "sphere", build: (lo, la) => `+proj=ortho +lon_0=${lo} +lat_0=${la} +datum=WGS84 +units=m`, note: "太空正射视角，支持按住鼠标直接拖拽旋转、滚轮缩放" },
  { id: "laea", group: "方位与 3D 地球仪", name: "LAEA (Lambert 等面积方位 · EPSG:3035)", hasLat0: true, globalFrame: "none", build: (lo, la) => `+proj=laea +lon_0=${lo} +lat_0=${la} +ellps=GRS80 +units=m`, note: "严格等面积（面积缩放比 s = 1.000），欧洲统计与极地标准投影" },
  { id: "stere", group: "方位与 3D 地球仪", name: "Stereographic (立体投影 · UPS 极地)", hasLat0: true, globalFrame: "none", build: (lo, la) => `+proj=stere +lon_0=${lo} +lat_0=${la} +k=0.994 +datum=WGS84 +units=m`, note: "严格等角投影（角变形 ω = 0°），北极/南极通用坐标 UPS 标准" },
  { id: "aeqd", group: "方位与 3D 地球仪", name: "AEQD (等距方位投影)", hasLat0: true, globalFrame: "none", build: (lo, la) => `+proj=aeqd +lon_0=${lo} +lat_0=${la} +datum=WGS84 +units=m`, note: "从中心点出发到全球任意点的直线距离与方位角完全精确" },
  { id: "gnom", group: "方位与 3D 地球仪", name: "Gnomonic (心射投影 · 大圆即直线)", hasLat0: true, globalFrame: "none", build: (lo, la) => `+proj=gnom +lon_0=${lo} +lat_0=${la} +datum=WGS84 +units=m`, note: "地球上任意大圆最短航线在此投影上都是一条绝对直线" },

  // Pseudocylindrical Global
  { id: "eqearth", group: "伪圆柱全球专题", name: "Equal Earth (现代等面积 · EPSG:8857)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=eqearth +lon_0=${lo} +datum=WGS84 +units=m`, note: "2018 现代椭球等面积世界投影，兼具低形状变形与严格等面积" },
  { id: "robin", group: "伪圆柱全球专题", name: "Robinson (国家地理经典世界图)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=robin +lon_0=${lo} +datum=WGS84 +units=m`, note: "视觉最平衡的折衷世界投影，采用 PROJ 5° 分段插值表" },
  { id: "moll", group: "伪圆柱全球专题", name: "Mollweide (摩尔魏特等面积椭圆)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=moll +lon_0=${lo} +datum=WGS84 +units=m`, note: "经典椭圆全球等面积投影，广泛用于天文与气候全球分布图" },
  { id: "eck4", group: "伪圆柱全球专题", name: "Eckert IV (埃克特四号等面积)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=eck4 +lon_0=${lo} +datum=WGS84 +units=m`, note: "两极拉成半长赤道线，有效缓解极区形状挤压" },
  { id: "sinu", group: "伪圆柱全球专题", name: "Sinusoidal (MODIS 正弦等面积)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=sinu +lon_0=${lo} +datum=WGS84 +units=m`, note: "NASA MODIS 卫星遥感产品官方等面积网格投影" },
  { id: "vandg", group: "伪圆柱全球专题", name: "Van der Grinten I (圆形世界图)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=vandg +lon_0=${lo} +datum=WGS84 +units=m`, note: "将整个地球映入一个完整圆盘内的经典折衷投影" },

  // Conic
  { id: "aea", group: "圆锥工程投影", name: "Albers Equal Area (中国/美国等面积圆锥)", hasLat0: false, globalFrame: "none", build: (lo) => `+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=${lo} +ellps=GRS80 +units=m`, note: "中国全国专题制图与美国 CONUS (EPSG:5070) 标准等面积投影" },
  { id: "lcc", group: "圆锥工程投影", name: "Lambert Conformal Conic (等角圆锥)", hasLat0: false, globalFrame: "none", build: (lo) => `+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "严格等角圆锥，航空图与法国 Lambert-93 等国家级网格首选" },
  { id: "eqdc", group: "圆锥工程投影", name: "Equidistant Conic (等距圆锥)", hasLat0: false, globalFrame: "none", build: (lo) => `+proj=eqdc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "沿所有经线及两条标准纬线均保持真实尺度" },
  { id: "poly", group: "圆锥工程投影", name: "American Polyconic (多圆锥投影)", hasLat0: false, globalFrame: "none", build: (lo) => `+proj=poly +lat_0=30 +lon_0=${lo} +datum=WGS84 +units=m`, note: "每条纬线各自切于独立圆锥，传统地形图经典投影" },

  // Cylindrical
  { id: "webmerc", group: "圆柱与工程分带", name: "WebMercator (EPSG:3857 互联网地图)", hasLat0: false, globalFrame: "merc", build: (lo) => `+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=${lo} +nadgrids=@null +units=m`, note: "全球互联网瓦片标准，注意观察北纬 60° Tissot 椭圆面积放大 4 倍！" },
  { id: "merc", group: "圆柱与工程分带", name: "World Mercator (EPSG:3395 椭球墨卡托)", hasLat0: false, globalFrame: "merc", build: (lo) => `+proj=merc +lon_0=${lo} +datum=WGS84 +units=m`, note: "严格椭球等角墨卡托，航海图经典投影" },
  { id: "tmerc", group: "圆柱与工程分带", name: "Transverse Mercator (Karney 六阶 UTM/高斯)", hasLat0: false, globalFrame: "none", build: (lo) => `+proj=tmerc +lat_0=0 +lon_0=${lo} +k=0.9996 +x_0=500000 +y_0=0 +datum=WGS84 +units=m`, note: "Karney 2011 六阶 Krüger 级数，支撑全球 UTM 与中国 CGCS2000 分带" },
  { id: "cea", group: "圆柱与工程分带", name: "Cylindrical Equal Area (Behrmann · EPSG:6933)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=cea +lat_ts=30 +lon_0=${lo} +datum=WGS84 +units=m`, note: "等面积圆柱投影，高纬度东西拉伸、南北压缩但面积严格守恒" },
  { id: "eqc", group: "圆柱与工程分带", name: "Equirectangular (等距圆柱 · EPSG:4087)", hasLat0: false, globalFrame: "outline", build: (lo) => `+proj=eqc +lat_ts=0 +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "经纬度线性映射到平面（Plate Carrée）" },
  { id: "cass", group: "圆柱与工程分带", name: "Cassini-Soldner (卡西尼-索尔德纳)", hasLat0: false, globalFrame: "none", build: (lo) => `+proj=cass +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "横轴等距圆柱，早期英国与多国大比例尺测绘网格" },
];

export const SAMPLE_GEOJSONS = {
  china_box: JSON.stringify({
    type: "FeatureCollection",
    features: [
      {
        type: "Feature",
        properties: { name: "中国主体经纬网格框（测试边加密防失真）" },
        geometry: {
          type: "Polygon",
          coordinates: [[[75, 20], [135, 20], [135, 50], [75, 50], [75, 20]]],
        },
      },
      {
        type: "Feature",
        properties: { name: "北京 → 成都 → 广州 → 上海 折线" },
        geometry: {
          type: "LineString",
          coordinates: [[116.3974, 39.9093], [104.0668, 30.5728], [113.2644, 23.1291], [121.4737, 31.2304]],
        },
      },
      {
        type: "Feature",
        properties: { name: "北京天安门", altitude_m: 50 },
        geometry: { type: "Point", coordinates: [116.3974, 39.9093, 50] },
      },
    ],
  }, null, 2),
  china_border: JSON.stringify({
    type: "FeatureCollection",
    features: NE_CHINA.map((ring, idx) => ({
      type: "Feature",
      properties: { name: idx === 0 ? "China Natural Earth 110m" : `China Island #${idx}` },
      geometry: { type: "Polygon", coordinates: [ring] },
    })),
  }, null, 2),
  global_cities: JSON.stringify({
    type: "FeatureCollection",
    features: MAJOR_CITIES.slice(0, 14).map((c) => ({
      type: "Feature",
      properties: { name: c.name, en: c.en },
      geometry: { type: "Point", coordinates: [c.lon, c.lat] },
    })),
  }, null, 2),
};

export function buildGraticule(stepLon = 30, stepLat = 30, sampleDeg = 3) {
  const regular = [];
  for (let lon = -180; lon <= 180; lon += stepLon) {
    const line = [];
    for (let lat = -84; lat <= 84; lat += sampleDeg) line.push([lon, lat]);
    regular.push(line);
  }
  for (let lat = -60; lat <= 60; lat += stepLat) {
    if (lat === 0) continue;
    const line = [];
    for (let lon = -180; lon <= 180; lon += sampleDeg) line.push([lon, lat]);
    regular.push(line);
  }
  const equator = [];
  for (let lon = -180; lon <= 180; lon += sampleDeg) equator.push([lon, 0]);

  const specials = [];
  for (const lat of [-66.56, -23.44, 23.44, 66.56]) {
    const line = [];
    for (let lon = -180; lon <= 180; lon += sampleDeg) line.push([lon, lat]);
    specials.push(line);
  }
  return { regular, equator: [equator], specials };
}

// Build an unbroken outer Earth outline polygon centered on `lon0` so global projections
// render a sleek, filled ocean silhouette without antimeridian wrapping artifacts.
export function buildOceanOutline(lon0, maxLat = 89.5) {
  const wrap = (d) => {
    let x = ((d + 180) % 360 + 360) % 360 - 180;
    return x === -180 ? 180 : x;
  };
  const eps = 0.08;
  const west = wrap(lon0 - 180 + eps);
  const east = wrap(lon0 + 180 - eps);
  const ring = [];
  for (let lat = -maxLat; lat <= maxLat; lat += 3) ring.push([west, lat]);
  ring.push([west, maxLat]);
  for (let off = -180 + eps; off <= 180 - eps; off += 6) ring.push([wrap(lon0 + off), maxLat]);
  ring.push([east, maxLat]);
  for (let lat = maxLat; lat >= -maxLat; lat -= 3) ring.push([east, lat]);
  ring.push([east, -maxLat]);
  for (let off = 180 - eps; off >= -180 + eps; off -= 6) ring.push([wrap(lon0 + off), -maxLat]);
  ring.push([west, -maxLat]);
  return [ring];
}

// ==================== CARTOGRAPHIC POLYGON CLIPPING ENGINE ====================
// Clips Natural Earth polygons in geographic / unit-sphere space BEFORE passing
// them to MoonBit's projection engine so every country stays 100% solidly filled
// with zero antimeridian tears and curved 3D globe horizon edges.

const DEG2RAD = Math.PI / 180;
const RAD2DEG = 180 / Math.PI;

function wrap180(d) {
  let x = ((d + 180) % 360 + 360) % 360 - 180;
  return x === -180 ? 180 : x;
}

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

// Precompute clean geometry + 3D unit sphere vectors once at startup
function buildRingMeta(rings) {
  return rings.map((raw) => {
    let totalD = 0;
    for (let i = 1; i < raw.length; i++) {
      totalD += wrap180(raw[i][0] - raw[i - 1][0]);
    }
    const isAntarctica = Math.abs(totalD) > 180;
    // Strip Natural Earth's artificial [180,-90] -> [-180,-90] polar slit on Antarctica
    let clean = raw;
    if (isAntarctica) {
      clean = raw.filter((pt) => pt[1] > -89.4);
      if (clean.length > 1) {
        const first = clean[0];
        const last = clean[clean.length - 1];
        if (Math.hypot(first[0] - last[0], first[1] - last[1]) > 1e-4) {
          clean = [...clean, first];
        }
      }
    }
    const vecs = clean.map(([lon, lat]) => {
      const la = lon * DEG2RAD;
      const ph = lat * DEG2RAD;
      const cp = Math.cos(ph);
      return [cp * Math.cos(la), cp * Math.sin(la), Math.sin(ph)];
    });
    return { clean, vecs, isAntarctica };
  });
}

const COUNTRIES_META = buildRingMeta(NE_COUNTRIES);
const CHINA_META = buildRingMeta(NE_CHINA);

// Sutherland-Hodgman 1D half-plane clip on unwrapped x = dLon
function clipPolyX(pts, bound, keepLess) {
  const out = [];
  const n = pts.length;
  if (n === 0) return out;
  const inside = (p) => (keepLess ? p[0] <= bound : p[0] >= bound);
  let prev = pts[n - 1];
  let prevIn = inside(prev);
  for (let i = 0; i < n; i++) {
    const cur = pts[i];
    const curIn = inside(cur);
    if (curIn !== prevIn) {
      const dx = cur[0] - prev[0];
      const t = Math.abs(dx) > 1e-12 ? (bound - prev[0]) / dx : 0.5;
      out.push([bound, prev[1] + t * (cur[1] - prev[1])]);
    }
    if (curIn) out.push(cur);
    prev = cur;
    prevIn = curIn;
  }
  return out;
}

function finalizeDLonPoly(pts, lon0, minLat, maxLat, shiftX = 0) {
  if (pts.length < 3) return null;
  const ring = pts.map(([dx, lat]) => [wrap180(lon0 + dx + shiftX), clamp(lat, minLat, maxLat)]);
  ring.push([ring[0][0], ring[0][1]]);
  return ring;
}

function prepareAntarctica2D(cleanRing, lon0, minLat, maxLat, limitDLon) {
  if (minLat > -62) return [];
  const loop = cleanRing.slice(0, cleanRing.length - 1);
  const n = loop.length;
  if (n < 3) return [];

  // Find a coastline crossing of the antimeridian seam dLon = ±180°
  const dLons = loop.map(([lon]) => wrap180(lon - lon0));
  let cutIdx = -1;
  let ascending = true;
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    const diff = dLons[j] - dLons[i];
    if (Math.abs(diff) > 180) {
      cutIdx = i;
      ascending = diff < 0;
      break;
    }
  }
  if (cutIdx < 0) return [];

  // Walk the full 360° coastline continuously (unwrapped!) so peninsulas wiggling across ±180° never jump
  const unwrapped = [];
  const idxAt = (k) => (ascending ? (cutIdx + 1 + k) % n : (cutIdx - k + n) % n);
  const firstIdx = idxAt(0);
  let curD = dLons[firstIdx];
  if (curD > 0) curD -= 360; // anchor start near -180°
  let minD = curD, maxD = curD;
  unwrapped.push([curD, loop[firstIdx][1]]);
  for (let k = 1; k < n; k++) {
    const prevIdx = idxAt(k - 1);
    const curIdx = idxAt(k);
    curD += wrap180(loop[curIdx][0] - loop[prevIdx][0]);
    if (curD < minD) minD = curD;
    if (curD > maxD) maxD = curD;
    unwrapped.push([curD, loop[curIdx][1]]);
  }
  // Complete the final edge back to start + 360°
  const endD = unwrapped[0][0] + 360;
  const endLat = unwrapped[0][1];
  if (endD > maxD) maxD = endD;
  unwrapped.push([endD, endLat]);

  // Close along the south polar parallel from endD back to startD
  const southCap = minLat;
  for (let dx = endD; dx >= unwrapped[0][0]; dx -= 8) {
    unwrapped.push([dx, southCap]);
  }
  unwrapped.push([unwrapped[0][0], southCap]);

  // Clip unwrapped strip (and any overhanging peninsula lobes at ±360°) into [-bound, +bound]
  const bound = Math.min(limitDLon, 179.92);
  const out = [];
  for (const shift of [-360, 0, 360]) {
    if (maxD + shift <= -bound || minD + shift >= bound) continue;
    const shifted = shift === 0 ? unwrapped : unwrapped.map(([dx, la]) => [dx + shift, la]);
    let piece = clipPolyX(shifted, -bound, false);
    piece = clipPolyX(piece, bound, true);
    const closed = finalizeDLonPoly(piece, lon0, minLat, maxLat, 0);
    if (closed) out.push(closed);
  }
  return out;
}

function clipRing2D(meta, lon0, minLat, maxLat, limitDLon) {
  if (meta.isAntarctica) {
    return prepareAntarctica2D(meta.clean, lon0, minLat, maxLat, limitDLon);
  }
  const ring = meta.clean;
  const n = ring.length;
  if (n < 4) return [];

  // Fast check: no seam crossing and strictly within [-limitDLon, +limitDLon] and [minLat, maxLat]
  let needsClip = false;
  let allBelowMin = true;
  let prevD = wrap180(ring[0][0] - lon0);
  if (ring[0][1] >= minLat) allBelowMin = false;
  if (Math.abs(prevD) > limitDLon || ring[0][1] > maxLat || ring[0][1] < minLat) needsClip = true;
  for (let i = 1; i < n; i++) {
    const d = wrap180(ring[i][0] - lon0);
    if (ring[i][1] >= minLat) allBelowMin = false;
    if (!needsClip && (Math.abs(d - prevD) > 180 || Math.abs(d) > limitDLon || ring[i][1] > maxLat || ring[i][1] < minLat)) {
      needsClip = true;
    }
    prevD = d;
  }
  if (allBelowMin) return [];
  if (!needsClip) return [ring];

  // Unwrap polygon continuously in dLon space
  const open = ring.slice(0, n - 1);
  const unwrapped = [];
  let curD = wrap180(open[0][0] - lon0);
  let minD = curD, maxD = curD;
  unwrapped.push([curD, open[0][1]]);
  for (let i = 1; i < open.length; i++) {
    curD += wrap180(open[i][0] - open[i - 1][0]);
    if (curD < minD) minD = curD;
    if (curD > maxD) maxD = curD;
    unwrapped.push([curD, open[i][1]]);
  }

  const out = [];
  const bound = Math.min(limitDLon, 179.92);
  // Check shifts k = -1, 0, +1 (covers any wrap across -180 or +180)
  for (const shift of [-360, 0, 360]) {
    if (maxD + shift < -bound || minD + shift > bound) continue;
    let shifted = shift === 0 ? unwrapped : unwrapped.map(([dx, la]) => [dx + shift, la]);
    let piece = clipPolyX(shifted, -bound, false);
    piece = clipPolyX(piece, bound, true);
    const closed = finalizeDLonPoly(piece, lon0, minLat, maxLat, 0);
    if (closed) out.push(closed);
  }
  return out;
}

function clipRingSphere(meta, cx, cy, cz, ex, ey, ez, nx, ny, nz, minCosC) {
  const vecs = meta.vecs;
  const n = vecs.length;
  if (n < 4) return [];

  let allIn = true;
  let allOut = true;
  const dots = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    const v = vecs[i];
    const d = v[0] * cx + v[1] * cy + v[2] * cz;
    dots[i] = d;
    if (d < minCosC) allIn = false;
    else allOut = false;
  }
  if (allOut) return [];
  if (allIn) return [meta.clean];

  // Sutherland-Hodgman 3D plane clip against U · C >= minCosC
  const rLimb = Math.sqrt(Math.max(0, 1 - minCosC * minCosC));
  const projectToLimb = (vx, vy, vz) => {
    const px = vx - (vx * cx + vy * cy + vz * cz) * cx;
    const py = vy - (vx * cx + vy * cy + vz * cz) * cy;
    const pz = vz - (vx * cx + vy * cy + vz * cz) * cz;
    const len = Math.hypot(px, py, pz) || 1;
    return [
      minCosC * cx + (rLimb / len) * px,
      minCosC * cy + (rLimb / len) * py,
      minCosC * cz + (rLimb / len) * pz,
    ];
  };

  const clipped = []; // items: { v: [x,y,z], onLimb: bool }
  const openCount = n - 1;
  let prevV = vecs[openCount - 1];
  let prevD = dots[openCount - 1];
  let prevIn = prevD >= minCosC;
  for (let i = 0; i < openCount; i++) {
    const curV = vecs[i];
    const curD = dots[i];
    const curIn = curD >= minCosC;
    if (curIn !== prevIn) {
      const denom = curD - prevD;
      const t = Math.abs(denom) > 1e-12 ? (minCosC - prevD) / denom : 0.5;
      const ix = prevV[0] + t * (curV[0] - prevV[0]);
      const iy = prevV[1] + t * (curV[1] - prevV[1]);
      const iz = prevV[2] + t * (curV[2] - prevV[2]);
      clipped.push({ v: projectToLimb(ix, iy, iz), onLimb: true });
    }
    if (curIn) {
      clipped.push({ v: curV, onLimb: false });
    }
    prevV = curV;
    prevD = curD;
    prevIn = curIn;
  }

  if (clipped.length < 3) return [];

  // Insert curved limb-arc vertices between consecutive limb points so countries hug the 3D Earth horizon
  const ring = [];
  const toLonLat = (v) => [
    Math.atan2(v[1], v[0]) * RAD2DEG,
    Math.asin(clamp(v[2], -1, 1)) * RAD2DEG,
  ];
  const m = clipped.length;
  for (let i = 0; i < m; i++) {
    const a = clipped[i];
    const b = clipped[(i + 1) % m];
    ring.push(toLonLat(a.v));
    if (a.onLimb && b.onLimb) {
      const th1 = Math.atan2(a.v[0] * nx + a.v[1] * ny + a.v[2] * nz, a.v[0] * ex + a.v[1] * ey + a.v[2] * ez);
      const th2 = Math.atan2(b.v[0] * nx + b.v[1] * ny + b.v[2] * nz, b.v[0] * ex + b.v[1] * ey + b.v[2] * ez);
      let dTh = th2 - th1;
      while (dTh > Math.PI) dTh -= Math.PI * 2;
      while (dTh < -Math.PI) dTh += Math.PI * 2;
      const steps = Math.floor(Math.abs(dTh) / 0.06);
      for (let s = 1; s <= steps; s++) {
        const th = th1 + (dTh * s) / (steps + 1);
        const ct = Math.cos(th), st = Math.sin(th);
        ring.push(toLonLat([
          minCosC * cx + rLimb * (ct * ex + st * nx),
          minCosC * cy + rLimb * (ct * ey + st * ny),
          minCosC * cz + rLimb * (ct * ez + st * nz),
        ]));
      }
    }
  }
  ring.push([ring[0][0], ring[0][1]]);
  return [ring];
}

export function preparePolygonsForProjection(kind, projId, lon0, lat0) {
  const metas = kind === "china" ? CHINA_META : COUNTRIES_META;
  const out = [];

  // Azimuthal / spherical-horizon clipped projections
  if (projId === "ortho" || projId === "gnom" || projId === "stere" || projId === "laea" || projId === "aeqd") {
    const minCosC =
      projId === "ortho" ? 0.002 :
      projId === "gnom" ? 0.42 :
      projId === "stere" ? -0.78 :
      -0.985;
    const lo = lon0 * DEG2RAD;
    const la = lat0 * DEG2RAD;
    const cx = Math.cos(la) * Math.cos(lo);
    const cy = Math.cos(la) * Math.sin(lo);
    const cz = Math.sin(la);
    const ex = -Math.sin(lo);
    const ey = Math.cos(lo);
    const ez = 0;
    const nx = -Math.sin(la) * Math.cos(lo);
    const ny = -Math.sin(la) * Math.sin(lo);
    const nz = Math.cos(la);
    for (const meta of metas) {
      const pieces = clipRingSphere(meta, cx, cy, cz, ex, ey, ez, nx, ny, nz, minCosC);
      for (const p of pieces) out.push(p);
    }
    return out;
  }

  // 2D cylindrical / pseudocylindrical / conic projections with antimeridian seam at lon0 ± 180°
  const maxLat = (projId === "webmerc" || projId === "merc") ? 84.4 : 89.4;
  const minLat = projId === "lcc" ? -55 : -maxLat;
  const limitDLon = (projId === "tmerc" || projId === "cass") ? 72 : 179.92;
  for (const meta of metas) {
    const pieces = clipRing2D(meta, lon0, minLat, maxLat, limitDLon);
    for (const p of pieces) out.push(p);
  }
  return out;
}
