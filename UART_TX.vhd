library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Define entity
entity UART_TX is
	generic (CLKS_PER_BIT : integer := 434);    -- 115200 baud rate
	port (
		clk			: in std_logic;
		rst			: in std_logic;
		tx_start	: in std_logic;
		tx_data		: in std_logic_vector (7 downto 0);
		tx			: out std_logic;
		tx_busy		: out std_logic
    ); 
end entity UART_TX;

-- Define architecture
architecture RTL of UART_TX is
	type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
	signal state		: state_t := IDLE;
	signal clk_cnt		: integer range 0 to CLKS_PER_BIT - 1 := 0;
	signal bit_idx		: integer range 0 to 7 := 0;
	signal shift_reg	: std_logic_vector (7 downto 0) := (others => '0');

	begin
		process(clk)
		begin
			if rising_edge(clk) then
				if rst = '1' then
					state <= IDLE;
					tx <= '1';
					clk_cnt <= 0;
					bit_idx <= 0;
				else
					case state is
						when IDLE =>
							tx <= '1';
							clk_cnt <= 0;
							bit_idx <= 0;

							if tx_start = '1' then
								shift_reg <= tx_data;
								tx <= '0';
                                state <= START_BIT;
							end if;


						when START_BIT =>
                            tx <= '0';
							if clk_cnt = CLKS_PER_BIT - 1 then
                                clk_cnt <= 0;
								state <= DATA_BITS;
							else
								clk_cnt <= clk_cnt + 1;
							end if;

						when DATA_BITS =>
							tx <= shift_reg(bit_idx);
							if clk_cnt = CLKS_PER_BIT - 1 then
								clk_cnt <= 0;
								if bit_idx = 7 then
									bit_idx <= 0;
									state <= STOP_BIT;
								else
									bit_idx <= bit_idx + 1;
								end if;
							else
								clk_cnt <= clk_cnt + 1;
							end if;
						
						when STOP_BIT =>
							tx <= '1';
							if clk_cnt = CLKS_PER_BIT - 1 then
								clk_cnt <= 0;
								state <= IDLE;
							else
								clk_cnt <= clk_cnt + 1;
							end if;
						end case;
					end if;
				end if;
			end process;
		tx_busy <= '0' when state = IDLE else '1';
end architecture RTL;


