# 50 MHz board clock: every register-to-register path must fit in 20 ns
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Buttons, LEDs and serial wires are not synchronous to the clock
set_false_path -from [get_ports {KEY[*] UART_RXD}]
set_false_path -to [get_ports {LEDR[*] UART_TXD}]
