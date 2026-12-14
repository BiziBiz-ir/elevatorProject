-- =============================================================
-- Step 4: scan_scheduler  (purely combinational)
--
-- Decides, from the stored requests, the current floor and the
-- current direction:
--   * whether the car must stop at the CURRENT floor now,
--   * which hall requests of this floor are answered by that stop,
--   * otherwise the next stop floor and the direction to travel.
--
-- SCAN rules implemented
--   Moving UP  : stops for cabin and hall-UP requests on the way.
--                A hall-DOWN request is served only at the turning
--                point (no request of any kind remains above it).
--   Moving DOWN: stops for cabin and hall-DOWN requests on the way.
--                A hall-UP request is served only at the turning
--                point (no request of any kind remains below it).
--   No suitable request ahead but requests behind -> reverse.
--   Opposite-direction requests are kept until the reversal.
--   IDLE       : request at the current floor is served in place;
--                otherwise the nearest request wins, tie -> UP.
--
-- Outputs
--   target_valid : '0' when there is no request at all
--   target_floor : floor to serve next (= cur_floor when stop_here)
--   next_dir     : direction toward target_floor; while stopping
--                  here it simply repeats cur_dir (IDLE stays IDLE)
--   stop_here    : '1' -> serve the current floor now
--   clr_up_here / clr_dn_here : hall requests of the current floor
--                  that this stop answers (cabin request is always
--                  answered). Meaningful only when stop_here = '1'.
--
-- The block is re-evaluated continuously, so a request registered
-- while the car is moving is taken into account immediately.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity scan_scheduler is
  port (
    cur_floor    : in  floor_t;
    cur_dir      : in  dir_t;
    cab_req      : in  floor_vec_t;
    up_req       : in  floor_vec_t;
    dn_req       : in  floor_vec_t;

    target_valid : out std_logic;
    target_floor : out floor_t;
    next_dir     : out dir_t;
    stop_here    : out std_logic;
    clr_up_here  : out std_logic;
    clr_dn_here  : out std_logic
  );
end entity scan_scheduler;

architecture combinational of scan_scheduler is
begin

  process (cur_floor, cur_dir, cab_req, up_req, dn_req)
    variable f         : floor_t;
    variable d         : dir_t;
    variable anyr      : floor_vec_t;  -- any request at floor i
    variable above_any : floor_vec_t;  -- some request above floor i
    variable below_any : floor_vec_t;  -- some request below floor i
    variable stop      : boolean;
    variable found     : boolean;
    variable tgt       : floor_t;
  begin
    f := cur_floor;

    -- default outputs (no request)
    target_valid <= '0';
    target_floor <= cur_floor;
    next_dir     <= DIR_IDLE;
    stop_here    <= '0';
    clr_up_here  <= '0';
    clr_dn_here  <= '0';

    -- helper vectors
    for i in 1 to 4 loop
      anyr(i)      := cab_req(i) or up_req(i) or dn_req(i);
      above_any(i) := '0';
      below_any(i) := '0';
    end loop;
    for i in 1 to 4 loop
      for j in 1 to 4 loop
        if j > i and anyr(j) = '1' then above_any(i) := '1'; end if;
        if j < i and anyr(j) = '1' then below_any(i) := '1'; end if;
      end loop;
    end loop;

    stop  := false;
    found := false;
    tgt   := f;
    d     := cur_dir;

    if anyr /= "0000" then

      -- ---------- decide direction / stop ----------
      if d = DIR_IDLE then
        if anyr(f) = '1' then
          stop := true;                       -- serve in place
        else
          d := DIR_DOWN;                      -- nearest request, tie -> UP
          for k in 1 to 3 loop
            if not found then
              if f + k <= 4 then
                if anyr(f + k) = '1' then
                  d := DIR_UP;  found := true;
                end if;
              end if;
              if (not found) and (f - k >= 1) then
                if anyr(f - k) = '1' then
                  d := DIR_DOWN; found := true;
                end if;
              end if;
            end if;
          end loop;
          found := false;
        end if;

      elsif d = DIR_UP then
        if cab_req(f) = '1' or up_req(f) = '1' or
           (dn_req(f) = '1' and above_any(f) = '0') then
          stop := true;
        elsif above_any(f) = '0' then
          d := DIR_DOWN;                      -- nothing ahead: reverse
        end if;

      else  -- DIR_DOWN
        if cab_req(f) = '1' or dn_req(f) = '1' or
           (up_req(f) = '1' and below_any(f) = '0') then
          stop := true;
        elsif below_any(f) = '0' then
          d := DIR_UP;                        -- nothing ahead: reverse
        end if;
      end if;

      -- ---------- outputs ----------
      if stop then
        target_valid <= '1';
        target_floor <= f;
        stop_here    <= '1';
        next_dir     <= d;                    -- unchanged while stopping
        if d = DIR_UP then
          clr_up_here <= '1';
          clr_dn_here <= not above_any(f);    -- only at the turning point
        elsif d = DIR_DOWN then
          clr_dn_here <= '1';
          clr_up_here <= not below_any(f);
        else                                  -- idle: answer both
          clr_up_here <= '1';
          clr_dn_here <= '1';
        end if;

      else
        -- nearest stop in direction d (smallest distance wins because
        -- later loop iterations overwrite earlier ones)
        if d = DIR_UP then
          for i in 4 downto 1 loop
            if i > f then
              if cab_req(i) = '1' or up_req(i) = '1' or
                 (dn_req(i) = '1' and above_any(i) = '0') then
                tgt := i; found := true;
              end if;
            end if;
          end loop;
        else
          for i in 1 to 4 loop
            if i < f then
              if cab_req(i) = '1' or dn_req(i) = '1' or
                 (up_req(i) = '1' and below_any(i) = '0') then
                tgt := i; found := true;
              end if;
            end if;
          end loop;
        end if;

        if found then
          target_valid <= '1';
          target_floor <= tgt;
          next_dir     <= d;
        end if;
      end if;

    end if;
  end process;

end architecture combinational;
