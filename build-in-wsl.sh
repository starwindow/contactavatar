#!/usr/bin/env bash
# build-in-wsl.sh — 在 WSL (Ubuntu/Debian) 里一键装 Theos 并编译出 dylib + deb
# 用法（Windows PowerShell）: wsl -d Ubuntu bash /mnt/c/path/to/contactavatar_tweak/build-in-wsl.sh
set -e

export DEBIAN_FRONTEND=noninteractive

echo "[1/4] installing build deps..."
sudo apt update
sudo apt install -y git make clang ldid curl xz-utils unzip libssl-dev \
    libplist-utils libxcrypt-dev zlib1g-dev

echo "[2/4] installing Theos..."
export THEOS="$HOME/theos"
if [ ! -d "$THEOS" ]; then
    git clone --recursive --depth 1 https://github.com/theos/theos.git "$THEOS"
fi
export PATH="$THEOS/bin:$PATH"

echo "[3/4] installing iOS SDKs..."
mkdir -p "$THEOS/sdks"
if [ -z "$(ls -A "$THEOS/sdks" 2>/dev/null)" ]; then
    curl -fsSL https://github.com/theos/sdks/archive/master.tar.gz | tar xz -C /tmp
    mv /tmp/sdks-master/*.sdk "$THEOS/sdks/"
fi
ls "$THEOS/sdks"

echo "[4/4] building..."
cd "$(dirname "$0")"
make clean || true
make package FINALPACKAGE=1

echo
echo "=== DONE ==="
echo "deb    : $(pwd)/$(ls -t packages/*.deb | head -1)"
echo "dylib  :"
find .theos/obj -name '*.dylib' -exec ls -lh {} \;
