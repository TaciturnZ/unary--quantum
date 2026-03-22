module unary_multiplier #(
    parameter COUNT_WIDTH = 16
) (
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   en,
    input  wire                   read_or_write,
    input  wire                   a_bit,
    input  wire                   b_bit,
    output reg                    dout,
    output reg                    carry_flag,
    output reg [COUNT_WIDTH-1:0]  count
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count      <= {COUNT_WIDTH{1'b0}};
            dout       <= 1'b0;
            carry_flag <= 1'b0;
        end else if (en) begin
            if (!read_or_write) begin
                dout <= 1'b0;
                if (a_bit && b_bit) begin
                    if (&count) begin
                        carry_flag <= 1'b1;
                    end else begin
                        count      <= count + {{(COUNT_WIDTH-1){1'b0}}, 1'b1};
                        carry_flag <= 1'b0;
                    end
                end else begin
                    carry_flag <= 1'b0;
                end
            end else begin
                carry_flag <= 1'b0;
                if (count != {COUNT_WIDTH{1'b0}}) begin
                    dout  <= 1'b1;
                    count <= count - {{(COUNT_WIDTH-1){1'b0}}, 1'b1};
                end else begin
                    dout <= 1'b0;
                end
            end
        end
    end

endmodule
