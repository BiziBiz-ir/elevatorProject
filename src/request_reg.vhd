-- =============================================================
-- Step 3: request_reg
-- Stores the 10 independent requests:
--   4 cabin requests (floors 1-4)
--   3 hall-up requests (floors 1-3)
--   3 hall-down requests (floors 2-4)
-- A short input pulse is latched and kept until the controller
-- serves it. Internally every vector is indexed by floor number
-- (1 to 4); up(4) and dn(1) do not exist and always stay '0'.
--
-- Clearing (driven by the controller when the door starts to open):
--   clr_en     : serve floor clr_floor now
--   clr_up_en  : also clear the hall-up request of that floor
--   clr_dn_en  : also clear the hall-down request of that floor
--   (the cabin request of that floor is always cleared with clr_en)
--
-- Priority inside one clock edge:  clear > set.  A request pulse
-- arriving in the same cycle as its own clearing is treated as
-- served (the door is already opening on that floor).
--
-- fire_mode = '1': all requests are erased and new ones ignored.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity request_reg is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;                 -- synchronous, active high
    fire_mode : in  std_logic;                 -- from fire register

    -- request pulses (floor-indexed)
    cab_in    : in  floor_vec_t;
    up_in     : in  floor_vec_t;               -- index 4 ignored
    dn_in     : in  floor_vec_t;               -- index 1 ignored

    -- clear command from the controller
    clr_en    : in  std_logic;
    clr_floor : in  floor_t;
    clr_up_en : in  std_logic;
    clr_dn_en : in  std_logic;

    -- stored requests
    cab_q     : out floor_vec_t;
    up_q      : out floor_vec_t;
    dn_q      : out floor_vec_t
  );
end entity request_reg;

architecture behavioral of request_reg is
  signal cab_r : floor_vec_t := (others => '0');
  signal up_r  : floor_vec_t := (others => '0');
  signal dn_r  : floor_vec_t := (others => '0');
begin

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' or fire_mode = '1' then
        cab_r <= (others => '0');
        up_r  <= (others => '0');
        dn_r  <= (others => '0');
      else
        for i in 1 to 4 loop
          -- set (latch) new requests
          if cab_in(i) = '1' then
            cab_r(i) <= '1';
          end if;
          if i <= 3 and up_in(i) = '1' then
            up_r(i) <= '1';
          end if;
          if i >= 2 and dn_in(i) = '1' then
            dn_r(i) <= '1';
          end if;

          -- clear served requests (written last -> wins over set)
          if clr_en = '1' and clr_floor = i then
            cab_r(i) <= '0';
            if clr_up_en = '1' then
              up_r(i) <= '0';
            end if;
            if clr_dn_en = '1' then
              dn_r(i) <= '0';
            end if;
          end if;
        end loop;
      end if;
    end if;
  end process;

  cab_q <= cab_r;
  up_q  <= up_r;
  dn_q  <= dn_r;

end architecture behavioral;
