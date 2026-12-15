function F = im_rx_frame(rec, P, IM, mode)
% IM_RX_FRAME: Lab 5-compatible OFDM-IM receiver (same sync, CFO, LS channel est & pilot phase tracking,
% followed by Kaplan ITNAC 2020 joint ML detection on each subblock).
%   mode: 'practical' | 'genie_timing'
r = double(rec.rx(:));
switch lower(mode)
    case 'practical'
        if isempty(r) || isempty(rec.g)
            S = rx_sync_checks(r, NaN, P);
        else
            S = rx_sync(r, rec.g, P);
        end
    case 'genie_timing'
        S = rx_sync_checks(r, rec.true_start, P);
        S.sync_ok = S.in_buffer;
    otherwise
        error('im_rx_frame: unknown mode %s', mode);
end

F = struct('sync_ok', S.sync_ok, 'n_bits', numel(rec.tx_bits), 'n_err', NaN, ...
    'ber', NaN, 'fer', 1, 'cfo_est', NaN);
if ~S.sync_ok
    return;
end

% Exact same front-end DSP as rx_demod_frame.m (DC, STS/LTS CFO, LS H_avg, pilot CPE)
s = S.start;
rx = double(r(s - 100 : s + 320 + P.num_ofdm_sym * P.N_sym - 1 + 100));
rx = rx(:);
start_idx = 101;
lts_start = start_idx + 160;
data_start = lts_start + 160;
n = (0:length(rx)-1)';

rx = rx - mean(rx(11:90));
x = rx(start_idx + 16 : start_idx + 143);
y = rx(start_idx + 32 : start_idx + 159);
cfo_coarse = angle(sum(conj(x) .* y)) / (2 * pi * 16 * P.Ts);
rx_c = rx .* exp(-1j * 2 * pi * cfo_coarse * n * P.Ts);
l1 = rx_c(lts_start + 32 : lts_start + 95);
l2 = rx_c(lts_start + 96 : lts_start + 159);
cfo_est = cfo_coarse + angle(sum(conj(l1) .* l2)) / (2 * pi * 64 * P.Ts);
rx_cfo = rx .* exp(-1j * 2 * pi * cfo_est * n * P.Ts);

active_subc = [-26:-1, 1:26] + 33;
L1_rx = fftshift(fft(rx_cfo(lts_start + 32 : lts_start + 95)));
L2_rx = fftshift(fft(rx_cfo(lts_start + 96 : lts_start + 159)));
H_avg = zeros(64, 1);
H_avg(active_subc) = (L1_rx(active_subc) + L2_rx(active_subc)) ./ P.L(active_subc) / 2;

% Note: In Lab 5 build_frame/im_build_frame, LTS is unit-RMS in time (52 active bins),
% while payload IFFT has 48 data + 4 pilots (52 active bins, unit-RMS in time), so H_avg
% already matches the exact scaling of Y(data_idx) / X_data!
Y_pt = zeros(numel(P.data_idx), P.num_ofdm_sym);
for k = 1:P.num_ofdm_sym
    sym_start = data_start + (k - 1) * P.N_sym;
    Y = fftshift(fft(rx_cfo(sym_start + P.N_cp : sym_start + P.N_sym - 1)));
    cpe = angle(sum(Y(P.pilot_idx) ./ H_avg(P.pilot_idx) .* P.pilot_seq(:)));
    Y_pt(:, k) = Y(P.data_idx) .* exp(-1j * cpe);
end

rx_bits = im_demod_ml(Y_pt, H_avg(P.data_idx), IM);
n_err = sum(rx_bits(:) ~= logical(rec.tx_bits(:)));
F.n_err = n_err;
F.ber = n_err / F.n_bits;
F.fer = double(n_err > 0);
F.cfo_est = cfo_est;
end
