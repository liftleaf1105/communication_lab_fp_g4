%% run_22_sim_bj_pbj: SIM category. Clean / BJ / PBJ-narrow / PBJ-half vs SIR, with theory overlay.
% 4-QAM, same receiver as hardware. Operating point (SNR, CFO) is taken from the measured clean
% baseline (results/gates/rf_baseline.mat) when it exists, otherwise SNR 30 dB / CFO 0 (flagged).
% Figures: BER vs SIR (+theory), FER vs SIR, sync/trigger loss (practical vs genie), per-tone BER.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = exp_results_dir('bjpbj_4qam');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

M = 4;
sirs = -5:5:25;
n_frames = 200;
P = ofdm_config('M', M);
S = bjpbj_scenarios(P);

snr = 30; cfo = 0; op_src = 'default (no baseline yet)';
bf = find_result('rf_baseline.mat');
if exist(bf, 'file')
    B = load(bf);
    Tb = B.T(B.T.pass & B.T.M == M, :);
    if ~isempty(Tb)
        snr = median(Tb.snr_td_db); cfo = median(Tb.cfo_mean_hz); op_src = 'measured RF baseline';
    end
end
fprintf('Operating point: SNR %.1f dB, CFO %.0f Hz (%s)\n', snr, cfo, op_src);
for s = 1:numel(S)
    fprintf('  %-11s rho %.2f (%d/48 data tones), Nb %.1f bins, pilots hit %d/4\n', ...
        S(s).name, S(s).rho, round(S(s).rho * 48), S(s).Nb, S(s).pilot_hit);
end

grid = bjpbj_grid(S, sirs, snr, struct('fading', 'none', 'cfo_hz', cfo));
res = eval_run_sim(P, grid, n_frames, {'practical', 'genie_timing'}, 2200);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T.op_source = repmat(string(op_src), height(T), 1);
save(fullfile(out_dir, 'sim_bjpbj.mat'), 'T', 'res', 'S', 'sirs', 'snr', 'cfo', 'n_frames', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_bjpbj.csv'));

% --- Fig 1: BER vs SIR, genie timing (isolates demodulation) with theory ---
figure('Name', 'SIM BER vs SIR (genie timing) + theory'); hold on;
cols = lines(numel(S));
for s = 1:numel(S)
    V = sortrows(T(T.intf_type == S(s).name & T.rx_mode == "genie_timing", :), 'sir_db');
    y = V.ber; z = y == 0; y(z) = 0.5 ./ V.n_bits(z);
    plot(V.sir_db, y, 'o-', 'Color', cols(s, :), 'LineWidth', 1.3, 'DisplayName', char(S(s).name + " (SIM)"));
    th = theory_bj_pbj(P, S(s), sirs, snr, 1.8);
    plot(sirs, max(th, 1e-7), '--', 'Color', cols(s, :), 'DisplayName', char(S(s).name + " theory (+1.8 dB LS loss)"));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
xlabel('SIR (dB)'); ylabel('BER (0 drawn at 0.5/N_{bits})'); legend('Location', 'southwest');
title(sprintf('4-QAM, genie timing, SNR %.0f dB', snr));

% --- Fig 2-3: FER and sync, practical vs genie ---
for md = ["practical", "genie_timing"]
    figure('Name', "SIM FER " + md); hold on;
    for s = 1:numel(S)
        V = sortrows(T(T.intf_type == S(s).name & T.rx_mode == md, :), 'sir_db');
        y = V.fer; z = y == 0; y(z) = 0.5 ./ V.n_frames(z);
        plot(V.sir_db, y, 'o-', 'LineWidth', 1.3, 'DisplayName', char(S(s).name));
    end
    hold off; set(gca, 'YScale', 'log'); grid on; xlabel('SIR (dB)'); ylabel('FER'); legend('Location', 'best');
    title("SIM, FER, " + md, 'Interpreter', 'none');
end
eval_plot_sweep(T, 'sync_rate', 'SIM', 'practical', 'SIM, sync success rate (practical)');

% --- Fig 4: per-tone BER at one mid SIR (where do PBJ errors land?) ---
sir_pick = 10;
figure('Name', sprintf('SIM per-tone BER at SIR %g dB', sir_pick)); hold on;
for s = 1:numel(S)
    r = res(arrayfun(@(q) q.intf_type == S(s).name && q.sir_db == sir_pick && q.rx_mode == "genie_timing", res));
    if isempty(r), continue; end
    plot(P.data_subc, r(1).A.ber_sub, '.-', 'DisplayName', char(S(s).name));
end
xline([-21 -7 7 21], ':', 'HandleVisibility', 'off');
hold off; grid on; xlabel('Subcarrier'); ylabel('BER'); legend('Location', 'best');
title(sprintf('Per-tone BER, SIR %g dB, genie timing (dotted = pilots)', sir_pick));

disp(T(T.rx_mode == "practical", {'label', 'intf_type', 'sir_db', 'sync_rate', 'ber', 'fer', 'evm_pct'}));
