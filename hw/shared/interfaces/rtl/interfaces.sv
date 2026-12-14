package interfaces;
  parameter int AXI_DATA_WIDTH = 64;  // must be multiple of 8
  parameter int NUM_BYTES = AXI_DATA_WIDTH / 8;
  parameter int NUM_PORTS = 4;

  typedef struct packed {
    logic tx_clk;
    logic [3:0] txd;
    logic tx_ctl;
  } rgmii_phy_o_t;

  typedef struct packed {
    logic rx_clk;
    logic [3:0] rxd;
    logic rx_ctl;
  } rgmii_phy_i_t;

  typedef struct packed {
    logic rx_clk;
    logic [7:0] rxd;
    logic rx_dv;
    logic rx_err;
  } gmii_mac_rx_t;

  typedef struct packed {
    logic [7:0] txd;
    logic tx_en;
    logic tx_err;
  } gmii_mac_tx_t;

  typedef struct packed {
    logic [7:0] rxd;
    logic rx_data_valid;
    logic rx_packet_invalid;
    logic rx_packet_last;
    logic rx_rst_n;
  } mac_fifo_rx_t;

  typedef struct packed {
    logic [7:0] txd;
    logic tx_data_valid;
    logic tx_packet_last;
  } mac_fifo_tx_t;

  typedef struct packed {
    logic [AXI_DATA_WIDTH-1:0] rxd;
    logic rx_data_valid;
    logic rx_packet_invalid;
    logic rx_packet_last;
    logic [NUM_BYTES-1:0] tkeep;
  } fifo_expanded_rx_t;

  typedef struct packed {
    logic [AXI_DATA_WIDTH-1:0] txd;
    logic tx_data_valid;
    logic tx_packet_last;
    logic [NUM_BYTES-1:0] tkeep;
  } fifo_expanded_tx_t;

  typedef struct packed {
    logic [AXI_DATA_WIDTH-1:0] tdata;
    logic tvalid;
    logic tlast;
    logic [NUM_PORTS-1:0] tdest;
    logic [NUM_BYTES-1:0] tkeep;
  } axi_stream_t;

  typedef enum logic [2:0] {
    M_1000,
    M_100,
    M_10
  } speed_t;
endpackage
