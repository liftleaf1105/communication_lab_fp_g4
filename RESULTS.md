# 實驗結果總整理（Group 4：Conventional OFDM 在干擾下的接收可靠度）

這份文件把**所有已完成的實驗結果**集中在一起：每個實驗的目的、執行者與日期、設定、結果表、資料檔（CSV）、原始擷取（`.mat`）位置，以及全部的圖。

- **表格是自動產生的**：所有數字直接讀自 `ofdm_interf/results/<實驗>/*.csv`，夾在 `<!-- BEGIN gen:… -->` 與 `<!-- END gen:… -->` 之間的內容請不要手動改。新增或重跑結果後，在 repo 根目錄執行 `python3 ofdm_interf/tools/results_md.py` 即可更新所有表格與圖庫（`--check` 只檢查是否過期）。其餘文字是人工撰寫，可以直接編輯。
- 程式、執行順序與硬體設定見 [`README.md`](README.md)；注意事項與尚缺的實驗見第 6 節。
- 本文件最後一次整理：2026-12-27（新增 12/26 的 CFO + Pilot_only 與 Pilot 數量 RF（4.10、4.11）、5 分鐘 Live Demo（4.12）、報告用合成圖 P00–P05（4.9），以及理論推導與實測對照（第 7 節））。

---

## 0. 怎麼讀這份文件

| 名詞 | 意義 |
|---|---|
| **SIM** | 純軟體模擬：同一個 Lab 5 receiver，通道與干擾都在 MATLAB 內產生。 |
| **REC** | 用 USRP 實際錄到的**乾淨** IQ，在電腦上數位加入干擾後解調；干擾功率精確已知。 |
| **RF** | 實際空中傳輸：USRP-2901（B210）Ch1 發 OFDM、Ch2 發干擾，USRP-2920 接收（`dual_tx_2901`，905 MHz，`tx_gain 30`／`rx_gain 20`）。 |
| `practical` | 一般接收流程（自己找同步）；`sync` 是成功同步的 frame 比例。 |
| `full_search` | 搜尋整段 IQ 的同步（RF 的診斷模式）。 |
| `genie_timing` | 直接給正確的 frame 起點，只看解調本身（SIM／REC 的主要比較模式）。 |
| **SIR** | **in-burst 數位 SIR**＝訊號功率 ÷ 干擾「開啟時」的功率，所有干擾定義相同。`Pulse`（10% duty）的整張 frame 平均 SIR 約比 in-burst 高 10 dB。RF 表格用的是**發射端設定的 nominal SIR**，接收端實際 SIR 較高（見 2.4）。 |
| 表格符號 | `0`＝解出的位元中沒有任何錯誤（SIM 200 frames ≈ 1.9 M bits；RF 100 frames ≈ 0.96 M bits）；`—`＝沒有任何 frame 成功解出，BER 無定義；`·`＝該點沒有量。 |
| `valid_run`（一致性檢查） | RF 場次前／（中）／後 clean control 是否一致：MER 差 ≤ 1 dB，且每組 control 的 FER ≤ 0.01（16-QAM：MER 差 ≤ 1 dB 且 sync ≥ 99%，因為 16-QAM 本身就有約 0.1 的 FER）。這是檢查**量測期間連線條件有沒有變**，不是檢查資料有沒有錯。⚠️（注意）表示檢查沒過：資料本身完整、可以使用，但要看說明中的原因，跨場次或跨日期比較時要小心。 |

**跨實驗比較時要注意**：SIM 的 SNR／CFO（operating point）取自執行那台電腦的 `rf_baseline.mat`，REC 的參考 frame 也是那台電腦錄的乾淨 IQ，所以不同人、不同日期產生的 SIM／REC 數字不會完全相同（表格中有標 SNR 與乾淨 MER）。

---

## 1. 總覽：哪些實驗做完了

<!-- BEGIN gen:coverage -->
| 干擾 | 4-QAM SIM | 4-QAM REC | 4-QAM RF | 16-QAM SIM | 16-QAM REC | 16-QAM RF | OFDM-IM SIM | OFDM-IM RF |
|---|---|---|---|---|---|---|---|---|
| `BJ` | ✅ | ✅ | ⚠️ 0…+25 dB（12/12 下午，注意）<br>✅ +10, +15 dB（12/12 晚間）<br>✅ +10, +15 dB（12/13） | ✅ | ✅ | ✅ +5…+20 dB（12/13） | ✅ | ✅ 0…+25 dB（12/22） |
| `PBJ_narrow` | ✅ | ✅ | ⚠️ 0…+25 dB（12/12 下午，注意）<br>⚠️ +20, +25 dB（12/12 晚間重測） | ✅ | ✅ | ✅ +5…+20 dB（12/13） | ✅ | ✅ 0…+25 dB（12/22） |
| `PBJ_half` | ✅ | ✅ | ⚠️ 0…+25 dB（12/12 下午，注意）<br>✅ +10, +15 dB（12/12 晚間） | ✅ | ✅ | ⚠️ +5…+20 dB（12/22，注意） | ✅ | — |
| `Sweep` | ✅ | ✅ | ✅ 0…+25 dB（12/12 晚間） | ✅ | ✅ | ✅ +5…+20 dB（12/13） | ✅ | — |
| `AJ` | ✅ | ✅ | ✅ 0…+25 dB（12/12 晚間） | ✅ | ✅ | ⚠️ +5…+20 dB（12/22，注意） | ✅ | — |
| `Random` | ✅ | ✅ | ✅ 0…+25 dB（12/12 晚間） | ✅ | ✅ | ⚠️ +5…+20 dB（12/22，注意） | ✅ | — |
| `Pulse` | ✅ | ✅ | ✅ -10…+25 dB（12/13） | ✅ | ✅ | ✅ 0…+15 dB（12/13） | ✅ | ✅ -10…+25 dB（12/22） |
<!-- END gen:coverage -->

✅＝完成（RF 的一致性檢查通過）；⚠️＝完成，但有需要注意的地方（一致性檢查沒過，原因見各節說明，資料仍可使用）；—＝尚未做。RF 欄位列出 SIR 範圍與錄製日期。另有 4-QAM 的 **Sweep 速率相變**（SIM/REC/RF，第 4.4 節）、**Pulse 等平均功率 Duty Sweep**（RF，第 4.5 節）、**Preamble／Pilot／Spoofing 定向攻擊**（SIM + RF，第 4.6 節）與 **OFDM-IM**（SIM + RF OTA，第 4.8 節）。12/26 另外完成 **殘留 CFO + `Pilot_only`**（4-QAM／16-QAM RF，48 場，第 4.10 節）、**被干擾的 Pilot 數量 K = 1–4 與盲 pilot 防禦**（RF，20 場，第 4.11 節）與 **5 分鐘 Live Demo**（第 4.12 節）。理論推導與實測的對照整理在第 7 節。

---

## 2. 4-QAM：七種干擾的對照

### 2.1 SIM（genie timing BER）

<!-- BEGIN gen:sim4 -->
| 干擾 | SNR | 資料 | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | 30.0 dB（預設） | [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv) | · | 4.3e-01 | 2.5e-01 | 6.5e-02 | 3.2e-03 | 0 | 0 | 0 |
| `PBJ_narrow` | 30.0 dB（預設） | [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv) | · | 1.5e-01 | 6.8e-02 | 5.0e-02 | 2.5e-02 | 5.6e-03 | 1.1e-04 | 0 |
| `PBJ_half` | 30.0 dB（預設） | [`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv) | · | 3.2e-01 | 2.2e-01 | 8.9e-02 | 1.7e-02 | 2.4e-04 | 0 | 0 |
| `Sweep` | 30.0 dB（預設） | [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv) | · | 3.1e-01 | 1.5e-01 | 7.0e-02 | 2.4e-02 | 2.6e-03 | 1.9e-05 | 0 |
| `AJ` | 30.0 dB（預設） | [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv) | · | 3.4e-01 | 2.2e-01 | 9.0e-02 | 1.7e-02 | 4.9e-04 | 0 | 0 |
| `Random` | 30.0 dB（預設） | [`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv) | · | 3.6e-01 | 2.2e-01 | 1.0e-01 | 2.5e-02 | 1.3e-03 | 5.2e-07 | 0 |
| `Pulse` | 27.6 dB（實測 baseline） | [`sim_pulse.csv`](ofdm_interf/results/pulse_4qam/sim_pulse.csv) | 1.3e-01 | 7.7e-02 | 2.8e-02 | 3.0e-03 | 4.8e-05 | 0 | 0 | 0 |
<!-- END gen:sim4 -->

`practical` 接收的同步成功率（同一批模擬）：

<!-- BEGIN gen:sync4 -->
| 干擾 | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|
| `BJ` | · | 0.00 | 0.00 | 0.00 | 0.01 | 1.00 | 1.00 | 1.00 |
| `PBJ_narrow` | · | 0.00 | 0.00 | 0.00 | 0.01 | 1.00 | 1.00 | 1.00 |
| `PBJ_half` | · | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 1.00 | 1.00 |
| `Sweep` | · | 0.00 | 0.00 | 0.00 | 0.03 | 1.00 | 1.00 | 1.00 |
| `AJ` | · | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 1.00 | 1.00 |
| `Random` | · | 0.00 | 0.00 | 0.00 | 0.00 | 1.00 | 1.00 | 1.00 |
| `Pulse` | 0.00 | 0.00 | 0.00 | 0.00 | 0.07 | 1.00 | 1.00 | 1.00 |
<!-- END gen:sync4 -->

### 2.2 REC（乾淨硬體 IQ + 數位干擾，genie timing BER）

<!-- BEGIN gen:rec4 -->
| 干擾 | frames | 乾淨 MER | 資料 | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | 100 | 22.2 dB | [`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv) | · | 4.3e-01 | 2.5e-01 | 8.1e-02 | 4.2e-03 | 1.0e-06 | 0 | 0 |
| `PBJ_narrow` | 100 | 22.2 dB | [`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv) | · | 1.4e-01 | 7.0e-02 | 5.0e-02 | 2.6e-02 | 5.8e-03 | 1.1e-04 | 0 |
| `PBJ_half` | 100 | 22.2 dB | [`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv) | · | 3.2e-01 | 2.2e-01 | 9.8e-02 | 1.8e-02 | 3.3e-04 | 0 | 0 |
| `Sweep` | 99 | 22.6 dB | [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv) | · | 3.0e-01 | 1.5e-01 | 7.2e-02 | 2.2e-02 | 2.8e-03 | 4.0e-05 | 0 |
| `AJ` | 99 | 22.6 dB | [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv) | · | 3.4e-01 | 2.1e-01 | 9.8e-02 | 1.8e-02 | 4.1e-04 | 0 | 0 |
| `Random` | 99 | 22.6 dB | [`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv) | · | 3.6e-01 | 2.1e-01 | 9.6e-02 | 2.4e-02 | 1.4e-03 | 1.1e-06 | 0 |
| `Pulse` | 100 | 22.2 dB | [`rec_pulse.csv`](ofdm_interf/results/pulse_4qam/rec_pulse.csv) | 1.3e-01 | 7.3e-02 | 2.4e-02 | 3.0e-03 | 8.7e-05 | 0 | 0 | 0 |
<!-- END gen:rec4 -->

`BJ`／`PBJ` 使用 stc 12/12 下午的乾淨擷取；12/12 晚間用 liftleaf 的乾淨擷取重跑一次，見 [`rec_bjpbj_rerun_20261212.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj_rerun_20261212.csv)（99 frames）。

### 2.3 RF（空中傳輸，`practical`，nominal SIR）

BER：

<!-- BEGIN gen:rf4_ber -->
| 干擾 | 場次（valid_run） | 資料 | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 2.0e-02 | 1.3e-03 | 5.8e-06 | 0 | 0 | 0 |
| `PBJ_narrow` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 4.7e-02 | 2.1e-02 | 3.6e-03 | 2.8e-05 | 5.4e-04 | — |
| `PBJ_half` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 5.7e-02 | 9.4e-03 | 5.3e-03 | 9.8e-06 | 0 | 0 |
| `PBJ_narrow` | ⚠️ 12/12 晚間重測 | [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv) | · | · | · | · | · | · | 1.0e-06 | 0 |
| `BJ` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 2.3e-05 | 0 | · | · |
| `PBJ_half` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 8.5e-04 | 0 | · | · |
| `Sweep` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | — | 2.6e-02 | 4.6e-03 | 9.3e-05 | 2.6e-05 | 0 |
| `AJ` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | — | 2.7e-02 | 1.3e-03 | 1.0e-06 | 0 | 2.9e-04 |
| `Random` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | — | 2.3e-02 | 9.9e-04 | 4.2e-06 | 0 | 0 |
| `BJ` | ✅ 12/13 run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | · | · | · | · | 0 | 0 | · | · |
| `Pulse` | ✅ 12/13 run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | 3.3e-02 | 1.2e-02 | 1.2e-03 | 6.9e-05 | 0 | 0 | 0 | 0 |
<!-- END gen:rf4_ber -->

FER（frame 錯誤率；沒有同步的 frame 也算錯）：

<!-- BEGIN gen:rf4_fer -->
| 干擾 | 場次（valid_run） | 資料 | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 1.00 | 1.00 | 0.12 | 0.01 | 0.00 | 0.00 |
| `PBJ_narrow` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 1.00 | 1.00 | 1.00 | 0.27 | 0.97 | 1.00 |
| `PBJ_half` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 1.00 | 1.00 | 0.52 | 0.05 | 0.12 | 0.06 |
| `PBJ_narrow` | ⚠️ 12/12 晚間重測 | [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv) | · | · | · | · | · | · | 0.01 | 0.00 |
| `BJ` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 0.15 | 0.00 | · | · |
| `PBJ_half` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 1.00 | 0.01 | · | · |
| `Sweep` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 1.00 | 1.00 | 1.00 | 0.55 | 0.01 | 0.00 |
| `AJ` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 1.00 | 1.00 | 1.00 | 0.01 | 0.00 | 0.01 |
| `Random` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 1.00 | 1.00 | 0.98 | 0.03 | 0.00 | 0.00 |
| `BJ` | ✅ 12/13 run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | · | · | · | · | 0.00 | 0.00 | · | · |
| `Pulse` | ✅ 12/13 run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | 1.00 | 1.00 | 1.00 | 0.34 | 0.00 | 0.00 | 0.00 | 0.00 |
<!-- END gen:rf4_fer -->

同步成功率：

<!-- BEGIN gen:rf4_sync -->
| 干擾 | 場次（valid_run） | 資料 | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|---|
| `BJ` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 0.01 | 0.99 | 0.90 | 0.99 | 1.00 | 1.00 |
| `PBJ_narrow` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 0.05 | 0.82 | 1.00 | 0.94 | 0.05 | 0.00 |
| `PBJ_half` | ⚠️ 12/12 下午 run_33（control 不一致） | [`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv) | · | · | 0.01 | 0.94 | 0.96 | 0.96 | 0.88 | 0.94 |
| `PBJ_narrow` | ⚠️ 12/12 晚間重測 | [`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv) | · | · | · | · | · | · | 1.00 | 1.00 |
| `BJ` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 1.00 | 1.00 | · | · |
| `PBJ_half` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | · | · | 1.00 | 0.99 | · | · |
| `Sweep` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 0.00 | 0.37 | 1.00 | 1.00 | 1.00 | 1.00 |
| `AJ` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 0.00 | 0.24 | 1.00 | 1.00 | 1.00 | 1.00 |
| `Random` | ✅ 12/12 晚間 run_35 | [`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv) | · | · | 0.00 | 0.84 | 1.00 | 1.00 | 1.00 | 1.00 |
| `BJ` | ✅ 12/13 run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | · | · | · | · | 1.00 | 1.00 | · | · |
| `Pulse` | ✅ 12/13 run_37 | [`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv) | 0.78 | 0.76 | 0.90 | 1.00 | 1.00 | 1.00 | 1.00 | 1.00 |
<!-- END gen:rf4_sync -->

- 12/12 下午的 `BJ`／`PBJ` 場次（stc，`run_33`）⚠️：量測後段 905 MHz 出現外部訊號，最後一組 control 幾乎無法同步（見 2.5），後段的點（特別是 `PBJ_narrow` 20、25 dB）受影響；較早的點可看趨勢。`BJ`／`PBJ_half` 10、15 dB 在 12/12 晚間以 `run_33` 的 seed 重測（`run_35` 的錨點），`BJ` 10、15 dB 在 12/13 再測一次（`run_37` 的錨點），兩者皆為 ✅ 列。
- RF 的干擾只在 OFDM burst 發射期間開啟（與 frame 同步），SIM／REC 的干擾則覆蓋整段接收視窗。
- `Pulse` −10 dB 與 −5 dB 在發射端觸發了 DAC 防削波 back-off（平均 5.60 dB 與 0.78 dB，OFDM 訊號一起被調低）；其餘各點 back-off 皆為 0 dB。

### 2.4 RF 接收端實際 SIR（以 REC 估計）

做法：同一干擾、同一 nominal SIR 下，比較 RF 與 REC 在 48 個 data tone 上的超額誤差功率（每 tone EVM² 減去 clean），偏移＝REC 與 RF 的比值（dB）。只採用 RF 解出 ≥ 90 frames、且 REC 誤差明顯高於 clean 的點。

<!-- BEGIN gen:offset4 -->
| 干擾 | 中位數偏移 | 各點（nominal SIR: 偏移 dB） | 資料 |
|---|---|---|---|
| `AJ` | +4.41 dB | +10: 4.58, +15: 4.12, +20: 4.41 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `BJ` | +4.16 dB | +10: 4.14, +15: 4.18 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `PBJ_half` | +4.33 dB | +10: 4.48, +15: 4.19 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `Random` | +4.28 dB | +10: 5.49, +15: 4.28, +20: 4.01 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `Sweep` | +4.78 dB | +10: 6.80, +15: 4.78, +20: 4.25 | [`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv) |
| `BJ` | +6.66 dB | +10: 6.75, +15: 6.56 | [`rf_pulse_sir_offset.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_sir_offset.csv) |
| `Pulse` | +7.42 dB | 0: 10.26, +5: 4.57 | [`rf_pulse_sir_offset.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_sir_offset.csv) |
<!-- END gen:offset4 -->

正值代表**接收端的實際 SIR 比 nominal 高**。12/12 晚間（liftleaf）約 +4.2～+4.8 dB，12/13（stc）約 +6.7～+7.4 dB；兩次量測的偏移不同，所以不能把一次的偏移套到另一次的資料上。

### 2.5 RF 各場次的 clean control 與一致性檢查（含 16-QAM）

<!-- BEGIN gen:controls -->
| 場次 | control | sync | BER | FER | MER (dB) | 一致性檢查 |
|---|---|---|---|---|---|---|
| 4-QAM BJ/PBJ（12/12 下午） | `ctrl_pre_4qam` | 0.94 | 5.3e-03 | 0.08 | 15.60 | ⚠️ 注意 |
| 4-QAM BJ/PBJ（12/12 下午） | `ctrl_post_4qam` | 0.01 | 0 | 0.99 | 20.57 | ⚠️ 注意 |
| 4-QAM PBJ_narrow 重測（12/12 晚間） | `ctrl_pre_4qam` | 1.00 | 0 | 0.00 | 22.64 | ⚠️ 注意 |
| 4-QAM PBJ_narrow 重測（12/12 晚間） | `ctrl_post_4qam` | 0.97 | 0 | 0.03 | 22.56 | ⚠️ 注意 |
| 4-QAM Sweep/AJ/Random（12/12 晚間） | `ctrl_pre_4qam` | 1.00 | 0 | 0.00 | 22.09 | ✅ |
| 4-QAM Sweep/AJ/Random（12/12 晚間） | `ctrl_mid_4qam` | 1.00 | 0 | 0.00 | 22.78 | ✅ |
| 4-QAM Sweep/AJ/Random（12/12 晚間） | `ctrl_post_4qam` | 1.00 | 0 | 0.00 | 22.39 | ✅ |
| 4-QAM Pulse（12/13） | `ctrl_pre_4qam` | 1.00 | 0 | 0.00 | 23.81 | ✅ |
| 4-QAM Pulse（12/13） | `ctrl_mid_4qam` | 1.00 | 0 | 0.00 | 23.49 | ✅ |
| 4-QAM Pulse（12/13） | `ctrl_post_4qam` | 1.00 | 0 | 0.00 | 23.69 | ✅ |
| 16-QAM（12/13） | `ctrl_pre_16qam` | 1.00 | 2.7e-05 | 0.13 | 23.52 | ✅ |
| 16-QAM（12/13） | `ctrl_mid_16qam` | 1.00 | 3.7e-05 | 0.13 | 23.40 | ✅ |
| 16-QAM（12/13） | `ctrl_post_16qam` | 1.00 | 2.7e-05 | 0.10 | 23.60 | ✅ |
| 16-QAM 補錄（12/22） | `ctrl_pre_AJ_16qam` | 1.00 | 1.2e-04 | 0.20 | 20.92 | ⚠️ 注意 |
| 16-QAM 補錄（12/22） | `ctrl_post_AJ_16qam` | 0.99 | 6.3e-05 | 0.21 | 20.83 | ⚠️ 注意 |
| 16-QAM 補錄（12/22） | `ctrl_pre_PBJ_half_16qam` | 1.00 | 2.4e-04 | 0.19 | 20.44 | ⚠️ 注意 |
| 16-QAM 補錄（12/22） | `ctrl_post_PBJ_half_16qam` | 0.98 | 8.0e-05 | 0.29 | 20.62 | ⚠️ 注意 |
| 16-QAM 補錄（12/22） | `ctrl_pre_Random_16qam` | 0.99 | 5.3e-05 | 0.17 | 21.20 | ⚠️ 注意 |
| 16-QAM 補錄（12/22） | `ctrl_post_Random_16qam` | 1.00 | 8.0e-05 | 0.26 | 20.94 | ⚠️ 注意 |
<!-- END gen:controls -->

- 12/12 下午：`ctrl_post` 幾乎無法同步（905 MHz 外部訊號），一致性檢查沒過。
- 12/12 晚間 PBJ_narrow 重測：兩組 control 的 MER 只差 0.08 dB，但 `ctrl_post` 有 3 個 frame 沒解出（FER 0.03 > 0.01），所以一致性檢查依規則沒過；兩個量測點本身 sync 100%，資料可以使用。

---

## 3. 16-QAM：七種干擾

### 3.1 SIM（genie timing BER，Ethan，2026-12-15，100 frames，SNR 31.9 dB＝16-QAM 實測 baseline）

<!-- BEGIN gen:sim16 -->
| 干擾 | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|
| `BJ` | 4.6e-01 | 3.4e-01 | 2.0e-01 | 8.2e-02 | 1.2e-02 | 1.1e-04 | 0 |
| `PBJ_narrow` | 2.2e-01 | 9.6e-02 | 6.6e-02 | 4.4e-02 | 2.5e-02 | 8.7e-03 | 8.3e-04 |
| `PBJ_half` | 3.7e-01 | 2.8e-01 | 1.8e-01 | 8.3e-02 | 2.7e-02 | 2.2e-03 | 6.3e-06 |
| `Sweep` | 3.4e-01 | 2.2e-01 | 1.3e-01 | 6.5e-02 | 2.4e-02 | 5.3e-03 | 2.2e-04 |
| `AJ` | 3.7e-01 | 2.8e-01 | 1.7e-01 | 8.3e-02 | 2.7e-02 | 2.7e-03 | 1.3e-05 |
| `Random` | 4.0e-01 | 2.9e-01 | 1.7e-01 | 8.2e-02 | 2.8e-02 | 4.0e-03 | 4.4e-05 |
| `Pulse` | 1.0e-01 | 5.1e-02 | 2.1e-02 | 4.9e-03 | 3.1e-04 | 0 | 0 |
<!-- END gen:sim16 -->

### 3.2 REC（genie timing BER，stc，2026-12-13，100 frames）

<!-- BEGIN gen:rec16 -->
| 干擾 | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|
| `BJ` | 4.6e-01 | 3.5e-01 | 2.0e-01 | 9.0e-02 | 1.6e-02 | 9.6e-04 | 1.1e-04 |
| `PBJ_narrow` | 2.3e-01 | 9.8e-02 | 6.7e-02 | 4.4e-02 | 2.4e-02 | 9.4e-03 | 1.3e-03 |
| `PBJ_half` | 3.7e-01 | 2.8e-01 | 1.8e-01 | 8.6e-02 | 2.9e-02 | 3.6e-03 | 2.2e-04 |
| `Sweep` | 3.5e-01 | 2.2e-01 | 1.4e-01 | 7.0e-02 | 2.6e-02 | 6.5e-03 | 5.5e-04 |
| `AJ` | 3.8e-01 | 2.8e-01 | 1.8e-01 | 8.4e-02 | 2.9e-02 | 3.8e-03 | 2.0e-04 |
| `Random` | 4.0e-01 | 2.8e-01 | 1.8e-01 | 8.6e-02 | 3.6e-02 | 5.5e-03 | 3.7e-04 |
| `Pulse` | 1.1e-01 | 6.0e-02 | 2.3e-02 | 6.5e-03 | 5.6e-04 | 7.4e-05 | 4.6e-05 |
<!-- END gen:rec16 -->

### 3.3 RF（`practical` BER 與 FER，nominal SIR；stc：四種干擾 12/13，`PBJ_half`／`AJ`／`Random` 12/22 補錄）

<!-- BEGIN gen:rf16 -->
| 干擾 | 錄製日 | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB |
|---|---|---|---|---|---|---|
| `BJ` | 12/13 | · | 6.8e-02<br>FER 1.00 | 8.0e-03<br>FER 1.00 | 3.1e-04<br>FER 0.78 | 6.9e-05<br>FER 0.20 |
| `PBJ_narrow` | 12/13 | · | 4.1e-02<br>FER 1.00 | 2.1e-02<br>FER 1.00 | 6.4e-03<br>FER 1.00 | 6.3e-04<br>FER 1.00 |
| `PBJ_half` | 12/22 | · | 1.2e-01<br>FER 1.00 | 5.7e-02<br>FER 1.00 | 1.4e-02<br>FER 1.00 | 9.0e-04<br>FER 1.00 |
| `Sweep` | 12/13 | · | 5.6e-02<br>FER 1.00 | 2.0e-02<br>FER 1.00 | 4.4e-03<br>FER 1.00 | 2.3e-04<br>FER 0.95 |
| `AJ` | 12/22 | · | 1.2e-01<br>FER 1.00 | 5.7e-02<br>FER 1.00 | 1.3e-02<br>FER 1.00 | 1.5e-03<br>FER 1.00 |
| `Random` | 12/22 | · | 1.4e-01<br>FER 1.00 | 6.0e-02<br>FER 1.00 | 1.0e-02<br>FER 1.00 | 1.1e-03<br>FER 0.99 |
| `Pulse` | 12/13 | 1.7e-02<br>FER 1.00 | 8.9e-03<br>FER 1.00 | 2.5e-04<br>FER 0.91 | 5.8e-05<br>FER 0.18 | · |

資料：[`rf_16qam_all7.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7.csv)
<!-- END gen:rf16 -->

**⚠️ 注意：兩個錄製日的連線條件不同。** `BJ`／`PBJ_narrow`／`Sweep`／`Pulse` 是 12/13 錄的（當天 3 組 control 一致，MER 23.4–23.6 dB），`PBJ_half`／`AJ`／`Random` 是 12/22 補錄的（當天 6 組 control 彼此一致，MER 20.4–21.2 dB、相差 0.76 dB，最低 sync 98.0%）。12/22 的乾淨連線比 12/13 低約 2.5–3 dB，所以 `run_39c` 把兩天合在一起評估時，control 的 MER 差 3.2 dB、超過 1 dB 的門檻，`rf_16qam_all7.csv` 因此標成 `valid_run = false`。這**不代表資料有錯**，而是提醒：**同一天內的干擾可以直接比較；跨日期（例如 12/22 的 `AJ` 對 12/13 的 `BJ`）在同一個 nominal SIR 下比大小時，要考慮 12/22 的連線本來就比較差**。另外 stc 把 `run_39_16qam_one` 開始前的 control 檢查門檻由 sync 99% 放寬到 98.5%。16-QAM 的 clean control 本身 FER 約 0.10–0.29（見 2.5），所以高 SIR 時 FER 不會降到 0。四種干擾、只含 12/13 的原始評估見 [`rf_16qam.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam.csv)。

### 3.4 16-QAM RF 接收端實際 SIR（七種干擾，`run_39c`）

<!-- BEGIN gen:offset16 -->
| 干擾 | 中位數偏移 | 各點（nominal SIR: 偏移 dB） | 資料 |
|---|---|---|---|
| `AJ` | +2.47 dB | +10: 2.45, +15: 2.50 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `BJ` | +7.36 dB | +5: 7.15, +10: 7.40, +15: 7.36 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `PBJ_half` | +2.53 dB | +10: 2.92, +15: 2.15 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `PBJ_narrow` | +7.56 dB | +15: 7.56 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `Pulse` | +5.54 dB | 0: 9.32, +5: 1.75 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `Random` | +4.35 dB | +10: 4.35, +15: 4.39, +20: 1.87 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
| `Sweep` | +7.44 dB | +10: 7.80, +15: 7.08 | [`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv) |
<!-- END gen:offset16 -->

`PBJ_narrow` 10 dB 的 REC 端第 100 frame 有 MER −18.86 dB 的單一異常 frame（`E_rec = 61.68`），已在 `run_39c` 中加入 `E_rec < 6 * E_nom` 異常保護濾除（`used = 0`），濾除後 `PBJ_narrow` 偏移為 `+7.56 dB`，與同日（12/13）的 `BJ`（`+7.36 dB`）及 `Sweep`（`+7.44 dB`）完全一致。`Pulse` 各點偏移分散仍較大（見上表）。

---

## 4. 各實驗細節：設定、資料、圖

### 4.1 `gates`：硬體檢查與乾淨基準（H0／G3／G4）

- **H0**（`run_01_hw_check`，不發射）：確認 Toolbox、兩台 USRP、RX 串流。
- **G3**（`run_10` 錄乾淨訊號、`run_11` 判定）：sync ≥ 99%、4-QAM BER 上界 < 1e-4、跨 session MER 差 ≤ 1 dB。
  - 12/12 下午（stc）：PASS；4-QAM sync 100%、BER 0、MER 22.3 dB；16-QAM BER 3.85e-5、MER 22.3 dB。
  - 12/12 晚間（liftleaf，2026-12-22 離線重跑 `run_11` 結果相同）：4 個 session 中 3 個 PASS；4-QAM 19:53 有 1 個 frame 大量錯誤（BER 1.88e-4、FER 0.01）→ FAIL，4-QAM 20:15 BER 0 → PASS，16-QAM 兩個 session BER 3.02e-5 與 3.91e-5 → PASS；跨 session MER 差 4-QAM 0.89 dB、16-QAM 0.07 dB → PASS。
  - `rf_baseline.mat` 只存在各自電腦上（不進 Git）。
- **G4**（`run_12_replay_check` 與各 RF 評估腳本）：每個擷取檔離線重播兩次必須位元一致，並記錄 SHA-256。2026-12-22 在 liftleaf 電腦上重播全部 33 個擷取檔：全部 bit-exact，SHA-256 與清單一致。

<!-- BEGIN gen:gates -->
| H0（不發射） | 資料 | 結果 | RX 30 blocks |
|---|---|---|---|
| 最新一次（stc 2026-12-22） | [`hw_check.csv`](ofdm_interf/results/gates/hw_check.csv) | ✅ PASS | 30 valid, 0 empty, 0 overflow, noise rms 8.90e-05, peak 3.19e-04 |
| 2026-12-12 晚間（liftleaf） | [`hw_check_rerun_20261212.csv`](ofdm_interf/results/gates/hw_check_rerun_20261212.csv) | ✅ PASS | 30 valid, 0 empty, 0 overflow, noise rms 8.61e-05, peak 3.82e-04 |

| G4 checksum 清單 | 資料 | 檔案數 | 大小 | bit-exact 重播 |
|---|---|---|---|---|
| 12/12 下午 clean（stc） | [`capture_checksums.csv`](ofdm_interf/results/gates/capture_checksums.csv) | 2 | 44 MB | 2/2 |
| 12/12 晚間 clean（liftleaf） | [`capture_checksums_rerun_20261212.csv`](ofdm_interf/results/gates/capture_checksums_rerun_20261212.csv) | 4 | 80 MB | 4/4 |
| PBJ_narrow 重測 | [`capture_checksums_rf_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/capture_checksums_rf_20261212.csv) | 4 | 80 MB | （只有 SHA-256） |
| Sweep/AJ/Random RF | [`capture_checksums_rf_20261212.csv`](ofdm_interf/results/sweep_aj_random_4qam/capture_checksums_rf_20261212.csv) | 25 | 498 MB | （只有 SHA-256） |
| Pulse RF | [`capture_checksums_rf_pulse_20261213.csv`](ofdm_interf/results/pulse_4qam/capture_checksums_rf_pulse_20261213.csv) | 13 | 283 MB | 13/13 |
| 16-QAM RF（12/13） | [`capture_checksums_rf_16qam_20261213.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_20261213.csv) | 19 | 423 MB | 19/19 |
| 16-QAM RF 七種（12/13 + 12/22） | [`capture_checksums_rf_16qam_all7_20261222.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_all7_20261222.csv) | 37 | 811 MB | 37/37 |
<!-- END gen:gates -->

資料：<!-- BEGIN gen:csv:gates -->
[`capture_checksums.csv`](ofdm_interf/results/gates/capture_checksums.csv)、[`capture_checksums_rerun_20261212.csv`](ofdm_interf/results/gates/capture_checksums_rerun_20261212.csv)、[`hw_check.csv`](ofdm_interf/results/gates/hw_check.csv)、[`hw_check_rerun_20261212.csv`](ofdm_interf/results/gates/hw_check_rerun_20261212.csv)
<!-- END gen:csv:gates -->

### 4.2 `bjpbj_4qam`：BJ／PBJ_narrow／PBJ_half

- **干擾定義**（`common/bjpbj_scenarios.m`）：`BJ` 全頻帶雜訊；`PBJ_narrow` 100 kHz、中心 +218.75 kHz（約 7 個 data tone，不碰 pilot）；`PBJ_half` 整個負半頻帶（24 個 data tone，蓋住 −21、−7 兩個 pilot）。
- **SIM**（`run_22`，Ethan 12/11 首次產生；12/12 與 12/22 重跑，數值完全相同）：SIR −5:5:25 dB、200 frames/點、seed0 2200、SNR 30 dB／CFO 0（尚無 baseline 時的預設值）。
- **REC**（`run_23`）：stc 12/12 下午 100 frames；liftleaf 12/12 晚間 99 frames（`rec_bjpbj_rerun_20261212.csv`）。
- **RF**（`run_33` 擷取、`run_34` 評估，stc 12/12 下午）：20 個 session（18 個干擾點 + 前後 control）；⚠️ 一致性檢查沒過（量測後段有 905 MHz 外部訊號，見 2.3、2.5）。
- **圖**：`run_22`／`run_23`／`run_34` 的圖只顯示、沒有存檔，所以這個實驗沒有已提交的圖。
- **原始擷取**：`data/bjpbj_4qam/`（在 stc 的電腦上，尚未整理）。

資料：<!-- BEGIN gen:csv:bjpbj_4qam -->
[`rec_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj.csv)、[`rec_bjpbj_rerun_20261212.csv`](ofdm_interf/results/bjpbj_4qam/rec_bjpbj_rerun_20261212.csv)、[`rf_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/rf_bjpbj.csv)、[`sim_bjpbj.csv`](ofdm_interf/results/bjpbj_4qam/sim_bjpbj.csv)
<!-- END gen:csv:bjpbj_4qam -->

### 4.3 `pbj_narrow_rerun_4qam`：PBJ_narrow 20／25 dB 重測（liftleaf，12/12 晚間）

下午的 `PBJ_narrow` 20、25 dB 幾乎無法同步（sync 0.05 與 0），晚間以**相同設定、label 與 seed** 重測：兩點 sync 100%，BER 1.0e-6 與 0（見 2.3）。重建方式：把這 4 個擷取檔放進 `data/bjpbj_4qam/` 後執行 `run_34`（2026-12-22 已驗證可逐欄重現）。原始擷取：`data/pbj_narrow_rerun_4qam/`（4 檔，含 `MANIFEST.csv`）。

資料：<!-- BEGIN gen:csv:pbj_narrow_rerun_4qam -->
[`capture_checksums_rf_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/capture_checksums_rf_20261212.csv)、[`rf_pbj_narrow_rerun_20261212.csv`](ofdm_interf/results/pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv)
<!-- END gen:csv:pbj_narrow_rerun_4qam -->

### 4.4 `sweep_aj_random_4qam`：Sweep／AJ／Random（liftleaf，12/12）

- **干擾定義**：`Sweep` 100 kHz 雜訊，中心在 52 個 active subcarrier（812.5 kHz）上每 1 ms 掃一次（Schösser et al.）；`AJ` 依 Kaplan 碩論 AJ2：−26～−14 振幅 √(2/3)、−13～−1 振幅 √(4/3)、其餘 0（ρ = 0.5）；`Random` 每個 OFDM symbol 每個 active subcarrier 以機率 0.25 被干擾（Yun et al.）。
- **SIM**（`run_24`）：同 `run_22` 設定（200 frames、SNR 30 dB／CFO 0）。**REC**（`run_25`）：liftleaf 12/12 晚間乾淨擷取，99 frames。
- **RF**（`run_35` 擷取、`run_36` 評估）：22 個干擾 session（三種干擾 × SIR 0:5:25 dB，加上 `BJ`／`PBJ_half` 10、15 dB 錨點，沿用 `run_33` 的 seed）＋前／中／後 3 組 control，以固定 seed 打亂順序；`valid_run = true`。
- **原始擷取**：`data/sweep_aj_random_4qam/`（25 檔，含 `MANIFEST.csv` 與 session log）。

- **Sweep 掃頻速率相變（`run_46` 擷取、`run_46b` 評估，stc 12/22）**：掃描 $T_{\text{sw}} \in \{20, 50, 100, 250, 1000, 20000\}\ \mu\text{s}$ 跨越單一 FFT 符號時間 $T_u = 64\ \mu\text{s}$ 與整張 frame $8.32\ \text{ms}$（SIM/REC 80 frames + USRP Dual-TX OTA 14 sessions，controls MER spread 0.09 dB ✅）：

<!-- BEGIN gen:sweep_speed -->
| 條件（Sweep 掃頻週期 T_sw） | 20 μs | 50 μs | 100 μs | 250 μs | 1 ms | 20 ms |
|---|---|---|---|---|---|---|
| SIM SIR 0 dB | 2.5e-01 | 2.8e-01 | 2.6e-01 | 2.3e-01 | 1.6e-01 | 1.3e-01 |
| SIM SIR +10 dB | 6.2e-03 | 7.1e-03 | 9.8e-03 | 1.7e-02 | 2.3e-02 | 2.4e-02 |
| SIM SIR +15 dB | 9.1e-06 | 3.0e-05 | 4.8e-05 | 7.0e-04 | 2.5e-03 | 3.2e-03 |
| REC SIR 0 dB | 2.6e-01 | 2.8e-01 | 2.7e-01 | 2.3e-01 | 1.5e-01 | 1.4e-01 |
| REC SIR +10 dB | 5.8e-03 | 7.2e-03 | 9.8e-03 | 1.6e-02 | 2.1e-02 | 2.5e-02 |
| REC SIR +15 dB | 1.7e-05 | 3.4e-05 | 9.0e-05 | 8.5e-04 | 2.9e-03 | 3.6e-03 |
| RF OTA Nominal +5 dB | 3.4e-03<br>sync 0.85 | 3.5e-03<br>sync 0.86 | 5.2e-03<br>sync 0.89 | 1.1e-02<br>sync 0.88 | 1.7e-02<br>sync 0.79 | 2.0e-02<br>sync 0.84 |
| RF OTA Nominal +10 dB | 4.4e-05<br>sync 1.00 | 2.8e-04<br>sync 1.00 | 3.4e-05<br>sync 1.00 | 3.6e-04<br>sync 1.00 | 1.9e-03<br>sync 1.00 | 1.9e-03<br>sync 1.00 |

RF Controls（2 組 clean）：sync 全 1.00、BER 全 0、MER 22.87–22.97 dB（spread 0.09 dB ✅）。資料：[`sweep_speed_sim_rec_rf.csv`](ofdm_interf/results/sweep_aj_random_4qam/sweep_speed_sim_rec_rf.csv)
<!-- END gen:sweep_speed -->

資料：<!-- BEGIN gen:csv:sweep_aj_random_4qam -->
[`capture_checksums_rf_20261212.csv`](ofdm_interf/results/sweep_aj_random_4qam/capture_checksums_rf_20261212.csv)、[`rec_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rec_sweep_aj_random.csv)、[`rf_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random.csv)、[`rf_sweep_aj_random_sir_offset.csv`](ofdm_interf/results/sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv)、[`sim_sweep_aj_random.csv`](ofdm_interf/results/sweep_aj_random_4qam/sim_sweep_aj_random.csv)、[`sweep_speed_sim_rec_rf.csv`](ofdm_interf/results/sweep_aj_random_4qam/sweep_speed_sim_rec_rf.csv)
<!-- END gen:csv:sweep_aj_random_4qam -->

SIM 圖（`run_24`）：

<!-- BEGIN gen:figs:sweep_aj_random_4qam/figures/sim -->
<details><summary>9 張圖：<code>results/sweep_aj_random_4qam/figures/sim/</code></summary>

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

REC 圖（`run_25`）：

<!-- BEGIN gen:figs:sweep_aj_random_4qam/figures/rec -->
<details><summary>8 張圖：<code>results/sweep_aj_random_4qam/figures/rec/</code></summary>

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

RF 圖（`run_36`，含 SIM／REC／RF 同圖與估計接收 SIR）：

<!-- BEGIN gen:figs:sweep_aj_random_4qam/figures/rf -->
<details><summary>11 張圖：<code>results/sweep_aj_random_4qam/figures/rf/</code></summary>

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

### 4.5 `pulse_4qam`：Pulse（stc，12/13）

- **干擾定義**（`common/pulse_scenarios.m`）：雜訊脈衝，10% duty、週期 1 ms（每 1000 samples 開 100 samples），脈衝相位每個 frame 隨機。
- **SIM**（`run_26`）：SIR −10:5:25 dB、200 frames、SNR 27.6 dB（stc 的實測 baseline），含相位平均理論線 `theory_pulse`。**REC**（`run_27`）：100 frames。
- **RF**（`run_37` 擷取、`run_38` 評估）：13 個 session（8 個 Pulse 點、`BJ` 10／15 dB 錨點、3 組 control），`valid_run = true`，13/13 G4 PASS；−10／−5 dB 有 back-off（見 2.3）。
- **原始擷取**：`data/pulse_4qam/`（在 stc 的電腦上，尚未整理）。

- **Pulse 等平均功率 Duty Sweep（`run_47` 擷取、`run_47b` 評估，stc 12/22）**：固定整張 frame 平均 SIR = +10 dB，改變 duty cycle 5%–100%（7 sessions，controls MER spread 0.20 dB ✅）：

<!-- BEGIN gen:rf_pulse_duty -->
| Duty Cycle | In-burst SIR（等平均 +10 dB） | sync | BER | FER | MER |
|---|---|---|---|---|---|
| 5% | -3.01 dB | 0.84 | 8.5e-03 | 1.00 | 12.25 dB |
| 10% | +0.00 dB | 0.87 | 7.5e-03 | 1.00 | 11.97 dB |
| 25% | +3.98 dB | 0.82 | 3.7e-03 | 1.00 | 11.96 dB |
| 50% | +6.99 dB | 0.90 | 1.5e-03 | 1.00 | 10.77 dB |
| 100% | +10.00 dB | 1.00 | 1.9e-04 | 0.65 | 10.70 dB |

Controls（2 組 clean）：sync 全 1.00、BER 全 0、MER 21.51–21.71 dB（spread 0.20 dB ✅）。資料：[`rf_pulse_duty.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_duty.csv)
<!-- END gen:rf_pulse_duty -->

資料：<!-- BEGIN gen:csv:pulse_4qam -->
[`capture_checksums_rf_pulse_20261213.csv`](ofdm_interf/results/pulse_4qam/capture_checksums_rf_pulse_20261213.csv)、[`rec_pulse.csv`](ofdm_interf/results/pulse_4qam/rec_pulse.csv)、[`rf_pulse.csv`](ofdm_interf/results/pulse_4qam/rf_pulse.csv)、[`rf_pulse_duty.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_duty.csv)、[`rf_pulse_sir_offset.csv`](ofdm_interf/results/pulse_4qam/rf_pulse_sir_offset.csv)、[`sim_pulse.csv`](ofdm_interf/results/pulse_4qam/sim_pulse.csv)
<!-- END gen:csv:pulse_4qam -->

SIM 圖（`run_26`，含七種干擾同圖）：

<!-- BEGIN gen:figs:pulse_4qam/figures/sim -->
<details><summary>9 張圖：<code>results/pulse_4qam/figures/sim/</code></summary>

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

REC 圖（`run_27`）：

<!-- BEGIN gen:figs:pulse_4qam/figures/rec -->
<details><summary>10 張圖：<code>results/pulse_4qam/figures/rec/</code></summary>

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

RF 圖（`run_38`，含接收 SIR 平移與等平均功率下 Pulse vs BJ）：

<!-- BEGIN gen:figs:pulse_4qam/figures/rf -->
<details><summary>9 張圖：<code>results/pulse_4qam/figures/rf/</code></summary>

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

### 4.6 `preamble_pilot_4qam`：Preamble／Pilot／Spoofing 定向攻擊（SIM 12/13 + RF 12/22，stc）

- **時域**：`BJ_all`（整張 frame）、`STS_only`（前 160 samples）、`LTS_only`（後 160 samples）、`BJ_preamble`／`Preamble_all`（STS＋LTS，約 3.85% 時間）、`BJ_payload`／`Payload_only`（只打 payload）。
- **頻域**：`PBJ_data_only`（窄頻，只蓋 data tone）、`PBJ_pilot_hit`（窄頻蓋住 +7 pilot）、`Pilot_only`（只打 4 個 pilot，不碰任何 data tone）。
- **協定偽裝（RF 新增）**：`Spoof_STS`（12 根 STS 梳狀子載波）、`Spoof_LTS`（52 根 LTS 波形）、`Spoof_Preamble`（STS+LTS 連續重複）。
- **SIM**（`run_28`）：200 frames、SNR 27.6 dB（stc 實測 baseline）。下表每格為 genie timing BER 與 `practical` 同步成功率：

<!-- BEGIN gen:prepilot -->
| 攻擊 | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|
| `BJ_all` | 4.4e-01<br>sync 0.00 | 2.5e-01<br>sync 0.00 | 6.9e-02<br>sync 0.00 | 3.2e-03<br>sync 0.01 | 5.2e-07<br>sync 0.99 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `BJ_preamble` | 2.8e-01<br>sync 0.00 | 1.1e-01<br>sync 0.00 | 5.6e-03<br>sync 0.00 | 0<br>sync 0.81 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `BJ_payload` | 3.2e-01<br>sync 0.68 | 1.6e-01<br>sync 1.00 | 3.5e-02<br>sync 1.00 | 6.4e-04<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
| `PBJ_data_only` | 1.5e-01<br>sync 0.00 | 6.9e-02<br>sync 0.00 | 5.0e-02<br>sync 0.00 | 2.5e-02<br>sync 0.02 | 5.8e-03<br>sync 1.00 | 1.1e-04<br>sync 1.00 | 0<br>sync 1.00 |
| `PBJ_pilot_hit` | 2.6e-01<br>sync 0.00 | 1.2e-01<br>sync 0.00 | 8.6e-02<br>sync 0.00 | 3.2e-02<br>sync 0.01 | 5.4e-03<br>sync 1.00 | 1.6e-04<br>sync 1.00 | 0<br>sync 1.00 |
| `Pilot_only` | 4.9e-01<br>sync 0.00 | 4.4e-01<br>sync 0.00 | 3.3e-01<br>sync 0.00 | 1.4e-01<br>sync 0.01 | 5.1e-03<br>sync 1.00 | 0<br>sync 1.00 | 0<br>sync 1.00 |
<!-- END gen:prepilot -->

- **RF 實機驗證**（`run_43` 擷取、`run_44` 評估，stc 12/22，69 sessions＝11 種攻擊 × 6 SIR + 3 組 clean controls）：

<!-- BEGIN gen:rf_targeted -->
| 攻擊（RF practical） | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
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

Controls（3 組 clean）：sync 全 1.00、BER 全 0、MER 20.92–21.04 dB（spread 0.12 dB ✅）。資料：[`rf_targeted.csv`](ofdm_interf/results/preamble_pilot_4qam/rf_targeted.csv)
<!-- END gen:rf_targeted -->

資料：<!-- BEGIN gen:csv:preamble_pilot_4qam -->
[`rf_targeted.csv`](ofdm_interf/results/preamble_pilot_4qam/rf_targeted.csv)、[`sim_preamble_pilot.csv`](ofdm_interf/results/preamble_pilot_4qam/sim_preamble_pilot.csv)
<!-- END gen:csv:preamble_pilot_4qam -->

<!-- BEGIN gen:figs:preamble_pilot_4qam/figures/sim -->
<details><summary>6 張圖：<code>results/preamble_pilot_4qam/figures/sim/</code></summary>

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

RF 圖（`run_44`）：

<!-- BEGIN gen:figs:preamble_pilot_4qam/figures/rf -->
<details><summary>3 張圖：<code>results/preamble_pilot_4qam/figures/rf/</code></summary>

**01_RF_TimeSelective_STS_LTS_Preamble.png**

![01_RF_TimeSelective_STS_LTS_Preamble.png](ofdm_interf/results/preamble_pilot_4qam/figures/rf/01_RF_TimeSelective_STS_LTS_Preamble.png)

**02_RF_Pilot_Targeting_Attacks.png**

![02_RF_Pilot_Targeting_Attacks.png](ofdm_interf/results/preamble_pilot_4qam/figures/rf/02_RF_Pilot_Targeting_Attacks.png)

**03_RF_STS_LTS_Spoofing_Attacks.png**

![03_RF_STS_LTS_Spoofing_Attacks.png](ofdm_interf/results/preamble_pilot_4qam/figures/rf/03_RF_STS_LTS_Spoofing_Attacks.png)

</details>
<!-- END gen:figs:preamble_pilot_4qam/figures/rf -->

### 4.7 `all_jammers_16qam`：16-QAM 七種干擾（stc 12/13；SIM 為 Ethan 12/15）

- **SIM**（`run_29b`）：100 frames、16-QAM 實測 baseline（SNR 31.9 dB）。**REC**（`run_29`）：100 frames，並與 4-QAM REC 同圖比較。
- **RF**：12/13 以 `run_39` 錄 19 個 session（`BJ`／`PBJ_narrow`／`Sweep` 5–20 dB、`Pulse` 0–15 dB、3 組 control），`run_39b` 評估，一致性檢查通過，19/19 G4 PASS；`Sweep` +20 dB 第一次遇到 905 MHz 外部訊號而中止，之後以 `resume` 補錄（見 `session_log_aborted_*.csv`）。12/22 以 `run_39_16qam_one` 補錄 `PBJ_half`／`AJ`／`Random`（各 5–20 dB 加前後 control，共 18 個 session），`run_39c` 把七種干擾一起評估，37/37 G4 PASS；跨日期比較的注意事項見 3.3。
- **原始擷取**：`data/all_jammers_16qam/`（在 stc 的電腦上，尚未整理）。

資料：<!-- BEGIN gen:csv:all_jammers_16qam -->
[`capture_checksums_rf_16qam_20261213.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_20261213.csv)、[`capture_checksums_rf_16qam_all7_20261222.csv`](ofdm_interf/results/all_jammers_16qam/capture_checksums_rf_16qam_all7_20261222.csv)、[`rec_16qam.csv`](ofdm_interf/results/all_jammers_16qam/rec_16qam.csv)、[`rf_16qam.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam.csv)、[`rf_16qam_all7.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7.csv)、[`rf_16qam_all7_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_all7_sir_offset.csv)、[`rf_16qam_sir_offset.csv`](ofdm_interf/results/all_jammers_16qam/rf_16qam_sir_offset.csv)、[`sim_16qam.csv`](ofdm_interf/results/all_jammers_16qam/sim_16qam.csv)
<!-- END gen:csv:all_jammers_16qam -->

SIM 圖（`run_29b`）：

<!-- BEGIN gen:figs:all_jammers_16qam/figures/sim -->
<details><summary>6 張圖：<code>results/all_jammers_16qam/figures/sim/</code></summary>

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

REC 圖（`run_29`）：

<!-- BEGIN gen:figs:all_jammers_16qam/figures/rec -->
<details><summary>6 張圖：<code>results/all_jammers_16qam/figures/rec/</code></summary>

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

RF 圖（`run_39b`）：

<!-- BEGIN gen:figs:all_jammers_16qam/figures/rf -->
<details><summary>5 張圖：<code>results/all_jammers_16qam/figures/rf/</code></summary>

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

七種干擾的 16-QAM RF 評估圖（`run_39c`，12/13 + 12/22）：

<!-- BEGIN gen:figs:all_jammers_16qam/figures/rf_all7 -->
<details><summary>5 張圖：<code>results/all_jammers_16qam/figures/rf_all7/</code></summary>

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

### 4.8 `ofdm_im`：OFDM with Index Modulation（SIM 12/15 & 12/22 + USRP OTA RF 12/22，stc）

程式在 `ofdm_interf/im/`（`im_config`、`im_modulate`、`im_demod_ml`、`im_perm`）；腳本為 `run_50`／`run_51`／`run_52`（模擬）、`run_53`（RF 擷取）與 `run_54`（RF 評估）。

- **論文重現**（`run_50`，Kaplan et al., ITNAC 2020）：N = 128、CP 16、(n, k) = (4, 2) BPSK、10-tap Rayleigh，與相同頻譜效率的 classical BPSK OFDM 比較。下表為 Fig. 3（SNR 30 dB）BER 對 SJR：

<!-- BEGIN gen:im_kaplan -->
| 組別 | ρ | SJR (dB) | OFDM-IM BER | Classical OFDM BER |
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

- **與 Lab 5 同速率比較**（`run_51`，80 frames/點，2.0 bit／subcarrier）：Classical 4-QAM OFDM、OFDM-IM (4,3) 4-QAM、OFDM-IM (4,2) 8-PSK，在 Lab 5 AWGN 與 6-tap Rayleigh（TDL）通道、七種干擾下：

<!-- BEGIN gen:im_lab5 -->
**AWGN_Lab5**（genie timing BER；乾淨列為無干擾，其餘為 SIR 10 dB / 20 dB）

| 干擾 | `OFDM_4QAM` | `OFDM_IM_4_3_4QAM` | `OFDM_IM_4_2_8PSK` |
|---|---|---|---|
| `none` | 0 | 0 | 0 |
| `BJ` | 3.4e-03 / 0 | 1.9e-03 / 0 | 2.7e-02 / 0 |
| `PBJ_narrow` | 2.5e-02 / 1.4e-04 | 3.3e-02 / 5.1e-05 | 3.6e-02 / 1.6e-03 |
| `PBJ_half` | 1.7e-02 / 0 | 2.2e-02 / 0 | 3.8e-02 / 5.2e-05 |
| `Sweep` | 2.7e-02 / 2.0e-05 | 3.1e-02 / 1.4e-05 | 4.6e-02 / 4.5e-04 |
| `AJ` | 1.8e-02 / 0 | 2.4e-02 / 0 | 4.0e-02 / 1.2e-04 |
| `Random` | 2.1e-02 / 1.3e-06 | 2.1e-02 / 0 | 4.2e-02 / 1.9e-04 |
| `Pulse` | 3.9e-05 / 0 | 1.8e-05 / 0 | 7.2e-04 / 0 |

**TDL_6tap_Ray**（genie timing BER；乾淨列為無干擾，其餘為 SIR 10 dB / 20 dB）

| 干擾 | `OFDM_4QAM` | `OFDM_IM_4_3_4QAM` | `OFDM_IM_4_2_8PSK` |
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

- **Subcarrier interleaving**（`run_52`，stc 12/22，60 frames/點）：OFDM-IM 預設把相鄰 4 個 subcarrier 當一個 subblock；`im_perm` 把 subblock 打散到整個頻帶（`IM.interleave = true` 才啟用，預設關閉，所以前面的結果不變）。比較 Classical 4-QAM、OFDM-IM (4,3) 連續分組、(4,3) 交錯、(4,2) 8-PSK 交錯，兩種通道、七種干擾，結果在 `sim_ofdm_im_interleave.csv` 與 `IL_*` 圖。
- **USRP Dual-TX OTA 實機背靠背驗證**（`run_53` 擷取、`run_54` 評估，stc 12/22，42 sessions，100 frames/點，同為 9,600 bits/frame 與等平均功率）：比較 Classical 4-QAM 與交錯式 OFDM-IM (4,3,4-QAM) 於 Clean、BJ、PBJ_narrow、Pulse 下的實測 BER 與 FER：

<!-- BEGIN gen:rf_ofdm_im -->
| 干擾 | 調變（9,600 bits/frame） | -10 dB | -5 dB | 0 dB | +5 dB | +10 dB | +15 dB | +20 dB | +25 dB |
|---|---|---|---|---|---|---|---|---|---|
| `BJ` | Classical 4-QAM | · | · | —<br>FER 1.00 | —<br>FER 1.00 | 2.2e-04<br>FER 0.81 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `BJ` | OFDM-IM (4,3) Interl. | · | · | —<br>FER 1.00 | —<br>FER 1.00 | 9.0e-05<br>FER 0.41 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `PBJ_narrow` | Classical 4-QAM | · | · | 9.8e-02<br>FER 1.00 | 3.8e-02<br>FER 1.00 | 1.4e-02<br>FER 1.00 | 1.4e-03<br>FER 1.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `PBJ_narrow` | OFDM-IM (4,3) Interl. | · | · | 6.9e-02<br>FER 1.00 | 5.4e-02<br>FER 1.00 | 1.3e-02<br>FER 1.00 | 5.2e-04<br>FER 0.94 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `Pulse` | Classical 4-QAM | 3.1e-02<br>FER 1.00 | 1.3e-02<br>FER 1.00 | 7.8e-03<br>FER 1.00 | 8.0e-04<br>FER 1.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| `Pulse` | OFDM-IM (4,3) Interl. | 4.2e-02<br>FER 1.00 | 1.7e-02<br>FER 1.00 | 1.1e-02<br>FER 1.00 | 6.3e-06<br>FER 0.03 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |

Clean 基準：Classical 4-QAM 與 OFDM-IM (4,3) Interleaved 皆為 sync 1.00、BER 0、FER 0.00。資料：[`rf_ofdm_im_vs_lab5.csv`](ofdm_interf/results/ofdm_im/rf_ofdm_im_vs_lab5.csv)
<!-- END gen:rf_ofdm_im -->

資料：<!-- BEGIN gen:csv:ofdm_im -->
[`rf_ofdm_im_vs_lab5.csv`](ofdm_interf/results/ofdm_im/rf_ofdm_im_vs_lab5.csv)、[`sim_ofdm_im_interleave.csv`](ofdm_interf/results/ofdm_im/sim_ofdm_im_interleave.csv)、[`sim_ofdm_im_kaplan.csv`](ofdm_interf/results/ofdm_im/sim_ofdm_im_kaplan.csv)、[`sim_ofdm_im_vs_lab5.csv`](ofdm_interf/results/ofdm_im/sim_ofdm_im_vs_lab5.csv)
<!-- END gen:csv:ofdm_im -->

<!-- BEGIN gen:figs:ofdm_im/figures/sim -->
<details><summary>10 張圖：<code>results/ofdm_im/figures/sim/</code></summary>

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

RF OTA 圖（`run_54`）：

<!-- BEGIN gen:figs:ofdm_im/figures/rf -->
<details><summary>2 張圖：<code>results/ofdm_im/figures/rf/</code></summary>

**OTA_01_OFDM_IM_vs_Classical_BER_Curves.png**

![OTA_01_OFDM_IM_vs_Classical_BER_Curves.png](ofdm_interf/results/ofdm_im/figures/rf/OTA_01_OFDM_IM_vs_Classical_BER_Curves.png)

**OTA_02_OFDM_IM_vs_Classical_FER_Curves.png**

![OTA_02_OFDM_IM_vs_Classical_FER_Curves.png](ofdm_interf/results/ofdm_im/figures/rf/OTA_02_OFDM_IM_vs_Classical_FER_Curves.png)

</details>
<!-- END gen:figs:ofdm_im/figures/rf -->

### 4.9 `report`：報告與簡報用圖

- `run_40_report_visuals`：七種干擾的時頻指紋圖與 4-Panel 受害解剖圖（有本機擷取檔時用實測 IQ）。
- `run_42_plot_jammer_waveforms`：八種純干擾波形（含 `Pilot_only`）的時域包絡、PSD 與 STFT。
- `run_47_report_paper_figs`（stc，12/26）：報告用的 300 DPI 合成圖 P01–P05，每張整合一個主題的 SIM／REC／RF 結果，只讀已提交的 CSV。
- `run_48_plot_jammer_tf_atlas`（stc，12/26）：用 `intf_generate` 實際產生的 10 種干擾波形畫的時頻分類圖（P00）。

<!-- BEGIN gen:figs:report/figures/visuals -->
<details><summary>12 張圖：<code>results/report/figures/visuals/</code></summary>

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
<details><summary>9 張圖：<code>results/report/figures/jammer_waveforms/</code></summary>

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
<details><summary>6 張圖：<code>results/report/figures/paper/</code></summary>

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

### 4.10 `cfo_pilot_4vs16`：殘留 CFO + `Pilot_only`（RF，4-QAM／16-QAM 背靠背，Ethan，12/26）

- **目的**：`Pilot_only` 只打 4 根 pilot，靠的是破壞接收端的相位追蹤（CPE）。這個實驗看殘留 CFO 越大（相位轉得越快、越需要 pilot）時，`Pilot_only` 的傷害會不會變大，以及 4-QAM 與 16-QAM 的差別。
- **設定**：`run_60` 擷取、`run_60b` 評估、`run_60c` 畫 4-Panel 圖；905 MHz、`dual_tx_2901`，每場 100 frames，每個點 4-QAM 與 16-QAM 背靠背錄，共 48 場。
  - **Track 1（數位殘留 CFO）**：在 STS／LTS 之後，對 payload（TX1 與 TX2 一起）加上 f_res = 0／30／80／150／400 Hz 的相位旋轉（150 Hz 約每 frame 轉 432°）；情境為 Clean、`Pilot_only` +10 dB 與 +5 dB。
  - **Track 2（真實 LO 偏移）**：把 USRP-2920 的中心頻率調低 5／15／25／35 kHz；情境為 Clean 與 `Pilot_only` +10 dB。
  - 每個擷取檔另外用「關閉 pilot 相位追蹤（cpe = 0）」解調一次，當作對照。
- **結果**：

<!-- BEGIN gen:rf_cfo_pilot -->
| 調變 | 情境（`practical` BER／FER） | f_res 0 Hz | f_res 30 Hz | f_res 80 Hz | f_res 150 Hz | f_res 400 Hz |
|---|---|---|---|---|---|---|
| 4-QAM | Clean | · | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 |
| 4-QAM | `Pilot_only` +10 dB | 1.5e-03<br>FER 0.51 | 1.5e-03<br>FER 0.66 | 1.8e-03<br>FER 0.69 | 7.1e-03<br>FER 0.71 | 8.5e-03<br>FER 0.78 |
| 4-QAM | `Pilot_only` +5 dB | 8.1e-02<br>FER 1.00 | 9.3e-02<br>FER 1.00 | 7.7e-02<br>FER 1.00 | 9.8e-02<br>FER 1.00 | 8.3e-02<br>FER 1.00 |
| 4-QAM | Clean，**關閉 pilot 相位追蹤** | · | 4.3e-01 | 5.6e-01 | 4.7e-01 | 4.9e-01 |
| 16-QAM | Clean | · | 5.9e-05<br>FER 0.21 | 2.4e-05<br>FER 0.10 | 2.2e-04<br>FER 0.15 | 6.8e-05<br>FER 0.21 |
| 16-QAM | `Pilot_only` +10 dB | 3.6e-02<br>FER 1.00 | 4.3e-02<br>FER 1.00 | 4.6e-02<br>FER 1.00 | 4.1e-02<br>FER 1.00 | 4.8e-02<br>FER 1.00 |
| 16-QAM | `Pilot_only` +5 dB | 1.7e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 | 1.6e-01<br>FER 1.00 |
| 16-QAM | Clean，**關閉 pilot 相位追蹤** | · | 3.5e-01 | 4.4e-01 | 4.0e-01 | 4.1e-01 |

f_res = 0 Hz 的 Clean 見下方 controls。每格 100 frames。

| 調變 | 情境（`practical` BER／FER） | LO 偏移 5 kHz | LO 偏移 15 kHz | LO 偏移 25 kHz | LO 偏移 35 kHz |
|---|---|---|---|---|---|
| 4-QAM | Clean | 0<br>FER 0.00 | 0<br>FER 0.00 | 0<br>FER 0.00 | 5.0e-01<br>FER 1.00 |
| 4-QAM | `Pilot_only` +10 dB | 1.9e-03<br>FER 0.70 | 5.3e-03<br>FER 0.67 | 1.4e-03<br>FER 0.71 | 5.0e-01<br>FER 1.00 |
| 4-QAM | 估到的 CFO | +6.54 kHz | +16.52 kHz | +26.49 kHz | -25.98 kHz |
| 16-QAM | Clean | 1.2e-04<br>FER 0.58 | 3.5e-04<br>FER 0.75 | 5.1e-05<br>FER 0.17 | 5.0e-01<br>FER 1.00 |
| 16-QAM | `Pilot_only` +10 dB | 4.1e-02<br>FER 1.00 | 4.3e-02<br>FER 1.00 | 4.4e-02<br>FER 1.00 | 5.0e-01<br>FER 1.00 |
| 16-QAM | 估到的 CFO | +6.55 kHz | +16.54 kHz | +26.50 kHz | -25.98 kHz |

Clean controls（前／後各一組）：4-QAM：MER 23.7–24.0 dB（差 0.28 dB ✅）、sync 1.00／1.00、BER 1.0e-06／0；16-QAM：MER 23.7–24.0 dB（差 0.29 dB ✅）、sync 1.00／1.00、BER 2.1e-04／3.6e-05。資料：[`cfo_pilot_summary.csv`](ofdm_interf/results/cfo_pilot_4vs16/cfo_pilot_summary.csv)
<!-- END gen:rf_cfo_pilot -->

- **重點**：
  1. **Pilot 相位追蹤是必要的**：Clean 下有追蹤時，4-QAM 到 400 Hz 都是 0 錯誤；關掉追蹤後，30 Hz 起 BER 就有 0.35–0.56。
  2. **CFO 越大，`Pilot_only` 越傷**：4-QAM `Pilot_only` +10 dB 的 BER 從 0–30 Hz 的 1.5e-3 升到 150 Hz 的 7.1e-3、400 Hz 的 8.5e-3（約 5.6 倍）。+5 dB 時不論 f_res 都約 8–10%，已經飽和。
  3. **16-QAM 更脆弱**：同樣 +10 dB，16-QAM 的 BER 為 3.6e-2–4.8e-2，是 4-QAM 的約 6–29 倍，FER 全部 1.00；16-QAM 星座點之間能容許的相位誤差比 4-QAM 小。
  4. **真實 LO 偏移到 25 kHz 都能正常補償**：估到的 CFO 比設定值多約 1.5 kHz，是兩台 USRP 本身的頻率差（clean controls 也是約 1.5 kHz）。**35 kHz 時估計值變成約 −26 kHz，BER 0.5**：STS 週期是 16 samples，粗 CFO 估計只能分辨 ±fs/32 = ±31.25 kHz，實際偏移約 36.5 kHz 已超出範圍。

資料：<!-- BEGIN gen:csv:cfo_pilot_4vs16 -->
[`capture_checksums_cfo_pilot_20261226.csv`](ofdm_interf/results/cfo_pilot_4vs16/capture_checksums_cfo_pilot_20261226.csv)、[`cfo_pilot_summary.csv`](ofdm_interf/results/cfo_pilot_4vs16/cfo_pilot_summary.csv)
<!-- END gen:csv:cfo_pilot_4vs16 -->

<!-- BEGIN gen:figs:cfo_pilot_4vs16/figures -->
<details><summary>3 張圖：<code>results/cfo_pilot_4vs16/figures/</code></summary>

**01_OTA_ResidualCFO_Pilot_4vs16_BER.png**

![01_OTA_ResidualCFO_Pilot_4vs16_BER.png](ofdm_interf/results/cfo_pilot_4vs16/figures/01_OTA_ResidualCFO_Pilot_4vs16_BER.png)

**02_OTA_RF_LO_CFO_Sweep_0to35kHz.png**

![02_OTA_RF_LO_CFO_Sweep_0to35kHz.png](ofdm_interf/results/cfo_pilot_4vs16/figures/02_OTA_RF_LO_CFO_Sweep_0to35kHz.png)

**03_OTA_Anatomy_Constellation_and_CPE_150Hz.png**

![03_OTA_Anatomy_Constellation_and_CPE_150Hz.png](ofdm_interf/results/cfo_pilot_4vs16/figures/03_OTA_Anatomy_Constellation_and_CPE_150Hz.png)

</details>
<!-- END gen:figs:cfo_pilot_4vs16/figures -->

<!-- BEGIN gen:figs:cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10 -->
<details><summary>5 張圖：<code>results/cfo_pilot_4vs16/figures/track1_4panel_4qam_sir+10/</code></summary>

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
<details><summary>5 張圖：<code>results/cfo_pilot_4vs16/figures/track1_4panel_16qam_sir+10/</code></summary>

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

### 4.11 `pilot_count_1to4`：被干擾的 Pilot 數量 K = 1–4 與盲 pilot 防禦（RF，Ethan，12/26）

- **目的**：`Pilot_only` 不一定要打全部 4 根 pilot。這個實驗看打 1–4 根時傷害多大，以及接收端能不能靠「找出被打的 pilot、不要用它」來防禦。
- **設定**：`run_61` 擷取、`run_61b` 評估；f_res 固定 150 Hz，4-QAM 與 16-QAM 背靠背，共 20 場（每場 100 frames）。K = 1 打 −7、K = 2 打 ±7、K = 3 打 −21／±7、K = 4 全打。
  - **總干擾功率固定**：整張 frame SIR 固定 +10 dB，K 越小，每根 pilot 被打得越重。
  - **每根 pilot 干擾功率固定**：以 K = 4、SIR +8 dB 為基準，K 越小總干擾功率越小。
- **接收機**（同一批 IQ 離線解調）：
  - 標準 CPE：4 根 pilot 直接加總估相位（Lab 5 原本的做法）。
  - Trim-1 CPE：每個 symbol 丟掉最偏離的 1 根 pilot。
  - Blind MRC：依每根 pilot 的振幅變異與兩次 LTS 估計的一致性加權，明顯異常的 pilot 權重設為 0；不需要事先知道哪根被打。
  - 關閉相位追蹤：確認 150 Hz 下一定要靠 pilot（BER 約 0.4–0.5，見 CSV 的 `ber_off`）。
- **結果**（`practical` BER／FER）：

<!-- BEGIN gen:rf_pilot_count -->
| 功率分配 | 調變 | 接收機（同一批 IQ） | K = 1 | K = 2 | K = 3 | K = 4 |
|---|---|---|---|---|---|---|
| 總干擾功率固定（SIR +10 dB） | 4-QAM | 標準 CPE | 1.9e-02<br>FER 0.90 | 1.1e-02<br>FER 0.83 | 3.2e-03<br>FER 0.79 | 3.9e-03<br>FER 0.77 |
| 總干擾功率固定（SIR +10 dB） | 4-QAM | Trim-1 CPE | 8.2e-05<br>FER 0.50 | 1.8e-04<br>FER 0.43 | 2.7e-03<br>FER 0.91 | 5.9e-03<br>FER 0.98 |
| 總干擾功率固定（SIR +10 dB） | 4-QAM | Blind MRC | 8.2e-05<br>FER 0.51 | 1.0e-06<br>FER 0.01 | 2.1e-06<br>FER 0.02 | 1.9e-03<br>FER 0.85 |
| 總干擾功率固定（SIR +10 dB） | 16-QAM | 標準 CPE | 5.3e-02<br>FER 1.00 | 4.8e-02<br>FER 1.00 | 4.2e-02<br>FER 1.00 | 5.7e-02<br>FER 1.00 |
| 總干擾功率固定（SIR +10 dB） | 16-QAM | Trim-1 CPE | 3.3e-03<br>FER 1.00 | 1.4e-02<br>FER 1.00 | 4.2e-02<br>FER 1.00 | 7.4e-02<br>FER 1.00 |
| 總干擾功率固定（SIR +10 dB） | 16-QAM | Blind MRC | 3.3e-03<br>FER 1.00 | 3.2e-03<br>FER 1.00 | 2.2e-03<br>FER 1.00 | 5.8e-02<br>FER 1.00 |
| 每根 pilot 干擾功率固定 | 4-QAM | 標準 CPE | 4.3e-03<br>FER 0.20 | 3.5e-03<br>FER 0.46 | 4.7e-03<br>FER 0.93 | 1.7e-02<br>FER 0.99 |
| 每根 pilot 干擾功率固定 | 4-QAM | Trim-1 CPE | 0<br>FER 0.00 | 4.2e-04<br>FER 0.13 | 5.9e-03<br>FER 0.96 | 2.6e-02<br>FER 1.00 |
| 每根 pilot 干擾功率固定 | 4-QAM | Blind MRC | 0<br>FER 0.00 | 4.0e-04<br>FER 0.01 | 3.1e-06<br>FER 0.03 | 1.7e-02<br>FER 1.00 |
| 每根 pilot 干擾功率固定 | 16-QAM | 標準 CPE | 1.5e-02<br>FER 1.00 | 3.6e-02<br>FER 1.00 | 7.1e-02<br>FER 1.00 | 7.8e-02<br>FER 1.00 |
| 每根 pilot 干擾功率固定 | 16-QAM | Trim-1 CPE | 8.7e-04<br>FER 1.00 | 8.7e-03<br>FER 1.00 | 5.4e-02<br>FER 1.00 | 9.5e-02<br>FER 1.00 |
| 每根 pilot 干擾功率固定 | 16-QAM | Blind MRC | 8.5e-04<br>FER 1.00 | 1.7e-03<br>FER 1.00 | 8.2e-03<br>FER 1.00 | 7.5e-02<br>FER 1.00 |

「每根 pilot 干擾功率固定」各 K 的整張 frame SIR：K=1 +14.02 dB、K=2 +11.01 dB、K=3 +9.25 dB、K=4 +8.00 dB。全部 f_res = 150 Hz，每格 100 frames。

Clean controls（前／後各一組）：4-QAM：MER 16.1–23.6 dB（差 7.52 dB ⚠️）、sync 1.00／0.99、BER 4.2e-06／5.0e-03；16-QAM：MER 22.8–23.3 dB（差 0.56 dB ✅）、sync 1.00／1.00、BER 2.3e-04／3.4e-05。資料：[`pilot_count_summary.csv`](ofdm_interf/results/pilot_count_1to4/pilot_count_summary.csv)
<!-- END gen:rf_pilot_count -->

- **重點**：
  1. **只要還有乾淨的 pilot，Blind MRC 就能大幅降低錯誤**：4-QAM 總功率固定時，K = 1／2／3 的 BER 從標準 CPE 的 1.9e-2／1.1e-2／3.2e-3 降到 8.2e-5／1.0e-6／2.1e-6；每根固定時 K = 1 為 0 錯誤。16-QAM 在 K = 1–3 的 BER 降低約 9–21 倍（FER 仍為 1.00；16-QAM 乾淨時 FER 就約 0.1–0.2）。
  2. **K = 4（全部 pilot 被打）時，挑 pilot 的方法沒有用**：三種接收機的 BER 差不多（4-QAM 約 2e-3–3e-2、16-QAM 約 6e-2–1e-1）。
  3. **總功率固定時，集中打少數 pilot 對標準 CPE 比較傷**：4-QAM K = 1、2 的 BER（1.9e-2、1.1e-2）高於 K = 3、4（3.2e-3、3.9e-3）。K = 1 那場剛好在下面注意事項提到的時段，倍數請保守看；16-QAM 沒有這個趨勢。
  4. **Trim-1 只在 K = 1、2 有效**；K ≥ 3 時和標準 CPE 差不多或更差。
- ⚠️ **注意**：4-QAM 最後一場 clean control（13:02）的 MER 為 16.1 dB，比開始時的 23.6 dB 低 7.5 dB，所以 4-QAM 的前後一致性檢查沒過。不過這組 control 的 100 個 frame 只有 2 個出錯（sync 0.99、FER 0.02），錯誤都集中在這 2 個 frame；MER 是每個 frame 的平均，被這幾個 frame 拉低，比較像短暫的干擾，而不是整場連線變差。原因未確認；同一天下午的頻段掃描發現 905 MHz 常有外部訊號，可能有關。資料本身可用：只有 4-QAM 總功率固定 K = 1（13:02，最接近這組 control）要小心看，其他場次與 16-QAM 不受影響。

資料：<!-- BEGIN gen:csv:pilot_count_1to4 -->
[`capture_checksums_pilot_count_20261226.csv`](ofdm_interf/results/pilot_count_1to4/capture_checksums_pilot_count_20261226.csv)、[`pilot_count_summary.csv`](ofdm_interf/results/pilot_count_1to4/pilot_count_summary.csv)
<!-- END gen:csv:pilot_count_1to4 -->

<!-- BEGIN gen:figs:pilot_count_1to4/figures -->
<details><summary>3 張圖：<code>results/pilot_count_1to4/figures/</code></summary>

**01_OTA_PilotCount_EqualTotalPower_4vs16.png**

![01_OTA_PilotCount_EqualTotalPower_4vs16.png](ofdm_interf/results/pilot_count_1to4/figures/01_OTA_PilotCount_EqualTotalPower_4vs16.png)

**02_OTA_PilotCount_EqualPerPilot_4vs16.png**

![02_OTA_PilotCount_EqualPerPilot_4vs16.png](ofdm_interf/results/pilot_count_1to4/figures/02_OTA_PilotCount_EqualPerPilot_4vs16.png)

**03_OTA_PilotCount_Anatomy_16QAM.png**

![03_OTA_PilotCount_Anatomy_16QAM.png](ofdm_interf/results/pilot_count_1to4/figures/03_OTA_PilotCount_Anatomy_16QAM.png)

</details>
<!-- END gen:figs:pilot_count_1to4/figures -->

### 4.12 `live_demo_5acts`：5 分鐘 Live Demo（RF，Ethan 12/26；頻段掃描與修正 liftleaf 12/26）

- **程式**：`ofdm_interf/Demo_G4_5Acts_Live.mlx`（介面）與 `scripts/demo_g4_5acts_eval.m`（實作），可選 LIVE USRP、REPLAY（真實 2920 乾淨 IQ）或 SIM。傳送一張 96×100 的「G4 / OFDM」圖（9,600 bits＝1 個 4-QAM frame）。
- **五段內容**：(1) Clean 與 9 種干擾的 STFT；(2) Clean vs `STS_only` vs `LTS_only`（in-burst −8 dB）；(3) K = 4 `Pilot_only` @ 150 Hz（+4 dB，可切換 Blind MRC）；(4) `BJ`／`PBJ_half`／`PBJ_narrow` 等總功率（+4 dB）；(5) Classical OFDM vs Stride-12 OFDM-IM（`PBJ_narrow` +9 dB，5 frames 平均）。
- **頻段掃描**（`acq/scan_channels.m`）：Setup 時先只接收、不發射，掃 905／910／915／920–924 MHz，選最安靜的頻率。12/26 下午 6 次掃描中，905 MHz 有 5 次被外部訊號佔用（雜訊峰值常比我們自己的訊號還大），915 MHz 每次都最乾淨。
- **Demo 2 時間修正**：實測 USRP-2901 的 TX2 比 TX1 晚 44–103 個 sample 開始，原本 `STS_only` 的干擾會落到 LTS 上、讓 frame 同步失敗；現在 preamble 干擾提早 60 samples 送出。
- **12/26 實測**（915 MHz，liftleaf 電腦，共 4 次完整執行）：

| 項目 | 結果 |
|---|---|
| Setup（掃描、開啟 USRP、暖機；在 5 分鐘計時前做） | 23–36 s |
| Demo 1–5 的 MATLAB 執行時間 | 16–40 s，5 分鐘內約剩 4.5 分鐘講解 |
| Demo 2：Clean 與 `STS_only` 0 錯誤、`LTS_only` 同步失敗 | 修正後 9／9 次正確；`LTS_only` 的錯誤率每次差很多（1.3%–36%） |
| Demo 5：OFDM-IM 的錯誤比 Classical 少 | 4／4 次，1.4–2.5 倍 |
| 改用備援資料（畫面出現 `[LIVE Backup]`） | Demo 1 的 40 次擷取中 1 次（`Pulse`） |

下面 6 張圖是 Ethan 12/26 在 915 MHz 的實測（在頻段掃描與 Demo 2 修正之前）。

<!-- BEGIN gen:figs:live_demo_5acts -->
<details><summary>6 張圖：<code>results/live_demo_5acts/</code></summary>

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

## 5. 原始擷取資料（`ofdm_interf/data/`）

每個實驗的 `.mat` 擷取檔放在 `data/<實驗>/`，不進 Git（單檔約 20 MB、無法壓縮，全部約 1.8 GB）；Git 只保存 `MANIFEST.csv`（檔名、干擾、SIR、SHA-256）與 session log。

<!-- BEGIN gen:data -->
| 資料夾 | 擷取檔清單 | session log |
|---|---|---|
| `data/all_jammers_16qam/` | [`MANIFEST.csv`](ofdm_interf/data/all_jammers_16qam/MANIFEST.csv)：12 檔，253 MB，SHA-256 與記錄相符 0/12 | [`session_log_20261213_153453.csv`](ofdm_interf/data/all_jammers_16qam/session_log_20261213_153453.csv)<br>[`session_log_20261213_155323.csv`](ofdm_interf/data/all_jammers_16qam/session_log_20261213_155323.csv)<br>[`session_log_AJ_20261222_114555.csv`](ofdm_interf/data/all_jammers_16qam/session_log_AJ_20261222_114555.csv)<br>[`session_log_AJ_20261222_120538.csv`](ofdm_interf/data/all_jammers_16qam/session_log_AJ_20261222_120538.csv)<br>[`session_log_AJ_20261222_143649.csv`](ofdm_interf/data/all_jammers_16qam/session_log_AJ_20261222_143649.csv)<br>[`session_log_PBJ_half_20261222_113432.csv`](ofdm_interf/data/all_jammers_16qam/session_log_PBJ_half_20261222_113432.csv)<br>[`session_log_PBJ_half_20261222_143548.csv`](ofdm_interf/data/all_jammers_16qam/session_log_PBJ_half_20261222_143548.csv)<br>[`session_log_Random_20261222_120227.csv`](ofdm_interf/data/all_jammers_16qam/session_log_Random_20261222_120227.csv)<br>[`session_log_aborted_20261213_152925.csv`](ofdm_interf/data/all_jammers_16qam/session_log_aborted_20261213_152925.csv) |
| `data/cfo_pilot_4vs16/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_cfo_pilot_20261226_121247.csv`](ofdm_interf/data/cfo_pilot_4vs16/session_log_cfo_pilot_20261226_121247.csv) |
| `data/clean/` | [`MANIFEST.csv`](ofdm_interf/data/clean/MANIFEST.csv)：7 檔，150 MB，SHA-256 與記錄相符 4/7 | — |
| `data/ofdm_im_4qam/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_ofdm_im_20261222_151702.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_151702.csv)<br>[`session_log_ofdm_im_20261222_163906.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_163906.csv)<br>[`session_log_ofdm_im_20261222_165629.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_165629.csv)<br>[`session_log_ofdm_im_20261222_170525.csv`](ofdm_interf/data/ofdm_im_4qam/session_log_ofdm_im_20261222_170525.csv) |
| `data/pbj_narrow_rerun_4qam/` | [`MANIFEST.csv`](ofdm_interf/data/pbj_narrow_rerun_4qam/MANIFEST.csv)：4 檔，80 MB，SHA-256 與記錄相符 4/4 | — |
| `data/pilot_count_1to4/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_pilot_count_20261226_130300.csv`](ofdm_interf/data/pilot_count_1to4/session_log_pilot_count_20261226_130300.csv) |
| `data/pulse_4qam/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_20261213_141548.csv`](ofdm_interf/data/pulse_4qam/session_log_20261213_141548.csv) |
| `data/pulse_duty_4qam/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_pulseduty_20261222_150317.csv`](ofdm_interf/data/pulse_duty_4qam/session_log_pulseduty_20261222_150317.csv) |
| `data/sweep_aj_random_4qam/` | [`MANIFEST.csv`](ofdm_interf/data/sweep_aj_random_4qam/MANIFEST.csv)：25 檔，498 MB，SHA-256 與記錄相符 25/25 | [`session_log_20261212_201400.csv`](ofdm_interf/data/sweep_aj_random_4qam/session_log_20261212_201400.csv) |
| `data/sweep_speed_4qam/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_sweepspeed_20261222_174226.csv`](ofdm_interf/data/sweep_speed_4qam/session_log_sweepspeed_20261222_174226.csv) |
| `data/targeted_4qam/` | 尚無 MANIFEST（擷取檔在其他電腦，尚未執行 `capture_manifest.py`） | [`session_log_targeted_20261222_145703.csv`](ofdm_interf/data/targeted_4qam/session_log_targeted_20261222_145703.csv)<br>[`session_log_targeted_20261222_161353.csv`](ofdm_interf/data/targeted_4qam/session_log_targeted_20261222_161353.csv)<br>[`session_log_targeted_20261222_165235.csv`](ofdm_interf/data/targeted_4qam/session_log_targeted_20261222_165235.csv) |
<!-- END gen:data -->

- liftleaf 電腦上的 33 個擷取檔已整理並核對 SHA-256；stc 與 Ethan 電腦上的擷取檔需各自執行一次 `python3 ofdm_interf/tools/capture_manifest.py`（先 dry run，再 `--apply`）。
- 12/12 下午 `BJ`／`PBJ` 的擷取檔當時沒有記錄 SHA-256。
- 原始 IQ 的共用封存位置尚未決定（見第 6 節）。

---

## 6. 注意事項與尚缺的實驗

- **RF 實驗現況**：全部 7 大實驗主軸（含 16-QAM 七種、Targeted/Spoofing、Pulse Duty Sweep、Sweep Speed 相變、交錯式 OFDM-IM OTA）均已完成實機驗證；唯一可選補測為 4-QAM `BJ`／`PBJ` 全 SIR 同場無漂移曲線（12/12 下午 ⚠️ 的關鍵點已由晚間重測與 `run_35`/`37`/`53` 覆蓋）。16-QAM 七種干擾分兩天錄製，跨日期比較請看 3.3 的注意事項。12/26 再補上殘留 CFO + `Pilot_only`（48 場，4.10）、Pilot 數量（20 場，4.11）與 Live Demo（4.12）。
- **RF 的 SIR 是 nominal**：接收端實際 SIR 較高，且每次架設不同（2.4、3.4）；比較 RF 與 SIM／REC 時請用估計的接收 SIR，或只比較同一場次內的相對結果。
- **Pilot 數量實驗的 4-QAM 前後對照不一致**：最後一場 4-QAM clean control 的 MER 低了 7.5 dB（100 個 frame 只有 2 個出錯），只影響最接近的 4-QAM 總功率固定 K = 1（見 4.11）。
- **905 MHz 常有外部訊號**：12/12、12/13 與 12/26 都遇過（大量 `no_trigger` 或 control 變差）。之後的 RF 量測建議先用 `acq/scan_channels.m` 只接收掃描一次，必要時改用 915 MHz（Live Demo 已這樣做）。
- **原始 IQ 的封存位置尚未決定**：擷取檔約 1.8 GB、無法壓縮，不進 Git。建議每個實驗一個 tar 檔（單檔小於 2 GiB），放共用硬碟／雲端或 GitHub Release，再把位置填入 `MANIFEST.csv` 的 `archive` 欄；stc 與 Ethan 電腦上的擷取檔還需各自執行一次 `capture_manifest.py`（見第 5 節）。
- **OFDM-IM 可延伸的方向**：(1) 提高速率對齊 16-QAM（4 bps/subcarrier）；(2) 比較 Joint ML 與 LLR 偵測器的複雜度與 BER；(3) 在步長 12 交錯之外加通道編碼（卷積碼／LDPC），降低低 SIR 時的索引錯誤擴散。
- **未調查的異常**：4-QAM clean 19:53 與 `AJ` 25 dB 各有 1 個 frame 大量錯誤；12/12 晚間 REC `PBJ_half` 0 dB 的 MER 為 −30 dB（下午 −9.1 dB，BER 相同）；`Sweep`／`Random` 10 dB 的接收 SIR 偏移估計偏高。
- **可重現性**：已提交的 `sim_bjpbj.csv` 與 `sim_sweep_aj_random.csv` 是在沒有 `rf_baseline.mat` 時產生的（SNR 30 dB／CFO 0）；`rf_baseline.mat` 存在時重跑會改用實測 SNR／CFO。程式面的其他待辦見 README.md。

---

## 7. 理論推導與實測對照（報告重點）

以下五個主題都有「理論推導 → SIM／REC 驗證 → RF 實測」三層對照；數字出自上面各節的 CSV。

### 7.1 能量集中的凸性效應（`BJ` vs `PBJ`／`Pulse`）

- **推導**：固定整張 frame 的平均 SIR（$\overline{\text{SIR}} = P_S/P_J$）與雜訊 $\sigma_w^2$。若干擾只佔比例 $\alpha$ 的資源（頻域 $\alpha = \rho$，時域 $\alpha = d$），被打到的資源 SINR 為 $\gamma_{\text{hit}} = P_S / (\sigma_w^2 + P_J/\alpha)$，平均 BER 為
  $$\overline{P}_b(\alpha) = \alpha\, f(\gamma_{\text{hit}}) + (1-\alpha)\, f(\text{SNR}_0)$$
  $f(\gamma) \propto Q(\sqrt{c_M \gamma})$（4-QAM $c_4 = 1$，16-QAM $c_{16} = 1/5$）在高 SINR 區是凸函數、在低 SINR 區趨近 1/2。因此：
  1. **低 SIR**：被打到的部分已經飽和，$\overline{P}_b \le 0.5\,\alpha$，所以 `PBJ`／`Pulse` 比 `BJ` 好。
  2. **中高 SIR**：`BJ` 下每個符元都已越過瀑布區；集中後局部 SINR 只剩 $\alpha \cdot \overline{\text{SIR}}$，所以 `PBJ`／`Pulse` 比 `BJ` 差，兩者有交叉點。
  3. **16-QAM** 的最小距離平方是 4-QAM 的 1/5（−6.99 dB），交叉點應往高 SIR 移約 7 dB。
  4. **`AJ`**（ρ = 0.5、頻帶內 1:2 分配功率）與 **`PBJ_half`**（ρ = 0.5、均勻）覆蓋率相同，BER 應幾乎相同。
- **實測**：
  - **交叉點**：4-QAM SIM／REC 的 `BJ` 與 `PBJ_narrow`（ρ = 7/48）約在 6 dB 交叉，16-QAM 約在 13.5 dB（移動約 7.5 dB）。16-QAM RF：nominal +5 dB 時 `BJ` 6.8e-2 高於 `PBJ_narrow` 4.1e-2；+10／+15／+20 dB 時反過來，`PBJ_narrow` 是 `BJ` 的 2.7／20.6／9.2 倍（3.3）。
  - **等平均功率的 Pulse duty**（RF，frame 平均 +10 dB，4.5）：duty 100% → 50% → 25% → 10% → 5% 時 BER 為 1.9e-4 → 1.5e-3 → 3.7e-3 → 7.5e-3 → 8.5e-3。總能量相同，集中到 5% 時間後 BER 約大 46 倍。
  - **`AJ` vs `PBJ_half`**：4-QAM 與 16-QAM 的 SIM、REC、RF 都幾乎重合（16-QAM RF +10／+15 dB：`AJ` 5.7e-2／1.3e-2，`PBJ_half` 5.7e-2／1.4e-2），與 Kaplan（2020）一致。

### 7.2 掃頻速率跨過 FFT 視窗（$T_u = 64\ \mu\text{s}$）的相變

- **推導**：每個 OFDM symbol 用長度 $T_u = N_{\text{FFT}}/f_s = 64\ \mu\text{s}$ 的視窗做 FFT。瞬時頻寬 $B_0 = 100$ kHz 的掃頻干擾在週期 $T_{\text{sw}}$ 內掃過 $B_{\text{ofdm}} = 812.5$ kHz，在一個視窗內的有效頻寬約為
  $$B_{\text{eff}}(T_{\text{sw}}) \approx \min\!\left(B_{\text{ofdm}},\ B_0 + B_{\text{ofdm}}\,\frac{T_u}{T_{\text{sw}}}\right)$$
  慢掃（$T_{\text{sw}} \gg T_u$）在每個 symbol 內等同窄頻 `PBJ_narrow`；快掃（$T_{\text{sw}} \le T_u$）把能量攤到全部子載波，等同 `BJ`。配合 7.1：掃得越快，**低 SIR 時 BER 變差、中高 SIR 時 BER 變好**。
- **實測**（`sweep_speed_sim_rec_rf.csv`，4.4）：

| 條件 | 20000 µs | 1000 µs | 250 µs | 100 µs | 50 µs | 20 µs | 慢 → 快 |
|---|---:|---:|---:|---:|---:|---:|---|
| SIM 0 dB（genie BER） | 0.126 | 0.158 | 0.229 | 0.257 | 0.277 | 0.254 | 變差約 2.2 倍（接近 `BJ` 的 0.258） |
| REC 0 dB（genie BER） | 0.136 | 0.148 | 0.231 | 0.267 | 0.275 | 0.258 | 變差約 2.0 倍 |
| SIM +15 dB（genie BER） | 3.2e-3 | 2.5e-3 | 7.0e-4 | 4.8e-5 | 3.0e-5 | 9.1e-6 | 改善約 350 倍 |
| REC +15 dB（genie BER） | 3.6e-3 | 2.9e-3 | 8.5e-4 | 9.0e-5 | 3.4e-5 | 1.7e-5 | 改善約 210 倍 |
| RF nominal +5 dB（`practical` BER） | 2.0e-2 | 1.7e-2 | 1.1e-2 | 5.2e-3 | 3.5e-3 | 3.4e-3 | 改善約 5.8 倍 |
| RF nominal +10 dB（`practical` BER／FER） | 1.9e-3／1.00 | 1.9e-3／1.00 | 3.6e-4／0.96 | 3.4e-5／0.24 | 2.8e-4／0.21 | 4.4e-5／0.05 | BER 約 44 倍、FER 約 20 倍 |

### 7.3 協定感知的不對稱弱點（STS vs LTS vs Pilot）

- **推導**：一個 frame 有 8,320 samples（STS 160 + LTS 160 + 100 個 symbol 共 8,000）。
  1. **STS 粗同步很耐打**：自相關在 $L = 128$ 的視窗上累加，對不相關的寬頻干擾有約 $10\log_{10}128 \approx 21$ dB 的處理增益。
  2. **LTS 是單點弱點**：通道估計只平均 2 個 symbol（約 3 dB 增益），$\hat H(k) = H(k) + \frac{J_1(k) + J_2(k)}{2X(k)}$，而且這個誤差會用來等化後面全部 100 個 symbol。只打 160/8320 = 1.92% 的時間（能量少 17.2 dB）就能毀掉整個 frame。
  3. **Pilot 相位追蹤**：每個 symbol 用 4 根 pilot 估共同相位 $\hat\phi_m = \arg\sum_p Y_m(p)\,P(p)^* / \hat H(p)$。`Pilot_only` 把全部功率放在 4 根 pilot（每根是 `BJ` 的 52/4 = 13 倍，+11.1 dB），相位誤差會讓 48 根完全沒被打的 data 子載波一起旋轉。
- **實測**（`rf_targeted.csv`，4.6）：
  - nominal 0／+5 dB：`STS_only` 的 sync 為 0.97／0.97、BER 0；`LTS_only` 的 sync 只有 0.01／0.11，接近全時段 `BJ_all` 的 0.00／0.07，而能量只有它的 1/52。
  - +5 dB：`Pilot_only` 的 BER 2.0e-1，是 `PBJ_data_only`（3.7e-2）的約 5 倍、`Payload_only`（6.1e-3）的約 32 倍。+10 dB 時 `BJ_all` 已經 0 錯誤，`Pilot_only` 仍有 3.1e-2。`05_4Panel_Anatomy_Pilot_only.png` 的星座圖可以看到點沿圓周旋轉。
  - 12/26 的延伸實驗：殘留 CFO 越大，`Pilot_only` 越傷（4.10）；只打部分 pilot 時，Blind MRC 可以大幅降低錯誤，4 根全打時救不回來（4.11）。

### 7.4 偽裝波形：`Spoof_STS` 的梳狀干擾

- **推導**：STS 在 64-FFT 只用 4 的倍數子載波 $\{\pm4, \pm8, \pm12, \pm16, \pm20, \pm24\}$（12 根），全部是 data 子載波、避開 4 根 pilot。重複送 STS 時，時域上的假週期性讓同步器照常觸發；頻域上全部干擾功率集中在這 12 根，每根是 `BJ` 的 52/12 = 4.33 倍（+6.4 dB）。
- **實測**（`rf_targeted.csv`，4.6）：`Spoof_STS` 在 0–25 dB 的 sync 全部是 1.00（不會被 gate 擋掉）。+10 dB 時 `BJ_all` 與 `Preamble_all` 都是 0 錯誤，`Spoof_STS` 卻有 BER 1.5e-2、MER 7.7 dB。`08_4Panel_Anatomy_Spoof_STS.png` 的每子載波 BER 只在這 12 根出現尖峰，其餘 36 根 data 子載波為 0。

### 7.5 子載波交錯：對 Classical OFDM 沒有幫助，對 OFDM-IM 有

- **推導**：
  1. **Classical OFDM（沒有通道編碼）**：每個子載波獨立判決，任何子載波排列都不改變平均 BER，只改變錯誤在圖上的位置。
  2. **OFDM-IM (n, k) = (4, 3) 4-QAM**：每組 4 根啟用 3 根，傳 $\lfloor\log_2\binom{4}{3}\rfloor + 3 \cdot 2 = 8$ bits，與 4-QAM 的 4 × 2 = 8 bits 相同（9,600 bits/frame）；啟用的子載波振幅乘 $\sqrt{4/3}$，平均功率相同、單根多 1.25 dB。Joint ML 一次判一整組：連續分組時，7 根寬的 `PBJ_narrow` 會蓋住整組；步長 12 交錯（`im_perm`：$[b, b+12, b+24, b+36]$）讓寬度不超過 12 根的窄頻干擾每組最多打到 1 根，其餘 3 根幫忙判對。
  3. **限制**：干擾很強（低 SIR）時，一根被打到的子載波就足以讓索引判錯，一次錯好幾個 bit，這時 OFDM-IM 反而比 Classical 差（Kaplan 的 SJR 門檻）。
- **實測**：
  - **SIM**（`sim_ofdm_im_interleave.csv`，4.8）：`PBJ_narrow` +15 dB 時，Classical 5.3e-3；OFDM-IM 連續分組 7.6e-3，交錯後 3.2e-3（約 2.4 倍）。+20 dB 時 OFDM-IM 1.6e-5，Classical 1.0e-4（約 6.7 倍）。`12_Visual_Interleaving_Classical_vs_OFDMIM.png` 中 Classical 交錯前後的 BER 幾乎一樣。
  - **RF**（`rf_ofdm_im_vs_lab5.csv`，42 場，4.8）：`BJ` +10 dB 時 OFDM-IM 的 BER 9.0e-5、Classical 2.2e-4，FER 0.41 vs 0.81；`PBJ_narrow` +15 dB 時 5.2e-4 vs 1.4e-3；`Pulse` +5 dB 時 6.3e-6（FER 0.03）vs 8.0e-4（FER 1.00）。
  - **低 SIR 門檻也看得到**：`Pulse` −10 到 0 dB 與 `PBJ_narrow` +5 dB 時，OFDM-IM 的 BER 是 Classical 的約 1.3–1.4 倍。
  - **Live Demo** 的 Demo 5（`PBJ_narrow` +9 dB，5 frames 平均）：4 次中 OFDM-IM 都比較少錯，1.4–2.5 倍（4.12）。

### 7.6 理論模型與真實 USRP 通道的差異（Discussion 用）

1. **兩支天線的路徑差**：RF 表格的 SIR 是發射端的數位設定（nominal）。OFDM 與干擾經兩支天線傳到 2920，增益與擺位不同，接收端實際 SIR 會有固定偏移（同一場內是常數：12/12 晚間約 +4.2–4.8 dB、12/13 約 +6.7–7.4 dB、12/22 16-QAM 約 +2.4–4.4 dB；見 2.4、3.4）。改用接收端估計的 SIR 畫，RF 點就和 SIM／REC 曲線疊合。
2. **干擾只在 frame 期間發射**：SIM／REC 的干擾鋪滿整段搜尋窗，SIR ≤ 10 dB 時 `practical` 同步率歸零；RF 的干擾和 frame 一起送出，加上接收端 SIR 較高，nominal 5–10 dB 仍能同步。
3. **DAC 防削波 back-off**：只有 `Pulse` −10 dB（in-burst 干擾是訊號的 10 倍）會讓 `acq_txinject` 把兩個通道一起縮小（5.6 dB），訊號較接近雜訊底，但兩通道的相對 SIR 不變。
