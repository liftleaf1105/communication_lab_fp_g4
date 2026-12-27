%% run_37_pulse_rf_acquire: 2901 dual-TX OFDM with Pulse jammer + BJ anchors, 2920 RX (category RF).
% Mirrors run_35_ext_rf_acquire:
%   - Pulse (10% duty, 1 ms period noise pulse) at in-burst SIR -10:5:25 dB (8 sessions, seeds 1101000..1108000)
%   - BJ anchors at 10, 15 dB with run_33 seeds (903000, 904000)
%   - Clean controls at start, middle and end (seeds 1180000, 1185000, 1190000)
%   Total: 10 jammed + 3 controls = 13 sessions, shuffled with fixed seed 37.
% Captures go to data/pulse_4qam/. By default dry_run = true (transmits nothing).
% Stop conditions (from the Pulse experiment plan):
%   - 4 consecutive findsdru failures on a session -> rethrow and stop
%   - After 1 re-record attempt, if idle-noise peak still > 2 * pk_ref -> save log and stop with error
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('pulse_4qam');

if ~exist('dry_run', 'var'), dry_run = true; end            % true: print plan only, transmit nothing
if ~exist('skip_prompt', 'var'), skip_prompt = false; end   % false: type YES before each jammed session
if ~exist('resume', 'var'), resume = false; end             % true: skip sessions already captured
M = 4;
n_frames = 100;
sirs = -10:5:25;
bjpbj_sirs = [0 5 10 15 20 25];
anchor_sirs = [10 15];
sec_per_session = 47;

cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');

P = ofdm_config('M', M);
S = pulse_scenarios(P);
B = bjpbj_scenarios(P);
L = struct('name', {}, 'intf', {}, 'sir', {}, 'seed0', {});
for k = 1:numel(sirs)
    L(end+1) = struct('name', S(1).name, 'intf', S(1).intf, 'sir', sirs(k), 'seed0', 1100000 + 1000 * k); %#ok<SAGROW>
end
s_bj = find([B.name] == "BJ", 1);
for a = anchor_sirs
    kk = (s_bj - 1) * numel(bjpbj_sirs) + find(bjpbj_sirs == a, 1);   % 903000 (10 dB), 904000 (15 dB)
    L(end+1) = struct('name', B(s_bj).name, 'intf', B(s_bj).intf, 'sir', a, 'seed0', 900000 + 1000 * kk); %#ok<SAGROW>
end
L = L(randperm(RandStream('mt19937ar', 'Seed', 37), numel(L)));
n_mid = ceil(numel(L) / 2);

fprintf('Plan: %d jammed sessions + 3 clean controls (%d total), %d frames each, about %.1f min\n', ...
    numel(L), numel(L) + 3, n_frames, (numel(L) + 3) * sec_per_session / 60);
fprintf('   0  ctrl_pre            seed0 %d\n', 1180000);
for i = 1:numel(L)
    fprintf('  %2d  %-9s SIR %+3g dB  seed0 %d\n', i, L(i).name, L(i).sir, L(i).seed0);
    if i == n_mid
        fprintf('      ctrl_mid            seed0 %d\n', 1185000);
    end
end
fprintf('      ctrl_post           seed0 %d\n', 1190000);
if dry_run
    disp('dry_run = true: nothing transmitted.');
else
    if ~exist(data_dir, 'dir'), mkdir(data_dir); end
    t0 = tic;
    fprintf('=== SESSION ctrl_pre (%s)\n', char(datetime('now')));
    lg = one_session(sprintf('ctrl_pre_%dqam', M), cond, [], 1180000, n_frames, M, hw, data_dir, resume);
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
            rows_m = checked_session(sprintf('ctrl_mid_%dqam', M), cond, [], 1185000, n_frames, M, hw, data_dir, pk_ref, resume);
            lg = [lg, rows_m];
            abort_if_noisy(rows_m, pk_ref, lg, data_dir);
        end
    end
    fprintf('=== SESSION ctrl_post (%s)\n', char(datetime('now')));
    rows_p = checked_session(sprintf('ctrl_post_%dqam', M), cond, [], 1190000, n_frames, M, hw, data_dir, pk_ref, resume);
    lg = [lg, rows_p];
    abort_if_noisy(rows_p, pk_ref, lg, data_dir);

    stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_%s.csv', stamp)));
    fprintf('=== run_37 done: %d recordings in %.0f s, %d flagged\n', numel(lg), toc(t0), sum([lg.flagged]));
end

function abort_if_noisy(rows, pk_ref, lg, data_dir) %#ok<DEFNU>
last_row = rows(end);
if numel(rows) >= 2 && last_row.noise_pk > 2 * pk_ref
    stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_aborted_%s.csv', stamp)));
    error('run_37_pulse_rf_acquire:externalInterference', ...
        'Session %s still had idle-noise peak %.3g (> 2x ref %.3g) after re-record. Stopping (Pulse plan stop rule).', ...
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
    fprintf('  idle-noise peak %.3g (ref %.3g), %d no_trigger: other 905 MHz activity suspected, recording again\n', ...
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
