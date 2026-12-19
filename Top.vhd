-- AES128-FPGA top-level for DE1 (version 0.1)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 18/12/2026: Diuji di Questa lewat tb_Top.vhd (NIST SP 800-38A F.3.13/F.3.14), hasil benar, belum diuji di board

--	MIT License
--
--	Copyright (c) 2026 KemalAbizar, galvin-cloud, hanifaziz123
--
--	Permission is hereby granted, free of charge, to any person obtaining a copy
--	of this software and associated documentation files (the "Software"), to deal
--	in the Software without restriction, including without limitation the rights
--	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
--	copies of the Software, and to permit persons to whom the Software is
--	furnished to do so, subject to the following conditions:
--
--	The above copyright notice and this permission notice shall be included in all
--	copies or substantial portions of the Software.
--
--	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
--	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
--	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
--	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
--	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
--	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
--	SOFTWARE.

--   PC -> UART_RX -> UART_RX128 -> Controller -> AES128_CFB (AES128_Core) -> UART_TX128 -> UART_TX -> PC
-- KEY0 = reset. LEDR(7..0) = last received byte, LEDR(8) = sending, LEDR(9) = busy with a message.
-- The AES key is fixed here (AES_KEY generic). Default is the NIST SP 800-38A test key.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity Top is
	generic (
		CLKS_PER_BIT	: integer := 434;										-- 50 MHz / 115200 baud
		TIMEOUT_CLKS	: integer := 25000000;									-- 0.5 s, see Controller.vhd
		AES_KEY			: std_logic_vector (127 downto 0) := x"2b7e151628aed2a6abf7158809cf4f3c"
	);
	port (
		CLOCK_50	: in std_logic;
		KEY			: in std_logic_vector (3 downto 0);
		UART_RXD	: in std_logic;
		UART_TXD	: out std_logic;
		LEDR		: out std_logic_vector (9 downto 0)
	);
end entity Top;

architecture RTL of Top is
	component UART_RX is
		generic (CLKS_PER_BIT : integer := 434);
		port (
			clk			: in std_logic;
			rst			: in std_logic;
			rx			: in std_logic;
			rx_data		: out std_logic_vector (7 downto 0);
			rx_valid	: out std_logic
		);
	end component UART_RX;
	component UART_TX is
		generic (CLKS_PER_BIT : integer := 434);
		port (
			clk			: in std_logic;
			rst			: in std_logic;
			tx_start	: in std_logic;
			tx_data		: in std_logic_vector (7 downto 0);
			tx			: out std_logic;
			tx_busy		: out std_logic
		);
	end component UART_TX;
	component UART_RX128 is
		port (
			clk			: in std_logic;
			rst			: in std_logic;
			enable		: in std_logic;
			rx_data		: in std_logic_vector (7 downto 0);
			rx_valid	: in std_logic;
			block_out	: out std_logic_vector (127 downto 0);
			block_valid	: out std_logic
		);
	end component UART_RX128;
	component UART_TX128 is
		port (
			clk			: in std_logic;
			rst			: in std_logic;
			block_in	: in std_logic_vector (127 downto 0);
			block_start	: in std_logic;
			block_busy	: out std_logic;
			block_done	: out std_logic;
			tx_data		: out std_logic_vector (7 downto 0);
			tx_start	: out std_logic;
			tx_busy		: in std_logic
		);
	end component UART_TX128;
	component AES128_CFB is
		port (
			clk			: in std_logic;
			rst			: in std_logic;
			key			: in std_logic_vector (127 downto 0);
			iv			: in std_logic_vector (127 downto 0);
			load_iv		: in std_logic;
			decrypt		: in std_logic;
			data_in		: in std_logic_vector (127 downto 0);
			start		: in std_logic;
			data_out	: out std_logic_vector (127 downto 0);
			done		: out std_logic
		);
	end component AES128_CFB;
	component Controller is
		generic (TIMEOUT_CLKS : integer := 25000000);
		port (
			clk				: in std_logic;
			rst				: in std_logic;
			rx_data			: in std_logic_vector (7 downto 0);
			rx_valid		: in std_logic;
			rx128_enable	: out std_logic;
			rx_block		: in std_logic_vector (127 downto 0);
			rx_block_valid	: in std_logic;
			cfb_load_iv		: out std_logic;
			cfb_decrypt		: out std_logic;
			cfb_data		: out std_logic_vector (127 downto 0);
			cfb_start		: out std_logic;
			cfb_done		: in std_logic;
			tx_block_start	: out std_logic;
			tx_block_done	: in std_logic;
			busy			: out std_logic
		);
	end component Controller;

	signal rst				: std_logic;
	-- UART_RX -> UART_RX128 / Controller
	signal rx_data			: std_logic_vector (7 downto 0);
	signal rx_valid			: std_logic;
	-- UART_RX128 -> Controller
	signal rx128_enable		: std_logic;
	signal rx_block			: std_logic_vector (127 downto 0);
	signal rx_block_valid	: std_logic;
	-- Controller <-> AES128_CFB
	signal cfb_load_iv		: std_logic;
	signal cfb_decrypt		: std_logic;
	signal cfb_data			: std_logic_vector (127 downto 0);
	signal cfb_start		: std_logic;
	signal cfb_out			: std_logic_vector (127 downto 0);
	signal cfb_done			: std_logic;
	-- Controller <-> UART_TX128
	signal tx_block_start	: std_logic;
	signal tx_block_busy	: std_logic;
	signal tx_block_done	: std_logic;
	-- UART_TX128 <-> UART_TX
	signal tx_data			: std_logic_vector (7 downto 0);
	signal tx_start			: std_logic;
	signal tx_busy			: std_logic;
	--
	signal ctrl_busy		: std_logic;
begin
	rst <= not KEY(0);										-- KEY0 pressed = '0'

	Receiver : UART_RX
		generic map (CLKS_PER_BIT => CLKS_PER_BIT)
		port map (
			clk => CLOCK_50, rst => rst, rx => UART_RXD,
			rx_data => rx_data, rx_valid => rx_valid
		);

	Block_Receiver : UART_RX128
		port map (
			clk => CLOCK_50, rst => rst, enable => rx128_enable,
			rx_data => rx_data, rx_valid => rx_valid,
			block_out => rx_block, block_valid => rx_block_valid
		);

	Control : Controller
		generic map (TIMEOUT_CLKS => TIMEOUT_CLKS)
		port map (
			clk => CLOCK_50, rst => rst,
			rx_data => rx_data, rx_valid => rx_valid,
			rx128_enable => rx128_enable, rx_block => rx_block, rx_block_valid => rx_block_valid,
			cfb_load_iv => cfb_load_iv, cfb_decrypt => cfb_decrypt, cfb_data => cfb_data,
			cfb_start => cfb_start, cfb_done => cfb_done,
			tx_block_start => tx_block_start, tx_block_done => tx_block_done,
			busy => ctrl_busy
		);

	Cipher : AES128_CFB
		port map (
			clk => CLOCK_50, rst => rst, key => AES_KEY,
			iv => cfb_data, load_iv => cfb_load_iv, decrypt => cfb_decrypt,
			data_in => cfb_data, start => cfb_start,
			data_out => cfb_out, done => cfb_done
		);

	Block_Transmitter : UART_TX128
		port map (
			clk => CLOCK_50, rst => rst,
			block_in => cfb_out, block_start => tx_block_start,
			block_busy => tx_block_busy, block_done => tx_block_done,
			tx_data => tx_data, tx_start => tx_start, tx_busy => tx_busy
		);

	Transmitter : UART_TX
		generic map (CLKS_PER_BIT => CLKS_PER_BIT)
		port map (
			clk => CLOCK_50, rst => rst, tx_start => tx_start,
			tx_data => tx_data, tx => UART_TXD, tx_busy => tx_busy
		);

	LEDR (7 downto 0)	<= rx_data;
	LEDR (8)			<= tx_block_busy;
	LEDR (9)			<= ctrl_busy;
end architecture RTL;
