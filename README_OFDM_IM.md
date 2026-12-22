# OFDM-IM 抗干擾實作、子載波交錯與 USRP OTA 實測說明（Branch: `repo-reorg`）

> 基於 **Ahmet Kaplan et al., "OFDM-IM Performance Evaluation Under Jamming Attack" (IEEE ITNAC 2020)** 實作完整的 **OFDM with Index Modulation (OFDM-IM)** 收發機、步長-12 子載波交錯（Subcarrier Interleaving）、封閉式 ABEP 理論上界，以及與 Lab 5 傳統 4-QAM OFDM **同速率（`9,600 bits/frame`）、同平均功率**之公平模擬與 **905 MHz USRP Dual-TX OTA 實機對決（42 sessions）**。

---

## 1. 已完成項目總覽

### A. 核心模組（`ofdm_interf/im/`，不改動既有 `rx/` 與 `acq/` 核心）
| 檔案 | 功能說明 |
|---|---|
| `ofdm_interf/im/im_config.m` | 建立 OFDM-IM subblock 查表（含論文 Table I）、Gray 星座映射、$\sqrt{n/k}$ 等功率正規化、`'Interleave'` 交錯開關，以及所有 $2^p$ 個候選向量與位元表。內建 `im_4_3_4qam`、`im_4_2_8psk`、`im_4_2_bpsk`。 |
| `ofdm_interf/im/im_perm.m` | **步長-12 子載波交錯器**：將第 $b$ 個 subblock 映射至跨頻帶子載波 $[b, b+12, b+24, b+36]$，確保任何 $\le 12$ 載波之連續窄頻干擾（如 7-tone `PBJ_narrow`）在每個 subblock 最多僅擊中 1 根載波。 |
| `ofdm_interf/im/im_modulate.m` | 將輸入位元流編碼並映射至頻域主動子載波（支援連續分組與步長-12 交錯分組）。 |
| `ofdm_interf/im/im_demod_ml.m` | 實作論文 **Eq. (3) Joint ML 偵測器**（完全向量化計算 $\arg\min \|\mathbf{y}_\beta - \mathbf{X}_\beta \mathbf{h}_\beta\|^2$，同時解出主動索引與星座符元，支援反交錯）。 |
| `ofdm_interf/im/im_build_frame.m` | 產生完全相容 Lab 5 架構（64-FFT、CP=16、48 data + 4 pilots、STS+LTS 前導碼、100 symbols）的時域 OFDM-IM frame，直接相容 `ch_apply`、`intf_generate` 與 `acq_txinject` USRP 發射。 |
| `ofdm_interf/im/im_rx_frame.m` | 共用 Lab 5 接收前端（DC 消除、STS/LTS 粗細 CFO、LS 通道估計、Pilot 相位追蹤）並串接 Joint ML 偵測器。 |
| `ofdm_interf/im/theory_im_abep.m` | 實作論文 **Section III Eqs. (7)–(12)** 封閉式 ABEP 理論上界（支援 BJ / PBJ / AJ 與 $L$-tap Rayleigh 衰落）。 |

---

### B. 模擬實驗與公平性驗證（`ofdm_interf/results/ofdm_im/`）

1. **論文重現（`run_50_sim_ofdm_im_kaplan.m`）**
   - 依論文參數 $N=128, N_{\text{CP}}=16, (n,k)=(4,2)$ BPSK、$L=10$ Rayleigh 衰落，重現 `SNR = 30 dB` 下 **BJ ($\rho=1$) 門檻 SJR ≈ `17 dB`**、**PBJ ($\rho=0.5$) 門檻 SJR ≈ `19.5 dB`**，與論文 Fig. 3 及 `theory_im_abep` 上界完全吻合（`results/ofdm_im/sim_ofdm_im_kaplan.csv`、`figures/sim/Kaplan_01–03_*.png`）。

2. **與 Lab 5 4-QAM OFDM 公平對決 & 步長-12 子載波交錯（`run_51`、`run_52`、`run_45`）**
   - **嚴格公平性（自動自測全數 PASS）**：
     - **速率完全相等**：`OFDM-IM (4,3,4-QAM)` 每 subblock 傳 `2 index + 6 QAM = 8 bits` $\implies$ **`9,600 bits/frame` (`2.0 bps/subc`)**，與 Classical 4-QAM 一模一樣。
     - **平均功率完全相等**：主動載波乘上 $\sqrt{4/3}$ (+1.25 dB)，每載波平均能量 $E[\|X\|^2] = 1.0000$。
   - **子載波交錯關鍵突破**（`results/ofdm_im/sim_ofdm_im_interleave.csv`、`figures/sim/IL_01–03_*.png`、`results/report/figures/visuals/12_Visual_Interleaving_Classical_vs_OFDMIM.png`）：
     - 無編碼傳統 4-QAM 加交錯對平均 BER 改變為 **0%**（逐載波獨立解調具排列不變性）；
     - `OFDM-IM (4,3,4-QAM)` 加入步長-12 交錯後，在 `PBJ_narrow +15 dB` 下 BER 由連續分組 `7.58e-3` 降至 **`3.20e-3`（改善 2.37 倍）**，`+20 dB` 下更降至 `1.56e-5`（較傳統 4-QAM `1.04e-4` **低 6.67 倍**）。

---

### C. 905 MHz USRP Dual-TX OTA 實機對決（`run_53`、`run_54`，42 Sessions）

- **實驗設計**：於 `tx_gain = 30, rx_gain = 20, fc = 905 MHz` 雙天線架構下，對每個測試條件以**同場背靠背（Back-to-Back Pair）**連續發射並擷取 `Classical 4-QAM` 與 `Interleaved OFDM-IM (4,3,4-QAM)` 各 100 frames，涵蓋 `Clean`、`BJ (0:5:25 dB)`、`PBJ_narrow (0:5:25 dB)`、`Pulse (-10:5:25 dB)` 共 **21 組配對 = 42 sessions**（結果見 `results/ofdm_im/rf_ofdm_im_vs_lab5.csv` 與 `figures/rf/OTA_01–02_*.png`）。
- **實機關鍵數據**：
  - **`Clean`**：兩者皆 `100% sync`、`BER = 0`、`FER = 0`。
  - **`BJ @ Nominal +10 dB`**：`OFDM-IM` `BER = 8.96e-5` vs 傳統 `2.16e-4`（**BER 降低 2.41 倍**），**`FER` 由 `81%` 降至 `41%`（砍半）**；`15–25 dB` 兩者皆 `0` 錯誤。
  - **`PBJ_narrow @ Nominal +15 dB`**：`OFDM-IM` `BER = 5.17e-4` (`FER 94%`) vs 傳統 `1.37e-3` (`FER 100%`)（**BER 降低 2.66 倍**）；`20–25 dB` 兩者皆 `0` 錯誤。
  - **`Pulse @ Nominal +5 dB`**：`OFDM-IM` **`BER = 6.25e-6`、`FER = 3%`** vs 傳統 `BER = 7.97e-4`、`FER = 100%`（**BER 暴降 127.5 倍，97% 封包零誤碼**）；`10–25 dB` 兩者皆 `0` 錯誤。
  - **低 SIR 門檻印證**：於極低 SIR（`Pulse -10..0 dB`、`PBJ_narrow +5 dB`）下，`OFDM-IM` 因索引位元誤判擴散使 BER 約為傳統 4-QAM 的 `1.3–1.4×`，跨過門檻後立即反超——實機印證 Kaplan 論文的 SJR 門檻特性。

---

## 2. 執行方式（MATLAB）

```matlab
cd ofdm_interf
startup
% 純離線模擬與視覺化（不需 USRP）
run_50_sim_ofdm_im_kaplan        % 重現 Kaplan ITNAC 2020 + ABEP 理論線
run_51_sim_ofdm_im_vs_lab5       % 同速率/同功率 OFDM-IM vs Lab 5 4-QAM（連續分組）
run_52_sim_ofdm_im_interleave    % 步長-12 子載波交錯 OFDM-IM 模擬（7 種干擾 × 2 通道）
run_45_report_visuals_ext        % 產出 OFDM-IM 原理圖、影像還原對照與 4-Way Interleaving 圖

% 實機擷取與離線評估（data/ofdm_im_4qam/ -> results/ofdm_im/）
% run_53_ofdm_im_rf_acquire      % 預設 dry_run = true；已完成 42 sessions 擷取
run_54_ofdm_im_rf_eval           % 離線評估 42 組實機 .mat 並繪製 OTA_01 / OTA_02
```

---

## 3. 後續可延伸方向（選做）

1. **高階速率對齊（對標 16-QAM：`4.0 bps/subc`）**：擴充 `im_config.m` 測試高頻譜效率下的抗干擾門檻。
2. **低複雜度 LLR 偵測器對照**：比較目前向量化 Joint ML 偵測器與 Log-Likelihood Ratio (LLR) 偵測器之運算複雜度與 BER 差距。
3. **結合通道編碼（FEC + Interleaved OFDM-IM）**：在步長-12 交錯基礎上串接卷積碼／LDPC，進一步壓低低 SIR 區的索引錯誤擴散。
