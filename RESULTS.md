# Results: OFDM Reception under Jamming (NTU EE Communication Lab, Group 4)

This file collects every finished experiment of the project in one place: what each experiment tests, how it was set up, the result tables, the data files, and all figures. For what the code does and how to run it, see [README.md](README.md).

- **The tables are generated.** Every number in a table comes straight from a CSV file in `ofdm_interf/results/<experiment>/`. Tables, file lists and figure galleries sit between `<!-- BEGIN gen:… -->` and `<!-- END gen:… -->` markers (you only see them in the raw file). After adding or re-running results, run `python3 ofdm_interf/tools/results_md.py` from the repository root to refresh them; `--check` only reports whether this file is out of date. Don't edit generated blocks by hand. All other text is written by hand.
- **Dates** are in December 2026 (12/12 means 2026-12-12). **Names** say who ran an experiment: stc, Ethan and liftleaf are the three group members.
- Last updated: 2026-12-29.

## Contents

1. [Key findings](#1-key-findings)
2. [How to read this file](#2-how-to-read-this-file): test tiers, receiver modes, metrics, table symbols, jammer definitions
3. [What was measured](#3-what-was-measured)
4. [4-QAM: seven jammers across SIM, REC and RF](#4-4-qam-seven-jammers-across-sim-rec-and-rf)
5. [16-QAM: seven jammers](#5-16-qam-seven-jammers)
6. [Theory vs measurement](#6-theory-vs-measurement)
7. [Experiment details, data and figures](#7-experiment-details-data-and-figures)
8. [Raw captures](#8-raw-captures)
9. [Caveats and open items](#9-caveats-and-open-items)

---

## 1. Key findings

The receiver under test is the Lab 5 802.11a-style OFDM receiver (64-point FFT, 48 data and 4 pilot subcarriers, 1 MHz sample rate). Each finding below links to the section with the full tables and the theory behind it.

1. **Concentrating jammer energy is less harmful at low SIR but far more harmful at medium-to-high SIR.** At the same total jammer power, a jammer that covers only part of the band (`PBJ`) or part of the time (`Pulse`) beats full-band barrage jamming (`BJ`) at low SIR and loses to it at higher SIR. For 4-QAM in SIM and REC, `BJ` and `PBJ_narrow` cross near 6 dB; for 16-QAM, near 13.5 dB. Over the air with 16-QAM, `PBJ_narrow` gives 2.7×, 20.6× and 9.2× the BER of `BJ` at +10, +15 and +20 dB. With the frame-average power fixed at +10 dB, squeezing a pulsed jammer from 100% to 5% duty raises BER from 1.9e-4 to 8.5e-3 (about 46×). See [6.1](#61-concentrating-jammer-energy-the-convexity-crossover).
2. **Whether a chirp sweep behaves like narrowband or barrage jamming depends on its speed relative to the 64 µs FFT window.** Going from a 20 ms to a 20 µs sweep period makes BER at SIR 0 dB about 2× worse, but at +15 dB about 350× better (SIM; REC 210×). Over the air at nominal +10 dB, BER drops about 44× and FER from 100% to 5%. See [6.2](#62-sweep-speed-across-the-64-µs-fft-window).
3. **The preamble and the pilots are the weak spots, not the data.** Over the air at nominal 0 / +5 dB, jamming only the long training symbols (`LTS_only`: 160 samples, 1.92% of the frame, 1/52 of the energy of full-frame jamming) leaves only 1% / 11% of frames synchronized, close to full-frame jamming (0% / 7%). Jamming only the short training symbols (`STS_only`) leaves 97% synchronized. Jamming only the 4 pilot tones (`Pilot_only`, no data tone touched) gives BER 2.0e-1 at +5 dB and 3.1e-2 at +10 dB, where full-frame jamming already has zero errors. See [6.3](#63-protocol-aware-weak-spots-sts-vs-lts-vs-pilots).
4. **A jammer disguised as a preamble gets past the synchronizer.** `Spoof_STS` repeats the STS pattern on its 12 comb subcarriers. Every frame still synchronizes at every SIR, yet at +10 dB its BER is 1.5e-2 while full-frame and preamble jamming cause no errors. See [6.4](#64-disguised-waveforms-the-spoof_sts-comb).
5. **Defense 1: blind pilot weighting rescues the link while at least one pilot is clean.** Pilot phase tracking is essential: with it switched off, the clean link already has BER 0.35–0.56 at a residual CFO of 30 Hz or more. When K of the 4 pilots are jammed, weighting the pilots by how consistent they look (Blind MRC, no prior knowledge of which pilots are hit) lowers 4-QAM BER at K = 1 / 2 / 3 from 1.9e-2 / 1.1e-2 / 3.2e-3 to 8.2e-5 / 1.0e-6 / 2.1e-6. With all 4 pilots jammed, no pilot-selection method helps. See [7.10](#710-cfo_pilot_4vs16-residual-cfo-and-pilot_only) and [7.11](#711-pilot_count_1to4-how-many-pilots-are-jammed-and-blind-pilot-defenses).
6. **Defense 2: subcarrier-interleaved OFDM-IM helps against bursty and narrowband jammers.** At the same rate (9,600 bits per frame) and power, OFDM with index modulation, (n, k) = (4, 3), with stride-12 interleaving beats classical 4-QAM OFDM over the air: `Pulse` +5 dB BER 8.0e-4 → 6.3e-6 (FER 1.00 → 0.03), `PBJ_narrow` +15 dB 1.4e-3 → 5.2e-4, `BJ` +10 dB 2.2e-4 → 9.0e-5. At low SIR it is about 1.3–1.4× worse, and in a 6-tap Rayleigh fading simulation the gain mostly disappears. See [6.5](#65-subcarrier-interleaving-no-help-for-classical-ofdm-real-help-for-ofdm-im).
7. **SIM, REC and RF agree once the SIR is corrected.** REC matches SIM closely (`PBJ_narrow` +15 dB: 5.79e-3 vs 5.58e-3). Over the air, the SIR at the receiver is about 2–8 dB higher than the nominal SIR set at the transmitter, because the signal and the jammer leave from two different antennas. After shifting by the estimated offset, the RF curves fall on the SIM and REC curves. See [4.4](#44-actual-sir-at-the-rf-receiver) and [6.6](#66-where-the-real-usrp-link-differs-from-the-model).

The 4-QAM results for all seven jammers in all three tiers, in one figure ([`P01`](ofdm_interf/results/report/figures/paper/P01_4QAM_All7_ThreeTier_Summary.png); more report figures in [7.9](#79-report-figures-for-the-report-and-slides)):

![4-QAM BER vs SIR for seven jammers in SIM, REC and RF](ofdm_interf/results/report/figures/paper/P01_4QAM_All7_ThreeTier_Summary.png)

---

## 2. How to read this file

### 2.1 Test tiers

Every jammer is tested in up to three tiers that share one receiver implementation (`ofdm_interf/rx/`).

| Tier | What it is | What it is good for |
|---|---|---|
| **SIM** | Pure software. Signal, channel and jammer are generated in MATLAB. | Exact control, and the comparison with theory. |
| **REC** | Clean IQ recorded over the air with the USRPs; the jammer is added digitally on the computer afterwards. | Real hardware effects (CFO, phase noise, quantization) with an exactly known SIR. |
| **RF** | Real over-the-air jamming. A USRP-2901 (B210) sends OFDM on TX channel 1 and the jammer on TX channel 2; a USRP-2920 receives. Setup name `dual_tx_2901`, 905 MHz unless noted, `tx_gain 30` / `rx_gain 20`. | The real link, including the antenna paths. |

RF and OTA (over the air) mean the same thing in this file.

### 2.2 Receiver modes

| Mode | What it does |
|---|---|
| `practical` | The normal receiver: it finds the frame by itself (trigger gate, then STS/LTS synchronization). Used for all RF tables. |
| `full_search` | Searches the whole capture for the frame, skipping the trigger gate. Used to tell a gate problem from a synchronization problem. |
| `genie_timing` | Is told the correct frame start, so only demodulation is measured. The main mode for SIM and REC comparisons. |

### 2.3 Metrics and SIR

| Term | Meaning |
|---|---|
| **BER** | Bit error rate, counted over the frames that were synchronized. When few frames synchronize, read it together with sync and FER. |
| **FER** | Frame error rate. A frame counts as an error if it was not synchronized or if any bit is wrong. |
| **Sync** | Share of frames the `practical` receiver synchronized. |
| **MER** | Modulation error ratio, −20·log10(EVM), with EVM taken as the RMS error over all decoded frames. Higher is better; the clean link is about 21–24 dB. A few very bad frames can pull it down a lot. |
| **SIR** | **In-burst digital SIR**: signal power divided by jammer power while the jammer is on. It is defined the same way for every jammer. For `Pulse` at 10% duty, the frame-average SIR is about 10 dB higher than the in-burst SIR. |
| **Nominal SIR** | In RF tables, the SIR set digitally at the transmitter. The SIR that actually reaches the receiver is higher ([4.4](#44-actual-sir-at-the-rf-receiver)). |

### 2.4 Table symbols and the consistency check

- `0`: no errors among the decoded bits (SIM 200 frames ≈ 1.9 M bits; RF 100 frames ≈ 0.96 M bits).
- `—`: no frame was decoded, so BER is undefined.
- `·`: this point was not measured.
- **`valid_run` (consistency check).** Every RF session records clean control captures before, sometimes in the middle, and after the jammed points. The check passes when their MER differs by at most 1 dB and each control has FER ≤ 0.01. For 16-QAM the rule is MER within 1 dB and sync ≥ 99%, because a clean 16-QAM link already has FER around 0.1. The check asks whether the link changed during the session; it does not ask whether the data is wrong. ✅ means it passed. ⚠️ means it did not: the data is complete and usable, but read the note that gives the cause, and take care when comparing across sessions or days.
- **Comparing across experiments.** The SIM operating point (SNR and CFO) is taken from the `rf_baseline.mat` of the computer that ran it, and REC uses clean IQ recorded on that computer. SIM and REC numbers made by different people or on different days are therefore not identical; the tables show the SNR and clean MER used.

### 2.5 The jammers

The seven main jammers are defined once in `ofdm_interf/common/bjpbj_scenarios.m` and `pulse_scenarios.m` and generated by `ofdm_interf/channel/intf_generate.m`, so SIM, REC and RF use exactly the same waveforms.

| Jammer | Type in `intf_generate` | Center / bandwidth | Data tones hit | Pilots hit |
|---|---|---|---|---|
| `BJ` (barrage) | `awgn` | 0 Hz / 1 MHz | 48 of 48 | 4 of 4 |
| `PBJ_narrow` (partial band) | `narrowband` | +218.75 kHz / 100 kHz | 7 of 48 (`[11..17]`) | 0 of 4 |
| `PBJ_half` (partial band) | `narrowband` | −203.125 kHz / 406.25 kHz | 24 of 48 (`[-26..-1]`) | 2 of 4 (−21, −7) |
| `Sweep` (linear FM chirp) | `sweep` | 100 kHz wide, sweeps the 812.5 kHz band once per 1 ms (65 kHz per OFDM symbol) | about 6–7 per symbol; all 48 over a frame | all 4 over time |
| `AJ` (arbitrary, Kaplan AJ2) | `arbitrary` | amplitude √(2/3) on `[-26..-14]`, √(4/3) on `[-13..-1]`, 0 elsewhere (ρ = 0.5) | 24 of 48 (`[-26..-1]`; second half gets 2× power) | 2 of 4 (−21, −7) |
| `Random` (random hopping) | `random` | in each OFDM symbol, each of the 52 active tones is hit with probability 0.25 | 12 of 48 per symbol on average | 1 of 4 per symbol on average |
| `Pulse` (pulsed noise) | `pulsed` (`noise`) | 0 Hz / 1 MHz, 10% duty, 1 ms period (on for 100 of every 1000 samples) | 48 of 48 while on (about 10% of the time) | 4 of 4 while on |

Targeted (protocol-aware) attacks, used in [7.6](#76-preamble_pilot_4qam-preamble-pilot-and-spoofing-attacks):

| Attack | What it hits |
|---|---|
| `BJ_all` | The whole frame (same as `BJ`). |
| `STS_only` / `LTS_only` | Only the 160 short-training samples / only the 160 long-training samples. |
| `Preamble_all` (`BJ_preamble` in SIM) | STS and LTS, 320 samples (3.85% of the frame). |
| `Payload_only` (`BJ_payload` in SIM) | Only the 100 data symbols. |
| `PBJ_data_only` / `PBJ_pilot_hit` | A narrowband jammer on data tones only / shifted so that it also covers the +7 pilot. |
| `Pilot_only` | Only the 4 pilot tones; no data tone is touched. |
| `Spoof_STS` / `Spoof_LTS` / `Spoof_Preamble` | Fake training signals: the STS pattern on its 12 comb tones / the 52-tone LTS waveform / STS and LTS repeated back to back. |

Time-frequency picture of ten of these jammers, generated by `intf_generate` on the receiver's 64-FFT grid ([`run_48`](ofdm_interf/scripts/run_48_plot_jammer_tf_atlas.m)):

![Time-frequency maps of ten jammers](ofdm_interf/results/report/figures/paper/P00_Jammer_TF_Taxonomy_RealWaveforms.png)

---

## 3. What was measured

<!-- BEGIN gen:coverage -->
| Jammer | 4-QAM SIM | 4-QAM REC | 4-QAM RF | 16-QAM SIM | 16-QAM REC | 16-QAM RF | OFDM-IM SIM | OFDM-IM RF |
|---|---|---|---|---|---|---|---|---|
| `BJ` | ✅ | ✅ | ⚠️ 0…+25 dB (12/12 afternoon, see note)<br>✅ +10, +15 dB (12/12 evening)<br>✅ +10, +15 dB (12/13) | ✅ | ✅ | ✅ +5…+20 dB (12/13) | ✅ | ✅ 0…+25 dB (12/22) |
| `PBJ_narrow` | ✅ | ✅ | ⚠️ 0…+25 dB (12/12 afternoon, see note)<br>⚠️ +20, +25 dB (12/12 evening re-run) | ✅ | ✅ | ✅ +5…+20 dB (12/13) | ✅ | ✅ 0…+25 dB (12/22) |
| `PBJ_half` | ✅ | ✅ | ⚠️ 0…+25 dB (12/12 afternoon, see note)<br>✅ +10, +15 dB (12/12 evening) | ✅ | ✅ | ⚠️ +5…+20 dB (12/22, see note) | ✅ | — |
| `Sweep` | ✅ | ✅ | ✅ 0…+25 dB (12/12 evening) | ✅ | ✅ | ✅ +5…+20 dB (12/13) | ✅ | — |
| `AJ` | ✅ | ✅ | ✅ 0…+25 dB (12/12 evening) | ✅ | ✅ | ⚠️ +5…+20 dB (12/22, see note) | ✅ | — |
| `Random` | ✅ | ✅ | ✅ 0…+25 dB (12/12 evening) | ✅ | ✅ | ⚠️ +5…+20 dB (12/22, see note) | ✅ | — |
| `Pulse` | ✅ | ✅ | ✅ -10…+25 dB (12/13) | ✅ | ✅ | ✅ 0…+15 dB (12/13) | ✅ | ✅ -10…+25 dB (12/22) |
<!-- END gen:coverage -->

✅ = done (for RF, the consistency check passed); ⚠️ = done, but the consistency check did not pass (the cause is in the section notes; the data is usable); — = not done. RF cells give the SIR range and the recording date.

Beyond this grid, the project also measured:

- **Sweep speed** (4-QAM, SIM, REC and RF): [7.4](#74-sweep_aj_random_4qam-sweep-aj-random-and-sweep-speed).
- **Pulse duty cycle at equal average power** (RF): [7.5](#75-pulse_4qam-pulse-and-the-duty-cycle-sweep).
- **Preamble, pilot and spoofing attacks** (SIM and RF): [7.6](#76-preamble_pilot_4qam-preamble-pilot-and-spoofing-attacks).
- **OFDM-IM** (SIM and RF): [7.8](#78-ofdm_im-ofdm-with-index-modulation).
- **Residual CFO with `Pilot_only`** (4-QAM and 16-QAM RF, 48 sessions, 12/26): [7.10](#710-cfo_pilot_4vs16-residual-cfo-and-pilot_only).
- **Number of jammed pilots K = 1–4 and blind pilot defenses** (RF, 20 sessions, 12/26): [7.11](#711-pilot_count_1to4-how-many-pilots-are-jammed-and-blind-pilot-defenses).
- **The 5-minute live demo**: [7.12](#712-live_demo_5acts-the-5-minute-live-demo).

---

## 4. 4-QAM: seven jammers across SIM, REC and RF

### 4.1 SIM

Genie-timing BER versus in-burst SIR:

<!-- BEGIN gen:sim4 -->
| Jammer | SNR | Data | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | 30.0 dB (default) | [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv) | · | 4.3e-01 | 2.5e-01 | 6.5e-02 | 3.2e-03 | 0 | 0 | 0 |
| `PBJ_narrow` | 30.0 dB (default) | [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv) | · | 1.5e-01 | 6.8e-02 | 5.0e-02 | 2.5e-02 | 5.6e-03 | 1.1e-04 | 0 |
| `PBJ_half` | 30.0 dB (default) | [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv) | · | 3.2e-01 | 2.2e-01 | 8.9e-02 | 1.7e-02 | 2.4e-04 | 0 | 0 |
| `Sweep` | 30.0 dB (default) | [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv) | · | 3.1e-01 | 1.5e-01 | 7.0e-02 | 2.4e-02 | 2.6e-03 | 1.9e-05 | 0 |
| `AJ` | 30.0 dB (default) | [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv) | · | 3.4e-01 | 2.2e-01 | 9.0e-02 | 1.7e-02 | 4.9e-04 | 0 | 0 |
| `Random` | 30.0 dB (default) | [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv) | · | 3.6e-01 | 2.2e-01 | 1.0e-01 | 2.5e-02 | 1.3e-03 | 5.2e-07 | 0 |
| `Pulse` | 27.6 dB (measured baseline) | [`sim_pulse.csv`](ofdm_interf/results/pulse_4qam/sim_pulse.csv) | 1.3e-01 | 7.7e-02 | 2.8e-02 | 3.0e-03 | 4.8e-05 | 0 | 0 | 0 |
<!-- END gen:sim4 -->

The first six jammers were simulated with the default operating point (SNR 30 dB, CFO 0) because no measured baseline existed yet when they were first run; `Pulse` used the measured baseline (SNR 27.6 dB).

Sync rate of the `practical` receiver in the same simulations:

<!-- BEGIN gen:sync4 -->
| Jammer | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|
| `BJ` | · | 0.00 | 0.00 | 0.00 | 0.01 | 1.00 | 1.00 | 1.00 |
| `PBJ_narrow` | · | 0.00 | 0.00 | 0.00 | 0.01 | 1.00 | 1.00 | 1.00 |
| `PBJ_half` | · | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 1.00 | 1.00 |
| `Sweep` | · | 0.00 | 0.00 | 0.00 | 0.03 | 1.00 | 1.00 | 1.00 |
| `AJ` | · | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 1.00 | 1.00 |
| `Random` | · | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 1.00 | 1.00 |
| `Pulse` | 0.00 | 0.00 | 0.00 | 0.00 | 0.07 | 1.00 | 1.00 | 1.00 |
<!-- END gen:sync4 -->

### 4.2 REC

Clean hardware IQ with the jammer added digitally; genie-timing BER:

<!-- BEGIN gen:rec4 -->
| Jammer | Frames | Clean MER | Data | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | 100 | 22.2 dB | [`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv) | · | 4.3e-01 | 2.5e-01 | 8.1e-02 | 4.2e-03 | 1.0e-06 | 0 | 0 |
| `PBJ_narrow` | 100 | 22.2 dB | [`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv) | · | 1.4e-01 | 7.0e-02 | 5.0e-02 | 2.6e-02 | 5.8e-03 | 1.1e-04 | 0 |
| `PBJ_half` | 100 | 22.2 dB | [`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv) | · | 3.2e-01 | 2.2e-01 | 9.8e-02 | 1.8e-02 | 3.3e-04 | 0 | 0 |
| `Sweep` | 99 | 22.6 dB | [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv) | · | 3.0e-01 | 1.5e-01 | 7.2e-02 | 2.2e-02 | 2.8e-03 | 4.0e-05 | 0 |
| `AJ` | 99 | 22.6 dB | [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv) | · | 3.4e-01 | 2.1e-01 | 9.8e-02 | 1.8e-02 | 4.1e-04 | 0 | 0 |
| `Random` | 99 | 22.6 dB | [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv) | · | 3.6e-01 | 2.1e-01 | 9.6e-02 | 2.4e-02 | 1.4e-03 | 1.1e-06 | 0 |
| `Pulse` | 100 | 22.2 dB | [`rec_pulse.csv`](ofdm_interf/results/pulse_4qam/rec_pulse.csv) | 1.3e-01 | 7.3e-02 | 2.4e-02 | 3.0e-03 | 8.7e-05 | 0 | 0 | 0 |
<!-- END gen:rec4 -->

`BJ` and the two `PBJ` jammers use stc's clean capture from the 12/12 afternoon. They were re-run on 12/12 evening with liftleaf's clean capture: [`rec_bjpbj_rerun_20261212.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj_rerun_20261212.csv) (99 frames).

### 4.3 RF (over the air)

All RF tables use the `practical` receiver and the nominal SIR.

BER:

<!-- BEGIN gen:rf4_ber -->
| Jammer | Session (valid_run) | Data | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 2.0e-02 | 1.3e-03 | 5.8e-06 | 0 | 0 | 0 |
| `PBJ_narrow` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 4.7e-02 | 2.1e-02 | 3.6e-03 | 2.8e-05 | 5.4e-04 | — |
| `PBJ_half` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 5.7e-02 | 9.4e-03 | 5.3e-03 | 9.8e-06 | 0 | 0 |
| `PBJ_narrow` | ⚠️ 12/12 evening re-run | [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv) | · | · | · | · | · | · | 1.0e-06 | 0 |
| `BJ` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 2.3e-05 | 0 | · | · |
| `PBJ_half` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 8.5e-04 | 0 | · | · |
| `Sweep` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | — | 2.6e-02 | 4.6e-03 | 9.3e-05 | 2.6e-05 | 0 |
| `AJ` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | — | 2.7e-02 | 1.3e-03 | 1.0e-06 | 0 | 2.9e-04 |
| `Random` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | — | 2.3e-02 | 9.9e-04 | 4.2e-06 | 0 | 0 |
| `BJ` | ✅ 12/13, run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | · | · | · | · | 0 | 0 | · | · |
| `Pulse` | ✅ 12/13, run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | 3.3e-02 | 1.2e-02 | 1.2e-03 | 6.9e-05 | 0 | 0 | 0 | 0 |
<!-- END gen:rf4_ber -->

FER (frames that were not synchronized also count as errors):

<!-- BEGIN gen:rf4_fer -->
| Jammer | Session (valid_run) | Data | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 1.00 | 1.00 | 0.12 | 0.01 | 0.00 | 0.00 |
| `PBJ_narrow` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 1.00 | 1.00 | 1.00 | 0.27 | 0.97 | 1.00 |
| `PBJ_half` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 1.00 | 1.00 | 0.52 | 0.05 | 0.12 | 0.06 |
| `PBJ_narrow` | ⚠️ 12/12 evening re-run | [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv) | · | · | · | · | · | · | 0.01 | 0.00 |
| `BJ` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 0.15 | 0.00 | · | · |
| `PBJ_half` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 1.00 | 0.01 | · | · |
| `Sweep` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 1.00 | 1.00 | 1.00 | 0.55 | 0.01 | 0.00 |
| `AJ` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 1.00 | 1.00 | 1.00 | 0.01 | 0.00 | 0.01 |
| `Random` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 1.00 | 1.00 | 0.98 | 0.03 | 0.00 | 0.00 |
| `BJ` | ✅ 12/13, run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | · | · | · | · | 0.00 | 0.00 | · | · |
| `Pulse` | ✅ 12/13, run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | 1.00 | 1.00 | 1.00 | 0.34 | 0.00 | 0.00 | 0.00 | 0.00 |
<!-- END gen:rf4_fer -->

Sync rate:

<!-- BEGIN gen:rf4_sync -->
| Jammer | Session (valid_run) | Data | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 0.01 | 0.99 | 0.90 | 0.99 | 1.00 | 1.00 |
| `PBJ_narrow` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 0.05 | 0.82 | 1.00 | 0.94 | 0.05 | 0.00 |
| `PBJ_half` | ⚠️ 12/12 afternoon, run_33 (controls differ) | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 0.01 | 0.94 | 0.96 | 0.96 | 0.88 | 0.94 |
| `PBJ_narrow` | ⚠️ 12/12 evening re-run | [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv) | · | · | · | · | · | · | 1.00 | 1.00 |
| `BJ` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 1.00 | 1.00 | · | · |
| `PBJ_half` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 1.00 | 0.99 | · | · |
| `Sweep` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 0.00 | 0.37 | 1.00 | 1.00 | 1.00 | 1.00 |
| `AJ` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 0.00 | 0.24 | 1.00 | 1.00 | 1.00 | 1.00 |
| `Random` | ✅ 12/12 evening, run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 0.00 | 0.84 | 1.00 | 1.00 | 1.00 | 1.00 |
| `BJ` | ✅ 12/13, run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | · | · | · | · | 1.00 | 1.00 | · | · |
| `Pulse` | ✅ 12/13, run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | 0.78 | 0.76 | 0.90 | 1.00 | 1.00 | 1.00 | 1.00 | 1.00 |
<!-- END gen:rf4_sync -->

- **The 12/12 afternoon `BJ`/`PBJ` session** (stc, `run_33`) ⚠️: late in the session an external signal appeared at 905 MHz, and the last clean control could barely synchronize ([4.5](#45-rf-clean-controls-and-consistency-checks)). The late points, especially `PBJ_narrow` +20 and +25 dB, are affected; the earlier points still show the trend. `BJ` and `PBJ_half` at +10 and +15 dB were measured again on 12/12 evening with the same seed (anchor points in `run_35`), and `BJ` +10 and +15 dB once more on 12/13 (anchor points in `run_37`); both are ✅ rows.
- In RF the jammer is on only while the OFDM burst is sent (aligned with the frame). In SIM and REC it covers the whole receive window.
- `Pulse` −10 dB and −5 dB triggered the transmitter's anti-clipping back-off (mean 5.60 dB and 0.78 dB). Both channels are scaled down by the same factor, so the SIR is unchanged; all other points had no back-off.

### 4.4 Actual SIR at the RF receiver

**Method.** For the same jammer and nominal SIR, compare the excess error power on the 48 data tones (per-tone EVM² minus the clean value) between RF and REC. Because the REC SIR is exact, the ratio REC / RF in dB is the offset between the nominal SIR and the SIR at the receiver. Only points where RF decoded at least 90 frames and REC error is clearly above clean are used.

<!-- BEGIN gen:offset4 -->
| Jammer | Median offset | Per point (nominal SIR: offset dB) | Data |
|---|---|---|---|
| `AJ` | +4.41 dB | +10: 4.58, +15: 4.12, +20: 4.41 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `BJ` | +4.16 dB | +10: 4.14, +15: 4.18 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `PBJ_half` | +4.33 dB | +10: 4.48, +15: 4.19 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `Random` | +4.28 dB | +10: 5.49, +15: 4.28, +20: 4.01 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `Sweep` | +4.78 dB | +10: 6.80, +15: 4.78, +20: 4.25 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `BJ` | +6.66 dB | +10: 6.75, +15: 6.56 | [`rf_pulse_sir_offset.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_sir_offset.csv) |
| `Pulse` | +7.42 dB | 0: 10.26, +5: 4.57 | [`rf_pulse_sir_offset.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_sir_offset.csv) |
<!-- END gen:offset4 -->

A positive offset means **the SIR at the receiver is higher than the nominal SIR**. On 12/12 evening (liftleaf) it was about +4.2 to +4.8 dB; on 12/13 (stc) about +6.7 to +7.4 dB. The offset depends on the antenna setup of the day, so one day's offset can't be applied to another day's data.

### 4.5 RF clean controls and consistency checks

Includes the 16-QAM sessions.

<!-- BEGIN gen:controls -->
| Session | Control | Sync | BER | FER | MER (dB) | Consistency check |
|---|---|---|---|---|---|---|
| 4-QAM BJ/PBJ (12/12 afternoon) | `ctrl_pre_4qam` | 0.94 | 5.3e-03 | 0.08 | 15.60 | ⚠️ see note |
| 4-QAM BJ/PBJ (12/12 afternoon) | `ctrl_post_4qam` | 0.01 | 0 | 0.99 | 20.57 | ⚠️ see note |
| 4-QAM PBJ_narrow re-run (12/12 evening) | `ctrl_pre_4qam` | 1.00 | 0 | 0.00 | 22.64 | ⚠️ see note |
| 4-QAM PBJ_narrow re-run (12/12 evening) | `ctrl_post_4qam` | 0.97 | 0 | 0.03 | 22.56 | ⚠️ see note |
| 4-QAM Sweep/AJ/Random (12/12 evening) | `ctrl_pre_4qam` | 1.00 | 0 | 0.00 | 22.09 | ✅ |
| 4-QAM Sweep/AJ/Random (12/12 evening) | `ctrl_mid_4qam` | 1.00 | 0 | 0.00 | 22.78 | ✅ |
| 4-QAM Sweep/AJ/Random (12/12 evening) | `ctrl_post_4qam` | 1.00 | 0 | 0.00 | 22.39 | ✅ |
| 4-QAM Pulse (12/13) | `ctrl_pre_4qam` | 1.00 | 0 | 0.00 | 23.81 | ✅ |
| 4-QAM Pulse (12/13) | `ctrl_mid_4qam` | 1.00 | 0 | 0.00 | 23.49 | ✅ |
| 4-QAM Pulse (12/13) | `ctrl_post_4qam` | 1.00 | 0 | 0.00 | 23.69 | ✅ |
| 16-QAM (12/13) | `ctrl_pre_16qam` | 1.00 | 2.7e-05 | 0.13 | 23.52 | ✅ |
| 16-QAM (12/13) | `ctrl_mid_16qam` | 1.00 | 3.7e-05 | 0.13 | 23.40 | ✅ |
| 16-QAM (12/13) | `ctrl_post_16qam` | 1.00 | 2.7e-05 | 0.10 | 23.60 | ✅ |
| 16-QAM added later (12/22) | `ctrl_pre_AJ_16qam` | 1.00 | 1.2e-04 | 0.20 | 20.92 | ⚠️ see note |
| 16-QAM added later (12/22) | `ctrl_post_AJ_16qam` | 0.99 | 6.3e-05 | 0.21 | 20.83 | ⚠️ see note |
| 16-QAM added later (12/22) | `ctrl_pre_PBJ_half_16qam` | 1.00 | 2.4e-04 | 0.19 | 20.44 | ⚠️ see note |
| 16-QAM added later (12/22) | `ctrl_post_PBJ_half_16qam` | 0.98 | 8.0e-05 | 0.29 | 20.62 | ⚠️ see note |
| 16-QAM added later (12/22) | `ctrl_pre_Random_16qam` | 0.99 | 5.3e-05 | 0.17 | 21.20 | ⚠️ see note |
| 16-QAM added later (12/22) | `ctrl_post_Random_16qam` | 1.00 | 8.0e-05 | 0.26 | 20.94 | ⚠️ see note |
<!-- END gen:controls -->

- **12/12 afternoon**: `ctrl_post` could barely synchronize because of an external signal at 905 MHz, so the check did not pass.
- **12/12 evening `PBJ_narrow` re-run**: the two controls differ by only 0.08 dB in MER, but `ctrl_post` missed 3 frames (FER 0.03 > 0.01), so the check fails by rule. Both measured points have 100% sync, and the data is usable.

---

## 5. 16-QAM: seven jammers

### 5.1 SIM

Genie-timing BER. Ethan, 12/15, 100 frames, SNR 31.9 dB (the measured 16-QAM baseline).

<!-- BEGIN gen:sim16 -->
| Jammer | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|
| `BJ` | 4.6e-01 | 3.4e-01 | 2.0e-01 | 8.2e-02 | 1.2e-02 | 1.1e-04 | 0 |
| `PBJ_narrow` | 2.2e-01 | 9.6e-02 | 6.6e-02 | 4.4e-02 | 2.5e-02 | 8.7e-03 | 8.3e-04 |
| `PBJ_half` | 3.7e-01 | 2.8e-01 | 1.8e-01 | 8.3e-02 | 2.7e-02 | 2.2e-03 | 6.3e-06 |
| `Sweep` | 3.4e-01 | 2.2e-01 | 1.3e-01 | 6.5e-02 | 2.4e-02 | 5.3e-03 | 2.2e-04 |
| `AJ` | 3.7e-01 | 2.8e-01 | 1.7e-01 | 8.3e-02 | 2.7e-02 | 2.7e-03 | 1.3e-05 |
| `Random` | 4.0e-01 | 2.9e-01 | 1.7e-01 | 8.2e-02 | 2.8e-02 | 4.0e-03 | 4.4e-05 |
| `Pulse` | 1.0e-01 | 5.1e-02 | 2.1e-02 | 4.9e-03 | 3.1e-04 | 0 | 0 |
<!-- END gen:sim16 -->

### 5.2 REC

Genie-timing BER. stc, 12/13, 100 frames.

<!-- BEGIN gen:rec16 -->
| Jammer | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|
| `BJ` | 4.6e-01 | 3.5e-01 | 2.0e-01 | 9.0e-02 | 1.6e-02 | 9.6e-04 | 1.1e-04 |
| `PBJ_narrow` | 2.3e-01 | 9.8e-02 | 6.7e-02 | 4.4e-02 | 2.4e-02 | 9.4e-03 | 1.3e-03 |
| `PBJ_half` | 3.7e-01 | 2.8e-01 | 1.8e-01 | 8.6e-02 | 2.9e-02 | 3.6e-03 | 2.2e-04 |
| `Sweep` | 3.5e-01 | 2.2e-01 | 1.4e-01 | 7.0e-02 | 2.6e-02 | 6.5e-03 | 5.5e-04 |
| `AJ` | 3.8e-01 | 2.8e-01 | 1.8e-01 | 8.4e-02 | 2.9e-02 | 3.8e-03 | 2.0e-04 |
| `Random` | 4.0e-01 | 2.8e-01 | 1.8e-01 | 8.6e-02 | 3.6e-02 | 5.5e-03 | 3.7e-04 |
| `Pulse` | 1.1e-01 | 6.0e-02 | 2.3e-02 | 6.5e-03 | 5.6e-04 | 7.4e-05 | 4.6e-05 |
<!-- END gen:rec16 -->

### 5.3 RF

`practical` BER and FER at nominal SIR. stc recorded four jammers on 12/13 and added `PBJ_half`, `AJ` and `Random` on 12/22.

<!-- BEGIN gen:rf16 -->
| Jammer | Recorded | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB |
|---|---|---|---|---|---|---|
| `BJ` | 12/13 | · | 6.8e-02<br>FER 1.00 | 8.0e-03<br>FER 1.00 | 3.1e-04<br>FER 0.78 | 6.9e-05<br>FER 0.20 |
| `PBJ_narrow` | 12/13 | · | 4.1e-02<br>FER 1.00 | 2.1e-02<br>FER 1.00 | 6.4e-03<br>FER 1.00 | 6.3e-04<br>FER 1.00 |
| `PBJ_half` | 12/22 | · | 1.2e-01<br>FER 1.00 | 5.7e-02<br>FER 1.00 | 1.4e-02<br>FER 1.00 | 9.0e-04<br>FER 1.00 |
| `Sweep` | 12/13 | · | 5.6e-02<br>FER 1.00 | 2.0e-02<br>FER 1.00 | 4.4e-03<br>FER 1.00 | 2.3e-04<br>FER 0.95 |
| `AJ` | 12/22 | · | 1.2e-01<br>FER 1.00 | 5.7e-02<br>FER 1.00 | 1.3e-02<br>FER 1.00 | 1.5e-03<br>FER 1.00 |
| `Random` | 12/22 | · | 1.4e-01<br>FER 1.00 | 6.0e-02<br>FER 1.00 | 1.0e-02<br>FER 1.00 | 1.1e-03<br>FER 0.99 |
| `Pulse` | 12/13 | 1.7e-02<br>FER 1.00 | 8.9e-03<br>FER 1.00 | 2.5e-04<br>FER 0.91 | 5.8e-05<br>FER 0.18 | · |

Data: [`rf_16qam_all7.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7.csv)
<!-- END gen:rf16 -->

**⚠️ The two recording days had different link conditions.** `BJ`, `PBJ_narrow`, `Sweep` and `Pulse` were recorded on 12/13 (3 controls agree, MER 23.4–23.6 dB). `PBJ_half`, `AJ` and `Random` were recorded on 12/22 (6 controls agree with each other, MER 20.4–21.2 dB, spread 0.76 dB, lowest sync 98.0%). The 12/22 clean link was about 2.5–3 dB weaker than on 12/13. When `run_39c` evaluates both days together, the control MER differs by 3.2 dB, more than the 1 dB rule, so `rf_16qam_all7.csv` is marked `valid_run = false`. This does **not** mean the data is wrong. Within one day the jammers can be compared directly; across days (for example 12/22 `AJ` against 12/13 `BJ` at the same nominal SIR), remember that the 12/22 link was weaker to begin with. stc also lowered the pre-run control threshold of `run_39_16qam_one` from 99% to 98.5% sync. A clean 16-QAM link already has FER around 0.10–0.29 ([4.5](#45-rf-clean-controls-and-consistency-checks)), so FER does not reach 0 even at high SIR. The original 12/13-only evaluation of four jammers is in [`rf_16qam.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam.csv).

### 5.4 Actual SIR at the 16-QAM RF receiver

All seven jammers, from `run_39c`:

<!-- BEGIN gen:offset16 -->
| Jammer | Median offset | Per point (nominal SIR: offset dB) | Data |
|---|---|---|---|
| `AJ` | +2.47 dB | +10: 2.45, +15: 2.50 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `BJ` | +7.36 dB | +5: 7.15, +10: 7.40, +15: 7.36 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `PBJ_half` | +2.53 dB | +10: 2.92, +15: 2.15 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `PBJ_narrow` | +7.56 dB | +15: 7.56 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `Pulse` | +5.54 dB | 0: 9.32, +5: 1.75 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `Random` | +4.35 dB | +10: 4.35, +15: 4.39, +20: 1.87 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `Sweep` | +7.44 dB | +10: 7.80, +15: 7.08 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
<!-- END gen:offset16 -->

In `PBJ_narrow` +10 dB, frame 100 on the REC side is a single outlier with MER −18.86 dB (`E_rec = 61.68`). `run_39c` now drops such frames with an `E_rec < 6 * E_nom` guard (`used = 0`). After that, the `PBJ_narrow` offset is +7.56 dB, in line with `BJ` (+7.36 dB) and `Sweep` (+7.44 dB) from the same day (12/13). The `Pulse` offsets still vary widely between points.

---

## 6. Theory vs measurement

Each topic below goes from a short derivation to the SIM / REC check and the RF measurement. The numbers come from the CSVs in the sections cited.

### 6.1 Concentrating jammer energy: the convexity crossover

**Derivation.** Fix the frame-average SIR, $\overline{\text{SIR}} = P_S/P_J$, and the noise power $\sigma_w^2$. If the jammer occupies only a fraction $\alpha$ of the resources (in frequency $\alpha = \rho$, in time $\alpha = d$), the jammed resources see $\gamma_{\text{hit}} = P_S / (\sigma_w^2 + P_J/\alpha)$ and the average BER is

$$\overline{P}_b(\alpha) = \alpha\, f(\gamma_{\text{hit}}) + (1-\alpha)\, f(\text{SNR}_0)$$

where $f(\gamma) \propto Q(\sqrt{c_M \gamma})$ ($c_4 = 1$ for 4-QAM, $c_{16} = 1/5$ for 16-QAM) is convex at high SINR and saturates near 1/2 at low SINR. Therefore:

1. **Low SIR**: the jammed part is already saturated, $\overline{P}_b \le 0.5\,\alpha$, so `PBJ` and `Pulse` do less damage than `BJ`.
2. **Medium-to-high SIR**: under `BJ` every symbol is already past the waterfall, while concentration leaves a local SINR of only $\alpha \cdot \overline{\text{SIR}}$. `PBJ` and `Pulse` do more damage, so the curves cross.
3. **16-QAM**: its squared minimum distance is 1/5 of 4-QAM's (−6.99 dB), so the crossover should move up by about 7 dB.
4. **`AJ`** (ρ = 0.5, power split 1:2 inside the band) and **`PBJ_half`** (ρ = 0.5, uniform) cover the same tones and should give almost the same BER.

**Measurement.**

- **Crossover**: in 4-QAM SIM and REC, `BJ` and `PBJ_narrow` (ρ = 7/48) cross near 6 dB; in 16-QAM near 13.5 dB, a shift of about 7.5 dB. 16-QAM RF ([5.3](#53-rf)): at nominal +5 dB `BJ` (6.8e-2) is worse than `PBJ_narrow` (4.1e-2); at +10 / +15 / +20 dB the order flips and `PBJ_narrow` gives 2.7× / 20.6× / 9.2× the BER of `BJ`.
- **Pulse duty at equal average power** (RF, frame average +10 dB, [7.5](#75-pulse_4qam-pulse-and-the-duty-cycle-sweep)): as the duty goes 100% → 50% → 25% → 10% → 5%, BER goes 1.9e-4 → 1.5e-3 → 3.7e-3 → 7.5e-3 → 8.5e-3. The same total energy packed into 5% of the time gives about 46× the BER.
- **`AJ` vs `PBJ_half`**: almost identical in SIM, REC and RF, for both 4-QAM and 16-QAM (16-QAM RF at +10 / +15 dB: `AJ` 5.7e-2 / 1.3e-2, `PBJ_half` 5.7e-2 / 1.4e-2), consistent with Kaplan (2020).

### 6.2 Sweep speed across the 64 µs FFT window

**Derivation.** Each OFDM symbol is demodulated with an FFT window of $T_u = N_{\text{FFT}}/f_s = 64\ \mu\text{s}$. A chirp with instantaneous bandwidth $B_0 = 100$ kHz that sweeps $B_{\text{ofdm}} = 812.5$ kHz in a period $T_{\text{sw}}$ covers, within one window, roughly

$$B_{\text{eff}}(T_{\text{sw}}) \approx \min\!\left(B_{\text{ofdm}},\ B_0 + B_{\text{ofdm}}\,\frac{T_u}{T_{\text{sw}}}\right)$$

A slow sweep ($T_{\text{sw}} \gg T_u$) looks like the narrowband `PBJ_narrow` within each symbol; a fast sweep ($T_{\text{sw}} \le T_u$) spreads its energy over all subcarriers, like `BJ`. Combined with 6.1: sweeping faster makes BER **worse at low SIR and better at medium-to-high SIR**.

**Measurement** (`sweep_speed_sim_rec_rf.csv`, [7.4](#74-sweep_aj_random_4qam-sweep-aj-random-and-sweep-speed)):

| Condition | 20000 µs | 1000 µs | 250 µs | 100 µs | 50 µs | 20 µs | Slow → fast |
|---|---:|---:|---:|---:|---:|---:|---|
| SIM 0 dB (genie BER) | 0.126 | 0.158 | 0.229 | 0.257 | 0.277 | 0.254 | about 2.2× worse (close to `BJ`'s 0.258) |
| REC 0 dB (genie BER) | 0.136 | 0.148 | 0.231 | 0.267 | 0.275 | 0.258 | about 2.0× worse |
| SIM +15 dB (genie BER) | 3.2e-3 | 2.5e-3 | 7.0e-4 | 4.8e-5 | 3.0e-5 | 9.1e-6 | about 350× better |
| REC +15 dB (genie BER) | 3.6e-3 | 2.9e-3 | 8.5e-4 | 9.0e-5 | 3.4e-5 | 1.7e-5 | about 210× better |
| RF nominal +5 dB (`practical` BER) | 2.0e-2 | 1.7e-2 | 1.1e-2 | 5.2e-3 | 3.5e-3 | 3.4e-3 | about 5.8× better |
| RF nominal +10 dB (`practical` BER / FER) | 1.9e-3 / 1.00 | 1.9e-3 / 1.00 | 3.6e-4 / 0.96 | 3.4e-5 / 0.24 | 2.8e-4 / 0.21 | 4.4e-5 / 0.05 | BER about 44× better, FER about 20× better |

### 6.3 Protocol-aware weak spots: STS vs LTS vs pilots

**Derivation.** A frame has 8,320 samples: STS 160 + LTS 160 + 100 data symbols (8,000).

1. **The STS coarse synchronization is robust.** Its autocorrelation sums over a window of $L = 128$ samples, which gives about $10\log_{10}128 \approx 21$ dB of processing gain against uncorrelated wideband jamming.
2. **The LTS is a single point of failure.** The channel estimate averages only 2 symbols (about 3 dB of gain), $\hat H(k) = H(k) + \frac{J_1(k) + J_2(k)}{2X(k)}$, and this error is then used to equalize all 100 data symbols. Jamming 160/8320 = 1.92% of the time (17.2 dB less energy) can ruin the whole frame.
3. **Pilot phase tracking.** Each symbol estimates its common phase from the 4 pilots, $\hat\phi_m = \arg\sum_p Y_m(p)\,P(p)^* / \hat H(p)$. `Pilot_only` puts all its power on the 4 pilots (13× = 52/4 the per-tone power of `BJ`, +11.1 dB), and the resulting phase error rotates all 48 data subcarriers, none of which is jammed.

**Measurement** (`rf_targeted.csv`, [7.6](#76-preamble_pilot_4qam-preamble-pilot-and-spoofing-attacks)):

- At nominal 0 / +5 dB, `STS_only` has sync 0.97 / 0.97 and BER 0. `LTS_only` has sync of only 0.01 / 0.11, close to full-frame `BJ_all` (0.00 / 0.07), with 1/52 of its energy.
- At +5 dB, `Pilot_only` has BER 2.0e-1: about 5× `PBJ_data_only` (3.7e-2) and about 32× `Payload_only` (6.1e-3). At +10 dB, `BJ_all` has no errors while `Pilot_only` still has 3.1e-2. The constellation in `05_4Panel_Anatomy_Pilot_only.png` ([7.9](#79-report-figures-for-the-report-and-slides)) shows the points rotating around the circle.
- The 12/26 follow-ups: the damage from `Pilot_only` grows with residual CFO ([7.10](#710-cfo_pilot_4vs16-residual-cfo-and-pilot_only)); when only some pilots are jammed, Blind MRC removes most errors, but it can't help when all 4 are jammed ([7.11](#711-pilot_count_1to4-how-many-pilots-are-jammed-and-blind-pilot-defenses)).

### 6.4 Disguised waveforms: the `Spoof_STS` comb

**Derivation.** In the 64-FFT, the STS uses only subcarriers that are multiples of 4, $\{\pm4, \pm8, \pm12, \pm16, \pm20, \pm24\}$ (12 tones). All of them are data subcarriers; none is a pilot. A repeated STS keeps the fake time-domain periodicity, so the synchronizer triggers as usual, while all the jammer power lands on those 12 tones: 52/12 = 4.33× the per-tone power of `BJ` (+6.4 dB).

**Measurement** (`rf_targeted.csv`, [7.6](#76-preamble_pilot_4qam-preamble-pilot-and-spoofing-attacks)): `Spoof_STS` keeps sync at 1.00 from 0 to +25 dB (the trigger gate never rejects it). At +10 dB, `BJ_all` and `Preamble_all` cause no errors, yet `Spoof_STS` gives BER 1.5e-2 and MER 7.7 dB. The per-subcarrier BER in `08_4Panel_Anatomy_Spoof_STS.png` peaks only on those 12 tones; the other 36 data tones have no errors.

### 6.5 Subcarrier interleaving: no help for classical OFDM, real help for OFDM-IM

**Derivation.**

1. **Classical OFDM without channel coding**: each subcarrier is decided on its own, so permuting subcarriers changes where errors appear, not the average BER.
2. **OFDM-IM with (n, k) = (4, 3) and 4-QAM**: each group of 4 subcarriers activates 3 and carries $\lfloor\log_2\binom{4}{3}\rfloor + 3 \cdot 2 = 8$ bits, the same as 4 × 2 = 8 bits for 4-QAM (9,600 bits per frame). Active subcarriers are scaled by $\sqrt{4/3}$, so the average power is the same (1.25 dB more per active tone). The joint ML detector decides a whole group at once. With contiguous groups, the 7-tone-wide `PBJ_narrow` covers whole groups; stride-12 interleaving (`im_perm`: $[b, b+12, b+24, b+36]$) makes a narrowband jammer up to 12 tones wide hit at most 1 tone per group, and the other 3 help decide it correctly.
3. **Limit**: when the jammer is strong (low SIR), one jammed subcarrier is enough to get the index wrong, which costs several bits at once. OFDM-IM is then worse than classical OFDM (the SJR threshold in Kaplan's work).

**Measurement.**

- **SIM, AWGN** (`sim_ofdm_im_interleave.csv`, [7.8](#78-ofdm_im-ofdm-with-index-modulation)): at `PBJ_narrow` +15 dB, classical 5.3e-3; OFDM-IM contiguous 7.6e-3, interleaved 3.2e-3 (about 2.4× better than contiguous and 1.7× better than classical). At +20 dB, interleaved OFDM-IM 1.6e-5 vs classical 1.0e-4 (about 6.7×). In `12_Visual_Interleaving_Classical_vs_OFDMIM.png`, classical OFDM has almost the same BER with and without interleaving.
- **SIM, 6-tap Rayleigh fading** (same file): the gain mostly disappears. At `PBJ_narrow` +15 dB, interleaved OFDM-IM 1.86e-2 vs classical 1.69e-2 (slightly worse); at +20 dB, 5.80e-3 vs 6.90e-3 (about 1.2× better).
- **RF** (`rf_ofdm_im_vs_lab5.csv`, 42 sessions, [7.8](#78-ofdm_im-ofdm-with-index-modulation)): `BJ` +10 dB: OFDM-IM BER 9.0e-5 vs classical 2.2e-4, FER 0.41 vs 0.81. `PBJ_narrow` +15 dB: 5.2e-4 vs 1.4e-3. `Pulse` +5 dB: 6.3e-6 (FER 0.03) vs 8.0e-4 (FER 1.00).
- **The low-SIR threshold is visible too**: at `Pulse` −10 to 0 dB and `PBJ_narrow` +5 dB, OFDM-IM has about 1.3–1.4× the BER of classical OFDM.
- **Live demo**, Demo 5 (`PBJ_narrow` +9 dB, 5-frame average): OFDM-IM had fewer errors in all 4 runs, by 1.4–2.5× ([7.12](#712-live_demo_5acts-the-5-minute-live-demo)).

### 6.6 Where the real USRP link differs from the model

1. **Two antennas, two paths.** The RF SIR is the digital setting at the transmitter (nominal). OFDM and jammer reach the USRP-2920 through two antennas with different gain and placement, so the SIR at the receiver has a fixed offset within a session: about +4.2 to +4.8 dB on 12/12 evening, +6.7 to +7.4 dB on 12/13, and +2.4 to +4.4 dB for the 12/22 16-QAM sessions ([4.4](#44-actual-sir-at-the-rf-receiver), [5.4](#54-actual-sir-at-the-16-qam-rf-receiver)). Plotted against the estimated receiver SIR, the RF points fall on the SIM and REC curves.
2. **The jammer is on only during the frame.** In SIM and REC the jammer fills the whole search window, and `practical` sync drops to zero at SIR ≤ 10 dB. In RF the jammer is sent together with the frame, and with the higher receiver SIR, frames still synchronize at nominal 5–10 dB.
3. **Anti-clipping back-off.** Mainly at `Pulse` −10 dB (in-burst jammer 10× the signal), `acq_txinject` scales both channels down together (5.6 dB). The signal ends up closer to the noise floor, but the SIR between the channels does not change.

---

## 7. Experiment details, data and figures

Each subsection is one experiment folder: `ofdm_interf/results/<experiment>/` holds the CSVs and figures; `ofdm_interf/data/<experiment>/` holds the raw captures ([8](#8-raw-captures)). Figure galleries are collapsed; click a gallery title to expand it.

### 7.1 `gates`: hardware checks and clean baseline

- **H0** (`run_01_hw_check`, transmits nothing): checks the toolboxes, both USRPs and RX streaming.
- **G3** (`run_10` records the clean link, `run_11` judges it): sync ≥ 99%, 4-QAM BER upper bound < 1e-4, MER spread across sessions ≤ 1 dB.
  - 12/12 afternoon (stc): PASS. 4-QAM sync 100%, BER 0, MER 22.3 dB; 16-QAM BER 3.85e-5, MER 22.3 dB.
  - 12/12 evening (liftleaf; `run_11` re-run offline on 12/22 gave the same result): 3 of 4 sessions pass. 4-QAM 19:53 has one frame with many errors (BER 1.88e-4, FER 0.01) and fails; 4-QAM 20:15 has BER 0 and passes; the two 16-QAM sessions have BER 3.02e-5 and 3.91e-5 and pass. MER spread across sessions: 4-QAM 0.89 dB, 16-QAM 0.07 dB, both pass.
  - `rf_baseline.mat` exists only on each member's own computer (not in Git).
- **G4** (`run_12_replay_check` and the RF evaluation scripts): each capture is replayed offline twice and must decode bit-for-bit the same; its SHA-256 is recorded. On 12/22 all 33 captures on liftleaf's computer replayed bit-exact, with SHA-256 matching the list.

<!-- BEGIN gen:gates -->
| H0 (no transmission) | Data | Result | RX 30 blocks |
|---|---|---|---|
| Latest (stc 2026-12-22) | [`hw_check.csv`](ofdm_interf/results/gates/hw_check.csv) | ✅ PASS | 30 valid, 0 empty, 0 overflow, noise rms 8.90e-05, peak 3.19e-04 |
| 2026-12-12 evening (liftleaf) | [`hw_check_rerun_20261212.csv`](ofdm_interf/results/gates/hw_check_rerun_20261212.csv) | ✅ PASS | 30 valid, 0 empty, 0 overflow, noise rms 8.61e-05, peak 3.82e-04 |

| G4 checksum list | Data | Files | Size | Bit-exact replay |
|---|---|---|---|---|
| 12/12 afternoon clean (stc) | [`capture_checksums.csv`](ofdm_interf/results/gates/capture_checksums.csv) | 2 | 44 MB | 2/2 |
| 12/12 evening clean (liftleaf) | [`capture_checksums_rerun_20261212.csv`](ofdm_interf/results/gates/capture_checksums_rerun_20261212.csv) | 4 | 80 MB | 4/4 |
| PBJ_narrow re-run | [`capture_checksums_rf_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/capture_checksums_rf_20261212.csv) | 4 | 80 MB | (SHA-256 only) |
| Sweep/AJ/Random RF | [`capture_checksums_rf_20261212.csv`](ofdm_interf/results/sweep_aj_random_4qam/capture_checksums_rf_20261212.csv) | 25 | 498 MB | (SHA-256 only) |
| Pulse RF | [`capture_checksums_rf_pulse_20261213.csv`](ofdm_interf/results/pulse_4qam/capture_checksums_rf_pulse_20261213.csv) | 13 | 283 MB | 13/13 |
| 16-QAM RF (12/13) | [`capture_checksums_rf_16qam_20261213.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_20261213.csv) | 19 | 423 MB | 19/19 |
| 16-QAM RF, all 7 (12/13 + 12/22) | [`capture_checksums_rf_16qam_all7_20261222.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_all7_20261222.csv) | 37 | 811 MB | 37/37 |
| CFO + Pilot_only RF (12/26) | [`capture_checksums_cfo_pilot_20261226.csv`](ofdm_interf/results/cfo_pilot_4vs16/capture_checksums_cfo_pilot_20261226.csv) | 48 | — | 48/48 |
| Pilot count RF (12/26) | [`capture_checksums_pilot_count_20261226.csv`](ofdm_interf/results/pilot_count_1to4/capture_checksums_pilot_count_20261226.csv) | 20 | — | 20/20 |
<!-- END gen:gates -->

Data: <!-- BEGIN gen:csv:gates -->
[`capture_checksums.csv`](ofdm_interf/results/gates/capture_checksums.csv), [`capture_checksums_rerun_20261212.csv`](ofdm_interf/results/gates/capture_checksums_rerun_20261212.csv), [`hw_check.csv`](ofdm_interf/results/gates/hw_check.csv), [`hw_check_rerun_20261212.csv`](ofdm_interf/results/gates/hw_check_rerun_20261212.csv)
<!-- END gen:csv:gates -->

### 7.2 `bjpbj_4qam`: BJ, PBJ_narrow, PBJ_half

- **Jammers** (`common/bjpbj_scenarios.m`): `BJ` full-band noise; `PBJ_narrow` 100 kHz centered at +218.75 kHz (7 data tones, no pilot); `PBJ_half` the whole lower half of the band (24 data tones, covering the −21 and −7 pilots).
- **SIM** (`run_22`; first made by Ethan on 12/11, re-run on 12/12 and 12/22 with identical numbers): SIR −5:5:25 dB, 200 frames per point, seed0 2200, SNR 30 dB / CFO 0 (the defaults used before a baseline existed).
- **REC** (`run_23`): stc, 12/12 afternoon, 100 frames; liftleaf, 12/12 evening, 99 frames (`rec_bjpbj_rerun_20261212.csv`).
- **RF** (`run_33` records, `run_34` evaluates; stc, 12/12 afternoon): 20 sessions (18 jammed points plus a control before and after). ⚠️ The consistency check did not pass because of an external signal at 905 MHz late in the session ([4.3](#43-rf-over-the-air), [4.5](#45-rf-clean-controls-and-consistency-checks)).
- **Figures**: `run_22`, `run_23` and `run_34` only display their figures and don't save them, so this experiment has no committed figures.
- **Raw captures**: `data/bjpbj_4qam/` (on stc's computer; not yet indexed).

Data: <!-- BEGIN gen:csv:bjpbj_4qam -->
[`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv), [`rec_bjpbj_rerun_20261212.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj_rerun_20261212.csv), [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv), [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv)
<!-- END gen:csv:bjpbj_4qam -->

### 7.3 `pbj_narrow_rerun_4qam`: PBJ_narrow +20 / +25 dB re-run

liftleaf, 12/12 evening. In the afternoon, `PBJ_narrow` +20 and +25 dB hardly synchronized (sync 0.05 and 0). In the evening they were measured again with **the same settings, labels and seed**: both points reached 100% sync, with BER 1.0e-6 and 0 ([4.3](#43-rf-over-the-air)). To rebuild the CSV, put the 4 captures in `data/bjpbj_4qam/` and run `run_34` (checked on 12/22 to reproduce every column). Raw captures: `data/pbj_narrow_rerun_4qam/` (4 files, with `MANIFEST.csv`).

Data: <!-- BEGIN gen:csv:pbj_narrow_rerun_4qam -->
[`capture_checksums_rf_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/capture_checksums_rf_20261212.csv), [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv)
<!-- END gen:csv:pbj_narrow_rerun_4qam -->

### 7.4 `sweep_aj_random_4qam`: Sweep, AJ, Random, and sweep speed

- **Jammers**: `Sweep` is 100 kHz noise whose center sweeps the 52 active subcarriers (812.5 kHz) once per 1 ms (Schösser et al.). `AJ` follows Kaplan's AJ2: amplitude √(2/3) on −26 to −14, √(4/3) on −13 to −1, 0 elsewhere (ρ = 0.5). `Random` hits each active subcarrier of each OFDM symbol with probability 0.25 (Yun et al.).
- **SIM** (`run_24`): same settings as `run_22` (200 frames, SNR 30 dB / CFO 0). **REC** (`run_25`): liftleaf's 12/12 evening clean capture, 99 frames.
- **RF** (`run_35` records, `run_36` evaluates; liftleaf, 12/12 evening): 22 jammed sessions (three jammers × SIR 0:5:25 dB, plus `BJ` and `PBJ_half` anchors at +10 and +15 dB with `run_33`'s seed) and 3 clean controls (before, middle, after), in an order shuffled with a fixed seed. `valid_run = true`.
- **Raw captures**: `data/sweep_aj_random_4qam/` (25 files, with `MANIFEST.csv` and the session log).
- **Sweep speed** (`run_46` records, `run_46b` evaluates; stc, 12/22): the sweep period $T_{\text{sw}} \in \{20, 50, 100, 250, 1000, 20000\}\ \mu\text{s}$ spans the FFT window $T_u = 64\ \mu\text{s}$ and the frame length of 8.32 ms. SIM and REC with 80 frames per point, plus 14 RF sessions. Theory and discussion in [6.2](#62-sweep-speed-across-the-64-µs-fft-window).

<!-- BEGIN gen:sweep_speed -->
| Condition (sweep period T_sw) | 20 μs | 50 μs | 100 μs | 250 μs | 1 ms | 20 ms |
|---|---|---|---|---|---|---|
| SIM SIR 0 dB | 2.5e-01 | 2.8e-01 | 2.6e-01 | 2.3e-01 | 1.6e-01 | 1.3e-01 |
| SIM SIR +10 dB | 6.2e-03 | 7.1e-03 | 9.8e-03 | 1.7e-02 | 2.3e-02 | 2.4e-02 |
| SIM SIR +15 dB | 9.1e-06 | 3.0e-05 | 4.8e-05 | 7.0e-04 | 2.5e-03 | 3.2e-03 |
| REC SIR 0 dB | 2.6e-01 | 2.8e-01 | 2.7e-01 | 2.3e-01 | 1.5e-01 | 1.4e-01 |
| REC SIR +10 dB | 5.8e-03 | 7.2e-03 | 9.8e-03 | 1.6e-02 | 2.1e-02 | 2.5e-02 |
| REC SIR +15 dB | 1.7e-05 | 3.4e-05 | 9.0e-05 | 8.5e-04 | 2.9e-03 | 3.6e-03 |
| RF OTA Nominal +5 dB | 3.4e-03<br>sync 0.85 | 3.5e-03<br>sync 0.86 | 5.2e-03<br>sync 0.89 | 1.1e-02<br>sync 0.88 | 1.7e-02<br>sync 0.79 | 2.0e-02<br>sync 0.84 |
| RF OTA Nominal +10 dB | 4.4e-05<br>sync 1.00 | 2.8e-04<br>sync 1.00 | 3.4e-05<br>sync 1.00 | 3.6e-04<br>sync 1.00 | 1.9e-03<br>sync 1.00 | 1.9e-03<br>sync 1.00 |

RF clean controls (2 clean sessions): sync 1.00, BER 0, MER 22.87–22.97 dB (spread 0.09 dB ✅). Data: [`sweep_speed_sim_rec_rf.csv`](ofdm_interf/results/sweep_aj_random_4qam/sweep_speed_sim_rec_rf.csv)
<!-- END gen:sweep_speed -->

Data: <!-- BEGIN gen:csv:sweep_aj_random_4qam -->
[`capture_checksums_rf_20261212.csv`](ofdm_interf/results/sweep_aj_random_4qam/capture_checksums_rf_20261212.csv), [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv), [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv), [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv), [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv), [`sweep_speed_sim_rec_rf.csv`](ofdm_interf/results/sweep_aj_random_4qam/sweep_speed_sim_rec_rf.csv)
<!-- END gen:csv:sweep_aj_random_4qam -->

SIM figures (`run_24`):

<!-- BEGIN gen:figs:sweep_aj_random_4qam/figures/sim -->
<details><summary>9 figures: <code>results/sweep_aj_random_4qam/figures/sim/</code> (click to expand)</summary>

**01_SIM_BER_vs_SIR_genie_timing_+_theory.png**

![01_SIM_BER_vs_SIR_genie_timing_+_theory.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/01_SIM_BER_vs_SIR_genie_timing_+_theory.png)

**02_SIM_FER_practical.png**

![02_SIM_FER_practical.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/02_SIM_FER_practical.png)

**03_SIM_FER_genie_timing.png**

![03_SIM_FER_genie_timing.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/03_SIM_FER_genie_timing.png)

**04_SIM_sync_success_rate_practical_.png**

![04_SIM_sync_success_rate_practical_.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/04_SIM_sync_success_rate_practical_.png)

**05_SIM_per-tone_BER_at_SIR_10_dB.png**

![05_SIM_per-tone_BER_at_SIR_10_dB.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/05_SIM_per-tone_BER_at_SIR_10_dB.png)

**06_SIM_BER_genie_timing_all_scenarios.png**

![06_SIM_BER_genie_timing_all_scenarios.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/06_SIM_BER_genie_timing_all_scenarios.png)

**07_SIM_BER_practical_all_scenarios.png**

![07_SIM_BER_practical_all_scenarios.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/07_SIM_BER_practical_all_scenarios.png)

**08_SIM_FER_practical_all_scenarios.png**

![08_SIM_FER_practical_all_scenarios.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/08_SIM_FER_practical_all_scenarios.png)

**09_SIM_sync_success_rate_practical_all_scenarios.png**

![09_SIM_sync_success_rate_practical_all_scenarios.png](ofdm_interf/results/sweep_aj_random_4qam/figures/sim/09_SIM_sync_success_rate_practical_all_scenarios.png)

</details>
<!-- END gen:figs:sweep_aj_random_4qam/figures/sim -->

REC figures (`run_25`):

<!-- BEGIN gen:figs:sweep_aj_random_4qam/figures/rec -->
<details><summary>8 figures: <code>results/sweep_aj_random_4qam/figures/rec/</code> (click to expand)</summary>

**01_REC_recorded_IQ_BER_practical.png**

![01_REC_recorded_IQ_BER_practical.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/01_REC_recorded_IQ_BER_practical.png)

**02_REC_recorded_IQ_FER_practical.png**

![02_REC_recorded_IQ_FER_practical.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/02_REC_recorded_IQ_FER_practical.png)

**03_REC_recorded_IQ_BER_genie_timing.png**

![03_REC_recorded_IQ_BER_genie_timing.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/03_REC_recorded_IQ_BER_genie_timing.png)

**04_REC_recorded_IQ_FER_genie_timing.png**

![04_REC_recorded_IQ_FER_genie_timing.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/04_REC_recorded_IQ_FER_genie_timing.png)

**05_REC_sync_success_practical_.png**

![05_REC_sync_success_practical_.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/05_REC_sync_success_practical_.png)

**06_REC_EVM_genie_timing_.png**

![06_REC_EVM_genie_timing_.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/06_REC_EVM_genie_timing_.png)

**07_SIM_vs_REC_FER_practical.png**

![07_SIM_vs_REC_FER_practical.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/07_SIM_vs_REC_FER_practical.png)

**08_SIM_vs_REC_FER_genie_timing.png**

![08_SIM_vs_REC_FER_genie_timing.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rec/08_SIM_vs_REC_FER_genie_timing.png)

</details>
<!-- END gen:figs:sweep_aj_random_4qam/figures/rec -->

RF figures (`run_36`: SIM, REC and RF in one plot, and the estimated receiver SIR; `SweepSpeed_01` is from `run_46b`):

<!-- BEGIN gen:figs:sweep_aj_random_4qam/figures/rf -->
<details><summary>11 figures: <code>results/sweep_aj_random_4qam/figures/rf/</code> (click to expand)</summary>

**01_RF_dual-TX_FER_practical.png**

![01_RF_dual-TX_FER_practical.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/01_RF_dual-TX_FER_practical.png)

**02_RF_dual-TX_BER_practical.png**

![02_RF_dual-TX_BER_practical.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/02_RF_dual-TX_BER_practical.png)

**03_RF_dual-TX_FER_full_search.png**

![03_RF_dual-TX_FER_full_search.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/03_RF_dual-TX_FER_full_search.png)

**04_RF_dual-TX_BER_full_search.png**

![04_RF_dual-TX_BER_full_search.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/04_RF_dual-TX_BER_full_search.png)

**05_RF_dual-TX_sync_success_practical_.png**

![05_RF_dual-TX_sync_success_practical_.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/05_RF_dual-TX_sync_success_practical_.png)

**06_SIM_vs_REC_vs_RF_Sweep.png**

![06_SIM_vs_REC_vs_RF_Sweep.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/06_SIM_vs_REC_vs_RF_Sweep.png)

**07_SIM_vs_REC_vs_RF_AJ.png**

![07_SIM_vs_REC_vs_RF_AJ.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/07_SIM_vs_REC_vs_RF_AJ.png)

**08_SIM_vs_REC_vs_RF_Random.png**

![08_SIM_vs_REC_vs_RF_Random.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/08_SIM_vs_REC_vs_RF_Random.png)

**09_SIM_vs_REC_vs_RF_BJ.png**

![09_SIM_vs_REC_vs_RF_BJ.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/09_SIM_vs_REC_vs_RF_BJ.png)

**10_SIM_vs_REC_vs_RF_PBJ_half.png**

![10_SIM_vs_REC_vs_RF_PBJ_half.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/10_SIM_vs_REC_vs_RF_PBJ_half.png)

**SweepSpeed_01_SIM_REC_OTA_PhaseTransition.png**

![SweepSpeed_01_SIM_REC_OTA_PhaseTransition.png](ofdm_interf/results/sweep_aj_random_4qam/figures/rf/SweepSpeed_01_SIM_REC_OTA_PhaseTransition.png)

</details>
<!-- END gen:figs:sweep_aj_random_4qam/figures/rf -->

### 7.5 `pulse_4qam`: Pulse and the duty-cycle sweep

- **Jammer** (`common/pulse_scenarios.m`): noise pulses, 10% duty, 1 ms period (on for 100 of every 1000 samples); the pulse phase is random in each frame.
- **SIM** (`run_26`): SIR −10:5:25 dB, 200 frames, SNR 27.6 dB (stc's measured baseline), with the phase-averaged theory curve `theory_pulse`. **REC** (`run_27`): 100 frames.
- **RF** (`run_37` records, `run_38` evaluates; stc, 12/13): 13 sessions (8 `Pulse` points, `BJ` anchors at +10 and +15 dB, 3 controls). `valid_run = true`, 13/13 passed G4 replay. Back-off at −10 and −5 dB ([4.3](#43-rf-over-the-air)).
- **Raw captures**: `data/pulse_4qam/` (on stc's computer; not yet indexed).
- **Duty-cycle sweep at equal average power** (`run_44` records, `run_44b` evaluates; stc, 12/22): the frame-average SIR is fixed at +10 dB while the duty cycle goes from 5% to 100% (7 sessions). Discussion in [6.1](#61-concentrating-jammer-energy-the-convexity-crossover).

<!-- BEGIN gen:rf_pulse_duty -->
| Duty cycle | In-burst SIR (frame average fixed at +10 dB) | Sync | BER | FER | MER |
|---|---|---|---|---|---|
| 5% | -3.01 dB | 0.84 | 8.5e-03 | 1.00 | 12.25 dB |
| 10% | +0.00 dB | 0.87 | 7.5e-03 | 1.00 | 11.97 dB |
| 25% | +3.98 dB | 0.82 | 3.7e-03 | 1.00 | 11.96 dB |
| 50% | +6.99 dB | 0.90 | 1.5e-03 | 1.00 | 10.77 dB |
| 100% | +10.00 dB | 1.00 | 1.9e-04 | 0.65 | 10.70 dB |

Clean controls (2 clean sessions): sync 1.00, BER 0, MER 21.51–21.71 dB (spread 0.20 dB ✅). Data: [`rf_pulse_duty.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_duty.csv)
<!-- END gen:rf_pulse_duty -->

Data: <!-- BEGIN gen:csv:pulse_4qam -->
[`capture_checksums_rf_pulse_20261213.csv`](ofdm_interf/results/pulse_4qam/capture_checksums_rf_pulse_20261213.csv), [`rec_pulse.csv`](ofdm_interf/results/pulse_4qam/rec_pulse.csv), [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv), [`rf_pulse_duty.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_duty.csv), [`rf_pulse_sir_offset.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_sir_offset.csv), [`sim_pulse.csv`](ofdm_interf/results/pulse_4qam/sim_pulse.csv)
<!-- END gen:csv:pulse_4qam -->

SIM figures (`run_26`, including all seven jammers in one plot):

<!-- BEGIN gen:figs:pulse_4qam/figures/sim -->
<details><summary>9 figures: <code>results/pulse_4qam/figures/sim/</code> (click to expand)</summary>

**SIM_01_SIM_Pulse_BER_genie_vs_theory.png**

![SIM_01_SIM_Pulse_BER_genie_vs_theory.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_01_SIM_Pulse_BER_genie_vs_theory.png)

**SIM_02_SIM_Pulse_FER_practical.png**

![SIM_02_SIM_Pulse_FER_practical.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_02_SIM_Pulse_FER_practical.png)

**SIM_03_SIM_Pulse_FER_genie_timing.png**

![SIM_03_SIM_Pulse_FER_genie_timing.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_03_SIM_Pulse_FER_genie_timing.png)

**SIM_04_SIM_Pulse_sync_success_rate_practical.png**

![SIM_04_SIM_Pulse_sync_success_rate_practical.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_04_SIM_Pulse_sync_success_rate_practical.png)

**SIM_05_SIM_Pulse_pertone_BER_SIR_10dB.png**

![SIM_05_SIM_Pulse_pertone_BER_SIR_10dB.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_05_SIM_Pulse_pertone_BER_SIR_10dB.png)

**SIM_06_SIM_BER_genie_timing_all_7_scenarios.png**

![SIM_06_SIM_BER_genie_timing_all_7_scenarios.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_06_SIM_BER_genie_timing_all_7_scenarios.png)

**SIM_07_SIM_BER_practical_all_7_scenarios.png**

![SIM_07_SIM_BER_practical_all_7_scenarios.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_07_SIM_BER_practical_all_7_scenarios.png)

**SIM_08_SIM_FER_practical_all_7_scenarios.png**

![SIM_08_SIM_FER_practical_all_7_scenarios.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_08_SIM_FER_practical_all_7_scenarios.png)

**SIM_09_SIM_sync_success_rate_practical_all_7_scenarios.png**

![SIM_09_SIM_sync_success_rate_practical_all_7_scenarios.png](ofdm_interf/results/pulse_4qam/figures/sim/SIM_09_SIM_sync_success_rate_practical_all_7_scenarios.png)

</details>
<!-- END gen:figs:pulse_4qam/figures/sim -->

REC figures (`run_27`):

<!-- BEGIN gen:figs:pulse_4qam/figures/rec -->
<details><summary>10 figures: <code>results/pulse_4qam/figures/rec/</code> (click to expand)</summary>

**REC_01_REC_recorded_IQ_Pulse_BER_practical.png**

![REC_01_REC_recorded_IQ_Pulse_BER_practical.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_01_REC_recorded_IQ_Pulse_BER_practical.png)

**REC_02_REC_recorded_IQ_Pulse_FER_practical.png**

![REC_02_REC_recorded_IQ_Pulse_FER_practical.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_02_REC_recorded_IQ_Pulse_FER_practical.png)

**REC_03_REC_recorded_IQ_Pulse_BER_genie_timing.png**

![REC_03_REC_recorded_IQ_Pulse_BER_genie_timing.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_03_REC_recorded_IQ_Pulse_BER_genie_timing.png)

**REC_04_REC_recorded_IQ_Pulse_FER_genie_timing.png**

![REC_04_REC_recorded_IQ_Pulse_FER_genie_timing.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_04_REC_recorded_IQ_Pulse_FER_genie_timing.png)

**REC_05_REC_Pulse_sync_success_practical.png**

![REC_05_REC_Pulse_sync_success_practical.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_05_REC_Pulse_sync_success_practical.png)

**REC_06_REC_Pulse_EVM_genie_timing.png**

![REC_06_REC_Pulse_EVM_genie_timing.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_06_REC_Pulse_EVM_genie_timing.png)

**REC_07_SIM_vs_REC_Pulse_BER_practical.png**

![REC_07_SIM_vs_REC_Pulse_BER_practical.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_07_SIM_vs_REC_Pulse_BER_practical.png)

**REC_08_SIM_vs_REC_Pulse_FER_practical.png**

![REC_08_SIM_vs_REC_Pulse_FER_practical.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_08_SIM_vs_REC_Pulse_FER_practical.png)

**REC_09_SIM_vs_REC_Pulse_BER_genie_timing.png**

![REC_09_SIM_vs_REC_Pulse_BER_genie_timing.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_09_SIM_vs_REC_Pulse_BER_genie_timing.png)

**REC_10_SIM_vs_REC_Pulse_FER_genie_timing.png**

![REC_10_SIM_vs_REC_Pulse_FER_genie_timing.png](ofdm_interf/results/pulse_4qam/figures/rec/REC_10_SIM_vs_REC_Pulse_FER_genie_timing.png)

</details>
<!-- END gen:figs:pulse_4qam/figures/rec -->

RF figures (`run_38`: shifted to the receiver SIR, and `Pulse` vs `BJ` at equal average power; `Duty_01` is from `run_44b`):

<!-- BEGIN gen:figs:pulse_4qam/figures/rf -->
<details><summary>9 figures: <code>results/pulse_4qam/figures/rf/</code> (click to expand)</summary>

**01_Pulse_BER_vs_nominal_inburst_SIR.png**

![01_Pulse_BER_vs_nominal_inburst_SIR.png](ofdm_interf/results/pulse_4qam/figures/rf/01_Pulse_BER_vs_nominal_inburst_SIR.png)

**02_Pulse_FER_vs_nominal_inburst_SIR.png**

![02_Pulse_FER_vs_nominal_inburst_SIR.png](ofdm_interf/results/pulse_4qam/figures/rf/02_Pulse_FER_vs_nominal_inburst_SIR.png)

**03_Pulse_Sync_vs_nominal_inburst_SIR.png**

![03_Pulse_Sync_vs_nominal_inburst_SIR.png](ofdm_interf/results/pulse_4qam/figures/rf/03_Pulse_Sync_vs_nominal_inburst_SIR.png)

**04_Pulse_BER_vs_estimated_RX_SIR.png**

![04_Pulse_BER_vs_estimated_RX_SIR.png](ofdm_interf/results/pulse_4qam/figures/rf/04_Pulse_BER_vs_estimated_RX_SIR.png)

**05_Pulse_FER_vs_estimated_RX_SIR.png**

![05_Pulse_FER_vs_estimated_RX_SIR.png](ofdm_interf/results/pulse_4qam/figures/rf/05_Pulse_FER_vs_estimated_RX_SIR.png)

**06_Pulse_Sync_vs_estimated_RX_SIR.png**

![06_Pulse_Sync_vs_estimated_RX_SIR.png](ofdm_interf/results/pulse_4qam/figures/rf/06_Pulse_Sync_vs_estimated_RX_SIR.png)

**07_Pulse_vs_BJ_frame_avg_SIR_SIM_REC.png**

![07_Pulse_vs_BJ_frame_avg_SIR_SIM_REC.png](ofdm_interf/results/pulse_4qam/figures/rf/07_Pulse_vs_BJ_frame_avg_SIR_SIM_REC.png)

**08_Pulse_vs_BJ_frame_avg_SIR_RF.png**

![08_Pulse_vs_BJ_frame_avg_SIR_RF.png](ofdm_interf/results/pulse_4qam/figures/rf/08_Pulse_vs_BJ_frame_avg_SIR_RF.png)

**Duty_01_RF_EqualAvgPower_Sweep.png**

![Duty_01_RF_EqualAvgPower_Sweep.png](ofdm_interf/results/pulse_4qam/figures/rf/Duty_01_RF_EqualAvgPower_Sweep.png)

</details>
<!-- END gen:figs:pulse_4qam/figures/rf -->

### 7.6 `preamble_pilot_4qam`: preamble, pilot and spoofing attacks

The attacks are defined in [2.5](#25-the-jammers); theory in [6.3](#63-protocol-aware-weak-spots-sts-vs-lts-vs-pilots) and [6.4](#64-disguised-waveforms-the-spoof_sts-comb).

- **SIM** (`run_28`; stc, 12/13): 200 frames, SNR 27.6 dB (stc's measured baseline). Each cell is the genie-timing BER and the `practical` sync rate:

<!-- BEGIN gen:prepilot -->
| Attack | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|
| `BJ_all` | 4.4e-01<br>sync 0.00 | 2.5e-01<br>sync 0.00 | 6.9e-02<br>sync 0.00 | 3.2e-03<br>sync 0.01 | 5.2e-07<br>sync 0.99 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `BJ_preamble` | 2.8e-01<br>sync 0.00 | 1.1e-01<br>sync 0.00 | 5.6e-03<br>sync 0.00 | 0<br>sync 0.81 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `BJ_payload` | 3.2e-01<br>sync 0.68 | 1.6e-01<br>sync 1.00 | 3.5e-02<br>sync 1.00 | 6.4e-04<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `PBJ_data_only` | 1.5e-01<br>sync 0.00 | 6.9e-02<br>sync 0.00 | 5.0e-02<br>sync 0.00 | 2.5e-02<br>sync 0.02 | 5.8e-03<br>sync 1.00 | 1.1e-04<br>sync 1.00 | 0<br>sync 1.00 |
| `PBJ_pilot_hit` | 2.6e-01<br>sync 0.00 | 1.2e-01<br>sync 0.00 | 8.6e-02<br>sync 0.00 | 3.2e-02<br>sync 0.01 | 5.4e-03<br>sync 1.00 | 1.6e-04<br>sync 1.00 | 0<br>sync 1.00 |
| `Pilot_only` | 4.9e-01<br>sync 0.00 | 4.4e-01<br>sync 0.00 | 3.3e-01<br>sync 0.00 | 1.4e-01<br>sync 0.01 | 5.1e-03<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
<!-- END gen:prepilot -->

- **RF** (`run_43` records, `run_43b` evaluates; stc, 12/22): 69 sessions, 11 attacks × 6 SIRs plus 3 clean controls. Each cell is the `practical` BER and sync rate:

<!-- BEGIN gen:rf_targeted -->
| Attack (RF, practical) | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|
| `BJ_all` | —<br>sync 0.00 | 1.7e-02<br>sync 0.07 | 0<br>sync 0.98 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 0.99 |
| `STS_only` | 0<br>sync 0.97 | 0<br>sync 0.97 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `LTS_only` | 5.2e-04<br>sync 0.01 | 9.5e-04<br>sync 0.11 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `Preamble_all` | —<br>sync 0.00 | 2.6e-04<br>sync 0.02 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `Payload_only` | 8.6e-02<br>sync 1.00 | 6.1e-03<br>sync 1.00 | 2.3e-04<br>sync 1.00 | 1.4e-04<br>sync 0.99 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `PBJ_data_only` | 4.7e-02<br>sync 0.08 | 3.7e-02<br>sync 0.21 | 1.2e-02<br>sync 1.00 | 5.2e-03<br>sync 0.97 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `PBJ_pilot_hit` | 9.6e-02<br>sync 0.06 | 7.5e-02<br>sync 0.26 | 1.4e-02<br>sync 0.98 | 1.1e-03<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `Pilot_only` | —<br>sync 0.00 | 2.0e-01<br>sync 0.17 | 3.1e-02<br>sync 0.99 | 0<br>sync 0.98 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `Spoof_STS` | 8.4e-02<br>sync 1.00 | 6.2e-02<br>sync 1.00 | 1.5e-02<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `Spoof_LTS` | 7.4e-02<br>sync 0.62 | 4.2e-02<br>sync 0.71 | 3.1e-04<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `Spoof_Preamble` | 8.1e-02<br>sync 0.62 | 4.7e-02<br>sync 0.70 | 3.0e-03<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |

Clean controls (3 clean sessions): sync 1.00, BER 0, MER 20.92–21.04 dB (spread 0.12 dB ✅). Data: [`rf_targeted.csv`](ofdm_interf/results/preamble_pilot_4qam/rf_targeted.csv)
<!-- END gen:rf_targeted -->

Data: <!-- BEGIN gen:csv:preamble_pilot_4qam -->
[`rf_targeted.csv`](ofdm_interf/results/preamble_pilot_4qam/rf_targeted.csv), [`sim_preamble_pilot.csv`](ofdm_interf/results/preamble_pilot_4qam/sim_preamble_pilot.csv)
<!-- END gen:csv:preamble_pilot_4qam -->

SIM figures (`run_28`):

<!-- BEGIN gen:figs:preamble_pilot_4qam/figures/sim -->
<details><summary>6 figures: <code>results/preamble_pilot_4qam/figures/sim/</code> (click to expand)</summary>

**01_TimeSelective_Sync_practical.png**

![01_TimeSelective_Sync_practical.png](ofdm_interf/results/preamble_pilot_4qam/figures/sim/01_TimeSelective_Sync_practical.png)

**02_TimeSelective_BER_genie_and_practical.png**

![02_TimeSelective_BER_genie_and_practical.png](ofdm_interf/results/preamble_pilot_4qam/figures/sim/02_TimeSelective_BER_genie_and_practical.png)

**03_TimeSelective_BER_vs_frame_avg_SIR.png**

![03_TimeSelective_BER_vs_frame_avg_SIR.png](ofdm_interf/results/preamble_pilot_4qam/figures/sim/03_TimeSelective_BER_vs_frame_avg_SIR.png)

**04_Pilot_vs_DataOnly_BER_genie.png**

![04_Pilot_vs_DataOnly_BER_genie.png](ofdm_interf/results/preamble_pilot_4qam/figures/sim/04_Pilot_vs_DataOnly_BER_genie.png)

**05_Pilot_vs_DataOnly_FER.png**

![05_Pilot_vs_DataOnly_FER.png](ofdm_interf/results/preamble_pilot_4qam/figures/sim/05_Pilot_vs_DataOnly_FER.png)

**06_Pilot_vs_DataOnly_pertone_BER_SIR10.png**

![06_Pilot_vs_DataOnly_pertone_BER_SIR10.png](ofdm_interf/results/preamble_pilot_4qam/figures/sim/06_Pilot_vs_DataOnly_pertone_BER_SIR10.png)

</details>
<!-- END gen:figs:preamble_pilot_4qam/figures/sim -->

RF figures (`run_43b`):

<!-- BEGIN gen:figs:preamble_pilot_4qam/figures/rf -->
<details><summary>3 figures: <code>results/preamble_pilot_4qam/figures/rf/</code> (click to expand)</summary>

**01_RF_TimeSelective_STS_LTS_Preamble.png**

![01_RF_TimeSelective_STS_LTS_Preamble.png](ofdm_interf/results/preamble_pilot_4qam/figures/rf/01_RF_TimeSelective_STS_LTS_Preamble.png)

**02_RF_Pilot_Targeting_Attacks.png**

![02_RF_Pilot_Targeting_Attacks.png](ofdm_interf/results/preamble_pilot_4qam/figures/rf/02_RF_Pilot_Targeting_Attacks.png)

**03_RF_STS_LTS_Spoofing_Attacks.png**

![03_RF_STS_LTS_Spoofing_Attacks.png](ofdm_interf/results/preamble_pilot_4qam/figures/rf/03_RF_STS_LTS_Spoofing_Attacks.png)

</details>
<!-- END gen:figs:preamble_pilot_4qam/figures/rf -->

### 7.7 `all_jammers_16qam`: 16-QAM, seven jammers

stc, 12/13; the SIM is Ethan's (12/15). Tables in [5](#5-16-qam-seven-jammers).

- **SIM** (`run_29b`): 100 frames, measured 16-QAM baseline (SNR 31.9 dB). **REC** (`run_29`): 100 frames, plotted against the 4-QAM REC.
- **RF on 12/13**: `run_39` recorded 19 sessions (`BJ`, `PBJ_narrow` and `Sweep` at 5–20 dB, `Pulse` at 0–15 dB, 3 controls) and `run_39b` evaluated them. The consistency check passed and 19/19 passed G4 replay. The first `Sweep` +20 dB attempt hit an external signal at 905 MHz and was stopped, then completed with `resume` (see `session_log_aborted_*.csv`).
- **RF on 12/22**: `run_39_16qam_one` added `PBJ_half`, `AJ` and `Random` (5–20 dB each, with a control before and after; 18 sessions). `run_39c` evaluates all seven jammers together; 37/37 passed G4 replay. For cross-day comparisons, see the note in [5.3](#53-rf).
- **Raw captures**: `data/all_jammers_16qam/` (on stc's computer; not yet indexed).

Data: <!-- BEGIN gen:csv:all_jammers_16qam -->
[`capture_checksums_rf_16qam_20261213.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_20261213.csv), [`capture_checksums_rf_16qam_all7_20261222.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_all7_20261222.csv), [`rec_16qam.csv`](ofdm_interf/results/all_jammers_16qam/rec_16qam.csv), [`rf_16qam.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam.csv), [`rf_16qam_all7.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7.csv), [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv), [`rf_16qam_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_sir_offset.csv), [`sim_16qam.csv`](ofdm_interf/results/all_jammers_16qam/sim_16qam.csv)
<!-- END gen:csv:all_jammers_16qam -->

SIM figures (`run_29b`):

<!-- BEGIN gen:figs:all_jammers_16qam/figures/sim -->
<details><summary>6 figures: <code>results/all_jammers_16qam/figures/sim/</code> (click to expand)</summary>

**01_SIM_16QAM_BER_genie_all7.png**

![01_SIM_16QAM_BER_genie_all7.png](ofdm_interf/results/all_jammers_16qam/figures/sim/01_SIM_16QAM_BER_genie_all7.png)

**02_SIM_16QAM_BER_practical_all7.png**

![02_SIM_16QAM_BER_practical_all7.png](ofdm_interf/results/all_jammers_16qam/figures/sim/02_SIM_16QAM_BER_practical_all7.png)

**03_SIM_16QAM_FER_practical_all7.png**

![03_SIM_16QAM_FER_practical_all7.png](ofdm_interf/results/all_jammers_16qam/figures/sim/03_SIM_16QAM_FER_practical_all7.png)

**04_SIM_16QAM_Sync_practical_all7.png**

![04_SIM_16QAM_Sync_practical_all7.png](ofdm_interf/results/all_jammers_16qam/figures/sim/04_SIM_16QAM_Sync_practical_all7.png)

**05_SIM_16QAM_Pulse_vs_BJ_frame_avg_SIR.png**

![05_SIM_16QAM_Pulse_vs_BJ_frame_avg_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/sim/05_SIM_16QAM_Pulse_vs_BJ_frame_avg_SIR.png)

**06_SIM_16QAM_vs_4QAM_BER_genie.png**

![06_SIM_16QAM_vs_4QAM_BER_genie.png](ofdm_interf/results/all_jammers_16qam/figures/sim/06_SIM_16QAM_vs_4QAM_BER_genie.png)

</details>
<!-- END gen:figs:all_jammers_16qam/figures/sim -->

REC figures (`run_29`):

<!-- BEGIN gen:figs:all_jammers_16qam/figures/rec -->
<details><summary>6 figures: <code>results/all_jammers_16qam/figures/rec/</code> (click to expand)</summary>

**01_REC_16QAM_BER_genie_all7.png**

![01_REC_16QAM_BER_genie_all7.png](ofdm_interf/results/all_jammers_16qam/figures/rec/01_REC_16QAM_BER_genie_all7.png)

**02_REC_16QAM_vs_4QAM_BER_genie.png**

![02_REC_16QAM_vs_4QAM_BER_genie.png](ofdm_interf/results/all_jammers_16qam/figures/rec/02_REC_16QAM_vs_4QAM_BER_genie.png)

**03_REC_16QAM_vs_4QAM_FER_practical.png**

![03_REC_16QAM_vs_4QAM_FER_practical.png](ofdm_interf/results/all_jammers_16qam/figures/rec/03_REC_16QAM_vs_4QAM_FER_practical.png)

**04_REC_16QAM_vs_4QAM_Sync_practical.png**

![04_REC_16QAM_vs_4QAM_Sync_practical.png](ofdm_interf/results/all_jammers_16qam/figures/rec/04_REC_16QAM_vs_4QAM_Sync_practical.png)

**05_REC_16QAM_vs_4QAM_Pulse_vs_BJ_frame_avg_SIR.png**

![05_REC_16QAM_vs_4QAM_Pulse_vs_BJ_frame_avg_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rec/05_REC_16QAM_vs_4QAM_Pulse_vs_BJ_frame_avg_SIR.png)

**06_REC_16QAM_vs_4QAM_BER_genie_Sweep_AJ_Random.png**

![06_REC_16QAM_vs_4QAM_BER_genie_Sweep_AJ_Random.png](ofdm_interf/results/all_jammers_16qam/figures/rec/06_REC_16QAM_vs_4QAM_BER_genie_Sweep_AJ_Random.png)

</details>
<!-- END gen:figs:all_jammers_16qam/figures/rec -->

RF figures (`run_39b`, four jammers, 12/13):

<!-- BEGIN gen:figs:all_jammers_16qam/figures/rf -->
<details><summary>5 figures: <code>results/all_jammers_16qam/figures/rf/</code> (click to expand)</summary>

**01_RF_16QAM_BER_vs_nominal_SIR.png**

![01_RF_16QAM_BER_vs_nominal_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rf/01_RF_16QAM_BER_vs_nominal_SIR.png)

**02_RF_16QAM_vs_REC_16QAM_est_RX_SIR.png**

![02_RF_16QAM_vs_REC_16QAM_est_RX_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rf/02_RF_16QAM_vs_REC_16QAM_est_RX_SIR.png)

**03_RF_16QAM_Sync_practical.png**

![03_RF_16QAM_Sync_practical.png](ofdm_interf/results/all_jammers_16qam/figures/rf/03_RF_16QAM_Sync_practical.png)

**04_RF_16QAM_vs_4QAM_BER_nominal.png**

![04_RF_16QAM_vs_4QAM_BER_nominal.png](ofdm_interf/results/all_jammers_16qam/figures/rf/04_RF_16QAM_vs_4QAM_BER_nominal.png)

**05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR.png**

![05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rf/05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR.png)

</details>
<!-- END gen:figs:all_jammers_16qam/figures/rf -->

RF figures for all seven jammers (`run_39c`, 12/13 + 12/22):

<!-- BEGIN gen:figs:all_jammers_16qam/figures/rf_all7 -->
<details><summary>5 figures: <code>results/all_jammers_16qam/figures/rf_all7/</code> (click to expand)</summary>

**01_RF_16QAM_BER_vs_nominal_SIR.png**

![01_RF_16QAM_BER_vs_nominal_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rf_all7/01_RF_16QAM_BER_vs_nominal_SIR.png)

**02_RF_16QAM_vs_REC_16QAM_est_RX_SIR.png**

![02_RF_16QAM_vs_REC_16QAM_est_RX_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rf_all7/02_RF_16QAM_vs_REC_16QAM_est_RX_SIR.png)

**03_RF_16QAM_Sync_practical.png**

![03_RF_16QAM_Sync_practical.png](ofdm_interf/results/all_jammers_16qam/figures/rf_all7/03_RF_16QAM_Sync_practical.png)

**04_RF_16QAM_vs_4QAM_BER_nominal.png**

![04_RF_16QAM_vs_4QAM_BER_nominal.png](ofdm_interf/results/all_jammers_16qam/figures/rf_all7/04_RF_16QAM_vs_4QAM_BER_nominal.png)

**05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR.png**

![05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR.png](ofdm_interf/results/all_jammers_16qam/figures/rf_all7/05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR.png)

</details>
<!-- END gen:figs:all_jammers_16qam/figures/rf_all7 -->

### 7.8 `ofdm_im`: OFDM with index modulation

stc: SIM on 12/15 and 12/22, RF on 12/22. The code is in `ofdm_interf/im/` (`im_config`, `im_modulate`, `im_demod_ml`, `im_perm`). Scripts: `run_50`, `run_51` and `run_52` (simulation), `run_53` (RF recording) and `run_54` (RF evaluation). Theory in [6.5](#65-subcarrier-interleaving-no-help-for-classical-ofdm-real-help-for-ofdm-im).

- **Paper reproduction** (`run_50`, Kaplan et al., ITNAC 2020): N = 128, CP 16, (n, k) = (4, 2) with BPSK, 10-tap Rayleigh fading, compared with classical BPSK OFDM at the same spectral efficiency. BER versus SJR for Fig. 3 of the paper (SNR 30 dB):

<!-- BEGIN gen:im_kaplan -->
| Group | ρ | SJR (dB) | OFDM-IM BER | Classical OFDM BER |
|---|---|---|---|---|
| `Fig3_BJ` | 1 | 10 | 3.7e-02 | 2.6e-02 |
| `Fig3_BJ` | 1 | 12 | 2.2e-02 | 1.7e-02 |
| `Fig3_BJ` | 1 | 14 | 1.3e-02 | 1.1e-02 |
| `Fig3_BJ` | 1 | 16 | 8.5e-03 | 7.9e-03 |
| `Fig3_BJ` | 1 | 18 | 4.2e-03 | 4.7e-03 |
| `Fig3_BJ` | 1 | 20 | 2.0e-03 | 2.8e-03 |
| `Fig3_BJ` | 1 | 22 | 1.1e-03 | 2.1e-03 |
| `Fig3_BJ` | 1 | 24 | 8.6e-04 | 1.5e-03 |
| `Fig3_BJ` | 1 | 26 | 4.8e-04 | 1.0e-03 |
| `Fig3_BJ` | 1 | 28 | 2.6e-04 | 7.6e-04 |
| `Fig3_BJ` | 1 | 30 | 2.2e-04 | 5.0e-04 |
| `Fig3_PBJ_half` | 0.5 | 10 | 3.6e-02 | 2.4e-02 |
| `Fig3_PBJ_half` | 0.5 | 12 | 2.4e-02 | 1.7e-02 |
| `Fig3_PBJ_half` | 0.5 | 14 | 1.4e-02 | 1.1e-02 |
| `Fig3_PBJ_half` | 0.5 | 16 | 9.0e-03 | 7.1e-03 |
| `Fig3_PBJ_half` | 0.5 | 18 | 5.1e-03 | 4.4e-03 |
| `Fig3_PBJ_half` | 0.5 | 20 | 2.9e-03 | 3.1e-03 |
| `Fig3_PBJ_half` | 0.5 | 22 | 1.5e-03 | 2.0e-03 |
| `Fig3_PBJ_half` | 0.5 | 24 | 8.2e-04 | 1.4e-03 |
| `Fig3_PBJ_half` | 0.5 | 26 | 5.2e-04 | 9.8e-04 |
| `Fig3_PBJ_half` | 0.5 | 28 | 3.1e-04 | 6.7e-04 |
| `Fig3_PBJ_half` | 0.5 | 30 | 3.2e-04 | 6.4e-04 |
<!-- END gen:im_kaplan -->

- **Same rate as Lab 5** (`run_51`, 80 frames per point, 2.0 bits per subcarrier): classical 4-QAM OFDM, OFDM-IM (4,3) with 4-QAM, and OFDM-IM (4,2) with 8-PSK, in the Lab 5 AWGN channel and a 6-tap Rayleigh channel (TDL), against the seven jammers:

<!-- BEGIN gen:im_lab5 -->
**AWGN_Lab5** (genie-timing BER; the `none` row has no jammer, other rows show SIR 10 dB / 20 dB)

| Jammer | `OFDM_4QAM` | `OFDM_IM_4_3_4QAM` | `OFDM_IM_4_2_8PSK` |
|---|---|---|---|
| `none` | 0 | 0 | 0 |
| `BJ` | 3.4e-03 / 0 | 1.9e-03 / 0 | 2.7e-02 / 0 |
| `PBJ_narrow` | 2.5e-02 / 1.4e-04 | 3.3e-02 / 5.1e-05 | 3.6e-02 / 1.6e-03 |
| `PBJ_half` | 1.7e-02 / 0 | 2.2e-02 / 0 | 3.8e-02 / 5.2e-05 |
| `Sweep` | 2.7e-02 / 2.0e-05 | 3.1e-02 / 1.4e-05 | 4.6e-02 / 4.5e-04 |
| `AJ` | 1.8e-02 / 0 | 2.4e-02 / 0 | 4.0e-02 / 1.2e-04 |
| `Random` | 2.1e-02 / 1.3e-06 | 2.1e-02 / 0 | 4.2e-02 / 1.9e-04 |
| `Pulse` | 3.9e-05 / 0 | 1.8e-05 / 0 | 7.2e-04 / 0 |

**TDL_6tap_Ray** (genie-timing BER; the `none` row has no jammer, other rows show SIR 10 dB / 20 dB)

| Jammer | `OFDM_4QAM` | `OFDM_IM_4_3_4QAM` | `OFDM_IM_4_2_8PSK` |
|---|---|---|---|
| `none` | 6.5e-04 | 5.0e-04 | 7.9e-04 |
| `BJ` | 7.2e-02 / 9.0e-03 | 7.4e-02 / 7.9e-03 | 1.0e-01 / 1.3e-02 |
| `PBJ_narrow` | 3.3e-02 / 5.3e-03 | 4.0e-02 / 6.0e-03 | 4.4e-02 / 8.0e-03 |
| `PBJ_half` | 7.6e-02 / 9.9e-03 | 7.8e-02 / 9.0e-03 | 1.0e-01 / 1.4e-02 |
| `Sweep` | 5.2e-02 / 7.7e-03 | 5.6e-02 / 7.8e-03 | 8.0e-02 / 1.4e-02 |
| `AJ` | 7.0e-02 / 9.7e-03 | 7.9e-02 / 9.8e-03 | 1.0e-01 / 1.7e-02 |
| `Random` | 6.9e-02 / 8.5e-03 | 7.6e-02 / 8.2e-03 | 1.1e-01 / 1.3e-02 |
| `Pulse` | 6.6e-03 / 8.3e-04 | 6.6e-03 / 6.1e-04 | 1.1e-02 / 1.2e-03 |
<!-- END gen:im_lab5 -->

- **Subcarrier interleaving** (`run_52`; stc, 12/22, 60 frames per point): by default OFDM-IM groups 4 adjacent subcarriers; `im_perm` spreads each group across the band. It is used only when `IM.interleave = true`; the default is off, so the results above are unchanged. The comparison covers classical 4-QAM, OFDM-IM (4,3) contiguous, (4,3) interleaved and (4,2) 8-PSK interleaved, in both channels against the seven jammers. Results are in `sim_ofdm_im_interleave.csv` and the `IL_*` figures.
- **RF, back to back over the air** (`run_53` records, `run_54` evaluates; stc, 12/22, 42 sessions, 100 frames per point, both at 9,600 bits per frame and the same average power): classical 4-QAM vs interleaved OFDM-IM (4,3) with 4-QAM, clean and under `BJ`, `PBJ_narrow` and `Pulse`:

<!-- BEGIN gen:rf_ofdm_im -->
| Jammer | Modulation (9,600 bits/frame) | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|
| `BJ` | Classical 4-QAM | · | · | —<br>FER 1.00 | —<br>FER 1.00 | 2.2e-04<br>FER 0.81 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `BJ` | OFDM-IM (4,3) Interl. | · | · | —<br>FER 1.00 | —<br>FER 1.00 | 9.0e-05<br>FER 0.41 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `PBJ_narrow` | Classical 4-QAM | · | · | 9.8e-02<br>FER 1.00 | 3.8e-02<br>FER 1.00 | 1.4e-02<br>FER 1.00 | 1.4e-03<br>FER 1.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `PBJ_narrow` | OFDM-IM (4,3) Interl. | · | · | 6.9e-02<br>FER 1.00 | 5.4e-02<br>FER 1.00 | 1.3e-02<br>FER 1.00 | 5.2e-04<br>FER 0.94 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `Pulse` | Classical 4-QAM | 3.1e-02<br>FER 1.00 | 1.3e-02<br>FER 1.00 | 7.8e-03<br>FER 1.00 | 8.0e-04<br>FER 1.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `Pulse` | OFDM-IM (4,3) Interl. | 4.2e-02<br>FER 1.00 | 1.7e-02<br>FER 1.00 | 1.1e-02<br>FER 1.00 | 6.3e-06<br>FER 0.03 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |

Clean reference: Classical 4-QAM and OFDM-IM (4,3) interleaved both have sync 1.00, BER 0, FER 0.00. Data: [`rf_ofdm_im_vs_lab5.csv`](ofdm_interf/results/ofdm_im/rf_ofdm_im_vs_lab5.csv)
<!-- END gen:rf_ofdm_im -->

Data: <!-- BEGIN gen:csv:ofdm_im -->
[`rf_ofdm_im_vs_lab5.csv`](ofdm_interf/results/ofdm_im/rf_ofdm_im_vs_lab5.csv), [`sim_ofdm_im_interleave.csv`](ofdm_interf/results/ofdm_im/sim_ofdm_im_interleave.csv), [`sim_ofdm_im_kaplan.csv`](ofdm_interf/results/ofdm_im/sim_ofdm_im_kaplan.csv), [`sim_ofdm_im_vs_lab5.csv`](ofdm_interf/results/ofdm_im/sim_ofdm_im_vs_lab5.csv)
<!-- END gen:csv:ofdm_im -->

SIM figures (`run_50`, `run_51`, `run_52`):

<!-- BEGIN gen:figs:ofdm_im/figures/sim -->
<details><summary>10 figures: <code>results/ofdm_im/figures/sim/</code> (click to expand)</summary>

**IL_01_AWGN_interleave.png**

![IL_01_AWGN_interleave.png](ofdm_interf/results/ofdm_im/figures/sim/IL_01_AWGN_interleave.png)

**IL_02_TDL_interleave_narrowband.png**

![IL_02_TDL_interleave_narrowband.png](ofdm_interf/results/ofdm_im/figures/sim/IL_02_TDL_interleave_narrowband.png)

**IL_03_TDL_interleave_wideband.png**

![IL_03_TDL_interleave_wideband.png](ofdm_interf/results/ofdm_im/figures/sim/IL_03_TDL_interleave_wideband.png)

**Kaplan_01_Fig2_BJ_vs_SNR.png**

![Kaplan_01_Fig2_BJ_vs_SNR.png](ofdm_interf/results/ofdm_im/figures/sim/Kaplan_01_Fig2_BJ_vs_SNR.png)

**Kaplan_02_Fig3_Threshold_SJR.png**

![Kaplan_02_Fig3_Threshold_SJR.png](ofdm_interf/results/ofdm_im/figures/sim/Kaplan_02_Fig3_Threshold_SJR.png)

**Kaplan_03_Fig6_AJ_vs_PBJ.png**

![Kaplan_03_Fig6_AJ_vs_PBJ.png](ofdm_interf/results/ofdm_im/figures/sim/Kaplan_03_Fig6_AJ_vs_PBJ.png)

**Lab5_01_AWGN_OFDM_IM_vs_OFDM.png**

![Lab5_01_AWGN_OFDM_IM_vs_OFDM.png](ofdm_interf/results/ofdm_im/figures/sim/Lab5_01_AWGN_OFDM_IM_vs_OFDM.png)

**Lab5_02_TDL_Fading_OFDM_IM_vs_OFDM.png**

![Lab5_02_TDL_Fading_OFDM_IM_vs_OFDM.png](ofdm_interf/results/ofdm_im/figures/sim/Lab5_02_TDL_Fading_OFDM_IM_vs_OFDM.png)

**Lab5_03_TDL_Fading_AJ_Random_PBJhalf.png**

![Lab5_03_TDL_Fading_AJ_Random_PBJhalf.png](ofdm_interf/results/ofdm_im/figures/sim/Lab5_03_TDL_Fading_AJ_Random_PBJhalf.png)

**Lab5_04_TDL_SIR20_BarCompare.png**

![Lab5_04_TDL_SIR20_BarCompare.png](ofdm_interf/results/ofdm_im/figures/sim/Lab5_04_TDL_SIR20_BarCompare.png)

</details>
<!-- END gen:figs:ofdm_im/figures/sim -->

RF figures (`run_54`):

<!-- BEGIN gen:figs:ofdm_im/figures/rf -->
<details><summary>2 figures: <code>results/ofdm_im/figures/rf/</code> (click to expand)</summary>

**OTA_01_OFDM_IM_vs_Classical_BER_Curves.png**

![OTA_01_OFDM_IM_vs_Classical_BER_Curves.png](ofdm_interf/results/ofdm_im/figures/rf/OTA_01_OFDM_IM_vs_Classical_BER_Curves.png)

**OTA_02_OFDM_IM_vs_Classical_FER_Curves.png**

![OTA_02_OFDM_IM_vs_Classical_FER_Curves.png](ofdm_interf/results/ofdm_im/figures/rf/OTA_02_OFDM_IM_vs_Classical_FER_Curves.png)

</details>
<!-- END gen:figs:ofdm_im/figures/rf -->

### 7.9 `report`: figures for the report and slides

- `run_40_report_visuals`: time-frequency fingerprints of seven jammers (`01`) and 4-panel "anatomy" figures for `PBJ_narrow`, `Sweep`, `Pulse` and `Pilot_only` (`02`–`05`: time view, per-tone errors, 2-D error map, constellation). It uses recorded IQ when the captures are on the local disk, otherwise REC or SIM, and labels each panel with its source.
- `run_42_plot_jammer_waveforms`: time envelope, PSD and STFT of eight pure jammer waveforms (including `Pilot_only`).
- `run_45_report_visuals_ext`: more anatomy figures (`LTS_only`, `Spoof_STS`, `Spoof_Preamble`), the OFDM-IM and interleaving illustrations (`10`–`12`), and waveform plots of the targeted, spoofing and duty-cycle jammers. `run_46b` adds the fast vs slow sweep figures (`13`, `09_New_Sweep_Speeds`).
- `run_47_report_paper_figs` (stc, 12/26): the 300 DPI summary figures P01–P05 for the report; each combines the SIM, REC and RF results of one topic and reads only committed CSVs.
- `run_48_plot_jammer_tf_atlas` (stc, 12/26): the time-frequency map of ten jammers made with `intf_generate` (P00).

<!-- BEGIN gen:figs:report/figures/visuals -->
<details><summary>12 figures: <code>results/report/figures/visuals/</code> (click to expand)</summary>

**01_7Jammers_Spectrogram_Fingerprint.png**

![01_7Jammers_Spectrogram_Fingerprint.png](ofdm_interf/results/report/figures/visuals/01_7Jammers_Spectrogram_Fingerprint.png)

**02_4Panel_Anatomy_PBJ_narrow.png**

![02_4Panel_Anatomy_PBJ_narrow.png](ofdm_interf/results/report/figures/visuals/02_4Panel_Anatomy_PBJ_narrow.png)

**03_4Panel_Anatomy_Sweep.png**

![03_4Panel_Anatomy_Sweep.png](ofdm_interf/results/report/figures/visuals/03_4Panel_Anatomy_Sweep.png)

**04_4Panel_Anatomy_Pulse.png**

![04_4Panel_Anatomy_Pulse.png](ofdm_interf/results/report/figures/visuals/04_4Panel_Anatomy_Pulse.png)

**05_4Panel_Anatomy_Pilot_only.png**

![05_4Panel_Anatomy_Pilot_only.png](ofdm_interf/results/report/figures/visuals/05_4Panel_Anatomy_Pilot_only.png)

**07_4Panel_Anatomy_LTS_only.png**

![07_4Panel_Anatomy_LTS_only.png](ofdm_interf/results/report/figures/visuals/07_4Panel_Anatomy_LTS_only.png)

**08_4Panel_Anatomy_Spoof_STS.png**

![08_4Panel_Anatomy_Spoof_STS.png](ofdm_interf/results/report/figures/visuals/08_4Panel_Anatomy_Spoof_STS.png)

**09_4Panel_Anatomy_Spoof_Preamble.png**

![09_4Panel_Anatomy_Spoof_Preamble.png](ofdm_interf/results/report/figures/visuals/09_4Panel_Anatomy_Spoof_Preamble.png)

**10_Visual_OFDM_IM_vs_Classical_Principle.png**

![10_Visual_OFDM_IM_vs_Classical_Principle.png](ofdm_interf/results/report/figures/visuals/10_Visual_OFDM_IM_vs_Classical_Principle.png)

**11_Visual_OFDM_IM_vs_Classical_ImageDemo.png**

![11_Visual_OFDM_IM_vs_Classical_ImageDemo.png](ofdm_interf/results/report/figures/visuals/11_Visual_OFDM_IM_vs_Classical_ImageDemo.png)

**12_Visual_Interleaving_Classical_vs_OFDMIM.png**

![12_Visual_Interleaving_Classical_vs_OFDMIM.png](ofdm_interf/results/report/figures/visuals/12_Visual_Interleaving_Classical_vs_OFDMIM.png)

**13_4Panel_Anatomy_Sweep_Fast_vs_Slow.png**

![13_4Panel_Anatomy_Sweep_Fast_vs_Slow.png](ofdm_interf/results/report/figures/visuals/13_4Panel_Anatomy_Sweep_Fast_vs_Slow.png)

</details>
<!-- END gen:figs:report/figures/visuals -->

<!-- BEGIN gen:figs:report/figures/jammer_waveforms -->
<details><summary>9 figures: <code>results/report/figures/jammer_waveforms/</code> (click to expand)</summary>

**01_All_Jammers_Time_Domain.png**

![01_All_Jammers_Time_Domain.png](ofdm_interf/results/report/figures/jammer_waveforms/01_All_Jammers_Time_Domain.png)

**02_All_Jammers_Freq_Domain_PSD.png**

![02_All_Jammers_Freq_Domain_PSD.png](ofdm_interf/results/report/figures/jammer_waveforms/02_All_Jammers_Freq_Domain_PSD.png)

**03_All_Jammers_Spectrogram_STFT.png**

![03_All_Jammers_Spectrogram_STFT.png](ofdm_interf/results/report/figures/jammer_waveforms/03_All_Jammers_Spectrogram_STFT.png)

**04_Summary_3Col_BJ_PBJnarrow_Sweep_Pulse.png**

![04_Summary_3Col_BJ_PBJnarrow_Sweep_Pulse.png](ofdm_interf/results/report/figures/jammer_waveforms/04_Summary_3Col_BJ_PBJnarrow_Sweep_Pulse.png)

**05_Summary_3Col_PBJhalf_AJ_Random_Pilot.png**

![05_Summary_3Col_PBJhalf_AJ_Random_Pilot.png](ofdm_interf/results/report/figures/jammer_waveforms/05_Summary_3Col_PBJhalf_AJ_Random_Pilot.png)

**06_New_TimeSelective_STS_LTS_Preamble_Payload.png**

![06_New_TimeSelective_STS_LTS_Preamble_Payload.png](ofdm_interf/results/report/figures/jammer_waveforms/06_New_TimeSelective_STS_LTS_Preamble_Payload.png)

**07_New_Spoofing_and_PilotHit.png**

![07_New_Spoofing_and_PilotHit.png](ofdm_interf/results/report/figures/jammer_waveforms/07_New_Spoofing_and_PilotHit.png)

**08_New_Pulse_Duty_Cycles.png**

![08_New_Pulse_Duty_Cycles.png](ofdm_interf/results/report/figures/jammer_waveforms/08_New_Pulse_Duty_Cycles.png)

**09_New_Sweep_Speeds.png**

![09_New_Sweep_Speeds.png](ofdm_interf/results/report/figures/jammer_waveforms/09_New_Sweep_Speeds.png)

</details>
<!-- END gen:figs:report/figures/jammer_waveforms -->

<!-- BEGIN gen:figs:report/figures/paper -->
<details><summary>6 figures: <code>results/report/figures/paper/</code> (click to expand)</summary>

**P00_Jammer_TF_Taxonomy_RealWaveforms.png**

![P00_Jammer_TF_Taxonomy_RealWaveforms.png](ofdm_interf/results/report/figures/paper/P00_Jammer_TF_Taxonomy_RealWaveforms.png)

**P01_4QAM_All7_ThreeTier_Summary.png**

![P01_4QAM_All7_ThreeTier_Summary.png](ofdm_interf/results/report/figures/paper/P01_4QAM_All7_ThreeTier_Summary.png)

**P02_Convexity_16QAM_and_PulseDuty.png**

![P02_Convexity_16QAM_and_PulseDuty.png](ofdm_interf/results/report/figures/paper/P02_Convexity_16QAM_and_PulseDuty.png)

**P03_Protocol_Targeted_and_Spoofing_OTA.png**

![P03_Protocol_Targeted_and_Spoofing_OTA.png](ofdm_interf/results/report/figures/paper/P03_Protocol_Targeted_and_Spoofing_OTA.png)

**P04_OFDM_IM_Theory_Fading_and_OTA.png**

![P04_OFDM_IM_Theory_Fading_and_OTA.png](ofdm_interf/results/report/figures/paper/P04_OFDM_IM_Theory_Fading_and_OTA.png)

**P05_Appendix_Diagnostics_RxModes_and_Controls.png**

![P05_Appendix_Diagnostics_RxModes_and_Controls.png](ofdm_interf/results/report/figures/paper/P05_Appendix_Diagnostics_RxModes_and_Controls.png)

</details>
<!-- END gen:figs:report/figures/paper -->

### 7.10 `cfo_pilot_4vs16`: residual CFO and `Pilot_only`

RF, 4-QAM and 16-QAM back to back; Ethan, 12/26.

- **Question**: `Pilot_only` works by breaking the receiver's common phase error (CPE) tracking. Does it do more damage when the residual CFO is larger (the phase turns faster, so the pilots matter more), and how do 4-QAM and 16-QAM differ?
- **Setup**: `run_60` records, `run_60b` evaluates, `run_60c` draws the 4-panel figures. 905 MHz, `dual_tx_2901`, 100 frames per session, 4-QAM and 16-QAM recorded back to back at each point; 48 sessions in total.
  - **Track 1 (digital residual CFO)**: after the STS and LTS, the payload of both TX channels gets a phase rotation of f_res = 0 / 30 / 80 / 150 / 400 Hz (150 Hz is about 432° over a frame). Scenarios: clean, `Pilot_only` +10 dB and +5 dB.
  - **Track 2 (real LO offset)**: the USRP-2920 receiver's center frequency is lowered by 5 / 15 / 25 / 35 kHz. Scenarios: clean and `Pilot_only` +10 dB.
  - Every capture is also demodulated with pilot phase tracking switched off (`cpe = 0`) as a reference.
- **Results**:

<!-- BEGIN gen:rf_cfo_pilot -->
| Modulation | Scenario (`practical` BER / FER) | f_res 0 Hz | f_res 30 Hz | f_res 80 Hz | f_res 150 Hz | f_res 400 Hz |
|---|---|---|---|---|---|---|
| 4-QAM | Clean | · | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| 4-QAM | `Pilot_only` +10 dB | 1.5e-03<br>FER 0.51 | 1.5e-03<br>FER 0.66 | 1.8e-03<br>FER 0.69 | 7.1e-03<br>FER 0.71 | 8.5e-03<br>FER 0.78 |
| 4-QAM | `Pilot_only` +5 dB | 8.1e-02<br>FER 1.00 | 9.3e-02<br>FER 1.00 | 7.7e-02<br>FER 1.00 | 9.8e-02<br>FER 1.00 | 8.3e-02<br>FER 1.00 |
| 4-QAM | Clean, **pilot phase tracking off** | · | 4.3e-01 | 5.6e-01 | 4.7e-01 | 4.9e-01 |
| 16-QAM | Clean | · | 5.9e-05<br>FER 0.21 | 2.4e-05<br>FER 0.10 | 2.2e-04<br>FER 0.15 | 6.8e-05<br>FER 0.21 |
| 16-QAM | `Pilot_only` +10 dB | 3.6e-02<br>FER 1.00 | 4.3e-02<br>FER 1.00 | 4.6e-02<br>FER 1.00 | 4.1e-02<br>FER 1.00 | 4.8e-02<br>FER 1.00 |
| 16-QAM | `Pilot_only` +5 dB | 1.7e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 |
| 16-QAM | Clean, **pilot phase tracking off** | · | 3.5e-01 | 4.4e-01 | 4.0e-01 | 4.1e-01 |

For Clean at f_res = 0 Hz, see the controls below. Each cell is 100 frames.

| Modulation | Scenario (`practical` BER / FER) | RX LO offset 5 kHz | RX LO offset 15 kHz | RX LO offset 25 kHz | RX LO offset 35 kHz |
|---|---|---|---|---|---|
| 4-QAM | Clean | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 5.0e-01<br>FER 1.00 |
| 4-QAM | `Pilot_only` +10 dB | 1.9e-03<br>FER 0.70 | 5.3e-03<br>FER 0.67 | 1.4e-03<br>FER 0.71 | 5.0e-01<br>FER 1.00 |
| 4-QAM | Estimated CFO | +6.54 kHz | +16.52 kHz | +26.49 kHz | -25.98 kHz |
| 16-QAM | Clean | 1.2e-04<br>FER 0.58 | 3.5e-04<br>FER 0.75 | 5.1e-05<br>FER 0.17 | 5.0e-01<br>FER 1.00 |
| 16-QAM | `Pilot_only` +10 dB | 4.1e-02<br>FER 1.00 | 4.3e-02<br>FER 1.00 | 4.4e-02<br>FER 1.00 | 5.0e-01<br>FER 1.00 |
| 16-QAM | Estimated CFO | +6.55 kHz | +16.54 kHz | +26.50 kHz | -25.98 kHz |

Clean controls (one before and one after; values listed before / after): 4-QAM: MER 23.7–24.0 dB (spread 0.28 dB ✅), sync 1.00 / 1.00, BER 1.0e-06 / 0; 16-QAM: MER 23.7–24.0 dB (spread 0.29 dB ✅), sync 1.00 / 1.00, BER 2.1e-04 / 3.6e-05. Data: [`cfo_pilot_summary.csv`](ofdm_interf/results/cfo_pilot_4vs16/cfo_pilot_summary.csv)
<!-- END gen:rf_cfo_pilot -->

- **Main points**:
  1. **Pilot phase tracking is essential.** With tracking, clean 4-QAM has no errors up to 400 Hz; without it, BER is already 0.43–0.56 for 4-QAM (0.35–0.44 for 16-QAM) from 30 Hz up.
  2. **The larger the CFO, the more `Pilot_only` hurts.** 4-QAM `Pilot_only` +10 dB BER rises from 1.5e-3 at 0–30 Hz to 7.1e-3 at 150 Hz and 8.5e-3 at 400 Hz (about 5.6×). At +5 dB it is about 8–10% at every f_res, already saturated.
  3. **16-QAM is more fragile.** At the same +10 dB, 16-QAM BER is 3.6e-2 to 4.8e-2, about 6–29× that of 4-QAM, with FER 1.00 throughout: 16-QAM tolerates less phase error between constellation points.
  4. **A real LO offset is compensated up to 25 kHz.** The estimated CFO is about 1.5 kHz above the setting; that is the frequency difference between the two USRPs (the clean controls also show about 1.5 kHz). **At 35 kHz the estimate wraps to about −26 kHz and BER is 0.5**: the STS period is 16 samples, so coarse CFO estimation is limited to ±fs/32 = ±31.25 kHz, and the actual offset of about 36.5 kHz is out of range.

Data: <!-- BEGIN gen:csv:cfo_pilot_4vs16 -->
[`capture_checksums_cfo_pilot_20261226.csv`](ofdm_interf/results/cfo_pilot_4vs16/capture_checksums_cfo_pilot_20261226.csv), [`cfo_pilot_summary.csv`](ofdm_interf/results/cfo_pilot_4vs16/cfo_pilot_summary.csv)
<!-- END gen:csv:cfo_pilot_4vs16 -->

<!-- BEGIN gen:figs:cfo_pilot_4vs16/figures -->
<details><summary>3 figures: <code>results/cfo_pilot_4vs16/figures/</code> (click to expand)</summary>

**01_OTA_ResidualCFO_Pilot_4vs16_BER.png**

![01_OTA_ResidualCFO_Pilot_4vs16_BER.png](ofdm_interf/results/cfo_pilot_4vs16/figures/01_OTA_ResidualCFO_Pilot_4vs16_BER.png)

**02_OTA_RF_LO_CFO_Sweep_0to35kHz.png**

![02_OTA_RF_LO_CFO_Sweep_0to35kHz.png](ofdm_interf/results/cfo_pilot_4vs16/figures/02_OTA_RF_LO_CFO_Sweep_0to35kHz.png)

**03_OTA_Anatomy_Constellation_and_CPE_150Hz.png**

![03_OTA_Anatomy_Constellation_and_CPE_150Hz.png](ofdm_interf/results/cfo_pilot_4vs16/figures/03_OTA_Anatomy_Constellation_and_CPE_150Hz.png)

</details>
<!-- END gen:figs:cfo_pilot_4vs16/figures -->

<!-- BEGIN gen:figs:cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10 -->
<details><summary>5 figures: <code>results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/</code> (click to expand)</summary>

**Track1_4Panel_fres000Hz_Pilot_only_sir+10_4qam.png**

![Track1_4Panel_fres000Hz_Pilot_only_sir+10_4qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/Track1_4Panel_fres000Hz_Pilot_only_sir+10_4qam.png)

**Track1_4Panel_fres030Hz_Pilot_only_sir+10_4qam.png**

![Track1_4Panel_fres030Hz_Pilot_only_sir+10_4qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/Track1_4Panel_fres030Hz_Pilot_only_sir+10_4qam.png)

**Track1_4Panel_fres080Hz_Pilot_only_sir+10_4qam.png**

![Track1_4Panel_fres080Hz_Pilot_only_sir+10_4qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/Track1_4Panel_fres080Hz_Pilot_only_sir+10_4qam.png)

**Track1_4Panel_fres150Hz_Pilot_only_sir+10_4qam.png**

![Track1_4Panel_fres150Hz_Pilot_only_sir+10_4qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/Track1_4Panel_fres150Hz_Pilot_only_sir+10_4qam.png)

**Track1_4Panel_fres400Hz_Pilot_only_sir+10_4qam.png**

![Track1_4Panel_fres400Hz_Pilot_only_sir+10_4qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/Track1_4Panel_fres400Hz_Pilot_only_sir+10_4qam.png)

</details>
<!-- END gen:figs:cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10 -->

<!-- BEGIN gen:figs:cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10 -->
<details><summary>5 figures: <code>results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/</code> (click to expand)</summary>

**Track1_4Panel_fres000Hz_Pilot_only_sir+10_16qam.png**

![Track1_4Panel_fres000Hz_Pilot_only_sir+10_16qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/Track1_4Panel_fres000Hz_Pilot_only_sir+10_16qam.png)

**Track1_4Panel_fres030Hz_Pilot_only_sir+10_16qam.png**

![Track1_4Panel_fres030Hz_Pilot_only_sir+10_16qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/Track1_4Panel_fres030Hz_Pilot_only_sir+10_16qam.png)

**Track1_4Panel_fres080Hz_Pilot_only_sir+10_16qam.png**

![Track1_4Panel_fres080Hz_Pilot_only_sir+10_16qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/Track1_4Panel_fres080Hz_Pilot_only_sir+10_16qam.png)

**Track1_4Panel_fres150Hz_Pilot_only_sir+10_16qam.png**

![Track1_4Panel_fres150Hz_Pilot_only_sir+10_16qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/Track1_4Panel_fres150Hz_Pilot_only_sir+10_16qam.png)

**Track1_4Panel_fres400Hz_Pilot_only_sir+10_16qam.png**

![Track1_4Panel_fres400Hz_Pilot_only_sir+10_16qam.png](ofdm_interf/results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/Track1_4Panel_fres400Hz_Pilot_only_sir+10_16qam.png)

</details>
<!-- END gen:figs:cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10 -->

### 7.11 `pilot_count_1to4`: how many pilots are jammed, and blind pilot defenses

RF; Ethan, 12/26.

- **Question**: `Pilot_only` does not have to jam all 4 pilots. How much damage does jamming 1–4 of them do, and can the receiver defend itself by finding the jammed pilots and not using them?
- **Setup**: `run_61` records, `run_61b` evaluates. f_res fixed at 150 Hz, 4-QAM and 16-QAM back to back, 20 sessions of 100 frames. K = 1 jams −7; K = 2 jams ±7; K = 3 jams −21 and ±7; K = 4 jams all four.
  - **Fixed total jammer power**: frame SIR fixed at +10 dB, so the fewer pilots are jammed, the harder each one is hit.
  - **Fixed power per jammed pilot**: K = 4 at SIR +8 dB is the reference, so the total jammer power falls as K falls.
- **Receivers** (the same IQ demodulated offline four ways):
  - Standard CPE: the phase is estimated from the sum of all 4 pilots (the original Lab 5 receiver).
  - Trim-1 CPE: in each symbol, the pilot that deviates most is dropped.
  - Blind MRC: each pilot is weighted by its amplitude variance and by how well its two LTS estimates agree; clearly abnormal pilots get weight 0. It does not need to know which pilots are jammed.
  - Tracking off: confirms that at 150 Hz the pilots are needed (BER about 0.4–0.5; column `ber_off` in the CSV).
- **Results** (`practical` BER / FER):

<!-- BEGIN gen:rf_pilot_count -->
| Power split | Modulation | Receiver (same IQ) | K = 1 | K = 2 | K = 3 | K = 4 |
|---|---|---|---|---|---|---|
| Fixed total jammer power (SIR +10 dB) | 4-QAM | Standard CPE | 1.9e-02<br>FER 0.90 | 1.1e-02<br>FER 0.83 | 3.2e-03<br>FER 0.79 | 3.9e-03<br>FER 0.77 |
| Fixed total jammer power (SIR +10 dB) | 4-QAM | Trim-1 CPE | 8.2e-05<br>FER 0.50 | 1.8e-04<br>FER 0.43 | 2.7e-03<br>FER 0.91 | 5.9e-03<br>FER 0.98 |
| Fixed total jammer power (SIR +10 dB) | 4-QAM | Blind MRC | 8.2e-05<br>FER 0.51 | 1.0e-06<br>FER 0.01 | 2.1e-06<br>FER 0.02 | 1.9e-03<br>FER 0.85 |
| Fixed total jammer power (SIR +10 dB) | 16-QAM | Standard CPE | 5.3e-02<br>FER 1.00 | 4.8e-02<br>FER 1.00 | 4.2e-02<br>FER 1.00 | 5.7e-02<br>FER 1.00 |
| Fixed total jammer power (SIR +10 dB) | 16-QAM | Trim-1 CPE | 3.3e-03<br>FER 1.00 | 1.4e-02<br>FER 1.00 | 4.2e-02<br>FER 1.00 | 7.4e-02<br>FER 1.00 |
| Fixed total jammer power (SIR +10 dB) | 16-QAM | Blind MRC | 3.3e-03<br>FER 1.00 | 3.2e-03<br>FER 1.00 | 2.2e-03<br>FER 1.00 | 5.8e-02<br>FER 1.00 |
| Fixed power per jammed pilot | 4-QAM | Standard CPE | 4.3e-03<br>FER 0.20 | 3.5e-03<br>FER 0.46 | 4.7e-03<br>FER 0.93 | 1.7e-02<br>FER 0.99 |
| Fixed power per jammed pilot | 4-QAM | Trim-1 CPE | 0<br>FER 0.00 | 4.2e-04<br>FER 0.13 | 5.9e-03<br>FER 0.96 | 2.6e-02<br>FER 1.00 |
| Fixed power per jammed pilot | 4-QAM | Blind MRC | 0<br>FER 0.00 | 4.0e-04<br>FER 0.01 | 3.1e-06<br>FER 0.03 | 1.7e-02<br>FER 1.00 |
| Fixed power per jammed pilot | 16-QAM | Standard CPE | 1.5e-02<br>FER 1.00 | 3.6e-02<br>FER 1.00 | 7.1e-02<br>FER 1.00 | 7.8e-02<br>FER 1.00 |
| Fixed power per jammed pilot | 16-QAM | Trim-1 CPE | 8.7e-04<br>FER 1.00 | 8.7e-03<br>FER 1.00 | 5.4e-02<br>FER 1.00 | 9.5e-02<br>FER 1.00 |
| Fixed power per jammed pilot | 16-QAM | Blind MRC | 8.5e-04<br>FER 1.00 | 1.7e-03<br>FER 1.00 | 8.2e-03<br>FER 1.00 | 7.5e-02<br>FER 1.00 |

Frame SIR of each K in the "fixed power per jammed pilot" group: K=1 +14.02 dB, K=2 +11.01 dB, K=3 +9.25 dB, K=4 +8.00 dB. All at f_res = 150 Hz; each cell is 100 frames.

Clean controls (one before and one after; values listed before / after): 4-QAM: MER 16.1–23.6 dB (spread 7.52 dB ⚠️), sync 1.00 / 0.99, BER 4.2e-06 / 5.0e-03; 16-QAM: MER 22.8–23.3 dB (spread 0.56 dB ✅), sync 1.00 / 1.00, BER 2.3e-04 / 3.4e-05. Data: [`pilot_count_summary.csv`](ofdm_interf/results/pilot_count_1to4/pilot_count_summary.csv)
<!-- END gen:rf_pilot_count -->

- **Main points**:
  1. **While at least one pilot is clean, Blind MRC removes most errors.** 4-QAM with fixed total power: K = 1 / 2 / 3 BER goes from 1.9e-2 / 1.1e-2 / 3.2e-3 (standard CPE) to 8.2e-5 / 1.0e-6 / 2.1e-6. With fixed power per pilot, K = 1 has no errors. 16-QAM BER drops about 9–21× for K = 1–3 (FER stays 1.00; a clean 16-QAM link already has FER around 0.1–0.2).
  2. **With all 4 pilots jammed (K = 4), choosing pilots does not help**: the three receivers give similar BER (4-QAM about 2e-3 to 3e-2, 16-QAM about 6e-2 to 1e-1).
  3. **At fixed total power, focusing on fewer pilots hurts the standard CPE more**: 4-QAM BER at K = 1 and 2 (1.9e-2, 1.1e-2) is higher than at K = 3 and 4 (3.2e-3, 3.9e-3). The K = 1 session falls in the time window of the caveat below, so read that ratio conservatively. 16-QAM shows no such trend.
  4. **Trim-1 helps only at K = 1 and 2**; at K ≥ 3 it is no better, or worse, than the standard CPE.
- ⚠️ **Caveat: the last 4-QAM clean control (13:02) has MER 16.1 dB, 7.5 dB below the 23.6 dB at the start, so the 4-QAM consistency check did not pass.** Only 2 of that control's 100 frames had errors (sync 0.99, FER 0.02), and all the errors are in those 2 frames. MER is computed from the mean error power over all frames, so those 2 frames pull it down a lot; this looks like a brief burst of interference rather than a worse link for the whole session. The cause is not confirmed; the channel scans that afternoon often found external signals at 905 MHz, which may be related. Scope: only the 4-QAM fixed-total-power K = 1 session (13:02, the one closest to that control) needs care; the other sessions and all of 16-QAM are not affected.

Data: <!-- BEGIN gen:csv:pilot_count_1to4 -->
[`capture_checksums_pilot_count_20261226.csv`](ofdm_interf/results/pilot_count_1to4/capture_checksums_pilot_count_20261226.csv), [`pilot_count_summary.csv`](ofdm_interf/results/pilot_count_1to4/pilot_count_summary.csv)
<!-- END gen:csv:pilot_count_1to4 -->

<!-- BEGIN gen:figs:pilot_count_1to4/figures -->
<details><summary>3 figures: <code>results/pilot_count_1to4/figures/</code> (click to expand)</summary>

**01_OTA_PilotCount_EqualTotalPower_4vs16.png**

![01_OTA_PilotCount_EqualTotalPower_4vs16.png](ofdm_interf/results/pilot_count_1to4/figures/01_OTA_PilotCount_EqualTotalPower_4vs16.png)

**02_OTA_PilotCount_EqualPerPilot_4vs16.png**

![02_OTA_PilotCount_EqualPerPilot_4vs16.png](ofdm_interf/results/pilot_count_1to4/figures/02_OTA_PilotCount_EqualPerPilot_4vs16.png)

**03_OTA_PilotCount_Anatomy_16QAM.png**

![03_OTA_PilotCount_Anatomy_16QAM.png](ofdm_interf/results/pilot_count_1to4/figures/03_OTA_PilotCount_Anatomy_16QAM.png)

</details>
<!-- END gen:figs:pilot_count_1to4/figures -->

### 7.12 `live_demo_5acts`: the 5-minute live demo

RF; Ethan, 12/26; the channel scan and timing fix are liftleaf's (12/26).

- **Program**: `ofdm_interf/Demo_G4_5Acts_Live.mlx` (the live script you present from) and `scripts/demo_g4_5acts_eval.m` (the implementation). It runs on live USRPs, on REPLAY (real clean IQ from the USRP-2920) or in SIM. It sends a 96×100 image reading "G4 / OFDM" (9,600 bits = one 4-QAM frame).
- **The five acts**:
  1. STFT of the clean signal and 9 jammer types.
  2. Clean vs `STS_only` vs `LTS_only` (in-burst −8 dB).
  3. K = 4 `Pilot_only` at 150 Hz (+4 dB), with an optional Blind MRC switch.
  4. `BJ`, `PBJ_half` and `PBJ_narrow` at the same total power (+4 dB).
  5. Classical OFDM vs stride-12 OFDM-IM (`PBJ_narrow` +9 dB, 5-frame average).
- **Channel scan** (`acq/scan_channels.m`): during setup the demo first only listens, with no transmission, on 905, 910, 915 and 920–924 MHz, and picks the quietest frequency. In 6 scans on the afternoon of 12/26, 905 MHz was occupied by an external signal 5 times (its noise peak was often larger than our own signal), and 915 MHz was the cleanest every time.
- **Demo 2 timing fix**: the USRP-2901's TX2 was measured to start 44–103 samples after TX1, which made the `STS_only` jammer land on the LTS and break synchronization. The preamble jammer is now sent 60 samples early.
- **Measured on 12/26** (915 MHz, liftleaf's computer, 4 full runs):

| Item | Result |
|---|---|
| Setup (scan, open the USRPs, warm-up; done before the 5-minute clock starts) | 23–36 s |
| MATLAB run time of Demos 1–5 | 16–40 s, leaving about 4.5 of the 5 minutes for talking |
| Demo 2: clean and `STS_only` have no errors, `LTS_only` loses sync | correct in 9 of 9 runs after the fix; the `LTS_only` error rate varies a lot between runs (1.3%–36%) |
| Demo 5: OFDM-IM has fewer errors than classical | 4 of 4 runs, by 1.4–2.5× |
| Fell back to the backup data (`[LIVE Backup]` on screen) | 1 of 40 Demo 1 captures (`Pulse`) |

The 6 figures below are Ethan's live run at 915 MHz on 12/26, made before the channel scan and the Demo 2 fix.

<!-- BEGIN gen:figs:live_demo_5acts -->
<details><summary>6 figures: <code>results/live_demo_5acts/</code> (click to expand)</summary>

**Demo1_All10Waveforms_LIVE915MHz.png**

![Demo1_All10Waveforms_LIVE915MHz.png](ofdm_interf/results/live_demo_5acts/Demo1_All10Waveforms_LIVE915MHz.png)

**Demo2_Clean_STS_LTS_LIVE915MHz.png**

![Demo2_Clean_STS_LTS_LIVE915MHz.png](ofdm_interf/results/live_demo_5acts/Demo2_Clean_STS_LTS_LIVE915MHz.png)

**Demo3_K4_PilotOnly_150Hz_LIVE915MHz.png**

![Demo3_K4_PilotOnly_150Hz_LIVE915MHz.png](ofdm_interf/results/live_demo_5acts/Demo3_K4_PilotOnly_150Hz_LIVE915MHz.png)

**Demo4_PBJ_Focus_LIVE915MHz.png**

![Demo4_PBJ_Focus_LIVE915MHz.png](ofdm_interf/results/live_demo_5acts/Demo4_PBJ_Focus_LIVE915MHz.png)

**Demo5_OFDM_vs_OFDM_IM_LIVE915MHz.png**

![Demo5_OFDM_vs_OFDM_IM_LIVE915MHz.png](ofdm_interf/results/live_demo_5acts/Demo5_OFDM_vs_OFDM_IM_LIVE915MHz.png)

**Demo6_WallClock_Timing_LIVE915MHz.png**

![Demo6_WallClock_Timing_LIVE915MHz.png](ofdm_interf/results/live_demo_5acts/Demo6_WallClock_Timing_LIVE915MHz.png)

</details>
<!-- END gen:figs:live_demo_5acts -->

---

## 8. Raw captures

Each experiment's `.mat` captures go in `ofdm_interf/data/<experiment>/` and are not in Git (about 20 MB each, incompressible, about 1.8 GB in total). Git keeps only `MANIFEST.csv` (file name, jammer, SIR, SHA-256) and the session logs.

<!-- BEGIN gen:data -->
| Folder | Capture list | Session log |
|---|---|---|
| `data/all_jammers_16qam/` | [`MANIFEST.csv`](ofdm_interf/data/all_jammers_16qam/MANIFEST.csv): 12 files, 253 MB; SHA-256: 12 had no earlier checksum to compare | [`session_log_20261213_153453.csv`](ofdm_interf/data/all_jammers_16qam/session_log_20261213_153453.csv)<br>[`session_log_20261213_155323.csv`](ofdm_interf/data/all_jammers_16qam/session_log_20261213_155323.csv)<br>[`session_log_AJ_20261222_114555.csv`](ofdm_interf/data/all_jammers_16qam/session_log_AJ_20261222_114555.csv)<br>[`session_log_AJ_20261222_120538.csv`](ofdm_interf/data/all_jammers_16qam/session_log_AJ_20261222_120538.csv)<br>[`session_log_AJ_20261222_143649.csv`](ofdm_interf/data/all_jammers_16qam/session_log_AJ_20261222_143649.csv)<br>[`session_log_PBJ_half_20261222_113432.csv`](ofdm_interf/data/all_jammers_16qam/session_log_PBJ_half_20261222_113432.csv)<br>[`session_log_PBJ_half_20261222_143548.csv`](ofdm_interf/data/all_jammers_16qam/session_log_PBJ_half_20261222_143548.csv)<br>[`session_log_Random_20261222_120227.csv`](ofdm_interf/data/all_jammers_16qam/session_log_Random_20261222_120227.csv)<br>[`session_log_aborted_20261213_152925.csv`](ofdm_interf/data/all_jammers_16qam/session_log_aborted_20261213_152925.csv) |
| `data/cfo_pilot_4vs16/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_cfo_pilot_20261226_121247.csv`](ofdm_interf/data/cfo_pilot_4vs16/session_log_cfo_pilot_20261226_121247.csv) |
| `data/clean/` | [`MANIFEST.csv`](ofdm_interf/data/clean/MANIFEST.csv): 7 files, 150 MB; SHA-256: 4 match an earlier checksum, 3 had no earlier checksum to compare | — |
| `data/ofdm_im_4qam/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_ofdm_im_20261222_151702.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_151702.csv)<br>[`session_log_ofdm_im_20261222_163906.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_163906.csv)<br>[`session_log_ofdm_im_20261222_165629.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_165629.csv)<br>[`session_log_ofdm_im_20261222_170525.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_170525.csv) |
| `data/pbj_narrow_rerun_4qam/` | [`MANIFEST.csv`](ofdm_interf/data/pbj_narrow_rerun_4qam/MANIFEST.csv): 4 files, 80 MB; SHA-256: 4 match an earlier checksum | — |
| `data/pilot_count_1to4/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_pilot_count_20261226_130300.csv`](ofdm_interf/data/pilot_count_1to4/session_log_pilot_count_20261226_130300.csv) |
| `data/pulse_4qam/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_20261213_141548.csv`](ofdm_interf/data/pulse_4qam/session_log_20261213_141548.csv) |
| `data/pulse_duty_4qam/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_pulseduty_20261222_150317.csv`](ofdm_interf/data/pulse_duty_4qam/session_log_pulseduty_20261222_150317.csv) |
| `data/sweep_aj_random_4qam/` | [`MANIFEST.csv`](ofdm_interf/data/sweep_aj_random_4qam/MANIFEST.csv): 25 files, 498 MB; SHA-256: 25 match an earlier checksum | [`session_log_20261212_201400.csv`](ofdm_interf/data/sweep_aj_random_4qam/session_log_20261212_201400.csv) |
| `data/sweep_speed_4qam/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_sweepspeed_20261222_174226.csv`](ofdm_interf/data/sweep_speed_4qam/session_log_sweepspeed_20261222_174226.csv) |
| `data/targeted_4qam/` | No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run) | [`session_log_targeted_20261222_145703.csv`](ofdm_interf/data/targeted_4qam/session_log_targeted_20261222_145703.csv)<br>[`session_log_targeted_20261222_161353.csv`](ofdm_interf/data/targeted_4qam/session_log_targeted_20261222_161353.csv)<br>[`session_log_targeted_20261222_165235.csv`](ofdm_interf/data/targeted_4qam/session_log_targeted_20261222_165235.csv) |
<!-- END gen:data -->

- The 33 captures on liftleaf's computer are indexed and their SHA-256 checked. The captures on stc's and Ethan's computers still need one run of `python3 ofdm_interf/tools/capture_manifest.py` on each machine (dry run first, then `--apply`).
- No SHA-256 was recorded at the time for the 12/12 afternoon `BJ`/`PBJ` captures.
- A shared archive location for the raw IQ has not been decided ([9](#9-caveats-and-open-items)).

---

## 9. Caveats and open items

- **RF coverage**: every planned RF experiment is done (16-QAM with all seven jammers, targeted and spoofing attacks, the Pulse duty sweep, the sweep-speed transition, interleaved OFDM-IM, and on 12/26 the residual CFO, pilot-count and live-demo runs). The only optional re-measurement is a full-SIR 4-QAM `BJ`/`PBJ` curve recorded in one session with consistent controls; the key points of the 12/12 afternoon session ⚠️ are covered by the evening re-run and by `run_35`, `run_37` and `run_53`. 16-QAM was recorded on two days; see [5.3](#53-rf) before comparing across days.
- **RF SIR is nominal**: the SIR at the receiver is higher and changes with each setup ([4.4](#44-actual-sir-at-the-rf-receiver), [5.4](#54-actual-sir-at-the-16-qam-rf-receiver)). To compare RF with SIM or REC, use the estimated receiver SIR, or compare only within one session.
- **Pilot-count 4-QAM controls disagree**: the last 4-QAM clean control has 7.5 dB lower MER (only 2 of 100 frames had errors); this affects only the closest session, 4-QAM fixed total power K = 1 ([7.11](#711-pilot_count_1to4-how-many-pilots-are-jammed-and-blind-pilot-defenses)).
- **905 MHz often carries external signals**: seen on 12/12, 12/13 and 12/26 (many `no_trigger` frames, or worse controls). Before new RF measurements, run the receive-only scan `acq/scan_channels.m` once and move to 915 MHz if needed (the live demo does this).
- **Replay and SHA-256 records cover only part of the RF data**: the G4 table in [7.1](#71-gates-hardware-checks-and-clean-baseline) lists every committed checksum file. The targeted attacks (69 sessions), Pulse duty (7), sweep speed (14), OFDM-IM RF (42) and the 12/12 afternoon `BJ`/`PBJ` session (20) have no replay or SHA-256 record in the repository.
- **Raw IQ archive not decided**: about 1.8 GB, incompressible, not in Git. Suggested: one tar file per experiment (each under 2 GiB) on a shared drive, cloud storage or a GitHub Release, with its location written into the `archive` column of `MANIFEST.csv`. The captures on stc's and Ethan's computers also still need `capture_manifest.py` ([8](#8-raw-captures)).
- **Possible OFDM-IM extensions**: (1) a higher rate to match 16-QAM (4 bits per subcarrier); (2) compare joint ML and LLR detectors in complexity and BER; (3) add channel coding (convolutional or LDPC) on top of stride-12 interleaving, to limit index-error spreading at low SIR.
- **Anomalies not investigated**: one frame with many errors in the 4-QAM clean session at 19:53 and in `AJ` +25 dB; REC `PBJ_half` 0 dB on 12/12 evening has MER −30 dB (−9.1 dB in the afternoon, same BER); the receiver-SIR offsets estimated for `Sweep` and `Random` at +10 dB are high.
- **Reproducibility**: the committed `sim_bjpbj.csv` and `sim_sweep_aj_random.csv` were made without an `rf_baseline.mat` (SNR 30 dB, CFO 0); when `rf_baseline.mat` exists, re-running them uses the measured SNR and CFO instead. Other code-side items are listed in [README.md](README.md#known-limitations).
