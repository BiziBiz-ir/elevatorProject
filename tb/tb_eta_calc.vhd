library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_eta_calc is end entity;

architecture sim of tb_eta_calc is
  signal cur_floor : floor_t := 1;
  signal cur_dir   : dir_t := DIR_IDLE;
  signal dest_valid, moving, emergency : std_logic := '0';
  signal dest_floor : floor_t := 1;
  signal move_left, close_left : secs_t := 0;
  signal eta, eta3 : secs_t;
  signal vld, vld3 : std_logic;
begin
  -- default movement time 2 s, and a second instance with 3 s
  dut : entity work.eta_calc
    port map (cur_floor => cur_floor, cur_dir => cur_dir, dest_valid => dest_valid,
              dest_floor => dest_floor, moving => moving, move_left_s => move_left,
              close_left_s => close_left, emergency => emergency,
              eta_s => eta, valid_eta => vld);

  dut3 : entity work.eta_calc
    generic map (MOVE_TIME_S => 3)
    port map (cur_floor => cur_floor, cur_dir => cur_dir, dest_valid => dest_valid,
              dest_floor => dest_floor, moving => moving, move_left_s => move_left,
              close_left_s => close_left, emergency => emergency,
              eta_s => eta3, valid_eta => vld3);

  process
    procedure chk (lbl : string; f : floor_t; d : dir_t; dv : std_logic; df : floor_t;
                   mv : std_logic; ml, cl : secs_t; em : std_logic;
                   e_eta : secs_t; e_vld : std_logic) is
    begin
      cur_floor <= f; cur_dir <= d; dest_valid <= dv; dest_floor <= df;
      moving <= mv; move_left <= ml; close_left <= cl; emergency <= em;
      wait for 1 ns;
      assert vld = e_vld report lbl & ": valid_eta" severity failure;
      assert eta = e_eta report lbl & ": eta (got " & integer'image(eta) &
                                      ", expected " & integer'image(e_eta) & ")" severity failure;
    end procedure;
  begin
    -- 1 emergency -> invalid, ETA 0
    chk("T01 emergency", 1, DIR_IDLE, '1', 4, '0', 0, 0, '1', 0, '0');
    -- 2 no destination -> invalid, ETA 0
    chk("T02 no dest", 2, DIR_IDLE, '0', 2, '0', 0, 0, '0', 0, '0');
    -- 3 idle, door closed, floor 1 -> 4 : 3 floors * 2 s
    chk("T03 idle 1->4", 1, DIR_IDLE, '1', 4, '0', 0, 0, '0', 6, '1');
    assert eta3 = 9 and vld3 = '1' report "T03: generic MOVE_TIME_S=3" severity failure;
    -- 4 stop pending on the current floor -> 0, valid
    chk("T04 here", 3, DIR_IDLE, '1', 3, '0', 0, 0, '0', 0, '1');
    -- 5 moving up from 1, 1 s left to floor 2, destination 3 : 1 + 2*1
    chk("T05 moving up", 1, DIR_UP, '1', 3, '1', 1, 0, '0', 3, '1');
    -- 6 moving down from 4, 2 s left to floor 3, destination 1 : 2 + 2*2
    chk("T06 moving down", 4, DIR_DOWN, '1', 1, '1', 2, 0, '0', 6, '1');
    -- 7 moving up from 1 but destination is floor 1 (fire return): finish step, come back
    chk("T07 fire behind", 1, DIR_UP, '1', 1, '1', 2, 0, '0', 4, '1');
    -- 8 door open (5 s hold left + 1 s closing = 6), floor 2 -> 4 : 6 + 4
    chk("T08 door open", 2, DIR_UP, '1', 4, '0', 0, 6, '0', 10, '1');
    -- 9 door closing (1 s left), floor 3 -> 1 : 1 + 4
    chk("T09 door closing", 3, DIR_DOWN, '1', 1, '0', 0, 1, '0', 5, '1');
    -- 10 fire at floor 1, door held open: destination 1, door time added
    chk("T10 fire at 1", 1, DIR_IDLE, '1', 1, '0', 0, 6, '0', 6, '1');
    -- 11 emergency while moving -> invalid
    chk("T11 emerg moving", 1, DIR_UP, '1', 3, '1', 1, 0, '1', 0, '0');

    report "tb_eta_calc PASSED" severity note;
    wait;
  end process;
end architecture;
