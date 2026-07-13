if [ -f /opt/Xilinx/2025.2/Vitis/settings64.sh ]; then
  source /opt/Xilinx/2025.2/Vitis/settings64.sh
fi

JOBS=`nproc 2> /dev/null || echo 1`

make NAME=led_blinker all

make NAME=$1 bit

sudo sh scripts/alpine-project.sh $1
