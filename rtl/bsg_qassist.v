module bsg_qassist #(
    parameter VALUE_WIDTH   = 8,
    parameter RNG_WIDTH     = 8,
    parameter BUDGET_WIDTH  = 16,
    parameter COUNTER_WIDTH = 8
) (
    input  wire                       clk,
    input  wire                       rst_n,
    input  wire                       en,
    input  wire [VALUE_WIDTH-1:0]     target_value,
    input  wire [BUDGET_WIDTH-1:0]    measurement_budget,
    input  wire [7:0]                 q_refresh_period,
    input  wire [7:0]                 decorrelation_strength,
    input  wire [RNG_WIDTH-1:0]       fallback_rand,
    input  wire [RNG_WIDTH-1:0]       qsample_rand,
    output reg                        bit_out,
    output reg                        measurement_fire
);

    reg [BUDGET_WIDTH-1:0]    budget_used;
    reg [COUNTER_WIDTH-1:0]   refresh_counter;
    reg [RNG_WIDTH-1:0]       cached_qsample;

    wire                      refresh_now;
    wire                      measurement_allowed;
    wire [RNG_WIDTH-1:0]      active_qsample;
    wire [RNG_WIDTH-1:0]      effective_rand;

    function [RNG_WIDTH-1:0] expand_strength;
        input [7:0] strength;
        integer idx;
        begin
            for (idx = 0; idx < RNG_WIDTH; idx = idx + 1) begin
                expand_strength[idx] = strength[idx % 8];
            end
        end
    endfunction

    assign refresh_now = (q_refresh_period <= 8'd1) || (refresh_counter == {COUNTER_WIDTH{1'b0}});
    assign measurement_allowed = en && refresh_now && (budget_used < measurement_budget);
    assign active_qsample = measurement_allowed ? qsample_rand : cached_qsample;
    assign effective_rand =
        (decorrelation_strength == 8'd0)   ? fallback_rand :
        (decorrelation_strength == 8'd255) ? active_qsample :
        ((fallback_rand & ~expand_strength(decorrelation_strength)) |
         (active_qsample & expand_strength(decorrelation_strength)));

    always @(*) begin
        if (en) begin
            bit_out = (effective_rand < target_value);
        end else begin
            bit_out = 1'b0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            budget_used       <= {BUDGET_WIDTH{1'b0}};
            refresh_counter   <= {COUNTER_WIDTH{1'b0}};
            cached_qsample    <= {RNG_WIDTH{1'b0}};
            measurement_fire  <= 1'b0;
        end else if (en) begin
            measurement_fire <= measurement_allowed;

            if (measurement_allowed) begin
                cached_qsample <= qsample_rand;
                budget_used    <= budget_used + {{(BUDGET_WIDTH-1){1'b0}}, 1'b1};
            end

            if (q_refresh_period <= 8'd1) begin
                refresh_counter <= {COUNTER_WIDTH{1'b0}};
            end else if (refresh_counter == (q_refresh_period - 8'd1)) begin
                refresh_counter <= {COUNTER_WIDTH{1'b0}};
            end else begin
                refresh_counter <= refresh_counter + {{(COUNTER_WIDTH-1){1'b0}}, 1'b1};
            end
        end else begin
            measurement_fire <= 1'b0;
        end
    end

endmodule
