import { NE_FEATURES, NE_COUNTRIES, NE_CHINA } from "./data/world_50m.js";

export { NE_FEATURES, NE_COUNTRIES, NE_CHINA };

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

function normBuildOpts(a, b) {
  if (typeof a === "object" && a !== null) {
    return {
      lon0: a.lon0 ?? 105,
      lat0: a.lat0 ?? 0,
      gamma: a.gamma ?? 0,
      lat1: a.lat1 ?? 25,
      lat2: a.lat2 ?? 47,
      latTs: a.latTs ?? 30,
    };
  }
  return { lon0: a ?? 105, lat0: b ?? 0, gamma: 0, lat1: 25, lat2: 47, latTs: 30 };
}

export const PROJECTION_CATALOG = [
  // Azimuthal & Globe
  {
    id: "ortho",
    group: "方位与 3D 地球仪",
    name: "Orthographic (3D 可拖拽地球仪)",
    hasLat0: true,
    paramMode: "globe",
    globalFrame: "sphere",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=ortho +lon_0=${o.lon0} +lat_0=${o.lat0} +datum=WGS84 +units=m`;
    },
    note: "太空正射视角，支持按住鼠标直接旋转地球、滚轮对准光标无级缩放、悬停识别 225 国。",
  },
  {
    id: "laea",
    group: "方位与 3D 地球仪",
    name: "LAEA (Lambert 等面积方位 · EPSG:3035)",
    hasLat0: true,
    paramMode: "globe",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=laea +lon_0=${o.lon0} +lat_0=${o.lat0} +ellps=GRS80 +units=m`;
    },
    note: "严格等面积（面积缩放比 s = 1.0000），欧洲统计网格与南北极遥感标准投影。",
  },
  {
    id: "stere",
    group: "方位与 3D 地球仪",
    name: "Stereographic (立体投影 · UPS 极地)",
    hasLat0: true,
    paramMode: "globe",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=stere +lon_0=${o.lon0} +lat_0=${o.lat0} +k=0.994 +datum=WGS84 +units=m`;
    },
    note: "严格等角投影（角变形 ω = 0°），任意球面圆在此投影上仍为圆，极地 UPS 标准。",
  },
  {
    id: "aeqd",
    group: "方位与 3D 地球仪",
    name: "AEQD (等距方位投影 · 雷达/航程图)",
    hasLat0: true,
    paramMode: "globe",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=aeqd +lon_0=${o.lon0} +lat_0=${o.lat0} +datum=WGS84 +units=m`;
    },
    note: "从投影中心出发到全球任意点的直线距离与方位角均完全精确（打开测地等距圈可见完美正圆！）。",
  },
  {
    id: "gnom",
    group: "方位与 3D 地球仪",
    name: "Gnomonic (心射投影 · 大圆航线即直线)",
    hasLat0: true,
    paramMode: "globe",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=gnom +lon_0=${o.lon0} +lat_0=${o.lat0} +datum=WGS84 +units=m`;
    },
    note: "球面任意大圆最短航线在此投影上都是一条绝对直线，远洋大圆导航经典图种。",
  },

  // Global Thematic, Compromise & Interrupted (MoonBit Cartographic Core)
  {
    id: "spilhaus",
    group: "全球专题与折中 / 中断投影",
    name: "Spilhaus World Ocean (全球五大洋连贯等角投影 · 1942)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "square",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `@moonproj.params("spilhaus", lon_0=${o.lon0}, lat_0=${o.lat0}, gamma=${o.gamma})`;
    },
    note: "经典海洋学连贯投影（Adams Square II 复数 Carlson 椭圆积分 + Spilhaus 1942 南大洋斜轴极点），严格等角（ω = 0°），将太平洋、大西洋、印度洋、南大洋与北冰洋连成完整一片海域。",
  },
  {
    id: "natearth2",
    group: "全球专题与折中 / 中断投影",
    name: "Natural Earth II (圆角极地折中世界投影 · 2015)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `@moonproj.params("natearth2", lon_0=${o.lon0}, lat_0=${o.lat0}, gamma=${o.gamma})`;
    },
    note: "Šavrič & Patterson (2015) 升级版 Natural Earth 投影，极点轮廓更圆润优雅，兼具低面积/角度畸变与三轴斜轴旋转。",
  },
  {
    id: "wintri",
    group: "全球专题与折中 / 中断投影",
    name: "Winkel Tripel (国家地理官方世界投影 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=wintri lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "美国国家地理学会 1998 至今官方世界投影！面积、方向、距离三重误差之和最小，支持 3 轴球面斜轴旋转。",
  },
  {
    id: "natearth",
    group: "全球专题与折中 / 中断投影",
    name: "Natural Earth (现代多项式折中世界图 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=natearth lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "Tom Patterson 设计的现代伪圆柱折中投影，平滑圆角与极低综合畸变，专为全球专题数据可视化打造。",
  },
  {
    id: "goode",
    group: "全球专题与折中 / 中断投影",
    name: "Goode Homolosine (六瓣中断等面积世界图)",
    hasLat0: false,
    hasGamma: false,
    paramMode: "lon_only",
    globalFrame: "goode",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=goode lon_0=${o.lon0}`;
    },
    note: "经典「剥橘子皮」6 瓣中断等面积世界投影（40°44' 处正弦与摩尔魏特无缝拼接），将形变切口藏于大洋！",
  },
  {
    id: "eqearth",
    group: "全球专题与折中 / 中断投影",
    name: "Equal Earth (现代等面积 · EPSG:8857 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=eqearth lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "2018 现代椭球等面积世界投影，兼具优雅大陆轮廓、严格面积守恒（s = 1.0000）与 3 轴斜轴旋转。",
  },
  {
    id: "kav7",
    group: "全球专题与折中 / 中断投影",
    name: "Kavrayskiy VII (最小综合变形伪圆柱 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=kav7 lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "以极简解析公式取得全球 Airy-Kavrayskiy 综合畸变排行榜前列的折中投影。",
  },
  {
    id: "hammer",
    group: "全球专题与折中 / 中断投影",
    name: "Hammer (等面积修正方位世界图 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=hammer lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "将 Lambert 方位等面积沿赤道拉展而成的 2:1 椭圆全球等面积投影（s = 1.0000），高纬斜切远小于摩尔魏特。",
  },
  {
    id: "aitoff",
    group: "全球专题与折中 / 中断投影",
    name: "Aitoff (修正方位折中世界图 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=aitoff lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "David Aitoff 修正方位等距世界投影，是 Winkel Tripel 的两大母投影之一。",
  },
  {
    id: "robin",
    group: "全球专题与折中 / 中断投影",
    name: "Robinson (经典折中世界图 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=robin lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "视觉均衡的经典折衷世界投影，采用 OSGeo 官方 5° 分段插值表并扩展支持 3 轴球面旋转。",
  },
  {
    id: "moll",
    group: "全球专题与折中 / 中断投影",
    name: "Mollweide (摩尔魏特等面积椭圆 · 3轴旋转)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=moll lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "经典 2:1 椭圆全球等面积投影，广泛用于天体物理宇宙微波背景与全球生态分布图。",
  },
  {
    id: "eck4",
    group: "全球专题与折中 / 中断投影",
    name: "Eckert IV (埃克特四号等面积)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=eck4 lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "两极拉成赤道半长的平行直线，极大缓解高纬度大陆的剪切挤压且严格等面积。",
  },
  {
    id: "sinu",
    group: "全球专题与折中 / 中断投影",
    name: "Sinusoidal (MODIS 正弦等面积)",
    hasLat0: true,
    hasGamma: true,
    paramMode: "thematic",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=sinu lon_0=${o.lon0} lat_0=${o.lat0} gamma=${o.gamma || 0}`;
    },
    note: "NASA MODIS 卫星陆地遥感产品官方正弦等面积分幅网格投影。",
  },
  {
    id: "vandg",
    group: "全球专题与折中 / 中断投影",
    name: "Van der Grinten I (圆形世界图)",
    hasLat0: false,
    hasGamma: false,
    paramMode: "lon_only",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `proj=vandg lon_0=${o.lon0}`;
    },
    note: "将整个地球映入一个完整圆盘内的经典折衷世界地图投影。",
  },

  // Conic (supports interactive lat_1 & lat_2!)
  {
    id: "aea",
    group: "圆锥工程投影",
    name: "Albers Equal Area (双标准纬线等面积圆锥)",
    hasLat0: false,
    paramMode: "conic",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=aea +lat_1=${o.lat1} +lat_2=${o.lat2} +lat_0=0 +lon_0=${o.lon0} +ellps=GRS80 +units=m`;
    },
    note: "可调节双标准纬线 lat_1 / lat_2！中国全国统计制图 (25°/47°) 与美国 CONUS (29.5°/45.5°) 标准。",
  },
  {
    id: "lcc",
    group: "圆锥工程投影",
    name: "Lambert Conformal Conic (双标准纬线等角圆锥)",
    hasLat0: false,
    paramMode: "conic",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=lcc +lat_1=${o.lat1} +lat_2=${o.lat2} +lat_0=0 +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "严格等角圆锥（ω = 0°），可拖动 lat_1 / lat_2 观察标准纬线处面积缩放比降至 1.0000。",
  },
  {
    id: "eqdc",
    group: "圆锥工程投影",
    name: "Equidistant Conic (双标准纬线等距圆锥)",
    hasLat0: false,
    paramMode: "conic",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=eqdc +lat_1=${o.lat1} +lat_2=${o.lat2} +lat_0=0 +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "沿所有经线 h = 1.0000，且在设定的两条标准纬线 lat_1 / lat_2 上 k = 1.0000。",
  },
  {
    id: "poly",
    group: "圆锥工程投影",
    name: "American Polyconic (多圆锥投影)",
    hasLat0: false,
    paramMode: "lon_only",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=poly +lat_0=30 +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "每条纬线各自切于独立圆锥、中央经线零变形，USGS 传统地形图经典投影。",
  },

  // Cylindrical
  {
    id: "webmerc",
    group: "圆柱与工程分带",
    name: "WebMercator (EPSG:3857 互联网瓦片标准)",
    hasLat0: false,
    paramMode: "lon_only",
    globalFrame: "merc",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=${o.lon0} +nadgrids=@null +units=m`;
    },
    note: "全球在线地图标准，注意北纬 60° Tissot 圆面积膨胀 4 倍、格陵兰看似与非洲等大！",
  },
  {
    id: "merc",
    group: "圆柱与工程分带",
    name: "World Mercator (EPSG:3395 椭球等角墨卡托)",
    hasLat0: false,
    paramMode: "lat_ts",
    globalFrame: "merc",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=merc +lat_ts=${o.latTs} +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "严格椭球等角航海墨卡托，调节标准纬线 lat_ts 可设定高纬度真尺度基准纬线。",
  },
  {
    id: "tmerc",
    group: "圆柱与工程分带",
    name: "Transverse Mercator (Karney 六阶 UTM/高斯)",
    hasLat0: false,
    paramMode: "lon_only",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=tmerc +lat_0=0 +lon_0=${o.lon0} +k=0.9996 +x_0=500000 +y_0=0 +datum=WGS84 +units=m`;
    },
    note: "Karney 2011 六阶 Krüger 级数展开（亚毫米精度），支撑全球 UTM 与中国 CGCS2000 分带。",
  },
  {
    id: "cea",
    group: "圆柱与工程分带",
    name: "Cylindrical Equal Area (Lambert / Behrmann / Gall-Peters)",
    hasLat0: false,
    paramMode: "lat_ts",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=cea +lat_ts=${o.latTs} +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "拖动标准纬线 lat_ts 即可在 Lambert (0°)、Behrmann (30°)、Hobo-Dyer (37.5°)、Gall-Peters (45°) 间无级变形！",
  },
  {
    id: "eqc",
    group: "圆柱与工程分带",
    name: "Equirectangular (等距圆柱 · Plate Carrée)",
    hasLat0: false,
    paramMode: "lat_ts",
    globalFrame: "outline",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=eqc +lat_ts=${o.latTs} +lat_0=0 +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "经纬度线性映射，调节 lat_ts 可消除指定中纬度带的横向拉伸。",
  },
  {
    id: "cass",
    group: "圆柱与工程分带",
    name: "Cassini-Soldner (横轴等距卡西尼投影)",
    hasLat0: false,
    paramMode: "lon_only",
    globalFrame: "none",
    build: (a, b) => {
      const o = normBuildOpts(a, b);
      return `+proj=cass +lat_0=0 +lon_0=${o.lon0} +datum=WGS84 +units=m`;
    },
    note: "横轴等距圆柱投影，沿垂直于中央经线的大圆保持真实距离。",
  },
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

const GOODE_LOBES = [
  [-179.9, -40.00001, 0.00001, 89.2],
  [-39.99999, 179.9, 0.00001, 89.2],
  [-179.9, -100.00001, -89.2, -0.00001],
  [-99.99999, -20.00001, -89.2, -0.00001],
  [-19.99999, 79.99999, -89.2, -0.00001],
  [80.00001, 179.9, -89.2, -0.00001],
];

export function buildGoodeOutlines(lon0 = 0) {
  const wrap = (d) => (((d + 180) % 360) + 360) % 360 - 180;
  return GOODE_LOBES.map(([x0, x1, y0, y1]) => {
    const ring = [];
    for (let y = y0; y <= y1; y += 3) ring.push([wrap(lon0 + x0), Math.min(y, y1)]);
    for (let x = x0; x <= x1; x += 6) ring.push([wrap(lon0 + Math.min(x, x1)), y1]);
    for (let y = y1; y >= y0; y -= 3) ring.push([wrap(lon0 + x1), Math.max(y, y0)]);
    for (let x = x1; x >= x0; x -= 6) ring.push([wrap(lon0 + Math.max(x, x0)), y0]);
    ring.push(ring[0]);
    return ring;
  });
}

// ==================== CARTOGRAPHIC POLYGON CLIPPING & HIT-TEST ENGINE ====================

const DEG2RAD = Math.PI / 180;
const RAD2DEG = 180 / Math.PI;

function wrap180(d) {
  let x = ((d + 180) % 360 + 360) % 360 - 180;
  return x === -180 ? 180 : x;
}

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

export function buildRingMeta(rings) {
  return rings.map((raw) => {
    let totalD = 0;
    for (let i = 1; i < raw.length; i++) {
      totalD += wrap180(raw[i][0] - raw[i - 1][0]);
    }
    const isAntarctica = Math.abs(totalD) > 180 || raw.some((pt) => pt[1] <= -89.4);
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
    // Unwrapped local ring anchored at ring[0][0] for sub-millisecond point-in-polygon hit-testing
    let anchorLon = clean[0] ? clean[0][0] : 0;
    const unwrapped = [];
    let curX = 0;
    let minDx = 0, maxDx = 0, minLat = 90, maxLat = -90;
    if (clean.length > 0) {
      unwrapped.push([0, clean[0][1]]);
      minLat = maxLat = clean[0][1];
      for (let i = 1; i < clean.length; i++) {
        curX += wrap180(clean[i][0] - clean[i - 1][0]);
        const la = clean[i][1];
        if (curX < minDx) minDx = curX;
        if (curX > maxDx) maxDx = curX;
        if (la < minLat) minLat = la;
        if (la > maxLat) maxLat = la;
        unwrapped.push([curX, la]);
      }
    }

    const vecs = clean.map(([lon, lat]) => {
      const la = lon * DEG2RAD;
      const ph = lat * DEG2RAD;
      const cp = Math.cos(ph);
      return [cp * Math.cos(la), cp * Math.sin(la), Math.sin(ph)];
    });
    return { clean, vecs, isAntarctica, anchorLon, unwrapped, minDx, maxDx, minLat, maxLat };
  });
}

const COUNTRIES_META = buildRingMeta(NE_COUNTRIES);
const CHINA_META = buildRingMeta(NE_CHINA);
const FEATURE_METAS = NE_FEATURES.map((feat, idx) => {
  feat._idx = idx;
  const ringMetas = buildRingMeta(feat.rings);
  for (const rm of ringMetas) rm.ownerIdx = idx;
  return { feat, ringMetas };
});

// Flat country rings with owner feature index for 1-call heatmap rendering
const OWNED_COUNTRY_METAS = [];
for (const { ringMetas } of FEATURE_METAS) {
  for (const rm of ringMetas) OWNED_COUNTRY_METAS.push(rm);
}

// Representative centroid (largest ring, clamped to [-78, 78] deg) for each of the 225 countries
export const NE_CENTROIDS_FLAT = (() => {
  const flat = new Array(NE_FEATURES.length * 2);
  for (let i = 0; i < FEATURE_METAS.length; i++) {
    const { ringMetas } = FEATURE_METAS[i];
    let best = ringMetas[0];
    let bestSpan = -1;
    for (const rm of ringMetas) {
      const span = (rm.maxDx - rm.minDx) * (rm.maxLat - rm.minLat);
      if (span > bestSpan) { bestSpan = span; best = rm; }
    }
    let lon = 0, lat = 0;
    if (best) {
      if (best.isAntarctica) {
        lon = 0; lat = -76.5;
      } else {
        lon = wrap180(best.anchorLon + 0.5 * (best.minDx + best.maxDx));
        lat = clamp(0.5 * (best.minLat + best.maxLat), -78, 78);
      }
    }
    flat[i * 2] = lon;
    flat[i * 2 + 1] = lat;
  }
  return flat;
})();

// Fast point-in-country lookup in WGS84 (lon, lat) (< 0.05 ms per mousemove)
export function findCountryAtLonLat(lon, lat) {
  if (!Number.isFinite(lon) || !Number.isFinite(lat) || Math.abs(lat) > 90) return null;
  for (const { feat, ringMetas } of FEATURE_METAS) {
    for (const rm of ringMetas) {
      if (rm.isAntarctica) {
        if (lat > rm.maxLat || lat < -90) continue;
        // Check Antarctica coastline latitude at target longitude
        const targetLon = wrap180(lon);
        const c = rm.clean;
        for (let i = 0; i < c.length - 1; i++) {
          const aLon = c[i][0];
          const dSeg = wrap180(c[i + 1][0] - aLon);
          const dPt = wrap180(targetLon - aLon);
          if ((dSeg >= 0 && dPt >= 0 && dPt <= dSeg) || (dSeg < 0 && dPt <= 0 && dPt >= dSeg)) {
            const t = Math.abs(dSeg) > 1e-9 ? dPt / dSeg : 0;
            const coastLat = c[i][1] + t * (c[i + 1][1] - c[i][1]);
            if (lat <= coastLat) return feat;
          }
        }
        continue;
      }
      if (lat < rm.minLat || lat > rm.maxLat) continue;
      const baseDx = wrap180(lon - rm.anchorLon);
      for (const shift of [0, -360, 360]) {
        const px = baseDx + shift;
        if (px < rm.minDx || px > rm.maxDx) continue;
        let inside = false;
        const pts = rm.unwrapped;
        for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
          const xi = pts[i][0], yi = pts[i][1];
          const xj = pts[j][0], yj = pts[j][1];
          if ((yi > lat) !== (yj > lat) && px < ((xj - xi) * (lat - yi)) / (yj - yi) + xi) {
            inside = !inside;
          }
        }
        if (inside) return feat;
      }
    }
  }
  return null;
}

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

function preparePolarCap2D(cleanRing, lon0, minLat, maxLat, limitDLon, isNorthCap = false) {
  if (!isNorthCap && minLat > -62) return [];
  const loop = cleanRing.slice(0, cleanRing.length - 1);
  const n = loop.length;
  if (n < 3) return [];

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

  const unwrapped = [];
  const idxAt = (k) => (ascending ? (cutIdx + 1 + k) % n : (cutIdx - k + n) % n);
  const firstIdx = idxAt(0);
  let curD = dLons[firstIdx];
  if (curD > 0) curD -= 360;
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
  const startD = unwrapped[0][0];
  const lastD = unwrapped[unwrapped.length - 1][0];
  const windDir = lastD >= startD ? 1 : -1;
  const endD = startD + windDir * 360;
  const endLat = unwrapped[0][1];
  if (endD < minD) minD = endD;
  if (endD > maxD) maxD = endD;
  unwrapped.push([endD, endLat]);

  const capLat = isNorthCap ? maxLat : minLat;
  const step = windDir > 0 ? -8 : 8;
  for (let dx = endD; windDir > 0 ? dx >= startD : dx <= startD; dx += step) {
    unwrapped.push([dx, capLat]);
  }
  unwrapped.push([startD, capLat]);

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
    const avgLat = 0.5 * (meta.minLat + meta.maxLat);
    return preparePolarCap2D(meta.clean, lon0, minLat, maxLat, limitDLon, avgLat > 0);
  }
  const ring = meta.clean;
  const n = ring.length;
  if (n < 4) return [];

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
  for (const shift of [-360, 0, 360]) {
    if (maxD + shift < -bound || minD + shift > bound) continue;
    const shifted = shift === 0 ? unwrapped : unwrapped.map(([dx, la]) => [dx + shift, la]);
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

  const rLimb = Math.sqrt(Math.max(0, 1 - minCosC * minCosC));
  const projectToLimb = (vx, vy, vz) => {
    const dot = vx * cx + vy * cy + vz * cz;
    const px = vx - dot * cx;
    const py = vy - dot * cy;
    const pz = vz - dot * cz;
    const len = Math.hypot(px, py, pz) || 1;
    return [
      minCosC * cx + (rLimb / len) * px,
      minCosC * cy + (rLimb / len) * py,
      minCosC * cz + (rLimb / len) * pz,
    ];
  };

  const clipped = [];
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
      clipped.push({
        v: projectToLimb(
          prevV[0] + t * (curV[0] - prevV[0]),
          prevV[1] + t * (curV[1] - prevV[1]),
          prevV[2] + t * (curV[2] - prevV[2]),
        ),
        onLimb: true,
      });
    }
    if (curIn) clipped.push({ v: curV, onLimb: false });
    prevV = curV;
    prevD = curD;
    prevIn = curIn;
  }

  if (clipped.length < 3) return [];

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
      dTh = ((dTh + Math.PI) % (Math.PI * 2) + Math.PI * 2) % (Math.PI * 2) - Math.PI;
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

function clipPolyY(pts, bound, keepLess) {
  const n = pts.length;
  if (n === 0) return [];
  const out = [];
  let prev = pts[n - 1];
  let prevIn = keepLess ? prev[1] <= bound : prev[1] >= bound;
  for (let i = 0; i < n; i++) {
    const cur = pts[i];
    const curIn = keepLess ? cur[1] <= bound : cur[1] >= bound;
    if (curIn !== prevIn) {
      const dy = cur[1] - prev[1];
      const t = Math.abs(dy) > 1e-12 ? (bound - prev[1]) / dy : 0.5;
      out.push([prev[0] + t * (cur[0] - prev[0]), bound]);
    }
    if (curIn) out.push(cur);
    prev = cur;
    prevIn = curIn;
  }
  return out;
}

function clipRingGoodeLobes(meta, lon0) {
  const basePieces = clipRing2D(meta, lon0, -89.2, 89.2, 179.92);
  const out = [];
  for (const piece of basePieces) {
    // Convert piece back into relative dlon in [-180, 180]
    const rel = [];
    for (let i = 0; i < piece.length - 1; i++) {
      rel.push([wrap180(piece[i][0] - lon0), piece[i][1]]);
    }
    if (rel.length < 3) continue;
    for (const [x0, x1, y0, y1] of GOODE_LOBES) {
      let c = clipPolyX(rel, x0, false);
      c = clipPolyX(c, x1, true);
      c = clipPolyY(c, y0, false);
      c = clipPolyY(c, y1, true);
      if (c.length >= 3) {
        const ring = c.map(([dx, lat]) => [wrap180(lon0 + clamp(dx, x0 + 1e-4, x1 - 1e-4)), lat]);
        ring.push([ring[0][0], ring[0][1]]);
        out.push(ring);
      }
    }
  }
  return out;
}

function clipRing3AxisRotated(meta, lon0, lat0, gamma, minLat, maxLat, limitDLon) {
  const dl = -lon0 * DEG2RAD;
  const dp = -lat0 * DEG2RAD;
  const dg = gamma * DEG2RAD;
  const cosP = Math.cos(dp), sinP = Math.sin(dp);
  const cosG = Math.cos(dg), sinG = Math.sin(dg);
  const rotPts = [];
  const openLen = meta.clean.length - 1;
  for (let i = 0; i < openLen; i++) {
    const [lon, lat] = meta.clean[i];
    const lam = wrap180(lon - lon0) * DEG2RAD;
    const phi = lat * DEG2RAD;
    const cp = Math.cos(phi);
    const x = Math.cos(lam) * cp, y = Math.sin(lam) * cp, z = Math.sin(phi);
    const k = z * cosP + x * sinP;
    const x1 = x * cosP - z * sinP;
    const y1 = y * cosG - k * sinG;
    const z1 = k * cosG + y * sinG;
    rotPts.push([Math.atan2(y1, x1) * RAD2DEG, Math.asin(clamp(z1, -1, 1)) * RAD2DEG]);
  }
  if (rotPts.length < 3) return [];
  const invRot = (rLon, rLat) => {
    const lam = rLon * DEG2RAD, phi = rLat * DEG2RAD;
    const cp = Math.cos(phi);
    const x1 = Math.cos(lam) * cp, y1 = Math.sin(lam) * cp, z1 = Math.sin(phi);
    const k = z1 * cosG - y1 * sinG;
    const y = y1 * cosG + z1 * sinG;
    const x = x1 * cosP + k * sinP;
    const z = k * cosP - x1 * sinP;
    return [wrap180(Math.atan2(y, x) * RAD2DEG - dl * RAD2DEG), Math.asin(clamp(z, -1, 1)) * RAD2DEG];
  };
  const unwrapped = [];
  let curX = rotPts[0][0], minX = curX, maxX = curX;
  unwrapped.push([curX, rotPts[0][1]]);
  for (let i = 1; i < rotPts.length; i++) {
    curX += wrap180(rotPts[i][0] - rotPts[i - 1][0]);
    if (curX < minX) minX = curX;
    if (curX > maxX) maxX = curX;
    unwrapped.push([curX, rotPts[i][1]]);
  }
  const pieces = [];
  for (const sh of [-360, 0, 360]) {
    if (maxX + sh < -limitDLon || minX + sh > limitDLon) continue;
    const shifted = unwrapped.map(([rx, ry]) => [rx + sh, ry]);
    let c = clipPolyX(shifted, -limitDLon, false);
    c = clipPolyX(c, limitDLon, true);
    c = clipPolyY(c, minLat, false);
    c = clipPolyY(c, maxLat, true);
    if (c.length >= 3) {
      const geoRing = c.map(([rx, ry]) => invRot(rx, ry));
      geoRing.push([geoRing[0][0], geoRing[0][1]]);
      pieces.push(geoRing);
    }
  }
  return pieces;
}

function clipMetasForProjection(metas, projId, lon0, lat0, conicSign = 1, gamma = 0) {
  const out = [];
  if (projId === "spilhaus") {
    for (const meta of metas) {
      if (meta.clean && meta.clean.length >= 3) out.push(meta.clean);
    }
    return out;
  }
  if (projId === "goode") {
    for (const meta of metas) {
      const pieces = clipRingGoodeLobes(meta, lon0);
      for (const p of pieces) out.push(p);
    }
    return out;
  }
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
    const ex = -Math.sin(lo), ey = Math.cos(lo), ez = 0;
    const nx = -Math.sin(la) * Math.cos(lo), ny = -Math.sin(la) * Math.sin(lo), nz = Math.cos(la);
    for (const meta of metas) {
      const pieces = clipRingSphere(meta, cx, cy, cz, ex, ey, ez, nx, ny, nz, minCosC);
      for (const p of pieces) out.push(p);
    }
    return out;
  }

  let maxLat = (projId === "webmerc" || projId === "merc") ? 84.4 : 89.4;
  let minLat = -maxLat;
  if (projId === "lcc") {
    if (conicSign < 0) {
      maxLat = 55;
      minLat = -89.4;
    } else {
      minLat = -55;
      maxLat = 89.4;
    }
  }
  const limitDLon = (projId === "tmerc" || projId === "cass") ? 72 : 179.92;
  const isConic = projId === "lcc" || projId === "aea" || projId === "eqdc" || projId === "poly";
  const use3Axis = !isConic && (Math.abs(lat0) > 1e-6 || Math.abs(gamma) > 1e-6);
  for (const meta of metas) {
    const pieces = use3Axis
      ? clipRing3AxisRotated(meta, lon0, lat0, gamma, minLat, maxLat, limitDLon)
      : clipRing2D(meta, lon0, minLat, maxLat, limitDLon);
    for (const p of pieces) out.push(p);
  }
  return out;
}

function clipMetasWithOwners(metas, projId, lon0, lat0, conicSign = 1, gamma = 0) {
  const polys = [];
  const owners = [];
  if (projId === "spilhaus") {
    for (const meta of metas) {
      if (meta.clean && meta.clean.length >= 3) {
        polys.push(meta.clean);
        owners.push(meta.ownerIdx ?? -1);
      }
    }
    return { polys, owners };
  }
  if (projId === "goode") {
    for (const meta of metas) {
      const pieces = clipRingGoodeLobes(meta, lon0);
      for (const p of pieces) { polys.push(p); owners.push(meta.ownerIdx ?? -1); }
    }
    return { polys, owners };
  }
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
    const ex = -Math.sin(lo), ey = Math.cos(lo), ez = 0;
    const nx = -Math.sin(la) * Math.cos(lo), ny = -Math.sin(la) * Math.sin(lo), nz = Math.cos(la);
    for (const meta of metas) {
      const pieces = clipRingSphere(meta, cx, cy, cz, ex, ey, ez, nx, ny, nz, minCosC);
      for (const p of pieces) { polys.push(p); owners.push(meta.ownerIdx ?? -1); }
    }
    return { polys, owners };
  }

  let maxLat = (projId === "webmerc" || projId === "merc") ? 84.4 : 89.4;
  let minLat = -maxLat;
  if (projId === "lcc") {
    if (conicSign < 0) {
      maxLat = 55;
      minLat = -89.4;
    } else {
      minLat = -55;
      maxLat = 89.4;
    }
  }
  const limitDLon = (projId === "tmerc" || projId === "cass") ? 72 : 179.92;
  const isConic = projId === "lcc" || projId === "aea" || projId === "eqdc" || projId === "poly";
  const use3Axis = !isConic && (Math.abs(lat0) > 1e-6 || Math.abs(gamma) > 1e-6);
  for (const meta of metas) {
    const pieces = use3Axis
      ? clipRing3AxisRotated(meta, lon0, lat0, gamma, minLat, maxLat, limitDLon)
      : clipRing2D(meta, lon0, minLat, maxLat, limitDLon);
    for (const p of pieces) { polys.push(p); owners.push(meta.ownerIdx ?? -1); }
  }
  return { polys, owners };
}

export function prepareOwnedCountryPolygons(projId, lon0, lat0, conicSign = 1, gamma = 0) {
  return clipMetasWithOwners(OWNED_COUNTRY_METAS, projId, lon0, lat0, conicSign, gamma);
}

export function prepareMorphPolys2D(lon0, minLat, maxLat, limitDLon) {
  const polys = [], owners = [];
  for (const meta of OWNED_COUNTRY_METAS) {
    const pieces = clipRing2D(meta, lon0, minLat, maxLat, limitDLon);
    for (const p of pieces) { polys.push(p); owners.push(meta.ownerIdx ?? -1); }
  }
  const china = [];
  for (const meta of CHINA_META) {
    const pieces = clipRing2D(meta, lon0, minLat, maxLat, limitDLon);
    for (const p of pieces) china.push(p);
  }
  return { polys, owners, china };
}

export function prepareMorphPolysSphere(lon0, lat0, minCosC) {
  const lo = lon0 * DEG2RAD, la = lat0 * DEG2RAD;
  const cx = Math.cos(la) * Math.cos(lo), cy = Math.cos(la) * Math.sin(lo), cz = Math.sin(la);
  const ex = -Math.sin(lo), ey = Math.cos(lo), ez = 0;
  const nx = -Math.sin(la) * Math.cos(lo), ny = -Math.sin(la) * Math.sin(lo), nz = Math.cos(la);
  const polys = [], owners = [];
  for (const meta of OWNED_COUNTRY_METAS) {
    const pieces = clipRingSphere(meta, cx, cy, cz, ex, ey, ez, nx, ny, nz, minCosC);
    for (const p of pieces) { polys.push(p); owners.push(meta.ownerIdx ?? -1); }
  }
  const china = [];
  for (const meta of CHINA_META) {
    const pieces = clipRingSphere(meta, cx, cy, cz, ex, ey, ez, nx, ny, nz, minCosC);
    for (const p of pieces) china.push(p);
  }
  return { polys, owners, china };
}

export function preparePolygonsForProjection(kind, projId, lon0, lat0, conicSign = 1, gamma = 0) {
  const metas = kind === "china" ? CHINA_META : COUNTRIES_META;
  return clipMetasForProjection(metas, projId, lon0, lat0, conicSign, gamma);
}

export function prepareCustomRingsForProjection(rawRings, projId, lon0, lat0, conicSign = 1, gamma = 0) {
  const metas = buildRingMeta(rawRings);
  return clipMetasForProjection(metas, projId, lon0, lat0, conicSign, gamma);
}

// Compute 100% lon_0-invariant analytical viewport bounds for every one of the 29 projections.
export function getAnalyticalBounds(item, spec, lon0, conicSign, projectFlatFn) {
  const R = 6378137.0;
  switch (item.id) {
    case "ortho":
      return [-R * 1.06, -R * 1.06, R * 1.06, R * 1.06];
    case "laea":
      return [-R * 2.04, -R * 2.04, R * 2.04, R * 2.04];
    case "aeqd":
      return [-R * 3.18, -R * 3.18, R * 3.18, R * 3.18];
    case "stere":
      return [-1.35e7, -1.35e7, 1.35e7, 1.35e7];
    case "gnom":
      return [-1.35e7, -9.5e6, 1.35e7, 9.5e6];
    case "wintri":
      return [-1.68e7, -1.04e7, 1.68e7, 1.04e7];
    case "natearth":
      return [-1.78e7, -9.4e6, 1.78e7, 9.4e6];
    case "natearth2":
      return [-1.74e7, -9.8e6, 1.74e7, 9.8e6];
    case "spilhaus": {
      const s = R * 1.8540746773013719 * Math.SQRT2 * 1.03;
      return [-s, -s, s, s];
    }
    case "goode":
      return [-2.05e7, -9.2e6, 2.05e7, 9.2e6];
    case "kav7":
      return [-1.78e7, -1.04e7, 1.78e7, 1.04e7];
    case "hammer":
      return [-1.84e7, -9.3e6, 1.84e7, 9.3e6];
    case "aitoff":
      return [-2.04e7, -1.04e7, 2.04e7, 1.04e7];
    case "eqearth":
      return [-1.76e7, -8.7e6, 1.76e7, 8.7e6];
    case "robin":
      return [-1.73e7, -8.9e6, 1.73e7, 8.9e6];
    case "moll":
      return [-1.84e7, -9.3e6, 1.84e7, 9.3e6];
    case "eck4":
      return [-1.72e7, -8.7e6, 1.72e7, 8.7e6];
    case "sinu":
      return [-2.04e7, -1.03e7, 2.04e7, 1.03e7];
    case "vandg":
      return [-2.04e7, -2.04e7, 2.04e7, 2.04e7];
    case "webmerc":
      return [-2.02e7, -1.66e7, 2.02e7, 1.66e7];
    case "poly":
      return [-1.52e7, -1.18e7, 1.52e7, 1.24e7];
    case "tmerc":
    case "cass":
      return [-1.18e7, -9.8e6, 1.18e7, 9.8e6];
    default: {
      // Parameter-dependent projections (aea, lcc, eqdc, cea, eqc, merc):
      // sample ONLY symmetric mathematical boundary points anchored relative to lon0 -> 100% invariant to lon0!
      let maxLat = item.id === "merc" ? 84.4 : 89.0;
      let minLat = -maxLat;
      if (item.id === "lcc") {
        if (conicSign < 0) { maxLat = 52; minLat = -89.0; }
        else { minLat = -52; maxLat = 89.0; }
      }
      const samples = [];
      const dLons = [-179.8, -135, -90, -45, 0, 45, 90, 135, 179.8];
      const lats = [minLat, minLat * 0.5, 0, maxLat * 0.5, maxLat];
      for (const dl of dLons) {
        const lo = wrap180(lon0 + dl);
        for (const la of lats) samples.push(lo, la);
      }
      const out = projectFlatFn(spec, samples);
      let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
      for (let i = 0; i + 1 < out.length; i += 2) {
        const x = out[i], y = out[i + 1];
        if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
      if (!Number.isFinite(minX)) return [-2e7, -1.2e7, 2e7, 1.2e7];
      const padX = (maxX - minX) * 0.03;
      const padY = (maxY - minY) * 0.03;
      return [minX - padX, minY - padY, maxX + padX, maxY + padY];
    }
  }
}
