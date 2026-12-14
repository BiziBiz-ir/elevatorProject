library ieee;
use ieee.std_logic_1164.all;

entity tb_stop_counter is end entity;

architecture sim of tb_stop_counter is
  signal clk, rst, inc : std_logic := '0';
  signal count : integer range 0 to 99;
  signal done : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  dut : entity work.stop_counter
    port map (clk => clk, rst => rst, inc => inc, count => count);

  process
    procedure nxt is begin wait until falling_edge(clk); end procedure;
    procedure pulse is begin inc <= '1'; nxt; inc <= '0'; nxt; end procedure;
  begin
    rst <= '1'; nxt; nxt; rst <= '0'; nxt;
    assert count = 0 report "T0: not zero after reset" severity failure;

    -- T1: one pulse = one stop
    pulse;
    assert count = 1 report "T1: first stop" severity failure;

    -- T2: no pulse, no change
    nxt; nxt; nxt;
    assert count = 1 report "T2: counted without a pulse" severity failure;

    -- T3: several stops
    pulse; pulse; pulse;
    assert count = 4 report "T3: count after 4 stops" severity failure;

    -- T4: count up to 99
    for i in 5 to 99 loop pulse; end loop;
    assert count = 99 report "T4: did not reach 99" severity failure;

    -- T5: saturation: stays at 99
    pulse; pulse; pulse;
    assert count = 99 report "T5: did not hold at 99" severity failure;

    -- T6: reset returns to 0
    rst <= '1'; nxt; rst <= '0'; nxt;
    assert count = 0 report "T6: reset did not clear" severity failure;

    report "tb_stop_counter PASSED" severity note;
    done <= true; wait;
  end process;
end architecture;
