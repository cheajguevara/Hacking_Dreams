#!/usr/bin/env bash
set -euo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)

if [ -x "$DIR/.venv/bin/python" ]; then
    PYTHON="$DIR/.venv/bin/python"
elif python3 -c "import PySide6" >/dev/null 2>&1; then
    PYTHON="python3"
elif [ -x "$HOME/I-M-AJ/INFOS_FPGA_ASIC/ARM_RISCV_DEMO_SOC/RISCV_FULL_SOL_DRONE/.venv/bin/python" ]; then
    PYTHON="$HOME/I-M-AJ/INFOS_FPGA_ASIC/ARM_RISCV_DEMO_SOC/RISCV_FULL_SOL_DRONE/.venv/bin/python"
else
    echo "[ERROR] PySide6 not found. Create a virtual environment and install PySide6:"
    echo "        python3 -m venv \"$DIR/.venv\""
    echo "        \"$DIR/.venv/bin/pip\" install PySide6"
    exit 1
fi

export CM0_VAULT_DIR="$DIR"

# If full source has been unlocked locally (via Access Key), run directly from source
if [ -f "$DIR/ide/main.py" ] && [ -f "$DIR/ide/password_gate.py" ]; then
    if ! "$PYTHON" "$DIR/ide/password_gate.py"; then
        echo "[ACCESS DENIED] IDE not started."
        exit 1
    fi
    exec "$PYTHON" "$DIR/ide/main.py" "$@"
fi

# Compiled-only runtime mode (ZERO .py/.c/.v source files on disk)
RT_DIR="$DIR/runtime_bin"
if [ ! -d "$RT_DIR/bin" ] || [ ! -x "$RT_DIR/sim_dbg" ]; then
    echo "[ERROR] Compiled runtime not found in $RT_DIR"
    exit 1
fi

export PYTHONPATH="$RT_DIR/bin${PYTHONPATH:+:$PYTHONPATH}"
export CM0_ASSET_DIR="$RT_DIR/assets"
export CM0_SIM_DBG="$RT_DIR/sim_dbg"
export CM0_PREBUILT_FW="$RT_DIR/prebuilt_fw"

# Step 1: Sober Natasha authentication screen (Box 1 = Password to Run, Box 2 = Access Key for Source)
if ! "$PYTHON" -c "import sys, password_gate; sys.exit(password_gate.main())"; then
    echo "[ACCESS DENIED] IDE not started."
    exit 1
fi

# Step 2: Launch compiled IDE (or unlocked source IDE if user just unlocked it in Box 2!)
if [ -f "$DIR/ide/main.py" ]; then
    unset CM0_PREBUILT_FW
    exec "$PYTHON" "$DIR/ide/main.py" "$@"
else
    exec "$PYTHON" -c "import main; main.main()" "$@"
fi
