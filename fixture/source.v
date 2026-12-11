`timescale 1ns/1ps
module bench_source(
    input wire clk, input wire reset, input wire [6:0] drive,
    input wire [23:0] data,
    output wire [7:0] flags, output wire [15:0] reading
);

    reg [4:0] elapsed;
    reg [3:0] near_delay,far_delay;
    reg [2:0] near_width,far_width;
    reg [7:0] near_amp,far_amp;
    reg signed [8:0] zero;
    reg [1:0] peak_occupied;
    reg [8:0] hold0,hold1;
    reg [1:0] blank_edges;
    reg collecting_blank, blank_valid;
    wire near_up=elapsed>=near_delay && elapsed<near_delay+near_width;
    wire far_up=elapsed>=far_delay && elapsed<far_delay+far_width;
    wire [8:0] combined={1'b0,(near_up ? near_amp : 8'b0)}+{1'b0,(far_up ? far_amp : 8'b0)};
    wire signed [8:0] observed=$signed(combined)+zero;
    wire signed [8:0] adc=observed>35 ? 35 : observed;
    wire blank_accepted=drive[6] && drive[5] && !drive[0] && !peak_occupied[1] && !drive[2];
    assign flags={peak_occupied,blank_accepted,blank_valid,drive[2:1],observed>35,drive[0]};
    assign reading=drive[6] && !drive[5] ? {7'b0,(drive[1] ? hold1 : hold0)} : {{7{adc[8]}},adc};
    always @(posedge clk) begin
        if(reset) begin
            elapsed<=31; near_delay<=0; far_delay<=0;
            near_width<=0; far_width<=0; near_amp<=0; far_amp<=0; peak_occupied<=0; hold0<=0; hold1<=0; zero<=0;
            blank_edges<=0; collecting_blank<=0; blank_valid<=0;
        end else if(drive[0]) begin
            collecting_blank<=0;
            elapsed<=0;
            near_delay<=data[3:0]; far_delay<=data[7:4];
            near_width<=data[10:8]; far_width<=data[13:11];
            near_amp<={2'b0,data[19:14]}; far_amp<={4'b0,data[23:20]};
        end else begin
            if(blank_accepted) begin collecting_blank<=1; blank_edges<=0; blank_valid<=0; end
            else if(collecting_blank && !drive[2] && !peak_occupied[1] && combined==0) begin
                blank_edges<=blank_edges+1'b1;
                if(blank_edges==1) begin blank_valid<=1; collecting_blank<=0; end
            end else if(collecting_blank) blank_edges<=0;
            if(drive[1] && (!drive[6] || drive[5])) zero<={{5{data[3]}},data[3:0]};
            if(elapsed!=31) elapsed<=elapsed+1'b1;
            if(drive[5] && !drive[6] && !drive[2]) peak_occupied<=0;
            else if(combined!=0) begin
                peak_occupied<=peak_occupied | drive[4:3];
                if(drive[3] && (!peak_occupied[0] || combined>hold0)) hold0<=combined;
                if(drive[4] && (!peak_occupied[1] || combined>hold1)) hold1<=combined;
            end
        end
    end

endmodule
