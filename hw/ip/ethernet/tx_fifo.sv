import interfaces::*;

module tx_fifo #(
    parameter int unsigned BUFFER_WIDTH = 10
) (
    input clk_i,
    input rst_ni,

    input fifo_tx_ready_i,
    output fifo_expanded_tx_t fifo_o,

    input axi_stream_t axi_stream_i,
    output logic axi_stream_ready_o
);

  (* ram_style = "block" *) logic [AXI_DATA_WIDTH + NUM_BYTES-1:0] mem[1<<BUFFER_WIDTH];

  logic [BUFFER_WIDTH:0] wr_ptr, rd_ptr;

  logic [AXI_DATA_WIDTH-1:0] txd;
  logic tx_data_valid;
  logic tx_packet_last;
  logic [NUM_BYTES-1:0] tx_tkeep;

  always_comb begin : fifo_assignment
    fifo_o.txd = txd;
    fifo_o.tx_data_valid = tx_data_valid;
    fifo_o.tx_packet_last = tx_packet_last;
    fifo_o.tx_tkeep = tx_tkeep;
  end

  logic fifo_full, fifo_empty;
  logic mem_wr_en, mem_rd_en;

  logic [NUM_BYTES-2:0] reduced_tkeep;
  logic [NUM_BYTES-2:0] tkeep_hi;

  assign reduced_tkeep = axi_stream_i.tkeep[NUM_BYTES-1:1];

  assign fifo_full = (wr_ptr[BUFFER_WIDTH] != rd_ptr[BUFFER_WIDTH])
        && (wr_ptr[BUFFER_WIDTH-1:0] == rd_ptr[BUFFER_WIDTH-1:0]);
  assign fifo_empty = (wr_ptr == rd_ptr) && !fifo_full;

  assign mem_wr_en = axi_stream_i.tvalid;
  // prefetch read
  assign mem_rd_en = !fifo_empty && (fifo_tx_ready_i || !tx_data_valid);

  assign axi_stream_ready_o = !fifo_full;
  assign tx_tkeep = {tkeep_hi, 1'b1};

  always_ff @(posedge clk_i) begin : bram_ff
    if (mem_wr_en) begin
      mem[wr_ptr[BUFFER_WIDTH-1:0]] <= {axi_stream_i.tlast, axi_stream_i.tdata, reduced_tkeep};
    end
    if (mem_rd_en) begin
      {tx_packet_last, txd, tkeep_hi} <= mem[rd_ptr[BUFFER_WIDTH-1:0]];
    end
  end

  // Write Control
  always_ff @(posedge clk_i or negedge rst_ni) begin : ptr_updates
    if (!rst_ni) begin
      wr_ptr <= '0;
    end else if (mem_wr_en) begin
      wr_ptr <= wr_ptr + 1'b1;
    end
  end

  // Read Control
  always_ff @(posedge clk_i or negedge rst_ni) begin : read_updates
    if (!rst_ni) begin
      rd_ptr <= '0;
      tx_data_valid <= 1'b0;
    end else if (mem_rd_en) begin
      rd_ptr <= rd_ptr + 1'b1;
      tx_data_valid <= 1'b1;
    end else if (fifo_tx_ready_i) begin
      tx_data_valid <= 1'b0;
    end
  end
endmodule
