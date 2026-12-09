import interfaces::*;

module eth_top (
    input clk_i,
    input rst_ni,
    input rgmii_phy_i_t phy_rx_i,
    output rgmii_phy_o_t phy_tx_o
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
      .target_clk_i(phy_rx_i.rx_clk),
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


  rgmii_phy_if phy_if (
      .clk_i(clk_i),
      .rst_ni(rst_ni),
      .phy_i(phy_rx_i),
      .phy_speed_i(phy_speed),
      .mac_i(),
      .mac_o(),
      .phy_o(phy_tx_o),
      .mac_clk_en_o()
  );

  mac mac_module (
      .clk_i(),
      .rst_ni(),
      .mac_clk_en_i(),
      .phy_speed_i(),
      .phy_rx_i(),
      .phy_tx_o(),
      .fifo_rx_o()
  );

  afifo #(
      .DATA_WIDTH  ($bits(mac_fifo_rx_t)),
      .BUFFER_WIDTH(5)
  ) rx_afifo (
      .wclk_i(),
      .wrst_ni(),
      .wr_i(),
      .wdata_i(),
      .wfull_o(),
      .clk_i(),
      .rrst_ni(),
      .rd_i(),
      .rdata_o(),
      .rempty_o()
  );


endmodule
