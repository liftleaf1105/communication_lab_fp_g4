%% run_25_rec_sweep_aj_random: REC category. The SAME clean hardware frames get Sweep / AJ / Random
% added digitally. Same settings as run_23 (SIR -5:5:25, capture SNR kept, seed0 2300); only the
% scenario set (bjpbj_scenarios(P, true)) and the output files differ.
% Needs run_10 + run_11 PASS (results/gates/rf_baseline.mat). No USRP is touched.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = exp_results_dir('sweep_aj_random_4qam');
B = load(find_result('rf_baseline.mat'));
M = 4;
sirs = -5:5:25;
files = B.baseline_files(contains(B.baseline_files, sprintf('_%dqam', M)));
if isempty(files)
    error('run_25_rec_sweep_aj_random: no baseline-passing %d-QAM captures. Run run_10 and run_11 first.', M);
end
[refs, P, info] = rec_build_refs(cellstr(files));
fprintf('REC base frames: %d records, %d captured, %d synced, %d kept\n', ...
    info.n_records, info.n_captured, info.n_sync, info.n_kept);
S = bjpbj_scenarios(P, true);
grid = bjpbj_grid(S, sirs, Inf);
res = eval_run_rec(refs, P, grid, {'practical', 'full_search', 'genie_timing'}, 2300);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
save(fullfile(out_dir, 'rec_sweep_aj_random.mat'), 'T', 'res', 'S', 'sirs', 'info', '-v7.3');
writetable(T, fullfile(out_dir, 'rec_sweep_aj_random.csv'));

for md = ["practical", "genie_timing"]
    eval_plot_sweep(T, 'ber', 'REC', md, "REC (recorded IQ), BER, " + md);
    eval_plot_sweep(T, 'fer', 'REC', md, "REC (recorded IQ), FER, " + md);
end
eval_plot_sweep(T, 'sync_rate', 'REC', 'practical', 'REC, sync success (practical)');
eval_plot_sweep(T, 'evm_pct', 'REC', 'genie_timing', 'REC, EVM (genie timing)');

% SIM vs REC in the same axes (different line styles, separate categories)
sf = find_result('sim_sweep_aj_random.mat');
if exist(sf, 'file')
    Sm = load(sf, 'T');
    for md = ["practical", "genie_timing"]
        figure('Name', "SIM vs REC FER " + md); hold on;
        for s = 1:numel(S)
            a = sortrows(T(T.intf_type == S(s).name & T.rx_mode == md, :), 'sir_db');
            b = sortrows(Sm.T(Sm.T.intf_type == S(s).name & Sm.T.rx_mode == md, :), 'sir_db');
            h = plot(a.sir_db, max(a.fer, 1e-3), 's-', 'LineWidth', 1.3, 'DisplayName', char(S(s).name + " REC"));
            plot(b.sir_db, max(b.fer, 1e-3), 'o--', 'Color', h.Color, 'DisplayName', char(S(s).name + " SIM"));
        end
        hold off; set(gca, 'YScale', 'log'); grid on; xlabel('SIR (dB)'); ylabel('FER (0 drawn at 1e-3)');
        legend('Location', 'best'); title("SIM vs REC, FER, " + md, 'Interpreter', 'none');
    end
end

% Save every figure of this script so the PNGs can be rebuilt from the repository.
eval_save_figs(exp_fig_dir('sweep_aj_random_4qam', 'rec'));
