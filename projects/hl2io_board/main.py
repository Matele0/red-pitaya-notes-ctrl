import machine
import time
import ustruct
import micropython
from i2c_slave import i2c_slave

# Allocate memory for ISR exception tracebacks (highly recommended for hardware interrupts)
micropython.alloc_emergency_exception_buf(100)

# --- Configuration ---

# I2C Slave (listening to Red Pitaya)
# IMPORTANT: Verify the Pico's I2C address with the Red Pitaya's master configuration.
PICO_I2C_SLAVE_ADDR = 0x1D
I2C_SLAVE_ID = 0 # Pins 20/21 are for I2C0
I2C_SLAVE_SDA_PIN = machine.Pin(20)
I2C_SLAVE_SCL_PIN = machine.Pin(21)
# Expected number of bytes from Red Pitaya (4 frequencies * 4 bytes + 1 attenuation * 4 bytes + 1 PTT byte)
EXPECTED_DATA_LENGTH = 22 

# I2C Master (controlling peripherals)
I2C_MASTER_ID = 1 # Pins 18/19 are for I2C1
I2C_MASTER_SDA_PIN = machine.Pin(18) # GPIO 24/25 are invalid for I2C. Using 18/19.
I2C_MASTER_SCL_PIN = machine.Pin(19)

# PCA9555 GPIO Expander Configuration
PCA9555_ADDR = 0x20 # Default address, check your hardware
# PCA9555 Registers
PCA9555_OUTPUT_PORT_0 = 0x02
PCA9555_OUTPUT_PORT_1 = 0x03
PCA9555_CONFIG_PORT_0 = 0x06
PCA9555_CONFIG_PORT_1 = 0x07

# --- Global State ---
sdr_data = {
    "rx1_freq": 0,
    "tx1_freq": 0,
    "rx2_freq": 0,
    "tx2_freq": 0,
    "ptt_active": False,
    "attenuation": 0,
    "drive_level": 0
}
sdr_data_buffer = bytearray(EXPECTED_DATA_LENGTH)
pca9555_ready = False

def setup_pca9555(i2c):
    """Configure all pins of the PCA9555 as outputs."""
    global pca9555_ready
    try:
        # Set both Port 0 and Port 1 to be outputs (0x00)
        i2c.writeto_mem(PCA9555_ADDR, PCA9555_CONFIG_PORT_0, b'\x00')
        i2c.writeto_mem(PCA9555_ADDR, PCA9555_CONFIG_PORT_1, b'\x00')
        pca9555_ready = True
        print("PCA9555 configured as outputs.")
    except OSError:
        print(f"Error: PCA9555 not found at address 0x{PCA9555_ADDR:02X}")
        pca9555_ready = False

def set_pca9555_outputs(i2c, port0_state, port1_state):
    """
    Set the output state of both ports on the PCA9555.
    port0_state and port1_state should be 8-bit integers (0-255).
    """
    if not pca9555_ready:
        return
    try:
        i2c.writeto_mem(PCA9555_ADDR, PCA9555_OUTPUT_PORT_0, bytes([port0_state]))
        i2c.writeto_mem(PCA9555_ADDR, PCA9555_OUTPUT_PORT_1, bytes([port1_state]))
    except OSError:
        print(f"Error: Failed to write to PCA9555 at address 0x{PCA9555_ADDR:02X}")
def band_switching_logic():
    """
    Implements the logic to control the PCA9555 based on frequency.
    This is where you define your band filters and antenna switches.
    
    This is an EXAMPLE implementation. You must adapt it to your specific needs.
    """
    # Use the TX frequency for switching if PTT is active, otherwise use RX1
    active_freq = sdr_data["tx1_freq"] if sdr_data["ptt_active"] else sdr_data["rx1_freq"]
    
    port0 = 0x00 # All pins off
    port1 = 0x00 # All pins off

    # Example: HF Bands
    if 1_800_000 <= active_freq <= 2_000_000: # 160m
        port0 = 0b00000001 # Enable 160m filter on Port 0, Pin 0
    elif 3_500_000 <= active_freq <= 4_000_000: # 80m
        port0 = 0b00000010 # Enable 80m filter on Port 0, Pin 1
    elif 7_000_000 <= active_freq <= 7_300_000: # 40m
        port0 = 0b00000100 # Enable 40m filter on Port 0, Pin 2
    # ... add more bands as needed
    
    # Example: PTT-related switching (e.g., an external amplifier)
    if sdr_data["ptt_active"]:
        port1 = 0b00000001 # Activate PTT line on Port 1, Pin 0

    print(f"Active Freq: {active_freq} Hz -> PCA9555 State: P0=0x{port0:02X}, P1=0x{port1:02X}")
    set_pca9555_outputs(i2c_master, port0, port1)

def process_sdr_data(data_buffer):
    """
    This function runs outside the ISR to process the data.
    It unpacks the data, updates the global state, and triggers the switching logic.
    """
    global sdr_data
    try:
        freqs = ustruct.unpack('<IIIII', data_buffer[:20])
        sdr_data["rx1_freq"] = freqs[0]
        sdr_data["tx1_freq"] = freqs[1]
        sdr_data["rx2_freq"] = freqs[2]
        sdr_data["tx2_freq"] = freqs[3]
        sdr_data["attenuation"] = freqs[4]
        sdr_data["ptt_active"] = (data_buffer[20] == 1)
        sdr_data["drive_level"] = data_buffer[21]

        print("--- New data from Red Pitaya ---")
        print(f"RX1: {sdr_data['rx1_freq']} Hz, TX1: {sdr_data['tx1_freq']} Hz")
        print(f"PTT: {'ACTIVE' if sdr_data['ptt_active'] else 'Inactive'}, Atten: {sdr_data['attenuation']} dB, Drive: {sdr_data['drive_level']}")
        
        # Apply the logic based on the new data
        band_switching_logic()

    except Exception as e:
        print(f"Data processing error: {e}")

# --- Initialization ---
print("Initializing I2C buses...")
# Slave I2C to listen to Red Pitaya

# Initialize custom bare-metal I2C slave (expects integer GPIO numbers)
sdr_i2c_slave = i2c_slave(i2cID=I2C_SLAVE_ID, sda=20, scl=21, slaveAddress=PICO_I2C_SLAVE_ADDR)

# Master I2C to control peripherals
i2c_master = machine.I2C(I2C_MASTER_ID, sda=I2C_MASTER_SDA_PIN, scl=I2C_MASTER_SCL_PIN, freq=100000)

# Setup the GPIO expander
setup_pca9555(i2c_master)

# --- Main Loop ---
print("Starting main loop... waiting for I2C data.")

buffer_index = 0
while True:
    try:
        if hasattr(sdr_i2c_slave, 'any') and sdr_i2c_slave.any():
            data = sdr_i2c_slave.get()
            if data == b"INIT":
                print("Received INIT handshake from Red Pitaya.")
            elif data and len(data) == EXPECTED_DATA_LENGTH:
                process_sdr_data(data)
            elif data:
                print(f"Warning: Expected {EXPECTED_DATA_LENGTH} bytes but received {len(data)}: {data}")
    except Exception as e:
        print(f"I2C read error: {e}")
    
    time.sleep_ms(10)
