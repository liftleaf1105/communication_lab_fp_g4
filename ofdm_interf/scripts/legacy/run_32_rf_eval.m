%% run_32_rf_eval: offline receiver + metrics for all RF captures (category RF)
% LEGACY: tone / narrowband / co-channel OFDM / pulsed experiment from before the BJ-PBJ framework (its results were never committed);
% superseded by run_22 ... run_39. Kept for reference and moved to scripts/legacy/, so the repository root is three levels up.
% RF rows are reported next to (never pooled with) REC and SIM rows of the same nominal condition.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(root));
data_dir = exp_data_dir('legacy');
out_dir = exp_results_dir('legacy');

files = [dir(fullfile(data_dir, 'RF_ctrl_*.mat')); dir(fullfile(data_dir, 'RF_txinj_*.mat')); ...
    dir(fullfile(data_dir, 'RF_ota_*.mat'))];
res = struct('category', {}, 'source', {}, 'label', {}, 'intf_type', {}, 'sir_db', {}, ...
    'snr_db', {}, 'rx_mode', {}, 'A', {}, 'Fs', {});
gate_info = table();
for i = 1:numel(files)
    f = fullfile(files(i).folder, files(i).name);
    res = [res, eval_process_rf(f, {'practical', 'full_search'})]; %#ok<AGROW>
    m = load(f, 'meta');
    gate_info = [gate_info; table(string(m.meta.label), m.meta.gate, m.meta.noise_rms, ...
        'VariableNames', {'label', 'gate', 'noise_rms'})]; %#ok<AGROW>
end
T = eval_results_table(res);

% Drift check: clean controls before/after the sweep must agree (MER within 1 dB, no frame errors)
ctrl = T(startsWith(T.label, 'ctrl_') & T.rx_mode == "practical", :);
disp(ctrl(:, {'label', 'sync_rate', 'ber', 'fer', 'mer_db', 'cfo_mean_hz'}));
if height(ctrl) >= 2 && (max(ctrl.mer_db) - min(ctrl.mer_db) > 1 || any(ctrl.fer > 0.01))
    warning('Clean controls disagree: the setup drifted during the sweep, impaired results are not reliable.');
end

% Over-the-air SIR estimate: P_I = rms_on^2 - rms_off^2, P_S = SNR_clean * rms_off^2
ota_on = gate_info(contains(gate_info.label, 'ota_') & contains(gate_info.label, '_on_'), :);
for i = 1:height(ota_on)
    off_lbl = replace(ota_on.label(i), '_on_', '_off_');
    j = find(gate_info.label == off_lbl, 1);
    r_off = T(T.label == off_lbl & T.rx_mode == "practical", :);
    if isempty(j) || isempty(r_off)
        continue;
    end
    p_i = ota_on.noise_rms(i)^2 - gate_info.noise_rms(j)^2;
    p_s = 10^(r_off.snr_td_db(1) / 10) * gate_info.noise_rms(j)^2;
    sir = 10 * log10(p_s / max(p_i, eps));
    T.sir_db(T.label == ota_on.label(i)) = sir;
    fprintf('%s: estimated SIR %.1f dB (interferer raises the noise floor by %.1f dB)\n', ...
        ota_on.label(i), sir, 20 * log10(ota_on.noise_rms(i) / gate_info.noise_rms(j)));
end

save(fullfile(out_dir, 'rf_eval.mat'), 'T', 'res', 'gate_info', '-v7.3');
writetable(T, fullfile(out_dir, 'rf_eval.csv'));
eval_plot_sweep(T, 'fer', 'RF', 'practical', 'RF (TX-injected), FER, practical');
eval_plot_sweep(T, 'fer', 'RF', 'full_search', 'RF (TX-injected), FER, full search');
eval_plot_sweep(T, 'ber', 'RF', 'practical', 'RF (TX-injected), BER, practical');
eval_plot_sweep(T, 'evm_pct', 'RF', 'practical', 'RF (TX-injected), EVM, practical');

% Side by side with REC at the same nominal settings (separate lines, same axes)
if exist(fullfile(out_dir, 'rec_eval.mat'), 'file')
    R = load(fullfile(out_dir, 'rec_eval.mat'), 'T');
    for ty = ["tone", "narrowband", "ofdm", "pulsed"]
        figure('Name', "RF vs REC: " + ty);
        a = sortrows(T(T.intf_type == "txinj_" + ty & T.rx_mode == "practical", :), 'sir_db');
        b = sortrows(R.T(R.T.intf_type == "4qam_" + ty & R.T.rx_mode == "practical", :), 'sir_db');
        semilogy(a.sir_db, max(a.fer, 1e-3), 's-', 'LineWidth', 1.3, 'DisplayName', 'RF (TX-injected)'); hold on;
        semilogy(b.sir_db, max(b.fer, 1e-3), 'o--', 'LineWidth', 1.3, 'DisplayName', 'REC (recorded IQ)'); hold off;
        grid on; xlabel('SIR (dB)'); ylabel('FER (0 drawn at 1e-3)'); legend('Location', 'best');
        title("4-QAM, " + ty + ", practical receiver");
    end
end
