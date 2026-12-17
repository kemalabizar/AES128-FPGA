-- AES128 Key Expansion / Scheduling (version 0.3)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 18/12/2026: FULLY REBUILT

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

entity AES128_KeyExpansion is port (
        keyIn		: in std_logic_vector (127 downto 0);
        roundnum	: in unsigned (3 downto 0);
        keyOut		: out std_logic_vector (127 downto 0)
); end entity AES128_KeyExpansion;

architecture RTL of AES128_KeyExpansion is
	component AES128_SBox is port (
		X :	in std_logic_vector (7 downto 0);
		Y : out std_logic_vector (7 downto 0)
	); end component AES128_SBox;
	signal W0	: std_logic_vector (127 downto 96);
	signal W1	: std_logic_vector (95 downto 64);
	signal W2	: std_logic_vector (63 downto 32);
	signal W3	: std_logic_vector (31 downto 0);
	signal Z0	: std_logic_vector (127 downto 96);
	signal Z1	: std_logic_vector (95 downto 64);
	signal Z2	: std_logic_vector (63 downto 32);
	signal Z3	: std_logic_vector (31 downto 0);
	signal R	: std_logic_vector (31 downto 0);
	signal S	: std_logic_vector (31 downto 0);
	signal T	: std_logic_vector (31 downto 0);
	signal RCON	: std_logic_vector (31 downto 0);

begin
	-- init
	W0 <= keyIn (127 downto 96);
	W1 <= keyIn (95 downto 64);
	W2 <= keyIn (63 downto 32);
	W3 <= keyIn (31 downto 0);
	-- RotWord
	R(31 downto 24)	<=	W3(23 downto 16);
	R(23 downto 16)	<=	W3(15 downto 8);
	R(15 downto 8)	<=	W3(7 downto 0);
	R(7 downto 0)	<=	W3(31 downto 24);
	-- SubWord
	SBox_3	:	AES128_SBox port map (X => R(31 downto 24), Y => S(31 downto 24));
	SBox_2	:	AES128_SBox port map (X => R(23 downto 16), Y => S(23 downto 16));
	SBox_1	:	AES128_SBox port map (X => R(15 downto 8), Y => S(15 downto 8));
	SBox_0	:	AES128_SBox port map (X => R(7 downto 0), Y => S(7 downto 0));
	-- XOR RCon
	process (roundnum) begin
		case roundnum is
			when "0001" => RCON <= x"01000000";
			when "0010" => RCON <= x"02000000";
			when "0011" => RCON <= x"04000000";
			when "0100" => RCON <= x"08000000";
			when "0101" => RCON <= x"10000000";
			when "0110" => RCON <= x"20000000";
			when "0111" => RCON <= x"40000000";
			when "1000" => RCON <= x"80000000";
			when "1001" => RCON <= x"1B000000";
			when "1010" => RCON <= x"36000000";
			when others => RCON <= x"01000000";
		end case;
	end process;
	T <= S xor RCON;
	-- generating new words for next round
	Z0 <= W0 xor T;
	Z1 <= Z0 xor W1;
	Z2 <= Z1 xor W2;
	Z3 <= Z2 xor W3;
	-- out
	keyOut (127 downto 96)	<=	Z0;
	keyOut (95 downto 64)	<=	Z1;
	keyOut (63 downto 32)	<=	Z2;
	keyOut (31 downto 0)	<=	Z3;
end architecture RTL;