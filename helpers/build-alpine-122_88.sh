if [ -f /opt/Xilinx/2026.1/Vitis/settings64.sh ]; then
  source /opt/Xilinx/2026.1/Vitis/settings64.sh
fi

set -e

JOBS=`nproc 2> /dev/null || echo 1`

# Boot files (boot.bin, kernel, initramfs) from the 122.88 MHz LED blinker
make NAME=led_blinker_122_88 PART=xc7z020clg400-1 all

PRJS="sdr_receiver_122_88 sdr_receiver_hpsdr_122_88 sdr_receiver_wide_122_88 sdr_transceiver_122_88 sdr_transceiver_ft8_122_88 sdr_transceiver_hpsdr_122_88 sdr_transceiver_wspr_122_88 pulsed_nmr_122_88 vna_122_88"

printf "%s\n" $PRJS | xargs -P $JOBS -I {} make NAME={} PART=xc7z020clg400-1 bit

# Alpine image with only the 122.88 MHz projects (plus common_tools)
sudo sh scripts/alpine.sh 122_88
