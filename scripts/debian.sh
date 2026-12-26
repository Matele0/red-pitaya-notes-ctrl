device=$1

# Kernel tree from the Makefile's LINUX_TAG, exact version from the built kernel
linux_tag=`sed -n 's/^LINUX_TAG *= *//p' Makefile | tr -d '\r'`
linux_dir=tmp/linux-$linux_tag
if [ -d /tmp/linux-$linux_tag ]; then
  linux_dir=/tmp/linux-$linux_tag
fi
linux_ver=`cat $linux_dir/include/config/kernel.release 2>/dev/null`
if [ -z "$linux_ver" ]; then
  echo "ERROR: no built kernel found in $linux_dir, run make first" >&2
  exit 1
fi

boot_dir=`mktemp -d /var/tmp/BOOT.XXXXXXXXXX`
root_dir=`mktemp -d /var/tmp/ROOT.XXXXXXXXXX`

# Mount virtual filesystems and the host apt cache into the chroot
mount_chroot() {
  mkdir -p $root_dir/proc $root_dir/sys $root_dir/dev
  mount -t proc /proc $root_dir/proc
  mount -t sysfs /sys $root_dir/sys
  mount --bind /dev $root_dir/dev
  mount --bind /dev/pts $root_dir/dev/pts
  mkdir -p .cache/apt-cache-debian
  mkdir -p $root_dir/var/cache/apt/archives
  mount --bind .cache/apt-cache-debian $root_dir/var/cache/apt/archives
}

umount_chroot() {
  umount $root_dir/var/cache/apt/archives
  umount $root_dir/dev/pts
  umount $root_dir/dev
  umount $root_dir/sys
  umount $root_dir/proc
}

# Choose mirror automatically, depending the geographic and network location
mirror=http://deb.debian.org/debian

distro=trixie
arch=armhf

passwd=changeme
timezone=Europe/Brussels

# Check if partitions already exist and contain a Debian rootfs
boot_dev=/dev/`lsblk -ln -o NAME -x NAME $device | sed '2!d'`
root_dev=/dev/`lsblk -ln -o NAME -x NAME $device | sed '3!d'`

skip_bootstrap=0

if [ -n "$boot_dev" ] && [ -n "$root_dev" ]; then
  # Mount root partition temporarily to check if Debian is installed
  if mount $root_dev $root_dir 2>/dev/null; then
    if [ -f $root_dir/etc/debian_version ]; then
      echo "Existing Debian rootfs found. Skipping formatting and base installation..."
      skip_bootstrap=1
      # Mount boot partition as well
      mount $boot_dev $boot_dir
    else
      umount $root_dir 2>/dev/null || true
    fi
  fi
fi

if [ $skip_bootstrap -eq 0 ]; then
  # Create partitions
  parted -s $device mklabel msdos
  parted -s $device mkpart primary fat16 4MiB 16MiB
  parted -s $device mkpart primary ext4 16MiB 100%

  partprobe $device
  sleep 1

  boot_dev=/dev/`lsblk -ln -o NAME -x NAME $device | sed '2!d'`
  root_dev=/dev/`lsblk -ln -o NAME -x NAME $device | sed '3!d'`

  # Create file systems
  mkfs.vfat -v $boot_dev
  mkfs.ext4 -F -j $root_dev

  # Mount file systems
  mount $boot_dev $boot_dir
  mount $root_dev $root_dir
fi

# Copy files to the boot file system

cp boot-rootfs.bin $boot_dir/boot.bin

# Install Debian base system to the root file system

if [ $skip_bootstrap -eq 0 ]; then
  # debootstrap refuses a --cache-dir that does not exist yet
  debootstrap_cache=/var/tmp/debootstrap-cache-$distro-$arch
  mkdir -p $debootstrap_cache
  if ! debootstrap --foreign --arch $arch --cache-dir=$debootstrap_cache $distro $root_dir $mirror; then
    echo "ERROR: debootstrap failed, aborting" >&2
    umount $boot_dir $root_dir
    rmdir $boot_dir $root_dir
    exit 1
  fi
fi

# Install Linux modules

modules_dir=$root_dir/lib/modules/$linux_ver

mkdir -p $modules_dir/kernel

find $linux_dir -name \*.ko -printf '%P\0' | tar --directory=$linux_dir --owner=0 --group=0 --null --files-from=- -zcf - | tar -zxf - --directory=$modules_dir/kernel

cp $linux_dir/modules.order $linux_dir/modules.builtin $linux_dir/modules.builtin.modinfo $modules_dir/

depmod -a -b $root_dir $linux_ver

# Add missing configuration files and packages

if [ $skip_bootstrap -eq 0 ]; then
  cp /etc/resolv.conf $root_dir/etc/
  cp /usr/bin/qemu-arm-static $root_dir/usr/bin/

  rm $root_dir/etc/apt/sources.list

  cp -r debian/etc/apt $root_dir/etc/
  cp -r debian/etc/systemd $root_dir/etc/

  # Second stage runs on its own: it installs the packages debootstrap left
  # in /var/cache/apt/archives, so the apt cache must not be mounted yet
  chroot $root_dir /debootstrap/debootstrap --second-stage

  # Mount virtual filesystems and the host apt cache, so downloaded
  # packages land in .cache/apt-cache-debian instead of the image
  mount_chroot

  chroot $root_dir <<- EOF_CHROOT
export LANG=C
export LC_ALL=C
export DEBIAN_FRONTEND=noninteractive
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

apt-get update
apt-get -y upgrade

apt-get -y install locales

sed -i "/^# en_US.UTF-8 UTF-8$/s/^# //" etc/locale.gen
locale-gen
update-locale LANG=en_US.UTF-8

ln -sf /usr/share/zoneinfo/$timezone etc/localtime
dpkg-reconfigure tzdata

apt-get -y install openssh-server ca-certificates chrony fake-hwclock \
  usbutils psmisc lsof parted curl vim wpasupplicant hostapd dnsmasq \
  firmware-atheros firmware-brcm80211 firmware-mediatek firmware-realtek \
  iw iptables dhcpcd-base ntfs-3g libubootenv-tool ucspi-tcp \
  make gcc gfortran libconfig-dev libasound2-dev alsa-utils

systemctl enable dhcpcd
systemctl enable sdr-transceiver-hpsdr

systemctl disable hostapd
systemctl disable dnsmasq
systemctl disable nftables
systemctl disable wpa_supplicant

systemctl enable apps

sed -i 's/^#PermitRootLogin.*/PermitRootLogin yes/' etc/ssh/sshd_config

echo root:$passwd | chpasswd

service chrony stop
service ssh stop

history -c

sync
EOF_CHROOT

  umount_chroot
fi

cp -r debian/etc $root_dir/

# Download and cache ft8d and wsprd tarballs on host
mkdir -p .cache
test -f .cache/ft8d.tar.gz || curl -L https://github.com/pavel-demin/ft8d/archive/master.tar.gz -o .cache/ft8d.tar.gz
test -f .cache/wsprd.tar.gz || curl -L https://github.com/pavel-demin/wsprd/archive/master.tar.gz -o .cache/wsprd.tar.gz

# Copy apps and projects
mkdir -p $root_dir/apps
cp .cache/ft8d.tar.gz $root_dir/apps/ft8d.tar.gz
cp .cache/wsprd.tar.gz $root_dir/apps/wsprd.tar.gz
cp -a alpine/apps/* $root_dir/apps/
cp -f $root_dir/apps/index_122_88.html $root_dir/apps/index.html

projects_122_88="led_blinker_122_88 pulsed_nmr_122_88 sdr_receiver_122_88 sdr_receiver_hpsdr_122_88 sdr_receiver_wide_122_88 sdr_transceiver_122_88 sdr_transceiver_ft8_122_88 sdr_transceiver_hpsdr_122_88 sdr_transceiver_wspr_122_88 vna_122_88"

# common_tools has no bitstream; the ft8/wspr scripts use its helpers
for p in common_tools $projects_122_88
do
  mkdir -p $root_dir/apps/$p
  # Some projects (e.g. led_blinker, ft8, wspr) have no server directory
  for d in server app; do
    if [ -d projects/$p/$d ]; then
      cp -a projects/$p/$d/* $root_dir/apps/$p/
    fi
  done
  if [ -f tmp/$p.bit ]; then
    cp tmp/$p.bit $root_dir/apps/$p/
  fi
done

# Run SDR/instrumentation servers with real-time priority (SCHED_FIFO 99)
sed -i 's|^\(\$apps_dir/[^/]*/[^/]* \&\)|chrt -f 99 \1|' $root_dir/apps/*/start.sh

# Create symbolic link for /media/mmcblk0p1/apps to map to /apps
mkdir -p $root_dir/media/mmcblk0p1
rm -f $root_dir/media/mmcblk0p1/apps
ln -sf /apps $root_dir/media/mmcblk0p1/apps

# Create startup script /apps/apps-start.sh
cat <<- EOF_CAT > $root_dir/apps/apps-start.sh
#!/bin/sh
freq=\$(fw_printenv -n hw_rev 2>/dev/null | awk -F _ '{print \$2}' | awk -F - '{print \$1}')
[ -z "\$freq" ] && freq=125
exec tcpserver -H -R -l 0 0 80 /media/mmcblk0p1/apps/server/server \$freq
EOF_CAT
chmod +x $root_dir/apps/apps-start.sh

# Mount virtual filesystems and copy files for chroot
cp /etc/resolv.conf $root_dir/etc/
cp /usr/bin/qemu-arm-static $root_dir/usr/bin/

# Drop packages left in the image by older base builds before the host
# apt cache is mounted over the directory
rm -f $root_dir/var/cache/apt/archives/*.deb

mount_chroot

mkdir -p .cache/apps-cache-debian
mkdir -p $root_dir/var/tmp/apps-cache
mount --bind .cache/apps-cache-debian $root_dir/var/tmp/apps-cache

chroot $root_dir <<- EOF_CHROOT
export LANG=C
export LC_ALL=C
export DEBIAN_FRONTEND=noninteractive
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Make sure compiler, package tools and tcpserver are installed
if ! command -v make >/dev/null 2>&1 || ! command -v tcpserver >/dev/null 2>&1; then
  apt-get update
  apt-get -y install make gcc gfortran libconfig-dev libasound2-dev alsa-utils ucspi-tcp
fi

systemctl enable dhcpcd
systemctl enable apps

# Fix line endings of all scripts and configuration files
find /etc /apps -type f \( -name "*.sh" -o -name "*.conf" -o -name "*.exit-hook" -o -name "*.service" -o -name "*.html" -o -name "*.css" -o -name "*.js" -o -name "*.cron" \) -exec sed -i 's/\r$//' {} +


# Compile ft8d and wsprd using pre-copied tarballs
if [ ! -d /apps/ft8d ]; then
  ft8d_dir=/apps/ft8d
  ft8d_tar=/apps/ft8d.tar.gz
  mkdir -p \$ft8d_dir
  tar -zxf \$ft8d_tar --strip-components=1 --directory=\$ft8d_dir
  rm -f \$ft8d_tar
  if [ -f /var/tmp/apps-cache/ft8d.tar.gz ]; then
    tar --skip-old-files -xzf /var/tmp/apps-cache/ft8d.tar.gz -C \$ft8d_dir
  fi
  make -C \$ft8d_dir
  tar -czf /var/tmp/apps-cache/ft8d.tar.gz -C \$ft8d_dir .
fi

if [ ! -d /apps/wsprd ]; then
  wsprd_dir=/apps/wsprd
  wsprd_tar=/apps/wsprd.tar.gz
  mkdir -p \$wsprd_dir
  tar -zxf \$wsprd_tar --strip-components=1 --directory=\$wsprd_dir
  rm -f \$wsprd_tar
  if [ -f /var/tmp/apps-cache/wsprd.tar.gz ]; then
    tar --skip-old-files -xzf /var/tmp/apps-cache/wsprd.tar.gz -C \$wsprd_dir
  fi
  make -C \$wsprd_dir
  tar -czf /var/tmp/apps-cache/wsprd.tar.gz -C \$wsprd_dir .
fi

# Source tarballs are only needed for a first build; never ship them
rm -f /apps/ft8d.tar.gz /apps/wsprd.tar.gz

# Compile all applications
projects_122_88="led_blinker_122_88 pulsed_nmr_122_88 sdr_receiver_122_88 sdr_receiver_hpsdr_122_88 sdr_receiver_wide_122_88 sdr_transceiver_122_88 sdr_transceiver_ft8_122_88 sdr_transceiver_hpsdr_122_88 sdr_transceiver_wspr_122_88 vna_122_88"

for p in server common_tools \$projects_122_88
do
  # Skip projects with nothing to compile (e.g. led_blinker)
  [ -f /apps/\$p/Makefile ] || continue
  # Restore only build outputs from the cache: --skip-old-files keeps the
  # fresh sources copied from projects/, so make rebuilds anything changed
  if [ -f /var/tmp/apps-cache/\$p.tar.gz ]; then
    tar --skip-old-files -xzf /var/tmp/apps-cache/\$p.tar.gz -C /apps/\$p
  fi
  make -C /apps/\$p
  tar -czf /var/tmp/apps-cache/\$p.tar.gz -C /apps/\$p .
done
EOF_CHROOT

umount $root_dir/var/tmp/apps-cache
umount_chroot

rm $root_dir/usr/bin/qemu-arm-static
rm $root_dir/etc/resolv.conf

# Unmount file systems

umount $boot_dir $root_dir

rmdir $boot_dir $root_dir

zerofree $root_dev
