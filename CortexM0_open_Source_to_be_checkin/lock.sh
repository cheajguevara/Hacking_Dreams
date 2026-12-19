#!/usr/bin/env bash
set -euo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)
VAULT="$DIR/cortexm0_ide_vault.tar.gz.enc"
RT_DIR="$DIR/runtime_bin"

for item in RTL firmware ide build_arm.sh How_to_run.txt IDE_README.md; do
    if [ ! -e "$DIR/$item" ]; then
        echo "[ERROR] Missing '$item'. Unlock the source vault first before re-locking."
        exit 1
    fi
done

# Locate Cython for compiling Python IDE modules to native .so ELF binaries
CYTHON_PY=""
if [ -x "/tmp/cython_build_venv/bin/python" ]; then
    CYTHON_PY="/tmp/cython_build_venv/bin/python"
elif python3 -c "import Cython" >/dev/null 2>&1; then
    CYTHON_PY="python3"
else
    echo "[ERROR] Cython is required to rebuild compiled runtime binaries."
    echo "        Install in a venv: python3 -m venv /tmp/cython_build_venv && /tmp/cython_build_venv/bin/pip install cython setuptools"
    exit 1
fi

read -rsp "Enter Access Key to encrypt full source vault: " ACCESS_KEY
echo ""
read -rsp "Confirm Access Key: " ACCESS_KEY_2
echo ""

if [ -z "$ACCESS_KEY" ] || [ "$ACCESS_KEY" != "$ACCESS_KEY_2" ]; then
    echo "[ERROR] Access keys do not match or are empty. Aborted."
    exit 1
fi

echo "[1/4] Building pre-compiled Verilator RTL binary (sim_dbg)..."
rm -rf "$RT_DIR"
mkdir -p "$RT_DIR/bin" "$RT_DIR/prebuilt_fw" "$RT_DIR/assets"
CM0_SIM_CACHE="$DIR/ide/sim_build" bash "$DIR/ide/build_sim.sh"
cp "$DIR/ide/sim_build/sim_dbg" "$RT_DIR/sim_dbg"
strip --strip-unneeded "$RT_DIR/sim_dbg" || true
chmod +x "$RT_DIR/sim_dbg"

echo "[2/4] Pre-compiling ARM Cortex-M0 firmware images (.hex + assembly-only .lst)..."
TMP_FW=$(mktemp -d /tmp/cm0_fw_build.XXXXXX)
trap 'rm -rf "$TMP_FW"' EXIT
for src_name in sim_uart_lcd prog1_uart prog2_fibonacci; do
    arm-none-eabi-gcc -mcpu=cortex-m0 -mthumb -ffreestanding -nostdlib -Os -Wall \
        -I"$DIR/firmware" -T "$DIR/firmware/link.ld" \
        "$DIR/firmware/startup.S" "$DIR/firmware/${src_name}.c" \
        -lgcc -o "$TMP_FW/${src_name}.elf"
    arm-none-eabi-objcopy -O binary --gap-fill=0 --pad-to=65536 \
        "$TMP_FW/${src_name}.elf" "$TMP_FW/${src_name}.bin"
    {
        echo "@0000"
        od -An -tx4 -v -w4 "$TMP_FW/${src_name}.bin" | awk '{print $1}'
    } > "$RT_DIR/prebuilt_fw/${src_name}.hex"
    # Disassembly ONLY (-d without -S) so zero C source lines appear in .lst
    arm-none-eabi-objdump -d "$TMP_FW/${src_name}.elf" > "$RT_DIR/prebuilt_fw/${src_name}.lst"
done

echo "[3/4] Compiling Python IDE modules into stripped native .so binaries (Cython)..."
TMP_CY=$(mktemp -d /tmp/cm0_cy_build.XXXXXX)
cp "$DIR/ide/"*.py "$TMP_CY/"
"$CYTHON_PY" - <<PYEOF
import glob, os
from setuptools import setup, Extension
from Cython.Build import cythonize

os.chdir("$TMP_CY")
mods = sorted(glob.glob("*.py"))
exts = [Extension(os.path.splitext(m)[0], [m]) for m in mods]
setup(
    script_args=["build_ext", "--inplace"],
    ext_modules=cythonize(exts, compiler_directives={"language_level": "3"}, quiet=True),
)
PYEOF
cp "$TMP_CY/"*.so "$RT_DIR/bin/"
strip --strip-unneeded "$RT_DIR/bin/"*.so || true
rm -rf "$TMP_CY"
cp "$DIR/ide/assets/natasha.png" "$RT_DIR/assets/natasha.png"

echo "[4/4] Encrypting full source code into AES-256 vault & cleaning plaintext..."
rm -rf "$DIR/build" "$DIR/ide/fw_build" "$DIR/ide/sim_build" "$DIR/ide/__pycache__" "$DIR/__pycache__"

tar -czf - -C "$DIR" RTL firmware ide build_arm.sh How_to_run.txt IDE_README.md \
    | openssl enc -aes-256-cbc -salt -pbkdf2 -iter 100000 -md sha256 \
      -out "$VAULT" -pass "pass:$ACCESS_KEY"

# Remove ALL plaintext source files after successful build & encryption
rm -rf "$DIR/RTL" "$DIR/firmware" "$DIR/ide" "$DIR/build_arm.sh" "$DIR/How_to_run.txt" "$DIR/IDE_README.md"

echo "[LOCKED] Done!"
echo "  - Compiled runtime (zero source files): $RT_DIR"
echo "  - Encrypted source vault (Access Key):  $VAULT"
