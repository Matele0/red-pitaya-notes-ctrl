#!/bin/sh
script=$1
image=$2

device=`losetup -f`

losetup $device $image

partprobe $device

sh $script $device

losetup -d $device
