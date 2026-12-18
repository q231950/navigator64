# LED node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed. Power follows power.md (node pack of 3 cells).

## What it does
Lights an LED, off or on, as commanded by the dispatcher. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +NODE (VCC) ---+---- 100 nF ---+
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

Node supply (node pack, switch in the positive line only):

```
  node pack (+) ---/ switch ---+--- +NODE rail (3.6 to 4.5 V) ---> pin 8 (VCC)
                                |
  node pack (-) ---------------+--- GND (common ground) ---------> pin 4
```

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
| 2 | PB3 | Unused |
| 3 | PB4 | Unused |
| 4 | GND | Ground |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | LED via series resistor |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | Node supply, node pack (3.6 to 4.5 V) |

## Power notes
- Supply: the node pack (3 cells), about 3.6 V (NiMH) to about 4.5 V (alkaline, up to about 4.8 V fresh), through the pack's own single-pole switch in the positive line. Never switch the ground line.
- LED resistor, standard LED with forward voltage about 2 V: 330 ohm gives (3.6 - 2) / 330 = about 4.8 mA at 3.6 V and (4.5 - 2) / 330 = about 7.6 mA at 4.5 V. Fine for a standard LED, dimmer than at 5 V. The real current depends on the LED's actual forward voltage; recalculate for a different LED.
- Keep the LED current well below the ATtiny85 pin limit (40 mA absolute maximum per pin).
- 100 nF ceramic capacitor between pins 8 and 4, close to the chip.
- Common ground with the bus, the dispatcher and the servo pack. The system does not depend on USB for power (see power.md); only the optional USB-serial adapter ground joins when it is plugged in.
- Switch the nodes on before the servos.
- No fuse and no reverse-polarity protection in the first build; use a polarity-marked battery holder and insert the cells carefully.

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Write (dispatcher to node): command byte + payload. `0x01 SET` + 1 value byte (LED off/on).
- Poll reply: NOT DEFINED in the plan yet (open). The plan only fixes that every reply starts with a status byte (bits: ready, busy, error). Further bytes are still open.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x standard LED (red/green, about 2 V)
- 1x 330 ohm resistor (about 4.8 mA at 3.6 V, about 7.6 mA at 4.5 V)
- 1x 100 nF ceramic capacitor
- 1x 3-cell battery holder (polarity marked, 3 AA recommended, 3 AAA possible) with 3 cells, the node pack shared by all nodes and the dispatcher (holder, switch and lead options: power.md)
- 1x single-pole switch for the node pack, in the positive line
- Bus pull-ups: 2x 4.7k to the node rail, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering. The whole system runs from batteries (no USB power); the dispatcher is on the node rail, so the I2C levels match. What is still to be checked against the datasheets is the serial link level handling and the minimum supply voltage (see power.md, open points). The power figures in power.md are assumptions, nothing is measured.
