# Syncing Antigravity Skills Between macOS & Linux via GitHub

Antigravity chat histories are local and do not cloud-sync across machines.
Syncing `$HOME/.gemini/config/skills/` via a **public GitHub repo** keeps both
machines identical with zero chat copy-pasting.

> **Public-repo hygiene**: Keep secrets and machine-local overrides out of
> `$HOME/.gemini/config/skills/`. Put any machine-specific overrides in
> `$HOME/.gemini/config/agy-codex.env` (outside the skills repo).

## 1. Push from macOS (one-time)

```bash
cd "$HOME/.gemini/config/skills"
git init
git add .
git commit -m "Add Antigravity agy-codex-workflow and curated skills"
git remote add origin https://github.com/FrancisCheng777/agy-skills.git
git branch -M main
git push -u origin main
```

## 2. Clone on Company Linux (one-time)

```bash
mkdir -p "$HOME/.gemini/config"
git clone https://github.com/FrancisCheng777/agy-skills.git "$HOME/.gemini/config/skills"
cp "$HOME/.gemini/config/skills/agy-codex-workflow/references/GEMINI.md" "$HOME/.gemini/GEMINI.md"
```

Future sync on either machine is just `git pull` / `git push` (re-copy `GEMINI.md` only if you changed global rules).

## 3. First-Time Check on Company Linux

```bash
which codex && codex --version
bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" models
python3 "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/opus_review.py" --show-config
```
