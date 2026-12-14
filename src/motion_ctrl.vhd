-- =============================================================
-- Step 7: motion_ctrl  (main controller)
--
-- Holds the floor register, the direction register, the movement
-- timer and the main state machine, and connects the decisions of
-- scan_scheduler to the door and to the request registers.
--
-- States
--   S_IDLE    : car stopped, door closed. Decides every clock cycle:
--                 fire mode      -> go to / open at floor 1
--                 stop_here      -> clear requests, open the door
--                 target valid   -> start moving toward it
--                 nothing to do  -> direction = IDLE
--   S_MOVING  : motor on. After MOVE_TIME_S ticks the floor register
--               changes by one floor and the machine returns to S_IDLE
--               (so every floor is re-evaluated, incl. new requests).
--   S_OPENING : open_req is given to the door until the door has left
--               the closed state (door_closed = '0').
--   S_DOOR    : waits until the door is fully closed again.
--
-- Safety
--   * motors are only started from S_IDLE (door closed) and are never
--     active together (one direction register drives both outputs)
--   * the floor register can never leave 1..4 (guards + floor_t range)
--   * emergency: motor outputs forced off, state / timer / floor /
--     direction frozen (the door is frozen by the same input in top),
--     requests are kept; the unit resumes from the same point.
--   * fire: target = floor 1. A car that is moving completes the
--     current floor-to-floor step, then heads down (no intermediate
--     stops). At floor 1 the door is opened and held (hold_open) until
--     fire mode ends. Emergency still has priority over everything.
--
-- Request clearing: when a stop is accepted, a ONE-cycle clear command
-- (clr_en, clr_floor, clr_up_en, clr_dn_en) is registered and sent to
-- request_reg, using the flags produced by scan_scheduler.
--
-- Outputs for ETA / display:
--   dest_valid / dest_floor : next stop (floor 1 in fire mode;
--                             dest_floor = current floor if no stop)
--   moving, move_left_s     : movement status and seconds left until
--                             the next floor is reached
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity motion_ctrl is
  generic (
    MOVE_TIME_S : positive := DEF_MOVE_TIME_S
  );
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;
    tick_1s        : in  std_logic;
    emergency      : in  std_logic;
    fire_mode      : in  std_logic;

    -- from scan_scheduler
    sched_valid    : in  std_logic;
    sched_target   : in  floor_t;
    sched_next_dir : in  dir_t;
    sched_stop     : in  std_logic;
    sched_clr_up   : in  std_logic;
    sched_clr_dn   : in  std_logic;

    -- door
    door_closed    : in  std_logic;
    open_req       : out std_logic;
    hold_open      : out std_logic;

    -- to request_reg
    clr_en         : out std_logic;
    clr_floor      : out floor_t;
    clr_up_en      : out std_logic;
    clr_dn_en      : out std_logic;

    -- status / motor
    cur_floor      : out floor_t;
    cur_dir        : out dir_t;
    motor_up       : out std_logic;
    motor_dn       : out std_logic;
    moving         : out std_logic;
    move_left_s    : out secs_t;
    dest_valid     : out std_logic;
    dest_floor     : out floor_t
  );
end entity motion_ctrl;

architecture behavioral of motion_ctrl is
  type state_t is (S_IDLE, S_MOVING, S_OPENING, S_DOOR);
  signal st          : state_t := S_IDLE;
  signal floor_r     : floor_t := 1;
  signal dir_r       : dir_t   := DIR_IDLE;
  signal move_cnt    : secs_t  := 0;
  signal clr_en_r    : std_logic := '0';
  signal clr_up_r    : std_logic := '0';
  signal clr_dn_r    : std_logic := '0';
  signal clr_floor_r : floor_t := 1;
begin

  ---------------------------------------------------------------
  -- sequential part: state machine, floor / direction / timer
  ---------------------------------------------------------------
  process (clk)
  begin
    if rising_edge(clk) then
      clr_en_r <= '0';                        -- clear command is a 1-cycle pulse

      if rst = '1' then
        st          <= S_IDLE;
        floor_r     <= 1;
        dir_r       <= DIR_IDLE;
        move_cnt    <= 0;
        clr_up_r    <= '0';
        clr_dn_r    <= '0';
        clr_floor_r <= 1;

      elsif emergency = '0' then              -- emergency: everything frozen
        case st is

          when S_IDLE =>
            if fire_mode = '1' then
              if floor_r = 1 then
                dir_r <= DIR_IDLE;
                st    <= S_OPENING;           -- open and hold at floor 1
              else
                dir_r    <= DIR_DOWN;
                move_cnt <= MOVE_TIME_S;
                st       <= S_MOVING;
              end if;

            elsif sched_stop = '1' then
              clr_en_r    <= '1';
              clr_floor_r <= floor_r;
              clr_up_r    <= sched_clr_up;
              clr_dn_r    <= sched_clr_dn;
              st          <= S_OPENING;

            elsif sched_valid = '1' then
              if sched_next_dir = DIR_UP and floor_r < 4 then
                dir_r    <= DIR_UP;
                move_cnt <= MOVE_TIME_S;
                st       <= S_MOVING;
              elsif sched_next_dir = DIR_DOWN and floor_r > 1 then
                dir_r    <= DIR_DOWN;
                move_cnt <= MOVE_TIME_S;
                st       <= S_MOVING;
              else
                dir_r <= DIR_IDLE;            -- should not happen: stay safe
              end if;

            else
              dir_r <= DIR_IDLE;              -- nothing to do
            end if;

          when S_MOVING =>
            if tick_1s = '1' then
              if move_cnt <= 1 then           -- next floor reached
                if dir_r = DIR_UP and floor_r < 4 then
                  floor_r <= floor_r + 1;
                elsif dir_r = DIR_DOWN and floor_r > 1 then
                  floor_r <= floor_r - 1;
                end if;
                move_cnt <= 0;
                st       <= S_IDLE;
              else
                move_cnt <= move_cnt - 1;
              end if;
            end if;

          when S_OPENING =>
            if door_closed = '0' then         -- door has started to open
              st <= S_DOOR;
            end if;

          when S_DOOR =>
            if door_closed = '1' then         -- door fully closed again
              st <= S_IDLE;
            end if;

        end case;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------
  -- outputs (combinational from registers)
  ---------------------------------------------------------------
  cur_floor <= floor_r;
  cur_dir   <= dir_r;

  motor_up <= '1' when st = S_MOVING and dir_r = DIR_UP   and emergency = '0' else '0';
  motor_dn <= '1' when st = S_MOVING and dir_r = DIR_DOWN and emergency = '0' else '0';
  moving   <= '1' when st = S_MOVING else '0';
  move_left_s <= move_cnt when st = S_MOVING else 0;

  open_req  <= '1' when st = S_OPENING else '0';
  hold_open <= '1' when fire_mode = '1' and floor_r = 1 and st /= S_MOVING else '0';

  clr_en    <= clr_en_r;
  clr_floor <= clr_floor_r;
  clr_up_en <= clr_up_r;
  clr_dn_en <= clr_dn_r;

  dest_valid <= '1' when fire_mode = '1' else sched_valid;
  dest_floor <= 1            when fire_mode = '1'  else
                sched_target when sched_valid = '1' else
                floor_r;

end architecture behavioral;
