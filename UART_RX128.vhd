-- UART 128-bit block receiver (version 0.1)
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

-- Collects 16 bytes from UART_RX into one 128-bit block.
-- The first byte received ends up in bits 127..120 (AES byte 0).
-- enable = '0' clears the byte counter, so a block always starts fresh.
-- block_valid = '1' for one clock when the 16th byte has arrived.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity UART_RX128 is
	port (
		clk			: in std_logic;
		rst			: in std_logic;
		enable		: in std_logic;							-- '1' = collect bytes into blocks
		rx_data		: in std_logic_vector (7 downto 0);		-- from UART_RX
		rx_valid	: in std_logic;							-- from UART_RX
		block_out	: out std_logic_vector (127 downto 0);
		block_valid	: out std_logic
	);
end entity UART_RX128;

architecture RTL of UART_RX128 is
	signal shift_reg	: std_logic_vector (127 downto 0) := (others => '0');
	signal byte_cnt		: integer range 0 to 15 := 0;
begin
	process (clk) begin
		if rising_edge(clk) then
			block_valid <= '0';								-- default: pulse lasts one clock
			if rst = '1' or enable = '0' then
				byte_cnt <= 0;
			elsif rx_valid = '1' then
				shift_reg <= shift_reg (119 downto 0) & rx_data;	-- shift left 8, new byte at bottom
				if byte_cnt = 15 then
					byte_cnt	<= 0;
					block_valid	<= '1';
				else
					byte_cnt <= byte_cnt + 1;
				end if;
			end if;
		end if;
	end process;

	block_out <= shift_reg;
end architecture RTL;
