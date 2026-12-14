-- Integration test of the control core:
-- tick_gen + request_reg + scan_scheduler + door_ctrl + motion_ctrl
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_motion_ctrl is end entity;

architecture sim of tb_motion_ctrl is
  constant MOVE_T  : positive := 2;
  constant OPEN_T  : positive := 3;
  constant CLOSE_T : positive := 1;
  constant DIV     : positive := 4;

  signal clk, rst, tick, emergency, fire_mode, obst : std_logic := '0';
  signal cab_in, up_in, dn_in : floor_vec_t := (others => '0');
  signal cab_q, up_q, dn_q    : floor_vec_t;
  -- scheduler
  signal s_valid, s_stop, s_cu, s_cd : std_logic;
  signal s_tgt : floor_t;
  signal s_dir : dir_t;
  -- request clear command
  signal clr_en, clr_up, clr_dn : std_logic;
  signal clr_floor : floor_t;
  -- door
  signal open_req, hold_open, d_closed, d_open, d_closing, d_pulse : std_logic;
  signal open_left, close_left : secs_t;
  -- motion
  signal floor_s : floor_t;
  signal dir_s   : dir_t;
  signal mup, mdn, moving : std_logic;
  signal move_left : secs_t;
  signal dest_valid : std_logic;
  signal dest_floor : floor_t;

  signal stops : natural := 0;
  signal done  : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  u_tick : entity work.tick_gen
    generic map (CLK_DIV => DIV)
    port map (clk => clk, rst => rst, en => '1', tick_1s => tick);

  u_req : entity work.request_reg
    port map (clk => clk, rst => rst, fire_mode => fire_mode,
              cab_in => cab_in, up_in => up_in, dn_in => dn_in,
              clr_en => clr_en, clr_floor => clr_floor,
              clr_up_en => clr_up, clr_dn_en => clr_dn,
              cab_q => cab_q, up_q => up_q, dn_q => dn_q);

  u_sched : entity work.scan_scheduler
    port map (cur_floor => floor_s, cur_dir => dir_s,
              cab_req => cab_q, up_req => up_q, dn_req => dn_q,
              target_valid => s_valid, target_floor => s_tgt, next_dir => s_dir,
              stop_here => s_stop, clr_up_here => s_cu, clr_dn_here => s_cd);

  u_door : entity work.door_ctrl
    generic map (DOOR_OPEN_TIME_S => OPEN_T, DOOR_CLOSE_TIME_S => CLOSE_T)
    port map (clk => clk, rst => rst, tick_1s => tick, freeze => emergency,
              open_req => open_req, hold_open => hold_open, obstruction => obst,
              door_closed => d_closed, door_open => d_open, door_closing => d_closing,
              opened_pulse => d_pulse, open_left_s => open_left,
              close_left_s => close_left);

  u_mot : entity work.motion_ctrl
    generic map (MOVE_TIME_S => MOVE_T)
    port map (clk => clk, rst => rst, tick_1s => tick,
              emergency => emergency, fire_mode => fire_mode,
              sched_valid => s_valid, sched_target => s_tgt, sched_next_dir => s_dir,
              sched_stop => s_stop, sched_clr_up => s_cu, sched_clr_dn => s_cd,
              door_closed => d_closed, open_req => open_req, hold_open => hold_open,
              clr_en => clr_en, clr_floor => clr_floor,
              clr_up_en => clr_up, clr_dn_en => clr_dn,
              cur_floor => floor_s, cur_dir => dir_s,
              motor_up => mup, motor_dn => mdn, moving => moving,
              move_left_s => move_left, dest_valid => dest_valid,
              dest_floor => dest_floor);

  -- continuous safety monitor (requirement 14 and related rules)
  mon : process (clk)
  begin
    if rising_edge(clk) then
      assert not (mup = '1' and mdn = '1')
        report "MONITOR: both motor outputs active" severity failure;
      assert not ((mup = '1' or mdn = '1') and d_closed = '0')
        report "MONITOR: moving while door not closed" severity failure;
      assert not (emergency = '1' and (mup = '1' or mdn = '1'))
        report "MONITOR: motor on during emergency" severity failure;
      if d_pulse = '1' then stops <= stops + 1; end if;
    end if;
  end process;

  process
    variable fl : floor_t;
    variable ml : secs_t;

    procedure nxt is begin wait until falling_edge(clk); end procedure;

    procedure press_cab (f : floor_t) is
    begin
      cab_in <= (others => '0'); cab_in(f) <= '1'; nxt;
      cab_in <= (others => '0'); nxt;
    end procedure;

    -- wait for the door to open at floor f, then to close again
    procedure serve_wait (f : floor_t; lbl : string) is
    begin
      wait until d_closed = '0' for 3 us;
      assert d_closed = '0' report lbl & ": door never opened" severity failure;
      assert floor_s = f   report lbl & ": served wrong floor" severity failure;
      assert mup = '0' and mdn = '0' report lbl & ": motor on with door open" severity failure;
      wait until d_closed = '1' for 3 us;
      assert d_closed = '1' report lbl & ": door never closed" severity failure;
      nxt; nxt; nxt;
    end procedure;
  begin
    -- A: reset state
    rst <= '1'; nxt; nxt; nxt; rst <= '0'; nxt; nxt;
    assert floor_s = 1 and dir_s = DIR_IDLE and d_closed = '1' and mup = '0' and mdn = '0'
      report "A: bad state after reset" severity failure;

    -- A2: request on the current floor -> door opens with no movement
    press_cab(1);
    serve_wait(1, "A2");
    assert stops = 1 report "A2: stop count" severity failure;

    -- B: cabin request for floor 3
    press_cab(3);
    wait until mup = '1' for 1 us;
    assert mup = '1' report "B: motor up never started" severity failure;
    assert dest_valid = '1' and dest_floor = 3 report "B: wrong destination" severity failure;
    serve_wait(3, "B");
    assert stops = 2 report "B: stop count" severity failure;
    assert cab_q = "0000" report "B: request not cleared" severity failure;

    -- C: SCAN. From floor 1: cabin 4 and hall-down 3 pressed together.
    press_cab(1); serve_wait(1, "C0");
    cab_in <= "0001"; dn_in <= "0010"; nxt; cab_in <= "0000"; dn_in <= "0000"; nxt;
    serve_wait(4, "C1");          -- passes floor 3 (down-call kept)
    serve_wait(3, "C2");          -- after reversing, serves the down-call
    assert stops = 5 report "C: stop count" severity failure;
    assert dn_q = "0000" and cab_q = "0000" report "C: requests not cleared" severity failure;

    -- D: request registered while moving is stored and served
    press_cab(1);
    wait until mdn = '1' for 1 us;
    assert mdn = '1' report "D: motor down never started" severity failure;
    nxt;                          -- re-align to a falling clock edge before pulsing
    cab_in <= "0001"; nxt; cab_in <= "0000"; nxt;
    assert cab_q(4) = '1' report "D: request lost while moving" severity failure;
    serve_wait(1, "D1");
    serve_wait(4, "D2");
    assert stops = 7 report "D: stop count" severity failure;

    -- E: emergency during movement
    press_cab(1);
    wait until mdn = '1' for 1 us;
    emergency <= '1'; nxt;
    assert mup = '0' and mdn = '0' report "E: motor not stopped" severity failure;
    fl := floor_s; ml := move_left;
    for i in 1 to 40 loop nxt; end loop;
    assert floor_s = fl and move_left = ml
      report "E: position/timer changed during emergency" severity failure;
    assert cab_q(1) = '1' report "E: request lost during emergency" severity failure;
    emergency <= '0';
    serve_wait(1, "E");
    assert stops = 8 report "E: stop count" severity failure;

    -- F: fire during movement
    press_cab(4);
    wait until mup = '1' for 1 us;
    assert mup = '1' report "F: setup, not moving" severity failure;
    fire_mode <= '1'; nxt; nxt; nxt;
    assert cab_q = "0000" and up_q = "0000" and dn_q = "0000"
      report "F: requests not erased" severity failure;
    assert dest_valid = '1' and dest_floor = 1
      report "F: destination is not floor 1" severity failure;
    wait until d_closed = '0' for 3 us;
    assert d_closed = '0' and floor_s = 1
      report "F: door did not open at floor 1 (or opened elsewhere)" severity failure;
    for i in 1 to 150 loop nxt; end loop;
    assert d_closed = '0' and mup = '0' and mdn = '0'
      report "F: door did not stay open in fire mode" severity failure;
    press_cab(3);
    assert cab_q = "0000" report "F: request accepted during fire" severity failure;
    assert stops = 9 report "F: arrival at floor 1 not counted exactly once" severity failure;
    fire_mode <= '0';
    wait until d_closed = '1' for 3 us;
    assert d_closed = '1' report "F: door did not close after fire ended" severity failure;
    nxt; nxt; nxt; nxt;
    press_cab(2); serve_wait(2, "F2");
    assert stops = 10 report "F2: stop count" severity failure;

    report "tb_motion_ctrl PASSED" severity note;
    done <= true; wait;
  end process;
end architecture;
