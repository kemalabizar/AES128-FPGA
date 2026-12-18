-- UART Receiver, 8N1 (version 0.1)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 26/11/2026: Diuji di GHDL lewat tb_UART_Loopback.vhd, belum diuji di board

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

entity UART_RX is
	generic (CLKS_PER_BIT : integer := 434);
	port (
		clk			: in std_logic;
		rst			: in std_logic;
		rx			: in std_logic;
		rx_data		: out std_logic_vector (7 downto 0);
		rx_valid	: out std_logic
	);
end entity UART_RX;

architecture RTL of UART_RX is
	type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
	signal state		: state_t := IDLE;
	signal clk_cnt		: integer range 0 to CLKS_PER_BIT - 1 := 0;
	signal bit_idx		: integer range 0 to 7 := 0;
	signal shift_reg	: std_logic_vector (7 downto 0) := (others => '0');
	signal rx_sync1		: std_logic := '1';
	signal rx_sync2		: std_logic := '1';
begin
	process (clk) begin
		if rising_edge(clk) then
			rx_sync1	<= rx;
			rx_sync2	<= rx_sync1;
			rx_valid	<= '0';

			if rst = '1' then
				state		<= IDLE;
				clk_cnt		<= 0;
				bit_idx		<= 0;
				rx_data		<= (others => '0');
			else
				case state is

					when IDLE =>
						clk_cnt	<= 0;
						bit_idx	<= 0;
						if rx_sync2 = '0' then
							state <= START_BIT;
						end if;

					when START_BIT =>
						if clk_cnt = (CLKS_PER_BIT - 1) / 2 then
							if rx_sync2 = '0' then
								clk_cnt	<= 0;
								state	<= DATA_BITS;
							else
								state	<= IDLE;
							end if;
						else
							clk_cnt <= clk_cnt + 1;
						end if;

					when DATA_BITS =>
						if clk_cnt = CLKS_PER_BIT - 1 then
							clk_cnt				<= 0;
							shift_reg(bit_idx)	<= rx_sync2;
							if bit_idx = 7 then
								bit_idx	<= 0;
								state	<= STOP_BIT;
							else
								bit_idx	<= bit_idx + 1;
							end if;
						else
							clk_cnt <= clk_cnt + 1;
						end if;

					when STOP_BIT =>
						if clk_cnt = CLKS_PER_BIT - 1 then
							clk_cnt		<= 0;
							rx_data		<= shift_reg;
							rx_valid	<= '1';
							state		<= IDLE;
						else
							clk_cnt <= clk_cnt + 1;
						end if;

				end case;
			end if;
		end if;
	end process;
end architecture RTL;
