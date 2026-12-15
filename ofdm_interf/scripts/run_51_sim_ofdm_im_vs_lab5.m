%% run_51_sim_ofdm_im_vs_lab5: Fair comparison of OFDM-IM vs our Lab 5 Conventional 4-QAM OFDM.
% All three schemes use the EXACT SAME Lab 5 frame structure (64-FFT, CP=16, 48 data + 4 pilots,
% STS+LTS preamble, 100 OFDM symbols/frame), EXACT SAME data rate (2.0 bits/data subcarrier =
% 9,600 bits/frame), EXACT SAME average TX power (unit-RMS payload, tx_peak = 0.7), and EXACT SAME
% ch_apply + intf_generate jamming waveforms (BJ, PBJ_narrow, PBJ_half, Sweep, AJ, Random, Pulse):
%   1) Classical 4-QAM OFDM : 48 active data tones x 2 bits = 9,600 bits/frame
%   2) OFDM-IM (4,3,4-QAM)  : 12 subblocks x (2 index + 6 QAM) = 9,600 bits/frame, power scale sqrt(4/3)
%   3) OFDM-IM (4,2,8-PSK)  : 12 subblocks x (2 index + 6 PSK) = 9,600 bits/frame, power scale sqrt(2) (Table I)
% Tested under BOTH:
%   - Lab 5 Flat/AWGN channel (fading = 'none', SNR = 27.6 dB, CFO = 1493 Hz)
%   - Frequency-selective TDL fading (6 equal-power taps within CP, SNR = 30 dB, CFO = 1493 Hz)
% Outputs: results/sim_ofdm_im_vs_lab5.csv, results/sim_ofdm_im_vs_lab5.mat, results/figures_ofdm_im/Lab5_*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = fullfile(root, 'results');
fig_dir = fullfile(out_dir, 'figures_ofdm_im');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

P = ofdm_config('M', 4);
IM_43 = im_config('im_4_3_4qam');
IM_42 = im_config('im_4_2_8psk');

% --- 0. Automated Fairness & Loopback Self-Check ---
T_of = make_tx_frame(P, 101);
T_43 = im_build_frame(P, IM_43, 101);
T_42 = im_build_frame(P, IM_42, 101);
fprintf('=== Fairness Self-Check (Data Rate & Transmit Power) ===\n');
fprintf('  Classical 4-QAM OFDM : %d bits/frame | payload E[|X|^2]/subc = %.4f | frame_len = %d\n', ...
    numel(T_of.bits), mean(abs(T_of.symbols(:)).^2), numel(T_of.frame));
fprintf('  OFDM-IM (4,3,4-QAM)  : %d bits/frame | payload E[|X|^2]/subc = %.4f | frame_len = %d\n', ...
    numel(T_43.bits), mean(abs(T_43.symbols(:)).^2), numel(T_43.frame));
fprintf('  OFDM-IM (4,2,8-PSK)  : %d bits/frame | payload E[|X|^2]/subc = %.4f | frame_len = %d\n', ...
    numel(T_42.bits), mean(abs(T_42.symbols(:)).^2), numel(T_42.frame));
assert(numel(T_of.bits) == 9600 && numel(T_43.bits) == 9600 && numel(T_42.bits) == 9600, 'Bit rate mismatch!');
assert(abs(mean(abs(T_43.symbols(:)).^2) - 1.0) < 0.05, 'IM(4,3) power normalization error!');
assert(abs(mean(abs(T_42.symbols(:)).^2) - 1.0) < 0.05, 'IM(4,2) power normalization error!');

% Noiseless loopback check through full Lab 5 TX->RX chain
for chk_i = 1:2
    im_c = IM_43; tc = T_43;
    if chk_i == 2, im_c = IM_42; tc = T_42; end
    [y0, inf0] = ch_apply(tc.frame, P, struct('snr_db', Inf, 'cfo_hz', 0), 999);
    rec0 = struct('rx', y0, 'g', [], 'true_start', inf0.true_start, 'tx_bits', tc.bits);
    F0 = im_rx_frame(rec0, P, im_c, 'genie_timing');
    assert(F0.n_err == 0, 'Loopback failed for %s (%d errors)!', im_c.preset, F0.n_err);
end
fprintf('  Loopback BER = 0 -> PASS for both OFDM-IM schemes!\n\n');

% Operating point & scenario list (all 7 jammers)
S_all = [bjpbj_scenarios(P, false), bjpbj_scenarios(P, true), pulse_scenarios(P)];
sirs = [0 5 10 15 20 25];
n_frames = 80;                                            % 80 frames x 9600 bits = 768,000 bits/point

ch_cfgs = {
    'AWGN_Lab5',    struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493)
    'TDL_6tap_Ray', struct('fading', 'tdl', 'tdl_delays_s', (0:5)*1e-6, 'tdl_gains_db', zeros(1, 6), ...
                           'snr_db', 30.0, 'cfo_hz', 1493)
};

schemes = {
    'OFDM_4QAM',       []
    'OFDM_IM_4_3_4QAM', IM_43
    'OFDM_IM_4_2_8PSK', IM_42
};

rows = {};
for ci = 1:size(ch_cfgs, 1)
    ch_name = ch_cfgs{ci, 1};
    base_ch = ch_cfgs{ci, 2};
    % Include Clean (none) + all 7 jammers
    scn_names = ["none", [S_all.name]];
    for si = 1:numel(scn_names)
        sc_nm = scn_names(si);
        if sc_nm == "none"
            sir_vec = Inf;
            I_base = struct('type', 'none', 'sir_db', Inf);
        else
            sir_vec = sirs;
            I_base = S_all(si - 1).intf;
        end
        for q = 1:numel(sir_vec)
            sir_v = sir_vec(q);
            I = I_base;
            I.sir_db = sir_v;
            C = base_ch;
            C.intf = I;
            for mi = 1:size(schemes, 1)
                sch_nm = schemes{mi, 1};
                IM_cur = schemes{mi, 2};
                [ber_g, fer_g, sync_p, ber_p] = eval_scheme(P, IM_cur, C, n_frames, 51000 + ci*1000 + si*50 + q);
                rows(end+1, :) = {string(ch_name), string(sch_nm), sc_nm, sir_v, n_frames, ber_g, fer_g, sync_p, ber_p}; %#ok<SAGROW>
            end
        end
        fprintf('[%s] %-11s done\n', ch_name, sc_nm);
    end
end

T = cell2table(rows, 'VariableNames', {'channel', 'scheme', 'intf_type', 'sir_db', 'n_frames', ...
    'ber_genie', 'fer_genie', 'sync_practical', 'ber_practical'});
save(fullfile(out_dir, 'sim_ofdm_im_vs_lab5.mat'), 'T', 'P', 'IM_43', 'IM_42', 'sirs', 'n_frames', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_ofdm_im_vs_lab5.csv'));

% --- Plots into results/figures_ofdm_im/ ---
plot_ch_compare(T, 'AWGN_Lab5', ["BJ", "PBJ_narrow", "Sweep", "Pulse"], ...
    fullfile(fig_dir, 'Lab5_01_AWGN_OFDM_IM_vs_OFDM.png'), ...
    'Lab 5 AWGN Channel (SNR 27.6 dB, 2.0 bps/subc): OFDM-IM vs Classical 4-QAM OFDM');

plot_ch_compare(T, 'TDL_6tap_Ray', ["BJ", "PBJ_narrow", "Sweep", "Pulse"], ...
    fullfile(fig_dir, 'Lab5_02_TDL_Fading_OFDM_IM_vs_OFDM.png'), ...
    '6-Tap Rayleigh Fading (SNR 30 dB, 2.0 bps/subc): OFDM-IM vs Classical 4-QAM OFDM');

plot_ch_compare(T, 'TDL_6tap_Ray', ["PBJ_half", "AJ", "Random", "BJ"], ...
    fullfile(fig_dir, 'Lab5_03_TDL_Fading_AJ_Random_PBJhalf.png'), ...
    '6-Tap Rayleigh Fading (SNR 30 dB): PBJ_half / AJ / Random / BJ');

% Fig 4: Clean & High-SIR (20 dB) bar chart across all 7 jammers in TDL fading
f4 = figure('Name', 'Lab5_04_TDL_SIR20_BarCompare', 'Position', [80 80 1100 500], 'Color', 'w');
sc7 = ["none", "BJ", "PBJ_narrow", "PBJ_half", "Sweep", "AJ", "Random", "Pulse"];
Y_bar = zeros(numel(sc7), 3);
sch_list = ["OFDM_4QAM", "OFDM_IM_4_3_4QAM", "OFDM_IM_4_2_8PSK"];
for i = 1:numel(sc7)
    s_pick = 20;
    if sc7(i) == "none", s_pick = Inf; end
    for j = 1:3
        V = T(T.channel == "TDL_6tap_Ray" & T.intf_type == sc7(i) & T.sir_db == s_pick & T.scheme == sch_list(j), :);
        if ~isempty(V), Y_bar(i, j) = max(V.ber_genie(1), 1e-6); end
    end
end
bar(Y_bar); set(gca, 'YScale', 'log'); grid on; ylim([1e-5 1]);
set(gca, 'XTick', 1:numel(sc7), 'XTickLabel', cellstr(sc7), 'TickLabelInterpreter', 'none');
ylabel('BER (genie timing, 6-tap Rayleigh, SIR = 20 dB)');
legend({'Classical 4-QAM OFDM', 'OFDM-IM (4,3,4-QAM)', 'OFDM-IM (4,2,8-PSK)'}, 'Location', 'northwest');
title('Equal Rate (9,600 bits/frame) & Equal Power: BER at SIR = 20 dB in 6-Tap Rayleigh Fading');
exportgraphics(f4, fullfile(fig_dir, 'Lab5_04_TDL_SIR20_BarCompare.png'), 'Resolution', 150);

disp('=== TDL 6-Tap Rayleigh Summary at SIR = 15 & 20 dB (genie BER) ===');
disp(T(T.channel == "TDL_6tap_Ray" & ismember(T.sir_db, [Inf 15 20]), ...
    {'scheme', 'intf_type', 'sir_db', 'ber_genie', 'fer_genie', 'sync_practical'}));

function [ber_g, fer_g, sync_p, ber_p] = eval_scheme(P, IM, C, n_frames, seed0)
n_bits_tot = 0; n_err_g = 0; n_fer_g = 0;
n_sync_p = 0; n_bits_p = 0; n_err_p = 0;
for f = 1:n_frames
    sd = seed0 + f;
    if isempty(IM)
        Tf = make_tx_frame(P, sd);
    else
        Tf = im_build_frame(P, IM, sd);
    end
    [y, inf_ch] = ch_apply(Tf.frame, P, C, sd + 100000);
    g_trig = rx_trigger(y, inf_ch.noise_range, P);
    rec = struct('rx', y, 'g', g_trig, 'true_start', inf_ch.true_start, 'tx_bits', Tf.bits);
    if isempty(IM)
        Fg = rx_process_record(rec, P, 'genie_timing');
        Fp = rx_process_record(rec, P, 'practical');
    else
        Fg = im_rx_frame(rec, P, IM, 'genie_timing');
        Fp = im_rx_frame(rec, P, IM, 'practical');
    end
    if Fg.sync_ok
        n_bits_tot = n_bits_tot + Fg.n_bits;
        n_err_g = n_err_g + Fg.n_err;
        n_fer_g = n_fer_g + double(Fg.n_err > 0);
    end
    if Fp.sync_ok
        n_sync_p = n_sync_p + 1;
        n_bits_p = n_bits_p + Fp.n_bits;
        n_err_p = n_err_p + Fp.n_err;
    end
end
ber_g = n_err_g / max(n_bits_tot, 1);
fer_g = n_fer_g / n_frames;
sync_p = n_sync_p / n_frames;
if n_bits_p > 0
    ber_p = n_err_p / n_bits_p;
else
    ber_p = NaN;
end
end

function plot_ch_compare(T, ch_name, scns, out_png, ttl)
fig = figure('Position', [60 60 1200 760], 'Color', 'w');
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, ttl, 'FontWeight', 'bold', 'FontSize', 12);
schs = ["OFDM_4QAM", "OFDM_IM_4_3_4QAM", "OFDM_IM_4_2_8PSK"];
lbls = {'Classical 4-QAM OFDM', 'OFDM-IM (4,3,4-QAM)', 'OFDM-IM (4,2,8-PSK)'};
stys = {'s--', 'o-', '^-'};
cols = lines(3);
for i = 1:numel(scns)
    nexttile; hold on;
    for j = 1:3
        V = sortrows(T(T.channel == ch_name & T.intf_type == scns(i) & T.scheme == schs(j) & isfinite(T.sir_db), :), 'sir_db');
        plot(V.sir_db, max(V.ber_genie, 1e-6), stys{j}, 'Color', cols(j, :), 'LineWidth', 1.4, 'DisplayName', lbls{j});
    end
    hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
    xlabel('In-burst SIR (dB)'); ylabel('BER (genie timing)');
    title(char(scns(i)), 'Interpreter', 'none');
    if i == 1, legend('Location', 'southwest', 'FontSize', 8); end
end
exportgraphics(fig, out_png, 'Resolution', 150);
end
