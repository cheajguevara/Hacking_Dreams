# CortexM0_open_Source_to_be_checkin

Open-source **ARM Cortex-M0 SoC IDE** running on cycle-accurate **Verilator RTL** with an embedded **240×320 RGB565 Virtual LCD** and live **UART Console**.

## Architecture: Compiled-Only Runtime + Encrypted Source Vault
- **`runtime_bin/`** contains **only compiled binaries** (stripped x86_64 native `.so` IDE modules, pre-compiled `sim_dbg` Verilator RTL binary, and pre-compiled ARM Thumb `.hex`/`.lst` firmware images) — **zero `.py`, `.c`, `.S`, `.h`, `.v`, or `.cpp` source files** exist outside the encrypted vault.
- **`cortexm0_ide_vault.tar.gz.enc`** holds the complete human-readable source code (`RTL/`, `firmware/`, `ide/`, `build_arm.sh`, `How_to_run.txt`, `IDE_README.md`), encrypted with **OpenSSL AES-256-CBC (PBKDF2-SHA256, 100,000 iterations)**.

## Prerequisites (Linux x86_64, Python 3.12)
```bash
sudo apt update
sudo apt install -y python3-venv libxcb-cursor0 openssl
python3 -m venv .venv
source .venv/bin/activate
pip install PySide6
```
*(To edit and rebuild C/Verilog source after unlocking the vault, also install `gcc-arm-none-eabi binutils-arm-none-eabi verilator build-essential`.)*

## Run the IDE
```bash
cd CortexM0_open_Source_to_be_checkin
bash launch_ide.sh
```

The authentication screen opens with **two masked (`*`) boxes**:
1. **Enter Password** (to run the compiled IDE & Verilator RTL): Enter `ajay` + current 24-hour `HHMM` and press **Enter** — no access key needed to run.
2. **Need to access the full code? Enter Access Key** (click the second box or press **Tab**): Enter the **Access Key** to decrypt `cortexm0_ide_vault.tar.gz.enc` and extract all full source files locally.
