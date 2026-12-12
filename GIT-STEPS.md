# Git steps: one branch per member (like the last lab)

The zip has 5 folders:

| Folder | Who | Goes on branch |
|---|---|---|
| `main/` | the team leader | `main` (the skeleton: README, DESIGN, config, evidence templates) |
| `senses/` | owner of the senses | `senses` |
| `face/` | owner of the face and skeleton | `face` |
| `brain/` | owner of the brain | `brain` |
| `guard-dog/` | owner of the guard dog | `guard-dog` |

Each part folder has the same layout as the project, so you copy what's **inside** it into the repository folder.

---

## Step 1: the team leader creates the repository

1. On GitHub, click **New repository**, name it `syspet`, make it **Private**, and leave it empty.
2. Add the other members and the TA under **Settings → Collaborators**.
3. On your laptop:
```bash
git config --global user.name  "Your Name"
git config --global user.email "you@example.com"

cp -r main ~/syspet          # the skeleton becomes the project folder
cd ~/syspet
git init -b main
git add .
git commit -m "Project skeleton: README, DESIGN, config, evidence templates"
git remote add origin https://github.com/<leader>/syspet.git
git push -u origin main
```

## Step 2: every member, including the leader for their own part

```bash
git config --global user.name  "Your Name"          # once per laptop
git config --global user.email "you@example.com"

git clone https://github.com/<leader>/syspet.git ~/syspet   # the leader already has it
cd ~/syspet
git checkout -b senses          # YOUR branch: senses / face / brain / guard-dog
```

Copy your part in. For example, the senses owner runs:
```bash
cp -r ~/Downloads/syspet-parts/senses/. ~/syspet/
```

Read it, run it, and understand it. To test your part alone before `face` (start.sh) is merged:
`bash collector/collect.sh` (or `brain/predict.sh --once`, `guard/guard.sh --once`). Stop it with Ctrl+C. Then commit in **small steps** that you can explain, not one huge commit:
```bash
git add collector/collect.sh
git commit -m "senses: read CPU, memory, disk and write history.csv"
git push -u origin senses
```

## Step 3: pull request, reviewed by another member

1. On GitHub, go to **Pull requests → New**, with base `main` and compare `senses`.
2. Pick **another member** as reviewer. They read it, comment, and approve.
3. Click **Merge**.
4. Everyone runs this to get the merged work:
```bash
git checkout main && git pull
git checkout senses && git merge main      # bring main's new work into your branch
```

## Step 4: keep working on your own branch for 3 or more weeks

Each real change is one commit on your branch, for example:
- thresholds from your stress diary
- your creature's faces
- a bug fix (add it to `evidence/bug-stories.md`)
- the stress diary files

Then open a new pull request and get a review. The brief needs **15+ meaningful commits over 3+ weeks**,
nothing committed straight to `main`, and no single huge commit at the end.

## Checking that it looks right
```bash
git log --oneline --graph --all     # you should see 4 branches merging into main
```

## In Sourcetree (Windows/Mac)
The same steps with buttons: **Clone** → **Branch** (name `senses`) → copy the files → **Stage** → **Commit** →
**Push** → open the pull request on GitHub.
