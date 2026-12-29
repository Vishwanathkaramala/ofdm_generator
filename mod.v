`timescale 1ns / 1ps
module mod(
    input clock,
    input reset_n,
    //config ports
    input config_s_tvalid,
    output reg config_s_tready,
    input [3:0] mod_order,
    input [6:0] pad_bits,
    //inputs
    input [31:0] data,
    input [5:0] t_user,
    input s_tvalid,
    input s_tlast,
    output reg s_tready,
    //outputs
    input m_tready,
    output reg m_tlast,
    output reg m_tvalid,
    output reg [31:0] mod_data
    );
    //fsm
    reg [1:0] state;
    localparam IDLE = 2'b00,
    LOAD = 2'b01,
    SEND = 2'b10;
    
    reg [31:0] word;
    reg [3:0] mod_order_reg;
    reg [6:0] pad_bits_reg;
    reg last;
    reg [6:0] bits_left;
    reg [5:0] t_user_reg;
    reg get_config;
    always @(posedge clock)
    begin
    if (!reset_n)
    begin
    mod_order_reg <= 0;
    pad_bits_reg <=0;
    last<=0;
    bits_left<=0;
    config_s_tready <=0;
    m_tvalid <=0;
    m_tlast <= 0;
    s_tready <=0;
    mod_data <=0;
    state <= IDLE;
    word <= 0;
    get_config<=0;
    end
    else
    begin
    case(state)
    IDLE:begin
    if(m_tready) //keeps last point on op until accepted
    begin
    m_tvalid <=0;
    m_tlast<=0;
    end
    if (!get_config)
    config_s_tready <= 1;
    else
    s_tready <=1;
    if (config_s_tvalid & config_s_tready)
    begin
    get_config<=1;
    mod_order_reg <= mod_order;
    pad_bits_reg <= pad_bits;
    config_s_tready <=0;
    s_tready <=1;
    end
    if (s_tvalid & s_tready )
    begin
    word <= data;
    last<= s_tlast;
    t_user_reg <= t_user;
    state <= LOAD;
    s_tready <= 0;
    end
    end
    LOAD : begin
    if(m_tready) //keeps last point on op until accepted
    begin
    m_tvalid <=0;
    m_tlast<=0;
    end
    word <= ~(32'hFFFFFFFF << t_user_reg)&word;
    bits_left <= last ? (t_user_reg + pad_bits_reg) : t_user_reg;
    state <= SEND; 
    end
    SEND : begin
    if (!m_tvalid || m_tready)
    begin
    mod_data <= {qam_level(mod_order_reg, {word[0],word[2],word[4],word[6]}), qam_level(mod_order_reg,{word[1],word[3],word[5],word[7]})};
    m_tvalid <=1'b1;
    bits_left <= bits_left - mod_order_reg;
    word <= word >> mod_order_reg;
    m_tlast <= last && (bits_left <= mod_order_reg);
    if (bits_left <= mod_order_reg)
    begin
    state <= IDLE;
    if (last) 
    get_config <= 0;
    end
    end
    end
    default : state <= IDLE;
    endcase
    end
    end
    // p = {a0, a1, a2, a3}: the axis bits, in the order they arrive.
    function signed [15:0] qam_level;
    input [3:0]mod; //mod_order
    input [3:0]pos; //real val positions 
    begin
    case(mod)
    4'd2 :case(pos[3])
    1'b0: qam_level =  16'sd11585; //qpsk 
    1'b1: qam_level = -16'sd11585;
    endcase
    4'd4 :case(pos[3:2])    //16QAM
    2'b00: qam_level =  16'sd5181;
    2'b01: qam_level =  16'sd15543;
    2'b10: qam_level = -16'sd5181;
    2'b11: qam_level = -16'sd15543;
    endcase
    4'd6 :case(pos[3:1])   //64QAM
    3'b000: qam_level =  16'sd7584;
    3'b001: qam_level =  16'sd2528;
    3'b010: qam_level =  16'sd12641;
    3'b011: qam_level =  16'sd17697;
    3'b100: qam_level = -16'sd7584;
    3'b101: qam_level = -16'sd2528;
    3'b110: qam_level = -16'sd12641;
    3'b111: qam_level = -16'sd17697;
    endcase
    4'd8 : case(pos[3:0])   //256 QAM
    4'b0000: qam_level =  16'sd6283;
    4'b0001: qam_level =  16'sd8796;
    4'b0010: qam_level =  16'sd3770;
    4'b0011: qam_level =  16'sd1257;
    4'b0100: qam_level =  16'sd13823;
    4'b0101: qam_level =  16'sd11309;
    4'b0110: qam_level =  16'sd16336;
    4'b0111: qam_level =  16'sd18849;
    4'b1000: qam_level = -16'sd6283;
    4'b1001: qam_level = -16'sd8796;
    4'b1010: qam_level = -16'sd3770;
    4'b1011: qam_level = -16'sd1257;
    4'b1100: qam_level = -16'sd13823;
    4'b1101: qam_level = -16'sd11309;
    4'b1110: qam_level = -16'sd16336;
    4'b1111: qam_level = -16'sd18849;
    endcase
    default: qam_level = 16'd0;
    endcase
    end
    endfunction
endmodule
