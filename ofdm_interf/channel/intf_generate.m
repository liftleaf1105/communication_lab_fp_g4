function [z, info, on] = intf_generate(N, P, I, P_ref, rs, frame_start)
% INTF_GENERATE: Interference waveform of N samples, scaled to a given SIR.
%   P_ref       : desired-signal power over the frame (same reference used for SNR)
%   rs          : RandStream (reproducible)
%   frame_start : index of the first STS sample (for time-overlap windows)
% I.type      : 'none' | 'awgn' (wideband noise) | 'tone' (CW) | 'narrowband' (band-limited noise)
%               | 'ofdm' (co-channel OFDM with the same numerology) | 'pulsed' (on/off gated noise or tone)
% I.sir_db    : in-burst SIR = P_ref / interference power while the interferer is on
% I.f_off     : frequency offset of the interferer from the carrier (Hz)          [tone, narrowband, ofdm, pulsed-tone]
% I.bw        : occupied bandwidth (Hz)                                            [narrowband]
% I.duty, I.period : on-fraction and period in samples                             [pulsed]
% I.pulse_base: 'noise' or 'tone'                                                  [pulsed]
% I.active    : 'all' | 'preamble' | 'payload' | [a b] samples relative to frame_start (time overlap)
fs = P.fs;
n = (0:N-1)';
I = fill_defaults(I);

on = true(N, 1);
switch lower(I.type)
    case 'none'
        z = zeros(N, 1);
        on = false(N, 1);
        info = struct('type', "none", 'sir_db', Inf, 'sir_frame_avg_db', Inf, 'on_fraction', 0);
        return;
    case 'awgn'
        z = (randn(rs, N, 1) + 1j * randn(rs, N, 1)) / sqrt(2);
    case 'tone'
        z = exp(1j * (2 * pi * I.f_off * n / fs + 2 * pi * rand(rs)));
    case 'narrowband'
        w = (randn(rs, N, 1) + 1j * randn(rs, N, 1)) / sqrt(2);
        f = (0:N-1)' * fs / N;
        f(f >= fs/2) = f(f >= fs/2) - fs;
        mask = abs(f - I.f_off) <= I.bw / 2;
        z = ifft(fft(w) .* mask);
    case 'ofdm'
        K = ceil(N / P.N_sym) + 2;
        q = ((2 * randi(rs, [0 1], 52, K) - 1) + 1j * (2 * randi(rs, [0 1], 52, K) - 1)) / sqrt(2);
        Xf = zeros(64, K);
        Xf(P.active_subc, :) = q;
        xt = ifft(ifftshift(Xf, 1));
        xt = [xt(end-P.N_cp+1:end, :); xt];
        z = xt(:);
        off = randi(rs, P.N_sym);                       % Random symbol alignment w.r.t. the desired frame
        z = z(off : off + N - 1) .* exp(1j * 2 * pi * I.f_off * n / fs);
    case 'pulsed'
        if strcmpi(I.pulse_base, 'tone')
            z = exp(1j * (2 * pi * I.f_off * n / fs + 2 * pi * rand(rs)));
        else
            z = (randn(rs, N, 1) + 1j * randn(rs, N, 1)) / sqrt(2);
        end
        ph = randi(rs, I.period) - 1;
        on = mod(n + ph, I.period) < round(I.duty * I.period);
        z = z .* on;
    otherwise
        error('intf_generate: unknown type %s', I.type);
end

% Time overlap with the frame
act = true(N, 1);
if ischar(I.active) || isstring(I.active)
    switch lower(string(I.active))
        case "all"
        case "preamble"
            act(:) = false;
            act(frame_start : min(N, frame_start + 319)) = true;
        case "payload"
            act(:) = false;
            act(min(N, frame_start + 320) : min(N, frame_start + P.frame_len - 1)) = true;
        otherwise
            error('intf_generate: unknown active window %s', I.active);
    end
else
    act(:) = false;
    act(max(1, frame_start + I.active(1)) : min(N, frame_start + I.active(2))) = true;
end
z = z .* act;
on = on & act;

% Scale to the in-burst SIR
P_on = mean(abs(z(on)).^2);
z = z * sqrt(P_ref / 10^(I.sir_db / 10) / P_on);

frame_rng = frame_start : min(N, frame_start + P.frame_len - 1);
frac = mean(on(frame_rng));
info = struct('type', string(I.type), 'sir_db', I.sir_db, ...
    'sir_frame_avg_db', I.sir_db - 10 * log10(max(frac, eps)), 'on_fraction', frac);
end

function I = fill_defaults(I)
d = struct('type', 'none', 'sir_db', Inf, 'f_off', 0, 'bw', 50e3, 'duty', 0.1, 'period', 1000, ...
    'pulse_base', 'noise', 'active', 'all');
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(I, fn{i}) || isempty(I.(fn{i}))
        I.(fn{i}) = d.(fn{i});
    end
end
end
