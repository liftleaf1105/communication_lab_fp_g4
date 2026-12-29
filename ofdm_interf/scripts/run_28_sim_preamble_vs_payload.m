%% run_28_sim_preamble_vs_payload: Offline SIM study of two targeted-jamming mechanisms (4-QAM):
%   Part A (Time-selective):  BJ_all (100% frame) vs BJ_preamble (STS+LTS, 3.85%) vs BJ_payload (data, 96.15%)
%   Part B (Pilot-targeting): PBJ_data_only (7 data, 0 pilots) vs PBJ_pilot_hit (6 data + pilot +7)
%                             vs Pilot_only (0 data, all 4 pilots [-21, -7, +7, +21])
% Uses existing intf_generate.m (I.active and 'arbitrary') without modifying any core files.
% Outputs: results/preamble_pilot_4qam/sim_preamble_pilot.{mat,csv}, results/preamble_pilot_4qam/figures/sim/*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = exp_results_dir('preamble_pilot_4qam');
fig_dir = exp_fig_dir('preamble_pilot_4qam', 'sim');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

M = 4;
sirs = -5:5:25;
n_frames = 200;
P = ofdm_config('M', M);
df = P.fs / P.N_fft;

snr = 30; cfo = 0; op_src = 'default';
bf = find_result('rf_baseline.mat');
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

% Build the 6 targeted scenarios (same struct shape as bjpbj_scenarios)
d_pil = zeros(P.N_fft, 1);
d_pil(P.pilot_idx) = 1;
fd = P.data_subc * df;
fp = (P.pilot_idx - 33) * df;

S = [
    make_scn(P, 'BJ_all',        struct('type', 'awgn', 'active', 'all'),                  P.N_fft, true(size(fd)), true(size(fp)))
    make_scn(P, 'BJ_preamble',   struct('type', 'awgn', 'active', 'preamble'),             P.N_fft, true(size(fd)), true(size(fp)))
    make_scn(P, 'BJ_payload',    struct('type', 'awgn', 'active', 'payload'),              P.N_fft, true(size(fd)), true(size(fp)))
    make_scn(P, 'PBJ_data_only', struct('type', 'narrowband', 'f_off', 218.75e3,  'bw', 100e3), 100e3/df, abs(fd - 218.75e3) <= 50e3, abs(fp - 218.75e3) <= 50e3)
    make_scn(P, 'PBJ_pilot_hit', struct('type', 'narrowband', 'f_off', 109.375e3, 'bw', 100e3), 100e3/df, abs(fd - 109.375e3) <= 50e3, abs(fp - 109.375e3) <= 50e3)
    make_scn(P, 'Pilot_only',    struct('type', 'arbitrary', 'mask', d_pil),               4, false(size(fd)), true(size(fp)))
];

for s = 1:numel(S)
    fprintf('  %-14s data tones %2d/48, pilots hit %d/4\n', S(s).name, round(S(s).rho * 48), S(s).pilot_hit);
end

cond_grid = bjpbj_grid(S, sirs, snr, struct('fading', 'none', 'cfo_hz', cfo));
res = eval_run_sim(P, cond_grid, n_frames, {'practical', 'genie_timing'}, 2800);
res = bjpbj_relabel(res);
T = eval_results_table(res);
T = bjpbj_add_measurements(T, P, S);
T.op_source = repmat(string(op_src), height(T), 1);
save(fullfile(out_dir, 'sim_preamble_pilot.mat'), 'T', 'res', 'S', 'sirs', 'snr', 'cfo', 'n_frames', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_preamble_pilot.csv'));

% --- Fig 1: Time-selective Sync rate (practical) ---
grpA = ["BJ_all", "BJ_preamble", "BJ_payload"];
colsA = lines(3);
figure('Name', '01_TimeSelective_Sync_practical'); hold on;
for i = 1:numel(grpA)
    V = sortrows(T(T.intf_type == grpA(i) & T.rx_mode == "practical", :), 'sir_db');
    plot(V.sir_db, V.sync_rate, 'o-', 'Color', colsA(i, :), 'LineWidth', 1.5, 'DisplayName', char(grpA(i)));
end
hold off; grid on; ylim([-0.05 1.05]);
xlabel('In-burst SIR (dB)'); ylabel('Sync success rate');
legend('Location', 'southeast', 'Interpreter', 'none');
title('Time-Selective Jamming: Sync Rate (Practical Receiver)');

% --- Fig 2: Time-selective BER (genie & practical) ---
figure('Name', '02_TimeSelective_BER_genie_and_practical'); hold on;
for i = 1:numel(grpA)
    Vg = sortrows(T(T.intf_type == grpA(i) & T.rx_mode == "genie_timing", :), 'sir_db');
    Vp = sortrows(T(T.intf_type == grpA(i) & T.rx_mode == "practical", :), 'sir_db');
    plot(Vg.sir_db, floor_zero(Vg.ber, 1e-7), 'o-', 'Color', colsA(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(grpA(i) + " (genie)"));
    plot(Vp.sir_db, floor_zero(Vp.ber, 1e-7), 's--', 'Color', colsA(i, :), 'LineWidth', 1.1, ...
        'DisplayName', char(grpA(i) + " (practical)"));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Time-Selective Jamming: BER vs In-burst SIR');

% --- Fig 3: Time-selective BER vs Frame-average SIR (equal jammer energy!) ---
figure('Name', '03_TimeSelective_BER_vs_frame_avg_SIR'); hold on;
for i = 1:numel(grpA)
    Vg = sortrows(T(T.intf_type == grpA(i) & T.rx_mode == "genie_timing", :), 'sir_db');
    plot(Vg.measured_frame_avg_sir_db, floor_zero(Vg.ber, 1e-7), 'o-', 'Color', colsA(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(grpA(i) + " (genie)"));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('Frame-average SIR (dB) [equal total jammer energy]'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Preamble (3.85% time) vs Full-Frame / Payload at Equal Total Energy');

% --- Fig 4: Pilot-targeting BER (genie_timing) ---
grpB = ["PBJ_data_only", "PBJ_pilot_hit", "Pilot_only"];
colsB = lines(3);
figure('Name', '04_Pilot_vs_DataOnly_BER_genie'); hold on;
for i = 1:numel(grpB)
    Vg = sortrows(T(T.intf_type == grpB(i) & T.rx_mode == "genie_timing", :), 'sir_db');
    plot(Vg.sir_db, floor_zero(Vg.ber, 1e-7), 'o-', 'Color', colsB(i, :), 'LineWidth', 1.5, ...
        'DisplayName', char(grpB(i)));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 1e-7)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pilot-Targeting vs Data-Only Narrowband Jamming: BER (genie timing)');

% --- Fig 5: Pilot-targeting FER (genie & practical) ---
figure('Name', '05_Pilot_vs_DataOnly_FER'); hold on;
for i = 1:numel(grpB)
    Vg = sortrows(T(T.intf_type == grpB(i) & T.rx_mode == "genie_timing", :), 'sir_db');
    Vp = sortrows(T(T.intf_type == grpB(i) & T.rx_mode == "practical", :), 'sir_db');
    plot(Vg.sir_db, floor_zero(Vg.fer, 1e-3), 'o-', 'Color', colsB(i, :), 'LineWidth', 1.4, ...
        'DisplayName', char(grpB(i) + " (genie)"));
    plot(Vp.sir_db, floor_zero(Vp.fer, 1e-3), 's--', 'Color', colsB(i, :), 'LineWidth', 1.1, ...
        'DisplayName', char(grpB(i) + " (practical)"));
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([5e-4 1.2]);
xlabel('In-burst SIR (dB)'); ylabel('FER (0 drawn at 1e-3)');
legend('Location', 'southwest', 'Interpreter', 'none');
title('Pilot-Targeting vs Data-Only Narrowband Jamming: FER');

% --- Fig 6: Per-tone BER at SIR = 10 dB ---
sir_pick = 10;
figure('Name', '06_Pilot_vs_DataOnly_pertone_BER_SIR10'); hold on;
for i = 1:numel(grpB)
    r = res(arrayfun(@(q) q.intf_type == grpB(i) && q.sir_db == sir_pick && q.rx_mode == "genie_timing", res));
    if ~isempty(r)
        plot(P.data_subc, r(1).A.ber_sub, '.-', 'Color', colsB(i, :), 'LineWidth', 1.3, ...
            'DisplayName', char(grpB(i)));
    end
end
xline([-21 -7 7 21], ':', 'HandleVisibility', 'off');
hold off; grid on; xlabel('Data Subcarrier Index'); ylabel('Per-tone BER');
legend('Location', 'best', 'Interpreter', 'none');
title(sprintf('Per-tone BER at SIR %g dB (dotted lines = 4 pilot tones)', sir_pick));

save_figs(fig_dir);
disp('=== Summary (genie_timing & practical) ===');
disp(T(T.intf_type ~= "none", {'intf_type', 'rx_mode', 'sir_db', 'measured_frame_avg_sir_db', ...
    'jammer_on_fraction', 'sync_rate', 'ber', 'fer', 'mer_db'}));

function e = make_scn(P, name, intf, Nb, hit, ph)
e = struct('name', string(name), 'intf', intf, 'Nb', Nb, 'rho', mean(hit(:)), ...
    'pilot_hit', sum(ph), 'hit_subc', P.data_subc(hit(:)));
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
