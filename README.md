# Starfish (code name, outcome still open)

## Idea
One USB connection to a PC controls several ATtiny85 units through a dispatcher.

## Architecture (first outline)
- PC <-> USB-serial chip (CP2102 or FT232) <-> ATmega168 (dispatcher)
- ATmega168 is the I2C dispatcher (hardware TWI) and reads commands from its hardware UART.
- Each ATtiny85 is an I2C node via USI, with its own address.
- Bus: power, ground, SDA, SCL, pull-up resistors. Roughly 8 to 16 units.

## Power and schematics
- Power: see [power.md](power.md). Nodes on one 3 AAA pack, servos on a separate 4 AAA pack, dispatcher from USB at 5 V, I2C pull-ups to the node rail, grounds joined, one switch per pack. All decided for the first build, none tested.
- Schematics: see [schematics/](schematics/) for the servo, joystick and LED node wiring (untested).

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
- Servo current budget: stall current of the chosen servo against what the 4 AAA pack can deliver. Needs a servo model (rest of the power setup is in power.md).
- LED node poll reply layout (only the status byte is fixed).
- Joystick node write commands (none defined yet).
- Rust firmware for the ATmega168 too, or C/assembly?
- Final purpose of the project.

## Notes
- ATmega168 was the intended dispatcher.
- Nothing here is tested; needs real hardware.
- Existing repo avr-attiny85-rust is the natural base for node firmware.
