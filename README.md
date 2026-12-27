# Starfish (code name, outcome still open)

## Repository layout

```
navigator64/
├── README.md        this plan
├── power.md         power supply decisions
├── schematics/      wiring of the dispatcher, servo, joystick and LED node
├── docs/            INSTALL-debian.md: tools for an old Debian machine
│                    INSTALL-macos.md: tools and build on macOS (untested)
│                    FLASHING.md: flashing the ATmega168 and the ATtiny85s (untested)
├── tools/           macos-linker.sh: host linker wrapper for macOS
├── dispatcher/      ATmega168 dispatcher firmware (Rust, own Cargo crate)
└── nodes/           ATtiny85 node firmware (Rust, own Cargo crate)
    ├── src/bin/     joystick_node.rs, servo_node.rs
    ├── src/         lib.rs, usi_node.rs, eeprom.rs, status.rs (shared)
    ├── eeprom/      address images (node-0x10, 0x20, 0x21)
    └── tools/       eeprom-image.sh
```

`dispatcher/` and `nodes/` are two separate Cargo projects, not a workspace: different chip,
target file and `.cargo/config.toml`. Run cargo and the `avrdude` commands from inside each
directory (paths in the READMEs are relative to it). Both pin nightly-2021-01-07 in `rust-toolchain`.
Build: `cd dispatcher && cargo build`, `cd nodes && cargo build`. See [dispatcher/README.md](dispatcher/README.md),
[nodes/README.md](nodes/README.md), [docs/INSTALL-debian.md](docs/INSTALL-debian.md) and, on a Mac,
[docs/INSTALL-macos.md](docs/INSTALL-macos.md).
Flashing (programmer wiring, power, fuses, firmware, node addresses, troubleshooting):
[docs/FLASHING.md](docs/FLASHING.md).

The old LED matrix firmware and host program (`blink64`) and the ATtiny85 blink example
(`avr-attiny85-rust`) are separate repositories and not part of this layout.

## Idea
One USB connection to a PC controls several ATtiny85 units through a dispatcher.

## Architecture (first outline)
- PC <-> USB-serial chip (CP2102 or FT232, 3.3 V logic, data only, no power) <-> ATmega168 (dispatcher, battery powered from the node pack)
- ATmega168 is the I2C dispatcher (hardware TWI) and reads commands from its hardware UART.
- Each ATtiny85 is an I2C node via USI, with its own address.
- Bus: power, ground, SDA, SCL, pull-up resistors. Up to 10 nodes.

## Power and schematics
- Power: see [power.md](power.md). The whole system runs from batteries and does not depend on USB power. Nodes and the dispatcher on one 3-cell node pack (3 AA recommended), servos on a separate 4-cell pack (4 AA recommended), I2C pull-ups to the node rail, pack grounds joined, one switch per pack. USB is only an optional serial data link (3.3 V adapter, ground only joined, no power connected). Battery holder shopping list and micro-servo current budget are in power.md. All decided for the first build, none tested.
- Schematics: see [schematics/](schematics/) for the dispatcher ([dispatcher.md](schematics/dispatcher.md)), servo, joystick and LED node wiring (untested).
- Installing the tools on an old Debian machine: [docs/INSTALL-debian.md](docs/INSTALL-debian.md); on macOS: [docs/INSTALL-macos.md](docs/INSTALL-macos.md) (untested, needs a host linker workaround with Xcode 15 and later). Firmware for the first demo (dispatcher, joystick node, servo nodes): see "Repository layout" and "Proof of concept" below.

## Node-to-dispatcher messages
- Decision: polling only. The dispatcher asks each node for a short reply (a few bytes: status, value, "done moving").
- Timing estimate: about 0.4 ms per node at 100 kHz, so about 4 ms for a sweep of 10 nodes (roughly 250 sweeps/s); about 4x faster at 400 kHz. ATtiny85 USI clock stretching may slow this, so budget for the slower end.
- No interrupt line for now. Revisit only if an event needs a reaction within 1-2 ms (limit switch, emergency stop). Even then, the node can act locally and report later.
- Replies must be short and prepared in advance by the node.

## Initial setup (first demo)
- 3 nodes on the bus: 1 joystick node and 2 servo nodes, plus the ATmega168 dispatcher.
- Joystick node: ATtiny85 samples X and Y continuously with its 10-bit ADC (PB3, PB4; PB0/PB2 are used by I2C) and keeps the latest reading ready for polling.
- Dispatcher loop: poll the joystick node, map X to servo node 1 and Y to servo node 2, write a short angle command to each. Send only when the stick moved; smooth the readings a little to avoid jitter.
- Servo nodes: ATtiny85, timer PWM pin drives the servo, angle set by the dispatcher's command.
- Expected lag: about 5-10 ms for the bus loop, small next to servo travel time (a few hundred ms). Untested, needs real hardware.
- The bus is designed for up to 10 nodes, so more can be added later.

## Message format (decided)
- No address byte in messages: I2C addressing selects the node.
- Write (dispatcher to node): command byte + payload. 0x01 SET + 1 value byte (servo angle 0-255, or LED off/on).
- Poll (node to dispatcher): fixed-length reply per node type, first byte is a status byte.
- Joystick node reply: status, X, Y (3 bytes, each axis scaled to 8 bits).
- Status byte bits: ready, busy, error.
- Servo node reply: status, current angle (2 bytes, angle 0-255).
- 8-bit precision is enough for servos.

## Node addresses (decided)
- The I2C address is stored in the ATtiny85's EEPROM and set when flashing.
- Servo nodes A and B run identical firmware; only the EEPROM image differs.
- The firmware reads its address from EEPROM at startup.
- If the EEPROM is blank (0xFF) or invalid, the node stays silent on the bus until it is programmed.

## Node tasks (decided for now)
- Three node types: servo, joystick, LED.
- Servo: moves a servo (timer PWM pin). Joystick: reads X and Y. LED: lights an LED.
- Each node's task is chosen per unit, address per unit.

## Open questions
- Bus speed: 100 kHz or 400 kHz, given USI clock stretching.
- Servo current budget: micro-servo (SG90 class) budget is assumed in power.md (about 200 to 500 mA for two moving, about 1.2 to 1.5 A both stalled); real stall current still to be measured. Nothing is measured.
- LED node poll reply layout (only the status byte is fixed).
- Rust firmware for the ATmega168 too, or C/assembly? (Decided for the first demo: Rust, see below.)
- Final purpose of the project.

## Notes
- ATmega168 was the intended dispatcher.
- Nothing here is tested; needs real hardware.
- The node firmware started from the avr-attiny85-rust blink example; it now lives in `nodes/` here.

## Proof of concept: joystick steers two servos (decided, built, untested)
All components are Rust. The code builds; it has not run on hardware.

- Where the code lives:
  - Dispatcher (ATmega168): [dispatcher/](dispatcher/README.md).
  - Joystick and servo node (ATtiny85): [nodes/](nodes/README.md), binaries `joystick_node` and `servo_node`, shared code in `nodes/src/lib.rs`.
  - Install guide for an old Debian machine: [docs/INSTALL-debian.md](docs/INSTALL-debian.md).
  - Install and build guide for macOS (untested): [docs/INSTALL-macos.md](docs/INSTALL-macos.md).
- Node addresses: joystick 0x10, servo node 1 (follows X) 0x20, servo node 2 (follows Y) 0x21.
- EEPROM address format: byte 0 is the 7-bit address, valid 0x08 to 0x77. Anything else (including blank 0xFF) means silent: the node does not touch the bus and a servo node gives no pulses. Images: `nodes/eeprom/node-0xNN.hex`, made with `nodes/tools/eeprom-image.sh`.
- Status byte bits: bit 0 READY, bit 1 BUSY, bit 2 ERROR. ERROR means the last write was not understood and is cleared by the next poll, after it was reported once.
- Joystick node: reply `status, X, Y`. No write commands; a write only sets ERROR. READY after the first conversion of both axes. X on PB3 (ADC3), Y on PB4 (ADC2), reference VCC, four samples per reading.
- Servo node: write `0x01, angle`, reply `status, current angle`. Servo signal on PB1 from Timer1 (8 MHz / 64, 8 us tick, 20.48 ms frame). Angle 0 gives a 1.0 ms pulse and angle 255 gives 1.99 ms. The angle moves at most 16 per frame towards the target (about 0.33 s for the full travel); BUSY while it moves. Writes of unknown commands set ERROR.
- Pin map: as in `schematics/` (SDA PB0, SCL PB2, servo PB1, joystick PB3 and PB4). Nothing changed.
- Dispatcher: polls the joystick every 10 ms, smooths each axis, dead zone of 6 around the middle, sends SET only when the value moved by 2 or more, reads back the servo status after a SET. Bus 100 kHz first. Pull-ups are external (node supply), so the internal ones are off. UART to the PC 38400 baud 8N1 (57600 is 3.5 % off at 8 MHz), status lines only for now. Watchdog 500 ms because the HAL I2C has no timeout.
- Clocks: ATmega168 and ATtiny85 both at 8 MHz internal (lfuse 0xE2). The nodes need it, at 1 MHz the USI handlers are too slow for 100 kHz.
- Toolchain: nightly-2021-01-07 with build-std, avr-gcc as linker. Debug builds use `opt-level = "s"` because the unoptimised builds do not fit (nodes: RAM; dispatcher: flash).
- Not verified: everything on hardware (USI I2C state machine, ADC, servo timing, UART, watchdog); no AVR emulator with USI and ATtiny85 Timer1 was available.
