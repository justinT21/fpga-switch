import interfaces::*;

module rx_fifo #(
    parameter int unsigned BUFFER_WIDTH = 10
) (
    input clk_i,
    input rst_ni,

    input [AXI_DATA_WIDTH-1:0] rxd_i,
    input rx_data_valid_i,
    input rx_packet_invalid_i,
    input rx_packet_last_i,
    input [NUM_BYTES-1:0] rx_tkeep_i,

    input axi_stream_ready_i,
    output axi_stream_t axi_stream_o,

    output logic frame_dropped_o
);

  (* ram_style = "block" *) logic [AXI_DATA_WIDTH + NUM_BYTES-1:0] mem[1<<BUFFER_WIDTH];

  logic [BUFFER_WIDTH:0] wr_work, wr_commit, rd_ptr;

  logic fifo_full, fifo_empty, drop_frame;
  logic mem_wr_en, mem_rd_en;

  logic [AXI_DATA_WIDTH-1:0] tdata;
  logic tvalid;
  logic tlast;
  logic [NUM_BYTES-2:0] tkeep;

  always_comb begin : axi_stream_recombination
    axi_stream_o.tdata  = tdata;
    axi_stream_o.tvalid = tvalid;
    axi_stream_o.tlast  = tlast;
    axi_stream_o.tdest  = '0;
    axi_stream_o.tkeep  = {tkeep, 1'b1};
  end

  // full uses speculative, empty uses committed
  assign fifo_full = (wr_work[BUFFER_WIDTH] != rd_ptr[BUFFER_WIDTH])
        && (wr_work[BUFFER_WIDTH-1:0] == rd_ptr[BUFFER_WIDTH-1:0]);
  assign fifo_empty = (wr_commit == rd_ptr);

  assign mem_wr_en = rx_data_valid_i && !drop_frame && !fifo_full && !(rx_packet_last_i && rx_packet_invalid_i);
  assign mem_rd_en = !fifo_empty && (axi_stream_ready_i || !tvalid);

  always_ff @(posedge clk_i) begin : bram_ff
    if (mem_wr_en) begin
      mem[wr_work[BUFFER_WIDTH-1:0]] <= {rx_packet_last_i, rxd_i, rx_tkeep_i[NUM_BYTES-1:1]};
    end
    if (mem_rd_en) begin
      {tlast, tdata, tkeep} <= {mem[rd_ptr[BUFFER_WIDTH-1:0]]};
    end
  end

  // Speculative Write and Rollback
  always_ff @(posedge clk_i or negedge rst_ni) begin : ptr_updates
    if (!rst_ni) begin
      wr_work <= '0;
      wr_commit <= '0;
      frame_dropped_o <= '0;
      drop_frame <= 1'b0;
    end else begin
      frame_dropped_o <= '0;

      if (rx_data_valid_i) begin
        if (rx_packet_last_i) begin
          if (!rx_packet_invalid_i && !drop_frame && !fifo_full) begin
            wr_work   <= wr_work + 1'b1;
            // commit good frame
            wr_commit <= wr_work + 1'b1;
          end else begin
            // error, rollback
            wr_work <= wr_commit;
            frame_dropped_o <= 1'b1;
          end
          drop_frame <= 1'b0;
        end else if (!drop_frame) begin
          if (!fifo_full) begin
            wr_work <= wr_work + 1'b1;
          end else begin
            // ram is full, ignore remaining frames until last
            drop_frame <= 1'b1;
          end
        end
      end
    end
  end

  // Read Control
  always_ff @(posedge clk_i or negedge rst_ni) begin : read_updates
    if (!rst_ni) begin
      rd_ptr <= '0;
      tvalid <= 1'b0;
    end else if (mem_rd_en) begin
      rd_ptr <= rd_ptr + 1'b1;
      tvalid <= 1'b1;
    end else if (axi_stream_ready_i) begin
      tvalid <= 1'b0;
    end
  end
endmodule
