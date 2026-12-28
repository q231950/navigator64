# Flashing the microcontrollers

Status: **mostly untested on hardware.** This guide collects the flashing steps from
[dispatcher/README.md](../dispatcher/README.md), [nodes/README.md](../nodes/README.md),
[INSTALL-debian.md](INSTALL-debian.md), [INSTALL-macos.md](INSTALL-macos.md),
[power.md](../power.md) and the [schematics](../schematics/) in one place. No chip
was connected and nothing was flashed when it was written. The avrdude commands
are the ones the READMEs already use; what goes beyond them is general avrdude and
AVR knowledge, and where I am unsure it says so. If you follow it, please note what
worked.

Since then the dispatcher has been flashed once from a Mac with an AVRISP mkII: the
plain flash command failed verification, the one with `-B 32 -e` in section 7
worked (see section 10, "Verification mismatch").

| What | Where | Chip | avrdude part | Signature | Firmware |
|------|-------|------|--------------|-----------|----------|
| dispatcher | `dispatcher/` | ATmega168 | `-p m168` | 0x1E9406 | `dispatcher.elf` |
| joystick node | `nodes/` | ATtiny85 | `-p t85` | 0x1E930B | `joystick_node.elf` + `eeprom/node-0x10.hex` |
| servo node 1 (follows X) | `nodes/` | ATtiny85 | `-p t85` | 0x1E930B | `servo_node.elf` + `eeprom/node-0x20.hex` |
| servo node 2 (follows Y) | `nodes/` | ATtiny85 | `-p t85` | 0x1E930B | `servo_node.elf` + `eeprom/node-0x21.hex` |

An ATmega168P has the signature 0x1E940B and needs `-p m168p` instead of `-p m168`
(not checked here).

Run every command from inside `dispatcher/` or `nodes/`, as in the READMEs: the
file paths below are relative to that directory.

## 1. What you need

- An Atmel **AVRISP mkII** (`-c avrispmkII`, USB id `03eb:2104`). It is the only
  programmer the repo is written for. Another ISP programmer works too, with its own
  `-c` name, but its power behaviour (section 3) has to be checked separately.
- `avrdude` (Debian: `apt-get install avrdude`; macOS: `brew install avrdude`). Any
  version knows `t85` and `m168`. See [INSTALL-debian.md](INSTALL-debian.md) and
  [INSTALL-macos.md](INSTALL-macos.md).
- On Linux, the udev rule and group from [INSTALL-debian.md](INSTALL-debian.md),
  section 4. On macOS no rule is needed.
- The built firmware (section 5), or `.hex` files built on another machine.
- The node pack (3 cells) to power the chip being programmed (section 3).
- For the dispatcher: the 2x3 ISP header on its board
  ([schematics/dispatcher.md](../schematics/dispatcher.md)). For the nodes: the node
  schematics have no ISP header, so wire the six lines by hand on the breadboard, or
  program each ATtiny85 on a separate breadboard or socket and then move it to its
  node.

## 2. Wiring the 6-pin ISP header

The AVRISP mkII has a 6-pin (2x3) ISP cable. The usual AVR layout, looking at the
header pins from the top, pin 1 marked on the cable (triangle or red stripe):

```
      +------+------+
   1  | MISO | VCC  |  2
      +------+------+
   3  | SCK  | MOSI |  4
      +------+------+
   5  |RESET | GND  |  6
      +------+------+
```

This is the layout the dispatcher schematic uses. It is recalled, not measured on the
cable in use: check pin 1 against the programmer's cable before connecting.

Header line to chip pin:

| ISP line | ATmega168 (DIP-28) | ATtiny85 (DIP-8) |
|----------|--------------------|------------------|
| MISO | pin 18, PB4 | pin 6, PB1 |
| VCC (sense) | pin 7 (VCC), +NODE rail | pin 8 (VCC), +NODE rail |
| SCK | pin 19, PB5 | pin 7, PB2 |
| MOSI | pin 17, PB3 | pin 5, PB0 |
| RESET | pin 1, PC6 / RESET | pin 1, PB5 / RESET |
| GND | pin 8 (and 22) | pin 4 |

The chip's AVCC (ATmega168 pin 20) stays tied to VCC as in the schematic; all
supply pins must be connected for programming too.

Things that share the ISP pins:

- **Dispatcher:** PB3 to PB5 are used only for ISP, nothing else hangs on them
  (schematics/dispatcher.md). RESET has a 10k pull-up to +NODE, which the
  programmer overrides. The bus does not need disconnecting.
- **ATtiny85 nodes:** MOSI is also SDA (PB0) and SCK is also SCL (PB2), so the bus is
  on the programming lines. The dispatcher polls the bus every 10 ms and would drive
  SDA and SCL in the middle of programming. Take the node off the bus while
  programming it (or at least take the dispatcher off it, and the pull-ups if they
  get in the way, see INSTALL-debian.md, section 4).
- **Servo node:** MISO is the servo signal (PB1). While programming, the servo sees
  the ISP data as pulses and may twitch, and its input loads MISO. Unplug the servo
  signal wire, or at least switch the servo pack off.
- **LED node:** MISO (PB1) also drives the LED through 330 ohm; it will flicker. That
  load should be fine for MISO, but it is not checked.
- **Joystick node:** the pots are on PB3 and PB4, not on ISP pins.
- RESET of the ATtiny85 is left free in the node schematics (internal pull-up), so the
  programmer can pull it low. Do not program the RSTDISBL fuse (section 6): it turns
  PB5 into an I/O pin and the chip can then no longer be reached over ISP.

## 3. Power while programming

The whole system runs from batteries ([power.md](../power.md)). While programming,
the chip is powered by **its own node pack** (switch on), exactly as in normal use.
USB powers only the programmer.

The AVRISP mkII does **not** supply power to the target. Its VCC pin only senses the
target voltage, to set its own I/O levels (Atmel specifies 1.8 to 5.5 V; the node
rail is about 3.6 to 4.8 V). So the header's VCC pin is connected to the +NODE rail,
the node pack must be switched on, and nothing else feeds the rail. This answers the
open point in power.md for the AVRISP mkII. It is known behaviour of that
programmer, not checked here on a real unit.

- If you use a different programmer: some (for example USBasp clones with a jumper,
  or a USBtinyISP) can drive 5 V onto VCC. Remove that jumper or option before
  connecting it to a battery rail: only one source may drive a rail (power.md).
- Join the grounds (header pin 6 to the common ground).
- The servo pack can stay off while programming.
- The programmer's status LED shows whether it sees target voltage. As far as I
  remember Atmel's user guide, green means target power is present and red means no
  target power; not checked.
- With a nearly empty pack (below about 2.7 V, power.md) programming can fail. Use a
  pack that is not low.

## 4. Check the connection

With the chip powered and the cable on, read the signature. This writes nothing:

```
avrdude -c avrispmkII -p m168 -v     # dispatcher, expect 0x1e9406
avrdude -c avrispmkII -p t85  -v     # node,       expect 0x1e930b
```

`-v` also prints the avrdude version and the configuration file it read (useful for
the macOS problem in section 10). `avrdude -c avrispmkII -p t85` without `-v` prints
just the signature.

Then read the fuses, before changing anything:

```
avrdude -c avrispmkII -p m168 -U lfuse:r:-:h -U hfuse:r:-:h -U efuse:r:-:h
avrdude -c avrispmkII -p t85  -U lfuse:r:-:h -U hfuse:r:-:h -U efuse:r:-:h
```

A new chip should show the low fuse 0x62 (internal 8 MHz with CKDIV8 programmed, so
1 MHz) and, on both chips, the high fuse 0xDF (datasheet defaults as recalled; the
0xDF for the ATtiny85 is also what nodes/README.md assumes). Note the values down.

A chip still at 1 MHz needs an ISP clock below a quarter of its CPU clock, so below
250 kHz. Slow the programmer down with `-B` (bit clock period in microseconds):

```
avrdude -c avrispmkII -p t85 -B 32 -v    # about 31 kHz
```

`-B 8` (about 125 kHz) is in theory fast enough for 1 MHz, but on the dispatcher it
was not: reading worked, writing the flash did not (section 10). `-B 32` is slow
enough to be safe and still takes only a short time for these small images, so this
guide uses it for writing too. Once the chip runs at 8 MHz, the `-B` is normally not
needed any more, but it does no harm.

## 5. Build the firmware

Details in the two READMEs; tools in INSTALL-debian.md or INSTALL-macos.md.

```
cd dispatcher && cargo build        # target/avr-atmega168/debug/dispatcher.elf
cd nodes      && cargo build        # target/avr-attiny85/debug/joystick_node.elf
                                    # target/avr-attiny85/debug/servo_node.elf
```

`cargo build --release` puts them under `release/`. The commands below use the
debug builds, as the READMEs do (both have `opt-level = "s"`, so they fit).

**ELF or hex.** avrdude reads the `.elf` directly when it was built with ELF support.
If it does not accept the ELF (older versions, or built without libelf), make an
Intel hex file and flash that with the `:i` format:

```
avr-objcopy -O ihex -R .eeprom target/avr-atmega168/debug/dispatcher.elf dispatcher.hex
avr-objcopy -O ihex -R .eeprom target/avr-attiny85/debug/joystick_node.elf joystick_node.hex
avr-objcopy -O ihex -R .eeprom target/avr-attiny85/debug/servo_node.elf servo_node.hex
```

and use `-U flash:w:dispatcher.hex:i` instead of `-U flash:w:...elf`. The hex files
also let you flash from a machine without Rust (INSTALL-debian.md, section 7).

## 6. Set the fuses (once per chip)

Both firmwares need **8 MHz internal** (the dispatcher's UART and I2C divisors, the
nodes' USI handlers at 100 kHz). The factory setting is 1 MHz (CKDIV8 programmed).
Low fuse 0xE2 clears CKDIV8:

```
avrdude -c avrispmkII -p m168 -U lfuse:w:0xe2:m     # dispatcher
avrdude -c avrispmkII -p t85  -U lfuse:w:0xe2:m     # each node
```

Only the low fuse. Leave the others alone:

- ATmega168: do not touch the high and extended fuse. They hold SPIEN, WDTON,
  brown-out and boot settings; WDTON must stay unprogrammed, the firmware starts
  its own 500 ms watchdog (dispatcher/README.md).
- ATtiny85: leave RSTDISBL and SPIEN alone (either one locks out ISP). The only high
  fuse change the repo mentions is optional: EESAVE, so that re-flashing keeps the
  node address, high fuse from the default 0xDF to 0xD7:

  ```
  avrdude -c avrispmkII -p t85 -U hfuse:w:0xd7:m      # optional, keeps EEPROM over chip erase
  ```

- Brown-out detection is not set by anything in this repo (power.md, open points).

Read the fuses back as in section 4: the low fuse should now read 0xE2. After this
the chip runs at 8 MHz.

## 7. Flash the firmware

The dispatcher, from `dispatcher/`:

```
avrdude -c avrispmkII -p m168 -B 32 -e -U flash:w:target/avr-atmega168/debug/dispatcher.elf
```

- `-B 32` slows the ISP clock to about 31 kHz, so a chip still on the factory 1 MHz
  clock (fuses not yet set, section 6) programs reliably. Without it the dispatcher
  was erased but most flash pages were never written (section 10).
- `-e` does an explicit chip erase before the write.

This is the command that worked on the dispatcher. Each node, one chip at a time,
from `nodes/`, the same way:

```
avrdude -c avrispmkII -p t85 -B 32 -e -U flash:w:target/avr-attiny85/debug/joystick_node.elf   # joystick node
avrdude -c avrispmkII -p t85 -B 32 -e -U flash:w:target/avr-attiny85/debug/servo_node.elf      # servo nodes 1 and 2
```

(The node commands have not been run yet.)

Servo nodes 1 and 2 get the same `servo_node.elf`; only the EEPROM differs
(section 8).

The chip erase (`-e`, which avrdude also does by default before writing the flash)
**clears the whole chip, EEPROM included** (unless EESAVE is set, section 6). So: flash first, write the address after it.

## 8. Write the node address (ATtiny85 only)

The I2C address of a node is one byte at EEPROM location 0 (7-bit address, valid
0x08 to 0x77). A blank chip reads 0xFF and the node then stays silent: no bus
traffic and no servo pulses. The firmware reads the address once at startup.

| Node | Address | Command (from `nodes/`) |
|------|---------|-------------------------|
| joystick | 0x10 | `avrdude -c avrispmkII -p t85 -U eeprom:w:eeprom/node-0x10.hex:i` |
| servo 1 (follows X) | 0x20 | `avrdude -c avrispmkII -p t85 -U eeprom:w:eeprom/node-0x20.hex:i` |
| servo 2 (follows Y) | 0x21 | `avrdude -c avrispmkII -p t85 -U eeprom:w:eeprom/node-0x21.hex:i` |

These addresses are the ones the dispatcher firmware uses; they must match.

Without a file, avrdude can write the byte directly:

```
avrdude -c avrispmkII -p t85 -U eeprom:w:0x20:m
```

Another address: `tools/eeprom-image.sh 0x22` writes `eeprom/node-0x22.hex` and
`.bin`. It refuses addresses outside 0x08 to 0x77. (A new address also needs a
dispatcher that talks to it.)

Label each ATtiny85 (for example "J 10", "S 20", "S 21") once it has its address:
the three node chips look the same.

## 9. Verify

- avrdude verifies every `-U ...:w:` by reading the memory back (unless `-V` is
  given). It ends with a line like `... bytes of flash verified`. A verification error
  means the write did not take; see section 10.
- To compare by hand later (no write):

  ```
  avrdude -c avrispmkII -p m168 -B 32 -U flash:v:target/avr-atmega168/debug/dispatcher.elf
  avrdude -c avrispmkII -p t85  -B 32 -U flash:v:target/avr-attiny85/debug/servo_node.elf
  ```

- Fuses: `avrdude -c avrispmkII -p t85 -U lfuse:r:-:h` should print 0xe2 (same with
  `-p m168`).
- Node address: `avrdude -c avrispmkII -p t85 -U eeprom:r:-:h` prints the EEPROM; the
  first byte is the address (0x10, 0x20 or 0x21), the rest is 0xff.
- On the bus: with the dispatcher flashed, the nodes back on the bus and a serial
  terminal at 38400 baud (dispatcher/README.md), the dispatcher prints
  `starfish dispatcher up` and then `joystick 16: online`, `servo 32: online` and so on
  (addresses in decimal). A node reported as `no answer` usually has no or the wrong
  address in its EEPROM, or is still at 1 MHz.

## 10. Troubleshooting

### macOS: `programmer type pickit5_updi not found` (Homebrew avrdude)

Seen with Homebrew avrdude 8.3 on an Apple Silicon Mac:

```
Error: programmer type pickit5_updi not found [/opt/homebrew/etc/avrdude.conf:2660]
Error: unable to process system wide configuration file
```

Cause: `/opt/homebrew/etc/avrdude.conf` is a configuration file from a **different
avrdude version** (left from an earlier install or upgrade). It names a programmer
type that this avrdude binary does not know (or the other way round), so avrdude
stops before it talks to the programmer. Homebrew does not overwrite files that
already exist in `/opt/homebrew/etc`, so upgrading avrdude leaves the old file in
place. (As far as I know Homebrew then puts the new file next to it as
`avrdude.conf.default`; check with `ls /opt/homebrew/etc/avrdude.conf*`.)

Fix: move the old file aside and reinstall avrdude, which puts the matching file
back:

```
mv /opt/homebrew/etc/avrdude.conf /opt/homebrew/etc/avrdude.conf.old
brew reinstall avrdude
avrdude -c avrispmkII -p t85 -v      # the "System wide configuration file" line should now work
```

Keep the `.old` file only if you had edited it yourself (then copy your changes into
the new one).

Alternative without touching `/opt/homebrew/etc`: point avrdude at the configuration
file that came with this version, with `-C`. For a bottle install the keg should keep
its copy under `.bottle/etc`:

```
ls "$(brew --prefix avrdude)/.bottle/etc/avrdude.conf"
avrdude -C "$(brew --prefix avrdude)/.bottle/etc/avrdude.conf" -c avrispmkII -p t85 -v
```

That path is from how Homebrew handles `etc` files of bottles, not checked on a Mac.
If it does not exist, use `/opt/homebrew/etc/avrdude.conf.default` if there is one, or
look for an `avrdude.conf` inside `$(brew --prefix avrdude)` (`find "$(brew --prefix
avrdude)/" -name avrdude.conf`). Using `-C` has to be repeated on every command, so
the `mv` fix is the better one.

Also check that the `avrdude` you run is the Homebrew one: `which -a avrdude` and
`avrdude -v 2>&1 | head -3`. Another avrdude earlier in `PATH` (an older Homebrew in
`/usr/local`, or one from an Arduino install) reads its own configuration.

### `initialization failed, rc=-1` / target does not answer

avrdude talks to the programmer but not to the chip. In order:

1. Target power: node pack switched on, header VCC on the +NODE rail (the AVRISP mkII
   does not power the target, section 3). Measure VCC and GND at the chip.
2. Cable orientation: pin 1 of the cable to MISO (section 2). A cable on the wrong way
   round or one row off is the most common cause.
3. Wiring: MOSI, MISO, SCK, RESET to the right chip pins (section 2 table), common
   ground.
4. ATtiny85 nodes: the bus or the servo still on PB0, PB1, PB2 (section 2).
5. ISP clock too fast for a chip at 1 MHz: add `-B 32` (section 4).
6. A chip whose fuses were set wrongly (RSTDISBL, SPIEN, or an external clock
   selected) no longer answers over ISP; it then needs a high-voltage programmer.
   This repo never sets those fuses.

Do not use `-F` to get past this: it only skips the signature check and does not make
the connection work.

### Verification mismatch: device reads `0xff`, bits "set on device"

Seen on the dispatcher (ATmega168, factory 1 MHz clock) from a Mac with an AVRISP
mkII, using the flash command without `-B` and `-e`. The write reported 100 %, then:

```
device 0xff != input 0x11 at addr 0x0134 ...
2748 bytes do not match caused by 12821 bit errors of which 12821 set and 0 cleared on device
Error: flash verification mismatch
```

All differing bits are "set" on the device and the device reads `0xff`: the chip was
erased, but most pages were never written. Likely cause: the ISP clock was too fast
for a chip still at 1 MHz (and/or the supply sagged while writing).

Fix:

1. Check that the node pack is switched on and fresh (the AVRISP mkII does not power
   the target, section 3).
2. Flash again with a slow ISP clock and an explicit chip erase (section 7):

   ```
   avrdude -c avrispmkII -p m168 -B 32 -e -U flash:w:target/avr-atmega168/debug/dispatcher.elf
   ```

   For a node use `-p t85` and its `.elf`, then write its address again (section 8).

This worked on the dispatcher. Do not use `-V` to hide the error: the flash really
is mostly empty.

### Wrong signature

- `0x000000` or `0xffffff`: almost always wiring, power or ISP clock, not software
  (see the list above).
- `0x1e940b` with `-p m168`: the chip is an ATmega168P. Use `-p m168p` (not checked
  here; the firmware is built for the ATmega168).
- `0x1e930b` with `-p m168`, or `0x1e9406` with `-p t85`: the wrong chip is on the
  cable, or the wrong `-p`.
- A signature that changes from one try to the next: loose contact or the ISP clock is
  too fast (`-B 32`).

### Linux: no permission for the USB programmer

Errors like `did not find any USB device "usb"` or `Operation not permitted` /
`Permission denied` while `sudo avrdude ...` works: the udev rule or the group is
missing. Follow [INSTALL-debian.md](INSTALL-debian.md), section 4 (rule for
`03eb:2104`, user in `plugdev`, replug, log out and in). `lsusb` should list
`03eb:2104`; if it does not, the programmer is not seen at all (cable, USB port).

### The node address is gone after flashing

`-U flash:w:...` did a chip erase, which clears the EEPROM. Write the address again
after flashing (section 8), or set EESAVE once (section 6), or add `-D` to the flash
command to skip the erase.

### The node flashes fine but stays silent on the bus

- EEPROM byte 0 is not a valid address (0xFF after an erase, or outside 0x08 to
  0x77). Read it back (section 9).
- The low fuse is still 0x62 (1 MHz): the USI handlers are too slow for 100 kHz.
- The address does not match the dispatcher's (0x10, 0x20, 0x21).

## Not verified

- When written, nothing in this guide was run against a chip. Since then only the
  dispatcher flash command with `-B 32 -e` (section 7) has been run, on an ATmega168
  from a Mac with an AVRISP mkII. The other commands, including the node ones, are
  still unrun.
- The ISP header layout, the chip pin numbers, the default fuse values and the mkII
  status LED colours are from memory of the datasheets and Atmel's documentation.
- That the AVRISP mkII senses and does not supply target voltage is its documented
  behaviour, not measured on the unit in use.
- The macOS fix (moving `avrdude.conf` aside, `brew reinstall`) follows how Homebrew
  treats existing `etc` files; the `.bottle/etc` path and `avrdude.conf.default` are
  not checked on a Mac.
- Whether the bus pull-ups, the LED or a connected servo disturb ISP on a node is not
  checked; taking the node off the bus is the cautious choice.
