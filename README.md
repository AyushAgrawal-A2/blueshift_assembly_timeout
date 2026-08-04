# Blueshift Assembly Timeout

[Blueshift](https://learn.blueshift.gg) challenge `Assembly Timeout`, solved in raw sBPF
assembly: a deadline check. Account 0 is the Clock sysvar; the instruction data is a `u64`
deadline slot. The instruction succeeds while `clock.slot <= deadline` and fails once the
chain has moved past it.

```asm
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
```

## How it works

Two loads and one branch. Both offsets are compile-time constants into the serialized input
region that `r1` points to at entry:

| offset | what | why it is constant |
|--------|------|--------------------|
| `0x0060` | `clock.slot` → `r2` | account 0's data starts at `0x60` (after the 8-byte account count and the 88-byte account header); `slot` is the Clock sysvar's first field |
| `0x2898` | deadline slot (`u64` instruction data) → `r3` | `0x60` data start + `0x28` Clock data + `0x2800` realloc spare + `0x8` rent epoch + `0x8` ix-data length field |

In my `blueshift_assembly_slippage` solution the same instruction-data offset has to be
computed at runtime (`align8(data_len) + 0x2870`) because token-account data varies in size.
The Clock sysvar is always 40 bytes and already 8-aligned, so here the whole computation
constant-folds at assembly time: `0x2898 = 0x2870 + 0x28`.

The slot is read straight from the deserialized sysvar account — no `sol_get_clock_sysvar`,
no syscalls anywhere in the program.

`jle r2, r3, end` is the **unsigned** compare (slots are `u64`). Not expired → jump to `exit`
with `r0` untouched: sBPF zeroes every register except `r1`/`r10` at entry, so this returns
success. Expired → fall through, `r0 = 1`, custom error 1.

| register | use |
|----------|-----|
| `r2` | current slot from the Clock account's data |
| `r3` | deadline slot from instruction data |
| `r0` | never written on success (0 from register init); 1 once expired |

Happy path: 4 executed instructions, zero syscalls. Whole program: 5 instructions in six
8-byte slots (`lddw` takes two) — 48 bytes of `.text`.

## Challenge interface

The challenge fixes account 0 as the Clock sysvar, so `clock.slot` is read straight from
its deserialized account data at the constant offset.

## Build and deploy

[`sbpf`](https://github.com/deanmlittle/sbpf) scaffold; the only committed source is
`src/blueshift_assembly_timeout/blueshift_assembly_timeout.s`, and `deploy/` output is
gitignored.

```console
$ sbpf build     # assembles → deploy/blueshift_assembly_timeout.so
$ sbpf deploy    # deploys with deploy/blueshift_assembly_timeout-keypair.json
```
