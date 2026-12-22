%% run_44b_pulse_duty_rf_eval: Offline evaluation of Equal-Average-Power Pulse Duty Cycle Sweep OTA (4-QAM).
% Outputs: results/pulse_4qam/rf_pulse_duty.{csv,mat}, results/pulse_4qam/figures/rf/Duty_01_*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('pulse_duty_4qam');
out_dir  = exp_results_dir('pulse_4qam');
fig_dir  = exp_fig_dir('pulse_4qam', 'rf');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

files = [dir(fullfile(data_dir, 'RF_ctrl_*_pulseduty_4qam_*.mat')); ...
         dir(fullfile(data_dir, 'RF_dualtx_Pulse_d*_4qam_*.mat'))];
if isempty(files)
    error('run_44b_pulse_duty_rf_eval: no RF_*.mat in %s', data_dir);
end

n_f = numel(files);
rows = cell(n_f, 10);
for i = 1:n_f
    f = fullfile(files(i).folder, files(i).name);
    Sx = load(f, 'meta', 'recs');
    r = eval_process_rf(f, {'practical'});
    Ap = r(1).A;
    lbl = string(Sx.meta.label);
    duty = 0; sir_in = Inf;
    if ~isempty(Sx.meta.txinj)
        if isfield(Sx.meta.txinj, 'sir_db'), sir_in = Sx.meta.txinj.sir_db; end
        if strcmpi(Sx.meta.txinj.type, 'awgn'), duty = 1.0;
        elseif isfield(Sx.meta.txinj, 'duty'), duty = Sx.meta.txinj.duty; end
    end
    bo = zeros(numel(Sx.recs), 1); favg = nan(numel(Sx.recs), 1);
    for k = 1:numel(Sx.recs)
        txi = Sx.recs(k).txinj;
        if ~isempty(txi) && isfield(txi, 'backoff_db'), bo(k) = txi.backoff_db; end
        if ~isempty(txi) && isfield(txi, 'sir_frame_avg_db'), favg(k) = txi.sir_frame_avg_db; end
    end
    rows(i, :) = {lbl, duty, sir_in, median(favg, 'omitnan'), Ap.sync_rate, Ap.ber, Ap.fer, Ap.mer_db, ...
        mean(bo, 'omitnan'), Sx.meta.noise_pk};
end

T = cell2table(rows, 'VariableNames', {'label', 'duty_cycle', 'sir_in_burst_db', 'frame_avg_sir_db', ...
    'sync_rate', 'ber', 'fer', 'mer_db', 'backoff_db_mean', 'noise_pk'});
T = sortrows(T, 'duty_cycle');
save(fullfile(out_dir, 'rf_pulse_duty.mat'), 'T', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_pulse_duty.csv'));
disp(T);

V = T(T.duty_cycle > 0, :);
fig = figure('Position', [80 80 1050 440], 'Color', 'w');
tl = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, '4-QAM Dual-TX OTA: Pulse Duty Cycle Sweep at Equal Average Jammer Power (Frame-Avg SIR = +10 dB)', ...
    'FontWeight', 'bold', 'FontSize', 11);

nexttile;
semilogy(V.duty_cycle * 100, max(V.ber, 1e-6), 'o-', 'LineWidth', 1.8, 'MarkerSize', 7);
grid on; ylim([1e-6 1e-1]); xlim([0 105]);
xlabel('Duty Cycle (%) [100% = Continuous BJ]'); ylabel('BER (0 drawn at 1e-6)');
title('BER vs Duty Cycle (Equal Average Power)');

nexttile; hold on;
plot(V.duty_cycle * 100, V.fer * 100, 's-', 'LineWidth', 1.8, 'MarkerSize', 7, 'DisplayName', 'FER (%)');
plot(V.duty_cycle * 100, V.sync_rate * 100, 'd--', 'LineWidth', 1.4, 'MarkerSize', 6, 'DisplayName', 'Sync Rate (%)');
hold off; grid on; ylim([-5 105]); xlim([0 105]);
xlabel('Duty Cycle (%)'); ylabel('Percentage (%)');
title('FER & Sync Rate vs Duty Cycle'); legend('Location', 'best');

exportgraphics(fig, fullfile(fig_dir, 'Duty_01_RF_EqualAvgPower_Sweep.png'), 'Resolution', 150);
