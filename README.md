# Conventional OFDM 干擾環境接收可靠度 — Group 4 交接與使用說明

本專案以 Lab 5 已驗證的 Conventional OFDM 收發機為基礎，建立一套 **SIM（數值模擬）／REC（乾淨硬體 IQ 數位注入）／RF（USRP 實體量測）共用同一套離線 Receiver** 的實驗平台。

> **目前進度（Week 14）**
> - ✅ **軟體模擬與離線管線**：已在 MATLAB R2025b 全數實跑驗證通過（`run_00_sim_selftest` PASS、`run_22_sim_bj_pbj` 完成 200 frames/點、$N_b/52$ 理論換算核對、Pulse SIR 語意、合成 REC／RF 與雙通道 `dual_tx_2901` 模擬驗證皆 PASS）。
> - ⏳ **實體硬體量測**：`dual_tx_2901` 程式已完成並通過離線驗證，尚未接上實體 USRP 實跑；請進實驗室依下方「硬體執行順序」從 H0 開始驗證。

---

## 1. 目前硬體架構（`dual_tx_2901`）

```text
USRP-2901 (B210, USB 3, ChannelMapping = [1 2], tx_gain = 20)
  ├── TX Ch 1 ── OFDM (Lab 5: 64-FFT, CP=16, fs=1 MS/s, fc=905 MHz)
  └── TX Ch 2 ── BJ / PBJ 干擾（Clean 測試時為全 0）
          │
          ▼  RF 鏈路（進實驗室前請與助教確認隔離／衰減與功率上限）
USRP-2920 (N200/N210, Ethernet 192.168.10.2, RX2 埠, rx_gain = 10)
  └── RX ── 僅擷取 Raw IQ 存成 .mat ──► 離線 Receiver (rx/) & 評估 (eval/)
```

- **為什麼用 `tx_gain = 20`**：USRP-2901（B210）的 TX 增益範圍是 `0–89.75 dB`（不同於 2920 的 `0–31 dB`）。進實驗室跑 `run_10` 時請先確認 2920 RX 端的 `peak IQ` 落在約 `0.1–0.5`（避免 clipping 且能穩定開啟 gate）；**若無衰減器切勿以高增益直接線接**。
- **獨立 DAC back-off**：`acq_txinject(..., separate_channels=true)` 只在任一通道峰值超過 `0.99` 時對兩路等比例縮放，既不會 clip、保留精確數位 SIR，也不會有單通道相加產生的多餘 back-off。
- **SIR 定義提醒**：雙 TX 的 `measured_*_sir_db` 是 **TX 端數位功率比（nominal SIR）**；兩路經不同 RF 路徑／天線到達 2920 RX 後功率比可能改變，報告中不得當作已校正 RF SIR。
- 仍保留舊版 `topology = 'legacy'`（2920 單 TX 數位相加 → 2901 RX）相容性。

---

## 2. 目錄結構（主要程式碼位於 `ofdm_interf/`）

```text
ofdm_interf/
├── common/
│   ├── ofdm_config.m           # Lab 5 參數（fc=905 MHz, fs=1 MHz, 64-FFT, CP=16, 48 data + 4 pilots）
│   ├── build_frame.m           # Lab 5 原始 TX frame 產生器
│   ├── make_tx_frame.m         # 固定 seed 可重現 TX frame
│   ├── bjpbj_scenarios.m       # 唯一 BJ / PBJ_narrow / PBJ_half 情境定義（SIM/REC/RF 共用）
│   ├── bjpbj_grid.m            # 掃描條件產生器
│   └── bjpbj_relabel.m         # 依檔名／label 還原情境名稱
├── acq/                        # 硬體擷取層（只存原始 IQ，不做解調）
│   ├── acq_default_hw.m        # 硬體預設值（dual_tx_2901 預設 tx_gain=20, rx_gain=10）
│   ├── acq_init_radios.m       # 支援 dual_tx_2901 與 legacy 拓樸
│   ├── acq_txinject.m          # 干擾生成、獨立／合併通道 back-off、數位功率紀錄
│   ├── acq_confirm_rf.m        # 干擾發射前互動確認（輸入 YES）
│   ├── calibrate_gate.m        # TX-idle 雜訊底與 trigger gate 校正
│   ├── acq_capture_raw.m       # 原始 IQ 擷取（只對硬體錯誤重試，no_trigger 計入 FER）
│   └── acq_session.m           # 完整量測 session 管理與 .mat 存檔
├── channel/                    # 模擬通道與干擾產生器
│   ├── intf_generate.m         # 干擾波形（awgn/tone/narrowband/ofdm/pulsed/sweep/arbitrary/random）← 組員擴充點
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
├── results/                    # CSV 摘要與 checksum（.mat 已被 .gitignore 忽略）
├── HARDWARE.md                 # 實驗室操作速查表
└── verify_py/                  # 原始 Python/numpy 鏡像驗證
```

---

## 3. 快速上手與執行順序（下載即可直接跑）

支援兩種取得方式（**完全無本機絕對路徑相依**）：
- **方式一（Git Clone）**：`git clone -b Ethan https://github.com/liftleaf1105/communication_lab_fp_g4.git`，在 MATLAB 開啟資料夾後執行 `startup`。
- **方式二（直接下載 ZIP）**：下載 repo 中的 `ofdm_interf.zip` 並解壓縮，在 MATLAB 開啟 `ofdm_interf/` 資料夾（會自動執行 `startup.m` 加入所有路徑）。

### A. 純軟體驗證與模擬（不需 USRP）
```matlab
startup
run_00_sim_selftest   % Gate G1：loopback 0 err、AWGN vs 理論、CFO ±30 kHz、smoke test
run_22_sim_bj_pbj     % Gate G2：4-QAM Clean/BJ/PBJ_narrow/PBJ_half + 理論疊圖 → results/sim_bjpbj.csv
```

### B. 實體硬體流程（接上 USRP-2901 + USRP-2920）

| 步驟 | 腳本 | 說明與通過門檻 |
|---|---|---|
| **1. H0 檢查** | `run_01_hw_check` | **不發射**。確認 Toolbox、`findsdru` 找到 2901 與 2920、2920 RX 30 blocks 無 overflow → `H0 PASS` |
| **2. Clean 擷取** | `run_10_rf_acquire_clean` | 先填寫 `cond.distance_m` 與 `cond.link`；每種 `M` 至少錄 2 個不同時間 session（`RF_clean_dual_*.mat`） |
| **3. G3 Baseline** | `run_11_rf_baseline` | 驗證 sync ≥ 99%、4-QAM BER 上界 < 1e-4、`stale_frame = 0`、跨 session MER 差 ≤ 1 dB → **PASS 才繼續** |
| **4. G4 Replay** | `run_12_replay_check` | 離線重跑所有 `RF_*.mat`，驗證 bit-exact 一致與完整 ledger，產生 `results/capture_checksums.csv` |
| **5. REC 評估** | `run_23_rec_bj_pbj` | 用通過 G3 的乾淨硬體 IQ 離線注入 BJ/PBJ（若暫未核准 RF 干擾發射，此項為主要硬體對照結果） |
| **6. Dual-TX 干擾擷取** | `run_33_bjpbj_rf_acquire` | 核准後設 `dry_run = false`、填 `cond`、輸入 `YES`；自動前後各錄一組 clean control |
| **7. RF 分析** | `run_34_bjpbj_rf_eval` | 檢查前後 control 是否 drift（MER 差 ≤ 1 dB）、匯出 `results/rf_bjpbj.csv` 與 SIM/REC/RF 對照圖 |

---

## 4. Week 14 預設情境與已驗證結果摘要

三組情境在相同 `sir_db` 下具有相同的數位干擾總功率（公平比較條件）：

| 情境 | `intf_generate` 類型 | 中心偏移 / 頻寬 | 受影響 Data Tones | 受影響 Pilots | `rho_data` | `rho_active` |
|---|---|---|---|---|---|---|
| `BJ` | `awgn` | 0 Hz / 1 MHz | 48 / 48 | 4 / 4 | 1.000 | 1.000 |
| `PBJ_narrow` | `narrowband` | +218.75 kHz / 100 kHz | 7 / 48 (`[11..17]`) | 0 / 4 | 0.146 | 0.135 |
| `PBJ_half` | `narrowband` | −203.125 kHz / 406.25 kHz | 24 / 48 (`[-26..-1]`) | 2 / 4 (`-21, -7`) | 0.500 | 0.500 |

- **已驗證的 BJ / PBJ 交叉現象**（`results/sim_bjpbj.csv`，4-QAM、SNR 30 dB、genie timing）：
  - 低 SIR（0 dB）：`PBJ_narrow (0.0685) < PBJ_half (0.2233) < BJ (0.2501)`（未受干擾的 subcarrier 仍可正確解調）。
  - 中高 SIR（+15 dB）：`BJ (0) < PBJ_half (2.39e-4) < PBJ_narrow (5.58e-3)`（同總功率集中到少數 tones 反而造成錯誤）。
- **Receiver 診斷模式**：
  - `practical`：完整 Lab 5 流程（`4 × noise_pk` gate → sync → demod）。在 SIR ≤ 10 dB 時會先在 trigger gate 失效。
  - `full_search`：略過 gate 全窗搜尋（區分是否為 trigger 問題）。
  - `genie_timing`：已知起點（SIM/REC 專用，區分 sync 與 demod 損失）。

---

## 5. 結果表主要欄位說明（SIM / REC / RF 統一格式）

所有 `results/*.csv` 皆由 `eval_results_table` + `bjpbj_add_measurements` 產生：

- **設定與實測 SIR**：
  - `sir_db` / `configured_in_burst_sir_db`：設定的 in-burst SIR。
  - `measured_in_burst_sir_db`：僅在干擾開啟樣本上實測的數位 SIR（對 Pulse 干擾應與設定值一致）。
  - `measured_frame_avg_sir_db`（別名 `measured_digital_sir_db`）：整張 frame 平均數位 SIR（Pulse duty=$d$ 時約高 $-10\log_{10} d$ dB）。
  - `jammer_on_fraction`：frame 內干擾實際開啟比例（BJ/PBJ = 1，10% Pulse ≈ 0.1）。
- **數位功率與有效樣本數**（皆為數位尺度，**非**校正後 RF dBm）：
  - `signal_power_digital`、`jammer_power_digital`、`jammer_power_on_digital`、`noise_power_digital`、`rx_window_power_digital`。
  - `n_signal_power_valid`、`n_rx_window_power_valid`（RF 僅統計排除 `hw_failed`/`stale_frame` 後的有效紀錄，且 `no_trigger` 空 IQ 不計入零功率）。
- **頻帶覆蓋與來源標示**：
  - `jammer_center_offset_hz`、`jammer_bandwidth_hz`、`rho_data`、`rho_active`、`jammed_data_tones`、`jammed_pilot_tones`、`jammed_data_indices`。
  - `power_reference`：明確標示 `SIM`、`REC`、`RF` 或 `Dual-TX` 的功率量測點與未校正聲明。

---

## 6. 組員交接：Week 15–16 如何新增干擾類型（Sweep / Arbitrary / Random / Pulse）

**不需要修改任何 Receiver（`rx/`）或擷取底層（`acq/`）程式碼！** 只需兩步：

1. 在 `ofdm_interf/channel/intf_generate.m` 的 `switch lower(I.type)` 中新增 `case`（`pulsed`、`sweep`、`arbitrary`、`random` 已內建，僅供離線 SIM／REC）：
   - `sweep`：頻寬 `bw` 的帶限雜訊，中心頻率在 `f_off ± sweep_bw/2` 間每 `period` 個樣本線性掃一次（Schösser et al., arXiv 2606.02102, Sec. III-C-2），對瞬時頻率積分產生相位。
   - `random`：每個 OFDM symbol 內，52 個 active subcarrier 各以機率 `duty` 被干擾（Yun et al., arXiv 2510.02640, Eq. (4)、Sec. VI-A），symbol 邊界對齊 frame。
   - `arbitrary`：依 64 點頻域振幅 `mask` = d(k) 濾波白雜訊（Kaplan AJ，碩論 Sec. 4.3.3、Eq. (4.1)；d 全 1 即 BJ）。
2. 在情境清單（參考 `common/bjpbj_scenarios.m`）加入新項目，直接沿用 `bjpbj_grid`、`run_22_sim_bj_pbj`、`run_23_rec_bj_pbj`、`run_33_bjpbj_rf_acquire`、`run_34_bjpbj_rf_eval`。`Sweep`／`AJ`／`Random` 由 `bjpbj_scenarios(P, true)` 取得，預設呼叫（含 RF 腳本）不變；檢查項目見 `run_00_sim_selftest` 第 5 節。

---

## 7. Git 與大檔管理規則

- `.gitignore` 已自動忽略 `ofdm_interf/data/*.mat`（原始 IQ）與 `ofdm_interf/results/*.mat`（大型結果檔），**切勿強制 `git add -f` 大型 `.mat`**。
- 請將 `results/*.csv` 與 `results/capture_checksums.csv` 提交進 Git；原始 `.mat` 請備份至實驗室硬碟或雲端。
- 請勿上傳 IEEE 論文 PDF 至公開 Repository。
