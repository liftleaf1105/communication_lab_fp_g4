# 通訊實驗期末專題 — 實測與交接說明（Branch: `shihting`）

> 本文件記錄 `shihting` 分支上已完成的 **USRP-2901 Dual-TX → USRP-2920 RX** 實體硬體驗證、**REC（乾淨硬體 IQ + 數位干擾）**、**RF（實體雙天線 OTA 干擾）** 實測結果，以及上機過程中排除的所有程式 Bug，供組員接手後續實驗與報告整理。

---

## 1. 目前完成進度總覽

| 項目 | 腳本 | 狀態 | 產出檔案（已入 Git） | 摘要 |
|---|---|---|---|---|
| **H0 硬體檢查** | `run_01_hw_check` | ✅ PASS | `ofdm_interf/results/hw_check.csv` | USRP-2901 (`B210`, USB3) + USRP-2920 (`192.168.10.2`) 皆 Success，30 blocks 0 overflow |
| **G1 / G2 純軟體模擬** | `run_00` / `run_22` | ✅ PASS | `ofdm_interf/results/sim_bjpbj.csv` | 4-QAM Clean / BJ / PBJ_narrow / PBJ_half + 理論 BER 核對 |
| **G3 Clean Baseline** | `run_10` / `run_11` | ✅ PASS | `ofdm_interf/results/rf_baseline.mat` *(本機)* | 4-QAM `sync 100%`、`BER = 0`、`MER = 22.3 dB`；16-QAM `sync 100%`、`BER = 3.85e-5`、`MER = 22.3 dB` |
| **G4 Replay 驗證** | `run_12_replay_check` | ✅ PASS | `ofdm_interf/results/capture_checksums.csv` | 所有錄製檔離線重播位元一致（bit-exact） |
| **REC 數位注入評估** | `run_23_rec_bj_pbj` | ✅ 完成 | `ofdm_interf/results/rec_bjpbj.csv` | 100/100 參考 frame 有效、0 警告，結果與 SIM 高度吻合 |
| **RF 雙天線 OTA 干擾** | `run_33` / `run_34` | ⚠️ 已跑完（見註） | `ofdm_interf/results/rf_bjpbj.csv` | 20 組 session 全數跑完；BJ 與 PBJ_half 趨勢乾淨，部分時段受實驗室 905 MHz 外部干擾 |

---

## 2. 實體硬體架設與使用參數

```text
電腦 (MATLAB R2025a)
 ├── USB 3.0 ──► USRP-2901 (B210, S/N 315EECD, fc = 905 MHz, tx_gain = 30)
 │                ├── RF A (TX/RX, Ch 1) ──► 天線 1（OFDM 訊號）
 │                └── RF B (TX/RX, Ch 2) ──► 天線 2（BJ / PBJ 干擾）
 └── Ethernet ──► USRP-2920 (N200/N210, 192.168.10.2, rx_gain = 20)
                  └── RX2 埠 ◄────────────── 天線 3（接收 Raw IQ）
```

* **實驗室增益限制**：維持 **`tx_gain = 30`、`rx_gain = 20`**（不可任意調高 `tx_gain`）。在此設定下，2920 RX 收到的乾淨訊號 `peak IQ ≈ 0.016`，`MER ≈ 22.3 dB`。

---

## 3. 核心實驗結果整理（4-QAM）

### A. SIM vs REC（`genie_timing`，精確數位 SIR 對照）

| SIR (dB) | 情境 | **SIM BER** | **REC BER（真實 OTA IQ）** | **REC MER (dB)** |
|---:|---|---:|---:|---:|
| ∞ (`none`) | Clean | `0` | **`0`** | `22.24` |
| 0 | `PBJ_narrow` | `6.85%` | **`6.95%`** | `-4.53` |
| 0 | `PBJ_half` | `22.33%` | **`22.15%`** | `-9.08` |
| 0 | `BJ` | `25.01%` | **`25.15%`** | `-5.87` |
| +15 | `BJ` | `0` | **`1.04e-6`** | `12.83` |
| +15 | `PBJ_half` | `2.39e-4` | **`3.29e-4`** | `12.09` |
| +15 | `PBJ_narrow` | `5.58e-3` | **`5.79e-3`** | `11.50` |
| +20 | `PBJ_narrow` | `1.10e-4` | **`1.15e-4`** | `16.54` |

* **結論**：真實硬體 IQ（REC）完美重現了 SIM 的 **BJ / PBJ 交叉現象**（低 SIR 時窄頻整體 BER 較低；中高 SIR 時窄頻因功率集中反而遠差於全頻帶）。`practical` 模式下，REC 在 `none` 與 `SIR ≥ 15 dB` 皆達 **100% 同步**。

### B. RF 實體雙天線 OTA 干擾（`practical`，`results/rf_bjpbj.csv`）

| Nominal SIR (dB) | **BJ** (BER / MER / Sync) | **PBJ_half** (BER / MER / Sync) | **PBJ_narrow** (BER / MER / Sync) |
|---:|---|---|---|
| 0 | `2.03e-2` / `5.5 dB` / 1% | `5.67e-2` / `3.2 dB` / 1% | `4.74e-2` / `0.7 dB` / 5% |
| 5 | `1.33e-3` / `9.1 dB` / 99% | `9.38e-3` / `8.3 dB` / 94% | `2.11e-2` / `5.4 dB` / 82% |
| 10 | **`5.79e-6`** / `13.8 dB` / 90% | **`5.34e-3`** / `11.6 dB` / 96% | **`3.60e-3`** / `12.2 dB` / 100% |
| 15 | `0` / `17.6 dB` / 99% | `9.77e-6` / `17.3 dB` / 96% | `2.77e-5` / `17.3 dB` / 94% |
| 20 | `0` / `19.9 dB` / 100% | `0` / `19.9 dB` / 88% | `5.42e-4` / `18.0 dB` / 5%* |
| 25 | `0` / `21.1 dB` / 100% | `0` / `21.2 dB` / 94% | NaN / NaN / 0%* |

* **物理現象**：
  1. 在 `SIR = 5–15 dB`（特別是 `10 dB`），實體 OTA 同樣清楚呈現 **`PBJ` 誤碼率比 `BJ` 高出近千倍**。
  2. `BJ` 與 `PBJ_half` 的 MER 隨 SIR 穩定單調遞增（`~5 dB → 21 dB`）。
  3. 雙天線 RF 的實際接收 SIR 與 TX 端數位設定存在路徑差異（未校正 nominal SIR），且干擾為 burst 同步發射，故在 `SIR = 5–10 dB` 仍可高機率同步。
* **\*外部干擾註記**：實測期間 16:29–16:41 與 16:50（`PBJ_narrow` 20/25 dB 與 `ctrl_post`）遇上實驗室 905 MHz 外部環境訊號，造成大量 `no_trigger`，使前後 control 判定為 `DRIFT`（`valid_run = false`）。

---

## 4. 本次上機實測修正的程式 Bug（均已提交至 `shihting` 分支）

1. **`ofdm_interf/acq/calibrate_gate.m`**
   * **Bug 1（型別錯誤）**：USRP `step(radio_Rx)` 回傳的 `len` 為 `uint32`，導致 `cnt = cnt + len` 後 `sqrt(acc / cnt)` 報錯 → 改為 `cnt = cnt + double(len)`。
   * **Bug 2（突波拉爆門檻）**：原本用所有校正 block 的單一 `max` 計算 `gate`，一撞到環境偶發突波就導致整個 session `no_trigger` → 改用各 block 峰值的中位數 `median(blk_pks)`。
2. **`ofdm_interf/acq/acq_capture_raw.m`**
   * **Bug（截窗過短導致 `peak_ratio` 暴跌）**：原本發射前清空 `prev_blk` 且僅保留 `[g - 2*W, g + 4*W]`，讓 3 份 OFDM 訊號佔滿視窗 70%，使 `median(T)` 掉進訊號裡（`peak_ratio ≈ 5.4 < 8`）→ 改為保留 flush 最後一個安靜 block 當 `prev_blk`，並放寬截窗至 `[g - 3*W, g + 7*W]`，讓訊號佔比降回 < 40%，`peak_ratio` 回復至 `~70`。
3. **`ofdm_interf/rx/rx_sync.m`**
   * **Bug（B210 發射暫態導致粗頻偏估錯）**：USRP-2901 發射前約 6,300 samples 存在開啟暫態提早觸發 `g`，原本 `hi = g + 400` 錯過真正的 STS 而拿雜訊算 `f_coarse` → 將 `hi` 放寬為一個 frame 長度（與 `lo` 對稱），`sync_rate` 立刻由 20% 提升至 100%。
4. **`ofdm_interf/eval/rec_build_refs.m` + `eval_run_rec.m` + `channel/rec_inject.m`**
   * **Bug（REC 雜訊區間誤抓到第 1 份 copy）**：當第 1 份 copy 開頭被截斷、參考起點落在第 2 份 copy 時，`ref_start - 2000 : ref_start - 200` 會抓到第 1 份 copy 尾巴，導致 55/100 frame 被踢除且 SIR 偏弱 15 dB → 改為傳入 `g` 並以 `min(ref_start - 200, g - 200)` 之前純雜訊區間估測功率，修正後 100/100 frame 有效、0 警告。
5. **`ofdm_interf/scripts/run_10_rf_acquire_clean.m` & `run_33_bjpbj_rf_acquire.m`**
   * 調整為實驗室天線實測可用參數（`tx_gain = 30, rx_gain = 20, link = 'antenna'`）。

---

## 5. 組員接下來可接手的事項

1. **補測乾淨時段的 RF 資料（讓 `valid_run = true`）**：
   * 找實驗室 905 MHz 無其他組發射的時段，重跑 `run_33_bjpbj_rf_acquire`（或僅補錄 `ctrl_pre`、`ctrl_post`、`PBJ_narrow_sir+20/25`）並執行 `run_34_bjpbj_rf_eval`。
   * *提醒*：目前 `run_33_bjpbj_rf_acquire.m` 為方便批次執行設有 `skip_prompt = true` 與 `dry_run = false`，合併回 `main` 前可視需要恢復安全預設值。
2. **Week 15–16 進階干擾類型擴充**（不需動 USRP 即可先做模擬）：
   * 依 `README.md` 第 6 節，在 `ofdm_interf/channel/intf_generate.m` 新增 `sweep`（線性 chirp）、`random`、`arbitrary`（64 點頻域 mask），並擴充情境表跑 SIM / REC。
3. **將 `shihting` 分支合併回 `main`**：
   * 上述 5 項硬體與離線管線修正均已完成驗證，可發 Pull Request 合併回 `main`。
   * 原始大型 `.mat` 檔位於本機 `ofdm_interf/data/`（依 `.gitignore` 規則未上傳 GitHub），請另行備份至雲端或實驗室硬碟。
