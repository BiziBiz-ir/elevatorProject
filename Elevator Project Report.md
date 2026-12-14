# Smart Four-Floor Elevator Control and Monitoring System

Mini project report: VHDL-2008 design and simulation

Designer: Mohammadreza Hassani | Instructors: Dr. Hosseini Manzeh and Dr. Kashi | Student ID: 404521129 | Alireza Bagheri

## 1. Project objective

This project designs and simulates, in VHDL-2008, a control and monitoring system for an elevator serving a four-floor building. The elevator accepts cabin and hall requests, stores them, and chooses its path with the SCAN scheduling algorithm. Besides motion control it includes a door controller, independent timers, a stop counter, an estimated-time-of-arrival (ETA) calculation, emergency and fire modes, and a four-digit seven-segment display. The design is evaluated by simulation only; no motor or real hardware is connected.

## 2. Design approach

- Structural and behavioral styles are combined. A top-level entity, top\_elevator, only instantiates and connects the units with port maps, while the units themselves are behavioral.
- Sequential logic (registers, counters, state machines, timers) is written with clocked processes using if and case statements. All of it uses one main clock and changes state only on the rising edge.
- Timing uses clock-enable pulses from a tick generator, never derived clocks.
- Purely combinational logic (SCAN scheduling, ETA, request counting, display selection, BCD conversion and seven-segment decoding) is kept in separate combinational units.
- All time values are generics, so simulations can be shortened.
- Requests are held internally as floor-indexed vectors, which keeps the scheduling rules simple to express.
- Every unit is built and checked with its own self-checking testbench (using assert) before integration.
- Tools: VHDL-2008 compiled and simulated with the GHDL simulator.

## 3. Unit overview

| Unit | Style | Responsibility |
| --- | --- | --- |
| tick\_gen | Behavioral | One-second enable pulse from the main clock |
| elevator\_pkg | Package | Shared types, default timing constants, helper functions |
| request\_reg | Behavioral | Latches the 10 requests until they are served |
| scan\_scheduler | Combinational | SCAN algorithm: next stop, direction, serve-now decision |
| door\_ctrl | State machine | Door opening, hold time, closing, obstruction handling |
| fire\_mode\_reg | Behavioral | Stores fire mode until fire input is low and CLEAR\_FIRE arrives |
| motion\_ctrl | State machine and counters | Floor register, movement timer, motor outputs, emergency and fire behavior |
| stop\_counter | Behavioral | Counts stops, 0 to 99, saturating |
| eta\_calc | Combinational | Estimated time to the next stop and its valid flag |
| req\_count | Combinational | Number of active requests |
| bin2bcd | Combinational | Binary to BCD conversion |
| display\_mux | Combinational | Chooses the four digits shown according to sel\_view |
| seg7\_dec | Combinational | BCD digit to seven-segment pattern |
| top\_elevator | Structural | Connects all units; drives status LEDs |
| tb\_top\_elevator | Testbench | The 14 required scenarios, checked with assert |

## 4. Step 1: Tick generator (tick\_gen)

Purpose: produce a single-cycle enable pulse once per second from the main clock, so the rest of the design can time movement and door operation without creating new clocks.

Interface: main clock, synchronous active-high reset, an optional enable, and the one-cycle output pulse. A generic sets how many main-clock cycles make one second (default 50 million, for a 50 MHz clock).

Design decisions:

- A free-running counter counts up to the divider value and produces the pulse on wrap-around.
- The pulse is registered, so it is glitch-free and exactly one clock cycle wide.
- In simulation the divider is set to a small number so that one second takes only a few clock cycles.

Verification: a testbench checks that the pulse period equals the divider value exactly and that the pulse is one clock cycle wide. Result: passed.

## 5. Step 2: Shared package (elevator\_pkg)

Purpose: one place for the definitions every other unit relies on, so the units stay consistent.

Contents:

- A floor type limited to 1 through 4, which also prevents the design from ever representing a floor outside the building.
- A four-bit floor-indexed vector type used for all requests. Positions that do not exist (hall-up at floor 4 and hall-down at floor 1) are always zero.
- A direction type with three values: idle, up, down. A seconds type (0 to 9999) is used for all timer, ETA and display values.
- Default timing constants: 2 s between adjacent floors, 5 s door open, 1 s door closing, 50 MHz clock.
- Helper functions: count of set bits (for the active-request count), distance between two floors (for ETA), and saturation at 99.

Design decision: only the top-level entity converts between the specification's three-bit hall ports and the four-bit floor-indexed vectors.

Verification: a testbench asserts the results of every helper function. Result: passed.

## 6. Step 3: Request registers (request\_reg)

Purpose: store the 10 independent requests (4 cabin, 3 hall-up on floors 1 to 3, 3 hall-down on floors 2 to 4) so a short pulse is remembered until the elevator serves it.

Behavior:

- A one-cycle request pulse is latched and stays stored after the button is released.
- When the controller starts serving a floor, the cabin request of that floor is cleared. The hall-up and hall-down requests of that floor are cleared only when the controller says they were answered. All other stored requests are untouched.
- If a request arrives in the same clock cycle in which it is being cleared, it counts as served, because the door is already opening on that floor.
- In fire mode every stored request is erased and new ones are ignored.
- Reset empties all registers.

Verification: the testbench checks reset state, latching and holding, rejection of the non-existent hall requests, selective clearing (cabin only, hall-up, hall-down), clear priority over simultaneous set, and fire-mode erase-and-block. Result: passed.

## 7. Step 4: SCAN scheduler (scan\_scheduler)

Purpose: a purely combinational unit that turns the stored requests, the current floor and the current direction into a decision: stop here now, or which floor to go to next and in which direction.

Inputs: current floor, current direction, and the three stored request vectors (cabin, hall-up, hall-down).

Outputs: a valid flag (false when no request exists), the target floor, the direction toward it, a stop-here flag, and two flags telling the request registers which hall requests of the current floor this stop answers.

SCAN rules implemented:

- Moving up, the elevator stops for cabin requests and hall-up requests on the way. Moving down, it stops for cabin requests and hall-down requests.
- A request for the opposite direction is kept and is served only at the turning point, meaning no request of any kind remains further ahead. For example, a hall-down call on floor 4 is served when the elevator arrives there going up.
- When nothing suitable remains ahead but requests exist behind, the direction reverses. Opposite-direction requests are preserved until that reversal.
- In the idle state, a request on the current floor is answered in place with no extra movement. Otherwise the nearest request is chosen, and when two requests are equally far the upward one has priority.
- The unit is re-evaluated continuously, so a request registered while the elevator is moving is considered immediately.

Design decisions:

- The scheduler does not store the direction itself. The motion controller keeps the direction register and feeds it back, which keeps this unit free of state, as the specification requires for destination selection.
- When the decision is to stop, the next-direction output repeats the current direction; the reversal, if needed, is decided on the next evaluation after the stop has been served.
- The hall request of the opposite direction on the same floor is answered only when the elevator is reversing there, so a waiting passenger is never skipped and never served in the wrong direction.

Verification: the testbench applies 19 combinations and checks every output. Cases include: no request, idle serve-in-place, idle nearest request, idle tie going up, upward and downward passing of opposite-direction calls, turning-point stops, reversal, and late-arriving requests. Result: all passed.

## 8. Step 5: Door controller (door\_ctrl)

Purpose: a state machine that controls the door and its two timers. The motion controller may move the car only while this unit reports the door fully closed.

States: closed, open, closing. An open request moves the door from closed to open and starts the open-hold timer (default 5 s). When the timer ends the door starts closing (default 1 s) and then returns to closed.

Behavior:

- Obstruction sensor: if it is active while the door is closing, the door opens again and the open-hold count restarts from the beginning. While the door is already open, the sensor has no effect, as the specification only defines it for closing.
- Emergency: all state and timers are frozen and continue from the same point when the emergency ends.
- Fire mode at floor 1: a hold-open input opens the door and keeps it open, with the timer parked at its full value, until the input is released; normal timing then resumes.
- A new request for the current floor while the door is open restarts the hold timer; while it is closing, the door re-opens.
- Each stop is signalled by a single one-cycle pulse when the door goes from closed to open. A re-opening caused by the obstruction sensor or a new request belongs to the same stop and gives no pulse, so the stop counter counts every stop exactly once.
- Timing uses the one-second enable pulse. Because events are not aligned to the pulse, the first interval after an event can be shorter than a full second.

Outputs: door closed, open and closing flags; the stop pulse; the seconds left of the open-hold time (shown on the display in view 11); and the seconds left until the door is fully closed, which is the open-hold time left plus the closing time and is used by the ETA calculation.

Verification: the testbench checks reset state, the single-cycle stop pulse, exact open and closing durations in ticks, obstruction re-open with timer restart and no extra stop pulse, obstruction ignored while open, freeze and resume, restart on a new request, and hold-open behavior. Result: all passed.

## 9. Step 6: Fire mode register (fire\_mode\_reg)

Purpose: remember that the building is in fire mode, even after the fire-detection input is released, until a permitted exit.

Behavior:

- A fire-detection input, even a one-cycle pulse, sets the register.
- The register stays set when the input is released.
- It is cleared only when two conditions hold together: the fire-detection input is inactive and the CLEAR\_FIRE command is received.
- A CLEAR\_FIRE command given while the fire input is still active is ignored and is not remembered, so the command must be given again once the input is low. If fire detection and CLEAR\_FIRE arrive in the same cycle, fire mode stays set.
- Priority is reset first, then fire detection, then clear.
- The register output also drives the fire LED and is distributed to the other units: it erases and blocks requests in the request registers, sends the elevator to floor 1 in the motion controller, keeps the door open there, and makes floor 1 the destination in the ETA calculation.

Verification: the testbench checks reset state, that CLEAR\_FIRE alone has no effect, storage of a one-cycle fire pulse, persistence, rejection of an early CLEAR\_FIRE (and that it is not remembered), a valid exit, set priority over a simultaneous clear, and reset. Result: all passed.

## 10. Step 7: Motion controller (motion\_ctrl)

Purpose: the central controller. It owns the floor register, the direction register, the floor-to-floor movement timer and the motor outputs, and it connects the scheduler's decisions to the door and to the request registers.

State machine:

- Idle: the car is stopped with the door closed. Every clock cycle it decides, in priority order: fire mode (go to or open at floor 1), stop at the current floor (clear the served requests and open the door), start moving toward the scheduler's target, or do nothing and set the direction to idle.
- Moving: the motor is on. After the movement time (default 2 s) the floor register changes by one floor and the machine returns to Idle, so every floor is evaluated again, including requests registered during the movement.
- Opening: the open command is held until the door leaves its closed state.
- Door: waits until the door is fully closed again, then returns to Idle.

Safety rules:

- The motors are started only from Idle, which requires the door to be fully closed. Up and down outputs are derived from one direction register, so they can never be active together.
- The floor register is guarded so it can never leave floors 1 to 4.
- Emergency: the motor outputs are forced off immediately, and the state, timer, floor and direction are frozen. Stored requests are kept, and the controller resumes from exactly the same point when the emergency ends.
- Fire mode: the destination becomes floor 1. A car that is moving finishes the current floor-to-floor step, then goes down without stopping at intermediate floors. At floor 1 the door is opened and held until fire mode ends, and the arrival counts as one stop. Emergency still has priority over fire.

Request clearing: when a stop is accepted, the controller sends a one-cycle clear command naming the floor and which hall requests were answered, using the flags from the scheduler.

Outputs for other units: the current floor and direction, the motor outputs, a moving flag, the seconds left until the next floor, and the next-stop information (valid flag and floor; floor 1 in fire mode, and the current floor if there is no stop), which the ETA calculation and display will use.

Verification: because this unit depends on the others, its testbench connects the tick generator, request registers, scheduler, door controller and motion controller together, with shortened times, and runs a continuous safety monitor in parallel. The monitor asserts that the two motor outputs are never active together, that the car never moves while the door is not closed, and that the motors are off during an emergency. Scenarios: reset state; a request on the current floor served with no movement; a cabin request served at the right floor with the request cleared and exactly one stop counted; SCAN ordering with a hall-down call passed on the way up and served after reversing; a request registered while moving, stored and served; emergency during movement (motors off at once, position and timer frozen, requests kept, normal completion afterwards); and fire during movement (requests erased, new ones refused, return to floor 1 without intermediate stops, door held open, one stop counted, normal operation after fire ends). Result: all passed.

## 11. Step 8: Stop counter (stop\_counter)

Purpose: count how many stops the elevator has made, for the display.

Behavior:

- The counter starts at zero after reset.
- It increases by one for each one-cycle pulse received from the door controller, which gives exactly one pulse each time the door goes from closed to open.
- It saturates at 99: after reaching 99 the value stays at 99.

Design decisions:

- Counting is tied to the door-opening pulse rather than to requests, so a stop that answers several requests on one floor is counted once, a re-opening caused by the obstruction sensor is not counted again, and the arrival at floor 1 in fire mode is counted once.
- The output is limited to the range 0 to 99 by its type, so it can never hold an out-of-range value.

Verification: the testbench checks the reset value, one increment per pulse, no change without a pulse, the count after several stops, counting up to 99, holding at 99 after further pulses, and clearing by reset. Result: all passed.

## 12. Step 9: ETA calculation (eta\_calc)

Purpose: a purely combinational unit that computes the approximate time, in seconds, until the elevator reaches its next planned stop, together with a valid flag.

Inputs: current floor and direction, the next-stop floor and its valid flag (supplied by the motion controller, which already substitutes floor 1 in fire mode), whether the car is moving, the seconds left until the adjacent floor, the seconds left until the door is fully closed, and the emergency input. The movement time per floor is a generic.

Formulas:

- Car moving: the car first reaches the adjacent floor in its direction of travel. ETA is the remaining time to that floor plus the floor-to-floor time for each floor from there to the next stop. If the next stop lies behind the car (as in a fire return), the car still finishes its current step first, and the formula accounts for the extra floor.
- Car not moving: ETA is the time until the door is fully closed (open-hold time left plus closing time while the door is open or closing, zero when already closed) plus the floor-to-floor time for each floor to the next stop.
- Invalid: during an emergency, or when there is no valid next stop, the valid flag is off and the ETA is zero.
- A stop pending on the current floor with the door closed gives an ETA of zero with the valid flag on.
- The result is clipped to 9999 seconds, the range of the display.

Design decision: in fire mode at floor 1 with the door held open, floor 1 is the next stop as the specification says, so the ETA shows the door time that is still counted; this follows the specification's rule literally.

Verification: the testbench checks emergency, no destination, idle travel over three floors (also with a different movement-time generic), a stop on the current floor, moving up and down, the fire case with the destination behind the car, door open, door closing, fire at floor 1, and emergency while moving. Result: all passed.

## 13. Step 10: Active-request counter (req\_count)

Purpose: a purely combinational unit that tells the display how many requests are still waiting.

Behavior:

- It adds up the stored cabin requests (floors 1 to 4), hall-up requests (floors 1 to 3) and hall-down requests (floors 2 to 4), giving a value from 0 to 10.
- A request leaves the count as soon as the request registers clear it, which happens when its stop begins.
- Only the ten real request positions are counted. The positions that do not exist (hall-up at floor 4, hall-down at floor 1) are ignored even if they were ever driven.
- The value is shown in display view 01 as the remaining-request count.

Design decision: the counting is a plain sum of bit counts with no clock, so the displayed value follows the request registers immediately.

Verification: the testbench checks no requests, one request of each kind, a mixed set, all ten requests at once, and that the non-existent positions are not counted. Result: all passed.

## 14. Step 11: Binary to BCD converter (bin2bcd)

Purpose: the display needs decimal digits, so every number shown (floors, request count, stop count, ETA, door time) is converted from binary to BCD, as the specification requires.

Behavior:

- The input is a number from 0 to 9999 and the output is four BCD digits: thousands, hundreds, tens and units.
- The conversion is purely combinational, so the digits follow the input immediately.
- Numbers with fewer digits give leading zeros, which matches the display requirement that digits are shown with leading zeros.

Algorithm: shift-and-add-3 (double dabble). The input bits are taken from the most significant to the least significant. Before each shift, every BCD digit that is 5 or more has 3 added to it; then the BCD register is shifted left by one and the next input bit is brought in. After the last bit the register holds the decimal digits.

Design decision: one converter that covers the whole range 0 to 9999 is reused for every displayed value. Two-digit values (floors, request count, stop count) simply use its lower two digits, and the four-digit values (ETA, door time) use all four.

Verification: the testbench checks spot values and then every one of the 10,000 possible inputs against an arithmetic conversion. Result: all values correct.

## 15. Step 12: Seven-segment decoder (seg7\_dec)

Purpose: convert one BCD digit into the pattern that lights the seven segments of one display digit.

Interface: a four-bit BCD input and a seven-bit output ordered g f e d c b a, active high, so a '1' lights the segment.

Behavior:

- The ten valid codes 0 to 9 produce the decimal digits 0 to 9.
- The codes 10 to 15 are not valid BCD digits; they blank the digit, so an out-of-range value shows nothing instead of a wrong number.
- The output is purely combinational (a selected assignment), so a change of digit appears without waiting for a clock edge.

Design decisions:

- The output is active high and drives the display directly. A common-anode display would need the output inverted, which is one line at the top level and not a change in the decoder.
- The segment order g f e d c b a is used consistently in the comments and in the testbench, so a pattern can be read as a picture of the digit.

Verification: the testbench compares all ten patterns with a table and checks that codes 10 to 15 give a blank display. Result: passed.

## 16. Step 13: Display multiplexer (display\_mux)

Purpose: choose which four digits are shown on the display, according to the two-bit view input sel\_view.

Views:

| sel\_view | Digits shown, left to right |
| --- | --- |
| 00 | current floor (2 digits), next stop (2 digits) |
| 01 | remaining requests (2 digits), stop count (2 digits) |
| 10 | ETA in seconds (4 digits) |
| 11 | remaining door-open time in seconds (4 digits) |

Behavior:

- Every input is a 16-bit BCD vector (thousands to units), so the unit needs no knowledge of how the numbers were produced.
- For the two-digit values only the lower two digits are used and the two leading digits are forced to zero, which gives the leading zeros the display requires.
- The selection is a combinational select statement: changing sel\_view changes the digits immediately, without a clock edge.

Design decision: the choice of display format (two digits or four) is made here and not in the converter, so one BCD converter covers every displayed value.

Verification: the testbench drives distinct values into every input and checks all four views, plus that a change of view takes effect immediately. Result: passed.

## 17. Step 14: Top level (top\_elevator)

Purpose: connect the units. The architecture is structural: it contains no logic of its own, only instantiations, port maps and the wiring between them.

Interface:

- Inputs: main clock and synchronous reset; cabin requests (4 bits); hall-up requests (3 bits, floors 1 to 3); hall-down requests (3 bits, floors 2 to 4); emergency, fire detection, CLEAR\_FIRE and obstruction; the two view-select bits.
- Outputs: up and down motor; door open and door closed; direction, emergency and fire LEDs; the ETA valid flag; four seven-segment groups.
- Observation outputs for the testbench: current floor, next stop, remaining requests, stop count, ETA and remaining door-open time.

Wiring:

- The only assignment in the file that resembles logic maps the specification's ports to the internal floor-indexed vectors: bit i of the cabin input is floor i+1, bit i of the hall-up input is floor i+1, bit i of the hall-down input is floor i+2, and the two positions that do not exist are tied to zero.
- The display chain is six BCD converters, one for each displayed number, feeding the multiplexer, whose four output digits each drive a seven-segment decoder.
- Generics pass the clock divider and all times from the top to the units, so the same entity runs at 50 MHz in hardware and with shortened times in simulation.
- The BCD converter expects a value in the seconds range (0 to 9999), while floor and counter values have narrower integer ranges; the top passes those four values through seconds-typed wires, which is a type adaptation at the wiring level and adds no logic.

Design decisions:

- The emergency input is distributed to the door controller (freeze), to the motion controller (freeze and motors off) and to the emergency LED. The fire LED is driven by the fire register output, not by the raw input, so it stays lit until the mode is left through CLEAR\_FIRE.
- The status outputs exist only for observation; they repeat internal values and do not influence the design.

Verification: the file elaborates with GHDL, and every unit-level testbench still passes when all units are connected and compiled together; the integrated behavior is checked by the top-level testbench. Result: passed.

## 18. Step 15: Top-level verification (tb\_top\_elevator)

Purpose: check the integrated system end to end, not only unit by unit.

Setup: the testbench instantiates top\_elevator with shortened times (four clock cycles per second, 2 s per floor, 3 s door open, 1 s door closing), so the complete run takes a few microseconds. Buttons are pressed with one-cycle pulses, as the specification describes them.

Safety monitor: a parallel process asserts on every rising clock edge that the two motor outputs are never active together, that the car never moves while the door is not closed, that the motors are off during an emergency, and that the two direction LEDs are never on together.

Scenarios:

| No | Scenario | Checked |
| --- | --- | --- |
| 1 | Reset state | floor 1, door closed, motors and LEDs off, counters and ETA zero, default view 00 |
| 2 | Request on the current floor | door opens with no movement, one stop, request cleared |
| 3 | Cabin request to floor 3 | motor up, direction LED, ETA 4 s in view 10, door opens at floor 3 |
| 4 | Hall-up request | served and cleared |
| 5 | Hall-down request at floor 4 | served at the turning point and cleared |
| 6 | SCAN ordering | floor 3 passed on the way up, hall-down served after reversing |
| 7 | Request registered while moving | stored, shown in view 01, served on the way |
| 8 | Several requests on one floor | one stop only, all requests cleared |
| 9 | Display views 00 and 01 | floor and next stop, request count and stop count |
| 10 | Display view 10 | ETA 6 s while moving down three floors |
| 11 | Display view 11 | remaining door-open time |
| 12 | Obstruction while closing | door re-opens, timer restarts, no extra stop counted |
| 13 | Emergency during movement | motors off at once, position frozen, request kept, normal completion |
| 14 | Fire during movement | requests erased and blocked, floor 1, no intermediate stops, door held open, one stop counted, early CLEAR\_FIRE ignored, valid exit and normal operation afterwards |

Verification: all fourteen scenarios complete with every assertion satisfied. Result: passed.

## 19. Simulation, tools and reproducibility

Design and simulation use VHDL-2008 (--std=08) with GHDL 5.0.1; no other tool is required. One script, run\_ghdl.sh, compiles the fourteen design files in dependency order, compiles every testbench and runs all of them. Each testbench is self-checking: it stops with an assert failure if any check fails and reports a pass message otherwise.

Results:

| Testbench | Coverage | Result |
| --- | --- | --- |
| tb\_tick\_gen | pulse period equals the divider, one-cycle width | pass |
| tb\_elevator\_pkg | all helper functions | pass |
| tb\_request\_reg | latching, selective clearing, fire erase and block | pass |
| tb\_scan\_scheduler | 19 scheduling combinations | pass |
| tb\_door\_ctrl | timers, obstruction, freeze, hold-open, stop pulse | pass |
| tb\_fire\_mode\_reg | set, persist, clear rules, priorities | pass |
| tb\_motion\_ctrl | control core with safety monitor | pass |
| tb\_stop\_counter | counting, saturation at 99, reset | pass |
| tb\_eta\_calc | all ETA cases | pass |
| tb\_req\_count | request counting, non-existent positions ignored | pass |
| tb\_bin2bcd | all 10,000 inputs | pass |
| tb\_seg7\_dec | all ten digits and blank codes | pass |
| tb\_display\_mux | all four views, combinational selection | pass |
| tb\_top\_elevator | the 14 scenarios above, with safety monitor | pass |

Waveforms: run\_ghdl.sh with the --wave option writes a GHDL wave file (.ghw) for each testbench, which can be opened with GTKWave. The project includes a GTKWave save file for the top-level testbench (tb\_top\_elevator.gtkw) that shows the inputs, the outputs, the stored requests, the scheduler decision, the two state machines and the movement timer.

## 20. Conclusion

The project implements the complete specification in fourteen design units: shared types and timing in a package, sequential behavior in registers, counters, timers and two state machines, pure combinational logic in the scheduler, ETA, request count, BCD conversion and display selection, and a structural top level that only connects them. All timing is derived from one clock through clock-enable pulses, and all times are generics, so the same design runs at 50 MHz and in short simulations.

Every unit has its own self-checking testbench, and the top-level testbench runs the fourteen required scenarios with a safety monitor checking the motor, door and emergency rules on every clock edge. All fourteen testbenches pass.

The obvious next steps remain outside the scope of a simulation-only project: connecting a real motor driver, floor and door sensors to replace the fixed travel and door times, and adding a time-multiplexed driver if a display with shared segment lines is used.
