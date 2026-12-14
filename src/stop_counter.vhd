-- =============================================================
-- Step 8: stop_counter
-- Counts the stops of the elevator.
--   * starts at 0 after reset
--   * +1 for every one-cycle pulse on 'inc' (the door controller
--     gives exactly one pulse per stop: closed -> open)
--   * saturates at 99: once 99 is reached the value stays 99
-- Counting a stop once per door opening (not once per request, and
-- not again on an obstruction re-open) is guaranteed by door_ctrl.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;

entity stop_counter is
  port (
    clk   : in  std_logic;
    rst   : in  std_logic;                -- synchronous, active high
    inc   : in  std_logic;                -- one-cycle "a stop started" pulse
    count : out integer range 0 to 99
  );
end entity stop_counter;

architecture behavioral of stop_counter is
  signal cnt : integer range 0 to 99 := 0;
begin

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        cnt <= 0;
      elsif inc = '1' and cnt < 99 then
        cnt <= cnt + 1;
      end if;
    end if;
  end process;

  count <= cnt;

end architecture behavioral;
