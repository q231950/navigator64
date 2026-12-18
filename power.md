# Starfish power setup

Status: UNTESTED. This is a design decision only. Nothing in this document has
been built, measured or tested. All currents, capacities and voltage-drop
figures below are assumptions from typical datasheet and hobby values, not
measurements. The schematics in `schematics/` follow this setup and are equally
untested.

Goal: the whole system runs from batteries and is independent of USB power. USB
is only an optional data link to a PC. With the USB cable unplugged, everything
still runs (the dispatcher keeps polling and moving servos with its last
program; only the PC cannot see or command it).

## Decisions

- Two battery packs, nothing else supplies power:
  - Node pack: 3 cells in series. Powers all ATtiny85 nodes (servo, joystick
    and LED nodes, including the joystick and its pots), the ATmega168
    dispatcher and the I2C pull-ups.
  - Servo pack: 4 cells in series. Powers only the servo V+ wires.
- Cell size: recommended AA for both packs (3 AA node pack, 4 AA servo pack,
  7 cells in total, one cell type to buy and charge). AAA is a possible
  smaller and lighter alternative for the node pack, and workable for the servo
  pack in the two-servo demo; see "Servo current budget" below. The voltages are
  the same for AA and AAA, only capacity and internal resistance differ.
- Cell chemistry: NiMH rechargeable is preferred, mainly for the servo pack
  (see voltages below). Alkaline works, with the caveats listed.
- Voltages (per cell about 1.2 V NiMH nominal, up to about 1.4 V fresh off the
  charger, about 1.5 V alkaline nominal, up to about 1.6 V fresh):
  - Node pack, 3 cells: about 3.6 V NiMH (up to about 4.2 V charged), about
    4.5 V alkaline (up to about 4.8 V fresh).
  - Servo pack, 4 cells: about 4.8 V NiMH (up to about 5.6 V charged), about
    6 V alkaline (up to about 6.4 V fresh). NiMH sits inside the usual 4.8 to
    6 V micro servo range; fresh alkaline is slightly above it, which is one
    reason to prefer NiMH here.
- Dispatcher: the dispatcher (ATmega168) runs from the node pack (about 3.6 to
  4.8 V), not from USB. At 8 MHz this is within the part's rated range (the
  standard parts are specified for 8 MHz from 2.7 V up; to be confirmed in the
  datasheet speed-grade table). The dispatcher, nodes and I2C pull-ups are now
  all on the same rail, so the earlier 5 V versus node-level mismatch on the
  I2C lines is gone.
- USB-serial link (optional, data only): the USB-serial adapter must not feed
  power into the battery rails, and the batteries must not feed it.
  - Join only GND between the adapter and the node pack ground.
  - Do not connect the adapter's 5 V, VBUS, 3V3 or VCC pin to anything. The
    adapter is powered by the USB cable alone.
  - Use an adapter with 3.3 V logic levels (many CP2102 and FT232 boards have
    a 3.3 V/5 V selection jumper or pin; the specific board is not chosen, and
    the logic level setting must be checked on the board that is bought).
  - Adapter TX to dispatcher RX (PD0): a 10k series resistor. An adapter high
    of 3.3 V is above the dispatcher's input-high threshold, but while the node
    pack is switched off the 3.3 V would otherwise push current into the
    unpowered dispatcher through its pin protection diode (back-powering). The
    10k limits that to a fraction of a mA. It is still not a clean isolation,
    see open points.
  - Dispatcher TX (PD1) to adapter RX: the dispatcher's high level is the node
    rail (up to about 4.8 V), more than a 3.3 V adapter input may accept. Use a
    divider, for example 1k in series and 2.2k to GND, which gives about 3.1 V
    from 4.5 V and about 2.5 V from 3.6 V (loaded only by the adapter input).
    Resistor values are a proposal; if the adapter inputs are rated 5 V
    tolerant the divider is not needed. Verify against the adapter datasheet.
  - No DTR/RTS/CTS connection: no auto-reset, flow control stays off.
- I2C: the pull-ups go to the node rail, fitted once per bus.
- Ground: the node pack, the servo pack and (when connected) the USB-serial
  adapter share a common ground. Only the grounds are joined, the positive
  rails stay separate. The ground join between the two packs is permanent;
  the USB-serial ground is only present while the adapter is plugged in.
  Join the two pack grounds at one point close to the battery holders, so the
  servo return current does not run through the node and bus wiring.
- Switches: two single-pole switches, one per pack (node pack, servo pack).
  - Each switch goes in the positive line of its own pack only. A switch must
    never be put in a ground line.
  - The packs can be switched independently, for example servos off while the
    nodes stay on.
  - Switch on order: nodes before servos.
- Programming (ISP): the target is powered from its own battery pack while
  programming. Do not let an ISP programmer feed its own supply onto a battery
  rail while the pack is on: only one source may drive a rail. Whether the
  programmer in use only senses or also supplies the target voltage is not
  checked here.
- Protection: simple for the first build. No fuse and no reverse-polarity
  diode or MOSFET on either pack. Rely on battery holders with clear polarity
  marking and careful insertion of the cells.

## Reasoning

- 2 cells were rejected. They give about 3 V (fresh alkaline) or about 2.4 V
  (NiMH). That is below the 2.7 V minimum of the standard (non-V) ATtiny85 and
  ATmega168, and unreliable for USI I2C and the ADC. It is also too weak for
  most hobby servos.
- 3 cells are about as low as is comfortable. A cell is nearly empty at
  about 0.9 to 1.0 V, so a worn-out pack is about 2.7 to 3.0 V, right at the
  chip minimum. Treat the node pack as empty at about 1.0 V per cell and
  recharge or replace before that. The brown-out fuse is not set by
  anything in this repo (see open points).
- The servos get their own pack because their current spikes can pull the
  supply down and reset the microcontrollers.
- The dispatcher now shares the node pack, not the servo pack, for the same
  reason, and because its UART and I2C levels then match the nodes.
- The joystick must share the node supply, not the servo pack. The ADC
  measures against the node's own VCC, and the wiper voltage must never exceed
  that VCC.
- I2C lines are open drain and are only pulled low, so the pull-ups alone set
  the high level. With dispatcher, nodes and pull-ups on one rail no line
  can go above any chip's VCC.
- The serial link is the only place where two supplies meet (PC side 3.3 V or
  5 V from USB, battery side 3.6 to 4.8 V), hence the explicit rules above.
- Input-high thresholds (as recalled from the datasheets, to verify): the AVR
  inputs need about 0.6 x VCC, so about 2.2 V at 3.6 V and about 2.9 V at
  4.8 V. A 3.3 V adapter TX is enough over the whole range, but only just
  at a fresh-alkaline 4.8 V (2.9 V against 3.3 V). That is why the
  dispatcher RX side is a point to check.
- Protection options discussed for after the first build:
  - A resettable fuse on the servo pack, because it can deliver the
    largest short-circuit current.
  - A series diode or a P-MOSFET on the node pack for reverse-polarity
    protection.

## Node pack load (assumed)

Assumed typical figures, not measured:

| Consumer | Assumed current |
|----------|-----------------|
| Dispatcher ATmega168, 8 MHz, about 4 V | about 3 to 6 mA |
| 3 ATtiny85 nodes, 8 MHz, about 4 V | about 3 to 5 mA each |
| Joystick pots (2 x 10k) | about 0.7 to 0.9 mA |
| LED node LED (330 ohm) | about 5 to 8 mA |
| Pull-ups (4.7k, bus low) | about 1 mA while a line is low |

The sum for the demo (dispatcher, joystick node, two servo nodes, optionally an
LED node) is roughly 25 to 40 mA. A 3 cell AA pack (about 2000 mAh NiMH
assumed) would run about 50 hours at that load, a 3 cell AAA pack (about
800 mAh NiMH assumed) about 20 hours. Either is fine; AA is just the same
cell as the servo pack.

## Servo current budget (micro servos, assumed, nothing measured)

Servo type: micro servos of the SG90 / 9 g class, 4.8 to 6 V. Assumed per servo:

| State | Assumed current at 4.8 to 6 V |
|-------|-------------------------------|
| Idle, holding, no load | about 5 to 10 mA |
| Moving, light load | about 100 to 250 mA |
| Stall (blocked or at an end stop pushing) | about 600 to 750 mA |

These are typical catalogue and hobby numbers. The real parts differ, cheap
clones in particular, and the real stall current has to be measured.

Demo (2 servos, steered by the joystick):

- Typical: both servos move at the same time while the stick is moved, so about
  2 x 100 to 250 mA, that is about 200 to 500 mA. With the stick at rest both
  just hold, about 10 to 20 mA in total. The firmware moves the angle at most
  16 per frame (about 0.33 s for the full travel), so a movement is short.
- Peak: about 2 x 600 to 750 mA, that is about 1.2 to 1.5 A, if both servos
  stall at once (for example blocked by the mechanics). Short start-up peaks
  of a moving servo are lower than this. Stalling should be avoided
  mechanically; it also heats and wears the servo.
- Does 4 AAA suffice? For the 2-servo demo, probably yes for typical use, and
  marginally at stall. NiMH AAA cells (low internal resistance, assumed
  roughly 0.05 to 0.1 ohm each) would sag by roughly 0.3 to 0.5 V at 1.2 to
  1.5 A. Alkaline AAA cells have a higher internal resistance (assumed
  roughly 0.2 to 0.4 ohm each when fresh, more when worn), so the same stall
  could drop the pack by a volt or more. The servo pack is separate from the
  node pack, so a sag there should not reset the nodes, but servo
  torque and position suffer.
- Capacity: with the assumed duty (servos moving about a quarter of the time,
  about 0.1 A average for two servos) a 4 AAA NiMH pack (about 800 mAh
  assumed) lasts roughly 8 hours, a 4 AA NiMH pack (about 2000 mAh assumed)
  roughly 20 hours. Alkaline lasts a similar time at low current but loses more
  capacity at high pulse currents.
- Recommendation: 4 AA for the servo pack. It gives about 2.5 times the
  capacity, lower internal resistance (so less sag at peaks), and leaves room
  for more servos. 4 AAA is acceptable for the 2-servo demo.
- More servos: the budget scales linearly. The typical current is about
  150 mA per moving servo, so 4 servos moving at once is already about 0.6 A
  and the stall peak is about 3 A, which is more than the simple holders, thin
  holder leads and a cheap switch should be asked to carry. Beyond 2 to 3
  servos moving at once, plan for a bigger pack or a regulated supply, thicker
  wiring and a fuse. Not designed here.
- The 100 uF capacitor on the servo supply (schematics/servo-node.md) is
  recommended, not optional, for the first build.

## LED node resistor

The 330 ohm series resistor still works at 3.6 to 4.5 V. For a standard LED
with a forward voltage of about 2 V:

- 3.6 V: (3.6 - 2) / 330 = about 4.8 mA
- 4.5 V: (4.5 - 2) / 330 = about 7.6 mA

So roughly 5 to 8 mA, which is fine for a standard LED (dimmer than at 5 V).
The real current depends on the LED's actual forward voltage.

## Shopping list: battery holders and cells

No specific vendor parts are chosen; the items below are described by type
only. Check the dimensions and polarity marking on the part that is bought.

| Item | Qty | Notes |
|------|-----|-------|
| Battery holder, 3 x AA, series | 1 | Node pack. Single in-line row or other shape, all cells in series. |
| Battery holder, 4 x AA, series | 1 | Servo pack. All cells in series (not a 2 x 2 parallel/series mix). |
| AA cells | 7 | 3 for the node pack, 4 for the servo pack. NiMH preferred. |
| Single-pole switch | 2 | One per pack, only if the holders have none built in. |
| NiMH charger | 1 | Only if NiMH is used and none is available. |

Holder options, same for both packs:

- Preferred: holders with a built-in on/off switch and wire leads. Check with a
  multimeter which lead the switch breaks: it must be the positive (red) lead.
  A holder whose switch is in the negative lead must not be used as is, because
  a switch must never be put in a ground line. If in doubt, use a holder
  without a switch and add a separate switch in the positive lead.
- Wire leads (bare ends) are the simplest for the breadboard and the soldered
  first build. A keyed 2-pin connector (JST style, or any polarised connector
  rated for at least about 2 A) on each pack is optional. If one is added, it
  must be keyed so it cannot be plugged in reversed; "JST" names several
  incompatible families, so pick one and use the matching pair on both sides.
  The servo pack carries the stall peaks, so check the connector's current
  rating there.
- Polarity marking: choose holders with + and - clearly printed or moulded
  next to each cell position, and with a red (+) and black (-) lead. There is
  no reverse-polarity protection in the first build, so this marking and
  careful insertion are the only protection. Mark each pack (for example
  "NODE" and "SERVO") so the two are not swapped.
- Holder quality: spring contacts add resistance. Prefer holders with solid
  contacts for the servo pack, because of the 1 A or more peaks. Typical holder
  leads are thin; they are likely fine for short peaks of the 2-servo demo,
  but check them, and shorten them where possible.
- Cell total: 7 AA cells (3 + 4). Use cells of one type, brand and charge
  state within a pack; do not mix NiMH and alkaline in one pack.
- If AAA is chosen instead: 1 x 3 AAA holder, 1 x 4 AAA holder, 7 AAA cells,
  same switch, lead and connector rules. Nothing else in the design changes.
- Not needed: a USB power cable for the system. The USB-serial adapter
  (optional, 3.3 V logic, see Decisions) is powered by the PC, and needs 10k, 1k
  and 2.2k resistors for the level handling.

## Open points

- Confirm voltage levels against the datasheets before building:
  - The dispatcher's input-high threshold (about 0.6 x VCC) against the
    adapter's 3.3 V TX at the dispatcher's real VCC range. Also the chosen
    adapter's input-high threshold and 5 V tolerance, to decide whether the
    TX divider is needed and which values.
  - The ATtiny85 and ATmega168 pin voltage limit: no pin above VCC + 0.5 V.
  - The ATmega168 and ATtiny85 speed grade at 8 MHz against the lowest supply
    voltage (2.7 V assumed from the datasheet).
- Back-powering through the RX line: with the node pack switched off and the
  adapter plugged in, a little current can still flow into the dispatcher
  through its RX pin. The 10k series resistor limits it; check whether it is
  low enough that the dispatcher stays off. Alternative: unplug the adapter, or
  buffer the line with a transistor or a level shifter.
- Brown-out detection: the ATmega168 and ATtiny85 fuses are not set for
  brown-out in this repo. With a low or sagging node pack, the chips may run
  in an undefined way below the minimum voltage. Consider enabling BOD at
  about 2.7 V. Not decided, fuses untouched.
- Servo model and real current: measure the actual idle, moving and stall
  current of the servos that are used. The budget above is an assumption.
- Servo signal level: the node drives the signal at 3.6 to 4.8 V while the
  servo runs at 4.8 to 6.4 V. Check that the servo accepts that signal level
  (the usual threshold is about 2 to 3 V, not verified here).
- Servo signal with the servo pack off: the servo signal pin still receives
  PWM from the node. Verify that a servo node and the servo are prepared for
  this.
- ISP programmer: confirm whether it supplies power to the target, and how it
  is connected while the pack is on.
- The firmware runs at 8 MHz internal and needs no change for this power plan.
  The dispatcher's behaviour at 3.6 to 4.8 V on real hardware is unverified.
