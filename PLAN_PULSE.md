# Pulse 干擾：SIM → REC → RF 實機量測計畫（草案）

狀態：**草案，尚未執行**（2026-12-13）。目的是把 Pulse 干擾補進與 BJ／PBJ／Sweep／AJ／Random 相同的 dual-TX 框架，讓 7 種情境都有 SIM、REC、RF 三類結果。

## 1. 背景

- `intf_generate` 已內建 `pulsed`，`acq_txinject` 也能直接發射它，**不需要改任何 RF 發射程式**。
- 目前 Pulse 只出現在舊的 tone／narrowband／ofdm／pulsed 實驗（`run_20`、`run_21`、`run_30`、`run_32`）。那組實驗的 SIR 範圍、M、通道、單一 TX 注入都和 BJ/PBJ 框架不同，結果也沒提交，`run_30` 從未發射過。
- 2026-12-12 的實機只跑了 PBJ_narrow 20／25 dB 重測，以及 Sweep／AJ／Random，所以沒有 Pulse。

## 2. 設定

| 項目 | 值 | 依據 |
|---|---|---|
| 干擾波形 | 脈衝雜訊（`type 'pulsed'`, `pulse_base 'noise'`） | 已內建 |
| duty／period | 0.1／1000 samples（每 1 ms 開 100 samples，約 1.25 個 OFDM symbol） | 同 `run_20`／`run_21`／`run_30` |
| 脈衝相位 | 每個 frame 隨機（`randi(rs, period)`），SIM、REC、RF 相同；RF 的干擾 seed = frame seed + 1e6 | `intf_generate`、`acq_session` |
| SIR 定義 | **in-burst SIR**（只算干擾開啟時的功率），與其他 6 種情境相同；frame 平均 SIR ≈ in-burst SIR + 10 dB | `intf_generate` |
| SIR 點 | −10:5:25 dB，共 8 點（比其他情境多 −10 dB，因為平均干擾功率低 10 dB） | 新 |
| 調變 | 4-QAM | 同 `run_35` |
| frame 數 | SIM 200；REC 用 baseline clean capture（目前 99）；RF 每點 100 | 同 `run_24`／`run_25`／`run_35` |
| RF 設定 | dual_tx_2901（Ch1 OFDM、Ch2 干擾）→ 2920，天線，905 MHz，`tx_gain 30`、`rx_gain 20` | 同 `run_33`／`run_35` |
| seed | SIM 2200、REC 2300（同 `run_22`～`run_25`）；RF Pulse 1100000 + 1000·k；control 1180000／1185000／1190000；BJ anchor 903000／904000（`run_33` 的 seed） | 不與既有 seed 重疊 |

## 3. 新增檔案（不修改任何既有檔案）

| 檔案 | 內容 |
|---|---|
| `ofdm_interf/common/pulse_scenarios.m` | 回傳與 `bjpbj_scenarios` 相同格式的 `S`，只有一個情境 `Pulse` |
| `ofdm_interf/scripts/run_26_sim_pulse.m` | 仿 `run_24`：SIM，輸出 `results/sim_pulse.*`、`figures_pulse/` |
| `ofdm_interf/scripts/run_27_rec_pulse.m` | 仿 `run_25`：REC，輸出 `results/rec_pulse.*` |
| `ofdm_interf/scripts/run_37_pulse_rf_acquire.m` | 仿 `run_35`：RF 擷取到 `data/rf_pulse/`；預設 `dry_run = true`；含 resume、B210 重試、雜訊檢查 |
| `ofdm_interf/scripts/run_38_pulse_rf_eval.m` | 仿 `run_36`：RF 評估、drift rule、相對 REC 的接收端 SIR 估計，輸出 `results/rf_pulse*.csv`、`figures_rf_pulse/` |

`acq_*`、`intf_generate`、`bjpbj_*`、`run_33`～`run_36`、README 與隊友的結果都不動（README 留到第 6 步）。

## 4. 步驟

| 步驟 | 內容 | 發射？ | 時間 |
|---|---|---|---|
| 0. 寫程式與離線檢查 | 寫上面 5 個檔案（mlint 0 issue）。對每個 SIR 離線呼叫 `acq_txinject`，確認數位 in-burst SIR 誤差 ≤ 0.1 dB、frame 內 on-fraction ≈ 0.10，並記錄 back-off。用 `dry_run` 列出 13 個 session | 否 | 30–45 分 |
| 1. SIM＋REC | `run_26`、`run_27`。**必須在任何新的 `run_11` 之前跑**，才會用 12/12 晚間的 baseline，和 Sweep／AJ／Random 的 SIM／REC 條件相同 | 否 | 約 5 分 |
| 2. 硬體檢查 | `run_01`（H0，只收不發）。若 12/12 之後天線、線材或增益有動過：先備份 `results/rf_baseline.mat` → `rf_baseline_20261212.mat`，再跑 `run_10` → `run_11`（G3）→ `run_12`（G4） | H0 否；`run_10` 是 | 2–10 分 |
| 3. RF 擷取 | `run_37`（`dry_run = false`）：8 個 Pulse SIR 點 + 2 個 BJ anchor（10、15 dB）+ ctrl_pre／mid／post，共 13 個 session，以固定 seed 打亂順序，每個約 47 秒 | **是** | 約 12–15 分 |
| 4. RF 評估 | `run_38`：practical 與 full_search、drift rule（3 組 control 的 MER 差 ≤ 1 dB 且 FER ≤ 0.01）、接收端 SIR 估計、RF capture 的 sha256 | 否 | 約 5 分 |
| 5. 回報 | 給結果與圖，由你們決定要不要保留每個點 | 否 | — |
| 6. 文件 | 經你們看過後才更新 README（§3 表格、§4 新增 Pulse 小節、§6 待辦第 5 項）；**提交與推送要另外同意** | 否 | — |

步驟 4 的圖：

1. SIM、REC、RF 的 BER／FER／sync 對 in-burst SIR。
2. RF 曲線改用估計的接收端 SIR 再畫一次。
3. Pulse 與 BJ 以 frame 平均 SIR 為橫軸畫在一起，也就是兩者平均干擾功率相同時的比較。

**選做：理論曲線。** 在 `run_26` 內加 `theory_pulse`：理想 CSI 的 4-QAM BER 對脈衝相位取平均，每個 symbol 的 SINR 由脈衝蓋到 64-sample FFT 視窗的長度決定。它沒有考慮脈衝打到 preamble、影響同步或通道估計的情況，所以只能當 genie timing 的參考。

## 5. 停止條件

- **H0 FAIL**：不發射。
- **B210 找不到**：同一個 session 連續 4 次 `findsdru` 找不到 B210 時停止並回報，請檢查 USB 線或換 port。
- **環境雜訊**：同一 session 重錄後雜訊峰值仍大於參考值 2 倍時停止，可能有外部干擾。
- **back-off**：步驟 0 發現某個 SIR 需要大於 0 dB 的 back-off 時，先停下回報。back-off 會把 OFDM 通道一起調低，等於該點的 SNR 也降了，要由你們決定保留、加註或刪掉這個點。
- **control 不符合 drift rule**：資料保留，標 `valid_run = false` 並回報，不自行重跑覆蓋。
- 不刪除或覆寫任何既有 `data/`、`results/`。
- `.mat` 不提交。
- 不預設 Pulse 比其他干擾好或差。

## 6. 產出

- `results/`：`sim_pulse.csv`、`rec_pulse.csv`、`rf_pulse.csv`、`rf_pulse_sir_offset.csv`、`capture_checksums_rf_pulse_<日期>.csv`。
- 圖：`figures_pulse/`、`figures_rf_pulse/`。
- `data/rf_pulse/session_log_<時間>.csv`。
- 本機（不提交）：`*.mat`、`data/rf_pulse/RF_*.mat`。

## 7. 需要你們確認的預設

1. 脈衝參數用 10% duty、1 ms period、雜訊脈衝（沿用舊實驗）。也可以改用 tone 脈衝或其他 duty。
2. SIR 用 in-burst 定義、範圍 −10～25 dB。
3. 若硬體自 12/12 晚間後沒動過，跳過 `run_10`／`run_11`，只靠 H0 和 3 組 control。
4. BJ anchor 只跑 10、15 dB 兩點；也可以加 PBJ_half，多 2 個 session，約 +2 分。
