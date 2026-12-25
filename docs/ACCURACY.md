# moonproj 精度与验证报告 (Accuracy & Verification Report)

本项目核心制图引擎全部采用纯 MoonBit 实现（零 C/C++ FFI），通过 GitHub Actions 在 `native`、`js` 与 `wasm-gc` 三端持续校验。

> **生态边界说明**：工程 CRS 解析（EPSG / WKT / PROJ）与基准面变换由真实依赖 `wuhaiting321/mooncrs@0.1.0` 承担，椭球测地线/恒向线/面积与中国偏移由真实依赖 `ChrisTu117/moongeodesy@0.2.5` 承担；本报告聚焦 `moonproj` 自身制图内核与跨库协同管线的精度和验证结果。

---

## 1. 模块验证覆盖矩阵

| 模块 | 核心覆盖内容 | 验证精度 / 不变量 |
| :--- | :--- | :--- |
| `types/` | `Vec3` 单位球向量、`BBox`、`ProjParams`、`CartoFeature`、`wrap_lon_deg/rad`、`great_circle_midpoint` | O(1) 经度归一无死循环，大圆中点保持单位球归一化 |
| `rotation/` | `Rotation3D` 3 轴欧拉旋转（yaw λ / pitch φ / roll γ）的经纬度与 `Vec3` 正反算 | 8 组任意 3 轴斜轴正交往返 `< 1e-11`（单位球范数偏差 `< 1e-12`） |
| `clip/` | 球面小圆地平线裁剪+圆弧缝合、反子午线 ±180° 劈裂+南极极冠闭合、Goode 6 瓣切口裁剪、**带孔洞球面多边形（`SphericalPolygon`）绕向归一与内外环裁剪**、2D 视口裁剪 | 球面八分球体解析面积精确至 `π/2 sr (< 1e-12)`；反绕外环/孔洞自动修复；南非含莱索托孔洞与跨 ±180° 带孔多边形裁剪不丢洞 |
| `resample/` | 递归球面大圆中点自适应重采样 + 经纬网/球面外框/Goode 6 瓣轮廓生成 | 直线保持 2 顶点，高纬弯曲纬线按容差自动细分加密 |
| `projections/` | **29 种制图投影**（含 18+ 工程 CRS 库未覆盖的全球专题/折中/海洋/中断投影：`spilhaus`、`natearth2`、`wintri`、`natearth`、`goode`、`eqearth`、`kav7`、`hammer`、`aitoff`、`robin`、`moll`、`eck4`、`sinu`、`vandg`、`ortho`、`gnom` 等）+ 3 轴旋转 `CartoProjection` | 29 种投影正反算闭环；`spilhaus` 球面严格等角 `ω < 0.002°`（WGS84 扁率本底 `0.3849°`）；`natearth2` 对拍 `d3-geo-projection@4.0.1` 残差 `9.3e-10 m`；`NaN/Inf` 与 Goode 大洋切口反算严格报错 |
| `distortion/` | 3 轴旋转 Tissot 畸变椭圆 + Airy-Kavrayskiy 区域积分 + **Auto-Cartographer 多边形掩膜积分与斜轴/圆锥参数自动寻优**（`optimize_projection_for_polygon`） | 等角投影 `ω < 0.05°`；日本 NE-SW 斜带多边形上自动寻优斜轴 Mercator 将 AK-RMS 从 `0.2398` 降至 `0.0024`（**-99.0%**） |
| `render/` | 无头纯 MoonBit SVG 矢量地图编译器（`DarkOcean` / `ClassicAtlas` / `Blueprint` 三主题、海洋/六瓣底图、经纬网、Tissot 层）+ 扁平坐标平滑形变插值 | 零 DOM/FFI 输出合法 `<svg>` 文档；XML 特殊字符 `& < > "` 严格转义；过滤 `NaN/Inf` |
| `interop/` | 复用 `wuhaiting321/mooncrs@0.1.0` (`transform_report`) 与 `ChrisTu117/moongeodesy@0.2.5` (`Geodesic` / `Rhumb` / `polygon_area` / `cn`) | `EPSG:4326 ↔ EPSG:3857/32650` 报告完整；非法 EPSG 正确抛错；北京→纽约测地线/恒向线及 GCJ-02 往返误差 `< 1e-5°` |
| `web_api/` | JS ESM & 零导入 Wasm-GC `foreign_library`（`FixedArray[Double]` 零 JSON 扁平投影、零 JSON `batch_distortion_flat`、SVG 编译、5 项双后端基准） | 浏览器实测 Wasm-GC 与 JS ESM 5 项基准校验和 **IEEE-754 Bit-Exact 一致** |

---

## 2. 代表性实测输出（`moon run cmd/demo --target js`）

### 2.1 北京天安门 (`116.3974°E, 39.9093°N`) 专题与 3 轴斜轴投影

| 投影配置 | 平面坐标 `(x, y)` (m) | 面积缩放比 `s` | 最大角变形 `ω` |
| :--- | :--- | :--- | :--- |
| `Winkel Tripel`（3 轴斜轴 `lon_0=105°, lat_0=15°, gamma=20°`） | `(-16486, 2986420)` | `0.876×` | `7.76°` |
| `Natural Earth`（`lon_0=105°`） | `(1019452, 4491136)` | `1.055×` | `3.05°` |
| `Interrupted Goode Homolosine`（6 瓣中断，`lon_0=0°`） | `(10716959, 4442683)` | `1.001×` | `51.72°` |
| `Hammer`（等面积，`lon_0=105°`） | `(1034776, 4358091)` | `1.001×` | `8.71°` |
| `Kavrayskiy VII`（`lon_0=105°`） | `(1014520, 4442683)` | `1.044×` | `3.09°` |
| `Equal Earth`（`lon_0=105°`） | `(969041, 4910896)` | `1.000×` | `3.17°` |

### 2.2 中国区域 (`73°E..135°E, 18°N..54°N`) Airy-Kavrayskiy 自动选型 Top 5

| 排名 | 投影 | 综合评分 | Airy-Kavrayskiy RMS | 区域最大角变形 |
| :--- | :--- | :--- | :--- | :--- |
| `#1` | Equidistant Conic (`eqdc`) | `98.1 / 100` | `0.0124` | `1.53°` |
| `#2` | Lambert Azimuthal EA (`laea`) | `97.9 / 100` | `0.0139` | `2.95°` |
| `#3` | Azimuthal Equidistant (`aeqd`) | `97.8 / 100` | `0.0142` | `2.10°` |
| `#4` | Lambert Conformal Conic (`lcc`) | `97.4 / 100` | `0.0170` | `0.00°` |
| `#5` | Albers Equal Area (`aea`) | `97.2 / 100` | `0.0183` | `3.33°` |

---

## 3. 外部独立权威基线差分对拍（`d3-geo@3.1.2` + `d3-geo-projection@4.0.1` + USGS Snyder 1395）

以下黄金测试向量由真实上游 `d3-geo@3.1.2`、`d3-geo-projection@4.0.1`（`scale(6378137).translate([0, 0])`）与 USGS Professional Paper 1395（Snyder 1987）独立生成，并固化在 [projections/golden_d3_snyder_test.mbt](../projections/golden_d3_snyder_test.mbt)、[rotation/golden_d3_test.mbt](../rotation/golden_d3_test.mbt) 与 [render/golden_topology_svg_test.mbt](../render/golden_topology_svg_test.mbt) 中随三端 CI 持续回归：

| 校验项 | 外部权威基线 | 实测最大残差 | 备注 |
| :--- | :--- | :--- | :--- |
| `Winkel Tripel` (`wintri`) 6 城 | `d3-geo-projection@4.0.1::geoWinkel3` | `9.3 × 10⁻¹⁰ m`（亚纳米） | 严格一致 |
| `Natural Earth` (`natearth`) & `Natural Earth II` (`natearth2`) | `d3-geo@3.1.2` & `d3-geo-projection@4.0.1` | `1.9 × 10⁻⁹ m` / `9.3 × 10⁻¹⁰ m`（亚纳米） | 严格一致（`natearth2` 北京/悉尼误差 `0.00 m`） |
| `Interrupted Goode Homolosine` (`goode`) 6 瓣 8 城 | `d3-geo-projection@4.0.1::geoInterruptedHomolosine` | `8.6 × 10⁻⁹ m`（纳米级） | 覆盖全部 6 瓣 + 正弦/摩尔魏特拼接带 |
| `Kavrayskiy VII` / `Hammer` / `Aitoff` | `d3-geo-projection@4.0.1` | `< 1.9 × 10⁻⁹ m`（纳米级） | 严格一致 |
| `Mollweide` / `Sinusoidal` / `Equal Earth`（球面模式） | `d3-geo@3.1.2` & `d3-geo-projection@4.0.1` | `< 1.0 × 10⁻⁵ m` | 注：默认 WGS84 椭球模式与球面基线存在正常 ~20 km 地球扁率差 |
| 3 轴球面旋转 `Rotation3D(105°, 35°, 20°)` | `d3-geo@3.1.2::geoRotation([-105, -35, 20])` + `geoWinkel3` | `< 1.0 × 10⁻⁹°` / `< 10⁻⁵ m` | 三轴偏航/俯仰/滚转符号与数值完全对齐 |
| Snyder USGS 1395 & `d3-geo@3.1.2` 球面方位/伪圆柱算例 | USGS 1395 p.311 / p.332 / p.365 & `d3-geo@3.1.2` (`ortho` / `laea` / `aeqd` / `gnom` / `sinu`) | `< 1.0 × 10⁻¹²`（`sinu` `< 10⁻⁷`） | 与教材解析解及 `d3-geo@3.1.2` 达 1 ULP~10⁻¹² 级一致 |
| 真实复杂国界拓扑回归（Natural Earth 1:50m） | 斐济 `FJI`（跨 ±180°）、南极 `ATA`（极冠）、格陵兰 `GRL`（跨 Goode -40° 切口） | 零跨图拉丝、零 `NaN/Inf` | **曾实际捕获并修复 Goode -40° 切口边界顶点归瓣跳变 Bug（`1e-5°` 内缩修复）** |
| Fisher-Jenks 自然断点动态规划 & 出版级 SVG 要素 | Python 穷举全局最优断点 + GVF 精确基线（[render/choropleth_test.mbt](../render/choropleth_test.mbt)） | GVF 误差 `< 1.0 × 10⁻¹²` | 覆盖 `10¹²` 大偏移数值稳定性、负值/NaN 过滤、动态比例尺、`γ` 收敛角指北针、图廓刻度与 XML 转义 |
| Spilhaus 全球连贯海洋投影 (`spilhaus`) | Adams World in a Square II 复数 Carlson $R_F$ + Spilhaus 1942 南大洋斜轴 | 往返 `< 10⁻⁶°`，球面等角 `ω < 0.002°` | 前/后双半球严格等角，五大洋连贯无大洋切口 |
| 带孔洞球面多边形裁剪 (`clip/spherical_holes.mbt`) | 球面八分球体解析面积 `π/2 sr` + 南非/莱索托孔洞 + 跨 ±180° 孔洞测试 | 面积误差 `< 10⁻¹² sr` | 自动修正反绕外环/孔洞，`fill-rule="evenodd"` 渲染 |
| 跨引擎真实性能基准 | `d3-geo@3.1.2` & `d3-geo-projection@4.0.1`（见 [docs/BENCHMARKS.md](BENCHMARKS.md)） | JS ESM `1.04×–1.11×` 领先 `d3-geo`；Wasm-GC 跨库负载 `1.58×` 领先 JS | 100k 点批量投影 5 次中位数实测，脚本完全可复现 |

---

## 4. 完整复现命令

```bash
moon update
moon check --target all
moon test --target native
moon test --target js
moon test --target wasm-gc
moon run cmd/demo --target js
```
