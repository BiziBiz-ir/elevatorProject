-- =============================================================
-- Step 6: fire_mode_reg
-- Stores the fire mode in a register.
--
--   fire_in = '1'            -> fire_mode is set (a short pulse is enough)
--   fire_mode stays '1' after fire_in is released
--   fire_mode is cleared ONLY when fire_in = '0' AND clear_fire = '1'
--
-- Priority:  reset > fire_in (set) > clear_fire (clear)
--   * a CLEAR_FIRE command given while fire_in is still active is
--     ignored and is not remembered: it must be given again after
--     the fire input has gone low.
--   * fire_in and clear_fire in the same cycle -> fire stays set.
--
-- fire_mode also drives the fire LED.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;

entity fire_mode_reg is
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;     -- synchronous, active high
    fire_in    : in  std_logic;     -- fire detection input
    clear_fire : in  std_logic;     -- CLEAR_FIRE command
    fire_mode  : out std_logic
  );
end entity fire_mode_reg;

architecture behavioral of fire_mode_reg is
  signal fire_r : std_logic := '0';
begin

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        fire_r <= '0';
      elsif fire_in = '1' then
        fire_r <= '1';
      elsif clear_fire = '1' then
        fire_r <= '0';
      end if;
    end if;
  end process;

  fire_mode <= fire_r;

end architecture behavioral;
