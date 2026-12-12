# Stress diary

Every member does at least 3 experiments (CPU, disk, memory) on their OWN machine.
Run the helper from the `syspet/` folder while `./start.sh` is running:

```bash
./evidence/stress-diary/experiment.sh cpu  <your-name>
./evidence/stress-diary/experiment.sh disk <your-name>
./evidence/stress-diary/experiment.sh mem  <your-name>
```

It writes `evidence/stress-diary/<your-name>/<kind>-<time>.md` with the commands, the times,
the matching history lines and the alerts. During each run, YOU add:
- a screenshot of the pet changing mood (the page shows user@host at the top; keep it visible)
- a few sentences in your own words about what you saw and which threshold it suggests
