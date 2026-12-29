`timescale 1ns / 1ps

module controller(
    input clock,
    input reset_n,
    //AXI - user
    input s_tvalid,  
    output reg s_tready,
    input s_tlast,
    input [3:0] s_mod_order,
    input [6:0] s_pad_bits,
    input [11:0] s_nfft,
    input [9:0] s_nsc,
    input [10:0] s_first_bin,
    input signed [15:0] s_real_ph,
    input signed [15:0] s_img_ph,
    input [8:0] s_cp_len,
    //config mod
    input m_cfg_mod_tready,  
    output reg m_cfg_mod_tvalid,
    output reg [3:0] mod_order,  //cfg ips
    output reg [6:0] pad_bits,
    //config rb-mapper
    input m_cfg_rb_tready,      
    output reg m_cfg_rb_tvalid,
    output [11:0] nfft, //cfg ips
    output reg [9:0] nsc,
    output reg [10:0] first_bin,
    //config phase ifftshift
    input m_cfg_phase_tready,     
    output reg m_cfg_phase_tvalid,
    output reg signed [15:0] real_ph, //cfg ips and nfft
    output reg signed [15:0] img_ph, 
	 output [3:0] log2,
    //config cp
    input m_cfg_cp_tready,        
    output reg m_cfg_cp_tvalid,
    output reg [8:0] cp_len, //cfg ips with nfft
    
    output reg done
    );
    
    reg [11:0]nfft_reg;
    reg [6:0] pad_bits_reg;
    reg [3:0] mod_order_reg;
    reg [9:0] nsc_reg;
    reg [10:0] first_bin_reg;
    reg [8:0] cp_mem [0:13];
    reg [15:0] img_ph_mem [0:13];
    reg [15:0] real_ph_mem [0:13];
    reg [1:0] state;
    reg [3:0] wt;
    reg [3:0] sent_mod;
    reg [3:0] sent_rb;
    reg [3:0]sent_ph;
    reg [3:0]sent_cp;
    reg error;
    localparam  IDLE = 2'b00,
    LOAD = 2'b01,
    CONFIG = 2'b10,
    REPORT = 2'b11;
    assign nfft = nfft_reg;
    assign log2 = nfft[11] ? 11 : nfft[10] ? 10 : 9;
	 
    always @ (posedge clock)
    begin
    if (!reset_n)
    begin
        s_tready <=0;
        m_cfg_mod_tvalid <=0;     
        m_cfg_rb_tvalid<=0;   
        m_cfg_phase_tvalid <=0;
        m_cfg_cp_tvalid<=0;
        mod_order<=0;
        pad_bits<=0;
        img_ph <=0;
        real_ph<=0;
        cp_len<=0;
        sent_mod<=0;
        sent_rb<=0;
        sent_ph<=0;
        sent_cp<=0;
        state <= IDLE;
        wt<=0;
        done<=0;
        nfft_reg <= 0; 
        nsc_reg <= 0; 
        first_bin_reg <= 0; 
        mod_order_reg <= 0; 
        pad_bits_reg <= 0;
        error<=0;
    end
    else
    begin
    case(state)
    IDLE : begin
        s_tready <=1;
        sent_mod<=0;
        sent_rb<=0;
        sent_ph<=0;
        sent_cp<=0;
        state<=LOAD;
        done<=0;
        error<=0;
        end
    LOAD : begin
    if (s_tvalid & s_tready)
    begin
        mod_order_reg <= s_mod_order;
        pad_bits_reg <= s_pad_bits;
        first_bin_reg <= s_first_bin;
        nfft_reg <= s_nfft;
        nsc_reg <= s_nsc;
        cp_mem[wt] <= s_cp_len;
        img_ph_mem[wt] <= s_img_ph;
        real_ph_mem[wt]<=s_real_ph;
        wt<=wt+1;
        if (wt==13 || s_tlast)
        begin
            wt<=0;
            s_tready<=0;
            if (wt == 13 && s_tlast)
                state <= CONFIG;
            else
            begin
                error <= 1;
                state <= REPORT;   // no configs are sent for a bad slot
            end 
        end
        end
    end
    CONFIG : begin
    if (m_cfg_mod_tready | !m_cfg_mod_tvalid)
    begin
        if (sent_mod < 14)
        begin
            mod_order <= mod_order_reg;
            pad_bits <= pad_bits_reg;
            m_cfg_mod_tvalid <=1;
            sent_mod <= sent_mod+1;
        end
        else
            m_cfg_mod_tvalid <=0;
    end
    if (m_cfg_rb_tready | !m_cfg_rb_tvalid)
    begin
        if (sent_rb < 14)
        begin
            nsc <= nsc_reg;
            first_bin<=first_bin_reg;
            sent_rb<=1+sent_rb;
            m_cfg_rb_tvalid <=1;
        end
        else
            m_cfg_rb_tvalid <=0;
    end
    if (m_cfg_phase_tready  | !m_cfg_phase_tvalid)
    begin
        if (sent_ph < 14)
        begin
            img_ph<=img_ph_mem[sent_ph];
            real_ph<= real_ph_mem[sent_ph];
            sent_ph <= sent_ph+1;
            m_cfg_phase_tvalid <=1;
        end
        else
            m_cfg_phase_tvalid <=0;
    end
    if (m_cfg_cp_tready | !m_cfg_cp_tvalid)
    begin
        if (sent_cp < 14)
        begin
            cp_len <= cp_mem[sent_cp];
            sent_cp<=sent_cp+1;
            m_cfg_cp_tvalid <=1;
        end
        else
        begin
            m_cfg_cp_tvalid <=0;
        end
    end
    if (sent_mod == 14 & sent_rb == 14 & sent_ph == 14 & sent_cp == 14 & !m_cfg_mod_tvalid & !m_cfg_rb_tvalid & !m_cfg_phase_tvalid & !m_cfg_cp_tvalid) 
        state <= REPORT;
    end
    REPORT : begin
        done<=1;
        state<= IDLE;
    end
    endcase
    end
    end
endmodule
