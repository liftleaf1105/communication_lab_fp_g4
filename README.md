# Conventional OFDM 干擾環境接收可靠度 — 沿用 Lab 5 codebase

目標：在 USRP-2920 (TX) → USRP-2901 (RX)、fc = 905 MHz、fs = 1 MHz 的 Lab 5 鏈路上，量測 conventional OFDM 在不同干擾下的接收可靠度。以實體量測 + offline evaluation 為主；OFDM-IM / CSA 為 optional extension，**不預設任何替代波形會比較好**。

> 狀態：程式碼尚未在 MATLAB 或硬體上執行過。接收端與評估流程已用 Python/numpy 逐行鏡像驗證（`verify_py/`，結果見第 8 節）。第一次使用請先跑 `run_00_sim_selftest`。

---

## 1. 沿用了什麼、改了什麼

**完全保留（Lab 5 原演算法）**：frame 結構（100 zeros + STS 160 + LTS 160 + 100 × 80 data + 100 zeros，peak 0.7）、64-FFT / CP 16、48 data + 4 pilots、4/16-QAM、amplitude gate（4 × noise peak）、STS lag-16 coarse CFO + fs/16 模糊度搜尋、LTS two-peak matched filter timing、DC removal、coarse + fine CFO、LS channel estimate（兩個 LTS 平均）、ZF equalization、pilot CPE tracking、所有 Lab 5 check 門檻。

**只修了經驗證的問題**：

| 問題 | 為什麼是問題 | 修法 |
|---|---|---|
| `capture_frame_x` 在 sync / 品質檢查失敗時重傳直到成功 | 在干擾下等於只統計「幸運」的 frame（survivorship bias），BER/FER 會被低估 | 擷取與接收分開：硬體只對**硬體錯誤**（USRP exception、overflow、no data）重試；gate 沒開記為 `no_trigger`，計入 FER |
| Buffer 殘留上一個 frame 時 gate 會被舊樣本打開 | 解出來是上一個 frame 的 bit → BER ≈ 0.5，被誤算成鏈路錯誤 | 發射前先 flush 到連續 2 次讀取為空或低於 gate（清不乾淨記 `stale_buffer` 並重試）；offline 再檢查「對上一個 frame 的 BER < 0.1」者標記 `stale_frame`，算擷取錯誤 |
| 找「第一份 copy」時只用 LTS 相似度 | 接收端 DC offset 大於雜訊時，兩段純雜訊 lts_sim ≈ 1，會選到錯的位置（鏡像測試 20 個 capture 中丟掉 8 個 reference） | `rx_first_copy` 改用與已找到 frame 的去 DC 相關係數 > 0.9（修後 20/20 正確） |

---

## 2. 檔案結構

```
common/   ofdm_config (Lab 5 參數)  build_frame (原封不動)  make_tx_frame (seed 可重現)
acq/      硬體擷取：acq_init_radios  calibrate_gate  acq_capture_raw  acq_session  acq_txinject
rx/       offline 接收：rx_trigger  rx_sync  rx_sync_checks  rx_demod_frame  rx_first_copy  rx_process_record
channel/  ch_apply (SIM 通道)  intf_generate (干擾波形)  rec_inject (REC 注入)
eval/     eval_frame  eval_aggregate  eval_wilson  eval_results_table  eval_run_sim  eval_run_rec
          eval_process_rf  rec_build_refs  eval_make_grid  eval_plot_sweep
scripts/  run_00 … run_32、rf_interferer_tx
verify_py/ numpy 鏡像 + 測試（非 MATLAB 部分）
```

三層完全分開：`acq/` 只存原始 IQ（不解調）；`rx/` 只吃 IQ 檔；`eval/` 只算指標。同一份 `.mat` 可以重跑任意次、換任何 receiver 設定。

---

## 3. 執行順序（每一步都是下一步的前提）

| 步驟 | 腳本 | 類別 | 通過條件 |
|---|---|---|---|
| 0 | `run_00_sim_selftest` | SIM | loopback 0 error；AWGN BER 落在 [理論, 理論 −3 dB]；CFO ±30 kHz 估計誤差 < 100 Hz |
| 1 | `run_10_rf_acquire_clean` | RF | 每種 M 至少 2 個 session、不同時間 |
| 2 | `run_11_rf_baseline` | RF | 見第 6 節 baseline 標準 → **PASS 才繼續** |
| 3 | `run_20_rec_eval` | REC | 用 baseline PASS 的 capture |
| 4 | `run_21_sim_eval` | SIM | SNR / CFO 取自 baseline 實測值 |
| 5 | `run_30_rf_acquire_txinj` | RF | 前後各一個 clean control session |
| 6 | `run_31_rf_acquire_ota` + `rf_interferer_tx` | RF | 第三台 radio、助教監督下 |
| 7 | `run_32_rf_eval` | RF | control 前後 MER 差 ≤ 1 dB，否則結果標記不可信 |

---

## 4. 三種結果類別（絕不混在同一條曲線）

| 類別 | 來源 | 能回答什麼 | 不能回答什麼 |
|---|---|---|---|
| **SIM** | `ch_apply`：fading → CFO → 干擾 → phase noise → AWGN → IQ imbalance → DC | 理論趨勢、fading 等實驗室做不到的條件 | 真實硬體效應 |
| **REC** | 乾淨的硬體 capture + `rec_inject` 數位注入干擾 | 同一批真實 frame 在不同干擾下的**可重複**比較 | 干擾經過 RF chain 的效應（ADC、AGC、IQ imbalance） |
| **RF** | 實際發射：TX-injected 或獨立 OTA 干擾源 | 真實結果 | 精確的 SIR 控制（OTA 的 SIR 是估計值） |

每一列結果都帶 `category` 欄位；`eval_plot_sweep` 一次只畫一個 category + 一個 receiver mode。

---

## 5. Receiver modes（找出是哪一級壞掉）

| mode | 做法 | 用途 |
|---|---|---|
| `practical` | gate → sync → 解調（Lab 5 實際行為） | 真正的系統表現 |
| `full_search` | 忽略 gate，整段搜尋 | 若比 practical 好 → 問題在 **trigger** |
| `genie_timing` | 直接用真實起點（SIM/REC） | 若比 full_search 好 → 問題在 **sync**；剩下的才是 demod |

例：鏡像測試 AWGN SNR 10 dB，FER = practical 1.0 / full_search 1.0 / genie 1.0，但 trigger fail 20/20 vs 0/20 → 即使 demod 也失敗，trigger 已先失效。

---

## 6. 指標定義與 baseline 標準

| 指標 | 定義 |
|---|---|
| FER | 未解調（trigger/sync 失敗）**或** ≥ 1 bit error；分母 = 所有非硬體失敗的 frame |
| BER | 只算有解調的 frame，附 Wilson 95% CI（bit 不獨立，CI 偏窄，僅供參考） |
| per-subcarrier BER / EVM | 48 個 data subcarrier 各自統計 |
| EVM / MER | data-aided（已知 TX symbol），pilot tracking 後 |
| sync success | `sync_ok` 比例（peak ratio > 8、lts_sim > 0.9、在 buffer 內） |
| sync correct / false accept | SIM/REC 有真實起點：誤差在 [−8, +2] sample 內才算正確；3 份 copy 以 copy 間距取模 |
| integrity | quiet < 0.1、SNR > 1、CP 相似度；**只回報，不擋解調** |
| 硬體錯誤 | 每次 attempt 記錄 usrp_error / overflow / no_data / stale_buffer / no_trigger；hw_failed 與 stale_frame 不進 BER/FER |

**Baseline PASS 標準**（`run_11`）：硬體未回復失敗 = 0；stale_frame = 0；no_trigger ≤ 1%；sync ≥ 99%；integrity fail ≤ 1%；4-QAM BER 上界 < 1e-4；16-QAM BER < 1e-3；同 M 不同 session 的 MER 差 ≤ 1 dB。

---

## 7. 干擾模型（`intf_generate`）

`awgn`、`tone`（CW）、`narrowband`（頻帶限制雜訊）、`ofdm`（同 numerology、隨機對齊）、`pulsed`（duty / period）；時間重疊 `active` = all / preamble / payload / [a b]（參考 Elsas 2020 的 time-overlap 設計）。SIR = **burst 內**訊號功率 / 干擾功率；同時回報整個 frame 平均的 SIR。

預設參數：tone 在 subcarrier +3 與 +4 之間（48.875 kHz，不在 grid 上）；narrowband −100 kHz、60 kHz 寬；OFDM 干擾偏移 10 個 subcarrier；pulsed 10% duty、1 ms 週期。

---

## 8. 已完成的驗證（Python 鏡像，非 MATLAB 實跑）

| 測試 | 結果 |
|---|---|
| 無雜訊 loopback | 0 bit error，timing 全對；EVM floor ≈ 0.2%（見 9.1） |
| AWGN BER vs 理論 | 4-QAM、16-QAM 所有有效點都在 [理想 CSI 理論, 理論 −3 dB] 內；4-QAM 約 1.8 dB loss（= LS 估計的 10log10(1.5)） |
| CFO −30 … +30 kHz | 估計誤差 < 7 Hz，0 error |
| Trigger 靈敏度 | SNR 12 dB：practical 有 12/20 frame gate 沒開；14 dB 以上 0/20。full_search 在 12 dB 全部找到 |
| REC 流程 | 20 個模擬硬體 capture（3 copies、DC offset、從第 2 份 copy 觸發）全部正確找到第一份 copy，copy 間距取模正確 |
| 干擾 smoke test（SNR 30 dB，每點 10 frame，僅示意） | FER 降到 0 所需 SIR：OFDM / AWGN / pulsed ≈ 20 dB；tone、narrowband 要到 30 dB（tone 在 SIR 20 dB 時 BER 3.8e-3，集中在鄰近 subcarrier） |

---

## 9. 實作限制（報告中必須寫出）

1. **EVM floor ≈ 0.2%**：STS/LTS 以含 CP 的 160 sample 正規化，data 以整段 payload 正規化，LTS 通道估計有固定小增益誤差。不影響判決。
2. **Trigger 是最弱的一級**：gate = 4 × noise peak，需要約 13 dB SNR（或 SINR）。雜訊型干擾在 SIR < ~13 dB 時 practical 直接漏 frame；常開的 OTA 干擾會把 gate 推高（`calibrate_gate` 要在干擾開著時跑）。用 `full_search` 區分。
3. **Coarse CFO 可被 CW 拉走**：lag-16 自相關對週期 16 的訊號敏感；強 tone 時 sync 失敗（鏡像中 tone SIR 0 dB：full_search 位置對但 sync_ok 失敗）。
4. **DC removal 用 80 個 sample 平均**：低頻 tone 會被部分扣掉或殘留。
5. **Uncoded**：沒有 FEC。Coder & Ma（NIST）的模擬顯示 Turbo/LDPC 在白雜訊下增益大，但對 tone 與 pulse train 幾乎無效 —— 本研究的 uncoded 數字不能直接和 coded 系統比較。
6. **Receiver 簡化**：ZF、固定 pilot 極性、只追 CPE、每 frame 一次通道估計、無 IQ imbalance 補償。Kiayani et al. 2012 指出 TX/RX IQ imbalance + CFO + 頻率選擇通道需聯合估計，否則形成 error floor。
7. **16-QAM 的 LS 損失 > 1.8 dB**：通道估計誤差隨外圈點放大且整個 frame 固定，高 SNR 時比高斯近似差。
8. **REC 繞過 RF chain**：數位注入看不到 ADC 飽和、IQ imbalance、phase noise 對干擾的作用 —— 所以要有 RF 對照。
9. **TX-injected 干擾和訊號共用通道與 CFO**，且 TX 峰值超過 0.99 時整體 back-off（有記錄 `backoff_db`，會降低對 RX 雜訊的 SNR）。獨立干擾要用 OTA。
10. **Fading 只在 SIM**：實驗室鏈路短且近乎靜態；TDL delay 限制在 CP 內、每 frame 靜態。
11. **只在 1 MHz 驗證過**：10 MHz 在 Lab 5 每個 block 都 overflow（host throughput）。2920 的 Ethernet 有不穩記錄，已計入硬體錯誤。
12. **每 frame 峰值正規化**：16-QAM 每 frame 的平均 TX 功率略有不同。
13. **Timing 搜尋涵蓋整個 window**（Lab 5 原行為）：trigger 只決定 CFO 視窗；3 份 copy 任一份被選中都算正確。
14. **統計量**：100 frame/點時 BER 0 只代表 < 約 1/9600（4-QAM）；圖中 0 以空心點畫在下緣。

---

## 10. 安全與法規

只在指定的 905 MHz、最低可用功率、助教監督下發射；優先用 SMA 線 + 衰減器 + combiner（Tuset-Peiró et al. 2019、Elsas et al. 2020 都用有線 + 衰減器 + 屏蔽箱控制 SIR）。`rf_interferer_tx` 有 600 s 硬上限。不要用 2901 自己發干擾（TX/RX 同機耦合）。

---

## 11. 參考文獻

- A. Jacovic, K. J. Rey, C. Mainland, K. R. Dandekar, "Mitigating RF jamming attacks at the physical layer with machine learning," *IET Communications*, 17(1):12–28, 2023, doi:10.1049/cmu2.12461 — SDR/USRP 上的 OFDM jamming 實測；本研究的硬體干擾量測框架參考。
- J. Coder, Y. Ma, "On the Susceptibility of Coded OFDM to Interference: A Simulation Study," NIST, 2018 National Radio Science Meeting — tone 與 pulse train 對 coded OFDM 的影響（限制 5）。
- P. Tuset-Peiró et al., "Experimental Interference Robustness Evaluation of IEEE 802.15.4-2015 OQPSK-DSSS and SUN-OFDM Physical Layers," *Electronics*, 8(9):1045, 2019, doi:10.3390/electronics8091045 — 有線 + combiner + 衰減器、PDR vs SIR、1000 frame/點的量測方法。
- R. Elsas et al., "Intra-Network Interference Robustness: An Empirical Evaluation of IEEE 802.15.4-2015 SUN-OFDM," *Electronics*, 9(10):1691, 2020, doi:10.3390/electronics9101691 — SIR + 時間重疊比例的實驗設計（`active` 參數）。
- A. Kiayani, L. Anttila, Y. Zou, M. Valkama, "Advanced Receiver Design for Mitigating Multiple RF Impairments in OFDM Systems: Algorithms and RF Measurements," *J. Electrical and Computer Engineering*, 2012, 730537, doi:10.1155/2012/730537 — IQ imbalance + CFO 聯合補償（限制 6）。
- 程式碼參考（作為比較基準，未直接複製）：MATLAB OFDM transmitter/receiver 與 OFDM synchronization 範例、WLAN Toolbox "Recover and Analyze Packets"（packet detect → coarse/fine CFO → timing → LTF 通道估計 → pilot tracking 的標準流程，與本接收機一致）；github akshatmadrock/ofdm-transceiver-80211a、r3nk/WARPLab-OFDM（SDR 上的 802.11a-like OFDM）；NVlabs/sionna（可用於擴充 3GPP TDL/CDL 通道與 LDPC 的 SIM 對照）。
