# moonproj

> **Pure MoonBit Cartographic Projection, 3-Axis Spherical Rotation, Spherical/Antimeridian/6-Lobe Clipping, Adaptive Great-Circle Resampling, Tissot/Airy-Kavrayskiy Distortion Auditing & Headless SVG Vector Map Rendering Engine** (`native` / `js` / `wasm-gc`).

[![MoonBit CI](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml/badge.svg)](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-v0.2.0-f59e0b)](https://mooncakes.io/docs/puguo2005-ux/moonproj)
[![Live Playground](https://img.shields.io/badge/Live_Playground-GitHub_Pages-0ea5e9?logo=github)](https://puguo2005-ux.github.io/moonproj/)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-34d399.svg)](LICENSE)

🚀 **在线交互制图工作台（纯 MoonBit 编译为 Wasm-GC & JS ESM，离线直跑）：** https://puguo2005-ux.github.io/moonproj/

---

## 🎯 定位与 MoonBit 生态零重合架构

`moonproj` 定位为 MoonBit 生态的 **`d3-geo` + `d3-geo-projection` + Airy-Kavrayskiy 畸变选型器 + 无头 SVG 地图编译器**，专注填补当前 `mooncakes.io` 生态中**上层制图可视化与球面拓扑裁剪渲染**的空白。

本项目**不重复实现**工程 CRS 解析、EPSG/CGCS2000 注册表、基准面变换、椭球测地线或中国坐标偏移，而是通过 `moon.mod` **直接依赖复用**社区优秀底层库，组成上下游分工清晰的完整 MoonBit GIS 技术栈：

```text
  上游工程 CRS 数据 (EPSG / WKT2 / PROJ)          上游大地测量与轨迹 (航线 / 椭球面积 / GCJ-02)
         │                                                   │
         ▼                                                   ▼
  [wuhaiting321/mooncrs@0.1.0]                 [ChrisTu117/moongeodesy@0.2.5]
  (真实依赖复用: 工程解析与精度报告)                 (真实依赖复用: Karney 测地线与 cn 偏移)
         └──────────────────────────┬────────────────────────┘
                                    ▼  moonproj/interop (生态桥接)
  ┌───────────────────────────────────────────────────────────────────────────┐
  │                 puguo2005-ux/moonproj (100% 独有制图可视化内核)              │
  │  Rotation3D (3轴旋转) ─▶ clip (球面/孔洞/6瓣裁剪) ─▶ resample (大圆加密)  │
  │       ─▶ projections (29投影含Spilhaus海洋/中断族) ─▶ distortion (自动寻优) │
  │       ─▶ render (Fisher-Jenks专题分级 / 出版级无头SVG / Wasm-GC渲染)      │
  └───────────────────────────────────────────────────────────────────────────┘
```

| MoonBit 生态包 | 职责边界 | 与 `moonproj` 的复用 / 差异关系 |
|---|---|---|
| [`wuhaiting321/mooncrs@0.1.0`](https://mooncakes.io/docs/wuhaiting321/mooncrs) | EPSG / WKT1 / WKT2 / PROJ 解析、Helmert/NTv2 基准变换与 `TransformationReport` | **`moon.mod` 真实依赖复用**：`interop/` 直接调用 `@crs.parse` 与 `@crs.transform_report` 接入工程数据 |
| [`ChrisTu117/moongeodesy@0.2.5`](https://mooncakes.io/docs/ChrisTu117/moongeodesy) | Karney 椭球测地线/恒向线、椭球多边形面积、UTM/MGRS 与中国偏移 `cn` | **`moon.mod` 真实依赖复用**：`interop/` 直接调用 `@geodesic` 与 `@cn` 提供航线、等距圈、国土面积与偏移转换 |
| `t-ujiie-g/proj` / `t-ujiie-g/mbtmap` / `totto2727/geo` | `proj4js` 工程移植 / npm 地图封装 / 2D 平面几何 | **定位零重合**：均不涉及 3 轴球面旋转、球面/反子午线/6 瓣裁剪、自适应大圆重采样、Airy-Kavrayskiy 畸变选型或纯 MoonBit 无头地理 SVG 编译 |
| **`puguo2005-ux/moonproj`（本项目）** | **18+ 工程库缺失的全球海洋/专题/中断投影（共 29 投影统一管线）、3 轴球面旋转、球面/带孔/反子午线/6 瓣裁剪、自适应大圆重采样、Tissot/Auto-Cartographer 畸变寻优、Fisher-Jenks 专题分级与无头出版级 SVG 编译** | **100% 独有制图核心**（常规圆锥/方位投影仅作为统一 `CartoProjection` 管线与畸变榜单对照项，不替代 `mooncrs` 工程 CRS 转换），零 DOM / 零 C FFI |

---

## ✨ 核心特性

- **29 种制图投影统一管线（含 18+ 种工程 CRS 库普遍缺失的全球海洋、专题、折中与中断投影）**：
  - **全球海洋 / 专题 / 折中 / 中断族（14 种，工程 CRS 库均未覆盖）**：**`spilhaus`（Spilhaus 1942 全球五大洋连贯等角投影，复数 Carlson $R_F$ 椭圆积分）**、`natearth2`（Natural Earth II）、`wintri`（Winkel Tripel 国家地理官方投影）、`natearth`（Natural Earth）、`goode`（**6 瓣中断 Goode Homolosine**）、`eqearth`（Equal Earth）、`kav7`（Kavrayskiy VII）、`hammer`（Hammer 等面积）、`aitoff`（Aitoff）、`robin`（Robinson）、`moll`（Mollweide）、`eck4`（Eckert IV）、`sinu`（Sinusoidal）、`vandg`（Van der Grinten I）
  - **方位与 3D 地球族（5 种，含 3D 正射与大圆心射）**：`ortho`（3D 正射地球仪）、`gnom`（心射投影）、`laea`、`aeqd`、`stere`
  - **圆锥与圆柱对照族（10 种，纳入 3 轴旋转与区域畸变排行）**：`aea`、`lcc`、`eqdc`、`poly`、`merc`/`webmerc`、`tmerc`、`cea`、`eqc`、`cass`、`longlat`
- **3 轴球面欧拉旋转（`rotation/`）**：任意 `(λ, φ, γ)` 偏航/俯仰/滚转旋转，使任意世界投影均可实时变换为斜轴、横轴或任意极点中心视角。
- **球面 / 带孔洞 / 反子午线 / 6 瓣拓扑裁剪（`clip/`）**：
  - `clip_polygon_circle` / `clip_polyline_circle`：三维半空间小圆裁剪 + 自动地平线圆弧缝合；
  - `SphericalPolygon` / `normalize_spherical_polygon` / `clip_spherical_polygon_circle` / `clip_spherical_polygon_antimeridian`：基于球面角盈（Van Oosterom–Strackee）精确计算球面有向面积并自动修正反绕外环与孔洞（如南非含莱索托、内陆湖），支持带孔多边形小圆与反子午线裁剪；
  - `clip_polygon_antimeridian`：反子午线 ±180° 拓扑劈裂 + 南极极冠闭合；
  - `clip_polygon_lobe`：Goode Homolosine 6 瓣（北 2 瓣 + 南 4 瓣）中断切口裁剪。
- **自适应大圆曲线重采样与经纬网（`resample/`）**：按投影平面弦高误差递归细分球面大圆边，自动生成经纬网、赤道、回归线、极圈及 6 瓣海洋外框。
- **Tissot 畸变、Airy-Kavrayskiy 自动选型 & Auto-Cartographer 多边形掩膜斜轴寻优（`distortion/`）**：
  - 支持 3 轴旋转后的局部尺度 `(h, k)`、面积比 `s`、最大角变形 `ω` 与子午线收敛角 `γ`；
  - `rank_projections_for_region` 基于 cos(φ) 面积加权 Airy-Kavrayskiy 数值积分自动评比 21 种投影，并按 Snyder 1/6–5/6 规则自动给出最优标准纬线；
  - **`optimize_projection_for_polygon`（Auto-Cartographer）**：支持在任意倾斜研究区多边形（如日本列岛 NE–SW 斜带、意大利半岛、智利、亚欧走廊）内部做掩膜积分，基于 PCA 主轴 + 坐标模式搜索自动寻优 `(lon_0, lat_0, gamma)`，实测在倾斜日本走廊上可将 Mercator 的 AK-RMS 从 `0.2398` 压低至 `0.0024`（**-99.0%**）；
  - `web_api` 提供零 JSON `batch_distortion_flat` 接口，支持 225 国实时畸变热力图 15 ms 级渲染。
- **纯 MoonBit 专题分级设色引擎（`render/choropleth.mbt`）**：内置 **Fisher-Jenks 自然断点动态规划**（$O(k \cdot n^2)$ 平移前缀和数值稳定实现 + GVF 拟合优度）、Quantile 分位数、Equal-Interval 等距及自定义断点分类，搭配 **ColorBrewer（Apache-2.0）与 Viridis（CC0）** 6 套色盲友好制图色带（专注专题地图分级，不重复造通用色彩空间库）。
- **无头纯 MoonBit 出版级 SVG 矢量地图编译器（`render/svg.mbt`）**：零 DOM 依赖，直接编译输出含海洋/六瓣底图、经纬网、专题分级填色、**动态地面真实比例尺**、**带子午线收敛角 `γ` 偏转的真北指北针**、**经纬网图廓刻度（Neatline）**、**分段色阶图例（含 GVF）**与 Tissot 层的独立 `.svg` 地图文件（支持 `DarkOcean` / `ClassicAtlas` / `Blueprint` 3 套主题）。
- **在线 5 大全屏 WebGIS 工作台（`web/`）**：
  1. 🌍 **3D 地球仪**：1:50m 全球 225 国 60 FPS 惯性旋转、城市标注防重叠避让与点击调用 `moongeodesy` 实算国土椭球面积；
  2. 🗺️ **29 投影实验室**：支持 3 轴滚转角 `gamma`、**🌊 海洋 Spilhaus** 与 **🍊 六瓣 Goode** 一键视图、**拖入/粘贴 CSV 或内置数据实时跑 MoonBit Fisher-Jenks 专题分级填色**、零 JSON 225 国畸变热力图、双投影对比、**一键导出带比例尺与 `γ` 指北针的纯 MoonBit 出版级 `.svg`**，以及 **一键复制可复现 MoonBit 代码 / URL 状态分享**；
  3. 📊 **Airy-Kavrayskiy 畸变审计选型 & Auto-Cartographer**：实时积分 21 投影排行榜 + Pareto 散点图 + **倾斜研究区多边形掩膜斜轴自动寻优**；
  4. ✈️ **29 投影测地航线 & 生态协同**：实时演示 `ChrisTu117/moongeodesy` 测地/恒向航线与偏移转换、`wuhaiting321/mooncrs` 官方 `TransformationReport`；
  5. ⚡ **Wasm-GC vs JS ESM 同台竞速**：零导入 `moonproj.wasm` 与 `moonproj.js` 实时吞吐量对比与 IEEE-754 Bit-Exact 校验。

---

## 📦 模块架构

```text
moonproj/
├── types/        # 基础几何类型、Vec3 单位球向量、BBox、强类型 ProjParams 与 CartoFeature
├── rotation/     # 3 轴球面欧拉旋转 (Rotation3D: yaw λ / pitch φ / roll γ)
├── clip/         # 球面小圆地平线裁剪、反子午线 ±180° 拓扑劈裂、南极极冠与 Goode 6 瓣裁剪
├── resample/     # 自适应大圆曲线重采样 + 经纬网/球面外框/6 瓣轮廓生成器
├── projections/  # 29 种制图投影（含 18+ 海洋/专题/中断族）+ 3 轴旋转 CartoProjection
├── distortion/   # Tissot 畸变椭圆 + cos(φ) 加权 Airy-Kavrayskiy 区域自动审计与排序
├── render/       # 无头纯 MoonBit SVG 矢量地图编译器 + 同步平滑形变插值 (morph)
├── interop/      # 真实生态桥接层：复用 wuhaiting321/mooncrs 与 ChrisTu117/moongeodesy
├── moonproj.mbt  # 顶层统一 API 门面
├── web_api/      # JS ESM & 零导入 Wasm-GC foreign_library 导出层（含零 JSON 扁平接口）
├── cmd/demo/     # CLI 演示程序（含中国区域自动选型、SVG 编译与跨库协同输出）
└── web/          # 全屏 5 页签纯前端交互式制图工作台（GitHub Pages 自动部署）
```

---

## ⚡ 快速上手

### 1. 安装依赖（已上架 `mooncakes.io`）

在你的 MoonBit 项目中执行（要求 `moonc >= 1.0.0-rc3`）：

```bash
moon update
moon add puguo2005-ux/moonproj
```

在需要调用的包目录下 `moon.pkg` 中引入：

```moonbit
import {
  "puguo2005-ux/moonproj",
}
```

或克隆本仓库运行内置演示与测试：

```bash
git clone https://github.com/puguo2005-ux/moonproj.git
cd moonproj
moon update
```

### 2. MoonBit 代码示例

```moonbit
fn main {
  // 1) 3 轴斜轴 Winkel Tripel 投影 + 局部 Tissot 畸变
  let p = @moonproj.params("wintri", lon_0=105.0, lat_0=15.0, gamma=20.0)
  let cp = try! @moonproj.projection(p)
  let xy = try! cp.forward_deg(116.3974, 39.9093)
  let df = try! @moonproj.distortion_at(p, 116.3974, 39.9093)
  println("Beijing -> (\{xy.x}, \{xy.y}), area_scale=\{df.areal_scale}, omega=\{df.max_angular_distortion_deg}°")

  // 2) Airy-Kavrayskiy 区域畸变自动选型（中国区域）
  let top = @moonproj.rank_projections(73.0, 18.0, 135.0, 54.0, step_deg=10.0)
  println("Best for China: \{top[0].proj_name} (Score \{top[0].score}/100)")

  // 3) 无头纯 MoonBit 编译 6 瓣中断 Goode Homolosine SVG 地图
  let svg = try! @moonproj.render_svg_map(@moonproj.params("goode"), [])
  println("Compiled SVG bytes: \{svg.length()}")

  // 4) 生态协同：直接调用 mooncrs 精度报告 + moongeodesy 椭球航线
  let report = try! @moonproj.mooncrs_transform("EPSG:4326", "EPSG:3857", 116.3974, 39.9093)
  let route = @moonproj.geodesic_route(116.3974, 39.9093, -74.006, 40.7128)
  println("mooncrs accuracy: \{report.accuracy_text} | Beijing->NYC geodesic: \{route.geodesic_km} km")
}
```

### 3. 本地校验、测试与构建

```bash
# 拉取 mooncakes 依赖索引并执行全三端类型检查（native / js / wasm-gc，0 warnings, 0 errors）
moon update
moon check --target all

# 运行单元测试（JS & Wasm-GC，62/62 通过，含 d3-geo / Snyder / Fisher-Jenks / Spilhaus 外部基线对拍与边界/国界拓扑回归）
moon test --target js
moon test --target wasm-gc

# 运行 CLI 演示
moon run cmd/demo --target js

# 构建前端双后端产物（JS ESM + 零导入 Wasm-GC）
moon build --target js --release
moon build --target wasm-gc --release
```

---

## 📜 许可证与上游致谢

- 本项目核心引擎（全部 `.mbt` 源码，`web/` 仅为纯前端交互演示宿主）采用 [Apache-2.0 License](LICENSE) 开源。
- 完整直接依赖与上游参考许可声明见 [NOTICE](NOTICE)：
  - 直接依赖：`wuhaiting321/mooncrs@0.1.0`（Apache-2.0）、`ChrisTu117/moongeodesy@0.2.5`（MIT）
  - 算法参考：`d3/d3-geo`（BSD-3-Clause）、John P. Snyder *Map Projections — A Working Manual*（USGS 1395，Public Domain）
  - 制图色带与演示底图：ColorBrewer（Apache-2.0，Cynthia Brewer）、Viridis（CC0）、Natural Earth 1:50m Cultural Vectors（Public Domain / CC0，仅用于 `web/` 交互演示）
- 更多测试精度与跨引擎性能实测见 [docs/ACCURACY.md](docs/ACCURACY.md) 与 [docs/BENCHMARKS.md](docs/BENCHMARKS.md)（JS ESM 批量投影 `1.04×–1.11×` 领先 `d3-geo@3.1.2` / `d3-geo-projection@4.0.1`，Wasm-GC 跨库协同 `1.58×` 领先 JS ESM）。
