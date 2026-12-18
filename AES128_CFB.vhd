-- AES128 CFB-128 mode (version 0.1)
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

-- CFB-128:  data_out = data_in xor AES(key, feedback)
--   encrypt (decrypt = '0'): data_in = plaintext,  feedback <= data_out (ciphertext)
--   decrypt (decrypt = '1'): data_in = ciphertext, feedback <= data_in  (ciphertext)
-- The feedback is always the ciphertext, so the AES core only ever encrypts.
-- Usage: pulse load_iv once per message, then pulse start once per block.
-- done = '1' for one clock when data_out is ready; data_out holds until the next block.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity AES128_CFB is
	port (
		clk			: in std_logic;
		rst			: in std_logic;
		key			: in std_logic_vector (127 downto 0);
		iv			: in std_logic_vector (127 downto 0);
		load_iv		: in std_logic;							-- '1' for 1 clock: feedback <= iv
		decrypt		: in std_logic;							-- '0' = encrypt, '1' = decrypt
		data_in		: in std_logic_vector (127 downto 0);
		start		: in std_logic;							-- '1' for 1 clock: process data_in
		data_out	: out std_logic_vector (127 downto 0);
		done		: out std_logic
	);
end entity AES128_CFB;

architecture RTL of AES128_CFB is
	component AES128_Core is port (
		clk			: in std_logic;
		rst			: in std_logic;
		start		: in std_logic;
		plaintext	: in std_logic_vector (127 downto 0);
		key			: in std_logic_vector (127 downto 0);
		ciphertext	: out std_logic_vector (127 downto 0);
		done		: out std_logic
	); end component AES128_Core;

	type state_t is (IDLE, RUN);
	signal state		: state_t := IDLE;
	-- Registers
	signal feedback		: std_logic_vector (127 downto 0) := (others => '0');	-- IV, then previous ciphertext
	signal din_reg		: std_logic_vector (127 downto 0) := (others => '0');	-- copy of data_in
	signal dec_reg		: std_logic := '0';										-- copy of decrypt
	signal dout_reg		: std_logic_vector (127 downto 0) := (others => '0');
	signal core_start	: std_logic := '0';
	-- Intermediate buses
	signal keystream	: std_logic_vector (127 downto 0);	-- AES(key, feedback)
	signal core_done	: std_logic;
	signal result		: std_logic_vector (127 downto 0);
begin
	Core : AES128_Core port map (
		clk => clk, rst => rst, start => core_start,
		plaintext => feedback, key => key,
		ciphertext => keystream, done => core_done
	);

	result <= din_reg xor keystream;

	process (clk) begin
		if rising_edge(clk) then
			core_start	<= '0';								-- default: pulses last one clock
			done		<= '0';
			if rst = '1' then
				state		<= IDLE;
				feedback	<= (others => '0');
			else
				case state is

					when IDLE =>
						if load_iv = '1' then
							feedback <= iv;
						elsif start = '1' then
							din_reg		<= data_in;
							dec_reg		<= decrypt;
							core_start	<= '1';
							state		<= RUN;
						end if;

					when RUN =>
						if core_done = '1' then
							dout_reg <= result;
							if dec_reg = '1' then
								feedback <= din_reg;		-- decrypt: input was the ciphertext
							else
								feedback <= result;			-- encrypt: output is the ciphertext
							end if;
							done	<= '1';
							state	<= IDLE;
						end if;

				end case;
			end if;
		end if;
	end process;

	data_out <= dout_reg;
end architecture RTL;
