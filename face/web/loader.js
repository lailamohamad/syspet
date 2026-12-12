// SysPet - loads the data files written by the bash scripts.
// The page is opened straight from disk (file://), with no web server. A browser blocks fetch()
// for such pages, but it still allows <script src="...">. So every data file is a small
// JavaScript file (for example  SYSPET.status = {...};)  and we load it as a script tag.

function loadScript(src) {
  return new Promise((resolve) => {
    const el = document.createElement("script");
    el.src = `${src}?t=${Date.now()}`;          // ?t= makes the browser read the new version
    el.onload = () => { el.remove(); resolve(true); };
    el.onerror = () => { el.remove(); resolve(false); };   // missing file: just no data
    document.head.appendChild(el);
  });
}

// Loads all the files of one pet (ours: "../data", a friend's: "../data/peers/<address>").
// The files all write into the global SYSPET object, so we load one pet at a time.
async function loadPet(dir) {
  window.SYSPET = {};
  for (const name of ["status", "recent", "alerts", "prediction", "guard"]) {
    await loadScript(`${dir}/${name}.js`);
  }
  return window.SYSPET;
}

// "iso_time,epoch,..." CSV text -> list of objects; NA becomes null
function parseCsv(text) {
  if (!text) return [];
  const [head, ...lines] = text.trim().split("\n");
  const keys = head.split(",");
  return lines.map((l) => {
    const v = l.split(",");
    const row = {};
    keys.forEach((k, i) => (row[k] = k === "iso_time" ? v[i] : (v[i] === "NA" ? null : Number(v[i]))));
    return row;
  });
}
