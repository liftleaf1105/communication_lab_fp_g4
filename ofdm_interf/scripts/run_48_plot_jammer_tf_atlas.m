%% run_48_plot_jammer_tf_atlas: 2x5 publication-style Time-Frequency Taxonomy using REAL intf_generate waveforms.
% Uses the same 'turbo' spectrogram colormap as run_42_plot_jammer_waveforms, on a tighter [-25, 0] dB relative-power scale
% (run_42 uses [-40, 0] dB).
% Computes exact 64-FFT OFDM-grid time-frequency power maps for all 10 core jammer types generated
% directly by intf_generate.m (using the exact Lab 5 / repo parameters).
% Output: results/report/figures/paper/P00_Jammer_TF_Taxonomy_RealWaveforms.png (300 DPI)

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
paper_dir = fullfile(exp_results_dir('report'), 'figures', 'paper');
if ~exist(paper_dir, 'dir'), mkdir(paper_dir); end
close all;

P = ofdm_config('M', 4);
S_main = bjpbj_scenarios(P, false);
S_ext  = bjpbj_scenarios(P, true);
S_pul  = pulse_scenarios(P);

d_pil = zeros(P.N_fft, 1);
d_pil(P.pilot_idx) = 1;

N = P.frame_len;       % 8320 samples = 320 preamble (0.32 ms) + 8000 payload (8.00 ms)
frame_start = 1;
P_ref = 1.0;

items = {
    '1. BJ (Barrage)',       'Uniform full-band (1\times)',      S_main(1).intf,                               'energy',   101
    '2. PBJ\_narrow',        '7/48 data tones (+8.7 dB)',        S_main(2).intf,                               'energy',   102
    '3. PBJ\_half',          '24/48 data tones (+3.0 dB)',       S_main(3).intf,                               'energy',   103
    '4. Sweep (Chirp)',      'Diagonal FM sweep (1 ms)',         S_ext(1).intf,                                'energy',   104
    '5. Pulse (10% duty)',   'Short bursts (+10 dB in-burst)',   S_pul(1).intf,                                'energy',   105
    '6. AJ (Arbitrary)',     'Kaplan AJ2 (1:2 power step)',      S_ext(2).intf,                                'energy',   106
    '7. Random',             'Symbol-wise 25% hop',              S_ext(3).intf,                                'energy',   107
    '8. STS / LTS\_only',    '1.92% preamble hit each',          struct('type', 'sts_lts_split'),              'protocol', 108
    '9. Pilot\_only',        '4 pilots only (+11.1 dB)',         struct('type', 'arbitrary', 'mask', d_pil),   'protocol', 109
    '10. Spoof\_STS',        '12 comb tones (+6.4 dB)',          struct('type', 'spoof_sts', 'active', 'all'), 'protocol', 110
};

% Same turbo floor color as run_42_plot_jammer_waveforms (this atlas uses [-25, 0] dB; run_42 uses [-40, 0] dB)
t_ms = (-0.28 : 0.08 : 7.96);
subc = -26:26;
cmap_turbo = turbo(256);
bg_dark = cmap_turbo(1, :);

fig = figure('Visible', 'off', 'Position', [40 40 1560 590], 'Color', 'w');
tl = tiledlayout(2, 5, 'TileSpacing', 'compact', 'Padding', 'loose');
tl.OuterPosition = [0.005 0.01 0.935 0.91];
title(tl, 'Jammer Time-Frequency Taxonomy — Real Waveforms on Lab 5 OFDM 64-FFT Grid (f_s = 1 MHz)', ...
    'FontWeight', 'bold', 'FontSize', 12.5, 'Color', [0.12 0.12 0.12]);

for k = 1:10
    ax = nexttile(tl, k);
    ttl_main = items{k, 1};
    ttl_sub  = items{k, 2};
    I        = items{k, 3};
    sd       = items{k, 5};
    rs       = RandStream('mt19937ar', 'Seed', sd);

    if strcmp(I.type, 'sts_lts_split')
        I_sts = struct('type', 'awgn', 'active', [0 159],   'sir_db', 0);
        I_lts = struct('type', 'awgn', 'active', [160 319], 'sir_db', 0);
        z_sts = intf_generate(N, P, I_sts, P_ref, RandStream('mt19937ar', 'Seed', sd),     frame_start);
        z_lts = intf_generate(N, P, I_lts, P_ref, RandStream('mt19937ar', 'Seed', sd + 1), frame_start);
        P_tf = compute_ofdm_tf(z_sts + z_lts, P);
    else
        if strcmpi(I.type, 'pulsed')
            I.sir_db = -10;
        else
            I.sir_db = 0;
        end
        z = intf_generate(N, P, I, P_ref, rs, frame_start);
        P_tf = compute_ofdm_tf(z, P);
    end

    % Tightened dB scale [-25, 0] dB so low-level sinc leakage fades into the floor and active jammer energy pops cleanly
    P_db = 10 * log10(P_tf + 1e-12);
    P_db = P_db - max(P_db(:));

    imagesc(ax, t_ms, subc, P_db, [-25 0]);
    axis(ax, 'xy');
    colormap(ax, cmap_turbo);
    set(ax, 'Color', bg_dark, 'Box', 'on', ...
        'XColor', [0.35 0.35 0.35], 'YColor', [0.35 0.35 0.35], 'LineWidth', 0.8, 'FontSize', 8.5);

    hold(ax, 'on');
    % Crisp dashed line separating preamble [-0.32, 0] ms and payload [0, 8] ms
    xline(ax, 0, '--', 'Color', [0.92 0.92 0.92], 'LineWidth', 0.9);

    if k == 8
        text(ax, 4.1, 0, {'98.1% payload', 'untouched'}, 'HorizontalAlignment', 'center', ...
            'FontSize', 8.5, 'FontAngle', 'italic', 'Color', [0.85 0.85 0.90]);
        text(ax, 0.25, 17, '\leftarrow STS / LTS', 'FontSize', 7.8, 'FontWeight', 'bold', ...
            'Color', [0.95 0.90 0.55], 'HorizontalAlignment', 'left');
    elseif k == 9
        text(ax, 4.0, 0, '0 data tones hit', 'HorizontalAlignment', 'center', ...
            'FontSize', 8.2, 'FontAngle', 'italic', 'Color', [0.85 0.85 0.90], ...
            'BackgroundColor', [bg_dark 0.72], 'Margin', 1.5);
    end
    hold(ax, 'off');

    xlim(ax, [-0.32 8.0]);
    ylim(ax, [-26.5 26.5]);
    set(ax, 'XTick', [0 4 8], 'XTickLabel', {'0', '4', '8 ms'}, ...
        'YTick', [-26 0 26], 'YTickLabel', {'-26', '0', '+26'});
    if mod(k - 1, 5) ~= 0
        set(ax, 'YTickLabel', {});
    else
        ylabel(ax, 'Subcarrier', 'Color', [0.20 0.20 0.20], 'FontSize', 9);
    end
    if k > 5
        xlabel(ax, 'Time (Frame)', 'Color', [0.20 0.20 0.20], 'FontSize', 9);
    end

    title(ax, {sprintf('\\bf\\color[rgb]{0.12,0.12,0.12}%s', ttl_main), ...
               sprintf('\\color[rgb]{0.35,0.35,0.35}%s', ttl_sub)}, ...
        'FontSize', 9.0, 'Interpreter', 'tex');
end

% Shared turbo colorbar on the right matching [-25, 0] dB scale
cb = colorbar(nexttile(tl, 5));
cb.Layout.Tile = 'east';
cb.Label.String = 'Rel. Power (dB)';
cb.Label.FontSize = 9.5;
cb.Ticks = [-25 -20 -15 -10 -5 0];
cb.Color = [0.22 0.22 0.22];

out_png = fullfile(paper_dir, 'P00_Jammer_TF_Taxonomy_RealWaveforms.png');
exportgraphics(fig, out_png, 'Resolution', 300);
fprintf('run_48_plot_jammer_tf_atlas: Saved %s\n', out_png);

%% --- Helper ---
function P_tf = compute_ofdm_tf(z, P)
n_slots = 4 + P.num_ofdm_sym;  % 104 slots x 80 = 8320 samples
idx_26 = (-26:26) + P.N_fft/2 + 1;
P_tf = zeros(numel(idx_26), n_slots);
for m = 1:n_slots
    s0 = (m - 1) * P.N_sym + 1;
    seg = z(s0 + P.N_cp : s0 + P.N_sym - 1);   % 64-sample FFT window
    Zf = fftshift(fft(seg, P.N_fft)) / sqrt(P.N_fft);
    P_tf(:, m) = abs(Zf(idx_26)).^2;
end
end
