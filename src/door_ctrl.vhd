-- =============================================================
-- Step 5: door_ctrl  (door state machine + its timers)
--
-- States:  CLOSED -> OPEN -> CLOSING -> CLOSED
--
--   CLOSED  : door fully closed. The motion controller may only move
--             the car in this state (door_closed = '1').
--   OPEN    : door held open for DOOR_OPEN_TIME_S seconds.
--   CLOSING : door closing for DOOR_CLOSE_TIME_S seconds.
--
-- Events
--   open_req    : serve this floor now. CLOSED -> OPEN (counts as one
--                 stop, see opened_pulse). In OPEN the hold timer is
--                 restarted; in CLOSING the door re-opens.
--   obstruction : only while CLOSING: door re-opens and the open-time
--                 count restarts from the beginning.
--   hold_open   : fire mode at floor 1: door opens (if closed) and
--                 stays open, timer parked at full value, until the
--                 input goes low; then the normal timing resumes.
--   freeze      : emergency stop: state and timers are frozen.
--   tick_1s     : 1 s enable pulse (only clock-enable, no new clock).
--                 Times are therefore counted in whole ticks; the
--                 first interval after an event can be shorter than a
--                 full second if the event is not aligned to a tick.
--
-- A re-opening (obstruction / new request while closing) belongs to
-- the same stop, so opened_pulse fires only on CLOSED -> OPEN.
--
-- Outputs for the other units
--   open_left_s  : seconds left of the open-hold time   (display 11)
--   close_left_s : seconds until the door is fully closed
--                  = open_left + closing time           (used by ETA)
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity door_ctrl is
  generic (
    DOOR_OPEN_TIME_S  : positive := DEF_DOOR_OPEN_TIME_S;
    DOOR_CLOSE_TIME_S : positive := DEF_DOOR_CLOSE_TIME_S
  );
  port (
    clk          : in  std_logic;
    rst          : in  std_logic;      -- synchronous, active high
    tick_1s      : in  std_logic;
    freeze       : in  std_logic;      -- emergency
    open_req     : in  std_logic;
    hold_open    : in  std_logic;
    obstruction  : in  std_logic;

    door_closed  : out std_logic;
    door_open    : out std_logic;
    door_closing : out std_logic;
    opened_pulse : out std_logic;      -- 1 cycle when a stop starts
    open_left_s  : out secs_t;
    close_left_s : out secs_t
  );
end entity door_ctrl;

architecture behavioral of door_ctrl is
  type door_state_t is (S_CLOSED, S_OPEN, S_CLOSING);
  signal st        : door_state_t := S_CLOSED;
  signal open_cnt  : secs_t := 0;
  signal close_cnt : secs_t := 0;
  signal opened_r  : std_logic := '0';
begin

  ---------------------------------------------------------------
  -- sequential part: state machine and timers (rising edge only)
  ---------------------------------------------------------------
  process (clk)
  begin
    if rising_edge(clk) then
      opened_r <= '0';

      if rst = '1' then
        st        <= S_CLOSED;
        open_cnt  <= 0;
        close_cnt <= 0;

      elsif freeze = '1' then
        null;                                   -- emergency: hold everything

      else
        case st is

          when S_CLOSED =>
            if open_req = '1' or hold_open = '1' then
              st       <= S_OPEN;
              open_cnt <= DOOR_OPEN_TIME_S;
              opened_r <= '1';                  -- one stop starts here
            end if;

          when S_OPEN =>
            if open_req = '1' or hold_open = '1' then
              open_cnt <= DOOR_OPEN_TIME_S;     -- restart / park the timer
            elsif tick_1s = '1' then
              if open_cnt <= 1 then
                open_cnt  <= 0;
                close_cnt <= DOOR_CLOSE_TIME_S;
                st        <= S_CLOSING;
              else
                open_cnt <= open_cnt - 1;
              end if;
            end if;

          when S_CLOSING =>
            if obstruction = '1' or open_req = '1' or hold_open = '1' then
              st        <= S_OPEN;              -- re-open, count from start
              open_cnt  <= DOOR_OPEN_TIME_S;
              close_cnt <= 0;
            elsif tick_1s = '1' then
              if close_cnt <= 1 then
                close_cnt <= 0;
                st        <= S_CLOSED;
              else
                close_cnt <= close_cnt - 1;
              end if;
            end if;

        end case;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------
  -- outputs
  ---------------------------------------------------------------
  door_closed  <= '1' when st = S_CLOSED  else '0';
  door_open    <= '1' when st = S_OPEN    else '0';
  door_closing <= '1' when st = S_CLOSING else '0';
  opened_pulse <= opened_r;

  open_left_s  <= open_cnt when st = S_OPEN else 0;

  with st select
    close_left_s <= open_cnt + DOOR_CLOSE_TIME_S when S_OPEN,
                    close_cnt                    when S_CLOSING,
                    0                            when S_CLOSED;

end architecture behavioral;
