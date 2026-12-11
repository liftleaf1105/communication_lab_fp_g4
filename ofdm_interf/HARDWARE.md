# Hardware Workflow — Dual-TX USRP-2901 → USRP-2920 RX (BJ / PBJ)

## Hardware Topology (`dual_tx_2901`)

```text
USRP-2901 (B210, USB 3, ChannelMapping = [1 2], MasterClockRate = 20 MHz, Interp = 20)
  ├── TX Ch 1 ── OFDM waveform (Lab 5 64-FFT, fs = 1 MS/s, fc = 905 MHz)
  └── TX Ch 2 ── BJ / PBJ jammer (zeros during clean sessions)
          │
          ▼  RF link (confirm isolation / attenuation with lab before high gain)
USRP-2920 (N200/N210, Ethernet 192.168.10.2, Decim = 100, RX2 port)
  └── RX ── Raw IQ capture (.mat) ──► Offline receiver (rx/) & evaluation (eval/)
```

- **Default gains**: `tx_gain = 20` (USRP-2901 B210, range `0–89.75 dB`), `rx_gain = 10` (USRP-2920 RX2).
- **Important**: Start with clean link (`run_10`) and verify 2920 RX `peak IQ` is around `0.1–0.5` (well below `1.0` clipping, stably above `4 × noise_pk` gate). Without attenuators, **never** connect cables directly at high TX gain.
- **Shared LO note**: USRP-2901 TX1 and TX2 share one TX LO. PBJ frequency offset is generated digitally in baseband on Ch 2. Both channels are backed off jointly **only** if either individual DAC channel exceeds `0.99`, preserving nominal digital SIR without unnecessary sum-peak back-off.
- **SIR interpretation**: `measured_in_burst_sir_db` / `measured_frame_avg_sir_db` in `dual_tx_2901` are **nominal TX baseband power ratios** after back-off. Because Ch 1 and Ch 2 travel through separate RF paths/antennas, RX-side RF SIR is **uncalibrated** unless measured externally.

---

## Execution Order (from `ofdm_interf/scripts/`)

| Step | Script | Transmits? | Purpose / Pass Gate |
|---|---|---|---|
| **H0** | `run_01_hw_check` | No (2920 RX only) | Toolboxes, `findsdru` (2901 + 2920), 30-block 2920 RX stream (`H0 PASS`) |
| **H1–H3** | `run_10_rf_acquire_clean` | Clean OFDM (Ch 2 = 0) | Record ≥ 2 clean sessions per `M` at different times (`RF_clean_dual_*.mat`) |
| **G3** | `run_11_rf_baseline` | No | Sync ≥ 99%, 4-QAM BER bound < 1e-4, `stale_frame = 0`, MER spread ≤ 1 dB |
| **G4** | `run_12_replay_check` | No | Bit-exact offline replay, complete frame ledger, SHA-256 `capture_checksums.csv` |
| **REC** | `run_23_rec_bj_pbj` | No | Offline digital BJ/PBJ injection on clean hardware IQ (fallback if RF jamming blocked) |
| **H6** | `run_33_bjpbj_rf_acquire` | **Dual-TX OFDM + BJ/PBJ** | `ctrl_pre` → BJ / PBJ_narrow / PBJ_half → `ctrl_post` (set `dry_run = false`, type `YES`) |
| **RF eval** | `run_34_bjpbj_rf_eval` | No | Drift check on dual-TX controls, power/SIR/$\rho$ table, SIM vs REC vs RF plots |

Offline software-only scripts (no USRP required):
- `run_00_sim_selftest` (Gate G1: loopback, AWGN vs theory, CFO ±30 kHz, smoke test)
- `run_22_sim_bj_pbj` (Gate G2: 4-QAM Clean / BJ / PBJ_narrow / PBJ_half + `theory_bj_pbj` overlay)

---

## Scenarios (`common/bjpbj_scenarios.m` — shared by SIM, REC, RF)

| Scenario | Generator | Center / BW | Data tones hit | Pilots hit | `rho_data` | `rho_active` |
|---|---|---|---|---|---|---|
| `BJ` | `awgn` | 0 Hz / 1 MHz | 48 / 48 | 4 / 4 | 1.000 | 1.000 |
| `PBJ_narrow` | `narrowband` | +218.75 kHz / 100 kHz | 7 / 48 (`[11..17]`) | 0 / 4 | 0.146 | 0.135 |
| `PBJ_half` | `narrowband` | −203.125 kHz / 406.25 kHz | 24 / 48 (`[-26..-1]`) | 2 / 4 (`-21, -7`) | 0.500 | 0.500 |

---

## Outputs (`ofdm_interf/results/`)

- Tracked in Git: `*.csv` summaries (`sim_bjpbj.csv`, `rec_bjpbj.csv`, `rf_bjpbj.csv`, `hw_check.csv`, `capture_checksums.csv`).
- Ignored by `.gitignore`: raw IQ (`ofdm_interf/data/*.mat`) and large result binaries (`ofdm_interf/results/*.mat`). Back up raw IQ separately and keep `capture_checksums.csv` in Git.
