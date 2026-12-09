# Servo node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed. Power follows power.md (3 AAA node pack, separate 4 AAA servo pack).

## What it does
Moves a hobby servo. The dispatcher (ATmega168) writes an angle over I2C; the node drives the servo signal from a timer PWM pin. Servo nodes A and B run identical firmware; only the EEPROM image (I2C address) differs. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +3AAA (VCC) ---+------ 100 nF ---+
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

Node supply (3 AAA pack, switch in the positive line only):

```
  3 AAA pack (+) ---/ switch ---+--- +3AAA rail (3.6 to 4.5 V) ---> pin 8 (VCC)
                                |
  3 AAA pack (-) ---------------+--- GND (common ground) ---------> pin 4
```

Servo connector, servo supply and shared ground:

```
  4 AAA pack (+) ---/ switch ---+--- +4AAA (4.8 to 6 V) ---> servo red wire (V+)
                                |
                             [100 uF, optional]
                                |
  4 AAA pack (-) ---------------+--- GND ---+---> servo brown/black wire
                                            |
  servo signal <------------- ATtiny85 pin 6 (PB1)
                                            |
                                            +---> ATtiny85 pin 4, 3 AAA pack (-),
                                                  USB ground and bus GND (common ground)
```

The ATtiny85 itself is on the 3 AAA rail, not on the servo pack. Only the servo V+ comes from the 4 AAA pack. Each pack has its own switch, in its positive line.

Bus (shared by all nodes, pull-ups fitted ONCE per bus, not per node, to the 3 AAA rail, not 5 V):

```
  +3AAA ---[4.7k]---+--- SDA
  +3AAA ---[4.7k]---|---+--- SCL
                    |   |
         to every node (pin 5 = SDA, pin 7 = SCL)
```

## Pin table

| Pin | Name | Use |
|-----|------|-----|
| 1 | PB5 / RESET | Left free, used for programming |
| 2 | PB3 | Unused |
| 3 | PB4 | Unused |
| 4 | GND | Ground, common with servo pack, 3 AAA pack, USB and bus |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | Servo signal (timer PWM output) |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | Node supply, 3 AAA pack (3.6 to 4.5 V) |

## Power notes
- Two packs: the ATtiny85 runs from the 3 AAA node pack (about 3.6 V NiMH to about 4.5 V fresh alkaline). The servo runs from the separate 4 AAA pack (about 4.8 V NiMH to about 6 V fresh alkaline), so servo current spikes do not pull down the chip supply.
- Each pack has its own single-pole switch in its positive line. Never switch a ground line. Switch the nodes on before the servos.
- Do not power the servo from the ATtiny85 pin or from the bus; servo current peaks far exceed what the chip or thin bus wires should carry.
- Ground must be common between the servo pack, the 3 AAA pack, USB and the bus, or the signal has no reference. Only the grounds are joined; the positive rails stay separate.
- 100 nF ceramic capacitor between pins 8 and 4, as close to the chip as possible. Consider a bulk capacitor (e.g. 100 uF) across the servo supply.
- The servo signal comes from PB1 at the node supply level (3.6 to 4.5 V). Whether the servo accepts that level is to be checked once a servo model is chosen.
- With the servo pack switched off, PB1 still outputs PWM into the servo signal line. Open point in power.md; not resolved here.
- Servo current budget (stall current vs. 4 AAA cells) is OPEN; no servo model is chosen yet.
- No fuse and no reverse-polarity protection in the first build; use polarity-marked battery holders and insert the cells carefully.

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Write (dispatcher to node): command byte + payload. `0x01 SET` + 1 value byte (angle 0-255).
- Poll reply (node to dispatcher), 2 bytes: `status`, `current angle` (0-255).
- Status byte bits: bit 0 READY, bit 1 BUSY (still moving), bit 2 ERROR (last write not understood, cleared by the next poll).
- Demo addresses: servo node 1 0x20, servo node 2 0x21 (EEPROM byte 0). Firmware: `avr-attiny85-rust` (`servo_node`).
- Pulse: Timer1, PB1 driven from its interrupts; angle 0 is 1.0 ms, angle 255 is 1.99 ms, frame 20.48 ms. The angle follows the target at most 16 per frame. 8 MHz clock required.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x hobby servo (standard 3-wire, model not chosen yet)
- 1x 4 AAA battery holder (polarity marked) with 4 cells, for the servos
- 1x single-pole switch for the 4 AAA pack, in the positive line
- 1x 3 AAA battery holder (polarity marked) with 3 cells, shared by all nodes
- 1x single-pole switch for the 3 AAA pack, in the positive line
- 1x 100 nF ceramic capacitor
- Optional 1x 100 uF electrolytic capacitor on the servo supply
- Bus pull-ups: 2x 4.7k to the 3 AAA rail, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering. The voltage levels between the node-supply pull-ups and the 5 V dispatcher are still to be checked against the datasheets (see power.md, open points).
