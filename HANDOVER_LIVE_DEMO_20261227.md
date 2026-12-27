# Live Demo Handover — Group 4 (5-Act USRP Live Demo)

> **Purpose**: Agent-ready context document for Codex / Claude (or human teammates) taking over the 5-minute on-site Live Demo for NTU EE Communication Lab (115-1) Final Project — *OFDM Jamming Evaluation, Physical-Layer Diagnosis, and Defense on USRP*.
> **Last Updated**: 2026-12-27
> **Git Branch / HEAD**: `ethan-polish-20261222` @ `53cbb54` (includes `9c87c68` + `53cbb54`)
> **Project Root**: `communication_lab_fp_g4/ofdm_interf/`

---

## 1. Quick Start (Exact Entrypoints)

1. **In MATLAB (recommended for live presentation)**:
   - Open `ofdm_interf/Demo_G4_5Acts_Live.mlx`
   - Run `clear demo_g4_5acts_eval` in Command Window whenever backend `.m` code changes (it uses `persistent ST` to keep USRP handles open between sections).
   - Click **Run All** (or step through Sections 0 → 7).
2. **Mode Switch (`demo_mode` in Section 0 of `Demo_G4_5Acts_Live.mlx`)**:
   - `"LIVE USRP (905 MHz)"` — Real OTA Dual-TX (USRP-2901 / B210) → RX (USRP-2920 / N210). Auto-selects the cleanest channel in `[905, 910, 915, 920, 921, 922, 923, 924] MHz` before any TX.
   - `"REPLAY (Real 2920 IQ)"` — Offline replay using real recorded USRP-2920 clean IQ + digital jammer injection (no radio required; automatically adds `+6 dB` to `I_sim.sir_db` to compensate for real TX2 path loss).
   - `"SIM (Software)"` — Pure software channel fallback (`SNR = 25 dB`, `CFO = 800 Hz`, `+6 dB` SIR offset).
3. **Important Hardware Rule**:
   - Do **not** run `-batch` MATLAB against `LIVE USRP` while a desktop MATLAB GUI is open (the GUI holds the USB B210 handle). Use `REPLAY` or `SIM` mode for automated headless verification.

---

## 2. File Map (Active Live Demo Files)

| File | Role | Notes |
| :--- | :--- | :--- |
| `ofdm_interf/Demo_G4_5Acts_Live.mlx` | Primary Live Script frontend (binary OPC/ZIP `.mlx`) | 5-Act UI, mode selector, parameters, wall-clock report, hardware release. |
| `ofdm_interf/scripts/demo_g4_5acts_eval.m` | Unified backend (`persistent ST`) | Handles `init`, `demo1`..`demo5`, `timing`, `release`; DSP, retry guards, plotting, PRBS scrambling, auto-fallback. |
| `ofdm_interf/acq/scan_channels.m` | **Added in `53cbb54`** — Receive-only carrier sweep | Sweeps candidate carriers **before any TX**, 2 passes × 0.35 s dwell, no `release(radio_Rx)` per hop, ranks by `worst_pk` (not median). |
| `ofdm_interf/acq/acq_init_radios.m` | Dual-TX / N210 RX initialization | `topology = 'dual_tx_2901'`, B210 `[1 2]` TX (`tx_gain=30`), N210 RX (`rx_gain=20`, `192.168.10.2`), `fs = 1 MHz`. |
| `ofdm_interf/acq/acq_capture_raw.m` | Raw triggered capture | Flushes quiet blocks, TXes `n_copies = 3`, grabs `prev + gated + next`. Demo passes `max_hw_retry=1`, `max_blocks=30`, `flush_quiet=4`. |
| `ofdm_interf/acq/acq_txinject.m` | Dual-channel waveform synthesis | Returns `[frame, jammer]` with joint peak backoff `<= 0.99`. |
| `ofdm_interf/results/live_demo_5acts/*.png` | Verified live 915 MHz screenshots (`9c87c68`) | 6 PNGs (`Demo1`..`Demo5` + `Demo6_WallClock_Timing`). |

**Do not touch / overwrite**:
- Pre-existing modified local files: `ofdm_interf/Demo_G4_Live.mlx` (older single-dashboard demo), `ofdm_interf/results/gates/hw_check.csv`.
- Untracked local session logs: `ofdm_interf/data/cfo_pilot_4vs16/session_log_*.csv`, `ofdm_interf/data/pilot_count_1to4/session_log_*.csv`.
- All existing experiment scripts (`run_00`..`run_61`).

---

## 3. Architecture & Exact API of `demo_g4_5acts_eval.m`

```matlab
demo_g4_5acts_eval('init', mode_str)
demo_g4_5acts_eval('demo1', sir_db, mode_str)                          % All 10 jamming waveforms
demo_g4_5acts_eval('demo2', inburst_sir_db, mode_str)                  % Clean vs STS_only vs LTS_only
demo_g4_5acts_eval('demo3', sir_db, f_res_hz, K_pil, def_mode, mode)   % K=1..4 Pilot_only (+ Blind MRC)
demo_g4_5acts_eval('demo4', favg_sir_db, mode_str)                     % BJ vs PBJ_half vs PBJ_narrow
demo_g4_5acts_eval('demo5', jammer, favg_sir_db, mode_str)             % Classical OFDM vs Stride-12 OFDM-IM
demo_g4_5acts_eval('timing')                                           % Wall-clock summary table + bar chart
demo_g4_5acts_eval('release')                                          % Release USRP TX/RX handles
```

### Current Defaults (in `Demo_G4_5Acts_Live.mlx`)

| Act | Talk Budget | Default Parameters (Nominal TX SIR) | What It Demonstrates |
| :--- | :---: | :--- | :--- |
| **0. Setup** | 10 s | `demo_mode = "LIVE USRP (905 MHz)"` | Receive-only sweep over `[905, 910, 915, 920, 921, 922, 923, 924] MHz`, picks lowest `worst_pk`, primes TX/RX. |
| **Demo 1** | 50 s | `d1_sir_db = 2` | 2×5 STFT fingerprint gallery: `Clean`, `BJ`, `PBJ_narrow`, `PBJ_half`, `Sweep`, `AJ`, `Random`, `Pulse`, `Pilot_only`, `Spoof_STS`. |
| **Demo 2** | 55 s | `d2_inburst_sir_db = -8` | 1.92% preamble attack: `Clean` vs `STS_only` (survives via 10× repetition) vs `LTS_only` (`PREAMBLE KILLED!`, forced demod shows `H_est` corruption). |
| **Demo 3** | 60 s | `d3_sir_db = 4`, `d3_fres_hz = 150`, `d3_k_pilots = 4`, `d3_defense = "Standard CPE"` | `Pilot_only` hits 0 data tones yet rotates constellation into a full red ring. Live Q&A defense: switch `d3_defense = "Blind Pilot-Health MRC"` (e.g. with `K=1..3`). |
| **Demo 4** | 55 s | `d4_sir_db = 4` | Equal-total-power PBJ paradox: `BJ` (48/48) vs `PBJ_half` (24/48) vs `PBJ_narrow` (7/48, +8.7 dB in-band). |
| **Demo 5** | 70 s | `d5_jammer = "PBJ_narrow"`, `d5_sir_db = 9` | 5-frame averaged comparison at equal rate (`9,600 bits/frame`) & power: Classical 4-QAM vs Stride-12 Interleaved OFDM-IM. Frames are grouped (5 Classical, then 5 IM). |
| **Total** | **300 s** | Measured live execution (`9c87c68`): **42.15 s** (Acts 1–5 only: **22.96 s**) | Total elapsed wall-clock including plotting: **63.01 s** (237 s headroom inside 5-min limit). |

---

## 4. Key Changes in Latest Commit (`53cbb54` vs `9c87c68`)

1. **Receive-only channel sweep before any TX (`acq/scan_channels.m`)**
   - Replaced the old single-pass `[905, 915, 920, 910] MHz` check (which called `release(radio_Rx)` per carrier, ~3 s each, and stopped early at first `pk <= 0.0020`).
   - New behavior: sweeps `[905, 910, 915, 920, 921, 922, 923, 924] MHz` for `2` passes × `0.35 s` dwell **without** releasing `radio_Rx` (discards first `3` blocks per retune). Ranks by `worst_pk` to catch bursty lab interference, prints `[fc_MHz, worst_pk, median_pk, rms, burst_pct]`, and prints a red warning to switch to `REPLAY` if every carrier has `worst_pk > 0.0060`.
   - `ST.radio_Tx.CenterFrequency = best_fc` is set directly before `step(ST.radio_Tx, ...)` is ever called.
2. **Dual-TX preamble-jammer timing compensation (`circshift -60`)**
   - Measured USRP-2901 hardware skew: TX2 starts randomly **44–103 samples later** than TX1 (typically ~60 samples).
   - For Demo 2 (`strict_sync && ~isempty(txi_in)`), `x_dual(:, 2)` is shifted early by `60` samples so the 160-sample `STS_only` / `LTS_only` burst lands squarely on the intended preamble (uses the 100 leading zeros safely).
3. **MATLAB R2025a+ dark-theme safe figures (`light_figure()`)**
   - Replaces raw `figure(...)` in all 6 plot functions with `light_figure(...)` which sets `f.Theme = 'light'` when supported, preventing pale text on white backgrounds.

> **Verification status of `53cbb54`**: Pulled locally via fast-forward (`9c87c68 -> 53cbb54`). **Has NOT yet been re-run live on USRP after `53cbb54`** — run a quick live check before presenting!

---

## 5. Known Verified Baseline Results (`9c87c68`, LIVE 915 MHz)

| Act | Live Measurement | Status |
| :--- | :--- | :--- |
| Setup | 905 MHz busy (`noise_pk=0.1220`) → auto-hopped to **915 MHz** (`gate=0.0031`, `noise_pk=0.0008`), `19.19 s` | PASS |
| Demo 1 | 10 waveforms @ TX `+2 dB`, `11.08 s`; `Clean BER = 0.0e+00`, `Pilot_only = 2.05e-01` (`Pulse` fell back to REPLAY once after 12 tries) | PASS (minor note below) |
| Demo 2 | `Clean = 0.00e+00 (26.1 dB)`, `STS_only = 0.00e+00 (13.8 dB, SYNC PASS, LTS sim=0.92)`, `LTS_only = 6.75e-02 (-0.2 dB, PREAMBLE KILLED, LTS sim=0.44)`, `2.15 s` | PASS (now better aligned with `-60` shift in `53cbb54`) |
| Demo 3 | `K=4 Pilot_only @ 150 Hz`, `MER = 7.0 dB`, `BER = 4.33e-02 (416 / 9600)`, `3.49 s` | PASS |
| Demo 4 | `BJ = 1.35e-03 (13 err)` vs `PBJ_half = 9.58e-03 (92 err)` vs `PBJ_narrow = 3.54e-02 (340 err)` (**26.2×** contrast), `1.67 s` | PASS |
| Demo 5 | `PBJ_narrow` TX `+9 dB` (5-fr avg): `Classical = 6.25e-03 (60 err)` vs `OFDM-IM = 2.71e-03 (26 err)` (**2.3×** reduction), `4.57 s` | PASS |

---

## 6. Critical Pitfalls & Design Decisions (Read Before Editing)

1. **No Adaptive Dual-TX Probing**: An earlier `probe_tx_channel` calibration was intentionally removed (user chose Option B). Keep direct nominal TX SIR matching `run_39` / `run_43` / `run_60`.
2. **PRBS Scrambler Must Stay**: `"G4 / OFDM"` bitmap has a large all-zero background that causes +16.8 dB PAPR spikes without scrambling. Scrambling with fixed seed `202604` keeps Clean MER at `26–28 dB`.
3. **Never Add `pause()` Between TX and RX Drain**: Pausing causes USRP-2920 UDP `DOO` overflows and 1-frame pipeline lag (capturing the *previous* jammer). Always use `drain_rx_fast(radio_Rx, gate, max_sec)` which drains without pausing until `dt_blk >= 20 ms` (real-time air speed) or `len == 0`.
4. **Always Keep Bounded Retries & Fast UDP Recovery**:
   - `hw.max_hw_retry = 1` (default `5` causes ~25 s stalls on UDP timeout).
   - Outer retry loop: `max_tries = 12` (`10` for Demo 2 `LTS_only`), hard `4.5 s` ceiling per frame, `check_payload_present()` rejects empty/cropped tails, automatic `try/catch` fallback to `REPLAY` so the demo never crashes on stage.
5. **Why Demo 5 Uses `PBJ_narrow` at TX `+9 dB` (Not `Pulse`)**: `Pulse` hits all 48 tones at once, where Stride-12 frequency interleaving cannot avoid the burst. `PBJ_narrow` at TX `+9 dB` (effective RX ~`+15 dB`) reliably gives `2.0–2.4×` BER improvement for OFDM-IM.
6. **Rebuilding `Demo_G4_5Acts_Live.mlx` (if you ever edit the frontend)**:
   - `export(src, dst)` does **not** support `'mlx'` in R2025b.
   - Use classic `%%` publish-style `.m` syntax and convert via `matlab.internal.liveeditor.openAndSave(src_m, dst_mlx)`, then verify the ZIP header bytes are `[80 75 3 4]` (`PK\x03\x04`).

---

## 7. Pre-Demo Checklist / Next Steps for Next Agent

1. **Test `53cbb54` live on USRP** (when no desktop MATLAB holds B210, or directly inside MATLAB GUI after `clear demo_g4_5acts_eval`):
   - Confirm `scan_channels` prints the sweep table cleanly and selects a low-`worst_pk` carrier.
   - Confirm Demo 2 `STS_only` and `LTS_only` spikes now sit squarely inside the shaded STS (`0.10–0.26 ms`) and LTS (`0.26–0.42 ms`) windows thanks to `circshift(..., -60)`.
   - Confirm all 6 figures render with crisp dark text (`light_figure`).
2. **Optional polish (only if asked)**:
   - Demo 1 `Pulse` occasionally hits 12-try cap and logs `[LIVE Backup] Pulse -> REPLAY backup`. Acceptable as a safety airbag, or inspect `d1` `Pulse` amplitude if live purity matters.
   - If the user wants to keep the old `Demo_G4_Live.mlx` untouched, do **not** commit `M ofdm_interf/Demo_G4_Live.mlx`.
3. **Headless smoke test command (safe when MATLAB GUI is open)**:
   ```powershell
   & "C:\Program Files\MATLAB\R2025b\bin\matlab.exe" -batch "cd('ofdm_interf'); startup; set(0,'DefaultFigureVisible','off'); m='REPLAY (Real 2920 IQ)'; demo_g4_5acts_eval('init',m); demo_g4_5acts_eval('demo1',2,m); demo_g4_5acts_eval('demo2',-8,m); demo_g4_5acts_eval('demo3',4,150,4,'Standard CPE',m); demo_g4_5acts_eval('demo4',4,m); demo_g4_5acts_eval('demo5','PBJ_narrow',9,m); demo_g4_5acts_eval('timing'); close all; fprintf('OK\n');"
   ```
