`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/11/2026 12:04:15 PM
// Design Name: 
// Module Name: cp_addition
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


module cp_add(
    input clock,
    input reset_n,
    //configs
    input config_s_tvalid,
    output reg config_s_tready,
    input [11:0]nfft,
    input [8:0] cp_len,
    //inputs
    input s_tvalid,
    output reg s_tready,
    input [31:0] data,
    input s_tlast,
    //outputs
    input m_tready,
    output reg m_tvalid,
    output reg m_tlast,
    output [31:0] ofdm_symbol
    );
    
    reg state_wt;
    localparam IDLE_WT = 1'b0,
    WRITE = 1'b1;
    reg state_rd;
    localparam IDLE_RD = 1'b0,
    READ = 1'b1;
    reg [31:0] memory_1 [0:2047];
    reg [31:0] memory_2 [0:2047];
    reg [11:0] rd_ptr;
    reg [8:0]cp_reg_1;
    reg [8:0]cp_reg_2;
    reg [11:0] nfft_1;
    reg [11:0] nfft_2;
    reg wt_bank;
    reg rd_bank;
    reg full_1;
    reg full_2;
    reg rd_done_1;
    reg rd_done_2;
    reg [31:0] op_1;
    reg [31:0] op_2;
    reg [11:0]cnt;
    reg [11:0] rd_cnt;
    wire [10:0] wt_ptr = {cnt[0],cnt[1],cnt[2],cnt[3],cnt[4],cnt[5],cnt[6],cnt[7],cnt[8],cnt[9],cnt[10]};
    
    reg [3:0] shift_1, shift_2;
    
    always @(posedge clock)  //write
    begin
    if (!reset_n)
    begin
        config_s_tready <=0;
        s_tready<=0;
        nfft_1 <=0;
        nfft_2<=0;
        cp_reg_1<=0;
        cp_reg_2<=0;
        full_1<=0;
        full_2<=0;
        cnt<=0;
        wt_bank <=0;
        state_wt <= IDLE_WT;
        shift_1<=0;
        shift_2<=0;
    end
    else
    begin
    case (state_wt)
        IDLE_WT : begin
        if (wt_bank ? !full_2 : !full_1)
        begin
            config_s_tready <=1;
        end
        else
            config_s_tready <=0;
        
        if (config_s_tvalid & config_s_tready)
        begin
            s_tready <=1;
            state_wt <= WRITE;
            config_s_tready <=0;
            if (!wt_bank)
            begin
                nfft_1 <= nfft;
                cp_reg_1 <= cp_len;
                shift_1 <= nfft[11] ? 0 : nfft[10] ? 1 : 2;
            end
            else if (wt_bank)
            begin
                nfft_2 <= nfft;
                cp_reg_2 <= cp_len;
                shift_2 <= nfft[11] ? 0 : nfft[10] ? 1 : 2;
            end
        end
        else
            s_tready <=0;
        end
        WRITE : begin
        if (s_tvalid & s_tready)
        begin
            if (!wt_bank & !full_1)
            begin
                cnt <= cnt +1;
                memory_1[wt_ptr >> shift_1] <= data;
                if (cnt == nfft_1 -1)
                begin
                    full_1 <= 1;
                    s_tready<=0;
                    state_wt <= IDLE_WT;
                    cnt<=0;
                    wt_bank<= ~wt_bank;
                end
            end
            else if (wt_bank & !full_2)
            begin
                cnt <= cnt +1;
                memory_2[wt_ptr >> shift_2] <= data;
                if (cnt == nfft_2 -1)
                begin
                    full_2 <= 1;
                    s_tready<=0;
                    state_wt <= IDLE_WT;
                    cnt<=0;
                    wt_bank<= ~wt_bank;
                end
            end
        end
    end
    endcase
    if (rd_done_1)
        full_1 <=0;
    else if (rd_done_2)
        full_2 <=0;
    end
    end
    always @(posedge clock) //read 
    begin
    if (!reset_n)
    begin
        m_tvalid<=0;
        m_tlast<=0;
        rd_cnt<=0;
        state_rd <= IDLE_RD;
        rd_ptr <= 0;
        rd_bank <=0;
        rd_done_1 <=0;
        rd_done_2<=0;
    end
    else
    begin
    rd_done_1<=0;
    rd_done_2<=0;
    case (state_rd)
    IDLE_RD : begin
        rd_cnt<=0;
        if (rd_bank ? full_2 : full_1)
        begin
            state_rd <= READ;
        end
        if (!rd_bank & full_1)
            rd_ptr <= nfft_1 - cp_reg_1;
        else if (rd_bank & full_2)
            rd_ptr <= nfft_2 - cp_reg_2;
        if (m_tready)
        begin
            m_tlast <= 0;
            m_tvalid<=0;
        end
    end
    READ : begin
    
    if (!m_tvalid | m_tready)
    begin
        if (!rd_bank & full_1)
        begin
            if (rd_ptr == (nfft_1 -1))
                rd_ptr <= rd_ptr+1- nfft_1;
            else 
                rd_ptr <= rd_ptr+1;
            op_1 <= memory_1[rd_ptr];
            m_tvalid<=1;
            m_tlast<=0;
            rd_cnt <= rd_cnt+1;
            if (rd_cnt == (nfft_1 + cp_reg_1 -1))
            begin
                state_rd <= IDLE_RD;
                m_tlast <= 1;
                rd_bank <= ~rd_bank;
                rd_done_1<=1;
            end
        end
        else if (rd_bank & full_2)
        begin
            if (rd_ptr == (nfft_2 -1))
                rd_ptr <= rd_ptr+1- nfft_2;
            else 
                rd_ptr <= rd_ptr+1;
            op_2 <= memory_2[rd_ptr];
            rd_cnt <= rd_cnt+1;
            m_tvalid<=1;
            m_tlast<=0;
            if (rd_cnt == (nfft_2 + cp_reg_2 -1))
            begin
                state_rd <= IDLE_RD;
                m_tlast <= 1;
                rd_bank <= ~rd_bank;
                rd_done_2<=1;
            end
        end
    end
    end
    endcase
    end
    end
    assign ofdm_symbol = (rd_bank ^ m_tlast) ? op_2 : op_1;
endmodule
