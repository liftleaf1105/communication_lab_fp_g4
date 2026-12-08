function grid = eval_make_grid(types, sirs, base_intf, snr_db, base_ch)
% EVAL_MAKE_GRID: Condition list = every interference type x every SIR, plus one 'none' entry.
%   types     : e.g. {'tone', 'narrowband', 'ofdm', 'pulsed', 'awgn'}
%   sirs      : SIR values in dB
%   base_intf : struct of extra interferer settings per type, e.g. base_intf.tone.f_off = 3e3
%   snr_db    : SNR for every condition (Inf = REC keeps the capture SNR / SIM noiseless)
%   base_ch   : (SIM only) channel settings shared by all conditions (fading, cfo_hz, ...)
% The result works for eval_run_rec (uses .intf/.snr_db) and eval_run_sim (uses .ch).
if nargin < 3 || isempty(base_intf), base_intf = struct(); end
if nargin < 4 || isempty(snr_db), snr_db = Inf; end
if nargin < 5 || isempty(base_ch), base_ch = struct(); end

grid = struct('label', {}, 'intf', {}, 'snr_db', {}, 'ch', {});
grid(1) = make_entry('none', struct('type', 'none', 'sir_db', Inf), snr_db, base_ch);
for t = 1:numel(types)
    for s = 1:numel(sirs)
        I = struct('type', types{t}, 'sir_db', sirs(s));
        if isfield(base_intf, types{t})
            extra = base_intf.(types{t});
            fn = fieldnames(extra);
            for i = 1:numel(fn)
                I.(fn{i}) = extra.(fn{i});
            end
        end
        grid(end+1) = make_entry(sprintf('%s_sir%+g', types{t}, sirs(s)), I, snr_db, base_ch); %#ok<AGROW>
    end
end
end

function e = make_entry(label, I, snr_db, base_ch)
ch = base_ch;
ch.intf = I;
ch.snr_db = snr_db;
e = struct('label', string(label), 'intf', I, 'snr_db', snr_db, 'ch', ch);
end
