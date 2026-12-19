# charmbian

A ready-to-boot Linux desktop for the **Samsung Chromebook XE303C12** ("snow",
Exynos 5250, 2 GB RAM). Write the image to a USB stick or SD card, start the
Chromebook from it, answer a few questions, and you're at an Xfce desktop with
Wi-Fi, sound and Firefox.

It's **Arch Linux ARM** underneath: still built for 32-bit ARM, with a current
mainline kernel made for ARM Chromebooks (`linux-armv7-chromebook`).
Updates are the usual `sudo pacman -Syu`, and new kernels are written to the
kernel partition for you.

> **Status:** the image builds, but nobody has booted this version on a real
> XE303C12 yet. Try it from a USB stick before installing it internally, and
> note what works.

## What you get

- Xfce, the LightDM login screen, NetworkManager (Wi-Fi from the panel), PipeWire
  sound, Bluetooth, Firefox with uBlock Origin, Thunar, Mousepad, Ristretto.
- A first-boot setup on screen: your name, username, password, computer name and
  time zone. The root account is locked; your user has sudo. The stock Arch
  `alarm` user and its default password are removed, and SSH is off.
- The system grows to fill the stick on first boot.
- Chromebook touches:
  - The top-row keys do what their icons say: back, forward, refresh, brightness, mute and volume.
  - Tap-to-click.
  - Speaker and headphones are switched on, which they aren't on a stock install.
  - Wi-Fi comes back after suspend.
  - Memory is stretched with compressed swap in RAM (zram).
  - Firefox is tuned for 2 GB of RAM, and window effects are off.

### What to expect from the hardware

- Fine for writing, coding, terminals, music, files, email, light web pages.
- Heavy websites (YouTube, Google Docs, big web apps) will be slow. Graphics are
  drawn by the CPU, because the open-source Mali driver doesn't support this chip.
- The microphone isn't known to work under the mainline kernel.
- Don't boot from the blue USB 3 port; use the black one, or an SD card.

## Booting it

1. **Write the image** (`charmbian-xe303c12-YYYYMMDD.img.xz`) to an 8 GB or
   larger USB stick or SD card with
   [Raspberry Pi Imager](https://www.raspberrypi.com/software/) ("Use custom"),
   [balenaEtcher](https://etcher.balena.io/), or
   `xzcat charmbian-*.img.xz | sudo dd of=/dev/sdX bs=4M status=progress`.
2. **Developer mode with USB boot.** If the Chromebook still runs ChromeOS:
   Esc + Refresh + Power, then Ctrl+D at the recovery screen, Enter to confirm. This
   wipes the Chromebook and takes about 15 minutes. Then in ChromeOS open a shell
   (Ctrl+Alt+T, `shell`) and run:

   ```
   sudo crossystem dev_boot_usb=1 dev_boot_signed_only=0
   ```

   If you've booted Linux from USB on this Chromebook before, this is already done
   (unless the battery has since run completely flat).
3. **Boot it:** plug in the stick (black USB port) or SD card, power on, and press
   **Ctrl+U** at the white "OS verification is OFF" screen. A beep instead means
   USB boot is off: go back to step 2.
4. Answer the questions, log in, and connect to Wi-Fi from the network icon.

### Installing to the internal storage (optional)

Once you're happy with it from the stick, `sudo charmbian-install-internal`
copies the running system onto the internal storage. It erases everything there:
ChromeOS, or an old Linux. After that, press **Ctrl+D** at the white screen to
start it without the stick. ChromeOS can be restored with a Chromebook recovery
stick.

## Building the image

On a Debian or Ubuntu machine (x86 or ARM; on a Mac, a Linux VM such as
[Lima](https://lima-vm.io)):

```
sudo apt install qemu-user-binfmt cgpt libarchive-tools gnupg curl e2fsprogs xz-utils
sudo ./build-image.sh            # writes out/charmbian-xe303c12-YYYYMMDD.img.xz
```

The script:

1. Downloads Arch Linux ARM's Chromebook tarball and checks its signature against
   the Arch Linux ARM build key.
2. Brings it up to date and installs the desktop, running the 32-bit ARM programs
   through QEMU.
3. Adds the files in `overlay/`, then lays out the ChromeOS-style disk: a signed
   kernel partition, with the root partition straight after it.

It needs about 10 GB of space and takes an hour or so.

## History

- 2014: [5ilver/charmbian](https://github.com/5ilver/charmbian), a Debian
  installer run from an Arch Linux ARM boot stick.
- 2020: this fork installed Ubuntu 20.04 instead. That script and its README
  are kept in [`legacy/`](legacy/); the script no longer works.
- 2026: rebuilt as a bootable image on current Arch Linux ARM. That makes the
  separate boot-stick step, which [altreact/archbk](https://github.com/altreact/archbk)
  automated, unnecessary.

Snow quirks (sound mixer paths, Wi-Fi after suspend) were worked out from the
[Arch Linux ARM install notes](https://archlinuxarm.org/platforms/armv7/samsung/samsung-chromebook)
and [velvet-os/imagebuilder](https://github.com/velvet-os/imagebuilder)'s notes
for this machine.

This is hackerware. Do what you like with it as long as you learn something.
