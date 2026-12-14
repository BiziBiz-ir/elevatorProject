-- =============================================================
-- Step 14: top_elevator  (STRUCTURAL top level)
-- Only instantiates the units and connects them with port maps.
-- The only logic here is wiring: mapping the specification's request
-- ports to the floor-indexed vectors, and the LED outputs.
--
-- Inputs
--   cab_req(3 downto 0)  : bit i = cabin button of floor i+1
--   hall_up(2 downto 0)  : bit i = hall "up" button of floor i+1 (floors 1-3)
--   hall_dn(2 downto 0)  : bit i = hall "down" button of floor i+2 (floors 2-4)
--   emergency, fire_in, clear_fire, obstruction, sel_view(1 downto 0)
-- Outputs
--   motor_up, motor_dn, door_open, door_closed
--   led_up, led_dn (direction), led_emergency (alarm), led_fire
--   valid_eta
--   seg3..seg0 : four seven-segment groups (g f e d c b a, active high),
--                seg3 is the leftmost digit
--   floor_o .. open_left_o : plain status values (also shown on the
--                display) for observation in the testbench
-- Generics: clock divider and all times (defaults: 50 MHz clock, 2 s per
-- floor, 5 s door open, 1 s door closing).
-- =============================================================
library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity top_elevator is
  generic (
    CLK_DIV           : positive := DEF_CLK_DIV;
    MOVE_TIME_S       : positive := DEF_MOVE_TIME_S;
    DOOR_OPEN_TIME_S  : positive := DEF_DOOR_OPEN_TIME_S;
    DOOR_CLOSE_TIME_S : positive := DEF_DOOR_CLOSE_TIME_S
  );
  port (
    clk           : in  std_logic;
    rst           : in  std_logic;                      -- synchronous, active high

    cab_req       : in  std_logic_vector(3 downto 0);
    hall_up       : in  std_logic_vector(2 downto 0);
    hall_dn       : in  std_logic_vector(2 downto 0);
    emergency     : in  std_logic;
    fire_in       : in  std_logic;
    clear_fire    : in  std_logic;
    obstruction   : in  std_logic;
    sel_view      : in  std_logic_vector(1 downto 0);

    motor_up      : out std_logic;
    motor_dn      : out std_logic;
    door_open     : out std_logic;
    door_closed   : out std_logic;
    led_up        : out std_logic;
    led_dn        : out std_logic;
    led_emergency : out std_logic;
    led_fire      : out std_logic;
    valid_eta     : out std_logic;
    seg3          : out std_logic_vector(6 downto 0);
    seg2          : out std_logic_vector(6 downto 0);
    seg1          : out std_logic_vector(6 downto 0);
    seg0          : out std_logic_vector(6 downto 0);

    -- status values (observation only)
    floor_o       : out floor_t;
    dest_o        : out floor_t;
    req_cnt_o     : out integer range 0 to 10;
    stops_o       : out integer range 0 to 99;
    eta_o         : out secs_t;
    open_left_o   : out secs_t
  );
end entity top_elevator;

architecture structural of top_elevator is
  -- clock enable and modes
  signal tick_1s   : std_logic;
  signal fire_mode : std_logic;

  -- requests
  signal cab_in, up_in, dn_in : floor_vec_t;
  signal cab_q,  up_q,  dn_q  : floor_vec_t;
  signal clr_en, clr_up_en, clr_dn_en : std_logic;
  signal clr_floor : floor_t;

  -- scheduler
  signal s_valid, s_stop, s_clr_up, s_clr_dn : std_logic;
  signal s_target : floor_t;
  signal s_dir    : dir_t;

  -- door
  signal open_req, hold_open : std_logic;
  signal door_closed_s, door_open_s, door_closing_s, opened_pulse : std_logic;
  signal open_left, close_left : secs_t;

  -- motion
  signal floor_s    : floor_t;
  signal dir_s      : dir_t;
  signal motor_up_s, motor_dn_s, moving_s : std_logic;
  signal move_left  : secs_t;
  signal dest_valid : std_logic;
  signal dest_floor : floor_t;

  -- counters / ETA
  signal stops_s    : integer range 0 to 99;
  signal req_cnt_s  : integer range 0 to 10;
  signal eta_s      : secs_t;
  signal valid_eta_s: std_logic;

  -- display chain
  signal bcd_floor, bcd_dest, bcd_req, bcd_stop, bcd_eta, bcd_open
                    : std_logic_vector(15 downto 0);
  signal digits     : std_logic_vector(15 downto 0);
  -- bin2bcd takes secs_t (0..9999); these carry the smaller values to it
  signal floor_num, dest_num, req_num, stop_num : secs_t;
begin

  -- ---------- input mapping (specification ports -> floor-indexed vectors) ----------
  cab_in <= (1 => cab_req(0), 2 => cab_req(1), 3 => cab_req(2), 4 => cab_req(3));
  up_in  <= (1 => hall_up(0), 2 => hall_up(1), 3 => hall_up(2), 4 => '0');
  dn_in  <= (1 => '0',        2 => hall_dn(0), 3 => hall_dn(1), 4 => hall_dn(2));

  -- ---------- units ----------
  u_tick : entity work.tick_gen
    generic map (CLK_DIV => CLK_DIV)
    port map (clk => clk, rst => rst, en => '1', tick_1s => tick_1s);

  u_fire : entity work.fire_mode_reg
    port map (clk => clk, rst => rst, fire_in => fire_in,
              clear_fire => clear_fire, fire_mode => fire_mode);

  u_req : entity work.request_reg
    port map (clk => clk, rst => rst, fire_mode => fire_mode,
              cab_in => cab_in, up_in => up_in, dn_in => dn_in,
              clr_en => clr_en, clr_floor => clr_floor,
              clr_up_en => clr_up_en, clr_dn_en => clr_dn_en,
              cab_q => cab_q, up_q => up_q, dn_q => dn_q);

  u_sched : entity work.scan_scheduler
    port map (cur_floor => floor_s, cur_dir => dir_s,
              cab_req => cab_q, up_req => up_q, dn_req => dn_q,
              target_valid => s_valid, target_floor => s_target,
              next_dir => s_dir, stop_here => s_stop,
              clr_up_here => s_clr_up, clr_dn_here => s_clr_dn);

  u_door : entity work.door_ctrl
    generic map (DOOR_OPEN_TIME_S => DOOR_OPEN_TIME_S,
                 DOOR_CLOSE_TIME_S => DOOR_CLOSE_TIME_S)
    port map (clk => clk, rst => rst, tick_1s => tick_1s, freeze => emergency,
              open_req => open_req, hold_open => hold_open,
              obstruction => obstruction,
              door_closed => door_closed_s, door_open => door_open_s,
              door_closing => door_closing_s, opened_pulse => opened_pulse,
              open_left_s => open_left, close_left_s => close_left);

  u_mot : entity work.motion_ctrl
    generic map (MOVE_TIME_S => MOVE_TIME_S)
    port map (clk => clk, rst => rst, tick_1s => tick_1s,
              emergency => emergency, fire_mode => fire_mode,
              sched_valid => s_valid, sched_target => s_target,
              sched_next_dir => s_dir, sched_stop => s_stop,
              sched_clr_up => s_clr_up, sched_clr_dn => s_clr_dn,
              door_closed => door_closed_s, open_req => open_req,
              hold_open => hold_open,
              clr_en => clr_en, clr_floor => clr_floor,
              clr_up_en => clr_up_en, clr_dn_en => clr_dn_en,
              cur_floor => floor_s, cur_dir => dir_s,
              motor_up => motor_up_s, motor_dn => motor_dn_s, moving => moving_s,
              move_left_s => move_left,
              dest_valid => dest_valid, dest_floor => dest_floor);

  u_stops : entity work.stop_counter
    port map (clk => clk, rst => rst, inc => opened_pulse, count => stops_s);

  u_eta : entity work.eta_calc
    generic map (MOVE_TIME_S => MOVE_TIME_S)
    port map (cur_floor => floor_s, cur_dir => dir_s,
              dest_valid => dest_valid, dest_floor => dest_floor,
              moving => moving_s, move_left_s => move_left,
              close_left_s => close_left, emergency => emergency,
              eta_s => eta_s, valid_eta => valid_eta_s);

  u_cnt : entity work.req_count
    port map (cab_req => cab_q, up_req => up_q, dn_req => dn_q, count => req_cnt_s);

  -- ---------- display chain: binary -> BCD -> multiplexer -> 7-segment ----------
  floor_num <= floor_s;
  dest_num  <= dest_floor;
  req_num   <= req_cnt_s;
  stop_num  <= stops_s;

  u_b_floor : entity work.bin2bcd port map (bin_in => floor_num,  bcd_out => bcd_floor);
  u_b_dest  : entity work.bin2bcd port map (bin_in => dest_num,   bcd_out => bcd_dest);
  u_b_req   : entity work.bin2bcd port map (bin_in => req_num,    bcd_out => bcd_req);
  u_b_stop  : entity work.bin2bcd port map (bin_in => stop_num,   bcd_out => bcd_stop);
  u_b_eta   : entity work.bin2bcd port map (bin_in => eta_s,      bcd_out => bcd_eta);
  u_b_open  : entity work.bin2bcd port map (bin_in => open_left,  bcd_out => bcd_open);

  u_mux : entity work.display_mux
    port map (sel_view => sel_view, floor_bcd => bcd_floor, dest_bcd => bcd_dest,
              req_bcd => bcd_req, stop_bcd => bcd_stop, eta_bcd => bcd_eta,
              open_bcd => bcd_open, digits => digits);

  u_seg3 : entity work.seg7_dec port map (bcd => digits(15 downto 12), seg => seg3);
  u_seg2 : entity work.seg7_dec port map (bcd => digits(11 downto 8),  seg => seg2);
  u_seg1 : entity work.seg7_dec port map (bcd => digits(7 downto 4),   seg => seg1);
  u_seg0 : entity work.seg7_dec port map (bcd => digits(3 downto 0),   seg => seg0);

  -- ---------- outputs ----------
  motor_up      <= motor_up_s;
  motor_dn      <= motor_dn_s;
  door_open     <= door_open_s;
  door_closed   <= door_closed_s;
  led_up        <= '1' when dir_s = DIR_UP   else '0';
  led_dn        <= '1' when dir_s = DIR_DOWN else '0';
  led_emergency <= emergency;                 -- emergency alarm
  led_fire      <= fire_mode;
  valid_eta     <= valid_eta_s;

  floor_o     <= floor_s;
  dest_o      <= dest_floor;
  req_cnt_o   <= req_cnt_s;
  stops_o     <= stops_s;
  eta_o       <= eta_s;
  open_left_o <= open_left;

end architecture structural;
