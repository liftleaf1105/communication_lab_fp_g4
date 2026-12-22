%% run_39c_16qam_all7_rf_eval: Offline evaluation of run_39 16-QAM dual-TX RF sessions.
% Evaluates data/all_jammers_16qam/ (BJ, PBJ_narrow, Pulse, Sweep + 3 clean controls):
%   - practical and full_search modes
%   - 16-QAM drift rule: MER spread <= 1 dB and sync_rate >= 0.99 across controls
%     (clean 16-QAM at MER ~22-24 dB has inherent bit errors so FER > 0.01 is expected)
%   - Received-SIR offset estimation against results/all_jammers_16qam/rec_16qam.mat
%   - G4 bit-exact replay + SHA-256 checksums -> results/all_jammers_16qam/capture_checksums_rf_16qam_<date>.csv
%   - Plots into results/all_jammers_16qam/figures/rf_all7/
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('all_jammers_16qam');
out_dir = exp_results_dir('all_jammers_16qam');
fig_dir = exp_fig_dir('all_jammers_16qam', 'rf_all7');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

files = dir(fullfile(data_dir, 'RF_dualtx_*_16qam_*.mat'));
ctrl = dir(fullfile(data_dir, 'RF_ctrl_*_16qam_*.mat'));
if isempty(files)
    error('run_39c_16qam_all7_rf_eval: no RF_dualtx_*_16qam_*.mat in %s (run run_39 first).', data_dir);
end
all_files = [ctrl; files];
n_files = numel(all_files);
modes = {'practical', 'full_search'};
res_cells = cell(n_files, 1);
extra = repmat(struct('source', "", 'backoff_db_mean', 0, 'backoff_db_max', 0), n_files, 1);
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
    extra(i) = struct('source', string(f), 'backoff_db_mean', mean(bo), 'backoff_db_max', max(bo));
end
res = [res_cells{:}];

Tchk = cell2table(chk_rows, 'VariableNames', {'file', 'sha256', 'bytes', 'replay_ok'});
day_str = char(datetime('now', 'Format', 'yyyyMMdd'));
writetable(Tchk, fullfile(out_dir, sprintf('capture_checksums_rf_16qam_all7_%s.csv', day_str)));
fprintf('Replay & SHA-256 check: %d/%d files PASS\n', sum(Tchk.replay_ok), height(Tchk));

res = bjpbj_relabel(res);
P = ofdm_config('M', 16);
S = [bjpbj_scenarios(P, false), bjpbj_scenarios(P, true), pulse_scenarios(P)];
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T = outerjoin(T, struct2table(extra), 'Keys', 'source', 'MergeKeys', true, 'Type', 'left');
T.M = repmat(16, height(T), 1);

% 16-QAM drift check: MER spread <= 1 dB and sync_rate >= 0.99 across controls
c = T(startsWith(T.label, 'ctrl_') & T.rx_mode == "practical", :);
drift_ok = height(c) >= 2 && (max(c.mer_db) - min(c.mer_db)) <= 1 && all(c.sync_rate >= 0.99);
fprintf('16-QAM Clean controls: MER %s dB, Sync %s, FER %s -> %s\n', ...
    mat2str(round(c.mer_db', 2)), mat2str(c.sync_rate'), mat2str(c.fer'), ternary(drift_ok, 'consistent', 'DRIFT'));
T.valid_run = repmat(drift_ok, height(T), 1);

% Received-SIR estimate against rec_16qam.mat
O = table();
T.rx_sir_est_db = nan(height(T), 1);
rec_file = find_result('rec_16qam.mat');
if exist(rec_file, 'file')
    Z = load(rec_file, 'res');
    rec = Z.res;
    e0_rec = mean(arrayfun(@(r) err_pow(r), rec(string({rec.intf_type}) == "none" & string({rec.rx_mode}) == "genie_timing")));
    rc = res(startsWith(string({res.label}), 'ctrl_') & string({res.rx_mode}) == "practical");
    e0_rf = mean(arrayfun(@(r) err_pow(r), rc));
    rj = res(~startsWith(string({res.label}), 'ctrl_') & string({res.rx_mode}) == "practical");
    for r = rj(:)'
        m = rec(string({rec.intf_type}) == r.intf_type & [rec.sir_db] == r.sir_db & string({rec.rx_mode}) == "genie_timing");
        if isempty(m), continue; end
        E_rf = err_pow(r) - e0_rf;
        E_rec = err_pow(m(1)) - e0_rec;
        e_nom = numel(P.data_idx) * 10^(-r.sir_db / 10);
        % Guard against single-frame REC demod explosion (e.g. PBJ_narrow 10 dB frame #100)
        used = r.A.n_decoded >= 90 && E_rec > 3 * e0_rec && E_rec < 6 * e_nom && E_rf > 0;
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
        end
        writetable(O, fullfile(out_dir, 'rf_16qam_all7_sir_offset.csv'));
    end
end
save(fullfile(out_dir, 'rf_16qam_all7.mat'), 'T', 'res', 'O', 'Tchk', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_16qam_all7.csv'));

all_order = ["BJ", "PBJ_narrow", "PBJ_half", "Sweep", "AJ", "Random", "Pulse"];
present = reshape(unique(T.intf_type(isfinite(T.sir_db)), 'stable'), 1, []);
sc_list = [all_order(ismember(all_order, present)), setdiff(present, all_order, 'stable')];
cols = lines(numel(sc_list));
Trec16 = load_csv('rec_16qam.csv');
T4_rf = load_csvs(["rf_bjpbj.csv", "rf_sweep_aj_random.csv", "rf_pulse.csv"]);
T4_rerun = load_csv('rf_pbj_narrow_rerun_20261212.csv');
if ~isempty(T4_rf) && ~isempty(T4_rerun)
    % Replace contaminated 12/12 afternoon 4-QAM PBJ_narrow 20/25 dB points with clean evening rerun
    drop = T4_rf.intf_type == "PBJ_narrow" & ismember(T4_rf.sir_db, [20 25]);
    T4_rf(drop, :) = [];
    T4_rerun_sub = T4_rerun(T4_rerun.intf_type == "PBJ_narrow" & ismember(T4_rerun.sir_db, [20 25]), :);
    cols_c = intersect(T4_rf.Properties.VariableNames, T4_rerun_sub.Properties.VariableNames, 'stable');
    T4_rf = [T4_rf(:, cols_c); T4_rerun_sub(:, cols_c)];
end

% --- Fig 1: 16-QAM RF BER vs nominal SIR ---
figure('Name', '01_RF_16QAM_BER_vs_nominal_SIR'); hold on;
for i = 1:numel(sc_list)
    V = sub_T(T, sc_list(i), "practical");
    plot(V.sir_db, floor_val(V.ber, 1e-7), 's-', 'Color', cols(i, :), 'LineWidth', 1.5, 'DisplayName', char(sc_list(i)));
end
yline(mean(c.ber), 'k:', '16-QAM clean ctrl BER', 'LineWidth', 1.1, ...
    'LabelHorizontalAlignment', 'left', 'LabelVerticalAlignment', 'top', 'HandleVisibility', 'off');
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-7 1]);
xlabel('Nominal in-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('16-QAM Dual-TX OTA (RF): BER vs Nominal In-burst SIR');

% --- Fig 2: 16-QAM RF (shifted to est. RX SIR) vs 16-QAM REC (genie) ---
figure('Name', '02_RF_16QAM_vs_REC_16QAM_est_RX_SIR'); hold on;
for i = 1:numel(sc_list)
    Vrf = sub_T(T, sc_list(i), "practical");
    Vrec = sub_T(Trec16, sc_list(i), "genie_timing");
    if any(isfinite(Vrf.rx_sir_est_db))
        plot(Vrf.rx_sir_est_db, floor_val(Vrf.ber, 1e-7), 's-', 'Color', cols(i, :), 'LineWidth', 1.5, ...
            'DisplayName', char(sc_list(i) + " RF (est. RX SIR)"));
    else
        plot(Vrf.sir_db, floor_val(Vrf.ber, 1e-7), 's-', 'Color', cols(i, :), 'LineWidth', 1.5, ...
            'DisplayName', char(sc_list(i) + " RF (nominal)"));
    end
    if ~isempty(Vrec)
        plot(Vrec.sir_db, floor_val(Vrec.ber, 1e-7), 'o--', 'Color', cols(i, :), 'LineWidth', 1.1, ...
            'DisplayName', char(sc_list(i) + " REC (genie)"));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-7 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER');
legend('Location', 'southwest', 'Interpreter', 'none', 'FontSize', 7.5, 'NumColumns', 2);
title('16-QAM RF (Shifted to Est. RX SIR) vs 16-QAM REC');

% --- Fig 3: 16-QAM RF Sync rate ---
figure('Name', '03_RF_16QAM_Sync_practical'); hold on;
for i = 1:numel(sc_list)
    V = sub_T(T, sc_list(i), "practical");
    plot(V.sir_db, V.sync_rate, 's-', 'Color', cols(i, :), 'LineWidth', 1.5, 'DisplayName', char(sc_list(i)));
end
hold off; grid on; ylim([-0.05 1.05]);
xlabel('Nominal in-burst SIR (dB)'); ylabel('Sync success rate');
legend('Location', 'southeast', 'Interpreter', 'none');
title('16-QAM Dual-TX OTA (RF): Sync Rate (practical)');

% --- Fig 4: 16-QAM RF vs 4-QAM RF (nominal SIR) ---
figure('Name', '04_RF_16QAM_vs_4QAM_BER_nominal'); hold on;
for i = 1:numel(sc_list)
    V16 = sub_T(T, sc_list(i), "practical");
    plot(V16.sir_db, floor_val(V16.ber, 1e-7), 's-', 'Color', cols(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(sc_list(i) + " 16-QAM RF"));
    V4 = sub_T(T4_rf, sc_list(i), "practical");
    if ~isempty(V4)
        G4 = groupsummary(V4, 'sir_db', 'median', 'ber');
        plot(G4.sir_db, floor_val(G4.median_ber, 1e-7), 'o--', 'Color', cols(i, :), 'LineWidth', 1.1, ...
            'DisplayName', char(sc_list(i) + " 4-QAM RF"));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('Nominal in-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('16-QAM RF vs 4-QAM RF: BER at Same Nominal SIR');

% --- Fig 5: 16-QAM RF Pulse vs BJ at equal Frame-avg SIR ---
figure('Name', '05_RF_16QAM_Pulse_vs_BJ_frame_avg_SIR'); hold on;
Vbj = sub_T(T, "BJ", "practical");
Vpu = sub_T(T, "Pulse", "practical");
plot(Vbj.measured_frame_avg_sir_db, floor_val(Vbj.ber, 1e-7), 's-', 'LineWidth', 1.5, 'DisplayName', 'BJ 16-QAM RF (nominal)');
plot(Vpu.measured_frame_avg_sir_db, floor_val(Vpu.ber, 1e-7), 'o-', 'LineWidth', 1.5, 'DisplayName', 'Pulse 16-QAM RF (nominal)');
Vbj_r = sub_T(Trec16, "BJ", "genie_timing");
Vpu_r = sub_T(Trec16, "Pulse", "genie_timing");
if ~isempty(Vbj_r), plot(Vbj_r.measured_frame_avg_sir_db, floor_val(Vbj_r.ber, 1e-7), 's--', 'LineWidth', 1.1, 'DisplayName', 'BJ 16-QAM REC'); end
if ~isempty(Vpu_r), plot(Vpu_r.measured_frame_avg_sir_db, floor_val(Vpu_r.ber, 1e-7), 'o--', 'LineWidth', 1.1, 'DisplayName', 'Pulse 16-QAM REC'); end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-7 1]);
xlabel('Frame-average SIR (dB) [equal average jammer power]'); ylabel('BER');
legend('Location', 'southwest', 'Interpreter', 'none');
title('16-QAM Pulse (10% duty) vs BJ at Equal Frame-Average SIR');

save_figs(fig_dir);
disp(T(T.rx_mode == "practical", {'label', 'intf_type', 'sir_db', 'measured_frame_avg_sir_db', ...
    'rx_sir_est_db', 'sync_rate', 'ber', 'fer', 'mer_db', 'backoff_db_mean', 'valid_run'}));

function y = floor_val(v, f0)
y = v; y(y == 0) = f0;
end
function e = err_pow(r)
e = sum(r.A.evm_sub .^ 2, 'omitnan');
end
function V = sub_T(T, sc, md)
if isempty(T), V = table(); return; end
V = sortrows(T(T.intf_type == sc & T.rx_mode == md & isfinite(T.sir_db), :), 'sir_db');
end
function T = load_csv(name)
fp = find_result(name);
if exist(fp, 'file'), T = readtable(fp, 'TextType', 'string'); else, T = []; end
end
function T = load_csvs(names)
T = [];
for fn = names
    Zt = load_csv(char(fn));
    if ~isempty(Zt)
        if isempty(T), T = Zt;
        else
            cols = intersect(T.Properties.VariableNames, Zt.Properties.VariableNames, 'stable');
            T = [T(:, cols); Zt(:, cols)];
        end
    end
end
end
function h = hash_file(f)
md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(f, 'r'); c = onCleanup(@() fclose(fid));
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
    if strlength(nm) == 0, nm = sprintf('fig_%02d', i); end
    nm = regexprep(nm, '[^A-Za-z0-9_]+', '_');
    nm = regexprep(nm, '^_+|_+$', '');
    exportgraphics(figs(i), fullfile(fig_dir, sprintf('%s.png', nm)), 'Resolution', 150);
end
end
function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
