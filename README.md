# moonproj

[![MoonBit CI](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml/badge.svg)](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml)
[![Deploy WebGIS Studio](https://github.com/puguo2005-ux/moonproj/actions/workflows/pages.yml/badge.svg)](https://github.com/puguo2005-ux/moonproj/actions/workflows/pages.yml)
![Targets](https://img.shields.io/badge/targets-native%20%7C%20js%20%7C%20wasm--gc-0ea5e9)
![Tests](https://img.shields.io/badge/tests-211%20passing-10b981)
![License](https://img.shields.io/badge/license-Apache--2.0-6366f1)

**纯 MoonBit 实现的零依赖坐标系（CRS）、大地测量与地图投影引擎**——一套代码无 FFI 原生编译至 `native`、`js` 与 `wasm-gc` 三端。

> 🌐 **在线交互工作站（WebGIS Studio）**：[https://puguo2005-ux.github.io/moonproj/](https://puguo2005-ux.github.io/moonproj/)  
> 全部 21 种地图投影、177 国实时裁剪渲染、Tissot 变形分析、448 个 EPSG 检索、航线对比与 GeoJSON 重投影均由纯 MoonBit 编译产物在浏览器端本地运行，无需任何后端服务器或第三方地图引擎。

---

## 核心特性

- **零外部依赖 · 纯 MoonBit 三端运行**：不绑定 C/C++ `PROJ` 动态库，开箱即用支持 `native`、`js` (ESM) 与 `wasm-gc`，通过 GitHub Actions 三后端持续集成验证（**211 项自动化测试全部通过**）。
- **21 种专业地图投影**：完整覆盖方位/3D 地球仪、伪圆柱全球专题、圆锥工程投影与圆柱分带四大几何家族，含 **Karney (2011) 六阶 Krüger 级数**横轴墨卡托（UTM / 高斯-克吕格，亚毫米精度）。
- **448 个内置 EPSG 坐标系 + 智能检索与推荐**：内置 WGS84、WebMercator、全球 120 带 UTM、中国 **CGCS2000**（3°/6° 全分带）、北京 54、西安 80、NAD83、ETRS89、日本 JGD2000/2011、澳洲 GDA94/2020、巴西 SIRGAS 2000、英/法/荷/加/韩/新/港澳台以及南北极 UPS 坐标系，并支持关键字检索与按经纬度自动推荐。
- **5 种国际 CRS 标准无缝互通**：同一入口 `CRS::from_str` 自动识别并双向互转 **EPSG 代码**、**PROJ 字符串**、**OGC WKT1 (`.prj`)**、**ISO 19162:2019 WKT2** 与 **OGC PROJJSON**。
- **PROJ 6+ 可逆多步管线**：支持 `+proj=pipeline +step ...` 任意组合投影、三维地心 `cart`、7 参数 `helmert`（Position Vector / Coordinate Frame）、`unitconvert`、`axisswap` 与 `affine` 的正向与逆向变换。
- **完整大地测量与变形分析内核**：
  - **Tissot 指示椭圆与子午线收敛角**（`distortion`）：对任意投影任意点数值求取经纬线尺度 $(h, k)$、面积缩放比 $s$、最大角度变形 $\omega$ 与收敛角 $\gamma$。
  - **椭球测地线与恒向线**（`geodesic`）：Vincenty 椭球正反算（含对跖点回退）、恒向线（Loxodrome）、测地等距圆与基于等面积纬度的球面超额精确多边形面积/周长。
  - **三维站心坐标系**（`topocentric`）：`Geodetic ↔ ECEF ↔ ENU ↔ NED ↔ AER` 转换与地球曲率地平线通视判定（面向无人机飞控、雷达与近地卫星跟踪）。
- **全球地理网格、中国坐标系与 GeoJSON**：
  - 5 种全球空间网格编解码：**MGRS**（含挪威/斯瓦尔巴例外带）、**Google Plus Codes (OLC)**、**Geohash**（含 8 邻域九宫格）、**Maidenhead**、**Web 瓦片 XYZ / Bing Quadkey**。
  - **度分秒 DMS 解析与格式化**（`39°54'33.48"N` / `116d 23m 50.64s E`）及中国偏移坐标系 **WGS84 ↔ GCJ-02 ↔ BD-09**（不动点迭代反算误差 `< 1e-10°`）。
  - **RFC 7946 GeoJSON 全 9 类几何重投影**（保留 Z/M 坐标、自动更新 `bbox`、支持边加密防圆锥/大跨度投影曲边失真）。

---

## 在线 WebGIS Studio（4 大交互模块）

访问 [https://puguo2005-ux.github.io/moonproj/](https://puguo2005-ux.github.io/moonproj/) 即可体验由 `web_api` 编译产物驱动的零后端 WebGIS 工作站：

| 标签页 | 核心功能 |
| :--- | :--- |
| **1. 21 投影 & 3D 地球仪** | 内置 Natural Earth 1:110m **177 国**真实矢量底图（球面地平线裁剪 + 反子午线拆分，21 投影 0 破洞）；支持光标中心缩放、旋转/平移双模式、暗夜海图/经典图集双主题、动态圆锥 `lat_1/lat_2` 与圆柱 `lat_ts` 滑块、Tissot 椭圆、椭球等距测地圈、悬停识别国名、点击实算国土椭球面积与 2× 高清 PNG 海报导出 |
| **2. 坐标 / 标准 / 网格 / 站心** | 支持十进制度与 DMS 度分秒的单点转换与闭环校验、448 个 EPSG 实时搜索与位置推荐、WKT1/WKT2/PROJJSON 一键生成与复制、MGRS/OLC/Geohash（九宫格点击漫游）/Maidenhead/Quadkey、GCJ-02/BD-09 双向纠偏及偏移米数实测、3D 站心与 PROJ Pipeline |
| **3. 测地航线 & GeoJSON** | 22 城自由组队或**直接点击地图选起终点**、WebMercator / Equal Earth / 北极 LAEA / **中点 Gnomonic（大圆变直线）** 底图切换、航程巡航进度对比；支持拖入本地 `.geojson` 重投影、调节边加密步长，并实时审计 **WGS84 椭球真实面积 vs 目标投影平面面积失真率** |
| **4. 实时性能跑分** | 在当前浏览器实时单线程运行 7 种代表性投影（覆盖四大投影家族）大批量压测，可视化展示吞吐量（`pts/s`） |

---

## 模块架构

```text
moonproj/
├── moonproj.mbt        # 顶层统一入口：CRS (5 种格式)、Transformer、批量转换、DMS 与 EPSG 检索
├── types/              # Coord2D/3D、Ellipsoid 椭球体、Datum 基准面、ProjError 错误体系
├── datum/              # 大地坐标 <-> ECEF 地心直角坐标、3/7 参数 Helmert 精确可逆转换
├── parser/             # PROJ 字符串词法/参数解析器、度分秒 DMS 解析与格式化
├── registry/           # 448 个规则化 EPSG 坐标系注册表、元数据目录搜索与位置推荐
├── projections/        # 21 种地图投影正反算 (basic / tmerc / conic / azimuthal / extended / pseudocyl)
├── distortion/         # Tissot 指示椭圆采样、尺度/面积/角度变形因子与子午线收敛角
├── pipeline/           # PROJ 6+ `+proj=pipeline +step ...` 可逆多步变换管线
├── wkt/                # 通用 WKT AST 与 WKT1 (.prj) / WKT2 (ISO 19162) / OGC PROJJSON 双向互转
├── geodesic/           # Vincenty 椭球测地线、恒向线、航线插值、测地等距圆、精确多边形面积与周长
├── topocentric/        # 三维站心 Observer (Geodetic <-> ECEF <-> ENU <-> NED <-> AER) 与通视判定
├── grid/               # MGRS、Google Plus Codes (OLC)、Geohash (含 8 邻域)、Maidenhead、XYZ/Quadkey
├── china/              # WGS84 <-> GCJ-02 <-> BD-09 亚毫米级迭代反算
├── geojson/            # RFC 7946 全 9 种几何类型重投影、Z 保留、bbox 更新与边加密
├── golden/             # 跨 21 投影、中国 34 省会、28 多国 EPSG 与航线/网格的黄金回归测试套件
├── web_api/            # `foreign_library` ESM 桥接包（导出 18 个面向浏览器/Node 的 JSON/数值接口）
├── cmd/demo/           # 命令行演示程序
├── web/                # 静态 WebGIS Studio（GitHub Pages 自动部署）
└── scripts/            # Natural Earth 底图提取、前端打包脚本与 Node.js 性能基准脚本
```

---

## 21 种支持投影矩阵

| 投影家族 | PROJ 标识 | 名称 | 核心几何性质 | 典型应用 |
| :--- | :--- | :--- | :--- | :--- |
| **方位 / 地球仪** | `ortho` | Orthographic（正射投影） | 透视半球 | 3D 太空地球仪可视化 |
| | `laea` | Lambert Azimuthal Equal-Area | 严格等面积 | 欧洲统计网格 (`EPSG:3035`)、极地 |
| | `stere` | Stereographic（立体投影） | 严格等角 | 南北极 UPS (`EPSG:3031/3413/32661`) |
| | `aeqd` | Azimuthal Equidistant（等距方位） | 中心等距等方位 | 航程圈、雷达与无线电覆盖图 |
| | `gnom` | Gnomonic（心射投影） | 大圆即直线 | 远洋最短大圆航线规划 |
| **伪圆柱全球** | `eqearth` | Equal Earth（现代等面积） | 椭球严格等面积 | 现代全球专题制图 (`EPSG:8857`) |
| | `robin` | Robinson（罗宾森投影） | 视觉折衷 | 国家地理经典世界地图 |
| | `moll` | Mollweide（摩尔魏特投影） | 严格等面积 | 全球气候、天文与生态分布 |
| | `eck4` | Eckert IV（埃克特四号） | 严格等面积 | 缓解极地挤压的全球专题图 |
| | `sinu` | Sinusoidal（正弦等面积） | 严格等面积 | NASA MODIS 卫星遥感产品网格 |
| | `vandg` | Van der Grinten I | 圆形折衷 | 经典圆形世界地图 |
| **圆锥工程** | `aea` | Albers Equal-Area Conic | 椭球严格等面积 | 中国全国统计、美国 CONUS (`EPSG:5070`) |
| | `lcc` | Lambert Conformal Conic | 椭球严格等角 | 航空图、法国 Lambert-93 (`EPSG:2154`) |
| | `eqdc` | Equidistant Conic | 经线与双标准纬线等距 | 中纬度带状区域图 |
| | `poly` | American Polyconic（多圆锥） | 中央经线零变形 | 传统大比例尺地形图 |
| **圆柱与分带** | `longlat` | Geographic Lon/Lat | 地理经纬度 | `EPSG:4326` / `EPSG:4490` |
| | `merc` / `webmerc` | Mercator / WebMercator | 严格等角 | `EPSG:3857` 互联网瓦片、`EPSG:3395` 航海图 |
| | `tmerc` / `utm` | Transverse Mercator (Karney 六阶) | 椭球严格等角 | 全球 UTM 120 带、中国 CGCS2000 3°/6° 带 |
| | `cea` | Cylindrical Equal-Area | 椭球严格等面积 | EASE-Grid 2.0 (`EPSG:6933`)、Behrmann / Gall-Peters |
| | `eqc` | Equirectangular (Plate Carrée) | 经线等距 | `EPSG:4087` 全球经纬栅格 |
| | `cass` | Cassini-Soldner（卡西尼） | 横轴等距 | 历史大比例尺国家测绘网格 |

---

## 快速开始

### 1. 环境检查、多端测试与运行示例

```bash
# 全目标（native / js / wasm-gc）类型检查
moon check --target all

# 在不同后端运行 211 项单元测试与黄金精度回归
moon test --target native
moon test --target js
moon test --target wasm-gc

# 运行命令行演示程序
moon run cmd/demo

# 构建 JS 桥接产物并运行 Node.js 10 万点性能基准
moon build --target js --release
node scripts/bench.mjs
```

如需在本地预览 WebGIS Studio：

```powershell
# Windows PowerShell（编译 web_api 并拷贝至 web/vendor/moonproj.js）
.\scripts\stage_web.ps1
python -m http.server 18080 --bind 127.0.0.1 -d web
# 浏览器打开 http://127.0.0.1:18080/
```

### 2. MoonBit 库调用示例

#### ① 5 种国际 CRS 标准互转 & 坐标转换

```moonbit
// 统一入口自动识别 EPSG / PROJ / WKT1 / WKT2 / PROJJSON
let cgcs = @moonproj.CRS::from_str("EPSG:4527")
let wkt1 = cgcs.to_wkt1()              // Shapefile .prj 兼容
let wkt2 = cgcs.to_wkt2()              // ISO 19162:2019
let pjson = cgcs.to_projjson(indent=2) // OGC PROJJSON

// 直接用 WKT2 或 PROJJSON 构建可复用转换器
let tf = @moonproj.Transformer::from_str("EPSG:4326", wkt2)
let xy = tf.forward(116.3974, 39.9093)
let back = tf.inverse(xy.x, xy.y)      // 往返精度 < 1e-11°
```

#### ② 448 个 EPSG 搜索、按经纬度推荐与 DMS 度分秒解析

```moonbit
let lon = @moonproj.parse_dms("116°23'50.64\"E")
let lat = @moonproj.parse_dms("39°54'33.48\"N")
let label = @moonproj.format_dms(lat, true, precision=2) // "39°54'33.48\"N"

let recs = @moonproj.recommend_epsg(lon, lat)   // 自动推荐 EPSG:4527 / 4548 / 32650 / 8857 ...
let hits = @moonproj.search_epsg("Hong Kong")   // 检索内置 448 个 EPSG（命中 EPSG:2326）
```

#### ③ PROJ 6+ 多步可逆管线（Pipeline）

```moonbit
let spec = "+proj=pipeline +step +proj=axisswap +order=2,1 +step +proj=unitconvert +xy_in=deg +xy_out=rad +step +proj=utm +zone=50 +datum=WGS84 +step +proj=affine +xoff=10.5 +yoff=-20.25"
let pipe = @pipeline.Pipeline::from_proj(spec)
let out = pipe.forward(@types.Coord3D::new(39.9093, 116.3974, 50.0))
let restored = pipe.inverse(out)
```

#### ④ 椭球测地线、恒向线、等距圆与精确多边形面积

```moonbit
let wgs = @types.Ellipsoid::wgs84()
// 北京 -> 纽约最短椭球测地航线 (11,010.38 km) vs 等方位恒向线 (14,414.51 km)
let geo = @geodesic.inverse_wgs84(116.3974, 39.9093, -73.9857, 40.7484)
let rhumb = @geodesic.rhumb_inverse(116.3974, 39.9093, -73.9857, 40.7484, wgs)

// 生成半径 2,500 km 的椭球等距测地圈并计算其真实椭球表面积
let ring = @geodesic.geodesic_circle(116.3974, 39.9093, 2_500_000.0, 72, wgs)
let area_m2 = @geodesic.polygon_area_m2(ring, wgs)
```

#### ⑤ Tissot 变形因子、三维站心、地理网格、中国偏移与 GeoJSON 重投影

```moonbit
// 1. 任意投影 Tissot 变形因子与子午线收敛角
let crs = @moonproj.CRS::from_epsg(3857)
let f = @distortion.compute_factors(crs.params, 116.3974, 60.0) // areal_scale ≈ 4.0

// 2. 三维站心 ENU / NED / AER 与地平线可视性（如地面站跟踪 550 km 近地卫星）
let obs = @topocentric.Observer::wgs84(116.3974, 39.9093, 50.0)
let aer = obs.geodetic_to_aer(118.0, 41.0, 550_000.0)
let visible = obs.is_above_horizon(118.0, 41.0, 550_000.0)

// 3. 全球空间网格 & 中国火星/百度坐标系亚毫米反算
let mgrs = @grid.mgrs_encode(116.3974, 39.9093, precision=5) // "50SMK4849417864"
let gh = @grid.geohash_encode(116.3974, 39.9093, precision=7)
let neighbors = @grid.geohash_neighbors(gh)
let gcj = @china.wgs84_to_gcj02(116.3974, 39.9093)
let wgs_back = @china.gcj02_to_wgs84(gcj.x, gcj.y)

// 4. RFC 7946 GeoJSON 重投影（带 1.0° 边加密防圆锥曲边失真）
let tf = @moonproj.Transformer::from_str("EPSG:4326", "+proj=aea +lat_1=25 +lat_2=47 +lon_0=105 +ellps=GRS80 +units=m")
let projected_gj = @geojson.reproject_geojson(raw_geojson_str, tf, max_segment_len=1.0)
```

---

## 精度与性能基准

### 数值精度摘要

完整校验矩阵与基准点误差明细见 **[docs/ACCURACY.md](docs/ACCURACY.md)**：

- **平面投影精度**：核心投影（WebMercator、World Mercator、Karney UTM / CGCS2000、Albers、LCC、Equal Earth 等）与官方 `PROJ` 对标误差 **`< 0.01 mm`**。
- **可逆闭环精度**：21 种投影、3/7 参数 Helmert、PROJ Pipeline 与中国 GCJ-02/BD-09 反算往返误差均达 **`10⁻¹⁰° ~ 10⁻¹⁴°`** 级。
- **面积守恒验证**：使用 Natural Earth 1:110m 中国完整轮廓经 `China Albers` 重投影后，平面面积与 WGS84 椭球真实面积偏差仅 **`-0.0043%`**（同期 `EPSG:3857` 虚高 **`+59.02%`**）。

### 单线程性能实测（JS ESM 产物 · 100,000 点/投影）

以下为通过 `node scripts/bench.mjs` 在本机 Node.js 单线程直接调用纯 MoonBit 编译产物 `_build/js/release/build/web_api/web_api.js` 的实测结果（也可在 [WebGIS Studio 性能跑分页](https://puguo2005-ux.github.io/moonproj/) 实时运行本机浏览器测试）：

| 投影算法 | 100,000 点耗时 | 单线程吞吐量 |
| :--- | ---: | ---: |
| WebMercator (`EPSG:3857`) | `8.27 ms` | **12,085,176 pts/s** |
| Equal Earth 椭球等面积 (`EPSG:8857`) | `11.22 ms` | **8,910,274 pts/s** |
| CONUS Albers 椭球圆锥 (`EPSG:5070`) | `40.19 ms` | **2,488,478 pts/s** |
| Karney 六阶 UTM 50N (`EPSG:32650`) | `78.02 ms` | **1,281,652 pts/s** |
| CGCS2000 3° 高斯-克吕格 (`EPSG:4527`) | `92.08 ms` | **1,086,068 pts/s** |

---

## 参考项目、数据来源与开源协议

本项目为面向 **MoonBit Hackathon 2026** 的纯 MoonBit 原创架构实现。在数学公式推导、参数约定、测试对标与可视化底图方面参考或使用了以下开源规范、文献与公有领域数据：

- **OSGeo / PROJ** ([https://github.com/OSGeo/PROJ](https://github.com/OSGeo/PROJ), MIT License)：参考 PROJ 字符串语法、`+towgs84` 七参数约定、`+proj=pipeline` 管线语义、Robinson 插值表与黄金验证向量对标。
- **proj4js** ([https://github.com/proj4js/proj4js](https://github.com/proj4js/proj4js), MIT License)：参考常用投影家族组织与前端调用形态。
- **Natural Earth 1:110m Cultural Vectors** ([https://github.com/nvkelso/natural-earth-vector](https://github.com/nvkelso/natural-earth-vector), Public Domain / CC0)：用于 WebGIS Studio 交互底图展示（177 国简化轮廓及中英文国名元数据）。
- **核心算法文献**：
  - John P. Snyder, *Map Projections — A Working Manual* (USGS Professional Paper 1395, 1987).
  - Charles F. F. Karney, *Transverse Mercator with an accuracy of a few nanometers*, Journal of Geodesy (2011).
  - Thaddeus Vincenty, *Direct and Inverse Solutions of Geodesics on the Ellipsoid with Application of Nested Equations*, Survey Review (1975).
  - Bojan Šavrič, Tom Patterson & Bernhard Jenny, *The Equal Earth map projection*, IJGIS (2019).

本项目采用 **Apache-2.0 License** 开源，详见 [LICENSE](LICENSE)。
