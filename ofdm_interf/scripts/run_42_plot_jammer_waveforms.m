%% run_42_plot_jammer_waveforms: Visualize pure jamming waveforms in Time, Frequency (PSD), and STFT.
% Generates all 7 project jammers + Pilot_only directly via intf_generate.m (no OFDM mixed in, so
% the exact time-domain envelope, frequency-domain spectrum, and time-frequency structure are clear).
% Outputs into results/figures_jammer_waveforms/:
%   01_All_Jammers_Time_Domain.png           : 2x4 time-domain envelopes |z(t)|
%   02_All_Jammers_Freq_Domain_PSD.png       : 2x4 Welch PSDs with OFDM band & 4 pilot markers
%   03_All_Jammers_Spectrogram_STFT.png      : 2x4 time-frequency spectrograms
%   04_Summary_3Col_BJ_PBJnarrow_Sweep_Pulse.png : Slide-ready 4x3 (Time | PSD | STFT)
%   05_Summary_3Col_PBJhalf_AJ_Random_Pilot.png  : Slide-ready 4x3 (Time | PSD | STFT)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
fig_dir = fullfile(root, 'results', 'figures_jammer_waveforms');
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

P = ofdm_config('M', 4);
df = P.fs / P.N_fft;                                      % 15.625 kHz
pilot_khz = (P.pilot_idx - 33) * df / 1e3;                % [-328.125, -109.375, +109.375, +328.125] kHz
ofdm_edge_khz = 26 * df / 1e3;                            % 406.25 kHz

S_bj = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);

d_pil = zeros(P.N_fft, 1);
d_pil(P.pilot_idx) = 1;
I_pil = struct('type', 'arbitrary', 'mask', d_pil);

jammers = {
    'BJ (Barrage)',       S_bj(1).intf
    'PBJ_narrow (100k)',  S_bj(2).intf
    'PBJ_half (406k)',    S_bj(3).intf
    'Sweep (1ms chirp)',  S_ext(1).intf
    'AJ (Kaplan S2)',     S_ext(2).intf
    'Random (p=0.25)',    S_ext(3).intf
    'Pulse (10% duty)',   S_pul(1).intf
    'Pilot_only (4 pil)', I_pil
};

N = P.frame_len;                                          % 8320 samples = 8.32 ms (1 full OFDM frame)
t_ms = (0:N-1)' / P.fs * 1e3;
P_ref = 1.0;                                              % Unit desired power, in-burst SIR = 0 dB
Z_all = zeros(N, size(jammers, 1));
for k = 1:size(jammers, 1)
    I = jammers{k, 2};
    I.sir_db = 0;                                         % Same in-burst power = 1.0 for every jammer
    rs = RandStream('mt19937ar', 'Seed', 4200 + k);
    Z_all(:, k) = intf_generate(N, P, I, P_ref, rs, 1);
end

% --- Fig 1: Time Domain (2x4) ---
f1 = figure('Name', '01_All_Jammers_Time_Domain', 'Position', [40 60 1500 680], 'Color', 'w');
tl1 = tiledlayout(2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl1, 'Pure Jammer Waveforms — Time-Domain Envelope |z(t)| (fs = 1 MHz, in-burst power = 1)', ...
    'FontWeight', 'bold', 'FontSize', 13);
for k = 1:size(jammers, 1)
    nexttile;
    plot_time_panel(t_ms, Z_all(:, k));
    title(jammers{k, 1}, 'Interpreter', 'none', 'FontSize', 10);
    if k > 4, xlabel('Time (ms)'); end
    if k == 1 || k == 5, ylabel('|z(t)|'); end
end
exportgraphics(f1, fullfile(fig_dir, '01_All_Jammers_Time_Domain.png'), 'Resolution', 160);

% --- Fig 2: Frequency Domain PSD (2x4) ---
f2 = figure('Name', '02_All_Jammers_Freq_Domain_PSD', 'Position', [50 50 1500 680], 'Color', 'w');
tl2 = tiledlayout(2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl2, 'Pure Jammer Waveforms — Frequency-Domain PSD (red dashed = 4 pilots, gray = OFDM band)', ...
    'FontWeight', 'bold', 'FontSize', 13);
for k = 1:size(jammers, 1)
    nexttile;
    plot_psd_panel(Z_all(:, k), P.fs, pilot_khz, ofdm_edge_khz);
    title(jammers{k, 1}, 'Interpreter', 'none', 'FontSize', 10);
    if k > 4, xlabel('Frequency Offset (kHz)'); end
    if k == 1 || k == 5, ylabel('Rel. PSD (dB)'); end
end
exportgraphics(f2, fullfile(fig_dir, '02_All_Jammers_Freq_Domain_PSD.png'), 'Resolution', 160);

% --- Fig 3: Time-Frequency Spectrogram (2x4) ---
f3 = figure('Name', '03_All_Jammers_Spectrogram_STFT', 'Position', [60 40 1500 680], 'Color', 'w');
tl3 = tiledlayout(2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl3, 'Pure Jammer Waveforms — Time-Frequency Spectrogram (STFT, fs = 1 MHz)', ...
    'FontWeight', 'bold', 'FontSize', 13);
for k = 1:size(jammers, 1)
    nexttile;
    plot_stft_panel(Z_all(:, k), P.fs);
    title(jammers{k, 1}, 'Interpreter', 'none', 'FontSize', 10);
    if k > 4, xlabel('Time (ms)'); end
    if k == 1 || k == 5, ylabel('Freq Offset (kHz)'); end
end
exportgraphics(f3, fullfile(fig_dir, '03_All_Jammers_Spectrogram_STFT.png'), 'Resolution', 160);

% --- Fig 4 & 5: Slide-ready 4x3 cards (Time | PSD | Spectrogram) ---
make_3col_card(Z_all, jammers, [1 2 4 7], t_ms, P.fs, pilot_khz, ofdm_edge_khz, ...
    'Jammer Waveforms (Group 1): Time Domain | Frequency PSD | Spectrogram', ...
    fullfile(fig_dir, '04_Summary_3Col_BJ_PBJnarrow_Sweep_Pulse.png'));

make_3col_card(Z_all, jammers, [3 5 6 8], t_ms, P.fs, pilot_khz, ofdm_edge_khz, ...
    'Jammer Waveforms (Group 2): Time Domain | Frequency PSD | Spectrogram', ...
    fullfile(fig_dir, '05_Summary_3Col_PBJhalf_AJ_Random_Pilot.png'));

fprintf('Saved 5 jammer waveform figures to %s\n', fig_dir);

function plot_time_panel(t_ms, z)
plot(t_ms, abs(z), 'Color', [0.12 0.42 0.75], 'LineWidth', 0.8);
grid on; xlim([0 t_ms(end)]); ylim([0 4.0]);
end

function plot_psd_panel(z, fs, pilot_khz, ofdm_edge_khz)
[pxx, f] = pwelch(z, hann(256), 192, 512, fs, 'centered');
p_db = 10 * log10(pxx + 1e-15);
p_db = p_db - max(p_db);
f_khz = f / 1e3;
hold on;
patch([-ofdm_edge_khz ofdm_edge_khz ofdm_edge_khz -ofdm_edge_khz], [-45 -45 3 3], ...
    [0.92 0.94 0.97], 'EdgeColor', 'none');
plot(f_khz, max(p_db, -45), 'Color', [0.05 0.32 0.68], 'LineWidth', 1.3);
for pk = pilot_khz(:)'
    xline(pk, 'r--', 'LineWidth', 0.8);
end
hold off; grid on; xlim([-500 500]); ylim([-45 3]);
end

function plot_stft_panel(z, fs)
[S, f_ax, t_ax] = stft(z, fs, 'Window', hann(64), 'OverlapLength', 48, 'FFTLength', 128);
P_db = 20 * log10(abs(S) + 1e-12);
P_db = P_db - max(P_db(:));
imagesc(t_ax * 1e3, f_ax / 1e3, P_db, [-40 0]);
axis xy; colormap(gca, 'turbo'); ylim([-500 500]);
end

function make_3col_card(Z_all, jammers, idxs, t_ms, fs, pilot_khz, ofdm_edge_khz, ttl, out_png)
fig = figure('Position', [40 30 1420 900], 'Color', 'w');
tl = tiledlayout(numel(idxs), 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, ttl, 'FontWeight', 'bold', 'FontSize', 13);
for r = 1:numel(idxs)
    k = idxs(r);
    z = Z_all(:, k);
    % Col 1: Time
    nexttile;
    plot_time_panel(t_ms, z);
    ylabel(jammers{k, 1}, 'Interpreter', 'none', 'FontWeight', 'bold', 'FontSize', 9);
    if r == 1, title('Time Domain Envelope |z(t)|', 'FontSize', 10); end
    if r == numel(idxs), xlabel('Time (ms)'); end
    % Col 2: Frequency PSD
    nexttile;
    plot_psd_panel(z, fs, pilot_khz, ofdm_edge_khz);
    if r == 1, title('Frequency Domain PSD (dB)', 'FontSize', 10); end
    if r == numel(idxs), xlabel('Frequency Offset (kHz)'); end
    % Col 3: Spectrogram
    nexttile;
    plot_stft_panel(z, fs);
    if r == 1, title('Time-Frequency Spectrogram (STFT)', 'FontSize', 10); end
    if r == numel(idxs), xlabel('Time (ms)'); end
end
exportgraphics(fig, out_png, 'Resolution', 160);
end
