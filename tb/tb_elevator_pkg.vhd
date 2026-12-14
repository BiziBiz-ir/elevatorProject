library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_elevator_pkg is end entity;

architecture sim of tb_elevator_pkg is
begin
  process
  begin
    assert count_ones("0000") = 0 report "count_ones 0000" severity failure;
    assert count_ones("1011") = 3 report "count_ones 1011" severity failure;
    assert count_ones("1111111111") = 10 report "count_ones 10 bits" severity failure;
    assert floor_dist(1, 4) = 3 report "floor_dist 1,4" severity failure;
    assert floor_dist(3, 2) = 1 report "floor_dist 3,2" severity failure;
    assert floor_dist(2, 2) = 0 report "floor_dist 2,2" severity failure;
    assert sat99(150) = 99 and sat99(42) = 42 report "sat99" severity failure;
    report "tb_elevator_pkg PASSED" severity note;
    wait;
  end process;
end architecture;
