module crc32 (
    input clk_i,
    input rst_ni,
    input [7:0] data_i,
    input data_valid_i,
    input init_i,
    output logic [31:0] crc_o,
    output crc_valid_o  // 1 cycle latency
);
  localparam logic [31:0] Crc32ResidueValue = 32'h2144df1c;

  logic [31:0] lfsr_state, next_lfsr_state, cur_state;

  assign cur_state = init_i ? 32'hFFFF_FFFF : lfsr_state;

  always_ff @(posedge clk_i or negedge rst_ni) begin : lfsr_ff
    if (!rst_ni) begin
      lfsr_state <= '1;
    end else if (data_valid_i) begin
      lfsr_state <= next_lfsr_state;
    end else if (init_i) begin
      lfsr_state <= '1;
    end
  end

  lfsr #(
      .LFSR_WIDTH(32),
      .POLYNOMIAL(32'h04C11DB7),
      .REVERSE(1'b1),
      .DATA_WIDTH(8)
  ) crc_32 (
      .data_i (data_valid_i ? data_i : 8'b0),
      .state_i(cur_state),
      .state_o(next_lfsr_state)
  );

  assign crc_valid_o = (lfsr_state == ~Crc32ResidueValue);
  assign crc_o = ~lfsr_state;
endmodule
