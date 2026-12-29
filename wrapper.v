`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/16/2026 02:33:56 PM
// Design Name: 
// Module Name: wrapper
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


module wrapper(
    input clock,
    input reset_n,
    //controller
    input s_tvalid,
    input s_tlast,
    output s_tready,
    input [3:0] s_mod_order,
    input [6:0] s_pad_bits,
    input [11:0] s_nfft,
    input [9:0] s_nsc,
    input [10:0] s_first_bin,
    input signed [15:0] s_real_ph,
    input signed [15:0] s_img_ph,
    input [8:0] s_cp_len,
    output done,
    //mod 
    input s_mod_tvalid,
    input s_mod_tlast,
    output s_mod_tready,
    input [5:0] t_user,
    input [31:0]data,
    //cp
    output m_cp_tvalid,
    input m_cp_tready,
    output m_cp_tlast,
    output [31:0]ofdm_symbol
    );
    
    //configs handshake
    wire config_mod_tready, config_mod_tvalid;
    wire config_rb_tready, config_rb_tvalid;
    wire config_phase_tready, config_phase_tvalid;
    wire config_cp_tready, config_cp_tvalid;
    //ips
    wire [3:0] mod_order;
    wire [6:0] pad_bits;
    wire [11:0] nfft;
    wire [3:0] log2;
    wire [9:0] nsc;
    wire [10:0] first_bin;
    wire signed [15:0] real_ph;
    wire signed [15:0] img_ph;
    wire [8:0] cp_len;
    
    wire mod_rb_tready, mod_rb_tvalid, mod_rb_tlast;
    wire [31:0] mod_rb_data;
    wire rb_phase_tready, rb_phase_tvalid, rb_phase_tlast;
    wire [31:0] rb_phase_data;
	wire ifft_cp_tready, ifft_tvalid;
    reg [31:0] ifft_cp_data;
    wire phase_ifft_tvalid, phase_ifft_tlast;
    wire [31:0] phase_ifft_data;
    wire [3:0] phase_ifft_log2;
    wire [59:0] ifft_data;
    reg ifft_cp_tvalid;
    wire [3:0]sh = ifft_data[59:56] +1>>1;  //rounds & div by 2 to match the matlab
    wire signed [27:0] i_val = $signed(ifft_data[55:28]) >>> sh;
    wire signed[27:0] r_val = $signed(ifft_data[27:0])>>>sh;
    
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
    
    controller ctrler(
    .clock(clock),
    .reset_n(reset_n),
    .s_tready(s_tready),
    .s_tvalid(s_tvalid),
    .s_tlast(s_tlast),
    .s_mod_order(s_mod_order),
    .s_pad_bits( s_pad_bits),
    .s_nfft(s_nfft),
    .s_nsc(s_nsc),
    .s_first_bin(s_first_bin),
    .s_real_ph(s_real_ph),
    .s_img_ph( s_img_ph),
    .s_cp_len(s_cp_len),
    
    .m_cfg_mod_tready( config_mod_tready),  
    .m_cfg_mod_tvalid(config_mod_tvalid),
    .mod_order(mod_order), 
    .log2(log2),
    .pad_bits(pad_bits),
    .m_cfg_rb_tready( config_rb_tready),      
    .m_cfg_rb_tvalid(config_rb_tvalid),
    .nfft(nfft),
    .nsc(nsc),
    .first_bin(first_bin),
    .m_cfg_phase_tready( config_phase_tready),     
    .m_cfg_phase_tvalid(config_phase_tvalid),
    .real_ph(real_ph), 
    .img_ph(img_ph), 
    .m_cfg_cp_tready( config_cp_tready),        
    .m_cfg_cp_tvalid(config_cp_tvalid),
    .cp_len(cp_len),
    .done(done)
    );
    
    mod modulation(
    .clock(clock),
    .reset_n(reset_n),
    .config_s_tvalid(config_mod_tvalid),//config
    .config_s_tready(config_mod_tready),
    .mod_order(mod_order),
    .pad_bits(pad_bits),
    .s_tvalid(s_mod_tvalid),//in
    .s_tready(s_mod_tready),
    .s_tlast(s_mod_tlast),
    .t_user(t_user),
    .data(data),
    .m_tvalid(mod_rb_tvalid),//op
    .m_tready(mod_rb_tready),
    .mod_data(mod_rb_data),
    .m_tlast(mod_rb_tlast)
    );
    
    rb_mapper rb_map(
    .clock(clock),
    .reset_n(reset_n),
    .config_s_tvalid(config_rb_tvalid),
    .config_s_tready(config_rb_tready),
    .nfft(nfft),
    .nsc(nsc),
    .first_bin(first_bin),
    .s_tvalid(mod_rb_tvalid),
    .s_tready(mod_rb_tready),
    .data(mod_rb_data),
    .s_tlast(mod_rb_tlast),
    .m_tvalid(rb_phase_tvalid),
    .m_tready(rb_phase_tready),
    .m_tlast(rb_phase_tlast),
    .mapped_data(rb_phase_data)
    );
    
    phase_ifft phase(
    .clock(clock),
    .reset_n(reset_n),
    .config_s_tvalid(config_phase_tvalid),
    .config_s_tready(config_phase_tready),
    .nfft(nfft),
    .log2(log2),
    .real_ph(real_ph),
    .img_ph(img_ph),
    .s_tvalid(rb_phase_tvalid),
    .s_tready(rb_phase_tready),
    .data(rb_phase_data),
    .s_tlast(rb_phase_tlast),
    .cp_tready(ifft_cp_tready),
    .ip_tvalid(ifft_cp_tvalid),
    .m_tvalid(phase_ifft_tvalid),
    .m_tready(1'b1),
    .m_tlast(phase_ifft_tlast),
    .ifft_shift_data(phase_ifft_data),
    .out_log2(phase_ifft_log2)
    );
	
	ifft ifft_wrap ( 
	.clk(clock),
	.rst(reset_n),
	.validIn(phase_ifft_tvalid),
	.channelIn(8'd0),
	.d({1'b1, phase_ifft_log2,phase_ifft_data}), //enable[36] + log2[35:32]  + data[31:0]
	.validOut(ifft_tvalid),
	.channelOut(),
	.q(ifft_data)
	);

    cp_add cp(
    .clock(clock),
    .reset_n(reset_n),
    .config_s_tvalid(config_cp_tvalid),
    .config_s_tready(config_cp_tready),
    .nfft(nfft),
    .cp_len(cp_len),
    .s_tvalid(ifft_cp_tvalid),
 	.s_tready(ifft_cp_tready),
 	.data(ifft_cp_data),
  	.s_tlast(1'b0),
    .m_tvalid(m_cp_tvalid),
    .m_tready(m_cp_tready),
    .m_tlast(m_cp_tlast),
    .ofdm_symbol(ofdm_symbol)
    );
    
    always @(posedge clock)
    begin
    if (!reset_n)
    begin
    ifft_cp_tvalid <= 0;
    ifft_cp_data <= 0;
    end
    else
    begin
    ifft_cp_tvalid <= ifft_tvalid;
    ifft_cp_data <= {clip(i_val), clip(r_val)};
    end
    end
endmodule