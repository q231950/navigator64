# Starfish power setup

Status: this is a design decision only. Nothing in this document has been
built, measured or tested. The schematics in `schematics/` follow this setup
and are equally untested.

## Decisions

- Nodes: all nodes (ATtiny85 servo, joystick and LED nodes), including the
  joystick itself, run from one pack of 3 AAA cells.
  - About 4.5 V with fresh alkaline cells.
  - About 3.6 V with NiMH cells.
- Servos: a separate pack of 4 AAA cells.
  - About 6 V with fresh alkaline cells.
  - About 4.8 V with NiMH cells, which is within the usual 4.8 to 6 V servo
    range.
- Dispatcher: the dispatcher (ATmega168) runs from USB at 5 V, not from the
  3 AAA pack. The USB-serial chip is at the same level, so no level shifting
  is needed on the serial lines.
- I2C: the pull-ups go to the 3 AAA pack voltage (the node supply), not to
  5 V, and are fitted once per bus.
- Ground: USB, the 3 AAA pack and the servo pack share a common ground,
  permanently joined. Only the grounds are joined; the positive rails stay
  separate.
- Switches: two single-pole switches, one per pack (3 AAA node pack, 4 AAA
  servo pack).
  - Each switch goes in the positive line of its own pack only. A switch must
    never be put in a ground line.
  - The packs can be switched independently, for example servos off while the
    nodes stay on.
  - Switch on order: nodes before servos.
- Protection: simple for the first build. No fuse and no reverse-polarity
  diode or MOSFET on either pack. Rely on battery holders with clear polarity
  marking (one 3 AAA holder, one 4 AAA holder; no specific parts chosen yet)
  and careful insertion of the cells.

## Reasoning

- 2 AAA cells were rejected. They give about 3 V (fresh alkaline) or about
  2.4 V (NiMH). That is below the 2.7 V minimum of the standard (non-V)
  ATtiny85 and ATmega168, and unreliable for USI I2C and the ADC. It is also
  too weak for most hobby servos.
- The servos get their own pack because their current spikes can pull the
  supply down and reset the microcontrollers.
- The joystick must share the node supply, not the servo pack. The ADC
  measures against the node's own VCC, and the wiper voltage must never exceed
  that VCC.
- I2C lines are open drain and are only pulled low, so the pull-ups alone set
  the high level. Pulling them to the node supply keeps the lines from going
  above the nodes' VCC.
- With the dispatcher on USB, the earlier question of keeping USB and the pack
  apart for the dispatcher no longer applies.
- Protection options discussed for after the first build:
  - A resettable fuse on the 4 AAA servo pack, because it can deliver the
    largest short-circuit current.
  - A series diode or a P-MOSFET on the 3 AAA pack for reverse-polarity
    protection.

## LED node resistor

The 330 ohm series resistor still works at 3.6 to 4.5 V. For a standard LED
with a forward voltage of about 2 V:

- 3.6 V: (3.6 - 2) / 330 = about 4.8 mA
- 4.5 V: (4.5 - 2) / 330 = about 7.6 mA

So roughly 5 to 8 mA, which is fine for a standard LED (dimmer than at 5 V).
The real current depends on the LED's actual forward voltage.

## Open points

- Confirm voltage levels against the datasheets before building:
  - The dispatcher's input-high threshold at 5 V versus the node-side high
    level of 3.6 to 4.5 V (this includes the I2C lines, which are pulled up to
    the node supply).
  - The ATtiny85 pin voltage limit: no pin above VCC + 0.5 V.
- Servo current budget: find the stall current of the chosen servos (servo
  model not chosen yet) and check that 4 AAA cells can deliver it.
- Servo signal with the servo pack off: the servo signal pin still receives
  PWM from the node. Verify that a servo node and the servo are prepared for
  this.
