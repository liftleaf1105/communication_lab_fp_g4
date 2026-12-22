# Conventional OFDM 干擾環境接收可靠度 — Group 4 交接與使用說明

本專案以 Lab 5 已驗證的 Conventional OFDM 收發機為基礎，建立一套 **SIM（數值模擬）／REC（乾淨硬體 IQ 數位注入）／RF（USRP 實體量測）共用同一套離線 Receiver** 的實驗平台。

> **目前進度（Week 15，2026-12-13 更新）**
> - ✅ **軟體模擬與離線管線**（MATLAB R2025b）：`run_00_sim_selftest` 全部 PASS（含第 5 節 Sweep／AJ／Random 檢查）；`run_22_sim_bj_pbj` 200 frames/點，且可在另一台電腦逐位元重現 `results/sim_bjpbj.csv`。
> - ✅ **實體硬體量測**（2026-12-12 下午，`shihting` 分支，實驗電腦 MATLAB R2025a）：H0、G3 Clean Baseline、G4 Replay 皆 PASS；REC 100/100 參考 frame 有效；RF 雙天線 OTA 20 組 session 已跑完，但前後 control 判定 `DRIFT`（`valid_run = false`），RF 結果僅供趨勢參考。細節與上機紀錄見根目錄 **`HANDOVER_SHIHTING.md`**。
> - ✅ **硬體補測**（2026-12-12 晚間，同一組 USRP、MATLAB R2025b）：H0 PASS；`PBJ_narrow` 20／25 dB 以相同設定與 seed 重測，同步率 100%（下午 5%／0%）；每種 `M` 錄 2 個不同時間的 clean session，G3 跨 session 穩定度 PASS；G4 PASS（見 4.C、3.B）。
> - ✅ **新干擾 Sweep／AJ（Arbitrary）／Random**：SIM（`run_24`，200 frames/點）、REC（`run_25`，99 frames）、**RF 雙天線 OTA（`run_35`／`run_36`，100 frames/session）**皆完成。RF 三組 clean control 一致（`valid_run = true`）；以 REC 估計實際接收 SIR 比 nominal 高約 4.2–4.8 dB（見 4.D）。
> - ✅ **Pulse 干擾（2026-12-13，10% duty, 1 ms 雜訊脈衝）**：SIM（`run_26`，200 frames/點，含相位平均 `theory_pulse`）、REC（`run_27`，100 frames）、**RF 雙天線 OTA（`run_37`／`run_38`，13 sessions，`valid_run = true`，0 重錄，13/13 G4 Replay & SHA-256 PASS）**全數完成，7 種干擾情境均具備 SIM／REC／RF 完整實測（見 4.E）。
> - ✅ **延伸離線分析與報告／Demo 工具（2026-12-13）**：Preamble vs Payload 與 Pilot 導頻攻擊（`run_28`，見 4.F）、16-QAM vs 4-QAM REC 全七情境對照（`run_29`，見 4.G）、**16-QAM Dual-TX OTA 精選實測（`run_39`／`run_39b`，19 sessions，`valid_run = true`，19/19 G4 PASS，見 4.G）**、7 種干擾時頻指紋圖與 4-Panel 受害解剖圖（`run_40`）、以及 96×100 影像傳輸 Live／Replay／SIM Demo Dashboard（`run_41`）。

---

## 1. 目前硬體架構（`dual_tx_2901`，2026-12-12 實測設定）

```text
電腦（下午：實驗電腦 MATLAB R2025a；晚間補測：MATLAB R2025b）
 ├── USB 3.0 ──► USRP-2901 (B210, S/N 315EECD, ChannelMapping = [1 2], fc = 905 MHz, tx_gain = 30)
 │                ├── TX Ch 1 (RF A) ──► 天線 1：OFDM (Lab 5: 64-FFT, CP=16, fs=1 MS/s)
 │                └── TX Ch 2 (RF B) ──► 天線 2：BJ / PBJ / Sweep / AJ / Random 干擾（Clean 測試時為全 0）
 └── Ethernet ──► USRP-2920 (N200/N210, 192.168.10.2, RX2 埠, rx_gain = 20)
                  └── 天線 3：僅擷取 Raw IQ 存成 .mat ──► 離線 Receiver (rx/) & 評估 (eval/)
```

- **增益設定**：`run_10_rf_acquire_clean` 與 `run_33_bjpbj_rf_acquire` 使用 `tx_gain = 30`、`rx_gain = 20`（`acq_default_hw.m` 的 dual 預設值仍為 20 / 10）。USRP-2901（B210）的 TX 增益範圍是 `0–89.75 dB`（不同於 2920 的 `0–31 dB`）；**實驗室限制：不可任意調高 `tx_gain`**。此設定下 2920 收到的乾淨訊號 `peak IQ ≈ 0.016`、`MER ≈ 22.3 dB`（原本建議的 `0.1–0.5` 在實驗室限制下達不到，但 gate 與同步仍可穩定運作）。
- **鏈路**：實測為天線 OTA（`cond.link = 'antenna'`），不是線接加衰減器。
- **獨立 DAC back-off**：`acq_txinject(..., separate_channels=true)` 只在任一通道峰值超過 `0.99` 時對兩路等比例縮放，既不會 clip、保留精確數位 SIR，也不會有單通道相加產生的多餘 back-off。
- **SIR 定義提醒**：雙 TX 的 `measured_*_sir_db` 是 **TX 端數位功率比（nominal SIR）**；兩路經不同 RF 路徑／天線到達 2920 RX 後功率比可能改變，報告中不得當作已校正 RF SIR。晚間實測以 REC 估計，接收端 SIR 比 nominal 高約 4.2–4.8 dB（見 4.D）。
- **B210 USB 斷線**：晚間 29 個 session 中有 4 次在 radio 初始化時 `findsdru` 找不到 B210（Windows 裝置管理員另有 3 筆已不存在的 NI USRP-2901 項目），等 15 s 重試即恢復、未遺失資料。建議改接主機板直連的 USB 3 埠並確認線材。`run_35` 內建重試，`run_10`／`run_33` 沒有。
- 仍保留舊版 `topology = 'legacy'`（2920 單 TX 數位相加 → 2901 RX）相容性。

---

## 2. 目錄結構（主要程式碼位於 `ofdm_interf/`）

```text
HANDOVER_SHIHTING.md            # shihting 分支的實測紀錄、Bug 修正與接手事項（2026-12-12）
ofdm_interf/
├── common/
│   ├── ofdm_config.m           # Lab 5 參數（fc=905 MHz, fs=1 MHz, 64-FFT, CP=16, 48 data + 4 pilots）
│   ├── build_frame.m           # Lab 5 原始 TX frame 產生器
│   ├── make_tx_frame.m         # 固定 seed 可重現 TX frame
│   ├── bjpbj_scenarios.m       # 唯一情境定義：預設 BJ / PBJ_narrow / PBJ_half（SIM/REC/RF 共用）；(P, true) → Sweep / AJ / Random（SIM/REC 與 run_35 RF）
│   ├── pulse_scenarios.m       # Pulse 脈衝干擾定義（10% duty, 1 ms 雜訊脈衝，SIM/REC/RF 共用）
│   ├── bjpbj_grid.m            # 掃描條件產生器
│   └── bjpbj_relabel.m         # 依檔名／label 還原情境名稱
├── acq/                        # 硬體擷取層（只存原始 IQ，不做解調）
│   ├── acq_default_hw.m        # 硬體預設值（dual_tx_2901 預設 tx_gain=20, rx_gain=10；實測腳本改用 30 / 20）
│   ├── acq_init_radios.m       # 支援 dual_tx_2901 與 legacy 拓樸
│   ├── acq_txinject.m          # 干擾生成、獨立／合併通道 back-off、數位功率紀錄
│   ├── acq_confirm_rf.m        # 干擾發射前互動確認（輸入 YES）
│   ├── calibrate_gate.m        # TX-idle 雜訊底與 trigger gate 校正（gate = 4 × 各 block 峰值的中位數）
│   ├── acq_capture_raw.m       # 原始 IQ 擷取（只對硬體錯誤重試，no_trigger 計入 FER）
│   └── acq_session.m           # 完整量測 session 管理與 .mat 存檔
├── channel/                    # 模擬通道與干擾產生器
│   ├── intf_generate.m         # 干擾波形（awgn/tone/narrowband/ofdm/pulsed/sweep/arbitrary/random）← 唯一注入點
│   ├── ch_apply.m              # SIM 通道（fading, CFO, 干擾, phase noise, AWGN, IQ, DC）
│   └── rec_inject.m            # REC：在乾淨硬體 IQ 上數位注入干擾並記錄功率
├── rx/                         # 唯一的離線 Receiver（Lab 5 DSP 核心）
│   ├── rx_trigger.m / rx_sync.m / rx_sync_checks.m / rx_demod_frame.m
│   ├── rx_first_copy.m         # 去 DC 相關定位第一份 copy
│   └── rx_process_record.m     # 支援 practical / full_search / genie_timing 三種診斷模式
├── eval/                       # 統一指標、理論線與繪圖
│   ├── eval_frame.m / eval_aggregate.m / eval_wilson.m
│   ├── eval_run_sim.m / eval_run_rec.m / eval_process_rf.m
│   ├── eval_results_table.m    # 統一輸出表（含 in-burst / frame-avg SIR、有效樣本數）
│   ├── bjpbj_add_measurements.m# 補上中心頻率、頻寬、rho_data/rho_active、subcarrier indices、來源標示
│   ├── theory_bj_pbj.m         # 解析理論 BER（每 tone SJR = SIR * Nb/52，已與 Ideal-CSI 驗證）
│   └── eval_plot_sweep.m
├── scripts/                    # 依編號執行的主腳本（詳見下表）
├── data/                       # 原始 IQ，一個實驗一個資料夾（.mat 不進 Git；每個資料夾有 MANIFEST.csv，路徑由 common/exp_data_dir.m 統一管理）
│   ├── clean/                  # run_10 乾淨基準擷取（run_11 baseline、run_23/25/27/29 REC 的來源）
│   ├── bjpbj_4qam/             # run_33 BJ／PBJ 雙 TX 擷取（shihting 12/12 下午）
│   ├── pbj_narrow_rerun_4qam/  # 12/12 晚間 PBJ_narrow 20／25 dB 重測（與 bjpbj_4qam 同名 label，所以分開存放）
│   ├── sweep_aj_random_4qam/   # run_35 Sweep／AJ／Random 擷取 + session_log
│   ├── pulse_4qam/             # run_37 Pulse 擷取 + session_log
│   └── ota_16qam/              # run_39 16-QAM 擷取 + session_log
├── tools/
│   └── capture_manifest.py     # 把 RF_*.mat 依實驗分類、核對 SHA-256、寫 MANIFEST.csv（預設 dry run；每台有擷取檔的電腦各跑一次）
├── results/                    # CSV 摘要、checksum、圖（.mat 已被 .gitignore 忽略）
│   ├── figures_sweep_aj_random/# run_24 的 9 張圖（PNG），06–09 為六種情境同圖比較
│   ├── figures_rec_ext/        # run_25 的 8 張圖（REC、SIM vs REC）
│   ├── figures_rf_ext/         # run_36 的 10 張圖（RF、SIM vs REC vs RF，含估計接收 SIR）
│   ├── figures_pulse/          # run_26 / run_27 的 Pulse SIM、REC、理論線與 7 情境總圖
│   ├── figures_rf_pulse/       # run_38 的 8 張圖（Pulse SIM/REC/RF、接收 SIR 平移、等平均功率 vs BJ）
│   ├── figures_preamble_pilot/ # run_28 的 6 張圖（Preamble vs Payload、Pilot 攻擊與 per-tone BER）
│   ├── figures_rec_16qam/      # run_29 的 6 張圖（16-QAM vs 4-QAM 全 7 情境 REC 對照）
│   ├── figures_rf_16qam/       # run_39b 的 5 張圖（16-QAM RF 實測、估計接收 SIR、16-QAM vs 4-QAM RF）
│   └── figures_report_visuals/ # run_40 / run_41 的報告視覺化圖（7 種干擾時頻指紋、4-Panel 解剖圖、Demo 預覽）
├── HARDWARE.md                 # 實驗室操作速查表
└── verify_py/                  # 原始 Python/numpy 鏡像驗證（尚未包含 sweep/arbitrary/random）
```

---

## 3. 快速上手與執行順序

- **Git Clone（建議）**：`git clone https://github.com/liftleaf1105/communication_lab_fp_g4.git`，切到所需分支（`shihting`：硬體實測；`sweep-aj-random-jammers`：新干擾 + 合併 `shihting`），在 MATLAB 開啟 `ofdm_interf/` 後執行 `startup`。
- **ZIP**：repo 中的 `ofdm_interf.zip` 為 2026-12-11 版本，**不含**之後的硬體修正與新干擾，請改用 Git。

### A. 純軟體驗證、模擬與視覺化（不需 USRP）
```matlab
startup
run_00_sim_selftest             % Gate G1：loopback 0 err、AWGN vs 理論、CFO ±30 kHz、smoke test、第 5 節 Sweep/AJ/Random 檢查
run_22_sim_bj_pbj               % Gate G2：4-QAM Clean/BJ/PBJ_narrow/PBJ_half + 理論疊圖 → results/sim_bjpbj.csv
run_24_sim_sweep_aj_random      % 同 run_22 設定：Clean/Sweep/AJ/Random + 理論（AJ、Random）+ 六情境同圖 → results/sim_sweep_aj_random.csv
run_26_sim_pulse                % Pulse SIM（SIR −10:5:25 dB）+ 相位平均 theory_pulse + 七情境同圖 → results/sim_pulse.csv
run_28_sim_preamble_vs_payload  % Preamble vs Payload 時域攻擊 & Pilot vs Data-only 頻域攻擊 → results/sim_preamble_pilot.csv
run_29_rec_16qam_vs_4qam        % 16-QAM REC（BJ/PBJ/Pulse）vs 4-QAM REC 對照 → results/rec_16qam.csv
run_40_report_visuals           % 產出 7 種干擾時頻指紋圖 + 4-Panel 受害解剖圖 → results/figures_report_visuals/
run_41_demo_dashboard           % 開啟 96×100 影像傳輸 2×2 Demo 儀表板（預設 SIM 模式，可切換 REPLAY / LIVE USRP）
```

### B. 實體硬體流程（接上 USRP-2901 + USRP-2920）

| 步驟 | 腳本 | 說明與通過門檻 | 2026-12-12 狀態 |
|---|---|---|---|
| **1. H0 檢查** | `run_01_hw_check` | **不發射**。確認 Toolbox、`findsdru` 找到 2901 與 2920、2920 RX 30 blocks 無 overflow → `H0 PASS` | ✅ PASS（下午 `results/hw_check.csv`；晚間 `hw_check_rerun_20261212.csv`） |
| **2. Clean 擷取** | `run_10_rf_acquire_clean` | 先填寫 `cond.distance_m` 與 `cond.link`；每種 `M` 至少錄 2 個不同時間 session（`RF_clean_dual_*.mat`） | 下午每種 `M` 1 個（15:39／15:40）；✅ 晚間每種 `M` 2 個（4-QAM 19:53／20:15，16-QAM 19:54／20:15） |
| **3. G3 Baseline** | `run_11_rf_baseline` | 驗證 sync ≥ 99%、4-QAM BER 上界 < 1e-4、`stale_frame = 0`、跨 session MER 差 ≤ 1 dB → **PASS 才繼續** | ✅ 下午 PASS（依 HANDOVER）；晚間 3/4 session PASS：4-QAM 19:53 有 1 個 frame 大量錯誤（BER 1.88e-4，FER 0.01）未過 BER 上界；跨 session MER 差 4-QAM 0.89 dB、16-QAM 0.07 dB → PASS |
| **4. G4 Replay** | `run_12_replay_check` | 離線重跑所有 `RF_*.mat`，驗證 bit-exact 一致與完整 ledger，產生 `results/capture_checksums.csv` | ✅ PASS（下午 `capture_checksums.csv`；晚間 `capture_checksums_rerun_20261212.csv`；RF session 的 sha256 在 `capture_checksums_rf_20261212.csv`） |
| **5. REC 評估** | `run_23_rec_bj_pbj` | 用通過 G3 的乾淨硬體 IQ 離線注入 BJ/PBJ | ✅ 下午 100/100 frame（`results/rec_bjpbj.csv`）；晚間以新 baseline 重跑 99 frames（`rec_bjpbj_rerun_20261212.csv`） |
| **5b. REC 新干擾** | `run_25_rec_sweep_aj_random` | 同 run_23 的參考 frame 與 seed，離線注入 Sweep/AJ/Random（**不發射**） | ✅ 99 frames（晚間 baseline，`results/rec_sweep_aj_random.csv`） |
| **6. Dual-TX 干擾擷取** | `run_33_bjpbj_rf_acquire` | 核准後設 `dry_run = false`、填 `cond`、輸入 `YES`；自動前後各錄一組 clean control | ✅ 20 session；⚠️ **目前程式為 `dry_run = false`、`skip_prompt = true`，執行即直接發射且不再詢問**，合併回 `main` 前請恢復 `dry_run = true` 與逐次確認 |
| **7. RF 分析** | `run_34_bjpbj_rf_eval` | 檢查前後 control 是否 drift（MER 差 ≤ 1 dB）、匯出 `results/rf_bjpbj.csv` 與 SIM/REC/RF 對照圖 | ⚠️ 下午 `DRIFT`（`valid_run = false`）；晚間 PBJ_narrow 20／25 dB 重測見 4.C |
| **8. 新干擾 RF 擷取** | `run_35_ext_rf_acquire` | Sweep/AJ/Random × SIR 0–25 dB + BJ／PBJ_half 10、15 dB 同場錨點（沿用 run_33 seed）+ 前／中／後 3 組 clean control；順序以固定 seed 打亂；背景雜訊峰值 > 2 × `ctrl_pre` 或 > 5 個 `no_trigger` 時自動重錄一次；擷取存在 `data/rf_ext/`。**預設 `dry_run = true` 且逐次 `YES`**，由呼叫端設定 `dry_run = false`（批次核准時 `skip_prompt = true`）；`resume = true` 可續跑 | ✅ 25 session（19:54–20:14），0 個被標記重錄 |
| **9. 新干擾 RF 分析** | `run_36_ext_rf_eval` | 與 run_34 相同的 receiver 與 drift 規則；以 REC 估計接收 SIR；匯出 `results/rf_sweep_aj_random.csv`、`rf_sweep_aj_random_sir_offset.csv` 與 `figures_rf_ext/` | ✅ `valid_run = true` |
| **10. Pulse REC** | `run_27_rec_pulse` | 以乾淨硬體 IQ 離線注入 Pulse（SIR −10:5:25 dB，**不發射**） | ✅ 100 frames（`results/rec_pulse.csv`） |
| **11. Pulse RF 擷取** | `run_37_pulse_rf_acquire` | Pulse（SIR −10:5:25 dB，8 點）+ BJ 10／15 dB 錨點 + 前／中／後 3 組 clean control（共 13 sessions，固定 seed 37 打亂），存在 `data/rf_pulse/`；**預設 `dry_run = true`** | ✅ 13 sessions（2026-12-13 14:04–14:15），0 組重錄、0 次斷線 |
| **12. Pulse RF 分析** | `run_38_pulse_rf_eval` | `practical`/`full_search` 評估、drift rule、接收端 SIR 估計、G4 replay & SHA-256 校驗、3 組對照圖（含等平均功率 Pulse vs BJ） | ✅ `valid_run = true`，13/13 G4 PASS（`results/rf_pulse.csv`） |
| **13. 16-QAM RF 擷取** | `run_39_16qam_rf_acquire` | `BJ`/`PBJ_narrow`/`Sweep`（5–20 dB）+ `Pulse`（0–15 dB）+ 前／中／後 3 組 control（19 sessions），存在 `data/ota_16qam/`；**預設 `dry_run = true`** | ✅ 19 sessions（2026-12-13 15:11–15:34），`Sweep +20` 遇外部訊號中止後以 `resume` 補齊 |
| **14. 16-QAM RF 分析** | `run_39b_16qam_rf_eval` | 16-QAM drift rule（MER 差 ≤ 1 dB 且 sync ≥ 99%）、接收端 SIR 估計、G4 replay & SHA-256、16-QAM vs 4-QAM RF 圖 | ✅ `valid_run = true`，19/19 G4 PASS（`results/rf_16qam.csv`） |

---

## 4. 情境定義與已驗證結果摘要

七組情境在相同 in-burst `sir_db` 下具有相同的干擾開啟時數位功率（`Pulse` 10% duty 的整張 frame 平均干擾功率低 10 dB，等平均功率比較見 4.E）：

| 情境 | `intf_generate` 類型 | 中心偏移 / 頻寬 | 受影響 Data Tones | 受影響 Pilots | `rho_data` | `rho_active` |
|---|---|---|---|---|---|---|
| `BJ` | `awgn` | 0 Hz / 1 MHz | 48 / 48 | 4 / 4 | 1.000 | 1.000 |
| `PBJ_narrow` | `narrowband` | +218.75 kHz / 100 kHz | 7 / 48 (`[11..17]`) | 0 / 4 | 0.146 | 0.135 |
| `PBJ_half` | `narrowband` | −203.125 kHz / 406.25 kHz | 24 / 48 (`[-26..-1]`) | 2 / 4 (`-21, -7`) | 0.500 | 0.500 |
| `Sweep` | `sweep` | 中心 0 Hz，瞬時 100 kHz，每 1 ms 掃過 812.5 kHz（每 symbol 移動 65 kHz） | 每 symbol 約 6–7 個，整張 frame 48 / 48 都會被掃到 | 隨時間 4 / 4 | — | — |
| `AJ` | `arbitrary` | `d = √(2/3)` 於 `[-26..-14]`、`√(4/3)` 於 `[-13..-1]`、其餘 0（Kaplan AJ2，ρ = 0.5） | 24 / 48 (`[-26..-1]`，後半功率 2 倍) | 2 / 4 (`-21, -7`) | 0.500（標稱） | 0.500（標稱） |
| `Random` | `random` | 每個 OFDM symbol，52 個 active tone 各以機率 ρ = 0.25 被干擾 | 平均 12 / 48 每 symbol（隨機） | 平均 1 / 4 每 symbol | 0.25（期望值） | 0.25（期望值） |
| `Pulse` | `pulsed` (`noise`) | 0 Hz / 1 MHz，10% duty、週期 1 ms（每 1000 samples 開 100 samples ≈ 1.25 symbol） | 開啟時 48 / 48（時域約 10%） | 開啟時 4 / 4 | — | — |

> `Sweep`／`AJ`／`Random` 的 `rho_*` 與覆蓋欄位在 CSV 中為 `NaN`（`bjpbj_add_measurements` 只定義 `awgn`／`narrowband`，與 `pulsed` 相同），上表為標稱值。

### A. SIM（4-QAM、SNR 30 dB、CFO 0、無 fading、200 frames/點、seed0 2200）

`results/sim_bjpbj.csv`（`run_22`）與 `results/sim_sweep_aj_random.csv`（`run_24`），**genie timing BER**：

| SIR (dB) | −5 | 0 | 5 | 10 | 15 | 20 | 25 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `BJ` | 0.43 | 0.25 | 0.065 | 3.2e-3 | 0 | 0 | 0 |
| `PBJ_narrow` | 0.15 | 0.068 | 0.050 | 0.025 | 5.6e-3 | 1.1e-4 | 0 |
| `PBJ_half` | 0.32 | 0.22 | 0.089 | 0.017 | 2.4e-4 | 0 | 0 |
| `Sweep` | 0.31 | 0.15 | 0.070 | 0.024 | 2.6e-3 | 1.9e-5 | 0 |
| `AJ` | 0.34 | 0.22 | 0.090 | 0.017 | 4.9e-4 | 0 | 0 |
| `Random` | 0.36 | 0.22 | 0.10 | 0.025 | 1.3e-3 | 5.2e-7 | 0 |

（0 = 200 frames 內無錯誤）

- **`practical` 同步**：六種情境在 SIR ≤ 10 dB 時 sync ≤ 0.03（FER = 1），SIR ≥ 15 dB 時 sync = 1。`practical` FER 於 15 / 20 dB：BJ 0 / 0、PBJ_narrow 1 / 0.57、PBJ_half 0.78 / 0、Sweep 1 / 0.185、AJ 0.965 / 0、Random 1 / 0.005。
- **BJ / PBJ 交叉現象**：低 SIR（0 dB）`PBJ_narrow (0.0685) < PBJ_half (0.2233) < BJ (0.2501)`；中高 SIR（+15 dB）`BJ (0) < PBJ_half (2.39e-4) < PBJ_narrow (5.58e-3)`。Sweep 的瞬時頻寬與 PBJ_narrow 相同（100 kHz），在 −5、0、15、20 dB 時 BER 介於 PBJ_narrow 與 BJ／PBJ_half 之間；5–10 dB 時與 PBJ_narrow 相近、略高於 BJ。
- **AJ vs PBJ_half**（同一組 tone、同總功率、功率比 1:2）：−5～10 dB BER 幾乎相同，15 dB 時 AJ 較高（4.9e-4 vs 2.4e-4）；與 Kaplan 碩論 Sec. 4.5.3（Fig. 4.11）「AJ2 與 PBJ(ρ = 0.5) BER 幾乎相同」一致。
- **理論對照**（`theory_bj_pbj`，+1.8 dB LS 損失）：genie BER 的模擬／理論比值：BJ 在 −5～10 dB 為 1.2–1.4；PBJ_half 由 −5 dB 的 1.73 降到 10 dB 的 0.95、15 dB 的 0.72，AJ 幾乎相同（1.84 → 0.97 → 0.72）；Random 在 10 dB 為 0.99，但低 SIR 偏離較大（−5 dB 為 3.5），可能因 preamble 期間被打到的 tone 整張 frame 的通道估計都受影響（尚未另做實驗驗證）。Sweep 無同假設下的封閉解，不畫理論線。

### B. REC（真實 OTA 乾淨 IQ + 數位注入，`results/rec_bjpbj.csv`，100 frames）

| SIR (dB) | 情境 | SIM BER (genie) | REC BER (genie) | REC MER (dB) |
|---:|---|---:|---:|---:|
| ∞ (`none`) | Clean | 0 | 0 | 22.24 |
| 0 | `PBJ_narrow` | 6.85e-2 | 6.95e-2 | −4.53 |
| 0 | `PBJ_half` | 2.23e-1 | 2.21e-1 | −9.08 |
| 0 | `BJ` | 2.50e-1 | 2.52e-1 | −5.87 |
| +15 | `BJ` | 0 | 1.04e-6 | 12.83 |
| +15 | `PBJ_half` | 2.39e-4 | 3.29e-4 | 12.09 |
| +15 | `PBJ_narrow` | 5.58e-3 | 5.79e-3 | 11.50 |
| +20 | `PBJ_narrow` | 1.10e-4 | 1.15e-4 | 16.54 |

- REC 重現 SIM 的 BJ/PBJ 交叉現象；`practical` 模式 `none` 與 SIR ≥ 15 dB 皆 100% 同步，SIR ≤ 10 dB 為 0。
- 晚間以新 clean capture（4-QAM 20:15，99 frames）重跑（`rec_bjpbj_rerun_20261212.csv`），結果與上表相近：genie BER `BJ` 0 dB 0.246、`PBJ_half` 0 dB 0.218、`PBJ_narrow` 0 dB 0.0689、`PBJ_half` 15 dB 3.06e-4、`PBJ_narrow` 15 dB 6.33e-3、20 dB 1.69e-4；clean MER 22.60 dB。唯 `PBJ_half` 0 dB 的 MER 為 −30.0 dB（下午 −9.1 dB，BER 相同），原因尚未調查。

**Sweep／AJ／Random REC**（`results/rec_sweep_aj_random.csv`，99 frames，genie timing BER，REC / SIM）：

| SIR (dB) | −5 | 0 | 5 | 10 | 15 | 20 | 25 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `Sweep` | 0.301 / 0.306 | 0.148 / 0.150 | 0.072 / 0.070 | 0.022 / 0.024 | 2.8e-3 / 2.6e-3 | 4.0e-5 / 1.9e-5 | 0 / 0 |
| `AJ` | 0.335 / 0.339 | 0.212 / 0.221 | 0.099 / 0.090 | 0.018 / 0.017 | 4.1e-4 / 4.9e-4 | 0 / 0 | 0 / 0 |
| `Random` | 0.359 / 0.363 | 0.212 / 0.216 | 0.097 / 0.100 | 0.024 / 0.025 | 1.4e-3 / 1.3e-3 | 1.1e-6 / 5.2e-7 | 0 / 0 |

- `practical` 同步與 SIM 相同：SIR ≤ 10 dB 約 0（≤ 1%），≥ 15 dB 為 100%；數位注入 SIR 與設定差 ≤ 0.03 dB。

### C. RF 雙天線 OTA 干擾（`results/rf_bjpbj.csv`，`practical`，nominal SIR 未校正，約 100 frames/session）

| Nominal SIR (dB) | BJ（BER / MER / Sync） | PBJ_half（BER / MER / Sync） | PBJ_narrow（BER / MER / Sync） |
|---:|---|---|---|
| 0 | 2.03e-2 / 5.5 dB / 1% | 5.67e-2 / 3.2 dB / 1% | 4.74e-2 / 0.7 dB / 5% |
| 5 | 1.33e-3 / 9.1 dB / 99% | 9.38e-3 / 8.3 dB / 94% | 2.11e-2 / 5.4 dB / 82% |
| 10 | 5.79e-6 / 13.8 dB / 90% | 5.34e-3 / 11.6 dB / 96% | 3.60e-3 / 12.2 dB / 100% |
| 15 | 0 / 17.6 dB / 99% | 9.77e-6 / 17.3 dB / 96% | 2.77e-5 / 17.3 dB / 94% |
| 20 | 0 / 19.9 dB / 100% | 0 / 19.9 dB / 88% | 5.42e-4 / 18.0 dB / 5%* |
| 25 | 0 / 21.1 dB / 100% | 0 / 21.2 dB / 94% | NaN / NaN / 0%* |

- **`DRIFT`**：`ctrl_pre` sync 94%、MER 15.6 dB，`ctrl_post` sync 1%、MER 20.6 dB，前後 control 不一致 → `valid_run = false`。
- \*實測 16:29–16:41 與 16:50 遇到實驗室 905 MHz 外部訊號（大量 `no_trigger`），影響 `PBJ_narrow` 20 / 25 dB 與 `ctrl_post`。
- RF 的接收端 SIR 與 TX 數位設定不同（nominal），且干擾與 burst 同步發射，所以 5–10 dB 仍可高機率同步，**不可與 SIM/REC 的 SIR 直接對齊**（接收 SIR 估計見 4.D）。

**晚間重測 PBJ_narrow 20／25 dB**（同 `run_33` 設定、label 與 seed，前後各一組 clean control，`results/rf_pbj_narrow_rerun_20261212.csv`）：

| Session | 下午（BER / MER / Sync） | 晚間（BER / MER / Sync / FER） |
|---|---|---|
| `ctrl_pre` | – / 15.6 dB / 94% | 0 / 22.6 dB / 100% / 0 |
| `PBJ_narrow` 20 dB | 5.42e-4 / 18.0 dB / 5% | 1.04e-6 / 19.1 dB / 100% / 0.01 |
| `PBJ_narrow` 25 dB | NaN / NaN / 0% | 0 / 20.9 dB / 100% / 0 |
| `ctrl_post` | – / 20.6 dB / 1% | 0 / 22.6 dB / 97% / 0.03 |

- 無外部訊號時兩點同步正常，與 HANDOVER 的外部干擾解釋一致（但不能證明）。`run_34` 規則要求每組 control FER ≤ 0.01，`ctrl_post` 有 3/100 frame 未同步（`full_search` 也一樣，非 gate 問題），故仍判 `DRIFT`（兩組 MER 差僅 0.08 dB）。

### D. RF 新干擾（`run_35`／`run_36`，`results/rf_sweep_aj_random.csv`，`practical`，100 frames/session，nominal SIR）

| Nominal SIR (dB) | `Sweep` | `AJ` | `Random` | `BJ`（同場） | `PBJ_half`（同場） |
|---:|---|---|---|---|---|
| 0 | sync 0% | sync 0% | sync 0% | – | – |
| 5 | 2.6e-2（sync 37%） | 2.7e-2（sync 24%） | 2.3e-2（sync 84%） | – | – |
| 10 | 4.6e-3 | 1.3e-3 | 9.9e-4 | 2.3e-5 | 8.5e-4 |
| 15 | 9.3e-5（FER 0.55） | 1.0e-6 | 4.2e-6 | 0 | 0 |
| 20 | 2.6e-5 | 0 | 0 | – | – |
| 25 | 0 | 2.9e-4（1 個 frame） | 0 | – | – |

（表內為 BER；SIR ≥ 10 dB 所有 session sync ≥ 99%）

- **有效性**：3 組 clean control MER 22.09／22.78／22.39 dB、FER 0／0／0 → `valid_run = true`。各 session 背景雜訊峰值 4.51e-4–5.02e-4，無 session 因疑似外部訊號重錄。
- **接收 SIR 估計**（`rf_sweep_aj_random_sir_offset.csv`）：同情境、同 SIR 下比較 RF 與 REC（數位注入，SIR 精確）在 48 個 data tone 的超額誤差功率（每 tone EVM² 減 clean control），只用 ≥ 90/100 frame 解出的點（部分同步時被解出的 frame 偏好，會高估）。中位數：`BJ` 4.16、`PBJ_half` 4.33、`Random` 4.28、`AJ` 4.41、`Sweep` 4.78 dB（單點 4.0–6.8 dB；`Sweep` 10 dB 6.8、`Random` 10 dB 5.5 偏高，原因未調查）。即干擾到達 2920 時比 nominal 弱約 4.2–4.8 dB；平移後 RF 曲線在 10–20 dB 與 REC/SIM genie 曲線重合（`figures_rf_ext/06–10`）。
- **同步差異**：RF 在 nominal 5 dB（估計接收約 9 dB）已有 24–84% 同步，SIM/REC 需 15 dB；RF 干擾只在 burst 期間發射（SIM/REC 為整段連續），報告中需註明。
- `AJ` 25 dB 的 BER 2.9e-4 來自單一 frame（FER 0.01），與 4-QAM clean 19:53 的單一錯誤 frame 類似，原因尚未調查。

### E. Pulse 干擾（10% duty, 1 ms，`run_26`/`run_27`/`run_37`/`run_38`，2026-12-13）

| In-burst SIR (dB) | Frame-avg SIR (dB) | SIM BER (`genie`) | REC BER (`genie`) | RF Sync (`practical`) | RF BER (`practical`) | RF FER | RF MER (dB) | RF Back-off |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| −10 | 0.0 | `1.28e-1` | `1.34e-1` | 78% | `3.25e-2` | 1.00 | 6.03 | `5.60 dB` |
| −5 | +5.0 | `7.68e-2` | `7.35e-2` | 76% | `1.17e-2` | 1.00 | 11.06 | `0.78 dB` |
| 0 | +10.0 | `2.76e-2` | `2.40e-2` | 90% | `1.22e-3` | 1.00 | 14.87 | `0 dB` |
| +5 | +15.0 | `3.02e-3` | `3.04e-3` | 100% | `6.88e-5` | 0.34 | 17.04 | `0 dB` |
| +10 | +20.0 | `4.79e-5` | `8.75e-5` | 100% | `0` | 0 | 21.11 | `0 dB` |
| +15～+25 | +25～+35 | `0` | `0` | 100% | `0` | 0 | 22.99–24.07 | `0 dB` |
| **BJ +10（同場錨點）** | +10.0 | `3.2e-3` | `~0` | 100% | `0` | **0** | **14.43** | `0 dB` |
| **BJ +15（同場錨點）** | +15.0 | `0` | `1.04e-6` | 100% | `0` | **0** | **18.39** | `0 dB` |

- **有效性**：前／中／後 3 組 clean control `MER = [23.81, 23.49, 23.69] dB`（最大差 0.32 dB）、`FER = [0, 0, 0]` → **`valid_run = true`**；13/13 檔案 G4 重播與 SHA-256 皆 PASS（`capture_checksums_rf_pulse_20261213.csv`），全程 0 重錄、0 USB 斷線。
- **接收 SIR 偏移**：同場 `BJ` 錨點中位數 `+6.66 dB`（6.56–6.75 dB），`Pulse` 中位數 `+7.42 dB`（`+10 dB` 單點 `+6.73 dB`）；平移後 RF BER 曲線與 SIM／REC `genie_timing` 曲線重合（`figures_rf_pulse/04`）。
- **時域功率集中交叉現象**：以相同**整張 frame 平均干擾功率（Frame-avg SIR）**比較，低平均 SIR（0 dB）時 `Pulse` BER 低於 `BJ`（90% 時間乾淨）；約 +5 dB 交叉；中高平均 SIR（+10～+20 dB）時 `Pulse` 遠劣於 `BJ`。同場 RF `Frame-avg SIR = +10 dB` 下，`BJ (+10 dB)` 與 `Pulse (0 dB)` 平均 MER 幾乎相等（`14.43` vs `14.87 dB`），但 `BJ` 零錯誤（FER 0%）、`Pulse` 卻造成 **FER 100%（BER 1.22e-3）**。
- **Back-off 註記**：僅 `−10 dB`（平均 5.60 dB）與 `−5 dB`（平均 0.78 dB）在雙天線發射端觸發 DAC 防削波 back-off，平移至估計接收 SIR 後與無 back-off 的 SIM／REC 曲線一致。

### F. 目標型干擾離線分析（Preamble vs Payload、Pilot 攻擊，`run_28_sim_preamble_vs_payload`，4-QAM SIM）

- **時域精準打擊**：`BJ_payload`（只打 96.15% 資料區）在 `SIR ≥ 0 dB` 維持 100% 同步；`BJ_preamble`（僅打前 320 samples = **3.85% 時間**，總能量少 14.15 dB）在 `SIR ≤ 5 dB` 即讓同步歸零，且在 `genie_timing` 下因摧毀 LTS 通道估計，於相同總能量（`Frame-avg SIR ≈ 14–15 dB`）造成 `BER = 0.115`（較 `BJ_all` 的 `5.2e-7` 高出 >200,000 倍）。
- **導頻攻擊（`SIR = 10 dB`，`figures_preamble_pilot/06`）**：`PBJ_data_only`（7 data、0 pilot）誤差僅限被干擾載波（其餘 41 載波 BER = 0）；移頻蓋住 1 根 pilot（`PBJ_pilot_hit`）使所有未干擾載波集體出現 ~1% BER；`Pilot_only`（**0 data 載波被打**、僅打 4 根 pilot）因相位追蹤崩潰使全部 48 根資料載波集體達 ~13.5% BER（整體 13.7%，為 `BJ_all` 的 42 倍）。

### G. 16-QAM vs 4-QAM REC 全七情境對照與 16-QAM Dual-TX OTA 實測（`run_29`、`run_39`/`run_39b`）

**1. 16-QAM REC 全七情境（`run_29_rec_16qam_vs_4qam`，100 frames 真實 16-QAM 硬體 IQ）**：
- 乾淨 16-QAM baseline 本身 `MER = 22.25 dB`、`BER = 3.85e-5`、`FER = 0.16`；全部 7 種干擾（`BJ`/`PBJ_narrow`/`PBJ_half`/`Sweep`/`AJ`/`Random`/`Pulse`）皆已完成 REC 實測（`results/rec_16qam.csv`、`results/figures_rec_16qam/`）。
- **高階調變代價（約 6–7 dB）**：16-QAM 各干擾 BER 曲線較 4-QAM 右移約 6–7 dB，`BJ` vs `PBJ_narrow` 交叉點由 ~6 dB 右移至 **~13.5 dB**；於 `SIR = 25 dB` 時 4-QAM 已全數零錯誤，16-QAM 面對 `PBJ_narrow`（`1.29e-3`）、`Sweep`（`5.54e-4`）、`Random`（`3.69e-4`）仍維持高誤碼（FER 93–100%）。
- **AJ vs PBJ_half 一致性保留**：在 16-QAM 下 `AJ` 與 `PBJ_half`（同為 ρ = 0.5）於 −5～25 dB 的 BER 依舊幾乎完全重合（如 15 dB：`2.87e-2` vs `2.91e-2`；25 dB：`2.00e-4` vs `2.23e-4`），再次驗證 Kaplan 結論跨調變階數成立。
- **同步率與 QAM 階數無關**：16-QAM 與 4-QAM 的 `practical` 同步率曲線幾乎重疊（STS/LTS 前導碼與資料調變階數無關）。

**2. 16-QAM Dual-TX OTA 精選實測（`run_39`/`run_39b`，`results/rf_16qam.csv`，100 frames/session，nominal SIR）**：

| Nominal SIR (dB) | `BJ` (BER / Sync) | `PBJ_narrow` (BER / Sync) | `Sweep` (BER / Sync) | `Pulse` *(frame-avg +10 dB)* (BER / Sync) |
|---:|---|---|---|---|
| 0 | – | – | – | `1.66e-2` / 92% |
| 5 | **`6.76e-2`** / 100% | `4.13e-2` / 87% | `5.65e-2` / 85% | `8.89e-3` / 95% |
| 10 | `7.98e-3` / 100% | **`2.12e-2`** / 100% | **`2.03e-2`** / 100% | `2.53e-4` / 99% |
| 15 | `3.10e-4` / 100% | **`6.41e-3`** / 100% | **`4.44e-3`** / 100% | `5.84e-5` / 99% (`FER 0.18`) |
| 20 | `6.88e-5` / 100% | **`6.31e-4`** / 100% | **`2.26e-4`** / 100% | – |

- **有效性與偏移**：3 組 clean control `MER = [23.52, 23.40, 23.60] dB`（最大差 0.21 dB）、`Sync = [1, 1, 1]`、`BER ≈ 2.7e-5–3.7e-5`（`FER = 0.10–0.13`，屬 16-QAM 底噪）→ **`valid_run = true`**；19/19 檔案 G4 重播與 SHA-256 皆 PASS（`capture_checksums_rf_16qam_20261213.csv`）。接收 SIR 偏移中位數：`BJ` `+7.06 dB`、`Sweep` `+6.86 dB`；平移後 16-QAM RF 與 16-QAM REC 曲線高度吻合（`figures_rf_16qam/02`）。
- **OTA 實機交叉與高階脆弱度**：在 `Nominal 5 dB`（RX ~12 dB），`BJ` 仍差於 `PBJ_narrow`（`6.76e-2` vs `4.13e-2`）；跨過 `10 → 15 → 20 dB` 後發生反轉，`PBJ_narrow` 誤碼率高出 `BJ` 達 **9–21 倍**（且在 15–20 dB 同設定下 4-QAM 早已近乎零誤碼）。

### Receiver 診斷模式

- `practical`：完整 Lab 5 流程（trigger gate → sync → demod）。SIM/REC 在 SIR ≤ 10 dB 時六種情境都會先在 trigger／sync 失效。
- `full_search`：略過 gate 全窗搜尋（區分是否為 trigger 問題）。
- `genie_timing`：已知起點（SIM/REC 專用，區分 sync 與 demod 損失）。

---

## 5. 結果表主要欄位說明（SIM / REC / RF 統一格式）

所有 `results/*.csv` 皆由 `eval_results_table` + `bjpbj_add_measurements` 產生（`sim_sweep_aj_random.csv` 與 `sim_bjpbj.csv` 欄位相同，共 58 欄）：

- **設定與實測 SIR**：
  - `sir_db` / `configured_in_burst_sir_db`：設定的 in-burst SIR。
  - `measured_in_burst_sir_db`：僅在干擾開啟樣本上實測的數位 SIR（對 Pulse 干擾應與設定值一致）。
  - `measured_frame_avg_sir_db`（別名 `measured_digital_sir_db`）：整張 frame 平均數位 SIR（Pulse duty=$d$ 時約高 $-10\log_{10} d$ dB）。
  - `jammer_on_fraction`：frame 內干擾實際開啟比例（BJ/PBJ/Sweep/AJ/Random = 1，10% Pulse ≈ 0.1）。
- **數位功率與有效樣本數**（皆為數位尺度，**非**校正後 RF dBm）：
  - `signal_power_digital`、`jammer_power_digital`、`jammer_power_on_digital`、`noise_power_digital`、`rx_window_power_digital`。
  - `n_signal_power_valid`、`n_rx_window_power_valid`（RF 僅統計排除 `hw_failed`/`stale_frame` 後的有效紀錄，且 `no_trigger` 空 IQ 不計入零功率）。
- **頻帶覆蓋與來源標示**：
  - `jammer_center_offset_hz`、`jammer_bandwidth_hz`、`rho_data`、`rho_active`、`jammed_data_tones`、`jammed_pilot_tones`、`jammed_data_indices`（Sweep／AJ／Random／Pulse 目前為 `NaN`）。
  - `power_reference`：明確標示 `SIM`、`REC`、`RF` 或 `Dual-TX` 的功率量測點與未校正聲明。

---

## 6. 組員交接：干擾類型擴充現況與待辦

### 新增干擾類型的方法
**不需要修改任何 Receiver（`rx/`）或擷取底層（`acq/`）程式碼！** 只需兩步：

1. 在 `ofdm_interf/channel/intf_generate.m` 的 `switch lower(I.type)` 中新增 `case`（`pulsed`、`sweep`、`arbitrary`、`random` 已內建；後三者的 RF 由 `run_35` 發射）：
   - `sweep`：頻寬 `bw` 的帶限雜訊，中心頻率在 `f_off ± sweep_bw/2` 間每 `period` 個樣本線性掃一次（Schösser et al., arXiv 2606.02102, Sec. III-C-2），對瞬時頻率積分產生相位。
   - `random`：每個 OFDM symbol 內，52 個 active subcarrier 各以機率 `duty` 被干擾（Yun et al., arXiv 2510.02640, Eq. (4)、Sec. VI-A），symbol 邊界對齊 frame。
   - `arbitrary`：依 64 點頻域振幅 `mask` = d(k) 濾波白雜訊（Kaplan AJ：A. Kaplan, ITU 碩論 2020, Sec. 4.3.3、Eq. (4.1)，`‖d‖² = Nρ`；d 全 1 即 BJ、d ∈ {0,1} 即 PBJ；另見 Kaplan et al., ITNAC 2020 與 IEEE TVT 72(5), 2023）。
2. 在情境清單（參考 `common/bjpbj_scenarios.m`）加入新項目，直接沿用 `bjpbj_grid`、`run_22_sim_bj_pbj`、`run_23_rec_bj_pbj`、`run_33_bjpbj_rf_acquire`、`run_34_bjpbj_rf_eval`。`Sweep`／`AJ`／`Random` 由 `bjpbj_scenarios(P, true)` 取得，預設呼叫（含 RF 腳本）不變；檢查項目見 `run_00_sim_selftest` 第 5 節，實驗腳本為 `run_24`（SIM）／`run_25`（REC）／`run_35` + `run_36`（RF）。

### 待辦
1. **BJ／PBJ 全 SIR 有效 RF 曲線**：下午 `run_33` 為 `DRIFT`；晚間只重測 `PBJ_narrow` 20／25 dB，以及 `run_35` 內 `BJ`／`PBJ_half` 10、15 dB 的同場錨點。報告若需要 BJ/PBJ 全 SIR 的有效 RF 曲線，請在無外部訊號時段重跑 `run_33` + `run_34`。
2. **B210 USB**：檢查線材與 USB 3 埠（見第 1 節）；`run_10`／`run_33` 沒有斷線重試。
3. **單一錯誤 frame 與 MER 異常**：4-QAM clean 19:53 與 `AJ` 25 dB 各有 1 個 frame 大量錯誤；晚間 REC `PBJ_half` 0 dB MER −30 dB；`Sweep`／`Random` 10 dB 接收 SIR 估計偏高。尚未調查。
4. **安全預設值**：合併回 `main` 前把 `run_33_bjpbj_rf_acquire.m` 改回 `dry_run = true` 與逐次 `YES` 確認。
5. **Pulse（✅ 已完成）**：已依 `PLAN_PULSE.md` 完成 `pulse_scenarios`、`run_26`（SIM + `theory_pulse`）、`run_27`（REC）、`run_37`/`run_38`（RF 13 sessions，`valid_run = true`），結果見 4.E；另新增 `run_28`（Preamble/Pilot）、`run_29`（16-QAM REC）、`run_40`（報告視覺化）、`run_41`（Demo Dashboard）。
6. **量測欄位標準化**：為時變干擾（Sweep、Random）與 Pulse 定義覆蓋欄位（目前為 `NaN`）。
7. 重建 `ofdm_interf.zip`；`verify_py` 鏡像尚未包含新干擾。
8. 發 Pull Request 合併回 `main`。

---

## 7. Git 與大檔管理規則

- `.gitignore` 已自動忽略 `ofdm_interf/data/*.mat`（原始 IQ）與 `ofdm_interf/results/*.mat`（大型結果檔），**切勿強制 `git add -f` 大型 `.mat`**。
- 請將 `results/*.csv` 與 `results/capture_checksums.csv` 提交進 Git；原始 `.mat` 請備份至實驗室硬碟或雲端。
- `.gitignore` 現在也涵蓋子資料夾（`ofdm_interf/data/**/*.mat`），各實驗資料夾的 `.mat` 不會被加入；要提交的是每個資料夾的 `MANIFEST.csv`（檔名、實驗、干擾、SIR、SHA-256、封存位置）與 `session_log_*.csv`。
- **原始 IQ 的整理方式**：在每台有擷取檔的電腦執行 `python3 ofdm_interf/tools/capture_manifest.py`（先 dry run），確認分類與 SHA-256 後加 `--apply`。它只做改名，不複製、不刪除；SHA-256 與既有 `capture_checksums*.csv` 不符時會中止。擷取檔不進 Git（單檔約 20 MB 且無法壓縮，全部約 1.8 GB），預計以每個實驗一個 tar 檔上傳到共用位置，位置填入 `MANIFEST.csv` 的 `archive` 欄。
- `results/rf_baseline.mat` 內存的是乾淨擷取檔的絕對路徑；搬動 `data/` 後，請在該電腦重新執行 `run_11`（離線）產生新的 baseline，再跑 REC。
- 在 WSL 中以 Windows MATLAB 直接開啟 `\\wsl.localhost\...` 路徑時，`save(..., '-v7.3')`（run_22～run_25 使用）會失敗；請把 repo 放在 Windows 本機磁碟再執行。
- 請勿上傳 IEEE 論文 PDF 至公開 Repository。
