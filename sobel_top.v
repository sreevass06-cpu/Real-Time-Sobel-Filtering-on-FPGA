`timescale 1ns / 1ps

module sobel_top #(
    parameter IMG_WIDTH  = 128,
    parameter IMG_HEIGHT = 128,
    parameter DATA_WIDTH = 8
)(
    input  wire clk,
    input  wire rst_n,
    //Input pixel stream (from camera/input FIFO)
    input  wire [15:0]pixel_in,
    input  wire valid_in,
    //Configurable threshold
    input  wire [DATA_WIDTH-1:0] threshold,
    //Output pixel stream (to output FIFO/VGA)
    output wire [DATA_WIDTH-1:0] pixel_out,
    output wire valid_out
);


    wire [DATA_WIDTH-1:0] gray_out;
    wire gray_valid;

    yuv_to_gray #(
        .DATA_WIDTH(DATA_WIDTH)
    ) u_yuv_to_gray (
        .clk(clk),
        .rst_n(rst_n),
        .pixel_in(pixel_in),
        .valid_in(valid_in),
        .gray_out(gray_out),
        .valid_out(gray_valid)
    );


    wire [DATA_WIDTH-1:0] p_row0, p_row1, p_row2;
    wire lb_valid;
    
    line_buffer #(
        .IMG_WIDTH  (IMG_WIDTH),
        .DATA_WIDTH (DATA_WIDTH)
    ) u_line_buffer (
        .clk(clk),
        .rst_n(rst_n),
        .gray_in(gray_out),
        .valid_in(gray_valid),
        .p_row0 (p_row0),
        .p_row1(p_row1),
        .p_row2(p_row2),
        .valid_out(lb_valid)
    );


    wire [9*DATA_WIDTH-1:0] window;
    wire win_valid;

    window_buffer #(
        .DATA_WIDTH(DATA_WIDTH)
    ) u_window_3x3 (
        .clk (clk),
        .rst_n(rst_n),
        .p_row0(p_row0),
        .p_row1(p_row1),
        .p_row2(p_row2),
        .valid_in(lb_valid),
        .window(window),
        .valid_out(win_valid)
    );


    sobel_kernel #(
        .DATA_WIDTH(DATA_WIDTH)
    ) u_sobel_kernel (
        .clk (clk),
        .rst_n (rst_n),
        .window (window),
        .valid_in (win_valid),
        .threshold(threshold),
        .pixel_out(pixel_out),
        .valid_out(valid_out)
    );

endmodule