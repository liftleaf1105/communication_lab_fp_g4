function grid = bjpbj_grid(S, sirs, snr_db, base_ch)
% BJPBJ_GRID: Condition list for SIM / REC = one 'none' entry + every scenario x every SIR.
% Works with eval_run_sim (uses .ch) and eval_run_rec (uses .intf / .snr_db).
%   labels: 'none', 'BJ_sir+10', 'PBJ_half_sir-5', ...  (scenario name = text before '_sir')
if nargin < 3 || isempty(snr_db), snr_db = Inf; end
if nargin < 4 || isempty(base_ch), base_ch = struct(); end
grid = struct('label', {}, 'intf', {}, 'snr_db', {}, 'ch', {});
grid(1) = entry('none', struct('type', 'none', 'sir_db', Inf), snr_db, base_ch);
for s = 1:numel(S)
    for k = 1:numel(sirs)
        I = S(s).intf;
        I.sir_db = sirs(k);
        grid(end+1) = entry(sprintf('%s_sir%+g', S(s).name, sirs(k)), I, snr_db, base_ch); %#ok<AGROW>
    end
end
end

function e = entry(label, I, snr_db, base_ch)
ch = base_ch;
ch.intf = I;
ch.snr_db = snr_db;
e = struct('label', string(label), 'intf', I, 'snr_db', snr_db, 'ch', ch);
end
