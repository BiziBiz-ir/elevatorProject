library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_door_ctrl is end entity;

architecture sim of tb_door_ctrl is
  constant OPEN_T  : positive := 5;
  constant CLOSE_T : positive := 2;

  signal clk, rst, tick, freeze, open_req, hold, obst : std_logic := '0';
  signal closed, opened, closing, pulse : std_logic;
  signal open_left, close_left : secs_t;
  signal done : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  dut : entity work.door_ctrl
    generic map (DOOR_OPEN_TIME_S => OPEN_T, DOOR_CLOSE_TIME_S => CLOSE_T)
    port map (clk => clk, rst => rst, tick_1s => tick, freeze => freeze,
              open_req => open_req, hold_open => hold, obstruction => obst,
              door_closed => closed, door_open => opened, door_closing => closing,
              opened_pulse => pulse, open_left_s => open_left,
              close_left_s => close_left);

  process
    procedure nxt is begin wait until falling_edge(clk); end procedure;
    -- one 1-second tick (one clock wide)
    procedure sec is begin tick <= '1'; nxt; tick <= '0'; nxt; end procedure;
    procedure sec (n : natural) is begin for i in 1 to n loop sec; end loop; end procedure;
    -- one-cycle command pulse
    procedure req is begin open_req <= '1'; nxt; open_req <= '0'; nxt; end procedure;
  begin
    -- T0 reset state
    rst <= '1'; nxt; nxt; rst <= '0'; nxt;
    assert closed = '1' and opened = '0' and closing = '0'
      report "T0: not closed after reset" severity failure;
    assert open_left = 0 and close_left = 0 and pulse = '0'
      report "T0: timers/pulse not zero" severity failure;

    -- T1 open request: door opens, one stop pulse (exactly one cycle)
    open_req <= '1'; nxt; open_req <= '0';
    assert opened = '1' and closed = '0' report "T1: door did not open" severity failure;
    assert pulse = '1' report "T1: no stop pulse" severity failure;
    assert open_left = OPEN_T and close_left = OPEN_T + CLOSE_T
      report "T1: wrong timer start values" severity failure;
    nxt;
    assert pulse = '0' report "T1: pulse longer than one cycle" severity failure;

    -- T2 open for exactly OPEN_T ticks, then closing, then closed
    sec(OPEN_T - 1);
    assert opened = '1' and open_left = 1 report "T2: closed too early" severity failure;
    sec;
    assert closing = '1' and opened = '0' and open_left = 0 and close_left = CLOSE_T
      report "T2: did not enter closing" severity failure;
    assert closed = '0' report "T2: closed flag high while closing" severity failure;
    sec(CLOSE_T - 1);
    assert closing = '1' and close_left = 1 report "T2: closing too short" severity failure;
    sec;
    assert closed = '1' and open_left = 0 and close_left = 0
      report "T2: not fully closed" severity failure;

    -- T3 obstruction while closing: re-opens, timer restarts, no new stop count
    req; sec(OPEN_T);
    assert closing = '1' report "T3: setup, not closing" severity failure;
    obst <= '1'; nxt; obst <= '0';
    assert opened = '1' and open_left = OPEN_T
      report "T3: no re-open / timer not restarted" severity failure;
    assert pulse = '0' report "T3: re-open counted as new stop" severity failure;
    sec(OPEN_T + CLOSE_T);
    assert closed = '1' report "T3: did not close after re-open" severity failure;

    -- T4 obstruction while OPEN is ignored
    req; sec(2);
    assert open_left = OPEN_T - 2 report "T4: setup" severity failure;
    obst <= '1'; nxt; obst <= '0'; nxt;
    assert open_left = OPEN_T - 2 report "T4: obstruction wrongly restarted open timer" severity failure;
    sec(OPEN_T - 2 + CLOSE_T);
    assert closed = '1' report "T4: did not close" severity failure;

    -- T5 emergency freeze stops the timers, then resumes
    req; sec(2);
    freeze <= '1'; nxt;
    sec(10);
    assert opened = '1' and open_left = OPEN_T - 2
      report "T5: timer moved during freeze" severity failure;
    freeze <= '0'; nxt;
    sec(OPEN_T - 2 + CLOSE_T);
    assert closed = '1' report "T5: did not resume/close after freeze" severity failure;

    -- T6 new request while open restarts the hold time without a new stop pulse
    req; sec(3);
    open_req <= '1'; nxt; open_req <= '0';
    assert pulse = '0' report "T6: restart counted as new stop" severity failure;
    assert open_left = OPEN_T report "T6: timer not restarted" severity failure;
    sec(OPEN_T + CLOSE_T);
    assert closed = '1' report "T6: did not close" severity failure;

    -- T7 hold_open (fire at floor 1): opens, stays open, resumes when released
    hold <= '1'; nxt;
    assert opened = '1' and pulse = '1' report "T7: hold did not open door" severity failure;
    sec(20);
    assert opened = '1' and open_left = OPEN_T
      report "T7: door left open state during hold" severity failure;
    hold <= '0'; nxt;
    sec(OPEN_T + CLOSE_T);
    assert closed = '1' report "T7: did not close after hold released" severity failure;

    report "tb_door_ctrl PASSED" severity note;
    done <= true; wait;
  end process;
end architecture;
