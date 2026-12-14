-- =============================================================
-- Step 9: eta_calc  (purely combinational)
-- Estimated time, in seconds, until the car reaches the NEXT STOP.
--
--  Car moving:
--     next_floor = floor reached at the end of the current step
--                  (cur_floor +1 when going up, -1 when going down)
--     ETA = move_left_s + MOVE_TIME_S * |dest_floor - next_floor|
--     (= remaining time to the adjacent floor + the floor-to-floor
--      times from there to the next stop. If the destination lies
--      behind the car, e.g. fire return, the car still finishes its
--      current step first and the formula accounts for it.)
--
--  Car not moving:
--     ETA = close_left_s + MOVE_TIME_S * |dest_floor - cur_floor|
--     close_left_s is the time until the door is fully closed
--     (open-hold time left + closing time while the door is open or
--      closing, 0 when it is already closed).
--
--  valid_eta = '0' (and eta_s = 0) when
--     * emergency is active, or
--     * there is no valid next stop (dest_valid = '0').
--
--  In fire mode motion_ctrl already reports floor 1 as destination,
--  so the formulas above apply unchanged.
--  The result is clipped to the range of secs_t (0..9999).
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity eta_calc is
  generic (
    MOVE_TIME_S : positive := DEF_MOVE_TIME_S
  );
  port (
    cur_floor    : in  floor_t;
    cur_dir      : in  dir_t;
    dest_valid   : in  std_logic;
    dest_floor   : in  floor_t;
    moving       : in  std_logic;
    move_left_s  : in  secs_t;
    close_left_s : in  secs_t;
    emergency    : in  std_logic;

    eta_s        : out secs_t;
    valid_eta    : out std_logic
  );
end entity eta_calc;

architecture combinational of eta_calc is
begin

  process (cur_floor, cur_dir, dest_valid, dest_floor, moving,
           move_left_s, close_left_s, emergency)
    variable next_floor : floor_t;
    variable t          : integer;
  begin
    eta_s     <= 0;
    valid_eta <= '0';

    if emergency = '0' and dest_valid = '1' then
      if moving = '1' then
        next_floor := cur_floor;
        if cur_dir = DIR_UP and cur_floor < 4 then
          next_floor := cur_floor + 1;
        elsif cur_dir = DIR_DOWN and cur_floor > 1 then
          next_floor := cur_floor - 1;
        end if;
        t := move_left_s + MOVE_TIME_S * floor_dist(dest_floor, next_floor);
      else
        t := close_left_s + MOVE_TIME_S * floor_dist(dest_floor, cur_floor);
      end if;

      if t > 9999 then
        t := 9999;
      end if;
      eta_s     <= t;
      valid_eta <= '1';
    end if;
  end process;

end architecture combinational;
