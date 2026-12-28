# EGE-ARM

A 32-bit single-cycle processor written in SystemVerilog, with its own ARM-inspired instruction set. Every instruction completes in one clock cycle, and a self-checking testbench verifies the design by running a program on it.

## Features

- 16 instructions: 12 data processing, 2 memory, 2 branch
- 16 general-purpose 32-bit registers (R0-R15)
- Register or 17-bit signed immediate as the second operand of every data processing instruction
- 32-bit ripple-carry adder built from full adders and shared by ADD, SUB and RSB
- Separate instruction and data memories, 64 words each

The instruction encoding is custom, so the processor does not run standard ARM binaries.

## Datapath

![EGE-ARM single-cycle datapath](docs/datapath.svg)

## Instruction formats

**Data processing, register operand**

| 31:26 | 25:22 | 21:18 | 17 | 16:13 | 12:0 |
|---|---|---|---|---|---|
| opcode | Rd | Ra | 0 | Rb | unused |

**Data processing, immediate operand, and LDR/STR**

| 31:26 | 25:22 | 21:18 | 17 | 16:0 |
|---|---|---|---|---|
| opcode | Rd | Ra | 1 | imm17 (signed) |

**Branch**

| 31:26 | 25:0 |
|---|---|
| opcode | imm26 (signed) |

Bit 17 (`imm_bit`) selects the second operand. The lower four opcode bits of a data processing instruction drive `alu_control` directly.

| Assembly | Machine code | Fields |
|---|---|---|
| `ADD R3, R1, R2` | `00C44000` | opcode=000000, Rd=3, Ra=1, imm_bit=0, Rb=2 |
| `MOV R1, #12` | `1C42000C` | opcode=000111, Rd=1, Ra=0, imm_bit=1, imm17=12 |
| `STR R1, [R2]` | `484A0000` | opcode=010010, Rd=1, Ra=2, imm_bit=1, imm17=0 |

## Instruction set

`Op2` is either `Rb` or `#imm17`.

| Instruction | Opcode | Operation |
|---|---|---|
| `ADD Rd, Ra, Op2` | 000000 | Rd = Ra + Op2 |
| `SUB Rd, Ra, Op2` | 000001 | Rd = Ra - Op2 |
| `AND Rd, Ra, Op2` | 000010 | Rd = Ra & Op2 |
| `ORR Rd, Ra, Op2` | 000011 | Rd = Ra \| Op2 |
| `EOR Rd, Ra, Op2` | 000100 | Rd = Ra ^ Op2 |
| `BIC Rd, Ra, Op2` | 000101 | Rd = Ra & ~Op2 |
| `RSB Rd, Ra, Op2` | 000110 | Rd = Op2 - Ra |
| `MOV Rd, Op2` | 000111 | Rd = Op2 |
| `LSL Rd, Ra, Op2` | 001000 | Rd = Ra << Op2[4:0] |
| `LSR Rd, Ra, Op2` | 001001 | Rd = Ra >> Op2[4:0] |
| `ASR Rd, Ra, Op2` | 001010 | Rd = Ra >>> Op2[4:0] (sign-preserving) |
| `ROR Rd, Ra, Op2` | 001011 | Rd = Ra rotated right by Op2[4:0] |
| `LDR Rd, [Ra, #imm17]` | 010001 | Rd = MEM[Ra + imm17] |
| `STR Rd, [Ra, #imm17]` | 010010 | MEM[Ra + imm17] = Rd |
| `B #imm26` | 100000 | PC = PC + 1 + imm26 |
| `BL #imm26` | 100010 | R14 = PC + 1, then PC = PC + 1 + imm26 |

## Control signals

| Type | RegWrite | MemToReg | MemWrite | Branch | BL | ALUSrc | alu_control |
|---|---|---|---|---|---|---|---|
| Data processing | 1 | 0 | 0 | 0 | 0 | imm_bit | opcode[3:0] |
| LDR | 1 | 1 | 0 | 0 | 0 | 1 | 0000 (ADD) |
| STR | 0 | 0 | 1 | 0 | 0 | 1 | 0000 (ADD) |
| B | 0 | 0 | 0 | 1 | 0 | 0 | not used |
| BL | 1 | 0 | 0 | 1 | 1 | 0 | not used |

## Design notes

- **Immediate bit placement.** An immediate operand makes the Rb field unnecessary. Placing `imm_bit` just above Rb lets the immediate reuse those four bits, which gives 17 bits and a range of -65536 to 65535.
- **STR data source.** As in ARM, STR reads its data from the Rd field, because the immediate occupies the Rb bits. `MemWrite` selects the register address, so no extra control signal is needed.
- **No register file forwarding.** Reads return the stored value and writes take effect on the clock edge. Forwarding the write data to the read ports of a single-cycle design would create a combinational loop in instructions such as `ADD R13, R13, R2`.
- **Word addressing.** The PC and data addresses count 32-bit words, so the PC advances by 1.
- **Branches are unconditional.** The ALU produces a Zero output, but no instruction uses it.
- **R15 is a general-purpose register.** The PC is separate and is not visible through the register file.

## Running the simulation

**Icarus Verilog 12**

```bash
iverilog -g2012 -s testbench -o ege_arm.vvp ege_arm.sv testbench.sv
vvp ege_arm.vvp
```

Icarus prints `sorry: constant selects in always_* processes` while compiling. This message is harmless.

**ModelSim / Questa**

```bash
vlib work
vlog -sv ege_arm.sv testbench.sv
vsim -c testbench -do "run -all; quit -f"
```

**EDA Playground**

Paste `ege_arm.sv` into the design pane and `testbench.sv` into the testbench pane, then select a SystemVerilog simulator and run.

## Verification

The program in instruction memory uses all 16 instructions and ends in an infinite loop that acts as HALT. The testbench then compares all registers and the written memory locations with their expected values:

```
=== SIMULATION FINISHED ===
Register checks:
  R0       =     48  PASS
  R1       =     12  PASS
  R2       =     10  PASS
  R3       =     22  PASS
  R4       =      2  PASS
  R5       =      8  PASS
  R6       =     14  PASS
  R7       =      4  PASS
  R8       =     -2  PASS
  R9       =      6  PASS
  R10      =     12  PASS
  R11      =      3  PASS
  R12      =     -1  PASS
  R13      =     11  PASS
  R14      =     18  PASS
  R15      =      2  PASS
  RAM[9]   = -50000  PASS
  RAM[10]  =     12  PASS
  RAM[11]  =     11  PASS
  RAM[12]  =     44  PASS
  RAM[13]  =  50000  PASS
  Branch   R11=3, expected 3:  PASS
  BL       R12=-1, expected -1: PASS
```

The run also writes `dump.vcd`, which can be opened in a waveform viewer such as GTKWave.

## Files

| File | Contents |
|---|---|
| `ege_arm.sv` | Processor modules and the test program |
| `testbench.sv` | Self-checking testbench |
| `docs/datapath.svg` | Datapath diagram |
