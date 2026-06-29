# Parallel Kuramoto Solver on FPGA

Solving systems of coupled differential equations in parallel on FPGA using Verilog HDL — applied to the **MaxCut problem** via the Kuramoto oscillator model.

**Course Project · EE224 (Digital Systems) · IIT Bombay**  
*Arya Patil*

---

## Overview

The [Kuramoto model](https://en.wikipedia.org/wiki/Kuramoto_model) describes the synchronization of N coupled phase oscillators. This project implements a hardware accelerator that solves the system in parallel on FPGA — exploiting hardware parallelism to achieve linear O(N) scaling per iteration, versus O(N²) on a serial CPU.

The settled phases of the oscillators (binarized to 0 or π) directly encode a solution to the **MaxCut graph partitioning problem**.

The governing equation for each oscillator i:

$$\frac{d\theta_i}{dt} = \sum_{j \neq i} K_{ij} \sin(\theta_j - \theta_i) + 2K_{SHIL} \sin(2\theta_i)$$

The second term is a **Second-Harmonic Injection Locking (SHIL)** term that drives the system toward a binary solution, enabling it to solve MaxCut.

---

## Architecture

```
┌─────────────────────────────────────────────────┐
│                   top_module                    │
│                                                 │
│  ┌────────────┐      ┌──────────────────────┐   │
│  │ Controller │─────▶│   Shared Bus (MUX)   │   │
│  │   (FSM)    │      └──────────┬───────────┘   │
│  └────────────┘                 │ theta_bus      │
│         │ control signals       ▼                │
│         │              ┌────────────────┐        │
│         │         ┌───▶│ Comp. Unit  0  │        │
│         │         │    ├────────────────┤        │
│         └─────────┼───▶│ Comp. Unit  1  │        │
│                   │    ├────────────────┤        │
│                   │    │      ...       │        │
│                   │    ├────────────────┤        │
│                   └───▶│ Comp. Unit N-1 │        │
│                        └───────┬────────┘        │
│                                ▼                 │
│                     ┌──────────────────┐         │
│                     │  Memory Array    │         │
│                     │  θ[0] ... θ[N-1] │         │
│                     └──────────────────┘         │
└─────────────────────────────────────────────────┘
```

### Modules

| Module | File | Description |
|---|---|---|
| Top Module | `top_module.v` | Instantiates and connects all submodules; houses Kᵢⱼ adjacency logic via generate/case |
| Controller | `controller.v` | 5-state FSM — IDLE → RESET_SUM → COMPUTE → UPDATE_PHASE → DONE |
| Computational Unit | `computational_unit.v` | Per-oscillator engine; accumulates coupling terms, applies SHIL, Euler update |
| Memory Array | `memory_array.v` | Stores all N phases; initializes to θᵢ = (2πi/N) + π/5 on reset |
| Shared Bus | `shared_bus.v` | N-to-1 MUX; broadcasts one θᵢ to all CUs per compute cycle |
| Sine Module | `sine_module.v` | 256-entry LUT (ROM via case statement); Q4.12 fixed-point sin(x) |

### Fixed-Point Format

All real values use **16-bit signed Q4.12** fixed-point arithmetic (12 fractional bits).

| Constant | Value | Q4.12 Encoding |
|---|---|---|
| 2π | 6.2832 | 25736 |
| K_VAL | 0.5 | 2048 |
| K_SHIL | 0.5 | 2048 |
| Δt | 2⁻⁸ | 16 |

---

## Operation

One full iteration takes **N + 2 clock cycles**:

1. **RESET_SUM** (1 cycle) — clear accumulators in all N CUs
2. **COMPUTE** (N cycles) — cycle i: CU i drives θᵢ onto bus; all other CUs accumulate Kⱼᵢ · sin(θᵢ − θⱼ)
3. **UPDATE_PHASE** (1 cycle) — all CUs apply Euler step; memory latches new phases

This repeats for **100 iterations**, after which `done` is asserted.

**Complexity:** O(N) per iteration vs O(N²) for serial CPU — demonstrated speedup scales linearly with N.

---

## Graph Instances

Erdős–Rényi random graphs with edge probability p = 0.1, Kᵢⱼ = 0.5 for connected nodes.

| N | Edges | MaxCut Result |
|---|---|---|
| 4 | 1 | θ ∈ {~0, ~π} per oscillator |
| 6 | 4 | θ settles to two clusters |
| 8 | 5 | θ settles to two clusters |
| 10 | 3 | θ settles to two clusters |

---

## Simulation Results (ModelSim)

Verified for N = 4, 6, 8, 10. Example output for N = 4:

```
Simulation done.
Final phases (Q4.12 fixed-point):
theta_out[0] = 3328   → ~0.81 rad  (~0)
theta_out[1] = 12911  → ~3.15 rad  (~π)
theta_out[2] = 16307  → ~3.98 rad  (~π)
theta_out[3] = 43     → ~0.01 rad  (~0)
```

Oscillators partition into two groups (≈0 and ≈π), encoding the MaxCut solution.

---

## Tools & Technologies

`Verilog HDL` `ModelSim` `Quartus` `FPGA` `Fixed-Point Arithmetic` `FSM Design`

---

