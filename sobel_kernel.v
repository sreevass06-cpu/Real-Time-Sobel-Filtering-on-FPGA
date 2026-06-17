
`timescale 1ns / 1ps

module sobel_kernel #(
    parameter DATA_WIDTH = 8
)(
    input  wire                    clk,
    input  wire                    rst_n,
    //Window buffer input
    input  wire [9*DATA_WIDTH-1:0] window,
    input  wire                    valid_in,
    //Threshold
    input  wire [DATA_WIDTH-1:0]   threshold,
    output reg  [DATA_WIDTH-1:0]   pixel_out,
    output reg                     valid_out
);

    //Unpack the window bus into named signals: window[(row*3 + col)*DATA_WIDTH +: DATA_WIDTH]
    wire [DATA_WIDTH-1:0] w00 = window[0*DATA_WIDTH +: DATA_WIDTH];
    wire [DATA_WIDTH-1:0] w01 = window[1*DATA_WIDTH +: DATA_WIDTH];
    wire [DATA_WIDTH-1:0] w02 = window[2*DATA_WIDTH +: DATA_WIDTH];
    wire [DATA_WIDTH-1:0] w10 = window[3*DATA_WIDTH +: DATA_WIDTH];
    // w11 = window[4*DATA_WIDTH +: DATA_WIDTH] -- center pixel, not used in Sobel
    wire [DATA_WIDTH-1:0] w12 = window[5*DATA_WIDTH +: DATA_WIDTH];
    wire [DATA_WIDTH-1:0] w20 = window[6*DATA_WIDTH +: DATA_WIDTH];
    wire [DATA_WIDTH-1:0] w21 = window[7*DATA_WIDTH +: DATA_WIDTH];
    wire [DATA_WIDTH-1:0] w22 = window[8*DATA_WIDTH +: DATA_WIDTH];


    reg [10:0] gx_pos_r, gx_neg_r;//unsigned (range [0, 1020])
    reg [10:0] gy_pos_r, gy_neg_r;
    reg        valid_s1;
    
    //Calculate:-
    // Gx = (w02 + 2*w12 + w22) - (w00 + 2*w10 + w20)
    // Gy = (w00 + 2*w01 + w02) - (w20 + 2*w21 + w22)
    always @(posedge clk) begin
        if (!rst_n) begin
            gx_pos_r <= 11'd0;
            gx_neg_r <= 11'd0;
            gy_pos_r <= 11'd0;
            gy_neg_r <= 11'd0;
            valid_s1 <= 1'b0;
        end else begin
            valid_s1 <= valid_in;
            if (valid_in) begin
                //Gx positive side: w02 + 2*w12 + w22
                gx_pos_r <= {3'b000, w02} + {2'b00, w12, 1'b0} + {3'b000, w22};
                //Gx negative side: w00 + 2*w10 + w20
                gx_neg_r <= {3'b000, w00} + {2'b00, w10, 1'b0} + {3'b000, w20};
                //Gy positive side: w00 + 2*w01 + w02
                gy_pos_r <= {3'b000, w00} + {2'b00, w01, 1'b0} + {3'b000, w02};
                //Gy negative side: w20 + 2*w21 + w22
                gy_neg_r <= {3'b000, w20} + {2'b00, w21, 1'b0} + {3'b000, w22};
            end
        end
    end


    wire signed [11:0] gx_diff = $signed({1'b0, gx_pos_r}) - $signed({1'b0, gx_neg_r});
    wire signed [11:0] gy_diff = $signed({1'b0, gy_pos_r}) - $signed({1'b0, gy_neg_r});

    //Get absolute value 
    wire [11:0] gx_abs = gx_diff[11] ? (-gx_diff) : gx_diff;
    wire [11:0] gy_abs = gy_diff[11] ? (-gy_diff) : gy_diff;

    //Calculate Sum( max value = 1020+1020 = 2040, fits in 11 ,Using 12 bits to be safe)
    wire [12:0] gradient_sum = {1'b0, gx_abs} + {1'b0, gy_abs};

    //Clamp output: if sum > max value for DATA_WIDTH bits, saturate to max (e.g. :- 255 for DATA_WIDTH=8)
    
    localparam MAX_VAL = (1 << DATA_WIDTH) - 1; 
    wire [DATA_WIDTH-1:0] gradient_clamped =
        (gradient_sum > MAX_VAL) ? {DATA_WIDTH{1'b1}} : gradient_sum[DATA_WIDTH-1:0];

    //Multiplying the gradient by 2 (shift left by 1) to make edges 2x brighter
    wire [8:0] boosted_gradient = {1'b0, gradient_clamped} << 1; 
    
    // Limiting output at 255 so it doesn't overflow and turn black 
    wire [7:0] final_brightness = (boosted_gradient > 255) ? 8'd255 : boosted_gradient[7:0];
    always @(posedge clk) begin
        if (!rst_n) begin
            pixel_out <= {DATA_WIDTH{1'b0}};
            valid_out <= 1'b0;
        end else begin
            valid_out <= valid_s1;
            if (valid_s1) begin
            //Apply threshold and output the brightened edge
            pixel_out <= (gradient_clamped >= threshold) ? final_brightness : 8'd0; //final_brightness in place of 8'b1
        end
    end
    end
endmodule