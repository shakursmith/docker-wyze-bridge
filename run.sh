#!/usr/bin/env bash
#
# Run wyze-bridge natively on macOS.
#
# This bypasses Docker entirely so the IOTC P2P protocol can reach
# cameras directly on the LAN (Docker Desktop on macOS can't do this
# because containers run inside a Linux VM with double-NAT).
#
# Usage:
#   cd wyze-bridge && ./run.sh
#
# The bridge will be available at:
#   Web UI / API : http://localhost:5050
#   HLS streams  : http://localhost:8888/<camera>/stream.m3u8
#   RTSP streams : rtsp://localhost:8554/<camera>
#   WebRTC       : http://localhost:8889/<camera>/

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$SCRIPT_DIR/app"
VENV_DIR="$SCRIPT_DIR/venv"
ROOT_ENV="$SCRIPT_DIR/../.env"

# ── Check prerequisites ──────────────────────────────────────────────
if [ ! -f "$VENV_DIR/bin/python" ]; then
    echo "ERROR: Python venv not found at $VENV_DIR"
    echo "Run:  python3 -m venv $VENV_DIR && $VENV_DIR/bin/pip install -r $APP_DIR/requirements.txt"
    exit 1
fi

if [ ! -x "$APP_DIR/mediamtx" ]; then
    echo "ERROR: mediamtx binary not found at $APP_DIR/mediamtx"
    exit 1
fi

# ── Load Wyze credentials from the root .env file ────────────────────
if [ -f "$ROOT_ENV" ]; then
    echo "Loading credentials from $ROOT_ENV"
    set -a
    source "$ROOT_ENV"
    set +a
fi

# ── Load bridge defaults from app/.env ───────────────────────────────
if [ -f "$APP_DIR/.env" ]; then
    set -a
    source "$APP_DIR/.env"
    set +a
fi

# ── Detect LAN IP if WB_IP is not set ───────────────────────────────
if [ -z "${WB_IP:-}" ]; then
    WB_IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo "")
    if [ -n "$WB_IP" ]; then
        echo "Auto-detected LAN IP: $WB_IP"
    fi
fi

# ── Set environment for native (non-Docker) run ─────────────────────
export APP_DIR
export TOKEN_DIR="$APP_DIR/tokens/"
export WB_IP
export WB_AUTH="${WB_AUTH:-false}"
export NET_MODE="${NET_MODE:-LAN}"

# ── Override mediamtx ports to match our docker-compose mappings ─────
# In Docker, internal port 5000 maps to external 5050.
# Natively, we listen on 5050 directly so the Go backend doesn't need changes.
export MTX_HLSADDRESS=":8888"
export MTX_RTSPADDRESS=":8554"
export MTX_WEBRTCADDRESS=":8889"
export MTX_RTMPADDRESS=":1935"

echo ""
echo "Starting wyze-bridge natively on macOS..."
echo "  Web UI / API : http://localhost:5050"
echo "  HLS streams  : http://localhost:8888/<camera>/stream.m3u8"
echo "  RTSP streams : rtsp://localhost:8554/<camera>"
echo "  WB_IP        : ${WB_IP:-<not set>}"
echo "  NET_MODE     : $NET_MODE"
echo ""

# ── Run the bridge ───────────────────────────────────────────────────
cd "$APP_DIR"
exec "$VENV_DIR/bin/python" wyze_bridge.py
