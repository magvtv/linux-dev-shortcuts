#!/bin/bash

# PH's Skellingtons Profile (JBL Tune Beam 2)
# Description: Connect the JBL earbuds, make them the default output, control bass boost
#
# Usage:
#   shortcuts skellingtons         Connect with bass boost
#   shortcuts skellingtons flat    Turn bass boost off (until the next connect or login)
#   shortcuts skellingtons bass    Turn bass boost back on
#   shortcuts skellingtons pair    Pair them with this computer (first time only)

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m' # No Color

MAC="78:20:2E:2A:38:24"
SINK="bluez_output.$MAC"
MAX_RETRIES=3

# Bass boost settings: installed from the repo once, then yours to edit
BASS_SOURCE="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/jbl-bass-boost.conf"
BASS_CONFIG="$HOME/.config/pipewire/filter-chain.conf.d/jbl-bass-boost.conf"

ok()   { echo -e "${GREEN}✓${NC} $1"; }
fail() { echo -e "${RED}✗${NC} $1" >&2; exit 1; }

bass_on() {
    if [ ! -f "$BASS_CONFIG" ]; then
        install -Dm644 "$BASS_SOURCE" "$BASS_CONFIG" || fail "Could not install the bass boost settings"
        systemctl --user enable filter-chain.service 2>/dev/null
        # A running service only reads new settings after a restart
        systemctl --user restart filter-chain.service || fail "Could not start the bass boost"
        ok "Bass boost settings installed"
    fi
    systemctl --user start filter-chain.service || fail "Could not start the bass boost"
    ok "Bass boost on"
}

bluetooth_ready() {
    systemctl is-active --quiet bluetooth || systemctl start bluetooth ||
        fail "Could not start the Bluetooth service"
    if rfkill list bluetooth | grep -q "Hard blocked: yes"; then
        fail "Bluetooth is switched off in hardware. Check the laptop's wireless switch or BIOS."
    fi
    if rfkill list bluetooth | grep -q "Soft blocked: yes"; then
        rfkill unblock bluetooth || fail "Could not unblock Bluetooth"
        sleep 1
    fi
    bluetoothctl power on >/dev/null || fail "Could not turn Bluetooth on"
}

paired()    { bluetoothctl info "$MAC" | grep -q "Paired: yes"; }
connected() { bluetoothctl info "$MAC" | grep -q "Connected: yes"; }
sink_ready() { pw-cli info "$SINK" 2>/dev/null | grep -q "node.name"; }

connect() {
    local attempt
    bluetooth_ready
    paired || fail "PH's Skellingtons are not paired. Run: shortcuts skellingtons pair"
    for ((attempt = 1; attempt <= MAX_RETRIES; attempt++)); do
        connected && break
        echo "Connecting (attempt $attempt of $MAX_RETRIES)..."
        timeout 25 bluetoothctl connect "$MAC" >/dev/null
        sleep 1
    done
    connected || fail "Could not connect. Take the earbuds out of the case, check they are not connected to another device, and try again."
    ok "PH's Skellingtons connected"

    for _ in {1..20}; do sink_ready && break; sleep 0.5; done
    sink_ready || fail "Connected, but no audio output appeared. Reconnect the earbuds."
    pw-metadata 0 default.configured.audio.sink "{\"name\":\"$SINK\"}" Spa:String:JSON >/dev/null ||
        fail "Could not set the default output"
    ok "Default output set"
    bass_on
}

pair() {
    bluetooth_ready
    if paired; then
        ok "PH's Skellingtons are already paired"
    else
        read -rp "Put the earbuds in pairing mode, then press Enter..."
        echo "Searching..."
        bluetoothctl --timeout 15 scan on >/dev/null
        timeout 30 bluetoothctl --agent NoInputNoOutput pair "$MAC" >/dev/null
        paired || fail "Could not pair. Check the earbuds are in pairing mode and try again."
        bluetoothctl trust "$MAC" >/dev/null
        ok "PH's Skellingtons paired"
    fi
    connect
}

case "${1:-connect}" in
    connect) connect ;;
    pair)    pair ;;
    bass)    bass_on ;;
    flat)    systemctl --user stop filter-chain.service && ok "Bass boost off" ;;
    *)       fail "Usage: shortcuts skellingtons [bass|flat|pair]" ;;
esac
