#!/bin/sh
STATE_DIR="/run/a02-power"
mkdir -p "$STATE_DIR" 2>/dev/null || true

if [ -f "$STATE_DIR/asleep" ]; then
  rm -f "$STATE_DIR/asleep"
  touch "$STATE_DIR/wake_tsp"
  exit 0
fi

touch "$STATE_DIR/asleep"
sleep 0.25
DISPLAY=:0 xset +dpms
DISPLAY=:0 xset dpms force off
