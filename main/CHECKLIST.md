# CHECKLIST: the project brief and the grading rubric, item by item

✅ = done in the code   📝 = template ready, **your team must fill it** (these marks need your own work)

## Grading rubric (20 marks)

| Item | Marks | Status | Where / what to do |
|---|---|---|---|
| Demo: start it, then a live mood change | 3 | ✅ | `./start.sh`, open `web/index.html`, then run `yes > /dev/null &` → Tired. See README "Make the pet change mood" |
| Live change task | 5 | ✅ + 📝 | the README table "Ready for the live change" lists where to edit. **Practise each one before the discussion** |
| Explain-a-line (individual) | 5 | 📝 | every owner must know every line of their file. The comments in the code explain the why |
| The four parts (0.75 each) | 3 | ✅ | senses `collector/`, face `web/` + start/stop/share, brain `brain/`, guard `guard/` |
| Evidence pack | 2 | 📝 | `evidence/stress-diary/` (run `experiment.sh` on EACH laptop + screenshots), `bug-stories.md` (3 real bugs), `decisions.md` (your words) |
| Git: branches, PRs, history | 1 | 📝 | follow `GIT-STEPS.md`: one branch per member, pull requests reviewed by another member, 15+ commits over 3+ weeks |
| Creativity: unique creature, faces, personality | 1 | 📝 | register the creature with the TA, every member draws faces in `web/faces.js`, habit + way of talking in `DESIGN.md` C |

## Minimum version (from the brief)

| # | Requirement | Status | Where |
|---|---|---|---|
| 1 | a collector writes one log line every N seconds | ✅ | `collector/collect.sh` → `data/history.csv`, N = `INTERVAL` |
| 2 | a web page (HTML, CSS, JS) shows the face, live numbers and the last 5 alerts | ✅ | `web/index.html`, `app.js`, `style.css` |
| 3 | an alert when a threshold is crossed (screen + alerts.log) | ✅ | `check()` in collect.sh → `data/alerts.log` + red banner on the page + `logs/collector.log` |
| 4 | the brain prints a prediction with a reason | ✅ | `brain/predict.sh` → `logs/brain.log`, `data/predictions.log`, "Brain says" on the page |
| 5 | at least 2 guard-dog checks | ✅ (4) | failed logins, new listening ports, unknown high-CPU processes, changed files (sha256sum) |
| 6 | runs on a clean machine (TA: Docker not required) | ✅ | `./start.sh` uses only commands Ubuntu already has |
| 7 | an HTML report of the last hour, styled with CSS | ✅ | `web/report.html`: chart, min/avg/max table, alerts, time over thresholds, print to PDF |

## The seven moods (section 2)

| Mood | Rule | Where |
|---|---|---|
| Happy | nothing below is true | `decideMood()` in `web/app.js` |
| Tired | CPU % or load per core ≥ threshold | collector numbers + `decideMood()` |
| Hungry | free disk ≤ threshold | collector + `decideMood()` |
| Feverish | REAL temperature ≥ threshold. With no sensor (VM): zombie processes ≥ threshold | `read_temp()` reads `/sys` and `sensors`, never random |
| Scared | any guard-dog event in the last `SCARED_SECONDS` | `guard/guard.sh` → `data/guard.js` |
| Worried | the brain predicts a threshold crossing in the next 30 minutes | `brain/predict.sh` → `data/prediction.js` |
| Sleeping | CPU below `SLEEP_CPU` for `SLEEP_MINUTES` | `isSleeping()` in `web/app.js` |

## Design choices (section 4): `DESIGN.md`

| | Status |
|---|---|
| A. Log format | ✅ default CSV with a header; 📝 write why |
| B. Thresholds from the stress diary | 📝 **the values in config/syspet.env are placeholders** |
| C. Personality | 📝 |
| D. Extra metric | ✅ zombie processes; 📝 write why |
| E. Report style | ✅ default; 📝 your changes |

## Other files the brief asks for

| File | Status |
|---|---|
| `README.md` with the owner of each part and who drew each face | 📝 fill in the names |
| `AI_LOG.md` | 📝 first entry written, fill in what you kept and changed, and add every later use |

## Extra (bonus ideas)
- ✅ sound on the page when the mood changes (checkbox)
- ✅ two connected laptops: each page shows the other laptop's pet (`share.sh`)
