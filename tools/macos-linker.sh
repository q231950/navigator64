#!/bin/bash
# Host linker wrapper for building the starfish firmware on macOS.
#
# The pinned nightly-2021-01-07 writes rlibs with a `lib.rmeta` member (the
# crate metadata, not machine code) that Apple's new linker (ld-prime, the
# default since Xcode 15) rejects:
#
#   ld: archive member 'lib.rmeta' not a mach-o file in .../libstd-*.rlib
#
# This only hits host artifacts (proc-macros such as paste and
# proc-macro-hack, build scripts), never the AVR firmware, which is linked by
# avr-gcc. Newer Xcode versions no longer support `-ld_classic`, so instead of
# switching linkers this wrapper hands the linker rlibs without the metadata:
#
#   - every argument ending in `.rlib` that names a file is copied to a
#     temporary directory, `lib.rmeta` is deleted from the copy (`ar -d`),
#     the copy's symbol table is rebuilt (`ranlib`), and the copy's path is
#     passed instead of the original. rlibs without `lib.rmeta` are copied
#     unchanged. The originals are never modified; rustc still needs their
#     metadata.
#   - an `@file` argument (response file, which rustc only uses when the
#     command line is too long) is rewritten the same way. rustc writes one
#     argument per line, with `\` and space escaped by a backslash.
#   - all other arguments are passed to `cc` unchanged.
#
# The temporary directory is removed on exit, and the wrapper exits with
# cc's exit code. Written for macOS's /bin/bash 3.2.
#
# Not handled: rlib paths inside another argument (for example
# `-Wl,-force_load,/path/libfoo.rlib`) and @files nested in @files; these are
# passed through as they are.
#
# Use it through cargo's per-target linker setting, which (unlike RUSTFLAGS)
# also applies to host artifacts when a --target / build.target is set. Run
# this from the top of the repository, not from dispatcher/ or nodes/:
#
#   export CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER="$PWD/tools/macos-linker.sh"  # Apple Silicon
#   export CARGO_TARGET_X86_64_APPLE_DARWIN_LINKER="$PWD/tools/macos-linker.sh"   # Intel
#
# See docs/INSTALL-macos.md. Untested on macOS (written on Linux and tested
# there with a fake cc).

me="macos-linker.sh"

tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/macos-linker.XXXXXX") || {
    echo "$me: cannot create a temporary directory" >&2
    exit 1
}
trap 'rm -rf "$tmpdir"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

count=0

# strip_rlib PATH: copy the rlib PATH into its own directory under $tmpdir
# (keeping the file name), remove lib.rmeta from the copy and set $stripped
# to the copy's path. Returns non-zero on failure.
strip_rlib() {
    local members
    count=$((count + 1))
    mkdir "$tmpdir/$count" || return 1
    stripped="$tmpdir/$count/$(basename "$1")"
    cp "$1" "$stripped" || return 1
    members=$(ar -t "$stripped") || return 1
    if printf '%s\n' "$members" | grep -qx 'lib.rmeta'; then
        ar -d "$stripped" lib.rmeta || return 1
        ranlib "$stripped" || return 1
    fi
    return 0
}

# rewrite_response_file PATH: write a copy of the response file PATH with
# rlibs replaced and set $response to the copy's path.
rewrite_response_file() {
    local line path
    count=$((count + 1))
    response="$tmpdir/args-$count"
    : > "$response" || return 1
    while IFS= read -r line || [ -n "$line" ]; do
        case $line in
            *.rlib)
                # Undo rustc's escaping: a backslash before any character.
                path=$(printf '%s\n' "$line" | sed 's/\\\(.\)/\1/g')
                if [ -f "$path" ]; then
                    strip_rlib "$path" || return 1
                    # Escape backslash and space again for cc.
                    line=$(printf '%s\n' "$stripped" | sed 's/[\\ ]/\\&/g')
                fi
                ;;
        esac
        printf '%s\n' "$line" >> "$response" || return 1
    done < "$1"
    return 0
}

args=()
for arg in "$@"; do
    case $arg in
        *.rlib)
            if [ -f "$arg" ]; then
                strip_rlib "$arg" || {
                    echo "$me: could not remove lib.rmeta from a copy of $arg" >&2
                    exit 1
                }
                arg=$stripped
            fi
            ;;
        @*)
            if [ -f "${arg#@}" ]; then
                rewrite_response_file "${arg#@}" || {
                    echo "$me: could not rewrite the response file ${arg#@}" >&2
                    exit 1
                }
                arg="@$response"
            fi
            ;;
    esac
    args[${#args[@]}]=$arg
done

cc "${args[@]}"
status=$?
exit $status
