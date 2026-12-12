# Decision log

For each main component: the options, our choice, and why, in our own words.
Some questions to answer for each component are listed below.

## Senses (collector)
- How to measure CPU %: `top -bn1`, or the difference between two readings of `/proc/stat`? Our choice and why: TODO
- How to measure disk: which filesystem does `df` measure inside a container? TODO
- History format and size: CSV or JSON Lines? What happens when the file grows? TODO

## Face (web)
- Where is the mood decided: in bash, or in the page's JavaScript? TODO
- The priority order when two moods are true at once (Scared > Feverish > Hungry > Tired > Worried > Sleeping > Happy): TODO
- Polling every 3 s vs other options: TODO

## Brain
- Moving average vs linear trend vs both: TODO
- How big the window is, and why it fits our data (link to stress-diary lines): TODO
- Why CPU needs an extra condition (2 standard deviations above normal): TODO

## Guard dog
- Which checks, and what each one protects against: TODO
- Running as a normal user, not root (what can it still read, and what can't it?): TODO
- False positives we saw and how we handled them (for example, young processes, or `yes` in the allowlist): TODO

## Running without Docker (the TA said Docker is not required)
- Background loops started by start.sh with their pids in logs/pids, vs other ways (systemd, cron): TODO
- Data as .js files loaded by <script> tags, so the page works from disk without a web server: TODO

## Connected laptops
- Options: copy files with scp over ssh, a small web server on each laptop, or a shared folder. Our choice and why: TODO
- Security: ssh keys instead of passwords, and the guard dog watching failed logins: TODO
