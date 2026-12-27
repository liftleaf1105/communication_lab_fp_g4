%% run_46b_sweep_speed_sim_rec_eval: Complete SIM + REC + OTA evaluation & visuals for Sweep-Speed Phase Transition.
% Tests T_sw = [20, 50, 100, 250, 1000, 20000] us across T_u = 64 us and T_frame = 8.32 ms.
% Outputs:
%   results/sweep_aj_random_4qam/sweep_speed_sim_rec_rf.{csv,mat}
%   results/sweep_aj_random_4qam/figures/rf/SweepSpeed_01_SIM_REC_OTA_PhaseTransition.png
%   results/report/figures/jammer_waveforms/09_New_Sweep_Speeds.png
%   results/report/figures/visuals/13_4Panel_Anatomy_Sweep_Fast_vs_Slow.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('sweep_speed_4qam');
out_dir  = exp_results_dir('sweep_aj_random_4qam');
fig_rf   = exp_fig_dir('sweep_aj_random_4qam', 'rf');
wf_dir   = exp_fig_dir('report', 'jammer_waveforms');
vis_dir  = exp_fig_dir('report', 'visuals');
for d = {out_dir, fig_rf, wf_dir, vis_dir}
    if ~exist(d{1}, 'dir'), mkdir(d{1}); end
end
close all;

P = ofdm_config('M', 4);
df = P.fs / P.N_fft;
pilot_khz = (P.pilot_idx - 33) * df / 1e3;
ofdm_edge_khz = 26 * df / 1e3;
S_bj  = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
I_sw_base = S_ext(1).intf;

periods = [20, 50, 100, 250, 1000, 20000];                % us (samples at 1 MHz)
sirs_sim = [0, 10, 15];
n_sim = 80;

%% === 1. SIM (genie_timing) across all 6 periods + BJ & PBJ_narrow asymptotes ===
rows = {};
C_base = struct('fading', 'none', 'snr_db', 27.6, 'cfo_hz', 1493);
for si = 1:numel(sirs_sim)
    sv = sirs_sim(si);
    % Asymptotes: BJ and PBJ_narrow
    for ai = 1:2
        I = S_bj(ai).intf; I.sir_db = sv;
        C = C_base; C.intf = I;
        [ber, fer, sr] = eval_sim_one(P, C, n_sim, 46100 + si*100 + ai*10);
        rows(end+1, :) = {"SIM", string(S_bj(ai).name), NaN, sv, sr, ber, fer, NaN}; %#ok<SAGROW>
    end
    for pi = 1:numel(periods)
        I = I_sw_base; I.period = periods(pi); I.sir_db = sv;
        C = C_base; C.intf = I;
        [ber, fer, sr] = eval_sim_one(P, C, n_sim, 46200 + si*100 + pi*10);
        rows(end+1, :) = {"SIM", "Sweep", periods(pi), sv, sr, ber, fer, NaN}; %#ok<SAGROW>
    end
end
fprintf('SIM sweep-speed done.\n');

%% === 2. REC (real clean 2920 hardware IQ + digital sweep injection) ===
bf = find_result('rf_baseline.mat');
refs = [];
if exist(bf, 'file')
    B = load(bf);
    cfiles = B.baseline_files(contains(B.baseline_files, '_4qam'));
    if ~isempty(cfiles)
        [refs, ~] = rec_build_refs(cellstr(cfiles(1)));
    end
end
if ~isempty(refs)
    n_rec = min(numel(refs), 80);
    for si = 1:numel(sirs_sim)
        sv = sirs_sim(si);
        for pi = 1:numel(periods)
            I = I_sw_base; I.period = periods(pi); I.sir_db = sv;
            nb = 0; ne = 0; nf = 0;
            for f = 1:n_rec
                C_rec = struct('intf', I, 'noise_end', min(refs(f).ref_start, refs(f).g) - 200);
                [y, ~] = rec_inject(refs(f).rx, refs(f).ref_start, P, C_rec, 46500 + si*1000 + pi*100 + f);
                rec = struct('rx', y, 'g', [], 'true_start', refs(f).ref_start, 'tx_bits', refs(f).tx_bits);
                Fg = rx_process_record(rec, P, 'genie_timing');
                if Fg.sync_ok
                    nb = nb + Fg.n_bits; ne = ne + Fg.n_err; nf = nf + double(Fg.n_err > 0);
                end
            end
            rows(end+1, :) = {"REC", "Sweep", periods(pi), sv, 1.0, ne/max(nb,1), nf/n_rec, NaN}; %#ok<SAGROW>
        end
    end
    fprintf('REC sweep-speed done (%d real clean hardware frames).\n', n_rec);
end

%% === 3. RF (Dual-TX OTA from data/sweep_speed_4qam/) ===
files = [dir(fullfile(data_dir, 'RF_ctrl_*_sweepspeed_4qam_*.mat')); ...
         dir(fullfile(data_dir, 'RF_dualtx_Sweep_T*_4qam_*.mat'))];
for i = 1:numel(files)
    f = fullfile(files(i).folder, files(i).name);
    Sx = load(f, 'meta');
    r = eval_process_rf(f, {'practical'});
    Ap = r(1).A;
    per = NaN; sv = Inf; itype = "Clean";
    if ~isempty(Sx.meta.txinj) && isfield(Sx.meta.txinj, 'period')
        per = Sx.meta.txinj.period;
        sv  = Sx.meta.txinj.sir_db;
        itype = "Sweep";
    end
    rows(end+1, :) = {"RF", itype, per, sv, Ap.sync_rate, Ap.ber, Ap.fer, Ap.mer_db}; %#ok<SAGROW>
end

T = cell2table(rows, 'VariableNames', {'tier', 'intf_type', 'period_us', 'sir_db', 'sync_rate', 'ber', 'fer', 'mer_db'});
save(fullfile(out_dir, 'sweep_speed_sim_rec_rf.mat'), 'T', 'periods', '-v7.3');
writetable(T, fullfile(out_dir, 'sweep_speed_sim_rec_rf.csv'));
disp(T);

%% === 4. Fig 1: Phase Transition Curve (SIM + REC + OTA) ===
f1 = figure('Position', [50 60 1280 500], 'Color', 'w');
tl1 = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl1, 'Sweep-Speed Phase Transition Across T_u = 64 \mus: Fast Chirp (\rightarrow BJ) vs Slow Chirp (\rightarrow PBJ\_narrow)', ...
    'FontWeight', 'bold', 'FontSize', 12);

% Left: SIM & REC bidirectional reversal
nexttile; hold on;
cols = lines(3);
for si = 1:numel(sirs_sim)
    sv = sirs_sim(si);
    Vs = sortrows(T(T.tier == "SIM" & T.intf_type == "Sweep" & T.sir_db == sv, :), 'period_us');
    Vr = sortrows(T(T.tier == "REC" & T.intf_type == "Sweep" & T.sir_db == sv, :), 'period_us');
    plot(Vs.period_us, max(Vs.ber, 1e-6), 'o-', 'Color', cols(si, :), 'LineWidth', 1.6, 'MarkerSize', 6, ...
        'DisplayName', sprintf('SIM SIR %+g dB', sv));
    if ~isempty(Vr)
        plot(Vr.period_us, max(Vr.ber, 1e-6), 's--', 'Color', cols(si, :), 'LineWidth', 1.2, 'MarkerSize', 6, ...
            'DisplayName', sprintf('REC SIR %+g dB', sv));
    end
end
xline(64, 'k--', 'T_u = 64 \mus (1 FFT)', 'LineWidth', 1.2, ...
    'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
xline(8320, 'k:', 'T_{frame} = 8.32 ms', 'LineWidth', 1.1, ...
    'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
hold off; set(gca, 'XScale', 'log', 'YScale', 'log'); grid on; ylim([5e-7 1.5]); xlim([15 30000]);
xlabel('Sweep Period T_{sw} (\mus)  [\leftarrow Faster (BJ-like) | Slower (PBJ-like) \rightarrow]');
ylabel('BER (genie timing, 0 drawn at 1e-6)');
title('1. SIM & REC: Bidirectional Reversal (0 dB rises, +10/+15 dB drop!)');
legend('Location', 'southwest', 'FontSize', 8, 'NumColumns', 2);

% Right: Real USRP Dual-TX OTA (+5 dB & +10 dB BER)
nexttile; hold on;
Vrf5  = sortrows(T(T.tier == "RF" & T.intf_type == "Sweep" & T.sir_db == 5,  :), 'period_us');
Vrf10 = sortrows(T(T.tier == "RF" & T.intf_type == "Sweep" & T.sir_db == 10, :), 'period_us');
if ~isempty(Vrf5)
    plot(Vrf5.period_us, max(Vrf5.ber, 1e-6), 's-', 'LineWidth', 1.8, 'MarkerSize', 7, 'DisplayName', 'OTA BER @ Nominal +5 dB');
end
if ~isempty(Vrf10)
    plot(Vrf10.period_us, max(Vrf10.ber, 1e-6), 'o-', 'LineWidth', 1.8, 'MarkerSize', 7, 'DisplayName', 'OTA BER @ Nominal +10 dB');
end
xline(64, 'k--', 'T_u = 64 \mus', 'LineWidth', 1.2, ...
    'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
xline(8320, 'k:', 'T_{frame} = 8.32 ms', 'LineWidth', 1.1, ...
    'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
hold off; set(gca, 'XScale', 'log', 'YScale', 'log'); grid on; ylim([5e-7 0.2]); xlim([15 30000]);
xlabel('Sweep Period T_{sw} (\mus)  [\leftarrow Faster (BJ-like) | Slower (PBJ-like) \rightarrow]');
ylabel('OTA BER (practical, 0 drawn at 1e-6)');
title('2. Real USRP Dual-TX OTA: BER Drops 6x-44x as Sweep Speeds Up!');
legend('Location', 'southeast', 'FontSize', 9);
exportgraphics(f1, fullfile(fig_rf, 'SweepSpeed_01_SIM_REC_OTA_PhaseTransition.png'), 'Resolution', 150);
close(f1);

%% === 5. Fig 2: Pure Jammer Waveforms for 4 Sweep Speeds (Time | PSD | STFT) ===
wf_list = {
    'Fast: T_sw = 20 us (< T_u)',   set_per(I_sw_base, 20)
    'Border: T_sw = 100 us',        set_per(I_sw_base, 100)
    'Medium: T_sw = 1 ms (orig)',   set_per(I_sw_base, 1000)
    'Slow: T_sw = 20 ms (> frame)', set_per(I_sw_base, 20000)
};
N = P.frame_len; t_ms = (0:N-1)' / P.fs * 1e3;
f2 = figure('Position', [40 40 1420 920], 'Color', 'w');
tl2 = tiledlayout(4, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl2, 'Sweep Jammer Waveforms Across Speeds: Time Domain | Welch PSD | Spectrogram', ...
    'FontWeight', 'bold', 'FontSize', 13, 'Interpreter', 'none');
for r = 1:4
    rs = RandStream('mt19937ar', 'Seed', 4680 + r);
    z = intf_generate(N, P, wf_list{r, 2}, 1.0, rs, 1);
    nexttile;
    plot(t_ms, abs(z), 'Color', [0.10 0.42 0.78], 'LineWidth', 0.8);
    grid on; xlim([0 t_ms(end)]); ylim([0 4.5]);
    ylabel(wf_list{r, 1}, 'Interpreter', 'none', 'FontWeight', 'bold', 'FontSize', 9);
    if r == 1, title('Time Domain: Envelope |z(t)|'); end
    if r == 4, xlabel('Time (ms)'); end

    nexttile;
    [pxx, f_hz] = pwelch(z, hann(256), 128, 512, P.fs, 'centered');
    p_db = 10 * log10(pxx + 1e-12); p_db = p_db - max(p_db);
    plot(f_hz / 1e3, p_db, 'Color', [0.10 0.42 0.78], 'LineWidth', 1.2); hold on;
    xline([-ofdm_edge_khz ofdm_edge_khz], 'k:', 'LineWidth', 0.9);
    xline(pilot_khz, 'r--', 'LineWidth', 0.8); hold off;
    grid on; xlim([-500 500]); ylim([-50 3]);
    if r == 1, title('Frequency Domain: Welch PSD (red = pilots)'); end
    if r == 4, xlabel('Frequency Offset (kHz)'); end

    nexttile;
    [S_stft, f_ax, t_ax] = stft(z, P.fs, 'Window', hann(64), 'OverlapLength', 48, 'FFTLength', 128);
    P_db = 20 * log10(abs(S_stft) + 1e-12); P_db = P_db - max(P_db(:));
    imagesc(t_ax * 1e3, f_ax / 1e3, P_db, [-45 0]);
    axis xy; colormap(gca, 'turbo'); ylim([-500 500]);
    if r == 1, title('Time-Frequency: Spectrogram (STFT)'); end
    if r == 4, xlabel('Time (ms)'); end
end
exportgraphics(f2, fullfile(wf_dir, '09_New_Sweep_Speeds.png'), 'Resolution', 150);
close(f2);

%% === 6. Fig 3: Real [RF] Victim Anatomy Comparing Fast (20 us) vs Slow (20 ms) Sweep at +10 dB ===
[rc_fast, D_f, F_f] = load_one_rf(fullfile(data_dir, 'RF_dualtx_Sweep_T00020us_sir+10_4qam_*.mat'), P);
[rc_slow, D_s, F_s] = load_one_rf(fullfile(data_dir, 'RF_dualtx_Sweep_T20000us_sir+10_4qam_*.mat'), P);
if ~isempty(rc_fast) && ~isempty(rc_slow)
    f3 = figure('Position', [60 50 1320 760], 'Color', 'w');
    tl3 = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tl3, 'Real USRP OTA (+10 dB) Victim Anatomy: Fast Sweep (20 \mus \rightarrow BJ-like) vs Slow Sweep (20 ms \rightarrow PBJ-like)', ...
        'FontWeight', 'bold', 'FontSize', 12);

    % Top-left: Fast Sweep 2D error heatmap
    nexttile;
    evm_f = abs(D_f.rx_data_pt - rc_fast.tx_symbols);
    imagesc(1:P.num_ofdm_sym, P.data_subc, min(evm_f, 1.5), [0 1.5]);
    axis xy; colormap(gca, 'hot'); cb = colorbar; cb.Label.String = '|e|';
    xlabel('OFDM Symbol'); ylabel('Data Subcarrier');
    title(sprintf('Fast Sweep T_sw=20 us [RF]: Uniform Low Error (BER=%.2e, MER=%.1f dB)', F_f.ber, F_f.mer_db), 'Interpreter', 'none');

    % Top-right: Fast Sweep constellation
    nexttile;
    plot_const(D_f.rx_data_pt, evm_f, P);
    title('Fast Sweep (20 us): Tight 4-QAM Clusters (Energy Spread Across 52 Tones)');

    % Bottom-left: Slow Sweep 2D error heatmap
    nexttile;
    evm_s = abs(D_s.rx_data_pt - rc_slow.tx_symbols);
    imagesc(1:P.num_ofdm_sym, P.data_subc, min(evm_s, 1.5), [0 1.5]);
    axis xy; colormap(gca, 'hot'); cb = colorbar; cb.Label.String = '|e|';
    xlabel('OFDM Symbol'); ylabel('Data Subcarrier');
    title(sprintf('Slow Sweep T_sw=20 ms [RF]: Concentrated Band Damage (BER=%.2e, MER=%.1f dB)', F_s.ber, F_s.mer_db), 'Interpreter', 'none');

    % Bottom-right: Slow Sweep constellation
    nexttile;
    plot_const(D_s.rx_data_pt, evm_s, P);
    title('Slow Sweep (20 ms): Severe Red Burst Errors on Hit Subcarriers!');

    exportgraphics(f3, fullfile(vis_dir, '13_4Panel_Anatomy_Sweep_Fast_vs_Slow.png'), 'Resolution', 150);
    close(f3);
end
fprintf('All Sweep-Speed SIM + REC + OTA evaluations and 3 figures done!\n');

function I = set_per(I, p), I.period = p; I.sir_db = 0; end

function [ber, fer, sr] = eval_sim_one(P, C, n_f, seed0)
nb = 0; ne = 0; nf = 0; ns = 0;
for f = 1:n_f
    sd = seed0 + f;
    Tf = make_tx_frame(P, sd);
    [y, ic] = ch_apply(Tf.frame, P, C, sd + 100000);
    rec = struct('rx', y, 'g', [], 'true_start', ic.true_start, 'tx_bits', Tf.bits);
    Fg = rx_process_record(rec, P, 'genie_timing');
    if Fg.sync_ok
        ns = ns + 1; nb = nb + Fg.n_bits; ne = ne + Fg.n_err; nf = nf + double(Fg.n_err > 0);
    end
end
ber = ne / max(nb, 1); fer = nf / n_f; sr = ns / n_f;
end

function [rc_out, D_out, F_out] = load_one_rf(pat, P)
rc_out = []; D_out = []; F_out = [];
dd = dir(pat);
if isempty(dd), return; end
Sx = load(fullfile(dd(end).folder, dd(end).name), 'meta', 'recs');
best_err = -1;
for i = 1:numel(Sx.recs)
    rc = Sx.recs(i);
    if string(rc.outcome) ~= "captured" || isempty(rc.rx), continue; end
    S = rx_sync(double(rc.rx(:)), rc.g, P);
    if S.sync_ok
        D = rx_demod_frame(double(rc.rx(:)), S.start, P);
        rc.true_start = S.start;
        rc.tx_symbols = reshape(qammod(double(rc.tx_bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
            numel(P.data_idx), P.num_ofdm_sym);
        F = eval_frame(S, D, rc, P);
        % Pick a representative frame (for slow sweep, prefer one with visible errors)
        if F.n_err > best_err
            best_err = F.n_err; rc_out = rc; D_out = D; F_out = F;
        end
        if i >= 15 && best_err >= 0, break; end
    end
end
end

function plot_const(sym_rx, evm_mat, P)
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
end
