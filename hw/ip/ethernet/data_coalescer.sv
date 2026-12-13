import interfaces::*;

module data_coalescer (
    input clk_i,
    input rst_ni,
    input mac_fifo_rx_t mac_rx_i,
    output fifo_expanded_rx_t fifo_o
);
  logic [AXI_DATA_WIDTH-1:0] out_rxd;
  logic [NUM_BYTES-2:0] keep_mask, out_keep;
  logic [NUM_BYTES-1:0] lane;
  logic out_valid, out_invalid, out_last;

  always_comb begin : output_struct
    fifo_o.rxd = out_rxd;
    fifo_o.rx_data_valid = out_valid;
    fifo_o.rx_packet_invalid = out_invalid;
    fifo_o.rx_packet_last = out_last;
    fifo_o.tkeep = {out_keep, 1'b1};
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin : reset_logic
    if (!rst_ni) begin
      keep_mask <= '0;
      lane <= NUM_BYTES'(1'b1);
      out_valid <= 1'b0;
      out_invalid <= 1'b0;
      out_last <= 1'b0;
      out_keep <= '0;
    end else begin
      // strobe signals
      out_valid <= 1'b0;
      out_last <= 1'b0;
      out_invalid <= 1'b0;
      out_keep <= '0;

      if (mac_rx_i.rx_data_valid) begin
        if (mac_rx_i.rx_packet_last || lane[NUM_BYTES-1]) begin
          // last byte of packet
          out_valid <= 1'b1;
          out_keep <= keep_mask;
          out_last <= mac_rx_i.rx_packet_last;
          out_invalid <= mac_rx_i.rx_packet_last && mac_rx_i.rx_packet_invalid;

          lane <= NUM_BYTES'(1'b1);
          keep_mask <= '0;
        end else begin
          lane <= {lane[NUM_BYTES-2:0], 1'b0};
          keep_mask <= {keep_mask[NUM_BYTES-3:0], 1'b1};
        end
      end
    end
  end

  always_ff @(posedge clk_i) begin : data_array
    if (mac_rx_i.rx_data_valid) begin
      for (int i = 0; i < NUM_BYTES - 1; i++) begin
        if (lane[i]) begin
          out_rxd[i*8+:8] <= mac_rx_i.rxd;
        end
      end
    end
  end
endmodule
