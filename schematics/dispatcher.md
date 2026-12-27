# Dispatcher (ATmega168)

Status: UNTESTED. This wiring was drawn from the plan in README.md, the firmware source in `dispatcher/src/main.rs` and datasheet knowledge. No hardware or emulator was available, so nothing here has been built, simulated or flashed. Power follows power.md (node pack of 3 cells).

## What it does
The I2C dispatcher of the starfish bus. It runs from the node pack, polls the joystick node over hardware TWI every 10 ms, maps the two axes to the two servo nodes and sends them `0x01 SET angle` when a value moved. It also prints status lines to the PC over the hardware UART through an optional USB-serial adapter (data only, no power). The firmware does not read the UART yet, so there are no commands from the PC (see Messages). The clock is the internal 8 MHz oscillator; no crystal.

## Pinout and wiring

```
                  ATmega168 (28-pin DIP, top view)
                         +-----\/-----+
  reset pull-up,  PC6 -- | 1       28 |-- PC5 (SCL) ---> bus SCL
  ISP RESET     RESET    |            |
  UART RX <--- PD0 (RXD) | 2       27 |-- PC4 (SDA) <--> bus SDA
  UART TX ---> PD1 (TXD) | 3       26 |-- PC3  (unused)
                    PD2  | 4       25 |-- PC2  (unused)
                    PD3  | 5       24 |-- PC1  (unused)
                    PD4  | 6       23 |-- PC0  (unused)
  +NODE ----- VCC -------| 7       22 |-- GND ---------- GND
  GND ------- GND -------| 8       21 |-- AREF (open, see notes)
  (free) PB6 / XTAL1 ----| 9       20 |-- AVCC -------- +NODE (direct)
  (free) PB7 / XTAL2 ----| 10      19 |-- PB5 (SCK)  --> ISP SCK
                    PD5  | 11      18 |-- PB4 (MISO) <-- ISP MISO
                    PD6  | 12      17 |-- PB3 (MOSI) --> ISP MOSI
                    PD7  | 13      16 |-- PB2  (unused)
                    PB0  | 14      15 |-- PB1  (unused)
                         +------------+
```

Pin 1 is at the notch end, top left. Pin numbers run counter-clockwise: 1-14 down the left side, 15-28 up the right side. Pins marked unused are not touched by the firmware (they stay inputs, the reset state); leave them unconnected.

Node supply (node pack, switch in the positive line only):

```
  node pack (+) ---/ switch ---+--- +NODE rail (3.6 to 4.5 V) ---> pin 7 (VCC), pin 20 (AVCC)
                                |
  node pack (-) ---------------+--- GND (common ground) ---------> pins 8 and 22
```

Decoupling and AVCC:

```
  +NODE ---+---------------+--- pin 7  (VCC)
           |               |
         100 nF            +--- pin 20 (AVCC)     AVCC is tied straight to VCC
           |                                      (ADC unused, no filter needed)
  GND -----+---------------+--- pin 8, pin 22
```

Fit the 100 nF between pins 7 and 8, close to the chip. A second 100 nF between pins 20 and 22 is cheap and recommended. All three supply pairs must be connected, AVCC included, even though the ADC is not used.

Reset and programming header (ISP, 6-pin, 2x3, seen from the front of the header on the board):

```
  +NODE ---[10k]---+--- pin 1 (PC6 / RESET)
                   |
                   +--- ISP header RESET

       ISP header (2x3)
      +-----+-----+
      | MISO| VCC |      MISO = pin 18 (PB4)     MOSI = pin 17 (PB3)
      | SCK |MOSI |      SCK  = pin 19 (PB5)     RESET = pin 1
      |RESET| GND |      VCC  = +NODE (see notes) GND   = common ground
      +-----+-----+
```

Pin order is the usual AVR 6-pin ISP layout as recalled; check it against the programmer's cable before connecting. No capacitor on RESET and no DTR/RTS connection: no auto-reset from the USB-serial adapter (power.md).

Bus (pull-ups fitted ONCE per bus, not per node, to the node rail). The dispatcher is the natural place to fit them, because it sits on the same rail; if they are already fitted elsewhere on the bus, do not fit them again:

```
  +NODE ---[4.7k]---+--- SDA --- pin 27 (PC4)
  +NODE ---[4.7k]---|---+--- SCL --- pin 28 (PC5)
                    |   |
         to every node (pin 5 = SDA, pin 7 = SCL on the ATtiny85)
```

The ATmega168's own pull-ups on PC4 and PC5 stay off (the firmware uses `new_with_external_pullup`). Both lines are open drain; the high level is set only by the pull-ups.

USB-serial link (optional, data only, level handling as decided in power.md):

```
  USB-serial adapter (CP2102 / FT232, 3.3 V logic)       dispatcher

  TX  ------------------[10k]------------------------>  pin 2  PD0 (RXD)

                          +---[1k]--- from pin 3 PD1 (TXD)
  RX  <-------------------+
                          +---[2.2k]--- GND

  GND ----------------------------------------------->  common ground (GND only)

  5V / VBUS / 3V3 / VCC pin of the adapter: NOT CONNECTED.   DTR / RTS / CTS: NOT CONNECTED.
```

The adapter is powered by the USB cable alone. Only its ground joins the node pack ground, and only while it is plugged in.

## Pin table

| Pin | Name | Use |
|-----|------|-----|
| 1 | PC6 / RESET | 10k pull-up to +NODE, ISP RESET |
| 2 | PD0 / RXD | UART RX from the adapter TX, via 10k (not read by the firmware yet) |
| 3 | PD1 / TXD | UART TX to the adapter RX, via 1k / 2.2k divider |
| 4 to 6 | PD2 to PD4 | Unused |
| 7 | VCC | Node supply, node pack (3.6 to 4.5 V), 100 nF to GND |
| 8 | GND | Ground |
| 9 | PB6 / XTAL1 | Free (internal oscillator in use, no crystal) |
| 10 | PB7 / XTAL2 | Free |
| 11 to 13 | PD5 to PD7 | Unused |
| 14 to 16 | PB0 to PB2 | Unused |
| 17 | PB3 / MOSI | ISP only |
| 18 | PB4 / MISO | ISP only |
| 19 | PB5 / SCK | ISP only |
| 20 | AVCC | Tied to VCC |
| 21 | AREF | Unconnected (ADC unused; a 100 nF to GND is the usual choice if it is ever used) |
| 22 | GND | Ground |
| 23 to 26 | PC0 to PC3 | Unused |
| 27 | PC4 / SDA | I2C SDA (hardware TWI) |
| 28 | PC5 / SCL | I2C SCL (hardware TWI) |

## Power notes
- Supply: the node pack (3 cells), about 3.6 V (NiMH) to about 4.5 V (alkaline, up to about 4.8 V fresh), through the pack's own single-pole switch in the positive line. Never switch the ground line. Not from USB, not from the servo pack (power.md).
- Assumed load about 3 to 6 mA at 8 MHz (power.md, not measured).
- 8 MHz at 3.6 to 4.8 V should be inside the rated range of the standard ATmega168 (2.7 V and up assumed; confirm in the datasheet speed-grade table, power.md open point).
- 100 nF ceramic between pins 7 and 8, close to the chip; AVCC (pin 20) straight to VCC; both GND pins (8, 22) to ground.
- Common ground with the bus, the nodes and the servo pack. The system does not depend on USB for power; only the optional USB-serial adapter ground joins when it is plugged in.
- Switch the nodes (and the dispatcher on the node rail) on before the servos.
- Programming: the dispatcher is powered from its own node pack while programming. Whether the programmer only senses or also supplies the target voltage is not checked (power.md, open points). Until that is known, do not connect the header VCC pin to a powered rail from a programmer that drives its own supply: only one source may drive a rail. PB3 to PB5 are not on the bus, so the bus needs no disconnecting for the dispatcher (it may for the ATtiny85 nodes).
- Watchdog: the firmware starts a 500 ms watchdog. Fuse WDTON must stay unprogrammed, and the high and extended fuses are not to be touched (dispatcher/README.md). Brown-out detection is not set by anything in this repo (power.md, open points).
- No fuse and no reverse-polarity protection in the first build; use a polarity-marked battery holder and insert the cells carefully.

## Clock
- 8 MHz internal RC oscillator, no crystal, PB6 and PB7 stay free. The firmware is built for 8 MHz (`MHz8`): the TWI divisor (100 kHz) and the UART divisor (38400 baud) depend on it.
- The ATmega168 ships with CKDIV8 programmed, so it runs at 1 MHz. Set the low fuse to `0xE2` (CKDIV8 cleared, internal 8 MHz); see dispatcher/README.md.
- 38400 baud at 8 MHz is about 0.2 % off the ideal rate (57600 would be 3.5 % off). The internal RC oscillator adds its own factory tolerance, not checked here. Using a crystal would need a different fuse setting and firmware settings; not planned and not drawn.

## Open points (level handling and the serial link)
- RX side (adapter TX to PD0): the 3.3 V high of the adapter is above the input-high threshold of the dispatcher (about 0.6 x VCC, about 2.9 V at 4.8 V) but with little margin at a fresh-alkaline pack. The 10k series resistor is only there to limit back-powering when the node pack is off and the adapter is plugged in. It is not clean isolation (power.md, open points).
- TX side (PD1 to adapter RX): the 1k and 2.2k divider gives about 3.1 V from 4.5 V and about 2.5 V from 3.6 V. The values are a proposal from power.md. If the adapter's RX input is 5 V tolerant the divider can be dropped; check the adapter's datasheet for input-high threshold and tolerance. The divider also loads PD1 with about 3.2k to ground, which is fine for the pin.
- The specific adapter board is not chosen. The 3.3 V logic setting (jumper or pin) must be checked on the board that is bought.
- Whether the firmware leaves PD0 as a plain input with the internal pull-up off is not checked (it is handed to the HAL's USART). With the 10k series resistor either case should be safe, but this is an assumption.
- The pull-up resistor on RESET (10k) is not mentioned in power.md or in the firmware. It is an assumption from usual practice; the chip's own internal pull-up (tens of kilohms) would also work in a quiet setup.
- The ISP header and its VCC pin: see the programming note above.

## Messages
What the firmware actually does (`dispatcher/src/main.rs`):
- Addressing: 7-bit I2C addresses, no address byte in messages. Joystick node 0x10, servo node 1 (follows X) 0x20, servo node 2 (follows Y) 0x21. They must match the EEPROM images of the nodes.
- Every 10 ms: read 3 bytes from 0x10: `status`, `X`, `Y`. A failed read counts as "no answer", is reported once on the UART, and resets the smoothing.
- Samples are used only when status READY (bit 0) is set and BUSY (bit 1) is clear. ERROR (bit 2) is reported once on the UART.
- Each axis is smoothed, the middle (128, dead zone +-6) is snapped, and `0x01 SET angle` is written to the servo node only if the angle moved by 2 or more (end stops and the middle are always reached exactly).
- After each SET the dispatcher reads 2 bytes back from that servo node (`status`, `current angle`). Not READY or ERROR counts as refused. BUSY is normal.
- Only the joystick is polled every cycle; the servo nodes are read only right after a write. The LED node is not used by this firmware.
- Bus speed 100 kHz, hardware TWI, no timeout in the HAL: the 500 ms watchdog resets the chip if the bus hangs.
- UART to the PC: 38400 baud, 8N1, TX only. Status lines such as `starfish dispatcher up`, `joystick 16: online`, `servo 32: no answer`, `stick 128 131 -> servo 128 128` (addresses in decimal). Nothing is read from the UART, so there are no commands from the PC yet. PD0 is wired for when they are added.

## Parts list
- 1x ATmega168 (DIP-28; an ATmega168P needs `-p m168p` in avrdude and is not checked here)
- 1x 100 nF ceramic capacitor, VCC to GND (pins 7 and 8)
- 1x 100 nF ceramic capacitor, AVCC to GND (pins 20 and 22), recommended
- 1x 10k resistor, RESET to +NODE
- 1x 2x3 pin header for ISP (or a 2x5 header with an adapter, matching the programmer's cable)
- 2x 4.7k resistors, the bus pull-ups to the node rail, once per bus (not on each node)
- 1x 10k resistor, adapter TX to PD0
- 1x 1k and 1x 2.2k resistor, PD1 to adapter RX divider (omit only if the adapter RX is 5 V tolerant, verified)
- 1x USB-serial adapter, CP2102 or FT232, 3.3 V logic, optional; connect TX, RX and GND only
- 1x 3-cell battery holder (polarity marked, 3 AA recommended, 3 AAA possible) with 3 cells, the node pack shared by all nodes and the dispatcher (holder, switch and lead options: power.md)
- 1x single-pole switch for the node pack, in the positive line
- 28-pin DIP socket (narrow, 0.3 inch), wiring/breadboard

## Untested
No hardware or emulator was available. Pin assignment follows the ATmega168 datasheet pin functions as recalled, not verified against the datasheet text or a build. The firmware only builds; it has never run. Verify before powering, in particular the ISP header pin order, the 10k reset pull-up, the TX divider values against the real adapter, and the minimum supply voltage at 8 MHz. The whole system runs from batteries (no USB power); the dispatcher is on the node rail, so the I2C levels match. The power figures in power.md are assumptions, nothing is measured.
