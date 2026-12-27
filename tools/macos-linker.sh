#!/bin/sh
# Host linker wrapper for building the starfish firmware on macOS.
#
# The pinned nightly-2021-01-07 writes rlibs with a `lib.rmeta` member that
# Apple's new linker (ld-prime, Xcode 15 and later) rejects:
#
#   ld: archive member 'lib.rmeta' not a mach-o file in .../libstd-*.rlib
#
# This only hits host artifacts (proc-macros such as paste and
# proc-macro-hack, build scripts), never the AVR firmware, which is linked by
# avr-gcc. The wrapper asks clang for Apple's classic linker instead.
#
# Use it through cargo's per-target linker setting, which (unlike RUSTFLAGS)
# also applies to host artifacts when a --target / build.target is set:
#
#   export CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER="$PWD/tools/macos-linker.sh"  # Apple Silicon
#   export CARGO_TARGET_X86_64_APPLE_DARWIN_LINKER="$PWD/tools/macos-linker.sh"   # Intel
#
# See docs/INSTALL-macos.md. Untested on macOS (written on Linux).

exec cc -Wl,-ld_classic "$@"
