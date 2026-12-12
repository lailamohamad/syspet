# DESIGN.md: our team's choices

Decide these before writing code. You may change them later, and Git will show the history.
The values below are the **defaults in the starter code**. Replace them with your own
choices, and write the reasons in your own words.

## A. Log format
Default in the code: a CSV file with a header line, one line every `INTERVAL` seconds.

```
iso_time,epoch,cpu_pct,load1,mem_used_pct,disk_free_pct,temp_c,net_kbps,zombies
2026-12-12T18:11:41+02:00,1797091901,99.5,0.28,3.9,83,NA,0.0,0
```
- `epoch` lets the brain do time arithmetic; `iso_time` is for humans.
- `NA` means "no value" (for example, no temperature sensor in a VM). It is never a random number.
- Alerts use a separate pipe format: `time|LEVEL|metric|message`.

Our choice and why: TODO

## B. Thresholds (from our stress diary)
| Metric | Idle on our machines | Under stress | Our threshold | Why |
|---|---|---|---|---|
| CPU % (Tired) | TODO | TODO | TODO | TODO, e.g. "idles at 8%, so tired starts at 70%" |
| Load per core (Tired) | TODO | TODO | TODO | TODO |
| Free disk % (Hungry) | TODO | TODO | TODO | TODO |
| Temperature °C (Feverish) | TODO | TODO | TODO | TODO |
| Extra metric (Feverish in a VM) | TODO | TODO | TODO | TODO |
| Sleeping: CPU % for N minutes | TODO | - | TODO | TODO |

Copy the final values into `config/syspet.env`.

## C. Personality
- Name: TODO (registered with the TA on: TODO)
- What it is: TODO (a cat, a robot, a camel...)
- How it talks: TODO
- One habit: TODO (the default in `faces.js` is "sneezes when the network is busy", so change it)

## D. Extra metric
Default: **zombie processes** (processes in state `Z` in `/proc/*/status`). The extra metric
drives Feverish when there is no temperature sensor.
Our choice, its mood and why: TODO

## E. Report style
Default: `report.html` shows an SVG line chart of CPU and memory with the threshold line, a
min/avg/max table, the alerts of the last hour, and the time spent over each threshold.
It can be printed or saved as a PDF.
Our changes: TODO
