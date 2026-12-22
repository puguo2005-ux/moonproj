# MoonBit Hackathon 2026 项目初审立项说明（可直接用于报名表）

## 1. 项目名称
**moonproj** —— 纯 MoonBit 坐标系（CRS）与地图投影转换引擎

## 2. 一句话简介
纯 MoonBit 实现的零依赖坐标系与地图投影转换引擎（对标 `PROJ` / `proj4js` 核心），一套代码同时支持 `native`、`js` 和 `wasm-gc`，补齐 MoonBit GIS 生态的投影变换基础拼图。

## 3. 解决什么真实问题？
目前 MoonBit 开源生态已陆续出现 GeoJSON/WKT、Shapefile、FlatGeobuf、MVT、PMTiles、COG、OSM 等数据格式与空间索引库，但**尚缺少通用的坐标系（CRS）与地图投影转换引擎**。在真实 GIS 业务与浏览器端地图应用中，开发者经常需要在 WGS84 (`EPSG:4326`)、WebMercator (`EPSG:3857`)、UTM 分带、中国 CGCS2000 高斯-克吕格分带以及 GCJ-02/BD-09 之间进行高精度互转。

传统方案高度依赖 C/C++ `PROJ` 库（跨平台编译与 FFI 成本高）或纯 JS 实现（性能受限）。`moonproj` 利用 MoonBit 的强类型系统与多后端编译能力，提供一套安全、零 FFI、可直接在 Native CLI 与浏览器 Wasm 端运行的高精度投影引擎。

## 4. 项目类型与参考声明
- **项目类型**：原创工程实现（参考 `PROJ` / `proj4js` 的参数规范与经典地图学算法文献）
- **参考项目及协议**：
  - OSGeo/PROJ（https://github.com/OSGeo/PROJ，MIT License）：参考 `+proj` 字符串参数约定、`+towgs84` 七参数基准转换约定，并使用 `pyproj` 生成黄金测试向量校验精度。
  - proj4js（https://github.com/proj4js/proj4js，MIT License）：参考常用投影覆盖与 API 设计。
- **本项目许可证**：Apache-2.0

## 5. 本期（10 天冲刺）核心交付范围
1. **数学与基准内核**：常用椭球体定义、大地坐标 ↔ ECEF 互转、3/7 参数 Helmert（Bursa-Wolf）基准面转换。
2. **核心投影正反算（6 类高频投影）**：
   - `longlat`、`merc`、`webmerc`（EPSG:3857）、`eqc`
   - 高精度 Krüger 级数 `tmerc`（支持全球 UTM 与中国 CGCS2000 3°/6° 高斯-克吕格分带）
   - `lcc`（Lambert 等角圆锥）、`aea`（Albers 等面积圆锥）
3. **坐标系定义与实用封装**：
   - `PROJ` 字符串解析器（`+proj=... +datum=...`）
   - 规则化内置 EPSG 注册表（覆盖 `4326`、`3857`、`4490`、UTM `32601–32760`、CGCS2000 `4513–4554` 等百余个常用代码）
   - 中国偏移坐标系转换子包（WGS84 ↔ GCJ-02 ↔ BD-09）
   - GeoJSON 几何体批量重投影辅助函数与可运行 CLI 示例
4. **测试、Demo 与发布**：
   - 基于官方 `PROJ` (`pyproj`) 生成 200+ 条黄金测试向量，覆盖常规点、高纬/极区、经度边界与 Round-trip 校验
   - GitHub Actions 自动化 CI，确保 `native`、`js`、`wasm-gc` 三端测试全通过
   - 部署基于 GitHub Pages 的单页 Web Playground（浏览器实时坐标互转 + GeoJSON 拖入一键重投影预览）
   - 打包发布至 `mooncakes.io`

## 6. AI 辅助开发方式
本项目充分结合 AI 编程工具与 MoonBit 强类型编译器进行工程化开发：
- 使用 AI 辅助推导与实现复杂投影级数展开公式（如 Krüger 横轴墨卡托级数与圆锥投影反算迭代）；
- 通过自动化脚本调用 `pyproj` 生成边界与随机测试集，构建「AI 编码 → `moon check` 类型检查 → `moon test --target all` 黄金向量精度验算」的高可靠性闭环。

## 7. 后续演进计划（冲刺季度/年度评选方向）
完成本期月度验收后，计划继续扩展：WKT2 (ISO 19162) 完整解析器、Karney 高精度椭球大地测量（对标 `GeographicLib` 测地线正反算与精确面积）、扩展至 25+ 种地图投影以及与 MoonBit 现有 Shapefile/GeoJSON 生态库的联动演示。
