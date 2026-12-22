%% run_50_sim_ofdm_im_kaplan: Reproduces Kaplan et al., ITNAC 2020 (Figs. 2, 3, 6) + ABEP upper bound.
% Exact paper parameters:
%   N = 128, N_cp = 16, (n, k) = (4, 2) with BPSK (Table I), L = 10 equal-power Rayleigh taps.
%   Spectral efficiency: eta = m / (N + N_cp) = 128 / 144 = 0.8889 bps/Hz for BOTH OFDM-IM and
%   Classical BPSK OFDM (1.0 bit/subcarrier, equal Eb and equal average TX power).
% Outputs: results/sim_ofdm_im_kaplan.csv, results/sim_ofdm_im_kaplan.mat, results/figures_ofdm_im/Kaplan_*.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = fullfile(root, 'results');
fig_dir = fullfile(out_dir, 'figures_ofdm_im');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

N = 128;
N_cp = 16;
L = 10;
IM = im_config('im_4_2_bpsk');                            % n=4, k=2, BPSK -> p=4 bits/subblock (1.0 bps/subc)
g = N / IM.n;                                             % 32 subblocks
m = g * IM.p;                                             % 128 bits/block (same as BPSK OFDM!)
Eb = (N + N_cp) / m;                                      % 144 / 128 = 1.125 joules/bit
n_blocks = 1500;                                          % 1500 blocks x 128 bits = 192,000 bits/point

fprintf('Kaplan ITNAC 2020 setup: N=%d, N_cp=%d, L=%d, (n,k)=(%d,%d) BPSK\n', N, N_cp, L, IM.n, IM.k);
fprintf('Fairness check: OFDM-IM = %d bits/block (%.4f bps/Hz), Classical BPSK OFDM = %d bits/block (%.4f bps/Hz)\n', ...
    m, m/(N+N_cp), N, N/(N+N_cp));
assert(m == N, 'Bit rate mismatch!');

rows = {};

% --- Experiment 1 (Kaplan Fig. 2): BER vs Eb/N0,T under BJ (No Jam, SJR = 5, 15, 25 dB) ---
snrs = 0:5:35;
sjrs_bj = [Inf 5 15 25];
d_bj = ones(N, 1);
r_bj = ones(g, 1);

f1 = figure('Name', 'Kaplan_01_Fig2_BJ_vs_SNR', 'Position', [60 60 860 600], 'Color', 'w'); hold on;
cols = lines(numel(sjrs_bj));
for si = 1:numel(sjrs_bj)
    sjr = sjrs_bj(si);
    ber_im = zeros(size(snrs));
    ber_of = zeros(size(snrs));
    for k = 1:numel(snrs)
        [ber_im(k), ber_of(k)] = sim_kaplan_point(N, L, IM, Eb, snrs(k), sjr, d_bj, 1.0, n_blocks, 5000 + si*100 + k);
        rows(end+1, :) = {"Fig2_BJ", sjr, snrs(k), 1.0, ber_im(k), ber_of(k)}; %#ok<SAGROW>
    end
    lbl = ternary(isinf(sjr), 'No Jam', sprintf('BJ SJR=%gdB', sjr));
    plot(snrs, max(ber_im, 1e-6), 'o-', 'Color', cols(si, :), 'LineWidth', 1.4, 'DisplayName', ['OFDM-IM, ' lbl]);
    plot(snrs, max(ber_of, 1e-6), 's--', 'Color', cols(si, :), 'LineWidth', 1.2, 'DisplayName', ['Classical OFDM, ' lbl]);
    if ~isinf(sjr) && sjr >= 15
        th = theory_im_abep(IM, N, N_cp, L, snrs, sjr, r_bj, 1.0);
        plot(snrs, max(th, 1e-6), ':', 'Color', cols(si, :), 'LineWidth', 1.1, 'DisplayName', ['ABEP bound, ' lbl]);
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-5 1]);
xlabel('E_b / N_{0,T} (dB)'); ylabel('BER');
legend('Location', 'southwest', 'NumColumns', 2, 'FontSize', 8);
title('Kaplan ITNAC 2020 Fig. 2: OFDM-IM vs Classical OFDM under BJ (BPSK, L=10 Rayleigh)');
exportgraphics(f1, fullfile(fig_dir, 'Kaplan_01_Fig2_BJ_vs_SNR.png'), 'Resolution', 150);

% --- Experiment 2 (Kaplan Fig. 3): Threshold SJR at fixed SNR = 30 dB under BJ & PBJ (rho=0.5) ---
sjrs_thr = 10:2:30;
snr_fix = 30;
d_pbj = [ones(N/2, 1); zeros(N/2, 1)];
ber_im_bj = zeros(size(sjrs_thr)); ber_of_bj = zeros(size(sjrs_thr));
ber_im_pbj = zeros(size(sjrs_thr)); ber_of_pbj = zeros(size(sjrs_thr));
for k = 1:numel(sjrs_thr)
    [ber_im_bj(k), ber_of_bj(k)] = sim_kaplan_point(N, L, IM, Eb, snr_fix, sjrs_thr(k), d_bj, 1.0, n_blocks, 6000 + k);
    [ber_im_pbj(k), ber_of_pbj(k)] = sim_kaplan_point(N, L, IM, Eb, snr_fix, sjrs_thr(k), d_pbj, 0.5, n_blocks, 6100 + k);
    rows(end+1, :) = {"Fig3_BJ", sjrs_thr(k), snr_fix, 1.0, ber_im_bj(k), ber_of_bj(k)}; %#ok<SAGROW>
    rows(end+1, :) = {"Fig3_PBJ_half", sjrs_thr(k), snr_fix, 0.5, ber_im_pbj(k), ber_of_pbj(k)}; %#ok<SAGROW>
end
f2 = figure('Name', 'Kaplan_02_Fig3_Threshold_SJR', 'Position', [80 80 820 560], 'Color', 'w'); hold on;
plot(sjrs_thr, max(ber_im_bj, 1e-6), 'o-', 'LineWidth', 1.5, 'DisplayName', 'OFDM-IM, BJ (\rho=1)');
plot(sjrs_thr, max(ber_of_bj, 1e-6), 'o--', 'LineWidth', 1.3, 'DisplayName', 'Classical OFDM, BJ (\rho=1)');
plot(sjrs_thr, max(ber_im_pbj, 1e-6), 's-', 'LineWidth', 1.5, 'DisplayName', 'OFDM-IM, PBJ (\rho=0.5)');
plot(sjrs_thr, max(ber_of_pbj, 1e-6), 's--', 'LineWidth', 1.3, 'DisplayName', 'Classical OFDM, PBJ (\rho=0.5)');
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-4 1e-1]);
xlabel('SJR = E_b / N_{J,T} (dB)'); ylabel('BER');
legend('Location', 'southwest');
title('Kaplan ITNAC 2020 Fig. 3: Threshold SJR (SNR = 30 dB, BPSK, L=10 Rayleigh)');
exportgraphics(f2, fullfile(fig_dir, 'Kaplan_02_Fig3_Threshold_SJR.png'), 'Resolution', 150);

% --- Experiment 3 (Kaplan Fig. 6): AJ (S2, rho=0.5) vs PBJ (rho=0.5) vs BJ at SJR = 25 dB ---
r_aj2 = [repmat(sqrt(2/3), g/4, 1); repmat(sqrt(4/3), g/4, 1); zeros(g/2, 1)];
d_aj2 = repelem(r_aj2, IM.n);
snrs_aj = 5:5:35;
sjr_aj = 25;
ber_im_aj2 = zeros(size(snrs_aj)); ber_of_aj2 = zeros(size(snrs_aj));
ber_im_pbj2 = zeros(size(snrs_aj)); ber_of_pbj2 = zeros(size(snrs_aj));
for k = 1:numel(snrs_aj)
    [ber_im_aj2(k), ber_of_aj2(k)] = sim_kaplan_point(N, L, IM, Eb, snrs_aj(k), sjr_aj, d_aj2, 0.5, n_blocks, 7000 + k);
    [ber_im_pbj2(k), ber_of_pbj2(k)] = sim_kaplan_point(N, L, IM, Eb, snrs_aj(k), sjr_aj, d_pbj, 0.5, n_blocks, 7100 + k);
    rows(end+1, :) = {"Fig6_AJ_S2", sjr_aj, snrs_aj(k), 0.5, ber_im_aj2(k), ber_of_aj2(k)}; %#ok<SAGROW>
end
th_aj2 = theory_im_abep(IM, N, N_cp, L, snrs_aj, sjr_aj, r_aj2, 0.5);
f3 = figure('Name', 'Kaplan_03_Fig6_AJ_vs_PBJ', 'Position', [100 100 820 560], 'Color', 'w'); hold on;
plot(snrs_aj, max(ber_im_aj2, 1e-6), 'o-', 'LineWidth', 1.5, 'DisplayName', 'OFDM-IM, AJ (S2, \rho=0.5) Sim');
plot(snrs_aj, max(th_aj2, 1e-6), 'o:', 'LineWidth', 1.2, 'DisplayName', 'OFDM-IM, AJ (S2, \rho=0.5) ABEP bound');
plot(snrs_aj, max(ber_im_pbj2, 1e-6), 'd-', 'LineWidth', 1.3, 'DisplayName', 'OFDM-IM, PBJ (\rho=0.5) Sim');
plot(snrs_aj, max(ber_of_aj2, 1e-6), 's--', 'LineWidth', 1.3, 'DisplayName', 'Classical OFDM, AJ (S2, \rho=0.5)');
plot(snrs_aj, max(ber_of_pbj2, 1e-6), '^--', 'LineWidth', 1.1, 'DisplayName', 'Classical OFDM, PBJ (\rho=0.5)');
hold off; set(gca, 'YScale', 'log'); grid on; ylim([1e-4 2e-1]);
xlabel('E_b / N_{0,T} (dB)'); ylabel('BER');
legend('Location', 'southwest');
title('Kaplan ITNAC 2020 Fig. 6: AJ (S2) vs PBJ at SJR = 25 dB (BPSK, L=10 Rayleigh)');
exportgraphics(f3, fullfile(fig_dir, 'Kaplan_03_Fig6_AJ_vs_PBJ.png'), 'Resolution', 150);

T = cell2table(rows, 'VariableNames', {'exp_group', 'sjr_db', 'snr_db', 'rho', 'ber_ofdm_im', 'ber_ofdm_classical'});
save(fullfile(out_dir, 'sim_ofdm_im_kaplan.mat'), 'T', 'IM', 'N', 'N_cp', 'L', 'n_blocks', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_ofdm_im_kaplan.csv'));
disp('=== Kaplan Fig. 3 Threshold SJR Summary (SNR = 30 dB) ===');
disp(T(startsWith(T.exp_group, 'Fig3_'), :));

function [ber_im, ber_of] = sim_kaplan_point(N, L, IM, Eb, snr_db, sjr_db, d_vec, rho, n_blocks, seed)
% Frequency-domain equivalent simulation of Kaplan ITNAC 2020 Eq. (1) over L-tap Rayleigh fading.
% Both OFDM-IM (active tones scaled by sqrt(n/k)) and Classical BPSK OFDM (unit tones) have
% identical average power E[|x(alpha)|^2] = 1 per subcarrier and identical Eb.
rs = RandStream('mt19937ar', 'Seed', seed);
N0_T = Eb / 10^(snr_db / 10);
if isinf(sjr_db)
    NJ_T = 0;
else
    NJ_T = Eb / 10^(sjr_db / 10);
end

% Generate L-tap i.i.d. CN(0, 1/L) Rayleigh channels for all blocks: H is N x n_blocks
h_t = sqrt(1 / (2 * L)) * (randn(rs, L, n_blocks) + 1j * randn(rs, L, n_blocks));
H = fft(h_t, N, 1);

% Same noise & jammer realizations (in frequency domain, E[|w|^2] = N0_T, E[|j|^2] = NJ_T / rho)
% Wait: because IM.X_cand already multiplies active tones by sqrt(n/k) = sqrt(N/K),
% the frequency-domain noise variance on each bin is N0_T (not K/N * N0_T), matching Eq. (1)!
W = sqrt(N0_T / 2) * (randn(rs, N, n_blocks) + 1j * randn(rs, N, n_blocks));
if NJ_T > 0
    J = sqrt(NJ_T / (2 * rho)) * (randn(rs, N, n_blocks) + 1j * randn(rs, N, n_blocks));
    DJ = d_vec(:) .* J;
else
    DJ = 0;
end

% 1) OFDM-IM
bits_im = randi(rs, [0 1], N * n_blocks, 1) > 0;
X_im = im_modulate(bits_im, IM, N, n_blocks);
Y_im = H .* X_im + W + DJ;
rx_im = im_demod_ml(Y_im, H, IM);
ber_im = mean(rx_im(:) ~= bits_im(:));

% 2) Classical BPSK OFDM (same bits, unit power per subcarrier, ML/matched-filter BPSK detection)
X_of = 1 - 2 * double(reshape(bits_im, N, n_blocks));     % 0 -> +1, 1 -> -1
Y_of = H .* X_of + W + DJ;
rx_of = real(conj(H) .* Y_of) < 0;
ber_of = mean(rx_of(:) ~= bits_im(:));
end

function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
