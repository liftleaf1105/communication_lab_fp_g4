function S = bjpbj_scenarios(P)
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
if nargin < 1 || isempty(P)
    P = ofdm_config();
end
df = P.fs / P.N_fft;                                  % 15.625 kHz

S = struct('name', {}, 'intf', {}, 'Nb', {}, 'rho', {}, 'pilot_hit', {}, 'hit_subc', {});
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
