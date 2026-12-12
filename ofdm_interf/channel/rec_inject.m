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
pre_end = ref_start - 200;
if isfield(C, 'noise_end') && ~isempty(C.noise_end) && isfinite(C.noise_end)
    pre_end = min(pre_end, round(C.noise_end));
end
pre = max(1, pre_end - 1800) : max(1, pre_end);     % Noise-only samples before the first copy/trigger

P_n = mean(abs(r(pre) - mean(r(pre))).^2);
P_sig = mean(abs(r(frame_rng)).^2) - mean(abs(r(pre)).^2);
sig_valid = isfinite(P_sig) && P_sig > 0;
info.signal_power_valid = sig_valid;
info.P_n = P_n;
info.noise_power_capture = P_n;
if sig_valid
    info.P_sig = P_sig;
    info.snr_capture_db = 10 * log10(P_sig / max(P_n, eps));
else
    info.P_sig = NaN;
    info.snr_capture_db = NaN;
end

z_tot = zeros(N, 1);
on_tot = false(N, 1);
info.intf = struct('type', {}, 'sir_db', {}, 'sir_frame_avg_db', {}, 'on_fraction', {});
if sig_valid && isfield(C, 'intf') && ~isempty(C.intf)
    for k = 1:numel(C.intf)
        [z, ii, on_k] = intf_generate(N, P, C.intf(k), P_sig, rs, ref_start);
        z_tot = z_tot + z;
        on_tot = on_tot | on_k;
        info.intf(k) = ii;
    end
end
y = r + z_tot;
if sig_valid
    z_frame = z_tot(frame_rng);
    on_frame = on_tot(frame_rng);
    info.jammer_power_frame = mean(abs(z_frame).^2);
    info.jammer_on_fraction = mean(on_frame);
    if any(on_frame)
        info.jammer_power_on = mean(abs(z_frame(on_frame)).^2);
    else
        info.jammer_power_on = 0;
    end
else
    info.jammer_power_frame = NaN;
    info.jammer_power_on = NaN;
    info.jammer_on_fraction = NaN;
end

info.extra_noise_var = 0;
if sig_valid && isfield(C, 'snr_db') && isfinite(C.snr_db)
    v = P_sig / 10^(C.snr_db / 10) - P_n;
    if v > 0
        info.extra_noise_var = v;
        y = y + sqrt(v / 2) * (randn(rs, N, 1) + 1j * randn(rs, N, 1));
    end
end
info.noise_power_total = P_n + info.extra_noise_var;
info.true_start = ref_start;
info.noise_range = 1 : max(1, pre_end - 100);
end
