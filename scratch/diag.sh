#!/bin/sh
echo "===SCHED PRIORITY==="
PID=$(pgrep -f sdr-transceiver-hpsdr-thetis | head -1)
echo "PID=$PID"
chrt -p $PID
echo "===MEMLOCK LIMITS==="
cat /proc/$PID/limits | grep -iE 'mem|sched|nice|priority|rtprio'
echo "===MMAP REGIONS==="
cat /proc/$PID/maps | grep -E '4[0-7]000000'
echo "===OTHER NOISE SOURCES==="
# Check if there are other processes doing heavy I/O or DMA
top -bn1 | head -20
echo "===KERNEL MODULES==="
lsmod
echo "===INTERRUPTS==="
cat /proc/interrupts
echo "===KERNEL CMDLINE==="
cat /proc/cmdline
echo "===DEVICE TREE FPGA==="
ls /proc/device-tree/amba*/ 2>/dev/null | head -30
echo "===FCLK STATUS==="
cat /sys/class/fclk/fclk0/freq 2>/dev/null || echo "no fclk sysfs"
find /sys -name '*fclk*' -type f 2>/dev/null | head -10
echo "===AXI DMA==="
find /sys -name '*dma*' -type d 2>/dev/null | head -10
