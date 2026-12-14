library ieee;
use ieee.std_logic_1164.all;

entity tb_tick_gen is end entity;

architecture sim of tb_tick_gen is
  constant DIV : positive := 10;
  signal clk, rst, tick : std_logic := '0';
  signal done : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  dut : entity work.tick_gen
    generic map (CLK_DIV => DIV)
    port map (clk => clk, rst => rst, en => '1', tick_1s => tick);

  process
    variable n : integer;
  begin
    rst <= '1'; wait for 22 ns; rst <= '0';
    -- first tick appears after DIV cycles
    wait until rising_edge(tick);
    -- next tick must be exactly DIV clock cycles later
    n := -1;  -- first falling edge still sees the tick we started from
    loop
      wait until falling_edge(clk);   -- sample mid-cycle, away from the edge
      n := n + 1;
      exit when tick = '1' and n > 0;
    end loop;
    assert n = DIV
      report "tick period wrong: " & integer'image(n) severity failure;
    -- tick must be a single-cycle pulse
    wait until falling_edge(clk);
    assert tick = '0' report "tick wider than 1 cycle" severity failure;
    report "tb_tick_gen PASSED" severity note;
    done <= true; wait;
  end process;
end architecture;
