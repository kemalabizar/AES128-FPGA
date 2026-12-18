-- AES128 Encryption Core, iterative (version 0.1)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 26/11/2026: Diuji di Questa dengan test vector FIPS 197 Appendix B dan C.1, hasil benar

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

-- Encrypts one 128-bit block by running AES128_Pipeline_Encryption (one round)
-- ten times, with AES128_KeyExpansion generating each round key on the fly.
-- FSM: IDLE -> INIT (round 0) -> ROUND (rounds 1..10, one per clock) -> FINISH -> IDLE
-- Usage: hold plaintext and key steady, pulse start = '1' for one clock.
-- done = '1' for one clock when ciphertext is ready (13 clocks after start).
-- ciphertext keeps its value until the next start.
-- The last state is called FINISH, not DONE, because VHDL is case-insensitive
-- and DONE would clash with the port name done.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity AES128_Core is port (
	clk			: in std_logic;
	rst			: in std_logic;							-- '1' = reset
	start		: in std_logic;							-- pulse '1' for 1 clock to begin
	plaintext	: in std_logic_vector (127 downto 0);
	key			: in std_logic_vector (127 downto 0);
	ciphertext	: out std_logic_vector (127 downto 0);
	done		: out std_logic							-- '1' for 1 clock when finished
); end entity AES128_Core;

architecture RTL of AES128_Core is
	-- One AES round module
	component AES128_Pipeline_Encryption is port (
		Pr			: in std_logic_vector (127 downto 0);
		Kr			: in std_logic_vector (127 downto 0);
		Cr			: out std_logic_vector (127 downto 0);
		LastRound	: in std_logic
	); end component AES128_Pipeline_Encryption;
	-- Key schedule module (one step)
	component AES128_KeyExpansion is port (
		keyIn		: in std_logic_vector (127 downto 0);
		roundnum	: in std_logic_vector (3 downto 0);
		keyOut		: out std_logic_vector (127 downto 0)
	); end component AES128_KeyExpansion;

	-- FSM
	type state_t is (IDLE, INIT, ROUND, FINISH);
	signal state		: state_t := IDLE;
	-- Registers
	signal state_reg	: std_logic_vector (127 downto 0) := (others => '0');	-- current AES state
	signal key_reg		: std_logic_vector (127 downto 0) := (others => '0');	-- round key K(i-1)
	signal round_cnt	: unsigned (3 downto 0) := (others => '0');			-- round number 1..10
	-- Intermediate buses
	signal roundnum		: std_logic_vector (3 downto 0);
	signal next_key		: std_logic_vector (127 downto 0);	-- round key K(i)
	signal round_out	: std_logic_vector (127 downto 0);	-- state after this round
	signal last_round	: std_logic;
begin
	Round_Datapath	: AES128_Pipeline_Encryption port map (Pr => state_reg, Kr => next_key, Cr => round_out, LastRound => last_round);
	Key_Schedule	: AES128_KeyExpansion port map (keyIn => key_reg, roundnum => roundnum, keyOut => next_key);

	roundnum	<= std_logic_vector (round_cnt);
	last_round	<= '1' when round_cnt = 10 else '0';

	process (clk) begin
		if rising_edge(clk) then
			if rst = '1' then
				state		<= IDLE;
				state_reg	<= (others => '0');
				key_reg		<= (others => '0');
				round_cnt	<= (others => '0');
			else
				case state is

					when IDLE =>
						if start = '1' then
							state <= INIT;
						end if;

					when INIT =>
						state_reg	<= plaintext xor key;	-- round 0: initial AddRoundKey
						key_reg		<= key;
						round_cnt	<= to_unsigned (1, 4);
						state		<= ROUND;

					when ROUND =>
						state_reg	<= round_out;
						key_reg		<= next_key;
						if round_cnt = 10 then
							state <= FINISH;
						else
							round_cnt <= round_cnt + 1;
						end if;

					when FINISH =>
						state <= IDLE;

				end case;
			end if;
		end if;
	end process;

	ciphertext	<= state_reg;
	done		<= '1' when state = FINISH else '0';
end architecture RTL;
