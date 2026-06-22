def get_bits(byte_idx):
    # returns string like "tdata[upper:lower]"
    lower = byte_idx * 8
    upper = lower + 7
    return f"tdata[{upper}:{lower}]"

# The channel order in TDATA_REMAP from MSB to LSB:
# Padding (16 bits of 0)
# Channel 8 (3 bytes)
# Channel 9 (3 bytes)
# Channel 6 (3 bytes)
# Channel 7 (3 bytes)
# Channel 4 (3 bytes)
# Channel 5 (3 bytes)
# Channel 2 (3 bytes)
# Channel 3 (3 bytes)
# Channel 0 (3 bytes)
# Channel 1 (3 bytes)

channels_order = [8, 9, 6, 7, 4, 5, 2, 3, 0, 1]

remap_parts = ["16'b0000000000000000"]
for ch in channels_order:
    # 3-byte channel starts at ch * 3
    start_byte = ch * 3
    # We want to map: byte 0 of output to byte 0 of channel, etc.
    # In TDATA_REMAP, we list the bytes from MSB to LSB.
    # So for a channel, we list byte 2, then byte 1, then byte 0.
    remap_parts.append(get_bits(start_byte + 2))
    remap_parts.append(get_bits(start_byte + 1))
    remap_parts.append(get_bits(start_byte))

new_remap = "{" + ",".join(remap_parts) + "}"
print("New TDATA_REMAP:")
print(new_remap)
