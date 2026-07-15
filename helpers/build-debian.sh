if [ -f /opt/Xilinx/2026.1/Vitis/settings64.sh ]; then
  source /opt/Xilinx/2026.1/Vitis/settings64.sh
fi

set -e

DATE=`date +%Y%m%d`

JOBS=`nproc 2> /dev/null || echo 1`

make NAME=led_blinker_122_88 PART=xc7z020clg400-1 all

PRJS="sdr_receiver_122_88 sdr_receiver_hpsdr_122_88 sdr_receiver_wide_122_88 sdr_transceiver_122_88 sdr_transceiver_ft8_122_88 sdr_transceiver_hpsdr_122_88 sdr_transceiver_wspr_122_88 pulsed_nmr_122_88 vna_122_88"

printf "%s\n" $PRJS | xargs -n 1 -P $JOBS -I {} make NAME={} PART=xc7z020clg400-1 bit

BASE_IMG="/var/tmp/debian-base.img"
DEST_IMG="red-pitaya-debian-13-armhf-$DATE.img"

if [ ! -f "$BASE_IMG" ]; then
  echo "Base image $BASE_IMG not found. Building base image from scratch (this will take a while)..."
  sudo sh scripts/image.sh scripts/debian.sh "$BASE_IMG" 2048
fi

echo "Copying base image to $DEST_IMG..."
cp "$BASE_IMG" "$DEST_IMG"

echo "Updating image with boot loader and kernel modules..."
sudo sh scripts/image-update.sh scripts/debian.sh "$DEST_IMG"

zip red-pitaya-debian-13-armhf-$DATE.zip "$DEST_IMG"
