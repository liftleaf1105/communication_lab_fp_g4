function [y, info] = rec_inject(r, ref_start, P, C, seed)
% REC_INJECT: Recorded-IQ evaluation (category REC). Adds digital interference (and optional extra
% noise) to a clean hardware capture, so the same captured frames can be reused for every condition.
%   r         : clean recorded window (from acq_session)
%   ref_start : frame start found by the clean-link receiver (reference "true" start)
%   C.intf    : interferer settings (struct or struct array, see intf_generate)
%   C.snr_db  : optional target SNR; extra AWGN is added only if the capture's SNR is higher
% The interference is added after the real RF chain, so it does not see the receiver's
% nonlinearity, I/Q imbalance or quantization; that is what RF measurements are for.
rs = RandStream('mt19937ar', 'Seed', seed);
r = double(r(:));
N = length(r);
frame_rng = ref_start : ref_start + P.frame_len - 1;
pre = max(1, ref_start - 2000) : ref_start - 200;   % Noise-only samples just before the frame

P_n = mean(abs(r(pre) - mean(r(pre))).^2);
P_sig = mean(abs(r(frame_rng)).^2) - mean(abs(r(pre)).^2);
info.P_sig = P_sig;
info.P_n = P_n;
info.snr_capture_db = 10 * log10(P_sig / P_n);

y = r;
info.intf = struct('type', {}, 'sir_db', {}, 'sir_frame_avg_db', {}, 'on_fraction', {});
if isfield(C, 'intf') && ~isempty(C.intf)
    for k = 1:numel(C.intf)
        [z, ii] = intf_generate(N, P, C.intf(k), P_sig, rs, ref_start);
        y = y + z;
        info.intf(k) = ii;
    end
end

info.extra_noise_var = 0;
if isfield(C, 'snr_db') && isfinite(C.snr_db)
    v = P_sig / 10^(C.snr_db / 10) - P_n;
    if v > 0
        info.extra_noise_var = v;
        y = y + sqrt(v / 2) * (randn(rs, N, 1) + 1j * randn(rs, N, 1));
    end
end
info.true_start = ref_start;
info.noise_range = 1 : max(1, ref_start - 300);
end
