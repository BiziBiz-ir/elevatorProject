library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_req_count is end entity;

architecture sim of tb_req_count is
  signal cab, up, dn : floor_vec_t := (others => '0');
  signal cnt : integer range 0 to 10;
begin
  dut : entity work.req_count
    port map (cab_req => cab, up_req => up, dn_req => dn, count => cnt);

  process
    procedure chk (lbl : string; c, u, d : floor_vec_t; e : integer) is
    begin
      cab <= c; up <= u; dn <= d; wait for 1 ns;
      assert cnt = e report lbl & ": got " & integer'image(cnt) &
                              ", expected " & integer'image(e) severity failure;
    end procedure;
  begin
    chk("T1 none",        "0000", "0000", "0000", 0);
    chk("T2 one cabin",   "0010", "0000", "0000", 1);
    chk("T3 one hall-up", "0000", "0100", "0000", 1);
    chk("T4 one hall-dn", "0000", "0000", "0001", 1);      -- hall-down at floor 4
    chk("T5 mixed",       "1001", "0100", "0010", 4);
    chk("T6 all ten",     "1111", "1110", "0111", 10);
    -- positions that do not exist are ignored
    chk("T7 ignore up(4)/dn(1)", "0000", "0001", "1000", 0);
    chk("T8 back to none", "0000", "0000", "0000", 0);
    report "tb_req_count PASSED" severity note;
    wait;
  end process;
end architecture;
