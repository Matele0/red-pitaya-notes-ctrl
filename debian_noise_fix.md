# Walkthrough: Fix -40dB Artificial Noise on Debian Build

## Root Cause

**glibc's NEON-optimized `memcpy`** corrupts data read from memory-mapped FPGA FIFOs.

On ARM Cortex-A9 (Zynq-7020), glibc uses IFUNC to select `__memcpy_neon` at runtime when the kernel reports NEON support via `AT_HWCAP`. This implementation uses:

1. **`pld` (prefetch) instructions** that issue speculative AXI read transactions, popping and discarding FIFO data
2. **128-bit NEON `vld1.8` loads** that generate 16-byte AXI bursts incompatible with sequential FIFO access

On Alpine (musl-libc), `memcpy` uses simple 32-bit scalar loads — safe for FIFO access.

> [!NOTE]
> `LD_HWCAP_MASK` does NOT affect IFUNC resolution — it only masks HWCAP for library search paths. Static linking also doesn't help because static glibc resolves IFUNCs at startup via `getauxval(AT_HWCAP)`. Only replacing the `memcpy` call itself fixes the issue.

## The Fix

Added `fifo_read()` — an inline function that copies from MMIO using explicit 32-bit volatile reads:

```c
static inline void fifo_read(void *dst, volatile void *src, size_t bytes)
{
  volatile uint32_t *s = (volatile uint32_t *)src;
  uint32_t *d = (uint32_t *)dst;
  size_t n = bytes / 4;
  while(n--) *d++ = *s++;
}
```

## Changed Files (12 total)

| Project | File | Original Call |
|---------|------|---------------|
| [sdr_transceiver_hpsdr_122_88](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_transceiver_hpsdr_122_88/server/sdr-transceiver-hpsdr.c) | sdr-transceiver-hpsdr.c | `memcpy(data, fifo, ...)` + `memcpy(audio, codec, ...)` |
| [sdr_transceiver_hpsdr](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_transceiver_hpsdr/server/sdr-transceiver-hpsdr.c) | sdr-transceiver-hpsdr.c | `memcpy(data, fifo, ...)` + `memcpy(audio, codec, ...)` |
| [sdr_receiver](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_receiver/server/sdr-receiver.c) | sdr-receiver.c | `memcpy(buffer, fifo, 65536)` |
| [sdr_receiver_122_88](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_receiver_122_88/server/sdr-receiver.c) | sdr-receiver.c | `memcpy(buffer, fifo, 65536)` |
| [sdr_receiver_hpsdr](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_receiver_hpsdr/server/sdr-receiver-hpsdr.c) | sdr-receiver-hpsdr.c | `memcpy(data, rx_data, ...)` |
| [sdr_receiver_hpsdr_122_88](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_receiver_hpsdr_122_88/server/sdr-receiver-hpsdr.c) | sdr-receiver-hpsdr.c | `memcpy(data, rx_data, ...)` |
| [sdr_transceiver](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_transceiver/server/sdr-transceiver.c) | sdr-transceiver.c | `memcpy(buffer, fifo, 16384)` |
| [sdr_transceiver_122_88](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_transceiver_122_88/server/sdr-transceiver.c) | sdr-transceiver.c | `memcpy(buffer, fifo, 16384)` |
| [sdr_transceiver_wide](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/sdr_transceiver_wide/server/sdr-transceiver-wide.c) | sdr-transceiver-wide.c | `memcpy(buffer, fifo, 32768)` |
| [scanner](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/scanner/server/scanner.c) | scanner.c | `memcpy(buffer, fifo, n * 8)` |
| [vna + vna_122_88](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/vna/server/vna.c) | vna.c | `memcpy(buffer, rx_data, 16)` |
| [pulsed_nmr + pulsed_nmr_122_88](file:///c:/Users/Martin/Documents/GitHub/red-pitaya-notes-2025_2_WSL/projects/pulsed_nmr/server/pulsed-nmr.c) | pulsed-nmr.c | `memcpy(buffer, rx_data_fifo, n * 16)` |

## Validation

Tested live on Debian Red Pitaya (10.0.0.37):
- **Before fix**: -40dB noise floor (80dB worse than Alpine)
- **After fix**: **-124dB noise floor** (matches/exceeds Alpine's -120dB)

The fix was compiled and tested natively on the device before applying to the repository.
