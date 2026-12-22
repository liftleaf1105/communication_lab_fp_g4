%% run_33_bjpbj_rf_acquire: 2901 dual-TX OFDM and BJ/PBJ, 2920 RX.
% Requirements before running:
%   run_01_hw_check = H0 PASS, run_10 + run_11 = baseline PASS on the same setup.
%   Record the actual link and distance below. Confirm the RF setup before transmission.
% Session order: clean control, then every scenario x SIR, then a clean control again. The two
% controls detect drift (run_34 compares them). Each session is saved as one RF_*.mat.
% Set `dry_run = true` to only print the plan and the estimated duration (nothing is transmitted).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('bjpbj_4qam');

dry_run = false;                                    % Set false when ready to transmit
M = 4;
n_frames = 100;                                     % per session; raise after measuring s/frame
sirs = [0 5 10 15 20 25];                           % start high-SIR first if time is short
sec_per_frame = 0.35;                               % update after run_10 (printed in its log)

cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');

P = ofdm_config('M', M);
S = bjpbj_scenarios(P);
n_sessions = 2 + numel(S) * numel(sirs);
fprintf('Plan: %d sessions x %d frames = %d frames, about %.0f min\n', n_sessions, n_frames, ...
    n_sessions * n_frames, n_sessions * n_frames * sec_per_frame / 60);
if dry_run
    for s = 1:numel(S)
        fprintf('  %-11s type %-10s rho %.2f, pilots hit %d, SIR list %s dB\n', S(s).name, S(s).intf.type, ...
            S(s).rho, S(s).pilot_hit, mat2str(sirs));
    end
    disp('dry_run = true: nothing transmitted.');
    return;
end

files = {};
files{end+1} = acq_session(struct('label', sprintf('ctrl_pre_%dqam', M), 'condition', cond, ...
    'n_frames', n_frames, 'seed0', 800000, 'M', M, 'hw', hw, 'out_dir', data_dir, 'txinj', []));
k = 0;
for s = 1:numel(S)
    for q = 1:numel(sirs)
        k = k + 1;
        I = S(s).intf;
        I.sir_db = sirs(q);
        c = cond;
        c.intf_type = char(S(s).name);               % kept as text; the TX-injected spec is in meta.txinj
        c.skip_prompt = true;                        % confirmed by operator for batch run
        cfg = struct('label', sprintf('dualtx_%s_sir%+g_%dqam', S(s).name, sirs(q), M), ...
            'condition', c, 'n_frames', n_frames, 'seed0', 900000 + 1000 * k, 'M', M, ...
            'hw', hw, 'out_dir', data_dir, 'txinj', I);
        files{end+1} = acq_session(cfg); %#ok<SAGROW>
    end
end
files{end+1} = acq_session(struct('label', sprintf('ctrl_post_%dqam', M), 'condition', cond, ...
    'n_frames', n_frames, 'seed0', 990000, 'M', M, 'hw', hw, 'out_dir', data_dir, 'txinj', []));
disp(files');
