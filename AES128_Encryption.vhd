-- AES128 Encryption (version 0.2)
-- Copyright (c) 2026 Muhammad Kemal Abizar, Galvin Efrem Lesmana, Hanif Abdul Aziz
-- NOTE 18/12/2026: Entire device's output verified per FIPS 197 test vectors.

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

entity AES128_Encryption is port (
	P			: in std_logic_vector (127 downto 0);
	K			: in std_logic_vector (127 downto 0);
	C			: out std_logic_vector (127 downto 0);
	KT			: out std_logic_vector (127 downto 0);
	CLK_50M		: in std_logic;
	SIG_START	: in std_logic;
	SIG_DONE	: out std_logic;
	SIG_ACK		: in std_logic
); end entity AES128_Encryption;

architecture RTL of AES128_Encryption is
	-- SubBytes module
	component AES128_SubBytes is port (
		X : in std_logic_vector (127 downto 0);
		Y : out std_logic_vector (127 downto 0)
	); end component AES128_SubBytes;
	-- ShiftRows module
	component AES128_ShiftRows is port (
		X : in std_logic_vector (127 downto 0);
		Y : out std_logic_vector (127 downto 0)
	); end component AES128_ShiftRows;
	-- MixColumns module
	component AES128_MixColumns is port (
		X : in std_logic_vector (127 downto 0);
		Y : out std_logic_vector (127 downto 0)
	); end component AES128_MixColumns;
	-- AddRoundKey module
	component AES128_AddRoundKey is port (
		P : in std_logic_vector (127 downto 0);
		K : in std_logic_vector (127 downto 0);
		C : out std_logic_vector (127 downto 0)
	); end component AES128_AddRoundKey;
	-- KeyScheduling module
	component AES128_KeyExpansion is port (
		keyIn		: in std_logic_vector (127 downto 0);
		roundnum	: in unsigned (3 downto 0);
		keyOut		: out std_logic_vector (127 downto 0)
	); end component AES128_KeyExpansion;
	-- Subcomponent Multiplexer module
	component Subcomp_Mux128_2 is port (
		D0	: in std_logic_vector (127 downto 0);
		D1	: in std_logic_vector (127 downto 0);
		Q	: out std_logic_vector (127 downto 0);
		SEL : in std_logic
	); end component Subcomp_Mux128_2;
	-- Subcomponent 128-bit Register module
	component Subcomp_Reg128 is port (
		D   : in std_logic_vector (127 downto 0);
		CLK : in std_logic;
		ENB : in std_logic;
		Q   : out std_logic_vector (127 downto 0)
	); end component Subcomp_Reg128;
	--
	signal round	:	unsigned (3 downto 0);
	--
	type state is (idle, busy, done);
	signal state_now, state_next : state;
	--
	signal E0	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal E1	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal E2	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal E3	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal E4	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal E5	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal E6	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal EF	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	--
	signal K0	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal K1	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal K5	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	signal KF	:	std_logic_vector (127 downto 0) := x"00000000000000000000000000000000";
	--
	signal Ctrl_Mux_E1		: std_logic;
	signal Ctrl_Mux_K1		: std_logic;
	signal Ctrl_Mux_E5		: std_logic;
	signal Ctrl_Reg_C_Enb	: std_logic;
	signal Ctrl_Reg_KT_Enb	: std_logic;
begin
	-- datapath dulu wak
	E0				<=	P xor K;
	K0				<=	K;
	Mux_E1			:	Subcomp_Mux128_2 port map (D0 => E0, D1 => EF, Q => E1, SEL => Ctrl_Mux_E1);
	Mux_K1			:	Subcomp_Mux128_2 port map (D0 => K0, D1 => KF, Q => K1, SEL => Ctrl_Mux_K1);
	Enc_SubBytes	:	AES128_SubBytes port map (X => E1, Y => E2);
	Enc_ShiftRows	:	AES128_ShiftRows port map (X => E2, Y => E3);
	Enc_MixColumns	:	AES128_MixColumns port map (X => E3, Y => E4);
	Mux_E5			:	Subcomp_Mux128_2 port map (D0 => E4, D1 => E3, Q => E5, SEL => Ctrl_Mux_E5);
	--
	KeySched		:	AES128_KeyExpansion port map (keyIn => K1, keyOut => K5, roundnum => round);
	--
	E6				<=	E5 xor K5;
	Register_C		:	Subcomp_Reg128 port map (D => E6, Q => EF, CLK => CLK_50M, ENB => Ctrl_Reg_C_Enb);
	Register_KT		:	Subcomp_Reg128 port map (D => K5, Q => KF, CLK => CLK_50M, ENB => Ctrl_Reg_KT_Enb);
	C				<=	EF;
	KT				<=	KF;
	-- sequential (gottverdamten i hate this part)
	process (CLK_50M, state_now, state_next, SIG_START, SIG_ACK, round) begin
		case state_now is
			when idle =>
				SIG_DONE <= '0';
				round <= "0001";
				if falling_edge(SIG_START) then
					state_now <= busy;
					state_next <= busy;
				end if;
			when busy =>
				SIG_DONE <= '0';
				if round = 10 then
					state_next <= done;
				end if;
			when done =>
				SIG_DONE <= '1';
				if SIG_ACK='1' then
					state_next <= idle;
				end if;
		end case;
		if rising_edge(CLK_50M) then		-- RISING EDGE ACTIVITIES
			state_now <= state_next;
			if state_next = busy then
				round <= round + 1;
			end if;
		elsif falling_edge(CLK_50M) then	-- FALLING EDGE ACTIVITIES
			null;
		end if;
	end process;
	-- control signals AGH I HATE THIS MORE THAN ANYTHING
	-- INGAT, REGISTER BAKAL SET NEW VALUE KALO FALLING EDGE!!!!!!
	process (CLK_50M, Ctrl_Mux_E1, Ctrl_Mux_K1, Ctrl_Mux_E5, Ctrl_Reg_C_Enb, Ctrl_Reg_KT_Enb, state_now, round) begin
		if state_now = idle then
			Ctrl_Mux_E1 <= '0';
			Ctrl_Mux_K1 <= '0';
			Ctrl_Mux_E5 <= '0';
			Ctrl_Reg_C_Enb <= '0';
			Ctrl_Reg_KT_Enb <= '0';
		elsif state_now = busy then
			if round = 10 then
				Ctrl_Mux_E5 <= '1';
			else
				Ctrl_Mux_E5 <= '0';
			end if;
			--
			if round >= 2 then
				Ctrl_Mux_E1 <= '1';
				Ctrl_Mux_K1 <= '1';
			else
				Ctrl_Mux_E1 <= '0';
				Ctrl_Mux_K1 <= '0';
			end if;
			Ctrl_Reg_C_Enb <= '1';
			Ctrl_Reg_KT_Enb <= '1';
		elsif state_now = done then
			Ctrl_Mux_E1 <= '0';
			Ctrl_Mux_K1 <= '0';
			Ctrl_Mux_E5 <= '1';
			Ctrl_Reg_C_Enb <= '0';
			Ctrl_Reg_KT_Enb <= '0';
		end if;
	end process;
end architecture RTL;