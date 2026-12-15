#!/usr/bin/env bash
# Active-session Hardware <-> Software sync watcher with exponential backoff.
# Polls `origin/main` (60s -> 120s -> 240s -> 480s -> 600s cap) and exits as soon
# as new remote commits appear so background agent runners wake up immediately.
set -euo pipefail

BASE="$(git rev-parse HEAD)"
DELAY="${SYNC_INIT_DELAY_S:-60}"
MAX_DELAY="${SYNC_MAX_DELAY_S:-600}"

while true; do
  sleep "$DELAY"
  git fetch -q origin main 2>/dev/null || continue
  REMOTE="$(git rev-parse FETCH_HEAD 2>/dev/null || echo "$BASE")"
  if [ "$REMOTE" != "$BASE" ]; then
    echo "NEW_REMOTE_COMMITS (${BASE:0:7}..${REMOTE:0:7}):"
    git log --oneline "${BASE}..${REMOTE}"
    exit 0
  fi
  DELAY=$(( DELAY * 2 ))
  if [ "$DELAY" -gt "$MAX_DELAY" ]; then
    DELAY="$MAX_DELAY"
  fi
done
