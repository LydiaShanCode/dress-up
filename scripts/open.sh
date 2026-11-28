#!/usr/bin/env bash
# Start the Dress Up dev server if it isn't running, then open it in the browser.
# Safe to run any time: if it's already up, it only opens the page.
set -u
cd "$(dirname "$0")/.."
PORT=5173
URL="http://localhost:$PORT"
LOG="captures/dev.log"

is_dress_up() { curl -s --max-time 2 "$URL" 2>/dev/null | grep -q "<title>Dress Up"; }

if is_dress_up; then
  echo "Already running."
else
  if curl -s --max-time 2 -o /dev/null "$URL"; then
    echo "Port $PORT is used by something else, not Dress Up. Stop it and run this again." >&2
    exit 1
  fi
  [ -f .env ] || echo "Note: no .env file, so new items can't be rendered (needs GEMINI_API_KEY)."
  mkdir -p captures
  nohup npx vite --port "$PORT" --strictPort > "$LOG" 2>&1 &
  disown 2>/dev/null || true
  for _ in $(seq 1 40); do
    is_dress_up && break
    sleep 0.5
  done
  if ! is_dress_up; then
    echo "The server didn't start. Last log lines:" >&2
    tail -8 "$LOG" >&2
    exit 1
  fi
  echo "Started."
fi

# Anything unfinished from last time resumes on its own; say so if there is any.
PENDING=$(curl -s --max-time 2 "$URL/api/garment/jobs" | python3 -c "import json,sys
try: print(sum(1 for j in json.load(sys.stdin)['jobs'] if j['status'] in ('queued','generating','cutting')))
except Exception: print(0)")
[ "${PENDING:-0}" -gt 0 ] && echo "$PENDING item(s) still rendering."

open "$URL"
echo "Opened $URL"
