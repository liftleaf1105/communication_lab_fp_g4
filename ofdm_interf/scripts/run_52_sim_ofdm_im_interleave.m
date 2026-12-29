%% run_52_sim_ofdm_im_interleave: Subcarrier-interleaved OFDM-IM vs contiguous OFDM-IM vs Lab 5 4-QAM OFDM.
% Same fairness setup as run_51 (9,600 bits/frame, E[|X|^2]/subc = 1, same Lab 5 frame, same jammers).
% New: IM.interleave = true -> subblock b uses data tones b, b+12, b+24, b+36 (stride g = 12), so
% contiguous jammers (PBJ_narrow / PBJ_half / Sweep / AJ) hit at most 1-2 tones per subblock.
% Outputs: results/ofdm_im/sim_ofdm_im_interleave.csv, results/ofdm_im/figures/sim/IL_01..03_*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = exp_results_dir('ofdm_im');
fig_dir = exp_fig_dir('ofdm_im', 'sim');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

P = ofdm_config('M', 4);
IM_C  = im_config('im_4_3_4qam');                         % contiguous subblocks
IM_I  = im_config('im_4_3_4qam', 'Interleave', true);     % interleaved subblocks
IM_I8 = im_config('im_4_2_8psk', 'Interleave', true);

% --- Self-check: permutation validity, rate, power, noiseless loopback ---
for c = {IM_C, IM_I, IM_I8}
    pm = im_perm(c{1}, numel(P.data_idx));
    assert(isequal(sort(pm(:)), (1:numel(P.data_idx)).'), 'perm is not a permutation');
    Tc = im_build_frame(P, c{1}, 101);
    assert(numel(Tc.bits) == 9600, 'Rate mismatch');
    assert(abs(mean(abs(Tc.symbols(:)).^2) - 1) < 0.05, 'Power mismatch');
    [y0, i0] = ch_apply(Tc.frame, P, struct('snr_db', Inf, 'cfo_hz', 0), 999);
    F0 = im_rx_frame(struct('rx', y0, 'g', [], 'true_start', i0.true_start, 'tx_bits', Tc.bits), P, c{1}, 'genie_timing');
    assert(F0.n_err == 0, 'Loopback failed (interleave=%d)', c{1}.interleave);
end
fprintf('Self-check PASS (perm valid, 9,600 bits/frame, E|X|^2 = 1, loopback 0 err; contiguous + interleaved).\n');
pm = im_perm(IM_I, 48);
fprintf('Interleaved subblock 1 uses data tones [%s]; subblock 2 uses [%s]\n', num2str(pm(1:4).'), num2str(pm(5:8).'));

S_all = [bjpbj_scenarios(P, false), bjpbj_scenarios(P, true), pulse_scenarios(P)];
sirs = [0 5 10 15 20 25];
n_frames = 60;

ch_cfgs = {
    'AWGN_Lab5',    struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493)
    'TDL_6tap_Ray', struct('fading', 'tdl', 'tdl_delays_s', (0:5)*1e-6, 'tdl_gains_db', zeros(1, 6), ...
                           'snr_db', 30.0, 'cfo_hz', 1493)
};
schemes = {
    'OFDM_4QAM',          []
    'IM_4_3_4QAM_contig', IM_C
    'IM_4_3_4QAM_interl', IM_I
    'IM_4_2_8PSK_interl', IM_I8
};

rows = {};
for ci = 1:size(ch_cfgs, 1)
    ch_name = ch_cfgs{ci, 1};
    base_ch = ch_cfgs{ci, 2};
    scn_names = ["none", [S_all.name]];
    for si = 1:numel(scn_names)
        sc_nm = scn_names(si);
        if sc_nm == "none"
            sir_vec = Inf; I_base = struct('type', 'none', 'sir_db', Inf);
        else
            sir_vec = sirs; I_base = S_all(si - 1).intf;
        end
        for q = 1:numel(sir_vec)
            I = I_base; I.sir_db = sir_vec(q);
            C = base_ch; C.intf = I;
            for mi = 1:size(schemes, 1)
                [ber_g, fer_g, sync_p] = eval_scheme(P, schemes{mi, 2}, C, n_frames, 52000 + ci*1000 + si*50 + q);
                rows(end+1, :) = {string(ch_name), string(schemes{mi, 1}), sc_nm, sir_vec(q), n_frames, ber_g, fer_g, sync_p}; %#ok<SAGROW>
            end
        end
        fprintf('[%s] %-11s done\n', ch_name, sc_nm);
    end
end
T = cell2table(rows, 'VariableNames', {'channel', 'scheme', 'intf_type', 'sir_db', 'n_frames', ...
    'ber_genie', 'fer_genie', 'sync_practical'});
writetable(T, fullfile(out_dir, 'sim_ofdm_im_interleave.csv'));

schs = ["OFDM_4QAM", "IM_4_3_4QAM_contig", "IM_4_3_4QAM_interl", "IM_4_2_8PSK_interl"];
lbls = {'Classical 4-QAM OFDM', 'OFDM-IM (4,3,4-QAM) contiguous', 'OFDM-IM (4,3,4-QAM) interleaved', 'OFDM-IM (4,2,8-PSK) interleaved'};
plot_cmp(T, 'AWGN_Lab5', ["PBJ_narrow", "PBJ_half", "Sweep", "AJ"], schs, lbls, ...
    fullfile(fig_dir, 'IL_01_AWGN_interleave.png'), 'AWGN (SNR 27.6 dB, 2.0 bps/subc): interleaved vs contiguous OFDM-IM');
plot_cmp(T, 'TDL_6tap_Ray', ["PBJ_narrow", "PBJ_half", "Sweep", "AJ"], schs, lbls, ...
    fullfile(fig_dir, 'IL_02_TDL_interleave_narrowband.png'), '6-tap Rayleigh (SNR 30 dB): narrowband-type jammers');
plot_cmp(T, 'TDL_6tap_Ray', ["BJ", "Random", "Pulse", "none"], schs, lbls, ...
    fullfile(fig_dir, 'IL_03_TDL_interleave_wideband.png'), '6-tap Rayleigh (SNR 30 dB): wideband/random jammers');

disp('=== TDL, SIR = 15 dB (genie BER) ===');
V = T(T.channel == "TDL_6tap_Ray" & (T.sir_db == 15 | isinf(T.sir_db)), :);
disp(unstack(V(:, {'intf_type', 'scheme', 'ber_genie'}), 'ber_genie', 'scheme'));

function [ber_g, fer_g, sync_p] = eval_scheme(P, IM, C, n_frames, seed0)
nb = 0; ne = 0; nf = 0; ns = 0;
for f = 1:n_frames
    sd = seed0 + f;
    if isempty(IM), Tf = make_tx_frame(P, sd); else, Tf = im_build_frame(P, IM, sd); end
    [y, inf_ch] = ch_apply(Tf.frame, P, C, sd + 100000);
    g_trig = rx_trigger(y, inf_ch.noise_range, P);
    rec = struct('rx', y, 'g', g_trig, 'true_start', inf_ch.true_start, 'tx_bits', Tf.bits);
    if isempty(IM)
        Fg = rx_process_record(rec, P, 'genie_timing'); Fp = rx_process_record(rec, P, 'practical');
    else
        Fg = im_rx_frame(rec, P, IM, 'genie_timing'); Fp = im_rx_frame(rec, P, IM, 'practical');
    end
    if Fg.sync_ok
        nb = nb + Fg.n_bits; ne = ne + Fg.n_err; nf = nf + double(Fg.n_err > 0);
    end
    ns = ns + double(Fp.sync_ok);
end
ber_g = ne / max(nb, 1); fer_g = nf / n_frames; sync_p = ns / n_frames;
end

function plot_cmp(T, ch_name, scns, schs, lbls, out_png, ttl)
fig = figure('Position', [60 60 1200 760], 'Color', 'w');
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, ttl, 'FontWeight', 'bold', 'FontSize', 12);
stys = {'s--', 'o-', 'd-', '^-'}; cols = lines(4);
for i = 1:numel(scns)
    nexttile; hold on;
    for j = 1:numel(schs)
        V = sortrows(T(T.channel == ch_name & T.intf_type == scns(i) & T.scheme == schs(j), :), 'sir_db');
        if scns(i) == "none"
            plot([0 25], max(V.ber_genie(1), 1e-6) * [1 1], stys{j}, 'Color', cols(j, :), 'LineWidth', 1.4, 'DisplayName', lbls{j});
        else
            plot(V.sir_db, max(V.ber_genie, 1e-6), stys{j}, 'Color', cols(j, :), 'LineWidth', 1.4, 'DisplayName', lbls{j});
        end
    end
    hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-6 1]);
    xlabel('In-burst SIR (dB)'); ylabel('BER (genie timing)'); title(char(scns(i)), 'Interpreter', 'none');
    if i == 1, legend('Location', 'southwest', 'FontSize', 7); end
end
exportgraphics(fig, out_png, 'Resolution', 150);
end
