%% run_26_sim_pulse: SIM category. Clean / Pulse vs in-burst SIR, with ideal-CSI theory overlay.
% Mirrors run_24_sim_sweep_aj_random (4-QAM, 200 frames, seed0 2200, operating point from
% results/rf_baseline.mat or SNR 30 dB / CFO 0), using pulse_scenarios(P) over SIR -10:5:25 dB.
% Outputs: results/sim_pulse.mat, results/sim_pulse.csv, results/figures_pulse/*.png.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = fullfile(root, 'results');
fig_dir = fullfile(out_dir, 'figures_pulse');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

M = 4;
sirs = -10:5:25;
n_frames = 200;
P = ofdm_config('M', M);
S = pulse_scenarios(P);

snr = 30; cfo = 0; op_src = 'default (no baseline yet)';
bf = fullfile(out_dir, 'rf_baseline.mat');
if exist(bf, 'file')
    B = load(bf);
    Tb = B.T(B.T.pass & B.T.M == M, :);
    if ~isempty(Tb)
        snr = median(Tb.snr_td_db);
        cfo = median(Tb.cfo_mean_hz);
        op_src = 'measured RF baseline';
    end
end
fprintf('Operating point: SNR %.1f dB, CFO %.0f Hz (%s)\n', snr, cfo, op_src);
fprintf('  %-11s duty %.2f, period %d samples (%.2f ms), base %s\n', ...
    S(1).name, S(1).intf.duty, S(1).intf.period, 1e3 * S(1).intf.period / P.fs, S(1).intf.pulse_base);

cond_grid = bjpbj_grid(S, sirs, snr, struct('fading', 'none', 'cfo_hz', cfo));
res = eval_run_sim(P, cond_grid, n_frames, {'practical', 'genie_timing'}, 2200);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T.op_source = repmat(string(op_src), height(T), 1);
save(fullfile(out_dir, 'sim_pulse.mat'), 'T', 'res', 'S', 'sirs', 'snr', 'cfo', 'n_frames', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_pulse.csv'));

% --- Fig 1: BER vs in-burst SIR, genie timing + phase-averaged ideal-CSI theory ---
figure('Name', 'SIM_Pulse_BER_genie_vs_theory'); hold on;
V = sortrows(T(T.intf_type == "Pulse" & T.rx_mode == "genie_timing", :), 'sir_db');
y = V.ber; z = y == 0; y(z) = 0.5 ./ V.n_bits(z);
h = plot(V.sir_db, y, 'o-', 'LineWidth', 1.4, 'DisplayName', 'Pulse (SIM genie)');
th_ls = theory_pulse(P, S(1), sirs, snr, 1.8);
th_id = theory_pulse(P, S(1), sirs, snr, 0.0);
plot(sirs, max(th_ls, 1e-7), '--', 'Color', h.Color, 'LineWidth', 1.2, ...
    'DisplayName', 'Pulse theory (+1.8 dB LS loss)');
plot(sirs, max(th_id, 1e-7), ':', 'Color', h.Color, 'LineWidth', 1.1, ...
    'DisplayName', 'Pulse theory (ideal CSI)');
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 0.5/N_{bits})');
legend('Location', 'southwest');
title(sprintf('SIM Pulse (duty 0.1, period 1 ms), 4-QAM, genie timing, SNR %.0f dB', snr));

% --- Fig 2-3: FER, practical vs genie ---
for md = ["practical", "genie_timing"]
    figure('Name', "SIM_Pulse_FER_" + md); hold on;
    Vm = sortrows(T(T.intf_type == "Pulse" & T.rx_mode == md, :), 'sir_db');
    ym = Vm.fer; zm = ym == 0; ym(zm) = 0.5 ./ Vm.n_frames(zm);
    plot(Vm.sir_db, ym, 'o-', 'LineWidth', 1.3, 'DisplayName', 'Pulse');
    hold off; set(gca, 'YScale', 'log'); grid on;
    xlabel('In-burst SIR (dB)'); ylabel('FER'); legend('Location', 'best');
    title("SIM Pulse, FER, " + md, 'Interpreter', 'none');
end
eval_plot_sweep(T, 'sync_rate', 'SIM', 'practical', 'SIM Pulse, sync success rate (practical)');

% --- Fig 5: per-tone BER at SIR = 10 dB ---
sir_pick = 10;
figure('Name', sprintf('SIM_Pulse_pertone_BER_SIR_%gdB', sir_pick)); hold on;
rp = res(arrayfun(@(q) q.intf_type == "Pulse" && q.sir_db == sir_pick && q.rx_mode == "genie_timing", res));
if ~isempty(rp)
    plot(P.data_subc, rp(1).A.ber_sub, '.-', 'DisplayName', 'Pulse');
end
xline([-21 -7 7 21], ':', 'HandleVisibility', 'off');
hold off; grid on; xlabel('Subcarrier'); ylabel('BER'); legend('Location', 'best');
title(sprintf('SIM Pulse per-tone BER, in-burst SIR %g dB, genie timing', sir_pick));

% --- Fig 6-9: all 7 scenarios together (if sim_bjpbj.csv and sim_sweep_aj_random.csv exist) ---
c_all = {'category', 'intf_type', 'rx_mode', 'sir_db', 'n_bits', 'n_frames', 'ber', 'fer', 'sync_rate', 'evm_pct'};
Tall = T(:, c_all);
for fn = ["sim_bjpbj.csv", "sim_sweep_aj_random.csv"]
    fp = fullfile(out_dir, fn);
    if exist(fp, 'file')
        Tx = readtable(fp, 'TextType', 'string');
        Tall = [Tx(:, c_all); Tall]; %#ok<AGROW>
    end
end
if numel(unique(Tall.intf_type)) > 2
    eval_plot_sweep(Tall, 'ber', 'SIM', 'genie_timing', 'SIM, BER, genie timing, all 7 scenarios');
    eval_plot_sweep(Tall, 'ber', 'SIM', 'practical', 'SIM, BER, practical, all 7 scenarios');
    eval_plot_sweep(Tall, 'fer', 'SIM', 'practical', 'SIM, FER, practical, all 7 scenarios');
    eval_plot_sweep(Tall, 'sync_rate', 'SIM', 'practical', 'SIM, sync success rate (practical), all 7 scenarios');
end

save_figs(fig_dir, 'SIM');
disp(T(T.rx_mode == "practical", {'label', 'intf_type', 'sir_db', 'measured_in_burst_sir_db', ...
    'measured_frame_avg_sir_db', 'jammer_on_fraction', 'sync_rate', 'ber', 'fer', 'evm_pct'}));

function th = theory_pulse(P, scn, sirs, snr_td_db, est_loss_db)
% Phase-averaged ideal-CSI BER for pulsed wideband noise jamming.
% For each possible pulse phase ph in 0..period-1, count how many samples L of a 64-sample FFT
% window are covered by the pulse (on_len = round(duty * period)). The jammer variance per FFT bin
% is proportional to alpha = L / N_fft. Preamble / pilot corruption is not modelled.
if nargin < 5 || isempty(est_loss_db), est_loss_db = 0; end
k = log2(P.M);
loss = 10^(-est_loss_db / 10);
gN = 10^(snr_td_db / 10) * P.N_fft / 52 * loss;
period = scn.intf.period;
on_len = round(scn.intf.duty * period);
win = (0:P.N_fft-1)';
L = zeros(period, 1);
for ph = 0:period-1
    L(ph + 1) = sum(mod(win + ph, period) < on_len);
end
alpha = L / P.N_fft;
u_alpha = unique(alpha);
w_alpha = arrayfun(@(a) mean(alpha == a), u_alpha);

th = zeros(numel(sirs), 1);
for i = 1:numel(sirs)
    sir = 10^(sirs(i) / 10);
    ber_i = 0;
    for j = 1:numel(u_alpha)
        a = u_alpha(j);
        if a == 0
            g = gN;
        else
            gJ = (sir * P.N_fft / 52 * loss) / a;
            g = 1 / (1 / gN + 1 / gJ);
        end
        if isinf(g)
            p_bit = 0;
        else
            p_bit = berawgn(10 * log10(g / k), 'qam', P.M);
        end
        ber_i = ber_i + w_alpha(j) * p_bit;
    end
    th(i) = ber_i;
end
end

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
