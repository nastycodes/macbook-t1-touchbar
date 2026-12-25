# Touch Bar for T1 MacBook Pros on Debian

Makes the Touch Bar of the 2016 and 2017 MacBook Pros work on Debian 13 (trixie) and systems based on it: MacBookPro13,2, 13,3, 14,2 and 14,3, the ones with Apple's T1 chip (the iBridge, USB `05ac:8600`). It is a Debian package with the driver `apple-ib-drv`, built by dkms on the Mac, and the udev rules that let it start.

**Early days.** Tested on one Mac, a MacBookPro14,2 with [Wild OS](https://github.com/wildorigins/wildos) 0.1 Beta 2 and Linux 7.3.8. The other three models are untested, and so is plain Debian on a real Mac. Sleep doesn't work reliably on that Mac without [macbook-t1-sleep](https://github.com/nastycodes/macbook-t1-sleep), see [Tests](#tests). Not for Macs with a T2 chip (2018 and later).

The T1 draws the bar itself: Esc, brightness, keyboard light, media and volume keys, and F1 to F12 while Fn is held. It dims and then switches off after five minutes without input. Buttons of your own and Touch ID are not part of this.

## What kept it dark

1. usbmuxd's udev rules take the T1 for an iPhone, switch it off (configuration 0) and give it to usbmuxd. `debian/udev.rules` undoes that for the T1 only; iPhones work as before.
2. No driver: `apple-ib-drv`, from the [t1-touchbar](https://github.com/AJ-dev-i60/t1-touchbar) fork, with the changes in `debian/patches`.
3. hid-sensor-hub takes the bar's display along with the light sensor. `debian/take-ibridge` hands the interface over, `02-t1-display.patch` keeps the display out of hid-sensor-hub's hands after that, and the light sensor goes back to it through the driver.

There is no systemd unit: udev starts everything, at start-up and when the T1 comes back, and the driver handles sleep itself.

## Where it does something

- The udev rules stop at once unless the DMI product name is one of the four models.
- The kernel only loads the driver for the ACPI device `APP7777` and the T1's own Touch Bar device. The entries for T2 Macs are taken out (`01-t1-only.patch`).
- USBGuard, security-misc and the kernel's settings are not touched. USBGuard still decides whether the T1 is let in, and the T1 now belongs to root, not to usbmuxd.

`skip_acpi_power=1` must stay: switching the T1 on over ACPI freezes these Macs.

## Installing

Build the package:

```sh
sudo apt install build-essential debhelper
dpkg-buildpackage -us -uc -b
```

Install it. The kernel headers have to be there, or there is nothing to build the driver with:

```sh
sudo apt install linux-headers-amd64 "linux-headers-$(uname -r)" ../macbook-t1-touchbar-dkms_0.1.0_all.deb
```

The bar lights up without a restart.

To remove it: `sudo apt purge macbook-t1-touchbar-dkms`

## Tests

Without a Mac, run by the build: `sh tests/take-ibridge-test.sh`

In a Debian trixie chroot (25 Dec 2026):

| Test | Result |
|---|---|
| Builds without warnings on 6.12.122 and 7.3.8 | passed |
| New kernel installed: dkms builds for it | passed |
| Old kernel removed, package updated | passed |
| Package removed and purged: no files or modules left | passed |
| udev rules on a MacBookPro14,2's T1 (`udevadm test`, nothing written): configuration 1, owned by root, usbmuxd not started | passed |
| The same rules with that model taken out of the list: no effect | passed |

On a Mac. Most of these ran before `05-unplug.patch` was added; the last row is with it. Switching the USB port off was not repeated with that patch:

| Test | MacBookPro14,2 | Other models |
|---|---|---|
| Installing starts the bar | passed | not tested |
| T1's USB port switched off and on by hand | **failed**: the T1 wasn't back after 10 seconds, and the Mac restarted when the port was switched off again; the kernel log of it was lost, cause not known | not tested |
| Every key, Fn for F1 to F12 | passed | not tested |
| Dims, switches off, first touch wakes it | passed | not tested |
| Restart: driver has the keys and the display, although hid-sensor-hub came first | passed (twice) | not tested |
| Driver suspends and resumes (`pm_test` devices, the Mac stays on) | passed | not tested |
| Sleep and wake with the system's own settings | **failed**: the SSD stops answering after waking, see below | not tested |
| Sleep and wake (s2idle) with the SSD's D3cold off: bar and keys work after | passed twice (30 seconds the second time); the next round didn't get to sleep because of the Wi-Fi, see below | not tested |
| Camera | passed | not tested |
| Light sensor | passed | not tested |
| USBGuard on | passed | not tested |
| "Block new USB devices" on | passed (all the tests above ran with it on) | not tested |
| "Block new USB devices" off (USBGuard not running), after a restart: driver, camera and light sensor there | passed | not tested |
| Reinstalling, purging (driver unloaded, light sensor back with hid-sensor-hub, no files left), installing again without a restart | passed | not tested |
| With `05-unplug.patch`: bar lit after a restart, Esc and volume up work | passed | not tested |

About sleep: on this MacBookPro14,2 programs freeze after waking because the Apple SSD (`106b:2003`) doesn't answer. It also happened with the T1 switched off, so with nothing for this driver to drive, though the module was loaded. With `d3cold_allowed` set to 0 for the SSD it answered at once. After a sleep the Wi-Fi (brcmfmac, BCM43602) can stop answering too, and then refuses the next sleep (`brcmf_pcie_pm_enter_D3` returns -5). The Touch Bar came back each time. This package changes neither. [macbook-t1-sleep](https://github.com/nastycodes/macbook-t1-sleep) deals with both on the MacBookPro14,2; with it the Mac slept and woke up reliably in short tests, Touch Bar included.

To check a Mac:

```sh
cat /sys/bus/usb/devices/1-3/bConfigurationValue          # 1
ls -l /sys/bus/hid/devices/0003:05AC:8600.*/driver        # both apple-ibridge-hid
sudo dmesg | grep -iE 'ibridge|touchbar|skip_acpi_power'
dkms status
```

If a Mac doesn't start with the driver, press `e` in the boot menu and add `modprobe.blacklist=apple_ibridge,apple_touchbar` to the `linux` line.

## Origin and licence

- The driver was written by Ronald Tschalär (roadrunner2) and is maintained by the [t2linux/apple-ib-drv](https://github.com/t2linux/apple-ib-drv) contributors. The fork for Linux 7 and the T1 is by Armandt ([AJ-dev-i60/t1-touchbar](https://github.com/AJ-dev-i60/t1-touchbar)). `t1-touchbar-20d65c7.tar.gz` is GitHub's archive of it, unchanged and checked by SHA-256 when building. GPL-2, as are the patches here.
- The packaging, rules, helper and tests are GPL-3 or later. They follow the dkms packages of [Wild OS](https://github.com/wildorigins/wildos); this is not a Wild OS project.
- Written with the help of Claude Code.

Details in `debian/copyright`, licence texts in `LICENSES`. Not connected with Apple.
