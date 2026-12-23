// Clean vector world landmass outlines (WGS84 [lon, lat] degrees) + major cities + sample GeoJSONs
// Designed for crisp rendering across all 21 projections & 3D Orthographic globe in moonproj Studio.

export const WORLD_LANDMASSES = [
  // Eurasia (mainland: Iberia -> Western Europe -> Scandinavia -> Siberia -> East Asia -> SE Asia -> India -> Arabia -> Mediterranean)
  [
    [-9.3, 38.7], [-9.0, 43.0], [-1.8, 43.4], [-4.5, 48.4], [2.0, 51.0], [5.0, 53.2],
    [8.5, 54.0], [10.5, 57.7], [12.5, 55.6], [10.8, 59.9], [5.3, 60.4], [10.5, 64.0],
    [18.5, 69.5], [28.0, 71.0], [32.0, 69.0], [40.0, 67.0], [44.0, 66.0], [50.0, 68.5],
    [60.0, 69.5], [68.0, 73.0], [80.0, 73.5], [104.0, 77.5], [114.0, 73.5], [135.0, 71.5],
    [155.0, 70.5], [178.0, 66.5], [170.0, 60.5], [162.0, 56.0], [156.5, 51.0], [160.0, 59.0],
    [142.0, 59.5], [136.0, 55.0], [141.0, 52.0], [135.0, 44.0], [131.0, 42.8], [129.0, 35.1],
    [126.5, 34.8], [126.2, 37.5], [124.4, 40.0], [121.6, 38.9], [119.5, 40.0], [117.8, 39.0],
    [122.7, 37.4], [119.8, 35.0], [121.9, 31.0], [121.5, 28.5], [119.5, 25.5], [116.7, 23.3],
    [114.2, 22.3], [110.2, 20.3], [108.0, 21.5], [106.5, 19.0], [109.2, 13.0], [105.0, 8.7],
    [100.5, 13.5], [100.0, 7.5], [103.8, 1.3], [100.0, 5.5], [98.5, 10.0], [96.5, 16.5],
    [92.5, 20.5], [88.5, 22.0], [85.0, 19.5], [80.3, 13.0], [77.5, 8.1], [74.5, 14.5],
    [72.8, 19.0], [69.0, 22.5], [67.0, 25.0], [61.5, 25.2], [56.5, 27.1], [49.0, 30.0],
    [51.5, 25.5], [56.3, 26.2], [59.8, 22.5], [54.0, 17.0], [45.0, 12.8], [43.3, 12.7],
    [39.0, 21.5], [35.0, 29.5], [32.5, 31.2], [35.5, 33.8], [36.0, 36.8], [27.0, 37.0],
    [26.2, 40.0], [29.0, 41.2], [28.0, 43.0], [31.0, 46.5], [36.5, 45.3], [41.5, 41.5],
    [35.0, 42.0], [29.0, 41.0], [23.8, 38.0], [20.0, 40.0], [13.5, 45.5], [12.5, 44.0],
    [16.0, 41.0], [18.5, 40.0], [15.6, 38.0], [12.5, 41.8], [9.0, 44.4], [5.0, 43.3],
    [3.0, 42.4], [-0.5, 38.0], [-5.4, 36.0], [-9.0, 37.0], [-9.3, 38.7],
  ],
  // Africa
  [
    [-5.8, 35.8], [3.0, 36.8], [10.5, 37.2], [11.5, 33.0], [20.0, 32.5], [25.0, 31.5],
    [32.5, 31.2], [34.5, 27.5], [37.2, 20.5], [43.3, 12.6], [51.3, 11.9], [49.0, 6.0],
    [41.5, -1.5], [39.5, -7.0], [40.5, -15.0], [35.0, -20.0], [32.8, -26.0], [28.0, -33.0],
    [20.0, -34.8], [18.4, -34.2], [15.0, -26.0], [12.0, -17.0], [13.2, -8.8], [9.5, -1.0],
    [9.2, 4.0], [3.4, 6.4], [-4.0, 5.2], [-7.6, 4.4], [-13.5, 9.0], [-17.4, 14.7],
    [-16.0, 21.0], [-13.0, 28.0], [-9.6, 30.4], [-5.8, 35.8],
  ],
  // Madagascar
  [
    [49.3, -12.0], [50.4, -15.5], [49.0, -19.0], [47.0, -25.1], [44.0, -25.0], [43.5, -20.0],
    [46.0, -15.8], [49.3, -12.0],
  ],
  // North America
  [
    [-168.0, 65.6], [-162.0, 70.0], [-156.5, 71.3], [-141.0, 69.6], [-128.0, 70.5], [-110.0, 68.5],
    [-95.0, 69.0], [-82.0, 66.5], [-78.0, 62.5], [-64.0, 60.0], [-55.5, 52.0], [-60.0, 46.0],
    [-66.0, 45.0], [-70.0, 42.0], [-74.0, 40.5], [-75.5, 35.2], [-81.0, 31.0], [-80.2, 25.5],
    [-82.5, 27.5], [-84.0, 30.0], [-90.0, 29.0], [-97.2, 26.0], [-96.0, 19.2], [-91.0, 18.8],
    [-87.0, 21.5], [-88.3, 16.0], [-83.5, 15.0], [-83.0, 9.8], [-79.5, 9.0], [-77.5, 8.2],
    [-80.5, 7.5], [-85.5, 10.5], [-92.2, 14.5], [-99.5, 16.8], [-105.5, 20.5], [-109.5, 25.5],
    [-114.5, 31.5], [-110.0, 23.0], [-114.5, 27.5], [-117.2, 32.5], [-120.5, 34.5], [-122.5, 37.8],
    [-124.5, 42.0], [-124.7, 48.4], [-130.5, 54.5], [-138.0, 59.0], [-148.0, 60.5], [-152.0, 59.0],
    [-162.0, 55.0], [-166.0, 60.0], [-168.0, 65.6],
  ],
  // Greenland
  [
    [-44.0, 60.0], [-36.0, 65.5], [-22.0, 70.5], [-18.0, 76.5], [-20.0, 81.5], [-35.0, 83.4],
    [-55.0, 81.5], [-70.0, 77.5], [-55.0, 71.0], [-52.0, 64.0], [-44.0, 60.0],
  ],
  // South America
  [
    [-77.5, 8.2], [-75.5, 10.8], [-71.5, 12.2], [-62.0, 10.5], [-52.0, 4.5], [-49.0, 0.0],
    [-41.0, -2.8], [-35.0, -5.8], [-35.0, -9.5], [-38.5, -13.0], [-39.0, -18.0], [-41.0, -22.8],
    [-48.5, -26.0], [-53.5, -34.0], [-58.5, -35.0], [-65.0, -42.0], [-67.5, -48.0], [-68.0, -54.8],
    [-71.5, -55.0], [-74.5, -49.0], [-73.5, -40.0], [-71.6, -33.0], [-70.5, -18.5], [-77.0, -12.0],
    [-81.3, -4.7], [-80.0, 1.0], [-78.0, 5.5], [-77.5, 8.2],
  ],
  // Australia
  [
    [114.1, -21.8], [122.2, -18.0], [129.0, -14.8], [131.0, -12.0], [136.8, -12.3], [136.0, -15.5],
    [140.8, -17.5], [142.5, -10.8], [145.5, -15.5], [150.5, -22.5], [153.6, -28.2], [151.3, -33.9],
    [149.9, -37.5], [145.0, -38.4], [140.0, -37.0], [135.5, -34.8], [131.0, -31.5], [124.0, -33.0],
    [115.0, -34.3], [115.8, -32.0], [113.5, -25.0], [114.1, -21.8],
  ],
  // New Zealand (North + South combined simplified)
  [
    [173.0, -34.5], [178.5, -37.7], [175.3, -41.5], [172.7, -40.8], [174.0, -39.0], [173.0, -34.5],
  ],
  [
    [173.8, -41.2], [170.5, -45.9], [167.0, -46.5], [166.5, -45.5], [170.5, -43.0], [173.8, -41.2],
  ],
  // Great Britain
  [
    [-5.5, 50.1], [-1.0, 50.8], [1.7, 52.5], [-0.2, 53.6], [-2.0, 57.6], [-5.0, 58.6],
    [-5.8, 56.8], [-3.5, 54.0], [-5.0, 51.7], [-5.5, 50.1],
  ],
  // Japan (Honshu + Hokkaido + Kyushu)
  [
    [130.9, 34.0], [135.5, 34.6], [139.8, 35.5], [140.9, 38.3], [141.5, 41.3], [140.0, 40.0],
    [136.5, 36.8], [132.5, 35.3], [130.9, 34.0],
  ],
  [
    [140.0, 42.0], [143.2, 42.0], [145.5, 43.4], [144.0, 44.3], [141.7, 45.4], [140.2, 43.3], [140.0, 42.0],
  ],
  // Taiwan & Hainan
  [
    [120.2, 22.0], [121.6, 22.8], [122.0, 25.1], [121.4, 25.3], [120.1, 23.0], [120.2, 22.0],
  ],
  [
    [108.6, 18.5], [110.5, 18.3], [111.0, 19.8], [110.2, 20.1], [108.8, 19.6], [108.6, 18.5],
  ],
  // Sumatra, Java, Borneo, New Guinea
  [
    [95.3, 5.5], [99.5, 3.0], [104.5, -1.5], [105.8, -5.8], [103.5, -5.0], [99.0, 0.5], [95.3, 5.5],
  ],
  [
    [105.5, -6.2], [114.4, -7.8], [114.2, -8.7], [106.0, -7.2], [105.5, -6.2],
  ],
  [
    [109.0, 1.5], [115.0, 5.0], [118.8, 5.2], [117.5, -3.5], [111.5, -3.2], [109.0, 1.5],
  ],
  [
    [131.0, -1.5], [136.0, -2.5], [141.0, -2.6], [147.0, -6.5], [150.5, -10.5], [145.0, -8.5],
    [138.0, -8.0], [133.0, -3.5], [131.0, -1.5],
  ],
  // Antarctica
  [
    [-180.0, -78.0], [-150.0, -77.5], [-120.0, -74.0], [-95.0, -73.0], [-75.0, -71.0],
    [-62.0, -63.5], [-56.0, -64.0], [-60.0, -72.0], [-40.0, -77.0], [-15.0, -71.5],
    [10.0, -70.0], [40.0, -68.5], [70.0, -68.5], [100.0, -66.0], [135.0, -66.5],
    [168.0, -71.5], [170.0, -78.0], [180.0, -78.0],
  ],
];

// Highlighted simplified China mainland contour for quick reference
export const CHINA_OUTLINE = [
  [73.6, 39.5], [75.0, 41.0], [80.0, 44.5], [85.5, 47.0], [88.0, 49.0], [91.0, 47.5],
  [96.0, 44.5], [105.0, 42.0], [112.0, 44.5], [117.5, 47.5], [120.0, 50.0], [123.5, 53.5],
  [127.5, 50.0], [131.0, 48.0], [134.8, 48.3], [133.5, 45.0], [131.0, 42.8], [128.0, 41.5],
  [124.4, 40.0], [121.6, 38.9], [117.8, 39.0], [122.7, 37.4], [119.8, 35.0], [121.9, 31.0],
  [121.5, 28.5], [119.5, 25.5], [116.7, 23.3], [114.2, 22.3], [110.2, 20.3], [108.0, 21.5],
  [104.0, 22.8], [101.0, 21.5], [98.0, 24.5], [97.5, 28.2], [92.0, 27.8], [88.5, 27.5],
  [82.0, 30.0], [78.5, 32.5], [76.0, 36.0], [73.6, 39.5],
];

export const MAJOR_CITIES = [
  { name: "北京", en: "Beijing", lon: 116.3974, lat: 39.9093 },
  { name: "上海", en: "Shanghai", lon: 121.4737, lat: 31.2304 },
  { name: "广州", en: "Guangzhou", lon: 113.2644, lat: 23.1291 },
  { name: "成都", en: "Chengdu", lon: 104.0668, lat: 30.5728 },
  { name: "乌鲁木齐", en: "Urumqi", lon: 87.6168, lat: 43.8256 },
  { name: "拉萨", en: "Lhasa", lon: 91.1721, lat: 29.6525 },
  { name: "香港", en: "Hong Kong", lon: 114.1694, lat: 22.3193 },
  { name: "台北", en: "Taipei", lon: 121.5654, lat: 25.033 },
  { name: "东京", en: "Tokyo", lon: 139.6917, lat: 35.6895 },
  { name: "新加坡", en: "Singapore", lon: 103.8198, lat: 1.3521 },
  { name: "悉尼", en: "Sydney", lon: 151.2093, lat: -33.8688 },
  { name: "伦敦", en: "London", lon: -0.1276, lat: 51.5074 },
  { name: "巴黎", en: "Paris", lon: 2.3522, lat: 48.8566 },
  { name: "开罗", en: "Cairo", lon: 31.2357, lat: 30.0444 },
  { name: "开普敦", en: "Cape Town", lon: 18.4241, lat: -33.9249 },
  { name: "纽约", en: "New York", lon: -73.9857, lat: 40.7484 },
  { name: "旧金山", en: "San Francisco", lon: -122.4194, lat: 37.7749 },
  { name: "圣保罗", en: "Sao Paulo", lon: -46.6333, lat: -23.5505 },
  { name: "布宜诺斯艾利斯", en: "Buenos Aires", lon: -58.3816, lat: -34.6037 },
  { name: "努克(格陵兰)", en: "Nuuk", lon: -51.7216, lat: 64.1814 },
];

export const PROJECTION_CATALOG = [
  // Azimuthal & Globe
  { id: "ortho", group: "方位与 3D 地球仪", name: "Orthographic (3D 可拖拽地球仪)", hasLat0: true, build: (lo, la) => `+proj=ortho +lon_0=${lo} +lat_0=${la} +datum=WGS84 +units=m`, note: "太空正射视角，支持直接在画布上按住鼠标拖动旋转地球仪" },
  { id: "laea", group: "方位与 3D 地球仪", name: "LAEA (Lambert 等面积方位 · EPSG:3035)", hasLat0: true, build: (lo, la) => `+proj=laea +lon_0=${lo} +lat_0=${la} +ellps=GRS80 +units=m`, note: "严格等面积（面积缩放比 s = 1.000），常用于欧洲统计与极地图" },
  { id: "stere", group: "方位与 3D 地球仪", name: "Stereographic (立体投影 · UPS 极地)", hasLat0: true, build: (lo, la) => `+proj=stere +lon_0=${lo} +lat_0=${la} +k=0.994 +datum=WGS84 +units=m`, note: "严格等角投影（角变形 ω = 0°），北极/南极通用坐标 UPS 标准" },
  { id: "aeqd", group: "方位与 3D 地球仪", name: "AEQD (等距方位投影)", hasLat0: true, build: (lo, la) => `+proj=aeqd +lon_0=${lo} +lat_0=${la} +datum=WGS84 +units=m`, note: "从中心点出发到全球任意点的直线距离与方位角完全精确" },
  { id: "gnom", group: "方位与 3D 地球仪", name: "Gnomonic (心射投影 · 大圆即直线)", hasLat0: true, build: (lo, la) => `+proj=gnom +lon_0=${lo} +lat_0=${la} +datum=WGS84 +units=m`, note: "地球上任意大圆最短航线在此投影上都是一条绝对直线" },

  // Pseudocylindrical Global
  { id: "eqearth", group: "伪圆柱全球专题", name: "Equal Earth (现代等面积 · EPSG:8857)", hasLat0: false, build: (lo) => `+proj=eqearth +lon_0=${lo} +datum=WGS84 +units=m`, note: "2018 现代椭球等面积世界投影，兼具低形状变形与严格等面积" },
  { id: "robin", group: "伪圆柱全球专题", name: "Robinson (国家地理经典世界图)", hasLat0: false, build: (lo) => `+proj=robin +lon_0=${lo} +datum=WGS84 +units=m`, note: "视觉最平衡的折衷世界投影，采用 PROJ 5° 分段插值表" },
  { id: "moll", group: "伪圆柱全球专题", name: "Mollweide (摩尔魏特等面积椭圆)", hasLat0: false, build: (lo) => `+proj=moll +lon_0=${lo} +datum=WGS84 +units=m`, note: "经典椭圆全球等面积投影，广泛用于天文与气候全球分布图" },
  { id: "eck4", group: "伪圆柱全球专题", name: "Eckert IV (埃克特四号等面积)", hasLat0: false, build: (lo) => `+proj=eck4 +lon_0=${lo} +datum=WGS84 +units=m`, note: "两极拉成半长赤道线，有效缓解极区形状挤压" },
  { id: "sinu", group: "伪圆柱全球专题", name: "Sinusoidal (MODIS 正弦等面积)", hasLat0: false, build: (lo) => `+proj=sinu +lon_0=${lo} +datum=WGS84 +units=m`, note: "NASA MODIS 卫星遥感产品官方等面积网格投影" },
  { id: "vandg", group: "伪圆柱全球专题", name: "Van der Grinten I (圆形世界图)", hasLat0: false, build: (lo) => `+proj=vandg +lon_0=${lo} +datum=WGS84 +units=m`, note: "将整个地球映入一个完整圆盘内的经典折衷投影" },

  // Conic
  { id: "aea", group: "圆锥工程投影", name: "Albers Equal Area (中国/美国等面积圆锥)", hasLat0: false, build: (lo) => `+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=${lo} +ellps=GRS80 +units=m`, note: "中国全国专题制图与美国 CONUS (EPSG:5070) 标准等面积投影" },
  { id: "lcc", group: "圆锥工程投影", name: "Lambert Conformal Conic (等角圆锥)", hasLat0: false, build: (lo) => `+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "严格等角圆锥，航空图与法国 Lambert-93 等国家级网格首选" },
  { id: "eqdc", group: "圆锥工程投影", name: "Equidistant Conic (等距圆锥)", hasLat0: false, build: (lo) => `+proj=eqdc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "沿所有经线及两条标准纬线均保持真实尺度" },
  { id: "poly", group: "圆锥工程投影", name: "American Polyconic (多圆锥投影)", hasLat0: false, build: (lo) => `+proj=poly +lat_0=30 +lon_0=${lo} +datum=WGS84 +units=m`, note: "每条纬线各自切于独立圆锥，传统地形图经典投影" },

  // Cylindrical
  { id: "webmerc", group: "圆柱与工程分带", name: "WebMercator (EPSG:3857 互联网地图)", hasLat0: false, build: (lo) => `+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=${lo} +nadgrids=@null +units=m`, note: "全球互联网瓦片标准，注意观察北纬 60° Tissot 椭圆面积放大 4 倍！" },
  { id: "merc", group: "圆柱与工程分带", name: "World Mercator (EPSG:3395 椭球墨卡托)", hasLat0: false, build: (lo) => `+proj=merc +lon_0=${lo} +datum=WGS84 +units=m`, note: "严格椭球等角墨卡托，航海图经典投影" },
  { id: "tmerc", group: "圆柱与工程分带", name: "Transverse Mercator (Karney 六阶 UTM/高斯)", hasLat0: false, build: (lo) => `+proj=tmerc +lat_0=0 +lon_0=${lo} +k=0.9996 +x_0=500000 +y_0=0 +datum=WGS84 +units=m`, note: "Karney 2011 六阶 Krüger 级数，支撑全球 UTM 与中国 CGCS2000 分带" },
  { id: "cea", group: "圆柱与工程分带", name: "Cylindrical Equal Area (Behrmann · EPSG:6933)", hasLat0: false, build: (lo) => `+proj=cea +lat_ts=30 +lon_0=${lo} +datum=WGS84 +units=m`, note: "等面积圆柱投影，高纬度东西拉伸、南北压缩但面积严格守恒" },
  { id: "eqc", group: "圆柱与工程分带", name: "Equirectangular (等距圆柱 · EPSG:4087)", hasLat0: false, build: (lo) => `+proj=eqc +lat_ts=0 +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "经纬度线性映射到平面（Plate Carrée）" },
  { id: "cass", group: "圆柱与工程分带", name: "Cassini-Soldner (卡西尼-索尔德纳)", hasLat0: false, build: (lo) => `+proj=cass +lat_0=0 +lon_0=${lo} +datum=WGS84 +units=m`, note: "横轴等距圆柱，早期英国与多国大比例尺测绘网格" },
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
    features: [
      {
        type: "Feature",
        properties: { name: "China Mainland Outline" },
        geometry: { type: "Polygon", coordinates: [CHINA_OUTLINE] },
      },
    ],
  }, null, 2),
  global_cities: JSON.stringify({
    type: "FeatureCollection",
    features: MAJOR_CITIES.slice(0, 12).map((c) => ({
      type: "Feature",
      properties: { name: c.name, en: c.en },
      geometry: { type: "Point", coordinates: [c.lon, c.lat] },
    })),
  }, null, 2),
};

export function densifyPolyline(pts, maxStepDeg = 2.0) {
  const out = [];
  for (let i = 0; i < pts.length; i++) {
    const cur = pts[i];
    if (i > 0) {
      const prev = pts[i - 1];
      const dl = cur[0] - prev[0];
      const dp = cur[1] - prev[1];
      const dist = Math.hypot(dl, dp);
      if (dist > maxStepDeg && Math.abs(dl) < 180) {
        const steps = Math.ceil(dist / maxStepDeg);
        for (let s = 1; s < steps; s++) {
          const f = s / steps;
          out.push([prev[0] + dl * f, prev[1] + dp * f]);
        }
      }
    }
    out.push(cur);
  }
  return out;
}

export function buildGraticule(stepLon = 30, stepLat = 30, sampleDeg = 3) {
  const lines = [];
  for (let lon = -180; lon <= 180; lon += stepLon) {
    const line = [];
    for (let lat = -84; lat <= 84; lat += sampleDeg) line.push([lon, lat]);
    lines.push(line);
  }
  for (let lat = -60; lat <= 60; lat += stepLat) {
    const line = [];
    for (let lon = -180; lon <= 180; lon += sampleDeg) line.push([lon, lat]);
    lines.push(line);
  }
  return lines;
}
