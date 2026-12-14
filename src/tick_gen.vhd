-- =============================================================
-- Step 1: tick_gen
-- Generates a one-clock-cycle enable pulse (tick_1s) once every
-- CLK_DIV cycles of the main clock. No derived clock is created:
-- all sequential logic in the project stays on clk / rising_edge
-- and uses tick_1s as a clock-enable.
--
-- CLK_DIV default = 50_000_000 (50 MHz main clock -> 1 s tick).
-- For simulation, set CLK_DIV to a small value (e.g. 10).
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tick_gen is
  generic (
    CLK_DIV : positive := 50_000_000   -- main-clock cycles per 1 second
  );
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;           -- synchronous, active high
    en      : in  std_logic := '1';    -- optional freeze (not used for ticks)
    tick_1s : out std_logic            -- 1-cycle pulse every CLK_DIV cycles
  );
end entity tick_gen;

architecture behavioral of tick_gen is
  signal cnt : integer range 0 to CLK_DIV - 1 := 0;
begin

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        cnt     <= 0;
        tick_1s <= '0';
      elsif en = '1' then
        if cnt = CLK_DIV - 1 then
          cnt     <= 0;
          tick_1s <= '1';
        else
          cnt     <= cnt + 1;
          tick_1s <= '0';
        end if;
      else
        tick_1s <= '0';
      end if;
    end if;
  end process;

end architecture behavioral;
