library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity tb_bin2bcd is end entity;

architecture sim of tb_bin2bcd is
  signal n   : secs_t := 0;
  signal bcd : std_logic_vector(15 downto 0);

  function to_bcd16 (x : natural) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(x / 1000, 4)) &
           std_logic_vector(to_unsigned((x / 100) mod 10, 4)) &
           std_logic_vector(to_unsigned((x / 10) mod 10, 4)) &
           std_logic_vector(to_unsigned(x mod 10, 4));
  end function;
begin
  dut : entity work.bin2bcd port map (bin_in => n, bcd_out => bcd);

  process
  begin
    -- spot checks (including the values the display uses)
    n <= 0;    wait for 1 ns; assert bcd = x"0000" report "0"    severity failure;
    n <= 9;    wait for 1 ns; assert bcd = x"0009" report "9"    severity failure;
    n <= 10;   wait for 1 ns; assert bcd = x"0010" report "10"   severity failure;
    n <= 99;   wait for 1 ns; assert bcd = x"0099" report "99"   severity failure;
    n <= 100;  wait for 1 ns; assert bcd = x"0100" report "100"  severity failure;
    n <= 1234; wait for 1 ns; assert bcd = x"1234" report "1234" severity failure;
    n <= 9999; wait for 1 ns; assert bcd = x"9999" report "9999" severity failure;

    -- exhaustive check of the whole range against arithmetic conversion
    for k in 0 to 9999 loop
      n <= k; wait for 1 ns;
      assert bcd = to_bcd16(k)
        report "mismatch at " & integer'image(k) severity failure;
    end loop;

    report "tb_bin2bcd PASSED (all 10000 values)" severity note;
    wait;
  end process;
end architecture;
