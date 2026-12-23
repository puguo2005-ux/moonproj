# moonproj 精度与测试验证报告 (Accuracy & Verification Report)

本项目所有数值算法均在 `native`、`js` 与 `wasm-gc` 三端通过持续集成（GitHub Actions）自动校验，不依赖任何 C/C++ FFI。

## 1. 验证规模汇总

| 测试模块 | 覆盖内容 | 精度指标 |
| :--- | :--- | :--- |
| `types/` & `datum/` | 椭球参数、ECEF 互转、3/7 参数 Helmert（含南北极点） | 往返误差 `< 1e-10°` / `< 1e-8 m` |
| `parser/` & `wkt/` | PROJ string、度分秒 `DMS`、WKT1 (`.prj`)、WKT2 (ISO 19162)、PROJJSON | 跨格式转换坐标一致 `< 1e-5 m` |
| `registry/` | 448 个全球/多国 EPSG 注册表 + 目录搜索与按经纬度推荐（WGS84、UTM 120 带、CGCS2000/北京54/西安80、欧美日澳等） | 与官方 EPSG 规则完全一致 |
| `projections/` | 21 种地图投影（含 Karney 2011 六阶 Krüger `tmerc`/`utm`、椭球 `eqearth`、`laea`、`stere` 等） | 平面精度 `< 1e-4 m`，往返 `< 1e-9°`（`tmerc` 偏离中央经线 45° 内 `< 1e-11°`） |
| `distortion/` | 任意投影 Tissot 指示椭圆、尺度/面积变形与子午线收敛角 | 等角投影角变形 `< 0.001°`，等面积投影面积比 `1.0000 ± 1e-4` |
| `pipeline/` | PROJ 6+ `+proj=pipeline +step ...` 多步可逆管线（含 `cart`/`helmert`/`axisswap`/`affine`） | 3D 全管线正反算误差 `< 1e-5 m` |
| `geodesic/` | Vincenty 椭球测地线、恒向线、等距圆与等面积纬度精确多边形面积 | 跨极地万公里航线精度 `< 1 mm`，WGS84 八分球面积精确至 16 位有效数字 |
| `topocentric/` | 三维站心 `Geodetic ↔ ECEF ↔ ENU ↔ NED ↔ AER` 与地平线可视性 | 往返精度 `< 1e-6 m` / `< 1e-10°` |
| `grid/` | MGRS（含挪威/斯瓦尔巴特殊带）、Plus Codes (OLC)、Geohash（含 8 邻域）、Maidenhead、XYZ/Quadkey | 编解码对齐 NGA / Google OLC 规范（北京天安门 `50SMK4849417864` / `OM89ev` / `wx4g0...`） |
| `china/` | WGS84 ↔ GCJ-02 ↔ BD-09（不动点迭代反算） | 往返精度 `< 1e-10°`（亚毫米级） |
| `geojson/` | RFC 7946 全 9 种类型重投影、Z 坐标保留、bbox 更新与边加密 | 往返精度 `< 1e-9°` |
| `golden/` & `web_api/` | 全 21 种投影矩阵 + 中国 34 省会/特别行政区全链路 + 28 个多国 EPSG 四格式等价 + 全球航线/网格与 Web 桥接回归 | **全项目 211 项独立测试全绿通过** |

## 2. 代表性基准校验点（北京天安门 `116.3974°E, 39.9093°N`）

| 目标坐标系 / 算法 | `moonproj` 输出 | 对标参考基准 | 误差 |
| :--- | :--- | :--- | :--- |
| `EPSG:3857` (WebMercator) | `(12957299.2977, 4852770.7432)` | PROJ `EPSG:3857` | `< 0.01 mm` |
| `EPSG:3395` (World Mercator) | `(12957299.2977, 4825351.8172)` | PROJ `EPSG:3395` | `< 0.01 mm` |
| `EPSG:32650` (UTM 50N) | `(448494.0839, 4417864.2607)` | Karney / PROJ `etmerc` | `< 0.01 mm` |
| `EPSG:4527` (CGCS2000 3° Z39) | `(39448473.4733, 4419632.1134)` | PROJ `EPSG:4527` | `< 0.01 mm` |
| China Albers (`+proj=aea`) | `(956101.6926, 4344558.2856)` | Snyder / PROJ `aea` | `< 0.01 mm` |
| China LCC (`+proj=lcc`) | `(956437.5062, 4654737.6553)` | Snyder / PROJ `lcc` | `< 0.01 mm` |
| 测地线 北京 → 纽约 | `11,010,381.462 m` | Vincenty / GeographicLib | `< 1 mm` |
| MGRS 1m 网格 | `50SMK4849417864` | NGA MGRS | 精确一致 |
| Maidenhead 网格 | `OM89ev` | IARU Maidenhead | 精确一致 |

## 3. 复现命令

```bash
moon check --target all
moon test --target native
moon test --target js
moon test --target wasm-gc
```
