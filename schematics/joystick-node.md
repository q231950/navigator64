# Joystick node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed.

## What it does
Reads a 2-axis analog joystick (two potentiometers). The node samples X and Y continuously with the 10-bit ADC, scales each to 8 bits, and keeps the latest values ready for the dispatcher to poll. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +5V (VCC) ----+---- 100 nF ---+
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

Joystick (two potentiometers):

```
  +5V ----+---------------+
          |               |
       [ X pot ]       [ Y pot ]
          |--- wiper -> pin 2 (PB3)      |--- wiper -> pin 3 (PB4)
          |               |
  GND ----+---------------+
```

Outer legs of each pot go to VCC and GND; the wipers go to the ADC pins.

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
| 2 | PB3 / ADC3 | Joystick X wiper |
| 3 | PB4 / ADC2 | Joystick Y wiper |
| 4 | GND | Ground |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | Unused |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | +5 V supply |

## Power notes
- Powered at 5 V (assumed). The joystick pots are fed from the same VCC, so the ADC reference (VCC) tracks the pot supply and readings stay ratiometric.
- A typical joystick pot is about 10k; two of them draw roughly 1 mA in total at 5 V.
- 100 nF ceramic capacitor between pins 8 and 4, close to the chip.
- Common ground with the bus.
- PB0 and PB2 are taken by I2C, which is why the axes sit on PB3 and PB4.

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Poll reply (node to dispatcher), 3 bytes: `status`, `X`, `Y` (each axis scaled to 8 bits).
- Status byte bits: ready, busy, error.
- Write commands: the plan defines none for this node type.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x 2-axis analog joystick module (two potentiometers, about 10k each)
- 1x 100 nF ceramic capacitor
- Bus pull-ups: 2x 4.7k, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering.
