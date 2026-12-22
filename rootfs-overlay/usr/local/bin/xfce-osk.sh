#!/bin/sh
if pgrep -x matchbox-keyboard >/dev/null 2>&1; then
  killall -q matchbox-keyboard
else
  matchbox-keyboard >/dev/null 2>&1 &
  WID=$(xdotool search --sync --onlyvisible --name "Keyboard" 2>/dev/null | head -n 1)
  if [ -n "$WID" ]; then
    xdotool windowmove "$WID" 10 1310 windowsize "$WID" 700 240
  fi
fi
