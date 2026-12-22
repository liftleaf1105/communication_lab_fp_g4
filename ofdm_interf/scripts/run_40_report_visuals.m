%% run_40_report_visuals: Generate publication-ready report & slide visuals (no USRP touched).
% Produces into results/report/figures/visuals/:
%   01_7Jammers_Spectrogram_Fingerprint.png : 2x4 time-frequency spectrograms (Clean + 7 jammers)
%   02_4Panel_Anatomy_PBJ_narrow.png        : 4-panel victim anatomy (time, per-tone, 2D heatmap, constellation)
%   03_4Panel_Anatomy_Sweep.png             : 4-panel victim anatomy (diagonal sweep track!)
%   04_4Panel_Anatomy_Pulse.png             : 4-panel victim anatomy (vertical pulse stripes!)
%   05_4Panel_Anatomy_Pilot_only.png        : 4-panel victim anatomy (0 data tones hit -> full-band phase error!)
% Uses real RF captures (.mat) when present on disk (data/clean, data/bjpbj_4qam, data/sweep_aj_random_4qam, data/pulse_4qam), and
% falls back seamlessly to REC (real clean hardware IQ + digital jammer) or SIM when a .mat is
% absent locally. Each subplot explicitly labels its data provenance (RF / REC / SIM).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
fig_dir = exp_fig_dir('report', 'visuals');
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
close all;

P = ofdm_config('M', 4);
S_bj = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);

% Optional REC reference frame (real 2920 clean hardware IQ) for fallback
ref_clean = [];
bf = find_result('rf_baseline.mat');
if exist(bf, 'file')
    B = load(bf);
    cfiles = B.baseline_files(contains(B.baseline_files, '_4qam'));
    if ~isempty(cfiles)
        [refs, ~] = rec_build_refs(cellstr(cfiles(1)));
        if ~isempty(refs), ref_clean = refs(1); end
    end
end

% --- 1. 7-Jammer + Clean Time-Frequency Spectrogram Fingerprint (2x4 grid) ---
spec_list = {
    'Clean',      struct('type', 'none', 'sir_db', Inf),           fullfile(exp_data_dir('clean'), 'RF_clean_dual_4qam_*.mat'),               Inf
    'BJ',         set_sir(S_bj(1).intf, 5),                        fullfile(exp_data_dir('bjpbj_4qam'), 'RF_dualtx_BJ_sir+5_4qam_*.mat'),            5
    'PBJ_narrow', set_sir(S_bj(2).intf, 5),                        fullfile(exp_data_dir('bjpbj_4qam'), 'RF_dualtx_PBJ_narrow_sir+5_4qam_*.mat'),    5
    'PBJ_half',   set_sir(S_bj(3).intf, 5),                        fullfile(exp_data_dir('bjpbj_4qam'), 'RF_dualtx_PBJ_half_sir+5_4qam_*.mat'),      5
    'Sweep',      set_sir(S_ext(1).intf, 5),                       fullfile(exp_data_dir('sweep_aj_random_4qam'), 'RF_dualtx_Sweep_sir+5_4qam_*.mat'), 5
    'AJ',         set_sir(S_ext(2).intf, 5),                       fullfile(exp_data_dir('sweep_aj_random_4qam'), 'RF_dualtx_AJ_sir+5_4qam_*.mat'),  5
    'Random',     set_sir(S_ext(3).intf, 5),                       fullfile(exp_data_dir('sweep_aj_random_4qam'), 'RF_dualtx_Random_sir+5_4qam_*.mat'), 5
    'Pulse',      set_sir(S_pul(1).intf, 0),                       fullfile(exp_data_dir('pulse_4qam'), 'RF_dualtx_Pulse_sir+0_4qam_*.mat'), 0
};

f1 = figure('Name', '01_7Jammers_Spectrogram_Fingerprint', 'Position', [50 50 1500 720], 'Color', 'w');
tl = tiledlayout(2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Time-Frequency Fingerprints: Clean OFDM vs All 7 Jammer Types (fs = 1 MHz)', 'FontWeight', 'bold', 'FontSize', 13);

for k = 1:size(spec_list, 1)
    nm = spec_list{k, 1};
    I = spec_list{k, 2};
    pat = spec_list{k, 3};
    [seg, src_tag] = load_frame_segment(pat, I, P, ref_clean, 4000 + k);
    nexttile;
    plot_stft(seg, P.fs);
    if isinf(spec_list{k, 4})
        title(sprintf('%s [%s]', nm, src_tag), 'Interpreter', 'none', 'FontSize', 10);
    else
        title(sprintf('%s (SIR %+g dB) [%s]', nm, spec_list{k, 4}, src_tag), 'Interpreter', 'none', 'FontSize', 10);
    end
    if k > 4, xlabel('Time (ms)'); end
    if k == 1 || k == 5, ylabel('Freq offset (kHz)'); end
end
exportgraphics(f1, fullfile(fig_dir, '01_7Jammers_Spectrogram_Fingerprint.png'), 'Resolution', 160);

% --- 2. 4-Panel Victim Anatomy Cards ---
d_pil = zeros(P.N_fft, 1);
d_pil(P.pilot_idx) = 1;
I_pilot = struct('type', 'arbitrary', 'mask', d_pil, 'sir_db', 10);

anatomy_list = {
    '02_4Panel_Anatomy_PBJ_narrow', 'PBJ_narrow', set_sir(S_bj(2).intf, 10),  fullfile(exp_data_dir('bjpbj_4qam'), 'RF_dualtx_PBJ_narrow_sir+10_4qam_*.mat'), 10, S_bj(2).hit_subc
    '03_4Panel_Anatomy_Sweep',      'Sweep',      set_sir(S_ext(1).intf, 10), fullfile(exp_data_dir('sweep_aj_random_4qam'), 'RF_dualtx_Sweep_sir+10_4qam_*.mat'), 10, []
    '04_4Panel_Anatomy_Pulse',      'Pulse',      set_sir(S_pul(1).intf, 0),  fullfile(exp_data_dir('pulse_4qam'), 'RF_dualtx_Pulse_sir+0_4qam_*.mat'), 0, []
    '05_4Panel_Anatomy_Pilot_only', 'Pilot_only', I_pilot,                    fullfile(exp_data_dir('targeted_4qam'), 'RF_dualtx_Pilot_only_sir+10_4qam_*.mat'), 10, []
};

for k = 1:size(anatomy_list, 1)
    fname = anatomy_list{k, 1};
    nm = anatomy_list{k, 2};
    I = anatomy_list{k, 3};
    pat = anatomy_list{k, 4};
    sir_v = anatomy_list{k, 5};
    hit_sc = anatomy_list{k, 6};
    [rec_one, D, F, src_tag] = load_and_demod_one(pat, I, P, ref_clean, 4100 + k);
    f_card = make_anatomy_card(fname, nm, sir_v, src_tag, rec_one, D, F, P, hit_sc);
    exportgraphics(f_card, fullfile(fig_dir, [fname '.png']), 'Resolution', 160);
end

fprintf('Saved 5 report visual figures to %s\n', fig_dir);

function I = set_sir(I, sir_db)
I.sir_db = sir_db;
end

function [seg, src_tag] = load_frame_segment(pat, I, P, ref_clean, seed)
if ~isempty(pat)
    dd = dir(pat);
    if ~isempty(dd)
        Sx = load(fullfile(dd(end).folder, dd(end).name), 'recs');
        for i = 1:numel(Sx.recs)
            r = Sx.recs(i);
            if r.outcome == "captured" && ~isempty(r.rx) && ~isempty(r.g)
                S = rx_sync(double(r.rx(:)), r.g, P);
                if S.sync_ok && S.start > 100 && S.start + P.frame_len + 100 <= numel(r.rx)
                    seg = double(r.rx(S.start - 100 : S.start + P.frame_len + 99));
                    src_tag = 'RF';
                    return;
                end
            end
        end
    end
end
if ~isempty(ref_clean)
    C_rec = struct('intf', I, 'snr_db', Inf, 'noise_end', min(ref_clean.ref_start, ref_clean.g) - 200);
    y = rec_inject(ref_clean.rx, ref_clean.ref_start, P, C_rec, seed);
    s = ref_clean.ref_start;
    seg = double(y(s - 100 : s + P.frame_len + 99));
    src_tag = 'REC';
else
    Tf = make_tx_frame(P, seed);
    [y, inf_ch] = ch_apply(Tf.frame, P, struct('intf', I, 'snr_db', 28, 'cfo_hz', 0), seed + 100);
    s = inf_ch.true_start;
    seg = double(y(s - 100 : s + P.frame_len + 99));
    src_tag = 'SIM';
end
end

function [rec_one, D, F, src_tag] = load_and_demod_one(pat, I, P, ref_clean, seed)
if ~isempty(pat)
    dd = dir(pat);
    if ~isempty(dd)
        Sx = load(fullfile(dd(end).folder, dd(end).name), 'meta', 'recs');
        best_r = []; best_D = []; best_F = []; best_err = -1;
        for i = 1:min(numel(Sx.recs), 25)
            r = Sx.recs(i);
            if r.outcome ~= "captured" || isempty(r.rx) || isempty(r.g), continue; end
            S = rx_sync(double(r.rx(:)), r.g, P);
            if ~S.sync_ok, continue; end
            D_i = rx_demod_frame(double(r.rx(:)), S.start, P);
            r.true_start = S.start;
            r.tx_symbols = reshape(qammod(double(r.tx_bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
                numel(P.data_idx), P.num_ofdm_sym);
            F_i = eval_frame(S, D_i, r, P);
            if F_i.n_err > best_err
                best_err = F_i.n_err;
                best_r = r; best_r.gate = Sx.meta.gate;
                best_D = D_i; best_F = F_i;
            end
            if best_err >= 20, break; end
        end
        if ~isempty(best_r)
            rec_one = best_r; D = best_D; F = best_F; src_tag = 'RF';
            return;
        end
    end
end
if ~isempty(ref_clean)
    C_rec = struct('intf', I, 'snr_db', Inf, 'noise_end', min(ref_clean.ref_start, ref_clean.g) - 200);
    y = rec_inject(ref_clean.rx, ref_clean.ref_start, P, C_rec, seed);
    s = ref_clean.ref_start;
    tx_sym = reshape(qammod(double(ref_clean.tx_bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);
    rc = struct('rx', y, 'g', ref_clean.g, 'true_start', s, 'tx_bits', ref_clean.tx_bits, ...
        'tx_symbols', tx_sym, 'gate', NaN);
    S = rx_sync_checks(double(y(:)), s, P);
    S.sync_ok = S.in_buffer;
    D = rx_demod_frame(double(y(:)), s, P);
    F = eval_frame(S, D, rc, P);
    rec_one = rc; src_tag = 'REC';
else
    Tf = make_tx_frame(P, seed);
    [y, inf_ch] = ch_apply(Tf.frame, P, struct('intf', I, 'snr_db', 28, 'cfo_hz', 0), seed + 100);
    rc = struct('rx', y, 'g', [], 'true_start', inf_ch.true_start, 'tx_bits', Tf.bits, ...
        'tx_symbols', Tf.symbols, 'gate', NaN);
    S = rx_sync_checks(double(rc.rx(:)), rc.true_start, P);
    S.sync_ok = S.in_buffer;
    D = rx_demod_frame(double(rc.rx(:)), rc.true_start, P);
    F = eval_frame(S, D, rc, P);
    rec_one = rc; src_tag = 'SIM';
end
end

function plot_stft(seg, fs)
win = hann(64);
noverlap = 48;
nfft = 128;
[S_stft, f_ax, t_ax] = stft(seg, fs, 'Window', win, 'OverlapLength', noverlap, 'FFTLength', nfft);
P_db = 20 * log10(abs(S_stft) + 1e-12);
P_db = P_db - max(P_db(:));
imagesc(t_ax * 1e3, f_ax / 1e3, P_db, [-45 0]);
axis xy;
colormap(gca, 'turbo');
ylim([-500 500]);
end

function fig = make_anatomy_card(fname, nm, sir_v, src_tag, rec_one, D, F, P, hit_sc)
fig = figure('Name', fname, 'Position', [80 60 1240 820], 'Color', 'w');
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, sprintf('Victim Frame Anatomy: %s (in-burst SIR %+g dB, [%s]) | BER = %.2e, MER = %.1f dB, Bit Errors = %d / %d', ...
    nm, sir_v, src_tag, F.ber, F.mer_db, F.n_err, F.n_bits), 'FontWeight', 'bold', 'FontSize', 12, 'Interpreter', 'none');

% 1) Top-left: Time-domain IQ envelope around frame
nexttile;
s = rec_one.true_start;
seg = double(rec_one.rx(max(1, s - 100) : min(numel(rec_one.rx), s + P.frame_len + 99)));
t_ms = (0:numel(seg)-1) / P.fs * 1e3;
plot(t_ms, abs(seg), 'LineWidth', 0.8); hold on;
if isfield(rec_one, 'gate') && isfinite(rec_one.gate)
    yline(rec_one.gate, 'r--', 'Trigger gate', 'LineWidth', 1.1);
end
xline(0.1, 'k:', 'STS'); xline(0.42, 'k:', 'Payload');
hold off; grid on; xlabel('Time (ms)'); ylabel('|IQ| amplitude');
title('1. Time-Domain Received Envelope');

% 2) Top-right: Per-subcarrier EVM / BER
nexttile;
err_mat = squeeze(sum(reshape(D.rx_bits(:) ~= rec_one.tx_bits(:), log2(P.M), numel(P.data_idx), P.num_ofdm_sym), 1));
ber_sc = sum(err_mat, 2) / (P.num_ofdm_sym * log2(P.M));
bar(P.data_subc, ber_sc, 'FaceColor', [0.2 0.45 0.78]); hold on;
xline([-21 -7 7 21], 'r--', 'LineWidth', 1.0);
hold off; grid on; xlim([-28 28]);
xlabel('Data Subcarrier Index (red dashed = 4 pilots)'); ylabel('Per-Subcarrier BER');
title('2. Frequency-Domain Damage Profile');

% 3) Bottom-left: 48 x 100 2D EVM / Error Heatmap
nexttile;
evm_mat = abs(D.rx_data_pt - rec_one.tx_symbols);
imagesc(1:P.num_ofdm_sym, P.data_subc, min(evm_mat, 1.5), [0 1.5]);
axis xy; colormap(gca, 'hot'); cb = colorbar; cb.Label.String = 'Symbol Error |e|';
xlabel('OFDM Symbol Index (time ->)'); ylabel('Data Subcarrier Index');
title('3. 2D Time-Frequency Error Heatmap (48 x 100)');

% 4) Bottom-right: Color-coded Equalized 4-QAM Constellation
nexttile;
sym_rx = D.rx_data_pt;
if ~isempty(hit_sc)
    is_hit = repmat(ismember(P.data_subc(:), hit_sc(:)), 1, P.num_ofdm_sym);
else
    is_hit = evm_mat > 0.45;
end
hold on;
scatter(real(sym_rx(~is_hit)), imag(sym_rx(~is_hit)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45, 'DisplayName', 'Clean / low-error');
if any(is_hit(:))
    scatter(real(sym_rx(is_hit)), imag(sym_rx(is_hit)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65, 'DisplayName', 'Jammed / high-error');
end
ideal_pts = qammod((0:P.M-1)', P.M, 'UnitAveragePower', true);
plot(real(ideal_pts), imag(ideal_pts), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', 'Ideal 4-QAM');
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)');
legend('Location', 'northeast', 'FontSize', 8);
title('4. Equalized Constellation (Clean vs Jammed)');
end
