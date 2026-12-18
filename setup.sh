#!/bin/bash
termux-wake-lock
nohup ~/watch_kali_bg.sh >/dev/null 2>&1 &
pgrep -f "[w]atch_kali_bg.sh" && tail -n 10 ~/kali-bg.log
# ==========================================
# 🔧 NUCLEIFUZZER DEPENDENCY ENGINE (v3.3 PRO)
# ==========================================
ps aux | grep -E "[p]ulseaudio|[p]ipewire|[k]ali|[p]root"
# ------------------------------------------
# ⚡ FAST CHECK MODE (NEW)
# ------------------------------------------

FAST_CHECK="${FAST_CHECK:-true}"

# ------------------------------------------
# 🌐 NETWORK FIX (SAFE + OPTIONAL)
# ------------------------------------------

fix_network() {

    if [ "$FAST_CHECK" = true ]; then
        return
    fi

    echo "[*] Fixing network issues..."

    sudo sysctl -w net.ipv6.conf.all.disable_ipv6=1 &>/dev/null

    export GODEBUG=netdns=go

    echo "[OK] Network configured (IPv4 forced)"
}

# ------------------------------------------
# 🌐 INTERNET CHECK
# ------------------------------------------

check_internet() {

    if curl -Is https://google.com --max-time 5 &>/dev/null; then
        return 0
    fi

    if wget -q --spider https://google.com; then
        return 0
    fi

    return 1
}

# ------------------------------------------
# 📦 SMART INSTALLER
# ------------------------------------------

install_tool() {
    local name="$1"
    local cmd="$2"

    if command -v "$name" &>/dev/null; then
        echo "[OK] $name already installed"
        return
    fi

    echo "[*] Installing: $name"
    eval "$cmd" &>/dev/null || {
        echo "[ERROR] Failed to install $name"
    }
}

# ------------------------------------------
# 🐍 PYTHON INSTALLER
# ------------------------------------------

install_python_module() {
    local module="$1"

    python3 -c "import $module" &>/dev/null && return

    echo "[*] Installing Python module: $module"
    pip3 install --break-system-packages "$module" &>/dev/null
}

# ------------------------------------------
# 🧠 GO INSTALL (SMART)
# ------------------------------------------

install_go() {

    if command -v go &>/dev/null; then
        echo "[OK] Go already installed ($(go version | awk '{print $3}'))"
        return
    fi

    echo "[*] Installing Go..."

    wget -q https://go.dev/dl/go1.26.1.linux-amd64.tar.gz -O /tmp/go.tar.gz
    sudo tar -C /usr/local -xzf /tmp/go.tar.gz

    export PATH="/usr/local/go/bin:$HOME/go/bin:$PATH"

    echo "[OK] Go installed"
}

# ------------------------------------------
# 🧠 URO INSTALL
# ------------------------------------------
ss
ss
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
set
set
install_uro() {

    if command -v uro &>/dev/null; then
        echo "[OK] uro already installed"
        return
    fi

    echo "[*] Installing uro..."

    if command -v pipx &>/dev/null; then
        pipx install uro &>/dev/null
    else
        pip3 install --break-system-packages uro &>/dev/null
    fi
}

# ------------------------------------------
# 🔌 PLUGIN DEPENDENCIES (NEW)
# ------------------------------------------

install_plugins_deps() {

    echo "[*] Checking plugin dependencies..."

    # SubPipe
    if [[ "$ENABLED_PLUGINS" == *"subpipe"* ]]; then
        install_tool "subpipe" "go install github.com/subpipe/subpipe@latest"
    fi

    # Gemini CLI
    if [[ "$ENABLED_PLUGINS" == *"ai_filter"* ]]; then
        if ! command -v gemini &>/dev/null; then
            echo "[*] Installing Gemini CLI..."
            npm install -g @google/gemini-cli &>/dev/null
        else
            echo "[OK] gemini already installed"
        fi
    fi
}

# ------------------------------------------
# 🌐 EXTERNAL RESOURCES
# ------------------------------------------

setup_resources() {

    echo "[*] Setting up external tools..."

    # ParamSpider
    if [ ! -d "$HOME/ParamSpider" ]; then
        git clone https://github.com/0xKayala/ParamSpider "$HOME/ParamSpider" &>/dev/null
    else
        echo "[OK] ParamSpider exists"
    fi

    # Nuclei Templates
    if [ ! -d "$TEMPLATE_DIR" ]; then
        git clone https://github.com/projectdiscovery/nuclei-templates "$TEMPLATE_DIR" &>/dev/null
    else
        echo "[OK] Templates exist"
    fi
}

# ------------------------------------------
# 🚀 MAIN ENGINE
# ------------------------------------------

setup_dependencies() {

    echo "======================================"
    echo "🔧 NucleiFuzzer Dependency Engine (v3.3)"
    echo "======================================"

    export PATH="/usr/local/go/bin:$HOME/go/bin:$HOME/.local/bin:$PATH"

    fix_network

    if ! check_internet; then
        echo "[WARN] Offline mode → skipping installations"
        return
    fi

    echo "[*] Installing system dependencies..."

    sudo apt update -y &>/dev/null
    sudo apt install -y python3 python3-pip jq git curl wget npm &>/dev/null

    install_go

    # Python
    install_python_module "requests"
    install_python_module "urllib3"

    echo "[*] Installing Go tools..."

    export GOPROXY=https://proxy.golang.org,direct
    export GOSUMDB=off

    install_tool "nuclei" "go install github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest"
    install_tool "httpx" "go install github.com/projectdiscovery/httpx/cmd/httpx@latest"
    install_tool "katana" "go install github.com/projectdiscovery/katana/cmd/katana@latest"
    install_tool "waybackurls" "go install github.com/tomnomnom/waybackurls@latest"
    install_tool "gauplus" "go install github.com/bp0lr/gauplus@latest"
    install_tool "hakrawler" "go install github.com/hakluke/hakrawler@latest"

    install_uro

    # 🔌 Plugin tools
    install_plugins_deps

    # 🌐 External resources
    setup_resources
cat << 'EOF' > sim_sde_milstein_nonlinear.py
import numpy as np
import matplotlib.pyplot as plt

# SDE no lineal: dX_t = (mu * X_t - X_t^3) dt + sigma * X_t dW_t
mu = 1.0          # parámetro de bifurcación / pozo doble
sigma = 0.8       # intensidad de ruido multiplicativo
T = 15.0
dt = 0.002
n_steps = int(T / dt)
n_paths = 500

X0 = 1.4
Y0 = -0.7         # condiciones iniciales en lados opuestos para observar sincronización
seed = 42

rng = np.random.default_rng(seed)
t = np.linspace(0.0, T, n_steps + 1)
sqrt_dt = np.sqrt(dt)


def milstein_step(x: np.ndarray, dw: np.ndarray, dt: float, mu: float, sigma: float) -> np.ndarray:
    drift = mu * x - x**3
    diffusion = sigma * x * dw
    milstein_corr = 0.5 * (sigma**2) * x * (dw**2 - dt)
    x_next = x + drift * dt + diffusion + milstein_corr
    # Protección numérica ante explosión transitoria en pasos grandes
    return np.clip(x_next, -1e6, 1e6)


# 1) Ruido común (ambas copias reciben el mismo dW1)
Xc = np.empty((n_paths, n_steps + 1))
Yc = np.empty((n_paths, n_steps + 1))
Xc[:, 0], Yc[:, 0] = X0, Y0

# 2) Ruido independiente (dW1 para Xi, dW2 para Yi)
Xi = np.empty((n_paths, n_steps + 1))
Yi = np.empty((n_paths, n_steps + 1))
Xi[:, 0], Yi[:, 0] = X0, Y0

for k in range(n_steps):
    dw1 = rng.normal(0.0, sqrt_dt, size=n_paths)
    dw2 = rng.normal(0.0, sqrt_dt, size=n_paths)

    Xc[:, k + 1] = milstein_step(Xc[:, k], dw1, dt, mu, sigma)
    Yc[:, k + 1] = milstein_step(Yc[:, k], dw1, dt, mu, sigma)

    Xi[:, k + 1] = milstein_step(Xi[:, k], dw1, dt, mu, sigma)
    Yi[:, k + 1] = milstein_step(Yi[:, k], dw2, dt, mu, sigma)

diff_common = np.abs(Xc - Yc)
diff_indep = np.abs(Xi - Yi)

same_sign_common = np.mean(np.sign(Xc[:, -1]) == np.sign(Yc[:, -1]))
same_sign_indep = np.mean(np.sign(Xi[:, -1]) == np.sign(Yi[:, -1]))

print(f"t = {T:.1f} | Ruido común        -> mediana |X-Y| = {np.median(diff_common[:, -1]):.3e}, mismo signo = {same_sign_common:.1%}")
print(f"t = {T:.1f} | Ruido independiente -> mediana |X-Y| = {np.median(diff_indep[:, -1]):.3e}, mismo signo = {same_sign_indep:.1%}")

fig, axes = plt.subplots(1, 2, figsize=(12.5, 4.8))

# Panel 1: Trayectorias de una realización con ruido común vs independiente
ax = axes[0]
ax.plot(t, Xc[0], color="tab:blue", linewidth=1.6, label="Xc (común)")
ax.plot(t, Yc[0], color="tab:cyan", linestyle="--", linewidth=1.6, label="Yc (común)")
ax.plot(t, Xi[0], color="tab:red", linewidth=1.3, alpha=0.85, label="Xi (indep.)")
ax.plot(t, Yi[0], color="tab:orange", linestyle="--", linewidth=1.3, alpha=0.85, label="Yi (indep.)")
ax.set_xlabel("Tiempo $t$")
ax.set_ylabel("Estado $X_t, Y_t$")
ax.set_title("Trayectoria ejemplo (Milstein)")
ax.grid(True, linestyle="--", alpha=0.4)
ax.legend(loc="best", fontsize=8.5)

# Panel 2: Convergencia de |X_t - Y_t| (mediana y percentiles 25-75)
ax = axes[1]
med_c = np.median(diff_common, axis=0)
q25_c, q75_c = np.percentile(diff_common, [25, 75], axis=0)

med_i = np.median(diff_indep, axis=0)
q25_i, q75_i = np.percentile(diff_indep, [25, 75], axis=0)

eps = 1e-15
ax.plot(t, med_c + eps, color="tab:blue", linewidth=2.0, label="Mediana |Xc - Yc| (común)")
ax.fill_between(t, q25_c + eps, q75_c + eps, color="tab:blue", alpha=0.18)

ax.plot(t, med_i + eps, color="tab:red", linewidth=2.0, label="Mediana |Xi - Yi| (indep.)")
ax.fill_between(t, q25_i + eps, q75_i + eps, color="tab:red", alpha=0.18)

ax.set_yscale("log")
ax.set_xlabel("Tiempo $t$")
ax.set_ylabel(r"$|X_t - Y_t|$ (escala log)")
ax.set_title("Sincronización bajo ruido común")
ax.grid(True, which="both", linestyle="--", alpha=0.4)
ax.legend(loc="best", fontsize=8.5)

plt.tight_layout()
plt.savefig("sde_milstein_nonlinear.png", dpi=150)
print("Gráfica guardada en: sde_milstein_nonlinear.png")
EOF
python3 sim_sde_milstein_nonlinear.py

    echo "======================================"
    echo "✅ Dependencies Ready"
    echo "======================================"
}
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

# Write CSV header once if the file does not exist or is empty
if [ ! -s "$CSV_FILE" ]; then
  printf 'timestamp,volts,amps\n' > "$CSV_FILE"
fi

query_value() {
  local cmd="$1"
  local reply=""
  printf '%s\r\n' "$cmd" >&3
  if IFS= read -r -t 0.8 reply <&3; then
    # Strip trailing CR/LF and whitespace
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
tail -f ~/psu_telemetry.csv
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

