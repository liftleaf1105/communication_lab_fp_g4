%% run_39_16qam_rf_acquire: 2901 dual-TX 16-QAM OFDM with BJ / PBJ_narrow / Pulse / Sweep, 2920 RX.
% Focused 16-QAM OTA study (16 jammed + 3 clean controls = 19 sessions, ~14-15 min):
%   - BJ         : nominal SIR [5 10 15 20] dB (seeds 1201000..1204000)
%   - PBJ_narrow : nominal SIR [5 10 15 20] dB (seeds 1211000..1214000)
%   - Pulse      : nominal SIR [0  5 10 15] dB (seeds 1221000..1224000; frame-avg 10..25 dB)
%   - Sweep      : nominal SIR [5 10 15 20] dB (seeds 1231000..1234000)
%   - Controls   : ctrl_pre (1280000), ctrl_mid (1285000), ctrl_post (1290000)
% All points have 0 dB DAC back-off. Shuffled with fixed seed 39. Saves to data/all_jammers_16qam/.
% Defaults to dry_run = true (transmits nothing). Caller sets dry_run = false (and skip_prompt = true).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('all_jammers_16qam');

if ~exist('dry_run', 'var'), dry_run = true; end
if ~exist('skip_prompt', 'var'), skip_prompt = false; end
if ~exist('resume', 'var'), resume = false; end
M = 16;
n_frames = 100;
sec_per_session = 47;

cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');

P = ofdm_config('M', M);
S_bj = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);

plan_spec = {
    S_bj(1),  [5 10 15 20], 1200000   % BJ
    S_bj(2),  [5 10 15 20], 1210000   % PBJ_narrow
    S_pul(1), [0  5 10 15], 1220000   % Pulse
    S_ext(1), [5 10 15 20], 1230000   % Sweep
};

L = struct('name', {}, 'intf', {}, 'sir', {}, 'seed0', {});
for p_idx = 1:size(plan_spec, 1)
    scn = plan_spec{p_idx, 1};
    sirs_p = plan_spec{p_idx, 2};
    base_sd = plan_spec{p_idx, 3};
    for k = 1:numel(sirs_p)
        L(end+1) = struct('name', scn.name, 'intf', scn.intf, 'sir', sirs_p(k), 'seed0', base_sd + 1000 * k); %#ok<SAGROW>
    end
end
L = L(randperm(RandStream('mt19937ar', 'Seed', 39), numel(L)));
n_mid = ceil(numel(L) / 2);

fprintf('16-QAM OTA Plan: %d jammed + 3 controls (%d total), %d frames each, about %.1f min\n', ...
    numel(L), numel(L) + 3, n_frames, (numel(L) + 3) * sec_per_session / 60);
fprintf('   0  ctrl_pre_16qam      seed0 %d\n', 1280000);
for i = 1:numel(L)
    fprintf('  %2d  %-10s SIR %+3g dB  seed0 %d\n', i, L(i).name, L(i).sir, L(i).seed0);
    if i == n_mid
        fprintf('      ctrl_mid_16qam      seed0 %d\n', 1285000);
    end
end
fprintf('      ctrl_post_16qam     seed0 %d\n', 1290000);

if dry_run
    disp('dry_run = true: nothing transmitted.');
else
    if ~exist(data_dir, 'dir'), mkdir(data_dir); end
    t0 = tic;
    fprintf('=== SESSION ctrl_pre (%s)\n', char(datetime('now')));
    lg = one_session(sprintf('ctrl_pre_%dqam', M), cond, [], 1280000, n_frames, M, hw, data_dir, resume);
    pk_ref = lg.noise_pk;
    fprintf('Reference idle-noise peak %.3g\n', pk_ref);
    for i = 1:numel(L)
        I = L(i).intf;
        I.sir_db = L(i).sir;
        c = cond;
        c.intf_type = char(L(i).name);
        c.skip_prompt = skip_prompt;
        lbl = sprintf('dualtx_%s_sir%+g_%dqam', L(i).name, L(i).sir, M);
        fprintf('=== SESSION %d/%d: %s (%s, %.0f s elapsed)\n', i, numel(L), lbl, char(datetime('now')), toc(t0));
        rows = checked_session(lbl, c, I, L(i).seed0, n_frames, M, hw, data_dir, pk_ref, resume);
        lg = [lg, rows];
        abort_if_noisy(rows, pk_ref, lg, data_dir);
        if i == n_mid
            fprintf('=== SESSION ctrl_mid (%s)\n', char(datetime('now')));
            rows_m = checked_session(sprintf('ctrl_mid_%dqam', M), cond, [], 1285000, n_frames, M, hw, data_dir, pk_ref, resume);
            lg = [lg, rows_m];
            abort_if_noisy(rows_m, pk_ref, lg, data_dir);
        end
    end
    fprintf('=== SESSION ctrl_post (%s)\n', char(datetime('now')));
    rows_p = checked_session(sprintf('ctrl_post_%dqam', M), cond, [], 1290000, n_frames, M, hw, data_dir, pk_ref, resume);
    lg = [lg, rows_p];
    abort_if_noisy(rows_p, pk_ref, lg, data_dir);

    stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_%s.csv', stamp)));
    fprintf('=== run_39 done: %d recordings in %.0f s, %d flagged\n', numel(lg), toc(t0), sum([lg.flagged]));
end

function abort_if_noisy(rows, pk_ref, lg, data_dir) %#ok<DEFNU>
last_row = rows(end);
if numel(rows) >= 2 && last_row.noise_pk > 2 * pk_ref
    stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_aborted_%s.csv', stamp)));
    error('run_39_16qam_rf_acquire:externalInterference', ...
        'Session %s still had idle-noise peak %.3g (> 2x ref %.3g) after re-record. Stopping.', ...
        last_row.label, last_row.noise_pk, pk_ref);
end
end

function rows = checked_session(label, c, I, seed0, n_frames, M, hw, data_dir, pk_ref, resume) %#ok<DEFNU>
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
    fprintf('  idle-noise peak %.3g (ref %.3g), %d no_trigger: external 905 MHz activity suspected, re-recording\n', ...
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
            fprintf('  %s: radio not found (%s), retrying in 15 s (try %d/4)\n', label, ME.message, tries);
            pause(15);
        end
    end
end
Sx = load(file, 'meta', 'recs');
row = struct('label', string(label), 'file', string(file), 'noise_pk', Sx.meta.noise_pk, ...
    'n_no_trigger', sum(string({Sx.recs.outcome}) == "no_trigger"), 'attempt', 1, 'flagged', false);
end
