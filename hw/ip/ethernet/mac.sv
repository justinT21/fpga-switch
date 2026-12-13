import interfaces::*;

module mac (
    input clk_i,
    input rst_ni,
    input mac_clk_en_i,
    input speed_t phy_speed_i,
    input gmii_mac_rx_t phy_rx_i,
    output gmii_mac_tx_t phy_tx_o,
    output mac_fifo_rx_t fifo_rx_o
);
  localparam logic [7:0] PreambleVal = 8'h55;
  localparam logic [7:0] SfdVal = 8'hd5;
  // TX Logic

  // RX Logic
  typedef enum logic [1:0] {
    IDLE = 2'b00,
    READING = 2'b01,
    WAIT_END = 2'b10  //error has happened
  } mac_state_e;

  mac_state_e current_state, next_state;

  logic rx_rst_n;

  cdc_async_rst rx_rst_sync (
      .clk_i (phy_rx_i.rx_clk),
      .rst_ni(rst_ni),
      .rst_no(rx_rst_n)
  );

  assign fifo_rx_o.rx_rst_n = rx_rst_n;

  logic [7:0] rx_data;
  logic [7:0] fcs_store  [5];
  logic [4:0] fcs_valid;
  logic [3:0] low_nibble;
  logic odd, mii_mode, crc_valid, rx_data_valid;
  logic mii_mode_sys;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) mii_mode_sys <= 1'b0;
    else mii_mode_sys <= (phy_speed_i != M_1000);
  end

  cdc_bit_sync mii_mode_sync (
      .clk_i(phy_rx_i.rx_clk),
      .rst_ni(rx_rst_n),
      .d_i(mii_mode_sys),
      .q_o(mii_mode)
  );

  always_ff @(posedge phy_rx_i.rx_clk or negedge rx_rst_n) begin : mii_realigner
    if (!rx_rst_n) begin
      low_nibble <= '0;
      odd <= 1'b0;
    end else if (current_state != READING && !phy_rx_i.rx_dv) begin
      odd <= 1'b0;
    end else if (current_state == READING && mii_mode) begin
      if (!odd) begin
        low_nibble <= phy_rx_i.rxd[3:0];
        odd <= 1'b1;
      end else begin
        odd <= 1'b0;
      end
    end
  end

  assign rx_data = mii_mode ? {phy_rx_i.rxd[3:0], low_nibble} : phy_rx_i.rxd;
  assign rx_data_valid = (current_state == READING) && phy_rx_i.rx_dv && (!mii_mode || odd);

  always_ff @(posedge phy_rx_i.rx_clk or negedge rx_rst_n) begin : mac_state_machine_ff
    if (!rx_rst_n) begin
      current_state <= IDLE;
    end else begin
      current_state <= next_state;
    end
  end

  always_comb begin : mac_state_machine_comb
    next_state = current_state;

    unique case (current_state)
      IDLE: begin
        if (phy_rx_i.rx_dv) begin
          if (phy_rx_i.rx_err) begin
            next_state = WAIT_END;
          end else begin
            if ((!mii_mode && phy_rx_i.rxd == SfdVal)
            || (mii_mode && phy_rx_i.rxd[3:0] == 4'hD)) begin
              next_state = READING;
            end
          end
        end
      end
      READING: begin
        if (phy_rx_i.rx_dv) begin
          if (phy_rx_i.rx_err) begin
            next_state = WAIT_END;
          end
        end else begin
          next_state = IDLE;
        end
      end
      WAIT_END: begin
        if (!phy_rx_i.rx_dv) begin
          next_state = IDLE;
        end
      end
      default: begin
        next_state = IDLE;
      end
    endcase
  end

  always_ff @(posedge phy_rx_i.rx_clk or negedge rx_rst_n) begin : rx_datapath
    if (!rx_rst_n) begin
      fcs_store <= '{default: '0};
      fcs_valid <= '0;
      fifo_rx_o.rxd <= '0;
      fifo_rx_o.rx_data_valid <= '0;
      fifo_rx_o.rx_packet_invalid <= '0;
      fifo_rx_o.rx_packet_last <= '0;
    end else begin
      fifo_rx_o.rx_data_valid     <= 1'b0;
      fifo_rx_o.rx_packet_last    <= 1'b0;
      fifo_rx_o.rx_packet_invalid <= 1'b0;

      unique case (current_state)
        IDLE: begin
          fcs_valid <= '0;
        end
        READING: begin
          if (phy_rx_i.rx_dv) begin
            if (phy_rx_i.rx_err) begin
              // end packet early
              if (fcs_valid[4]) begin
                // send data out, mark as last
                fifo_rx_o.rxd <= fcs_store[4];
                fifo_rx_o.rx_data_valid <= 1'b1;
                fifo_rx_o.rx_packet_last <= 1'b1;
                fifo_rx_o.rx_packet_invalid <= 1'b1;
              end
              fcs_valid <= '0;
            end else if (rx_data_valid) begin
              fcs_store[0] <= rx_data;
              for (int i = 1; i < 5; i++) begin
                fcs_store[i] <= fcs_store[i-1];
              end
              fcs_valid <= {fcs_valid[3:0], 1'b1};

              if (fcs_valid[4]) begin
                // send data out
                fifo_rx_o.rxd <= fcs_store[4];
                fifo_rx_o.rx_data_valid <= 1'b1;
                fifo_rx_o.rx_packet_last <= 1'b0;
              end
            end
          end else begin
            // end of packet
            if (fcs_valid[4]) begin
              // send data out, mark as last
              fifo_rx_o.rxd <= fcs_store[4];
              fifo_rx_o.rx_data_valid <= 1'b1;
              fifo_rx_o.rx_packet_last <= 1'b1;
              fifo_rx_o.rx_packet_invalid <= !crc_valid;
            end
            fcs_valid <= '0;
          end
        end
        WAIT_END: fcs_valid <= '0;
        default:  fcs_valid <= '0;
      endcase
    end
  end

  crc32 crc (
      .clk_i(phy_rx_i.rx_clk),
      .rst_ni(rx_rst_n),
      .data_i(rx_data),
      .data_valid_i(rx_data_valid),
      .init_i(current_state != READING && next_state == READING),
      .crc_valid_o(crc_valid)
  );
endmodule
