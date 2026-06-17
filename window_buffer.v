`timescale 1ns / 1ps

module window_buffer #(
    parameter DATA_WIDTH = 8
)(
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire [DATA_WIDTH-1:0]   p_row0,
    input  wire [DATA_WIDTH-1:0]   p_row1,
    input  wire [DATA_WIDTH-1:0]   p_row2,
    input  wire                    valid_in,
    output reg  [9*DATA_WIDTH-1:0] window,
    output reg                     valid_out
);

    reg [DATA_WIDTH-1:0] w [0:2][0:2];

    always @(posedge clk) begin
        if (!rst_n) begin
            w[0][0] <= {DATA_WIDTH{1'b0}}; w[0][1] <= {DATA_WIDTH{1'b0}}; w[0][2] <= {DATA_WIDTH{1'b0}};
            w[1][0] <= {DATA_WIDTH{1'b0}}; w[1][1] <= {DATA_WIDTH{1'b0}}; w[1][2] <= {DATA_WIDTH{1'b0}};
            w[2][0] <= {DATA_WIDTH{1'b0}}; w[2][1] <= {DATA_WIDTH{1'b0}}; w[2][2] <= {DATA_WIDTH{1'b0}};
            valid_out <= 1'b0;
            window    <= {(9*DATA_WIDTH){1'b0}};
        end else if (valid_in) begin
            w[0][0] <= w[0][1];  w[0][1] <= w[0][2];  w[0][2] <= p_row0;
            w[1][0] <= w[1][1];  w[1][1] <= w[1][2];  w[1][2] <= p_row1;
            w[2][0] <= w[2][1];  w[2][1] <= w[2][2];  w[2][2] <= p_row2;

            window[0*DATA_WIDTH +: DATA_WIDTH] <= w[0][1]; 
            window[1*DATA_WIDTH +: DATA_WIDTH] <= w[0][2]; 
            window[2*DATA_WIDTH +: DATA_WIDTH] <= p_row0;  
            window[3*DATA_WIDTH +: DATA_WIDTH] <= w[1][1]; 
            window[4*DATA_WIDTH +: DATA_WIDTH] <= w[1][2]; 
            window[5*DATA_WIDTH +: DATA_WIDTH] <= p_row1;  
            window[6*DATA_WIDTH +: DATA_WIDTH] <= w[2][1]; 
            window[7*DATA_WIDTH +: DATA_WIDTH] <= w[2][2]; 
            window[8*DATA_WIDTH +: DATA_WIDTH] <= p_row2;  

            //guarantees exactly 256 pixels per row are sent to the FIFO
            valid_out <= 1'b1;
        end else begin
            valid_out <= 1'b0;
        end
    end

endmodule