
`timescale 1ns / 1ps

module line_buffer #(
    parameter IMG_WIDTH  = 128,
    parameter DATA_WIDTH = 8
)(
    input  wire clk,
    input  wire rst_n,
    //Input stream
    input  wire [DATA_WIDTH-1:0] gray_in,
    input  wire  valid_in,
    //three vertically adjacent pixels at current column
    output wire [DATA_WIDTH-1:0] p_row0,//oldest row(N-2)
    output wire [DATA_WIDTH-1:0] p_row1,//previous row(N-1)
    output wire [DATA_WIDTH-1:0] p_row2,//current (N)registered
    output reg valid_out
);                                      

    //Address pointer - wraps at IMG_WIDTH forming a circular buffer
    localparam ADDR_WIDTH = $clog2(IMG_WIDTH);

    reg [ADDR_WIDTH-1:0] wr_ptr;

    always @(posedge clk) begin
        if (!rst_n) begin
            wr_ptr <= {ADDR_WIDTH{1'b0}};
        end else if (valid_in) begin
            wr_ptr <= (wr_ptr == IMG_WIDTH - 1) ? {ADDR_WIDTH{1'b0}} : wr_ptr + 1'b1;
        end
    end

    //Two ram buffers :row1_ram and row0_ram used to store two previous rows
    
    reg [DATA_WIDTH-1:0] row1_ram [0:IMG_WIDTH-1];
    reg [DATA_WIDTH-1:0] row1_rd;

    //Combinational read(old value at wr_ptr before this cycle's write)
    wire [DATA_WIDTH-1:0] row1_rdata = row1_ram[wr_ptr];

    always @(posedge clk) begin
        if (valid_in) begin
            row1_ram[wr_ptr] <= gray_in;// write new pixel
            row1_rd <= row1_rdata;// register the old value = row N-1
        end
    end

  
    reg [DATA_WIDTH-1:0] row0_ram [0:IMG_WIDTH-1];
    reg [DATA_WIDTH-1:0] row0_rd;

    wire [DATA_WIDTH-1:0] row0_rdata = row0_ram[wr_ptr];

    always @(posedge clk) begin
        if (valid_in) begin
            row0_ram[wr_ptr] <= row1_rdata;// write row N-1 (one cycle delayed)
            row0_rd <= row0_rdata;// register the old value = row N-2
        end
    end

    //Delay gray_in by 1 cycle to align with the registered RAM read outputs.row1_rd and row0_rd are both registered (1 cycle latency after valid_in).
    //p_row2 must match that timing so all three row outputs are synchronous
    reg [DATA_WIDTH-1:0] gray_in_d1;
    always @(posedge clk) begin
        if (!rst_n)
            gray_in_d1 <= {DATA_WIDTH{1'b0}};
        else if (valid_in)
            gray_in_d1 <= gray_in;
    end

    //delay by 1 cycle to match BRAM read latency
    always @(posedge clk) begin
        if (!rst_n)
            valid_out <= 1'b0;
        else
            valid_out <= valid_in;
    end

    assign p_row0 = row0_rd;    
    assign p_row1 = row1_rd;     
    assign p_row2 = gray_in_d1; 

endmodule