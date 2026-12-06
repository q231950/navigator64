# LED node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed.

## What it does
Lights an LED, off or on, as commanded by the dispatcher. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +5V (VCC) ----+---- 100 nF ---+
         PB5 / RESET --|          |                   |               |
                       |          |                                   |
                  PB3  | 2      7 |---- SCL  (PB2) ---> bus SCL       |
              (unused) |          |                                   |
                  PB4  | 3      6 |---- PB1 ---[330R]---|>|--- GND   |
              (unused) |          |            resistor   LED         |
                  GND  | 4      5 |---- SDA  (PB0) ---> bus SDA       |
                       +----------+                                   |
                           |                                          |
                           +----------------- GND -------------------+
```

The LED anode faces the resistor, the cathode goes to GND (pin pulled high = LED on).

Bus (pull-ups fitted ONCE per bus, not per node):

```
  +5V ---[4.7k]---+--- SDA
  +5V ---[4.7k]---|---+--- SCL
                  |   |
         to every node (pin 5 = SDA, pin 7 = SCL)
```

## Pin table

| Pin | Name | Use |
|-----|------|-----|
| 1 | PB5 / RESET | Left free, used for programming |
| 2 | PB3 | Unused |
| 3 | PB4 | Unused |
| 4 | GND | Ground |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | LED via series resistor |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | +5 V supply |

## Power notes
- Assumption: 5 V supply and a standard LED (forward voltage about 2 V, about 10 mA). R = (5 - 2) / 0.010 = 300 ohm; use 330 ohm, giving about 9 mA. Recalculate for a different supply or LED.
- Keep the LED current well below the ATtiny85 pin limit (40 mA absolute maximum per pin).
- 100 nF ceramic capacitor between pins 8 and 4, close to the chip.
- Common ground with the bus.

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Write (dispatcher to node): command byte + payload. `0x01 SET` + 1 value byte (LED off/on).
- Poll reply: NOT DEFINED in the plan yet (open). The plan only fixes that every reply starts with a status byte (bits: ready, busy, error). Further bytes are still open.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x standard LED (red/green, about 2 V)
- 1x 330 ohm resistor (for 5 V, see power notes)
- 1x 100 nF ceramic capacitor
- Bus pull-ups: 2x 4.7k, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering.
