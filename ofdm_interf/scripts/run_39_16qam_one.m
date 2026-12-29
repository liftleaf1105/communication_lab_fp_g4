function run_39_16qam_one(type_name, resume, dry_run, skip_prompt)
% RUN_39_16QAM_ONE: Capture ONE 16-QAM jamming type on USRP-2901 dual-TX -> USRP-2920 RX (~3 min).
% Lets you run the 7 jamming types independently during clean 905 MHz windows, then evaluate all
% captured types together with `run_39b_16qam_rf_eval`.
%
% Usage (dry_run defaults to true: a call only prints the plan and transmits nothing):
%   run_39_16qam_one('BJ')                      % print the plan: ctrl_pre + BJ [5 10 15 20] dB + ctrl_post
%   run_39_16qam_one('BJ', false, false)        % transmit (~3 min); type YES before each jammed session
%   run_39_16qam_one('BJ', false, false, true)  % transmit without the per-session prompt (approved batch)
%   run_39_16qam_one('BJ', true, false)         % resume = true: skip files already captured for this type
% Types: 'BJ' | 'PBJ_narrow' | 'PBJ_half' | 'Sweep' | 'AJ' | 'Random' (5 10 15 20 dB) | 'Pulse' (0 5 10 15 dB)
if nargin < 2 || isempty(resume),  resume = false; end
if nargin < 3 || isempty(dry_run), dry_run = true; end        % default: print the plan only, transmit nothing
if nargin < 4 || isempty(skip_prompt), skip_prompt = false; end   % default: type YES before each jammed session

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('all_jammers_16qam');

M = 16;
n_frames = 100;
cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');

P = ofdm_config('M', M);
S_bj = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);

catalog = {
    'BJ',         S_bj(1),  [5 10 15 20], 1200000
    'PBJ_narrow', S_bj(2),  [5 10 15 20], 1210000
    'PBJ_half',   S_bj(3),  [5 10 15 20], 1240000
    'Pulse',      S_pul(1), [0  5 10 15], 1220000
    'Sweep',      S_ext(1), [5 10 15 20], 1230000
    'AJ',         S_ext(2), [5 10 15 20], 1250000
    'Random',     S_ext(3), [5 10 15 20], 1260000
};

idx = find(strcmpi(catalog(:, 1), char(type_name)), 1);
if isempty(idx)
    error('run_39_16qam_one: unknown type "%s". Valid: %s', char(type_name), strjoin(catalog(:, 1), ', '));
end
sc_name = catalog{idx, 1};
scn = catalog{idx, 2};
sirs_p = catalog{idx, 3};
base_sd = catalog{idx, 4};

L = struct('name', {}, 'intf', {}, 'sir', {}, 'seed0', {});
for k = 1:numel(sirs_p)
    L(k) = struct('name', scn.name, 'intf', scn.intf, 'sir', sirs_p(k), 'seed0', base_sd + 1000 * k);
end
L = L(randperm(RandStream('mt19937ar', 'Seed', 390 + idx), numel(L)));

lbl_pre  = sprintf('ctrl_pre_%s_%dqam', sc_name, M);
lbl_post = sprintf('ctrl_post_%s_%dqam', sc_name, M);
fprintf('\n16-QAM Single-Type OTA Plan [%s]: %d jammed + 2 controls = %d sessions (~%.1f min)\n', ...
    sc_name, numel(L), numel(L) + 2, (numel(L) + 2) * 32 / 60);
fprintf('  0  %-28s seed0 %d\n', lbl_pre, base_sd + 800);
for i = 1:numel(L)
    fprintf('  %d  dualtx_%s_sir%+g_16qam   seed0 %d\n', i, L(i).name, L(i).sir, L(i).seed0);
end
fprintf('  %d  %-28s seed0 %d\n', numel(L) + 1, lbl_post, base_sd + 900);

if dry_run
    disp('dry_run = true: nothing transmitted.');
    return;
end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

t0 = tic;
fprintf('=== [%s] ctrl_pre (%s)\n', sc_name, char(datetime('now')));
lg = one_session(lbl_pre, cond, [], base_sd + 800, n_frames, M, hw, data_dir, resume);
pk_ref = lg.noise_pk;
r_pre_chk = eval_process_rf(char(lg.file), {'practical'});
pre_sync = r_pre_chk(1).A.sync_rate;
pre_mer  = r_pre_chk(1).A.mer_db;
fprintf('ctrl_pre check: idle-noise peak=%.3g | no_trigger=%d | sync=%.2f | MER=%.2f dB\n', ...
    pk_ref, lg.n_no_trigger, pre_sync, pre_mer);
if lg.n_no_trigger > 2 || pk_ref > 3e-3 || pre_sync < 0.985 || ~(isfinite(pre_mer) && pre_mer >= 20)
    rej_dir = fullfile(data_dir, 'rejected');
    if ~exist(rej_dir, 'dir'), mkdir(rej_dir); end
    movefile(lg.file, rej_dir);
    error('run_39_16qam_one:noisyPre', ...
        'ctrl_pre failed quality gate (sync=%.2f, MER=%.2f dB, peak=%.3g — 905 MHz busy!). Moved to rejected/ and stopped early.', ...
        pre_sync, pre_mer, pk_ref);
end

for i = 1:numel(L)
    I = L(i).intf;
    I.sir_db = L(i).sir;
    c = cond;
    c.intf_type = char(L(i).name);
    c.skip_prompt = skip_prompt;
    lbl = sprintf('dualtx_%s_sir%+g_%dqam', L(i).name, L(i).sir, M);
    fprintf('=== [%s] %d/%d: %s (%s, %.0f s elapsed)\n', sc_name, i, numel(L), lbl, char(datetime('now')), toc(t0));
    rows = checked_session(lbl, c, I, L(i).seed0, n_frames, M, hw, data_dir, pk_ref, resume);
    lg = [lg, rows]; %#ok<AGROW>
    if numel(rows) >= 2 && rows(end).noise_pk > 2 * pk_ref
        error('run_39_16qam_one:externalInterference', ...
            'Session %s still noisy (peak %.3g > 2x ref %.3g). Re-run with resume=true once 905 MHz clears.', ...
            rows(end).label, rows(end).noise_pk, pk_ref);
    end
end

fprintf('=== [%s] ctrl_post (%s)\n', sc_name, char(datetime('now')));
rows_p = checked_session(lbl_post, cond, [], base_sd + 900, n_frames, M, hw, data_dir, pk_ref, resume);
lg = [lg, rows_p];

stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_%s_%s.csv', sc_name, stamp)));

% Quick instant sanity check on this type's ctrl_pre vs ctrl_post
r_pre  = eval_process_rf(char(lg(1).file), {'practical'});
r_post = eval_process_rf(char(rows_p(end).file), {'practical'});
mer_diff = abs(r_pre(1).A.mer_db - r_post(1).A.mer_db);
ok_ctrl = mer_diff <= 1.0 && r_pre(1).A.sync_rate >= 0.99 && r_post(1).A.sync_rate >= 0.99;
fprintf('\n=== [%s] DONE in %.0f s | ctrl MER: pre=%.2f, post=%.2f dB (diff=%.2f dB) | sync: %.2f / %.2f -> %s ===\n', ...
    sc_name, toc(t0), r_pre(1).A.mer_db, r_post(1).A.mer_db, mer_diff, ...
    r_pre(1).A.sync_rate, r_post(1).A.sync_rate, ternary(ok_ctrl, 'PASS (valid)', 'DRIFT/CHECK'));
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

function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
