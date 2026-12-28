// ==============================================================================
// EGE-ARM 32-BIT SINGLE-CYCLE MICROPROCESSOR
// Simulators: ModelSim, EDA Playground  |  Top module: testbench
// ==============================================================================
`timescale 1ns/1ps

// ----------------------------------------------------
// 1. FULL ADDER
// ----------------------------------------------------
module fulladder(
    input  logic a, b, cin,
    output logic s, cout
);
    assign s    = a ^ b ^ cin;
    assign cout = (a & b) | (b & cin) | (cin & a);
endmodule

// ----------------------------------------------------
// 2. 32-BIT RIPPLE CARRY ADDER
// ----------------------------------------------------
module NbitFulladder(
    input  logic [31:0] a, b,
    input  logic        cin,
    output logic [31:0] s,
    output logic        cout
);
    wire [32:0] c;
    assign c[0] = cin;
    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : adder_gen
            fulladder fa_inst (.a(a[i]),.b(b[i]),.cin(c[i]),.s(s[i]),.cout(c[i+1]));
        end
    endgenerate
    assign cout = c[32];
endmodule

// ----------------------------------------------------
// 3. REGISTER FILE
// ----------------------------------------------------
module register_file (
    input  logic        clk,
    input  logic        rst,
    input  logic        we3,
    input  logic [3:0]  a1, a2, a3,
    input  logic [31:0] wd3,
    output logic [31:0] rd1, rd2
);
    logic [31:0] rf [0:15];

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin : rst_loop
            integer k;
            for (k = 0; k < 16; k = k + 1)
                rf[k] <= 32'h00000000;
        end else begin
            if (we3) rf[a3] <= wd3;
        end
    end

    // Reads return the stored value; writes take effect on the clock edge.
    // Forwarding wd3 here would create a combinational loop when Rd == Ra or Rb.
    assign rd1 = rf[a1];
    assign rd2 = rf[a2];
endmodule

// ----------------------------------------------------
// 4. PROGRAM COUNTER
// ----------------------------------------------------
module pc_unit (
    input  logic        clk, rst,
    input  logic [31:0] pc_in,
    output logic [31:0] pc_out
);
    always_ff @(posedge clk or posedge rst) begin
        if (rst) pc_out <= 32'b0;
        else     pc_out <= pc_in;
    end
endmodule

// ----------------------------------------------------
// 5. INSTRUCTION MEMORY
// Instruction formats:
//   Register:   opcode[31:26] | Rd[25:22] | Ra[21:18] | 0[17] | Rb[16:13] | unused[12:0]
//   Immediate:  opcode[31:26] | Rd[25:22] | Ra[21:18] | 1[17] | imm17[16:0]
//   LDR/STR:    same as immediate, address = Ra + imm17
//               Rd is the destination for LDR and the data source for STR
//   Branch:     opcode[31:26] | imm26[25:0]
// ----------------------------------------------------
module instruction_memory (
    input  logic [31:0] a,
    output logic [31:0] rd
);
    logic [31:0] rom [0:63];

    initial begin
        integer k;
        for (k = 0; k < 64; k = k + 1) rom[k] = 32'h00000000;
        // ALU
        rom[0]  = 32'h1C42000C; // MOV R1, #12
        rom[1]  = 32'h1C82000A; // MOV R2, #10
        rom[2]  = 32'h00C44000; // ADD R3, R1, R2     -> 22
        rom[3]  = 32'h05044000; // SUB R4, R1, R2     -> 2
        rom[4]  = 32'h09444000; // AND R5, R1, R2     -> 8
        rom[5]  = 32'h0D844000; // ORR R6, R1, R2     -> 14
        rom[6]  = 32'h15C44000; // BIC R7, R1, R2     -> 4
        rom[7]  = 32'h1A044000; // RSB R8, R1, R2     -> -2
        rom[8]  = 32'h12444000; // EOR R9, R1, R2     -> 6
        // SHIFT/ROTATE
        rom[9]  = 32'h20048000; // LSL R0, R1, R4     -> 48
        rom[10] = 32'h26C48000; // LSR R11, R1, R4    -> 3
        rom[11] = 32'h2B208000; // ASR R12, R8, R4    -> -1
        rom[12] = 32'h2FD48000; // ROR R15, R5, R4    -> 2
        // MEMORY
        rom[13] = 32'h484A0000; // STR R1, [R2]       -> RAM[10]=12
        rom[14] = 32'h468A0000; // LDR R10, [R2]      -> R10=12
        // BRANCH
        rom[15] = 32'h80000001; // B  +1              -> skips rom[16]
        rom[16] = 32'h1EC20063; // MOV R11, #99     (SKIPPED)
        rom[17] = 32'h88000001; // BL +1              -> R14=18, skips rom[18]
        rom[18] = 32'h1F020063; // MOV R12, #99     (SKIPPED)
        // SAME SOURCE AND DESTINATION REGISTER
        rom[19] = 32'h1F420001; // MOV R13, #1        -> 1
        rom[20] = 32'h03744000; // ADD R13, R13, R2   -> 11
        rom[21] = 32'h4B4A0001; // STR R13, [R2, #1]  -> RAM[11]=11
        // SHIFT BY IMMEDIATE
        rom[22] = 32'h23760002; // LSL R13, R13, #2   -> 44
        rom[23] = 32'h4B4A0002; // STR R13, [R2, #2]  -> RAM[12]=44
        // 17-BIT IMMEDIATES (out of range for 13 bits)
        rom[24] = 32'h1F42C350; // MOV R13, #50000    -> 50000
        rom[25] = 32'h4B4A0003; // STR R13, [R2, #3]  -> RAM[13]=50000
        rom[26] = 32'h1F433CB0; // MOV R13, #-50000   -> -50000
        rom[27] = 32'h4B4BFFFF; // STR R13, [R2, #-1] -> RAM[9]=-50000
        // LOAD WITH OFFSET
        rom[28] = 32'h474A0001; // LDR R13, [R2, #1]  -> R13=11
        // HALT
        rom[29] = 32'h83FFFFFF; // B -1               -> infinite loop
    end

    assign rd = rom[a[5:0]];
endmodule

// ----------------------------------------------------
// 6. DATA MEMORY
// ----------------------------------------------------
module data_memory (
    input  logic        clk,
    input  logic        rst,
    input  logic        we,
    input  logic [31:0] a,
    input  logic [31:0] wd,
    output logic [31:0] rd
);
    logic [31:0] ram [0:63];

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin : rst_loop
            integer j;
            for (j = 0; j < 64; j = j + 1)
                ram[j] <= 32'h00000000;
        end else begin
            if (we) ram[a[5:0]] <= wd;
        end
    end

    assign rd = ram[a[5:0]];
endmodule

// ----------------------------------------------------
// 7. ALU
// ----------------------------------------------------
module EgeARM_ALU (
    input  logic [31:0] a, b,
    input  logic [3:0]  alucontrol,
    output logic [31:0] result,
    output logic        Z
);
    logic [31:0] adder_a, adder_b, sum;
    logic        adder_cin, carry_out;
    logic [4:0]  shamt;

    assign shamt = b[4:0];

    always_comb begin
        case (alucontrol)
            4'b0110: begin adder_a = b;  adder_b = ~a; adder_cin = 1'b1; end // RSB
            4'b0001: begin adder_a = a;  adder_b = ~b; adder_cin = 1'b1; end // SUB
            default: begin adder_a = a;  adder_b = b;  adder_cin = 1'b0; end // ADD
        endcase
    end

    NbitFulladder AddOrSub (.a(adder_a),.b(adder_b),.cin(adder_cin),.s(sum),.cout(carry_out));

    always_comb begin
        case (alucontrol)
            4'b0000: result = sum;
            4'b0001: result = sum;
            4'b0010: result = a & b;
            4'b0011: result = a | b;
            4'b0100: result = a ^ b;
            4'b0101: result = a & ~b;
            4'b0110: result = sum;
            4'b0111: result = b;
            4'b1000: result = a << shamt;
            4'b1001: result = a >> shamt;
            4'b1010: result = $signed(a) >>> shamt;
            // ROR: shamt == 0 is handled separately to avoid a shift by 32
            4'b1011: result = (shamt == 5'b0) ? a :
                              (a >> shamt) | (a << (32 - {27'b0, shamt}));
            default: result = 32'bx;
        endcase
    end

    assign Z = (result == 32'b0);
endmodule

// ----------------------------------------------------
// 8. CONTROL UNIT
// ----------------------------------------------------
module ege_control_unit (
    input  logic [5:0] opcode,
    input  logic       imm_bit,
    output logic       RegWrite, MemToReg, MemWrite, Branch, BL, ALUSrc,
    output logic [3:0] alu_control
);
    always_comb begin
        RegWrite = 0; MemToReg = 0; MemWrite = 0;
        Branch   = 0; BL       = 0; ALUSrc   = 0;
        alu_control = 4'b0000;
        case (opcode[5:4])
            2'b00: begin
                RegWrite         = 1'b1;
                ALUSrc           = imm_bit;       // 1: imm17, 0: Rb
                alu_control      = opcode[3:0];
            end
            2'b01: begin
                ALUSrc = 1'b1; alu_control = 4'b0000;
                if      (opcode == 6'b010001) begin RegWrite = 1'b1; MemToReg = 1'b1; end
                else if (opcode == 6'b010010) MemWrite = 1'b1;
            end
            2'b10: begin
                Branch = 1'b1;
                if (opcode == 6'b100010) begin BL = 1'b1; RegWrite = 1'b1; end
            end
            default: ;
        endcase
    end
endmodule

// ----------------------------------------------------
// 9. TOP-LEVEL DATAPATH
// ----------------------------------------------------
module ege_arm_datapath (
    input logic clk, rst
);
    logic [31:0] pc_out, pc_next, pc_plus_1, branch_target, instr;
    logic        RegWrite, MemToReg, MemWrite, Branch, BL, ALUSrc, Zero;
    logic [3:0]  alu_ctrl_wire;
    logic [3:0]  write_reg_addr, rb_addr;
    logic [31:0] result_mux_out, srcA, srcB, alu_srcB_mux;
    logic [31:0] alu_result, read_data, imm_ext_m, imm_ext_b;

    assign pc_plus_1     = pc_out + 32'd1;
    assign imm_ext_m     = {{15{instr[16]}}, instr[16:0]};
    assign imm_ext_b     = {{6{instr[25]}},  instr[25:0]};
    assign branch_target = pc_plus_1 + imm_ext_b;
    assign pc_next       = Branch ? branch_target : pc_plus_1;
    assign write_reg_addr = BL ? 4'd14 : instr[25:22];
    assign rb_addr       = MemWrite ? instr[25:22] : instr[16:13]; // STR reads its data from Rd
    assign alu_srcB_mux  = ALUSrc ? imm_ext_m : srcB;

    always_comb begin
        if      (BL)       result_mux_out = pc_plus_1;
        else if (MemToReg) result_mux_out = read_data;
        else               result_mux_out = alu_result;
    end

    pc_unit pc_inst (
        .clk(clk), .rst(rst),
        .pc_in(pc_next), .pc_out(pc_out)
    );
    instruction_memory imem (
        .a(pc_out), .rd(instr)
    );
    ege_control_unit cu (
        .opcode(instr[31:26]), .imm_bit(instr[17]),
        .RegWrite(RegWrite), .MemToReg(MemToReg), .MemWrite(MemWrite),
        .Branch(Branch), .BL(BL), .ALUSrc(ALUSrc), .alu_control(alu_ctrl_wire)
    );
    register_file rf_inst (
        .clk(clk), .rst(rst), .we3(RegWrite),
        .a1(instr[21:18]), .a2(rb_addr),
        .a3(write_reg_addr), .wd3(result_mux_out),
        .rd1(srcA), .rd2(srcB)
    );
    EgeARM_ALU alu_inst (
        .a(srcA), .b(alu_srcB_mux),
        .alucontrol(alu_ctrl_wire), .result(alu_result), .Z(Zero)
    );
    data_memory dmem (
        .clk(clk), .rst(rst), .we(MemWrite),
        .a(alu_result), .wd(srcB), .rd(read_data)
    );
endmodule