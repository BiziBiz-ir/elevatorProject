-- Unit test of seg7_dec: every BCD digit 0..9 and the blank codes.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_seg7_dec is end entity;

architecture sim of tb_seg7_dec is
  signal bcd : std_logic_vector(3 downto 0) := "0000";
  signal seg : std_logic_vector(6 downto 0);

  type pat_table_t is array (0 to 9) of std_logic_vector(6 downto 0);
  -- g f e d c b a, active high
  constant PAT : pat_table_t := (
    "0111111",  -- 0
    "0000110",  -- 1
    "1011011",  -- 2
    "1001111",  -- 3
    "1100110",  -- 4
    "1101101",  -- 5
    "1111101",  -- 6
    "0000111",  -- 7
    "1111111",  -- 8
    "1101111"   -- 9
  );
begin
  dut : entity work.seg7_dec port map (bcd => bcd, seg => seg);

  process
  begin
    for d in 0 to 9 loop
      bcd <= std_logic_vector(to_unsigned(d, 4));
      wait for 1 ns;
      assert seg = PAT(d)
        report "digit " & integer'image(d) & ": wrong pattern"
        severity failure;
    end loop;

    -- 10..15 are not valid BCD digits -> blank
    for d in 10 to 15 loop
      bcd <= std_logic_vector(to_unsigned(d, 4));
      wait for 1 ns;
      assert seg = "0000000"
        report "code " & integer'image(d) & ": expected blank"
        severity failure;
    end loop;

    report "tb_seg7_dec PASSED" severity note;
    wait;
  end process;
end architecture;
