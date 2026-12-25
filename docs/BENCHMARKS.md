# moonproj 跨引擎真实性能基准报告 (Cross-Engine Benchmark Report)

所有数据均由仓库内可复现脚本 [scripts/bench_vs_d3.mjs](../scripts/bench_vs_d3.mjs) 实测采集，未经估算或美化。

---

## 1. 测试环境与方法

- **日期**：2026-12-25
- **硬件与运行时**：Windows x64 · 13th Gen Intel(R) Core(TM) i9-13980HX · Node.js `v24.22.3`
- **MoonBit 编译器**：`moonc v1.0.0-rc2`（`--release` 构建 `js` ESM 与零导入 `wasm-gc`）
- **外部基线版本**：`d3-geo@3.1.2` + `d3-geo-projection@4.0.1`（均关闭自适应路径重采样 `precision(0)` 以确保纯点批量投影口径一致）
- **采集口径**：每项先执行 1 次预热（warm-up），再连续跑 5 次取**中位数耗时**；批量测试固定 `100,000` 个确定性全球经纬度坐标点（`R = 6,378,137 m`）。

---

## 2. 批量制图投影吞吐对比：`moonproj (JS ESM)` vs `d3-geo` / `d3-geo-projection`

| 测试负载（100,000 点） | `moonproj` (JS ESM) | `d3-geo@3.1.2` / `d3-geo-projection@4.0.1` | 吞吐倍率 (`d3 / moonproj`) |
| :--- | ---: | ---: | ---: |
| Winkel Tripel (`wintri`) 100k | `8.10 ms` (`12.35 M pts/s`) | `8.99 ms` (`11.12 M pts/s`) | **`1.11×`** |
| Natural Earth (`natearth`) 100k | `3.78 ms` (`26.48 M pts/s`) | `4.09 ms` (`24.42 M pts/s`) | **`1.08×`** |
| Natural Earth II (`natearth2`) 100k | `2.92 ms` (`34.20 M pts/s`) | `3.06 ms` (`32.72 M pts/s`) | **`1.05×`** |
| 6 瓣中断 Goode Homolosine (`goode`) 100k | `11.18 ms` (`8.94 M pts/s`) | `11.61 ms` (`8.61 M pts/s`) | **`1.04×`** |
| 3 轴斜轴 Winkel Tripel `(105°, 35°, 20°)` 100k | `14.35 ms` (`6.97 M pts/s`) | `15.90 ms` (`6.29 M pts/s`) | **`1.11×`** |

**同步精度抽检**：`natearth2` 在 6 个全球代表城市上与 `d3-geo-projection@4.0.1::geoNaturalEarth2` 最大残差 **`9.313 × 10⁻¹⁰ m`（亚纳米级，北京与悉尼误差为 `0.00 m`）**。

---

## 3. MoonBit 双后端同台对比：零导入 `Wasm-GC` vs `JS ESM`

在同一份纯 MoonBit 源码分别编译为 `wasm-gc` 与 `js` 产物，执行 `web_api::benchmark_case` 5 组内核并校验 IEEE-754 累加和：

| 内核负载（`web_api::benchmark_case`） | `moonproj` (Wasm-GC) | `moonproj` (JS ESM) | 速度比 (`JS / Wasm`) | 数值校验 |
| :--- | ---: | ---: | ---: | :---: |
| K0: Thematic Forward (`wintri` + `natearth`, 40k) | `4.78 ms` | `2.97 ms` | `0.62×` | Bit-Exact (`YES`) |
| K1: 3-Axis Rotation + Horizon Clip (`40k / 10`) | `3.32 ms` | `2.31 ms` | `0.69×` | Bit-Exact (`YES`) |
| K2: 6-Lobe Interrupted Goode Fwd + Inv (`12k`) | `2.15 ms` | `1.58 ms` | `0.73×` | Bit-Exact (`YES`) |
| K3: Tissot & Airy-Kavrayskiy Jacobian (`1.5k / 4`) | `0.52 ms` | `0.53 ms` | **`1.01×`** | `4.96e-9`（libm 末位差异） |
| K4: Karney Geodesic Route via `moongeodesy` (`8k / 4`) | **`28.34 ms`** | `44.67 ms` | **`1.58×`** | Bit-Exact (`YES`) |

### 诚实的性能特征解读
1. **为何 K0–K2 在 Node.js V8 下 JS ESM 更快**：纯三角函数密集内核（`sin/cos/acos`）中，V8 TurboFan 对 JS `Math.*` 具备内联指令优化，而当前零导入 Wasm-GC 调用纯 Wasm 侧软件 `libm` 三角函数；
2. **为何 K4 在 Wasm-GC 下反超 `1.58×`**：当进入结构体分配、深层迭代循环与跨库大地测量管线（`ChrisTu117/moongeodesy` Karney 椭球测地反算）时，Wasm-GC 的静态强类型结构体布局与确定性数值路径显著优于动态 JS 对象，实测提速 **`1.58×`** 且校验和 Bit-Exact 一致；
3. **与 `d3-geo` 对比优势来源**：`moonproj` 的 `FixedArray[Double]` 扁平批量接口省去了每点创建 `[x, y]` 临时小数组与闭包链调度的 GC 开销，使纯 MoonBit 编译出的 JS ESM 在全部 5 项专题/斜轴批量投影上稳定领先原生手写 JS 的 `d3-geo` / `d3-geo-projection`（`1.04×–1.11×`）。

---

## 4. 本地一键复现命令

```bash
# 1. 编译 release 产物
moon build --target js --release
moon build --target wasm-gc --release

# 2. 在任意临时目录安装 d3-geo@3.1.2 与 d3-geo-projection@4.0.1（不污染本仓库）
mkdir /tmp/d3_bench && cd /tmp/d3_bench && npm init -y && npm i d3-geo@3.1.2 d3-geo-projection@4.0.1

# 3. 运行跨引擎对比脚本
D3_DIR=/tmp/d3_bench/node_modules node scripts/bench_vs_d3.mjs
```
