-- SPDX-License-Identifier: GPL-3.0-or-later
-- COP420 wrapper for Arnim Laeuger's T400 core: program memory outside,
-- divide by 16 clock option, no tristates.
library ieee;
use ieee.std_logic_1164.all;
use work.t400_opt_pack.all;

entity cop420 is
  port (
    clk_i      : in  std_logic;
    ce_i       : in  std_logic;
    reset_n_i  : in  std_logic;
    rom_addr_o : out std_logic_vector(9 downto 0);
    rom_data_i : in  std_logic_vector(7 downto 0);
    l_o        : out std_logic_vector(7 downto 0);
    d_o        : out std_logic_vector(3 downto 0);
    g_i        : in  std_logic_vector(3 downto 0);
    in_i       : in  std_logic_vector(3 downto 0)
  );
end cop420;

architecture struct of cop420 is
  signal dm_addr : std_logic_vector(5 downto 0);
  signal dm_we   : std_logic;
  signal dm_wd   : std_logic_vector(3 downto 0);
  signal dm_rd   : std_logic_vector(3 downto 0);
  signal l_q     : std_logic_vector(7 downto 0);
  signal l_en    : std_logic_vector(7 downto 0);
begin

  core_b : entity work.t400_core
    generic map (
      opt_type_g   => t400_opt_type_420_c,
      opt_ck_div_g => t400_opt_ck_div_16_c
    )
    port map (
      ck_i      => clk_i,
      ck_en_i   => ce_i,
      por_n_i   => reset_n_i,
      reset_n_i => reset_n_i,
      cko_i     => '0',
      pm_addr_o => rom_addr_o,
      pm_data_i => rom_data_i,
      dm_addr_o => dm_addr,
      dm_we_o   => dm_we,
      dm_data_o => dm_wd,
      dm_data_i => dm_rd,
      io_l_i    => (others => '1'),
      io_l_o    => l_q,
      io_l_en_o => l_en,
      io_d_o    => d_o,
      io_d_en_o => open,
      io_g_i    => g_i,
      io_g_o    => open,
      io_g_en_o => open,
      io_in_i   => in_i,
      si_i      => '0',
      so_o      => open,
      so_en_o   => open,
      sk_o      => open,
      sk_en_o   => open
    );

  -- outputs that are off float high
  l_o <= l_q or not l_en;

  dmem_b : entity work.generic_ram_ena
    generic map (addr_width_g => 6, data_width_g => 4)
    port map (
      clk_i => clk_i,
      a_i   => dm_addr,
      we_i  => dm_we,
      ena_i => ce_i,
      d_i   => dm_wd,
      d_o   => dm_rd
    );

end struct;
