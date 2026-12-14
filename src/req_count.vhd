-- =============================================================
-- Step 10: req_count  (purely combinational)
-- Number of requests that are still active (stored and not yet
-- served): cabin 1-4, hall-up 1-3, hall-down 2-4  ->  0 .. 10.
-- Only the 10 real request positions are counted; the positions
-- that do not exist (hall-up at floor 4, hall-down at floor 1) are
-- ignored even if they were ever driven.
-- A request disappears from the count as soon as request_reg clears
-- it, i.e. when its stop starts.
-- Shown on the display in view "01" (remaining requests).
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity req_count is
  port (
    cab_req : in  floor_vec_t;
    up_req  : in  floor_vec_t;
    dn_req  : in  floor_vec_t;
    count   : out integer range 0 to 10
  );
end entity req_count;

architecture combinational of req_count is
begin
  count <= count_ones(cab_req)
         + count_ones(up_req(1 to 3))
         + count_ones(dn_req(2 to 4));
end architecture combinational;
