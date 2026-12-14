import interfaces::*;

module data_decoalescer (
    input clk_i,
    input rst_ni,
    input fifo_expanded_tx_t fifo_i,
    output logic fifo_ready_o,
    input mac_ready_i,
    output mac_fifo_tx_t mac_tx_o
);
  logic [AXI_DATA_WIDTH-1:0] out_txd;
  logic [NUM_BYTES-1:0] keep_mask;
  logic last_byte, last_reg;
  logic in_fire, out_fire;

  always_comb begin : output_struct
    mac_tx_o.txd = out_txd[7:0];
    mac_tx_o.tx_data_valid = keep_mask[0];
    mac_tx_o.tx_packet_last = last_byte && last_reg;

    last_byte = !keep_mask[1];
    fifo_ready_o = !keep_mask[0] || (last_byte && mac_ready_i);

    in_fire = fifo_i.tready && fifo_i.tvalid;
    out_fire = mac_ready_i && mac_tx_o.tvalid;
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin : reset_logic
    if (!rst_ni) begin
      keep_mask <= '0;
      last_reg  <= 1'b0;
    end else if (in_fire) begin
      keep_mask <= fifo_i.tkeep;
      last_reg  <= fifo_i.tlast;
    end else if (out_fire) begin
      keep_mask <= keep_mask >> 1;
    end
  end

  always_ff @(posedge clk_i) begin : data_array
    if (in_fire) begin
      out_txd <= fifo_i.txd;
    end else if (out_fire) begin
      out_txd <= out_txd >> 8;
    end
  end
endmodule
