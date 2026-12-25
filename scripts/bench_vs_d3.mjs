/**
 * Reproducible Cross-Engine Cartographic Benchmark:
 *   moonproj (MoonBit -> JS ESM & zero-import Wasm-GC)
 *   vs upstream d3-geo@3.1.2 & d3-geo-projection@4.0.1
 *
 * Usage:
 *   1. Build release targets:
 *        moon build --target js --release
 *        moon build --target wasm-gc --release
 *   2. Install d3-geo & d3-geo-projection in any scratch directory and pass D3_DIR:
 *        D3_DIR=/path/to/node_modules node scripts/bench_vs_d3.mjs
 */

import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const jsBundlePath = path.join(root, "_build/js/release/build/web_api/web_api.js");
const wasmBundlePath = path.join(root, "_build/wasm-gc/release/build/web_api/web_api.wasm");

const moonJs = await import(pathToFileURL(jsBundlePath).href);
const wasmBytes = fs.readFileSync(wasmBundlePath);
const { instance: wasmInst } = await WebAssembly.instantiate(wasmBytes, {});
const moonWasm = wasmInst.exports;

// Optional upstream d3-geo + d3-geo-projection comparison
let d3Geo = null;
let d3Proj = null;
const d3Dir = process.env.D3_DIR || path.join(root, "node_modules");
async function tryImportPkg(pkgName) {
  for (const rel of [`${pkgName}/src/index.js`, `${pkgName}/dist/${pkgName}.mjs`, `${pkgName}/index.js`]) {
    const full = path.join(d3Dir, rel);
    if (fs.existsSync(full)) {
      try {
        return await import(pathToFileURL(full).href);
      } catch (_) {}
    }
  }
  return null;
}
d3Geo = await tryImportPkg("d3-geo");
d3Proj = await tryImportPkg("d3-geo-projection");

const N = 100_000;
const R = 6378137.0;

// Deterministic global coordinates (avoiding poles & exact cuts)
const flatCoords = new Array(N * 2);
const pairs = new Array(N);
for (let i = 0; i < N; i++) {
  const lon = -175.0 + ((i * 37.13) % 350.0);
  const lat = -78.0 + ((i * 19.71) % 156.0);
  flatCoords[i * 2] = lon;
  flatCoords[i * 2 + 1] = lat;
  pairs[i] = [lon, lat];
}

function medianMs(fn, runs = 5) {
  fn(); // warm-up
  const times = [];
  let checksum = 0;
  for (let r = 0; r < runs; r++) {
    const t0 = performance.now();
    checksum = fn();
    times.push(performance.now() - t0);
  }
  times.sort((a, b) => a - b);
  return { ms: times[Math.floor(runs / 2)], checksum };
}

console.log("=== moonproj Cross-Engine Benchmark ===");
console.log(`Platform: ${os.platform()} ${os.arch()} | CPU: ${os.cpus()[0]?.model || "unknown"} | Node: ${process.version}`);
console.log(`Batch size: ${N.toLocaleString()} points (median of 5 runs after warm-up)\n`);

// 1. Differential accuracy spot-check on Natural Earth II (`natearth2`) vs d3-geo-projection
if (d3Proj && d3Proj.geoNaturalEarth2) {
  const d3ne2 = d3Proj.geoNaturalEarth2().scale(R).translate([0, 0]).precision(0);
  const testPts = [
    [116.3974, 39.9093],
    [-73.9857, 40.7484],
    [2.3522, 48.8566],
    [151.2093, -33.8688],
    [-51.7216, 64.1814],
    [0.0, 0.0],
  ];
  let maxErr = 0;
  for (const [lo, la] of testPts) {
    const [dx, dy] = d3ne2([lo, la]);
    const m = JSON.parse(moonJs.project_point_json("natearth2", 0, 0, 0, NaN, NaN, lo, la));
    const err = Math.hypot(m.x - dx, m.y - (-dy));
    if (err > maxErr) maxErr = err;
    console.log(`  natearth2(${lo}, ${la}) d3=(${dx}, ${-dy}) err=${err.toExponential(2)} m`);
  }
  console.log(`[Oracle Check] natearth2 vs d3-geo-projection::geoNaturalEarth2 max residual = ${maxErr.toExponential(3)} m\n`);
}

// 2. Batch projection benchmarks: moonproj JS ESM vs d3-geo / d3-geo-projection
const batchCases = [
  {
    name: "Winkel Tripel (wintri) 100k",
    moon: () => {
      const out = moonJs.project_flat_carto("wintri", 0, 0, 0, NaN, NaN, flatCoords);
      return out[0] + out[out.length - 1];
    },
    d3: d3Proj ? () => {
      const p = d3Proj.geoWinkel3().scale(R).translate([0, 0]).precision(0);
      let s = 0;
      for (let i = 0; i < N; i++) {
        const xy = p(pairs[i]);
        if (xy) s += xy[0];
      }
      return s;
    } : null,
  },
  {
    name: "Natural Earth (natearth) 100k",
    moon: () => {
      const out = moonJs.project_flat_carto("natearth", 0, 0, 0, NaN, NaN, flatCoords);
      return out[0] + out[out.length - 1];
    },
    d3: d3Geo ? () => {
      const p = d3Geo.geoNaturalEarth1().scale(R).translate([0, 0]).precision(0);
      let s = 0;
      for (let i = 0; i < N; i++) {
        const xy = p(pairs[i]);
        if (xy) s += xy[0];
      }
      return s;
    } : null,
  },
  {
    name: "Natural Earth II (natearth2) 100k",
    moon: () => {
      const out = moonJs.project_flat_carto("natearth2", 0, 0, 0, NaN, NaN, flatCoords);
      return out[0] + out[out.length - 1];
    },
    d3: d3Proj ? () => {
      const p = d3Proj.geoNaturalEarth2().scale(R).translate([0, 0]).precision(0);
      let s = 0;
      for (let i = 0; i < N; i++) {
        const xy = p(pairs[i]);
        if (xy) s += xy[0];
      }
      return s;
    } : null,
  },
  {
    name: "6-Lobe Goode Homolosine (goode) 100k",
    moon: () => {
      const out = moonJs.project_flat_carto("goode", 0, 0, 0, NaN, NaN, flatCoords);
      return out[0] + out[out.length - 1];
    },
    d3: d3Proj ? () => {
      const p = d3Proj.geoInterruptedHomolosine().scale(R).translate([0, 0]).precision(0);
      let s = 0;
      for (let i = 0; i < N; i++) {
        const xy = p(pairs[i]);
        if (xy) s += xy[0];
      }
      return s;
    } : null,
  },
  {
    name: "3-Axis Oblique Winkel Tripel (105,35,20) 100k",
    moon: () => {
      const out = moonJs.project_flat_carto("wintri", 105, 35, 20, NaN, NaN, flatCoords);
      return out[0] + out[out.length - 1];
    },
    d3: d3Proj ? () => {
      const p = d3Proj.geoWinkel3().rotate([-105, -35, 20]).scale(R).translate([0, 0]).precision(0);
      let s = 0;
      for (let i = 0; i < N; i++) {
        const xy = p(pairs[i]);
        if (xy) s += xy[0];
      }
      return s;
    } : null,
  },
];

console.log("| Workload | moonproj (JS ESM) | d3-geo (Node JS) | Ratio (d3 / moonproj) |");
console.log("|---|---:|---:|---:|");
for (const c of batchCases) {
  const m = medianMs(c.moon);
  const mRate = (N / (m.ms / 1000) / 1e6).toFixed(2);
  if (c.d3) {
    const d = medianMs(c.d3);
    const dRate = (N / (d.ms / 1000) / 1e6).toFixed(2);
    const ratio = (d.ms / m.ms).toFixed(2);
    console.log(`| ${c.name} | ${m.ms.toFixed(2)} ms (${mRate}M/s) | ${d.ms.toFixed(2)} ms (${dRate}M/s) | **${ratio}x** |`);
  } else {
    console.log(`| ${c.name} | ${m.ms.toFixed(2)} ms (${mRate}M/s) | N/A | N/A |`);
  }
}

// 3. Built-in dual-backend kernels: moonproj JS ESM vs zero-import Wasm-GC (IEEE-754 Bit-Exact!)
console.log("\n=== moonproj Internal Dual-Backend Race (JS ESM vs Zero-Import Wasm-GC) ===");
const kernelNames = [
  "K0: Thematic Forward (wintri + natearth, 40k)",
  "K1: 3-Axis Rotation + Horizon Clip (40k/10)",
  "K2: 6-Lobe Interrupted Goode Fwd + Inv (12k)",
  "K3: Tissot & Airy-Kavrayskiy Jacobian (1.5k/4)",
  "K4: Karney Geodesic Route via moongeodesy (8k/4)",
];
const kernelIters = [40000, 40000, 12000, 1500, 8000];
console.log("| Kernel | moonproj (Wasm-GC) | moonproj (JS ESM) | Speedup (JS/Wasm) | Bit-Exact |");
console.log("|---|---:|---:|---:|:---:|");
for (let id = 0; id < 5; id++) {
  const it = kernelIters[id];
  const w = medianMs(() => moonWasm.benchmark_case(id, it));
  const j = medianMs(() => moonJs.benchmark_case(id, it));
  const exact = w.checksum === j.checksum ? "YES" : `DIFF(${Math.abs(w.checksum - j.checksum).toExponential(2)})`;
  console.log(`| ${kernelNames[id]} | ${w.ms.toFixed(2)} ms | ${j.ms.toFixed(2)} ms | **${(j.ms / w.ms).toFixed(2)}x** | ${exact} |`);
}
