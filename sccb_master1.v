`timescale 1ns / 1ps
module sccb_master1(
    input  wire clk_100,
    input  wire rst_n,
    output reg  config_done,
    inout  wire sda,
    output wire scl
);

    localparam IDLE      = 3'd0,
               DELAY     = 3'd1,
               START     = 3'd2,
               SEND_BYTE = 3'd3,
               WAIT_DONE = 3'd4,
               STOP      = 3'd5,
               DONE      = 3'd6;

    localparam MSG_INDEX   = 78;         
    localparam DEVICE_ADDR = 8'h42;

    // 500 cycles = 5 us between normal register writes
    localparam DELAY_SHORT      = 28'd200_000; //was 28'd500;
    // 250 ms before first message (power-on stabilisation)
    localparam DELAY_LONG       = 28'd25_000_000;
    // 2,000,000 cycles = 20 ms after software reset (0x12=0x80)
    // OV7670 implementation guide requires >= 1 ms;  use 20 ms for safety margin
    localparam DELAY_POST_RESET = 28'd2_000_000;

    reg [2:0]  state;
    reg [7:0]  byte_to_send;
    reg [7:0]  msg_index;
    reg [1:0]  byte_phase;
    reg [27:0] delay_cnt;
    reg        start_i2c;
    reg        stop_i2c;

    wire [1:0] ack;
    wire [3:0] i2c_state;

    // Register table (76 entries, indices 0-75)
    reg [15:0] message [0:MSG_INDEX];
   
initial begin //collection of all adddresses and values to be written in the camera
	 message[0]=16'h12_00;  //reset all register to default values
	 message[1]=16'h12_00;  //set output format to yuv
	 message[2]=16'h15_20;  //pclk will not toggle during horizontal blank
	 message[3]=16'h40_d0;	//RGB565
	 
    message[4]= 16'h12_00; // COM7,     set yuv color output
    message[5]= 16'h11_80; // CLKRC     internal PLL matches input clock
    message[6]= 16'h0C_00; // COM3,     default settings
    message[7]= 16'h3E_00; // COM14,    no scaling, normal pclock
    message[8]= 16'h04_00; // COM1,     disable CCIR656
    message[9]= 16'h40_C0;  // COM15 full range
    message[10]= 16'h3a_04; //TSLB       set correct output data sequence (magic)
	 message[11]= 16'h14_18; //COM9       MAX AGC value x4 0001_1000
    message[12]= 16'h4F_B3; //MTX1        matrix coefficients
    message[13]= 16'h50_B3; //MTX2
    message[14]= 16'h51_00; //MTX3
    message[15]= 16'h52_3d; //MTX4
    message[16]= 16'h53_A7; //MTX5
    message[17]= 16'h54_E4; //MTX6
    message[18]= 16'h58_9E; //MTXS
    message[19]= 16'h3D_C0; //COM13      sets gamma enable, does not preserve reserved bits
    message[20]= 16'h17_14; //HSTART     start high 8 bits
    message[21]= 16'h18_02; //HSTOP      stop high 8 bits 
    message[22]= 16'h32_80; //HREF       edge offset
    message[23]= 16'h19_03; //VSTART     start high 8 bits
    message[24]= 16'h1A_7B; //VSTOP      stop high 8 bits
    message[25]= 16'h03_0A; //VREF       vsync edge offset
    message[26]= 16'h0F_41; //COM6       reset timings
    message[27]= 16'h1E_00; //MVFP       disable mirror 
    message[28]= 16'h33_0B; //CHLF      
    message[29]= 16'h3C_78; //COM12      no HREF when VSYNC low
    message[30]= 16'h69_00; //GFIX       fix gain control
    message[31]= 16'h74_00; //REG74      Digital gain control
    message[32]= 16'hB0_84; //RSVD       *required* for good color
    message[33]= 16'hB1_0c; //ABLC1
    message[34]= 16'hB2_0e; //RSVD      
    message[35]= 16'hB3_80; //THL_ST
    message[36]= 16'h70_3a;
    message[37]= 16'h71_35;
    message[38]= 16'h72_11;
    message[39]= 16'h73_f0;
    message[40]= 16'ha2_02;
    message[41]= 16'h7a_20;
    message[42]= 16'h7b_10;
    message[43]= 16'h7c_1e;
    message[44]= 16'h7d_35;
    message[45]= 16'h7e_5a;
    message[46]= 16'h7f_69;
    message[47]= 16'h80_76;
    message[48]= 16'h81_80;
    message[49]= 16'h82_88;
    message[50]= 16'h83_8f;
    message[51]= 16'h84_96;
    message[52]= 16'h85_a3;
    message[53]= 16'h86_af;
    message[54]= 16'h87_c4;
    message[55]= 16'h88_d7;
    message[56]= 16'h89_e8;
    //AGC and AEC
    message[57]= 16'h13_e0; //COM8, disable AGC / AEC
    message[58]= 16'h00_00; //set gain reg to 0 for AGC
    message[59]= 16'h10_00; //set ARCJ reg to 0
    message[60]= 16'h0d_40; //reserved bit for COM4
    message[61]= 16'h14_18; //COM9, 4x gain + magic bit
    message[62]= 16'ha5_05; // BD50MAX
    message[63]= 16'hab_07; //DB60MAX
    message[64]= 16'h24_95; //AGC upper limit
    message[65]= 16'h25_33; //AGC lower limit
    message[66]= 16'h26_e3; //AGC/AEC fast mode op region
    message[67]= 16'h9f_78; //HAECC1
    message[68]= 16'ha0_68; //HAECC2
    message[69]= 16'ha1_03; //magic
    message[70]= 16'ha6_d8; //HAECC3
    message[71]= 16'ha7_d8; //HAECC4
    message[72]= 16'ha8_f0; //HAECC5
    message[73]= 16'ha9_90; //HAECC6
    message[74]= 16'haa_94; //HAECC7
    message[75]= 16'h13_e5; //COM8, enable AGC / AEC
	 message[76]= 16'h1E_23; //Mirror Image
	 message[77]= 16'h69_06; //gain of RGB(manually adjusted)
  end
    always @(posedge clk_100 or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            start_i2c    <= 0;
            stop_i2c     <= 0;
            byte_to_send <= 0;
            msg_index    <= 0;
            byte_phase   <= 0;
            delay_cnt    <= 0;
            config_done  <= 0;
        end else begin
            start_i2c <= 0;
            stop_i2c  <= 0;

            case (state)

                IDLE: begin
                    config_done <= 0;
                    delay_cnt   <= 0;
                    state       <= DELAY;
                end

                DELAY: begin
                    // Three different delays depending on position in sequence:
                    //   msg_index == 0 : first message not yet sent -> power-on wait
                    //   msg_index == 1 : just sent the reset (0x12=0x80) -> long post-reset wait
                    //   otherwise      : normal inter-register short wait
                    if (msg_index == 0) begin
                        if (delay_cnt == DELAY_LONG) begin
                            state     <= START;
                            delay_cnt <= 0;
                        end else begin
                            delay_cnt <= delay_cnt + 1;
                            state     <= DELAY;
                        end
                    end else if (msg_index == 1) begin
                        // post-reset: must wait >= 1 ms; we wait 20 ms
                        if (delay_cnt == DELAY_POST_RESET) begin
                            state     <= START;
                            delay_cnt <= 0;
                        end else begin
                            delay_cnt <= delay_cnt + 1;
                            state     <= DELAY;
                        end
                    end else begin
                        if (delay_cnt == DELAY_SHORT) begin
                            state     <= START;
                            delay_cnt <= 0;
                        end else begin
                            delay_cnt <= delay_cnt + 1;
                            state     <= DELAY;
                        end
                    end
                end

                START: begin
                    byte_phase   <= 0;
                    byte_to_send <= 0;
                    state        <= SEND_BYTE;
                end

                SEND_BYTE: begin
                    //only assert start_i2c for the very first byte
                    if (byte_phase == 0) begin
                        start_i2c    <= 1;
                        byte_to_send <= DEVICE_ADDR;
                    end else if (byte_phase == 1) begin
                        start_i2c    <= 0;
                        byte_to_send <= message[msg_index][15:8];
                    end else begin
                        start_i2c    <= 0;
                        byte_to_send <= message[msg_index][7:0];
                    end
                    state <= WAIT_DONE;
                end

                WAIT_DONE: begin
                    if (ack[1]) begin
                        if (byte_phase <= 1) begin
                            state      <= SEND_BYTE;
                            byte_phase <= byte_phase + 1;
                        end else begin
                            state <= STOP;
                        end
                    end
                end

                STOP: begin
                    stop_i2c <= 1;
                    if (msg_index < MSG_INDEX) begin
                        msg_index <= msg_index + 1;
                        state     <= DELAY;
                    end else begin
                        state <= DONE;
                    end
                end

                DONE: begin
                    config_done <= 1;
                end

                default: state <= IDLE;
            endcase
        end
    end

    i2c_top #(.freq(5_000)) i2c_inst (
        .clk     (clk_100),
        .rst_n   (rst_n),
        .start   (start_i2c),
        .stop    (stop_i2c),
        .wr_data (byte_to_send),
        .rd_tick (),
        .ack     (ack),
        .rd_data (),
        .scl     (scl),
        .sda     (sda),
        .state   (i2c_state)
    );
endmodule