# Servo node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed.

## What it does
Moves a hobby servo. The dispatcher (ATmega168) writes an angle over I2C; the node drives the servo signal from a timer PWM pin. Servo nodes A and B run identical firmware; only the EEPROM image (I2C address) differs. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +5V (VCC) ----+------ 100 nF ---+
         PB5 / RESET --|          |                   |                 |
                       |          |                                     |
                  PB3  | 2      7 |---- SCL  (PB2) ---> bus SCL         |
              (unused) |          |                                     |
                  PB4  | 3      6 |---- servo signal (PB1) ---> servo   |
              (unused) |          |      (orange/yellow wire)           |
                  GND  | 4      5 |---- SDA  (PB0) ---> bus SDA         |
                       +----------+                                     |
                           |                                            |
                           +---------------- GND ---------------------- +
```

Pin 1 is at the notch end, top left. Pin numbers run counter-clockwise: 1-4 down the left side, 5-8 up the right side.

Servo connector and shared ground:

```
  Servo supply (+5 V, own regulator/BEC)
        |
        +------------------> servo red wire   (V+)
        |
  servo signal <------------- ATtiny85 pin 6 (PB1)
        |
  GND ---+------------------> servo brown/black wire
        |
        +------------------> ATtiny85 pin 4 and bus GND (common ground)
```

Bus (shared by all nodes, pull-ups fitted ONCE per bus, not per node):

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
| 4 | GND | Ground, common with servo supply and bus |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | Servo signal (timer PWM output) |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | +5 V logic supply |

## Power notes
- The servo has its own supply. Do not power it from the ATtiny85 pin or from the bus; servo current peaks far exceed what the chip or thin bus wires should carry.
- Ground must be common between the servo supply, the node and the bus, or the signal has no reference.
- 100 nF ceramic capacitor between pins 8 and 4, as close to the chip as possible. Consider a bulk capacitor (e.g. 100 uF) across the servo supply.
- The power budget with several servos is an OPEN question in the plan; the supply size is not decided here.
- Logic level assumed 5 V (servo signal and bus).

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Write (dispatcher to node): command byte + payload. `0x01 SET` + 1 value byte (angle 0-255).
- Poll reply (node to dispatcher), 2 bytes: `status`, `current angle` (0-255).
- Status byte bits: ready, busy, error.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x hobby servo (standard 3-wire)
- 1x separate servo supply, 5 V (size TBD, see power notes)
- 1x 100 nF ceramic capacitor
- Optional 1x 100 uF electrolytic capacitor on the servo supply
- Bus pull-ups: 2x 4.7k, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering.
