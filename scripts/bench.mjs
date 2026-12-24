import * as moonproj from "../_build/js/release/build/web_api/web_api.js";

const N = 50_000;
const cases = [
  [0, "Thematic Forward (Winkel Tripel + Natural Earth)"],
  [1, "3-Axis Rotation + Horizon Clipping (Rotation3D + Clip)"],
  [2, "Interrupted Goode Homolosine (6-Lobe Fwd + Inv)"],
  [3, "Tissot Jacobian & Airy-Kavrayskiy Distortion"],
  [4, "Karney Ellipsoidal Geodesic (via moongeodesy)"],
];

console.log(`=== moonproj JS ESM Benchmark (${N.toLocaleString()} iterations per kernel) ===`);
for (const [id, label] of cases) {
  // Warmup JIT
  moonproj.benchmark_case(id, 1_000);
  const t0 = performance.now();
  const chk = moonproj.benchmark_case(id, N);
  const dt = performance.now() - t0;
  const throughput = Math.round(N / (dt / 1000));
  console.log(
    `${label.padEnd(56)} ${dt.toFixed(2).padStart(7)} ms  |  ${throughput.toLocaleString().padStart(10)} ops/s  (chk=${chk.toFixed(2)})`
  );
}
