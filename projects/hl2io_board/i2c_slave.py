from machine import mem32
import time

class i2c_slave:
    I2C0_BASE = 0x40044000
    I2C1_BASE = 0x40048000
    IO_BANK0_BASE = 0x40014000
    
    mem_rw =  0x0000
    mem_xor = 0x1000
    mem_set = 0x2000
    mem_clr = 0x3000
    
    IC_CON = 0
    IC_TAR = 4
    IC_SAR = 8
    IC_DATA_CMD = 0x10
    IC_RAW_INTR_STAT = 0x34
    IC_RX_TL = 0x38
    IC_TX_TL = 0x3C
    IC_CLR_INTR = 0x40
    IC_CLR_RD_REQ = 0x50
    IC_CLR_TX_ABRT = 0x54
    IC_ENABLE = 0x6c
    IC_STATUS = 0x70
    
    def write_reg(self, reg, data, method=0):
        mem32[self.i2c_base | method | reg] = data
        
    def set_reg(self, reg, data):
        self.write_reg(reg, data, method=self.mem_set)
        
    def clr_reg(self, reg, data):
        self.write_reg(reg, data, method=self.mem_clr)
        
    def __init__(self, i2cID=0, sda=0, scl=1, slaveAddress=0x41):
        self.scl = scl
        self.sda = sda
        self.slaveAddress = slaveAddress
        self.i2c_ID = i2cID
        if self.i2c_ID == 0:
            self.i2c_base = self.I2C0_BASE
        else:
            self.i2c_base = self.I2C1_BASE
            
        # 1 Disable DW_apb_i2c
        self.clr_reg(self.IC_ENABLE, 1)
        
        # 2 set slave address
        # clr bit 0 to 9, then set slave address
        self.clr_reg(self.IC_SAR, 0x1ff)
        self.set_reg(self.IC_SAR, self.slaveAddress & 0x1ff)
        
        # 3 write IC_CON (enable slave-only, 7-bit addressing)
        self.clr_reg(self.IC_CON, 0b01001001)
        
        # Configure GPIO pins for I2C function (Function 3)
        # set SDA PIN
        mem32[self.IO_BANK0_BASE | self.mem_clr | (4 + 8 * self.sda)] = 0x1f
        mem32[self.IO_BANK0_BASE | self.mem_set | (4 + 8 * self.sda)] = 3
        # set SCL PIN
        mem32[self.IO_BANK0_BASE | self.mem_clr | (4 + 8 * self.scl)] = 0x1f
        mem32[self.IO_BANK0_BASE | self.mem_set | (4 + 8 * self.scl)] = 3
        
        # 4 enable i2c
        self.set_reg(self.IC_ENABLE, 1)

    def any(self):
        # Get IC_STATUS and check if RFNE (Receive FIFO Not Empty) bit is set
        status = mem32[self.i2c_base | self.IC_STATUS]
        return bool(status & 8)

    def get(self):
        data = bytearray()
        
        # We know data is available because self.any() was checked.
        # Wait up to 500 us for successive bytes in the transaction.
        timeout_us = 500
        start = time.ticks_us()
        
        while time.ticks_diff(time.ticks_us(), start) < 50000:  # 50ms safety limit
            if self.any():
                data.append(mem32[self.i2c_base | self.IC_DATA_CMD] & 0xff)
                start = time.ticks_us()  # Reset timeout on byte reception
            else:
                time.sleep_us(50)
                if not self.any() and time.ticks_diff(time.ticks_us(), start) > timeout_us:
                    break
        return data

    def anyRead(self):
        status = mem32[self.i2c_base | self.IC_RAW_INTR_STAT] & 0x20
        return bool(status)

    def put(self, data):
        # reset transmit abort flags
        self.clr_reg(self.IC_CLR_TX_ABRT, 1)
        # Read to clear read request interrupt
        _ = mem32[self.i2c_base | self.IC_CLR_RD_REQ]
        mem32[self.i2c_base | self.IC_DATA_CMD] = data & 0xff
            