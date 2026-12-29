function run_43_targeted_rf_acquire(resume, dry_run, skip_prompt)
% RUN_43_TARGETED_RF_ACQUIRE: Dual-TX OTA (4-QAM) for Targeted & Spoofing Jamming Attacks.
% Captures:
%   - Time-selective (SIR 0, +5 dB): BJ_all, STS_only [0..159], LTS_only [160..319], Preamble_all, Payload_only
%   - Pilot-targeting (SIR +5, +10 dB): PBJ_data_only, PBJ_pilot_hit, Pilot_only
%   - Preamble Spoofing (SIR +5, +10 dB): Spoof_STS, Spoof_LTS, Spoof_Preamble (jammer transmits STS/LTS patterns!)
%   - 3 clean controls (pre, mid, post)
% Safety defaults: dry_run = true, skip_prompt = false.
if nargin < 1 || isempty(resume),      resume = false; end
if nargin < 2 || isempty(dry_run),     dry_run = true; end
if nargin < 3 || isempty(skip_prompt), skip_prompt = false; end

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('targeted_4qam');

M = 4;
n_frames = 100;
cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');
P = ofdm_config('M', M);

d_pil = zeros(P.N_fft, 1);
d_pil(P.pilot_idx) = 1;

defs = {
    'BJ_all',         struct('type', 'awgn',           'active', 'all'),                  [0 5 10 15 20 25], 1430000
    'STS_only',       struct('type', 'awgn',           'active', [0 159]),                [0 5 10 15 20 25], 1431000
    'LTS_only',       struct('type', 'awgn',           'active', [160 319]),              [0 5 10 15 20 25], 1432000
    'Preamble_all',   struct('type', 'awgn',           'active', 'preamble'),             [0 5 10 15 20 25], 1433000
    'Payload_only',   struct('type', 'awgn',           'active', 'payload'),              [0 5 10 15 20 25], 1434000
    'PBJ_data_only',  struct('type', 'narrowband',     'f_off', 218.75e3,  'bw', 100e3),  [0 5 10 15 20 25], 1435000
    'PBJ_pilot_hit',  struct('type', 'narrowband',     'f_off', 109.375e3, 'bw', 100e3),  [0 5 10 15 20 25], 1436000
    'Pilot_only',     struct('type', 'arbitrary',      'mask', d_pil),                    [0 5 10 15 20 25], 1437000
    'Spoof_STS',      struct('type', 'spoof_sts',      'active', 'all'),                  [0 5 10 15 20 25], 1438000
    'Spoof_LTS',      struct('type', 'spoof_lts',      'active', 'all'),                  [0 5 10 15 20 25], 1439000
    'Spoof_Preamble', struct('type', 'spoof_preamble', 'active', 'all'),                  [0 5 10 15 20 25], 1440000
};

L = struct('name', {}, 'intf', {}, 'sir', {}, 'seed0', {});
for i = 1:size(defs, 1)
    sirs = defs{i, 3};
    for k = 1:numel(sirs)
        L(end+1) = struct('name', defs{i, 1}, 'intf', defs{i, 2}, 'sir', sirs(k), 'seed0', defs{i, 4} + 100*k); %#ok<AGROW>
    end
end
L = L(randperm(RandStream('mt19937ar', 'Seed', 430), numel(L)));
mid_at = floor(numel(L) / 2);

fprintf('\nTargeted & Spoofing OTA Plan (4-QAM): %d jammed + 3 controls = %d sessions (~%.1f min)\n', ...
    numel(L), numel(L) + 3, (numel(L) + 3) * 34 / 60);
for i = 1:numel(L)
    fprintf('  %2d  dualtx_%-15s sir%+g dB   seed0 %d\n', i, L(i).name, L(i).sir, L(i).seed0);
end
if dry_run
    disp('dry_run = true: nothing transmitted.');
    return;
end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

t0 = tic;
fprintf('=== [Targeted] ctrl_pre (%s)\n', char(datetime('now')));
lg = one_session('ctrl_pre_targeted_4qam', cond, [], 1430800, n_frames, M, hw, data_dir, resume);
pk_ref = lg.noise_pk;

for i = 1:numel(L)
    I = L(i).intf;
    I.sir_db = L(i).sir;
    c = cond;
    c.intf_type = L(i).name;
    c.skip_prompt = skip_prompt;
    lbl = sprintf('dualtx_%s_sir%+g_4qam', L(i).name, L(i).sir);
    fprintf('=== [Targeted] %d/%d: %s (%s, %.0f s elapsed)\n', i, numel(L), lbl, char(datetime('now')), toc(t0));
    rows = checked_session(lbl, c, I, L(i).seed0, n_frames, M, hw, data_dir, pk_ref, resume);
    lg = [lg, rows]; %#ok<AGROW>
    if i == mid_at
        fprintf('=== [Targeted] ctrl_mid (%s)\n', char(datetime('now')));
        rows_m = checked_session('ctrl_mid_targeted_4qam', cond, [], 1430850, n_frames, M, hw, data_dir, pk_ref, resume);
        lg = [lg, rows_m]; %#ok<AGROW>
    end
end

fprintf('=== [Targeted] ctrl_post (%s)\n', char(datetime('now')));
rows_p = checked_session('ctrl_post_targeted_4qam', cond, [], 1430900, n_frames, M, hw, data_dir, pk_ref, resume);
lg = [lg, rows_p];

stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_targeted_%s.csv', stamp)));
fprintf('=== [Targeted] ALL %d SESSIONS DONE in %.0f s ===\n', numel(L) + 3, toc(t0));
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
