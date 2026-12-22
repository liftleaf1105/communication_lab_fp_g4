function T = im_build_frame(P, IM, seed)
% IM_BUILD_FRAME: Lab 5-compatible OFDM-IM frame (same STS/LTS preamble, 64-FFT, CP=16, 48 data + 4 pilots).
% Can be passed directly to ch_apply, intf_generate, and acq_txinject for fair comparison with
% conventional OFDM (same frame duration, same RMS payload power, and same bit rate when p/n == log2(M)).
rng(seed, 'twister');
n_data = numel(P.data_idx);
g = n_data / IM.n;
n_bits = g * IM.p * P.num_ofdm_sym;
bits = logical(randi([0 1], n_bits, 1));
X_data = im_modulate(bits, IM, n_data, P.num_ofdm_sym);

Xf = zeros(P.N_fft, P.num_ofdm_sym);
Xf(P.data_idx, :) = X_data;
Xf(P.pilot_idx, :) = repmat(P.pilot_seq(:), 1, P.num_ofdm_sym);

xt = ifft(ifftshift(Xf, 1));
xt = [xt(end - P.N_cp + 1 : end, :); xt];
payload = xt(:);
% Same RMS normalization as Lab 5 build_frame.m -> identical average payload & frame power
payload = payload / sqrt(mean(abs(payload) .^ 2));

raw = [P.STS_time; P.LTS_time; payload];
raw = raw / max(abs(raw)) * P.tx_peak;
frame = [zeros(P.n_pad, 1); raw; zeros(P.n_pad, 1)];

T = struct( ...
    'frame', frame, ...
    'bits', bits, ...
    'symbols', X_data, ...
    'seed', seed, ...
    'start', P.n_pad + 1, ...
    'bits_per_frame', n_bits);
end
