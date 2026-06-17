`timescale 1ns / 1ps
module frame_buffer (
    //System side(100 MHz sys_clk)
    input  wire        wr_clk,
    input  wire        wr_en,
    input  wire [18:0] wr_addr, //19 bits needed to count to 307,200 (640x480)
    input  wire [7:0]  wr_data,
    //VGA(25 MHz vga_clk)
    input  wire        rd_clk,
    input  wire [18:0] rd_addr,
    output reg  [7:0]  rd_data
);
    //Forces Vivado to use physical BRAM on the FPGA
    (* ram_style = "block" *) reg [7:0] ram [0:307199];
    //write port
    always @(posedge wr_clk) begin
        if (wr_en) begin
            ram[wr_addr] <= wr_data;
        end
    end
    //read port
    always @(posedge rd_clk) begin
        rd_data <= ram[rd_addr];
    end
endmodule
