-- UART 128-bit block transmitter (version 0.1)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 18/12/2026: Diuji di Questa lewat tb_Top.vhd (NIST SP 800-38A F.3.13/F.3.14), hasil benar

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

-- Sends one 128-bit block as 16 bytes through UART_TX, bits 127..120 first.
-- Usage: pulse block_start = '1' for one clock with block_in valid.
-- block_done = '1' for one clock after the 16th byte has been sent.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity UART_TX128 is
	port (
		clk			: in std_logic;
		rst			: in std_logic;
		block_in	: in std_logic_vector (127 downto 0);
		block_start	: in std_logic;
		block_busy	: out std_logic;
		block_done	: out std_logic;
		tx_data		: out std_logic_vector (7 downto 0);	-- to UART_TX
		tx_start	: out std_logic;						-- to UART_TX
		tx_busy		: in std_logic							-- from UART_TX
	);
end entity UART_TX128;

architecture RTL of UART_TX128 is
	-- SEND_BYTE  : give the top byte to UART_TX
	-- WAIT_START : wait until UART_TX says busy (it started)
	-- WAIT_DONE  : wait until UART_TX is not busy (byte finished)
	type state_t is (IDLE, SEND_BYTE, WAIT_START, WAIT_DONE);
	signal state		: state_t := IDLE;
	signal shift_reg	: std_logic_vector (127 downto 0) := (others => '0');
	signal byte_cnt		: integer range 0 to 15 := 0;
begin
	process (clk) begin
		if rising_edge(clk) then
			tx_start	<= '0';								-- default: pulses last one clock
			block_done	<= '0';
			if rst = '1' then
				state		<= IDLE;
				byte_cnt	<= 0;
			else
				case state is

					when IDLE =>
						if block_start = '1' then
							shift_reg	<= block_in;
							byte_cnt	<= 0;
							state		<= SEND_BYTE;
						end if;

					when SEND_BYTE =>
						tx_start	<= '1';
						state		<= WAIT_START;

					when WAIT_START =>
						if tx_busy = '1' then
							state <= WAIT_DONE;
						end if;

					when WAIT_DONE =>
						if tx_busy = '0' then
							shift_reg <= shift_reg (119 downto 0) & x"00";	-- next byte to the top
							if byte_cnt = 15 then
								block_done	<= '1';
								state		<= IDLE;
							else
								byte_cnt	<= byte_cnt + 1;
								state		<= SEND_BYTE;
							end if;
						end if;

				end case;
			end if;
		end if;
	end process;

	tx_data		<= shift_reg (127 downto 120);
	block_busy	<= '0' when state = IDLE else '1';
end architecture RTL;
