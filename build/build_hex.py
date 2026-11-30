#!/usr/bin/env python3
"""
8051 Assembler & Intel HEX Generator for stopwatch_8051.asm
Assembles the AT89S52 Stopwatch (SS.cc) source code into a verified Intel HEX file
and generates an instruction listing (.lst) for the project report.
"""
import os

# 8051 Special Function Registers (SFR) & Bit Addresses used in stopwatch_8051.asm
SYMBOLS = {
    # Ports
    "P2": 0xA0, "SEG_PORT": 0xA0,
    "P3": 0xB0, "SCAN_PORT": 0xB0,
    # System SFRs
    "SP": 0x81, "DPL": 0x82, "DPH": 0x83,
    "TCON": 0x88, "TMOD": 0x89, "TL0": 0x8A, "TH0": 0x8C,
    "IE": 0xA8, "PSW": 0xD0, "ACC": 0xE0, "B": 0xF0,
    # Bit Addresses
    "BTN_START": 0xB0,   # P3.0
    "BTN_STOP":  0xB1,   # P3.1
    "BTN_RESET": 0xB2,   # P3.2
    "SCAN_LED1": 0xB4,   # P3.4
    "SCAN_LED2": 0xB5,   # P3.5
    "SCAN_LED3": 0xB6,   # P3.6
    "SCAN_LED4": 0xB7,   # P3.7
    "TR0":       0x8C,   # TCON.4
    "TF0":       0x8D,   # TCON.5
    "ET0":       0xA9,   # IE.1
    "EA":        0xAF,   # IE.7
    "RUN_FLAG":  0x00,   # Bit 20H.0
    # Internal RAM variables
    "CENTI_SEC": 0x30,
    "SECOND":    0x31,
    "TICK_2M5":  0x32,
    "SCAN_IDX":  0x33,
    "LED1_BUF":  0x34,
    "LED2_BUF":  0x35,
    "LED3_BUF":  0x36,
    "LED4_BUF":  0x37,
    # Constants
    "T0_RELOAD_H": 0xF6,
    "T0_RELOAD_L": 0x43,
}


def build_program():
    mem = {}
    labels = {}
    listing = []

    def emit(pc, bytes_list, asm_text):
        for i, b in enumerate(bytes_list):
            mem[pc + i] = b & 0xFF
        listing.append((pc, bytes_list, asm_text))
        return pc + len(bytes_list)

    # Pass 1 & 2 via two-pass builder
    for pass_num in (1, 2):
        pc = 0x0000
        mem.clear()
        listing.clear()

        def lbl(name, addr=None):
            labels[name] = pc if addr is None else addr

        def rel(target_name, next_pc):
            target = labels.get(target_name, next_pc)
            offset = target - next_pc
            assert -128 <= offset <= 127, f"Relative jump out of range to {target_name}: {offset}"
            return offset & 0xFF

        def addr16(target_name):
            target = labels.get(target_name, 0)
            return [(target >> 8) & 0xFF, target & 0xFF]

        def acall_bytes(target_name, next_pc):
            target = labels.get(target_name, 0)
            opcode = ((target >> 8) & 0x07) << 5 | 0x11
            return [opcode, target & 0xFF]

        # ORG 0000H
        pc = 0x0000
        pc = emit(pc, [0x02] + addr16("MAIN_INIT"), "LJMP MAIN_INIT")

        # ORG 000BH
        pc = 0x000B
        pc = emit(pc, [0x02] + addr16("TIMER0_ISR"), "LJMP TIMER0_ISR")

        # ORG 0030H - MAIN_INIT
        pc = 0x0030
        lbl("MAIN_INIT")
        pc = emit(pc, [0x75, SYMBOLS["SP"], 0x5F], "MOV SP, #5FH")
        pc = emit(pc, [0x75, SYMBOLS["SEG_PORT"], 0xFF], "MOV SEG_PORT, #0FFH")
        pc = emit(pc, [0x75, SYMBOLS["SCAN_PORT"], 0xFF], "MOV SCAN_PORT, #0FFH")

        pc = emit(pc, [0xC2, SYMBOLS["RUN_FLAG"]], "CLR RUN_FLAG")
        pc = emit(pc, [0x75, SYMBOLS["CENTI_SEC"], 0x00], "MOV CENTI_SEC, #00H")
        pc = emit(pc, [0x75, SYMBOLS["SECOND"], 0x00], "MOV SECOND, #00H")
        pc = emit(pc, [0x75, SYMBOLS["TICK_2M5"], 0x00], "MOV TICK_2M5, #00H")
        pc = emit(pc, [0x75, SYMBOLS["SCAN_IDX"], 0x00], "MOV SCAN_IDX, #00H")

        pc = emit(pc, [0x75, SYMBOLS["LED1_BUF"], 0x00], "MOV LED1_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED2_BUF"], 0x00], "MOV LED2_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED3_BUF"], 0x00], "MOV LED3_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED4_BUF"], 0x00], "MOV LED4_BUF, #00H")

        pc = emit(pc, [0x75, SYMBOLS["TMOD"], 0x01], "MOV TMOD, #01H")
        pc = emit(pc, [0x75, SYMBOLS["TH0"], SYMBOLS["T0_RELOAD_H"]], "MOV TH0, #T0_RELOAD_H")
        pc = emit(pc, [0x75, SYMBOLS["TL0"], SYMBOLS["T0_RELOAD_L"]], "MOV TL0, #T0_RELOAD_L")
        pc = emit(pc, [0xC2, SYMBOLS["TF0"]], "CLR TF0")

        pc = emit(pc, [0xD2, SYMBOLS["ET0"]], "SETB ET0")
        pc = emit(pc, [0xD2, SYMBOLS["EA"]], "SETB EA")
        pc = emit(pc, [0xD2, SYMBOLS["TR0"]], "SETB TR0")

        # MAIN_LOOP
        lbl("MAIN_LOOP")
        pc = emit(pc, [0x20, SYMBOLS["BTN_START"], rel("CHECK_STOP", pc + 3)], "JB BTN_START, CHECK_STOP")
        pc = emit(pc, acall_bytes("DELAY_20MS", pc + 2), "ACALL DELAY_20MS")
        pc = emit(pc, [0x20, SYMBOLS["BTN_START"], rel("CHECK_STOP", pc + 3)], "JB BTN_START, CHECK_STOP")
        pc = emit(pc, [0xD2, SYMBOLS["RUN_FLAG"]], "SETB RUN_FLAG")
        lbl("WAIT_REL_START")
        pc = emit(pc, [0x30, SYMBOLS["BTN_START"], rel("WAIT_REL_START", pc + 3)], "JNB BTN_START, WAIT_REL_START")
        pc = emit(pc, acall_bytes("DELAY_20MS", pc + 2), "ACALL DELAY_20MS")

        # CHECK_STOP
        lbl("CHECK_STOP")
        pc = emit(pc, [0x20, SYMBOLS["BTN_STOP"], rel("CHECK_RESET", pc + 3)], "JB BTN_STOP, CHECK_RESET")
        pc = emit(pc, acall_bytes("DELAY_20MS", pc + 2), "ACALL DELAY_20MS")
        pc = emit(pc, [0x20, SYMBOLS["BTN_STOP"], rel("CHECK_RESET", pc + 3)], "JB BTN_STOP, CHECK_RESET")
        pc = emit(pc, [0xC2, SYMBOLS["RUN_FLAG"]], "CLR RUN_FLAG")
        lbl("WAIT_REL_STOP")
        pc = emit(pc, [0x30, SYMBOLS["BTN_STOP"], rel("WAIT_REL_STOP", pc + 3)], "JNB BTN_STOP, WAIT_REL_STOP")
        pc = emit(pc, acall_bytes("DELAY_20MS", pc + 2), "ACALL DELAY_20MS")

        # CHECK_RESET
        lbl("CHECK_RESET")
        pc = emit(pc, [0x20, SYMBOLS["BTN_RESET"], rel("MAIN_LOOP", pc + 3)], "JB BTN_RESET, MAIN_LOOP")
        pc = emit(pc, acall_bytes("DELAY_20MS", pc + 2), "ACALL DELAY_20MS")
        pc = emit(pc, [0x20, SYMBOLS["BTN_RESET"], rel("MAIN_LOOP", pc + 3)], "JB BTN_RESET, MAIN_LOOP")

        pc = emit(pc, [0xC2, SYMBOLS["RUN_FLAG"]], "CLR RUN_FLAG")
        pc = emit(pc, [0xC2, SYMBOLS["EA"]], "CLR EA")
        pc = emit(pc, [0x75, SYMBOLS["TICK_2M5"], 0x00], "MOV TICK_2M5, #00H")
        pc = emit(pc, [0x75, SYMBOLS["CENTI_SEC"], 0x00], "MOV CENTI_SEC, #00H")
        pc = emit(pc, [0x75, SYMBOLS["SECOND"], 0x00], "MOV SECOND, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED1_BUF"], 0x00], "MOV LED1_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED2_BUF"], 0x00], "MOV LED2_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED3_BUF"], 0x00], "MOV LED3_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED4_BUF"], 0x00], "MOV LED4_BUF, #00H")
        pc = emit(pc, [0xD2, SYMBOLS["EA"]], "SETB EA")

        lbl("WAIT_REL_RESET")
        pc = emit(pc, [0x30, SYMBOLS["BTN_RESET"], rel("WAIT_REL_RESET", pc + 3)], "JNB BTN_RESET, WAIT_REL_RESET")
        pc = emit(pc, acall_bytes("DELAY_20MS", pc + 2), "ACALL DELAY_20MS")
        pc = emit(pc, [0x80, rel("MAIN_LOOP", pc + 2)], "SJMP MAIN_LOOP")

        # TIMER0_ISR
        lbl("TIMER0_ISR")
        pc = emit(pc, [0xC2, SYMBOLS["TR0"]], "CLR TR0")
        pc = emit(pc, [0x75, SYMBOLS["TH0"], SYMBOLS["T0_RELOAD_H"]], "MOV TH0, #T0_RELOAD_H")
        pc = emit(pc, [0x75, SYMBOLS["TL0"], SYMBOLS["T0_RELOAD_L"]], "MOV TL0, #T0_RELOAD_L")
        pc = emit(pc, [0xD2, SYMBOLS["TR0"]], "SETB TR0")

        pc = emit(pc, [0xC0, SYMBOLS["ACC"]], "PUSH ACC")
        pc = emit(pc, [0xC0, SYMBOLS["PSW"]], "PUSH PSW")
        pc = emit(pc, [0xC0, SYMBOLS["B"]], "PUSH B")
        pc = emit(pc, [0xC0, SYMBOLS["DPL"]], "PUSH DPL")
        pc = emit(pc, [0xC0, SYMBOLS["DPH"]], "PUSH DPH")

        pc = emit(pc, [0x43, SYMBOLS["SCAN_PORT"], 0xF0], "ORL SCAN_PORT, #0F0H")
        pc = emit(pc, [0x90] + addr16("SEG_TABLE"), "MOV DPTR, #SEG_TABLE")

        pc = emit(pc, [0xE5, SYMBOLS["SCAN_IDX"]], "MOV A, SCAN_IDX")
        pc = emit(pc, [0x60, rel("SCAN_DIGIT_1", pc + 2)], "JZ SCAN_DIGIT_1")
        pc = emit(pc, [0x14], "DEC A")
        pc = emit(pc, [0x60, rel("SCAN_DIGIT_2", pc + 2)], "JZ SCAN_DIGIT_2")
        pc = emit(pc, [0x14], "DEC A")
        pc = emit(pc, [0x60, rel("SCAN_DIGIT_3", pc + 2)], "JZ SCAN_DIGIT_3")
        pc = emit(pc, [0x80, rel("SCAN_DIGIT_4", pc + 2)], "SJMP SCAN_DIGIT_4")

        lbl("SCAN_DIGIT_1")
        pc = emit(pc, [0xE5, SYMBOLS["LED1_BUF"]], "MOV A, LED1_BUF")
        pc = emit(pc, [0x93], "MOVC A, @A+DPTR")
        pc = emit(pc, [0xF5, SYMBOLS["SEG_PORT"]], "MOV SEG_PORT, A")
        pc = emit(pc, [0xC2, SYMBOLS["SCAN_LED1"]], "CLR SCAN_LED1")
        pc = emit(pc, [0x75, SYMBOLS["SCAN_IDX"], 0x01], "MOV SCAN_IDX, #01H")
        pc = emit(pc, [0x80, rel("CHECK_10MS_TICK", pc + 2)], "SJMP CHECK_10MS_TICK")

        lbl("SCAN_DIGIT_2")
        pc = emit(pc, [0xE5, SYMBOLS["LED2_BUF"]], "MOV A, LED2_BUF")
        pc = emit(pc, [0x93], "MOVC A, @A+DPTR")
        pc = emit(pc, [0x54, 0x7F], "ANL A, #7FH")
        pc = emit(pc, [0xF5, SYMBOLS["SEG_PORT"]], "MOV SEG_PORT, A")
        pc = emit(pc, [0xC2, SYMBOLS["SCAN_LED2"]], "CLR SCAN_LED2")
        pc = emit(pc, [0x75, SYMBOLS["SCAN_IDX"], 0x02], "MOV SCAN_IDX, #02H")
        pc = emit(pc, [0x80, rel("CHECK_10MS_TICK", pc + 2)], "SJMP CHECK_10MS_TICK")

        lbl("SCAN_DIGIT_3")
        pc = emit(pc, [0xE5, SYMBOLS["LED3_BUF"]], "MOV A, LED3_BUF")
        pc = emit(pc, [0x93], "MOVC A, @A+DPTR")
        pc = emit(pc, [0xF5, SYMBOLS["SEG_PORT"]], "MOV SEG_PORT, A")
        pc = emit(pc, [0xC2, SYMBOLS["SCAN_LED3"]], "CLR SCAN_LED3")
        pc = emit(pc, [0x75, SYMBOLS["SCAN_IDX"], 0x03], "MOV SCAN_IDX, #03H")
        pc = emit(pc, [0x80, rel("CHECK_10MS_TICK", pc + 2)], "SJMP CHECK_10MS_TICK")

        lbl("SCAN_DIGIT_4")
        pc = emit(pc, [0xE5, SYMBOLS["LED4_BUF"]], "MOV A, LED4_BUF")
        pc = emit(pc, [0x93], "MOVC A, @A+DPTR")
        pc = emit(pc, [0xF5, SYMBOLS["SEG_PORT"]], "MOV SEG_PORT, A")
        pc = emit(pc, [0xC2, SYMBOLS["SCAN_LED4"]], "CLR SCAN_LED4")
        pc = emit(pc, [0x75, SYMBOLS["SCAN_IDX"], 0x00], "MOV SCAN_IDX, #00H")

        lbl("CHECK_10MS_TICK")
        pc = emit(pc, [0x30, SYMBOLS["RUN_FLAG"], rel("ISR_EXIT", pc + 3)], "JNB RUN_FLAG, ISR_EXIT")
        pc = emit(pc, [0x05, SYMBOLS["TICK_2M5"]], "INC TICK_2M5")
        pc = emit(pc, [0xE5, SYMBOLS["TICK_2M5"]], "MOV A, TICK_2M5")
        pc = emit(pc, [0xB4, 0x04, rel("ISR_EXIT", pc + 3)], "CJNE A, #04H, ISR_EXIT")
        pc = emit(pc, [0x75, SYMBOLS["TICK_2M5"], 0x00], "MOV TICK_2M5, #00H")

        pc = emit(pc, [0x05, SYMBOLS["CENTI_SEC"]], "INC CENTI_SEC")
        pc = emit(pc, [0xE5, SYMBOLS["CENTI_SEC"]], "MOV A, CENTI_SEC")
        pc = emit(pc, [0xB4, 100, rel("UPDATE_CENTI_BUF", pc + 3)], "CJNE A, #100, UPDATE_CENTI_BUF")

        pc = emit(pc, [0x75, SYMBOLS["CENTI_SEC"], 0x00], "MOV CENTI_SEC, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED3_BUF"], 0x00], "MOV LED3_BUF, #00H")
        pc = emit(pc, [0x75, SYMBOLS["LED4_BUF"], 0x00], "MOV LED4_BUF, #00H")

        pc = emit(pc, [0x05, SYMBOLS["SECOND"]], "INC SECOND")
        pc = emit(pc, [0xE5, SYMBOLS["SECOND"]], "MOV A, SECOND")
        pc = emit(pc, [0xB4, 60, rel("UPDATE_SEC_BUF", pc + 3)], "CJNE A, #60, UPDATE_SEC_BUF")
        pc = emit(pc, [0x75, SYMBOLS["SECOND"], 0x00], "MOV SECOND, #00H")

        lbl("UPDATE_SEC_BUF")
        pc = emit(pc, [0xE5, SYMBOLS["SECOND"]], "MOV A, SECOND")
        pc = emit(pc, [0x75, SYMBOLS["B"], 10], "MOV B, #10")
        pc = emit(pc, [0x84], "DIV AB")
        pc = emit(pc, [0xF5, SYMBOLS["LED1_BUF"]], "MOV LED1_BUF, A")
        pc = emit(pc, [0x85, SYMBOLS["B"], SYMBOLS["LED2_BUF"]], "MOV LED2_BUF, B")
        pc = emit(pc, [0x80, rel("ISR_EXIT", pc + 2)], "SJMP ISR_EXIT")

        lbl("UPDATE_CENTI_BUF")
        pc = emit(pc, [0xE5, SYMBOLS["CENTI_SEC"]], "MOV A, CENTI_SEC")
        pc = emit(pc, [0x75, SYMBOLS["B"], 10], "MOV B, #10")
        pc = emit(pc, [0x84], "DIV AB")
        pc = emit(pc, [0xF5, SYMBOLS["LED3_BUF"]], "MOV LED3_BUF, A")
        pc = emit(pc, [0x85, SYMBOLS["B"], SYMBOLS["LED4_BUF"]], "MOV LED4_BUF, B")

        lbl("ISR_EXIT")
        pc = emit(pc, [0xD0, SYMBOLS["DPH"]], "POP DPH")
        pc = emit(pc, [0xD0, SYMBOLS["DPL"]], "POP DPL")
        pc = emit(pc, [0xD0, SYMBOLS["B"]], "POP B")
        pc = emit(pc, [0xD0, SYMBOLS["PSW"]], "POP PSW")
        pc = emit(pc, [0xD0, SYMBOLS["ACC"]], "POP ACC")
        pc = emit(pc, [0x32], "RETI")

        # DELAY_20MS
        lbl("DELAY_20MS")
        pc = emit(pc, [0x7E, 40], "MOV R6, #40")
        lbl("DL_OUTER")
        pc = emit(pc, [0x7F, 250], "MOV R7, #250")
        pc = emit(pc, [0xDF, 0xFE], "DJNZ R7, $")
        pc = emit(pc, [0xDE, rel("DL_OUTER", pc + 2)], "DJNZ R6, DL_OUTER")
        pc = emit(pc, [0x22], "RET")

        # SEG_TABLE (Common Anode 0..9)
        lbl("SEG_TABLE")
        pc = emit(pc, [0xC0, 0xF9, 0xA4, 0xB0, 0x99, 0x92, 0x82, 0xF8, 0x80, 0x90],
                  "DB 0C0H, 0F9H, 0A4H, 0B0H, 099H, 092H, 082H, 0F8H, 080H, 090H")

    return mem, labels, listing


def generate_intel_hex(mem):
    lines = []
    addrs = sorted(mem.keys())
    idx = 0
    while idx < len(addrs):
        start_addr = addrs[idx]
        chunk = [mem[start_addr]]
        idx += 1
        while idx < len(addrs) and addrs[idx] == start_addr + len(chunk) and len(chunk) < 16:
            chunk.append(mem[addrs[idx]])
            idx += 1
        length = len(chunk)
        addr_hi = (start_addr >> 8) & 0xFF
        addr_lo = start_addr & 0xFF
        rec_type = 0x00
        checksum = (-(length + addr_hi + addr_lo + rec_type + sum(chunk))) & 0xFF
        data_hex = "".join(f"{b:02X}" for b in chunk)
        lines.append(f":{length:02X}{start_addr:04X}{rec_type:02X}{data_hex}{checksum:02X}")
    lines.append(":00000001FF")
    return "\n".join(lines) + "\n"


def main():
    mem, labels, listing = build_program()
    out_dir = os.path.dirname(os.path.abspath(__file__))
    hex_path = os.path.join(out_dir, "stopwatch_8051.hex")
    lst_path = os.path.join(out_dir, "stopwatch_8051.lst")

    with open(hex_path, "w", encoding="utf-8") as f:
        f.write(generate_intel_hex(mem))

    with open(lst_path, "w", encoding="utf-8") as f:
        f.write("8051 ASSEMBLY LISTING - STOPWATCH AT89S52 (SS.cc)\n")
        f.write("=" * 68 + "\n")
        f.write(f"{'ADDR':<8}{'MACHINE CODE':<24}{'INSTRUCTION'}\n")
        f.write("-" * 68 + "\n")
        for addr, b_list, text in listing:
            b_str = " ".join(f"{b:02X}" for b in b_list)
            f.write(f"{addr:04X}H   {b_str:<24}{text}\n")
        f.write("\nSYMBOL TABLE (LABELS):\n")
        f.write("-" * 30 + "\n")
        for k, v in sorted(labels.items(), key=lambda x: x[1]):
            f.write(f"{k:<20} = {v:04X}H\n")

    print(f"Successfully generated: {hex_path} ({len(mem)} bytes of code)")
    print(f"Successfully generated: {lst_path}")


if __name__ == "__main__":
    main()
