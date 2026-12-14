-- =============================================================
-- Step 12: seg7_dec  (purely combinational)
-- BCD digit -> seven-segment pattern.
--   seg(6 downto 0) = g f e d c b a      ('1' = segment lit, active high)
--   Codes 10..15 are not valid BCD and give a blank display.
-- To drive an active-low (common-anode) display, invert the output
-- in one place (top level).
--
--        aaa
--       f   b
--        ggg
--       e   c
--        ddd
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;

entity seg7_dec is
  port (
    bcd : in  std_logic_vector(3 downto 0);
    seg : out std_logic_vector(6 downto 0)      -- g f e d c b a
  );
end entity seg7_dec;

architecture combinational of seg7_dec is
begin
  with bcd select
    seg <= "0111111" when "0000",   -- 0
           "0000110" when "0001",   -- 1
           "1011011" when "0010",   -- 2
           "1001111" when "0011",   -- 3
           "1100110" when "0100",   -- 4
           "1101101" when "0101",   -- 5
           "1111101" when "0110",   -- 6
           "0000111" when "0111",   -- 7
           "1111111" when "1000",   -- 8
           "1101111" when "1001",   -- 9
           "0000000" when others;   -- blank (not a BCD digit)
end architecture combinational;
