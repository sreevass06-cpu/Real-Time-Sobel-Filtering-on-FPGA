module clk_divider #(
    parameter integer CLK_IN_HZ = 100_000_000,
    parameter integer VGA_HZ    =  25_000_000,
    parameter integer CAM_HZ    =  25_000_000// 25 MHz closest to 24 MHz and is obtained by a simple divided by 4(from 100MHz system clock)
)(
    input  wire clk_100mhz,
    input  wire rst_n,    // active-low synchronous reset
    output wire vga_clk, // true 25 MHz clock
    output wire cam_xclk,// true 25 MHz clock for OV7670 XCLK
    output wire locked    // always 1 after 4 cycles (used to replace PLL locked)
);

    // Division ratios (must be even so toggle produces 50 % duty cycle)
    localparam integer VGA_HALF = CLK_IN_HZ / (2 * VGA_HZ);   // = 2 for 25 MHz
    localparam integer CAM_HALF = CLK_IN_HZ / (2 * CAM_HZ);   // = 2 for 25 MHz

    initial begin
        if (VGA_HALF < 1) $error("clk_divider: VGA_HZ too high for CLK_IN_HZ");
        if (CAM_HALF < 1) $error("clk_divider: CAM_HZ too high for CLK_IN_HZ");
    end

    // VGA clock  (100 MHz / 4 = 25 MHz)
    localparam VGA_CNT_W = $clog2(VGA_HALF + 1);

    reg [VGA_CNT_W-1:0] vga_cnt;
    reg                 vga_clk_r;

    always @(posedge clk_100mhz) begin
        if (!rst_n) begin
            vga_cnt   <= {VGA_CNT_W{1'b0}};
            vga_clk_r <= 1'b0;
        end else begin
            if (vga_cnt == VGA_HALF[VGA_CNT_W-1:0] - 1) begin
                vga_cnt   <= {VGA_CNT_W{1'b0}};
                vga_clk_r <= ~vga_clk_r;
            end else begin
                vga_cnt <= vga_cnt + 1'b1;
            end
        end
    end

    assign vga_clk = vga_clk_r;

    // Camera XCLK  (100 MHz / 4 = 25 MHz - suitable for OV7670)
    //Separate counter used to make it independent of the VGA divider
    localparam CAM_CNT_W = $clog2(CAM_HALF + 1);

    reg [CAM_CNT_W-1:0] cam_cnt;
    reg                 cam_xclk_r;

    always @(posedge clk_100mhz) begin
        if (!rst_n) begin
            cam_cnt    <= {CAM_CNT_W{1'b0}};
            cam_xclk_r <= 1'b0;
        end else begin
            if (cam_cnt == CAM_HALF[CAM_CNT_W-1:0] - 1) begin
                cam_cnt    <= {CAM_CNT_W{1'b0}};
                cam_xclk_r <= ~cam_xclk_r;
            end else begin
                cam_cnt <= cam_cnt + 1'b1;
            end
        end
    end

    assign cam_xclk = cam_xclk_r;

    //   A PLL would take ~100 µs to lock.  Our divider is ready after the
    //   first toggle (4 cycles).  a small shift register us used to mimic a
    //   brief lock delay so downstream logic that gates on `locked` behaves
    //   the same way as with clk_wiz ip
    reg [3:0] lock_sr;

    always @(posedge clk_100mhz) begin
        if (!rst_n)
            lock_sr <= 4'b0000;
        else
            lock_sr <= {lock_sr[2:0], 1'b1};
    end

    assign locked = lock_sr[3];

endmodule
