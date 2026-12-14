library ieee;
use ieee.std_logic_1164.all;
use work.elevator_pkg.all;

entity tb_request_reg is end entity;

architecture sim of tb_request_reg is
  signal clk, rst, fire              : std_logic := '0';
  signal clr_en, clr_up_en, clr_dn_en: std_logic := '0';
  signal clr_floor                   : floor_t := 1;
  signal cab_in, up_in, dn_in        : floor_vec_t := (others => '0');
  signal cab_q, up_q, dn_q           : floor_vec_t;
  signal done                        : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  dut : entity work.request_reg
    port map (clk => clk, rst => rst, fire_mode => fire,
              cab_in => cab_in, up_in => up_in, dn_in => dn_in,
              clr_en => clr_en, clr_floor => clr_floor,
              clr_up_en => clr_up_en, clr_dn_en => clr_dn_en,
              cab_q => cab_q, up_q => up_q, dn_q => dn_q);

  process
    procedure nxt is begin wait until falling_edge(clk); end procedure;
  begin
    -- Inputs are changed on falling edges, outputs checked on falling
    -- edges: the rising edge in between is the one the DUT samples.
    rst <= '1'; nxt; nxt; rst <= '0'; nxt;
    assert cab_q = "0000" and up_q = "0000" and dn_q = "0000"
      report "T0: not empty after reset" severity failure;

    -- T1: one-cycle cabin pulse (floor 3) is latched and kept
    cab_in <= "0010"; nxt; cab_in <= "0000"; nxt;
    assert cab_q = "0010" report "T1: cab(3) not latched" severity failure;
    nxt; nxt;
    assert cab_q = "0010" report "T1: cab(3) lost after release" severity failure;

    -- T2: hall pulses; nonexistent up(4) and dn(1) must be ignored
    up_in <= "1111"; dn_in <= "1111"; nxt; up_in <= "0000"; dn_in <= "0000"; nxt;
    assert up_q = "1110" report "T2: up_q wrong" severity failure;
    assert dn_q = "0111" report "T2: dn_q wrong" severity failure;

    -- T3: clear floor 3 (cabin only); hall requests stay
    clr_floor <= 3; clr_en <= '1'; nxt; clr_en <= '0'; nxt;
    assert cab_q = "0000" report "T3: cab(3) not cleared" severity failure;
    assert up_q = "1110" and dn_q = "0111"
      report "T3: hall requests wrongly cleared" severity failure;

    -- T4: clear floor 3 hall-up, then hall-down; others preserved
    clr_en <= '1'; clr_up_en <= '1'; nxt; clr_en <= '0'; clr_up_en <= '0'; nxt;
    assert up_q = "1100" and dn_q = "0111"
      report "T4a: up(3) clear wrong" severity failure;
    clr_en <= '1'; clr_dn_en <= '1'; nxt; clr_en <= '0'; clr_dn_en <= '0'; nxt;
    assert up_q = "1100" and dn_q = "0101"
      report "T4b: dn(3) clear wrong" severity failure;

    -- T5: set and clear in the same cycle -> clear wins
    cab_in <= "0100"; clr_floor <= 2; clr_en <= '1'; nxt;
    cab_in <= "0000"; clr_en <= '0'; nxt;
    assert cab_q = "0000" report "T5: clear did not win over set" severity failure;

    -- T6: fire mode erases everything and blocks new requests
    cab_in <= "1000"; nxt; cab_in <= "0000"; nxt;
    assert cab_q = "1000" report "T6: setup failed" severity failure;
    fire <= '1'; nxt; nxt;
    assert cab_q = "0000" and up_q = "0000" and dn_q = "0000"
      report "T6: fire did not erase requests" severity failure;
    cab_in <= "1111"; up_in <= "1111"; nxt; cab_in <= "0000"; up_in <= "0000"; nxt;
    assert cab_q = "0000" and up_q = "0000"
      report "T6: request accepted during fire" severity failure;
    fire <= '0'; nxt;
    cab_in <= "0001"; nxt; cab_in <= "0000"; nxt;
    assert cab_q = "0001" report "T6: not accepting after fire ends" severity failure;

    report "tb_request_reg PASSED" severity note;
    done <= true; wait;
  end process;
end architecture;
