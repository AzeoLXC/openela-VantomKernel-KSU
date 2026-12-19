# VantomKernel for Redmi Note 10 Pro (`sweet`)

VantomKernel is a custom kernel for the Redmi Note 10 Pro (`sweet`)
running PixelOS Android 17. It takes the PixelOS kernel and adds
BakaSU root, SUSFS hiding features, and NoMount support, all in one
flashable ZIP. Each release ships two variants, one for the
`seventeen` branch and one for `seventeen-qpr2`, so flash the ZIP
that matches your ROM.

> [!WARNING]
> This is built for one phone and one ROM family: `sweet` on PixelOS
> Android 17. Please don't flash it on MIUI/HyperOS, another
> Android version, or a different phone, even if the specs look similar.

## Is this the right kernel for you?

Quick checklist before you download anything:

- **Your phone:** Xiaomi Redmi Note 10 Pro, codename `sweet`
- **Your ROM:** PixelOS `seventeen` or `seventeen-qpr2` (Android 17)
- **You want:** BakaSU root, SUSFS features, and NoMount in one package

If any of that doesn't match your setup, this isn't the build for you.
The installer checks the codename, but it can't check everything, so
please double-check your phone and ROM before you flash.

## What you get

### Root with BakaSU

[BakaSU](https://github.com/Baka-SU/BakaSU) handles root access from
inside the kernel. You get per-app root profiles and a module system
built around metamodules, all managed from the BakaSU Manager app.

One heads-up: the ZIP only contains the kernel. After flashing, you'll
still need the [BakaSU Manager](https://github.com/Baka-SU/BakaSU/releases)
that matches the BakaSU version listed in the release notes.

### SUSFS hiding features

SUSFS helps keep root and module traces out of sight from apps that go
looking for them. With the right setup in the manager, it can:

- Hide selected file paths and mounts from apps
- Spoof file details that apps can check
- Spoof the kernel name and boot command line apps can read
- Hide selected memory maps and redirect selected file access

Just to be clear, this isn't a magic pass for every app or integrity
check. What actually gets hidden depends on your manager settings, your
modules, and how each app checks.

### NoMount support

[NoMount](https://github.com/maxsteeel/nomount) is built into the
kernel. It lets modules redirect files without creating the usual
mounts, which keeps things cleaner and harder to spot.

The kernel side is already included. If you want to use it, install the
[NoMount metamodule](https://github.com/maxsteeel/nomount/releases)
through BakaSU Manager and follow NoMount's setup guide. Use the version
listed in the release notes, and give your important modules a quick
check after you set it up.

### Fast charging on both hardware variants

Redmi Note 10 Pro units ship with one of two charge pump chips,
depending on the production batch: a TI BQ2597x or a LionSemi LN8000.
The PixelOS kernel source only carries the BQ2597x driver, which
leaves LN8000 units with broken, connect-and-drop fast charging.

This kernel includes both drivers, so USBPD fast charging works
whichever chip your phone has. You don't need to check which one
you've got or change any setting.

### Small tuning touches

The build also turns on a few sensible defaults: BBR, which helps
network traffic behave better on busy connections, paired with the `fq`
scheduler, a 300 Hz kernel tick rate, and a couple of behind-the-scenes
efficiency options (jump labels and power-efficient workqueues).

These are set-and-forget choices, not promises. Your battery life and
performance will still depend on your apps, your signal, and how you
use the phone.

## Before you flash

Take two minutes to get ready. It saves a lot of headaches later.

1. **Back up your current boot image.** This is your way back if
   anything goes wrong.
2. **Download the latest ZIP** from
   [Releases](https://github.com/AzeoLXC/openela-VantomKernel-KSU/releases)
   and check the SHA-256 in the release notes matches your file.
3. **Have the BakaSU Manager ready** so you can finish setup right
   after rebooting.
4. **Know your way into recovery.** Make sure you can reach your
   custom recovery or fastboot if the phone doesn't boot.

## How to install

1. Confirm your phone is a Redmi Note 10 Pro (`sweet`) running
   PixelOS Android 17, and pick the ZIP for your branch:
   `seventeen` or `seventeen-qpr2`.
2. Reboot into your custom recovery and flash the ZIP.
3. Reboot, then install the matching BakaSU Manager.
4. Open the manager and confirm root is working.
5. Optional: install the NoMount metamodule if you plan to use it.

That's it. The installer swaps the kernel inside your existing boot
image and leaves the rest alone. It doesn't wipe your data, and it
doesn't install a ROM, a vendor image, a recovery, or the manager app.

Updating from an older VantomKernel build works the same way: flash the
new ZIP, reboot, and check whether your BakaSU Manager still matches the
version in the new release notes.

## If something goes wrong

Don't panic, and don't start flashing random files.

- **Phone won't boot:** restore your backed-up boot image from
  recovery or fastboot. That puts you back where you started.
- **A module is acting up:** turn it off from BakaSU Manager, reboot,
  and check whether the problem goes away before blaming the kernel.
- **Root isn't showing up:** make sure your BakaSU Manager version
  matches the BakaSU version in the release notes for the build you
  flashed.

## Releases

New builds are published on the
[Releases page](https://github.com/AzeoLXC/openela-VantomKernel-KSU/releases).
Each release has two flashable ZIPs, one per PixelOS branch, and
the notes tell you exactly
what's inside: the target phone and ROM, the package SHA-256, the
kernel source and build commits, and the BakaSU, SUSFS, and NoMount
versions, plus the install steps.

ZIP names include the build date and time in Jakarta time, like this:

```text
PixelOS-sweet-seventeen-BakaSU-SuSFS-NoMount-YYYYMMDD_HHMM.zip
PixelOS-sweet-seventeen-qpr2-BakaSU-SuSFS-NoMount-YYYYMMDD_HHMM.zip
```

## Credits and links

VantomKernel stands on a lot of other people's work:

- [PixelOS kernel source](https://github.com/PixelOS-Devices/android_kernel_xiaomi_sm6150),
  the base this kernel is built from
- [BakaSU](https://github.com/Baka-SU/BakaSU), for kernel root and the
  manager app
- [NonGKI Kernel Build](https://github.com/JackA1ltman/NonGKI_Kernel_Build_2nd),
  for the SUSFS backport and inline hooks on this older kernel
- [NoMount](https://github.com/maxsteeel/nomount), for mount-free file
  redirection
- [ZyCromerZ Clang](https://github.com/ZyCromerZ/Clang), the compiler
  used to build each release
