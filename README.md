[![DOI](https://zenodo.org/badge/28404370.svg)](https://zenodo.org/badge/latestdoi/28404370)

# Red Pitaya Notes

Notes on the Red Pitaya Open Source Instrument

http://pavel-demin.github.io/red-pitaya-notes/

---

## Modifications on the Master Branch

The following custom optimizations, fixes, and features have been integrated into this repository:

### 1. Build System & WSL Support
- **Windows Subsystem for Linux (WSL) Build Support**: The main [Makefile](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-1/Makefile) and build scripts auto-detect a WSL environment to seamlessly execute Windows-installed Vivado, Vitis, and Bootgen `.bat` scripts.
- **Kernel Compilation ext4 Performance Fix**: Relocated the Linux kernel source extraction directory to WSL's native ext4 partition (`/tmp/linux-6.18`) instead of the mounted Windows NTFS partitions to avoid file-case bugs and speed up the compilation phase.
- **Partition Table Scanning (`losetup -P`)**: Added `-P` flag to `losetup` calls in [scripts/image.sh](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-1/scripts/image.sh) to automatically probe partition tables on loop devices, fixing image building failures.
- **Parallel Project Bitstream Compilation**: Optimized `helpers/build-debian.sh` to compile FPGA projects in parallel based on CPU core availability.
- **Dependency Installer Script for WSL**: Added [install-wsl-deps.sh](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/install-wsl-deps.sh) to automate installing all build toolchains and image generation dependencies in a Debian/Ubuntu-based WSL distribution.

### 2. Caching Layers (Offline Compilation & Speedup)
- **Debootstrap Caching**: Configured `debootstrap` to cache retrieved base OS packages across builds using `/var/tmp/debootstrap-cache-...`.
- **APT Caching**: Integrated a bind-mounting system in [scripts/debian.sh](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/scripts/debian.sh) that maps a host cache directory `/var/tmp/apt-cache-debian` to the guest chroot. This caches all downloaded packages without bloating the final output image size.
- **Source Code Archive Caching**: Pre-download and cache source archives (`ft8d.tar.gz` and `wsprd.tar.gz`) on the host side under `tmp/` for both Debian and Alpine chroots, enabling offline compilation.

### 3. Windows CRLF Line Endings Sanitation
- Added recursive carriage-return `\r` removal routines for `.sh`, `.conf`, `.service`, and web files during the packaging steps of `alpine.sh`, `alpine-project.sh`, and `debian.sh`. This prevents startup scripts from silently failing when files are cloned or edited on a Windows host.

### 4. HPSDR Real-Time Scheduling & Noise Floor Fixes
- **Silent Thread Failures Resolution**: Refactored the error-handling blocks in both `sdr-transceiver-hpsdr.c` and `sdr-receiver-hpsdr.c` to use `!= 0` instead of `< 0` to properly capture positive POSIX error codes (e.g., `EPERM`) and assign them to `errno` for log visibility.
- **Systemd Real-Time Privilege**: Added `LimitRTPRIO=99` to [debian/etc/systemd/system/apps.service](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/debian/etc/systemd/system/apps.service) to grant child processes real-time scheduling capabilities under systemd.
- **Binary Priority Promotion (`chrt -f 99`)**: Configured the Debian packaging script to wrap all running SDR and instrumentation servers in `chrt -f 99` inside their respective `start.sh` files. This runs them under `SCHED_FIFO` real-time scheduling priority, matching the low-latency performance of Alpine and resolving the `-40 dBm` noise floor regression.
- **glibc NEON-optimized `memcpy` FIFO Corruption**: Replaced standard `memcpy()` with a custom `fifo_read()` function using explicit 32-bit volatile reads for all memory-mapped FPGA FIFO transfers. glibc's NEON-optimized `memcpy` uses speculative prefetch (`pld`) instructions and 128-bit SIMD loads that corrupt sequential FIFO data, causing a severe artificial noise floor degradation on Debian (reaching -40dB). Using explicit 32-bit reads restored the noise floor to -124dB (matching or exceeding Alpine's -120dB). For detailed technical analysis, see [debian_noise_fix.md](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/debian_noise_fix.md).

---

## Getting Started on WSL

To set up your WSL environment (Ubuntu/Debian) and build the projects:

1. **Install Package Dependencies**:
   Run the WSL dependency installer script:
   ```bash
   chmod +x install-wsl-deps.sh
   ./install-wsl-deps.sh
   ```

2. **Build the Project**:
   Ensure your Xilinx tools (Vivado, Vitis, Bootgen) are installed on Windows (default path: `D:/AMDDesignTools/2026.1`), then compile using `make`:
   ```bash
   make NAME=led_blinker
   ```

