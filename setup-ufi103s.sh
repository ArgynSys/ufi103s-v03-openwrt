#!/bin/sh
# Post-flash setup script for UFI103S v03 running msm8916-openwrt (uz801-v3) v25.12.6-r10.
# Safe to run multiple times.

set -eu

APN="internet.tele2.ru"
KEEP_IMS=0

while [ $# -gt 0 ]; do
    case "$1" in
        --apn)
            [ $# -ge 2 ] || { echo "Error: --apn requires a value" >&2; exit 1; }
            APN="$2"
            shift 2
            ;;
        --keep-ims)
            KEEP_IMS=1
            shift
            ;;
        -h|--help)
            cat <<'EOF'
Usage: setup-ufi103s.sh [--apn <apn>] [--keep-ims]

Options:
  --apn <apn>   Carrier APN for network.modem (default: internet.tele2.ru)
  --keep-ims    Keep imsdcm and ims-profile-watch enabled
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

disable_svc() {
    svc="$1"
    if [ -x "/etc/init.d/$svc" ]; then
        /etc/init.d/"$svc" disable 2>/dev/null || true
        /etc/init.d/"$svc" stop 2>/dev/null || true
        echo "[+] disabled $svc"
    fi
}

echo "[*] Disabling conflicting modem services..."
disable_svc modem-bearer-watchdog
disable_svc qcom-carrier-autocfg

if [ "$KEEP_IMS" -eq 0 ]; then
    echo "[*] Disabling IMS daemons to avoid log spam (use --keep-ims to skip)..."
    disable_svc imsdcm
    disable_svc ims-profile-watch
fi

echo "[*] Configuring network.modem (APN: $APN, IPv4, auto=1)..."
uci set network.modem.apn="$APN"
uci set network.modem.iptype='ipv4'
uci set network.modem.auto='1'
uci -q delete network.modem.allowedmode || true
uci -q delete network.modem.init_epsbearer || true
uci commit network

if [ -x /etc/init.d/bluetoothd ]; then
    echo "[*] Ensuring bluetoothd is enabled (BT works on UFI103S v03)..."
    /etc/init.d/bluetoothd enable 2>/dev/null || true
    /etc/init.d/bluetoothd start 2>/dev/null || true
fi

if [ -d /www/luci-static/bootstrap ]; then
    echo "[*] Switching LuCI theme to bootstrap..."
    uci set luci.main.mediaurlbase='/luci-static/bootstrap'
    uci commit luci
fi

echo "[*] Bringing up modem interface..."
ifup modem

echo "[+] Done. Don't forget to set a root password with: passwd"
