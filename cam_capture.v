`timescale 1ns / 1ps
module cam_capture (
    input  wire        clk, // 100 MHz used for reset sync
    input  wire        rst_n,// 100 MHz domain reset
    input  wire        pclk,  // 25 MHz camera clock 
    input  wire        href,
    input  wire        vsync,
    input  wire [7:0]  din,
    output reg  [15:0] fifo_wr_data,
    output reg         fifo_wr_en
);

    // Synchronize reset into pclk domain
    // rst_n comes from 100 MHz domain, must be synchronized before use in pclk-clocked always blocks
    reg rst_pclk_meta, rst_pclk_n;
    always @(posedge pclk or negedge rst_n) begin
        if (!rst_n) begin
            rst_pclk_meta <= 1'b0;
            rst_pclk_n    <= 1'b0;
        end else begin
            rst_pclk_meta <= 1'b1;
            rst_pclk_n    <= rst_pclk_meta;
        end
    end

    // Capture FSM clocked directly on pclk
    //din, href, vsync are all synchronous to pclk by OV7670 specifications so no synchronizers needed here

    localparam [1:0] WAIT_VSYNC = 2'b00,
                     BYTE1      = 2'b01,
                     BYTE2      = 2'b10;

    reg [1:0] state;
    reg [7:0] byte1_buf;
    reg       href_prev;

    always @(posedge pclk or negedge rst_pclk_n) begin
        if (!rst_pclk_n) begin
            state        <= WAIT_VSYNC;
            byte1_buf    <= 0;
            href_prev    <= 0;
            fifo_wr_data <= 0;
            fifo_wr_en   <= 0;
        end else begin
            fifo_wr_en <= 0;
            href_prev  <= href;

            case (state)

                WAIT_VSYNC: begin
                    // vsync high = blanking, vsync low = active frame
                    // falling edge = start of frame
                    if (!vsync)
                        state <= BYTE1;
                end

                BYTE1: begin
                    if (vsync) begin
                        // rising vsync = end of frame
                        state <= WAIT_VSYNC;
                    end else if (!href) begin
                        // between lines, wait - stay in BYTE1
                        state <= BYTE1;
                    end else begin
                        // href high, sample directly - din valid at this edge
                        byte1_buf <= din;
                        state     <= BYTE2;
                    end
                end

                BYTE2: begin
                    if (vsync) begin
                        state <= WAIT_VSYNC;
                    end else if (!href) begin
                        // href dropped between bytes - realign
                        state <= BYTE1;
                    end else begin
                        fifo_wr_data <= {byte1_buf, din};
                        fifo_wr_en   <= 1;
                        state        <= BYTE1;
                    end
                end

                default: state <= WAIT_VSYNC;
            endcase
        end
    end
endmodule