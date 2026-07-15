.equ CLOCK_SLOT, 0x0060
.equ IX_SLOT, 0x2898
.globl entrypoint
entrypoint:
    ldxdw r2, [r1+CLOCK_SLOT]
    ldxdw r3, [r1+IX_SLOT]
    jle r2, r3, end
    lddw r0, 1
end:
    exit
