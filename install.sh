#!/usr/bin/env bash
# =============================================================================
#  W522A / W155S1 driver installer  (X96 Max Plus W100, kernel 6.12+/6.18-ophub)
#
#  Usage:
#     sudo ./install.sh                 # interactive menu
#     sudo ./install.sh prebuilt        # install the prebuilt .ko (no compiler)
#     sudo ./install.sh build           # ensure gcc-15, compile, install
#     sudo ./install.sh uninstall       # remove driver + autoload
#
#  After install the WiFi driver auto-loads on every boot as module "vlsicomm".
#  (Bluetooth shares the radio — see README; BT setup is a separate step.)
# =============================================================================
set -euo pipefail

KREL="$(uname -r)"
KMODDIR="/lib/modules/${KREL}/kernel/drivers/net/wireless/aml-w1"
HERE="$(cd "$(dirname "$0")" && pwd)"
GREEN='\033[0;92m'; YEL='\033[0;93m'; RED='\033[0;91m'; NC='\033[0m'
say(){ echo -e "${GREEN}[w522a]${NC} $*"; }
warn(){ echo -e "${YEL}[w522a]${NC} $*"; }
die(){ echo -e "${RED}[w522a] ERROR:${NC} $*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "run as root (sudo)."

install_configs(){
    say "Installing configs, RF tables and module params..."
    mkdir -p /etc/aml-wifi /lib/firmware/aml /etc/modprobe.d /etc/modules-load.d
    cp -f "$HERE"/config/aml_wifi_drv_cfg_*.conf /etc/aml-wifi/         2>/dev/null || true
    cp -f "$HERE"/config/ap-*.conf               /etc/aml-wifi/         2>/dev/null || true
    cp -f "$HERE"/firmware/aml_wifi_rf*.txt       /lib/firmware/aml/     2>/dev/null || true
    cp -f "$HERE"/config/modprobe.d/*.conf        /etc/modprobe.d/       2>/dev/null || true
    # autoload the module on boot
    echo "vlsicomm" > /etc/modules-load.d/w522a.conf
    # optional helper script
    if [ -f "$HERE/scripts/start_ap.sh" ]; then
        cp -f "$HERE/scripts/start_ap.sh" /root/start_ap.sh && chmod +x /root/start_ap.sh
    fi
}

load_now(){
    say "Loading driver now..."
    depmod -a "${KREL}"
    modprobe aml_sdio 2>/dev/null || true
    modprobe vlsicomm 2>/dev/null || true
    sleep 2
    if lsmod | grep -q vlsicomm; then
        say "vlsicomm loaded. Interface:"
        ip -br link show 2>/dev/null | grep -i w522a || warn "w522a interface not up yet (check dmesg)."
    else
        warn "vlsicomm did not load — check 'dmesg | tail'."
    fi
}

do_prebuilt(){
    [ -f "$HERE/prebuilt-modules/vlsicomm.ko" ] || die "prebuilt-modules/vlsicomm.ko missing."
    say "Installing PREBUILT modules for ${KREL}..."
    # sanity: prebuilt was built for 6.12.81-ophub; warn on mismatch
    if ! modinfo "$HERE/prebuilt-modules/vlsicomm.ko" 2>/dev/null | grep -q "${KREL}"; then
        warn "prebuilt module vermagic != running kernel ${KREL}. It may fail to load."
        warn "If it does, run:  sudo ./install.sh build"
    fi
    mkdir -p "$KMODDIR"
    cp -f "$HERE/prebuilt-modules/vlsicomm.ko" "$HERE/prebuilt-modules/aml_sdio.ko" "$KMODDIR/"
    install_configs
    load_now
    say "Done (prebuilt)."
}

ensure_gcc15(){
    if command -v gcc-15 >/dev/null 2>&1; then say "gcc-15 present."; return; fi

    # Ubuntu Noble / Armbian has no gcc-15 apt package.  The ophub kernels
    # (6.12.81 and 6.18.66) are built with GCC 15, so use ophub's official
    # aarch64 Arm GNU Toolchain 15.3 instead of the unavailable apt package.
    local tc_name="arm-gnu-toolchain-15.3.rel2-aarch64-aarch64-none-linux-gnu"
    local tc_root="/usr/local/toolchain"
    local tc_dir="${tc_root}/${tc_name}"
    local tc_tar="${tc_root}/${tc_name}.tar.xz"
    local tc_url="https://github.com/ophub/kernel/releases/download/toolchain/${tc_name}.tar.xz"
    local tc_sha256="995f738fb1497dc463c2cf8e86084a89241f8bd13c5660bbde2809bfc274c953"
    local tc_bundled="${HERE}/toolchain/${tc_name}.tar.xz"
    local tc_archive=""

    say "gcc-15 not found; installing ophub's Arm GNU Toolchain 15.3 (aarch64)..."
    if [ ! -x "$tc_dir/bin/aarch64-none-linux-gnu-gcc" ]; then
        mkdir -p "$tc_root"
        if [ -f "$tc_bundled" ]; then
            say "Using bundled GCC 15 toolchain (offline): $tc_bundled"
            printf '%s  %s\n' "$tc_sha256" "$tc_bundled" | sha256sum -c - \
                || die "bundled GCC 15 toolchain has a wrong SHA-256 checksum: $tc_bundled"
            tc_archive="$tc_bundled"
        elif printf '%s  %s\n' "$tc_sha256" "$tc_tar" | sha256sum -c - >/dev/null 2>&1; then
            tc_archive="$tc_tar"
        else
            say "GCC 15 toolchain is not bundled; downloading from GitHub..."
            rm -f "$tc_tar"
            if command -v curl >/dev/null 2>&1; then
                curl -fL --retry 3 --connect-timeout 20 -o "$tc_tar" "$tc_url" \
                    || die "could not download $tc_url"
            elif command -v wget >/dev/null 2>&1; then
                wget -O "$tc_tar" "$tc_url" || die "could not download $tc_url"
            else
                die "neither curl nor wget is installed; cannot download the GCC 15 toolchain."
            fi
            printf '%s  %s\n' "$tc_sha256" "$tc_tar" | sha256sum -c - \
                || die "downloaded GCC 15 toolchain has a wrong SHA-256 checksum."
            tc_archive="$tc_tar"
        fi
        tar -xJf "$tc_archive" -C "$tc_root" || die "could not extract the GCC 15 toolchain."
    fi
    [ -x "$tc_dir/bin/aarch64-none-linux-gnu-gcc" ] || die "GCC 15 toolchain binary is missing after extraction."

    # The build hard-codes CC=gcc-15; expose the toolchain under that name.
    cat > /usr/local/bin/gcc-15 <<EOF
#!/bin/sh
exec "$tc_dir/bin/aarch64-none-linux-gnu-gcc" "\$@"
EOF
    chmod 755 /usr/local/bin/gcc-15
    command -v gcc-15 >/dev/null 2>&1 || die "gcc-15 still not found after installing the toolchain."
    gcc-15 --version | head -1
}

do_build(){
    [ -d "$HERE/driver" ] || die "driver/ directory missing."
    [ -d "/lib/modules/${KREL}/build" ] || die "kernel headers for ${KREL} missing (install linux-headers-${KREL})."
    ensure_gcc15
    say "Building driver with gcc-15 ..."
    make -C "$HERE/driver" clean >/dev/null 2>&1 || true
    make -C "$HERE/driver" -j"$(nproc)" CC=gcc-15 KBUILD_BUILD_TIMESTAMP='' \
        || die "build failed (see output above)."
    [ -f "$HERE/driver/vlsicomm.ko" ] || die "build produced no vlsicomm.ko."
    say "Build OK. Installing..."
    mkdir -p "$KMODDIR"
    cp -f "$HERE/driver/vlsicomm.ko" "$HERE/driver/aml_sdio.ko" "$KMODDIR/"
    install_configs
    load_now
    say "Done (built from source)."
}

do_uninstall(){
    warn "Uninstalling. NOTE: do NOT rmmod vlsicomm on a running system (kernel Oops). A reboot is cleaner."
    rm -f /etc/modules-load.d/w522a.conf
    rm -f "$KMODDIR/vlsicomm.ko" "$KMODDIR/aml_sdio.ko"
    depmod -a "${KREL}" || true
    say "Removed module files + autoload. Reboot to fully unload."
}

menu(){
    echo "==============================================="
    echo "  W522A / W155S1 driver installer  (k=${KREL})"
    echo "==============================================="
    echo "  1) Install PREBUILT module (fastest, no compiler)"
    echo "  2) BUILD from source (installs gcc-15) + install"
    echo "  3) Uninstall"
    echo "  q) quit"
    read -rp "choose: " a
    case "$a" in
        1) do_prebuilt ;;
        2) do_build ;;
        3) do_uninstall ;;
        q|Q) exit 0 ;;
        *) die "invalid choice." ;;
    esac
}

case "${1:-menu}" in
    prebuilt)   do_prebuilt ;;
    build)      do_build ;;
    uninstall)  do_uninstall ;;
    menu|"")    menu ;;
    *)          die "unknown command '$1' (use: prebuilt | build | uninstall)" ;;
esac
