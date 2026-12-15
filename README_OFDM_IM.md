# OFDM-IM 抗干擾實作與模擬說明（Branch: `OFDM-IM`）

> 本分支由 `sweep-aj-random-jammers`（`b25d5d2`）分出，基於 **Ahmet Kaplan et al., "OFDM-IM Performance Evaluation Under Jamming Attack" (IEEE ITNAC 2020)** 實作完整的 **OFDM with Index Modulation (OFDM-IM)** 收發機與公平模擬平台（目前皆為純離線模擬，尚未進行 USRP 發射）。

---

## 1. 目前已完成項目

### A. 核心模組（`ofdm_interf/im/`，全部 `mlint` 0 issue，不改動既有核心程式）
| 檔案 | 功能說明 |
|---|---|
| `ofdm_interf/im/im_config.m` | 建立 OFDM-IM subblock 查表（含論文 Table I）、Gray 星座映射、$\sqrt{n/k}$ 等功率正規化，以及所有 $2^p$ 個候選向量與位元表。內建 `im_4_3_4qam`、`im_4_2_8psk`、`im_4_2_bpsk` 三種預設。 |
| `ofdm_interf/im/im_modulate.m` | 將輸入位元流編碼並映射至頻域主動子載波（非主動子載波填 0）。 |
| `ofdm_interf/im/im_demod_ml.m` | 實作論文 **Eq. (3) Joint ML 偵測器**（完全向量化計算 $\arg\min \|\mathbf{y}_\beta - \mathbf{X}_\beta \mathbf{h}_\beta\|^2$，同時解出主動索引與星座符元）。 |
| `ofdm_interf/im/im_build_frame.m` | 產生完全相容 Lab 5 架構（64-FFT、CP=16、48 data + 4 pilots、STS+LTS 前導碼、100 symbols）的時域 OFDM-IM frame，可直接接 `ch_apply`、`intf_generate` 與未來 USRP 發射。 |
| `ofdm_interf/im/im_rx_frame.m` | 共用 Lab 5 接收前端（DC 消除、STS/LTS 粗細 CFO、LS 通道估計、Pilot 相位追蹤）並串接 Joint ML 偵測器。 |
| `ofdm_interf/im/theory_im_abep.m` | 實作論文 **Section III Eqs. (7)–(12)** 的封閉式 ABEP 理論上界（支援 BJ / PBJ / AJ 與 $L$-tap Rayleigh 衰落）。 |

### B. 兩套模擬實驗與公平性驗證
1. **論文重現（`ofdm_interf/scripts/run_50_sim_ofdm_im_kaplan.m`）**
   - 依論文參數 $N=128, N_{CP}=16, (n,k)=(4,2)$ BPSK、$L=10$ Rayleigh 衰落，在相同頻譜效率 $\eta = 0.8889\text{ bps/Hz}$ 與相同 $E_b$ 下對比 Classical BPSK OFDM。
   - **重現結果**（`results/sim_ofdm_im_kaplan.csv`、`results/figures_ofdm_im/Kaplan_01–03_*.png`）：
     - `SNR = 30 dB` 下 **BJ ($\rho=1$) 門檻 SJR ≈ `17 dB`**、**PBJ ($\rho=0.5$) 門檻 SJR ≈ `19.5 dB`**，與論文 Fig. 3 完全吻合；高於門檻後 OFDM-IM BER 明顯勝過傳統 OFDM。
     - `AJ (S2)` 與 `PBJ (ρ=0.5)` 曲線一致，且 `theory_im_abep` 上界在高 SNR/SJR 緊密貼合模擬曲線。

2. **與 Lab 5 4-QAM OFDM 公平對決（`ofdm_interf/scripts/run_51_sim_ofdm_im_vs_lab5.m`）**
   - **公平性自動自測（已全數 PASS）**：

     | 系統 | `(n, k)` 與調變 | 每 subblock 位元數 | **每 Frame 速率** | **功率正規化** | 實測 $E[\|X\|^2]/\text{subc}$ | 無雜訊 Loopback |
     |---|---|---|---|---|---:|---|
     | **Classical 4-QAM OFDM** | `48/48` 全主動、4-QAM | `4×2 = 8 bits` | **`9,600 bits`** (`2.0 bps/subc`) | `1.0` | `1.0000` | `0 err` |
     | **OFDM-IM `(4,3,4-QAM)`** | `n=4, k=3`、4-QAM | `2 index + 6 QAM = 8 bits` | **`9,600 bits`** (`2.0 bps/subc`) | $\sqrt{4/3}$ (+1.25 dB) | `1.0000` | `0 err` |
     | **OFDM-IM `(4,2,8-PSK)`** | `n=4, k=2` (Table I)、8-PSK | `2 index + 6 PSK = 8 bits` | **`9,600 bits`** (`2.0 bps/subc`) | $\sqrt{2}$ (+3.01 dB) | `1.0000` | `0 err` |

   - **核心發現**（`results/sim_ofdm_im_vs_lab5.csv`、`results/figures_ofdm_im/Lab5_01–04_*.png`）：
     - **`OFDM-IM (4,3,4-QAM)` 在高 SIR 下穩定勝過 Classical 4-QAM OFDM**：於 Lab 5 AWGN 通道下，`BJ @ 10 dB`（`1.9e-3` vs `3.4e-3`）、`PBJ_narrow @ 20 dB`（`5.0e-5` vs `1.3e-4`，低 2.6 倍）、`Pulse @ 10 dB`（`1.8e-5` vs `3.9e-5`，低 >2 倍）；於 6-tap Rayleigh 衰落通道下，`Clean`、`BJ`、`PBJ_half`、`Random`、`Pulse` 於 `SIR ≥ 20 dB` 皆優於傳統 OFDM。
     - **`(4,3,4-QAM)` 優於 `(4,2,8-PSK)`**：維持相同 `2.0 bps/subc` 時，`(4,2,8-PSK)` 升階成 8-PSK 的星座距離損失大於 $\sqrt{2}$ 功率紅利；而 `(4,3,4-QAM)` 保留 4-QAM、無浪費索引組合（$C(4,3)=4=2^2$）且每個主動子載波多 +1.25 dB 功率，是後續上 USRP 實測的最佳候選設定。

### C. 干擾波形視覺化腳本與圖表修正
- **新增純干擾波形繪圖腳本（`ofdm_interf/scripts/run_42_plot_jammer_waveforms.m`）**：直接呼叫專案唯一干擾產生器 `intf_generate.m`，在不混入 OFDM 訊號下繪製全部 7 種主干擾 + `Pilot_only` 的**時域包絡 `|z(t)|`**、**頻域 Welch PSD（標示 OFDM 頻帶與 4 根 Pilot 位置）**與**時頻瀑布圖（STFT）**，輸出 5 張報告／簡報用圖至 `ofdm_interf/results/figures_jammer_waveforms/`：
  - `01_All_Jammers_Time_Domain.png`：8 種干擾時域包絡 2×4 總覽。
  - `02_All_Jammers_Freq_Domain_PSD.png`：8 種干擾頻域 PSD 2×4 總覽（可一眼看出 `PBJ_narrow` 避開 Pilot、`AJ` 兩階 3 dB 階梯、`Random` 的 DC notch 與 `Pilot_only` 四根尖峰）。
  - `03_All_Jammers_Spectrogram_STFT.png`：8 種干擾時頻瀑布圖 2×4 總覽。
  - `04_Summary_3Col_BJ_PBJnarrow_Sweep_Pulse.png`：簡報三欄並排圖（時域｜頻域｜時頻）— `BJ`、`PBJ_narrow`、`Sweep`、`Pulse`。
  - `05_Summary_3Col_PBJhalf_AJ_Random_Pilot.png`：簡報三欄並排圖（時域｜頻域｜時頻）— `PBJ_half`、`AJ`、`Random`、`Pilot_only`。
- **修正 16-QAM vs 4-QAM 對照圖**：更新 `ofdm_interf/scripts/run_39b_16qam_rf_eval.m` 與 `results/figures_rf_16qam/04_RF_16QAM_vs_4QAM_BER_nominal.png`，將 4-QAM `PBJ_narrow` 的 20 / 25 dB 對照點改由乾淨重測檔 `rf_pbj_narrow_rerun_20261212.csv` 取代，消除原本受外部干擾造成的上翹點。

---

## 2. 執行方式（MATLAB，不需 USRP）

```matlab
cd ofdm_interf
startup
run_42_plot_jammer_waveforms  % 繪製 8 種純干擾波形（時域包絡 |z(t)|、頻域 PSD、時頻 STFT）
run_50_sim_ofdm_im_kaplan     % 重現 Kaplan ITNAC 2020 Figs. 2, 3, 6 + ABEP 理論上界
run_51_sim_ofdm_im_vs_lab5    % 同速率/同功率下 OFDM-IM vs Lab 5 4-QAM OFDM（7 種干擾 × 2 種通道）
```

---

## 3. 待辦事項（TODO）

1. **OFDM-IM 抗窄頻優化（Subcarrier Interleaving）**：
   - 目前 subblock 採連續分組（`[1..4], [5..8], ...`），若 `PBJ_narrow` 一次打滿整組 4 根連續載波，該 subblock 的索引偵測容易同時受損。
   - **待辦**：在 `im_modulate` / `im_demod_ml` 加入交錯分組選項（例如跨頻帶間隔 12 根子載波組成一個 subblock），預期可顯著強化 OFDM-IM 對抗 `PBJ_narrow` 與 `PBJ_half` 的能力。
2. **OFDM-IM 上機前實測（USRP Dual-TX OTA）**：
   - 目前 `im_build_frame.m` 與 `im_rx_frame.m` 已與 `acq_txinject` / `acq_session` 完全相容。
   - **待辦**：建立 `run_52_ofdm_im_rf_acquire.m` 與 `run_53_ofdm_im_rf_eval.m`，在相同硬體設定（`tx_gain = 30, rx_gain = 20`, 905 MHz）下同場實測 **`OFDM-IM (4,3,4-QAM)` vs `Classical 4-QAM OFDM`**（建議優先測 `Clean`、`BJ`、`PBJ_narrow`、`Pulse` 於 `Nominal 5, 10, 15, 20 dB`），驗證實體 OTA 下的抗干擾增益。
3. **高階速率對齊（對標 16-QAM OFDM：`4.0 bps/subc`）**：
   - 可視報告需求擴充 `im_config.m`，測試對齊 16-QAM 速率（16 bits/subblock）或 3.0 bps/subc 的高階 OFDM-IM 組合。
4. **低複雜度偵測器對照（選做）**：
   - 比較目前 Joint ML 偵測器與 Log-Likelihood Ratio (LLR) 低複雜度偵測器在效能與運算時間上的取捨。
5. **收斂與合併回 `main`**：
   - 待 OFDM-IM 實機驗證與報告定稿後，統一發 Pull Request 將 `OFDM-IM` 合併回 `main`。
