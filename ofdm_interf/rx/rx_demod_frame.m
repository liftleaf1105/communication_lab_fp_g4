function D = rx_demod_frame(rx_signal_full, s, P)
% RX_DEMOD_FRAME: Lab 5 demod_frame (unchanged algorithm), returning all intermediate results:
% DC removal -> coarse (STS) + fine (LTS) CFO -> CFO correction -> channel (average of 2 LTS)
% -> equalization -> pilot phase tracking -> QAM demodulation
M = P.M; L = P.L; data_idx = P.data_idx; pilot_idx = P.pilot_idx; pilot_seq = P.pilot_seq;
num_ofdm_sym = P.num_ofdm_sym; N_sym = P.N_sym; N_cp = P.N_cp; Ts = P.Ts;

rx = double(rx_signal_full(s - 100 : s + 320 + num_ofdm_sym * N_sym - 1 + 100));   % 100 zeros + frame + 100 zeros
rx = rx(:);
start_idx = 101;
lts_start = start_idx + 160;
data_start = lts_start + 160;
n = (0:length(rx)-1)';

% CFO estimation: DC removal, coarse (STS, lag 16), fine (LTS, lag 64)
rx = rx - mean(rx(11:90));
x = rx(start_idx + 16 : start_idx + 143);
y = rx(start_idx + 32 : start_idx + 159);
cfo_coarse = angle(sum(conj(x) .* y)) / (2 * pi * 16 * Ts);
rx_c = rx .* exp(-1j * 2 * pi * cfo_coarse * n * Ts);
l1 = rx_c(lts_start + 32 : lts_start + 95);
l2 = rx_c(lts_start + 96 : lts_start + 159);
cfo_est = cfo_coarse + angle(sum(conj(l1) .* l2)) / (2 * pi * 64 * Ts);
rx_cfo = rx .* exp(-1j * 2 * pi * cfo_est * n * Ts);

% Channel estimation: average of the two LTS symbols
active_subc = [-26:-1, 1:26] + 33;
L1_rx = fftshift(fft(rx_cfo(lts_start + 32 : lts_start + 95)));
L2_rx = fftshift(fft(rx_cfo(lts_start + 96 : lts_start + 159)));
H_avg = zeros(64, 1);
H_avg(active_subc) = (L1_rx(active_subc) + L2_rx(active_subc)) ./ L(active_subc) / 2;

% Equalization and pilot-assisted phase tracking per OFDM symbol
rx_data_eq = zeros(length(data_idx), num_ofdm_sym);
rx_data_pt = zeros(length(data_idx), num_ofdm_sym);
cpe = zeros(num_ofdm_sym, 1);
for k = 1:num_ofdm_sym
    sym_start = data_start + (k-1) * N_sym;
    Y = fftshift(fft(rx_cfo(sym_start + N_cp : sym_start + N_sym - 1)));   % Remove CP
    rx_data_eq(:, k) = Y(data_idx) ./ H_avg(data_idx);
    cpe(k) = angle(sum(Y(pilot_idx) ./ H_avg(pilot_idx) .* pilot_seq(:)));
    rx_data_pt(:, k) = rx_data_eq(:, k) .* exp(-1j * cpe(k));
end
rx_bits = qamdemod(rx_data_pt(:), M, 'OutputType', 'bit', 'UnitAveragePower', true);

D.rx_bits = logical(rx_bits);
D.rx_data_eq = rx_data_eq;
D.rx_data_pt = rx_data_pt;
D.cpe = cpe;
D.cfo_coarse = cfo_coarse;
D.cfo_est = cfo_est;
D.H_avg = H_avg;
D.H_lts1 = zeros(64, 1); D.H_lts1(active_subc) = L1_rx(active_subc) ./ L(active_subc);
D.H_lts2 = zeros(64, 1); D.H_lts2(active_subc) = L2_rx(active_subc) ./ L(active_subc);
end
