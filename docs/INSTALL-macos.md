# Installing the tools and building the firmware on macOS

Status: **untested on macOS.** This guide was written on a Linux machine, where
none of it can be run. It is based on reports from an Apple Silicon Mac
(the linker errors in section 3) and on how cargo, rustup and Homebrew are
documented to behave. No macOS, Xcode, Homebrew or avr-gcc version was checked
here; where I am unsure it says so. The linker wrapper in section 3 was only
tested on Linux with a stand-in `cc`; the real link with Apple's `ld` has not
been run. If you follow it, please note what worked.

The goal is the same as in [INSTALL-debian.md](INSTALL-debian.md): build the
firmware (dispatcher crate and nodes crate) into `.elf` files, flash them with an
Atmel AVRISP mkII, and watch the dispatcher on a serial terminal.

| What | Where | Chip | Target file |
|------|-------|------|-------------|
| dispatcher | `dispatcher/` | ATmega168 | `avr-atmega168.json` |
| joystick node, servo nodes | `nodes/` | ATtiny85 | `avr-attiny85.json` |

Both crates pin nightly-2021-01-07 with `rust-src` in `rust-toolchain` and build
`core` themselves (`build-std = ["core"]` in `.cargo/config.toml`). Run every
command from inside `dispatcher/` or `nodes/`, as on Linux.

## 1. Command line tools and Homebrew

Apple's command line tools give the host compiler and linker (`cc`, `ld`) that cargo
needs for build scripts and proc-macros:

```
xcode-select --install
```

Then, with [Homebrew](https://brew.sh) installed:

```
brew tap osx-cross/avr
brew install avr-gcc avrdude git
```

- `avr-gcc` from the `osx-cross/avr` tap is what Rust uses as the linker for the AVR
  target (`"linker": "avr-gcc"` in the target json files). The tap builds it together
  with avr-binutils (`avr-objcopy`, `avr-size`) and avr-libc (AVR startup code); I
  could not check which versions it installs today.
- The firmware was built on Linux with avr-gcc 5.4.0. The Homebrew avr-gcc is very
  likely newer. Code size and the "does it fit" numbers in the READMEs may differ
  with it; not tried.
- `avrdude` is in Homebrew itself (no tap needed).
- Sanity check: `avr-gcc --version`, `avrdude -v 2>&1 | head -3`.

## 2. Rust with rustup

```
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none --profile minimal
. "$HOME/.cargo/env"
```

You do not need to install the nightly by hand: the `rust-toolchain` file in
`dispatcher/` and `nodes/` makes rustup install nightly-2021-01-07 with `rust-src`
on the first `cargo` command in that directory. Do not "update" it: the HAL
revisions in the `Cargo.toml` files were written for that nightly (see
INSTALL-debian.md, section 2).

On an Apple Silicon Mac rustup installs the `aarch64-apple-darwin` host build of
the nightly, on an Intel Mac the `x86_64-apple-darwin` one. Check with:

```
cd dispatcher
rustc -vV        # host: aarch64-apple-darwin or x86_64-apple-darwin
```

## 3. Host linker workaround (needed with Xcode 15 and later)

### The problem

On an Apple Silicon Mac, `cargo build` in `dispatcher/` failed with:

```
ld: archive member 'lib.rmeta' not a mach-o file in .../nightly-2021-01-07-aarch64-apple-darwin/.../libstd-*.rlib
```

usually followed by one of these (both are the same problem):

```
error: could not compile `paste`
error: could not compile `proc-macro-hack`
```

Cause: Apple's new linker (ld-prime, the default since Xcode 15) rejects the
`lib.rmeta` member in the rlibs of this old nightly. An rlib is an `ar` archive
holding the crate's object files plus `lib.rmeta`, the crate metadata that rustc
reads; the linker does not need it. Only **host** artifacts are affected
(proc-macros such as `paste` and `proc-macro-hack`, build scripts), because they
are linked by the Mac's `ld`. The AVR firmware itself is linked by `avr-gcc` and
is not affected.

Switching back to Apple's classic linker (`-Wl,-ld_classic`) is not an option any
more: on the Mac this was reported from, Xcode answers
`ld: warning: -ld_classic is no longer supported and will be ignored` and then
fails with the same `lib.rmeta` errors.

`RUSTFLAGS` does not help either: with a `--target` or `build.target` set (both
crates set one in `.cargo/config.toml`), cargo does not pass `RUSTFLAGS` to host
artifacts. The per-target linker setting (`CARGO_TARGET_<HOST>_LINKER`) is used
for host artifacts, so that is the way in.

### The fix

[tools/macos-linker.sh](../tools/macos-linker.sh) is a small wrapper around `cc`
that cargo uses as the host linker. For each `.rlib` on the link command line
(the toolchain's rlibs under `~/.rustup/toolchains/.../lib/rustlib/.../lib/` and
the host dependencies under `target/debug/deps/`) it:

1. copies the rlib into a temporary directory,
2. deletes the `lib.rmeta` member from the copy (`ar -d`) and rebuilds the copy's
   symbol table (`ranlib`),
3. passes the copy instead of the original.

rlibs without a `lib.rmeta` member are copied unchanged. The originals are never
modified, because rustc still needs their metadata. All other arguments go to
`cc` unchanged. The temporary directory is removed when the link is done, and the
wrapper exits with `cc`'s exit code. It runs with the `/bin/bash` 3.2 that comes
with macOS and handles paths with spaces.

If the command line is too long, rustc passes the linker arguments in a response
file (`@.../linker-arguments`). The wrapper rewrites that file the same way (into
its temporary directory, leaving rustc's file alone). Not handled: an rlib path
inside another argument (such as `-Wl,-force_load,/path/libfoo.rlib`) and response
files inside response files; both are passed through as they are. I don't expect
rustc to produce either for this build, but I could not check that.

Point cargo at the wrapper with an **absolute** path. Run these lines **from the
top of the repository** (the directory that contains `tools/`, `dispatcher/` and
`nodes/`), not from inside `dispatcher/` or `nodes/`:

```
export CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER="$PWD/tools/macos-linker.sh"   # Apple Silicon
export CARGO_TARGET_X86_64_APPLE_DARWIN_LINKER="$PWD/tools/macos-linker.sh"    # Intel Mac
```

`$PWD` is the directory you are in. Run from inside `dispatcher/`, the line points
at `dispatcher/tools/macos-linker.sh`, which does not exist, and the build fails.
This happened on the first try on the Mac. Check it with:

```
ls -l "$CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER"    # must list the script, with x bits
```

Setting both does no harm; only the one matching `rustc -vV` (host line) is used.
To keep it, put the lines with the full path of your checkout into `~/.zshrc`,
for example `export CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER="$HOME/src/navigator64/tools/macos-linker.sh"`.
The script must stay executable (`chmod +x tools/macos-linker.sh` if a copy lost
the bit).

Not checked: whether ld-prime accepts the stripped rlibs (it should, since they then
only hold Mach-O object files, but this has not been run on a Mac yet), and whether
Intel Macs with Xcode 15+ hit the same error (the report was from Apple Silicon
only; the wrapper should be harmless there either way).

### Troubleshooting

- **Still `archive member 'lib.rmeta' not a mach-o file`:** the wrapper is not being
  used. The variable is not set in this shell, the path is relative or wrong (see the
  `dispatcher/tools/` pitfall above), or the host triple does not match.
  `echo $CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER` and `rustc -vV` (inside
  `dispatcher/`, so the pinned nightly answers) tell. If the paths in the error point
  into a `macos-linker.*` temporary directory, the wrapper was used but did not remove
  the member; please report the full error.
- **`macos-linker.sh: could not remove lib.rmeta from a copy of ...`:** `ar`, `ranlib`
  or the copy failed for that rlib; the lines just before it say why. `which ar ranlib`
  should point into `/usr/bin` or the Xcode toolchain, not to a GNU binutils from
  Homebrew.
- **"could not compile paste" or "could not compile proc-macro-hack":** look further up in
  the output; if the `lib.rmeta` line is there, it is the problem above.
- **A different linker error after the wrapper** (for example about another archive
  member, or about undefined symbols): ld-prime may reject more in these old rlibs than
  `lib.rmeta`. Then the wrapper is not enough, and the fallbacks are:
  1. **Build in a Linux container**, e.g. Docker with a Debian image: install the
     packages and rustup as in [INSTALL-debian.md](INSTALL-debian.md) sections 1 to 3
     inside the container, build there, and flash the resulting `.elf` (or `.hex`)
     from the Mac with the Homebrew `avrdude`. The firmware files do not depend on the
     build host.
  2. **Upgrade the nightly together with avr-hal.** A newer nightly writes rlibs that
     ld-prime accepts, but the pinned HAL revisions will very likely not build with it,
     so `rust-toolchain`, the HAL revisions in `Cargo.toml`, the `Cargo.lock` files and
     possibly the code have to move together. That is a separate piece of work, not a
     quick fix.

## 4. Build

With the variable from section 3 set:

```
cd dispatcher && cargo build
cd nodes      && cargo build
```

The first build installs the nightly (section 2), downloads the HAL from GitHub and
crates from crates.io and compiles `core` for the AVR target. Keep the committed
`Cargo.lock` files; see INSTALL-debian.md, section 3, for why.

Outputs (same as on Linux):

- `dispatcher/target/avr-atmega168/debug/dispatcher.elf`
- `nodes/target/avr-attiny85/debug/joystick_node.elf`
- `nodes/target/avr-attiny85/debug/servo_node.elf`

`cargo build --release` puts them under `release/` instead of `debug/`. Details in
[dispatcher/README.md](../dispatcher/README.md) and [nodes/README.md](../nodes/README.md).

## 5. Flashing and the serial terminal

The avrdude commands are the same as on Linux: [INSTALL-debian.md](INSTALL-debian.md),
section 6, and the "Flash" sections of the two READMEs (`-c avrispmkII`, `-p m168` for
the dispatcher, `-p t85` for the nodes, `lfuse` 0xE2 once, flash first and EEPROM
after). macOS differences, none of them checked here:

- No udev rules or groups are needed; avrdude reaches the USB programmer through
  libusb directly.
- If avrdude does not accept the ELF, make a hex file with `avr-objcopy -O ihex -R .eeprom`
  as described in INSTALL-debian.md, section 6.
- The USB-serial adapter shows up as `/dev/cu.usbserial-*` (FT232 and newer CP2102
  drivers) or `/dev/cu.SLAB_USBtoUART` (older Silicon Labs driver);
  `ls /dev/cu.*` before and after plugging it in tells. Use the `cu.` device, not `tty.`.
  The dispatcher talks 38400 baud, 8N1:

  ```
  screen /dev/cu.usbserial-XXXX 38400       # leave with Ctrl-A K
  ```

  or `brew install picocom` and `picocom -b 38400 /dev/cu.usbserial-XXXX`.

## 6. Checklist

- `avr-gcc --version` and `avrdude -v` run.
- `rustc -vV` inside `dispatcher/` shows the 2021-01-07 nightly.
- `cargo build` in `dispatcher/` and `nodes/` finishes and the three `.elf` files exist.
- `avrdude -c avrispmkII -p t85 -v` reads a signature from a chip on the programmer.
- The serial terminal shows `starfish dispatcher up` after a reset of the dispatcher.

None of these was run on a Mac when this was written.
