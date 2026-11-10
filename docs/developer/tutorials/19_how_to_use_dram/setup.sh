#!/usr/bin/env bash
set -euo pipefail

tutorial_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$tutorial_dir/../../../.." && pwd)"
venv_dir="$repo_root/venv"
jobs="${JOBS:-4}"

# The local prefix also supports an existing user-installed RISC-V toolchain.
export PATH="$venv_dir/bin:$HOME/.local/opt/riscv-gnu-toolchain/usr/bin:$PATH"
export PYTHONPATH="${PYTHONPATH:-}"
export LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-}"
source "$repo_root/sourceme_systemc.sh"

install_packages() {
    if ! command -v apt-get >/dev/null; then
        echo "Install these host dependencies with your package manager: $*" >&2
        exit 1
    fi
    if [ "$(id -u)" = 0 ]; then
        apt-get update
        apt-get install -y "$@"
    else
        echo "Installing missing host dependencies (sudo may ask for your password)."
        sudo apt-get update
        sudo apt-get install -y "$@"
    fi
}

case "${1:-setup}" in
    setup)
        packages=()
        if ! command -v cc >/dev/null || ! command -v c++ >/dev/null || ! command -v make >/dev/null; then
            packages+=(build-essential)
        fi
        command -v git >/dev/null || packages+=(git)
        command -v python3 >/dev/null || packages+=(python3 python3-venv)
        command -v riscv64-unknown-elf-gcc >/dev/null || packages+=(gcc-riscv64-unknown-elf)
        [ -f /usr/include/zlib.h ] || packages+=(zlib1g-dev)
        if [ "${#packages[@]}" -gt 0 ]; then
            install_packages "${packages[@]}"
        fi

        echo "Preparing the Python environment."
        cd "$repo_root"
        git submodule update --init --recursive
        if [ ! -x "$venv_dir/bin/python" ]; then
            if ! python3 -m venv "$venv_dir"; then
                install_packages python3-venv
                python3 -m venv "$venv_dir"
            fi
        fi
        requirements_stamp="$venv_dir/.dramsys-tutorial-requirements"
        if [ ! -f "$requirements_stamp" ] ||
            [ "$repo_root/core/requirements.txt" -nt "$requirements_stamp" ] ||
            [ "$repo_root/gapy/requirements.txt" -nt "$requirements_stamp" ] ||
            [ "$tutorial_dir/setup.sh" -nt "$requirements_stamp" ]; then
            "$venv_dir/bin/python" -m pip install \
                -r core/requirements.txt -r gapy/requirements.txt 'cmake>=3.24,<4'
            touch "$requirements_stamp"
        fi

        echo "Building SystemC, DRAMSys and the tutorial simulator."
        make -j "$jobs" CMAKE="$venv_dir/bin/cmake" dramsys_preparation
        make CMAKE="$venv_dir/bin/cmake" TARGETS=my_system MODULES="$tutorial_dir/solution" CMAKE_FLAGS="-j $jobs" build
        touch "$venv_dir/.dramsys-tutorial-ready"
        echo "Setup complete. Edit my_system.py, then run: make all run"
        ;;
    run)
        shift
        if [ ! -f "$venv_dir/.dramsys-tutorial-ready" ] ||
            [ ! -f "$repo_root/third_party/DRAMSys/libDRAMSys_Simulator.so" ]; then
            echo "Run 'make setup' in the DRAM tutorial directory first." >&2
            exit 1
        fi
        exec "$@"
        ;;
    *)
        echo "Usage: bash setup.sh [setup | run <command> [arguments...]]" >&2
        exit 1
        ;;
esac
