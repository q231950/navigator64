# Servo node (ATtiny85)

Status: UNTESTED. This wiring was drawn from the plan in README.md and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed. Power follows power.md (node pack of 3 cells, separate servo pack of 4 cells).

## What it does
Moves a hobby servo. The dispatcher (ATmega168) writes an angle over I2C; the node drives the servo signal from a timer PWM pin. Servo nodes A and B run identical firmware; only the EEPROM image (I2C address) differs. A node with blank EEPROM (0xFF) or an invalid address stays silent on the bus.

## Pinout and wiring

```
                 ATtiny85 (8-pin DIP, top view)
                       +----\/----+
  (free, programming)  | 1      8 |---- +NODE (VCC) ---+------ 100 nF ---+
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

Node supply (node pack, switch in the positive line only):

```
  node pack (+) ---/ switch ---+--- +NODE rail (3.6 to 4.5 V) ---> pin 8 (VCC)
                                |
  node pack (-) ---------------+--- GND (common ground) ---------> pin 4
```

Servo connector, servo supply and shared ground:

```
  servo pack (+) ---/ switch ---+--- +SERVO (4.8 to 6 V) ---> servo red wire (V+)
                                |
                             [100 uF, optional]
                                |
  servo pack (-) ---------------+--- GND ---+---> servo brown/black wire
                                            |
  servo signal <------------- ATtiny85 pin 6 (PB1)
                                            |
                                            +---> ATtiny85 pin 4, node pack (-),
                                                  dispatcher ground, bus GND and (when plugged in) the USB-serial adapter ground (common ground)
```

The ATtiny85 itself is on the node rail, not on the servo pack. Only the servo V+ comes from the servo pack. Each pack has its own switch, in its positive line.

Bus (shared by all nodes, pull-ups fitted ONCE per bus, not per node, to the node rail, which the dispatcher shares):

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
| 4 | GND | Ground, common with servo pack, node pack, dispatcher and bus |
| 5 | PB0 | I2C SDA (USI) |
| 6 | PB1 | Servo signal (timer PWM output) |
| 7 | PB2 | I2C SCL (USI) |
| 8 | VCC | Node supply, node pack (3.6 to 4.5 V) |

## Power notes
- Two packs: the ATtiny85 runs from the node pack of 3 cells (about 3.6 V NiMH to about 4.5 V alkaline), which also powers the dispatcher. The servo runs from the separate servo pack (4 cells, about 4.8 V NiMH to about 6 V alkaline; NiMH preferred because fresh alkaline reaches about 6.4 V), so servo current spikes do not pull down the chip supply.
- Each pack has its own single-pole switch in its positive line. Never switch a ground line. Switch the nodes on before the servos.
- Do not power the servo from the ATtiny85 pin or from the bus; servo current peaks far exceed what the chip or thin bus wires should carry.
- Ground must be common between the servo pack, the node pack, the dispatcher and the bus, or the signal has no reference. Only the grounds are joined; the positive rails stay separate. Join the two pack grounds at one point near the battery holders, so servo return current does not run through the node and bus wiring. USB provides no power; the optional USB-serial adapter joins ground only, see power.md.
- 100 nF ceramic capacitor between pins 8 and 4, as close to the chip as possible. A bulk capacitor (100 uF) across the servo supply is recommended.
- The servo signal comes from PB1 at the node supply level (3.6 to 4.5 V). Micro servos (SG90 class) usually accept a level like this, but that is not verified; check it on the servo that is used.
- With the servo pack switched off, PB1 still outputs PWM into the servo signal line. Open point in power.md; not resolved here.
- Servo current budget (micro servos, SG90 / 9 g class, assumed, nothing measured): about 5 to 10 mA idle, about 100 to 250 mA moving, about 600 to 750 mA stalled, per servo. Two servos moving: about 200 to 500 mA; both stalled: about 1.2 to 1.5 A peak. The servo pack is recommended as 4 AA cells (4 AAA is acceptable for the 2-servo demo). Details and the unmeasured assumptions: power.md. A 100 uF capacitor across the servo supply is recommended.
- No fuse and no reverse-polarity protection in the first build; use polarity-marked battery holders and insert the cells carefully.

## Messages
- Address: stored in EEPROM, set at flash time. No address byte in messages.
- Write (dispatcher to node): command byte + payload. `0x01 SET` + 1 value byte (angle 0-255).
- Poll reply (node to dispatcher), 2 bytes: `status`, `current angle` (0-255).
- Status byte bits: bit 0 READY, bit 1 BUSY (still moving), bit 2 ERROR (last write not understood, cleared by the next poll).
- Demo addresses: servo node 1 0x20, servo node 2 0x21 (EEPROM byte 0). Firmware: `nodes/` (`servo_node`).
- Pulse: Timer1, PB1 driven from its interrupts; angle 0 is 1.0 ms, angle 255 is 1.99 ms, frame 20.48 ms. The angle follows the target at most 16 per frame. 8 MHz clock required.

## Parts list
- 1x ATtiny85 (DIP-8)
- 1x micro servo (3-wire, SG90 / 9 g class assumed, exact model not chosen)
- 1x 4-cell battery holder (polarity marked, 4 AA recommended, 4 AAA possible) with 4 cells, the servo pack (holder, switch and lead options: power.md)
- 1x single-pole switch for the servo pack, in the positive line
- 1x 3-cell battery holder (polarity marked, 3 AA recommended, 3 AAA possible) with 3 cells, the node pack shared by all nodes and the dispatcher (holder, switch and lead options: power.md)
- 1x single-pole switch for the node pack, in the positive line
- 1x 100 nF ceramic capacitor
- 1x 100 uF electrolytic capacitor on the servo supply (recommended)
- Bus pull-ups: 2x 4.7k to the node rail, once per bus (not on each node)
- 8-pin DIP socket, wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATtiny85 datasheet pin functions as recalled, not verified against the datasheet text or a build. Verify before powering. The whole system runs from batteries (no USB power); the dispatcher is on the node rail, so the I2C levels match. What is still to be checked against the datasheets is the serial link level handling and the minimum supply voltage (see power.md, open points). The power figures in power.md are assumptions, nothing is measured.
