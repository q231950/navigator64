# Joystick node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed. Power follows power.md (node pack of 3 cells).

## What it does
Reads a 2-axis analog joystick (two potentiometers). The node samples X and Y continuously with the 10-bit ADC, scales each to 8 bits, and keeps the latest values ready for the dispatcher to poll. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +NODE (VCC) ---+---- 100 nF ---+
         PB5 / RESET --|          |                   |               |
                       |          |                                   |
  joystick X wiper --- | 2      7 |---- SCL  (PB2) ---> bus SCL       |
        PB3 / ADC3     |          |                                   |
  joystick Y wiper --- | 3      6 |     (PB1 unused)                  |
        PB4 / ADC2     |          |                                   |
                  GND  | 4      5 |---- SDA  (PB0) ---> bus SDA       |
                       +----------+                                   |
                           |                                          |
                           +----------------- GND -------------------+
```

Node supply (node pack, switch in the positive line only):

```
  node pack (+) ---/ switch ---+--- +NODE rail (3.6 to 4.5 V) ---> pin 8 (VCC) and joystick
                                |
  node pack (-) ---------------+--- GND (common ground) ---------> pin 4 and joystick
```

Joystick (two potentiometers), fed from the same +NODE rail as the chip's VCC:

```
  +NODE --+---------------+
          |               |
       [ X pot ]       [ Y pot ]
          |--- wiper -> pin 2 (PB3)      |--- wiper -> pin 3 (PB4)
          |               |
  GND ----+---------------+
```

Outer legs of each pot go to VCC (the node rail) and GND; the wipers go to the ADC pins. The joystick must not be fed from the servo pack: a wiper must never exceed the chip's VCC.

Bus (pull-ups fitted ONCE per bus, not per node, to the node rail, which the dispatcher shares):

```
  +NODE ---[4.7k]---+--- SDA
  +NODE ---[4.7k]---|---+--- SCL
                    |   |
         to every node (pin 5 = SDA, pin 7 = SCL)
```

## Pin table

| Pin | Name | Use |
|-----|------|-----|
| 1 | PB5 / RESET | Left free, used for programming |
| 2 | PB3 / ADC3 | Joystick X wiper |
| 3 | PB4 / ADC2 | Joystick Y wiper |
| 4 | GND | Ground |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | Unused |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | Node supply, node pack (3.6 to 4.5 V) |

## Power notes
- Supply: the node pack (3 cells), about 3.6 V (NiMH) to about 4.5 V (alkaline, up to about 4.8 V fresh), through the pack's own single-pole switch in the positive line. Never switch the ground line.
- The joystick pots share this supply, so the ADC reference (VCC) tracks the pot supply and readings stay ratiometric, even as the cells discharge.
- A typical joystick pot is about 10k; two of them draw roughly 0.7 to 0.9 mA in total at 3.6 to 4.5 V (two 10k pots, each across the supply).
- 100 nF ceramic capacitor between pins 8 and 4, close to the chip.
- Common ground with the bus, the dispatcher and the servo pack. The system does not depend on USB for power (see power.md); only the optional USB-serial adapter ground joins when it is plugged in.
- Switch the nodes on before the servos.
- No fuse and no reverse-polarity protection in the first build; use a polarity-marked battery holder and insert the cells carefully.
- PB0 and PB2 are taken by I2C, which is why the axes sit on PB3 and PB4.

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Poll reply (node to dispatcher), 3 bytes: `status`, `X`, `Y` (each axis scaled to 8 bits).
- Status byte bits: ready, busy, error.
- Write commands: none. Decided for the first demo: any write only sets the ERROR status bit (bit 2) until the next poll has reported it.
- Status byte bits: bit 0 READY (set after the first conversion of both axes), bit 1 BUSY, bit 2 ERROR.
- Address: EEPROM byte 0, demo address 0x10. Firmware: `nodes/` (`joystick_node`). Reading: 4 samples per axis, VCC reference, 8 MHz clock required.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x 2-axis analog joystick module (two potentiometers, about 10k each)
- 1x 100 nF ceramic capacitor
- 1x 3-cell battery holder (polarity marked, 3 AA recommended, 3 AAA possible) with 3 cells, the node pack shared by all nodes and the dispatcher (holder, switch and lead options: power.md)
- 1x single-pole switch for the node pack, in the positive line
- Bus pull-ups: 2x 4.7k to the node rail, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering. The whole system runs from batteries (no USB power); the dispatcher is on the node rail, so the I2C levels match. What is still to be checked against the datasheets is the serial link level handling and the minimum supply voltage (see power.md, open points). The power figures in power.md are assumptions, nothing is measured.
