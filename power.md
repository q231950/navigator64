# Starfish power setup

Status: this is a design decision only. Nothing in this document has been
built, measured or tested.

## Decision

- Microcontrollers: the dispatcher (ATmega168) and all nodes (ATtiny85 servo,
  joystick and LED nodes), including the joystick itself, run from one pack of
  3 AAA cells.
  - About 4.5 V with fresh alkaline cells.
  - About 3.6 V with NiMH cells.
- Servos: a separate pack of 4 AAA cells.
  - About 6 V with fresh alkaline cells.
  - About 4.8 V with NiMH cells, which is within the usual 4.8 to 6 V servo
    range.
- Ground: the two packs share a common ground. Only the grounds are joined;
  the positive rails stay separate.

## Reasoning

- 2 AAA cells were rejected. They give about 3 V (fresh alkaline) or about
  2.4 V (NiMH). That is below the 2.7 V minimum of the standard (non-V)
  ATtiny85 and ATmega168, and unreliable for USI I2C and the ADC. It is also
  too weak for most hobby servos.
- The servos get their own pack because their current spikes can pull the
  supply down and reset the microcontrollers.
- The joystick must share the microcontroller supply, not the servo pack. The
  ADC measures against the node's own VCC, and the wiper voltage must never
  exceed that VCC.

## LED node resistor

The 330 ohm series resistor still works at 3.6 to 4.5 V. For a standard LED
with a forward voltage of about 2 V:

- 3.6 V: (3.6 - 2) / 330 = about 4.8 mA
- 4.5 V: (4.5 - 2) / 330 = about 7.6 mA

So roughly 5 to 8 mA, which is fine for a standard LED (dimmer than at 5 V).
The real current depends on the LED's actual forward voltage.

## Schematics need review

The schematics in `schematics/` currently assume 5 V. They still need to be
reviewed against this battery setup (supply voltages, I2C pull-ups, servo
supply, joystick reference, and the LED node).

## Open points

- Dispatcher supply: is it powered from the 3 AAA pack or from USB? If USB is
  connected at the same time as the pack, how are the two sources kept apart?
  Level matching with the USB-serial chip is also open (the chip's logic level
  versus the dispatcher's 3.6 to 4.5 V).
- Reverse-polarity protection and fuse protection for both packs.
- Battery holders and the power switch (one switch or two, and how the common
  ground is handled).
- Servo current budget: find the stall current of the chosen servos and check
  that 4 AAA cells can deliver it.
