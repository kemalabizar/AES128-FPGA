-- UART Loopback test top-level for DE1 (version 0.1)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 26/11/2026: Diuji di Questa, belum diuji di board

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

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity UART_Loopback is
	generic (CLKS_PER_BIT : integer := 434);
	port (
		CLOCK_50	: in std_logic;
		KEY			: in std_logic_vector (3 downto 0);
		UART_RXD	: in std_logic;
		UART_TXD	: out std_logic;
		LEDR		: out std_logic_vector (9 downto 0)
	);
end entity UART_Loopback;

architecture RTL of UART_Loopback is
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
	signal rst		: std_logic;
	signal rx_byte	: std_logic_vector (7 downto 0);
	signal rx_valid	: std_logic;
	signal tx_busy	: std_logic;
	-- One-byte buffer: a new byte can arrive while the previous one is still being sent
	signal buf		: std_logic_vector (7 downto 0) := (others => '0');
	signal buf_full	: std_logic := '0';
	signal tx_byte	: std_logic_vector (7 downto 0) := (others => '0');
	signal tx_start	: std_logic := '0';
begin
	rst <= not KEY(0);

	Receiver : UART_RX
		generic map (CLKS_PER_BIT => CLKS_PER_BIT)
		port map (
			clk => CLOCK_50, rst => rst, rx => UART_RXD,
			rx_data => rx_byte, rx_valid => rx_valid
		);

	Transmitter : UART_TX
		generic map (CLKS_PER_BIT => CLKS_PER_BIT)
		port map (
			clk => CLOCK_50, rst => rst, tx_start => tx_start,
			tx_data => tx_byte, tx => UART_TXD, tx_busy => tx_busy
		);

	process (CLOCK_50) begin
		if rising_edge(CLOCK_50) then
			tx_start <= '0';								-- default: pulse lasts one clock
			if rst = '1' then
				buf_full <= '0';
			else
				if buf_full = '1' and tx_busy = '0' and tx_start = '0' then
					tx_byte		<= buf;
					tx_start	<= '1';
					buf_full	<= '0';
				end if;
				if rx_valid = '1' then
					buf			<= rx_byte;
					buf_full	<= '1';
				end if;
			end if;
		end if;
	end process;

	LEDR (7 downto 0)	<= rx_byte;
	LEDR (8)			<= tx_busy;
	LEDR (9)			<= '0';
end architecture RTL;
