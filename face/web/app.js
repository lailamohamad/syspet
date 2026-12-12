// SysPet - the face. Reads the files the other parts write into data/ and decides the mood.
//   data/status.js      senses: latest numbers + thresholds    -> SYSPET.status
//   data/recent.js      senses: last hour as CSV text           -> SYSPET.recent
//   data/alerts.js      senses: last 20 lines of alerts.log     -> SYSPET.alerts
//   data/prediction.js  brain: worried or not, and why          -> SYSPET.prediction
//   data/guard.js       guard dog: scared or not                -> SYSPET.guard
// Connected laptops: share.sh copies each friend's files into data/peers/<address>/,
// and this page reads them the same way and shows their pets under "Friends".

const REFRESH_MS = 3000;
const OFFLINE_AFTER_S = 30;      // a friend whose data is older than this is shown as offline
let lastMood = null;

// Sleeping = CPU below sleep_cpu for the whole of the last sleep_minutes (and we have that much data)
function isSleeping(rows, t, now) {
  const from = now - t.sleep_minutes * 60;
  const recent = rows.filter((r) => r.epoch >= from);
  if (recent.length === 0 || rows[0].epoch > from) return false;
  return recent.every((r) => r.cpu_pct < t.sleep_cpu);
}

// The rules, checked in priority order: the first one that matches wins.
function decideMood(s, rows, pred, guard) {
  const t = s.thresholds;
  if (guard && guard.scared) return ["scared", "guard dog saw a security event"];
  if (s.temp !== null && s.temp >= t.temp_fever) return ["feverish", `temperature ${s.temp}°C ≥ ${t.temp_fever}°C`];
  if (s.temp === null && s.zombies >= t.zombie_fever) return ["feverish", `${s.zombies} zombie processes ≥ ${t.zombie_fever} (no temperature sensor)`];
  if (s.disk_free <= t.disk_free_hungry) return ["hungry", `free disk ${s.disk_free}% ≤ ${t.disk_free_hungry}%`];
  if (s.cpu >= t.cpu_tired) return ["tired", `CPU ${s.cpu}% ≥ ${t.cpu_tired}%`];
  if (s.load1 / s.cores >= t.load_tired) return ["tired", `load ${(s.load1 / s.cores).toFixed(2)}/core ≥ ${t.load_tired}`];
  if (pred && pred.worried) return ["worried", "the brain predicts trouble"];
  if (isSleeping(rows, t, s.epoch)) return ["sleeping", `CPU < ${t.sleep_cpu}% for ${t.sleep_minutes} min`];
  return ["happy", "everything is below the warning levels"];
}

function setMetric(id, text, bad) {
  const el = document.getElementById(id);
  el.querySelector("b").textContent = text;
  el.classList.toggle("bad", !!bad);
}

function beep() {
  if (!document.getElementById("sound").checked) return;
  const ctx = new (window.AudioContext || window.webkitAudioContext)();
  const osc = ctx.createOscillator();
  osc.frequency.value = 660;
  osc.connect(ctx.destination);
  osc.start();
  osc.stop(ctx.currentTime + 0.15);
}

// one small card per connected laptop
async function refreshFriends(peers) {
  const box = document.getElementById("friends");
  document.getElementById("friends-card").classList.toggle("hidden", peers.length === 0);
  const cards = [];
  for (const address of peers) {
    const p = await loadPet(`../data/peers/${address}`);
    const div = document.createElement("div");
    div.className = "friend";
    const age = p.status ? Math.round(Date.now() / 1000 - p.status.epoch) : null;
    if (!p.status || age > OFFLINE_AFTER_S) {
      div.innerHTML = `<pre class="mini-face">(x_x)</pre><b>offline</b><span class="small"></span>`;
      div.children[2].textContent = age === null ? `${address}: no data yet` : `${address}: last seen ${age}s ago`;
    } else {
      const [mood, why] = decideMood(p.status, parseCsv(p.recent), p.prediction, p.guard);
      div.dataset.mood = mood;
      div.innerHTML = `<pre class="mini-face"></pre><b></b><span class="small"></span><span class="small"></span>`;
      div.children[0].textContent = MOODS[mood].face;
      div.children[1].textContent = `${p.status.user}@${p.status.host}: ${mood}`;
      div.children[2].textContent = why;
      div.children[3].textContent = `CPU ${p.status.cpu}% · mem ${p.status.mem}% · disk free ${p.status.disk_free}%`;
    }
    cards.push(div);
  }
  box.replaceChildren(...cards);
}

async function refresh() {
  const me = await loadPet("../data");
  const s = me.status, rows = parseCsv(me.recent), pred = me.prediction, guard = me.guard, alerts = me.alerts;
  if (!s) {
    document.getElementById("who").textContent = "waiting for the collector... (did you run ./start.sh?)";
    return;
  }
  const t = s.thresholds;

  // header: user@host must be visible in the stress-diary screenshots
  document.getElementById("pet-name").textContent = `${CREATURE.name} the SysPet`;
  document.getElementById("who").textContent = `${s.user}@${s.host} · ${s.cores} cores`;

  // mood
  const [mood, why] = decideMood(s, rows, pred, guard);
  const m = MOODS[mood];
  document.getElementById("face").textContent = m.face;
  document.getElementById("says").textContent = `“${m.says}”`;
  document.getElementById("habit").textContent = CREATURE.habit(s);
  document.getElementById("mood").textContent = mood;
  document.getElementById("why").textContent = `(${why})`;
  document.body.dataset.mood = mood;            // style.css colours the page per mood
  if (lastMood && lastMood !== mood) beep();
  lastMood = mood;

  // numbers
  setMetric("m-cpu", `${s.cpu}%`, s.cpu >= t.cpu_tired);
  setMetric("m-load", `${s.load1}`, s.load1 / s.cores >= t.load_tired);
  setMetric("m-mem", `${s.mem}%`, false);
  setMetric("m-disk", `${s.disk_free}%`, s.disk_free <= t.disk_free_hungry);
  setMetric("m-temp", s.temp === null ? "n/a" : `${s.temp}°C`, s.temp !== null && s.temp >= t.temp_fever);
  setMetric("m-net", `${s.net_kbps} KB/s`, false);
  setMetric("m-zombies", `${s.zombies}`, s.zombies >= t.zombie_fever);
  const age = Math.round(Date.now() / 1000 - s.epoch);
  document.getElementById("updated").textContent = `updated ${age}s ago · a new line every ${s.interval}s`;

  // brain
  document.getElementById("prediction").textContent = pred
    ? `${pred.worried ? "⚠ " : ""}${pred.reason}` : "no prediction yet";

  // last 5 alerts, newest first
  const lines = (alerts || "").trim().split("\n").filter(Boolean).slice(-5).reverse();
  const ul = document.getElementById("alerts");
  ul.innerHTML = "";
  if (lines.length === 0) ul.innerHTML = "<li>none yet</li>";
  for (const line of lines) {
    const [time, level, metric, msg] = line.split("|");
    const li = document.createElement("li");
    li.className = level.toLowerCase();
    li.textContent = `${time.slice(11, 19)}  ${level}  ${metric}: ${msg}`;
    ul.appendChild(li);
  }

  // on-screen alert banner for a fresh WARN / SECURITY / PREDICT line (last 60 s)
  const banner = document.getElementById("banner");
  const fresh = lines.find((l) => {
    const [time, level] = l.split("|");
    return level !== "OK" && Date.now() - Date.parse(time) < 60000;
  });
  banner.classList.toggle("hidden", !fresh);
  if (fresh) banner.textContent = `ALERT: ${fresh.split("|").slice(1).join(" · ")}`;

  await refreshFriends(s.peers || []);
}

// refresh, then wait, then refresh again (never two refreshes at the same time,
// because loadPet uses the one global SYSPET object)
async function loop() {
  await refresh();
  setTimeout(loop, REFRESH_MS);
}
loop();
