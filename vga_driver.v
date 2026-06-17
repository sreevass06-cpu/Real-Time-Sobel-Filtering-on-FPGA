module vga_driver(
    input  wire clk_25,     
    input  wire locked,      
    input  wire reset,    
    input  wire [7:0] pixel_data,
    input  wire pixel_empty,
    output wire pixel_rd_en,   
    output reg  [3:0] vga_red,
    output reg  [3:0] vga_green,
    output reg  [3:0] vga_blue,
    output reg  hsync,
    output reg  vsync,
    output wire [9:0] pixel_x, 
    output wire [9:0] pixel_y  
);
    parameter H_TOTAL=800, V_TOTAL=525;
    parameter H_VISIBLE=640, V_VISIBLE=480;
    reg [9:0] h_cnt=0;
    reg [9:0] v_cnt=0;

    assign pixel_x = h_cnt;
    assign pixel_y = v_cnt;

    always @ (posedge clk_25) begin
        if (!locked || reset) begin 
            h_cnt <= 0; 
            v_cnt <= 0;
        end
        else begin
            if (h_cnt < H_TOTAL-1)
                h_cnt <= h_cnt + 1;
            else begin
                h_cnt <= 0;
                if (v_cnt < V_TOTAL-1)
                    v_cnt <= v_cnt + 1;
                else 
                    v_cnt <= 0;
            end
        end
    end
    
    //Sync signals
    always @ (posedge clk_25) begin
        hsync <= ~(h_cnt >= 656 && h_cnt < 752); 
        vsync <= ~(v_cnt >= 490 && v_cnt < 492);
    end
    assign pixel_rd_en = (h_cnt < H_VISIBLE) && (v_cnt < V_VISIBLE) && !pixel_empty;
    reg pixel_rd_en_r;
    always @(posedge clk_25)
        pixel_rd_en_r <= pixel_rd_en;
    always @(posedge clk_25) begin
        if (pixel_rd_en_r) begin
            vga_red   <= pixel_data[7:4];
            vga_green <= pixel_data[7:4];
            vga_blue  <= pixel_data[7:4];
        end else begin
            vga_red   <= 4'h0;
            vga_green <= 4'h0;
            vga_blue  <= 4'h0;
        end
    end

endmodule
