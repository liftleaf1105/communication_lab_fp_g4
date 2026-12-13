%% run_38_pulse_rf_eval: offline evaluation of run_37 sessions (Pulse + BJ anchors + 3 clean controls).
% Mirrors run_36_ext_rf_eval on data/rf_pulse/ only (no USRP touched):
%   - Evaluates practical and full_search modes
%   - Applies run_34 drift rule on the 3 clean controls (MER spread <= 1 dB, each FER <= 0.01)
%   - Estimates received-SIR offset against REC (rec_pulse.mat, rec_bjpbj.mat)
%   - Verifies offline bit-exact replay + frame ledger and exports SHA-256 checksums
%   - Produces the 3 figure sets specified in PLAN_PULSE.md Sec. 4 into results/figures_rf_pulse/
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = fullfile(root, 'data', 'rf_pulse');
out_dir = fullfile(root, 'results');
fig_dir = fullfile(out_dir, 'figures_rf_pulse');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

files = dir(fullfile(data_dir, 'RF_dualtx_*_4qam_*.mat'));
ctrl = dir(fullfile(data_dir, 'RF_ctrl_*_4qam_*.mat'));
if isempty(files)
    error('run_38_pulse_rf_eval: no RF_dualtx_* captures in %s (run run_37 first).', data_dir);
end
all_files = [ctrl; files];
n_files = numel(all_files);
modes = {'practical', 'full_search'};
res_cells = cell(n_files, 1);
extra = repmat(struct('label', "", 'backoff_db_mean', 0, 'backoff_db_max', 0), n_files, 1);
chk_rows = cell(n_files, 4);
for i = 1:n_files
    f = fullfile(all_files(i).folder, all_files(i).name);
    r_eval = eval_process_rf(f, modes);
    res_cells{i} = r_eval;
    r_rep = eval_process_rf(f, {'practical'});
    a1 = r_eval(1).A; a2 = r_rep(1).A;
    same = isequaln(a1.ber, a2.ber) && isequaln(a1.fer, a2.fer) && ...
        isequaln(a1.n_frames, a2.n_frames) && isequaln(a1.sync_rate, a2.sync_rate) && ...
        isequaln(a1.mer_db, a2.mer_db);
    Sx = load(f, 'meta', 'recs');
    need = isfield(Sx, 'meta') && isfield(Sx, 'recs') && isfield(Sx.meta, 'gate') ...
        && isfield(Sx.recs, 'tx_bits') && isfield(Sx.recs, 'rx');
    oc = string({Sx.recs.outcome});
    ledger_ok = sum(oc == "captured") + sum(oc == "no_trigger") + sum(oc == "hw_failed") == numel(Sx.recs) ...
        && numel(Sx.recs) == Sx.meta.n_frames;
    chk_rows(i, :) = {string(all_files(i).name), hash_file(f), all_files(i).bytes, need && ledger_ok && same};
    n_r = numel(Sx.recs);
    bo = nan(n_r, 1);
    for k = 1:n_r
        rk = Sx.recs(k);
        if ~isempty(rk.txinj) && isfield(rk.txinj, 'backoff_db')
            bo(k) = rk.txinj.backoff_db;
        end
    end
    bo = bo(isfinite(bo));
    if isempty(bo), bo = 0; end
    extra(i) = struct('label', string(Sx.meta.label), 'backoff_db_mean', mean(bo), 'backoff_db_max', max(bo));
end
res = [res_cells{:}];

Tchk = cell2table(chk_rows, 'VariableNames', {'file', 'sha256', 'bytes', 'replay_ok'});
day_str = char(datetime('now', 'Format', 'yyyyMMdd'));
writetable(Tchk, fullfile(out_dir, sprintf('capture_checksums_rf_pulse_%s.csv', day_str)));
fprintf('Replay & SHA-256 check: %d/%d files PASS\n', sum(Tchk.replay_ok), height(Tchk));

res = bjpbj_relabel(res);
P = ofdm_config('M', 4);
S = [bjpbj_scenarios(P), pulse_scenarios(P)];
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T = outerjoin(T, struct2table(extra), 'Keys', 'label', 'MergeKeys', true, 'Type', 'left');

% Drift check on clean controls (run_34 / run_36 rule)
c = T(startsWith(T.label, 'ctrl_') & T.rx_mode == "practical", :);
drift_ok = height(c) >= 2 && (max(c.mer_db) - min(c.mer_db)) <= 1 && all(c.fer <= 0.01);
fprintf('Clean controls: MER %s dB, FER %s -> %s\n', mat2str(round(c.mer_db', 2)), mat2str(c.fer'), ...
    ternary(drift_ok, 'consistent', 'DRIFT'));
T.valid_run = repmat(drift_ok, height(T), 1);
if ~drift_ok
    warning('Impaired results are NOT reliable (controls missing or drifting). Marked valid_run = false.');
end

% Received-SIR estimate against REC (rec_pulse.mat + rec_bjpbj.mat)
rec_cells = cell(1, 2);
rec_fns = ["rec_pulse.mat", "rec_bjpbj.mat"];
for fi = 1:numel(rec_fns)
    fn = rec_fns(fi);
    if exist(fullfile(out_dir, fn), 'file')
        Z = load(fullfile(out_dir, fn), 'res');
        nz = numel(Z.res);
        rc_tmp = repmat(struct('intf_type', "", 'sir_db', NaN, 'rx_mode', "", 'A', struct()), 1, nz);
        for zi = 1:nz
            z = Z.res(zi);
            rc_tmp(zi) = struct('intf_type', z.intf_type, 'sir_db', z.sir_db, 'rx_mode', z.rx_mode, 'A', z.A);
        end
        rec_cells{fi} = rc_tmp;
    end
end
rec = [rec_cells{:}];
O = table();
T.rx_sir_est_db = nan(height(T), 1);
T.rx_sir_est_source = strings(height(T), 1);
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
        if E_rf > 0 && E_rec > 0
            off_db = 10 * log10(E_rec / E_rf);
        end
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
            T.rx_sir_est_source(sel) = "same_scenario_REC_EVM";
        end
        % If Pulse had no point meeting n_decoded >= 90 & E_rec > 3*e0_rec, fall back to same-run BJ anchor offset
        if ~any(G.scenario == "Pulse") && any(G.scenario == "BJ")
            bj_off = G.median_offset_db(G.scenario == "BJ");
            sel_p = T.intf_type == "Pulse" & isfinite(T.sir_db);
            T.rx_sir_est_db(sel_p) = T.sir_db(sel_p) + bj_off;
            T.rx_sir_est_source(sel_p) = "same_run_BJ_anchor_EVM";
        end
        writetable(O, fullfile(out_dir, 'rf_pulse_sir_offset.csv'));
    end
end
save(fullfile(out_dir, 'rf_pulse.mat'), 'T', 'res', 'O', 'Tchk', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_pulse.csv'));

% Load SIM and REC tables (Pulse + BJ)
Sm = load_T(out_dir, ["sim_pulse.mat", "sim_bjpbj.mat"], ["sim_pulse.csv", "sim_bjpbj.csv"]);
Rm = load_T(out_dir, ["rec_pulse.mat", "rec_bjpbj.mat"], ["rec_pulse.csv", "rec_bjpbj.csv"]);

% --- Figure Set 1: SIM, REC, RF BER / FER / sync vs nominal in-burst SIR ---
Vp_rf = sortrows(T(T.intf_type == "Pulse" & T.rx_mode == "practical" & isfinite(T.sir_db), :), 'sir_db');
Vp_fs = sortrows(T(T.intf_type == "Pulse" & T.rx_mode == "full_search" & isfinite(T.sir_db), :), 'sir_db');
Vp_rec_p = sub_T(Rm, "Pulse", "practical");
Vp_rec_g = sub_T(Rm, "Pulse", "genie_timing");
Vp_sim_p = sub_T(Sm, "Pulse", "practical");
Vp_sim_g = sub_T(Sm, "Pulse", "genie_timing");

figure('Name', '01_Pulse_BER_vs_nominal_inburst_SIR'); hold on;
plot(Vp_rf.sir_db, floor_val(Vp_rf.ber, 1e-7), 's-', 'LineWidth', 1.4, 'DisplayName', 'RF practical (nominal SIR)');
plot(Vp_fs.sir_db, floor_val(Vp_fs.ber, 1e-7), 'd--', 'LineWidth', 1.1, 'DisplayName', 'RF full_search (nominal SIR)');
if ~isempty(Vp_rec_g), plot(Vp_rec_g.sir_db, floor_val(Vp_rec_g.ber, 1e-7), 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC genie_timing'); end
if ~isempty(Vp_rec_p), plot(Vp_rec_p.sir_db, floor_val(Vp_rec_p.ber, 1e-7), 'o:', 'LineWidth', 1.1, 'DisplayName', 'REC practical'); end
if ~isempty(Vp_sim_g), plot(Vp_sim_g.sir_db, floor_val(Vp_sim_g.ber, 1e-7), '^--', 'LineWidth', 1.3, 'DisplayName', 'SIM genie_timing'); end
if ~isempty(Vp_sim_p), plot(Vp_sim_p.sir_db, floor_val(Vp_sim_p.ber, 1e-7), '^:', 'LineWidth', 1.1, 'DisplayName', 'SIM practical'); end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('In-burst SIR (dB, nominal for RF)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pulse (10% duty, 1 ms): SIM vs REC vs RF BER vs In-burst SIR');

figure('Name', '02_Pulse_FER_vs_nominal_inburst_SIR'); hold on;
plot(Vp_rf.sir_db, floor_val(Vp_rf.fer, 1e-3), 's-', 'LineWidth', 1.4, 'DisplayName', 'RF practical (nominal SIR)');
plot(Vp_fs.sir_db, floor_val(Vp_fs.fer, 1e-3), 'd--', 'LineWidth', 1.1, 'DisplayName', 'RF full_search (nominal SIR)');
if ~isempty(Vp_rec_g), plot(Vp_rec_g.sir_db, floor_val(Vp_rec_g.fer, 1e-3), 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC genie_timing'); end
if ~isempty(Vp_rec_p), plot(Vp_rec_p.sir_db, floor_val(Vp_rec_p.fer, 1e-3), 'o:', 'LineWidth', 1.1, 'DisplayName', 'REC practical'); end
if ~isempty(Vp_sim_g), plot(Vp_sim_g.sir_db, floor_val(Vp_sim_g.fer, 1e-3), '^--', 'LineWidth', 1.3, 'DisplayName', 'SIM genie_timing'); end
if ~isempty(Vp_sim_p), plot(Vp_sim_p.sir_db, floor_val(Vp_sim_p.fer, 1e-3), '^:', 'LineWidth', 1.1, 'DisplayName', 'SIM practical'); end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-4 1.2]);
xlabel('In-burst SIR (dB, nominal for RF)'); ylabel('FER (0 drawn at 1e-3)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pulse (10% duty, 1 ms): SIM vs REC vs RF FER vs In-burst SIR');

figure('Name', '03_Pulse_Sync_vs_nominal_inburst_SIR'); hold on;
plot(Vp_rf.sir_db, Vp_rf.sync_rate, 's-', 'LineWidth', 1.4, 'DisplayName', 'RF practical (nominal SIR)');
plot(Vp_fs.sir_db, Vp_fs.sync_rate, 'd--', 'LineWidth', 1.1, 'DisplayName', 'RF full_search (nominal SIR)');
if ~isempty(Vp_rec_p), plot(Vp_rec_p.sir_db, Vp_rec_p.sync_rate, 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC practical'); end
if ~isempty(Vp_sim_p), plot(Vp_sim_p.sir_db, Vp_sim_p.sync_rate, '^:', 'LineWidth', 1.3, 'DisplayName', 'SIM practical'); end
hold off; grid on; ylim([-0.05 1.05]);
xlabel('In-burst SIR (dB, nominal for RF)'); ylabel('Sync success rate');
legend('Location', 'southeast', 'Interpreter', 'none');
title('Pulse (10% duty, 1 ms): SIM vs REC vs RF Sync Rate');

% --- Figure Set 2: RF re-plotted against estimated received in-burst SIR ---
if any(isfinite(Vp_rf.rx_sir_est_db))
    off_est = median(Vp_rf.rx_sir_est_db - Vp_rf.sir_db, 'omitnan');
    figure('Name', '04_Pulse_BER_vs_estimated_RX_SIR'); hold on;
    plot(Vp_rf.sir_db, floor_val(Vp_rf.ber, 1e-7), 's:', 'LineWidth', 1.1, 'DisplayName', 'RF practical (nominal SIR)');
    plot(Vp_rf.rx_sir_est_db, floor_val(Vp_rf.ber, 1e-7), 's-', 'LineWidth', 1.5, ...
        'DisplayName', sprintf('RF practical (est. RX SIR, %+.2f dB)', off_est));
    if ~isempty(Vp_rec_g), plot(Vp_rec_g.sir_db, floor_val(Vp_rec_g.ber, 1e-7), 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC genie_timing'); end
    if ~isempty(Vp_sim_g), plot(Vp_sim_g.sir_db, floor_val(Vp_sim_g.ber, 1e-7), '^:', 'LineWidth', 1.3, 'DisplayName', 'SIM genie_timing'); end
    hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
    xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
    legend('Location', 'southwest', 'Interpreter', 'none');
    title('Pulse BER: RF Shifted to Estimated Received SIR vs REC / SIM');

    figure('Name', '05_Pulse_FER_vs_estimated_RX_SIR'); hold on;
    plot(Vp_rf.sir_db, floor_val(Vp_rf.fer, 1e-3), 's:', 'LineWidth', 1.1, 'DisplayName', 'RF practical (nominal SIR)');
    plot(Vp_rf.rx_sir_est_db, floor_val(Vp_rf.fer, 1e-3), 's-', 'LineWidth', 1.5, ...
        'DisplayName', sprintf('RF practical (est. RX SIR, %+.2f dB)', off_est));
    if ~isempty(Vp_rec_g), plot(Vp_rec_g.sir_db, floor_val(Vp_rec_g.fer, 1e-3), 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC genie_timing'); end
    if ~isempty(Vp_rec_p), plot(Vp_rec_p.sir_db, floor_val(Vp_rec_p.fer, 1e-3), 'o:', 'LineWidth', 1.1, 'DisplayName', 'REC practical'); end
    hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-4 1.2]);
    xlabel('In-burst SIR (dB)'); ylabel('FER (0 drawn at 1e-3)');
    legend('Location', 'southwest', 'Interpreter', 'none');
    title('Pulse FER: RF Shifted to Estimated Received SIR vs REC');

    figure('Name', '06_Pulse_Sync_vs_estimated_RX_SIR'); hold on;
    plot(Vp_rf.sir_db, Vp_rf.sync_rate, 's:', 'LineWidth', 1.1, 'DisplayName', 'RF practical (nominal SIR)');
    plot(Vp_rf.rx_sir_est_db, Vp_rf.sync_rate, 's-', 'LineWidth', 1.5, ...
        'DisplayName', sprintf('RF practical (est. RX SIR, %+.2f dB)', off_est));
    if ~isempty(Vp_rec_p), plot(Vp_rec_p.sir_db, Vp_rec_p.sync_rate, 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC practical'); end
    if ~isempty(Vp_sim_p), plot(Vp_sim_p.sir_db, Vp_sim_p.sync_rate, '^:', 'LineWidth', 1.3, 'DisplayName', 'SIM practical'); end
    hold off; grid on; ylim([-0.05 1.05]);
    xlabel('In-burst SIR (dB)'); ylabel('Sync success rate');
    legend('Location', 'southeast', 'Interpreter', 'none');
    title('Pulse Sync Rate: RF Shifted to Estimated Received SIR');
end

% --- Figure Set 3: Pulse vs BJ at equal frame-average SIR ---
Vbj_sim_g = sub_T(Sm, "BJ", "genie_timing");
Vbj_rec_g = sub_T(Rm, "BJ", "genie_timing");
Vbj_rf_anchor = sortrows(T(T.intf_type == "BJ" & T.rx_mode == "practical" & isfinite(T.sir_db), :), 'sir_db');
T_rf_ext = load_T(out_dir, "rf_sweep_aj_random.mat", "rf_sweep_aj_random.csv");
T_rf_bj = load_T(out_dir, "rf_bjpbj.mat", "rf_bjpbj.csv");
Vbj_rf_full = sub_T(T_rf_bj, "BJ", "practical");
Vbj_rf_ext = sub_T(T_rf_ext, "BJ", "practical");

figure('Name', '07_Pulse_vs_BJ_frame_avg_SIR_SIM_REC'); hold on;
if ~isempty(Vp_sim_g)
    plot(Vp_sim_g.measured_frame_avg_sir_db, floor_val(Vp_sim_g.ber, 1e-7), 'o--', 'LineWidth', 1.3, 'DisplayName', 'Pulse SIM (genie)');
end
if ~isempty(Vp_rec_g)
    plot(Vp_rec_g.measured_frame_avg_sir_db, floor_val(Vp_rec_g.ber, 1e-7), 's-', 'LineWidth', 1.4, 'DisplayName', 'Pulse REC (genie)');
end
if ~isempty(Vbj_sim_g)
    plot(Vbj_sim_g.measured_frame_avg_sir_db, floor_val(Vbj_sim_g.ber, 1e-7), '^--', 'LineWidth', 1.3, 'DisplayName', 'BJ SIM (genie)');
end
if ~isempty(Vbj_rec_g)
    plot(Vbj_rec_g.measured_frame_avg_sir_db, floor_val(Vbj_rec_g.ber, 1e-7), 'd-', 'LineWidth', 1.4, 'DisplayName', 'BJ REC (genie)');
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('Frame-average SIR (dB) [equal average jammer power]');
ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pulse (10% duty) vs BJ at Equal Frame-Average SIR (SIM & REC, genie timing)');

figure('Name', '08_Pulse_vs_BJ_frame_avg_SIR_RF'); hold on;
x_p_nom = Vp_rf.measured_frame_avg_sir_db;
plot(x_p_nom, floor_val(Vp_rf.ber, 1e-7), 's-', 'LineWidth', 1.4, 'DisplayName', 'Pulse RF practical (nominal frame-avg SIR)');
if any(isfinite(Vp_rf.rx_sir_est_db))
    x_p_est = x_p_nom + (Vp_rf.rx_sir_est_db - Vp_rf.sir_db);
    plot(x_p_est, floor_val(Vp_rf.ber, 1e-7), 's:', 'LineWidth', 1.4, 'DisplayName', 'Pulse RF practical (est. RX frame-avg SIR)');
end
if ~isempty(Vbj_rf_anchor)
    plot(Vbj_rf_anchor.measured_frame_avg_sir_db, floor_val(Vbj_rf_anchor.ber, 1e-7), 'ko', ...
        'MarkerFaceColor', 'y', 'MarkerSize', 8, 'DisplayName', 'BJ RF anchor (same run, nominal)');
    if any(isfinite(Vbj_rf_anchor.rx_sir_est_db))
        x_ba_est = Vbj_rf_anchor.measured_frame_avg_sir_db + (Vbj_rf_anchor.rx_sir_est_db - Vbj_rf_anchor.sir_db);
        plot(x_ba_est, floor_val(Vbj_rf_anchor.ber, 1e-7), 'kp', ...
            'MarkerFaceColor', 'g', 'MarkerSize', 9, 'DisplayName', 'BJ RF anchor (same run, est. RX SIR)');
    end
end
if ~isempty(Vbj_rf_full)
    plot(Vbj_rf_full.measured_frame_avg_sir_db, floor_val(Vbj_rf_full.ber, 1e-7), 'd--', 'LineWidth', 1.2, ...
        'DisplayName', 'BJ RF (run_33, nominal)');
end
if ~isempty(Vbj_rf_ext)
    plot(Vbj_rf_ext.measured_frame_avg_sir_db, floor_val(Vbj_rf_ext.ber, 1e-7), '^--', 'LineWidth', 1.1, ...
        'DisplayName', 'BJ RF anchor (run_35, nominal)');
end
if ~isempty(Vp_rec_g)
    plot(Vp_rec_g.measured_frame_avg_sir_db, floor_val(Vp_rec_g.ber, 1e-7), 'o--', 'LineWidth', 1.1, 'DisplayName', 'Pulse REC (genie)');
end
if ~isempty(Vbj_rec_g)
    plot(Vbj_rec_g.measured_frame_avg_sir_db, floor_val(Vbj_rec_g.ber, 1e-7), 'v--', 'LineWidth', 1.1, 'DisplayName', 'BJ REC (genie)');
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('Frame-average SIR (dB) [equal average jammer power]');
ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pulse (10% duty) vs BJ at Equal Frame-Average SIR (RF vs REC)');

save_figs(fig_dir);
disp(T(T.rx_mode == "practical", {'label', 'intf_type', 'sir_db', 'measured_frame_avg_sir_db', ...
    'rx_sir_est_db', 'sync_rate', 'ber', 'fer', 'mer_db', 'backoff_db_mean', 'valid_run'}));

function y = floor_val(v, f0)
y = v;
y(y == 0) = f0;
end

function e = err_pow(r)
e = sum(r.A.evm_sub .^ 2, 'omitnan');
end

function V = sub_T(T, sc, md)
if isempty(T)
    V = table();
    return;
end
V = sortrows(T(T.intf_type == sc & T.rx_mode == md & isfinite(T.sir_db), :), 'sir_db');
end

function T = load_T(out_dir, mat_names, csv_names)
T = [];
for idx = 1:numel(mat_names)
    fmat = fullfile(out_dir, mat_names(idx));
    fcsv = fullfile(out_dir, csv_names(idx));
    Zt = [];
    if exist(fmat, 'file')
        Z = load(fmat, 'T');
        Zt = Z.T;
    elseif exist(fcsv, 'file')
        Zt = readtable(fcsv, 'TextType', 'string');
    end
    if ~isempty(Zt)
        if isempty(T)
            T = Zt;
        else
            cols = intersect(T.Properties.VariableNames, Zt.Properties.VariableNames, 'stable');
            T = [T(:, cols); Zt(:, cols)];
        end
    end
end
end

function h = hash_file(f)
md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(f, 'r');
c = onCleanup(@() fclose(fid));
while true
    d = fread(fid, 4 * 2^20, '*uint8');
    if isempty(d), break; end
    md.update(d);
end
h = lower(string(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, [])));
end

function save_figs(fig_dir)
figs = findall(0, 'Type', 'figure');
[~, ord] = sort([figs.Number]);
figs = figs(ord);
for i = 1:numel(figs)
    nm = string(get(figs(i), 'Name'));
    if strlength(nm) == 0
        nm = sprintf('fig_%02d', i);
    end
    nm = regexprep(nm, '[^A-Za-z0-9_]+', '_');
    nm = regexprep(nm, '^_+|_+$', '');
    exportgraphics(figs(i), fullfile(fig_dir, sprintf('%s.png', nm)), 'Resolution', 150);
end
end

function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
