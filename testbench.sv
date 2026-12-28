// ----------------------------------------------------
// 10. TESTBENCH — Duzeltilmis versiyon
// Degisiklikler:
//   - task check() ile pass/fail ayirimi
//   - R0 her cycle loglanıyor
//   - Branch/BL testi beklenen degerle karsilastiriliyor
//   - Halt instruksiyonu bekleniyor (kor 30-cycle degil)
//   - Zaman birimi $realtime ile okunabilir
// ----------------------------------------------------
module testbench;
    logic clk, rst;
    ege_arm_datapath dut (.clk(clk), .rst(rst));

    initial clk = 0;
    always #5 clk = ~clk;

    // Pass/fail karsilastirma gorevi
    task automatic check(
        input string        name,
        input logic signed [31:0] actual,
        input logic signed [31:0] expected
    );
        if (actual === expected)
            $display("  %-8s = %4d  GECTI", name, actual);
        else
            $display("  %-8s = %4d  KALDI  (beklenen %0d)", name, actual, expected);
    endtask

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, testbench);

        rst = 1;
        @(posedge clk); #1;
        rst = 0;

        // Halt instruksiyonu (0x83FFFFFF) gelene kadar bekle, max 60 cycle
        begin : wait_halt
            integer timeout;
            for (timeout = 0; timeout < 60; timeout = timeout + 1) begin
                @(posedge clk);
                if (dut.instr === 32'h83FFFFFF) disable wait_halt;
            end
        end
        repeat(2) @(posedge clk); // pipeline bosalt

        $display("\n=== SIMULASYON TAMAMLANDI ===");
        $display("Register kontrolleri:");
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
        check("R13",     $signed(dut.rf_inst.rf[13]),   1);
        check("R14",     $signed(dut.rf_inst.rf[14]),  18);
        check("R15",     $signed(dut.rf_inst.rf[15]),   2);
        check("RAM[10]", $signed(dut.dmem.ram[10]),    12);

        // Branch/BL testleri — dogru degerle karsilastir
        $display("  Branch   R11=%0d, beklenen 3:  %s",
            $signed(dut.rf_inst.rf[11]),
            dut.rf_inst.rf[11] === 32'd3   ? "GECTI" : "KALDI");
        $display("  BL       R12=%0d, beklenen -1: %s",
            $signed(dut.rf_inst.rf[12]),
            dut.rf_inst.rf[12] === 32'hFFFFFFFF ? "GECTI" : "KALDI");

        $finish;
    end

    // Her cycle: PC + instr + R0 R1 R2 R3 logla
    always @(posedge clk) begin
        if (!rst)
            $display("t=%0t ns | PC=%2d | INSTR=%h | R0=%0d R1=%0d R2=%0d R3=%0d",
                     $realtime,
                     dut.pc_out, dut.instr,
                     $signed(dut.rf_inst.rf[0]),
                     $signed(dut.rf_inst.rf[1]),
                     $signed(dut.rf_inst.rf[2]),
                     $signed(dut.rf_inst.rf[3]));
    end
endmodule
