#!/bin/bash
cat << 'EOF' > ~/em_sonify_mcp_server.py
#!/usr/bin/env python3
import json
import os
import subprocess
import sys

SCRIPT_PATH = os.path.expanduser(os.environ.get("EM_SONIFY_SCRIPT", "~/em_sonify_mcp.sh"))
SERVER_INFO = {"name": "em-sonify-mcp", "version": "1.0.0"}

TOOL_SCHEMA = {
    "name": "sonify_rf",
    "description": "Generate an RF sonification WAV and return MCP audio content for a BSSID, ESSID, and RSSI.",
    "inputSchema": {
        "type": "object",
        "properties": {
            "bssid": {
                "type": "string",
                "description": "Access point BSSID MAC address (e.g., AA:BB:CC:11:22:33)",
                "default": "00:00:00:00:00:00",
            },
            "essid": {
                "type": "string",
                "description": "Network ESSID label",
                "default": "UNKNOWN_ESSID",
            },
            "rssi": {
                "type": "number",
                "description": "Signal strength in dBm (e.g., -30 to -95)",
                "default": -65,
            },
            "play": {
                "type": "boolean",
                "description": "Play WAV audio in the terminal if a player is available",
                "default": False,
            },
            "out_wav": {
                "type": "string",
                "description": "Optional output WAV file path",
                "default": "/tmp/em_spectrum_scan.wav",
            },
        },
    },
}


def send_response(msg_id, result=None, error=None):
    payload = {"jsonrpc": "2.0", "id": msg_id}
    if error is not None:
        payload["error"] = error
    else:
        payload["result"] = result
    sys.stdout.write(json.dumps(payload) + "\n")
    sys.stdout.flush()


def run_sonify_rf(args):
    if not os.path.isfile(SCRIPT_PATH):
        raise RuntimeError(f"Sonification script not found at {SCRIPT_PATH}")

    bssid = str(args.get("bssid", "00:00:00:00:00:00"))
    essid = str(args.get("essid", "UNKNOWN_ESSID"))
    rssi = str(int(round(float(args.get("rssi", -65)))))
    out_wav = str(args.get("out_wav", "/tmp/em_spectrum_scan.wav"))
    play = bool(args.get("play", False))

    cmd = [
        SCRIPT_PATH,
        "--bssid", bssid,
        "--essid", essid,
        "--rssi", rssi,
        "--out", out_wav,
        "--mcp-json",
    ]
    if play:
        cmd.append("--play")

    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.stderr:
        sys.stderr.write(proc.stderr)
        sys.stderr.flush()

    if proc.returncode != 0:
        raise RuntimeError(f"Script failed (exit {proc.returncode}): {proc.stderr.strip()}")
    (stdout) = json
cat << 'EOF' > ~/scpi_psu_log.sh
#!/usr/bin/env bash
set -euo pipefail

PORT="${1:-/dev/ttyUSB0}"
INTERVAL="${2:-1}"
CSV_FILE="${3:-$HOME/psu_telemetry.csv}"

if [ ! -e "$PORT" ]; then
  echo "Error: Serial device $PORT not found." >&2
  exit 1
fi

if ! awk -v s="$INTERVAL" 'BEGIN { exit !((s + 0) == s && s > 0) }'; then
  echo "Error: INTERVAL ($INTERVAL) must be a positive number of seconds." >&2
  exit 1
fi

if command -v stty >/dev/null 2>&1; then
  stty -F "$PORT" 9600 cs8 -cstopb -parenb -echo raw 2>/dev/null || true
fi

exec 3<>"$PORT"
trap 'exec 3>&- 3<&-' EXIT

if [ ! -s "$CSV_FILE" ]; then
  printf 'timestamp,volts,amps\n' > "$CSV_FILE"
fi

query_value() {
  local cmd="$1"
  local reply=""
  printf '%s\r\n' "$cmd" >&3
  if IFS= read -r -t 0.8 reply <&3; then
    reply="${reply%$'\r'}"
    reply="${reply#"${reply%%[![:space:]]*}"}"
    reply="${reply%"${reply##*[![:space:]]}"}"
    printf '%s' "$reply"
  else
    printf 'NA'
  fi
}

echo "Logging SCPI telemetry from $PORT every ${INTERVAL}s to $CSV_FILE (Ctrl+C to stop)..."

while true; do
  ts="$(date '+%Y-%m-%dT%H:%M:%S%z')"
  volts="$(query_value "MEAS:VOLT?")"
  amps="$(query_value "MEAS:CURR?")"
  printf '%s,%s,%s\n' "$ts" "$volts" "$amps" >> "$CSV_FILE"
  sleep "$INTERVAL"
done
EOF
chmod +x ~/scpi_psu_log.sh
cat << 'EOF' > ~/scpi_psu_off.sh
#!/usr/bin/env bash
set -euo pipefail

PORT="${1:-/dev/ttyUSB0}"

if [ ! -e "$PORT" ]; then
  echo "Error: Serial device $PORT not found." >&2
  exit 1
fi

if command -v stty >/dev/null 2>&1; then
  stty -F "$PORT" 9600 cs8 -cstopb -parenb -echo raw 2>/dev/null || true
fi

exec 3<>"$PORT"
trap 'exec 3>&- 3<&-' EXIT

send_query() {
  printf '%s\r\n' "$1" >&3
  sleep 0.2
}

read_replies() {
  while IFS= read -r -t 0.5 line <&3; do
    line="${line%$'\r'}"
    printf 'PSU: %s\n' "$line"
  done
}

# Read final current and voltage before dropping output
send_query "MEAS:CURR?"
read_replies

send_query "MEAS:VOLT?"
read_replies

# Disable output and verify output state
send_query "OUTP OFF"
read_replies

send_query "OUTP?"
read_replies
EOF
chmod +x ~/scpi_psu_off.sh
cat << 'EOF' > ~/scpi_psu_summary.sh
#!/usr/bin/env bash
set -euo pipefail

CSV_FILE="${1:-$HOME/psu_telemetry.csv}"

if [ ! -f "$CSV_FILE" ]; then
  echo "Error: CSV file $CSV_FILE not found." >&2
  exit 1
fi

awk -F',' '
NR == 1 { next }
{
  gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2)
  gsub(/^[[:space:]]+|[[:space:]]+$/, "", $3)

  if ($2 ~ /^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([eE][+-]?[0-9]+)?$/) {
    v = $2 + 0
    v_sum += v
    if (!v_init || v < v_min) v_min = v
    if (!v_init || v > v_max) v_max = v
    v_init = 1
    v_n++
  }

  if ($3 ~ /^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([eE][+-]?[0-9]+)?$/) {
    a = $3 + 0
    a_sum += a
    if (!a_init || a < a_min) a_min = a
    if (!a_init || a > a_max) a_max = a
    a_init = 1
    a_n++
  }
}
END {
  printf "File: %s\n", FILENAME
  if (v_n > 0) {
    printf "Voltage (V) [n=%d]: min=%.4f avg=%.4f max=%.4f\n", v_n, v_min, v_sum / v_n, v_max
  } else {
    printf "Voltage (V) [n=0]: no valid numeric samples\n"
  }
  if (a_n > 0) {
    printf "Current (A) [n=%d]: min=%.4f avg=%.4f max=%.4f\n", a_n, a_min, a_sum / a_n, a_max
  } else {
    printf "Current (A) [n=0]: no valid numeric samples\n"
  }
}
' "$CSV_FILE"
EOF
chmod +x ~/scpi_psu_summary.sh
# ==========================================
# 📦 NUCLEIFUZZER INSTALLER (v4.0 PYTHON ENGINE)
# ==========================================

INSTALL_DIR="/opt/nucleifuzzer"

echo "[*] Installing NucleiFuzzer..."

# ------------------------------------------
# 📁 CREATE INSTALL DIRECTORY
# ------------------------------------------
if [ ! -d "$INSTALL_DIR" ]; then
    sudo mkdir -p "$INSTALL_DIR"
    echo "[OK] Created install directory"
else
    echo "[OK] Install directory already exists"
fi

# ------------------------------------------
# 📦 COPY FILES
# ------------------------------------------
echo "[*] Copying files..."

if sudo cp -r ./* "$INSTALL_DIR" 2>/dev/null; then
    echo "[OK] Files copied successfully"
else
    echo "[ERROR] Failed to copy files"
    exit 1
fi

# ------------------------------------------
# 🔐 SET PERMISSIONS
# ------------------------------------------
echo "[*] Setting permissions..."

sudo chmod -R +x "$INSTALL_DIR" 2>/dev/null

# ------------------------------------------
# 🐍 INSTALL PYTHON DEPENDENCIES
# ------------------------------------------
echo "[*] Checking Python dependencies..."

if command -v pip3 &>/dev/null; then
    # We use --break-system-packages to safely bypass Kali/Ubuntu strict pip rules for global CLI tools
    sudo pip3 install colorama requests uro --break-system-packages &>/dev/null || sudo pip3 install colorama requests uro &>/dev/null
    echo "[OK] Python dependencies installed (colorama, requests, uro)"
else
    echo "[WARN] pip3 not found. Please run 'sudo apt install python3-pip' manually."
fi

# ------------------------------------------
# 🔗 CREATE GLOBAL COMMAND
# ------------------------------------------
echo "[*] Creating command: nf"

# Note: Symlinking the new Python orchestrator
sudo ln -sf "$INSTALL_DIR/nucleifuzzer.py" /usr/bin/nf

if command -v nf &>/dev/null; then
    echo "[OK] Command 'nf' is available"
else
    echo "[ERROR] Failed to create command"
    exit 1
fi

# ------------------------------------------
# 🛤️ PATH VALIDATION (OPTIONAL SAFETY)
# ------------------------------------------
if [[ ":$PATH:" != *":/usr/bin:"* ]]; then
    echo "[WARN] /usr/bin not in PATH"
fi

# ------------------------------------------
# ✅ FINAL OUTPUT
# ------------------------------------------
echo ""
echo "======================================"
echo "✅ Installed Successfully (v4.0 Python Edition)"
echo "📁 Location: $INSTALL_DIR"
echo "⚡ Run: nf -h"
echo "======================================"
cat << 'EOF' > ~/scpi_psu_off.sh
#!/usr/bin/env bash
set -euo pipefail

PORT="${1:-/dev/ttyUSB0}"

if [ ! -e "$PORT" ]; then
  echo "Error: Serial device $PORT not found." >&2
  exit 1
fi

if command -v stty >/dev/null 2>&1; then
  stty -F "$PORT" 9600 cs8 -cstopb -parenb -echo raw 2>/dev/null || true
fi

exec 3<>"$PORT"
trap 'exec 3>&- 3<&-' EXIT

send_query() {
  printf '%s\r\n' "$1" >&3
  sleep 0.2
}

read_replies() {
  while IFS= read -r -t 0.5 line <&3; do
    printf 'PSU: %s\n' "$line"
  done
}
# Query measured current and voltage prior to disabling output
send_query "MEAS:CURR?"
read_replies
send_query "MEAS:VOLT?"
read_replies
# Disable output and verify final state
send_query "OUTP OFF"
read_replies
send_query "OUTP?"
read_replies
EOF
chmod +x ~/scpi_psu_off.sh
