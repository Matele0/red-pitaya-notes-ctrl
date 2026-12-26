#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status
set -e

echo "=========================================================="
echo " Red Pitaya Notes WSL Dependency Installer"
echo "=========================================================="

# Check if running under WSL
if ! grep -q -i microsoft /proc/version; then
    echo "WARNING: This script does not appear to be running under Windows Subsystem for Linux (WSL)."
    echo "It is designed for Debian/Ubuntu environments in WSL."
    read -p "Do you want to continue anyway? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Update package repositories
echo "--> Updating package lists..."
sudo apt-get update

# List of required packages
PACKAGES=(
    # General build tools
    "build-essential"
    "device-tree-compiler"
    "curl"
    "git"
    "unzip"
    "zip"
    "rsync"
    "dos2unix"

    # Cross-compilation tools for Zynq ARMv7
    "gcc-arm-linux-gnueabihf"
    "g++-arm-linux-gnueabihf"

    # Bare-metal ARM toolchain (FSBL is rebuilt in WSL after patching)
    "gcc-arm-none-eabi"
    "libnewlib-arm-none-eabi"

    # Kernel compilation dependencies
    "bc"
    "bison"
    "flex"
    "libssl-dev"

    # OS image and loop filesystem utilities
    "debootstrap"
    "qemu-user-static"
    "binfmt-support"
    "squashfs-tools"
    "parted"
    "dosfstools"
    "e2fsprogs"
    "zerofree"
    "u-boot-tools"
)

echo "--> Installing dependencies..."
sudo apt-get install -y "${PACKAGES[@]}"

# Loop device check for WSL
echo "--> Checking loop device support (needed for building SD card images)..."
if [ ! -e /dev/loop-control ]; then
    echo "WARNING: /dev/loop-control was not found."
    echo "To build rootfs images, you may need loop device support."
    echo "Typically, WSL2 automatically handles loop devices when run as root (sudo losetup)."
    echo "If you run into issues with 'losetup' or 'partprobe', please run:"
    echo "  sudo modprobe loop"
else
    echo "[OK] Loop device control interface detected."
fi

# Summary / verification
echo "=========================================================="
echo " Installation Complete!"
echo "=========================================================="
echo "Installed compilers and tools:"
if command -v arm-linux-gnueabihf-gcc >/dev/null 2>&1; then
    echo "  Cross-compiler: $(arm-linux-gnueabihf-gcc --version | head -n 1)"
else
    echo "  ERROR: arm-linux-gnueabihf-gcc was not found in PATH."
fi

if command -v dtc >/dev/null 2>&1; then
    echo "  Device Tree Compiler: $(dtc --version)"
else
    echo "  ERROR: dtc (device tree compiler) was not found in PATH."
fi

echo "  QEMU ARM Static: $(qemu-arm-static -version | head -n 1)"
echo "=========================================================="
echo "You can now run 'make' to compile FPGA projects, kernels, and images."
echo "Make sure that if you are using Xilinx tools (Vivado/Vitis/Bootgen) on Windows,"
echo "you have set the XILINX_WIN_DIR environment variable or placed them in the default"
echo "location (e.g. D:/AMDDesignTools/2026.1) as defined in the Makefile."
echo "=========================================================="
