function run_46_sweep_speed_rf_acquire(resume, dry_run, skip_prompt)
% RUN_46_SWEEP_SPEED_RF_ACQUIRE: Dual-TX OTA (4-QAM) Sweep-Speed Phase Transition Study.
% Sweeps period T_sw across T_u = 64 us and T_frame = 8.32 ms:
%   T_sw = [20 us, 50 us, 100 us, 250 us, 1 ms, 20 ms] (period = [20, 50, 100, 250, 1000, 20000] samples)
% Tested at Nominal SIR = +5 dB (sync-rate transition) and +10 dB (BER phase transition), plus pre/post controls.
% Total: 12 jammed + 2 controls = 14 sessions (~8 min). Safety defaults: dry_run = true, skip_prompt = false.
if nargin < 1 || isempty(resume),      resume = false; end
if nargin < 2 || isempty(dry_run),     dry_run = true; end
if nargin < 3 || isempty(skip_prompt), skip_prompt = false; end

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('sweep_speed_4qam');

M = 4;
n_frames = 100;
cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');
P = ofdm_config('M', M);
S_ext = bjpbj_scenarios(P, true);
I_sw_base = S_ext(1).intf;                                % bw=100k, sweep_bw=812.5k, f_off=0

periods = [20, 50, 100, 250, 1000, 20000];                % samples at fs = 1 MHz -> us
sirs = [5, 10];
L = struct('name', {}, 'period', {}, 'intf', {}, 'sir', {}, 'seed0', {});
for p_i = 1:numel(periods)
    per = periods(p_i);
    for s_i = 1:numel(sirs)
        I = I_sw_base;
        I.period = per;
        I.sir_db = sirs(s_i);
        nm = sprintf('Sweep_T%05dus', per);
        L(end+1) = struct('name', nm, 'period', per, 'intf', I, 'sir', sirs(s_i), ...
            'seed0', 1460000 + p_i*1000 + s_i*100); %#ok<AGROW>
    end
end
L = L(randperm(RandStream('mt19937ar', 'Seed', 460), numel(L)));

fprintf('\nSweep-Speed Phase Transition OTA Plan (4-QAM): %d jammed + 2 controls = %d sessions (~%.1f min)\n', ...
    numel(L), numel(L) + 2, (numel(L) + 2) * 34 / 60);
for i = 1:numel(L)
    fprintf('  %2d  dualtx_%-14s  T_sw=%5d us  SIR=%+3g dB  seed0 %d\n', ...
        i, L(i).name, L(i).period, L(i).sir, L(i).seed0);
end
if dry_run
    disp('dry_run = true: nothing transmitted.');
    return;
end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

t0 = tic;
fprintf('=== [SweepSpeed] ctrl_pre (%s)\n', char(datetime('now')));
lg = one_session('ctrl_pre_sweepspeed_4qam', cond, [], 1460800, n_frames, M, hw, data_dir, resume);
pk_ref = lg.noise_pk;

for i = 1:numel(L)
    c = cond;
    c.intf_type = L(i).name;
    c.skip_prompt = skip_prompt;
    lbl = sprintf('dualtx_%s_sir%+g_4qam', L(i).name, L(i).sir);
    fprintf('=== [SweepSpeed] %d/%d: %s (%s, %.0f s elapsed)\n', i, numel(L), lbl, char(datetime('now')), toc(t0));
    rows = checked_session(lbl, c, L(i).intf, L(i).seed0, n_frames, M, hw, data_dir, pk_ref, resume);
    lg = [lg, rows]; %#ok<AGROW>
end

fprintf('=== [SweepSpeed] ctrl_post (%s)\n', char(datetime('now')));
rows_p = checked_session('ctrl_post_sweepspeed_4qam', cond, [], 1460900, n_frames, M, hw, data_dir, pk_ref, resume);
lg = [lg, rows_p];

stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_sweepspeed_%s.csv', stamp)));
fprintf('=== [SweepSpeed] ALL %d SESSIONS DONE in %.0f s ===\n', numel(L) + 2, toc(t0));
end

function rows = checked_session(label, c, I, seed0, n_frames, M, hw, data_dir, pk_ref, resume)
rows = struct('label', {}, 'file', {}, 'noise_pk', {}, 'n_no_trigger', {}, 'attempt', {}, 'flagged', {});
for attempt = 1:2
    row = one_session(label, c, I, seed0, n_frames, M, hw, data_dir, resume && attempt == 1);
    row.attempt = attempt;
    row.flagged = row.noise_pk > 2 * pk_ref || row.n_no_trigger > 5;
    rows(end+1) = row; %#ok<AGROW>
    if ~row.flagged || attempt == 2
        return;
    end
    rej_dir = fullfile(data_dir, 'rejected');
    if ~exist(rej_dir, 'dir'), mkdir(rej_dir); end
    movefile(row.file, rej_dir);
    fprintf('  idle-noise peak %.3g (ref %.3g), %d no_trigger: re-recording...\n', ...
        row.noise_pk, pk_ref, row.n_no_trigger);
end
end

function row = one_session(label, c, I, seed0, n_frames, M, hw, data_dir, resume)
old = dir(fullfile(data_dir, ['RF_' label '_*.mat']));
if resume && ~isempty(old)
    file = fullfile(old(end).folder, old(end).name);
    fprintf('  resume: %s already captured, skipped\n', old(end).name);
else
    for tries = 1:4
        try
            file = acq_session(struct('label', label, 'condition', c, 'n_frames', n_frames, 'seed0', seed0, ...
                'M', M, 'hw', hw, 'out_dir', data_dir, 'txinj', I));
            break;
        catch ME
            if tries == 4 || ~contains(ME.message, 'not found by findsdru')
                rethrow(ME);
            end
            fprintf('  %s: B210 not found, retrying in 15 s (try %d/4)\n', label, tries);
            pause(15);
        end
    end
end
Sx = load(file, 'meta', 'recs');
row = struct('label', string(label), 'file', string(file), 'noise_pk', Sx.meta.noise_pk, ...
    'n_no_trigger', sum(string({Sx.recs.outcome}) == "no_trigger"), 'attempt', 1, 'flagged', false);
end
