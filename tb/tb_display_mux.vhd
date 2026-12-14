-- Unit test of display_mux: all four views, and that a view change
-- takes effect immediately (no clock involved).
library ieee;
use ieee.std_logic_1164.all;

entity tb_display_mux is end entity;

architecture sim of tb_display_mux is
  signal sel  : std_logic_vector(1 downto 0) := "00";
  signal f, d, r, st, e, o : std_logic_vector(15 downto 0);
  signal digits : std_logic_vector(15 downto 0);
begin
  -- distinct, recognisable values for every input
  f  <= x"0003";   -- floor 3        -> view 00 left  half = 0003
  d  <= x"0004";   -- destination 4  -> view 00 right half = 0004
  r  <= x"0007";   -- 7 requests     -> view 01 left  half = 0007
  st <= x"0099";   -- 99 stops       -> view 01 right half -> only 99 kept
  e  <= x"1234";   -- ETA 1234 s     -> view 10
  o  <= x"0005";   -- 5 s door open  -> view 11

  dut : entity work.display_mux
    port map (sel_view => sel, floor_bcd => f, dest_bcd => d, req_bcd => r,
              stop_bcd => st, eta_bcd => e, open_bcd => o, digits => digits);

  process
    procedure chk (lbl : string; s : std_logic_vector(1 downto 0);
                   exp : std_logic_vector(15 downto 0)) is
    begin
      sel <= s; wait for 1 ns;
      assert digits = exp
        report lbl & ": got " & to_hstring(digits) &
               ", expected " & to_hstring(exp)
        severity failure;
    end procedure;
  begin
    -- view 00: current floor, next stop (lower two digits of each)
    chk("V00 floor/dest", "00", x"0304");
    -- view 01: remaining requests, stop count (lower two digits of each)
    chk("V01 req/stops",  "01", x"0799");
    -- view 10: ETA, all four digits
    chk("V10 eta",        "10", x"1234");
    -- view 11: door-open time, all four digits
    chk("V11 door time",  "11", x"0005");

    -- change of view is combinational
    sel <= "10"; wait for 1 ns; assert digits = x"1234" report "combinational" severity failure;
    sel <= "01"; wait for 1 ns; assert digits = x"0799" report "combinational" severity failure;

    report "tb_display_mux PASSED" severity note;
    wait;
  end process;
end architecture;
