%% run_29_rec_16qam_vs_4qam: Offline REC on 16-QAM clean hardware IQ vs existing 4-QAM REC (all 7 jammers).
% Injects BJ, PBJ_narrow, PBJ_half, Sweep, AJ, Random, and Pulse digitally onto the passing 16-QAM
% clean capture from results/gates/rf_baseline.mat (no USRP touched), and compares directly against 4-QAM
% REC (results/bjpbj_4qam/rec_bjpbj.csv + results/sweep_aj_random_4qam/rec_sweep_aj_random.csv + results/pulse_4qam/rec_pulse.csv).
% Outputs: results/all_jammers_16qam/rec_16qam.{mat,csv}, results/all_jammers_16qam/figures/rec/*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = exp_results_dir('all_jammers_16qam');
fig_dir = exp_fig_dir('all_jammers_16qam', 'rec');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

B = load(find_result('rf_baseline.mat'));
M = 16;
sirs = -5:5:25;
files = B.baseline_files(contains(B.baseline_files, sprintf('_%dqam', M)));
if isempty(files)
    error('run_29_rec_16qam_vs_4qam: no baseline-passing %d-QAM captures in rf_baseline.mat.', M);
end
[refs, P, info] = rec_build_refs(cellstr(files));
fprintf('16-QAM REC base frames: %d records, %d captured, %d synced, %d kept\n', ...
    info.n_records, info.n_captured, info.n_sync, info.n_kept);

S = [bjpbj_scenarios(P, false), bjpbj_scenarios(P, true), pulse_scenarios(P)];
cond_grid = bjpbj_grid(S, sirs, Inf);
res = eval_run_rec(refs, P, cond_grid, {'practical', 'full_search', 'genie_timing'}, 2900);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T.M = repmat(M, height(T), 1);
save(fullfile(out_dir, 'rec_16qam.mat'), 'T', 'res', 'S', 'sirs', 'info', '-v7.3');
writetable(T, fullfile(out_dir, 'rec_16qam.csv'));

% Load 4-QAM REC tables for side-by-side comparison (all 7 jammers)
T4 = load_csvs(["rec_bjpbj.csv", "rec_sweep_aj_random.csv", "rec_pulse.csv"]);
sc_list = ["BJ", "PBJ_narrow", "PBJ_half", "Sweep", "AJ", "Random", "Pulse"];
cols = lines(numel(sc_list));

% --- Fig 1: 16-QAM REC BER (genie_timing) across all 7 scenarios ---
figure('Name', '01_REC_16QAM_BER_genie_all7'); hold on;
for i = 1:numel(sc_list)
    V = sub_T(T, sc_list(i), "genie_timing");
    plot(V.sir_db, floor_zero(V.ber, 1e-7), 'o-', 'Color', cols(i, :), 'LineWidth', 1.4, ...
        'DisplayName', char(sc_list(i) + " (16-QAM)"));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('16-QAM REC (Real Hardware IQ): BER vs In-burst SIR, All 7 Jammers (genie)');

% --- Fig 2: 16-QAM vs 4-QAM BER (genie_timing) ---
sc_cmp = ["BJ", "PBJ_narrow", "Pulse"];
cols_c = lines(numel(sc_cmp));
figure('Name', '02_REC_16QAM_vs_4QAM_BER_genie'); hold on;
for i = 1:numel(sc_cmp)
    V16 = sub_T(T, sc_cmp(i), "genie_timing");
    plot(V16.sir_db, floor_zero(V16.ber, 1e-7), 's-', 'Color', cols_c(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(sc_cmp(i) + " 16-QAM"));
    V4 = sub_T(T4, sc_cmp(i), "genie_timing");
    if ~isempty(V4)
        plot(V4.sir_db, floor_zero(V4.ber, 1e-7), 'o--', 'Color', cols_c(i, :), 'LineWidth', 1.2, ...
            'DisplayName', char(sc_cmp(i) + " 4-QAM"));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('REC 16-QAM vs 4-QAM: BER Comparison (genie timing)');

% --- Fig 3: 16-QAM vs 4-QAM FER (practical) ---
figure('Name', '03_REC_16QAM_vs_4QAM_FER_practical'); hold on;
for i = 1:numel(sc_cmp)
    V16 = sub_T(T, sc_cmp(i), "practical");
    plot(V16.sir_db, floor_zero(V16.fer, 1e-3), 's-', 'Color', cols_c(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(sc_cmp(i) + " 16-QAM"));
    V4 = sub_T(T4, sc_cmp(i), "practical");
    if ~isempty(V4)
        plot(V4.sir_db, floor_zero(V4.fer, 1e-3), 'o--', 'Color', cols_c(i, :), 'LineWidth', 1.2, ...
            'DisplayName', char(sc_cmp(i) + " 4-QAM"));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-4 1.2]);
xlabel('In-burst SIR (dB)'); ylabel('FER (0 drawn at 1e-3)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('REC 16-QAM vs 4-QAM: FER Comparison (practical)');

% --- Fig 4: 16-QAM vs 4-QAM Sync rate (practical) ---
figure('Name', '04_REC_16QAM_vs_4QAM_Sync_practical'); hold on;
for i = 1:numel(sc_cmp)
    V16 = sub_T(T, sc_cmp(i), "practical");
    plot(V16.sir_db, V16.sync_rate, 's-', 'Color', cols_c(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(sc_cmp(i) + " 16-QAM"));
    V4 = sub_T(T4, sc_cmp(i), "practical");
    if ~isempty(V4)
        plot(V4.sir_db, V4.sync_rate, 'o--', 'Color', cols_c(i, :), 'LineWidth', 1.2, ...
            'DisplayName', char(sc_cmp(i) + " 4-QAM"));
    end
end
hold off; grid on; ylim([-0.05 1.05]);
xlabel('In-burst SIR (dB)'); ylabel('Sync success rate');
legend('Location', 'southeast', 'Interpreter', 'none');
title('REC 16-QAM vs 4-QAM: Sync Rate (Preamble Independent of QAM Order)');

% --- Fig 5: Pulse vs BJ at equal frame-avg SIR (16-QAM vs 4-QAM) ---
figure('Name', '05_REC_16QAM_vs_4QAM_Pulse_vs_BJ_frame_avg_SIR'); hold on;
c2 = lines(2);
for i = 1:2
    nm = ["BJ", "Pulse"];
    V16 = sub_T(T, nm(i), "genie_timing");
    plot(V16.measured_frame_avg_sir_db, floor_zero(V16.ber, 1e-7), 's-', 'Color', c2(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(nm(i) + " 16-QAM"));
    V4 = sub_T(T4, nm(i), "genie_timing");
    if ~isempty(V4)
        plot(V4.measured_frame_avg_sir_db, floor_zero(V4.ber, 1e-7), 'o--', 'Color', c2(i, :), 'LineWidth', 1.2, ...
            'DisplayName', char(nm(i) + " 4-QAM"));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('Frame-average SIR (dB) [equal average jammer power]'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pulse vs BJ at Equal Average Power: 16-QAM vs 4-QAM (REC genie)');

% --- Fig 6: 16-QAM vs 4-QAM BER (genie_timing) for Sweep, AJ, Random ---
sc_ext = ["Sweep", "AJ", "Random"];
cols_e = lines(numel(sc_ext));
figure('Name', '06_REC_16QAM_vs_4QAM_BER_genie_Sweep_AJ_Random'); hold on;
for i = 1:numel(sc_ext)
    V16 = sub_T(T, sc_ext(i), "genie_timing");
    plot(V16.sir_db, floor_zero(V16.ber, 1e-7), 's-', 'Color', cols_e(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(sc_ext(i) + " 16-QAM"));
    V4 = sub_T(T4, sc_ext(i), "genie_timing");
    if ~isempty(V4)
        plot(V4.sir_db, floor_zero(V4.ber, 1e-7), 'o--', 'Color', cols_e(i, :), 'LineWidth', 1.2, ...
            'DisplayName', char(sc_ext(i) + " 4-QAM"));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('REC 16-QAM vs 4-QAM: Sweep / AJ / Random BER (genie timing)');

save_figs(fig_dir);
disp('=== 16-QAM REC Summary (genie_timing) ===');
disp(T(T.rx_mode == "genie_timing", {'label', 'intf_type', 'sir_db', 'measured_frame_avg_sir_db', ...
    'sync_rate', 'ber', 'fer', 'mer_db'}));

function V = sub_T(T, sc, md)
if isempty(T)
    V = table();
    return;
end
V = sortrows(T(T.intf_type == sc & T.rx_mode == md & isfinite(T.sir_db), :), 'sir_db');
end

function T = load_csvs(names)
T = [];
for fn = names
    fp = find_result(fn);
    if exist(fp, 'file')
        Zt = readtable(fp, 'TextType', 'string');
        if isempty(T)
            T = Zt;
        else
            cols = intersect(T.Properties.VariableNames, Zt.Properties.VariableNames, 'stable');
            T = [T(:, cols); Zt(:, cols)];
        end
    end
end
end

function y = floor_zero(v, f0)
y = v;
y(y == 0) = f0;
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
