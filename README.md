# moonproj

纯 MoonBit 实现的零依赖坐标系（CRS）与地图投影转换引擎，一套代码支持 `native`、`js` 和 `wasm-gc` 多后端。

> 面向 **MoonBit Hackathon 2026** 的开源基础库项目，旨在补齐 MoonBit GIS 生态中「坐标系定义解析、基准面转换与地图投影正反算」的核心拼图。

## 项目亮点

- **纯 MoonBit 零 FFI**：不依赖 C/C++ `PROJ` 动态库，无缝编译至 Native、JavaScript 与 WebAssembly (`wasm-gc`)。
- **高精度数学内核**：支持标准椭球体、ECEF 地心直角坐标互转、3/7 参数 Helmert（Bursa-Wolf）基准面转换，以及高精度 Krüger 级数横轴墨卡托（UTM / 高斯-克吕格）。
- **高频工程坐标系开箱即用**：内置 WGS84 (`EPSG:4326`)、WebMercator (`EPSG:3857`)、全球 UTM (`EPSG:32601-32760`)、中国 **CGCS2000**（`EPSG:4490` 及 3°/6° 高斯-克吕格分带）及可选的中国偏移坐标系转换（WGS84 ↔ GCJ-02 ↔ BD-09）。
- **黄金测试向量校验**：核心投影与基准转换均以官方 `PROJ` (`pyproj`) 输出为基准生成测试向量，并做正反算可逆性（Round-trip）校验。

## 架构设计

```text
moonproj/
├── types/          # 坐标、椭球体、基准面、错误类型与角度换算
├── datum/          # 大地坐标 <-> ECEF、3/7 参数 Helmert 基准面转换
├── projections/    # [开发中] 核心投影正反算 (longlat, merc, webmerc, tmerc, lcc, aea, eqc)
├── parser/         # [开发中] PROJ 字符串解析器 (+proj=... +datum=...)
├── registry/       # [开发中] 规则化 EPSG 坐标系注册表 (WGS84 / UTM / CGCS2000)
├── china/          # [开发中] WGS84 <-> GCJ-02 <-> BD-09 转换子包
├── geojson/        # [开发中] GeoJSON 几何体批量重投影工具
├── cmd/demo/       # 可运行命令行示例
└── web/            # [开发中] 浏览器端 Wasm/JS 交互式 Playground
```

## 快速开始

```bash
# 类型检查
moon check --target all

# 在 native / js / wasm-gc 后端运行测试
moon test --target all

# 运行示例程序
moon run cmd/demo
```

### 代码示例（当前已实现的基础能力）

```moonbit
let wgs84 = @types.Ellipsoid::wgs84()
let ecef = @datum.geodetic_to_ecef_deg(116.3974, 39.9093, 50.0, wgs84)
let back = @datum.ecef_to_geodetic_deg(ecef, wgs84)
```

### 目标顶层 API（MVP 完成后）

```moonbit
let src = @moonproj.CRS::from_epsg(4326)
let dst = @moonproj.CRS::from_proj("+proj=utm +zone=50 +datum=WGS84")
let tf = @moonproj.Transformer::new(src, dst)
let (x, y) = tf.forward(116.3974, 39.9093)
let (lon, lat) = tf.inverse(x, y)
```

## 10 天 MVP 路线图（2026.12 - 2027.01）

- [x] 项目骨架、`types`（椭球与基准类型）、`datum`（ECEF + 7 参数 Helmert）、多端 CI
- [ ] `parser`（PROJ string 解析）与 `registry`（高频 EPSG / UTM / CGCS2000 自动映射）
- [ ] 核心投影：`longlat`、`merc`、`webmerc`、`eqc`、`tmerc`（Krüger 级数）、`lcc`、`aea`
- [ ] `china` 子包（WGS84 ↔ GCJ-02 ↔ BD-09）与 `geojson` 批量重投影
- [ ] `pyproj` 200+ 条黄金测试向量对齐报告 + 与 `proj4js` 性能对比
- [ ] GitHub Pages 单页交互式 Playground + 发布至 `mooncakes.io`

## 参考项目与开源协议说明

本项目为纯 MoonBit 原创架构实现，在算法公式、参数约定与测试对标方面参考了以下开源项目与文献：

- **PROJ** ([https://github.com/OSGeo/PROJ](https://github.com/OSGeo/PROJ), MIT License)：参考 `+towgs84` 七参数约定、投影参数语义及用于生成黄金验证向量。
- **proj4js** ([https://github.com/proj4js/proj4js](https://github.com/proj4js/proj4js), MIT License)：参考前端 API 形态与常用投影覆盖范围。
- **算法文献**：John P. Snyder, *Map Projections — A Working Manual* (USGS Professional Paper 1395)；Charles F. F. Karney (2011), *Transverse Mercator with an accuracy of a few nanometers*.

本项目采用 **Apache-2.0 License** 开源，详见 [LICENSE](LICENSE)。
