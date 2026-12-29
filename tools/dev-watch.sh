#!/bin/sh
# tools/dev-watch.sh - rebuild/restart a Blood command when source files change.
#
# Workaround for missing built-in live backend reloading (#14): watches .blood files
# and restarts the given command on changes. Requires inotifywait (Linux) or fswatch (macOS).
#
# Usage:
#   tools/dev-watch.sh . blood run
#   tools/dev-watch.sh apps/myapp blood run -p myapp
set -eu

if [ $# -lt 2 ]; then
  echo "usage: $0 <watch-dir> <command...>" >&2
  exit 2
fi

dir=$1
shift

run_cmd() {
  "$@" &
  pid=$!
  echo "[dev-watch] started pid=$pid: $*" >&2
  printf '%s\n' "$pid"
}

kill_cmd() {
  pid=$1
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    echo "[dev-watch] stopped pid=$pid" >&2
  fi
}

pid=$(run_cmd "$@")

cleanup() {
  kill_cmd "$pid"
}
trap cleanup INT TERM EXIT

if command -v inotifywait >/dev/null 2>&1; then
  while inotifywait -q -r -e close_write,create,delete,move --include '.*\.blood$' "$dir"; do
    echo "[dev-watch] change detected, restarting..." >&2
    kill_cmd "$pid"
    pid=$(run_cmd "$@")
  done
elif command -v fswatch >/dev/null 2>&1; then
  fswatch -o -r -e '.*' -i '.*\.blood$' "$dir" | while read -r _; do
    echo "[dev-watch] change detected, restarting..." >&2
    kill_cmd "$pid"
    pid=$(run_cmd "$@")
  done
else
  echo "[dev-watch] error: install inotifywait (inotify-tools) or fswatch" >&2
  exit 1
fi
