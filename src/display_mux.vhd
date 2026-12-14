-- =============================================================
-- Step 13: display_mux  (purely combinational)
-- Selects the four BCD digits shown on the display, according to
-- sel_view. Because it is a plain multiplexer (select ... with),
-- a change of sel_view takes effect immediately, without waiting
-- for a clock edge.
--
--   sel_view  digits (left -> right)
--   "00"      current floor (2 digits), next-stop floor (2 digits)
--   "01"      remaining requests (2 digits), stop count (2 digits)
--   "10"      ETA in seconds (4 digits)
--   "11"      remaining door-open time in seconds (4 digits)
--
-- Every input is a 4-digit BCD vector (15..12 thousands ... 3..0 units);
-- for two-digit values only the lower two digits (7..0) are used, so
-- the display always shows leading zeros.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;

entity display_mux is
  port (
    sel_view  : in  std_logic_vector(1 downto 0);
    floor_bcd : in  std_logic_vector(15 downto 0);
    dest_bcd  : in  std_logic_vector(15 downto 0);
    req_bcd   : in  std_logic_vector(15 downto 0);
    stop_bcd  : in  std_logic_vector(15 downto 0);
    eta_bcd   : in  std_logic_vector(15 downto 0);
    open_bcd  : in  std_logic_vector(15 downto 0);
    digits    : out std_logic_vector(15 downto 0)  -- 15..12 = leftmost digit
  );
end entity display_mux;

architecture combinational of display_mux is
begin
  with sel_view select
    digits <= floor_bcd(7 downto 0) & dest_bcd(7 downto 0) when "00",
              req_bcd(7 downto 0)   & stop_bcd(7 downto 0) when "01",
              eta_bcd                                      when "10",
              open_bcd                                     when others;  -- "11"
end architecture combinational;
