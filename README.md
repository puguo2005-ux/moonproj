# moonproj

> **Pure MoonBit Cartographic Projection, 3-Axis Spherical Rotation, Spherical/Antimeridian/6-Lobe Clipping, Adaptive Great-Circle Resampling, Tissot/Airy-Kavrayskiy Distortion Auditing & Headless SVG Vector Map Rendering Engine** (`native` / `js` / `wasm-gc`).

[![MoonBit CI](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml/badge.svg)](https://github.com/puguo2005-ux/moonproj/actions/workflows/ci.yml)
[![Live Playground](https://img.shields.io/badge/Live_Playground-GitHub_Pages-0ea5e9?logo=github)](https://puguo2005-ux.github.io/moonproj/)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-34d399.svg)](LICENSE)

🚀 **在线交互制图工作台（纯 MoonBit 编译为 Wasm-GC & JS ESM，离线直跑）：** https://puguo2005-ux.github.io/moonproj/

---

## 🎯 定位与 MoonBit 生态零重合分工

`moonproj` 专注填补 MoonBit 生态中 **`d3-geo` / `d3-geo-projection` 级地图制图渲染层** 的空白。本项目**不重复实现**工程 CRS 解析、EPSG/CGCS2000 注册表、基准面变换、椭球测地线或中国坐标偏移，而是通过 `moon.mod` **直接依赖复用**社区优秀底层库，与其形成零重合的完整 MoonBit GIS 技术栈：

| MoonBit 包 | 职责边界 | 协同方式 |
|---|---|---|
| [`wuhaiting321/mooncrs@0.1.0`](https://mooncakes.io/docs/wuhaiting321/mooncrs) | EPSG / WKT1 / WKT2 / PROJ 解析、Helmert/NTv2 基准变换与 `TransformationReport` | **`moon.mod` 真实依赖**：`interop` 包直接调用 `@crs.parse` 与 `@crs.transform_report` 接入工程数据 |
| [`ChrisTu117/moongeodesy@0.2.5`](https://mooncakes.io/docs/ChrisTu117/moongeodesy) | Karney 椭球测地线/恒向线、椭球多边形面积、UTM/MGRS 与中国偏移 `cn` | **`moon.mod` 真实依赖**：`interop` 包直接调用 `@geodesic` 与 `@cn` 提供航线、等距圈、国土面积与偏移转换 |
| **`puguo2005-ux/moonproj`（本项目）** | **27 种专题/折中/中断投影、3 轴球面旋转、球面/反子午线/6 瓣裁剪、自适应大圆重采样、Tissot & Airy-Kavrayskiy 区域自动选型、无头纯 MoonBit SVG 编译** | **100% 独有制图可视化核心**，零 DOM / 零 C FFI，`native` / `js` / `wasm-gc` 三端全通过 |

---

## ✨ 核心特性

- **27 种地图投影（含 6 种工程 CRS 库普遍缺失的全球专题与中断投影）**：
  - **全球专题 / 折中 / 中断族（12 种）**：`wintri` (Winkel Tripel 国家地理官方投影)、`natearth` (Natural Earth)、`goode` (**6 瓣中断 Goode Homolosine**)、`eqearth` (Equal Earth)、`kav7` (Kavrayskiy VII)、`hammer` (Hammer 等面积)、`aitoff` (Aitoff)、`robin` (Robinson)、`moll` (Mollweide)、`eck4` (Eckert IV)、`sinu` (Sinusoidal)、`vandg` (Van der Grinten I)
  - **方位与 3D 地球族（5 种）**：`ortho` (3D 正射地球仪)、`laea` (Lambert 方位等面积)、`aeqd` (方位等距)、`stere` (立体投影)、`gnom` (心射投影)
  - **圆锥与圆柱族（10 种）**：`aea`、`lcc`、`eqdc`、`poly`、`merc`/`webmerc`、`tmerc` (Karney 六阶 Krüger)、`cea`、`eqc`、`cass`、`longlat`
- **3 轴球面欧拉旋转（`rotation`）**：任意 `(λ, φ, γ)` 偏航/俯仰/滚转旋转，使任何世界投影均可实时变换为斜轴或横轴视角。
- **球面 / 反子午线 / 六瓣拓扑裁剪（`clip`）**：
  - `clip_polygon_circle` / `clip_polyline_circle`：三维半空间小圆裁剪 + 自动地平线圆弧缝合；
  - `clip_polygon_antimeridian`：反子午线 $\pm 180^\circ$ 劈裂 + 南极极冠闭合；
  - `clip_polygon_lobe`：Goode Homolosine 6 瓣（北 2 瓣 + 南 4 瓣）中断切口裁剪。
- **自适应大圆曲线重采样与经纬网（`resample`）**：按投影平面弦高误差递归细分球面大圆边，自动生成经纬网、赤道、回归线、极圈及 6 瓣海洋外框。
- **Tissot 畸变与 Airy-Kavrayskiy 区域自动选型（`distortion`）**：
  - 支持 3 轴旋转后的局部尺度 $(h, k)$、面积比 $s$、最大角变形 $\omega$ 与子午线收敛角 $\gamma$；
  - `rank_projections_for_region` 基于 $\cos\varphi$ 面积加权 Airy-Kavrayskiy 数值积分自动评比 21 种投影，并按 Snyder 1/6–5/6 规则自动给出最优标准纬线。
- **无头纯 MoonBit SVG 矢量地图编译器（`render`）**：零 DOM 依赖，将裁剪、重采样、海洋/六瓣底图、经纬网、专题高亮与 Tissot 层直接编译输出独立 `.svg` 文件（支持 `DarkOcean` / `ClassicAtlas` / `Blueprint` 三主题）。
- **在线 5 大全屏 WebGIS 工作台（`web/`）**：
  1. 🌍 **3D 地球仪**：1:50m 全球 225 国 60 FPS 惯性旋转与点击实算国土椭球面积；
  2. 🗺️ **27 投影实验室**：支持 3 轴滚转角 `gamma`、6 瓣 Goode 一键视图、225 国畸变热力图、双投影对比与 **一键导出纯 MoonBit 编译 `.svg`**；
  3. 📊 **Airy-Kavrayskiy 畸变审计选型**：实时积分 21 投影排行榜 + 面积/角度 Pareto 散点图 + 一键套用最优投影；
  4. ✈️ **27 投影测地航线 & 生态协同**：实时演示 `ChrisTu117/moongeodesy` 测地/恒向航线与偏移转换、`wuhaiting321/mooncrs` 官方 `TransformationReport`；
  5. ⚡ **Wasm-GC vs JS ESM 同台竞速**：零导入 `moonproj.wasm` 与 `moonproj.js` 实时吞吐量对比与 IEEE-754 Bit-Exact 校验。

---

## 📦 模块架构

```text
moonproj/
├── types/        # 基础几何类型、Vec3 单位球向量、BBox、强类型 ProjParams 与 CartoFeature
├── rotation/     # 3 轴球面欧拉旋转 (Rotation3D: yaw λ / pitch φ / roll γ)
├── clip/         # 球面小圆地平线裁剪、反子午线 ±180° 拓扑劈裂、南极极冠与 Goode 6 瓣裁剪
├── resample/     # 自适应大圆曲线重采样 + 经纬网/球面外框/6 瓣轮廓生成器
├── projections/  # 27 种制图投影（含 6 种专题/中断新投影）+ 3 轴旋转 CartoProjection
├── distortion/   # Tissot 畸变椭圆 + cos(φ) 加权 Airy-Kavrayskiy 区域自动审计与排序
├── render/       # 无头纯 MoonBit SVG 矢量地图编译器 + 同步平滑形变插值 (morph)
├── interop/      # 真实生态桥接层：复用 wuhaiting321/mooncrs 与 ChrisTu117/moongeodesy
├── moonproj.mbt  # 顶层统一 API 门面
├── web_api/      # JS ESM & 零导入 Wasm-GC foreign_library 导出层
├── cmd/demo/     # CLI 演示程序（含中国区域自动选型、SVG 编译与跨库协同输出）
└── web/          # 全屏 5 页签纯前端交互式制图工作台（GitHub Pages 自动部署）
```

---

## ⚡ 快速上手

### 1. 添加依赖

```bash
moon add puguo2005-ux/moonproj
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
# 全三端类型检查（native / js / wasm-gc，0 warnings, 0 errors）
moon check --target all

# 运行单元测试（JS & Wasm-GC）
moon test --target js
moon test --target wasm-gc

# 运行 CLI 演示
moon run cmd/demo --target js

# 构建前端双后端产物（JS ESM + 零导入 Wasm-GC）
moon build --target js --release
moon build --target wasm-gc --release
```

---

## 📄 License

Licensed under the [Apache-2.0 License](LICENSE).
