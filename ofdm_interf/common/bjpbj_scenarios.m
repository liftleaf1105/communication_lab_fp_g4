function S = bjpbj_scenarios(P, ext)
% BJPBJ_SCENARIOS: Single definition of the Week 14 barrage (BJ) and partial-band (PBJ) jammers.
% SIM, REC and RF (TX-injected) all take their interferer from here, so the three result
% categories use identical interference definitions.
%   S(k).name   : 'BJ' | 'PBJ_narrow' | 'PBJ_half'
%   S(k).intf   : struct for intf_generate (type, f_off, bw); sir_db is added by the caller
%   S(k).Nb     : number of FFT bins (of N_fft) the jammer power is spread over
%   S(k).rho    : fraction of the 48 DATA tones inside the jammed band
%   S(k).pilot_hit : number of the 4 pilots inside the jammed band
% SIR = frame-average desired power / in-burst interference power (same band-independent
% definition for every scenario, so BJ and PBJ have equal total interference power).
% ext = true returns the offline-only Sweep / AJ / Random scenarios instead (SIM and REC only;
% the RF scripts call bjpbj_scenarios(P) and keep BJ / PBJ). For them Nb, rho and pilot_hit
% describe the band reached over time (Sweep: instantaneous Nb; Random: expected Nb = duty * 52).
if nargin < 1 || isempty(P)
    P = ofdm_config();
end
if nargin < 2 || isempty(ext)
    ext = false;
end
df = P.fs / P.N_fft;                                  % 15.625 kHz

S = struct('name', {}, 'intf', {}, 'Nb', {}, 'rho', {}, 'pilot_hit', {}, 'hit_subc', {});
if ext
    % Sweep (Schosser et al. Sec. III-C-2): 100 kHz noise (= PBJ_narrow width), centre swept over the
    % 52 active subcarriers (812.5 kHz) once per 1000 samples (1 ms, 65 kHz per OFDM symbol)
    S(1) = make(P, df, 'Sweep', struct('type', 'sweep', 'f_off', 0, 'bw', 100e3, 'sweep_bw', 52 * df, ...
        'period', 1000), 100e3 / df, true(size(P.data_subc)), true(1, 4));
    % AJ (Kaplan thesis Sec. 4.5.3, scenario AJ2 on the N = 52 active subcarriers): d = sqrt(2/3) on
    % -26..-14, sqrt(4/3) on -13..-1, 0 elsewhere -> rho = 0.5, ||d||^2 = N rho = 26
    d = zeros(P.N_fft, 1);
    d((-26:-14) + 33) = sqrt(2/3);
    d((-13:-1) + 33) = sqrt(4/3);
    S(2) = make(P, df, 'AJ', struct('type', 'arbitrary', 'mask', d), sum(d > 0), d(P.data_idx) > 0, d(P.pilot_idx) > 0);
    % Random (Yun et al. Sec. VI-A, Eq. 4): each active subcarrier jammed with probability 0.25 per symbol
    S(3) = make(P, df, 'Random', struct('type', 'random', 'duty', 0.25), 0.25 * 52, ...
        true(size(P.data_subc)), true(1, 4));
    return;
end
S(1) = make(P, df, 'BJ', struct('type', 'awgn'), P.N_fft, true(size(P.data_subc)), true(1, 4));

% PBJ-narrow: ~7 data tones on the positive side, between pilots +7 and +21 (pilots NOT hit)
f_off = 218.75e3; bw = 100e3;
S(2) = band(P, df, 'PBJ_narrow', f_off, bw);

% PBJ-half: the whole negative half of the band (24 data tones; pilots -21 and -7 ARE hit)
f_off = -203.125e3; bw = 406.25e3;
S(3) = band(P, df, 'PBJ_half', f_off, bw);
end

function e = band(P, df, name, f_off, bw)
fd = P.data_subc * df;
fp = (P.pilot_idx - 33) * df;
hit = abs(fd - f_off) <= bw / 2;
ph = abs(fp - f_off) <= bw / 2;
e = make(P, df, name, struct('type', 'narrowband', 'f_off', f_off, 'bw', bw), bw / df, hit, ph);
end

function e = make(P, df, name, intf, Nb, hit, ph)
e = struct('name', string(name), 'intf', intf, 'Nb', Nb, 'rho', mean(hit(:)), ...
    'pilot_hit', sum(ph), 'hit_subc', P.data_subc(hit(:)));
end
