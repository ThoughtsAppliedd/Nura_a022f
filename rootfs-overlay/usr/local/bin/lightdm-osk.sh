#!/bin/sh
(
  export DISPLAY=:0
  export XAUTHORITY=/var/run/lightdm/root/:0
  matchbox-keyboard >/dev/null 2>&1 &
  WID=$(xdotool search --sync --onlyvisible --name "Keyboard" 2>/dev/null | head -n 1)
  if [ -n "$WID" ]; then
    xdotool windowmove "$WID" 10 1310 windowsize "$WID" 700 240
  fi
) </dev/null >/dev/null 2>&1 &
