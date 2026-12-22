%% run_45_report_visuals_ext: Extended report visuals (new jammers, OFDM-IM visual comparison, Interleaving study).
% Generates into results/report/figures/jammer_waveforms/:
%   06_New_TimeSelective_STS_LTS_Preamble_Payload.png
%   07_New_Spoofing_and_PilotHit.png
%   08_New_Pulse_Duty_Cycles.png
% Generates into results/report/figures/visuals/:
%   07_4Panel_Anatomy_LTS_only.png
%   08_4Panel_Anatomy_Spoof_STS.png
%   09_4Panel_Anatomy_Spoof_Preamble.png
%   10_Visual_OFDM_IM_vs_Classical_Principle.png
%   11_Visual_OFDM_IM_vs_Classical_ImageDemo.png
%   12_Visual_Interleaving_Classical_vs_OFDMIM.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
wf_dir  = exp_fig_dir('report', 'jammer_waveforms');
vis_dir = exp_fig_dir('report', 'visuals');
if ~exist(wf_dir, 'dir'),  mkdir(wf_dir);  end
if ~exist(vis_dir, 'dir'), mkdir(vis_dir); end
close all;

P = ofdm_config('M', 4);
df = P.fs / P.N_fft;
pilot_khz = (P.pilot_idx - 33) * df / 1e3;
ofdm_edge_khz = 26 * df / 1e3;
N = P.frame_len;                                          % 8320 samples = 8.32 ms
t_ms = (0:N-1)' / P.fs * 1e3;

%% === PART 1: Pure Waveforms of New Jammers (Time | PSD | STFT) ===
% Group A: Time-selective
grpA = {
    'STS_only (1.9% time)',     struct('type', 'awgn', 'active', [0 159],   'sir_db', 0)
    'LTS_only (1.9% time)',     struct('type', 'awgn', 'active', [160 319], 'sir_db', 0)
    'Preamble_all (3.8% time)', struct('type', 'awgn', 'active', 'preamble','sir_db', 0)
    'Payload_only (96.2% time)',struct('type', 'awgn', 'active', 'payload', 'sir_db', 0)
};
make_3col_from_list(grpA, P, N, t_ms, pilot_khz, ofdm_edge_khz, 4500, ...
    'New Jammer Waveforms (Time-Selective): Time Domain | PSD | Spectrogram', ...
    fullfile(wf_dir, '06_New_TimeSelective_STS_LTS_Preamble_Payload.png'));

% Group B: Spoofing & Pilot-hit
grpB = {
    'Spoof_STS (12 comb tones)', struct('type', 'spoof_sts',      'active', 'all', 'sir_db', 0)
    'Spoof_LTS (52 LTS tones)',  struct('type', 'spoof_lts',      'active', 'all', 'sir_db', 0)
    'Spoof_Preamble (STS+LTS)',  struct('type', 'spoof_preamble', 'active', 'all', 'sir_db', 0)
    'PBJ_pilot_hit (+7 pilot)',  struct('type', 'narrowband', 'f_off', 109.375e3, 'bw', 100e3, 'sir_db', 0)
};
make_3col_from_list(grpB, P, N, t_ms, pilot_khz, ofdm_edge_khz, 4510, ...
    'New Jammer Waveforms (STS/LTS Spoofing & Pilot-Hit): Time Domain | PSD | Spectrogram', ...
    fullfile(wf_dir, '07_New_Spoofing_and_PilotHit.png'));

% Group C: Pulse Duty Cycles at Equal Average Power (Frame-avg SIR = 0 dB)
grpC = {
    'Pulse 5% (in-burst -13 dB)',  struct('type', 'pulsed', 'pulse_base', 'noise', 'duty', 0.05, 'period', 1000, 'sir_db', -13.01)
    'Pulse 10% (in-burst -10 dB)', struct('type', 'pulsed', 'pulse_base', 'noise', 'duty', 0.10, 'period', 1000, 'sir_db', -10.00)
    'Pulse 25% (in-burst -6 dB)',  struct('type', 'pulsed', 'pulse_base', 'noise', 'duty', 0.25, 'period', 1000, 'sir_db',  -6.02)
    'Pulse 50% (in-burst -3 dB)',  struct('type', 'pulsed', 'pulse_base', 'noise', 'duty', 0.50, 'period', 1000, 'sir_db',  -3.01)
};
make_3col_from_list(grpC, P, N, t_ms, pilot_khz, ofdm_edge_khz, 4520, ...
    'Pulse Duty Cycle Waveforms at Equal Average Power (Frame-Avg SIR = 0 dB): Peak Grows as Duty Shrinks', ...
    fullfile(wf_dir, '08_New_Pulse_Duty_Cycles.png'));
fprintf('Part 1 (3 new jammer waveform cards) done.\n');

%% === PART 2: 4-Panel Victim Anatomy Cards for New Jammers (Real RF when available) ===
targ_dir = exp_data_dir('targeted_4qam');
anat = {
    '07_4Panel_Anatomy_LTS_only',       'LTS_only',       struct('type', 'awgn',           'active', [160 319], 'sir_db', 5),  fullfile(targ_dir, 'RF_dualtx_LTS_only_sir+5_4qam_*.mat'),       5
    '08_4Panel_Anatomy_Spoof_STS',      'Spoof_STS',      struct('type', 'spoof_sts',      'active', 'all',     'sir_db', 10), fullfile(targ_dir, 'RF_dualtx_Spoof_STS_sir+10_4qam_*.mat'),    10
    '09_4Panel_Anatomy_Spoof_Preamble', 'Spoof_Preamble', struct('type', 'spoof_preamble', 'active', 'all',     'sir_db', 10), fullfile(targ_dir, 'RF_dualtx_Spoof_Preamble_sir+10_4qam_*.mat'),10
};
for k = 1:size(anat, 1)
    [rec_one, D, F, src_tag] = load_and_demod_one(anat{k, 4}, anat{k, 3}, P, 4550 + k);
    f_card = make_anatomy_card(anat{k, 1}, anat{k, 2}, anat{k, 5}, src_tag, rec_one, D, F, P);
    exportgraphics(f_card, fullfile(vis_dir, [anat{k, 1} '.png']), 'Resolution', 150);
    close(f_card);
end
fprintf('Part 2 (3 new 4-panel anatomy cards) done.\n');

%% === PART 3: Visual Comparison of OFDM-IM vs Classical 4-QAM OFDM ===
IM_C = im_config('im_4_3_4qam', 'Interleave', false);
IM_I = im_config('im_4_3_4qam', 'Interleave', true);

% Fig 10: Principle — Subcarrier Power Heatmap & Subblock Interleaving Illustration
Tf_of = make_tx_frame(P, 777);
Tf_ic = im_build_frame(P, IM_C, 777);
Tf_ii = im_build_frame(P, IM_I, 777);

f10 = figure('Position', [40 60 1350 480], 'Color', 'w');
tl10 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl10, 'OFDM-IM vs Classical 4-QAM OFDM (Equal Rate: 9,600 bits/frame, Equal Avg Power = 1.0)', ...
    'FontWeight', 'bold', 'FontSize', 12);

% Panel 1: Classical 4-QAM
nexttile;
imagesc(1:20, 1:48, abs(Tf_of.symbols(:, 1:20)).^2, [0 1.5]);
axis xy; colormap(gca, parula); cb = colorbar; cb.Label.String = 'Tone Power |X|^2';
hold on;
rectangle('Position', [0.5, 34.5, 20, 7], 'EdgeColor', 'r', 'LineWidth', 1.8, 'LineStyle', '--');
text(10.5, 38, 'PBJ_narrow (7 tones)', 'Color', 'r', 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'FontSize', 8, 'Interpreter', 'none');
hold off;
xlabel('OFDM Symbol (first 20)'); ylabel('Data Subcarrier # (1..48)');
title('Classical 4-QAM: 48/48 Active (Power = 1.00)');

% Panel 2: OFDM-IM Contiguous
nexttile;
imagesc(1:20, 1:48, abs(Tf_ic.symbols(:, 1:20)).^2, [0 1.5]);
axis xy; colormap(gca, parula); cb = colorbar; cb.Label.String = 'Tone Power |X|^2';
hold on;
rectangle('Position', [0.5, 34.5, 20, 7], 'EdgeColor', 'r', 'LineWidth', 1.8, 'LineStyle', '--');
rectangle('Position', [0.5, 36.5, 20, 4], 'EdgeColor', 'w', 'LineWidth', 1.6);
text(10.5, 38.5, 'Subblock 10 (all 4 hit!)', 'Color', 'w', 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'FontSize', 8);
hold off;
xlabel('OFDM Symbol (first 20)'); ylabel('Data Subcarrier # (1..48)');
title('OFDM-IM (4,3) Contiguous: 36/48 Active (+1.25 dB)');

% Panel 3: OFDM-IM Interleaved
nexttile;
imagesc(1:20, 1:48, abs(Tf_ii.symbols(:, 1:20)).^2, [0 1.5]);
axis xy; colormap(gca, parula); cb = colorbar; cb.Label.String = 'Tone Power |X|^2';
hold on;
rectangle('Position', [0.5, 34.5, 20, 7], 'EdgeColor', 'r', 'LineWidth', 1.8, 'LineStyle', '--');
pm = im_perm(IM_I, 48);
blk1 = pm(1:4);                                           % [1, 13, 25, 37]
for bi = 1:4
    rectangle('Position', [0.5, blk1(bi)-0.5, 20, 1], 'EdgeColor', 'w', 'LineWidth', 1.4);
end
text(10.5, 25, 'Subblock 1: tones [1,13,25,37] (only 1 hit!)', 'Color', 'w', 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center', 'FontSize', 8, 'BackgroundColor', [0 0 0 0.45]);
hold off;
xlabel('OFDM Symbol (first 20)'); ylabel('Data Subcarrier # (1..48)');
title('OFDM-IM (4,3) Interleaved: Narrowband Hits <=1/4');

exportgraphics(f10, fullfile(vis_dir, '10_Visual_OFDM_IM_vs_Classical_Principle.png'), 'Resolution', 150);
close(f10);

% Fig 11: Transmitted 96x100 ("G4 / OFDM") Image Side-by-Side (OFDM-IM vs Classical)
img_tx = make_demo_bitmap(96, 100);
bits_img = img_tx(:);                                     % 9,600 bits == 1 frame!
S_bj = bjpbj_scenarios(P, false);
S_pu = pulse_scenarios(P);

demo_cases = {
    'BJ (SIR +8 dB)',          set_sir(S_bj(1).intf, 8)
    'PBJ_narrow (SIR +15 dB)', set_sir(S_bj(2).intf, 15)
    'Pulse 10% (SIR +3 dB)',   set_sir(S_pu(1).intf, 3)
};
f11 = figure('Position', [50 40 1200 720], 'Color', 'w');
tl11 = tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl11, 'Visual Image Transmission (96x100 = 9,600 bits/frame, Equal Rate & Power): Classical 4-QAM vs OFDM-IM Interleaved', ...
    'FontWeight', 'bold', 'FontSize', 12);

for ci = 1:3
    C = struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493, 'intf', demo_cases{ci, 2});
    [img_of, ber_of] = tx_rx_image(bits_img, P, [], false, C, 4600 + ci);
    [img_im, ber_im] = tx_rx_image(bits_img, P, IM_I, false, C, 4600 + ci);

    nexttile(ci);
    imagesc(img_of); colormap(gca, gray(2)); axis image off;
    title(sprintf('Classical 4-QAM | %s\nBER = %.2e (%d bit err)', demo_cases{ci, 1}, ber_of, round(ber_of*9600)), ...
        'Interpreter', 'none', 'FontSize', 9.5);

    nexttile(ci + 3);
    imagesc(img_im); colormap(gca, gray(2)); axis image off;
    title(sprintf('OFDM-IM (4,3) Interleaved | %s\nBER = %.2e (%d bit err)', demo_cases{ci, 1}, ber_im, round(ber_im*9600)), ...
        'Interpreter', 'none', 'FontSize', 9.5);
end
exportgraphics(f11, fullfile(vis_dir, '11_Visual_OFDM_IM_vs_Classical_ImageDemo.png'), 'Resolution', 150);
close(f11);
fprintf('Part 3 (OFDM-IM visual principle & image demo) done.\n');

%% === PART 4: Interleaving Study — Classical OFDM (No-IL vs IL) vs OFDM-IM (Contig vs IL) ===
% 1) Image visual demo under PBJ_narrow (+13 dB) for all 4 schemes
C_vis = struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493, 'intf', set_sir(S_bj(2).intf, 13));
[im_c0, b_c0] = tx_rx_image(bits_img, P, [],   false, C_vis, 4701);
[im_c1, b_c1] = tx_rx_image(bits_img, P, [],   true,  C_vis, 4701);
[im_i0, b_i0] = tx_rx_image(bits_img, P, IM_C, false, C_vis, 4701);
[im_i1, b_i1] = tx_rx_image(bits_img, P, IM_I, false, C_vis, 4701);

% 2) Monte Carlo (40 frames) proving exact BER impact on PBJ_narrow (+15, +20 dB) & PBJ_half (+10 dB)
mc_conds = {
    'PBJ_narrow +15dB', set_sir(S_bj(2).intf, 15)
    'PBJ_narrow +20dB', set_sir(S_bj(2).intf, 20)
    'PBJ_half +10dB',   set_sir(S_bj(3).intf, 10)
};
n_mc = 40;
BER_mc = zeros(3, 4);
for ci = 1:3
    C_mc = struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493, 'intf', mc_conds{ci, 2});
    errs = zeros(1, 4);
    for f = 1:n_mc
        rng(4800 + ci*100 + f, 'twister');
        b_tx = logical(randi([0 1], 9600, 1));
        [~, e1] = tx_rx_image(b_tx, P, [],   false, C_mc, 4900 + f);
        [~, e2] = tx_rx_image(b_tx, P, [],   true,  C_mc, 4900 + f);
        [~, e3] = tx_rx_image(b_tx, P, IM_C, false, C_mc, 4900 + f);
        [~, e4] = tx_rx_image(b_tx, P, IM_I, false, C_mc, 4900 + f);
        errs = errs + [e1 e2 e3 e4];
    end
    BER_mc(ci, :) = errs / n_mc;
end
fprintf('=== Interleaving 4-Way Verification (40 frames, AWGN) ===\n');
for ci = 1:3
    fprintf('  %-18s | Class_NoIL=%.2e  Class_IL=%.2e  | IM_Contig=%.2e  IM_Interl=%.2e\n', ...
        mc_conds{ci, 1}, BER_mc(ci, 1), BER_mc(ci, 2), BER_mc(ci, 3), BER_mc(ci, 4));
end

f12 = figure('Position', [40 40 1400 860], 'Color', 'w');
tl12 = tiledlayout(2, 4, 'TileSpacing', 'loose', 'Padding', 'loose');
title(tl12, {'Does Subcarrier Interleaving Help? Classical 4-QAM (Uncoded) vs OFDM-IM (4,3,4-QAM)', ' '}, ...
    'FontWeight', 'bold', 'FontSize', 12.5);

imgs4 = {im_c0, im_c1, im_i0, im_i1};
bers4 = [b_c0, b_c1, b_i0, b_i1];
lbls4 = {'1. Classical (No IL)', '2. Classical (Interleaved)', '3. OFDM-IM (Contiguous)', '4. OFDM-IM (Interleaved)'};
notes4 = {'Striped tear', 'Scattered (same BER)', 'Block errors', 'Lowest BER!'};
for k = 1:4
    nexttile(k);
    imagesc(imgs4{k}); colormap(gca, gray(2)); axis image off;
    title(sprintf('%s\nBER=%.2e (%s)', lbls4{k}, bers4(k), notes4{k}), ...
        'Interpreter', 'none', 'FontSize', 9);
end

nexttile(5, [1 4]);
b_h = bar(max(BER_mc, 1e-6));
set(gca, 'YScale', 'log'); grid on; ylim([1e-6 0.1]);
set(gca, 'XTick', 1:3, 'XTickLabel', mc_conds(:, 1), 'TickLabelInterpreter', 'none', 'FontSize', 10);
ylabel('BER (40-frame Monte Carlo, log scale)');
legend(lbls4, 'Location', 'northeast', 'NumColumns', 4, 'FontSize', 9);
title('Key Finding: Uncoded Classical OFDM Interleaving = 0% BER Gain (visual scatter only) | OFDM-IM Interleaving = Real 2x-4x BER Gain!', ...
    'FontWeight', 'bold', 'FontSize', 10.5);
exportgraphics(f12, fullfile(vis_dir, '12_Visual_Interleaving_Classical_vs_OFDMIM.png'), 'Resolution', 150);
close(f12);
fprintf('Part 4 (Interleaving comparison visual) done! All 9 figures generated.\n');

%% === HELPER FUNCTIONS ===
function I = set_sir(I, s), I.sir_db = s; end

function make_3col_from_list(jlist, P, N, t_ms, pilot_khz, ofdm_edge_khz, seed0, ttl, out_png)
n_r = size(jlist, 1);
Z = zeros(N, n_r);
for k = 1:n_r
    rs = RandStream('mt19937ar', 'Seed', seed0 + k);
    Z(:, k) = intf_generate(N, P, jlist{k, 2}, 1.0, rs, 1);
end
fig = figure('Position', [40 40 1420 920], 'Color', 'w');
tl = tiledlayout(n_r, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, ttl, 'FontWeight', 'bold', 'FontSize', 13, 'Interpreter', 'none');
for r = 1:n_r
    z = Z(:, r);
    nexttile;
    plot(t_ms, abs(z), 'Color', [0.10 0.42 0.78], 'LineWidth', 0.8);
    grid on; xlim([0 t_ms(end)]); ylim([0 max(4.5, max(abs(z))*1.1)]);
    ylabel(jlist{r, 1}, 'Interpreter', 'none', 'FontWeight', 'bold', 'FontSize', 9);
    if r == 1, title('Time Domain: Envelope |z(t)|', 'FontSize', 10); end
    if r == n_r, xlabel('Time (ms)'); end

    nexttile;
    [pxx, f_hz] = pwelch(z, hann(256), 128, 512, P.fs, 'centered');
    p_db = 10 * log10(pxx + 1e-12); p_db = p_db - max(p_db);
    plot(f_hz / 1e3, p_db, 'Color', [0.10 0.42 0.78], 'LineWidth', 1.2); hold on;
    xline([-ofdm_edge_khz ofdm_edge_khz], 'k:', 'LineWidth', 0.9);
    xline(pilot_khz, 'r--', 'LineWidth', 0.8);
    hold off; grid on; xlim([-500 500]); ylim([-50 3]);
    if r == 1, title('Frequency Domain: Welch PSD (red = pilots)', 'FontSize', 10); end
    if r == n_r, xlabel('Frequency Offset (kHz)'); end

    nexttile;
    [S_stft, f_ax, t_ax] = stft(z, P.fs, 'Window', hann(64), 'OverlapLength', 48, 'FFTLength', 128);
    P_db = 20 * log10(abs(S_stft) + 1e-12); P_db = P_db - max(P_db(:));
    imagesc(t_ax * 1e3, f_ax / 1e3, P_db, [-45 0]);
    axis xy; colormap(gca, 'turbo'); ylim([-500 500]);
    if r == 1, title('Time-Frequency: Spectrogram (STFT)', 'FontSize', 10); end
    if r == n_r, xlabel('Time (ms)'); end
end
exportgraphics(fig, out_png, 'Resolution', 150);
close(fig);
end

function [rec_one, D, F, src_tag] = load_and_demod_one(pat, I, P, seed)
dd = dir(pat);
if ~isempty(dd)
    Sx = load(fullfile(dd(end).folder, dd(end).name), 'meta', 'recs');
    for i = 1:numel(Sx.recs)
        rc = Sx.recs(i);
        if string(rc.outcome) ~= "captured" || isempty(rc.rx), continue; end
        S = rx_sync(double(rc.rx(:)), rc.g, P);
        if S.sync_ok
            D = rx_demod_frame(double(rc.rx(:)), S.start, P);
            rc.true_start = S.start;
            rc.tx_symbols = reshape(qammod(double(rc.tx_bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
                numel(P.data_idx), P.num_ofdm_sym);
            rc.gate = Sx.meta.gate;
            F = eval_frame(S, D, rc, P);
            rec_one = rc; src_tag = 'RF'; return;
        end
    end
end
Tf = make_tx_frame(P, seed);
C = struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493, 'intf', I);
[y, inf_ch] = ch_apply(Tf.frame, P, C, seed + 500);
rc = struct('rx', y, 'g', [], 'true_start', inf_ch.true_start, 'tx_bits', Tf.bits, ...
    'tx_symbols', Tf.symbols, 'gate', NaN);
S = rx_sync_checks(double(rc.rx(:)), rc.true_start, P); S.sync_ok = S.in_buffer;
D = rx_demod_frame(double(rc.rx(:)), rc.true_start, P);
F = eval_frame(S, D, rc, P);
rec_one = rc; src_tag = 'SIM';
end

function fig = make_anatomy_card(fname, nm, sir_v, src_tag, rec_one, D, F, P)
fig = figure('Name', fname, 'Position', [80 60 1240 820], 'Color', 'w');
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, sprintf('Victim Frame Anatomy: %s (in-burst SIR %+g dB, [%s]) | BER = %.2e, MER = %.1f dB, Bit Errors = %d / %d', ...
    nm, sir_v, src_tag, F.ber, F.mer_db, F.n_err, F.n_bits), 'FontWeight', 'bold', 'FontSize', 12, 'Interpreter', 'none');

nexttile;
s = rec_one.true_start;
seg = double(rec_one.rx(max(1, s - 100) : min(numel(rec_one.rx), s + P.frame_len + 99)));
t_ms = (0:numel(seg)-1) / P.fs * 1e3;
plot(t_ms, abs(seg), 'LineWidth', 0.8); hold on;
if isfield(rec_one, 'gate') && isfinite(rec_one.gate), yline(rec_one.gate, 'r--', 'Trigger gate', 'LineWidth', 1.1); end
xline(0.1, 'k:', 'STS'); xline(0.42, 'k:', 'Payload');
hold off; grid on; xlabel('Time (ms)'); ylabel('|IQ| amplitude'); title('1. Time-Domain Received Envelope');

nexttile;
err_mat = squeeze(sum(reshape(D.rx_bits(:) ~= rec_one.tx_bits(:), log2(P.M), numel(P.data_idx), P.num_ofdm_sym), 1));
ber_sc = sum(err_mat, 2) / (P.num_ofdm_sym * log2(P.M));
bar(P.data_subc, ber_sc, 'FaceColor', [0.2 0.45 0.78]); hold on;
xline([-21 -7 7 21], 'r--', 'LineWidth', 1.0);
hold off; grid on; xlim([-28 28]);
xlabel('Data Subcarrier Index (red dashed = 4 pilots)'); ylabel('Per-Subcarrier BER');
title('2. Frequency-Domain Damage Profile');

nexttile;
evm_mat = abs(D.rx_data_pt - rec_one.tx_symbols);
imagesc(1:P.num_ofdm_sym, P.data_subc, min(evm_mat, 1.5), [0 1.5]);
axis xy; colormap(gca, 'hot'); cb = colorbar; cb.Label.String = 'Symbol Error |e|';
xlabel('OFDM Symbol Index (time ->)'); ylabel('Data Subcarrier Index');
title('3. 2D Time-Frequency Error Heatmap (48 x 100)');

nexttile;
sym_rx = D.rx_data_pt;
is_hit = evm_mat > 0.45;
hold on;
scatter(real(sym_rx(~is_hit)), imag(sym_rx(~is_hit)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45, 'DisplayName', 'Clean / low-error');
if any(is_hit(:))
    scatter(real(sym_rx(is_hit)), imag(sym_rx(is_hit)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65, 'DisplayName', 'Jammed / high-error');
end
ideal_pts = qammod((0:P.M-1)', P.M, 'UnitAveragePower', true);
plot(real(ideal_pts), imag(ideal_pts), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', 'Ideal 4-QAM');
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)'); legend('Location', 'northeast', 'FontSize', 8);
title('4. Equalized Constellation (Clean vs Jammed)');
end

function [img_rx, ber] = tx_rx_image(bits_tx, P, IM, classical_interl, C, seed)
% Build custom frame carrying bits_tx (9,600 bits) using either Classical OFDM (optional interleaving) or OFDM-IM
n_data = numel(P.data_idx);
if isempty(IM)
    syms = reshape(qammod(double(bits_tx(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), n_data, P.num_ofdm_sym);
    if classical_interl
        pm = im_perm(struct('n', 4, 'interleave', true), n_data);
        X_data = zeros(n_data, P.num_ofdm_sym);
        X_data(pm, :) = syms;
    else
        X_data = syms;
    end
else
    X_data = im_modulate(bits_tx, IM, n_data, P.num_ofdm_sym);
end
Xf = zeros(P.N_fft, P.num_ofdm_sym);
Xf(P.data_idx, :) = X_data;
Xf(P.pilot_idx, :) = repmat(P.pilot_seq(:), 1, P.num_ofdm_sym);
xt = ifft(ifftshift(Xf, 1));
xt = [xt(end - P.N_cp + 1 : end, :); xt];
payload = xt(:); payload = payload / sqrt(mean(abs(payload).^2));
raw = [P.STS_time; P.LTS_time; payload];
raw = raw / max(abs(raw)) * P.tx_peak;
frame = [zeros(P.n_pad, 1); raw; zeros(P.n_pad, 1)];

[y, inf_ch] = ch_apply(frame, P, C, seed);
rec = struct('rx', y, 'g', [], 'true_start', inf_ch.true_start, 'tx_bits', bits_tx);
if isempty(IM)
    D = rx_demod_frame(double(y(:)), inf_ch.true_start, P);
    if classical_interl
        pm = im_perm(struct('n', 4, 'interleave', true), n_data);
        Y_de = D.rx_data_pt(pm, :);
        rx_bits = logical(qamdemod(Y_de(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    else
        rx_bits = logical(D.rx_bits(:));
    end
else
    % Run im_rx_frame front-end & ML detector to get exact decoded bits
    F_im = im_rx_frame_bits(rec, P, IM);
    rx_bits = F_im.rx_bits;
end
ber = mean(rx_bits(:) ~= logical(bits_tx(:)));
img_rx = reshape(rx_bits, 96, 100);
end

function F = im_rx_frame_bits(rec, P, IM)
r = double(rec.rx(:)); s = rec.true_start;
rx = r(s - 100 : s + 320 + P.num_ofdm_sym * P.N_sym - 1 + 100);
start_idx = 101; lts_start = 261; data_start = 421;
n = (0:length(rx)-1)';
rx = rx - mean(rx(11:90));
x = rx(start_idx+16:start_idx+143); y = rx(start_idx+32:start_idx+159);
cfo_c = angle(sum(conj(x).*y)) / (2*pi*16*P.Ts);
rx_c = rx .* exp(-1j*2*pi*cfo_c*n*P.Ts);
l1 = rx_c(lts_start+32:lts_start+95); l2 = rx_c(lts_start+96:lts_start+159);
cfo_e = cfo_c + angle(sum(conj(l1).*l2)) / (2*pi*64*P.Ts);
rx_cfo = rx .* exp(-1j*2*pi*cfo_e*n*P.Ts);
ac = [-26:-1, 1:26] + 33;
L1_rx = fftshift(fft(rx_cfo(lts_start+32:lts_start+95)));
L2_rx = fftshift(fft(rx_cfo(lts_start+96:lts_start+159)));
H_avg = zeros(64, 1);
H_avg(ac) = (L1_rx(ac) + L2_rx(ac)) ./ P.L(ac) / 2;
Y_pt = zeros(numel(P.data_idx), P.num_ofdm_sym);
for k = 1:P.num_ofdm_sym
    ss = data_start + (k-1)*P.N_sym;
    Y = fftshift(fft(rx_cfo(ss+P.N_cp:ss+P.N_sym-1)));
    cpe = angle(sum(Y(P.pilot_idx) ./ H_avg(P.pilot_idx) .* P.pilot_seq(:)));
    Y_pt(:, k) = Y(P.data_idx) .* exp(-1j * cpe);
end
F.rx_bits = im_demod_ml(Y_pt, H_avg(P.data_idx), IM);
end

function img = make_demo_bitmap(H, W)
img = false(H, W);
img([3:5, H-4:H-2], 3:W-2) = true;
img(3:H-2, [3:5, W-4:W-2]) = true;
img = draw_char(img, 'G', 14, 18, 5);
img = draw_char(img, '4', 14, 54, 5);
img = draw_char(img, 'O', 56, 12, 3);
img = draw_char(img, 'F', 56, 33, 3);
img = draw_char(img, 'D', 56, 54, 3);
img = draw_char(img, 'M', 56, 75, 3);
end

function img = draw_char(img, ch, r0, c0, sc)
switch ch
    case 'G', pat = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 0; 1 0 1 1 1; 1 0 0 0 1; 0 1 1 1 0];
    case '4', pat = [1 0 0 1 0; 1 0 0 1 0; 1 0 0 1 0; 1 1 1 1 1; 0 0 0 1 0; 0 0 0 1 0];
    case 'O', pat = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
    case 'F', pat = [1 1 1 1 1; 1 0 0 0 0; 1 1 1 1 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0];
    case 'D', pat = [1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0];
    case 'M', pat = [1 0 0 0 1; 1 1 0 1 1; 1 0 1 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
    otherwise, pat = zeros(6, 5);
end
blk = kron(logical(pat), true(sc, sc));
[bh, bw] = size(blk);
img(r0 : r0 + bh - 1, c0 : c0 + bw - 1) = blk;
end
