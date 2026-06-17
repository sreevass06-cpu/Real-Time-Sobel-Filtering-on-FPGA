`timescale 1ns / 1ps
module write_addr_gen #(
    parameter integer DRAIN_CYCLES = 16
)(
    input  wire        clk,
    input  wire        vsync,
    input  wire        pixel_valid,
    output reg  [18:0] wr_addr,
    output wire        wr_en
);
    reg vsync_d1, vsync_d2;
    always @(posedge clk) begin
        vsync_d1 <= vsync;
        vsync_d2 <= vsync_d1;
    end

    //Falling edge of VSYNC represent start of new frame
    wire frame_start = vsync_d2 && !vsync_d1;

    reg [DRAIN_CYCLES-1:0] drain_sr;
    always @(posedge clk)
        drain_sr <= {drain_sr[DRAIN_CYCLES-2:0], frame_start};

    wire safe_reset = drain_sr[DRAIN_CYCLES-1];

    always @(posedge clk) begin
        if (safe_reset) begin
            wr_addr <= 19'd0;
        end else if (pixel_valid && !safe_reset && (wr_addr < 19'd307199)) begin
            wr_addr <= wr_addr + 1'b1;
        end
    end

    //gating wr_en so drained pixels don't overwrite the start of the new frame
    assign wr_en = pixel_valid && !safe_reset;

endmodule