function [x, info, z_out] = acq_txinject(frame, P, intf, seed, separate_channels)
% ACQ_TXINJECT: Generates and adds a digital interferer to the transmitted buffer.
%   separate_channels = false (default, legacy single-TX): returns summed x = frame + z, backed off
%     only if max(|Re(x)|, |Im(x)|) > 0.99.
%   separate_channels = true (dual_tx_2901): returns [frame, z] backed off jointly ONLY if either
%     individual DAC channel exceeds 0.99 (no unnecessary back-off from the sum peak).
% In both modes, signal and jammer are scaled by the same factor so digital SIR is preserved.
if nargin < 5 || isempty(separate_channels)
    separate_channels = false;
end
rs = RandStream('mt19937ar', 'Seed', seed);
frame = frame(:);
N = length(frame);
s0 = P.n_pad + 1;
frame_rng = s0 : s0 + P.frame_len - 1;
P_ref = mean(abs(frame(frame_rng)).^2);
info.signal_power_frame = P_ref;
z_tot = zeros(N, 1);
on_tot = false(N, 1);
info.intf = struct('type', {}, 'sir_db', {}, 'sir_frame_avg_db', {}, 'on_fraction', {});
for k = 1:numel(intf)
    [z, ii, on_k] = intf_generate(N, P, intf(k), P_ref, rs, s0);
    z_tot = z_tot + z;
    on_tot = on_tot | on_k;
    info.intf(k) = ii;
end
z_frame = z_tot(frame_rng);
on_frame = on_tot(frame_rng);
info.jammer_power_frame = mean(abs(z_frame).^2);
info.jammer_on_fraction = mean(on_frame);
if any(on_frame)
    info.jammer_power_on = mean(abs(z_frame(on_frame)).^2);
else
    info.jammer_power_on = 0;
end
if separate_channels
    x = [frame, z_tot];
    pk = max([abs(real(x(:))); abs(imag(x(:)))]);
else
    x = frame + z_tot;
    pk = max(max(abs(real(x))), max(abs(imag(x))));
end
info.backoff_db = 0;
if pk > 0.99
    info.backoff_db = 20 * log10(pk / 0.99);
    x = x * (0.99 / pk);
end
scale_p = 10^(-info.backoff_db / 10);
info.signal_power_after_backoff = info.signal_power_frame * scale_p;
info.jammer_power_after_backoff = info.jammer_power_frame * scale_p;
info.jammer_power_on_after_backoff = info.jammer_power_on * scale_p;
if nargout >= 3
    if separate_channels
        z_out = x(:, 2);
    else
        z_out = z_tot * (10^(-info.backoff_db / 20));
    end
end
end
