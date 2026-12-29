%% run_54_ofdm_im_rf_eval: Offline evaluation of OFDM-IM (4,3,4-QAM Interleaved) vs Classical 4-QAM OTA.
% Full SIR sweep: Clean, BJ (0:5:25 dB), PBJ_narrow (0:5:25 dB), Pulse (-10:5:25 dB).
% Outputs: results/ofdm_im/rf_ofdm_im_vs_lab5.{csv,mat}, results/ofdm_im/figures/rf/OTA_01..02_*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('ofdm_im_4qam');
out_dir  = exp_results_dir('ofdm_im');
fig_dir  = exp_fig_dir('ofdm_im', 'rf');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

files = dir(fullfile(data_dir, 'RF_*.mat'));
if isempty(files)
    error('run_54_ofdm_im_rf_eval: no RF_*.mat in %s', data_dir);
end

n_f = numel(files);
rows = cell(n_f, 9);
for i = 1:n_f
    f = fullfile(files(i).folder, files(i).name);
    Sx = load(f, 'meta', 'recs');
    P = Sx.meta.P;
    is_im = isfield(Sx.meta, 'IM') && ~isempty(Sx.meta.IM);
    if is_im
        IM = Sx.meta.IM;
        scheme = "OFDM_IM_4_3_interl";
    else
        scheme = "OFDM_4QAM";
    end
    itype = "Clean";
    if isfield(Sx.meta.condition, 'intf_type'), itype = string(Sx.meta.condition.intf_type); end
    sir_v = Inf;
    if ~isempty(Sx.meta.txinj) && isfield(Sx.meta.txinj, 'sir_db'), sir_v = Sx.meta.txinj.sir_db; end

    recs = Sx.recs;
    n_tot = numel(recs);
    n_sync = 0; n_bits = 0; n_err = 0; n_fer = 0;
    for k = 1:n_tot
        if string(recs(k).outcome) ~= "captured"
            n_fer = n_fer + 1;
            continue;
        end
        rec = struct('rx', recs(k).rx, 'g', recs(k).g, 'tx_bits', recs(k).tx_bits);
        if is_im
            F = im_rx_frame(rec, P, IM, 'practical');
        else
            F = rx_process_record(rec, P, 'practical');
        end
        if F.sync_ok
            n_sync = n_sync + 1;
            n_bits = n_bits + F.n_bits;
            n_err  = n_err  + F.n_err;
            n_fer  = n_fer  + double(F.n_err > 0);
        else
            n_fer = n_fer + 1;
        end
    end
    sync_r = n_sync / n_tot;
    if n_bits > 0, ber = n_err / n_bits; else, ber = NaN; end
    fer = n_fer / n_tot;
    rows(i, :) = {string(Sx.meta.label), scheme, itype, sir_v, n_tot, sync_r, ber, fer, Sx.meta.noise_pk};
end

T = cell2table(rows, 'VariableNames', {'label', 'scheme', 'intf_type', 'sir_db', 'n_frames', ...
    'sync_rate', 'ber', 'fer', 'noise_pk'});
T = sortrows(T, {'intf_type', 'sir_db', 'scheme'});
save(fullfile(out_dir, 'rf_ofdm_im_vs_lab5.mat'), 'T', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_ofdm_im_vs_lab5.csv'));
disp(T);

% --- Fig 1: BER Curves (BJ, PBJ_narrow, Pulse) ---
scns = ["BJ", "PBJ_narrow", "Pulse"];
fig1 = figure('Position', [50 60 1280 420], 'Color', 'w');
tl1 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl1, 'USRP Dual-TX OTA (Equal Rate 9,600 bits/frame & Equal Power): BER vs Nominal SIR', 'FontWeight', 'bold', 'FontSize', 11);
for i = 1:numel(scns)
    nexttile; hold on;
    V1 = sortrows(T(T.intf_type == scns(i) & T.scheme == "OFDM_4QAM" & isfinite(T.sir_db), :), 'sir_db');
    V2 = sortrows(T(T.intf_type == scns(i) & T.scheme == "OFDM_IM_4_3_interl" & isfinite(T.sir_db), :), 'sir_db');
    plot_ber(V1, 's--', 'Classical 4-QAM OFDM');
    plot_ber(V2, 'o-',  'OFDM-IM (4,3,4-QAM) Interleaved');
    hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
    xlabel('Nominal in-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
    title(char(scns(i)), 'Interpreter', 'none');
    if i == 1, legend('Location', 'northeast', 'FontSize', 8); end
end
exportgraphics(fig1, fullfile(fig_dir, 'OTA_01_OFDM_IM_vs_Classical_BER_Curves.png'), 'Resolution', 150);

% --- Fig 2: FER Curves (BJ, PBJ_narrow, Pulse) ---
fig2 = figure('Position', [50 80 1280 420], 'Color', 'w');
tl2 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl2, 'USRP Dual-TX OTA (Equal Rate 9,600 bits/frame & Equal Power): FER vs Nominal SIR', 'FontWeight', 'bold', 'FontSize', 11);
for i = 1:numel(scns)
    nexttile; hold on;
    V1 = sortrows(T(T.intf_type == scns(i) & T.scheme == "OFDM_4QAM" & isfinite(T.sir_db), :), 'sir_db');
    V2 = sortrows(T(T.intf_type == scns(i) & T.scheme == "OFDM_IM_4_3_interl" & isfinite(T.sir_db), :), 'sir_db');
    if ~isempty(V1), plot(V1.sir_db, V1.fer * 100, 's--', 'LineWidth', 1.5, 'DisplayName', 'Classical 4-QAM OFDM'); end
    if ~isempty(V2), plot(V2.sir_db, V2.fer * 100, 'o-',  'LineWidth', 1.7, 'DisplayName', 'OFDM-IM (4,3,4-QAM) Interleaved'); end
    hold off; grid on; ylim([-5 105]);
    xlabel('Nominal in-burst SIR (dB)'); ylabel('FER (%)');
    title(char(scns(i)), 'Interpreter', 'none');
    if i == 1, legend('Location', 'northeast', 'FontSize', 8); end
end
exportgraphics(fig2, fullfile(fig_dir, 'OTA_02_OFDM_IM_vs_Classical_FER_Curves.png'), 'Resolution', 150);

function plot_ber(V, sty, name)
if isempty(V), return; end
ok = isfinite(V.ber);
b = V.ber(ok); b(b == 0) = 1e-7;
plot(V.sir_db(ok), b, sty, 'LineWidth', 1.6, 'MarkerSize', 6, 'DisplayName', name);
end
