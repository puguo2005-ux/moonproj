import * as moonproj from "../_build/js/release/build/web_api/web_api.js";

const N = 100_000;
const cases = [
  ["WebMercator (EPSG:3857)", "EPSG:3857"],
  ["Equal Earth (EPSG:8857)", "EPSG:8857"],
  ["CONUS Albers (EPSG:5070)", "EPSG:5070"],
  ["Karney 6th-order UTM 50N (EPSG:32650)", "EPSG:32650"],
  ["CGCS2000 3-deg Gauss-Kruger (EPSG:4527)", "EPSG:4527"],
];

console.log(`=== moonproj JS ESM Benchmark (${N.toLocaleString()} points per projection) ===`);
for (const [label, crs] of cases) {
  // Warmup
  moonproj.benchmark_batch(crs, 10_000);
  const t0 = performance.now();
  const chk = moonproj.benchmark_batch(crs, N);
  const dt = performance.now() - t0;
  const throughput = Math.round(N / (dt / 1000));
  console.log(
    `${label.padEnd(42)} ${dt.toFixed(2).padStart(7)} ms  |  ${throughput.toLocaleString().padStart(10)} pts/s  (chk=${chk.toFixed(1)})`
  );
}
