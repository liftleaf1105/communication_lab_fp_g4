function S = rx_sync_checks(r, s, P)
% RX_SYNC_CHECKS: The Lab 5 check quantities at a given frame start s (step 5 of capture_frame_x).
%   lts_sim : similarity of the two LTS symbols (alignment)
%   quiet   : power of the zeros before the frame / STS power
%   snr_lin : time-domain SNR, data part vs. the zeros before the frame (DC removed)
%   cp_min  : worst CP-vs-tail similarity over the OFDM symbols (sample drops give ~0)
% sync_ok here uses only lts_sim; rx_sync adds the matched-filter peak ratio.
r = double(r(:));
N = length(r);
num_ofdm_sym = P.num_ofdm_sym;
N_sym = P.N_sym;

S = struct('start', s, 'f_coarse', NaN, 'peak_ratio', NaN, 'lts_sim', 0, 'quiet', Inf, ...
    'cp_min', 0, 'cp_thr', 1, 'cp_bad_sym', 0, 'snr_lin', NaN, 'in_buffer', false, ...
    'sync_ok', false, 'integrity_ok', false, 'g', []);
if isnan(s)
    return;
end
data_end = s + 320 + num_ofdm_sym * N_sym - 1;
if s >= 101 && data_end + 100 <= N
    S.in_buffer = true;
    a1 = r(s + 192 : s + 255);
    a2 = r(s + 256 : s + 319);
    S.lts_sim = abs(a1' * a2) / (norm(a1) * norm(a2));

    nz = r(s - 90 : s - 10);
    P_sts = mean(abs(r(s + 16 : s + 159)).^2);
    S.quiet = mean(abs(nz).^2) / P_sts;

    dc = mean(nz);
    P_n = mean(abs(nz - dc).^2);
    P_s = mean(abs(r(s + 320 : data_end) - dc).^2) - P_n;
    S.snr_lin = P_s / max(P_n, eps);

    X = reshape(r(s + 320 : data_end), N_sym, num_ofdm_sym);
    cp = X(1:16, :);
    tl = X(N_sym-15:N_sym, :);
    cp_sim = abs(sum(conj(cp) .* tl, 1)) ./ (vecnorm(cp) .* vecnorm(tl));
    cp_sim(isnan(cp_sim)) = 0;
    [S.cp_min, S.cp_bad_sym] = min(cp_sim);
    S.cp_thr = P.sync.cp_factor * max(S.snr_lin, 0) / (1 + max(S.snr_lin, 0));
end
S.sync_ok = S.in_buffer && S.lts_sim > P.sync.lts_sim_min;
S.integrity_ok = S.in_buffer && S.quiet < P.sync.quiet_max && S.snr_lin > 1 && S.cp_min > S.cp_thr;
end
