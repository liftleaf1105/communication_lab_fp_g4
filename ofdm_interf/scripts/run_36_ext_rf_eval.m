%% run_36_ext_rf_eval: offline evaluation of the run_35 sessions (Sweep / AJ / Random, BJ / PBJ_half anchors)
% Same receiver, metrics and drift rule as run_34, on data/sweep_aj_random_4qam only. No USRP is touched.
% Received-SIR estimate: the RF SIR is nominal (TX digital ratio) and the two antennas reach the
% 2920 through different paths. For each jammed session, the excess error power summed over the 48
% data tones, E = sum_k (EVM_k^2 - EVM0_k^2) with EVM0 from the clean controls, is compared with REC
% at the same scenario and SIR (jammer added digitally at the receiver, so its SIR is exact):
%   offset_db = 10 log10(E_REC / E_RF)      (> 0: the jammer arrives weaker than nominal)
% Points are used only when the jammer dominates (E_REC > 3 x the clean error power) and RF decoded
% at least 90 of 100 frames: when only part of the frames sync, the decoded ones are the less damaged
% ones and the offset comes out too high. Received SIR = nominal SIR + median offset of the scenario.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('sweep_aj_random_4qam');
out_dir = exp_results_dir('sweep_aj_random_4qam');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

files = dir(fullfile(data_dir, 'RF_dualtx_*_4qam_*.mat'));
ctrl = dir(fullfile(data_dir, 'RF_ctrl_*_4qam_*.mat'));
if isempty(files)
    error('run_36_ext_rf_eval: no RF_dualtx_* captures in %s (run run_35 first).', data_dir);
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
P = ofdm_config('M', 4);
S = [bjpbj_scenarios(P), bjpbj_scenarios(P, true)];
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T = outerjoin(T, struct2table(extra), 'Keys', 'label', 'MergeKeys', true, 'Type', 'left');

% Drift check on the clean controls (run_34 rule)
c = T(startsWith(T.label, 'ctrl_') & T.rx_mode == "practical", :);
drift_ok = height(c) >= 2 && (max(c.mer_db) - min(c.mer_db)) <= 1 && all(c.fer <= 0.01);
fprintf('Clean controls: MER %s dB, FER %s -> %s\n', mat2str(round(c.mer_db', 2)), mat2str(c.fer'), ...
    ternary(drift_ok, 'consistent', 'DRIFT'));
T.valid_run = repmat(drift_ok, height(T), 1);
if ~drift_ok
    warning('Impaired results are NOT reliable (controls missing or drifting). Marked valid_run = false.');
end

% Received-SIR estimate against REC (needs rec_sweep_aj_random.mat; rec_bjpbj.mat for the anchors)
rec = struct('intf_type', {}, 'sir_db', {}, 'rx_mode', {}, 'A', {});
for fn = ["rec_sweep_aj_random.mat", "rec_bjpbj.mat"]
    if exist(find_result(fn), 'file')
        Z = load(find_result(fn), 'res');
        for z = Z.res(:)'
            rec(end+1) = struct('intf_type', z.intf_type, 'sir_db', z.sir_db, 'rx_mode', z.rx_mode, 'A', z.A); %#ok<AGROW>
        end
    end
end
O = table();
T.rx_sir_est_db = nan(height(T), 1);
if isempty(rec)
    disp('No REC results found: received-SIR estimate skipped.');
else
    e0_rec = mean(arrayfun(@(r) err_pow(r), rec(string({rec.intf_type}) == "none" & string({rec.rx_mode}) == "genie_timing")));
    rc = res(startsWith(string({res.label}), 'ctrl_') & string({res.rx_mode}) == "practical");
    e0_rf = mean(arrayfun(@(r) err_pow(r), rc));
    rj = res(~startsWith(string({res.label}), 'ctrl_') & string({res.rx_mode}) == "practical");
    for r = rj(:)'
        m = rec(string({rec.intf_type}) == r.intf_type & [rec.sir_db] == r.sir_db & string({rec.rx_mode}) == "genie_timing");
        if isempty(m), continue; end
        E_rf = err_pow(r) - e0_rf;
        E_rec = err_pow(m(1)) - e0_rec;
        used = r.A.n_decoded >= 90 && E_rec > 3 * e0_rec && E_rf > 0;
        off_db = NaN;
        if E_rf > 0 && E_rec > 0, off_db = 10 * log10(E_rec / E_rf); end
        O = [O; table(string(r.intf_type), r.sir_db, r.A.n_decoded, E_rf, E_rec, off_db, used, ...
            'VariableNames', {'scenario', 'sir_nominal_db', 'n_decoded_rf', 'E_rf', 'E_rec', 'offset_db', 'used'})]; %#ok<AGROW>
    end
    if ~isempty(O)
        O = sortrows(O, {'scenario', 'sir_nominal_db'});
        G = groupsummary(O(O.used, :), 'scenario', {'median', 'min', 'max'}, 'offset_db');
        disp(O); disp(G);
        for g = 1:height(G)
            sel = T.intf_type == G.scenario(g) & isfinite(T.sir_db);
            T.rx_sir_est_db(sel) = T.sir_db(sel) + G.median_offset_db(g);
        end
        writetable(O, fullfile(out_dir, 'rf_sweep_aj_random_sir_offset.csv'));
    end
end
save(fullfile(out_dir, 'rf_sweep_aj_random.mat'), 'T', 'res', 'O', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_sweep_aj_random.csv'));

for md = ["practical", "full_search"]
    eval_plot_sweep(T, 'fer', 'RF', md, "RF (dual-TX), FER, " + md);
    eval_plot_sweep(T, 'ber', 'RF', md, "RF (dual-TX), BER, " + md);
end
eval_plot_sweep(T, 'sync_rate', 'RF', 'practical', 'RF (dual-TX), sync success (practical)');

% SIM / REC / RF per scenario: BER against SIR. RF is drawn at nominal SIR and, when estimated, at the
% received SIR. SIM / REC use genie timing (their practical receiver does not sync below 15 dB).
Sm = load_T(["sim_sweep_aj_random.mat", "sim_bjpbj.mat"]);
Rm = load_T(["rec_sweep_aj_random.mat", "rec_bjpbj.mat"]);
for sc = ["Sweep", "AJ", "Random", "BJ", "PBJ_half"]
    V = sortrows(T(T.intf_type == sc & T.rx_mode == "practical" & isfinite(T.sir_db), :), 'sir_db');
    if isempty(V), continue; end
    figure('Name', "SIM vs REC vs RF: " + sc); hold on;
    plot(V.sir_db, floor0(V.ber), 's-', 'LineWidth', 1.3, 'DisplayName', 'RF practical, nominal SIR');
    if any(isfinite(V.rx_sir_est_db))
        plot(V.rx_sir_est_db, floor0(V.ber), 's:', 'LineWidth', 1.3, 'DisplayName', 'RF practical, estimated received SIR');
    end
    add_line(Rm, sc, 'o--', 'REC genie timing');
    add_line(Sm, sc, '^:', 'SIM genie timing');
    hold off; set(gca, 'YScale', 'log'); grid on; xlabel('SIR (dB)'); ylabel('BER (0 drawn at 1e-7; no point = no frame decoded)');
    legend('Location', 'best'); title(sprintf('%s, 4-QAM', sc), 'Interpreter', 'none');
end
disp(T(T.rx_mode == "practical", {'label', 'sir_db', 'rx_sir_est_db', 'sync_rate', 'ber', 'fer', 'mer_db', 'backoff_db_mean', 'valid_run'}));

% Save every figure of this script so the PNGs can be rebuilt from the repository.
eval_save_figs(exp_fig_dir('sweep_aj_random_4qam', 'rf'));

function y = floor0(v)
% Zero BER drawn at 1e-7 on the log axis; NaN (no frame decoded) stays NaN, so no point is drawn
y = v;
y(y == 0) = 1e-7;
end
function e = err_pow(r)
% Error power summed over the data tones, relative to the signal power per tone
e = sum(r.A.evm_sub .^ 2, 'omitnan');
end
function T = load_T(names)
T = [];
for fn = names
    if exist(find_result(fn), 'file')
        Z = load(find_result(fn), 'T');
        if isempty(T)
            T = Z.T;
        else
            cols = intersect(T.Properties.VariableNames, Z.T.Properties.VariableNames, 'stable');
            T = [T(:, cols); Z.T(:, cols)]; %#ok<AGROW>
        end
    end
end
end
function add_line(T, sc, sty, name)
if isempty(T), return; end
V = sortrows(T(T.intf_type == sc & T.rx_mode == "genie_timing" & isfinite(T.sir_db), :), 'sir_db');
if isempty(V), return; end
plot(V.sir_db, floor0(V.ber), sty, 'LineWidth', 1.3, 'DisplayName', name);
end
function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
