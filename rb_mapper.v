`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/01/2026 04:30:06 PM
// Design Name: 
// Module Name: rb_mapper_ms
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


module rb_mapper #(
parameter MAX_PRB = 66,
parameter MAX_NSC = MAX_PRB *12,
parameter MAX_NFFT = 2048
)
(
    input clock,
    input reset_n,
    //configs
    input config_s_tvalid,
    output reg config_s_tready,
    input [11:0] nfft,
    input [10:0]first_bin,
    input [9:0] nsc,
    //inputs
    input s_tvalid,
    input s_tlast,
    input [31:0] data,
    output reg s_tready,
    //outputs 
    input m_tready,
    output reg m_tvalid,
    output reg m_tlast,
    output [31:0] mapped_data
    );
    //ping pong
    reg [31:0] grid_1 [0:MAX_NFFT-1];
    reg full_1;
    reg [31:0] grid_2 [0:MAX_NFFT-1];
    reg full_2;
    reg rd_bank; //0- 1st bank, 1- second bank
    reg wt_bank;
    reg [10:0] first_bin_reg;
    reg [11:0] nfft_reg_1;
    reg [11:0] nfft_reg_2;
    reg [9:0] nsc_reg;
    reg [$clog2(MAX_NSC)-1:0]sc_wt;
    reg [$clog2(MAX_NFFT)-1:0]sc_rd;
    reg [31:0] rd_op_1;
    reg [31:0]rd_op_2;
    reg read_done_1;
    reg read_done_2;
    reg [11:0] clear_ptr;
    reg clear_bank_2; 
    reg clear_bank_1;
    reg wt_state;
    localparam IDLE_WT =1'b0,
    WRITE = 1'b1;
    reg rd_state;
    localparam IDLE_RD = 1'b0,
    READ = 1'b1;
    
    integer i;
    initial begin 
        for(i=0; i< MAX_NFFT; i=i+1)
        begin
            grid_1[i]=0;
            grid_2[i]=0;
        end
    end
    
    wire write_1 = (s_tvalid & s_tready)& !wt_bank;
    wire write_2 = (s_tvalid & s_tready)& wt_bank;
    always @(posedge clock)
    begin
    if (!reset_n)
    begin
        sc_wt <=0;
        config_s_tready<=0;
        s_tready<=0;
        wt_state<=0;
        first_bin_reg<=0;
        nsc_reg<=0;
        full_1<=0;
        full_2<=0;
        wt_bank <=0;
        wt_state <= IDLE_WT;
    end
    else
    begin
        case (wt_state)
        IDLE_WT : begin
            sc_wt <=0;
            config_s_tready<=0;
            s_tready<=0;
            wt_state<=0;
            first_bin_reg<=0;
            nsc_reg<=0;
            if(!(wt_bank ? full_2 : full_1))
                config_s_tready <= 1;
            else
                config_s_tready <= 0;
            if (config_s_tvalid & config_s_tready)
            begin
                first_bin_reg <= first_bin;
                nsc_reg <= nsc;
                wt_state <=  WRITE;
                config_s_tready <= 0;
                s_tready<=1;
            end
        end
        WRITE : begin 
        if (write_1) //buffer 1 write
        begin
            sc_wt <= sc_wt+1;
            if (sc_wt == nsc_reg-1)
            begin
               s_tready<=0;
               full_1<=1;
               wt_state <= IDLE_WT;
               wt_bank<= ~wt_bank;
            end
        end
        
        if (write_2)  //buffer 2 write
        begin
            sc_wt <= sc_wt+1;
            if (sc_wt == nsc_reg-1)
            begin
                s_tready<=0;
                full_2<=1;
                wt_state <= IDLE_WT;
                wt_bank<= ~wt_bank;
            end
        end
        end
        default : wt_state <= IDLE_WT;
        endcase
        if (write_1)
            grid_1[sc_wt+ first_bin_reg] <= data;
        else if (clear_bank_1)
        begin
            grid_1[clear_ptr[10:0]]<=0;
        end
        if (write_2)
            grid_2[sc_wt+ first_bin_reg] <= data;
        else if (clear_bank_2)
        begin
            grid_2[clear_ptr [10:0]]<=0;
        end
        if (read_done_1)
            full_1<=0;
        if (read_done_2)
            full_2<=0;
        end
    end
    
    
    always @(posedge clock) //read
    begin
        if (!reset_n)
        begin
            nfft_reg_1<=0;
            nfft_reg_2 <=0;
            m_tvalid <=0;
            m_tlast<=0;
            sc_rd<=0;
            rd_bank <=0;
            rd_state<=IDLE_RD;
            read_done_1 <=0;
            read_done_2 <=0;
            clear_bank_1 <= 0;
            clear_bank_2 <= 0;
        end
        else
        begin
            read_done_1 <=0;
            read_done_2 <=0;
            clear_bank_1 <=0;
            clear_bank_2<=0;
            if (config_s_tready & config_s_tvalid)
            begin
                if (!wt_bank)
                    nfft_reg_1 <= nfft;
                else
                    nfft_reg_2 <=nfft;
            end
            case (rd_state)
            IDLE_RD : begin
                sc_rd<=0;
                if (rd_bank ? full_2 : full_1)
                begin
                    rd_state <= READ;
                end
                if(m_tready)
                begin
                    m_tvalid<=0;
                    m_tlast<=0;
                end
            end
            READ :begin
                if (!m_tvalid || m_tready)
                begin
                if (!rd_bank & full_1)
                begin
                    rd_op_1 <= grid_1[sc_rd];
                    sc_rd <= sc_rd+1;
                    m_tvalid<=1;
                    clear_bank_1<=1;
                    clear_ptr <= sc_rd;
                    m_tlast<=0;
                    if (sc_rd == nfft_reg_1-1)
                    begin
                        m_tlast<=1;
                        rd_state<=IDLE_RD;
                        m_tvalid<=1;
                        rd_bank <= 1;
                        read_done_1<=1;
                    end
                end
                else if (rd_bank & full_2)
                begin
                    rd_op_2 <= grid_2[sc_rd];
                    sc_rd <= sc_rd+1;
                    m_tvalid<=1;
                    clear_bank_2<=1;
                    clear_ptr <= sc_rd;
                    m_tlast<=0;
                    if (sc_rd == nfft_reg_2-1)
                    begin
                        m_tlast<=1;
                        rd_state<=IDLE_RD;
                        m_tvalid<=1;
                        rd_bank <= 0;
                        read_done_2<=1;
                    end
                end
                end
            end
            default : rd_state <= IDLE_RD;
            endcase
        end
    end
    assign mapped_data = (rd_bank ^ m_tlast) ? rd_op_2 : rd_op_1;
endmodule

