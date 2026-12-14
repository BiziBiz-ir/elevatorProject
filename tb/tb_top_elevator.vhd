-- =============================================================
-- tb_top_elevator: the 14 required top-level scenarios, checked
-- with assert. Uses shortened generics:
--   DIV=4 cycles/s, 2 s per floor, 3 s door open, 1 s door close.
-- A continuous safety monitor runs in parallel:
--   motors never both on, never on with the door not closed,
--   never on during an emergency.
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_top_elevator is end entity;

architecture sim of tb_top_elevator is
  constant MOVE_T  : positive := 2;
  constant OPEN_T  : positive := 3;
  constant CLOSE_T : positive := 1;
  constant DIV     : positive := 4;

  signal clk, rst : std_logic := '0';
  signal cab_req  : std_logic_vector(3 downto 0) := (others => '0');
  signal hall_up  : std_logic_vector(2 downto 0) := (others => '0');
  signal hall_dn  : std_logic_vector(2 downto 0) := (others => '0');
  signal emergency, fire_in, clear_fire, obstruction : std_logic := '0';
  signal sel_view : std_logic_vector(1 downto 0) := "00";

  signal motor_up, motor_dn, door_open, door_closed : std_logic;
  signal led_up, led_dn, led_emergency, led_fire, valid_eta : std_logic;
  signal seg3, seg2, seg1, seg0 : std_logic_vector(6 downto 0);
  signal floor_o, dest_o : floor_t;
  signal req_cnt_o : integer range 0 to 10;
  signal stops_o   : integer range 0 to 99;
  signal eta_o     : secs_t;
  signal open_left_o : secs_t;

  signal done : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  dut : entity work.top_elevator
    generic map (CLK_DIV => DIV, MOVE_TIME_S => MOVE_T,
                 DOOR_OPEN_TIME_S => OPEN_T, DOOR_CLOSE_TIME_S => CLOSE_T)
    port map (
      clk => clk, rst => rst,
      cab_req => cab_req, hall_up => hall_up, hall_dn => hall_dn,
      emergency => emergency, fire_in => fire_in, clear_fire => clear_fire,
      obstruction => obstruction, sel_view => sel_view,
      motor_up => motor_up, motor_dn => motor_dn,
      door_open => door_open, door_closed => door_closed,
      led_up => led_up, led_dn => led_dn,
      led_emergency => led_emergency, led_fire => led_fire,
      valid_eta => valid_eta,
      seg3 => seg3, seg2 => seg2, seg1 => seg1, seg0 => seg0,
      floor_o => floor_o, dest_o => dest_o, req_cnt_o => req_cnt_o,
      stops_o => stops_o, eta_o => eta_o, open_left_o => open_left_o);

  -- continuous safety monitor
  mon : process (clk)
  begin
    if rising_edge(clk) then
      assert not (motor_up = '1' and motor_dn = '1')
        report "MONITOR: both motor outputs active" severity failure;
      assert not ((motor_up = '1' or motor_dn = '1') and door_closed = '0')
        report "MONITOR: moving while the door is not closed" severity failure;
      assert not (emergency = '1' and (motor_up = '1' or motor_dn = '1'))
        report "MONITOR: motor on during emergency" severity failure;
      assert not (led_up = '1' and led_dn = '1')
        report "MONITOR: both direction LEDs on" severity failure;
    end if;
  end process;

  process
    variable exp_stops : natural := 0;
    variable fl : floor_t;

    function seg_to_int (s : std_logic_vector(6 downto 0)) return integer is
    begin
      case s is
        when "0111111" => return 0;
        when "0000110" => return 1;
        when "1011011" => return 2;
        when "1001111" => return 3;
        when "1100110" => return 4;
        when "1101101" => return 5;
        when "1111101" => return 6;
        when "0000111" => return 7;
        when "1111111" => return 8;
        when "1101111" => return 9;
        when others    => return -1;
      end case;
    end function;

    procedure assert_disp (lbl : string; expected : natural) is
      variable d3, d2, d1, d0 : integer;
    begin
      d3 := seg_to_int(seg3);
      d2 := seg_to_int(seg2);
      d1 := seg_to_int(seg1);
      d0 := seg_to_int(seg0);
      assert d3 = (expected / 1000) mod 10 and
             d2 = (expected / 100) mod 10 and
             d1 = (expected / 10) mod 10 and
             d0 = expected mod 10
        report lbl & ": display shows " & integer'image(d3) & integer'image(d2) &
               integer'image(d1) & integer'image(d0) &
               ", expected " & integer'image(expected)
        severity failure;
    end procedure;

    procedure nxt is begin wait until falling_edge(clk); end procedure;

    procedure pulse_cab (f : floor_t) is
    begin
      cab_req <= (others => '0'); cab_req(f - 1) <= '1'; nxt;
      cab_req <= (others => '0'); nxt;
    end procedure;

    procedure pulse_up (f : floor_t) is   -- f in 1..3
    begin
      hall_up <= (others => '0'); hall_up(f - 1) <= '1'; nxt;
      hall_up <= (others => '0'); nxt;
    end procedure;

    procedure pulse_dn (f : floor_t) is   -- f in 2..4
    begin
      hall_dn <= (others => '0'); hall_dn(f - 2) <= '1'; nxt;
      hall_dn <= (others => '0'); nxt;
    end procedure;

    procedure wait_floor (f : floor_t) is
    begin
      if floor_o /= f then
        wait until floor_o = f for 5 us;
      end if;
      assert floor_o = f report "floor not reached" severity failure;
    end procedure;

    -- wait for the door to open at floor f, check the stop was
    -- counted exactly once, leave the door open
    procedure expect_open (f : floor_t; lbl : string) is
    begin
      wait until door_open = '1' for 5 us;
      wait for 1 ns;
      assert door_open = '1' report lbl & ": door never opened" severity failure;
      assert floor_o = f report lbl & ": served wrong floor (" &
             integer'image(floor_o) & ", expected " & integer'image(f) & ")"
        severity failure;
      assert motor_up = '0' and motor_dn = '0'
        report lbl & ": motor on with the door open" severity failure;
      exp_stops := exp_stops + 1;
      nxt; nxt;
      assert stops_o = exp_stops
        report lbl & ": stop count " & integer'image(stops_o) &
               ", expected " & integer'image(exp_stops) severity failure;
    end procedure;

    procedure expect_close (lbl : string) is
    begin
      wait until door_closed = '1' for 5 us;
      assert door_closed = '1' report lbl & ": door never closed" severity failure;
      nxt; nxt;
    end procedure;

    procedure serve (f : floor_t; lbl : string) is
    begin
      expect_open(f, lbl);
      expect_close(lbl);
    end procedure;

  begin
    ---------------------------------------------------------------
    -- S1: reset state (and default display view "00")
    ---------------------------------------------------------------
    rst <= '1'; nxt; nxt; nxt; nxt; rst <= '0'; nxt; nxt;
    assert floor_o = 1 and dest_o = 1
      report "S1: wrong floor/destination after reset" severity failure;
    assert motor_up = '0' and motor_dn = '0'
      report "S1: motor on after reset" severity failure;
    assert door_closed = '1' and door_open = '0'
      report "S1: door not closed after reset" severity failure;
    assert led_up = '0' and led_dn = '0'
      report "S1: direction LED on after reset" severity failure;
    assert led_fire = '0' and led_emergency = '0'
      report "S1: fire/emergency LED on after reset" severity failure;
    assert req_cnt_o = 0 and stops_o = 0 and open_left_o = 0
      report "S1: counters not zero after reset" severity failure;
    assert valid_eta = '0' and eta_o = 0
      report "S1: ETA valid after reset" severity failure;
    assert_disp("S1 view 00 floor/dest", 101);      -- 0 1 0 1

    ---------------------------------------------------------------
    -- S2: request on the current floor -> door opens, no movement
    ---------------------------------------------------------------
    pulse_cab(1);
    expect_open(1, "S2");
    assert motor_up = '0' and motor_dn = '0' and floor_o = 1
      report "S2: car moved for a current-floor request" severity failure;
    assert req_cnt_o = 0 report "S2: request not cleared" severity failure;
    expect_close("S2");

    ---------------------------------------------------------------
    -- S3: cabin request to floor 3 -> motor up, direction LED, ETA
    --     view "10", door opens at floor 3, ETA invalid afterwards
    ---------------------------------------------------------------
    sel_view <= "10";
    pulse_cab(3);
    wait for 1 ns;
    assert motor_up = '1' report "S3: motor up never started" severity failure;
    assert led_up = '1' and led_dn = '0'
      report "S3: direction LEDs wrong while moving up" severity failure;
    assert valid_eta = '1' and eta_o = 4
      report "S3: ETA expected 4 (2 floors * 2 s), got " &
             integer'image(eta_o) severity failure;
    assert_disp("S3 view 10 eta", 4);
    expect_open(3, "S3");
    assert valid_eta = '0' and eta_o = 0
      report "S3: ETA should be invalid with no pending stop" severity failure;
    expect_close("S3");
    sel_view <= "00";

    ---------------------------------------------------------------
    -- S4: hall-up request
    ---------------------------------------------------------------
    pulse_cab(1);
    serve(1, "S4a");                 -- back to floor 1
    pulse_up(3);                     -- hall-up at floor 3
    serve(3, "S4b");
    assert req_cnt_o = 0 report "S4: hall-up request not cleared" severity failure;

    ---------------------------------------------------------------
    -- S5: hall-down request at floor 4, served at the turning point
    ---------------------------------------------------------------
    pulse_dn(4);                     -- hall-down at floor 4 (only request)
    serve(4, "S5");
    assert req_cnt_o = 0 report "S5: hall-down request not cleared" severity failure;

    ---------------------------------------------------------------
    -- S6: SCAN ordering: from floor 1, cabin 4 + hall-down at 3.
    --     Floor 3 is passed on the way up (no stop), served after
    --     reversing at floor 4.
    ---------------------------------------------------------------
    pulse_cab(1);
    serve(1, "S6a");
    cab_req <= "1000"; hall_dn <= "010"; nxt;       -- cabin 4, dn floor 3
    cab_req <= "0000"; hall_dn <= "000"; nxt;
    wait_floor(3);
    wait for 1 ns;
    assert door_open = '0' report "S6: stopped at floor 3 on the way up" severity failure;
    assert stops_o = exp_stops report "S6: stop counted while passing" severity failure;
    serve(4, "S6b");                 -- cabin request at floor 4
    serve(3, "S6c");                 -- hall-down at floor 3 after reversing
    assert req_cnt_o = 0 report "S6: requests not cleared" severity failure;

    ---------------------------------------------------------------
    -- S7: request registered while moving is stored, shown in view
    --     "01" and served on the way
    ---------------------------------------------------------------
    pulse_cab(1);                    -- from floor 3, go down to floor 1
    wait for 1 ns;
    assert motor_dn = '1' report "S7: motor down never started" severity failure;
    nxt;                             -- align to a falling edge
    cab_req <= "0000"; cab_req(1) <= '1'; nxt;      -- cabin 2 while moving
    cab_req <= "0000"; nxt;
    wait for 1 ns;
    assert req_cnt_o = 2 report "S7: request while moving not stored" severity failure;
    sel_view <= "01";
    wait for 1 ns;
    assert_disp("S7 view 01 req/stops", 2 * 100 + exp_stops);
    sel_view <= "00";
    serve(2, "S7a");                 -- stored request served at floor 2
    serve(1, "S7b");                 -- original request served at floor 1
    assert req_cnt_o = 0 report "S7: requests not cleared" severity failure;

    ---------------------------------------------------------------
    -- S8: several requests on the same floor -> one stop, all cleared
    ---------------------------------------------------------------
    cab_req <= "0010"; hall_up <= "010"; hall_dn <= "001"; nxt;   -- all at floor 2
    cab_req <= "0000"; hall_up <= "000"; hall_dn <= "000"; nxt;
    expect_open(2, "S8");
    assert req_cnt_o = 0 report "S8: requests not all cleared" severity failure;
    expect_close("S8");

    ---------------------------------------------------------------
    -- S9: view "00" shows current floor + next stop while moving;
    --     view "01" shows 0 requests and the stop count
    ---------------------------------------------------------------
    sel_view <= "00";
    pulse_cab(4);                    -- from floor 2
    wait for 1 ns;
    assert floor_o = 2 and dest_o = 4
      report "S9: wrong floor/destination" severity failure;
    assert_disp("S9 view 00 floor/dest", 204);      -- floor 2, dest 4
    serve(4, "S9");
    sel_view <= "01";
    wait for 1 ns;
    assert req_cnt_o = 0 and stops_o = exp_stops
      report "S9: counters wrong" severity failure;
    assert_disp("S9 view 01 req/stops", exp_stops);
    sel_view <= "00";

    ---------------------------------------------------------------
    -- S10: ETA view "10" while moving down three floors: 2 + 2*2 = 6
    ---------------------------------------------------------------
    sel_view <= "10";
    pulse_cab(1);                    -- from floor 4
    wait for 1 ns;
    assert motor_dn = '1' report "S10: motor down never started" severity failure;
    assert led_dn = '1' and led_up = '0'
      report "S10: direction LEDs wrong while moving down" severity failure;
    assert valid_eta = '1' and eta_o = 6
      report "S10: ETA expected 6, got " & integer'image(eta_o) severity failure;
    assert_disp("S10 view 10 eta", 6);
    serve(1, "S10");
    sel_view <= "00";
    wait for 1 ns;
    assert valid_eta = '0' and eta_o = 0
      report "S10: ETA should be invalid when idle with no request" severity failure;

    ---------------------------------------------------------------
    -- S11: view "11" shows the remaining door-open time
    ---------------------------------------------------------------
    sel_view <= "11";
    pulse_cab(1);                    -- current floor
    wait until door_open = '1' for 5 us;
    wait for 1 ns;
    assert door_open = '1' and floor_o = 1
      report "S11: door did not open at floor 1" severity failure;
    assert open_left_o = OPEN_T
      report "S11: open timer expected " & integer'image(OPEN_T) &
             ", got " & integer'image(open_left_o) severity failure;
    assert_disp("S11 view 11 door time", OPEN_T);
    exp_stops := exp_stops + 1;
    nxt; nxt;
    assert stops_o = exp_stops report "S11: stop count" severity failure;
    expect_close("S11");
    sel_view <= "00";

    ---------------------------------------------------------------
    -- S12: obstruction while closing -> door re-opens, hold timer
    --      restarts, no extra stop
    ---------------------------------------------------------------
    exp_stops := exp_stops + 1;
    pulse_cab(1);
    wait until door_open = '0' for 5 us;          -- closing phase started
    wait for 1 ns;
    assert door_open = '0' and door_closed = '0'
      report "S12: door never reached the closing state" severity failure;
    obstruction <= '1';
    wait until door_open = '1' for 5 us;
    wait for 1 ns;
    obstruction <= '0';
    assert door_open = '1' report "S12: obstruction did not re-open the door" severity failure;
    assert open_left_o = OPEN_T report "S12: hold timer did not restart" severity failure;
    assert stops_o = exp_stops report "S12: extra stop counted on re-open" severity failure;
    nxt;
    expect_close("S12");
    assert stops_o = exp_stops report "S12: stop count changed" severity failure;

    ---------------------------------------------------------------
    -- S13: emergency during movement -> motors off at once, LED on,
    --      position and timer frozen, request kept, normal completion
    ---------------------------------------------------------------
    pulse_cab(4);                    -- from floor 1
    wait for 1 ns;
    assert motor_up = '1' report "S13: setup, not moving" severity failure;
    nxt; nxt;
    emergency <= '1'; nxt;
    assert motor_up = '0' and motor_dn = '0'
      report "S13: motor not stopped immediately" severity failure;
    assert led_emergency = '1' report "S13: emergency LED not on" severity failure;
    assert valid_eta = '0' and eta_o = 0
      report "S13: ETA valid during emergency" severity failure;
    assert req_cnt_o = 1 report "S13: request lost in emergency" severity failure;
    fl := floor_o;
    for i in 1 to 40 loop nxt; end loop;
    assert floor_o = fl report "S13: floor changed during emergency" severity failure;
    assert motor_up = '0' and motor_dn = '0'
      report "S13: motor restarted during emergency" severity failure;
    assert req_cnt_o = 1 report "S13: request lost during emergency" severity failure;
    assert stops_o = exp_stops report "S13: stop counted during emergency" severity failure;
    emergency <= '0'; nxt; nxt;
    assert led_emergency = '0' report "S13: emergency LED stuck on" severity failure;
    serve(4, "S13");
    assert req_cnt_o = 0 report "S13: request not cleared after resume" severity failure;

    ---------------------------------------------------------------
    -- S14: fire mode during movement -> requests erased and blocked,
    --      destination floor 1, no intermediate stops, door held open,
    --      arrival counted once, early CLEAR_FIRE ignored, valid exit
    --      and normal operation afterwards
    ---------------------------------------------------------------
    pulse_cab(2);                    -- from floor 4, will be erased by fire
    wait for 1 ns;
    assert motor_dn = '1' report "S14: setup, not moving down" severity failure;
    nxt;
    fire_in <= '1'; nxt;
    fire_in <= '0'; nxt;
    assert led_fire = '1' report "S14: fire LED not on" severity failure;
    assert req_cnt_o = 0 report "S14: requests not erased by fire mode" severity failure;
    assert dest_o = 1 report "S14: destination is not floor 1" severity failure;
    assert valid_eta = '1' report "S14: ETA not valid in fire mode" severity failure;
    pulse_cab(3);
    assert req_cnt_o = 0 report "S14: request accepted during fire mode" severity failure;
    wait_floor(3);
    wait for 1 ns;
    assert door_open = '0' report "S14: stopped at floor 3 on the way to floor 1" severity failure;
    wait_floor(2);
    wait for 1 ns;
    assert door_open = '0' report "S14: stopped at floor 2 on the way to floor 1" severity failure;
    expect_open(1, "S14 arrival");   -- arrival counts as one stop
    for i in 1 to 80 loop nxt; end loop;
    assert door_open = '1' report "S14: door not held open in fire mode" severity failure;
    assert motor_up = '0' and motor_dn = '0'
      report "S14: motor on while held open" severity failure;
    assert stops_o = exp_stops report "S14: arrival not counted exactly once" severity failure;
    assert led_fire = '1' report "S14: fire mode dropped" severity failure;
    -- fire mode persists after the fire input goes low
    for i in 1 to 20 loop nxt; end loop;
    assert led_fire = '1' report "S14: fire mode did not persist" severity failure;
    -- CLEAR_FIRE while fire_in is active: ignored and not remembered
    fire_in <= '1'; clear_fire <= '1'; nxt;
    fire_in <= '0'; clear_fire <= '0'; nxt;
    assert led_fire = '1' report "S14: CLEAR_FIRE accepted while fire active" severity failure;
    for i in 1 to 10 loop nxt; end loop;
    assert led_fire = '1' report "S14: rejected CLEAR_FIRE was remembered" severity failure;
    -- valid exit
    clear_fire <= '1'; nxt;
    clear_fire <= '0'; nxt;
    assert led_fire = '0' report "S14: fire mode not cleared" severity failure;
    expect_close("S14 fire");
    assert valid_eta = '0' report "S14: ETA valid with no request" severity failure;
    -- normal operation resumes
    pulse_cab(2);
    serve(2, "S14 resume");
    assert req_cnt_o = 0 report "S14: request not cleared after fire" severity failure;

    report "tb_top_elevator PASSED (14 scenarios)" severity note;
    done <= true; wait;
  end process;
end architecture;
