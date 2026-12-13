import interfaces::*;

module eth_top (
    input clk_i,
    input rst_ni,
    input rgmii_phy_i_t phy_rx_i,
    output rgmii_phy_o_t phy_tx_o,
    input axi_stream_rx_ready_i,
    output axi_stream_t axi_stream_rx_o
);
  // Speed Detection
  logic [11:0] slowness_factor;
  speed_t phy_speed;

  cdc_freq_counter #(
      .WINDOW_CYCLES(8),
      .COUNTER_WIDTH(12),
      .STAGES(2)
  ) speed_detector (
      .ref_clk_i(clk_i),
      .ref_rst_ni(rst_ni),
      .target_clk_i(phy_mac.rx_clk),
      .slowness_factor(slowness_factor)
  );

  always_comb begin : speed_select
    if (slowness_factor <= 12'd3) begin
      phy_speed = M_1000;
    end else if (slowness_factor <= 12'd27) begin
      phy_speed = M_100;
    end else begin
      phy_speed = M_10;
    end
  end

  logic afifo_empty, mac_clk_en;
  fifo_expanded_rx_t expander_fifo;
  mac_fifo_rx_t afifo_coalescer, afifo_rdata;
  gmii_mac_rx_t phy_mac;
  gmii_mac_tx_t mac_phy;
  mac_fifo_rx_t mac_afifo;

  rgmii_phy_if phy_if (
      .clk_i(clk_i),
      .rst_ni(rst_ni),
      .phy_i(phy_rx_i),
      .phy_speed_i(phy_speed),
      .mac_i(mac_phy),
      .mac_o(phy_mac),
      .phy_o(phy_tx_o),
      .mac_clk_en_o(mac_clk_en)
  );

  mac mac_module (
      .clk_i(clk_i),
      .rst_ni(rst_ni),
      .mac_clk_en_i(mac_clk_en),
      .phy_speed_i(phy_speed),
      .phy_rx_i(phy_mac),
      .phy_tx_o(mac_phy),
      .fifo_rx_o(mac_afifo)
  );

  afifo #(
      .DATA_WIDTH  ($bits(mac_fifo_rx_t)),
      .BUFFER_WIDTH(5)
  ) rx_afifo (
      .wclk_i(phy_mac.rx_clk),
      .wrst_ni(mac_afifo.rx_rst_n),
      .wr_i(mac_afifo.rx_data_valid),
      .wdata_i(mac_afifo),
      .wfull_o(),
      .rclk_i(clk_i),
      .rrst_ni(rst_ni),
      .rd_i(1'b1),
      .rdata_o(afifo_rdata),
      .rempty_o(afifo_empty)
  );

  always_comb begin : coalescer_valid
    afifo_coalescer = afifo_rdata;
    afifo_coalescer.rx_data_valid = !afifo_empty;
  end


  data_coalescer coalescer (
      .clk_i(clk_i),
      .rst_ni(rst_ni),
      .mac_rx_i(afifo_coalescer),
      .fifo_o(expander_fifo)
  );

  rx_fifo #(
      .BUFFER_WIDTH(10)
  ) rx_packet_fifo (
      .clk_i(clk_i),
      .rst_ni(rst_ni),
      .rxd_i(expander_fifo.rxd),
      .rx_data_valid_i(expander_fifo.rx_data_valid),
      .rx_packet_invalid_i(expander_fifo.rx_packet_invalid),
      .rx_packet_last_i(expander_fifo.rx_packet_last),
      .rx_tkeep_i(expander_fifo.tkeep),
      .axi_stream_ready_i(axi_stream_rx_ready_i),
      .axi_stream_o(axi_stream_rx_o),
      .frame_dropped_o()
  );


endmodule
