`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/08/2026 05:20:14 PM
// Design Name: 
// Module Name: phase_ifft
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module phase_ifft(
    input clock,
    input reset_n,
    //config
    input config_s_tvalid,
    output reg config_s_tready,
    input signed [15:0] real_ph,
    input signed [15:0] img_ph,
    input [11:0] nfft,
    //inputs
    input s_tvalid,
    output reg s_tready,
    input [31:0]data,
    input s_tlast,
    input [3:0]log2,
    input cp_tready,
    input ip_tvalid,
    //ops
    input m_tready,
    output reg m_tvalid,
    output reg m_tlast,
    output [31:0] ifft_shift_data,
    output reg [3:0] out_log2
    );
    reg [10:0]wt_ptr, rd_ptr;
    reg [31:0] memory_1 [2047:0];
    reg [31:0] memory_2 [2047:0];
    reg signed [31:0] ic,qs,is,qc;
    reg signed [32:0] real_val, img_val;
    reg signed [15:0] c;
    reg signed [15:0] s;
    reg signed[15:0] real_data;
    reg signed[15:0] img_data;
    reg state_wt;
    localparam IDLE = 1'b0,
    FILL = 1'b1;
    reg state_rd;
    localparam IDLE_RD = 1'b0,
    DRAIN = 1'b1;
    reg wt_bank;   //0 - buffer 1, 1-buffer 2
    reg rd_bank; 
    reg full_1;
    reg full_2;
    reg v1;
    reg v2;
	reg v0;
    reg signed [15:0] i;
	reg signed [15:0] q;
    reg [11:0]nfft_1;
    reg [11:0]nfft_2;
    reg rd_done_1; 
    reg rd_done_2; 
    reg [31:0] reg_op_1;
    reg [31:0] reg_op_2;
	reg [11:0]in_count;
    reg [3:0] log2_1, log2_2;
    reg valid_delay, busy;
    
    function signed [15:0] clip;
    input signed [32:0] x;
    begin
        if (x > 33'sd32767) //32767 is max possible in 16 bits
            clip = 16'sh7FFF;
        else if (x < -33'sd32768)  
            clip = 16'sh8000;
        else
            clip = x[15:0];
    end
    endfunction
    always @(posedge clock)  //write
    begin
    if (!reset_n)
    begin
        state_wt<=IDLE;
        wt_bank <=0;
        config_s_tready <=0;
        wt_ptr <=0;
        s_tready<=0;
        c<=0;
        s<=0;
        nfft_1<=0;
        nfft_2<=0;
        full_1<=0;
        full_2<=0;
		in_count<=0;
		log2_1 <=0;
		log2_2<=0; 
    end
    else
    begin
    case (state_wt)
    IDLE:begin
        s_tready<=0;
        if(!(wt_bank ? full_2 : full_1))
                config_s_tready <= 1;
            else
                config_s_tready <= 0;
        if (config_s_tready & config_s_tvalid)
        begin
            state_wt<=FILL;
            c <= real_ph;
            s <= img_ph;
            config_s_tready <=0;
            s_tready<=1;
				in_count<=0;
            if (!wt_bank)
            begin
                nfft_1 <= nfft;
                log2_1<=log2;
            end
            else
            begin
                nfft_2 <= nfft;
                log2_2 <=log2;
            end
        end
    end
    FILL:begin
	 if (s_tvalid & s_tready)
		begin
			 in_count <= in_count + 1;
			 if (in_count == (wt_bank ? nfft_2 : nfft_1) - 1)
				  s_tready <= 0;
		end
    if ( v2)
        begin
        // real = i*c - q*s, img = i*s + q*c
        if (wt_bank ==0 & !full_1) //write bank 1
        begin
            memory_1 [wt_ptr]<= {clip(img_val >>> 15),clip(real_val >>> 15)};
            wt_ptr <= wt_ptr+1;
            if (wt_ptr == nfft_1 -1)
            begin
                state_wt<=IDLE;
                s_tready<=0;
                wt_bank <= ~wt_bank;
                full_1<=1;
                wt_ptr<=0;
            end
        end
        if (wt_bank ==1 & !full_2 ) //write bank 2
        begin
            memory_2 [wt_ptr]<= {clip(img_val >>> 15),clip(real_val >>> 15)};
            wt_ptr <= wt_ptr+1;
            if (wt_ptr == nfft_2 -1) 
            begin
                state_wt<=IDLE;
                s_tready<=0;
                wt_bank<= ~wt_bank;
                full_2<=1;
                wt_ptr<=0;
            end
        end
        end
    end
    endcase
    if (rd_done_1)
        full_1 <=0;
    else if (rd_done_2)
        full_2<=0;
    end
    end
    
    always @(posedge clock)  //pipeline
    begin
    if (!reset_n)
    begin
        ic <=0;
        qs<=0;
        is<=0;
        qc <=0;
        real_val <= 0;
        img_val<=0;
        v1 <=0;
        v2<=0;
		  v0<=0;
    end
    else
    begin
        // real = i*c - q*s, img = i*s -q*c
        //mul
		  v0<=s_tready & s_tvalid;
        v1<=v0;
		  i <= $signed(data[31:16]);
		  q <= $signed(data[15:0]);
        ic <= c * i;
        qs<= s* q;
        is <= s*i;
        qc<= c*q;
        //add, sub (+ 2^14, for ceil)
        v2 <= v1;
        real_val <= ic-qs +16384;
        img_val <=is+qc +16384;
        end
    end
    
    always @(posedge clock)   //Read 
    begin
    if (!reset_n)
    begin
        m_tvalid<=0;
        m_tlast<=0;
        rd_ptr<=0;
        rd_done_1 <=0;
        rd_done_2<=0;
        state_rd <= IDLE_RD;
        rd_bank <=0;
		out_log2<=0;
        valid_delay<=0;
        busy<=0;
    end
    else
    begin
    rd_done_1 <= 0;
    rd_done_2 <= 0;
    valid_delay<=ip_tvalid;
    if (m_tvalid)
    busy <=1;
    else if (valid_delay & ~ip_tvalid)
    busy <=0;
    case (state_rd)
    IDLE_RD:begin
        if (m_tready)
        begin
            m_tvalid<=0;
            m_tlast<=0;
        end
        if (cp_tready & ~busy &!rd_bank & full_1)
        begin
            state_rd <= DRAIN;
            rd_ptr <= nfft_1/2;
        end
        else if (cp_tready & ~busy & rd_bank & full_2)
        begin
            state_rd<=DRAIN;
            rd_ptr <= nfft_2/2;
        end
    end
    DRAIN : begin
        if (!m_tvalid || m_tready)
        begin
            if (rd_bank == 0 & full_1) //rd buffer 1
            begin 
                rd_ptr <= (rd_ptr < nfft_1-1) ? rd_ptr +1 : rd_ptr - nfft_1 +1;
                reg_op_1 <= memory_1[rd_ptr];
                m_tvalid<=1;
                m_tlast<=0;
                out_log2 <= log2_1;
                if (rd_ptr == nfft_1/2-1)
                begin
                    m_tlast <=1;
                    state_rd<=IDLE_RD;
                    rd_bank <= ~rd_bank;
                    rd_done_1<=1;
                end
            end
            if (rd_bank == 1 & full_2) //rd buffer 2
            begin
                rd_ptr <= (rd_ptr < nfft_2-1) ? rd_ptr +1 : rd_ptr - nfft_2 +1;
                reg_op_2 <= memory_2[rd_ptr];
                m_tvalid<=1;
                m_tlast<=0;
                out_log2 <= log2_2;
                if (rd_ptr == nfft_2/2-1)
                begin
                    m_tlast <=1;
                    state_rd<=IDLE_RD;
                    rd_bank <= ~rd_bank;
                    rd_done_2<=1;
                end
            end
        end
    end
    default : state_rd <= IDLE_RD;
    endcase
    end
    end
    assign ifft_shift_data = (rd_bank ^ m_tlast) ? reg_op_2 : reg_op_1;
endmodule

