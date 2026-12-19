#!/bin/bash
#
# charmbian: build a USB/SD image that boots the Samsung Chromebook XE303C12
# ("snow", Exynos 5250) straight into an Arch Linux ARM desktop (Xfce).
#
# Run as root on any Debian or Ubuntu machine (x86 or ARM). It needs:
#   apt install qemu-user-binfmt cgpt libarchive-tools gnupg curl e2fsprogs xz-utils
# On a 64-bit ARM host that can't run 32-bit code (Apple Silicon, for one), make
# sure /proc/sys/fs/binfmt_misc/qemu-arm exists; this script registers it if not.
#
# Usage: sudo ./build-image.sh [output-dir]
#
# 2014 5ilver, 2020-2026 grandmasterethel. Hackerware: do what you like with it
# as long as you learn something.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$HERE/out}"
WORK="${WORK:-/var/tmp/charmbian-build}"
MIRROR="http://os.archlinuxarm.org/os"
TARBALL="ArchLinuxARM-armv7-chromebook-latest.tar.gz"
# Arch Linux ARM Build System <builder@archlinuxarm.org>
ALARM_KEY="68B3537F39A313B3E574D06777193F152BDBE6A6"
DATE="$(date +%Y%m%d)"
NAME="charmbian-xe303c12-$DATE"

PACKAGES=(
    # Desktop
    xorg-server xorg-xrandr xorg-xset xorg-xinput xf86-input-libinput
    lightdm lightdm-gtk-greeter
    xfce4 xfce4-pulseaudio-plugin xfce4-power-manager xfce4-notifyd
    xfce4-screenshooter xfce4-taskmanager xfce4-whiskermenu-plugin
    mousepad ristretto thunar-volman thunar-archive-plugin gvfs file-roller
    papirus-icon-theme noto-fonts ttf-dejavu xdg-user-dirs xdg-utils
    # Network, sound, Bluetooth
    networkmanager network-manager-applet
    pipewire pipewire-pulse pipewire-alsa wireplumber pavucontrol alsa-utils
    bluez bluez-utils blueman
    linux-firmware-marvell
    # Web
    firefox
    # System
    sudo polkit zram-generator gptfdisk parted rsync htop nano bash-completion
)

# Firmware nobody on this machine needs (graphics cards, Intel and MediaTek
# radios); about half a gigabyte. Atheros, Broadcom and Realtek stay, for USB dongles.
DROP_FIRMWARE=(linux-firmware linux-firmware-amdgpu linux-firmware-nvidia linux-firmware-radeon
               linux-firmware-intel linux-firmware-mediatek linux-firmware-cirrus)

log() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

[ "$(id -u)" = 0 ] || { echo "Run me as root (sudo)." >&2; exit 1; }
for t in cgpt bsdtar gpg curl mke2fs xz qemu-arm; do
    command -v "$t" >/dev/null || { echo "Missing $t; see the top of this script." >&2; exit 1; }
done

# 32-bit ARM programs need an emulator on most build machines.
if [ "$(uname -m)" != armv7l ] && [ ! -e /proc/sys/fs/binfmt_misc/qemu-arm ]; then
    log "Registering the 32-bit ARM emulator"
    echo ':qemu-arm:M::\x7fELF\x01\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x28\x00:\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff:/usr/bin/qemu-arm:F' \
        > /proc/sys/fs/binfmt_misc/register
fi

mkdir -p "$WORK" "$OUT"
cd "$WORK"

log "Downloading Arch Linux ARM for ARM Chromebooks"
curl -fL -z "$TARBALL" -o "$TARBALL" "$MIRROR/$TARBALL"
curl -fsSL -o "$TARBALL.sig" "$MIRROR/$TARBALL.sig"
export GNUPGHOME="$WORK/gnupg"
mkdir -p -m 700 "$GNUPGHOME"
if ! gpg -k "$ALARM_KEY" >/dev/null 2>&1; then
    curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x$ALARM_KEY" | gpg -q --import
fi
gpg -q --trust-model always --verify "$TARBALL.sig" "$TARBALL" 2>&1 | grep -q "Good signature" \
    || { echo "The download's signature doesn't check out. Stopping." >&2; exit 1; }
gpg -q --status-fd 1 --verify "$TARBALL.sig" "$TARBALL" 2>/dev/null | grep -q "VALIDSIG $ALARM_KEY" \
    || { echo "Signed, but not by the Arch Linux ARM build key. Stopping." >&2; exit 1; }
echo "Signature good (Arch Linux ARM Build System)."

ROOT="$WORK/root"
cleanup() {
    for m in dev/pts dev proc sys run tmp; do mountpoint -q "$ROOT/$m" && umount -l "$ROOT/$m" || true; done
    mountpoint -q "$ROOT" && umount -l "$ROOT" || true
}
trap cleanup EXIT
cleanup
rm -rf "$ROOT"; mkdir -p "$ROOT"

log "Unpacking"
bsdtar -xpf "$TARBALL" -C "$ROOT"

# pacman checks free space per mount point, so the root needs to be one.
mount --bind "$ROOT" "$ROOT"
mount -t proc proc "$ROOT/proc"
mount -t sysfs sys "$ROOT/sys"
mount --bind /dev "$ROOT/dev"
mount -t devpts devpts "$ROOT/dev/pts"
mount -t tmpfs tmpfs "$ROOT/run"
mount -t tmpfs tmpfs "$ROOT/tmp"
mv "$ROOT/etc/resolv.conf" "$ROOT/etc/resolv.conf.charmbian" 2>/dev/null || true
cp -L /etc/resolv.conf "$ROOT/etc/resolv.conf"
in_root() { chroot "$ROOT" /usr/bin/env -i HOME=/root TERM=dumb LANG=C.UTF-8 PATH=/usr/local/sbin:/usr/local/bin:/usr/bin /bin/bash -c "$*"; }

# pacman's download sandbox needs kernel features the emulator lacks; switched
# off for the build only.
PACMAN="pacman --noconfirm"
sed -i 's/^\[options\]$/[options]\nDisableSandbox/' "$ROOT/etc/pacman.conf"
# No room for parallel downloads to go wrong, but they do speed things up.
sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 5/' "$ROOT/etc/pacman.conf"

log "Updating Arch and installing the desktop (this takes a while)"
in_root "pacman-key --init && pacman-key --populate archlinuxarm"
in_root "$PACMAN -Rdd ${DROP_FIRMWARE[*]} </dev/null" || true
in_root "$PACMAN -Syu </dev/null"
in_root "$PACMAN -S --needed ${PACKAGES[*]} </dev/null"

log "Setting up"
cp -a "$HERE/overlay/." "$ROOT/"
chmod 755 "$ROOT"/usr/local/bin/* "$ROOT"/usr/lib/systemd/system-sleep/*
in_root "chown -R root:root /usr/local/bin /etc/systemd /etc/pacman.d/hooks /etc/X11/xorg.conf.d /etc/sysctl.d /usr/lib/firefox /usr/lib/systemd/system-sleep /etc/lightdm /etc/sudoers.d /etc/xdg/xfce4/xfconf"
chmod 440 "$ROOT/etc/sudoers.d/10-wheel"

sed -i 's/^#\(en_US.UTF-8 UTF-8\)/\1/' "$ROOT/etc/locale.gen"
in_root "locale-gen"
echo "LANG=en_US.UTF-8" > "$ROOT/etc/locale.conf"
echo "charmbian" > "$ROOT/etc/hostname"
cat > "$ROOT/etc/hosts" <<'EOF'
127.0.0.1	localhost
::1		localhost
127.0.1.1	charmbian
EOF

# NetworkManager instead of systemd-networkd; the desktop instead of sshd (the
# stock image lets root in over the network with the password "root").
in_root "systemctl disable systemd-networkd.service sshd.service 2>/dev/null; true"
in_root "systemctl enable NetworkManager.service bluetooth.service lightdm.service systemd-timesyncd.service charmbian-grow-root.service charmbian-firstboot.service charmbian-audio.service"
in_root "systemctl set-default graphical.target"
sed -i 's|\(name="IconThemeName" type="string" value="\)[^"]*|\1Papirus|' \
    "$ROOT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml" 2>/dev/null || true
# lightdm waits for the first-boot questions; until they're answered nobody can log in.
in_root "passwd -l root"
in_root "userdel -r alarm" || true

log "Cleaning up"
in_root "pacman -Scc --noconfirm >/dev/null" || true
rm -rf "$ROOT"/var/cache/pacman/pkg/* "$ROOT"/var/lib/pacman/sync/*
rm -f "$ROOT"/etc/ssh/ssh_host_*
sed -i '/^DisableSandbox$/d' "$ROOT/etc/pacman.conf"
# Every machine makes its own pacman keyring on first boot (charmbian-grow-root).
rm -rf "$ROOT/etc/pacman.d/gnupg"
: > "$ROOT/etc/machine-id"
rm -f "$ROOT/var/lib/dbus/machine-id"
rm -rf "$ROOT"/root/.bash_history "$ROOT"/var/log/journal/*
rm -f "$ROOT/etc/resolv.conf"
if [ -e "$ROOT/etc/resolv.conf.charmbian" ] || [ -L "$ROOT/etc/resolv.conf.charmbian" ]; then
    mv "$ROOT/etc/resolv.conf.charmbian" "$ROOT/etc/resolv.conf"
fi
echo "$DATE" > "$ROOT/etc/charmbian-release"
cleanup
trap - EXIT

log "Building the disk image"
KPART="$ROOT/boot/vmlinux.kpart"
[ -s "$KPART" ] || { echo "No kernel at /boot/vmlinux.kpart. Stopping." >&2; exit 1; }
USED_MB=$(du -s --block-size=1M "$ROOT" | cut -f1)
ROOT_MB=$(( USED_MB * 115 / 100 + 600 ))          # room for the first boot; it grows to fill the drive
ROOT_SECTORS=$(( ROOT_MB * 2048 ))
TOTAL_SECTORS=$(( 40960 + ROOT_SECTORS + 34 ))
IMG="$OUT/$NAME.img"
rm -f "$IMG" "$IMG.xz"
truncate -s $(( TOTAL_SECTORS * 512 )) "$IMG"

# The layout Arch's Chromebook kernel expects: a signed kernel partition, then
# the root partition straight after it (root=PARTUUID=%U/PARTNROFF=1).
cgpt create "$IMG"
cgpt add -i 1 -t kernel -b 8192 -s 32768 -l Kernel -S 1 -T 5 -P 10 "$IMG"
cgpt add -i 2 -t data -b 40960 -s "$ROOT_SECTORS" -l Root "$IMG"
cgpt boot -p "$IMG" >/dev/null 2>&1 || true
dd if="$KPART" of="$IMG" bs=512 seek=8192 conv=notrunc status=none

mke2fs -q -F -t ext4 -L charmbian -d "$ROOT" "$WORK/root.ext4" "${ROOT_MB}M"
# The root partition starts at sector 40960: 20 MiB, five 4 MiB blocks in.
dd if="$WORK/root.ext4" of="$IMG" bs=4M seek=5 conv=notrunc,sparse status=none
rm -f "$WORK/root.ext4"
cgpt show "$IMG"

log "Compressing"
xz -T0 -6 -f "$IMG"
( cd "$OUT" && sha256sum "$NAME.img.xz" > "$NAME.img.xz.sha256" )
ls -lh "$OUT/$NAME.img.xz"
echo
echo "Done: $OUT/$NAME.img.xz"
echo "Write it to a USB stick or SD card with Raspberry Pi Imager, balenaEtcher or dd."
