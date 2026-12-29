%% run_35_ext_rf_acquire: 2901 dual-TX OFDM with Sweep / AJ / Random, 2920 RX (category RF).
% Same hardware path, gains and frame settings as run_33; only the session list differs:
%   - Sweep, AJ, Random (bjpbj_scenarios(P, true)) at every SIR in sirs
%   - anchors: BJ and PBJ_half at anchor_sirs with run_33's seeds, so the new jammers are compared
%     with BJ / PBJ recorded in the same run, not only with an earlier run
%   - clean controls at the start, middle and end (drift check in run_36)
% Jammed sessions run in a shuffled (fixed-seed) order so that slow drift or an external burst does
% not line up with SIR. A session is recorded once more if its idle-noise peak is above 2x that of
% the first control or more than 5 frames get no trigger (signs of other 905 MHz activity); the
% rejected file is moved to data/sweep_aj_random_4qam/rejected and the log keeps both attempts.
% Captures go to data/sweep_aj_random_4qam, so run_34 (BJ / PBJ) never picks them up. With resume = true, sessions
% that already have a capture there are skipped (to continue after an interruption). If a radio is
% not found when a session starts (e.g. the B210 re-enumerating on USB), it waits 15 s and retries, 3 times.
% Requirements: run_01 H0 PASS, run_10 + run_11 baseline PASS on the same setup, approval for these
% waveforms. By default this only prints the plan. A caller may set dry_run = false (and
% skip_prompt = true for an approved batch) before running the script.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('sweep_aj_random_4qam');

if ~exist('dry_run', 'var'), dry_run = true; end            % true: print the plan, transmit nothing
if ~exist('skip_prompt', 'var'), skip_prompt = false; end    % false: type YES before each jammed session
if ~exist('resume', 'var'), resume = false; end              % true: skip sessions already captured
M = 4;
n_frames = 100;
sirs = [0 5 10 15 20 25];                           % same list as run_33 (its seeds depend on it)
anchor_sirs = [10 15];
sec_per_session = 47;                               % measured 2026-12-12: 100 frames + radio set-up

cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');

P = ofdm_config('M', M);
S = bjpbj_scenarios(P, true);
B = bjpbj_scenarios(P);
L = struct('name', {}, 'intf', {}, 'sir', {}, 'seed0', {});
k = 0;
for s = 1:numel(S)
    for q = 1:numel(sirs)
        k = k + 1;
        L(end+1) = struct('name', S(s).name, 'intf', S(s).intf, 'sir', sirs(q), 'seed0', 700000 + 1000 * k); %#ok<SAGROW>
    end
end
for nm = ["BJ", "PBJ_half"]
    s = find([B.name] == nm);
    for a = anchor_sirs
        kk = (s - 1) * numel(sirs) + find(sirs == a);   % session index (and seed) used by run_33
        L(end+1) = struct('name', B(s).name, 'intf', B(s).intf, 'sir', a, 'seed0', 900000 + 1000 * kk); %#ok<SAGROW>
    end
end
L = L(randperm(RandStream('mt19937ar', 'Seed', 35), numel(L)));
n_mid = ceil(numel(L) / 2);

fprintf('Plan: %d jammed sessions + 3 clean controls, %d frames each, about %.0f min\n', ...
    numel(L), n_frames, (numel(L) + 3) * sec_per_session / 60);
fprintf('   0  ctrl_pre\n');
for i = 1:numel(L)
    fprintf('  %2d  %-9s SIR %+3g dB  seed0 %d\n', i, L(i).name, L(i).sir, L(i).seed0);
    if i == n_mid, fprintf('      ctrl_mid\n'); end
end
fprintf('      ctrl_post\n');
if dry_run
    disp('dry_run = true: nothing transmitted.');
    return;
end

if ~exist(data_dir, 'dir'), mkdir(data_dir); end
t0 = tic;
fprintf('=== SESSION ctrl_pre (%s)\n', char(datetime('now')));
lg = one_session(sprintf('ctrl_pre_%dqam', M), cond, [], 800000, n_frames, M, hw, data_dir, resume);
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
    lg = [lg, checked_session(lbl, c, I, L(i).seed0, n_frames, M, hw, data_dir, pk_ref, resume)]; %#ok<AGROW>
    if i == n_mid
        fprintf('=== SESSION ctrl_mid (%s)\n', char(datetime('now')));
        lg = [lg, checked_session(sprintf('ctrl_mid_%dqam', M), cond, [], 850000, n_frames, M, hw, data_dir, pk_ref, resume)]; %#ok<AGROW>
    end
end
fprintf('=== SESSION ctrl_post (%s)\n', char(datetime('now')));
lg = [lg, checked_session(sprintf('ctrl_post_%dqam', M), cond, [], 990000, n_frames, M, hw, data_dir, pk_ref, resume)];
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_%s.csv', stamp)));
fprintf('=== run_35 done: %d recordings in %.0f s, %d flagged\n', numel(lg), toc(t0), sum([lg.flagged]));

function rows = checked_session(label, c, I, seed0, n_frames, M, hw, data_dir, pk_ref, resume)
% Records one session; records it again once if other 905 MHz activity is suspected.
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
            fprintf('  %s: radio not found (%s), retrying in 15 s\n', label, ME.message);
            pause(15);
        end
    end
end
Sx = load(file, 'meta', 'recs');
row = struct('label', string(label), 'file', string(file), 'noise_pk', Sx.meta.noise_pk, ...
    'n_no_trigger', sum(string({Sx.recs.outcome}) == "no_trigger"), 'attempt', 1, 'flagged', false);
end
