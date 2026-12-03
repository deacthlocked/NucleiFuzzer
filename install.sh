#!/bin/bash
cat << 'EOF' > ~/em_sonify_mcp_server.py
#!/usr/bin/env python3
import json
import os
import re
import shutil
import subprocess
import sys

SCRIPT_PATH = os.path.expanduser(os.environ.get("EM_SONIFY_SCRIPT", "~/em_sonify_mcp.sh"))
SERVER_INFO = {"name": "em-sonify-mcp", "version": "1.2.0"}

SONIFY_RF_SCHEMA = {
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

SONIFY_RF_BATCH_SCHEMA = {
    "name": "sonify_rf_batch",
    "description": "Sonify a sequence of BSSID, ESSID, and RSSI entries and return combined MCP audio content.",
    "inputSchema": {
        "type": "object",
        "required": ["items"],
        "properties": {
            "items": {
                "type": "array",
                "description": "Ordered list of RF entries to sonify in sequence",
                "minItems": 1,
                "items": {
                    "type": "object",
                    "properties": {
                        "bssid": {"type": "string", "default": "00:00:00:00:00:00"},
                        "essid": {"type": "string", "default": "UNKNOWN_ESSID"},
                        "rssi": {"type": "number", "default": -65},
                        "out_wav": {"type": "string"},
                    },
                },
            },
            "play": {
                "type": "boolean",
                "description": "Play each generated WAV in sequence if a terminal player is available",
                "default": False,
            },
            "out_prefix": {
                "type": "string",
                "description": "Base path prefix when item out_wav is omitted",
                "default": "/tmp/em_batch",
            },
        },
    },
}

SCAN_AND_SONIFY_SCHEMA = {
    "name": "scan_and_sonify_rf",
    "description": "Scan nearby wireless APs (BSSID, ESSID, RSSI) and pass them in sequence into sonify_rf_batch.",
    "inputSchema": {
        "type": "object",
        "properties": {
            "interface": {
                "type": "string",
                "description": "Optional wireless interface name (e.g., wlan0
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"sonify_rf_batch","arguments":{"play":false,"items":[{"bssid":"AA:BB:CC:11:22:33","essid":"AP_24G","rssi":-72},{"bssid":"DD:EE:FF:44:55:66","essid":"AP_5G","rssi":-44}]}}}' \
  | python3 ~/em_sonify_mcp_server.py \
  | python3 -c 'import base86, json, sys; resp = json.loads(sys.stdin.readline()); [print(b["type"], b.get("text") or f"{b[\"mimeType\"]} ({len(base64.b64decode(b[\"data\"]))} bytes)") for b in resp["result"]["content"]]'
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"sonify_rf_batch","arguments":{"play":false,"items":[{"bssid":"AA:BB:CC:11:22:33","essid":"AP_24G","rssi":-72},{"bssid":"DD:EE:FF:44:55:66","essid":"AP_5G","rssi":-44}]}}}' \
  | python3 ~/em_sonify_mcp_server.py
cat << 'EOF' > ~/em_sonify_mcp_server.py
#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys

SCRIPT_PATH = os.path.expanduser(os.environ.get("EM_SONIFY_SCRIPT", "~/em_sonify_mcp.sh"))
SERVER_INFO = {"name": "em-sonify-mcp", "version": "1.1.0"}

SONIFY_RF_SCHEMA = {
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

SONIFY_RF_BATCH_SCHEMA = {
    "name": "sonify_rf_batch",
    "description": "Sonify a sequence of BSSID, ESSID, and RSSI entries and return combined MCP audio content.",
    "inputSchema": {
        "type": "object",
        "required": ["items"],
        "properties": {
            "items": {
                "type": "array",
                "description": "Ordered list of RF entries to sonify in sequence",
                "minItems": 1,
                "items": {
                    "type": "object",
                    "properties": {
                        "bssid": {"type": "string", "default": "00:00:00:00:00:00"},
                        "essid": {"type": "string", "default": "UNKNOWN_ESSID"},
                        "rssi": {"type": "number", "default": -65},
                        "out_wav": {"type": "string"},
                    },
                },
            },
            "play": {
                "type": "boolean",
                "description": "Play each generated WAV in sequence if a terminal player is available",
                "default": False,
            },
            "out_prefix": {
                "type": "string",
                "description": "Base path prefix when item out_wav is omitted",
                "default": "/tmp/em_batch",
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


def invoke_script(bssid, essid, rssi, out_wav, play):
    if not os.path.isfile(SCRIPT_PATH):
        raise RuntimeError(f"Sonification script not found at {SCRIPT_PATH}")

    cmd = [
        SCRIPT_PATH,
        "--bssid", str(bssid),
        "--essid", str(essid),
        "--rssi", str(int(round(float(rssi)))),
        "--out", str(out_wav),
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

    stdout_lines = [line.strip() for line in proc.stdout.splitlines() if line.strip()]
    if not stdout_lines:
        raise RuntimeError("No JSON payload emitted by sonification script.")

    return json.loads(stdout_lines[-1])


def run_sonify_rf(args):
    bssid = str(args.get("bssid", "00:00:00:00:00:00"))
    essid = str(args.get("essid", "UNKNOWN_ESSID"))
    rssi = args.get("rssi", -65)
    out_wav = str(args.get("out_wav", "/tmp/em_spectrum_scan.wav"))
    play = bool(args.get("play", False))

    parsed = invoke_script(bssid, essid, rssi, out_wav, play)
    return {"content": parsed.get("content", []), "isError": False}


def run_sonify_rf_batch(args):
    items = args.get("items")
    if not isinstance(items, list) or len(items) == 0:
        raise ValueError("'items' must be a non-empty list of RF entries.")

    play = bool(args.get("play", False))
    out_prefix = str(args.get("out_prefix", "/tmp/em_batch"))

    combined_content = []
    for idx, item in enumerate(items):
        if not isinstance(item, dict):
            raise ValueError(f"Batch item at index {idx} must be an object.")
        bssid = str(item.get("bssid", "00:00:00:00:00:00"))
        essid = str(item.get("essid", "UNKNOWN_ESSID"))
        rssi = item.get("rssi", -65)
        safe_tag = re.sub(r"[^A-Za-z0-9_.-]+", "_", bssid) or f"idx{idx}"
        default_wav = f"{out_prefix}_{idx:02d}_{safe_tag}.wav"
        out_wav = str(item.get("out_wav") or default_wav)

        parsed = invoke_script(bssid, essid, rssi, out_wav, play)
        for block in parsed.get("content", []):
            if isinstance(block, dict) and block.get("type") == "text":
                block = {**block, "text": f"[{idx + 1}/{len(items)}] {block.get('text', '')}"}
            combined_content.append(block)

    return {"content": combined_content, "isError": False}


def handle_message(msg):
    method = msg.get("method")
    msg_id = msg.get("id")
    params = msg.get("params") or {}

    if method == "initialize":
        client_version = params.get("protocolVersion", "2024-11-05")
        send_response(
            msg_id,
            {
                "protocolVersion": client_version,
                "capabilities": {"tools": {}},
                "serverInfo": SERVER_INFO,
            },
        )
    elif method == "notifications/initialized": su
        return
    elif method == "ping":
        send_response(msg_id, {})
    elif method == "tools/list":
        send_response(msg_id, {"tools": [SONIFY_RF_SCHEMA, SONIFY_RF_BATCH_SCHEMA]})
    elif method == "tools/call":
        tool_name = params.get("name")
        arguments = params.get("arguments") or {}
        try:
            if tool_name == "sonify_rf":
                result = run_sonify_rf(arguments)
            elif tool_name == "sonify_rf_batch":
                result = run_sonify_rf_batch(arguments)
            else:
                send_response(
                    msg_id,
                    error={"code": -32601, "message": f"Unknown tool: {tool_name}"},
                )
                return
            send_response(msg_id, result)
        except Exception as exc:
            send_response(
                msg_id,
                {
                    "content": [{"type": "text", "text": f"Error: {exc}"}],
                    "isError": True,
                },
            )
    elif msg_id is not None:
        send_response(
            msg_id,
            error={"code": -32601, "message": f"Method not found: {method}"},
        )


def main():
    for raw_line in sys.stdin:
        line = raw_line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError as exc:
            sys.stderr.write(f"[!] Invalid JSON-RPC frame: {exc}\n")
            sys.stderr.flush()
            continue
        handle_message(msg)


if __name__ == "__main__":
    main()
EOF
chmod +x ~/em_sonify_mcp_server.py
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
