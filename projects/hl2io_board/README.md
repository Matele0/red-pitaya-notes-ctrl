# Project Hermes: Pico-SDR Bridge Specification

## Overview
This project uses a Raspberry Pi Pico as a hardware bridge between a Red Pitaya (running `sdr_transceiver_hpsdr`) and peripheral hardware like the PCA9555 GPIO expander.

## System Architecture

### 1. Red Pitaya (I2C Master)
*   **Source:** `sdr-transceiver-hpsdr.c`
*   **Bus:** `/dev/i2c-0`
*   **Target:** Raspberry Pi Pico (Slave Address `0x1D`)
*   **Trigger:** Sends data whenever Frequency, PTT, Attenuation, or Drive level changes.

### 2. Raspberry Pi Pico (I2C Slave & Master)
*   **Language:** MicroPython
*   **Bus 0 (Slave):** GPIO 20 (SDA), GPIO 21 (SCL) - Receives SDR state.
*   **Bus 1 (Master):** GPIO 18 (SDA), GPIO 19 (SCL) - Controls PCA9555.
*   **Expansion:** PCA9555 at address `0x20` for bandpass filter and relay switching.

## I2C Protocol Specification
The communication uses a fixed-length packet of 22 bytes.

| Offset | Data Type | Field | Description |
| :--- | :--- | :--- | :--- |
| 0 | uint32 (LE) | RX1 Freq | Receiver 1 frequency in Hz |
| 4 | uint32 (LE) | TX1 Freq | Transmitter 1 frequency in Hz |
| 8 | uint32 (LE) | RX2 Freq | Receiver 2 frequency in Hz |
| 12 | uint32 (LE) | TX2 Freq | Transmitter 2 frequency in Hz |
| 16 | uint32 (LE) | Attenuation| RX Attenuation value |
| 20 | uint8 | PTT | 0 = RX, 1 = TX |
| 21 | uint8 | Drive | TX Drive Level (0-255) |

## Hardware Mapping
*   **Pico Pins:**
    *   I2C0 (Slave): SDA=GP20, SCL=GP21
    *   I2C1 (Master): SDA=GP18, SCL=GP19
*   **PCA9555 Port 0:** Reserved for Bandpass Filter selection (160m - 10m).
*   **PCA9555 Port 1:** Reserved for PTT and Antenna Switching.

## Software Requirements
*   Red Pitaya: Custom C build of `projects/sdr_tranceiver_hpsdr_122_88/server/sdr-transceiver-hpsdr.c`.
*   Pico: MicroPython with `ustruct` and custom `i2c_slave` bare-metal library.
