#!/usr/bin/env bash
# install.sh — 编译 + 部署到 rootless 越狱设备
# 用法: ./install.sh <device_ip> [ssh_port]
set -e

IP="${1:-}"
PORT="${2:-22}"
[ -z "$IP" ] && { echo "usage: $0 <device_ip> [port]"; exit 1; }

export THEOS="${THEOS:-$HOME/theos}"

echo "[*] building..."
make clean >/dev/null 2>&1 || true
make package FINALPACKAGE=1

DEB=$(ls -t packages/*.deb | head -1)
echo "[*] package: $DEB"

echo "[*] uploading to $IP:$PORT ..."
scp -P "$PORT" "$DEB" "root@$IP:/var/root/"

echo "[*] installing..."
ssh -p "$PORT" "root@$IP" "dpkg -i /var/root/$(basename "$DEB") || true; killall -9 contactavatar 2>/dev/null; killall -9 SpringBoard"

echo "[*] done. tail logs with:"
echo "    ssh -p $PORT root@$IP \"log stream --predicate 'eventMessage CONTAINS \\\"[YGVIP]\\\"'\""
