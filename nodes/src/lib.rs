//! Shared pieces of the starfish node firmware (ATtiny85).
//!
//! * `usi_node`: I2C node on the USI peripheral
//! * `eeprom`: reads the node address that was flashed to the EEPROM
//! * `status`: bits of the first byte of every reply
//!
//! The binaries are in `src/bin/`: `joystick_node` and `servo_node`.
//! The old blink example is not part of this crate (it stays in avr-attiny85-rust).

#![no_std]

pub mod eeprom;
pub mod status;
pub mod usi_node;
