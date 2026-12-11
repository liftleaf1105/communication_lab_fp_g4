function [y, info] = ch_apply(x, P, C, seed)
% CH_APPLY: Standard software channel for one transmitted frame (software simulation, category SIM).
%   x    : transmitted frame (build_frame output, incl. its 100-sample zero padding)
%   C    : channel/impairment settings (all optional):
%     .lead, .tail      noise-only samples before/after the frame (default 12000 / 3000)
%     .fading           'none' | 'rayleigh_flat' | 'tdl' (static within one frame)
%     .tdl_delays_s, .tdl_gains_db   tapped delay line (delays rounded to samples, must stay < CP)
%     .cfo_hz           carrier frequency offset of the desired signal
%     .pn_linewidth_hz  Wiener phase noise of the receiver LO (applied to everything received)
%     .intf             interferer settings (struct or struct array, see intf_generate)
%     .snr_db           AWGN: desired power over the frame / noise power (Inf = no noise)
%     .iq_amp_db, .iq_phase_deg  receiver I/Q imbalance;  .dc  receiver DC offset (complex)
% Order: channel -> CFO -> + interference -> phase noise -> + noise -> I/Q imbalance -> + DC.
% info.true_start is the index of the first STS sample in y.
rs = RandStream('mt19937ar', 'Seed', seed);
C = fill_defaults(C);
x = x(:);
s = [zeros(C.lead, 1); x; zeros(C.tail, 1)];
N = length(s);
n = (0:N-1)';
info.true_start = C.lead + P.n_pad + 1;
frame_rng = info.true_start : info.true_start + P.frame_len - 1;

switch lower(C.fading)
    case 'none'
    case 'rayleigh_flat'
        h = (randn(rs) + 1j * randn(rs)) / sqrt(2);
        s = h * s;
    case 'tdl'
        d = round(C.tdl_delays_s(:) * P.fs);
        if max(d) >= P.N_cp
            error('ch_apply: TDL delay spread must stay below the CP (%d samples).', P.N_cp);
        end
        p = 10.^(C.tdl_gains_db(:) / 10);
        p = p / sum(p);
        h = zeros(max(d) + 1, 1);
        for k = 1:numel(d)
            h(d(k) + 1) = h(d(k) + 1) + sqrt(p(k)) * (randn(rs) + 1j * randn(rs)) / sqrt(2);
        end
        s = filter(h, 1, s);
    otherwise
        error('ch_apply: unknown fading %s', C.fading);
end
s = s .* exp(1j * 2 * pi * C.cfo_hz * n / P.fs);

P_sig = mean(abs(s(frame_rng)).^2);
info.P_sig = P_sig;
z_tot = zeros(N, 1);
on_tot = false(N, 1);
info.intf = struct('type', {}, 'sir_db', {}, 'sir_frame_avg_db', {}, 'on_fraction', {});
for k = 1:numel(C.intf)
    [z, ii, on_k] = intf_generate(N, P, C.intf(k), P_sig, rs, info.true_start);
    z_tot = z_tot + z;
    on_tot = on_tot | on_k;
    info.intf(k) = ii;
end
y = s + z_tot;
z_frame = z_tot(frame_rng);
on_frame = on_tot(frame_rng);
info.jammer_power_frame = mean(abs(z_frame).^2);
info.jammer_on_fraction = mean(on_frame);
if any(on_frame)
    info.jammer_power_on = mean(abs(z_frame(on_frame)).^2);
else
    info.jammer_power_on = 0;
end

if C.pn_linewidth_hz > 0
    phi = cumsum(sqrt(2 * pi * C.pn_linewidth_hz / P.fs) * randn(rs, N, 1));
    y = y .* exp(1j * phi);
end

info.noise_var = 0;
if isfinite(C.snr_db)
    info.noise_var = P_sig / 10^(C.snr_db / 10);
    y = y + sqrt(info.noise_var / 2) * (randn(rs, N, 1) + 1j * randn(rs, N, 1));
end

if C.iq_amp_db ~= 0 || C.iq_phase_deg ~= 0
    g = 10^(C.iq_amp_db / 20);
    ph = C.iq_phase_deg * pi / 180;
    mu = (1 + g * exp(-1j * ph)) / 2;
    nu = (1 - g * exp(1j * ph)) / 2;
    y = mu * y + nu * conj(y);
end
y = y + C.dc;
info.noise_range = 1 : C.lead - 200;               % Frame-free segment (for the offline trigger)
end

function C = fill_defaults(C)
d = struct('lead', 12000, 'tail', 3000, 'fading', 'none', 'tdl_delays_s', [0 1e-6 2e-6], ...
    'tdl_gains_db', [0 -3 -6], 'cfo_hz', 0, 'pn_linewidth_hz', 0, 'intf', struct('type', 'none'), ...
    'snr_db', Inf, 'iq_amp_db', 0, 'iq_phase_deg', 0, 'dc', 0);
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(C, fn{i}) || isempty(C.(fn{i}))
        C.(fn{i}) = d.(fn{i});
    end
end
end
