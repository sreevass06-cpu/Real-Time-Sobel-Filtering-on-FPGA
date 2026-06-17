`timescale 1ns / 1ps
module yuv_to_gray #(
    parameter DATA_WIDTH = 8
)(
    input  wire clk,
    input  wire  rst_n,
    input  wire [15:0] pixel_in,
    input  wire  valid_in,
    output reg  [DATA_WIDTH-1:0] gray_out,
    output reg valid_out
);
    always @(posedge clk) begin
        if (!rst_n) begin
            gray_out  <= 0;
            valid_out <= 0;
        end else begin
            gray_out  <= pixel_in[15:8]; //Extracting the Y(luminance which encodes the brightness) bytes
            valid_out <= valid_in;          //And thus, is used to convert to grayscale
        end
    end
endmodule