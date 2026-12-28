// ----------------------------------------------------
// TESTBENCH
// Runs the program in instruction memory until HALT (at most 60 cycles),
// then compares register and RAM contents with the expected values.
// ----------------------------------------------------
module testbench;
    logic clk, rst;
    ege_arm_datapath dut (.clk(clk), .rst(rst));

    initial clk = 0;
    always #5 clk = ~clk;

    // Compares a value with its expected result
    task automatic check(
        input string        name,
        input logic signed [31:0] actual,
        input logic signed [31:0] expected
    );
        if (actual === expected)
            $display("  %-8s = %6d  PASS", name, actual);
        else
            $display("  %-8s = %6d  FAIL  (expected %0d)", name, actual, expected);
    endtask

    initial begin
        $timeformat(-9, 0, " ns", 0);
        $dumpfile("dump.vcd");
        $dumpvars(0, testbench);

        rst = 1;
        @(posedge clk); #1;
        rst = 0;

        // Wait for the HALT instruction (0x83FFFFFF), at most 60 cycles
        begin : wait_halt
            integer timeout;
            for (timeout = 0; timeout < 60; timeout = timeout + 1) begin
                @(posedge clk);
                if (dut.instr === 32'h83FFFFFF) disable wait_halt;
            end
        end
        repeat(2) @(posedge clk);

        $display("\n=== SIMULATION FINISHED ===");
        $display("Register checks:");
        check("R0",      $signed(dut.rf_inst.rf[0]),   48);
        check("R1",      $signed(dut.rf_inst.rf[1]),   12);
        check("R2",      $signed(dut.rf_inst.rf[2]),   10);
        check("R3",      $signed(dut.rf_inst.rf[3]),   22);
        check("R4",      $signed(dut.rf_inst.rf[4]),    2);
        check("R5",      $signed(dut.rf_inst.rf[5]),    8);
        check("R6",      $signed(dut.rf_inst.rf[6]),   14);
        check("R7",      $signed(dut.rf_inst.rf[7]),    4);
        check("R8",      $signed(dut.rf_inst.rf[8]),   -2);
        check("R9",      $signed(dut.rf_inst.rf[9]),    6);
        check("R10",     $signed(dut.rf_inst.rf[10]),  12);
        check("R11",     $signed(dut.rf_inst.rf[11]),   3);
        check("R12",     $signed(dut.rf_inst.rf[12]),  -1);
        check("R13",     $signed(dut.rf_inst.rf[13]),  11);
        check("R14",     $signed(dut.rf_inst.rf[14]),  18);
        check("R15",     $signed(dut.rf_inst.rf[15]),   2);
        check("RAM[9]",  $signed(dut.dmem.ram[9]),  -50000);
        check("RAM[10]", $signed(dut.dmem.ram[10]),    12);
        check("RAM[11]", $signed(dut.dmem.ram[11]),    11);
        check("RAM[12]", $signed(dut.dmem.ram[12]),    44);
        check("RAM[13]", $signed(dut.dmem.ram[13]), 50000);

        // Branch/BL checks: skipped MOVs must not have written 99
        $display("  Branch   R11=%0d, expected 3:  %s",
            $signed(dut.rf_inst.rf[11]),
            dut.rf_inst.rf[11] === 32'd3   ? "PASS" : "FAIL");
        $display("  BL       R12=%0d, expected -1: %s",
            $signed(dut.rf_inst.rf[12]),
            dut.rf_inst.rf[12] === 32'hFFFFFFFF ? "PASS" : "FAIL");

        $finish;
    end

    // Log PC, instruction and R0-R3 every cycle
    always @(posedge clk) begin
        if (!rst)
            $display("t=%0t | PC=%2d | INSTR=%h | R0=%0d R1=%0d R2=%0d R3=%0d",
                     $realtime,
                     dut.pc_out, dut.instr,
                     $signed(dut.rf_inst.rf[0]),
                     $signed(dut.rf_inst.rf[1]),
                     $signed(dut.rf_inst.rf[2]),
                     $signed(dut.rf_inst.rf[3]));
    end
endmodule
