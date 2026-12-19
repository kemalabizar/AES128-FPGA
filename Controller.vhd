-- AES128-FPGA protocol controller (version 0.1)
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

-- Protocol (same as AES128_App.py):
--   PC -> FPGA : mode (1 byte, 'E' = x"45" or 'D' = x"44")
--                block count (2 bytes, high byte first)
--                IV (16 bytes)
--                then each block (16 bytes)
--   FPGA -> PC : 16 bytes back for each block
-- Bytes other than 'E'/'D' while waiting for a mode are ignored.
-- If the PC stops in the middle of a message, the controller gives up after
-- TIMEOUT_CLKS clocks without a new byte and waits for a new mode byte.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity Controller is
	generic (TIMEOUT_CLKS : integer := 25000000);			-- 0.5 s at 50 MHz
	port (
		clk				: in std_logic;
		rst				: in std_logic;
		-- single bytes, from UART_RX
		rx_data			: in std_logic_vector (7 downto 0);
		rx_valid		: in std_logic;
		-- blocks, from/to UART_RX128
		rx128_enable	: out std_logic;
		rx_block		: in std_logic_vector (127 downto 0);
		rx_block_valid	: in std_logic;
		-- to/from AES128_CFB
		cfb_load_iv		: out std_logic;
		cfb_decrypt		: out std_logic;
		cfb_data		: out std_logic_vector (127 downto 0);	-- IV or data block
		cfb_start		: out std_logic;
		cfb_done		: in std_logic;
		-- to/from UART_TX128
		tx_block_start	: out std_logic;
		tx_block_done	: in std_logic;
		-- status
		busy			: out std_logic
	);
end entity Controller;

architecture RTL of Controller is
	type state_t is (WAIT_MODE, WAIT_COUNT_HI, WAIT_COUNT_LO, WAIT_IV, LOAD_IV, WAIT_BLOCK, WAIT_CFB, WAIT_TX);
	signal state		: state_t := WAIT_MODE;
	signal decrypt_reg	: std_logic := '0';
	signal blocks_left	: unsigned (15 downto 0) := (others => '0');
	signal block_reg	: std_logic_vector (127 downto 0) := (others => '0');	-- last received block
	signal block_ready	: std_logic := '0';										-- block_reg not used yet
	signal idle_cnt		: integer range 0 to TIMEOUT_CLKS - 1 := 0;				-- clocks since the last byte
begin
	process (clk) begin
		if rising_edge(clk) then
			cfb_load_iv		<= '0';							-- default: pulses last one clock
			cfb_start		<= '0';
			tx_block_start	<= '0';
			if rst = '1' then
				state		<= WAIT_MODE;
				block_ready	<= '0';
				idle_cnt	<= 0;
			else
				-- keep every received block, also if it arrives while the previous one is still busy
				if rx_block_valid = '1' then
					block_reg	<= rx_block;
					block_ready	<= '1';
				end if;

				case state is

					when WAIT_MODE =>
						block_ready <= '0';
						if rx_valid = '1' then
							if rx_data = x"45" then			-- 'E'
								decrypt_reg	<= '0';
								state		<= WAIT_COUNT_HI;
							elsif rx_data = x"44" then		-- 'D'
								decrypt_reg	<= '1';
								state		<= WAIT_COUNT_HI;
							end if;
						end if;

					when WAIT_COUNT_HI =>
						if rx_valid = '1' then
							blocks_left (15 downto 8) <= unsigned (rx_data);
							state <= WAIT_COUNT_LO;
						end if;

					when WAIT_COUNT_LO =>
						if rx_valid = '1' then
							blocks_left (7 downto 0) <= unsigned (rx_data);
							state <= WAIT_IV;
						end if;

					when WAIT_IV =>
						if block_ready = '1' then
							block_ready	<= '0';
							state		<= LOAD_IV;
						end if;

					when LOAD_IV =>							-- block_reg holds the IV now
						cfb_load_iv <= '1';
						if blocks_left = 0 then
							state <= WAIT_MODE;
						else
							state <= WAIT_BLOCK;
						end if;

					when WAIT_BLOCK =>
						if block_ready = '1' then
							block_ready	<= '0';
							cfb_start	<= '1';
							state		<= WAIT_CFB;
						end if;

					when WAIT_CFB =>
						if cfb_done = '1' then
							tx_block_start	<= '1';				-- send AES128_CFB's data_out
							state			<= WAIT_TX;
						end if;

					when WAIT_TX =>
						if tx_block_done = '1' then
							if blocks_left = 1 then
								state <= WAIT_MODE;
							else
								blocks_left	<= blocks_left - 1;
								state		<= WAIT_BLOCK;
							end if;
						end if;

				end case;

				-- timeout: only counts while waiting for bytes from the PC
				if rx_valid = '1' or rx_block_valid = '1' or block_ready = '1' or state = WAIT_MODE
					or state = LOAD_IV or state = WAIT_CFB or state = WAIT_TX then
					idle_cnt <= 0;
				elsif idle_cnt = TIMEOUT_CLKS - 1 then
					idle_cnt	<= 0;
					state		<= WAIT_MODE;
				else
					idle_cnt <= idle_cnt + 1;
				end if;
			end if;
		end if;
	end process;

	cfb_decrypt		<= decrypt_reg;
	cfb_data		<= block_reg;
	rx128_enable	<= '0' when state = WAIT_MODE or state = WAIT_COUNT_HI or state = WAIT_COUNT_LO else '1';
	busy			<= '0' when state = WAIT_MODE else '1';
end architecture RTL;
