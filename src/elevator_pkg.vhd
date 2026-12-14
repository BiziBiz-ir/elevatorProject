-- =============================================================
-- Step 2: elevator_pkg
-- Shared types, constants and helper functions.
-- Compile this file BEFORE every unit that does "use work.elevator_pkg.all".
--
-- Internal convention: requests are 4-bit vectors indexed by floor
-- number (1 to 4). Unused positions (hall-up at floor 4, hall-down
-- at floor 1) are always '0'. Only top_elevator deals with the
-- 3-bit hall ports of the specification.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;

package elevator_pkg is

  -- ---------- building ----------
  constant NUM_FLOORS : positive := 4;
  subtype  floor_t     is integer range 1 to 4;
  subtype  floor_vec_t is std_logic_vector(1 to 4);   -- index = floor number

  -- ---------- time values in seconds (timers, ETA, display) ----------
  subtype secs_t is integer range 0 to 9999;

  -- ---------- direction ----------
  type dir_t is (DIR_IDLE, DIR_UP, DIR_DOWN);

  -- ---------- default timing (overridable by generics) ----------
  constant DEF_CLK_DIV         : positive := 50_000_000; -- 50 MHz -> 1 s tick
  constant DEF_MOVE_TIME_S     : positive := 2;          -- between adjacent floors
  constant DEF_DOOR_OPEN_TIME_S: positive := 5;          -- door held open
  constant DEF_DOOR_CLOSE_TIME_S: positive := 1;         -- closing phase

  -- ---------- helper functions ----------
  -- number of '1' bits in a vector
  function count_ones (v : std_logic_vector) return natural;

  -- absolute floor distance
  function floor_dist (a, b : floor_t) return natural;

  -- clip a number into 0..99 (used by display / counters)
  function sat99 (n : natural) return natural;

end package elevator_pkg;

package body elevator_pkg is

  function count_ones (v : std_logic_vector) return natural is
    variable n : natural := 0;
  begin
    for i in v'range loop
      if v(i) = '1' then
        n := n + 1;
      end if;
    end loop;
    return n;
  end function;

  function floor_dist (a, b : floor_t) return natural is
  begin
    if a >= b then
      return a - b;
    else
      return b - a;
    end if;
  end function;

  function sat99 (n : natural) return natural is
  begin
    if n > 99 then
      return 99;
    else
      return n;
    end if;
  end function;

end package body elevator_pkg;
