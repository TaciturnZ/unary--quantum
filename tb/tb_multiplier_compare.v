`timescale 1ns/1ps

module tb_multiplier_compare;

    parameter VALUE_WIDTH              = 8;
    parameter RNG_WIDTH                = 8;
    parameter COUNT_WIDTH              = 16;
    parameter STREAM_LENGTH            = 256;
    parameter X_VALUE                  = 64;
    parameter Y_VALUE                  = 96;
    parameter GEN_MODE                 = 0;
    parameter CORR_MODE                = 0;
    parameter MEASUREMENT_BUDGET       = 32;
    parameter Q_REFRESH_PERIOD         = 4;
    parameter DECORRELATION_STRENGTH   = 128;
    parameter CLASSICAL_AREA_PROXY     = 8;
    parameter QASSIST_AREA_PROXY       = 12;
    parameter BASE_ENERGY_PER_CYCLE    = 1;
    parameter MEASUREMENT_ENERGY_PROXY = 4;
    parameter MAX_WRITE_CYCLES         = 2048;

    reg clk;
    reg rst_n;
    reg en;
    reg read_or_write;

    reg [RNG_WIDTH-1:0] shared_rand;
    reg [RNG_WIDTH-1:0] a_local_rand;
    reg [RNG_WIDTH-1:0] b_local_rand;
    reg [RNG_WIDTH-1:0] a_qsample_rand;
    reg [RNG_WIDTH-1:0] b_qsample_rand;

    wire a_bit_classical;
    wire b_bit_classical;
    wire a_bit_qassist;
    wire b_bit_qassist;

    wire a_bit_selected;
    wire b_bit_selected;

    wire measurement_fire_a;
    wire measurement_fire_b;

    wire multiplier_dout;
    wire multiplier_carry_flag;
    wire [COUNT_WIDTH-1:0] multiplier_count;

    integer cycle_idx;
    integer write_cycles;
    integer output_ones;
    integer measurement_count;
    integer latency_cycles;
    integer total_cycles;
    integer area_proxy_int;
    integer energy_proxy_int;

    real product_true;
    real product_est;
    real abs_error;
    real mse_term;
    real area_proxy_real;
    real energy_proxy_real;

    localparam integer VALUE_DENOM = (1 << VALUE_WIDTH);
    localparam integer A_MEASUREMENT_BUDGET = MEASUREMENT_BUDGET / 2;
    localparam integer B_MEASUREMENT_BUDGET = MEASUREMENT_BUDGET - A_MEASUREMENT_BUDGET;
    localparam [VALUE_WIDTH-1:0] X_TARGET = X_VALUE;
    localparam [VALUE_WIDTH-1:0] Y_TARGET = Y_VALUE;
    localparam [15:0] A_MEASUREMENT_BUDGET_W = A_MEASUREMENT_BUDGET;
    localparam [15:0] B_MEASUREMENT_BUDGET_W = B_MEASUREMENT_BUDGET;
    localparam [7:0] Q_REFRESH_PERIOD_W = Q_REFRESH_PERIOD;
    localparam [7:0] DECORRELATION_STRENGTH_W = DECORRELATION_STRENGTH;

    function [RNG_WIDTH-1:0] next_rand;
        input [RNG_WIDTH-1:0] state;
        input [RNG_WIDTH-1:0] salt;
        reg feedback;
        begin
            feedback = state[RNG_WIDTH-1] ^ state[RNG_WIDTH-2] ^ state[1] ^ salt[0];
            next_rand = {state[RNG_WIDTH-2:0], feedback} + salt;
        end
    endfunction

    assign a_bit_selected = (GEN_MODE == 0) ? a_bit_classical : a_bit_qassist;
    assign b_bit_selected = (GEN_MODE == 0) ? b_bit_classical : b_bit_qassist;

    bsg_classical #(
        .VALUE_WIDTH(VALUE_WIDTH),
        .RNG_WIDTH(RNG_WIDTH),
        .GENERATOR_ID(0)
    ) classical_a (
        .target_value(X_TARGET),
        .corr_mode(CORR_MODE[1:0]),
        .shared_rand(shared_rand),
        .local_rand(a_local_rand),
        .en(en && !read_or_write),
        .bit_out(a_bit_classical)
    );

    bsg_classical #(
        .VALUE_WIDTH(VALUE_WIDTH),
        .RNG_WIDTH(RNG_WIDTH),
        .GENERATOR_ID(1)
    ) classical_b (
        .target_value(Y_TARGET),
        .corr_mode(CORR_MODE[1:0]),
        .shared_rand(shared_rand),
        .local_rand(b_local_rand),
        .en(en && !read_or_write),
        .bit_out(b_bit_classical)
    );

    bsg_qassist #(
        .VALUE_WIDTH(VALUE_WIDTH),
        .RNG_WIDTH(RNG_WIDTH)
    ) qassist_a (
        .clk(clk),
        .rst_n(rst_n),
        .en(en && !read_or_write),
        .target_value(X_TARGET),
        .measurement_budget(A_MEASUREMENT_BUDGET_W),
        .q_refresh_period(Q_REFRESH_PERIOD_W),
        .decorrelation_strength(DECORRELATION_STRENGTH_W),
        .fallback_rand(a_local_rand),
        .qsample_rand(a_qsample_rand),
        .bit_out(a_bit_qassist),
        .measurement_fire(measurement_fire_a)
    );

    bsg_qassist #(
        .VALUE_WIDTH(VALUE_WIDTH),
        .RNG_WIDTH(RNG_WIDTH)
    ) qassist_b (
        .clk(clk),
        .rst_n(rst_n),
        .en(en && !read_or_write),
        .target_value(Y_TARGET),
        .measurement_budget(B_MEASUREMENT_BUDGET_W),
        .q_refresh_period(Q_REFRESH_PERIOD_W),
        .decorrelation_strength(DECORRELATION_STRENGTH_W),
        .fallback_rand(b_local_rand),
        .qsample_rand(b_qsample_rand),
        .bit_out(b_bit_qassist),
        .measurement_fire(measurement_fire_b)
    );

    unary_multiplier #(
        .COUNT_WIDTH(COUNT_WIDTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .en(en),
        .read_or_write(read_or_write),
        .a_bit(a_bit_selected),
        .b_bit(b_bit_selected),
        .dout(multiplier_dout),
        .carry_flag(multiplier_carry_flag),
        .count(multiplier_count)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    always @(negedge clk) begin
        if (rst_n && en && !read_or_write && (GEN_MODE == 1)) begin
            if (measurement_fire_a) measurement_count = measurement_count + 1;
            if (measurement_fire_b) measurement_count = measurement_count + 1;
        end

        if (rst_n && en && read_or_write) begin
            if (multiplier_dout) output_ones = output_ones + 1;
        end
    end

    initial begin
        rst_n             = 1'b0;
        en                = 1'b0;
        read_or_write     = 1'b0;
        shared_rand       = 8'h5a;
        a_local_rand      = 8'h3c;
        b_local_rand      = 8'hc3;
        a_qsample_rand    = 8'h96;
        b_qsample_rand    = 8'h69;
        cycle_idx         = 0;
        write_cycles      = 0;
        output_ones       = 0;
        measurement_count = 0;
        latency_cycles    = 0;
        total_cycles      = 0;

        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        en    = 1'b1;

        for (cycle_idx = 0; cycle_idx < STREAM_LENGTH; cycle_idx = cycle_idx + 1) begin
            @(negedge clk);
            shared_rand    = next_rand(shared_rand, 8'h11);
            a_local_rand   = next_rand(a_local_rand, 8'h23);
            b_local_rand   = next_rand(b_local_rand, 8'h37);
            a_qsample_rand = next_rand(a_qsample_rand, 8'h4d);
            b_qsample_rand = next_rand(b_qsample_rand, 8'h5f);

            @(posedge clk);
            total_cycles = total_cycles + 1;
        end

        @(negedge clk);
        read_or_write = 1'b1;

        while ((multiplier_count != {COUNT_WIDTH{1'b0}} || multiplier_dout) && (write_cycles < MAX_WRITE_CYCLES)) begin
            @(posedge clk);
            total_cycles = total_cycles + 1;
            write_cycles = write_cycles + 1;
        end

        latency_cycles = total_cycles;
        product_true = (1.0 * X_VALUE / VALUE_DENOM) * (1.0 * Y_VALUE / VALUE_DENOM);
        product_est  = 1.0 * output_ones / STREAM_LENGTH;
        if (product_est >= product_true) begin
            abs_error = product_est - product_true;
        end else begin
            abs_error = product_true - product_est;
        end
        mse_term = abs_error * abs_error;

        if (GEN_MODE == 0) begin
            area_proxy_int = CLASSICAL_AREA_PROXY;
        end else begin
            area_proxy_int = QASSIST_AREA_PROXY;
        end

        energy_proxy_int = (latency_cycles * BASE_ENERGY_PER_CYCLE) +
                           (measurement_count * MEASUREMENT_ENERGY_PROXY);
        area_proxy_real = area_proxy_int;
        energy_proxy_real = energy_proxy_int;

        $display(
            "RESULT,scheme=%s,x=%0d,y=%0d,stream_length=%0d,corr_mode=%0d,measurement_budget=%0d,measurement_count=%0d,product_true=%0.6f,product_est=%0.6f,abs_error=%0.6f,mse_term=%0.6f,latency_cycles=%0d,area_proxy=%0.6f,energy_proxy=%0.6f",
            (GEN_MODE == 0) ?
                ((CORR_MODE == 0) ? "classical_shared" :
                 ((CORR_MODE == 1) ? "classical_indep" : "classical_mixed")) :
                "qassist",
            X_VALUE,
            Y_VALUE,
            STREAM_LENGTH,
            CORR_MODE,
            MEASUREMENT_BUDGET,
            measurement_count,
            product_true,
            product_est,
            abs_error,
            mse_term,
            latency_cycles,
            area_proxy_real,
            energy_proxy_real
        );

        if (multiplier_carry_flag) begin
            $display("WARN,carry_flag_asserted=1");
        end

        $finish;
    end

endmodule
