module bsg_classical #(
    parameter VALUE_WIDTH  = 8,
    parameter RNG_WIDTH    = 8,
    parameter GENERATOR_ID = 0
) (
    input  wire [VALUE_WIDTH-1:0] target_value,
    input  wire [1:0]             corr_mode,
    input  wire [RNG_WIDTH-1:0]   shared_rand,
    input  wire [RNG_WIDTH-1:0]   local_rand,
    input  wire                   en,
    output reg                    bit_out
);

    reg [RNG_WIDTH-1:0] active_rand;

    always @(*) begin
        case (corr_mode)
            2'd0: begin
                active_rand = shared_rand;
            end
            2'd1: begin
                active_rand = local_rand;
            end
            2'd2: begin
                if (GENERATOR_ID == 0) begin
                    active_rand = {shared_rand[RNG_WIDTH-1:RNG_WIDTH/2], local_rand[(RNG_WIDTH/2)-1:0]};
                end else begin
                    active_rand = {local_rand[RNG_WIDTH-1:RNG_WIDTH/2], shared_rand[(RNG_WIDTH/2)-1:0]};
                end
            end
            default: begin
                active_rand = local_rand ^ shared_rand;
            end
        endcase

        if (en) begin
            bit_out = (active_rand < target_value);
        end else begin
            bit_out = 1'b0;
        end
    end

endmodule
