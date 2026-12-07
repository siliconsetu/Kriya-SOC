#!/usr/bin/env python3
"""Assembler for Processor V.0 (ISA ratified v2).

Usage:
    python3 asm8.py prog.asm [-o prog.hex]

Syntax:
    One instruction per line; ';' begins a comment.
    Registers: x0-x7
    Immediates: #number or bare number
    Memory operands: [xN] (LD/ST only)
    Labels: .name on a line

Branches:
    b .label, xN
    beq .label, xN
    bgt .label, xN

Label branches are pseudo-instructions and expand to:
    trf #offset       ; X7 <- offset
    trf xN            ; XN <- X7
    branch xN          ; branch using XN

Offset = label address - address of the emitted branch instruction.
This matches the RTL convention PC_target = current branch PC + offset.
The branch-offset register must be x0-x6 (x7 is the TRF temporary).
"""
import argparse
import re
import sys

# (mnemonic, operand form) -> (opcode, bit4, bit3)
# Forms: r = Xn, i = immediate, m = [Xn]
ISA = {
    ("add", "r"): (0b000, 0, 0), ("trf", "r"): (0b000, 0, 1),
    ("add", "i"): (0b000, 1, 0), ("trf", "i"): (0b000, 1, 1),
    ("sub", "r"): (0b001, 0, 0), ("sub", "i"): (0b001, 1, 0),
    ("and", "r"): (0b010, 0, 0), ("and", "i"): (0b010, 1, 0),
    ("or", "r"): (0b011, 0, 0), ("or", "i"): (0b011, 1, 0),
    ("not", "r"): (0b100, 0, 0), ("not", "i"): (0b100, 1, 0),
    ("cmp", "r"): (0b101, 0, 0), ("cmp", "i"): (0b101, 1, 0),
    ("cmp.s", "r"): (0b101, 0, 1), ("cmp.s", "i"): (0b101, 1, 1),
    ("ld", "m"): (0b110, 0, 0), ("st", "m"): (0b110, 1, 0),
    # Branch register field is encoded in the low 3 bits.
    ("b", "r"): (0b111, 1, 0),
    ("beq", "r"): (0b111, 0, 1),
    ("bgt", "r"): (0b111, 0, 0),
}
MNEMS = {mnemonic for mnemonic, _ in ISA}
BRANCHES = {"b", "beq", "bgt"}
LABEL_DEF = re.compile(r"^\.([A-Za-z_]\w*)\s*:?$")
LABEL_REF = re.compile(r"^\.([A-Za-z_]\w*)$")
REG = re.compile(r"^x([0-7])$", re.I)
MEM = re.compile(r"^\[\s*x([0-7])\s*\]$", re.I)


def parse_number(s):
    s = s.strip()
    if s.startswith("#"):
        s = s[1:].strip()
    if re.fullmatch(r"-?(0[xX][0-9a-fA-F]+|0[bB][01]+|\d+)", s):
        if re.match(r"-?0[xXbB]", s):
            return int(s, 0)
        return int(s, 10)
    raise ValueError(f"invalid immediate '{s}'")


def encode(mnemonic, form, value):
    if (mnemonic, form) not in ISA:
        raise ValueError(f"'{mnemonic}' does not support this operand form")
    opcode, b4, b3 = ISA[(mnemonic, form)]
    base = (opcode << 5) | (b4 << 4) | (b3 << 3)
    if form == "i":
        if not -128 <= value <= 255:
            raise ValueError(f"immediate {value} does not fit in 8 bits")
        return [base, value & 0xFF]
    return [base | value]


def parse_nonbranch(mnemonic, operand_text):
    op = operand_text.strip()
    if m := REG.fullmatch(op):
        return "r", int(m.group(1))
    if m := MEM.fullmatch(op):
        return "m", int(m.group(1))
    try:
        return "i", parse_number(op)
    except ValueError:
        raise ValueError(f"bad operand '{operand_text}'")


def assemble(text):
    items = []
    labels = {}
    pc = 0

    # Pass 1: parse lines and assign addresses using pseudo-branch expansion sizes.
    for line_no, raw in enumerate(text.splitlines(), 1):
        line = raw.split(";", 1)[0].strip()
        if not line:
            continue

        label_match = LABEL_DEF.fullmatch(line)
        if label_match:
            name = label_match.group(1).lower()
            if name in labels:
                raise ValueError(f"line {line_no}: duplicate label '.{name}'")
            labels[name] = pc
            items.append({"kind": "label", "addr": pc, "text": line, "line": line_no})
            continue

        parts = line.split(None, 1)
        mnemonic = parts[0].lower()
        rest = parts[1].strip() if len(parts) > 1 else ""
        if mnemonic not in MNEMS:
            raise ValueError(f"line {line_no}: unknown mnemonic '{mnemonic}'")

        if mnemonic in BRANCHES:
            # Branch pseudo-instruction requires: .label, xN
            m = re.fullmatch(r"(\.([A-Za-z_]\w*))\s*,\s*(x[0-7])", rest, re.I)
            if not m:
                raise ValueError(
                    f"line {line_no}: expected '{mnemonic} .label, xN' (offset register x0-x6)"
                )
            label_name = m.group(2).lower()
            reg_num = int(m.group(3)[1])
            if reg_num == 7:
                raise ValueError(f"line {line_no}: x7 cannot be the branch-offset register; use x0-x6")
            items.append({
                "kind": "branch", "addr": pc, "text": line, "line": line_no,
                "mnemonic": mnemonic, "label": label_name, "reg": reg_num,
            })
            pc += 4  # TRF immediate (2B) + TRF register (1B) + branch (1B)
            continue

        form, value = parse_nonbranch(mnemonic, rest)
        bs = encode(mnemonic, form, value)
        items.append({"kind": "instruction", "addr": pc, "text": line, "line": line_no,
                     "mnemonic": mnemonic, "form": form, "value": value, "bs": bs})
        pc += len(bs)

    if pc > (1 << 16):
        raise ValueError("program exceeds 64KB instruction memory")

    # Pass 2: encode normal instructions and expand label branches.
    output = bytearray()
    listing = []
    for item in items:
        if item["kind"] == "label":
            listing.append(f"{item['addr']:04X}       {item['text']}")
            continue

        if item["kind"] == "instruction":
            bs = item["bs"]
            listing.append(f"{item['addr']:04X}  {' '.join(f'{b:02X}' for b in bs):<8} {item['text']}")
            output.extend(bs)
            continue

        label = item["label"]
        if label not in labels:
            raise ValueError(f"line {item['line']}: undefined label '.{label}'")
        target_addr = labels[label]
        branch_addr = item["addr"] + 3  # offset is based on actual emitted branch instruction
        offset = target_addr - branch_addr
        if not -128 <= offset <= 127:
            raise ValueError(f"line {item['line']}: offset {offset} to '.{label}' does not fit signed 8-bit range")

        # Expand: TRF #offset, TRF xN, branch xN
        trf_imm = encode("trf", "i", offset)
        trf_reg = encode("trf", "r", item["reg"])
        branch = encode(item["mnemonic"], "r", item["reg"])
        bs = trf_imm + trf_reg + branch
        listing.append(
            f"{item['addr']:04X}  {' '.join(f'{b:02X}' for b in bs):<11} "
            f"{item['text']}  ; target={target_addr:04X}, branch_pc={branch_addr:04X}, offset={offset}"
        )
        output.extend(bs)

    return output, listing


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Processor V.0 assembler")
    parser.add_argument("src", help="assembly source file")
    parser.add_argument("-o", "--out", help="output hex file")
    args = parser.parse_args()
    try:
        source = open(args.src, encoding="utf-8").read()
        memory, listing = assemble(source)
    except (OSError, ValueError) as exc:
        sys.exit(str(exc))

    output_file = args.out or re.sub(r"\.\w+$", "", args.src) + ".hex"
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("".join(f"{byte:02X}\n" for byte in memory))
    print("\n".join(listing))
    print(f"{len(memory)} bytes -> {output_file}")
