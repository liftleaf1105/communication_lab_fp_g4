%% run_34_bjpbj_rf_eval: offline evaluation of dual-TX BJ/PBJ sessions (category RF)
% Uses only the saved .mat files (no USRP). Checks the clean controls for drift first: if the
% before/after controls disagree, the impaired results are marked UNRELIABLE in the table.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('bjpbj_4qam');
out_dir = fullfile(root, 'results');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

files = dir(fullfile(data_dir, 'RF_dualtx_*_4qam_*.mat'));
ctrl = dir(fullfile(data_dir, 'RF_ctrl_*_4qam_*.mat'));
% Only include controls captured with the two-channel 2901 transmitter.
keep_ctrl = false(numel(ctrl), 1);
for i = 1:numel(ctrl)
    saved = load(fullfile(ctrl(i).folder, ctrl(i).name), 'meta');
    keep_ctrl(i) = isfield(saved.meta, 'hw') && isfield(saved.meta.hw, 'topology') && ...
        strcmp(saved.meta.hw.topology, 'dual_tx_2901');
end
ctrl = ctrl(keep_ctrl);
if isempty(files)
    error('run_34_bjpbj_rf_eval: no RF_dualtx_* captures.');
end
all_files = [ctrl; files];
modes = {'practical', 'full_search'};
res = struct('category', {}, 'source', {}, 'label', {}, 'intf_type', {}, 'sir_db', {}, ...
    'snr_db', {}, 'rx_mode', {}, 'A', {}, 'Fs', {});
extra = struct('label', {}, 'backoff_db_mean', {}, 'backoff_db_max', {});
for i = 1:numel(all_files)
    f = fullfile(all_files(i).folder, all_files(i).name);
    res = [res, eval_process_rf(f, modes)]; %#ok<AGROW>
    Sx = load(f, 'meta', 'recs');
    bo = [];
    for r = Sx.recs(:)'
        if ~isempty(r.txinj) && isfield(r.txinj, 'backoff_db'), bo(end+1) = r.txinj.backoff_db; end %#ok<AGROW>
    end
    if isempty(bo), bo = 0; end
    extra(end+1) = struct('label', string(Sx.meta.label), 'backoff_db_mean', mean(bo), 'backoff_db_max', max(bo)); %#ok<AGROW>
end
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, ofdm_config('M', 4), bjpbj_scenarios(ofdm_config('M', 4)));
E = struct2table(extra);
T = outerjoin(T, E, 'Keys', 'label', 'MergeKeys', true, 'Type', 'left');

% Drift check on the clean controls
c = T(startsWith(T.label, 'ctrl_') & T.rx_mode == "practical", :);
drift_ok = true;
if height(c) >= 2
    drift_ok = (max(c.mer_db) - min(c.mer_db)) <= 1 && all(c.fer <= 0.01);
    fprintf('Clean controls: MER %s dB, FER %s -> %s\n', mat2str(round(c.mer_db', 2)), mat2str(c.fer'), ternary(drift_ok, 'consistent', 'DRIFT'));
else
    fprintf('Only %d clean control session(s): drift cannot be checked.\n', height(c));
end
T.valid_run = repmat(drift_ok && height(c) >= 2, height(T), 1);
if ~all(T.valid_run)
    warning('Impaired results are NOT reliable (controls missing or drifting). Marked valid_run = false.');
end
save(fullfile(out_dir, 'rf_bjpbj.mat'), 'T', 'res', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_bjpbj.csv'));

for md = ["practical", "full_search"]
    eval_plot_sweep(T, 'fer', 'RF', md, "RF (dual-TX), FER, " + md);
    eval_plot_sweep(T, 'ber', 'RF', md, "RF (dual-TX), BER, " + md);
end
eval_plot_sweep(T, 'sync_rate', 'RF', 'practical', 'RF (dual-TX), sync success (practical)');
eval_plot_sweep(T, 'evm_pct', 'RF', 'practical', 'RF (dual-TX), EVM (practical)');

% SIM / REC / RF side by side per scenario (separate lines, same axes)
R = []; Sm = [];
if exist(fullfile(out_dir, 'rec_bjpbj.mat'), 'file'), R = load(fullfile(out_dir, 'rec_bjpbj.mat'), 'T'); end
if exist(fullfile(out_dir, 'sim_bjpbj.mat'), 'file'), Sm = load(fullfile(out_dir, 'sim_bjpbj.mat'), 'T'); end
for sc = ["BJ", "PBJ_narrow", "PBJ_half"]
    figure('Name', "SIM vs REC vs RF: " + sc); hold on;
    add_line(T, sc, 'practical', 's-', 'RF (dual-TX, nominal SIR)');
    if ~isempty(R), add_line(R.T, sc, 'practical', 'o--', 'REC (recorded IQ)'); end
    if ~isempty(Sm), add_line(Sm.T, sc, 'practical', '^:', 'SIM'); end
    hold off; set(gca, 'YScale', 'log'); grid on; xlabel('SIR (dB)'); ylabel('FER (0 drawn at 1e-3)');
    legend('Location', 'best'); title(sprintf('%s, 4-QAM, practical receiver', sc), 'Interpreter', 'none');
end
disp(T(T.rx_mode == "practical", {'label', 'sir_db', 'sync_rate', 'ber', 'fer', 'mer_db', 'backoff_db_mean', 'valid_run'}));

function add_line(T, sc, md, sty, name)
V = sortrows(T(T.intf_type == sc & T.rx_mode == md & isfinite(T.sir_db), :), 'sir_db');
if isempty(V), return; end
plot(V.sir_db, max(V.fer, 1e-3), sty, 'LineWidth', 1.3, 'DisplayName', name);
end
function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
