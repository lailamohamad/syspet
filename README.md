# SysPet: TODO creature name

> Your computer has feelings. SysPet is a small monitoring system that shows the health of your
> machine as a creature on a web page. It uses Bash, awk, `/proc`, `/sys`, and HTML, CSS and
> JavaScript. No Docker and no Python.

## Team and owners

| Part | Branch | Owner | Files |
|---|---|---|---|
| The senses (collect and log) | `senses` | Malak | `collector/collect.sh`, `evidence/stress-diary/experiment.sh` |
| The face and skeleton (web, start/stop, connected laptops) | `face` | Laila | `web/`, `start.sh`, `stop.sh`, `share.sh` |
| The brain (predict) | `brain` | Malak | `brain/predict.sh` |
| The guard dog (protect) | `guard-dog` | Laila | `guard/guard.sh`, `guard/allowlist.txt` |

| Mood | Face | Drawn by |
|---|---|---|
| Happy | TODO | TODO |
| Tired | TODO | TODO |
| Hungry | TODO | TODO |
| Feverish | TODO | TODO |
| Scared | TODO | TODO |
| Worried | TODO | TODO |
| Sleeping | TODO | TODO |

## Run it

Needs Ubuntu, Kali, WSL or a VM. Every command it uses is already installed on Ubuntu.

```bash
cd syspet
chmod +x *.sh */*.sh evidence/stress-diary/*.sh   # once
./start.sh                       # starts the collector, brain and guard in the background
# open web/index.html in a browser (start.sh prints the full path)
tail -f logs/brain.log           # the brain prints its prediction with a reason
./stop.sh
```

Optional, for a real CPU temperature on a laptop: `sudo apt install lm-sensors`.
The temperature is never random. It comes from `/sys/class/thermal`, `/sys/class/hwmon` or `sensors`.
If none of them exists (a VM), it shows as `n/a`, and Feverish uses the extra metric (zombie processes) instead.

## Make the pet change mood (the demo)

| Mood | How |
|---|---|
| Tired | `for i in $(seq $(nproc)); do yes > /dev/null & done`, then `killall yes` |
| Hungry | `fallocate -l 1G big.tmp` (use a size that crosses YOUR threshold), then `rm big.tmp` |
| Scared | run an unknown busy process for 30 s or more: `sha256sum /dev/zero` (Ctrl+C to stop), or a wrong ssh password from the other laptop |
| Sleeping | leave the machine idle for `SLEEP_MINUTES` |
| Worried | a slowly falling disk: `for i in $(seq 20); do fallocate -l 500M f$i.tmp; sleep 30; done`, then `rm f*.tmp`. Pick sizes that reach your threshold within 30 minutes |
| Feverish | real heat, or in a VM the extra metric (zombie processes) |

`yes` is in `guard/allowlist.txt` on purpose, so the CPU test shows **Tired** and not **Scared**.

## How it fits together

```
 /proc /sys df sensors ──> collector/collect.sh ──> data/history.csv  (the log, one line every INTERVAL s)
                                │                   data/alerts.log   (time|LEVEL|metric|message)
                                │                   data/status.js, recent.js, alerts.js ──┐
                                ▼                                                          │
                     brain/predict.sh ──> data/prediction.js, predictions.log ─────────────┤
                                                                                           ├──> web/index.html
 auth.log, ss, ps, sha256sum ──> guard/guard.sh ──> data/guard.js, guard-events.log ───────┤    web/report.html
                                                                                           │
 other laptop (scp over ssh) ──> share.sh ──> data/peers/<address>/*.js ───────────────────┘
```

- The page is opened from disk with no web server. Browsers block `fetch()` for local files but
  allow `<script>` tags, so the scripts write their data as small `.js` files, for example
  `SYSPET.status = {...};`. `web/loader.js` loads them again every 3 seconds.
- `app.js` decides the mood with `decideMood()`. The rules are checked in this order, and the first one
  that matches wins: Scared > Feverish > Hungry > Tired > Worried > Sleeping > Happy.
- All thresholds live in **one file**: `config/syspet.env`.

## Two connected laptops

Each laptop runs its own SysPet, and the page shows the other laptop's pet under **Friends**.

1. Put both laptops on the same Wi-Fi or a phone hotspot. University Wi-Fi often blocks laptop-to-laptop traffic.
2. On **both** laptops:
   ```bash
   sudo apt install openssh-server        # lets the other laptop copy our files
   hostname -I                            # our address, e.g. 192.168.1.20
   ```
3. On laptop A, run this once so A can copy from B without typing a password:
   ```bash
   ssh-keygen                  # press Enter for every question
   ssh-copy-id mona@192.168.1.20      # B's user and address
   ```
   Do the same on B, with A's user and address.
4. In `config/syspet.env` on A, set `PEERS="mona@192.168.1.20"`. On B, set A's user and address.
   The project must be in `~/syspet` on both laptops, or change `PEER_DIR`.
5. Run `./stop.sh && ./start.sh` on both. `start.sh` also starts `share.sh` when `PEERS` is set.

`share.sh` copies the friend's `data/*.js` every 5 seconds with `scp`. A friend whose data is
older than 30 seconds shows as `(x_x) offline`. `logs/share.log` says which laptop it can't reach.
A wrong ssh password from the other laptop is a real failed login, so the guard dog makes the pet **Scared**.

**WSL 2:** other laptops can't reach WSL directly. Turn on mirrored networking: put
`[wsl2]` and `networkingMode=mirrored` in `%UserProfile%\.wslconfig`, then run `wsl --shutdown`.
Also start ssh with `sudo service ssh start`.

## Ready for the live change (where to edit)

| TA asks for... | Edit |
|---|---|
| change the log interval | `INTERVAL` in `config/syspet.env`, then `./stop.sh && ./start.sh` |
| change a threshold | `config/syspet.env`, then restart |
| add a new mood | a face in `web/faces.js` (`MOODS`) + one `if` line in `decideMood()` in `web/app.js` |
| alert on a new metric | in `collector/collect.sh`: a `read_...` function, a column in `HEADER` and the `echo` line, a `check` line, and a field in `status.js` |
| the pet sleeps after midnight | in `decideMood()`: `if (new Date().getHours() < 6) return ["sleeping", "it is after midnight"];` |
| a new guard check | a `check_...` function in `guard/guard.sh` that calls `event`, then add it to the main loop |
| add a third laptop | add `user@address` to `PEERS` (separated by spaces), then restart |

The page reloads its data by itself. After editing a `.js` or `.css` file, press F5 in the browser.

## Repository layout

```
syspet/
├── collector/collect.sh          (senses)
├── brain/predict.sh              (brain)
├── guard/guard.sh, allowlist.txt (guard dog)
├── web/                          index.html, report.html, loader.js, app.js, faces.js, report.js, style.css   (face)
├── start.sh  stop.sh  share.sh   (face and skeleton)
├── config/syspet.env             (all settings)
├── DESIGN.md  AI_LOG.md  README.md  CHECKLIST.md
└── evidence/                     stress-diary/, bug-stories.md, decisions.md
```
