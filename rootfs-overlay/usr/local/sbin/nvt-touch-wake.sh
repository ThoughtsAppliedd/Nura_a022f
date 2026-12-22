#!/bin/sh
TSP_DIR="/sys/devices/virtual/sec/tsp"
[ -d "$TSP_DIR" ] || TSP_DIR=$(dirname "$(find /sys -path "*/sec/tsp/cmd" 2>/dev/null | head -n 1)")
TSP_CMD="$TSP_DIR/cmd"
BL_FILE="/sys/class/backlight/panel/brightness"
STATE_DIR="/run/a02-power"

mkdir -p "$STATE_DIR"
chown user:user "$STATE_DIR" 2>/dev/null || true
chmod 775 "$STATE_DIR"

get_xauth() {
  pid=$(pgrep -u user xfce4-session 2>/dev/null | head -n 1)
  if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
    xa=$(tr '\0' '\n' < "/proc/$pid/environ" | grep '^XAUTHORITY=' | cut -d= -f2-)
    [ -r "$xa" ] && { echo "$xa"; return; }
  fi
  for f in /home/user/.Xauthority /var/run/lightdm/root/:0; do
    [ -r "$f" ] && { echo "$f"; return; }
  done
}

wake_touch() {
  sleep 0.35
  [ -w "$TSP_CMD" ] || return 0
  for _ in $(seq 1 15); do
    if echo "check_connection" > "$TSP_CMD" 2>/dev/null; then
      break
    fi
    sleep 0.3
  done
}

prev_bl=$(cat "$BL_FILE" 2>/dev/null || echo 128)
prev_dpms="On"
tick=0

while true; do
  if [ -f "$STATE_DIR/wake_tsp" ]; then
    rm -f "$STATE_DIR/wake_tsp"
    wake_touch
    prev_dpms="On"
  fi

  tick=$((tick + 1))
  if [ "$tick" -ge 5 ]; then
    tick=0
    cur_bl=$(cat "$BL_FILE" 2>/dev/null || echo 128)
    if [ "$prev_bl" = "0" ] && [ "$cur_bl" != "0" ]; then
      rm -f "$STATE_DIR/asleep"
      wake_touch
    fi
    prev_bl="$cur_bl"

    xa=$(get_xauth)
    cur_dpms=$(DISPLAY=:0 XAUTHORITY="$xa" xset q 2>/dev/null | awk '/Monitor is/ {print $3}')
    if [ -n "$cur_dpms" ]; then
      if [ "$prev_dpms" != "On" ] && [ "$cur_dpms" = "On" ]; then
        rm -f "$STATE_DIR/asleep"
        wake_touch
      fi
      prev_dpms="$cur_dpms"
    fi
  fi

  sleep 0.1
done
