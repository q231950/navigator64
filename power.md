# Starfish power setup

Status: this is a design decision only. Nothing in this document has been
built, measured or tested.

## Decision

- Nodes: all nodes (ATtiny85 servo, joystick and LED nodes), including the
  joystick itself, run from one pack of 3 AAA cells.
  - About 4.5 V with fresh alkaline cells.
  - About 3.6 V with NiMH cells.
- Servos: a separate pack of 4 AAA cells.
  - About 6 V with fresh alkaline cells.
  - About 4.8 V with NiMH cells, which is within the usual 4.8 to 6 V servo
    range.
- Dispatcher: the dispatcher (ATmega168) is powered from USB (5 V), not from
  the 3 AAA pack. See "Decided: dispatcher on USB" below.
- Ground: USB, the 3 AAA pack and the servo pack share a common ground. Only
  the grounds are joined; the positive rails stay separate.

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

## Decided: dispatcher on USB

Status: untested. This is a design decision only.

- The dispatcher runs at 5 V from USB. It matches the logic level of the
  USB-serial chip, so no level shifting is needed on the serial lines.
- The nodes still run from the 3 AAA pack (3.6 to 4.5 V).
- I2C pull-ups go to the pack voltage (the node supply), not to 5 V. The I2C
  lines are open drain and are only pulled low, so the pull-ups alone set the
  high level.
- The grounds of USB, the 3 AAA pack and the servo pack must be joined.
- Because the dispatcher is no longer on the pack, the earlier question of
  keeping USB and the pack apart for the dispatcher no longer applies.

## Decided: simple protection for the first build

Status: untested. This is a design decision only.

- No fuse and no reverse-polarity diode or MOSFET on either pack for now.
  This keeps the first build simple.
- Instead, rely on battery holders with clear polarity marking and careful
  insertion of the cells.
- To be revisited after the first build. The options discussed were:
  - A resettable fuse on the 4 AAA servo pack, because it can deliver the
    largest short-circuit current.
  - A series diode or a P-MOSFET on the 3 AAA pack for reverse-polarity
    protection.

## Decided: one switch per pack

Status: untested. This is a design decision only.

- Two simple single-pole switches: one for the 3 AAA node pack and one for the
  4 AAA servo pack.
- Each switch goes in the positive line of its own pack only.
- The grounds stay permanently joined (USB, 3 AAA pack and servo pack). A
  switch must never be put in a ground line.
- With this, the packs can be switched independently, for example servos off
  while the nodes stay on.
- Battery holders: one 3 AAA holder and one 4 AAA holder, with clear polarity
  marking (see "Decided: simple protection for the first build"). No specific
  parts chosen yet.
- Consequence: with the servo pack off, the servo signal pin still receives PWM
  from the node. Open point: verify that a servo node is prepared for this.
- Switch order: power the nodes before the servos.

## Open points

- Confirm voltage levels against the datasheets before building:
  - The dispatcher's input-high threshold at 5 V versus the node-side high
    level of 3.6 to 4.5 V.
  - The ATtiny85 pin voltage limit: no pin above VCC + 0.5 V.
- Servo current budget: find the stall current of the chosen servos and check
  that 4 AAA cells can deliver it.
