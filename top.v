`timescale 1ns / 1ps
module top #(
    parameter IMG_WIDTH  = 640,
    parameter IMG_HEIGHT = 480
)(
    input  wire        clk_100mhz,
    input  wire        reset,
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b,
    output wire        hsync,
    output wire        vsync,
    input  wire [8:0]  sw,
    output wire [3:0]  led,
    output wire        cam_xclk,
    output wire        cam_reset_pin,
    inout  wire        cam_sda,
    output wire        cam_scl,
    input  wire        cam_pclk,  
    input  wire        cam_href,
    input  wire        cam_vsync,
    input  wire [7:0]  cam_din
);

    //Clock generation
    wire vga_clk;
    wire pll_locked;
    wire sys_rst_n = pll_locked && !reset;

    clk_divider #(
        .CLK_IN_HZ (100_000_000),
        .VGA_HZ    ( 25_000_000),
        .CAM_HZ    ( 25_000_000)
    ) u_clk_div (
        .clk_100mhz (clk_100mhz),
        .rst_n      (!reset),
        .vga_clk    (vga_clk),
        .cam_xclk   (cam_xclk),
        .locked     (pll_locked)
    );

    //Hold camera in hardware reset until XCLK is stable
    assign cam_reset_pin = pll_locked;

    // Reset synchronizer into pclk domain
    //sys_rst_n is in 100 MHz domain ,has to cross into 25 MHz pclk domain
    reg pclk_rst_meta, pclk_rst_n;
    always @(posedge cam_pclk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            pclk_rst_meta <= 1'b0;
            pclk_rst_n    <= 1'b0;
        end else begin
            pclk_rst_meta <= 1'b1;
            pclk_rst_n    <= pclk_rst_meta;
        end
    end

    // VSYNC synchroniser (camera pclk domain to 100 MHz domain)
    // Used by write_addr_gen to detect frame boundaries
    reg cam_vsync_meta, cam_vsync_sys;
    always @(posedge clk_100mhz) begin
        if (!sys_rst_n) begin
            cam_vsync_meta <= 1'b0;
            cam_vsync_sys  <= 1'b0;
        end else begin
            cam_vsync_meta <= cam_vsync;
            cam_vsync_sys  <= cam_vsync_meta;
        end
    end

    // SCCB to set camera register configuration
    wire config_done;
    sccb_master1 u_sccb (
        .clk_100     (clk_100mhz),
        .rst_n       (sys_rst_n),
        .config_done (config_done),
        .sda         (cam_sda),
        .scl         (cam_scl)
    );

    // Synchronize config_done (100 MHz) into pclk domain
    reg cfg_pclk_meta, cfg_pclk;
    always @(posedge cam_pclk or negedge pclk_rst_n) begin
        if (!pclk_rst_n) begin
            cfg_pclk_meta <= 1'b0;
            cfg_pclk      <= 1'b0;
        end else begin
            cfg_pclk_meta <= config_done;
            cfg_pclk      <= cfg_pclk_meta;
        end
    end

    // Camera capture: runs natively on cam_pclk (25 MHz)
    // din, href, vsync are all synchronous to pclk per OV7670 spec
    wire [15:0] fifo_wr_data;
    wire        fifo_wr_en;
    wire        fifo_full;
    wire        fifo_almost_full;

    cam_capture u_cam_cap (
        .clk          (clk_100mhz),   
        .rst_n        (pclk_rst_n),   
        .pclk         (cam_pclk),
        .href         (cam_href),
        .vsync        (cam_vsync),
        .din          (cam_din),
        .fifo_wr_data (fifo_wr_data),
        .fifo_wr_en   (fifo_wr_en)
    );

    // Async FIFO
    // Write side: cam_pclk domain (25 MHz) - camera capture
    // Read side:  clk_100mhz domain (100 MHz) - sobel pipeline
    // DEPTH=256 gives 256 pixels of buffer = ~0.4 lines at 640px wide
    // Enough to absorb any read-side stall
    wire        fifo_empty;
    wire [15:0] fifo_rd_data;
    wire        fifo_rd_en;

    async_fifo #(
        .DATA_WIDTH (16),
        .DEPTH      (256)
    ) u_cam_fifo (
        .wr_clk      (cam_pclk),
        .wr_rst_n    (pclk_rst_n),
        .wr_en       (fifo_wr_en && cfg_pclk && !fifo_full),
        .wr_data     (fifo_wr_data),
        .full        (fifo_full),
        .almost_full (fifo_almost_full),
        .rd_clk      (clk_100mhz),
        .rd_rst_n    (sys_rst_n),
        .rd_en       (fifo_rd_en),
        .rd_data     (fifo_rd_data),
        .empty       (fifo_empty)
    );

    // Register fifo_empty before using it to prevent glitch-driven spurious valid pulses into the Sobel pipeline
    reg fifo_empty_r;
    always @(posedge clk_100mhz) begin
        if (!sys_rst_n)
            fifo_empty_r <= 1'b1;
        else
            fifo_empty_r <= fifo_empty;
    end

    
    assign fifo_rd_en = !fifo_empty_r;

    // Delay valid by one cycle to match FIFO registered read latency
    reg fifo_rd_valid;
    always @(posedge clk_100mhz) begin
        if (!sys_rst_n)
            fifo_rd_valid <= 1'b0;
        else
            fifo_rd_valid <= fifo_rd_en;
    end

    // Sobel pipeline top
    wire [7:0] sobel_out;
    wire       sobel_valid_out;

    sobel_top #(
        .IMG_WIDTH  (IMG_WIDTH),
        .IMG_HEIGHT (IMG_HEIGHT),
        .DATA_WIDTH (8)
    ) u_sobel (
        .clk        (clk_100mhz),
        .rst_n      (sys_rst_n),
        .pixel_in   (fifo_rd_data),
        .valid_in   (fifo_rd_valid),
        .threshold  (sw[7:0]),
        .pixel_out  (sobel_out),
        .valid_out  (sobel_valid_out)
    );
    
    //Video Mode Multiplexer
    // sw[8] =1 : Raw Grayscale
    // sw[8] =0 : Edge Detection 
    wire       mode_bypass     = sw[8];
    wire [7:0] final_pixel_out = mode_bypass ? fifo_rd_data[7:0] : sobel_out;//changed from [15:0] 
   wire       final_valid_out = mode_bypass ? fifo_rd_valid      : sobel_valid_out;
    
    // Frame buffer write address generator
    // Uses cam_vsync_sys (synchronized to 100 MHz) for frame boundary detect
    wire [18:0] fb_wr_addr;
    wire        fb_wr_en;

    write_addr_gen #(
        .DRAIN_CYCLES (16)
    ) u_wr_addr (
        .clk         (clk_100mhz),
        .vsync       (cam_vsync_sys),
        .pixel_valid (final_valid_out),
        .wr_addr     (fb_wr_addr),
        .wr_en       (fb_wr_en)
    );

    // Dual-port frame buffer
    // Write: 100 MHz (sobel output)
    // Read:  25 MHz vga_clk
    wire [18:0] fb_rd_addr;
    wire [7:0]  fb_rd_data;

    frame_buffer u_frame_buffer (
        .wr_clk  (clk_100mhz),
        .wr_en   (fb_wr_en),
        .wr_addr (fb_wr_addr),
        .wr_data (final_pixel_out),
        .rd_clk  (vga_clk),
        .rd_addr (fb_rd_addr),
        .rd_data (fb_rd_data)
    );

    // VGA read address generator
    // 640 = 512 + 128 = (y<<9) + (y<<7) - avoids multiplier/DSP
    // Registered one cycle ahead to cover BRAM read latency
    wire [9:0] vga_x;
    wire [9:0] vga_y;
    wire in_image_area = (vga_x < IMG_WIDTH) && (vga_y < IMG_HEIGHT);

    reg [18:0] fb_rd_addr_r;
    always @(posedge vga_clk) begin
        if (in_image_area)
            fb_rd_addr_r <= ({9'd0, vga_y} << 9)
                          + ({9'd0, vga_y} << 7)
                          + {9'd0, vga_x};
        else
            fb_rd_addr_r <= 19'd0;
    end
    assign fb_rd_addr = fb_rd_addr_r;

    // VGA driver
    vga_driver u_vga (
        .clk_25      (vga_clk),
        .locked      (pll_locked),
        .reset       (!sys_rst_n),
        .pixel_data  (fb_rd_data),
        .pixel_empty (1'b0),
        .pixel_rd_en (),
        .vga_red     (vga_r),
        .vga_green   (vga_g),
        .vga_blue    (vga_b),
        .hsync       (hsync),
        .vsync       (vsync),
        .pixel_x     (vga_x),
        .pixel_y     (vga_y)
    );

    // Status LEDs for debugging
    // led[0] config_done  - camera configured via SCCB
    // led[1] vsync        - camera sending frames
    // led[2] href         - camera sending lines
    // led[3] fifo state   - high when FIFO has data (not empty)
    reg vsync_led, href_led;
    reg fifo_has_data;
    always @(posedge clk_100mhz) begin
        vsync_led    <= cam_vsync;
        href_led     <= cam_href;
        fifo_has_data <= !fifo_empty_r;
    end
    
    assign led[0] = config_done;
    assign led[1] = vsync_led;
    assign led[2] = href_led;
    assign led[3] = fifo_has_data;

endmodule