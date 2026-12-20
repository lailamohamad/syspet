// SysPet - HTML report of the last hour: chart, min/avg/max table, alerts, time over thresholds.
// Uses loadPet() and parseCsv() from loader.js.

function stats(values) {
  const v = values.filter((x) => x !== null);
  if (v.length === 0) return ["n/a", "n/a", "n/a"];
  const sum = v.reduce((a, b) => a + b, 0);
  return [Math.min(...v), (sum / v.length).toFixed(1), Math.max(...v)];
}

// SVG line chart: x = time, y = 0..100 %
function drawChart(rows, cpuLimit) {
  const svg = document.getElementById("chart");
  const W = 800, H = 260, L = 40, R = 10, T = 10, B = 30;
  const t0 = rows[0].epoch, t1 = rows[rows.length - 1].epoch || t0 + 1;
  const x = (e) => L + ((e - t0) / Math.max(1, t1 - t0)) * (W - L - R);
  const y = (p) => T + (1 - p / 100) * (H - T - B);
  let out = "";
  for (const p of [0, 25, 50, 75, 100]) {
    out += `<line class="grid" x1="${L}" x2="${W - R}" y1="${y(p)}" y2="${y(p)}"/>`;
    out += `<text class="axis" x="${L - 6}" y="${y(p) + 4}" text-anchor="end">${p}</text>`;
  }
  for (let i = 0; i <= 4; i++) {
    const e = t0 + ((t1 - t0) * i) / 4;
    const label = new Date(e * 1000).toTimeString().slice(0, t1 - t0 < 600 ? 8 : 5);   // show seconds for short spans
    out += `<text class="axis" x="${x(e)}" y="${H - 8}" text-anchor="middle">${label}</text>`;
  }
  out += `<line class="limit" x1="${L}" x2="${W - R}" y1="${y(cpuLimit)}" y2="${y(cpuLimit)}"/>`;
  const path = (key) => rows.map((r, i) => `${i ? "L" : "M"}${x(r.epoch).toFixed(1)},${y(r[key]).toFixed(1)}`).join("");
  out += `<path class="mem" d="${path("mem_used_pct")}"/>`;
  out += `<path class="cpu" d="${path("cpu_pct")}"/>`;
  svg.innerHTML = out;
}

function table(el, header, rows) {
  el.innerHTML = `<tr>${header.map((h) => `<th>${h}</th>`).join("")}</tr>` +
    rows.map((r) => `<tr>${r.map((c) => `<td>${c}</td>`).join("")}</tr>`).join("");
}

async function main() {
  const pet = await loadPet("../data");
  const status = pet.status, rows = parseCsv(pet.recent), alerts = pet.alerts || "";
  if (!status) { document.getElementById("who").textContent = "no data: run ./start.sh first"; return; }
  const t = status.thresholds;
  document.getElementById("who").textContent =
    `${status.user}@${status.host} · ${rows.length} samples · generated ${new Date().toLocaleString()}`;
  if (rows.length < 2) { document.getElementById("summary").textContent = "not enough data yet"; return; }

  drawChart(rows, t.cpu_tired);

  const metrics = [
    ["CPU %", "cpu_pct"], ["Load (1 min)", "load1"], ["Memory used %", "mem_used_pct"],
    ["Disk free %", "disk_free_pct"], ["Temperature °C", "temp_c"], ["Network KB/s", "net_kbps"], ["Zombies", "zombies"],
  ];
  table(document.getElementById("summary"), ["Metric", "Min", "Average", "Max"],
    metrics.map(([name, key]) => [name, ...stats(rows.map((r) => r[key]))]));

  const hourAgo = Date.now() - 3600 * 1000;
  const recentAlerts = alerts.trim().split("\n").filter(Boolean)
    .map((l) => l.split("|")).filter((a) => Date.parse(a[0]) >= hourAgo).reverse();
  table(document.getElementById("alert-table"), ["Time", "Level", "Metric", "Message"],
    recentAlerts.length ? recentAlerts.map((a) => [a[0].slice(11, 19), a[1], a[2], a.slice(3).join("|")]) : [["-", "-", "-", "no alerts"]]);

  const pct = (f) => ((100 * rows.filter(f).length) / rows.length).toFixed(0);
  document.getElementById("mood-time").textContent =
    `CPU tired (≥ ${t.cpu_tired}%): ${pct((r) => r.cpu_pct >= t.cpu_tired)}% of the hour · ` +
    `disk hungry (≤ ${t.disk_free_hungry}%): ${pct((r) => r.disk_free_pct <= t.disk_free_hungry)}% · ` +
    `sleepy CPU (< ${t.sleep_cpu}%): ${pct((r) => r.cpu_pct < t.sleep_cpu)}%`;
}

main();
