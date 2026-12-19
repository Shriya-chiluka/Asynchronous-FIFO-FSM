`timescale 1ns/1ps

module tb_async_fifo;

    reg clkA = 0;
    reg clkB = 0;
    reg reset = 1;

    realtime halfA = 5.0;
    realtime halfB = 5.0;

    wire wr_en, rd_en;
    wire full, empty;
    wire [7:0] wr_data, rd_data;
    wire error;

    integer write_count = 0;
    integer read_count = 0;
    integer full_seen = 0;
    integer empty_seen = 0;

    // DUT
    async_fifo_fsm dut (
        .clkA(clkA),
        .clkB(clkB),
        .reset(reset),
        .wr_en(wr_en),
        .rd_en(rd_en),
        .full(full),
        .empty(empty),
        .wr_data(wr_data),
        .rd_data(rd_data),
        .error(error)
    );

    // Independent write clock
    always begin
        #(halfA);
        clkA = ~clkA;
    end

    // Independent read clock
    always begin
        #(halfB);
        clkB = ~clkB;
    end

    // Write monitoring
    always @(posedge clkA) begin

        if (reset) begin
            write_count = 0;
            full_seen = 0;
        end

        else begin

            if (wr_en && full)
                $display("ERROR: Write while FULL");

            if (wr_en)
                write_count = write_count + 1;

            if (full)
                full_seen = 1;

        end

    end

    // Read monitoring
    always @(posedge clkB) begin

        if (reset) begin
            read_count = 0;
            empty_seen = 0;
        end

        else begin

            if (rd_en && empty)
                $display("ERROR: Read while EMPTY");

            if (rd_en)
                read_count = read_count + 1;

            if (empty)
                empty_seen = 1;

        end

    end

    // Run one clock configuration
    task run_case;

        input realtime hA;
        input realtime hB;
        input integer case_number;

        begin

            halfA = hA;
            halfB = hB;

            reset = 1;

            #100;

            reset = 0;

            // Simulation duration
            #10000;

            $display("\n------------------------------");
            $display("CASE %0d RESULTS", case_number);
            $display("------------------------------");

            $display("Write clock period = %0.3f ns",
                     2.0*hA);

            $display("Read clock period = %0.3f ns",
                     2.0*hB);

            $display("Total writes = %0d", write_count);
            $display("Total reads  = %0d", read_count);

            $display("FULL observed  = %0d", full_seen);
            $display("EMPTY observed = %0d", empty_seen);

            $display("Data error = %0d", error);

            if (error == 0)
                $display("DATA VERIFICATION PASSED");

            else
                $display("DATA VERIFICATION FAILED");

            if (write_count >= read_count)
                $display("FIFO operation counts are valid");

            $display("------------------------------\n");

        end

    endtask

    // Main simulation
    initial begin

        $dumpfile("dump.vcd");
        $dumpvars(0, tb_async_fifo);

        // Initial reset
        #100;

        // CASE 1: 100 MHz / 100 MHz
        run_case(5.0, 5.0, 1);

        // CASE 2: 100 MHz / 75 MHz
        run_case(5.0, 6.666667, 2);

        // CASE 3: 75 MHz / 100 MHz
        run_case(6.666667, 5.0, 3);

        $display("ALL TEST CASES COMPLETED");

        $finish;

    end

endmodule
