%% run_11_rf_baseline: clean-link baseline gate. Impaired results are only meaningful after PASS.
% Criteria (defaults below, state them in the report):
%   acquisition: no frame lost to hardware errors after retries, no stale-frame capture; retries are reported
%   trigger    : <= 1% of frames without a trigger
%   sync       : >= 99% sync success (practical receiver), <= 1% integrity failures
%   link       : 4-QAM upper 95% BER bound < 1e-4; 16-QAM BER < 1e-3
%   stability  : MER spread across sessions of the same M <= 1 dB
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = fullfile(root, 'data');
out_dir = fullfile(root, 'results');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

crit = struct('trigger_fail_max', 0.01, 'sync_min', 0.99, 'integrity_fail_max', 0.01, ...
    'ber4_hi_max', 1e-4, 'ber16_max', 1e-3, 'mer_spread_max_db', 1);
files = dir(fullfile(data_dir, 'RF_clean_dual_*.mat'));

res = struct('category', {}, 'source', {}, 'label', {}, 'intf_type', {}, 'sir_db', {}, ...
    'snr_db', {}, 'rx_mode', {}, 'A', {}, 'Fs', {});
for i = 1:numel(files)
    res = [res, eval_process_rf(fullfile(files(i).folder, files(i).name), {'practical'})]; %#ok<AGROW>
end
T = eval_results_table(res);
T.M = contains(T.label, '16qam') * 16 + ~contains(T.label, '16qam') * 4;

T.pass = false(height(T), 1);
for i = 1:height(T)
    A = res(i).A;
    ok_acq = A.acq_unrecovered == 0 && A.acq_stale_frame == 0;
    ok_trig = A.n_trigger_fail / A.n_frames <= crit.trigger_fail_max;
    ok_sync = A.sync_rate >= crit.sync_min && A.n_integrity_fail / A.n_frames <= crit.integrity_fail_max;
    if T.M(i) == 4
        ok_link = A.ber_ci(2) < crit.ber4_hi_max;
    else
        ok_link = A.ber < crit.ber16_max;
    end
    T.pass(i) = ok_acq && ok_trig && ok_sync && ok_link;
    fprintf('%-40s acq %d (retries: usrp %d, overflow %d, no_data %d, stale %d) | trig %d | sync %.3f, integrity fail %d | BER %.2e [%.1e, %.1e] | MER %.1f dB -> %s\n', ...
        T.label(i), ok_acq, A.acq_usrp_error, A.acq_overflow, A.acq_no_data, A.acq_stale_buffer, ok_trig, A.sync_rate, ...
        A.n_integrity_fail, A.ber, A.ber_ci(1), A.ber_ci(2), A.mer_db, pf(T.pass(i)));
end
for M = [4 16]
    v = T.mer_db(T.M == M);
    if numel(v) >= 2
        ok = (max(v) - min(v)) <= crit.mer_spread_max_db;
        fprintf('Stability %2d-QAM: MER spread %.2f dB over %d sessions -> %s\n', M, max(v) - min(v), numel(v), pf(ok));
        if ~ok
            T.pass(T.M == M) = false;
        end
    else
        fprintf('Stability %2d-QAM: record at least 2 sessions to check stability\n', M);
    end
end
baseline_files = T.source(T.pass);
fprintf('\nBaseline: %d of %d sessions pass\n', sum(T.pass), height(T));
save(fullfile(out_dir, 'rf_baseline.mat'), 'T', 'res', 'crit', 'baseline_files');

% Per-subcarrier view of the clean link (reference for the impaired runs)
for i = find(T.pass)'
    figure('Name', sprintf('Baseline %s', T.label(i)));
    P = ofdm_config('M', T.M(i));
    yyaxis left; stem(P.data_subc, res(i).A.ber_sub, 'filled'); ylabel('BER');
    yyaxis right; plot(P.data_subc, 100 * res(i).A.evm_sub, '-o'); ylabel('EVM (%)');
    xlabel('Subcarrier index'); grid on; title(sprintf('Clean baseline: %s', T.label(i)), 'Interpreter', 'none');
end

function s = pf(ok)
if ok, s = 'PASS'; else, s = 'FAIL'; end
end
