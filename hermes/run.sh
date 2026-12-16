#!/usr/bin/env bash
# Runs every job in hermes/jobs/ through your local model (hermes-local)
# and saves each answer to hermes/out/<job>.md for Claude to review.
# You can watch everything live in the terminal while it runs.
#
#   bash hermes/run.sh            # run all jobs that don't have output yet
#   bash hermes/run.sh 01-enemies # run (or re-run) one job
set -euo pipefail
cd "$(dirname "$0")"

# Run inside a tmux session called "cardadv-hermes", so you can detach
# (Ctrl-b d) and watch again later with:  tmux attach -t cardadv-hermes
if [ -z "${TMUX:-}" ] && command -v tmux >/dev/null; then
  exec tmux new-session -A -s cardadv-hermes "bash $(pwd)/run.sh $*; echo; read -rp 'Press Enter to close'"
fi
mkdir -p out

if [ $# -gt 0 ]; then jobs=("jobs/$1.md"); else jobs=(jobs/*.md); fi
total=${#jobs[@]}; i=0
for job in "${jobs[@]}"; do
  i=$((i + 1))
  name=$(basename "$job" .md)
  if [ $# -eq 0 ] && [ -s "out/$name.md" ]; then
    echo "[$i/$total] $name: already done, skipping"; continue
  fi
  printf '\n\033[1;35m[%d/%d] %s\033[0m  (%s)\n' "$i" "$total" "$name" "$(date +%H:%M:%S)"
  echo "----- prompt -----"; head -n 5 "$job"; echo "..."
  echo "----- answer -----"
  start=$(date +%s)
  hermes-local -z "$(cat "$job")" --usage-file "out/$name.usage.json" | tee "out/$name.md"
  printf '\033[1;32mdone in %ss -> hermes/out/%s.md\033[0m\n' "$(( $(date +%s) - start ))" "$name"
done
echo; echo "All jobs finished. Tell Claude they're ready."
