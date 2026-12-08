%% [Part 1] System Parameters Setup
fc = 905e6;             % Carrier frequency = 905 MHz (Group 4)
fs = 10e6;              % OFDM sample rate = 10 MHz
N_fft = 64;             % FFT size
N_cp = 16;              % Cyclic prefix size
N_sym = N_fft + N_cp;   % Total OFDM symbol length (80 samples)
num_ofdm_sym = 5;       % Number of OFDM data symbols for Part 1
Ts = 1/fs;              % Sampling time (0.1 microseconds)

% Subcarrier indices assignment (802.11a/g)
data_idx = [-26:-22, -20:-8, -6:-1, 1:6, 8:20, 22:26] + N_fft/2 + 1; % 48 data tones
pilot_idx = [-21, -7, 7, 21] + N_fft/2 + 1;                          % 4 pilot tones
pilot_seq = [1, 1, 1, -1];                                           % BPSK pilot sequence

%% Question (1): Frame Generation (STS, LTS, Data)
% 1. Short Training Sequence (STS) Generation
S = zeros(64, 1);
S([-24 -20 -16 -12 -8 -4 4 8 12 16 20 24] + 33) = ...
    sqrt(13/6) * [1+1i, -1-1i, 1+1i, -1-1i, -1-1i, 1+1i, -1-1i, -1-1i, 1+1i, 1+1i, 1+1i, 1+1i];
sts_t = ifft(ifftshift(S));
sts_t = sts_t(1:16);
STS_time = repmat(sts_t, 10, 1); % 160 samples

% 2. Long Training Sequence (LTS) Generation
L = zeros(64, 1);
L([-26:-1 1:26] + 33) = [1, 1, -1, -1, 1, 1, -1, 1, -1, 1, 1, 1, 1, 1, 1, -1, -1, 1, 1, -1, 1, -1, 1, 1, 1, 1, ...
                         1, -1, -1, 1, 1, -1, 1, -1, 1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, -1, 1, -1, 1, 1, 1, 1];
lts_t = ifft(ifftshift(L));
LTS_time = [lts_t(end-31:end); lts_t; lts_t]; % CP(32) + LTS(64) + LTS(64) = 160 samples

% 3. OFDM Data Symbols Generation (4-QAM)
tx_bits = randi([0 1], 48 * num_ofdm_sym * 2, 1);
tx_symbols = qammod(tx_bits, 4, 'InputType', 'bit', 'UnitAveragePower', true);
tx_symbols_reshaped = reshape(tx_symbols, 48, num_ofdm_sym);

tx_waveform = zeros(num_ofdm_sym * N_sym, 1);
for k = 1:num_ofdm_sym
    X_f = zeros(64, 1);
    X_f(data_idx) = tx_symbols_reshaped(:, k);
    X_f(pilot_idx) = pilot_seq;
    x_t = ifft(ifftshift(X_f));
    x_t_cp = [x_t(end-N_cp+1:end); x_t]; % Add CP
    tx_waveform((k-1)*N_sym + 1 : k*N_sym) = x_t_cp;
end

% 4. Power Normalization (Ensure consistent average power across all sections)
STS_time = STS_time / sqrt(mean(abs(STS_time).^2));
LTS_time = LTS_time / sqrt(mean(abs(LTS_time).^2));
tx_waveform = tx_waveform / sqrt(mean(abs(tx_waveform).^2));

% 5. Frame Construction: 100 zeros + STS + LTS + Data + 100 zeros
zero_pad = zeros(100, 1);
tx_frame = [zero_pad; STS_time; LTS_time; tx_waveform; zero_pad];

% Scale peak amplitude to 0.7 to avoid USRP DAC clipping
tx_frame = tx_frame * (0.7 / max(abs(tx_frame)));

% 6. Plot Transmitted Frame in Time Domain (Microseconds)
t_tx_us = (0:length(tx_frame)-1) * Ts * 1e6;
figure('Name', 'Part 1(1): Transmitted Frame');
plot(t_tx_us, abs(tx_frame));
title('Transmitted Frame in Time Domain (Power Normalized)');
xlabel('Time (\mu s)'); ylabel('Magnitude');
grid on;
hold on;
xline(100 * Ts * 1e6, 'r--', 'STS Start', 'LineWidth', 1.5);
xline(260 * Ts * 1e6, 'g--', 'LTS Start', 'LineWidth', 1.5);
xline(420 * Ts * 1e6, 'k--', 'Data Start', 'LineWidth', 1.5);
hold off;

%% Question (2): Transmit and Receive the Frame
% Capture procedure (same as (11)):
%   amplitude gate to skip stale buffer samples -> two-peak LTS sync -> LTS/CP checks -> re-attempt until success
rx_l = 1e5;                                                            % Large Rx block so stale samples are drained in few reads
[radio_Tx, radio_Rx] = USRP_init(rx_l, fc);
cleanupObj = onCleanup(@() cellfun(@release, {radio_Tx, radio_Rx}));   % Release radios even if the script errors

[rx_signal_full, detected, start_idx_full, n_att] = capture_usrp_frame(...
    radio_Tx, radio_Rx, tx_frame, fc, STS_time, LTS_time, num_ofdm_sym, N_sym);

release(radio_Tx);
release(radio_Rx);
fprintf('Frame captured after %d attempt(s), frame start %d\n', n_att, start_idx_full);

% Crop: 100 samples before the frame + STS + LTS + data + 100 samples after
data_end_full = start_idx_full + 320 + num_ofdm_sym * N_sym - 1;
rx_signal = rx_signal_full(start_idx_full - 100 : data_end_full + 100);

% Frame-relative indices
start_idx = 101;
lts_start = start_idx + 160;
data_start = lts_start + 160;

% Plot Received Frame in Time Domain
t_rx_us = (0:length(rx_signal)-1) * Ts * 1e6;
figure('Name', 'Part 1(2): Received Frame');
plot(t_rx_us, abs(rx_signal));
title('Received Signal in Time Domain');
xlabel('Time (\mu s)'); ylabel('Magnitude');
grid on;
hold on;
xline((start_idx-1) * Ts * 1e6, 'r--', 'STS Start', 'LineWidth', 1.5);
xline((lts_start-1) * Ts * 1e6, 'g--', 'LTS Start', 'LineWidth', 1.5);
xline((data_start-1) * Ts * 1e6, 'k--', 'Data Start', 'LineWidth', 1.5);
hold off

%% Question (3): Sample Rate Configuration
% The N210 master clock rate is fixed at 100 MHz (read-only).
% In USRP_init, the Tx InterpolationFactor and the Rx DecimationFactor are both set to 10,
% so both run at 100 MHz / 10 = 10 MHz, the required OFDM sample rate.

%% Question (4): Frame Synchronization & LTS Beginning Index Identification
% 1. Perform Matched Filtering with LTS (Provides sharp correlation peaks)
corr_lts = xcorr(rx_signal, LTS_time);
[max_corr_val, sync_peak_idx] = max(abs(corr_lts));

% 2. Calculate indices
lts_start_idx = sync_peak_idx - length(rx_signal) + 1;   % Index of LTS start (including 32-sample CP)
first_lts_symbol_idx = lts_start_idx + 32;               % Index of 1st 64-sample LTS symbol (excluding CP)
first_data_symbol_idx = lts_start_idx + 160;             % Index where OFDM data symbols begin

% Print Results
fprintf('=== Question (4) Synchronization Results ===\nMatched Filter Correlation Peak Value: %.4f\nBeginning Index of LTS Block (with CP): %d\nBeginning Index of 1st Long Training Symbol (excluding CP): %d\nBeginning Index of First OFDM Data Symbol: %d\n', max_corr_val, lts_start_idx, first_lts_symbol_idx, first_data_symbol_idx);

% 3. Plot Matched Filter Result
figure('Name', 'Part 1(4): Matched Filter Result');
plot(abs(corr_lts), 'LineWidth', 1.2);
title('Matched Filter Result (LTS Cross-Correlation)');
xlabel('Lag / Sample Index');
ylabel('Correlation Magnitude');
grid on;
hold on;
plot(sync_peak_idx, max_corr_val, 'r*', 'MarkerSize', 10, 'LineWidth', 1.5);
legend('Matched Filter Output', sprintf('Peak at Index %d', sync_peak_idx));
hold off;

%% Question (5): Channel Estimation using the First Long Training Symbol
% 1. Extract the 1st LTS symbol (64 samples, skipping the 32-sample CP)
lts1_time = rx_signal(lts_start + 32 : lts_start + 32 + 63);

% 2. Transform into Frequency Domain using FFT
L1_rx = fftshift(fft(lts1_time));

% 3. Perform Channel Estimation (LS Channel Estimation)
subc_range = -26:26;
subc_indices = subc_range + 33;          % Map subcarrier range [-26, 26] to 1-based array indices [7, 59]
active_subc = [-26:-1, 1:26] + 33;       % Exclude DC subcarrier (index 0)

H_est1 = zeros(64, 1);
H_est1(active_subc) = L1_rx(active_subc) ./ L(active_subc);

% 4. Plot Magnitude and Phase from Subcarrier -26 to 26 (DC subcarrier left blank)
H_plot1 = H_est1(subc_indices);
H_plot1(subc_range == 0) = NaN;

figure('Name', 'Part 1(5): Channel Estimation (1st LTS)');
subplot(2,1,1);
plot(subc_range, abs(H_plot1), 'b-o', 'LineWidth', 1.2, 'MarkerSize', 4);
title('Channel Magnitude Response (First LTS)');
xlabel('Subcarrier Index');
ylabel('Magnitude');
grid on;

subplot(2,1,2);
plot(subc_range, angle(H_plot1), 'r-o', 'LineWidth', 1.2, 'MarkerSize', 4);
title('Channel Phase Response (First LTS)');
xlabel('Subcarrier Index');
ylabel('Phase (rad)');
grid on;

%% Question (6): Channel Estimation (2nd LTS) & Comparison with 1st LTS
% 1. Extract the 2nd LTS symbol (64 samples, following CP and 1st LTS)
lts2_time = rx_signal(lts_start + 32 + 64 : lts_start + 32 + 127);

% 2. Transform into Frequency Domain using FFT
L2_rx = fftshift(fft(lts2_time));

% 3. Perform Channel Estimation (LS Channel Estimation for 2nd LTS)
H_est2 = zeros(64, 1);
H_est2(active_subc) = L2_rx(active_subc) ./ L(active_subc);

% 4. Plot Comparison of Magnitude and Phase between 1st LTS and 2nd LTS (DC subcarrier left blank)
H_plot2 = H_est2(subc_indices);
H_plot2(subc_range == 0) = NaN;

figure('Name', 'Part 1(6): Channel Estimation Comparison (1st vs 2nd LTS)');
subplot(2,1,1);
plot(subc_range, abs(H_plot1), 'b-o', 'LineWidth', 1.2, 'MarkerSize', 4);
hold on;
plot(subc_range, abs(H_plot2), 'r--s', 'LineWidth', 1.2, 'MarkerSize', 4);
title('Channel Magnitude Response Comparison');
xlabel('Subcarrier Index');
ylabel('Magnitude');
legend('1st LTS', '2nd LTS', 'Location', 'best');
grid on;
hold off;

subplot(2,1,2);
plot(subc_range, angle(H_plot1), 'b-o', 'LineWidth', 1.2, 'MarkerSize', 4);
hold on;
plot(subc_range, angle(H_plot2), 'r--s', 'LineWidth', 1.2, 'MarkerSize', 4);
title('Channel Phase Response Comparison');
xlabel('Subcarrier Index');
ylabel('Phase (rad)');
legend('1st LTS', '2nd LTS', 'Location', 'best');
grid on;
hold off;

%% Question (7): Subcarrier Spacing and Frequencies
% Subcarrier spacing = fs / N_fft = 10 MHz / 64 = 156.25 kHz
% Subcarrier -26: 905 - 26 x 0.15625 = 900.9375 MHz (baseband -4.0625 MHz)
% Subcarrier   0: 905 MHz                          (baseband 0 Hz)
% Subcarrier  26: 905 + 26 x 0.15625 = 909.0625 MHz (baseband +4.0625 MHz)

%% Question (8): OFDM Symbol Extraction & Constellation Before Equalization
% 1. Extract 5 OFDM Data Symbols (Remove 16-sample CP & apply 64-point FFT)
rx_data_symbols_raw = zeros(length(data_idx), num_ofdm_sym);
for k = 1:num_ofdm_sym
    sym_start = data_start + (k-1)*N_sym;                    % Start index of the k-th OFDM symbol
    sym_time = rx_signal(sym_start + N_cp : sym_start + N_sym - 1);   % Discard the 16-sample CP
    sym_freq = fftshift(fft(sym_time));                      % Transform to frequency domain
    rx_data_symbols_raw(:, k) = sym_freq(data_idx);          % Extract 48 data subcarriers
end
all_rx_data_raw = rx_data_symbols_raw(:);                    % 48 tones x 5 symbols = 240 QAM symbols

% 2. Plot Received Constellation Diagram Before Equalization
figure('Name', 'Part 1(8): Constellation Before Equalization');
plot(real(all_rx_data_raw), imag(all_rx_data_raw), 'r.', 'MarkerSize', 10);
title('Received Constellation Before Equalization (4-QAM)');
xlabel('In-Phase (I)');
ylabel('Quadrature (Q)');
grid on;
axis equal;
% Observation: four clusters remain, but they are rotated by the channel phase and scaled by the channel gain,
% and each cluster is smeared because the channel varies across subcarriers. Equalization is needed to demodulate.

%% Question (9): Equalization Comparison using H_est1 (Q5) vs. H_est2 (Q6)
% 1. Equalize using 1st LTS channel estimate H_est1
rx_data_eq_H5 = zeros(length(data_idx), num_ofdm_sym);
for k = 1:num_ofdm_sym
    rx_data_eq_H5(:, k) = rx_data_symbols_raw(:, k) ./ H_est1(data_idx);
end
all_rx_data_eq_H5 = rx_data_eq_H5(:);

% 2. Equalize using 2nd LTS channel estimate H_est2
rx_data_eq_H6 = zeros(length(data_idx), num_ofdm_sym);
for k = 1:num_ofdm_sym
    rx_data_eq_H6(:, k) = rx_data_symbols_raw(:, k) ./ H_est2(data_idx);
end
all_rx_data_eq_H6 = rx_data_eq_H6(:);

% 3. Reference Ideal Transmitted Constellation Points
tx_constellation_ideal = unique(tx_symbols);

% 4. Plot Side-by-Side Constellation Comparison
figure('Name', 'Part 1(9): Equalized Constellation Comparison (H5 vs H6)');
subplot(1, 2, 1);
plot(real(all_rx_data_eq_H5), imag(all_rx_data_eq_H5), 'r.', 'MarkerSize', 10);
hold on;
plot(real(tx_constellation_ideal), imag(tx_constellation_ideal), 'kx', 'MarkerSize', 12, 'LineWidth', 2);
title('Equalized using $\hat{H}_1$ (Q5: 1st LTS)', 'Interpreter', 'latex');
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)');
legend('Equalized Symbols', 'Ideal Reference', 'Location', 'best');
grid on; axis equal; hold off;

subplot(1, 2, 2);
plot(real(all_rx_data_eq_H6), imag(all_rx_data_eq_H6), 'b.', 'MarkerSize', 10);
hold on;
plot(real(tx_constellation_ideal), imag(tx_constellation_ideal), 'kx', 'MarkerSize', 12, 'LineWidth', 2);
title('Equalized using $\hat{H}_2$ (Q6: 2nd LTS)', 'Interpreter', 'latex');
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)');
legend('Equalized Symbols', 'Ideal Reference', 'Location', 'best');
grid on; axis equal; hold off;
% Observation: after equalization the symbols collapse onto the four ideal points with small residual spread;
% H_est1 and H_est2 give nearly identical results since the two estimates almost overlap.

%% Question (10): Signal-to-Noise Ratio (SNR) Calculation
% 1. Signal samples: the 5 OFDM data symbols (5 x 80 = 400 samples)
signal_samples = rx_signal(data_start : data_start + num_ofdm_sym * N_sym - 1);

% 2. Noise samples: the first 100 padded-zero samples
noise_samples = rx_signal(1 : 100);

% 3. Remove the DC offset (LO leakage, on the unused DC subcarrier) from both, then compute powers
dc = mean(noise_samples);
P_noise = mean(abs(noise_samples - dc).^2);
P_signal = mean(abs(signal_samples - dc).^2) - P_noise;

% 4. Calculate SNR in dB
SNR_dB = 10 * log10(P_signal / P_noise);
fprintf('=== Question (10) SNR Calculation ===\nSignal Power (P_s): %.6e\nNoise Power (P_n): %.6e\nReceived Frame SNR: %.2f dB\n', P_signal, P_noise, SNR_dB);

%% Question (11) & (12): 100-Frame BER Calculation
num_ofdm_sym_11 = 100;
N_data_subc = length(data_idx);                      % 48 data subcarriers
bits_per_frame = num_ofdm_sym_11 * N_data_subc * 2;  % 9,600 bits / frame
num_frames = 100;
total_bit_errors = 0;
total_att = 0;                                       % Total transmissions, including retransmissions
total_bits_transmitted = bits_per_frame * num_frames;

% 1. 生成資料與組裝 Frame
tx_bits_11 = randi([0 1], bits_per_frame, 1);
tx_symbols_11 = qammod(tx_bits_11, 4, 'InputType', 'bit', 'UnitAveragePower', true);
tx_symbols_reshaped_11 = reshape(tx_symbols_11, N_data_subc, num_ofdm_sym_11);
tx_waveform_11 = zeros(num_ofdm_sym_11 * N_sym, 1);
for k = 1:num_ofdm_sym_11
    X_f = zeros(64, 1);
    X_f(data_idx) = tx_symbols_reshaped_11(:, k);
    X_f(pilot_idx) = pilot_seq;
    x_t = ifft(ifftshift(X_f));
    tx_waveform_11((k-1)*N_sym + 1 : k*N_sym) = [x_t(end-N_cp+1:end); x_t];
end
tx_waveform_11 = tx_waveform_11 / sqrt(mean(abs(tx_waveform_11).^2));
tx_frame_11 = [zeros(100, 1); STS_time; LTS_time; tx_waveform_11; zeros(100, 1)];
tx_frame_11 = tx_frame_11 * (0.7 / max(abs(tx_frame_11)));

% 2. 【只在迴圈外初始化一次 USRP】
rx_l = 1e5;                                                            % Large Rx block (as in slide example)
[radio_Tx, radio_Rx] = USRP_init(rx_l, fc);
cleanupObj = onCleanup(@() cellfun(@release, {radio_Tx, radio_Rx}));   % Release radios even if the script errors
fprintf('=== Running 100-Frame BER Test ===\n');
tic; % 開始計時 (Q12)

% 3. 100-Frame 迴圈
for f_idx = 1:num_frames
    [rx_signal_full, ~, start_idx_full, n_att] = capture_usrp_frame(...
        radio_Tx, radio_Rx, tx_frame_11, fc, STS_time, LTS_time, num_ofdm_sym_11, N_sym);
    total_att = total_att + n_att;

    lts_start_idx = start_idx_full + 160;
    data_start_idx = lts_start_idx + 160;

    % 提取 LTS 進行通道估測
    lts1_time = rx_signal_full(lts_start_idx + 32 : lts_start_idx + 32 + 63);
    lts2_time = rx_signal_full(lts_start_idx + 32 + 64 : lts_start_idx + 32 + 127);
    L1_rx = fftshift(fft(lts1_time));
    L2_rx = fftshift(fft(lts2_time));

    active_subc = [-26:-1, 1:26] + 33;
    H_avg = zeros(64, 1);
    H_avg(active_subc) = (L1_rx(active_subc) ./ L(active_subc) + L2_rx(active_subc) ./ L(active_subc)) / 2;

    % 提取 Payload 進行等化與解調
    rx_data_symbols_eq = zeros(N_data_subc, num_ofdm_sym_11);
    for k = 1:num_ofdm_sym_11
        sym_start = data_start_idx + (k-1)*N_sym;
        sym_time = rx_signal_full(sym_start + N_cp : sym_start + N_sym - 1);
        sym_freq = fftshift(fft(sym_time));
        rx_data_symbols_eq(:, k) = sym_freq(data_idx) ./ H_avg(data_idx);
    end

    rx_bits = qamdemod(rx_data_symbols_eq(:), 4, 'OutputType', 'bit', 'UnitAveragePower', true);
    e = sum(tx_bits_11 ~= rx_bits);
    total_bit_errors = total_bit_errors + e;
    fprintf('Frame %3d: %d attempt(s), errors %d, BER %.3e\n', f_idx, n_att, e, e/bits_per_frame);
end

% 4. 結束計時並釋放硬體
elapsed_time = toc;
release(radio_Tx);
release(radio_Rx);

% 5. 輸出結果
BER = total_bit_errors / total_bits_transmitted;
fprintf('=== Question (11) & (12) Results ===\nTotal Elapsed Time: %.2f seconds\nTotal Transmissions (incl. retransmissions): %d\nTotal Bits Transmitted: %d bits\nTotal Bit Errors: %d\nBit Error Rate (BER): %.6e\n', ...
    elapsed_time, total_att, total_bits_transmitted, total_bit_errors, BER);

%% Question (13): Frames and time needed for a target BER precision
target_BER = 1e-6;                                   % BER precision target (match the exponent in the handout)
t_per_frame = elapsed_time / num_frames;             % Measured time per frame, including retransmissions

N_bits = [1, 3, 10] / target_BER;                    % 1 error expected / rule of three (95%) / ~10 errors
N_frames = ceil(N_bits / bits_per_frame);            % Frames needed (9,600 bits per frame)
T_expected = N_frames * t_per_frame;                 % Expected time

rule_names = {'1/p (1 error expected)', '3/p (95% confidence)', '10/p (stable estimate)'};
fprintf('=== Question (13): target BER %.0e, %.4f s per frame ===\n', target_BER, t_per_frame);
for i = 1:3
    fprintf('%-24s: %8d bits, %6d frames, %8.1f s\n', rule_names{i}, N_bits(i), N_frames(i), T_expected(i));
end

%% Question (14): BER vs SNR (4-QAM), varying the transmit power digitally
% Only the OFDM data symbols are scaled; STS/LTS keep a fixed power, so frame detection works at any data power.
% The channel estimated from the LTS is multiplied by the same gain before equalization.
M_14 = 4;                                            % Modulation order (4-QAM)
num_ofdm_sym_14 = 100;                               % 100 OFDM symbols per frame
bits_per_frame_14 = num_ofdm_sym_14 * N_data_subc * log2(M_14);
n_frames_14 = 20;                                    % Frames per power setting
dg_dB_14 = -60:4:12;                                 % Digital gain on the data symbols (0 dB = same power as (11))
sc_ref = 0.7 / max(abs(tx_frame_11));                % Fixed scale from the (11) frame: same STS/LTS power at every setting

SNR_14 = zeros(size(dg_dB_14));
BER_14 = zeros(size(dg_dB_14));
clip_14 = zeros(size(dg_dB_14));                     % Fraction of clipped Tx samples
att_14 = zeros(size(dg_dB_14));                      % Total transmissions per setting

rx_l = 1e5;
[radio_Tx, radio_Rx] = USRP_init(rx_l, fc);
cleanupObj = onCleanup(@() cellfun(@release, {radio_Tx, radio_Rx}));

for p = 1:numel(dg_dB_14)
    dg = 10^(dg_dB_14(p)/20);                        % Amplitude factor on the data symbols

    % 1. Data for this power setting (same procedure as (11))
    tx_bits_14 = randi([0 1], bits_per_frame_14, 1);
    tx_symbols_14 = qammod(tx_bits_14, M_14, 'InputType', 'bit', 'UnitAveragePower', true);
    tx_symbols_reshaped_14 = reshape(tx_symbols_14, N_data_subc, num_ofdm_sym_14);
    tx_waveform_14 = zeros(num_ofdm_sym_14 * N_sym, 1);
    for k = 1:num_ofdm_sym_14
        X_f = zeros(64, 1);
        X_f(data_idx) = tx_symbols_reshaped_14(:, k);
        X_f(pilot_idx) = pilot_seq;
        x_t = ifft(ifftshift(X_f));
        tx_waveform_14((k-1)*N_sym + 1 : k*N_sym) = [x_t(end-N_cp+1:end); x_t];   % Add CP
    end
    tx_waveform_14 = tx_waveform_14 / sqrt(mean(abs(tx_waveform_14).^2));

    % 2. Scale only the data, then apply the DAC limit (|I|, |Q| <= 1) -> clipping at high gain
    tx_frame_14 = sc_ref * [zeros(100, 1); STS_time; LTS_time; dg * tx_waveform_14; zeros(100, 1)];
    clip_14(p) = mean(abs(real(tx_frame_14)) > 1 | abs(imag(tx_frame_14)) > 1);
    tx_frame_14 = max(min(real(tx_frame_14), 1), -1) + 1j * max(min(imag(tx_frame_14), 1), -1);

    % 3. Transmit n_frames_14 frames and accumulate errors and SNR
    err_p = 0;
    snr_acc = 0;
    for f_idx = 1:n_frames_14
        [rx_signal_full, ~, start_idx_full, n_att, snr_lin] = capture_usrp_frame(...
            radio_Tx, radio_Rx, tx_frame_14, fc, STS_time, LTS_time, num_ofdm_sym_14, N_sym);
        att_14(p) = att_14(p) + n_att;
        snr_acc = snr_acc + snr_lin;

        lts_start_idx = start_idx_full + 160;
        data_start_idx = lts_start_idx + 160;

        % Channel estimation from the LTS (fixed power), averaged over the two symbols
        lts1_time = rx_signal_full(lts_start_idx + 32 : lts_start_idx + 32 + 63);
        lts2_time = rx_signal_full(lts_start_idx + 32 + 64 : lts_start_idx + 32 + 127);
        L1_rx = fftshift(fft(lts1_time));
        L2_rx = fftshift(fft(lts2_time));
        H_avg = zeros(64, 1);
        H_avg(active_subc) = (L1_rx(active_subc) ./ L(active_subc) + L2_rx(active_subc) ./ L(active_subc)) / 2;
        H_data = H_avg * dg;                         % Data was amplified by dg relative to the LTS

        % Equalize and demodulate
        rx_data_symbols_eq = zeros(N_data_subc, num_ofdm_sym_14);
        for k = 1:num_ofdm_sym_14
            sym_start = data_start_idx + (k-1)*N_sym;
            sym_time = rx_signal_full(sym_start + N_cp : sym_start + N_sym - 1);   % Remove CP
            sym_freq = fftshift(fft(sym_time));
            rx_data_symbols_eq(:, k) = sym_freq(data_idx) ./ H_data(data_idx);
        end
        rx_bits = qamdemod(rx_data_symbols_eq(:), M_14, 'OutputType', 'bit', 'UnitAveragePower', true);
        err_p = err_p + sum(tx_bits_14 ~= rx_bits);
    end

    SNR_14(p) = 10 * log10(snr_acc / n_frames_14);  % Average SNR (linear average, then dB)
    BER_14(p) = err_p / (bits_per_frame_14 * n_frames_14);
    fprintf('Gain %+3d dB: SNR %5.1f dB, BER %.3e, clipped samples %.2f%%, transmissions %d\n', ...
        dg_dB_14(p), SNR_14(p), BER_14(p), 100 * clip_14(p), att_14(p));
end

release(radio_Tx);
release(radio_Rx);

% 4. Plot BER vs SNR (points with 0 errors are shown at 1/N as an upper bound)
N_tot_14 = bits_per_frame_14 * n_frames_14;
z = BER_14 == 0;
c = clip_14 > 0;
BER_plot_14 = BER_14;
BER_plot_14(z) = 1 / N_tot_14;
figure('Name', 'Part 1(14): BER vs SNR (4-QAM)');
semilogy(SNR_14, BER_plot_14, 'b-o', 'LineWidth', 1.5); hold on;
semilogy(SNR_14(z), BER_plot_14(z), 'kv', 'MarkerSize', 9, 'LineWidth', 1.5);
semilogy(SNR_14(c), BER_plot_14(c), 'rs', 'MarkerSize', 11, 'LineWidth', 1.5);
hold off; grid on;
xlabel('SNR (dB)'); ylabel('BER');
title('BER vs SNR (4-QAM)');
legend('Measured BER', sprintf('0 errors (BER < 1/%d)', N_tot_14), 'Tx clipping', 'Location', 'southwest');

%% Question (15): BER vs SNR (16-QAM), same procedure as (14)
M_15 = 16;                                           % Modulation order (16-QAM)
num_ofdm_sym_15 = 100;
bits_per_frame_15 = num_ofdm_sym_15 * N_data_subc * log2(M_15);
n_frames_15 = 20;
dg_dB_15 = -60:4:12;

SNR_15 = zeros(size(dg_dB_15));
BER_15 = zeros(size(dg_dB_15));
clip_15 = zeros(size(dg_dB_15));
att_15 = zeros(size(dg_dB_15));

rx_l = 1e5;
[radio_Tx, radio_Rx] = USRP_init(rx_l, fc);
cleanupObj = onCleanup(@() cellfun(@release, {radio_Tx, radio_Rx}));

for p = 1:numel(dg_dB_15)
    dg = 10^(dg_dB_15(p)/20);

    % 1. Data for this power setting
    tx_bits_15 = randi([0 1], bits_per_frame_15, 1);
    tx_symbols_15 = qammod(tx_bits_15, M_15, 'InputType', 'bit', 'UnitAveragePower', true);
    tx_symbols_reshaped_15 = reshape(tx_symbols_15, N_data_subc, num_ofdm_sym_15);
    tx_waveform_15 = zeros(num_ofdm_sym_15 * N_sym, 1);
    for k = 1:num_ofdm_sym_15
        X_f = zeros(64, 1);
        X_f(data_idx) = tx_symbols_reshaped_15(:, k);
        X_f(pilot_idx) = pilot_seq;
        x_t = ifft(ifftshift(X_f));
        tx_waveform_15((k-1)*N_sym + 1 : k*N_sym) = [x_t(end-N_cp+1:end); x_t];
    end
    tx_waveform_15 = tx_waveform_15 / sqrt(mean(abs(tx_waveform_15).^2));

    % 2. Scale only the data, then apply the DAC limit
    tx_frame_15 = sc_ref * [zeros(100, 1); STS_time; LTS_time; dg * tx_waveform_15; zeros(100, 1)];
    clip_15(p) = mean(abs(real(tx_frame_15)) > 1 | abs(imag(tx_frame_15)) > 1);
    tx_frame_15 = max(min(real(tx_frame_15), 1), -1) + 1j * max(min(imag(tx_frame_15), 1), -1);

    % 3. Transmit n_frames_15 frames and accumulate errors and SNR
    err_p = 0;
    snr_acc = 0;
    for f_idx = 1:n_frames_15
        [rx_signal_full, ~, start_idx_full, n_att, snr_lin] = capture_usrp_frame(...
            radio_Tx, radio_Rx, tx_frame_15, fc, STS_time, LTS_time, num_ofdm_sym_15, N_sym);
        att_15(p) = att_15(p) + n_att;
        snr_acc = snr_acc + snr_lin;

        lts_start_idx = start_idx_full + 160;
        data_start_idx = lts_start_idx + 160;

        lts1_time = rx_signal_full(lts_start_idx + 32 : lts_start_idx + 32 + 63);
        lts2_time = rx_signal_full(lts_start_idx + 32 + 64 : lts_start_idx + 32 + 127);
        L1_rx = fftshift(fft(lts1_time));
        L2_rx = fftshift(fft(lts2_time));
        H_avg = zeros(64, 1);
        H_avg(active_subc) = (L1_rx(active_subc) ./ L(active_subc) + L2_rx(active_subc) ./ L(active_subc)) / 2;
        H_data = H_avg * dg;

        rx_data_symbols_eq = zeros(N_data_subc, num_ofdm_sym_15);
        for k = 1:num_ofdm_sym_15
            sym_start = data_start_idx + (k-1)*N_sym;
            sym_time = rx_signal_full(sym_start + N_cp : sym_start + N_sym - 1);
            sym_freq = fftshift(fft(sym_time));
            rx_data_symbols_eq(:, k) = sym_freq(data_idx) ./ H_data(data_idx);
        end
        rx_bits = qamdemod(rx_data_symbols_eq(:), M_15, 'OutputType', 'bit', 'UnitAveragePower', true);
        err_p = err_p + sum(tx_bits_15 ~= rx_bits);
    end

    SNR_15(p) = 10 * log10(snr_acc / n_frames_15);
    BER_15(p) = err_p / (bits_per_frame_15 * n_frames_15);
    fprintf('Gain %+3d dB: SNR %5.1f dB, BER %.3e, clipped samples %.2f%%, transmissions %d\n', ...
        dg_dB_15(p), SNR_15(p), BER_15(p), 100 * clip_15(p), att_15(p));
end

release(radio_Tx);
release(radio_Rx);

% 4. Plot BER vs SNR
N_tot_15 = bits_per_frame_15 * n_frames_15;
z = BER_15 == 0;
c = clip_15 > 0;
BER_plot_15 = BER_15;
BER_plot_15(z) = 1 / N_tot_15;
figure('Name', 'Part 1(15): BER vs SNR (16-QAM)');
semilogy(SNR_15, BER_plot_15, 'm-o', 'LineWidth', 1.5); hold on;
semilogy(SNR_15(z), BER_plot_15(z), 'kv', 'MarkerSize', 9, 'LineWidth', 1.5);
semilogy(SNR_15(c), BER_plot_15(c), 'rs', 'MarkerSize', 11, 'LineWidth', 1.5);
hold off; grid on;
xlabel('SNR (dB)'); ylabel('BER');
title('BER vs SNR (16-QAM)');
legend('Measured BER', sprintf('0 errors (BER < 1/%d)', N_tot_15), 'Tx clipping', 'Location', 'southwest');

%% Release USRP
% Release both radios in case any section was interrupted (safe to call on already-released objects)
if exist('radio_Tx', 'var'), try, release(radio_Tx); end, end
if exist('radio_Rx', 'var'), try, release(radio_Rx); end, end
clear radio_Tx radio_Rx cleanupObj
disp('USRP released.');

%% ====================================================================
%% Integrated USRP Initialization Function
%% ====================================================================
function [radio_Tx, radio_Rx] = USRP_init(rx_length, fc)
    % USRP_INIT Initializes USRP Transmitter and Receiver
    platform = "N200/N210/USRP2";
    address = '192.168.10.2';
    USRPGain = 5;                 % Set USRP radio gain
    USRPCenterFrequency = fc;     % Set USRP radio center frequency (905 MHz)

    % N210 Master Clock Rate is 100 MHz. Set Interpolation/Decimation factor = 10
    % to ensure OFDM sample rate = 100 MHz / 10 = 10 MHz
    radio_Tx = comm.SDRuTransmitter(...
        'Platform', platform, ...
        'IPAddress', address, ...
        'CenterFrequency', USRPCenterFrequency, ...
        'Gain', USRPGain, ...
        'InterpolationFactor', 10);

    radio_Rx = comm.SDRuReceiver(...
        'Platform', platform, ...
        'IPAddress', address, ...
        'CenterFrequency', USRPCenterFrequency, ...
        'Gain', USRPGain, ...
        'DecimationFactor', 10, ...
        'SamplesPerFrame', rx_length, ...
        'OutputDataType', 'double');
end

function [rx_signal_full, detected, start_idx_full, attempt, snr_lin] = capture_usrp_frame(radio_Tx, radio_Rx, tx_frame, fc, STS_time, LTS_time, num_ofdm_sym, N_sym, gate)
    % CAPTURE_USRP_FRAME: Transmits a frame and re-attempts until one complete, intact frame is captured.
    % Steps: (1) skip stale (trash) blocks with an amplitude gate
    %        (2) two-peak LTS matched filter for timing
    %        (3) LTS-similarity check (correct alignment)
    %        (4) CP check on every OFDM symbol (no samples dropped by overrun), threshold follows the SNR
    rx_l = radio_Rx.SamplesPerFrame; % Block length set in USRP_init (1e5)
    if nargin < 9, gate = 0.1; end   % Amplitude gate: blocks whose max stays below it are trash (default 0.1)
    max_blocks = 50;                 % Max blocks drained per attempt (5M samples)

    detected = false;
    start_idx_full = 0;
    rx_signal_full = [];
    attempt = 0;
    snr_lin = NaN;

    while ~detected                  % Re-attempt until a success (Ctrl+C to stop if hardware is down)
        attempt = attempt + 1;

        try
            % 1. 傳送封包
            step(radio_Tx, tx_frame);

            % 2. Drain stale samples: discard blocks until one exceeds the gate
            prev_blk = zeros(rx_l, 1);
            hit = false;
            for b = 1:max_blocks
                [rcvdSignal, ~, ~] = step(radio_Rx);
                blk = rcvdSignal(:);
                if max(abs(blk)) > gate
                    hit = true;
                    break;
                end
                prev_blk = blk;
            end
            if ~hit
                fprintf('  attempt %d: gate never opened after %d blocks -> retransmit\n', attempt, max_blocks);
                continue;
            end

            % 3. Keep previous + gated + next block (the frame may straddle a block boundary)
            [rcvdSignal, ~, ~] = step(radio_Rx);
            rx_signal_full = [prev_blk; blk; rcvdSignal(:)];
        catch ME
            % Hardware hiccup (e.g. UHD packet loss): count as a failed attempt instead of crashing
            fprintf('  attempt %d: USRP error (%s) -> retransmit\n', attempt, ME.message);
            continue;
        end

        % 4. Fine timing: matched filter with ONE LTS symbol (64 taps).
        %    The two LTS symbols give two peaks exactly 64 samples apart,
        %    so pick n maximizing mf(n) + mf(n+64) (a single noise spike can't fake both)
        h_lts = conj(flipud(LTS_time(33:96)));
        mfo = abs(filter(h_lts, 1, rx_signal_full));
        T = mfo(1:end-64) + mfo(65:end);
        [peak_val, n_pk] = max(T);
        start_idx_full = n_pk - 255;                 % 1st LTS symbol ends 255 samples after the frame start
        data_end = start_idx_full + 320 + num_ofdm_sym * N_sym - 1;
        ratio = peak_val / median(T);                % Peak strength relative to the typical level

        % 5. Alignment check: if aligned correctly, the two LTS symbols are nearly identical
        sim = 0;
        cp_min = 0;
        cp_thr = 1;
        bad_sym = 0;
        if start_idx_full >= 1 && data_end + 100 <= length(rx_signal_full)
            a1 = rx_signal_full(start_idx_full + 192 : start_idx_full + 255);
            a2 = rx_signal_full(start_idx_full + 256 : start_idx_full + 319);
            sim = abs(a1' * a2) / (norm(a1) * norm(a2));   % 1 = identical, ~0.1 = unrelated

            % SNR of this frame: data power from the OFDM symbols, noise power from the padded zeros
            nz = [rx_signal_full(max(1, start_idx_full - 90) : max(1, start_idx_full - 10)); ...
                  rx_signal_full(data_end + 10 : data_end + 90)];
            dc = mean(nz);                                                  % DC offset (LO leakage), estimated from the zeros
            P_n = mean(abs(nz - dc).^2);                                    % Random noise power only
            P_s = mean(abs(rx_signal_full(start_idx_full + 320 : data_end) - dc).^2) - P_n;   % Data power without the DC
            snr_lin = max(P_s, eps) / P_n;

            % 6. Data integrity check: each OFDM symbol's CP must match its last 16 samples.
            %    A sample drop (overrun) inside the frame breaks this for every later symbol.
            %    Expected similarity with noise is SNR/(1+SNR), so the threshold follows the SNR.
            X = reshape(rx_signal_full(start_idx_full + 320 : data_end), N_sym, num_ofdm_sym);
            cp = X(1:16, :);
            tl = X(N_sym-15:N_sym, :);
            cp_sim = abs(sum(conj(cp) .* tl, 1)) ./ (vecnorm(cp) .* vecnorm(tl));
            [cp_min, bad_sym] = min(cp_sim);               % Worst symbol in the frame
            cp_thr = 0.6 * snr_lin / (1 + snr_lin);       % 40% margin below the expected similarity
        end

        if ratio > 8 && sim > 0.9 && cp_min > cp_thr
            detected = true;
            fprintf('  attempt %d: detected after %d blocks, frame start %d, LTS similarity %.3f, min CP similarity %.3f (thr %.2f), SNR %.1f dB\n', attempt, b, start_idx_full, sim, cp_min, cp_thr, 10*log10(snr_lin));
        else
            fprintf('  attempt %d: frame start %d, peak/median %.1f, LTS similarity %.3f, min CP similarity %.3f (thr %.2f, symbol %d) -> rejected, retransmit\n', attempt, start_idx_full, ratio, sim, cp_min, cp_thr, bad_sym);
        end
    end
end
