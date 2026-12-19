module async_fifo_fsm (
    input wire clkA,
    input wire clkB,
    input wire reset,

    output wire wr_en,
    output wire rd_en,
    output wire full,
    output wire empty,

    output reg [7:0] wr_data,
    output reg [7:0] rd_data,

    output reg error
);

    // FIFO specifications
    parameter DATA_WIDTH = 8;
    parameter ADDR_WIDTH = 6;
    parameter DEPTH = 64;

    // FIFO memory
    reg [7:0] mem [0:63];

    // Binary and Gray pointers
    reg [6:0] wr_bin;
    reg [6:0] rd_bin;

    reg [6:0] wr_gray;
    reg [6:0] rd_gray;

    // Synchronizer registers
    (* ASYNC_REG = "TRUE" *)
    reg [6:0] rd_gray_sync1, rd_gray_sync2;

    (* ASYNC_REG = "TRUE" *)
    reg [6:0] wr_gray_sync1, wr_gray_sync2;

    // FSM states
    localparam W_IDLE  = 1'b0;
    localparam W_WRITE = 1'b1;

    localparam R_IDLE = 1'b0;
    localparam R_READ = 1'b1;

    reg w_state;
    reg r_state;

    // Expected read sequence
    reg [7:0] expected_data;

    // Address extraction
    wire [5:0] wr_addr;
    wire [5:0] rd_addr;

    assign wr_addr = wr_bin[5:0];
    assign rd_addr = rd_bin[5:0];

    // Gray code conversion
    always @(*) begin
        wr_gray = (wr_bin >> 1) ^ wr_bin;
        rd_gray = (rd_bin >> 1) ^ rd_bin;
    end

    // FIFO FULL and EMPTY detection
    assign full =
        (wr_gray ==
        {~rd_gray_sync2[6:5],
          rd_gray_sync2[4:0]});

    assign empty = (rd_gray == wr_gray_sync2);

    // Independent FSM outputs
    assign wr_en = (w_state == W_WRITE) && !full;
    assign rd_en = (r_state == R_READ) && !empty;

    // =================================
    // WRITE CLOCK DOMAIN
    // =================================

    // Synchronize read pointer into clkA domain
    always @(posedge clkA or posedge reset) begin

        if (reset) begin
            rd_gray_sync1 <= 0;
            rd_gray_sync2 <= 0;
        end

        else begin
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;
        end

    end

    // WRITE FSM and FIFO write operation
    always @(posedge clkA or posedge reset) begin

        if (reset) begin
            w_state <= W_IDLE;
            wr_bin <= 0;
            wr_data <= 0;
        end

        else begin

            case (w_state)

                W_IDLE: begin
                    w_state <= W_WRITE;
                end

                W_WRITE: begin

                    if (!full) begin

                        // Write data into FIFO
                        mem[wr_addr] <= wr_data;

                        // Increment write pointer
                        wr_bin <= wr_bin + 1'b1;

                        // Repeat 00, 01, 02, 03
                        if (wr_data == 8'h03)
                            wr_data <= 8'h00;
                        else
                            wr_data <= wr_data + 1'b1;

                    end

                end

                default: w_state <= W_IDLE;

            endcase

        end

    end

    // =================================
    // READ CLOCK DOMAIN
    // =================================

    // Synchronize write pointer into clkB domain
    always @(posedge clkB or posedge reset) begin

        if (reset) begin
            wr_gray_sync1 <= 0;
            wr_gray_sync2 <= 0;
        end

        else begin
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
        end

    end

    // READ FSM and FIFO read operation
    always @(posedge clkB or posedge reset) begin

        if (reset) begin
            r_state <= R_IDLE;
            rd_bin <= 0;
            rd_data <= 0;
            expected_data <= 0;
            error <= 0;
        end

        else begin

            case (r_state)

                R_IDLE: begin
                    r_state <= R_READ;
                end

                R_READ: begin

                    if (!empty) begin

                        // Capture FIFO output
                        rd_data <= mem[rd_addr];

                        // Verify received data
                        if (mem[rd_addr] !== expected_data)
                            error <= 1'b1;

                        // Update expected sequence
                        if (expected_data == 8'h03)
                            expected_data <= 8'h00;
                        else
                            expected_data <= expected_data + 1'b1;

                        // Increment read pointer
                        rd_bin <= rd_bin + 1'b1;

                    end

                end

                default: r_state <= R_IDLE;

            endcase

        end

    end

endmodule
