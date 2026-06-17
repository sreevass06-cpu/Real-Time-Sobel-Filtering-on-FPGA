`timescale 1ns/1ps

module async_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 32
) (
    input wr_clk,
    input wr_rst_n,
    input wr_en,
    input [DATA_WIDTH-1:0] wr_data,
    output full,
    output almost_full,
    input rd_clk,
    input rd_rst_n,
    input rd_en,
    output [DATA_WIDTH-1:0] rd_data,
    output empty
);
    localparam ADDR_WIDTH = $clog2(DEPTH) ;

reg [DATA_WIDTH-1:0] mem [0:DEPTH-1]; //Dual port ram to store pixel values
//Binary pointer for read and write , One extra bit to identify fifo full/empty condition making use of wrap around condition
reg [ADDR_WIDTH:0] wr_ptr_bin;
reg [ADDR_WIDTH:0] rd_ptr_bin;
//Gray encoded pointer for write and read
wire [ADDR_WIDTH:0] wr_ptr_gray;
wire [ADDR_WIDTH:0] rd_ptr_gray;
//Binary to gray code conversion
assign wr_ptr_gray = wr_ptr_bin ^ (wr_ptr_bin >> 1);
assign rd_ptr_gray = rd_ptr_bin ^ (rd_ptr_bin >> 1);

//Synchronized gray pointers
reg [ADDR_WIDTH:0] wr_ptr_gray_sync1, wr_ptr_gray_sync2;  
reg [ADDR_WIDTH:0] rd_ptr_gray_sync1, rd_ptr_gray_sync2;  

assign full = (wr_ptr_gray == {~rd_ptr_gray_sync2[ADDR_WIDTH:ADDR_WIDTH-1],rd_ptr_gray_sync2[ADDR_WIDTH-2:0]});
assign empty = (rd_ptr_gray == wr_ptr_gray_sync2);

reg [DATA_WIDTH-1:0] rd_data_reg;//Registered read output 

integer i;
initial begin
    for (i = 0; i < DEPTH; i = i + 1)
        mem[i] = {DATA_WIDTH{1'b0}};
end

always @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        wr_ptr_bin <= 0;
    end else if (wr_en && !full) begin
        mem[wr_ptr_bin[ADDR_WIDTH-1:0]] <= wr_data; //Use only lower 5 bits for address as sixth bit is checking wrap around
        wr_ptr_bin <= wr_ptr_bin + 1;
    end
end
    
    
always @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        rd_ptr_bin <= 0;
        rd_data_reg <= {DATA_WIDTH{1'b0}}; 
    end else if (rd_en && !empty) begin
        rd_data_reg <= mem[rd_ptr_bin[ADDR_WIDTH-1:0]];
        rd_ptr_bin <= rd_ptr_bin + 1;
    end
end
    
assign rd_data = rd_data_reg;

//Two flip flop synchronizers for both read and write gray pointers 
always @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        wr_ptr_gray_sync1 <= 0;
        wr_ptr_gray_sync2 <= 0;
    end else begin
        wr_ptr_gray_sync1 <= wr_ptr_gray;
        wr_ptr_gray_sync2 <= wr_ptr_gray_sync1;
    end
end

always @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        rd_ptr_gray_sync1 <= 0;
        rd_ptr_gray_sync2 <= 0;
    end else begin
        rd_ptr_gray_sync1 <= rd_ptr_gray;
        rd_ptr_gray_sync2 <= rd_ptr_gray_sync1;
    end
end
//almost-full logic
reg [ADDR_WIDTH:0] rd_ptr_bin_sync;
integer j;
always @(posedge wr_clk) begin
    rd_ptr_bin_sync[ADDR_WIDTH] <= rd_ptr_gray_sync2[ADDR_WIDTH];
    for (j = ADDR_WIDTH-1; j >= 0; j = j-1)
        rd_ptr_bin_sync[j] <= rd_ptr_bin_sync[j+1] ^ rd_ptr_gray_sync2[j];
end


wire [ADDR_WIDTH:0] words_in_fifo = wr_ptr_bin - rd_ptr_bin_sync;
//Trigger almost_full when there are fewer than 16 spaces left
assign almost_full = (words_in_fifo >= (DEPTH - 16));
endmodule