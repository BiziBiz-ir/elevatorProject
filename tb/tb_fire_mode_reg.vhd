library ieee;
use ieee.std_logic_1164.all;

entity tb_fire_mode_reg is end entity;

architecture sim of tb_fire_mode_reg is
  signal clk, rst, fire_in, clear_fire, fire_mode : std_logic := '0';
  signal done : boolean := false;
begin
  clk <= not clk after 5 ns when not done else clk;

  dut : entity work.fire_mode_reg
    port map (clk => clk, rst => rst, fire_in => fire_in,
              clear_fire => clear_fire, fire_mode => fire_mode);

  process
    procedure nxt is begin wait until falling_edge(clk); end procedure;
  begin
    rst <= '1'; nxt; nxt; rst <= '0'; nxt;
    assert fire_mode = '0' report "T0: fire set after reset" severity failure;

    -- T1: CLEAR_FIRE without fire does nothing
    clear_fire <= '1'; nxt; clear_fire <= '0'; nxt;
    assert fire_mode = '0' report "T1: clear changed idle state" severity failure;

    -- T2: a one-cycle fire pulse is stored
    fire_in <= '1'; nxt; fire_in <= '0'; nxt; nxt;
    assert fire_mode = '1' report "T2: fire not stored" severity failure;

    -- T3: stays active without CLEAR_FIRE
    nxt; nxt; nxt;
    assert fire_mode = '1' report "T3: fire dropped by itself" severity failure;

    -- T4: CLEAR_FIRE while fire input is active is ignored and not remembered
    fire_in <= '1'; nxt;
    clear_fire <= '1'; nxt; nxt; clear_fire <= '0'; nxt;
    assert fire_mode = '1' report "T4: cleared while fire input active" severity failure;
    fire_in <= '0'; nxt; nxt;
    assert fire_mode = '1' report "T4: early clear was remembered" severity failure;

    -- T5: fire input low + CLEAR_FIRE -> exit
    clear_fire <= '1'; nxt; clear_fire <= '0'; nxt;
    assert fire_mode = '0' report "T5: did not exit fire mode" severity failure;

    -- T6: fire and clear in the same cycle -> fire wins
    fire_in <= '1'; clear_fire <= '1'; nxt; fire_in <= '0'; clear_fire <= '0'; nxt;
    assert fire_mode = '1' report "T6: clear won over fire" severity failure;

    -- T7: reset clears the register
    rst <= '1'; nxt; rst <= '0'; nxt;
    assert fire_mode = '0' report "T7: reset did not clear" severity failure;

    report "tb_fire_mode_reg PASSED" severity note;
    done <= true; wait;
  end process;
end architecture;
