function [tx_frame, tx_bits] = build_frame(M, STS_time, LTS_time, data_idx, pilot_idx, pilot_seq, num_ofdm_sym, N_sym, N_cp)
% BUILD_FRAME: New random bits -> M-QAM OFDM frame (100 zeros + STS + LTS + data + 100 zeros), peak 0.7
% (unchanged from Lab 5)
tx_bits = randi([0 1], length(data_idx) * num_ofdm_sym * log2(M), 1);
tx_symbols = qammod(tx_bits, M, 'InputType', 'bit', 'UnitAveragePower', true);
tx_symbols_reshaped = reshape(tx_symbols, length(data_idx), num_ofdm_sym);
tx_waveform = zeros(num_ofdm_sym * N_sym, 1);
for k = 1:num_ofdm_sym
    X_f = zeros(64, 1);
    X_f(data_idx) = tx_symbols_reshaped(:, k);
    X_f(pilot_idx) = pilot_seq;
    x_t = ifft(ifftshift(X_f));
    tx_waveform((k-1)*N_sym + 1 : k*N_sym) = [x_t(end-N_cp+1:end); x_t];   % Add CP
end
tx_waveform = tx_waveform / sqrt(mean(abs(tx_waveform).^2));
tx_frame = [zeros(100, 1); STS_time; LTS_time; tx_waveform; zeros(100, 1)];
tx_frame = tx_frame * (0.7 / max(abs(tx_frame)));
end
