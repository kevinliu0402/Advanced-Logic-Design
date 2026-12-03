# Questa CDC: async FIFO (lab 8)

Siemens Questa CDC 2022.3 (`qverify`) on the Columbia servers, 2026-12-02.
`run_cdc.sh` (RTL only); `MUTANT=nosync|oneflop ./run_cdc.sh` for the
negative checks. Clocks `clk1` (write) and `clk2` (read) are unrelated groups;
each port is assigned to the side that uses it.

| Design | Violations | Cautions | Evaluations |
|---|---|---|---|
| RTL | **0** | 1: FIFO memory synchronization (`mem` read in `clk2`, guarded by the Gray pointers) | 2: Gray pointers `wptr`/`rptr` through 2-flop synchronizers |
| `nosync` mutant: `wptr` reaches the read side with no flops | 1: `no_sync`, `wptr` -> `rempty` | 1 | 1 |
| `oneflop` mutant: `wptr` through one flop | 1: `multi_bits`, `wptr` -> `rptr_sync` | 1 | 1 |

- The two "multi-bit signal synchronized by DFF synchronizer" evaluations are
  safe only because the pointers are Gray-coded; JasperGold proves that each
  pointer changes by at most one bit per cycle (`../jasper/RESULTS.md`).
- Both mutants are reported as violations, so the clean result is not a setup
  that hides crossings.

# Questa RDC: async FIFO

`run_rdc.sh`: Questa RDC (`resetcheck`) with `wrst_n` and `rrst_n` as
separate asynchronous resets (17 flops each). 2 checks: **0 violations,
0 cautions**, 2 evaluations (the Gray pointers crossing between the two reset
domains through their 2-flop synchronizers).

# Questa PropCheck (formal): not licensed

`run_fifo.sh` runs the same bound SVA as `../jasper/fifo.tcl` through
`qverify` PropCheck. `formal compile` stops with "License checkout failed.
License 'zncompcsl'"; `lmstat` on the course server lists `zncompcsl` and
`znprove` as "unsupported by licensed server". The formal results for this
FIFO are the JasperGold ones. The script is kept for a site that has the
license.

Note: use the `vlog`/`vlib` shipped with `qverify`
(`<qverify>/../share/modeltech/linux_x86_64`). The ModelSim `vlog` that is first
on the course `PATH` writes libraries `qverify` cannot read (vopt-13342).
