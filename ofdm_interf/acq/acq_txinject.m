function [x, info] = acq_txinject(frame, P, intf, seed)
% ACQ_TXINJECT: Adds a digital interferer to the transmitted buffer (RF measurement, "TX-injected").
% The signal level stays exactly as in the clean frame (peak 0.7); the interferer is added on top.
% If the sum would exceed the DAC range, the whole buffer is backed off and the back-off is logged,
% because a back-off also lowers the SNR against the receiver noise.
% Limitation: the interferer shares the desired signal's channel and carrier offset, unlike an
% independent over-the-air interferer.
rs = RandStream('mt19937ar', 'Seed', seed);
frame = frame(:);
N = length(frame);
s0 = P.n_pad + 1;
frame_rng = s0 : s0 + P.frame_len - 1;
P_ref = mean(abs(frame(frame_rng)).^2);
x = frame;
info.intf = struct('type', {}, 'sir_db', {}, 'sir_frame_avg_db', {}, 'on_fraction', {});
for k = 1:numel(intf)
    [z, ii] = intf_generate(N, P, intf(k), P_ref, rs, s0);
    x = x + z;
    info.intf(k) = ii;
end
pk = max(max(abs(real(x))), max(abs(imag(x))));
info.backoff_db = 0;
if pk > 0.99
    info.backoff_db = 20 * log10(pk / 0.99);
    x = x * (0.99 / pk);
end
end
