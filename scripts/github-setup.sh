#!/bin/sh
# One-time: create the five GitHub repos (ADR-015), add them as remotes, push main, and record the URLs in repos.json.
# Run it yourself from the umbrella root in Git Bash, after `gh auth login`. It is idempotent: a repo that already
# has an `origin` remote is skipped.
#
#   sh scripts/github-setup.sh                 # dry run: prints what it would do
#   sh scripts/github-setup.sh --apply         # private repos (default)
#   sh scripts/github-setup.sh --apply --public
#   sh scripts/github-setup.sh --apply --push-tags   # also push the umbrella's contract release tags (contracts/v*), not the wp/* base tags
set -eu

apply=0; visibility=private; push_tags=0
for a in "$@"; do
  case "$a" in
    --apply) apply=1 ;;
    --public) visibility=public ;;
    --push-tags) push_tags=1 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

run() { if [ "$apply" -eq 1 ]; then echo "+ $*"; "$@"; else echo "would run: $*"; fi; }

cd "$(git rev-parse --show-toplevel)"
[ -f repos.json ] || { echo "run from the pp-platform umbrella root" >&2; exit 1; }
command -v gh >/dev/null || { echo "gh is not installed" >&2; exit 1; }
if gh auth status >/dev/null 2>&1; then
  user=$(gh api user --jq .login)
elif [ "$apply" -eq 0 ]; then
  user="<your-github-user>"; echo "(not logged in to gh; dry run uses a placeholder user)"
else
  echo "not logged in: run 'gh auth login' first" >&2; exit 1
fi
echo "GitHub user: $user   visibility: $visibility   mode: $([ "$apply" -eq 1 ] && echo apply || echo dry-run)"

# name|folder for the umbrella and every domain repo in repos.json
list=$(node -e '
const m = require("./repos.json");
console.log([`${m.umbrella.name}|.`, ...m.repos.map(r => `${r.name}|${r.folder}`)].join("\n"));')

echo "$list" | while IFS='|' read -r name folder; do
  if git -C "$folder" remote get-url origin >/dev/null 2>&1; then
    echo "skip    $name ($folder already has origin: $(git -C "$folder" remote get-url origin))"
    continue
  fi
  branch=$(git -C "$folder" symbolic-ref --short -q HEAD || echo detached)
  if [ "$branch" != "main" ]; then
    echo "stop    $name ($folder is on $branch; switch it to main first)" >&2; exit 1
  fi
  if [ -n "$(git -C "$folder" status --porcelain)" ]; then
    echo "stop    $name ($folder has uncommitted changes)" >&2; exit 1
  fi
  run gh repo create "$user/$name" "--$visibility" --source "$folder" --remote origin --push \
      --description "Paper-trading platform: $name"
done

# Record the URLs in repos.json (domain repos only; the umbrella is where you cloned from).
if [ "$apply" -eq 1 ]; then
  node -e '
const fs = require("fs"); const { execFileSync } = require("child_process");
const m = JSON.parse(fs.readFileSync("repos.json", "utf8"));
for (const r of m.repos) r.url = execFileSync("git", ["-C", r.folder, "remote", "get-url", "origin"], { encoding: "utf8" }).trim();
fs.writeFileSync("repos.json", JSON.stringify(m, null, 2) + "\n");'
  if [ -n "$(git status --porcelain repos.json)" ]; then
    run git add repos.json
    run git commit -m "chore(repos): record GitHub URLs in repos.json"
    run git push
  fi
else
  echo "would run: write each domain repo's origin URL into repos.json, then commit and push it"
fi

if [ "$push_tags" -eq 1 ]; then
  run git push origin "refs/tags/contracts/*"
fi

echo "done. Check with: make status"
