#!/usr/bin/env bash
# Source this script on Linux x86-64 with a fresh tools directory.
set -euo pipefail
umask 077
tools_dir="${1:?Pass an external toolchain directory}"
mkdir -p "$tools_dir"
tools_dir="$(cd "$tools_dir" && pwd)"
install_archive() {
    local url="$1" digest="$2" dest="$3" path="$tools_dir/${1##*/}"
    if [[ ! -f "$path" ]]; then
        curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 -o "$path.download" "$url"
        mv "$path.download" "$path"
    fi
    printf '%s  %s\n' "$digest" "$path" | sha256sum -c -
    mkdir "$tools_dir/$dest"
    tar -xzf "$path" -C "$tools_dir/$dest"
}
base=https://github.com/MarrowMC/marrow/releases/download/v0.3.25
install_archive "$base/marrow-v0.3.25-linux-x86_64.tar.gz" \
    e1ab2c0b3d9ec21ba1e53e7419cd90de4b186dc97e608fa9457e1e0cff6dbf04 marrow
install_archive "$base/marrow-sdk-v0.3.25.tar.gz" \
    99ddaa1dbebaa2a776c8c76a71a45a2ed8a2540555c00374d5346bb87a0c1139 sdk
install_archive https://github.com/anomalyco/blood/releases/download/v0.0.26/blood-0.0.26-linux-x86_64.tar.gz \
    48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6 blood
export PATH="$tools_dir/marrow/bin:$tools_dir/blood:$PATH"
export MARROW_LIB="$tools_dir/marrow/lib/libmarrow.so" MARROW_SDK="$tools_dir/sdk"
export BLOOD_STD_STORE="$tools_dir/blood/std-store"
export BLOOD_CACHE_DIR="$tools_dir/cache" BLOOD_TOOLCHAIN=local BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
mkdir -m 700 "$BLOOD_CACHE_DIR"
export BLOOD_CC="${BLOOD_CC:-$(command -v clang)}"
test -x "$BLOOD_CC"
marrow --version
blood --version
