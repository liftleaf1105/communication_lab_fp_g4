%% run_29b_sim_16qam: SIM category. 16-QAM across ALL 7 jamming scenarios (no USRP required).
% Scenarios: BJ, PBJ_narrow, PBJ_half, Sweep, AJ, Random, Pulse (10% duty, 1 ms).
% Operating point (SNR, CFO) is loaded from results/gates/rf_baseline.mat (M == 16) when available,
% otherwise defaults to SNR 30 dB / CFO 0 Hz.
% Optional caller overrides before running:
%   n_frames = 200;   % default 100 (~3-4 min for all 7 jammers x 7 SIRs)
%   sirs = -5:5:25;   % default -5:5:25 dB
% Outputs: results/all_jammers_16qam/sim_16qam.{mat,csv} and results/all_jammers_16qam/figures/sim/*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = exp_results_dir('all_jammers_16qam');
fig_dir = exp_fig_dir('all_jammers_16qam', 'sim');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

M = 16;
if ~exist('sirs', 'var') || isempty(sirs), sirs = -5:5:25; end
if ~exist('n_frames', 'var') || isempty(n_frames), n_frames = 100; end
P = ofdm_config('M', M);
S = [bjpbj_scenarios(P, false), bjpbj_scenarios(P, true), pulse_scenarios(P)];

snr = 30; cfo = 0; op_src = 'default (no 16-QAM baseline yet)';
bf = find_result('rf_baseline.mat');
if exist(bf, 'file')
    B = load(bf);
    Tb = B.T(B.T.pass & B.T.M == M, :);
    if ~isempty(Tb)
        snr = median(Tb.snr_td_db);
        cfo = median(Tb.cfo_mean_hz);
        op_src = 'measured 16-QAM RF baseline';
    end
end
fprintf('16-QAM SIM Operating point: SNR %.1f dB, CFO %.0f Hz (%s)\n', snr, cfo, op_src);
fprintf('Running %d scenarios x %d SIRs + none, %d frames/point...\n', numel(S), numel(sirs), n_frames);

cond_grid = bjpbj_grid(S, sirs, snr, struct('fading', 'none', 'cfo_hz', cfo));
res = eval_run_sim(P, cond_grid, n_frames, {'practical', 'genie_timing'}, 2916);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T.M = repmat(M, height(T), 1);
T.op_source = repmat(string(op_src), height(T), 1);
save(fullfile(out_dir, 'sim_16qam.mat'), 'T', 'res', 'S', 'sirs', 'snr', 'cfo', 'n_frames', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_16qam.csv'));

sc_names = string({S.name});
cols = lines(numel(sc_names));

% --- Fig 1: BER vs in-burst SIR (genie timing) + BJ / PBJ_narrow theory ---
figure('Name', '01_SIM_16QAM_BER_genie_all7'); hold on;
for i = 1:numel(sc_names)
    V = sub_T(T, sc_names(i), "genie_timing");
    plot(V.sir_db, floor_ber(V), 'o-', 'Color', cols(i, :), 'LineWidth', 1.4, 'DisplayName', char(sc_names(i)));
end
for idx = [1 2]
    th = theory_bj_pbj(P, S(idx), sirs, snr, 1.8);
    plot(sirs, max(th, 1e-7), '--', 'Color', cols(idx, :), 'LineWidth', 1.0, ...
        'DisplayName', char(S(idx).name + " theory (+1.8dB)"));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 0.5/N_{bits})');
legend('Location', 'southwest', 'Interpreter', 'none');
title(sprintf('16-QAM SIM (all 7 jammers): BER, genie timing (SNR %.1f dB)', snr));

% --- Fig 2: BER vs in-burst SIR (practical) ---
figure('Name', '02_SIM_16QAM_BER_practical_all7'); hold on;
for i = 1:numel(sc_names)
    V = sub_T(T, sc_names(i), "practical");
    plot(V.sir_db, floor_ber(V), 's-', 'Color', cols(i, :), 'LineWidth', 1.4, 'DisplayName', char(sc_names(i)));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 0.5/N_{bits})');
legend('Location', 'southwest', 'Interpreter', 'none');
title(sprintf('16-QAM SIM (all 7 jammers): BER, practical (SNR %.1f dB)', snr));

% --- Fig 3: FER vs in-burst SIR (practical) ---
figure('Name', '03_SIM_16QAM_FER_practical_all7'); hold on;
for i = 1:numel(sc_names)
    V = sub_T(T, sc_names(i), "practical");
    y = V.fer; z = y == 0; y(z) = 0.5 ./ max(V.n_frames(z), 1);
    plot(V.sir_db, y, 's-', 'Color', cols(i, :), 'LineWidth', 1.4, 'DisplayName', char(sc_names(i)));
end
hold off; set(gca, 'YScale', 'log'); grid on;
xlabel('In-burst SIR (dB)'); ylabel('FER (0 drawn at 0.5/N_{frames})');
legend('Location', 'southwest', 'Interpreter', 'none');
title(sprintf('16-QAM SIM (all 7 jammers): FER, practical (SNR %.1f dB)', snr));

% --- Fig 4: Sync rate (practical) ---
figure('Name', '04_SIM_16QAM_Sync_practical_all7'); hold on;
for i = 1:numel(sc_names)
    V = sub_T(T, sc_names(i), "practical");
    plot(V.sir_db, V.sync_rate, 's-', 'Color', cols(i, :), 'LineWidth', 1.4, 'DisplayName', char(sc_names(i)));
end
hold off; grid on; ylim([-0.05 1.05]);
xlabel('In-burst SIR (dB)'); ylabel('Sync success rate');
legend('Location', 'southeast', 'Interpreter', 'none');
title(sprintf('16-QAM SIM (all 7 jammers): Sync Rate, practical (SNR %.1f dB)', snr));

% --- Fig 5: Pulse vs BJ at equal Frame-average SIR ---
figure('Name', '05_SIM_16QAM_Pulse_vs_BJ_frame_avg_SIR'); hold on;
Vbj = sub_T(T, "BJ", "genie_timing");
Vpu = sub_T(T, "Pulse", "genie_timing");
plot(Vbj.measured_frame_avg_sir_db, floor_ber(Vbj), 's-', 'LineWidth', 1.5, 'DisplayName', 'BJ (16-QAM SIM genie)');
plot(Vpu.measured_frame_avg_sir_db, floor_ber(Vpu), 'o-', 'LineWidth', 1.5, 'DisplayName', 'Pulse 10% duty (16-QAM SIM genie)');
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
xlabel('Frame-average SIR (dB) [equal average jammer power]'); ylabel('BER');
legend('Location', 'southwest');
title('16-QAM SIM: Pulse vs BJ at Equal Frame-Average SIR');

% --- Fig 6: 16-QAM SIM vs 4-QAM SIM (key scenarios, genie timing) ---
T4 = load_4qam_sim();
if ~isempty(T4)
    key_sc = ["BJ", "PBJ_narrow", "Sweep", "Pulse"];
    ck = lines(numel(key_sc));
    figure('Name', '06_SIM_16QAM_vs_4QAM_BER_genie'); hold on;
    for i = 1:numel(key_sc)
        V16 = sub_T(T, key_sc(i), "genie_timing");
        V4  = sub_T(T4, key_sc(i), "genie_timing");
        plot(V16.sir_db, floor_ber(V16), 's-', 'Color', ck(i, :), 'LineWidth', 1.5, ...
            'DisplayName', char(key_sc(i) + " 16-QAM"));
        if ~isempty(V4)
            plot(V4.sir_db, floor_ber(V4), 'o--', 'Color', ck(i, :), 'LineWidth', 1.1, ...
                'DisplayName', char(key_sc(i) + " 4-QAM"));
        end
    end
    hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
    xlabel('In-burst SIR (dB)'); ylabel('BER');
    legend('Location', 'southwest', 'Interpreter', 'none');
    title('SIM Comparison: 16-QAM vs 4-QAM (genie timing)');
end

save_figs(fig_dir);
disp(T(T.rx_mode == "genie_timing", {'label', 'intf_type', 'sir_db', 'measured_frame_avg_sir_db', ...
    'sync_rate', 'ber', 'fer', 'mer_db'}));

function V = sub_T(T, sc, md)
V = sortrows(T(T.intf_type == sc & T.rx_mode == md & isfinite(T.sir_db), :), 'sir_db');
end
function y = floor_ber(V)
y = V.ber; z = y == 0; y(z) = 0.5 ./ max(V.n_bits(z), 1);
end
function T4 = load_4qam_sim()
T4 = [];
cols = {'intf_type', 'rx_mode', 'sir_db', 'n_bits', 'ber'};
for fn = ["sim_bjpbj.csv", "sim_sweep_aj_random.csv", "sim_pulse.csv"]
    fp = find_result(char(fn));
    if exist(fp, 'file')
        Zt = readtable(fp, 'TextType', 'string');
        if isempty(T4), T4 = Zt(:, cols); else, T4 = [T4; Zt(:, cols)]; end %#ok<AGROW>
    end
end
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
