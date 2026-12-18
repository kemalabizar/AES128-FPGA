library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity Comms_UART_RX is port (
	RX			: in std_logic;
	CLK_24M	: in std_logic;
	RDY		: out std_logic;
	ACK		: in std_logic;
	DATA		: out std_logic_vector (7 downto 0)
); end entity Comms_UART_RX;

architecture RTL of Comms_UART_RX is
	signal SCLK : std_logic := '0';
	signal DCNT : unsigned := 0;		-- Clock divider count
	signal SCNT : unsigned := 0;		-- Bit sampling count
begin
	process (CLK_24M, SCLK) begin
		if rising_edge(CLK_24) then
			DCNT <= DCNT + 1;
		if DCNT = 2500 then
			SCLK <= not SCLK;
			DCNT <= 0;
		end if;
	end process;
	--
	process (SCLK, DATA) begin
	end process;
end architecture RTL;