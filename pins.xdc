# -----------------------------------------------------------------------
# Primary clock
# -----------------------------------------------------------------------
set_property PACKAGE_PIN E3 [get_ports clk_100mhz]
set_property IOSTANDARD LVCMOS33 [get_ports clk_100mhz]
create_clock -period 10.000 -name clk_100mhz [get_ports clk_100mhz]

set_property PACKAGE_PIN H16 [get_ports cam_pclk]
set_property IOSTANDARD LVCMOS33 [get_ports cam_pclk]
create_clock -period 40.000 -name cam_pclk [get_ports cam_pclk]
# -----------------------------------------------------------------------
# Reset and switches
# -----------------------------------------------------------------------
set_property PACKAGE_PIN N17 [get_ports reset]
set_property IOSTANDARD LVCMOS33 [get_ports reset]

set_property PACKAGE_PIN J15 [get_ports {sw[0]}]
set_property PACKAGE_PIN L16 [get_ports {sw[1]}]
set_property PACKAGE_PIN M13 [get_ports {sw[2]}]
set_property PACKAGE_PIN R15 [get_ports {sw[3]}]
set_property PACKAGE_PIN R17 [get_ports {sw[4]}]
set_property PACKAGE_PIN T18 [get_ports {sw[5]}]
set_property PACKAGE_PIN U18 [get_ports {sw[6]}]
set_property PACKAGE_PIN R13 [get_ports {sw[7]}]
set_property PACKAGE_PIN T8  [get_ports {sw[8]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[*]}]

# -----------------------------------------------------------------------
# LEDs
# -----------------------------------------------------------------------
set_property PACKAGE_PIN H17 [get_ports {led[0]}]
set_property PACKAGE_PIN K15 [get_ports {led[1]}]
set_property PACKAGE_PIN J13 [get_ports {led[2]}]
set_property PACKAGE_PIN N14 [get_ports {led[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[*]}]

# -----------------------------------------------------------------------
# VGA
# -----------------------------------------------------------------------
set_property PACKAGE_PIN A3  [get_ports {vga_r[0]}]
set_property PACKAGE_PIN B4  [get_ports {vga_r[1]}]
set_property PACKAGE_PIN C5  [get_ports {vga_r[2]}]
set_property PACKAGE_PIN A4  [get_ports {vga_r[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {vga_r[*]}]

set_property PACKAGE_PIN C6  [get_ports {vga_g[0]}]
set_property PACKAGE_PIN A5  [get_ports {vga_g[1]}]
set_property PACKAGE_PIN B6  [get_ports {vga_g[2]}]
set_property PACKAGE_PIN A6  [get_ports {vga_g[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {vga_g[*]}]

set_property PACKAGE_PIN B7  [get_ports {vga_b[0]}]
set_property PACKAGE_PIN C7  [get_ports {vga_b[1]}]
set_property PACKAGE_PIN D7  [get_ports {vga_b[2]}]
set_property PACKAGE_PIN D8  [get_ports {vga_b[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {vga_b[*]}]

set_property PACKAGE_PIN B11 [get_ports hsync]
set_property PACKAGE_PIN B12 [get_ports vsync]
set_property IOSTANDARD LVCMOS33 [get_ports hsync]
set_property IOSTANDARD LVCMOS33 [get_ports vsync]

# -----------------------------------------------------------------------
# Camera data and control - JA and JB
# -----------------------------------------------------------------------
set_property PACKAGE_PIN C17 [get_ports {cam_din[0]}]
set_property PACKAGE_PIN D18 [get_ports {cam_din[1]}]
set_property PACKAGE_PIN E18 [get_ports {cam_din[2]}]
set_property PACKAGE_PIN G17 [get_ports {cam_din[3]}]
set_property PACKAGE_PIN D17 [get_ports {cam_din[4]}]
set_property PACKAGE_PIN E17 [get_ports {cam_din[5]}]
set_property PACKAGE_PIN F18 [get_ports {cam_din[6]}]
set_property PACKAGE_PIN G18 [get_ports {cam_din[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {cam_din[*]}]

set_property PACKAGE_PIN F13 [get_ports cam_vsync]
set_property IOSTANDARD LVCMOS33 [get_ports cam_vsync]

set_property PACKAGE_PIN H14 [get_ports cam_href]
set_property IOSTANDARD LVCMOS33 [get_ports cam_href]

set_property PACKAGE_PIN E16 [get_ports cam_xclk]
set_property IOSTANDARD LVCMOS33 [get_ports cam_xclk]

set_property PACKAGE_PIN G13 [get_ports cam_scl]
set_property IOSTANDARD LVCMOS33 [get_ports cam_scl]

set_property PACKAGE_PIN G16 [get_ports cam_sda]
set_property IOSTANDARD LVCMOS33 [get_ports cam_sda]

set_property PULLUP true [get_ports cam_scl]
set_property PULLUP true [get_ports cam_sda]

set_property SLEW SLOW [get_ports cam_xclk]

# cam_reset_pin - if driven from fabric
set_property PACKAGE_PIN D14 [get_ports cam_reset_pin]
set_property IOSTANDARD LVCMOS33 [get_ports cam_reset_pin]

# -----------------------------------------------------------------------
# Generated clock for vga_clk
# -----------------------------------------------------------------------
create_generated_clock -name vga_clk \
    -source [get_ports clk_100mhz] \
    -divide_by 4 \
    [get_pins u_clk_div/vga_clk_r_reg/Q]

# vga_clk <-> clk_100mhz: BRAM handles this internally
set_false_path -from [get_clocks vga_clk] -to [get_clocks clk_100mhz]
set_false_path -from [get_clocks clk_100mhz] -to [get_clocks vga_clk]

# cam_pclk <-> clk_100mhz: async FIFO handles this with gray pointers
# tell Vivado not to analyze timing across the FIFO boundary
set_false_path -from [get_clocks cam_pclk] -to [get_clocks clk_100mhz]
set_false_path -from [get_clocks clk_100mhz] -to [get_clocks cam_pclk]