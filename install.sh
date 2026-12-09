#!/bin/bash
mkdir -p ~/lab/php-debug
cat << 'EOF' > ~/lab/php-debug/start_php_lab.sh
#!/usr/bin/env bash
set -euo pipefail

SESSION="php_lab"
WINDOW="capture"
LAB_DIR="$HOME/lab/php-debug"
ROUTER="$LAB_DIR/logger.php"
WATCHER="$LAB_DIR/watch_jsonl.py"
LOG_FILE="$LAB_DIR/requests.log"
HOST_BIND="127.0.0.1:8080"

METHOD_FILTER="${1:-*}"
PREFIX_FILTER="${2:-*}"

if tmux has-session -t "$SESSION" 2>/dev/null; then
    exec tmux attach-session -t "$SESSION"
fi

for req in "$ROUTER" "$WATCHER"; do
    if [[ ! -f "$req" ]]; then
        echo "[!] Falta el archivo requerido: $req" >&2
        exit 1
    fi
done

mkdir -p "$LAB_DIR"
touch "$LOG_FILE"

tmux new-session -d -s "$SESSION" -n "$WINDOW" \
    "php -S $HOST_BIND $ROUTER"

tmux split-window -v -t "$SESSION:$WINDOW" \
    "tail -f $LOG_FILE | python3 $WATCHER '$METHOD_FILTER' '$PREFIX_FILTER'"

tmux select-pane -t "$SESSION:$WINDOW.1"

exec tmux attach-session -t "$SESSION"
EOF
chmod +x ~/lab/php-debug/start_php_lab.sh
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","clientInfo":{"name":"mcp-smoke-client","version":"1.0.0"}}}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
  '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"scan_and_sonify_rf","arguments":{"max_items":4,"play":false}}}' \
  | python3 ~/em_sonify_mcp_server.py \
  | python3 -c '
import base64, json, sys

for raw in sys.stdin:
    line = raw.strip()
    if not line:
        continue
    msg = json.loads(line)
    mid = msg.get("id")
    res = msg.get("result") or {}
    if mid == 1:
        srv = res.get("serverInfo")
        proto = res.get("protocolVersion")
        print(f"[id=1 initialize] server={srv} proto={proto}")
    elif mid == 2:
        names = [t.get("name") for t in res.get("tools", [])]
        print(f"[id=2 tools/list] tools={names}")
    elif mid == 3:
        is_err = res.get("isError")
        print(f"[id=3 scan_and_sonify_rf] isError={is_err}")
        for block in res.get("content", []):
            btype = block.get("type")
            if btype == "text":
                print("  TEXT:", block.get("text"))
            elif btype == "audio":
                raw_wav = base64.b64decode(block.get("data", ""))
                mime = block.get("mimeType")
                print(f"  AUDIO: mime={mime} bytes={len(raw_wav)}")
'
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","clientInfo":{"name":"mcp-smoke-client","version":"1.0.0"}}}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
  '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"scan_and_sonify_rf","arguments":{"max_items":4,"play":false}}}' \
  | python3 ~/em_sonify_mcp_server.py \
  | python3 -c '
import base64, json, sys
for raw in sys.stdin:
    if not raw.strip():
        continue
    msg = json.loads(raw)
    mid = msg.get("id")
    res = msg.get("result") or {}
    if mid == 1:
        print(f"[id=1 initialize] server={res.get(\"serverInfo\")} proto={res.get(\"protocolVersion\")}")
    elif mid == 2:
        names = [t.get("name") for t in res.get("tools", [])]
        print(f"[id=2 tools/list] tools={names}")
    elif mid == 3:
        print(f"[id=3 scan_and_sonify_rf] isError={res.get(\"isError\")}")
        for block in res.get("content", []):
            btype = block.get("type")
            if btype == "text":
                print("  TEXT:", block.get("text"))
            elif btype == "audio":
                raw_wav = base64.b64decode(block.get("data", ""))
                print(f"  AUDIO: mime={block.get(\"mimeType\")} bytes={len(raw_wav)}")
'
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
                "description": "Optional wireless interface name (e.g., wlan0)",
            },
            "max_items": {
                "type": "integer",
                "description": "Maximum number of strongest APs to sonify",
                "default": 8,
            },
            "play": {
                "type": "boolean",
                "description": "Play each generated WAV in sequence if a terminal player is available",
                "default": False,
            },
            "out_prefix": {
                "type": "string",
                "description": "Base path prefix for generated batch WAV files",
                "default": "/tmp/em_scan",
            },
        },
    },
}

printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","clientInfo":{"name":"mcp-smoke-client","version":"1.0.0"}}}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
  '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"scan_and_sonify_rf","arguments":{"max_items":4,"play":false}}}' \
  | python3 ~/em_sonify_mcp_server.py \
  | python3 -c '
import base64, json, sys

for raw in sys.stdin:
    line = raw.strip()
    if not line:
        continue
    msg = json.loads(line)
    mid = msg.get("id")
    res = msg.get("result") or {}
    if mid == 1:
        srv = res.get("serverInfo")
        proto = res.get("protocolVersion")
        print(f"[id=1 initialize] server={srv} proto={proto}")
    elif mid == 2:
        names = [t.get("name") for t in res.get("tools", [])]
        print(f"[id=2 tools/list] tools={names}")
    elif mid == 3:
        print(f"[id=3 scan_and_sonify_rf] isError={res.get(\"isError\")}")
        for block in res.get("content", []):
            btype = block.get("type")
            if btype == "text":
                print("  TEXT:", block.get("text"))
            elif btype == "audio":
                raw_wav = base64.b64decode(block.get("data", ""))
                mime = block.get("mimeType")
                print(f"  AUDIO: mime={mime} bytes={len(raw_wav)}")
'
def send_response(msg_id, result=None, error=None):
    payload = {"jsonrpc": "2.0", "id": msg_id}
    if error is not None:
        payload["error"] = error
    else:
        payload["result"] = result
    sys.stdout.write(json.dumps(payload) + "\n")
    sys.stdout.flush()


def have_cmd(name):
    return shutil.which(name) is not None


def _pct_to_dbm(pct):
    pct = max(0.0, min(100.0, float(pct)))
    return int(round((pct / 2.0) - 100.0))


def _parse_nmcli_wifi(output):
    entries = []
    for raw_line in output.splitlines():
        if not raw_line.strip():
            continue
        unescaped = raw_line.replace(r"\:", "__COLON__")
        parts = unescaped.split(":")
        if len(parts) < 3:
            continue
        bssid = parts[0].replace("__COLON__", ":").strip().upper()
        signal_str = parts[-1].strip()
        essid = ":".join(parts[1:-1]).replace("__COLON__", ":").strip() or "<HIDDEN>"
        if not re.match(r"^[0-9A-F]{2}(:[0-9A-F]{2}){5}$", bssid):
            continue
        try:
            rssi = _pct_to_dbm(float(signal_str))
        except ValueError:
            rssi = -65
        entries.append({"bssid": bssid, "essid": essid, "rssi": rssi})
    return entries


def _parse_termux_wifi(output):
    data = json.loads(output)
    if not isinstance(data, list):
        return []
    entries = []
    for ap in data:
        if not isinstance(ap, dict):
            continue
        bssid = str(ap.get("bssid", "")).strip().upper()
        if not re.match(r"^[0-9A-F]{2}(:[0-9A-F]{2}){5}$", bssid):
            continue
        essid = str(ap.get("ssid") or "<HIDDEN>").strip()
        rssi_raw = ap.get("rssi")
        if rssi_raw is None:
            rssi_raw = ap.get("level", -65)
        try:
            rssi = int(round(float(rssi_raw)))
        except (TypeError, ValueError):
            rssi = -65
        entries.append({"bssid": bssid, "essid": essid, "rssi": rssi})
    return entries


def _detect_wireless_ifaces():
    ifaces = []
    net_dir = "/sys/class/net"
    if os.path.isdir(net_dir):
        for name in sorted(os.listdir(net_dir)):
            if os.path.isdir(os.path.join(net_dir, name, "wireless")):
                ifaces.append(name)
    return ifaces


def _parse_iw_scan(output):
    entries = []
    current = None
    for line in output.splitlines():
        bss_match = re.match(r"^BSS\s+([0-9a-fA-F]{2}(?::[0-9a-fA-F]{2}){5})", line.strip())
        if bss_match:
            if current and current.get("bssid"):
                entries.append(current)
            current = {
                "bssid": bss_match.group(1).upper(),
                "essid": "<HIDDEN>",
                "rssi": -65,
            }
            continue
        if current is None:
            continue
        sig_match = re.search(r"signal:\s*(-?\d+(?:\.\d+)?)\s*dBm", line)
        if sig_match:
            current["rssi"] = int(round(float(sig_match.group(1))))
        ssid_match = re.match(r"^\s*SSID:\s*(.*)$", line)
        if ssid_match:
            val = ssid_match.group(1).strip()
            if val:
                current["essid"] = val
    if current and current.get("bssid"):
        entries.append(current)
    return entries


def scan_nearby_aps(interface=None, max_items=8):
    errors = []
    raw_entries = []

    if have_cmd("nmcli"):
        cmd = ["nmcli", "-t", "-f", "BSSID,SSID,SIGNAL", "dev", "wifi", "list"]
        if interface:
            cmd.extend(["ifname", interface])
        proc = subprocess.run(cmd, capture_output=True, text=True)
        if proc.returncode == 0 and proc.stdout.strip():
            raw_entries = _parse_nmcli_wifi(proc.stdout)
        else:
            errors.append(f"nmcli failed: {proc.stderr.strip() or 'no output'}")

    if not raw_entries and have_cmd("termux-wifi-scaninfo"):
        proc = subprocess.run(["termux-wifi-scaninfo"], capture_output=True, text=True)
        if proc.returncode == 0 and proc.stdout.strip():
            try:
                raw_entries = _parse_termux_wifi(proc.stdout)
            except json.JSONDecodeError as exc:
                errors.append(f"termux-wifi-scaninfo JSON parse error: {exc}")
        else:
            errors.append(f"termux-wifi-scaninfo failed: {proc.stderr.strip() or 'no output'}")

    if not raw_entries and have_cmd("iw"):
        targets = [interface] if interface else _detect_wireless_ifaces()
        for iface in targets:
            proc = subprocess.run(["iw", "dev", iface, "scan"], capture_output=True, text=True)
            if proc.returncode == 0 and proc.stdout.strip():
                raw_entries = _parse_iw_scan(proc.stdout)
                if raw_entries:
                    break
            else:
                errors.append(f"iw dev {iface} scan failed: {proc.stderr.strip() or 'no output'}")

    if not raw_entries:
        detail = "; ".join(errors) if errors else "no supported wireless scanner found (nmcli/termux-wifi-scaninfo/iw)"
        raise RuntimeError(f"Live wireless scan returned no APs: {detail}")

    by_bssid = {}
    for item in raw_entries:
        bssid = item["bssid"]
        if bssid not in by_bssid or item["rssi"] > by_bssid[bssid]["rssi"]:
            by_bssid[bssid] = item

    sorted_aps = sorted(by_bssid.values(), key=lambda x: x["rssi"], reverse=True)
    limit = max(1, int(max_items))
    return sorted_aps[:limit]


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


def run_scan_and_sonify_rf(args):
    interface = args.get("interface")
    max_items = args.get("max_items", 8)
    play = bool(args.get("play", False))
    out_prefix = str(args.get("out_prefix", "/tmp/em_scan"))

    scanned_items = scan_nearby_aps(interface=interface, max_items=max_items)
    return run_sonify_rf_batch(
        {
            "items": scanned_items,
            "play": play,
            "out_prefix": out_prefix,
        }
    )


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
    elif method == "notifications/initialized":
        return
    elif method == "ping":
        send_response(msg_id, {})
    elif method == "tools/list":
        send_response(
            msg_id,
            {"tools": [SONIFY_RF_SCHEMA, SONIFY_RF_BATCH_SCHEMA, SCAN_AND_SONIFY_SCHEMA]},
        )
    elif method == "tools/call":
        tool_name = params.get("name")
        arguments = params.get("arguments") or {}
        try:
            if tool_name == "sonify_rf":
                result = run_sonify_rf(arguments)
            elif tool_name == "sonify_rf_batch":
                result = run_sonify_rf_batch(arguments)
            elif tool_name == "scan_and_sonify_rf":
                result = run_scan_and_sonify_rf(arguments)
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
