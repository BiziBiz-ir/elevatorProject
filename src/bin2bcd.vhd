-- =============================================================
-- Step 11: bin2bcd  (purely combinational)
-- Converts a number 0..9999 (secs_t) into four BCD digits using the
-- shift-and-add-3 ("double dabble") algorithm:
--   for every input bit, from the MSB down:
--     1. add 3 to every BCD digit that is 5 or more
--     2. shift the BCD register left by one and bring in the bit
--
--   bcd_out(15 downto 12) = thousands
--   bcd_out(11 downto  8) = hundreds
--   bcd_out( 7 downto  4) = tens
--   bcd_out( 3 downto  0) = units
--
-- Values with fewer digits simply give leading zeros (used for the
-- display, which always shows leading zeros).
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity bin2bcd is
  port (
    bin_in  : in  secs_t;                          -- 0 .. 9999
    bcd_out : out std_logic_vector(15 downto 0)
  );
end entity bin2bcd;

architecture combinational of bin2bcd is
begin

  process (bin_in)
    variable v   : unsigned(13 downto 0);
    variable bcd : unsigned(15 downto 0);
  begin
    v   := to_unsigned(bin_in, 14);
    bcd := (others => '0');

    for i in 13 downto 0 loop
      for d in 0 to 3 loop                         -- step 1: digit >= 5 -> +3
        if bcd(4 * d + 3 downto 4 * d) >= 5 then
          bcd(4 * d + 3 downto 4 * d) := bcd(4 * d + 3 downto 4 * d) + 3;
        end if;
      end loop;
      bcd := bcd(14 downto 0) & v(i);              -- step 2: shift in next bit
    end loop;

    bcd_out <= std_logic_vector(bcd);
  end process;

end architecture combinational;
