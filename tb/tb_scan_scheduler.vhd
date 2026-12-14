library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_scan_scheduler is end entity;

architecture sim of tb_scan_scheduler is
  signal cur_floor : floor_t := 1;
  signal cur_dir   : dir_t := DIR_IDLE;
  signal cab, up, dn : floor_vec_t := (others => '0');
  signal tv, sh, cu, cd : std_logic;
  signal tf : floor_t;
  signal nd : dir_t;
begin
  dut : entity work.scan_scheduler
    port map (cur_floor => cur_floor, cur_dir => cur_dir,
              cab_req => cab, up_req => up, dn_req => dn,
              target_valid => tv, target_floor => tf, next_dir => nd,
              stop_here => sh, clr_up_here => cu, clr_dn_here => cd);

  process
    -- Request strings: character i = floor i.
    -- ev=valid, et=target, ed=next_dir (checked only if ev='1'),
    -- es=stop_here, ecu/ecd = clear flags (always checked)
    procedure chk (lbl : string; f : floor_t; d : dir_t;
                   c, u, w : floor_vec_t;
                   ev : std_logic; et : floor_t; ed : dir_t;
                   es, ecu, ecd : std_logic) is
    begin
      cur_floor <= f; cur_dir <= d; cab <= c; up <= u; dn <= w;
      wait for 1 ns;
      assert tv = ev report lbl & ": target_valid" severity failure;
      if ev = '1' then
        assert tf = et report lbl & ": target_floor" severity failure;
        assert nd = ed report lbl & ": next_dir" severity failure;
      end if;
      assert sh = es  report lbl & ": stop_here" severity failure;
      assert cu = ecu report lbl & ": clr_up_here" severity failure;
      assert cd = ecd report lbl & ": clr_dn_here" severity failure;
    end procedure;
  begin
    -- Strings are "floor1 floor2 floor3 floor4" left to right.
    -- 1  no requests
    chk("T01 none", 1, DIR_IDLE, "0000","0000","0000", '0',1,DIR_IDLE, '0','0','0');
    -- 2  idle, request on the current floor -> serve in place
    chk("T02 idle here", 2, DIR_IDLE, "0100","0000","0000", '1',2,DIR_IDLE, '1','1','1');
    -- 3  idle, nearest request wins
    chk("T03 idle nearest", 2, DIR_IDLE, "1001","0000","0000", '1',1,DIR_DOWN, '0','0','0');
    -- 4  idle, equal distance -> UP has priority
    chk("T04 idle tie", 2, DIR_IDLE, "1010","0000","0000", '1',3,DIR_UP, '0','0','0');
    -- 5  idle, nearest is a down-call but a cabin call lies beyond: go UP to 4
    chk("T05 idle dn+cab", 1, DIR_IDLE, "0001","0000","0100", '1',4,DIR_UP, '0','0','0');
    -- 6  moving UP: nearest stop is the hall-up call at floor 2
    chk("T06 up: hall-up", 1, DIR_UP, "0010","0100","0000", '1',2,DIR_UP, '0','0','0');
    -- 7  moving UP: a lone down-call above is the turning point
    chk("T07 up: lone dn", 2, DIR_UP, "0000","0000","0010", '1',3,DIR_UP, '0','0','0');
    -- 8  moving UP: down-call on this floor is passed while requests remain above
    chk("T08 up: pass dn", 2, DIR_UP, "0001","0000","0100", '1',4,DIR_UP, '0','0','0');
    -- 9  moving UP: arrive at turning point, serve the down-call
    chk("T09 up: turn here", 3, DIR_UP, "0000","0000","0010", '1',3,DIR_UP, '1','1','1');
    -- 10 moving UP: stop for cabin, down-call here is kept (requests above)
    chk("T10 up: cab, keep dn", 3, DIR_UP, "0011","0000","0010", '1',3,DIR_UP, '1','1','0');
    -- 11 moving UP: nothing ahead, request behind -> reverse
    chk("T11 up: reverse", 4, DIR_UP, "0100","0000","0000", '1',2,DIR_DOWN, '0','0','0');
    -- 12 moving UP: down-calls at 2 and 4 -> first stop is 4 (turning point)
    chk("T12 up: dn 2 and 4", 1, DIR_UP, "0000","0000","0101", '1',4,DIR_UP, '0','0','0');
    -- 13 moving DOWN: hall-up call at 2 is passed while a cabin call at 1 exists
    chk("T13 dn: pass up", 3, DIR_DOWN, "1000","0100","0000", '1',1,DIR_DOWN, '0','0','0');
    -- 14 moving DOWN: lone hall-up call here is the turning point
    chk("T14 dn: turn here", 2, DIR_DOWN, "0000","0100","0000", '1',2,DIR_DOWN, '1','1','1');
    -- 15 moving DOWN: stop for hall-down, hall-up here is kept (requests below)
    chk("T15 dn: dn here, keep up", 3, DIR_DOWN, "1000","0010","0010", '1',3,DIR_DOWN, '1','0','1');
    -- 16 moving DOWN: nothing ahead, request behind -> reverse
    chk("T16 dn: reverse", 1, DIR_DOWN, "0010","0000","0000", '1',3,DIR_UP, '0','0','0');
    -- 17 stop-here keeps the direction value while serving a cabin call
    chk("T17 up: cab here", 2, DIR_UP, "0100","0000","0000", '1',2,DIR_UP, '1','1','1');
    -- 18 a request registered while moving is picked up at once
    chk("T18 new request", 1, DIR_UP, "0001","0000","0000", '1',4,DIR_UP, '0','0','0');
    chk("T18 new request +2", 1, DIR_UP, "0101","0000","0000", '1',2,DIR_UP, '0','0','0');
    report "tb_scan_scheduler PASSED" severity note;
    wait;
  end process;
end architecture;
