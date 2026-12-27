# Installing the tools on an old Debian machine (Centrino era, probably 32-bit)

Status: written for the starfish proof of concept (dispatcher, joystick node,
servo nodes). The package names and commands are standard, but **none of this
was run on a 32-bit or an old Debian machine.** What was actually done: the
firmware was built on a 64-bit Debian 12 machine, with the Debian 12 avr-gcc 5.4.0
packages and the pinned nightly. Everything below about the old machine is
untested, and where I am unsure it says so.

The goal is: build the firmware (dispatcher crate and nodes crate), flash them with an Atmel
AVRISP mkII, and watch the dispatcher on a serial terminal.

| What | Where | Chip |
|------|-------|------|
| dispatcher | `dispatcher/` | ATmega168 |
| joystick node, servo nodes | `nodes/` | ATtiny85 |

## 0. Find out what the machine is

```
uname -m                              # i686 = 32-bit kernel, x86_64 = 64-bit
dpkg --print-architecture             # i386 or amd64
cat /etc/debian_version
grep -m1 -o -w -E 'lm|sse2' /proc/cpuinfo | sort -u    # lm = CPU can do 64-bit, sse2 needed by Rust i686
```

- Early Centrino CPUs (Pentium M, Core Duo "Yonah") are 32-bit only. Core 2
  Centrino machines can run 64-bit Debian, and if `lm` shows up you could
  install the 64-bit (amd64) Debian instead, which makes the Rust part much
  easier. Your choice, a reinstall is a big step.
- The Rust i686 toolchain assumes SSE2. A very old Pentium M or Celeron M
  without SSE2 will not run it; then use the fallback in section 7.

## 1. Packages

As root (or with sudo):

```
apt-get update
apt-get install gcc-avr avr-libc binutils-avr avrdude \
                picocom minicom git curl ca-certificates build-essential
```

- `gcc-avr`, `avr-libc` and `binutils-avr` provide `avr-gcc`, which Rust only
  uses as the linker (`"linker": "avr-gcc"` in the target json files), plus the
  AVR startup code and `avr-objcopy`.
- `avrdude` talks to the programmer. Old Debian releases ship an old avrdude;
  the AVRISP mkII is supported since avrdude 5.x. The ATtiny85 (`t85`) and the
  ATmega168 (`m168`) are in every version. If `-p t85` is unknown, the avrdude
  is too old: install a newer one (backports) or build it from source.
- `build-essential` gives the host linker `cc` that cargo needs for its
  build scripts. `git` is needed because the AVR HAL is a git dependency.
- Old Debian may not have `picocom`; `minicom` is enough. Or use `screen`.
- Sanity check: `avr-gcc --version`, `avrdude -v 2>&1 | head -3`.

If `apt` cannot find a package, the Debian release is probably so old that its
repositories moved to `archive.debian.org`; fix `/etc/apt/sources.list`
first. Also run `apt-get install ca-certificates` and `update-ca-certificates`
now, because old certificate stores make rustup and cargo fail with TLS errors.

## 2. Rust with rustup

Both firmware crates pin **nightly-2021-01-07** with the `rust-src`
component (`rust-toolchain` file in `dispatcher/` and
`nodes/`). They also need `build-std` (`[unstable] build-std = ["core"]`
in `.cargo/config.toml`), which only exists on nightly, and the AVR backend of
LLVM. The HAL revisions in the `Cargo.toml` files were written for that nightly
and newer nightlies are likely to break them (not tried). Do not "update" the toolchain.

```
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none --profile minimal
. "$HOME/.cargo/env"
rustup toolchain install nightly-2021-01-07 --profile minimal -c rust-src
```

(The `rust-toolchain` file in each project would install this by itself on the first
`cargo build`; doing it now shows problems early.)

### 32-bit hosts: what I know and what I do not

- Checked on 2026-12-08 (from a 64-bit machine, only the download servers): the
  files `rust-nightly-i686-unknown-linux-gnu` and `rust-src-nightly` for
  2021-01-07 exist on static.rust-lang.org, and an i686 `rustup-init` exists.
  In 2021 `i686-unknown-linux-gnu` was a fully supported host platform. So
  `rustup toolchain install nightly-2021-01-07` on an i686 machine should find
  everything.
- **Not checked:** whether today's `rustup-init` for i686 runs on your old Debian
  (it needs a reasonably recent glibc and TLS), and whether the 2021 compiler
  runs on your kernel and CPU (it should need only glibc 2.11+ / SSE2).
  Rust has since demoted 32-bit x86 Linux to a lower support tier, so
  newer toolchains for it may disappear, but the pinned 2021 one is a fixed
  file and stays.
- If `rustup-init` does not start, install the toolchain without rustup, from the
  tarballs (on a machine where it works, then copy `~/.rustup`), see section 7.
- RAM: building `core` and the HAL needs a few hundred MB. Compile time on a
  Centrino laptop will be several minutes for the first build (it was 1.5
  minutes on a modern 64-bit machine for the dispatcher).
- If the machine is Pentium III class or has no SSE2: use section 7.

Check what you got:

```
rustc +nightly-2021-01-07 -vV        # host: i686-unknown-linux-gnu on a 32-bit machine
```

## 3. Build

```
cd dispatcher && cargo build
cd nodes      && cargo build
```

The first build downloads the HAL from GitHub and crates from crates.io and compiles `core`
for the AVR target (needs network and a few minutes). The `Cargo.lock` files are
committed on purpose: they keep old crate versions that the 2021 cargo understands.
Newer crates use the 2021 edition and fail with "this version of Cargo is older
than the `2021` edition". If you ever see that error, a `Cargo.lock` was lost.

Outputs:

- `dispatcher/target/avr-atmega168/debug/dispatcher.elf`
- `nodes/target/avr-attiny85/debug/joystick_node.elf`
- `nodes/target/avr-attiny85/debug/servo_node.elf`

## 4. Programmer access (udev) and groups

The AVRISP mkII is USB id `03eb:2104`. As a normal user avrdude needs permission for
it. Create `/etc/udev/rules.d/60-avrisp.rules`:

```
# Atmel AVRISP mkII
SUBSYSTEM=="usb", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="2104", MODE="0660", GROUP="plugdev"
```

Then:

```
sudo adduser "$USER" plugdev          # group may already exist on a desktop install
sudo adduser "$USER" dialout          # for /dev/ttyUSB0, see section 5
sudo udevadm control --reload-rules   # on very old Debian: sudo /etc/init.d/udev restart
```

Unplug and replug the programmer, **log out and in** again (group changes only apply to new
logins), check with `id`. A very old udev (before 2010) wants `SYSFS{idVendor}` instead of
`ATTRS{idVendor}`; if the rule has no effect, `udevadm info -a -n /dev/bus/usb/BBB/DDD`
(or `udevinfo`) shows which keys exist. Until it works, `sudo avrdude ...` does the job.

Test with the programmer connected to a target board (powered, ISP cable the right way round):

```
avrdude -c avrispmkII -p t85  -v     # ATtiny85,   signature 0x1e930b
avrdude -c avrispmkII -p m168 -v     # ATmega168,  signature 0x1e9406
```

"device signature = 0x000000" or "0xffffff" usually means wiring, power or the
wrong chip, not a software problem.

The programmer's 6-pin or 10-pin ISP header must be wired to MISO, MOSI, SCK, RESET, VCC
and GND of the target. The dispatcher's schematic (`schematics/dispatcher.md`) shows that header; the nodes' schematics do not.
The ISP pins of the ATtiny85 are PB0 (MOSI, also SDA), PB1 (MISO), PB2 (SCK, also SCL),
PB5 (RESET). Disconnect the bus or at least the pull-ups while programming if the bus gets in
the way.

Power while programming: the target runs from its own battery pack (see `power.md`); the
system is not powered from USB. Only one source may drive a supply rail, so check whether the
programmer also supplies the target voltage before connecting its VCC pin to a battery rail.
Not checked here.

## 5. Serial terminal for the dispatcher

The USB-serial chip (CP2102 or FT232) shows up as `/dev/ttyUSB0` (the kernel modules
`cp210x` or `ftdi_sio` are in every Debian kernel; `dmesg | tail` tells the name). Your
user must be in the `dialout` group (section 4).

```
picocom -b 38400 /dev/ttyUSB0         # leave with Ctrl-A Ctrl-X
minicom -D /dev/ttyUSB0 -b 38400      # leave with Ctrl-A X; hardware flow control off
```

The dispatcher talks 38400 baud, 8N1. Do not forget that the separate LED matrix firmware
(`firmware/` in the blink64 repository) uses 57600; the two are not compatible.

## 6. Flashing the whole demo

Short version, details are in the README of each project.

```
# dispatcher (ATmega168)
cd dispatcher
avrdude -p m168 -c avrispmkII -U lfuse:w:0xe2:m
avrdude -p m168 -c avrispmkII -U flash:w:target/avr-atmega168/debug/dispatcher.elf

# each ATtiny85, one chip at a time; set 8 MHz once
cd nodes
avrdude -p t85 -c avrispmkII -U lfuse:w:0xe2:m
avrdude -p t85 -c avrispmkII -U flash:w:target/avr-attiny85/debug/joystick_node.elf
avrdude -p t85 -c avrispmkII -U eeprom:w:eeprom/node-0x10.hex:i   # joystick

avrdude -p t85 -c avrispmkII -U flash:w:target/avr-attiny85/debug/servo_node.elf
avrdude -p t85 -c avrispmkII -U eeprom:w:eeprom/node-0x20.hex:i   # servo node 1
# ... next chip: same servo_node.elf, but eeprom/node-0x21.hex     (servo node 2)
```

Flash first, EEPROM after: flashing erases the chip including the EEPROM unless the EESAVE fuse
is set (see the README of `nodes/`).

If avrdude does not accept the ELF (older versions, or built without libelf), make a hex file:
`avr-objcopy -O ihex -R .eeprom <file>.elf <file>.hex` and use `-U flash:w:<file>.hex:i`.

## 7. Fallbacks if Rust will not run on the old machine

The old machine only needs `avrdude` (and a terminal) to flash. The compiler can live elsewhere.

1. **Build on another machine, copy the hex files (recommended fallback).** On any
   64-bit Linux (or a VM) follow sections 1 to 3, then:

   ```
   avr-objcopy -O ihex -R .eeprom target/avr-atmega168/debug/dispatcher.elf dispatcher.hex
   avr-objcopy -O ihex -R .eeprom target/avr-attiny85/debug/servo_node.elf servo_node.hex
   avr-objcopy -O ihex -R .eeprom target/avr-attiny85/debug/joystick_node.elf joystick_node.hex
   ```

   Copy the `.hex` files and `nodes/eeprom/*.hex` to the old machine (USB stick, scp) and flash with
   `-U flash:w:servo_node.hex:i`. The old machine then needs only `avrdude`, the udev rule and a terminal
   (sections 1, 4, 5, with just `avrdude picocom` installed). The hex files are independent of the host.
2. **Cross-checking what you built.** Compare `avr-size` and the checksum (`sha256sum`) of the hex files from two machines,
   or `avr-objdump -d` for the vector table. A different build machine gives the same
   hex only if the toolchain, avr-gcc version and path of the sources are the same, so a
   difference alone does not mean a fault.
3. **Install the toolchain without rustup.** On a machine where the download works, fetch
   `https://static.rust-lang.org/dist/2021-01-07/rust-nightly-i686-unknown-linux-gnu.tar.xz` and
   `https://static.rust-lang.org/dist/2021-01-07/rust-src-nightly.tar.xz`, unpack both, run each `install.sh --prefix=$HOME/rust-2021`,
   and use `PATH=$HOME/rust-2021/bin:$PATH`. Without rustup the `rust-toolchain` file is ignored
   and `cargo +nightly...` does not exist; the `build-std` source is taken from the installed `rust-src`.
   I did not try this route.
4. **Build the compiler from source** on the old machine. Not recommended: building rustc needs
   several GB of RAM and many hours, and the 2021 sources want a 2020 bootstrap compiler.
5. **Newer Debian on the same hardware** (Debian 12 is the last release with a 32-bit installer and kernel; Debian 13 dropped i386) or a 64-bit install on a Core 2 laptop.

## 8. Checklist, what "working" means

- `avr-gcc --version` and `avrdude -v` run.
- `rustc +nightly-2021-01-07 -vV` runs.
- `cargo build` in `dispatcher/` and `nodes/` finishes.
- `avrdude -c avrispmkII -p t85 -v` reads a signature from a chip on the programmer.
- `picocom -b 38400 /dev/ttyUSB0` shows `starfish dispatcher up` after a reset of the dispatcher.

The last three need hardware, which was not available when this was written.
