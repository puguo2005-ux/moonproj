# moonproj

[![MoonBit CI](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml/badge.svg)](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml)
[![Deploy WebGIS Studio](https://github.com/puguo2005-ux/moonproj/actions/workflows/pages.yml/badge.svg)](https://github.com/puguo2005-ux/moonproj/actions/workflows/pages.yml)
![Targets](https://img.shields.io/badge/targets-native%20%7C%20js%20%7C%20wasm--gc-0ea5e9)
![Tests](https://img.shields.io/badge/tests-216%20passing-10b981)
![License](https://img.shields.io/badge/license-Apache--2.0-6366f1)

**纯 MoonBit 实现的零依赖坐标系（CRS）、大地测量、矢量格式与地图投影引擎**——超过 **14,000 行纯 `.mbt` 源码**，零 FFI 原生编译至 `native`、`js`（ESM）与 `wasm-gc` 三端。

> 🌐 **在线交互工作站（WebGIS Studio）**：[https://puguo2005-ux.github.io/moonproj/](https://puguo2005-ux.github.io/moonproj/)  
> 3D 太空地球仪、21 种投影 60 FPS 逐顶点形变、1:50m 全球 225 国变形热力图、27 投影测地航线规划、纯 MoonBit GPX/KML/二进制 Shapefile（`.shp + .prj`）矢量工作室，以及 **Wasm-GC vs JS ESM 同台实时性能竞速**，全部由纯 MoonBit 编译产物在浏览器本地运行，零后端依赖。

---

## 核心特性

- **零外部依赖 · 纯 MoonBit 三端运行**：不绑定 C/C++ `PROJ` 动态库，一套源码原生编译到 `native`、`js` (ESM) 与 **零导入 `wasm-gc`（仅 277 KB）**，三端检查 `0 warning`，**216 项自动化测试全部通过**。
- **21 种专业地图投影**：完整覆盖方位/3D 地球仪、伪圆柱全球专题、圆锥工程投影与圆柱分带四大几何家族，含 **Karney (2011) 六阶 Krüger 级数**横轴墨卡托（UTM / 高斯-克吕格，亚毫米精度）与 O(1) 无挂死边界保护。
- **448 个内置 EPSG 坐标系 + 智能检索与推荐**：内置 WGS84、WebMercator、全球 120 带 UTM、中国 **CGCS2000**（3°/6° 全分带）、北京 54、西安 80、NAD83、ETRS89、日本 JGD2000/2011、澳洲 GDA94/2020、巴西 SIRGAS 2000、英/法/荷/加/韩/新/港澳台以及南北极 UPS 坐标系，支持关键字搜索与按经纬度自动推荐。
- **5 种国际 CRS 标准无缝互通**：同一入口 `CRS::from_str` 自动识别并双向互转 **EPSG 代码**、**PROJ 字符串**、**OGC WKT1 (`.prj`)**、**ISO 19162:2019 WKT2** 与 **OGC PROJJSON**。
- **纯 MoonBit 多格式矢量引擎（`formats/`）**：零依赖原生读写 **GPX 1.0/1.1**、**OGC KML 2.2**、**ESRI Shapefile 二进制 `.shp` + WKT1 `.prj`**（支持大端头校验、小端 IEEE-754、多部件 `parts[]` 与 Z/M 变体），以及 **RFC 7946 GeoJSON 全 9 类几何重投影**（含边加密与面积失真审计），支持一键批量 CRS 重投影、中国 GCJ-02/BD-09 轨迹纠偏与椭球里程/面积/累计爬升统计。
- **PROJ 6+ 可逆多步管线**：支持 `+proj=pipeline +step ...` 任意组合投影、三维地心 `cart`、7 参数 `helmert`（Position Vector / Coordinate Frame）、`unitconvert`、`axisswap` 与 `affine` 的正向与逆向变换。
- **完整大地测量与变形分析内核**：
  - **Tissot 指示椭圆与全球批量变形热力图**（`distortion`）：对任意投影任意点求取经纬线尺度 $(h, k)$、面积缩放比 $s$、最大角度变形 $\omega$ 与子午线收敛角 $\gamma$；支持零 JSON 扁平批量接口亚毫秒级计算全球 225 国变形分布。
  - **椭球测地线与恒向线**（`geodesic`）：Vincenty 椭球正反算（含对跖点回退）、恒向线（Loxodrome）、测地等距圆、多段折线里程与精确椭球多边形面积/周长。
  - **三维站心坐标系**（`topocentric`）：`Geodetic ↔ ECEF ↔ ENU ↔ NED ↔ AER` 转换与地球曲率地平线通视判定。
- **5 种全球空间网格 & 中国偏移坐标系**：**MGRS**（含挪威/斯瓦尔巴例外带）、**Google Plus Codes (OLC)**、**Geohash**（含 8 邻域九宫格）、**Maidenhead**、**Web 瓦片 XYZ / Bing Quadkey**、度分秒 **DMS 解析/格式化**，以及 **WGS84 ↔ GCJ-02 ↔ BD-09**（不动点迭代反算误差 `< 1e-10°`）。

---

## 在线 WebGIS Studio（5 大全视口交互工作站）

访问 [https://puguo2005-ux.github.io/moonproj/](https://puguo2005-ux.github.io/moonproj/) 体验全视口自适应、零后端 WebGIS 工作站：

| 标签页 | 核心功能 |
| :--- | :--- |
| **🌍 3D 地球仪** | 全屏无边框太空地球仪主展示台：Natural Earth **1:50m 全球 225 国（915 多边形 / 26,284 顶点）**、Fresnel 大气光晕、惯性球面旋转、`flyTo` 航拍飞行（中国/欧洲/美洲/北极/南极）、滚轮阻尼缩放、实时探测国土椭球面积与 2× 高清海报导出 |
| **🗺️ 21 投影实验室** | 可折叠参数栏全屏画布 + **🔥 全球 225 国变形热力图**（面积变形 `\|log₂(s)\|` / 角变形 `ω`）+ **✨ 60 FPS 逐顶点平滑形变 Morphing**（覆盖全部 16 种 2D/圆锥/横轴投影与 5 种方位投影，跨家族零闪烁淡变）+ **⚖️ 左右双投影同屏对比** + **📏 交互式测地测距/圈地测面** + Tissot 椭圆与 2,500 km 椭球等距圈 |
| **✈️ 航线 & 矢量格式** | 三段式工作室：① **全视口 27 投影测地航线规划**（支持 6 种航线专属视角 + 全部 21 种投影 60 FPS Morphing 切换、点击选点与巡航对比）；② **纯 MoonBit GPX / KML / 二进制 Shapefile（`.shp + .prj`）矢量工作室**（支持多文件拖入、火星纠偏前后虚实轨迹对比、1:50m 海岸线底图、海拔剖面图与双向导出）；③ **GeoJSON 重投影与面积失真审计** |
| **🧭 工程工作台** | 四段式工程工具集：① 单点/DMS 坐标转换 + 448 EPSG 实时搜索推荐 + WKT1/WKT2/PROJJSON 一键生成；② 5 种全球空间网格（含 Geohash 九宫格漫游）与火星/百度纠偏实测；③ 三维站心 ENU/NED/AER 与 PROJ Pipeline 编辑器；④ 零 JSON 扁平批量 CSV 极速转换 |
| **⚡ 性能跑分** | **Wasm-GC vs JS ESM 双后端同台实时竞速**：实时运行 8 项跨家族 10 万点压测，展示编译产物体积对比、**Bit-Exact IEEE-754 逐位一致校验**，以及持久化柱形平滑伸缩、上次跑分参照标线与涨跌徽章 |

---

## 模块架构

```text
moonproj/
├── moonproj.mbt        # 顶层统一入口：CRS (5 种格式)、Transformer、批量转换、DMS 与 EPSG 检索
├── types/              # Coord2D/3D、Ellipsoid 椭球体、Datum 基准面、ProjError 错误体系
├── datum/              # 大地坐标 <-> ECEF 地心直角坐标、3/7 参数 Helmert 精确可逆转换
├── parser/             # PROJ 字符串词法/参数解析器、度分秒 DMS 解析与格式化
├── registry/           # 448 个规则化 EPSG 坐标系注册表、元数据目录搜索与位置推荐
├── projections/        # 21 种地图投影正反算 + O(1) 角度归一防挂死与压力模糊测试
├── distortion/         # Tissot 指示椭圆采样、尺度/面积/角度变形因子与子午线收敛角
├── pipeline/           # PROJ 6+ `+proj=pipeline +step ...` 可逆多步变换管线
├── wkt/                # 通用 WKT AST 与 WKT1 (.prj) / WKT2 (ISO 19162) / OGC PROJJSON 双向互转
├── geodesic/           # Vincenty 椭球测地线、恒向线、航线插值、测地等距圆、精确多边形面积与周长
├── topocentric/        # 三维站心 Observer (Geodetic <-> ECEF <-> ENU <-> NED <-> AER) 与通视判定
├── grid/               # MGRS、Google Plus Codes (OLC)、Geohash (含 8 邻域)、Maidenhead、XYZ/Quadkey
├── china/              # WGS84 <-> GCJ-02 <-> BD-09 亚毫米级迭代反算
├── geojson/            # RFC 7946 全 9 种几何类型重投影、Z 保留、bbox 更新与边加密
├── formats/            # 纯 MoonBit GPX 1.1、OGC KML 2.2、ESRI Shapefile 二进制 .shp + .prj 读写
├── golden/             # 跨 21 投影、中国 34 省会、28 多国 EPSG 与航线/网格的黄金回归测试套件
├── web_api/            # `foreign_library` 双后端桥接包（同时编译至 JS ESM 与零导入 Wasm-GC）
├── cmd/demo/           # 全功能 8 模块命令行演示程序
├── web/                # 静态 WebGIS Studio（Natural Earth 1:50m，GitHub Pages 自动部署）
└── scripts/            # Natural Earth 1:50m 提取、双后端打包脚本与 Node.js 性能基准脚本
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
# 全目标（native / js / wasm-gc）类型检查（0 warning）
moon check --target all

# 在不同后端运行 216 项单元测试与黄金精度回归
moon test --target native
moon test --target js
moon test --target wasm-gc

# 运行全功能 8 模块命令行演示程序（支持 native / js / wasm-gc）
moon run cmd/demo --target js

# 构建 JS ESM 与 Wasm-GC 双产物并运行 Node.js 性能基准
moon build --target js --release
moon build --target wasm-gc --release
node scripts/bench.mjs
```

如需在本地预览 WebGIS Studio：

```powershell
# Windows PowerShell（编译 JS ESM 与 Wasm-GC 并拷贝至 web/vendor/）
.\scripts\stage_web.ps1
python -m http.server 18080 --bind 127.0.0.1 -d web
# 浏览器打开 http://127.0.0.1:18080/
```

### 2. MoonBit 库调用示例

#### ① 5 种国际 CRS 标准互转 & 坐标转换

```moonbit
let cgcs = @moonproj.CRS::from_str("EPSG:4527")
let wkt1 = cgcs.to_wkt1()              // Shapefile .prj 兼容
let wkt2 = cgcs.to_wkt2()              // ISO 19162:2019
let pjson = cgcs.to_projjson(indent=2) // OGC PROJJSON

let tf = @moonproj.Transformer::from_str("EPSG:4326", wkt2)
let xy = tf.forward(116.3974, 39.9093)
let back = tf.inverse(xy.x, xy.y)      // 往返精度 < 1e-11°
```

#### ② 纯 MoonBit GPX / KML / 二进制 Shapefile（`.shp + .prj`）解析、纠偏与重投影

```moonbit
// 1. 解析高德导出的 GCJ-02 GPX 轨迹，一键纠偏至 WGS84 并统计椭球里程与爬升
let gpx = @formats.parse_gpx(gpx_xml).apply_china_transform("gcj02_to_wgs84")
let stats = gpx.stats()
let clean_geojson = gpx.to_geojson_string()

// 2. 读取 ESRI 二进制 Shapefile (.shp) 并自动识别配套 .prj (WKT1) 重投影回 WGS84
let shp = @formats.parse_shapefile(shp_bytes, prj_wkt=prj_text)
let wgs = shp.transform(shp.crs_hint, "EPSG:4326")
let out_kml = wgs.to_kml_string()
```

#### ③ 448 个 EPSG 搜索、按经纬度推荐与 DMS 度分秒解析

```moonbit
let lon = @moonproj.parse_dms("116°23'50.64\"E")
let lat = @moonproj.parse_dms("39°54'33.48\"N")
let label = @moonproj.format_dms(lat, true, precision=2) // "39°54'33.48\"N"

let recs = @moonproj.recommend_epsg(lon, lat)   // 自动推荐 EPSG:4527 / 4548 / 32650 / 8857 ...
let hits = @moonproj.search_epsg("Hong Kong")   // 检索内置 448 个 EPSG（命中 EPSG:2326）
```

#### ④ PROJ 6+ 多步可逆管线、测地线、Tissot 变形、三维站心、空间网格与 GeoJSON

```moonbit
// PROJ 6+ 多步可逆管线
let pipe = @pipeline.Pipeline::from_proj(
  "+proj=pipeline +step +proj=axisswap +order=2,1 +step +proj=unitconvert +xy_in=deg +xy_out=rad +step +proj=utm +zone=50 +datum=WGS84",
)
let out = pipe.forward(@types.Coord3D::new(39.9093, 116.3974, 50.0))

// 椭球测地线 vs 恒向线 & 2,500 km 椭球等距圆精确面积
let wgs = @types.Ellipsoid::wgs84()
let geo = @geodesic.inverse_wgs84(116.3974, 39.9093, -73.9857, 40.7484)
let ring = @geodesic.geodesic_circle(116.3974, 39.9093, 2_500_000.0, 72, wgs)
let area_km2 = @geodesic.polygon_area_m2(ring, wgs) / 1.0e6

// Tissot 变形因子、3D 站心通视、MGRS/Geohash 网格与 GeoJSON 重投影
let f = @distortion.compute_factors(@moonproj.CRS::from_epsg(3857).params, 116.3974, 60.0)
let aer = @topocentric.Observer::wgs84(116.3974, 39.9093, 50.0).geodetic_to_aer(118.0, 41.0, 550_000.0)
let mgrs = @grid.mgrs_encode(116.3974, 39.9093, precision=5) // "50SMK4849417864"
let tf = @moonproj.Transformer::from_str("EPSG:4326", "+proj=aea +lat_1=25 +lat_2=47 +lon_0=105 +ellps=GRS80 +units=m")
let projected_gj = @geojson.reproject_geojson(raw_geojson_str, tf, max_segment_len=1.0)
```

---

## 精度与双后端性能基准

### 数值精度摘要

完整校验矩阵与基准点误差明细见 **[docs/ACCURACY.md](docs/ACCURACY.md)**，版本演进见 **[CHANGELOG.md](CHANGELOG.md)**：

- **平面投影精度**：核心投影（WebMercator、World Mercator、Karney UTM / CGCS2000、Albers、LCC、Equal Earth 等）与官方 `PROJ` 对标误差 **`< 0.01 mm`**。
- **可逆闭环精度**：21 种投影、3/7 参数 Helmert、PROJ Pipeline 与中国 GCJ-02/BD-09 反算往返误差均达 **`10⁻¹⁰° ~ 10⁻¹⁴°`** 级。
- **双后端 IEEE-754 逐位一致**：同一套 MoonBit 源码编译出的 JS ESM 与 Wasm-GC 在 8 项 10 万点基准测试中累加校验和差值均为 **`0.00e+0`（8/8 Bit-Exact ✓）**。

### 浏览器端 Wasm-GC vs JS ESM 双后端实测（100,000 点 / 投影 · Chrome 单线程）

| 指标 / 投影算法 | Wasm-GC (`277 KB` · 零导入) | JS ESM (`1,018 KB`) | Wasm-GC 优势 |
| :--- | ---: | ---: | ---: |
| **编译产物体积** | **277 KB**（加载 `11 ms`） | 1,018 KB | **体积缩小 73%** |
| **8 项累计总耗时（80 万点）** | **169.4 ms** | 269.8 ms | **综合提速 1.59×** |
| Robinson 折衷伪圆柱 (`+proj=robin`) | **21.74M pts/s** (`4.6 ms`) | 16.39M pts/s (`6.1 ms`) | **1.33× 快** |
| 3D Orthographic 地球仪 (`+proj=ortho`) | **18.52M pts/s** (`5.4 ms`) | 11.90M pts/s (`8.4 ms`) | **1.56× 快** |
| WebMercator (`EPSG:3857`) | **15.87M pts/s** (`6.3 ms`) | 12.05M pts/s (`8.3 ms`) | **1.32× 快** |
| Equal Earth 等面积 (`EPSG:8857`) | **12.50M pts/s** (`8.0 ms`) | 9.01M pts/s (`11.1 ms`) | **1.39× 快** |
| CONUS Albers 圆锥 (`EPSG:5070`) | **4.15M pts/s** (`24.1 ms`) | 2.77M pts/s (`36.1 ms`) | **1.50× 快** |
| Europe LAEA 方位 (`EPSG:3035`) | **3.72M pts/s** (`26.9 ms`) | 2.46M pts/s (`40.6 ms`) | **1.51× 快** |
| Karney 六阶 UTM 50N (`EPSG:32650`) | **2.56M pts/s** (`39.0 ms`) | 1.52M pts/s (`65.9 ms`) | **1.69× 快** |
| CGCS2000 3° 高斯-克吕格 (`EPSG:4527`) | **1.81M pts/s** (`55.1 ms`) | 1.07M pts/s (`93.3 ms`) | **1.69× 快** |

*(可在 [WebGIS Studio ⚡ 性能跑分](https://puguo2005-ux.github.io/moonproj/) 随时在当前设备实时复现双后端竞速。)*

---

## 参考项目、数据来源与开源协议

本项目为面向 **MoonBit Hackathon 2026** 的纯 MoonBit 原创架构实现。在数学公式推导、参数约定、测试对标与可视化底图方面参考或使用了以下开源规范、文献与公有领域数据：

- **OSGeo / PROJ** ([https://github.com/OSGeo/PROJ](https://github.com/OSGeo/PROJ), MIT License)：参考 PROJ 字符串语法、`+towgs84` 七参数约定、`+proj=pipeline` 管线语义、Robinson 插值表与黄金验证向量对标。
- **proj4js** ([https://github.com/proj4js/proj4js](https://github.com/proj4js/proj4js), MIT License)：参考常用投影家族组织与前端调用形态。
- **Natural Earth 1:50m Cultural Vectors** ([https://github.com/nvkelso/natural-earth-vector](https://github.com/nvkelso/natural-earth-vector), Public Domain / CC0)：用于 WebGIS Studio 交互底图展示（全球 225 国/地区 915 多边形轮廓与中英文国名元数据）。
- **核心算法文献**：
  - John P. Snyder, *Map Projections — A Working Manual* (USGS Professional Paper 1395, 1987).
  - Charles F. F. Karney, *Transverse Mercator with an accuracy of a few nanometers*, Journal of Geodesy (2011).
  - Thaddeus Vincenty, *Direct and Inverse Solutions of Geodesics on the Ellipsoid with Application of Nested Equations*, Survey Review (1975).
  - Bojan Šavrič, Tom Patterson & Bernhard Jenny, *The Equal Earth map projection*, IJGIS (2019).

本项目采用 **Apache-2.0 License** 开源，详见 [LICENSE](LICENSE)。
