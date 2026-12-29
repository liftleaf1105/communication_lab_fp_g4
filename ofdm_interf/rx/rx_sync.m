function S = rx_sync(r, g, P)
% RX_SYNC: Frame synchronization of Lab 5 (capture_frame_x steps 4a, 4b, 5), now offline.
%   r : received window (complex column)
%   g : trigger index in r (first sample above the gate), or [] to search the whole window
% Steps (unchanged): coarse CFO from the strongest lag-16 STS correlation near the trigger,
% search over the fs/16 ambiguity, two-peak LTS matched filter mf(n) + mf(n+64), then checks.
% Unlike Lab 5, a failed check does NOT trigger a retransmission: it is only reported.
r = double(r(:));
N = length(r);
num_ofdm_sym = P.num_ofdm_sym;
N_sym = P.N_sym;
fs = P.fs;
h_lts = conj(flipud(P.LTS_time(33:96)));          % Matched filter: one 64-sample LTS symbol

S = rx_sync_checks(r, NaN, P);                    % Empty result (all checks failed)
S.f_coarse = NaN;
S.peak_ratio = 0;
S.g = g;

% 4a. Coarse CFO from the STS: strongest lag-16 correlation (128-sample window) near the trigger
if isempty(g)
    lo = 1;
    hi = N - 16 - 127;
else
    lo = max(1, g - (320 + num_ofdm_sym * N_sym + 200));   % Search a whole frame before the trigger
    hi = min(N - 16 - 127, g + (320 + num_ofdm_sym * N_sym + 200));   % And one frame after (covers B210 TX turn-on transient)
end
if hi < lo
    return;
end
a = conj(r(lo : hi + 127)) .* r(lo + 16 : hi + 127 + 16);
Pc = movsum(a, [0 127]);
Pc = Pc(1 : hi - lo + 1);                         % Keep only full 128-sample windows
[~, ip] = max(abs(Pc));
f1 = angle(Pc(ip)) * fs / (2 * pi * 16);          % Ambiguous by multiples of fs/16

% 4b. Resolve the ambiguity and find the timing: keep the branch with the largest mf(n) + mf(n+64)
n = (0:N-1)';
peak_val = -1;
for m = -2:2
    f_try = f1 + m * fs / 16;
    mfo = abs(filter(h_lts, 1, r .* exp(-1j * 2 * pi * f_try * n / fs)));
    T_try = mfo(1:end-64) + mfo(65:end);
    [pk_try, n_try] = max(T_try);
    if pk_try > peak_val
        peak_val = pk_try;
        n_pk = n_try;
        T = T_try;
        f_cap = f_try;
    end
end
s = n_pk - 255;                                   % 1st LTS symbol ends 255 samples after the frame start

% 5. Checks at the detected start
S = rx_sync_checks(r, s, P);
S.f_coarse = f_cap;
S.peak_ratio = peak_val / median(T);
S.g = g;
S.sync_ok = S.in_buffer && S.peak_ratio > P.sync.ratio_min && S.lts_sim > P.sync.lts_sim_min;
end
