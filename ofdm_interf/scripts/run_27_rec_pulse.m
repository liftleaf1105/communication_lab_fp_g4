%% run_27_rec_pulse: REC category. Clean hardware frames with Pulse jamming added digitally.
% Mirrors run_25_rec_sweep_aj_random (4-QAM, SIR -10:5:25, capture SNR kept, seed0 2300).
% Uses existing results/rf_baseline.mat. No USRP is touched.
% Outputs: results/rec_pulse.mat, results/rec_pulse.csv, results/figures_pulse/REC_*.png.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = fullfile(root, 'results');
fig_dir = fullfile(out_dir, 'figures_pulse');
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

B = load(fullfile(out_dir, 'rf_baseline.mat'));
M = 4;
sirs = -10:5:25;
files = B.baseline_files(contains(B.baseline_files, sprintf('_%dqam', M)));
if isempty(files)
    error('run_27_rec_pulse: no baseline-passing %d-QAM captures. Run run_10 and run_11 first.', M);
end
[refs, P, info] = rec_build_refs(cellstr(files));
fprintf('REC base frames: %d records, %d captured, %d synced, %d kept\n', ...
    info.n_records, info.n_captured, info.n_sync, info.n_kept);

S = pulse_scenarios(P);
cond_grid = bjpbj_grid(S, sirs, Inf);
res = eval_run_rec(refs, P, cond_grid, {'practical', 'full_search', 'genie_timing'}, 2300);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
save(fullfile(out_dir, 'rec_pulse.mat'), 'T', 'res', 'S', 'sirs', 'info', '-v7.3');
writetable(T, fullfile(out_dir, 'rec_pulse.csv'));

for md = ["practical", "genie_timing"]
    eval_plot_sweep(T, 'ber', 'REC', md, "REC (recorded IQ), Pulse BER, " + md);
    eval_plot_sweep(T, 'fer', 'REC', md, "REC (recorded IQ), Pulse FER, " + md);
end
eval_plot_sweep(T, 'sync_rate', 'REC', 'practical', 'REC Pulse, sync success (practical)');
eval_plot_sweep(T, 'evm_pct', 'REC', 'genie_timing', 'REC Pulse, EVM (genie timing)');

% SIM vs REC comparison in the same axes
sf = fullfile(out_dir, 'sim_pulse.mat');
if exist(sf, 'file')
    Sm = load(sf, 'T');
    for md = ["practical", "genie_timing"]
        figure('Name', "SIM_vs_REC_Pulse_BER_" + md); hold on;
        a = sortrows(T(T.intf_type == "Pulse" & T.rx_mode == md, :), 'sir_db');
        b = sortrows(Sm.T(Sm.T.intf_type == "Pulse" & Sm.T.rx_mode == md, :), 'sir_db');
        h = plot(a.sir_db, max(a.ber, 1e-7), 's-', 'LineWidth', 1.3, 'DisplayName', 'Pulse REC');
        plot(b.sir_db, max(b.ber, 1e-7), 'o--', 'Color', h.Color, 'LineWidth', 1.3, 'DisplayName', 'Pulse SIM');
        hold off; set(gca, 'YScale', 'log'); grid on;
        xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
        legend('Location', 'best'); title("SIM vs REC, Pulse BER, " + md, 'Interpreter', 'none');

        figure('Name', "SIM_vs_REC_Pulse_FER_" + md); hold on;
        h = plot(a.sir_db, max(a.fer, 1e-3), 's-', 'LineWidth', 1.3, 'DisplayName', 'Pulse REC');
        plot(b.sir_db, max(b.fer, 1e-3), 'o--', 'Color', h.Color, 'LineWidth', 1.3, 'DisplayName', 'Pulse SIM');
        hold off; set(gca, 'YScale', 'log'); grid on;
        xlabel('In-burst SIR (dB)'); ylabel('FER (0 drawn at 1e-3)');
        legend('Location', 'best'); title("SIM vs REC, Pulse FER, " + md, 'Interpreter', 'none');
    end
end

save_figs(fig_dir, 'REC');
disp(T(T.rx_mode == "practical" | T.rx_mode == "genie_timing", ...
    {'label', 'rx_mode', 'sir_db', 'measured_in_burst_sir_db', 'measured_frame_avg_sir_db', ...
     'jammer_on_fraction', 'sync_rate', 'ber', 'fer', 'mer_db'}));

function save_figs(fig_dir, tag)
figs = findall(0, 'Type', 'figure');
[~, ord] = sort([figs.Number]);
figs = figs(ord);
for i = 1:numel(figs)
    nm = string(get(figs(i), 'Name'));
    if strlength(nm) == 0
        ax = findobj(figs(i), 'Type', 'axes');
        if ~isempty(ax) && ~isempty(ax(1).Title.String)
            nm = string(ax(1).Title.String);
        else
            nm = sprintf('fig_%02d', i);
        end
    end
    nm = regexprep(nm, '[^A-Za-z0-9_]+', '_');
    nm = regexprep(nm, '^_+|_+$', '');
    exportgraphics(figs(i), fullfile(fig_dir, sprintf('%s_%02d_%s.png', tag, i, nm)), 'Resolution', 150);
end
end
