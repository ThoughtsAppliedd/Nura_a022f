#!/bin/sh

if [ -d /sys/class/net/wlan0 ]; then
  ip link set wlan0 up
  exit 0
fi

if [ ! -e /dev/mapper/vendor ] || [ ! -e /dev/mapper/system ]; then
  python3 - << 'PYEOF'
import os, struct, subprocess

with open("/dev/mmcblk0p43", "rb") as f:
    buf = f.read(65536)

off = buf.find(b"\x30\x50\x4c\x41")
if off == -1:
    raise RuntimeError("LP metadata header not found on /dev/mmcblk0p43")

hdr_size = struct.unpack_from("<I", buf, off + 8)[0]
p_off, p_num, p_ent = struct.unpack_from("<III", buf, off + 0x50)
e_off, e_num, e_ent = struct.unpack_from("<III", buf, off + 0x5c)
tbl = off + hdr_size
extents = [struct.unpack_from("<QIQI", buf, tbl + e_off + i * e_ent)[:3] for i in range(e_num)]

for i in range(p_num):
    raw_name, _, first_e, num_e, _ = struct.unpack_from("<36sIIII", buf, tbl + p_off + i * p_ent)
    name = raw_name.split(b"\x00", 1)[0].decode("ascii", "ignore")
    if name in ("vendor", "system") and not os.path.exists(f"/dev/mapper/{name}"):
        lines, cur = [], 0
        for j in range(first_e, first_e + num_e):
            num_sec, t_type, t_data = extents[j]
            if t_type == 0:
                lines.append(f"{cur} {num_sec} linear /dev/mmcblk0p43 {t_data}")
            cur += num_sec
        if lines:
            subprocess.run(["dmsetup", "create", name, "--table", "\n".join(lines)], check=True)
PYEOF
fi

mkdir -p /vendor /mnt/android-sys /system /apex/com.android.runtime /var/cache/android-apex /mnt/vendor/nvdata /data/vendor/connsyslog

grep -qs " /vendor " /proc/mounts || mount -o ro /dev/mapper/vendor /vendor
grep -qs " /mnt/android-sys " /proc/mounts || mount -o ro /dev/mapper/system /mnt/android-sys
grep -qs " /system " /proc/mounts || mount --bind /mnt/android-sys/system /system

NVDATA_DEV="/dev/disk/by-partlabel/nvdata"
if [ ! -e "$NVDATA_DEV" ]; then
  for uev in /sys/class/block/mmcblk0p*/uevent; do
    if grep -q "^PARTNAME=nvdata$" "$uev" 2>/dev/null; then
      NVDATA_DEV="/dev/$(basename "$(dirname "$uev")")"
      break
    fi
  done
fi
[ -e "$NVDATA_DEV" ] && (grep -qs " /mnt/vendor/nvdata " /proc/mounts || mount -o ro "$NVDATA_DEV" /mnt/vendor/nvdata)
ln -sfn /mnt/vendor/nvdata /nvdata

modprobe loop 2>/dev/null || true
if [ ! -f /var/cache/android-apex/apex_payload.img ]; then
  python3 - << 'PYEOF'
import glob, zipfile

candidates = glob.glob("/mnt/android-sys/system/apex/*runtime*.apex") + glob.glob("/mnt/android-sys/apex/*runtime*.apex")
if not candidates:
    raise RuntimeError("No runtime .apex found in Android system partition")
with zipfile.ZipFile(candidates[0], "r") as zf:
    zf.extract("apex_payload.img", "/var/cache/android-apex")
PYEOF
fi
grep -qs " /apex/com.android.runtime " /proc/mounts || mount -o ro,loop /var/cache/android-apex/apex_payload.img /apex/com.android.runtime

/vendor/bin/wmt_loader || true
for i in $(seq 1 10); do
  [ -c /dev/stpwmt ] && break
  sleep 1
done

if ! pgrep -f "/vendor/bin/wmt_launcher" >/dev/null 2>&1; then
  LD_LIBRARY_PATH=/vendor/lib:/system/lib LD_PRELOAD=/usr/local/lib/libprop_shim.so \
    /vendor/bin/wmt_launcher -p /vendor/firmware/ -o 1 >/var/log/wmt_launcher.log 2>&1 &
fi

for i in $(seq 1 15); do
  [ -c /dev/wmtWifi ] && break
  sleep 1
done

if [ ! -c /dev/wmtWifi ]; then
  echo "ERROR: /dev/wmtWifi did not appear"
  exit 1
fi

echo 1 > /dev/wmtWifi

for i in $(seq 1 10); do
  [ -d /sys/class/net/wlan0 ] && break
  sleep 1
done

if [ ! -d /sys/class/net/wlan0 ]; then
  echo "ERROR: wlan0 interface did not appear"
  exit 1
fi

ip link set wlan0 up
