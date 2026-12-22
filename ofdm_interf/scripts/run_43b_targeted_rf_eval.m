%% run_43b_targeted_rf_eval: Offline evaluation of Block 2 Targeted & STS/LTS Spoofing OTA (4-QAM, 0:5:25 dB).
% Evaluates data/targeted_4qam/ (11 attack scenarios x 6 SIRs + 3 controls).
% Outputs: results/preamble_pilot_4qam/rf_targeted.{csv,mat}, figures/rf/01..03_*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('targeted_4qam');
out_dir  = exp_results_dir('preamble_pilot_4qam');
fig_dir  = exp_fig_dir('preamble_pilot_4qam', 'rf');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

files = [dir(fullfile(data_dir, 'RF_ctrl_*_targeted_4qam_*.mat')); ...
         dir(fullfile(data_dir, 'RF_dualtx_*_4qam_*.mat'))];
if isempty(files)
    error('run_43b_targeted_rf_eval: no RF_*.mat in %s', data_dir);
end

n_f = numel(files);
rows = cell(n_f, 11);
for i = 1:n_f
    f = fullfile(files(i).folder, files(i).name);
    Sx = load(f, 'meta', 'recs');
    r = eval_process_rf(f, {'practical', 'full_search'});
    Ap = r(1).A; Af = r(2).A;
    lbl = string(Sx.meta.label);
    if isfield(Sx.meta.condition, 'intf_type')
        itype = string(Sx.meta.condition.intf_type);
    else
        itype = "none";
    end
    sir_v = Inf;
    if ~isempty(Sx.meta.txinj) && isfield(Sx.meta.txinj, 'sir_db')
        sir_v = Sx.meta.txinj.sir_db;
    end
    bo = zeros(numel(Sx.recs), 1);
    favg = nan(numel(Sx.recs), 1);
    for k = 1:numel(Sx.recs)
        txi = Sx.recs(k).txinj;
        if ~isempty(txi) && isfield(txi, 'backoff_db'), bo(k) = txi.backoff_db; end
        if ~isempty(txi) && isfield(txi, 'sir_frame_avg_db'), favg(k) = txi.sir_frame_avg_db; end
    end
    rows(i, :) = {lbl, itype, sir_v, median(favg, 'omitnan'), Ap.sync_rate, Ap.ber, Ap.fer, Ap.mer_db, ...
        Af.sync_rate, Af.ber, mean(bo, 'omitnan')};
end

T = cell2table(rows, 'VariableNames', {'label', 'intf_type', 'sir_db', 'frame_avg_sir_db', ...
    'sync_practical', 'ber_practical', 'fer_practical', 'mer_db', ...
    'sync_fullsearch', 'ber_fullsearch', 'backoff_db_mean'});
T = sortrows(T, {'intf_type', 'sir_db'});
save(fullfile(out_dir, 'rf_targeted.mat'), 'T', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_targeted.csv'));
disp(T);

% --- Fig 1: Time-Selective Attacks (0:5:25 dB) ---
plot_curve_group(T, ["BJ_all", "STS_only", "LTS_only", "Preamble_all", "Payload_only"], ...
    fullfile(fig_dir, '01_RF_TimeSelective_STS_LTS_Preamble.png'), ...
    'OTA Time-Selective Attacks (4-QAM, 0-25 dB): BJ vs STS (1.9%) vs LTS (1.9%) vs Preamble (3.8%) vs Payload');

% --- Fig 2: Pilot-Targeting Attacks (0:5:25 dB) ---
plot_curve_group(T, ["BJ_all", "PBJ_data_only", "PBJ_pilot_hit", "Pilot_only"], ...
    fullfile(fig_dir, '02_RF_Pilot_Targeting_Attacks.png'), ...
    'OTA Pilot-Targeting Attacks (4-QAM, 0-25 dB): BJ vs Data-Only vs Pilot-Hit vs Pilot-Only');

% --- Fig 3: STS/LTS Pattern Spoofing Attacks (0:5:25 dB) ---
plot_curve_group(T, ["BJ_all", "Spoof_STS", "Spoof_LTS", "Spoof_Preamble"], ...
    fullfile(fig_dir, '03_RF_STS_LTS_Spoofing_Attacks.png'), ...
    'OTA STS/LTS Pattern Spoofing Attacks (4-QAM, 0-25 dB): BJ vs Spoof_STS vs Spoof_LTS vs Spoof_Preamble');

function plot_curve_group(T, grp, out_png, ttl)
fig = figure('Position', [60 60 1180 480], 'Color', 'w');
tl = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, ttl, 'FontWeight', 'bold', 'FontSize', 11, 'Interpreter', 'none');
cols = lines(numel(grp));
mkrs = {'s-', 'o-', '^-', 'd-', 'v-'};

nexttile; hold on;
for i = 1:numel(grp)
    V = sortrows(T(T.intf_type == grp(i) & isfinite(T.sir_db), :), 'sir_db');
    if ~isempty(V)
        plot(V.sir_db, V.sync_practical, mkrs{mod(i-1, numel(mkrs))+1}, 'Color', cols(i, :), ...
            'LineWidth', 1.6, 'MarkerSize', 6, 'DisplayName', char(grp(i)));
    end
end
hold off; grid on; ylim([-0.05 1.05]); xlim([-1 26]);
xlabel('Nominal in-burst SIR (dB)'); ylabel('Sync success rate (practical)');
title('Synchronization Rate'); legend('Location', 'southeast', 'Interpreter', 'none');

nexttile; hold on;
for i = 1:numel(grp)
    V = sortrows(T(T.intf_type == grp(i) & isfinite(T.sir_db), :), 'sir_db');
    if ~isempty(V)
        b = V.ber_practical;
        ok = isfinite(b);
        b_plot = b(ok); b_plot(b_plot == 0) = 1e-7;
        plot(V.sir_db(ok), b_plot, mkrs{mod(i-1, numel(mkrs))+1}, 'Color', cols(i, :), ...
            'LineWidth', 1.6, 'MarkerSize', 6, 'DisplayName', char(grp(i)));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]); xlim([-1 26]);
xlabel('Nominal in-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7; omitted if 0% sync)');
title('Bit Error Rate (Decoded Frames)'); legend('Location', 'southwest', 'Interpreter', 'none');

exportgraphics(fig, out_png, 'Resolution', 150);
end
